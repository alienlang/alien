# Automatic differentiation and nonlinear least squares benchmark

From the repository root, run `PATH="$PWD/build:$PATH" ./bench/autodiff/run.aln 22`, replacing `22` with a quiet, available logical CPU. The runner uses `taskset`, caps BLAS and Go threading, prints host load at both ends, rotates the six arms, and takes the median of five in-process times per workload. Build and interpreter startup are outside the reported intervals. Optional overrides are `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN`.

- **Gradient:** 500 different 1,000-variable Rosenbrock-plus-sine chains. Alien records and sweeps its general-purpose tape for each pass. The references use the same reverse recurrence but specialize its topology rather than recording it.
- **Hessian:** all entries of the 50×50 Hessian of the same objective, using hyper-dual mixed seeds and mirroring the upper triangle.
- **Fit:** 100 four-parameter curve fits with 200 data points each, alternating exponential decay and Gaussian peaks, both with an affine baseline. Alien uses forward-mode Jacobians; the references pass closed-form Jacobians into equivalent diagonally damped LM loops. Every fit has final cost below `1e-15`.

Each arm must match the same signed integer checksum for every timed run. The checksum quantizes every output coordinate at `1e-5` and weights it by `1 + (index % 17)`. This checks numerical results, not equivalence of allocation, dispatch or Jacobian construction costs.

## Example run

One pinned logical CPU on an AMD EPYC Genoa machine. The 1-minute host load was 17.44 at the start and 17.49 at the end (192 logical CPUs). C used GCC 15.2 `-O3 -march=native -ffp-contract=off`; Rust used native tuning; the remaining arms used Go 1.27, Node 24, and Python 3.12 with NumPy 2.5. The C source also passed a separate Clang ASan, UBSan and LSan build on all three workloads.

| Workload | Alien `-O2` (ms) | C (ms) | Rust (ms) | Go (ms) | Node (ms) | NumPy (ms) | Checksum |
|---|---:|---:|---:|---:|---:|---:|---:|
| Reverse gradient | 1046.58 | 7.85 | 6.91 | 6.58 | 20.16 | 21.70 | `-650304968720` |
| Hyper-dual Hessian | 22.17 | 1.03 | 1.35 | 1.37 | 38.26 | 50.93 | `1158122900` |
| LM fits | 284.97 | 7.47 | 6.81 | 19.32 | 88.72 | 80.72 | `40455000` |

Specializing hot arithmetic to avoid allocating generic derivative rules reduced Alien's medians from 1235.05 to 1046.58 ms (gradient), 48.39 to 22.17 ms (Hessian), and 581.75 to 284.97 ms (fits), with identical quantized checksums. The specialized compiled references are still faster. The largest remaining comparisons include tape recording and compaction versus a fixed reverse recurrence, and four seeded residual passes versus one analytic Jacobian evaluation. These results should not be interpreted as performance ratios between equivalent general-purpose AD implementations.
