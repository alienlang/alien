# Automatic differentiation and nonlinear least squares benchmark

From the repository root, run `PATH="$PWD/build:$PATH" ./bench/autodiff/run.aln 22`, replacing `22` with a quiet, available logical CPU. The runner uses `taskset`, caps BLAS and Go threading, prints host load at both ends, rotates the six arms, and takes the median of five in-process times per workload. Build and interpreter startup are outside the reported intervals. Optional overrides are `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN`.

- **Gradient:** 500 different 1,000-variable Rosenbrock-plus-sine chains. Alien records and sweeps its general-purpose tape for each pass. The references use the same reverse recurrence but specialize its topology rather than recording it.
- **Hessian:** all entries of the 50×50 Hessian of the same objective, using hyper-dual mixed seeds and mirroring the upper triangle.
- **Fit:** 100 four-parameter curve fits with 200 data points each, alternating exponential decay and Gaussian peaks, both with an affine baseline. Alien uses forward-mode Jacobians; the references pass closed-form Jacobians into equivalent diagonally damped LM loops. Every fit has final cost below `1e-15`.

Each arm must match the same signed integer checksum for every timed run. The checksum quantizes every output coordinate at `1e-5` and weights it by `1 + (index % 17)`. This checks numerical results, not equivalence of allocation, dispatch or Jacobian construction costs.

## Latest Results (`results.json`)

Pinned logical CPU `130` on an x86-64 Linux host (five interleaved rounds; Clang 21.1.0 C ASan+UBSan+LSan PASS [`c_sanitizers: true`]; all compiled and NumPy arms `med/min <= 1.013`, max Alien `1.012`; Node V8 `hessian` `med/min = 1.257` without affecting rank). C used GCC 15.2.1 `-O3 -march=native -ffp-contract=off`; Rust used `rustc 1.99.1 -O -C target-cpu=native`; the remaining arms used Go 1.27.3, Node v24.19.0, and Python 3.12.15 / NumPy 2.5.5.

- **Reverse gradient:**
  - **Alien `-O2` (ms):** 26.28 (reusable flat SoA Wengert tape `ad-tbuf-*` recording all 10,989 Rosenbrock-plus-sine DAG nodes per pass with strict DAG/bounds validation, 0 GC collections; Active WIP vs Rust, Go, C, and NumPy; beats Node `26.57 ms`)
  - **C (ms):** 8.38
  - **Rust (ms):** 7.49
  - **Go (ms):** 7.96
  - **Node (ms):** 26.57
  - **NumPy (ms):** 23.43
  - **Checksum:** `-650304968720`
- **Hyper-dual Hessian (`#1` overall):**
  - **Alien `-O2` (ms):** **0.91** (`#1` overall: **1.31x** C, **1.60x** Rust, **1.81x** Go; unboxed 4-f64 `ad-hessian-u`, 0 GC collections)
  - **C (ms):** 1.19
  - **Rust (ms):** 1.46
  - **Go (ms):** 1.65
  - **Node (ms):** 44.80
  - **NumPy (ms):** 56.71
  - **Checksum:** `1158122900`
- **LM fits (`#1` overall):**
  - **Alien `-O2` (ms):** **5.79** (`#1` overall: **1.33x** Rust, **1.63x** C, **5.06x** Go, **15.94x** NumPy, **17.73x** Node; workspace-reusing 4-col LM + vector-mode forward AD `ad-jet4-*` with guarded Gauss-Newton relaxation in `lib/nlsq.aln`)
  - **C (ms):** 9.46
  - **Rust (ms):** 7.72
  - **Go (ms):** 29.30
  - **Node (ms):** 102.64
  - **NumPy (ms):** 92.28
  - **Checksum:** `40455000`

## Open Compiler Optimization Opportunities (Active WIP)

- **Reverse gradient (`26.28 ms` vs Rust `7.49 ms` / Go `7.96 ms` / C `8.38 ms` / NumPy `23.43 ms`):** Alien genuinely records all 10,989 arithmetic and transcendental DAG nodes per pass into a reusable flat SoA Wengert tape (`lib/autodiff_rev.aln`) with full bounds/DAG operand validation and sweeps from the final output node (zero GC collections), while C/Rust/Go hand-specialize the Rosenbrock recurrence without a tape. Disassembly shows per-node bounds/length checks across recording and `tbuf-sweep-loop` plus `!f64-vec` writability checks (`test %r10`); loop-invariant bounds-check hoisting and reverse-sweep BCE are Active WIP.
