"""海洋关卡美术：BOSS「克苏鲁大章鱼」+ 墨水弹 + 海水贴图。

规格见 docs/art/怪物美术标准.md 与 docs/art/robots 同款帧契约：
  · BOSS 176×176，8 个动作（idle/move/attack/hurt/death/spawn/special_slam/special），12 FPS
  · 墨水弹 24×24（enemy_projectile 用）
  · backdrop.png 64×512 侧视海水背景（上=海面、中=浅海、下=深海，按世界 y 排）

用法：python3 tools/gen_ocean_assets.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
MON = ROOT / "assets" / "sprites" / "monsters" / "boss_octopus"
OCEAN = ROOT / "assets" / "sprites" / "ocean"

W, H = 176, 176

INK = (22, 18, 36, 255)
BODY = (74, 60, 120, 255)
BODY_L = (116, 98, 170, 255)
BODY_D = (44, 34, 78, 255)
BODY_DD = (28, 20, 48, 255)
WING = (52, 44, 92, 255)
WING_L = (78, 66, 130, 255)
GLOW = (120, 235, 180)
EYE = (232, 255, 150)
PUPIL = (26, 30, 20, 255)
SUCKER = (204, 194, 240, 255)

ACTIONS = {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4,
           "special_slam": 6, "special": 6}


def _box(x0, y0, x1, y1):
    return (x0, y0, x1 - 1, y1 - 1)


class Pic:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def ell(self, x0, y0, x1, y1, col):
        if x1 <= x0 or y1 <= y0:
            return
        self.d.ellipse(_box(x0, y0, x1, y1), fill=col)

    def rect(self, x0, y0, x1, y1, col):
        if x1 <= x0 or y1 <= y0:
            return
        self.d.rectangle(_box(x0, y0, x1, y1), fill=col)

    def poly(self, pts, col):
        self.d.polygon(pts, fill=col)

    def line(self, pts, col, w=1):
        self.d.line(pts, fill=col, width=w)


def outline(img: Image.Image) -> Image.Image:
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


def _glow(k: float, a: int = 255):
    return (min(255, int(GLOW[0] * k)), min(255, int(GLOW[1] * k)),
            min(255, int(GLOW[2] * k)), a)


# 六条大触手： (base, ctrl, tip, w0, w1)
TENTACLES = [
    ((50, 102), (12, 108), (10, 142), 13, 4),
    ((60, 107), (24, 142), (38, 168), 14, 4),
    ((76, 110), (60, 152), (70, 172), 14, 4),
    ((100, 110), (116, 152), (106, 172), 14, 4),
    ((116, 107), (152, 142), (138, 168), 14, 4),
    ((126, 102), (164, 108), (166, 142), 13, 4),
]


def _tentacle(p: Pic, base, ctrl, tip, w0, w1, phase: float, lift: float):
    """二次贝塞尔粗触手 + 吸盘。raise ∈ [0,1]：尖端抬高（蓄势/砸下前）。"""
    bx, by = base
    cx, cy = ctrl
    tx, ty = tip
    ty -= lift * 22.0
    cy -= lift * 12.0
    tx += math.sin(phase * math.tau) * 3.0
    cy += math.cos(phase * math.tau) * 3.0
    steps = 26
    pts = []
    for i in range(steps + 1):
        t = i / float(steps)
        u = 1.0 - t
        x = u * u * bx + 2 * u * t * cx + t * t * tx
        y = u * u * by + 2 * u * t * cy + t * t * ty
        r = w0 + (w1 - w0) * t
        pts.append((x, y, r))
    # 深色底（先画大圆）
    for x, y, r in pts:
        p.ell(x - r, y - r, x + r, y + r, BODY_D)
    # 亮面（偏左上，小一圈）
    for x, y, r in pts:
        p.ell(x - r + 1, y - r + 1, x + r - 2, y + r - 2, BODY)
    for x, y, r in pts[:18]:
        p.ell(x - r + 2, y - r + 2, x - 1, y - 1, BODY_L)
    # 吸盘：沿曲线内侧点几个亮点
    for i in range(6, steps - 1, 3):
        x, y, r = pts[i]
        if r < 4.0:
            continue
        p.ell(x - 2, y - 2, x + 2, y + 2, SUCKER)


def _wing(p: Pic, side: int, bob: float, flap: float):
    """两侧的蝠翼状鳍。side=-1 左 / +1 右。"""
    cx = 88
    if side < 0:
        pts = [(cx - 30, 44 + bob), (10, 28 + bob - flap * 6), (22, 62 + bob), (8, 78 + bob + flap * 4),
               (26, 92 + bob), (40, 108 + bob), (48, 84 + bob)]
    else:
        pts = [(cx + 30, 44 + bob), (166, 28 + bob - flap * 6), (154, 62 + bob), (168, 78 + bob + flap * 4),
               (150, 92 + bob), (136, 108 + bob), (128, 84 + bob)]
    p.poly(pts, WING)
    # 翼骨
    if side < 0:
        p.line([(cx - 44, 52 + bob), (18, 34 + bob - flap * 6)], WING_L, 2)
        p.line([(cx - 48, 62 + bob), (22, 62 + bob)], WING_L, 2)
        p.line([(cx - 44, 72 + bob), (16, 80 + bob + flap * 4)], WING_L, 2)
    else:
        p.line([(cx + 44, 52 + bob), (158, 34 + bob - flap * 6)], WING_L, 2)
        p.line([(cx + 48, 62 + bob), (154, 62 + bob)], WING_L, 2)
        p.line([(cx + 44, 72 + bob), (160, 80 + bob + flap * 4)], WING_L, 2)


_SPOTS = [(56, 40), (74, 30), (98, 28), (118, 40), (64, 52), (110, 50), (84, 44), (126, 54)]


def draw(pose: dict) -> Image.Image:
    """pose: bob, phase, glow, arm, flash(0..1), dead(0..1), scale, alpha"""
    p = Pic(W, H)
    bob = pose.get("bob", 0.0)
    phase = pose.get("phase", 0.0)
    glow = pose.get("glow", 1.0)
    arm = pose.get("arm", 0.0)
    flap = math.sin(phase * math.tau)

    # 蝠翼（在身后）
    _wing(p, -1, bob, flap)
    _wing(p, 1, bob, flap)

    # 触手：外侧两条抬高得更多（"举起"）
    for i, (base, ctrl, tip, w0, w1) in enumerate(TENTACLES):
        lift = arm * (0.35 + 0.35 * (1 if i in (0, 5) else 0) + 0.25 * abs((i - 2.5) / 2.5))
        _tentacle(p, base, ctrl, tip, w0, w1, phase + i * 0.17, lift)

    # 头部（大块头罩）
    top = 16 + bob
    p.ell(40, top, 136, top + 86, BODY_D)
    p.ell(44, top + 2, 132, top + 82, BODY)
    p.ell(50, top + 4, 90, top + 46, BODY_L)
    # 头顶斑点（发光）
    for sx, sy in _SPOTS:
        ss = 2 + (1 if (sx + int(phase * 10)) % 3 == 0 else 0)
        p.ell(sx - ss, sy + bob - ss, sx + ss, sy + bob + ss, _glow(0.75 * glow, 210))
    # 眉脊
    p.poly([(46, 52 + bob), (132, 52 + bob), (126, 64 + bob), (52, 64 + bob)], BODY_DD)
    # 眼睛（发光的黄绿）
    for ex in (62, 98):
        p.ell(ex, 64 + bob, ex + 26, 82 + bob, (18, 20, 26, 255))
        p.ell(ex + 2, 66 + bob, ex + 24, 80 + bob, _glow(0.9 * glow))
        p.ell(ex + 3, 67 + bob, ex + 23, 74 + bob, _glow(1.6 * glow))
        # 竖瞳
        p.rect(ex + 11, 66 + bob, ex + 16, 80 + bob, PUPIL)
    # 脸下的短触须（克苏鲁的"胡须"）
    for (fx, fy, fx2, fy2) in ((62, 84, 56, 104), (74, 88, 72, 110), (90, 88, 88, 110), (104, 84, 110, 104),
                               (78, 90, 74, 116), (98, 90, 102, 116)):
        p.line([(fx, fy + bob), ((fx + fx2) // 2 + int(flap * 3), (fy + fy2) // 2 + bob),
                (fx2 + int(flap * 4), fy2 + bob + int(arm * 6))], BODY_D, 5)
        p.line([(fx, fy + bob), ((fx + fx2) // 2 + int(flap * 3), (fy + fy2) // 2 + bob)],
               BODY, 3)
    # 喙
    p.poly([(80, 84 + bob), (96, 84 + bob), (88, 96 + bob)], (150, 140, 190, 255))
    p.line([(81, 86 + bob), (95, 86 + bob)], BODY_DD, 2)

    img = outline(p.img)
    if pose.get("flash", 0.0) > 0.0:
        img = flash(img, pose["flash"])
    if pose.get("dead", 0.0) > 0.0:
        d = pose["dead"]
        img = _fade(img, 1.0 - d * 0.65)
        if d > 0.35:
            img = _debris(img, int(d * 10), 8)
    if pose.get("scale", 1.0) < 0.999:
        img = _scale_at_feet(img, pose["scale"])
    if pose.get("alpha", 1.0) < 0.999:
        img = _fade(img, pose["alpha"])
    return img


def flash(img: Image.Image, k: float) -> Image.Image:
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
    w = max(1, int(img.width * s))
    h = max(1, int(img.height * s))
    small = img.resize((w, h), Image.NEAREST)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(small, ((img.width - w) // 2, img.height - h))
    return out


def _debris(img: Image.Image, seed: int, n: int) -> Image.Image:
    px = img.load()
    w, h = img.size
    rnd = random.Random(seed)
    for _ in range(n):
        x = rnd.randrange(16, w - 12)
        y = rnd.randrange(20, h - 14)
        c = rnd.choice([BODY_D, BODY_DD, INK])
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 0)):
            if 0 <= x + dx < w and 0 <= y + dy < h:
                px[x + dx, y + dy] = c
    return img


def _fix_feet(img: Image.Image) -> Image.Image:
    bbox = img.getbbox()
    if bbox is None:
        return img
    shift = (img.height - 3) - bbox[3]
    if shift == 0:
        return img
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(img, (0, shift))
    return out


def frames() -> dict:
    out = {}
    for i in range(4):
        out[("idle", i)] = draw({"bob": [0, 2, 0, -2][i], "phase": i * 0.25, "glow": [1.0, 0.9, 1.1, 0.95][i]})
    for i in range(6):
        out[("move", i)] = draw({"bob": [0, 1, 2, 1, 0, -1][i], "phase": i / 6.0, "arm": 0.08})
    for i in range(6):
        out[("attack", i)] = draw({"phase": i / 6.0, "arm": [0.1, 0.5, 1.0, 1.0, 0.5, 0.15][i],
                                   "glow": 1.2})
    for i in range(2):
        out[("hurt", i)] = flash(draw({"phase": 0.1}), [0.7, 0.3][i])
    for i in range(6):
        out[("death", i)] = draw({"phase": 0.2, "glow": 0.35, "dead": (i + 1) / 6.0})
    for i, s in enumerate((0.3, 0.55, 0.8, 1.0)):
        out[("spawn", i)] = flash(draw({"phase": 0.05, "glow": 1.6, "scale": s}), 0.55 if i < 2 else 0.2)
    for i in range(6):
        out[("special_slam", i)] = draw({"phase": i / 6.0, "arm": [0.35, 0.8, 1.0, 0.6, 0.25, 0.05][i],
                                         "glow": 1.5 if i in (1, 2, 3) else 1.0})
    for i, g in enumerate((1.0, 1.5, 2.0, 1.6, 1.1, 0.9)):
        img = draw({"phase": i / 6.0, "glow": g, "bob": [0, 1, 2, 1, 0, -1][i]})
        out[("special", i)] = img
    for k in out:
        out[k] = _fix_feet(out[k])
    return out


def backdrop() -> Image.Image:
    """侧视海水背景 64×512：上=海面（亮）、中=浅海、下=深海（暗）。

    贴图纵向映射世界 y ∈ [+24, -32]（行 0 = y+24，行 511 = y-32），横向可平铺。
    分界与玩法一致：y=0 水面、y=-4 海面/浅海、y=-10 浅海/深海、y=-18 深海底。
    """
    w, h = 64, 512
    top_y, bot_y = 24.0, -32.0
    rnd = random.Random(20261221)

    def band_color(y: float):
        if y > 0.0:
            return (222, 241, 250)
        if y > -4.0:
            return (158, 224, 247)
        if y > -10.0:
            return (97, 173, 230)
        if y > -18.0:
            return (43, 97, 173)
        return (20, 46, 102)

    img = Image.new("RGBA", (w, h))
    px = img.load()
    for r in range(h):
        y = top_y - (r + 0.5) / h * (top_y - bot_y)
        cr, cg, cb = band_color(y)
        for c in range(w):
            n = rnd.randint(-4, 4)
            px[c, r] = (max(0, min(255, cr + n)), max(0, min(255, cg + n)),
                        max(0, min(255, cb + n)), 255)
    # 水面 / 分界线：亮一条
    d = ImageDraw.Draw(img, "RGBA")
    for yy in (0.0, -4.0, -10.0, -18.0):
        r = int((top_y - yy) / (top_y - bot_y) * h)
        for k in range(w):
            if (k + r) % 7 == 0:
                continue
            d.point((k, r), fill=(235, 248, 255, 230))
            d.point((k, r - 1), fill=(210, 235, 250, 120))
    # 水波碎光（横向短划，可平铺）
    for _ in range(70):
        y = rnd.uniform(-19.0, -0.2)
        r = int((top_y - y) / (top_y - bot_y) * h)
        x = rnd.randrange(0, w)
        ln = rnd.randrange(3, 9)
        bright = rnd.random() < 0.55
        col = (240, 250, 255, 120) if bright else (150, 200, 240, 80)
        for k in range(ln):
            xx = (x + k) % w
            if k % 3 == 2:
                continue
            d.point((xx, r), fill=col)
    # 从海面斜射下来的光柱
    rays = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    r0 = int((top_y - 0.0) / (top_y - bot_y) * h)
    for i in range(3):
        x0 = 8 + i * 22
        rd.polygon([(x0, r0), (x0 + 10, r0), (x0 - 26, r0 + 150), (x0 - 44, r0 + 150)],
                   fill=(255, 255, 255, 26))
    img.alpha_composite(rays)
    return img


def ink() -> Image.Image:
    """墨水弹 24×24：黑紫球 + 绿色高光。"""
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((2, 2, 21, 21), fill=INK)
    d.ellipse((3, 3, 20, 20), fill=(44, 26, 70, 255))
    d.ellipse((6, 6, 17, 17), fill=(86, 48, 132, 255))
    d.ellipse((9, 8, 14, 13), fill=(150, 235, 190, 255))
    d.rectangle((10, 5, 12, 7), fill=(230, 255, 230, 255))
    return img


def main() -> None:
    MON.mkdir(parents=True, exist_ok=True)
    OCEAN.mkdir(parents=True, exist_ok=True)
    n = 0
    for (action, i), img in frames().items():
        img.save(MON / ("%s_%02d.png" % (action, i)))
        n += 1
    backdrop().save(OCEAN / "backdrop.png")
    ink().save(OCEAN / "octopus_ink.png")
    print("ocean assets: %d boss frames + backdrop.png + octopus_ink.png" % n)


if __name__ == "__main__":
    main()
