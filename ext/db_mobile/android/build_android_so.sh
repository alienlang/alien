#!/usr/bin/env bash
# ext/db_mobile/android/build_android_so.sh -- Build arm64-v8a libaliendb_mobile.so with 16 KiB ELF page alignment.
# Prints [SKIP] and exits 0 when Android NDK is absent or adm_core.h is not yet present.

set -euo pipefail

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/../../.." && pwd)"

PROFILE="core"
ANDROID_API="26"
WITH_SEAL=0
OUT_SO="$REPO_ROOT/build/android/arm64-v8a/libaliendb_mobile.so"

while [ "$#" -gt 0 ]; do
    case "$1" in
        --profile)
            [ "$#" -ge 2 ] || { printf "build_android_so: --profile requires a value\n" >&2; exit 2; }
            PROFILE="$2"
            shift 2
            ;;
        --api)
            [ "$#" -ge 2 ] || { printf "build_android_so: --api requires a value\n" >&2; exit 2; }
            ANDROID_API="$2"
            shift 2
            ;;
        --out)
            [ "$#" -ge 2 ] || { printf "build_android_so: --out requires a value\n" >&2; exit 2; }
            OUT_SO="$2"
            shift 2
            ;;
        --with-seal)
            WITH_SEAL=1
            shift
            ;;
        -h|--help)
            printf "Usage: %s [--profile local|core|search|full] [--with-seal] [--api 26..35] [--out path/libaliendb_mobile.so]\n" "$0"
            exit 0
            ;;
        *)
            printf "build_android_so: unknown argument: %s\n" "$1" >&2
            exit 2
            ;;
    esac
done

case "$PROFILE" in
    local|core|search|full) ;;
    *)
        printf "build_android_so: invalid --profile '%s' (expected local|core|search|full)\n" "$PROFILE" >&2
        exit 2
        ;;
esac

if [[ ! "$ANDROID_API" =~ ^[0-9]+$ ]] || [ "$ANDROID_API" -lt 26 ] || [ "$ANDROID_API" -gt 99 ]; then
    printf "build_android_so: invalid --api '%s' (expected integer 26..99)\n" "$ANDROID_API" >&2
    exit 2
fi

if [ -z "$OUT_SO" ] || [ "$OUT_SO" = "/" ] || [ "$OUT_SO" = "." ] || [ "$OUT_SO" = ".." ] || [[ "$OUT_SO" != *.so ]]; then
    printf "build_android_so: invalid --out '%s' (expected path ending in .so)\n" "$OUT_SO" >&2
    exit 2
fi

find_ndk_clang() {
    local CC_NAME="aarch64-linux-android${ANDROID_API}-clang"
    if command -v "$CC_NAME" >/dev/null 2>&1; then
        command -v "$CC_NAME"
        return 0
    fi
    local NDK_BASE HOST_DIR CAND
    for NDK_BASE in "${ANDROID_NDK_HOME:-}" "${ANDROID_NDK_ROOT:-}" "${NDK_HOME:-}"; do
        if [ -n "$NDK_BASE" ] && [ -d "$NDK_BASE/toolchains/llvm/prebuilt" ]; then
            for HOST_DIR in "$NDK_BASE/toolchains/llvm/prebuilt/"*; do
                CAND="$HOST_DIR/bin/$CC_NAME"
                if [ -x "$CAND" ]; then
                    printf "%s\n" "$CAND"
                    return 0
                fi
            done
        fi
    done
    return 1
}

NDK_CLANG=""
if ! NDK_CLANG="$(find_ndk_clang)"; then
    printf "[SKIP] build_android_so: Android NDK clang (aarch64-linux-android%s-clang) not found\n" "$ANDROID_API"
    exit 0
fi

CORE_DIR="$REPO_ROOT/ext/db_mobile/core"
if [ ! -f "$CORE_DIR/adm_core.h" ]; then
    printf "[SKIP] build_android_so: %s/adm_core.h not present yet\n" "$CORE_DIR"
    exit 0
fi

ALIEN_BIN="$REPO_ROOT/build/alien"
if [ ! -x "$ALIEN_BIN" ]; then
    printf "[FAIL] build_android_so: %s not found (run make build first)\n" "$ALIEN_BIN" >&2
    exit 1
fi

