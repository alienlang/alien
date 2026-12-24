# AlienDB Mobile User Guide (`db_mobile`)

**AlienDB Mobile** ([`lib/db_mobile/`](../lib/db_mobile/), [`ext/db_mobile/`](../ext/db_mobile/)) is a local-first embedded database, instant full-text search, optional local HNSW vector search, and Merkle-tree sync SDK for **iOS**, **Android**, and the **Web**.

Every engine component is written in pure, statically typed Alien (`--caps none --strict-types`), executes against an abstract storage contract with zero ambient I/O, and compiles cleanly to native AArch64/x86-64 libraries and zero-import WebAssembly (`wasm32`). Platform shells (`ext/db_mobile/{core,ios,android,web}/`) supply the thread-confined FFI runner, POSIX and OPFS S1-S10 storage adapters, and memory/trap safety fences.

- Design specifications: [AlienDB Mobile Design](designs/db/alien-db-mobile-design.md), [Storage Adapters Design](designs/db/alien-db-mobile-storage-design.md), and [R2 External Byte Views Design](designs/compiler/alien-ext-bytes-r2-design.md)
- Formal proofs: 50 public / 213 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`) in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean)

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
   [`bench_w3_durable.c`](../bench/db_mobile/bench_w3_durable.c),
   [`bench_w4_sync.aln`](../bench/db_mobile/bench_w4_sync.aln) ->
   [`bench/db_mobile/results_w3w4.json`](../bench/db_mobile/results_w3w4.json)): runs AlienDB Mobile through
   the full `adm_db_write_raw` / `adm_db_maintain_checkpoint` +
   [`adm_store_posix.c`](../ext/db_mobile/core/adm_store_posix.c) WAL `fdatasync` path (`durability=full`)
   directly against SQLite3 WAL (`synchronous=FULL`, `wal_autocheckpoint=0`), verifying order-sensitive
   64-bit FNV-1a parity over every PK, integer value, and body byte.
3. **ADME v1 Authenticated Encryption Harness** ([`bench/db_mobile/bench_seal.aln`](../bench/db_mobile/bench_seal.aln) -> [`bench/db_mobile/results_seal.json`](../bench/db_mobile/results_seal.json)): measures sealed 10k-row `ADMC` sync overhead across 516 rounds, 100x manifest seal/open, 1 MiB `ADMS` segment seal/open, and 64 KiB random-access chunk decryption.

### 4.1 10,000 Records (1,600 Keystrokes, `match_hash=336894652706431684`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`1.23 us / 6.72 us`** vs SQLite3 `37.77 us / 215.20 us` (**30.7x / 32.0x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`1.58 us / 5.45 us`** vs SQLite3 `35.55 us / 101.67 us` (**22.5x / 18.7x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`0.61 us / 1.04 us`** vs SQLite3 `1,116.51 us / 2,000.56 us` (**1,830x / 1,924x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`1.63 us / 26.82 us`**; SQLite3 FTS5 `87.03 us / 5,321.14 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (10k docs)**: AlienDB Mobile **`291.05 ms`** (streaming CSR `search-bulk-load-stream`); SQLite3 WAL+FTS5 `635.06 ms` (**2.18x faster**)
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`0.17 ms`** (eager full-structure validation `search-seg-open`: `70.98 ms`); SQLite3 isolated-process reopen `0.75 ms` (**4.39x faster**)
  - **W6 Peak `VmHWM`**: AlienDB Mobile **`53.6 MiB`** (`54,868 KiB`); SQLite3 `8.4 MiB` (`8,564 KiB`)

