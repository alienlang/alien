# Sparse graph analytics benchmark

Run from the repository root after `make -j4 compiler tools`:

```sh
PATH="$PWD/build:$PATH" ./bench/graph_analytics/run.aln
```

The runner needs Linux `taskset` and `uptime`, a C compiler, Rust, Go, Node, and Python. It accepts `ALIEN_BENCH_CPU`, `ALIEN_BENCH_CPU8`, `ALIEN_CC`, `ALIEN_SANITIZER_CC`, `ALIEN_RUSTC`, `ALIEN_GO`, `ALIEN_NODE_BIN`, and `ALIEN_PYTHON_BIN` overrides. Use a quiet group of eight distinct physical cores. Fixture generation, file parsing and CSR construction are outside the timed region. Alien measures its public API, including CSR validation; the references trust the common fixture after loading. Each process performs one checked warmup and reports the median of three samples, including the same output checksum. The three compiled reference arms and the interpreted arms use their native storage and scheduling primitives. All parallel arms keep their worker pools warm across samples; Rust uses barriers rather than per-source channels, and C, Rust, Go, Node and Alien use 32-bit CSR indices. The Python arm uses only the standard library and runs ordered scalar loops.

- **PageRank:**
  - **Fixture and algorithm:** 50,000 vertices, 400,000 directed arcs, 128 dangling nodes; compensated normalization and residual, damping 0.85, tolerance `1e-10`
  - **Pinned checksum:** 119405192
- **Brandes 1c and 8c:**
  - **Fixture and algorithm:** 1,024 vertices, 4,096 undirected edges; BFS, reverse dependency sweep and source-order reduction
  - **Pinned checksum:** 477162851
- **Triangles + k-core + Louvain:**
  - **Fixture and algorithm:** 16,384 vertices, 160,000 undirected edges; fixed-size 64-block SBM with a 97% within-block draw probability, degree-oriented intersections, degree-bin peeling, and multilevel modularity optimization
  - **Pinned checksum:** 1248811520

All six arms consume identical seeded edge lists and preserve row order. Brandes 8c runs independent sources in eight-source batches and reduces the results in the same order as 1c. Louvain uses ascending vertex order, strict modularity gain, at most 32 levels and 100 sweeps per level, and no connectedness refinement. Quantization uses half-away-from-zero bins of `1e-11` for PageRank/modularity and `1e-5` for Brandes. The 32-bit checksum includes every output lane, plus global triangle count, community count and modularity for the SBM. A separate instrumented C binary is checked on every workload with ASan, UBSan and integrated leak detection.

## Recorded results

[Median times](results.json) in milliseconds at [`9b2f1c72fc`](https://github.com/alienlang/alien/commit/9b2f1c72fc5c564caf5618ca47433078e686325a). CPU 168 for single-core runs and contiguous CPUs `168-175` for parallel Brandes (symmetric `PR_SET_THP_DISABLE=0`; GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.14.11; `clang 23.1.3` ASan+UBSan+LSan clean on all 4 workloads). One-minute load moved from 62.35 to 57.88 on a 192-CPU host. The runner checks the same checksum on every run and takes the median of three back-to-back warm timings per arm (not interleaved; smallest native margin is `1.334x`).

- Rival cross-capture shifts `> 10%` slower than the prior run: `Python PageRank` (`5,097.02 -> 8,920.91 ms`, `1.75x`, a host/Python runtime effect; using each workload's faster old-or-new Python time puts Alien vs Python at `84.2x` instead of `103.4x`), `Rust Triangles + k-core + Louvain (1.19x)`, `Rust Brandes 8c (1.14x)`, and `Python Brandes 8c & Triangles + k-core + Louvain (1.14x)`.

Alien has the lowest median on all 4 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust, or Go baseline per workload is **2.977x** (up from `1.715x`, led by `Brandes 1c` speeding up `3.18x` from `66.02` to `20.74 ms` and `Brandes 8c` `1.94x` from `8.60` to `4.44 ms`).

- **`PageRank`**:
  - Alien: 22.090 ms.
  - C: 52.930 ms.
  - Rust: 55.390 ms.
  - Go: 92.240 ms.
  - Node.js: 100.510 ms.
  - Python: 8,920.910 ms.
- **`Brandes 1c`**:
  - Alien: 20.740 ms.
  - C: 96.600 ms.
  - Rust: 103.320 ms.
  - Go: 118.090 ms.
  - Node.js: 130.570 ms.
  - Python: 1,309.690 ms.
- **`Brandes 8c`**:
  - Alien: 4.440 ms.
  - C: 23.430 ms.
  - Rust: 29.870 ms.
  - Go: 28.910 ms.
  - Node.js: 42.890 ms.
  - Python: 382.020 ms.
- **`Triangles + k-core + Louvain`**:
  - Alien: 23.660 ms.
  - C: 31.560 ms.
  - Rust: 39.800 ms.
  - Go: 41.080 ms.
  - Node.js: 60.990 ms.
  - Python: 1,232.340 ms.
