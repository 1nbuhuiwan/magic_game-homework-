#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CI 供应链检查：`uses:` 必须 pin 到 40 位 commit SHA。

安全审查 S1（2026-12-07）：GitHub Actions 的 tag/分支引用可以被 action 作者重指向，
等于把 token 交给可能被换掉的代码。这里把"必须 pin SHA"变成静态检查，`make check` 会跑。

用法：python3 tools/check_ci_pins.py
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHA_RE = re.compile(r"^[0-9a-f]{40}$")
USES_RE = re.compile(r"^\s*(?:-\s*)?uses:\s*([^\s#]+)")
# 允许的例外：本地 action（./）和 docker 镜像（不适用 tag 重指向）
LOCAL_PREFIXES = ("./", "docker://")


def main() -> int:
    problems = []
    files = sorted((ROOT / "ci").glob("*.yml")) + sorted((ROOT / ".github/workflows").glob("*.yml"))
    for path in files:
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            m = USES_RE.match(line)
            if not m:
                continue
            ref = m.group(1)
            if ref.startswith(LOCAL_PREFIXES):
                continue
            if "@" not in ref:
                problems.append((path, lineno, ref, "没有 @ 版本"))
                continue
            target, _, version = ref.partition("@")
            if not SHA_RE.match(version):
                problems.append((path, lineno, ref, "没 pin 到 40 位 SHA"))
    for path, lineno, ref, why in problems:
        print("%s:%d  %s  —— %s" % (path.relative_to(ROOT), lineno, ref, why))
    if problems:
        print("\n✗ %d 个 action 没 pin SHA（tag 可以被重指向，见安全审查 S1）" % len(problems))
        return 1
    print("✓ CI action 全部 pin 到 commit SHA（%d 个文件）" % len(files))
    return 0


if __name__ == "__main__":
    sys.exit(main())
