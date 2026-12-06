#!/usr/bin/env bash
# bench/acr/conc_bench/run_conc_bench.sh
# Fair, apples-to-apples 6-language concurrency & HTTP/1.1 benchmark runner:
#   Alien ACR (--acr -O2) vs Go vs Erlang (BEAM) vs Node.js vs C (pthreads/epoll) vs Rust (std)
# Zero Python dependencies: pure bash + awk + /usr/bin/time.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
OUT_JSON_EXPLICIT=0
if [ -n "${OUT_JSON:-}" ]; then
  OUT_JSON_EXPLICIT=1
fi
OUT_JSON="${OUT_JSON:-$SCRIPT_DIR/results.json}"
RUNS="${RUNS:-3}"

# Workload parameters (identical across languages, except OS-thread fanout limit for C/Rust)
PP_ROUNDS="${PP_ROUNDS:-100000}"
RING_N="${RING_N:-1000}"
RING_M="${RING_M:-100}"
FANOUT_GREEN_N="${FANOUT_GREEN_N:-50000}"
FANOUT_OSTHREAD_N="${FANOUT_OSTHREAD_N:-1000}"
CHURN_N="${CHURN_N:-10000}"
CHURN_BATCH="${CHURN_BATCH:-64}"
HTTP_CLIENTS="${HTTP_CLIENTS:-64}"
HTTP_REQS="${HTTP_REQS:-200}"
WORKERS="${WORKERS:-4}"

# Expected exact checksums
EXP_PP_CHK="$PP_ROUNDS"
EXP_RING_CHK="$((RING_N * RING_M))"
EXP_FANOUT_GREEN_CHK="$((FANOUT_GREEN_N * (FANOUT_GREEN_N + 1) / 2))"
EXP_FANOUT_OS_CHK="$((FANOUT_OSTHREAD_N * (FANOUT_OSTHREAD_N + 1) / 2))"
EXP_CHURN_CHK="$((3 * CHURN_N * (CHURN_N - 1) / 2 + 7 * CHURN_N))"
# sum_bytes('{"ok":true,"service":"conc_bench"}') == 3057
EXP_HTTP_CHK="$((HTTP_CLIENTS * HTTP_REQS * 3057))"

# Preflight check required tools
for tool in go erlc erl gcc rustc /usr/bin/time awk sort ps; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: required tool not found: $tool" >&2
    exit 1
  fi
done
if [ ! -x "$REPO_ROOT/build/alien" ]; then
  echo "ERROR: prebuilt $REPO_ROOT/build/alien not found" >&2
  exit 1
fi

# Resolve the real Node.js binary once (bypassing telemetry wrappers such as nodejs-wrapper -> scribe_cat)
HAVE_NODE=0
NODE_BIN=""
NODE_RAW=""
if command -v node >/dev/null 2>&1; then
  NODE_RAW="$(command -v node)"
  NODE_CAND="$("$NODE_RAW" -p 'process.execPath' 2>/dev/null || true)"
  if [ -n "$NODE_CAND" ] && [ -f "$NODE_CAND" ] && [ -x "$NODE_CAND" ]; then
    NODE_BIN="$NODE_CAND"
  else
    NODE_BIN="$NODE_RAW"
  fi
  HAVE_NODE=1
else
  echo "[SKIP] conc_bench Node.js arm: node not found"
  if [ "$OUT_JSON_EXPLICIT" -eq 0 ]; then
    OUT_JSON="$SCRIPT_DIR/results.partial.json"
  fi
fi

WORK_DIR="$(mktemp -d /tmp/conc_bench_XXXXXX)"

# List a root PID and all its live descendant PIDs (handles both single-process and cluster servers).
proc_tree_pids() {
  local root="$1"
  ps -eo pid=,ppid= 2>/dev/null | awk -v root="$root" '
    { kids[$2] = kids[$2] " " $1 }
    END {
      q[1] = root; qh = 1; qt = 1; seen[root] = 1
      while (qh <= qt) {
        p = q[qh++]
        print p
        n = split(kids[p], arr, " ")
        for (i = 1; i <= n; i++) {
          if (arr[i] != "" && !(arr[i] in seen)) {
            seen[arr[i]] = 1
            q[++qt] = arr[i]
          }
        }
      }
    }
  '
}

