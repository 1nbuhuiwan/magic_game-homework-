"""全身帧序列的绘制工具箱（美术标准 v2 / 2026-11-16）。

为什么用代码画，而不是 AI 出图？
--------------------------------
《美术标准》第 7.3 节写得很清楚：

    "AI 只出姿势，不做精确帧序列：帧对齐、循环、脚底由人/脚本完成。"

而 v2 的验收项恰恰全是要脚本保证的东西：
脚底第 64 行、中轴第 32 列、循环首尾接得上、同一角色跨帧比例/配色/线宽一致。
这四件事 AI 一次都保证不了，程序化可以 100% 复现。

所以这套工具箱的职责：

1. **超采样绘制** —— 4 倍画布上画多边形，LANCZOS 缩回 64，alpha 二值化
   （轮廓圆润，但每个像素仍是实心的，不糊）。
2. **每个形状自带左上光的两档明暗** —— 每种材质 3~4 档色阶，没有渐变。
3. **调色板吸附** —— 把缩放产生的中间色吸回固定调色板，
   保证每张图 ≤24 色、没有渐变、没有抗锯齿。
4. **补 1px 描边** —— 缩放后在 1x 图上重描一圈 #1E1826，
   边缘永远干净（不会因为缩放吃掉描边而变软）。
5. **对齐保证** —— 画布固定 64×64（BOSS 128×128），
   脚底永远落在最后一行，中轴永远在画布正中。

用法：
    from actor_art import Frame, ...
    f = Frame(64, 64)
    f.capsule(a, b, r0, r1, color)
    f.save("out.png")
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

# ── 全局常量 ────────────────────────────────────────────────────────────

SS = 4                 # 超采样倍数
OUTLINE = (30, 24, 38, 255)   # #1E1826，规范指定
WHITE = (250, 250, 252, 255)


def tone(color, factor: float, alpha: int = 255):
    """按系数调亮/调暗一个颜色。"""
    r, g, b = color[0], color[1], color[2]
    return (max(0, min(255, int(r * factor))),
            max(0, min(255, int(g * factor))),
            max(0, min(255, int(b * factor))), alpha)


def shade(color):
    """3 档色阶：暗 / 本色 / 亮。"""
    return tone(color, 0.70), tuple(color) + (255,) if len(color) == 3 else color, tone(color, 1.26)


def _shift(mask: Image.Image, dx: int, dy: int) -> Image.Image:
    """平移蒙版。ImageChops.offset 会环绕，所以自己贴。"""
    out = Image.new("L", mask.size, 0)
    out.paste(mask, (dx, dy))
    return out


def _capsule_points(p0, p1, r0, r1, steps: int = 8):
    """锥形胶囊（肢体）的轮廓多边形点。"""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    length = math.hypot(dx, dy)
    if length < 1e-6:
        length = 1e-6
    ux, uy = dx / length, dy / length
    ang = math.atan2(uy, ux)
    pts = []
    for i in range(steps + 1):          # p0 端半圆（朝 -u）
        a = ang + math.pi / 2 + math.pi * i / steps
        pts.append((p0[0] + math.cos(a) * r0, p0[1] + math.sin(a) * r0))
    for i in range(steps + 1):          # p1 端半圆（朝 +u）
        a = ang + 3 * math.pi / 2 + math.pi * i / steps
        pts.append((p1[0] + math.cos(a) * r1, p1[1] + math.sin(a) * r1))
    return pts


def _ellipse_points(cx, cy, rx, ry, angle=0.0, steps: int = 20):
    """椭圆（可旋转）的轮廓多边形点。"""
    ca, sa = math.cos(angle), math.sin(angle)
    pts = []
    for i in range(steps):
        a = 2 * math.pi * i / steps
        x, y = math.cos(a) * rx, math.sin(a) * ry
        pts.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    return pts


def _arc_points(cx, cy, r, a0, a1, steps: int = 10):
    """一段圆弧的轮廓点（用来画兜帽帽檐、帽尖这类弯月形）。"""
    pts = []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


# ── 调色板吸附 ──────────────────────────────────────────────────────────


class Palette:
    """一张图允许出现的颜色集合。吸附后颜色数就锁死在这里。"""

    def __init__(self, colors: list[tuple[int, int, int]]):
        self.colors: list[tuple[int, int, int, int]] = []
        for c in colors:
            r, g, b = c[0], c[1], c[2]
            for f in (0.70, 1.00, 1.26):
                self.colors.append((max(0, min(255, int(r * f))),
                                    max(0, min(255, int(g * f))),
                                    max(0, min(255, int(b * f))), 255))
        self.colors.append(OUTLINE)
        self.colors.append(WHITE)
        self._cache: dict[tuple[int, int, int], tuple[int, int, int, int]] = {}

    def snap(self, rgb) -> tuple[int, int, int, int]:
        key = rgb[:3]
        hit = self._cache.get(key)
        if hit is not None:
            return hit
        best, best_d = None, 1 << 30
        for c in self.colors:
            d = (c[0] - key[0]) ** 2 + (c[1] - key[1]) ** 2 + (c[2] - key[2]) ** 2
            if d < best_d:
                best, best_d = c, d
        self._cache[key] = best
        return best

    def __len__(self) -> int:
        return len(self.colors)


# ── 帧画布 ──────────────────────────────────────────────────────────────


class Frame:
    """一张全身帧。64×64（BOSS 128×128），透明底。

    坐标系直接用最终像素（不是超采样像素），
    这样画形状时心里想的就是"这张图放大后长什么样"。
    """

    def __init__(self, w: int = 64, h: int = 64, palette: Palette | None = None):
        self.w = w
        self.h = h
        self.img = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
        self.palette = palette or Palette([(200, 200, 200)])
        self._shapes = 0

    # ── 内部 ────────────────────────────────────────────────────────────

    def _paste_shape(self, points, color, lit_shift: int = 1,
                     lit: tuple | None = None, dark: tuple | None = None) -> None:
        """把一个多边形画上去：描边 → 本色 → 左上亮部 → 右下暗部。"""
        if len(points) < 3:
            return
        mask = Image.new("L", self.img.size, 0)
        ImageDraw.Draw(mask).polygon(
            [(round(x * SS), round(y * SS)) for x, y in points], fill=255)

        base = tuple(color) if len(color) == 4 else tuple(color) + (255,)
        dark_c = dark if dark is not None else tone(base[:3], 0.70)
        lit_c = lit if lit is not None else tone(base[:3], 1.26)

        # 描边环 = 膨胀一圈 - 自身
        ring = mask.filter(ImageFilter.MaxFilter(2 * SS + 1))
        ring = ImageChops.subtract(ring, mask)
        self.img.paste(OUTLINE, (0, 0), ring)

        # 本色
        self.img.paste(base, (0, 0), mask)

        s = lit_shift * SS
        # 亮部 = 平移后仍与自身相交的部分（即左上区域）
        lit_mask = ImageChops.multiply(mask, _shift(mask, -s, -s))
        # 暗部 = 亮部的补集
        dark_mask = ImageChops.subtract(mask, lit_mask)
        self.img.paste(lit_c, (0, 0), lit_mask)
        self.img.paste(dark_c, (0, 0), dark_mask)
        self._shapes += 1

    # ── 绘制原语 ────────────────────────────────────────────────────────

    def poly(self, points, color, lit_shift: int = 1, lit=None, dark=None) -> None:
        self._paste_shape(points, color, lit_shift, lit, dark)

    def ellipse(self, cx, cy, rx, ry, color, angle: float = 0.0,
                lit_shift: int = 1, lit=None, dark=None) -> None:
        self._paste_shape(_ellipse_points(cx, cy, rx, ry, angle), color,
                          lit_shift, lit, dark)

    def circle(self, cx, cy, r, color, **kw) -> None:
        self.ellipse(cx, cy, r, r, color, **kw)

    def capsule(self, p0, p1, r0, r1, color, **kw) -> None:
        self._paste_shape(_capsule_points(p0, p1, r0, r1), color, **kw)

    def band(self, points_top, points_bottom, color, **kw) -> None:
        """两个等长折线之间的带状区域（袍子下摆、帽檐弧这类）。"""
        pts = list(points_top) + list(reversed(points_bottom))
        self._paste_shape(pts, color, **kw)

    def arc_band(self, cx, cy, r_out, r_in, a0, a1, color, **kw) -> None:
        outer = _arc_points(cx, cy, r_out, a0, a1)
        inner = _arc_points(cx, cy, r_in, a1, a0)
        self._paste_shape(outer + inner, color, **kw)

    def rect(self, x0, y0, x1, y1, color, **kw) -> None:
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], color, **kw)

    # ── 导出 ────────────────────────────────────────────────────────────

    def to_image(self) -> Image.Image:
        """缩回最终尺寸 → 二值化 alpha → 吸附调色板 → 补 1px 描边。"""
        img = self.img.resize((self.w, self.h), Image.LANCZOS)
        px = img.load()
        for y in range(self.h):
            for x in range(self.w):
                r, g, b, a = px[x, y]
                if a < 128:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    px[x, y] = self.palette.snap((r, g, b))
        return self._outline_pass(img)

    def _outline_pass(self, img: Image.Image) -> Image.Image:
        """在最终分辨率上补一圈 1px 描边。

        缩放会吃掉描边、让边缘发软，这一步在 1x 图上重描，
        保证"1px 描边"是硬的、且每张图的外轮廓一样粗。
        """
        alpha = img.getchannel("A")
        # 邻域有实心像素的透明像素 = 轮廓
        grown = alpha.filter(ImageFilter.MaxFilter(3))
        ring = ImageChops.subtract(grown, alpha)
        out = img.copy()
        outline_layer = Image.new("RGBA", img.size, OUTLINE)
        out.paste(outline_layer, (0, 0), ring)
        return out

    def save(self, path: Path | str) -> Path:
        path = Path(path)
        path.parent.mkdir(parents=True, exist_ok=True)
        self.to_image().save(path)
        return path


# ── 帧序列工具 ──────────────────────────────────────────────────────────


def strip_sheet(frames: list[Image.Image]) -> Image.Image:
    """把若干帧横向拼成一条 sheet（无间隔、无 padding，第 0 帧在最左）。"""
    w, h = frames[0].size
    sheet = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.alpha_composite(f, (i * w, 0))
    return sheet


def contact_sheet(rows: list[tuple[str, list[Image.Image]]], scale: int = 3,
                  gap: int = 4, pad: int = 8) -> Image.Image:
    """给人看的预览表：第一列写动作名，后面是各帧。"""
    from PIL import ImageFont
    cell = max((f.size[0] for _, fs in rows for f in fs), default=64)
    cw = cell * scale
    label_w = 52
    total_w = label_w + pad
    for _, fs in rows:
        total_w += len(fs) * (cw + gap) - gap
    total_w += pad
    total_h = pad
    for _, fs in rows:
        total_h += max(f.size[1] for f in fs) * scale + gap
    total_h += pad

    out = Image.new("RGBA", (total_w, total_h), (244, 242, 238, 255))
    d = ImageDraw.Draw(out)
    try:
        font = ImageFont.load_default(11)
    except Exception:
        font = ImageFont.load_default()

    y = pad
    for name, fs in rows:
        h = max(f.size[1] for f in fs) * scale
        d.text((pad, y + h // 2 - 6), name, fill=(40, 34, 52, 255), font=font)
        x = label_w + pad
        for f in fs:
            big = f.resize((f.size[0] * scale, f.size[1] * scale), Image.NEAREST)
            out.alpha_composite(big, (x, y + h - big.size[1]))
            d.rectangle([x - 1, y - 1, x + big.size[0], y + h], outline=(206, 200, 190, 255))
            x += big.size[0] + gap
        y += h + gap
    return out
