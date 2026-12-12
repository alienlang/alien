# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `fft` and `linalg` on x86-64. Both Alien arms use `-O2 --strict-types`
with the same compiler. The library tests separately enforce `--caps none`; the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js and NumPy arms are unchanged.

## Results

Seven interleaved rounds on an AMD EPYC Genoa host, pinned to CPU 0 (1c) or CPUs 0-7 (8c).
Times are medians in milliseconds. The Before arm is built from revision `98184a454` with the same
compiler binary. Exact raw timings, tool versions, revisions, and uptime lines are recorded in [results.json](results.json).

```text
start: 19:58:16 up 2 days,  8:51,  0 users,  load average: 54.41, 44.36, 38.70
end:   19:59:38 up 2 days,  8:52,  0 users,  load average: 33.37, 39.91, 37.62
```

- **`fft_64k`:**
  - **Alien before:** 4.08
  - **Alien after:** 2.74
  - **C -O3 AVX2:** 2.55
  - **Rust -O AVX2:** 2.81
  - **Go:** 2.96
  - **Node:** 4.02
  - **NumPy:** 1.77
- **`fft_1m`:**
  - **Alien before:** 96.74
  - **Alien after:** 69.19
  - **C -O3 AVX2:** 106.87
  - **Rust -O AVX2:** 108.05
  - **Go:** 115.55
  - **Node:** 139.81
  - **NumPy:** 42.09
- **`rfft_1m`:**
  - **Alien before:** 43.13
  - **Alien after:** 38.28
  - **C -O3 AVX2:** 39.32
  - **Rust -O AVX2:** 40.54
  - **Go:** 47.26
  - **Node:** 59.50
  - **NumPy:** 23.30
- **`fft2_512`:**
  - **Alien before:** 20.00
  - **Alien after:** 10.82
  - **C -O3 AVX2:** 8.70
  - **Rust -O AVX2:** 10.98
  - **Go:** 16.29
  - **Node:** 21.58
  - **NumPy:** 5.33
- **`fft2_512_8c`:**
  - **Alien before:** 11.59
  - **Alien after:** 7.50
  - **C -O3 AVX2:** --
  - **Rust -O AVX2:** --
  - **Go:** --
  - **Node:** --
  - **NumPy:** --
- **`gemm_256_1c`:**
  - **Alien before:** 3.37
  - **Alien after:** 2.12
  - **C -O3 AVX2:** 5.09
  - **Rust -O AVX2:** 9.00
  - **Go:** 11.25
  - **Node:** 30.28
  - **NumPy:** 1.00
- **`gemm_256_8c`:**
  - **Alien before:** 1.49
  - **Alien after:** 0.79
  - **C -O3 AVX2:** 1.14
  - **Rust -O AVX2:** 1.72
  - **Go:** 2.61
  - **Node:** --
  - **NumPy:** 0.31
- **`gemm_512_1c`:**
  - **Alien before:** 23.53
  - **Alien after:** 15.04
  - **C -O3 AVX2:** 46.04
  - **Rust -O AVX2:** 74.88
  - **Go:** 90.11
  - **Node:** 227.68
  - **NumPy:** 7.89
- **`gemm_512_8c`:**
  - **Alien before:** 7.26
  - **Alien after:** 4.75
  - **C -O3 AVX2:** 8.51
  - **Rust -O AVX2:** 12.98
  - **Go:** 19.96
  - **Node:** --
  - **NumPy:** 2.15
- **`lu_solve_256`:**
  - **Alien before:** 2.89
  - **Alien after:** 1.72
  - **C -O3 AVX2:** 1.42
  - **Rust -O AVX2:** 1.25
  - **Go:** 5.28
  - **Node:** 10.41
  - **NumPy:** 0.85
- **`chol_256`:**
  - **Alien before:** 1.41
  - **Alien after:** 0.76
  - **C -O3 AVX2:** 2.04
  - **Rust -O AVX2:** 2.71
  - **Go:** 2.81
  - **Node:** 4.12
  - **NumPy:** 0.84
- **`qr_256`:**
  - **Alien before:** 8.35
  - **Alien after:** 5.55
  - **C -O3 AVX2:** 11.74
  - **Rust -O AVX2:** 12.79
  - **Go:** 25.60
  - **Node:** 42.82
  - **NumPy:** 4.80

## Implementation Highlights

