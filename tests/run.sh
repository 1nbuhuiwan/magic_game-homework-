#!/usr/bin/env bash
# Mage Odyssey —— 自动测试统一入口。
#
#   tests/run.sh                     跑全部套件
#   tests/run.sh forest              只跑名字里含 "forest" 的套件
#   tests/run.sh --list              列出所有套件
#   tests/run.sh --update-baseline   重写 tests/baseline.tsv（改完测试之后用）
#   tests/run.sh -v                  额外打印每个套件的日志尾部
#
# 封闭性（同样输入 → 同样结果）：
#   * 引擎版本必须和 project.godot 的 config/features 一致（不一致直接失败，可用 ALLOW_ENGINE_MISMATCH=1 放行）；
#   * 每个套件开跑前清掉 user:// 里的存档/圣殿进度，跑完**恢复原样**（不弄丢你本地的存档）；
#   * 关掉隔离：TEST_KEEP_STATE=1。
#
# 环境变量：
#   GODOT_BIN      Godot 可执行文件（默认自动找 /Applications/Godot.app/... 或 PATH 里的 godot）
#   TEST_FRAMES    每个套件的帧数上限，防止挂死（默认 6000 帧）
#   TEST_KEEP_STATE=1  不隔离 user:// 状态（调试用；此时结果可能依赖本机存档）
#
# 退出码：0 全绿 / 1 有断言失败 / 2 环境缺失或基线不一致。
set -uo pipefail

cd "$(dirname "$0")/.." || exit 2
ROOT="${PWD}"
BASELINE="tests/baseline.tsv"
ARTIFACTS="tests/.artifacts"
FRAMES="${TEST_FRAMES:-6000}"

FILTER=""
UPDATE=0
LIST=0
VERBOSE=0

usage() {
	cat <<'EOF'
用法: tests/run.sh [选项] [套件名过滤]

  --list              列出所有套件后退出
  --update-baseline   用本次结果重写 tests/baseline.tsv
  -v, --verbose       失败时额外打印日志尾部（默认只打印 FAIL 行）
  -h, --help          显示本说明

环境变量: GODOT_BIN（Godot 路径）、TEST_FRAMES（每套件帧数上限）
EOF
}

for arg in "$@"; do
	case "${arg}" in
		--update-baseline) UPDATE=1 ;;
		--list) LIST=1 ;;
		-v|--verbose) VERBOSE=1 ;;
		-h|--help) usage; exit 0 ;;
		-*) echo "未知参数: ${arg}" >&2; usage >&2; exit 2 ;;
		*) FILTER="${arg}" ;;
	esac
done

# ── 找 Godot ────────────────────────────────────────────────────────────────
if [ -z "${GODOT_BIN:-}" ]; then
	for cand in \
		"/Applications/Godot.app/Contents/MacOS/Godot" \
		godot4 godot godot-headless; do
		if command -v "${cand}" >/dev/null 2>&1; then
			GODOT_BIN="${cand}"
			break
		fi
	done
fi
if [ -z "${GODOT_BIN:-}" ] || ! command -v "${GODOT_BIN}" >/dev/null 2>&1; then
	echo "找不到 Godot。请设置 GODOT_BIN=/path/to/Godot 后重试。" >&2
	exit 2
fi

# ── 封闭构建：引擎版本 / 资源导入 / 用户目录 ────────────────────────────────
WANT_VERSION="$(sed -n 's/^config\/features=PackedStringArray("\([0-9][0-9.]*\)".*/\1/p' "${ROOT}/project.godot")"
HAVE_VERSION="$("${GODOT_BIN}" --version 2>/dev/null | sed -n 's/^\([0-9][0-9]*\.[0-9][0-9]*\).*/\1/p' | head -1)"
if [ -z "${HAVE_VERSION}" ]; then
	HAVE_VERSION="$("${GODOT_BIN}" --version 2>/dev/null | head -1)"
fi
if [ -n "${WANT_VERSION}" ] && [ "${HAVE_VERSION}" != "${WANT_VERSION}" ] && [ "${ALLOW_ENGINE_MISMATCH:-0}" != "1" ]; then
	echo "引擎版本不对：project.godot 要求 ${WANT_VERSION}.x，当前是 ${HAVE_VERSION}。" >&2
	echo "换对应版本的 Godot，或 ALLOW_ENGINE_MISMATCH=1 强行跑（结果可能不一样）。" >&2
	exit 2
