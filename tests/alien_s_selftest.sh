#!/bin/sh
# alien_s_selftest.sh -- build and run the Alien-S self-test (tests/alien_s_selftest.aln).
# The self-test (dialect regressions, hand-written oracles, mutation guards) is NOT part of the shipped compiler: it is
# appended to src/xa_compiler_all.aln, compiled to a scratch binary and run there (`--call xa-sys-selftest` must print "ok").
# Usage: sh tests/alien_s_selftest.sh [work-dir]    (run from the repository root; needs build/alien-compiler or $COMPILER)
set -eu
COMP="${COMPILER:-build/alien-compiler}"
W="${1:-$(mktemp -d "${TMPDIR:-/tmp}/alien-s-selftest.XXXXXX")}"; mkdir -p "$W"
sh tests/alien_s_gen_lowered.sh --assembled >/dev/null || { echo "FAIL: src/xa_compiler_all.aln is stale (run make assemble)"; exit 1; }
cat src/xa_compiler_all.aln tests/alien_s_selftest.aln > "$W/alien_s_selftest_all.aln"
"$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$W/alien_s_selftest_all.aln" --out-elf "$W/alien_s_selftest" >/dev/null
out=$("$W/alien_s_selftest" --call xa-sys-selftest 2>&1 | head -5)
if [ "$out" = '"ok"' ]; then echo "alien-s selftest ok"; exit 0; fi
echo "FAIL: xa-sys-selftest: $out"; exit 1
