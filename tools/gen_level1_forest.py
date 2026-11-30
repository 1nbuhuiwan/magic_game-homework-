"""重画第一关的森林圈。

空地的半径是可调的（见 level.gd 的 arena_area_scale），森林必须跟着往外让，
不然树会长在空地里 —— 所以这块不能手摆，手摆的坐标一改半径就全废了。
这个脚本按当前空地半径重算整片森林，直接改写 scenes/main.tscn 的 Props 段。

用法：python3 tools/gen_level1_forest.py [空地半径]
"""

import math
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAIN = ROOT / "scenes" / "main.tscn"

## 默认和 level.gd 里算出来的一致：14 × √8
DEFAULT_ARENA = 39.6

PROPS = {
    "tree": "9_tree",
    "pine": "13_pine",
    "rock": "10_rock",
    "bush": "11_bush",
}


def transform(x, z, scale):
    return "Transform3D(%s, 0, 0, 0, %s, 0, 0, 0, %s, %.2f, 0, %.2f)" % (
        scale, scale, scale, x, z)


def build(arena):
    """按空地半径铺一圈森林。

    密度按周长算：半径翻了快三倍，树的数量也得跟着翻，
    不然就从「森林边」变成「稀稀拉拉几棵」。
    """
    rng = random.Random(20261008)          # 固定种子，每次生成结果一样
    lines = ['[node name="Props" type="Node3D" parent="."]']
    counter = [0]

    def place(kind, x, z, scale):
        lines.append('[node name="%s%d" parent="Props" instance=ExtResource("%s")]'
                     % (kind.capitalize(), counter[0], PROPS[kind]))
        lines.append("transform = %s" % transform(x, z, scale))
        counter[0] += 1

    # 石头和灌木：贴着空地边缘的内圈，算是「森林的门口」
    for i in range(18):
        a = math.tau * i / 18 + rng.uniform(-0.08, 0.08)
        r = arena * rng.uniform(0.96, 1.05)
        place("rock", math.cos(a) * r, math.sin(a) * r, round(rng.uniform(0.85, 1.1), 2))
    for i in range(30):
        a = math.tau * i / 30 + rng.uniform(-0.1, 0.1)
        r = arena * rng.uniform(0.93, 1.08)
        place("bush", math.cos(a) * r, math.sin(a) * r, round(rng.uniform(0.85, 1.15), 2))

    # 阔叶树：三圈，从空地边一路铺到外面，形成有厚度的森林而不是一条线
    for ring, mult, count in ((0, 1.10, 46), (1, 1.32, 40), (2, 1.56, 34)):
        for i in range(count):
            a = math.tau * i / count + ring * 0.13 + rng.uniform(-0.05, 0.05)
            r = arena * mult * rng.uniform(0.94, 1.06)
            place("tree", math.cos(a) * r, math.sin(a) * r,
                  round(rng.uniform(0.9, 1.2), 2))

    # 针叶树：夹在阔叶树中间，打破整齐感
    for i in range(26):
        a = math.tau * i / 26 + 0.21 + rng.uniform(-0.06, 0.06)
        r = arena * rng.uniform(1.18, 1.5)
        place("pine", math.cos(a) * r, math.sin(a) * r, round(rng.uniform(0.85, 1.1), 2))

    return lines


def main():
    arena = float(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_ARENA
    src = MAIN.read_text(encoding="utf-8").split("\n")
    start = next(i for i, ln in enumerate(src) if ln.startswith('[node name="Props"'))
    end = next(i for i, ln in enumerate(src) if ln.startswith('[node name="CameraRig"'))
    out = src[:start] + build(arena) + [""] + src[end:]
    MAIN.write_text("\n".join(out), encoding="utf-8")
    print("空地半径 %.1f → 森林已重画（%d 件道具）"
          % (arena, len([ln for ln in out if 'parent="Props"' in ln])))


if __name__ == "__main__":
    main()
