"""选人界面的场景：石头房间。

照着参考图的画法重画，不是套图：

* 砖墙 —— 错缝砖，每块砖有上亮下暗的两个面，越靠上越暗（室内光从下打上来）
* 地板 —— 用**灭点透视**画的方格砖，越远越窄越密
* 左侧石台 —— 蓝袍法师站的那个
* 墙上的青苔和藤蔓、四周的金属边框

输出 512x288（16:9），再放大一倍存成 1024x576，和参考图同尺寸。

用法：由 tools/gen_art*.py 调用。
"""

import math
import random

from PIL import Image, ImageDraw

## 房间配色。整体偏冷灰，地板偏暖褐，这样人物（高饱和）才跳得出来。
WALL_DARK = (58, 62, 74)
WALL_MID = (86, 92, 104)
WALL_LIGHT = (118, 126, 140)
WALL_EDGE = (44, 46, 56)
MORTAR = (40, 42, 52)

FLOOR_DARK = (96, 68, 48)
FLOOR_MID = (128, 92, 64)
FLOOR_LIGHT = (156, 116, 82)
FLOOR_LINE = (74, 52, 38)

STONE_DARK = (92, 92, 102)
STONE_MID = (132, 134, 146)
STONE_LIGHT = (176, 178, 190)

MOSS_DARK = (54, 96, 52)
MOSS_MID = (78, 130, 64)
MOSS_LIGHT = (112, 168, 82)

FRAME_DARK = (34, 34, 42)
FRAME_MID = (74, 76, 88)
FRAME_LIGHT = (140, 144, 158)

W, H = 512, 288
HORIZON = 182


def _d(img):
    return ImageDraw.Draw(img)


