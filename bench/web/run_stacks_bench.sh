#!/usr/bin/env bash
# bench/web/run_stacks_bench.sh -- Reproducible matched benchmark runner across AlienWeb and popular web stacks
# (C -O3, Rust -O3, Go, Bun, Node.js raw/Fastify/Express, Python FastAPI/aiohttp/Flask/Django, Ruby Puma Rack/Sinatra).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/alien-web-stacks.XXXXXX")"

collect_tree_pids() {
  local root_pid="$1"
  local queue=("$root_pid")
  local all=()
  local idx=0
  while [ "$idx" -lt "${#queue[@]}" ]; do
    local p="${queue[$idx]}"
    idx=$((idx + 1))
    all+=("$p")
    local children
    children="$(pgrep -P "$p" 2>/dev/null || true)"
    for c in $children; do
      queue+=("$c")
    done
  done
  printf '%s\n' "${all[@]}"
}

kill_tree() {
  local root_pid="$1"
  [ -z "$root_pid" ] && return 0
  local pids
  pids="$(collect_tree_pids "$root_pid")"
  for p in $pids; do
    kill -TERM "$p" 2>/dev/null || true
  done
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    local alive=0
    for p in $pids; do
      if kill -0 "$p" 2>/dev/null; then
        alive=1
        break
      fi
    done
    [ "$alive" -eq 0 ] && break
    sleep 0.05
  done
  for p in $pids; do
    kill -KILL "$p" 2>/dev/null || true
  done
  wait "$root_pid" 2>/dev/null || true
}

