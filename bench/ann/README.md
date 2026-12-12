# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native`), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact Brute-Force L2 Top-10 (1c and 8c)**: 10,000 x 128-dim L2 brute-force top-10 across 200 queries on 1 pinned core (`taskset -c 0`) and 8 pinned cores (`taskset -c 0-7`: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads, NumPy 8-thread OpenBLAS), gated on identical exact top-10 ID checksums across all arms.

## Latest Results (3 Interleaved Rounds, Median ms, `results.json`)

- **HNSW build (10k x 128d, M=16, efC=128):**
  - **Alien (`-O2`):** **516.27**
  - **C (`-O3`, AVX2+FMA):** 639.72
  - **Rust (AVX2+FMA):** 575.49
  - **Go:** 1202.89
  - **Node V8:** 2014.54
  - **Python/NumPy:** 22935.91
  - **Check:** recall >= 0.96
- **HNSW query (1,000 top-10, efS=64):**
  - **Alien (`-O2`):** **32.96**
  - **C (`-O3`, AVX2+FMA):** 44.40
  - **Rust (AVX2+FMA):** 41.67
  - **Go:** 83.95
  - **Node V8:** 146.07
  - **Python/NumPy:** 880.92
  - **Check:** recall = 0.9938 (all 6)
- **PQ-16 ADC scan (50k x 128d, 200 queries):**
  - **Alien (`-O2`):** **45.99**
  - **C (`-O3`, AVX2+FMA):** 49.77
  - **Rust (AVX2+FMA):** 63.80
  - **Go:** 67.28
  - **Node V8:** 229.63
  - **Python/NumPy:** 1330.31
  - **Check:** chk = 3718295226
- **Exact L2 top-10 (10k x 128d, 200q, 1c):**
  - **Alien (`-O2`):** 26.79
  - **C (`-O3`, AVX2+FMA):** **22.06**
  - **Rust (AVX2+FMA):** 22.24
  - **Go:** 116.68
  - **Node V8:** 364.41
  - **Python/NumPy:** 47.20
  - **Check:** chk = 1702593292
- **Exact L2 top-10 (10k x 128d, 200q, 8c):**
  - **Alien (`-O2`):** 7.16
  - **C (`-O3`, AVX2+FMA):** **5.52**
  - **Rust (AVX2+FMA):** 5.67
  - **Go:** 29.78
  - **Node V8:** 174.71
  - **Python/NumPy:** 49.58
  - **Check:** chk = 1702593292

Notes & Open Compiler Optimization Opportunities:
- Alien leads all 6 arms on HNSW build (1.24x vs C, 1.11x vs Rust), HNSW query (1.35x vs C, 1.26x vs Rust), and PQ-16 ADC scan (1.08x vs C, 1.39x vs Rust) thanks to contiguous 8-lane-padded slabs, batched `f32-vec-dot-batch`, `u8-vec-adc-rows`, and zero-allocation generation-stamped beam search (`f32-beam-search`).
- On Exact L2 1c and 8c, C and Rust fuse `dot_f32`, `norms[i] - 2*dot`, and the top-10 threshold test in one register pass, whereas Alien executes three separate runtime passes (`f32-vec-dot-rows` -> `f64-vec-axpy` -> `f64-beam-merge`) over an 80 KB scratch buffer plus per-row `vcvtps2pd` reduction; a fused runtime `f32-vec-l2-beam-rows` kernel is an open compiler/runtime optimization opportunity.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
