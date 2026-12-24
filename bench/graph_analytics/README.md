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

[Median times](results.json) in milliseconds. CPU 10 for single-core runs and CPUs `10,17,20,25,44,46,48,54` for parallel Brandes. One-minute load fell from 32.37 to 31.47. These timings predate later changes to the graph libraries. The runner checks the same checksum on every run and takes the median of three timings.

Alien has the lowest median on all 4 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **1.715x**.

- **`PageRank`**:
  - Alien: 27.510 ms.
  - C: 52.010 ms.
  - Rust: 54.270 ms.
  - Go: 89.310 ms.
  - Node.js: 96.810 ms.
  - Python: 5,097.020 ms.
- **`Brandes 1c`**:
  - Alien: 66.020 ms.
  - C: 109.530 ms.
  - Rust: 100.100 ms.
  - Go: 116.820 ms.
  - Node.js: 126.150 ms.
  - Python: 1,463.270 ms.
- **`Brandes 8c`**:
  - Alien: 8.600 ms.
  - C: 24.110 ms.
  - Rust: 26.130 ms.
  - Go: 28.070 ms.
  - Node.js: 43.750 ms.
  - Python: 335.310 ms.
- **`Triangles + k-core + Louvain`**:
  - Alien: 26.850 ms.
  - C: 28.880 ms.
  - Rust: 33.380 ms.
  - Go: 39.020 ms.
  - Node.js: 56.980 ms.
  - Python: 1,080.000 ms.
