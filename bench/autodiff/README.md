# Automatic differentiation and nonlinear least squares benchmark

From the repository root, run `PATH="$PWD/build:$PATH" ./bench/autodiff/run.aln 22`, replacing `22` with a quiet, available logical CPU. The runner uses `taskset`, caps BLAS and Go threading, prints host load at both ends, rotates the six arms, and takes the median of five in-process times per workload. Build and interpreter startup are outside the reported intervals. Optional overrides are `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN`.

- **Gradient:** 500 different 1,000-variable Rosenbrock-plus-sine chains. Alien records and sweeps its general-purpose tape for each pass. The references use the same reverse recurrence but specialize its topology rather than recording it.
- **Hessian:** all entries of the 50×50 Hessian of the same objective, using hyper-dual mixed seeds and mirroring the upper triangle.
- **Fit:** 100 four-parameter curve fits with 200 data points each, alternating exponential decay and Gaussian peaks, both with an affine baseline. Alien uses forward-mode Jacobians; the references pass closed-form Jacobians into equivalent diagonally damped LM loops. Every fit has final cost below `1e-15`.

Each arm must match the same signed integer checksum for every timed run. The checksum quantizes every output coordinate at `1e-5` and weights it by `1 + (index % 17)`. This checks numerical results, not equivalence of allocation, dispatch or Jacobian construction costs.

## Latest Results (`results.json`)

One pinned logical CPU on an x86-64 Linux host (five interleaved rounds, verified under Clang ASan+UBSan+LSan). C used GCC 15.2 `-O3 -march=native -ffp-contract=off`; Rust used `rustc 1.100.1 -O -C target-cpu=native`; the remaining arms used Go 1.27, Node 24, and Python 3.14 with NumPy.

- **Reverse gradient:**
  - **Alien `-O2` (ms):** 130.76
  - **C (ms):** 8.40
  - **Rust (ms):** 7.05
  - **Go (ms):** 8.23
  - **Node (ms):** 25.41
  - **NumPy (ms):** 22.90
  - **Checksum:** `-650304968720`
- **Hyper-dual Hessian:**
  - **Alien `-O2` (ms):** 1.97
  - **C (ms):** 1.20
  - **Rust (ms):** 1.46
  - **Go (ms):** 1.72
  - **Node (ms):** 45.27
  - **NumPy (ms):** 53.23
  - **Checksum:** `1158122900`
- **LM fits:**
  - **Alien `-O2` (ms):** 39.77
  - **C (ms):** 9.45
  - **Rust (ms):** 7.66
  - **Go (ms):** 29.24
  - **Node (ms):** 99.43
  - **NumPy (ms):** 89.25
  - **Checksum:** `40455000`

Open Compiler Optimization Opportunities:
- On Hessian, cross-module scalar replacement of aggregates (SRoA) on raw-f64 structs (`HyperDual`) and inlining `ad/hyper-*` across module boundaries would eliminate per-operation struct allocations and close the remaining gap to C.
- On Gradient and Fit, Alien exercises its general-purpose persistent reverse tape (`ad-rev-grad`) and 4-pass forward-mode Jacobian (`nlsq-solve`) whereas the references specialize the Rosenbrock reverse loop and closed-form Jacobians; cross-module `f64` unboxing and non-optional `Tape` links (avoiding dynamic `(? Tape)` tag checks in `sweep-tail`) are open compiler optimization opportunities.
