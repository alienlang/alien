#!/usr/bin/env bash
# bench/web/profile_web.sh -- Deep CPU, syscall, memory, and hotspot profiler for AlienWeb vs C -O3 (W1, W3, W4, W8a).
# Usage:
#   bench/web/profile_web.sh [workloads...]
# Environment overrides:
#   WORK_DIR=<dir>      Reuse/keep built binaries and raw profiler logs in <dir> (default: mktemp -d, cleaned on EXIT)
#   TARGETS="alien c"   Space-separated targets to profile (default: "alien c")
#   PROFILE_SCALE=1     Multiplier for request counts during perf record pass (default: 3 for deep sampling)
#   SKIP_STRACE=0       Set to 1 to skip strace -f -c pass
#   SKIP_PERF_REC=0     Set to 1 to skip perf record pass
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KEEP_WORK_DIR=0
if [ -n "${WORK_DIR:-}" ]; then
  mkdir -p "$WORK_DIR"
  KEEP_WORK_DIR=1
else
  WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/alien-web-profile.XXXXXX")"
fi

TARGETS="${TARGETS:-alien c}"
PROFILE_SCALE="${PROFILE_SCALE:-3}"
SKIP_STRACE="${SKIP_STRACE:-0}"
SKIP_PERF_REC="${SKIP_PERF_REC:-0}"

CUR_SPID=""
CUR_MON_PID=""

stop_pid() {
  local p="$1"
  if [ -n "$p" ] && kill -0 "$p" 2>/dev/null; then
    kill "$p" 2>/dev/null || true
    pkill -P "$p" 2>/dev/null || true
    wait "$p" 2>/dev/null || true
  fi
}

cleanup() {
  stop_pid "$CUR_MON_PID"
  CUR_MON_PID=""
  stop_pid "$CUR_SPID"
  CUR_SPID=""
  if [ "$KEEP_WORK_DIR" -eq 0 ]; then
    rm -rf "$WORK_DIR"
  fi
}
trap cleanup EXIT

cd "$ROOT"

if [ ! -x build/alien ]; then
  echo "error: build/alien not found; build the toolchain first" >&2
  exit 1
fi

GO_BIN="$(command -v go || true)"
GCC_BIN="$(command -v gcc || true)"
PERF_BIN="$(command -v perf || true)"
STRACE_BIN="$(command -v strace || true)"

if [ -z "$GO_BIN" ]; then
  echo "[SKIP] loadgen: go not found"
  exit 0
fi

HAVE_C=0
HAVE_PERF=0
HAVE_STRACE=0

if [ -n "$GCC_BIN" ]; then
  HAVE_C=1
else
  echo "[SKIP] C-gcc-O3: gcc not found"
fi

if [ -n "$PERF_BIN" ]; then
  if "$PERF_BIN" stat -e cycles -- /bin/true >/dev/null 2>&1; then
    HAVE_PERF=1
  else
    echo "[SKIP] perf: hardware counters blocked by kernel perf_event_paranoid"
  fi
else
  echo "[SKIP] perf: perf not found"
fi

if [ -n "$STRACE_BIN" ]; then
  HAVE_STRACE=1
else
  echo "[SKIP] strace: strace not found"
fi

echo "== Building benchmark binaries into $WORK_DIR =="
build/alien --acr --strict-types -O2 --lib-dir lib \
  --file bench/web/bench_web_alien.aln \
  --out-elf "$WORK_DIR/bench_web_alien"

"$GO_BIN" build -o "$WORK_DIR/loadgen" bench/web/loadgen.go

if [ "$HAVE_C" -eq 1 ]; then
  "$GCC_BIN" -O3 -g -pthread bench/web/bench_web_c.c -o "$WORK_DIR/bench_web_c"
fi

# Build a small Alien BTBL symbol table dumper for symbolizing perf script samples.
HAVE_BTBL=0
if [ "$HAVE_PERF" -eq 1 ]; then
  cat > "$WORK_DIR/dump_btbl.aln" << 'ALN_EOF'
(import exp.prof :as prof)
(import exp.sh :as sh)
(import result :as r)

(def- print-syms ((v (vec (pair i64 str))) (i i64)) -> i64 !io
  (if (fx>= i (vec-len v))
    0
    (let ((p (at v i)))
      (print (cat (str (car p)) " " (cdr p)))
      (print-syms v (fx+ i 1)))))

