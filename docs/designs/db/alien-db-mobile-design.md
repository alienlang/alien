<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../assets/alien-db-icon.svg">
    <img src="../../assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# AlienDB Mobile: Local-First Database and Instant Search SDK (Design)

- **Status**: approved (v33, maintainer-after-escalation per [`docs/design-review.md`](../../design-review.md)); gate G-ADAPTER is closed ([`docs/designs/db/alien-db-mobile-storage-design.md`](alien-db-mobile-storage-design.md), approved v12).
- **Amendments (approved by the maintainer after approval of v33)**: (1) the `ADML` trailing CRC rule of section 6.5, corrected during the Wave 1 code review of `lib/db_mobile/log.aln`; (2) the six storage-adapter alignments approved on 2026-12-08 (sections 6.6, 6.8, 6.10 and 12.4) plus the manifest-slot header layout and evidence-free `none` clarifications from [`docs/designs/db/alien-db-mobile-storage-design.md`](alien-db-mobile-storage-design.md).
- **Review decision (rescope, approved by the maintainer after round 28)**: the platform storage adapters (POSIX and OPFS file protocols: creation and storage roots, no-clobber publication, locks, deletion, quotas, backup exclusion, memory caps) moved to a separate storage-adapter design with its own three-way review before Wave 2 (gate G-ADAPTER, section 15.2). This document specifies the pure Wave 1 engine against the abstract storage contract of section 6.10 and the barrier requirements stated there.
- **Scope**: new `lib/db_mobile/`, `ext/db_mobile/`, `tests/db_mobile/`, `bench/db_mobile/`, `bench/verify/db_mobile/` and this document.
- **Reuses (read-only)**: [`lib/db/`](../../../lib/db/) modules (`db.types`, `db.store`, `db.aql` operators, `db.vector`), the frame rules of [`lib/db/embed_wasm_wal.aln`](../../../lib/db/embed_wasm_wal.aln), and the `ADBE` v1 format of [`lib/db/backup_enc.aln`](../../../lib/db/backup_enc.aln) if the cryptography owners approve a composition (section 10).
- **Oracles and design references only**: `db.fts`, [`lib/crdt.aln`](../../../lib/crdt.aln), [`lib/crdt_rga.aln`](../../../lib/crdt_rga.aln) and [`lib/touch/offline_sync.aln`](../../../lib/touch/offline_sync.aln). The CRDT modules' identifier widths (24-bit replicas, 36-bit counters) do not fit this design (section 3.4).
- **Owner decisions this design depends on** (each has a go/no-go gate and a named fallback in section 15.2):
  - Runtime owners: library handles (R1, section 5.3) and external byte views (R2, section 6.13).
  - Cryptography owners: everything in section 10.
  - AlienDB owners: an HNSW snapshot codec and in-place insert path (section 8.4) and a row-source interface for `db.aql` access paths (section 6.13).
- **Not touched without the owners**: `lib/db/`, `lib/touch/`, `lib/crdt*`, `src/`, `lib/crypto*`.

## Contents

1. Summary
2. Goals and Non-Goals
3. Baseline: What Exists Today (Measured)
4. Architecture Overview
5. Embedding: Keeping State Across the C ABI and Wasm
6. Engine and Storage
7. Instant Search (Search-as-You-Type)
8. Vector Search (Opt-In, Local Only)
9. Local-First Sync
10. Encryption (Requirements and Questions for the Cryptography Owners)
11. Size Plan
12. Performance Targets and Benchmark Methodology
13. Verification and Testing
14. Module Plan and Repository Layout
15. Delivery Plan, Owner Gates and Fallbacks
16. Risks
17. Open Questions
18. Appendix: Reproducing the Baseline Measurements

---

## 1. Summary

AlienDB Mobile will be one embedded database SDK for iOS, Android and the Web: typed tables with transactions, instant full-text search over 100,000+ records, opt-in local vector search, and local-first sync that converges without a central server. It will be built on AlienDB's pure (`--caps none`) modules and ship as an iOS XCFramework (static library), an Android `.so`, and a `wasm32` module.

The design makes five decisions:

- **A pure engine core with thin platform shells.** The database is one pure state machine, `step : (EngineState, Request) -> (EngineState, Response)`. Platform code (C, Swift, Kotlin, TypeScript) moves bytes in bounded chunks, persists files, supplies time and randomness, and schedules work. Replaying a request log reproduces the same state bit for bit.
- **Commits are staged, persisted, then published.** Each transaction is one log frame. Readers, live queries and sync peers only see commits after the persistence step the durability mode requires (section 6.4), and what survives an OS crash or power loss depends on the database's durability class, recorded at creation (section 6.10, S8). An I/O failure poisons the handle; recovery decides.
- **State lives behind thread-confined library handles.** Natively, an `export-c` function in a `--lib` library cannot keep an Alien heap value alive between calls today; on `wasm32`, the runtime's single GC-rooted FFI state slot can (section 3.3). The design asks the runtime owners for library handles (section 5.3); the Web build can start on the state slot, and without handles native platforms use a serve-loop contingency.
- **Immutable segments plus a small mutable delta.** Checkpoints persist rows, sync registers, search indexes and vectors as immutable segments at one durable cut, plus logs of later commits. Search segments are read in place with the pure `bytes-*-at` readers, so opening a database does not rebuild the search index.
- **Sync by last-writer-wins registers with hybrid logical clocks, reconciled state against state.** A requester compares a responder's per-table fingerprint trees (Merkle-style: row counts and XORs of row digests over key ranges) with its own and exchanges only the rows that differ, in both directions. Because the merge is a join, convergence needs no version vectors, no unique replica identities and no durable-only export: a crash recovery, or a copy made outside the SDK, can make replicas differ for a while, but once writes pause they converge again under the conditions of section 9.7. Convergence is to be proved in Lean 4 under a stated fingerprint-collision assumption (section 13.4).

The 150 KiB size target is **not** met by packaging today's modules: a measured reference closure of the reused modules (which also reaches `db.fts` and `crdt` code the shipping engine does not plan to link) is 219.0 KiB gzip on `wasm32`, before any engine, API or search-as-you-type code (section 3.1); it shows the scale of the problem, not the shipping closure's size. Section 11 shows where the bytes go (53% to 82% are runtime routines reached through generic code paths), sets primary and fallback budgets, and fixes a measured decision point before any size claim is made.

## 2. Goals and Non-Goals

### Goals

- **G1 Platforms**:
  - iOS 17+ (arm64 devices and Apple Silicon simulators).
  - Android API 26+ (arm64-v8a, 16 KiB page-size compatible).
  - The Web (`wasm32` in a dedicated Worker, in browsers that provide OPFS `FileSystemSyncAccessHandle`), which does not depend on R1 (section 5.2).
- **G2 Features**:
  - Typed tables, `i64` primary keys, secondary indexes, single-writer transactions with snapshot reads, and AlienQL (AQL) queries built from `db.aql` operators (section 6.2).
  - Instant search: BM25 ranking with search-as-you-type prefix matching over 100,000+ records.
  - Opt-in local HNSW vector search with filters and hybrid ranking.
  - Local-first sync, peer-to-peer or through a relay or trusted server, over any transport the app provides.
  - Live queries that report when a publication may have changed their result.
  - Opt-in encryption, only in a composition the cryptography owners approve.
- **G3 Size**: per-profile budgets with a measured decision point (section 11); the primary target for the `full` profile is **150 KiB** gzip.
- **G4 Performance**: be first against SQLite (FTS5), GRDB, Room and Realm on matched workloads, or report the measured gap and keep optimizing (section 12).
- **G5 Correctness**: deterministic replay, no loss of guaranteed commits under the declared crash models, recovery to a legal prefix of whole transactions, fail-closed decoders, convergence proofs with stated hypotheses, and an oracle for every optimized path (section 13).
- **G6 Open source**: general-purpose code; every benchmark rival is open source.

### Non-Goals

