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
    """分件各自成图（单件里带自己的描边），立绘 = 分件按画序叠加。

    这样**界面里展示的那个角色，就是游戏里跑的那个角色**，一份模型两处用。
    """
    parts = {
        "staff": part_staff(p),
        "leg": part_leg(p),
        "arm": part_arm(p),
        "torso": part_torso(p),
        "head": part_head(p),
        "hat": part_hat(p),
    }
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.alpha_composite(parts["staff"])
    out.alpha_composite(parts["leg"].transpose(Image.FLIP_LEFT_RIGHT))
    out.alpha_composite(parts["arm"].transpose(Image.FLIP_LEFT_RIGHT))
    out.alpha_composite(parts["torso"])
    out.alpha_composite(parts["leg"])
    out.alpha_composite(parts["head"])
    out.alpha_composite(parts["hat"])
    out.alpha_composite(parts["arm"])
    return out


# ── 画一层：拿 mask 再用渐变填，最后描边 ──────────────────────────────

def layer(shapes, colors, angle=105.0, ink=OUTLINE, width=3) -> Image.Image:
    m = shaped(W, H, shapes)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    paint(out, m, gradient((W, H), colors[0], colors[1], angle))
    return stroke(out, ink, width) if ink else out


def poly(pts):
    def f(d, ss):
        d.polygon([(round(_s(x) * ss), round(_s(y) * ss)) for x, y in pts], fill=255)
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


def _face() -> Image.Image:
    """五官单独画，最后叠在皮肤上。"""
    face = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(face)

    def e(x0, y0, x1, y1, c):
        d.ellipse((_s(x0), _s(y0), _s(x1), _s(y1)), fill=_c(c))

    def p(pts, c):
        d.polygon([(_s(x), _s(y)) for x, y in pts], fill=_c(c))

    # 眉毛：一高一低，看着有点脾气
    p([(62, 72), (76, 70), (77, 75), (62, 77)], (56, 38, 46))
    p([(84, 70), (98, 72), (98, 77), (83, 75)], (56, 38, 46))
    e(63, 79, 77, 92, (250, 250, 252))
    e(83, 79, 97, 92, (250, 250, 252))
    e(66, 79, 74, 92, (56, 46, 62))
    e(86, 79, 94, 92, (56, 46, 62))
    e(67, 80, 70, 84, (255, 255, 255))
    e(87, 80, 90, 84, (255, 255, 255))
    e(75, 84, 85, 101, shade(SKIN, 0.88))
    p([(76, 99), (84, 99), (82, 103), (78, 103)], shade(SKIN, 0.72))
    return face


# ── 分件 ───────────────────────────────────────────────────────────────

def part_staff(p) -> Image.Image:
    wood = (shade(p["wood"], 1.3), shade(p["wood"], 0.6))
    out = layer(both(poly([(64, 34), (70, 34), (72, 206), (62, 206)]),
                     ell(60, 16, 76, 54)), wood)
    # 缠绳
    for y in range(44, 200, 14):
        out.alpha_composite(layer(poly([(60, y), (74, y), (74, y + 4), (60, y + 4)]),
                                  (shade(p["wood"], 1.5), shade(p["wood"], 0.7)), ink=None))
    # 杖头
    out.alpha_composite(layer(ell(56, 4, 80, 44), (shade(p["trim"], 1.35),
                                                    shade(p["trim"], 0.68))))
    out.alpha_composite(layer(ell(61, 10, 75, 38), ((255, 255, 255),
                                                     shade(p["trim"], 0.92)), ink=None))
    return out


def part_leg(p) -> Image.Image:
    return layer(both(ell(48, HIP - 6, 74, 216), ell(88, HIP - 6, 112, 216)),
                 (shade(p["boot"], 1.24), shade(p["boot"], 0.52)))


def part_arm(p) -> Image.Image:
    return layer(both(poly([(46, SHOULDER), (66, SHOULDER), (64, GRIP - 16), (44, GRIP - 16)]),
                      ell(41, GRIP - 24, 67, GRIP + 6)),
                 (shade(p["robe"], 1.36), shade(p["robe"], 0.76)))