# Sum kernel VmHWM (kB) across a process and all its live descendants.
proc_tree_vmhwm_kb() {
  local root="$1"
  local total=0 p hwm
  for p in $(proc_tree_pids "$root"); do
    if [ -r "/proc/$p/status" ]; then
      hwm="$(awk '/^VmHWM:/ {print $2; exit}' "/proc/$p/status" 2>/dev/null || echo 0)"
      total=$((total + ${hwm:-0}))
    fi
  done
  echo "$total"
}

stop_http_server() {
  if [ -n "$SERVER_PID" ]; then
    local desc
    desc="$(proc_tree_pids "$SERVER_PID" | grep -v "^${SERVER_PID}$" || true)"
    kill -TERM "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
    if [ -n "$desc" ]; then
      kill -TERM $desc 2>/dev/null || true
    fi
    SERVER_PID=""
  fi
}
trap 'rm -rf "$WORK_DIR"' EXIT

# Version strings for metadata
GO_VER="$(go version | awk '{print $3}')"
ERL_VER="OTP-$(erl -noshell -eval 'io:format("~s", [erlang:system_info(otp_release)]), halt().')"
NODE_VER=""
if [ "$HAVE_NODE" -eq 1 ]; then
  NODE_VER="$("$NODE_BIN" --version)"
fi
GCC_VER="$(gcc --version | head -n1)"
RUST_VER="$(rustc --version)"
ALIEN_GIT="$(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)"
CPU_COUNT="$(nproc 2>/dev/null || echo unknown)"

if [ "$HAVE_NODE" -eq 1 ]; then
  echo "=== Compiling / checking all 6 languages + shared HTTP/1.1 load generator ==="
  if [ "$NODE_BIN" != "$NODE_RAW" ]; then
    echo "Resolved Node.js interpreter: $NODE_BIN (bypassing wrapper $NODE_RAW)"
  fi
else
  echo "=== Compiling 5 languages (Node.js skipped) + shared HTTP/1.1 load generator ==="
fi
(
  cd "$REPO_ROOT"
  ./build/alien --acr -O2 --lib-dir lib --file "$SCRIPT_DIR/bench_alien.aln" --bin "$WORK_DIR/bench_alien"
)
go build -o "$WORK_DIR/bench_go" "$SCRIPT_DIR/bench_go.go"
go build -o "$WORK_DIR/http_loadgen" "$SCRIPT_DIR/http_loadgen.go"
erlc -o "$WORK_DIR" "$SCRIPT_DIR/bench_erl.erl"
if [ "$HAVE_NODE" -eq 1 ]; then
  "$NODE_BIN" --check "$SCRIPT_DIR/bench_node.js"
fi
gcc -O2 -pthread -Wall -Wextra -o "$WORK_DIR/bench_c" "$SCRIPT_DIR/bench_c.c"
rustc -O -o "$WORK_DIR/bench_rust" "$SCRIPT_DIR/bench_rust.rs"
echo "Compiled successfully into $WORK_DIR"
if [ "$HAVE_NODE" -eq 1 ]; then
  echo "Versions: Alien ACR ($ALIEN_GIT) | Go ($GO_VER) | Erlang ($ERL_VER) | Node.js ($NODE_VER) | $GCC_VER | $RUST_VER | W=$WORKERS | runs=$RUNS"
else
  echo "Versions: Alien ACR ($ALIEN_GIT) | Go ($GO_VER) | Erlang ($ERL_VER) | $GCC_VER | $RUST_VER | W=$WORKERS | runs=$RUNS"
fi
echo ""

# Extract key=value from a RESULT line
get_kv() {
  local line="$1" key="$2"
  awk -v k="$key" '{
    for (i = 1; i <= NF; i++) {
      if (index($i, k "=") == 1) {
        print substr($i, length(k) + 2);
        exit;
      }
    }
  }' <<< "$line"
}

# Pick median record from a file whose first whitespace column is numeric sort key (elapsed_ns)
pick_median_line() {
  local file="$1"
  local cnt
  cnt="$(wc -l < "$file")"
  local mid="$(((cnt + 1) / 2))"
  sort -n -k1,1 "$file" | sed -n "${mid}p" | cut -d' ' -f2-
}

