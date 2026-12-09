# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `fft` and `linalg` on x86-64. Both Alien arms use `-O2 --strict-types`
with the same compiler. The library tests separately enforce `--caps none`; the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js and NumPy arms are unchanged.

## Results

Seven interleaved rounds on an AMD EPYC Genoa, pinned to CPU 80 (1c) or CPUs 80-87 (8c).
Times are medians in milliseconds. The table records the initial topic revision (`5715db70d`). The Before arm uses
library sources at `c408b6025`. The compiler was built from `6f5eae119` for both Alien arms. Compiler and interpreter
versions are in [results.json](results.json).

```text
start: 00:55:24 up 1 day,  5:34,  0 users,  load average: 41.32, 41.77, 33.55
end:   00:56:33 up 1 day,  5:35,  0 users,  load average: 56.22, 45.74, 35.50
```

- **`fft_64k`:**
  - **Alien before:** 3.63
  - **Alien after:** 2.76
  - **C -O3 AVX2:** 1.88
  - **Rust -O AVX2:** 1.94
  - **Go:** 2.03
  - **Node:** 3.13
  - **NumPy:** 1.21
- **`fft_1m`:**
  - **Alien before:** 96.30
  - **Alien after:** 61.04
  - **C -O3 AVX2:** 90.86
  - **Rust -O AVX2:** 89.80
  - **Go:** 83.72
  - **Node:** 91.91
  - **NumPy:** 30.07
- **`rfft_1m`:**
  - **Alien before:** 59.59
  - **Alien after:** 41.58
  - **C -O3 AVX2:** 27.01
  - **Rust -O AVX2:** 26.90
  - **Go:** 28.43
  - **Node:** 35.87
  - **NumPy:** 14.94
- **`fft2_512`:**
  - **Alien before:** 19.28
  - **Alien after:** 17.56
  - **C -O3 AVX2:** 8.33
  - **Rust -O AVX2:** 8.95
  - **Go:** 16.43
  - **Node:** 20.41
  - **NumPy:** 4.74
- **`fft2_512_8c`:**
  - **Alien before:** 9.37
  - **Alien after:** 8.09
  - **C -O3 AVX2:** --
  - **Rust -O AVX2:** --
  - **Go:** --
  - **Node:** --
  - **NumPy:** --
- **`gemm_256_1c`:**
  - **Alien before:** 3.22
  - **Alien after:** 3.90
  - **C -O3 AVX2:** 4.14
  - **Rust -O AVX2:** 7.87
  - **Go:** 8.12
  - **Node:** 21.04
  - **NumPy:** 0.64
- **`gemm_256_8c`:**
  - **Alien before:** 1.42
  - **Alien after:** 1.65
  - **C -O3 AVX2:** 1.23
  - **Rust -O AVX2:** 2.08
  - **Go:** 2.32
  - **Node:** --
  - **NumPy:** 0.29
- **`gemm_512_1c`:**
  - **Alien before:** 23.23
  - **Alien after:** 23.09
  - **C -O3 AVX2:** 34.90
  - **Rust -O AVX2:** 57.31
  - **Go:** 65.31
  - **Node:** 164.79
  - **NumPy:** 5.08
- **`gemm_512_8c`:**
  - **Alien before:** 8.16
  - **Alien after:** 5.03
  - **C -O3 AVX2:** 7.00
  - **Rust -O AVX2:** 13.22
  - **Go:** 13.36
  - **Node:** --
  - **NumPy:** 1.32
- **`lu_solve_256`:**
  - **Alien before:** 3.75
  - **Alien after:** 3.98
  - **C -O3 AVX2:** 1.10
  - **Rust -O AVX2:** 1.59
  - **Go:** 3.46
  - **Node:** 9.93
  - **NumPy:** 0.58
- **`chol_256`:**
  - **Alien before:** 1.92
  - **Alien after:** 1.61
  - **C -O3 AVX2:** 1.19
  - **Rust -O AVX2:** 1.59
  - **Go:** 1.85
  - **Node:** 3.47
  - **NumPy:** 0.92
- **`qr_256`:**
  - **Alien before:** 8.58
  - **Alien after:** 7.89
  - **C -O3 AVX2:** 7.94
  - **Rust -O AVX2:** 10.38
  - **Go:** 18.43
  - **Node:** 26.33
  - **NumPy:** 3.89

- `fft_1m` improves 1.58x, `rfft_1m` 1.43x, and `fft_64k` 1.32x. The large complex FFT now beats all hand-written arms; RFFT and 64K FFT still trail C and Rust.
- `gemm_512_8c` improves 1.62x; both 1c GEMMs remain faster than C. See the table for the remaining 8c comparisons.
- Cholesky improves 1.20x but trails C. QR improves 1.09x; its difference against C is small enough that it should not be treated as a durable win. No repeatable LU gain was found.
- The 1c 2D FFT improves 1.10x but trails C and Rust. `fft2_512_8c` has no same-core-count comparison in this suite.

