"""法师立绘 + 游戏内分件，**同一份代码生成**，保证两边一模一样。

两个关键技术：

1. **超采样再二值化**。以前直接用多边形在目标尺寸上画，斜边全是台阶。
   现在在 4 倍画布上画、LANCZOS 缩回来、再把 alpha 二值化 ——
   轮廓变圆润了，但每个像素依然是实心的，不会糊。

2. **立绘 = 把分件按顺序叠起来**。所以游戏里那套分件拼出来，
   和菜单里的立绘是同一张图，不存在"菜单里好看、游戏里走形"。

尺寸：96x132（比上一版 64x88 大一圈半），脚底在第 129 行。

用法：由 tools/gen_art_pixel.py 和 gen_art.py 调用。
"""

from PIL import Image, ImageDraw

SS = 4                      # 超采样倍数
# 形状按"作者空间" 96x132 写，渲染时放大到 160x220。
# 这样老坐标不用重写，细节又可以用小数坐标表达得更细。
AUTHOR_W, AUTHOR_H = 96.0, 132.0
W, H = 160, 220             # 实际画布
K = W / AUTHOR_W            # 放大系数 ≈ 1.667
FOOT_ROW = 129.0            # 脚底
CENTER_COL = 48.0           # 角色中轴

# 各关节在画布上的行号（从上往下数）
HAT_BASE = 33.0
NECK = 60.0
SHOULDER = 69.0
TORSO_BOTTOM = 120.0
HIP = 111.0
STAFF_GRIP = 87.0

# 左右间距（相对中轴）
ARM_SPREAD = 19.5
LEG_SPREAD = 12.0

PALETTES = {
    "fire": {"robe": (200, 84, 60), "trim": (252, 190, 108), "beard": (216, 130, 64),
             "boot": (104, 62, 44), "wood": (140, 98, 60)},
    "ice": {"robe": (110, 160, 216), "trim": (208, 238, 255), "beard": (230, 240, 250),
            "boot": (62, 80, 114), "wood": (128, 92, 58)},
    "wind": {"robe": (96, 186, 168), "trim": (198, 248, 234), "beard": (170, 158, 98),
             "boot": (58, 92, 88), "wood": (132, 96, 60)},
    "arcane": {"robe": (94, 84, 182), "trim": (170, 154, 242), "beard": (198, 192, 212),
               "boot": (62, 50, 92), "wood": (122, 88, 62)},
}

SKIN = (242, 206, 166)
OUTLINE = (30, 24, 38)


def tones(base):
    """一个颜色拆成五档：最暗 / 暗 / 中 / 亮 / 最亮。"""
    return (tuple(max(0, int(c * 0.50)) for c in base),
            tuple(max(0, int(c * 0.72)) for c in base),
            tuple(base),
            tuple(min(255, int(c * 1.20)) for c in base),
            tuple(min(255, int(c * 1.40)) for c in base))


def _px(c, a=255):
    return (c[0], c[1], c[2], a)


def render(w: int, h: int, draw_fn) -> Image.Image:
    """在 4 倍画布上画，缩回来，alpha 二值化 —— 平滑轮廓 + 硬边像素。"""
    big = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(big), SS)
    small = big.resize((w, h), Image.LANCZOS)
    px = small.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return small


def _poly(d, ss, pts, color):
    d.polygon([(round(x * K * ss), round(y * K * ss)) for x, y in pts], fill=_px(color))


def _ell(d, ss, x0, y0, x1, y1, color):
    d.ellipse((round(x0 * K * ss), round(y0 * K * ss),
               round(x1 * K * ss) - 1, round(y1 * K * ss) - 1), fill=_px(color))


def _line(d, ss, pts, color, width=1.0):
    d.line([(round(x * K * ss), round(y * K * ss)) for x, y in pts],
           fill=_px(color), width=max(1, int(width * K * ss)))


# ── 各部位 ─────────────────────────────────────────────────────────────
# 每个函数都在自己的小画布上画，并且**枢轴在自己画布的正中心线上**。

