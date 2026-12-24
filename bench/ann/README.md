# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann.ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native` in prior runs), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact brute-force L2 top-10:** 200 queries over 10,000 vectors of 128 dimensions. The one-core and eight-core runs must produce identical top-10 ID checksums across all implementations. The parallel implementations use Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads and NumPy with eight OpenBLAS threads.

## Recorded results

[Median times](results.json) in milliseconds. Five rounds on CPU 14 (1c) and eight distinct even physical cores `14,122,64,22,74,116,134,76` (8c), symmetric THP policy (GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.12.15 / NumPy 2.5.5). One-minute load moved from 17.51 to 26.97 on a 166-CPU host. C sanitizer runtimes (`libasan`/`libclang_rt.asan`) were unavailable on this host (`c_sanitizers: false` recorded in `results.json`; prior runs verified C11 clean under ASan+UBSan+LSan; all 30 timed arms ran).

- All 5 Alien arms have `med/min <= 1.057` (`pq16_adc 1.012`, `exact_8c 1.037`, `exact_1c 1.047`, `hnsw_build 1.056`, `hnsw_query 1.057`).
- Eight-core exact search: Alien median (`4.506 ms`, min `4.346 ms`, `med/min 1.037`) leads Rust median (`5.114 ms`, `1.135x`, vs prior `1.052x`) and C median (`6.343 ms`, `1.408x`, vs prior `1.004x`) on 8 distinct physical cores; however, C (min `3.687 ms`, `med/min 1.720`) and Rust (min `3.630 ms`, `med/min 1.409`) achieved lower single-round minimums with wider 8-core spread (Go `med/min 1.508`), flagged for a higher-round follow-up.
- HNSW query slowest samples reached `46.585 ms` for Alien, `66.845 ms` for C, `66.314 ms` for Rust (`med/min 1.117`), and `260.499 ms` for Node (`med/min 1.265`).
- NumPy `exact_1c` shifted from `19.321` to `50.463 ms` (`2.61x`, driving `ann` Python `16.493x -> 22.140x` and lifting headline Python to `19.763x`), flagged for a NumPy/OpenBLAS setup check.

Alien has the lowest median on all 5 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **1.632x** (up from `1.563x`; `pq16_adc` rose `2.196x -> 3.050x` and `exact_8c` rose `1.052x -> 1.135x` vs Rust / `1.004x -> 1.408x` vs C, while `exact_1c` moved `9.152 -> 10.602 ms` [`2.284x -> 2.018x`, `-11.7%`], `hnsw_query` `25.646 -> 39.402 ms` [`1.306x -> 1.210x`, `-7.3%`], and `hnsw_build` `345.985 -> 452.356 ms` [`1.419x -> 1.368x`, `-3.6%`], with the `> 5%` ratio drops flagged for follow-up).

- **`exact_1c`** (checksum `1702593292`):
  - Alien: 10.602 ms.
  - C: 22.371 ms.
  - Go: 118.585 ms.
  - Node.js: 314.957 ms.
  - NumPy: 50.463 ms.
  - Rust: 21.391 ms.
- **`exact_8c`** (checksum `1702593292`):
  - Alien: 4.506 ms.
  - C: 6.343 ms.
  - Go: 23.623 ms.
  - Node.js: 144.715 ms.
  - NumPy: 44.174 ms.
  - Rust: 5.114 ms.
- **`hnsw_build`** (recall at 10 of at least 0.96):
  - Alien: 452.356 ms.
  - C: 681.043 ms.
  - Go: 1,322.074 ms.
  - Node.js: 2,461.024 ms.
  - NumPy: 24,465.006 ms.
  - Rust: 618.950 ms.
- **`hnsw_query`** (recall at 10: 0.9932 for Alien, 0.9938 for the other implementations):
  - Alien: 39.402 ms.
  - C: 49.783 ms.
  - Go: 99.043 ms.
  - Node.js: 225.827 ms.
  - NumPy: 929.111 ms.
  - Rust: 47.684 ms.
- **`pq16_adc`** (checksum `3718295226`):
  - Alien: 16.431 ms.
  - C: 50.111 ms.
  - Go: 68.373 ms.
  - Node.js: 214.588 ms.
  - NumPy: 1,469.020 ms.
  - Rust: 64.194 ms.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
