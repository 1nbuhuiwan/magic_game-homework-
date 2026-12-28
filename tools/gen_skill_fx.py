"""精灵技能特效生成器：属性命中粒子 + 三个团队技能（恢复 / 狂战士 / 勇者爆发）。

产出：
  assets/sprites/fx/hits/<element>_00..05.png      64×64   命中粒子（billboard）
  assets/sprites/fx/skills/heal_00..05.png         96×96   恢复（地面环 + 上浮光点）
  assets/sprites/fx/skills/berserk_00..05.png      96×96   狂战士（红色气浪 + 火星）
  assets/sprites/fx/skills/burst_00..05.png        96×96   勇者爆发（金色扩散环 + 火花）

规格见 docs/art/fx/技能特效美术规范.md。
用法：python3 tools/gen_skill_fx.py
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
HIT_DIR = ROOT / "assets" / "sprites" / "fx" / "hits"
SKILL_DIR = ROOT / "assets" / "sprites" / "fx" / "skills"
SS = 3

WHITE = (255, 255, 255)

ELEMENTS = {
    "fire": {"c": (230, 96, 60), "l": (255, 200, 130), "d": (140, 40, 24), "shape": "ember"},
    "ice": {"c": (120, 176, 232), "l": (215, 240, 255), "d": (52, 96, 156), "shape": "shard"},
    "wind": {"c": (128, 216, 178), "l": (215, 255, 232), "d": (44, 118, 92), "shape": "swirl"},
    "arcane": {"c": (160, 132, 226), "l": (230, 214, 255), "d": (78, 50, 132), "shape": "spark"},
    "water": {"c": (96, 168, 226), "l": (200, 232, 255), "d": (40, 90, 150), "shape": "drop"},
    "dark": {"c": (120, 80, 170), "l": (190, 160, 240), "d": (50, 30, 80), "shape": "wisp"},
}
SKILLS = {
    "heal": {"c": (120, 220, 140), "l": (225, 255, 225), "d": (40, 120, 64), "shape": "rise"},
    "berserk": {"c": (232, 84, 64), "l": (255, 190, 140), "d": (120, 30, 20), "shape": "rise"},
    "burst": {"c": (240, 200, 90), "l": (255, 245, 200), "d": (150, 110, 30), "shape": "burst"},
    # 主角绝技（I）：森林净化 + 骨头/鲨鱼/泥人三位主角的 Q
    "purify": {"c": (238, 232, 200), "l": (255, 255, 245), "d": (160, 150, 110), "shape": "rise"},
    "decay": {"c": (118, 184, 96), "l": (206, 230, 180), "d": (52, 78, 40), "shape": "decay"},
    "oxygenate": {"c": (96, 196, 214), "l": (204, 244, 250), "d": (34, 96, 110), "shape": "bubble"},
    "mud_feast": {"c": (146, 112, 70), "l": (206, 176, 124), "d": (70, 50, 30), "shape": "mud"},
}


def frame(w, h):
    big = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return big, ImageDraw.Draw(big)


def c(t, a=255):
    return (t[0], t[1], t[2], a)


def ell(d, x0, y0, x1, y1, col):
    d.ellipse((x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1), fill=c(col))


def line(d, pts, col, w=1):
    d.line([(x * SS, y * SS) for x, y in pts], fill=c(col), width=w * SS)


def poly(d, pts, col):
    d.polygon([(x * SS, y * SS) for x, y in pts], fill=c(col))


def hit(element: str, i: int) -> Image.Image:
    """命中粒子：0 帧闪光 → 2~4 帧粒子飞散 → 5 帧淡出。"""
    e = ELEMENTS[element]
    big, d = frame(64, 64)
    t = i / 5.0
    cx, cy = 32, 32
    # 核心闪光（0~1 帧）
    if i <= 1:
        r = 12 - i * 3
        ell(d, cx - r, cy - r, cx + r, cy + r, (255, 255, 255, 220 - i * 90))
        ell(d, cx - r - 4, cy - r - 4, cx + r + 4, cy + r + 4, (e["l"][0], e["l"][1], e["l"][2], 120))
    # 冲击环
    if 1 <= i <= 4:
        r = 6 + t * 24
        alpha = int(200 * (1.0 - t))
        d.ellipse(((cx - r) * SS, (cy - r * 0.62) * SS, (cx + r) * SS, (cy + r * 0.62) * SS),
                  outline=(e["c"][0], e["c"][1], e["c"][2], alpha), width=2 * SS)
    # 粒子
    for k in range(7):
        a = k * math.tau / 7 + 0.4
        dist = 4 + t * (18 + (k % 3) * 4)
        x = cx + math.cos(a) * dist
        y = cy + math.sin(a) * dist * 0.75 - t * 6
        col = e["l"] if k % 2 == 0 else e["c"]
        alpha = int(230 * (1.0 - t))
        shape = e["shape"]
        if shape == "ember":
            ell(d, x - 2, y - 2, x + 2, y + 2, (col[0], col[1], col[2], alpha))
        elif shape == "shard":
            poly(d, [(x, y - 4), (x + 2, y), (x, y + 4), (x - 2, y)], (col[0], col[1], col[2], alpha))
        elif shape == "swirl":
            line(d, [(x - 4, y), (x, y - 3), (x + 4, y)], (col[0], col[1], col[2], alpha), 1)
        elif shape == "spark":
            d.rectangle(((x - 1) * SS, (y - 3) * SS, (x + 1) * SS, (y + 3) * SS),
                        fill=(col[0], col[1], col[2], alpha))
        elif shape == "drop":
            ell(d, x - 1, y - 2, x + 1, y + 2, (col[0], col[1], col[2], alpha))
        else:  # wisp
            ell(d, x - 3, y - 3, x + 3, y + 3, (e["d"][0], e["d"][1], e["d"][2], alpha // 2))
            ell(d, x - 1, y - 1, x + 1, y + 1, (col[0], col[1], col[2], alpha))
    return big


def skill(kind: str, i: int) -> Image.Image:
    """三个技能：地面环 + 上浮光点 / 气浪。96×96，平铺在地。"""
    s = SKILLS[kind]
    big, d = frame(96, 96)
    t = i / 5.0
    cx, cy = 48, 62
    # 地面环
    r = 10 + t * (30 if kind == "burst" else 22)
    alpha = int(210 * (1.0 - t * 0.7))
    d.ellipse(((cx - r) * SS, (cy - r * 0.34) * SS, (cx + r) * SS, (cy + r * 0.34) * SS),
              outline=(s["c"][0], s["c"][1], s["c"][2], alpha), width=2 * SS)
    if kind == "burst":
        # 勇者：8 方向火花
        for k in range(8):
            a = k * math.tau / 8
            x0 = cx + math.cos(a) * 8
            y0 = cy + math.sin(a) * 8 * 0.4
            x1 = cx + math.cos(a) * (10 + t * 34)
            y1 = cy + math.sin(a) * (10 + t * 34) * 0.4
            line(d, [(x0, y0), (x1, y1)], (s["l"][0], s["l"][1], s["l"][2], alpha), 1)
        ell(d, cx - 4, cy - 4, cx + 4, cy + 4, (255, 255, 255, alpha))
    elif s["shape"] == "bubble":
        # 氧气：一串上浮的水泡
        for k in range(7):
            a = k * math.tau / 7 + t
            bx = cx + math.cos(a) * (8 + t * 12)
            by = cy + math.sin(a) * (4 + t * 6) - t * 34 - (k % 3) * 6
            r2 = 2.0 + (1.0 - t) * 1.5
            d.ellipse(((bx - r2) * SS, (by - r2) * SS, (bx + r2) * SS, (by + r2) * SS),
                      outline=(s["l"][0], s["l"][1], s["l"][2], alpha), width=SS)
    elif s["shape"] == "mud":
        # 泥宴：向四周溅开的泥点 + 泥环加粗
        for k in range(9):
            a = k * math.tau / 9 + 0.3
            dist = 8 + t * 30
            mx = cx + math.cos(a) * dist
            my = cy + math.sin(a) * dist * 0.4 - t * 6
            r2 = 2.5 + (1.0 - t) * 2.0
            col = s["l"] if k % 2 == 0 else s["c"]
            ell(d, mx - r2, my - r2, mx + r2, my + r2, (col[0], col[1], col[2], alpha))
    elif s["shape"] == "decay":
        # 骨化衰败：向下沉的腐绿雾 + 骨白碎屑
        for k in range(7):
            a = k * math.tau / 7 + t
            dx = cx + math.cos(a) * (10 + t * 20)
            dy = cy + math.sin(a) * (4 + t * 6) + t * 8
            col = s["l"] if k % 3 == 0 else s["c"]
            r2 = 2.5 + (1.0 - t) * 2.0
            ell(d, dx - r2, dy - r2, dx + r2, dy + r2, (col[0], col[1], col[2], alpha // 2))
        for k in range(4):
            sx = cx + (k - 1.5) * 12
            poly(d, [(sx, cy + 4), (sx + 3, cy + 8), (sx, cy + 12), (sx - 3, cy + 8)],
                 (s["l"][0], s["l"][1], s["l"][2], alpha))
    else:
        # 恢复 / 狂战士 / 净化：上浮光点
        count = 6 if kind == "heal" else 8
        for k in range(count):
            a = k * math.tau / count + t * 1.2
            x = cx + math.cos(a) * (8 + t * 18)
            y = cy + math.sin(a) * (8 + t * 18) * 0.5 - t * 30
            r2 = 1.5 + (1.0 - t) * 1.5
            col = s["l"] if k % 2 == 0 else s["c"]
            ell(d, x - r2, y - r2, x + r2, y + r2, (col[0], col[1], col[2], alpha))
        if kind == "berserk":
            # 气浪：两圈向上扩散的红色弧
            for ring in (0, 1):
                rr = 8 + t * (20 + ring * 8)
                d.arc(((cx - rr) * SS, (cy - rr * 0.5) * SS, (cx + rr) * SS, (cy + rr * 0.5) * SS),
                      200, 340, fill=(s["c"][0], s["c"][1], s["c"][2], alpha), width=SS)
    return big


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((img.width // SS, img.height // SS), Image.LANCZOS).save(path)


def main() -> None:
    n = 0
    for elem in ELEMENTS:
        for i in range(6):
            save(hit(elem, i), HIT_DIR / ("%s_%02d.png" % (elem, i))); n += 1
    for kind in SKILLS:
        for i in range(6):
            save(skill(kind, i), SKILL_DIR / ("%s_%02d.png" % (kind, i))); n += 1
    print("skill fx: %d files" % n)


if __name__ == "__main__":
    main()
