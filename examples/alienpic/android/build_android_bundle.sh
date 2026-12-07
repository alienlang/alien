#!/usr/bin/env bash
# Build AlienPic Android bundle from examples/alienpic/alienpic.aln.
# Usage:
#   ./examples/alienpic/android/build_android_bundle.sh [--direct-arm64] [OUT_DIR]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
DIRECT_ARM64=0
OUT_DIR="$ROOT/build/alienpic-android"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --direct-arm64) DIRECT_ARM64=1; shift ;;
    *) OUT_DIR="$1"; shift ;;
  esac
done

APP_SRC="$ROOT/examples/alienpic/alienpic.aln"
mkdir -p "$OUT_DIR"

echo "==> Compiling $APP_SRC -> $OUT_DIR/alienpic.ambc"
"$ROOT/build/alien-run" --lib-dir "$ROOT/lib" "$ROOT/examples/touch/emit_bytecode.aln" \
  "$APP_SRC" "$OUT_DIR/alienpic.ambc"

if [ "$DIRECT_ARM64" -eq 1 ]; then
  echo "==> Emitting zero-clang Direct ARM64 ELF64 -> $OUT_DIR/alienpic_android_arm64.o"
  "$ROOT/build/alien-run" --lib-dir "$ROOT/lib" "$ROOT/examples/touch/emit_arm64.aln" \
    "$APP_SRC" "$OUT_DIR/alienpic_android_arm64.o" alien_touch_aot android wave3
fi

ls -lh "$OUT_DIR"
