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
    binarize_alpha,
    contact_sheet,
    content_bbox,
    despill,
    key_magenta,
    outline_pass,
    quantize,
    split_figures,
    strip_sheet,
)

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "art_src"
OUT = ROOT / "assets" / "sprites" / "actors"
PREVIEW = OUT / "_preview"

# 角色配置：AI 出哪几张图 → 怎么拼成四套动作
#   base   ：正面站姿全身图（定比例 / 定配色）
#   walk   ：pose sheet，第 1~N 格 = walk 帧
#   attack ：pose sheet，第 1~2 格 = idle 两个姿势，第 3 格起 = attack 姿势
#   death  ：pose sheet，第 1~N 格 = death 帧
#
# 帧数按《美术标准 v2》第 2 节：idle4 / walk6 / attack5 / death6；
# BOSS 例外：idle4 / walk6 / attack6 / death8（画布 128×128）。
#
# target_h = 角色在画布上的可见高度（脚底到头顶，含描边）。
# 体型层级：小怪 < 精英 < BOSS，所以小怪比法师矮。
CONFIG = {
    "fire": dict(base="fire/base.png", walk="fire/sheet_walk.png",
                 attack="fire/sheet_attack.png", death="fire/sheet_death.png",
                 size=64, target_h=56),
    "ice": dict(base="ice/base.png", walk="ice/sheet_walk.png",
                attack="ice/sheet_attack.png", death="ice/sheet_death.png",
                size=64, target_h=56),
    "wind": dict(base="wind/base.png", walk="wind/sheet_walk.png",
                 attack="wind/sheet_attack.png", death="wind/sheet_death.png",
                 size=64, target_h=56),
    "arcane": dict(base="arcane/base.png", walk="arcane/sheet_walk.png",
                   attack="arcane/sheet_attack.png", death="arcane/sheet_death.png",
                   size=64, target_h=56),
    "skeleton": dict(base="skeleton/base.png", walk="skeleton/sheet_walk.png",
                     attack="skeleton/sheet_attack.png",
                     death="skeleton/sheet_death.png", size=64, target_h=54),
    "shark": dict(base="shark/base.png", walk="shark/sheet_walk.png",
                  attack="shark/sheet_attack.png", death="shark/sheet_death.png",
                  size=64, target_h=54),
    "mud": dict(base="mud/base.png", walk="mud/sheet_walk.png",
                attack="mud/sheet_attack.png", death="mud/sheet_death.png",
                size=64, target_h=54),
    "slime": dict(base="slime/base.png", walk="slime/sheet_walk.png",
                  attack="slime/sheet_attack.png", death="slime/sheet_death.png",
                  size=64, target_h=40),
    "goblin": dict(base="goblin/base.png", walk="goblin/sheet_walk.png",
                   attack="goblin/sheet_attack.png",
                   death="goblin/sheet_death.png", size=64, target_h=48),
    "beast": dict(base="beast/base.png", walk="beast/sheet_walk.png",
                  attack="beast/sheet_attack.png", death="beast/sheet_death.png",
                  size=64, target_h=48),
    "acid": dict(base="acid/base.png", walk="acid/sheet_walk.png",
                 attack="acid/sheet_attack.png", death="acid/sheet_death.png",
                 size=64, target_h=46),
    "bear": dict(base="bear/base.png", walk="bear/sheet_walk.png",
                 attack="bear/sheet_attack.png", death="bear/sheet_death.png",
                 size=128, target_h=112,
                 grid_attack=(4, 2), grid_death=(4, 2),
                 counts=dict(idle=4, walk=6, attack=6, death=8)),
}

DEFAULT_COUNTS = dict(idle=4, walk=6, attack=5, death=6)

PALETTE_SIZE = 20       # 调色板主色数（+ 描边 + 高光 ≤24）


# ── 收图 ────────────────────────────────────────────────────────────────


def load_keyed(path: Path) -> Image.Image:
    """读图 + 抠品红底 + 洗色 + alpha 二值化。

    alpha 必须在这里就二值化：半透明过渡带留着，后面描边时会混出新颜色。
    """
    img = Image.open(path).convert("RGB")
    keyed = despill(key_magenta(img))
    return binarize_alpha(keyed)


def crop_content(img: Image.Image) -> Image.Image:
    x0, y0, x1, y1 = content_bbox(img, pad=0)
    return img.crop((x0, y0, x1, y1))


# ── 单帧装配 ────────────────────────────────────────────────────────────


def scale_figure(fig: Image.Image, scale: float, squash: float = 1.0
                 ) -> Image.Image:
    """按统一比例缩放；squash <1 时做纵向压（idle 呼吸用）。

    缩放后立刻把 alpha 二值化 —— BOX 缩放会重新产生半透明过渡带，
    不二值化的话描边阶段会混出额外的颜色（规范：≤24 色 + 去毛边）。
    """
    w = max(1, int(round(fig.width * scale)))
    h = max(1, int(round(fig.height * scale * squash)))
    out = fig.resize((w, h), Image.BOX)
    return binarize_alpha(out)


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


