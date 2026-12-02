#!/bin/sh
# bench/air_perf_gate.sh -- Reproducible AIR / air-m4b compile-time, RSS, size & runtime perf gate
# Zero Python/external deps: requires only POSIX sh, coreutils/awk/sed/sort/stat, build/alien-compiler.
# Optional: /usr/bin/time (for Max RSS), taskset (for --pin CPU).
#
# Usage:
#   sh bench/air_perf_gate.sh [--report-only | --check] [options]
#
# Options:
#   --report-only               Print full table and exit 0 (still fails on parity mismatch; default)
#   --check                     Enforce configured performance thresholds and exit non-zero on breach
#   --skip-self                 Skip one-stage compiler self-compile (faster dev loop)
#   --pin CPU                   Pin measured commands to a single CPU via taskset -c CPU
#   --runs N                    Number of steady-state runtime repetitions per arm (>= 1, default: 5)
#   --compile-runs N            Number of small-program compile repetitions per arm (>= 1, default: 3)
#   --compiler PATH             Path to alien-compiler (default: build/alien-compiler)
#   --max-self-ratio R          Max air/legacy self-compile time ratio (default: 1.50)
#   --max-m4b-self-ratio R      Max air-m4b/legacy self-compile time ratio (default: 1.50)
#   --max-rss-ratio R           Max air/legacy self-compile Max RSS ratio (default: 1.50)
#   --max-m4b-rss-ratio R       Max air-m4b/legacy self-compile Max RSS ratio (default: 2.00)
#   --max-bench-ratio R         Max air/legacy runtime ratio per workload (default: 1.05)
#   --max-m4b-bench-ratio R     Max air-m4b/legacy runtime ratio per workload (default: 1.05)
#   -h, --help                  Show this usage text
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
MODE="report"
SKIP_SELF=0
PIN_CPU=""
RUNS="${RUNS:-5}"
COMPILE_RUNS="${COMPILE_RUNS:-3}"
COMP="${COMPILER:-$ROOT/build/alien-compiler}"

MAX_SELF_RATIO="${MAX_SELF_RATIO:-1.50}"
MAX_M4B_SELF_RATIO="${MAX_M4B_SELF_RATIO:-1.50}"
MAX_RSS_RATIO="${MAX_RSS_RATIO:-1.50}"
MAX_M4B_RSS_RATIO="${MAX_M4B_RSS_RATIO:-2.00}"
MAX_BENCH_RATIO="${MAX_BENCH_RATIO:-1.05}"
MAX_M4B_BENCH_RATIO="${MAX_M4B_BENCH_RATIO:-1.05}"

usage() {
  sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'
}

is_pos_int() {
  case "$1" in
    ""|*[!0-9]*) return 1 ;;
  esac
  [ "$1" -ge 1 ]
}

