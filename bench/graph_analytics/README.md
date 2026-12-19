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

## Latest Verified Results (4/4 `#1` Clean Sweep)

Pinned CPU 40 (`40,116,4,36,48,74,90,12` distinct physical cores for 8c) GCC 15.2.1 measurements ([`results.json`](results.json), Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15, Clang 21.1.0 C ASan+UBSan+LSan pass on all 4 workloads, `1.49x` equal-suite geomean vs best native):

- **`PageRank` (`#1` overall):** Alien **36.33 ms** (**2.03x** faster than C `73.72 ms`, **2.25x** Rust `81.85 ms`, **3.45x** Go `125.52 ms`, **3.94x** Node `143.29 ms`, **211.75x** Python `7,692.90 ms`).
- **`Brandes 1c` (`#1` overall):** Alien **75.05 ms** (**1.33x** faster than C `100.17 ms`, **1.46x** Rust `109.78 ms`, **1.65x** Go `123.79 ms`, **1.90x** Node `142.95 ms`, **21.45x** Python `1,609.75 ms`).
- **`Brandes 8c` (`#1` overall):** Alien **20.97 ms** (**1.62x** faster than C `33.92 ms`, **2.14x** Rust `44.91 ms`, **2.18x** Go `45.78 ms`, **2.76x** Node `57.96 ms`, **30.70x** Python `643.69 ms`).
- **`Triangles + k-core + Louvain` (`#1` overall):** Alien **28.06 ms** (**1.12x** faster than C `31.51 ms`, **1.31x** Rust `36.70 ms`, **1.53x** Go `42.80 ms`, **2.39x** Node `67.13 ms`, **50.36x** Python `1,413.16 ms`).
