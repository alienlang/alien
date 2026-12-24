# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `num.fft` and `num.linalg` on x86-64. The Alien arm uses `-O2 --strict-types`
with the native compiler; library tests separately enforce `--caps none`, while the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js, and NumPy arms are unchanged.

## Results

[In-process wall times](results.json) over seven rounds on CPU 40 or CPUs 40-47. The C sanitizer check passed. The results file records compiler versions and host load.

- Alien leads the best available C, Rust or Go arm on all 11 matched workloads (2.484x geometric mean).
- Against NumPy 2.5.5, Alien leads on five of 11 workloads (0.957x geometric mean). Real FFT, the four matrix multiplies and LU solve remain **Active WIP (optimization in progress)**.
- The eight-core 2D FFT has no rival measurement and does not count toward either comparison.

- **`chol_256`** (lowest median):
  - Alien: 0.428 ms
  - C: 1.168 ms
  - Go: 1.850 ms
  - Node: 3.274 ms
  - NumPy: 0.810 ms
  - Rust: 1.549 ms
- **`fft2_512`** (lowest median):
  - Alien: 3.187 ms
  - C: 8.639 ms
  - Go: 15.806 ms
  - Node: 19.615 ms
  - NumPy: 4.694 ms
  - Rust: 7.972 ms
- **`fft2_512_8c`** (no matched rival):
  - Alien: 3.474 ms
- **`fft_1m`** (lowest median):
  - Alien: 17.594 ms
  - C: 77.376 ms
  - Go: 71.299 ms
  - Node: 82.333 ms
  - NumPy: 30.105 ms
  - Rust: 68.257 ms
- **`fft_64k`** (lowest median):
  - Alien: 0.941 ms
  - C: 1.874 ms
  - Go: 2.030 ms
  - Node: 2.523 ms
  - NumPy: 1.159 ms
  - Rust: 1.791 ms
- **`gemm_256_1c`** (Active WIP vs NumPy):
  - Alien: 0.989 ms
  - C: 4.019 ms
  - Go: 7.668 ms
  - Node: 19.923 ms
  - NumPy: 0.596 ms
  - Rust: 6.827 ms
- **`gemm_256_8c`** (Active WIP vs NumPy):
  - Alien: 0.494 ms
  - C: 0.775 ms
  - Go: 1.237 ms
  - NumPy: 0.208 ms
  - Rust: 1.156 ms
- **`gemm_512_1c`** (Active WIP vs NumPy):
  - Alien: 7.092 ms
  - C: 33.954 ms
  - Go: 61.739 ms
  - Node: 152.541 ms
  - NumPy: 4.944 ms
  - Rust: 55.415 ms
- **`gemm_512_8c`** (Active WIP vs NumPy):
  - Alien: 1.976 ms
  - C: 4.529 ms
  - Go: 8.142 ms
  - NumPy: 1.282 ms
  - Rust: 7.210 ms
- **`lu_solve_256`** (Active WIP vs NumPy):
  - Alien: 0.575 ms
  - C: 0.994 ms
  - Go: 3.341 ms
  - Node: 9.526 ms
  - NumPy: 0.554 ms
  - Rust: 1.456 ms
- **`qr_256`** (lowest median):
  - Alien: 3.088 ms
  - C: 7.798 ms
  - Go: 18.312 ms
  - Node: 26.030 ms
  - NumPy: 3.661 ms
  - Rust: 10.136 ms
- **`rfft_1m`** (Active WIP vs NumPy):
  - Alien: 18.348 ms
  - C: 29.559 ms
  - Go: 27.437 ms
  - Node: 33.957 ms
  - NumPy: 14.609 ms
  - Rust: 26.454 ms