ARM_W, ARM_H = round(30 * K), round(46 * K)
LEG_W, LEG_H = round(28 * K), round(26 * K)
STAFF_W, STAFF_H = round(28 * K), round(122 * K)


def part_arm(p) -> Image.Image:
    R, O = tones(p["robe"]), OUTLINE
    S = tones(SKIN)

    def draw(d, ss):
        _line(d, ss, [(10, 1), (21, 1), (22, 24), (20, 26), (10, 26), (8, 24), (9, 1)], O)
        _poly(d, ss, [(10, 2), (20, 2), (21, 24), (19, 25), (10, 25), (9, 24), (10, 2)], R[2])
        _poly(d, ss, [(10, 2), (13, 2), (12, 24), (10, 24), (9, 24)], R[3])
        _poly(d, ss, [(18, 3), (20, 3), (21, 24), (19, 25), (18, 24)], R[0])
        _line(d, ss, [(13, 4), (12, 14)], R[4])
        _line(d, ss, [(12, 15), (11, 23)], R[1])
        # 袖口
        _poly(d, ss, [(8, 23), (22, 23), (22, 29), (8, 29)], O)
        _poly(d, ss, [(9, 24), (21, 24), (21, 28), (9, 28)], R[0])
        _line(d, ss, [(9, 24), (21, 24)], R[2])
        # 手
        _line(d, ss, [(8, 28), (22, 28), (23, 43), (20, 45), (9, 45), (7, 43), (8, 28)], O)
        _poly(d, ss, [(9, 29), (21, 29), (22, 43), (19, 44), (9, 44), (8, 43), (9, 29)], S[2])
        _poly(d, ss, [(9, 29), (14, 29), (13, 44), (9, 44), (8, 43)], S[3])
        _poly(d, ss, [(19, 30), (21, 30), (22, 43), (19, 44)], S[1])
        # 手指：三道分隔线，手才不是一块肉
        _line(d, ss, [(15, 31), (14, 43)], S[0])
        _line(d, ss, [(17, 35), (16.5, 43)], S[0], 0.7)
        _line(d, ss, [(12, 33), (17, 33)], S[0])   # 拇指
        _line(d, ss, [(9.5, 30), (9.5, 43)], S[4], 0.7)
        _poly(d, ss, [(9, 29), (11, 29), (10, 34), (9, 34)], S[4])

    return render(ARM_W, ARM_H, draw)


def part_leg(p) -> Image.Image:
    B, O = tones(p["boot"]), OUTLINE

    def draw(d, ss):
        _line(d, ss, [(3, 1), (22, 1), (25, 18), (23, 22), (2, 22), (0, 18), (3, 1)], O)
        _poly(d, ss, [(4, 2), (21, 2), (24, 18), (22, 21), (3, 21), (1, 18), (4, 2)], B[2])
        _poly(d, ss, [(4, 2), (9, 2), (8, 21), (3, 21), (1, 18)], B[3])
        _poly(d, ss, [(16, 3), (21, 3), (24, 18), (22, 21), (16, 21)], B[1])
        _poly(d, ss, [(19, 4), (21, 4), (24, 18), (22, 21), (19, 21)], B[0])
        _poly(d, ss, [(0, 18), (25, 18), (25, 22), (0, 22)], B[0])
        _line(d, ss, [(1, 19), (24, 19)], B[1])

    return render(LEG_W, LEG_H, draw)