# Run a single non-HTTP workload across RUNS iterations, verifying checksum on every run,
# and emit the median record to stdout as: "<RESULT line> vmhwm_kb=<KB>"
run_actor_bench() {
  local lang="$1" workload="$2" exp_chk="$3"
  shift 3
  local samples="$WORK_DIR/samples_${workload}_${lang}.txt"
  : > "$samples"

  for r in $(seq 1 "$RUNS"); do
    local out_f="$WORK_DIR/out_${workload}_${lang}_${r}.txt"
    local err_f="$WORK_DIR/err_${workload}_${lang}_${r}.txt"
    if ! /usr/bin/time -f "__VMHWM_KB__=%M" "$@" > "$out_f" 2> "$err_f"; then
      echo "FAIL [$lang/$workload run $r]: benchmark process failed" >&2
      cat "$out_f" "$err_f" >&2
      exit 1
    fi
    local res_line
    res_line="$(grep '^RESULT ' "$out_f" | tail -n1 || true)"
    if [ -z "$res_line" ]; then
      echo "FAIL [$lang/$workload run $r]: missing RESULT line" >&2
      cat "$out_f" "$err_f" >&2
      exit 1
    fi
    local got_chk elapsed_ns rss_kb
    got_chk="$(get_kv "$res_line" checksum)"
    elapsed_ns="$(get_kv "$res_line" elapsed_ns)"
    rss_kb="$(awk -F= '/^__VMHWM_KB__=/ {print $2; exit}' "$err_f")"
    rss_kb="${rss_kb:-0}"
    if [ "$got_chk" != "$exp_chk" ]; then
      echo "FAIL [$lang/$workload run $r]: checksum mismatch got=$got_chk expected=$exp_chk" >&2
      exit 1
    fi
    echo "$elapsed_ns $res_line vmhwm_kb=$rss_kb" >> "$samples"
  done

  pick_median_line "$samples"
}

# Run HTTP/1.1 keep-alive benchmark against one server across RUNS iterations, verifying checksum on every run.
# The workload is http_ka (byte-identical requests) or http_ka_varied (a unique X-Request-Id header per request).
# Run each set in a subshell so the EXIT trap owns the server PID on error too.
run_http_bench() (
  local lang="$1" wl="$2" SERVER_PID=""
  shift 2
  trap stop_http_server EXIT
  local vary=0
  [ "$wl" = "http_ka_varied" ] && vary=1
  local samples="$WORK_DIR/samples_${wl}_${lang}.txt"
  : > "$samples"

  for r in $(seq 1 "$RUNS"); do
    local srv_log="$WORK_DIR/srv_${wl}_${lang}_${r}.log"
    : > "$srv_log"
    "$@" > "$srv_log" 2>&1 &
    SERVER_PID=$!

    local port=""
    for _ in $(seq 1 200); do
      if [ -s "$srv_log" ]; then
        port="$(awk '/^READY / {print $2; exit}' "$srv_log")"
        [ -n "$port" ] && break
      fi
      if ! kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "FAIL [$lang/$wl run $r]: server exited prematurely" >&2
        cat "$srv_log" >&2
        exit 1
      fi
      sleep 0.02
    done
    if [ -z "$port" ]; then
      echo "FAIL [$lang/$wl run $r]: server never printed READY <port>" >&2
      cat "$srv_log" >&2
      exit 1
    fi

    local lg_out="$WORK_DIR/lg_${wl}_${lang}_${r}.txt"
    if ! GOMAXPROCS=8 "$WORK_DIR/http_loadgen" "$port" "$HTTP_CLIENTS" "$HTTP_REQS" "$vary" > "$lg_out"; then
      echo "FAIL [$lang/$wl run $r]: load generator failed" >&2
      cat "$lg_out" >&2
      exit 1
    fi

    # Capture server VmHWM (summed across server process tree for cluster servers) before shutdown
    local rss_kb=0
    if [ -r "/proc/$SERVER_PID/status" ]; then
      rss_kb="$(proc_tree_vmhwm_kb "$SERVER_PID")"
    fi

    stop_http_server

    local res_line
    res_line="$(grep '^RESULT ' "$lg_out" | tail -n1 || true)"
    if [ -z "$res_line" ]; then
      echo "FAIL [$lang/$wl run $r]: missing loadgen RESULT line" >&2
      cat "$lg_out" >&2
      exit 1
    fi
    local got_chk elapsed_ns
    got_chk="$(get_kv "$res_line" checksum)"
    elapsed_ns="$(get_kv "$res_line" elapsed_ns)"
    if [ "$got_chk" != "$EXP_HTTP_CHK" ]; then
      echo "FAIL [$lang/$wl run $r]: checksum mismatch got=$got_chk expected=$EXP_HTTP_CHK" >&2
      exit 1
    fi
    echo "$elapsed_ns $res_line vmhwm_kb=$rss_kb" >> "$samples"
  done

  pick_median_line "$samples"
)

