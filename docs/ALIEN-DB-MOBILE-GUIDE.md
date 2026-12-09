# AlienDB Mobile User Guide (`db_mobile`)

**AlienDB Mobile** (`lib/db_mobile/`, `ext/db_mobile/`) is a local-first embedded database, instant full-text search, optional local HNSW vector search, and Merkle-tree sync SDK for **iOS**, **Android**, and the **Web**.

Every engine component is written in pure, statically typed Alien (`--caps none --strict-types`), executes against an abstract storage contract with zero ambient I/O, and compiles cleanly to native AArch64/x86-64 libraries and zero-import WebAssembly (`wasm32`). Platform shells (`ext/db_mobile/{core,ios,android,web}/`) supply the thread-confined FFI runner, POSIX and OPFS S1-S10 storage adapters, and memory/trap safety fences.

- Design specifications: [AlienDB Mobile Design](ALIEN-DB-MOBILE-DESIGN.md) and [Storage Adapters Design](ALIEN-DB-MOBILE-STORAGE-DESIGN.md)
- Formal proofs: 27 public / 121 total Lean 4.36.0 theorems (`0 sorry`, `0 sorryAx`) in [`bench/verify/db_mobile/DbMobileProofs.lean`](../bench/verify/db_mobile/DbMobileProofs.lean)

---

## 1. Profiles and Measured Binary Sizes

AlienDB Mobile ships three opt-in compile profiles (`lib/db_mobile/profile_{core,search,full}.aln` for `wasm32`, and `profile_*_native.aln` for native C-ABI static objects). Applications pay only for the features they link:

- **`core`** (`1,025.1 KiB` raw / `373.1 KiB` `gzip -9` on `wasm32 -O1`; `375.1 KiB` `.text+.data` `gzip -9` on `aarch64`):
  - Tables, MVCC snapshots, `ADML` log and crash recovery, AQL queries, live subscriptions, LWW/HLC registers, and Merkle-tree sync (`ADMC` v1).
- **`search`** (`1,223.7 KiB` raw / `442.7 KiB` `gzip -9` on `wasm32 -O1`; `445.0 KiB` `.text+.data` `gzip -9` on `aarch64`):
  - Everything in `core`, plus Unicode normalization, BM25 instant prefix search, `ADMF`/`ADMD` immutable search segments, and the 64 KiB keystroke prefix cache.