cleanup() {
  local f p
  for f in "$WORK_DIR/cur_lg.pid" "$WORK_DIR/cur.pid"; do
    if [ -f "$f" ]; then
      p="$(cat "$f" 2>/dev/null || true)"
      rm -f "$f"
      [ -n "$p" ] && kill_tree "$p"
    fi
  done
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

RUNS="${RUNS:-3}"

cd "$ROOT"

# Resolve binaries via standard environment overrides or PATH.
GO_BIN="${GO_BIN:-$(command -v go || true)}"
GCC_BIN="${GCC_BIN:-$(command -v gcc || true)}"
RUSTC_BIN="${RUSTC_BIN:-$(command -v rustc || true)}"
BUN_BIN="${BUN_BIN:-$(command -v bun || true)}"
PYTHON_BIN="${PYTHON_BIN:-$(command -v python3 || command -v python || true)}"
RUBY_BIN="${RUBY_BIN:-$(command -v ruby || true)}"
if [ -z "${NODE_BIN:-}" ]; then
  if command -v node >/dev/null 2>&1; then
    NODE_BIN="$(node -p process.execPath 2>/dev/null || command -v node)"
  else
    NODE_BIN=""
  fi
fi

if [ -z "$GO_BIN" ]; then
  echo "[SKIP] loadgen: go not found (set GO_BIN or install go)"
  exit 0
fi

echo "Building shared load generator..."
"$GO_BIN" build -o "$WORK_DIR/loadgen" bench/web/loadgen.go

HAVE_ALIEN=0
HAVE_C=0
HAVE_RUST=0
HAVE_GO=1
HAVE_BUN=0
HAVE_NODE=0
HAVE_FASTIFY=0
HAVE_EXPRESS=0
HAVE_FASTAPI=0
HAVE_AIOHTTP=0
HAVE_FLASK=0
HAVE_DJANGO=0
HAVE_RUBY_RACK=0
HAVE_RUBY_SINATRA=0
RUBY_YJIT_FLAG=""

if [ -x build/alien ]; then
  echo "Building AlienWeb benchmark binary (--acr --strict-types -O2)..."
  build/alien --acr --strict-types -O2 --lib-dir lib --file bench/web/bench_web_alien.aln --out-elf "$WORK_DIR/bench_web_alien"
  HAVE_ALIEN=1
else
  echo "[SKIP] AlienWeb-O2: build/alien not found"
fi

if [ -n "$GCC_BIN" ]; then
  "$GCC_BIN" -O3 -pthread bench/web/bench_web_c.c -o "$WORK_DIR/bench_web_c"
  HAVE_C=1
else
  echo "[SKIP] C-gcc-O3: gcc not found"
fi

if [ -n "$RUSTC_BIN" ]; then
  "$RUSTC_BIN" -C opt-level=3 bench/web/bench_web_rust.rs -o "$WORK_DIR/bench_web_rust"
  HAVE_RUST=1
else
  echo "[SKIP] Rust-O3: rustc not found"
fi

"$GO_BIN" build -o "$WORK_DIR/bench_web_go" bench/web/bench_web_go.go

if [ -n "$BUN_BIN" ] && [ -x "$BUN_BIN" ]; then
  HAVE_BUN=1
else
  echo "[SKIP] Bun: bun not found (set BUN_BIN or install bun)"
fi

if [ -n "$NODE_BIN" ] && [ -x "$NODE_BIN" ]; then
  HAVE_NODE=1
  if "$NODE_BIN" -e "require('fastify')" >/dev/null 2>&1; then
    HAVE_FASTIFY=1
  else
    echo "[SKIP] Node-Fastify: fastify package not found (install fastify or set NODE_PATH)"
  fi
  if "$NODE_BIN" -e "require('express')" >/dev/null 2>&1; then
    HAVE_EXPRESS=1
  else
    echo "[SKIP] Node-Express: express package not found (install express or set NODE_PATH)"
  fi
else
  echo "[SKIP] Node.js: node not found"
fi

if [ -n "$PYTHON_BIN" ] && [ -x "$PYTHON_BIN" ]; then
  if "$PYTHON_BIN" -c "import fastapi, uvicorn, jinja2" >/dev/null 2>&1; then
    HAVE_FASTAPI=1
  else
    echo "[SKIP] Py-FastAPI: fastapi/uvicorn/jinja2 not found in $PYTHON_BIN"
  fi
  if "$PYTHON_BIN" -c "import aiohttp, jinja2" >/dev/null 2>&1; then
    HAVE_AIOHTTP=1
  else
    echo "[SKIP] Py-aiohttp: aiohttp/jinja2 not found in $PYTHON_BIN"
  fi
  if "$PYTHON_BIN" -c "import flask, gunicorn, jinja2" >/dev/null 2>&1; then
    HAVE_FLASK=1
  else
    echo "[SKIP] Py-Flask: flask/gunicorn/jinja2 not found in $PYTHON_BIN"
  fi
  if "$PYTHON_BIN" -c "import django, gunicorn" >/dev/null 2>&1; then
    HAVE_DJANGO=1
  else
    echo "[SKIP] Py-Django: django/gunicorn not found in $PYTHON_BIN"
  fi
else
  echo "[SKIP] Python stacks: python3 not found (set PYTHON_BIN)"
fi

if [ -n "$RUBY_BIN" ] && [ -x "$RUBY_BIN" ]; then
  if "$RUBY_BIN" --yjit -e "exit 0" >/dev/null 2>&1; then
    RUBY_YJIT_FLAG="--yjit"
  fi
  if "$RUBY_BIN" -e "require 'puma'; require 'rack'" >/dev/null 2>&1; then
    HAVE_RUBY_RACK=1
  else
    echo "[SKIP] Ruby-Puma-Rack: puma/rack gems not found in $RUBY_BIN"
  fi
  if "$RUBY_BIN" -e "require 'puma'; require 'sinatra/base'" >/dev/null 2>&1; then
    HAVE_RUBY_SINATRA=1
  else
    echo "[SKIP] Ruby-Puma-Sinatra: puma/sinatra gems not found in $RUBY_BIN"
  fi
else
  echo "[SKIP] Ruby stacks: ruby not found (set RUBY_BIN)"
fi

echo "=== Detected Versions ==="
if [ "$HAVE_C" -eq 1 ];       then printf "C:      %s\n" "$("$GCC_BIN" --version | head -n 1)"; fi
if [ "$HAVE_RUST" -eq 1 ];    then printf "Rust:   %s\n" "$("$RUSTC_BIN" --version)"; fi
if [ "$HAVE_GO" -eq 1 ];      then printf "Go:     %s\n" "$("$GO_BIN" version)"; fi
if [ "$HAVE_BUN" -eq 1 ];     then printf "Bun:    %s\n" "$("$BUN_BIN" --version)"; fi
if [ "$HAVE_NODE" -eq 1 ];    then printf "Node:   %s\n" "$("$NODE_BIN" --version)"; fi
if [ "$HAVE_FASTIFY" -eq 1 ]; then printf "Fastify:%s\n" "$("$NODE_BIN" -e "console.log(require('fastify/package.json').version)")"; fi
if [ "$HAVE_EXPRESS" -eq 1 ]; then printf "Express:%s\n" "$("$NODE_BIN" -e "console.log(require('express/package.json').version)")"; fi
if [ -n "$PYTHON_BIN" ] && [ -x "$PYTHON_BIN" ]; then
  printf "Python: %s\n" "$("$PYTHON_BIN" --version 2>&1)"
fi
if [ -n "$RUBY_BIN" ] && [ -x "$RUBY_BIN" ]; then
  if [ -n "$RUBY_YJIT_FLAG" ]; then
    printf "Ruby:   %s\n" "$("$RUBY_BIN" --yjit --version)"
  else
    printf "Ruby:   %s\n" "$("$RUBY_BIN" --version)"
  fi
fi

# Fetch /table/0 via HTTP/1.0 and hash the body after normalizing equivalent HTML entity
# spellings (&#34; -> &quot;, &#39; -> &#x27;) so all W4 stacks are cross-checked against one
# canonical reference regardless of template-engine entity spelling.
fetch_w4_page0_norm_sha() {
  local port="$1"
  local body="$WORK_DIR/w4_p0.body"
  exec 3<>"/dev/tcp/127.0.0.1/$port"
  printf 'GET /table/0 HTTP/1.0\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n' >&3
  local line cl=""
  while IFS= read -r -t 5 line <&3; do
    line="${line%$'\r'}"
    [ -z "$line" ] && break
    case "${line,,}" in
      content-length:*) cl="${line#*:}"; cl="${cl// /}" ;;
    esac
  done
  if [ -n "$cl" ] && [ "$cl" -gt 0 ] 2>/dev/null; then
    head -c "$cl" <&3 > "$body"
  else
    timeout 5 cat <&3 > "$body"
  fi
  exec 3<&-
  exec 3>&-
  sed -e 's/&#34;/\&quot;/g' -e 's/&#39;/\&#x27;/g' "$body" | sha256sum | awk '{print $1}'
}

