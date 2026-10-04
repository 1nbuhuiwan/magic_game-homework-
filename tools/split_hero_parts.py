"""把整张立绘拆成"身体 / 腿"两片（方案 B 的第一步）。
→ assets/sprites/hero_parts/<属性>_body.png 和 _legs.png

切点是袍摆那一行：袍摆以下就是靴子，把它们单独切出来，
腿就能绕袍摆摆动，走路才有迈步而不是整体颠。

被挡住的袍子怎么办：把袍子最下面十行纵向拉伸铺到切点以下，
补出一截下摆，腿摆动时露出的缝就被盖住了。这是方案 B 里"补画"的
第一步 —— 用像素数据直接延伸，不用手估。

⚠️ 立绘来自参考图（商业游戏截图），只作本地原型临时素材。
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "sprites" / "hero"
DST = ROOT / "assets" / "sprites" / "hero_parts"

# 每种属性对应的袍摆行（不同立绘高度不同，得分别量）
HEM = {"fire": 240, "ice": 168, "wind": 186, "arcane": 186}
EXTEND = 30


def main() -> None:
    DST.mkdir(parents=True, exist_ok=True)
    for element, hem in HEM.items():
        path = SRC / f"{element}.png"
        if not path.exists():
            continue
        im = Image.open(path).convert("RGBA")
        w, h = im.size
        px = im.load()
        body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        bp = body.load()
        legs = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        lp = legs.load()
        for y in range(h):
            for x in range(w):
                if y < hem:
                    bp[x, y] = px[x, y]
                elif px[x, y][3] > 20:
                    lp[x, y] = px[x, y]
        # 袍摆往下补一截，盖住腿摆动时的缝
        for y in range(hem, min(h, hem + EXTEND)):
            t = (y - hem) / float(EXTEND)
            sy = max(0, min(h - 1, int(hem - 1 - t * 8)))
            for x in range(w):
                c = px[x, sy]
                if c[3] > 20:
                    bp[x, y] = c
        body.save(DST / f"{element}_body.png")
        legs.save(DST / f"{element}_legs.png")
        print(f"{element}: 切点 y={hem}")


if __name__ == "__main__":
    main()
