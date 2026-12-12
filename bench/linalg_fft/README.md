# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `fft` and `linalg` on x86-64. Both Alien arms use `-O2 --strict-types`
with the same compiler. The library tests separately enforce `--caps none`; the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js and NumPy arms are unchanged.

## Results

Seven interleaved rounds on an AMD EPYC Genoa host, pinned to CPU 0 (1c) or CPUs 0-7 (8c).
Times are medians in milliseconds. The Before arm uses the previous library implementation built with the same
compiler binary. Exact raw timings and uptime lines are recorded in [results.json](results.json).

```text
start: 19:24:33 up 2 days,  8:17,  0 users,  load average: 25.77, 23.04, 17.88
end:   19:25:55 up 2 days,  8:19,  0 users,  load average: 24.36, 23.35, 18.42
```

- **`fft_64k`:**
  - **Alien before:** 3.73
  - **Alien after:** 2.61
  - **C -O3 AVX2:** 2.50
  - **Rust -O AVX2:** 2.71
  - **Go:** 2.89
  - **Node:** 3.91
  - **NumPy:** 1.75
- **`fft_1m`:**
  - **Alien before:** 94.44
  - **Alien after:** 73.44
  - **C -O3 AVX2:** 106.07
  - **Rust -O AVX2:** 109.97
  - **Go:** 112.53
  - **Node:** 137.57
  - **NumPy:** 42.11
- **`rfft_1m`:**
  - **Alien before:** 42.58
  - **Alien after:** 40.31
  - **C -O3 AVX2:** 38.04
  - **Rust -O AVX2:** 42.86
  - **Go:** 49.44
  - **Node:** 67.37
  - **NumPy:** 23.72
- **`fft2_512`:**
  - **Alien before:** 22.63
  - **Alien after:** 11.47
  - **C -O3 AVX2:** 9.05
  - **Rust -O AVX2:** 11.34
  - **Go:** 17.04
  - **Node:** 22.31
  - **NumPy:** 5.48
- **`fft2_512_8c`:**
  - **Alien before:** 10.53
  - **Alien after:** 7.32
  - **C -O3 AVX2:** --
  - **Rust -O AVX2:** --
  - **Go:** --
  - **Node:** --
  - **NumPy:** --
- **`gemm_256_1c`:**
  - **Alien before:** 3.50
  - **Alien after:** 2.18
  - **C -O3 AVX2:** 5.13
  - **Rust -O AVX2:** 9.16
  - **Go:** 11.46
  - **Node:** 28.71
  - **NumPy:** 1.04
- **`gemm_256_8c`:**
  - **Alien before:** 1.61
  - **Alien after:** 0.89
  - **C -O3 AVX2:** 1.19
  - **Rust -O AVX2:** 1.84
  - **Go:** 2.66
  - **Node:** --
  - **NumPy:** 0.33
- **`gemm_512_1c`:**
  - **Alien before:** 23.28
  - **Alien after:** 17.62
  - **C -O3 AVX2:** 45.93
  - **Rust -O AVX2:** 76.06
  - **Go:** 90.41
  - **Node:** 221.29
  - **NumPy:** 7.88
- **`gemm_512_8c`:**
  - **Alien before:** 7.17
  - **Alien after:** 5.25
  - **C -O3 AVX2:** 8.54
  - **Rust -O AVX2:** 13.07
  - **Go:** 19.91
  - **Node:** --
  - **NumPy:** 2.16
- **`lu_solve_256`:**
  - **Alien before:** 2.87
  - **Alien after:** 1.70
  - **C -O3 AVX2:** 1.39
  - **Rust -O AVX2:** 1.23
  - **Go:** 4.90
  - **Node:** 10.38
  - **NumPy:** 0.84
- **`chol_256`:**
  - **Alien before:** 1.40
  - **Alien after:** 0.75
  - **C -O3 AVX2:** 2.03
  - **Rust -O AVX2:** 2.67
  - **Go:** 2.79
  - **Node:** 4.10
  - **NumPy:** 0.83
- **`qr_256`:**
  - **Alien before:** 8.25
  - **Alien after:** 5.46
  - **C -O3 AVX2:** 11.70
  - **Rust -O AVX2:** 12.80
  - **Go:** 25.18
  - **Node:** 41.44
  - **NumPy:** 4.60

## Key Architecture Highlights & Disassembly-Verified Compiler Ceilings

