# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln) and zero-allocation reusable `ZCtx` workspace [`lib/zstd_wksp.aln`](../../lib/zstd_wksp.aln), zero C/FFI/syscall dependencies, `0.00 B/iter` steady-state heap allocation and `0` GC collections across all 9 workloads, 4-way SHA-256 parity across stateless `decompress*`, `dctx`, `zctx`, and `zctx-wksp`, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer, CPU `52`):** **0.865x** (`1 #1` win on `int64_col_l3_nocheck` at **1.051x**; `8` trailing rows marked `Active WIP (optimization in progress)`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **0.900x**.
- **Steady-State Heap Allocation (`zctx-wksp` reusable 5-vector workspace + zero-copy `DDict` borrow):** **0.00 B/iter** (`0` minor/major GC collections across all 9 single-frame, chunked, and dictionary workloads).
- **Speed vs Size Pareto Profile (`binary_sizes` in [`results.json`](results.json), measured with identical standalone `zstd/decompress` caller and flags against the matched pre-optimization baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **259,312 B** (`-10.10%` vs `288,432 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **212,944 B** (`-14.94%` vs `250,344 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **132,363 B** (`-17.83%` vs `161,091 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **102,551 B** (`-11.87%` vs `116,366 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`, 3-way BMI2+AVX2/AVX-512 loop-versioned):** **543,360 B** (`+5.28%` vs `516,104 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **364,688 B** (`-2.94%` vs `375,736 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **300,080 B** (`-3.00%` vs `309,360 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - **Pure Alien (`-O2`):** **778.8 MB/s** (**1.051x `#1`** vs C `dctx` `741.0 MB/s`, **1.045x** vs C `alloc` `745.6 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,815.2 MB/s** (`0.900x` vs C `dctx` `3,129.4 MB/s`, `0.959x` vs C `alloc` `2,936.8 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **10,857.5 MB/s** (`0.891x` vs C `dctx` `12,180.0 MB/s`, `0.872x` vs C `alloc` `12,452.3 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,267.7 MB/s** (`0.878x` vs C `dctx` `1,444.5 MB/s`, `0.911x` vs C `alloc` `1,391.4 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,207.0 MB/s** (`0.866x` vs C `dctx` `2,548.3 MB/s`, `0.809x` vs C `alloc` `2,727.6 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,336.4 MB/s** (`0.835x` vs C `dctx` `3,995.6 MB/s`, `0.837x` vs C `alloc` `3,988.5 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,037.9 MB/s** (`0.823x` vs C `dctx` `1,261.2 MB/s`, `0.823x` vs C `alloc` `1,260.6 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **3,992.4 MB/s** (`0.796x` vs C `dctx` `5,013.7 MB/s`, `1.026x` vs C `alloc` `3,891.1 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **1,829.4 MB/s** (`0.772x` vs C `dctx` `2,370.2 MB/s`, `0.854x` vs C `alloc` `2,142.5 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
