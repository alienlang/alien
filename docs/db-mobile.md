# AlienDB Mobile User Guide (`db_mobile`)

**AlienDB Mobile** ([`lib/db_mobile/`](../lib/db_mobile/), [`ext/db_mobile/`](../ext/db_mobile/)) is a local-first embedded database, instant full-text search, optional local HNSW vector search, and Merkle-tree sync SDK for **iOS**, **Android**, and the **Web**.

Every engine component is written in pure, statically typed Alien (`--caps none --strict-types`), executes against an abstract storage contract with zero ambient I/O, and compiles cleanly to native AArch64/x86-64 libraries and zero-import WebAssembly (`wasm32`). Platform shells (`ext/db_mobile/{core,ios,android,web}/`) supply the thread-confined FFI runner, POSIX and OPFS S1-S10 storage adapters, and memory/trap safety fences.

- Design specifications: [AlienDB Mobile Design](designs/db/alien-db-mobile-design.md), [Storage Adapters Design](designs/db/alien-db-mobile-storage-design.md), and [R2 External Byte Views Design](designs/compiler/alien-ext-bytes-r2-design.md)
- [Lean 4 proof inventory](verification-and-security.md#complete-lean-4-verification-inventory): 85 public / 295 total theorems.
  - [Extracted code](../bench/verify/db_mobile/DbMobileExtractedProof.lean): 35 public / 82 total.
  - [Pinned models](../bench/verify/db_mobile/DbMobileProofs.lean): 50 public / 213 total.

<p align="center">
  <img src="assets/alien-db-mobile-showcase.gif" alt="AlienDB Mobile live interactive showcase: BM25 prefix search, Wave P2-1b SIMD HNSW vector search, SQL INNER JOIN + multi-column GROUP BY, ADME v1 online DEK rotation, and verified benchmark summary" width="640"><br>
  <sub><em>Live-rendered AlienDB Mobile showcase (reproducible via <code>./examples/db_mobile/playground/render_showcase_gif.aln --check</code>).</em></sub>
</p>

---

---

## 4. Benchmarks vs SQLite3 WAL + FTS5

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-mobile-search-dark.svg">
    <img src="assets/bench/db/db-mobile-search-light.svg" alt="AlienDB Mobile vs SQLite3 FTS5 100k matched keystroke search latency" width="390">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-mobile-open-dark.svg">
    <img src="assets/bench/db/db-mobile-open-light.svg" alt="AlienDB Mobile vs SQLite3 100k load, open-view, and durable WAL OLTP" width="390">
  </picture>
</p>

Three parity-verified harnesses measure AlienDB Mobile against SQLite `3.34.1` WAL + FTS5 on Linux x86-64 (`-O2`):

1. **Search, Bulk Load, and Open Harness** ([`bench/db_mobile/run_bench.aln`](../bench/db_mobile/run_bench.aln), [`sqlite_fts5_bench.c`](../bench/db_mobile/sqlite_fts5_bench.c), [`alien_dbm_bench.aln`](../bench/db_mobile/alien_dbm_bench.aln) -> [`bench/db_mobile/results.json`](../bench/db_mobile/results.json)): identical deterministic xorshift32 Zipf corpus and typed keystroke log, verifying exact matching `match_hash` and `srank_hash` before reporting.
2. **Equal-Work Durable POSIX WAL OLTP & 10k Sync Harness**
   ([`bench/db_mobile/run_w3w4_bench.aln`](../bench/db_mobile/run_w3w4_bench.aln),
   [`w3_durable.aln`](../bench/db_mobile/w3_durable.aln),
   [`w3_leaf_s.als`](../bench/db_mobile/w3_leaf_s.als),
   [`bench_w3_durable.c`](../bench/db_mobile/bench_w3_durable.c),
   [`bench_w4_sync.aln`](../bench/db_mobile/bench_w4_sync.aln) ->
   [`bench/db_mobile/results_w3w4.json`](../bench/db_mobile/results_w3w4.json)): runs AlienDB Mobile through
   the full `adm_db_write_raw` / `adm_db_maintain_checkpoint` +
   [`adm_store_posix_s.als`](../ext/db_mobile/core/adm_store_posix_s.als) WAL `fdatasync` path (`durability=full`)
   directly against SQLite3 WAL (`synchronous=FULL`, `wal_autocheckpoint=0`), verifying order-sensitive
   64-bit FNV-1a parity over every PK, integer value, and body byte.
3. **ADME v1 Authenticated Encryption Harness** ([`bench/db_mobile/bench_seal.aln`](../bench/db_mobile/bench_seal.aln) -> [`bench/db_mobile/results_seal.json`](../bench/db_mobile/results_seal.json)): measures sealed 10k-row `ADMC` sync overhead across 516 rounds, 100x manifest seal/open, 1 MiB `ADMS` segment seal/open, and 64 KiB random-access chunk decryption.

### 4.1 10,000 Records (1,600 Keystrokes, `match_hash=336894652706431684`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`1.65 us / 19.74 us`** vs SQLite3 `41.36 us / 162.67 us` (**25.1x / 8.2x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`2.18 us / 7.34 us`** vs SQLite3 `46.18 us / 89.85 us` (**21.2x / 12.2x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`0.73 us / 1.55 us`** vs SQLite3 `1,243.53 us / 2,464.36 us` (**1,703x / 1,590x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`1.85 us / 25.59 us`**; SQLite3 FTS5 `108.43 us / 5,313.01 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (10k docs)**: AlienDB Mobile **`291.02 ms`** (streaming CSR `search-bulk-load-stream`); SQLite3 WAL+FTS5 `648.91 ms` (**2.23x faster**)
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`0.17 ms`** (eager full-structure validation `search-seg-open`: `68.70 ms`); SQLite3 isolated-process reopen `0.89 ms` (**5.24x faster**)
  - **W6 Peak `VmHWM`**: AlienDB Mobile **`53.9 MiB`** (`55,220 KiB`); SQLite3 `8.2 MiB` (`8,444 KiB`)

### 4.2 100,000 Records (8,000 Keystrokes, `match_hash=589111362385543272`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`4.03 us / 41.49 us`** vs SQLite3 `78.73 us / 199.59 us` (**19.5x / 4.8x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`1.82 us / 31.42 us`** vs SQLite3 `54.31 us / 164.55 us` (**29.8x / 5.2x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`0.75 us / 1.27 us`** vs SQLite3 `13,742.76 us / 20,381.10 us` (**18,324x / 16,048x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`8.80 us / 113.86 us`** (`0.11 ms` p99, well under the `4 ms` mobile target); SQLite3 FTS5 `309.12 us / 54,778.21 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (100k docs)**: AlienDB Mobile **`1,294.36 ms`** (streaming CSR); SQLite3 WAL+FTS5 `8,207.29 ms` (**6.34x faster**)
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`1.24 ms`** (eager full-structure validation `search-seg-open`: `649.40 ms`); SQLite3 isolated-process reopen `0.738 ms` (DRAM CRC32C floor over full ADMF vs SQLite's unverified 4 KiB Page 1 read)
  - **W6 Peak `VmHWM`**: AlienDB Mobile **`209.0 MiB`** (`214,028 KiB`); SQLite3 `8.9 MiB` (`9,104 KiB`)

### 4.3 Equal-Work W3 Durable POSIX WAL OLTP, W4 10k Sync, W7 Persistent HNSW & ADME v1 Encryption

- **W3 Durable POSIX OLTP on Linux x86-64 (`10,000` rows, `durability=full`, `wal_autocheckpoint=0`, direct R1 reads, exact FNV-1a parity `point_hash=18403657696791169919`, `range_hash=2419480389524059369`, [`results_w3w4.json`](../bench/db_mobile/results_w3w4.json))**:
  - **Measured with the earlier C driver** (as are the Apple M4 Pro numbers below). The present driver spends less time of
    its own inside the seed and batch timers of both engines: in tmpfs runs on a busy host, about `1.8 ms` less for
    AlienDB Mobile and `1.0 ms` less for SQLite3 over the 10,000 seeded rows, and `0.17 ms` and `0.10 ms` less for the
    1,000-row commit. A refresh will show this difference, which is not an engine speedup.
  - **10k Seed (10x 1k durable batches, Active WIP)**: AlienDB Mobile **`18.608 ms`** vs SQLite3 `14.944 ms`
  - **Point PK Read (`adm_db_get_pk` direct R1 vs SQLite3 `SELECT`)**: AlienDB Mobile **`0.39 us` p50 / `1.07 us` p99 (`1,727,984 ops/s`)** vs SQLite3 `1.55 us` p50 / `2.64 us` p99 (`563,314 ops/s`, **3.97x faster p50** and **3.07x higher throughput**)
  - **50-Row Range Scan (`adm_db_range_pk` direct R1 vs `SELECT BETWEEN`)**: AlienDB Mobile **`5.87 us` p50 / `11.94 us` p99 (`161,597 ops/s`)** vs SQLite3 `10.05 us` p50 / `19.12 us` p99 (`93,056 ops/s`, **1.71x faster p50** and **1.74x higher throughput**)
  - **Single-Row Durable Commit (`fdatasync`)**: AlienDB Mobile **`0.323 ms` p50 / `1.177 ms` p99 (`2,598 ops/s`)** vs SQLite3 `0.461 ms` p50 / `0.927 ms` p99 (`1,949 ops/s`, **1.43x faster p50** and **1.33x higher throughput**)
  - **1,000-Row Batched Durable Commit (`fdatasync`)**: AlienDB Mobile **`1.618 ms` (`617,908 rows/s`)** vs SQLite3 `1.855 ms` (`539,121 rows/s`, **1.15x faster**)
  - **Warm Lazy Reopen (`ADMS v2`, 11,100 rows)**: AlienDB Mobile **`0.573 ms`** (`0.702 ms` full verify; `2.853 ms` first post-reopen durable commit with fresh WAL + manifest `fdatasync`) vs SQLite3 `0.418 ms` (`1.266 ms` first post-reopen commit)
  - **Peak `VmHWM`**: AlienDB Mobile **`16.6 MiB`** (`16,968 KiB`) vs SQLite3 `4.2 MiB` (`4,340 KiB`)
- **W3 Durable OLTP on Live Apple M4 Pro APFS (macOS 26.6 arm64, `durability=full`, exact FNV-1a parity vs SQLite `3.51.0` WAL FULL, [`results_platforms.json`](../bench/db_mobile/results_platforms.json))**:
  - **Point PK Read (`adm_db_get_pk` direct R1)**: AlienDB Mobile **`5,714,286 ops/s`** (`0.0 us` p50 / `1.0 us` p99) vs SQLite `3.51.0` `363,306 ops/s` (`3.0 us` p50/p99, **15.73x higher throughput**)
  - **50-Row Range Scan (`adm_db_range_pk` direct R1)**: AlienDB Mobile **`149,656 ops/s`** (`4.0 us` p50/p99) vs SQLite `3.51.0` `128,370 ops/s` (`8.0 us` p50/p99, **1.17x higher throughput** and **2.0x lower p50/p99 latency**)
  - **Single-Row Durable Commit**: AlienDB Mobile **`0.052 ms` p50 (`18,096 ops/s`)** vs SQLite `3.51.0` `0.082 ms` p50 (`11,614 ops/s`, **1.56x higher throughput**)
  - **1,000-Row Batched Durable Commit**: AlienDB Mobile **`0.866 ms` (`1,154,734 rows/s`)** vs SQLite `3.51.0` `0.614 ms` (`1,628,665 rows/s`)
  - **Warm Reopen on APFS (10k rows, `uncontrolled_warm` page cache)**: W3 warm reopen AlienDB Mobile
    **`4.045 ms`** (R2 `mmap` enabled) vs SQLite `3.51.0` `0.383 ms`; R2 warm 10k reopen `alien_mmap_on`
    `3.977 ms` open / `0.390 ms` `q100` (`0.376 ms` warm, `9,552 KiB` peak HWM), `alien_v2_lazy_mmap_on`
    `4.004 ms` open / `0.902 ms` `q100` (`0.600 ms` warm, `8,672 KiB` peak HWM, `-29.1%` vs `alien_mmap_off`
    `12,224 KiB`), vs SQLite `3.51.0` `mmap=0` (`2.030 ms` open, `0.486 ms` `q100`, `6,208 KiB` peak HWM)
    and `mmap=512 MiB` (`4.886 ms` open, `0.579 ms` `q100`, `6,208 KiB` peak HWM). The R2 numbers come from the
    C harness before the current drivers, which run on Linux only
- **W4 10,000-Row Plaintext `ADMC` Sync Reconciliation (`2,000` shared + `10,000` divergent -> `12,000` exact row-by-row verified convergence)**:
  - **Total Reconciliation Time**: **`64.72 ms`** (**`154,509 diff rows/s`**; `14.35 ms` codec, `50.35 ms` merge)
  - **Wire Traffic**: `516` round trips, `2,031,198 B` total (`203.12 B / diff row`), `51.1 MiB` peak `VmHWM`
- **W7 Persistent `ADMH v1` HNSW Vector & Hybrid RRF (`10,000` vectors, Cosine, `M=16, ef_con=100, ef_search=64`, bit-identical reopen, [`results_w7_vector.json`](../bench/db_mobile/results_w7_vector.json); exact brute-force and approximate HNSW ANN reported separately)**:
  - **128-dim**: Top-10 HNSW ANN **`0.102 ms` p50 (`6,172 QPS`, `99.4%` Recall@10)**; Alien exact brute-force **`0.131 ms` p50 (`7,114 QPS`)** vs C11+SQLite3 exact `0.162 ms` (`5,964 QPS`, **1.24x**); real disk file reopen **`2.816 ms`** (**`183.24x` faster** than `516.1 ms` build, **3.51x** faster than SQLite3 `9.885 ms`; `1.349 ms` decode); hybrid BM25+Vector RRF **`0.157 ms` p50**.
  - **384-dim**: Top-10 HNSW ANN **`0.203 ms` p50 (`4,784 QPS`, `99.0%` Recall@10)**; Alien exact brute-force **`0.628 ms` p50 (`1,618 QPS`)** vs C11+SQLite3 exact `0.590 ms` (`1,697 QPS`); real disk file reopen **`5.275 ms`** (**`193.55x` faster** than `1,021.1 ms` build, **3.35x** faster than SQLite3 `17.684 ms`; `2.350 ms` decode); hybrid BM25+Vector RRF **`0.221 ms` p50**.
- **ADME v1 Authenticated Encryption (`seal` add-on, [`results_seal.json`](../bench/db_mobile/results_seal.json))**:
  - **Sealed 10k-Row `ADMC` Sync (`516` rounds, `2,097,246 B` wire)**: `90.2 ms` total (**`7.0 ms`** AEAD seal/open overhead)
  - **1 MiB `ADMS` Segment Seal / Open**: **`1,466.1 MB/s`** (`0.7 ms`) seal / **`1,505.1 MB/s`** (`0.7 ms`) open
  - **64 KiB Random-Access Chunk Open**: **`3,988.2 MB/s`** (`1.6 ms` for 100 chunks)
  - **100x Dual-Slot Manifest Seal/Open**: `11.8 ms`
- **R2 `ext-bytes` POSIX `mmap` Isolated-Process Reopen & Memory Benchmarks (`row_v1_v2_and_search_readonly_reopen`, 7 interleaved trials/arm, exact FNV-1a parity `cafaa6c8eb0726bb` on 100k rows and `1e6f4225c4474c77` on 100k search, [`results_r2_mmap.json`](../bench/db_mobile/results_r2_mmap.json))**:
  - **100k Warm Row Reopen (`rows_100k_warm_v2`)**:
    - `alien_v2_lazy_mmap_on`: **`0.597 ms`** open (`#1` vs SQLite3 `mmap=0` `0.621 ms` and `mmap=512m` `0.614 ms`; `open_anon = 812 KiB`, `VmHWM = 5,156 KiB` / `5.04 MiB`, `open_minflt = 45`), **`0.657 ms`** `open+q1` (trails `0.635` / `0.638 ms`), **`1.241 ms`** first-touch lazy block-CRC `q100` (**`0.150 ms`** post-verification `q100_warm` vs SQLite3 `0.420` / `0.524 ms`), and **`1.901 ms`** `open+q1+q100` (trails `1.028` / `1.156 ms`, Active WIP).
    - `alien_v1_mmap_normal` (full-CRC32C): **`2.674 ms`** open / **`0.020 ms`** `q1` / **`0.152 ms`** `q100` (`0.108 ms` `q100_warm`, `open_anon = 808 KiB`, `VmHWM = 14,492 KiB`).
  - **100k Evicted Row Reopen (`rows_100k_evicted_v2`, `POSIX_FADV_DONTNEED`, verified `mincore_res = 0`)**:
    - `alien_v2_lazy_mmap_on`: **`1.173 ms`** open (trails SQLite3 `mmap=0` `1.014 ms` and `mmap=512m` `1.001 ms`, Active WIP; `open_anon = 812 KiB`, `VmHWM = 5,108 KiB` / `4.99 MiB`, `open_minflt = 46`), **`0.681 ms`** `q1`, **`1.835 ms`** `open+q1` (**`#1`** vs both SQLite3 `1.868` and `2.840 ms`), **`4.055 ms`** `q100` (**4.09x faster** than `mmap=0` `16.589 ms`, trails `mmap=512m` `1.843 ms`; `q100_warm = 0.169 ms`), and **`5.813 ms`** `open+q1+q100` (**3.17x faster** than `mmap=0` `18.403 ms`, trails `mmap=512m` `4.683 ms`).
  - **100k Search Reopen (`ADMF` + `ADMD` + `ADMS v2`; cross-semantics per `ranking_note`: Alien reads a precomputed static-rank `ADMF` segment, while SQLite3 FTS5 joins docs and sorts by `score DESC`)**:
    - Warm (`search_100k_warm`): `alien_mmap_on` **`2.677 ms`** open / **`0.052 ms`** `q1` / **`2.721 ms`** `open+q1` / **`1.370 ms`** `q100` (`open_anon = 996 KiB`, `29.8x` lower than `mmap=off` `29,724 KiB`) vs SQLite3 FTS5 `mmap=0` (`0.741` / `8.157` / `8.894` / `207.920 ms`) and `mmap=512m` (`0.743` / `9.626` / `10.349` / `249.343 ms`).
    - Evicted (`search_100k_evicted`, `mincore_res = 0`): `alien_mmap_on` **`9.090 ms`** open / **`0.049 ms`** `q1` / **`9.161 ms`** `open+q1` / **`1.346 ms`** `q100` (`open_anon = 996 KiB`) vs SQLite3 FTS5 `mmap=0` (`2.674` / `81.629` / `86.697` / `229.913 ms`) and `mmap=512m` (`3.732` / `21.210` / `26.036` / `241.401 ms`).
  - **10k Warm / Evicted Row Reopen**: `alien_mmap_on` **`0.785 ms` warm / `2.097 ms` evicted** open (`0.020 ms` `q1`, `0.122 ms` / `0.115 ms` `q100`, **`808 / 804 KiB`** open anon RAM, `57 / 56` `open_minflt`).
- **Zero-Copy `ADMH v1` Vector `mmap` Reopen & Certified SIMD ANN (`10k x 384D` Cosine, `ef=48`, `k=10`, exact parity `35255dbef3a849b2`, [`results_r2_vector.json`](../bench/db_mobile/results_r2_vector.json))**:
  - **Warm Reopen**: `alien_admh_v1_mmap` **`2.036 ms`** (**10.5x** faster than `admv_heap` `21.301 ms`, `open_anon = 2,200 KiB` = **28.7x** lower than `63,040 KiB` `admv_heap` open anon, `VmHWM = 23,248 KiB`; certified arm `alien_admh_v1_mmap_certify` open **`3.402 ms`**).
  - **Certified SIMD ANN (`ADM_VEC_IMPORT_CERTIFY_LANES`)**: `alien_admh_v1_mmap_certify` **`0.097 ms` p50 /
    `0.141 ms` p99** (`Recall@10 = 0.9920`, `RssAnon = 2,732 KiB` flat across all 50 queries,
    `VmHWM = 23,792 KiB`, exact + shared-PK score parity PASS) using 4-row AVX2+FMA / NEON
    `ext-bytes-f32-dot-batch` + `ext-bytes-f32-{dot,l2}-at` + exact scalar `f64` top-k rescore (**7.52x
    faster** than uncertified strict serial `f64` `0.729 ms`, matching in-process `admv_heap` `0.096 ms` p50
    / `0.151 ms` p99 across the host's pthread RPC boundary).

**Honest scope notes and remaining tradeoffs**:
- [Keystroke search](../bench/db_mobile/results.json) uses compact postings and precomputed top-200 lists. Match-set and static-rank queries use matched semantics. Product BM25 ranks separately (`8.80 us` p50 and `113.86 us` p99 at 100k).
  - The [reopen benchmark](../bench/db_mobile/results_r2_mmap.json) reads precomputed static ranks in Alien. SQLite3 FTS5 joins documents and sorts by score, so these are not like-for-like ranking times.
  - Open plus first query in Alien: `2.721 ms` warm and `9.161 ms` with an evicted cache.
- On W3 durable POSIX WAL OLTP, AlienDB Mobile beats SQLite3 WAL on point PK reads (**3.07x** throughput / **3.97x** p50 Linux, **15.73x** Apple M4 Pro), 50-row range scans (**1.74x** Linux / **1.17x** Apple M4 Pro), single-row durable commits (**1.33x** throughput / **1.43x** p50 Linux, **1.56x** Apple M4 Pro), and 1,000-row batched commits (**1.15x** Linux), while 10k seed (`18.61` vs `14.94 ms`) and warm lazy reopen (`0.573` vs `0.418 ms`) are Active WIP (optimization in progress).
- [Lazy block verification](../bench/db_mobile/results_r2_mmap.json) keeps open anonymous memory at `812 KiB` for 100k rows. The first access pays the CRC32C cost for each new 64 KiB block.
  - Warm open leads SQLite3, but the total including queries trails (`1.901 ms` vs `1.028-1.156 ms`, Active WIP).
  - With the cache evicted, open plus the first query leads both SQLite3 arms. The total trails SQLite3 with a 512 MiB mapping (`5.813 ms` vs `4.683 ms`, Active WIP).
  - The first durable commit after reopening also trails (`2.853 ms` vs `1.266 ms`, Active WIP).

Reproduce all benchmarks and refresh the SVG charts end-to-end with the commands below. The search, bulk load and
open harness and the W7 SQLite reference now run on **Linux on x86-64 with glibc 2.25 or later** only, because their
Alien drivers emit that target and format numbers through `strfromd`. The build says so before compiling anything
when the host doesn't qualify. The committed search and W7 results above still come from the earlier C drivers, so a
refresh isn't directly interchangeable with them: document generation inside the bulk-load timer is a little cheaper
in wall time now, and the compact query records also use much less memory when a run asks for very many queries.
For the native size rows, put an `objcopy` that supports AArch64 ELF on `PATH`.
The SVG generator requires those rows, which `size_report.aln` skips if the installed `objcopy` cannot read the objects.

```bash
./build/alien-run --lib-dir lib bench/db_mobile/size_report.aln --out-json bench/db_mobile/results_sizes.json
./build/alien-run --lib-dir lib bench/db_mobile/run_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/run_w3w4_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/run_r2_bench.aln          # --quick only checks the drivers
./build/alien-run --lib-dir lib bench/db_mobile/run_r2_vector_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/bench_w7_vector.aln --out-json bench/db_mobile/results_w7_vector.json
./build/alien-run --lib-dir lib bench/db_mobile/bench_seal.aln > bench/db_mobile/results_seal.json
./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln
```

---

---

## 1. Profiles and Measured Binary Sizes

AlienDB Mobile ships four opt-in compile profiles (`lib/db_mobile/profile_{local,core,search,full}.aln` for `wasm32`, and `profile_*_native.aln` for native C-ABI static objects) plus the opt-in `ADME v1` authenticated encryption add-on ([`profile_seal.aln`](../lib/db_mobile/profile_seal.aln), [`profile_seal_native.aln`](../lib/db_mobile/profile_seal_native.aln)). Applications pay only for the features they link (`0` dead runtime leaks verified mechanically by `size_report.aln`):

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-mobile-sizes-dark.svg">
    <img src="assets/bench/db/db-mobile-sizes-light.svg" alt="AlienDB Mobile profile binary sizes (Wasm32 vs AArch64 gzip-9 KiB)" width="390">
  </picture>
</p>

- **`local`** (ABI level `0`; `361.8 KiB` raw / **`144.3 KiB` `gzip -9`** on `wasm32 -O1`, `184.2 KiB` smaller than `sql.js`; **`344.5 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Local-only embedded database: tables, MVCC snapshots, zero-copy `ext-bytes` POSIX `mmap` `ADRS v2` `RowSegView`, `ADML` log and crash recovery, AQL queries, live subscriptions, and handle shell. Rejects synced schemas, `ADRG` segments, sync opcodes, search, and vector ops with `unsupported-profile`.
- **`core`** (ABI level `1`; `471.3 KiB` raw / **`184.1 KiB` `gzip -9`** on `wasm32 -O1`; **`436.9 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `local`, plus LWW/HLC registers and local-first Merkle-tree sync (`ADMC` v1).
  - Live linked native binaries measured: **`454.3 KiB` `gzip -9`** stripped Apple Silicon app-binary delta (`AlienDBMobileCore.xcframework`), **`453.2 KiB` `gzip -9`** stripped Android NDK r27b 16 KiB-aligned `libaliendb_mobile.so` (`arm64-v8a`, `1,685,024 B` stripped raw).
- **`search`** (ABI level `2`; `624.2 KiB` raw / **`242.0 KiB` `gzip -9`** on `wasm32 -O1`; **`557.5 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `core`, plus Unicode normalization, unboxed CSR `CompactSeg` BM25 instant prefix search, zero-copy `ext-bytes` paired `ADMF`/`ADMD` segments (`SegMapped`), and the 64 KiB keystroke prefix cache.
- **`full`** (ABI level `3`; `776.0 KiB` raw / **`301.0 KiB` `gzip -9`** on `wasm32 -O1`; **`680.2 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `search`, plus the local HNSW vector index sidecar ([`db_mobile.vector`](../lib/db_mobile/vector_mods/vector.aln)), persistent `ADMH v1` HNSW snapshots ([`db_mobile.vector_seg`](../lib/db_mobile/vector_mods/vector_seg.aln)), and Reciprocal Rank Fusion (RRF) hybrid search.
- **`seal` add-on (`ADME v1`)**:
  - Opt-in authenticated encryption wired end-to-end across C11
    (`adm_db_{create,open,sync_step,sync_pass}_sealed`, `adm_db_sync_{seal,open}`), Swift (`createSealed`,
    `openSealed`, `syncStepSealed`, `syncPassSealed`, `syncSeal`, `syncOpen`), Kotlin/JNI (`createSealed`,
    `openSealed`, `syncStepSealed`, `syncPassSealed`, `syncSeal`, `syncOpen`), and Web ESM
    (`seal: { dbId, dekAtRest, dekSync? }` lazy-loading `profile_seal.wasm` with `0 B` overhead on unsealed
    profiles). Authenticates and encrypts manifests (with `minGeneration` rollback defense and returned
    authenticated `manifestGeneration`), log headers/frames, `ADMS` segments, and direction-bound `ADMC`
    sync envelopes
    (`lib/db_mobile/{seal,seal_ffi,seal_key_native,seal_key_wasm,profile_seal,profile_seal_native}.aln`),
    verified against Level-A AIR-L and Level-B post-RA MIR constant-time taint checks (`6/6` passing).
    Build native libraries with seal linked using `--with-seal` on `build_xcframework.aln` /
    `build_android_so.aln`.

Reproduce exact per-module size attribution with the same `objcopy` prerequisite:

```bash
./build/alien-run --lib-dir lib bench/db_mobile/size_report.aln --out-json bench/db_mobile/results_sizes.json
```

---

## 2. Architecture at a Glance

```text
+-------------------------------------------------------------------+
|  App Layer: Swift (iOS) / Kotlin (Android) / ESM (Web) / Alien    |
+---------------------------------+---------------------------------+
                                  | ADMQ / ADMR binary messages
                                  v
+-------------------------------------------------------------------+
|  Platform Shell (ext/db_mobile/{core,ios,android,web}/)           |
|  - Dedicated DB thread or Web Worker + full storage-command pump  |
|  - Memory & slot admission (Stage 1 + Stage 2)                    |
|  - Section 9 trap drain & fenced durability-lost reporting        |
|  - S1-S10 storage adapter (POSIX flock/fsync or OPFS sync handle) |
+---------------------------------+---------------------------------+
                                  | serve queue or R1 handles (native)
                                  | fixed 16+4 MiB buffers (wasm32)
                                  v
+-------------------------------------------------------------------+
|  Pure Alien Engine (lib/db_mobile/, 63 modules, --caps none)      |
|  - engine, recover, log, segment, verified_view, row_seg_view     |
|  - query, live, validate, admit, registers                        |
|  - sync{,_tree,_codec,_persist}                                   |
|  - search, hybrid_search, search_{norm,attach,seg,util,view}      |
|  - vector{,_seg,_seg_view}                                        |
|  - seal, seal_ffi, seal_key_{native,wasm}, profile_seal{,_native} |
|  - step_{codec,state,open,local,core,search,full}                 |
|  - ffi_{slot,lib,ext_native,serve_native}, profile_{local..full}  |
+-------------------------------------------------------------------+
```

### Core Guarantees

1. **Zero-ambient-I/O pure engine**: All 63 modules in `lib/db_mobile/` compile cleanly (`--strict-types` on regular
   modules and `--alien-s --verify-ir` on `adm_core_leaf_s.aln`, `adm_store_leaf_s.aln`, and `adm_jni_leaf_s.aln`) and
   perform zero direct syscalls or host imports (except the thin `!ffi` boundary and key-adapter modules); storage
   reads, writes, flushes, and directory lifecycle steps are driven explicitly by the host shell.
   The host shell's database operations are not part of that engine: they are Typed Alien-S modules in
   [`ext/db_mobile/core/adm_s/`](../ext/db_mobile/core/adm_s/) that work over the C core's mutexes and are linked with
   `adm_core.c`: `adm_core_api_s.aln` (operations), `adm_core_open_vec_s.aln` (recovery), `adm_core_vec_s.aln` (host
   vectors) and `adm_core_bridge_s.aln` (mapped segments, trap drain, memory admission, sealing, database creation,
   checkpoint readback and shell destruction). On POSIX the storage layer is the Typed Alien-S adapter [`adm_store_posix_s.als`](../ext/db_mobile/core/adm_store_posix_s.als). The C left in
   `ext/db_mobile/core/` is one source file, `adm_core.c`, and the headers `adm_core.h`, `adm_store.h` and
   `adm_types.h`.
2. **Crash-safe storage (S1-S10) and full typed SDK pumps**: Dual 64 KiB `ADMN` manifest slots with CRC32C,
   `ADML` append-only framed logs, 6-state edition classification (`EdStable`, `EdUnstable`, `EdDestroying`,
   `EdUnreadableMeta`, `EdCorrupt`, `EdGarbage`), component-by-component `O_NOFOLLOW` descriptor traversal
   below the trusted OS app container on POSIX, exclusive Web Locks + OPFS sync handles on the Web, and full
   storage-command pumps (`write`, `flush`, `maintainCheckpoint`, `syncStep`) with uniform raw-exec safety
   guards across C11, Swift, Kotlin, and Web.
3. **R2 `ext-bytes` POSIX `mmap` zero-copy `RowSegView` (`ADRS v2`) and paired `SearchSegView`
   (`ADMF`/`ADMD`)**: Reopened row checkpoints and search segments read directly out of POSIX
   `mmap(PROT_READ | MAP_PRIVATE)` segments (`ext-bytes`, zero retained FDs, versioned `ExtBytesRegistry`,
   Lean 4 safety proofs, and in-place CRC32C verification + P5 bounds checks), keeping open dirty
   anonymous heap RAM constant at **`804-812 KiB`** across 10k-100k row reopens (**24.2x lower** than
   `19,516 KiB` heap-backed reopen at 100k) while reopening 100k rows warm in **`2.919 ms`** full-CRC32C
   (**10.3x faster** than `29.979 ms` heap-backed) or **`0.597 ms`** with `ADMS v2` 64 KiB lazy block-CRC.
4. **Per-thread GC-rooted R1 library handles**: Native profiles expose direct `adm_{open,step,read,close}_r1` handles over the compiler's per-thread 62-slot GC-rooted handle table (`ffi-handle-*`) alongside the serve-loop ABI, with busy-state reentrancy rejection, allocation-free unwind trap poisoning, `alien_lib_thread_detach` busy guards, and global atomic generation isolation.
5. **Fail-closed memory admission, trap drain, and durability modes**: Every open/create reserves memory in
   two stages against a process budget (`64 MiB` native default, `256 MiB` / 4 slots Web default).
   On an engine trap or ABI violation, the shell drains in-flight storage operations, flushes unconfirmed
   appended frames (or delivers a quiescence-fenced `durability-lost` LSN range), closes handles, and
   releases locks before freeing reservations. Choose `full`, `normal`, or `none` (zero durability-class
   probes and zero flushes).

---

## 3. Platform Quickstarts

### 3.0 My Database Does Not Open

An open that fails with `database-corrupt` (`CORRUPT` in Kotlin, `.corrupt` in Swift, status
-6 in C) changes nothing. One cause is a log that lost its last writes in a power cut. A rescue open can then show the
state before the first lost write. It is never automatic, and it is always read-only.

1. Do not delete or recreate the database. Close it, and copy all its files, with the keys if it is sealed.
2. Open it with `openVerify: 'rescue'` on the Web, `OpenOptions(requireWritable = false, openVerify = OpenVerify.RESCUE)` in
   Kotlin, `AlienDBOpenOptions(requireWritable: false, openVerify: .rescue)` in Swift, or `ADM_OPEN_VERIFY_RESCUE` in C.
3. Call `stats()`. When `publishedLsn` is below `durableFrontier`, the writes with the log numbers from
   `publishedLsn + 1` to `durableFrontier` are missing, and at least one of them is lost. Writes after `durableFrontier`
   are not shown either, although some may still be in the files. Tell the user that the newest changes are missing.
4. Read the rows with queries and write them to a new database with another name. Check it before you delete the old one.
5. Create search and vector indexes again in the new database. The sync state of a rescued database cannot be used: let
   the new one join the group with an empty database and sync first, then add the rows that the group does not have.

- What a rescue shows is a state that the database really had. Up to the gap, checksums, seals and limits are as strict as in every open. After the gap the engine does not check the contents of plain logs, because it shows none of them. Their size limits still apply when the host loads them. Sealed hosts still unseal every listed log first, so a sealed log that does not authenticate can still refuse the open.
- It refuses a database when a checkpoint file is damaged, because then it cannot tell what is missing. A damaged last manifest is not always fatal: the older manifest can still be used when no newer log holds a frame. If one does, the open refuses rather than silently showing the older state.
- `openSealed` in Kotlin and Swift has no such option yet. In C use `adm_db_open_sealed_with_opts2`; on the Web pass `seal`
  as usual.

### 3.1 Web (Zero-Dependency ESM + Dedicated Worker + OPFS)

Package directory: [`ext/db_mobile/web/`](../ext/db_mobile/web/) (`package.json`, `index.mjs`, `index.d.ts`, [`worker.mjs`](../ext/db_mobile/web/worker.mjs), [`opfs_adapter.mjs`](../ext/db_mobile/web/opfs_adapter.mjs), `wasm_bridge.mjs`, [`admp_codec.mjs`](../ext/db_mobile/web/admp_codec.mjs)).

From the repository root, build the zero-import Wasm profile bundles into
`ext/db_mobile/web/dist/`:

```bash
./build/alien-run --lib-dir lib ext/db_mobile/web/build_wasm.aln
```

Save this ES module beside the repository's `ext/` directory and load it from a
page served over HTTPS or localhost. Use a browser with WebAssembly tail calls,
Web Locks, and OPFS sync access handles. Run the create step once for a new
database name.

```js
import { AlienDBMobile } from './ext/db_mobile/web/index.mjs';

const name = 'notes_app';
await AlienDBMobile.create({
  name, profile: 'core', durabilityMode: 'full',
  tables: [{
    id: 1n, name: 'notes', version: 1n, pkColumn: 'id',
    columns: [
      { id: 1n, name: 'id', type: 'i64' },
      { id: 2n, name: 'title', type: 'str', maxBytes: 65536n },
    ],
  }],
});
const db = await AlienDBMobile.open({
  name, profile: 'core', requireWritable: true,
});
try {
  const row = { pk: 1n, values: [1n, 'AlienDB Mobile'] };
  await db.write([{ kind: 'upsert', tableId: 1n, row }]);
  const page = await db.query({
    tableId: 1n, access: { kind: 'pk-range', lo: 1n, hi: 200n }, page: { kind: 'all', limit: 1n },
  });
  console.log(page.rows);
} finally {
  await db.close();
}
```

Use `bigint` for signed 61-bit `i64` and unsigned 60-bit `u60` values. The SDK checks both ranges.

For a TypeScript project, install the SDK as a local package
(`npm install ./ext/db_mobile/web` from the repository root) and use
`import { AlienDBMobile } from 'alien-db-mobile-web';`. The package export
supplies the TypeScript declarations.

**Incognito windows.** Chromium keeps OPFS in memory there and evicts it after 10 minutes without file activity.
The next write then fails with `persist-failed` (Chromium's `InvalidStateError`) and the database is lost, even if
its tab stayed open. While a database is open for writing, the worker prevents this by calling `getSize()` on the
active log every 4 minutes. `flush()` does not reset the eviction clock. The timer stops on close.

- A suspended worker cannot run the timer. Read-only opens have no active log, so they have no keepalive.
- Closing the last Incognito window still deletes the data. Sync or export anything that must survive.

**Range budgets.** `maxBytes` bounds one column value, not the whole query. A positive `page.limit` caps output rows.
`{ kind: 'all', limit: 0n }` requests unpaged output up to `maxRows`. Cursor and offset pages reject a zero limit.
The default query heap is 4 MiB. A query can exceed its budget even when it returns just one row.

- Queries charge the encoded size of each row they visit, not the sum of its column limits. Rows cost the same in
  memory, after `maintainCheckpoint()` and after a reopen. A 10-byte title costs its stored size even with
  `maxBytes: 1000000n`. Each candidate also reserves 256 bytes of row overhead.
- An unfiltered range in primary-key order stops after the requested page and one lookahead if the row cap permits.
  Offsets, filters and sorts can visit more rows, and every visited row counts even if it is filtered out or only a
  narrow column is projected.
- An explicit projection adds the encoded size of each projected row, including repeated columns, with a minimum of
  16 bytes per cell.
- If every row is still in memory, a range probes each key directly when it spans no more keys than the table has rows
  and no more than `maxRows + 1`. That is `maxRows` plus one key to detect overflow: a result still cannot exceed
  `maxRows`. Direct probing charges 16 units of `maxWork` for every absent key beyond the rows it reserved. A wider
  range sorts all in-memory keys, and so does any range on a reopened table with new writes. Sorting reserves
  96 bytes per key, even for a small page.
- A scan (`AccScan`) budgets the entire table, not just the page. It checks `maxRows` against the live row count
  and reserves the segment's full data span before materializing rows, including those hidden by updates or deletes.
  Each stored row and each delete marker also costs 16 units of `maxWork`, even if no row is left.
- Filters, sorts, groups and `MIN`/`MAX` on text or bytes still reserve comparison work from the declared `maxBytes`.
  Keep that limit realistic for columns you compare.

On `limit-exceeded` (status `205`), try a narrower primary-key range. Projecting fewer columns reduces output
charges but does not reduce the cost of visiting rows.

**Batch deletes are strict, not idempotent.** [`db.write(ops)`](../ext/db_mobile/web/index.d.ts) applies operations
in order. Each `{ kind: 'delete', tableId, pk }` must find a row after accounting for earlier operations in the batch.
A missing key, including a second delete of the same key without reinserting it, rejects the entire batch with
`AlienDBError` (`code: 'not-found'`, `status: 912`). No operation in that batch commits.

For delete-if-present behavior, deduplicate keys and use `db.get(tableId, pk)` to omit absent rows. Another writer
can still remove a row between the read and the write. On `912`, recheck the keys and retry the whole corrected batch.
Do not treat a rejected batch as success: the other writes still need to run.

**`subscribe()` emits `update` only when the visible result changed.** What counts is the rows in order with the
page's has-more flag and next key, the aggregate values, or the groups. A write that stores the values a row already
had gives no event, so do not wait for one after every commit.

- The current published LSN is in `publishedLsn` of a write, in `lsn` of a query, and in
  `(await db.stats()).publishedLsn`. A check that found no change emits nothing.
- A check that fails emits nothing either, and neither does the next one when the result is back to what the app last
  received. If your app shows an error from its own `query()`, clear it when a later `query()` succeeds.

### 3.2 iOS and macOS (SwiftPM + XCFramework)

Package root: [`ext/db_mobile/Package.swift`](../ext/db_mobile/Package.swift) (targets `iOS 17+`, zero dependency on `AlienTouchUIKit`, zero `unsafeFlags`, Swift 6 concurrency clean).

Build the self-contained iOS device + iOS Simulator + macOS `ios/build/AlienDBMobileCore.xcframework` (combining the C11 core, the Typed Alien-S POSIX storage adapter, Typed Alien-S Apple hook helpers, and compiled `profile_*_native.o` engine) on macOS:

```bash
./ext/db_mobile/ios/build_xcframework.aln --profile search
```

Use the dedicated-pthread actor `AlienDB` from an async Swift context. The
example reads raw statistics from an existing `notes_app` database. To provision
a new database, call `create(name:createRequest:)` with an encoded ADMQ create
request before opening it.

```swift
import AlienDBMobile

let db = try AlienDB()
do {
    _ = try await db.open(name: "notes_app", requireWritable: true)
    let request = try ADMQValue.encodeRequest(
        opCode: AlienDBOpcode.stats.rawValue, body: .null)
    let response = try await db.execRaw(request)
    print(response.count)
    try await db.shutdown()
} catch {
    try? await db.shutdown()
    throw error
}
```

Storage lives strictly inside the app's private container at `Library/Application Support/AlienDB-Mobile-v1/` with backup exclusion applied through the Darwin extended attribute. [Typed Alien-S plist source](../ext/db_mobile/core/adm_apple_hooks_s.als)

**Removed `adm_hc_*` helpers and `adm_put_le16` have no public replacement.** The six `adm_hc_*` wrappers (`adm_hc_classify_edition_state`, `adm_hc_seal_validate_key_cfg`, `adm_hc_seal_inspect`, `adm_hc_mv_skip`, `adm_hc_admr_header`, `adm_hc_admq_policy`) and the `adm_types.h` inline helper `adm_put_le16` were declared in the public header shipped by the XCFramework and have been removed with no supported public replacement for SDK users (this repository had no callers outside tests). Calling the underlying Typed Alien-S leaves directly is unsupported: in an XCFramework or SDK build their header is not shipped and their symbol names and visibility differ, even if a static link happens to resolve them.

**The public headers declare only what the core, the SDKs or a host uses.** These names left `adm_types.h` and `adm_core.h` with no public replacement unless one is named here:

- Validators and marker helpers without a caller: `adm_edition_id_valid`, `adm_edition_dir_valid`, `adm_enc_name_valid`, `adm_boot_id_valid`, `adm_engine_file_name_valid`, `adm_post_create_engine_file`, `adm_intent_failed_filename` and `adm_intent_failed_active`.
- The entry points `adm_hc_crc32c_hw` and `adm_hc_crc32c_update_hw`. Call `adm_crc32c` or `adm_crc32c_update`, which accept NULL and lengths up to 2^63 - 1.
- The inline helper `adm_put_le64` and the type alias `AdmDb` (use `AdmDbHandle`).
- Constants with no user: `ADM_REC_VERSION`, `ADM_ADMN_VERSION`, `ADM_ADMP_VERSION`, `ADM_ADME_ROLE_*`, `ADM_ADME_MAX_LOG_BYTES`, `ADM_ADME_MAX_SYNC_PT_BYTES`, `ADM_SEG_KIND_SEARCH`, `ADM_SEG_KIND_SEARCH_DEL`, `ADM_ABI_SHORT_BUF_BIAS`, and the `ADM_ABI_ERR_*` codes `SPAN`, `BUSY`, `FULL`, `NOT_FOUND`, `NOT_OPEN`, `WORK_LIMIT`, `TOO_LARGE` and `CORRUPT`.

`adm_crc32c`, `adm_crc32c_update` and `adm_seal_wipe_bytes` are now functions of the linked codec object instead of header inlines, so a C host must link the library to use them.

**Not all ABI constant checks are automatic in an SDK build.** A plain SDK build does not check these ABI constants automatically. Run [`adm_abi_check.aln`](../tests/db_mobile/c_core/adm_abi_check.aln) explicitly to check the table in [`adm_abi.aln`](../tests/db_mobile/c_core/adm_abi.aln). Run it with `--lib-dir ext/db_mobile/core` added, and give it `ext/db_mobile/core`, a directory with the C headers that `build/alien --alien-s --emit-header` writes for the three leaf modules, and the compilers. The check covers the host compiler and target only, and does not verify an Apple or Android cross-target build that might carry different values. The storage adapter is the exception: both packagers compare the ABI table in [`adm_posix_kit.aln`](../ext/db_mobile/core/adm_posix_kit.aln) with the headers of the target and refuse to link when one number differs. [`c_layout.aln`](../ext/db_mobile/core/c_layout.aln) computes the record layouts, so no C is written for it.

### 3.3 Android (Kotlin + JNI)

Build the 16 KiB ELF page-aligned (`-Wl,-z,max-page-size=16384`, Android 15 SDK 35 compliant) `libaliendb_mobile.so` with Android NDK:

```bash
./ext/db_mobile/android/build_android_so.aln --profile search --api 26
```

The JNI methods are Alien too: [`adm_jni.aln`](../ext/db_mobile/android/adm_jni.aln) is compiled with the engine profile as
one unit, so the library has one Alien runtime. A thread that calls a native method stays attached to that runtime until
it ends. The library is linked with `-z nodelete`, because a thread may end after the class loader that loaded it.

If the app shrinks its release build, list [`consumer-rules.pro`](../ext/db_mobile/android/consumer-rules.pro) in `proguardFiles`, or in `consumerProguardFiles` of the library module that has `AlienDB.kt`, because R8 may otherwise change the parameters that the native library reads.

The script reads the linked library before it puts it in place. It stops, and keeps the previous one, if a
segment doesn't fit 16 KiB pages, the stack is executable, the loader doesn't find exactly the 31 JNI methods as defined functions in executable sections,
or the library doesn't carry `DF_1_NODELETE`. The check also requires every JNI method to be a defined
function in an executable section (`STT_FUNC` in an `SHF_EXECINSTR` section), not merely a visible name: an undefined
symbol or a data object with that name is refused, as is a missing `DF_1_NODELETE`. The refused library is beside it,
with `.refused` added to the name.

**Not all ABI constant checks are automatic in an SDK build; see the note in section 3.2 above.**

Use `com.alien.dbmobile.AlienDB` from a Kotlin coroutine. As in the Swift
example, provision `notes_app` with `create` and an encoded ADMQ create request
before its first open.

```kotlin
import android.content.Context
import com.alien.dbmobile.AdmqValue
import com.alien.dbmobile.AlienDB
import com.alien.dbmobile.AlienDBOp

suspend fun readStats(context: Context) {
    val db = AlienDB.create(context)
    try {
        db.open("notes_app", requireWritable = true)
        val request = AdmqValue.encodeRequest(AlienDBOp.STATS, AdmqValue.Null)
        val response = db.execRaw(request)
        println(response.size)
    } finally {
        db.shutdown()
    }
}
```

**The teardown always runs to its end.** `shutdown()` and `close()` share one teardown, and a caller returns only
after it has ended. A new `AlienDB` in the same process can then open the same database at once.

- The one exception is a callback on the database thread, such as a collector on `Dispatchers.Unconfined`, that calls
  `close()` while the teardown is running: it can't wait for its own thread, so it returns at once. Such a callback
  that calls `close()` at any other time runs the teardown itself.
- A cancelled coroutine can call `closeDatabase()` and `shutdown()`, for example in a `finally` block. It waits like
  any other caller and gets the same outcome: a normal return, or the `AlienDBException` of the close. It gets no
  `CancellationException` from them. An interrupted thread in `close()` also waits, and stays interrupted.
- Only the call that started the teardown throws its error. Later and concurrent calls return normally.
- An `open` that is cancelled while it runs throws `CancellationException` after it has closed its handle again.

**A slow collector keeps the newest events.** `observeDurabilityLoss()` holds the newest 16 losses that its collector
has not taken yet and drops older ones. `observeLiveHints()` holds the newest hint.

**Errors of the engine keep their number.** `AlienDBException.engineStatus` holds the status with which the engine
refused a request, and 0 for any other error. When `AlienDBStatus` has no name for it, `status` is `UNKNOWN_STATUS`.
That value is new, so an exhaustive `when` over `AlienDBStatus` needs a branch for it. `CORRUPT` always means damaged
data.

Storage lives strictly inside `<Context.dataDir>/no_backup/AlienDB-Mobile-v1/` without invoking `getNoBackupFilesDir()` on the main thread.

On both platforms an app may open an `AlienDB` again after `shutdown()`, any number of times, and use several at once. For
C hosts of [`adm_core.h`](../ext/db_mobile/core/adm_core.h):

- **Shutdown:** `adm_shell_destroy` ends the database thread and frees its heap. For a direct shell it returns `ADM_OK` even
  if another direct shell of the same thread has open databases. The thread then stays attached until that shell is
  destroyed.
- **What stays for the next shell:** the engine runtime and, in sealed builds, the runtime of the seal library. Each keeps
  a symbol table, which can grow, and one thread-local key. Each living host thread that called them also keeps a small
  heap, and sealed builds keep the 512 KiB key slab.
- **Unload:** `dlclose` ends the runtimes. Before it, destroy every shell and let every other thread that called the library
  end. A sealed library leaves the address space of its key slab.
- **`exit()`:** with a live shell it closes nothing, so the databases recover as after a crash.
- **`fork()`:** a child must not use the shells of its parent and must not unload the library. It may create shells of its
  own if no other thread of the parent was in a call at the fork.

**When an open fails, do not delete the database without a backup:** pass the right profile, key or search definitions
for "unsupported profile", "wrong key", "authentication failed", "index unavailable" or "bad argument"; free memory or
storage for "capacity exceeded", "storage full" or "persist failed" and open again; and restore a backup only for
`CORRUPT` (`database-corrupt` on the Web), which means that stored files are damaged. If an open refuses another
`defVersion` of a search index, open without the search definitions, register the new definition, and pass it from then on.

### 3.4 AlienTouch Bridge (`touch.bridge.db.v1`)

Both [`AlienDBBridge.swift`](../ext/db_mobile/ios/Sources/AlienDBMobile/AlienDBBridge.swift) and
[`AlienDB.kt`](../ext/db_mobile/android/src/main/kotlin/com/alien/dbmobile/AlienDB.kt) implement the
`touch.bridge.db.v1` invalidation hint contract (Storage Design Section 10). Store IDs are strictly
validated as database names (`[A-Za-z0-9_-]{1,64}`), query tags accept `[A-Za-z0-9_.:-]{1,64}` without `..`,
and only `(storeId, queryTag, generation)` hints cross the bridge with monotonic coalescing (zero row
payloads).

### 3.5 Raw Subscription Checks

iOS and Android have no typed subscription stream. After any write to a watched table, `poll()` lists the
subscriptions to check. Check one with the raw request `OP-SUBSCRIPTION-RESULT` through `execRaw`. A successful answer
is `[changed, lsn, result]`:

- `changed` is true only when the visible result differs from the last one delivered.
- `lsn` is the published snapshot that was checked, also when `changed` is false. An error answer has no LSN.
- If a check fails and the next one finds the last delivered result again, that one says `changed = false` with the
  full result. Clear a shown error on the successful status, not on `changed`.

### 3.6 Search Segment Merges

Every flush of the search index adds a segment. Raw maintenance action 12 merges them step by step:

- The request is `[12, tableId, maxDocs]`. One call merges at most one batch of segments with up to `maxDocs` documents.
- The answer is `[segments, generation, done]`. `done` was added later, and the first two values keep their places.
- Call again until `done` is true. The same `segments` and `generation` as before do not mean that the work is done: the
  call may have passed over a pair that does not fit the 64 MiB segment format, with a pair that fits still ahead.
- `done` holds for that `maxDocs`. A flush, a delete or a larger budget can make new merges possible.

In Alien, [`db_mobile.search_merge`](../lib/db_mobile/search_mods/search_merge.aln) has `search-merge-budgeted` and
`search-merge-done-p`. Always keep the returned index, also when its generation did not change: it remembers which pairs
were looked at.

### 3.7 Pure Alien Usage

Use [`db_mobile.hybrid_search`](../lib/db_mobile/search_mods/hybrid_search.aln) to reconcile immediate local results with a remote
page. Give every request a fresh epoch. On completion, pass `hybrid-merge-held` the current local hits and the keys of
all writes the reply might predate: unsynced edits, deletes, and writes acknowledged after the request was sent. A stale
ticket returns `nil`.

Display `hybridpage-hits`. Cache `hybridpage-hydrate` in the same transaction as the merge. Consume
`hybridpage-overflow` before advancing the remote cursor. It holds only undisplayed remote rows. Recheck their keys
against writes since the original request, not the next page's request. Page local suggestions separately: a full
display can cut off even an acknowledged local row. See the
[executable examples](../tests/db_mobile/query/hybrid_search_test.aln).

Inside Alien programs, import [`db_mobile.search`](../lib/db_mobile/search_mods/search.aln), [`db_mobile.engine`](../lib/db_mobile/engine.aln), [`db_mobile.sync`](../lib/db_mobile/sync.aln), or [`db_mobile.step_full`](../lib/db_mobile/step_full.aln) directly with `--lib-dir lib`:

```lisp
(import db_mobile.search :as srch)
(import db_mobile.search_seg :as sseg)
(import db.types :as dbt)
```

<details>
<summary>View in Alien-H (<code>.alh</code>)</summary>

```rust
import db_mobile.search as srch;

import db_mobile.search_seg as sseg;

import db.types as dbt;
```

</details>

#### Applying a schema migration plan

During writable open, call `migrate-apply-plan-resumable` from [`db_mobile.sql_migrate`](../lib/db_mobile/misc_mods/sql_migrate.aln)
and match the successful outcome.

- `MigPlanComplete(result)` means every step is complete. Append and durably flush
  `migplanresult-frames` in order before adopting `migplanresult-eng`. Publish a checkpoint
  if a rebuild fence is still pending before enabling writes.
- `MigPlanCheckpointNeeded(eng, applied, version, frames)` means more operations are pending.
  Append and durably flush `frames` in order, publish a checkpoint covering them, and call
  `migrate-apply-plan-resumable` again with the same plan. An empty frame list means the engine
  already has the progress to checkpoint, such as after WAL replay.

`applied` counts steps completed by the call. `version` includes any progress within a step.
When resuming a partial step, the runner verifies the skipped columns by table ID, column ID,
column definition, and limits. A mismatch returns `MigBadPlan`.
The resumable runner checks version continuity across all pending steps before staging any operation.
A fence outside the durable frontier or on a busy engine returns `MigEngineErr(EngInvalidState)`.
`migrate-apply-plan` returns a rebuild-fence error if the fence interrupts the call.

Who may write that checkpoint depends on the database:

- **Local tables only, or synced tables that never held sync state:** the returned engine can.
- **Sync, search or vector state:** close the files after saving the frames and open the database with its profile. The
  open writes the checkpoint. Close it, open the engine again and retry the plan. Adding two columns to a table with rows
  takes two such rounds.
- Pass the profile the new schema version when it opens (`expectedSchemaVersion` on the Web).
- A search index is unavailable (status `908`) after a table with rows was checkpointed and reopened. Register it again.

#### Which session may open what

- **`local`:** databases with local tables only. It refuses synced tables, sync frames, and search or vector entries, for
  reading as well as writing, and changes no file.
- **`core`:** also synced tables. It refuses databases that list a search or vector structure.
- **`search`:** also search indexes. It refuses vector structures.
- **`full`:** every database. Sealed databases need the seal add-on in addition.
- **Engine-level code** (an Alien program that imports [`db_mobile.engine`](../lib/db_mobile/engine.aln) or
  [`db_mobile.sim`](../lib/db_mobile/misc_mods/sim.aln) directly) knows rows, not sync registers or indexes. On a database that has
  such state:
  - It can read, write local tables and add columns.
  - It cannot write a checkpoint, nor rows of a synced table once sync state exists. With search or vector entries it
    cannot rotate the log either. These calls fail with `EngProfileRequired` (engine code `15`, status `115`), change no
    file and leave the session usable.
  - The way out is to open the database with the profile that owns the state. It makes the checkpoint.
  - Code that opens the files itself passes the decoded manifest and the scan of its logs (`rc/replay-log-chain`) to
    `eng-open-for-recovery`. The engine reads from them which state it must keep and how far the replay must go. Until all
    frames are replayed, finishing the open, migrations, checkpoints and rotations fail with `EngInvalidState`. Only a
    checkpoint of a database with sync, search or vector state reports `EngProfileRequired` first.
    `eng-owning-state` lifts the `EngProfileRequired` refusals. It is only for code that, like the profiles, writes the
    register, search and vector entries of every new manifest itself.
  - `ADML-OP-SYNC-MERGE` and `ADML-OP-GROUP` frames belong to the profiles. Staging one fails with `EngProfileRequired`.
  - The SDKs report status `115` as "unsupported profile": `ADM_ERR_UNSUPPORTED_PROFILE` in C, `unsupported-profile` on
    the Web, `.unsupportedProfile` in Swift and `UNSUPPORTED_PROFILE` in Kotlin.

#### Databases that lost their sync state

Before this refusal existed, a checkpoint by engine-level code dropped the sync group, all row versions and the delete
markers. No shipped profile did this.

- **Signs:** the app joined a group, but a sync pass fails with status `502` (not bound). In the files, the manifest lists a
  row segment and synced tables but no register segment. A later `core` checkpoint removes that second sign.
- **Do not join again with the same database.** The join fails with status `504` while synced tables have rows.
- **Recover as a new replica:**
  1. Keep the old files.
  2. Create a new database, join the group and sync with a healthy peer.
  3. Compare the old rows with the new database, and let the app or the user choose what to write again.
- **Deleted or unsynced?** For a row that only the old copy has, an insert that fails with status `911` means that the group
  deleted it. Any other such row has not reached that peer.
- **Lost for good:** deletes that had not reached a peer, and which of the old rows held unsynced edits.

---

---

## 5. Verification Gates and Platform Coverage

All subsystem tests, native/Wasm32 conformance suites, POSIX fault-injection tests, platform qualification checks, CT-taint audits, sanitizers, and Lean 4 formal proofs are wired into standard `make` targets:

- **Native & Wasm32 Test Suites (`make test-db-mobile`)** include:
  - [`c_store_conformance_suite.aln`](../tests/db_mobile/c_core/c_store_conformance_suite.aln) (`1,003` S1-S10
    checks: C core under `ASan+UBSan`, full native suite under trapping `UBSan` and `Valgrind Memcheck`),
    [`posix_fault_suite.aln`](../tests/db_mobile/c_core/posix_fault_suite.aln) (`150` fault-injection checks under
    `ASan+UBSan`, plus `381` `full_engine_crash_matrix` checks under trapping UBSan: `ENOSPC`, short writes,
    `EIO` `fsync` quarantine, corrupt manifest fallback, `fork()`/`SIGKILL` across
    create/commit/rotate/destroy), [`platform_qual_suite.aln`](../tests/db_mobile/c_core/platform_qual_suite.aln)
    (Storage Design Section 12 directory `flock`, boot ID, directory `fsync`/`F_FULLFSYNC`, Android
    mountinfo class allowlist, Apple backup-exclusion/protection hooks, and `touch.bridge.db.v1` checks),
    and [`c_core_integration_suite.aln`](../tests/db_mobile/c_core/c_core_integration_suite.aln) (live
    `profile_core_native`, `profile_search_native`, `profile_full_native`, R1 direct-handle shell, R2 POSIX
    `mmap` + VA-cap fallback + `AdmOpenOpts`, full storage-command pump, raw-exec safety guards, concurrent
    pthread callback quiescence fence, and fail-closed `unsupported-profile` rejection).
  - [`c_core_reopen_suite.aln`](../tests/db_mobile/host/c_core_reopen_suite.aln) (`200` open and shutdown cycles in one
    process with steady memory and threads, shells that overlap on three threads, new shells after an engine trap, forked
    children, and library unload; all four profiles, sealed, and sealed under ASan).
  - The native C, sealed end-to-end, POSIX leaf and packaged consumer suites run as shards in
    [`engine_shards/`](../tests/db_mobile/engine_shards), beside each other and each well inside the runner's
    300-second limit. The runner accepts them only when every wired shard reports its completed items and the
    items add up. `build/alien-run --lib-dir lib tests/db_mobile/c_core_suite.aln` still runs the whole native C
    suite in order, and `--shard k/8` runs one part of it.
  - [`web_sdk_runner_test.aln`](../tests/db_mobile/web_sdk_runner_test.aln): `38/38` live Wasm32 + OPFS SDK test suites
    covering concurrent close fencing, trap drain, durability-lost, checkpoint/reopen, two-replica sync convergence,
    end-to-end sealed DB lifecycle + >4 MiB sealed log reopen + trap-drain seal teardown + bidirectional sealed sync,
    `open({ searchDefs })` pre-replay `OP-OPEN-DEFS`, multi-chunk `writeFileChunk`, and `AbortSignal`-only checkpoint
    cancellation.
  - [`abi_shell_test.aln`](../tests/db_mobile/abi_shell_test.aln): live Wasm32 (`local/core/search/full`), native serve-loop (`local/core`), native R1 C-ABI trap-poison/detach-busy/cross-thread isolation, Wasm32 EH + reset trap-poisoning, and ACR fail-closed checks.
  - [`row_seg_view_test.aln`](../tests/db_mobile/row_seg_view_test.aln),
    [`r2_mmap_test.aln`](../tests/db_mobile/r2_mmap_test.aln),
    [`vector_persist_test.aln`](../tests/db_mobile/query/vector_persist_test.aln),
    [`fuzz_r1_test.aln`](../tests/db_mobile/fuzz_r1_test.aln),
    [`seal_test.aln`](../tests/db_mobile/seal_test.aln),
    [`seal_native_test.aln`](../tests/db_mobile/seal_native_test.aln), and
    [`seal_sdk_e2e_suite.aln`](../tests/db_mobile/seal_sdk_e2e_suite.aln): adversarial bounds/corruption, R2
    `ext-bytes` POSIX `mmap` + paired `ADMF`/`ADMD` + bounded streaming checkpoints, persistent `ADMH v1`
    HNSW reopen parity, R1 fuzz/downgrade, ADME v1 KAT/negative-security, and end-to-end Native <-> Wasm32
    sealed SDK interop suites.
- **Live Target Platform Qualification ([`results_platforms.json`](../bench/db_mobile/results_platforms.json))**:
  - **Apple Silicon (macOS 26.6 arm64, Apple M4 Pro Virtual, Xcode 27.1, Swift 6.4, APFS)**: `6/6` APFS
    platform checks PASS (`apple-dirlock-check`, `boot-id-check` via `kern.bootsessionuuid`, `F_FULLFSYNC`
    create/unlink, `apple-hooks-check`, `touch-bridge-db-smoke`, `1` expected skip on macOS
    `os_proc_available_memory`), `710/710` S1-S10 conformance, `209/209` R2 mmap whitebox, `703/703` C core
    integration across `core+seal` (`354`), `search` (`42`), `reject` (`5`), `full+seal+p2vec` (`191`), and
    `full --seal-only` (`111`), 3-slice `AlienDBMobileCore.xcframework` (`ios-arm64`, `ios-arm64-sim`,
    `macos-arm64`, FULL + ADME v1 seal), Swift 6.4 release build
    (`swift build --disable-sandbox -c release`, `6.48 s`), and live W3 + R2 APFS benchmarks.
  - **iOS 26.2 Simulator (`arm64`, iPhone 17 Pro, `xcrun simctl spawn` + Mobile Safari)**: `6/6` platform
    checks PASS (`1` expected skip on Simulator `os_proc_available_memory`; covers directory `flock`,
    `boot-id`, APFS `F_FULLFSYNC`, backup exclusion, data protection, `touch.bridge.db.v1`) AND live Mobile
    Safari WebKit verification of the `/db-mobile/` Wasm32 playground (`OPFS SyncAccessHandle`,
    `Ready 2411.0 ms`, `1,000` docs, `6.00 ms` initial live query, `0 B` lazy seal, clean portrait mobile
    layout).
  - **Android (`aarch64-linux-android26`)**: ELF64 AArch64 cross-compile verified across all 5 profiles (`local`/`core`/`search`/`full`/`seal`); Bionic-linked 16 KiB-aligned (`Align = 0x4000`) `libaliendb_mobile.so` verified with Android NDK r27b.
  - **Web Runtimes**: `38/38` live Wasm32 + OPFS SDK test suites PASS on both Node.js `v24.19.0` and Bun `1.3.11`, plus
    live Mobile Safari WebKit on iOS 26.2 Simulator.
- **Constant-Time Taint Audits (`alien-ir-verify --ct-check-all`)**: `4/4` checks passing on [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) and `2/2` on [`lib/db_mobile/seal_key_wasm.aln`](../lib/db_mobile/seal_key_wasm.aln) across Level-A AIR-L and Level-B post-RA MIR (`-O1` and `-O2`).
- **Formal Proofs (`make verify-db-mobile`)**: 85 public / 295 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`).
- **Sanitizers & Repo Gates**: `make test-sanitizers` (`UBSan-trap` + Valgrind 0 leaks), `./build/alien-test --only 0`, `make check-test-hygiene`, `./tools/scripts/sync-doc-links.aln --check`, `./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln -- --check`.

```bash
make test-db-mobile
make verify-db-mobile
make test-sanitizers
./build/alien-test --only 0
make check-test-hygiene
./tools/scripts/sync-doc-links.aln --check
```
