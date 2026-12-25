# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

This benchmark compares in-process RFC 8878 decompression in pure Alien with system C `libzstd` 1.5.5.

- **Alien arm:** [`lib/zstd.aln`](../../lib/zstd.aln) with the reusable `ZCtx` workspace from [`lib/zstd_wksp.aln`](../../lib/zstd_wksp.aln), compiled at `-O2 --strict-types`. The decoder has no C, FFI or syscall dependencies.
- **C arms:** a [driver](bench_libzstd.c) compiled with `-O3 -march=native` over the shared system library `/lib64/libzstd.so.1`. The library itself is the distribution build.
- **Method:** seven balanced, rotated rounds on one pinned AMD EPYC-Genoa CPU. Each round runs three warmup and 15 timed iterations per arm.
- **Correctness:** the [runner](run_bench.aln) stops unless every process reproduces the expected SHA-256 digest.
- **Proofs:** Lean proofs and production mutants are in [`bench/verify/zstd`](../verify/zstd/). The timing run does not execute them.

## Headline results

Alien has the faster median on all nine workloads against both C arms at [`35e30cb8c5`](https://github.com/alienlang/alien/commit/35e30cb8c5c250ab4c3e6a8e7ab20df3b97c93e8). Eight leads have no overlap between the seven Alien samples and either C arm. The `pages_64k_l3_nocheck` lead is narrow and its ranges overlap, so it remains **Active WIP**.

Both C arms reuse the decompression context. They call `ZSTD_decompressDCtx` for ordinary frames and `ZSTD_decompress_usingDDict` for dictionary frames.

- Geometric means of median speed:
  - Faster C arm on each workload: **1.123x**.
  - Reused output buffer (`dctx`): **1.124x**.
  - Fresh output buffer (`alloc`, including `malloc` and `free` per chunk): **1.126x**.
- `pages_64k_l3_nocheck` is near parity (**Active WIP**):
  - Alien: `1,817,211 ns` median (`1,808,568` to `1,922,661 ns`).
  - C `dctx`: `1,839,164 ns` median (`1,834,337` to `1,846,755 ns`).
  - C `alloc`: `1,845,364 ns` median (`1,835,960` to `1,874,377 ns`).
  - Alien is faster in five of seven rounds against each C arm. Its other two rounds (`1,916,120` and `1,922,661 ns`) are slower than every C sample. All samples are retained.
  - Earlier captures at [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab) also varied. Two measured `1.0056x` and `1.0066x` against `dctx`. A third, rejected for host disturbance, measured `0.7096x`.

## Measurement conditions

- **Source:** the library and benchmark come from [`35e30cb8c5`](https://github.com/alienlang/alien/commit/35e30cb8c5c250ab4c3e6a8e7ab20df3b97c93e8). The compiler was built at [`1baa83649d`](https://github.com/alienlang/alien/commit/1baa83649d55c5a16f75dcf939a1ce3986dea35c), with no `src/` or Zstandard changes between the two commits. `results.json` does not record a source SHA.
- **CPU selection:** CPU 18 was 98.7% idle and its sibling CPU 19 was 99.0% idle over a three-second sample before the run. This does not measure contention during timing.
- **Load:** the one-minute average moved from 18.60 to 18.38 during timing on a shared 166-CPU host.
- **Noise:** every median is within `1.7%` of its minimum across all 27 arms. The largest upper outlier is `7.9%` above its median (`source_l9_nocheck`, C `alloc`).
- **Scope:** this is one capture on one x86-64 host. Differences from earlier captures are not a controlled before-and-after comparison.

These timings exclude process startup. The [frame-decode suite](../xlang/README.md#frame-decode-results) includes it and reports different results.

## Standalone decoder size

These sizes are for one `zstd/decompress` caller, without benchmark inputs. All seven builds are smaller than at [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab). The change includes library and compiler work between the two commits.

- **x86-64 Linux (`-Os --lib-dir lib`):** **258,712 B** (`-3.08%` vs `266,928 B`).
- **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **205,904 B** (`-4.76%` vs `216,200 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **131,128 B** (`-2.12%` vs `133,962 B`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **101,551 B** (`-2.08%` vs `103,711 B`).
- **x86-64 Linux (`-O2 --lib-dir lib`):** **487,712 B** (`-8.47%` vs `532,848 B`).
- **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **333,160 B** (`-10.81%` vs `373,544 B`).
- **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **277,687 B** (`-3.49%` vs `287,726 B`).

## Per-workload throughput

Throughput is raw output in decimal MB/s, calculated from the median. All samples are in [`results.json`](results.json).

- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - Alien: **911.2 MB/s**.
  - C `dctx`: `665.2 MB/s` (Alien `1.3698x`).
  - C `alloc`: `665.7 MB/s` (Alien `1.3687x`).
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio):
  - Alien: **12,685.8 MB/s**.
  - C `dctx`: `10,876.4 MB/s` (Alien `1.1664x`).
  - C `alloc`: `10,727.1 MB/s` (Alien `1.1826x`).
- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio):
  - Alien: **3,195.3 MB/s**.
  - C `dctx`: `2,801.0 MB/s` (Alien `1.1407x`).
  - C `alloc`: `2,804.7 MB/s` (Alien `1.1393x`).
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio):
  - Alien: **1,421.5 MB/s**.
  - C `dctx`: `1,249.2 MB/s` (Alien `1.1380x`).
  - C `alloc`: `1,250.7 MB/s` (Alien `1.1366x`).
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio):
  - Alien: **4,943.6 MB/s**.
  - C `dctx`: `4,427.3 MB/s` (Alien `1.1166x`).
  - C `alloc`: `4,451.1 MB/s` (Alien `1.1106x`).
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio):
  - Alien: **4,063.3 MB/s**.
  - C `dctx`: `3,718.5 MB/s` (Alien `1.0927x`).
  - C `alloc`: `3,717.9 MB/s` (Alien `1.0929x`).
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio):
  - Alien: **1,437.0 MB/s**.
  - C `dctx`: `1,343.9 MB/s` (Alien `1.0693x`).
  - C `alloc`: `1,338.9 MB/s` (Alien `1.0732x`).
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio):
  - Alien: **2,572.1 MB/s**.
  - C `dctx`: `2,467.8 MB/s` (Alien `1.0422x`).
  - C `alloc`: `2,442.9 MB/s` (Alien `1.0529x`).
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, near parity, **Active WIP**):
  - Alien: **2,308.1 MB/s**.
  - C `dctx`: `2,280.5 MB/s` (Alien `1.0121x`).
  - C `alloc`: `2,272.9 MB/s` (Alien `1.0155x`).

## Reproducing

Choose a physical core whose two hardware threads are idle. The recorded run used CPU 18.

```sh
./bench/zstd/run_bench.aln --cpu 18 --rounds 7 --iters 15 --warmup 3 --out-json bench/zstd/results.json
```
