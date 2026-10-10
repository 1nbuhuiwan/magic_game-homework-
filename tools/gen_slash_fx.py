"""斩击特效贴图。

产出 `assets/sprites/slash.png`（32x32 画，2 倍放大到 64x64，
和 ring.png 一个规格、一个画法）。

画的是**一道朝上的月牙弧**（中间厚、两头尖）。
游戏里贴在一个平铺的四边形上，绕 Y 转到攻击方向，再扫出去 ——
所以贴图里的"上"就是攻击方向，改方向不用改这张图。

用法：python3 tools/gen_slash_fx.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "slash.png"

## 圆弧参数：PIL 的角度从 3 点钟方向起、顺时针数，所以"上"是 270°。
CENTER_DEG = 270.0


def slash() -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    box = (2, 2, 29, 29)
    # 中间厚、两头尖：弧越长的那一笔越细
    for width, half_span, color in (
            (5, 40.0, (255, 255, 255, 255)),
            (3, 54.0, (255, 255, 255, 255)),
            (1, 66.0, (255, 255, 255, 255)),
    ):
        d.arc(box, CENTER_DEG - half_span, CENTER_DEG + half_span,
              fill=color, width=width)
    # 内缘一道暖色高光，和 ring.png 一个路子
    d.arc((4, 4, 27, 27), CENTER_DEG - 42.0, CENTER_DEG + 42.0,
          fill=(255, 232, 176, 255), width=1)
    return img


def main() -> None:
    img = slash()
    img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(OUT)
    print("wrote slash.png")


if __name__ == "__main__":
    main()
