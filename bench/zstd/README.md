# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln), zero C/FFI/syscall dependencies, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `11` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer, CPU `191`):** **0.805x** (`1 #1` win on `int64_col_l3_nocheck` at **1.076x**; `8` trailing rows marked `Active WIP (optimization in progress)`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **0.802x**.
- **Speed vs Size Pareto Profile (`binary_sizes` in [`results.json`](results.json), measured with identical standalone `zstd/decompress` caller and flags against the matched pre-optimization baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **266,072 B** (`-7.75%` vs `288,432 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **221,176 B** (`-11.65%` vs `250,344 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **145,247 B** (`-9.84%` vs `161,091 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **111,341 B** (`-4.32%` vs `116,366 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`, 3-way BMI2+AVX2/AVX-512 loop-versioned):** **590,808 B** (`+14.47%` vs `516,104 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **381,632 B** (`+1.57%` vs `375,736 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **341,771 B** (`+10.48%` vs `309,360 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - **Pure Alien (`-O2`):** **826.6 MB/s** (**1.076x `#1`** vs C `dctx` `768.1 MB/s`, **1.074x** vs C `alloc` `769.8 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,715.1 MB/s** (`0.822x` vs C `dctx` `3,304.8 MB/s`, `0.825x` vs C `alloc` `3,290.2 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,055.5 MB/s** (`0.798x` vs C `dctx` `1,322.3 MB/s`, `0.797x` vs C `alloc` `1,323.6 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,173.4 MB/s** (`0.795x` vs C `dctx` `1,476.3 MB/s`, `0.799x` vs C `alloc` `1,468.8 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **9,803.4 MB/s** (`0.785x` vs C `dctx` `12,481.0 MB/s`, `0.745x` vs C `alloc` `13,161.6 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,308.4 MB/s** (`0.781x` vs C `dctx` `4,238.3 MB/s`, `0.784x` vs C `alloc` `4,219.5 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,206.1 MB/s** (`0.756x` vs C `dctx` `2,916.6 MB/s`, `0.758x` vs C `alloc` `2,909.4 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,982.2 MB/s** (`0.754x` vs C `dctx` `5,281.6 MB/s`, `0.762x` vs C `alloc` `5,228.1 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,839.9 MB/s** (`0.722x` vs C `dctx` `2,549.1 MB/s`, `0.724x` vs C `alloc` `2,541.2 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --out-json bench/zstd/results.json
```
