# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann.ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native`), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact brute-force L2 top-10:** 200 queries over 10,000 vectors of 128 dimensions. The one-core and eight-core runs must produce identical top-10 ID checksums across all implementations. The parallel implementations use Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads and NumPy with eight OpenBLAS threads.

## Recorded results

[Median times](results.json) in milliseconds. Five rounds on CPU 14 or CPUs `14,21,47,63,94,114,128,133`. One-minute load fell from 37.40 to 35.40.

- Eight-core exact search is a near-tie. Alien and C differ by less than 0.4% at the median. Both C and Rust have lower minimum times than Alien.
- HNSW query times varied. The slowest samples reached 42.4 ms for Alien and 60.2 ms for C.

Alien has the lowest median on all 5 workloads among the implementations measured. Its geometric mean speedup over the fastest available C, Rust or Go baseline per workload is **1.563x**.

- **`exact_1c`** (checksum `1702593292`):
  - Alien: 9.152 ms.
  - C: 20.903 ms.
  - Go: 100.673 ms.
  - Node.js: 236.052 ms.
  - NumPy: 19.321 ms.
  - Rust: 20.924 ms.
- **`exact_8c`** (checksum `1702593292`):
  - Alien: 5.469 ms.
  - C: 5.489 ms.
  - Go: 25.482 ms.
  - Node.js: 127.371 ms.
  - NumPy: 33.847 ms.
  - Rust: 5.751 ms.
- **`hnsw_build`** (recall at 10 of at least 0.96):
  - Alien: 345.985 ms.
  - C: 590.524 ms.
  - Go: 988.033 ms.
  - Node.js: 1,605.550 ms.
  - NumPy: 20,351.654 ms.
  - Rust: 491.063 ms.
- **`hnsw_query`** (recall at 10: 0.9932 for Alien, 0.9938 for the other implementations):
  - Alien: 25.646 ms.
  - C: 37.826 ms.
  - Go: 67.089 ms.
  - Node.js: 116.393 ms.
  - NumPy: 723.111 ms.
  - Rust: 33.498 ms.
- **`pq16_adc`** (checksum `3718295226`):
  - Alien: 18.932 ms.
  - C: 41.575 ms.
  - Go: 60.621 ms.
  - Node.js: 180.355 ms.
  - NumPy: 1,066.212 ms.
  - Rust: 55.120 ms.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
