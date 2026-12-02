#!/bin/sh
# air_selftest.sh -- build and run the AIR M0 self-test (tests/air_selftest.aln).
# The self-test (tables, round-trip parse/print, positive/negative verifier checks) is NOT part of
# the shipped compiler: it is appended to src/xa_compiler_all.aln, compiled to a scratch binary and
# run there (`--call xa-air-selftest` must print "ok").
# Usage: sh tests/air_selftest.sh [work-dir]    (run from repository root; needs build/alien-compiler or $COMPILER)
set -eu
COMP="${COMPILER:-build/alien-compiler}"
OWN_W=0
if [ -n "${1:-}" ]; then
  W="$1"
  mkdir -p -- "$W"
else
  W=$(mktemp -d "${TMPDIR:-/tmp}/air-selftest.XXXXXX")
  OWN_W=1
fi
cleanup() { [ "$OWN_W" = 1 ] && rm -rf -- "$W" || true; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || { echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"; exit 1; }
cat src/xa_compiler_all.aln tests/air_selftest.aln > "$W/air_selftest_all.aln"
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/air_selftest_all.aln" --out-elf "$W/air_selftest" >/dev/null
rc=0
"$W/air_selftest" --call xa-air-selftest > "$W/out" 2>&1 || rc=$?
out=$(cat -- "$W/out")
if [ "$rc" = 0 ] && [ "$out" = '"ok"' ]; then
  echo "air selftest ok"
  exit 0
fi
echo "FAIL: xa-air-selftest (rc=$rc): $out"
exit 1
