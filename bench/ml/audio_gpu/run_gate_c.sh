#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "$0")/../../.." && pwd)"
EXT="$REPO/ext/ml/audio_gpu"
BENCH="$REPO/bench/ml/audio_gpu"
CUDA_ROOT="${CUDA_ROOT:-/usr/local/cuda}"
CUDA_INC="$CUDA_ROOT/include"
if [ -d "$CUDA_ROOT/include_no_implicit" ]; then CUDA_INC="$CUDA_ROOT/include_no_implicit"; fi
STUB_DIR=""
if [ ! -f "$CUDA_ROOT/lib/stubs/libcuda.so.1" ] && [ -f "$CUDA_ROOT/lib/stubs/libcuda.so" ]; then
  STUB_DIR="/tmp/ag_cuda_stubs_$$"
  mkdir -p "$STUB_DIR"
  ln -sf "$CUDA_ROOT/lib/stubs/libcuda.so" "$STUB_DIR/libcuda.so.1"
  trap 'rm -rf "$STUB_DIR"' EXIT
fi
RPATH_ALL="$EXT:$CUDA_ROOT/lib:$CUDA_ROOT/lib64:$CUDA_ROOT/lib/stubs${STUB_DIR:+:$STUB_DIR}"

echo "=== [1/8] Fresh dual-arch build, .cuh <= 350 lines, zero edits to src/ or lib/, alien-fmt --check ==="
make -C "$EXT" clean all NVCC="$CUDA_ROOT/bin/nvcc" CUDA_INC="-I$CUDA_ROOT/include -I$CUDA_ROOT/include_no_implicit" CUDA_LIB="-L$CUDA_ROOT/lib -L$CUDA_ROOT/lib64 -L$CUDA_ROOT/lib/stubs"
make -C "$EXT" check-lines
WORKTREE_DIFF="$(git -C "$REPO" status --porcelain -- src/ lib/)" || {
  echo "FAIL: git status on src/ lib/ failed!"
  exit 1
}
if [ -n "$WORKTREE_DIFF" ]; then
  echo "FAIL: src/ or lib/ modified in working tree: $WORKTREE_DIFF"
  exit 1
fi
if ! git -C "$REPO" show-ref --verify --quiet refs/remotes/origin/main; then
  echo "FAIL: exact remote-tracking ref refs/remotes/origin/main missing; cannot verify zero edits to src/ or lib/!"
  exit 1
fi
BASE_COMMIT="$(git -C "$REPO" rev-parse --verify --quiet 'refs/remotes/origin/main^{commit}')" || {
  echo "FAIL: refs/remotes/origin/main does not resolve to a commit!"
  exit 1
}
SRC_LIB_DIFF="$(git -C "$REPO" diff --name-only "${BASE_COMMIT}..HEAD" -- src/ lib/)" || {
  echo "FAIL: git diff against refs/remotes/origin/main failed!"
  exit 1
}
if [ -n "$SRC_LIB_DIFF" ]; then
  echo "FAIL: src/ or lib/ modified relative to refs/remotes/origin/main: $SRC_LIB_DIFF"
  exit 1
