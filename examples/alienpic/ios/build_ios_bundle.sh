#!/usr/bin/env bash
# Emit alienpic.ambc and deterministic photo_0..5.png into examples/alienpic/ios/GeneratedResources/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
IOS_DIR="$ROOT/examples/alienpic/ios"
OUT_DIR="$IOS_DIR/GeneratedResources"
APP_SRC="${ALIENPIC_SRC:-$ROOT/examples/alienpic/alienpic.aln}"

if [ ! -f "$APP_SRC" ]; then
  echo "AlienPic source not found: $APP_SRC" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

echo "==> Compiling $APP_SRC -> $OUT_DIR/alienpic.ambc"
"$ROOT/build/alien-run" --lib-dir "$ROOT/lib" "$ROOT/examples/mobile/emit_bytecode.aln" "$APP_SRC" "$OUT_DIR/alienpic.ambc"

echo "==> Generating deterministic AlienPic photo assets (photo_0..5.png) & 1024x1024 AppIcon"
TMP_BIN="$(mktemp -d)"
trap 'rm -rf "$TMP_BIN"' EXIT
cc -O2 "$ROOT/examples/mobile/alienpic_gen_assets.c" -lm -lz -o "$TMP_BIN/gen_assets"
"$TMP_BIN/gen_assets" "$OUT_DIR"
ICON_SET="$OUT_DIR/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$ICON_SET"
cc -O2 "$ROOT/examples/alienpic/gen_icons.c" -lm -lz -o "$TMP_BIN/gen_icons"
"$TMP_BIN/gen_icons" "$ICON_SET" --ios
cat > "$OUT_DIR/Assets.xcassets/Contents.json" <<'JSON'
{"info":{"author":"xcode","version":1}}
JSON
cat > "$ICON_SET/Contents.json" <<'JSON'
{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
JSON

ls -lh "$OUT_DIR/alienpic.ambc" "$OUT_DIR"/photo_*.png "$ICON_SET/icon-1024.png"
echo "==> Done: $OUT_DIR"