def place(fig: Image.Image, canvas: tuple[int, int], cx: float = 32.0,
          feet: int = 62) -> Image.Image:
    """摆到标准画布：身体轴对齐 x=32，最低点对齐脚底行。"""
    W, H = canvas
    ax, ay = body_axis(fig)
    ox = int(round(cx - ax))
    oy = int(round(feet - ay))
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    out.alpha_composite(fig, (ox, oy))
    return out


# ── 角色装配 ────────────────────────────────────────────────────────────


def _flatten_more(fig: Image.Image, k: int) -> Image.Image:
    """把一个姿势继续压扁（模型少画了一帧时补帧用）。

    以脚底为锚做纵向压缩，模拟"继续瘫下去"。
    """
    w = max(1, int(round(fig.width * (1.0 - 0.12 * k))))
    h = max(1, int(round(fig.height * (1.0 - 0.30 * k))))
    out = fig.resize((w, h), Image.BOX)
    return binarize_alpha(out)


def build_character(cid: str, cfg: dict) -> dict:
    size = cfg["size"]
    canvas = (size, size)
    target_h = cfg.get("target_h", 56)
    counts = dict(DEFAULT_COUNTS)
    counts.update(cfg.get("counts", {}))
    cx = size / 2.0
    feet = size - 2          # 描边落到最后一行（规范：脚底贴第 64 行）

    base = crop_content(load_keyed(SRC / cfg["base"]))
    sheets = {}
    for key in ("walk", "attack", "death"):
        if key not in cfg or not cfg[key]:
            continue
        cols, rows = cfg.get(f"grid_{key}", (3, 2))
        keyed = load_keyed(SRC / cfg[key])
        # 每张 sheet 预期几个姿势：走 6、攻击 6（BOSS 7）、死亡 6（BOSS 8）
        expect = cfg.get(f"expect_{key}", 6)
        if key == "attack":
            expect = counts["attack"] + 1        # +1 是给 idle 留两格
        elif key == "death":
            expect = counts["death"]
        cells = split_figures(keyed, expect=expect)
        sheets[key] = [crop_content(c) for c in cells]

    # idle 两个姿势（attack sheet 的前两格）
    idle_src = sheets.get("attack", [])[:2]
    walk_src = sheets.get("walk", [])[:counts["walk"]]
    # attack 最后一帧要回到 idle 第 1 帧，所以姿势数 = 帧数 - 1
    attack_src = sheets.get("attack", [])[2:2 + counts["attack"] - 1]
    death_src = sheets.get("death", [])[:counts["death"]]

    # ── 每张源图单独归一化 ──
    # 基准图是 1024px 里一个人（~800px 高），pose sheet 是 6 个人（~400px 高），
    # 直接用同一个缩放系数会差一倍。所以每张图按"它自己的站立姿势"归一化，
    # 保证所有站姿落到画布上都是 target_h 高 → 跨帧比例一致。
    def norm(figures: list[Image.Image]) -> float:
        if not figures:
            return target_h / max(1, base.height)
        return target_h / max(1, figures[0].height)

    s_base = norm([base])
    s_idle = norm(idle_src)
    s_walk = norm(walk_src)
    s_attack = norm(attack_src if idle_src else attack_src)
    s_death = norm(death_src)

    # ── 缩放 ──
    scaled_base = scale_figure(base, s_base)
    scaled_idle = [scale_figure(f, s_idle) for f in idle_src]
    scaled_walk = [scale_figure(f, s_walk) for f in walk_src]
    scaled_attack = [scale_figure(f, s_attack) for f in attack_src]
    scaled_death = [scale_figure(f, s_death) for f in death_src]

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
    # idle：两个 AI 姿势 × 呼吸压扁（1px），首尾接得上
    idle = []
    for i, f in enumerate(scaled_idle[:2]):
        idle.append(place(f, canvas, cx, feet))
        sq = 1.0 - 1.0 / max(1, f.height)
        idle.append(place(scale_figure(idle_src[i], s_idle, sq), canvas, cx, feet))
    while len(idle) < counts["idle"] and idle:
        idle.append(idle[-1])
    frames["idle"] = idle[:counts["idle"]]

    # walk
    frames["walk"] = [place(f, canvas, cx, feet)
                      for f in scaled_walk][:counts["walk"]]

    # attack：攻击姿势 + 精确回到 idle 第 1 帧
    atk = [place(f, canvas, cx, feet) for f in scaled_attack]
    if scaled_idle:
        atk.append(place(scaled_idle[0], canvas, cx, feet))
    while len(atk) < counts["attack"] and atk:
        atk.append(atk[-1])
    frames["attack"] = atk[:counts["attack"]]

    # death
    death = list(scaled_death)
    while len(death) < counts["death"] and scaled_death:
        # 模型少画了一帧 → 用最后一帧继续压扁补上（瘫得更平）
        death.append(scale_figure(
            death_src[-1],
            s_death * (len(scaled_death) / len(death)), 0.62))
    frames["death"] = [place(f, canvas, cx, feet)
                       for f in death][:counts["death"]]

    # ── 统一调色板吸附 + 1px 描边 + alpha 二值化 ──
    out = {}
    for action, fs in frames.items():
        done = []
        for f in fs:
            q = _snap(f, palette)
            q = outline_pass(q, 1)
            q = binarize_alpha(q)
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
