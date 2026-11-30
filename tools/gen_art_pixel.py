"""像素风美术。

和 `gen_art.py`（矢量风）产出**同一批文件名**，所以跑哪个就是哪个风格，
场景一行都不用改。想切回去：`python3 tools/gen_art.py`。

核心约定是**所有东西共用同一个"美术像素"的世界尺寸**。
如果角色的像素比树细，一眼就能看出不是一套的。做法是：
先按小尺寸画（1:1，无抗锯齿），再用 NEAREST 整数倍放大到目标贴图尺寸。

    环境   画布 / 2   → 贴图尺寸
    角色   画布 / 4   → 贴图尺寸

两边算出来的"一个美术像素 = 0.044 世界单位"，正好对齐。

配合的两件事（缺一不可）：
  1. 场景里所有 Sprite3D 的 `texture_filter` 必须是 Nearest，否则会糊。
  2. 角色分件的关节高度和 `character_rig.gd` 里的常量要对上。

用法：python3 tools/gen_art_pixel.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

import gen_ui_icons
import gen_menu_scene
import gen_mage

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites"
CHAR_DIR = OUT_DIR / "char"


# ── 调色板 ─────────────────────────────────────────────────────────────
# 刻意收窄。颜色少是像素风看起来"是一套"的主要原因。

INK = (30, 24, 38, 255)
SKIN = (240, 200, 158, 255)
SKIN_D = (198, 152, 112, 255)
HAIR = (96, 62, 48, 255)
WHITE = (238, 242, 246, 255)
EYE = (44, 34, 52, 255)

GRASS_D = (52, 84, 54, 255)
GRASS = (74, 116, 62, 255)
GRASS_L = (108, 152, 76, 255)

WOOD_D = (78, 52, 34, 255)
WOOD = (118, 80, 46, 255)
WOOD_L = (158, 112, 64, 255)

LEAF_D = (42, 94, 52, 255)
LEAF = (68, 136, 66, 255)
LEAF_L = (114, 182, 88, 255)

STONE_D = (84, 90, 104, 255)
STONE = (124, 130, 142, 255)
STONE_L = (170, 176, 188, 255)
MOSS = (86, 140, 68, 255)


MAGE_PALETTES = {
    "fire": {"robe": (196, 82, 58), "dark": (146, 52, 40), "trim": (250, 186, 104),
             "hat": (170, 64, 48), "boot": (100, 54, 40), "beard": (214, 128, 62)},
    "ice": {"robe": (108, 158, 214), "dark": (68, 110, 168), "trim": (204, 236, 255),
            "hat": (92, 140, 198), "boot": (58, 76, 110), "beard": (228, 238, 248)},
    "wind": {"robe": (96, 184, 168), "dark": (56, 132, 124), "trim": (196, 246, 232),
             "hat": (78, 162, 150), "boot": (56, 88, 84), "beard": (168, 156, 96)},
    "arcane": {"robe": (92, 82, 178), "dark": (60, 52, 126), "trim": (168, 152, 240),
               "hat": (80, 68, 158), "boot": (58, 46, 88), "beard": (196, 190, 210)},
}


def _opaque(rgb):
    return (rgb[0], rgb[1], rgb[2], 255)


# ── 工具 ───────────────────────────────────────────────────────────────


def _art(w: int, h: int):
    """开一张小画布。像素风不超采样 —— 抗锯齿正是要避开的东西。"""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _ink_outline(img: Image.Image, color=INK) -> Image.Image:
    """给不透明区域描一圈 1 像素的边。

    做法是把透明但挨着不透明的地方涂成墨色。画的时候四周留 1 像素边距即可。
    """
    w, h = img.size
    src = img.copy().load()
    px = img.load()
    neighbors = ((1, 0), (-1, 0), (0, 1), (0, -1))
    for y in range(h):
        for x in range(w):
            if src[x, y][3] != 0:
                continue
            for dx, dy in neighbors:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] != 0:
                    px[x, y] = color
                    break
    return img


def _save(img: Image.Image, scale: int, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((img.width * scale, img.height * scale), Image.NEAREST).save(path)


def _box(x0, y0, x1, y1):
    """PIL 的椭圆/矩形是闭区间，这里统一成左上闭右下开的习惯，少一个 off-by-one。"""
    return (x0, y0, x1 - 1, y1 - 1)


# ── 法师分件（画布 = 贴图尺寸 / 4）────────────────────────────────────
# 目标贴图尺寸：head 40x36, torso 48x52, arm 16x32, leg 16x32, hat 48x36
# 关节高度（单位=贴图像素，和 character_rig.gd 对齐）：
#   HIP 32 / TORSO_BOTTOM 28 / SHOULDER 60 / NECK 76 / HAT_BASE 104


## 分件全部用 64x88 的画布，和菜单立绘**同一套坐标**。
## 这样只要把各自的关节行对上，拼起来就和立绘一模一样，
## 不用为每个部件重新算一遍坐标（算错一个点整条胳膊就歪了）。
PART_W, PART_H = 64, 88
## 各部件在立绘坐标里的关节行（脚底 = 86）。
PIVOT_HAT, PIVOT_HEAD, PIVOT_TORSO = 22, 40, 80
PIVOT_ARM, PIVOT_LEG, PIVOT_STAFF = 46, 74, 82


def _tones(base):
    """五档色阶，和菜单立绘一致。"""
    return (tuple(max(0, int(c * 0.52)) for c in base),
            tuple(max(0, int(c * 0.74)) for c in base),
            tuple(base),
            tuple(min(255, int(c * 1.22)) for c in base),
            tuple(min(255, int(c * 1.42)) for c in base))


def _outline():
    return (26, 21, 32, 255)


def _head(palette) -> Image.Image:
    """头和胡子。画布 64x88，关节（脖子）在 y=40。"""
    img, d = _art(PART_W, PART_H)
    B = _tones(palette["beard"])
    S = _tones((240, 202, 158))
    O = _outline()

    def p(pts, c):
        d.polygon(pts, fill=c)

    d.polygon([(18, 32), (46, 32), (48, 42), (42, 50), (32, 53), (22, 50), (16, 42)], fill=O)
    p([(19, 33), (45, 33), (46, 42), (41, 48), (32, 51), (23, 48), (18, 42)], B[2])
    p([(19, 33), (30, 33), (28, 48), (23, 48), (18, 42)], B[3])
    p([(36, 37), (46, 37), (42, 48), (36, 50)], B[1])
    p([(38, 40), (46, 40), (42, 49), (38, 50)], B[0])
    for bx in (24, 30, 36, 42):
        d.line((bx, 40, bx - 1, 47), fill=B[1])
    d.polygon([(20, 20), (44, 20), (46, 34), (42, 40), (22, 40), (18, 34)], fill=O)
    p([(21, 21), (43, 21), (44, 33), (41, 38), (23, 38), (20, 33)], S[2])
    p([(33, 21), (43, 21), (44, 33), (41, 38), (33, 38)], S[1])
    p([(21, 21), (29, 21), (27, 38), (23, 38), (20, 33)], S[3])
    d.rectangle((24, 27, 30, 28), fill=O)
    d.rectangle((34, 27, 40, 28), fill=O)
    d.rectangle((24, 30, 30, 33), fill=(250, 250, 252, 255))
    d.rectangle((34, 30, 40, 33), fill=(250, 250, 252, 255))
    d.rectangle((26, 30, 28, 33), fill=(44, 34, 52, 255))
    d.rectangle((36, 30, 38, 33), fill=(44, 34, 52, 255))
    d.rectangle((31, 30, 33, 34), fill=S[1])
    return img


def _hat(palette) -> Image.Image:
    """尖帽。画布 64x88，关节（帽檐底）在 y=22。"""
    img, d = _art(PART_W, PART_H)
    H = _tones(tuple(int(c * 0.88) for c in palette["hat"]))
    T = _tones(palette["trim"])
    O = _outline()

    def p(pts, c):
        d.polygon(pts, fill=c)

    p([(32, 0), (26, 8), (24, 16), (44, 16), (40, 8), (34, 2)], O)
    p([(32, 1), (27, 8), (25, 15), (43, 15), (39, 8), (33, 3)], H[2])
    p([(33, 2), (39, 8), (43, 15), (33, 15)], H[1])
    p([(38, 4), (43, 15), (36, 15)], H[0])
    p([(31, 2), (27, 9), (25, 15), (30, 15)], H[4])
    p([(10, 16), (54, 16), (58, 24), (50, 28), (14, 28), (6, 24)], O)
    p([(11, 17), (53, 17), (56, 24), (49, 27), (15, 27), (8, 24)], H[2])
    p([(33, 17), (53, 17), (56, 24), (49, 27), (33, 27)], H[1])
    p([(44, 20), (56, 24), (49, 27), (40, 26)], H[0])
    p([(11, 17), (26, 17), (24, 27), (15, 27), (8, 24)], H[4])
    d.rectangle((14, 20, 49, 23), fill=T[1])
    d.rectangle((14, 20, 49, 21), fill=T[3])
    return img


def _torso(palette) -> Image.Image:
    """长袍。画布 64x88，关节（下摆）在 y=80。"""
    img, d = _art(PART_W, PART_H)
    R = _tones(palette["robe"])
    T = _tones(palette["trim"])
    O = _outline()

    def p(pts, c):
        d.polygon(pts, fill=c)

    p([(21, 42), (43, 42), (50, 80), (14, 80)], O)
    p([(22, 43), (42, 43), (48, 79), (16, 79)], R[2])
    p([(32, 43), (42, 43), (48, 79), (32, 79)], R[1])
    p([(41, 46), (48, 79), (32, 79), (38, 48)], R[0])
    p([(22, 43), (30, 43), (26, 79), (16, 79)], R[3])
    p([(22, 43), (26, 43), (22, 60), (18, 79)], R[4])
    # 弯曲的衣褶：走两段折线，比直线有布料感
    for fx, fy in ((27, 50), (24, 62), (30, 70)):
        d.line((fx, fy, fx - 1, fy + 7), fill=R[1])
        d.line((fx - 1, fy + 7, fx - 3, fy + 13), fill=R[1])
    d.line((40, 48, 42, 60), fill=R[1])
    d.line((42, 60, 45, 72), fill=R[1])
    # 下摆
    p([(14, 74), (50, 74), (50, 80), (14, 80)], T[1])
    p([(14, 74), (50, 74), (50, 76), (14, 76)], T[3])
    # 腰带 + 带扣
    d.rectangle((19, 56, 44, 61), fill=T[1])
    d.rectangle((19, 56, 44, 57), fill=T[3])
    d.rectangle((29, 55, 35, 62), fill=T[4])
    d.rectangle((31, 57, 33, 60), fill=T[0])
    # 胸前的符文
    for i, y in enumerate((46, 50)):
        d.rectangle((30 - i * 3, y, 34 + i * 3, y + 1), fill=T[4])
    return img


## 四肢和武器用**独立小画布**，枢轴放在正中间那条线上。
## 躯干/头/帽子用 64x88 的大画布没问题（它们不转），
## 但四肢要绕关节转，用大画布的话枢轴会偏，转起来就飞出去。
ARM_W, ARM_H = 20, 30      # 枢轴在顶边中心（肩膀）
LEG_W, LEG_H = 18, 16      # 枢轴在顶边中心（胯）
STAFF_W, STAFF_H = 18, 80  # 枢轴在握把那一点
STAFF_GRIP_ROW = 58


def _arm(palette) -> Image.Image:
    """一只手臂：袖子 + 手。枢轴在顶边中心。只画左手，右手翻转复用。"""
    img, d = _art(ARM_W, ARM_H)
    R = _tones(palette["robe"])
    S = _tones((240, 202, 158))
    O = _outline()

    def p(pts, c):
        d.polygon(pts, fill=c)

    p([(5, 0), (16, 0), (16, 18), (5, 18)], O)
    p([(6, 1), (15, 1), (15, 17), (6, 17)], R[2])
    p([(6, 1), (9, 1), (9, 17), (6, 17)], R[3])
    p([(12, 1), (15, 1), (15, 17), (12, 17)], R[1])
    d.rectangle((4, 15, 17, 20), fill=O)
    d.rectangle((5, 16, 16, 19), fill=R[0])
    # 手
    d.rectangle((4, 19, 16, 28), fill=O)
    d.rectangle((5, 20, 15, 27), fill=S[2])
    d.rectangle((5, 20, 9, 27), fill=S[3])
    d.rectangle((12, 20, 15, 27), fill=S[1])
    d.line((10, 21, 10, 26), fill=S[0])
    return img


def _leg(palette) -> Image.Image:
    """一只靴子。枢轴在顶边中心（胯）。"""
    img, d = _art(LEG_W, LEG_H)
    W = _tones((96, 70, 48))
    O = _outline()

    def p(pts, c):
        d.polygon(pts, fill=c)

    p([(1, 0), (14, 0), (16, 12), (0, 12)], O)
    p([(2, 1), (13, 1), (15, 11), (1, 11)], W[2])
    p([(8, 1), (13, 1), (15, 11), (8, 11)], W[1])
    p([(2, 1), (6, 1), (5, 11), (1, 11)], W[3])
    d.rectangle((0, 10, 16, 13), fill=W[0])
    return img


def _staff(palette) -> Image.Image:
    """法杖。枢轴在握把那一点（第 58 行），方便挂到手上。"""
    img, d = _art(STAFF_W, STAFF_H)
    W = _tones((132, 94, 58))
    T = _tones(palette["trim"])
    O = _outline()

    def p(pts, c):
        d.polygon(pts, fill=c)

    d.rectangle((8, 16, 12, 77), fill=W[2])
    d.rectangle((8, 16, 9, 77), fill=W[3])
    d.rectangle((11, 16, 12, 77), fill=W[0])
    # 缠绳
    for y in range(22, 74, 7):
        d.rectangle((7, y, 13, y + 2), fill=W[4])
        d.rectangle((7, y + 2, 13, y + 3), fill=W[0])
    # 杖头
    p([(5, 1), (15, 1), (17, 9), (15, 17), (5, 17), (3, 9)], O)
    p([(6, 2), (14, 2), (16, 9), (14, 16), (6, 16), (4, 9)], T[2])
    p([(7, 4), (13, 4), (14, 9), (13, 14), (7, 14), (6, 9)], T[4])
    d.rectangle((8, 5, 12, 13), fill=(255, 255, 255, 255))
    d.rectangle((8, 5, 9, 13), fill=T[3])
    return img


def mage_parts() -> None:
    # 立绘和分件都由 gen_mage 生成，保证两边一模一样
    gen_mage.generate(CHAR_DIR, OUT_DIR / "ui")



# ── 场景（画布 = 贴图尺寸 / 2）─────────────────────────────────────────


def tree() -> None:
    """阔叶树。画布 64x80，贴图 128x160。"""
    img, d = _art(64, 80)
    d.rectangle(_box(22, 76, 42, 79), fill=WOOD_D)          # 树根
    d.polygon([(28, 78), (36, 78), (35, 44), (29, 44)], fill=WOOD)
    d.polygon([(32, 78), (36, 78), (35, 44), (32, 44)], fill=WOOD_D)
    for y in (48, 56, 64, 72):                               # 树皮纹
        d.point((31, y), fill=WOOD_D)
    d.polygon([(31, 54), (20, 41), (23, 38), (33, 51)], fill=WOOD)
    d.polygon([(33, 51), (46, 38), (49, 41), (35, 54)], fill=WOOD_D)
    # 树冠：几团重叠的圆
    blobs = [(2, 9, 42, 45), (21, 2, 62, 38), (8, 19, 56, 52), (17, 26, 48, 54)]
    for b in blobs:
        d.ellipse(_box(*b), fill=LEAF)
    for b in blobs:                                          # 下方压暗
        x0, y0, x1, y1 = b
        d.ellipse(_box(x0 + (x1 - x0) * 2 // 5, y0 + (y1 - y0) // 2, x1, y1), fill=LEAF_D)
    for b in blobs:                                          # 左上提亮
        x0, y0, x1, y1 = b
        d.ellipse(_box(x0 + (x1 - x0) // 5, y0 + (y1 - y0) // 6,
                       x0 + (x1 - x0) * 3 // 5, y0 + (y1 - y0) * 5 // 12), fill=LEAF_L)
    _save(_ink_outline(img), 2, OUT_DIR / "tree.png")


def pine() -> None:
    """针叶树。画布 52x84，贴图 104x168。"""
    img, d = _art(52, 84)
    d.rectangle(_box(23, 80, 29, 83), fill=WOOD_D)
    d.rectangle(_box(24, 58, 28, 83), fill=WOOD)
    d.rectangle(_box(26, 58, 28, 83), fill=WOOD_D)
    for top, bottom, half in ((34, 68, 24), (17, 51, 19), (1, 36, 14)):
        cx = 26
        d.polygon([(cx, top), (cx - half, bottom), (cx + half, bottom)], fill=LEAF)
        d.polygon([(cx, top), (cx, bottom), (cx + half, bottom)], fill=LEAF_D)
        d.polygon([(cx, top), (cx - half * 3 // 5, bottom - 4), (cx - half // 8, bottom - 4)],
                  fill=LEAF_L)
    _save(_ink_outline(img), 2, OUT_DIR / "pine.png")


def stump() -> None:
    """树桩。画布 32x26，贴图 64x52。"""
    img, d = _art(32, 26)
    d.polygon([(8, 24), (24, 24), (22, 11), (10, 11)], fill=WOOD)
    d.polygon([(16, 24), (24, 24), (22, 11), (16, 11)], fill=WOOD_D)
    d.ellipse(_box(9, 7, 23, 14), fill=WOOD_L)
    d.ellipse(_box(11, 8, 21, 13), fill=WOOD)
    d.ellipse(_box(14, 10, 18, 12), fill=WOOD_D)
    _save(_ink_outline(img), 2, OUT_DIR / "stump.png")


def rock() -> None:
    """石头。画布 48x37，贴图 96x74。"""
    img, d = _art(48, 37)
    d.polygon([(3, 31), (9, 14), (21, 6), (37, 10), (46, 24), (43, 33)], fill=STONE_D)
    d.polygon([(9, 15), (21, 7), (36, 11), (26, 20)], fill=STONE_L)
    d.polygon([(26, 20), (36, 11), (46, 24), (43, 33), (28, 31)], fill=STONE)
    d.line([(21, 8), (24, 21), (19, 31)], fill=STONE_D)
    d.ellipse(_box(5, 20, 15, 28), fill=MOSS)
    d.ellipse(_box(29, 17, 39, 24), fill=MOSS)
    d.ellipse(_box(7, 21, 13, 26), fill=LEAF)
    _save(_ink_outline(img), 2, OUT_DIR / "rock.png")


def bush() -> None:
    """灌木。画布 32x24，贴图 64x48。"""
    img, d = _art(32, 24)
    for b in ((2, 9, 20, 23), (11, 5, 30, 23), (6, 11, 26, 23)):
        d.ellipse(_box(*b), fill=LEAF)
    for b in ((2, 9, 20, 23), (11, 5, 30, 23), (6, 11, 26, 23)):
        x0, y0, x1, y1 = b
        d.ellipse(_box(x0 + (x1 - x0) // 4, y0 + (y1 - y0) // 6,
                       x0 + (x1 - x0) * 3 // 5, y0 + (y1 - y0) // 2), fill=LEAF_L)
    _save(_ink_outline(img), 2, OUT_DIR / "bush.png")


def stone_tablet() -> None:
    """石碑。画布 32x48，贴图 64x96。"""
    img, d = _art(32, 48)
    d.polygon([(9, 46), (23, 46), (24, 10), (8, 10)], fill=STONE)
    d.polygon([(16, 46), (23, 46), (24, 10), (16, 10)], fill=STONE_D)
    d.polygon([(8, 10), (24, 10), (22, 5), (10, 5)], fill=STONE_L)
    for i in range(4):
        y = 16 + i * 7
        d.rectangle(_box(12, y, 20, y + 2), fill=(122, 206, 244, 255))
        d.point((13, y), fill=(190, 236, 255, 255))
    _save(_ink_outline(img), 2, OUT_DIR / "stone_tablet.png")


def enemy() -> None:
    """史莱姆。画布 24x24，贴图 48x48。中性灰，靠染色标属性。"""
    img, d = _art(24, 24)
    d.ellipse(_box(1, 6, 23, 22), fill=(214, 218, 226, 255))
    d.ellipse(_box(1, 14, 23, 22), fill=(160, 166, 176, 255))
    d.ellipse(_box(5, 9, 11, 13), fill=(244, 247, 252, 255))
    d.rectangle(_box(8, 13, 10, 16), fill=EYE)
    d.rectangle(_box(14, 13, 16, 16), fill=EYE)
    d.point((8, 13), fill=WHITE)
    d.point((14, 13), fill=WHITE)
    _save(_ink_outline(img), 2, OUT_DIR / "enemy.png")


def npc() -> None:
    """村民。画布 32x32，贴图 64x64。"""
    img, d = _art(32, 32)
    cloth = (198, 130, 68, 255)
    cloth_d = (152, 96, 48, 255)
    d.polygon([(10, 30), (22, 30), (20, 16), (12, 16)], fill=cloth)
    d.polygon([(16, 30), (22, 30), (20, 16), (16, 16)], fill=cloth_d)
    d.rectangle(_box(12, 16, 20, 19), fill=(186, 78, 74, 255))
    d.rectangle(_box(12, 10, 20, 17), fill=SKIN)
    d.rectangle(_box(11, 6, 21, 12), fill=HAIR)
    d.rectangle(_box(12, 12, 14, 14), fill=EYE)
    d.rectangle(_box(18, 12, 20, 14), fill=EYE)
    _save(_ink_outline(img), 2, OUT_DIR / "npc.png")


def beast() -> None:
    """魔兽：四足的野兽。画布 40x26，贴图 80x52。

    刻意和史莱姆一样画成中性灰 —— 属性靠 modulate 染色，
    底色带色的话火和冰染出来都是脏的。
    """
    img, d = _art(40, 26)
    body, dark, light = (214, 218, 226, 255), (150, 156, 168, 255), (244, 247, 252, 255)
    for x in (6, 13, 26, 33):                     # 四条腿
        d.rectangle(_box(x, 17, x + 3, 25), fill=dark)
    d.ellipse(_box(5, 7, 36, 20), fill=body)      # 躯干
    d.ellipse(_box(15, 12, 36, 20), fill=dark)
    d.polygon([(34, 9), (39, 4), (37, 13)], fill=body)   # 尾巴
    d.ellipse(_box(1, 6, 15, 18), fill=body)      # 头
    d.rectangle(_box(0, 12, 7, 16), fill=dark)    # 吻部
    d.polygon([(4, 7), (8, 1), (11, 7)], fill=light)     # 角
    d.point((5, 11), fill=(28, 42, 34, 255))
    d.point((10, 11), fill=(28, 42, 34, 255))
    _save(_ink_outline(img), 2, OUT_DIR / "beast.png")


def goblin() -> None:
    """哥布林：小个子人形。画布 20x26，贴图 40x52。"""
    img, d = _art(20, 26)
    body, dark, light = (214, 218, 226, 255), (150, 156, 168, 255), (244, 247, 252, 255)
    d.rectangle(_box(6, 20, 9, 25), fill=dark)    # 腿
    d.rectangle(_box(11, 20, 14, 25), fill=dark)
    d.rectangle(_box(5, 12, 15, 21), fill=body)   # 身体
    d.rectangle(_box(10, 12, 15, 21), fill=dark)
    d.rectangle(_box(2, 13, 5, 19), fill=body)    # 手臂
    d.rectangle(_box(15, 13, 18, 19), fill=body)
    d.ellipse(_box(4, 3, 16, 14), fill=body)      # 头
    d.polygon([(5, 7), (0, 3), (6, 10)], fill=light)     # 尖耳
    d.polygon([(15, 7), (20, 3), (14, 10)], fill=light)
    d.point((8, 8), fill=(28, 42, 34, 255))
    d.point((12, 8), fill=(28, 42, 34, 255))
    d.rectangle(_box(17, 9, 19, 21), fill=(138, 96, 58, 255))   # 棍子
    _save(_ink_outline(img), 2, OUT_DIR / "goblin.png")


def rock_small() -> None:
    """哥布林扔的石头。画布 8x8，贴图 16x16。"""
    img, d = _art(8, 8)
    d.polygon([(1, 6), (2, 2), (5, 1), (7, 4), (6, 7)], fill=(124, 130, 142, 255))
    d.polygon([(2, 3), (5, 2), (6, 5), (3, 6)], fill=(170, 176, 188, 255))
    _save(img, 2, OUT_DIR / "rock_small.png")


def projectile() -> None:
    """法术弹。画布 16x16，贴图 32x32。"""
    img, d = _art(16, 16)
    d.ellipse(_box(1, 1, 15, 15), fill=(150, 200, 255, 110))
    d.ellipse(_box(3, 3, 13, 13), fill=(196, 226, 255, 200))
    d.ellipse(_box(5, 5, 11, 11), fill=WHITE)
    _save(img, 2, OUT_DIR / "projectile.png")


# ── 地面：可平铺的像素草地 ─────────────────────────────────────────────


def ground() -> None:
    """草地。56x56 直接输出（不再放大），否则像素会比场景里其他东西细。

    草地铺满 2.5 世界单位，56 像素 → 一个美术像素 0.0446 世界单位，
    和树石的 0.044 对齐。
    """
    w = h = 56
    img = Image.new("RGBA", (w, h), GRASS)
    d = ImageDraw.Draw(img)
    # 逐像素的伪随机。频率很高，所以跨接缝处看不出突变，等于无缝。
    for y in range(h):
        for x in range(w):
            v = ((x * 7 + y * 13) ^ (x * y)) % 11
            if v == 0:
                img.putpixel((x, y), GRASS_D)
            elif v == 3:
                img.putpixel((x, y), GRASS_L)
    # 草叶按 14 像素网格摆，56 能被 14 整除，而且叶片都离边界 3 像素以上，
    # 所以既不会被切，也不会跨接缝。
    for gy in range(4):
        for gx in range(4):
            if (gx + gy * 3) % 2:
                continue
            x = gx * 14 + (3 if gy % 2 else 8)
            y = gy * 14 + 7
            d.line([(x, y), (x, y - 3)], fill=GRASS_L)
            d.line([(x + 2, y), (x + 2, y - 2)], fill=GRASS_D)
    img.save(OUT_DIR / "ground.png")
    print("wrote ground.png")


# ── 其余小资源（沿用矢量版，像素风下依然协调）──────────────────────────


def shadow() -> None:
    w = h = 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i in range(10):
        t = i / 9.0
        rx = 30 - 26 * t
        d.ellipse(_box(32 - rx, 32 - rx * 0.7, 32 + rx, 32 + rx * 0.7),
                  fill=(0, 0, 0, int(30 + 105 * t)))
    img.save(OUT_DIR / "shadow.png")


def fog_vignette() -> None:
    w = h = 256
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    c = (w - 1) / 2.0
    max_d = (c * c + c * c) ** 0.5
    for y in range(h):
        for x in range(w):
            dd = (((x - c) ** 2 + (y - c) ** 2) ** 0.5) / max_d
            t = max(0.0, (dd - 0.18) / 0.82)
            px[x, y] = (230, 241, 251, int(250 * (t ** 1.15)))
    img.save(OUT_DIR / "fog_vignette.png")


def heat_haze() -> None:
    import math
    w = h = 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = math.sin(x / w * math.tau * 3.0 + math.sin(y / h * math.tau) * 1.5)
            v += math.sin(y / h * math.tau * 2.0) * 0.6
            px[x, y] = (255, 238, 208, int(max(0.0, v) * 34))
    img.save(OUT_DIR / "heat_haze.png")


def acid_spitter() -> None:
    """喷酸怪：鼓鼓的小个子，背上一个酸囊。画布 20x26，贴图 40x52。"""
    img, d = _art(20, 26)
    body, dark, light = (110, 176, 98, 255), (64, 120, 68, 255), (170, 220, 132, 255)
    acid = (196, 246, 96, 255)
    d.rectangle(_box(6, 20, 9, 25), fill=dark)      # 腿
    d.rectangle(_box(11, 20, 14, 25), fill=dark)
    d.ellipse(_box(3, 10, 17, 22), fill=body)       # 鼓起来的身体
    d.ellipse(_box(11, 8, 18, 16), fill=acid)       # 背上的酸囊
    d.ellipse(_box(3, 3, 14, 13), fill=body)        # 头
    d.polygon([(2, 8), (-1, 5), (3, 11)], fill=light)     # 触须
    d.polygon([(12, 8), (20, 5), (13, 11)], fill=light)
    d.point((6, 8), fill=(28, 42, 34, 255))
    d.point((10, 8), fill=(28, 42, 34, 255))
    d.rectangle(_box(7, 11, 11, 13), fill=acid)     # 喷酸口
    _save(_ink_outline(img), 2, OUT_DIR / "acid_spitter.png")


def acid_flask() -> None:
    """喷酸怪扔出来的酸液。画布 8x8，贴图 16x16。"""
    img, d = _art(8, 8)
    d.ellipse(_box(1, 2, 6, 7), fill=(150, 214, 84, 255))
    d.ellipse(_box(2, 3, 5, 6), fill=(214, 250, 140, 255))
    d.point((4, 4), fill=(250, 255, 220, 255))
    _save(img, 2, OUT_DIR / "acid_flask.png")

if __name__ == "__main__":
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    ground()
    tree()
    pine()
    stump()
    rock()
    bush()
    stone_tablet()
    enemy()
    npc()
    beast()
    goblin()
    rock_small()
    acid_spitter()
    acid_flask()
    projectile()
    shadow()
    fog_vignette()
    heat_haze()
    mage_parts()
    gen_ui_icons.generate(OUT_DIR)
    gen_menu_scene.generate(OUT_DIR)
    print("done")
