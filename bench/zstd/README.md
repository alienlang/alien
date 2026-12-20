# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln), zero C/FFI/syscall dependencies, 62 Lean 4.36.0 theorems with `0 sorry`) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on an idle pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer, CPU `156`, all 27 arms `med/min <= 1.038`):** **0.795x** (`1 #1` win on `int64_col_l3_nocheck` at **1.070x**; `8` trailing rows marked `Active WIP (optimization in progress)`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **0.794x**.
- **Speed vs Size Pareto Profile (`binary_sizes` in [`results.json`](results.json), measured with identical standalone `zstd/decompress` caller and flags against the matched pre-optimization baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **266,072 B** (`-7.75%` vs `288,432 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **221,296 B** (`-11.60%` vs `250,344 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **144,860 B** (`-10.08%` vs `161,091 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **110,950 B** (`-4.65%` vs `116,366 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`, BMI2+SSE4.1 loop-versioned):** **574,616 B** (`+11.34%` vs `516,104 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **381,952 B** (`+1.65%` vs `375,736 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **329,802 B** (`+6.61%` vs `309,360 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - **Pure Alien (`-O2`):** **715.9 MB/s** (**1.070x `#1`** vs C `dctx` `669.2 MB/s`, **1.072x** vs C `alloc` `667.6 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,304.0 MB/s** (`0.833x` vs C `dctx` `2,765.1 MB/s`, `0.823x` vs C `alloc` `2,800.4 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,884.3 MB/s** (`0.783x` vs C `dctx` `3,683.9 MB/s`, `0.781x` vs C `alloc` `3,692.9 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **972.5 MB/s** (`0.783x` vs C `dctx` `1,242.4 MB/s`, `0.779x` vs C `alloc` `1,247.9 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,041.6 MB/s** (`0.775x` vs C `dctx` `1,344.0 MB/s`, `0.782x` vs C `alloc` `1,331.5 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,894.7 MB/s** (`0.768x` vs C `dctx` `2,465.6 MB/s`, `0.769x` vs C `alloc` `2,462.4 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **8,088.8 MB/s** (`0.750x` vs C `dctx` `10,787.0 MB/s`, `0.753x` vs C `alloc` `10,741.6 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,206.2 MB/s** (`0.724x` vs C `dctx` `4,431.3 MB/s`, `0.721x` vs C `alloc` `4,444.4 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,629.4 MB/s** (`0.718x` vs C `dctx` `2,268.7 MB/s`, `0.716x` vs C `alloc` `2,276.8 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
