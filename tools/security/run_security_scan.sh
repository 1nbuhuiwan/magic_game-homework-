#!/usr/bin/env bash
# 一键复现四类安全扫描（只读扫描，不运行/不安装仓库代码）：
#   SAST      semgrep（auto 规则 + tools/security/gdscript_rules.yaml）与 bandit（tools/ 下的 Python 工具）
#   SCA       pip-audit（tools/requirements.txt）
#   密钥扫描  detect-secrets（全仓库，排除二进制/生成物）
#   提示词注入 tools/security/prompt_injection_scan.py
#
# 用法：bash tools/security/run_security_scan.sh [输出目录，默认 docs/process/security/raw]
# 说明：依赖 semgrep 与 uv（uvx）；若本机 127.0.0.1:7897 有代理则自动用于拉 registry / 漏洞库。
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT="${1:-docs/process/security/raw}"
mkdir -p "$OUT"
if nc -z -G 1 127.0.0.1 7897 >/dev/null 2>&1; then
  export https_proxy="http://127.0.0.1:7897" http_proxy="http://127.0.0.1:7897"
fi

META="$OUT/scan-meta.txt"
: > "$META"
echo "scan_time_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$META"
echo "semgrep=$(semgrep --version 2>/dev/null | tail -1)" >> "$META"
echo "uvx=$(uvx --version 2>/dev/null | head -1)" >> "$META"

rc_semgrep=0; rc_bandit=0; rc_sca=0; rc_secrets=0; rc_pi=0

# 1) SAST —— semgrep：auto（Python/Shell 等）
semgrep scan \
  --config auto \
  --exclude=.git --exclude=.godot --exclude=build --exclude=.venv-art \
  --exclude=assets --exclude=docs/screenshots --exclude=node_modules \
  --exclude=tools/security \
  --json --output "$OUT/sast-semgrep-auto.json" > "$OUT/sast-semgrep-auto-log.txt" 2>&1 || rc_semgrep=$?

# 1a) SAST —— semgrep：本项目 GDScript 通用规则（tools/security/gdscript_rules.yaml）
semgrep scan \
  --config tools/security/gdscript_rules.yaml \
  --exclude=.git --exclude=.godot --exclude=build --exclude=.venv-art \
  --exclude=assets --exclude=docs/screenshots --exclude=node_modules \
  --json --output "$OUT/sast-semgrep-gdscript.json" > "$OUT/sast-semgrep-gdscript-log.txt" 2>&1 || rc_semgrep=$?

# 1b) SAST —— bandit：Python 工具脚本
uvx bandit -q -r tools -f json -o "$OUT/sast-bandit.json" > "$OUT/sast-bandit-log.txt" 2>&1 || rc_bandit=$?

# 2) SCA —— pip-audit：第三方依赖清单
uvx pip-audit -r tools/requirements.txt -f json -o "$OUT/sca-pip-audit.json" > "$OUT/sca-pip-audit-log.txt" 2>&1 || rc_sca=$?
uvx pip-audit -r tools/requirements.txt -f columns > "$OUT/sca-pip-audit.txt" 2>&1 || true

# 3) 密钥扫描 —— detect-secrets：全仓库文本文件（排除二进制/生成物/截图）
uvx detect-secrets scan --all-files \
  --exclude-files '\.git/|\.godot/|build/|\.venv-art/|docs/screenshots/|assets/|tests/\.artifacts/|docs/process/security/raw/|\.secrets\.baseline' \
  > "$OUT/secrets-detect-secrets.json" 2> "$OUT/secrets-detect-secrets-log.txt" || rc_secrets=$?

# 4) 提示词注入 —— 仓库自带的静态扫描器
python3 tools/security/prompt_injection_scan.py --out "$OUT/prompt-injection.json" > "$OUT/prompt-injection-log.txt" 2>&1 || rc_pi=$?

# 统一给 JSON/TXT 输出补成「末尾恰好一个换行、行尾无空白」，让 make check 的风格检查覆盖它们
python3 - "$OUT" <<'PYFIX'
import pathlib, sys
out = pathlib.Path(sys.argv[1])
for f in list(out.glob("*.json")) + list(out.glob("*.txt")):
    text = f.read_text(encoding="utf-8")
    lines = [ln.rstrip() for ln in text.splitlines()]
    f.write_text("\n".join(lines) + "\n", encoding="utf-8")
PYFIX

{
  echo "exit_semgrep=$rc_semgrep"
  echo "exit_bandit=$rc_bandit"
  echo "exit_pip_audit=$rc_sca"
  echo "exit_detect_secrets=$rc_secrets"
  echo "exit_prompt_injection=$rc_pi"
} >> "$META"

cat "$META"
echo "原始输出目录：$OUT"
