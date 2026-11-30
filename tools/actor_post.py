"""AI 出图 → 游戏素材的后期压缩管线（AI生图美术规范 第 8 节）。

规范里写死了这套流程：

    1 收图：优先透明 PNG；品红底先抠底
    2 裁剪到主体包围盒，留 2~4px 透明边
    3 缩到目标尺寸：角色 / 小怪 64×64，图标 64×64
    4 缩小保硬边
    5 收敛调色板到 16~24 色；补 1px #1E1826 描边
    6 去半透明毛边：alpha 二值化，边缘补实色
    7 存 PNG（RGBA）

另外补了《美术标准 v2》要求的**帧对齐**（那一节说得很清楚：
"AI 只出姿势，不做精确帧序列，帧对齐、循环、脚底由人/脚本完成"）：

    * 所有姿势用**同一个缩放系数** → 跨帧比例一致
    * 脚底（主体最低点）统一落在画布最后一行
    * 身体中轴统一落在 x=32
    * 水平位移只来自姿势本身，脚本不额外平移
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUTLINE = (30, 24, 38, 255)      # #1E1826
MAGENTA = (255, 0, 255)


# ── 1. 收图：抠底 ───────────────────────────────────────────────────────


def key_magenta(img: Image.Image, strength: float = 1.0) -> Image.Image:
    """品红底一键抠掉，返回 RGBA。

    判据不是"离 #FF00FF 有多远"，而是**品红味**：
        品红 = 红高、蓝高、绿低  →  (r-g) 大 且 (b-g) 大
        角色的暖色 = 红高、蓝低    →  (b-g) 是负的，不会误伤
    这样连模型偷偷画上去的粉橙色光晕一起抠掉（光晕同样是品红味）。

    抠完把边缘残留的品红洗掉（despill），否则缩小后会变成紫色毛边。
    """
    rgb = img.convert("RGB")
    a = np.asarray(rgb).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]

    # 品红味：两个通道都"偏品红"才算背景，取两者较小值 → 保守
    t = np.minimum((r - g) / 60.0, (b - g) / 25.0) / max(0.05, strength)
    alpha = np.clip(1.0 - t, 0.0, 1.0) * 255.0

    res = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    res.putalpha(Image.fromarray(alpha.astype(np.uint8), "L"))
    return res


def binarize_alpha(img: Image.Image, thresh: int = 128) -> Image.Image:
    """alpha 二值化 —— 规范第 6 步：去半透明毛边。"""
    a = img.getchannel("A").point(lambda v: 255 if v >= thresh else 0)
    out = img.copy()
    out.putalpha(a)
    return out


def despill(img: Image.Image) -> Image.Image:
    """抠完底再洗一次边缘的品红残留。

    只洗"蓝比绿高"的像素 —— 那是品红；
    角色自己的橙色（蓝比绿低）不会被误伤。
    """
    rgba = img.convert("RGBA")
    a = np.asarray(rgba).astype(np.float32)
    rgb = a[..., :3]
    alpha = a[..., 3]
    edge = (alpha > 0) & (alpha < 255)
    excess = np.maximum(0, rgb[..., 2] - rgb[..., 1])
    k = np.clip(excess / 120.0, 0, 1) * (edge / 255.0)
    rgb[..., 2] -= excess * k * 0.85
    rgb[..., 0] -= excess * k * 0.25
    out = np.dstack([np.clip(rgb, 0, 255).astype(np.uint8),
                     alpha.astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


# ── 2. 裁剪 / 分姿势 ────────────────────────────────────────────────────


def content_bbox(img: Image.Image, pad: int = 3) -> tuple[int, int, int, int]:
    """主体包围盒（含透明边）。"""
    bbox = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox is None:
        return (0, 0, img.width, img.height)
    x0, y0, x1, y1 = bbox
    return (max(0, x0 - pad), max(0, y0 - pad),
            min(img.width, x1 + pad), min(img.height, y1 + pad))


def _bands(hit: np.ndarray, min_width: int) -> list[tuple[int, int]]:
    """把一维投影切成"有内容"的若干段。

    合并间隔很小的段（同一个姿势的多个连通块），
    丢掉太窄的段（零散的小碎片）。
    """
    on = hit > 0
    runs: list[tuple[int, int]] = []
    start = None
    for i, v in enumerate(on):
        if v and start is None:
            start = i
        elif not v and start is not None:
            runs.append((start, i))
            start = None
    if start is not None:
        runs.append((start, len(on)))

    merged: list[tuple[int, int]] = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 8:
            merged[-1] = (merged[-1][0], r[1])
        else:
            merged.append(r)
    wide = [r for r in merged if r[1] - r[0] >= min_width]
    return wide or merged


def _reading_order(figs: list[tuple[int, int, int, int]]) -> list[tuple[int, int, int, int]]:
    """按"先上后下、同一行从左到右"排序。"""
    if not figs:
        return []
    h = max(f[1] for f in figs) - min(f[0] for f in figs) + 1
    gap = max(24, int(h * 0.18))

    rows: list[list[tuple[int, int, int, int]]] = []
    centers: list[int] = []
    for f in sorted(figs, key=lambda f: (f[0] + f[1]) / 2):
        c = (f[0] + f[1]) / 2
        if rows and abs(c - centers[-1]) <= gap:
            rows[-1].append(f)
            centers[-1] = sum((g[0] + g[1]) / 2 for g in rows[-1]) / len(rows[-1])
        else:
            rows.append([f])
            centers.append(c)
    out: list[tuple[int, int, int, int]] = []
    for r in rows:
        out.extend(sorted(r, key=lambda f: f[2]))
    return out


def split_figures(img: Image.Image, expect: int = 0,
                  min_area_ratio: float = 0.004) -> list[Image.Image]:
    """用连通域把 pose sheet 拆成一个个姿势图。

    为什么不用投影切分：模型经常把相邻两个姿势画到几乎贴在一起
    （熊的两只前爪刚好挨上），投影分不开，连通域能分开。

    离主体较远的小碎块（模型画歪的冰渣之类）会并到最近的主体上。
    """
    from scipy import ndimage

    mask = np.asarray(img.getchannel("A")) > 8
    lab, n = ndimage.label(mask, structure=np.ones((3, 3), dtype=int))
    if n == 0:
        return []
    objs = ndimage.find_objects(lab)
    areas = ndimage.sum(mask, lab, index=np.arange(1, n + 1))
    min_area = max(120, int(img.width * img.height * min_area_ratio))

    comps = []
    for i, sl in enumerate(objs):
        if sl is None:
            continue
        area = float(areas[i])
        y0, y1 = sl[0].start, sl[0].stop
        x0, x1 = sl[1].start, sl[1].stop
        comps.append((area, (y0, y1, x0, x1)))

    mains_all = sorted(comps, key=lambda c: -c[0])
    if expect and len(mains_all) >= expect:
        # 预期姿势数 → 面积最大的 N 个是主体，剩下的都是碎片
        mains = mains_all[:expect]
        smalls = mains_all[expect:]
    else:
        mains = [c for c in mains_all if c[0] >= min_area]
        smalls = [c for c in mains_all if c[0] < min_area]
        if not mains:
            mains = mains_all[:1]
            smalls = mains_all[1:]

    boxes = [list(b) for _, b in mains]
    # 没连上但离得近的碎块（模型把法杖画开了、帽子掉在旁边）并回主体
    limit = max(16, int(img.width * 0.05))
    for _, (y0, y1, x0, x1) in smalls:
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        best, bd = None, 1 << 30
        for b in boxes:
            bcx, bcy = (b[2] + b[3]) / 2, (b[0] + b[1]) / 2
            d = (cx - bcx) ** 2 + (cy - bcy) ** 2
            if d < bd:
                best, bd = b, d
        if best is None:
            continue
        dx = max(0, max(best[2], x0) - min(best[3], x1))
        dy = max(0, max(best[0], y0) - min(best[1], y1))
        if max(dx, dy) > limit:
            continue          # 离太远，当成独立姿势
        best[0] = min(best[0], y0)
        best[1] = max(best[1], y1)
        best[2] = min(best[2], x0)
        best[3] = max(best[3], x1)

    ordered = _reading_order([tuple(b) for b in boxes])
    return [img.crop((x0, y0, x1, y1)) for (y0, y1, x0, x1) in ordered]


def split_grid(img: Image.Image, cols: int = 3, rows: int = 2) -> list[Image.Image]:
    """兼容旧调用：按连通域拆姿势图。"""
    return split_figures(img, expect=cols * rows)


# ── 3. 缩放 + 调色板 ────────────────────────────────────────────────────


def resize_hard(img: Image.Image, w: int, h: int) -> Image.Image:
    """缩到目标尺寸并保硬边。

    大比例缩小用 AREA（盒式）平均，能得到干净轮廓；
    再交给调色板吸附把中间色压成实色 —— 最终没有渐变、没有抗锯齿。
    """
    scale = min(w / img.width, h / img.height)
    tw = max(1, int(round(img.width * scale)))
    th = max(1, int(round(img.height * scale)))
    small = img.resize((tw, th), Image.BOX)
    return small.resize((w, h), Image.NEAREST)


def quantize(img: Image.Image, colors: int = 20,
             force_outline: bool = True) -> Image.Image:
    """收敛调色板到 ≤24 色。

    做法：把不透明像素做中位切分（median cut）取主色，
    再把每个像素吸到最近的主色 —— 渐变自然消失。
    轮廓色强制换成规范指定的 #1E1826。
    """
    rgba = img.convert("RGBA")
    arr = np.asarray(rgba)
    mask = arr[..., 3] > 0
    if not mask.any():
        return rgba
    px = arr[..., :3][mask].astype(np.float32)

    pal = _median_cut(px, colors)
    if force_outline:
        pal = [OUTLINE[:3]] + [c for c in pal if _dist(c, OUTLINE[:3]) > 40]

    out = arr.copy()
    q = _snap_colors(px, pal)
    out[..., :3][mask] = q
    out[..., 3] = np.where(mask, 255, 0).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def _dist(a, b) -> float:
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)


def _median_cut(px: np.ndarray, n: int) -> list[tuple[int, int, int]]:
    """中位切分取主色（numpy 版median cut）。"""
    if len(px) == 0:
        return [(255, 255, 255)]
    work = [px]
    while len(work) < n:
        # 选颜色跨度最大的块继续切
        idx = max(range(len(work)),
                  key=lambda i: _span(work[i]))
        block = work.pop(idx)
        if len(block) < 2:
            work.append(block)
            break
        rng = block.max(axis=0) - block.min(axis=0)
        axis = int(np.argmax(rng))
        block = block[np.argsort(block[:, axis])]
        mid = len(block) // 2
        work.append(block[:mid])
        work.append(block[mid:])
    pal = []
    for block in work:
        if len(block) == 0:
            continue
        c = block.mean(axis=0)
        pal.append((int(c[0]), int(c[1]), int(c[2])))
    return pal


def _span(block: np.ndarray) -> float:
    if len(block) < 2:
        return -1
    rng = block.max(axis=0) - block.min(axis=0)
    return float(rng.max() * math.sqrt(len(block)))


def _snap_colors(px: np.ndarray, pal: list[tuple[int, int, int]]) -> np.ndarray:
    p = np.array(pal, dtype=np.float32)
    # 分块算距离，避免一次性开太大矩阵
    out = np.empty((len(px), 3), dtype=np.uint8)
    step = 20000
    for i in range(0, len(px), step):
        chunk = px[i:i + step]
        d = ((chunk[:, None, :] - p[None, :, :]) ** 2).sum(axis=2)
        idx = d.argmin(axis=1)
        out[i:i + step] = p[idx].astype(np.uint8)
    return out


def outline_pass(img: Image.Image, width: int = 1) -> Image.Image:
    """在最终分辨率上补 1px #1E1826 描边。

    AI 原图的描边在 1024px 下有 6~8px，缩到 64px 后几乎消失，
    这一步把规范要求的"1px 硬描边"补回来。
    """
    alpha = img.getchannel("A")
    size = 2 * width + 1
    grown = alpha.filter(ImageFilter.MaxFilter(size))
    ring = ImageChops.subtract(grown, alpha)
    out = img.copy()
    out.paste(Image.new("RGBA", img.size, OUTLINE), (0, 0), ring)
    return out


# ── 4. 帧对齐 ──────────────────────────────────────────────────────────


def body_anchor(img: Image.Image) -> tuple[float, float]:
    """主体的"身体轴"：取下方 45% 区域里不透明像素的水平中心。

    为什么不用整个包围盒的中心？
    因为杖尖、举起的武器会把包围盒拉偏，身体中心才稳。
    """
    a = np.asarray(img.getchannel("A"))
    bbox = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox is None:
        return img.width / 2.0, img.height / 2.0
    x0, y0, x1, y1 = bbox
    y_start = y0 + int((y1 - y0) * 0.55)
    band = a[y_start:y1]
    cols = np.where((band > 8).any(axis=0))[0]
    if len(cols) == 0:
        return (x0 + x1) / 2.0, (y1 - y0) / 2.0
    return float((cols[0] + cols[-1]) / 2.0), float(y1)


def place_on_canvas(figure: Image.Image, scale: float, canvas: tuple[int, int],
                    anchor_x: float, feet_y: int, cx: float = 32.0) -> Image.Image:
    """把裁好的姿势放到标准画布上。

    * scale：所有姿势共用 → 跨帧比例一致
    * anchor_x：姿势图里身体轴的 x（像素），用来对齐中轴
    * feet_y：姿势图里主体最低点的 y（像素），用来对齐脚底
    """
    W, H = canvas
    tw = max(1, int(round(figure.width * scale)))
    th = max(1, int(round(figure.height * scale)))
    small = figure.resize((tw, th), Image.BOX)

    a = np.asarray(small.getchannel("A"))
    ys, xs = np.where(a > 8)
    if len(ys) == 0:
        return Image.new("RGBA", canvas, (0, 0, 0, 0))
    ax = (xs[0] + xs[-1]) / 2.0
    ay = ys[-1]

    ox = int(round(cx - (ax - anchor_x) * scale))
    oy = int(round(feet_y - (ay - feet_y) * scale))
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    out.alpha_composite(small, (ox, oy))
    return out


# ── 5. 导出 ────────────────────────────────────────────────────────────


def strip_sheet(frames: list[Image.Image]) -> Image.Image:
    """横条 sheet：宽 64×N，高 64；帧从左到右，无间隔。"""
    w, h = frames[0].size
    sheet = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.alpha_composite(f, (i * w, 0))
    return sheet


def contact_sheet(rows: list[tuple[str, list[Image.Image]]], scale: int = 3,
                  gap: int = 6, pad: int = 10) -> Image.Image:
    """给人看的预览表。"""
    from PIL import ImageFont
    cell = max((f.size[0] for _, fs in rows for f in fs), default=64)
    cw = cell * scale
    label_w = 56
    total_w = label_w + pad
    for _, fs in rows:
        total_w += len(fs) * (cw + gap) - gap
    total_w += pad
    total_h = pad
    for _, fs in rows:
        total_h += max(f.size[1] for f in fs) * scale + gap
    total_h += pad

    out = Image.new("RGBA", (total_w, total_h), (242, 239, 234, 255))
    d = ImageDraw.Draw(out)
    try:
        font = ImageFont.load_default(12)
    except Exception:
        font = ImageFont.load_default()
    y = pad
    for name, fs in rows:
        h = max(f.size[1] for f in fs) * scale
        d.text((pad, y + h // 2 - 7), name, fill=(40, 34, 52, 255), font=font)
        x = label_w + pad
        for f in fs:
            big = f.resize((f.size[0] * scale, f.size[1] * scale), Image.NEAREST)
            out.alpha_composite(big, (x, y + h - big.size[1]))
            d.rectangle([x - 1, y - 1, x + big.size[0], y + h],
                        outline=(202, 196, 186, 255))
            x += big.size[0] + gap
        y += h + gap
    return out
