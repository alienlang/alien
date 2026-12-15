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

## Latest Verified Results (4/4 #1 Clean Sweep)

Pinned CPU 64 (`64-71` for 8c) GCC 15.2.1 measurements ([`results.json`](results.json), medians only as emitted by `run.aln`, Clang 21.1.0 C ASan+UBSan+LSan pass on all 4 workloads):

- **`PageRank` (#1 overall):** Alien **51.16 ms** (**1.45x** faster than C `74.28 ms`, **1.60x** Rust `81.69 ms`, **2.45x** Go `125.22 ms`, **2.78x** Node `142.40 ms`, **142x** Python `7,271.91 ms`).
- **`Brandes 1c` (#1 overall):** Alien **74.10 ms** (**1.35x** faster than C `100.07 ms`, **1.47x** Rust `109.27 ms`, **1.67x** Go `123.76 ms`, **1.95x** Node `144.18 ms`, **21.8x** Python `1,616.46 ms`).
- **`Brandes 8c` (#1 overall):** Alien **20.68 ms** (**1.63x** faster than C `33.68 ms`, **2.05x** Go `42.31 ms`, **2.07x** Rust `42.81 ms`, **2.90x** Node `59.99 ms`, **23.9x** Python `493.24 ms`; reproduced on a separate CPU `0-7` run at Alien `19.81 ms` vs C `33.80 ms`, Rust `42.56 ms`, Go `42.84 ms` on this EPYC Genoa host).
- **`Triangles + k-core + Louvain` (#1 overall):** Alien **29.09 ms** (**1.17x** faster than C `33.91 ms`, **1.29x** Rust `37.50 ms`, **1.45x** Go `42.13 ms`, **2.25x** Node `65.49 ms`, **50.3x** Python `1,463.98 ms`).
