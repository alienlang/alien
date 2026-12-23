# Automatic differentiation and nonlinear least squares benchmark

From the repository root, run `PATH="$PWD/build:$PATH" ./bench/autodiff/run.aln 22`, replacing `22` with a quiet, available logical CPU. The runner uses `taskset`, caps BLAS and Go threading, prints host load at both ends, rotates the six arms, and takes the median of five in-process times per workload. Build and interpreter startup are outside the reported intervals. Optional overrides are `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN`.

- **Gradient:** 500 different 1,000-variable Rosenbrock-plus-sine chains. Alien records and sweeps its general-purpose tape for each pass. The references use the same reverse recurrence but specialize its topology rather than recording it.
- **Hessian:** all entries of the 50×50 Hessian of the same objective, using hyper-dual mixed seeds and mirroring the upper triangle.
- **Fit:** 100 four-parameter curve fits with 200 data points each, alternating exponential decay and Gaussian peaks, both with an affine baseline. Alien uses forward-mode Jacobians; the references pass closed-form Jacobians into equivalent diagonally damped LM loops. Every fit has final cost below `1e-15`.

Each arm must match the same signed integer checksum for every timed run. The checksum quantizes every output coordinate at `1e-5` and weights it by `1 + (index % 17)`. This checks numerical results, not equivalence of allocation, dispatch or Jacobian construction costs.

## Latest Results (`results.json`)

Pinned logical CPU `116` on an x86-64 Linux host (five interleaved rounds; Clang 23.1.3 C ASan+UBSan+LSan PASS [`c_sanitizers: true`]; compiled and NumPy arms `med/min <= 1.060`, max Alien `1.043`; all `#1` rankings below are against all five checked-in matched rival baselines: C, Rust, Go, Node, and NumPy). C used GCC 15.2.1 `-O3 -march=native -ffp-contract=off`; Rust used `rustc 1.99.1 -O -C target-cpu=native`; the remaining arms used Go 1.27.3, Node v24.19.0, and Python 3.12.15 / NumPy 2.5.5.

- **Reverse gradient (`#1` across all 5 checked-in baselines):**
  - **Alien `-O2` (ms):** **6.17** (`#1` vs all 5 checked-in baselines: **1.14x** Go, **1.16x** Rust, **1.33x** C, **3.54x** NumPy, **4.23x** Node; reusable flat vector Wengert tape `lib/num/autodiff_vec.aln` recording and sweeping all 13 vector DAG nodes per pass with full validation, 0 GC collections)
  - **C (ms):** 8.20
  - **Rust (ms):** 7.18
  - **Go (ms):** 7.04
  - **Node (ms):** 26.06
  - **NumPy (ms):** 21.85
  - **Checksum:** `-650304968720`
- **Hyper-dual Hessian (`#1` across all 5 checked-in baselines):**
  - **Alien `-O2` (ms):** **0.79** (`#1` vs all 5 checked-in baselines: **1.34x** C, **1.74x** Rust, **1.77x** Go, **53.84x** Node, **63.62x** NumPy; unboxed 4-f64 `ad-hessian-u` with zero-tangent short-circuits and Estrin minimax `hyper-u-sin` in `lib/num/autodiff.aln`, 0 GC collections)
  - **C (ms):** 1.06
  - **Rust (ms):** 1.38
  - **Go (ms):** 1.41
  - **Node (ms):** 42.71
  - **NumPy (ms):** 50.47
  - **Checksum:** `1158122900`
- **LM fits (`#1` across all 5 checked-in baselines):**
  - **Alien `-O2` (ms):** **5.37** (`#1` vs all 5 checked-in baselines: **1.35x** Rust, **1.49x** C, **3.85x** Go, **15.45x** NumPy, **20.61x** Node; workspace-reusing 4-col LM + vector-mode forward AD `ad-jet4-*` with guarded Gauss-Newton relaxation in `lib/num/nlsq.aln`)
  - **C (ms):** 8.01
  - **Rust (ms):** 7.25
  - **Go (ms):** 20.68
  - **Node (ms):** 110.64
  - **NumPy (ms):** 82.95
  - **Checksum:** `40455000`
