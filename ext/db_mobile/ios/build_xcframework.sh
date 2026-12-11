#!/usr/bin/env bash
# ext/db_mobile/ios/build_xcframework.sh -- Build AlienDBMobileCore.xcframework (arm64 iOS + iOS simulator + macOS).
# Prints [SKIP] and exits 0 when run off macOS, when Xcode tools are absent, or when adm_core.h is not yet present.

set -euo pipefail

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/../../.." && pwd)"

PROFILE="core"
MINOS="17.0"
MACOS_MIN="14.0"
WITH_SEAL=0
OUT_XCF="$SCRIPT_DIR/build/AlienDBMobileCore.xcframework"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --profile)
            [ "$#" -ge 2 ] || { printf "build_xcframework: --profile requires a value\n" >&2; exit 2; }
            PROFILE="$2"
            shift 2
            ;;
        --minos)
            [ "$#" -ge 2 ] || { printf "build_xcframework: --minos requires a value\n" >&2; exit 2; }
            MINOS="$2"
            shift 2
            ;;
        --macos-min)
            [ "$#" -ge 2 ] || { printf "build_xcframework: --macos-min requires a value\n" >&2; exit 2; }
            MACOS_MIN="$2"
            shift 2
            ;;
        --out)
            [ "$#" -ge 2 ] || { printf "build_xcframework: --out requires a value\n" >&2; exit 2; }
            OUT_XCF="$2"
            shift 2
            ;;
        --with-seal)
            WITH_SEAL=1
            shift
            ;;
        -h|--help)
            printf "Usage: %s [--profile local|core|search|full] [--with-seal] [--minos 17.0] [--macos-min 14.0] [--out path/Name.xcframework]\n" "$0"
            exit 0
            ;;
        *)
            printf "build_xcframework: unknown argument: %s\n" "$1" >&2
            exit 2
            ;;
    esac
done

case "$PROFILE" in
    local|core|search|full) ;;
    *)
        printf "build_xcframework: invalid --profile '%s' (expected local|core|search|full)\n" "$PROFILE" >&2
        exit 2
        ;;
esac

