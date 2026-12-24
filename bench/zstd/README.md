# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln) and zero-allocation reusable `ZCtx` workspace [`lib/zstd_wksp.aln`](../../lib/zstd_wksp.aln), zero C/FFI/syscall dependencies, `0.00 B/iter` steady-state heap allocation and `0` GC collections across all 9 workloads, 4-way SHA-256 parity across stateless `decompress*`, `dctx`, `zctx`, and `zctx-wksp`, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline results

Alien leads on eight of nine medians against the faster C arm per workload. The geometric mean fell from `1.114x` to `1.104x` since the previous run. All three arms took longer on each workload, so this comparison does not isolate the effect of a code change.

Both [C arms](bench_libzstd.c) reuse the decompression context. They call `ZSTD_decompressDCtx` for ordinary frames and `ZSTD_decompress_usingDDict` for dictionary frames.

- Reused output buffer (`dctx`): **1.106x** geometric mean speedup for Alien.
- Fresh output buffer (`alloc`, including `malloc` and `free` per chunk): **1.107x**.
- `pages_64k_l3_nocheck` remains **Active WIP (optimization in progress)**. All three seven-round ranges overlap:
  - Alien: `1,843,702 ns` median.
  - C `dctx`: `1,837,170 ns`.
  - C `alloc`: `1,841,178 ns`.

The single capture used CPU 60. Both hardware threads were at least 98% idle over three seconds before the run. One-minute load went from `19.89` to `19.53`. Across 27 arms, each median was within 3.8% of its minimum. Alien `source_l9_nocheck` had the widest relative range (`852,391` to `1,366,599 ns`). The run used the library at `4ce8a5f95de` and a fixed-point compiler built from `6bea84f6b2c`. The three earlier page-decoding runs used different code and are not repeats of this capture.

## Standalone decoder size

All seven builds of the same `zstd/decompress` caller grew. These sizes exclude benchmark inputs.

- **x86-64 Linux (`-Os --lib-dir lib`):** **266,928 B** (`+3.08%` vs `258,960 B`).
- **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **217,576 B** (`+3.05%` vs `211,144 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **135,437 B** (`+5.83%` vs `127,978 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **105,002 B** (`+6.32%` vs `98,764 B`).
- **x86-64 Linux (`-O2 --lib-dir lib`):** **557,424 B** (`+9.14%` vs `510,752 B`).
- **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **381,864 B** (`+5.83%` vs `360,816 B`).
- **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **307,305 B** (`+13.72%` vs `270,226 B`).

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio, `#1`):
  - Alien: **887.5 MB/s**.
  - C `dctx`: `664.8 MB/s` (Alien `1.3351x`).
  - C `alloc`: `666.0 MB/s` (Alien `1.3325x`).
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `#1`):
  - Alien: **1,419.0 MB/s**.
  - C `dctx`: `1,246.4 MB/s` (Alien `1.1385x`).
  - C `alloc`: `1,247.1 MB/s` (Alien `1.1379x`).
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `#1`):
  - Alien: **3,166.1 MB/s**.
  - C `dctx`: `2,806.0 MB/s` (Alien `1.1283x`).
  - C `alloc`: `2,773.9 MB/s` (Alien `1.1414x`).
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `#1`):
  - Alien: **1,384.7 MB/s**.
  - C `dctx`: `1,344.5 MB/s` (Alien `1.0299x`).
  - C `alloc`: `1,332.8 MB/s` (Alien `1.0389x`).
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `#1`):
  - Alien: **12,710.8 MB/s**.
  - C `dctx`: `10,888.8 MB/s` (Alien `1.1673x`).
  - C `alloc`: `10,895.1 MB/s` (Alien `1.1667x`).
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `#1`):
  - Alien: **4,002.8 MB/s**.
  - C `dctx`: `3,666.5 MB/s` (Alien `1.0917x`).
  - C `alloc`: `3,696.1 MB/s` (Alien `1.0830x`).
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `#1`):
  - Alien: **4,741.6 MB/s**.
  - C `dctx`: `4,472.1 MB/s` (Alien `1.0603x`).
  - C `alloc`: `4,486.3 MB/s` (Alien `1.0569x`).
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `#1`):
  - Alien: **2,575.3 MB/s**.
  - C `dctx`: `2,471.3 MB/s` (Alien `1.0421x`).
  - C `alloc`: `2,467.6 MB/s` (Alien `1.0436x`).
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `Active WIP (optimization in progress)`):
  - Alien: **2,274.9 MB/s**.
  - C `dctx`: `2,283.0 MB/s` (Alien `0.9965x`).
  - C `alloc`: `2,278.1 MB/s` (Alien `0.9986x`).

## Reproducing

```sh
./bench/zstd/run_bench.aln --cpu 60 --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