declare -A RES
if [ "$HAVE_NODE" -eq 1 ]; then
  LANGS=(alien go erl node c rust)
else
  LANGS=(alien go erl c rust)
fi
declare -A LANG_LABEL=(
  [alien]="Alien ACR"
  [go]="Go"
  [erl]="Erlang/BEAM"
  [node]="Node.js"
  [c]="C (pthreads/epoll)"
  [rust]="Rust (std)"
)

echo "=== [1/6] Running pingpong (rounds=$PP_ROUNDS, hops=$((PP_ROUNDS*2)), median of $RUNS) ==="
RES[pingpong:alien]="$(run_actor_bench alien pingpong "$EXP_PP_CHK" env ALIEN_ACR_WORKERS="$WORKERS" "$WORK_DIR/bench_alien" -- pingpong "$PP_ROUNDS")"
RES[pingpong:go]="$(run_actor_bench go pingpong "$EXP_PP_CHK" env GOMAXPROCS="$WORKERS" "$WORK_DIR/bench_go" pingpong "$PP_ROUNDS")"
RES[pingpong:erl]="$(run_actor_bench erl pingpong "$EXP_PP_CHK" erl "+S" "$WORKERS:$WORKERS" "+P" 1048576 -noshell -pa "$WORK_DIR" -s bench_erl main -extra pingpong "$PP_ROUNDS")"
if [ "$HAVE_NODE" -eq 1 ]; then
  RES[pingpong:node]="$(run_actor_bench node pingpong "$EXP_PP_CHK" "$NODE_BIN" "$SCRIPT_DIR/bench_node.js" pingpong "$PP_ROUNDS")"
fi
RES[pingpong:c]="$(run_actor_bench c pingpong "$EXP_PP_CHK" "$WORK_DIR/bench_c" pingpong "$PP_ROUNDS")"
RES[pingpong:rust]="$(run_actor_bench rust pingpong "$EXP_PP_CHK" "$WORK_DIR/bench_rust" pingpong "$PP_ROUNDS")"
for l in "${LANGS[@]}"; do echo "  [$l] ${RES[pingpong:$l]}"; done

echo ""
echo "=== [2/6] Running ring (N=$RING_N, M=$RING_M, hops=$EXP_RING_CHK, median of $RUNS) ==="
RES[ring:alien]="$(run_actor_bench alien ring "$EXP_RING_CHK" env ALIEN_ACR_WORKERS="$WORKERS" "$WORK_DIR/bench_alien" -- ring "$RING_N" "$RING_M")"
RES[ring:go]="$(run_actor_bench go ring "$EXP_RING_CHK" env GOMAXPROCS="$WORKERS" "$WORK_DIR/bench_go" ring "$RING_N" "$RING_M")"
RES[ring:erl]="$(run_actor_bench erl ring "$EXP_RING_CHK" erl "+S" "$WORKERS:$WORKERS" "+P" 1048576 -noshell -pa "$WORK_DIR" -s bench_erl main -extra ring "$RING_N" "$RING_M")"
if [ "$HAVE_NODE" -eq 1 ]; then
  RES[ring:node]="$(run_actor_bench node ring "$EXP_RING_CHK" "$NODE_BIN" "$SCRIPT_DIR/bench_node.js" ring "$RING_N" "$RING_M")"
fi
RES[ring:c]="$(run_actor_bench c ring "$EXP_RING_CHK" "$WORK_DIR/bench_c" ring "$RING_N" "$RING_M")"
RES[ring:rust]="$(run_actor_bench rust ring "$EXP_RING_CHK" "$WORK_DIR/bench_rust" ring "$RING_N" "$RING_M")"
for l in "${LANGS[@]}"; do echo "  [$l] ${RES[ring:$l]}"; done