if [[ ! "$MINOS" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    printf "build_xcframework: invalid --minos '%s' (expected numeric version such as 17.0)\n" "$MINOS" >&2
    exit 2
fi
if [[ ! "$MACOS_MIN" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    printf "build_xcframework: invalid --macos-min '%s' (expected numeric version such as 14.0)\n" "$MACOS_MIN" >&2
    exit 2
fi

OUT_XCF="${OUT_XCF%/}"
if [ -z "$OUT_XCF" ] || [ "$OUT_XCF" = "/" ] || [ "$OUT_XCF" = "." ] || [ "$OUT_XCF" = ".." ]; then
    printf "build_xcframework: invalid --out '%s'\n" "$OUT_XCF" >&2
    exit 2
fi
OUT_BASE="$(basename -- "$OUT_XCF")"
OUT_PARENT="$(dirname -- "$OUT_XCF")"
if [[ ! "$OUT_BASE" =~ ^[A-Za-z0-9._-]+\.xcframework$ ]] || [ "$OUT_BASE" = ".xcframework" ]; then
    printf "build_xcframework: --out must end with <name>.xcframework (got '%s')\n" "$OUT_XCF" >&2
    exit 2
fi

HOST_OS="$(uname -s)"
if [ "$HOST_OS" != "Darwin" ]; then
    printf "[SKIP] build_xcframework: macOS host required (detected %s)\n" "$HOST_OS"
    exit 0
fi

for tool in xcodebuild xcrun libtool; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf "[SKIP] build_xcframework: %s not found\n" "$tool"
        exit 0
    fi
done

CORE_DIR="$REPO_ROOT/ext/db_mobile/core"
if [ ! -f "$CORE_DIR/adm_core.h" ]; then
    printf "[SKIP] build_xcframework: %s/adm_core.h not present yet\n" "$CORE_DIR"
    exit 0
fi

ALIEN_BIN="$REPO_ROOT/build/alien"
if [ ! -x "$ALIEN_BIN" ]; then
    printf "[FAIL] build_xcframework: %s not found (run make build first)\n" "$ALIEN_BIN" >&2
    exit 1
fi

ENTRY_ALN="$REPO_ROOT/lib/db_mobile/profile_${PROFILE}_native.aln"
if [ ! -f "$ENTRY_ALN" ]; then
    printf "[FAIL] build_xcframework: missing entry module %s\n" "$ENTRY_ALN" >&2
    exit 1
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/adm-xcf.XXXXXX")"
TMP_XCF=""
cleanup() {
    rm -rf -- "$WORK_DIR"
    if [ -n "$TMP_XCF" ] && [ -e "$TMP_XCF" ]; then
        rm -rf -- "$TMP_XCF"
    fi
}
trap cleanup EXIT INT TERM

build_slice() {
    local SLICE_NAME="$1"
    local ALIEN_TARGET="$2"
    local APPLE_SDK="$3"
    local SLICE_MINOS="$4"
    local MIN_FLAG="$5"

    local SLICE_DIR="$WORK_DIR/$SLICE_NAME"
    mkdir -p -- "$SLICE_DIR"

    "$ALIEN_BIN" \
        --target "$ALIEN_TARGET" \
        --minos "$SLICE_MINOS" \
        --strict-types \
        --strict-c-abi \
        -O2 \
        --lib \
        --lib-dir "$REPO_ROOT/lib" \
        --file "$ENTRY_ALN" \
        --out-obj "$SLICE_DIR/adm_engine.o"

    local CC_BIN
    local SDK_PATH
    CC_BIN="$(xcrun --sdk "$APPLE_SDK" --find clang)"
    SDK_PATH="$(xcrun --sdk "$APPLE_SDK" --show-sdk-path)"
    local -a CFLAGS=(
        -std=c11 -O2 -Wall -Wextra -Werror
        -arch arm64
        -isysroot "$SDK_PATH"
        "$MIN_FLAG"
        "-I$CORE_DIR"
    )

    local -a EXTRA_OBJS=()
    if [ "$WITH_SEAL" -eq 1 ]; then
        local SEAL_ALN="$REPO_ROOT/lib/db_mobile/profile_seal_native.aln"
        if [ ! -f "$SEAL_ALN" ]; then
            printf "[FAIL] build_xcframework: missing seal entry module %s\n" "$SEAL_ALN" >&2
            exit 1
        fi
        "$ALIEN_BIN" \
            --target "$ALIEN_TARGET" \
            --minos "$SLICE_MINOS" \
            --strict-types \
            --strict-c-abi \
            -O2 \
            --lib \
            --lib-prefix adm_seal_ \
            --lib-dir "$REPO_ROOT/lib" \
            --file "$SEAL_ALN" \
            --out-obj "$SLICE_DIR/adm_seal.o"
        CFLAGS+=(-DADM_HAS_SEAL)
        EXTRA_OBJS+=("$SLICE_DIR/adm_seal.o")
    fi

    "$CC_BIN" "${CFLAGS[@]}" -c "$CORE_DIR/adm_crc32c.c" -o "$SLICE_DIR/adm_crc32c.o"
    "$CC_BIN" "${CFLAGS[@]}" -c "$CORE_DIR/adm_store_posix.c" -o "$SLICE_DIR/adm_store_posix.o"
    "$CC_BIN" "${CFLAGS[@]}" -c "$CORE_DIR/adm_core.c" -o "$SLICE_DIR/adm_core.o"
    "$CC_BIN" "${CFLAGS[@]}" -fobjc-arc -c "$CORE_DIR/adm_apple_hooks.m" -o "$SLICE_DIR/adm_apple_hooks.o"

    libtool -static -o "$SLICE_DIR/libaliendb_mobile.a" \
        "$SLICE_DIR/adm_engine.o" \
        "${EXTRA_OBJS[@]}" \
        "$SLICE_DIR/adm_crc32c.o" \
        "$SLICE_DIR/adm_store_posix.o" \
        "$SLICE_DIR/adm_core.o" \
        "$SLICE_DIR/adm_apple_hooks.o"
}

build_slice "ios-arm64" "aarch64-apple-ios" "iphoneos" "$MINOS" "-miphoneos-version-min=$MINOS"
build_slice "ios-arm64-sim" "aarch64-apple-ios-sim" "iphonesimulator" "$MINOS" "-mios-simulator-version-min=$MINOS"
build_slice "macos-arm64" "aarch64-apple-darwin" "macosx" "$MACOS_MIN" "-mmacosx-version-min=$MACOS_MIN"

HEADERS_DIR="$WORK_DIR/headers"
mkdir -p -- "$HEADERS_DIR"
cp -- "$CORE_DIR/adm_types.h" "$HEADERS_DIR/adm_types.h"
cp -- "$CORE_DIR/adm_store.h" "$HEADERS_DIR/adm_store.h"
cp -- "$CORE_DIR/adm_core.h" "$HEADERS_DIR/adm_core.h"

cat > "$HEADERS_DIR/module.modulemap" <<'EOF'
module AlienDBMobileCore {
    header "adm_types.h"
    header "adm_store.h"
    header "adm_core.h"
    export *
}
EOF

mkdir -p -- "$OUT_PARENT"
if [ -e "$OUT_XCF" ]; then
    if [ ! -d "$OUT_XCF" ] || [ ! -f "$OUT_XCF/Info.plist" ]; then
        printf "build_xcframework: refusing to replace non-xcframework path '%s'\n" "$OUT_XCF" >&2
        exit 1
    fi
fi

TMP_XCF="$OUT_PARENT/.${OUT_BASE}.tmp.$$"
rm -rf -- "$TMP_XCF"

xcodebuild -create-xcframework \
    -library "$WORK_DIR/ios-arm64/libaliendb_mobile.a" -headers "$HEADERS_DIR" \
    -library "$WORK_DIR/ios-arm64-sim/libaliendb_mobile.a" -headers "$HEADERS_DIR" \
    -library "$WORK_DIR/macos-arm64/libaliendb_mobile.a" -headers "$HEADERS_DIR" \
    -output "$TMP_XCF"

if [ -d "$OUT_XCF" ] && [ -f "$OUT_XCF/Info.plist" ]; then
    rm -rf -- "$OUT_XCF"
fi
mv -- "$TMP_XCF" "$OUT_XCF"
TMP_XCF=""

printf "[PASS] built %s (profile=%s, seal=%d, minos=%s)\n" "$OUT_XCF" "$PROFILE" "$WITH_SEAL" "$MINOS"
