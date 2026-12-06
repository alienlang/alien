#!/usr/bin/env bash
# bench/web/run_web_bench.sh -- Reproducible head-to-head benchmark runner for AlienWeb vs Go, Node.js, and C -O3
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/alien-web-bench.XXXXXX")"
CUR_SPID=""
cleanup() {
  if [ -n "$CUR_SPID" ]; then
    kill "$CUR_SPID" 2>/dev/null || true
    pkill -P "$CUR_SPID" 2>/dev/null || true
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT
RUNS="${RUNS:-5}"

cd "$ROOT"
if [ ! -x build/alien ]; then
  echo "error: build/alien not found; run make build/alien first" >&2
  exit 1
fi

echo "Building AlienWeb benchmark binary (--acr --strict-types -O2)..."
build/alien --acr --strict-types -O2 --lib-dir lib --file bench/web/bench_web_alien.aln --out-elf "$WORK_DIR/bench_web_alien"

HAVE_GO=0; HAVE_C=0; HAVE_NODE=0
GO_BIN="$(command -v go || true)"
GCC_BIN="$(command -v gcc || true)"
NODE_BIN=""
if command -v node >/dev/null 2>&1; then
  NODE_BIN="$(node -p process.execPath 2>/dev/null || command -v node)"
fi

if [ -n "$GO_BIN" ]; then
  HAVE_GO=1
  "$GO_BIN" build -o "$WORK_DIR/loadgen" bench/web/loadgen.go
  "$GO_BIN" build -o "$WORK_DIR/bench_web_go" bench/web/bench_web_go.go
else
  echo "[SKIP] loadgen/Go: go not found"
  exit 0
fi
if [ -n "$GCC_BIN" ]; then
  HAVE_C=1
  "$GCC_BIN" -O3 -pthread bench/web/bench_web_c.c -o "$WORK_DIR/bench_web_c"
else
  echo "[SKIP] C-gcc-O3: gcc not found"
fi
if [ -n "$NODE_BIN" ]; then
  HAVE_NODE=1
else
  echo "[SKIP] Node.js: node not found"
fi

run_arm() {
  local label="$1" mode="$2" clients="$3" reqs="$4"
  shift 4
  local log="$WORK_DIR/srv_${label}_${mode}.log"
  rm -f "$log"
  env "$@" > "$log" 2>&1 &
  local spid=$!
  CUR_SPID="$spid"
  local ready=""
  for _ in $(seq 1 100); do
    if grep -q "^READY " "$log" 2>/dev/null; then ready=$(grep "^READY " "$log" | head -n 1); break; fi
    sleep 0.05
  done
  if [ -z "$ready" ]; then
    echo "FAIL [$label/$mode]: failed to start" >&2; cat "$log" >&2
    kill -9 "$spid" 2>/dev/null || true; CUR_SPID=""; return 1
  fi
  local port svc_id sh
  read -r _ port svc_id sh <<< "$ready"
  local out
  if [ "$mode" = "w3" ]; then
    out="$("$WORK_DIR/loadgen" w3 "$port" "$clients" "$reqs" "$svc_id" "$sh")"
  else
    out="$("$WORK_DIR/loadgen" "$mode" "$port" "$clients" "$reqs")"
  fi
  local hwm=0
  for p in "$spid" $(pgrep -P "$spid" 2>/dev/null || true); do
    local k
    k="$(awk '/^VmHWM:/ {print $2; exit}' "/proc/$p/status" 2>/dev/null || echo 0)"
    hwm=$((hwm + ${k:-0}))
  done
  kill "$spid" 2>/dev/null || true
  pkill -P "$spid" 2>/dev/null || true
  wait "$spid" 2>/dev/null || true
  CUR_SPID=""
  echo "$out vmhwm_kb=$hwm"
}

run_median() {
  local label="$1" mode="$2" clients="$3" reqs="$4"
  shift 4
  local f="$WORK_DIR/med_${label}_${mode}.txt"
  : > "$f"
  local ckref="$WORK_DIR/ck_${mode}.txt"
  for _ in $(seq 1 "$RUNS"); do
    local line
    line="$(run_arm "$label" "$mode" "$clients" "$reqs" "$@")"
    echo "$line" >> "$f"
    local ck
    ck="$(printf '%s\n' "$line" | sed -n 's/.*checksum=\([^ ]*\).*/\1/p')"
    if [ -z "$ck" ]; then
      echo "FAIL [$label/$mode]: missing checksum in sample" >&2
      return 1
    fi
    if [ "$mode" = "w4" ] && [ "$label" = "Go" ]; then
      :
    elif [ -f "$ckref" ]; then
      local prev
      prev="$(cat "$ckref")"
      if [ "$ck" != "$prev" ]; then
        echo "FAIL [$label/$mode]: sample checksum mismatch ($ck != $prev)" >&2
        return 1
      fi
    else
      printf '%s\n' "$ck" > "$ckref"
    fi
  done
  if [ "$mode" = "w4" ] && [ "$label" = "Go" ]; then
    if [ "$(awk -F'checksum=' '{print $2}' "$f" | awk '{print $1}' | sort -u | wc -l)" -ne 1 ]; then
      echo "FAIL [$label/$mode]: non-deterministic checksum across runs" >&2
      return 1
    fi
  fi
  local mid=$(( (RUNS + 1) / 2 ))
  local med
  med="$(sort -t= -k4 -n "$f" | sed -n "${mid}p")"
  printf "%-18s | %s\n" "$label" "$med"
}

echo "=== W1: Dynamic Routed JSON API (64x500=32k reqs, W=4, median of $RUNS) ==="
run_median "AlienWeb-O2"     w1 64 500 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- http 0
[ "$HAVE_C" -eq 1 ]    && run_median "C-gcc-O3"  w1 64 500 "$WORK_DIR/bench_web_c" http 0
[ "$HAVE_GO" -eq 1 ]   && run_median "Go"        w1 64 500 "$WORK_DIR/bench_web_go" http 0
[ "$HAVE_NODE" -eq 1 ] && run_median "Node.js"   w1 64 500 "$NODE_BIN" bench/web/bench_web_node.mjs http 0

echo "=== W3: Typed Binary RPC ALNR v1 (32x1000=32k RPCs, W=4, median of $RUNS) ==="
run_median "AlienWeb-O2"     w3 32 1000 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- alnr 0
[ "$HAVE_C" -eq 1 ]    && run_median "C-gcc-O3"  w3 32 1000 "$WORK_DIR/bench_web_c" alnr 0
[ "$HAVE_GO" -eq 1 ]   && run_median "Go"        w3 32 1000 "$WORK_DIR/bench_web_go" alnr 0
[ "$HAVE_NODE" -eq 1 ] && run_median "Node.js"   w3 32 1000 "$NODE_BIN" bench/web/bench_web_node.mjs alnr 0

echo "=== W4: Auto-Escaped SSR HTML 100-Row Table (32x100=3.2k pages, W=4, median of $RUNS) ==="
run_median "AlienWeb-O2"     w4 32 100 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- http 0
run_median "AlienWeb-O2-N64" w4 32 100 ALIEN_ACR_WORKERS=4 ALIEN_ACR_NURSERY_KB=64 "$WORK_DIR/bench_web_alien" -- http 0
[ "$HAVE_C" -eq 1 ]    && run_median "C-gcc-O3"  w4 32 100 "$WORK_DIR/bench_web_c" http 0
[ "$HAVE_GO" -eq 1 ]   && run_median "Go"        w4 32 100 "$WORK_DIR/bench_web_go" http 0
[ "$HAVE_NODE" -eq 1 ] && run_median "Node.js"   w4 32 100 "$NODE_BIN" bench/web/bench_web_node.mjs http 0

echo "=== W8a: Full-Stack HTTP + 10k In-Memory KV (64x500=32k reqs, W=4, median of $RUNS) ==="
run_median "AlienWeb-O2"     w8 64 500 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- kv 0
[ "$HAVE_C" -eq 1 ]    && run_median "C-gcc-O3"  w8 64 500 "$WORK_DIR/bench_web_c" http 0
[ "$HAVE_GO" -eq 1 ]   && run_median "Go"        w8 64 500 "$WORK_DIR/bench_web_go" http 0
[ "$HAVE_NODE" -eq 1 ] && run_median "Node.js"   w8 64 500 "$NODE_BIN" bench/web/bench_web_node.mjs http 0
