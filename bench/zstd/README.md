# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln), zero C/FFI/syscall dependencies, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer, CPU `62`):** **0.845x** (`1 #1` win on `int64_col_l3_nocheck` at **1.094x**; `8` trailing rows marked `Active WIP (optimization in progress)`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **0.846x**.
- **Speed vs Size Pareto Profile (`binary_sizes` in [`results.json`](results.json), measured with identical standalone `zstd/decompress` caller and flags against the matched pre-optimization baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **265,960 B** (`-7.79%` vs `288,432 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **220,616 B** (`-11.88%` vs `250,344 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **138,164 B** (`-14.23%` vs `161,091 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **107,345 B** (`-7.75%` vs `116,366 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`, 3-way BMI2+AVX2/AVX-512 loop-versioned):** **541,544 B** (`+4.93%` vs `516,104 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **368,768 B** (`-1.85%` vs `375,736 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **313,669 B** (`+1.39%` vs `309,360 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - **Pure Alien (`-O2`):** **838.0 MB/s** (**1.094x `#1`** vs C `dctx` `766.2 MB/s`, **1.093x** vs C `alloc` `766.5 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,888.5 MB/s** (`0.882x` vs C `dctx` `3,275.7 MB/s`, `0.880x` vs C `alloc` `3,283.4 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,273.7 MB/s** (`0.868x` vs C `dctx` `1,466.8 MB/s`, `0.876x` vs C `alloc` `1,454.5 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,092.7 MB/s** (`0.836x` vs C `dctx` `1,306.4 MB/s`, `0.839x` vs C `alloc` `1,301.9 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,515.3 MB/s** (`0.829x` vs C `dctx` `4,238.8 MB/s`, `0.831x` vs C `alloc` `4,229.7 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **10,575.1 MB/s** (`0.806x` vs C `dctx` `13,112.8 MB/s`, `0.806x` vs C `alloc` `13,115.2 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **4,102.4 MB/s** (`0.796x` vs C `dctx` `5,151.5 MB/s`, `0.785x` vs C `alloc` `5,225.4 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,276.3 MB/s** (`0.786x` vs C `dctx` `2,897.8 MB/s`, `0.792x` vs C `alloc` `2,875.2 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,906.3 MB/s** (`0.751x` vs C `dctx` `2,539.5 MB/s`, `0.754x` vs C `alloc` `2,528.9 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --out-json bench/zstd/results.json
```
