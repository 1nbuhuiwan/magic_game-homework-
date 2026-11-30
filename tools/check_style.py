#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""代码/文档风格检查：让"格式化"有一条命令可跑。

Godot 没有官方 lint，gdformat 会重排全仓库（本项目不采用），所以这里只查
**能一票否决、且不产生风格争论**的四件事：

1. UTF-8 且没有 BOM；
2. 换行为 LF（不许 CRLF）；
3. 文件末尾有且只有一个换行；
4. 行尾没有空白。

`assets/` 下的第三方素材与 `.import` 缓存不查（不是我们的文本）。
规则写在 `.editorconfig` 里，两边保持一致。

用法：
    python3 tools/check_style.py [-v]
"""

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEXT_SUFFIXES = {
    ".md", ".gd", ".py", ".yml", ".yaml", ".json", ".tscn", ".tres",
    ".gdshader", ".shader", ".cfg", ".godot", ".import", ".sh", ".ini", ".txt",
}
SKIP_DIRS = {".git", ".godot", "build", ".venv-art", "node_modules", "assets", ".artifacts"}
SKIP_FILES = {"icon.svg"}  # 矢量图，不是我们的文本


def iter_files():
    for p in sorted(ROOT.rglob("*")):
        if not p.is_file():
            continue
        if any(part in SKIP_DIRS for part in p.relative_to(ROOT).parts):
            continue
        if p.name in SKIP_FILES or p.suffix in {".uid", ".png", ".jpg", ".webp", ".pdf", ".docx"}:
            continue
        if p.suffix not in TEXT_SUFFIXES and p.name not in {".gitignore", ".editorconfig", "Makefile"}:
            continue
        yield p


def check(path):
    problems = []
    raw = path.read_bytes()
    if raw.startswith(b"\xef\xbb\xbf"):
        problems.append((1, "有 BOM"))
        raw = raw[3:]
    if b"\r\n" in raw:
        problems.append((1, "有 CRLF 换行"))
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError as e:
        problems.append((e.start, "不是 UTF-8"))
        return problems
    if not text.endswith("\n"):
        problems.append((len(text.split("\n")), "末尾没有换行"))
    elif text.endswith("\n\n") and path.suffix in {".gd", ".py", ".md"}:
        problems.append((len(text.split("\n")), "末尾有多余空行"))
    for i, line in enumerate(text.split("\n"), start=1):
        if line != line.rstrip():
            problems.append((i, "行尾有空白"))
    return problems


def main(argv):
    verbose = "-v" in argv or "--verbose" in argv
    files = list(iter_files())
    bad = 0
    for p in files:
        for line, why in check(p):
            bad += 1
            print(f"{p.relative_to(ROOT)}:{line}: {why}")
    if verbose:
        print(f"扫描 {len(files)} 个文本文件。")
    if bad:
        print(f"\n✗ {bad} 处风格问题（规则见 .editorconfig）。")
        return 1
    print(f"✓ 风格一致（{len(files)} 个文本文件）。")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
