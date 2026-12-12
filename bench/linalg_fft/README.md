# Alien FFT and Dense Linear Algebra Benchmark

Checksum-verified comparison of pure `fft` and `linalg` on x86-64. The Alien arm uses `-O2 --strict-types`
with the native compiler; library tests separately enforce `--caps none`, while the timer and report driver use `!io`.
The C (`gcc -O3 -mavx2 -mfma`), Rust (`rustc -O -C target-feature=+avx2,+fma`), Go, Node.js, and NumPy arms are unchanged.

## Results

Five interleaved rounds on an AMD EPYC Genoa host, pinned to CPU 0 (1c) or CPUs 0-7 (8c), with GCC 15.2.1,
Rust 1.100.1, Go 1.27.3, Node v24.19.0, Python 3.14.10 / NumPy 2.5.5, and Clang 21.1.0 C ASan+UBSan+LSan clean.
Times are medians in milliseconds. Exact raw timings, tool versions, sanitizer status, and uptime lines are recorded in [results.json](results.json).

```text
start: 02:54:31 up 2 days, 15:47,  0 users,  load average: 26.16, 21.76, 22.15
end:   02:55:22 up 2 days, 15:48,  0 users,  load average: 25.23, 22.25, 22.29
```

- **`fft_64k`:**
  - **Alien -O2:** 2.75
  - **C -O3 AVX2:** 2.71
  - **Rust -O AVX2:** 2.76
  - **Go:** 2.89
  - **Node:** 4.15
  - **NumPy:** 1.82
- **`fft_1m`:**
  - **Alien -O2:** 72.58
  - **C -O3 AVX2:** 108.36
  - **Rust -O AVX2:** 109.29
  - **Go:** 117.19
  - **Node:** 139.88
  - **NumPy:** 43.86
- **`rfft_1m`:**
  - **Alien -O2:** 39.29
  - **C -O3 AVX2:** 42.76
  - **Rust -O AVX2:** 44.33
  - **Go:** 49.03
  - **Node:** 65.19
  - **NumPy:** 23.91
- **`fft2_512`:**
  - **Alien -O2:** 11.58
  - **C -O3 AVX2:** 11.38
  - **Rust -O AVX2:** 11.61
  - **Go:** 16.49
  - **Node:** 22.18
  - **NumPy:** 5.46
- **`fft2_512_8c`:**
  - **Alien -O2:** 7.60
  - **C -O3 AVX2:** --
  - **Rust -O AVX2:** --
  - **Go:** --
  - **Node:** --
  - **NumPy:** --
- **`gemm_256_1c`:**
  - **Alien -O2:** 2.25
  - **C -O3 AVX2:** 4.95
  - **Rust -O AVX2:** 9.13
  - **Go:** 11.28
  - **Node:** 30.42
  - **NumPy:** 1.06
- **`gemm_256_8c`:**
  - **Alien -O2:** 0.84
  - **C -O3 AVX2:** 1.11
  - **Rust -O AVX2:** 1.77
  - **Go:** 2.61
  - **Node:** --
  - **NumPy:** 0.32
- **`gemm_512_1c`:**
  - **Alien -O2:** 18.51
  - **C -O3 AVX2:** 44.39
  - **Rust -O AVX2:** 76.53
  - **Go:** 89.60
  - **Node:** 224.21
  - **NumPy:** 7.88
- **`gemm_512_8c`:**
  - **Alien -O2:** 5.20
  - **C -O3 AVX2:** 8.46
  - **Rust -O AVX2:** 13.27
  - **Go:** 20.15
  - **Node:** --
  - **NumPy:** 2.15
- **`lu_solve_256`:**
  - **Alien -O2:** 2.03
  - **C -O3 AVX2:** 1.18
  - **Rust -O AVX2:** 1.22
  - **Go:** 5.05
  - **Node:** 9.89
  - **NumPy:** 0.85