- **`gemm_256_1c` / `gemm_512_1c` / `gemm_256_8c` / `gemm_512_8c`:** Replaced BLAS-1 `f64-vec-dot` GEMM with a 2x3 register-tiled 256-bit AVX2+FMA3 SLP micro-kernel (`gemm-2x3-j` / `gemm-blk-2x3-j` emitting zero-spill `vfmadd231pd ymm`), 2-level L2 cache blocking (`jb=256`, `kb=192` multiple of 3 for `n > 256` or `k > 256`), and even-aligned `pmap-vec` row strips (bit-identical sequential and parallel output). All four GEMM workloads improve 1.53x to 1.90x over `Alien before` and beat C `-O3 -mavx2 -mfma` by 1.45x to 3.06x, Rust `-O` by 2.18x to 4.98x, Go by 3.30x to 5.99x, and Node by 14.28x to 15.14x. Large single-core GEMM also speeds up over `98184a454` (`N=1536`: 712 ms to 419 ms, 1.70x; `N=2048`: 1565 ms to 1008 ms, 1.55x on CPU 0).
- **`chol_256`:** Replaced BLAS-1 left-looking Cholesky with single-buffer zero-alloc right-looking `bs=4` Cholesky (`chol-step4` + 256-bit `chol-axpy4-b!`). Achieves `0.76 ms` (1.86x over `Alien before`), taking #1 overall ahead of NumPy/OpenBLAS (`0.84 ms`), C (`2.04 ms`, 2.70x), and Rust (`2.71 ms`, 3.58x).
- **`lu_solve_256`:** Replaced left-looking column LU with zero-alloc blocked right-looking row-major LU (`bs=4`, reused 4-row scratch, 256-bit `chol-axpy4-b!` trailing update, cache-sequential row-major singularity check). Improves 1.68x (`2.89 ms` to `1.72 ms`), beating Go (`5.28 ms`, 3.07x) and Node (`10.41 ms`, 6.05x).
- **`qr_256`:** Replaced unblocked column Householder QR with blocked compact WY Householder QR (`bs=32`, `I + Y * T * Y^T`, 256-bit `wy-wt-2x3-j` GEMM and `flat-axpy4!` updates inside scoped arenas). Improves 1.50x (`8.35 ms` to `5.55 ms`), beating C (`11.74 ms`, 2.12x) and Rust (`12.79 ms`, 2.30x), within 1.16x of NumPy/OpenBLAS (`4.80 ms`).
- **`fft_64k`, `fft_1m`, `rfft_1m`, `fft2_512`, `fft2_512_8c`:** Replaced 24-call/18-alloc `f64-vec-*` Stockham butterflies with zero-alloc flat ping-pong 256-bit AVX2+FMA3 Stockham (`stockham-flat-fwd` + reused tile buffers + balanced `nr x nc` four-step splits + 256-bit packed twiddle multiply + 64x16 stride-1 transpose), single-pass symmetric FMA `rfft-unpack`, and in-place FMA Radix-4 Cooley-Tukey for `N <= 65536`. All five FFT workloads improve 1.13x to 1.85x over `Alien before`; `fft_1m` beats C by 1.54x and Rust by 1.56x, `rfft_1m` beats C (`39.32 ms`) and Rust (`40.54 ms`), and `fft_64k` and `fft2_512` beat Rust, Go, and Node.

## Open Compiler Optimization Opportunities

Disassembly inspection (`objdump -d` and `--emit-air-l`) confirmed zero-spill 256-bit AVX2+FMA3 loops on all hot library kernels, while isolating four general-purpose compiler opportunities needed to close the remaining gap to OpenBLAS/pocketfft (NumPy) and C/Rust:

- **Register-resident vector accumulators across `k` loops and AVX-512 codegen:** `xa_air_opt_loop_slp.aln` currently requires contiguous memory stores per iteration (so GEMM reloads/stores C every 3 k-steps instead of holding a register-resident C tile across `k`), and the x86-64 backend caps at 256-bit `ymm` while OpenBLAS uses 512-bit AVX-512 `zmm` micro-kernels on Genoa.
- **256-bit register-allocation headroom and spill tolerance:** Dual-width `lv-avx2` arms currently strip back to 128-bit whenever x86-64 RA would spill any 256-bit value (`xa_be_x64_api_b.aln`), restricting SLP micro-kernels to 6 scalar broadcasts (`2x3` rather than `4x4`) and capping multi-output fused loops at 11 GPRs.
- **Multi-output SLP and disjoint-slice alias analysis:** `xa_air_opt_loop_slp.aln` currently forbids multiple store groups into the same `!f64-vec` and in-place same-vector read+write at distinct offsets, preventing SLP vectorization of `lu-panel-upd` and requiring 14 separate 1-output passes (each paying `rt_w1d_vec_writable` + `vzeroupper`) per flat Radix-4 Stockham butterfly.
- **SIMD in-register transpose and hoistable writability checks:** Cache-blocked transposes currently execute scalar strided loads (no `vunpcklpd`/`vunpckhpd`/`vperm2f128` 4x4 transpose lowering), and short inner-loop calls repeat per-call `rt_w1d_vec_writable` + `vzeroupper` prologues/epilogues.

## Reproduction

Use a built toolchain. `ALIEN_BEFORE_BIN` is optional; build it from the comparison revision to report both Alien arms
in every round. `ALIEN_BENCH_CPU_BASE` defaults to `0`; choose eight consecutive physical cores on your host.
`ALIEN_PYTHON_BIN` selects a NumPy-enabled interpreter if the one on `PATH` has no NumPy.

```bash
scratch=$(mktemp -d)
git archive 98184a454 lib bench/linalg_fft | tar -x -C "$scratch"
build/alien -O2 --strict-types --lib-dir "$scratch/lib" \
  --file "$scratch/bench/linalg_fft/alien_arm.aln" --bin "$scratch/alien-before"
export ALIEN_BENCH_CPU_BASE=0
PATH="$PWD/build:$PATH" ALIEN_BEFORE_BIN="$scratch/alien-before" \
  ./bench/linalg_fft/run_bench.aln --rounds 7 --out-json bench/linalg_fft/results.json
```

The runner reverses arm order on odd rounds, sets BLAS/OpenMP thread counts for NumPy, records uptime, and
checks every sample against the Alien checksum (`1e-5` relative tolerance) and residual (`1e-9` maximum).

[The zero-capability edge test](edge_cases.aln) checks IEEE-bit equality for parallel FFT2 and both fast-path and
L2-blocked nonuniform GEMM strips, QR at `1e-200` and `1e200` across a panel boundary, and Cholesky with a partial
final panel:

```bash
build/alien -O2 --strict-types --caps none --lib-dir lib \
  --file bench/linalg_fft/edge_cases.aln --run main
```
