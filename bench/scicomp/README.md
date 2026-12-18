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

Five interleaved rounds (arm order reversed on odd rounds), pinned with `taskset` to CPU `0` (1c) or CPUs `0-7` (8c) on AMD EPYC Genoa (`b8b8ec4549`).
Times are medians in milliseconds per repetition. Versions: GCC 11.5.0 `-O3 -march=native`, Rust `-O`, Go 1.27.3, Python 3.9.25 / SciPy 1.13.1 (C sanitizers skipped in this snapshot). Raw medians are in [results.json](results.json).

```text
start: 08:41:05 up 8 days, 21:34,  0 users,  load average: 3.59, 3.81, 3.60
end:   08:42:32 up 8 days, 21:35,  0 users,  load average: 4.55, 3.94, 3.66
```

- **`pcg_poisson200` (`#1` overall, `2.21x` C):**
  - **Alien -O2:** 64.26
  - **C -O3:** 142.31
  - **Rust -O:** 159.00
  - **Go:** 259.82
  - **Python/SciPy:** 119.97
- **`spline_100k` (`#1` overall, `1.84x` C):**
  - **Alien -O2:** 2.76
  - **C -O3:** 5.06
  - **Rust -O:** 5.83
  - **Go:** 7.10
  - **Python/SciPy:** 13.34
- **`vdp_rodas3` (`#1` overall, `1.03x` C):**
  - **Alien -O2:** 1.01
  - **C -O3:** 1.04
  - **Rust -O:** 1.10
  - **Go:** 1.66
  - **Python/SciPy:** 208.16
- **`quad_1000` (beats C/Go/SciPy `1.50x` C; `+2.9%` near-tie vs Rust):**
  - **Alien -O2:** 2.51
  - **C -O3:** 3.77
  - **Rust -O:** 2.44
  - **Go:** 5.40
  - **Python/SciPy:** 59.77
- **`lorenz_rk45` (beats C/Go/SciPy `1.13x` C; Active WIP vs Rust `+4.9%`):**
  - **Alien -O2:** 7.09
  - **C -O3:** 8.01
  - **Rust -O:** 6.76
  - **Go:** 17.76
  - **Python/SciPy:** 2864.35
- **`spmv_1c` (`#1` overall, beats C `1.01x` & SciPy `1.15x`):**
  - **Alien -O2:** 13.82
  - **C -O3:** 13.95
  - **Rust -O:** 20.71
  - **Go:** 36.37
  - **Python/SciPy:** 15.87
- **`spmv_8c` (beats Go & Rust; Active WIP vs C OpenMP):**
  - **Alien -O2:** 7.82
  - **C -O3:** 3.80
  - **Rust -O:** 19.22
  - **Go:** 12.83
