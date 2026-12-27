#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""统计仓库的有效代码行（课程作业「代码工作量」证据）。

口径：
- 只统计 git 跟踪的源码文件：`.gd`（GDScript）、`.py`（Python）、`.sh`（Shell）、`.gdshader`；
- 排除空行、纯注释行（`#` / `//` / `--` / 块注释行）；行尾注释不剥离（该行有代码就算有效）；
- 天然排除 `build/`、`.venv-art/`、`.godot/`、`assets/`（二进制/生成物）、`docs/`、`tests/.artifacts/`；
- 跨语言按有效代码行合计；只读文件、不执行任何仓库代码。

用法：
    python3 tools/code_stats.py                 # 终端打印
    python3 tools/code_stats.py --out docs/process/代码规模统计.md
"""
from __future__ import annotations

import datetime
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
LANGS = {".gd": "GDScript", ".py": "Python", ".sh": "Shell", ".gdshader": "Shader"}
SKIP_PREFIXES = (
    "build/", ".venv-art/", ".godot/", "assets/", "docs/", "tests/.artifacts/",
    "node_modules/", ".git/",
)
COMMENT_MARKS = {".gd": "#", ".py": "#", ".sh": "#", ".gdshader": "//"}


def tracked_files() -> list[str]:
    out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z"],
                         check=True, capture_output=True).stdout.decode("utf-8")
    return [p for p in out.split("\0") if p]


def count_file(rel: str) -> tuple[int, int]:
    """返回 (总行数, 有效代码行数)。"""
    path = ROOT / rel
    text = path.read_text(encoding="utf-8", errors="replace")
    mark = COMMENT_MARKS.get(path.suffix, "#")
    total = effective = 0
    in_block = False
    for raw in text.split("\n"):
        total += 1
        line = raw.strip()
        if not line:
            continue
        if path.suffix == ".gdshader":
            if in_block:
                if "*/" in line:
                    in_block = False
                continue
            if line.startswith("/*"):
                if "*/" not in line:
                    in_block = True
                continue
        if line.startswith(mark):
            continue
        effective += 1
    return total, effective


def main() -> int:
    out_path = None
    args = sys.argv[1:]
    if "--out" in args:
        out_path = pathlib.Path(args[args.index("--out") + 1])
        if not out_path.is_absolute():
            out_path = ROOT / out_path

    by_lang: dict[str, list[int]] = {}
    by_dir: dict[str, list[int]] = {}
    rows: list[tuple[str, str, str, int, int]] = []
    for rel in tracked_files():
        p = pathlib.Path(rel)
        if p.suffix not in LANGS:
            continue
        if any(rel.startswith(pre) for pre in SKIP_PREFIXES):
            continue
        total, eff = count_file(rel)
        if total == 0:
            continue
        rows.append((rel, LANGS[p.suffix], p.parts[0], total, eff))
        l = by_lang.setdefault(LANGS[p.suffix], [0, 0, 0])
        l[0] += 1
        l[1] += total
        l[2] += eff
        d = by_dir.setdefault(p.parts[0], [0, 0, 0])
        d[0] += 1
        d[1] += total
        d[2] += eff

    total_files = sum(v[0] for v in by_lang.values())
    total_lines = sum(v[1] for v in by_lang.values())
    total_eff = sum(v[2] for v in by_lang.values())
    test_eff = sum(r[4] for r in rows if r[0].startswith("tests/") or r[0].endswith("_test.py"))
    game_eff = sum(r[4] for r in rows if r[0].startswith("scripts/") or r[0].startswith("scenes/"))

    lines: list[str] = []
    lines.append("# 代码规模统计（有效代码行）")
    lines.append("")
    lines.append("> 本文件由 `python3 tools/code_stats.py --out docs/process/代码规模统计.md` 生成，"
                 f"生成时间：{datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}。")
    lines.append("")
    lines.append("## 统计口径")
    lines.append("")
    lines.append("- 范围：`git ls-files` 跟踪的源码（`.gd` / `.py` / `.sh` / `.gdshader`），排除 `build/`、`.venv-art/`、"
                 "`.godot/`、`assets/`、`docs/`、`node_modules/` 等生成物/二进制/文档目录。")
    lines.append("- 只数**有效代码行**：去掉空行与纯注释行（GDScript/Python/Shell 的 `#`，Shader 的 `//` 与 `/* */`）；"
                 "带代码的行尾注释不剥离（该行有代码就计入）。")
    lines.append("- 统计工具：`tools/code_stats.py`（只读文本，不运行仓库代码）。")
    lines.append("")
    lines.append("## 汇总")
    lines.append("")
    lines.append("| 指标 | 数值 |")
    lines.append("| --- | --- |")
    lines.append(f"| 源码文件数 | {total_files} |")
    lines.append(f"| 原始行数（含空行/注释） | {total_lines} |")
    lines.append(f"| **有效代码行合计** | **{total_eff}** |")
    lines.append(f"| 其中：游戏代码（`scripts/`） | {game_eff} |")
    lines.append(f"| 其中：测试代码（`tests/` + `tools/*_test.py`） | {test_eff} |")
    lines.append("")
    lines.append("## 按语言")
    lines.append("")
    lines.append("| 语言 | 文件数 | 原始行数 | 有效代码行 |")
    lines.append("| --- | ---: | ---: | ---: |")
    for lang, (n, t, e) in sorted(by_lang.items(), key=lambda kv: -kv[1][2]):
        lines.append(f"| {lang} | {n} | {t} | {e} |")
    lines.append("")
    lines.append("## 按目录（一级）")
    lines.append("")
    lines.append("| 目录 | 文件数 | 原始行数 | 有效代码行 |")
    lines.append("| --- | ---: | ---: | ---: |")
    for d, (n, t, e) in sorted(by_dir.items(), key=lambda kv: -kv[1][2]):
        lines.append(f"| `{d}/` | {n} | {t} | {e} |")
    lines.append("")
    lines.append("## 按目录（二级，`scripts/` 与 `tools/`）")
    lines.append("")
    sub: dict[str, list[int]] = {}
    for rel, _lang, _top, _t, eff in rows:
        parts = pathlib.Path(rel).parts
        if parts[0] in ("scripts", "tools") and len(parts) > 2:
            key = "/".join(parts[:2])
            s = sub.setdefault(key, [0, 0])
            s[0] += 1
            s[1] += eff
    lines.append("| 子目录 | 文件数 | 有效代码行 |")
    lines.append("| --- | ---: | ---: |")
    for key, (n, e) in sorted(sub.items(), key=lambda kv: -kv[1][1]):
        lines.append(f"| `{key}/` | {n} | {e} |")
    lines.append("")
    lines.append("## 说明")
    lines.append("")
    lines.append("- 未计入：场景/资源文件（`.tscn` / `.tres`）、配置（`project.godot`）、文档（Markdown）、"
                 "美术资源（PNG）与生成物（`build/`、`.godot/`）。")
    lines.append("- 仓库为 Git 仓库（含完整提交历史），工作量按仓库源码统计；测试代码单独列出，不靠注释/空白凑行数。")
    lines.append("")

    report = "\n".join(lines)
    print(report)
    if out_path is not None:
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(report if report.endswith("\n") else report + "\n", encoding="utf-8")
        print(f"\n已写入 {out_path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