(def xa-cli-main () -> i64 (!io !fs-ro !try)
  (let* ((args (cli-args))
         (bin (car args))
         (img (sh/read-file-or bin nil)))
    (if (stringp img)
      (match (prof/elf-symtab img)
        ((r/Ok v) (print-syms v 0))
        ((r/Err e) (print-err e) 1))
      1)))
ALN_EOF
  if build/alien -O2 --lib-dir lib --file "$WORK_DIR/dump_btbl.aln" --out-elf "$WORK_DIR/dump_btbl" >/dev/null 2>&1; then
    "$WORK_DIR/dump_btbl" -- "$WORK_DIR/bench_web_alien" > "$WORK_DIR/alien_btbl.syms"
    HAVE_BTBL=1
  fi
fi

# Start a server process and print "PID PORT SVC_ID SCHEMA_HASH" into global vars.
SRV_PID=""
SRV_PORT=""
SRV_SVC_ID=""
SRV_SCHEMA_HASH=""

start_server() {
  local target="$1" mode="$2" log="$3"
  rm -f "$log"
  if [ "$target" = "alien" ]; then
    local srv_mode="http"
    if [ "$mode" = "w3" ]; then srv_mode="alnr"; fi
    if [ "$mode" = "w8" ]; then srv_mode="kv"; fi
    ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- "$srv_mode" 0 > "$log" 2>&1 &
  else
    local srv_mode="http"
    if [ "$mode" = "w3" ]; then srv_mode="alnr"; fi
    "$WORK_DIR/bench_web_c" "$srv_mode" 0 > "$log" 2>&1 &
  fi
  SRV_PID=$!
  CUR_SPID="$SRV_PID"

  local ready=""
  for _ in $(seq 1 100); do
    if grep -q "^READY " "$log" 2>/dev/null; then
      ready="$(grep "^READY " "$log" | head -n 1)"
      break
    fi
    if ! kill -0 "$SRV_PID" 2>/dev/null; then
      break
    fi
    sleep 0.05
  done
  if [ -z "$ready" ]; then
    echo "FAIL [$target/$mode]: server failed to start" >&2
    cat "$log" >&2 || true
    stop_pid "$SRV_PID"
    CUR_SPID=""
    return 1
  fi
  SRV_PORT=""
  SRV_SVC_ID=""
  SRV_SCHEMA_HASH=""
  read -r _ SRV_PORT SRV_SVC_ID SRV_SCHEMA_HASH <<< "$ready"
}

run_loadgen() {
  local mode="$1" clients="$2" reqs="$3"
  if [ "$mode" = "w3" ]; then
    "$WORK_DIR/loadgen" w3 "$SRV_PORT" "$clients" "$reqs" "$SRV_SVC_ID" "$SRV_SCHEMA_HASH"
  else
    "$WORK_DIR/loadgen" "$mode" "$SRV_PORT" "$clients" "$reqs"
  fi
}

