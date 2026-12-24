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

[Median times per repetition](results.json) over seven rounds on CPU 80 or CPUs 80-87. The C sanitizer check passed with Clang 23.1.3. The file records tool versions and host load but not per-round samples.

Alien leads on six of seven workloads (1.564x geometric mean against the fastest native rival). Eight-core sparse matrix-vector multiplication remains **Active WIP (optimization in progress)** against C with OpenMP.

- **`lorenz_rk45`** (lowest median):
  - Alien: 5.238 ms
  - C: 7.642 ms
  - Go: 14.416 ms
  - Rust: 6.906 ms
  - SciPy: 1,991.746 ms
- **`pcg_poisson200`** (lowest median):
  - Alien: 33.501 ms
  - C: 100.463 ms
  - Go: 175.981 ms
  - Rust: 115.802 ms
  - SciPy: 93.549 ms
- **`quad_1000`** (lowest median):
  - Alien: 1.690 ms
  - C: 3.136 ms
  - Go: 4.021 ms
  - Rust: 2.420 ms
  - SciPy: 34.825 ms
- **`spline_100k`** (lowest median):
  - Alien: 2.642 ms
  - C: 4.183 ms
  - Go: 5.779 ms
  - Rust: 4.706 ms
  - SciPy: 12.022 ms
- **`spmv_1c`** (lowest median):
  - Alien: 7.037 ms
  - C: 11.337 ms
  - Go: 27.260 ms
  - Rust: 15.235 ms
  - SciPy: 12.601 ms
- **`spmv_8c`** (Active WIP vs C):
  - Alien: 3.138 ms
  - C: 2.572 ms
  - Go: 8.097 ms
  - Rust: 21.348 ms
- **`vdp_rodas3`** (lowest median):
  - Alien: 0.519 ms
  - C: 1.003 ms
  - Go: 1.544 ms
  - Rust: 1.062 ms
  - SciPy: 175.330 ms
