"""BOSS 美术：森林巨熊。

和角色一样是像素画：硬边、有限色阶、左上来光、1 像素深色描边。
画布 128x88（比小怪大一圈，体型上有压迫感）。

用法：python3 tools/gen_boss.py
规格见 docs/美术标准.md 的「BOSS · 森林巨熊」一节。
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

W, H = 128, 88
SS = 3
OUT = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "boss"

FUR = (128, 90, 58)
FUR_D = (86, 58, 38)
FUR_L = (168, 126, 86)
MUZZLE = (196, 164, 122)
CLAW = (226, 216, 196)
EYE = (30, 22, 20)
OUTLINE = (34, 26, 24)

# ── 神秘人 ─────────────────────────────────────────────────────────────
# 全黑的长袍 + 两点发光的眼睛。看不出脸，才是"？？？"该有的样子。
MW, MH = 110, 152
ROBE = (58, 48, 86)
ROBE_D = (36, 30, 58)
ROBE_L = (84, 72, 118)
ROBE_RIM = (128, 106, 176)
VOID = (14, 12, 24)
GLOW_EYE = (196, 226, 255)
GLOW_AURA = (150, 120, 220)


def _c(t, a=255):
    return (t[0], t[1], t[2], a)


def bear() -> Image.Image:
    big = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    s = SS

    def poly(pts, col):
        d.polygon([(x * s, y * s) for x, y in pts], fill=_c(col))

    def ell(x0, y0, x1, y1, col):
        d.ellipse((x0 * s, y0 * s, x1 * s - 1, y1 * s - 1), fill=_c(col))

    # 四条腿（先画，压在身体下面）
    for x0 in (16, 44, 78, 104):
        poly([(x0, 56), (x0 + 18, 56), (x0 + 16, 84), (x0 + 2, 84)], FUR_D)
        ell(x0, 74, x0 + 18, 86, FUR_D)
        for cx in (x0 + 4, x0 + 10):
            ell(cx, 82, cx + 4, 86, CLAW)

    # 躯干
    ell(8, 22, 120, 72, FUR)
    ell(30, 40, 120, 72, FUR_D)          # 右下暗面
    ell(14, 24, 78, 54, FUR_L)           # 左上亮面
    # 背部毛感：几道短竖线
    for x in range(30, 116, 12):
        poly([(x, 30), (x + 3, 30), (x + 2, 44), (x, 44)], FUR_D)

    # 头（在左侧，朝向镜头略偏）
    ell(2, 20, 62, 66, FUR)
    ell(30, 34, 62, 66, FUR_D)
    ell(8, 22, 44, 48, FUR_L)
    # 耳朵
    ell(4, 12, 26, 34, FUR_D)
    ell(8, 15, 22, 29, FUR_L)
    ell(38, 10, 60, 32, FUR_D)
    ell(42, 13, 56, 27, FUR_L)
    # 口鼻
    ell(4, 38, 40, 62, MUZZLE)
    ell(14, 40, 34, 52, (150, 118, 82))
    # 眼睛
    ell(14, 28, 24, 38, EYE)
    ell(34, 26, 44, 36, EYE)
    ell(16, 29, 20, 33, (255, 255, 255))
    ell(36, 27, 40, 31, (255, 255, 255))

    img = big.resize((W, H), Image.LANCZOS)
    # 二值化 alpha，保住像素硬边
    a = img.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(5))
    ring = Image.frombytes("L", img.size,
        bytes(min(255, max(0, grown.getpixel((x, y)) - a.getpixel((x, y))))
              for y in range(H) for x in range(W)))
    back = Image.new("RGBA", img.size, _c(OUTLINE))
    back.putalpha(ring)
    back.alpha_composite(img)
    return back


def mystery() -> Image.Image:
    """神秘人。画布 110x152：比熊更高更窄，是个人形，但看不清是谁。"""
    big = Image.new("RGBA", (MW * SS, MH * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    s = SS

    def poly(pts, col, a=255):
        d.polygon([(x * s, y * s) for x, y in pts], fill=_c(col, a))

    def ell(x0, y0, x1, y1, col, a=255):
        d.ellipse((x0 * s, y0 * s, x1 * s - 1, y1 * s - 1), fill=_c(col, a))

    # 脚下的雾：袍摆散开，看着像没踩在地上
    for cx, r, a in ((34, 24, 60), (55, 32, 84), (78, 22, 60)):
        ell(cx - r, 136, cx + r, 152, GLOW_AURA, a)

    # 整个剪影一次画完：兜帽尖 → 肩 → 袍摆，下摆带锯齿。
    # 分开画会变成"甜筒上扣个球"，一次画完才是披风。
    outline = [(55, 2), (73, 24), (79, 50), (80, 70)]
    outline += [(86, 104), (93, 130)]                      # 右腰 → 右下摆
    hem_x = 89
    step = 0
    while hem_x > 20:                                      # 右下摆 → 左下摆的锯齿
        outline.append((hem_x, 128 + (10 if step % 2 == 0 else 0)))
        hem_x -= 11
        step += 1
    outline += [(18, 130), (25, 104), (30, 70), (31, 50), (37, 24)]
    poly(outline, ROBE)

    # 右半边压暗，左边缘提亮
    poly([(55, 4), (73, 26), (79, 50), (80, 70), (86, 104), (93, 130), (55, 130)], ROBE_D)
    poly([(55, 2), (48, 14), (40, 46), (34, 74), (30, 108), (28, 128), (36, 128),
          (42, 100), (48, 68), (52, 40)], ROBE_L)

    # 兜帽里的黑：什么都看不见。收小一点，帽尖才留得出来
    ell(42, 30, 68, 58, VOID)
    ell(45, 33, 65, 55, VOID)

    # 只有两点发光的眼睛
    ell(47, 40, 55, 47, GLOW_AURA)
    ell(58, 40, 66, 47, GLOW_AURA)
    ell(49, 42, 53, 45, GLOW_EYE)
    ell(60, 42, 64, 45, GLOW_EYE)

    img = big.resize((MW, MH), Image.LANCZOS)
    a = img.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(5))
    ring = Image.frombytes("L", img.size,
        bytes(min(255, max(0, grown.getpixel((x, y)) - a.getpixel((x, y))))
              for y in range(MH) for x in range(MW)))
    back = Image.new("RGBA", img.size, _c(OUTLINE))
    back.putalpha(ring)
    back.alpha_composite(img)
    return back


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    bear().save(OUT / "bear.png")
    mystery().save(OUT / "mystery.png")
    print(f"BOSS 美术已生成 → {OUT}")


if __name__ == "__main__":
    main()