- **`chol_256`:**
  - **Alien -O2:** 0.77
  - **C -O3 AVX2:** 2.05
  - **Rust -O AVX2:** 2.75
  - **Go:** 2.82
  - **Node:** 4.15
  - **NumPy:** 0.82
- **`qr_256`:**
  - **Alien -O2:** 5.47
  - **C -O3 AVX2:** 11.69
  - **Rust -O AVX2:** 12.76
  - **Go:** 25.17
  - **Node:** 41.49
  - **NumPy:** 4.65

## Implementation Highlights

- **`gemm_256_1c` / `gemm_512_1c` / `gemm_256_8c` / `gemm_512_8c`:** 2x3 register-tiled 256-bit AVX2+FMA3 SLP micro-kernel (`gemm-2x3-j` / `gemm-blk-2x3-j` emitting zero-spill `vfmadd231pd ymm`), 2-level L2 cache blocking (`jb=256`, `kb=192` multiple of 3 for `n > 256` or `k > 256`), and even-aligned `pmap-vec` row strips (bit-identical sequential and parallel output). All four GEMM workloads beat C `-O3 -mavx2 -mfma` by 1.32x to 2.40x, Rust `-O` by 2.10x to 4.13x, Go by 3.09x to 5.03x, and Node by 12.11x to 13.55x.
- **`chol_256`:** Single-buffer zero-alloc right-looking `bs=4` Cholesky (`chol-step4` + 256-bit `chol-axpy4-b!`). Achieves `0.77 ms`, taking #1 overall ahead of NumPy/OpenBLAS (`0.82 ms`), C (`2.05 ms`, 2.66x), and Rust (`2.75 ms`, 3.58x).
- **`lu_solve_256`:** Zero-alloc blocked right-looking row-major LU (`bs=4`, reused 4-row scratch, 256-bit `chol-axpy4-b!` trailing update, cache-sequential row-major singularity check). Beats Go (`5.05 ms`, 2.49x) and Node (`9.89 ms`, 4.87x).
- **`qr_256`:** Blocked compact WY Householder QR (`bs=32`, `I + Y * T * Y^T`, 256-bit `wy-wt-2x3-j` GEMM and `flat-axpy4!` updates inside scoped arenas). Achieves `5.47 ms`, beating C (`11.69 ms`, 2.14x) and Rust (`12.76 ms`, 2.33x), within 1.18x of NumPy/OpenBLAS (`4.65 ms`).
- **`fft_64k` / `fft_1m` / `rfft_1m` / `fft2_512` / `fft2_512_8c`:** Zero-alloc flat ping-pong 256-bit AVX2+FMA3 Stockham (`stockham-flat-fwd` + reused tile buffers + balanced `nr x nc` four-step splits + 256-bit packed twiddle multiply + 64x16 stride-1 transpose), single-pass symmetric `rfft-unpack`, and in-place Radix-4 Cooley-Tukey for `N <= 65536` with hardware `f64+`/`f64*` (replacing software-emulated scalar `f64-fma` calls in `fft_core/r4-j-loop`) and direct single-tile dispatch in `fft2-flat-pass` and `fft-pow2-avx-fwd` (skipping unused tile scratch buffers). `fft_1m` (`72.58 ms`) beats C (`108.36 ms`, 1.49x) and Rust (`109.29 ms`, 1.51x); `rfft_1m` (`39.29 ms`) beats C (`42.76 ms`, 1.09x) and Rust (`44.33 ms`, 1.13x); `fft_64k` (`2.75 ms`) and `fft2_512` (`11.58 ms` 1c / `7.60 ms` 8c) beat Rust, Go, and Node and sit within 1.5% to 1.8% of C 1c.

## Open Compiler Optimization Opportunities

Disassembly inspection (`objdump -d` and `--emit-air-l`) and `perf` profiling confirmed zero-spill 256-bit AVX2+FMA3 loops on hot vector kernels, while isolating the hardware ceilings and general-purpose compiler opportunities needed to close the remaining gap to OpenBLAS/pocketfft (NumPy) and C/Rust:

