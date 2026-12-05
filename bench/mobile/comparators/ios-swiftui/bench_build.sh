#!/usr/bin/env bash
#
# bench/mobile/comparators/ios-swiftui/bench_build.sh -- Cold + incremental
# Xcode / swiftc build timing harness for the SwiftUI pulse_feed comparator.
#
# Run on macOS with Xcode + command-line tools installed:
#   ./bench_build.sh <output-dir>
#
# Does NOT run on Linux (requires xcodebuild / swiftc). Emits JSON lines:
#   {"stage":"cold","impl":"swiftui","ns":<...>}
#   {"stage":"incremental","impl":"swiftui","ns":<...>}
set -euo pipefail

OUT="${1:-/tmp/pulse_feed_swiftui_bench}"
mkdir -p "$OUT"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "[SKIP] swiftui comparator: swiftc not found (macOS/Xcode required)" >&2
  exit 0
fi
if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "[SKIP] swiftui comparator: xcodebuild not found (macOS/Xcode required)" >&2
  exit 0
fi

ns_now() { if command -v gdate >/dev/null 2>&1; then gdate +%s%N; else date +%s000000000; fi; }

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/PulseFeedApp.swift"
BIN="$OUT/PulseFeedApp"

# Cold build: delete any cached module/intermediate artifacts first.
rm -rf "$OUT/build" "$OUT/.build" "$BIN"
cold_start=$(ns_now)
swiftc -O -target arm64-apple-ios17.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -o "$BIN" "$SRC"
cold_end=$(ns_now)
cold_ns=$((cold_end - cold_start))
printf '{"stage":"cold","impl":"swiftui","ns":%s}\n' "$cold_ns"

# Incremental: touch the source (1-line equivalent) and rebuild warm.
touch "$SRC"
inc_start=$(ns_now)
swiftc -O -target arm64-apple-ios17.0-simulator -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -o "$BIN" "$SRC"
inc_end=$(ns_now)
inc_ns=$((inc_end - inc_start))
printf '{"stage":"incremental","impl":"swiftui","ns":%s}\n' "$inc_ns"