run_arm() {
  local label="$1" mode="$2" clients="$3" reqs="$4"
  shift 4
  local log="$WORK_DIR/srv_${label}_${mode}.log"
  local lg_out="$WORK_DIR/lg_out.txt"
  local arm_out="$WORK_DIR/arm_out.txt"
  rm -f "$log" "$lg_out" "$arm_out"
  env "$@" > "$log" 2>&1 &
  local spid=$!
  printf '%s\n' "$spid" > "$WORK_DIR/cur.pid"
  local ready=""
  local i
  for i in $(seq 1 300); do
    if grep -q "^READY " "$log" 2>/dev/null; then
      ready="$(grep "^READY " "$log" | head -n 1)"
      break
    fi
    if ! kill -0 "$spid" 2>/dev/null; then
      break
    fi
    sleep 0.05
  done
  if [ -z "$ready" ]; then
    echo "FAIL [$label/$mode]: failed to start" >&2
    cat "$log" >&2
    kill_tree "$spid"
    rm -f "$WORK_DIR/cur.pid"
    return 1
  fi
  local port svc_id sh
  read -r _ port svc_id sh <<< "$ready"
  if [ "$mode" = "w3" ]; then
    "$WORK_DIR/loadgen" w3 "$port" "$clients" "$reqs" "$svc_id" "$sh" > "$lg_out" &
  else
    "$WORK_DIR/loadgen" "$mode" "$port" "$clients" "$reqs" > "$lg_out" &
  fi
  local lg_pid=$!
  printf '%s\n' "$lg_pid" > "$WORK_DIR/cur_lg.pid"
  local lg_rc=0
  wait "$lg_pid" || lg_rc=$?
  rm -f "$WORK_DIR/cur_lg.pid"
  if [ "$lg_rc" -ne 0 ]; then
    echo "FAIL [$label/$mode]: loadgen exited with status $lg_rc" >&2
    kill_tree "$spid"
    rm -f "$WORK_DIR/cur.pid"
    return 1
  fi
  local out
  out="$(cat "$lg_out")"
  if [ "$mode" = "w4" ]; then
    local norm_sha
    norm_sha="$(fetch_w4_page0_norm_sha "$port")"
    local norm_ref="$WORK_DIR/ck_w4_page0_norm.txt"
    if [ -f "$norm_ref" ]; then
      local prev_norm
      prev_norm="$(cat "$norm_ref")"
      if [ "$norm_sha" != "$prev_norm" ]; then
        echo "FAIL [$label/w4]: normalized /table/0 mismatch ($norm_sha != $prev_norm)" >&2
        kill_tree "$spid"
        rm -f "$WORK_DIR/cur.pid"
        return 1
      fi
    else
      printf '%s\n' "$norm_sha" > "$norm_ref"
    fi
  fi
  # Sum per-process VmHWM across the server tree (upper bound when forked workers share pages).
  local hwm=0
  local pids p k
  pids="$(collect_tree_pids "$spid")"
  for p in $pids; do
    k="$(awk '/^VmHWM:/ {print $2; exit}' "/proc/$p/status" 2>/dev/null || echo 0)"
    hwm=$((hwm + ${k:-0}))
  done
  kill_tree "$spid"
  rm -f "$WORK_DIR/cur.pid"
  printf '%s vmhwm_kb=%s\n' "$out" "$hwm" > "$arm_out"
}

