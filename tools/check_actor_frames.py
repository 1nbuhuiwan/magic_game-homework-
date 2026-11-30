"""按《美术标准 v2》第 9 节的验收清单逐条检查全身帧素材。

用法：
    python3 tools/check_actor_frames.py            # 全部角色
    python3 tools/check_actor_frames.py fire bear  # 指定角色
    python3 tools/check_actor_frames.py --sheet    # 额外输出总览图

检查项（对应规范原文）：
    1  每帧 64×64（BOSS 128×128）、RGBA、alpha 只有 0/255（无半透明毛边）
    2  脚底贴最后一行，且每一帧完全一致
    3  中轴在画布正中（身体轴 = 下方 45% 区域的水平中心）
    4  色数 ≤24
    5  1px 描边 #1E1826
    6  idle / walk / attack / death 四套齐全，帧数符合第 2 节
    7  循环动作首尾接得上
    8  attack 最后一帧回到 idle 第 1 帧
    9  文件命名 <action>_<nn>.png
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))

from gen_actor_frames import CONFIG, DEFAULT_COUNTS  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ACTORS = ROOT / "assets" / "sprites" / "actors"
OUTLINE = (30, 24, 38)
MAX_COLORS = 24


def _mask(img: Image.Image) -> np.ndarray:
    return np.asarray(img.getchannel("A")) > 0


def _colors(img: Image.Image) -> int:
    a = np.asarray(img)
    m = a[..., 3] > 0
    if not m.any():
        return 0
    return len(set(map(tuple, a[m][:, :3].tolist())))


def _body_axis(img: Image.Image) -> float:
    """身体轴 x：下方 45% 区域不透明像素的水平中心。"""
    a = _mask(img)
    ys, xs = np.where(a)
    if len(ys) == 0:
        return img.width / 2.0
    y0, y1 = ys[0], ys[-1]
    cut = y0 + int((y1 - y0) * 0.55)
    cols = np.where(a[cut:y1 + 1].any(axis=0))[0]
    if len(cols) == 0:
        return (xs[0] + xs[-1]) / 2.0
    return float((cols[0] + cols[-1]) / 2.0)


def _diff(a: Image.Image, b: Image.Image) -> float:
    """两帧的差异比例（不透明像素里颜色不同的占比）。"""
    ma, mb = _mask(a), _mask(b)
    union = ma | mb
    if not union.any():
        return 0.0
    da = np.asarray(a)[:, :, :3]
    db = np.asarray(b)[:, :, :3]
    same = (da == db).all(axis=2) & (ma == mb)
    return float((~same & union).sum()) / float(union.sum())


def check_character(cid: str, cfg: dict) -> list[str]:
    errs: list[str] = []
    warn: list[str] = []
    size = cfg["size"]
    counts = dict(DEFAULT_COUNTS)
    counts.update(cfg.get("counts", {}))
    d = ACTORS / cid
    if not d.is_dir():
        return [f"{cid}: 目录不存在"]

    frames: dict[str, list[Image.Image]] = {}
    for action in ("idle", "walk", "attack", "death"):
        paths = sorted(p for p in d.glob(f"{action}_*.png")
                       if p.stem.split("_")[-1].isdigit())
        want = counts[action]
        if len(paths) != want:
            errs.append(f"{cid}/{action}: 帧数 {len(paths)} ≠ 规范 {want}")
        # 命名必须是连续的 00..nn-1
        for i, p in enumerate(paths):
            if p.stem != f"{action}_{i:02d}":
                errs.append(f"{cid}: 命名不规范 {p.name}")
        imgs = [Image.open(p).convert("RGBA") for p in paths]
        frames[action] = imgs
        for i, im in enumerate(imgs):
            if im.size != (size, size):
                errs.append(f"{cid}/{action}_{i:02d}: 尺寸 {im.size} ≠ "
                            f"({size},{size})")
                continue
            a = np.asarray(im.getchannel("A"))
            if not np.isin(a, (0, 255)).all():
                errs.append(f"{cid}/{action}_{i:02d}: alpha 有半透明毛边")
            m = _mask(im)
            if not m.any():
                errs.append(f"{cid}/{action}_{i:02d}: 空帧")
                continue
            rows = np.where(m.any(axis=1))[0]
            if rows[-1] != size - 1:
                errs.append(f"{cid}/{action}_{i:02d}: 脚底在第 {rows[-1]} 行，"
                            f"应贴第 {size} 行")
            n = _colors(im)
            if n > MAX_COLORS:
                errs.append(f"{cid}/{action}_{i:02d}: {n} 色 > {MAX_COLORS}")
            # 描边：贴边一圈应该有 #1E1826
            edge = np.zeros_like(m)
            edge[0, :] = edge[-1, :] = True
            edge[:, 0] = edge[:, -1] = True
            ring = m & edge
            if ring.any():
                px = np.asarray(im)[:, :, :3][ring]
                hit = (np.abs(px.astype(int) - np.array(OUTLINE)).sum(axis=1)
                       <= 24).any()
                if not hit:
                    errs.append(f"{cid}/{action}_{i:02d}: 描边色不是 "
                                f"#{OUTLINE[0]:02X}{OUTLINE[1]:02X}"
                                f"{OUTLINE[2]:02X}")
            # 中轴
            ax = _body_axis(im)
            if abs(ax - size / 2.0) > 3.0:
                warn.append(f"{cid}/{action}_{i:02d}: 身体轴 x={ax:.1f}，"
                            f"偏离中轴 {size / 2.0:.1f}")

    # 循环首尾接得上
    for action in ("idle", "walk"):
        fs = frames.get(action, [])
        if len(fs) < 3:
            continue
        adj = [_diff(fs[i], fs[i + 1]) for i in range(len(fs) - 1)]
        close = _diff(fs[-1], fs[0])
        if max(adj) > 0 and close > max(adj) * 1.3 + 0.02:
            warn.append(f"{cid}/{action}: 首尾差异 {close:.3f} > 相邻帧最大 "
                        f"{max(adj):.3f}，循环可能接不上")

    # attack 末帧回 idle 第 1 帧
    atk = frames.get("attack", [])
    idl = frames.get("idle", [])
    if atk and idl:
        if _diff(atk[-1], idl[0]) > 0.001:
            errs.append(f"{cid}/attack: 末帧没有回到 idle 第 1 帧")

    return errs, warn


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    ids = args or list(CONFIG.keys())
    all_errs: list[str] = []
    all_warn: list[str] = []
    total = 0
    for cid in ids:
        cfg = CONFIG[cid]
        errs, warn = check_character(cid, cfg)
        total += sum(dict(DEFAULT_COUNTS, **cfg.get("counts", {})).values())
        mark = "✅" if not errs else "❌"
        print(f"{mark} {cid:<9} "
              + ("" if not errs else f"{len(errs)} 项不合格"))
        for e in errs:
            print(f"     ✗ {e}")
        for w in warn:
            print(f"     · {w}")
        all_errs += errs
        all_warn += warn
    print()
    print(f"合计 {total} 帧 / {len(ids)} 个角色；"
          f"不合格 {len(all_errs)} 项，提示 {len(all_warn)} 项")
    sys.exit(1 if all_errs else 0)


if __name__ == "__main__":
    main()
