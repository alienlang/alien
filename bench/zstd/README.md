# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln), zero C/FFI/syscall dependencies, 62 Lean 4.36.0 theorems with `0 sorry`) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on an idle pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer):** **0.786x** (`1 #1` win on `int64_col_l3_nocheck` at **1.061x**; `8` trailing rows marked `Active WIP (optimization in progress)`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **0.791x**.
- **Speed vs Size Pareto Profile (`binary_sizes` in [`results.json`](results.json), measured with identical standalone `zstd/decompress` caller and flags against the matched pre-optimization baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **266,040 B** (`-7.76%` vs `288,432 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **221,944 B** (`-11.34%` vs `250,344 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **144,000 B** (`-10.61%` vs `161,091 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **110,455 B** (`-5.08%` vs `116,366 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`, BMI2+SSE4.1 loop-versioned):** **574,640 B** (`+11.34%` vs `516,104 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **383,392 B** (`+2.04%` vs `375,736 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **331,009 B** (`+7.00%` vs `309,360 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - **Pure Alien (`-O2`):** **806.6 MB/s** (**1.061x `#1`** vs C `dctx` `760.3 MB/s`, **1.063x** vs C `alloc` `759.0 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,712.5 MB/s** (`0.830x` vs C `dctx` `3,268.3 MB/s`, `0.834x` vs C `alloc` `3,250.6 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,015.7 MB/s** (`0.781x` vs C `dctx` `1,300.0 MB/s`, `0.785x` vs C `alloc` `1,293.3 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,221.7 MB/s** (`0.777x` vs C `dctx` `2,860.5 MB/s`, `0.781x` vs C `alloc` `2,844.2 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,228.0 MB/s** (`0.768x` vs C `dctx` `4,202.3 MB/s`, `0.765x` vs C `alloc` `4,219.9 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,108.5 MB/s** (`0.759x` vs C `dctx` `1,460.3 MB/s`, `0.771x` vs C `alloc` `1,438.3 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **9,527.8 MB/s** (`0.727x` vs C `dctx` `13,111.2 MB/s`, `0.731x` vs C `alloc` `13,032.4 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,844.0 MB/s** (`0.726x` vs C `dctx` `5,293.8 MB/s`, `0.730x` vs C `alloc` `5,265.1 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,772.2 MB/s** (`0.697x` vs C `dctx` `2,541.0 MB/s`, `0.707x` vs C `alloc` `2,506.3 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