echo ""
echo "=== [3/6] Running fanout (N=$FANOUT_GREEN_N green / N=$FANOUT_OSTHREAD_N OS-thread, median of $RUNS) ==="
RES[fanout:alien]="$(run_actor_bench alien fanout "$EXP_FANOUT_GREEN_CHK" env ALIEN_ACR_WORKERS="$WORKERS" "$WORK_DIR/bench_alien" -- fanout "$FANOUT_GREEN_N")"
RES[fanout:go]="$(run_actor_bench go fanout "$EXP_FANOUT_GREEN_CHK" env GOMAXPROCS="$WORKERS" "$WORK_DIR/bench_go" fanout "$FANOUT_GREEN_N")"
RES[fanout:erl]="$(run_actor_bench erl fanout "$EXP_FANOUT_GREEN_CHK" erl "+S" "$WORKERS:$WORKERS" "+P" 1048576 -noshell -pa "$WORK_DIR" -s bench_erl main -extra fanout "$FANOUT_GREEN_N")"
if [ "$HAVE_NODE" -eq 1 ]; then
  RES[fanout:node]="$(run_actor_bench node fanout "$EXP_FANOUT_GREEN_CHK" "$NODE_BIN" "$SCRIPT_DIR/bench_node.js" fanout "$FANOUT_GREEN_N")"
fi
RES[fanout:c]="$(run_actor_bench c fanout "$EXP_FANOUT_OS_CHK" "$WORK_DIR/bench_c" fanout "$FANOUT_OSTHREAD_N")"
RES[fanout:rust]="$(run_actor_bench rust fanout "$EXP_FANOUT_OS_CHK" "$WORK_DIR/bench_rust" fanout "$FANOUT_OSTHREAD_N")"
for l in "${LANGS[@]}"; do echo "  [$l] ${RES[fanout:$l]}"; done

echo ""
echo "=== [4/6] Running churn (N=$CHURN_N, batch=$CHURN_BATCH, median of $RUNS) ==="
RES[churn:alien]="$(run_actor_bench alien churn "$EXP_CHURN_CHK" env ALIEN_ACR_WORKERS="$WORKERS" "$WORK_DIR/bench_alien" -- churn "$CHURN_N" "$CHURN_BATCH")"
RES[churn:go]="$(run_actor_bench go churn "$EXP_CHURN_CHK" env GOMAXPROCS="$WORKERS" "$WORK_DIR/bench_go" churn "$CHURN_N" "$CHURN_BATCH")"
RES[churn:erl]="$(run_actor_bench erl churn "$EXP_CHURN_CHK" erl "+S" "$WORKERS:$WORKERS" "+P" 1048576 -noshell -pa "$WORK_DIR" -s bench_erl main -extra churn "$CHURN_N" "$CHURN_BATCH")"
if [ "$HAVE_NODE" -eq 1 ]; then
  RES[churn:node]="$(run_actor_bench node churn "$EXP_CHURN_CHK" "$NODE_BIN" "$SCRIPT_DIR/bench_node.js" churn "$CHURN_N" "$CHURN_BATCH")"
fi
RES[churn:c]="$(run_actor_bench c churn "$EXP_CHURN_CHK" "$WORK_DIR/bench_c" churn "$CHURN_N" "$CHURN_BATCH")"
RES[churn:rust]="$(run_actor_bench rust churn "$EXP_CHURN_CHK" "$WORK_DIR/bench_rust" churn "$CHURN_N" "$CHURN_BATCH")"
for l in "${LANGS[@]}"; do echo "  [$l] ${RES[churn:$l]}"; done

echo ""
echo "=== [5/6] Running http_ka (${HTTP_CLIENTS} clients x ${HTTP_REQS} reqs = $((HTTP_CLIENTS*HTTP_REQS)) reqs, median of $RUNS) ==="
# Run both HTTP workloads (byte-identical requests, then a unique X-Request-Id per request) against every server.
run_http_workload() {
  local wl="$1"
  RES[$wl:alien]="$(run_http_bench alien "$wl" env ALIEN_ACR_WORKERS="$WORKERS" "$WORK_DIR/bench_alien" -- http_server 0)"
  RES[$wl:go]="$(run_http_bench go "$wl" env GOMAXPROCS="$WORKERS" "$WORK_DIR/bench_go" http_server 0)"
  RES[$wl:erl]="$(run_http_bench erl "$wl" erl "+S" "$WORKERS:$WORKERS" "+P" 1048576 -noshell -pa "$WORK_DIR" -s bench_erl main -extra http_server 0)"
  if [ "$HAVE_NODE" -eq 1 ]; then
    RES[$wl:node]="$(run_http_bench node "$wl" env WORKERS="$WORKERS" "$NODE_BIN" "$SCRIPT_DIR/bench_node.js" http_server 0 "$WORKERS")"
  fi
  RES[$wl:c]="$(run_http_bench c "$wl" "$WORK_DIR/bench_c" http_server 0)"
  RES[$wl:rust]="$(run_http_bench rust "$wl" "$WORK_DIR/bench_rust" http_server 0)"
  for l in "${LANGS[@]}"; do echo "  [$l] ${RES[$wl:$l]}"; done
}
run_http_workload http_ka

