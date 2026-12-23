# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln) and zero-allocation reusable `ZCtx` workspace [`lib/zstd_wksp.aln`](../../lib/zstd_wksp.aln), zero C/FFI/syscall dependencies, `0.00 B/iter` steady-state heap allocation and `0` GC collections across all 9 workloads, 4-way SHA-256 parity across stateless `decompress*`, `dctx`, `zctx`, and `zctx-wksp`, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline Summary (`results.json`, 8/9 `#1` + 1 Active WIP)

- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompressDCtx`, reused buffer, CPU `152`, all 27 arms `med/min <= 1.023` [max Alien `<= 1.017`]):** **1.116x** (`8/9 #1` wins; `pages_64k_l3_nocheck` at `0.984x` stays `Active WIP (optimization in progress)` across 3 confirmatory runs: CPU 173 `0.974x`, CPU 152 `0.984x`, CPU 80 `0.967x`).
- **Geomean vs C `libzstd 1.5.5` (`ZSTD_decompress`, per-call buffer):** **1.118x** (`best_c` `min(dctx, alloc)` geomean **1.114x**, up from `1.103x`).
- **Steady-State Heap Allocation (`zctx-wksp` reusable 5-vector workspace + zero-copy `DDict` borrow):** **0.00 B/iter** (`0` minor/major GC collections across all 9 single-frame, chunked, and dictionary workloads).
- **Standalone `zstd/decompress` Binary Sizes (`binary_sizes` in [`results.json`](results.json), all 7 targets smaller than prior committed baseline):**
  - **x86-64 Linux (`-Os --lib-dir lib`):** **258,960 B** (`-0.05%` vs prior `259,080 B`)
  - **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **211,144 B** (`-0.06%` vs prior `211,264 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **127,978 B** (`-0.47%` vs prior `128,579 B`)
  - **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **98,764 B** (`-0.47%` vs prior `99,228 B`)
  - **x86-64 Linux (`-O2 --lib-dir lib`):** **510,752 B** (`-7.44%` vs prior `551,832 B`)
  - **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **360,816 B** (`-0.03%` vs prior `360,936 B`)
  - **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **270,226 B** (`-0.17%` vs prior `270,685 B`)

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **1,064.1 MB/s** (**1.391x** vs C `dctx` `764.7 MB/s`, **1.397x** vs C `alloc` `761.5 MB/s`)
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **1,562.8 MB/s** (**1.199x** vs C `dctx` `1,303.9 MB/s`, **1.191x** vs C `alloc` `1,312.6 MB/s`)
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **3,623.6 MB/s** (**1.105x** vs C `dctx` `3,278.8 MB/s`, **1.105x** vs C `alloc` `3,278.9 MB/s`)
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **1,613.4 MB/s** (**1.098x** vs C `dctx` `1,469.1 MB/s`, **1.103x** vs C `alloc` `1,463.3 MB/s`)
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **14,668.0 MB/s** (**1.097x** vs C `dctx` `13,367.7 MB/s`, **1.107x** vs C `alloc` `13,244.7 MB/s`)
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **4,560.5 MB/s** (**1.082x** vs C `dctx` `4,215.5 MB/s`, **1.089x** vs C `alloc` `4,188.1 MB/s`)
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **5,715.5 MB/s** (**1.072x** vs C `dctx` `5,330.7 MB/s`, **1.083x** vs C `alloc` `5,278.8 MB/s`)
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `#1`):
  - **Pure Alien (`-O2`):** **3,074.5 MB/s** (**1.055x** vs C `dctx` `2,914.6 MB/s`, **1.058x** vs C `alloc` `2,906.4 MB/s`)
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - **Pure Alien (`-O2`):** **2,469.5 MB/s** (`0.984x` vs C `dctx` `2,509.1 MB/s`, `0.976x` vs C `alloc` `2,529.2 MB/s`)

## Reproducing

```sh
./bench/zstd/run_bench.aln --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
