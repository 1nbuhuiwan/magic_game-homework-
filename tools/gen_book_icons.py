"""魔法书图标。64x64，一本书一张。

结构是「底本 + 字形」两层，为了以后好换：

* **底本**（书封）只有三张，按等级换边框色：I 金 / II 银 / III 铜
* **字形**按形状画一次，按**属性**染色 —— 所以加新书只要指定
  「等级 + 属性 + 字形」三个字段，不用画新图

字形统一画在 32x32 的方框里，居中贴到书封上。
书封底部用 1/2/3 个小方块表示等级。

用法：python3 tools/gen_book_icons.py
图标规格见 docs/美术标准.md 的「魔法书图标」一节。
"""
from pathlib import Path

from PIL import Image, ImageDraw

W = H = 64
SS = 4
OUT = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "ui" / "books"

## 等级 → 边框色（数字越小越强，颜色越贵气）
TIER_COLOR = {1: (226, 186, 84), 2: (196, 202, 214), 3: (176, 122, 74)}
## 属性 → 字形颜色
ELEMENT_COLOR = {
    "fire": (222, 106, 62), "ice": (126, 178, 232), "wind": (104, 196, 176),
    "water": (96, 152, 226), "dark": (158, 116, 208), "arcane": (150, 134, 236),
    "all": (232, 200, 120),
}
LEATHER = (58, 44, 46)
LEATHER_LIGHT = (82, 62, 62)
PAGE = (222, 214, 196)

## 这 14 张是卷轴，不是魔法书（和 spell_book.gd 的 SCROLL_KIND 一致）
SCROLLS = {
    "chain_lightning", "poison_cloud", "flame_cloak", "static_field",
    "stone_shield", "frost_armor", "tide_pulse", "minor_shield",
    "greed", "calm", "insulation", "dry_ward", "vitality", "focus",
}

## 书 → (等级, 属性, 字形)
BOOKS = {
    # 等级 I
    "meteor":          (1, "fire", "meteor"),
    "absolute_zero":   (1, "ice", "snow"),
    "abyss_gaze":      (1, "dark", "eye"),
    "primal_storm":    (1, "all", "spiral"),
    "mana_overload":   (1, "arcane", "overload"),
    "sanctuary":       (1, "arcane", "cross"),
    # 等级 II
    "flame_nova":      (2, "fire", "ring"),
    "frost_spike":     (2, "ice", "spike"),
    "chain_lightning": (2, "wind", "chain"),
    "wind_boomerang":  (2, "wind", "blade"),
    "poison_cloud":    (2, "water", "mist"),
    "flame_cloak":     (2, "fire", "cloak"),
    "static_field":    (2, "wind", "field"),
    "stone_shield":    (2, "water", "shield"),
    "frost_armor":     (2, "ice", "armor"),
    # 等级 III
    "spark":           (3, "fire", "flame"),
    "ice_shard":       (3, "ice", "spike"),
    "gale_blade":      (3, "wind", "blade"),
    "tide_pulse":      (3, "water", "wave"),
    "minor_shield":    (3, "arcane", "shield"),
    "haste":           (3, "wind", "feather"),
    "greed":           (3, "arcane", "coin"),
    "calm":            (3, "arcane", "heart"),
    "insulation":      (3, "fire", "sun"),
    "dry_ward":        (3, "wind", "drop"),
    "vitality":        (3, "water", "heart"),
    "focus":           (3, "arcane", "orb"),
}


