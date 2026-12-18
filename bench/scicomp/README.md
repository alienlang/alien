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
start: 20:41:53 up 11 days,  2:46,  4 users,  load average: 29.87, 23.71, 21.35
end:   20:43:15 up 11 days,  2:47,  4 users,  load average: 19.85, 22.03, 20.95
```

- **`pcg_poisson200` (`#1` overall, `2.21x` C):**
  - **Alien -O2:** 61.49
  - **C -O3:** 135.82
  - **Rust -O:** 149.28
  - **Go:** 241.72
  - **Python/SciPy:** 111.44
- **`spline_100k` (`#1` overall, `1.47x` C):**
  - **Alien -O2:** 3.45
  - **C -O3:** 5.08
  - **Rust -O:** 5.69
  - **Go:** 7.01
  - **Python/SciPy:** 12.58
- **`vdp_rodas3` (`#1` overall, `1.08x` C):**
  - **Alien -O2:** 0.95
  - **C -O3:** 1.03
  - **Rust -O:** 1.09
  - **Go:** 1.62
  - **Python/SciPy:** 175.40
- **`quad_1000` (`#1` overall, `1.02x` Rust / `1.40x` C):**
  - **Alien -O2:** 2.63
  - **C -O3:** 3.67
  - **Rust -O:** 2.68
  - **Go:** 5.13
  - **Python/SciPy:** 53.12
- **`lorenz_rk45` (`#1` overall, `1.15x` Rust / `1.36x` C):**
  - **Alien -O2:** 5.83
  - **C -O3:** 7.93
  - **Rust -O:** 6.73
  - **Go:** 16.35
  - **Python/SciPy:** 2635.54
- **`spmv_1c` (beats Rust & Go; Active WIP vs C/SciPy):**
  - **Alien -O2:** 17.40
  - **C -O3:** 12.48
  - **Rust -O:** 18.57
  - **Go:** 32.72
  - **Python/SciPy:** 13.90
- **`spmv_8c` (beats Go & Rust; Active WIP vs C OpenMP):**
  - **Alien -O2:** 10.31
  - **C -O3:** 5.38
  - **Rust -O:** 26.36
  - **Go:** 13.91
