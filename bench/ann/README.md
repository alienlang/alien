# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann.ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native` in prior runs), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact brute-force L2 top-10:** 200 queries over 10,000 vectors of 128 dimensions. The one-core and eight-core runs must produce identical top-10 ID checksums across all implementations. The parallel implementations use Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads and NumPy with eight OpenBLAS threads.

## Recorded results

[Median times](results.json) in milliseconds at [`9b2f1c72fc`](https://github.com/alienlang/alien/commit/9b2f1c72fc5c564caf5618ca47433078e686325a). Five interleaved rounds on CPU 184 (1c) and contiguous 8-core block `184-191` (8c), symmetric `PR_SET_THP_DISABLE=0` (GCC 15.2.1, Rust 1.100.0, Go 1.27.4, Node v24.19.0, Python 3.14.11 / NumPy 2.5.5). One-minute load moved from 44.43 to 51.23 on a 192-CPU host. The `clang 23.1.3` C11 ASan+UBSan+LSan check passed across all 4 workloads (`c_sanitizers: true`, upgraded from `false`; all 30 timed arms ran).

- All 5 Alien arms in the checked-in run have `med/min <= 1.071` (`hnsw_build 1.007`, `hnsw_query 1.009`, `exact_1c 1.013`, `pq16_adc 1.019`, `exact_8c 1.071`), and all 1c C/Rust/Go/NumPy arms have `med/min <= 1.065`. Four rival arms exceeded `1.08` (`Node exact_8c 1.094`, `Node pq16_adc 1.115`, `C exact_8c 1.191`, `NumPy exact_8c 1.531`; down from `1.720` on `C exact_8c` previously).
- Eight-core exact search is a **statistical tie with Rust** across two valid Genoa captures at [`9b2f1c72fc`](https://github.com/alienlang/alien/commit/9b2f1c72fc5c564caf5618ca47433078e686325a): the checked-in contiguous run (`184-191`, `1.944x` best native; Alien med `5.056 ms` / min `4.719 ms` vs Rust med `5.153 ms` / min `4.831 ms` and C med `5.680 ms` / min `4.770 ms`) and an earlier scattered 8-core run (`116,74,188,100,170,98,140,160`, `1.875x` best native; Alien med `4.635 ms` / min `3.766 ms` vs Rust med `4.792 ms` / min `3.454 ms`, where Rust achieved the lower single-run minimum). Pooling all 10 rounds gives medians `5.014 ms` (Alien) vs `5.036 ms` (Rust), with Alien winning `63%` of sample pairs and sample ranges overlapping with C and Rust.
- NumPy `exact_1c` returned to `14.341 ms` (fixing the prior `50.463 ms` anomaly), while Alien `exact_1c` sped up `-38.9%` (`10.602` to `6.480 ms`, `2.213x` vs NumPy and `3.254x` vs C). Note that `NumPy exact_8c` (`39.064 ms`) is `2.72x` slower than its own 1-core row (`14.341 ms`) because its 8-thread setup does not scale on this host.

Alien has the lowest median on all 5 workloads in the checked-in run (with decisive `#1` margins on `exact_1c`, `hnsw_build`, `hnsw_query`, and `pq16_adc`, and a statistical tie with Rust on `exact_8c`). Its geometric mean speedup over the fastest available C, Rust, or Go baseline per workload is **1.944x** (up from `1.632x`; `1.875x` on the companion scattered-core run).

- **`exact_1c`** (checksum `1702593292`):
  - Alien: 6.480 ms.
  - C: 21.086 ms.
  - Go: 100.203 ms.
  - Node.js: 244.712 ms.
  - NumPy: 14.341 ms.
  - Rust: 22.128 ms.
- **`exact_8c`** (checksum `1702593292`):
  - Alien: 5.056 ms.
  - C: 5.680 ms.
  - Go: 21.942 ms.
  - Node.js: 143.736 ms.
  - NumPy: 39.064 ms.
  - Rust: 5.153 ms.
- **`hnsw_build`** (recall at 10 of at least 0.96):
  - Alien: 346.942 ms.
  - C: 605.303 ms.
  - Go: 1,021.050 ms.
  - Node.js: 1,760.832 ms.
  - NumPy: 20,196.836 ms.
  - Rust: 511.539 ms.
- **`hnsw_query`** (recall at 10: 0.9932 for Alien, 0.9938 for the other implementations):
  - Alien: 25.043 ms.
  - C: 39.414 ms.
  - Go: 71.134 ms.
  - Node.js: 129.700 ms.
  - NumPy: 739.687 ms.
  - Rust: 35.163 ms.
- **`pq16_adc`** (checksum `3718295226`):
  - Alien: 10.890 ms.
  - C: 44.074 ms.
  - Go: 61.294 ms.
  - Node.js: 193.212 ms.
  - NumPy: 1,223.486 ms.
  - Rust: 55.983 ms.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
