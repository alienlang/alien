# Pure ANN Vector Search 6-Language Benchmark (`bench/ann/`)

Pinned, interleaved six-language benchmark comparing Alien (`exp.ann`, `-O2`) against standalone C11 (`-O3 -march=native` with matched 16-lane AVX2+FMA3 `dot_f32`, verified clean under ASan + UBSan + LSan with `-march=native`), Rust (`-O -C target-cpu=native` with matched 16-lane AVX2+FMA3 `dot_f32`), Go (4-accumulator `dotF32`), Node V8 (4-accumulator `dotF32`), and Python/NumPy (OpenBLAS) across three shared binary workloads:

1. **HNSW Build + Query**: 10,000 x 128-dim clustered vectors (`M=16`, `ef_construction=128`, L2-squared) plus 1,000 Top-10 ANN queries (`ef_search=64`), gated on exact `recall@10 >= 0.96` against brute-force truth.
2. **PQ-16 ADC Scan**: 50,000 x 128-dim vectors compressed to 16-byte Product Quantization codes (`M=16`, `K=256`, `dsub=8`), scanning all 50,000 codes across 200 queries with exact FNV-1a top-10 ID checksum parity across all 6 arms.
3. **Exact Brute-Force L2 Top-10 (1c and 8c)**: 10,000 x 128-dim L2 brute-force top-10 across 200 queries on 1 pinned core (`taskset -c 0`) and 8 pinned cores (`taskset -c 0-7`: Alien `pmap-vec`, C pthreads, Rust scoped threads, Go goroutines, Node worker threads, NumPy 8-thread OpenBLAS), gated on identical exact top-10 ID checksums across all arms.

## Latest Results (5 Interleaved Rounds, Median ms)

| Workload | Alien (`-O2`) | C (`-O3`, AVX2+FMA) | Rust (AVX2+FMA) | Go | Node V8 | Python/NumPy | Check |
|---|---:|---:|---:|---:|---:|---:|---|
| HNSW build (10k x 128d, M=16, efC=128) | **434.15** | 584.48 | 494.38 | 1059.57 | 1676.47 | 21195.12 | recall >= 0.96 |
| HNSW query (1,000 top-10, efS=64) | **25.55** | 38.79 | 35.25 | 72.15 | 125.54 | 800.76 | recall = 0.9938 (all 6) |
| PQ-16 ADC scan (50k x 128d, 200 queries) | 88.52 | **42.74** | 55.00 | 60.28 | 182.43 | 992.11 | chk = 3718295226 |
| Exact L2 top-10 (10k x 128d, 200q, 1c) | 21.94 | 20.91 | 21.02 | 100.37 | 236.04 | **13.58** | chk = 1702593292 |
| Exact L2 top-10 (10k x 128d, 200q, 8c) | 6.70 | **4.90** | 5.87 | 20.53 | 122.90 | 11.06 | chk = 1702593292 |

Notes:
- Alien leads all 6 arms on both HNSW build (1.35x vs C, 1.14x vs Rust) and HNSW query (1.52x vs C, 1.38x vs Rust) thanks to contiguous 8-lane-padded slabs, batched `f32-vec-dot-batch`, and zero-allocation generation-stamped beam search (`f32-beam-search`).
- On Exact L2 1c, Alien matches C/Rust within 5% (NumPy uses OpenBLAS AVX-512 SGEMM `Q @ X.T` for single-core batch GEMM; on 8 cores Alien's `pmap-vec` beats NumPy by 1.65x).
- On PQ-16 ADC scan, `u8-vec-adc-rows` stages chunk distances into a scratch buffer before `f64-beam-merge` whereas C/Rust/Go fuse the 4-way unrolled LUT gather with an inline top-10 threshold test in registers (`88.52 ms` vs C `42.74 ms`); closing that remaining gap would require a fused runtime ADC top-k builtin.

## Reproducing

Run from the repository root:

```sh
PATH="$PWD/build:$PATH" ./bench/ann/run.aln [cpu1] [cpu8] [rounds]
```

Optional overrides: `ALIEN_BIN`, `ALIEN_CC`, `ALIEN_RUSTC`, `ALIEN_GO_BIN`, `ALIEN_NODE_BIN`, `ALIEN_PYTHON_BIN`, `ALIEN_SANITIZER_CC`.