while [ $# -gt 0 ]; do
  case "$1" in
    --report-only) MODE="report"; shift ;;
    --check) MODE="check"; shift ;;
    --skip-self) SKIP_SELF=1; shift ;;
    --pin) [ $# -ge 2 ] || { echo "ERROR: --pin requires a CPU id" >&2; exit 2; }; PIN_CPU="$2"; shift 2 ;;
    --runs) [ $# -ge 2 ] || { echo "ERROR: --runs requires N" >&2; exit 2; }; RUNS="$2"; shift 2 ;;
    --compile-runs) [ $# -ge 2 ] || { echo "ERROR: --compile-runs requires N" >&2; exit 2; }; COMPILE_RUNS="$2"; shift 2 ;;
    --compiler) [ $# -ge 2 ] || { echo "ERROR: --compiler requires PATH" >&2; exit 2; }; COMP="$2"; shift 2 ;;
    --max-self-ratio) [ $# -ge 2 ] || { echo "ERROR: missing value" >&2; exit 2; }; MAX_SELF_RATIO="$2"; shift 2 ;;
    --max-m4b-self-ratio) [ $# -ge 2 ] || { echo "ERROR: missing value" >&2; exit 2; }; MAX_M4B_SELF_RATIO="$2"; shift 2 ;;
    --max-rss-ratio) [ $# -ge 2 ] || { echo "ERROR: missing value" >&2; exit 2; }; MAX_RSS_RATIO="$2"; shift 2 ;;
    --max-m4b-rss-ratio) [ $# -ge 2 ] || { echo "ERROR: missing value" >&2; exit 2; }; MAX_M4B_RSS_RATIO="$2"; shift 2 ;;
    --max-bench-ratio) [ $# -ge 2 ] || { echo "ERROR: missing value" >&2; exit 2; }; MAX_BENCH_RATIO="$2"; shift 2 ;;
    --max-m4b-bench-ratio) [ $# -ge 2 ] || { echo "ERROR: missing value" >&2; exit 2; }; MAX_M4B_BENCH_RATIO="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERROR: unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

# Validate numeric flags
is_pos_int "$RUNS" || { echo "ERROR: --runs must be an integer >= 1 (got: $RUNS)" >&2; exit 2; }
is_pos_int "$COMPILE_RUNS" || { echo "ERROR: --compile-runs must be an integer >= 1 (got: $COMPILE_RUNS)" >&2; exit 2; }

# Preflight checks
[ -x "$COMP" ] || { echo "ERROR: missing executable compiler: $COMP" >&2; exit 1; }
[ -r "$ROOT/src/xa_compiler_all.aln" ] || { echo "ERROR: missing $ROOT/src/xa_compiler_all.aln" >&2; exit 1; }
[ -r "$ROOT/bench/mini_alien.aln" ] || { echo "ERROR: missing $ROOT/bench/mini_alien.aln" >&2; exit 1; }
[ -r "$ROOT/bench/workload_eval.aln" ] || { echo "ERROR: missing $ROOT/bench/workload_eval.aln" >&2; exit 1; }
[ -r "$ROOT/examples/hello_pure.aln" ] || { echo "ERROR: missing $ROOT/examples/hello_pure.aln" >&2; exit 1; }

HAVE_GNU_TIME=0
TIME_BIN=""
if [ -x /usr/bin/time ]; then
  if /usr/bin/time -f "%M" true >/dev/null 2>&1; then
    HAVE_GNU_TIME=1
    TIME_BIN="/usr/bin/time"
  fi
fi
if [ "$HAVE_GNU_TIME" = 0 ]; then
  echo "[SKIP] Max RSS measurement: GNU /usr/bin/time not found"
fi

PIN_PREFIX=""
if [ -n "$PIN_CPU" ]; then
  if command -v taskset >/dev/null 2>&1; then
    PIN_PREFIX="taskset -c $PIN_CPU"
  else
    echo "[SKIP] CPU pinning (--pin $PIN_CPU): taskset not found"
  fi
fi

# Nanosecond clock check (GNU coreutils date +%s%N); reject non-digits and require >= 16 digits
HAVE_NS=0
ns_probe=$(date +%s%N 2>/dev/null || true)
case "$ns_probe" in
  ""|*[!0-9]*) HAVE_NS=0 ;;
  [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]*) HAVE_NS=1 ;;
esac
now_ms() {
  if [ "$HAVE_NS" = 1 ]; then
    ns=$(date +%s%N)
    awk -v ns="$ns" 'BEGIN { printf "%.0f\n", ns / 1000000.0 }'
  else
    echo $(( $(date +%s) * 1000 ))
  fi
}

ratio_str() {
  awk -v a="$1" -v b="$2" 'BEGIN { if (b <= 0) printf "N/A"; else printf "%.2fx", a / b }'
}

exceeds_limit() {
  # returns 0 (true) if baseline b <= 0 (fail closed) or a/b > lim
  awk -v a="$1" -v b="$2" -v lim="$3" 'BEGIN { exit !((b <= 0) || ((a / b) > lim)) }'
}

median_file() {
  f="$1"
  n=$(wc -l < "$f" | tr -d ' ')
  mid=$(( (n + 1) / 2 ))
  sort -n "$f" | sed -n "${mid}p"
}

