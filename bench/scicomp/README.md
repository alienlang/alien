# Alien Sparse, ODE and Interpolation Benchmark

Checksum-verified comparison of pure `num.sparse`, `num.ode` and `num.interp` (`-O2 --strict-types`, the library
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

Seven interleaved rounds (arm order reversed on odd rounds), pinned with `taskset` to CPU `152` (1c) or CPUs `152-159` (8c) on an AMD EPYC Genoa host (`c7dea52a`).
Times are medians in milliseconds per repetition. Versions: GCC 15.2.1 `-O3 -march=native`, `rustc 1.99.1 -O -C target-cpu=native`, Go 1.27.3, Python 3.12.15 / SciPy 1.18.1, Clang 21.1.0 C ASan+UBSan+LSan PASS on all 7 workloads (`6/7 #1`, `1.19x` [`1.194x`] equal-suite geomean vs best native / `1.28x` C / `1.66x` Rust / `2.42x` Go). Raw medians are in [results.json](results.json) (schema omits raw per-round sample arrays).

```text
start: 06:12:38 up 15 days, 12:16,  4 users,  load average: 10.73, 11.40, 12.05
end:   06:14:31 up 15 days, 12:18,  4 users,  load average: 10.69, 11.11, 11.86
```

- **`pcg_poisson200` (`#1` overall, `2.49x` C, `2.79x` Rust, `2.02x` SciPy):**
  - **Alien -O2:** **53.80**
  - **C -O3:** 134.19
  - **Rust -O:** 149.99
  - **Go:** 242.94
  - **Python/SciPy:** 108.77
- **`spline_100k` (`#1` overall, `1.59x` C, `1.77x` Rust):**
  - **Alien -O2:** **3.21**
  - **C -O3:** 5.10
  - **Rust -O:** 5.68
  - **Go:** 6.93
  - **Python/SciPy:** 14.21
- **`vdp_rodas3` (`#1` overall, `1.09x` C, `1.15x` Rust):**
  - **Alien -O2:** **0.95**
  - **C -O3:** 1.04
  - **Rust -O:** 1.09
  - **Go:** 1.62
  - **Python/SciPy:** 218.12
- **`quad_1000` (`#1` overall, `1.18x` Rust, `1.62x` C):**
  - **Alien -O2:** **2.28**
  - **C -O3:** 3.69
  - **Rust -O:** 2.69
  - **Go:** 5.01
  - **Python/SciPy:** 45.09
- **`lorenz_rk45` (`#1` overall, `1.24x` Rust, `1.45x` C):**
  - **Alien -O2:** **5.46**
  - **C -O3:** 7.92
  - **Rust -O:** 6.76
  - **Go:** 16.30
  - **Python/SciPy:** 2,373.79
- **`spmv_1c` (`#1` overall, `1.00x` C, `1.09x` SciPy, `1.49x` Rust):**
  - **Alien -O2:** **12.56**
  - **C -O3:** 12.59
  - **Rust -O:** 18.73
  - **Go:** 32.94
  - **Python/SciPy:** 13.69
- **`spmv_8c` (beats Go `1.69x` & Rust `2.77x`; Active WIP vs C OpenMP):**
  - **Alien -O2:** 7.54
  - **C -O3:** **4.10**
  - **Rust -O:** 20.88
  - **Go:** 12.75
