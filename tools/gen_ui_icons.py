"""界面图标：魔法师头像 + 队伍四个技能。

单独放一个模块是因为**两种画风都要用**。图标是屏幕空间的东西，
不参与"美术像素要和场景对齐"那条约束，所以画一次两边共用。

尺寸都是"小图 ×2 放大"，让像素格子看得见：
    头像 48x48 → 96x96
    技能 40x40 → 80x80

用法由 tools/gen_art*.py 调用，不用单独跑。
"""

from pathlib import Path

from PIL import Image, ImageDraw

INK = (26, 21, 32, 255)
WHITE = (240, 244, 250, 255)
SKIN = (240, 200, 158, 255)
SKIN_D = (198, 152, 112, 255)
HAIR = (96, 62, 48, 255)

## 每位法师四色：长袍、暗面、装饰、胡子。
MAGE_COLORS = {
    "arcane": ((92, 82, 178), (60, 52, 126), (168, 152, 240), (196, 190, 210)),
    "fire": ((196, 82, 58), (146, 52, 40), (250, 186, 104), (214, 128, 62)),
    "ice": ((108, 158, 214), (68, 110, 168), (204, 236, 255), (228, 238, 248)),
    "wind": ((96, 184, 168), (56, 132, 124), (196, 246, 232), (168, 156, 96)),
}

## 属性中文名和卡片上的数值（攻击 / 防御 / 速度）。
MAGE_INFO = {
    "fire": ("炎狱法师", (85, 40, 60)),
    "ice": ("霜寒法师", (70, 65, 55)),
    "wind": ("疾风法师", (65, 45, 95)),
    "arcane": ("暗影法师", (90, 70, 75)),
}


def _opaque(rgb):
    return (rgb[0], rgb[1], rgb[2], 255)


