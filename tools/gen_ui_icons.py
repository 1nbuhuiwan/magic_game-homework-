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

MAGE_COLORS = {
    "arcane": ((92, 82, 178), (60, 52, 126), (168, 152, 240)),
    "fire": ((196, 82, 58), (146, 52, 40), (250, 186, 104)),
    "ice": ((108, 158, 214), (68, 110, 168), (204, 236, 255)),
    "wind": ((96, 184, 168), (56, 132, 124), (196, 246, 232)),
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
    robe, dark, trim = colors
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
    robe, dark, trim = colors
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


def generate(out_dir: Path) -> None:
    ui = out_dir / "ui"
    for name, colors in MAGE_COLORS.items():
        _up(portrait(name, colors), 2, ui / f"portrait_{name}.png")
        _up(skill_mage(colors), 2, ui / f"skill_mage_{name}.png")
    _up(skill_priest(), 2, ui / "skill_priest.png")
    _up(skill_warrior(), 2, ui / "skill_warrior.png")
    _up(skill_hero(), 2, ui / "skill_hero.png")
    _up(ring(), 2, out_dir / "ring.png")
    print("wrote ui icons")
