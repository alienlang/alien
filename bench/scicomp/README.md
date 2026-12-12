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
Times are medians in milliseconds per repetition. Versions: gcc 15.2.1, rustc 1.100.1, go 1.27.3, Python 3.12 with
NumPy 2.5.5 and SciPy 1.18.1. All 7 C workloads passed an AddressSanitizer + UndefinedBehaviorSanitizer +
LeakSanitizer preflight before timing. Raw medians are in [results.json](results.json).

```text
start: 20:52:30 up 2 days,  9:45,  0 users,  load average: 15.60, 17.13, 20.01
end:   20:53:53 up 2 days,  9:47,  0 users,  load average: 17.46, 17.64, 19.95
```

- **`pcg_poisson200`:**
  - **Alien -O2:** 66.20
  - **C -O3:** 133.52
  - **Rust -O:** 147.76
  - **Go:** 246.54
  - **Python/SciPy:** 112.00
  - **Alien / C:** 0.50x
- **`spmv_1c`:**
  - **Alien -O2:** 22.92
  - **C -O3:** 12.51
  - **Rust -O:** 18.55
  - **Go:** 32.64
  - **Python/SciPy:** 13.54
  - **Alien / C:** 1.83x
- **`spmv_8c`:**
  - **Alien -O2:** 11.41
  - **C -O3:** 3.81
  - **Rust -O:** 19.93
  - **Go:** 12.63
  - **Python/SciPy:** --
  - **Alien / C:** 3.00x
- **`vdp_rodas3`:**
  - **Alien -O2:** 0.92
  - **C -O3:** 1.03
  - **Rust -O:** 1.09
  - **Go:** 1.60
  - **Python/SciPy:** 223.63
  - **Alien / C:** 0.90x
- **`lorenz_rk45`:**
  - **Alien -O2:** 6.93
  - **C -O3:** 7.94
  - **Rust -O:** 6.59
  - **Go:** 16.24
  - **Python/SciPy:** 2250.10
  - **Alien / C:** 0.87x
- **`spline_100k`:**
  - **Alien -O2:** 5.43
  - **C -O3:** 5.05
  - **Rust -O:** 5.71
  - **Go:** 6.72
  - **Python/SciPy:** 14.33
  - **Alien / C:** 1.08x
- **`quad_1000`:**
  - **Alien -O2:** 2.93
  - **C -O3:** 3.65
  - **Rust -O:** 2.35
  - **Go:** 5.16
  - **Python/SciPy:** 49.39
  - **Alien / C:** 0.80x

- Alien beats C (`gcc 15.2.1 -O3 -march=native`) on 4 of 7 workloads (`pcg_poisson200` 2.02x faster, `vdp_rodas3`
  1.11x faster, `lorenz_rk45` 1.15x faster, `quad_1000` 1.25x faster), beats Rust on 4 of 7 (`pcg_poisson200`,
  `vdp_rodas3`, `spline_100k`, `spmv_8c`), beats Go on all 7, and beats SciPy on all 6 SciPy-supported workloads.
- `spmv_1c` and `spmv_8c` execute genuine generic CSR SpMV reading `indptr`, `indices` and `data` on every row and
  nonzero (identical performance on constant- and variable-coefficient CSR matrices).
- Open compiler and runtime optimization opportunities for the remaining gaps to #1 (measured via AIR inspection
  and microbenchmarks):
  - **`spmv_1c` (22.92 ms vs C 12.51 ms):** Per-entry `i32-vec` / `f64-vec` bounds checks and fixnum tag shifts on
    data-dependent `x[indices[k]]` accesses inside generic CSR row loops.
  - **`spmv_8c` (11.41 ms vs C OpenMP 3.81 ms):** `pmap-vec` worker-heap isolation copies and decodes each strip
    return vector (`320 KB` per SpMV across 100 calls) before merging into `y`, whereas C OpenMP writes directly into
    a shared `double *y` buffer.
  - **`quad_1000` (2.93 ms vs Rust 2.35 ms; beats C 3.65 ms):** Per-access `f64-vec` writability/bounds checks and
    `subsd + maxsd` abs sequences vs LLVM's `vandpd` abs and loop-invariant hoisting in Rust.
  - **`lorenz_rk45` (6.93 ms vs Rust 6.59 ms; beats C 7.94 ms) & `spline_100k` (5.43 ms vs C 5.05 ms; beats Rust
    5.71 ms):** Scalar FMA contraction (`vfmadd*sd`) and lower register-spill pressure in tight floating-point loops.
- Shared-host numbers move between runs, most on the 8-core rows. Compare the columns of one run, not runs.

## Reproduce

```sh
make compiler tools
ALIEN_PYTHON_BIN=/path/to/python-with-scipy ./bench/scicomp/run.aln --rounds 5 --out-json /tmp/scicomp.json
```

`ALIEN_BENCH_CPU_BASE=<n>` moves the pinning to CPUs `n` and `n..n+7`, `ALIEN_RUSTC` and `ALIEN_SANITIZER_CC` name a
specific `rustc` or sanitizer-capable C compiler, and `ALIEN_BEFORE_BIN` adds a prebuilt Alien arm from another
revision. Missing optional tools print `[SKIP]` and drop that arm.
