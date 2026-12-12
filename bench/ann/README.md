# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native`), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact Brute-Force L2 Top-10 (1c and 8c)**: 10,000 x 128-dim L2 brute-force top-10 across 200 queries on 1 pinned core (`taskset -c 0`) and 8 pinned cores (`taskset -c 0-7`: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads, NumPy 8-thread OpenBLAS), gated on identical exact top-10 ID checksums across all arms.

## Latest Results (3 Interleaved Rounds, Median ms, `results.json`)

- **HNSW build (10k x 128d, M=16, efC=128):**
  - **Alien (`-O2`):** **499.70** (#1)
  - **C (`-O3`, AVX2+FMA):** 631.20
  - **Rust (AVX2+FMA):** 549.57
  - **Go:** 1115.31
  - **Node V8:** 1893.94
  - **Python/NumPy:** 22455.49
  - **Check:** recall >= 0.96
- **HNSW query (1,000 top-10, efS=64):**
  - **Alien (`-O2`):** **30.54** (#1)
  - **C (`-O3`, AVX2+FMA):** 43.71
  - **Rust (AVX2+FMA):** 39.39
  - **Go:** 78.05
  - **Node V8:** 140.29
  - **Python/NumPy:** 837.20
  - **Check:** recall = 0.9938 (all 6)
- **PQ-16 ADC scan (50k x 128d, 200 queries, Active WIP):**
  - **Alien (`-O2`):** 49.71
  - **C (`-O3`, AVX2+FMA):** **49.69**
  - **Rust (AVX2+FMA):** 63.83
  - **Go:** 68.70
  - **Node V8:** 222.53
  - **Python/NumPy:** 1308.29
  - **Check:** chk = 3718295226
- **Exact L2 top-10 (10k x 128d, 200q, 1c, Active WIP):**
  - **Alien (`-O2`):** 25.69
  - **C (`-O3`, AVX2+FMA):** **22.00**
  - **Rust (AVX2+FMA):** 22.09
  - **Go:** 116.33
  - **Node V8:** 305.39
  - **Python/NumPy:** 45.81
  - **Check:** chk = 1702593292
- **Exact L2 top-10 (10k x 128d, 200q, 8c, Active WIP):**
  - **Alien (`-O2`):** 6.88
  - **C (`-O3`, AVX2+FMA):** **5.45**
  - **Rust (AVX2+FMA):** 5.81
  - **Go:** 29.43
  - **Node V8:** 170.30
  - **Python/NumPy:** 49.83
  - **Check:** chk = 1702593292

Notes & Open Compiler Optimization Opportunities:
- Alien leads all 6 arms on HNSW build (1.26x vs C, 1.10x vs Rust) and HNSW query (1.43x vs C, 1.29x vs Rust), and matches C on PQ-16 ADC scan (49.71 ms vs 49.69 ms, 1.28x faster than Rust) thanks to contiguous 8-lane-padded slabs, batched `f32-vec-dot-batch`, `u8-vec-adc-rows`, and zero-allocation generation-stamped beam search (`f32-beam-search`).
- On Exact L2 1c and 8c (Active WIP), L2-tiled 512-row corpus slabs across 64-query tiles reduced L3/DRAM traffic (`26.79 -> 25.69 ms` 1c, `7.16 -> 6.88 ms` 8c). C and Rust fuse `dot_f32`, `norms[i] - 2*dot`, and the top-10 threshold test in one register pass, whereas Alien executes three passes (`f32-vec-dot-rows`, `add-norms-off!`, `f64-beam-merge`); a fused runtime `f32-vec-l2-beam-rows` kernel is an open compiler/runtime optimization opportunity.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