- **No SQL execution.** AlienDB executes AQL only; mobile profiles do not include `db.sql_render`.
- **No new cryptography** (section 10).
- **No sync server, transport or authentication** in this SDK, and no Byzantine fault tolerance: replicas in one sync group trust each other (section 9.1).
- **No partial replication**: every replica of a sync group must have capacity for the whole replicated dataset (section 6.11).
- **No replicated vectors**: vector columns are local to each replica (section 8.1).
- **No concurrent opens** of one database: the storage adapter grants one handle at a time (section 6.10, S5), and a second open fails with `locked`. Copies made outside the SDK are unsupported (section 9.3).
- **No cross-thread use of one handle** (section 5.3).
- **No joins and no generic plan interpreter (`aql-run`)** in mobile query requests in v1 (section 6.2).
- **No IndexedDB storage backend** in v1: browsers without OPFS sync access handles are unsupported.
- **Web feature floor**: the Web artifact is built with `--wasm-no-eh` (Alien errors then trap through `unreachable` and the shell's trap recovery; [multi-target guide](../../multi-target.md)) but keeps the compiler's tail calls, which reused code needs for constant stack (`hnsw-build-batch` advances through a mutually recursive cycle). In a Node 24 probe that builds an index from `n` copies of one 128-lane vector (section 18), which exercises that call path but not a representative shard's memory:
  - built with `--wasm-no-tail-call`, the build overflowed the host stack at 80 vectors;
  - built with the default flags, it completed 1,000 vectors;
  - built with the shipped flags (`--wasm-no-eh`, tail calls kept), it completed 3,000 vectors.

  It uses SIMD128 only if Wave 0 shows every supported browser has it. Supported browsers are those with Wasm tail calls, OPFS sync access handles, Web Locks and the module's remaining features (at the time of writing, current Chrome, Edge and Firefox, and Safari 18.2 or later); the Worker checks all of them before creating or opening storage and reports `unsupported-platform` otherwise. The shipped artifact, with these flags, is what the size report measures and what the platform tests run in the minimum supported browser configurations, including a vector shard build at the shard limit (promotion, rebuild and reopen). If that gate fails, the Web `full` profile is deferred: the Web ships `core` and `search` only, with no vector columns, until shard construction is stack-safe there, and the release notes say so.
- **No collaborative text editing (RGA), stemming or stopwords** in this release plan (sections 7.2, 9.12).
- **No full Unicode text segmentation in v1** (section 7.2).

## 3. Baseline: What Exists Today (Measured)

All numbers in this section were measured on one Linux x86-64 build host with the compiler built from repository commit `69b03b567` (`build/alien-compiler` SHA-256 prefix `1eb599728fe7df18`), compressed with GNU `gzip -9 -n` (GNU gzip 1.12; other deflate implementations give slightly different sizes). Section 18 lists every probe and command.

- `wasm32` sizes are whole `--wasm-strip` release modules.
- arm64 sizes are the gzip of the concatenated `.text` and `.data` sections of an Android `--lib` object, extracted with GNU `objcopy -O binary --only-section`. This is a proxy for what a linked app carries; the linked `.so` and the iOS app-binary delta are measured from Wave 2 on (section 11.4), and iOS objects are not part of this baseline.

### 3.1 Sizes of the reusable modules

Each probe is a `--lib` module whose scalar exports make the listed functions reachable. The combined `full` probe is a **reuse proxy**: it reaches the reused modules, not the shipping engine's code paths.

- Runtime floor (one export returning a constant):
  - `wasm32`: **30.3 KiB**
  - arm64: **24.0 KiB**
- `db.store` (create a table, put rows, get a row):
  - `wasm32`: **78.3 KiB**
  - arm64: **78.6 KiB**
- `db.store` + `db.aql` through `aql-run` (which reaches every plan kind, joins included):
  - `wasm32`: **117.0 KiB**
  - arm64: **106.2 KiB**
- `db.store` + `db.embed_wasm_wal` (init, append, replay, checkpoint):
  - `wasm32`: **159.3 KiB**
  - arm64: **141.2 KiB**
- `db.fts` (build, add a document, prefix search):
  - `wasm32`: **98.7 KiB**
  - arm64: **94.0 KiB**
- `db.vector` (HNSW insert and search):
  - `wasm32`: **73.2 KiB**
  - arm64: **73.8 KiB**
- `db.backup_enc` (seal and open; `backup-enc-open` dispatches on the suite, so both suites are reachable):
  - `wasm32`: **102.3 KiB**
  - arm64: **89.8 KiB**
- `crdt` LWW map + `crdt_rga` + `crdt_wire`:
  - `wasm32`: **113.8 KiB**
  - arm64: **103.0 KiB**
- `full` reuse proxy, a reference closure that also reaches `db.fts` and `crdt` code the shipping engine does not plan to link (`db.store` + `db.embed_wasm_wal` + `db.fts` + `db.vector` + `crdt` LWW; exact source in section 18):
  - `wasm32`: **219.0 KiB**
  - arm64: **193.4 KiB**
- Existing profiles, measured with the same compiler and recipe (section 18):
  - `embed_lite_wasm`, `wasm32`: **84.2 KiB** (86,271 bytes)
  - `embed_wasm`, `wasm32`: **167.6 KiB** (171,626 bytes)
  - `embed_lite_c`, arm64 `.text` + `.data`: **152.2 KiB**
- A recorded reference, not remeasured here: `embed_lite_c` as a whole arm64 Darwin object file, relocations and symbols included, is **190.8 KiB** in [`bench/db/results_lite_sizes_w12.json`](../../../bench/db/results_lite_sizes_w12.json) (produced by [`bench/db/bench_lite_sizes_w12.aln`](../../../bench/db/bench_lite_sizes_w12.aln) with its own flags, at an earlier commit), shown only for orientation.
- The same file records 171,629 bytes for `embed_wasm` from its earlier build, 3 bytes more than the measurement above.

Dead-code elimination works across modules: importing `crdt_rga` without calling it adds 262 bytes, so sizes track reachable code.

### 3.2 Where the bytes go

Building the probes with the `wasm32` `name` section and attributing code-section bytes (uncompressed) per function:

- `db.store` probe: **135,880 of 165,440** code bytes (82%) are runtime routines.
- `db.store` + `db.embed_wasm_wal` probe: **221,421 of 339,666** code bytes (65%) are runtime routines.
- `full` reuse proxy: **253,062 of 478,915** code bytes (53%) are runtime routines.
- The largest library contributions to the `full` proxy:
  - `db.fts`: 57,896 bytes
  - `db.vector`: 35,718 bytes
  - `db.store`: 32,971 bytes
  - `db.embed_wasm_wal`: 30,626 bytes
- The largest runtime routines reached include bignum division (`rt_divmod_big`), floating-point parsing and printing (`rt_f64_parse_*`, `rt_ryu_emit_digits`), generic structural equality and hashing (`rt_w1d_eq_rec`, `rt_w1d_hash_d`), and the collector. Generic paths reach them (for example converting arbitrary values to strings in error messages, or `int` arithmetic that can promote to a bignum), not database logic.

### 3.3 State across the C ABI today

- `--lib` builds reject mutable `defvar` globals on every target ([`src/xa_ffi_abi.aln`](../../../src/xa_ffi_abi.aln)); the C ABI passes only scalars, raw `c-ptr` addresses the GC never traces, and inbound `c-str` ([Multi-Target Guide](../../multi-target.md)).
- Each calling OS thread gets its own thread context with a private nursery and old generation ([Multi-Target Design](../compiler/multi-target-design.md)); an object allocated on one thread must never be reached from another.
- The runtime has one GC-rooted FFI state slot per instance, read and written by the `!ffi` builtins `ffi-state-get` and `ffi-state-set`, restricted to the runtime's main thread, and documented in the runtime source to survive collections and `alien_wasm_reset` ([`src/xa_air_rt_pal_ffi.aln`](../../../src/xa_air_rt_pal_ffi.aln)); [`examples/alien_os/os_wasm_live.aln`](../../../examples/alien_os/os_wasm_live.aln) keeps its kernel state there. Probes with the baseline compiler show where it works:
  - in a `wasm32` `--lib` module under Node, one export stored a value and a later export read it back;
  - in an x86-64 Linux `--lib` object linked into a C host, every call trapped with `ffi-state-get/set requires main thread`, on the process's main thread as well as on other threads, because every thread that calls into a native library attaches as a non-main thread.
- Existing embeddings work around this in ways that do not scale to a database:
  - [`embed_reactive_core`](../../../lib/db/embed_reactive_core.aln) keeps state in a native buffer outside the GC heap (32 tables of at most 256 `i64` rows).
  - [`examples/db/offline_wasm_app.aln`](../../../examples/db/offline_wasm_app.aln) keeps no state between calls: its replay and checkpoint calls take the whole log back from the host as hex; byte results (init, put, delete and checkpoint) come back in 7-byte chunks, one per call, and each replay call answers one scalar query (such as the last LSN or a row count).

### 3.4 Facts about the reused code that shape the design

- `db.store` `db-snap-put` checks row arity and finite floats, replaces an existing primary key, and does not check column types, nullability or the `ColDef` `check-ast` string; `IndexDef` has no uniqueness flag ([`lib/db/store.aln`](../../../lib/db/store.aln), [`lib/db/types.aln`](../../../lib/db/types.aln)). The mobile engine validates rows, detects insert conflicts and enforces uniqueness itself (section 6.1).
- `db.aql` ([`lib/db/aql.aln`](../../../lib/db/aql.aln)): its access paths (`aql-pk`, `aql-pk-range`, `aql-idx-eq`, `aql-idx-range`, `aql-scan`) take a concrete `DbSnap`; `aql-pk` returns one optional row and the others materialize lists; `aql-pk-range` and `aql-idx-range` take a row limit, `aql-idx-eq` and `aql-scan` do not; `aql-where` scans the whole table. Its row-list operators (`aql-filter`, `aql-order-by`, `aql-limit`, `aql-top-k`, `aql-project`, aggregates) take row lists, not snapshots. `aql-run` dispatches over every plan kind.
- `db.fts` prefix search scans every term of the base dictionary (`scan-prefix-base`), folds case with ASCII-only `bytes-ascii-downcase`, and stores one combined term frequency per posting ([`lib/db/fts.aln`](../../../lib/db/fts.aln)).
- `db.vector` ([`lib/db/vector.aln`](../../../lib/db/vector.aln)):
  - `vec-index-encode` / `vec-index-decode` persist `FlatVecIndex` only; there is no codec for `HnswIndex`.
  - `HnswIndex` exports its vector slab and adjacency graph (`hnsw-flat`, `hnsw-graph`, `hnsw-with-slabs`, `hnsw-with-flat`) and slot and deletion queries (`hnsw-slot-count`, `hnsw-deleted-count`, `hnsw-deleted-p`), but not its levels, upper-layer offsets, entry point, maximum level, norms, PRNG state or raw deletion slab, so a complete snapshot cannot be written from outside the module.
  - `hnsw-insert` is persistent: it builds a new slab and a new graph array on every insert, so each insert costs time and transient memory proportional to the whole index; `hnsw-delete` copies the deletion slab, and `flat-vec-insert` copies the `FlatVecIndex` slab. `hnsw-build-batch` builds an index from a vector of vectors at once: it first concatenates per-row byte strings into the slab, then builds the query forms and the graph, so the objects reachable at once differ by phase, and its peak heap (including garbage not yet collected) is what section 8.2 charges.
  - For L2 indexes, augmented slab rows carry the squared norm narrowed to `f32` (inner-product and cosine indexes store zero there, `lib/db/vector.aln`), so a finite input lane can still overflow it (for example a lane of `1e30`).
  - The slab is one `f32-vec` built with `bytes-to-f32-vec`, which caps it at 16,777,216 lanes including row padding and capacity growth. The cosine metric stores normalized lanes.
  - `DbVal` has no vector member, so vectors are not row values.
- [`lib/db/vector_quant.aln`](../../../lib/db/vector_quant.aln) implements BQ1 and PQ8; the 8-bit scalar quantizer is `IvfSq8Index` in `db.vector`, which also keeps the `f32` rows.
- `crdt` limits replica ids to `2^24 - 1` and counters and timestamps to `2^36 - 1` ([`lib/crdt.aln`](../../../lib/crdt.aln)), below today's Unix time in milliseconds; `crdt_rga` packs ids the same way. (`touch.offline_sync` uses ordinary `i64` cursors and is not affected.)
- `db.embed_wasm_wal` (`ADBW` v2 / v3) supports put, delete and batch frames over a caller-supplied schema template, a 16 MiB budget, and no migration or sync opcodes. Its frame layout (length, opcode, LSN, header CRC32C, payload, trailing CRC32C; consecutive LSNs) is reused; its format is not. Its trailing CRC also covers the stored header CRC, and a CRC continued over its own stored value reaches a fixed residue, so that trailer does not bind the header fields; `ADML` computes its trailer differently (section 6.5).
- `wasm32` linear memory is capped at 256 MiB (4,096 pages, [`src/xa_be_wasm.aln`](../../../src/xa_be_wasm.aln)); hosts allocate exchange buffers in the non-moving FFI arena through the `alien_wasm_alloc` / `alien_wasm_free` exports, which Alien code cannot call.

## 4. Architecture Overview

```
 App code (Swift / Kotlin / TypeScript)
   |  typed async API: open, write, query, search, observe, sync
   v
 Platform shell (ext/db_mobile/{ios,android,web}, C glue in ext/db_mobile/core)
   - owns the DB thread (iOS, Android) or dedicated Worker (Web)
   - file I/O and durable flushes, CSPRNG bytes, wall clock, keys
   |  bounded request chunks in, bounded response chunks out (ADMQ / ADMR)
   v
 Embedding shell (lib/db_mobile/ffi_lib.aln, the only !ffi module)
   - library handle -> EngineState; take, step, put back
   v
 Pure engine core (lib/db_mobile/*.aln, --caps none --strict-types)
   step : (EngineState, Request) -> (EngineState, Response)
   - tables, register store, validation, AQL operator pipelines, live queries
   - commit staging and publication, logs, segments, manifests, recovery
   - instant search, local vector search (opt-in), sync, sealing (opt-in)
```

- **Effects stay at the edge.** The core performs no I/O. A `Response` carries bytes to persist (frames, segment chunks, manifests), files to delete, reads to perform, work to schedule, and results.
- **Time and randomness are inputs.** Requests carry the wall-clock time in milliseconds; requests that need randomness (database creation, new identifiers, log salts, handle incarnation ids, sync pass ids, sealing salts) carry CSPRNG bytes from the shell.
- **Alien programs** compiled natively import `lib/db_mobile` and call `step` in-process, performing the shell's I/O role themselves. AlienTouch bytecode (`.ambc`) apps cannot import modules and use the SDK through their native host.

## 5. Embedding: Keeping State Across the C ABI and Wasm

### 5.1 Requirements

- A handle keeps the engine state between calls with no per-call deserialization.
- The C and Wasm surfaces are a handful of functions. Within one attached context (section 5.3) or instance they reject stale, freed, busy and poisoned handles and out-of-range integers. Keeping a handle with its owning thread or instance, and keeping exchange buffers valid, is the platform wrappers' job (sections 5.3, 5.4).

### 5.2 Options considered

- **A. Library handles (chosen).** A runtime-managed per-thread table of GC roots; works on every target including `wasm32`; requires a runtime feature (R1).
- **B. A serve loop on a dedicated native thread.** One `export-c` call loops forever with `EngineState` as a loop variable and blocks in an `extern-c` host function for the next command. Works natively today. It is not a Web option: while the call is on the Worker's stack, the Worker cannot run the asynchronous OPFS and Web Locks operations the shell needs. Kept as the native contingency only.
- **C. Stateless calls with host-held bytes** (today's `offline_wasm_app` pattern). Rejected: every replay or checkpoint call re-decodes the whole log the host passes back.
- **D. Thread-local `defvar` globals in `--lib` mode.** Rejected: it changes an existing construct and gives no stale or wrong-thread protection.
- **E. The FFI state slot (the Web until R1 lands).** On `wasm32`, `ffi_lib` keeps its one handle's state (`EngineState` and slot state) in the instance's state slot, which works today (section 3.3); the Web shell runs one instance per open database (section 5.6). The slot gives no wrong-thread protection, which a single-threaded instance does not need. After a trap the wrapper never trusts the slot, which outlives `alien_wasm_reset`, and follows the trap protocol of section 5.6; the app decides when to reopen. Natively the slot traps on every library thread, so it is not a native option.

### 5.3 Runtime request R1: library handles

A request to the runtime owners, who own the final names, syntax and implementation. Any stateful embedding (model weights, audio graphs, UI runtimes) needs the same feature.

- **Operations** (illustrative names, all with an effect chosen by the owners; the engine core stays `--caps none`):
  - `(lib-handle-new v) -> i64`: store `v` in the calling thread's table and return a handle.
  - `(lib-handle-take h) -> T`: return the stored value and mark the slot *busy*; the slot keeps rooting that value until `put` replaces it. Taking a busy, poisoned or freed slot fails.
  - `(lib-handle-put h v)`: replace the stored value and mark the slot *idle*.
  - `(lib-handle-free h)`: release an idle or poisoned slot; later use fails.
- **Rooting**: the value is reachable from the slot at every instant, from `new` through every `take` and `put` to `free`, so no collection can observe it unrooted during a handoff.
- **Arenas**: `new` and `put` fail while any `with-arena` scope is open on the thread. Arena objects cannot outlive their scope except through the evacuated result, so a value stored outside every arena scope never references arena memory.
- **Values**: only values of one nominal `struct` or `data` type per handle kind, checked on `take` by its runtime tag; parameterized containers are wrapped in such a type (runtime tags cannot distinguish their parameters).
- **Traps**: if a trap unwinds an `export-c` call while a slot is *busy*, an allocation-free unwind hook marks the slot *poisoned* (it keeps rooting the last stored value until freed). A trap between `new` and the return of its token frees the new slot in the same hook, so a slot never exists without a token the shell holds, and the shell's cleanup after a trap frees the retiring database's slot whether it is idle or poisoned. After an engine trap on `wasm32` and `alien_wasm_reset()`, every slot of the instance is poisoned.
- **Token**: 20-bit slot, 24-bit generation and 16-bit context serial, 60 bits in total, inside the signed 61-bit `i64` range. A slot whose generation would wrap is retired, and a full table returns an error.
  - Within one attached context (from a thread's first `new` until its `alien_lib_thread_detach()`, or one instance until its reset), stale, freed and double-freed handles are always rejected. After a detach and reattach, the same OS thread can receive a table whose serial and generations repeat, so the platform wrappers retire every token of a context when it detaches and never pass one across contexts.
  - Across threads or instances, rejection is best effort (a 16-bit serial can collide, for example between two `wasm32` instances); the platform wrappers keep every handle with the thread or instance that created it, so a foreign handle never reaches the ABI through them.
- **Lifecycle**: `alien_lib_thread_detach()` returns `-1` (busy) while the thread has live handles, like `alien_lib_shutdown()`; if a thread exits with live handles, they become invalid. The platform wrappers fail any calls still queued for a database when it closes.
- **Tests the owners would expect**: GC stress with large live sets and collections forced at every handoff, wrong-thread, stale, busy and poisoned rejection, serial collisions, a recycled serial on the same OS thread after detach and reattach, traps before `take`, after `put` and before a new token is returned while another handle stays live, traps at every transition, arena-scope rejection, `-O1 == -O2 == GC64K` parity, AArch64 under `qemu-aarch64`, and `wasm32` under Node and Bun.

### 5.4 The ABI surface

- **Exports**: `adm_open`, `adm_exec`, `adm_read_response`, `adm_close`.
- **Trusted raw ABI**: the raw functions are an unsafe ABI on every target, as for any C API: pointer validity, lifetimes and buffer ownership are the caller's preconditions. Only the Swift, Kotlin and TypeScript wrappers call them, and they allocate, size and free every buffer.
  - On `wasm32` the TypeScript wrapper allocates exchange buffers with the module's `alien_wasm_alloc` export, keeps the only ownership ledger, frees them with `alien_wasm_free`, and re-creates its `Uint8Array` and `DataView` views of `memory.buffer` after any call that can grow memory. The module checks only that each span lies inside linear memory.
  - After an engine trap on `wasm32`, the wrapper discards the instance instead of reusing it, following the trap protocol of section 5.6.
- **Per-handle state machine**:
  - *Idle*: `adm_exec(h, ptr, len)` decodes one `ADMQ` request, runs `step`, stores the encoded `ADMR` response and moves to *ResponsePending*. It returns the response length, which is always at least 16, so the trampoline's trap sentinel `0` is never a valid length. In the Web artifact, built with `--wasm-no-eh` (section 2), a trap surfaces as a JavaScript exception from the call instead, which the TypeScript wrapper catches and treats exactly like the sentinel. `adm_read_response` in *Idle* returns `ERR_NO_RESPONSE`.
  - *ResponsePending*: `adm_exec` returns `ERR_RESPONSE_PENDING` and executes nothing. `adm_read_response(h, dst, cap)` returns `-len` without consuming when `cap < len`, and otherwise copies the response, moves to *Idle* and returns `len`.
  - *Poisoned*: every call except `adm_close` returns `ERR_POISONED`.
- **Error classes**: ABI errors are the negative codes `-1` to `-15` (bad handle, span, range or state), distinct from every `-len`; typed engine errors travel inside a response and are never raised; unknown commit outcomes follow section 6.4.
- **Integers**: Alien `i64` is a signed 61-bit fixnum (`[-2^60, 2^60 - 1]`), and an `export-c` C parameter of type `i64` bound to an Alien parameter typed `i64` traps on values outside it. The exports therefore declare C-ABI `i64` parameters bound to Alien parameters typed `int` (which receive the full signed 64-bit value) and range-check them in Alien code, returning `ERR_RANGE`; the TypeScript API uses `bigint` for every `i64` and checks every value's range before encoding it into a fixed-width field or passing it to Wasm (so a value such as `2^64 + 7` cannot wrap to `7`), while the engine keeps its own checks for decoded messages; tests cover both signed boundaries and values that would wrap to existing keys.

### 5.5 Requests and limits

- **Operations**:
  - Lifecycle: `create` (section 6.10, S4), `open-select`, `open-begin` (which carries the app's migration steps; migrations run only during the open, section 6.9), `inspect`, `load`, `open-end` (sections 6.8 and 6.10, S7), `stats`, `poll`. Destroying a database is the shells' `destroy(name)` (section 6.10, S9), which needs no engine request.
  - Data: `write` (a batch of `insert`, `upsert`, `update`, `delete`), `new-id`, `get`, `query` (section 6.2), `search` (section 7), `vector-search` (section 8).
  - Live queries: `subscribe`, `unsubscribe`, `subscription-result` (section 6.12).
  - Sync: `sync-create-group`, `sync-join`, `sync-pass` (start or resume a pass with a named peer as requester, returning its next request), `sync-step` (answer a request as responder, or consume a response as requester and return the next request; the shell passes the peer id with every call), `sync-abort` (discard a requester pass in any state) (section 9).
  - Persistence reports and work: `persisted`, `flushed`, `persist-failed` (section 6.4), `written` (segment chunks), `manifest-published` and `manifest-failed` (each naming the manifest generation it reports; section 6.6), `maintain` (section 6.11).
- **Codec**: `ADMQ` / `ADMR` are versioned little-endian binary formats with a magic, version, total length, operation records and a CRC32C. The decoder checks every count and length against the remaining bytes and the limits below before allocating, and rejects unknown versions, unknown operations, nesting beyond depth 8 and trailing bytes.
- **Limits** (all in bytes of the encoded form). Format and replay limits (row, log frame, write batch, synced tables) and the sync limits (section 9.6) are fixed by the format and protocol versions and are never configurable; the request and response limits are fixed minimums that every build supports; only the operational limits for new requests (query budgets and result sizes, the query string and the subscription count) are configurable at open, and replay never applies them:
  - Request: 16 MiB. Response, including its envelope: 4 MiB; every chunk carried in a response (segment chunks, load-plan and inspection continuations, sync messages) is therefore at most 4 MiB minus 64 KiB.
  - Write batch: 10,000 rows and one log frame within the log-frame limit below. A batch within these limits is admitted whenever nothing else is staged and admission control (section 6.11) allows it.
  - Row: at most 1 MiB encoded, including its sync register metadata. For synced tables the bound applies to the worst case that merges and migrations can produce, so the schema must declare per-column byte limits whose sum, plus register metadata, is at most 1 MiB (in both granularities); a merged row therefore always fits one sync message.
  - Sync messages (`ADMC` requests and responses, fixed by the protocol version, section 9.6): at most 3.5 MiB encoded, header included, carrying at most 2.5 MiB and 10,000 complete rows and at most 4,096 fingerprints and keys; so a message fits one response chunk, and the transaction that merges its rows (the changed registers grouped by row, and the clock) fits one log frame.
  - Synced tables: at most 256 per database (section 9.6).
  - Log frame: at most 3.5 MiB, so a frame returned for the shell to append always fits one response.
  - Query: 10,000 rows examined unless the request raises its budget, up to a hard maximum of 1,000,000 (budget arithmetic is checked); encoded results at most 3 MiB; query string 1 KiB; 64 subscriptions.
  - A request that exceeds a limit fails with a typed error before any state changes.
- **Copies**: a request is copied once into the Alien heap and a response once into the caller's buffer; results carry only identifiers, scores and requested columns.

### 5.6 Platform shells

- **C glue** (`ext/db_mobile/core/`, C11, shared by iOS and Android): it detects a trap by a zero return together with a set `alien_last_error()` (so a clean zero return, such as from `adm_close`, is never taken for a trap) and then applies the trap protocol of the Web shell below, mapped to native terms: the Swift and Kotlin wrappers complete the database's pending calls with `unknown-outcome`, the glue drains the appended frames (in `full` and `normal` mode flushing them, or emitting `durability-lost` to the still-open observers; in `none` mode flushing nothing), closes the database's file descriptors and releases its lock only after the drain; under R1 the retiring database's slot is freed exactly once, whether idle or poisoned (section 5.3), its reservation is released only after the drain and that release, and the thread's other handles continue, and under the serve-loop contingency the loop thread's state is lost. It implements the native storage adapter (section 6.10), CSPRNG (`arc4random_buf`, present in Apple libSystem and Android Bionic), and the dedicated DB thread with a bounded request queue. Built under `-Wall -Wextra -Werror` and added to `make test-sanitizers` (ASan, UBSan).
- **Swift** (`ext/db_mobile/ios/`, Swift package shipping an XCFramework): `AlienDB` is an `actor` with a custom serial executor that runs every job on the dedicated DB thread (default actors may hop between OS threads, which handles forbid). APIs are `async`; live queries are `AsyncSequence`s. Databases live in the app's own container; v1 does not support shared App Group containers (holding a database's lock in one across suspension can get the app terminated).
- **Kotlin** (`ext/db_mobile/android/`, an Android library shipping a `.so` through JNI): a single-thread `CoroutineDispatcher` owns the handle; APIs are `suspend` functions; live queries are `Flow`s. The `.so` is linked with `-Wl,-z,max-page-size=16384`.
- **TypeScript** (`ext/db_mobile/web/`, zero-dependency ESM): the module runs in a dedicated Worker. Whichever mechanism holds the engine state (R1's handle table or the FFI state slot, section 5.2), every open database gets its own `WebAssembly.Instance` of the shared compiled module, so each has its own 256 MiB linear memory and its own traps (under R1 that instance's table holds one handle). After a trap the wrapper poisons that database's handle (pending calls complete with `unknown-outcome` under section 6.4, and later calls fail with `ERR_POISONED`), discards the instance, and, still holding the database's lock, drains or cancels the handle's outstanding storage work: in `full` and `normal` mode it flushes the frames already appended or, if that fails, emits `durability-lost` for their range to the still-open observers (in `none` mode it flushes nothing); only then does it end the observation streams, close the database's files and release the lock. Every storage continuation captures its handle incarnation when it is dispatched, and the wrapper checks it before delivering any report to an engine, so a late report of a retired instance is dropped. A reopen gets `locked` until the drain releases the lock. The Worker admits an open only within its memory budget (section 6.10, S7). The main-thread API is promise-based; all asynchronous browser storage calls happen in the shell between engine calls. The window-side wrapper requests persistent storage (`navigator.storage.persist()`, which Workers cannot call) and passes the result to the Worker, which reports a denial, since browsers may otherwise evict the data. The Web build requires a secure context, OPFS sync access handles and the Web Locks API.

## 6. Engine and Storage

### 6.1 Data model and validation

- **Schemas** use `db.types` `TableSchema` and `ColDef` (`i64`, `f64`, `bool`, `str`, `bytes`, nullable or not) plus mobile options: per-column value limits (string and byte lengths, integer ranges), unique indexes on local-only tables (hash indexes are not allowed on `f64` columns, section 11.2), local `vector` columns (fixed dimension, opt-in, section 8), per-table search fields with weights, a static-rank column (section 7.4), and the sync mode (`local`, or `sync` with `cell` or `row` granularity).
- **Validation**: the engine checks every written row against its schema (types, nullability, limits, encoded size, valid UTF-8 for every `str` value on every profile, whatever the local search definitions; `f64` values finite, with `-0.0` canonicalized to `+0.0` at write and merge, so storage, merge order, digests, replay, reads and the wire agree; and that the row key equals the primary-key column) before `db.store` sees it, and enforces unique indexes itself in the same transaction. `ColDef` `check-ast` strings are not evaluated; schemas that set one are rejected at open rather than silently unenforced.
- **Write operations**: `insert` fails with `duplicate-key` when the key exists locally (visible, or retained as a deleted synced row in the register store, section 6.3); `upsert` inserts or replaces, and is the only local operation that brings a deleted synced row back; `update` changes the listed columns of an existing visible row and fails with `not-found` otherwise; `delete` removes a visible row and fails with `not-found` otherwise.
- **Table size**: admission control caps a table at `2^31 - 1` rows (section 6.11).
- **Primary keys** are `i64` in the signed 61-bit range. Keys of synced tables must be unique across replicas, which is the app's precondition: the app supplies such keys or calls `new-id`, a 60-bit random value from shell CSPRNG bytes (collision probability about `4.3e-7` across one million rows). `duplicate-key` only detects local conflicts; if two replicas independently insert the same key, sync merges them into one row by the register rules (section 9.5), which is why `new-id` exists.
- **Schema identity**: a fingerprint over the canonical encoding of the replicated schema (stable table and column ids, column order, the primary-key column, types, nullability, limits and sync granularity) gates sync (section 9.9); two schemas that differ only in which column is the primary key never sync. Local indexes, search fields, vector columns and local-only tables are excluded; each local structure (each local index, each table's search definition and each vector column) has its own **definition version**, which its segments record (section 6.5).
- **Stored schema**: the database's schema (tables, columns, both versions) is part of its durable state (checkpoints and `migrate` frames), not taken from the caller (section 6.9).

### 6.2 Queries

- A `query` request is a single-table pipeline of `db.aql` operators: an access path, then optional `aql-filter` (applied to the access path's rows), `aql-order-by`, `aql-top-k`, `aql-limit`, `aql-project` and aggregate steps (`aql-agg-sum`, `aql-agg-avg`, `aql-agg-group`, count, min, max). An aggregate whose `f64` result would not be finite (for example the sum of two values near `1e308`) fails the request with `numeric-range`; no non-finite value is ever encoded in a response.
- **Access paths and work bounds**, charged before rows are materialized and never enforced by silently truncating input to a sort or aggregate (a range's overflow is detected within its precharged probe):
  - `aql-pk` (one row).
  - `aql-pk-range` and `aql-idx-range` with `limit = budget + 1`; a longer result fails with `work-limit`. These operators collect keys and materialize their rows eagerly, so the probe is precharged in full before the call (its traversal, all `budget + 1` rows and its temporary key and value lists): the logical row limit is `budget`, and the work and heap bounds hold even when the extra row reveals an over-limit range.
  - `aql-idx-eq` on hash indexes only after the engine has checked the operand's type against the indexed column's (`null` passes on a nullable column, as in `db.aql`; any other mismatched type returns the empty result without calling the operator, so no float operand ever reaches the reused key encoding) and its per-bucket counts (maintained on every write) show the bucket fits the budget, including the canonical sort of the bucket's keys that the reused `db-index-eq` performs (`O(b log b)` comparisons and its temporary lists for a bucket of `b` keys), charged before the call.
  - A full scan (`aql-scan`) only when the engine's per-table row count fits the budget.
- **Work and memory accounting**: every request carries a work budget and a heap budget, both capped per target. Before an operator runs, the engine charges a conservative bound computed from its input bound and the counts it maintains:
  - comparisons are charged by the bytes they may touch: the declared byte limits of the compared columns (sort keys, group keys, `AqlIn` literals and predicate operands), not a constant per comparison;
  - access paths: every visited index node (descent and range traversal, including nodes whose rows are returned) costs its boundary comparisons, both boundaries where the reused range loop compares both, each weighted by the compared keys' byte width; a hash lookup costs the construction, hashing and temporary bytes of its encoded key, charged before the lookup even when the bucket is empty; plus rows examined; filters: rows examined times the predicate cost (an `AqlIn` list costs each literal's comparison; lists longer than 1,024 literals and predicates nested beyond depth 8 are rejected);
  - `aql-order-by` and `aql-top-k`: the sort of the whole input (`n log n` comparisons, charged as above) and its list;
  - `aql-agg-group`: one encoded group key per input row, the group map, and the sort of its output;
  - every materializing stage: the list cells and per-row vectors it allocates (the runtime's per-cell and per-vector overheads times the row bound) plus the encoded bytes of the projected columns, summed over the stages whose results are live at the same time;
  - search: term-dictionary ranges enumerated, postings decoded and candidates scored; vector search: allowed-slot bitmaps built, the reused filtered search's per-slot skip mask and beam scratch, and its exact-scan fallback when that path can be taken, plus flat-delta and shard distances.
  A request whose charged bound exceeds either budget fails with `work-limit` before anything is materialized (a range probe that finds `budget + 1` rows fails within its precharge); no exact operator's input is ever truncated. The same accounting covers subscription re-evaluation, and the largest admitted request's heap bound is part of admission control (section 6.11).
- **Pagination**: queries ordered by primary key page with a primary-key cursor, which is a keyset continuation with no snapshot guarantee (later pages see later commits); other orders page with an offset over the same published snapshot. The snapshot id returned with each page combines a random 60-bit handle incarnation id with the snapshot's LSN, so a page for an older snapshot, or for a snapshot of another handle (including one before a reopen, where `normal`-mode LSNs can be reused), fails with `snapshot-changed`; this assumes the random incarnation ids of a database's handles differ, which fails with probability at most `q / 2^60` for `q` earlier handles.
- The engine calls these exported operators directly rather than `aql-run`, so joins and unused plan kinds stay unreachable (in section 3.1 the `aql-run` probe closure is 38.8 KiB larger than the `db.store` one on `wasm32`; Wave 0 measures the direct calls). For the supported subset the semantics are exactly `db.aql`'s, up to one error mapping that is part of the oracle: where `db.aql` returns a non-finite `DbReal` from `SUM` or `AVG` (grouped output included), or `DbErrRange` from integer overflow, the SDK returns `numeric-range`; with that mapping, `db.aql` itself is the oracle.

### 6.3 In-memory state

- **Rows (Waves 1 to 5)**: a `db.store` `DbSnap` holds the visible rows only, so access paths, counts and the `db.aql` oracle see exactly what queries should.
- **Register store** (synced tables only): a persistent map from primary key to the row's sync registers (section 9.5), with versions, the values of deleted rows and of invisible concurrent writes, the row digests and the fingerprint tree (section 9.6). It is updated in the same transaction as `DbSnap`, carried in `write` and `sync-merge` frames, persisted in register segments at every checkpoint, and rebuilt by replay.
- **Search and vector indexes** live in immutable segments plus mutable deltas (sections 7.5, 8.2).
- **Snapshots**: every structure above is persistent, so a published snapshot stays valid while later commits are staged and while a checkpoint encodes it. In `normal` mode the engine also retains the snapshot at the durable frontier, which checkpoints encode (section 6.6), and the snapshots of published but unflushed commits in a queue bounded by the flush window.
- **Layout installations** (search delta flushes, merges and re-index results, all installed by a checkpoint publication, and vector promotions) change segment identities, so they run at a quiescent point: the engine stops staging new transactions (writes that arrive meanwhile wait in the shell's queue and are not refused), the shell flushes, and the installation runs once nothing is staged and the durable frontier equals the published LSN (in `none` mode, once nothing is staged). Exactly one snapshot can then become current or be encoded by a later checkpoint; the installation updates it (section 7.5), and later transactions are staged on top of it. A checkpoint that is still encoding keeps its own pinned snapshot, which only it reads. Files the installation retires are deleted (section 6.6, step 4) only after it has completed, so no snapshot references a deleted file. The pause is one flush plus the installation's own work, which is bounded for every layout replacement: the post-cut deletes it remaps and the post-cut keys it re-tokenizes are limited by the search-delta limit (section 7.5), and the per-target limit is set from Wave 0 measurements so that this indivisible step fits the maintenance budget; it is charged as one step.
- **One writer per database**: the DB thread.

### 6.4 Commit protocol and durability

- **Transactions**: every `write` request and every `sync-step` that merges rows is one transaction and is encoded as exactly one `ADML` frame, so replay applies whole transactions or nothing.
- **Stage**: the engine validates the transaction, computes the next state on top of the newest staged state, assigns the next LSN, and returns the frame to append. Nothing is published. Beyond one transaction, staging is limited to 64 transactions or 4 MiB of frames; a further one fails with `persist-backlog`.
- **Persist**: the shell's storage adapter appends the frame to the active log and performs the flush the durability mode requires (section 6.10).
- **Publish**: the shell reports `persisted(up-to-lsn)`; the engine publishes every staged state up to that LSN and evaluates live queries, and the shell completes the app's write calls.
- **Durable frontier**: every flush captures its append boundary (the last LSN appended before the flush started) and, when it completes, the shell reports `flushed` with exactly that LSN; completion reports are delivered in boundary order. The frontier is therefore contiguous: every frame at or below it is durable in whichever log holds it. The engine applies `flushed(f)` only once `f` is published (a report that arrives first is held).
- **Durability modes**:
  - `full`: the shell reports `persisted` and `flushed` together, as one report, after the flush that covers the frame (group commit: one flush covers every frame appended before it started), so publication and durability advance atomically.
  - `normal`: `persisted` is reported after the append and before the flush; the shell starts a flush at least every 50 ms or 256 KiB of appended frames, and before any indivisible step that can outlast that window (a shard build, a rebuild migration). A frame (from a `write` or any sync merge) may be published before its flush only if it is at most 256 KiB and all frames above the durable frontier before it, published or staged, total less than 1 MiB and fewer than 256 transactions; the engine decides this when it stages the frame. Any other frame is marked flush-before-publish in its response, and the shell reports `persisted` for it, and for every frame after it, only once the flush that covers it completes (together with `flushed`, as in `full` mode), so no request ever waits for capacity that cannot appear. A crash covered by the database's durability class (section 6.10, S8) can therefore lose at most the frames published since the last completed flush: less than 1 MiB plus 256 KiB of frames and fewer than 257 transactions. The 50 ms interval is a scheduling target, not part of that bound; the W3 `normal` arm reports the measured flush intervals and unflushed bytes.
  - `none`: an ephemeral database for tests and caches. The mode is a creation parameter (section 6.10, S7) and can never change. It performs no flushes at all, including the metadata flushes that sections 6.6 to 6.8 prescribe for the durable modes and any adapter probe; its checkpoints cut at the last appended LSN; nothing is guaranteed across a crash (it may fail to reopen); and it cannot sync. Its data leaves only through queries that the app copies elsewhere.
- **Failure before completion**: if an append or flush fails, the shell reports `persist-failed`; the engine poisons the handle, and every call not yet completed completes with `unknown-outcome` (its frame may or may not be durable). The app reopens the database, which recovers a legal prefix (section 6.8), and reads back to reconcile before writing again.
- **Failure after completion** (`normal` mode): calls that already completed at publication stay completed; a later failed flush poisons the handle and emits `durability-lost` to every observer, listing the LSN range whose durability is unknown, and later calls fail until the app reopens.
- **Cancellation**: a request the shell has not yet passed to `adm_exec` can be dropped; once staged, a transaction's outcome is decided only by this protocol.
- **LSN reuse**: LSNs at or below the durable frontier are never reused after failures the database's durability class covers (section 6.10). In `normal` mode, LSNs of published but unflushed frames can be reused after a crash. LSNs are local positions only and sync never depends on them; if a peer received a commit before it was lost locally, the next exchange restores those of its registers that still win (section 9.7), not necessarily the whole transaction.

### 6.5 Files and formats

A database is a directory owned by the shell.

- **Manifests**: `manifest.0` and `manifest.1` are fixed 64 KiB `ADMN` slots created with the database. A slot holds a magic, version, generation (at least 1), the database's creation parameters (durability mode and durability class at fixed header offsets covered by the trailing CRC32C, plus heap budget, section 6.10, S7), the checkpoint's schema fingerprint and schema version, every local structure's definition version and availability (at most 64 local structures per database, section 6.9), the checkpoint cut LSN, the durable frontier at publication, up to 448 segment entries (kind, file name, length, CRC32C, cut LSN), up to 16 log entries (sequence number, file name, salt, first LSN, and a replay end LSN for logs closed by recovery), the active log's sequence number, and a trailing CRC32C. A slot is structurally valid when it has the slot length, `ADMN` magic and version, generation at least 1, valid mode/class header fields, and a correct trailing CRC32C; the newest structurally valid slot (highest generation) is current, and a publish writes the other slot.
- **Segments**: `seg-<c>-<n>.adms` files are immutable `ADMS` segments (rows, registers, search, search deletions, vectors), each with a header (magic, version, kind, schema fingerprint and version, the owning structure and its definition version for search and vector segments, cut LSN, payload length) and a trailing CRC32C. `<c>` is a monotonic checkpoint id, unique per checkpoint attempt. Segments are validated by kind: row and register segments, which every checkpoint rewrites, against the checkpoint's schema; search and vector segments, which checkpoints may retain unchanged, against their own structure's definition version, which a replicated-schema change (such as a nullable column addition) or a change of another structure does not invalidate. A segment whose structure's definition changed is never listed again (section 7.5). Search payloads use fixed-width little-endian fields at aligned offsets and offset tables, so they are read in place.
- **Logs**: `log-<k>.adml` files hold `ADML` frames. `ADML` is a new format with its own magic that follows the `ADBW` frame layout (length, opcode, LSN, header CRC32C, payload, trailing CRC32C; consecutive LSNs). Each log starts with a header carrying its sequence number, a random 64-bit salt from the shell and its first LSN. The header CRC covers the salt and the header fields, and the trailing CRC covers the salt, the header fields and the payload, skipping the stored header CRC (covering it would reach the fixed CRC residue and leave the trailer independent of the header). So a frame from another log, or one assembled from parts of different frames, validates only by a CRC32C coincidence (about `2^-32` per check). `lib/db_mobile/log.aln` is the reference implementation.
- **Opcodes**: `write` (validated row images, register metadata, local vector operations and the local clock), `migrate` (the complete new schema, for one of the transitions of section 6.9), `sync-merge` (the registers a merge changed and the local clock; digests and fingerprint nodes are recomputed on replay), `group` (create or join), and `checkpoint-marker`.
- **Genesis segment**: written at creation (section 6.6), it holds the initial schema, the replica id and the creation parameters, so a database has its full durable identity before its first write.

### 6.6 Log rotation and checkpoints

**Manifest reports**: every manifest publication (by a rotation, a checkpoint or an open) has a new generation number. The shell writes the slot, flushes it, and reports `manifest-published(g)` or `manifest-failed(g)`; the engine switches logs, installs layouts and authorizes deletions only on the success report for the generation it is waiting for, ignores reports for any other generation, and treats a failed or ambiguous manifest write as `persist-failed` (it poisons the handle, and the next open decides which slot is valid).

**Invariant M** (over the history that recovery must preserve: every frame at or below the durable frontier, and in `full` mode every frame reported persisted; a `normal`-mode frame published above the frontier and lost in a covered crash is not part of it, and its LSN may be reused): every such frame either has an LSN at or below the cut of the newest durable manifest (and is represented by its segments) or lies in a log that manifest lists; the active log is always listed; every file that manifest lists has a durable directory entry; listed segments are durable in full; and listed logs are durable through the guaranteed frontier of the database's class and mode (sections 6.4 and 6.10).

- **Serialization**: rotations, checkpoint publications and open-time publications happen one at a time on the DB thread, and at most one checkpoint attempt exists at a time, from pinning its snapshot until the success report for its manifest generation and the layout installation that publication carries (section 6.3), so an older checkpoint can never replace a newer one, reference a log that a newer one reclaimed, or pin a layout that an installation is about to retire. The engine starts no new checkpoint while one exists: a `maintain` request meanwhile continues the existing attempt. Deleting the files a publication made obsolete is a separate step after it, so deletions never hold an attempt open; every deletion is recomputed when it runs against the current manifest, every pinned snapshot and the checkpoint attempt in progress, and never deletes a file any of them references; a deletion skipped for that reason is queued again and retried when the reference is released, and the storage ledger (section 6.11) credits its space only once it runs. Checkpoint ids `<c>` and log sequence numbers `<k>` are chosen above every value in the open-time directory listing and every value used since, so a leftover file never shares a name with a new one.
- **Rotation** (when the active log exceeds 8 MiB):
  1. Fence the active log: from now on no frame is appended to it. Transactions staged meanwhile wait.
  2. Flush it completely (except in `none` mode) and report the durable frontier.
  3. Create `log-<k+1>` with its header (fresh salt, first LSN = the last appended LSN + 1) and flush it (section 6.10, S2).
  4. Publish a manifest listing it as the active log.
  5. Only then append the waiting frames to it.
  A crash before step 4 leaves an unlisted new log holding at most its header, which recovery classifies as obsolete (section 6.7).
- **Checkpoint** at cut `L`, the durable frontier when it starts (never above it; in `none` mode, the last appended LSN). A checkpoint that carries a layout replacement (a non-empty search delta, a merge or a re-index, section 7.5) starts at a quiescent point (section 6.3), so nothing lies above `L` when it starts:
  1. `maintain` steps encode the complete state at `L` from the retained snapshot at `L`: rows; registers, digests and fingerprint trees; every search component (the delta as a segment, and for each retained search segment its deletion bitmap and per-term document-frequency adjustments as a new deletion segment); local vectors; the stored schema, replica id, durability mode and other creation parameters, local clock and group binding. Commits after `L` keep appending to the active log.
  2. The engine returns each segment in chunks with file name and offset; the shell writes each chunk and reports `written`. After the last chunk of all segments, the shell flushes every new segment file (S2).
  3. The shell publishes a manifest listing the new segments, cut `L`, the active log, and every other log that contains a frame above `L` (a log that ends at or below `L` is dropped), to the inactive slot, and flushes it. On a quiescent unsealed checkpoint whose active log holds frames covered by cut `L`, `OP-MAINTAIN` action `1` may additionally accept `[1, ckpt_id, free_bytes, seg_format, rot_seq, rot_salt]` and return a 9-element reply appending `[new_log_name, new_log_header]` so the shell writes and flushes a fresh 36-byte header-only active log (`first_lsn = L + 1`) and atomically reclaims the covered active log in the same manifest publication (while `pub-rotate-pending-p` blocks concurrent frame staging until publication completes).
  4. Only then does the shell delete obsolete files (section 6.7).
- **Merges and delta flushes** of search segments change the physical layout without changing the logical state; they are installed only by a checkpoint publication at cut `L`, with deletes mapped by document incarnation exactly as section 7.5 specifies, so the checkpoint represents exactly the state at `L`.
- **Capacity**: during operation, rotations and checkpoints keep at most 12 listed logs and 448 segments. A rotation starts only when a log entry is free, so no frame ever waits behind a fence that cannot complete: when 12 logs are listed, the rotation is deferred and frames keep being appended to the active log, up to a hard size of 16 MiB, while a checkpoint (which can reach its quiescent point, since nothing waits behind a fence) drops old logs; a frame that would take the active log beyond 16 MiB is refused with `maintenance-required` before it is staged. The four spare log entries are reserved for opening (section 6.8).
- **Creation**: the engine produces the initial files and the storage adapter creates the database atomically (section 6.10, S4). Database names are restricted to ASCII letters, digits, `_` and `-`, at most 120 bytes (at most 64 bytes when addressed through AlienTouch's `touch.bridge.db.v1` bridge), and apps name databases while the shells choose where they live (v1 offers no custom location).

### 6.7 Recovery and crash models

- **Declared crash models** (what tests inject): F1, an unflushed suffix of any write is lost; F2, unflushed regions of a file read back as zeros or as a mix of old and new blocks; F3, bytes covered by a successful flush survive (violations belong to the separate corruption suite).
- **Manifest selection**: `open-select` selects among structurally valid slots (section 6.5), and the newest structurally valid slot is current. Recovery then checks the directory:
  - An unlisted log with a sequence number higher than every listed one is obsolete if it holds no valid frame (an interrupted rotation, including a torn or zero-length header), and is deleted under the cleanup rules below and of section 6.10. If it holds any valid frame, a newer manifest must have existed and decayed, so the open fails with `manifest-corrupt`.
  - A listed segment that is missing or fails its checksum, a listed log that is missing or whose header fails its checksum, or a frame above the cut and at or below the recorded frontier that fails its checksum (a required frame) fails the open with a typed error.
  - Unlisted segments (left by an interrupted checkpoint) and unlisted logs with lower sequence numbers (left by an interrupted or deferred deletion) are deleted only after recovery has succeeded. These *obsolete files* (`log-<k>.adml` and `seg-<c>-<n>.adms` names that the current manifest does not list) are the only files the engine ever asks the adapter to delete (section 6.10, S6); the manifest slots and the genesis segment (named `genesis.adms`, outside both patterns) are never deleted.
- **Replay**: listed logs are replayed in sequence order, skipping frames at or below the cut. A log closed by an earlier recovery is replayed exactly up to its recorded end LSN. Beyond the recorded frontier, frames are an optional tail: recovery takes the longest prefix of valid frames with consecutive LSNs and the log's salt, and the first invalid optional frame ends the log. Consecutive listed logs must continue each other's LSNs above the cut, or the open fails with a typed error. Replay must reach the manifest's recorded durable frontier and every recorded end of a closed log: a log that ends cleanly at a frame boundary below them fails the open with `log-truncated`, a corruption error, never an optional-tail loss.
- **Integrity assumption**: CRC32C is assumed to detect the corruptions that crashes cause; an undetected corruption (a CRC coincidence) is outside the guarantee below, as it is for every checksum-based log.
- **No in-place repair**: recovery never truncates or appends to a recovered log. `open-end` (section 6.8) switches to a fresh log with a new salt whose first LSN is `max(cut, replay end) + 1`, and records the replay end of every recovered log, so stale bytes after a torn tail can never splice into a later history, and a second crash during recovery replays the same frames.
- **Guarantee** under F1 to F3, applied to the crashes the database's durability class covers (section 6.10, S8), and the integrity assumption, for databases used in `full` or `normal` mode: recovery succeeds and yields exactly the state after some prefix of the committed transaction sequence, and that prefix contains every transaction that was reported persisted in `full` mode and every transaction at or below the last reported durable frontier in `normal` mode. A second crash during recovery, before the stabilization point of section 6.8, again yields a legal prefix containing the same guaranteed transactions (an unflushed optional tail may shorten); after it, a prefix that contains the stabilized one, extended only by transactions committed after it (for example an open-time migration), because recovered logs are never modified and their replay ends are recorded before anything new is appended.
- **Residual risk**: a flushed frame above the manifest's recorded frontier that later decays on the device is indistinguishable from a torn tail and is dropped; this device-failure risk is documented.

### 6.8 Opening a database (bounded I/O)

- **`open-select`** carries only the two manifest slots; the engine validates and selects one and returns the creation parameters the adapter needs for admission (section 6.10, S7). Opening a database name that does not exist fails at the adapter with `not-found`.
- **`open-begin`** then carries the app's expected schema version and migration steps (section 6.9), the open options (including whether the app requires a writable handle, which turns every read-only outcome below into a failure), a writable flag from the adapter (so the adapter can force a non-mutating read-only open of a same-class database under failed-flush quarantine), the adapter's effective class for this database (absent for `none`) and the free storage space the adapter reports. The engine compares that class with the class recorded in the selected slot (and honors the adapter's writable flag), decides whether the open is writable (section 6.10, S8) and asks for the directory listing.
- **`inspect`** streams the directory listing in chunks and keeps bounded state while it does: it checks each entry as it arrives against the selected manifest, retaining the listed files, the highest log and checkpoint identifiers seen and at most a bounded batch of obsolete names (further obsolete files are found again by a later listing), and charges its allocations against the admitted budget. Every unlisted log with a sequence number above every listed one is checked before the next listing chunk is accepted: the engine answers that chunk with bounded reads that scan each such log, a chunk at a time, through every frame position until its first valid frame or its end, so a log with any valid frame fails the open with `manifest-corrupt` (section 6.7), whatever surrounds it or precedes it in the log; only a log with no valid frame is obsolete. After the listing, it answers with the first load-plan chunk: files and byte ranges to read, in order, always including `genesis.adms`. Plans continue in later responses as needed.
- **`load`** streams each planned range in chunks. The engine validates lengths, continuity and checksums incrementally (a segment's CRC32C is checked when its last chunk arrives) and replays frames as they arrive. It charges every replay allocation cumulatively (the retained state plus decoder, rebuild and recovery-map transients) against the recorded heap budget before making it, and fails the open with `capacity-exceeded`, having written nothing, when the input would exceed the budget, whatever the final checksums would show.
- **`open-end`** completes recovery and returns the actions the shell must perform before the handle becomes queryable, in order:
  1. Flush the selected manifest slot and the recovered logs (the stabilization point): a crash may have left the newest slot written but not flushed, and nothing may overwrite the other slot or delete a file before the selected slot is durable. Only then does the durable frontier rise above the manifest's recorded frontier.
  2. Create a fresh active log with a new salt, and flush it (S2). Nothing is appended to it yet, so a crash here leaves an unlisted header-only log, which the next open classifies as obsolete.
  3. Publish a manifest that lists the fresh log as the active log, records the replay end of every recovered log that holds frames above the cut, and drops recovered logs that hold none, so clean opens never accumulate logs. At most 12 recovered logs plus the fresh one need entries (section 6.6), within the 16 the manifest holds.
  4. If 12 or more listed logs hold frames above the cut, or replay applied a rebuild migration or a structure-kind removal above the cut (the *rebuild fence*, section 6.9), run a checkpoint (bounded `maintain` steps inside the open) at a cut at or above every replayed frame; it drops those logs and holds every rebuilt table.
  5. Apply pending migrations (section 6.9) as transactions, each flushed in either durable mode, with each rebuild migration, and each migration that removes the last structure of a kind (section 15.2), followed by its checkpoint.
  6. Rebuild vector shards (section 8.4), one shard at a time within the admission budget.
  7. Delete obsolete files (section 6.7).
  The handle accepts other requests only after the shell reports these actions completed (persisted, and for manifests published).
- **Deferred clean writable `open-end` (`PHASE-READY-DEFERRED`)**: on a clean, stable, already-checkpointed writable reopen (`manifest_gen >= 2`, valid `.created` and `.stable`, single 36-byte header-only active log with zero frames above `cut_lsn`, `durable_frontier == cut_lsn`, zero orphans, and no rebuild fence), the shell may send a 3-argument `OP-OPEN-END` (`[new_log_seq, "", true]`). When eligible (including storage-reserve admission and `manifest_gen < DB-U60-MAX`), the engine enters internal phase `PHASE-READY-DEFERRED` (7) with zero disk writes or flushes; when ineligible, the 3-argument probe fails closed with `EngInvalidState` leaving the handle in `PHASE-OPEN-LOADING` so the shell retries with a CSPRNG 2-argument `OP-OPEN-END` (a real WAL log is never created from a `defer=true` probe). While in `PHASE-READY-DEFERRED`, read-only operations (`OP-GET`, `OP-QUERY`, `OP-SEARCH`, `OP-VECTOR-SEARCH`, `OP-NEW-ID`, `OP-STATS`, `OP-POLL`, `adm_db_manifest_generation`, `adm_db_vec_export_file`) serve immediately with `OP-STATS` and `OP-POLL` normalizing phase to `PHASE-READY` (4) and `read_only = false`, and read-only closes emit zero manifest writes or log rotations. On the first actual mutating call, the shell sends an `OP-OPEN-END` (`[new_log_seq, new_log_salt]` or `[new_log_seq, new_log_salt, fresh_free_bytes]`) with fresh CSPRNG salt and live free-space sample (`PHASE-READY-DEFERRED -> PHASE-OPEN-FINISHING`, checking lazy-block quarantine `STATUS-CORRUPT` and live storage reserve `EngAdmitStorageFull` before touching disk and preserving already-recovered search indexes and writable `SyncReplica` state), publishes the fresh log header and bumped manifest slot, confirms `OP-MANIFEST-PUBLISHED`, and then executes the mutation.
- **Read-only outcomes**: an open has three kinds of read-only outcome, and when the open options require a writable handle, each of them is returned as a failure that keeps its own reason instead (`durability-degraded` becomes `durability-unavailable`; low storage is `storage-full`; a budget that cannot fit is `capacity-exceeded`; a failed migration or step keeps its own code, such as `duplicate-key`, `schema-older` or the I/O error):
  - *Non-mutating opens* write nothing at all (no flush, publication or deletion; `open-end` skips steps 1 to 7): an adapter weaker than the database's class (`durability-degraded`, section 6.10, S8), a later SDK release that cannot fit the database's writable open in its recorded budget (section 6.11), and the no-write reopen after a failed open (below).
  - *Low storage*: with an adapter of at least the database's class, the open may first delete obsolete files (section 6.7; they never affect the recovered state), but only after flushing the selected manifest slot (if that flush fails, it deletes nothing); if the free space still cannot cover the reserve of section 6.11, it skips the rest of `open-end` and returns a read-only handle.
  - *After a failed writable attempt*: the failure rules below return a read-only handle that reports which steps completed (for example a committed migration).

  Whether a binding is confirmed depends only on durability evidence, never on the handle's mode (section 9.2): a `group` frame at or below the manifest's recorded frontier, or in a log that this open's step 1 flushed, is confirmed; a non-mutating open flushes nothing and so confirms nothing above the recorded frontier. A read-only handle serves the recovered in-memory state: queries and searches work; writes, maintenance and local sync operations fail with `read-only`, and incoming sync requests get the answers of section 9.6 in its validation order (`unavailable` for an unconfirmed binding, section 9.2, then `not-member` and `schema-mismatch`, then `read-only`); the stored schema version is reported (`schema-older` when migrations are pending); vector search returns `index-unavailable`, since shards are not rebuilt. Recoverable data therefore stays readable on a full disk.
- **Failure**: until step 1 runs, nothing has been modified; after that, a failure leaves a state that the next open recovers again. If a step fails with `ENOSPC` or another write error despite the reserve check (a quota or a concurrent allocation), the open does not retry it. A failure in step 1 or 2 (which publish nothing) falls back to the read-only handle above on the recovered state. A failure in steps 3 to 5 (a manifest publication whose slot may or may not be valid, or a migration whose outcome may be durable) poisons the handle, as section 6.6 requires; the shell closes it and reopens read-only from disk with no writes at all, which reselects the valid slot, recovers exactly the committed prefix (including any migration that committed) and reports `schema-older` when one did not. A failure in step 6 or 7 (which write nothing that recovery reads) falls back to a read-only handle on the logical state after step 5, which (in the durable modes) is durable and equals what a read-only reopen would recover; the partly built shards and the remaining recovery maps are dropped, and vector search returns `index-unavailable`. The reserve check covers the peak of the open's own sequence of mandatory transitions (section 6.11).

### 6.9 Schema and migrations

- The stored schema at a checkpoint plus the `migrate` frames after it reconstruct the schema at every LSN, so replay always decodes frames with the schema they were written under.
- **Open-time only**: migrations run only inside `open-end` (step 5). If the stored schema version is older than the app's, the engine applies the app's registered migration steps in order (each one transaction with a `migrate` frame) before the handle accepts any write or sync request; if it is newer, the open fails with `schema-too-new`.
- **Supported transitions in v1** (any other step is rejected before it is staged): add a table (at most 256 synced tables); add a nullable column at the end of a table's column order, local or synced, with a `null` default and a declared byte limit (existing columns keep their ids and positions; a column inserted elsewhere is rejected); widen a column's limits; add or drop a local index or vector column; add, change (fields, weights, rank column or direction) or drop a table's search definition; drop a local-only table. An SDK release that changes the fold version (section 7.2) changes every search definition's version, so its first open re-indexes. Adding a unique index to a table whose rows contain duplicates fails with `duplicate-key`, and the open completes read-only, reporting `schema-older`; a hash index on an `f64` column is rejected (section 11.2). A transition on a synced table is accepted only if the table's worst-case encoded row (section 5.5) still fits 1 MiB afterwards, so every legal row stays transferable on every replica. Each `migrate` frame carries the complete new schema, and every transition's effect on existing state is fixed by this list, so replay needs nothing else. Before a schema is created or a transition is staged, the engine checks the exact encoded sizes of the `migrate` frame and of the largest manifest the new schema can need (at most 64 local structures, 448 segments and 16 logs), so neither can exceed its fixed limit.
- **Added columns, replicated state**: rows written before the migration have no register for the new column, and every replica reads a missing register as `null` at the bottom version, so no sync message needs to carry it and bootstrap and empty replicas agree. In `row` granularity the same rule applies to the value tuple: a live row's tuple that is shorter than the schema reads its missing trailing columns as `null` (deleted rows hold no tuple). Digests and the merge order use the canonical encoding (section 9.6), so the migration changes no register, row digest or fingerprint-tree node; the replicated-schema fingerprint does change, which is the sync fence below.
- **Added columns and indexes, local structures**: `db.store` fixes a table's column count at creation and rejects rows of another arity, and has no alter-table operation. A migration that adds a column to a non-empty table, or adds a local index, is therefore a *rebuild migration*. The engine checks it first: a unique index over existing duplicates fails with `duplicate-key`, and admission control (section 6.11) must cover the rebuild's peak with the old and new structures both live; otherwise the open completes read-only, reporting `schema-older`, and the stored schema stays as it was. It then commits and flushes the `migrate` frame, rebuilds the table's `DbSnap` and indexes from the current rows, and runs a checkpoint at a cut at or above the `migrate` frame before anything else is written.
- **Rebuild fence**: replay rebuilds a table at every rebuild `migrate` frame it applies above the cut (a step the openability budget counts), and if it applied one, or a migration that removed the last structure of a kind (section 15.2), `open-end` runs the checkpoint of step 4 before the handle accepts writes. A frame of the new width is therefore appended only after a published checkpoint holds the rebuilt table, so replay never applies a row of the new width to a table of the old one, however often the open crashes. An alter-table operation in `db.store` would remove the rebuild; it is a possible request to the AlienDB owners, not a dependency.
- **Sync fence**: migrations run before any sync request is accepted, so no pass spans one; afterwards, messages carrying another fingerprint are rejected (section 9.9).

### 6.10 Storage contract

The engine performs no I/O. Each shell provides a *storage adapter* that performs the file operations the engine requests and reports their outcomes. The guarantees of sections 6.4 to 6.9 hold for every adapter that meets this contract under the crash model of the database's durability class:

- **S1 Files**: a database is a set of named files: `genesis.adms`, `manifest.0`, `manifest.1`, `seg-<c>-<n>.adms` and `log-<k>.adml`, plus adapter-private files the engine never names. The adapter creates, writes at offsets, appends, reads ranges of, lists and deletes them on the engine's requests, reports every failure, and never modifies a file on its own.
- **S2 Ordered appends and flushes**: appends to a log take effect in LSN order, each frame completely before the next begins. A flush succeeds only when every byte written to the file before the flush began survives the class's crash model, including, for a new file, its directory entry (so no separate directory operation exists). Its reported boundary is the highest LSN up to which every frame was completely appended before the flush began; a short or failed append fails that flush and every later one of the same handle, which the shell reports as `persist-failed`. A failed flush is a storage device error, outside every class's crash model: after one, the adapter keeps the database read-only for the rest of the boot (or until it is destroyed, where the boot cannot be identified) and states the residual risk ([`alien-db-mobile-storage-design.md`](alien-db-mobile-storage-design.md), section 6.4). For failures other than a failed flush, a later open, once S5 has fenced the old writer, flushes the recovered logs as a new recovery barrier, and that barrier never extends past the first invalid frame, because recovery stops there (section 6.7).
- **S3 Manifest slots**: a slot is written in place and then flushed; a crash during the write can leave that slot torn, which its CRC32C detects, but never affects the other slot.
- **S4 Creation**: the engine's `create` request carries the creation parameters (the durability mode, the adapter's class, absent for `none`, and the heap budget), which the adapter has admitted as in S7; the engine validates the app's schema and options, checks that the empty database's mandatory open peak fits the budget (else `capacity-exceeded`, before any file exists), and, with shell CSPRNG bytes, produces the initial files (the genesis segment, both manifest slots with slot 0 valid at generation 1 listing the genesis segment and an empty active `log-1`, slot 1 invalid, and `log-1`). The adapter writes them under a name that holds nothing, never replacing an existing entry (it fails with `exists`), and reports `created` only once the complete initial state survives the crash model; only then does the engine open the database. After a crash during creation, the name holds either nothing openable (the adapter removes the partial state at the next lifecycle operation on that name that may write, touching only entries it created; a read-only open of a weaker adapter writes nothing and leaves it) or the complete initial state, which the adapter exposes again only after making all of it durable. A name whose files exist but whose slots are missing or invalid never enters creation: its open fails with `database-corrupt`.
- **S5 Lifecycle exclusion**: creation, opening (until the close fence of section 6.12 or the trap drain of section 5.6 ends), destruction (S9) and the cleanup of an interrupted one of these are mutually exclusive per database name, across processes and threads; a conflicting operation fails with `locked`. Before an operation may read, write or reuse a name, every storage effect of any earlier operation on it, including one whose process died, has either taken effect or can no longer take effect.
- **S6 Deletion**: the engine asks to delete only obsolete files (section 6.7), including files that no manifest ever listed and the files of an abandoned checkpoint attempt (after that attempt's outstanding writes are settled or cancelled), and only once a manifest that does not list them is durable (the newest published one, or at open the selected one after its flush) and no live or pinned state references them.
- **S7 Open handshake, free space and memory**: an open starts with `open-select`, which carries only the two manifest slots (a bounded allocation) and returns the selected slot's creation parameters: the durability mode, the durability class and the heap budget, which the selected slot holds authoritatively. The adapter then admits the open only if that budget fits the process's or Worker's remaining memory budget, determines its own class for the database (making no probe for a `none` database), and only then sends `open-begin` with the class, the open options and the migration steps; nothing else is allocated before that. Every load plan reads `genesis.adms`, whose copy of the creation parameters, like any copy in checkpoint segments, must equal the selected slot's, or the open fails with `database-corrupt`. Every request that can allocate storage carries the adapter's current free-space figure (section 6.11), and a quota or `ENOSPC` failure is reported as a failed write.
- **S8 Durability classes**: an adapter has one of two classes for a database:
  - *power-safe*: flushes survive process termination, OS crashes and power loss;
  - *termination-safe*: flushes survive termination of the process that wrote them (on the Web, of the Worker and its page) but not OS crashes or power loss.

  A database's class is fixed at creation (the creating adapter's class) and recorded as a creation parameter; it is the only guarantee the database ever offers. An adapter of a stronger class opens it with its recorded guarantee unchanged. An adapter of a weaker class opens it read-only and writes nothing (no flush, publication or deletion), reporting `durability-degraded`, or fails the open with `durability-unavailable` when the open options require a writable handle. Section 6.7's guarantee, P6, group binding (section 9.2) and the benchmark labels use the recorded class. A `none` database has no class: it makes no durability promise, and its opens skip the class check and every probe. The intended platform mapping, provisional until gate G-ADAPTER, is power-safe for Android (`fdatasync`) and for Apple platforms when `fcntl(F_FULLFSYNC)` works, and termination-safe for OPFS and for Apple platforms without `F_FULLFSYNC`.
- **S9 Destruction**: `destroy(name)` runs under the lifecycle exclusion of S5 and needs an adapter of at least the database's class (else `durability-unavailable`); a database with no valid slot is destroyed under the adapter's own class. It first makes its intent durable (an adapter-private record that also holds the database's class), then deletes the database and its adapter-private files, and returns only once nothing openable survives under that name in that class's crash model. After a crash before the intent is durable, the database may still be intact and opens normally; after it, the next lifecycle operation on the name finishes the destruction first, at the class the intent records, and an adapter weaker than that class neither exposes nor reuses the name (`durability-unavailable`). It is the supported recovery for a database that fails to open or that the app no longer needs: it removes everything, including local-only tables and vectors, and replicated rows come back only by syncing a new database.
- **S10 OS backups**: native adapters keep databases out of OS backups using each platform's documented exclusion (`NSURLIsExcludedFromBackupKey` on iOS, `<data dir>/no_backup/` on Android; section 9.3 and [`alien-db-mobile-storage-design.md`](alien-db-mobile-storage-design.md) section 6.7).
- **`none` mode**: every flush that sections 6.4 to 6.10 require is replaced by the completion of the write itself, so a publication is a completed slot write and S6 applies once the manifest's write has completed; creation still never replaces an existing entry, but nothing survives a crash, and an open of a damaged `none` database fails with `database-corrupt` once surviving records or evidence of use remain (after which the app destroys and recreates it; an unopened `none` creation that lost both records is indistinguishable from an interrupted creation and returns `not-found`).

How each platform meets S1 to S10 (storage-root durability, edition layout, locks and the fencing of a dead owner's effects, Android mount allowlisting, the Apple `F_FULLFSYNC` spike, OPFS handles and quotas, backup exclusion, process and Worker memory caps, and each shell's trap drain) is specified in the approved storage-adapter design ([`docs/designs/db/alien-db-mobile-storage-design.md`](alien-db-mobile-storage-design.md), gate G-ADAPTER closed). Wave 1 builds the engine against an in-memory adapter and a fault-injecting test adapter that implements S1 to S10 under each crash model of section 6.7, including reordered completions of in-flight operations.

### 6.11 Maintenance, admission control and capacity

- **Budgeted steps**: checkpoint encoding, delta flushes, merges, search re-indexing, and vector promotions and rebuilds run as `maintain` requests with a work budget; the shell schedules them when idle and never inside a search request. Rebuild migrations (section 6.9) run at open, counted as one indivisible step.
- **Admission control** (hard limits, tracked by engine counters, checked before any state changes):
  - Staged frames (section 6.4).
  - Search delta: the threshold (4,096 documents or 4 MiB, fixed by the format version) plus one maximum write batch.
  - Vector delta: the threshold (section 8.2) plus one maximum write batch.
  - Rows per table: at most `2^31 - 1`.
  - Logs and segments: the operating limits of section 6.6.
  - Estimated heap bytes of rows, registers and fingerprint trees, segments, deltas, vector shards and the flat vector delta, retained snapshots (the unflushed-snapshot queue and checkpoints), the measured peak of the largest single shard build with the old shard still live (section 8.5), the transients of the largest admitted query (section 6.2), the state of running sync passes (section 9.6), and exchange buffers: at most the database's recorded budget minus collector headroom.
  - Storage reserve, kept as one ledger for admission and for the dispatch of every `maintain` step, counting each byte once: every request that can append or allocate (`write`, every frame-producing sync operation including `sync-create-group` and `sync-join`, and `maintain`) carries the adapter's current free-space figure (section 6.10, S7). The *available space* is that figure minus every staged frame not yet appended and every write in flight. The *reserve* is the cost of the mandatory sequence that would follow, priced conservatively and never negative: the unwritten remainder of the checkpoint attempt in progress, if any (it encodes an older cut, so its own cost is what remains), plus a full checkpoint of the larger of the resulting state and the state a crash may recover (the state at the durable frontier, until the frames that shrink it are durable) next to the files it replaces, plus a log rotation, with no credit for space the attempt may later free; when a maintenance step is dispatched, its bytes move from the reserve to the writes in flight. A frame producer is admitted only if the available space covers its frame plus the reserve. A `maintain` step that starts a checkpoint is admitted only if the available space covers that checkpoint's whole estimated size, and one that continues an attempt only if it covers the attempt's unwritten remainder; otherwise the attempt is abandoned and `maintain` returns `storage-full`. A refused request gets `maintenance-required` when a dispatchable reclamation sequence closes the shortfall (deleting eligible obsolete files under S6, continuing the checkpoint attempt, or starting a checkpoint that drops old logs), and `storage-full` when none does. A checkpoint attempt that can no longer proceed is abandoned before its publication; its files become obsolete once its outstanding writes are settled or cancelled. Space freed by a deletion is credited only once the deletion has completed. An open checks the peak of its own sequence of mandatory transitions the same way and is read-only when it does not fit (section 6.8).
  - When a limit would be exceeded, `write` and merging `sync-step` requests fail with `maintenance-required` if maintenance can free the capacity (the shell then runs `maintain` until the counters fall below their low-water marks), or with `capacity-exceeded` if the database itself would be too large for its recorded budget.
- **Openability**: per-target budgets are set from the Wave 0 spike (section 15.1). Each database's heap budget is fixed when it is created (the target's per-database default, or a smaller value the app chooses), recorded in the genesis segment and in every manifest slot, which `open-select` reads (section 6.10, S7), and used by every open; admission always charges that budget, so a database is never reopened under a smaller one. Admission counts the peak of every indivisible step the database may later need (a replay frame, a replayed rebuild migration, a checkpoint chunk, the largest shard build at open), not only the steady state, so a database that a target opened stays openable there under its recorded budget, whenever the adapter admits the open (section 6.10, S7). A later SDK release whose estimate for a writable open of an existing database exceeds its recorded budget opens it read-only, reporting `capacity-exceeded` for writes, if its read-only replay fits the budget (`load` enforces that, section 6.8), so the app can read what it needs before destroying and recreating it; otherwise the open fails with `capacity-exceeded` before anything is written. On `wasm32` the budget sits under the 256 MiB linear-memory ceiling of the database's own instance (section 5.6) with collector headroom.
- **Sync groups**: a replica that cannot hold the group's dataset returns `capacity-exceeded` from `sync-step` and stays consistent; partial replication is a non-goal.

### 6.12 Live queries

- `subscribe(query)` registers a `query`, `search` or `vector-search` request, evaluates it on the published snapshot, and returns its id, the snapshot id and the initial result.
- **Invalidation** is conservative: every publication (local commits and sync merges) flags every subscription on a table it wrote (any column), and every index installation (a search delta flush, merge or re-index, or a vector rebuild) flags every subscription that uses that index, since approximate vector results may change.
- **Re-evaluation**: flagged subscriptions are re-evaluated within a work budget, and the flag is cleared only when the SHA-256 digest of the encoded result equals the last delivered one (for unrelated results a digest match has probability about `2^-256` per comparison, and would hide one change). When the budget runs out or a re-evaluation fails, the flag stays set.
- **Delivery**: every response lists the ids whose flag is set; after every publication and index installation the shell issues a `poll` request, so changes reach observers without waiting for app calls. `subscription-result(id)` returns the result on the current published snapshot and clears the flag. Results reflect published (in `full` mode, durable) state only.
- **Bounds and close**: flags, not events, are kept, so memory stays bounded; `unsubscribe` frees a slot. A clean close is a fence: the wrapper stops dispatching new app calls while the storage completions (persistence and manifest reports) keep flowing; under the lock, it lets maintenance in flight finish or abandons it safely (a checkpoint attempt whose manifest has not been written is abandoned, and its files become obsolete; a manifest write in flight is awaited until its report), waits until every staged transaction is settled by the commit protocol (section 6.4), and in `normal` mode flushes the published but unflushed frames (`none` mode never flushes). A failed final flush is returned to the close caller as `durability-lost` and emitted to the still-open observers. Only then does `adm_close` drop all subscriptions, the platform wrappers end their observation streams, and the shell closes the files and releases the lock.

### 6.13 Segment-backed rows and runtime request R2 (Wave 6)

- Heap-resident rows make open time and memory grow with the row count (expected losses in section 12.5). Wave 6 moves cold rows into a primary-key-sorted row segment, with `DbSnap` as the memtable of recent writes. The `db.aql` row-list operators work on any row list, so only the access paths need a row-source interface (AlienDB owners) or mobile access paths over the merged view; benchmarks of the fallback never inherit claims made for the interface.
- **R2, external byte views** (runtime owners): a read-only view of host memory (for example a memory-mapped segment) usable by the pure `bytes-*-at` readers. It needs an owner-defined contract: immutable backing for the view's lifetime, pin and release across queries and collections, replacement after checkpoints, and I/O-error behavior. Until R2 is approved and tested, segments are read into heap byte strings. Sealed segments cannot be read in place (section 10).

## 7. Instant Search (Search-as-You-Type)

### 7.1 Requirements

- Per-keystroke queries over 100,000 records return the top 20 results within the targets of section 12.3 on physical devices.
- Results are exact with respect to sections 7.2 to 7.4 and equal a brute-force oracle (section 7.7).

### 7.2 Text normalization (fold v1)

Applied identically at index and query time, in this order:

1. Decode UTF-8; invalid UTF-8 is rejected at the write boundary and in queries.
2. Drop combining marks `U+0300` to `U+036F`. No other Unicode normalization is applied.
3. Fold with the versioned `fold-v1` table: ASCII uppercase to lowercase, and the letters of Latin-1 Supplement (`U+00C0` to `U+00FF`) and Latin Extended-A (`U+0100` to `U+017F`) to lowercase base letters, with `ß` to `ss`, `æ` to `ae`, `œ` to `oe` and `þ` to `th`. The table is checked in as code with conformance vectors shared by every target.
4. Token characters are ASCII letters and digits plus every code point at or above `U+00C0` outside the separator set (`U+00D7`, `U+00F7`, `U+2000` to `U+206F`, `U+3000` to `U+303F`, `U+FE30` to `U+FE4F`, and the punctuation of `U+FF00` to `U+FF65`); everything else separates tokens. No Unicode category table is used, which keeps the size cost to the fold table; scripts without spaces index a whole run as one token.
5. Lengths, including prefix lengths, are counted in code points after folding.

**Supported equivalence**: a letter of ASCII, Latin-1 Supplement or Latin Extended-A matches whether it is written precomposed or as a base letter followed by marks from `U+0300` to `U+036F`. Other precomposed letters (for example Latin Extended Additional, `U+1E00` to `U+1EFF`) are not folded in `fold-v1`, so their precomposed and decomposed spellings do not match. An empty query returns no results.

### 7.3 Scoring

For a query token matching term `t` in document `d`:

- `score(t, d)` is the sum, over the search fields `f` with `tf_f > 0` in ascending field id, of `w_f * idf(t) * tf_f * (k1 + 1) / (tf_f + k1 * (1 - b + b * len_f(d) / avglen_f))`, with `k1 = 1.2` and `b = 0.75`. Fields with `tf_f = 0` contribute nothing. When `tf_f > 0`, `len_f(d) >= 1` and `avglen_f >= 1 / N > 0`, so every term is finite.
- `idf(t) = ln(1 + (N - n_t + 0.5) / (n_t + 0.5))`, the always-positive form Lucene uses. `ln` is one deterministic pure `f64` routine in `lib/db_mobile` (argument reduction by the binary exponent and a fixed polynomial evaluated in a fixed order), not a platform math library; the engine and the brute-force reference (section 7.7) share only this routine and the normalization, and keep their traversal and statistics independent.
- `N` is the number of live documents in the table (admission control caps a table at `2^31 - 1` rows); `n_t` the number of live documents containing `t` in any search field; `tf_f` the frequency of `t` in field `f`; `len_f(d)` the field length after the norm codec; `avglen_f` the mean of the codec-decoded field lengths over live documents.
- Field weights `w_f` are `f64` values in `[0, 1000]`, fixed by the table's search definition; with these bounds and decoded lengths below `2^24`, every score is finite.
- **Norm codec** (integer-exact): lengths 0 to 127 are stored as themselves. A length `n >= 128` with `e = floor(log2 n)` and `m` the three bits just below its leading one bit is stored as `b = min(255, 128 + 8 * (e - 7) + m)` and decoded as `(8 + m) * 2^(e - 3)`; byte 255 also stands for every longer length. Every score uses decoded lengths.
- All arithmetic is `f64` in the order written; the document score sums token scores in query order.
- **Order**: score descending, then static rank (section 7.4), then primary key ascending.

### 7.4 Query semantics

- Tokens are produced as in section 7.2. Every token but the last must match a term exactly. The last token is a prefix unless the query ends with a separator; an option makes every token a prefix.
- A document matches when every token matches some term in some search field.
- An exact token scores `score(t, d)`.
- A prefix token of 3 or more code points scores the maximum of `score(t, d)` over the terms `t` with that prefix that `d` contains, so one prefix cannot accumulate many expansions.
- A prefix token of 1 or 2 code points is a filter and scores 0. A query whose only token is such a prefix therefore orders all live matching documents by static rank, then primary key.
- **Static rank**: a nullable `i64` column chosen per table with a direction (default descending, for example recency), nulls last; without one, the default is the sum of the document's decoded search-field lengths, ascending (shorter documents first).
- **Unranked matches**: `search-matches(query, k)` returns the first `k` matching primary keys in ascending order, with the same match predicate and no scoring. Apps use it for filters, and the matched benchmark arms use it (section 12.3).

### 7.5 Index structures

- **Search segment** (immutable, read in place):
  - A sorted term dictionary in front-coded blocks of 16 terms with a block index, so a prefix maps to a contiguous term-ordinal range by two binary searches.
  - Postings per term: delta-varint document ordinals, each with a field bitmask and one frequency per set field.
  - A document table: ordinal to primary key, static rank, and the encoded length of every search field, plus a reverse index (primary keys in sorted order with their ordinals). A key's current incarnation is found by looking it up in the live segments' reverse indexes and the delta, so a cutover never updates a global map for the documents that survive a replacement; the reverse index is built and charged with its segment.
  - Prefix postings for every 1- and 2-code-point prefix (ordinals only), as SQLite FTS5 prefix indexes do.
  - For each such prefix, the ordinals of its 200 best documents in static-rank order (section 7.4).
  - *Binary layout and per-segment bounds (`ADMF` v1 / `ADMD` v1)*: an `ADMF` v1 payload uses an 88-byte 8-byte-aligned header (binding `tid`, `def-version`, and `seg-id`), an 8-byte-aligned document table (`stride = 24 + align8(nfields)`, i.e. 32 bytes for 1..8 fields and 40 bytes for 9..16 fields), 4-byte-aligned 12-byte block-index records (`off:u32, len0:u32, hdr0:u8, ecnt:u8, pad[2]`) and 28-byte prefix-index records, and a trailing Castagnoli CRC32C. Single segments are capped at 64 MiB (`ADMS-MAX-PAYLOAD-BYTES`), `floor((64 MiB - 92) / stride)` documents (up to 2,097,149 for 1..8 fields and 1,677,719 for 9..16 fields), 4,000,000 distinct terms, 1,000,000 1/2-code-point prefixes, 1 MiB per term (`MAX-ROW-BYTES`), and per-field term frequency <= 4,194,304 (`SEARCH-DELTA-MAX-BYTES`); `search-merge-budgeted` enforces doc, term, prefix, and conservative subadditive 64 MiB ADMF byte upper bounds so every merged output segment remains encodable, and `search-seg-open` verifies exact term-to-prefix consistency in place while `search-index-reopen` materializes into in-memory `SearchSeg` structures until Wave 2 wires direct `SearchSegView` query execution.
- **Delta**: documents written since the last checkpoint, in a small mutable structure (threshold 4,096 documents or 4 MiB, fixed by the format version).
- **Deletes**: a deleted-ordinal bitmap per retained segment; an update is a delete plus an insert.
- **Live statistics**:
  - `N` and the per-field length sums are updated on every insert and delete.
  - `n_t` is the sum of segment and delta document frequencies minus a per-term adjustment that a delete increments for each term of the deleted document (the engine re-tokenizes the old row, which it still holds).
  - Checkpoints persist the bitmaps and the per-term adjustments of each retained segment in its deletion segment; replay of later deletes updates them; merges that drop deleted documents fold their adjustments away. Statistics are therefore bit-identical across reopen without rescanning postings.
- **Layout replacements**: a merge (tiered: four segments of similar size, budgeted and deterministic) or a checkpoint's delta flush replaces input segments or delta documents by a new segment. An input belongs to at most one replacement at a time, from the build's first pin until its installation or discard; a build over an input that another replacement holds waits and, once the holder is installed or discarded, selects its inputs again from the current layout, so no output is ever built against retired incarnations. Each is built from a pinned snapshot and installed at a checkpoint with cut `L` (section 6.6), under one rule:
  - *Document incarnations*: every indexed document is identified by its segment and ordinal (a delta document by its delta position), never by primary key alone, so a delete always names the exact incarnation it removes, even when the same key was re-inserted since.
  - *Persisted form*: every delete in `(S, L]`, where `S` is the build's pinned snapshot (so deletes made while the build runs are included), whose incarnation lies in the replaced inputs is applied to the new segment (mapped to its ordinals) before it is encoded, so the checkpoint represents exactly the state at `L`.
  - *Live installation*: at publication, each delete above `L` that targets an incarnation in the replaced inputs (a segment ordinal, or a delta position flushed into the new segment) moves to the new segment: its deletion bit and its per-term adjustments are re-keyed to the new segment's ordinal and adjustment record. The live totals do not change (the delete was counted once when it happened), and the next checkpoint persists the moved adjustments with the new segment, so statistics stay bit-identical across that checkpoint and reopen.
  - *Bound*: from the start of the checkpoint that carries a replacement, the search-delta counter (the same one the definition-change rule below uses) also charges every change to a visible row of the affected table, and the engine records the incarnations in the replaced inputs that those changes delete, so the live installation walks only that record and its remapping is bounded by the delta limit. Before that checkpoint starts, a build that accumulates too many later deletes is discarded; once its manifest names the replacement, it is never discarded.
- **Index generation**: a counter that increases whenever a delta flush, a merge installation, a re-index or a checkpoint changes the physical layout.
- **Definition changes**: a change of a table's search definition (fields, weights, rank column or direction, fold version) is published together with an *unavailable* state for that index, which excludes all of its old segments: search requests on it fail with `index-unavailable` until the engine has re-indexed the table from its rows in budgeted `maintain` steps and installed the result. The rebuild reads a pinned snapshot at `S` and builds segments `B`. While it runs, the engine keeps a *re-index journal*: a persistent map from each key of the table written after `S` (inserted, replaced or deleted, by a local write or by a `sync-merge` that changes a visible row) to the LSN of its last write. It is part of every snapshot, so the journal as of a snapshot shows exactly which keys were written between `S` and that snapshot, and when last; it is counted by admission control and never forces a restart. The result is installed by a checkpoint with cut `L >= S`, in two parts like every layout replacement:
  - *Persisted form*: for every key in the journal as of the checkpoint's snapshot at `L`, remove its incarnation in `B` (if any) and index its row at `L` (if live) into a delta segment `D` written with the checkpoint, so the checkpoint holds exactly the index at `L`.
  - *Live installation*, at the quiescent point `M`: for every key whose journal LSN as of `M` is above `L`, remove its incarnation in `D` if the journal as of `L` holds the key, and in `B` otherwise (if any); then index its row at `M` (if live) into the live delta. A `B` removal at `M` re-tokenizes the key's row at `L`, which equals its row at `S`, since the journal as of `L` does not hold the key.
  - *Retention and bounds*: every removal re-tokenizes the removed incarnation's own row (the row at `S` for `B`, the row at `L` for `D`), so snapshot `S` stays pinned until the persisted form is encoded, and the checkpoint's snapshot at `L`, with its rows and journal, stays pinned until the live installation; both are charged as retained snapshots (section 6.11). Like every checkpoint that carries a layout replacement (a merge or delta flush as well as a re-index), the installing checkpoint starts only at a quiescent point (section 6.3), so no frame lies above `L` when it starts. From then on, every change to a visible row of an affected table (an insert, a replacement or a pure delete, by a write or a merge) increments the search-delta counter by one document and the search-field bytes of the rows involved, and adds the key to a separate post-cut key set, which the live installation walks instead of the whole journal; the counter only decreases at installation, after which it equals the live delta's documents and bytes, and a change that would exceed the delta limit fails with `maintenance-required`, which the shell clears by completing the checkpoint. The live installation and any replay of the frames above `L` therefore stay within the limit that admitted them. The live index then equals one built from the current rows, the journal is dropped, and replay after a reopen applies the frames above `L` to the index at `L` as ordinary writes. Checkpoints record the unavailable state, so recovery never serves old segments under a new definition: a writable open restarts the re-index from the rows, and a read-only open reports `index-unavailable` for that index. Vector column definitions change only by adding or dropping the column (section 6.9), whose shards are built at open (section 8.4); a change to one structure leaves every other structure's segments valid.

### 7.6 Query execution and caches

- **Exact evaluation**: candidates come from the postings of the query's rarest exact token (or prefix postings), are intersected with the other tokens, and every surviving candidate is scored exactly. Block-max pruning is not in v1; it may be added later only with an admissibility proof and exhaustive-versus-pruned equality tests.
- **Single short-prefix queries** use the per-prefix lists: the top `k` (`k <= 200`) of a query is the merge, in static-rank order, of each segment's live list entries and the delta's matches. This is exact while every segment's list either holds at least `k` live entries or covers all of that segment's matches; a segment that fails the condition is read through its prefix postings instead.
- **Keystroke cache**: a query reuses the previous query's work only when it targets the same table and search definition (by table id and definition version), the published snapshot id, the index generation and the options are unchanged, the normalized token lists differ only in the last token, both last tokens are prefixes of at least 3 code points, and the new one extends the old one. The cache keeps the candidates matching the other tokens and, for each segment and for the delta, the old prefix's term range; the new, narrower range is re-read from postings restricted to those candidates, so scores are recomputed exactly. Its size is bounded (default 64 KiB of candidates; larger candidate sets are not cached). Anything else recomputes from scratch.

### 7.7 Oracle and tests

- A brute-force reference implements sections 7.2 to 7.4 directly over all live rows, with the same norm codec, statistics and summation order. On the same target it must return the same identifiers in the same order with bit-identical scores across deletes, updates, delta flushes, merges, checkpoints, reopen and cache hits, and on edge cases (empty fields, maximum weights, saturated norms, null ranks). Same-target bit equality is a release gate. Cross-target bit equality is a diagnostic that the conformance suite reports, since code generation (for example fused multiply-adds) may differ between targets.
- `db.fts` is a second oracle for match sets only, on the subset where both tokenizers agree: single-field exact-token queries over text made of lowercase ASCII letters, digits and spaces, with `db.fts` stemming and stopwords off (`db.fts` treats `_` as a word character, while `fold-v1` separates on it).

## 8. Vector Search (Opt-In, Local Only)

### 8.1 Scope

- Vector columns are **local to each replica**: they are excluded from the replicated schema and never travel in sync messages, since apps usually compute embeddings on the device from the replicated text.
- A synced row received from another replica has no vector until the local app sets one; vector search only returns rows that have a local vector.

### 8.2 Representation and transactions

- **Domain**: dimensions from 1 to 4,096 and lanes with magnitude at most `2^30`, checked for stored vectors and queries alike, so squared norms (at most `2^72`) and every distance intermediate stay finite in `f32`.
- **Canonical value**: for the L2 and inner-product metrics, the vector's `f32` lanes as written; for cosine, the vector normalized once at write time by a fixed deterministic routine, indexed with the inner-product metric, so the stored lanes are canonical and rebuilds never re-normalize.
- **Sidecar** per vector column:
  - A map from primary key to the vector's location (a shard slot, or a delta position) and to its row incarnation token (below).
  - The main index: HNSW shards built with `hnsw-build-batch`, whose slabs hold the canonical lanes of their vectors (the only copy), and a per-shard deleted-slot set. Searches pass `hnsw-search-filtered-bitmap` an allowed-slot bitmap built per query from that set and any filter (an `O(n / 8)`-byte bitmap per shard); deletions never call `hnsw-delete`, which copies.
  - A **flat delta** of vectors written since they were last promoted: persistent chunks of 64 canonical vectors plus a deletion set, so a write copies at most one chunk (`O(64 x dimension)` lanes) and never a whole index; it is searched exactly by brute force.
- **Transactions**: a `write` that sets, replaces or clears a vector, or deletes its row, carries the vector operation in the same `ADML` frame as the row operation, so they commit, replay and recover together; within one transaction, a vector operation applies after any drop the row operation causes.
- **Incarnation tokens**: a vector belongs to the row incarnation it was set on, and is dropped in the same transaction (local, merged or replayed) when that incarnation ends:
  - `cell`-granularity synced rows: the token is the liveness version, which changes on a delete, an `upsert`, or a merged newer `alive` register (for example a remote delete followed by a re-insert); a column `update` keeps the vector.
  - `row`-granularity synced rows: the token is the row's digest, which every replicated write changes, so any replicated write drops the vector (conservative: the app re-embeds).
  - Equal-version forks (section 9.3): a merge that replaces any register of a row by a different value at an equal version drops the row's vector, since the winning incarnation may differ from the one the vector was set on.
  - Local-only tables: the token is a local counter that `insert` and `upsert` advance and `update` does not.
  - Writing only a vector changes no replicated register.
- **Promotion and rebuilds** (budgeted `maintain` steps, one indivisible shard build at a time):
  - *Promotion*: when the delta exceeds its threshold, a step pins the oldest delta entries up to one shard's capacity (a cut by write order, at most `S` entries, where `S` is the number of vectors whose padded slab, with its norm lane, fits the 16,777,216-lane limit and whose measured build peak fits the admission budget at this dimension), builds a new shard from them (the first shard of an empty index is created this way), and installs it at a quiescent point (section 6.3), atomically moving the promoted entries' locations to the shard and removes them from the delta. Entries after the cut stay in the delta for later promotions; entries replaced or deleted after the cut are marked in the new shard's deleted-slot set during installation. The threshold is `min(4,096, S / 2)`, so promotion always runs well before a shard's capacity is reached.
  - *Rebuild*: when a shard's deleted slots exceed a quarter, or adjacent small shards can be combined within the lane limit, a step rebuilds them from their live canonical lanes the same way.
  - Admission control (section 6.11) refuses writes with `maintenance-required` only when a promotion or rebuild step can lower the counter that is over its limit.
- **Shards**: each shard is one `HnswIndex` whose slab, including padding and capacity growth, stays below the 16,777,216-lane builtin limit, and whose measured build peak fits the admission budget with the old shard still live (`hnsw-build-batch` first concatenates the per-row byte strings into the slab and then builds the query forms and the graph, so the objects live at once differ by phase; admission charges the measured peak heap, including garbage not yet collected, not a sum of objects); a search queries every shard and the delta and merges their results.

### 8.3 Search, filters and hybrid ranking

- **One reporting kernel per column**: queries are validated like stored vectors and, for cosine columns, normalized by the same routine; in cosine columns a vector is accepted, as a query and at write, only if its squared norm computed in `f64` is at least `2^-100`, so normalization always yields finite canonical lanes; smaller ones, including zero vectors, are rejected with `vector-degenerate`. Shards and the delta only select candidates; every candidate is then re-scored by one scalar kernel over canonical lanes in a fixed order (L2: the sum of squared lane differences; inner product: `-dot`; cosine: `1 - dot` of the normalized lanes) before the final merge, and the `exact` scan uses the same kernel. A reported distance therefore does not change when a vector is promoted from the delta to a shard, or across reopen.
- `vector-search` returns the top `k` over the main shards (approximate, `efSearch = 64` by default) and the flat delta (exact), merged by distance, ties broken by primary key among the candidates the shards return (an approximate shard search can drop an equal-distance candidate before the merge sees it). The `exact` option orders by `(distance, primary key)` before truncating.
- Filtered search is approximate. Every returned item is live and satisfies the filter; recall at 10 is measured against exact search over the allowed set, across selectivities, updates and deletes. An `exact` option (and small allowed sets below a threshold) uses a flat scan of the allowed set.
- Hybrid ranking fuses the BM25 top 100 and the vector top 100 with reciprocal rank fusion (`aql-rrf`), ties broken by primary key.
- The logical vector state (primary key to canonical lanes) is exact and survives recovery; the graph is rebuilt, so approximate results can differ after a rebuild or reopen.

### 8.4 Persistence

- v1 persists the canonical lanes of live vectors (with their primary keys) in vector segments and **rebuilds the shards at open**; Wave 5 measures the rebuild, and section 12.5 accounts for it in cold-open results.
- **Recovery form**: `load` keeps each vector column's logical state (primary key to canonical lanes, from the vector segments and the replayed vector operations) in a compact recovery map, not in the online flat delta, so replaying vectors that were promoted several times without a checkpoint never meets the delta's limit. The map holds exactly the column's live vectors; `open-end` step 6 builds shards from it one at a time, removes each shard's entries from the map as that shard is installed, and drops a column's map once its shards are built. Admission control bounds the peak over that loop, across all vector columns (the built shards, the remaining maps at their measured per-entry cost, and the largest shard build), as part of openability (section 6.11).
- An HNSW snapshot codec and an in-place insert path need unexported parts of `db.vector`, so they are requested from the AlienDB owners (gate G-HNSW, section 15.2); they are never written against unexported fields.

### 8.5 Memory and admissible configurations

- 100,000 vectors of dimension 384 take 146.5 MiB as `f32` lanes alone, before padding, the graph and a rebuild's transient copies.
- Default vector-data capacities: **4 MiB on `wasm32`** (`VEC-DEFAULT-WASM32-CAP`, derived in Wave 5 by measuring full dense-vector build, adjacent-shard merge/rebuild, zero-copy checkpoint, and HNSW shard recovery peaks alongside 16 MiB of 4 KiB small-object co-resident database ballast and post-recovery GC churn with both the recovered sidecar and ballast pinned live and verified after churn under default 256 MiB compact/no-EH WASI across all dimensions 1 to 4,096) and **128 MiB on native targets** (`VEC-DEFAULT-NATIVE-CAP`); beyond the configured capacity, writes fail with `capacity-exceeded`.
- Capacity is charged per allocated shard slot as `16 * padded_row_width(dim) + 1,536` bytes (`padded_row_width(dim) = (dim + 8) & -8`, covering the canonical `4 * padded_row_width` HNSW slab plus multi-copy `hnsw-build-batch` / checkpoint / recovery transients and HNSW graph, primary-key vector, and HAMT `pk-map` metadata), and `4 * dim + 256` bytes per retained deleted flat-delta slot (`< shard_slot_bytes` so deletes, promotions, rebuilds, and recovery never increase charged bytes).
- **Shard size** is capped in Wave 5 at `min(8,192, floor(262,144 / padded_row_width(dim)))` vectors per shard (at most 1 MiB of canonical `f32` lanes per shard), so every indivisible `hnsw-build-batch` shard build, adjacent-shard merge, and single-step rebuild fits the admission budget with the old shard live across dimensions 1 to 4,096.
- Admissible Wave 5 benchmark configurations under the default capacities and per-shard limits: up to `36,000 x 128`, `23,000 x 256`, or `17,000 x 384` under the 128 MiB native default (with larger native sets such as `100,000 x 128` admissible when raising the native capacity budget explicitly), and up to `1,125 x 128` or `535 x 384` under the 4 MiB `wasm32` default with >= 16 MiB small-object co-resident database headroom (and larger `wasm32` configurations admissible when raising the `wasm32` capacity explicitly in vector-dedicated workers).
- A quantized follow-up (PQ8 or BQ1 from `vector_quant`, or an `IvfSq8Index` variant) needs its own design: where the original vectors live for re-ranking, and the budget for codes, codebooks and metadata.

## 9. Local-First Sync

### 9.1 Trust model and modes

- A **sync group** is a set of replicas that trust each other (one user's devices, or one app's users behind a trusted server). Any group member can write any register; the SDK does not defend against a malicious member, and with encryption a shared key gives group authenticity, not per-replica authority.
- **Modes** in this release plan (in each, two engines exchange reconciliation messages while both are reachable):
  - *Peer-to-peer*: over an app-provided channel that authenticates the peers.
  - *Trusted server replica*: a server runs the same engine and reconciles with each client like any replica; it can reject a malformed message as a whole.
  - *Relay*: a relay forwards the messages of an exchange between two reachable replicas. Without an approved `seal` composition, only a relay the app trusts with plaintext may be used.
- **Out of scope**: store-and-forward sync between replicas that are never reachable at the same time (it needs its own design), and server-authoritative reconciliation (a server that vetoes or rewrites client writes).
- **Provenance** is the host's job: the engine checks group binding, schema and structure (sections 9.8, 9.9), not who sent the bytes.

### 9.2 Group binding

- `sync-create-group` creates a 60-bit random group id; `sync-join(group id)` adopts one, and only on a database that has never been bound and whose register store is empty (no rows, including deleted ones). Both complete only once their `group` transaction is durable (in `normal` mode the shell flushes first). Membership checks and every sync answer use only a binding known to be durable: a binding whose `group` frame is staged, or awaiting its flush, or lies above the manifest's recorded frontier in a log that this open has not flushed (section 6.8), is unconfirmed, and such a replica answers every request with `unavailable`, a header-only refusal that discloses no group; `not-member` means the replica is proven unbound or bound to another group. Before the binding is durable, the engine neither accepts nor emits any sync rows or fingerprints (it answers requests only with the header-only refusal `unavailable`), so a binding that a peer has seen cannot be rolled back by a crash that the database's durability class covers (section 6.10, S8). Binding is permanent in v1: to leave or switch groups, the app creates a new database (there is no way back to an unbound state).
- Every message carries the group id, and the engine rejects any whose group id differs from its own. Independent groups collide only if two random 60-bit ids coincide.

### 9.3 Replica ids

- Each database has a 60-bit random replica id from shell CSPRNG bytes, recorded in its genesis segment (section 6.6). The id breaks ties between equal hybrid-clock times and labels writes for diagnostics.
- **Uniqueness is not required for correctness.** Crash recovery, and copies of a database directory made outside the SDK, can leave several databases writing under one id. v1 supports no copying of databases: it has no import or export operation, and native adapters keep databases out of OS backups (section 6.10, S10; the storage-adapter design specifies how and checks whether device-to-device transfers honor it); the Web adapter cannot exclude OPFS data from browser-managed copies. A copy made outside the SDK is unsupported: it can fail to open (for example with a listed segment missing), and the guarantees of section 6.7 do not cover it. Sync is the supported restore path, and it restores only the replicated state that a peer retains (not local-only tables or vectors). Whenever copies do open, sync still converges (section 9.7), because reconciliation compares states rather than per-replica counters. Two such databases can produce equal versions for different values, which the merge order breaks deterministically (section 9.5).

### 9.4 Hybrid logical clock

- An HLC value packs 44 bits of milliseconds since the Unix epoch and a 16-bit counter into 60 bits; `pt` is the request's wall-clock time. The full value `(l, c)` is the local clock.
- **Local event**: `l' = max(l, pt)`; the counter becomes `c + 1` if `l' == l`, else `0`.
- **Receive** of a remote stamp `(lm, cm)` with `lm <= pt + max-skew` (default 24 hours): `l' = max(l, lm, pt)`; the counter becomes `max(c, cm) + 1` if `l' == l == lm`, `c + 1` if only `l' == l`, `cm + 1` if only `l' == lm`, else `0`. A message folds this rule once, over its largest non-quarantined stamp.
- **Overflow**: a counter above `0xFFFF` advances the milliseconds by one and resets the counter.
- **One validity ceiling** `C = 2^44 - 2^36` milliseconds (about the year 2525) applies to every stamp.
  - A message containing a stamp at or above `C` is rejected in every mode.
  - A local event or write version that would reach `C` fails with `clock-exhausted`, atomically for the whole transaction, so every stamp a replica emits is importable by every peer. The last valid stamp `(C - 1, 0xFFFF)` is reachable (by a clock at or after the year 2525, or one set that far ahead), and no further local write can mint a greater version for a register holding it: the next local overwrite fails with `clock-exhausted` (merges can still replace it under the merge order), which the tests check by emitting that stamp locally.
  - Clock arithmetic never fails a valid message, in either mode (after the strict option's skew check has accepted it): if the receive rule would reach `C`, the local clock keeps its value and the message's rows are still merged.
- **Far-future quarantine**: a valid stamp with `lm > pt + max-skew` never advances the local clock. Its rows are merged (convergence), and the publication of the merging transaction reports a nonfatal `clock-skew` diagnostic (section 9.6) so the app can surface a misconfigured device. A strict option rejects such messages instead, which can stall convergence until clocks are fixed; the check covers only incoming registers that would change the newest staged state (a returned row that carries this replica's own earlier far-future stamp, unchanged, is not rejected for it), and it is made only when a register-changing merge is staged, so the resubmission of the same request or response after an `again` (section 9.6), whose rows then change nothing, is answered without checking skew again, even if the wall clock moved backward.
- **Write versions**: an operation writes all its registers with one version `(max(local event, successor of h.hlc), self)`, where the successor of `(l, c)` is `(l, c + 1)` with the overflow rule and `h` is the highest version among: in `cell` granularity, the registers the operation overwrites and the row's liveness register; in `row` granularity, the prior row register. The write therefore supersedes exactly those registers, even when one holds a quarantined stamp, without moving the local clock.
- **Persistence**: every `write` and `sync-merge` frame and every checkpoint records the full local clock `(l, c)` after the transaction, and recovery restores it from those records only, never from register versions. A restart within the same millisecond therefore continues the counter, and quarantined stamps never advance the clock.

### 9.5 Row model and merge

- **Row identity**: a synced row is identified by its table and primary key. The primary key is not a register: no operation writes it, and a delete leaves it in place.
- **`cell` granularity**: the row is a set of registers in the register store (section 6.3): one liveness register (`alive` or `deleted`) and one per synced non-key column. Each register holds a value and a version `(hlc, replica)`.
- **Operations** (one version per operation, section 9.4):
  - `insert` and `upsert` write every register (liveness `alive`, every column).
  - `update` writes the listed column registers and requires the row to be visible locally.
  - `delete` writes liveness `deleted` and every column register to a distinct `ERASED` marker, which is not a user value and is valid in every non-key column.
- **Merge** keeps, per register, the greatest in the total order `(version, rank, canonical value)`. The rank makes deletes win ties: `deleted` ranks above `alive`, and `ERASED` above every user value. The canonical value is the encoding that digests also use (section 9.6), so equal logical values always compare equal. Equal versions with different values arise only from databases sharing a replica id (section 9.3), and the total order keeps that case convergent. A register missing because its column was added later reads as `null` at the bottom version (section 6.9).
- **Visibility**: a row is visible when its liveness register is `alive`. A concurrent `update` never resurrects a deleted row; an `upsert` (local or remote) or a remote `insert` resurrects it only if its `alive` liveness register wins the merge order against the `deleted` one.
- **Reading a visible row**: with liveness version `a`, a column reads as its register's value when that register's version is at least `a`, and as `null` otherwise. Every `insert` and `upsert` writes every column it knows at `a`, and every later write has a higher version (section 9.4), so a lower version can only belong to a column added by a later migration (its bottom `null`, or an `ERASED` written by a replica that deleted an older incarnation after migrating); reading it as `null` is the value the migration defines.
- **Visible rows are complete and valid**: rows are always transferred and merged whole (section 9.6), so every column of a visible row reads either a value written at version `a` or later by an operation that validated it, or `null` in a nullable column added later (section 6.9 allows only nullable additions). It never reads `ERASED`: an `ERASED` register at version `v >= a` was written by a delete that also wrote liveness `deleted` at `v`, which would win the liveness register either because `v > a` or, at `v == a`, by rank.
- **Logical erasure only**: a delete erases, in the merged state, every register value its version supersedes. It is not physical or secure deletion: superseded values can remain in log frames, older segments, retained snapshots and copies made outside the SDK until those are reclaimed. A value written concurrently at a higher version stays stored but invisible in the deleted row until a later delete or reinsert overwrites it.
- **`row` granularity**: one register holds the whole row: liveness, and for a live row the tuple of non-key column values (a deleted row's register holds no tuple). Every operation, including `update` (which merges the listed columns into the current row locally), writes the whole register, and ties use the same rank (`deleted` above `alive`, then encoded value). Concurrent operations resolve to one whole row, so multi-column invariants hold; a concurrent `update` after a `delete` resurrects the row (the later version wins).
- **Tombstones**: v1 never discards deleted rows, so a delete is never undone by an older write, however long a replica was offline; only newer writes, by the rules above, can bring a row back. Collecting tombstones needs a future causal-stability protocol and is out of scope.
- **Metadata cost**: about 8 to 16 bytes per synced register, a 15-byte row digest and the row's share of the fingerprint tree (section 9.6), measured in Wave 4; `row` granularity stores one version per row.

### 9.6 Reconciliation

- **Row digest**: for every synced row (visible or deleted), a 120-bit digest of its logical state: the first 120 bits of the SHA-256 of the canonical encoding of the table id, the primary key and every register whose version is above the bottom, held as two 60-bit fixnums. The canonical encoding is the one the merge order uses (section 9.5): a register at the bottom version contributes nothing, and a `row`-granularity tuple drops all trailing `null`s, whatever wrote them. Equal logical states therefore have equal digests, and a column addition changes no digest.
- **Key order and prefixes**: within a table, rows are ordered by `mix(pk)`, a fixed bijection of the 61-bit key space (multiplication by an odd constant followed by an xor-shift), so sequential keys spread evenly. A prefix names an aligned range of mixed keys: 15 levels of 4-bit digits, then one level of 1 bit, so a prefix has 16 children, or 2 at the last level.
- **Fingerprint tree**: per synced table, a persistent path-compressed radix tree over mixed keys with leaves of at most 64 (mixed key, digest) pairs (a leaf splits when it would exceed 64 rows; siblings merge back when their total falls to 32; interior nodes exist only where at least two children are nonempty, so the tree has at most two nodes per leaf whatever the key distribution). Each node stores the row count and the XOR of the digests in its range. The count and XOR of **any** prefix, empty or not and whatever the tree's shape, follow from the tree in `O(depth)`. Writes, merges and replay update the nodes on a row's path; checkpoints persist the tree; admission control charges its actual node count.
- **Roles**: an exchange is run by a **requester** against a **responder**. The responder is stateless: it answers each request from its own state. Either replica can be the requester; in client-server mode the client is, so a server keeps no per-client state.
- **Requests** (`ADMC` protocol version 1): a header (group id, schema fingerprint, protocol version and request id) and items, each one of:
  - `roots`: the responder's row count and XOR for every synced table;
  - `children(table, prefix)`: the count and XOR of every child of the prefix, empty children included;
  - `keys(table, prefix)`: all of the responder's (mixed key, digest) pairs in the prefix if there are at most 64, otherwise `too-many`;
  - `rows(table, prefix, after)`: the responder's complete rows (every register) in the prefix, in key order, with mixed keys above `after` (omitted on the first page);
  - `rows-for(table, keys)`: for at most 64 listed keys, in key order, the responder's complete row or an `absent` marker;
  - `push(table, rows)`: complete rows for the responder to merge.
- **Responses**, including `busy` and error answers, echo the request's id, group id and schema fingerprint as correlation fields, whatever the responder's own (so an unbound or foreign responder never discloses its group); a `schema-mismatch` answer also carries the responder's own fingerprint, and answers with items also echo each answered item's kind, table and prefix. Validation follows one precedence rule for every responder, read-only ones included, in three stages: first, for a structurally valid header and before the payload is decoded, an unconfirmed binding (`unavailable`, section 9.2), group membership (`not-member`), the schema fingerprint (`schema-mismatch`) and a read-only handle (`read-only`); then the payload is decoded and validated (sections 9.8 and 9.9), and a malformed payload ends the pass with `protocol-error` with nothing merged; finally, only for valid pushes that would stage a register-changing merge, the merge refusals (`clock-skew` under the strict clock option, `busy`, `storage-full` and `capacity-exceeded`), so a query-only request is never refused for a merge it does not make. `push` items come first in a request and are never answered `retry`, since they are merged before any answer is built. A `rows` or `rows-for` answer that reaches the response limits answers a key-order prefix of its keys (rows and `absent` markers) and marks the rest `more`. The first query item of a response is always answered, with at least one row for `rows` and `rows-for` when any remains (a row is at most 1 MiB); a later item that no longer fits is answered `retry`, and the requester asks it again. A responder whose merge staging is refused for a reason that maintenance can clear (`persist-backlog`, `maintenance-required`) answers `busy`: nothing was merged or answered, the requester re-sends the request later, and the round trip does not count as successful. `busy` and error answers carry no items and are exempt from the item checks below. A `busy` answer costs an attempt, not a successful round trip, and the shell bounds attempts by time. An error answer (`unavailable`, `read-only`, `protocol-error`, `storage-full`, `capacity-exceeded`, `not-member`, `schema-mismatch`, and `clock-skew` from a responder using the strict clock option) is header-only and ends the pass: the requester retires the outstanding request, merges nothing from it, does not retry, and reports the error to the app. A request whose header is structurally invalid gets no reply.
- **Responder**: it merges a request's pushes in one `sync-merge` transaction computed against its newest staged state, and answers queries on its published state only once that state includes the pushes:
  - if the pushes change any register, `sync-step` stages the transaction and returns only its log frame and `again`;
  - if they change nothing relative to the newest staged state but something relative to the published state (another staged transaction already holds them, as after a retransmission), it returns `again` with the LSN of the newest staged transaction;
  - otherwise it answers.

  After an `again`, the shell calls `sync-step` with the same request once the returned frame, or the named LSN, is published. Each `again` waits only for a transaction that was already staged, so later local writes cannot delay a response, and every answer, for a retransmitted request too, is built from a published state that includes the request's pushes. The receive rule of section 9.4 is applied only inside a register-changing merge, so a no-op merge never moves the clock. A register-changing merge that quarantined a far-future stamp (section 9.4) records a nonfatal `clock-skew` diagnostic in its staged transaction, and the engine reports it to the shell with the publication of that transaction, on either side; this is distinct from the strict option's `clock-skew` error answer.
- **Requester's view**: the requester computes its counts, XORs and key lists and pushes rows only from its own published state, so peers never see an unpersisted commit. A response's pulled rows are handled by the same three-way rule as a responder's pushes: if they change any register of the newest staged state, `sync-step` stages one `sync-merge` transaction and returns only its log frame and `again`; if they change nothing there but something in the published state (an earlier pass, possibly aborted, staged them), it returns `again` with the LSN of the newest staged transaction; in both cases the pass does not advance, and the shell calls `sync-step` with the same response once that frame or LSN is published. Only when the published state already includes the pulled rows does the pass advance and return its next request. If staging is refused for a reason that maintenance can clear (`persist-backlog`, `maintenance-required`), the pass does not advance: the shell retries the same response, or resumes the pass later with `sync-pass`, which re-sends the outstanding request under a new request id. Any other refusal (`storage-full`, `capacity-exceeded`, `read-only`, and `clock-skew` under the strict clock option) ends the pass with that error.
- **A pass** (the requester's algorithm):
  1. `sync-pass(peer, budget)` names the peer by an app-chosen id. A new pass draws a 60-bit random pass id from shell CSPRNG bytes and asks `roots`. If every table's remote root equals its local root, the pass reports `done` at once. Otherwise the root prefix of every table whose roots differ goes on the frontier, with the remote count and XOR, and the tables are then reconciled one at a time.
  2. Process the current table's frontier depth-first. For a prefix `P` whose remote count `r` and XOR differ from the local count `l` and XOR:
     - `l = 0`: pull every remote row in `P` with `rows(P, after)` pages;
     - `r = 0`: push every local row in `P`, in key-order pages;
     - `l <= 64` and `r <= 64`: ask `keys(P)`. If the answer is `too-many`, or the local prefix has meanwhile grown beyond 64 rows, treat `P` as in the next case. Otherwise walk the listed keys and the current local rows of `P` together in key order. Each transfer request carries one *slice*: the next differing keys (at most 64, and only as many as let the local rows to push fit the request limits), with a `push` of the slice's local rows that the responder lacks or holds with another digest, and a `rows-for` of every key of the slice. The answer covers a key-order prefix of the slice (at least one key); the requester merges the returned rows, moves its position past the covered keys, and starts the next slice with the rest. The answer is built from a published state that includes the pushes, so once the requester's merge publishes, both sides' published states dominate both exchanged rows of every covered key (the requester's pushed row and the responder's answered row), even when one side's rows win everywhere; the two are equal for that key unless another publication (a local write or another pass) changed it in between. Domination assumes no rollback in between: a `normal`-mode responder that crashes before flushing its sampled row can lose it, which a later pass repairs. A listed prefix with `d_P` differing keys therefore takes at most `d_P` transfer requests, and in a *stable interval* (no publication on either side except this pass's own merges, and no rollback) the first transfer request of a pass joins a key that differed when the pass started;
     - otherwise: ask `children(P)`, and replace `P` on the frontier by every child whose remote count and XOR differ from the local child's, with the remote values.
  3. When every table's frontier is empty, ask `roots` again. If every table's remote root equals its current local root, the pass reports `done`; otherwise the differing tables go back on the frontier and the pass continues, until the budget runs out.
- **Batching and requester state**: one request carries either `roots`, or up to 16 `children` items, or up to 16 `keys` items, all for prefixes at the deepest level of the current table's frontier, or one page of one transfer. The requester therefore holds the root prefixes of the differing tables, a frontier of at most 16 levels of at most 256 prefixes each (the differing children of at most 16 expanded prefixes) for the current table, the key lists of at most 16 listed prefixes (1,024 pairs, walked in place, with no queue of differences), one transfer position and one outstanding request: bounded, counted in admission control, and never persisted.
- **Pausing, restarting and aborting**: a pass whose budget runs out keeps its state in the handle, and the next `sync-pass` with the same peer resumes it; its remote values may then be stale, which costs only extra work, since `done` still requires a fresh `roots` comparison. That *stale work* is bounded by the state held at the pause and the rows at resume: the pages of every held prefix whose held values select an `l = 0` or `r = 0` transfer, started or not, over that prefix's rows at resume (which may have grown, and the pages may be redundant when a third replica has meanwhile reconciled the prefix); the remaining slices of held key lists, or the `children` answer that replaces a list whose prefix has outgrown the leaf limit; and one `children` or `keys` answer per other held prefix. This bound assumes no outside publications or rollback after the resume; rows that outside publications add above a transfer's position while it pages are paged too, which is redundant but ends once those publications stop. The cost bound and the progress claims below apply to a pass whose `roots` comparison and exchange run within one stable interval (pauses inside the interval included); a pass resumed across outside changes keeps completeness, domination and bounded state, and terminates once outside publications and rollback stop (its stale work, and any later work those publications cause, then finish before a final `roots` comparison that can succeed). Closing the handle, or a crash, discards the state, and so does `sync-abort(peer)`, for a pass in any state: a staged transaction of the pass keeps its ordinary outcome, and the outstanding request id is retired. A fifth peer's `sync-pass` evicts the least recently used paused pass, or fails with `too-many-passes` when all four are running, so the shell can abort a peer that timed out. A new pass starts at `roots` and keeps every row merged before. It needs at most 18 successful round trips (`roots`, 16 levels of `children`, `keys`) before its first transfer, which in a stable interval joins a key that differed when the pass started, so a session of at least 20 successful round trips per handle, spent on a pass that started within a stable interval, always makes progress as long as the merges it causes are retained (published and, before the next crash, flushed), and a bootstrap larger than one session's budget completes over several sessions.
- **Request ids and acceptance**: a request id is the pass id followed by a 60-bit counter (a pass ends with an error before its counter would wrap). The requester accepts a response only from the peer it sent the request to, for its one outstanding request, with correlation fields equal to the request's and, for answers with items, matching items (including one root per synced table for `roots`), and discards anything else, including every response to an aborted or evicted pass. Before it stages any merge or moves a cursor, it also validates the payload against its request: a `rows-for` answer covers exactly a leading run of the requested keys, in order, each once (as a row or `absent`); a `rows` answer holds strictly increasing keys inside the prefix and above `after`; a `keys` answer holds strictly increasing keys inside the prefix; a `children` answer holds exactly the prefix's children; and continuation markers are consistent with what was answered. A reply that fails these checks ends the pass with `protocol-error`; it re-sends a request whose response does not arrive. Pass ids are random, not guaranteed unique: a fresh pass id equals one of `q` earlier pass ids whose responses from the same peer can still be delivered with probability at most `q / 2^60`, and P3 assumes this does not happen; rejecting responses to aborted and evicted passes rests on the same assumption. A repeated request is harmless: queries change nothing, and pushes merge idempotently.
- **Limits** (fixed by the protocol version, so every peer uses the same ones; section 5.5): at most 256 synced tables per database; a request or response is at most 3.5 MiB encoded, header included, and carries at most 2.5 MiB and 10,000 complete rows and at most 4,096 fingerprints and keys.
- **Interleaving**: a responder serves any number of requesters, one request at a time on its DB thread; a requester keeps at most 4 passes with different peers at once.
- **Frames**: a `sync-merge` frame encodes the changed registers grouped by row (table and key once per row), so it is at most the merged rows' bytes plus a fixed overhead and always within the log-frame limit.
- **Cost bound**: for a pass that runs within one stable interval (as defined in step 2), a pass that expands `E` prefixes and lists `K` prefixes takes at most `2 + E + K + T` successful round trips, where `T` counts transfer requests (each moves at least one row, and at most the limits above). Every expanded or listed prefix lies on the path from a table's root to a differing key, and each key lies under at most 17 prefixes, so `E + K <= 17 * d` for `d` differing keys, whatever the key distribution. When batches are full the descent costs only `ceil(E / 16) + ceil(K / 16)` round trips; identical replicas finish after one round trip, and for evenly spread keys the descent takes about `log16(n / 64)` levels.

### 9.7 Why sync converges

- **Join**: each synced table's state is a map from primary key to row registers, and merging is a join (proof P1): commutative, associative and idempotent. Exchanges only merge rows, so a replica's state only rises in the join order, whatever messages are lost, repeated or reordered, and however many databases share a replica id.
- **A pass reconciles every difference present when it runs**: unless digests or fingerprints collide, every key whose row differs between the two states lies under a chain of prefixes whose counts or XORs differ, from its table's root down to a prefix where one side holds no rows, or where the requester holds at most 64 and the responder at most 64 rows. The pass descends into every differing child, so it reaches the end of every such chain and transfers the differing rows in both directions there; after both merges, and provided neither side rolls back its sampled or merged state in between (a `normal`-mode crash before a flush can), both sides' published states dominate both exchanged rows of every such key, and in a stable interval (section 9.6) both hold exactly their join.
- **What `done` means**: the responder's published state when it answered the final `roots` request equaled the requester's published state when it compared that answer, after every merge of the pass had been published, up to a collision. It says nothing about later states or about durability. For the non-adversarial data of a trusted group a collision has probability about `2^-120` per comparison; XOR fingerprints are not collision-resistant against data chosen to collide, which the trust model excludes (proof P3 states this assumption).
- **Termination and progress**: in a stable interval, the pass ends within the cost bound of section 9.6, holding bounded state; with writes, it continues with the new differences. Under fair delivery (a re-sent request is eventually answered) and eventual admission (each peer has capacity, with the headroom of section 6.11, for every key either side holds with, per column, the larger of the two registers, which bounds every intermediate state of a pass, so merges are eventually staged and published; that the final join alone fits is not enough), and, under the strict clock option, eventual acceptance of every valid winning stamp, a requester that keeps running passes with the session budget of section 9.6 reaches `done` once both sides stop writing and no other pass publishes on either side.
- **Convergence**: replicas of a connected group reach identical states once writes pause, provided that the group keeps exchanging fairly (every pair of neighbours eventually completes passes), that merges are eventually retained (a merge lost to a crash in `normal` mode is redone by a later pass, but a replica that loses every merge before flushing it never progresses), and, under the strict clock option (section 9.4), that every valid winning stamp is eventually accepted, which holds once local clocks come within `max-skew` of it. Neither durable-only export nor replica-id uniqueness nor clock accuracy is needed; clocks only decide which concurrent write wins.
- **What reconciliation restores**: the current winning registers. A commit that a replica lost locally (in `normal` mode, after a crash) comes back only as far as its registers still win on some peer; a sender's transaction boundaries are not preserved across sync, since atomicity covers local commits and individual merge transactions.

### 9.8 Untrusted input

Messages come from other devices, relays or servers. The decoder checks bounds and limits before allocating, rejects unknown tables, columns and groups, schema mismatches and invalid stamps, and never raises. With encryption, a message is authenticated before it is parsed (section 10).

### 9.9 Constraints and schema

- **Validation** at merge and at replay, of every received row as a whole (a message with an invalid row is rejected as a whole):
  - the row's key lies in the primary-key column's domain; the visible row's primary-key column is derived from that key;
  - `cell` granularity, live row (liveness `alive` at version `a`): every register holds a valid value of its column's domain or `ERASED`; every non-nullable column has a register at version `a` or above holding a non-null user value; no register at version `a` or above holds `ERASED` (that combination cannot come from the protocol, since a delete at `a` wins the liveness tie);
  - every `ERASED` register's version is at or below the liveness version (a delete writes both together), and in a live row strictly below it; the bottom version is reserved for absent registers;
  - `cell` granularity, deleted row: every register holds a valid value or `ERASED`;
  - `row` granularity: a live register holds a canonical tuple of valid values with every non-nullable column present and non-null; a deleted register holds no tuple.
  Replay reconstructs and validates each changed row as a whole in the same way. Replicas with equal fingerprints only produce valid rows, so rejection never blocks convergence among replicas that follow the protocol.
- Synced tables may not have unique or cross-row constraints; single-column limits are closed under per-register merge; multi-column invariants need `row` granularity.
- Sync requires equal schema fingerprints; a migration that changes the fingerprint is a fence (section 6.9): every replica migrates before syncing again, and messages from before the fence are rejected.

### 9.10 `touch.offline_sync`

[`touch.offline_sync`](../../../lib/touch/offline_sync.aln) defines an outbox with idempotency keys and a cursor over a contiguous server sequence with gap detection for AlienTouch apps. Its semantics differ from reconciliation, so it is a design reference only; any integration needs a bridge agreed with the AlienTouch owners, and any change to `lib/touch/` goes through them. A push shortcut (sending rows changed since the last exchange before reconciling) is a possible later optimization and is not part of v1.

### 9.11 Encrypted messages

With an approved `seal` composition, messages are sealed for relays; without it, messages travel only over app-provided authenticated channels and trusted relays (section 9.1).

### 9.12 Collaborative text (future work)

Character-level merging of text columns with `crdt_rga` needs stable site allocation (database replica ids are 60 bits while `crdt_rga` uses 24, and ids may be shared after copies), binding to row incarnations, and an RGA frontier that advances only on integration (an RGA operation can wait for missing dependencies). It is out of this release plan until the owners of `lib/crdt_rga.aln` agree on that bridge.

## 10. Encryption (Requirements and Questions for the Cryptography Owners)

This section states requirements and questions only. It proposes no primitive, mode, KDF, nonce scheme or format, and makes no security claim; the cryptography owners design the composition, and their decisions replace this section. If no composition is approved, the `seal` add-on does not ship (gate G-CRYPTO, section 15.2).

### 10.1 Requirements

- **At rest**: an attacker holding copies of the database files learns as little as the approved composition allows, and modification, substitution, reordering, splicing or rollback of segments, log frames and manifests is detected to the extent the approved composition and its trusted state allow.
- **Sync payloads**: messages stay confidential and authentic across an opaque relay; a trusted server replica needs the sync key to merge, so it is inside the group.
- **Recognizable without the key**: a sealed database must be recognizable as sealed without its key (for example from a plaintext header of the sealed format or a manifest flag), so a build without `seal` fails closed (section 15.2).
- **Out of scope**: an attacker running code in the app process, and traffic analysis.

### 10.2 Constraints the composition must respect

- Sealed objects cannot be read in place: opening one materializes plaintext on the heap, which costs open time and memory (encrypted arms of W5 and W6, section 12.2).
- `ADBE` v1 adds `64 + 16 * max(1, ceil(len / chunk-size))` bytes per object (default chunk 64 KiB; an empty object still carries one chunk tag).
- The pure core receives keys as heap strings that a copying collector may duplicate (the caveat in [`cryptography.md`](../../cryptography.md)). [`lib/crypto_secret.aln`](../../../lib/crypto_secret.aln) `SecretBuf` is native-only `!ffi` and is not usable inside the pure core or in the Swift, Kotlin or TypeScript shells.
- Android Keystore and Secure Enclave keys are not exportable; the engine needs raw key bytes.
- Size: `ADBE` seal and open cost 72 KiB over the runtime floor on `wasm32` (section 3.1).

### 10.3 Questions

1. Which objects are sealed (segments, log frames, manifests, sync messages), and with which construction: `ADBE` v1 per object or another existing one?
2. How are manifests authenticated, and how are object role, file position, LSN and database identity bound into each sealed object (today every `ADBE` object uses one label)?
3. Which trusted state anchors rollback detection (for example a monotonic counter in the platform keystore), and what is claimed without it?
4. Salt or nonce sourcing: may the shell supply CSPRNG bytes per sealed object in the request?
5. Default suite per target, including timing side channels of software AES on `wasm32`.
6. Key custody per platform: data keys wrapped by non-exportable keystore keys, what may exist in process memory, crash artifacts or backups, and Web key derivation or storage.
7. Key separation between at-rest and sync keys.
8. Whether a suite-pinned open (one suite reachable per build) or chunk-level random access is acceptable, to reduce size and memory.

### 10.4 Disclosure

User-facing docs pair every encryption statement with the standard disclaimer: Alien's cryptography is new, still hardening, not externally audited and not FIPS 140-3 validated ([`crypto-audit-scope.md`](../crypto/crypto-audit-scope.md)).

## 11. Size Plan

### 11.1 Profiles and budgets

Budgets apply to the gzip (`-9 -n`) `wasm32` release module and to each native artifact (section 11.4):

- `local` (opt-in zero-sync local-only profile: tables, validation, AQL operator pipelines, commit protocol, logs, segments, recovery, live queries, handle shell; rejects synced schemas, `ADRG` segments, sync opcodes, search and vector ops with `unsupported-profile`):
  - ABI level `0` (`PROFILE-LOCAL`), entry modules `lib/db_mobile/profile_local.aln` and `lib/db_mobile/profile_local_native.aln`
  - primary target **72 KiB**, fallback **96 KiB** (currently **144.3 KiB** Wasm32 gzip-9 for `local`, `184.2 KiB` smaller than `sql.js`; `core` is **184.1 KiB**, `144.4 KiB` smaller than `sql.js`)
- `core` (`local` + register store and local-first CRDT sync):
  - primary target **96 KiB**
  - fallback **128 KiB**
- `search` (`core` + instant search):
  - primary target **128 KiB**
  - fallback **160 KiB**
- `full` (`search` + local vector search):
  - primary target **150 KiB**
  - fallback **192 KiB**
- The `seal` add-on's budget is set after the cryptography decision.

For scale, on `wasm32` (section 3.1):

- `db.store` + `aql-run` alone measures **117.0 KiB**.
- The `full` reuse proxy measures **219.0 KiB**.
- `sql.js`, with no vector search or sync, measures **328.5 KiB** ([AlienDB guide](../../db.md)).

Even the fallback budgets therefore require the levers below.

### 11.2 Levers

- **L1 Coding rules** for new code in `lib/db_mobile` (checked by the size report and review): fixnum `i64` arithmetic on hot paths; constant error strings with integer codes (no generic value-to-string conversion); integer-keyed maps and sorted vectors rather than maps with structured keys; no floating-point parsing or printing outside debug builds. Reused code that formats floats is kept off release paths: the `db.store` hash-index key encoding formats `f64` values as text, so v1 rejects hash indexes on `f64` columns (ordered indexes serve their equality lookups), and the size report counts any formatter that remains reachable (the runtime type check keeps it off the lookup path but does not remove it from the artifact). Recursion depth is bounded on every target: new code recurses only in tail position or to a depth bounded by a constant, the reused paths a profile reaches are audited for non-tail recursion whose depth grows with rows, tokens or vectors, and the largest legal inputs are tested on the shipped flags.
- **L2 Narrow paths**: call the exported operators a profile needs rather than generic dispatchers (section 6.2), and implement narrow mobile paths where a general module reaches far more code than needed, keeping the general module as the oracle.
- **L3 Compiler and runtime size work** (requests to the compiler owners, measured with the same tool): a size-optimized mode for `--lib` builds and narrower runtime dependencies of common builtins. Only accepted, landed work counts toward a projection.
- **L4 Composition**: each profile has its own entry module and import gate.

### 11.3 Decision point (end of Wave 0)

- A spike builds every profile's representative end-to-end reachability (request decoding, the direct AQL operator paths, engine, register store, logs, segments, recovery, sync, search and vector paths as each profile uses them, plus the handle shell) under L1, L2 and accepted L3, on every target.
- If a profile's projection meets its primary target with a 10% margin, the primary budget becomes its hard gate; otherwise the fallback does. If even a fallback is projected to fail, this document is revised with the measurements and re-reviewed.
- No size claim is published before the shipped artifact is measured.

### 11.4 Measurement and gates

- `bench/db_mobile/size_report.aln` builds every profile, attributes bytes per module and runtime routine, writes `bench/db_mobile/results_sizes.json`, and fails when a profile exceeds its gate.
- **Ratchet**: a profile's size may not grow beyond its last recorded size plus the envelope declared for the wave that adds a feature to it.
- **Artifacts measured**: the `wasm32` module; from Wave 2, the stripped Android `.so` linked with the C glue, and the iOS app-binary delta of a minimal host app linked with and without the XCFramework. Until then, section gzip is reported as a labeled proxy.

## 12. Performance Targets and Benchmark Methodology

### 12.1 Rivals

- **SQLite** (C API, WAL mode, FTS5).
- **GRDB** on iOS and **Room** on Android (both over SQLite; Room through its FTS4 support, which provides `matchinfo()` but no built-in ranking function).
- **Realm** (realm-swift and realm-kotlin over the open-source core).
- **Web**: `wa-sqlite` with OPFS for durable workloads; `sql.js` only for in-memory query workloads.
- **Sync and encryption baselines**: `cr-sqlite` for CRDT merges on SQLite and SQLCipher (community edition) for encryption at rest. Where no open-source rival offers an equivalent, results give absolute numbers and say so.

### 12.2 Workloads

The corpus comes from a seeded generator (ASCII pseudo-words with a Zipf distribution over a 50,000-term vocabulary; titles of 3 to 8 words, bodies of 20 to 60 words, tags, author, timestamp; optional vectors from a seeded Gaussian mixture in the section 8.5 configurations), so there is no dataset license question. The query log types 1,000 queries character by character (about 8,000 keystroke queries).

- **W1 Bulk load** of 100,000 records with search fields.
- **W2 Search-as-you-type**, reported separately for:
  - keystrokes whose last token has 1 or 2 code points;
  - keystrokes with 3 or more;
  - keystroke-cache hits versus misses.
- **W3 OLTP**: point reads, range reads, single-row and batched updates.
- **W4 Sync**, as three separate arms:
  - plaintext reconciliation of two replicas whose tables differ in 10,000 rows, rounds and bytes included (against `cr-sqlite`'s change exchange);
  - sealing and opening sync messages (after G-CRYPTO);
  - encrypted-at-rest OLTP and open (against SQLCipher, after G-CRYPTO).
- **W5 Cold open**: from the open call to the first search result on a 100,000-record database, warm OS file cache (and cold where the platform allows), plaintext and encrypted, with and without vectors.
- **W6 Peak memory**: process high-water counters (Android `VmHWM`; on iOS the lifetime maximum of `phys_footprint` from `task_info`) with each workload run in its own process, so the counter covers exactly that workload; sampled values (Android PSS, browser memory from `performance.measureUserAgentSpecificMemory()`) are labeled as sampled with their sampling period and never reported as peaks; an arm whose rival cannot be measured with the same scope is omitted rather than compared through a proxy.

### 12.3 Matched arms, product arms and targets

- **Matched arms** compare equal work and carry every "faster than" statement:
  - The corpus text uses only lowercase ASCII letters, digits and spaces, so `fold-v1` and FTS5's `unicode61` tokenizer produce identical token streams, and both sides evaluate the same match predicate (exact earlier tokens; the last token a prefix only when no separator follows it, section 7.4). The FTS5 query renderer keeps that trailing-separator state and appends `*` only to a last token the SDK treats as a prefix, so `alp ` matches exactly `alp` on both sides while `alp` also matches `alpha`.
  - *Match-set arm*: every keystroke query returns the first 20 matching primary keys in ascending order, without ranking: `search-matches` (section 7.4) on this side, and on SQLite an FTS5 table with `prefix='1 2 3'` queried with `ORDER BY rowid LIMIT 20`.
  - *Static-rank arm*: single short-prefix keystrokes return the top 20 by the same static-rank column with the same order on both sides (on SQLite, the FTS5 match joined to its content table and ordered by that table's rank column `ts` as `ORDER BY docs.ts IS NULL, docs.ts DESC, docs.id LIMIT 20`, which puts nulls last and breaks ties by primary key; FTS5's own hidden `rank` column is not used).
  - Both sides return the same payload (primary key and title) from the same cache state, and every run first checks, untimed, that both sides return identical ordered results and titles, including at token boundaries such as a trailing separator, before it is timed.
- **Product arms** compare each engine's own ranked search as an app would use it (this engine's BM25 semantics; FTS5's `bm25()`; Realm's full-text feature; Room's FTS4 match sets, which are unranked, plus a separately labeled arm with an app-supplied BM25 ranker computed from `matchinfo()`), plus each rival with its defaults. Ranked overlap is reported only for engines with a ranking, and the app-supplied Room ranker is never presented as Room's default. Rankings differ, so product arms report latency and memory for the same typed queries and the overlap of their top 20, and never support a "faster than" claim on their own.
- **W2 targets** on physical iPhone and Android 15 devices, with the default semantics, in every stratum:
  - p50 **under 1 ms**;
  - p99 **under 4 ms**.
- Simulator and emulator runs are labeled as such and never establish a target.

### 12.4 Fairness rules

- Same corpus, query log, hardware and pinned versions for every engine; build flags and configuration recorded in the results JSON.
- **Durability is matched by guarantee and barrier**: `full` runs against each engine's flush-per-commit configuration using the same barrier (on Apple platforms, SQLite and GRDB match `fsync` with `PRAGMA fullfsync` and `checkpoint_fullfsync` off while Apple remains `termination-safe`, switching to `PRAGMA fullfsync` and `checkpoint_fullfsync` on matching `F_FULLFSYNC` only once Wave 2's `apple-dirflush-spike` qualifies Apple as `power-safe`; each configuration is verified by tracing the flush calls); relaxed modes are reported as their own arms and labeled not equivalent, since their loss windows differ (for example SQLite `synchronous=NORMAL` versus this design's `normal`).
- **W4 is a product comparison**: reconciliation and `cr-sqlite`'s change exchange have different starting states and completion rules, so W4 reports rounds, bytes and time for each from the same divergent start to its own completion check, and supports no "faster than" claim.
- At least 5 runs per arm; medians of per-run percentiles; quiet-host checks; codec, merge and storage time reported separately where they apply.
- Web latency and memory claims require real browsers (headless Chromium and WebKit); Node and Bun runs are labeled as engine proxies.

### 12.5 Expected outcomes, stated before measuring

- Waves 3 and 4 should lead W1 to W4.
- With heap-resident rows (section 6.3), vector shards rebuilt at open (section 8.4) and no R2, SQLite and Realm are expected to lead W5 and W6 until Wave 6.
- Losses are reported as prominently as wins, and each one triggers profiling and optimization work.

### 12.6 Publication

Raw results go to `bench/db_mobile/results*.json`. Charts follow [`docs/writing-style-guide.md`](../../writing-style-guide.md): reflowing `width="390"` panels with `viewBox="0 0 386 H"`, rendered text of at least 12.0 px for badges (11.5 px absolute floor), 13.0 px for labels and 15.0 px for headings on a 358 px column, Light and Dark variants, generated by the chart tooling and never edited by hand; documentation headlines are synced in the same commit as the results.

## 13. Verification and Testing

### 13.1 Tests

- **Engine**: every request type, with `db.store` and `db.aql` as oracles for the supported subset; deterministic replay of recorded request logs; the ABI state machine (pending responses, short reads, poisoned handles, out-of-range integers); work and result limits enforced before materialization, including zero-result ranges over long common-prefix keys, long common-prefix sort keys, wide `AqlIn` predicates, broad search prefixes and filtered vector searches that take the scan fallback under a deliberately small budget; insert conflicts; column and index additions through query, write and replay before and after their rebuilds; exact byte-boundary tests of every limit.
- **Admission**: work-budget charging of a many-result range over wide keys with long common prefixes, of an over-limit range and of a small range in a large table, of an empty wide-key hash lookup and of a large matching hash bucket under a small budget; a `null` lookup and a float operand against the same nullable integer hash index; an old offset cursor rejected with `snapshot-changed` after a `normal`-mode rollback reuses its LSN; storage-reserve checks at the exact threshold for a write, for a merge and for a multi-chunk checkpoint, a refused write cleared by starting a checkpoint that drops old logs, a checkpoint chunk that would spend space owed to a staged append, a write that shrinks live state during a pinned checkpoint (the attempt's unwritten remainder stays reserved), and a checkpoint too large for the available space (not started, `storage-full`); `load` of a well-formed but over-budget database with valid and with invalid final checksums (`capacity-exceeded`, nothing written); a reopen with tighter query and result limits that recovers the identical history while new requests obey the tighter limits; `SUM`, `AVG` and grouped aggregates that overflow to a non-finite value and integer aggregates that overflow (`numeric-range`, checked against the oracle's mapping) through every wrapper; many interrupted opens leaving header-only logs, inspected with a small admitted budget and a listing larger than one response, including a valid-frame orphan log far outside any retained batch and one whose first frame is corrupt but whose second is valid (`manifest-corrupt`); a transient short append followed by a reopen that stabilizes the valid prefix; a small `normal`-mode delete at the log limit whose frame is lost in a crash (the reserve still covers the recovered state); `create` with a budget below the empty database's open peak (`capacity-exceeded`, no file written); a later-release estimate that exceeds the recorded budget, with read-only replay fitting and not fitting; `normal`-mode loss-window limits with a burst of staged frames during a slow flush and a small frame behind a flush-before-publish frame; a step 7 cleanup failure after a migration; a middle column insertion rejected.
- **Commit protocol**: staging limits, publication order, `persist-failed` poisoning, `unknown-outcome` and `durability-lost` delivery, the contiguous durable frontier with appends on both sides of every flush and of every rotation fence, held `flushed` reports, durable completion of group binding (`sync-create-group`, `sync-join`), and the three-way `again` rule on both sides (a register-changing merge, or a wait for an already-staged LSN, for duplicate replies and for an abort and restart before publication), never starved by continuous local writes.
- **Crash safety** (engine against the fault-injecting test adapter of section 6.10): the declared models F1 to F3 injected at every write and flush point of commits, reordered completions of in-flight appends and a short append (no boundary crosses it), an owner's death with a manifest write and a deletion pending followed by a new owner (S5), a power-safe database reopened by a termination-safe adapter (read-only, `durability-degraded`, nothing flushed, published or deleted) and a termination-safe one reopened by a power-safe adapter (its guarantee unchanged), a creator's death after its files became readable but before they were durable (the adapter stabilizes the whole creation before exposing it), concurrent opens and creations against an interrupted destruction, never-listed segments and logs reclaimed after the selected manifest's flush, `destroy` interrupted at every step, before and after its intent is durable, a log truncated at a valid frame boundary below the recorded frontier (`log-truncated`), a process death after a manifest write but before its flush followed by a reopen and a power cut, `maintain` requests while a checkpoint attempt exists (they continue it and never start a second one), a checkpoint requested between a search-layout publication and its installation, two merge builds over overlapping inputs whose installing checkpoints run one after the other, an open-time manifest slot that is fully written but whose flush reports failure (the poisoned handle is closed and the no-write reopen reselects the slots), stale manifest reports, two checkpoints with the same cut and an ambiguous manifest-write failure, deferred rotation at the 12-log limit with staged frames and a search delta, rebuild migrations (migrate, crash, reopen, write, crash, reopen), layout installations against staged and persisted transactions in both orders followed by a checkpoint and reopen, rotations, checkpoints with concurrent commits (including a checkpoint with no later commit), opens (including at the log limit and repeated crash-and-reopen cycles), migrations, and creation with a crash at every step of the test adapter's atomic creation (section 6.10, S4); a second crash during recovery; I/O errors (short writes, failed flushes, `ENOSPC`). Recovery must succeed and yield a legal prefix of whole transactions containing every guaranteed commit (section 6.7). The separate corruption suite flips bytes of segments, manifests, log headers and required frames, and decays the newest manifest, expecting the outcomes section 6.7 defines: a typed error when a required object is corrupt, `manifest-corrupt` when a decayed manifest left a log with valid frames unlisted, and otherwise an identical state; decay of an optional tail is expected to truncate it, the documented residual risk. Low-storage tests cover the reserve, the read-only open with a flush-time `ENOSPC`, and repeated interrupted opens at the log limit.
- **Bounded I/O**: open, inspection, load and checkpoint transfer of databases larger than every message limit.
- **Search**: the section 7.7 oracle on random corpora and query logs, including keystroke sequences that alternate between tables on one snapshot; normalization conformance vectors on every target; re-index after a search definition change with writes (inserts, deletes, same-key replacements and remote merges) at or below the installing checkpoint's cut, above it, and to the same key on both sides of it (including a `normal`-mode loss of the write above the cut), with old and new rows sharing terms (checking `n_t` against the oracle), a large journal before the cut with a one-key suffix after it, an oversubscribed suffix above the cut refused with `maintenance-required`, an insert-then-delete suffix, a mass-delete suffix (also on an ordinary merge, and deletes made while a merge build runs, checked against the oracle after a checkpoint and reopen), and updates and deletes of surviving keys after a large merge with no suffix and a suffix near the maximum the limit allows (timing the installation pause), and writes staged or published before the installing checkpoint is requested, compared with the oracle before and after reopen, with a checkpoint and a read-only reopen in between, and an index addition that leaves retained search segments valid.
- **Vector**: reported distances unchanged across delta-to-shard promotion and reopen, including L2 on lanes of very different magnitudes; cosine vectors at and just below the `2^-100` squared-norm floor at write, at query time and after a rebuild; recall over allowed sets across selectivities, updates and deletes; every returned item live and allowed; vector operations replayed with their rows; several promotions without an intervening checkpoint followed by a crash and a reopen at the admission limit, checking the open's peak heap; merged deletes, re-inserts and upserts dropping local vectors; rebuilds racing writes; rebuilds at the per-shard lane limit and at the build budget; lanes at the magnitude bound.
- **Sync**: 3 to 5 replicas with random operation schedules and exchanges, lost, repeated, reordered and replayed messages, paused, resumed and restarted passes, partitions, wrong groups, restored, rolled-back and copied databases sharing a replica id and writing concurrently (including whole-directory snapshots, taken while the engine pauses between two shell steps, that captured unflushed frames, with the original then crashing), equal versions with different values (including an equal-version delete against an upsert), delete-only bootstrap, quarantined and near-ceiling stamps across reopen, offline migrations that add columns while other replicas delete or upsert, migrated-versus-fresh replicas holding the same deleted rows, loss-free bootstraps larger than one pass's budget (restarted passes), concurrent updates of different columns of one key with a fixed requester in both granularities, a row held by only one side under a prefix that is empty on the other, three differing rows of about 1 MiB under one leaf with one fixed requester, 64 differing rows of about 1 MiB under one leaf where every requester row wins, sessions of exactly 20 round trips that close the handle in between, a two-round-trip budget per `sync-pass` call between quiescent peers, an empty-side bootstrap that pauses before its first page, a local prefix that grows beyond 64 rows while its `keys` request is in flight, staging refused on the first page of a multi-page pull, a responder whose staging queue is full (`busy`) and one that is out of storage (`storage-full`), a request answered while a `group` frame is staged or being flushed, a `group` frame above a stale manifest frontier, flushed and not flushed, then a low-storage read-only reopen answering `unavailable` (also to a request with a mismatched schema and payload), then a second crash, a pass slot reclaimed with `sync-abort` and by eviction, including after four peers disconnect mid-request, writes landing during a pass and after the responder sampled its final roots, stale and duplicated responses including a delayed response across a requester restart, decoded wire answers `busy`, `not-member` (from unbound and foreign responders with other schemas), `schema-mismatch` and `protocol-error` (a malformed push, under staging pressure, and a valid query-only request under the same pressure, which is answered), a publication on the responder between its row sample and the requester's merge, passes paused on an `r = 0` prefix and on listed keys while the responder syncs from a third replica before resuming, rows added on both sides of a paused transfer's position during the pause and after the resume while it pages, a final `roots` mismatch caused by a write after the resume, a responder rollback between its reply sample and the requester's publication, well-formed replies whose payloads do not match their requests, a backward wall-clock jump between staging and resubmission on both sides, a winning stamp at `(C - 1, 0xFFFF)` as a push and as a pull in both clock modes, a two-column strict-mode case where a returned joined row carries the receiver's own earlier far-future stamp, a quarantined far-future stamp in a push and in a pull reported through `again`, publication and resubmission, a responder with capacity for the final join but not for the per-column union (a new row in one table and a winning tombstone for a large row in another, with a fixed requester), which must fail with `capacity-exceeded` and stay consistent, and the same case with that headroom, which converges, equal-version forks writing `-0.0` and `+0.0`, across reopen and targets, interleaved passes of one server with several clients, three-way equal-version forks across a migration, the 256-table limit, invalid live and tombstone rows at merge and replay, and schema fences; after writes stop and a final round of exchanges, all converge to identical replicated states (local clocks excluded), every visible row validates, and fingerprints match the brute-force recomputation.
- **Fuzzing**: `ADMQ`, `ADMN`, `ADMS`, `ADML` and `ADMC` decoders never trap and never allocate beyond limits.
- **Web shell**: with R1 enabled and disabled (FFI state slot), handle state across many requests and collections; two near-budget databases in one Worker, each in its own instance; a trap in one database while both have storage work and a publication in flight (only the trapping handle is poisoned, its pending calls complete with `unknown-outcome`, its appended frames are flushed or reported `durability-lost` to an observer of a write completed before the trap, before its streams end, its late reports are rejected, a reopen gets `locked` until the drain ends, and the other database is unaffected).
- **Adapters**: each storage adapter's own tests (creation, storage roots, locks, deletion, quotas, backup exclusion, memory caps and reservations) are specified with the storage-adapter design (section 6.10); every adapter also runs the engine's crash-safety suite with its fault injection enabled.
- **Profiles**: opening a database that uses vector columns or search indexes with a build that lacks them fails with `unsupported-profile` before any write, including when only a replayed `migrate` frame above the checkpoint introduces them; a downgrade (drop the structures under `full`, reopen under `search`) succeeds after the drop's checkpoint; after a crash before that checkpoint, a `search` open fails with `unsupported-profile`, a `full` open runs the step 4 fence checkpoint, and a `search` open then succeeds.
- **Platforms**: Swift, Kotlin/JNI and Worker smoke tests on the iOS Simulator, the Android emulator or host JVM, Node, Bun and headless browsers, each printing `[SKIP]` when its tool is absent.
- **C glue**: `make test-sanitizers` coverage of `ext/db_mobile/core/`; a close during a manifest publication and a close whose final flush fails with no observer (`durability-lost` returned to the caller); a clean `adm_close` (zero return without an error) and a trap during a pending flush, under native R1 and the serve-loop contingency, checking the reported outcomes and that the lock is released after the drain; in `none` mode, zero flushes and probes during creation, rotation, checkpoint, cleanup, reopen (including the low-storage branch), clean close and a trap drain, and a damaged `none` database failing with `database-corrupt` and recreated after `destroy`.

### 13.2 Wiring

- `tests/db_mobile/run_db_mobile_tests.aln` runs every suite in parallel through `sh/run-parallel` with isolated temporary directories, preserves `[SKIP]` lines, and checks both exit statuses and printed return values. `make test-db-mobile` calls it; Wave 1 adds it to `make check` and documents the target in [`cli-and-tooling.md`](../../cli-and-tooling.md).
- Wave 1 in-process `wasm32` tests build with `--target wasm32-wasi`.
- `tools/scripts/check-test-hygiene.aln` is extended (with its owners) to cover `tests/db_mobile/` and `bench/verify/db_mobile/`.
- New regressions join the existing family suites rather than per-round files.

### 13.3 Gates for every landing

Phase 0 (`./build/alien-test --only 0`), `make check-test-hygiene`, `alien-fmt --check` on new `.aln` files, `./tools/scripts/sync-doc-links.aln --check`, `./tools/scripts/update-bench-docs.aln --check` when results or charts change, the open-source boundary scan of the diff, and an independent adversarial review.

### 13.4 Lean 4 proof obligations

The Init-only executable model-theorem suite for obligations P1 through P6 is implemented in [`bench/verify/db_mobile/DbMobileProofs.lean`](../../../bench/verify/db_mobile/DbMobileProofs.lean) (`make verify-db-mobile`, wired into `verify-domains` and `make check`).

- **Wiring**: `bench/verify/db_mobile/DbMobileProofs.lean` is Init-only with `0 sorry` and `#print axioms` on every public theorem, runs through `bench/verify/run_verify.aln --verify-acr-file`, and joins `VERIFY_DOMAIN_FILES`, which `make verify` and `make check` run through `verify-domains` (both paths fail closed if `lean` is missing). The targets are documented in [`cli-and-tooling.md`](../../cli-and-tooling.md) and the proofs in [`verification-and-security.md`](../../verification-and-security.md).
- **Model versus extracted**: because `alien-lean` does not directly model byte-string operations and runtime builtins (`bytes-crc32c`, `bytes-u32-at`, little-endian byte comparison), P1 through P6 are proved as Init-only executable model theorems matching the shipped layouts and state machines of `lib/db_mobile/{registers,sync_tree,sync,sync_codec,log,segment,proto,recover,engine,sim}.aln` and exercised against the shipped code by the `tests/db_mobile/*_test.aln` suites. (In the P3 model, total accepted prefix requests are bounded by `<= 34 * d`: `<= 17 * d` expanded/leaf prefixes plus at most one `too-many` fallback per prefix; in a stable interval the shipped `sync.aln` requester issues `keys` only when local/remote counts are `<= 64`, avoiding `too-many` fallbacks.)

Obligations:

- **P1**: the row merge of section 9.5 (both granularities, with the total order including the delete-dominant rank, and bottom-version registers) is commutative, associative and idempotent, and every row it makes visible reads, under the reading rule of section 9.5, only validated values or the `null` of a nullable column added later, never `ERASED`, including when equal versions from databases sharing a replica id meet, given that rows are merged whole (section 9.6) and the migrations of section 6.9.
- **P2**: merging a message never lowers any register.
- **P3**: reconciliation, in a model of the section 9.6 pass with its fixed limits: (coverage) in a stable interval (section 9.6) and with no collisions, every key whose row differs lies under a chain of differing prefixes that the pass descends to its end, where it transfers that row in both directions, so the pass ends with equal states; (completeness) `done` implies that the responder's published state when it answered the final `roots` request equaled the requester's published state when it compared the answer, under the stated no-collision and pass-id assumptions; (termination) a pass ends within the cost bound of section 9.6 with the bounded requester state of section 9.6, including when `rows` and `rows-for` answers are split: each transfer request advances past at least one key, both sides' published states then dominate both exchanged rows of every key it covers unless either side rolls back its sampled or merged state in between (and hold exactly their join in a stable interval), and in a stable interval the first transfer of a pass joins a key that differed when the pass started; (fault tolerance) lost, repeated and reordered messages and stale responses change neither, given non-reused pass ids, fair delivery (successful deliveries, not attempts, are what eventually happens), eventual admission and retained merges; (pausing) a pass paused and resumed within one stable interval keeps these properties, and one resumed across outside changes keeps completeness, domination and bounded state, and terminates once outside publications and rollback stop. With P1 and P2 this gives convergence, under the premises of section 9.7 (writes eventually pause, fair exchange, eventual admission, retained merges and, under the strict clock option, eventual acceptance), for any message duplication or reordering and any replica-id sharing.
- **P4**: HLC transitions that return a value are monotone and every stamp they produce is below the single ceiling `C`, so every emitted version is importable; in either mode, clock arithmetic never rejects a message that the mode's validity checks accept, including a winning stamp at `(C - 1, 0xFFFF)`; a write version exceeds exactly the registers section 9.4 names (the overwritten registers and liveness in `cell` granularity, the prior row register in `row` granularity); recovery of the local clock ignores quarantined stamps and continues the counter.
- **P5**: the frame, segment, manifest and sync-message decoders never read out of bounds on any input, including rejection paths and payload offsets; CRC32C is trusted as a separately tested runtime builtin, and the theorem states that bridge.
- **P6**: in a model of the engine over any adapter that meets the storage contract S1 to S9 of section 6.10 (creation, ordered appends and flush boundaries, manifests, logs, fenced rotation, durable-cut checkpoints, deletion, opens including the log-limit checkpoint and the low-storage read-only open, and a writable open only by an adapter at least as strong as the database's recorded class, which alone sets the crash model) and the crash models F1 to F3 of the recorded class (including a crash during recovery), under section 6.7's integrity assumption and for `full` and `normal` mode, recovery yields exactly the state after a prefix of whole committed transactions that contains every transaction the durability mode guarantees, and after the stabilization point of section 6.8 a second crash preserves the stabilized prefix, extending it only by later committed transactions.

## 14. Module Plan and Repository Layout

Every new file stays under the repository caps (`lib/**/*.aln` at most 2,000 lines; functions at most 150 lines) with no ratchet entries.

- `lib/db_mobile/proto.aln`: `ADMQ` / `ADMR` codec and limits.
- `lib/db_mobile/engine.aln`, `lib/db_mobile/validate.aln`, `lib/db_mobile/query.aln`, `lib/db_mobile/live.aln`, `lib/db_mobile/admit.aln`, `lib/db_mobile/schema.aln`: state, `step`, commit staging and publication, validation, AQL operator pipelines, live queries, admission control, stored schema and migrations.
- `lib/db_mobile/log.aln`, `lib/db_mobile/segment.aln`, `lib/db_mobile/recover.aln`: `ADML`, `ADMS`, `ADMN`, rotation, checkpoints, bounded open and recovery.
- `lib/db_mobile/search_norm.aln`, `lib/db_mobile/search.aln`, `lib/db_mobile/search_seg.aln`: instant search.
- `lib/db_mobile/vector.aln`: vector sidecars, flat deltas, HNSW shards and vector segments (opt-in).
- `lib/db_mobile/registers.aln`, `lib/db_mobile/sync.aln`, `lib/db_mobile/sync_recon.aln`, `lib/db_mobile/sync_codec.aln`: register store, HLC, row digests and fingerprint trees, the reconciliation exchange, `ADMC` messages.
- `lib/db_mobile/seal.aln`: only after G-CRYPTO.
- `lib/db_mobile/ffi_lib.aln`: the only `!ffi` module (handles, `export-c`).
- `lib/db_mobile/profile_local.aln`, `profile_core.aln`, `profile_search.aln`, `profile_full.aln` (and their `*_native.aln` counterparts): entry modules.
- `ext/db_mobile/core/` (C11), `ext/db_mobile/ios/` (Swift package), `ext/db_mobile/android/` (Kotlin, JNI), `ext/db_mobile/web/` (ESM, Worker).
- `tests/db_mobile/`, `bench/db_mobile/`, `bench/verify/db_mobile/`.
- User documentation (`docs/db-mobile.md`, indexed in `docs/README.md`) lands with the first usable SDK release.

## 15. Delivery Plan, Owner Gates and Fallbacks

### 15.1 Waves

Each wave ends with its tests and gates green, an adversarial review with every valid critical, high and medium finding fixed, and a merge to `main`.

- **Wave 0, spikes and proposals**: the size report and the section 11.3 decision; a memory and latency spike (100,000 records with their search index under sustained writes and searches: major-collection pauses, peak memory, checkpoint and snapshot transients), which sets the section 6.11 budgets and thresholds; R1 and R2 proposals sent to the runtime owners; the section 10.3 questions sent to the cryptography owners; the HNSW codec, in-place insert and AQL row-source questions sent to the AlienDB owners.
- **Wave 1, pure engine**: `proto`, `engine`, `validate`, `query`, `live`, `admit`, `schema`, `log`, `segment`, `recover`; the commit protocol, bounded open, crash and corruption suites; P5 and P6. Runs natively and in-process under `wasm32-wasi`.
- **Wave 2, embedding**: R1 (or the native contingency, and the FFI state slot on the Web), `ffi_lib`, C glue, Swift, Kotlin and TypeScript packages, and the storage adapters of the approved storage-adapter design (G-ADAPTER); smoke tests on every platform; linked-artifact size measurement. Settled by test in Wave 2: `packaged-consumer-smoke` builds a clean consumer against the release packages (the XCFramework, the Android library and the npm package, never the build tree) and opens, writes, queries with AQL and closes a database with them, and Wave 3 extends the same test to instant search; the invariant is that every shipped package works for a consumer that has nothing else.
- **Wave 3, instant search**: normalization, index, caches, oracle; W1 and W2 on physical devices.
- **Wave 4, sync**: register store, groups, HLC, row digests and fingerprint trees, the reconciliation exchange; P1 to P4; the W4 plaintext arm, and the encrypted arms after G-CRYPTO.
- **Wave 5, vector**: sidecars, flat deltas, shards, filters, hybrid ranking, rebuild-at-open measurement, and the admissible configurations of section 8.5.
- **Wave 6, footprint**: segment-backed rows and R2 (after their gates), W5 and W6, the size levers until every profile meets its gate, the full benchmark campaign and the user guide.

### 15.2 Owner gates and fallbacks

- **G-R1** (runtime owners), decided by the end of Wave 1:
  - Approved: Wave 2 as planned.
  - Declined or not landed: the Web keeps using the FFI state slot (section 5.2, option E); native platforms use the serve-loop contingency (a separate `ffi_lib` built around one blocking `export-c` loop, its trap recovery and the C glue's command queue). The DB thread is then reserved for the loop, so each wrapper's executor (the Swift actor's custom serial executor, the Kotlin single-thread dispatcher) moves to a separate producer thread that enqueues commands into the C glue's queue and receives replies asynchronously; tests open a database, run two successive requests and close it with R1 disabled; the Web does not depend on R1.
- **G-ADAPTER** (closed: [`docs/designs/db/alien-db-mobile-storage-design.md`](alien-db-mobile-storage-design.md), approved v12 by unanimous three-way design review): specifies how the native (iOS/Android POSIX) and Web (OPFS) adapters meet section 6.10's S1 to S10 contract for Wave 2, while Wave 1 uses the in-memory and fault-injecting test adapters.
- **G-CRYPTO** (cryptography owners), decided before any `seal` code:
  - Approved: `seal` and the encrypted arms as approved.
  - Not approved: no `seal` add-on and no encryption claims; sync messages travel only over app-provided authenticated channels and trusted relays.
- **G-HNSW** (AlienDB owners), decided before Wave 5: approved, persist HNSW snapshots and insert in place; otherwise rebuild shards at open and on maintenance, with the cost stated in results.
- **G-R2** (runtime owners) and **G-AQL** (AlienDB owners), decided before Wave 6: otherwise segments are read into the heap and segment-backed rows use mobile access paths over the merged view; no cold-open or memory claim relies on a declined feature.
- **Profiles and existing databases**: a database records which structure kinds it uses (search indexes, vector columns) and table sync granularities (`SyncLocal`, `SyncCell`, `SyncRow`) in its stored schema. During `open-begin` and `load`, before `open-end` writes anything, a build checks the selected checkpoint's stored schema, every replayed `migrate` frame and every replayed opcode, and the app's pending migrations; if any of them needs code its profile lacks (including any synced table, `ADRG` segment, or sync frame opened under `local`), the open fails with `unsupported-profile` (an unsupported opcode is never treated as an optional tail), so a build never drops state it cannot interpret. Sealed databases are recognized without the key, by the discriminator the cryptography owners approve (section 10.1), and fail closed the same way before any decryption or write. To move to a smaller profile, the app first drops those structures by a migration under a profile that has them; a migration that removes the last structure of a kind is followed by a checkpoint, like a rebuild migration (section 6.9), so the checkpoint and its replay suffix no longer need that kind. A Web release without `full` therefore refuses databases created with vector columns by an earlier Web `full` release until a release with `full` returns.
- **Web vector gate** (Wave 0 and every release): a vector shard build at the shard limit, with promotion, rebuild and reopen, must complete in the minimum supported browsers with the shipped flags (section 2); otherwise the Web `full` profile is deferred and the Web ships `core` and `search` only.
- **Release profiles if gates fail**: native `core`, `search` and `full` without `seal`; the Web on the FFI state slot until R1 lands, and without `full` while the Web vector gate fails; published sizes and results whatever they measure.

## 16. Risks

- **R1 slips**: native contingency; the Web stays on the FFI state slot.
- **Storage adapters**: the platform mechanics behind the storage contract (section 6.10) carry most of the remaining crash-safety risk; they get their own design and three-way review (G-ADAPTER) and run the engine's crash-safety suite.
- **Size**: the section 11.3 decision point, fallback budgets, and re-review if even those fail.
- **Collector pauses and memory with a large live set**: the Wave 0 spike measures them under sustained load; mitigations are fewer, larger objects, budgeted maintenance outside keystrokes, admission control, and segment-resident data in Wave 6.
- **Cold open and memory against page-cache engines**: expected losses until Wave 6 (section 12.5).
- **Vector scale**: the reused HNSW copies on insert and caps each slab; flat deltas, batched rebuilds and shards keep writes cheap, and G-HNSW is the path to more.
- **Clock skew decides concurrent-write winners**: documented semantics, quarantine, one validity ceiling, and `row` granularity where needed.
- **Reconciliation cost**: a pass takes its descent round trips (about `log16(n / 64)` levels for evenly spread keys, and at most 17 prefixes per differing key: 16 levels of `children` and one `keys`) plus its transfer and `roots` round trips, within the bound of section 9.6, so a high-latency link adds latency; batching 16 prefixes per request and resuming paused passes keep it bounded, and W4 measures it.
- **Tombstone growth**: deleted rows are never collected in v1 (section 9.5).
- **Browser storage durability and eviction**: browser-defined; persistence requested and reported; a narrower documented contract for OPFS.
- **Simulator and emulator timings**: labeled; targets require physical devices and real browsers.
- **Cross-owner dependencies**: each is a small separate proposal with a gate and a fallback (section 15.2).

## 17. Open Questions

1. R1 surface, effect and capacity limits (runtime owners).
2. R2 contract on Apple and Android (runtime owners).
3. An AQL row-source interface for segment-backed access paths (AlienDB owners).
4. An HNSW snapshot codec and in-place insert path in `db.vector` (AlienDB owners).
5. The section 10.3 questions (cryptography owners).
6. Whether `touch.offline_sync` should adopt the reconciliation exchange (AlienTouch owners).
7. The collaborative-text bridge for `crdt_rga` (its owners).
8. Extending `tools/scripts/check-test-hygiene.aln` to the new test and proof directories (its owners).
9. The storage-adapter design: how each platform meets the storage contract (this project, gate G-ADAPTER).

## 18. Appendix: Reproducing the Baseline Measurements

Every probe is a scratch `--lib` module built with the compiler from repository commit `69b03b567`:

One recipe produces every probe size and every measured reference size in section 3.1 (GNU `gzip` 1.12 with `-9 -n` and GNU `objcopy` 2.37); the section 3.2 attribution and the unused-import delta use the variants described after the counts. The reference profiles are the checked-in sources `lib/db/embed_lite_wasm.aln`, `lib/db/embed_wasm.aln` and `lib/db/embed_lite_c.aln` in place of `probe.aln` (the `embed_lite_c` arm64 build omits `--caps none`, as the existing size benchmark does). The Darwin figure is a recorded value (195,366 bytes in `bench/db/results_lite_sizes_w12.json`, produced by `bench/db/bench_lite_sizes_w12.aln`), not produced by this recipe.

```bash
# wasm32 release module
build/alien --target wasm32 --caps none --strict-types -O2 --lib --wasm-strip --wasm-min-pages 16 \
  --lib-dir lib --file probe.aln --out-obj probe.wasm
gzip -9 -n -c probe.wasm | wc -c
# Android arm64 object: .text then .data, raw bytes, one gzip stream
build/alien --target aarch64-linux-android --caps none --strict-types -O2 --lib \
  --lib-dir lib --file probe.aln --out-obj probe.o
objcopy -O binary --only-section=.text probe.o text.bin
objcopy -O binary --only-section=.data probe.o data.bin
cat text.bin data.bin | gzip -9 -n | wc -c
```

Other deflate implementations (for example Python's `zlib` bindings) give slightly different sizes for the same bytes; only GNU `gzip` reproduces these counts. Wave 0's `bench/db_mobile/size_report.aln` replaces this recipe with an Alien script.

Raw `wasm32` gzip byte counts:

- floor: 30,977
- `store_only`: 80,148
- `aql_store`: 119,830
- `wal_store`: 163,082
- `fts_only`: 101,094
- `hnsw_only`: 74,953
- `seal_only`: 104,758
- `crdt_only`: 116,499
- `full_reuse`: 224,297
- `embed_lite_wasm`: 86,271
  - before compression: 205,254
- `embed_wasm`: 171,626
  - before compression: 400,891

Raw arm64 gzip byte counts:

- floor: 24,601
- `store_only`: 80,481
- `aql_store`: 108,761
- `wal_store`: 144,574
- `fts_only`: 96,307
- `hnsw_only`: 75,580
- `seal_only`: 91,928
- `crdt_only`: 105,507
- `full_reuse`: 198,049
- `embed_lite_c`: 155,812

The `aql_store` and `store_only` difference measures two probe closures (`aql-run` reaches every plan kind); it is not a measured saving of the direct operator calls of section 6.2, which Wave 0 measures.

The unused-import delta compares `floor.aln` with a copy that adds `(import crdt_rga :as rga)` and no call (31,239 bytes). The attribution in section 3.2 builds the same modules without `--wasm-strip` and sums code-section body sizes per function name from the `name` section, grouping names that start with `rt_`, `xa_`, `alien_` or `__` as runtime routines and others by their module prefix.

`full_reuse.aln` is reproduced exactly at the end of the probe sources below (SHA-256 prefix `fe7e2feec87d3cae`); the hash covers the file's content, which starts at its `;; Size probe` line, not the `;; full_reuse.aln (exact file)` label line of the listing.

<details>
<summary>Probe sources</summary>

```lisp
;; floor.aln
(def ping () -> i64 42)
(export-c "probe_ping" ping () -> i64)
```

```lisp
;; store_only.aln
(import result :as res)
(import db.types :as dt)
(import db.store :as st)
(def- schema () -> dt/TableSchema
  (dt/make-tableschema 1 "notes" 1 "id"
    (list (dt/make-coldef "id" 'i64 nil "") (dt/make-coldef "title" 'str nil "") (dt/make-coldef "ts" 'i64 nil ""))
    nil 'local))
(def- fill ((s st/DbSnap) (i i64) (n i64)) -> st/DbSnap
  (if (fx>= i n) s
    (match (st/db-snap-put s 1 (dt/make-dbrow i (vec (dt/DbInt i) (dt/DbText "t") (dt/DbInt i))))
      ((res/Err _) s)
      ((res/Ok s2) (fill s2 (fx+ i 1) n)))))
(def p-store ((n i64)) -> i64
  (match (st/db-create-table (st/db-empty-snap "m") (schema))
    ((res/Err _) -1)
    ((res/Ok s) (match (st/db-snap-get (fill s 0 n) 1 0) ((res/Err _) 0) ((res/Ok r) 1)))))
(export-c "probe_store" p-store ((n i64)) -> i64)
```

```lisp
;; aql_store.aln: store_only.aln's imports, schema and fill, plus:
(import db.aql :as aq)
(def p-aql ((n i64)) -> i64
  (match (st/db-create-table (st/db-empty-snap "m") (schema))
    ((res/Err _) -1)
    ((res/Ok s)
     (let ((plan (aq/AqlPLimit (aq/AqlPOrder (aq/AqlPFilter (aq/AqlPPkRange 1 0 n)
                                                (aq/AqlAnd (aq/AqlGe 2 (dt/DbInt 3)) (aq/AqlNot (aq/AqlIsNull 1))))
                                             (list (cons 2 nil)))
                              0 20)))
       (match (aq/aql-run (fill s 0 n) (aq/AqlPProject plan (list 0 2))) ((res/Err _) -2) ((res/Ok rows) (len rows)))))))
(export-c "probe_aql" p-aql ((n i64)) -> i64)
```

```lisp
;; wal_store.aln: store_only.aln's imports and schema, plus:
(import db.embed_wasm_wal :as w)
(def p-wal ((n i64)) -> i64
  (match (st/db-create-table (st/db-empty-snap "m") (schema))
    ((res/Err _) -1)
    ((res/Ok tmpl)
     (match (w/wasm-wal-init tmpl 7 1)
       ((res/Err _) -2)
       ((res/Ok hdr)
        (match (w/wasm-wal-append-put tmpl 1 1 (dt/make-dbrow n (vec (dt/DbInt n) (dt/DbText "t") (dt/DbInt n))))
          ((res/Err _) -3)
          ((res/Ok fr)
           (match (w/wasm-wal-replay tmpl 7 1 (string-append hdr fr))
             ((res/Err _) -4)
             ((res/Ok tup)
              (match (w/wasm-wal-checkpoint tmpl 7 2) ((res/Err _) -5) ((res/Ok ck) (len ck))))))))))))
(export-c "probe_wal" p-wal ((n i64)) -> i64)
```

```lisp
;; fts_only.aln
(import result :as res)
(import db.fts :as fts)
(def p-fts ((n i64)) -> i64
  (let* ((idx (fts/fts-build (fts/fts-config-default) (vec "alpha beta" "alphabet soup" "gamma")))
         (idx2 (car (fts/fts-add-doc idx "alpine lake"))))
    (len (fts/fts-search-prefix idx2 "alp" n))))
(export-c "probe_fts" p-fts ((n i64)) -> i64)
```

```lisp
;; hnsw_only.aln
(import result :as res)
(import db.vector :as v)
(def- ins ((ix v/HnswIndex) (i i64) (n i64)) -> v/HnswIndex
  (if (fx>= i n) ix (ins (v/hnsw-insert ix (f32-vec-make 8 1.5)) (fx+ i 1) n)))
(def p-hnsw ((n i64)) -> i64
  (len (v/hnsw-search (ins (v/hnsw-new (v/VecDistL2) 8 16 64) 0 n) (f32-vec-make 8 1.0) 5 32)))
(export-c "probe_hnsw" p-hnsw ((n i64)) -> i64)
```

```lisp
;; seal_only.aln
(import result :as res)
(import db.backup_enc :as be)
(def- rep ((c str) (n i64) (acc str)) -> str
  (if (fx<= n 0) acc (rep c (fx- n 1) (string-append acc c))))
(def p-seal ((n i64)) -> i64
  (let ((key (rep "k" 32 "")) (salt (rep "s" 16 "")))
    (match (be/backup-enc-seal-siv (rep "p" n "") key salt 1 0)
      ((res/Err _) -1)
      ((res/Ok blob) (match (be/backup-enc-open blob key 0) ((res/Err _) -2) ((res/Ok opened) (len blob)))))))
(export-c "probe_seal" p-seal ((n i64)) -> i64)
```

```lisp
;; crdt_only.aln (exact file)
;; Size probe (scratch, not committed): crdt LWW map + crdt_rga + crdt_wire reachable from scalar exports.
(import result :as res)
(import crdt :as cr)
(import crdt_rga :as rga)
(import crdt_wire :as cw)

;; n copies of c.
(def- rep ((c str) (n i64) (acc str)) -> str
  (if (fx<= n 0) acc (rep c (fx- n 1) (string-append acc c))))

;; Insert n chars, encode the ops, decode them into a fresh replica, return its length.
(def p-rga ((n i64)) -> i64
  (match (rga/rga-new 1)
    ((res/Err _) -1)
    ((res/Ok d)
     (match (rga/rga-insert d 0 (rep "a" n ""))
       ((res/Err _) -2)
       ((res/Ok pr)
        (match (cw/crdt-encode-ops (list (cdr pr)))
          ((res/Err _) -3)
          ((res/Ok bytes)
           (match (cw/crdt-decode-ops bytes (rga/crdt-default-limits))
             ((res/Err _) -4)
             ((res/Ok ops)
              (match (rga/rga-new 2)
                ((res/Err _) -5)
                ((res/Ok d2)
                 (match (rga/rga-apply-ops d2 ops)
                   ((res/Err _) -6)
                   ((res/Ok d3) (rga/rga-len d3))))))))))))))

;; LWW map set + merge, returning 1 when the merged value is visible.
(def p-lww ((ts i64)) -> i64
  (match (cr/lww-set (cr/lww-empty) "k" "v" ts 1)
    ((res/Err _) -1)
    ((res/Ok m) (if (null (cr/lww-get (cr/lww-merge m (cr/lww-empty)) "k")) 0 1))))

(export-c "probe_rga" p-rga ((n i64)) -> i64)
(export-c "probe_lww" p-lww ((ts i64)) -> i64)
```

```lisp
;; full_reuse.aln (exact file)
;; Size probe (scratch): full-profile reuse estimate: store + embed_wasm_wal + fts + hnsw + crdt lww.
(import crdt :as cr)
(import db.embed_wasm_wal :as w)
(import db.fts :as fts)
(import db.store :as st)
(import db.types :as dt)
(import db.vector :as v)
(import result :as res)
(def- schema () -> dt/TableSchema
  (dt/make-tableschema 1 "notes" 1 "id"
    (list (dt/make-coldef "id" 'i64 nil "") (dt/make-coldef "title" 'str nil "") (dt/make-coldef "ts" 'i64 nil ""))
    nil 'local))
(def- fill ((s st/DbSnap) (i i64) (n i64)) -> st/DbSnap
  (if (fx>= i n) s
    (match (st/db-snap-put s 1 (dt/make-dbrow i (vec (dt/DbInt i) (dt/DbText "t") (dt/DbInt i))))
      ((res/Err _) s)
      ((res/Ok s2) (fill s2 (fx+ i 1) n)))))
(def p-store ((n i64)) -> i64
  (match (st/db-create-table (st/db-empty-snap "m") (schema))
    ((res/Err _) -1)
    ((res/Ok s) (match (st/db-snap-get (fill s 0 n) 1 0) ((res/Err _) 0) ((res/Ok r) 1)))))
(def p-fts ((n i64)) -> i64
  (let* ((idx (fts/fts-build (fts/fts-config-default) (vec "alpha beta" "alphabet soup" "gamma")))
         (idx2 (car (fts/fts-add-doc idx "alpine lake"))))
    (len (fts/fts-search-prefix idx2 "alp" n))))
(def- ins ((ix v/HnswIndex) (i i64) (n i64)) -> v/HnswIndex
  (if (fx>= i n) ix
    (ins (v/hnsw-insert ix (f32-vec-make 8 1.5)) (fx+ i 1) n)))
(def p-hnsw ((n i64)) -> i64
  (len (v/hnsw-search (ins (v/hnsw-new (v/VecDistL2) 8 16 64) 0 n) (f32-vec-make 8 1.0) 5 32)))
(def- wschema () -> dt/TableSchema
  (dt/make-tableschema 1 "notes" 1 "id"
    (list (dt/make-coldef "id" 'i64 nil "") (dt/make-coldef "title" 'str nil "") (dt/make-coldef "ts" 'i64 nil ""))
    nil 'local))
(def p-wal ((n i64)) -> i64
  (match (st/db-create-table (st/db-empty-snap "m") (wschema))
    ((res/Err _) -1)
    ((res/Ok tmpl)
     (match (w/wasm-wal-init tmpl 7 1)
       ((res/Err _) -2)
       ((res/Ok hdr)
        (match (w/wasm-wal-append-put tmpl 1 1 (dt/make-dbrow n (vec (dt/DbInt n) (dt/DbText "t") (dt/DbInt n))))
          ((res/Err _) -3)
          ((res/Ok fr)
           (match (w/wasm-wal-replay tmpl 7 1 (string-append hdr fr))
             ((res/Err _) -4)
             ((res/Ok tup)
              (match (w/wasm-wal-checkpoint tmpl 7 2) ((res/Err _) -5) ((res/Ok ck) (len ck))))))))))))
;; LWW map set + merge, returning 1 when the merged value is visible.
(def p-lww ((ts i64)) -> i64
  (match (cr/lww-set (cr/lww-empty) "k" "v" ts 1)
    ((res/Err _) -1)
    ((res/Ok m) (if (null (cr/lww-get (cr/lww-merge m (cr/lww-empty)) "k")) 0 1))))


(export-c "probe_store" p-store ((n i64)) -> i64)
(export-c "probe_fts" p-fts ((n i64)) -> i64)
(export-c "probe_hnsw" p-hnsw ((n i64)) -> i64)
(export-c "probe_wal" p-wal ((n i64)) -> i64)
(export-c "probe_lww" p-lww ((ts i64)) -> i64)
```

</details>

The Web stack probe of section 2 is `stack.aln`, built three ways and run under Node 24.19:

```lisp
;; stack.aln
(import db.vector :as v)
(def p ((n i64)) -> i64 (let (((x f32-vec) (f32-vec-make 128 1.0))) (v/hnsw-slot-count (v/hnsw-build-batch (v/VecDistL2) 128 16 32 (vec-make n x)))))
(export-c "probe" p ((n i64)) -> i64)
```

```bash
build/alien --target wasm32 --caps none --strict-types -O2 --lib --lib-dir lib --wasm-no-tail-call \
  --file stack.aln --out-obj notail.wasm
build/alien --target wasm32 --caps none --strict-types -O2 --lib --lib-dir lib \
  --file stack.aln --out-obj tail.wasm
build/alien --target wasm32 --caps none --strict-types -O2 --lib --lib-dir lib --wasm-no-eh \
  --file stack.aln --out-obj noeh.wasm
```

```js
// run.mjs: node run.mjs <module.wasm> <n>
import fs from 'node:fs';
const [file, n] = process.argv.slice(2);
const { instance } = await WebAssembly.instantiate(fs.readFileSync(file), {});
instance.exports.alien_lib_init();
try { console.log('ok', instance.exports.probe(BigInt(n))); } catch (e) { console.log('trap', e.message); }
```

Results:

- `notail.wasm` with `n = 80`: traps with `Maximum call stack size exceeded`.
- `tail.wasm` with `n = 1000`: completes.
- `noeh.wasm` with `n = 3000`: completes.

The state-slot probes of section 3.3 use `slot.aln`:

```lisp
;; slot.aln
(def put ((x i64)) -> i64 !ffi (progn (ffi-state-set (vec x)) x))
(def get () -> i64 !ffi (let ((st (ffi-state-get))) (if (null st) -1 (vec-ref st 0))))
(export-c "slot_put" put ((x i64)) -> i64)
(export-c "slot_get" get () -> i64)
```

```bash
build/alien --target wasm32 --strict-types -O2 --lib --lib-dir lib --wasm-no-eh --file slot.aln --out-obj slot.wasm
build/alien --strict-types -O2 --lib --lib-dir lib --file slot.aln --out-obj slot.o
cc -O1 -o slot_host slot_host.c slot.o -lpthread
```

```js
// slot.mjs: node slot.mjs
import fs from 'node:fs';
const { instance } = await WebAssembly.instantiate(fs.readFileSync('slot.wasm'), {});
const e = instance.exports;
e.alien_lib_init();
console.log(e.slot_get(), e.slot_put(37n), e.slot_get());
```

```c
/* slot_host.c */
#include <stdint.h>
#include <stdio.h>
extern int32_t alien_lib_init(void);
extern const char *alien_last_error(void);
extern int64_t slot_put(int64_t);
extern int64_t slot_get(void);
int main(void) {
  alien_lib_init();
  long long p = (long long)slot_put(37);
  const char *e = alien_last_error();
  printf("put %lld (%s)\n", p, e ? e : "ok");
  long long g = (long long)slot_get();
  e = alien_last_error();
  printf("get %lld (%s)\n", g, e ? e : "ok");
  return 0;
}
```

Results:

- `node slot.mjs` prints `-1n 37n 37n`: the second export reads back the value the first stored.
- `./slot_host` prints `put 0` and `get 0` (the trap sentinel), each with `FFI: ffi-state-get/set requires main thread`, although it runs on the process's main thread.

Wave 0 turns these probes into `bench/db_mobile/size_report.aln`.
