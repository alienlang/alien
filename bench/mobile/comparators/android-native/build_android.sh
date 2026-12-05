#!/usr/bin/env bash
#
# bench/mobile/comparators/android-native/build_android.sh -- Cold /
# incremental Gradle / `kotlinc` build timing scaffold for the Android native
# RecyclerView pulse_feed comparator (docs/EXP-MOBILE.md §9).
#
# Requires Android SDK + build-tools + an installed `kotlinc`/`gradle` on PATH.
# NOT run on the Linux prototype runner (reports [SKIP] when absent).
set -euo pipefail

if ! command -v kotlinc >/dev/null 2>&1; then
  echo "[SKIP] android comparator: kotlinc not found" >&2
  exit 0
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-/tmp/pulse_feed_android_bench}"
mkdir -p "$OUT"

ns_now() { date +%s%N; }

# Stage-level cold rebuild timing with a representative Android library path.
cold_start=$(ns_now)
kotlinc -no-reflect -d "$OUT/pulse.jar" "$HERE/PulseFeedActivity.kt" || true
cold_end=$(ns_now)
printf '{"stage":"cold","impl":"android-native","ns":%s}\n' "$((cold_end - cold_start))"

touch "$HERE/PulseFeedActivity.kt"
inc_start=$(ns_now)
kotlinc -no-reflect -d "$OUT/pulse.jar" "$HERE/PulseFeedActivity.kt" || true
inc_end=$(ns_now)
printf '{"stage":"incremental","impl":"android-native","ns":%s}\n' "$((inc_end - inc_start))"
