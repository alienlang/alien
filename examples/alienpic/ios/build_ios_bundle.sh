#!/usr/bin/env bash
# Emit alienpic.ambc (and optional --direct-arm64 Mach-O object) + photo_0..239.jpg into GeneratedResources/.
set -euo pipefail

DIRECT_ARM64=0
for arg in "$@"; do
  if [ "$arg" = "--direct-arm64" ]; then DIRECT_ARM64=1; fi
done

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

if [ "$DIRECT_ARM64" -eq 1 ]; then
  echo "==> Emitting zero-clang Direct ARM64 Mach-O -> $OUT_DIR/alienpic_ios_arm64.o"
  "$ROOT/build/alien-run" --lib-dir "$ROOT/lib" "$ROOT/examples/mobile/emit_arm64.aln" \
    "$APP_SRC" "$OUT_DIR/alienpic_ios_arm64.o" am_aot ios wave3
fi

echo "==> Packaging AlienPic photo_0..239.jpg, avatar_0..11.jpg & 1024x1024 AppIcon"
TMP_BIN="$(mktemp -d)"
trap 'rm -rf "$TMP_BIN"' EXIT
ASSETS_SRC="$ROOT/examples/alienpic/assets"
XC_DIR="$OUT_DIR/Assets.xcassets"
ICON_SET="$XC_DIR/AppIcon.appiconset"
rm -f "$OUT_DIR"/photo_*.png
rm -rf "$XC_DIR"/photo_*.imageset "$XC_DIR"/avatar_*.imageset
mkdir -p "$ICON_SET"
cat > "$XC_DIR/Contents.json" <<'JSON'
{"info":{"author":"xcode","version":1}}
JSON
for i in $(seq 0 239); do
  IMG_SET="$XC_DIR/photo_${i}.imageset"
  mkdir -p "$IMG_SET"
  cp "$ASSETS_SRC/photo_${i}.jpg" "$IMG_SET/photo_${i}.jpg"
  cat > "$IMG_SET/Contents.json" <<JSON
{"images":[{"filename":"photo_${i}.jpg","idiom":"universal","scale":"2x"}],"info":{"author":"xcode","version":1}}
JSON
done
for i in $(seq 0 11); do
  IMG_SET="$XC_DIR/avatar_${i}.imageset"
  mkdir -p "$IMG_SET"
  cp "$ASSETS_SRC/avatar_${i}.jpg" "$IMG_SET/avatar_${i}.jpg"
  cat > "$IMG_SET/Contents.json" <<JSON
{"images":[{"filename":"avatar_${i}.jpg","idiom":"universal","scale":"2x"}],"info":{"author":"xcode","version":1}}
JSON
done
cc -O2 "$ROOT/examples/alienpic/gen_icons.c" -lm -lz -o "$TMP_BIN/gen_icons"
"$TMP_BIN/gen_icons" "$ICON_SET" --ios
cat > "$ICON_SET/Contents.json" <<'JSON'
{"images":[{"filename":"icon-1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
JSON

echo "Packaged $(ls -d "$XC_DIR"/photo_*.imageset | wc -l) photos, $(ls -d "$XC_DIR"/avatar_*.imageset | wc -l) avatars, AppIcon, and alienpic.ambc"
echo "==> Done: $OUT_DIR"
