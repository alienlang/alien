# AlienDB Mobile User Guide (`db_mobile`)

**AlienDB Mobile** (`lib/db_mobile/`, `ext/db_mobile/`) is a local-first embedded database, instant full-text search, optional local HNSW vector search, and Merkle-tree sync SDK for **iOS**, **Android**, and the **Web**.

Every engine component is written in pure, statically typed Alien (`--caps none --strict-types`), executes against an abstract storage contract with zero ambient I/O, and compiles cleanly to native AArch64/x86-64 libraries and zero-import WebAssembly (`wasm32`). Platform shells (`ext/db_mobile/{core,ios,android,web}/`) supply the thread-confined FFI runner, POSIX and OPFS S1-S10 storage adapters, and memory/trap safety fences.

- Design specifications: [AlienDB Mobile Design](ALIEN-DB-MOBILE-DESIGN.md) and [Storage Adapters Design](ALIEN-DB-MOBILE-STORAGE-DESIGN.md)
- Formal proofs: 27 public / 121 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`) in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean)

---

## 1. Profiles and Measured Binary Sizes

AlienDB Mobile ships four opt-in compile profiles (`lib/db_mobile/profile_{local,core,search,full}.aln` for `wasm32`, and `profile_*_native.aln` for native C-ABI static objects). Applications pay only for the features they link:

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-mobile-sizes-dark.svg">
    <img src="assets/bench/db-mobile-sizes-light.svg" alt="AlienDB Mobile profile binary sizes (Wasm32 vs AArch64 gzip-9 KiB)" width="390">
  </picture>
</p>

- **`local`** (ABI level `0`; `681.2 KiB` raw / **`253.8 KiB` `gzip -9`** on `wasm32 -O1`, `74.7 KiB` smaller than `sql.js`; **`267.0 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Local-only embedded database: tables, MVCC snapshots, `ADML` log and crash recovery, AQL queries, live subscriptions, and handle shell. Rejects synced schemas, `ADRG` segments, sync opcodes, search, and vector ops with `unsupported-profile`.
- **`core`** (ABI level `1`; `991.5 KiB` raw / **`361.9 KiB` `gzip -9`** on `wasm32 -O1`; **`364.6 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `local`, plus LWW/HLC registers and local-first Merkle-tree sync (`ADMC` v1).
  - Live linked native binaries measured: **`454.3 KiB` `gzip -9`** stripped Apple Silicon app-binary delta (`AlienDBMobileCore.xcframework`), **`453.2 KiB` `gzip -9`** stripped Android NDK r27b 16 KiB-aligned `libaliendb_mobile.so` (`arm64-v8a`, `1,685,024 B` stripped raw).
- **`search`** (ABI level `2`; `1,292.3 KiB` raw / **`468.4 KiB` `gzip -9`** on `wasm32 -O1`; **`470.7 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `core`, plus Unicode normalization, unboxed CSR `CompactSeg` BM25 instant prefix search, zero-copy `ADMF`/`ADMD` segments, and the 64 KiB keystroke prefix cache.
- **`full`** (ABI level `3`; `1,433.3 KiB` raw / **`525.4 KiB` `gzip -9`** on `wasm32 -O1`; **`524.5 KiB`** `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `search`, plus the local HNSW vector index sidecar (`db_mobile.vector`) and Reciprocal Rank Fusion (RRF) hybrid search.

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
|  - Dedicated DB thread or Web Worker                              |
|  - Memory & slot admission (Stage 1 + Stage 2)                    |
|  - Section 9 trap drain & durability-lost reporting               |
|  - S1-S10 storage adapter (POSIX flock/fsync or OPFS sync handle) |
+---------------------------------+---------------------------------+
                                  | 24-byte LE serve queue (native)
                                  | fixed 16+4 MiB buffers (wasm32)
                                  v
+-------------------------------------------------------------------+
|  Pure Alien Engine (lib/db_mobile/, 42 modules, --caps none)      |
|  - engine, recover, log, segment, query, live, validate, admit    |
|  - registers, sync, sync_tree, sync_codec, sync_persist           |
|  - search, search_norm, search_seg, search_util, search_view      |
|  - vector, step_{codec,state,open,local,core,search,full}         |
|  - ffi_{slot,lib,serve_native}, profile_{local,core,search,full}  |
+-------------------------------------------------------------------+
```

### Core Guarantees

1. **Zero-ambient-I/O pure engine**: All 42 modules in `lib/db_mobile/` compile with `--strict-types` and perform zero direct syscalls or host imports (except the thin `!ffi` boundary modules); storage reads, writes, flushes, and directory lifecycle steps are driven explicitly by the host shell.
2. **Crash-safe storage (S1-S10)**: Dual 64 KiB `ADMN` manifest slots with CRC32C, `ADML` append-only framed logs, 6-state edition classification (`EdStable`, `EdUnstable`, `EdDestroying`, `EdUnreadableMeta`, `EdCorrupt`, `EdGarbage`), component-by-component `O_NOFOLLOW` descriptor traversal below the trusted OS app container on POSIX, and exclusive Web Locks + OPFS sync handles on the Web.
3. **Fail-closed memory admission and trap drain**: Every open/create reserves memory in two stages against a process budget (`64 MiB` native default, `256 MiB` / 4 slots Web default). If an engine trap or ABI violation occurs, the shell drains in-flight storage operations, flushes unconfirmed appended log frames (or delivers a typed `durability-lost` LSN range), closes handles, and releases locks before freeing the memory reservation.
4. **Durability modes**: Choose `full` (power-safe where supported, else termination-safe), `normal` (termination-safe), or `none` (in-process ephemeral durability: zero durability-class probes and zero flushes).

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

Two parity-verified harnesses measure AlienDB Mobile against SQLite `3.34.1` WAL + FTS5 on Linux x86-64 (`-O2`):

1. **Search, Bulk Load, and Open Harness** (`bench/db_mobile/run_bench.aln`, `sqlite_fts5_bench.c`, `alien_dbm_bench.aln` -> [`bench/db_mobile/results.json`](../bench/db_mobile/results.json)): identical deterministic xorshift32 Zipf corpus and typed keystroke log, verifying exact matching `match_hash` and `srank_hash` before reporting.
2. **Equal-Work Durable POSIX WAL OLTP & 10k Sync Harness** (`bench/db_mobile/run_w3w4_bench.aln`, `bench_w3_durable.c`, `bench_w4_sync.aln` -> [`bench/db_mobile/results_w3w4.json`](../bench/db_mobile/results_w3w4.json)): runs AlienDB Mobile through the full `adm_db_exec_raw` + `adm_store_posix.c` WAL `fdatasync` path (`durability=full`) directly against SQLite3 WAL (`synchronous=FULL`, `wal_autocheckpoint=0`), verifying order-sensitive 64-bit FNV-1a parity over every PK, integer value, and body byte.

### 4.1 10,000 Records (1,600 Keystrokes, `match_hash=336894652706431684`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`1.63 us / 8.96 us`** vs SQLite3 `45.94 us / 218.42 us` (**28.2x / 24.4x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`1.79 us / 8.93 us`** vs SQLite3 `48.71 us / 122.15 us` (**27.2x / 13.7x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`0.90 us / 1.87 us`** vs SQLite3 `1,356.51 us / 3,135.74 us` (**1,507x / 1,677x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile `1.73 us / 27.94 us`; SQLite3 FTS5 `120.04 us / 7,620.11 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (10k docs)**: AlienDB Mobile `733.61 ms` (in-memory CSR `search-bulk-load`); SQLite3 WAL+FTS5 `18,014.90 ms`
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query `1.89 ms` (eager full-structure validation `search-seg-open`: `341.87 ms`); SQLite3 isolated-process reopen `198.33 ms`
  - **W6 Peak `VmHWM`**: AlienDB Mobile `75.0 MiB` (`76,800 KiB`); SQLite3 `8.2 MiB` (`8,432 KiB`)

### 4.2 100,000 Records (8,000 Keystrokes, `match_hash=589111362385543272`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50 / p99)**: **`2.52 us / 20.06 us`** vs SQLite3 `103.23 us / 289.73 us` (**41.0x / 14.4x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **`1.79 us / 35.63 us`** vs SQLite3 `75.76 us / 10,206.36 us` (**42.3x / 286.5x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **`0.76 us / 1.31 us`** vs SQLite3 `15,114.74 us / 32,221.97 us` (**19,888x / 24,597x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile **`9.38 us / 116.91 us`** (`0.12 ms` p99, well under the `4 ms` mobile target); SQLite3 FTS5 `434.60 us / 80,009.04 us`
- **Bulk Load, Open View, and Peak Memory**:
  - **W1 Bulk Load (100k docs)**: AlienDB Mobile `3,295.65 ms` (in-memory CSR `search-bulk-load`); SQLite3 WAL+FTS5 `75,404.97 ms`
  - **W5 Open**: Alien zero-copy CRC32C `search-seg-open-view` + first query **`14.20 ms`** (eager full-structure validation `search-seg-open`: `4,658.70 ms`); SQLite3 isolated-process reopen `137.22 ms`
  - **W6 Peak `VmHWM`**: AlienDB Mobile `490.7 MiB` (`502,460 KiB`, down from `1,948 MiB` prior to `CompactSeg` CSR); SQLite3 `8.9 MiB` (`9,088 KiB`)

### 4.3 Equal-Work W3 Durable POSIX WAL OLTP & W4 10k-Row Sync (`results_w3w4.json`)

- **W3 Durable POSIX OLTP (`10,000` rows, `durability=full`, `wal_autocheckpoint=0`, exact FNV-1a parity `point_hash=18403657696791169919`, `range_hash=2419480389524059369`)**:
  - **10k Seed (10x 1k durable batches)**: AlienDB Mobile `334.10 ms` vs SQLite3 `1,069.62 ms`
  - **Point PK Read (`OP-GET` via serve-loop + ADMQ/ADMR decode vs `SELECT`)**: AlienDB Mobile `28.09 us` p50 (`35,658 ops/s`) vs SQLite3 `2.08 us` p50 (`408,722 ops/s`)
  - **50-Row Range Scan (`OP-QUERY` vs `SELECT BETWEEN`)**: AlienDB Mobile `80.81 us` p50 (`11,965 ops/s`) vs SQLite3 `16.22 us` p50 (`58,574 ops/s`)
  - **Single-Row Durable Commit (`fdatasync`)**: AlienDB Mobile `3.85 ms` p50 vs SQLite3 `1.27 ms` p50
  - **1,000-Row Batched Durable Commit (`fdatasync`)**: AlienDB Mobile `8.50 ms` (`117,649 rows/s`) vs SQLite3 `1.93 ms` (`518,309 rows/s`)
  - **Cold Reopen (11,100 rows)**: AlienDB Mobile `109.73 ms` vs SQLite3 `0.56 ms`
  - **Peak `VmHWM`**: AlienDB Mobile **`18.7 MiB`** (`19,168 KiB`) vs SQLite3 `4.1 MiB` (`4,248 KiB`)
- **W4 10,000-Row Plaintext `ADMC` Sync Reconciliation (`2,000` shared + `10,000` divergent -> `12,000` exact row-by-row verified convergence)**:
  - **Total Reconciliation Time**: **`110.59 ms`** (**`90,423 diff rows/s`**; `13.35 ms` codec, `97.18 ms` merge)
  - **Wire Traffic**: `516` round trips, `2,031,198 B` total (`203.12 B / diff row`), `50.4 MiB` peak `VmHWM`

**Honest scope notes and remaining tradeoffs**:
- On matched keystroke search (W2 Match-Set and Static-Rank), AlienDB Mobile beats SQLite3 FTS5 by **14.4x to 24,597x** using flat unboxed CSR `CompactSeg` postings, advancing binary-search intersections, precomputed `pref12` top-200 lists, and UB-pruned MaxScore BM25.
- On W3 direct C-API OLTP point reads, range scans, and cold reopen of row tables, SQLite3 leads because AlienDB Mobile currently routes every native request across the serve-loop thread queue + ADMQ/ADMR framing (pending native library handles R1) and replays full row tables into the managed heap (pending segment-backed mmap paging R2).
- Peak `VmHWM` on 100k full-text docs dropped 4x to `490.7 MiB` via `CompactSeg` CSR (vs `8.9 MiB` for SQLite's disk page cache); reducing 100k search peak RAM below `50 MiB` awaits segment-backed mmap paging (R2).
- Encryption at rest (`seal` add-on, Design Section 10) is intentionally deferred to Gate G-CRYPTO; no encryption claims are made today.

Reproduce all benchmarks and refresh the SVG charts end-to-end with:

```bash
./build/alien-run --lib-dir lib bench/db_mobile/size_report.aln --out-json bench/db_mobile/results_sizes.json
./build/alien-run --lib-dir lib bench/db_mobile/run_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/run_w3w4_bench.aln
./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln
```

---

## 5. Verification Gates and Platform Coverage

All subsystem tests, native/Wasm32 conformance suites, POSIX fault-injection tests, sanitizers, and Lean 4 formal proofs are wired into standard `make` targets:

- **Native & Wasm32 Test Suites (`make test-db-mobile`)**: 27 native suites + 21 `wasm32` suites, including:
  - `c_store_conformance_test.c` (`701+` S1-S10 checks), `posix_fault_test.c` (`98` fault-injection checks: `ENOSPC`, short writes, `EIO` `fsync` quarantine, corrupt manifest fallback, `fork()`/`SIGKILL` across create/commit/rotate/destroy), and `c_core_integration_test.c` (live `profile_core_native`, `profile_search_native`, `profile_full_native`, plus `profile_core` fail-closed `unsupported-profile` rejection).
  - `web_sdk_runner_test.aln`: 22 live Wasm32 + OPFS SDK test suites verified on both **Node (V8)** and **Bun (JavaScriptCore)**.
  - `abi_shell_test.aln`: live Wasm32 (`local/core/search/full`) + native serve-loop (`local/core`) ABI shells.
- **Live Target Platform Builds Verified**:
  - **Apple Silicon (macOS 27.0, Xcode 27.1, Swift 6.4, iOS 27.1 SDK, APFS)**: live `701/701` APFS conformance + `35/35` arm64 `profile_core_darwin.o` + `fork`/`SIGKILL` integration, real 3-slice `AlienDBMobileCore.xcframework` build (`ios-arm64`, `ios-arm64-simulator`, `macos-arm64`), iOS Simulator Swift 6.4 typecheck, and live Swift 6.4 consumer executable linking the `.binaryTarget` XCFramework.
  - **Android NDK r27b (`aarch64-linux-android26`)**: real Bionic-linked `libaliendb_mobile.so` compiled with `-Wall -Wextra -Werror -Wpedantic` + `ld.lld --no-undefined`, verified `Align = 0x4000` (16 KiB) across all 4 `PT_LOAD` segments and all 15 exported `Java_com_alien_dbmobile_AlienDBNative_*` JNI symbols.
- **Formal Proofs (`make verify-db-mobile`)**: 27 public / 121 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`).
- **Sanitizers & Repo Gates**: `make test-sanitizers` (`UBSan-trap` + Valgrind 0 leaks), `./build/alien-test --only 0`, `./tools/scripts/check-test-hygiene.aln`, `./tools/scripts/sync-doc-links.aln --check`, `./build/alien-run --lib-dir lib bench/db_mobile/gen_svgs.aln -- --check`.

```bash
make test-db-mobile
make verify-db-mobile
make test-sanitizers
./build/alien-test --only 0
./tools/scripts/check-test-hygiene.aln
./tools/scripts/sync-doc-links.aln --check
```
