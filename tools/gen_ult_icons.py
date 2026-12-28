"""生成 O 大招的两个 48×48 圆徽章图标（风格对齐 assets/ui/astrolabe/skill_*.png）：
  assets/ui/astrolabe/skill_o_shark.png     鲨鱼娘「怒海狂涛」—— 卷起的海啸 + 鲨鳍
  assets/ui/astrolabe/skill_o_skeleton.png  骷髅人「骨刺风暴」—— 放射骨刺 + 骨环
用法：python3 tools/gen_ult_icons.py
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "ui" / "astrolabe"
S = 48


def _disc(cx, cy, r, fill):
    return (cx - r, cy - r, cx + r, cy + r), fill


def _ring(d, cx, cy, r, col, w=2):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=w)


def _star(d, x, y, col, big=2):
    d.rectangle((x - big, y, x + big, y), fill=col)
    d.rectangle((x, y - big, x, y + big), fill=col)


def shark_icon() -> Image.Image:
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 深海底圆盘
    d.ellipse((2, 2, 45, 45), fill=(18, 58, 112, 255))
    d.ellipse((5, 5, 42, 42), fill=(22, 86, 148, 255))
    _ring(d, 24, 24, 20, (70, 160, 220, 255), 1)
    # 大浪：三道弯月形白浪（左下卷向右上）
    for i, (col, rr) in enumerate([((40, 150, 210, 255), 15), ((120, 220, 245, 255), 11), ((225, 250, 255, 255), 7)]):
        d.pieslice((24 - rr - 3, 22 - rr, 24 + rr - 3, 22 + rr), 200, 345, fill=col)
    # 浪尖泡沫
    for (x, y) in [(37, 9), (41, 13), (34, 12)]:
        d.ellipse((x - 1, y - 1, x + 1, y + 1), fill=(235, 252, 255, 255))
    # 鲨背鳍（中间竖起）
    d.polygon([(23, 9), (36, 35), (24, 30)], fill=(16, 44, 84, 255))
    d.polygon([(24, 12), (33, 32), (25, 28)], fill=(96, 200, 240, 255))
    d.polygon([(25, 16), (30, 29), (26, 27)], fill=(210, 245, 255, 255))
    # 底部浪面
    d.rectangle((8, 34, 40, 35), fill=(90, 190, 235, 255))
    d.rectangle((11, 37, 36, 38), fill=(40, 130, 190, 255))
    # 星点
    for (x, y, c) in [(8, 15, (250, 240, 170, 255)), (40, 28, (250, 240, 170, 255)), (12, 26, (200, 240, 255, 255))]:
        _star(d, x, y, c, 1)
    return img


def skeleton_icon() -> Image.Image:
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 暗紫红底
    d.ellipse((2, 2, 45, 45), fill=(66, 36, 64, 255))
    d.ellipse((5, 5, 42, 42), fill=(92, 50, 82, 255))
    _ring(d, 24, 24, 20, (196, 130, 150, 255), 1)
    bone = (240, 232, 208, 255)
    shade = (190, 176, 150, 255)
    # 放射骨刺（8 方向，长短交替）
    cx, cy = 24, 24
    for i in range(8):
        a = i * math.pi / 4.0 + math.pi / 8.0
        r0 = 4
        r1 = 19 if i % 2 == 0 else 15
        x0, y0 = cx + math.cos(a) * r0, cy + math.sin(a) * r0
        x1, y1 = cx + math.cos(a) * r1, cy + math.sin(a) * r1
        d.line((x0, y0, x1, y1), fill=shade, width=5)
        d.line((x0, y0, x1, y1), fill=bone, width=3)
        # 刺尖
        d.ellipse((x1 - 2, y1 - 2, x1 + 2, y1 + 2), fill=(255, 250, 235, 255))
    # 中心骨环
    _ring(d, cx, cy, 8, shade, 4)
    _ring(d, cx, cy, 8, bone, 2)
    d.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill=(64, 34, 60, 255))
    _star(d, cx, cy, (255, 244, 200, 255), 2)
    # 星点
    for (x, y) in [(9, 12), (39, 15), (37, 36), (10, 35)]:
        _star(d, x, y, (250, 226, 160, 255), 1)
    return img


def main() -> None:
    shark_icon().save(OUT / "skill_o_shark.png")
    skeleton_icon().save(OUT / "skill_o_skeleton.png")
    print("ult icons: skill_o_shark.png + skill_o_skeleton.png")


if __name__ == "__main__":
    main()
