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

Five interleaved rounds (arm order reversed on odd rounds), pinned with `taskset` to CPU `16` (1c) or CPUs `16-23` (8c) on AMD EPYC Genoa.
Times are medians in milliseconds per repetition. Versions: GCC 11.5.0 `-O3 -march=native`, Rust 1.99.1 `-O`, Go 1.27.3, Python 3.9.25 / SciPy 1.13.1 (C sanitizers skipped in this snapshot). Raw medians are in [results.json](results.json).

```text
start: 13:23:33 up 10 days, 19:27,  4 users,  load average: 34.17, 27.15, 22.31
end:   13:24:56 up 10 days, 19:29,  4 users,  load average: 22.66, 25.78, 22.27
```

- **`pcg_poisson200` (`#1` overall, `2.09x` C):**
  - **Alien -O2:** 64.27
  - **C -O3:** 134.35
  - **Rust -O:** 148.48
  - **Go:** 242.48
  - **Python/SciPy:** 110.49
- **`spline_100k` (`#1` overall, `1.89x` C):**
  - **Alien -O2:** 2.66
  - **C -O3:** 5.03
  - **Rust -O:** 5.65
  - **Go:** 6.83
  - **Python/SciPy:** 12.47
- **`vdp_rodas3` (`#1` overall, `1.06x` C):**
  - **Alien -O2:** 0.98
  - **C -O3:** 1.04
  - **Rust -O:** 1.09
  - **Go:** 1.63
  - **Python/SciPy:** 175.88
- **`quad_1000` (`#1` overall, `1.02x` Rust / `1.38x` C):**
  - **Alien -O2:** 2.65
  - **C -O3:** 3.67
  - **Rust -O:** 2.69
  - **Go:** 5.02
  - **Python/SciPy:** 53.47
- **`lorenz_rk45` (beats C -O3, Go, SciPy; Active WIP vs Rust):**
  - **Alien -O2:** 7.06
  - **C -O3:** 7.95
  - **Rust -O:** 6.75
  - **Go:** 16.27
  - **Python/SciPy:** 2519.94
- **`spmv_1c` (beats Go; Active WIP vs C/SciPy/Rust):**
  - **Alien -O2:** 18.91
  - **C -O3:** 12.75
  - **Rust -O:** 18.69
  - **Go:** 32.68
  - **Python/SciPy:** 14.10
- **`spmv_8c` (beats Go & Rust; Active WIP vs C OpenMP):**
  - **Alien -O2:** 11.35
  - **C -O3:** 3.75
  - **Rust -O:** 21.75
  - **Go:** 13.36
