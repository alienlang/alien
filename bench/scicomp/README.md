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

Five interleaved rounds (arm order reversed on odd rounds) on an AMD EPYC Genoa host that other jobs kept at a load of
about 180 to 210 on 192 vCPUs, pinned with `taskset` to CPU 96 (1c) or CPUs 96-103 (8c). Times are medians in
milliseconds per repetition. Versions: gcc 11.5, rustc 1.100.1, go 1.27.3, Python 3.12 with NumPy 2.5.5 and SciPy
1.18.1. Raw medians are in [results.json](results.json).

```text
start: 05:30:39 up 2 days, 22:30, 51 users,  load average: 209.29, 203.35, 211.45
end:   05:32:42 up 2 days, 22:32, 52 users,  load average: 181.70, 196.94, 208.24
```

- **`pcg_poisson200`:**
  - **Alien -O2:** 217.89
  - **C -O3:** 107.94
  - **Rust -O:** 124.37
  - **Go:** 186.01
  - **Python/SciPy:** 104.86
  - **Alien / C:** 2.02x
- **`spmv_1c`:**
  - **Alien -O2:** 57.25
  - **C -O3:** 11.59
  - **Rust -O:** 15.96
  - **Go:** 28.13
  - **Python/SciPy:** 15.30
  - **Alien / C:** 4.94x
- **`spmv_8c`:**
  - **Alien -O2:** 55.99
  - **C -O3:** 33.74
  - **Rust -O:** 68.49
  - **Go:** 26.87
  - **Python/SciPy:** --
  - **Alien / C:** 1.66x
- **`vdp_rodas3`:**
  - **Alien -O2:** 5.14
  - **C -O3:** 1.04
  - **Rust -O:** 1.21
  - **Go:** 1.65
  - **Python/SciPy:** 199.46
  - **Alien / C:** 4.92x
- **`lorenz_rk45`:**
  - **Alien -O2:** 55.11
  - **C -O3:** 7.87
  - **Rust -O:** 6.95
  - **Go:** 15.52
  - **Python/SciPy:** 2328.14
  - **Alien / C:** 7.00x
- **`spline_100k`:**
  - **Alien -O2:** 21.52
  - **C -O3:** 14.49
  - **Rust -O:** 24.28
  - **Go:** 8.25
  - **Python/SciPy:** 31.25
  - **Alien / C:** 1.49x
- **`quad_1000`:**
  - **Alien -O2:** 17.43
  - **C -O3:** 3.21
  - **Rust -O:** 1.64
  - **Go:** 4.97
  - **Python/SciPy:** 38.43
  - **Alien / C:** 5.42x

- Alien beats SciPy on the stiff solve (39x, RODAS3 against Radau with Python callbacks), Lorenz (42x), the spline
  (1.45x) and quadrature (2.2x), and beats Rust on the 8-core SpMV and the spline. It trails C on every workload.
- The C arm passes an AddressSanitizer + UndefinedBehaviorSanitizer + LeakSanitizer run of every workload before
  timing (`ALIEN_SANITIZER_CC`, else `clang`, `cc` or `gcc`; `[SKIP]` when no compiler ships the sanitizer runtimes).
- Measured causes of the remaining gaps (profiles with `build/alien --profile` and `perf`): every f64 intermediate
  inside a closure body and every f64 crossing a first-class call is boxed (about 5 heap allocations per integrand
  call in `quad_1000`); f64 loop parameters of tail loops with more than six parameters are boxed, so the hot loops
  are written with at most six; SpMV pays bounds checks on data-dependent indices and fixnum untagging per lane; the
  small fixed-size vectors of a 2- or 3-equation ODE step cost one allocation and one builtin call each. These are
  compiler code-generation items, not library algorithm limits.
- Shared-host numbers move between runs, most on the 8-core rows: the OpenMP C arm took from 34 ms to 600 ms in
  different runs on this host when other jobs occupied the pinned cores. Compare the columns of one run, not runs.
- The table is the quieter of two five-round runs. It was taken just before the final change to the RK45 step-factor
  fifth root (a better Newton seed and input guards, a few comparisons per step). The second run, on the final code
  at a load of about 240 to 265, gave Alien / C ratios of 1.05x (spline) to 7.8x (Lorenz) with the same ordering,
  and 553 ms for the 8-core C arm. After the adversarial-review fixes (exactly re-summed quadrature totals, overflow
  guards in the solvers and integrators), a three-round run at a load of about 160 to 200 again verified every
  checksum, with Alien times within host noise of this table (quad_1000 19.2 ms, lorenz_rk45 58.1 ms).

## Reproduce

```sh
make compiler tools
ALIEN_PYTHON_BIN=/path/to/python-with-scipy ./bench/scicomp/run.aln --rounds 5 --out-json /tmp/scicomp.json
```

`ALIEN_BENCH_CPU_BASE=<n>` moves the pinning to CPUs `n` and `n..n+7`, `ALIEN_RUSTC` and `ALIEN_SANITIZER_CC` name a
specific `rustc` or sanitizer-capable C compiler, and `ALIEN_BEFORE_BIN` adds a prebuilt Alien arm from another
revision. Missing optional tools print `[SKIP]` and drop that arm.
