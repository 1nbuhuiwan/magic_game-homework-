"""沙漠机器人美术：四位精英机器人 + 大 BOSS「铁骸巨像」。

黄沙遗迹出土的古代战争机械：
  · 深靛墨线、剥落象牙装甲、金铜包边、暗钢活塞关节、红布与发光能量层
  · 精英 112×112，BOSS 144×144；透明底、逐帧、朝右 3/4（向左由游戏 flip_h）
  · idle 4 / move 6 / attack 6 / hurt 2 / death 6 / spawn 4 / special_slam 6 / special 6

用法：.venv-art/bin/python tools/gen_desert_robots.py
只重写 5 个怪物目录下的 200 张帧（不写炮弹等其他资源）。
规格见 docs/art/robots/沙漠机器人美术标准.md
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "monsters"

# ── 调色板 ──────────────────────────────────────────────────────────────
INK = (26, 28, 38, 255)
INK_SOFT = (46, 48, 64, 255)
WHITE = (255, 252, 242, 255)

STEEL_HI = (214, 226, 238, 255)
STEEL_L = (174, 188, 205, 255)
STEEL = (124, 139, 160, 255)
STEEL_D = (84, 98, 121, 255)
STEEL_DD = (52, 63, 85, 255)
STEEL_DDD = (31, 38, 55, 255)

IVORY_HI = (252, 242, 219, 255)
IVORY_L = (236, 220, 185, 255)
IVORY = (208, 187, 148, 255)
IVORY_D = (158, 136, 106, 255)
IVORY_DD = (102, 85, 78, 255)

BRASS_HI = (255, 230, 153, 255)
BRASS_L = (232, 191, 103, 255)
BRASS = (197, 149, 70, 255)
BRASS_D = (134, 91, 43, 255)
BRASS_DD = (80, 53, 35, 255)

RED_HI = (250, 142, 112, 255)
RED_L = (224, 86, 68, 255)
RED = (178, 49, 48, 255)
RED_D = (114, 28, 39, 255)
RED_DD = (70, 23, 36, 255)

HAZ_HI = (255, 239, 155, 255)
HAZ_L = (245, 207, 92, 255)
HAZ = (214, 170, 58, 255)
HAZ_D = (149, 111, 43, 255)

SAND_HI = (226, 198, 146, 255)
SAND = (178, 143, 96, 255)
SAND_D = (118, 92, 68, 255)

WHITE_HOT = (255, 252, 235, 255)

# 四档材质：(base, highlight, shadow, deep)
P_IVORY = (IVORY, IVORY_L, IVORY_D, IVORY_DD)
P_IVORY_HI = (IVORY_L, IVORY_HI, IVORY, IVORY_D)
P_IVORY_L = (IVORY_L, IVORY_HI, IVORY, IVORY_D)
P_BRASS = (BRASS, BRASS_L, BRASS_D, BRASS_DD)
P_STEEL = (STEEL, STEEL_L, STEEL_D, STEEL_DD)
P_STEEL_D = (STEEL_D, STEEL, STEEL_DD, STEEL_DDD)
P_STEEL_DD = (STEEL_DD, STEEL_D, STEEL_DDD, (18, 22, 34, 255))
P_STEEL_DDD = (STEEL_DDD, STEEL_DD, INK, (14, 16, 26, 255))
P_STEEL_L = (STEEL_L, STEEL_HI, STEEL, STEEL_D)
P_RED = (RED, RED_L, RED_D, RED_DD)

KINDS = {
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


# ── 颜色与几何工具 ──────────────────────────────────────────────────────
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return (int(a[0] + (b[0] - a[0]) * t),
            int(a[1] + (b[1] - a[1]) * t),
            int(a[2] + (b[2] - a[2]) * t), 255)


def shade(c, k):
    return (max(0, min(255, int(c[0] * k))),
            max(0, min(255, int(c[1] * k))),
            max(0, min(255, int(c[2] * k))), 255)


def glow_palette(glow, level=1.0):
    """按能量强度返回 (outer, mid, bright, core)，低亮也保持识别色。"""
    lv = max(0.12, min(2.6, level))
    g = (glow[0], glow[1], glow[2], 255)
    outer = mix(shade(g, 0.40), g, max(0.0, min(0.80, (lv - 0.12) * 0.66)))
    mid = mix(g, WHITE, max(0.0, min(0.46, (lv - 0.78) * 0.26)))
    bright = mix(g, WHITE_HOT, max(0.24, min(0.86, 0.20 + lv * 0.33)))
    core = mix(bright, WHITE_HOT, 0.88)
    return outer, mid, bright, core


# 2D 仿射：(a, b, c, d, e, f) → x'=a*x+c*y+e, y'=b*x+d*y+f
ID_XF = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)


def xf_mul(a, b):
    """先应用 b，再应用 a。"""
    a0, a1, a2, a3, a4, a5 = a
    b0, b1, b2, b3, b4, b5 = b
    return (a0 * b0 + a2 * b1, a1 * b0 + a3 * b1,
            a0 * b2 + a2 * b3, a1 * b2 + a3 * b3,
            a0 * b4 + a2 * b5 + a4, a1 * b4 + a3 * b5 + a5)


def xf_trans(dx, dy):
    return (1.0, 0.0, 0.0, 1.0, float(dx), float(dy))


def xf_rot(deg, px=0.0, py=0.0):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    m = (c, s, -s, c, 0.0, 0.0)
    if px == 0.0 and py == 0.0:
        return m
    return xf_mul(xf_trans(px, py), xf_mul(m, xf_trans(-px, -py)))


def xf_scale(sx, sy, px=0.0, py=0.0):
    m = (float(sx), 0.0, 0.0, float(sy), 0.0, 0.0)
    if px == 0.0 and py == 0.0:
        return m
    return xf_mul(xf_trans(px, py), xf_mul(m, xf_trans(-px, -py)))


def xf_pt(xf, x, y):
    return (xf[0] * x + xf[2] * y + xf[4], xf[1] * x + xf[3] * y + xf[5])


def xf_chain(*xfs):
    """从左到右依次应用：最右先作用于局部坐标。"""
    out = ID_XF
    for m in xfs:
        out = xf_mul(out, m)
    return out


def limb_xf(ox, oy, deg=0.0, flip=1):
    """肢体局部坐标：+y 向下，deg>0 向画面右（前）摆，deg<0 向后摆。"""
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    # 旋转 -deg：局部 (0,1) → (sin, cos)
    m = (c, -s, s, c, 0.0, 0.0)
    if flip == -1:
        m = xf_mul(m, (-1.0, 0.0, 0.0, 1.0, 0.0, 0.0))
    return xf_mul(xf_trans(ox, oy), m)


def ell_pts(cx, cy, rx, ry, n=None):
    if n is None:
        n = 28 if max(rx, ry) >= 12 else (20 if max(rx, ry) >= 6 else 14)
    return [(cx + rx * math.cos(2 * math.pi * i / n),
             cy + ry * math.sin(2 * math.pi * i / n)) for i in range(n)]


def _ip(pts):
    return [(int(round(x)), int(round(y))) for x, y in pts]


class Layer:
    __slots__ = ("w", "h", "im", "d")

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def copy(self):
        out = Layer(self.w, self.h)
        out.im = self.im.copy()
        out.d = ImageDraw.Draw(out.im)
        return out

    def poly(self, pts, col, xf=ID_XF):
        tp = _ip([xf_pt(xf, x, y) for x, y in pts])
        if len(tp) >= 3:
            self.d.polygon(tp, fill=col)

    def rect(self, x0, y0, x1, y1, col, xf=ID_XF):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col, xf)

    def ell(self, cx, cy, rx, ry, col, xf=ID_XF):
        if xf == ID_XF:
            self.d.ellipse((int(round(cx - rx)), int(round(cy - ry)),
                            int(round(cx + rx)) - 1, int(round(cy + ry)) - 1), fill=col)
        else:
            self.poly(ell_pts(cx, cy, rx, ry), col, xf)

    def line(self, pts, col, width=1, xf=ID_XF):
        tp = _ip([xf_pt(xf, x, y) for x, y in pts])
        if len(tp) >= 2:
            self.d.line(tp, fill=col, width=width)

    def poly_outline(self, pts, col=INK, xf=ID_XF, width=1):
        tp = _ip([xf_pt(xf, x, y) for x, y in pts])
        if len(tp) >= 2:
            self.d.line(tp + [tp[0]], fill=col, width=width)

    def dot(self, x, y, col, xf=ID_XF):
        px, py = xf_pt(xf, x, y)
        px, py = int(round(px)), int(round(py))
        if 0 <= px < self.w and 0 <= py < self.h:
            self.im.putpixel((px, py), col)

    def dots(self, pts, col, xf=ID_XF):
        for x, y in pts:
            self.dot(x, y, col, xf)

    def text_pixels(self, pts, col, xf=ID_XF):
        self.dots(pts, col, xf)

    def composite(self, other, dx=0, dy=0):
        if dx == 0 and dy == 0:
            self.im.alpha_composite(other.im)
        else:
            self.im.alpha_composite(other.im, (int(dx), int(dy)))


def _shift_mask(mask, dx, dy):
    w, h = mask.size
    out = ImageChops.offset(mask, dx, dy)
    d = ImageDraw.Draw(out)
    if dx > 0:
        d.rectangle((0, 0, dx - 1, h - 1), fill=0)
    elif dx < 0:
        d.rectangle((w + dx, 0, w - 1, h - 1), fill=0)
    if dy > 0:
        d.rectangle((0, 0, w - 1, dy - 1), fill=0)
    elif dy < 0:
        d.rectangle((0, h + dy, w - 1, h - 1), fill=0)
    return out


def _poly_mask(w, h, pts, xf=ID_XF):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon(_ip([xf_pt(xf, x, y) for x, y in pts]), fill=255)
    return m


def _mask_color(p: Layer, mask, col, alpha=255):
    if alpha < 255:
        mask = mask.point(lambda v: int(v * alpha / 255))
    solid = Image.new("RGBA", (p.w, p.h), col)
    solid.putalpha(mask)
    p.im.alpha_composite(solid)


def clipped(p: Layer, pts, xf, fn):
    """在给定多边形内部绘制 fn(tmp)。"""
    mask = _poly_mask(p.w, p.h, pts, xf)
    tmp = Layer(p.w, p.h)
    fn(tmp)
    tmp.im.putalpha(ImageChops.multiply(tmp.im.getchannel("A"), mask))
    p.im.alpha_composite(tmp.im)


def mask_clipped(p: Layer, mask, fn):
    tmp = Layer(p.w, p.h)
    fn(tmp)
    tmp.im.putalpha(ImageChops.multiply(tmp.im.getchannel("A"), mask))
    p.im.alpha_composite(tmp.im)


def plate(p: Layer, pts, xf, cols, ink=INK, outline=True, hi=1, lo=2, deep=True):
    """左上受光的倒角装甲板：cols=(base, light, shadow, deep)。"""
    base, light, shadow, deepc = cols
    m = _poly_mask(p.w, p.h, pts, xf)
    p.poly(pts, base, xf)
    hi_m = ImageChops.multiply(m, ImageChops.invert(_shift_mask(m, hi, hi)))
    _mask_color(p, hi_m, light)
    if lo > 0:
        lo_m = ImageChops.multiply(m, ImageChops.invert(_shift_mask(m, -lo, -lo)))
        _mask_color(p, lo_m, shadow)
    if deep and lo >= 2:
        deep_m = ImageChops.multiply(m, ImageChops.invert(_shift_mask(m, -1, -1)))
        _mask_color(p, deep_m, deepc)
    if outline:
        p.poly_outline(pts, ink, xf, 1)


def plate_ell(p: Layer, cx, cy, rx, ry, xf, cols, ink=INK, outline=True, hi=1, lo=2, deep=True, n=None):
    plate(p, ell_pts(cx, cy, rx, ry, n), xf, cols, ink, outline, hi, lo, deep)


def rivet(p: Layer, x, y, xf=ID_XF, kind="brass", big=False):
    if kind == "brass":
        a, b, c = BRASS_HI, BRASS, BRASS_D
    else:
        a, b, c = STEEL_L, STEEL_D, STEEL_DD
    if big:
        p.rect(x, y, x + 2, y + 2, b, xf)
        p.dot(x, y, a, xf)
        p.dot(x + 1, y + 1, c, xf)
        p.dot(x + 1, y, a, xf)
        p.dot(x, y + 1, c, xf)
        p.dot(x + 2, y, b, xf)
    else:
        p.dot(x, y, a, xf)
        p.dot(x + 1, y, b, xf)
        p.dot(x, y + 1, b, xf)
        p.dot(x + 1, y + 1, c, xf)


def rivets(p: Layer, pts, xf=ID_XF, kind="brass", big=False):
    for x, y in pts:
        rivet(p, x, y, xf, kind, big)


def scratch(p: Layer, pts, xf=ID_XF, col=IVORY_HI):
    p.line(pts, col, 1, xf)


def chip(p: Layer, pts, xf=ID_XF, under=STEEL_D, rim=BRASS_D):
    """掉漆/缺口：露出下方暗钢或铜底。"""
    p.poly(pts, under, xf)
    p.poly_outline(pts, INK_SOFT, xf, 1)
    # 1px 磨损边
    (x, y), _ = pts[0], pts[1]
    p.dot(x, y, rim, xf)


def glow_orb(p: Layer, cx, cy, rx, ry=None, level=1.0, xf=ID_XF, glow=None,
             housing=P_STEEL_D, rays=0, socket=True, housing_ink=True):
    """发光能量核心：暗色座圈 + 多层发光 + 高光 + 可选能量射线。"""
    if ry is None:
        ry = rx
    if glow is None:
        glow = KINDS["robot_shield"]["glow"]
    outer, mid, bright, core = glow_palette(glow, level)
    r_out = max(rx, ry)
    if socket:
        ringw = max(2.0, r_out * 0.34)
        plate_ell(p, cx, cy, rx + ringw + 1.0, ry + ringw + 1.0, xf, housing, ink=INK, outline=housing_ink)
        # 座圈铜钉
        for ang in (35, 145, 215, 325):
            a = math.radians(ang)
            px = cx + (rx + ringw) * math.cos(a)
            py = cy + (ry + ringw) * math.sin(a)
            rivet(p, round(px), round(py), xf, "brass")
    # 发光外圈（偏暗，形成层次）
    p.ell(cx, cy, rx, ry, outer, xf)
    p.ell(cx, cy, rx * 0.86, ry * 0.86, mid, xf)
    # 内部亮环
    p.ell(cx - rx * 0.05, cy - ry * 0.05, rx * 0.58, ry * 0.58, bright, xf)
    p.ell(cx - rx * 0.08, cy - ry * 0.08, rx * 0.30, ry * 0.30, core, xf)
    # 高光点
    p.dot(cx - rx * 0.42, cy - ry * 0.46, WHITE_HOT, xf)
    p.dot(cx - rx * 0.42 + 1, cy - ry * 0.46, WHITE_HOT, xf)
    p.dot(cx - rx * 0.30, cy - ry * 0.58, WHITE_HOT, xf)
    if level >= 1.35:
        p.dot(cx + rx * 0.30, cy + ry * 0.34, bright, xf)
        p.dot(cx - rx * 0.55, cy + ry * 0.16, mid, xf)
    # 能量射线（只在高能时出现，仍嵌在壳体内）
    if rays > 0:
        for i in range(8):
            a = math.radians(i * 45 + 22.5)
            r0 = rx * 0.66
            r1 = rx * (0.82 + 0.06 * rays)
            p.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a)),
                    (cx + r1 * math.cos(a), cy + r1 * math.sin(a))], bright, 1, xf)
    return outer, mid, bright, core


def slit_eye(p: Layer, pts, glow, level=1.0, xf=ID_XF):
    """面罩内的发光眼：暗槽 + 亮边 + 白芯。"""
    outer, mid, bright, core = glow_palette(glow, level)
    p.poly(pts, INK, xf)
    cx = sum(x for x, _ in pts) / len(pts)
    cy = sum(y for _, y in pts) / len(pts)
    inner = [(cx + (x - cx) * 0.76, cy + (y - cy) * 0.72) for x, y in pts]
    p.poly(inner, outer, xf)
    inner2 = [(cx + (x - cx) * 0.52, cy + (y - cy) * 0.42) for x, y in pts]
    p.poly(inner2, bright, xf)
    w = max(1, int((max(x for x, _ in pts) - min(x for x, _ in pts)) * 0.2))
    p.ell(cx - w * 0.3, cy - 0.2, max(1.0, w * 0.7), max(0.8, w * 0.35), core, xf)


def cloth(p: Layer, pts, xf, cols=P_RED, folds=(), ink=True):
    plate(p, pts, xf, cols, ink=INK if ink else INK_SOFT, outline=ink)
    for f in folds:
        p.line(f, cols[3], 1, xf)
    # 红色亮边顺着上缘
    if len(pts) >= 2:
        p.line([pts[0], pts[1]], cols[1], 1, xf)


def piston(p: Layer, a, b, width, xf=ID_XF, cols=P_STEEL_D, collar=True):
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    L = math.hypot(dx, dy)
    if L < 0.01:
        return
    nx, ny = -dy / L * width / 2, dx / L * width / 2
    quad = [(ax + nx, ay + ny), (bx + nx, by + ny),
            (bx - nx, by - ny), (ax - nx, ay - ny)]
    plate(p, quad, xf, cols, ink=INK, outline=True, hi=1, lo=1, deep=False)
    # 杆芯高光
    p.line([(ax + nx * 0.35, ay + ny * 0.35), (bx + nx * 0.35, by + ny * 0.35)],
           cols[1], 1, xf)
    if collar:
        ux, uy = dx / L, dy / L
        for t in (0.18, 0.82):
            cx, cy = ax + dx * t, ay + dy * t
            px, py = -uy * (width * 0.65), ux * (width * 0.65)
            p.line([(cx + px, cy + py), (cx - px, cy - py)], BRASS_D, 2, xf)
            p.line([(cx + px, cy + py - 0.5), (cx - px, cy - py - 0.5)], BRASS_L, 1, xf)


def draw_heavy_leg(p: Layer, hip_x, hip_y, thigh, shin, foot, lift=0.0,
                   body_xf=ID_XF, front=True, style="shield", glow=None, level=1.0):
    """重装机械腿：大腿甲、膝节、小腿护甲、前伸铁靴。"""
    hx, hy = xf_pt(body_xf, hip_x, hip_y)
    hy -= lift
    xf1 = limb_xf(hx, hy, thigh)
    # 大腿（局部 y=0..16）
    # 暗钢内骨架
    p.rect(-4, 0, 4, 16, STEEL_DD, xf1)
    p.rect(-4, 0, -1, 16, STEEL_D, xf1)
    if front:
        cols = P_IVORY
        trim = P_BRASS
    else:
        cols = P_STEEL_D
        trim = P_BRASS
    # 大腿正面象牙甲
    if style in ("shield", "cannon"):
        plate(p, [(-6, 1), (4, 0), (6, 5), (5, 13), (2, 16), (-3, 15), (-6, 10)], xf1, cols)
        plate(p, [(-6, 8), (5, 7), (5, 10), (-6, 11)], xf1, trim, outline=False, hi=1, lo=1, deep=False)
        chip(p, [(-1, 4), (2, 3), (3, 6), (0, 7)], xf1, under=STEEL_D)
        rivet(p, -3, 3, xf1)
        rivet(p, 2, 11, xf1)
    else:
        plate(p, [(-5, 1), (4, 0), (5, 11), (2, 15), (-4, 13)], xf1, cols)
        plate(p, [(-5, 9), (4, 8), (4, 11), (-5, 12)], xf1, trim, outline=False, hi=1, lo=1, deep=False)
    # 膝关节
    kx, ky = xf_pt(xf1, 0, 16)
    xf2 = limb_xf(kx, ky, shin)
    plate_ell(p, 0, 0, 5.5, 5.5, xf2, P_STEEL_D)
    plate_ell(p, -1, -1, 2.6, 2.6, xf2, trim, outline=False, hi=1, lo=1, deep=False)
    rivet(p, 0, 0, xf2, "brass", big=True)
    # 小腿（y=0..16）
    p.rect(-3.5, 0, 3.5, 16, STEEL_DD, xf2)
    p.rect(-3.5, 0, -1.5, 16, STEEL_D, xf2)
    if style in ("shield", "cannon"):
        plate(p, [(-5, 2), (4, 1), (5, 7), (3, 14), (0, 16), (-4, 14), (-6, 8)], xf2, cols)
        plate(p, [(-5, 5), (4, 4), (4, 7), (-5, 8)], xf2, trim, outline=False, hi=1, lo=1, deep=False)
        chip(p, [(-2, 10), (1, 9), (2, 13), (-1, 14)], xf2, under=STEEL_DD)
        # 活塞细杆
        p.line([(3, 2), (4, 12)], STEEL_L, 1, xf2)
        rivet(p, -3, 12, xf2)
    # 脚踝与铁靴（局部 +x 朝前）
    ax, ay = xf_pt(xf2, 0, 16)
    xf3 = limb_xf(ax, ay, foot)
    plate_ell(p, 0, 1, 4.4, 4.0, xf3, P_STEEL_D)
    if front:
        plate(p, [(-5, 2), (4, 1), (12, 4), (15, 7), (14, 9), (-4, 9), (-7, 6)], xf3, P_IVORY)
        plate(p, [(-6, 7), (14, 6), (14, 9), (-4, 9), (-7, 8)], xf3, P_STEEL_D, outline=False, hi=1, lo=1, deep=False)
        plate(p, [(7, 3), (14, 5), (14, 7), (8, 6)], xf3, P_BRASS, outline=True, hi=1, lo=1, deep=False)
        rivet(p, -2, 4, xf3)
        rivet(p, 4, 4, xf3)
    else:
        plate(p, [(-4, 2), (4, 1), (11, 4), (13, 7), (12, 9), (-4, 9), (-6, 6)], xf3, P_STEEL_D)
        plate(p, [(-5, 7), (12, 6), (12, 9), (-4, 9), (-6, 8)], xf3, P_STEEL_DD, outline=False, hi=1, lo=1, deep=False)
        plate(p, [(6, 3), (12, 5), (12, 7), (7, 6)], xf3, P_STEEL, outline=True, hi=1, lo=1, deep=False)
    # 脚尖铜包边
    p.line([(10, 8), (14, 8)], BRASS_D, 1, xf3)


# ── 盾卫「铁壁」 ────────────────────────────────────────────────────────
GLOW_SHIELD = KINDS["robot_shield"]["glow"]


def _shield_parts(pose):
    w, h = 112, 112
    g = GLOW_SHIELD
    lv = pose.get("glow", 1.0)
    eye_lv = pose.get("eye", lv)
    bob = pose.get("bob", 0)
    lean = pose.get("lean", 0)
    damage = pose.get("damage", 0)
    body_xf = xf_mul(xf_rot(lean, 52, 84), xf_trans(0, bob))
    parts = []

    # 1) 后手战锤臂（在躯干后面）
    arm = Layer(w, h)
    sh_pose = pose.get("arm", (0.0, 0.0, -20.0))  # 上臂, 前臂, 锤绝对角
    a1, a2, hang = sh_pose
    sx, sy = xf_pt(body_xf, 36, 54)
    xf_ua = limb_xf(sx, sy, a1)
    # 肩甲下的上臂
    p_l = arm
    plate(p_l, [(-6, 1), (4, 0), (5, 8), (3, 12), (-4, 12), (-7, 7)], xf_ua, P_STEEL_D)
    # 肘
    ex, ey = xf_pt(xf_ua, 0, 12)
    xf_fa = limb_xf(ex, ey, a2)
    plate_ell(p_l, 0, 0, 4.6, 4.6, xf_fa, P_STEEL_D)
    plate_ell(p_l, -1, -1, 2.2, 2.2, xf_fa, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    # 前臂护甲
    piston(p_l, (0, 0), (0, 12), 7, xf_fa, P_STEEL_D, collar=False)
    plate(p_l, [(-5, 2), (4, 1), (5, 7), (3, 13), (-3, 13), (-6, 7)], xf_fa, P_IVORY)
    plate(p_l, [(-5, 7), (4, 6), (4, 9), (-5, 10)], xf_fa, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    chip(p_l, [(-2, 3), (1, 2), (2, 5), (-1, 6)], xf_fa, under=STEEL_D)
    rivet(p_l, 2, 3, xf_fa)
    # 手甲
    hx, hy = xf_pt(xf_fa, 0, 12)
    xf_hand = limb_xf(hx, hy, hang)
    plate_ell(p_l, 0, 1, 4.2, 4.0, xf_hand, P_STEEL_D)
    rivet(p_l, 0, 1, xf_hand, "steel")
    # 锤柄（沿局部 +y 延伸，头在 y=14..25）
    plate(p_l, [(-2.2, -4), (2.2, -4), (2.2, 17), (-2.2, 17)], xf_hand, P_STEEL_D,
          outline=True, hi=1, lo=1, deep=False)
    p_l.line([(-1, -3), (-1, 15)], STEEL_L, 1, xf_hand)
    for wy in (0, 5, 10):
        plate(p_l, [(-2.8, wy), (2.8, wy), (2.8, wy + 2.4), (-2.8, wy + 2.4)], xf_hand,
              P_BRASS, outline=True, hi=1, lo=1, deep=False)
    # 锤头：大块古战锤（暗钢中脊 + 象牙/铜包角 + 青色符文）
    plate(p_l, [(-12, 15), (9, 14), (12, 17), (12, 22), (9, 25), (-11, 25), (-13, 22)], xf_hand, P_STEEL_D)
    plate(p_l, [(-10, 17), (7, 16), (9, 18), (9, 21), (7, 23), (-9, 23), (-10, 21)], xf_hand, P_IVORY)
    plate(p_l, [(-12, 15), (-8, 14), (-8, 24), (-12, 23)], xf_hand, P_BRASS)
    plate(p_l, [(7, 15), (11, 16), (11, 22), (7, 23)], xf_hand, P_BRASS)
    plate(p_l, [(-12, 18), (-8, 18), (-8, 20), (-12, 20)], xf_hand, P_BRASS, outline=False, hi=0, lo=1, deep=False)
    plate(p_l, [(7, 18), (11, 18), (11, 20), (7, 20)], xf_hand, P_BRASS, outline=False, hi=0, lo=1, deep=False)
    # 锤面符文与能量槽
    p_l.line([(-5, 18), (4, 17)], glow_palette(g, lv * 0.9)[1], 1, xf_hand)
    p_l.dot(-1, 20, glow_palette(g, lv)[2], xf_hand)
    p_l.dot(0, 20, glow_palette(g, lv)[2], xf_hand)
    rivet(p_l, -6, 17, xf_hand)
    rivet(p_l, 5, 20, xf_hand)
    chip(p_l, [(-4, 21), (0, 20), (1, 23), (-3, 24)], xf_hand, under=STEEL_D)
    # 锤柄上的红布缠带
    plate(p_l, [(1, 3), (4, 3), (4, 7), (1, 7)], xf_hand, P_RED,
          outline=True, hi=1, lo=1, deep=False)
    parts.append(("hammer", arm))

    # 2) 后腿 & 前腿
    for name, hip_x, lp, front in (
            ("leg_back", 42, pose.get("leg_back", (-10, -4, 0, 0)), False),
            ("leg_front", 58, pose.get("leg_front", (12, 5, 0, 0)), True)):
        lay = Layer(w, h)
        thigh, shin, foot, lift = lp
        draw_heavy_leg(lay, hip_x, 66, thigh, shin, foot, lift, body_xf, front, "shield", g, lv)
        # 腿甲额外铆钉与沙尘
        parts.append((name, lay))

    # 3) 躯干
    torso = Layer(w, h)
    # 背后暗钢底体
    plate(torso, [(29, 50), (44, 46), (66, 47), (74, 55), (74, 82), (66, 89), (37, 88), (28, 80)],
          body_xf, P_STEEL_D)
    # 腹部层叠甲片（暗钢 + 铜铆）
    for i, yy in enumerate((76, 80, 84)):
        plate(torso, [(36 + i, yy), (64, yy - 1), (66, yy + 3), (38 + i, yy + 4)], body_xf, P_STEEL_D,
              hi=1, lo=1, deep=False)
        rivet(torso, 42 + i * 4, yy + 1, body_xf)
    # 主胸甲（象牙大板）
    plate(torso, [(32, 54), (40, 49), (58, 48), (68, 54), (69, 72), (64, 79), (40, 80), (31, 73)],
          body_xf, P_IVORY_HI)
    # 胸甲中脊与分层
    plate(torso, [(34, 56), (44, 51), (59, 51), (66, 56), (67, 68), (62, 74), (43, 75), (34, 69)],
          body_xf, P_IVORY)
    p_seam = [(44, 52), (44, 74)]
    torso.line(p_seam, IVORY_D, 1, body_xf)
    torso.line([(45, 53), (45, 73)], IVORY_HI, 1, body_xf)
    # 铜边领甲/胸缘
    plate(torso, [(35, 52), (42, 48), (59, 47), (66, 51), (67, 56), (58, 53), (41, 54), (34, 57)],
          body_xf, P_BRASS, outline=True, hi=1, lo=1, deep=False)
    # 胸口青核（盾牌左缘露出的主要弱点）
    core_xf = xf_mul(body_xf, xf_rot(0, 51, 64))
    glow_orb(torso, 51, 64, 5.4, 5.4, lv, core_xf, g, housing=P_STEEL_D, rays=1 if lv > 1.5 else 0)
    # 核心上方能量导管
    torso.line([(49, 57), (48, 54), (55, 55)], glow_palette(g, lv)[0], 1, body_xf)
    torso.line([(50, 56), (49, 55)], glow_palette(g, lv)[1], 1, body_xf)
    # 胸甲剥漆与铜补丁
    chip(torso, [(35, 61), (39, 59), (40, 63), (36, 66)], body_xf, under=STEEL_D)
    chip(torso, [(58, 69), (63, 68), (62, 73), (58, 74)], body_xf, under=BRASS_D)
    chip(torso, [(42, 76), (47, 75), (48, 78), (44, 79)], body_xf, under=STEEL_D)
    scratch(torso, [(37, 56), (40, 55)], body_xf, IVORY_HI)
    scratch(torso, [(47, 64), (52, 62)], body_xf, IVORY_HI)
    scratch(torso, [(56, 59), (60, 61)], body_xf, IVORY_D)
    rivets(torso, [(36, 68), (38, 71), (57, 55), (61, 57), (33, 64)], body_xf)
    # 左肩甲（画面左，层叠象牙 + 铜缘 + 尖脊）
    plate(torso, [(20, 52), (27, 45), (39, 43), (45, 49), (42, 56), (35, 62), (25, 62), (19, 58)],
          body_xf, P_STEEL_D)
    plate(torso, [(21, 53), (28, 47), (38, 45), (42, 50), (39, 56), (33, 60), (26, 60), (21, 57)],
          body_xf, P_IVORY_HI)
    plate(torso, [(21, 53), (28, 47), (38, 45), (40, 48), (31, 50), (23, 55)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    plate(torso, [(27, 52), (36, 49), (39, 53), (34, 56), (27, 56)], body_xf, P_IVORY,
          outline=False, hi=1, lo=1, deep=False)
    plate(torso, [(20, 53), (23, 46), (27, 45), (24, 52), (23, 58), (19, 57)], body_xf, P_BRASS,
          outline=True, hi=1, lo=1, deep=False)
    chip(torso, [(31, 56), (35, 55), (36, 58), (33, 60)], body_xf, under=STEEL_D)
    rivets(torso, [(25, 51), (35, 49), (24, 56)], body_xf)
    # 沙尘磨损
    for x, y in ((27, 59), (30, 60), (40, 78), (37, 84), (61, 82)):
        torso.dot(x, y, SAND, body_xf)
    # 腰带铜扣 + 红布腰垂
    plate(torso, [(37, 82), (64, 81), (65, 86), (38, 87)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    plate(torso, [(47, 83), (54, 83), (54, 88), (47, 88)], body_xf, P_STEEL_D, hi=1, lo=1, deep=False)
    rivet(torso, 50, 84, body_xf, "brass", big=True)
    cloth(torso, [(33, 86), (41, 86), (40, 93), (37, 100), (34, 96), (31, 100), (30, 92)],
          body_xf, P_RED, folds=[[(36, 88), (35, 96)], [(39, 89), (38, 94)]])
    # 背后破布披风（左侧露出）
    cloth(torso, [(26, 57), (31, 60), (27, 72), (22, 82), (20, 76), (18, 84), (15, 76), (17, 66)],
          body_xf, (RED_D, RED, RED_DD, (44, 17, 30, 255)),
          folds=[[(25, 61), (21, 76)], [(27, 68), (24, 79)]])
    parts.append(("torso", torso))

    # 4) 头盔 + 红缨
    head = Layer(w, h)
    hd_lean = pose.get("head", 0.0)
    head_xf = xf_chain(body_xf, xf_rot(hd_lean, 52, 44))
    # 颈圈
    plate(head, [(45, 43), (59, 42), (61, 49), (43, 49)], head_xf, P_STEEL_D, hi=1, lo=1, deep=False)
    # 红缨（在头盔后面）
    plume_sway = pose.get("plume", 0.0)
    plume_xf = xf_mul(head_xf, xf_trans(plume_sway, 0))
    cloth(head, [(44, 21), (38, 16), (31, 14 + plume_sway), (25, 17 + plume_sway),
                 (29, 20 + plume_sway), (23, 24 + plume_sway), (31, 24), (36, 28), (41, 30)],
          plume_xf, P_RED, folds=[[(39, 19), (29, 17 + plume_sway)], [(37, 24), (29, 22 + plume_sway)]])
    # 铜制冠脊
    plate(head, [(38, 25), (41, 20), (46, 18), (48, 22), (43, 25)], head_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    # 头盔主体
    plate(head, [(39, 28), (43, 22), (51, 19), (60, 21), (66, 27), (67, 35), (63, 42),
                 (55, 46), (45, 45), (40, 39)], head_xf, P_IVORY_HI)
    # 头盔后侧暗面
    plate(head, [(39, 28), (43, 22), (46, 23), (42, 30), (42, 38), (47, 43), (44, 44), (40, 39)],
          head_xf, P_IVORY, outline=False, hi=1, lo=1, deep=False)
    # 额甲铜箍
    plate(head, [(40, 27), (50, 22), (61, 23), (66, 27), (66, 31), (60, 27), (50, 26), (42, 31)],
          head_xf, P_BRASS, hi=1, lo=1, deep=False)
    # 面罩暗槽（朝右 3/4）
    plate(head, [(49, 31), (62, 29), (67, 32), (67, 39), (62, 43), (51, 41), (47, 36)], head_xf,
          P_STEEL_DDD, hi=1, lo=1, deep=False)
    # 发光单眼
    slit_eye(head, [(55, 33), (64, 32), (64, 38), (57, 39), (54, 36)], g, eye_lv, head_xf)
    # 眼上方铜眉檐
    plate(head, [(52, 29), (66, 28), (66, 32), (53, 32)], head_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    # 下颚/颊甲
    plate(head, [(44, 38), (51, 41), (57, 44), (55, 47), (46, 46)], head_xf, P_IVORY)
    plate(head, [(56, 40), (64, 41), (63, 45), (57, 45)], head_xf, P_STEEL)
    plate(head, [(47, 44), (57, 45), (56, 48), (48, 47)], head_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    # 头盔铆钉 / 划痕 / 掉漆
    rivets(head, [(43, 26), (45, 33), (43, 40), (50, 24), (59, 25)], head_xf)
    chip(head, [(58, 22), (62, 24), (61, 27), (58, 25)], head_xf, under=STEEL_D)
    chip(head, [(41, 35), (44, 36), (43, 40), (40, 38)], head_xf, under=BRASS_D)
    scratch(head, [(47, 26), (51, 25)], head_xf, IVORY_HI)
    scratch(head, [(46, 35), (49, 34)], head_xf, IVORY_D)
    if damage >= 1:
        head.line([(46, 23), (50, 28), (47, 32), (51, 37)], INK_SOFT, 1, head_xf)
    parts.append(("head", head))

    # 5) 持盾臂（在盾后，露出一截护甲）
    sarm = Layer(w, h)
    sdx = pose.get("shield_dx", 0)
    sdy = pose.get("shield_dy", 0) + bob * 0.5
    stilt = pose.get("shield_tilt", 0.0)
    # 塔盾设计稿压缩到 112 画布内：约 31×59px，给盾顶 12px 留出空间
    shield_xf = xf_chain(xf_trans(sdx, sdy), xf_rot(stilt, 76, 100),
                         xf_scale(0.84, 0.93, 60, 40))
    asx, asy = xf_pt(body_xf, 60, 58)
    arm_xf = limb_xf(asx, asy, 35)
    piston(sarm, (0, 0), (15, 0), 7, arm_xf, P_STEEL_D, collar=True)
    plate(sarm, [(2, -4), (13, -4), (15, 0), (13, 4), (2, 4)], arm_xf, P_IVORY, hi=1, lo=1, deep=False)
    rivet(sarm, 9, -1, arm_xf)
    parts.append(("shield_arm", sarm))

    # 6) 塔盾（正面主体）
    shield = Layer(w, h)
    sx = shield_xf
    # 外轮廓：塔盾（上宽拱顶、下收尖）
    outer_shape = [(61, 45), (67, 40), (78, 38), (90, 40), (96, 45), (97, 76),
                   (94, 88), (88, 97), (79, 103), (68, 98), (61, 92), (60, 74)]
    plate(shield, outer_shape, sx, P_STEEL_D, hi=1, lo=2)
    # 金铜外框
    frame_shape = [(63, 46), (68, 42), (78, 40), (89, 42), (94, 46), (95, 75),
                   (92, 87), (86, 95), (79, 100), (69, 96), (63, 90), (62, 74)]
    plate(shield, frame_shape, sx, P_BRASS, hi=1, lo=2)
    # 象牙盾面
    face_shape = [(66, 48), (70, 45), (78, 43), (87, 45), (91, 48), (92, 74),
                  (89, 85), (84, 92), (79, 96), (70, 93), (66, 88), (65, 74)]
    plate(shield, face_shape, sx, P_IVORY_HI, hi=2, lo=2)
    # 盾面层次：上半亮象牙、下半暗沙色
    plate(shield, [(68, 50), (71, 47), (78, 45), (86, 47), (89, 50), (89, 61), (68, 62)],
          sx, P_IVORY_L, outline=False, hi=1, lo=1, deep=False)
    # 中央竖向铜脊
    plate(shield, [(76, 47), (81, 47), (81, 94), (78, 96), (76, 93)], sx, P_BRASS,
          hi=1, lo=1, deep=False)
    # 左右装甲接缝/铆钉线
    for yy in range(54, 90, 9):
        shield.line([(67, yy), (74, yy - 1)], IVORY_D, 1, sx)
        shield.line([(83, yy - 1), (90, yy)], IVORY_D, 1, sx)
    # 横束暗钢带
    plate(shield, [(65, 80), (92, 79), (89, 85), (66, 86)], sx, P_STEEL_D,
          outline=True, hi=1, lo=1, deep=False)
    # 四角/边缘铆钉
    rivets(shield, [(68, 47), (89, 47), (68, 90), (87, 91), (64, 77), (93, 75),
                    (71, 44), (86, 44)], sx, "brass", big=False)
    rivets(shield, [(66, 53), (91, 53)], sx, "brass")
    # 铜色上箭头徽（尖头 + 宽肩 + 长柄，作为底徽）
    arrow = [(79, 46), (92, 61), (85, 64), (85, 89), (73, 89), (73, 64), (66, 61)]
    plate(shield, arrow, sx, P_BRASS, ink=INK, hi=1, lo=2)
    # 箭头亮铜脊
    plate(shield, [(77, 50), (83, 50), (87, 58), (81, 57), (81, 87), (77, 87), (77, 57), (71, 58)],
          sx, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    # 箭头根部暗槽
    shield.line([(75, 86), (83, 86)], BRASS_DD, 1, sx)
    shield.line([(74, 65), (84, 65)], BRASS_DD, 1, sx)
    # 盾心青核（醒目）
    glow_orb(shield, 79, 66, 7.0, 7.0, lv, sx, g, housing=P_STEEL_D,
             rays=2 if lv > 1.55 else 0)
    # 核心外圈青蓝能量线顺盾脊延伸
    oc, mc, bc, cc = glow_palette(g, lv)
    shield.line([(79, 57), (79, 53)], mc, 1, sx)
    shield.line([(79, 75), (79, 81), (75, 84)], oc, 1, sx)
    shield.dot(79, 80, mc, sx)
    # 盾面剥落与战损
    chip(shield, [(86, 53), (90, 54), (91, 59), (88, 60), (86, 57)], sx, under=STEEL_D)
    chip(shield, [(67, 68), (70, 66), (71, 71), (68, 73)], sx, under=BRASS_D)
    chip(shield, [(83, 74), (87, 73), (88, 78), (84, 79)], sx, under=STEEL_D)
    chip(shield, [(69, 86), (74, 85), (73, 89), (70, 90)], sx, under=STEEL_D)
    chip(shield, [(85, 85), (89, 84), (88, 88), (85, 89)], sx, under=BRASS_D)
    scratch(shield, [(69, 56), (73, 54)], sx, IVORY_HI)
    scratch(shield, [(84, 49), (88, 50)], sx, IVORY_HI)
    scratch(shield, [(67, 78), (71, 77)], sx, IVORY_D)
    scratch(shield, [(84, 68), (88, 69)], sx, IVORY_D)
    if damage >= 1:
        shield.line([(83, 48), (86, 55), (83, 60), (86, 66)], INK_SOFT, 1, sx)
        shield.line([(69, 74), (73, 78), (70, 82)], INK_SOFT, 1, sx)
    if damage >= 2:
        plate(shield, [(84, 58), (91, 56), (92, 66), (87, 68), (83, 64)], sx, P_STEEL_DD,
              outline=True, hi=1, lo=1, deep=False)
        # 内部铜线/能量残留
        shield.line([(86, 60), (89, 62), (86, 65)], glow_palette(g, 0.45)[0], 1, sx)
    # 盾底红布拖尾
    cloth(shield, [(63, 91), (69, 96), (66, 102), (62, 100), (58, 104), (58, 96), (60, 92)],
          sx, P_RED, folds=[[(63, 95), (60, 101)]])
    # 沙尘/高光
    for x, y in ((75, 95), (72, 92), (81, 94), (67, 88)):
        shield.dot(x, y, SAND, sx)
    shield.dot(66, 48, WHITE_HOT, sx)
    parts.append(("shield", shield))
    return parts


def pose_shield(**kw):
    d = {
        "bob": 0, "lean": 1.0, "head": 0.0, "plume": 0,
        "glow": 1.0, "eye": 1.0,
        "leg_back": (-10, -4, 0, 0), "leg_front": (12, 5, 0, 0),
        "arm": (10.0, 4.0, -18.0),
        "shield_dx": 0, "shield_dy": 0, "shield_tilt": 0.0,
        "damage": 0,
    }
    d.update(kw)
    return d


def _shield_frames():
    g = GLOW_SHIELD
    out = {}
    # idle：呼吸 + 核心起伏，4 帧各不相同
    idle_specs = [
        (0, 0.0, 0.0, 0, 0, (-15, -5, -28), 0.88, 0.9, -1),
        (-1, 1.0, 0.0, 0, -1, (-12, -3, -22), 1.04, 1.02, 0),
        (-2, 2.0, 0.0, 1, -2, (-10, -2, -18), 1.24, 1.18, 1),
        (0, 0.8, -1.0, 0, -1, (-14, -4, -26), 0.98, 0.94, 0),
    ]
    for i, (bob, lean, hd, sdx, sdy, arm, lv, eye, pl) in enumerate(idle_specs):
        out[("idle", i)] = _shield_parts(pose_shield(
            bob=bob, lean=lean, head=hd, shield_dx=sdx, shield_dy=sdy, arm=arm,
            glow=lv, eye=eye, plume=pl,
            leg_back=(-10, -4, 0, 0), leg_front=(12, 5, 0, 0)))

    # move：重甲迈步，盾牌随重心轻晃
    move_specs = [
        # back(thigh, shin, foot, lift), front, bob, lean, shield_dx, shield_dy, tilt, arm
        ((-26, -16, -4, 0), (24, 10, 2, 0), 0, 2.0, 0, 0, 1.0, (-18, -6, -24)),
        ((-17, -9, 3, 0), (17, 5, 0, 0), 2, 3.0, 1, 1, 2.0, (-25, -12, -38)),
        ((-2, -30, 8, 5), (4, 0, 0, 0), -1, 1.5, 0, -1, 0.5, (-10, -2, -32)),
        ((24, 10, 2, 0), (-24, -15, -4, 0), 0, 2.0, 0, 0, -1.0, (-4, 2, -18)),
        ((17, 5, 0, 0), (-17, -9, 3, 0), 2, 3.0, 1, 1, -2.0, (-10, -2, -25)),
        ((4, 0, 0, 0), (-2, -30, 8, 5), -1, 1.5, 0, -1, -0.5, (-20, -8, -36)),
    ]
    for i, (lb, lf, bob, lean, sdx, sdy, tilt, arm) in enumerate(move_specs):
        out[("move", i)] = _shield_parts(pose_shield(
            leg_back=lb, leg_front=lf, bob=bob, lean=lean,
            shield_dx=sdx, shield_dy=sdy, shield_tilt=tilt, arm=arm,
            plume=(-1, 1, -1, 1, 0, 0)[i], glow=1.0, eye=1.0,
            head=(1, -1, 0, 1, -1, 0)[i]))

    # attack：蓄力后盾顶 12px + 后手战锤高举
    attack_specs = [
        # bob, lean, shield_dx, tilt, arm(a1,a2,hammer), glow, eye, plume, leg_back, leg_front, head
        (1, -2.0, 0, -1.0, (-20, -5, -32), 1.08, 1.05, -1, (-12, -4, -2, 0), (10, 4, 0, 0), 2),
        (1, -4.0, -2, -3.0, (-70, 40, -95), 1.25, 1.18, -2, (-14, -6, -3, 0), (8, 3, 0, 0), 3),
        (0, -5.0, -3, -4.0, (-95, 130, -140), 1.5, 1.35, -2, (-16, -8, -4, 0), (5, 2, 0, 0), 4),
        (0, 5.0, 12, 3.0, (-85, 120, -110), 1.38, 1.25, 2, (-8, -8, 2, 0), (22, 12, 4, 0), 4),
        (1, 3.0, 9, 1.5, (-65, 70, -80), 1.2, 1.12, 1, (-10, -8, 1, 0), (18, 8, 2, 0), 2),
        (0, 1.0, 4, 0.0, (-35, 5, -45), 1.05, 1.02, 0, (-10, -4, 0, 0), (14, 6, 0, 0), 1),
    ]
    for i, (bob, lean, sdx, tilt, arm, lv, eye, pl, lb, lf, hd) in enumerate(attack_specs):
        out[("attack", i)] = _shield_parts(pose_shield(
            bob=bob, lean=lean, shield_dx=sdx, shield_tilt=tilt, arm=arm,
            glow=lv, eye=eye, plume=pl, leg_back=lb, leg_front=lf, head=hd))

    # hurt：后仰白闪
    for i, (flash, lean, hd, sdx, tilt) in enumerate(((0.62, -6.0, -6.0, -2, -4.0), (0.26, -3.0, -3.0, -1, -2.0))):
        parts = _shield_parts(pose_shield(
            bob=1, lean=lean, head=hd, shield_dx=sdx, shield_tilt=tilt,
            arm=(-18, -8, -32), glow=0.86, eye=0.72, plume=-2,
            leg_back=(-14, -6, -2, 0), leg_front=(10, 4, 0, 0)))
        img = _compose(parts, w=112, h=112)
        _flash(img, flash)
        out[("hurt", i)] = img

    # death：失衡 -> 跪倒 -> 盾/锤脱手 -> 瓦解成残骸，末帧淡出
    out.update(_shield_death())

    # spawn：从地底升起 + 白闪
    for i, (s, flash, bob, lv) in enumerate(((0.38, 0.62, 2, 1.5), (0.64, 0.45, 1, 1.4),
                                            (0.86, 0.22, 0, 1.25), (1.0, 0.0, -1, 1.08))):
        parts = _shield_parts(pose_shield(bob=bob, lean=1.0, glow=lv, eye=lv,
                                          arm=(-15, -5, -28), plume=0))
        img = _compose(parts, w=112, h=112)
        img = _scale_at_feet(img, s)
        if flash > 0:
            _flash(img, flash)
        out[("spawn", i)] = img

    # special_slam：战锤高举过头 -> 砸地
    slam_specs = [
        (2, 2.0, (-25, -5, -35), 0, 0.0, 1.1, 0, (-12, -6, 0, 0), (14, 6, 0, 0)),
        (1, -2.0, (-70, 50, -95), -1, -2.0, 1.3, 1, (-14, -8, -2, 0), (12, 5, 0, 0)),
        (0, -4.0, (-95, 130, -140), -2, -4.0, 1.55, 2, (-16, -10, -3, 0), (10, 4, 0, 0)),
        (2, 3.0, (-15, 55, -5), 2, 2.0, 1.4, 2, (-10, -8, 0, 0), (18, 8, 2, 0)),
        (4, 6.0, (5, 25, 30), 4, 5.0, 1.3, 3, (-10, -6, 1, 0), (22, 10, 3, 0)),
        (1, 1.0, (-10, 0, -22), 1, 0.0, 1.05, 0, (-10, -4, 0, 0), (14, 6, 0, 0)),
    ]
    for i, (bob, lean, arm, sdx, tilt, lv, pl, lb, lf) in enumerate(slam_specs):
        out[("special_slam", i)] = _shield_parts(pose_shield(
            bob=bob, lean=lean, arm=arm, shield_dx=sdx, shield_tilt=tilt,
            glow=lv, eye=lv, plume=pl, leg_back=lb, leg_front=lf))

    # special：盾心/胸核蓄力过载
    spec_specs = [
        (1, 1.0, 0, 0, (-15, -5, -28), 1.0, 1.0, 0),
        (0, 1.6, 1, 1, (-22, -10, -38), 1.38, 1.2, -1),
        (-1, 2.0, 2, 2, (-22, -9, -38), 1.78, 1.42, -2),
        (-1, 2.4, 2, 3, (-22, -9, -38), 2.3, 1.65, -2),
        (0, 1.4, 1, 1, (-20, -8, -34), 1.55, 1.22, -1),
        (0, 0.8, 0, 0, (-12, -2, -20), 0.96, 0.95, 0),
    ]
    for i, (bob, lean, sdx, tilt, arm, lv, eye, pl) in enumerate(spec_specs):
        out[("special", i)] = _shield_parts(pose_shield(
            bob=bob, lean=lean, shield_dx=sdx, shield_tilt=tilt, arm=arm,
            glow=lv, eye=eye, plume=pl))
    return out


def _tf_layer(lay, deg=0.0, dx=0.0, dy=0.0, px=0.0, py=0.0):
    """把整层绕 (px,py) 顺时针旋转 deg 度再平移，最近邻保持硬边。"""
    if abs(deg) < 0.01 and dx == 0 and dy == 0:
        return lay
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    ox, oy = px + dx, py + dy
    # 逆映射：out -> in
    a, b = c, s
    d, e = -s, c
    cc = -c * ox - s * oy + px
    ff = s * ox - c * oy + py
    out = Layer(lay.w, lay.h)
    out.im = lay.im.transform((lay.w, lay.h), Image.AFFINE, (a, b, cc, d, e, ff),
                              resample=Image.NEAREST)
    out.d = ImageDraw.Draw(out.im)
    return out


def _parts_dict(parts):
    return {name: lay for name, lay in parts}


def _rot_crop(lay, deg=0.0, sx=1.0, sy=1.0):
    """带留白旋转并裁剪到内容包围盒，用于死亡瓦解后重新摆放零件。"""
    pad = 64
    w, h = lay.w, lay.h
    big = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    big.alpha_composite(lay.im, (pad, pad))
    if abs(deg) > 0.01 or abs(sx - 1.0) > 0.001 or abs(sy - 1.0) > 0.001:
        cx = (w + pad * 2) / 2.0
        cy = (h + pad * 2) / 2.0
        r = math.radians(deg)
        c, s = math.cos(r), math.sin(r)
        a, b = c / sx, s / sx
        d, e = -s / sy, c / sy
        cc = cx - a * cx - b * cy
        ff = cy - d * cx - e * cy
        big = big.transform(big.size, Image.AFFINE, (a, b, cc, d, e, ff),
                            resample=Image.NEAREST)
    bbox = big.getbbox()
    if bbox is None:
        return Layer(1, 1)
    crop = big.crop(bbox)
    out = Layer(crop.width, crop.height)
    out.im = crop
    out.d = ImageDraw.Draw(out.im)
    return out


def _stamp(out: Layer, crop: Layer, x: int, y: int):
    """把裁剪后的零件贴到目标画布 (x,y)。"""
    out.im.alpha_composite(crop.im, (int(x), int(y)))


def _scatter_debris(lay: Layer, seed, count, glow, glow_level=0.25, embers=4,
                    x0=5, x1=None, y0=None, y1=None):
    """死亡残骸的碎片与余烬：固定种子，位置都在画布内。"""
    w, h = lay.w, lay.h
    if x1 is None:
        x1 = w - 7
    if y1 is None:
        y1 = h - 7
    if y0 is None:
        y0 = h - 24
    rnd = random.Random(seed)
    cols = [P_IVORY, P_BRASS, P_STEEL_D, P_RED, P_STEEL_D]
    for i in range(count):
        x = rnd.randint(x0, max(x0, x1 - 4))
        y = rnd.randint(y0, max(y0, y1 - 3))
        ww = rnd.randint(2, 5)
        hh = rnd.randint(1, 4)
        c = cols[rnd.randrange(len(cols))]
        if rnd.random() < 0.5:
            plate(lay, [(x, y), (x + ww, y - 1), (x + ww + 1, y + hh), (x + 1, y + hh + 1)],
                  ID_XF, c, hi=1, lo=1, deep=False)
        else:
            plate(lay, [(x, y), (x + ww, y), (x + ww - 1, y + hh), (x - 1, y + hh - 1)],
                  ID_XF, c, hi=1, lo=1, deep=False)
    oc, mc, bc, cc = glow_palette(glow, glow_level)
    for i in range(embers):
        x = rnd.randint(x0 + 4, max(x0 + 5, x1 - 4))
        y = rnd.randint(max(y0 - 4, 4), y1)
        lay.dot(x, y, mc if i % 2 == 0 else oc)
        if i % 3 == 0:
            lay.dot(x + 1, y, oc)


def _shield_death():
    w, h = 112, 112
    g = GLOW_SHIELD
    out = {}

    def base(pose_upd):
        d = pose_shield(
            bob=0, lean=0.0, head=0.0, plume=0,
            arm=(-18, -5, -28), shield_dx=0, shield_dy=0, shield_tilt=0.0,
            glow=0.16, eye=0.12, damage=2,
            leg_back=(-10, -4, 0, 0), leg_front=(12, 5, 0, 0))
        d.update(pose_upd)
        return _parts_dict(_shield_parts(d))

    # 0：致命一击，后仰失衡，能量骤暗，脚下崩出碎片
    p0 = base({"lean": -6.0, "head": -7.0, "plume": -2, "arm": (-20, -8, -34),
               "shield_dx": -1, "shield_tilt": -5.0, "glow": 0.28, "eye": 0.18,
               "damage": 1, "leg_back": (-16, -6, -2, 0), "leg_front": (10, 4, 0, 0)})
    deb = Layer(w, h)
    _scatter_debris(deb, 1101, 4, g, 0.25, 2, y0=94, y1=103)
    order0 = ["hammer", "leg_back", "leg_front", "torso", "head", "shield_arm", "shield"]
    out[("death", 0)] = [p0[k] for k in order0] + [deb]

    # 1：膝盖弯折，头盔松脱，塔盾倾斜
    p1 = base({"lean": -8.0, "head": 10.0, "plume": -2, "arm": (-18, -5, -30),
               "shield_dx": -1, "shield_dy": 3, "shield_tilt": -10.0,
               "glow": 0.22, "eye": 0.15, "damage": 2,
               "leg_back": (-22, 8, -2, 0), "leg_front": (18, -6, 0, 0)})
    deb = Layer(w, h)
    _scatter_debris(deb, 1102, 5, g, 0.22, 2, y0=94, y1=103)
    order1 = ["hammer", "leg_back", "leg_front", "torso", "head", "shield_arm", "shield"]
    out[("death", 1)] = [p1[k] for k in order1] + [deb]

    # 2：跪倒前倾，头盔/盾牌/战锤开始脱节
    p2 = base({"lean": -4.0, "head": 6.0, "plume": -2, "arm": (-20, -6, -32),
               "shield_dx": 0, "shield_dy": 2, "shield_tilt": -6.0,
               "glow": 0.18, "eye": 0.13, "damage": 2,
               "leg_back": (-26, 16, -2, 0), "leg_front": (22, -10, 0, 0)})
    T2 = {"hammer": (-10, -2, 1, 34, 58), "torso": (-12, -2, 1, 48, 84),
          "head": (-20, -4, 5, 54, 44), "shield_arm": (8, 1, 3, 58, 60),
          "shield": (8, 3, 3, 76, 97)}
    deb = Layer(w, h)
    _scatter_debris(deb, 1103, 7, g, 0.18, 3, y0=92, y1=103)
    order2 = ["hammer", "leg_back", "leg_front", "torso", "head", "shield_arm", "shield"]
    out[("death", 2)] = [_tf_layer(p2[k], *T2[k]) if k in T2 else p2[k] for k in order2] + [deb]

    # 3：躯体砸地，盾面倾倒，头盔滚向左下
    pb = base({"damage": 3, "glow": 0.16, "eye": 0.12, "arm": (-18, -5, -28)})
    lay3 = Layer(w, h)
    for name, deg, x, y in (
            ("hammer", 15, 3, 58), ("leg_back", 35, 32, 64), ("leg_front", -25, 52, 65),
            ("shield_arm", 50, 56, 64), ("shield", 18, 52, 41),
            ("torso", -24, 27, 39), ("head", -35, 8, 64)):
        _stamp(lay3, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay3, 1104, 8, g, 0.16, 3, y0=92, y1=103)
    out[("death", 3)] = lay3

    # 4：残骸定型：躯干侧翻、头滚落、盾斜靠、战锤倒地
    lay4 = Layer(w, h)
    for name, deg, x, y in (
            ("leg_back", 70, 38, 75), ("leg_front", -55, 55, 76),
            ("shield_arm", 35, 63, 70), ("shield", 40, 47, 49),
            ("torso", -76, 28, 40), ("head", -100, 3, 58),
            ("hammer", 100, 14, 69)):
        _stamp(lay4, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay4, 1105, 12, g, 0.16, 4, y0=90, y1=104)
    out[("death", 4)] = lay4

    # 5：余烬将熄，零件再沉降，碎片多落一层（末帧由 frames 统一淡出）
    lay5 = Layer(w, h)
    for name, deg, x, y in (
            ("leg_back", 70, 38, 75), ("leg_front", -55, 56, 77),
            ("shield_arm", 35, 63, 71), ("shield", 40, 47, 50),
            ("torso", -76, 27, 41), ("head", -100, 3, 59),
            ("hammer", 100, 15, 70)):
        _stamp(lay5, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay5, 1106, 15, g, 0.14, 3, y0=92, y1=104)
    out[("death", 5)] = lay5
    return out


# ── 重炮机「重炮」 ──────────────────────────────────────────────────────
GLOW_CANNON = KINDS["robot_cannon"]["glow"]


def lens_eye(p: Layer, cx, cy, r, glow, level, xf=ID_XF, housing=P_BRASS,
             ringw=3.2, pupil=True, glint=3):
    """机械大圆眼：铜圈 + 暗槽 + 发光虹膜 + 深色瞳孔 + 白高光。"""
    outer, mid, bright, core = glow_palette(glow, level)
    plate_ell(p, cx, cy, r + ringw, r + ringw, xf, housing, ink=INK, outline=True, hi=2, lo=2)
    # 座圈铆钉
    rr = r + ringw * 0.55
    for ang in (35, 145, 215, 325):
        a = math.radians(ang)
        rivet(p, round(cx + rr * math.cos(a)), round(cy + rr * math.sin(a)), xf, "brass")
    # 暗色镜筒边
    p.ell(cx, cy, r + 1.1, r + 1.1, INK, xf)
    p.ell(cx, cy, r, r, outer, xf)
    p.ell(cx - 0.2, cy - 0.2, r * 0.86, r * 0.86, mid, xf)
    p.ell(cx - 0.4, cy - 0.4, r * 0.66, r * 0.66, bright, xf)
    if pupil and level < 1.55:
        # 深色竖瞳 + 内圈暗影
        p.ell(cx + 0.8, cy + 0.4, r * 0.34, r * 0.54, INK, xf)
        p.ell(cx + 1.0, cy + 0.4, r * 0.18, r * 0.34, (10, 12, 22, 255), xf)
        p.ell(cx - 0.6, cy + 0.4, r * 0.22, r * 0.42, outer, xf)
        # 白高光：左上两簇
        hx, hy = cx - r * 0.46, cy - r * 0.48
        for i in range(glint):
            p.dot(hx + i, hy, WHITE_HOT, xf)
            p.dot(hx + i, hy + 1, WHITE_HOT, xf)
        p.dot(cx - r * 0.26, cy - r * 0.62, WHITE_HOT, xf)
        p.dot(cx + r * 0.34, cy + r * 0.38, bright, xf)
    else:
        p.ell(cx, cy, r * 0.44, r * 0.44, core, xf)
        p.ell(cx, cy, r * 0.25, r * 0.25, WHITE_HOT, xf)
        hx, hy = cx - r * 0.5, cy - r * 0.5
        for i in range(glint):
            p.dot(hx + i, hy, WHITE_HOT, xf)
            p.dot(hx + i, hy + 1, WHITE_HOT, xf)
        if level >= 1.6:
            for i in range(8):
                a = math.radians(i * 45 + 22.5)
                p.line([(cx + r * 0.66 * math.cos(a), cy + r * 0.66 * math.sin(a)),
                        (cx + r * 0.92 * math.cos(a), cy + r * 0.92 * math.sin(a))], bright, 1, xf)


def pose_cannon(**kw):
    d = {
        "bob": 0, "lean": 1.5, "head_tilt": 0.0, "head_dx": 0, "head_dy": 0,
        "glow": 1.0, "eye": 1.0, "banner": 0,
        "leg_back": (-14, -6, 0, 0), "leg_front": (16, 7, 0, 0),
        "recoil": 0, "cannon_deg": 0.0, "cannon_dy": 0, "flash": 0.0,
        "damage": 0,
    }
    d.update(kw)
    return d


def _cannon_parts(pose):
    w, h = 112, 112
    g = GLOW_CANNON
    lv = pose["glow"]
    eye_lv = pose["eye"]
    bob = pose["bob"]
    lean = pose["lean"]
    damage = pose.get("damage", 0)
    body_xf = xf_mul(xf_rot(lean, 52, 82), xf_trans(0, bob))
    parts = []

    # 1) 背包排气管 + 破红布旗（最后层）
    back = Layer(w, h)
    # 两根高低错落烟囱
    for px, py0, py1, bw in ((17, 45, 68, 8), (26, 37, 63, 7)):
        plate(back, [(px, py0 + 3), (px + 2, py0), (px + bw - 2, py0), (px + bw, py0 + 3),
                     (px + bw, py1), (px, py1)], body_xf, P_STEEL_D, hi=1, lo=2)
        plate(back, [(px - 1, py0), (px + bw + 1, py0), (px + bw + 1, py0 + 4), (px - 1, py0 + 4)],
              body_xf, P_BRASS, hi=1, lo=1, deep=False)
        back.ell(px + bw / 2, py0 + 1, bw * 0.5, 1.7, STEEL_DDD, body_xf)
        back.line([(px + 2, py0 + 6), (px + 2, py1 - 2)], STEEL_L, 1, body_xf)
        plate(back, [(px - 0.5, py0 + 13), (px + bw + 0.5, py0 + 13), (px + bw + 0.5, py0 + 16),
                     (px - 0.5, py0 + 16)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
        for yy in range(py0 + 21, py1 - 3, 7):
            rivet(back, px + bw - 3, yy, body_xf, "steel")
        chip(back, [(px + 1, py0 + 20), (px + 4, py0 + 19), (px + 4, py0 + 23), (px + 1, py0 + 24)],
             body_xf, under=STEEL_DD)
    # 排气口焦黑
    for px, py0, bw in ((17, 45, 8), (26, 37, 7)):
        back.dots([(px + 2, py0 - 2), (px + 3, py0 - 3), (px + 5, py0 - 2)], INK_SOFT, body_xf)
    # 红布旗从左肩后飘出
    sw = pose.get("banner", 0)
    cloth(back, [(22, 50), (16, 53 + sw), (9, 59 + sw), (5, 68 + sw), (9, 66 + sw),
                 (7 - sw, 78 + sw), (13, 73 + sw), (12, 81 + sw), (17, 71 + sw), (22, 64)],
          body_xf, (RED_D, RED_L, RED_DD, (42, 16, 30, 255)),
          folds=[[(20, 54), (10, 64 + sw)], [(19, 60), (13, 73 + sw)]])
    parts.append(("back", back))

    # 2) 肩炮（从背后横到画面右端）
    cannon = Layer(w, h)
    rec = pose["recoil"]
    cxf = xf_mul(body_xf, xf_mul(xf_trans(-rec, pose["cannon_dy"]),
                                 xf_rot(pose["cannon_deg"], 48, 34)))
    # 炮尾机匣
    plate(cannon, [(30, 25), (40, 22), (53, 23), (55, 28), (55, 40), (42, 42), (30, 39)],
          cxf, P_STEEL_D)
    plate(cannon, [(33, 27), (46, 25), (51, 28), (51, 36), (44, 38), (33, 36)], cxf, P_IVORY)
    plate(cannon, [(28, 27), (33, 25), (33, 38), (28, 39)], cxf, P_BRASS, hi=1, lo=1, deep=False)
    chip(cannon, [(37, 29), (41, 28), (42, 32), (38, 33)], cxf, under=STEEL_D)
    rivets(cannon, [(35, 34), (46, 27), (49, 35)], cxf)
    # 炮管暗钢内胆
    plate(cannon, [(50, 25), (86, 24), (88, 27), (88, 35), (84, 38), (50, 38)], cxf, P_STEEL_D,
          hi=1, lo=2)
    # 象牙护木/炮衣
    plate(cannon, [(52, 21), (74, 20), (82, 22), (86, 26), (86, 34), (80, 37), (54, 36), (50, 32)],
          cxf, P_IVORY_HI)
    # 炮衣凹槽与散热缝
    for vx in (58, 64, 70):
        plate(cannon, [(vx, 25), (vx + 3, 25), (vx + 3, 32), (vx, 32)], cxf, P_STEEL_DD,
              outline=True, hi=1, lo=1, deep=False)
    plate(cannon, [(54, 33), (84, 33), (80, 37), (54, 36)], cxf, P_STEEL_D, hi=1, lo=1, deep=False)
    # 铜箍
    for bx0, bx1 in ((53, 57), (73, 78), (82, 86)):
        plate(cannon, [(bx0, 20), (bx1, 20), (bx1, 38), (bx0, 38)], cxf, P_BRASS, hi=1, lo=2)
        rivet(cannon, bx0 + 1, 23, cxf)
        rivet(cannon, bx1 - 2, 33, cxf)
    # 能量导槽（橙色，随充能变亮）
    oc, mc, bc, cc = glow_palette(g, lv)
    cannon.line([(58, 34), (72, 34), (80, 34)], oc, 1, cxf)
    cannon.line([(60, 35), (71, 35)], mc, 1, cxf)
    cannon.dots([(62, 34), (67, 34), (72, 34)], bc, cxf)
    # 剥漆/战损与沙尘
    chip(cannon, [(78, 23), (83, 24), (84, 28), (80, 29)], cxf, under=STEEL_D)
    chip(cannon, [(51, 29), (55, 28), (55, 31), (51, 32)], cxf, under=BRASS_D)
    scratch(cannon, [(59, 22), (64, 22)], cxf, IVORY_HI)
    scratch(cannon, [(66, 30), (72, 29)], cxf, IVORY_D)
    # 炮口：厚重铜/钢炮口箍
    plate(cannon, [(86, 22), (91, 19), (97, 20), (100, 24), (100, 36), (97, 40), (91, 41), (86, 37)],
          cxf, P_STEEL_D)
    plate(cannon, [(90, 21), (97, 22), (99, 25), (99, 35), (97, 38), (90, 39), (87, 36), (87, 24)],
          cxf, P_BRASS, hi=1, lo=2)
    plate(cannon, [(93, 24), (98, 25), (98, 35), (93, 36)], cxf, P_STEEL_DDD, hi=1, lo=1, deep=False)
    # 黑洞膛 + 内壁亮边
    cannon.poly([(96, 26), (99, 27), (99, 33), (96, 34), (94, 30)], INK, cxf)
    cannon.line([(96, 27), (98, 28)], glow_palette(g, lv * 0.75)[0], 1, cxf)
    rivets(cannon, [(91, 23), (91, 36), (95, 21)], cxf)
    # 炮口下方红布缠带
    cloth(cannon, [(54, 36), (60, 35), (63, 39), (61, 45), (58, 43), (56, 48), (53, 42)],
          cxf, P_RED, folds=[[(57, 38), (58, 44)]])
    plate(cannon, [(53, 34), (60, 33), (61, 37), (54, 38)], cxf, P_BRASS, hi=1, lo=1, deep=False)
    # 后坐喷火（攻击帧 03/04）
    fl = pose.get("flash", 0.0)
    if fl > 0:
        fo, fm, fb, fc = glow_palette(g, 1.8 + fl * 0.5)
        L = 6.0 + 4.0 * min(1.2, fl)
        # 外焰
        cannon.poly([(100, 27), (100 + L * 0.45, 22), (100 + L * 0.75, 24),
                     (100 + L * 0.9, 29), (100 + L * 0.68, 31), (100 + L * 0.86, 36),
                     (100 + L * 0.5, 36), (100 + L * 0.42, 40), (100, 33)], fo, cxf)
        # 中焰
        cannon.poly([(100, 29), (100 + L * 0.36, 26), (100 + L * 0.66, 27),
                     (100 + L * 0.82, 30), (100 + L * 0.58, 32), (100 + L * 0.7, 35),
                     (100 + L * 0.34, 34), (100, 32)], fm, cxf)
        cannon.poly([(100, 29.5), (100 + L * 0.3, 28), (100 + L * 0.55, 29.5),
                     (100 + L * 0.35, 31.5), (100, 31.5)], fb, cxf)
        cannon.ell(100 + L * 0.13, 30.5, 1.8, 2.0, fc, cxf)
        cannon.dots([(100 + L * 0.4, 20), (100 + L * 0.62, 19), (100 + L * 0.68, 38)], fm, cxf)
    parts.append(("cannon", cannon))

    # 3) 两条粗腿
    for name, hip_x, lp, front in (("leg_back", 38, pose["leg_back"], False),
                                   ("leg_front", 58, pose["leg_front"], True)):
        lay = Layer(w, h)
        thigh, shin, foot, lift = lp
        draw_heavy_leg(lay, hip_x, 67, thigh, shin, foot, lift, body_xf, front, "cannon", g, lv)
        # 额外沙尘与铜膝钉
        parts.append((name, lay))

    # 4) 矮宽炮击躯干
    torso = Layer(w, h)
    plate(torso, [(23, 55), (35, 51), (68, 51), (80, 56), (81, 79), (73, 90), (33, 90), (22, 80)],
          body_xf, P_STEEL_D)
    # 左肩甲 + 右肩炮座
    plate(torso, [(16, 56), (22, 50), (34, 49), (39, 54), (36, 64), (25, 67), (16, 63)],
          body_xf, P_STEEL_D)
    plate(torso, [(17, 56), (23, 51), (33, 50), (37, 55), (33, 62), (25, 64), (18, 61)],
          body_xf, P_IVORY_HI)
    plate(torso, [(17, 56), (23, 51), (33, 50), (35, 53), (26, 55), (19, 59)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    rivets(torso, [(22, 57), (29, 58), (21, 61)], body_xf)
    chip(torso, [(28, 52), (32, 52), (32, 55), (29, 56)], body_xf, under=STEEL_D)
    # 右肩（被炮和头挡住一部分，露铜甲边）
    plate(torso, [(69, 53), (76, 49), (83, 52), (85, 61), (79, 67), (70, 65), (67, 59)],
          body_xf, P_STEEL_D)
    plate(torso, [(70, 54), (76, 51), (81, 54), (82, 60), (77, 64), (71, 62), (69, 58)],
          body_xf, P_IVORY)
    plate(torso, [(70, 54), (76, 51), (81, 54), (80, 57), (75, 54), (71, 57)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    rivets(torso, [(75, 57), (79, 60)], body_xf)
    # 主胸甲
    plate(torso, [(26, 58), (36, 53), (66, 54), (76, 59), (79, 74), (72, 82), (37, 83), (25, 76)],
          body_xf, P_IVORY_HI)
    plate(torso, [(29, 61), (37, 57), (64, 57), (73, 61), (75, 73), (69, 78), (39, 79), (29, 74)],
          body_xf, P_IVORY, outline=True, hi=1, lo=2)
    # 胸甲铜领与下缘
    plate(torso, [(27, 58), (36, 52), (66, 53), (76, 58), (76, 63), (66, 58), (37, 58), (26, 63)],
          body_xf, P_BRASS, hi=1, lo=1, deep=False)
    plate(torso, [(27, 74), (36, 79), (69, 78), (77, 73), (79, 78), (72, 84), (36, 85), (24, 79)],
          body_xf, P_BRASS, hi=1, lo=1, deep=False)
    # 胸口橙色外露核心
    glow_orb(torso, 55, 71, 6.4, 6.4, lv, body_xf, g, housing=P_STEEL_D,
             rays=2 if lv > 1.5 else 0)
    # 核心两侧能量槽
    oc, mc, bc, cc = glow_palette(g, lv)
    torso.line([(49, 67), (45, 64), (40, 64)], oc, 1, body_xf)
    torso.line([(61, 73), (67, 76), (70, 76)], oc, 1, body_xf)
    torso.dots([(46, 65), (68, 76)], mc, body_xf)
    # 胸甲弹链/铆钉
    for k in range(3):
        bx = 32 + k * 3
        plate(torso, [(bx, 65), (bx + 2, 64), (bx + 2, 71), (bx, 72)], body_xf, P_BRASS,
              outline=True, hi=1, lo=1, deep=False)
        torso.dot(bx, 64, STEEL_HI, body_xf)
    # 剥漆、划痕、沙尘
    chip(torso, [(64, 64), (69, 62), (71, 67), (67, 69)], body_xf, under=STEEL_D)
    chip(torso, [(38, 68), (42, 67), (43, 71), (39, 72)], body_xf, under=BRASS_D)
    chip(torso, [(60, 77), (65, 76), (66, 80), (62, 81)], body_xf, under=STEEL_D)
    chip(torso, [(30, 69), (33, 68), (34, 72), (31, 73)], body_xf, under=STEEL_D)
    scratch(torso, [(41, 60), (46, 59)], body_xf, IVORY_HI)
    scratch(torso, [(51, 76), (57, 77)], body_xf, IVORY_HI)
    scratch(torso, [(70, 66), (73, 68)], body_xf, IVORY_D)
    scratch(torso, [(43, 75), (48, 74)], body_xf, IVORY_D)
    rivets(torso, [(30, 72), (34, 76), (71, 70), (73, 62), (62, 55), (42, 55)], body_xf)
    for x, y in ((28, 77), (31, 81), (40, 81), (64, 81), (70, 80), (75, 77)):
        torso.dot(x, y, SAND, body_xf)
    # 腰部暗钢 + 铜扣 + 红布腰垂
    plate(torso, [(34, 82), (71, 81), (72, 88), (35, 89)], body_xf, P_STEEL_D, hi=1, lo=1, deep=False)
    plate(torso, [(48, 83), (57, 83), (57, 89), (48, 89)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(torso, 52, 85, body_xf, "brass", big=True)
    cloth(torso, [(29, 82), (37, 83), (38, 90), (35, 99), (31, 96), (27, 101), (25, 92), (26, 86)],
          body_xf, P_RED, folds=[[(33, 86), (31, 95)], [(35, 86), (34, 92)]])
    # 胯部侧裙甲
    plate(torso, [(22, 80), (29, 78), (34, 82), (33, 92), (27, 96), (21, 90)], body_xf, P_STEEL_D)
    plate(torso, [(23, 81), (28, 80), (31, 83), (31, 90), (27, 93), (23, 88)], body_xf, P_IVORY)
    rivet(torso, 26, 83, body_xf)
    chip(torso, [(26, 87), (29, 86), (29, 90), (27, 91)], body_xf, under=STEEL_D)
    parts.append(("torso", torso))

    # 5) 独眼圆头
    head = Layer(w, h)
    hxf = xf_chain(body_xf, xf_trans(pose.get("head_dx", 0), pose.get("head_dy", 0)),
                   xf_rot(pose.get("head_tilt", 0.0), 48, 57))
    # 颈部
    plate(head, [(37, 53), (59, 52), (61, 61), (35, 61)], hxf, P_STEEL_D, hi=1, lo=1, deep=False)
    # 头壳底盘
    plate(head, [(31, 44), (33, 35), (40, 28), (50, 25), (60, 27), (66, 34), (68, 44),
                 (65, 52), (58, 58), (45, 59), (35, 55), (31, 49)], hxf, P_STEEL_D)
    # 象牙头盔罩（左上大弧面）
    plate(head, [(32, 43), (34, 35), (40, 29), (50, 26), (60, 28), (65, 34), (67, 42),
                 (64, 51), (58, 56), (56, 49), (57, 41), (53, 34), (44, 32), (38, 37),
                 (35, 46), (37, 52), (33, 49)], hxf, P_IVORY_HI)
    # 铜盔檐/眉甲
    plate(head, [(35, 32), (43, 27), (52, 25), (61, 28), (66, 34), (66, 39), (61, 33),
                 (53, 30), (44, 31), (38, 36)], hxf, P_BRASS, hi=1, lo=2)
    rivets(head, [(38, 34), (46, 29), (55, 28), (61, 31)], hxf)
    # 头盔侧面剥漆
    chip(head, [(34, 42), (38, 40), (39, 46), (35, 48)], hxf, under=STEEL_D)
    chip(head, [(60, 47), (64, 45), (64, 51), (60, 53)], hxf, under=BRASS_D)
    scratch(head, [(42, 34), (47, 32)], hxf, IVORY_HI)
    scratch(head, [(32, 46), (34, 45)], hxf, IVORY_D)
    if damage >= 1:
        head.line([(36, 31), (40, 36), (37, 41), (41, 46)], INK_SOFT, 1, hxf)
    # 大圆眼
    lens_eye(head, 52, 43, 9.6, g, eye_lv, hxf, housing=P_BRASS, ringw=3.6, pupil=True)
    # 眼上方铜眉/眼睑（压低，显凶）
    plate(head, [(41, 30), (51, 28), (61, 30), (64, 35), (58, 33), (50, 32), (43, 34)],
          hxf, P_STEEL_D, hi=1, lo=1, deep=False)
    plate(head, [(42, 29.5), (51, 27.5), (60, 29.5), (62, 32), (55, 31), (47, 31), (42, 32)],
          hxf, P_BRASS, hi=1, lo=1, deep=False)
    # 下颚护甲 + 散热口
    plate(head, [(36, 55), (46, 58), (58, 57), (64, 53), (63, 60), (55, 64), (42, 63), (35, 59)],
          hxf, P_STEEL_D)
    plate(head, [(37, 56), (45, 58), (53, 58), (53, 62), (42, 62), (36, 59)], hxf, P_IVORY)
    for vx in (55, 58, 61):
        head.line([(vx, 56), (vx + 1, 60)], INK_SOFT, 1, hxf)
    plate(head, [(36, 60), (52, 63), (52, 65), (37, 63)], hxf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(head, 40, 60, hxf)
    rivet(head, 50, 61, hxf)
    chip(head, [(45, 59), (49, 60), (48, 62), (44, 61)], hxf, under=STEEL_D)
    # 头后的短天线/传感杆
    plate(head, [(30, 32), (33, 32), (33, 44), (30, 44)], hxf, P_BRASS, hi=1, lo=1, deep=False)
    head.ell(31.5, 30, 2.0, 2.0, glow_palette(g, eye_lv)[1], hxf)
    head.dot(31, 29, WHITE_HOT, hxf)
    parts.append(("head", head))
    return parts


def _cannon_frames():
    g = GLOW_CANNON
    out = {}
    # idle：矮宽机身呼吸 + 大眼/胸核脉动
    idle_specs = [
        (0, 1.5, 0.0, -14, -6, 16, 7, 0.88, 0.90, 0, 0.0),
        (-1, 2.2, -1.0, -15, -7, 17, 7, 1.04, 1.02, 1, 1.0),
        (-2, 3.0, 1.0, -16, -8, 18, 8, 1.24, 1.18, 2, 1.5),
        (0, 1.8, 0.0, -14, -6, 16, 7, 0.98, 0.95, 1, 0.5),
    ]
    for i, (bob, lean, hd, tb, tsb, tf1, ts1, lv, eye, sway, cdy) in enumerate(idle_specs):
        out[("idle", i)] = _cannon_parts(pose_cannon(
            bob=bob, lean=lean, head_tilt=hd, glow=lv, eye=eye, banner=sway,
            leg_back=(tb, tsb, 0, 0), leg_front=(tf1, ts1, 0, 0), cannon_dy=cdy))

    # move：宽腿沉重迈步，炮管随重心轻晃
    move_specs = [
        # leg_back, leg_front, bob, lean, cannon_deg, banner, head_tilt
        ((-28, -18, -4, 0), (26, 12, 2, 0), 0, 2.0, -1.0, 0, 1.0),
        ((-18, -10, 3, 0), (18, 6, 0, 0), 2, 3.0, 1.0, 1, -1.0),
        ((-2, -32, 8, 5), (4, 0, 0, 0), -1, 1.5, 0.0, -1, 0.0),
        ((26, 12, 2, 0), (-26, -17, -4, 0), 0, 2.0, 1.0, 0, -1.0),
        ((18, 6, 0, 0), (-18, -10, 3, 0), 2, 3.0, -1.0, 1, 1.0),
        ((4, 0, 0, 0), (-2, -32, 8, 5), -1, 1.5, 0.0, -1, 0.0),
    ]
    for i, (lb, lf, bob, lean, cdeg, ban, ht) in enumerate(move_specs):
        out[("move", i)] = _cannon_parts(pose_cannon(
            leg_back=lb, leg_front=lf, bob=bob, lean=lean, cannon_deg=cdeg,
            banner=ban, head_tilt=ht, glow=1.0, eye=1.0))

    # attack：蓄力 -> 炮口后坐 6px -> 喷火 -> 回座
    attack_specs = [
        # bob, lean, head_tilt, recoil, cdeg, flash, glow, eye, lb, lf, ban
        (1, 1.0, 0.0, 0, -2.0, 0.0, 1.12, 1.08, (-16, -8, -2, 0), (18, 8, 0, 0), 0),
        (1, 0.0, 1.0, 2, -4.0, 0.0, 1.32, 1.25, (-18, -9, -2, 0), (20, 9, 1, 0), -1),
        (0, -2.0, 2.0, 4, -4.0, 0.0, 1.58, 1.45, (-20, -10, -3, 0), (22, 10, 2, 0), -1),
        (0, 4.0, -1.0, 6, 5.0, 1.15, 1.75, 1.5, (-12, -12, 2, 0), (26, 14, 4, 0), 1),
        (1, 2.0, 0.0, 3, 2.0, 0.65, 1.4, 1.22, (-14, -8, 1, 0), (20, 9, 2, 0), 1),
        (0, 1.5, 0.0, 0, 0.0, 0.0, 1.05, 1.02, (-14, -6, 0, 0), (16, 7, 0, 0), 0),
    ]
    for i, (bob, lean, ht, rec, cdeg, fl, lv, eye, lb, lf, ban) in enumerate(attack_specs):
        out[("attack", i)] = _cannon_parts(pose_cannon(
            bob=bob, lean=lean, head_tilt=ht, recoil=rec, cannon_deg=cdeg, flash=fl,
            glow=lv, eye=eye, leg_back=lb, leg_front=lf, banner=ban))

    # hurt：后坐仰身 + 白闪
    for i, (flash, lean, ht, rec) in enumerate(((0.62, -6.0, -6.0, 1), (0.26, -3.0, -3.0, 0))):
        img = _compose(_cannon_parts(pose_cannon(
            bob=1, lean=lean, head_tilt=ht, recoil=rec, glow=0.84, eye=0.72,
            leg_back=(-18, -8, -2, 0), leg_front=(14, 6, 0, 0), banner=-2)), w=112, h=112)
        _flash(img, flash)
        out[("hurt", i)] = img

    # death：失衡 -> 跪倒 -> 炮管脱落、独眼熄灭
    out.update(_cannon_death())

    # spawn：从地底升起 + 白闪
    for i, (s, flash, bob, lv) in enumerate(((0.38, 0.62, 2, 1.5), (0.64, 0.45, 1, 1.4),
                                            (0.86, 0.22, 0, 1.25), (1.0, 0.0, -1, 1.08))):
        img = _compose(_cannon_parts(pose_cannon(bob=bob, lean=1.5, glow=lv, eye=lv,
                                                 banner=0)), w=112, h=112)
        img = _scaled_rise(img, s)
        if flash > 0:
            _flash(img, flash)
        out[("spawn", i)] = img

    # special_slam：仰身抬炮 -> 砸下
    slam_specs = [
        (1, 1.0, -2.0, 0, -2.0, 0.0, 1.1, 1.05, (-16, -8, -2, 0), (18, 8, 0, 0)),
        (-1, -3.0, -6.0, 0, -10.0, 0.0, 1.35, 1.25, (-18, -10, -2, 0), (20, 8, 1, 0)),
        (-1, -4.5, -9.0, 0, -13.0, 0.0, 1.6, 1.45, (-20, -12, -3, 0), (22, 8, 2, 0)),
        (2, 3.0, 6.0, 0, 10.0, 0.0, 1.45, 1.3, (-14, -10, 1, 0), (24, 14, 4, 0)),
        (4, 6.0, 12.0, 2, 14.0, 0.0, 1.35, 1.2, (-12, -10, 2, 0), (26, 16, 5, 0)),
        (1, 2.0, 2.0, 0, 2.0, 0.0, 1.05, 1.02, (-14, -6, 0, 0), (16, 7, 0, 0)),
    ]
    for i, (bob, lean, ht, cdy, cdeg, fl, lv, eye, lb, lf) in enumerate(slam_specs):
        out[("special_slam", i)] = _cannon_parts(pose_cannon(
            bob=bob, lean=lean, head_tilt=ht, cannon_dy=cdy, cannon_deg=cdeg, flash=fl,
            glow=lv, eye=eye, leg_back=lb, leg_front=lf, banner=(-1, 0, 1, 2, 1, 0)[i]))

    # special：独眼 + 胸核过载充能
    spec_specs = [
        (1, 1.0, 0.0, 0, 0, 1.0, 1.0, 0.0),
        (0, 1.6, -1.0, 0, 0, 1.38, 1.35, -1),
        (-1, 2.0, 0.5, 1, -2, 1.78, 1.68, -1),
        (-1, 2.4, 1.0, 2, -3, 2.3, 2.0, -2),
        (0, 1.4, 0.0, 1, -1, 1.55, 1.4, 0),
        (0, 0.8, 0.0, 0, 0, 0.96, 0.95, 0),
    ]
    for i, (bob, lean, ht, cdy, cdeg, lv, eye, ban) in enumerate(spec_specs):
        out[("special", i)] = _cannon_parts(pose_cannon(
            bob=bob, lean=lean, head_tilt=ht, cannon_dy=cdy, cannon_deg=cdeg,
            glow=lv, eye=eye, banner=ban))
    return out


def _scaled_rise(img, s):
    if s >= 0.999:
        return img
    w = max(1, int(round(img.width * s)))
    h = max(1, int(round(img.height * s)))
    small = img.resize((w, h), Image.NEAREST)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(small, ((img.width - w) // 2, img.height - h))
    return out


def _cannon_death():
    w, h = 112, 112
    g = GLOW_CANNON
    out = {}

    def base(upd):
        d = dict(bob=0, lean=0.0, head_tilt=0.0, head_dx=0, head_dy=0, glow=0.16, eye=0.12,
                 banner=-1, leg_back=(-14, -6, 0, 0), leg_front=(16, 7, 0, 0),
                 recoil=0, cannon_deg=0.0, cannon_dy=0, flash=0.0, damage=2)
        d.update(upd)
        return _parts_dict(_cannon_parts(pose_cannon(**d)))

    # 0：后仰失衡
    p0 = base({"lean": -6.0, "head_tilt": -6.0, "banner": -2, "glow": 0.28, "eye": 0.18,
               "recoil": 1, "cannon_deg": -4.0, "damage": 1,
               "leg_back": (-18, -8, -2, 0), "leg_front": (14, 6, 0, 0)})
    deb = Layer(w, h)
    _scatter_debris(deb, 2101, 4, g, 0.24, 2, y0=94, y1=103)
    order = ["back", "cannon", "leg_back", "leg_front", "torso", "head"]
    out[("death", 0)] = [p0[k] for k in order] + [deb]

    # 1：跪倒，炮管松脱，独眼骤暗
    p1 = base({"bob": 0, "lean": -5.0, "head_tilt": 8.0, "banner": -1,
               "glow": 0.22, "eye": 0.15, "recoil": 2, "cannon_deg": 8.0,
               "cannon_dy": 2, "damage": 2,
               "leg_back": (-22, 8, -4, 0), "leg_front": (20, -8, 2, 0)})
    deb = Layer(w, h)
    _scatter_debris(deb, 2102, 6, g, 0.2, 2, y0=92, y1=103)
    out[("death", 1)] = [p1[k] for k in order] + [deb]

    # 2：前倾崩塌，炮管从肩后滑落
    p2 = base({"lean": 0.0, "head_tilt": 14.0, "head_dx": 2, "head_dy": 2,
               "glow": 0.18, "eye": 0.13, "recoil": 4, "cannon_deg": 13.0,
               "cannon_dy": 5, "damage": 2, "banner": 0,
               "leg_back": (-26, 16, -4, 0), "leg_front": (22, -10, 2, 0)})
    T2 = {"cannon": (-8, -2, 4, 48, 34), "torso": (8, 1, 2, 52, 84),
          "head": (16, 3, 4, 48, 57), "back": (0, 0, 2, 0, 0)}
    deb = Layer(w, h)
    _scatter_debris(deb, 2103, 8, g, 0.16, 3, y0=92, y1=103)
    out[("death", 2)] = [_tf_layer(p2[k], *T2[k]) if k in T2 else p2[k] for k in order] + [deb]

    pb = base({"glow": 0.15, "eye": 0.12, "damage": 3, "banner": 0})
    # 3：砸地，炮管横落，头滚向左侧
    p3 = base({"bob": 0, "lean": 4.0, "head_tilt": 12.0, "recoil": 4,
               "cannon_deg": 12.0, "cannon_dy": 4, "glow": 0.16, "eye": 0.12,
               "damage": 2, "leg_back": (-24, 10, -4, 0), "leg_front": (24, -8, 2, 0),
               "banner": 0})
    T3 = {"cannon": (6, 2, 6, 48, 34), "torso": (8, -1, 2, 52, 84),
          "head": (18, 3, 4, 48, 57)}
    deb = Layer(w, h)
    _scatter_debris(deb, 2104, 9, g, 0.15, 3, y0=92, y1=103)
    out[("death", 3)] = [_tf_layer(p3[k], *T3[k]) if k in T3 else p3[k] for k in order] + [deb]

    # 4：残骸定型：炮管断落右下，圆头滚落左下，躯干侧翻
    lay4 = Layer(w, h)
    for name, deg, x, y in (
            ("back", -110, 4, 80), ("leg_back", 72, 44, 79), ("leg_front", -55, 56, 78),
            ("torso", -68, 24, 35), ("head", -95, 5, 64), ("cannon", 38, 41, 52)):
        _stamp(lay4, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay4, 2105, 13, g, 0.15, 4, y0=90, y1=104)
    out[("death", 4)] = lay4

    lay5 = Layer(w, h)
    for name, deg, x, y in (
            ("back", -110, 4, 81), ("leg_back", 72, 45, 80), ("leg_front", -55, 57, 79),
            ("torso", -68, 24, 36), ("head", -95, 5, 65), ("cannon", 38, 42, 53)):
        _stamp(lay5, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay5, 2106, 16, g, 0.13, 3, y0=92, y1=104)
    out[("death", 5)] = lay5
    return out


# ── 刀锋机「割裂」 ──────────────────────────────────────────────────────
GLOW_BLADE = KINDS["robot_blade"]["glow"]


def _ik2(root, target, l1, l2, bend=1):
    """两节臂 IK：返回 (肘, 实际手, 上臂角, 前臂角)。角度 0 向下，正向右。"""
    rx, ry = root
    tx, ty = target
    dx, dy = tx - rx, ty - ry
    d = math.hypot(dx, dy)
    maxr = l1 + l2 - 0.35
    minr = abs(l1 - l2) + 0.35
    if d < 0.001:
        dx, dy, d = 0.0, 1.0, 1.0
    if d > maxr:
        tx, ty = rx + dx / d * maxr, ry + dy / d * maxr
        dx, dy = tx - rx, ty - ry
        d = maxr
    elif d < minr:
        tx, ty = rx + dx / d * minr, ry + dy / d * minr
        dx, dy = tx - rx, ty - ry
        d = minr
    a = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    h = math.sqrt(max(0.0, l1 * l1 - a * a))
    mx, my = rx + dx / d * a, ry + dy / d * a
    px, py = -dy / d, dx / d
    ex, ey = mx + px * h * bend, my + py * h * bend
    a1 = math.degrees(math.atan2(ex - rx, ey - ry))
    a2 = math.degrees(math.atan2(ty - ey, tx - ex))
    return (ex, ey), (tx, ty), a1, a2


def draw_blade_leg(p: Layer, hip_x, hip_y, thigh, shin, foot, lift, body_xf,
                   front=True, g=GLOW_BLADE, lv=1.0):
    """细长敏捷的机械腿：尖膝、细活塞、前伸尖靴。"""
    hx, hy = xf_pt(body_xf, hip_x, hip_y)
    hy -= lift
    xf1 = limb_xf(hx, hy, thigh)
    # 髋球
    plate_ell(p, 0, 0, 4.6, 4.2, xf1, P_STEEL_D)
    plate_ell(p, -0.8, -0.8, 2.1, 2.1, xf1, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    # 大腿暗钢活塞
    p.rect(-2.6, 0, 2.4, 16, STEEL_DD, xf1)
    p.line([(-1.2, 1), (-1.2, 15)], STEEL_D, 1, xf1)
    # 大腿象牙甲（尖锐）
    cols = P_IVORY_HI if front else P_IVORY
    plate(p, [(-4.5, 2), (3.2, 1), (5, 6), (4.2, 12), (1.5, 16), (-2.8, 14), (-5.2, 8)],
          xf1, cols, hi=1, lo=2)
    plate(p, [(-4.5, 8), (4.2, 7), (4.0, 9.8), (-4.7, 10.8)], xf1, P_BRASS,
          outline=False, hi=1, lo=1, deep=False)
    chip(p, [(-1.5, 4.2), (1.2, 3.5), (1.8, 6.0), (-0.8, 6.8)], xf1, under=STEEL_D)
    rivet(p, -2.5, 3, xf1)
    rivet(p, 2, 12, xf1)
    if not front:
        # 后腿压暗
        p.poly([(-5, 6), (4.6, 5.5), (4, 12), (1.5, 16), (-2.8, 14)], STEEL_DD, xf1)
    # 膝节 + 后掠膝刺
    kx, ky = xf_pt(xf1, 0, 16)
    xf2 = limb_xf(kx, ky, shin)
    plate(p, [(-2, -2), (-7, -4), (-4.5, 1.5), (-1, 3)], xf2, P_STEEL_D, hi=1, lo=1, deep=False)
    plate_ell(p, 0, 0, 4.5, 4.4, xf2, P_STEEL_D)
    plate_ell(p, -0.7, -0.7, 2.2, 2.2, xf2, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    rivet(p, 0, 0, xf2, "brass", big=True)
    # 小腿活塞 + 尖长胫甲
    p.rect(-2.0, 0, 2.0, 18, STEEL_DD, xf2)
    p.line([(-0.8, 1), (-0.8, 17)], STEEL_D, 1, xf2)
    plate(p, [(-4.2, 2), (3.0, 1), (4.6, 6), (3.8, 12), (1.2, 18), (-1.8, 17.5), (-5.2, 12), (-5.4, 6)],
          xf2, cols, hi=1, lo=2)
    plate(p, [(-4.4, 6), (4.3, 5.2), (4.0, 8.2), (-4.4, 9.2)], xf2, P_BRASS,
          outline=False, hi=1, lo=1, deep=False)
    # 胫甲红色能量槽
    p.line([(1.2, 10), (1.6, 14), (0.4, 16)], glow_palette(g, lv * 0.85)[1], 1, xf2)
    p.dot(1, 11, glow_palette(g, lv * 0.85)[2], xf2)
    chip(p, [(-2.8, 11), (0.0, 10.4), (0.6, 13.2), (-2.0, 14.2)], xf2, under=STEEL_D)
    rivet(p, -3, 8, xf2)
    if not front:
        p.poly([(-5.2, 6), (4.2, 5.4), (3.8, 12), (1.2, 18), (-1.8, 17.5), (-5.2, 12)], STEEL_DD, xf2)
    # 脚踝 + 尖靴
    ax, ay = xf_pt(xf2, 0, 18)
    xf3 = limb_xf(ax, ay, foot)
    plate_ell(p, 0, 0.5, 3.6, 3.2, xf3, P_STEEL_D)
    plate(p, [(-3.2, 1), (3.0, 0), (9, 2), (13.5, 5), (12.5, 7.2), (4, 8), (-3, 7), (-5.2, 4)],
          xf3, cols, hi=1, lo=2)
    plate(p, [(-4.5, 6), (12.5, 5), (12.5, 7.4), (4, 8.2), (-3, 7.2), (-5.4, 5)],
          xf3, P_STEEL_D, outline=False, hi=1, lo=1, deep=False)
    plate(p, [(8.2, 2), (13.2, 4.2), (13.2, 6.2), (9.0, 6.4)], xf3, P_BRASS,
          outline=True, hi=1, lo=1, deep=False)
    # 后跟距刺
    plate(p, [(-4, 4), (-8, 5.5), (-5.2, 7.5), (-2.8, 7)], xf3, P_STEEL_D, hi=1, lo=1, deep=False)
    rivet(p, -2, 3.2, xf3)
    p.dot(10.5, 5.5, STEEL_HI, xf3)
    p.dot(11.5, 6, BRASS_HI, xf3)
    # 沙尘
    p.dot(-3, 7, SAND, xf3)
    p.dot(2, 7, SAND_D, xf3)


def pose_blade(**kw):
    d = {
        "bob": 0, "lean": 4.0, "head_tilt": 0.0, "head_dx": 0, "head_dy": 0,
        "glow": 1.0, "eye": 1.0, "scarf": 0, "blade_lv": 1.0,
        "leg_back": (28, -32, 0, 0), "leg_front": (35, -16, 0, 0),
        "off_arm": (-30.0, -12.0), "hand": (70, 64), "blade_deg": 52.0,
        "arm_bend": 1, "damage": 0,
    }
    d.update(kw)
    return d


def _blade_parts(pose):
    w, h = 112, 112
    g = GLOW_BLADE
    lv = pose["glow"]
    eye_lv = pose["eye"]
    blv = pose.get("blade_lv", 1.0)
    bob = pose["bob"]
    lean = pose["lean"]
    damage = pose.get("damage", 0)
    sw = pose.get("scarf", 0)
    body_xf = xf_mul(xf_rot(lean, 52, 78), xf_trans(0, bob))
    parts = []

    # 1) 红围巾（在最后层，向左后方飘）
    scarf = Layer(w, h)
    cloth(scarf, [(46, 42), (39, 43), (31 + sw, 46 - abs(sw)), (23 + sw, 45), (15 + sw, 50),
                  (22 + sw, 51), (28 + sw, 53), (35 + sw, 52), (41 + sw, 56), (47, 48)],
          body_xf, P_RED, folds=[[(40, 45), (27 + sw, 49)], [(37, 49), (24 + sw, 46)]])
    cloth(scarf, [(43, 46), (36, 50), (28 + sw, 57), (19 + sw, 60), (25 + sw, 64),
                  (33 + sw, 62), (40 + sw, 58), (45, 53)],
          body_xf, (RED_D, RED, RED_DD, (62, 21, 32, 255)),
          folds=[[(38, 53), (26 + sw, 60)]])
    # 围巾结/铜扣
    plate(scarf, [(42, 42), (47, 40), (49, 46), (44, 49)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    rivet(scarf, 45, 44, body_xf)
    parts.append(("scarf", scarf))

    # 2) 背后短刀架
    rack = Layer(w, h)
    # 刀鞘：从腰后斜向左上
    plate(rack, [(45, 58), (48, 62), (30, 43), (25, 39), (23, 43), (27, 46)], body_xf, P_STEEL_D)
    plate(rack, [(43, 57), (45, 60), (29, 43), (26, 40), (25, 42), (28, 44)], body_xf, P_STEEL_DD,
          outline=True, hi=1, lo=1, deep=False)
    plate(rack, [(23, 39), (27, 36), (30, 40), (26, 43)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    plate(rack, [(42, 55), (46, 57), (47, 61), (43, 60)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    # 短刀柄与柄头
    plate(rack, [(24, 36), (27, 33), (31, 37), (28, 40)], body_xf, P_IVORY)
    plate(rack, [(22, 33), (26, 31), (29, 34), (25, 37)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    plate(rack, [(20, 29), (23, 28), (26, 32), (23, 34)], body_xf, P_STEEL_D, hi=1, lo=1, deep=False)
    rack.line([(25, 37), (29, 41)], RED_D, 1, body_xf)
    rack.line([(27, 39), (31, 43)], RED, 1, body_xf)
    rivet(rack, 43, 56, body_xf)
    parts.append(("rack", rack))

    # 3) 双腿
    for name, hip_x, lp, front in (("leg_back", 44, pose["leg_back"], False),
                                   ("leg_front", 59, pose["leg_front"], True)):
        lay = Layer(w, h)
        thigh, shin, foot, lift = lp
        draw_blade_leg(lay, hip_x, 66, thigh, shin, foot, lift, body_xf, front, g, lv)
        parts.append((name, lay))

    # 4) 左臂（后手，保持平衡）
    off = Layer(w, h)
    ox, oy = xf_pt(body_xf, 39, 51)
    oa1, oa2 = pose["off_arm"]
    xf_o1 = limb_xf(ox, oy, oa1)
    piston(off, (0, 0), (0, 12), 5, xf_o1, P_STEEL_D, collar=False)
    plate(off, [(-4, 1), (3, 0), (4, 6), (2, 11), (-3, 11), (-4.5, 6)], xf_o1, P_IVORY)
    plate(off, [(-4, 6), (4, 5), (4, 8), (-4, 9)], xf_o1, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    kx, ky = xf_pt(xf_o1, 0, 12)
    xf_o2 = limb_xf(kx, ky, oa2)
    plate_ell(off, 0, 0, 3.4, 3.4, xf_o2, P_STEEL_D)
    piston(off, (0, 0), (0, 12), 4.5, xf_o2, P_STEEL_D, collar=False)
    plate(off, [(-3.5, 1), (2.5, 0), (3.4, 6), (1.8, 11), (-2.4, 11), (-4, 6)], xf_o2, P_IVORY)
    plate(off, [(-3.5, 6), (3.2, 5.4), (3.2, 8), (-3.6, 8.8)], xf_o2, P_BRASS,
          outline=False, hi=1, lo=1, deep=False)
    chip(off, [(-1, 3), (1.2, 2.6), (1.6, 5), (-0.8, 5.5)], xf_o2, under=STEEL_D)
    hx, hy = xf_pt(xf_o2, 0, 12)
    xf_oh = limb_xf(hx, hy, oa2)
    plate_ell(off, 0, 0.6, 3.0, 2.8, xf_oh, P_STEEL_D)
    plate(off, [(-2.5, 1), (1.8, 0), (3.6, 3), (1.5, 5), (-2.4, 4)], xf_oh, P_BRASS,
          hi=1, lo=1, deep=False)
    rivet(off, 0, 2, xf_oh)
    parts.append(("off_arm", off))

    # 5) 细长机身
    torso = Layer(w, h)
    # 暗钢腰腹
    plate(torso, [(45, 61), (58, 61), (61, 68), (58, 76), (48, 77), (43, 70)], body_xf, P_STEEL_D)
    for xx in (46, 51, 56):
        piston(torso, (xx, 62), (xx + (1 if xx > 50 else -1), 74), 3, body_xf, P_STEEL_D, collar=False)
    plate(torso, [(45, 63), (58, 62), (59, 66), (46, 67)], body_xf, P_STEEL_D, outline=True, hi=1, lo=1, deep=False)
    # 胸甲底盘
    plate(torso, [(38, 48), (47, 42), (61, 42), (68, 47), (69, 60), (65, 68), (51, 72), (40, 65)],
          body_xf, P_STEEL_D)
    # 左胸象牙大板
    plate(torso, [(40, 49), (48, 44), (55, 44), (54, 55), (52, 65), (43, 64), (38, 56)],
          body_xf, P_IVORY_HI)
    # 右胸板（稍暗）
    plate(torso, [(57, 44), (63, 45), (67, 50), (67, 59), (63, 66), (55, 68), (54, 59), (55, 48)],
          body_xf, P_IVORY)
    # 铜领/铜缘
    plate(torso, [(43, 44), (49, 40), (60, 40), (66, 44), (66, 49), (60, 44), (49, 44), (42, 49)],
          body_xf, P_BRASS, hi=1, lo=2)
    plate(torso, [(52, 65), (57, 68), (63, 66), (62, 70), (56, 72), (50, 70)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    rivets(torso, [(43, 46), (52, 42), (63, 47), (65, 55), (40, 56)], body_xf)
    # 胸口红核
    glow_orb(torso, 54, 55, 5.3, 5.3, lv, body_xf, g, housing=P_STEEL_D,
             rays=2 if lv > 1.5 else 0)
    oc, mc, bc, cc = glow_palette(g, lv)
    torso.line([(49, 51), (45, 48), (43, 48)], oc, 1, body_xf)
    torso.line([(58, 60), (62, 63), (64, 63)], oc, 1, body_xf)
    torso.dots([(46, 49), (63, 63)], mc, body_xf)
    # 左肩尖甲
    plate(torso, [(30, 51), (35, 44), (43, 43), (45, 49), (41, 57), (33, 59), (28, 56)],
          body_xf, P_STEEL_D)
    plate(torso, [(31, 51), (36, 45), (42, 44), (43, 49), (39, 55), (33, 56), (30, 54)],
          body_xf, P_IVORY_HI)
    plate(torso, [(28, 50), (31, 43), (34, 39), (36, 42), (34, 49), (33, 55)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    plate(torso, [(34, 46), (41, 45), (42, 49), (35, 51)], body_xf, P_IVORY,
          outline=False, hi=1, lo=1, deep=False)
    chip(torso, [(35, 52), (39, 51), (39, 54), (36, 56)], body_xf, under=STEEL_D)
    rivets(torso, [(34, 48), (39, 46)], body_xf)
    # 右肩小甲片
    plate(torso, [(65, 47), (69, 45), (72, 50), (70, 55), (65, 56), (63, 51)], body_xf, P_STEEL_D)
    plate(torso, [(65, 48), (68, 47), (70, 51), (68, 54), (65, 54), (64, 51)], body_xf, P_IVORY)
    rivet(torso, 67, 50, body_xf)
    # 剥漆划痕与沙尘
    chip(torso, [(46, 53), (50, 52), (51, 56), (47, 57)], body_xf, under=STEEL_D)
    chip(torso, [(60, 58), (64, 57), (64, 61), (61, 62)], body_xf, under=BRASS_D)
    chip(torso, [(42, 61), (45, 60), (46, 63), (43, 64)], body_xf, under=STEEL_D)
    scratch(torso, [(41, 51), (45, 48)], body_xf, IVORY_HI)
    scratch(torso, [(57, 50), (61, 52)], body_xf, IVORY_HI)
    scratch(torso, [(62, 60), (65, 62)], body_xf, IVORY_D)
    scratch(torso, [(46, 66), (50, 68)], body_xf, IVORY_D)
    rivets(torso, [(45, 59), (60, 52), (64, 65)], body_xf)
    for x, y in ((45, 64), (48, 66), (58, 69), (61, 64)):
        torso.dot(x, y, SAND, body_xf)
    # 腰带 + 铜扣 + 红布下摆
    plate(torso, [(44, 71), (59, 70), (60, 75), (45, 76)], body_xf, P_STEEL_D, hi=1, lo=1, deep=False)
    plate(torso, [(50, 71), (55, 71), (55, 75), (50, 75)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(torso, 52, 73, body_xf, "brass", big=True)
    cloth(torso, [(36, 69), (43, 71), (41, 80), (38, 87), (34, 83), (31, 88), (29, 79), (31, 72)],
          body_xf, P_RED, folds=[[(37, 74), (34, 83)], [(40, 75), (38, 82)]])
    # 腰侧铜挂件
    plate(torso, [(42, 72), (46, 72), (45, 79), (42, 80)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    parts.append(("torso", torso))

    # 6) 窄面罩头盔
    head = Layer(w, h)
    hxf = xf_chain(body_xf, xf_trans(pose.get("head_dx", 0), pose.get("head_dy", 0)),
                   xf_rot(pose.get("head_tilt", 0.0), 48, 42))
    # 颈
    plate(head, [(46, 41), (58, 40), (60, 47), (45, 47)], hxf, P_STEEL_D, hi=1, lo=1, deep=False)
    # 后掠双刃冠（上左）
    plate(head, [(47, 23), (42, 15), (37, 9), (38, 14), (42, 21), (45, 27)], hxf, P_STEEL_D)
    plate(head, [(49, 21), (46, 12), (43, 6), (43, 12), (45, 20)], hxf, P_IVORY)
    plate(head, [(38, 9), (42, 13), (41, 16), (37, 13)], hxf, P_BRASS, hi=1, lo=1, deep=False)
    plate(head, [(43, 6), (46, 10), (45, 13), (42, 10)], hxf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(head, 46, 20, hxf)
    # 侧向传感角/天线
    plate(head, [(45, 27), (38, 22), (33, 21), (36, 24), (42, 29)], hxf, P_STEEL_D, hi=1, lo=1, deep=False)
    head.ell(34, 22.5, 1.8, 1.8, glow_palette(g, eye_lv)[1], hxf)
    head.dot(33.7, 22, WHITE_HOT, hxf)
    # 头盔主体
    plate(head, [(45, 26), (49, 20), (58, 19), (64, 22), (67, 29), (66, 35), (62, 40),
                 (55, 42), (48, 40), (44, 35), (43, 29)], hxf, P_IVORY_HI)
    # 后脑暗面
    plate(head, [(44, 29), (47, 23), (51, 21), (48, 27), (48, 35), (52, 39), (48, 39), (44, 35)],
          hxf, P_IVORY, outline=False, hi=1, lo=1, deep=False)
    # 铜眉檐
    plate(head, [(45, 28), (50, 22), (58, 20), (64, 23), (66, 28), (61, 25), (54, 24), (48, 27), (46, 31)],
          hxf, P_BRASS, hi=1, lo=1, deep=False)
    # 窄面罩暗槽
    plate(head, [(48, 30), (60, 28), (66, 30), (66, 36), (62, 40), (53, 39), (47, 35)],
          hxf, P_STEEL_DDD, hi=1, lo=1, deep=False)
    # 红色单眼（窄长）
    slit_eye(head, [(53, 31), (65, 30), (65, 35), (58, 36), (52, 33)], g, eye_lv, hxf)
    # 面罩上小额甲
    plate(head, [(51, 28), (64, 27), (65, 30), (52, 31)], hxf, P_STEEL_D, hi=1, lo=1, deep=False)
    # 下颚/颊甲
    plate(head, [(46, 36), (53, 39), (59, 40), (57, 44), (49, 43), (44, 40)], hxf, P_IVORY)
    plate(head, [(58, 38), (64, 37), (63, 41), (58, 42)], hxf, P_STEEL_D, hi=1, lo=1, deep=False)
    for vx in (59, 61):
        head.line([(vx, 38), (vx, 41)], INK_SOFT, 1, hxf)
    plate(head, [(48, 42), (57, 43), (56, 46), (49, 45)], hxf, P_BRASS, hi=1, lo=1, deep=False)
    rivets(head, [(47, 27), (49, 37), (56, 22), (63, 25)], hxf)
    chip(head, [(60, 21), (64, 23), (63, 26), (60, 24)], hxf, under=STEEL_D)
    chip(head, [(44, 34), (47, 35), (46, 39), (43, 37)], hxf, under=BRASS_D)
    scratch(head, [(52, 24), (56, 23)], hxf, IVORY_HI)
    scratch(head, [(45, 30), (47, 29)], hxf, IVORY_D)
    if damage >= 1:
        head.line([(50, 22), (53, 27), (50, 31), (54, 35)], INK_SOFT, 1, hxf)
        head.line([(61, 33), (64, 36), (62, 40)], INK_SOFT, 1, hxf)
    parts.append(("head", head))

    # 7) 右臂持长弧刃：先画刀，再画手甲压住刀柄
    sh = xf_pt(body_xf, 60, 50)
    ht = xf_pt(body_xf, pose["hand"][0], pose["hand"][1])
    elbow, hand, a1, a2 = _ik2(sh, ht, 11.0, 11.0, pose.get("arm_bend", 1))
    blade = Layer(w, h)
    bxf = limb_xf(hand[0], hand[1], pose["blade_deg"])
    bo, bm, bb, bc = glow_palette(g, blv)
    # 刀柄/柄头
    plate(blade, [(-2.0, -7), (2.0, -7), (2.2, 4), (-2.2, 4)], bxf, P_STEEL_D,
          outline=True, hi=1, lo=1, deep=False)
    plate_ell(blade, 0, -8, 2.6, 2.3, bxf, P_BRASS, hi=1, lo=1, deep=False)
    blade.dot(0, -8, WHITE_HOT, bxf)
    for wy in (-4, 0):
        plate(blade, [(-2.3, wy), (2.3, wy), (2.3, wy + 1.8), (-2.3, wy + 1.8)], bxf, P_RED,
              outline=True, hi=1, lo=1, deep=False)
    # 刀镡（铜护手）
    plate(blade, [(-6, 4), (-1, 2.5), (0, 4), (1, 2.5), (6, 4), (5, 7), (1.5, 5.5), (0, 7),
                  (-1.5, 5.5), (-5, 7)], bxf, P_BRASS, hi=1, lo=2)
    blade.dot(-4, 4.8, BRASS_HI, bxf)
    blade.dot(4, 4.8, BRASS_HI, bxf)
    blade.dot(0, 5.5, RED_HI, bxf)
    # 刀刃主体（弧线向上/右收尖）
    spine = [(-2.2, 6), (-1.2, 13), (0.5, 20), (2.8, 25), (6.0, 29), (10.0, 32), (15.0, 34)]
    edge_back = [(12.5, 30.2), (9.6, 26.2), (7.0, 21.6), (5.0, 17.0), (3.7, 12.0), (3.0, 6)]
    blade_pts = spine + edge_back
    plate(blade, blade_pts, bxf, P_STEEL_L, ink=INK, outline=True, hi=1, lo=2)
    # 刀背暗钢脊线 + 象牙亮面
    plate(blade, [(-1.4, 7), (0.4, 6.6), (1.8, 12.5), (3.2, 17.5), (5.0, 22.0), (7.6, 26.2),
                  (11.0, 29.6), (10.2, 31.2), (6.2, 27.6), (3.4, 22.8), (1.4, 17.8), (0.0, 12.6)],
          bxf, P_IVORY, outline=False, hi=1, lo=1, deep=False)
    # 血槽/刀脊暗线
    blade.line([(0.2, 8), (1.0, 14), (2.3, 19), (4.2, 23.5), (7.0, 27.5), (10.5, 30.5)],
               STEEL_D, 1, bxf)
    # 赤红发光刃口：外层暗红 + 中层亮红 + 高热白芯
    edge_line = [(3.4, 7.2), (4.4, 12.6), (5.9, 17.6), (8.1, 22.1), (10.6, 26.2), (13.3, 29.8), (14.6, 33.2)]
    blade.line(edge_line, bo, 2, bxf)
    blade.line([(x - 0.35, y - 0.2) for x, y in edge_line], bm, 1, bxf)
    blade.line([(x - 0.7, y - 0.45) for x, y in edge_line[1:-1]], bb, 1, bxf)
    blade.dots([(5.2, 14.0), (7.0, 19.2), (9.6, 24.2), (12.4, 28.6)], bc, bxf)
    blade.dot(14.0, 32.2, WHITE_HOT, bxf)
    if blv > 1.35:
        # 蓄能时刃口内侧亮线更醒目（仍收在刀身内）
        blade.line([(5.0, 11.5), (6.4, 17.0), (8.6, 21.5), (11.2, 25.5), (13.8, 29.0)], bb, 1, bxf)
        blade.dots([(4.0, 9.0), (6.0, 15.0), (9.0, 21.5), (12.0, 27.0)], bc, bxf)
    # 刀镡上方铜箍（habaki）
    plate(blade, [(-2.5, 5), (3.4, 5), (4.1, 9), (3.3, 10), (-1.8, 10), (-2.6, 8.5)],
          bxf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(blade, 1, 7, bxf)
    # 崩口与战损
    chip(blade, [(0.8, 18.5), (2.2, 18.0), (2.4, 20.2), (1.2, 20.8)], bxf, under=STEEL_DD)
    blade.line([(8.2, 28.3), (10.2, 27.2)], WHITE_HOT, 1, bxf)
    parts.append(("blade", blade))

    arm = Layer(w, h)
    # 肩甲小圆节
    plate_ell(arm, sh[0], sh[1], 5.0, 4.8, ID_XF, P_STEEL_D)
    plate_ell(arm, sh[0] - 0.8, sh[1] - 0.8, 2.4, 2.4, ID_XF, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    xf_ua = limb_xf(sh[0], sh[1], a1)
    piston(arm, (0, 0), (0, 11), 5.5, xf_ua, P_STEEL_D, collar=False)
    plate(arm, [(-4, 1.5), (3, 0.5), (4.2, 5.5), (3, 10), (-2.6, 10.4), (-4.6, 6)], xf_ua, P_IVORY_HI)
    plate(arm, [(-4, 6), (4, 5), (4, 7.6), (-4.2, 8.6)], xf_ua, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    chip(arm, [(-1.2, 3.4), (1.2, 2.8), (1.6, 5.2), (-0.6, 5.8)], xf_ua, under=STEEL_D)
    rivet(arm, -2.2, 2.8, xf_ua)
    plate_ell(arm, elbow[0], elbow[1], 3.8, 3.8, ID_XF, P_STEEL_D)
    plate_ell(arm, elbow[0] - 0.6, elbow[1] - 0.6, 1.8, 1.8, ID_XF, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    xf_fa = limb_xf(elbow[0], elbow[1], a2)
    piston(arm, (0, 0), (0, 11), 5.0, xf_fa, P_STEEL_D, collar=False)
    plate(arm, [(-4, 1), (3, 0), (4.2, 5), (3, 10.5), (-2.4, 11), (-4.4, 6)], xf_fa, P_IVORY_HI)
    plate(arm, [(-4, 6), (4, 5), (4, 7.6), (-4.2, 8.6)], xf_fa, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    chip(arm, [(0.0, 2.5), (2.4, 2.0), (2.6, 4.6), (0.4, 5.0)], xf_fa, under=STEEL_D)
    rivet(arm, -2.4, 3.2, xf_fa)
    # 手甲（压住刀柄）
    plate_ell(arm, hand[0], hand[1], 3.6, 3.4, ID_XF, P_STEEL_D)
    plate(arm, [(hand[0] - 3.4, hand[1] - 0.4), (hand[0] + 2.4, hand[1] - 1.4),
                (hand[0] + 4.0, hand[1] + 1.6), (hand[0] + 1.6, hand[1] + 4.0),
                (hand[0] - 2.6, hand[1] + 3.2), (hand[0] - 4.2, hand[1] + 1.0)],
          ID_XF, P_BRASS, hi=1, lo=1, deep=False)
    rivet(arm, round(hand[0]) - 1, round(hand[1]) + 1, ID_XF)
    parts.append(("sword_arm", arm))
    return parts


def _blade_frames():
    g = GLOW_BLADE
    out = {}
    # idle：压低重心的轻呼吸，刀尖轻晃，围巾飘动
    idle_specs = [
        (0, 4.0, 0.0, 0, 1.0, 1.0, (70, 64), 52.0, 0, 1.0),
        (-1, 5.0, -1.0, 1, 1.06, 1.04, (69, 63), 50.0, 1, 1.02),
        (-2, 6.0, 1.0, 2, 1.22, 1.16, (68, 62), 47.0, 2, 1.08),
        (0, 4.6, 0.0, 0, 0.98, 0.96, (70, 64), 53.0, 1, 0.97),
    ]
    for i, (bob, lean, ht, sw, lv, eye, hand, bdeg, sc, blv) in enumerate(idle_specs):
        out[("idle", i)] = _blade_parts(pose_blade(
            bob=bob, lean=lean, head_tilt=ht, glow=lv, eye=eye, scarf=sc,
            hand=hand, blade_deg=bdeg, blade_lv=blv,
            leg_back=(28, -32, 0, 0), leg_front=(35, -16, 0, 0)))

    # move：敏捷交替跨步，机身起伏 + 刀随重心后摆
    move_specs = [
        # leg_back, leg_front, bob, lean, head_tilt, hand, blade_deg, scarf
        ((42, -46, -5, 2), (18, -8, 2, 0), 0, 6.0, 1.0, (68, 63), 58.0, -1),
        ((30, -34, 0, 0), (30, -18, 0, 0), 2, 7.0, 2.0, (68, 64), 52.0, 1),
        ((12, -22, 6, 5), (38, -28, 0, 0), -1, 5.0, 0.0, (69, 63), 45.0, 2),
        ((26, -12, 2, 0), (40, -44, -5, 2), 0, 6.0, -1.0, (68, 63), 56.0, -1),
        ((32, -20, 0, 0), (28, -32, 0, 0), 2, 7.0, -2.0, (68, 64), 50.0, 1),
        ((36, -28, 0, 0), (10, -20, 6, 5), -1, 5.0, 0.0, (69, 63), 16.0, 2),
    ]
    for i, (lb, lf, bob, lean, ht, hand, bdeg, sc) in enumerate(move_specs):
        out[("move", i)] = _blade_parts(pose_blade(
            leg_back=lb, leg_front=lf, bob=bob, lean=lean, head_tilt=ht,
            hand=hand, blade_deg=bdeg, scarf=sc, glow=1.0, eye=1.0,
            off_arm=(-40 + i * 5, -20 + i * 2), blade_lv=1.0))

    # attack：压身蓄力 -> 举刃过顶 -> 斜劈 -> 收势
    attack_specs = [
        # bob, lean, head_tilt, hand, blade_deg, off_arm, lb, lf, glow, eye, scarf, blv
        (1, 5.0, 2.0, (68, 64), 62.0, (-35, -20), (30, -34, 0, 0), (32, -14, 0, 0), 1.08, 1.08, -1, 1.05),
        (-1, 2.0, 0.0, (66, 48), -20.0, (-45, -35), (26, -38, 0, 0), (30, -18, 0, 0), 1.25, 1.22, 1, 1.15),
        (-2, -3.0, -2.0, (66, 37), -140.0, (-50, -45), (22, -42, 0, 0), (28, -24, 0, 0), 1.55, 1.42, 2, 1.35),
        (0, 6.0, 2.0, (68, 59), 72.0, (-20, 10), (34, -30, 0, 0), (40, -12, 2, 0), 1.6, 1.48, -2, 1.5),
        (2, 8.0, 3.0, (62, 66), 28.0, (10, 30), (30, -32, 0, 0), (38, -10, 0, 0), 1.35, 1.25, 1, 1.25),
        (0, 4.0, 0.0, (69, 64), 50.0, (-30, -10), (28, -32, 0, 0), (35, -16, 0, 0), 1.05, 1.03, 0, 1.02),
    ]
    for i, (bob, lean, ht, hand, bdeg, oa, lb, lf, lv, eye, sc, blv) in enumerate(attack_specs):
        out[("attack", i)] = _blade_parts(pose_blade(
            bob=bob, lean=lean, head_tilt=ht, hand=hand, blade_deg=bdeg, off_arm=oa,
            leg_back=lb, leg_front=lf, glow=lv, eye=eye, scarf=sc, blade_lv=blv))

    # hurt：白闪 + 后仰
    for i, (flash, lean, ht, sc, bdeg) in enumerate(((0.62, -5.0, -7.0, -2, 70.0), (0.26, -2.0, -3.0, 0, 62.0))):
        img = _compose(_blade_parts(pose_blade(
            bob=1, lean=lean, head_tilt=ht, hand=(68, 65), blade_deg=bdeg, off_arm=(10, 25),
            leg_back=(34, -30, 0, 0), leg_front=(30, -12, 0, 0), glow=0.84, eye=0.72,
            scarf=sc, blade_lv=0.9)), w=112, h=112)
        _flash(img, flash)
        out[("hurt", i)] = img

    out.update(_blade_death())

    # spawn：从地底旋起 + 白闪
    for i, (s, flash, bob, lv, bdeg) in enumerate(((0.38, 0.62, 2, 1.5, 80.0), (0.64, 0.45, 1, 1.4, 72.0),
                                                  (0.86, 0.22, 0, 1.25, 62.0), (1.0, 0.0, -1, 1.08, 52.0))):
        img = _compose(_blade_parts(pose_blade(
            bob=bob, lean=4.0, glow=lv, eye=lv, hand=(69, 64), blade_deg=bdeg,
            blade_lv=lv, scarf=0)), w=112, h=112)
        img = _scaled_rise(img, s)
        if flash > 0:
            _flash(img, flash)
        out[("spawn", i)] = img

    # special_slam：深蹲蓄势 -> 举刃 -> 砸落
    slam_specs = [
        (2, 5.0, 2.0, (66, 65), 66.0, (-30, -10), (34, -32, 0, 0), (34, -12, 0, 0), 1.1, 1.05, -1, 1.05),
        (-1, 1.0, -2.0, (65, 47), -30.0, (-45, -40), (26, -40, 0, 0), (30, -18, 0, 0), 1.35, 1.25, 0, 1.2),
        (-2, -4.0, -5.0, (65, 36), -145.0, (-52, -48), (22, -44, 0, 0), (28, -24, 0, 0), 1.65, 1.5, 2, 1.5),
        (2, 5.0, 4.0, (66, 62), 45.0, (-15, 15), (32, -32, 0, 0), (36, -10, 2, 0), 1.6, 1.45, -1, 1.45),
        (4, 8.0, 6.0, (62, 68), 10.0, (20, 35), (30, -34, 0, 0), (34, -12, 0, 0), 1.4, 1.3, 2, 1.3),
        (1, 4.0, 0.0, (69, 64), 50.0, (-30, -10), (28, -32, 0, 0), (35, -16, 0, 0), 1.05, 1.02, 0, 1.02),
    ]
    for i, (bob, lean, ht, hand, bdeg, oa, lb, lf, lv, eye, sc, blv) in enumerate(slam_specs):
        out[("special_slam", i)] = _blade_parts(pose_blade(
            bob=bob, lean=lean, head_tilt=ht, hand=hand, blade_deg=bdeg, off_arm=oa,
            leg_back=lb, leg_front=lf, glow=lv, eye=eye, scarf=sc, blade_lv=blv))

    # special：红刃/红核蓄能，压低蓄势后回弹
    spec_specs = [
        (1, 5.0, 0.0, (69, 64), 54.0, 1.0, 1.0, 0, 1.0),
        (0, 6.0, 1.0, (69, 63), 57.0, 1.4, 1.3, -1, 1.25),
        (0, 7.0, 2.0, (68, 62), 60.0, 1.8, 1.55, -2, 1.55),
        (0, 8.0, 2.0, (67, 62), 62.0, 2.3, 1.8, -2, 1.85),
        (0, 6.0, 1.0, (69, 63), 58.0, 1.55, 1.35, -1, 1.35),
        (0, 4.0, 0.0, (70, 64), 52.0, 0.95, 0.95, 0, 1.0),
    ]
    for i, (bob, lean, ht, hand, bdeg, lv, eye, sc, blv) in enumerate(spec_specs):
        out[("special", i)] = _blade_parts(pose_blade(
            bob=bob, lean=lean, head_tilt=ht, hand=hand, blade_deg=bdeg, off_arm=(-25, -5),
            glow=lv, eye=eye, scarf=sc, blade_lv=blv))
    return out


def _blade_death():
    w, h = 112, 112
    g = GLOW_BLADE
    out = {}

    def base(upd):
        d = dict(bob=0, lean=0.0, head_tilt=0.0, head_dx=0, head_dy=0, glow=0.16, eye=0.12,
                 scarf=-1, blade_lv=0.2, leg_back=(28, -32, 0, 0), leg_front=(35, -16, 0, 0),
                 off_arm=(-35, -20), hand=(69, 64), blade_deg=60.0, arm_bend=1, damage=2)
        d.update(upd)
        return _parts_dict(_blade_parts(pose_blade(**d)))

    order = ["scarf", "rack", "leg_back", "leg_front", "off_arm", "torso", "head", "blade", "sword_arm"]
    # 0：失衡后仰，刀尖垂落
    p0 = base({"lean": -5.0, "head_tilt": -6.0, "glow": 0.28, "eye": 0.18,
               "damage": 1, "hand": (68, 65), "blade_deg": 74.0, "scarf": -2,
               "leg_back": (30, -28, 0, 0), "leg_front": (30, -10, 0, 0)})
    deb = Layer(w, h)
    _scatter_debris(deb, 3101, 4, g, 0.22, 2, y0=94, y1=103)
    out[("death", 0)] = [p0[k] for k in order] + [deb]

    # 1：单膝跪倒，长刃脱手
    p1 = base({"bob": 0, "lean": -2.0, "head_tilt": 8.0, "glow": 0.22, "eye": 0.15,
               "leg_back": (36, -34, 0, 0), "leg_front": (22, 4, 0, 0),
               "hand": (60, 66), "blade_deg": 84.0, "off_arm": (-20, -5)})
    deb = Layer(w, h)
    _scatter_debris(deb, 3102, 5, g, 0.2, 2, y0=94, y1=103)
    out[("death", 1)] = [p1[k] for k in order] + [deb]

    # 2：前倾伏倒，刀刃滑向右侧，机身散架
    p2 = base({"bob": 0, "lean": 4.0, "head_tilt": 14.0, "glow": 0.18, "eye": 0.13,
               "leg_back": (40, -20, 0, 0), "leg_front": (28, -4, 0, 0),
               "hand": (62, 68), "blade_deg": 74.0, "off_arm": (5, 20), "scarf": 0})
    T2 = {"torso": (12, -1, 3, 52, 78), "head": (20, 2, 5, 48, 42),
          "blade": (8, 2, 2, 0, 0), "sword_arm": (4, 0, 2, 0, 0)}
    deb = Layer(w, h)
    _scatter_debris(deb, 3103, 8, g, 0.16, 3, y0=92, y1=103)
    out[("death", 2)] = [_tf_layer(p2[k], *T2[k]) if k in T2 else p2[k] for k in order] + [deb]

    pb = base({"glow": 0.15, "eye": 0.12, "damage": 3, "scarf": 0, "blade_lv": 0.15})
    # 3：倒地，长刃横在身前
    p3pose = dict(bob=0, lean=10.0, head_tilt=18.0, glow=0.16, eye=0.12,
                  scarf=0, blade_lv=0.15, leg_back=(46, -20, 0, 0), leg_front=(34, -6, 0, 0),
                  off_arm=(20, 35), hand=(62, 74), blade_deg=20.0, arm_bend=1, damage=2)
    P3 = _parts_dict(_blade_parts(pose_blade(**p3pose)))
    T3 = {"torso": (22, 2, 6, 52, 78), "head": (35, 5, 10, 48, 42),
          "blade": (10, 3, 4, 0, 0), "sword_arm": (10, 1, 3, 0, 0)}
    deb = Layer(w, h)
    _scatter_debris(deb, 3104, 9, g, 0.15, 3, y0=92, y1=103)
    out[("death", 3)] = [_tf_layer(P3[k], *T3[k]) if k in T3 else P3[k] for k in order] + [deb]

    # 4：残骸定型：躯干侧躺、头盔滚落、长刃横陈、围巾铺地
    pb = base({"damage": 3, "glow": 0.15, "eye": 0.12, "scarf": 0, "blade_lv": 0.15})
    lay4 = Layer(w, h)
    for name, deg, x, y in (
            ("rack", 90, 3, 47), ("leg_back", -32, 48, 64), ("leg_front", 42, 68, 61),
            ("sword_arm", 60, 58, 72), ("torso", 68, 28, 57), ("off_arm", 50, 59, 62),
            ("head", -40, 3, 64), ("blade", -20, 58, 82), ("scarf", 20, 3, 86)):
        _stamp(lay4, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay4, 3105, 12, g, 0.15, 4, y0=90, y1=104)
    out[("death", 4)] = lay4

    lay5 = Layer(w, h)
    for name, deg, x, y in (
            ("rack", 90, 4, 48), ("leg_back", -32, 49, 65), ("leg_front", 42, 69, 62),
            ("sword_arm", 60, 59, 73), ("torso", 68, 29, 58), ("off_arm", 50, 60, 63),
            ("head", -40, 4, 65), ("blade", -20, 59, 83), ("scarf", 20, 4, 87)):
        _stamp(lay5, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay5, 3106, 15, g, 0.13, 3, y0=92, y1=104)
    out[("death", 5)] = lay5
    return out


# ── 自爆机「爆裂」 ──────────────────────────────────────────────────────
GLOW_BOMB = KINDS["robot_bomb"]["glow"]


def _mask_layer(lay: Layer, mask, invert=False):
    out = lay.copy()
    a = out.im.getchannel("A")
    if invert:
        mask = ImageChops.invert(mask)
    out.im.putalpha(ImageChops.multiply(a, mask))
    out.d = ImageDraw.Draw(out.im)
    return out


def draw_bomb_leg(p: Layer, hip_x, hip_y, thigh, shin, foot, lift, body_xf,
                  front=True, g=GLOW_BOMB, lv=1.0):
    """短粗的球形炸弹小腿：暗钢活塞 + 象牙膝甲 + 前伸铁靴。"""
    hx, hy = xf_pt(body_xf, hip_x, hip_y)
    hy -= lift
    xf1 = limb_xf(hx, hy, thigh)
    # 髋球
    plate_ell(p, 0, 0, 5.2, 4.8, xf1, P_STEEL_D)
    plate_ell(p, -0.7, -0.7, 2.2, 2.2, xf1, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    # 大腿（局部 y=0..8）
    p.rect(-3.4, 1, 3.2, 8, STEEL_DD, xf1)
    p.line([(-1.6, 1.5), (-1.6, 7)], STEEL_D, 1, xf1)
    cols = P_IVORY_HI if front else P_IVORY
    plate(p, [(-5, 1.5), (3.5, 1), (5, 4.5), (4, 7.8), (-3, 8), (-5.2, 5)], xf1, cols, hi=1, lo=1, deep=False)
    plate(p, [(-4.8, 5), (4.4, 4.4), (4.4, 6.6), (-4.8, 7.4)], xf1, P_BRASS,
          outline=False, hi=1, lo=1, deep=False)
    chip(p, [(-1.2, 2.6), (1.2, 2.2), (1.5, 4.0), (-0.8, 4.6)], xf1, under=STEEL_D)
    rivet(p, -3, 2.8, xf1)
    if not front:
        p.poly([(-5, 4.5), (4.6, 4), (4, 7.8), (-3, 8), (-5.2, 5)], STEEL_DD, xf1)
    # 膝节
    kx, ky = xf_pt(xf1, 0, 8)
    xf2 = limb_xf(kx, ky, shin)
    plate_ell(p, 0, 0, 4.0, 4.0, xf2, P_STEEL_D)
    rivet(p, 0, 0, xf2, "brass")
    # 小腿（y=0..6）
    p.rect(-2.8, 0, 2.8, 6, STEEL_DD, xf2)
    p.line([(-1.2, 0.5), (-1.2, 5.5)], STEEL_D, 1, xf2)
    plate(p, [(-4, 0.4), (3, 0), (4.2, 3), (3.2, 6), (-3, 6.2), (-4.4, 3.4)], xf2, cols,
          hi=1, lo=1, deep=False)
    rivet(p, -2.4, 2.0, xf2)
    # 脚踝 + 短靴（局部 y=0..6）
    ax, ay = xf_pt(xf2, 0, 6)
    xf3 = limb_xf(ax, ay, foot)
    plate_ell(p, 0, 0.4, 3.2, 2.8, xf3, P_STEEL_D)
    plate(p, [(-4, 1), (3, 0), (10, 1.5), (13, 4), (12, 6.2), (4, 7), (-3, 6.4), (-5.2, 4)],
          xf3, cols, hi=1, lo=1, deep=False)
    plate(p, [(-4.4, 4.6), (12, 4.2), (12, 6.4), (4, 7.2), (-3, 6.6), (-5.2, 5.2)],
          xf3, P_STEEL_D, outline=False, hi=1, lo=1, deep=False)
    plate(p, [(8, 1.2), (12.6, 3.2), (12.6, 5.2), (8.6, 5.2)], xf3, P_BRASS,
          outline=True, hi=1, lo=1, deep=False)
    rivet(p, -2.2, 2.6, xf3)
    p.dot(10.4, 4.2, STEEL_HI, xf3)
    p.dot(-3.2, 6.0, SAND, xf3)
    p.dot(2.2, 6.6, SAND_D, xf3)


def pose_bomb(**kw):
    d = {
        "bob": 0, "rock": 0.0, "squash": 0.0,
        "glow": 1.0, "eye": 1.0, "spark": 1.0,
        "fuse_deg": 0.0, "fuse_dx": 0, "fuse_dy": 0,
        "rag": 0, "leg_back": (-14, 4, 0, 0), "leg_front": (14, -4, 0, 0),
        "damage": 0,
    }
    d.update(kw)
    return d


def _bomb_body_xf(pose):
    bob = pose["bob"]
    rock = pose["rock"]
    sq = pose["squash"]
    sx = 1.0 + 0.24 * sq
    sy = 1.0 - 0.50 * sq
    return xf_mul(xf_mul(xf_trans(0, bob), xf_rot(rock, 54, 94)),
                  xf_scale(sx, sy, 54, 94))


def _bomb_parts(pose):
    w, h = 112, 112
    g = GLOW_BOMB
    lv = pose["glow"]
    eye_lv = pose["eye"]
    spark_lv = pose["spark"]
    damage = pose.get("damage", 0)
    rags = pose.get("rag", 0)
    body_xf = _bomb_body_xf(pose)
    parts = []

    # 1) 两条短腿
    for name, hip_x, lp, front in (("leg_back", 40, pose["leg_back"], False),
                                   ("leg_front", 57, pose["leg_front"], True)):
        lay = Layer(w, h)
        thigh, shin, foot, lift = lp
        draw_bomb_leg(lay, hip_x, 87, thigh, shin, foot, lift, body_xf, front, g, lv)
        parts.append((name, lay))

    # 2) 侧边红布条
    rag = Layer(w, h)
    rag_xf = body_xf
    cloth(rag, [(29, 61), (23, 62 + abs(rags)), (16 + rags, 67), (9 + rags, 73 + rags),
                (14 + rags, 73 + rags), (9 + rags, 84 + rags), (15 + rags, 80 + rags),
                (17 + rags, 86), (21 + rags, 79 + rags), (26 + rags, 82), (28, 70)],
          rag_xf, P_RED, folds=[[(24, 66 + abs(rags)), (14 + rags, 77 + rags)],
                                [(23, 71), (18 + rags, 80 + rags)]])
    plate(rag, [(26, 59), (32, 59), (33, 66), (27, 67)], rag_xf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(rag, 29, 62, rag_xf)
    parts.append(("rag", rag))

    # 3) 球体
    body = Layer(w, h)
    cx, cy, R = 54.0, 64.0, 30.0
    # 暗钢底球
    plate_ell(body, cx, cy, R, R, body_xf, P_STEEL_D, hi=2, lo=2)
    inner_r = 28.2
    inner_mask = _poly_mask(w, h, ell_pts(cx, cy, inner_r, inner_r, 32), body_xf)
    # 象牙壳：左上亮、右下暗的体积阴影，全部裁进球内
    def shell_paint(t: Layer):
        plate_ell(t, cx, cy, inner_r, inner_r, body_xf, P_IVORY_HI, ink=INK_SOFT,
                  outline=False, hi=2, lo=2)
        # 右下暗部
        t.ell(62, 72, 25, 25, IVORY_D, body_xf)
        t.ell(67, 78, 22, 22, IVORY, body_xf)
        # 左上亮斑
        t.ell(42, 49, 15, 11, IVORY_L, body_xf)
        t.ell(39, 46, 8, 5.5, IVORY_HI, body_xf)
    mask_clipped(body, inner_mask, shell_paint)
    # 壳面阴影过渡带（右下深色压暗）
    shade_mask = ImageChops.multiply(_poly_mask(w, h, ell_pts(66, 76, 25, 23, 28), body_xf), inner_mask)
    _mask_color(body, shade_mask, IVORY_D, alpha=120)
    deep_mask = ImageChops.multiply(_poly_mask(w, h, ell_pts(72, 84, 22, 17, 24), body_xf), inner_mask)
    _mask_color(body, deep_mask, STEEL_D, alpha=120)

    # 面板接缝
    seams = [
        [(52, 36), (51, 43), (48, 51), (45, 60), (43, 69)],
        [(57, 62), (63, 68), (61, 74)],
        [(33, 53), (38, 57), (44, 59)],
        [(69, 38), (75, 45), (78, 52)],
    ]
    for sm in seams:
        body.line(sm, IVORY_DD, 1, body_xf)
        body.line([(x - 0.7, y - 0.3) for x, y in sm], IVORY_HI, 1, body_xf)

    # 黄色警示带（曲面椭球带，裁进壳内）
    band_rx, band_ry = 30.0, 9.2
    band_mask = ImageChops.multiply(_poly_mask(w, h, ell_pts(54, 80.5, band_rx, band_ry, 32), body_xf),
                                    _poly_mask(w, h, ell_pts(cx, cy, inner_r + 0.5, inner_r + 0.5, 32), body_xf))
    btmp = Layer(w, h)
    btmp.ell(54, 80.5, band_rx, band_ry, HAZ, body_xf)
    # 斜向黑黄警示条（局部坐标）
    for sx0 in range(-34, 130, 12):
        btmp.poly([(sx0, 68), (sx0 + 5.5, 68), (sx0 + 20.5, 94), (sx0 + 15, 94)],
                  STEEL_DDD, body_xf)
        btmp.poly([(sx0 + 5.5, 68), (sx0 + 7.2, 68), (sx0 + 22.2, 94), (sx0 + 20.5, 94)],
                  HAZ_D, body_xf)
    btmp.im.putalpha(ImageChops.multiply(btmp.im.getchannel("A"), band_mask))
    body.im.alpha_composite(btmp.im)
    # 警示带高光/暗部
    hi_b = ImageChops.multiply(band_mask, ImageChops.invert(_shift_mask(band_mask, 1, 2)))
    _mask_color(body, hi_b, HAZ_HI, alpha=190)
    lo_b = ImageChops.multiply(band_mask, ImageChops.invert(_shift_mask(band_mask, -2, -1)))
    _mask_color(body, lo_b, STEEL_DDD, alpha=120)
    # 警示带上下墨线边
    for dy in (-1, 1):
        edge = ImageChops.multiply(band_mask, ImageChops.invert(_shift_mask(band_mask, 0, dy)))
        _mask_color(body, edge, INK, alpha=210)
    # 警示带铜铆钉
    rivets(body, [(30, 80), (38, 77), (70, 77), (78, 80), (45, 85), (63, 85)], body_xf)

    # 球壳底缘暗钢 + 铜箍
    for yy, col in ((86.5, STEEL_DD), (88.5, BRASS_D)):
        arc = [(cx + (inner_r - 1.5) * math.cos(math.radians(a)),
                cy + (inner_r - 1.5) * math.sin(math.radians(a)))
               for a in range(28, 153, 8)]
        body.line(arc, col, 1, body_xf)

    # 两条裂纹
    crack1 = [(36, 45), (40, 50), (38, 55), (43, 60), (40, 65), (43, 70)]
    crack2 = [(77, 43), (80, 48), (77, 53), (81, 58), (78, 63), (81, 68)]
    for ck in (crack1, crack2):
        body.line(ck, INK, 1, body_xf)
        body.line([(x - 0.8, y + 0.4) for x, y in ck], IVORY_HI, 1, body_xf)
    if lv > 1.15 or damage >= 1:
        oc, mc, bc, cc = glow_palette(g, lv * 0.75)
        for ck in (crack1, crack2):
            for (x, y) in ck[1:-1:2]:
                body.dot(x, y, mc, body_xf)
                body.dot(x, y + 1, oc, body_xf)
        if lv > 1.6:
            for (x, y) in crack1[1::2] + crack2[1::2]:
                body.dot(x, y, bc, body_xf)

    # 掉漆、缺口、划痕、沙尘
    chips = [
        ([(31, 49), (35, 47), (37, 51), (33, 54)], STEEL_D),
        ([(33, 66), (38, 65), (39, 69), (35, 71)], BRASS_D),
        ([(57, 37), (62, 37), (63, 41), (59, 42)], STEEL_D),
        ([(73, 70), (78, 68), (79, 73), (75, 75)], STEEL_D),
        ([(47, 70), (51, 69), (52, 72), (48, 74)], STEEL_D),
        ([(27, 58), (30, 57), (31, 61), (28, 62)], BRASS_D),
    ]
    for pts, under_c in chips:
        chip(body, pts, body_xf, under=under_c)
    scratch(body, [(40, 41), (45, 39)], body_xf, IVORY_HI)
    scratch(body, [(33, 46), (37, 43)], body_xf, IVORY_HI)
    scratch(body, [(50, 46), (54, 44)], body_xf, IVORY_HI)
    scratch(body, [(37, 61), (41, 60)], body_xf, IVORY_D)
    scratch(body, [(72, 45), (76, 47)], body_xf, IVORY_D)
    scratch(body, [(48, 76), (53, 77)], body_xf, IVORY_D)
    rivets(body, [(49, 41), (46, 49), (43, 58), (68, 40), (74, 49),
                  (37, 64), (47, 66), (71, 72), (60, 42)], body_xf)
    for x, y in ((34, 70), (37, 73), (46, 88), (60, 90), (72, 86), (80, 74)):
        body.dot(x, y, SAND, body_xf)
    for x, y in ((32, 72), (64, 91), (75, 84)):
        body.dot(x, y, SAND_D, body_xf)
    if damage >= 2:
        body.line([(44, 38), (49, 44), (45, 49), (50, 55)], INK, 1, body_xf)
        body.line([(68, 72), (64, 78), (68, 83)], INK, 1, body_xf)
    if damage >= 3:
        body.line([(60, 40), (56, 46), (59, 51)], INK, 1, body_xf)

    # 大圆眼 + 怒眉
    # 暗钢外座圈
    plate_ell(body, 63, 58, 13.9, 13.9, body_xf, P_STEEL_D, hi=1, lo=2)
    lens_eye(body, 63, 58, 8.9, g, eye_lv, body_xf, housing=P_BRASS, ringw=3.2, pupil=True)
    # 斜压怒眉：左高右低，压住眼睛上缘
    brow_dark = [(39, 43), (50, 38), (63, 40), (72, 45), (73, 53), (68, 57),
                 (62, 52), (52, 48), (43, 48)]
    plate(body, brow_dark, body_xf, P_STEEL_D, hi=1, lo=2)
    brow_ivory = [(41, 43), (50, 39), (62, 41), (71, 46), (70, 51), (62, 47), (52, 44), (44, 46)]
    plate(body, brow_ivory, body_xf, P_IVORY_HI, hi=1, lo=2)
    brow_brass = [(40, 42), (50, 37), (63, 39), (72, 44), (72, 48), (68, 45), (62, 42),
                  (50, 40), (42, 44)]
    plate(body, brow_brass, body_xf, P_BRASS, hi=1, lo=2)
    rivets(body, [(45, 42), (56, 40), (67, 43), (70, 48)], body_xf)
    chip(body, [(57, 43), (61, 43), (61, 46), (58, 47)], body_xf, under=STEEL_D)
    scratch(body, [(47, 41), (52, 40)], body_xf, IVORY_HI)
    # 眼下小铜颊甲
    plate(body, [(54, 69), (62, 72), (71, 69), (70, 74), (62, 77), (53, 74)], body_xf, P_BRASS,
          hi=1, lo=1, deep=False)
    for vx in (56, 59, 62, 65):
        body.line([(vx, 71.5), (vx + 0.5, 74)], INK_SOFT, 1, body_xf)
    parts.append(("body", body))

    # 4) 弯引信 + 火花
    fuse = Layer(w, h)
    fxf = xf_mul(body_xf, xf_mul(xf_trans(pose.get("fuse_dx", 0), pose.get("fuse_dy", 0)),
                                 xf_rot(pose.get("fuse_deg", 0.0), 52, 35)))
    # 顶部铜座
    plate_ell(fuse, 52, 34, 6.8, 3.4, fxf, P_BRASS, hi=1, lo=2)
    plate_ell(fuse, 52, 33, 4.0, 1.8, fxf, P_STEEL_DDD, hi=1, lo=1, deep=False)
    rivets(fuse, [(47, 34), (56, 34)], fxf)
    # 弯曲引信（粗绳 + 铜扣 + 红布缠带）
    fuse_pts = [(52, 32), (52.5, 28.5), (55.5, 25), (59.5, 22), (63.5, 19.5), (66.5, 18)]
    plate(fuse, [(50.5, 32), (53.5, 32), (54.0, 28.5), (57.0, 25.0), (61.0, 22.0),
                 (65.0, 19.5), (66.0, 20.8), (62.0, 23.3), (58.4, 26.4), (55.5, 29.5),
                 (55.0, 32)], fxf, P_STEEL_D, outline=True, hi=1, lo=1, deep=False)
    fuse.line(fuse_pts, INK, 3, fxf)
    fuse.line(fuse_pts, STEEL_D, 2, fxf)
    fuse.line([(x - 0.2, y - 0.4) for x, y in fuse_pts], STEEL_L, 1, fxf)
    for (wx, wy) in ((54.5, 26.5), (60.5, 22.0), (64.8, 19.3)):
        rivet(fuse, round(wx), round(wy), fxf, "brass")
    plate(fuse, [(50, 29), (55, 28), (56, 32), (50, 33)], fxf, P_RED, hi=1, lo=1, deep=False)
    # 火花（随 spark 缩放/变亮）
    if spark_lv > 0.05:
        sc = spark_lv
        soc, smc, sbc, scc = glow_palette(g, 1.1 + 0.8 * sc)
        cx0, cy0 = 68.0, 16.6
        ro = 3.4 + 1.6 * sc
        # 外焰星芒
        pts = []
        for k in range(8):
            ang = math.radians(k * 45 + 22.5)
            rr = (ro + 2.4 * sc) if k % 2 == 0 else (ro * 0.58)
            pts.append((cx0 + rr * math.cos(ang), cy0 + rr * math.sin(ang)))
        fuse.poly(pts, soc, fxf)
        fuse.ell(cx0, cy0, ro * 0.72, ro * 0.72, smc, fxf)
        fuse.ell(cx0 - 0.3, cy0 - 0.3, ro * 0.42, ro * 0.42, sbc, fxf)
        fuse.ell(cx0 - 0.4, cy0 - 0.4, ro * 0.20, ro * 0.20, scc, fxf)
        fuse.dot(cx0 - 1.5, cy0 - 1.8, WHITE_HOT, fxf)
        fuse.dot(cx0 - 0.5, cy0 - 2.0, WHITE_HOT, fxf)
        # 飞溅火星
        sparks = [(65.5, 9.8), (72.0, 12.2), (73.5, 18.8), (62.5, 14.4)]
        for j, (px, py) in enumerate(sparks[: 2 + int(sc * 1.4)]):
            fuse.dot(px, py, smc if j % 2 == 0 else soc, fxf)
            if j == 0 and sc > 1.25:
                fuse.dot(px - 0.3, py - 1.0, sbc, fxf)
    else:
        # 熄灭的焦黑引信头
        fuse.ell(67.6, 17.2, 2.3, 2.1, INK, fxf)
        fuse.dot(66.9, 16.6, STEEL_D, fxf)
        fuse.dot(68.4, 17.4, RED_D, fxf)
    parts.append(("fuse", fuse))
    return parts


def _bomb_frames():
    g = GLOW_BOMB
    out = {}
    # idle：球身轻晃 + 引信火花明灭
    idle_specs = [
        (0, 0.0, 0.0, 0.88, 0.90, 0.88, 0.0, 0, (-14, 4, 0, 0), (14, -4, 0, 0)),
        (-1, 1.0, -0.02, 1.04, 1.02, 1.06, 4.0, 1, (-15, 5, 0, 0), (15, -5, 0, 0)),
        (-2, 1.6, -0.04, 1.24, 1.18, 1.24, 7.0, 1, (-16, 6, 0, 0), (16, -6, 0, 0)),
        (0, 0.4, 0.0, 0.97, 0.95, 1.0, 2.0, 0, (-14, 4, 0, 0), (14, -4, 0, 0)),
    ]
    for i, (bob, rock, sq, lv, eye, sp, fdeg, rag, lb, lf) in enumerate(idle_specs):
        out[("idle", i)] = _bomb_parts(pose_bomb(
            bob=bob, rock=rock, squash=sq, glow=lv, eye=eye, spark=sp,
            fuse_deg=fdeg, rag=rag, leg_back=lb, leg_front=lf))

    # move：短腿交替迈步，圆球左右摇晃
    move_specs = [
        # leg_back, leg_front, bob, rock, squash, fuse_deg, rag, spark
        ((-28, 10, -3, 0), (24, -10, 2, 0), 0, -5.0, 0.02, 6.0, -1, 1.0),
        ((-18, 6, -2, 0), (18, -6, 0, 0), 1, -1.0, 0.04, 1.0, 0, 1.05),
        ((-4, -18, 8, 5), (4, 0, 0, 0), -1, 3.0, -0.02, -3.0, 1, 0.95),
        ((24, -10, 2, 0), (-28, 10, -3, 0), 0, 5.0, 0.02, -6.0, 1, 1.0),
        ((18, -6, 0, 0), (-18, 6, -2, 0), 1, 1.0, 0.04, -1.0, 0, 1.05),
        ((4, 0, 0, 0), (-4, -18, 8, 5), -1, -3.0, -0.02, 3.0, -1, 0.95),
    ]
    for i, (lb, lf, bob, rock, sq, fdeg, rag, sp) in enumerate(move_specs):
        out[("move", i)] = _bomb_parts(pose_bomb(
            leg_back=lb, leg_front=lf, bob=bob, rock=rock, squash=sq,
            fuse_deg=fdeg, rag=rag, spark=sp, glow=1.0, eye=1.0))

    # attack：引信越烧越亮，球身压缩蓄爆 -> 前冲抖动
    attack_specs = [
        # bob, rock, squash, glow, eye, spark, fuse_deg, rag, lb, lf
        (1, -4.0, 0.10, 1.12, 1.08, 1.25, -5.0, -1, (-16, 6, -1, 0), (16, -5, 0, 0)),
        (1, 4.0, 0.18, 1.3, 1.18, 1.55, 8.0, 1, (-18, 8, -1, 0), (18, -7, 0, 0)),
        (2, -6.0, 0.24, 1.5, 1.34, 1.95, -8.0, -1, (-22, 10, -2, 0), (20, -9, 0, 0)),
        (0, 9.0, 0.14, 1.9, 1.55, 2.25, 12.0, 1, (-26, 12, -3, 0), (24, -10, 2, 0)),
        (0, 5.0, 0.06, 1.42, 1.22, 1.6, 5.0, 0, (-18, 8, -1, 0), (18, -7, 0, 0)),
        (0, 0.0, 0.0, 1.05, 1.02, 1.05, 0.0, 0, (-14, 4, 0, 0), (14, -4, 0, 0)),
    ]
    for i, (bob, rock, sq, lv, eye, sp, fdeg, rag, lb, lf) in enumerate(attack_specs):
        out[("attack", i)] = _bomb_parts(pose_bomb(
            bob=bob, rock=rock, squash=sq, glow=lv, eye=eye, spark=sp,
            fuse_deg=fdeg, rag=rag, leg_back=lb, leg_front=lf))

    # hurt：侧仰 + 白闪，火花一缩
    for i, (flash, rock, fdeg) in enumerate(((0.62, -8.0, -10.0), (0.26, -4.0, -5.0))):
        img = _compose(_bomb_parts(pose_bomb(
            bob=1, rock=rock, squash=0.05, glow=0.84, eye=0.70, spark=0.55,
            fuse_deg=fdeg, rag=-2, leg_back=(-22, 8, -2, 0), leg_front=(18, -6, 0, 0))),
            w=112, h=112)
        _flash(img, flash)
        out[("hurt", i)] = img

    out.update(_bomb_death())

    # spawn：从地底升起，引信点亮 + 白闪
    for i, (s, flash, bob, lv, sp) in enumerate(((0.38, 0.62, 2, 1.45, 0.35), (0.64, 0.45, 1, 1.35, 0.72),
                                                 (0.86, 0.22, 0, 1.2, 0.96), (1.0, 0.0, -1, 1.08, 1.05))):
        img = _compose(_bomb_parts(pose_bomb(
            bob=bob, rock=0.0, squash=0.0, glow=lv, eye=lv, spark=sp,
            fuse_deg=0.0, rag=0)), w=112, h=112)
        img = _scaled_rise(img, s)
        if flash > 0:
            _flash(img, flash)
        out[("spawn", i)] = img

    # special_slam：压扁蓄势 -> 后仰拉伸 -> 重重砸地
    slam_specs = [
        # bob, rock, squash, glow, eye, spark, fuse_deg, rag, lb, lf
        (1, -3.0, 0.14, 1.12, 1.1, 0.92, -6.0, -1, (-20, 8, -2, 0), (20, -8, 0, 0)),
        (0, -4.0, -0.02, 1.3, 1.2, 1.2, -2.0, 0, (-10, 2, 0, 0), (10, -2, 0, 0)),
        (0, -5.0, -0.03, 1.55, 1.35, 1.4, 0.0, 1, (-8, 0, 0, 0), (8, 0, 0, 0)),
        (2, 11.0, 0.28, 1.45, 1.45, 1.35, 12.0, -1, (-22, 8, -2, 0), (22, -8, 0, 0)),
        (3, 8.0, 0.38, 1.35, 1.3, 1.2, 6.0, 0, (-26, 10, -3, 0), (26, -10, 2, 0)),
        (0, 1.0, 0.06, 1.05, 1.02, 1.0, 0.0, 0, (-14, 4, 0, 0), (14, -4, 0, 0)),
    ]
    for i, (bob, rock, sq, lv, eye, sp, fdeg, rag, lb, lf) in enumerate(slam_specs):
        out[("special_slam", i)] = _bomb_parts(pose_bomb(
            bob=bob, rock=rock, squash=sq, glow=lv, eye=eye, spark=sp,
            fuse_deg=fdeg, rag=rag, leg_back=lb, leg_front=lf))

    # special：过载蓄能，裂纹与独眼逐级变亮
    spec_specs = [
        (0, 0.0, 0.0, 1.0, 1.0, 1.0, 0.0, 0),
        (1, 1.0, 0.06, 1.4, 1.4, 1.35, 3.0, -1),
        (1, 2.0, 0.10, 1.85, 1.75, 1.55, -4.0, 1),
        (1, -2.0, 0.12, 2.35, 2.1, 1.75, 5.0, -1),
        (0, 0.0, 0.05, 1.55, 1.45, 1.3, 2.0, 0),
        (0, 0.0, 0.0, 0.96, 0.95, 1.0, 0.0, 0),
    ]
    for i, (bob, rock, sq, lv, eye, sp, fdeg, rag) in enumerate(spec_specs):
        out[("special", i)] = _bomb_parts(pose_bomb(
            bob=bob, rock=rock, squash=sq, glow=lv, eye=eye, spark=sp,
            fuse_deg=fdeg, rag=rag))
    return out


def _draw_bomb_core(p: Layer, cx, cy, r, lv, glow=GLOW_BOMB):
    """死亡时露出的炸弹内胆：暗钢骨架 + 铜环 + 熄灭中的黄核。"""
    oc, mc, bc, cc = glow_palette(glow, lv)
    plate_ell(p, cx, cy, r, r, ID_XF, P_STEEL_D, hi=2, lo=2)
    p.ell(cx, cy, r - 2.5, r - 2.5, STEEL_DDD)
    p.ell(cx + 1, cy + 1, r - 6, r - 6, INK)
    # 环形铜骨架
    p.ell(cx, cy, r - 3.5, r - 3.5, BRASS_D)
    p.ell(cx, cy, r - 5.0, r - 5.0, STEEL_DDD)
    # 十字钢梁 + 铆钉
    for a in (0, 90):
        r0, r1 = math.radians(a), math.radians(a + 180)
        p.line([(cx + (r - 3) * math.cos(r0), cy + (r - 3) * math.sin(r0)),
                (cx + (r - 3) * math.cos(r1), cy + (r - 3) * math.sin(r1))], STEEL_D, 3)
    for ang in (15, 105, 195, 285):
        a = math.radians(ang)
        rivet(p, round(cx + (r - 4) * math.cos(a)), round(cy + (r - 4) * math.sin(a)),
              ID_XF, "brass")
    # 内胆核心
    cr = max(5.0, r * 0.38)
    plate_ell(p, cx, cy, cr + 2.2, cr + 2.2, ID_XF, P_BRASS, hi=1, lo=2)
    p.ell(cx, cy, cr, cr, oc)
    p.ell(cx - 0.4, cy - 0.4, cr * 0.78, cr * 0.78, mc)
    p.ell(cx - 0.8, cy - 0.8, cr * 0.46, cr * 0.46, bc)
    p.dot(cx - cr * 0.35, cy - cr * 0.42, cc)
    p.dot(cx - cr * 0.35 + 1, cy - cr * 0.42, WHITE_HOT)
    # 裂缝/齿轮齿
    for ang in (30, 150, 270):
        a = math.radians(ang)
        for rr in (r - 7, r - 9):
            px, py = cx + rr * math.cos(a), cy + rr * math.sin(a)
            p.line([(px - 2, py), (px + 2, py)], STEEL, 1)
    # 铜线/断簧
    p.line([(cx - r + 4, cy + 2), (cx - r + 8, cy - 4), (cx - r + 12, cy + 1)], BRASS_D, 1)
    p.line([(cx + r - 5, cy - 2), (cx + r - 9, cy + 4)], STEEL_D, 1)
    p.dot(cx + r - 10, cy + 2, BRASS_L)


def _bomb_death():
    w, h = 112, 112
    g = GLOW_BOMB
    out = {}

    def base(upd):
        d = dict(bob=0, rock=0.0, squash=0.0, glow=0.16, eye=0.12, spark=0.0,
                 fuse_deg=0.0, fuse_dx=0, fuse_dy=0, rag=-1,
                 leg_back=(-14, 4, 0, 0), leg_front=(14, -4, 0, 0), damage=2)
        d.update(upd)
        return d

    def render_parts(pose):
        return _parts_dict(_bomb_parts(pose_bomb(**pose)))

    order = ["leg_back", "leg_front", "rag", "body", "fuse"]

    # 0：受创后仰，火花熄灭，裂纹漏出余烬
    p0 = render_parts(base({"rock": -7.0, "bob": 1, "squash": 0.05, "glow": 0.30, "eye": 0.18,
                            "spark": 0.35, "fuse_deg": -12.0, "rag": -2, "damage": 1,
                            "leg_back": (-22, 8, -2, 0), "leg_front": (16, -4, 0, 0)}))
    deb = Layer(w, h)
    _scatter_debris(deb, 4101, 4, g, 0.22, 2, y0=94, y1=103)
    out[("death", 0)] = [p0[k] for k in order] + [deb]

    # 1：球壳错位，引信松动，双腿打滑
    p1 = render_parts(base({"rock": 6.0, "bob": 1, "squash": 0.08, "glow": 0.24, "eye": 0.15,
                            "spark": 0.2, "fuse_deg": 14.0, "fuse_dy": 1, "rag": 0, "damage": 2,
                            "leg_back": (-24, 2, -2, 0), "leg_front": (20, -8, 0, 0)}))
    T1 = {"body": (8, 2, 1, 54, 80), "fuse": (12, 3, 1, 52, 35),
          "leg_back": (-6, -1, 0, 0, 0), "leg_front": (6, 1, 0, 0, 0)}
    deb = Layer(w, h)
    _scatter_debris(deb, 4102, 6, g, 0.2, 2, y0=92, y1=103)
    out[("death", 1)] = [_tf_layer(p1[k], *T1[k]) if k in T1 else p1[k] for k in order] + [deb]

    # 2：球壳从中缝裂开，内胆初露
    pb = render_parts(base({"rock": 0.0, "glow": 0.18, "eye": 0.12, "spark": 0.0,
                            "damage": 3, "rag": 0}))
    body = pb["body"]
    # 中缝锯齿分割：上半球（眼+眉+顶壳）与下半球（警示带+底座）
    cut_top = [(-4, -4), (116, -4), (116, 63), (101, 66), (88, 64), (77, 68), (66, 65),
               (55, 69), (44, 66), (33, 70), (21, 67), (10, 69), (-4, 65)]
    top_mask = _poly_mask(w, h, cut_top)
    shell_top = _mask_layer(body, top_mask)
    shell_bottom = _mask_layer(body, top_mask, invert=True)

    def split_frame(lay, core_c, top_tf, bot_tf, fuse_tf, leg_back_tf=None, leg_front_tf=None,
                    seed=0, n_deb=8, embers=3, rag_tf=None, fuse_only=None):
        core = Layer(w, h)
        _draw_bomb_core(core, core_c[0], core_c[1], core_c[2], 0.16, g)
        # 残骸层顺序：腿 -> 布 -> 内胆 -> 下壳 -> 上壳 -> 引信
        if leg_back_tf:
            lay.composite(_tf_layer(pb["leg_back"], *leg_back_tf))
        else:
            lay.composite(pb["leg_back"])
        if leg_front_tf:
            lay.composite(_tf_layer(pb["leg_front"], *leg_front_tf))
        else:
            lay.composite(pb["leg_front"])
        if rag_tf:
            lay.composite(_tf_layer(pb["rag"], *rag_tf))
        else:
            lay.composite(pb["rag"])
        lay.composite(core)
        lay.composite(_tf_layer(shell_bottom, *bot_tf))
        lay.composite(_tf_layer(shell_top, *top_tf))
        if fuse_only is not None:
            lay.im.alpha_composite(fuse_only.im)
        elif fuse_tf:
            lay.composite(_tf_layer(pb["fuse"], *fuse_tf))
        _scatter_debris(lay, seed, n_deb, g, 0.18, embers, y0=92, y1=103)

    # 2 裂开，尚未完全散架
    lay2 = Layer(w, h)
    # 内胆放中间偏下，上半壳向右上错开，下半壳向左下沉
    split_frame(lay2, (53, 73, 20.5), (7, 4, -4, 54, 64), (-6, -4, 5, 54, 80),
                None, leg_back_tf=None, leg_front_tf=None, seed=4103, n_deb=8, embers=3,
                fuse_only=None)
    # 引信单独飞起一点（先画在右上）
    fuse_fly = _rot_crop(pb["fuse"], 24)
    _stamp(lay2, fuse_fly, 66, 6)
    out[("death", 2)] = lay2

    # 3：彻底裂开，上半壳掀飞，底座倒扣，内胆暴露
    lay3 = Layer(w, h)
    split_frame(lay3, (48, 78, 20.0), (16, 22, -5, 54, 64), (-8, -8, 10, 54, 80),
                None,
                leg_back_tf=(16, 2, 3, 40, 87), leg_front_tf=(-12, -1, 2, 57, 87),
                seed=4104, n_deb=10, embers=3,
                rag_tf=(0, 0, 2, 0, 0))
    _stamp(lay3, _rot_crop(pb["fuse"], 55), 74, 14)
    out[("death", 3)] = lay3

    # 4：残骸定型：内胆骨架居中，上壳（带暗眼）滚落右侧，下半壳/警示带翻倒左下
    lay4 = Layer(w, h)
    # 腿已脱落横倒
    _stamp(lay4, _rot_crop(pb["leg_back"], 78), 28, 82)
    _stamp(lay4, _rot_crop(pb["leg_front"], -68), 56, 82)
    _stamp(lay4, _rot_crop(pb["rag"], 20), 3, 86)
    core4 = Layer(w, h)
    _draw_bomb_core(core4, 46, 82, 19.0, 0.15, g)
    lay4.composite(core4)
    # 下半壳（警示带）倒扣左下
    _stamp(lay4, _rot_crop(shell_bottom, 146), 4, 88)
    # 上半壳（眼睛熄灭）右倒
    _stamp(lay4, _rot_crop(shell_top, 62), 52, 50)
    # 引信管掉在右下
    _stamp(lay4, _rot_crop(pb["fuse"], 96), 72, 92)
    _scatter_debris(lay4, 4105, 12, g, 0.15, 4, y0=90, y1=104)
    out[("death", 4)] = lay4

    # 5：再沉降一层，余烬更暗（末帧统一淡出）
    lay5 = Layer(w, h)
    _stamp(lay5, _rot_crop(pb["leg_back"], 78), 29, 83)
    _stamp(lay5, _rot_crop(pb["leg_front"], -68), 57, 83)
    _stamp(lay5, _rot_crop(pb["rag"], 20), 4, 87)
    core5 = Layer(w, h)
    _draw_bomb_core(core5, 47, 83, 19.0, 0.13, g)
    lay5.composite(core5)
    _stamp(lay5, _rot_crop(shell_bottom, 146), 5, 89)
    _stamp(lay5, _rot_crop(shell_top, 62), 53, 51)
    _stamp(lay5, _rot_crop(pb["fuse"], 96), 73, 93)
    _scatter_debris(lay5, 4106, 15, g, 0.13, 3, y0=92, y1=104)
    out[("death", 5)] = lay5
    return out


# ── 铁骸巨像（BOSS） ───────────────────────────────────────────────────
GLOW_BOSS = KINDS["boss_robot"]["glow"]


def draw_boss_leg(p: Layer, hip_x, hip_y, thigh, shin, foot, lift, body_xf,
                  front=True, g=GLOW_BOSS, lv=1.0):
    """巨像重腿：巨型髋球、层叠象牙腿甲、暗钢活塞、宽大铁靴。"""
    hx, hy = xf_pt(body_xf, hip_x, hip_y)
    hy -= lift
    xf1 = limb_xf(hx, hy, thigh)
    # 巨大髋关节
    plate_ell(p, 0, 0, 9.6, 9.0, xf1, P_STEEL_D, hi=2, lo=2)
    plate_ell(p, -0.8, -0.8, 5.2, 5.2, xf1, P_BRASS, hi=1, lo=2)
    plate_ell(p, -1.0, -1.0, 2.4, 2.4, xf1, P_STEEL_DDD, outline=False, hi=1, lo=1, deep=False)
    for ang in (25, 115, 205, 295):
        a = math.radians(ang)
        rivet(p, round(7.0 * math.cos(a)), round(6.8 * math.sin(a)), xf1, "brass")
    # 大腿（局部 y=0..18）
    p.rect(-5.5, 1, 5.5, 18, STEEL_DD, xf1)
    p.line([(-3.2, 2), (-3.2, 17)], STEEL_D, 1, xf1)
    p.rect(5.5, 3, 8.5, 16, STEEL_D, xf1)
    p.line([(7.0, 4), (7.0, 15)], STEEL_L, 1, xf1)
    plate(p, [(5.0, 5), (8.8, 5), (8.8, 8.5), (5.0, 8.5)], xf1, P_BRASS,
          outline=True, hi=1, lo=1, deep=False)
    plate(p, [(5.0, 12), (8.8, 12), (8.8, 15.5), (5.0, 15.5)], xf1, P_BRASS,
          outline=True, hi=1, lo=1, deep=False)
    # 大腿象牙重甲
    cols = P_IVORY_HI if front else P_IVORY
    plate(p, [(-11, 2), (0, 0), (9, 2), (11, 7), (9, 14), (5, 18), (-4, 18), (-10, 14), (-12, 7)],
          xf1, cols, hi=2, lo=2)
    plate(p, [(-8, 5), (2, 3), (7, 6), (6, 12), (3, 15), (-4, 15), (-8, 11)], xf1, P_IVORY,
          outline=True, hi=1, lo=2)
    plate(p, [(-11, 10), (9, 9), (9, 12.5), (-10, 13.5)], xf1, P_BRASS, outline=False,
          hi=1, lo=1, deep=False)
    chip(p, [(-5, 6), (-1, 5), (0, 9), (-4, 10)], xf1, under=STEEL_D)
    chip(p, [(4, 14), (8, 13), (8, 16), (5, 17)], xf1, under=BRASS_D)
    scratch(p, [(-7, 4), (-3, 3)], xf1, IVORY_HI)
    scratch(p, [(0, 13), (5, 12)], xf1, IVORY_D)
    rivets(p, [(-7, 7), (3, 5), (-2, 14), (6, 8)], xf1)
    if not front:
        p.poly([(-11, 7), (11, 6), (9, 14), (5, 18), (-4, 18), (-10, 14)], STEEL_DD, xf1)
        p.line([(-8, 4), (-2, 2)], IVORY, 1, xf1)
    # 膝关节
    kx, ky = xf_pt(xf1, 0, 18)
    xf2 = limb_xf(kx, ky, shin)
    plate_ell(p, 0, 0, 8.2, 8.0, xf2, P_STEEL_D, hi=2, lo=2)
    plate_ell(p, -0.8, -0.8, 4.4, 4.4, xf2, P_BRASS, hi=1, lo=2)
    plate_ell(p, -1.0, -1.0, 1.8, 1.8, xf2, P_STEEL_DDD, outline=False, hi=1, lo=1, deep=False)
    rivet(p, 0, 0, xf2, "brass")
    # 尖膝甲（朝前右）
    plate(p, [(1, -6), (8, -3), (12, 2), (10, 7), (4, 8), (0, 3)], xf2, P_IVORY_HI, hi=1, lo=2)
    plate(p, [(6, 1), (11, 2), (10, 6), (6, 7)], xf2, P_BRASS, outline=True, hi=1, lo=1, deep=False)
    # 后膝刺
    plate(p, [(-3, -3), (-10, -5), (-8, 1), (-3, 3)], xf2, P_STEEL_D, hi=1, lo=1, deep=False)
    # 小腿（y=0..18）
    p.rect(-4.5, 0, 4.5, 18, STEEL_DD, xf2)
    p.line([(-2.4, 1), (-2.4, 17)], STEEL_D, 1, xf2)
    p.rect(-8.5, 4, -4.5, 15, STEEL_D, xf2)
    p.line([(-7.2, 5), (-7.2, 14)], STEEL_L, 1, xf2)
    plate(p, [(-6.8, 6), (-4.6, 6), (-4.6, 9), (-6.8, 9)], xf2, P_BRASS, outline=True, hi=1, lo=1, deep=False)
    plate(p, [(-6.8, 12), (-4.6, 12), (-4.6, 15), (-6.8, 15)], xf2, P_BRASS, outline=True, hi=1, lo=1, deep=False)
    # 小腿象牙胫甲
    plate(p, [(-9.5, 1), (2, 0), (9.5, 2), (11, 8), (8.5, 15), (4, 18), (-4, 18), (-9, 14), (-11, 8)],
          xf2, cols, hi=2, lo=2)
    plate(p, [(-6.5, 4), (2, 3), (7.5, 5), (8, 11), (5, 15), (0, 16), (-5, 13), (-7, 8)], xf2, P_IVORY,
          outline=True, hi=1, lo=2)
    plate(p, [(-8.5, 8), (8, 7), (8, 10.5), (-8.5, 11.5)], xf2, P_BRASS, outline=False,
          hi=1, lo=1, deep=False)
    # 胫甲红色能量槽（与炉心呼应）
    oc, mc, bc, cc = glow_palette(g, lv * 0.9)
    p.line([(1.5, 11), (3.0, 15.5)], oc, 1, xf2)
    p.dot(1.8, 12.0, mc, xf2)
    p.dot(2.6, 14.5, bc, xf2)
    chip(p, [(-4, 4.5), (0, 4), (1, 7.5), (-3, 8.5)], xf2, under=STEEL_D)
    chip(p, [(4, 13), (7.5, 12), (7.2, 15), (4.5, 16.5)], xf2, under=STEEL_D)
    scratch(p, [(-6, 3), (-2, 2)], xf2, IVORY_HI)
    scratch(p, [(-1, 13), (3, 12)], xf2, IVORY_D)
    rivets(p, [(-7, 6), (3, 4), (-3, 13), (5, 8.5)], xf2)
    if not front:
        p.poly([(-9.5, 8), (10.5, 7), (8.5, 15), (4, 18), (-4, 18), (-9, 14)], STEEL_DD, xf2)
        p.line([(-6, 4), (1, 2.5)], IVORY, 1, xf2)
    # 脚踝 + 巨靴（局部 y=0..10）
    ax, ay = xf_pt(xf2, 0, 18)
    xf3 = limb_xf(ax, ay, foot)
    plate_ell(p, 0, 0.8, 6.2, 5.4, xf3, P_STEEL_D, hi=1, lo=2)
    plate(p, [(-8, 2), (4, 0), (13, 2), (19, 4.5), (20, 7.5), (16, 10), (4, 10.5), (-5, 10),
              (-9, 7)], xf3, cols, hi=2, lo=2)
    plate(p, [(-7, 7), (19, 6.5), (19, 9.5), (16, 11), (4, 11.5), (-5, 11), (-9, 8.5)], xf3,
          P_STEEL_D, outline=True, hi=1, lo=2, deep=False)
    plate(p, [(11, 3), (19, 5), (19.5, 8), (12, 8.5)], xf3, P_BRASS, outline=True, hi=2, lo=2, deep=False)
    plate(p, [(-8, 2), (-15, 1), (-17, 4), (-13, 7), (-8, 6)], xf3, P_STEEL_D, hi=1, lo=1, deep=False)
    plate(p, [(-1, 2), (8, 1.5), (10, 5), (1, 6)], xf3, P_IVORY, outline=True, hi=1, lo=1, deep=False)
    rivets(p, [(-4, 4), (4, 4), (8, 7), (14, 6)], xf3)
    chip(p, [(5, 7), (10, 6.5), (10, 9), (6, 9.8)], xf3, under=STEEL_D)
    scratch(p, [(0, 3), (5, 2)], xf3, IVORY_HI)
    for x, y in ((2, 8), (6, 9), (-2, 9), (14, 8)):
        p.dot(x, y, SAND, xf3)
    p.dot(16, 8.5, SAND_D, xf3)


def draw_sun_disc(p: Layer, cx, cy, xf, lv, g=GLOW_BOSS):
    """胸口猩红日轮炉心：12 齿铜太阳环 + 暗钢内环 + 多层能量核心。"""
    oc, mc, bc, cc = glow_palette(g, lv)
    # 12 齿铜太阳环（外圈星形齿轮）
    ray_pts = []
    for i in range(48):
        ang = 2 * math.pi * i / 48 - math.pi / 2
        if i % 4 == 0:
            rr = 25.2
        elif i % 4 == 1:
            rr = 23.4
        elif i % 4 == 2:
            rr = 21.6
        else:
            rr = 22.2
        ray_pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    plate(p, ray_pts, xf, P_BRASS, hi=2, lo=2)
    # 太阳环内圈凹槽
    plate_ell(p, cx, cy, 21.0, 21.0, xf, P_STEEL_D, hi=2, lo=2)
    plate_ell(p, cx, cy, 19.2, 19.2, xf, P_BRASS, hi=1, lo=2)
    # 炉膛暗槽
    plate_ell(p, cx, cy, 17.6, 17.6, xf, P_STEEL_DDD, hi=1, lo=2)
    # 日轮环铜钉（8 颗）
    for ang in range(0, 360, 45):
        a = math.radians(ang + 22.5)
        rivet(p, round(cx + 20.2 * math.cos(a)), round(cy + 20.2 * math.sin(a)), xf, "brass", big=True)
    # 能量层：亮度与白芯半径随 level 明显变化（1.0 暗红 -> 2.4 炽白过载）
    k = max(0.0, min(1.0, (lv - 0.6) / 1.8))
    outer_r = 16.3 + 0.7 * k
    mid_r = 13.8 + 0.7 * k
    bright_r = 6.6 + 4.6 * k
    core_r = 1.7 + 2.9 * k
    mid_col = mix(oc, mc, 0.35 + 0.65 * k)
    p.ell(cx, cy, outer_r, outer_r, oc, xf)
    p.ell(cx, cy, mid_r, mid_r, mid_col, xf)
    p.ell(cx, cy, mid_r - 0.8, mid_r - 0.8, mc, xf)
    p.ell(cx - 0.4, cy - 0.4, bright_r, bright_r, bc, xf)
    p.ell(cx - 0.6, cy - 0.6, core_r, core_r, cc, xf)
    p.ell(cx - 0.8, cy - 0.8, core_r * 0.62, core_r * 0.62, WHITE_HOT, xf)
    # 内圈日芒（12 道亮纹）
    for i in range(12):
        a = math.radians(i * 30 + 15)
        r0, r1 = core_r + 1.2, outer_r - 1.0
        col = bc if i % 2 == 0 else mc
        p.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a)),
                (cx + r1 * math.cos(a), cy + r1 * math.sin(a))], col, 1, xf)
    if lv > 1.45:
        for i in range(12):
            a = math.radians(i * 30 + 15)
            r0, r1 = bright_r * 0.8, outer_r - 0.4
            p.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a)),
                    (cx + r1 * math.cos(a), cy + r1 * math.sin(a))], cc, 1, xf)
    # 高光反光
    for dx, dy in ((-7, -8), (-6, -8), (-5, -9), (-8, -6), (-8, -5), (-9, -4), (-3, -9)):
        if (dx * dx + dy * dy) < (bright_r + 2.5) * (bright_r + 2.5):
            p.dot(cx + dx, cy + dy, WHITE_HOT, xf)
    p.dot(cx + 8, cy + 8, mc, xf)
    if lv > 1.85:
        # 过载：亮环外溢到铜环内侧，日芒穿透铜环
        for i in range(12):
            a = math.radians(i * 30 + 15)
            p.dot(cx + 18.2 * math.cos(a), cy + 18.2 * math.sin(a), bc, xf)
            p.line([(cx + 18.8 * math.cos(a), cy + 18.8 * math.sin(a)),
                    (cx + 23.2 * math.cos(a), cy + 23.2 * math.sin(a))], bc, 1, xf)
        p.dots([(cx - 12, cy - 11), (cx - 11, cy - 13), (cx + 11, cy + 12), (cx + 13, cy + 10)], WHITE_HOT, xf)


def pose_boss(**kw):
    d = {
        "bob": 0, "lean": 1.0, "head_tilt": 0.0, "head_dx": 0, "head_dy": 0, "cape": 0,
        "glow": 1.0, "eye": 1.0,
        "leg_back": (-14, -4, 0, 0), "leg_front": (14, 6, 0, 0),
        "hand_l": (29, 107), "hammer_deg": -18.0, "hammer_bend": 1,
        "recoil": 0, "cannon_deg": 0.0, "cannon_dy": 0, "flash": 0.0,
        "damage": 0,
    }
    d.update(kw)
    return d


def _boss_parts(pose):
    w, h = 144, 144
    g = GLOW_BOSS
    lv = pose["glow"]
    eye_lv = pose["eye"]
    bob = pose["bob"]
    lean = pose["lean"]
    damage = pose.get("damage", 0)
    body_xf = xf_mul(xf_rot(lean, 72, 112), xf_trans(0, bob))
    parts = []

    # 1) 背后破红披风
    cape = Layer(w, h)
    sw = pose.get("cape", 0)
    cloth(cape, [(47, 61), (38, 64), (29 + sw, 68), (20 + sw, 76), (15 + sw, 88),
                 (12 + sw, 101), (8 + sw, 114), (14 + sw, 110), (11 + sw, 125),
                 (19 + sw, 119), (21 + sw, 131), (27 + sw, 120), (33 + sw, 125),
                 (36 + sw, 109), (42 + sw, 95), (48, 80), (51, 68)],
          body_xf, P_RED, folds=[[(42, 70), (25 + sw, 95)], [(45, 82), (32 + sw, 115)],
                                 [(35, 73), (18 + sw, 102)]])
    cloth(cape, [(47, 72), (42, 82), (38 + sw, 96), (32 + sw, 113), (37 + sw, 118),
                 (43 + sw, 104), (49 + sw, 108), (51 + sw, 91), (54, 78)],
          body_xf, (RED_D, RED, RED_DD, (62, 21, 32, 255)),
          folds=[[(46, 82), (39 + sw, 101)]])
    # 披风铜扣
    plate(cape, [(44, 59), (52, 60), (52, 67), (44, 66)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(cape, 48, 63, body_xf, "brass", big=True)
    parts.append(("cape", cape))

    # 2) 左臂（巨锤臂）与巨锤
    arm = Layer(w, h)
    sh = xf_pt(body_xf, 33, 77)
    ht = xf_pt(body_xf, pose["hand_l"][0], pose["hand_l"][1])
    elbow, hand, a1, a2 = _ik2(sh, ht, 18.0, 17.0, pose.get("hammer_bend", 1))
    # 肩球
    plate_ell(arm, sh[0], sh[1], 9.0, 8.6, ID_XF, P_STEEL_D, hi=2, lo=2)
    plate_ell(arm, sh[0] - 0.8, sh[1] - 0.8, 4.6, 4.6, ID_XF, P_BRASS, hi=1, lo=2)
    # 上臂
    xf_ua = limb_xf(sh[0], sh[1], a1)
    p_ua = arm
    plate_ell(p_ua, 0, 0, 7.8, 7.6, xf_ua, P_STEEL_D, hi=1, lo=2)
    p_ua.rect(-4.2, 0, 4.2, 17, STEEL_DD, xf_ua)
    p_ua.line([(-2.0, 2), (-2.0, 16)], STEEL_D, 1, xf_ua)
    plate(p_ua, [(-8, 2), (1, 0), (8, 2), (9, 8), (6, 15), (2, 17), (-3, 16), (-8, 11), (-9, 6)],
          xf_ua, P_IVORY_HI, hi=2, lo=2)
    plate(p_ua, [(-7, 7), (8, 6), (8, 9), (-7, 10)], xf_ua, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    rivets(p_ua, [(-5, 4), (3, 3), (-2, 13), (4, 11)], xf_ua)
    chip(p_ua, [(-2, 4), (2, 3.5), (2.5, 6.5), (-1, 7.5)], xf_ua, under=STEEL_D)
    # 肘
    plate_ell(p_ua, elbow[0], elbow[1], 7.6, 7.4, ID_XF, P_STEEL_D, hi=2, lo=2)
    plate_ell(p_ua, elbow[0] - 0.6, elbow[1] - 0.6, 4.0, 4.0, ID_XF, P_BRASS, hi=1, lo=2)
    rivet(p_ua, round(elbow[0]), round(elbow[1]), ID_XF, "brass")
    # 前臂
    xf_fa = limb_xf(elbow[0], elbow[1], a2)
    p_ua.rect(-4.0, 0, 4.0, 15, STEEL_DD, xf_fa)
    p_ua.line([(-2.0, 1), (-2.0, 14)], STEEL_D, 1, xf_fa)
    plate(p_ua, [(-8, 1), (1, 0), (8, 2), (8.5, 8), (5, 14), (1, 15.5), (-3.5, 14), (-8, 9), (-8.5, 5)],
          xf_fa, P_IVORY_HI, hi=2, lo=2)
    plate(p_ua, [(-7, 5), (8, 4), (8, 7.5), (-7, 8.5)], xf_fa, P_BRASS, outline=False, hi=1, lo=1, deep=False)
    chip(p_ua, [(1, 8), (4.5, 7.5), (5, 10.5), (1.8, 11.5)], xf_fa, under=STEEL_D)
    rivets(p_ua, [(-4, 3), (3, 2), (-2, 12)], xf_fa)
    plate_ell(p_ua, hand[0], hand[1], 6.2, 5.8, ID_XF, P_STEEL_D, hi=1, lo=2)
    plate_ell(p_ua, hand[0] - 0.6, hand[1] - 0.6, 3.0, 2.8, ID_XF, P_BRASS, hi=1, lo=1, deep=False)
    rivet(p_ua, round(hand[0]), round(hand[1]), ID_XF, "brass", big=True)
    parts.append(("hammer_arm", arm))

    # 双腿（在躯干后）
    for name, hip_x, lp, front in (("leg_back", 54, pose["leg_back"], False),
                                   ("leg_front", 80, pose["leg_front"], True)):
        lay = Layer(w, h)
        thigh, shin, foot, lift = lp
        draw_boss_leg(lay, hip_x, 93, thigh, shin, foot, lift, body_xf, front, g, lv)
        parts.append((name, lay))

    # 巨锤（在腿前、躯干后）
    hammer = Layer(w, h)
    hxf = limb_xf(hand[0], hand[1], pose["hammer_deg"])
    # 锤柄：从手上方到锤头
    plate(hammer, [(-3.5, -11), (3.5, -11), (3.5, 15), (-3.5, 15)], hxf, P_STEEL_D,
          outline=True, hi=1, lo=2)
    hammer.line([(-1.8, -9), (-1.8, 13)], STEEL_L, 1, hxf)
    hammer.line([(1.5, -9), (1.5, 13)], STEEL_DD, 1, hxf)
    for wy in (-7, 0, 7):
        plate(hammer, [(-4.4, wy), (4.4, wy), (4.4, wy + 3.2), (-4.4, wy + 3.2)], hxf, P_BRASS,
              outline=True, hi=1, lo=2, deep=False)
    # 锤头：巨型古战锤（暗钢中脊 + 象牙面 + 铜包角 + 红色能量槽）
    plate(hammer, [(-15, 10), (12, 9), (16, 13), (16, 22), (12, 27), (-14, 27), (-17, 22), (-17, 15)],
          hxf, P_STEEL_D, hi=2, lo=2)
    plate(hammer, [(-13, 12), (10, 11), (13, 14), (13, 20), (10, 23), (-12, 23), (-14, 20), (-14, 15)],
          hxf, P_IVORY_HI, hi=2, lo=2)
    plate(hammer, [(-15, 10), (-10, 9), (-10, 26), (-15, 25)], hxf, P_BRASS, hi=2, lo=2)
    plate(hammer, [(10, 10), (15, 11), (15, 24), (10, 26)], hxf, P_BRASS, hi=2, lo=2)
    plate(hammer, [(-15, 16), (-10, 16), (-10, 21), (-15, 21)], hxf, P_BRASS, outline=False,
          hi=0, lo=1, deep=False)
    plate(hammer, [(10, 16), (15, 16), (15, 21), (10, 21)], hxf, P_BRASS, outline=False,
          hi=0, lo=1, deep=False)
    plate(hammer, [(-9, 15), (8, 14), (8, 19), (-8, 20)], hxf, P_BRASS, outline=True,
          hi=1, lo=2, deep=False)
    oc, mc, bc, cc = glow_palette(g, lv)
    hammer.line([(-5, 17.5), (5, 17.2)], oc, 1, hxf)
    hammer.dots([(-2, 17), (0, 17), (2, 17)], mc, hxf)
    hammer.dot(0, 17.3, bc, hxf)
    rivets(hammer, [(-7, 13), (4, 12.5), (-6, 21), (5, 21.5)], hxf)
    chip(hammer, [(-5, 20), (-1, 19.5), (0, 23), (-4, 24)], hxf, under=STEEL_D)
    chip(hammer, [(5, 13), (9, 14), (8, 16), (5, 15.5)], hxf, under=STEEL_D)
    scratch(hammer, [(-11, 17), (-8, 16)], hxf, IVORY_HI)
    # 锤柄红布缠带（短，避免甩出画布）
    plate(hammer, [(0.5, 2), (4.6, 2), (4.6, 6.5), (0.5, 6.5)], hxf, P_RED,
          outline=True, hi=1, lo=1, deep=False)
    parts.append(("hammer", hammer))

    # 3) 躯干
    torso = Layer(w, h)
    # 暗钢底躯干
    plate(torso, [(41, 64), (51, 55), (57, 51), (87, 51), (93, 55), (103, 64),
                  (107, 82), (103, 101), (94, 113), (52, 113), (42, 102), (37, 84)],
          body_xf, P_STEEL_D, hi=2, lo=2)
    # 腹部叠甲（暗钢）
    for yy in (98, 103, 108):
        plate(torso, [(47, yy), (97, yy - 1), (98, yy + 4), (49, yy + 5)], body_xf, P_STEEL_D,
              hi=1, lo=1, deep=False)
        rivets(torso, [(54, yy + 2), (72, yy + 1), (90, yy + 2)], body_xf)
    # 左右胸甲（象牙）
    plate(torso, [(42, 65), (52, 57), (67, 58), (67, 68), (62, 76), (45, 78), (40, 71)],
          body_xf, P_IVORY_HI, hi=2, lo=2)
    plate(torso, [(42, 79), (61, 79), (63, 96), (55, 105), (45, 100), (40, 89)],
          body_xf, P_IVORY, hi=2, lo=2)
    plate(torso, [(91, 58), (101, 65), (105, 79), (99, 83), (82, 77), (80, 66), (83, 58)],
          body_xf, P_IVORY_HI, hi=2, lo=2)
    plate(torso, [(82, 81), (99, 84), (101, 96), (94, 104), (82, 99), (80, 89)],
          body_xf, P_IVORY, hi=2, lo=2)
    # 胸甲铜领/肩缘
    plate(torso, [(54, 57), (62, 50), (86, 50), (94, 57), (92, 62), (84, 56), (64, 56), (55, 62)],
          body_xf, P_BRASS, hi=2, lo=2)
    # 胸甲内的能量导管（红）
    oc, mc, bc, cc = glow_palette(g, lv)
    torso.line([(50, 64), (55, 61), (60, 61)], oc, 1, body_xf)
    torso.line([(92, 62), (87, 60), (84, 60)], oc, 1, body_xf)
    torso.dots([(54, 62), (88, 61)], mc, body_xf)
    # 胸甲剥漆/裂纹/划痕/铆钉
    chip(torso, [(45, 69), (50, 67), (52, 72), (47, 74)], body_xf, under=STEEL_D)
    chip(torso, [(92, 68), (98, 67), (99, 72), (94, 74)], body_xf, under=BRASS_D)
    chip(torso, [(46, 88), (50, 87), (51, 92), (47, 93)], body_xf, under=STEEL_D)
    chip(torso, [(90, 90), (96, 88), (97, 93), (92, 95)], body_xf, under=STEEL_D)
    scratch(torso, [(44, 72), (50, 68)], body_xf, IVORY_HI)
    scratch(torso, [(54, 62), (60, 59)], body_xf, IVORY_HI)
    scratch(torso, [(86, 64), (92, 66)], body_xf, IVORY_HI)
    scratch(torso, [(46, 83), (52, 81)], body_xf, IVORY_D)
    scratch(torso, [(88, 82), (94, 84)], body_xf, IVORY_D)
    scratch(torso, [(88, 98), (92, 100)], body_xf, IVORY_D)
    rivets(torso, [(45, 66), (52, 61), (60, 60), (86, 60), (94, 64), (98, 73),
                   (43, 84), (97, 88), (50, 100), (91, 101)], body_xf, "brass", big=True)
    rivets(torso, [(48, 73), (56, 75), (86, 74), (93, 78), (48, 96), (89, 95)], body_xf)
    for x, y in ((46, 102), (52, 106), (64, 110), (82, 110), (94, 105), (99, 99)):
        torso.dot(x, y, SAND, body_xf)
    # 胸腹巨型猩红日轮炉心
    draw_sun_disc(torso, 72, 81, body_xf, lv, g)
    # 腰部暗钢带 + 铜扣
    plate(torso, [(45, 105), (99, 104), (99, 111), (46, 112)], body_xf, P_STEEL_D, hi=2, lo=2)
    plate(torso, [(61, 105), (83, 104), (84, 111), (62, 112)], body_xf, P_BRASS, hi=2, lo=2)
    plate(torso, [(67, 106), (77, 106), (77, 111), (67, 111)], body_xf, P_STEEL_D, hi=1, lo=1, deep=False)
    rivet(torso, 70, 108, body_xf, "brass", big=True)
    rivet(torso, 75, 108, body_xf, "brass", big=True)
    rivets(torso, [(50, 108), (94, 107), (58, 108), (88, 108)], body_xf)
    # 胯部侧裙甲
    plate(torso, [(40, 104), (53, 105), (55, 116), (49, 124), (41, 118), (38, 110)],
          body_xf, P_STEEL_D, hi=1, lo=2)
    plate(torso, [(42, 106), (51, 107), (52, 115), (48, 120), (43, 115), (41, 110)],
          body_xf, P_IVORY_HI, hi=1, lo=2)
    rivets(torso, [(45, 110), (49, 112)], body_xf)
    chip(torso, [(44, 114), (48, 114), (48, 118), (45, 119)], body_xf, under=STEEL_D)
    plate(torso, [(92, 105), (103, 104), (106, 112), (101, 121), (91, 117), (89, 109)],
          body_xf, P_STEEL_D, hi=1, lo=2)
    plate(torso, [(93, 107), (101, 106), (103, 112), (99, 118), (92, 115), (90, 110)],
          body_xf, P_IVORY, hi=1, lo=2)
    rivets(torso, [(95, 110), (99, 113)], body_xf)
    # 腰前红布战裙
    cloth(torso, [(60, 109), (72, 110), (72, 120), (69, 130), (65, 126), (62, 134),
                  (57, 125), (55, 128), (56, 116)],
          body_xf, P_RED, folds=[[(64, 113), (61, 125)], [(69, 114), (67, 125)]])
    plate(torso, [(61, 109), (72, 109), (72, 114), (62, 114)], body_xf, P_BRASS, hi=1, lo=1, deep=False)
    rivet(torso, 66, 111, body_xf)
    if damage >= 1:
        torso.line([(56, 58), (60, 64), (57, 69)], INK_SOFT, 1, body_xf)
        torso.line([(92, 86), (88, 91), (92, 96)], INK_SOFT, 1, body_xf)
    if damage >= 2:
        torso.line([(48, 79), (52, 85), (49, 91)], INK_SOFT, 1, body_xf)
        torso.line([(84, 62), (88, 67), (86, 72)], INK_SOFT, 1, body_xf)
    parts.append(("torso", torso))

    # 4) 右臂巨炮（置于右肩甲前，长炮管伸出肩外，轮廓一眼可辨）
    cannon = Layer(w, h)
    rec = pose["recoil"]
    cxf = xf_mul(body_xf, xf_mul(xf_trans(-rec, pose.get("cannon_dy", 0)),
                                 xf_rot(pose.get("cannon_deg", 0.0), 104, 92)))
    # 肩球/上臂
    plate_ell(cannon, 100, 90, 8.8, 8.4, cxf, P_STEEL_D, hi=2, lo=2)
    plate_ell(cannon, 99.2, 89.2, 4.4, 4.4, cxf, P_BRASS, hi=1, lo=2)
    plate(cannon, [(94, 92), (101, 87), (109, 88), (113, 95), (111, 105), (104, 110),
                   (96, 106), (91, 98)], cxf, P_IVORY_HI, hi=2, lo=2)
    plate(cannon, [(96, 93), (101, 90), (107, 91), (110, 96), (108, 102), (103, 105),
                   (98, 102), (94, 97)], cxf, P_IVORY, outline=True, hi=1, lo=2)
    plate(cannon, [(93, 100), (106, 102), (102, 109), (95, 107)], cxf, P_STEEL_D,
          outline=True, hi=1, lo=2, deep=False)
    rivets(cannon, [(98, 92), (106, 92), (102, 101)], cxf)
    # 巨炮护壳（缩短到炮管根部，让炮管外露）
    plate(cannon, [(99, 89), (107, 81), (117, 79), (123, 82), (126, 88), (126, 99),
                   (121, 107), (113, 110), (103, 106), (97, 99)], cxf, P_STEEL_D, hi=2, lo=2)
    plate(cannon, [(101, 90), (108, 83), (116, 82), (121, 85), (123, 89), (123, 98),
                   (119, 104), (112, 106), (105, 102), (100, 96)], cxf, P_IVORY_HI, hi=2, lo=2)
    plate(cannon, [(103, 91), (109, 86), (115, 85), (119, 88), (121, 92), (121, 96),
                   (117, 100), (111, 101), (106, 97), (103, 93)], cxf, P_IVORY, outline=True,
          hi=1, lo=2)
    # 长炮管（暗钢重管，外露 x≈122..136）
    plate(cannon, [(121, 82), (131, 83), (135, 86), (136, 90), (136, 98), (133, 102),
                   (121, 103)], cxf, P_STEEL_D, hi=2, lo=2)
    plate(cannon, [(123, 84), (130, 85), (132, 88), (132, 97), (129, 100), (123, 100)],
          cxf, P_STEEL, outline=True, hi=1, lo=2, deep=False)
    # 炮口铜箍 + 加强环
    for bx0, bx1, by0, by1 in ((124, 127.5, 81.5, 103.5), (131, 135.5, 81, 103)):
        plate(cannon, [(bx0, by0), (bx1, by0 + 0.5), (bx1, by1 - 0.5), (bx0, by1)], cxf,
              P_BRASS, hi=2, lo=2)
        rivet(cannon, round((bx0 + bx1) / 2), round(by0 + 3), cxf)
        rivet(cannon, round((bx0 + bx1) / 2), round(by1 - 3), cxf)
    # 炮口暗膛（大而清晰）
    plate(cannon, [(131, 84.5), (135.5, 86.5), (135.5, 100.5), (131, 102)], cxf,
          P_STEEL_DDD, hi=1, lo=2, deep=False)
    cannon.poly([(133, 87), (136, 88.5), (136, 98), (133, 99), (131, 92.5)], INK, cxf)
    cannon.line([(133, 88), (134.5, 89)], glow_palette(g, lv * 0.6)[0], 1, cxf)
    # 炮身散热孔 + 铜钉
    for vy in (86, 92, 97):
        cannon.dot(127, vy, INK_SOFT, cxf)
        cannon.dot(129, vy, INK_SOFT, cxf)
    # 猩红能量线圈
    oc, mc, bc, cc = glow_palette(g, lv)
    cannon.line([(119, 82), (119, 91), (119, 101)], oc, 2, cxf)
    cannon.line([(119, 85), (119, 91), (119, 99)], mc, 1, cxf)
    cannon.dots([(119, 87), (119, 94), (122, 88), (123, 96)], bc, cxf)
    # 炮身剥漆/战损/沙尘
    chip(cannon, [(107, 84), (112, 83), (113, 87), (108, 88)], cxf, under=STEEL_D)
    chip(cannon, [(112, 96), (118, 95), (118, 99), (113, 100)], cxf, under=BRASS_D)
    chip(cannon, [(100, 93), (104, 92), (104, 96), (101, 97)], cxf, under=STEEL_D)
    chip(cannon, [(126, 87), (129, 88), (128, 91), (126, 90)], cxf, under=STEEL_D)
    scratch(cannon, [(105, 88), (109, 85)], cxf, IVORY_HI)
    scratch(cannon, [(113, 87), (118, 86)], cxf, IVORY_D)
    scratch(cannon, [(114, 99), (120, 98)], cxf, IVORY_D)
    rivets(cannon, [(106, 87), (111, 82), (117, 81), (122, 83), (104, 99), (116, 103), (129, 84)],
           cxf, "brass", big=True)
    for x, y in ((105, 104), (111, 105), (120, 101), (126, 101)):
        cannon.dot(x, y, SAND, cxf)
    # 炮下红布条
    cloth(cannon, [(102, 104), (109, 106), (108, 117), (105, 113), (101, 121), (98, 111)],
          cxf, P_RED, folds=[[(104, 107), (102, 116)]])
    # 炮口火焰
    fl = pose.get("flash", 0.0)
    if fl > 0:
        fo, fm, fb, fc = glow_palette(g, 1.85 + fl * 0.45)
        L = 3.5 + 3.2 * min(1.2, fl)
        cannon.poly([(136, 86), (136 + L * 0.4, 81), (136 + L * 0.68, 83),
                     (136 + L * 0.9, 88), (136 + L * 0.68, 92), (136 + L * 0.92, 98),
                     (136 + L * 0.54, 100), (136 + L * 0.36, 104), (136, 98)], fo, cxf)
        cannon.poly([(136, 88), (136 + L * 0.32, 84.5), (136 + L * 0.6, 86),
                     (136 + L * 0.76, 91), (136 + L * 0.54, 94), (136 + L * 0.64, 98),
                     (136 + L * 0.28, 97), (136, 95)], fm, cxf)
        cannon.poly([(136, 89.5), (136 + L * 0.28, 88), (136 + L * 0.48, 91),
                     (136 + L * 0.3, 94), (136, 95)], fb, cxf)
        cannon.ell(136 + L * 0.12, 91.5, 1.9, 2.3, fc, cxf)
        cannon.dots([(136 + L * 0.36, 79), (136 + L * 0.58, 78), (136 + L * 0.6, 103)], fm, cxf)
    parts.append(("cannon_arm", cannon))

    # 5) 双肩巨甲（在手臂之上）
    for side in ("left", "right"):
        pl = Layer(w, h)
        pxf = xf_mul(body_xf, xf_trans(4, 0)) if side == "left" else body_xf
        if side == "left":
            plate(pl, [(8, 63), (14, 49), (27, 41), (44, 43), (54, 51), (56, 68),
                       (48, 82), (30, 88), (14, 82), (6, 72)], pxf, P_STEEL_D, hi=2, lo=2)
            plate(pl, [(10, 63), (16, 50), (28, 43), (42, 45), (51, 51), (53, 65),
                       (46, 77), (31, 83), (17, 78), (9, 69)], pxf, P_IVORY_HI, hi=2, lo=2)
            plate(pl, [(15, 59), (21, 49), (33, 45), (43, 48), (47, 55), (44, 66),
                       (37, 74), (27, 76), (18, 70), (13, 64)], pxf, P_IVORY, hi=2, lo=2)
            # 上层叠甲与铜脊
            plate(pl, [(12, 60), (19, 48), (30, 43), (41, 45), (48, 50), (39, 48),
                       (28, 48), (20, 54), (14, 64)], pxf, P_IVORY_HI, hi=1, lo=1, deep=False)
            plate(pl, [(10, 59), (16, 47), (27, 40), (43, 42), (51, 49), (46, 49),
                       (38, 45), (28, 45), (19, 51), (12, 62)], pxf, P_BRASS, hi=1, lo=2)
            # 外缘肩刺
            plate(pl, [(9, 57), (3, 49), (6, 47), (13, 53), (15, 59)], pxf, P_BRASS,
                  hi=1, lo=2, deep=False)
            plate(pl, [(16, 75), (23, 80), (30, 83), (26, 87), (18, 84), (13, 79)],
                  pxf, P_STEEL_D, hi=1, lo=2, deep=False)
            # 铜圆徽
            plate_ell(pl, 38, 62, 6.8, 6.8, pxf, P_STEEL_D, hi=1, lo=2)
            plate_ell(pl, 38, 62, 4.6, 4.6, pxf, P_BRASS, hi=1, lo=2)
            rivet(pl, 38, 62, pxf, "brass", big=True)
            rivets(pl, [(18, 55), (27, 49), (46, 56), (42, 72), (24, 73), (16, 68)], pxf, "brass", big=True)
            chip(pl, [(22, 58), (27, 56), (28, 61), (24, 63)], pxf, under=STEEL_D)
            chip(pl, [(39, 70), (45, 68), (45, 73), (41, 76)], pxf, under=STEEL_D)
            chip(pl, [(14, 68), (18, 66), (19, 71), (16, 73)], pxf, under=BRASS_D)
            scratch(pl, [(20, 51), (27, 47)], pxf, IVORY_HI)
            scratch(pl, [(33, 53), (40, 52)], pxf, IVORY_HI)
            scratch(pl, [(27, 68), (33, 66)], pxf, IVORY_D)
            # 左肩天线（红点）
            plate(pl, [(23, 43), (27, 43), (25, 27), (22, 27)], pxf, P_STEEL_D,
                  hi=1, lo=1, deep=False)
            plate(pl, [(21, 37), (26, 37), (26, 40), (21, 40)], pxf, P_BRASS, hi=1, lo=1, deep=False)
            plate_ell(pl, 23.5, 25.2, 2.8, 2.8, pxf, P_STEEL_D)
            oc, mc, bc, cc = glow_palette(g, eye_lv)
            pl.ell(23.5, 25.2, 2.1, 2.1, oc, pxf)
            pl.ell(23.5, 25.2, 1.3, 1.3, mc, pxf)
            pl.dot(22.8, 24.5, WHITE_HOT, pxf)
            # 左肩下红布
            cloth(pl, [(14, 77), (21, 80), (22, 90), (18, 86), (14, 94), (11, 85), (10, 80)],
                  pxf, P_RED, folds=[[(16, 82), (15, 89)]])
        else:
            plate(pl, [(88, 53), (97, 43), (111, 40), (124, 45), (130, 54), (132, 68),
                       (127, 79), (117, 85), (103, 85), (92, 79), (86, 67)], pxf, P_STEEL_D,
                  hi=2, lo=2)
            plate(pl, [(90, 54), (98, 45), (111, 42), (123, 47), (128, 55), (130, 67),
                       (125, 77), (116, 82), (104, 82), (94, 76), (88, 66)], pxf,
                  P_IVORY_HI, hi=2, lo=2)
            plate(pl, [(95, 55), (102, 48), (112, 46), (122, 50), (126, 57), (126, 66),
                       (121, 73), (113, 76), (104, 76), (97, 71), (92, 63)], pxf,
                  P_IVORY, hi=2, lo=2)
            plate(pl, [(94, 52), (101, 43), (112, 40), (125, 45), (131, 53), (126, 52),
                       (121, 47), (111, 44), (102, 47), (96, 55)], pxf, P_BRASS, hi=1, lo=2)
            plate(pl, [(120, 43), (126, 32), (130, 33), (127, 46), (123, 48)], pxf,
                  P_BRASS, hi=1, lo=2, deep=False)
            plate(pl, [(114, 79), (121, 81), (117, 87), (108, 89), (102, 85), (109, 83)],
                  pxf, P_STEEL_D, hi=1, lo=2, deep=False)
            plate_ell(pl, 106, 63, 6.8, 6.8, pxf, P_STEEL_D, hi=1, lo=2)
            plate_ell(pl, 106, 63, 4.6, 4.6, pxf, P_BRASS, hi=1, lo=2)
            rivet(pl, 106, 63, pxf, "brass", big=True)
            rivets(pl, [(98, 55), (106, 48), (123, 55), (119, 73), (103, 72), (94, 65)],
                   pxf, "brass", big=True)
            chip(pl, [(113, 56), (118, 55), (119, 60), (114, 62)], pxf, under=STEEL_D)
            chip(pl, [(96, 69), (101, 68), (102, 73), (97, 75)], pxf, under=BRASS_D)
            chip(pl, [(120, 66), (124, 64), (125, 69), (121, 72)], pxf, under=STEEL_D)
            scratch(pl, [(101, 53), (108, 49)], pxf, IVORY_HI)
            scratch(pl, [(113, 52), (119, 53)], pxf, IVORY_HI)
            scratch(pl, [(106, 69), (113, 68)], pxf, IVORY_D)
            # 右肩天线（红点）
            plate(pl, [(111, 43), (115, 43), (117, 29), (114, 29)], pxf, P_STEEL_D,
                  hi=1, lo=1, deep=False)
            plate(pl, [(111, 38), (116, 38), (116, 41), (111, 41)], pxf, P_BRASS, hi=1, lo=1, deep=False)
            plate_ell(pl, 115.6, 27.4, 2.8, 2.8, pxf, P_STEEL_D)
            oc, mc, bc, cc = glow_palette(g, eye_lv)
            pl.ell(115.6, 27.4, 2.1, 2.1, oc, pxf)
            pl.ell(115.6, 27.4, 1.3, 1.3, mc, pxf)
            pl.dot(114.9, 26.7, WHITE_HOT, pxf)
            # 右肩下红布
            cloth(pl, [(125, 73), (130, 80), (130, 92), (127, 88), (123, 96), (120, 84), (119, 78)],
                  pxf, P_RED, folds=[[(125, 81), (125, 89)]])
        # 沙尘
        for x, y in ((18, 80), (28, 82), (46, 78)) if side == "left" else ((100, 79), (112, 81), (124, 78)):
            pl.dot(x, y, SAND, pxf)
        parts.append(("pauldron_" + side, pl))

    # 6) 骷髅面罩头 + 双角
    head = Layer(w, h)
    hxf = xf_chain(body_xf, xf_trans(pose.get("head_dx", 0), pose.get("head_dy", 0)),
                   xf_rot(pose.get("head_tilt", 0.0), 72, 58))
    oc, mc, bc, cc = glow_palette(g, eye_lv)
    # 双角（在头骨后面；角尖略压高，给 144 画布顶部留安全边距）
    horn_xf = xf_mul(hxf, xf_scale(1.0, 0.80, 72, 35))
    hxf_saved = hxf
    hxf = horn_xf
    left_horn = [(57, 31), (53, 23), (48, 15), (42, 9), (35, 5), (28, 4), (26, 6),
                 (32, 11), (37, 14), (41, 19), (45, 25), (49, 32), (55, 38)]
    plate(head, left_horn, hxf, P_IVORY_HI, hi=2, lo=2)
    plate(head, [(28, 4), (33, 5), (31, 9), (26, 7)], hxf, P_BRASS, hi=1, lo=2, deep=False)
    for ridge in ([(52, 23), (48, 28)], [(46, 15), (42, 21)], [(39, 9), (36, 15)],
                  [(34, 7), (32, 12)]):
        head.line(ridge, IVORY_D, 1, hxf)
    head.line([(56, 30), (51, 21), (45, 13), (38, 8)], IVORY_HI, 1, hxf)
    chip(head, [(40, 11), (44, 13), (42, 17), (38, 14)], hxf, under=STEEL_D)
    right_horn = [(84, 31), (88, 23), (93, 15), (99, 9), (106, 5), (113, 4), (118, 5),
                  (113, 9), (108, 12), (104, 17), (100, 23), (96, 30), (92, 37), (86, 38)]
    plate(head, right_horn, hxf, P_IVORY_HI, hi=2, lo=2)
    plate(head, [(113, 4), (118, 5), (117, 9), (112, 8)], hxf, P_BRASS, hi=1, lo=2, deep=False)
    for ridge in ([(88, 23), (92, 28)], [(94, 15), (97, 21)], [(101, 9), (103, 15)],
                  [(108, 6), (108, 11)]):
        head.line(ridge, IVORY_D, 1, hxf)
    head.line([(86, 30), (93, 20), (100, 12), (109, 7)], IVORY_HI, 1, hxf)
    chip(head, [(103, 10), (107, 9), (106, 13), (102, 14)], hxf, under=STEEL_D)
    hxf = hxf_saved
    # 颈/护喉
    plate(head, [(61, 55), (84, 55), (86, 64), (58, 64)], hxf, P_STEEL_D, hi=1, lo=2)
    plate(head, [(62, 58), (83, 58), (83, 62), (62, 62)], hxf, P_STEEL_DD, hi=1, lo=1, deep=False)
    # 头骨底
    plate(head, [(56, 36), (63, 28), (75, 25), (88, 28), (94, 36), (95, 44), (92, 50),
                 (91, 57), (86, 62), (77, 64), (72, 67), (64, 64), (57, 60), (53, 52),
                 (53, 42)], hxf, P_STEEL_D, hi=2, lo=2)
    # 颅顶
    plate(head, [(58, 36), (64, 29), (75, 26), (87, 29), (93, 36), (94, 43), (91, 47),
                 (86, 42), (82, 34), (75, 31), (65, 34), (59, 41), (55, 44), (54, 41)],
          hxf, P_IVORY_HI, hi=2, lo=2)
    # 面骨
    plate(head, [(55, 42), (61, 36), (72, 33), (82, 35), (90, 40), (93, 47), (90, 53),
                 (84, 55), (80, 57), (78, 63), (68, 63), (61, 58), (55, 51)],
          hxf, P_IVORY_HI, hi=2, lo=2)
    # 左右颧骨
    plate(head, [(55, 46), (61, 50), (65, 56), (60, 58), (55, 53)], hxf, P_IVORY_HI,
          hi=1, lo=1, deep=False)
    plate(head, [(82, 50), (90, 48), (91, 53), (86, 57), (81, 55)], hxf, P_IVORY,
          hi=1, lo=1, deep=False)
    # 眼窝（左暗右亮）
    plate(head, [(60, 41), (68, 39), (73, 43), (70, 48), (63, 48), (58, 45)], hxf,
          P_STEEL_DDD, hi=1, lo=2, deep=False)
    head.ell(66, 43.8, 4.6, 4.2, INK, hxf)
    left_oc, left_mc, _, _ = glow_palette(g, eye_lv * 0.45)
    head.ell(66.2, 44.2, 1.8, 1.5, left_oc, hxf)
    head.dot(65.7, 43.8, left_mc, hxf)
    plate(head, [(78, 40), (89, 39), (93, 43), (91, 49), (84, 51), (78, 47)], hxf,
          P_STEEL_DDD, hi=1, lo=2, deep=False)
    slit_eye(head, [(80, 42), (89, 41), (92, 45), (89, 49), (83, 49), (79, 46)], g, eye_lv, hxf)
    # 眉骨
    plate(head, [(76, 37), (88, 35), (94, 40), (92, 44), (86, 40), (78, 41)], hxf,
          P_IVORY_HI, hi=1, lo=1, deep=False)
    plate(head, [(79, 36), (88, 35), (93, 39), (90, 39), (86, 37), (79, 38)], hxf,
          P_BRASS, hi=1, lo=1, deep=False)
    # 鼻腔
    plate(head, [(71, 47), (78, 47), (76, 55), (72, 54)], hxf, INK_SOFT, hi=1, lo=1, deep=False)
    head.line([(72, 49), (74, 53)], INK, 1, hxf)
    # 上排牙齿 + 下颌
    plate(head, [(60, 57), (90, 55), (90, 63), (85, 66), (77, 67), (66, 64)], hxf,
          P_STEEL_D, hi=1, lo=2)
    plate(head, [(63, 56), (88, 54.5), (88, 59), (64, 60.5)], hxf, P_IVORY_HI, hi=1, lo=1, deep=False)
    for tx in (67, 71, 75, 79, 83, 86):
        head.line([(tx, 56.2), (tx, 59.6)], INK_SOFT, 1, hxf)
    plate(head, [(64, 60), (87, 59), (86, 64), (78, 66), (67, 63)], hxf, P_IVORY, hi=1, lo=2)
    for tx in (68, 72, 76, 80, 83):
        head.line([(tx, 61), (tx + 0.4, 64)], INK_SOFT, 1, hxf)
    # 下巴铜护
    plate(head, [(68, 64), (82, 63), (82, 67), (73, 68), (67, 66)], hxf, P_BRASS, hi=1, lo=2)
    rivet(head, 71, 65, hxf)
    rivet(head, 78, 65, hxf)
    # 额头铜饰 + 红宝石
    plate(head, [(68, 29), (76, 27), (80, 33), (73, 35)], hxf, P_BRASS, hi=1, lo=2, deep=False)
    head.ell(74.3, 31.2, 1.8, 1.8, oc, hxf)
    head.dot(73.8, 30.7, bc, hxf)
    # 角根铜箍
    plate(head, [(52, 31), (58, 29), (61, 35), (56, 39), (51, 37)], hxf, P_BRASS, hi=2, lo=2)
    rivet(head, 55, 33, hxf, "brass", big=True)
    plate(head, [(83, 31), (89, 28), (94, 34), (89, 38), (84, 37)], hxf, P_BRASS, hi=2, lo=2)
    rivet(head, 88, 33, hxf, "brass", big=True)
    # 缺漆/裂纹/划痕/沙尘
    chip(head, [(84, 29), (88, 30), (88, 34), (85, 33)], hxf, under=STEEL_D)
    chip(head, [(56, 46), (59, 47), (59, 51), (56, 51)], hxf, under=STEEL_D)
    chip(head, [(84, 60), (88, 59), (87, 63), (84, 62)], hxf, under=STEEL_D)
    scratch(head, [(62, 32), (68, 30)], hxf, IVORY_HI)
    scratch(head, [(76, 34), (82, 36)], hxf, IVORY_HI)
    scratch(head, [(60, 39), (64, 38)], hxf, IVORY_D)
    scratch(head, [(78, 52), (83, 53)], hxf, IVORY_D)
    for x, y in ((64, 61), (80, 66), (88, 58), (70, 37)):
        head.dot(x, y, SAND, hxf)
    if damage >= 1:
        head.line([(63, 29), (67, 34), (64, 39), (68, 43)], INK_SOFT, 1, hxf)
    if damage >= 2:
        head.line([(88, 37), (92, 41), (90, 46), (93, 50)], INK_SOFT, 1, hxf)
        head.line([(62, 52), (66, 56), (63, 59)], INK_SOFT, 1, hxf)
    if damage >= 3:
        head.line([(72, 34), (75, 41), (74, 47)], INK_SOFT, 1, hxf)
    parts.append(("head", head))
    order = ["cape", "hammer_arm", "leg_back", "leg_front", "torso",
             "cannon_arm", "pauldron_left", "pauldron_right", "hammer", "head"]
    pd = {n: l for n, l in parts}
    return [(n, pd[n]) for n in order if n in pd]


def _boss_death():
    w, h = 144, 144
    g = GLOW_BOSS
    out = {}

    def base(upd):
        d = dict(bob=0, lean=0.0, head_tilt=0.0, head_dx=0, head_dy=0, cape=0,
                 glow=0.16, eye=0.12, hand_l=(29, 107), hammer_deg=-18.0,
                 recoil=0, cannon_deg=0.0, cannon_dy=0, flash=0.0,
                 leg_back=(-14, -4, 0, 0), leg_front=(14, 6, 0, 0), damage=3)
        d.update(upd)
        return _parts_dict(_boss_parts(pose_boss(**d)))

    order = ["cape", "hammer_arm", "leg_back", "leg_front", "torso",
             "cannon_arm", "pauldron_left", "pauldron_right", "hammer", "head"]

    # 0：致命重击，巨像后仰失衡，炉心骤暗
    p0 = base({"lean": -2.5, "head_tilt": -3.0, "cape": -1, "hand_l": (30, 104),
               "hammer_deg": -18.0, "recoil": 1, "cannon_deg": -3.0,
               "glow": 0.32, "eye": 0.2, "damage": 1,
               "leg_back": (-18, -8, -2, 0), "leg_front": (12, 4, 0, 0)})
    deb = Layer(w, h)
    _scatter_debris(deb, 5101, 6, g, 0.22, 2, x0=10, x1=134, y0=120, y1=135)
    out[("death", 0)] = [p0[k] for k in order] + [deb]

    # 1：双膝弯折，肩甲与炮身下沉，头骨松脱
    p1 = base({"lean": 1.5, "head_tilt": 4.0, "cape": 0, "hand_l": (30, 104),
               "hammer_deg": -18.0, "recoil": 1, "cannon_deg": -1.0,
               "glow": 0.26, "eye": 0.16, "damage": 2,
               "leg_back": (-24, 6, -2, 0), "leg_front": (22, -10, 2, 0)})
    T1 = {"head": (6, 1, 3, 72, 58), "pauldron_left": (-3, 1, 2, 34, 68),
          "pauldron_right": (2, -1, 2, 110, 68)}
    deb = Layer(w, h)
    _scatter_debris(deb, 5102, 8, g, 0.2, 2, x0=10, x1=134, y0=118, y1=135)
    out[("death", 1)] = [_tf_layer(p1[k], *T1[k]) if k in T1 else p1[k] for k in order] + [deb]

    # 2：前倾跪倒，肩甲错位、头骨下垂，炮与巨锤开始脱节
    p2 = base({"lean": 2.0, "head_tilt": 3.0, "cape": 1, "hand_l": (34, 105),
               "hammer_deg": -10.0, "recoil": 2, "cannon_deg": -2.0,
               "glow": 0.2, "eye": 0.14, "damage": 3,
               "leg_back": (-26, 8, -4, 0), "leg_front": (22, -10, 2, 0)})
    T2 = {"torso": (5, 0, 2, 72, 112), "head": (6, 1, 3, 72, 58),
          "pauldron_left": (-2, 0, 2, 34, 68), "pauldron_right": (2, 1, 2, 110, 68),
          "cannon_arm": (5, 1, 2, 104, 92), "hammer": (4, 1, 1, 0, 0)}
    deb = Layer(w, h)
    _scatter_debris(deb, 5103, 10, g, 0.18, 3, x0=10, x1=134, y0=118, y1=135)
    out[("death", 2)] = [_tf_layer(p2[k], *T2[k]) if k in T2 else p2[k] for k in order] + [deb]

    pb = base({"glow": 0.15, "eye": 0.12, "damage": 3})

    # 3：砸地解体，双角头骨滚向左上，躯干侧翻，炮与锤滑落
    lay3 = Layer(w, h)
    for name, deg, x, y in (
            ("cape", -30, 4, 58), ("leg_back", 50, 34, 91), ("leg_front", -45, 78, 94),
            ("torso", -60, 52, 56), ("hammer_arm", 20, 64, 96),
            ("pauldron_left", 25, 4, 72), ("pauldron_right", -25, 82, 72),
            ("cannon_arm", 35, 86, 96), ("hammer", 35, 24, 101),
            ("head", -28, 6, 18)):
        _stamp(lay3, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay3, 5104, 12, g, 0.16, 4, x0=10, x1=134, y0=118, y1=135)
    out[("death", 3)] = lay3

    # 4：残骸定型：头骨斜靠左上、躯干带炉心横陈、肩甲滚落、双炮与巨锤倒地
    lay4 = Layer(w, h)
    for name, deg, x, y in (
            ("cape", -30, 4, 60), ("leg_back", 60, 32, 96), ("leg_front", -55, 78, 99),
            ("torso", -75, 56, 62), ("hammer_arm", 30, 64, 100),
            ("pauldron_left", 40, 4, 78), ("pauldron_right", -40, 82, 78),
            ("cannon_arm", 55, 86, 94), ("hammer", 55, 24, 104),
            ("head", -15, 4, 12)):
        _stamp(lay4, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay4, 5105, 16, g, 0.15, 4, x0=10, x1=134, y0=122, y1=136)
    out[("death", 4)] = lay4

    # 5：残骸再沉降，余烬更暗（末帧由 frames 统一淡出）
    lay5 = Layer(w, h)
    for name, deg, x, y in (
            ("cape", -30, 4, 61), ("leg_back", 60, 33, 96), ("leg_front", -55, 79, 99),
            ("torso", -75, 56, 63), ("hammer_arm", 30, 65, 101),
            ("pauldron_left", 40, 4, 79), ("pauldron_right", -40, 82, 79),
            ("cannon_arm", 55, 86, 95), ("hammer", 55, 25, 105),
            ("head", -15, 4, 13)):
        _stamp(lay5, _rot_crop(pb[name], deg), x, y)
    _scatter_debris(lay5, 5106, 18, g, 0.13, 3, x0=10, x1=134, y0=124, y1=136)
    out[("death", 5)] = lay5
    return out


def _boss_frames():
    g = GLOW_BOSS
    out = {}
    # idle：巨像沉重呼吸，炉心与红眼明灭
    idle_specs = [
        # bob, lean, head_tilt, lv, eye, cape, hammer_deg, hand_l, cannon_deg
        (0, 1.0, 0.0, 0.90, 0.92, 0, -18.0, (29, 107), 0.0),
        (-1, 1.5, -1.0, 1.05, 1.03, -1, -19.0, (29, 107), -0.5),
        (-2, 2.0, 0.5, 1.24, 1.16, 0, -20.0, (28, 106), -1.0),
        (0, 1.2, 0.0, 0.98, 0.96, 1, -17.0, (29, 107), 0.0),
    ]
    for i, (bob, lean, ht, lv, eye, cp, hdeg, hand, cdeg) in enumerate(idle_specs):
        out[("idle", i)] = _boss_parts(pose_boss(
            bob=bob, lean=lean, head_tilt=ht, glow=lv, eye=eye, cape=cp,
            hand_l=hand, hammer_deg=hdeg, cannon_deg=cdeg))

    # move：巨像重踏，两腿交替迈步，锤炮随重心晃动
    move_specs = [
        # legs, bob, lean, cape, hand_l, hammer_deg, cannon_deg, head_tilt
        ((-22, -14, -4, 0), (20, 8, 2, 0), 0, 2.5, -1, (29, 107), -20.0, -1.0, 1.0),
        ((-14, -8, -2, 0), (14, 4, 0, 0), 1, 3.0, 0, (28, 107), -18.0, 1.0, -1.0),
        ((-2, -26, 8, 5), (4, 0, 0, 0), -1, 1.5, 1, (29, 106), -15.0, 0.0, 0.0),
        ((20, 8, 2, 0), (-22, -14, -4, 0), 0, 2.5, 1, (30, 107), -17.0, 1.0, -1.0),
        ((14, 4, 0, 0), (-14, -8, -2, 0), 1, 3.0, 0, (29, 107), -16.0, -1.0, 1.0),
        ((4, 0, 0, 0), (-2, -26, 8, 5), -1, 1.5, -1, (28, 106), -14.0, 0.0, 0.0),
    ]
    for i, (lb, lf, bob, lean, cp, hand, hdeg, cdeg, ht) in enumerate(move_specs):
        out[("move", i)] = _boss_parts(pose_boss(
            leg_back=lb, leg_front=lf, bob=bob, lean=lean, cape=cp,
            hand_l=hand, hammer_deg=hdeg, cannon_deg=cdeg, head_tilt=ht,
            glow=1.0, eye=1.0))

    # attack：右臂巨炮蓄能 -> 后坐 6px 喷火；巨锤压阵
    attack_specs = [
        # bob, lean, head_tilt, recoil, cannon_deg, flash, lv, eye, hand_l, hdeg, lb, lf, cape
        (0, 0.0, 0.5, 0, -2.0, 0.0, 1.12, 1.08, (29, 107), -18.0, (-15, -6, -2, 0), (15, 6, 0, 0), -1),
        (0, -1.0, 1.0, 2, -4.0, 0.0, 1.32, 1.25, (30, 106), -20.0, (-17, -8, -2, 0), (17, 7, 1, 0), -1),
        (0, -2.0, 1.5, 4, -5.0, 0.0, 1.58, 1.45, (29, 103), -22.0, (-19, -10, -3, 0), (19, 8, 2, 0), -2),
        (1, 3.0, -0.5, 6, 3.0, 1.2, 1.9, 1.55, (32, 108), -12.0, (-12, -10, 2, 0), (22, 12, 4, 0), 1),
        (1, 1.5, 0.0, 3, 1.0, 0.65, 1.45, 1.25, (31, 108), -15.0, (-14, -8, 1, 0), (18, 8, 2, 0), 1),
        (0, 1.0, 0.0, 0, 0.0, 0.0, 1.05, 1.02, (29, 107), -18.0, (-14, -4, 0, 0), (14, 6, 0, 0), 0),
    ]
    for i, (bob, lean, ht, rec, cdeg, fl, lv, eye, hand, hdeg, lb, lf, cp) in enumerate(attack_specs):
        out[("attack", i)] = _boss_parts(pose_boss(
            bob=bob, lean=lean, head_tilt=ht, recoil=rec, cannon_deg=cdeg, flash=fl,
            glow=lv, eye=eye, hand_l=hand, hammer_deg=hdeg, leg_back=lb, leg_front=lf, cape=cp))

    # hurt：重创后仰 + 白闪
    for i, (flash, lean, ht, hdeg) in enumerate(((0.62, -3.5, -3.0, -20.0), (0.26, -1.8, -1.5, -18.0))):
        img = _compose(_boss_parts(pose_boss(
            bob=0, lean=lean, head_tilt=ht, hand_l=(30, 104), hammer_deg=hdeg,
            recoil=1, cannon_deg=-3.0, glow=0.82, eye=0.68, cape=-1,
            leg_back=(-18, -8, -2, 0), leg_front=(12, 4, 0, 0))), w=144, h=144)
        _flash(img, flash)
        out[("hurt", i)] = img

    out.update(_boss_death())

    # spawn：从地底升起 + 白闪
    for i, (s, flash, bob, lv) in enumerate(((0.38, 0.62, 2, 1.5), (0.64, 0.45, 1, 1.4),
                                             (0.86, 0.22, 0, 1.25), (1.0, 0.0, -1, 1.08))):
        img = _compose(_boss_parts(pose_boss(
            bob=bob, lean=1.0, glow=lv, eye=lv, hand_l=(29, 107), hammer_deg=-18.0)),
            w=144, h=144)
        img = _scaled_rise(img, s)
        if flash > 0:
            _flash(img, flash)
        out[("spawn", i)] = img

    # special_slam：举锤过顶 -> 砸地
    slam_specs = [
        # bob, lean, hand_l, hammer_deg, lv, eye, cape, cannon_deg, lb, lf
        (0, 2.0, (30, 107), -18.0, 1.12, 1.08, -1, -2.0, (-16, -6, -2, 0), (16, 6, 1, 0)),
        (0, -0.5, (40, 68), -50.0, 1.32, 1.2, 0, -3.0, (-18, -8, -2, 0), (14, 4, 0, 0)),
        (-1, -1.5, (38, 43), -152.0, 1.62, 1.4, 1, -4.0, (-20, -10, -3, 0), (12, 2, 0, 0)),
        (1, 2.0, (38, 94), -8.0, 1.5, 1.35, -1, 1.0, (-18, -10, 1, 0), (20, 10, 3, 0)),
        (1, 4.0, (36, 106), 14.0, 1.4, 1.25, 1, 2.0, (-20, -10, 1, 0), (24, 12, 4, 0)),
        (0, 1.5, (30, 108), -8.0, 1.05, 1.02, 0, 0.0, (-14, -4, 0, 0), (14, 6, 0, 0)),
    ]
    for i, (bob, lean, hand, hdeg, lv, eye, cp, cdeg, lb, lf) in enumerate(slam_specs):
        out[("special_slam", i)] = _boss_parts(pose_boss(
            bob=bob, lean=lean, hand_l=hand, hammer_deg=hdeg, glow=lv, eye=eye,
            cape=cp, cannon_deg=cdeg, leg_back=lb, leg_front=lf))

    # special：日轮炉心过载充能
    spec_specs = [
        # bob, lean, lv, eye, hand_l, hdeg, cape, recoil
        (0, 1.0, 1.0, 1.0, (29, 107), -18.0, 0, 0),
        (-1, 0.5, 1.4, 1.25, (30, 106), -20.0, -1, 0),
        (-1, 0.0, 1.8, 1.5, (30, 105), -21.0, -1, 1),
        (-1, -0.5, 2.4, 1.8, (30, 104), -22.0, -1, 1),
        (0, 0.5, 1.55, 1.3, (30, 106), -20.0, 0, 0),
        (0, 1.0, 0.95, 0.95, (29, 107), -18.0, 0, 0),
    ]
    for i, (bob, lean, lv, eye, hand, hdeg, cp, rec) in enumerate(spec_specs):
        out[("special", i)] = _boss_parts(pose_boss(
            bob=bob, lean=lean, glow=lv, eye=eye, hand_l=hand, hammer_deg=hdeg,
            cape=cp, recoil=rec))
    return out


# ── 合成、描边与通用动画工具 ────────────────────────────────────────────
def _compose(parts, w, h):
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for item in parts:
        lay = item[1] if isinstance(item, tuple) else item
        out.alpha_composite(lay.im)
    return out


def outline_img(img: Image.Image) -> Image.Image:
    """1px 深靛墨线，只描外轮廓。"""
    w, h = img.size
    a = img.getchannel("A")
    # 二值化 alpha 阈值（正常帧都是 255；淡出在描边之后处理）
    opaque = a.point(lambda v: 255 if v > 0 else 0)
    grown = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(grown)
    # 四邻域扩张
    left = ImageChops.offset(opaque, 1, 0)
    right = ImageChops.offset(opaque, -1, 0)
    up = ImageChops.offset(opaque, 0, 1)
    down = ImageChops.offset(opaque, 0, -1)
    # 清除 offset 环绕
    for im, box in ((left, (0, 0, 0, h - 1)), (right, (w - 1, 0, w - 1, h - 1)),
                    (up, (0, 0, w - 1, 0)), (down, (0, h - 1, w - 1, h - 1))):
        ImageDraw.Draw(im).rectangle(box, fill=0)
    for im in (left, right, up, down):
        grown = ImageChops.lighter(grown, im)
    ring = ImageChops.subtract(grown, opaque)
    border = Image.new("RGBA", (w, h), INK)
    border.putalpha(ring)
    border.alpha_composite(img)
    return border


def _fix_feet(img: Image.Image, margin=3) -> Image.Image:
    """把内容整体平移，让最下面一行不透明像素落在 h - margin - 1。"""
    bbox = img.getbbox()
    if bbox is None:
        return img
    bottom = bbox[3]
    shift = (img.height - margin) - bottom
    if shift == 0:
        return img
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(img, (0, shift))
    return out


def _flash(img: Image.Image, k: float) -> Image.Image:
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            px[x, y] = (min(255, int(r + (255 - r) * k)),
                        min(255, int(g + (255 - g) * k)),
                        min(255, int(b + (255 - b) * k)), a)
    return img


def _fade(img: Image.Image, k: float) -> Image.Image:
    if k >= 0.999:
        return img
    out = img.copy()
    a = out.getchannel("A").point(lambda v: int(v * k))
    out.putalpha(a)
    return out


def _scale_at_feet(img: Image.Image, s: float) -> Image.Image:
    if s >= 0.999:
        return img
    w = max(1, int(round(img.width * s)))
    h = max(1, int(round(img.height * s)))
    small = img.resize((w, h), Image.NEAREST)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(small, ((img.width - w) // 2, img.height - h))
    return out


DEATH_FADE = [1.0, 1.0, 0.96, 0.88, 0.78, 0.62]


def frames(kind: str):
    info = KINDS[kind]
    w, h = info["w"], info["h"]
    if kind == "robot_shield":
        fr = _shield_frames()
    elif kind == "robot_cannon":
        fr = _cannon_frames()
    elif kind == "robot_blade":
        fr = _blade_frames()
    elif kind == "robot_bomb":
        fr = _bomb_frames()
    elif kind == "boss_robot":
        fr = _boss_frames()
    else:
        raise NotImplementedError(kind)
    out = {}
    for key, val in fr.items():
        if isinstance(val, list):
            base = _compose(val, w, h)
        elif isinstance(val, Layer):
            base = val.im
        else:
            base = val
        img = _fix_feet(outline_img(base))
        if key[0] == "death":
            img = _fade(img, DEATH_FADE[key[1]])
        out[key] = img
    return out


def main() -> None:
    total = 0
    for kind in KINDS:
        folder = OUT / kind
        folder.mkdir(parents=True, exist_ok=True)
        fr = frames(kind)
        for action, count in ACTIONS.items():
            for i in range(count):
                fr[(action, i)].save(folder / ("%s_%02d.png" % (action, i)))
                total += 1
    print("desert robots: %d frames -> %s" % (total, OUT))


if __name__ == "__main__":
    main()