fi
if [ ! -d "${ROOT}/.godot" ]; then
	echo "提示：还没导入资源，先跑 make import（首次 clone 必须做一次）。" >&2
fi

USER_DIR=""
if [ "${TEST_KEEP_STATE:-0}" != "1" ]; then
	USER_DIR="$("${GODOT_BIN}" --headless --path "${ROOT}" res://tests/support/user_dir.tscn 2>/dev/null \
		| sed -n 's/^USER_DIR=//p' | tail -1)"
	if [ -z "${USER_DIR}" ]; then
		echo "拿不到 user:// 路径：测试隔离会失效（会读写你本机真实存档）。" >&2
		echo "确认 res://tests/support/user_dir.tscn 能跑；或 TEST_KEEP_STATE=1 明确关掉隔离。" >&2
		exit 2
	fi
fi
STATE_FILES="save_slot_01.json save_slot_02.json save_slot_03.json temple_progress.json"

backup_state() {
	[ -n "${USER_DIR}" ] || return 0
	local backup="${ARTIFACTS}/state-backup"
	rm -rf "${backup}"
	mkdir -p "${backup}"
	for f in ${STATE_FILES}; do
		[ -f "${USER_DIR}/${f}" ] && cp "${USER_DIR}/${f}" "${backup}/${f}"
	done
}

reset_state() {
	[ -n "${USER_DIR}" ] || return 0
	for f in ${STATE_FILES}; do
		rm -f "${USER_DIR}/${f}"
	done
}

restore_state() {
	[ -n "${USER_DIR}" ] || return 0
	local backup="${ARTIFACTS}/state-backup"
	for f in ${STATE_FILES}; do
		rm -f "${USER_DIR}/${f}"
		if [ -f "${backup}/${f}" ]; then cp "${backup}/${f}" "${USER_DIR}/${f}"; fi
	done
}

