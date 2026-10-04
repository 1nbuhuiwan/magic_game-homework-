"""法师立绘（高精度手绘风）。

标准重定：
* **不是像素画**。参考图是高分辨率手绘：边缘平滑带抗锯齿、袍子是渐变、
  没有像素格。之前按像素画的规矩做（硬边 + 二值化 + 五档色阶）方向就是错的。
* 画布 320x440，对应参考图里角色约 310 像素高。
* 先在 4 倍画布上画，LANCZOS 缩回来，**不做二值化** —— 抗锯齿全保留。
* 上色用渐变（线性 + 径向），不用色块拼接。
* 描边是把轮廓放大一圈减掉自身得到环形，再垫在后面。

作者空间 160x220（就是之前那版的坐标），渲染时放大到 320x440，
所以比例不用重新推，只有"画法"换掉了。
"""
from PIL import Image, ImageDraw, ImageFilter

SS = 4
AUTHOR_W, AUTHOR_H = 160.0, 220.0
W, H = 320, 440
K = W / AUTHOR_W

PALETTES = {
    "fire":    {"robe": (206, 86, 52), "trim": (250, 190, 96), "beard": (198, 122, 58),
                "hat": (186, 70, 48), "boot": (98, 58, 40), "wood": (146, 100, 58)},
    "ice":     {"robe": (108, 162, 220), "trim": (206, 236, 255), "beard": (226, 236, 248),
                "hat": (94, 142, 206), "boot": (62, 82, 118), "wood": (132, 96, 60)},
    "wind":    {"robe": (92, 186, 162), "trim": (196, 246, 228), "beard": (168, 154, 96),
                "hat": (76, 164, 146), "boot": (56, 92, 88), "wood": (130, 96, 60)},
    "arcane":  {"robe": (96, 84, 184), "trim": (172, 156, 244), "beard": (196, 190, 212),
                "hat": (82, 70, 160), "boot": (62, 50, 92), "wood": (126, 90, 62)},
}
SKIN = (244, 208, 168)
OUTLINE = (42, 30, 44)


def _c(c, a=255):
    return (c[0], c[1], c[2], a)


def shade(c, f, a=255):
    return (max(0, min(255, int(c[0] * f))), max(0, min(255, int(c[1] * f))),
            max(0, min(255, int(c[2] * f))), a)


# ── 渲染核心 ───────────────────────────────────────────────────────────

def render(w, h, fn, outline=None) -> Image.Image:
    """4 倍画布上画 → LANCZOS 缩回。**不二值化**，抗锯齿全保留。"""
    big = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    fn(ImageDraw.Draw(big), SS)
    img = big.resize((w, h), Image.LANCZOS)
    if outline is not None:
        img = stroke(img, outline)
    return img


def stroke(img, color, width=2.5):
    """给不透明区域描一圈边：轮廓放大减自身得到环形，垫在底下。"""
    a = img.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(int(width) * 2 + 1))
    ring = Image.frombytes(
        "L", img.size,
        bytes(min(255, max(0, grown.getpixel((x, y)) - a.getpixel((x, y))))
              for y in range(img.height) for x in range(img.width)))
    back = Image.new("RGBA", img.size, _c(color))
    back.putalpha(ring)
    back.alpha_composite(img)
    return back


def gradient(size, c0, c1, angle=90.0):
    """线性渐变。先做一张小图再放大，够平滑又快。"""
    import math
    gw, gh = 48, 48
    g = Image.new("RGBA", (gw, gh))
    px = g.load()
    rad = math.radians(angle)
    dx, dy = math.cos(rad), math.sin(rad)
    for y in range(gh):
        for x in range(gw):
            t = (x / gw * dx + y / gh * dy)
            t = max(0.0, min(1.0, t))
            px[x, y] = (int(c0[0] + (c1[0] - c0[0]) * t),
                        int(c0[1] + (c1[1] - c0[1]) * t),
                        int(c0[2] + (c1[2] - c0[2]) * t), 255)
    return g.resize(size, Image.BICUBIC)


def paint(dst, mask, grad):
    """用 mask 把渐变贴到图上。"""
    layer = grad.resize(dst.size, Image.BICUBIC)
    layer.putalpha(mask)
    dst.alpha_composite(layer)


def shaped(w, h, fn, ss=SS):
    """只画形状拿 mask。"""
    m = Image.new("L", (w * ss, h * ss), 0)
    fn(ImageDraw.Draw(m), ss)
    return m.resize((w, h), Image.LANCZOS)


# ── 作者空间坐标（和上一版一致，比例不用重新推）────────────────────────
FOOT = 215.0
CX = 80.0
HAT_TOP, HAT_BASE = 4.0, 55.0
NECK = 100.0
SHOULDER = 115.0
TORSO_TOP, TORSO_BOTTOM = 78.0, 200.0
HIP = 185.0
GRIP = 145.0


def _s(v):
    return v * K