# Symbolize perf script (-F period,ip,sym,dso) output for AlienWeb using the BTBL symbol table.
symbolize_alien_perf() {
  local perf_script_file="$1" btbl_file="$2" out_file="$3"
  local tmp_sorted="${out_file}.all"
  awk -v btbl="$btbl_file" '
    BEGIN {
      n = 0
      while ((getline line < btbl) > 0) {
        idx = index(line, " ")
        if (idx > 0) {
          addr[n] = strtonum(substr(line, 1, idx - 1))
          name[n] = substr(line, idx + 1)
          n++
        }
      }
      close(btbl)
      total_w = 0
      total_n = 0
      user_w = 0
      rt_w = 0
      kern_w = 0
    }
    function lookup(ip,   lo, hi, mid, sym) {
      if (n == 0) return "[unknown]"
      if (ip < addr[0]) return sprintf("[alien-rt/acr@0x%x]", int(ip / 256) * 256)
      lo = 0; hi = n - 1
      while (lo < hi) {
        mid = int((lo + hi + 1) / 2)
        if (addr[mid] <= ip) lo = mid
        else hi = mid - 1
      }
      sym = name[lo]
      if (sym == "") return sprintf("[alien-rt/acr@0x%x]", int(ip / 256) * 256)
      return sym
    }
    {
      period = $1 + 0
      ip_hex = $2
      sym = $3
      dso = $4
      if (period <= 0 || ip_hex !~ /^[0-9a-fA-F]+$/) next
      ip = strtonum("0x" ip_hex)
      if (dso ~ /bench_web_alien/) {
        fn = lookup(ip)
        if (fn ~ /^\[alien-rt\/acr/) rt_w += period
        else user_w += period
      } else if (dso ~ /kernel\.kallsyms/ || dso ~ /vmlinux/ || sym ~ /^\[k\]/) {
        sub(/\+0x[0-9a-fA-F]+$/, "", sym)
        fn = "[kernel] " sym
        kern_w += period
      } else {
        fn = sym " " dso
      }
      w[fn] += period
      c[fn] += 1
      total_w += period
      total_n += 1
    }
    END {
      if (total_w > 0) {
        printf "SUMMARY samples=%d user_alien=%.1f%% alien_rt_acr=%.1f%% kernel=%.1f%%\n",
          total_n, 100.0 * user_w / total_w, 100.0 * rt_w / total_w, 100.0 * kern_w / total_w > "/dev/stderr"
      }
      for (fn in w) {
        pct = (total_w > 0) ? (100.0 * w[fn] / total_w) : 0.0
        printf "%6.2f%%  %7d  %s\n", pct, c[fn], fn
      }
    }
  ' "$perf_script_file" 2>"${out_file}.summary" | sort -k1,1nr > "$tmp_sorted"
  {
    cat "${out_file}.summary"
    head -n 25 "$tmp_sorted"
  } > "$out_file"
  rm -f "$tmp_sorted" "${out_file}.summary"
}

profile_one() {
  local mode="$1" target="$2" clients="$3" reqs="$4"
  local total_reqs=$((clients * reqs))
  local tag="${mode}_${target}"

  echo ""
  echo "========================================================================"
  echo "Workload: $mode | Target: $target | Clients: $clients x $reqs = $total_reqs reqs"
  echo "========================================================================"

  # --- Pass 1: perf stat + /proc/<pid>/{status,io} ---
  start_server "$target" "$mode" "$WORK_DIR/srv_${tag}_stat.log"
  local pstat_out="$WORK_DIR/perf_stat_${tag}.txt"
  local lg_out
  if [ "$HAVE_PERF" -eq 1 ]; then
    if [ "$mode" = "w3" ]; then
      lg_out="$("$PERF_BIN" stat -p "$SRV_PID" \
        -e task-clock,cycles:u,cycles:k,instructions:u,instructions:k,branches,branch-misses,cache-references,cache-misses,L1-dcache-loads,L1-dcache-load-misses,minor-faults,major-faults,context-switches,cpu-migrations \
        -o "$pstat_out" -- "$WORK_DIR/loadgen" w3 "$SRV_PORT" "$clients" "$reqs" "$SRV_SVC_ID" "$SRV_SCHEMA_HASH")"
    else
      lg_out="$("$PERF_BIN" stat -p "$SRV_PID" \
        -e task-clock,cycles:u,cycles:k,instructions:u,instructions:k,branches,branch-misses,cache-references,cache-misses,L1-dcache-loads,L1-dcache-load-misses,minor-faults,major-faults,context-switches,cpu-migrations \
        -o "$pstat_out" -- "$WORK_DIR/loadgen" "$mode" "$SRV_PORT" "$clients" "$reqs")"
    fi
  else
    lg_out="$(run_loadgen "$mode" "$clients" "$reqs")"
  fi
  echo "[loadgen] $lg_out"

  # Snapshot /proc/<pid>/status and /proc/<pid>/io before stopping server.
  if [ -r "/proc/$SRV_PID/status" ]; then
    awk '/^(VmHWM|VmRSS|Threads|voluntary_ctxt_switches|nonvoluntary_ctxt_switches):/ {print "[proc/status] " $0}' "/proc/$SRV_PID/status"
  fi
  if [ -r "/proc/$SRV_PID/io" ]; then
    awk '/^(rchar|wchar|syscr|syscw):/ {print "[proc/io] " $0}' "/proc/$SRV_PID/io"
  fi

  stop_pid "$SRV_PID"
  CUR_SPID=""

  if [ "$HAVE_PERF" -eq 1 ] && [ -f "$pstat_out" ]; then
    echo "--- perf stat ($tag, total_reqs=$total_reqs) ---"
    cat "$pstat_out"
  fi

  # --- Pass 2: strace -f -c (steady-state syscalls during loadgen) ---
  if [ "$HAVE_STRACE" -eq 1 ] && [ "$SKIP_STRACE" -eq 0 ]; then
    start_server "$target" "$mode" "$WORK_DIR/srv_${tag}_strace.log"
    local strace_out="$WORK_DIR/strace_${tag}.txt"
    "$STRACE_BIN" -f -c -p "$SRV_PID" -o "$strace_out" >/dev/null 2>&1 &
    CUR_MON_PID=$!
    sleep 0.15

    # Use smaller req count under strace to keep runtime fast while preserving exact syscall/req ratios.
    local s_reqs="$reqs"
    if [ "$s_reqs" -gt 100 ]; then s_reqs=100; fi
    local s_total=$((clients * s_reqs))
    run_loadgen "$mode" "$clients" "$s_reqs" >/dev/null

    kill -INT "$CUR_MON_PID" 2>/dev/null || true
    wait "$CUR_MON_PID" 2>/dev/null || true
    CUR_MON_PID=""
    stop_pid "$SRV_PID"
    CUR_SPID=""

    if [ -f "$strace_out" ]; then
      echo "--- strace -f -c ($tag, measured_reqs=$s_total) ---"
      cat "$strace_out"
    fi
  fi

  # --- Pass 3: perf record (top 20 hotspots) ---
  if [ "$HAVE_PERF" -eq 1 ] && [ "$SKIP_PERF_REC" -eq 0 ]; then
    start_server "$target" "$mode" "$WORK_DIR/srv_${tag}_prec.log"
    local pdata="$WORK_DIR/perf_${tag}.data"
    local r_reqs=$((reqs * PROFILE_SCALE))
    if [ "$mode" = "w3" ]; then
      "$PERF_BIN" record -q -F 1999 -p "$SRV_PID" -o "$pdata" -- \
        "$WORK_DIR/loadgen" w3 "$SRV_PORT" "$clients" "$r_reqs" "$SRV_SVC_ID" "$SRV_SCHEMA_HASH" >/dev/null
    else
      "$PERF_BIN" record -q -F 1999 -p "$SRV_PID" -o "$pdata" -- \
        "$WORK_DIR/loadgen" "$mode" "$SRV_PORT" "$clients" "$r_reqs" >/dev/null
    fi
    stop_pid "$SRV_PID"
    CUR_SPID=""

    if [ -f "$pdata" ]; then
      if [ "$target" = "alien" ] && [ "$HAVE_BTBL" -eq 1 ]; then
        local pscript="$WORK_DIR/perf_script_${tag}.txt"
        local ptop="$WORK_DIR/perf_top_${tag}.txt"
        "$PERF_BIN" script -F period,ip,sym,dso -i "$pdata" > "$pscript" 2>/dev/null || true
        symbolize_alien_perf "$pscript" "$WORK_DIR/alien_btbl.syms" "$ptop"
        echo "--- perf record top functions ($tag, BTBL-symbolized) ---"
        cat "$ptop"
      else
        local prep="$WORK_DIR/perf_rep_${tag}.txt"
        "$PERF_BIN" report --stdio --no-children --percent-limit 0.5 -i "$pdata" > "$prep" 2>/dev/null || true
        echo "--- perf report --stdio --no-children ($tag) ---"
        head -n 45 "$prep"
      fi
    fi
  fi
}

WORKLOADS=("$@")
if [ "${#WORKLOADS[@]}" -eq 0 ]; then
  WORKLOADS=(w1 w3 w4 w8)
fi

for w in "${WORKLOADS[@]}"; do
  case "$w" in
    w1|W1) w="w1"; clients=64; reqs=500 ;;
    w3|W3) w="w3"; clients=32; reqs=1000 ;;
    w4|W4) w="w4"; clients=32; reqs=100 ;;
    w8|W8|w8a|W8a) w="w8"; clients=64; reqs=500 ;;
    *) echo "Unknown workload: $w (expected w1, w3, w4, w8)" >&2; exit 2 ;;
  esac
  for t in $TARGETS; do
    if [ "$t" = "c" ] && [ "$HAVE_C" -eq 0 ]; then
      continue
    fi
    profile_one "$w" "$t" "$clients" "$reqs"
  done
done

echo ""
echo "Done. Raw artifacts in: $WORK_DIR"
