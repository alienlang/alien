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

Seven interleaved rounds (arm order reversed on odd rounds), pinned with `taskset` to CPU 112 (1c) or CPUs 112-119 (8c).
Times are medians in milliseconds per repetition. Versions: gcc 15.2.1, rustc 1.100.1, go 1.27.3, Python 3.14.10 with
NumPy 2.5.5 and SciPy 1.18.1. All 7 C workloads passed a Clang 21.1.0 AddressSanitizer + UndefinedBehaviorSanitizer +
LeakSanitizer preflight before timing. Raw medians are in [results.json](results.json).

```text
start: 11:01:52 up 2 days, 23:55,  0 users,  load average: 17.90, 17.75, 18.46
end:   11:03:43 up 2 days, 23:56,  0 users,  load average: 18.66, 18.14, 18.51
```

- **`pcg_poisson200` (#1 overall):**
  - **Alien -O2:** 68.37
  - **C -O3:** 135.53
  - **Rust -O:** 149.93
  - **Go:** 243.24
  - **Python/SciPy:** 111.14
  - **Alien / C:** 0.50x
- **`spmv_1c` (Active WIP):**
  - **Alien -O2:** 27.59
  - **C -O3:** 12.79
  - **Rust -O:** 19.10
  - **Go:** 33.20
  - **Python/SciPy:** 13.98
  - **Alien / C:** 2.16x
- **`spmv_8c` (Active WIP):**
  - **Alien -O2:** 12.48
  - **C -O3:** 4.31
  - **Rust -O:** 21.93
  - **Go:** 13.53
  - **Python/SciPy:** --
  - **Alien / C:** 2.90x
- **`vdp_rodas3` (#1 overall):**
  - **Alien -O2:** 0.92
  - **C -O3:** 1.03
  - **Rust -O:** 1.09
  - **Go:** 1.61
  - **Python/SciPy:** 222.28
  - **Alien / C:** 0.89x
- **`lorenz_rk45` (Active WIP vs Rust; beats C/Go/SciPy):**
  - **Alien -O2:** 7.31
  - **C -O3:** 7.94
  - **Rust -O:** 6.60
  - **Go:** 16.30
  - **Python/SciPy:** 2235.17
  - **Alien / C:** 0.92x
- **`spline_100k` (Active WIP vs C; beats Rust/Go/SciPy):**
  - **Alien -O2:** 5.24
  - **C -O3:** 4.83
  - **Rust -O:** 5.58
  - **Go:** 6.63
  - **Python/SciPy:** 14.26
  - **Alien / C:** 1.08x
- **`quad_1000` (Active WIP vs Rust; beats C/Go/SciPy):**
  - **Alien -O2:** 2.94
  - **C -O3:** 3.67
  - **Rust -O:** 2.36
  - **Go:** 5.11
  - **Python/SciPy:** 50.28
  - **Alien / C:** 0.80x

- Alien ranks `#1` overall on 2 of 7 workloads (`pcg_poisson200` 1.98x faster than C, `vdp_rodas3` 1.12x faster than C),
  beats C (`gcc 15.2.1 -O3 -march=native`) on 4 of 7 workloads (`pcg_poisson200`, `vdp_rodas3`, `lorenz_rk45`,
  `quad_1000`), beats Rust on 4 of 7 (`pcg_poisson200`, `spmv_8c`, `vdp_rodas3`, `spline_100k`), beats Go on all 7, and
  beats SciPy on 5 of 6 SciPy-supported workloads.
- Optimizations landed in `lib/interp_spline.aln` and `lib/ode.aln`:
  - **`spline_100k` (Active WIP vs C, 5.24 ms vs C 4.83 ms; beats Rust 5.58 ms, Go 6.63 ms, SciPy 14.26 ms):** 6-GPR
    zero-TLS-spill `eval-cubic-values-ext`/`noext` with 4-way same-interval and next-interval unroll and 6-GPR/7-XMM
    `cubic-solve-direct!` / `cubic-bwd-direct!` using exact IEEE-754 divisions to preserve power-of-two scale
    equivariance (`interp_rbf_scale` parity and bit-exact checksum `305984.1305926154`).
  - **`lorenz_rk45` (7.31 ms vs C 7.94 ms, down from 13.06 ms on this compiler):** 8-XMM register-carried state
    `(tc h0 y0 y1 y2 k00 k01 k02)` with zero `f64-vec-set` / FBIP checks inside the RK45 loop, 1-division batched error
    norm, and 1-Newton-step degree-6 `err2^(-1/10)` (cut `%rbp` spills from 788 to 342).
- Open compiler and runtime optimization opportunities for the remaining gaps to #1:
  - **`spmv_1c` (27.59 ms vs C 12.79 ms):** Per-entry `i32-vec` / `f64-vec` bounds checks and fixnum tag shifts on
    data-dependent `x[indices[k]]` accesses inside generic CSR row loops.
  - **`spmv_8c` (12.48 ms vs C OpenMP 4.31 ms):** `pmap-vec` worker-heap isolation copies and decodes each strip
    return vector (`320 KB` per SpMV across 100 calls) before merging into `y`, whereas C OpenMP writes directly into
    a shared `double *y` buffer.
  - **`quad_1000` (2.94 ms vs Rust 2.36 ms; beats C 3.67 ms):** Per-access `f64-vec` writability/bounds checks and
    `subsd + maxsd` abs sequences vs LLVM's `vandpd` abs and loop-invariant hoisting in Rust.
  - **`lorenz_rk45` (7.31 ms vs Rust 6.60 ms; beats C 7.94 ms) & `spline_100k` (5.24 ms vs C 4.83 ms; beats Rust
    5.58 ms):** Avoiding inlining cold `oc/inv-tenth-root` slow-path calls into the hot RK45 CFG, static AVX2/FMA3
    emission without runtime CPUID branches, and scalar division pipelining in exact-division Thomas/Hermite sweeps.
- Shared-host numbers move between runs, most on the 8-core rows. Compare the columns of one run, not runs.

## Reproduce

```sh
make compiler tools
ALIEN_PYTHON_BIN=/path/to/python-with-scipy ./bench/scicomp/run.aln --rounds 5 --out-json /tmp/scicomp.json
```

`ALIEN_BENCH_CPU_BASE=<n>` moves the pinning to CPUs `n` and `n..n+7`, `ALIEN_RUSTC` and `ALIEN_SANITIZER_CC` name a
specific `rustc` or sanitizer-capable C compiler, and `ALIEN_BEFORE_BIN` adds a prebuilt Alien arm from another
revision. Missing optional tools print `[SKIP]` and drop that arm.
