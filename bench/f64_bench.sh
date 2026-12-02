#!/bin/sh
# Compare the f64 print (Ryu) and parse (Eisel-Lemire) runtime of two compilers on bench/f64_bench.aln (1e6 prints, 1e6 parses, 2e5 round-trips).
# Usage: sh bench/f64_bench.sh OLD_COMPILER NEW_COMPILER [RUNS=9]
#   env: CAP=<wrapper command prefix, e.g. a memory-cap script>, PIN=<cpu for taskset, default 1>, WORK=<scratch dir>
# Runs are interleaved old/new; prints min and median wall time (ms) per case and the result digests (must be equal).
set -eu
OLD="$1"; NEW="$2"; RUNS="${3:-9}"; PIN="${PIN:-1}"; WORK="${WORK:-${TMPDIR:-/tmp}/f64_bench.$$}"; CAP="${CAP:-}"
SRC="$(dirname "$0")/f64_bench.aln"
mkdir -p "$WORK"
$CAP "$OLD" --call xa-compile-to-elf-packed --aln-file-arg "$SRC" --out-elf "$WORK/old.bin" >/dev/null
$CAP "$NEW" --call xa-compile-to-elf-packed --aln-file-arg "$SRC" --out-elf "$WORK/new.bin" >/dev/null
PINCMD=""; command -v taskset >/dev/null 2>&1 && PINCMD="taskset -c $PIN"
now() { date +%s%N; }
for fn in print parse rt; do
  : > "$WORK/$fn.old"; : > "$WORK/$fn.new"
  ro=$($CAP $PINCMD "$WORK/old.bin" --call $fn); rn=$($CAP $PINCMD "$WORK/new.bin" --call $fn)
  [ "$ro" = "$rn" ] || { echo "MISMATCH $fn: old=$ro new=$rn"; exit 1; }
  i=0
  while [ "$i" -lt "$RUNS" ]; do
    for v in old new; do
      t0=$(now); $CAP $PINCMD "$WORK/$v.bin" --call $fn >/dev/null; t1=$(now)
      echo $(( (t1 - t0) / 1000000 )) >> "$WORK/$fn.$v"
    done
    i=$((i + 1))
  done
  for v in old new; do
    sort -n "$WORK/$fn.$v" > "$WORK/$fn.$v.s"
    mn=$(head -1 "$WORK/$fn.$v.s"); md=$(sed -n "$(( (RUNS + 1) / 2 ))p" "$WORK/$fn.$v.s")
    echo "$fn $v: min=${mn}ms median=${md}ms ($RUNS runs, digest $ro)"
  done
done
