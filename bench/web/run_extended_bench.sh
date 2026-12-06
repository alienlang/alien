#!/usr/bin/env bash
# Coordinate fresh loopback servers and matched clients for each measured sample.
set -euo pipefail
export LC_ALL=C
export GOMAXPROCS=4 ALIEN_ACR_WORKERS=4
umask 077

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
runs="${RUNS:-3}"
case "$runs" in 3|5) ;; *) echo 'RUNS must be 3 or 5' >&2; exit 2 ;; esac
for tool in awk grep mktemp rm sleep sort timeout; do
  command -v "$tool" >/dev/null || { echo "[SKIP] extended suite: $tool not found"; exit 1; }
done
[[ -x build/alien ]] || { echo '[SKIP] extended suite: build/alien not found'; exit 1; }
work="$(mktemp -d "${TMPDIR:-/tmp}/alien-web-extended.XXXXXX")"
pid=
stop_server() {
  if [[ -n "$pid" ]]; then
    # Benchmarks are isolated child processes; do not signal a group or use pkill.
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    pid=
  fi
}
cleanup() { stop_server; rm -rf -- "$work"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Bound address space for suite children, including compilers and fanout actors.
ulimit -Sv 8388608

alien() {
  timeout -k 5 300 build/alien --acr --strict-types -O2 --lib-dir lib --file "bench/web/$1.aln" --out-elf "$work/$2" >&2
}

go_build() {
  timeout -k 5 300 /usr/bin/go build -o "$work/$2" "bench/web/$1.go"
}

start_server() {
  local label=$1 ready='' attempt
  shift
  : > "$work/server.log"
  "$@" </dev/null > "$work/server.log" 2>&1 &
  pid=$!
  for ((attempt=0; attempt<400; attempt++)); do
    ready="$(awk '/^READY [0-9]+$/ {print $2; exit}' "$work/server.log")"
    if [[ -n "$ready" ]] && kill -0 "$pid" 2>/dev/null; then port=$ready; return; fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 0.05
  done
  printf 'FAIL: %s did not start\n' "$label" >&2
  awk '{print}' "$work/server.log" >&2
  return 1
}

field() {
  awk -v key="$1" '{for (i=1;i<=NF;i++) {split($i,v,"="); if (v[1]==key) {print v[2]; exit}}}' <<< "$2"
}

sample() {
  local label=$1 count=$2 line=$3 checksum rate p50 p99 rss total
  total="$(field total "$line")"
  checksum="$(field checksum "$line")"
  rate="$(field rps "$line")"
  p50="$(field p50_us "$line")"
  p99="$(field p99_us "$line")"
  rss="$(field rss_kib "$line")"
  if [[ "$total" != "$count" || ! $checksum =~ ^[[:xdigit:]]+$ || ! $rss =~ ^[1-9][0-9]*$ ]] ||
    ! awk -v r="$rate" -v p="$p50" -v q="$p99" 'BEGIN {exit !(r ~ /^[0-9]+(\.[0-9]+)?$/ && r>0 && p ~ /^[0-9]+(\.[0-9]+)?$/ && q ~ /^[0-9]+(\.[0-9]+)?$/ && p<=q)}'; then
    printf 'FAIL %s: invalid sample: %s\n' "$label" "$line" >&2
    return 1
  fi
  if [[ -n "$expected" && "$checksum" != "$expected" ]]; then
    printf 'FAIL %s: checksum %s != %s\n' "$label" "$checksum" "$expected" >&2
    return 1
  fi
  expected=$checksum
  printf '%s %s %s %s\n' "$rate" "$p50" "$p99" "$rss" >> "$work/$label.tsv"
  printf '%s: %s\n' "$label" "$line" >&2
}

median() {
  awk -v col="$2" '{print $col}' "$work/$1.tsv" | sort -n | awk -v mid="$(((runs+1)/2))" 'NR==mid {v=$1} END {if (v=="") exit 1; print v}'
}

report() {
  local title=$1 first=$2 second=$3 label a b ratio
  a="$(median "$first" 1)"
  b="$(median "$second" 1)"
  ratio="$(awk -v a="$a" -v b="$b" 'BEGIN {printf "%.3fx",a/b}')"
  printf "\n### %s\n\nVerified checksum: \`%s\` (all samples).\n\n" "$title" "$expected"
  printf '| Arm | Median rate/s | Median p50 (us) | Median p99 (us) | Median peak RSS (KiB) | Speedup vs Go |\n'
  printf '| --- | ---: | ---: | ---: | ---: | ---: |\n'
  for label in "$first" "$second"; do
    printf '| %s | %s | %s | %s | %s | %s |\n' "$label" "$(median "$label" 1)" "$(median "$label" 2)" \
      "$(median "$label" 3)" "$(median "$label" 4)" "$ratio"
    ratio=1.000x
  done
}

# Alternate the starting arm to reduce fixed-order effects.
arm_order() {
  if (( $1 % 2 )); then printf 'Alien\nGo\n'; else printf 'Go\nAlien\n'; fi
}

run_w2() {
  local expected='' port line i arm
  timeout -k 5 30 "$work/w2-alien" -- cert "$work"
  for ((i=1; i<=runs; i++)); do
    while read -r arm; do
      if [[ "$arm" == Alien ]]; then
        start_server W2-Alien "$work/w2-alien" -- serve "$work"
      else
        start_server W2-Go "$work/w2-go" --server "$work"
      fi
      if ! line="$(timeout -k 5 100 "$work/w2-go" --client "$work" "$port" "$pid" 16 128)"; then
        printf 'FAIL: W2-%s client\n' "$arm" >&2
        awk '{print}' "$work/server.log" >&2
        return 1
      fi
      stop_server
      sample "W2-$arm" 2048 "$line"
    done < <(arm_order "$i")
  done
  report 'W2: TLS 1.3/H2 dynamic JSON (16 streams, one connection)' W2-Alien W2-Go
}

run_w5() {
  local subs=$1 commits=64 expected='' line i arm
  for ((i=1; i<=runs; i++)); do
    while read -r arm; do
      if [[ "$arm" == Alien ]]; then
        line="$(timeout -k 5 150 "$work/w5-alien" -- "$subs" "$commits")"
      else
        line="$(timeout -k 5 150 "$work/w5-go" "$subs" "$commits")"
      fi
      sample "W5-$subs-$arm" "$((subs*commits))" "$line"
    done < <(arm_order "$i")
  done
  report "W5: CDC patch deliveries ($subs subscribers, $commits commits)" "W5-$subs-Alien" "W5-$subs-Go"
}

run_w6() {
  local expected='' port line rss i arm
  for ((i=1; i<=runs; i++)); do
    while read -r arm; do
      if [[ "$arm" == Alien ]]; then
        start_server W6-Alien "$work/w6-alien"
      else
        start_server W6-Go "$work/w6-go" --server
      fi
      if ! line="$(timeout -k 5 130 "$work/w6-go" --client "$port" 16 64)"; then
        printf 'FAIL: W6-%s client\n' "$arm" >&2
        awk '{print}' "$work/server.log" >&2
        return 1
      fi
      rss="$(awk '/^VmHWM:/ {print $2; exit}' "/proc/$pid/status")"
      stop_server
      sample "W6-$arm" 4096 "$line rss_kib=$rss"
    done < <(arm_order "$i")
  done
  report 'W6: HTTP/1.1 point reads, range reads and writes (10k rows)' W6-Alien W6-Go
}

printf '## Extended AlienWeb benchmarks (median of %s runs)\n' "$runs"
if [[ -x /usr/bin/go ]]; then
  alien bench_w2_tls_h2 w2-alien; go_build bench_w2_tls_h2 w2-go
  alien bench_w5_live w5-alien; go_build bench_w5_live w5-go
  alien bench_w6_db w6-alien; go_build bench_w6_db w6-go
  run_w2
  run_w5 1000
  run_w5 5000
  run_w6
else
  echo '[SKIP] W2/W5/W6: /usr/bin/go not found'
fi
if [[ -x /usr/bin/node ]]; then
  /usr/bin/node bench/web/bench_w7_wasm.mjs "$work" "$runs"
else
  echo '[SKIP] W7: /usr/bin/node not found'
fi