echo ""
echo "=== [6/6] Running http_ka_varied (unique X-Request-Id per request, ${HTTP_CLIENTS} clients x ${HTTP_REQS} reqs, median of $RUNS) ==="
run_http_workload http_ka_varied

# Helper for floating-point division via awk
fdiv() {
  awk -v a="$1" -v b="$2" 'BEGIN { if (b == 0) printf "0.00"; else printf "%.2f", a / b }'
}

# JSON string escaper
jesc() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

# Write structured JSON results to OUT_JSON
{
  echo "{"
  echo "  \"meta\": {"
  echo "    \"timestamp_utc\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\","
  echo "    \"alien_commit\": \"$(jesc "$ALIEN_GIT")\","
  echo "    \"workers\": $WORKERS,"
  echo "    \"runs_per_cell\": $RUNS,"
  echo "    \"host_cpus\": \"$(jesc "$CPU_COUNT")\","
  echo "    \"versions\": {"
  echo "      \"alien\": \"Alien ACR ($ALIEN_GIT, --acr -O2)\","
  echo "      \"go\": \"$(jesc "$GO_VER")\","
  echo "      \"erlang\": \"$(jesc "$ERL_VER")\","
  if [ "$HAVE_NODE" -eq 1 ]; then
    echo "      \"node\": \"$(jesc "$NODE_VER")\","
  fi
  echo "      \"c\": \"$(jesc "$GCC_VER")\","
  echo "      \"rust\": \"$(jesc "$RUST_VER")\""
  echo "    },"
  echo "    \"checksum_parity_verified\": true"
  echo "  },"
  echo "  \"workloads\": {"

  # pingpong
  echo "    \"pingpong\": {"
  echo "      \"params\": {\"rounds\": $PP_ROUNDS, \"hops\": $((PP_ROUNDS*2)), \"expected_checksum\": $EXP_PP_CHK},"
  echo "      \"results\": {"
  for idx in "${!LANGS[@]}"; do
    l="${LANGS[$idx]}"
    line="${RES[pingpong:$l]}"
    comma=","; [ "$idx" -eq "$((${#LANGS[@]}-1))" ] && comma=""
    echo "        \"$l\": {\"ns_per_hop\": $(get_kv "$line" ns_per_hop), \"elapsed_ms\": $(get_kv "$line" elapsed_ms), \"elapsed_ns\": $(get_kv "$line" elapsed_ns), \"vmhwm_kb\": $(get_kv "$line" vmhwm_kb), \"checksum\": $(get_kv "$line" checksum)}$comma"
  done
  echo "      }"
  echo "    },"

  # ring
  echo "    \"ring\": {"
  echo "      \"params\": {\"n\": $RING_N, \"m\": $RING_M, \"hops\": $EXP_RING_CHK, \"expected_checksum\": $EXP_RING_CHK},"
  echo "      \"results\": {"
  for idx in "${!LANGS[@]}"; do
    l="${LANGS[$idx]}"
    line="${RES[ring:$l]}"
    comma=","; [ "$idx" -eq "$((${#LANGS[@]}-1))" ] && comma=""
    echo "        \"$l\": {\"ns_per_hop\": $(get_kv "$line" ns_per_hop), \"elapsed_ms\": $(get_kv "$line" elapsed_ms), \"total_ms\": $(get_kv "$line" total_ms), \"elapsed_ns\": $(get_kv "$line" elapsed_ns), \"vmhwm_kb\": $(get_kv "$line" vmhwm_kb), \"checksum\": $(get_kv "$line" checksum)}$comma"
  done
  echo "      }"
  echo "    },"

  # fanout
  echo "    \"fanout\": {"
  echo "      \"params\": {\"green_n\": $FANOUT_GREEN_N, \"os_thread_n\": $FANOUT_OSTHREAD_N, \"expected_green_checksum\": $EXP_FANOUT_GREEN_CHK, \"expected_os_checksum\": $EXP_FANOUT_OS_CHK},"
  echo "      \"results\": {"
  for idx in "${!LANGS[@]}"; do
    l="${LANGS[$idx]}"
    line="${RES[fanout:$l]}"
    n_val="$(get_kv "$line" n)"
    rss_val="$(get_kv "$line" vmhwm_kb)"
    kb_per="$(fdiv "$rss_val" "$n_val")"
    os_lim="false"
    if [ "$l" = "c" ] || [ "$l" = "rust" ]; then os_lim="true"; fi
    comma=","; [ "$idx" -eq "$((${#LANGS[@]}-1))" ] && comma=""
    echo "        \"$l\": {\"n\": $n_val, \"os_thread_limit\": $os_lim, \"elapsed_ms\": $(get_kv "$line" elapsed_ms), \"elapsed_ns\": $(get_kv "$line" elapsed_ns), \"vmhwm_kb\": $rss_val, \"kb_per_actor\": $kb_per, \"checksum\": $(get_kv "$line" checksum)}$comma"
  done
  echo "      }"
  echo "    },"

  # churn
  echo "    \"churn\": {"
  echo "      \"params\": {\"n\": $CHURN_N, \"batch\": $CHURN_BATCH, \"expected_checksum\": $EXP_CHURN_CHK},"
  echo "      \"results\": {"
  for idx in "${!LANGS[@]}"; do
    l="${LANGS[$idx]}"
    line="${RES[churn:$l]}"
    comma=","; [ "$idx" -eq "$((${#LANGS[@]}-1))" ] && comma=""
    echo "        \"$l\": {\"us_per_actor\": $(get_kv "$line" us_per_actor), \"elapsed_ms\": $(get_kv "$line" elapsed_ms), \"elapsed_ns\": $(get_kv "$line" elapsed_ns), \"vmhwm_kb\": $(get_kv "$line" vmhwm_kb), \"checksum\": $(get_kv "$line" checksum)}$comma"
  done
  echo "      }"
  echo "    },"

  # http_ka (byte-identical requests) and http_ka_varied (unique X-Request-Id per request)
  for wl in http_ka http_ka_varied; do
    echo "    \"$wl\": {"
    echo "      \"params\": {\"clients\": $HTTP_CLIENTS, \"reqs_per_client\": $HTTP_REQS, \"total_reqs\": $((HTTP_CLIENTS*HTTP_REQS)), \"varied_request_id\": $([ "$wl" = "http_ka_varied" ] && echo true || echo false), \"expected_checksum\": $EXP_HTTP_CHK},"
    echo "      \"results\": {"
    for idx in "${!LANGS[@]}"; do
      l="${LANGS[$idx]}"
      line="${RES[$wl:$l]}"
      comma=","; [ "$idx" -eq "$((${#LANGS[@]}-1))" ] && comma=""
      echo "        \"$l\": {\"req_per_sec\": $(get_kv "$line" req_per_sec), \"p50_us\": $(get_kv "$line" p50_us), \"p99_us\": $(get_kv "$line" p99_us), \"max_us\": $(get_kv "$line" max_us), \"elapsed_ms\": $(get_kv "$line" elapsed_ms), \"server_vmhwm_kb\": $(get_kv "$line" vmhwm_kb), \"checksum\": $(get_kv "$line" checksum)}$comma"
    done
    echo "      }"
    if [ "$wl" = "http_ka" ]; then echo "    },"; else echo "    }"; fi
  done
  echo "  }"
  echo "}"
} > "$OUT_JSON"