# W4 full-workload FNV-1a checksums fall into three entity-spelling groups:
#   w4_quot_x27: &quot; / &#x27; (AlienWeb, C, Rust, Bun, Node, Fastify, Express, Django)
#   w4_e34_e39:  &#34;  / &#39;  (Go html/template, Jinja2 in FastAPI/aiohttp/Flask)
#   w4_quot_e39: &quot; / &#39;  (Ruby CGI.escapeHTML)
# In addition, fetch_w4_page0_norm_sha cross-checks every W4 stack against a single
# normalized /table/0 reference.
w4_checksum_group() {
  case "$1" in
    Go|Py-FastAPI|Py-aiohttp|Py-Flask) echo "w4_e34_e39" ;;
    Ruby-Puma-Rack|Ruby-Puma-Sinatra)  echo "w4_quot_e39" ;;
    *)                                 echo "w4_quot_x27" ;;
  esac
}

run_median() {
  local label="$1" mode="$2" clients="$3" reqs="$4"
  shift 4
  local f="$WORK_DIR/med_${label}_${mode}.txt"
  : > "$f"
  local ckref="$WORK_DIR/ck_${mode}.txt"
  if [ "$mode" = "w4" ]; then
    ckref="$WORK_DIR/ck_$(w4_checksum_group "$label").txt"
  fi
  local r
  for r in $(seq 1 "$RUNS"); do
    run_arm "$label" "$mode" "$clients" "$reqs" "$@"
    local line
    line="$(cat "$WORK_DIR/arm_out.txt")"
    echo "$line" >> "$f"
    local ck
    ck="$(printf '%s\n' "$line" | sed -n 's/.*checksum=\([^ ]*\).*/\1/p')"
    if [ -z "$ck" ]; then
      echo "FAIL [$label/$mode]: missing checksum in sample" >&2
      return 1
    fi
    if [ -f "$ckref" ]; then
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
  local mid=$(( (RUNS + 1) / 2 ))
  local med
  med="$(sort -t= -k4 -n "$f" | sed -n "${mid}p")"
  printf "%-20s | %s\n" "$label" "$med"
}

run_if() {
  local flag="$1"
  shift
  if [ "$flag" -eq 1 ]; then
    "$@"
  fi
}

