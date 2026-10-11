"""八个维度主角的分件美术。

产出 `assets/sprites/parts/<id>/{head,torso,arm,leg_l,leg_r}.png`，
和 `docs/美术标准.md` 里法师分件**同一套锚点**，所以不用改 rig 的常量：

    画布 64x64，脚底在第 64 行，中轴在第 32 列
    头顶/帽子并进 head，脖子底对齐 y=34
    躯干底对齐 y=54~57
    手臂画在画布正中（x 24~39），肩膀在 y=38
    两条腿分开出图：leg_l 在 x 19~32、leg_r 在 x 33~46，脚底 y=64

**只换形状和配色，锚点一律不动。**

用法：python3 tools/gen_dimension_heroes.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "parts"

CANVAS = 64
OUTLINE = (30, 24, 38, 255)


def _c(rgb, a=255):
    return (rgb[0], rgb[1], rgb[2], a)


def _light(rgb, k=0.32):
    return tuple(min(255, int(v + (255 - v) * k)) for v in rgb[:3])


def _dark(rgb, k=0.30):
    return tuple(max(0, int(v * (1.0 - k))) for v in rgb[:3])


def _canvas():
    img = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _finish(img):
    """统一左上来光 + 一圈 1 像素深色描边。"""
    px = img.load()
    body = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    opx = body.load()
    for y in range(CANVAS):
        for x in range(CANVAS):
            if px[x, y][3] == 0:
                continue
            up = px[x, y - 1][3] if y > 0 else 0
            left = px[x - 1, y][3] if x > 0 else 0
            down = px[x, y + 1][3] if y < CANVAS - 1 else 0
            right = px[x + 1, y][3] if x < CANVAS - 1 else 0
            rgb = px[x, y][:3]
            if up == 0 or left == 0:
                opx[x, y] = _c(_light(rgb))
            elif down == 0 or right == 0:
                opx[x, y] = _c(_dark(rgb))
            else:
                opx[x, y] = px[x, y]
    edge = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    epx = edge.load()
    for y in range(CANVAS):
        for x in range(CANVAS):
            if px[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < CANVAS and 0 <= ny < CANVAS and px[nx, ny][3] != 0:
                    epx[x, y] = OUTLINE
                    break
    return Image.alpha_composite(edge, body)


# ── 头和躯干：一个维度一套 ─────────────────────────────────────────────


def _head_skeleton(d, p):
    d.ellipse([14, 6, 50, 33], fill=_c(p["bone"]))
    d.rectangle([19, 24, 45, 33], fill=_c(p["bone"]))
    d.rectangle([21, 13, 28, 20], fill=_c(p["socket"]))
    d.rectangle([36, 13, 43, 20], fill=_c(p["socket"]))
    d.polygon([(32, 22), (29, 27), (35, 27)], fill=_c(p["socket"]))
    for x in range(22, 45, 4):
        d.rectangle([x, 28, x + 1, 33], fill=_c(p["bone_d"]))


def _torso_skeleton(d, p):
    d.rectangle([20, 29, 44, 33], fill=_c(p["bone"]))
    d.rectangle([30, 29, 34, 57], fill=_c(p["bone"]))
    for y in (35, 42, 49):
        d.rectangle([20, y, 44, y + 4], fill=_c(p["bone"]))
    d.rectangle([23, 52, 41, 58], fill=_c(p["bone_d"]))


def _head_piranha(d, p):
    d.polygon([(12, 14), (4, 20), (12, 26)], fill=_c(p["fin"]))
    d.ellipse([12, 8, 52, 33], fill=_c(p["body"]))
    d.rectangle([14, 22, 50, 26], fill=_c(p["body"]))
    d.rectangle([14, 27, 46, 33], fill=_c(_dark(p["body"])))
    for x in range(17, 46, 6):
        d.polygon([(x, 27), (x + 4, 27), (x + 2, 21)], fill=_c(p["tooth"]))
    d.ellipse([36, 11, 45, 20], fill=_c(p["tooth"]))
    d.rectangle([39, 14, 42, 17], fill=_c(p["socket"]))
    for x in (28, 32):
        d.line([(x, 12), (x, 30)], fill=_c(_dark(p["fin"])))


def _torso_piranha(d, p):
    d.rectangle([19, 28, 46, 57], fill=_c(p["body"]))
    for y in range(32, 54, 5):
        for x in range(22, 45, 5):
            d.rectangle([x + (y // 5) % 2, y, x + 3 + (y // 5) % 2, y + 2],
                        fill=_c(_dark(p["body"], 0.18)))
    d.polygon([(19, 34), (9, 42), (19, 48)], fill=_c(p["fin"]))
    d.rectangle([19, 52, 46, 57], fill=_c(p["fin"]))


def _head_mud(d, p):
    d.ellipse([14, 6, 50, 33], fill=_c(p["mud"]))
    for x in (18, 28, 39):
        d.rectangle([x, 30, x + 4, 36], fill=_c(_dark(p["mud"], 0.12)))
    d.rectangle([22, 16, 27, 21], fill=_c(p["socket"]))
    d.rectangle([37, 16, 42, 21], fill=_c(p["socket"]))
    d.rectangle([26, 25, 38, 28], fill=_c(_dark(p["mud"])))
    d.polygon([(28, 2), (33, 10), (38, 3), (36, 12), (29, 12)], fill=_c(p["grass"]))


def _torso_mud(d, p):
    d.rectangle([19, 28, 46, 57], fill=_c(p["mud"]))
    for x in (21, 30, 40):
        d.rectangle([x, 55, x + 4, 61], fill=_c(_dark(p["mud"], 0.12)))
    d.line([(24, 36), (30, 44)], fill=_c(_dark(p["mud"], 0.24)))
    d.line([(41, 34), (36, 42)], fill=_c(_dark(p["mud"], 0.24)))
    d.rectangle([19, 50, 46, 55], fill=_c(p["mud_d"]))


def _head_flame(d, p):
    d.polygon([(32, 3), (41, 16), (37, 18), (48, 29), (44, 33),
               (20, 33), (16, 29), (27, 18), (23, 16)], fill=_c(p["flame"]))
    d.polygon([(32, 12), (38, 22), (35, 24), (42, 31), (26, 31), (30, 23),
               (27, 21)], fill=_c(p["ember"]))
    d.rectangle([24, 20, 29, 25], fill=_c(p["char"]))
    d.rectangle([36, 20, 41, 25], fill=_c(p["char"]))


def _torso_flame(d, p):
    d.rectangle([19, 30, 46, 57], fill=_c(p["char"]))
    d.line([(24, 34), (30, 46), (26, 54)], fill=_c(p["ember"]))
    d.line([(40, 34), (35, 45), (41, 53)], fill=_c(p["ember"]))
    d.rectangle([19, 52, 46, 57], fill=_c(p["flame"]))


def _head_frost(d, p):
    d.polygon([(32, 2), (42, 13), (49, 22), (41, 27), (44, 33), (20, 33),
               (23, 27), (15, 22), (22, 13)], fill=_c(p["ice"]))
    d.polygon([(32, 6), (38, 16), (32, 26), (26, 16)], fill=_c(p["ice_l"]))
    d.rectangle([24, 20, 29, 25], fill=_c(p["socket"]))
    d.rectangle([36, 20, 41, 25], fill=_c(p["socket"]))


def _torso_frost(d, p):
    d.rectangle([19, 28, 46, 57], fill=_c(p["ice"]))
    d.polygon([(24, 30), (36, 30), (30, 44)], fill=_c(p["ice_l"]))
    d.polygon([(40, 40), (46, 40), (43, 52)], fill=_c(p["ice_d"]))
    d.rectangle([19, 52, 46, 57], fill=_c(p["ice_d"]))


def _head_bird(d, p):
    d.polygon([(30, 1), (36, 1), (34, 10), (39, 5), (41, 13), (31, 15)],
              fill=_c(p["crest"]))
    d.ellipse([16, 10, 46, 33], fill=_c(p["feather"]))
    d.polygon([(44, 20), (54, 25), (44, 29)], fill=_c(p["beak"]))
    d.ellipse([31, 15, 40, 24], fill=_c(p["white"]))
    d.rectangle([34, 18, 37, 21], fill=_c(p["socket"]))


def _torso_bird(d, p):
    d.rectangle([19, 28, 46, 57], fill=_c(p["feather"]))
    d.ellipse([23, 32, 42, 50], fill=_c(p["feather_l"]))
    d.polygon([(19, 30), (12, 38), (19, 46)], fill=_c(p["feather_l"]))
    d.rectangle([19, 52, 46, 57], fill=_c(p["beak"]))


def _head_rat(d, p):
    d.ellipse([12, 2, 28, 18], fill=_c(p["fur_d"]))
    d.ellipse([16, 6, 24, 14], fill=_c(p["ear"]))
    d.ellipse([34, 2, 50, 18], fill=_c(p["fur_d"]))
    d.ellipse([38, 6, 46, 14], fill=_c(p["ear"]))
    d.ellipse([16, 12, 48, 33], fill=_c(p["fur"]))
    d.polygon([(44, 22), (55, 26), (55, 30), (44, 32)], fill=_c(p["fur"]))
    d.rectangle([52, 25, 55, 29], fill=_c(p["nose"]))
    d.ellipse([31, 17, 39, 25], fill=_c(p["white"]))
    d.rectangle([33, 19, 36, 22], fill=_c(p["socket"]))
    for dy in (0, 3):
        d.line([(55, 27 + dy), (61, 25 + dy)], fill=_c(p["fur_d"]))


def _torso_rat(d, p):
    d.polygon([(21, 28), (43, 28), (48, 57), (16, 57)], fill=_c(p["fur"]))
    d.polygon([(26, 32), (38, 32), (36, 50), (28, 50)], fill=_c(p["fur_l"]))
    d.rectangle([16, 52, 48, 57], fill=_c(p["fur_d"]))


# ── 手和腿：按住法走，各维度只换配色和一点形状 ─────────────────────────


def _arm_basic(d, col, tip, thick=(27, 36)):
    x0, x1 = thick
    d.rectangle([x0, 30, x1, 47], fill=_c(col))
    d.rectangle([x0, 45, x1, 54], fill=_c(_dark(col, 0.16)))
    d.rectangle([x0 - 1, 52, x1 + 1, 57], fill=_c(tip))


def _arm_skeleton(d, p):
    _arm_basic(d, p["bone"], p["bone_d"], thick=(29, 35))
    d.rectangle([27, 47, 37, 52], fill=_c(p["bone_d"]))


def _arm_piranha(d, p):
    d.rectangle([28, 30, 36, 45], fill=_c(p["body"]))
    d.polygon([(36, 38), (47, 46), (36, 52)], fill=_c(p["fin"]))
    d.rectangle([27, 50, 37, 56], fill=_c(p["fin"]))


def _arm_mud(d, p):
    d.rectangle([26, 30, 38, 50], fill=_c(p["mud"]))
    d.rectangle([27, 50, 34, 58], fill=_c(_dark(p["mud"], 0.12)))
    d.rectangle([26, 30, 38, 33], fill=_c(_light(p["mud"], 0.16)))


def _arm_flame(d, p):
    d.rectangle([27, 30, 37, 49], fill=_c(p["char"]))
    d.polygon([(27, 49), (37, 49), (34, 57), (30, 57)], fill=_c(p["ember"]))


def _arm_frost(d, p):
    d.rectangle([28, 30, 36, 47], fill=_c(p["ice"]))
    d.polygon([(28, 47), (36, 47), (32, 57)], fill=_c(p["ice_l"]))


def _arm_bird(d, p):
    d.polygon([(30, 30), (40, 32), (47, 44), (38, 53), (30, 47)],
              fill=_c(p["feather"]))
    d.polygon([(32, 34), (38, 36), (42, 44), (37, 48)], fill=_c(p["feather_l"]))


def _arm_rat(d, p):
    d.rectangle([27, 30, 37, 49], fill=_c(p["fur"]))
    d.rectangle([26, 48, 38, 55], fill=_c(p["fur_l"]))
    for x in (27, 31, 35):
        d.rectangle([x, 55, x + 1, 58], fill=_c(p["nose"]))


def _leg_skeleton(d, x0, p):
    d.rectangle([x0 + 3, 48, x0 + 10, 59], fill=_c(p["bone"]))
    d.rectangle([x0 + 1, 58, x0 + 13, 64], fill=_c(p["bone_d"]))


def _leg_piranha(d, x0, p):
    d.rectangle([x0 + 2, 48, x0 + 9, 58], fill=_c(p["body"]))
    d.polygon([(x0 - 1, 58), (x0 + 13, 58), (x0 + 15, 64), (x0 - 3, 64)],
              fill=_c(p["fin"]))


def _leg_mud(d, x0, p):
    d.rectangle([x0 + 2, 50, x0 + 10, 59], fill=_c(p["mud"]))
    d.rectangle([x0 - 1, 58, x0 + 12, 64], fill=_c(p["mud_d"]))


def _leg_flame(d, x0, p):
    d.rectangle([x0 + 2, 50, x0 + 10, 60], fill=_c(p["char"]))
    d.rectangle([x0 - 1, 60, x0 + 13, 64], fill=_c(p["ember"]))


def _leg_frost(d, x0, p):
    d.rectangle([x0 + 2, 48, x0 + 10, 58], fill=_c(p["ice"]))
    d.rectangle([x0 - 1, 58, x0 + 13, 64], fill=_c(p["ice_d"]))


def _leg_bird(d, x0, p):
    d.rectangle([x0 + 4, 50, x0 + 8, 59], fill=_c(p["beak"]))
    for k in (-3, 0, 3):
        d.rectangle([x0 + 4 + k, 59, x0 + 6 + k, 64], fill=_c(p["beak"]))


def _leg_rat(d, x0, p):
    d.rectangle([x0 + 3, 50, x0 + 9, 59], fill=_c(p["fur"]))
    d.rectangle([x0 - 1, 59, x0 + 13, 64], fill=_c(p["fur_d"]))


# ── 鲨鱼娘（海洋维度） ──────────────────────


def _head_shark(d, p):
    """鲨鱼娘的头：头顶背鳍 + 两侧垂发（腮鳍）+ 尖吻 + 牙。"""
    # 头顶背鳍（帽子那一档高度，别超过 y=22）
    d.polygon([(27, 8), (32, 1), (37, 8), (34, 13), (30, 13)], fill=_c(p["fin"]))
    # 两侧垂发：从头顶包到下巴，充当"娘"的那一半
    d.polygon([(10, 6), (20, 3), (23, 16), (15, 34), (10, 31)], fill=_c(p["hair"]))
    d.polygon([(54, 6), (44, 3), (41, 16), (49, 34), (54, 31)], fill=_c(p["hair"]))
    # 头 + 尖吻
    d.ellipse([16, 8, 48, 33], fill=_c(p["skin"]))
    d.polygon([(16, 19), (5, 25), (16, 31)], fill=_c(p["skin_l"]))
    # 白肚（下颚）
    d.rectangle([16, 25, 44, 32], fill=_c(p["belly"]))
    # 鳃裂
    for x in (38, 42):
        d.line([(x, 13), (x, 25)], fill=_c(p["fin"]))
    # 金色眼睛（3/4 侧）
    d.ellipse([23, 12, 33, 20], fill=_c(p["eye"]))
    d.rectangle([27, 14, 30, 18], fill=_c(p["socket"]))
    # 牙
    for x in range(17, 33, 4):
        d.polygon([(x, 27), (x + 3, 27), (x + 1, 32)], fill=_c(p["tooth"]))


def _torso_shark(d, p):
    """鲨鱼娘的躯干：露出的白肚 + 背鳍/侧鳍 + 腰带（尾鳍）。"""
    d.polygon([(22, 30), (15, 13), (26, 27)], fill=_c(p["fin"]))     # 背鳍
    d.rectangle([19, 28, 46, 57], fill=_c(p["skin"]))
    d.rectangle([25, 37, 41, 57], fill=_c(p["belly"]))               # 白肚
    d.polygon([(19, 31), (9, 39), (19, 47)], fill=_c(p["fin"]))      # 侧鳍
    d.rectangle([19, 52, 46, 57], fill=_c(p["fin"]))                 # 尾鳍/腰带
    for x in (23, 42):
        d.line([(x, 33), (x, 45)], fill=_c(_dark(p["skin"], 0.2)))   # 鳞纹


def _arm_shark(d, p):
    """手臂 + 手鳍。"""
    d.rectangle([28, 30, 36, 46], fill=_c(p["skin"]))
    d.polygon([(36, 38), (46, 45), (36, 51)], fill=_c(p["fin"]))
    d.rectangle([27, 49, 37, 56], fill=_c(p["belly"]))


def _leg_shark(d, x0, p):
    """腿 + 蹼足（脚底贴 y=64）。"""
    d.rectangle([x0 + 3, 48, x0 + 10, 59], fill=_c(p["skin"]))
    d.polygon([(x0 - 1, 58), (x0 + 14, 58), (x0 + 16, 64), (x0 - 3, 64)],
              fill=_c(p["fin"]))

CHARS = {
    "skeleton": {
        "pal": {"bone": (228, 224, 206), "bone_d": (186, 180, 158),
                "socket": (58, 50, 62)},
        "head": _head_skeleton, "torso": _torso_skeleton, "arm": _arm_skeleton,
        "leg": _leg_skeleton,
    },
    "piranha": {
        "pal": {"body": (178, 74, 86), "fin": (74, 126, 140),
                "tooth": (248, 246, 236), "socket": (52, 38, 48)},
        "head": _head_piranha, "torso": _torso_piranha, "arm": _arm_piranha,
        "leg": _leg_piranha,
    },
    "mud": {
        "pal": {"mud": (126, 100, 64), "mud_d": (94, 74, 44),
                "grass": (98, 134, 68), "socket": (58, 46, 34)},
        "head": _head_mud, "torso": _torso_mud, "arm": _arm_mud, "leg": _leg_mud,
    },
    "flame": {
        "pal": {"flame": (226, 104, 42), "ember": (255, 196, 92),
                "char": (76, 56, 52)},
        "head": _head_flame, "torso": _torso_flame, "arm": _arm_flame,
        "leg": _leg_flame,
    },
    "frost": {
        "pal": {"ice": (150, 206, 236), "ice_l": (226, 246, 255),
                "ice_d": (96, 150, 190), "socket": (54, 74, 102)},
        "head": _head_frost, "torso": _torso_frost, "arm": _arm_frost,
        "leg": _leg_frost,
    },
    "bird": {
        "pal": {"feather": (146, 158, 224), "feather_l": (192, 202, 246),
                "crest": (240, 214, 120), "beak": (238, 176, 64),
                "white": (250, 250, 252), "socket": (52, 48, 74)},
        "head": _head_bird, "torso": _torso_bird, "arm": _arm_bird,
        "leg": _leg_bird,
    },
    "rat": {
        "pal": {"fur": (128, 116, 134), "fur_l": (182, 172, 194),
                "fur_d": (94, 84, 100), "ear": (198, 152, 168),
                "nose": (228, 152, 162), "white": (250, 248, 252),
                "socket": (48, 42, 52)},
        "head": _head_rat, "torso": _torso_rat, "arm": _arm_rat, "leg": _leg_rat,
    },
    "shark": {
        "pal": {"skin": (102, 138, 184), "skin_l": (166, 202, 236),
                "belly": (238, 244, 250), "fin": (58, 84, 132),
                "hair": (44, 74, 126), "eye": (252, 212, 92),
                "socket": (26, 34, 54), "tooth": (248, 246, 236)},
        "head": _head_shark, "torso": _torso_shark, "arm": _arm_shark,
        "leg": _leg_shark,
    },
}


def build(cid):
    spec = CHARS[cid]
    pal = spec["pal"]
    folder = OUT / cid
    folder.mkdir(parents=True, exist_ok=True)
    parts = [("head", None), ("torso", None), ("arm", None)]
    for name, _ in parts:
        img, d = _canvas()
        spec[name](d, pal)
        _finish(img).save(folder / f"{name}.png")
    for x0, name in ((19, "leg_l"), (33, "leg_r")):
        img, d = _canvas()
        spec["leg"](d, x0, pal)
        _finish(img).save(folder / f"{name}.png")
    print(f"wrote parts/{cid}/ (head torso arm leg_l leg_r)")


def main():
    for cid in CHARS:
        build(cid)


if __name__ == "__main__":
    main()
