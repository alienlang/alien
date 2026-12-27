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

## Compression benchmark

[`run_compress_bench.aln`](run_compress_bench.aln) sweeps six synthetic corpora, or four synthesized real-file corpora with `--real-corpus`, across levels 1, 3, 6, 9, 12 and 19. The Alien worker is [`bench_compress.aln`](bench_compress.aln), and the C worker is [`bench_compress_libzstd.c`](bench_compress_libzstd.c). No results from it are published yet, because the encoder is still catching up with the decoder.

The driver believes what the encoder declares, not what the command line asked for. That rule drives most of the design:

- The worker's `caps` operation declares two ceilings and the context mode, then probes which checksum requests the encoder honors. `zstd-compress-opts-par` accepts levels 0 to 9, so `alien_api_max_level` is 9. Every level from 6 up picks the same scan parameters, though, which means levels 7 to 9 repeat level 6 byte for byte on every input. The driver therefore times against an effective ceiling of 6 (`alien_max_level`), because a digest probe can't distinguish level 9 from level 6 and shouldn't pretend otherwise. The encoder also always writes the XXH64 checksum, so the harness reports `alien_check: 1`.
- A level above the effective ceiling is `unsupported`. The row keeps the libzstd reference arms, but it has no Alien compression arm and no head-to-head Alien vs libzstd ratio. `--allow-clamped` runs Alien at the effective ceiling itself and marks the row `clamped`, and that row doesn't publish a head-to-head ratio either. The per-arm `raw_to_compressed_ratio` values still appear, since they only describe each arm on its own.
- A supported level doesn't earn a comparison just by running. Before timing a corpus, the driver probes every Alien level up to the highest one its rows need, so leaving level 1 out of the sweep won't hide anything. When a level produces the exact same SHA-256 frame as an earlier level on that corpus, the row records `alien_same_frame_as_level`, prints the duplicate plainly, and withholds its head-to-head speed and size ratios as JSON `null`. This isn't hypothetical: on the current 1 MiB source corpus, levels 3 and 6 both produce the level 1 frame. Their arm times remain in the JSON as real observations, but they don't collect a higher-level ratio for level 1 work. Repeating an effective level in a later row counts as a duplicate too.
- Only a supported, distinct level with a matching checksum mode carries a compression comparison. While Alien always writes the checksum, its opponent is `libzstd --check`, and the checksum-off arm stays a reference. The console also gives the size ratio a direction, as in "Alien frame 3.29x larger", rather than leaving readers to guess whose frame grew. Once the worker passes a checksum option through and the encoder honors `check=0`, the probe moves the comparison without a driver change.
- The worker itself refuses a level above the effective ceiling and an ignored checksum request, so a caller can't time either by accident.

Context reuse stays visible, because it isn't matched yet. Alien compression is stateless through `zstd-compress-opts-par`, while libzstd reuses a `ZSTD_CCtx`. Decompression reuses a workspace on both sides. The console, the JSON header and every arm record name the mode they used. When `zstd/make-cctx` lands, the worker threads that context through its timed loop and reports `reusable-cctx`, and the driver needs no matching change.

Each round rotates every compression and decompression arm together through a Williams order (`bench/balanced-order`). Rotation alone isn't carryover balance, though, so each row records its `arm_count` and answers `carryover_balanced` for itself. The answer is true only when `--rounds` is a positive multiple of that row's arm count. Rows with an Alien arm have 8 arms and unsupported rows have 6, which is why 8 rounds balance only the first kind, 6 rounds balance only the second, and a publishable sweep containing both needs a multiple of 24. Shorter tracking runs stay useful for iteration, but the JSON labels them unbalanced wherever they are. Decompression takes its own `--dec-iters` and `--dec-warmup`, because it runs much faster than compression.

Setup writes the frames once and discards its times, and every later round must reproduce the same compressed size and SHA-256 for each arm. That check also proves each decoder read the frame setup wrote. Both decoders read the identical libzstd frames, so decompression ratios hold even where compression ratios don't.

Every worker re-proves the golden SHA-256 before it reports a time, and it doesn't stop there. Each timed loop checks its output length on every iteration, then hashes the destination buffer it actually left behind once the last sample is recorded. Hashing after timing costs the samples nothing, while still keeping a byte flip in the final timed output from borrowing the digest of an untimed verification call. The driver checks that `timed_sha256` against the frame digest for compression arms and the golden raw digest for decompression arms, on both the Alien and C sides.

The JSON keeps every timed sample and every round median, with the median of round medians as the headline. The header records the git revision and dirty state, the C compiler version, the resolved libzstd, the declared capabilities and the load around the run. It hashes both compiler binaries as well, because `build/alien` is the front end and it delegates code generation to `build/alien-compiler`, so the front end alone wouldn't identify the compiler that built the worker. Those facts come from before timing, apart from the closing load average.

Strict pinning is the default and takes exactly one CPU id. `taskset` accepts `--cpu 0-3`, but a benchmark pinned to four CPUs isn't pinned, so the driver rejects ranges and lists before it probes the kernel mask. Use `--allow-unpinned` for container tracking only, and the JSON records `"pinned": false`. Numeric flags are just as strict: rounds, iteration counts, warmups and levels take plain digits, and values such as `abc` or `2x` stop the run with the flag named.

