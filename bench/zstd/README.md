# Pure-Alien Zstandard (`lib/zstd.aln`) vs C `libzstd`

This benchmark compares in-process RFC 8878 decompression in pure Alien with system C `libzstd` 1.5.5.

- **Alien arm:** [`lib/zstd.aln`](../../lib/zstd.aln) with the reusable `ZCtx` workspace from [`lib/zstd_wksp.aln`](../../lib/zstd_wksp.aln), compiled at `-O2 --strict-types`. The decoder has no C, FFI or syscall dependencies.
- **C arms:** a [driver](bench_libzstd.c) compiled with `-O3 -march=native` over the shared system library `/lib64/libzstd.so.1`. The library itself is the distribution build.
- **Method:** eleven balanced, rotated rounds on one pinned AMD EPYC-Genoa CPU (`CPU 36`). Each round runs five warmup and 15 timed iterations per arm.
- **Correctness:** the [runner](run_bench.aln) stops unless every process reproduces the expected SHA-256 digest.
- **Proofs:** Lean proofs and production mutants are in [`bench/verify/zstd`](../verify/zstd/). The timing run does not execute them.

## Headline results

Alien has the faster median on all nine workloads against both C arms (`status`: `"median-win"`, meaning `9/9` median wins while shared-host upper-tail samples overlap on seven single-frame workloads). Notably, both multi-frame workspace workloads -- `pages_64k_l3_nocheck` (`1.0641x` vs `dctx`, `1.0832x` vs `alloc`) and `dict_4k_l3_nocheck` (`1.1831x` vs `dctx`, `1.1807x` vs `alloc`) -- have strictly non-overlapping sample ranges against both C arms (`max(alien_samples_ns) < min(libzstd_dctx_samples_ns)` and `< min(libzstd_alloc_samples_ns)`).

Both C arms reuse the decompression context. They call `ZSTD_decompressDCtx` for ordinary frames and `ZSTD_decompress_usingDDict` for dictionary frames.

- Geometric means of median speed across all nine workloads:
  - Faster C arm on each workload: **1.113x**.
  - Reused output buffer (`dctx`): **1.139x**.
  - Fresh output buffer (`alloc`, including `malloc` and `free` per chunk): **1.126x**.
- Multi-frame and prepared-dictionary highlights (strictly non-overlapping sample ranges across all 11 rounds):
  - **`dict_4k_l3_nocheck`** (`wksp-fast-dict1!` 6-GPR prepared-DDict fast path): Alien `614,557 ns` median (`585,584` to `654,177 ns`) vs C `dctx` `727,087 ns` (`711,404` to `790,793 ns`, **1.1831x**) and C `alloc` `725,634 ns` (`715,821` to `780,888 ns`, **1.1807x**).
  - **`pages_64k_l3_nocheck`** (`wksp-try-fast-1blk!` + disjoint `OF -> ML -> LL` FSE-1280): Alien `1,578,972 ns` median (`1,550,309` to `1,629,538 ns`) vs C `dctx` `1,680,186 ns` (`1,659,023` to `1,716,109 ns`, **1.0641x**) and C `alloc` `1,710,300 ns` (`1,671,822` to `1,829,481 ns`, **1.0832x**).

## Measurement conditions

