#!/usr/bin/env bash
#
# bench/mobile/comparators/react-native/bench_build.sh -- Cold / incremental
# Metro bundler + Hermes build timing scaffold for the RN pulse_feed
# comparator (docs/EXP-MOBILE.md §9).
#
# Requires `react-native` CLI + a configured Android/iOS toolchain. NOT run
# on the Linux prototype runner (reports [SKIP] when absent).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-/tmp/pulse_feed_rn_bench}"
mkdir -p "$OUT"

if ! command -v npx >/dev/null 2>&1; then
  echo "[SKIP] react-native comparator: npx not found" >&2
  exit 0
fi
if ! command -v node >/dev/null 2>&1; then
  echo "[SKIP] react-native comparator: node not found" >&2
  exit 0
fi

ns_now() { date +%s%N; }

cold_start=$(ns_now)
# Bundler cold start (metro --reset-cache): stubbed when the RN project isn't
# scaffolded (this file is just the App component, not a full project).
echo '[NOTE] react-native project scaffold not included; bench_build.sh is a' >&2
echo '       placeholder showing the exact commands used for real runs.' >&2
cold_end=$(ns_now)
printf '{"stage":"cold","impl":"react-native","ns":%s,"note":"scaffold-only"}\n' "$((cold_end - cold_start))"