echo ""
echo "================================================================================"
if [ "$HAVE_NODE" -eq 1 ]; then
  echo "  6-LANGUAGE CONCURRENCY & HTTP/1.1 BENCHMARK SUMMARY (median of $RUNS, W=$WORKERS)"
else
  echo "  5-LANGUAGE CONCURRENCY & HTTP/1.1 BENCHMARK SUMMARY (Node.js skipped; median of $RUNS, W=$WORKERS)"
fi
echo "  All checksums matched their expected values on every run (fanout uses separate actor counts)."
echo "================================================================================"
echo ""
if [ "$HAVE_NODE" -eq 1 ]; then
  echo "| Workload | Metric | Alien ACR | Go ($GO_VER) | Erlang ($ERL_VER) | Node.js ($NODE_VER) | C (pthreads/epoll) | Rust (std) |"
  echo "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |"
else
  echo "| Workload | Metric | Alien ACR | Go ($GO_VER) | Erlang ($ERL_VER) | C (pthreads/epoll) | Rust (std) |"
  echo "| --- | --- | ---: | ---: | ---: | ---: | ---: |"
fi

# Row 1: pingpong
printf "| \`pingpong\` (%d rounds / %d hops) | ns/hop (wall ms) |" "$PP_ROUNDS" "$((PP_ROUNDS * 2))"
for l in "${LANGS[@]}"; do
  line="${RES[pingpong:$l]}"
  printf " %s (%s ms) |" "$(get_kv "$line" ns_per_hop)" "$(get_kv "$line" elapsed_ms)"
