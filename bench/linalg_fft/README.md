# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `fft` and `linalg` on x86-64. The Alien arm uses `-O2 --strict-types`
with the native compiler; library tests separately enforce `--caps none`, while the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js, and NumPy arms are unchanged.

## Results

Seven interleaved rounds on an AMD EPYC Genoa host (`b8b8ec4549`), pinned to CPU 0 (1c) or CPUs 0-7 (8c), with GCC 11.5.0 `-O3 -mavx2 -mfma` (C sanitizers skipped in this snapshot), Rust 1.100.1 `-O`, Go 1.27.3, Node v24.19.0, and Python 3.9.25 / NumPy 2.0.2.
Times are medians in milliseconds. Exact median timings, tool versions, sanitizer status, and uptime lines are recorded in [results.json](results.json).

```text
start: 08:44:23 up 8 days, 21:37,  0 users,  load average: 3.73, 3.90, 3.68
end:   08:45:29 up 8 days, 21:38,  0 users,  load average: 6.38, 4.54, 3.91
```

- **`fft_64k` (`#1` overall, beats NumPy/C/Rust/Go/Node):**
  - **Alien -O2:** 1.64
  - **C -O3 AVX2:** 2.41
  - **Rust -O AVX2:** 2.62
  - **Go:** 2.79
  - **Node:** 3.68
  - **NumPy:** 1.67
- **`fft_1m` (`#1` overall, `1.28x` NumPy, `3.47x` C):**
  - **Alien -O2:** 28.09
  - **C -O3 AVX2:** 97.40
  - **Rust -O AVX2:** 102.54
  - **Go:** 110.41
  - **Node:** 131.37
  - **NumPy:** 36.07
- **`rfft_1m` (`#1` native `1.44x` C; Active WIP vs NumPy PocketFFT):**
  - **Alien -O2:** 26.21
  - **C -O3 AVX2:** 37.66
  - **Rust -O AVX2:** 40.22
  - **Go:** 45.52
  - **Node:** 57.38
  - **NumPy:** 20.40
- **`fft2_512` (`#1` overall, `1.11x` NumPy, `1.96x` C):**
  - **Alien -O2:** 4.57
  - **C -O3 AVX2:** 8.95
  - **Rust -O AVX2:** 11.10
  - **Go:** 16.24
  - **Node:** 22.62
  - **NumPy:** 5.06
- **`fft2_512_8c`:**
  - **Alien -O2:** 4.36
- **`gemm_256_1c` (`#1` native `2.49x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 2.07
  - **C -O3 AVX2:** 5.16
  - **Rust -O AVX2:** 9.14
  - **Go:** 11.33
  - **Node:** 30.61
  - **NumPy:** 0.99
- **`gemm_256_8c` (`#1` native `1.75x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 0.66
  - **C -O3 AVX2:** 1.15
  - **Rust -O AVX2:** 1.73
  - **Go:** 2.66
  - **NumPy:** 0.34
- **`gemm_512_1c` (`#1` native `2.86x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 15.98
  - **C -O3 AVX2:** 45.65
  - **Rust -O AVX2:** 73.41
  - **Go:** 88.12
  - **Node:** 219.45
  - **NumPy:** 7.48
- **`gemm_512_8c` (`#1` native `1.87x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 4.60
  - **C -O3 AVX2:** 8.62
  - **Rust -O AVX2:** 13.02
  - **Go:** 20.27
  - **NumPy:** 2.31
- **`lu_solve_256` (`#1` overall, `1.09x` NumPy, `1.63x` C):**
  - **Alien -O2:** 0.84
  - **C -O3 AVX2:** 1.38
  - **Rust -O AVX2:** 1.23
  - **Go:** 4.81
  - **Node:** 10.22
  - **NumPy:** 0.92
- **`chol_256` (`#1` overall, `1.22x` NumPy, `2.99x` C):**
  - **Alien -O2:** 0.68
  - **C -O3 AVX2:** 2.04
  - **Rust -O AVX2:** 2.67
  - **Go:** 2.78
  - **Node:** 4.09
  - **NumPy:** 0.84
- **`qr_256` (`#1` native `2.50x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 4.67
  - **C -O3 AVX2:** 11.66
  - **Rust -O AVX2:** 12.70
  - **Go:** 24.66
  - **Node:** 40.88
  - **NumPy:** 4.38
