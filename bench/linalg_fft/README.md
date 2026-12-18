# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `fft` and `linalg` on x86-64. The Alien arm uses `-O2 --strict-types`
with the native compiler; library tests separately enforce `--caps none`, while the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js, and NumPy arms are unchanged.

## Results

Seven interleaved rounds on an AMD EPYC Genoa host (`6a158603`), pinned to CPU 0 (1c) or CPUs 0-7 (8c), with GCC 11.5.0 `-O3 -mavx2 -mfma` (C sanitizers skipped in this snapshot), Rust 1.99.1 `-O`, Go 1.27.3, Node v24.19.0, and Python 3.9.25 / NumPy 2.0.2.
Times are medians in milliseconds. Exact median timings, tool versions, sanitizer status, and uptime lines are recorded in [results.json](results.json).

```text
start: 12:58:21 up 13 days, 19:02,  3 users,  load average: 12.59, 13.06, 15.79
end:   12:59:32 up 13 days, 19:03,  3 users,  load average: 10.16, 12.20, 15.29
```

- **`fft_64k` (`#1` overall, beats NumPy/C/Rust/Go/Node):**
  - **Alien -O2:** 1.86
  - **C -O3 AVX2:** 2.56
  - **Rust -O AVX2:** 2.73
  - **Go:** 2.93
  - **Node:** 4.09
  - **NumPy:** 1.92
- **`fft_1m` (`#1` overall, `1.20x` NumPy, `3.00x` C):**
  - **Alien -O2:** 35.03
  - **C -O3 AVX2:** 104.96
  - **Rust -O AVX2:** 110.08
  - **Go:** 118.11
  - **Node:** 140.33
  - **NumPy:** 42.05
- **`rfft_1m` (`#1` native `1.19x` C; Active WIP vs NumPy PocketFFT):**
  - **Alien -O2:** 32.80
  - **C -O3 AVX2:** 38.95
  - **Rust -O AVX2:** 42.19
  - **Go:** 45.95
  - **Node:** 62.03
  - **NumPy:** 24.06
- **`fft2_512` (`#1` overall, `1.03x` NumPy, `1.72x` C):**
  - **Alien -O2:** 5.26
  - **C -O3 AVX2:** 9.04
  - **Rust -O AVX2:** 11.58
  - **Go:** 16.82
  - **Node:** 22.74
  - **NumPy:** 5.42
- **`fft2_512_8c`:**
  - **Alien -O2:** 4.14
- **`gemm_256_1c` (`#1` native `3.09x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 1.73
  - **C -O3 AVX2:** 5.34
  - **Rust -O AVX2:** 9.21
  - **Go:** 12.28
  - **Node:** 32.58
  - **NumPy:** 0.99
- **`gemm_256_8c` (`#1` native `1.81x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 0.65
  - **C -O3 AVX2:** 1.19
  - **Rust -O AVX2:** 1.95
  - **Go:** 2.68
  - **NumPy:** 0.36
- **`gemm_512_1c` (`#1` native `3.79x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 12.58
  - **C -O3 AVX2:** 47.72
  - **Rust -O AVX2:** 76.18
  - **Go:** 98.64
  - **Node:** 241.69
  - **NumPy:** 7.86
- **`gemm_512_8c` (`#1` native `2.03x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 4.32
  - **C -O3 AVX2:** 8.78
  - **Rust -O AVX2:** 14.09
  - **Go:** 20.03
  - **NumPy:** 2.47
- **`lu_solve_256` (`#1` overall, `1.03x` NumPy, `1.69x` C):**
  - **Alien -O2:** 0.92
  - **C -O3 AVX2:** 1.56
  - **Rust -O AVX2:** 1.96
  - **Go:** 5.50
  - **Node:** 11.13
  - **NumPy:** 0.95
- **`chol_256` (`#1` overall, `1.49x` NumPy, `3.57x` C):**
  - **Alien -O2:** 0.59
  - **C -O3 AVX2:** 2.12
  - **Rust -O AVX2:** 2.60
  - **Go:** 2.96
  - **Node:** 4.43
  - **NumPy:** 0.89
- **`qr_256` (`#1` native `2.61x` C; `+0.3%` near-tie vs NumPy OpenBLAS):**
  - **Alien -O2:** 4.65
  - **C -O3 AVX2:** 12.13
  - **Rust -O AVX2:** 16.07
  - **Go:** 27.10
  - **Node:** 45.32
  - **NumPy:** 4.63
