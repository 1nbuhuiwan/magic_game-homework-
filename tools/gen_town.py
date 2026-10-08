"""小镇与房间的美术。

和 gen_art_pixel.py 同一套规矩：先在小画布上按 1:1 画（不抗锯齿），
再用 NEAREST 整数倍放大，最后交给 Sprite3D + pixel_size 落到世界坐标。

**尺寸是算出来的，不是画多大算多大：**

    1 个环境美术像素 = 0.044 世界单位
    角色高 1.56 米 ≈ 35 个美术像素

所以桌子画 20 像素高（0.88 米），房子画 96 像素高（4.2 米）。
之前一版没算这一步，画出来的桌子比人还高。

用法：python3 tools/gen_town.py
规格见 docs/美术标准.md 的「小镇与室内」一节。
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from PIL import ImageDraw                 # noqa: E402

from gen_art_pixel import (               # noqa: E402
    OUT_DIR, WOOD, WOOD_D, WOOD_L,
    STONE, STONE_D, STONE_L, _art, _box, _ink_outline, _save,
)


# ── 调色板 ─────────────────────────────────────────────────────────────
# 木色石色直接沿用野外的，只额外补房子和布料。

PLASTER = (224, 210, 180, 255)
PLASTER_D = (186, 168, 138, 255)
PLASTER_L = (244, 236, 214, 255)

ROOFS = {
    "red": ((178, 78, 62, 255), (126, 52, 44, 255), (214, 112, 88, 255)),
    "blue": ((74, 96, 140, 255), (48, 64, 100, 255), (104, 132, 178, 255)),
    "green": ((84, 118, 76, 255), (56, 82, 52, 255), (116, 156, 100, 255)),
}

GLASS = (120, 176, 206, 255)
GLASS_L = (176, 220, 240, 255)
GLOW = (246, 206, 128, 255)

CLOTH = (186, 84, 92, 255)
CLOTH_D = (140, 58, 70, 255)
CLOTH_L = (216, 128, 132, 255)
LINEN = (238, 232, 220, 255)
LINEN_D = (198, 190, 176, 255)


def house_wall() -> None:
    """外墙抹灰。画布 64x64，四方连续 —— 贴到立方体的四个侧面上。"""
    img, d = _art(64, 64)
    d.rectangle(_box(0, 0, 64, 64), fill=PLASTER)
    rng = 12345
    for _ in range(60):                       # 抹灰的斑驳
        rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
        x = 2 + rng % 60
        rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF
        y = 2 + rng % 60
        d.point((x, y), fill=PLASTER_D if rng % 2 else PLASTER_L)
    for y in (0, 32):                          # 两道灰缝，接缝处对得上
        d.line([(0, y), (63, y)], fill=PLASTER_D)
    _save(img, 2, OUT_DIR / "house_wall.png")


def house_roof() -> None:
    """屋瓦。画布 64x64，四方连续。画成灰阶，颜色靠材质 albedo_color 染。"""
    img, d = _art(64, 64)
    d.rectangle(_box(0, 0, 64, 64), fill=(196, 196, 196, 255))
    for row in range(4):                       # 一排排瓦片，错缝
        y = row * 16
        for i in range(5):
            x = i * 16 - (8 if row % 2 else 0)
            d.rectangle(_box(x + 1, y + 1, x + 15, y + 15), fill=(226, 226, 226, 255))
            d.line([(x, y), (x + 15, y)], fill=(150, 150, 150, 255))
            d.line([(x, y), (x, y + 15)], fill=(166, 166, 166, 255))
            d.line([(x + 15, y), (x + 15, y + 15)], fill=(140, 140, 140, 255))
    _save(img, 2, OUT_DIR / "house_roof.png")


def house_door() -> None:
    """门。画布 32x48。"""
    img, d = _art(32, 48)
    d.rectangle(_box(0, 0, 32, 48), fill=WOOD_D)
    d.rectangle(_box(2, 2, 30, 48), fill=WOOD)
    for x in (2, 11, 20):
        d.line([(x, 2), (x, 47)], fill=WOOD_D)
        d.line([(x + 1, 2), (x + 1, 47)], fill=WOOD_L)
    d.rectangle(_box(2, 2, 30, 5), fill=WOOD_L)
    d.ellipse(_box(22, 24, 27, 29), fill=(232, 200, 120, 255))
    _save(_ink_outline(img), 2, OUT_DIR / "house_door.png")


def house_window() -> None:
    """窗。画布 32x32，里面透出暖光。"""
    img, d = _art(32, 32)
    d.rectangle(_box(0, 0, 32, 32), fill=WOOD_D)
    d.rectangle(_box(3, 3, 29, 29), fill=GLOW)
    d.rectangle(_box(3, 3, 29, 13), fill=GLASS_L)
    d.line([(16, 3), (16, 28)], fill=WOOD_D)
    d.line([(3, 16), (28, 16)], fill=WOOD_D)
    _save(_ink_outline(img), 2, OUT_DIR / "house_window.png")


# ── 镇上零碎 ───────────────────────────────────────────────────────────


def well() -> None:
    """水井。画布 30x34 → 1.32 x 1.50 米。"""
    img, d = _art(30, 34)
    d.rectangle(_box(5, 20, 25, 32), fill=STONE_D)
    d.rectangle(_box(5, 20, 25, 23), fill=STONE_L)
    for x in (10, 15, 20):
        d.line([(x, 23), (x, 31)], fill=STONE)
    d.rectangle(_box(8, 18, 22, 22), fill=(38, 46, 62, 255))
    d.rectangle(_box(9, 19, 21, 21), fill=(58, 74, 96, 255))
    for x in (5, 22):
        d.rectangle(_box(x, 4, x + 3, 20), fill=WOOD)
        d.line([(x, 4), (x, 19)], fill=WOOD_L)
    d.polygon([(1, 9), (15, 0), (29, 9)], fill=(150, 70, 58, 255))
    d.polygon([(15, 0), (29, 9), (15, 9)], fill=(112, 50, 44, 255))
    d.rectangle(_box(2, 8, 28, 11), fill=WOOD_D)
    d.rectangle(_box(13, 11, 18, 16), fill=WOOD_D)
    d.rectangle(_box(14, 12, 17, 15), fill=WOOD)
    _save(_ink_outline(img), 2, OUT_DIR / "well.png")


def fence() -> None:
    """木栅栏。画布 30x22 → 1.32 x 0.97 米。"""
    img, d = _art(30, 22)
    for x in (1, 12, 23):
        d.rectangle(_box(x, 3, x + 4, 21), fill=WOOD)
        d.polygon([(x, 4), (x + 2, 1), (x + 4, 4)], fill=WOOD_L)
        d.line([(x + 3, 3), (x + 3, 20)], fill=WOOD_D)
    for y in (7, 14):
        d.rectangle(_box(0, y, 30, y + 3), fill=WOOD_L)
        d.line([(0, y + 3), (29, y + 3)], fill=WOOD_D)
    _save(_ink_outline(img), 2, OUT_DIR / "fence.png")


def signpost() -> None:
    """路牌。画布 24x34 → 1.06 x 1.50 米。"""
    img, d = _art(24, 34)
    d.rectangle(_box(10, 10, 14, 32), fill=WOOD)
    d.line([(13, 10), (13, 31)], fill=WOOD_D)
    d.rectangle(_box(1, 4, 23, 17), fill=WOOD_L)
    d.rectangle(_box(1, 4, 23, 7), fill=WOOD)
    d.rectangle(_box(1, 14, 23, 17), fill=WOOD)
    d.line([(3, 10), (20, 10)], fill=WOOD_D)
    d.line([(3, 12), (16, 12)], fill=WOOD_D)
    d.polygon([(23, 4), (24, 10), (23, 17)], fill=WOOD)
    _save(_ink_outline(img), 2, OUT_DIR / "signpost.png")


def barrel() -> None:
    """木桶。画布 18x20 → 0.79 x 0.88 米。"""
    img, d = _art(18, 20)
    d.ellipse(_box(1, 1, 17, 7), fill=WOOD_L)
    d.rectangle(_box(1, 3, 17, 17), fill=WOOD)
    d.rectangle(_box(12, 3, 17, 17), fill=WOOD_D)
    d.ellipse(_box(1, 14, 17, 19), fill=WOOD_D)
    for y in (6, 13):
        d.rectangle(_box(0, y, 18, y + 2), fill=STONE_D)
        d.line([(0, y), (17, y)], fill=STONE_L)
    _save(_ink_outline(img), 2, OUT_DIR / "barrel.png")


def crate() -> None:
    """木箱。画布 16x15 → 0.70 x 0.66 米。"""
    img, d = _art(16, 15)
    d.rectangle(_box(0, 3, 16, 14), fill=WOOD)
    d.polygon([(0, 3), (5, 0), (15, 0), (15, 3)], fill=WOOD_L)
    d.polygon([(0, 3), (5, 0), (5, 11), (0, 14)], fill=WOOD_L)
    d.line([(15, 3), (15, 13)], fill=WOOD_D)
    d.line([(1, 4), (15, 13)], fill=WOOD_D)
    d.line([(15, 4), (1, 13)], fill=WOOD_D)
    _save(_ink_outline(img), 2, OUT_DIR / "crate.png")


# ── 室内 ───────────────────────────────────────────────────────────────


def wood_floor() -> None:
    """木地板。画布 64x64，四方连续（64 能被行高整除才接得上）。"""
    img, d = _art(64, 64)
    d.rectangle(_box(0, 0, 64, 64), fill=(164, 118, 74, 255))
    row = 0
    for y in range(0, 64, 16):
        if row % 2 == 1:
            d.rectangle(_box(0, y, 64, y + 16), fill=(150, 106, 66, 255))
        d.line([(0, y), (63, y)], fill=(110, 74, 46, 255))
        d.line([(0, y + 1), (63, y + 1)], fill=(190, 146, 98, 255))
        seam = 16 if row % 2 == 0 else 48
        d.line([(seam, y), (seam, y + 15)], fill=(110, 74, 46, 255))
        row += 1
    _save(img, 2, OUT_DIR / "room_floor.png")


def room_wall() -> None:
    """室内木墙。画布 64x62 → 2.82 x 2.73 米，左右两头能接上。"""
    img, d = _art(64, 62)
    d.rectangle(_box(0, 0, 64, 62), fill=(126, 92, 62, 255))
    for x in range(0, 64, 8):
        d.line([(x, 0), (x, 61)], fill=(96, 68, 46, 255))
        d.line([(x + 1, 0), (x + 1, 61)], fill=(150, 114, 78, 255))
    d.rectangle(_box(0, 0, 64, 7), fill=(104, 76, 52, 255))
    d.line([(0, 7), (63, 7)], fill=(74, 52, 36, 255))
    d.rectangle(_box(0, 52, 64, 62), fill=(96, 100, 112, 255))
    d.rectangle(_box(0, 52, 64, 55), fill=(132, 136, 148, 255))
    _save(_ink_outline(img), 2, OUT_DIR / "room_wall.png")


def bed() -> None:
    """床。画布 48x28 → 2.11 x 1.23 米。"""
    img, d = _art(48, 28)
    d.rectangle(_box(2, 5, 46, 26), fill=WOOD_D)
    d.rectangle(_box(4, 4, 44, 23), fill=LINEN)
    d.rectangle(_box(4, 16, 44, 23), fill=CLOTH)
    d.rectangle(_box(4, 16, 44, 18), fill=CLOTH_L)
    d.line([(4, 23), (43, 23)], fill=CLOTH_D)
    d.rectangle(_box(5, 2, 18, 10), fill=(255, 255, 255, 255))
    d.line([(5, 9), (17, 9)], fill=LINEN_D)
    d.rectangle(_box(1, 0, 5, 27), fill=WOOD)
    d.line([(1, 0), (1, 26)], fill=WOOD_L)
    d.rectangle(_box(43, 2, 47, 27), fill=WOOD_D)
    _save(_ink_outline(img), 2, OUT_DIR / "bed.png")


def table() -> None:
    """木桌。画布 34x20 → 1.50 x 0.88 米。"""
    img, d = _art(34, 20)
    d.polygon([(0, 7), (17, 1), (33, 7), (17, 13)], fill=WOOD_L)
    d.polygon([(17, 13), (33, 7), (33, 10), (17, 16)], fill=WOOD)
    d.polygon([(0, 7), (17, 13), (17, 16), (0, 10)], fill=WOOD_D)
    for x in (3, 27):
        d.rectangle(_box(x, 11, x + 3, 19), fill=WOOD_D)
        d.line([(x, 11), (x, 18)], fill=WOOD)
    _save(_ink_outline(img), 2, OUT_DIR / "table.png")


def table_candle() -> None:
    """桌上放着蜡烛。画布 34x28 → 1.50 x 1.23 米。

    蜡烛和桌子画在同一张图里：分成两个精灵的话，广告牌各自转向相机，
    相机一动蜡烛就会从桌面上飘出去。画布比空桌高 8 像素，就是蜡烛的高度。
    """
    img, d = _art(34, 28)
    for x in (3, 27):                                    # 桌腿
        d.rectangle(_box(x, 19, x + 3, 27), fill=WOOD_D)
        d.line([(x, 19), (x, 26)], fill=WOOD)
    d.polygon([(0, 15), (17, 9), (33, 15), (17, 21)], fill=WOOD_L)   # 桌面
    d.polygon([(17, 21), (33, 15), (33, 18), (17, 24)], fill=WOOD)
    d.polygon([(0, 15), (17, 21), (17, 24), (0, 18)], fill=WOOD_D)
    # 蜡烛：底座压在第 15 行（桌面中心），往上立
    cx = 17
    d.ellipse(_box(cx - 4, 12, cx + 4, 16), fill=STONE_D)
    d.ellipse(_box(cx - 3, 12, cx + 3, 15), fill=STONE_L)
    d.rectangle(_box(cx - 1, 9, cx + 1, 13), fill=STONE)
    d.rectangle(_box(cx - 2, 4, cx + 2, 10), fill=(240, 234, 216, 255))
    d.rectangle(_box(cx - 2, 4, cx - 1, 10), fill=(255, 252, 240, 255))
    d.polygon([(cx, 0), (cx + 2, 2), (cx, 4), (cx - 2, 2)], fill=GLOW)
    _save(_ink_outline(img), 2, OUT_DIR / "table_candle.png")


def bookshelf() -> None:
    """书架。画布 26x42 → 1.14 x 1.85 米。"""
    img, d = _art(26, 42)
    d.rectangle(_box(0, 0, 26, 42), fill=WOOD_D)
    d.rectangle(_box(2, 2, 24, 40), fill=(88, 62, 42, 255))
    colors = [(178, 74, 68, 255), (74, 108, 158, 255), (96, 148, 96, 255),
              (196, 152, 74, 255), (140, 96, 170, 255)]
    for shelf in range(3):
        top = 8 + shelf * 11 + 6
        d.rectangle(_box(2, top, 24, top + 2), fill=WOOD)
        x = 4
        i = shelf * 2
        while x < 22:
            w = 2 + (i % 2)
            h = 4 + (i % 4)
            d.rectangle(_box(x, top - h, x + w, top), fill=colors[i % 5])
            x += w + 1
            i += 1
    _save(_ink_outline(img), 2, OUT_DIR / "bookshelf.png")


def rug() -> None:
    """圆地毯。画布 44x26 → 1.94 x 1.14 米。"""
    img, d = _art(44, 26)
    d.ellipse(_box(0, 0, 44, 26), fill=CLOTH_D)
    d.ellipse(_box(4, 3, 40, 23), fill=CLOTH)
    d.ellipse(_box(10, 6, 34, 20), fill=CLOTH_L)
    d.ellipse(_box(16, 9, 28, 17), fill=CLOTH)
    _save(img, 2, OUT_DIR / "rug.png")


def candle() -> None:
    """烛台。画布 10x16 → 0.44 x 0.70 米。"""
    img, d = _art(10, 16)
    d.ellipse(_box(1, 13, 9, 16), fill=STONE_D)
    d.rectangle(_box(4, 8, 6, 15), fill=STONE)
    d.rectangle(_box(2, 11, 8, 13), fill=STONE_L)
    d.rectangle(_box(4, 3, 7, 8), fill=(240, 234, 216, 255))
    d.polygon([(5, 0), (7, 2), (5, 4), (3, 2)], fill=GLOW)
    _save(_ink_outline(img), 2, OUT_DIR / "candle.png")


def room_wall_window() -> None:
    """带窗的墙。画布 64x62，和 room_wall 完全一样，只是中间开了扇窗。

    **窗必须画在墙里，不能做成另一个精灵。**
    广告牌会各自转向相机，相机又跟着人走 —— 两个精灵叠着放，
    移动时窗就会沿着墙滑走。只有画在同一张贴图里才不会脱开。
    """
    img, d = _art(64, 62)
    d.rectangle(_box(0, 0, 64, 62), fill=(126, 92, 62, 255))
    for x in range(0, 64, 8):
        d.line([(x, 0), (x, 61)], fill=(96, 68, 46, 255))
        d.line([(x + 1, 0), (x + 1, 61)], fill=(150, 114, 78, 255))
    d.rectangle(_box(0, 0, 64, 7), fill=(104, 76, 52, 255))
    d.line([(0, 7), (63, 7)], fill=(74, 52, 36, 255))
    d.rectangle(_box(0, 52, 64, 62), fill=(96, 100, 112, 255))
    d.rectangle(_box(0, 52, 64, 55), fill=(132, 136, 148, 255))
    # 窗
    d.rectangle(_box(18, 14, 46, 42), fill=WOOD_D)
    d.rectangle(_box(20, 16, 44, 40), fill=GLASS)
    d.rectangle(_box(20, 16, 44, 26), fill=GLASS_L)
    d.line([(31, 16), (31, 39)], fill=WOOD_D)
    d.line([(20, 28), (43, 28)], fill=WOOD_D)
    d.line([(19, 15), (44, 15)], fill=WOOD_L)
    _save(_ink_outline(img), 2, OUT_DIR / "room_wall_window.png")


def door_mat() -> None:
    """门口的垫子。画布 20x12 → 0.88 x 0.53 米。"""
    img, d = _art(20, 12)
    d.rectangle(_box(0, 0, 20, 12), fill=(150, 118, 78, 255))
    d.rectangle(_box(2, 2, 18, 10), fill=(120, 92, 60, 255))
    for y in range(3, 10, 3):
        d.line([(3, y), (16, y)], fill=(168, 134, 92, 255))
    _save(img, 2, OUT_DIR / "door_mat.png")


def path() -> None:
    """土路。画布 64x64，四方连续：斑点不碰边，接缝才看不出来。"""
    img, d = _art(64, 64)
    d.rectangle(_box(0, 0, 64, 64), fill=(170, 144, 104, 255))
    seed = 7
    for _ in range(70):
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        x = 4 + seed % 54
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        y = 4 + seed % 54
        r = 1 + seed % 3
        tone = (190, 164, 122, 255) if seed % 2 == 0 else (146, 120, 86, 255)
        d.ellipse(_box(x, y, x + r * 2, y + r), fill=tone)
    _save(img, 2, OUT_DIR / "path.png")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    house_wall()
    house_roof()
    house_door()
    house_window()
    well()
    fence()
    signpost()
    barrel()
    crate()
    wood_floor()
    room_wall()
    room_wall_window()
    bed()
    table()
    table_candle()
    bookshelf()
    rug()
    candle()
    door_mat()
    path()
    print("done")


if __name__ == "__main__":
    main()
