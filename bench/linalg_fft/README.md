# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `num.fft` and `num.linalg` on x86-64. The Alien arm uses `-O2 --strict-types`
with the native compiler; library tests separately enforce `--caps none`, while the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js, and NumPy arms are unchanged.

## Results

Seven interleaved rounds on an AMD EPYC Genoa host (`f6dc9328`), pinned to CPU `88` (1c) or CPUs `88-95` (8c), with GCC 15.2.1 `-O3 -mavx2 -mfma`, Clang 21.1.0 C ASan+UBSan+LSan PASS, Rust 1.99.1 `-O`, Go 1.27.3, Node v24.19.0, and Python 3.12.15 / NumPy 2.5.5 (`2.41x` equal-suite geomean vs best native, `3.21x` vs Rust, `11/11 #1` over C/Rust/Go/Node).
Times are medians in milliseconds. Exact median timings, tool versions, sanitizer status, and uptime lines are recorded in [results.json](results.json).

```text
start: 02:23:21 up 15 days,  8:27,  4 users,  load average: 18.80, 18.65, 15.45
end:   02:24:23 up 15 days,  8:28,  4 users,  load average: 15.93, 17.79, 15.35
```

- **`fft_64k` (`#1` overall, `1.30x` NumPy, `2.06x` C):**
  - **Alien -O2:** 1.21
  - **C -O3 AVX2:** 2.50
  - **Rust -O AVX2:** 2.50
  - **Go:** 2.70
  - **Node:** 3.44
  - **NumPy:** 1.57
- **`fft_1m` (`#1` overall, `1.53x` NumPy, `3.54x` C):**
  - **Alien -O2:** 25.81
  - **C -O3 AVX2:** 91.41
  - **Rust -O AVX2:** 91.80
  - **Go:** 102.74
  - **Node:** 126.07
  - **NumPy:** 39.53
- **`rfft_1m` (`#1` native `1.29x` C; Active WIP vs NumPy PocketFFT):**
  - **Alien -O2:** 26.55
  - **C -O3 AVX2:** 34.30
  - **Rust -O AVX2:** 36.09
  - **Go:** 40.44
  - **Node:** 49.24
  - **NumPy:** 19.83
- **`fft2_512` (`#1` overall, `1.06x` NumPy, `2.24x` C):**
  - **Alien -O2:** 4.51
  - **C -O3 AVX2:** 10.10
  - **Rust -O AVX2:** 10.32
  - **Go:** 15.31
  - **Node:** 21.21
  - **NumPy:** 4.76
- **`fft2_512_8c`:**
  - **Alien -O2:** 4.56
- **`gemm_256_1c` (`#1` native `3.33x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 1.37
  - **C -O3 AVX2:** 4.57
  - **Rust -O AVX2:** 8.00
  - **Go:** 10.03
  - **Node:** 26.87
  - **NumPy:** 0.95
- **`gemm_256_8c` (`#1` native `1.77x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 0.65
  - **C -O3 AVX2:** 1.15
  - **Rust -O AVX2:** 2.20
  - **Go:** 2.62
  - **NumPy:** 0.33
- **`gemm_512_1c` (`#1` native `4.57x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 9.17
  - **C -O3 AVX2:** 41.87
  - **Rust -O AVX2:** 64.60
  - **Go:** 81.38
  - **Node:** 197.37
  - **NumPy:** 7.44
- **`gemm_512_8c` (`#1` native `2.37x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 3.58
  - **C -O3 AVX2:** 8.49
  - **Rust -O AVX2:** 15.85
  - **Go:** 19.89
  - **NumPy:** 2.17
- **`lu_solve_256` (`#1` native `1.27x` C; Active WIP vs NumPy OpenBLAS):**
  - **Alien -O2:** 0.83
  - **C -O3 AVX2:** 1.06
  - **Rust -O AVX2:** 1.58
  - **Go:** 4.27
  - **Node:** 9.17
  - **NumPy:** 0.78
- **`chol_256` (`#1` overall, `1.34x` NumPy, `3.24x` C):**
  - **Alien -O2:** 0.60
  - **C -O3 AVX2:** 1.95
  - **Rust -O AVX2:** 2.41
  - **Go:** 2.58
  - **Node:** 3.67
  - **NumPy:** 0.81
- **`qr_256` (`#1` overall, `1.13x` NumPy, `2.84x` C):**
  - **Alien -O2:** 3.92
  - **C -O3 AVX2:** 11.14
  - **Rust -O AVX2:** 13.64
  - **Go:** 22.30
  - **Node:** 36.90
  - **NumPy:** 4.44