run_ruby_cmd() {
  local label="$1" mode="$2" clients="$3" reqs="$4" fw="$5"
  if [ -n "$RUBY_YJIT_FLAG" ]; then
    run_median "$label" "$mode" "$clients" "$reqs" "$RUBY_BIN" "$RUBY_YJIT_FLAG" bench/web/bench_web_ruby.rb "--framework=$fw" --port=0 --workers=4
  else
    run_median "$label" "$mode" "$clients" "$reqs" "$RUBY_BIN" bench/web/bench_web_ruby.rb "--framework=$fw" --port=0 --workers=4
  fi
}

echo ""
echo "=== W1: Dynamic Routed JSON API (64x500=32k reqs, W=4, median of $RUNS) ==="
run_if "$HAVE_ALIEN"        run_median "AlienWeb-O2"       w1 64 500 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- http 0
run_if "$HAVE_C"            run_median "C-gcc-O3"          w1 64 500 "$WORK_DIR/bench_web_c" http 0
run_if "$HAVE_RUST"         run_median "Rust-O3"           w1 64 500 "$WORK_DIR/bench_web_rust" http 0
run_if "$HAVE_GO"           run_median "Go"                w1 64 500 "$WORK_DIR/bench_web_go" http 0
run_if "$HAVE_BUN"          run_median "Bun"               w1 64 500 "$BUN_BIN" bench/web/bench_web_bun.mjs http 0
run_if "$HAVE_NODE"         run_median "Node.js-raw"       w1 64 500 "$NODE_BIN" bench/web/bench_web_node.mjs http 0
run_if "$HAVE_FASTIFY"      run_median "Node-Fastify"      w1 64 500 "$NODE_BIN" bench/web/bench_web_node_frameworks.mjs --framework=fastify --port=0 --workers=4
run_if "$HAVE_EXPRESS"      run_median "Node-Express"      w1 64 500 "$NODE_BIN" bench/web/bench_web_node_frameworks.mjs --framework=express --port=0 --workers=4
run_if "$HAVE_FASTAPI"      run_median "Py-FastAPI"        w1 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=fastapi --port=0 --workers=4
run_if "$HAVE_AIOHTTP"      run_median "Py-aiohttp"        w1 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=aiohttp --port=0 --workers=4
run_if "$HAVE_FLASK"        run_median "Py-Flask"          w1 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=flask --port=0 --workers=4
run_if "$HAVE_DJANGO"       run_median "Py-Django"         w1 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=django --port=0 --workers=4
run_if "$HAVE_RUBY_RACK"    run_ruby_cmd "Ruby-Puma-Rack"    w1 64 500 rack
run_if "$HAVE_RUBY_SINATRA" run_ruby_cmd "Ruby-Puma-Sinatra" w1 64 500 sinatra

echo ""
echo "=== W3: Typed Binary RPC ALNR v1 (32x1000=32k RPCs, W=4, median of $RUNS) ==="
run_if "$HAVE_ALIEN" run_median "AlienWeb-O2" w3 32 1000 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- alnr 0
run_if "$HAVE_C"     run_median "C-gcc-O3"    w3 32 1000 "$WORK_DIR/bench_web_c" alnr 0
run_if "$HAVE_RUST"  run_median "Rust-O3"     w3 32 1000 "$WORK_DIR/bench_web_rust" alnr 0
run_if "$HAVE_GO"    run_median "Go"          w3 32 1000 "$WORK_DIR/bench_web_go" alnr 0
run_if "$HAVE_BUN"   run_median "Bun"         w3 32 1000 "$BUN_BIN" bench/web/bench_web_bun.mjs alnr 0
run_if "$HAVE_NODE"  run_median "Node.js-raw" w3 32 1000 "$NODE_BIN" bench/web/bench_web_node.mjs alnr 0

