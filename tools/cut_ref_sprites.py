"""从参考图里抠出五个角色。

参考图是商业游戏截图，抠出来的图**只作本地原型临时素材**，发布前必须换。

难点在于：背景是复杂的石墙石地板，而且
* 人物会切到裁剪框的边上（法杖、袍摆），那些颜色如果被当成背景参考色，
  整个人都会被判成背景；
* 五个人互相压着，裁剪框必然切到邻居。

所以做了三件事：
1. 边框取样先**聚类**，只保留占比大的几类当背景 —— 人物切边的零碎颜色会被丢掉
2. 只保留**最大连通块**，零散杂质自动消失
3. 对压到别人的地方加**排除矩形**，直接判成背景

用法：python3 tools/cut_ref_sprites.py
"""
from collections import deque
from pathlib import Path

from PIL import Image, ImageFilter

SRC = Path("/Users/Admin/Downloads/image_550515119001716.png")
OUT = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "ui"

BOXES = {
    "ice":    (52, 38, 228, 332),
    "wind":   (122, 238, 312, 508),
    "fire":   (382, 132, 612, 468),
    "nun":    (558, 138, 712, 422),
    "arcane": (742, 158, 922, 468),
}
# 站在灰石台上 / 被红袍压着的两位，背景和人物同色，阈值要收紧
TIGHT = {"ice", "nun"}
# 局部矩形，里面的像素一律当背景（去邻居的碎片）
EXCLUDE = {
    "ice":  [(78, 195, 260, 320)],
    "wind": [(0, 0, 48, 40)],
    "nun":  [(0, 0, 52, 300), (146, 0, 170, 300)],
}


def cluster(samples, merge=48.0, min_share=0.04):
    groups = []
    for s in samples:
        for g in groups:
            if (s[0]-g[0][0])**2 + (s[1]-g[0][1])**2 + (s[2]-g[0][2])**2 < merge*merge:
                g[1].append(s)
                break
        else:
            groups.append([s, [s]])
    groups.sort(key=lambda t: -len(t[1]))
    need = len(samples) * min_share
    return [c for c, n in [(g[0], len(g[1])) for g in groups] if n >= need]


def largest(mask, w, h):
    seen = bytearray(w*h)
    best = []
    for sy in range(h):
        for sx in range(w):
            i = sy*w + sx
            if not mask[i] or seen[i]:
                continue
            comp, q = [], deque([(sx, sy)])
            seen[i] = 1
            while q:
                x, y = q.popleft()
                comp.append((x, y))
                for nx, ny in ((x+1, y), (x-1, y), (x, y+1), (x, y-1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny*w + nx
                        if mask[j] and not seen[j]:
                            seen[j] = 1
                            q.append((nx, ny))
            if len(comp) > len(best):
                best = comp
    return best


def main() -> None:
    src = Image.open(SRC).convert("RGB")
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (x0, y0, x1, y1) in BOXES.items():
        crop = src.crop((x0, y0, x1, y1)).convert("RGBA")
        w, h = crop.size
        p = crop.load()
        samples = ([p[x, 2][:3] for x in range(0, w, 2)]
                   + [p[x, h-3][:3] for x in range(0, w, 2)])
        refs = cluster(samples)
        dist = 700 if name in TIGHT else 1400
        gray_ok = name not in TIGHT
        fg = bytearray(w*h)
        for y in range(h):
            for x in range(w):
                if any(ex <= x < ex2 and ey <= y < ey2
                       for ex, ey, ex2, ey2 in EXCLUDE.get(name, [])):
                    continue
                c = p[x, y][:3]
                mx, mn = max(c), min(c)
                sat = 0 if mx == 0 else (mx - mn) / mx
                bg = gray_ok and sat < 0.20 and mn > 45
                if not bg:
                    for ref in refs:
                        if (c[0]-ref[0])**2 + (c[1]-ref[1])**2 + (c[2]-ref[2])**2 < dist:
                            bg = True
                            break
                if not bg:
                    fg[y*w + x] = 1
        keep = largest(fg, w, h)
        m = Image.new("L", (w, h), 0)
        mp = m.load()
        for (x, y) in keep:
            mp[x, y] = 255
        m = m.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
        crop.putalpha(m)
        bb = m.getbbox()
        if bb:
            crop = crop.crop(bb)
        crop.save(OUT / f"ref_hero_{name}.png")
        print(f"{name}: {crop.size}")


if __name__ == "__main__":
    main()
