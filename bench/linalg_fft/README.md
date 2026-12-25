# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `num.fft` and `num.linalg` on x86-64. The Alien arm uses `-O2 --strict-types`
with the native compiler; library tests separately enforce `--caps none`, while the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js, and NumPy arms are unchanged.

## Results

[In-process wall times](results.json) over seven interleaved rounds on CPU 152 (1c) and CPUs 152-159 (8c) at [`9b2f1c72fc`](https://github.com/alienlang/alien/commit/9b2f1c72fc5c564caf5618ca47433078e686325a) (symmetric `PR_SET_THP_DISABLE=0`, 1m load `43.54` to `44.64`; GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.14.11 / NumPy 2.5.5). The `clang 23.1.3` C ASan+UBSan+LSan check passed (`c_sanitizers: true`).

- Alien leads the best available C, Rust, or Go arm on all 11 matched workloads (**3.633x** geometric mean, up from `2.484x`).
- Against NumPy 2.5.5, Alien leads cleanly on **7 of 11** matched workloads (**1.416x** geometric mean across all 11, up from `5/11` and `0.957x`), with two genuine flips (`rfft_1m` at `2.13x` new / `2.26x` prior NumPy, and `lu_solve_256` at `1.14x` new / `1.15x` prior NumPy). On `gemm_256_8c` (`0.242` vs NumPy `0.250 ms`, `+3.4%`), Alien edges the co-run median (giving `8/11` raw medians in `stdlib_summary.json`) but remains slower than NumPy's prior `0.208 ms` capture, so `gemm_256_8c` is classified as **Active WIP / parity** alongside `gemm_256_1c`, `gemm_512_1c`, and `gemm_512_8c` against OpenBLAS.
- Rival cross-capture shifts `> 10%` slower than the prior run: `Go gemm_256_8c (1.50x)`, `Go gemm_512_8c (1.37x)`, `Go lu_solve_256 (1.29x)`, `NumPy gemm_256_8c & gemm_512_8c (1.20x)`, `Rust gemm_256_8c & qr_256 (1.11x)`, and `Node qr_256 (1.10x)`.
- The eight-core 2D FFT (`1.788 ms`, down from `3.474 ms`) has no matched rival measurement and does not count toward either comparison.

- **`chol_256`** (lowest median):
  - Alien: 0.359 ms
  - C: 1.181 ms
  - Go: 1.830 ms
  - Node: 3.490 ms
  - NumPy: 0.834 ms
  - Rust: 1.583 ms
- **`fft2_512`** (lowest median):
  - Alien: 2.649 ms
  - C: 8.834 ms
  - Go: 16.312 ms
  - Node: 19.774 ms
  - NumPy: 4.497 ms
  - Rust: 8.186 ms
- **`fft2_512_8c`** (no matched rival):
  - Alien: 1.788 ms
- **`fft_1m`** (lowest median):
  - Alien: 14.874 ms
  - C: 82.109 ms
  - Go: 71.198 ms
  - Node: 84.076 ms
  - NumPy: 26.019 ms
  - Rust: 73.962 ms
- **`fft_64k`** (lowest median):
  - Alien: 0.619 ms
  - C: 1.942 ms
  - Go: 2.080 ms
  - Node: 2.764 ms
  - NumPy: 1.247 ms
  - Rust: 1.831 ms
- **`gemm_256_1c`** (Active WIP vs NumPy; `#1` vs C/Rust/Go):
  - Alien: 0.696 ms
  - C: 4.065 ms
  - Go: 8.362 ms
  - Node: 20.655 ms
  - NumPy: 0.644 ms
  - Rust: 7.049 ms
- **`gemm_256_8c`** (Active WIP / parity vs NumPy; `#1` vs C/Rust/Go):
  - Alien: 0.242 ms
  - C: 0.779 ms
  - Go: 1.856 ms
  - NumPy: 0.250 ms
  - Rust: 1.280 ms
- **`gemm_512_1c`** (Active WIP vs NumPy; `#1` vs C/Rust/Go):
  - Alien: 5.186 ms
  - C: 34.037 ms
  - Go: 66.181 ms
  - Node: 155.558 ms
  - NumPy: 5.068 ms
  - Rust: 57.349 ms
- **`gemm_512_8c`** (Active WIP vs NumPy; `#1` vs C/Rust/Go):
  - Alien: 1.873 ms
  - C: 4.750 ms
  - Go: 11.172 ms
  - NumPy: 1.541 ms
  - Rust: 7.758 ms
- **`lu_solve_256`** (lowest median):
  - Alien: 0.483 ms
  - C: 1.010 ms
  - Go: 4.315 ms
  - Node: 9.628 ms
  - NumPy: 0.553 ms
  - Rust: 1.495 ms
- **`qr_256`** (lowest median):
  - Alien: 2.197 ms
  - C: 8.014 ms
  - Go: 16.731 ms
  - Node: 28.689 ms
  - NumPy: 3.856 ms
  - Rust: 11.242 ms
- **`rfft_1m`** (lowest median):
  - Alien: 6.461 ms
  - C: 29.081 ms
  - Go: 27.980 ms
  - Node: 35.500 ms
  - NumPy: 13.772 ms
  - Rust: 27.355 ms