def _g(size, fn, color):
    """在 size x size 里画一个字形，返回 RGBA。"""
    img = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = color + (255,)
    s = SS

    def _c(v):
        """颜色统一成 4 元组，传进来的可能已经带过 alpha 了。"""
        if v is None:
            return None
        return v if len(v) == 4 else v + (255,)

    def rect(x0, y0, x1, y1, col=None):
        d.rectangle((x0*s, y0*s, x1*s - 1, y1*s - 1), fill=_c(col or color))

    def ell(x0, y0, x1, y1, col=None, outline=None, w=2):
        d.ellipse((x0*s, y0*s, x1*s - 1, y1*s - 1),
                  fill=_c(col), outline=_c(outline), width=max(1, int(w*s)))

    def poly(pts, col=None):
        d.polygon([(x*s, y*s) for x, y in pts], fill=_c(col or color))

    def line(pts, col=None, w=2):
        d.line([(x*s, y*s) for x, y in pts], fill=_c(col or color),
               width=max(1, int(w*s)))

    if fn == "orb":
        ell(6, 6, 26, 26, c)
        ell(10, 9, 16, 15, (255, 255, 255))
    elif fn == "flame":
        poly([(16, 3), (24, 14), (22, 26), (16, 29), (10, 26), (8, 14)])
        poly([(16, 13), (20, 21), (16, 26), (12, 21)], (255, 236, 190))
    elif fn == "snow":
        for dx, dy in ((0, 1), (0.87, 0.5), (0.87, -0.5)):
            line([(16 - 12*dx, 16 - 12*dy), (16 + 12*dx, 16 + 12*dy)], c, 2)
        ell(13, 13, 19, 19, (255, 255, 255))
    elif fn == "bolt":
        poly([(19, 2), (8, 17), (14, 17), (12, 30), (24, 14), (18, 14)])
    elif fn == "spiral":
        ell(3, 3, 29, 29, None, c, 2)
        ell(9, 9, 23, 23, None, c, 2)
        ell(14, 14, 18, 18, c)
    elif fn == "clock":
        ell(3, 3, 29, 29, None, c, 2)
        line([(16, 8), (16, 16), (23, 19)], c, 2)
    elif fn == "meteor":
        ell(13, 13, 29, 29, c)
        line([(12, 12), (3, 3)], c, 3)
        line([(13, 17), (5, 12)], c, 2)
        line([(17, 12), (11, 5)], c, 2)
    elif fn == "eye":
        poly([(2, 16), (16, 6), (30, 16), (16, 26)])
        ell(12, 12, 20, 20, (30, 24, 38))
        ell(14, 13, 17, 16, (255, 255, 255))
    elif fn == "skull":
        ell(6, 5, 26, 23, c)
        rect(9, 22, 23, 29)
        ell(10, 11, 15, 17, (30, 24, 38))
        ell(17, 11, 22, 17, (30, 24, 38))
    elif fn == "shield":
        poly([(16, 2), (29, 8), (27, 20), (16, 30), (5, 20), (3, 8)])
        poly([(16, 7), (25, 11), (23, 18), (16, 25), (9, 18), (7, 11)], (30, 24, 38))
    elif fn == "armor":
        poly([(6, 5), (26, 5), (28, 13), (22, 15), (22, 27), (10, 27), (10, 15), (4, 13)])
        line([(16, 5), (16, 27)], (30, 24, 38), 2)
    elif fn == "cloak":
        poly([(10, 4), (22, 4), (29, 28), (16, 24), (3, 28)])
        line([(16, 6), (16, 24)], (30, 24, 38), 2)
    elif fn == "field":
        ell(1, 1, 31, 31, None, c, 2)
        ell(7, 7, 25, 25, None, c, 2)
        ell(13, 13, 19, 19, c)
    elif fn == "ring":
        ell(3, 3, 29, 29, None, c, 4)
    elif fn == "spike":
        for x in (6, 14, 22):
            poly([(x + 4, 3), (x + 8, 28), (x, 28)])
    elif fn == "blade":
        poly([(6, 26), (24, 4), (28, 8), (10, 30)])
        rect(4, 24, 10, 30)
    elif fn == "split":
        line([(16, 26), (16, 16)], c, 2)
        line([(16, 16), (6, 5)], c, 2)
        line([(16, 16), (26, 5)], c, 2)
        line([(16, 16), (16, 4)], c, 2)
    elif fn == "pierce":
        poly([(4, 16), (18, 4), (18, 12), (28, 12), (28, 20), (18, 20), (18, 28)])
    elif fn == "echo":
        ell(2, 6, 22, 26, None, c, 3)
        ell(10, 6, 30, 26, None, c, 3)
    elif fn == "blink":
        rect(13, 8, 19, 22)
        ell(12, 2, 20, 10, c)
        line([(4, 12), (9, 12)], c, 2)
        line([(3, 18), (9, 18)], c, 2)
    elif fn == "mist":
        for i, y in enumerate((8, 15, 22)):
            line([(3 + i, y), (29 - i, y)], c, 3)
    elif fn == "chain":
        for x in (2, 12, 22):
            ell(x, 11, x + 10, 21, None, c, 2)
    elif fn == "drop":
        poly([(16, 3), (26, 17), (24, 25), (16, 29), (8, 25), (6, 17)])
        ell(11, 15, 16, 20, (255, 255, 255))
    elif fn == "heart":
        ell(4, 6, 18, 20, c)
        ell(14, 6, 28, 20, c)
        poly([(4, 14), (28, 14), (16, 29)])
    elif fn == "star":
        import math
        pts = []
        for i in range(10):
            r = 14 if i % 2 == 0 else 6
            a = math.pi / 5 * i - math.pi / 2
            pts.append((16 + r * math.cos(a), 16 + r * math.sin(a)))
        poly(pts)
    elif fn == "magnet":
        poly([(5, 4), (27, 4), (27, 16), (21, 16), (21, 10), (11, 10), (11, 16), (5, 16)])
        rect(5, 16, 11, 28, c)
        rect(21, 16, 27, 28, c)
    elif fn == "feather":
        poly([(6, 28), (22, 4), (28, 8), (12, 30)])
        line([(8, 26), (26, 6)], (30, 24, 38), 2)
    elif fn == "coin":
        ell(5, 5, 27, 27, c)
        ell(10, 10, 22, 22, (232, 200, 120))
    elif fn == "sun":
        ell(10, 10, 22, 22, c)
        for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            line([(16 + dx*11, 16 + dy*11), (16 + dx*15, 16 + dy*15)], c, 2)
    elif fn == "wave":
        for i, y in enumerate((11, 17, 23)):
            poly([(3, y), (10, y - 4), (16, y), (22, y - 4), (29, y), (29, y + 3),
                  (22, y - 1), (16, y + 3), (10, y - 1), (3, y + 3)])
    elif fn == "tendril":
        line([(16, 4), (16, 14)], c, 3)
        line([(16, 14), (8, 20), (10, 29)], c, 3)
        line([(16, 14), (24, 20), (22, 29)], c, 3)
    elif fn == "siphon":
        ell(7, 7, 25, 25, None, c, 2)
        poly([(16, 24), (9, 14), (13, 14), (13, 8), (19, 8), (19, 14), (23, 14)])
    elif fn == "overload":
        ell(2, 2, 30, 30, None, c, 2)
        poly([(18, 5), (9, 17), (14, 17), (12, 27), (23, 14), (17, 14)])
    elif fn == "cross":
        rect(12, 4, 20, 28)
        rect(4, 12, 28, 20)

    return img.resize((size, size), Image.LANCZOS)


