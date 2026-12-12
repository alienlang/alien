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

## Current Results and Open Compiler Optimization Opportunities

Latest CPU-72 (`72-79` for 8c) GCC 15.2.1 measurements (`results.json`, C ASan+UBSan+LSan pass):

- **`PageRank`:** Alien **59.99 ms** (#1 vs C 73.83 ms, Rust 79.80 ms, Go 125.65 ms, Node 228.75 ms, Python 8236.96 ms)
- **`Brandes 1c`:** Alien **80.64 ms** (#1 vs C 99.64 ms, Rust 111.02 ms, Go 124.87 ms, Node 143.15 ms, Python 1479.41 ms)
- **`Brandes 8c`:** Alien **22.57 ms** (#1 vs C 25.99 ms, Rust 31.45 ms, Go 32.29 ms, Node 56.64 ms, Python 460.55 ms)
- **`Triangles + k-core + Louvain`:** Alien **42.50 ms** (beats Go 42.67 ms, Node 66.44 ms, Python 1311.96 ms; vs C 31.34 ms, Rust 36.67 ms)

Open compiler optimization opportunities on `Triangles + k-core + Louvain`:

- **Indirect-indexed BCE and checked-once CSR invariants:** `scan-unit-simple` (~30% of `communities`) and `arcs-undir-unit-row` (~13%) emit per-edge bounds checks on `adj[p] < n` and community table indices `lt[c]`, and `graph-louvain` re-runs `simple-checked?` to defend against forged struct vectors. Range-proven `i32-vec` indexing and compiler-sealed opaque struct constructors would eliminate both costs.