### 4.2 100,000 Records (8,000 Keystrokes, `match_hash=589111362385543272`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`3.90 us / 21.84 us`** vs SQLite3 `108.93 us / 1,210.42 us` (**27.9x / 55.4x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`2.54 us / 35.10 us`** vs SQLite3 `73.21 us / 2,163.84 us` (**28.8x / 61.6x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`1.25 us / 2.28 us`** vs SQLite3 `13,990.99 us / 27,053.04 us` (**11,193x / 11,865x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`10.22 us / 130.57 us`** (`0.13 ms` p99, well under the `4 ms` mobile target); SQLite3 FTS5 `381.66 us / 59,012.71 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (100k docs)**: AlienDB Mobile **`6,240.39 ms`** (streaming CSR); SQLite3 WAL+FTS5 `8,183.40 ms` (**1.31x faster**)
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`1.98 ms`** (eager full-structure validation `search-seg-open`: `1,773.53 ms`); SQLite3 isolated-process reopen `0.81 ms` (DRAM CRC32C floor over full `21 MiB` ADMF vs SQLite's unverified 4 KiB Page 1 read)
  - **W6 Peak `VmHWM`**: AlienDB Mobile **`224.2 MiB`** (`229,624 KiB`, **8.9x lower** than `1,994 MiB` via `CompactSeg` CSR + `RowSegView` `ADRS v2`); SQLite3 `9.4 MiB` (`9,620 KiB`)

### 4.3 Equal-Work W3 Durable POSIX WAL OLTP, W4 10k Sync, W7 Persistent HNSW & ADME v1 Encryption

- **W3 Durable POSIX OLTP on Linux x86-64 (`10,000` rows, `durability=full`, `wal_autocheckpoint=0`, direct R1 reads, exact FNV-1a parity `point_hash=18403657696791169919`, `range_hash=2419480389524059369`, [`results_w3w4.json`](../bench/db_mobile/results_w3w4.json))**:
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
    and `mmap=512 MiB` (`4.886 ms` open, `0.579 ms` `q100`, `6,208 KiB` peak HWM)
- **W4 10,000-Row Plaintext `ADMC` Sync Reconciliation (`2,000` shared + `10,000` divergent -> `12,000` exact row-by-row verified convergence)**:
  - **Total Reconciliation Time**: **`64.72 ms`** (**`154,509 diff rows/s`**; `14.35 ms` codec, `50.35 ms` merge)
  - **Wire Traffic**: `516` round trips, `2,031,198 B` total (`203.12 B / diff row`), `51.1 MiB` peak `VmHWM`
- **W7 Persistent `ADMH v1` HNSW Vector & Hybrid RRF (`10,000` vectors, Cosine, `M=16, ef_con=100, ef_search=64`, bit-identical reopen, [`results_w7_vector.json`](../bench/db_mobile/results_w7_vector.json))**:
  - **128-dim**: Top-10 ANN **`0.056 ms` p50 (`17,164 QPS`, `99.4%` Recall@10, `1.62x` faster than SIMD brute force)**, real disk file reopen **`21.39 ms`** (**`22.67x` faster** than `484.8 ms` rebuild; `13.65 ms` in-memory decode), hybrid BM25+Vector RRF **`0.157 ms` p50**.
  - **384-dim**: Top-10 ANN **`0.119 ms` p50 (`8,267 QPS`, `99.0%` Recall@10, `3.70x` faster than SIMD brute force)**, real disk file reopen **`52.61 ms`** (**`17.72x` faster** than `932.4 ms` rebuild; `37.21 ms` in-memory decode), hybrid BM25+Vector RRF **`0.256 ms` p50**.
- **ADME v1 Authenticated Encryption (`seal` add-on, [`results_seal.json`](../bench/db_mobile/results_seal.json))**:
  - **Sealed 10k-Row `ADMC` Sync (`516` rounds, `2,097,246 B` wire)**: `90.2 ms` total (**`7.0 ms`** AEAD seal/open overhead)
  - **1 MiB `ADMS` Segment Seal / Open**: **`1,466.1 MB/s`** (`0.7 ms`) seal / **`1,505.1 MB/s`** (`0.7 ms`) open
  - **64 KiB Random-Access Chunk Open**: **`3,988.2 MB/s`** (`1.6 ms` for 100 chunks)
  - **100x Dual-Slot Manifest Seal/Open**: `11.8 ms`
- **R2 `ext-bytes` POSIX `mmap` Isolated-Process Reopen & Memory Benchmarks (`row_v1_v2_and_search_readonly_reopen`, 5 trials/arm, exact FNV-1a parity `cafaa6c8eb0726bb` on 100k rows and `1e6f4225c4474c77` on 100k search, [`results_r2_mmap.json`](../bench/db_mobile/results_r2_mmap.json))**:
  - **100k Warm Row Reopen (`ADMS v2` & full-CRC32C)**: `alien_v2_lazy_mmap_on` **`0.578 ms`** open /
    **`0.184 ms`** `q100_warm` (`open_anon = 676 KiB`, `open_minflt = 114`, **2.52x faster warm `q100`**
    than SQLite3 `mmap=512 MiB` `0.463 ms`) and `alien_v1_mmap_normal` full-CRC32C **`1.784 ms`** open /
    **`0.009 ms`** `q1` / **`0.163 ms`** `q100` (`open_anon = 700 KiB`, **2.84x faster `q100`** than SQLite3
    `mmap=512 MiB`) vs SQLite3 `mmap=0` (`0.384 ms` open, `0.408 ms` `q100`) and `mmap=512 MiB` (`0.378 ms`
    open, `0.463 ms` `q100`).
  - **100k Evicted Row Reopen (`POSIX_FADV_DONTNEED`, verified `mincore_res = 0`)**: `alien_v2_lazy_mmap_on` **`4.217 ms`** open / **`1.562 ms`** `q1` / **`1.506 ms`** `q100` (`open_anon = 676 KiB`, `open_minflt = 112`, **1.63x faster `q100`** than SQLite3 `mmap=512 MiB` `2.454 ms` and **13.04x faster** than `mmap=0` `19.634 ms`), total `7.285 ms` (**2.99x faster** than SQLite3 `mmap=0` `21.770 ms`).
  - **100k Warm Search Reopen (`ADMF` + `ADMD` + `ADMS v2`)**: `alien_mmap_on` **`2.185 ms`** open / **`0.026 ms`** `q1` / **`1.416 ms`** `q100` / **`3.627 ms`** total `open+q1+q100` (**68.8x faster total** and **168.7x faster `q100`** than SQLite3 FTS5 `mmap=512 MiB` `249.547 ms` / `238.908 ms`; `open_anon = 772 KiB`, **45.4x lower** than `mmap=off` `35.1 MiB`).
  - **100k Evicted Search Reopen (`mincore_res = 0`)**: `alien_mmap_on` **`10.603 ms`** open / **`0.032 ms`** `q1` / **`1.480 ms`** `q100` / **`12.115 ms`** total `open+q1+q100` (**22.7x faster total** and **168.4x faster `q100`** than SQLite3 FTS5 `mmap=512 MiB` `275.535 ms` / `249.278 ms`; `open_anon = 776 KiB`).
  - **10k Warm / Evicted Row Reopen**: `alien_mmap_on` **`0.683 ms` warm / `2.298 ms` evicted** (`0.008 ms` warm `q1`, `0.118 ms` / `0.135 ms` `q100`), **`700 KiB`** dirty anon RAM (`open_minflt = 133`).
- **Zero-Copy `ADMH v1` Vector `mmap` Reopen & Certified SIMD ANN (`10k x 384D` Cosine, `ef=48`, `k=10`, exact parity `35255dbef3a849b2`, [`results_r2_vector.json`](../bench/db_mobile/results_r2_vector.json))**:
  - **Warm Reopen**: `alien_admh_v1_mmap` **`2.036 ms`** (**10.5x** faster than `admv_heap` `21.301 ms`, `open_anon = 2,200 KiB` = **28.7x** lower than `63,040 KiB` `admv_heap` open anon, `VmHWM = 23,248 KiB`).
  - **Certified SIMD ANN (`ADM_VEC_IMPORT_CERTIFY_LANES`)**: `alien_admh_v1_mmap_certify` **`0.097 ms` p50 /
    `0.141 ms` p99** (`Recall@10 = 0.9920`, `RssAnon = 2,732 KiB` flat across all 50 queries,
    `VmHWM = 23,792 KiB`, exact + shared-PK score parity PASS) using 4-row AVX2+FMA / NEON
    `ext-bytes-f32-dot-batch` + `ext-bytes-f32-{dot,l2}-at` + exact scalar `f64` top-k rescore (**7.52x
    faster** than uncertified strict serial `f64` `0.729 ms`, matching in-process `admv_heap` `0.096 ms` p50
    / `0.151 ms` p99 across the C-host pthread RPC boundary).

**Honest scope notes and remaining tradeoffs**:
- On matched keystroke search (W2 Match-Set and Static-Rank), AlienDB Mobile beats SQLite3 FTS5 by **18.7x to 11,865x** using flat unboxed CSR `CompactSeg` postings, advancing binary-search intersections, precomputed `pref12` top-200 lists, and UB-pruned MaxScore BM25, and on full isolated-process 100k search reopen + 100 queries beats SQLite3 FTS5 by **68.8x warm** (`3.63` vs `249.55 ms`) and **22.7x cold evicted** (`12.12` vs `275.54 ms`).
- On W3 durable POSIX WAL OLTP, AlienDB Mobile beats SQLite3 WAL on point PK reads (**3.07x** throughput / **3.97x** p50 Linux, **15.73x** Apple M4 Pro), 50-row range scans (**1.74x** Linux / **1.17x** Apple M4 Pro), single-row durable commits (**1.33x** throughput / **1.43x** p50 Linux, **1.56x** Apple M4 Pro), and 1,000-row batched commits (**1.15x** Linux), while 10k seed (`18.61` vs `14.94 ms`) and warm lazy reopen (`0.573` vs `0.418 ms`) are Active WIP (optimization in progress).
- With R2 `ext-bytes` POSIX `mmap`, header-first single-slot manifest framing, stack-buffered `getdents64`,
  and `ADMS v2` 64 KiB block-CRC lazy verification, isolated-process 100k-row dirty anonymous RAM drops to
  **`676 KiB`** (`114` minor faults, **-54%** vs pre-lazy baseline) and 100k warm reopen reaches
  **`0.578 ms`** (with `0.184 ms` warm `q100`, **2.52x faster** than SQLite3 `mmap=512 MiB` `0.463 ms`).
  Verified protocol/language ceilings remain where Alien performs extra safety work SQLite omits:
  cold-process Alien GC/runtime TC init + upfront multi-file manifest/footer CRC32C and 64 KiB first-touch
  block CRC32C (`0.578 ms` warm / `4.217 ms` cold evicted vs SQLite3's 1-file unverified `0.378 ms` /
  `1.102 ms`), fresh WAL + manifest `fdatasync`s on first post-reopen durable commit (`2.853 ms` vs SQLite3
  `1.266 ms`), and 2-semispace copying GC `VmHWM` (`16.6 MiB` W3 / `224 MiB` 100k in-memory build vs
  SQLite3's `4.2 MiB` / `9.4 MiB`).

Reproduce all benchmarks and refresh the SVG charts end-to-end with:

```bash
./build/alien-run --lib-dir lib bench/db_mobile/size_report.aln --out-json bench/db_mobile/results_sizes.json
./build/alien-run --lib-dir lib bench/db_mobile/run_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/run_w3w4_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/run_r2_bench.aln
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
  - Everything in `search`, plus the local HNSW vector index sidecar ([`db_mobile.vector`](../lib/db_mobile/vector.aln)), persistent `ADMH v1` HNSW snapshots ([`db_mobile.vector_seg`](../lib/db_mobile/vector_seg.aln)), and Reciprocal Rank Fusion (RRF) hybrid search.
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

Reproduce exact per-module size attribution at any time with:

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
|  Pure Alien Engine (lib/db_mobile/, 59 modules, --caps none)      |
|  - engine, recover, log, segment, verified_view, row_seg_view     |
|  - query, live, validate, admit, registers, sync{,_tree,_codec,_persist} |
|  - search, search_{norm,attach,seg,util,view}, vector{,_seg,_seg_view} |
|  - seal, seal_ffi, seal_key_{native,wasm}, profile_seal{,_native} |
|  - step_{codec,state,open,local,core,search,full}                 |
|  - ffi_{slot,lib,ext_native,serve_native}, profile_{local..full}  |
+-------------------------------------------------------------------+
```

### Core Guarantees

1. **Zero-ambient-I/O pure engine**: All 59 modules in `lib/db_mobile/` compile cleanly (`--strict-types` on regular modules and `--alien-s --verify-ir` on `adm_core_leaf_s.aln`, `adm_store_leaf_s.aln`, and `adm_jni_leaf_s.aln`) and perform zero direct syscalls or host imports (except the thin `!ffi` boundary and key-adapter modules); storage reads, writes, flushes, and directory lifecycle steps are driven explicitly by the host shell.
2. **Crash-safe storage (S1-S10) and full typed SDK pumps**: Dual 64 KiB `ADMN` manifest slots with CRC32C,
   `ADML` append-only framed logs, 6-state edition classification (`EdStable`, `EdUnstable`, `EdDestroying`,
   `EdUnreadableMeta`, `EdCorrupt`, `EdGarbage`), component-by-component `O_NOFOLLOW` descriptor traversal
   below the trusted OS app container on POSIX, exclusive Web Locks + OPFS sync handles on the Web, and full
   storage-command pumps (`write`, `flush`, `maintainCheckpoint`, `syncStep`) with uniform raw-exec safety
   guards across C11, Swift, Kotlin, and Web.
3. **R2 `ext-bytes` POSIX `mmap` zero-copy `RowSegView` (`ADRS v2`) and paired `SearchSegView`
   (`ADMF`/`ADMD`)**: Reopened row checkpoints and search segments read directly out of POSIX
   `mmap(PROT_READ | MAP_PRIVATE)` segments (`ext-bytes`, zero retained FDs, versioned `ExtBytesRegistry`,
   Lean 4 safety proofs, and in-place 3-way `ADMS v1` CRC32C verification + P5 bounds checks), keeping dirty
   anonymous heap RAM constant at **`928 KiB` (`0.91 MiB`)** across both 10k and 100k row reopens (**23.8x
   lower** than `22.1 MiB` heap-backed reopen) while reopening 100k rows in **`8.79 ms`** (**9.1x faster**
   than `80.13 ms` heap-backed reopen).
4. **Per-thread GC-rooted R1 library handles**: Native profiles expose direct `adm_{open,step,read,close}_r1` handles over the compiler's per-thread 62-slot GC-rooted handle table (`ffi-handle-*`) alongside the serve-loop ABI, with busy-state reentrancy rejection, allocation-free unwind trap poisoning, `alien_lib_thread_detach` busy guards, and global atomic generation isolation.
5. **Fail-closed memory admission, trap drain, and durability modes**: Every open/create reserves memory in
   two stages against a process budget (`64 MiB` native default, `256 MiB` / 4 slots Web default).
   On an engine trap or ABI violation, the shell drains in-flight storage operations, flushes unconfirmed
   appended frames (or delivers a quiescence-fenced `durability-lost` LSN range), closes handles, and
   releases locks before freeing reservations. Choose `full`, `normal`, or `none` (zero durability-class
   probes and zero flushes).

---

## 3. Platform Quickstarts

### 3.1 Web (Zero-Dependency ESM + Dedicated Worker + OPFS)

Package directory: [`ext/db_mobile/web/`](../ext/db_mobile/web/) (`package.json`, `index.mjs`, `index.d.ts`, [`worker.mjs`](../ext/db_mobile/web/worker.mjs), [`opfs_adapter.mjs`](../ext/db_mobile/web/opfs_adapter.mjs), `wasm_bridge.mjs`, [`admp_codec.mjs`](../ext/db_mobile/web/admp_codec.mjs)).

Build all four zero-import Wasm profile bundles (`local`, `core`, `search`, `full`) into `ext/db_mobile/web/dist/`:

```bash
./build/alien-run --lib-dir lib ext/db_mobile/web/build_wasm.aln
```

Use from an ES module in a secure context (HTTPS or localhost) with WebAssembly tail calls, Web Locks, and OPFS sync access handles:

```js
import { AlienDBMobile, DUR_MODE_FULL } from './ext/db_mobile/web/index.mjs';

const db = await AlienDBMobile.create({
  name: 'notes_app',
  profile: 'search',
  durabilityMode: DUR_MODE_FULL,
  tables: [
    {
      tid: 1n,
      name: 'notes',
      columns: ['id', 'title', 'body', 'rank'],
      search: {
        fields: [{ colIdx: 1, weight: 2.0 }, { colIdx: 2, weight: 1.0 }],
        staticRank: { hasCol: true, colIdx: 3, desc: true },
      },
    },
  ],
});

await db.write([{ op: 'put', tid: 1n, pk: 1n, row: [1n, 'AlienDB Mobile', 'Fast offline search', 100n] }]);
const hits = await db.search({ tid: 1n, query: 'alien offl', k: 20 });
await db.close();
```

Every 64-bit Alien integer (signed 61-bit `i64` and unsigned 60-bit `u60`) crosses the JS boundary as `bigint` with strict range checks (`assertI61`, `assertU60`).

### 3.2 iOS and macOS (SwiftPM + XCFramework)

Package root: [`ext/db_mobile/Package.swift`](../ext/db_mobile/Package.swift) (targets `iOS 17+`, zero dependency on `AlienTouchUIKit`, zero `unsafeFlags`, Swift 6 concurrency clean).

Build the self-contained iOS device + iOS Simulator + macOS `ios/build/AlienDBMobileCore.xcframework` (combining the C11 POSIX core, Objective-C Apple hooks, and compiled `profile_*_native.o` engine) on macOS:

```bash
./ext/db_mobile/ios/build_xcframework.aln --profile search
```

Consume from Swift via the dedicated-pthread actor `AlienDB`:

```swift
import AlienDBMobile

let db = try AlienDB()
let opened = try await db.open(name: "notes_app", requireWritable: true)
let resp = try await db.execRaw(requestBytes)
try await db.shutdown()
```

Storage lives strictly inside the app's private container at `Library/Application Support/AlienDB-Mobile-v1/` with `NSURLIsExcludedFromBackupKey` applied via [`ext/db_mobile/core/adm_apple_hooks.m`](../ext/db_mobile/core/adm_apple_hooks.m).

### 3.3 Android (Kotlin + Strict C11 JNI)

Build the 16 KiB ELF page-aligned (`-Wl,-z,max-page-size=16384`, Android 15 SDK 35 compliant) `libaliendb_mobile.so` with Android NDK:

```bash
./ext/db_mobile/android/build_android_so.aln --profile search --api 26
```

Consume from Kotlin coroutines via `com.alien.dbmobile.AlienDB`:

```kotlin
val db = AlienDB.create(context)
val opened = db.open("notes_app", requireWritable = true)
val resp = db.execRaw(requestBytes)
db.shutdown()
```

Storage lives strictly inside `<Context.dataDir>/no_backup/AlienDB-Mobile-v1/` without invoking `getNoBackupFilesDir()` on the main thread.

### 3.4 AlienTouch Bridge (`touch.bridge.db.v1`)

Both [`AlienDBBridge.swift`](../ext/db_mobile/ios/Sources/AlienDBMobile/AlienDBBridge.swift) and
[`AlienDB.kt`](../ext/db_mobile/android/src/main/kotlin/com/alien/dbmobile/AlienDB.kt) implement the
`touch.bridge.db.v1` invalidation hint contract (Storage Design Section 10). Store IDs are strictly
validated as database names (`[A-Za-z0-9_-]{1,64}`), query tags accept `[A-Za-z0-9_.:-]{1,64}` without `..`,
and only `(storeId, queryTag, generation)` hints cross the bridge with monotonic coalescing (zero row
payloads).

### 3.5 Pure Alien Usage

Inside Alien programs, import [`db_mobile.search`](../lib/db_mobile/search.aln), [`db_mobile.engine`](../lib/db_mobile/engine.aln), [`db_mobile.sync`](../lib/db_mobile/sync.aln), or [`db_mobile.step_full`](../lib/db_mobile/step_full.aln) directly with `--lib-dir lib`:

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

---

---

## 5. Verification Gates and Platform Coverage

All subsystem tests, native/Wasm32 conformance suites, POSIX fault-injection tests, platform qualification checks, CT-taint audits, sanitizers, and Lean 4 formal proofs are wired into standard `make` targets:

- **Native & Wasm32 Test Suites (`make test-db-mobile`)**: 40 native suites + 28 `wasm32` suites, including:
  - [`c_store_conformance_suite.aln`](../tests/db_mobile/c_store_conformance_suite.aln) (`1,003` S1-S10
    checks: C core under `ASan+UBSan`, full native suite under trapping `UBSan` and `Valgrind Memcheck`),
    [`posix_fault_test.c`](../tests/db_mobile/posix_fault_test.c) (`150` fault-injection checks under
    `ASan+UBSan`, plus `381` `full_engine_crash_matrix` checks under trapping UBSan: `ENOSPC`, short writes,
    `EIO` `fsync` quarantine, corrupt manifest fallback, `fork()`/`SIGKILL` across
    create/commit/rotate/destroy), [`platform_qual_suite.aln`](../tests/db_mobile/platform_qual_suite.aln)
    (Storage Design Section 12 directory `flock`, boot ID, directory `fsync`/`F_FULLFSYNC`, Android
    mountinfo class allowlist, Apple backup-exclusion/protection hooks, and `touch.bridge.db.v1` checks),
    and [`c_core_integration_suite.aln`](../tests/db_mobile/c_core_integration_suite.aln) (live
    `profile_core_native`, `profile_search_native`, `profile_full_native`, R1 direct-handle shell, R2 POSIX
    `mmap` + VA-cap fallback + `AdmOpenOpts`, full storage-command pump, raw-exec safety guards, concurrent
    pthread callback quiescence fence, and fail-closed `unsupported-profile` rejection).
  - [`web_sdk_runner_test.aln`](../tests/db_mobile/web_sdk_runner_test.aln): `35/35` live Wasm32 + OPFS SDK test suites covering concurrent close fencing, trap drain, durability-lost, checkpoint/reopen, two-replica sync convergence, end-to-end sealed DB lifecycle + >4 MiB sealed log reopen + trap-drain seal teardown + bidirectional sealed sync, `open({ searchDefs })` pre-replay `OP-OPEN-DEFS`, multi-chunk `writeFileChunk`, and `AbortSignal`-only checkpoint cancellation.
  - [`abi_shell_test.aln`](../tests/db_mobile/abi_shell_test.aln): live Wasm32 (`local/core/search/full`), native serve-loop (`local/core`), native R1 C-ABI trap-poison/detach-busy/cross-thread isolation, Wasm32 EH + reset trap-poisoning, and ACR fail-closed checks.
  - [`row_seg_view_test.aln`](../tests/db_mobile/row_seg_view_test.aln),
    [`r2_mmap_test.aln`](../tests/db_mobile/r2_mmap_test.aln),
    [`vector_persist_test.aln`](../tests/db_mobile/vector_persist_test.aln),
    [`fuzz_r1_test.aln`](../tests/db_mobile/fuzz_r1_test.aln),
    [`seal_test.aln`](../tests/db_mobile/seal_test.aln),
    [`seal_native_test.aln`](../tests/db_mobile/seal_native_test.aln), and
    [`seal_sdk_e2e_test.aln`](../tests/db_mobile/seal_sdk_e2e_test.aln): adversarial bounds/corruption, R2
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
  - **Web Runtimes**: `35/35` live Wasm32 + OPFS SDK test suites PASS on both Node.js `v24.19.0` and Bun `1.3.11`, plus live Mobile Safari WebKit on iOS 26.2 Simulator.
- **Constant-Time Taint Audits (`alien-ir-verify --ct-check-all`)**: `4/4` checks passing on [`lib/db_mobile/seal.aln`](../lib/db_mobile/seal.aln) and `2/2` on [`lib/db_mobile/seal_key_wasm.aln`](../lib/db_mobile/seal_key_wasm.aln) across Level-A AIR-L and Level-B post-RA MIR (`-O1` and `-O2`).
- **Formal Proofs (`make verify-db-mobile`)**: 50 public / 213 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`).
- **Sanitizers & Repo Gates**: `make test-sanitizers` (`UBSan-trap` + Valgrind 0 leaks), `./build/alien-test --only 0`, `./tools/scripts/check-test-hygiene.aln`, `./tools/scripts/sync-doc-links.aln --check`, `./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln -- --check`.

```bash
make test-db-mobile
make verify-db-mobile
make test-sanitizers
./build/alien-test --only 0
./tools/scripts/check-test-hygiene.aln
./tools/scripts/sync-doc-links.aln --check
```