# ── 收集套件 ────────────────────────────────────────────────────────────────
godot_suites=()
for f in tests/suites/*_test.tscn; do
	[ -e "${f}" ] || continue
	name="$(basename "${f}" .tscn)"
	godot_suites+=("${name}")
done
py_suites=()
for f in tools/*_test.py; do
	[ -e "${f}" ] || continue
	py_suites+=("${f}")
done

if [ "${LIST}" = "1" ]; then
	echo "Godot 套件（tests/suites/）:"
	for s in "${godot_suites[@]}"; do echo "  ${s}"; done
	echo "Python 套件（tools/）:"
	for s in "${py_suites[@]}"; do echo "  ${s}"; done
	exit 0
fi

matches() {
	[ -z "${FILTER}" ] && return 0
	case "$1" in *"${FILTER}"*) return 0 ;; *) return 1 ;; esac
}

# ── 基线 ────────────────────────────────────────────────────────────────────
declare_baseline() {
	# 输出 "suite<TAB>count" 行；没有基线文件时返回空
	[ -f "${BASELINE}" ] || return 0
	grep -v '^#' "${BASELINE}" | grep -v '^$' || true
}
baseline_of() {
	declare_baseline | awk -F'\t' -v k="$1" '$1 == k { print $2; found=1 } END { if (!found) print "" }'
}

mkdir -p "${ARTIFACTS}"
rows=()
ran_godot=()
ran_py=()
total_pass=0
total_fail=0
failed_names=()
baseline_mismatch=0
new_baseline=()

# ── 跑 Godot 套件 ───────────────────────────────────────────────────────────
run_godot() {
	local name="$1"
	local log="${ARTIFACTS}/${name}.log"
	local start=${SECONDS}
	reset_state
	"${GODOT_BIN}" --headless --path "${ROOT}" "res://tests/suites/${name}.tscn" \
		--quit-after "${FRAMES}" >"${log}" 2>&1
	local code=$?
	local pass fail
	pass=$(grep -c '^TEST PASS' "${log}" || true)
	fail=$(grep -c '^TEST FAIL' "${log}" || true)
	local secs=$((SECONDS - start))

	if [ "${pass}" -eq 0 ] && [ "${fail}" -eq 0 ]; then
		fail=1
		echo "  ✗ ${name}：没有输出任何 TEST 行（场景没跑起来？看 ${log}）" >&2
	fi
	if [ "${code}" -ne 0 ] || grep -q "SCRIPT ERROR:" "${log}"; then
		echo "  ✗ ${name}：引擎退出码 ${code} 或脚本运行错误" >&2
		fail=$((fail + 1))
		grep -A1 -E 'SCRIPT ERROR:' "${log}" | head -12 >&2
	fi

	total_pass=$((total_pass + pass))
	total_fail=$((total_fail + fail))
	ran_godot+=("${name}")
	new_baseline+=("${name}	${pass}")

	local expected
	expected="$(baseline_of "${name}")"
	local mark=""
	if [ -n "${expected}" ]; then
		if [ "${expected}" != "${pass}" ]; then
			mark="  ⚠ 基线是 ${expected} 条，这次 ${pass} 条"
			baseline_mismatch=1
		fi
	fi

	if [ "${fail}" -eq 0 ]; then
		printf '  %-24s PASS %3d  %3ds%s\n' "${name}" "${pass}" "${secs}" "${mark}"
	else
		printf '  %-24s FAIL %3d  %3ds%s\n' "${name}" "${pass}" "${secs}" "${mark}"
		grep '^TEST FAIL' "${log}" | sed 's/^/      /' | head -20
		if [ "${VERBOSE}" = "1" ]; then
			tail -20 "${log}" | sed 's/^/      | /'
		fi
		failed_names+=("${name}")
	fi
}

# ── 跑 Python 套件 ──────────────────────────────────────────────────────────
run_python() {
	local path="$1"
	local name
	name="$(basename "${path}" .py)"
	local log="${ARTIFACTS}/${name}.log"
	local start=${SECONDS}
	if ! command -v python3 >/dev/null 2>&1; then
		printf '  %-24s SKIP   （没装 python3）\n' "${name}"
		return
	fi
	python3 "${path}" >"${log}" 2>&1
	local code=$?
	local count secs
	count=$(sed -n 's/^Ran \([0-9][0-9]*\) tests.*/\1/p' "${log}" | tail -1)
	count="${count:-0}"
	secs=$((SECONDS - start))
	ran_py+=("${path}")
	new_baseline+=("py/${name}	${count}")
	total_pass=$((total_pass + count))

	if [ "${code}" -eq 0 ]; then
		printf '  %-24s PASS %3d  %3ds\n' "${name}" "${count}" "${secs}"
	else
		printf '  %-24s FAIL %3d  %3ds\n' "${name}" "${count}" "${secs}"
		grep -E '^(FAIL|ERROR|AssertionError|[A-Za-z]*Error)' "${log}" | sed 's/^/      /' | head -10
		total_fail=$((total_fail + 1))
		failed_names+=("${name}")
	fi
}

backup_state
trap restore_state EXIT INT TERM

echo "Godot : ${GODOT_BIN}"
echo "工程  : ${ROOT}"
[ -n "${USER_DIR}" ] && echo "隔离  : ${USER_DIR}（存档/圣殿进度会在每个套件前清空，跑完恢复）"
[ -n "${FILTER}" ] && echo "过滤  : ${FILTER}"
echo ""

for s in "${godot_suites[@]}"; do
	matches "${s}" && run_godot "${s}"
done
for p in "${py_suites[@]}"; do
	matches "$(basename "${p}" .py)" && run_python "${p}"
done

echo ""
if [ "${UPDATE}" = "1" ] && [ "${total_fail}" -eq 0 ]; then
	{
		echo "# 每个套件期望的断言条数。"
		echo "# 改了测试就重跑: tests/run.sh --update-baseline"
		printf '%s\n' "${new_baseline[@]}" | sort
	} >"${BASELINE}"
	echo "已更新基线: ${BASELINE}"
fi

suites_run=${#ran_godot[@]}
printf '总计: PASS %d / FAIL %d（%d 个 Godot 套件 + %d 个 Python 套件）\n' "${total_pass}" "${total_fail}" "${#ran_godot[@]}" "${#ran_py[@]}"

if [ "${#failed_names[@]}" -gt 0 ]; then
	echo "失败套件: ${failed_names[*]}"
	echo "日志目录: ${ARTIFACTS}"
	exit 1
fi
if [ "${baseline_mismatch}" -ne 0 ] && [ "${UPDATE}" != "1" ] && [ -z "${FILTER}" ]; then
	echo "⚠ 有套件的断言条数和基线不一致（见上面的 ⚠）。确认没问题就跑 --update-baseline。" >&2
	exit 2
fi
echo "全绿 ✓"
exit 0