def part_staff(p) -> Image.Image:
    Wd, T, O = tones(p["wood"]), tones(p["trim"]), OUTLINE

    def draw(d, ss):
        _poly(d, ss, [(12, 20), (16, 20), (17, STAFF_GRIP + 30), (11, STAFF_GRIP + 30)], O)
        _poly(d, ss, [(12, 21), (15, 21), (16, STAFF_GRIP + 29), (12, STAFF_GRIP + 29)], Wd[2])
        _poly(d, ss, [(12, 21), (13, 21), (13, STAFF_GRIP + 29), (12, STAFF_GRIP + 29)], Wd[4])
        _poly(d, ss, [(15, 22), (16, 22), (16, STAFF_GRIP + 29), (15, STAFF_GRIP + 29)], Wd[0])
        for i, y in enumerate(range(26, int(STAFF_GRIP) + 26, 9)):
            _poly(d, ss, [(10, y), (18, y), (18, y + 3), (10, y + 3)], Wd[4] if i % 2 else T[1])
            _line(d, ss, [(10, y + 3), (18, y + 3)], Wd[0])
        # 杖头：木托 + 晶体
        _poly(d, ss, [(12, 12), (16, 12), (19, 18), (16, 24), (12, 24), (9, 18)], O)
        _poly(d, ss, [(12, 13), (16, 13), (18, 18), (16, 23), (12, 23), (10, 18)], Wd[1])
        _poly(d, ss, [(8, 2), (20, 2), (23, 12), (20, 22), (8, 22), (5, 12)], O)
        _poly(d, ss, [(9, 3), (19, 3), (22, 12), (19, 21), (9, 21), (6, 12)], T[2])
        _poly(d, ss, [(12, 4), (19, 4), (21, 12), (19, 20), (12, 20)], T[3])
        _poly(d, ss, [(10, 6), (14, 6), (15, 12), (13, 18), (10, 18), (8, 12)], (255, 255, 255))
        _line(d, ss, [(11, 7), (10, 12)], (255, 255, 255))

    return render(STAFF_W, STAFF_H, draw)


def part_torso(p) -> Image.Image:
    """长袍。画布 96x132，枢轴（下摆）在第 120 行、中轴第 48 列。"""
    R, T, O = tones(p["robe"]), tones(p["trim"]), OUTLINE
    S = tones(SKIN)

    def draw(d, ss):
        _poly(d, ss, [(30, 62), (66, 62), (76, 120), (20, 120)], O)
        _poly(d, ss, [(31, 63), (65, 63), (74, 119), (22, 119)], R[2])
        _poly(d, ss, [(48, 63), (65, 63), (74, 119), (48, 119)], R[1])
        _poly(d, ss, [(62, 66), (74, 119), (48, 119), (56, 70)], R[0])
        _poly(d, ss, [(31, 63), (44, 63), (38, 119), (22, 119)], R[3])
        _poly(d, ss, [(31, 63), (36, 63), (30, 90), (24, 119)], R[4])
        # 领口
        _poly(d, ss, [(38, 62), (58, 62), (48, 76)], O)
        _poly(d, ss, [(40, 63), (56, 63), (48, 74)], T[1])
        # 衣褶：两段折线，带一点弧度
        for fx, fy in ((39, 76), (35, 94), (43, 106)):
            _line(d, ss, [(fx, fy), (fx - 2, fy + 8), (fx - 3, fy + 15)], R[1])
        _line(d, ss, [(59, 74), (62, 92), (65, 108)], R[1])
        _line(d, ss, [(62, 92), (66, 110)], R[0])
        # 缝线：沿袍身两侧各走一道虚线
        for i in range(9):
            y = 68 + i * 5
            _line(d, ss, [(33 - i * 0.8, y), (33 - i * 0.8, y + 3)], T[3], 0.6)
            _line(d, ss, [(63 + i * 0.9, y), (63 + i * 0.9, y + 3)], T[3], 0.6)
        # 下摆
        _poly(d, ss, [(20, 112), (76, 112), (76, 120), (20, 120)], T[1])
        _poly(d, ss, [(20, 112), (76, 112), (76, 115), (20, 115)], T[3])
        # 腰带 + 带扣
        _poly(d, ss, [(27, 84), (69, 84), (69, 92), (27, 92)], T[0])
        _poly(d, ss, [(27, 84), (69, 84), (69, 86), (27, 86)], T[2])
        _poly(d, ss, [(43, 82), (53, 82), (53, 94), (43, 94)], T[3])
        _poly(d, ss, [(45, 85), (51, 85), (51, 91), (45, 91)], T[0])
        # 胸前符文
        for i, y in enumerate((68, 74)):
            _poly(d, ss, [(44 - i * 4, y), (52 + i * 4, y), (52 + i * 4, y + 2),
                          (44 - i * 4, y + 2)], T[4])
        # 肩头：盖住手臂接缝
        _ell(d, ss, 26, 60, 44, 76, R[1])
        _ell(d, ss, 52, 60, 70, 76, R[0])
        _ell(d, ss, 28, 61, 43, 74, R[3])

    return render(W, H, draw)


