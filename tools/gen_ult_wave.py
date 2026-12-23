"""生成 O 大招「光波」的两张 96×96 贴图（贴图上方 = 光波前进方向）：
  assets/sprites/fx/ult_wave_water.png  鲨鱼娘「怒海狂涛」潮汐光波（青白月牙浪锋）
  assets/sprites/fx/ult_wave_bone.png   骷髅人「骨刺风暴」骨白光波（骨白月牙 + 骨刺尖）
用法：python3 tools/gen_ult_wave.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "fx"
W = H = 96
CX = W / 2.0


def _crescent(d: ImageDraw.ImageDraw, y_base: float, curve: float, thick_center: float,
              thick_edge: float, color, yy_shift: float = 0.0):
    """在贴图上半部画一条凸向 +上方 的月牙带（中心高、两端低）。"""
    for x in range(0, W):
        u = abs(x - CX) / CX
        y_top = y_base + (u ** 2) * curve + yy_shift
        th = thick_center + (thick_edge - thick_center) * (u ** 1.6)
        if th < 0.8:
            continue
        d.line((x, y_top, x, y_top + th), fill=color)


def _sparkles(d: ImageDraw.ImageDraw, pts, color, big=1):
    for (x, y) in pts:
        d.rectangle((x - big, y, x + big, y), fill=color)
        d.rectangle((x, y - big, x, y + big), fill=color)


def water_wave() -> Image.Image:
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 尾迹（拖在浪锋下方的细碎浪纹）
    for (y, half, th, col) in [(58, 34, 5, (30, 130, 210, 130)), (72, 28, 4, (40, 150, 225, 90)),
                               (85, 20, 3, (40, 150, 225, 60))]:
        for x in range(0, W):
            if abs(x - CX) > half:
                continue
            taper = 1.0 - abs(x - CX) / half
            yy = y + (1.0 - taper) * 10
            d.line((x, yy, x, yy + th * taper), fill=col)
    # 外发光 / 中层 / 高亮浪锋（凸向 +y 上方）
    _crescent(d, 34, 40, 16, 3, (36, 150, 220, 150))
    _crescent(d, 38, 38, 12, 2.5, (90, 205, 245, 235))
    _crescent(d, 41, 36, 6.5, 1.5, (225, 250, 255, 255))
    # 浪尖飞沫
    rnd = random.Random(20261223)
    for _ in range(26):
        x = rnd.randrange(8, W - 8)
        u = abs(x - CX) / CX
        y = 24 + u * u * 40 + rnd.randrange(-1, 3)
        c = (236, 252, 255, 235) if rnd.random() < 0.6 else (120, 220, 250, 220)
        d.point((x, int(y)), fill=c)
        if rnd.random() < 0.4:
            d.point((x + 1, int(y)), fill=c)
    _sparkles(d, [(14, 22), (80, 18), (24, 56), (72, 50), (48, 16)], (250, 246, 190, 255), 1)
    return img


def bone_wave() -> Image.Image:
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 尾迹（骨白余波）
    for (y, half, th, col) in [(60, 32, 5, (200, 180, 150, 120)), (74, 26, 4, (210, 190, 160, 85)),
                               (86, 18, 3, (210, 190, 160, 55))]:
        for x in range(0, W):
            if abs(x - CX) > half:
                continue
            taper = 1.0 - abs(x - CX) / half
            yy = y + (1.0 - taper) * 9
            d.line((x, yy, x, yy + th * taper), fill=col)
    # 骨刺尖（从月牙带向上刺出的三角）
    for i in range(-4, 5):
        bx = CX + i * 9.5
        u = abs(bx - CX) / CX
        by = 40 + (u ** 2) * 36
        leng = 22 - abs(i) * 2.2
        d.polygon([(bx - 3.5, by + 2), (bx, by - leng), (bx + 3.5, by + 2)], fill=(196, 170, 132, 255))
        d.polygon([(bx - 1.8, by + 1), (bx, by - leng + 4), (bx + 1.8, by + 1)], fill=(250, 244, 224, 255))
    # 月牙带
    _crescent(d, 38, 38, 14, 3, (170, 140, 104, 200))
    _crescent(d, 39, 37, 10, 2.5, (236, 224, 198, 250))
    _crescent(d, 42, 35, 5.5, 1.5, (255, 252, 240, 255))
    # 碎骨屑 / 火星
    rnd = random.Random(20261223)
    for _ in range(18):
        x = rnd.randrange(8, W - 8)
        u = abs(x - CX) / CX
        y = int(26 + u * u * 40 + rnd.randrange(-2, 4))
        c = (255, 246, 214, 235) if rnd.random() < 0.6 else (206, 178, 136, 220)
        d.point((x, y), fill=c)
    _sparkles(d, [(12, 26), (82, 20), (22, 60), (74, 54), (48, 14)], (255, 232, 160, 255), 1)
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    water_wave().save(OUT / "ult_wave_water.png")
    bone_wave().save(OUT / "ult_wave_bone.png")
    print("ult waves: ult_wave_water.png + ult_wave_bone.png")


if __name__ == "__main__":
    main()
