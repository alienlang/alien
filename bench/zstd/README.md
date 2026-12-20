# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln), zero C/FFI/syscall dependencies, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `11` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer, CPU `111`):** **0.838x** (`1 #1` win on `int64_col_l3_nocheck` at **1.064x**; `8` trailing rows marked `Active WIP (optimization in progress)`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **0.836x**.
- **Speed vs Size Pareto Profile (`binary_sizes` in [`results.json`](results.json), measured with identical standalone `zstd/decompress` caller and flags against the matched pre-optimization baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **261,856 B** (`-9.21%` vs `288,432 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **218,048 B** (`-12.90%` vs `250,344 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **137,936 B** (`-14.37%` vs `161,091 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **107,317 B** (`-7.78%` vs `116,366 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`, 3-way BMI2+AVX2/AVX-512 loop-versioned):** **553,840 B** (`+7.31%` vs `516,104 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **369,112 B** (`-1.76%` vs `375,736 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **311,137 B** (`+0.57%` vs `309,360 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - **Pure Alien (`-O2`):** **806.8 MB/s** (**1.064x `#1`** vs C `dctx` `758.4 MB/s`, **1.061x** vs C `alloc` `760.1 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,761.0 MB/s** (`0.888x` vs C `dctx` `3,110.5 MB/s`, `0.895x` vs C `alloc` `3,084.6 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,222.8 MB/s** (`0.858x` vs C `dctx` `1,424.8 MB/s`, `0.867x` vs C `alloc` `1,410.8 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,442.6 MB/s** (`0.829x` vs C `dctx` `4,153.7 MB/s`, `0.830x` vs C `alloc` `4,147.0 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,048.1 MB/s** (`0.817x` vs C `dctx` `1,283.5 MB/s`, `0.810x` vs C `alloc` `1,293.3 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **4,010.6 MB/s** (`0.802x` vs C `dctx` `5,001.8 MB/s`, `0.793x` vs C `alloc` `5,056.9 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,223.3 MB/s** (`0.793x` vs C `dctx` `2,805.2 MB/s`, `0.779x` vs C `alloc` `2,853.8 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **10,023.6 MB/s** (`0.781x` vs C `dctx` `12,833.9 MB/s`, `0.787x` vs C `alloc` `12,740.2 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,844.9 MB/s** (`0.750x` vs C `dctx` `2,458.5 MB/s`, `0.737x` vs C `alloc` `2,503.6 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --out-json bench/zstd/results.json
```
