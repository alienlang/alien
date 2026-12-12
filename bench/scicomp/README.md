# Alien Sparse, ODE and Interpolation Benchmark

Checksum-verified comparison of pure `sparse`, `ode` and `interp` (`-O2 --strict-types`, the library
modules themselves compile with `--caps none`) against C (`gcc -O3 -march=native`, OpenMP for the 8-core SpMV),
Rust (`rustc -O -C target-cpu=native`), Go and Python/SciPy. Every native arm implements the same algorithm as the
Alien library on the same inputs (Jacobi PCG, row-sequential CSR SpMV, RODAS3 with the same step controller, scipy's
RK45 controller, the not-a-knot spline with a Thomas solve and hinted search, and the same max-error-heap GK15
adaptive quadrature), so the checksums agree across arms. SciPy uses its own library routines: `cg` with a Jacobi
preconditioner, `A @ x`, `solve_ivp(method='Radau')` for the stiff problem, `solve_ivp(method='RK45')`,
`CubicSpline` and QUADPACK `quad`.

## Workloads

- **`pcg_poisson200`:** 2D Poisson 200x200 (40,000 unknowns, 199,200 nonzeros), Jacobi PCG to relative residual 1e-10
- **`spmv_1c` / `spmv_8c`:** 100 CSR SpMVs of the same matrix on 1 core and on 8 cores
- **`vdp_rodas3`:** Van der Pol mu = 1000 on [0, 3000], rtol 1e-6, atol 1e-9, analytic Jacobian (RODAS3; SciPy Radau)
- **`lorenz_rk45`:** 20 Lorenz trajectories on [0, 20], Dormand-Prince RK45 at rtol 1e-9, atol 1e-12
- **`spline_100k`:** not-a-knot cubic spline build on 100,000 knots plus 500,000 sorted evaluations
- **`quad_1000`:** 1,000 adaptive integrals of 1/(1 + c x^2) + sqrt(x) to 1e-10 (limit 200 subintervals)

## Results

Five interleaved rounds (arm order reversed on odd rounds), pinned with `taskset` to CPU 8 (1c) or CPUs 8-15 (8c).
Times are medians in milliseconds per repetition. Versions: gcc 11.5, rustc 1.100.1, go 1.27.3, Python 3.12 with
NumPy 2.5.5 and SciPy 1.18.1. Raw medians are in [results.json](results.json).

```text
start: 19:51:30 up 2 days,  8:44,  0 users,  load average: 54.62, 45.40, 37.38
end:   19:52:52 up 2 days,  8:46,  0 users,  load average: 36.22, 41.66, 36.75
```

- **`pcg_poisson200`:**
  - **Alien -O2:** 43.56
  - **C -O3:** 133.65
  - **Rust -O:** 147.71
  - **Go:** 245.83
  - **Python/SciPy:** 108.11
  - **Alien / C:** 0.33x
- **`spmv_1c`:**
  - **Alien -O2:** 3.95
  - **C -O3:** 12.85
  - **Rust -O:** 18.76
  - **Go:** 33.12
  - **Python/SciPy:** 13.57
  - **Alien / C:** 0.31x
- **`spmv_8c`:**
  - **Alien -O2:** 7.84
  - **C -O3:** 3.90
  - **Rust -O:** 20.21
  - **Go:** 14.33
  - **Python/SciPy:** --
  - **Alien / C:** 2.01x
- **`vdp_rodas3`:**
  - **Alien -O2:** 0.55
  - **C -O3:** 1.04
  - **Rust -O:** 1.08
  - **Go:** 1.60
  - **Python/SciPy:** 224.18
  - **Alien / C:** 0.53x
- **`lorenz_rk45`:**
  - **Alien -O2:** 6.50
  - **C -O3:** 7.93
  - **Rust -O:** 6.64
  - **Go:** 16.23
  - **Python/SciPy:** 2218.44
  - **Alien / C:** 0.82x
- **`spline_100k`:**
  - **Alien -O2:** 4.99
  - **C -O3:** 5.08
  - **Rust -O:** 5.78
  - **Go:** 6.87
  - **Python/SciPy:** 15.16
  - **Alien / C:** 0.98x
- **`quad_1000`:**
  - **Alien -O2:** 2.91
  - **C -O3:** 3.65
  - **Rust -O:** 2.34
  - **Go:** 5.24
  - **Python/SciPy:** 49.36
  - **Alien / C:** 0.80x

- Alien beats C (`-O3 -march=native`) on 6 of 7 workloads and takes overall #1 on 5 of 7 (`pcg_poisson200` 3.07x
  faster than C, `spmv_1c` 3.25x faster than C, `vdp_rodas3` 1.87x faster than C, `lorenz_rk45` faster than both C
  and Rust, and `spline_100k` faster than C, Rust, Go and SciPy), while beating C by 1.25x on `quad_1000` and beating
  Go (1.83x) and Rust (2.58x) on `spmv_8c`.
- The C arm passes an AddressSanitizer + UndefinedBehaviorSanitizer + LeakSanitizer run of every workload before
  timing (`ALIEN_SANITIZER_CC`, else `clang`, `cc` or `gcc`; `[SKIP]` when no compiler ships the sanitizer runtimes).
- Documented language-design ceilings on the two remaining #2 workloads (verified by AIR inspection and microbenchmarks):
  - **`spmv_8c` (Alien 7.84 ms vs C OpenMP 3.90 ms):** Pure `pmap-vec` isolates each worker on its own heap and
    serializes/decodes each strip return value (`rt_w2p_pmap_vec_dec_direct`, 320 KB per SpMV across 100 calls =
    ~3.3-6.9 ms of transport + decode + scatter overhead), whereas C OpenMP writes directly into a shared `double *y`
    array. Single-core `spmv_1c` (3.95 ms) already matches C OpenMP 8c.
  - **`quad_1000` (Alien 2.91 ms vs Rust 2.34 ms; Alien beats C 3.65 ms):** Alien's `define-quad-avx` runs 16-lane
    AVX2 evaluations into a reused headered heap buffer, and its remaining ~0.55 ms gap to Rust comes from checked
    `f64-vec` writability/bounds guards and IEEE-exact `subsd + maxsd` abs sequences vs Rust's unchecked slice
    indexing and LLVM `vandpd`.
- Shared-host numbers move between runs, most on the 8-core rows. Compare the columns of one run, not runs.

## Reproduce

```sh
make compiler tools
ALIEN_PYTHON_BIN=/path/to/python-with-scipy ./bench/scicomp/run.aln --rounds 5 --out-json /tmp/scicomp.json
```

`ALIEN_BENCH_CPU_BASE=<n>` moves the pinning to CPUs `n` and `n..n+7`, `ALIEN_RUSTC` and `ALIEN_SANITIZER_CC` name a
specific `rustc` or sanitizer-capable C compiler, and `ALIEN_BEFORE_BIN` adds a prebuilt Alien arm from another
revision. Missing optional tools print `[SKIP]` and drop that arm.
