"""护法「活神像」美术生成器。

产出两类资源（见 docs/护法美术标准.md）：

  1. assets/sprites/monsters/guardian/<action>_%02d.png —— 112×112 的帧（12 FPS 契约）
  2. assets/sprites/fx/guardian/*.png —— 攻击特效（冲击波 / 法阵 / 光束 / 石屑 / 尘土 / 碎石堆）

像素画做法和 gen_boss.py 一致：3 倍超采样画完再缩回，硬边、有限色阶、左上来光、1px 描边。

用法：python3 tools/gen_guardian.py
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
FRAME_DIR = ROOT / "assets" / "sprites" / "monsters" / "guardian"
FX_DIR = ROOT / "assets" / "sprites" / "fx" / "guardian"

W, H = 112, 112
SS = 3
FEET = 96  # 脚底锚点

# ── 调色板（§4）────────────────────────────────────────────────────────
STONE_L = (139, 147, 164)
STONE = (91, 98, 114)
STONE_D = (61, 67, 80)
CRACK = (35, 38, 46)
MOSS = (111, 122, 74)
OUTLINE = (29, 31, 38)
GLOW = (255, 207, 106)
GLOW_HOT = (255, 242, 208)
WHITE = (255, 255, 255)
SHADOW = (20, 22, 28, 90)


def _c(t, a=255):
    return (t[0], t[1], t[2], a)


def frame() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    big = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    return big, ImageDraw.Draw(big)


def _poly(d, pts, col):
    d.polygon([(x * SS, y * SS) for x, y in pts], fill=_c(col))


def _ell(d, x0, y0, x1, y1, col):
    d.ellipse((x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1), fill=_c(col))


def _line(d, pts, col, width=1):
    d.line([(x * SS, y * SS) for x, y in pts], fill=_c(col), width=width * SS, joint="curve")


def _rrect(d, x0, y0, x1, y1, col, r=2):
    d.rounded_rectangle((x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1),
                        radius=r * SS, fill=_c(col))


# ── 石像本体 ───────────────────────────────────────────────────────────


def draw_idol(d: ImageDraw.ImageDraw, *, hover=0.0, glow=0.6, cracks=0.0,
              fist_l=(0, 0), fist_r=(0, 0), ring_rot=0.0, ring_broken=0,
              eyes="open", white_flash=0.0, collapse=0.0, assemble=0.0):
    """画一帧石像。坐标以脚底锚点为基准，悬浮量 hover 往上抬。

    collapse 0→1：死亡塌陷（身体下沉、拳头坠地、光环散开）。
    assemble 0→1：出场（石块从下往上拼）。
    """
    base_y = FEET + hover - collapse * 26.0 - (1.0 - assemble) * 22.0
    flash = white_flash > 0.5
    stone = WHITE if flash else STONE
    stone_l = WHITE if flash else STONE_L
    stone_d = WHITE if flash else STONE_D

    # 地面阴影（死亡时收小）
    sh = 1.0 - collapse * 0.5
    _ell(d, 34 * sh + 22, FEET + 2, 78 * sh + 22, FEET + 10, SHADOW)

    # 光环（背后，先画；缺 90° + 旋转）
    ring_cy = base_y - 46
    for i in range(0, 360 - 90, 6):
        a0 = math.radians(i + ring_rot)
        a1 = math.radians(i + ring_rot + 5)
        r0 = 34.0 - ring_broken * 3.0
        x0, y0 = 56 + math.cos(a0) * r0, ring_cy + math.sin(a0) * r0 * 0.92
        x1, y1 = 56 + math.cos(a1) * r0, ring_cy + math.sin(a1) * r0 * 0.92
        _line(d, [(x0, y0), (x1, y1)], STONE_D if not flash else WHITE, 2)
    # 光环断口两端的符文刻
    for side in (-1, 1):
        a = math.radians(ring_rot + 90 * side)
        x, y = 56 + math.cos(a) * 34, ring_cy + math.sin(a) * 34 * 0.92
        _rrect(d, x - 2, y - 2, x + 2, y + 2, GLOW if not flash else WHITE, r=1)

    # 石裙（三条，越靠边越散）
    skirt = [(38, -3), (48, 2), (56, -1), (64, 2), (74, -3)]
    for i, (sx, spread) in enumerate(skirt):
        _poly(d, [(sx, base_y - 6), (sx + 8, base_y - 6),
                  (sx + 8 + spread, base_y + 2 - (i % 2)), (sx + spread, base_y + 2)],
              stone_d)

    # 躯干：上宽下窄的碑身
    _poly(d, [(36, base_y - 44), (76, base_y - 44), (72, base_y - 8), (40, base_y - 8)], stone)
    _poly(d, [(36, base_y - 44), (44, base_y - 44), (42, base_y - 8), (40, base_y - 8)], stone_l)
    _poly(d, [(68, base_y - 44), (76, base_y - 44), (72, base_y - 8), (70, base_y - 8)], stone_d)
    # 肩
    _rrect(d, 30, base_y - 50, 46, base_y - 38, stone_l, r=2)
    _rrect(d, 66, base_y - 50, 82, base_y - 38, stone_d, r=2)
    # 苔痕
    _poly(d, [(38, base_y - 12), (44, base_y - 10), (42, base_y - 7), (37, base_y - 9)], MOSS)

    # 胸口的菱形符文核心
    cy = base_y - 28
    _poly(d, [(56, cy - 7), (61, cy), (56, cy + 7), (51, cy)], GLOW if not flash else WHITE)
    _poly(d, [(56, cy - 4), (58, cy), (56, cy + 4), (54, cy)], GLOW_HOT if glow > 0.8 else GLOW)

    # 头：方面具
    hy = base_y - 68
    _rrect(d, 44, hy, 68, hy + 20, stone_l, r=2)
    _rrect(d, 44, hy + 14, 68, hy + 20, stone_d, r=1)
    # 眼缝
    eye_col = GLOW if not flash else WHITE
    if eyes == "open":
        _rrect(d, 49, hy + 6, 52, hy + 13, eye_col, r=1)
        _rrect(d, 60, hy + 6, 63, hy + 13, eye_col, r=1)
    elif eyes == "blink":
        _rrect(d, 49, hy + 10, 52, hy + 11, CRACK, r=0)
        _rrect(d, 60, hy + 10, 63, hy + 11, CRACK, r=0)
    # 嘴：一道裂缝
    _line(d, [(51, hy + 16), (56, hy + 15), (61, hy + 16)], CRACK, 1)

    # 裂纹（受击/阶段二/死亡时亮）
    if cracks > 0.05:
        cc = GLOW if not flash else WHITE
        for pts in (
            [(46, hy + 2), (50, hy + 8), (48, hy + 16)],
            [(56, cy - 6), (52, cy + 2), (56, cy + 10)],
            [(64, base_y - 40), (60, base_y - 30), (62, base_y - 18)],
        ):
            _line(d, pts, cc if cracks > 0.5 else CRACK, 1)

    # 双拳（悬空，比头大）
    for side, (ox, oy) in ((-1, fist_l), (1, fist_r)):
        fx = 56 + side * 34 + ox
        fy = base_y - 30 + oy + abs(ox) * 0.15
        # 光索
        _line(d, [(56 + side * 20, base_y - 34), (fx, fy)], GLOW if glow > 0.4 else stone_d, 1)
        _rrect(d, fx - 11, fy - 10, fx + 11, fy + 10, stone, r=3)
        _rrect(d, fx - 11, fy - 10, fx + 2, fy + 2, stone_l, r=2)
        # 指节
        for k in range(3):
            _line(d, [(fx - 8 + k * 8, fy + 4), (fx - 8 + k * 8, fy + 9)], CRACK, 1)


# ── 各动作 ─────────────────────────────────────────────────────────────


def idle(i: int, n: int) -> Image.Image:
    big, d = frame()
    t = i / n
    hover = math.sin(t * math.tau) * 2.2
    glow = 0.5 + 0.5 * math.sin(t * math.tau)
    eyes = "blink" if (i == 2 and n == 4) else "open"
    draw_idol(d, hover=hover, glow=glow, ring_rot=t * 8, eyes=eyes)
    return big


def move(i: int, n: int) -> Image.Image:
    big, d = frame()
    t = i / n
    draw_idol(d, hover=math.sin(t * math.tau) * 3.0,
              glow=0.7, ring_rot=-t * 14,
              fist_l=(-2, 1 + math.sin(t * math.tau) * 2),
              fist_r=(2, 1 - math.sin(t * math.tau) * 2))
    return big


def attack(i: int, n: int) -> Image.Image:
    """近身两段拳扫：先右拳，再左拳，各带一道弧痕。"""
    big, d = frame()
    if i <= 2:
        draw_idol(d, glow=0.5 + i * 0.15, ring_rot=i * 6,
                  fist_l=(int(-i * 2), 0), fist_r=(int(4 + i * 2), -3 - i * 2))
    elif i <= 4:
        draw_idol(d, glow=0.9, ring_rot=i * 10,
                  fist_r=(16, 2), fist_l=(int(-6 - (i - 3) * 3), -2))
        # 右拳的弧痕
        _line(d, [(78, 46 + i * 2), (88, 52 + i * 2), (92, 62 + i * 2)], STONE_L, 2)
        _line(d, [(80, 30), (60, 26)], WHITE, 1)
    else:
        draw_idol(d, glow=0.7, ring_rot=i * 7, fist_l=(-18, 4), fist_r=(6, 0))
        _line(d, [(34, 52), (22, 60), (16, 70)], STONE_L, 2)
    return big


def special_slam(i: int, n: int) -> Image.Image:
    """砸地：抬拳（0-1）→ 停顿（2）→ 砸落（3-4）→ 收（5）。"""
    big, d = frame()
    if i <= 1:
        lift = -(6 + i * 6)
        draw_idol(d, glow=0.6 + i * 0.2, ring_rot=i * 8, eyes="open",
                  fist_l=(-4, lift), fist_r=(4, lift))
        for k in range(4):  # 拳上聚石屑
            a = k * math.tau / 4 + i
            _rrect(d, 56 + math.cos(a) * 16, 34 + math.sin(a) * 10, 59 + math.cos(a) * 16,
                   37 + math.sin(a) * 10, STONE_L, r=1)
    elif i == 2:
        draw_idol(d, glow=1.0, ring_rot=20, fist_l=(-4, -18), fist_r=(4, -18))
        _ell(d, 26, FEET - 6, 86, FEET + 4, (120, 30, 30, 110))
    elif i <= 4:
        draw_idol(d, glow=1.0, ring_rot=26 + i * 6, fist_l=(-10, 8), fist_r=(10, 8),
                  cracks=0.3)
        # 冲击波环
        r = 10 + (i - 3) * 14
        for rr, col in ((r, GLOW), (r + 3, STONE_L)):
            d.ellipse((56 - rr, FEET - rr * 0.5, 56 + rr, FEET + rr * 0.5),
                      outline=_c(col), width=2 * SS)
    else:
        draw_idol(d, glow=0.6, ring_rot=40, fist_l=(-6, 6), fist_r=(6, 6), cracks=0.2)
        _line(d, [(40, FEET), (48, FEET - 4), (54, FEET), (62, FEET - 3), (72, FEET)], CRACK, 1)
    return big


def special(i: int, n: int) -> Image.Image:
    """符文射线：法阵升空（0-1）→ 瞄准（2-3）→ 发射（4）→ 收（5）。"""
    big, d = frame()
    draw_idol(d, glow=0.5 + i * 0.1, ring_rot=i * 12,
              fist_l=(-2, -2), fist_r=(2, -2))
    # 头顶法阵
    cy = 20
    for k in range(6):
        a = k * math.tau / 6 + i * 0.5
        x, y = 56 + math.cos(a) * 18, cy + math.sin(a) * 8
        _rrect(d, x - 2, y - 2, x + 2, y + 2, GLOW if not (i >= 4) else WHITE, r=1)
    d.ellipse((56 - 20, cy - 9, 56 + 20, cy + 9), outline=_c(GLOW), width=1 * SS)
    if i >= 2:
        # 瞄准线 / 光束
        d.line((56 * SS, cy * SS, 56 * SS, (cy + 26) * SS), fill=_c(WHITE), width=2 * SS)
    if i >= 3:
        # 向下的锥形光束
        _poly(d, [(54, cy + 20), (58, cy + 20), (64, FEET - 8), (48, FEET - 8)],
              GLOW if i < 5 else GLOW_HOT)
        _poly(d, [(55, cy + 22), (57, cy + 22), (59, FEET - 10), (53, FEET - 10)], WHITE)
    return big


def hurt(i: int, n: int) -> Image.Image:
    big, d = frame()
    draw_idol(d, glow=0.9, ring_rot=i * 20, cracks=0.4, white_flash=1.0 if i == 0 else 0.0)
    return big


def death(i: int, n: int) -> Image.Image:
    t = i / (n - 1)
    big, d = frame()
    if t < 0.45:
        draw_idol(d, glow=1.0, cracks=1.0, ring_broken=1, collapse=t * 0.7,
                  fist_l=(-2, int(t * 10)), fist_r=(2, int(t * 10)), eyes="open")
    elif t < 0.8:
        # 塌成一堆：只留碎石
        for k in range(9):
            x = 40 + (k % 3) * 10 + (k * 7) % 5
            y = FEET - 4 - (k % 4) * 4
            _rrect(d, x, y, x + 8, y + 6, STONE if k % 2 else STONE_D, r=1)
        _rrect(d, 52, FEET - 16, 60, FEET - 10, GLOW, r=1)
    else:
        for k in range(11):
            x = 36 + (k % 4) * 9 + (k * 5) % 4
            y = FEET - 3 - (k % 3) * 3
            _rrect(d, x, y, x + 7, y + 5, STONE_D, r=1)
        if i < n - 1:
            _rrect(d, 54, FEET - 12, 58, FEET - 8, GLOW_HOT, r=1)
    return big


def spawn(i: int, n: int) -> Image.Image:
    big, d = frame()
    assemble = (i + 1) / n
    draw_idol(d, glow=0.3 + assemble * 0.6, assemble=assemble,
              ring_rot=i * 18, ring_broken=max(0, 1 - int(assemble * 2)),
              eyes="open" if assemble > 0.7 else "blink")
    if assemble < 0.6:
        _line(d, [(36, FEET - 2), (48, FEET - 8), (56, FEET - 4)], CRACK, 1)
    return big


ACTIONS = {
    "idle": (4, idle),
    "move": (6, move),
    "attack": (6, attack),
    "special_slam": (6, special_slam),
    "special": (6, special),
    "hurt": (2, hurt),
    "death": (6, death),
    "spawn": (4, spawn),
}


# ── 特效 ───────────────────────────────────────────────────────────────


def fx_shockwave(i: int, n: int, size=160) -> Image.Image:
    big = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    t = i / (n - 1)
    r = 12 + t * 70
    alpha = int(220 * (1.0 - t))
    col = (GLOW[0], GLOW[1], GLOW[2], alpha)
    edge = (STONE_L[0], STONE_L[1], STONE_L[2], max(40, alpha - 60))
    for rr, c, w in ((r, col, 3), (r + 4, edge, 2), (r - 5, (255, 255, 255, alpha // 3), 1)):
        d.ellipse(((size / 2 - rr) * SS, (size / 2 - rr * 0.6) * SS,
                   (size / 2 + rr) * SS, (size / 2 + rr * 0.6) * SS),
                  outline=c, width=w * SS)
    if t > 0.4:
        # 碎石
        for k in range(6):
            a = k * math.tau / 6 + t
            x = size / 2 + math.cos(a) * r
            y = size / 2 + math.sin(a) * r * 0.6
            _rrect(d, x - 2, y - 2, x + 2, y + 2, (STONE_L[0], STONE_L[1], STONE_L[2], alpha), r=1)
    return big


def fx_rune_circle(i: int, n: int) -> Image.Image:
    size = 96
    big = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for rr in (30, 20):
        d.ellipse(((size / 2 - rr) * SS, (size / 2 - rr) * SS,
                   (size / 2 + rr) * SS, (size / 2 + rr) * SS),
                  outline=_c(GLOW), width=1 * SS)
    for k in range(6):
        a = k * math.tau / 6 + (i / n) * math.tau
        x = size / 2 + math.cos(a) * 25
        y = size / 2 + math.sin(a) * 25
        _rrect(d, x - 3, y - 3, x + 3, y + 3, GLOW if k % 2 else (255, 242, 208), r=1)
    d.ellipse(((size / 2 - 5) * SS, (size / 2 - 5) * SS,
               (size / 2 + 5) * SS, (size / 2 + 5) * SS), fill=_c(GLOW_HOT))
    return big


def fx_beam(width: int, height: int) -> Image.Image:
    im = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for y in range(height):
        t = 1.0 - abs(y - height / 2) / (height / 2)
        a = int(230 * t)
        d.line((0, y, width, y), fill=(GLOW[0], GLOW[1], GLOW[2], a))
    for y in range(height // 2 - 2, height // 2 + 3):
        d.line((0, y, width, y), fill=(255, 255, 255, 235))
    return im


def fx_shard() -> Image.Image:
    big = Image.new("RGBA", (12 * SS, 12 * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    _poly(d, [(6, 1), (10, 6), (6, 11), (2, 6)], STONE_L)
    _poly(d, [(6, 3), (8, 6), (6, 9), (4, 6)], STONE)
    _line(d, [(6, 2), (6, 10)], CRACK, 1)
    return big


def fx_dust() -> Image.Image:
    big = Image.new("RGBA", (24 * SS, 24 * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for k in range(5):
        x = 6 + (k * 4) % 12
        y = 8 + (k * 5) % 10
        _ell(d, x, y, x + 5, y + 4, (STONE_L[0], STONE_L[1], STONE_L[2], 150))
    return big


def fx_slam_warn() -> Image.Image:
    size = 96
    big = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    d.ellipse((6 * SS, 6 * SS, (size - 6) * SS, (size - 6) * SS),
              outline=(150, 40, 40, 150), width=2 * SS)
    for k in range(12):
        a0 = k * math.tau / 12
        a1 = a0 + 0.18
        d.arc((10 * SS, 10 * SS, (size - 10) * SS, (size - 10) * SS),
              math.degrees(a0), math.degrees(a1), fill=(150, 40, 40, 190), width=2 * SS)
    return big


def fx_rubble() -> Image.Image:
    big = Image.new("RGBA", (64 * SS, 32 * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for k in range(12):
        x = 8 + (k * 11) % 46
        y = 10 + (k * 7) % 14
        _rrect(d, x, y, x + 8, y + 6, STONE if k % 3 else STONE_D, r=1)
    _rrect(d, 28, 14, 34, 20, GLOW_HOT, r=1)
    return big


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((img.width // SS, img.height // SS), Image.LANCZOS).save(path)


def main() -> None:
    count = 0
    for action, (n, fn) in ACTIONS.items():
        for i in range(n):
            save(fn(i, n), FRAME_DIR / f"{action}_{i:02d}.png")
            count += 1
    for i in range(6):
        save(fx_shockwave(i, 6), FX_DIR / f"shockwave_{i:02d}.png")
    for i in range(4):
        save(fx_rune_circle(i, 4), FX_DIR / f"rune_circle_{i:02d}.png")
    save(fx_beam(64, 16), FX_DIR / "beam_core.png")
    save(fx_beam(64, 9), FX_DIR / "beam_edge.png")
    for name, fn in (("shard", fx_shard), ("dust", fx_dust), ("rubble", fx_rubble),
                     ("slam_warn", fx_slam_warn)):
        save(fn(), FX_DIR / f"{name}.png")
    print(f"guardian: {count} frames + 14 fx -> {FRAME_DIR} / {FX_DIR}")


if __name__ == "__main__":
    main()