These are shared-host measurements, not hardware ceilings. A second seven-round run on CPUs 144-151 confirmed the
large-transform gains (`fft_1m` 97.38 to 59.65 ms; `rfft_1m` 54.45 to 36.22 ms) and Cholesky and QR improvements.
In that run `gemm_256_1c` was 3.20 to 3.19 ms and LU was 3.44 to 3.45 ms, so the small-to-moderate regressions
in the main table were not reproduced. `fft2_512_8c` went the other way (6.88 to 8.72 ms), so its speedup is not
established. `gemm_512_8c` improved from 9.18 to 7.20 ms, but the C and NumPy 8c arms also varied substantially
with scheduling. Compare same-run medians, not absolute cross-run rankings.

The review follow-up packs A once before the parallel fork. In a focused, seven-round interleaved recheck on CPUs
80-87 with the rebuilt compiler, `gemm_512_8c` went from 6.94 to 6.47 ms with the same checksum and residual. The
full table above was not rerun for this follow-up.

## What the profiles show

`perf record` (unmodified timing binary), `--profile` (instrumented inclusive cycles), and `-O2 --emit-air-l`
agree on where the time goes. Setup, warmup, and residual checks appear in process profiles but not in timed samples.

- **`rfft_1m`:** Already reused a plan. Baseline native samples: 26% fused twiddle transpose and 14% lane copies, plus runtime vector kernels and GC. The plan packs exact twiddles in traversal order, the first pass reads even/odd pairs directly, and Stockham tiles release intermediate vectors in scoped arenas. In an eight-repetition run the GC count fell from 93 to 46. A scalar fused reconstruction was slower than the existing SIMD reconstruction and was not kept.
- **`fft_64k`, `fft_1m`:** Twiddle transpose accounted for 34% and 32% of baseline samples, respectively. Packed twiddles trade up to 16 MiB per plan for contiguous reads; capping the first dimension at 256 lanes within that budget avoids repacking for the second pass. In the 1M GC probe, collections fell from 133 to 34.
- **`fft2_512`:** The two explicit transposes totaled 32% of baseline native samples. Both axes use batched Stockham, with one twiddle table for a square transform. An arena around each serial axis reduced collections from 29 to 6 in an eight-repetition run without changing transform order; worker heaps do not use the extra arena. Remaining cost is in transposes and SIMD temporaries.
- **`lu_solve_256`:** Already uses SIMD AXPY; AIR-L calls `rt_fbip_f64_vec_axpy` from `lu-apply-prev`. The baseline had roughly 44% runtime samples, with the rest spread across pivot, update and validation loops. Shrinking the active pivot search did not improve controlled timings; the original pivot and per-column singularity logic is retained.
- **`chol_256`:** SIMD dots were processing zero tails. Padded, cache-sized prefixes keep the recurrence but shorten those dot products. Symmetry checks are unchanged.
- **`qr_256`:** Forward and reverse reflector sweeps dominated the instrumented run. Compact 64-lane panels skip leading zeros in the SIMD dot and AXPY; the two-step power-of-two scaling still applies to the live tail.
- **`gemm_512_8c`:** Baseline packs B once, not eight times. The column-band path captures A's packed rows and B's flat buffer, then each worker packs just its own B columns. A's rows are built once before the fork, avoiding up to eight separate packs of A. Increasing the original row-strip count to 16 or 32 made no consistent improvement. The dot reduction order is unchanged.

## Reproduction

Use a built toolchain. `ALIEN_BEFORE_BIN` is optional; build it from the comparison revision to report both Alien arms
in every round. `ALIEN_BENCH_CPU_BASE` defaults to `0`; choose eight consecutive physical cores on your host.
`ALIEN_PYTHON_BIN` selects a NumPy-enabled interpreter if the one on `PATH` has no NumPy.

```bash
scratch=$(mktemp -d)
git archive c408b6025 lib bench/linalg_fft | tar -x -C "$scratch"
build/alien -O2 --strict-types --lib-dir "$scratch/lib" \
  --file "$scratch/bench/linalg_fft/alien_arm.aln" --bin "$scratch/alien-before"
PATH="$PWD/build:$PATH" ALIEN_BEFORE_BIN="$scratch/alien-before" \
  ./bench/linalg_fft/run_bench.aln --rounds 7 --out-json bench/linalg_fft/results.json
```

The runner reverses the arm order on odd rounds, sets BLAS/OpenMP thread counts for NumPy, records uptime, and
checks every sample against the Alien checksum (`1e-5` relative tolerance) and residual (`1e-9` maximum).

[The zero-capability edge test](edge_cases.aln) checks IEEE-bit equality for parallel FFT2 and nonuniform GEMM bands,
QR at `1e-200` and `1e200` across a panel boundary, and Cholesky with a partial final panel. The live NumPy suite passed;
an additional native NumPy comparison used `max(abs(actual - reference)) / max(abs(reference))`. It found maxima of
`5.10e-16` over power-of-two complex FFTs (262,144 through 4,194,304 points), `1.45e-15` for Bluestein at 65,537 and
100,003 points, and `1.34e-15` for inverse real FFT at 2,097,152 points.

```bash
build/alien -O2 --strict-types --caps none --lib-dir lib \
  --file bench/linalg_fft/edge_cases.aln --run main
```
