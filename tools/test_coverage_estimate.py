#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""静态估算测试对 `scripts/` 模块的覆盖度（课程作业「代码测试」证据）。

口径（不运行任何测试/游戏代码，只读文本）：
- 模块 = `scripts/**/*.gd`（git 跟踪）；
- 一个模块算「被测试覆盖」，只要任一测试套件通过以下任一方式触及它：
  1) 测试文本里直接出现该脚本的 `res://scripts/...gd` 路径；
  2) 测试加载的 `.tscn`（可追一层嵌套场景）挂载了该脚本；
  3) 测试文本提到该脚本的 autoload 名（`project.godot [autoload]`）或 `class_name`；
  4) 被已覆盖的脚本 `preload/load/extends` 引用，或其 `class_name` 出现在已覆盖脚本里（传递闭包）；
  5) 已覆盖脚本加载的 `.tscn` 里挂载的脚本。
- 这是**模块级**静态估算，不等于行/分支覆盖率；没有覆盖的行数统计。
- 断言条数来自 `tests/baseline.tsv`（运行期基线），不是本脚本跑出来的。

用法：
    python3 tools/test_coverage_estimate.py
    python3 tools/test_coverage_estimate.py --out docs/process/测试覆盖报告.md
"""
from __future__ import annotations

import datetime
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT_RE = re.compile(r"res://scripts/[A-Za-z0-9_/]+\.gd")
SCENE_RE = re.compile(r"res://scenes/[A-Za-z0-9_/]+\.tscn")
SCENE_SCRIPT_RE = re.compile(r'path="(res://scripts/[A-Za-z0-9_/]+\.gd)"')
SCENE_CHILD_RE = re.compile(r'path="(res://scenes/[A-Za-z0-9_/]+\.tscn)"')
CLASS_RE = re.compile(r"^class_name\s+([A-Za-z_][A-Za-z0-9_]*)", re.M)
EXTENDS_RE = re.compile(r'^extends\s+"(res://scripts/[A-Za-z0-9_/]+\.gd)"', re.M)


def read(rel: str) -> str:
    return (ROOT / rel).read_text(encoding="utf-8", errors="replace")


def tracked_files() -> list[str]:
    out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z"],
                         check=True, capture_output=True).stdout.decode("utf-8")
    return [p for p in out.split("\0") if p]


def scripts_of_scene(scene: str, depth: int = 1) -> set[str]:
    rel = scene.replace("res://", "")
    path = ROOT / rel
    if not path.exists():
        return set()
    text = path.read_text(encoding="utf-8", errors="replace")
    found = set(SCENE_SCRIPT_RE.findall(text))
    if depth > 0:
        for child in SCENE_CHILD_RE.findall(text):
            if (ROOT / child.replace("res://", "")).exists():
                found |= scripts_of_scene(child, depth - 1)
    return found


def main() -> int:
    out_path = None
    args = sys.argv[1:]
    if "--out" in args:
        out_path = pathlib.Path(args[args.index("--out") + 1])
        if not out_path.is_absolute():
            out_path = ROOT / out_path

    files = tracked_files()
    modules = sorted(p for p in files if p.startswith("scripts/") and p.endswith(".gd"))
    mtext = {m: read(m) for m in modules}

    class_of: dict[str, str] = {}
    for m in modules:
        for cls in CLASS_RE.findall(mtext[m]):
            class_of.setdefault(cls, m)

    autoload: dict[str, str] = {}
    cfg = read("project.godot")
    if "[autoload]" in cfg:
        block = cfg.split("[autoload]", 1)[1].split("\n[", 1)[0]
        for line in block.splitlines():
            mt = re.match(r'^([A-Za-z_][A-Za-z0-9_]*)="\*?(res://scripts/[^"]+\.gd)"', line.strip())
            if mt:
                autoload[mt.group(1)] = mt.group(2).replace("res://", "")

    godot_suites = sorted(p for p in files if p.startswith("tests/suites/") and p.endswith("_test.gd"))
    py_suites = sorted(p for p in files if p.startswith("tools/") and p.endswith("_test.py"))

    covered: set[str] = set()
    reason: dict[str, set[str]] = {}

    def mark(rel: str, why: str) -> None:
        rel = rel.replace("res://", "")
        if rel in mtext:
            covered.add(rel)
            reason.setdefault(rel, set()).add(why)

    for suite in godot_suites:
        text = read(suite)
        suite_name = pathlib.Path(suite).stem
        for s in SCRIPT_RE.findall(text):
            mark(s, suite_name)
        for sc in SCENE_RE.findall(text):
            for s in scripts_of_scene(sc):
                mark(s, suite_name)
        for name, rel in autoload.items():
            if re.search(r"\b%s\b" % re.escape(name), text):
                mark(rel, suite_name)
        for cls, rel in class_of.items():
            if re.search(r"\b%s\b" % re.escape(cls), text):
                mark(rel, suite_name)

    # 传递闭包：被已覆盖脚本引用到的脚本 / 场景里的脚本 / class_name 引用
    changed = True
    while changed:
        changed = False
        before = len(covered)
        for m in list(covered):
            text = mtext[m]
            refs = set(SCRIPT_RE.findall(text)) | set(EXTENDS_RE.findall(text))
            for sc in SCENE_RE.findall(text):
                refs |= scripts_of_scene(sc)
            for ref in refs:
                if ref.replace("res://", "") in mtext:
                    mark(ref, "via " + pathlib.Path(m).name)
            for cls, rel in class_of.items():
                if re.search(r"\b%s\b" % re.escape(cls), text):
                    mark(rel, "via " + pathlib.Path(m).name)
            for name, rel in autoload.items():
                if re.search(r"\b%s\b" % re.escape(name), text):
                    mark(rel, "via " + pathlib.Path(m).name)
        changed = len(covered) > before

    # 断言基线
    baseline: list[tuple[str, int]] = []
    bpath = ROOT / "tests" / "baseline.tsv"
    if bpath.exists():
        for line in bpath.read_text(encoding="utf-8").splitlines():
            if not line.strip() or line.startswith("#"):
                continue
            parts = line.split("\t")
            if len(parts) == 2 and parts[1].strip().isdigit():
                baseline.append((parts[0], int(parts[1])))
    total_assert = sum(v for _, v in baseline)

    by_dir: dict[str, list[int]] = {}
    for m in modules:
        parts = pathlib.Path(m).parts
        key = parts[1] if len(parts) > 2 else "(scripts 根)"
        d = by_dir.setdefault(key, [0, 0])
        d[0] += 1
        if m in covered:
            d[1] += 1

    pct = (100.0 * len(covered) / len(modules)) if modules else 0.0
    lines: list[str] = []
    lines.append("# 测试与静态覆盖报告")
    lines.append("")
    lines.append("> 本文件由 `python3 tools/test_coverage_estimate.py --out docs/process/测试覆盖报告.md` 生成，"
                 f"生成时间：{datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}。")
    lines.append("")
    lines.append("## 1. 测试框架与目录结构")
    lines.append("")
    lines.append("- **Godot 套件**：`tests/suites/<能力>_test.tscn` + 同名 `.gd`，自定义无头 SceneTree 场景（每个套件是 Node 场景），"
                 "由 `tests/run.sh` 发现并 `godot --headless --path . <场景>` 执行；断言打印 `TEST PASS / TEST FAIL`。")
    lines.append("- **Python 单测**：`tools/*_test.py`（`unittest`），由 `tests/run.sh` 用 `python3` 执行。")
    lines.append("- **统一入口**：`make test` / `bash tests/run.sh`；单套件 `make test-one SUITE=forest`；"
                 "断言条数基线 `tests/baseline.tsv`（改了测试跑 `make baseline`）。")
    lines.append("- **CI**：`ci/tests.yml`（GitHub Actions：装 Godot 4.7.2 无头 → 导入资源 → 跑全量；"
                 "启用方法写在文件头，因为推送 workflow 文件需要 `workflow` scope 的 token）。")
    lines.append("- **辅助**：`tests/support/`（截图封装等）；`tests/README.md` 是「接缝表」，记录每个套件覆盖什么、不覆盖什么。")
    lines.append("")
    lines.append("## 2. 规模")
    lines.append("")
    lines.append(f"- Godot 套件：**{len(godot_suites)}** 个；Python 单测：**{len(py_suites)}** 个；合计 **{len(godot_suites) + len(py_suites)}** 个。")
    lines.append(f"- 断言基线：**{total_assert}** 条（来自 `tests/baseline.tsv`，共 {len(baseline)} 个套件条目）。")
    lines.append("")
    lines.append("| 套件 | 断言数 |")
    lines.append("| --- | ---: |")
    for name, cnt in baseline:
        lines.append(f"| `{name}` | {cnt} |")
    lines.append("")
    lines.append("## 3. 静态覆盖估算（模块级，`scripts/**/*.gd`）")
    lines.append("")
    lines.append(f"- 模块总数：**{len(modules)}**；被至少一个套件触及：**{len(covered)}**；"
                 f"静态估算覆盖率：**{pct:.1f}%**。")
    lines.append("")
    lines.append("| `scripts/` 子目录 | 模块数 | 被测试触及 | 覆盖率 |")
    lines.append("| --- | ---: | ---: | ---: |")
    for key, (n, c) in sorted(by_dir.items(), key=lambda kv: (-kv[1][1] / kv[1][0] if kv[1][0] else 0, kv[0])):
        lines.append(f"| `{key}` | {n} | {c} | {(100.0 * c / n) if n else 0.0:.1f}% |")
    lines.append("")
    uncovered = [m for m in modules if m not in covered]
    lines.append("### 未被静态估算触及的模块（未计入上面的覆盖）")
    lines.append("")
    if uncovered:
        for m in uncovered:
            lines.append(f"- `{m}`")
    else:
        lines.append("- 无（所有 `scripts/**/*.gd` 都被至少一个套件直接或间接引用）。")
    lines.append("")
    lines.append("## 4. 口径与局限")
    lines.append("")
    lines.append("- 只看**测试套件文本 / 其加载场景挂载的脚本 / autoload 与 class_name 引用 / 被覆盖脚本的依赖闭包**，"
                 "不执行测试，不统计行覆盖率、分支覆盖率；模块被引用 ≠ 每条分支都被断言。")
    lines.append("- `scripts/demo/`、`scripts/debug/` 这类调试/演示脚本可能只在编辑器/调试模式加载，是否被触及以本表为准。")
    lines.append("- 各套件真正的接缝与不覆盖范围见 `tests/README.md`；关键行为断言示例："
                 "`temple_gate_choice_test`、`hero_ult_test`、`dimension_flow_test`、`ocean_test`、`desert_test`、`monster_contract_test`。")
    lines.append("- 复算：`python3 tools/test_coverage_estimate.py`（只读文本）。")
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
