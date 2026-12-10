# AlienDB Mobile User Guide (`db_mobile`)

**AlienDB Mobile** (`lib/db_mobile/`, `ext/db_mobile/`) is a local-first embedded database, instant full-text search, optional local HNSW vector search, and Merkle-tree sync SDK for **iOS**, **Android**, and the **Web**.

Every engine component is written in pure, statically typed Alien (`--caps none --strict-types`), executes against an abstract storage contract with zero ambient I/O, and compiles cleanly to native AArch64/x86-64 libraries and zero-import WebAssembly (`wasm32`). Platform shells (`ext/db_mobile/{core,ios,android,web}/`) supply the thread-confined FFI runner, POSIX and OPFS S1-S10 storage adapters, and memory/trap safety fences.

- Design specifications: [AlienDB Mobile Design](ALIEN-DB-MOBILE-DESIGN.md) and [Storage Adapters Design](ALIEN-DB-MOBILE-STORAGE-DESIGN.md)
- Formal proofs: 31 public / 131 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`) in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean)

---

## 1. Profiles and Measured Binary Sizes

AlienDB Mobile ships four opt-in compile profiles (`lib/db_mobile/profile_{local,core,search,full}.aln` for `wasm32`, and `profile_*_native.aln` for native C-ABI static objects) plus the opt-in `ADME v1` authenticated encryption add-on (`profile_seal.aln`, `profile_seal_native.aln`). Applications pay only for the features they link (`0` dead runtime leaks verified mechanically by `size_report.aln`):

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-mobile-sizes-dark.svg">
    <img src="assets/bench/db-mobile-sizes-light.svg" alt="AlienDB Mobile profile binary sizes (Wasm32 vs AArch64 gzip-9 KiB)" width="390">
  </picture>
</p>

- **`local`** (ABI level `0`; `663.8 KiB` raw / **`240.7 KiB` `gzip -9`** on `wasm32 -O1`, `87.8 KiB` smaller than `sql.js`; **`290.7 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Local-only embedded database: tables, MVCC snapshots, zero-copy `ADRS v2` `RowSegView`, `ADML` log and crash recovery, AQL queries, live subscriptions, and handle shell. Rejects synced schemas, `ADRG` segments, sync opcodes, search, and vector ops with `unsupported-profile`.
- **`core`** (ABI level `1`; `956.4 KiB` raw / **`341.1 KiB` `gzip -9`** on `wasm32 -O1`; **`389.3 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `local`, plus LWW/HLC registers and local-first Merkle-tree sync (`ADMC` v1).
  - Live linked native binaries measured: **`454.3 KiB` `gzip -9`** stripped Apple Silicon app-binary delta (`AlienDBMobileCore.xcframework`), **`453.2 KiB` `gzip -9`** stripped Android NDK r27b 16 KiB-aligned `libaliendb_mobile.so` (`arm64-v8a`, `1,685,024 B` stripped raw).
- **`search`** (ABI level `2`; `1,250.8 KiB` raw / **`446.4 KiB` `gzip -9`** on `wasm32 -O1`; **`495.5 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `core`, plus Unicode normalization, unboxed CSR `CompactSeg` BM25 instant prefix search, zero-copy `ADMF`/`ADMD` segments, and the 64 KiB keystroke prefix cache.
- **`full`** (ABI level `3`; `1,389.6 KiB` raw / **`502.4 KiB` `gzip -9`** on `wasm32 -O1`; **`550.8 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `search`, plus the local HNSW vector index sidecar (`db_mobile.vector`) and Reciprocal Rank Fusion (RRF) hybrid search.
- **`seal` add-on (`ADME v1`)**:
  - Opt-in authenticated encryption for manifests, log frames, `ADMS` segments (with 64 KiB random-access chunk authentication), and `ADMC` sync envelopes (`lib/db_mobile/{seal,seal_key_native,seal_key_wasm,profile_seal,profile_seal_native}.aln`), verified against Level-A AIR-L and Level-B post-RA MIR constant-time taint checks (`6/6` passing).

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
|  Pure Alien Engine (lib/db_mobile/, 48 modules, --caps none)      |
|  - engine, recover, log, segment, row_seg_view, query, live       |
|  - validate, admit, registers, sync, sync_{tree,codec,persist}    |
|  - search, search_{norm,seg,util,view}, vector                    |
|  - seal, seal_key_{native,wasm}, profile_seal{,_native}           |
|  - step_{codec,state,open,local,core,search,full}                 |
|  - ffi_{slot,lib,serve_native}, profile_{local,core,search,full}  |
+-------------------------------------------------------------------+
```

### Core Guarantees

1. **Zero-ambient-I/O pure engine**: All 48 modules in `lib/db_mobile/` compile with `--strict-types` and perform zero direct syscalls or host imports (except the thin `!ffi` boundary and key-adapter modules); storage reads, writes, flushes, and directory lifecycle steps are driven explicitly by the host shell.
2. **Crash-safe storage (S1-S10) and full typed SDK pumps**: Dual 64 KiB `ADMN` manifest slots with CRC32C, `ADML` append-only framed logs, 6-state edition classification (`EdStable`, `EdUnstable`, `EdDestroying`, `EdUnreadableMeta`, `EdCorrupt`, `EdGarbage`), component-by-component `O_NOFOLLOW` descriptor traversal below the trusted OS app container on POSIX, exclusive Web Locks + OPFS sync handles on the Web, and full storage-command pumps (`write`, `flush`, `maintainCheckpoint`, `syncStep`) with uniform raw-exec safety guards across C11, Swift, Kotlin, and Web.
3. **Zero-copy `RowSegView` (`ADRS v2`) and `SearchSegView` (`ADMF`)**: Reopened row checkpoints and search segments read directly out of CRC32C-verified immutable segment buffers with Lean 4 P5 fail-closed bounds checks, keeping only modified delta rows on the managed heap and cutting 100k-doc `VmHWM` by 8.1x from `1,994 MiB` down to `245.8 MiB` (`19.6 MiB` at 10k durable POSIX rows).
4. **Per-thread GC-rooted R1 library handles**: Native profiles expose direct `adm_{open,step,read,close}_r1` handles over the compiler's per-thread 62-slot GC-rooted handle table (`ffi-handle-*`) alongside the serve-loop ABI, with busy-state reentrancy rejection, allocation-free unwind trap poisoning, `alien_lib_thread_detach` busy guards, and global atomic generation isolation.
5. **Fail-closed memory admission, trap drain, and durability modes**: Every open/create reserves memory in two stages against a process budget (`64 MiB` native default, `256 MiB` / 4 slots Web default). On an engine trap or ABI violation, the shell drains in-flight storage operations, flushes unconfirmed appended frames (or delivers a quiescence-fenced `durability-lost` LSN range), closes handles, and releases locks before freeing reservations. Choose `full`, `normal`, or `none` (zero durability-class probes and zero flushes).

---

## 3. Platform Quickstarts

### 3.1 Web (Zero-Dependency ESM + Dedicated Worker + OPFS)

Package directory: `ext/db_mobile/web/` (`package.json`, `index.mjs`, `index.d.ts`, `worker.mjs`, `opfs_adapter.mjs`, `wasm_bridge.mjs`, `admp_codec.mjs`).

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

Package root: `ext/db_mobile/Package.swift` (targets `iOS 17+`, zero dependency on `AlienTouchUIKit`, zero `unsafeFlags`, Swift 6 concurrency clean).

Build the self-contained iOS device + iOS Simulator + macOS `ios/build/AlienDBMobileCore.xcframework` (combining the C11 POSIX core, Objective-C Apple hooks, and compiled `profile_*_native.o` engine) on macOS:

```bash
./ext/db_mobile/ios/build_xcframework.sh --profile search
```

Consume from Swift via the dedicated-pthread actor `AlienDB`:

```swift
import AlienDBMobile

let db = try AlienDB()
let opened = try await db.open(name: "notes_app", requireWritable: true)
let resp = try await db.execRaw(requestBytes)
try await db.shutdown()
```

Storage lives strictly inside the app's private container at `Library/Application Support/AlienDB-Mobile-v1/` with `NSURLIsExcludedFromBackupKey` applied via `ext/db_mobile/core/adm_apple_hooks.m`.

### 3.3 Android (Kotlin + Strict C11 JNI)

Build the 16 KiB ELF page-aligned (`-Wl,-z,max-page-size=16384`, Android 15 SDK 35 compliant) `libaliendb_mobile.so` with Android NDK:

```bash
./ext/db_mobile/android/build_android_so.sh --profile search --api 26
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

Both `AlienDBBridge.swift` and `AlienDB.kt` implement the `touch.bridge.db.v1` invalidation hint contract (Storage Design Section 10). Store IDs are strictly validated as database names (`[A-Za-z0-9_-]{1,64}`), query tags accept `[A-Za-z0-9_.:-]{1,64}` without `..`, and only `(storeId, queryTag, generation)` hints cross the bridge with monotonic coalescing (zero row payloads).

### 3.5 Pure Alien Usage

Inside Alien programs, import `db_mobile.search`, `db_mobile.engine`, `db_mobile.sync`, or `db_mobile.step_full` directly with `--lib-dir lib`:

```lisp
(import db_mobile.search :as srch)
(import db_mobile.search_seg :as sseg)
(import db.types :as dbt)
```

---

## 4. Benchmarks vs SQLite3 WAL + FTS5

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-mobile-search-dark.svg">
    <img src="assets/bench/db-mobile-search-light.svg" alt="AlienDB Mobile vs SQLite3 FTS5 100k matched keystroke search latency" width="390">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-mobile-open-dark.svg">
    <img src="assets/bench/db-mobile-open-light.svg" alt="AlienDB Mobile vs SQLite3 100k load, open-view, and durable WAL OLTP" width="390">
  </picture>
</p>

Three parity-verified harnesses measure AlienDB Mobile against SQLite `3.34.1` WAL + FTS5 on Linux x86-64 (`-O2`):

1. **Search, Bulk Load, and Open Harness** (`bench/db_mobile/run_bench.aln`, `sqlite_fts5_bench.c`, `alien_dbm_bench.aln` -> [`bench/db_mobile/results.json`](../bench/db_mobile/results.json)): identical deterministic xorshift32 Zipf corpus and typed keystroke log, verifying exact matching `match_hash` and `srank_hash` before reporting.
2. **Equal-Work Durable POSIX WAL OLTP & 10k Sync Harness** (`bench/db_mobile/run_w3w4_bench.aln`, `bench_w3_durable.c`, `bench_w4_sync.aln` -> [`bench/db_mobile/results_w3w4.json`](../bench/db_mobile/results_w3w4.json)): runs AlienDB Mobile through the full `adm_db_write_raw` / `adm_db_maintain_checkpoint` + `adm_store_posix.c` WAL `fdatasync` path (`durability=full`) directly against SQLite3 WAL (`synchronous=FULL`, `wal_autocheckpoint=0`), verifying order-sensitive 64-bit FNV-1a parity over every PK, integer value, and body byte.
3. **ADME v1 Authenticated Encryption Harness** (`bench/db_mobile/bench_seal.aln` -> [`bench/db_mobile/results_seal.json`](../bench/db_mobile/results_seal.json)): measures sealed 10k-row `ADMC` sync overhead across 516 rounds, 100x manifest seal/open, 1 MiB `ADMS` segment seal/open, and 64 KiB random-access chunk decryption.

### 4.1 10,000 Records (1,600 Keystrokes, `match_hash=336894652706431684`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`1.50 us / 8.85 us`** vs SQLite3 `60.65 us / 265.23 us` (**40.4x / 30.0x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`2.14 us / 7.19 us`** vs SQLite3 `63.23 us / 129.89 us` (**29.5x / 18.1x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`0.82 us / 1.67 us`** vs SQLite3 `1,494.36 us / 3,041.63 us` (**1,822x / 1,821x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`1.82 us / 33.65 us`**; SQLite3 FTS5 `148.38 us / 8,716.83 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (10k docs)**: AlienDB Mobile **`435.98 ms`** (streaming CSR `search-bulk-load-stream`); SQLite3 WAL+FTS5 `1,055.25 ms`
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`1.91 ms`** (eager full-structure validation `search-seg-open`: `220.00 ms`); SQLite3 isolated-process reopen `18.26 ms`
  - **W6 Peak `VmHWM`**: AlienDB Mobile **`59.0 MiB`** (`60,432 KiB`); SQLite3 `8.2 MiB` (`8,388 KiB`)

### 4.2 100,000 Records (8,000 Keystrokes, `match_hash=589111362385543272`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`4.33 us / 24.72 us`** vs SQLite3 `87.65 us / 242.58 us` (**20.2x / 9.8x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`3.19 us / 41.29 us`** vs SQLite3 `62.09 us / 1,420.98 us` (**19.5x / 34.4x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`1.35 us / 2.57 us`** vs SQLite3 `14,776.70 us / 25,962.24 us` (**10,946x / 10,102x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`11.67 us / 159.33 us`** (`0.16 ms` p99, well under the `4 ms` mobile target); SQLite3 FTS5 `353.05 us / 62,835.06 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (100k docs)**: AlienDB Mobile **`7,011.95 ms`** (streaming CSR); SQLite3 WAL+FTS5 `11,440.17 ms`
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`14.50 ms`** (eager full-structure validation `search-seg-open`: `4,085.99 ms`); SQLite3 isolated-process reopen `1.39 ms`
  - **W6 Peak `VmHWM`**: AlienDB Mobile **`245.8 MiB`** (`251,736 KiB`, **8.1x lower** than `1,994 MiB` via `CompactSeg` CSR + `RowSegView` `ADRS v2`); SQLite3 `8.8 MiB` (`9,040 KiB`)

### 4.3 Equal-Work W3 Durable POSIX WAL OLTP, W4 10k-Row Sync & ADME v1 Encryption

- **W3 Durable POSIX OLTP (`10,000` rows, `durability=full`, `wal_autocheckpoint=0`, exact FNV-1a parity `point_hash=18403657696791169919`, `range_hash=2419480389524059369`, [`results_w3w4.json`](../bench/db_mobile/results_w3w4.json))**:
  - **10k Seed (10x 1k durable batches)**: AlienDB Mobile `227.73 ms` vs SQLite3 `16.07 ms`
  - **Point PK Read (`OP-GET` via serve-loop + ADMQ/ADMR decode vs `SELECT`)**: AlienDB Mobile `26.65 us` p50 (`38,627 ops/s`) vs SQLite3 `1.21 us` p50 (`699,024 ops/s`)
  - **50-Row Range Scan (`OP-QUERY` vs `SELECT BETWEEN`)**: AlienDB Mobile `87.94 us` p50 (`11,087 ops/s`) vs SQLite3 `9.66 us` p50 (`96,695 ops/s`)
  - **Single-Row Durable Commit (`fdatasync`)**: AlienDB Mobile **`0.364 ms` p50 / `0.661 ms` p99 (`2,634 ops/s`)** vs SQLite3 `0.320 ms` p50 / `1.023 ms` p99 (`2,348 ops/s`, **1.55x faster p99** and **1.12x higher throughput**)
  - **1,000-Row Batched Durable Commit (`fdatasync`)**: AlienDB Mobile `6.69 ms` (`149,457 rows/s`) vs SQLite3 `1.26 ms` (`791,125 rows/s`)
  - **Cold Reopen (11,100 rows)**: AlienDB Mobile **`24.32 ms`** (4.5x faster via `RowSegView` `ADRS v2`) vs SQLite3 `0.39 ms`
  - **Peak `VmHWM`**: AlienDB Mobile **`19.6 MiB`** (`20,036 KiB`) vs SQLite3 `4.2 MiB` (`4,284 KiB`)
- **W4 10,000-Row Plaintext `ADMC` Sync Reconciliation (`2,000` shared + `10,000` divergent -> `12,000` exact row-by-row verified convergence)**:
  - **Total Reconciliation Time**: **`77.99 ms`** (**`128,216 diff rows/s`**; `14.06 ms` codec, `63.88 ms` merge)
  - **Wire Traffic**: `516` round trips, `2,031,198 B` total (`203.12 B / diff row`), `50.4 MiB` peak `VmHWM`
- **ADME v1 Authenticated Encryption (`seal` add-on, [`results_seal.json`](../bench/db_mobile/results_seal.json))**:
  - **Sealed 10k-Row `ADMC` Sync (`516` rounds, `2,097,246 B` wire)**: `187.3 ms` total (**`20.1 ms`** AEAD seal/open overhead)
  - **1 MiB `ADMS` Segment Seal / Open**: **`653.2 MB/s`** (`1.6 ms`) seal / **`677.1 MB/s`** (`1.5 ms`) open
  - **64 KiB Random-Access Chunk Open**: **`4,314.7 MB/s`** (`1.5 ms` for 100 chunks)
  - **100x Dual-Slot Manifest Seal/Open**: `32.8 ms`

**Honest scope notes and remaining tradeoffs**:
- On matched keystroke search (W2 Match-Set and Static-Rank), AlienDB Mobile beats SQLite3 FTS5 by **9.8x to 10,946x** using flat unboxed CSR `CompactSeg` postings, advancing binary-search intersections, precomputed `pref12` top-200 lists, and UB-pruned MaxScore BM25.
- On W3 direct C-API OLTP point reads, range scans, and cold reopen of row tables, SQLite3 leads because AlienDB Mobile routes C requests across ADMQ/ADMR framing while keeping immutable `RowSegView` buffers in heap memory rather than OS `mmap` pages.
- Peak `VmHWM` on 100k full-text docs dropped 8.1x from `1,994 MiB` down to `245.8 MiB` via `CompactSeg` CSR + `RowSegView` `ADRS v2` (vs `8.8 MiB` for SQLite's disk page cache); reducing 100k search peak RAM below `50 MiB` awaits OS `mmap`-backed external byte views.

Reproduce all benchmarks and refresh the SVG charts end-to-end with:

```bash
./build/alien-run --lib-dir lib bench/db_mobile/size_report.aln --out-json bench/db_mobile/results_sizes.json
./build/alien-run --lib-dir lib bench/db_mobile/run_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/run_w3w4_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/bench_seal.aln > bench/db_mobile/results_seal.json
./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln
```

---

## 5. Verification Gates and Platform Coverage

All subsystem tests, native/Wasm32 conformance suites, POSIX fault-injection tests, CT-taint audits, sanitizers, and Lean 4 formal proofs are wired into standard `make` targets:

- **Native & Wasm32 Test Suites (`make test-db-mobile`)**: 31 native suites + 23 `wasm32` suites, including:
  - `c_store_conformance_test.c` (`705` S1-S10 checks), `posix_fault_test.c` (`98` fault-injection checks: `ENOSPC`, short writes, `EIO` `fsync` quarantine, corrupt manifest fallback, `fork()`/`SIGKILL` across create/commit/rotate/destroy), and `c_core_integration_test.c` (live `profile_core_native`, `profile_search_native`, `profile_full_native`, full storage-command pump, raw-exec safety guards, concurrent pthread callback quiescence fence, and fail-closed `unsupported-profile` rejection).
  - `web_sdk_runner_test.aln`: 27 live Wasm32 + OPFS SDK test suites covering concurrent close fencing, trap drain, durability-lost, checkpoint/reopen, and two-replica sync convergence.
  - `abi_shell_test.aln`: live Wasm32 (`local/core/search/full`), native serve-loop (`local/core`), native R1 C-ABI trap-poison/detach-busy/cross-thread isolation, Wasm32 EH + reset trap-poisoning, and ACR fail-closed checks.
  - `row_seg_view_test.aln`, `fuzz_r1_test.aln`, `seal_test.aln`, and `seal_native_test.aln`: adversarial bounds/corruption, R1 fuzz/downgrade, and ADME v1 KAT/negative-security suites.
- **Live Target Platform Builds Verified**:
  - **Apple Silicon (macOS 27.0, Xcode 27.1, Swift 6.4, iOS 27.1 SDK, APFS)**: live `701/701` APFS conformance + `35/35` arm64 `profile_core_darwin.o` + `fork`/`SIGKILL` integration, real 3-slice `AlienDBMobileCore.xcframework` build (`ios-arm64`, `ios-arm64-simulator`, `macos-arm64`), iOS Simulator Swift 6.4 typecheck, and live Swift 6.4 consumer executable linking the `.binaryTarget` XCFramework.
  - **Android NDK r27b (`aarch64-linux-android26`)**: real Bionic-linked `libaliendb_mobile.so` compiled with `-Wall -Wextra -Werror -Wpedantic` + `ld.lld --no-undefined`, verified `Align = 0x4000` (16 KiB) across all 4 `PT_LOAD` segments and all 15 exported `Java_com_alien_dbmobile_AlienDBNative_*` JNI symbols.
- **Constant-Time Taint Audits (`alien-ir-verify --ct-check-all`)**: `4/4` checks passing on `lib/db_mobile/seal.aln` and `2/2` on `lib/db_mobile/seal_key_wasm.aln` across Level-A AIR-L and Level-B post-RA MIR (`-O1` and `-O2`).
- **Formal Proofs (`make verify-db-mobile`)**: 31 public / 131 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`).
- **Sanitizers & Repo Gates**: `make test-sanitizers` (`UBSan-trap` + Valgrind 0 leaks), `./build/alien-test --only 0`, `./tools/scripts/check-test-hygiene.aln`, `./tools/scripts/sync-doc-links.aln --check`, `./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln -- --check`.

```bash
make test-db-mobile
make verify-db-mobile
make test-sanitizers
./build/alien-test --only 0
./tools/scripts/check-test-hygiene.aln
./tools/scripts/sync-doc-links.aln --check
```