min_file() {
  sort -n "$1" | sed -n '1p'
}

W=$(mktemp -d "${TMPDIR:-/tmp}/air_perf_gate.XXXXXX")
cleanup() { rm -rf -- "$W" || true; }
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

FAIL_CNT=0
check_ratio() {
  label="$1"
  num="$2"
  den="$3"
  lim="$4"
  r=$(ratio_str "$num" "$den")
  if [ "$MODE" = "check" ]; then
    if awk -v b="$den" 'BEGIN { exit !(b <= 0) }'; then
      echo "  [FAIL] $label: invalid/zero baseline ($num vs $den; cannot verify <= ${lim}x)"
      FAIL_CNT=$((FAIL_CNT + 1))
    elif exceeds_limit "$num" "$den" "$lim"; then
      echo "  [FAIL] $label: $r > ${lim}x limit ($num vs $den)"
      FAIL_CNT=$((FAIL_CNT + 1))
    else
      echo "  [PASS] $label: $r <= ${lim}x ($num vs $den)"
    fi
  fi
}

# Measure one command invocation; sets LAST_MS and LAST_RSS_KB
run_timed() {
  t0=$(now_ms)
  if [ "$HAVE_GNU_TIME" = 1 ]; then
    # shellcheck disable=SC2086
    $TIME_BIN -f "%M" -o "$W/rss.tmp" $PIN_PREFIX "$@" >/dev/null
    LAST_RSS_KB=$(tr -d ' \t\r\n' < "$W/rss.tmp")
  else
    # shellcheck disable=SC2086
    $PIN_PREFIX "$@" >/dev/null
    LAST_RSS_KB="0"
  fi
  t1=$(now_ms)
  LAST_MS=$((t1 - t0))
}

echo "=== AIR Performance & Compile-Time Gate ==="
echo "mode=$MODE pin=${PIN_CPU:-unpinned} runs=$RUNS compile_runs=$COMPILE_RUNS compiler=$COMP"

# ---------------------------------------------------------------------------
# 1. One-stage self-compile: legacy vs air vs air-m4b
# ---------------------------------------------------------------------------
SELF_LEG_MS=0; SELF_AIR_MS=0; SELF_M4B_MS=0
SELF_LEG_RSS=0; SELF_AIR_RSS=0; SELF_M4B_RSS=0
if [ "$SKIP_SELF" = 0 ]; then
  echo ""
  echo "--- 1. Self-Compile One Stage (src/xa_compiler_all.aln) ---"
  printf "  %-10s %10s %10s %11s %10s %12s\n" "Backend" "Wall(ms)" "vs leg" "MaxRSS(KB)" "RSS vs leg" "Size(B)"
  for mode in legacy air air-m4b; do
    case "$mode" in
      legacy)  entry="xa-compile-to-elf-packed" ;;
      air)     entry="xa-compile-air-to-elf-packed" ;;
      air-m4b) entry="xa-compile-air-m4b-elf-packed" ;;
    esac
    out="$W/self_${mode}"
    run_timed "$COMP" --call "$entry" --aln-file-arg "$ROOT/src/xa_compiler_all.aln" --out-elf "$out"
    sz=$(stat -c%s "$out")
    case "$mode" in
      legacy)  SELF_LEG_MS="$LAST_MS"; SELF_LEG_RSS="$LAST_RSS_KB" ;;
      air)     SELF_AIR_MS="$LAST_MS"; SELF_AIR_RSS="$LAST_RSS_KB" ;;
      air-m4b) SELF_M4B_MS="$LAST_MS"; SELF_M4B_RSS="$LAST_RSS_KB" ;;
    esac
    tr=$(ratio_str "$LAST_MS" "$SELF_LEG_MS")
    rr=$(ratio_str "$LAST_RSS_KB" "$SELF_LEG_RSS")
    printf "  %-10s %10d %10s %11d %10s %12d\n" "$mode" "$LAST_MS" "$tr" "$LAST_RSS_KB" "$rr" "$sz"
  done
  check_ratio "self-compile time (air / legacy)" "$SELF_AIR_MS" "$SELF_LEG_MS" "$MAX_SELF_RATIO"
  check_ratio "self-compile time (air-m4b / legacy)" "$SELF_M4B_MS" "$SELF_LEG_MS" "$MAX_M4B_SELF_RATIO"
  if [ "$HAVE_GNU_TIME" = 1 ]; then
    check_ratio "self-compile RSS (air / legacy)" "$SELF_AIR_RSS" "$SELF_LEG_RSS" "$MAX_RSS_RATIO"
    check_ratio "self-compile RSS (air-m4b / legacy)" "$SELF_M4B_RSS" "$SELF_LEG_RSS" "$MAX_M4B_RSS_RATIO"
  fi
