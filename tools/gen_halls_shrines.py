"""魔法殿堂 + 元素祭坛的美术生成器。

产出：
  assets/sprites/environment/forest/shrines/shrine_<element>.png   96×128（火/冰/风/秘法）
  assets/sprites/fx/shrine/bless_00..05.png                        160×160（获得加护的演出）
  assets/sprites/environment/forest/halls/hall_<theme>_wall.png    64×64（可平铺墙）
  assets/sprites/environment/forest/halls/hall_<theme>_roof.png    64×64（可平铺屋顶）
  assets/sprites/environment/forest/halls/hall_<theme>_ornament.png 128×128（顶饰）
  assets/sprites/fx/hall/power_<theme>_00..05.png                  192×192（获得力量的演出）

像素画做法：3 倍超采样画完缩回；硬边、有限色阶、左上来光。
用法：python3 tools/gen_halls_shrines.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ENV = ROOT / "assets" / "sprites" / "environment" / "forest"
SHRINE_DIR = ENV / "shrines"
HALL_DIR = ENV / "halls"
FX_SHRINE = ROOT / "assets" / "sprites" / "fx" / "shrine"
FX_HALL = ROOT / "assets" / "sprites" / "fx" / "hall"
SS = 3

STONE_L = (168, 164, 152)
STONE = (126, 122, 112)
STONE_D = (86, 82, 76)
OUTLINE = (34, 32, 30)
WHITE = (255, 255, 255)

ELEMENTS = {
    "fire": {"c": (217, 87, 63), "l": (255, 176, 120), "d": (120, 40, 30)},
    "ice": {"c": (115, 166, 224), "l": (200, 230, 255), "d": (50, 90, 150)},
    "wind": {"c": (127, 216, 176), "l": (200, 255, 225), "d": (40, 110, 85)},
    "arcane": {"c": (154, 127, 216), "l": (225, 210, 255), "d": (70, 45, 120)},
}
THEMES = {
    "tree": {"wall": (110, 118, 84), "wall_d": (74, 80, 56), "roof": (86, 120, 70),
             "acc": (168, 196, 110), "orn": (120, 170, 80)},
    "river": {"wall": (96, 116, 124), "wall_d": (62, 78, 86), "roof": (70, 100, 120),
              "acc": (150, 210, 240), "orn": (90, 170, 220)},
    "beast": {"wall": (128, 116, 96), "wall_d": (88, 78, 62), "roof": (110, 92, 70),
              "acc": (232, 220, 190), "orn": (220, 200, 160)},
    "arcane": {"wall": (96, 84, 124), "wall_d": (64, 54, 88), "roof": (78, 64, 110),
               "acc": (200, 170, 255), "orn": (170, 140, 240)},
}


def frame(w, h, bg=(0, 0, 0, 0)):
    big = Image.new("RGBA", (w * SS, h * SS), bg)
    return big, ImageDraw.Draw(big)


def c(t, a=255):
    return (t[0], t[1], t[2], a)


def poly(d, pts, col):
    d.polygon([(x * SS, y * SS) for x, y in pts], fill=c(col))


def ell(d, x0, y0, x1, y1, col):
    d.ellipse((x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1), fill=c(col))


def line(d, pts, col, w=1):
    d.line([(x * SS, y * SS) for x, y in pts], fill=c(col), width=w * SS)


def rrect(d, x0, y0, x1, y1, col, r=2):
    d.rounded_rectangle((x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1), radius=r * SS, fill=c(col))


# ── 元素祭坛 ───────────────────────────────────────────────────────────


def shrine(elem: str) -> Image.Image:
    e = ELEMENTS[elem]
    big, d = frame(96, 128)
    # 地面阴影 + 符文环
    ell(d, 14, 108, 82, 124, (20, 22, 26, 90))
    for i in range(0, 360, 12):
        a0 = math.radians(i)
        a1 = math.radians(i + 7)
        line(d, [(48 + math.cos(a0) * 28, 114 + math.sin(a0) * 9),
                 (48 + math.cos(a1) * 28, 114 + math.sin(a1) * 9)], e["d"], 1)
    # 三级底座
    poly(d, [(26, 104), (70, 104), (74, 112), (22, 112)], STONE_D)
    poly(d, [(30, 94), (66, 94), (70, 104), (26, 104)], STONE)
    poly(d, [(30, 94), (38, 94), (34, 104), (26, 104)], STONE_L)
    poly(d, [(36, 84), (60, 84), (64, 94), (32, 94)], STONE)
    poly(d, [(36, 84), (44, 84), (40, 94), (32, 94)], STONE_L)
    # 四根小柱
    for x in (32, 58):
        rrect(d, x, 74, x + 6, 94, STONE_D, r=1)
        rrect(d, x, 74, x + 3, 94, STONE, r=1)
    # 浮空晶体（菱形 + 高光 + 光晕）
    cy = 46
    for k, alpha in ((22, 40), (16, 70), (11, 110)):
        ell(d, 48 - k, cy - k, 48 + k, cy + k, (e["c"][0], e["c"][1], e["c"][2], alpha))
    poly(d, [(48, cy - 18), (60, cy), (48, cy + 18), (36, cy)], e["d"])
    poly(d, [(48, cy - 14), (57, cy), (48, cy + 14), (39, cy)], e["c"])
    poly(d, [(48, cy - 14), (52, cy - 6), (48, cy), (44, cy - 6)], e["l"])
    # 晶体上的刻纹
    line(d, [(44, cy + 6), (52, cy - 6)], WHITE, 1)
    # 飘散的小碎晶
    for (sx, sy, sz) in ((30, 60, 3), (64, 66, 2), (38, 34, 2), (58, 30, 3)):
        rrect(d, sx, sy, sx + sz, sy + sz, e["l"], r=0)
    return big


def bless_fx(elem: str, i: int) -> Image.Image:
    """获得加护：晶体炸开 → 符文环扩散 → 光柱（6 帧）。"""
    e = ELEMENTS[elem]
    big, d = frame(160, 160)
    t = i / 5.0
    # 地面环
    r = 14 + t * 52
    alpha = int(220 * (1.0 - t))
    d.ellipse((80 - r, 118 - r * 0.34, 80 + r, 118 + r * 0.34),
              outline=(e["l"][0], e["l"][1], e["l"][2], alpha), width=2 * SS)
    # 光柱
    if 1 <= i <= 4:
        h = int(110 * min(1.0, (i - 0.5) / 2.0))
        poly(d, [(66, 118), (94, 118), (88, 118 - h), (72, 118 - h)],
             (e["l"][0], e["l"][1], e["l"][2], 110))
        poly(d, [(72, 118), (88, 118), (84, 118 - h + 10), (76, 118 - h + 10)],
             (255, 255, 255, 130))
    # 爆开的符文
    if i >= 1:
        for k in range(6):
            a = k * math.tau / 6 + t * 2.0
            x = 80 + math.cos(a) * (10 + t * 38)
            y = 60 + math.sin(a) * (8 + t * 26) - t * 20
            d.rectangle((x * SS, y * SS, (x + 4) * SS, (y + 4) * SS), fill=c(e["l"]))
    return big


# ── 魔法殿堂 ───────────────────────────────────────────────────────────


def power_fx(theme: str, i: int) -> Image.Image:
    """获得力量：光柱升起 + 主题符号环绕 → 收束（6 帧，192×192）。"""
    t = THEMES[theme]
    big, d = frame(192, 192)
    tt = i / 5.0
    # 地面环
    r = 16 + tt * 60
    alpha = int(220 * (1.0 - tt))
    d.ellipse((96 - r, 150 - r * 0.32, 96 + r, 150 + r * 0.32),
              outline=(t["acc"][0], t["acc"][1], t["acc"][2], alpha), width=2 * SS)
    # 光柱
    if 1 <= i <= 4:
        h = int(130 * min(1.0, (i - 0.5) / 2.0))
        poly(d, [(78, 150), (114, 150), (106, 150 - h), (86, 150 - h)],
             (t["acc"][0], t["acc"][1], t["acc"][2], 100))
        poly(d, [(86, 150), (106, 150), (101, 150 - h + 12), (91, 150 - h + 12)],
             (255, 255, 255, 120))
    # 主题符号（树/水/骨/符）环绕上升
    for k in range(5):
        a = k * math.tau / 5 + tt * 2.4
        x = 96 + math.cos(a) * (14 + tt * 34)
        y = 100 + math.sin(a) * (8 + tt * 22) - tt * 34
        if theme == "tree":
            ell(d, x - 5, y - 5, x + 5, y + 5, (128, 176, 88))
        elif theme == "river":
            ell(d, x - 4, y - 4, x + 4, y + 4, (150, 210, 240))
        elif theme == "beast":
            rrect(d, x - 4, y - 4, x + 4, y + 4, (232, 220, 190), r=1)
        else:
            d.rectangle(((x - 4) * SS, (y - 4) * SS, (x + 4) * SS, (y + 4) * SS),
                        outline=c((230, 215, 255)), width=SS)
    return big


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((img.width // SS, img.height // SS), Image.LANCZOS).save(path)


def main() -> None:
    n = 0
    for elem in ELEMENTS:
        save(shrine(elem), SHRINE_DIR / ("shrine_%s.png" % elem)); n += 1
        for i in range(6):
            save(bless_fx(elem, i), FX_SHRINE / ("bless_%s_%02d.png" % (elem, i))); n += 1
    for theme in THEMES:
        save(hall_sprite(theme), HALL_DIR / ("hall_%s_2d.png" % theme)); n += 1
        for i in range(6):
            save(power_fx(theme, i), FX_HALL / ("power_%s_%02d.png" % (theme, i))); n += 1
    print("halls+shrines: %d files" % n)




# ── 殿堂 · 2D 版本（整张立绘，给"2.5D 立绘建筑"对比用）──────────────────


def hall_sprite(theme: str) -> Image.Image:
    """256×256 正面立绘：台基 + 墙 + 门 + 屋顶 + 顶饰，四主题换色。"""
    t = THEMES[theme]
    wall = t["wall"]
    wall_d = t["wall_d"]
    roof = t["roof"]
    acc = t["acc"]
    big, d = frame(256, 256)

    # 地面阴影
    ell(d, 44, 228, 212, 246, (18, 20, 24, 45))
    # 台基（三级）
    poly(d, [(24, 214), (232, 214), (240, 226), (16, 226)], (74, 70, 64))
    poly(d, [(36, 200), (220, 200), (232, 214), (24, 214)], (108, 102, 92))
    poly(d, [(36, 200), (70, 200), (54, 214), (24, 214)], (140, 132, 118))
    # 墙体
    poly(d, [(52, 96), (204, 96), (220, 200), (36, 200)], wall_d)
    poly(d, [(52, 96), (204, 96), (210, 200), (46, 200)], wall)
    # 墙面砖缝（横 6 行 + 错缝竖线）
    for row in range(6):
        y = 104 + row * 16
        line(d, [(46 + row * 1.6, y), (210 - row * 1.6, y)], wall_d, 1)
        for col in range(6):
            x = 52 + col * 28 + (14 if row % 2 else 0) + row * 1.6
            if 52 <= x <= 202:
                line(d, [(x, y), (x, y + 16)], wall_d, 1)
    # 主题点缀
    rnd = random.Random(hash(theme) & 0xFFFF)
    if theme == "tree":
        for _ in range(10):
            x = rnd.randrange(56, 200)
            y = rnd.randrange(100, 196)
            d.rectangle((x * SS, y * SS, (x + 4) * SS, (y + 3) * SS), fill=c((110, 140, 74)))
    elif theme == "river":
        for _ in range(6):
            y = rnd.randrange(100, 196)
            line(d, [(52, y), (206, y + 3)], acc, 1)
    elif theme == "beast":
        for _ in range(5):
            x = rnd.randrange(60, 190)
            y = rnd.randrange(104, 190)
            line(d, [(x, y), (x + 10, y + 5), (x + 5, y + 10)], acc, 1)
    else:
        for _ in range(6):
            x = rnd.randrange(60, 190)
            y = rnd.randrange(104, 190)
            rrect(d, x, y, x + 7, y + 7, acc, r=1)
    # 门（拱形）+ 门内光
    poly(d, [(108, 200), (108, 152), (128, 138), (148, 152), (148, 200)], (44, 40, 36))
    poly(d, [(112, 198), (112, 154), (128, 143), (144, 154), (144, 198)],
         (acc[0], acc[1], acc[2], 150))
    poly(d, [(118, 198), (118, 158), (128, 150), (138, 158), (138, 198)],
         (255, 255, 255, 120))
    # 两侧窄窗
    for x in (64, 176):
        rrect(d, x, 120, x + 16, 168, (52, 48, 44), r=2)
        rrect(d, x + 2, 122, x + 14, 166, (acc[0], acc[1], acc[2], 120), r=1)
    # 屋顶：两层（檐 + 坡）+ 瓦片
    poly(d, [(30, 96), (226, 96), (204, 72), (52, 72)], roof)
    # 檐口：比屋顶暗一档，做出厚度
    poly(d, [(26, 92), (230, 92), (226, 100), (30, 100)], t["wall_d"])
    poly(d, [(30, 100), (226, 100), (218, 106), (38, 106)], (0, 0, 0, 40))
    for i in range(9):
        x = 40 + i * 22
        line(d, [(x, 74), (x, 96)], (0, 0, 0, 60), 1)
    poly(d, [(52, 72), (204, 72), (128, 26)], roof)
    for i in range(7):
        x = 58 + i * 22
        line(d, [(x, 70), (128 + (x - 128) * 0.2, 30)], (0, 0, 0, 55), 1)
    # 屋脊高光
    line(d, [(128, 26), (52, 72)], acc, 1)
    line(d, [(128, 26), (204, 72)], acc, 1)
    # 顶饰
    if theme == "tree":
        for (x, y, r) in ((128, 16, 12), (112, 22, 9), (144, 22, 9)):
            ell(d, x - r, y - r, x + r, y + r, (110, 160, 74))
        ell(d, 122, 8, 134, 18, (150, 196, 100))
    elif theme == "river":
        poly(d, [(120, 20), (136, 20), (140, 4), (116, 4)], (150, 210, 240))
        poly(d, [(124, 20), (132, 20), (134, 8), (122, 8)], (222, 244, 255))
    elif theme == "beast":
        ell(d, 112, 2, 144, 26, (232, 220, 190))
        ell(d, 118, 8, 126, 18, (60, 54, 44))
        ell(d, 130, 8, 138, 18, (60, 54, 44))
        poly(d, [(114, 6), (104, -6), (112, -8), (120, 4)], (232, 220, 190))
        poly(d, [(142, 6), (152, -6), (144, -8), (136, 4)], (232, 220, 190))
    else:
        for r in (14, 9):
            d.ellipse(((128 - r) * SS, (14 - r) * SS, (128 + r) * SS, (14 + r) * SS),
                      outline=c(acc), width=SS)
        poly(d, [(128, 4), (136, 14), (128, 24), (120, 14)], (222, 205, 255))
    # 外描边（整体一圈暗边，像素画收边）
    return big


if __name__ == "__main__":
    main()
