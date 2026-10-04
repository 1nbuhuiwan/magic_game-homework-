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


def _tones(base):
    """一个颜色拆成五档：最暗 / 暗 / 中 / 亮 / 最亮。

    参考图那种"厚"的感觉就是靠色阶数量堆出来的，三档不够用。
    返回的顺序是 (0 最暗 … 4 最亮)。
    """
    return (
        tuple(max(0, int(c * 0.52)) for c in base),
        tuple(max(0, int(c * 0.74)) for c in base),
        tuple(base),
        tuple(min(255, int(c * 1.22)) for c in base),
        tuple(min(255, int(c * 1.42)) for c in base),
    )


def hero(name: str, colors) -> Image.Image:
    """全身像素法师，64x88 画布 → 128x176 贴图。

    比之前那版厚很多：每种材质三档色阶 + 褶皱线 + 五官 + 袍子分片。
    光从左上来，所以亮面在左上、暗面在右下。
    """
    robe, robe_d, trim, beard = colors
    hat = tuple(int(c * 0.88) for c in robe)
    R = _tones(robe)
    H = _tones(hat)
    T = _tones(trim)
    B = _tones(beard)
    S = _tones((240, 202, 158))
    wood = _tones((132, 94, 58))
    outline = (26, 21, 32, 255)
    img, d = _art(64, 88)

    def rect(x0, y0, x1, y1, c):
        d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=c)

    def poly(pts, c):
        d.polygon(pts, fill=c)

    # ── 法杖（在身后，所以最先画）──
    rect(7, 20, 11, 82, wood[0])
    rect(7, 20, 8, 82, wood[1])
    rect(9, 20, 11, 82, wood[2])
    poly([(4, 4), (14, 4), (16, 12), (14, 20), (4, 20), (2, 12)], outline)
    poly([(5, 5), (13, 5), (15, 12), (13, 19), (5, 19), (3, 12)], T[1])
    poly([(6, 7), (12, 7), (13, 12), (12, 17), (6, 17), (5, 12)], T[2])
    rect(7, 8, 11, 16, (255, 255, 255, 255))
    rect(7, 8, 8, 16, T[2])

    # ── 靴子 ──
    for bx in (18, 36):
        poly([(bx, 74), (bx + 11, 74), (bx + 13, 84), (bx - 2, 84)], outline)
        poly([(bx + 1, 75), (bx + 10, 75), (bx + 11, 83), (bx - 1, 83)], wood[1])
        poly([(bx + 6, 75), (bx + 10, 75), (bx + 11, 83), (bx + 6, 83)], wood[0])

    # ── 长袍 ──
    poly([(21, 42), (43, 42), (50, 80), (14, 80)], outline)     # 外轮廓
    poly([(22, 43), (42, 43), (48, 79), (16, 79)], R[2])        # 中间调
    poly([(32, 43), (42, 43), (48, 79), (32, 79)], R[1])        # 右半暗面
    poly([(41, 46), (48, 79), (32, 79), (38, 48)], R[0])     # 最右一圈更暗
    poly([(22, 43), (30, 43), (26, 79), (16, 79)], R[3])        # 左半亮面
    # 褶皱
    for fx, fy in ((27, 50), (24, 62), (30, 70)):
        d.line((fx, fy, fx - 1, fy + 7, fx - 3, fy + 13), fill=R[1])
    d.line((40, 48, 45, 72), fill=R[1])
    # 下摆
    poly([(14, 74), (50, 74), (50, 80), (14, 80)], T[0])
    poly([(14, 74), (50, 74), (50, 76), (14, 76)], T[1])
    # 腰带
    rect(19, 56, 45, 62, T[0])
    rect(19, 56, 45, 58, T[1])
    rect(29, 55, 35, 63, T[2])

    # ── 手臂 ──
    # 左手（握杖）
    poly([(14, 46), (24, 46), (24, 60), (14, 60)], outline)
    poly([(15, 47), (23, 47), (23, 59), (15, 59)], R[1])
    poly([(15, 47), (18, 47), (18, 59), (15, 59)], R[2])
    rect(13, 58, 25, 66, outline)
    rect(14, 59, 24, 65, S[1])
    rect(14, 59, 18, 65, S[2])
    # 右手
    poly([(41, 46), (51, 46), (51, 60), (41, 60)], outline)
    poly([(42, 47), (50, 47), (50, 59), (42, 59)], R[0])
    rect(40, 58, 52, 66, outline)
    rect(41, 59, 51, 65, S[0])
    rect(41, 59, 45, 65, S[1])

    # ── 胡子（画在脸下半和袍子前面）──
    poly([(18, 32), (46, 32), (48, 42), (42, 50), (32, 53), (22, 50), (16, 42)], outline)
    poly([(19, 33), (45, 33), (46, 42), (41, 48), (32, 51), (23, 48), (18, 42)], B[2])
    poly([(19, 33), (30, 33), (28, 48), (23, 48), (18, 42)], B[3])
    poly([(36, 37), (46, 37), (42, 48), (36, 50)], B[1])
    for bx in (24, 30, 36, 42):
        d.line((bx, 40, bx - 1, 47), fill=B[0])

    # ── 头 ──
    poly([(20, 20), (44, 20), (46, 34), (42, 40), (22, 40), (18, 34)], outline)
    poly([(21, 21), (43, 21), (44, 33), (41, 38), (23, 38), (20, 33)], S[2])
    poly([(33, 21), (43, 21), (44, 33), (41, 38), (33, 38)], S[1])
    poly([(21, 21), (29, 21), (27, 38), (23, 38), (20, 33)], S[3])
    # 眼睛：眉毛 + 眼白 + 瞳
    rect(24, 27, 31, 29, outline)
    rect(34, 27, 41, 29, outline)
    rect(24, 30, 31, 34, (250, 250, 252, 255))
    rect(34, 30, 41, 34, (250, 250, 252, 255))
    rect(26, 30, 29, 34, (44, 34, 52, 255))
    rect(36, 30, 39, 34, (44, 34, 52, 255))
    # 鼻子
    rect(31, 30, 34, 35, S[1])

    # ── 尖帽 ──
    poly([(32, 0), (26, 8), (24, 16), (44, 16), (40, 8), (34, 2)], outline)
    poly([(32, 1), (27, 8), (25, 15), (43, 15), (39, 8), (33, 3)], H[1])
    poly([(33, 2), (39, 8), (43, 15), (33, 15)], H[0])
    poly([(31, 2), (27, 9), (25, 15), (30, 15)], H[2])
    # 帽檐
    poly([(10, 16), (54, 16), (58, 24), (50, 28), (14, 28), (6, 24)], outline)
    poly([(11, 17), (53, 17), (56, 24), (49, 27), (15, 27), (8, 24)], H[1])
    poly([(33, 17), (53, 17), (56, 24), (49, 27), (33, 27)], H[0])
    poly([(11, 17), (26, 17), (24, 27), (15, 27), (8, 24)], H[2])
    # 帽带
    rect(14, 20, 50, 24, T[0])
    rect(14, 20, 50, 21, T[2])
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
