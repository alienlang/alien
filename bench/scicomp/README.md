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

Five interleaved rounds (arm order reversed on odd rounds), pinned with `taskset` to CPU `140` (1c) or CPUs `140-147` (8c) on AMD EPYC Genoa.
Times are medians in milliseconds per repetition. Versions: GCC 15.2.1 `-O3 -march=native`, Rust 1.100.1 `-O`, Go 1.27.3, Python 3.9.25 / SciPy 1.13.1 (C sanitizers skipped in this snapshot). Raw medians are in [results.json](results.json).

```text
start: 00:55:09 up 8 days, 13:48,  0 users,  load average: 4.15, 4.31, 4.46
end:   00:56:28 up 8 days, 13:49,  0 users,  load average: 2.92, 3.91, 4.31
```

- **`pcg_poisson200` (`#1` overall, `2.27x` C):**
  - **Alien -O2:** 59.32
  - **C -O3:** 134.45
  - **Rust -O:** 148.35
  - **Go:** 242.82
  - **Python/SciPy:** 110.78
- **`spline_100k` (`#1` overall, `1.84x` C):**
  - **Alien -O2:** 2.65
  - **C -O3:** 4.89
  - **Rust -O:** 5.52
  - **Go:** 6.72
  - **Python/SciPy:** 12.16
- **`vdp_rodas3` (`#1` overall, `1.08x` C):**
  - **Alien -O2:** 0.96
  - **C -O3:** 1.03
  - **Rust -O:** 1.09
  - **Go:** 1.61
  - **Python/SciPy:** 177.52
- **`quad_1000` (beats C/Go/SciPy `1.40x` C; Active WIP vs Rust):**
  - **Alien -O2:** 2.62
  - **C -O3:** 3.66
  - **Rust -O:** 2.35
  - **Go:** 4.95
  - **Python/SciPy:** 53.15
- **`lorenz_rk45` (`#1` overall, `1.14x` Rust / `1.36x` C):**
  - **Alien -O2:** 5.83
  - **C -O3:** 7.94
  - **Rust -O:** 6.65
  - **Go:** 16.30
  - **Python/SciPy:** 2505.25
- **`spmv_1c` (beats Rust & Go; Active WIP vs C/SciPy):**
  - **Alien -O2:** 16.60
  - **C -O3:** 12.75
  - **Rust -O:** 18.75
  - **Go:** 32.89
  - **Python/SciPy:** 14.01
- **`spmv_8c` (beats Go & Rust; Active WIP vs C OpenMP):**
  - **Alien -O2:** 9.77
  - **C -O3:** 4.00
  - **Rust -O:** 24.59
  - **Go:** 14.30
