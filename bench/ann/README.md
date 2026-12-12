# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native`), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact Brute-Force L2 Top-10 (1c and 8c)**: 10,000 x 128-dim L2 brute-force top-10 across 200 queries on 1 pinned core (`taskset -c 0`) and 8 pinned cores (`taskset -c 0-7`: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads, NumPy 8-thread OpenBLAS), gated on identical exact top-10 ID checksums across all arms.

## Latest Results (3 Interleaved Rounds, Median ms, `results.json`)

- **HNSW build (10k x 128d, M=16, efC=128):**
  - **Alien (`-O2`):** **499.62**
  - **C (`-O3`, AVX2+FMA):** 633.51
  - **Rust (AVX2+FMA):** 564.64
  - **Go:** 1192.22
  - **Node V8:** 2075.92
  - **Python/NumPy:** 23107.13
  - **Check:** recall >= 0.96
- **HNSW query (1,000 top-10, efS=64):**
  - **Alien (`-O2`):** **31.10**
  - **C (`-O3`, AVX2+FMA):** 44.27
  - **Rust (AVX2+FMA):** 40.55
  - **Go:** 85.41
  - **Node V8:** 158.87
  - **Python/NumPy:** 877.44
  - **Check:** recall = 0.9938 (all 6)
- **PQ-16 ADC scan (50k x 128d, 200 queries):**
  - **Alien (`-O2`):** **45.93**
  - **C (`-O3`, AVX2+FMA):** 50.53
  - **Rust (AVX2+FMA):** 64.04
  - **Go:** 66.92
  - **Node V8:** 249.08
  - **Python/NumPy:** 1339.67
  - **Check:** chk = 3718295226
- **Exact L2 top-10 (10k x 128d, 200q, 1c):**
  - **Alien (`-O2`):** 28.32
  - **C (`-O3`, AVX2+FMA):** 22.91
  - **Rust (AVX2+FMA):** **22.88**
  - **Go:** 117.40
  - **Node V8:** 316.57
  - **Python/NumPy:** 46.85
  - **Check:** chk = 1702593292
- **Exact L2 top-10 (10k x 128d, 200q, 8c):**
  - **Alien (`-O2`):** 7.16
  - **C (`-O3`, AVX2+FMA):** **5.44**
  - **Rust (AVX2+FMA):** 5.70
  - **Go:** 29.85
  - **Node V8:** 171.18
  - **Python/NumPy:** 49.58
  - **Check:** chk = 1702593292

Notes & Open Compiler Optimization Opportunities:
- Alien leads all 6 arms on HNSW build (1.27x vs C, 1.13x vs Rust), HNSW query (1.42x vs C, 1.30x vs Rust), and PQ-16 ADC scan (1.10x vs C, 1.39x vs Rust) thanks to contiguous 8-lane-padded slabs, batched `f32-vec-dot-batch`, `u8-vec-adc-rows`, and zero-allocation generation-stamped beam search (`f32-beam-search`).
- On Exact L2 1c and 8c, C and Rust fuse `dot_f32`, `norms[i] - 2*dot`, and the top-10 threshold test in one register pass, whereas Alien executes three separate runtime passes (`f32-vec-dot-rows` -> `f64-vec-axpy` -> `f64-beam-merge`) over an 80 KB scratch buffer plus per-row `vcvtps2pd` reduction; a fused runtime `f32-vec-l2-beam-rows` kernel is an open compiler/runtime optimization opportunity.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
