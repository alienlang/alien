# Alien FFT & Dense Linear Algebra 6-Language Benchmark (`bench/linalg_fft/`)

Reproducible, checksum-verified cross-language benchmark comparing pure `--caps none --strict-types`
`exp.fft` and `exp.linalg` (`Alien -O2`, AVX2+FMA3) against clean idiomatic **C (`gcc -O3 -mavx2 -mfma`)**,
**Rust (`rustc -O -C target-feature=+avx2,+fma`)**, **Go (`go build`)**, **Node.js (`Float64Array`)**,
and **NumPy (`OpenBLAS` / `pocketfft`)**.

## Workloads

- **1D Complex FFT**: `fft_64k` (`N = 65,536`), `fft_1m` (`N = 1,048,576`)
- **1D Real FFT**: `rfft_1m` (`N = 1,048,576`)
- **2D Complex FFT**: `fft2_512` (`512 x 512`, 1c, cache-blocked transpose in C/Rust/Alien) and `fft2_512_8c` (Alien 8c `pmap-vec`)
- **Dense GEMM**: `gemm_256_1c`, `gemm_256_8c`, `gemm_512_1c`, `gemm_512_8c`
- **Dense Solvers & Decompositions**: `lu_solve_256`, `chol_256`, `qr_256`

## Latest Results (7 Interleaved Rounds, Pinned Cores)

| Workload | Alien -O2 (ms) | C -O3 AVX2 (ms) | Rust -O AVX2 (ms) | Go (ms) | Node (ms) | NumPy (ms) |
|---|---:|---:|---:|---:|---:|---:|
| `fft_64k` | 2.63 | 1.76 | 1.83 | 1.97 | 2.54 | 1.17 |
| `fft_1m` | 88.83 | 80.10 | 79.14 | 87.19 | 89.05 | 27.50 |
| `rfft_1m` | 53.38 | 27.77 | 26.99 | 28.60 | 34.68 | 13.04 |
| `fft2_512` | 16.94 | 7.87 | 8.18 | 16.24 | 20.83 | 4.37 |
| `fft2_512_8c` | 6.43 | -- | -- | -- | -- | -- |
| `gemm_256_1c` | 3.15 | 4.07 | 6.90 | 7.69 | 20.20 | 0.60 |
| `gemm_256_8c` | 1.40 | 1.28 | 2.00 | 2.17 | -- | 6.00 |
| `gemm_512_1c` | 22.61 | 34.35 | 56.10 | 62.04 | 154.95 | 4.96 |
| `gemm_512_8c` | 7.17 | 4.59 | 7.89 | 10.86 | -- | 1.30 |
| `lu_solve_256` | 3.20 | 1.08 | 1.47 | 3.38 | 7.49 | 0.56 |
| `chol_256` | 1.82 | 1.17 | 1.62 | 1.85 | 3.26 | 0.80 |
| `qr_256` | 8.16 | 7.84 | 10.08 | 18.43 | 28.33 | 3.68 |

**Summary of wins & remaining gaps (apples-to-apples AVX2+FMA3):**
- **Alien beats C `-O3 -mavx2 -mfma`, Rust AVX2, Go, and Node** on single-core GEMM (`gemm_256_1c` 1.29x vs C, `gemm_512_1c` 1.52x vs C).
- **Alien beats Rust AVX2 and Go** on `gemm_256_8c`, `gemm_512_8c`, and `qr_256` (within 4% of C AVX2 on `qr_256`), and beats Go and Node on `lu_solve_256` and `chol_256`.
- **Remaining gaps vs C/Rust AVX2**: `fft2_512` 1c (2.15x slower than blocked C AVX2; 8c `fft2_512_8c` at 6.43 ms beats 1c C), `rfft_1m` (1.92x vs C, 1.54x vs Node), `lu_solve_256` (2.96x vs C), `chol_256` (1.56x vs C), `fft_64k` (1.49x vs C), and `gemm_512_8c` (1.56x vs C).

## Reproduction

```bash
PATH="$PWD/build:$PATH" ./bench/linalg_fft/run_bench.aln --rounds 7 --out-json bench/linalg_fft/results.json
```

Pass `ALIEN_PYTHON_BIN=/path/to/python3` if your NumPy-enabled Python interpreter is not the default `python3` on `PATH`.
Each round interleaves all available arms (reversing arm order on odd rounds), pins 1-core workloads with
`taskset -c 0` (`OPENBLAS_NUM_THREADS=1`) and 8-core workloads with `taskset -c 0-7` (`OPENBLAS_NUM_THREADS=8`),
records host `uptime`, and asserts every arm's output checksum matches Alien within `1e-5` relative error
and every residual is `< 1e-9`.
