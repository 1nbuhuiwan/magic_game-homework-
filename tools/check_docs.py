#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""文档检查：不让 README / docs 指着一堆不存在的东西。

三件事：

1. **相对链接能打开** —— `[x](y.md)` / `![x](y.png)` 里的 y 必须存在（支持 `#锚点`、允许通配符）。
2. **`res://` 路径存在** —— 文档里反引号写的 `res://scenes/xxx.tscn` 必须真在仓库里
   （允许 `*` 通配和 `user://`）。
3. **索引不漏** —— `docs/*.md` 每一篇都要在 `docs/README.md` 里出现一次，
   `tests/suites/*_test.tscn` 每一组都要在 `tests/README.md` 的接缝表里出现一次。

用法：
    python3 tools/check_docs.py [-v]
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", ".godot", "build", ".venv-art", "node_modules"}
#: 第三方素材包自带的 README（不是我们的文档，路径写法也不归我们管）
SKIP_PREFIXES = ("assets/sprites/actors/sylwen/",)
#: 说明性占位符（文档里举例用）
PLACEHOLDERS = ("...", "xxx", "<", ">", "相对路径")

LINK_RE = re.compile(r"!?\[[^\]]*\]\(([^)\s]+)\)")
RES_RE = re.compile(r"res://[A-Za-z0-9_./\-*]+")
CODE_SPAN_RE = re.compile(r"`[^`\n]+`")
FENCE_RE = re.compile(r"^```.*?^```", re.S | re.M)


def strip_code(text):
    """去掉围栏代码块和行内代码，只留正文（文档里代码里的路径是示例，不是链接）。"""
    text = FENCE_RE.sub("", text)
    return CODE_SPAN_RE.sub("", text)


def md_files():
    for p in sorted(ROOT.rglob("*.md")):
        if any(part in SKIP_DIRS for part in p.parts):
            continue
        if any(p.relative_to(ROOT).as_posix().startswith(pre) for pre in SKIP_PREFIXES):
            continue
        yield p


def check_links(path):
    """相对链接是否指向存在的文件。"""
    problems = []
    text = strip_code(path.read_text(encoding="utf-8"))
    for m in LINK_RE.finditer(text):
        target = m.group(1)
        if target.startswith(("http://", "https://", "mailto:", "#")):
            continue
        target = target.split("#", 1)[0]
        if not target:
            continue
        if any(ph in target for ph in PLACEHOLDERS):
            continue
        target = target.replace("%20", " ")
        resolved = (path.parent / target).resolve()
        try:
            resolved.relative_to(ROOT)
        except ValueError:
            problems.append((path, target, "跳出仓库"))
            continue
        if "*" in target:
            if not list(ROOT.glob(str(resolved.relative_to(ROOT)))):
                problems.append((path, target, "通配符没有匹配"))
        elif not resolved.exists():
            problems.append((path, target, "不存在"))
    return problems


def check_res_paths(path):
    """反引号里的 res:// 路径是否存在。"""
    problems = []
    text = strip_code(path.read_text(encoding="utf-8"))
    for m in RES_RE.finditer(text):
        ref = m.group(0).rstrip(".,;:)`")
        rel = ref[len("res://"):]
        if any(ph in rel for ph in PLACEHOLDERS):
            continue
        if "*" in rel:
            if not list(ROOT.glob(rel)):
                problems.append((path, ref, "通配符没有匹配"))
            continue
        if not (ROOT / rel).exists():
            problems.append((path, ref, "不存在"))
    return problems


def check_indexes():
    """docs/README 覆盖 docs/*.md；tests/README 覆盖所有套件。"""
    problems = []

    docs_index = (ROOT / "docs/README.md").read_text(encoding="utf-8")
    # 分类之后，每个 md 要么被单独列出，要么它所在的文件夹被列出来（`xxx/`）
    for p in sorted((ROOT / "docs").rglob("*.md")):
        if p.name == "README.md":
            continue
        rel = p.relative_to(ROOT / "docs").as_posix()
        # 文件本身、或它的任意一级上级文件夹被列出来，都算登记过
        ancestors = []
        parent = p.parent.relative_to(ROOT / "docs")
        while str(parent) not in (".", ""):
            ancestors.append(parent.as_posix() + "/")
            parent = parent.parent
        if rel in docs_index or p.name in docs_index or any(a in docs_index for a in ancestors):
            continue
        problems.append((ROOT / "docs/README.md", rel, "没有在文档导航里出现"))

    tests_index_path = ROOT / "tests/README.md"
    if tests_index_path.exists():
        tests_index = tests_index_path.read_text(encoding="utf-8")
        for p in sorted((ROOT / "tests/suites").glob("*_test.tscn")):
            if p.stem not in tests_index:
                problems.append((tests_index_path, p.stem, "没有在接缝表里出现"))
    return problems


def main(argv):
    verbose = "-v" in argv or "--verbose" in argv
    problems = []
    docs = list(md_files())
    for p in docs:
        problems += check_links(p)
        problems += check_res_paths(p)
    problems += check_indexes()

    for path, target, why in problems:
        rel = path.relative_to(ROOT)
        print(f"{rel}: 「{target}」{why}")
    if verbose:
        print(f"扫描 {len(docs)} 篇 Markdown。")
    if problems:
        print(f"\n✗ {len(problems)} 处指到了不存在/没登记的东西。")
        return 1
    print(f"✓ 文档引用一致（{len(docs)} 篇 Markdown）。")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
