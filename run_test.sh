#!/usr/bin/env bash
set -euo pipefail

# ─── kterm 测试执行体系 ──────────────────────────────────────────────
# 用法:
#   ./run_test.sh               # 全量 (flutter test)
#   ./run_test.sh smoke         # 纯 Dart 烟雾测试 (无需 Flutter SDK)
#   ./run_test.sh golden        # golden 文件测试（对比期望图；不匹配则失败）
#   UPDATE_GOLDENS=true ./run_test.sh golden   # 重新生成 golden
#   ./run_test.sh fuzz [N]      # 随机种子重跑 N 次 (默认 5)
#   ./run_test.sh stress        # 压力/monkey 测试 (test/stress/)
#   ./run_test.sh <file/dir>    # 指定路径
#
# 环境变量:
#   SEED                    # 随机种子 (默认 42)
#   UPDATE_GOLDENS          # 仅当字面值为 true 时才传 --update-goldens
# ====================================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

SEED="${SEED:-42}"
UPDATE_GOLDENS="${UPDATE_GOLDENS:-false}"

# `false` is a non-empty string, so `${UPDATE_GOLDENS:+--update-goldens}` would
# always expand and silently overwrite the goldens instead of comparing them.
GOLDEN_FLAG=""
if [ "$UPDATE_GOLDENS" = "true" ]; then
  GOLDEN_FLAG="--update-goldens"
fi

# ─── 静态文件清单 ───────────────────────────────────────────────────

# 可用 dart test 执行的文件（纯净 Dart，无 flutter 依赖）
SMOKE_FILES=(
  test/src/utils/byte_consumer_test.dart
  test/src/utils/debugger_test.dart
  test/src/utils/debugger_extended_test.dart
  test/src/utils/lookup_table_test.dart
)

GOLDEN_FILE="test/src/terminal_view_test.dart"
STRESS_DIR="test/stress"

# ─── 函数 ────────────────────────────────────────────────────────────

run_flutter() {
  local label="$1" && shift
  echo "═══ ${label} ═══"
  set -x
  flutter test \
    ${GOLDEN_FLAG:+"$GOLDEN_FLAG"} \
    --test-randomize-ordering-seed="$SEED" \
    "$@"
}

run_smoke() {
  echo "═══ SMOKE TEST (dart test, ${#SMOKE_FILES[@]} files) ═══"
  for f in "${SMOKE_FILES[@]}"; do
    printf '  %-65s … ' "$f"
    if dart test "$f" >/dev/null 2>&1; then
      echo 'PASS'
    else
      echo 'FAIL'
      dart test "$f" 2>&1 | tail -10
      exit 1
    fi
  done
  echo "═══ All PASS ═══"
}

run_fuzz() {
  local n="${1:-5}"
  echo "═══ FUZZ: ${n} random seeds ═══"
  local overall=true
  for ((i=0; i<n; i++)); do
    s=$((RANDOM % 100000 + 1))
    printf '[%2d/%d] seed=%5d … ' $((i+1)) "$n" "$s"
    if flutter test --test-randomize-ordering-seed="$s" >/dev/null 2>&1; then
      echo 'PASS'
    else
      echo 'FAIL'
      overall=false
    fi
  done
  if [ "$overall" = false ]; then
    echo "⚠️  部分种子失败" >&2
    exit 1
  fi
  echo "═══ 全部 ${n} 个种子 PASS ═══"
}

# ─── 入口 ────────────────────────────────────────────────────────────

mode="${1:-full}"

case "$mode" in
  smoke)  run_smoke ;;
  golden) run_flutter "GOLDEN TEST" "$GOLDEN_FILE" ;;
  fuzz)   run_fuzz "${2:-5}" ;;
  stress) run_flutter "STRESS TEST" "$STRESS_DIR" ;;
  full)   run_flutter "FULL TEST (seed=${SEED})" ;;
  *)      run_flutter "CUSTOM: ${mode}" "$mode" ;;
esac
