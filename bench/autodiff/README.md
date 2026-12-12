# Automatic differentiation and nonlinear least squares benchmark

From the repository root, run `PATH="$PWD/build:$PATH" ./bench/autodiff/run.aln 22`, replacing `22` with a quiet, available logical CPU. The runner uses `taskset`, caps BLAS and Go threading, prints host load at both ends, rotates the six arms, and takes the median of five in-process times per workload. Build and interpreter startup are outside the reported intervals. Optional overrides are `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN`.

- **Gradient:** 500 different 1,000-variable Rosenbrock-plus-sine chains. Alien records and sweeps its general-purpose tape for each pass. The references use the same reverse recurrence but specialize its topology rather than recording it.
- **Hessian:** all entries of the 50×50 Hessian of the same objective, using hyper-dual mixed seeds and mirroring the upper triangle.
- **Fit:** 100 four-parameter curve fits with 200 data points each, alternating exponential decay and Gaussian peaks, both with an affine baseline. Alien uses forward-mode Jacobians; the references pass closed-form Jacobians into equivalent diagonally damped LM loops. Every fit has final cost below `1e-15`.

Each arm must match the same signed integer checksum for every timed run. The checksum quantizes every output coordinate at `1e-5` and weights it by `1 + (index % 17)`. This checks numerical results, not equivalence of allocation, dispatch or Jacobian construction costs.

## Latest Results (`results.json`)

One pinned logical CPU on an x86-64 Linux host (five interleaved rounds, verified under Clang ASan+UBSan+LSan). C used GCC 15.2 `-O3 -march=native -ffp-contract=off`; Rust used `rustc 1.100.1 -O -C target-cpu=native`; the remaining arms used Go 1.27, Node 24, and Python 3.14 with NumPy.

- **Reverse gradient:**
  - **Alien `-O2` (ms):** 26.18 (reusable flat SoA Wengert tape `ad-tbuf-*`, 0 GC collections, 265 KiB total allocation)
  - **C (ms):** 8.35
  - **Rust (ms):** 7.00
  - **Go (ms):** 7.85
  - **Node (ms):** 23.42
  - **NumPy (ms):** 22.56
  - **Checksum:** `-650304968720`
- **Hyper-dual Hessian:**
  - **Alien `-O2` (ms):** 1.14 (#1 overall; unboxed 4-f64 `ad-hessian-u`, 0 GC collections)
  - **C (ms):** 1.19
  - **Rust (ms):** 1.45
  - **Go (ms):** 1.65
  - **Node (ms):** 41.65
  - **NumPy (ms):** 53.46
  - **Checksum:** `1158122900`
- **LM fits:**
  - **Alien `-O2` (ms):** 24.73 (vector-mode forward AD `ad-jet4-*`, beats Go/Node/NumPy)
  - **C (ms):** 9.46
  - **Rust (ms):** 7.60
  - **Go (ms):** 29.17
  - **Node (ms):** 101.86
  - **NumPy (ms):** 90.34
  - **Checksum:** `40455000`

## Open Compiler Optimization Opportunities (Active WIP)

- **Reverse gradient (`26.18 ms` vs C `8.35 ms` / Rust `7.00 ms`):** Alien records and sweeps a general-purpose flat SoA Wengert tape (`lib/autodiff_rev.aln`) with zero GC collections while C/Rust/Go hand-specialize the Rosenbrock recurrence. Disassembly of `tbuf-sweep-loop` shows per-write bounds checks (`cmp/jae`) and `!f64-vec` writability checks (`test %r10`) plus store-to-load forwarding latency on adjacent node adjoints; loop bounds-check elimination on reverse-striding sweeps is Active WIP.
- **LM fits (`24.73 ms` vs C `9.46 ms` / Rust `7.60 ms`):** Vector-mode forward AD (`ad-jet4-*`) computes all 4 Jacobian columns with one `exp` per point (~7.5 ms across 100 fits); the remaining ~17 ms is spent inside general-purpose `lib/nlsq*.aln` linear algebra allocations (21.8 MiB across 100 fits), which is Active WIP.