def part_head(p) -> Image.Image:
    """头和胡子。枢轴（脖子）在第 60 行。"""
    B, O = tones(p["beard"]), OUTLINE
    S = tones(SKIN)

    def draw(d, ss):
        # 胡子
        _poly(d, ss, [(30, 48), (66, 48), (70, 62), (64, 74), (48, 80), (32, 74), (26, 62)], O)
        _poly(d, ss, [(31, 49), (65, 49), (68, 62), (62, 72), (48, 77), (34, 72), (28, 62)], B[2])
        _poly(d, ss, [(31, 49), (45, 49), (42, 72), (34, 72), (28, 62)], B[3])
        _poly(d, ss, [(55, 52), (68, 62), (62, 72), (55, 75)], B[1])
        _poly(d, ss, [(60, 56), (68, 62), (62, 72), (60, 73)], B[0])
        # 胡须：分成长短两组，长短交错才不会像梳子
        for bx, depth in ((36, 68), (43, 66), (50, 68), (57, 66), (63, 63)):
            _line(d, ss, [(bx, 56), (bx - 2, depth)], B[1])
            _line(d, ss, [(bx + 1, 58), (bx, depth - 5)], B[0], 0.6)
        for bx in (39.5, 46.5, 53.5, 60):
            _line(d, ss, [(bx, 54), (bx - 1, 62)], B[4], 0.6)
        _line(d, ss, [(34, 52), (32, 62)], B[4])
        # 脸
        _poly(d, ss, [(30, 30), (66, 30), (69, 48), (64, 58), (32, 58), (27, 48)], O)
        _poly(d, ss, [(31, 31), (65, 31), (67, 47), (62, 56), (34, 56), (29, 47)], S[2])
        _poly(d, ss, [(48, 31), (65, 31), (67, 47), (62, 56), (48, 56)], S[1])
        _poly(d, ss, [(31, 31), (43, 31), (40, 56), (34, 56), (29, 47)], S[3])
        _line(d, ss, [(31, 34), (30, 46)], S[4])
        # 眉毛：一高一低，看着有点脾气
        _poly(d, ss, [(35, 38), (45, 37), (45, 40), (35, 41)], O)
        _poly(d, ss, [(51, 37), (61, 38), (61, 41), (51, 40)], O)
        # 眼睛
        _poly(d, ss, [(35, 42), (45, 42), (45, 48), (35, 48)], (250, 250, 252))
        _poly(d, ss, [(51, 42), (61, 42), (61, 48), (51, 48)], (250, 250, 252))
        _poly(d, ss, [(38, 42), (43, 42), (43, 48), (38, 48)], (44, 34, 52))
        _poly(d, ss, [(53, 42), (58, 42), (58, 48), (53, 48)], (44, 34, 52))
        _poly(d, ss, [(39, 43), (41, 43), (41, 45), (39, 45)], (255, 255, 255))
        _poly(d, ss, [(54, 43), (56, 43), (56, 45), (54, 45)], (255, 255, 255))
        # 鼻子
        _poly(d, ss, [(46, 44), (50, 44), (50, 51), (46, 51)], S[1])
        _line(d, ss, [(46, 51), (50, 51)], S[0])

    return render(W, H, draw)


