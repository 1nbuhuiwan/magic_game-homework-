"""生成游戏美术。

初版美术，全部用代码画。选这条路而不是生成式出图，是因为分件动画需要
**精确的关节枢轴**和**统一的调色板**：每个部件都必须在已知的坐标上对齐，
不同法师之间只换颜色不换形状。代码画能保证这两件事，出图做不到。

角色是**剪影分件（paper-doll）**：腿 / 躯干 / 手 / 头 / 帽子各自一张图，
在引擎里拼成一个朝向相机的平面，靠旋转各部件做动作。
所以每张图都有一个明确的枢轴（关节）位置，见下面的 PART 定义。

用法：python3 tools/gen_art.py
换成正式美术时，覆盖 assets/sprites/ 下的同名文件即可，枢轴位置别动。
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

import gen_ui_icons

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "sprites"
CHAR_DIR = OUT_DIR / "char"

SS = 4  # 超采样倍数


# ── 基础工具 ───────────────────────────────────────────────────────────


def _canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _save(img: Image.Image, w: int, h: int, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((w, h), Image.LANCZOS).save(path)


def _outline(layer: Image.Image, color=(38, 30, 52, 255), width=2) -> Image.Image:
    """给画好的部件描一圈边。做法是把 alpha 撑大一圈垫在底下。"""
    grown = layer.getchannel("A").filter(ImageFilter.MaxFilter(width * SS * 2 + 1))
    back = Image.new("RGBA", layer.size, color)
    back.putalpha(grown)
    back.alpha_composite(layer)
    return back


def _shade(color, factor: float, alpha: int = 255):
    return (int(color[0] * factor), int(color[1] * factor), int(color[2] * factor), alpha)


def _mix(a, b, t: float):
    return (int(a[0] + (b[0] - a[0]) * t),
            int(a[1] + (b[1] - a[1]) * t),
            int(a[2] + (b[2] - a[2]) * t), 255)


def _r(size) -> tuple:
    """把浮点坐标换成 PIL 要的整数元组。"""
    x0, y0, x1, y1 = size
    return (round(x0 * SS), round(y0 * SS), round(x1 * SS), round(y1 * SS))


def _poly(points, fill):
    return [(round(x * SS), round(y * SS)) for x, y in points], fill


# ── 法师调色板 ─────────────────────────────────────────────────────────


MAGE_PALETTES = {
    "arcane": {
        "robe": (92, 82, 178), "robe_dark": (60, 52, 126), "trim": (172, 156, 244),
        "hat": (80, 68, 158), "hat_dark": (52, 44, 112),
        "boot": (58, 46, 88), "skin": (246, 210, 174), "hair": (72, 54, 62),
        "star": (206, 186, 255),
    },
    "fire": {
        "robe": (196, 82, 58), "robe_dark": (146, 52, 40), "trim": (255, 190, 110),
        "hat": (168, 62, 48), "hat_dark": (118, 40, 32),
        "boot": (96, 52, 40), "skin": (246, 210, 174), "hair": (108, 52, 38),
        "star": (255, 214, 140),
    },
    "ice": {
        "robe": (108, 158, 214), "robe_dark": (68, 110, 168), "trim": (206, 238, 255),
        "hat": (92, 140, 198), "hat_dark": (58, 96, 152),
        "boot": (58, 74, 108), "skin": (246, 214, 182), "hair": (108, 128, 156),
        "star": (226, 246, 255),
    },
    "wind": {
        "robe": (96, 184, 168), "robe_dark": (56, 132, 124), "trim": (198, 246, 232),
        "hat": (78, 162, 150), "hat_dark": (46, 112, 106),
        "boot": (56, 84, 82), "skin": (246, 212, 176), "hair": (86, 116, 108),
        "star": (216, 255, 244),
    },
}


# ── 角色分件 ───────────────────────────────────────────────────────────
# 每张图的枢轴（关节）位置写在注释里，引擎里的 offset 要按它算。


def _head(palette: dict) -> Image.Image:
    """头。枢轴在底边中心。"""
    w, h = 34, 32
    img, d = _canvas(w, h)
    skin = palette["skin"]

    # 脖子
    d.rectangle(_r((14, 26, 20, 32)), fill=_shade(skin, 0.86))
    # 脸
    d.ellipse(_r((4, 4, 30, 30)), fill=skin)
    # 头发：盖住额头和两侧
    d.ellipse(_r((3, 2, 31, 20)), fill=palette["hair"])
    d.ellipse(_r((3, 8, 11, 24)), fill=palette["hair"])
    d.ellipse(_r((23, 8, 31, 24)), fill=palette["hair"])
    # 脸的下半再补一次，别被头发吃掉
    d.ellipse(_r((7, 13, 27, 30)), fill=skin)
    # 眼睛
    d.ellipse(_r((10, 17, 14, 22)), fill=(48, 38, 54))
    d.ellipse(_r((20, 17, 24, 22)), fill=(48, 38, 54))
    d.ellipse(_r((11, 18, 12.6, 19.6)), fill=(255, 255, 255))
    d.ellipse(_r((21, 18, 22.6, 19.6)), fill=(255, 255, 255))
    # 腮红
    d.ellipse(_r((7.5, 22, 11.5, 24.5)), fill=(240, 150, 140, 120))
    d.ellipse(_r((22.5, 22, 26.5, 24.5)), fill=(240, 150, 140, 120))
    return _outline(img)


def _torso(palette: dict) -> Image.Image:
    """长袍和躯干。枢轴在底边中心。"""
    w, h = 46, 56
    img, d = _canvas(w, h)
    robe = palette["robe"]

    # 袍身：肩窄下摆宽
    d.polygon(*_poly([(12, 4), (34, 4), (40, 52), (6, 52)], robe))
    # 右下暗面
    d.polygon(*_poly([(23, 4), (34, 4), (40, 52), (23, 52)], _shade(robe, 0.78)))
    # 领口
    d.polygon(*_poly([(15, 4), (31, 4), (23, 14)], _shade(robe, 0.66)))
    d.ellipse(_r((13, 2, 33, 10)), fill=palette["trim"])
    d.ellipse(_r((15, 4, 31, 11)), fill=_shade(robe, 0.66))
    # 腰带
    d.rectangle(_r((9, 30, 37, 36)), fill=palette["trim"])
    d.rectangle(_r((9, 30, 37, 33)), fill=_shade(palette["trim"], 1.08))
    # 下摆装饰
    d.rectangle(_r((8, 48, 38, 52)), fill=palette["trim"])
    return _outline(img)


def _arm(palette: dict) -> Image.Image:
    """袖子加手。枢轴在顶边中心（肩膀）。"""
    w, h = 16, 34
    img, d = _canvas(w, h)
    robe = palette["robe"]

    # 袖子：上宽下窄
    d.polygon(*_poly([(3, 2), (13, 2), (12, 22), (4, 22)], robe))
    d.polygon(*_poly([(8, 2), (13, 2), (12, 22), (8, 22)], _shade(robe, 0.78)))
    # 袖口
    d.rectangle(_r((3.5, 19, 12.5, 23)), fill=palette["trim"])
    # 手
    d.ellipse(_r((4, 22, 12, 32)), fill=palette["skin"])
    d.ellipse(_r((8, 24, 12.5, 32)), fill=_shade(palette["skin"], 0.9))
    return _outline(img)


def _leg(palette: dict) -> Image.Image:
    """腿加靴子。枢轴在顶边中心（胯）。"""
    w, h = 18, 32
    img, d = _canvas(w, h)

    d.polygon(*_poly([(5, 2), (13, 2), (13, 20), (5, 20)], _shade(palette["boot"], 1.15)))
    # 靴子
    d.polygon(*_poly([(3, 18), (15, 18), (15, 29), (2, 29)], palette["boot"]))
    d.ellipse(_r((2, 25, 16, 32)), fill=_shade(palette["boot"], 1.05))
    d.polygon(*_poly([(9, 18), (15, 18), (15, 29), (9, 29)], _shade(palette["boot"], 0.8)))
    return _outline(img)


def _hat(palette: dict) -> Image.Image:
    """尖顶帽。枢轴在底边中心。"""
    w, h = 50, 38
    img, d = _canvas(w, h)
    hat = palette["hat"]

    # 帽檐
    d.ellipse(_r((1, 26, 49, 36)), fill=_shade(hat, 0.82))
    d.ellipse(_r((3, 24, 47, 33)), fill=hat)
    # 帽身：稍微弯一点的锥
    d.polygon(*_poly([(15, 30), (35, 30), (33, 12), (28, 2), (22, 6), (17, 16)], hat))
    d.polygon(*_poly([(25, 30), (35, 30), (33, 12), (28, 2), (25, 4)], _shade(hat, 0.78)))
    # 帽带
    d.polygon(*_poly([(15, 24), (35, 24), (35.5, 29), (14.5, 29)], palette["trim"]))
    # 星
    cx, cy, r = 24.0, 13.0, 3.4
    d.polygon(*_poly([
        (cx, cy - r), (cx + r * 0.42, cy - r * 0.42), (cx + r, cy),
        (cx + r * 0.42, cy + r * 0.42), (cx, cy + r),
        (cx - r * 0.42, cy + r * 0.42), (cx - r, cy),
        (cx - r * 0.42, cy - r * 0.42),
    ], palette["star"]))
    return _outline(img)


def mage_parts() -> None:
    """每个法师一套分件。形状一样，只换调色板。"""
    for name, palette in MAGE_PALETTES.items():
        folder = CHAR_DIR / name
        _save(_head(palette), 34, 32, folder / "head.png")
        _save(_torso(palette), 46, 56, folder / "torso.png")
        _save(_arm(palette), 16, 34, folder / "arm.png")
        _save(_leg(palette), 18, 32, folder / "leg.png")
        _save(_hat(palette), 50, 38, folder / "hat.png")
        print(f"wrote char/{name}/ (5 parts)")


# ── 场景 ───────────────────────────────────────────────────────────────


def _blob_canopy(d, blobs, color, dark, light):
    """一团树冠：先铺底色，再压暗下半，最后提亮左上。"""
    for box in blobs:
        d.ellipse(_r(box), fill=color)
    for box in blobs:
        x0, y0, x1, y1 = box
        d.ellipse(_r((x0 + (x1 - x0) * 0.36, y0 + (y1 - y0) * 0.54, x1, y1)), fill=dark)
    for box in blobs:
        x0, y0, x1, y1 = box
        # 高光收小、偏上，太大就会让树冠看起来像云。
        d.ellipse(_r((x0 + (x1 - x0) * 0.2, y0 + (y1 - y0) * 0.12,
                      x0 + (x1 - x0) * 0.58, y0 + (y1 - y0) * 0.42)), fill=light)


def tree() -> None:
    """阔叶树。底边贴地。"""
    w, h = 128, 160
    img, d = _canvas(w, h)
    bark, bark_dark = (108, 76, 50), (78, 52, 34)
    leaf, leaf_dark, leaf_light = (74, 142, 72), (46, 100, 54), (122, 186, 104)

    # 树根
    d.polygon(*_poly([(46, 158), (82, 158), (76, 140), (52, 140)], bark_dark))
    # 树干
    d.polygon(*_poly([(55, 158), (75, 158), (70, 86), (60, 86)], bark))
    d.polygon(*_poly([(65, 158), (75, 158), (70, 86), (65, 86)], bark_dark))
    # 树皮纹
    for i in range(4):
        y = 96 + i * 15
        d.line([round(62 * SS), round(y * SS), round(64 * SS), round((y + 9) * SS)],
               fill=bark_dark, width=SS)
    # 分枝
    d.polygon(*_poly([(63, 108), (40, 82), (46, 76), (67, 102)], bark))
    d.polygon(*_poly([(67, 102), (92, 76), (97, 82), (70, 108)], bark_dark))
    # 树冠
    _blob_canopy(d, [
        (4, 18, 84, 90),
        (42, 4, 124, 76),
        (16, 38, 112, 104),
        (34, 52, 96, 108),
    ], leaf, leaf_dark, leaf_light)
    _save(img, w, h, OUT_DIR / "tree.png")


def pine() -> None:
    """针叶树。和阔叶树拉开轮廓差异，好认。"""
    w, h = 104, 168
    img, d = _canvas(w, h)
    bark, bark_dark = (96, 68, 46), (68, 46, 32)
    leaf, leaf_dark, leaf_light = (56, 118, 78), (34, 84, 58), (96, 162, 106)

    d.polygon(*_poly([(46, 166), (58, 166), (55, 120), (49, 120)], bark))
    d.polygon(*_poly([(52, 166), (58, 166), (55, 120), (52, 120)], bark_dark))
    # 三层塔形树冠，从下往上
    for i, (top, bottom, half) in enumerate([(74, 132, 46), (38, 100, 38), (4, 70, 28)]):
        cx = 52
        d.polygon(*_poly([(cx, top), (cx - half, bottom), (cx + half, bottom)], leaf))
        d.polygon(*_poly([(cx, top), (cx, bottom), (cx + half, bottom)],
                         leaf_dark if i % 2 else _shade(leaf, 0.84)))
        d.polygon(*_poly([(cx, top), (cx - half * 0.6, bottom - 6), (cx - half * 0.1, bottom - 6)],
                         leaf_light))
    _save(img, w, h, OUT_DIR / "pine.png")


def stump() -> None:
    """树桩。给场景加点变化。"""
    w, h = 64, 52
    img, d = _canvas(w, h)
    bark, bark_dark = (110, 78, 52), (78, 52, 34)
    d.polygon(*_poly([(16, 48), (48, 48), (45, 22), (19, 22)], bark))
    d.polygon(*_poly([(32, 48), (48, 48), (45, 22), (32, 22)], bark_dark))
    # 截面
    d.ellipse(_r((17, 14, 47, 28)), fill=(176, 138, 96))
    d.ellipse(_r((20, 16, 44, 26)), fill=(150, 114, 78))
    d.ellipse(_r((28, 19, 36, 24)), fill=(126, 94, 64))
    _save(img, w, h, OUT_DIR / "stump.png")


def rock() -> None:
    """大石头。带青苔。"""
    w, h = 96, 74
    img, d = _canvas(w, h)
    stone, stone_dark, stone_light = (128, 130, 140), (92, 95, 108), (168, 171, 182)

    d.polygon(*_poly([(6, 62), (18, 28), (42, 12), (74, 20), (92, 48), (86, 66)],
                     stone_dark))
    d.polygon(*_poly([(18, 30), (42, 14), (72, 22), (52, 40)], stone_light))
    d.polygon(*_poly([(52, 40), (72, 22), (92, 48), (86, 66), (56, 62)], stone))
    # 裂缝
    d.line([round(42 * SS), round(16 * SS), round(48 * SS), round(42 * SS),
            round(38 * SS), round(62 * SS)], fill=_shade(stone_dark, 0.86), width=2 * SS)
    # 青苔
    for box, col in [((10, 40, 30, 56), (74, 122, 66)), ((58, 34, 78, 48), (64, 108, 60))]:
        d.ellipse(_r(box), fill=col)
        d.ellipse(_r((box[0] + 4, box[1] + 2, box[2] - 4, box[3] - 2)), fill=_shade(col, 1.2))
    _save(img, w, h, OUT_DIR / "rock.png")


def bush() -> None:
    w, h = 64, 48
    img, d = _canvas(w, h)
    leaf, leaf_dark, leaf_light = (70, 134, 70), (44, 96, 52), (118, 180, 100)
    _blob_canopy(d, [(4, 18, 40, 46), (22, 10, 60, 46), (12, 22, 52, 46)],
                 leaf, leaf_dark, leaf_light)
    _save(img, w, h, OUT_DIR / "bush.png")


def stone_tablet() -> None:
    w, h = 64, 96
    img, d = _canvas(w, h)
    stone, dark, light = (132, 130, 142), (102, 100, 114), (166, 164, 176)
    d.polygon(*_poly([(18, 92), (46, 92), (48, 20), (16, 20)], stone))
    d.polygon(*_poly([(32, 92), (46, 92), (48, 20), (32, 20)], dark))
    d.polygon(*_poly([(16, 20), (48, 20), (44, 9), (20, 9)], light))
    for i in range(4):
        y = 32 + i * 13
        d.rectangle(_r((24, y, 40, y + 3)), fill=(122, 206, 244))
        d.rectangle(_r((24, y, 40, y + 1.2)), fill=(190, 236, 255))
    _save(img, w, h, OUT_DIR / "stone_tablet.png")


# ── 地面：可平铺 ───────────────────────────────────────────────────────


def _value_noise(size: int, cells: int, seed: int) -> Image.Image:
    """周期性值噪声。因为格点取模，左右上下天然接得上。"""
    rng = random.Random(seed)
    grid = [[rng.random() for _ in range(cells)] for _ in range(cells)]
    out = Image.new("L", (size, size))
    px = out.load()
    step = size / cells
    for y in range(size):
        gy = y / step
        y0 = int(gy) % cells
        y1 = (y0 + 1) % cells
        fy = gy - int(gy)
        fy = fy * fy * (3 - 2 * fy)
        for x in range(size):
            gx = x / step
            x0 = int(gx) % cells
            x1 = (x0 + 1) % cells
            fx = gx - int(gx)
            fx = fx * fx * (3 - 2 * fx)
            top = grid[y0][x0] * (1 - fx) + grid[y0][x1] * fx
            bottom = grid[y1][x0] * (1 - fx) + grid[y1][x1] * fx
            px[x, y] = int((top * (1 - fy) + bottom * fy) * 255)
    return out


def ground() -> None:
    """草地。四边可无缝平铺。"""
    size = 192
    rng = random.Random(7)
    base = (58, 88, 56)
    dark = (40, 66, 42)
    light = (86, 124, 74)

    # 两层噪声叠出斑驳感
    n1 = _value_noise(size, 4, 11)
    n2 = _value_noise(size, 12, 23)
    img = Image.new("RGBA", (size, size))
    px = img.load()
    p1, p2 = n1.load(), n2.load()
    for y in range(size):
        for x in range(size):
            t = (p1[x, y] / 255.0) * 0.68 + (p2[x, y] / 255.0) * 0.32
            col = _mix(dark, light, t)
            px[x, y] = (_mix(base, col, 0.75))

    # 草叶和小石子。每个都画 9 次保证跨界后仍然接得上。
    d = ImageDraw.Draw(img)
    for _ in range(140):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        length = rng.uniform(2.0, 4.2)
        col = _shade(light, rng.uniform(1.0, 1.25)) if rng.random() < 0.6 \
            else _shade(dark, rng.uniform(0.85, 1.0))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line([(x + ox) * 1, (y + oy) * 1, (x + ox + rng.uniform(-1, 1)),
                        (y + oy - length)], fill=col, width=1)
    for _ in range(26):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        rr = rng.uniform(1.2, 2.4)
        col = _shade((120, 118, 116), rng.uniform(0.9, 1.1))
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.ellipse([(x + ox - rr), (y + oy - rr * 0.7),
                           (x + ox + rr), (y + oy + rr * 0.7)], fill=col)

    img.save(OUT_DIR / "ground.png")
    print("wrote ground.png")


# ── 其余小资源 ─────────────────────────────────────────────────────────


def enemy() -> None:
    """史莱姆。中性浅灰，靠染色标属性。"""
    w, h = 48, 48
    img, d = _canvas(w, h)
    body, dark, light = (216, 220, 226), (162, 168, 178), (246, 249, 253)
    d.ellipse(_r((3, 13, 45, 45)), fill=body)
    d.ellipse(_r((3, 29, 45, 45)), fill=dark)
    d.ellipse(_r((12, 18, 22, 26)), fill=light)
    for ex in (17, 30):
        d.ellipse(_r((ex, 25, ex + 6, 33)), fill=(28, 42, 34))
        d.ellipse(_r((ex + 2, 27, ex + 4, 29)), fill=(255, 255, 255))
    _save(img, w, h, OUT_DIR / "enemy.png")


def npc() -> None:
    w, h = 64, 64
    img, d = _canvas(w, h)
    cloth, cloth_dark = (198, 130, 68), (152, 96, 48)
    skin, hair = (244, 210, 174), (96, 70, 52)
    d.polygon(*_poly([(21, 60), (43, 60), (39, 32), (25, 32)], cloth))
    d.polygon(*_poly([(32, 60), (43, 60), (39, 32), (32, 32)], cloth_dark))
    d.rectangle(_r((25, 32, 39, 37)), fill=(186, 78, 74))
    d.ellipse(_r((25, 20, 39, 34)), fill=skin)
    d.chord(_r((22, 13, 42, 32)), 180, 360, fill=hair)
    d.ellipse(_r((28, 25, 31, 28)), fill=(48, 38, 40))
    d.ellipse(_r((33, 25, 36, 28)), fill=(48, 38, 40))
    _save(img, w, h, OUT_DIR / "npc.png")


def beast() -> None:
    """魔兽。和史莱姆一样画成中性灰，属性靠染色。"""
    w, h = 80, 52
    img, d = _canvas(w, h)
    body, dark, light = (214, 218, 226), (150, 156, 168), (246, 249, 253)
    for x in (12, 26, 52, 66):
        d.rectangle(_r((x, 34, x + 7, 50)), fill=dark)
    d.ellipse(_r((10, 14, 72, 40)), fill=body)
    d.ellipse(_r((30, 24, 72, 40)), fill=dark)
    d.polygon(*_poly([(68, 18), (78, 8), (74, 26)], body))
    d.ellipse(_r((2, 12, 30, 36)), fill=body)
    d.rectangle(_r((0, 24, 14, 32)), fill=dark)
    d.polygon(*_poly([(8, 14), (16, 2), (22, 14)], light))
    d.ellipse(_r((9, 20, 13, 24)), fill=(28, 42, 34))
    d.ellipse(_r((20, 20, 24, 24)), fill=(28, 42, 34))
    _save(_outline(img), w, h, OUT_DIR / "beast.png")


def goblin() -> None:
    """哥布林。"""
    w, h = 40, 52
    img, d = _canvas(w, h)
    body, dark, light = (214, 218, 226), (150, 156, 168), (246, 249, 253)
    d.rectangle(_r((12, 40, 18, 50)), fill=dark)
    d.rectangle(_r((22, 40, 28, 50)), fill=dark)
    d.rectangle(_r((10, 24, 30, 42)), fill=body)
    d.rectangle(_r((20, 24, 30, 42)), fill=dark)
    d.rectangle(_r((4, 26, 10, 38)), fill=body)
    d.rectangle(_r((30, 26, 36, 38)), fill=body)
    d.ellipse(_r((8, 6, 32, 28)), fill=body)
    d.polygon(*_poly([(10, 14), (0, 6), (12, 20)], light))
    d.polygon(*_poly([(30, 14), (40, 6), (28, 20)], light))
    d.ellipse(_r((14, 15, 18, 20)), fill=(28, 42, 34))
    d.ellipse(_r((22, 15, 26, 20)), fill=(28, 42, 34))
    d.rectangle(_r((33, 18, 38, 42)), fill=(138, 96, 58))
    _save(_outline(img), w, h, OUT_DIR / "goblin.png")


def rock_small() -> None:
    w, h = 16, 16
    img, d = _canvas(w, h)
    d.polygon(*_poly([(2, 12), (4, 4), (10, 2), (14, 8), (12, 14)], (124, 130, 142)))
    d.polygon(*_poly([(4, 6), (10, 4), (12, 10), (6, 12)], (170, 176, 188)))
    _save(_outline(img), w, h, OUT_DIR / "rock_small.png")


def projectile() -> None:
    w = h = 32
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for radius, color in ((15, (150, 200, 255, 70)), (11, (176, 218, 255, 130)),
                          (8, (218, 238, 255, 210)), (4, (255, 255, 255, 255))):
        d.ellipse(_r((16 - radius, 16 - radius, 16 + radius, 16 + radius)), fill=color)
    _save(img, w, h, OUT_DIR / "projectile.png")


def shadow() -> None:
    w = h = 64
    img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i in range(12):
        t = i / 11.0
        rx = 30 - 26 * t
        d.ellipse(_r((32 - rx, 32 - rx * 0.7, 32 + rx, 32 + rx * 0.7)),
                  fill=(0, 0, 0, int(28 + 112 * t)))
    _save(img, w, h, OUT_DIR / "shadow.png")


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
    w = h = 128
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = math.sin(x / w * math.tau * 3.0 + math.sin(y / h * math.tau) * 1.5)
            v += math.sin(y / h * math.tau * 2.0) * 0.6
            px[x, y] = (255, 238, 208, int(max(0.0, v) * 34))
    img.save(OUT_DIR / "heat_haze.png")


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
    projectile()
    shadow()
    fog_vignette()
    heat_haze()
    mage_parts()
    gen_ui_icons.generate(OUT_DIR)
    print("done")