def book(tier: int, element: str, glyph: str) -> Image.Image:
    """书封 + 字形 + 等级刻度。"""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    border = TIER_COLOR[tier] + (255,)

    # 书身
    d.rounded_rectangle((7, 4, 56, 59), radius=5, fill=LEATHER + (255,),
                        outline=border, width=3)
    # 书脊
    d.rounded_rectangle((7, 4, 20, 59), radius=5, fill=(44, 34, 36, 255))
    d.line((13, 8, 13, 55), fill=border, width=2)
    # 书页边
    d.rounded_rectangle((52, 9, 58, 54), radius=3, fill=PAGE + (255,))
    d.rectangle((50, 9, 53, 54), fill=LEATHER_LIGHT + (255,))

    # 字形贴在封面中上部
    g = _g(30, glyph, ELEMENT_COLOR[element])
    img.alpha_composite(g, (30, 12))

    # 底部的等级刻度：1/2/3 个小方块
    for i in range(tier):
        x = 36 - (tier * 9) // 2 + i * 9
        d.rounded_rectangle((x, 47, x + 6, 53), radius=2, fill=border)


    return img


def open_book(tier: int, element: str, glyph: str) -> Image.Image:
    """摊开的魔法书。右下角转盘上「出战」的那一本用它。

    闭合 / 摊开是一眼能分出来的状态，所以不靠边框颜色区分 ——
    形状本身就是状态。
    """
    border = TIER_COLOR[tier] + (255,)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 两页向外斜
    d.polygon([(4, 18), (30, 12), (30, 48), (4, 54)], fill=PAGE + (255,))
    d.polygon([(34, 12), (60, 18), (60, 54), (34, 48)], fill=PAGE + (255,))
    # 书脊
    d.polygon([(28, 12), (36, 12), (36, 48), (28, 48)], fill=LEATHER + (255,))
    # 封皮边
    d.line([(4, 18), (30, 12)], fill=border, width=3)
    d.line([(34, 12), (60, 18)], fill=border, width=3)
    d.line([(4, 54), (30, 48)], fill=border, width=3)
    d.line([(34, 48), (60, 54)], fill=border, width=3)
    d.line([(4, 18), (4, 54)], fill=LEATHER_LIGHT + (255,), width=3)
    d.line([(60, 18), (60, 54)], fill=LEATHER_LIGHT + (255,), width=3)
    # 页面上假装有字
    for i in range(4):
        y = 22 + i * 6
        d.line([(8, y + 2), (26, y - 1)], fill=(178, 168, 150, 255))
        d.line([(38, y - 1), (56, y + 2)], fill=(178, 168, 150, 255))
    # 字形贴右页
    g = _g(20, glyph, ELEMENT_COLOR[element])
    img.alpha_composite(g, (37, 22))
    # 等级刻度
    for i in range(tier):
        x = 22 + i * 9
        d.rounded_rectangle((x, 55, x + 6, 61), radius=2, fill=border)
    return img


