# Pure-Alien Zstandard (`lib/compressors_mods/zstd.aln`) vs C `libzstd`

This benchmark compares in-process RFC 8878 decompression in pure Alien with system C `libzstd` 1.5.5.

- **Alien arm:** [`lib/compressors_mods/zstd.aln`](../../lib/compressors_mods/zstd.aln) with the reusable `ZCtx` workspace from [`lib/compressors_mods/zstd_wksp.aln`](../../lib/compressors_mods/zstd_wksp.aln), compiled at `-O2 --strict-types`. The decoder has no C, FFI or syscall dependencies.
- **C arms:** a [driver](bench_libzstd.c) compiled with `-O3 -march=native` over the shared system library `/lib64/libzstd.so.1`. The library itself is the distribution build.
- **Method:** seven balanced, rotated rounds on one pinned AMD EPYC-Genoa CPU. Each round runs three warmup and 15 timed iterations per arm.
- **Correctness:** the [runner](run_bench.aln) stops unless every process reproduces the expected SHA-256 digest.
- **Proofs:** Lean proofs and production mutants are in [`bench/verify/zstd`](../verify/zstd/). The timing run does not execute them.

## Headline results

Alien has the faster median on eight of nine workloads against both C arms at [`b64d66d192`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6). It trails both on `pages_64k_l3_nocheck`.

Both C arms reuse the decompression context. They call `ZSTD_decompressDCtx` for ordinary frames and `ZSTD_decompress_usingDDict` for dictionary frames.

- Geometric means of median speed across all nine workloads:
  - Faster C arm on each workload: **1.103x**.
  - Reused output buffer (`dctx`): **1.104x**.
  - Fresh output buffer (`alloc`, including `malloc` and `free` per chunk): **1.106x**.
