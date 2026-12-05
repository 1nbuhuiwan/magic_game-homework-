"""清掉护法帧里"下一格雕像"的切片溢出。

交付的 112×112 帧是从拼版上按网格切的，很多帧的**最底下一行**带着下一格雕像的
头顶/光环（用户 2026-12-05 报"护法下面还有半张另一帧的贴图"）。

判定：帧内最大的连通域是"身体"，其余连通域里**碰到最后一行（y=111）**的都算切片溢出，
清成透明。判定不依赖坐标，三套变体（火/霜/风）都能跑；幂等，可重复执行。

用法：python3 tools/fix_guardian_bleed.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DIRS = [
    ROOT / "assets/sprites/monsters/guardian",
    ROOT / "assets/sprites/monsters/guardian/frost",
    ROOT / "assets/sprites/monsters/guardian/wind",
]
ALPHA_MIN = 16


def components(alpha: list[list[int]], w: int, h: int) -> list[list[tuple[int, int]]]:
    seen = [[False] * w for _ in range(h)]
    out: list[list[tuple[int, int]]] = []
    for y in range(h):
        for x in range(w):
            if seen[y][x] or not alpha[y][x]:
                continue
            stack = [(x, y)]
            seen[y][x] = True
            comp: list[tuple[int, int]] = []
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and alpha[ny][nx]:
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            out.append(comp)
    return out


def main() -> None:
    total = 0
    for folder in DIRS:
        for path in sorted(folder.glob("*.png")):
            im = Image.open(path).convert("RGBA")
            w, h = im.size
            a = im.split()[3]
            alpha = [[1 if a.getpixel((x, y)) > ALPHA_MIN else 0 for x in range(w)] for y in range(h)]
            comps = components(alpha, w, h)
            if len(comps) <= 1:
                continue
            body = max(comps, key=len)
            px = im.load()
            cleared = 0
            for comp in comps:
                if comp is body:
                    continue
                if max(y for _, y in comp) < h - 1:
                    continue          # 没碰到最后一行：是画面里的碎块/特效，保留
                for x, y in comp:
                    px[x, y] = (0, 0, 0, 0)
                    cleared += 1
            if cleared:
                im.save(path)
                total += cleared
                print("%-48s cleared %d px" % (str(path.relative_to(ROOT)), cleared))
    print("done, cleared %d px" % total)


if __name__ == "__main__":
    main()
