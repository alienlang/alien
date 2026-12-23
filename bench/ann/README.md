# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann.ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native`), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact Brute-Force L2 Top-10 (1c and 8c)**: 10,000 x 128-dim L2 brute-force top-10 across 200 queries on 1 pinned core (`taskset -c 0`) and 8 pinned cores (`taskset -c 0-7`: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads, NumPy 8-thread OpenBLAS), gated on identical exact top-10 ID checksums across all arms.

## Latest Results (5 Interleaved Rounds, Median ms, `results.json`)

Pinned to sibling-clean CPU1 `24` and 8 distinct physical cores `24,22,34,134,140,32,10,38`, GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Node v24.19.0, Python 3.12.15 / NumPy 2.5.5, Clang 21.1.0 C ASan+UBSan+LSan PASS (all 1c compiled & NumPy arms `med/min <= 1.059`, all Alien arms `<= 1.147`; 8c rival noise on Rust `1.246`, Go `1.309`, NumPy `2.019`, and `pq16_adc` Node `1.159` disclosed). Alien sweeps **5/5 (`100%`) `#1`** (`1.36x` equal-suite geomean vs best native):

- **HNSW build (10k x 128d, M=16, efC=128, `#1` overall):**
  - **Alien (`-O2`):** **391.32** (**1.42x** vs Rust `557.38`, **1.62x** vs C `633.94`, **2.89x** vs Go `1,132.31`, **4.93x** vs Node `1,928.19`, **61.17x** vs Python/NumPy `23,939.07`)
  - **C (`-O3`, AVX2+FMA):** 633.94
  - **Rust (AVX2+FMA):** 557.38
  - **Go:** 1132.31
  - **Node V8:** 1928.19
  - **Python/NumPy:** 23939.07
  - **Check:** recall >= 0.96
- **HNSW query (1,000 top-10, efS=64, `#1` overall):**
  - **Alien (`-O2`):** **29.60** (**1.37x** vs Rust `40.48`, **1.45x** vs C `42.83`, **2.70x** vs Go `79.87`, **4.64x** vs Node `137.23`, **30.11x** vs Python/NumPy `891.19`)
  - **C (`-O3`, AVX2+FMA):** 42.83
  - **Rust (AVX2+FMA):** 40.48
  - **Go:** 79.87
  - **Node V8:** 137.23
  - **Python/NumPy:** 891.19
  - **Check:** recall = 0.9932 Alien / 0.9938 rivals (all >= 0.96)
- **PQ-16 ADC scan (50k x 128d, 200 queries, `#1` overall):**
  - **Alien (`-O2`):** **36.24** (**1.39x** vs C `50.20`, **1.79x** vs Rust `64.83`, **1.90x** vs Go `68.87`, **6.51x** vs Node `235.82`, **37.97x** vs Python/NumPy `1,375.91`)
  - **C (`-O3`, AVX2+FMA):** 50.20
  - **Rust (AVX2+FMA):** 64.83
  - **Go:** 68.87
  - **Node V8:** 235.82
  - **Python/NumPy:** 1375.91
  - **Check:** chk = 3718295226
- **Exact L2 top-10 (10k x 128d, 200q, 1c, `#1` overall):**
  - **Alien (`-O2`):** **12.90** (**1.72x** vs C `22.19`, **1.81x** vs Rust `23.34`, **3.73x** vs Python/NumPy `48.15`, **9.18x** vs Go `118.41`, **24.17x** vs Node `311.77`)
  - **C (`-O3`, AVX2+FMA):** 22.19
  - **Rust (AVX2+FMA):** 23.34
  - **Go:** 118.41
  - **Node V8:** 311.77
  - **Python/NumPy:** 48.15
  - **Check:** chk = 1702593292
- **Exact L2 top-10 (10k x 128d, 200q, 8c, `#1` overall):**
  - **Alien (`-O2`):** **6.29** (**1.02x** vs Rust `6.39`, **1.03x** vs C `6.47`, **4.81x** vs Go `30.26`, **13.27x** vs Python/NumPy `83.39`, **26.61x** vs Node `167.28`)
  - **C (`-O3`, AVX2+FMA):** 6.47
  - **Rust (AVX2+FMA):** 6.39
  - **Go:** 30.26
  - **Node V8:** 167.28
  - **Python/NumPy:** 83.39
  - **Check:** chk = 1702593292

Notes:
- Alien leads all 6 arms across all 5 workloads (HNSW build `1.42x` Rust / `1.62x` C, HNSW query `1.37x` Rust / `1.45x` C, PQ-16 ADC scan `1.39x` C / `1.79x` Rust, Exact L2 1c `1.72x` C / `1.81x` Rust, and Exact L2 8c `1.02x` Rust / `1.03x` C).

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