def part_torso(p) -> Image.Image:
    out = layer(poly([(58, TORSO_TOP), (102, TORSO_TOP),
                      (118, TORSO_BOTTOM), (42, TORSO_BOTTOM)]),
                (shade(p["robe"], 1.30), shade(p["robe"], 0.62)))
    # 衣褶：几道竖向的暗线，做出体积
    for x, y0, y1 in ((68, 86, 190), (80, 84, 196), (94, 86, 190)):
        out.alpha_composite(layer(poly([(x, y0), (x + 4, y0), (x + 3, y1), (x - 1, y1)]),
                                  (shade(p["robe"], 0.72), shade(p["robe"], 0.6)), ink=None))
    out.alpha_composite(layer(poly([(42, 186), (118, 186), (118, TORSO_BOTTOM),
                                    (42, TORSO_BOTTOM)]),
                              (shade(p["trim"], 1.22), shade(p["trim"], 0.7))))
    out.alpha_composite(layer(poly([(54, 136), (106, 136), (106, 148), (54, 148)]),
                              (shade(p["trim"], 1.32), shade(p["trim"], 0.72))))
    out.alpha_composite(layer(ell(71, 133, 89, 151),
                              (shade(p["trim"], 1.45), shade(p["trim"], 0.86))))
    return out


def part_head(p) -> Image.Image:
    """头和胡子。胡子分成主团 + 两缕侧须，中间露出一截袍子。"""
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # 侧须（先画，被主团压住一部分）
    out.alpha_composite(layer(both(ell(48, 96, 70, 146), ell(90, 96, 112, 146)),
                              (shade(p["beard"], 1.28), shade(p["beard"], 0.66))))
    # 主胡团
    out.alpha_composite(layer(ell(56, 94, 104, 148),
                              (shade(p["beard"], 1.34), shade(p["beard"], 0.6))))
    # 胡须纹理：几道下弯的暗线
    for x, x2 in ((64, 60), (72, 70), (80, 80), (88, 90), (96, 100)):
        out.alpha_composite(layer(poly([(x, 100), (x + 3, 100), (x2 + 2, 140), (x2, 142)]),
                                  (shade(p["beard"], 0.72), shade(p["beard"], 0.6)), ink=None))
    # 脸
    out.alpha_composite(layer(ell(54, 56, 106, 112), (shade(SKIN, 1.24), shade(SKIN, 0.7))))
    out.alpha_composite(_face())
    return out


def part_hat(p) -> Image.Image:
    """尖帽：帽檐两端上翘，锥体往一边弯，中间两道褶。"""
    hat = (shade(p["hat"], 1.32), shade(p["hat"], 0.58))
    out = layer(both(
        # 锥体：往右弯的尖
        poly([(80, HAT_TOP), (74, 22), (68, 36), (64, HAT_BASE + 2), (100, HAT_BASE + 2)]),
        # 帽檐：中间低两头翘
        poly([(36, HAT_BASE - 2), (46, HAT_BASE - 10), (80, HAT_BASE - 14),
              (114, HAT_BASE - 10), (124, HAT_BASE - 2), (114, HAT_BASE + 12),
              (80, HAT_BASE + 18), (46, HAT_BASE + 12)]),
    ), hat)
    # 帽褶
    for x0, x1, x2 in ((70, 66, 66), (78, 76, 74)):
        out.alpha_composite(layer(
            poly([(x0, 20), (x1, 34), (x2, HAT_BASE)]),
            (shade(p["hat"], 0.74), shade(p["hat"], 0.6)), ink=None))
    # 帽带 + 扣
    out.alpha_composite(layer(poly([(52, HAT_BASE - 6), (108, HAT_BASE - 6),
                                    (108, HAT_BASE + 6), (52, HAT_BASE + 6)]),
                              (shade(p["trim"], 1.34), shade(p["trim"], 0.74))))
    return out


def generate(char_dir, ui_dir) -> None:
    ui_dir.mkdir(parents=True, exist_ok=True)
    for name, p in PALETTES.items():
        folder = (char_dir / name)
        folder.mkdir(parents=True, exist_ok=True)
        for part, fn in (("staff", part_staff), ("leg", part_leg), ("arm", part_arm),
                         ("torso", part_torso), ("head", part_head), ("hat", part_hat)):
            fn(p).save(folder / f"{part}.png")
        # 界面展示的就是这个合成图，和游戏内拼出来的是同一张
        draw_hero(p).save(ui_dir / f"hero_hi_{name}.png")
        print(f"wrote char/{name}/ + hero_hi_{name}.png")


if __name__ == "__main__":
    from pathlib import Path
    root = Path(__file__).resolve().parent.parent
    generate(root / "assets" / "sprites" / "char", root / "assets" / "sprites" / "ui")