def _art(w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _up(img, scale, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((img.width * scale, img.height * scale), Image.NEAREST).save(path)


# ── 头像 ───────────────────────────────────────────────────────────────


def portrait(name: str, colors) -> Image.Image:
    """圆形的魔法师半身像。颜色跟着属性走。"""
    robe, dark, trim, _beard = colors
    img, d = _art(48, 48)
    d.ellipse((0, 0, 47, 47), fill=_opaque(dark))          # 底盘
    d.ellipse((2, 2, 45, 45), fill=_opaque(tuple(int(c * 0.55) for c in robe)))
    # 尖帽
    d.polygon([(18, 26), (30, 26), (26, 6), (22, 8)], fill=_opaque(robe))
    d.polygon([(24, 26), (30, 26), (26, 6), (24, 8)], fill=_opaque(dark))
    d.rectangle((13, 24, 34, 29), fill=_opaque(trim))
    # 脸
    d.rectangle((17, 27, 30, 40), fill=SKIN)
    d.rectangle((17, 27, 23, 33), fill=HAIR)
    d.rectangle((24, 27, 30, 33), fill=HAIR)
    d.point((20, 32), fill=INK)
    d.point((27, 32), fill=INK)
    d.rectangle((26, 36, 30, 40), fill=SKIN_D)
    # 肩膀
    d.polygon([(10, 47), (37, 47), (34, 40), (13, 40)], fill=_opaque(robe))
    d.polygon([(24, 47), (37, 47), (34, 40), (24, 40)], fill=_opaque(dark))
    return img


# ── 技能 ───────────────────────────────────────────────────────────────


def _base_disc(radius_color, trim_color) -> tuple:
    """技能图标的圆形底盘。"""
    img, d = _art(40, 40)
    d.ellipse((0, 0, 39, 39), fill=INK)
    d.ellipse((1, 1, 38, 38), fill=_opaque(trim_color))
    d.ellipse((3, 3, 36, 36), fill=_opaque(radius_color))
    return img, d


def skill_priest() -> Image.Image:
    """牧师：持续回血。十字。"""
    img, d = _base_disc((70, 132, 88), (156, 214, 150))
    d.rectangle((17, 8, 22, 31), fill=WHITE)
    d.rectangle((10, 15, 29, 24), fill=WHITE)
    d.rectangle((17, 8, 18, 31), fill=(206, 226, 206, 255))
    return img


def skill_warrior() -> Image.Image:
    """战士：10 秒增伤。剑。"""
    img, d = _base_disc((172, 62, 56), (240, 150, 120))
    d.polygon([(20, 5), (24, 12), (24, 26), (16, 26), (16, 12)], fill=WHITE)
    d.polygon([(21, 6), (24, 12), (24, 26), (21, 26)], fill=(200, 208, 216, 255))
    d.rectangle((10, 24, 30, 27), fill=(214, 176, 96, 255))   # 护手
    d.rectangle((18, 27, 22, 34), fill=(140, 96, 58, 255))    # 剑柄
    return img


def skill_hero() -> Image.Image:
    """勇者：范围伤害。爆发的四芒星。"""
    img, d = _base_disc((66, 106, 186), (150, 190, 246))
    cx, cy = 19.5, 19.5
    for r, col in ((13, (250, 226, 150, 255)), (8, (255, 250, 226, 255))):
        d.polygon([(cx, cy - r), (cx + r * 0.34, cy - r * 0.34), (cx + r, cy),
                   (cx + r * 0.34, cy + r * 0.34), (cx, cy + r),
                   (cx - r * 0.34, cy + r * 0.34), (cx - r, cy),
                   (cx - r * 0.34, cy - r * 0.34)], fill=col)
    return img


def skill_mage(colors) -> Image.Image:
    """魔法师：按属性换色的星芒。具体技能还没做。"""
    robe, dark, trim, _beard = colors
    img, d = _base_disc(robe, trim)
    cx, cy = 19.5, 19.5
    d.polygon([(cx, cy - 12), (cx + 3, cy - 3), (cx + 12, cy),
               (cx + 3, cy + 3), (cx, cy + 12),
               (cx - 3, cy + 3), (cx - 12, cy),
               (cx - 3, cy - 3)], fill=WHITE)
    d.ellipse((15, 15, 24, 24), fill=_opaque(dark))
    return img


def ring() -> Image.Image:
    """范围技能的扩散圈。32x32 画，2 倍放大成 64x64。"""
    img, d = _art(32, 32)
    d.ellipse((1, 1, 30, 30), outline=(255, 255, 255, 255), width=3)
    d.ellipse((2, 2, 29, 29), outline=(255, 214, 130, 255), width=1)
    return img


def hero(name: str, colors) -> Image.Image:
    """全身像素法师。44x60 画布 → 88x120 贴图。

    照着参考图二那套做的：宽檐尖帽、大胡子、长袍、手持法杖。
    菜单里当立绘用，四属性只换颜色不换形状。
    """
    robe, dark, trim, beard = colors
    hat = tuple(int(c * 0.86) for c in robe)
    wood, wood_d = (128, 90, 56), (94, 64, 40)
    img, d = _art(44, 60)

    # 法杖（在身体后面，所以先画）
    d.rectangle((6, 18, 9, 54), fill=wood)
    d.rectangle((8, 18, 9, 54), fill=wood_d)
    d.ellipse((2, 6, 13, 18), fill=_opaque(trim))
    d.ellipse((4, 8, 11, 15), fill=WHITE)

    # 长袍
    d.polygon([(17, 26), (29, 26), (35, 57), (11, 57)], fill=_opaque(robe))
    d.polygon([(23, 26), (29, 26), (35, 57), (23, 57)], fill=_opaque(dark))
    d.rectangle((14, 39, 32, 43), fill=_opaque(trim))          # 腰带
    d.polygon([(11, 53), (35, 53), (35, 57), (11, 57)], fill=_opaque(trim))
    # 手
    d.rectangle((9, 31, 14, 37), fill=SKIN)
    d.rectangle((29, 31, 35, 37), fill=SKIN)
    # 脚
    d.rectangle((15, 57, 21, 60), fill=(58, 44, 38, 255))
    d.rectangle((25, 57, 31, 60), fill=(58, 44, 38, 255))

    # 头
    d.rectangle((16, 14, 30, 29), fill=SKIN)
    d.rectangle((19, 18, 21, 21), fill=INK)                    # 眼
    d.rectangle((25, 18, 27, 21), fill=INK)
    d.rectangle((16, 14, 30, 17), fill=_opaque(dark))          # 帽檐阴影
    # 大胡子
    d.polygon([(15, 21), (31, 21), (29, 34), (17, 34)], fill=_opaque(beard))
    d.polygon([(17, 31), (29, 31), (26, 37), (20, 37)], fill=_opaque(beard))

    # 尖帽
    d.polygon([(23, 1), (14, 14), (32, 14)], fill=_opaque(hat))
    d.polygon([(23, 1), (23, 14), (32, 14)], fill=_opaque(dark))
    d.rectangle((10, 12, 36, 17), fill=_opaque(hat))
    d.rectangle((12, 15, 34, 17), fill=_opaque(trim))
    return img


## 属性 → 卡片上三个专属技能的图标形状。
MAGE_SKILLS = {
    "fire": ("orb", "shield", "burst"),
    "ice": ("bolt", "shield", "wave"),
    "wind": ("spiral", "shield", "burst"),
    "arcane": ("skull", "orb", "wave"),
}


def skill_glyph(shape: str, colors) -> Image.Image:
    """卡片上的小技能图标：一个形状 + 属性色底。"""
    robe, dark, trim, _beard = colors
    img, d = _base_disc(robe, trim)
    light = (255, 255, 255, 255)
    if shape == "orb":
        d.ellipse((12, 12, 27, 27), fill=light)
        d.ellipse((16, 16, 23, 23), fill=_opaque(trim))
    elif shape == "shield":
        d.polygon([(20, 9), (30, 13), (28, 25), (20, 31), (12, 25), (10, 13)], fill=light)
        d.polygon([(20, 13), (26, 16), (25, 23), (20, 27), (15, 23), (14, 16)],
                  fill=_opaque(dark))
    elif shape == "burst":
        d.polygon([(20, 8), (23, 17), (32, 20), (23, 23), (20, 32),
                   (17, 23), (8, 20), (17, 17)], fill=light)
    elif shape == "bolt":
        d.polygon([(22, 7), (13, 21), (19, 21), (17, 33), (27, 18), (21, 18)], fill=light)
    elif shape == "wave":
        for i, y in enumerate((14, 20, 26)):
            d.rectangle((9, y, 31, y + 2), fill=light)
            d.rectangle((9 + i * 2, y, 15 + i * 2, y + 2), fill=_opaque(trim))
    elif shape == "spiral":
        d.ellipse((9, 9, 31, 31), outline=light, width=4)
        d.ellipse((17, 17, 23, 23), fill=light)
    elif shape == "skull":
        d.ellipse((11, 8, 29, 26), fill=light)
        d.rectangle((14, 24, 26, 31), fill=light)
        d.rectangle((15, 14, 19, 19), fill=_opaque(dark))
        d.rectangle((21, 14, 25, 19), fill=_opaque(dark))
    return img


def stat_glyph(kind: str) -> Image.Image:
    """卡片上的小数值图标：攻击 / 防御 / 速度。"""
    img, d = _art(16, 16)
    if kind == "attack":
        d.polygon([(8, 1), (11, 5), (11, 4), (11, 11), (6, 11), (6, 4)], fill=(226, 78, 72, 255))
        d.rectangle((3, 10, 13, 13), fill=(214, 176, 96, 255))
    elif kind == "defense":
        d.polygon([(8, 1), (14, 4), (13, 11), (8, 15), (3, 11), (2, 4)], fill=(226, 200, 96, 255))
        d.polygon([(8, 4), (11, 6), (10, 10), (8, 12), (6, 10), (5, 6)], fill=(160, 138, 62, 255))
    else:
        d.polygon([(3, 6), (10, 6), (10, 3), (14, 9), (10, 15), (10, 12), (3, 12)],
                  fill=(96, 200, 226, 255))
    return img


def bg_stars() -> Image.Image:
    """选人界面的星空底。64x64 平铺。"""
    img = Image.new("RGBA", (64, 64), (26, 22, 48, 255))
    px = img.load()
    for y in range(64):
        for x in range(64):
            v = ((x * 13 + y * 31) ^ (x * y * 3)) % 97
            if v == 0:
                px[x, y] = (86, 76, 140, 255)
            elif v == 5:
                px[x, y] = (232, 232, 250, 255)
            elif v == 11:
                px[x, y] = (160, 150, 230, 255)
    return img


def bg_stone() -> Image.Image:
    """祝福界面的石墙。32x32 平铺，错缝砖。"""
    img = Image.new("RGBA", (32, 32), (58, 58, 66, 255))
    d = ImageDraw.Draw(img)
    light, dark = (118, 118, 128, 255), (86, 86, 96, 255)
    for row in range(2):
        y = row * 16
        offset = 8 if row % 2 else 0
        for col in range(-1, 3):
            x = col * 16 + offset
            d.rectangle((x + 1, y + 1, x + 14, y + 14), fill=light)
            d.rectangle((x + 1, y + 10, x + 14, y + 14), fill=dark)
    return img


def tile_mark() -> Image.Image:
    """祝福界面脚下的站位方块。24x24。"""
    img, d = _art(24, 24)
    d.polygon([(12, 1), (22, 12), (12, 23), (2, 12)], fill=(198, 178, 122, 255))
    d.polygon([(12, 4), (19, 12), (12, 20), (5, 12)], fill=(92, 84, 60, 255))
    return img


def generate(out_dir: Path) -> None:
    ui = out_dir / "ui"
    for name, colors in MAGE_COLORS.items():
        _up(portrait(name, colors), 2, ui / f"portrait_{name}.png")
        _up(skill_mage(colors), 2, ui / f"skill_mage_{name}.png")
        _up(hero(name, colors), 2, ui / f"hero_{name}.png")
        for i, shape in enumerate(MAGE_SKILLS[name]):
            _up(skill_glyph(shape, colors), 2, ui / f"glyph_{name}_{i}.png")
    for kind in ("attack", "defense", "speed"):
        _up(stat_glyph(kind), 3, ui / f"stat_{kind}.png")
    _up(skill_priest(), 2, ui / "skill_priest.png")
    _up(skill_warrior(), 2, ui / "skill_warrior.png")
    _up(skill_hero(), 2, ui / "skill_hero.png")
    _up(bg_stars(), 4, ui / "bg_stars.png")
    _up(bg_stone(), 4, ui / "bg_stone.png")
    _up(tile_mark(), 3, ui / "tile_mark.png")
    _up(ring(), 2, out_dir / "ring.png")
    print("wrote ui icons")