def _wall(img: Image.Image) -> None:
    """石砖墙。每块砖画上亮下暗两个面，最上面几行压暗。"""
    d = _d(img)
    d.rectangle((0, 0, W, HORIZON), fill=WALL_MID)
    brick_w, brick_h = 58, 26
    rows = HORIZON // brick_h + 2
    for r in range(rows):
        y = r * brick_h
        offset = (brick_w // 2) if r % 2 else 0
        # 越靠上越暗：模拟室内光从下方（地板反光）打上来
        shade = 0.62 + 0.38 * (r / float(rows))
        base = tuple(int(c * shade) for c in WALL_MID)
        top = tuple(int(c * (shade + 0.12)) for c in WALL_LIGHT)
        bottom = tuple(int(c * (shade - 0.08)) for c in WALL_DARK)
        for c in range(-1, W // brick_w + 2):
            x0 = c * brick_w + offset
            x1 = x0 + brick_w - 3
            d.rectangle((x0, y + 2, x1, y + brick_h - 3), fill=base)
            d.rectangle((x0, y + 2, x1, y + 9), fill=top)
            d.rectangle((x0, y + brick_h - 9, x1, y + brick_h - 3), fill=bottom)
    # 砖缝：横缝 + 竖缝。少了竖缝，墙就是一条条长板
    for r in range(rows):
        y = r * brick_h
        d.line((0, y, W, y), fill=MORTAR)
        offset = (brick_w // 2) if r % 2 else 0
        for c in range(-1, W // brick_w + 2):
            x = c * brick_w + offset - 2
            d.line((x, y, x, y + brick_h), fill=MORTAR)


def _floor(img: Image.Image) -> None:
    """灭点透视的方格地砖。越远越窄越密。"""
    d = _d(img)
    vx, vy = W * 0.5, HORIZON
    d.rectangle((0, HORIZON, W, H), fill=FLOOR_MID)
    rows = 13
    for r in range(rows):
        t0 = (r / float(rows)) ** 2.4
        t1 = ((r + 1) / float(rows)) ** 2.4
        y0 = vy + (H - vy) * t0
        y1 = vy + (H - vy) * t1
        # 这一行的砖宽按深度缩放
        scale = 0.22 + 0.78 * t1
        tile_w = 30 * scale
        shade = 0.66 + 0.34 * t1
        fill = tuple(int(c * shade) for c in FLOOR_MID)
        for c in range(-12, 26):
            x0 = vx + (c - 0.5) * tile_w
            x1 = x0 + tile_w
            if (c + r) % 2 == 0:
                d.rectangle((x0, y0, x1, y1), fill=tuple(int(c2 * 1.08) for c2 in fill))
            else:
                d.rectangle((x0, y0, x1, y1), fill=fill)
            d.line((x0, y0, x0, y1), fill=FLOOR_LINE)
        d.line((0, y0, W, y0), fill=FLOOR_LINE)
    # 地板和墙的交界压一条暗线
    d.line((0, HORIZON - 2, W, HORIZON - 2), fill=WALL_EDGE)
    d.line((0, HORIZON, W, HORIZON), fill=FLOOR_LINE)


def _pedestal(img: Image.Image) -> None:
    """左下角的石台，参考图里蓝袍法师站在上面。"""
    d = _d(img)
    x0, x1 = 26, 168
    top, bottom = 196, 254
    # 地面投影
    d.polygon([(x0 - 6, bottom), (x1 + 10, bottom), (x1 + 4, bottom + 14), (x0 - 12, bottom + 10)],
              fill=(64, 46, 34, 255))
    # 顶面（往前下方斜一点，有点立体感）
    d.polygon([(x0 + 6, top - 8), (x1 + 6, top - 8), (x1, top), (x0, top)], fill=STONE_LIGHT)
    d.polygon([(x0, top), (x1, top), (x1, bottom), (x0, bottom)], fill=STONE_MID)
    d.rectangle((x0, bottom - 10, x1, bottom), fill=STONE_DARK)
    d.rectangle((x0, top, x0 + 6, bottom), fill=STONE_DARK)
    d.rectangle((x1 - 6, top, x1, bottom), fill=STONE_DARK)
    # 砖缝
    for y in range(top + 18, bottom - 8, 18):
        d.line((x0 + 4, y, x1 - 4, y), fill=STONE_DARK)
    for x in range(x0 + 34, x1 - 8, 44):
        d.line((x, top + 10, x, bottom - 10), fill=STONE_DARK)


def _moss(img: Image.Image, rng: random.Random) -> None:
    """墙上的青苔和水渍。散着放，别太整齐。"""
    d = _d(img)
    for _ in range(12):
        # 只长在靠墙根和靠边的地方
        x = rng.choice([rng.uniform(10, 150), rng.uniform(W - 150, W - 10)])
        y = rng.uniform(HORIZON - 70, HORIZON - 6)
        r = rng.uniform(9, 20)
        d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.55), fill=MOSS_DARK)
        d.ellipse((x - r * 0.75, y - r * 0.5, x + r * 0.8, y + r * 0.35), fill=MOSS_MID)
        d.ellipse((x - r * 0.4, y - r * 0.35, x + r * 0.35, y + r * 0.15), fill=MOSS_LIGHT)


def _torch_glow(img: Image.Image) -> None:
    """中上方一团暖光，和参考图里墙上的亮斑呼应。"""
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = _d(glow)
    for i in range(16):
        t = i / 15.0
        r = 150 - 138 * t
        a = int(10 + 26 * t)
        d.ellipse((W * 0.5 - r, 40 - r * 0.7, W * 0.5 + r, 40 + r * 0.7),
                  fill=(255, 226, 170, a))
    img.alpha_composite(glow)


def _frame(img: Image.Image) -> None:
    """四周的金属边框，四角加铆钉。"""
    d = _d(img)
    t = 9
    d.rectangle((0, 0, W, t), fill=FRAME_MID)
    d.rectangle((0, H - t, W, H), fill=FRAME_DARK)
    d.rectangle((0, 0, t, H), fill=FRAME_MID)
    d.rectangle((W - t, 0, W, H), fill=FRAME_DARK)
    d.rectangle((0, 0, W, 3), fill=FRAME_LIGHT)
    d.rectangle((0, 0, 3, H), fill=FRAME_LIGHT)
    d.rectangle((0, H - t, W, H - t + 2), fill=(22, 22, 28))
    d.rectangle((W - t, 0, W - t + 2, H), fill=(22, 22, 28))
    for cx, cy in ((t + 6, t + 6), (W - t - 6, t + 6), (t + 6, H - t - 6), (W - t - 6, H - t - 6)):
        d.ellipse((cx - 5, cy - 5, cx + 5, cy + 5), fill=FRAME_MID)
        d.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=FRAME_LIGHT)
        d.ellipse((cx - 1, cy - 1, cx + 1, cy + 1), fill=FRAME_DARK)


def room() -> Image.Image:
    img = Image.new("RGBA", (W, H), WALL_MID)
    rng = random.Random(20261004)
    _wall(img)
    _floor(img)
    _pedestal(img)
    _moss(img, rng)
    _torch_glow(img)
    _frame(img)
    return img


def banner() -> Image.Image:
    """顶上那块深色招牌（"选择你的魔法师祝福"写在上面）。"""
    w, h = 200, 42
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = _d(img)
    d.rectangle((2, 2, w - 3, h - 3), fill=(38, 36, 48, 255))
    d.rectangle((5, 5, w - 6, h - 6), fill=(58, 56, 72, 255))
    d.rectangle((2, 2, w - 3, 7), fill=(120, 122, 138, 255))
    d.rectangle((2, h - 8, w - 3, h - 3), fill=(24, 23, 32, 255))
    # 两枚铜币
    for cx in (16, w - 16):
        d.ellipse((cx - 9, h // 2 - 9, cx + 9, h // 2 + 9), fill=(196, 150, 58, 255))
        d.ellipse((cx - 6, h // 2 - 6, cx + 6, h // 2 + 6), fill=(232, 196, 96, 255))
    return img


def tile_mark() -> Image.Image:
    """脚下的站位方块（透视菱形）。"""
    img = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = _d(img)
    d.polygon([(32, 1), (62, 15), (32, 30), (2, 15)], fill=(206, 186, 128, 255))
    d.polygon([(32, 5), (56, 15), (32, 26), (8, 15)], fill=(104, 96, 68, 255))
    return img


def nun() -> Image.Image:
    """祈祷的修女。黑修女服 + 白头巾 + 合十的手。32x44 画布。"""
    img = Image.new("RGBA", (32, 44), (0, 0, 0, 0))
    d = _d(img)
    habit, habit_l = (44, 42, 52, 255), (70, 68, 84, 255)
    veil, veil_d = (238, 238, 244, 255), (196, 196, 208, 255)
    skin, skin_d = (240, 206, 172, 255), (206, 168, 136, 255)
    # 长袍
    d.polygon([(8, 14), (24, 14), (30, 43), (2, 43)], fill=habit)
    d.polygon([(17, 14), (24, 14), (30, 43), (17, 43)], fill=(32, 30, 38, 255))
    d.polygon([(2, 40), (30, 40), (30, 43), (2, 43)], fill=habit_l)
    d.line((13, 20, 11, 40), fill=(30, 28, 36, 255))
    d.line((21, 22, 23, 40), fill=(30, 28, 36, 255))
    # 合十的手
    d.polygon([(12, 20), (19, 20), (20, 30), (11, 30)], fill=skin)
    d.rectangle((15, 17, 16, 30), fill=skin_d)
    # 头巾
    d.polygon([(9, 16), (23, 16), (25, 6), (7, 6)], fill=habit)
    d.ellipse((7, 1, 25, 21), fill=veil)
    d.ellipse((10, 6, 22, 18), fill=skin)
    d.ellipse((8, 2, 24, 12), fill=veil)
    d.rectangle((11, 3, 21, 5), fill=veil_d)
    # 闭着的眼
    d.line((12, 12, 15, 12), fill=(58, 50, 58, 255))
    d.line((17, 12, 20, 12), fill=(58, 50, 58, 255))
    return img


def night_sky() -> Image.Image:
    """主界面的夜空底。上深下浅的渐变 + 散星 + 四芒星。"""
    w, h = 256, 144
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    for y in range(h):
        k = y / float(h)
        r, g, b = int(20 + 26 * k), int(16 + 18 * k), int(46 + 34 * k)
        for x in range(w):
            px[x, y] = (r, g, b, 255)
    d = _d(img)
    rng = random.Random(7)
    for _ in range(220):
        x, y = int(rng.uniform(1, w - 2)), int(rng.uniform(1, h - 2))
        a = int(rng.uniform(70, 235))
        img.putpixel((x, y), (rng.choice([220, 255, 190]),
                              rng.choice([220, 240, 210]), 255, a))
    for cx, cy, s in ((36, 24, 5), (214, 30, 4), (120, 16, 3), (176, 96, 3), (58, 108, 3)):
        d.polygon([(cx, cy - s * 2), (cx + s // 2, cy - s // 2), (cx + s * 2, cy),
                   (cx + s // 2, cy + s // 2), (cx, cy + s * 2),
                   (cx - s // 2, cy + s // 2), (cx - s * 2, cy),
                   (cx - s // 2, cy - s // 2)], fill=(255, 244, 210, 235))
    return img


def card_frame() -> Image.Image:
    """卡片外框。画成浅色，用 modulate 染成各属性色。108x180 → 216x360。"""
    w, h = 108, 180
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = _d(img)
    d.rectangle((0, 0, w - 1, h - 1), fill=(16, 14, 24, 235))
    d.rectangle((4, 4, w - 5, h - 5), fill=(255, 255, 255, 255))
    d.rectangle((7, 7, w - 8, h - 8), fill=(30, 26, 44, 245))
    d.rectangle((7, 7, w - 8, 10), fill=(255, 255, 255, 120))
    for cx, cy in ((9, 9), (w - 10, 9), (9, h - 10), (w - 10, h - 10)):
        d.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=(255, 255, 255, 235))
        d.ellipse((cx - 1, cy - 1, cx + 1, cy + 1), fill=(60, 54, 76, 255))
    d.polygon([(w // 2, 2), (w // 2 + 6, 8), (w // 2, 14), (w // 2 - 6, 8)],
              fill=(255, 255, 255, 250))
    return img


def generate(out_dir) -> None:
    ui = out_dir / "ui"
    ui.mkdir(parents=True, exist_ok=True)
    room().resize((W * 2, H * 2), Image.NEAREST).save(ui / "room_bg.png")
    banner().resize((400, 84), Image.NEAREST).save(ui / "banner.png")
    tile_mark().resize((128, 64), Image.NEAREST).save(ui / "tile_mark.png")
    nun().resize((128, 176), Image.NEAREST).save(ui / "nun.png")
    night_sky().resize((W * 2, H * 2), Image.NEAREST).save(ui / "night_bg.png")
    card_frame().resize((216, 360), Image.NEAREST).save(ui / "card_frame.png")
    print("wrote menu scenes")