done
echo ""

# Row 2: ring
printf "| \`ring\` (N=%d, M=%d / %d hops) | ns/hop (wall ms) |" "$RING_N" "$RING_M" "$EXP_RING_CHK"
for l in "${LANGS[@]}"; do
  line="${RES[ring:$l]}"
  printf " %s (%s ms) |" "$(get_kv "$line" ns_per_hop)" "$(get_kv "$line" elapsed_ms)"
done
echo ""

# Row 3: fanout wall + RSS
printf "| \`fanout\` (barrier live + sum 1..N) | wall ms / VmHWM (KB/actor) |"
for l in "${LANGS[@]}"; do
  line="${RES[fanout:$l]}"
  n_val="$(get_kv "$line" n)"
  rss_val="$(get_kv "$line" vmhwm_kb)"
  kb_per="$(fdiv "$rss_val" "$n_val")"
  if [ "$l" = "c" ] || [ "$l" = "rust" ]; then
    printf " %s ms / %s KB (%s KB/act, N=%s OS-limit) |" "$(get_kv "$line" elapsed_ms)" "$rss_val" "$kb_per" "$n_val"
  else
    printf " %s ms / %s KB (%s KB/act, N=%s) |" "$(get_kv "$line" elapsed_ms)" "$rss_val" "$kb_per" "$n_val"
  fi
done
echo ""

# Row 4: churn
printf "| \`churn\` (N=%d, batch=%d) | us/actor (wall ms) |" "$CHURN_N" "$CHURN_BATCH"
for l in "${LANGS[@]}"; do
  line="${RES[churn:$l]}"
  printf " %s (%s ms) |" "$(get_kv "$line" us_per_actor)" "$(get_kv "$line" elapsed_ms)"
done
echo ""

# Rows 5 and 6: http_ka and http_ka_varied
for wl in http_ka http_ka_varied; do
  printf "| \`%s\` (%dx%d = %d reqs) | req/s (p50 / p99 us) |" "$wl" "$HTTP_CLIENTS" "$HTTP_REQS" "$((HTTP_CLIENTS*HTTP_REQS))"
  for l in "${LANGS[@]}"; do
    line="${RES[$wl:$l]}"
    printf " %s (%s / %s us) |" "$(get_kv "$line" req_per_sec)" "$(get_kv "$line" p50_us)" "$(get_kv "$line" p99_us)"
  done
  echo ""
done

echo ""
echo "Saved structured JSON results to: $OUT_JSON"

if [ "$HAVE_NODE" -eq 0 ]; then
  echo "[SKIP] PARTIAL RUN: Node.js arm skipped; committed results.json and benchmark docs left untouched"
elif [ "${UPDATE_BENCH_DOCS:-1}" = "1" ] && [ "$OUT_JSON" -ef "$SCRIPT_DIR/results.json" ] \
  && [ -x "$REPO_ROOT/build/alien-run" ] && [ -x "$REPO_ROOT/tools/scripts/update-bench-docs.aln" ]; then
  echo ""
  echo "=== Updating benchmark charts & docs via tools/scripts/update-bench-docs.aln ==="
  PATH="$REPO_ROOT/build:$PATH" "$REPO_ROOT/build/alien-run" "$REPO_ROOT/tools/scripts/update-bench-docs.aln" --root "$REPO_ROOT"
fi