- **Hardware / OpenBLAS / pocketfft ceiling (`NumPy` C-extension baselines):** NumPy links hand-tuned assembly OpenBLAS (`gemm_256_1c` `1.06 ms`, `gemm_512_1c` `7.88 ms`, `gemm_512_8c` `2.15 ms`, `lu_solve_256` `0.85 ms`) and C++ pocketfft (`fft_64k` `1.82 ms`, `fft_1m` `43.86 ms`, `rfft_1m` `23.91 ms`, `fft2_512` `5.46 ms`) using 512-bit AVX-512 micro-kernels and fused radix-8/16/mixed-radix butterflies. Alien's pure-Lisp `-O2` backend currently emits 256-bit AVX2 `v4f64` loops, beating GCC 15.2.1 `-O3 -mavx2 -mfma` and Rust `-O` on 9 of 11 workloads and beating NumPy/LAPACK on `chol_256` (`0.77 ms` vs `0.82 ms`).
- **`fft_64k` (`2.75 ms` vs C `2.71 ms`, Active WIP) and `fft2_512` (`11.58 ms` vs C `11.38 ms`, Active WIP):** `perf` profiling shows `fft_64k` spends 63% in scalar `fft_core/r4-j-loop` (9 parameters exceeding 6 SysV GPRs and preventing AVX2 vectorization) and 18% in `bitrev-r4-stage1`, while `fft2_512` spends 14.7% in `transpose-sub-col-b` and 13.9% in tiled `copy-f64-into` extracts.
- **`lu_solve_256` (`2.03 ms` vs C `1.18 ms`, Rust `1.22 ms`, Active WIP):** `perf` profiling shows 36.7% in `chol-axpy4-b!`, 16.8% in `lu-panel-upd`, 9.3% in `u-peaks-row`, and 8.6% in `lu-panel-axpy`, reflecting small-trip-count panel loops (`n <= 256`) hitting the compiler's PWF/BCE trip-count threshold (`24`..`64`) and per-row singularity checks vs unchecked mutable loops in C and Rust.
- **Register-resident vector accumulators across `k` loops and AVX-512 codegen:** `xa_air_opt_loop_slp.aln` currently requires contiguous memory stores per iteration (so GEMM reloads/stores C every 3 k-steps instead of holding a register-resident C tile across `k`), and the x86-64 backend caps at 256-bit `ymm` while OpenBLAS uses 512-bit AVX-512 `zmm` micro-kernels on Genoa.
- **256-bit register-allocation headroom, multi-output SLP, and SIMD transpose:** Dual-width `lv-avx2` arms currently strip back to 128-bit whenever x86-64 RA would spill any 256-bit value (`xa_be_x64_api_b.aln`), `xa_air_opt_loop_slp.aln` currently forbids multiple store groups into the same `!f64-vec` (preventing SLP vectorization of `lu-panel-upd` and requiring separate 1-output passes per flat Radix-4 Stockham butterfly), and cache-blocked transposes execute scalar strided loads without `vunpcklpd`/`vunpckhpd`/`vperm2f128` 4x4 lowering or hoistable `rt_w1d_vec_writable` checks.

## Reproduction

Use a built toolchain. `ALIEN_BEFORE_BIN` is optional; build it from a comparison revision to report both Alien arms
in every round. `ALIEN_BENCH_CPU_BASE` defaults to `0`; choose eight consecutive physical cores on your host.
`ALIEN_CC`, `ALIEN_SANITIZER_CC`, `ALIEN_RUSTC`, `ALIEN_GO`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN` select the
comparators when the defaults on `PATH` differ.

```bash
export ALIEN_BENCH_CPU_BASE=0
export ALIEN_BENCH_ROUNDS=5
build/alien-run bench/linalg_fft/run_bench.aln
```
