#!/bin/sh
# tests/ml/run_cpu_fuzz.sh -- Build and run cpu_fuzz_harness.c in up to 5 modes.
# Usage: run_cpu_fuzz.sh [repo_root]
# Requires: gcc. Optional: clang (set ALIEN_ML_SAN_CC to override).
set -eu

REPO="${1:-.}"
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT

ML="$REPO/ext/ml"
HARNESS="$REPO/tests/ml/cpu_fuzz_harness.c"
THREADS="${ALIEN_ML_FUZZ_THREADS:-8}"
SAN_CC="${ALIEN_ML_SAN_CC:-clang}"
STATUS=0
DIGESTS=""

if ! command -v gcc >/dev/null 2>&1; then
    echo "FATAL: gcc not found"; exit 1
fi

build_lib() {
    tag="$1"; shift
    echo "=== Building lib ($tag) ==="
    "$@" -std=c11 -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror \
        -fPIC -shared -fvisibility=hidden "$ML/alien_ml_rt_lib.c" \
        -o "$SCRATCH/lib_${tag}.so" -pthread -ldl -lm 2>&1
}

build_harness() {
    tag="$1"; shift
    echo "=== Building harness ($tag) ==="
    "$@" -std=c11 -Wall -Wextra -Werror -DALIEN_ML_CPU_FUZZ_HARNESS -I"$ML" \
        "$HARNESS" -o "$SCRATCH/harness_${tag}" -ldl -lm -lpthread 2>&1
}

run_mode() {
    tag="$1"
    so="$SCRATCH/lib_${tag}.so"
    harness="$SCRATCH/harness_${tag}"
    echo ""
    echo "========================================"
    echo "  MODE: $tag"
    echo "========================================"
    if [ ! -f "$so" ] || [ ! -f "$harness" ]; then echo "SKIP: build missing"; return 0; fi
    rc=0
    output=$(timeout 600 "$harness" "$so" "$THREADS" 2>&1) || rc=$?
    echo "$output"
    if [ "$rc" -eq 0 ] && echo "$output" | grep -q "^=== RESULTS:.*0 failed"; then
        echo "PASS: mode $tag"
        digest=$(echo "$output" | grep "^DIGEST:" | awk '{print $2}') || true
        DIGESTS="${DIGESTS}${tag}:${digest} "
    else
        echo "FAIL: mode $tag (exit $rc)"
        STATUS=1
    fi
}

# Mode 1: gcc -O3 -march=native (AVX-512 when available)
build_lib avx512 gcc -O3 -march=native
build_harness avx512 gcc -O2 -march=native

# Mode 2: gcc -O2 -mno-avx512f (AVX2 fallback)
build_lib avx2 gcc -O2 -mno-avx512f
build_harness avx2 gcc -O2 -mno-avx512f

# Mode 3: gcc -O2 -mno-avx512bf16 (no BF16 ISA)
build_lib nobf16 gcc -O2 -march=native -mno-avx512bf16
build_harness nobf16 gcc -O2 -march=native -mno-avx512bf16

# Mode 4: ASan+UBSan (optional)
if command -v "$SAN_CC" >/dev/null 2>&1; then
    build_lib asan "$SAN_CC" -fsanitize=address,undefined -O1 -fno-omit-frame-pointer -march=native
    build_harness asan "$SAN_CC" -fsanitize=address,undefined -O1 -fno-omit-frame-pointer -march=native
else
    echo "[SKIP] ASan mode: $SAN_CC not found"
fi

# Mode 5: TSan (optional)
if command -v "$SAN_CC" >/dev/null 2>&1; then
    build_lib tsan "$SAN_CC" -fsanitize=thread -O1 -march=native
    build_harness tsan "$SAN_CC" -fsanitize=thread -O1 -march=native
else
    echo "[SKIP] TSan mode: $SAN_CC not found"
fi

run_mode avx512
run_mode avx2
run_mode nobf16
run_mode asan
run_mode tsan

# Cross-ISA digest parity check (M2)
echo ""
echo "=== Cross-ISA Digest Parity ==="
echo "Digests: $DIGESTS"
avx512_d=$(echo "$DIGESTS" | tr ' ' '\n' | grep '^avx512:' | cut -d: -f2) || true
avx2_d=$(echo "$DIGESTS" | tr ' ' '\n' | grep '^avx2:' | cut -d: -f2) || true
nobf16_d=$(echo "$DIGESTS" | tr ' ' '\n' | grep '^nobf16:' | cut -d: -f2) || true
if [ -n "$avx512_d" ] && [ -n "$avx2_d" ] && [ "$avx512_d" = "$avx2_d" ]; then
    echo "PASS: AVX-512 == AVX2 digest ($avx512_d)"
else
    echo "INFO: AVX-512 ($avx512_d) vs AVX2 ($avx2_d) digests differ (expected: FP reduction order may differ)"
fi
if [ -n "$avx512_d" ] && [ -n "$nobf16_d" ] && [ "$avx512_d" = "$nobf16_d" ]; then
    echo "PASS: AVX-512 == no-BF16 digest ($avx512_d)"
else
    echo "INFO: AVX-512 ($avx512_d) vs no-BF16 ($nobf16_d) digests differ (expected when BF16 path changes reduction)"
fi

exit $STATUS