ENTRY_ALN="$REPO_ROOT/lib/db_mobile/profile_${PROFILE}_native.aln"
if [ ! -f "$ENTRY_ALN" ]; then
    printf "[FAIL] build_android_so: missing entry module %s\n" "$ENTRY_ALN" >&2
    exit 1
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/adm-android-so.XXXXXX")"
trap 'rm -rf -- "$WORK_DIR"' EXIT INT TERM

"$ALIEN_BIN" \
    --target aarch64-linux-android \
    --android-api "$ANDROID_API" \
    --strict-types \
    --strict-c-abi \
    -O2 \
    --lib \
    --lib-dir "$REPO_ROOT/lib" \
    --file "$ENTRY_ALN" \
    --out-obj "$WORK_DIR/adm_engine.o"

CFLAGS=(
    -std=c11 -O2 -fPIC -Wall -Wextra -Werror -Wpedantic -fvisibility=hidden
    "-I$CORE_DIR"
)

EXTRA_OBJS=()
if [ "$WITH_SEAL" -eq 1 ]; then
    SEAL_ALN="$REPO_ROOT/lib/db_mobile/profile_seal_native.aln"
    if [ ! -f "$SEAL_ALN" ]; then
        printf "[FAIL] build_android_so: missing seal entry module %s\n" "$SEAL_ALN" >&2
        exit 1
    fi
    "$ALIEN_BIN" \
        --target aarch64-linux-android \
        --android-api "$ANDROID_API" \
        --strict-types \
        --strict-c-abi \
        -O2 \
        --lib \
        --lib-prefix adm_seal_ \
        --lib-dir "$REPO_ROOT/lib" \
        --file "$SEAL_ALN" \
        --out-obj "$WORK_DIR/adm_seal.o"
    CFLAGS+=(-DADM_HAS_SEAL)
    EXTRA_OBJS+=("$WORK_DIR/adm_seal.o")
fi

"$NDK_CLANG" "${CFLAGS[@]}" -c "$CORE_DIR/adm_crc32c.c" -o "$WORK_DIR/adm_crc32c.o"
"$NDK_CLANG" "${CFLAGS[@]}" -c "$CORE_DIR/adm_store_posix.c" -o "$WORK_DIR/adm_store_posix.o"
"$NDK_CLANG" "${CFLAGS[@]}" -c "$CORE_DIR/adm_core.c" -o "$WORK_DIR/adm_core.o"
"$NDK_CLANG" "${CFLAGS[@]}" -c "$SCRIPT_DIR/adm_jni.c" -o "$WORK_DIR/adm_jni.o"

OUT_PARENT="$(dirname -- "$OUT_SO")"
OUT_BASE="$(basename -- "$OUT_SO")"
case "$OUT_BASE" in
    *.so) ;;
    *)
        printf "build_android_so: refusing --out path '%s' (must end with .so)\n" "$OUT_SO" >&2
        exit 1
        ;;
esac
if [ -L "$OUT_SO" ] || { [ -e "$OUT_SO" ] && [ ! -f "$OUT_SO" ]; }; then
    printf "build_android_so: refusing symlink or non-regular --out path '%s'\n" "$OUT_SO" >&2
    exit 1
fi
mkdir -p -- "$OUT_PARENT"
TMP_SO="$(mktemp "$OUT_PARENT/.${OUT_BASE}.tmp.XXXXXX")"
trap 'rm -rf -- "$WORK_DIR" "$TMP_SO"' EXIT INT TERM

# Link with -Wl,-z,max-page-size=16384 for Android 15 (SDK 35) 16 KiB ELF page alignment.
"$NDK_CLANG" \
    -shared \
    -Wl,-soname,libaliendb_mobile.so \
    -Wl,-z,max-page-size=16384 \
    -Wl,-z,noexecstack \
    -Wl,-z,relro \
    -Wl,-z,now \
    -o "$TMP_SO" \
    "$WORK_DIR/adm_engine.o" \
    "${EXTRA_OBJS[@]}" \
    "$WORK_DIR/adm_crc32c.o" \
    "$WORK_DIR/adm_store_posix.o" \
    "$WORK_DIR/adm_core.o" \
    "$WORK_DIR/adm_jni.o" \
    -lm \
    -llog

mv -- "$TMP_SO" "$OUT_SO"
TMP_SO=""

printf "[PASS] built %s (profile=%s, seal=%d, abi=arm64-v8a, api=%s, max-page-size=16384)\n" "$OUT_SO" "$PROFILE" "$WITH_SEAL" "$ANDROID_API"