def part_hat(p) -> Image.Image:
    """尖帽。枢轴（帽檐底）在第 33 行。"""
    hat = tuple(int(c * 0.90) for c in p["robe"])
    Hh, T, O = tones(hat), tones(p["trim"]), OUTLINE

    def draw(d, ss):
        _poly(d, ss, [(48, 0), (41, 10), (36, 24), (60, 24), (55, 10), (51, 3)], O)
        _poly(d, ss, [(48, 1), (42, 10), (38, 22), (58, 22), (53, 10), (50, 4)], Hh[2])
        _poly(d, ss, [(50, 3), (55, 10), (58, 22), (50, 22)], Hh[1])
        _poly(d, ss, [(55, 12), (58, 22), (52, 22)], Hh[0])
        _poly(d, ss, [(46, 2), (42, 11), (38, 22), (45, 22)], Hh[4])
        # 帽檐：椭圆，比多边形圆得多
        _ell(d, ss, 12, 22, 84, 40, O)
        _ell(d, ss, 13, 23, 83, 38, Hh[2])
        _ell(d, ss, 48, 23, 83, 38, Hh[1])
        _ell(d, ss, 62, 26, 83, 37, Hh[0])
        _ell(d, ss, 13, 23, 40, 38, Hh[4])
        # 帽褶：两道弧线，帽子才不是个光锥
        _line(d, ss, [(44, 6), (42, 14), (41, 21)], Hh[0], 0.8)
        _line(d, ss, [(53, 8), (55, 15), (56, 21)], Hh[0], 0.8)
        _line(d, ss, [(46, 4), (45, 12)], Hh[4], 0.7)
        # 帽带
        _poly(d, ss, [(22, 27), (74, 27), (74, 32), (22, 32)], T[1])
        _poly(d, ss, [(22, 27), (74, 27), (74, 29), (22, 29)], T[3])
        _poly(d, ss, [(45, 26), (51, 26), (51, 33), (45, 33)], T[4])

    return render(W, H, draw)


def hero(p) -> Image.Image:
    """立绘 = 把分件按画序叠起来。所以它和游戏内拼出来的是同一张图。

    注意每个部件的"原点"要按画布中心和关节反推 —— 画布放大了，
    这些位置也必须跟着 ×K，否则部件会全部挤在一起。
    """
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    staff, arm, leg = part_staff(p), part_arm(p), part_leg(p)
    torso, head, hat = part_torso(p), part_head(p), part_hat(p)

    def place(img, ox, oy):
        out.alpha_composite(img, (int(round(ox * K)), int(round(oy * K))))

    leg_cx = LEG_W / 2.0 / K      # 腿部画布的作者空间半宽
    arm_cx = ARM_W / 2.0 / K
    staff_cx = STAFF_W / 2.0 / K

    # 法杖：握把（局部 STAFF_GRIP 行）对到立绘的握把位置
    place(staff, (CENTER_COL - 29.0) - staff_cx, STAFF_GRIP - STAFF_GRIP)
    # 后腿 / 后手（镜像）
    place(leg.transpose(Image.FLIP_LEFT_RIGHT),
          (CENTER_COL + LEG_SPREAD) - leg_cx, HIP)
    place(arm.transpose(Image.FLIP_LEFT_RIGHT),
          (CENTER_COL + ARM_SPREAD) - arm_cx, SHOULDER)
    place(torso, 0.0, 0.0)
    place(leg, (CENTER_COL - LEG_SPREAD) - leg_cx, HIP)
    place(head, 0.0, 0.0)
    place(hat, 0.0, 0.0)
    place(arm, (CENTER_COL - ARM_SPREAD) - arm_cx, SHOULDER)
    return out


def generate(char_dir, ui_dir) -> None:
    for name, p in PALETTES.items():
        folder = char_dir / name
        folder.mkdir(parents=True, exist_ok=True)
        for part, img in (("arm", part_arm(p)), ("leg", part_leg(p)),
                          ("staff", part_staff(p)), ("torso", part_torso(p)),
                          ("head", part_head(p)), ("hat", part_hat(p))):
            img.save(folder / f"{part}.png")
        hero(p).save(ui_dir / f"hero_{name}.png")
        print(f"wrote char/{name}/ + hero_{name}.png")