fi

# ---------------------------------------------------------------------------
# 2. Small-program compile times (direct compiler + CLI O2) & build mini_alien arms
# ---------------------------------------------------------------------------
echo ""
echo "--- 2. Small-Program Compile Times (median of $COMPILE_RUNS) ---"
printf "  %-12s %-10s %9s %9s %11s %10s\n" "Program" "Arm" "Med(ms)" "vs leg" "MaxRSS(KB)" "Size(B)"

compile_arm() {
  pname="$1"
  src="$2"
  arm="$3"
  out="$W/${pname}_${arm}"
  : > "$W/ct.tmp"
  rss_max=0
  i=0
  while [ "$i" -lt "$COMPILE_RUNS" ]; do
    case "$arm" in
      legacy_o1) run_timed "$COMP" --call xa-compile-to-elf-packed --aln-file-arg "$src" --out-elf "$out" ;;
      legacy_o2) run_timed "$COMP" --call xa-compile-to-elf-o2 --aln-file-arg "$src" --out-elf "$out" ;;
      air_o1)    run_timed "$COMP" --call xa-compile-air-to-elf-packed --aln-file-arg "$src" --out-elf "$out" ;;
      air_o2)    run_timed "$COMP" --call xa-compile-air-to-elf-full --aln-file-arg "$src" --args '("all" nil t t nil nil)' --out-elf "$out" ;;
      m4b_o1)    run_timed "$COMP" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$src" --out-elf "$out" ;;
      m4b_o2)    run_timed "$COMP" --call xa-compile-air-m4b-elf-full --aln-file-arg "$src" --args '("all" t t t)' --out-elf "$out" ;;
    esac
    echo "$LAST_MS" >> "$W/ct.tmp"
    if [ "$LAST_RSS_KB" -gt "$rss_max" ]; then rss_max="$LAST_RSS_KB"; fi
    i=$((i + 1))
  done
  ARM_MED_MS=$(median_file "$W/ct.tmp")
  ARM_RSS_KB="$rss_max"
  ARM_SZ=$(stat -c%s "$out")
}

for prog_spec in "hello_pure:$ROOT/examples/hello_pure.aln" "mini_alien:$ROOT/bench/mini_alien.aln"; do
  pname=${prog_spec%%:*}
  psrc=${prog_spec#*:}
  leg_o1_ms=0
  leg_o2_ms=0
  for arm in legacy_o1 air_o1 m4b_o1 legacy_o2 air_o2 m4b_o2; do
    compile_arm "$pname" "$psrc" "$arm"
    case "$arm" in
      legacy_o1) leg_o1_ms="$ARM_MED_MS"; base="$leg_o1_ms" ;;
      legacy_o2) leg_o2_ms="$ARM_MED_MS"; base="$leg_o2_ms" ;;
      *_o1)      base="$leg_o1_ms" ;;
      *_o2)      base="$leg_o2_ms" ;;
    esac
    r=$(ratio_str "$ARM_MED_MS" "$base")
    printf "  %-12s %-10s %9d %9s %11d %10d\n" "$pname" "$arm" "$ARM_MED_MS" "$r" "$ARM_RSS_KB" "$ARM_SZ"
  done
done