def draw_hero(p) -> Image.Image:
    def layer(fn, grad_colors, angle=105.0):
        """画一层：先拿 mask，再用渐变填充。"""
        m = shaped(W, H, fn)
        out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        paint(out, m, gradient((W, H), grad_colors[0], grad_colors[1], angle))
        return out

    def blit(dst, src):
        dst.alpha_composite(src)

    result = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    def poly(fn_pts):
        def f(d, ss):
            d.polygon([(round(_s(x) * ss), round(_s(y) * ss)) for x, y in fn_pts],
                      fill=255)
        return f

    def ell(x0, y0, x1, y1):
        def f(d, ss):
            d.ellipse((round(_s(x0) * ss), round(_s(y0) * ss),
                       round(_s(x1) * ss), round(_s(y1) * ss)), fill=255)
        return f

    def both(*parts):
        def f(d, ss):
            for part in parts:
                part(d, ss)
        return f

    # ── 法杖（最后面）──
    result.alpha_composite(layer(
        both(poly([(64, 40), (70, 40), (72, 205), (62, 205)]),
             ell(60, 20, 76, 56)),
        (shade(p["wood"], 1.25), shade(p["wood"], 0.62))))
    result.alpha_composite(layer(ell(58, 8, 78, 40), (shade(p["trim"], 1.35),
                                                       shade(p["trim"], 0.7))))
    result.alpha_composite(layer(ell(62, 12, 74, 34), ((255, 255, 255),
                                                        shade(p["trim"], 0.9))))

    # ── 靴子 ──
    result.alpha_composite(layer(
        both(ell(50, HIP - 2, 74, 218), ell(88, HIP - 2, 112, 218)),
        (shade(p["boot"], 1.2), shade(p["boot"], 0.55))))
    # ── 后手（镜像位）──
    result.alpha_composite(layer(
        both(poly([(96, SHOULDER), (112, SHOULDER), (114, GRIP - 18), (98, GRIP - 18)]),
             ell(95, GRIP - 22, 115, GRIP + 6)),
        (shade(p["robe"], 0.72), shade(p["robe"], 0.45))))

    # ── 长袍 ──
    result.alpha_composite(layer(
        poly([(58, TORSO_TOP), (102, TORSO_TOP), (118, TORSO_BOTTOM), (42, TORSO_BOTTOM)]),
        (shade(p["robe"], 1.28), shade(p["robe"], 0.66))))
    # 下摆
    result.alpha_composite(layer(
        poly([(42, 188), (118, 188), (118, TORSO_BOTTOM), (42, TORSO_BOTTOM)]),
        (shade(p["trim"], 1.2), shade(p["trim"], 0.72))))
    # 腰带
    result.alpha_composite(layer(
        poly([(54, 138), (106, 138), (106, 150), (54, 150)]),
        (shade(p["trim"], 1.3), shade(p["trim"], 0.7))))
    result.alpha_composite(layer(ell(72, 135, 88, 153),
                                 (shade(p["trim"], 1.45), shade(p["trim"], 0.85))))
    # 前手 + 袖子
    result.alpha_composite(layer(
        both(poly([(48, SHOULDER), (64, SHOULDER), (62, GRIP - 18), (46, GRIP - 18)]),
             ell(43, GRIP - 24, 65, GRIP + 4)),
        (shade(p["robe"], 1.35), shade(p["robe"], 0.78))))

    # ── 胡子 ──
    result.alpha_composite(layer(
        ell(52, 92, 108, 152), (shade(p["beard"], 1.32), shade(p["beard"], 0.6))))
    # ── 头 ──
    result.alpha_composite(layer(ell(54, 58, 106, 112),
                                 (shade(SKIN, 1.25), shade(SKIN, 0.72))))

    # 脸：眉毛、眼睛、鼻子、嘴
    face = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(face)

    def fe(x0, y0, x1, y1, c):
        fd.ellipse((_s(x0), _s(y0), _s(x1), _s(y1)), fill=_c(c))

    def fp(pts, c):
        fd.polygon([(_s(x), _s(y)) for x, y in pts], fill=_c(c))

    fp([(62, 74), (76, 72), (76, 77), (62, 79)], (58, 40, 48))
    fp([(84, 72), (98, 74), (98, 79), (84, 77)], (58, 40, 48))
    fe(63, 80, 77, 92, (250, 250, 252))
    fe(83, 80, 97, 92, (250, 250, 252))
    fe(66, 80, 74, 92, (54, 44, 60))
    fe(86, 80, 94, 92, (54, 44, 60))
    fe(67, 81, 70, 85, (255, 255, 255))
    fe(87, 81, 90, 85, (255, 255, 255))
    fe(76, 84, 84, 100, shade(SKIN, 0.86))
    fp([(76, 98), (84, 98), (82, 102), (78, 102)], shade(SKIN, 0.7))
    result.alpha_composite(face)

    # ── 帽子 ──
    result.alpha_composite(layer(
        both(poly([(80, HAT_TOP), (66, 34), (58, HAT_BASE + 4), (102, HAT_BASE + 4)]),
             ell(38, HAT_BASE - 12, 122, HAT_BASE + 16)),
        (shade(p["hat"], 1.3), shade(p["hat"], 0.6))))
    result.alpha_composite(layer(
        poly([(52, HAT_BASE - 4), (108, HAT_BASE - 4), (108, HAT_BASE + 8),
              (52, HAT_BASE + 8)]),
        (shade(p["trim"], 1.35), shade(p["trim"], 0.75))))

    return stroke(result, OUTLINE, 3)


def generate(char_dir, ui_dir) -> None:
    ui_dir.mkdir(parents=True, exist_ok=True)
    for name, p in PALETTES.items():
        draw_hero(p).save(ui_dir / f"hero_hi_{name}.png")
        print(f"wrote hero_hi_{name}.png")


if __name__ == "__main__":
    from pathlib import Path
    root = Path(__file__).resolve().parent.parent
    generate(root / "assets" / "sprites" / "char", root / "assets" / "sprites" / "ui")