- Six leads have no overlap between the seven Alien samples and either C arm.
- `pages_64k_l3_nocheck` trails (**Active WIP**):
  - Speed vs C `dctx`: **0.9945x**. Alien is slower in all seven rounds and the ranges do not overlap.
  - Speed vs C `alloc`: **0.9976x**. Alien is faster in three of seven rounds and the ranges overlap.
  - Alien: `1,851,141 ns` median (`1,850,120` to `1,860,726 ns`).
  - C `dctx`: `1,841,016 ns` median (`1,832,643` to `1,847,775 ns`).
  - C `alloc`: `1,846,705 ns` median (`1,834,898` to `1,877,421 ns`).
  - The previous capture, from source [`35e30cb8c5`](https://github.com/alienlang/alien/commit/35e30cb8c5c250ab4c3e6a8e7ab20df3b97c93e8), measured a narrow, overlapping lead of `1.0121x` against `dctx`.
- `json_l3_nocheck` leads both medians, but its ranges overlap (**Active WIP**):
  - Alien is faster than each C arm in all seven rounds.
  - Alien: `1,661,514 ns` median (`1,650,077` to `1,698,071 ns`).
  - C `dctx`: `1,725,952 ns` median (`1,690,529` to `1,738,732 ns`).
  - C `alloc`: `1,728,757 ns` median (`1,688,365` to `1,739,994 ns`).
- `source_l3_nocheck` leads both medians, but a slowdown shared by all arms makes its ranges overlap (**Active WIP**):
  - All three arms ran about 1.5x slower in the first three rounds, then recovered together. The cause was not recorded.
  - Alien is faster than each C arm in all seven rounds.
  - Alien: `1,048,236 ns` median (`1,045,112` to `1,648,474 ns`).
  - C `dctx`: `1,129,179 ns` median (`1,120,907` to `1,688,686 ns`).
  - C `alloc`: `1,132,583 ns` median (`1,120,827` to `1,703,678 ns`).

All samples are retained.

## Measurement conditions

- **Source:** the compiler, library and benchmark come from [`b64d66d192`](https://github.com/alienlang/alien/commit/b64d66d19270f259223b36dd0ad72f732b60d1e6). `results.json` does not record a source SHA.
- **CPU selection:** CPU 38 and its sibling CPU 39 were each 98.3% idle over a three-second sample before the run. This does not measure contention during timing.
- **Load:** the one-minute average moved from 9.97 to 9.81 during timing on a shared 166-CPU host.
- **Noise:** every median is within `2.4%` of its minimum across all 27 arms.
  - The slow rounds in `source_l3_nocheck` reach `57.3%` above the Alien median.
  - The largest upper outlier elsewhere is `15.8%` above its median (`dict_4k_l3_nocheck`, C `alloc`).
- **Scope:** this is one capture on one x86-64 host. Differences from earlier captures are not a controlled before-and-after comparison.

These timings exclude process startup. The [frame-decode suite](../xlang/README.md#frame-decode-results) includes it and reports different results.

## Standalone decoder size

These sizes are for one `zstd/decompress` caller, without benchmark inputs. Five of seven builds are smaller than at [`35e30cb8c5`](https://github.com/alienlang/alien/commit/35e30cb8c5c250ab4c3e6a8e7ab20df3b97c93e8). The x86-64 `-O2` build is effectively unchanged, and the AArch64 `-O2` build is larger. `lib/compressors_mods/zstd.aln` and `lib/compressors_mods/zstd_wksp.aln` did not change between the two commits, but the compiler and other library files did.

- **x86-64 Linux (`-Os --lib-dir lib`):** **-1.60%** (`254,576 B` vs `258,712 B`).
- **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **-0.87%** (`204,112 B` vs `205,904 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **-2.51%** (`127,842 B` vs `131,128 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **-2.39%** (`99,125 B` vs `101,551 B`).
- **x86-64 Linux (`-O2 --lib-dir lib`):** **+8 B** (`487,720 B` vs `487,712 B`).
- **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **+1.02%** (`336,560 B` vs `333,160 B`).
- **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **-1.02%** (`274,860 B` vs `277,687 B`).

## Per-workload throughput

Throughput is raw output in decimal MB/s, calculated from the median. Speed above `1x` means Alien is faster. All samples are in [`results.json`](results.json).

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - Speed vs C `dctx`: **1.3476x** (C: `668.5 MB/s`).
  - Speed vs C `alloc`: **1.3477x** (C: `668.4 MB/s`).
  - Alien throughput: `900.8 MB/s`.
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio):
  - Speed vs C `dctx`: **1.1316x** (C: `1,249.4 MB/s`).
  - Speed vs C `alloc`: **1.1349x** (C: `1,245.8 MB/s`).
  - Alien throughput: `1,413.9 MB/s`.
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio):
  - Speed vs C `dctx`: **1.1299x** (C: `10,949.2 MB/s`).
  - Speed vs C `alloc`: **1.1300x** (C: `10,948.0 MB/s`).
  - Alien throughput: `12,371.3 MB/s`.
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio):
  - Speed vs C `dctx`: **1.1244x** (C: `2,803.7 MB/s`).
  - Speed vs C `alloc`: **1.1226x** (C: `2,808.1 MB/s`).
  - Alien throughput: `3,152.5 MB/s`.
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio, overlapping ranges, **Active WIP**):
  - Speed vs C `dctx`: **1.0772x** (C: `3,714.5 MB/s`).
  - Speed vs C `alloc`: **1.0805x** (C: `3,703.3 MB/s`).
  - Alien throughput: `4,001.3 MB/s`.
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio):
  - Speed vs C `dctx`: **1.0687x** (C: `1,344.1 MB/s`).
  - Speed vs C `alloc`: **1.0793x** (C: `1,330.9 MB/s`).
  - Alien throughput: `1,436.4 MB/s`.
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio):
  - Speed vs C `dctx`: **1.0537x** (C: `4,486.5 MB/s`).
  - Speed vs C `alloc`: **1.0508x** (C: `4,499.2 MB/s`).
  - Alien throughput: `4,727.7 MB/s`.
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio, overlapping ranges, **Active WIP**):
  - Speed vs C `dctx`: **1.0388x** (C: `2,430.1 MB/s`).
  - Speed vs C `alloc`: **1.0405x** (C: `2,426.2 MB/s`).
  - Alien throughput: `2,524.4 MB/s`.
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, trailing, **Active WIP**):
  - Speed vs C `dctx`: **0.9945x** (C: `2,278.3 MB/s`).
  - Speed vs C `alloc`: **0.9976x** (C: `2,271.2 MB/s`).
  - Alien throughput: `2,265.8 MB/s`.

## Reproducing

Choose a physical core whose two hardware threads are idle. The recorded run used CPU 38.

```sh
./bench/zstd/run_bench.aln --cpu 38 --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
