"""各维度边界上的摆件。

产出 `assets/sprites/props/<id>.png`（96x128，脚底贴画布底部）。
和 tree / rock / bush 一样是像素画：硬边、1 像素深色描边、左上受光。
dimension_world.gd 会按维度表的 theme.prop 取这张图，沿空地边缘撒一圈。

用法：python3 tools/gen_dimension_props.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sprites" / "props"

W, H = 96, 128
OUTLINE = (30, 24, 38, 255)


def _c(rgb, a=255):
    return (rgb[0], rgb[1], rgb[2], a)


def _light(rgb, k=0.30):
    return tuple(min(255, int(v + (255 - v) * k)) for v in rgb[:3])


def _dark(rgb, k=0.30):
    return tuple(max(0, int(v * (1.0 - k))) for v in rgb[:3])


def _canvas():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _finish(img):
    px = img.load()
    body = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    opx = body.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] == 0:
                continue
            up = px[x, y - 1][3] if y > 0 else 0
            left = px[x - 1, y][3] if x > 0 else 0
            down = px[x, y + 1][3] if y < H - 1 else 0
            right = px[x + 1, y][3] if x < W - 1 else 0
            rgb = px[x, y][:3]
            if up == 0 or left == 0:
                opx[x, y] = _c(_light(rgb))
            elif down == 0 or right == 0:
                opx[x, y] = _c(_dark(rgb))
            else:
                opx[x, y] = px[x, y]
    edge = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    epx = edge.load()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and px[nx, ny][3] != 0:
                    epx[x, y] = OUTLINE
                    break
    return Image.alpha_composite(edge, body)


def _cactus(d):
    g = (78, 132, 78)
    d.rectangle([38, 30, 58, 127], fill=_c(g))
    d.rectangle([38, 30, 44, 127], fill=_c(_light(g, 0.22)))
    d.rectangle([16, 58, 30, 74], fill=_c(g))
    d.rectangle([16, 40, 30, 74], fill=_c(g))
    d.rectangle([16, 40, 22, 74], fill=_c(_light(g, 0.22)))
    d.rectangle([56, 46, 76, 62], fill=_c(g))
    d.rectangle([70, 62, 76, 90], fill=_c(g))
    for y in range(36, 122, 10):
        d.rectangle([44, y, 51, y + 1], fill=_c(_dark(g, 0.24)))


def _coral(d):
    a = (222, 118, 138)
    b = (240, 172, 128)
    d.rectangle([42, 70, 56, 127], fill=_c(b))
    for x0, y0, x1, y1 in ((18, 40, 32, 90), (62, 30, 78, 86),
                           (34, 52, 46, 100), (50, 56, 64, 104)):
        d.rectangle([x0, y0, x1, y1], fill=_c(a))
    d.rectangle([22, 26, 30, 46], fill=_c(a))
    d.rectangle([68, 18, 76, 36], fill=_c(a))
    d.ellipse([30, 12, 46, 30], fill=_c(b))
    for y in range(40, 100, 8):
        d.rectangle([20, y, 23, y + 2], fill=_c(_light(b, 0.2)))


def _mud_mound(d):
    m = (112, 92, 58)
    d.ellipse([6, 62, 90, 130], fill=_c(m))
    d.ellipse([22, 40, 74, 96], fill=_c(m))
    d.ellipse([30, 30, 62, 62], fill=_c(_light(m, 0.14)))
    for x, y, r in ((24, 74, 5), (58, 84, 6), (40, 100, 4)):
        d.ellipse([x - r, y - r, x + r, y + r], fill=_c(_dark(m, 0.22)))
    d.rectangle([20, 118, 78, 127], fill=_c(_dark(m, 0.3)))


def _lava_rock(d):
    k = (66, 54, 58)
    lava = (238, 116, 44)
    glow = (255, 196, 96)
    d.polygon([(10, 127), (16, 84), (34, 56), (62, 52), (84, 82), (88, 127)],
              fill=_c(k))
    d.polygon([(34, 56), (62, 52), (66, 66), (40, 70)], fill=_c(_light(k, 0.16)))
    d.polygon([(40, 70), (54, 68), (60, 92), (46, 104)], fill=_c(lava))
    d.polygon([(46, 82), (54, 80), (58, 96), (48, 100)], fill=_c(glow))
    d.line([(26, 96), (36, 112)], fill=_c(lava))
    d.rectangle([18, 120, 80, 127], fill=_c(_dark(k, 0.35)))


def _ice_spike(d):
    i_ = (168, 214, 240)
    il = (226, 246, 255)
    d.polygon([(48, 8), (66, 70), (58, 127), (38, 127), (30, 70)], fill=_c(i_))
    d.polygon([(48, 14), (58, 70), (48, 120), (40, 70)], fill=_c(il))
    d.polygon([(22, 46), (34, 92), (26, 127), (12, 127), (10, 88)], fill=_c(i_))
    d.polygon([(76, 56), (88, 96), (82, 127), (68, 127), (66, 94)], fill=_c(i_))
    d.polygon([(22, 50), (30, 92), (24, 118), (16, 90)], fill=_c(il))
    d.rectangle([8, 118, 90, 127], fill=_c(_dark(i_, 0.2)))


def _cloud_pillar(d):
    c = (236, 240, 250)
    cd = (186, 198, 220)
    for x0, y0, x1, y1 in ((14, 96, 82, 128), (20, 72, 78, 106),
                           (26, 52, 70, 84), (32, 34, 64, 64)):
        d.ellipse([x0, y0, x1, y1], fill=_c(c))
    for x0, y0, x1, y1 in ((18, 110, 80, 128), (28, 84, 72, 104),
                           (34, 62, 66, 78)):
        d.ellipse([x0, y0, x1, y1], fill=_c(cd))
    d.ellipse([34, 30, 62, 52], fill=_c(_light(c, 0.3)))


def _bone_pile(d):
    b = (226, 222, 204)
    bd = (176, 170, 150)
    d.ellipse([16, 96, 80, 128], fill=_c(bd))
    for y in (100, 110):
        d.rectangle([10, y, 86, y + 6], fill=_c(b))
        for x in (10, 78):
            d.ellipse([x - 2, y - 2, x + 10, y + 8], fill=_c(b))
    # 埋在骨头堆里的一个头骨
    d.ellipse([26, 40, 70, 82], fill=_c(b))
    d.rectangle([32, 74, 64, 100], fill=_c(b))
    d.rectangle([34, 54, 42, 63], fill=_c(OUTLINE))
    d.rectangle([54, 54, 62, 63], fill=_c(OUTLINE))
    d.polygon([(48, 68), (43, 74), (53, 74)], fill=_c(OUTLINE))
    for x in range(34, 63, 4):
        d.rectangle([x, 82, x + 1, 88], fill=_c(bd))
    # 旁边支棱出来的两根骨头
    d.polygon([(8, 78), (20, 96), (14, 100), (2, 84)], fill=_c(b))
    d.polygon([(86, 60), (74, 82), (80, 86), (92, 66)], fill=_c(b))


PROPS = {
    "cactus": _cactus,
    "coral": _coral,
    "mud_mound": _mud_mound,
    "lava_rock": _lava_rock,
    "ice_spike": _ice_spike,
    "cloud_pillar": _cloud_pillar,
    "bone_pile": _bone_pile,
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, draw in PROPS.items():
        img, d = _canvas()
        draw(d)
        _finish(img).save(OUT / f"{name}.png")
        print(f"wrote props/{name}.png")


if __name__ == "__main__":
    main()