def scroll(tier: int, element: str, glyph: str) -> Image.Image:
    """魔法卷轴。一张卷起来的羊皮纸 —— 一次性，用掉就没了。"""
    border = TIER_COLOR[tier] + (255,)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 纸面
    d.rectangle((14, 13, 50, 51), fill=PAGE + (255,))
    d.rectangle((14, 13, 18, 51), fill=(198, 188, 168, 255))
    d.rectangle((46, 13, 50, 51), fill=(198, 188, 168, 255))
    # 上下两根木轴
    d.rounded_rectangle((5, 7, 59, 17), radius=5, fill=LEATHER + (255,),
                        outline=border, width=2)
    d.rounded_rectangle((5, 47, 59, 57), radius=5, fill=LEATHER + (255,),
                        outline=border, width=2)
    # 字形
    g = _g(24, glyph, ELEMENT_COLOR[element])
    img.alpha_composite(g, (20, 16))
    # 等级刻度
    for i in range(tier):
        x = 22 + i * 9
        d.rounded_rectangle((x, 41, x + 6, 47), radius=2, fill=border)
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "open").mkdir(parents=True, exist_ok=True)
    (OUT.parent / "scrolls").mkdir(parents=True, exist_ok=True)
    n_book = n_open = n_scroll = 0
    for name, (tier, element, glyph) in BOOKS.items():
        if name in SCROLLS:
            scroll(tier, element, glyph).save(OUT.parent / "scrolls" / f"{name}.png")
            n_scroll += 1
        else:
            book(tier, element, glyph).save(OUT / f"{name}.png")
            open_book(tier, element, glyph).save(OUT / "open" / f"{name}.png")
            n_book += 1
            n_open += 1
    print(f"魔法书 {n_book}（闭合）+ {n_open}（摊开）+ 卷轴 {n_scroll} → {OUT.parent}")


if __name__ == "__main__":
    main()