- **`full`** (`1,365.7 KiB` raw / `499.4 KiB` `gzip -9` on `wasm32 -O1`; `498.2 KiB` `.text+.data` `gzip -9` on `aarch64`):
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
|  Pure Alien Engine (lib/db_mobile/, 38 modules, --caps none)      |
|  - engine, recover, log, segment, query, live, validate, admit    |
|  - registers, sync, sync_tree, sync_codec, sync_persist           |
|  - search, search_norm, search_seg, search_util, vector           |
|  - step_{codec,state,open,core,search,full}, ffi_{slot,lib,serve} |
+-------------------------------------------------------------------+
```

### Core Guarantees

1. **Zero-ambient-I/O pure engine**: All 38 modules in `lib/db_mobile/` compile with `--strict-types` and perform zero direct syscalls or imports; storage reads, writes, flushes, and directory lifecycle steps are driven explicitly by the host shell.
2. **Crash-safe storage (S1-S10)**: Dual 64 KiB `ADMN` manifest slots with CRC32C, `ADML` append-only framed logs, 6-state edition classification (`EdStable`, `EdUnstable`, `EdDestroying`, `EdUnreadableMeta`, `EdCorrupt`, `EdGarbage`), component-by-component `O_NOFOLLOW` descriptor traversal on POSIX, and exclusive Web Locks + OPFS sync handles on the Web.
3. **Fail-closed memory admission and trap drain**: Every open/create reserves memory in two stages against a process budget (`64 MiB` native default, `256 MiB` / 4 slots Web default). If an engine trap or ABI violation occurs, the shell drains in-flight storage operations, flushes unconfirmed appended log frames (or delivers a typed `durability-lost` LSN range), closes handles, and releases locks before freeing the memory reservation.
4. **Durability modes**: Choose `full` (power-safe where supported, else termination-safe), `normal` (termination-safe), or `none` (in-process ephemeral durability: zero durability-class probes and zero flushes).

---

## 3. Platform Quickstarts

### 3.1 Web (Zero-Dependency ESM + Dedicated Worker + OPFS)

Package directory: `ext/db_mobile/web/` (`package.json`, `index.mjs`, `index.d.ts`, `worker.mjs`, `opfs_adapter.mjs`, `wasm_bridge.mjs`, `admp_codec.mjs`).

Build the zero-import Wasm profile bundles into `ext/db_mobile/web/dist/`:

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

### 3.2 iOS (SwiftPM + XCFramework)

Package root: `ext/db_mobile/Package.swift` (targets `iOS 17+`, zero dependency on `AlienTouchUIKit`, zero `unsafeFlags`).

Build the self-contained iOS device + simulator `AlienDBMobileCore.xcframework` (combining the C11 POSIX core and compiled `profile_*_native.o` engine) on macOS:

```bash
./ext/db_mobile/ios/build_xcframework.sh --profile search
```

Consume from Swift via the custom dedicated-pthread actor `AlienDB`:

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

The benchmark harness (`bench/db_mobile/run_bench.aln`, `bench/db_mobile/sqlite_fts5_bench.c`, `bench/db_mobile/alien_dbm_bench.aln`) generates an identical deterministic xorshift32 Zipf corpus and typed keystroke query workload on both engines and verifies matching aggregate result hashes (`match_hash` and `srank_hash`, non-zero with strict error checking on every query) across every run.

Measured on Linux x86-64 (`-O2`, SQLite `3.34.1` WAL + FTS5 with `unicode61` prefix index, stored in [`bench/db_mobile/results.json`](../bench/db_mobile/results.json)):

### 4.1 10,000 Records (1,600 Keystrokes, `match_hash=336894652706431684`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50)**: **5.22 us** vs SQLite3 `44.43 us` (**8.5x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **3.19 us / 26.59 us** vs SQLite3 `47.36 us / 106.75 us` (**14.8x / 4.0x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **51.81 us / 94.34 us** vs SQLite3 `1,379.61 us / 2,614.21 us` (**26.6x / 27.7x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile `9.56 us / 495.50 us`; SQLite3 FTS5 `112.24 us / 7,619.97 us`
- **Bulk Load and In-Memory Microbenchmarks (not equal-work durable WAL comparisons)**:
  - **W1 Bulk Load (10k docs)**: AlienDB Mobile `1,408.06 ms` (in-memory single-pass `search-bulk-load`); SQLite3 WAL+FTS5 `995.96 ms`
  - **W3 In-Memory HAMT Microbenchmarks (Alien) vs SQLite WAL**: point PK read `0.17 us` (SQLite `1.73 us`), 50-row range `0.64 us` (SQLite `10.53 us`), 1k HAMT updates `0.14 ms` (SQLite durable WAL commit `6.76 ms`)
  - **W5 Decode / Reopen**: Alien in-process `ADMF` binary decode `254.25 ms`; SQLite isolated-process reopen `2.91 ms`

### 4.2 100,000 Records (8,000 Keystrokes, `match_hash=589111362385543272`)

- **Matched Search Arms (identical match-set and static-rank semantics)**:
  - **W2 Match-Set (1-2 cp p50)**: **10.67 us** vs SQLite3 `89.78 us` (**8.4x faster**)
  - **W2 Match-Set (>=3 cp p50 / p99)**: **6.12 us / 536.31 us** vs SQLite3 `64.92 us / 1,868.15 us` (**10.6x / 3.5x faster**)
  - **W2 Static-Rank (1-2 cp p50 / p99)**: **66.98 us / 124.32 us** vs SQLite3 `14,892.70 us / 25,717.81 us` (**222.3x / 206.9x faster**)
- **Product Search Arm (separately ranked per Design Section 12.3; no "faster than" claim)**:
  - **W2 Product BM25 (p50 / p99)**: AlienDB Mobile `56.31 us / 14,010.10 us`; SQLite3 FTS5 `369.64 us / 72,329.26 us`
- **Bulk Load and In-Memory Microbenchmarks (not equal-work durable WAL comparisons)**:
  - **W1 Bulk Load (100k docs)**: AlienDB Mobile `17,819.28 ms` (in-memory single-pass `search-bulk-load`); SQLite3 WAL+FTS5 `10,181.60 ms`
  - **W3 In-Memory HAMT Microbenchmarks (Alien) vs SQLite WAL**: point PK read `0.31 us` (SQLite `2.12 us`), 50-row range `2.59 us` (SQLite `8.67 us`), 1k HAMT updates `0.48 ms` (SQLite durable WAL commit `152.42 ms`)
  - **W5 Decode / Reopen**: Alien in-process `ADMF` binary decode `3,868.79 ms`; SQLite isolated-process reopen `1.48 ms`

**Honest scope notes**:
- On the matched search arms (W2 match-set and static-rank), AlienDB Mobile outperforms SQLite3 FTS5 by **3.5x to 222x** using precomputed `pref12` top-200 static-rank lists, bounded `k`-ceiling range pruning, and rarer-side posting intersection.
- W3 Alien numbers measure direct in-memory HAMT operations rather than full durable WAL transactions; W5 Alien numbers measure in-process `ADMF` segment CRC32C verification + view open rather than an isolated-process reopen.
- SQLite3 WAL + FTS5 currently leads on one-shot bulk ingest (`10.2 s` vs `17.8 s` at 100k docs), peak resident memory during full 100k in-memory segment construction (managed GC heap vs C page cache), and cold-open time.

Reproduce both scales end-to-end with:

```bash
./build/alien-run --lib-dir lib bench/db_mobile/run_bench.aln
```

---

## 5. Verification Gates and Tests

All subsystem tests, native/Wasm32 conformance suites, sanitizers, and Lean 4 formal proofs are wired into standard `make` targets:

```bash
# Run all native and wasm32 AlienDB Mobile test suites (including C11 POSIX conformance,
# live profile_core_native.o + fork/SIGKILL integration, Web ESM/OPFS Wasm32 SDK, and
# iOS/Android packaged consumer smoke checks)
make test-db-mobile

# Verify all 27 public / 121 total Lean 4.36.0 proofs (0 sorry, 0 sorryAx)
make verify-db-mobile

# Run C11 UBSan-trap / Valgrind sanitizer suite (covers ext/db_mobile/core/)
make test-sanitizers

# Check repository size caps, test hygiene, and documentation links
./build/alien-test --only 0
./tools/scripts/check-test-hygiene.aln
./tools/scripts/sync-doc-links.aln --check
```