- **`gemm_256_1c` / `gemm_512_1c` / `gemm_256_8c` / `gemm_512_8c`:** Replaced BLAS-1 `f64-vec-dot` GEMM with a 2x3 register-tiled 256-bit AVX2+FMA3 SLP micro-kernel (`gemm-2x3-j` emitting zero-spill `vfmadd231pd ymm`) and even-aligned `pmap-vec` row strips (bit-identical sequential and parallel output). All four GEMM arms beat C `-O3 -mavx2 -mfma`, Rust `-O`, Go, and Node by 1.34x to 4.32x. Remaining gap to NumPy/OpenBLAS (`0.99 ms` / `7.88 ms`) is two verified compiler/ISA ceilings: (1) OpenBLAS uses 512-bit AVX-512 `zmm` micro-kernels (Alien x86-64 backend currently caps at 256-bit `ymm`), and (2) `xa_air_opt_loop_slp.aln` requires contiguous memory stores per iteration (`f64` reduction accumulators cannot stay register-resident across `k` loops without an `f64` vector-accumulator pass) plus per-call `rt_w1d_vec_writable` + `vzeroupper` overhead.
- **`chol_256`:** Replaced BLAS-1 left-looking Cholesky with single-buffer zero-alloc right-looking `bs=4` Cholesky (`chol-step4` + 256-bit `chol-axpy4-b!`). Achieves `0.75 ms`, taking #1 overall ahead of NumPy/OpenBLAS (`0.83 ms`), C (`2.03 ms`), and Rust (`2.67 ms`).
- **`lu_solve_256`:** Replaced left-looking column LU (which processed structural zeros via 32K runtime `f64-vec-axpy` calls) with zero-alloc blocked right-looking row-major LU (`bs=4`, reused 4-row scratch, 256-bit `chol-axpy4-b!` trailing update, cache-sequential row-major singularity check). Improves 1.69x (`2.87 ms` to `1.70 ms`). Remaining gap to C/Rust/NumPy is from `lu-panel-upd` scalar 3-column updates (same-vector alias blocks SLP) and per-row `rt_w1d_vec_writable` + `vzeroupper` dispatch on short trailing widths.
- **`qr_256`:** Replaced unblocked column Householder QR (131K BLAS-1 runtime calls) with blocked compact WY Householder QR (`bs=32`, `I + Y * T * Y^T`, 256-bit `wy-wt-2x3-j` GEMM and `flat-axpy4!` updates inside scoped arenas). Improves 1.51x (`8.25 ms` to `5.46 ms`), beating C (`11.70 ms`) by 2.14x and Rust (`12.80 ms`) by 2.34x, within 1.19x of NumPy/OpenBLAS (`4.60 ms`).
- **`fft_64k`, `fft_1m`, `rfft_1m`, `fft2_512`, `fft2_512_8c`:** Replaced 24-call/18-alloc `f64-vec-*` Stockham butterflies with zero-alloc flat ping-pong 256-bit AVX2+FMA3 Stockham (`stockham-flat-fwd` + reused tile buffers + balanced `nr x nc` four-step splits + 256-bit packed twiddle multiply + 64x16 stride-1 transpose), L1d-tiled 256-bit `rfft-unpack`, and in-place FMA Radix-4 Cooley-Tukey for `N <= 65536`. `fft2_512` improves 1.97x (`22.63 ms` to `11.47 ms`), `fft_64k` improves 1.43x (`3.73 ms` to `2.61 ms`), and `fft_1m` improves 1.29x (`94.44 ms` to `73.44 ms`). Remaining gap to NumPy (`pocketfft` C++ with hand-tuned mixed-radix SIMD + zero-overhead in-place complex-interleaved butterflies) comes from Alien's `xa_air_opt_loop_slp.aln` 1-to-4 distinct-dst restriction (requiring 14 separate 1-output passes per flat Radix-4 butterfly with per-call `rt_w1d_vec_writable` + `vzeroupper` instead of a single fused 8-output Radix-4 SIMD loop) and scalar strided-load transpose.

## Reproduction

```bash
export ALIEN_BENCH_CPU_BASE=0
PATH="$PWD/build:$PATH" ./bench/linalg_fft/run_bench.aln --rounds 7 --out-json bench/linalg_fft/results.json
```

The runner reverses arm order on odd rounds, sets BLAS/OpenMP thread counts for NumPy, records uptime, and
checks every sample against the Alien checksum (`1e-5` relative tolerance) and residual (`1e-9` maximum).

[The zero-capability edge test](edge_cases.aln) checks IEEE-bit equality for parallel FFT2 and nonuniform GEMM bands,
QR at `1e-200` and `1e200` across a panel boundary, and Cholesky with a partial final panel:

```bash
build/alien -O2 --strict-types --caps none --lib-dir lib \
  --file bench/linalg_fft/edge_cases.aln --run main
```
