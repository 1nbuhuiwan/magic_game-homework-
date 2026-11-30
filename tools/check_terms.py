#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""术语一致性检查：一项工作只用一种说法。

规则（以 GLOSSARY.md 的「术语迁移」为准）：

* 现行文档里不该出现旧称（主法师 / 祝福法师 / 沼泽 / 神殿 / 新森林 / 自检 / 冒烟 …）；
* 历史文档（顶部有「历史文档」横幅）整体豁免 —— 记录不改写；
* 现行文档里如果要在「旧版」段落里引用旧称，那段必须有 `> **旧版` 横幅（或行内说明「旧版」）；
* GLOSSARY.md 和 CONTRIBUTING.md 是术语定义本身，豁免。

用法：
    python3 tools/check_terms.py          # 有问题退出码 1
    python3 tools/check_terms.py -v       # 同时打印通过的文件数
"""

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

#: 旧称 → 现称（与 GLOSSARY.md 的「术语迁移」保持一致）
DEPRECATED = {
    "主法师": "（已删除）选一个初始元素微精灵",
    "祝福法师": "（已删除）选一个初始元素微精灵",
    "沼泽": "污地",
    "神殿": "圣殿",
    "新森林": "森林关卡",
    "英雄专属数值": "专属数值",
    "主角数值": "专属数值",
    "自检": "测试",
    "冒烟": "测试",
    "弧表盘": "表盘",
    "圆环": "表盘 / 色环",
    "法器附魔": "武器附魔",
    "临时自检": "测试",
}

#: 术语定义本身，豁免
EXEMPT_FILES = {"GLOSSARY.md", "CONTRIBUTING.md"}
#: 历史文档横幅
HISTORY_MARK = "历史文档（2026-11-21"
#: 旧版段落标记
OLD_MARKS = ("> **旧版", "旧版（2026-11-21")
SCAN_SUFFIXES = {".md"}


def iter_docs():
    for p in sorted(ROOT.rglob("*.md")):
        if any(part in (".godot", ".git", "build", ".venv-art") for part in p.parts):
            continue
        if p.suffix in SCAN_SUFFIXES:
            yield p


def check_file(path):
    """返回 [(行号, 旧称, 行内容)]。"""
    text = path.read_text(encoding="utf-8")
    lines = text.split("\n")
    if any(HISTORY_MARK in ln for ln in lines[:6]):
        return []  # 历史文档整体豁免
    if path.relative_to(ROOT).as_posix() in EXEMPT_FILES:
        return []

    bad = []
    old_ctx = False
    for i, ln in enumerate(lines):
        stripped = ln.lstrip()
        if stripped.startswith("#"):
            # 标题里写着"旧版"就当作旧版段落
            old_ctx = "旧版" in stripped
        elif any(m in ln for m in OLD_MARKS):
            old_ctx = True
        elif "> **当前版本" in ln:
            old_ctx = False
        elif stripped.startswith("|") and "旧版" in ln:
            old_ctx = True
        if old_ctx or "旧版" in ln:
            continue
        for term in DEPRECATED:
            if term in ln:
                bad.append((i + 1, term, ln.strip()))
    return bad


def main(argv):
    verbose = "-v" in argv or "--verbose" in argv
    problems = 0
    scanned = 0
    for path in iter_docs():
        scanned += 1
        for line_no, term, text in check_file(path):
            problems += 1
            rel = path.relative_to(ROOT)
            print(f"{rel}:{line_no}: 旧称「{term}」→ 应为「{DEPRECATED[term]}」")
            print(f"    {text[:120]}")
    if verbose:
        print(f"扫描 {scanned} 篇 Markdown。")
    if problems:
        print(f"\n✗ {problems} 处不一致。改完再跑一次（术语表见 GLOSSARY.md）。")
        return 1
    print(f"✓ 术语一致（扫描 {scanned} 篇 Markdown）。")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
