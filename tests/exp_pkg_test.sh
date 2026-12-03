#!/bin/sh
# tests/exp_pkg_test.sh — Test runner for lib/exp experimental package tier
#
# Runs comprehensive functional and adversarial test suite across:
#   - -O1 with --caps none
#   - -O2 with --caps none
#   - GC64K stress tier (-O1 and -O2)
#   - Lean 4 mechanical extraction (--lean)

set -eu

REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO_DIR"

ALIEN="${ALIEN_BIN:-${ALIEN:-${REPO_DIR}/build/alien}}"
if [ ! -x "$ALIEN" ]; then
  ALIEN=$(command -v alien || true)
fi

if [ -z "$ALIEN" ] || [ ! -x "$ALIEN" ]; then
  echo "Error: alien binary not found (set ALIEN_BIN=/path/to/alien)" >&2
  exit 1
fi

echo "=== Running exp_pkg test suite with $ALIEN ==="

TMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/exp_pkg_test.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT

fail=0
pass_cnt=0

run_test() {
  desc="$1"
  shift
  out="$TMP_DIR/out.txt"
  if "$@" > "$out" 2>&1; then
    if grep -q "ALL_TESTS_PASSED" "$out"; then
      echo "[PASS] $desc"
      pass_cnt=$((pass_cnt + 1))
    else
      echo "[FAIL] $desc: missing ALL_TESTS_PASSED marker"
      cat "$out"
      fail=$((fail + 1))
    fi
  else
    echo "[FAIL] $desc: execution exited non-zero ($?)"
    cat "$out"
    fail=$((fail + 1))
  fi
}

run_check() {
  desc="$1"
  shift
  out="$TMP_DIR/out.txt"
  if "$@" > "$out" 2>&1; then
    echo "[PASS] $desc"
    pass_cnt=$((pass_cnt + 1))
  else
    echo "[FAIL] $desc: execution exited non-zero ($?)"
    cat "$out"
    fail=$((fail + 1))
  fi
}

# 1. Functional & adversarial test suite under -O1 and --caps none
run_test "exp_pkg -O1 --caps none" \
  "$ALIEN" -O1 --caps none --lib-dir lib --file tests/exp_pkg_test.aln --run main

# 2. Functional & adversarial test suite under -O2 and --caps none
run_test "exp_pkg -O2 --caps none" \
  "$ALIEN" -O2 --caps none --lib-dir lib --file tests/exp_pkg_test.aln --run main

# 3. GC64K stress under -O1
run_test "exp_pkg -O1 GC64K stress" \
  "$ALIEN" -O1 --caps none --gc-size 65536 --lib-dir lib --file tests/exp_pkg_test.aln --run main

# 4. GC64K stress under -O2
run_test "exp_pkg -O2 GC64K stress" \
  "$ALIEN" -O2 --caps none --gc-size 65536 --lib-dir lib --file tests/exp_pkg_test.aln --run main

# 5. Lean 4 mechanical extraction for exp.path
run_check "exp.path Lean 4 extraction (--lean)" \
  "$ALIEN" --lib-dir lib --file lib/exp/path.aln --lean --lean-out "$TMP_DIR/path.lean"

# 6. exp.fs_safe live integration tests under -O1
run_test "exp_fs_safe -O1" \
  "$ALIEN" -O1 --lib-dir lib --file tests/exp_fs_safe_test.aln --run main

# 7. exp.fs_safe live integration tests under -O2
run_test "exp_fs_safe -O2" \
  "$ALIEN" -O2 --lib-dir lib --file tests/exp_fs_safe_test.aln --run main

# 8. exp.fs_safe GC64K stress under -O1
run_test "exp_fs_safe -O1 GC64K stress" \
  "$ALIEN" -O1 --gc-size 65536 --lib-dir lib --file tests/exp_fs_safe_test.aln --run main

# 9. exp.fs_safe GC64K stress under -O2
run_test "exp_fs_safe -O2 GC64K stress" \
  "$ALIEN" -O2 --gc-size 65536 --lib-dir lib --file tests/exp_fs_safe_test.aln --run main

# 10. exp.sse & exp.jsonrpc functional & adversarial test suite under -O1 and --caps none
run_test "exp_sse_jsonrpc -O1 --caps none" \
  "$ALIEN" -O1 --caps none --lib-dir lib --file tests/exp_sse_jsonrpc_test.aln --run main

# 11. exp.sse & exp.jsonrpc functional & adversarial test suite under -O2 and --caps none
run_test "exp_sse_jsonrpc -O2 --caps none" \
  "$ALIEN" -O2 --caps none --lib-dir lib --file tests/exp_sse_jsonrpc_test.aln --run main

# 12. exp.sse & exp.jsonrpc GC64K stress under -O1 and --caps none
run_test "exp_sse_jsonrpc -O1 GC64K stress" \
  "$ALIEN" -O1 --caps none --gc-size 65536 --lib-dir lib --file tests/exp_sse_jsonrpc_test.aln --run main

# 13. exp.sse & exp.jsonrpc GC64K stress under -O2 and --caps none
run_test "exp_sse_jsonrpc -O2 GC64K stress" \
  "$ALIEN" -O2 --caps none --gc-size 65536 --lib-dir lib --file tests/exp_sse_jsonrpc_test.aln --run main

echo ""
echo "=== Test Summary: $pass_cnt passed, $fail failed ==="
if [ "$fail" -eq 0 ]; then
  echo "All exp_pkg tests PASSED!"
  exit 0
else
  echo "Some tests FAILED!"
  exit 1
fi
