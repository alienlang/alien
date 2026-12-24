# TSDB Gorilla Time-Series Benchmark (`bench/tsdb/`)

Pinned, rotated, interleaved six-language benchmark comparing Alien (`lib/store/tsdb*.aln`, `-O2`) against C11 (`-O3`, verified clean under ASan + UBSan + LSan), Rust (`-O`), Go, Node.js, and Python across three workloads with full canonical SHA-256 parity:

- **`compress`:** Gorilla delta-of-delta timestamp and XOR float64 compression of 1,000,000 telemetry samples (6.12x ratio, 2.61 B/sample).
- **`decompress`:** Full decompression of 1,000,000 samples plus range aggregate.
- **`query`:** 1,000-series label query, rate calculation, and 1-minute rollup (single-core `alien` and 8-core `pmap-vec` `alien-par`).

## Reproducing

Run from the repository root with `build/` on `PATH`:

```sh
export PATH="$PWD/build:$PATH"
./bench/tsdb/run.aln --rounds 9 --reps 5 --cpu 80 --par-cpus 80-87 --out-json bench/tsdb/results.json
```

Optional overrides: `ALIEN_CC` / `ALIEN_GCC`, `ALIEN_SANITIZER_CC`, `ALIEN_PYTHON_BIN`, `ALIEN_OUT_JSON`.

## Latest Verified Results

Each process reports its best kernel time from five repetitions. The [results](results.json) give the median of those best times over nine rounds. Single-core runs use CPU 4. The one-minute load average fell from 33.29 to 32.51. The parallel query uses CPUs `4,7,12,13,37,46,68,86`. The C sanitizer check passed with Clang 23.1.3.

Alien leads the single-core kernel comparisons for compression and decompression. Query is **Active WIP (optimization in progress)** on one core. The eight-core query has no matched eight-core rival here. Kernel timings exclude process overhead; the full process wall times tell a different story:

- Decompression: Alien takes 49.73 ms vs 47.25 ms for C (Active WIP).
- Query: even the eight-core Alien process takes 39.38 ms vs 27.75 ms for single-core C (Active WIP).

**Kernel medians** (one core unless noted):

- **`compress`** (lowest median):
  - Alien: 4.752 ms
  - C: 5.143 ms
  - Rust: 7.262 ms
  - Go: 10.197 ms
  - Node: 42.437 ms
  - Python: 399.902 ms
- **`decompress`** (lowest median):
  - Alien: 7.110 ms
  - C: 8.277 ms
  - Rust: 9.205 ms
  - Go: 9.923 ms
  - Node: 37.701 ms
  - Python: 784.581 ms
- **`query`** (single-core Active WIP vs C and Rust):
  - Alien: 7.445 ms
  - Alien (8 cores): 1.336 ms
  - C: 4.965 ms
  - Rust: 6.193 ms
  - Go: 7.833 ms
  - Node: 27.065 ms
  - Python: 730.258 ms

## Open Compiler Optimization Opportunities (Active WIP)

- Profile allocation and page faults separately from the decompression loop to explain the wall-time gap.
- Check intermediate copies in `concat-parts` and scalar returns in `tsdb_query` against the single-core query baseline.