- **Source:** captured on the pre-amend Commit 2 code tree (`timed_git_commit`: `923e623083`, identical `lib/zstd*` to `HEAD`, stacked on Commit 1 `de87d17cd7` over [`b19e353886`](https://github.com/alienlang/alien/commit/b19e353886a5df85043d574050604cc52c9a3511) and Pass-14 [`e7fa6f8fd7`](https://github.com/alienlang/alien/commit/e7fa6f8fd7eaac9196100ea6a2670fa604ab2f11)).
- **CPU pinning & load:** pinned via `taskset -c 36` on a shared 192-CPU AMD EPYC-Genoa host (`load_before`: `157.94`, `load_after`: `161.75`). All 11 rounds per arm are retained in [`results.json`](results.json); `run_bench.aln` reports `"status": "ok"` only when all nine workloads have zero sample overlap (`"median-win"` when medians win `9/9` with shared-host tail overlap).
- **Scope:** this is one capture on one x86-64 host. These timings exclude process startup; the [frame-decode suite](../xlang/README.md#frame-decode-results) includes process startup and reports process-level wall times.

## Standalone decoder size

These sizes are for one `zstd/decompress` caller, without benchmark inputs. All seven builds are smaller than at [`b8f52659a8`](https://github.com/alienlang/alien/commit/b8f52659a8d6ab847bb88a296807ecfcb14e1fab) (incorporating [`e7fa6f8fd7`](https://github.com/alienlang/alien/commit/e7fa6f8fd7eaac9196100ea6a2670fa604ab2f11) and holding within `+0 B` to `+160 B` of same-compiler `819fe8974a`). The change includes library and compiler work between the commits.

- **x86-64 Linux (`-Os --lib-dir lib`):** **254,456 B** (`-4.67%` vs `266,928 B` at `b8f52659a8`; `+0 B` vs same-compiler `819fe8974a`).
- **AArch64 Linux (`-Os --target aarch64-linux --lib-dir lib`):** **203,352 B** (`-5.94%` vs `216,200 B` at `b8f52659a8`; `+160 B` vs same-compiler `819fe8974a`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --lib-dir lib`):** **126,692 B** (`-5.43%` vs `133,962 B` at `b8f52659a8`; `+128 B` vs same-compiler `819fe8974a`).
- **Wasm32 WASI (`-Os --target wasm32-wasi --wasm-compact --wasm-strip --lib-dir lib`):** **98,840 B** (`-4.70%` vs `103,711 B` at `b8f52659a8`; `+120 B` vs same-compiler `819fe8974a`).
- **x86-64 Linux (`-O2 --lib-dir lib`):** **487,536 B** (`-8.50%` vs `532,848 B` at `b8f52659a8`; `+0 B` vs same-compiler `819fe8974a`).
- **AArch64 Linux (`-O2 --target aarch64-linux --lib-dir lib`):** **332,344 B** (`-11.03%` vs `373,544 B` at `b8f52659a8`; `+0 B` vs same-compiler `819fe8974a`).
- **Wasm32 WASI (`-O2 --target wasm32-wasi --wasm-strip --lib-dir lib`):** **272,170 B** (`-5.41%` vs `287,726 B` at `b8f52659a8`; `+93 B` vs same-compiler `819fe8974a`).

## Per-workload throughput

Throughput is raw output in decimal MB/s, calculated from the median. Speed above `1x` means Alien is faster. All samples are in [`results.json`](results.json).

- **`source_l3_check`** (`4.0 MiB` raw + XXH64 checksum, `19.37x` ratio):
  - Alien: **3,291.7 MB/s**.
  - C `dctx`: `2,624.3 MB/s` (Alien `1.2543x`).
  - C `alloc`: `2,843.1 MB/s` (Alien `1.1578x`).
- **`huff_heavy_l1_nocheck`** (`4.0 MiB` raw, 4-stream Huffman heavy, `2.52x` ratio):
  - Alien: **1,375.4 MB/s**.
  - C `dctx`: `1,107.6 MB/s` (Alien `1.2417x`).
  - C `alloc`: `1,100.2 MB/s` (Alien `1.2501x`).
- **`dict_4k_l3_nocheck`** (`256 x 4 KiB` formatted-dictionary frames, `7.02x` ratio, non-overlapping):
  - Alien: **1,706.2 MB/s**.
  - C `dctx`: `1,442.2 MB/s` (Alien `1.1831x`).
  - C `alloc`: `1,445.0 MB/s` (Alien `1.1807x`).
- **`source_l3_nocheck`** (`4.0 MiB` raw, `19.37x` ratio):
  - Alien: **4,175.0 MB/s**.
  - C `dctx`: `3,626.5 MB/s` (Alien `1.1513x`).
  - C `alloc`: `3,558.5 MB/s` (Alien `1.1733x`).
- **`int64_col_l3_nocheck`** (`4.0 MiB` raw, `4.62x` ratio):
  - Alien: **781.2 MB/s**.
  - C `dctx`: `692.9 MB/s` (Alien `1.1274x`).
  - C `alloc`: `652.3 MB/s` (Alien `1.1976x`).
- **`source_l9_nocheck`** (`4.0 MiB` raw level-9 compressed, `23.60x` ratio):
  - Alien: **4,466.5 MB/s**.
  - C `dctx`: `4,036.8 MB/s` (Alien `1.1065x`).
  - C `alloc`: `4,387.8 MB/s` (Alien `1.0179x`).
- **`json_l3_nocheck`** (`4.0 MiB` raw telemetry JSON, `12.57x` ratio):
  - Alien: **2,319.9 MB/s**.
  - C `dctx`: `2,130.2 MB/s` (Alien `1.0890x`).
  - C `alloc`: `2,198.6 MB/s` (Alien `1.0552x`).
- **`pages_64k_l3_nocheck`** (`64 x 64 KiB` independent page frames, `11.50x` ratio, non-overlapping):
  - Alien: **2,656.4 MB/s**.
  - C `dctx`: `2,496.3 MB/s` (Alien `1.0641x`).
  - C `alloc`: `2,452.4 MB/s` (Alien `1.0832x`).
- **`match_heavy_l3_nocheck`** (`4.0 MiB` raw LZ77 match-dominated, `120.73x` ratio):
  - Alien: **13,333.7 MB/s**.
  - C `dctx`: `12,687.0 MB/s` (Alien `1.0510x`).
  - C `alloc`: `12,804.1 MB/s` (Alien `1.0414x`).

## Reproducing

Choose a physical core whose two hardware threads are idle.

```sh
./bench/zstd/run_bench.aln --cpu 36 --rounds 11 --iters 15 --warmup 5 --out-json bench/zstd/results.json
```
