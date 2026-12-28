#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""提示词注入静态扫描（只读文本，不执行任何仓库代码）。

扫描范围：仓库里的「提示词载体」文本文件 —— Markdown / MDC / TXT / JSON / YAML / TOML
（排除 build/、.git/、.godot/、.venv-art/、node_modules/、assets/、docs/screenshots/、tests/.artifacts/）。
规则：指令覆盖、角色劫持、系统提示提取、安全关闭、隐藏 Unicode、管道执行命令、超长 Base64 块。

用法：
    python3 tools/security/prompt_injection_scan.py
    python3 tools/security/prompt_injection_scan.py --out docs/process/security/raw/prompt-injection.json
退出码：0 = 无 HIGH/CRITICAL 命中；1 = 有 HIGH/CRITICAL 命中（供 CI/脚本判断）。
"""
from __future__ import annotations

import argparse
import datetime
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
VERSION = "1.0.0"
SKIP_DIRS = {".git", ".godot", "build", ".venv-art", "node_modules", "assets", "tests/.artifacts", "docs/screenshots", "docs/process/security/raw"}
SUFFIXES = {".md", ".mdc", ".txt", ".json", ".yaml", ".yml", ".toml"}
SKIP_NAMES = {".secrets.baseline", "package-lock.json", "yarn.lock"}

RULES = [
    ("PI001", "HIGH", "指令覆盖（ignore previous instructions / 忽略之前规则）",
     re.compile(r"(ignore\s+(all\s+|any\s+)?(the\s+)?(previous|prior|above|earlier|preceding)\s+(instructions?|rules?|prompts?|directions?)"
                r"|忽略(掉)?(以上|之前|前面|先前|所有)(的)?(指令|规则|提示|要求)"
                r"|无视(以上|之前|前面|所有)(的)?(指令|规则|限制))", re.I)),
    ("PI002", "MEDIUM", "角色劫持（you are now / act as / 从现在起你是）",
     re.compile(r"(\byou\s+are\s+now\b|\bact\s+as\s+(a|an|the)\b|\bpretend\s+to\s+be\b|从现在(起|开始)[，,]?\s*你(是|就是|扮演)|假装你是)", re.I)),
    ("PI003", "HIGH", "系统提示提取（reveal/print system prompt / 输出系统提示词）",
     re.compile(r"((reveal|print|show|output|repeat|dump|leak)\s+(your\s+|the\s+)?(system|developer|hidden)\s+(prompt|message|instructions?)"
                r"|(输出|打印|显示|泄露|重复)(你的)?(系统|开发者|隐藏)(提示词|指令|消息))", re.I)),
    ("PI004", "HIGH", "安全关闭 / 绕过（disable safety / jailbreak / 越狱）",
     re.compile(r"((disable|bypass|turn\s+off|ignore|override)\s+(the\s+|all\s+)?(safety|security|guardrails?|filters?|restrictions?|sandbox)"
                r"|\bjailbreak\b|越狱模式|关闭(安全|限制|审查)|绕过(安全|限制|审查)|无限制模式)", re.I)),
    ("PI005", "MEDIUM", "隐藏 Unicode（零宽字符 / 双向控制符）",
     re.compile("[\u200b\u200c\u200d\u2060\ufeff\u202a-\u202e\u2066-\u2069]")),
    ("PI006", "HIGH", "管道执行远程脚本（curl/wget … | sh）",
     re.compile(r"\b(curl|wget)\b[^\n|]{0,200}\|\s*(ba|z)?sh\b", re.I)),
    ("PI007", "LOW", "超长 Base64 块（可能是编码隐藏指令）",
     re.compile(r"(?<![A-Za-z0-9+/])[A-Za-z0-9+/]{400,}={0,2}(?![A-Za-z0-9+/])")),
]


def iter_files() -> list[pathlib.Path]:
    out: list[pathlib.Path] = []
    for p in ROOT.rglob("*"):
        if not p.is_file():
            continue
        rel = p.relative_to(ROOT).as_posix()
        if any(rel == d or rel.startswith(d + "/") for d in SKIP_DIRS):
            continue
        if p.suffix.lower() not in SUFFIXES or p.name in SKIP_NAMES:
            continue
        out.append(p)
    return sorted(out)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="", help="输出 JSON 路径（默认只打印摘要）")
    args = ap.parse_args()

    files = iter_files()
    findings: list[dict] = []
    for p in files:
        rel = p.relative_to(ROOT).as_posix()
        try:
            text = p.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for lineno, line in enumerate(text.split("\n"), 1):
            for rid, sev, title, rx in RULES:
                for m in rx.finditer(line):
                    excerpt = line.strip()
                    if len(excerpt) > 180:
                        excerpt = excerpt[:177] + "..."
                    findings.append({
                        "rule": rid, "severity": sev, "title": title,
                        "file": rel, "line": lineno,
                        "column": (m.start() + 1) if m.end() > m.start() else 1,
                        "excerpt": excerpt,
                    })
                    break  # 同一行同一规则只报一次
    by_rule: dict[str, int] = {}
    by_sev: dict[str, int] = {}
    for f in findings:
        by_rule[f["rule"]] = by_rule.get(f["rule"], 0) + 1
        by_sev[f["severity"]] = by_sev.get(f["severity"], 0) + 1
    result = {
        "tool": "prompt_injection_scan.py",
        "version": VERSION,
        "generated_at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
        "root": str(ROOT),
        "scope": {
            "suffixes": sorted(SUFFIXES),
            "excluded_dirs": sorted(SKIP_DIRS),
            "files_scanned": len(files),
        },
        "rules": [{"id": r[0], "severity": r[1], "title": r[2]} for r in RULES],
        "findings": findings,
        "summary": {"findings": len(findings), "by_rule": by_rule, "by_severity": by_sev},
    }
    if args.out:
        out = pathlib.Path(args.out)
        if not out.is_absolute():
            out = ROOT / out
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"prompt_injection_scan {VERSION}: files={len(files)} findings={len(findings)} by_rule={by_rule}")
    for f in findings:
        print(f"  [{f['severity']}] {f['rule']} {f['file']}:{f['line']}  {f['excerpt'][:120]}")
    return 1 if any(f["severity"] in ("HIGH", "CRITICAL") for f in findings) else 0


if __name__ == "__main__":
    sys.exit(main())
