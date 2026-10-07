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


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    bear().save(OUT / "bear.png")
    print(f"BOSS 美术已生成 → {OUT / 'bear.png'}")


if __name__ == "__main__":
    main()
