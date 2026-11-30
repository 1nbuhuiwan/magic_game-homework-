"""生成 Windows 用的图标 icon.ico。

桌面图标是方形的小图，直接把立绘裁成方形会很散。所以这里自己拼一张：
深紫夜色底 + 主角立绘居中，再压一圈描边。

小尺寸（16/32）用同一张图缩下去，像素画缩小会糊，但 16px 的图标本来也
看不清细节，形状能认出来就够了。

用法：python3 tools/gen_icon.py
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from PIL import Image, ImageDraw        # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "sprites" / "ui" / "hero_hi_fire.png"
OUT = ROOT / "icon.ico"

SIZE = 256
BG_TOP = (34, 28, 58, 255)
BG_BOTTOM = (16, 13, 28, 255)
RIM = (150, 122, 216, 255)


def main() -> None:
    icon = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(icon)

    # 竖向渐变底
    for y in range(SIZE):
        t = y / (SIZE - 1)
        d.line([(0, y), (SIZE - 1, y)],
               fill=tuple(int(BG_TOP[i] + (BG_BOTTOM[i] - BG_TOP[i]) * t) for i in range(4)))

    # 圆角遮罩：四角切掉，Windows 上看着不那么方
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SIZE - 1, SIZE - 1), radius=42, fill=255)
    icon.putalpha(mask)

    # 主角立绘：缩到高度的 84%，底部留一点
    hero = Image.open(SRC).convert("RGBA")
    target_h = int(SIZE * 0.84)
    target_w = max(1, round(hero.width * target_h / hero.height))
    hero = hero.resize((target_w, target_h), Image.LANCZOS)
    # 缩小之后 alpha 边缘会发虚，重新二值化一次，保住像素硬边
    alpha = hero.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    hero.putalpha(alpha)

    x = (SIZE - target_w) // 2
    y = SIZE - target_h - 14
    icon.alpha_composite(hero, (x, y))

    # 最外圈描边
    d.rounded_rectangle((1, 1, SIZE - 2, SIZE - 2), radius=42, outline=RIM, width=3)

    icon.save(OUT, format="ICO",
              sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("图标已生成 →", OUT)


if __name__ == "__main__":
    main()