### Real-file corpora

The six default corpora each stress one codec path, so they compress far better than files anyone actually has. `--real-corpus` swaps in four synthesized real-file mixes instead, at the same levels and under every rule above. Nothing is read from disk and no corpus is downloaded, which means the digests depend only on the seeds in the driver.

- `realsrc` is a brace-language code base: file headers, doc comments, functions that reference their own locals, structs, constants, tests, error handling, and indentation that follows the block depth.
- `realdoc` is Markdown documentation with headings, wrapped prose, lists, code and configuration fences, notes, links, and changelog entries.
- `realelf` is a static library of relocatable objects. Each object carries an ELF header, x86-64-shaped code with prologues and alignment padding, rodata strings, relocated data, relocations, symbols, mangled names, debug line bytes, and section headers. It has the byte mix a linker reads rather than a valid link, and the code says so.
- `realjson` is structured logs whose schema follows the emitting service, with advancing timestamps, trace ids, nested metrics, tags, and error stacks.

Sentences come together compositionally from phrases, clauses, and measured details, because a handful of fixed templates compressed far better than real documents do. Real prose reuses words and short phrases instead, and the generator gives the encoder that same problem. Exact 1 MiB and 4 MiB sizes truncate the final unit. The self-test checks that all four stay exact, deterministic, distinct from each other, and heterogeneous, and it fails if a text corpus degenerates into mostly repeated lines or if the draw hash stops spreading 4,000 draws evenly across four buckets.

Each row leads with relative numbers before it prints any throughput. A matched compression row gives speed as `Nx` with its signed percentage, then the raw/compressed ratio delta in percent and the frame-size delta that explains it. Decompression gives both frame speeds the same way, and its ratio delta is zero because both decoders read one identical frame. The JSON (schema 4) carries the same percentages beside the ratios, with `null` wherever the level rules withhold a comparison.

Warm GC allocation gets measured on every row rather than assumed from the loop's shape. The driver reruns the decoder on both frames, checksum verification included, and the encoder when it ran, under `--gc-stats` at two iteration counts whose setup, verification, and printed output are identical, so for decompression (where `ARENA_PEAK` is 0) the `ALLOC_BYTES` difference is exactly what the extra warm iterations allocated; for compression it is a GC-heap lower bound that excludes the encoder's own internal per-block `with-arena` regions. The counts have equal digit widths, because the worker allocates its `--args` string and one extra digit can cross an 8-byte boundary at some temp path lengths; the self-test sweeps eight consecutive path lengths to keep that from coming back. Decompression has to come back at 0 B/iter with no arena or the run stops, since its workspace is reusable. Compression runs outside the timed loop's `with-arena`, where evacuation into the old generation wouldn't increment `ALLOC_BYTES` and hid hundreds of KiB per iteration behind a zero. The JSON therefore carries `zero_alloc_per_iter` only on the gated decompression frames. The probe doesn't format timed samples, which would otherwise swamp the difference with a few dozen bytes per sample, and it still hashes the buffer the loop left behind.

### Reproducing the compression run

Run the self-test first. It needs no pinning and publishes nothing, but it does compile the workers and probe the real encoder. The ceiling probe checks both sides of the effective ceiling on a real corpus, with no bypass at level 19: the level below has to differ, while the level above and level 19 have to match where those levels exist. A ceiling declared too low fails even when a plateau ends a few levels up, and one declared inside a plateau fails because the level below it isn't distinct. Missing `cc` or a confirmed missing libzstd skips only the C checks, whereas a C worker that won't compile fails the self-test.

```sh
PATH="$PWD/build:$PATH" ./bench/zstd/run_compress_bench.aln --self-test
PATH="$PWD/build:$PATH" ./bench/zstd/run_compress_bench.aln --cpu 38 --rounds 24 --iters 5 --hi-iters 3 --warmup 2 --dec-iters 15 --dec-warmup 3 --size both --out-json bench/zstd/compress_results.json
PATH="$PWD/build:$PATH" ./bench/zstd/run_compress_bench.aln --real-corpus --cpu 38 --rounds 24 --iters 5 --hi-iters 3 --warmup 2 --dec-iters 15 --dec-warmup 3 --size both --out-json bench/zstd/real_corpus_results.json
cc -O3 -Wall -Wextra bench/zstd/bench_compress_libzstd.c -lzstd -o /tmp/bench_compress_c
```

For tracking in a container, `--real-corpus --allow-unpinned --rounds 1 --iters 2 --hi-iters 1 --dec-iters 5` runs the whole real-file sweep in one command. It isn't publishable, and the JSON says why.

The 24 rounds are the point of that command, since they're what balance both row shapes at once. Add `--allow-clamped` when you want the Alien ceiling arm beside the level 9, 12 and 19 reference arms. Use `--levels` and `--corpora` to cut the sweep down while iterating, and expect any shorter round count to come back labeled unbalanced where its rows don't complete whole cycles.