# ---------------------------------------------------------------------------
# 3. Steady-State Runtime on bench/mini_alien.aln (with bit-for-bit parity)
# ---------------------------------------------------------------------------
echo ""
echo "--- 3. Steady-State Runtime on bench/mini_alien.aln (median of $RUNS, parity verified) ---"

run_workload() {
  wl="$1"; shift
  echo ""
  echo "  [Workload: $wl]"
  printf "    %-10s %9s %9s %9s  %s\n" "Arm" "Med(ms)" "Min(ms)" "vs leg" "Output"
  exp=""
  leg_o1_med=0; leg_o2_med=0
  air_o1_med=0; air_o2_med=0
  m4b_o1_med=0; m4b_o2_med=0
  for arm in legacy_o1 air_o1 m4b_o1 legacy_o2 air_o2 m4b_o2; do
    bin="$W/mini_alien_${arm}"
    : > "$W/rt.tmp"
    out=""
    # Warmup + parity check
    # shellcheck disable=SC2086
    out=$($PIN_PREFIX "$bin" "$@")
    if [ -z "$exp" ]; then
      exp="$out"
    elif [ "$out" != "$exp" ]; then
      echo "ERROR: PARITY MISMATCH in $wl/$arm!" >&2
      echo "  EXP: $exp" >&2
      echo "  GOT: $out" >&2
      exit 1
    fi
    i=0
    while [ "$i" -lt "$RUNS" ]; do
      t0=$(now_ms)
      # shellcheck disable=SC2086
      out=$($PIN_PREFIX "$bin" "$@")
      t1=$(now_ms)
      [ "$out" = "$exp" ] || { echo "ERROR: non-deterministic output in $wl/$arm" >&2; exit 1; }
      echo $((t1 - t0)) >> "$W/rt.tmp"
      i=$((i + 1))
    done
    med=$(median_file "$W/rt.tmp")
    mn=$(min_file "$W/rt.tmp")
    case "$arm" in
      legacy_o1) leg_o1_med="$med"; base="$leg_o1_med" ;;
      air_o1)    air_o1_med="$med"; base="$leg_o1_med" ;;
      m4b_o1)    m4b_o1_med="$med"; base="$leg_o1_med" ;;
      legacy_o2) leg_o2_med="$med"; base="$leg_o2_med" ;;
      air_o2)    air_o2_med="$med"; base="$leg_o2_med" ;;
      m4b_o2)    m4b_o2_med="$med"; base="$leg_o2_med" ;;
    esac
    r=$(ratio_str "$med" "$base")
    printf "    %-10s %9d %9d %9s  %s\n" "$arm" "$med" "$mn" "$r" "$out"
  done
  check_ratio "$wl (-O1 air / legacy)" "$air_o1_med" "$leg_o1_med" "$MAX_BENCH_RATIO"
  check_ratio "$wl (-O1 air-m4b / legacy)" "$m4b_o1_med" "$leg_o1_med" "$MAX_M4B_BENCH_RATIO"
  check_ratio "$wl (-O2 air / legacy)" "$air_o2_med" "$leg_o2_med" "$MAX_BENCH_RATIO"
  check_ratio "$wl (-O2 air-m4b / legacy)" "$m4b_o2_med" "$leg_o2_med" "$MAX_M4B_BENCH_RATIO"
}

run_workload parse-audit parse-audit "$ROOT/src/xa_compiler_all.aln"
run_workload eval-symbolic eval-symbolic "$ROOT/bench/workload_eval.aln"
run_workload parallel-batch parallel-batch "$ROOT" 4

echo ""
if [ "$MODE" = "check" ]; then
  if [ "$FAIL_CNT" -gt 0 ]; then
    echo "FAIL: air_perf_gate ($FAIL_CNT threshold breach(es); all parity checks passed)"
    exit 1
  fi
  echo "PASS: air_perf_gate (all thresholds and parity checks passed)"
else
  echo "OK: air_perf_gate --report-only complete (all parity checks passed)"
fi
exit 0