fi
for f in "$EXT"/*.aln "$BENCH"/*.aln; do
  "$REPO/build/alien-fmt" --check "$f"
done

echo "=== [2/8] Pure-C11 Strict Header + Live ABI Aliasing/Sentinel Suite ==="
gcc -std=c11 -Wall -Wextra -Werror -pedantic -O2 \
  -I"$EXT" "$BENCH/test_gate_c.c" \
  -L"$EXT" -L"$CUDA_ROOT/lib" -L"$CUDA_ROOT/lib64" -L"$CUDA_ROOT/lib/stubs" \
  -Wl,-rpath,"$RPATH_ALL" -Wl,-rpath-link,"$RPATH_ALL" \
  -lalien_audio_gpu_cuda -lcublasLt -lcudart -lcuda -lm \
  -o /tmp/test_gate_c
C_OUT="$(LD_LIBRARY_PATH="$RPATH_ALL" /tmp/test_gate_c)"
rm -f /tmp/test_gate_c
echo "$C_OUT" | grep -q "GATE_C_C11_SUITE_PASS"
echo "GATE_C_C11_SUITE_PASS"

echo "=== [3/8] Whitebox CUDA-Mock Fault-Injection Suite ==="
g++ -std=c++17 -Wall -Wextra -Werror -O2 \
  -I"$EXT" "$BENCH/test_whitebox_cuda.cpp" -o /tmp/test_whitebox_cuda
/tmp/test_whitebox_cuda
rm -f /tmp/test_whitebox_cuda

echo "=== [4/8] Pure-Alien Gate C Suite + Exact 256-Byte Binary Plan Parity vs C11 ==="
cp "$BENCH/test_alien_pure.aln" "$EXT/.tmp_test_pure.aln"
"$REPO/build/alien" --lib-dir "$REPO/lib" --call xa-cli-main --file "$EXT/.tmp_test_pure.aln" --out-elf /tmp/test_alien_pure
rm -f "$EXT/.tmp_test_pure.aln"
ALIEN_OUT="$(/tmp/test_alien_pure)"
rm -f /tmp/test_alien_pure
echo "$ALIEN_OUT" | grep -q "ALL_PURE_ALIEN_TESTS_PASS"
C_RAW="$(echo "$C_OUT" | grep '^PLAN_RAW256_' | sort)"
A_RAW="$(echo "$ALIEN_OUT" | grep '^PLAN_RAW256_' | sort)"
test -n "$C_RAW"
diff -u <(echo "$C_RAW") <(echo "$A_RAW")
echo "EXACT_256B_ALIEN_C11_PLAN_PARITY_PASS"

echo "=== [5/8] Two-Way Live Alien <-> C11 FFI Probe & Stripped Binary Size (< 10 MiB) ==="
LD_LIBRARY_PATH="$RPATH_ALL" "$REPO/build/alien" --lib-dir "$REPO/lib" --file "$EXT/alien_audio_gpu.aln" \
  --link-exe /tmp/alien_audio_gpu_cli \
  --link-dir "$EXT" --link-dir "$CUDA_ROOT/lib" --link-dir "$CUDA_ROOT/lib/stubs" \
  --link-lib alien_audio_gpu_cuda --link-lib cublasLt --link-lib cudart --link-lib cuda
CLI_OUT="$(LD_LIBRARY_PATH="$RPATH_ALL" /tmp/alien_audio_gpu_cli 2>&1 || true)"
echo "$CLI_OUT" | grep -q "usage: alien_audio_gpu"
strip /tmp/alien_audio_gpu_cli
cp "$EXT/libalien_audio_gpu_cuda.so" /tmp/libag_strip.so
strip /tmp/libag_strip.so
CLI_SZ=$(stat -c%s /tmp/alien_audio_gpu_cli)
LIB_SZ=$(stat -c%s /tmp/libag_strip.so)
TOT_SZ=$((CLI_SZ + LIB_SZ))
echo "STRIPPED CLI=${CLI_SZ} B, LIB=${LIB_SZ} B, TOTAL=${TOT_SZ} B"
test "$TOT_SZ" -lt 10485760
rm -f /tmp/alien_audio_gpu_cli /tmp/libag_strip.so

echo "=== [6/8] Gate P SASS + Resource-Usage Verification (0 stack, 0 local, sm_80+sm_90a) ==="
if "$CUDA_ROOT/bin/cuobjdump" --dump-resource-usage "$EXT/libalien_audio_gpu_cuda.so" | grep -qE "STACK:[1-9]|LOCAL:[1-9]"; then
  echo "FAIL: non-zero stack frame or local spill detected!"
  exit 1
fi
SM80_CNT=$("$CUDA_ROOT/bin/cuobjdump" --dump-sass -arch sm_80 "$EXT/libalien_audio_gpu_cuda.so" | grep -cE "HMMA\.168|LDGSTS")
SM90_CNT=$("$CUDA_ROOT/bin/cuobjdump" --dump-sass -arch sm_90a "$EXT/libalien_audio_gpu_cuda.so" | grep -cE "HGMMA|UTMALDG|SETMAXNREG|USETMAXREG")
echo "sm_80 HMMA+LDGSTS=$SM80_CNT, sm_90a HGMMA+UTMALDG+SETMAXNREG=$SM90_CNT, STACK=0, LOCAL=0"
test "$SM80_CNT" -gt 50
test "$SM90_CNT" -gt 20

echo "=== [7/8] Docs Link Index Check (0 ORPHAN-DOC for ALIEN-AUDIO-GPU) ==="
if grep -q "ALIEN-AUDIO-GPU.md" "$REPO/docs/README.md" && grep -q "ALIEN-AUDIO-GPU-DESIGN.md" "$REPO/docs/README.md"; then
  echo "DOCS_INDEXED_OK"
else
  echo "FAIL: docs/README.md missing ALIEN-AUDIO-GPU links!"
  exit 1
fi

echo "=== [8/8] Pure-OSS Hygiene Check (STRICT_IP_HITS=0, 0 em/en dashes) ==="
HITS=0
for f in "$EXT"/* "$BENCH"/* "$REPO/docs/ALIEN-AUDIO-GPU-DESIGN.md" "$REPO/docs/ALIEN-AUDIO-GPU.md"; do
  case "$f" in *.so) continue;; esac
  if LC_ALL=C grep -qE '(fb''source|dev''vm|face''book\.com|internal''meta|internal''fb|sand''castle|meta''mate|buck''2|tpx-''default|day''tona)' "$f"; then
    echo "IP_HIT: $f"
    HITS=$((HITS + 1))
  fi
  if grep -q $'\xe2\x80\x94\|\xe2\x80\x93' "$f"; then
    echo "DASH_HIT: $f"
    HITS=$((HITS + 1))
  fi
done
echo "STRICT_IP_HITS=$HITS"
test "$HITS" -eq 0
echo "ALL_WAVE_1C_GATES_PASS"
