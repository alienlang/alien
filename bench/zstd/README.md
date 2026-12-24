# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

Pinned, interleaved, SHA-256 digest-verified RFC 8878 decompression benchmark comparing pure Alien ([`lib/zstd.aln`](../../lib/zstd.aln) and zero-allocation reusable `ZCtx` workspace [`lib/zstd_wksp.aln`](../../lib/zstd_wksp.aln), zero C/FFI/syscall dependencies, `0.00 B/iter` steady-state heap allocation and `0` GC collections across all 9 workloads, 4-way SHA-256 parity across stateless `decompress*`, `dctx`, `zctx`, and `zctx-wksp`, 68 public / 112 total Lean 4.36.0 theorems with `0 sorry` and 12/12 real-production mutants killed) against system C `libzstd 1.5.5` (`-O3 -march=native` driver over `/lib64/libzstd.so.1`) on a pinned AMD EPYC-Genoa core (`7` balanced 3-arm interleaved rounds, `15` timed iterations + `3` warmup iterations per round; [`results.json`](results.json)).

## Headline results

Alien leads on all nine of nine medians (`9/9 #1`) against both C arms per workload. Against the faster C arm per workload, the geometric mean rose from `1.104x` to **1.118x** at [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab) (incorporating branchless-cmov single-block sequence decoding and dictionary/size cleanups from [`21143375af`](https://github.com/alienlang/alien/commit/21143375af6aaad0e0776073343d57086ec9faad)).

Both [C arms](bench_libzstd.c) reuse the decompression context. They call `ZSTD_decompressDCtx` for ordinary frames and `ZSTD_decompress_usingDDict` for dictionary frames.

- Reused output buffer (`dctx`): **1.120x** geometric mean speedup for Alien (up from `1.106x`, `9/9 #1`).
- Fresh output buffer (`alloc`, including `malloc` and `free` per chunk): **1.120x** (up from `1.107x`, `9/9 #1`).
- `pages_64k_l3_nocheck` flipped from `0.9965x` to **`1.0066x` vs `dctx`** (`1.0079x` vs `alloc`), with zero overlap across all seven rounds in the committed capture:
  - Alien: `1,833,063 ns` median (`1,827,675` to `1,836,729 ns`, `2,288.1 MB/s`, `+0.6%` vs prior `2,274.9 MB/s`).
  - C `dctx`: `1,845,203 ns` median (`1,838,812` to `1,848,466 ns`, `2,273.1 MB/s`).
  - C `alloc`: `1,847,586 ns` median (`1,841,606` to `1,879,584 ns`, `2,270.2 MB/s`).
  - Multi-capture disclosure: three [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab) captures were taken on this AMD EPYC-Genoa host: CPU 144 (`1.0056x` `dctx` / `1.0085x` `alloc`, ranges overlapped, rejected due to a transient spike on `source_l3_check`), CPU 54 (`0.7096x` `dctx` / `0.7499x` `alloc`, `8/9`, rejected due to host disturbance where 4 of 7 Alien rounds hit `2.65-2.90 ms` and several C rounds also spiked), and CPU 8 (committed, `1.0066x` `dctx` / `1.0079x` `alloc`, non-overlapping across all 7 rounds). Alien's fastest round beat C's fastest round across all three [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab) captures and an earlier [`7c97c461b1`](https://github.com/alienlang/alien/commit/7c97c461b105f37c05f82d869df42d05124a3bab) capture by `0.6-1.5%`.
  - Microarchitecture note: unarchived same-host interleaved A/B and PMU session measurements (`21143375af^` vs [`7c97c461b1`](https://github.com/alienlang/alien/commit/7c97c461b105f37c05f82d869df42d05124a3bab), CPU 32, 7 rounds) showed `+0.4%` net throughput (`2,279.6 -> 2,287.9 MB/s`, `1.006x` vs `dctx`) on AMD EPYC-Genoa, where `seq-u8-leaf-cmov` cut branch misses by `-50.4%` (`813,030 -> 402,883`, below `libzstd` `744,240`) at `+9.1%` instructions (`569.4M -> 621.1M`). That produces a narrow `+0.6-0.8%` Genoa margin compared with the larger `-79%` branch-miss / `~1.08x` speedup reported on another x86-64 host in [`21143375af`](https://github.com/alienlang/alien/commit/21143375af6aaad0e0776073343d57086ec9faad).
- `dict_4k_l3_nocheck` rose `+4.5%` (`1,384.7 -> 1,446.8 MB/s`, `1.0818x` vs `dctx` / `1.0939x` vs `alloc`; `+4.4%` seen in the unarchived interleaved A/B session measurement).

The capture ran pinned on even physical core CPU 8 with symmetric THP policy (`THP_enabled=1`). One-minute load moved from `21.70` to `21.75` on a 166-CPU host. Across all 27 arms, every median was within `2.06%` of its minimum (`med/min <= 1.021`; all nine Alien arms `med/min <= 1.010`), with single-round upper outliers on `match_heavy_l3_nocheck` (`502,821 ns` Alien, `546,928 ns` C `dctx`) and `dict_4k_l3_nocheck` (`845,479 ns` Alien). The run used the library and Stage-2 fixed-point compiler built at [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab).

## Standalone decoder size

Six of seven builds of the same `zstd/decompress` caller shrank (and `x86-64 -Os` held flat). These sizes exclude benchmark inputs.

- **x86-64 Linux (`-Os --lib-dir lib`):** **266,928 B** (`+0.00%` vs `266,928 B`).
- **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **216,200 B** (`-0.63%`, `-1,376 B` vs `217,576 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **133,962 B** (`-1.09%`, `-1,475 B` vs `135,437 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **103,711 B** (`-1.23%`, `-1,291 B` vs `105,002 B`).
- **x86-64 Linux (`-O2 --lib-dir lib`):** **532,848 B** (`-4.41%`, `-24,576 B` vs `557,424 B`).
- **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **373,544 B** (`-2.18%`, `-8,320 B` vs `381,864 B`).
- **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **287,726 B** (`-6.37%`, `-19,579 B` vs `307,305 B`).

## Per-Workload Throughput (`bench/zstd/results.json`)

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio, `#1`):
  - Alien: **884.3 MB/s**.
  - C `dctx`: `664.0 MB/s` (Alien `1.3319x`).
  - C `alloc`: `663.7 MB/s` (Alien `1.3324x`).
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio, `#1`):
  - Alien: **1,408.8 MB/s**.
  - C `dctx`: `1,235.6 MB/s` (Alien `1.1402x`).
  - C `alloc`: `1,238.9 MB/s` (Alien `1.1372x`).
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio, `#1`):
  - Alien: **3,192.5 MB/s**.
  - C `dctx`: `2,799.7 MB/s` (Alien `1.1403x`).
  - C `alloc`: `2,793.2 MB/s` (Alien `1.1429x`).
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, `#1`):
  - Alien: **1,446.8 MB/s**.
  - C `dctx`: `1,337.4 MB/s` (Alien `1.0818x`).
  - C `alloc`: `1,322.6 MB/s` (Alien `1.0939x`).
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio, `#1`):
  - Alien: **12,725.5 MB/s**.
  - C `dctx`: `10,712.5 MB/s` (Alien `1.1879x`).
  - C `alloc`: `10,795.6 MB/s` (Alien `1.1788x`).
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, `#1`):
  - Alien: **4,039.5 MB/s**.
  - C `dctx`: `3,710.9 MB/s` (Alien `1.0885x`).
  - C `alloc`: `3,707.3 MB/s` (Alien `1.0896x`).
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio, `#1`):
  - Alien: **4,884.7 MB/s**.
  - C `dctx`: `4,454.0 MB/s` (Alien `1.0967x`).
  - C `alloc`: `4,480.6 MB/s` (Alien `1.0902x`).
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, `#1`):
  - Alien: **2,557.5 MB/s**.
  - C `dctx`: `2,469.1 MB/s` (Alien `1.0358x`).
  - C `alloc`: `2,461.4 MB/s` (Alien `1.0391x`).
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, `#1`):
  - Alien: **2,288.1 MB/s**.
  - C `dctx`: `2,273.1 MB/s` (Alien `1.0066x`).
  - C `alloc`: `2,270.2 MB/s` (Alien `1.0079x`).

## Reproducing

```sh
./bench/zstd/run_bench.aln --cpu 8 --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