echo ""
echo "=== W4: Auto-Escaped SSR HTML 100-Row Table (32x100=3.2k pages, W=4, median of $RUNS) ==="
run_if "$HAVE_ALIEN"        run_median "AlienWeb-O2"       w4 32 100 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- http 0
run_if "$HAVE_C"            run_median "C-gcc-O3"          w4 32 100 "$WORK_DIR/bench_web_c" http 0
run_if "$HAVE_RUST"         run_median "Rust-O3"           w4 32 100 "$WORK_DIR/bench_web_rust" http 0
run_if "$HAVE_GO"           run_median "Go"                w4 32 100 "$WORK_DIR/bench_web_go" http 0
run_if "$HAVE_BUN"          run_median "Bun"               w4 32 100 "$BUN_BIN" bench/web/bench_web_bun.mjs http 0
run_if "$HAVE_NODE"         run_median "Node.js-raw"       w4 32 100 "$NODE_BIN" bench/web/bench_web_node.mjs http 0
run_if "$HAVE_FASTIFY"      run_median "Node-Fastify"      w4 32 100 "$NODE_BIN" bench/web/bench_web_node_frameworks.mjs --framework=fastify --port=0 --workers=4
run_if "$HAVE_EXPRESS"      run_median "Node-Express"      w4 32 100 "$NODE_BIN" bench/web/bench_web_node_frameworks.mjs --framework=express --port=0 --workers=4
run_if "$HAVE_FASTAPI"      run_median "Py-FastAPI"        w4 32 100 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=fastapi --port=0 --workers=4
run_if "$HAVE_AIOHTTP"      run_median "Py-aiohttp"        w4 32 100 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=aiohttp --port=0 --workers=4
run_if "$HAVE_FLASK"        run_median "Py-Flask"          w4 32 100 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=flask --port=0 --workers=4
run_if "$HAVE_DJANGO"       run_median "Py-Django"         w4 32 100 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=django --port=0 --workers=4
run_if "$HAVE_RUBY_RACK"    run_ruby_cmd "Ruby-Puma-Rack"    w4 32 100 rack
run_if "$HAVE_RUBY_SINATRA" run_ruby_cmd "Ruby-Puma-Sinatra" w4 32 100 sinatra

echo ""
echo "=== W8a: Full-Stack HTTP + 10k In-Memory KV (64x500=32k reqs, W=4, median of $RUNS) ==="
run_if "$HAVE_ALIEN"        run_median "AlienWeb-O2"       w8 64 500 ALIEN_ACR_WORKERS=4 "$WORK_DIR/bench_web_alien" -- kv 0
run_if "$HAVE_C"            run_median "C-gcc-O3"          w8 64 500 "$WORK_DIR/bench_web_c" http 0
run_if "$HAVE_RUST"         run_median "Rust-O3"           w8 64 500 "$WORK_DIR/bench_web_rust" http 0
run_if "$HAVE_GO"           run_median "Go"                w8 64 500 "$WORK_DIR/bench_web_go" http 0
run_if "$HAVE_BUN"          run_median "Bun"               w8 64 500 "$BUN_BIN" bench/web/bench_web_bun.mjs http 0
run_if "$HAVE_NODE"         run_median "Node.js-raw"       w8 64 500 "$NODE_BIN" bench/web/bench_web_node.mjs http 0
run_if "$HAVE_FASTIFY"      run_median "Node-Fastify"      w8 64 500 "$NODE_BIN" bench/web/bench_web_node_frameworks.mjs --framework=fastify --port=0 --workers=4
run_if "$HAVE_EXPRESS"      run_median "Node-Express"      w8 64 500 "$NODE_BIN" bench/web/bench_web_node_frameworks.mjs --framework=express --port=0 --workers=4
run_if "$HAVE_FASTAPI"      run_median "Py-FastAPI"        w8 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=fastapi --port=0 --workers=4
run_if "$HAVE_AIOHTTP"      run_median "Py-aiohttp"        w8 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=aiohttp --port=0 --workers=4
run_if "$HAVE_FLASK"        run_median "Py-Flask"          w8 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=flask --port=0 --workers=4
run_if "$HAVE_DJANGO"       run_median "Py-Django"         w8 64 500 "$PYTHON_BIN" bench/web/bench_web_python.py --framework=django --port=0 --workers=4
run_if "$HAVE_RUBY_RACK"    run_ruby_cmd "Ruby-Puma-Rack"    w8 64 500 rack
run_if "$HAVE_RUBY_SINATRA" run_ruby_cmd "Ruby-Puma-Sinatra" w8 64 500 sinatra

exit 0
