"""沙漠机器人美术：四位精英机器人 + 大 BOSS「铁骸巨像」。

规格见 docs/art/robots/沙漠机器人美术标准.md：
  · 精英 112×112，BOSS 144×144；透明底、逐帧、朝画面右（向左由游戏 flip_h）
  · 帧表同怪物标准：idle 4 / move 6 / attack 6 / hurt 2 / death 6 / spawn 4 / special_slam 6 / special 6
  · 像素风：1px 深色描边、3~4 档平涂、左上来光

用法：python3 tools/gen_desert_robots.py
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "monsters"

INK = (26, 28, 38, 255)
STEEL_L = (188, 198, 210, 255)
STEEL = (140, 152, 166, 255)
STEEL_D = (92, 102, 118, 255)
STEEL_DD = (58, 66, 80, 255)
BRASS = (196, 148, 70, 255)
BRASS_D = (128, 90, 40, 255)
DARK = (36, 40, 50, 255)

KINDS = {
    # 名称: 画布, 主发光色
    "robot_shield": {"w": 112, "h": 112, "glow": (90, 200, 235, 255)},
    "robot_cannon": {"w": 112, "h": 112, "glow": (255, 150, 60, 255)},
    "robot_blade": {"w": 112, "h": 112, "glow": (240, 80, 70, 255)},
    "robot_bomb": {"w": 112, "h": 112, "glow": (255, 210, 80, 255)},
    "boss_robot": {"w": 144, "h": 144, "glow": (255, 70, 60, 255)},
}

ACTIONS = {
    "idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4,
    "special_slam": 6, "special": 6,
}


def _box(x0, y0, x1, y1):
    return (x0, y0, x1 - 1, y1 - 1)


class Pic:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def rect(self, x0, y0, x1, y1, col):
        self.d.rectangle(_box(x0, y0, x1, y1), fill=col)

    def ell(self, x0, y0, x1, y1, col):
        self.d.ellipse(_box(x0, y0, x1, y1), fill=col)

    def poly(self, pts, col):
        self.d.polygon(pts, fill=col)

    def line(self, pts, col, w=1):
        self.d.line(pts, fill=col, width=w)


def outline(img: Image.Image) -> Image.Image:
    """透明但挨着不透明的地方描 1 像素墨线。"""
    w, h = img.size
    src = img.copy().load()
    px = img.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] != 0:
                    px[x, y] = INK
                    break
    return img


def _shade(c, k):
    return (max(0, min(255, int(c[0] * k))), max(0, min(255, int(c[1] * k))),
            max(0, min(255, int(c[2] * k))), 255)


def _glow(glow, k):
    return (min(255, int(glow[0] * k)), min(255, int(glow[1] * k)),
            min(255, int(glow[2] * k)), 255)


# ── 通用零件 ────────────────────────────────────────────────────────────


def _legs(p: Pic, kind: str, y0: int, leg: int, x_l: int, x_r: int, w: int = 14, boot_w: int = 20):
    """两条机械腿。leg = -1 / 0 / 1 控制前后摆动。"""
    for i, x in enumerate((x_l, x_r)):
        dx = (leg * 3) if i == 0 else (-leg * 3)
        # 大腿
        p.rect(x, y0, x + w, y0 + 14, STEEL_D)
        p.rect(x, y0, x + 4, y0 + 14, STEEL)
        # 小腿
        p.rect(x + 2, y0 + 14, x + w - 2, y0 + 24, STEEL_DD)
        # 脚（朝右，前掌伸出）
        p.rect(x - 2 + dx, y0 + 24, x + boot_w + dx, y0 + 31, STEEL_D)
        p.rect(x - 2 + dx, y0 + 24, x + boot_w + dx, y0 + 26, STEEL_L)
        p.rect(x + w - 4 + dx, y0 + 28, x + boot_w + dx, y0 + 31, STEEL_DD)


def _torso(p: Pic, x0: int, y0: int, x1: int, y1: int, glow, glow_k: float, core=True,
           core_w: int = 12, core_h: int = 12):
    # 主体（下宽上窄的机甲胸）
    p.poly([(x0 + 4, y0), (x1 - 4, y0), (x1, y0 + 8), (x1, y1), (x0, y1), (x0, y0 + 8)], STEEL)
    # 左侧高光
    p.poly([(x0 + 4, y0), (x0 + 12, y0), (x0 + 12, y1), (x0, y1), (x0, y0 + 8)], STEEL_L)
    # 右侧暗面
    p.poly([(x1 - 8, y0), (x1 - 4, y0), (x1, y0 + 8), (x1, y1), (x1 - 8, y1)], STEEL_D)
    # 胸甲条
    p.rect(x0 + 6, y0 + 6, x1 - 6, y0 + 12, STEEL_D)
    p.rect(x0 + 6, y0 + 6, x1 - 6, y0 + 8, STEEL_L)
    # 胸口核心
    if core:
        cx = (x0 + x1) // 2
        cy = (y0 + y1) // 2 + 2
        p.ell(cx - core_w // 2 - 2, cy - core_h // 2 - 2, cx + core_w // 2 + 2, cy + core_h // 2 + 2, STEEL_DD)
        p.ell(cx - core_w // 2, cy - core_h // 2, cx + core_w // 2, cy + core_h // 2, _glow(glow, glow_k))
        if core_w >= 8 and core_h >= 8:
            p.ell(cx - core_w // 2 + 2, cy - core_h // 2 + 2, cx - 1, cy - 1, _glow(glow, 2.0))


def _head(p: Pic, x0: int, y0: int, w: int, h: int, glow, glow_k: float, eye_h: int = 6,
          eye_w: int = 10, crest: bool = True):
    # 头盔外壳
    p.rect(x0 + 2, y0, x0 + w - 2, y0 + h, STEEL)
    p.rect(x0 + 4, y0 - 2, x0 + w - 4, y0 + 2, STEEL_L)
    p.rect(x0, y0 + 4, x0 + 2, y0 + h - 4, STEEL_D)
    p.rect(x0 + w - 4, y0 + 2, x0 + w, y0 + h - 6, STEEL_D)
    # 面罩（朝右）
    p.rect(x0 + 8, y0 + h // 2 - eye_h // 2, x0 + w - 4, y0 + h // 2 + eye_h // 2, DARK)
    # 发光眼（靠右）
    ex = x0 + w - 6 - eye_w
    p.rect(ex, y0 + h // 2 - eye_h // 2 + 1, ex + eye_w, y0 + h // 2 + eye_h // 2 - 1, _glow(glow, glow_k))
    # 头顶冠 / 天线
    if crest:
        p.rect(x0 + w // 2 - 2, y0 - 8, x0 + w // 2 + 2, y0, STEEL_D)
        p.rect(x0 + w // 2 - 2, y0 - 10, x0 + w // 2 + 2, y0 - 8, _glow(glow, glow_k))


# ── 五种机器人 ──────────────────────────────────────────────────────────


def robot_shield(p: Pic, pose: dict):
    """盾卫「铁壁」：大盾在前，脸在盾后。"""
    g = pose["glow"]
    _legs(p, "shield", 82, pose["leg"], 42, 62)
    _torso(p, 38, 42, 82, 86, g, 1.0)
    # 后臂 + 战锤（攻击时抡起来）
    hammer_dy = -int(pose["arm"] * 16)
    p.rect(30, 46, 38, 58, STEEL_D)
    p.rect(24, 56 + hammer_dy // 2, 32, 78 + hammer_dy // 2, STEEL_D)
    p.rect(20, 74 + hammer_dy, 38, 84 + hammer_dy, STEEL_DD)
    p.rect(20, 74 + hammer_dy, 38, 77 + hammer_dy, STEEL_L)
    # 大盾（在身前，遮住右半边）
    sx = 74 + int(pose["arm"] * 12)
    p.rect(sx, 38, sx + 30, 96, STEEL_D)
    p.rect(sx + 2, 40, sx + 28, 94, STEEL)
    p.rect(sx + 4, 42, sx + 12, 92, STEEL_L)
    p.rect(sx + 22, 42, sx + 28, 92, STEEL_DD)
    # 盾徽：上箭头 + 铆钉
    p.poly([(sx + 15, 52), (sx + 24, 66), (sx + 19, 66), (sx + 19, 80),
            (sx + 11, 80), (sx + 11, 66), (sx + 6, 66)], BRASS)
    for bx, by in ((sx + 5, 44), (sx + 25, 44), (sx + 5, 88), (sx + 25, 88)):
        p.rect(bx, by, bx + 3, by + 3, BRASS_D)
    _head(p, 46, 20, 32, 24, g, 1.0, crest=True)


def robot_cannon(p: Pic, pose: dict):
    """重炮机：肩扛炮管，独占一格的圆眼。"""
    g = pose["glow"]
    _legs(p, "cannon", 86, pose["leg"], 36, 64, w=16, boot_w=22)
    _torso(p, 32, 46, 86, 90, g, 1.0, core=False)
    # 肩炮：从背后伸到前面
    p.rect(44, 28, 92, 44, STEEL_D)
    p.rect(44, 28, 92, 32, STEEL_L)
    p.rect(50, 32, 86, 40, STEEL_DD)
    # 炮口（后坐力往后退一格）
    rec = int(pose["arm"] * 6)
    mx = 92 - rec
    p.rect(mx, 24, mx + 14, 48, STEEL_D)
    p.rect(mx, 24, mx + 14, 28, STEEL_L)
    p.rect(mx + 10, 27, mx + 14, 45, DARK)
    # 炮口火光（攻击时）
    if pose["arm"] > 0.6:
        p.ell(mx + 14, 28, mx + 28, 46, _glow(g, 1.6))
        p.ell(mx + 16, 32, mx + 24, 42, (255, 250, 220, 255))
    # 头：一只大圆眼
    p.rect(48, 18, 78, 42, STEEL)
    p.rect(50, 16, 74, 20, STEEL_L)
    p.rect(48, 22, 50, 40, STEEL_D)
    p.ell(56, 22, 76, 40, DARK)
    p.ell(62, 26, 74, 38, _glow(g, 1.0))
    p.ell(64, 28, 68, 32, (255, 255, 255, 255))
    # 排气管
    for x in (28, 32):
        p.rect(x, 40, x + 4, 60, STEEL_DD)


def robot_blade(p: Pic, pose: dict):
    """刀锋机：细长机身 + 长刃，冲起来是一条线。"""
    g = pose["glow"]
    _legs(p, "blade", 84, pose["leg"], 48, 62, w=11, boot_w=16)
    _torso(p, 42, 44, 76, 88, g, 1.0, core_w=8, core_h=8)
    # 后臂
    p.rect(34, 48, 42, 58, STEEL_D)
    p.rect(30, 58, 36, 74, STEEL_D)
    # 前臂 + 长刃（arm 0 = 斜向下拖着，1 = 抡过头顶）
    p.rect(74, 50, 84, 62, STEEL_D)
    hx, hy = 84, 54
    ty = 76 - int(pose["arm"] * 48)
    p.poly([(hx, hy - 3), (108, ty - 3), (108, ty + 3), (hx, hy + 7)], STEEL_L)
    p.line([(hx, hy + 4), (106, ty + 1)], STEEL_D)
    p.line([(96, 66 - int(pose["arm"] * 30)), (108, ty - 2)], _glow(g, 1.4))
    # 头：窄面罩 + 天线
    _head(p, 48, 18, 28, 26, g, 1.0, eye_w=8, crest=True)
    # 背上的刀架
    p.poly([(40, 50), (30, 40), (34, 36), (44, 46)], STEEL_D)


def robot_bomb(p: Pic, pose: dict):
    """自爆机：圆滚滚的球体 + 引信，越接近爆炸越亮。"""
    g = pose["glow"]
    k = 1.0 + pose["arm"] * 1.2
    # 两条短腿
    for x in (38, 62):
        p.rect(x, 86, x + 12, 98, STEEL_D)
        p.rect(x - 2, 96, x + 16, 104, STEEL_DD)
    # 球体
    p.ell(28, 36, 86, 94, STEEL_D)
    p.ell(32, 40, 82, 90, STEEL)
    p.ell(36, 44, 58, 72, STEEL_L)
    # 黄黑警示带
    p.rect(30, 76, 84, 82, BRASS)
    for x in range(36, 84, 10):
        p.poly([(x, 82), (x + 5, 76), (x + 9, 76), (x + 4, 82)], DARK)
    # 大眼（朝右）
    p.ell(52, 48, 78, 72, DARK)
    p.ell(58, 52, 74, 68, _glow(g, k))
    p.ell(62, 54, 68, 60, (255, 255, 255, 255))
    # 愤怒的眉
    p.poly([(50, 48), (76, 54), (76, 50), (52, 44)], STEEL_DD)
    # 引信 + 火花
    p.line([(58, 38), (64, 28), (72, 24)], STEEL_DD, 2)
    p.ell(68 - 2, 16, 80, 28, _glow(g, k))
    p.ell(71, 19, 77, 25, (255, 255, 255, 255))
    # 裂缝
    if pose["arm"] > 0.4:
        p.line([(40, 54), (48, 62), (42, 68)], STEEl_CRACK)
        p.line([(72, 78), (78, 84)], STEEl_CRACK)


def boss_robot(p: Pic, pose: dict):
    """铁骸巨像：重装大机器人，胸口核心是最大的发光点。"""
    g = pose["glow"]
    _legs(p, "boss", 104, pose["leg"], 44, 82, w=20, boot_w=30)
    # 肩甲
    p.poly([(18, 48), (44, 40), (48, 76), (20, 82)], STEEL_D)
    p.poly([(104, 48), (126, 42), (128, 78), (104, 82)], STEEL_D)
    p.poly([(18, 48), (44, 40), (44, 48), (22, 56)], STEEL_L)
    # 躯干
    _torso(p, 34, 44, 110, 110, g, 1.0, core_w=20, core_h=20)
    # 胸口核心外框
    p.ell(60, 62, 88, 94, STEEL_DD)
    p.ell(64, 66, 84, 90, _glow(g, 1.0))
    p.ell(69, 70, 77, 78, (255, 255, 255, 255))
    # 左臂（后）巨锤
    p.rect(12, 62, 24, 74, STEEL_D)
    p.rect(4, 70 + int(pose["arm"] * 8), 20, 100 + int(pose["arm"] * 8), STEEL_DD)
    p.rect(4, 70 + int(pose["arm"] * 8), 20, 75 + int(pose["arm"] * 8), STEEL_L)
    # 右臂炮
    p.rect(112, 56, 126, 70, STEEL_D)
    p.rect(120, 50 + int(pose["arm"] * 10), 140, 74 + int(pose["arm"] * 10), STEEL_D)
    p.rect(120, 50 + int(pose["arm"] * 10), 140, 55 + int(pose["arm"] * 10), STEEL_L)
    p.rect(134, 54 + int(pose["arm"] * 10), 140, 70 + int(pose["arm"] * 10), DARK)
    if pose["arm"] > 0.6:
        p.ell(140, 52, 144, 72, _glow(g, 1.6))
    # 头 + 双角
    p.rect(58, 14, 90, 46, STEEL)
    p.rect(60, 12, 88, 18, STEEL_L)
    p.rect(58, 20, 62, 44, STEEL_D)
    p.rect(64, 24, 88, 40, DARK)
    p.rect(76, 28, 88, 36, _glow(g, 1.0))
    p.poly([(58, 14), (46, 0), (54, 0), (66, 14)], STEEL_D)
    p.poly([(82, 14), (94, 0), (86, 0), (74, 14)], STEEL_D)
    # 肩部天线
    p.rect(40, 34, 44, 44, STEEL_DD)
    p.rect(108, 34, 112, 44, STEEL_DD)
    p.rect(40, 30, 44, 34, _glow(g, 1.0))
    p.rect(108, 30, 112, 34, _glow(g, 1.0))


STEEl_CRACK = (70, 76, 88, 255)

DRAWERS = {
    "robot_shield": robot_shield,
    "robot_cannon": robot_cannon,
    "robot_blade": robot_blade,
    "robot_bomb": robot_bomb,
    "boss_robot": boss_robot,
}


def make_frame(kind: str, pose: dict) -> Image.Image:
    info = KINDS[kind]
    p = Pic(info["w"], info["h"])
    DRAWERS[kind](p, pose)
    img = outline(p.img)
    return img


def _flatten(img: Image.Image, bg=(0, 0, 0, 0)):
    out = Image.new("RGBA", img.size, bg)
    out.alpha_composite(img)
    return out


def _flash(img: Image.Image, k: float) -> Image.Image:
    """受击白闪：整体往白里混一点。"""
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            px[x, y] = (min(255, int(r + (255 - r) * k)), min(255, int(g + (255 - g) * k)),
                        min(255, int(b + (255 - b) * k)), a)
    return img


def _fade(img: Image.Image, k: float) -> Image.Image:
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a != 0:
                px[x, y] = (r, g, b, int(a * k))
    return img


def _scale_at_feet(img: Image.Image, s: float) -> Image.Image:
    if s >= 0.999:
        return img
    w = max(1, int(img.width * s))
    h = max(1, int(img.height * s))
    small = img.resize((w, h), Image.NEAREST)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(small, ((img.width - w) // 2, img.height - h))
    return out


def _tilt(img: Image.Image, deg: float, drop: int = 0) -> Image.Image:
    if abs(deg) < 0.01 and drop == 0:
        return img
    rot = img.rotate(-deg, resample=Image.NEAREST, expand=False, center=(img.width // 2, img.height - 4))
    if drop:
        out = Image.new("RGBA", img.size, (0, 0, 0, 0))
        out.alpha_composite(rot, (0, drop))
        return out
    return rot


def _debris(img: Image.Image, seed: int, n: int = 6) -> Image.Image:
    px = img.load()
    w, h = img.size
    import random
    rnd = random.Random(seed)
    for _ in range(n):
        x = rnd.randrange(10, w - 6)
        y = rnd.randrange(10, h - 10)
        c = rnd.choice([STEEL_D, STEEL_DD, BRASS_D])
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
            if 0 <= x + dx < w and 0 <= y + dy < h:
                px[x + dx, y + dy] = c
    return img


def frames(kind: str):
    glow = KINDS[kind]["glow"]

    def base(**kw):
        pose = {"leg": 0, "arm": 0.0, "glow": glow, "dy": 0}
        pose.update(kw)
        return pose

    out = {}
    # idle：轻微起伏 + 核心呼吸
    for i, (dy, gk) in enumerate(((0, 0.85), (1, 1.0), (0, 1.25), (-1, 1.0))):
        img = make_frame(kind, base(dy=dy, glow=_glow(glow, gk)))
        out[("idle", i)] = img
    # move：迈步
    for i in range(6):
        leg = (1, 0, -1, 0, 1, 0)[i]
        img = make_frame(kind, base(leg=leg, dy=(0 if i % 2 == 0 else 1)))
        out[("move", i)] = img
    # attack：挥击/后坐
    for i, arm in enumerate((0.0, 0.3, 0.7, 1.0, 0.7, 0.3)):
        img = make_frame(kind, base(arm=arm))
        out[("attack", i)] = img
    # hurt：白闪 2 帧
    for i, k in enumerate((0.75, 0.35)):
        img = make_frame(kind, base())
        out[("hurt", i)] = _flash(img, k)
    # death：倾倒 + 碎片 + 淡出（最后一帧停住）
    for i in range(6):
        img = make_frame(kind, base(glow=_glow(glow, 0.25)))
        img = _tilt(img, deg=8 * i, drop=i * 2)
        img = _debris(img, seed=1000 + i, n=4 + i * 3)
        img = _fade(img, 1.0 - i * 0.14)
        out[("death", i)] = img
    # spawn：从地面升起 + 闪白
    for i, s in enumerate((0.35, 0.6, 0.85, 1.0)):
        img = make_frame(kind, base(glow=_glow(glow, 1.4)))
        img = _scale_at_feet(img, s)
        img = _flash(img, 0.55 if i < 2 else 0.2)
        out[("spawn", i)] = img
    # special_slam：举高再砸下
    for i, arm in enumerate((0.2, 0.6, 1.0, 1.0, 0.4, 0.1)):
        img = make_frame(kind, base(arm=arm, glow=_glow(glow, 1.5 if i in (2, 3) else 1.0)))
        out[("special_slam", i)] = img
    # special：蓄力（核心高亮 + 白闪脉冲）
    for i, gk in enumerate((1.0, 1.6, 2.2, 1.6, 1.0, 0.8)):
        img = make_frame(kind, base(glow=_glow(glow, gk)))
        if i in (2, 3):
            _flash(img, 0.12)
        out[("special", i)] = img

    # 每帧按脚底对齐（内容高度与画布底边留 3px）
    for key, img in out.items():
        out[key] = _fix_feet(img)
    return out


def _fix_feet(img: Image.Image) -> Image.Image:
    """把内容整体下移，让最下面一行不透明像素贴到画布底边 - 3。"""
    bbox = img.getbbox()
    if bbox is None:
        return img
    bottom = bbox[3]
    shift = (img.height - 3) - bottom
    if shift == 0:
        return img
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(img, (0, shift))
    return out


def shell() -> Image.Image:
    """重炮炮弹：暗铁壳 + 橙色引信芯（24×24）。"""
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((2, 2, 21, 21), fill=INK)
    d.ellipse((3, 3, 20, 20), fill=STEEL_D)
    d.ellipse((5, 5, 18, 18), fill=(255, 150, 60, 255))
    d.ellipse((8, 8, 15, 15), fill=(255, 236, 170, 255))
    d.rectangle((10, 6, 13, 17), fill=(255, 255, 255, 255))
    return img


def main() -> None:
    n = 0
    for kind in KINDS:
        folder = OUT / kind
        folder.mkdir(parents=True, exist_ok=True)
        fr = frames(kind)
        for (action, i), img in fr.items():
            img.save(folder / ("%s_%02d.png" % (action, i)))
            n += 1
    shell().save(ROOT / "assets" / "sprites" / "robot_shell.png")
    print("desert robots: %d files + robot_shell.png -> %s" % (n, OUT))


if __name__ == "__main__":
    main()
