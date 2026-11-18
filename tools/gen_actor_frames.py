"""AI 出图 → 全身帧序列（美术标准 v2）。

分工（AI生图美术规范 第 7.3 节）：
    AI  只负责画"姿势"：基准全身图 + pose sheet
    脚本负责"精确帧序列"：脚底对齐、中轴一致、跨帧比例/配色统一、循环

用法：
    python3 tools/gen_actor_frames.py fire
    python3 tools/gen_actor_frames.py            # 全部已配置角色
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))

from actor_post import (  # noqa: E402
    contact_sheet,
    content_bbox,
    key_magenta,
    outline_pass,
    quantize,
    split_grid,
    strip_sheet,
)

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "art_src"
OUT = ROOT / "assets" / "sprites" / "actors"
PREVIEW = OUT / "_preview"

# 角色配置：AI 出哪几张图 → 怎么拼成四套动作
#   base   ：正面站姿全身图（定比例 / 定配色 / 定缩放基准）
#   walk   ：3x2 pose sheet，第 1~6 格 = walk 6 帧
#   attack ：3x2 pose sheet，第 1~2 格 = idle 两个姿势，第 3~6 格 = attack 4 帧
#   death  ：3x2 pose sheet，第 1~6 格 = death 6 帧
CONFIG = {
    "fire": dict(base="fire/base.png", walk="fire/sheet_walk.png",
                 attack="fire/sheet_attack.png", death="fire/sheet_death.png",
                 size=64, target_h=56),
}

CANVAS_CX = 32          # 中轴
FEET_ROW = 62           # 脚底（描边落到 63 = 规范说的"第 64 行"）
PALETTE_SIZE = 20       # 调色板主色数（+ 描边 + 高光 ≤24）


# ── 收图 ────────────────────────────────────────────────────────────────


def load_keyed(path: Path) -> Image.Image:
    """读图 + 抠品红底 + 二值化 alpha。"""
    img = Image.open(path).convert("RGB")
    keyed = key_magenta(img)
    return keyed


def crop_content(img: Image.Image) -> Image.Image:
    x0, y0, x1, y1 = content_bbox(img, pad=0)
    return img.crop((x0, y0, x1, y1))


# ── 单帧装配 ────────────────────────────────────────────────────────────


def scale_figure(fig: Image.Image, scale: float, squash: float = 1.0
                 ) -> Image.Image:
    """按统一比例缩放；squash <1 时以脚底为锚做纵向压（idle 呼吸用）。"""
    w = max(1, int(round(fig.width * scale)))
    h = max(1, int(round(fig.height * scale * squash)))
    return fig.resize((w, h), Image.BOX)


def body_axis(fig: Image.Image) -> tuple[float, float]:
    """身体轴 x（取下方 45% 区域的不透明像素中心）+ 最低点 y。

    不用整个包围盒中心：杖尖、举起的武器会把包围盒拉偏。
    """
    a = np.asarray(fig.getchannel("A"))
    ys, xs = np.where(a > 8)
    if len(ys) == 0:
        return fig.width / 2.0, fig.height - 1.0
    y0, y1 = ys[0], ys[-1]
    x0, x1 = xs[0], xs[-1]
    cut = y0 + int((y1 - y0) * 0.55)
    band = a[cut:y1 + 1]
    cols = np.where((band > 8).any(axis=0))[0]
    ax = float((cols[0] + cols[-1]) / 2.0) if len(cols) else (x0 + x1) / 2.0
    return ax, float(y1)


def place(fig: Image.Image, canvas: tuple[int, int], cx: float = CANVAS_CX,
          feet: int = FEET_ROW) -> Image.Image:
    """摆到标准画布：身体轴对齐 x=32，最低点对齐脚底行。"""
    W, H = canvas
    ax, ay = body_axis(fig)
    ox = int(round(cx - ax))
    oy = int(round(feet - ay))
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    out.alpha_composite(fig, (ox, oy))
    return out


# ── 角色装配 ────────────────────────────────────────────────────────────


def build_character(cid: str, cfg: dict) -> dict:
    size = cfg["size"]
    canvas = (size, size)

    base = crop_content(load_keyed(SRC / cfg["base"]))
    sheets = {}
    for key in ("walk", "attack", "death"):
        if key not in cfg or not cfg[key]:
            continue
        keyed = load_keyed(SRC / cfg[key])
        cells = split_grid(keyed, 3, 2)
        sheets[key] = [crop_content(c) for c in cells]

    # 统一缩放系数：以基准图的身高为准，所有姿势共用 → 跨帧比例一致
    scale = cfg["target_h"] / base.height

    # idle 两个姿势（attack sheet 的前两格）
    idle_src = sheets.get("attack", [])[:2]
    walk_src = sheets.get("walk", [])
    attack_src = sheets.get("attack", [])[2:6]
    death_src = sheets.get("death", [])

    # ── 先算所有帧的缩放图 ──
    scaled_idle = [scale_figure(f, scale) for f in idle_src]
    scaled_walk = [scale_figure(f, scale) for f in walk_src]
    scaled_attack = [scale_figure(f, scale) for f in attack_src]
    scaled_death = [scale_figure(f, scale) for f in death_src]
    scaled_base = scale_figure(base, scale)

    # ── 调色板：整个角色共用一份 → 跨帧配色一致 ──
    allpx = []
    for group in (scaled_idle, scaled_walk, scaled_attack, scaled_death,
                  [scaled_base]):
        for f in group:
            arr = np.asarray(f)
            m = arr[..., 3] > 0
            if m.any():
                allpx.append(arr[..., :3][m])
    pixels = np.concatenate(allpx) if allpx else np.zeros((0, 3), np.uint8)
    palette = _build_palette(pixels, PALETTE_SIZE)

    # ── 组帧 ──
    frames = {}
    # idle 4 帧：两个 AI 姿势 × 呼吸压扁（1px），首尾接得上
    idle = []
    for i, f in enumerate(scaled_idle[:2]):
        idle.append(place(f, canvas))
        sq = 1.0 - 1.0 / max(1, f.height)
        idle.append(place(scale_figure(idle_src[i], scale, sq), canvas))
    if len(idle) < 4 and idle:
        idle += idle[-4 + len(idle):][: 4 - len(idle)]
    frames["idle"] = idle[:4]

    # walk 6 帧
    frames["walk"] = [place(f, canvas) for f in scaled_walk][:6]

    # attack 5 帧：4 个攻击姿势 + 回到 idle 第 1 帧
    atk = [place(f, canvas) for f in scaled_attack][:4]
    if scaled_idle:
        atk.append(place(scaled_idle[0], canvas))
    frames["attack"] = atk[:5]

    # death 6 帧
    frames["death"] = [place(f, canvas) for f in scaled_death][:6]

    # ── 统一调色板吸附 + 1px 描边 + alpha 二值化 ──
    out = {}
    for action, fs in frames.items():
        done = []
        for f in fs:
            q = _snap(f, palette)
            q = outline_pass(q, 1)
            a = q.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
            q.putalpha(a)
            done.append(q)
        out[action] = done
    return out


def _build_palette(pixels: np.ndarray, n: int) -> list[tuple[int, int, int]]:
    from actor_post import _median_cut
    if len(pixels) == 0:
        return [(255, 255, 255)]
    pal = _median_cut(pixels.astype(np.float32), n)
    # 强制最暗的一档当描边色（规范指定 #1E1826）
    dark = min(pal, key=lambda c: sum(c))
    pal = [c for c in pal if c != dark]
    pal.insert(0, (30, 24, 38))
    return pal


def _snap(img: Image.Image, pal: list[tuple[int, int, int]]) -> Image.Image:
    from actor_post import _snap_colors
    arr = np.asarray(img).copy()
    m = arr[..., 3] > 0
    if m.any():
        arr[..., :3][m] = _snap_colors(arr[..., :3][m].astype(np.float32), pal)
    return Image.fromarray(arr, "RGBA")


# ── 导出 ────────────────────────────────────────────────────────────────


def export(cid: str, frames: dict) -> None:
    out_dir = OUT / cid
    out_dir.mkdir(parents=True, exist_ok=True)
    for action, fs in frames.items():
        for i, f in enumerate(fs):
            f.save(out_dir / f"{action}_{i:02d}.png")
        strip_sheet(fs).save(out_dir / f"{action}.png")
    PREVIEW.mkdir(parents=True, exist_ok=True)
    rows = [(a, frames[a]) for a in ("idle", "walk", "attack", "death")
            if a in frames]
    contact_sheet(rows, scale=3).save(PREVIEW / f"{cid}_sheet.png")


def main() -> None:
    ids = sys.argv[1:] or list(CONFIG.keys())
    for cid in ids:
        if cid not in CONFIG:
            print(f"跳过（未配置）：{cid}")
            continue
        frames = build_character(cid, CONFIG[cid])
        export(cid, frames)
        n = sum(len(v) for v in frames.values())
        print(f"{cid:<9} {n:>3} 帧 → assets/sprites/actors/{cid}/")


if __name__ == "__main__":
    main()
