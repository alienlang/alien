<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# AlienDB User Guide (`exp.db`)

**AlienDB** (`lib/exp/db/`) is a pure-by-default, formally verified, high-performance database built directly on the Alien language, type system, compiler, Lean 4 verifier, and ACR green-actor runtime. One immutable storage core serves:

- **Embedded workloads** (in-process Linux, macOS, iOS, and Android `--lib` C-ABI native libraries with zero libc/FFI overhead for Alien callers).
- **Distributed backend workloads** (shared-nothing ACR green-actor shards, bounded CDC streams, 3-process loopback TCP Raft with Tier 2 `fdatasync` WAL, and LWW CRDT merges).
- **Unified AlienGraph entity-link workloads** (typed Objects, time-ordered Edges, `O(1)` counts, bidirectional inverses, 2-hop traversals, and a built-in 2-tier ACR Leader/Follower read-through cache).
- **SQL rendering, compatibility, and live PostgreSQL wire clients** (parameterized PostgreSQL/SQLite SQL rendering, fast `exp.sql` compatibility, and a loopback PostgreSQL v3.0 Simple + Extended Query TCP server with First-Committer-Wins Snapshot Isolation and `SERIALIZABLE` SSI transactions).

Every workload has two query surfaces over the same state: **AlienQL**, the native typed path (`deftable` / `defquery-*` / `deftxn`, `exp.db.store`, the pager, vector, FTS and JSONB APIs, and the `w9-*` join and index operators), and **SQL** (`exp.db.sql_compat`, `exp.db.sql_w9_engine`, `pgvector` / FTS / `JSONB` SQL, and the PG v3 wire server). AlienQL is the fast path; SQL is the compatibility path, and [section 11](#11-head-to-head-benchmarks-7-databases--mobile-hardware) benchmarks both on identical datasets.

For full architectural rationale, binary format layouts, and formal proof tables, see the [AlienDB Design Specification](ALIEN-DB-DESIGN.md).

---

## Table of Contents

1. [60-Second Quickstart](#1-60-second-quickstart)
2. [Module Map](#2-module-map)
3. [Schema & Query DSL (`exp.db.dsl`)](#3-schema--query-dsl-expdbdsl)
4. [Authoritative MVCC Store, Indexes, SIMD Analytics & SI (`exp.db.store`)](#4-authoritative-mvcc-store-indexes-simd-analytics--si-expdbstore)
5. [Durability Tiers, WAL, Checkpoints & Crash Recovery (`exp.db.storage`, `exp.db.wal`)](#5-durability-tiers-wal-checkpoints--crash-recovery-expdbstorage-expdbwal)
6. [Unified AlienGraph & 2-Tier ACR Cache (`exp.db.graph`, `exp.db.graph_acr`)](#6-unified-aliengraph--2-tier-acr-cache-expdbgraph-expdbgraph_acr)
7. [Distributed ACR Shards, CDC, 3-Process TCP Raft & CRDTs (`exp.db.acr_shard`, `exp.db.acr_raft_tcp`)](#7-distributed-acr-shards-cdc-3-process-tcp-raft--crdts-expdbacr_shard-expdbacr_raft_tcp)
8. [SQL Rendering, SQL Compatibility & PostgreSQL v3.0 Wire Server](#8-sql-rendering-sql-compatibility--postgresql-v30-wire-server)
9. [Embedded Mobile & C-ABI (`--lib` for iOS, macOS, Android, Linux)](#9-embedded-mobile--c-abi---lib-for-ios-macos-android-linux)
10. [Formal Verification, Deterministic Chaos & Differential Fuzzing](#10-formal-verification-deterministic-chaos--differential-fuzzing)
11. [Head-to-Head Benchmarks (7 Databases + Mobile Hardware)](#11-head-to-head-benchmarks-7-databases--mobile-hardware)

---

## 1. 60-Second Quickstart

Run the full AlienDB verification, test, fuzzing, distributed Raft, and benchmark suites directly from the repository root:

```bash
# 1. Core store, packed B+Tree, MVCC/SI, 100-seed ChaosDisk, SQL render/compat, Tier 1/2 fd-* storage
build/alien -O2 --lib-dir lib --file tests/db/run_db_tests.aln --run main

# 2. Deterministic 1,400-seed differential fuzz suite (B+Tree, WAL codecs, SI, SQL, AlienGraph)
build/alien -O2 --lib-dir lib --file tests/db/fuzz_db_test.aln --run main

# 3. Distributed ACR cluster: 8-shard routing, CDC, dedup FSM, PG v3 Extended Query + SI txns, Raft
build/alien --acr -O2 --lib-dir lib --file tests/db/acr_db_test.aln --run main

# 4. Real 3-process loopback TCP Raft cluster with SIGKILL leader failover & restart catch-up
build/alien --acr -O2 --lib-dir lib --file tests/db/raft_tcp_test.aln --run main

# 5. Unified AlienGraph + 2-tier ACR Leader/Follower cache with refill fencing & anti-entropy
build/alien --acr -O2 --lib-dir lib --file tests/db/graph_test.aln --run main

# 6. Formal verification: native verifier + 10 Lean 4 extracted contracts + 129 sealed public theorems in AlienDbSafety.lean (139 public proofs, 0 sorry)
build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify-native --json
build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify --json
build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/db/AlienDbSafety.lean

# 7. Native -O2 relational, AlienGraph entity-link, and 8-shard ACR benchmarks
build/alien -O2 --lib-dir lib --file bench/db/bench_aliendb.aln --out-elf /tmp/bench_alndb && /tmp/bench_alndb --call main
build/alien -O2 --lib-dir lib --file bench/db/bench_graph_alndb.aln --out-elf /tmp/bench_graph && /tmp/bench_graph --call main
build/alien --acr -O2 --lib-dir lib --file bench/db/bench_aliendb_acr.aln --out-elf /tmp/bench_acr && ALIEN_ACR_WORKERS=8 /tmp/bench_acr --call main

# 8. --strict-types embedded stack (store, sql_render, CHECK, fts, jsonb, vector, pager) as a zero-clang AArch64 ELF
build/alien --target aarch64-linux -O2 --strict-types --lib-dir lib --file tests/db/w9_strict_aot_test.aln --bin /tmp/w9_aot
qemu-aarch64 /tmp/w9_aot   # or run natively on an AArch64 Linux host; prints W9_STRICT_AOT_OK

# 9. Paired AlienQL vs SQL benchmark on identical datasets (prints Markdown tables, ALIENQL_VS_SQL_OK)
build/alien --strict-types -O2 --lib-dir lib --file bench/db/bench_alienql_vs_sql.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file bench/db/bench_alienql_vs_sql.aln --run main-pager-1m
```

---

## 2. Module Map

All AlienDB library code lives under `lib/exp/db/` as **50 opt-in modules (46,792 LOC, every file `<= 1,972` LOC)**, split cleanly between a pure `--caps none --strict-types` core and thin host/ACR shells. All 50 build under `--strict-types -O2`; 48 of 50 also build as `--acr --strict-types -O2` ELFs, and the 2 C-ABI `--lib` modules (`embed_c`, `embed_reactive`) build as stock `--strict-types -O2 --lib` objects and as `--acr -O2 --lib` objects (the CLI refuses `--acr` together with `--strict-types` for ACR objects):

| Module | Purity / Effects | Responsibility |
|---|---|---|
| `lib/exp/db/types.aln` | Pure (`--caps none`) | `DbErr`, `DbVal`, `ColDef`, `TableSchema`, 61-bit checked math (`db-i64-*`), RFC 3629 UTF-8/NUL validation, fail-closed LE binary codecs, L1 Slicing-by-4 Castagnoli CRC32C (`crc32c-*`). |
| `lib/exp/db/btree.aln` | Pure (`--caps none`) | Persistent packed cache-line B+Tree (`IntOrdTree`, fanout 16..32, O(1) `iord-size`, zero-`reverse` `iord-top-desc`, `iord-range-desc`) and generic AVL `OrdTree`. |
| `lib/exp/db/store.aln` | Pure (`--caps none`) | Authoritative `DbSnap` root, hash & ordered secondary indexes with HOT skip-unchanged updates, snapshot-keyed SIMD `ColSegment` (`i64-vec`), strictly serializable `db-exec-txn`, and 4-precondition First-Committer-Wins SI (`db-begin-si`, `db-commit-si`, `db-prune-expired`). |
| `lib/exp/db/wal.aln` | Pure (`--caps none`) | 64B `ADBM v1` manifest, `ADBC v1` checkpoint, 36B `ADBW v1` WAL header, 32B header-CRC32C `ADBF` frames (both `WAL-F-SINGLE-OP` compact atomic frames and multi-op `BEGIN`/`OP`/`COMMIT` frames), strict replay FSM (`wal-replay`), offline prefix recovery (`wal-salvage`). |
| `lib/exp/db/chaos_disk.aln` | Pure (`--caps none`) | Deterministic crash/power-loss/torn-append/bit-flip/EIO disk simulator (`ChaosDisk`) for reproducible recovery testing. |
| `lib/exp/db/dsl.aln` | Pure (`--caps none`) | Hygienic compile-time schema & query macros: `deftable`, `deftxn`, `defquery-pk`, `defquery-sum-ge`. |
| `lib/exp/db/sql_render.aln` | Pure (`--caps none`) | Relational query optimizer (`opt-query-plan`), SQLi-immune identifier quoting (`sql-quote-ident`), parameterized PostgreSQL (`$1`) and SQLite (`?1`) DDL/query/EXPLAIN renderers. |
| `lib/exp/db/sql_compat.aln` | Pure (`--caps none`) | SQL compatibility layer (`db-sql-query`, `db-sql-exec`) combining a direct `DbSnap` fast path with full `exp.sql` fallback and diff-only WAL staging. |
| `lib/exp/db/graph.aln` | Pure (`--caps none`) | Unified AlienGraph entity-link store: `GraphObj`, `GraphEdge`, dual `by-id2` HAMT + packed B+Tree `by-time` indexes, O(1) `edge_count`, bidirectional inverses, versioned tombstones, refill-fence predicate, 2-hop neighbor traversal, and AlienGraph SQL rendering. |
| `lib/exp/db/storage.aln` | `!fs !fs-ro !try` | Tier 0 (`DurableMemory`), Tier 1 (`DurableWalBuffered`, persistent open WAL fd), and Tier 2 (`DurableTier2Sync`, persistent `<dir>/LOCK` `flock`, `fdatasync`, `fd-fsync-dir`, `disk-db-exec-batch-checked` group commit, writer fencing via `DiskTxnOut`). |
| `lib/exp/db/acr_shard.aln` | `!actors !fs !fs-ro !try` | Shared-nothing `DbShard` and N-shard `DbCluster`, bounded CDC with `DbChangeGap`, `DedupState` idempotency FSM, in-process 3-node `RaftDbShard`, and LWW CRDT merge helpers. |
| `lib/exp/db/acr_raft_tcp.aln` | `!actors !net !fs !fs-ro !try` | Real multi-process loopback TCP Raft database cluster over `acr_net` + Tier 2 `DiskDb`, content-CRC32C snapshots, ReadIndex linearizable reads, and `raft-tcp-node-main` CLI runner. |
| `lib/exp/db/acr_pg_srv.aln` | `!actors !net !fs !try` | Loopback (`127.0.0.1`) PostgreSQL v3.0 Simple + Extended Query (`Parse`/`Bind`/`Describe`/`Execute`/`Close`/`Flush`/`Sync`) TCP server with DML (`INSERT`/`UPDATE`/`DELETE`) and SI `BEGIN`/`COMMIT`/`ROLLBACK` (`40001` conflict detection). |
| `lib/exp/db/pg_w7_dispatch.aln` | `!actors !io !try` | Wave 7 unified dispatch for `acr_pg_srv`: window functions and subqueries (`sql_win`), pgvector DDL and k-NN (`vector_sql`), BM25 FTS (`fts`), JSONB operators (`jsonb`), cost-based `EXPLAIN [ANALYZE]` (`sql_plan`), `FOREIGN KEY` / `CHECK` enforcement, and the server-level `SERIALIZABLE` SSI coordinator (`ssi`). |
| `lib/exp/db/pg_w8_ext.aln` | `!actors !io !net !try` | Wave 8 PG v3 server extensions: transactional `LISTEN`/`UNLISTEN`/`NOTIFY` (`'A'` wire frames, rollback/40001 silence, 20 ms async idle push), server-side incremental HNSW & BM25 cache (`W8Hub`, `0.18-0.21 ms` HNSW / `0.25-0.30 ms` BM25 p50 across 5k-row live TCP queries), WAL-replicated `ALTER TABLE ADD/DROP COLUMN` & `CREATE [OR REPLACE] VIEW`, and `DISTINCT ON`. |
| `lib/exp/db/acr_dist_sql.aln` | `!actors !io !fs !fs-ro !try` | Distributed multi-shard SQL router & scatter-gather coordinator: range-partitioned ACR shard actors, epoch-fenced routing, 1-shard PK/range pruning, cross-shard atomic 2PC over durable `acr_2pc` journal, parallel partial-aggregate/GROUP BY/ORDER BY LIMIT reduction, zero-downtime live online splits (`SELECT aliendb_split(k)`), and optional `acr_elastic` follower reads. |
| `lib/exp/db/acr_dist_pg.aln` | `!actors !io !net !try` | Loopback PostgreSQL v3.0 Simple + Extended Query TCP frontend (`dist-sql-pg-serve`) serving `acr_dist_sql` clusters directly to external `pg8000` & Node.js clients. |
| `lib/exp/db/pitr.aln` | `!fs !fs-ro !io !try` | Online MVCC hot backup (`APIT` v1 atomic `.tmp`+`fdatasync`+`rename`), continuous live `DiskDb` `ADBW` WAL archiving (`APWS`/`APIA` v1, CRC32C-authenticated headers & segments), exact Point-in-Time Recovery (`pitr-restore-to-lsn` / `pitr-restore-to-ts`), and unified tombstone vacuum across HNSW, FTS, and `DiskDb` WAL epochs. |
| `lib/exp/db/graph_acr.aln` | `!actors` | Distributed 2-tier ACR `GraphLeader` / `GraphFollower` cluster with read-through caching, update-before-ack RYW, version-fenced refills, `GraphFFlushAll`, canonical cross-shard inverse routing, and anti-entropy repair. |
| `lib/exp/db/embed_c.aln` | Pure (`--caps none`, `--lib`) | Stateless C-ABI `(export-c ...)` library surface cross-compilable to Linux x86-64, macOS/iOS/iOS-Sim arm64, and Android aarch64. |
| `lib/exp/db/tier25.aln` | `!fs !fs-ro !try !actors` | Tier 2.5 Larger-than-RAM engine: `ACOL` mmap cold columnar segments + zone maps, `ACZ4` LZ4 checkpoints (>5x ratio), `ADLT` incremental deltas, and async ACR background compactor. |
| `lib/exp/db/tier25_auto.aln` | `!fs !fs-ro !try` | Automatic Tier 2.5 engine (`Tier25Db`): hot->cold `ACOL` spill past threshold, `ACZ4`+`ADLT`+WAL atomic crash recovery, and hot+cold zone-map-pruned `SUM`/`COUNT`/SQL `BETWEEN` pushdown. |
| `lib/exp/db/sql_exec.aln` | Pure (`--caps none`) | Bounded relational SQL execution (`INNER`/`LEFT` hash `JOIN`, `GROUP BY`/`HAVING`/aggregates, `ORDER BY`/`LIMIT`/`OFFSET`/`DISTINCT`). |
| `lib/exp/db/sql_adv.aln` | Pure (`--caps none`) | Advanced SQL execution (`UPSERT ON CONFLICT DO NOTHING/UPDATE RETURNING`, multi-CTE `WITH`, multi-row `VALUES`, `EXPLAIN`). |
| `lib/exp/db/acr_pg_auth.aln` | `!io !fs-ro !try` | PostgreSQL v3.0 RFC 5802 `SCRAM-SHA-256` auth (`exp.crypto` SHA-NI), `SSLRequest -> 'S'` TLS 1.3 upgrade (`acr_tls`), and unified `PgTransport`. |
| `lib/exp/db/dw_bridge.aln` | Pure + `!actors` | Zero-ETL AlienDB <-> AlienDW `ColSegment` fast path (72x-83x vs row ingest) and isolated-RPC live concurrent ACR HTAP view (178k tx/s OLTP + 1.1k rollups/s OLAP). |
| `lib/exp/db/acr_2pc.aln` | `!io !fs !fs-ro !try !actors` | Cross-shard 2PC coordinator/participant over TCP with `fdatasync` CRC32C decision/prepare logs, CAS `expected-ver`, participant log replay, and strict `LogComplete` gating. |
| `lib/exp/db/acr_raft_2pc.aln` | `!io !fs !fs-ro !try !actors` | HA Raft-group-per-shard Cross-Shard 2PC (3 persistent Raft replicas per shard; shard leader crash mid-2PC commits atomically via leader failover). |
| `lib/exp/db/vector.aln` | Pure (`--caps none`) | Native SIMD Vector Search (`HnswIndex`, `FlatVecIndex`, `IvfSq8Index`, fused `f32-beam-search`, L2/Cosine/IP, tombstones, hybrid `DbSnap` filter, `AVEC` v1) beating C++ `hnswlib` on both uniform & clustered. |
| `lib/exp/db/vector_quant.aln` | Pure (`--caps none`) | Compressed ANN quantization (`Bq1Index` 32x smaller 1-bit codes + rerank, `Pq8Index` 8x-16x product quantization, `AVQ1` CRC32C codec). |
| `lib/exp/db/vector_acr.aln` | `!actors` | Multi-core ACR parallel HNSW search pools, `pmap` shared-index search (beating 8-thread `hnswlib` at 100k x 128-d), and parallel sharded builds. |
| `lib/exp/db/vector_sql.aln` | Pure (`--caps none`) | `pgvector`-compatible SQL vector literals (`'[...]'`), `<->`/`<=>`/`<#>` operators, `CREATE INDEX ... USING hnsw|flat|bq1`, and filtered top-K queries. |
| `lib/exp/db/ssi.aln` | Pure (`--caps none`) | True Serializable Snapshot Isolation (Cahill et al. `SIREAD` key/range/table locks, rw-antidependency pivot abort `40001`, sticky GC conflict flags, 18 Lean 4 SSI proofs). |
| `lib/exp/db/sql_win.aln` | Pure (`--caps none`) | SQL window functions (`ROW_NUMBER`/`RANK`/`DENSE_RANK`/`LAG`/`LEAD`/`SUM`/`AVG`/`COUNT`/`MIN`/`MAX OVER`), `IN`/`EXISTS`/scalar/derived subqueries, `FOREIGN KEY` (`RESTRICT`/`CASCADE`/`SET NULL`), `CHECK`. |
| `lib/exp/db/sql_plan.aln` | Pure (`--caps none`) | Cost-based SQL query planner (table/NDV/min-max stats, PK/B+Tree/cold zone-map/hash-join reordering) + `EXPLAIN` / `EXPLAIN ANALYZE`. |
| `lib/exp/db/pager.aln` | `!fs !fs-ro !try` | Larger-than-RAM 4 KiB slotted-page (`APG1`) CLOCK buffer-pool B+Tree with persistent `io_uring`, physiological CRC32C WAL, dual-meta fuzzy checkpoint & `flock` (beats SQLite3 4/4 on 1M rows in 16 MiB pool). |
| `lib/exp/db/fts.aln` | Pure (`--caps none`) | Pure BM25 full-text search (delta-varint `AFTS` v1 codec, AND/OR/phrase/prefix, stemming, stopwords, tombstones) + Hybrid Vector+BM25 RRF beating SQLite FTS5 1.5x-55x. |
| `lib/exp/db/jsonb.aln` | Pure (`--caps none`) | Compact binary `JSONB` (`AJNB` v1, sorted binary-searchable keys, `->`/`->>`/`#>`/`#>>`/`@>`/`?`/`?\|`/`?&`/`jsonb-set`) + `JsonbGinIndex` (162x vs unindexed SQLite). |
| `lib/exp/db/acr_elastic.aln` | `!actors !io !fs !fs-ro !try` | Zero-downtime online Raft shard splitting (`SnapshotCopy -> DualWriteCatchup -> AtomicCutover`), epoch-fenced router, and Raft `ReadIndex` + bounded-staleness follower reads. |
| `lib/exp/db/acr_cdc_durable.aln` | `!actors !io !fs !fs-ro !try` | Synced WAL-backed resumable CDC streams (`acked-lsn + 1` after consumer crash) and transactional PostgreSQL-style `LISTEN`/`NOTIFY` pub/sub broker. |
| `lib/exp/db/acr_mtls.aln` | `!actors !io !fs-ro !try` | Authenticated loopback/inter-node TLS 1.3 framed RPC adapter over `lib/acr_tls.aln` with pinned server keys, 32-byte PSK transcript MAC, and exact 4 MiB frame cap. |
| `lib/exp/db/embed_reactive.aln` | `--lib` C-ABI | Ultra-compact (`214 KiB` arm64 `.o`) zero-dependency reactive query/subscription C-ABI layer (`alndb_react_*`) with dirty-table tracking, exact 128-bit sums, and slot-reusing unsubscribe. |
| `lib/exp/db/vector_1m.aln` | Pure (`--caps none`) | Wave 9 1M-scale compact quantized vector index (`CompactVecIndex`: `CompactSq8` 128 B/vec, residual `CompactSq2` 32 B/vec, residual `CompactBq1` 16 B/vec) over IVF coarse lists (up to 4,096), L2/Cosine/IP, tombstones, and CRC32C-sealed `AV1M` v1 fail-closed codec. |
| `lib/exp/db/vector_1m_io.aln` | `!fs !fs-ro !try` | 2-pass streaming `CompactVecIndex` build from raw `.f32` files (512-vector chunks), exact `f32` rerank via `fd-pread-u8` / `fd-mmap-ro`, and atomic `AV1M` save (`.tmp` + `fdatasync` + `rename`) and load. |
| `lib/exp/db/sql_w9_engine.aln` | Pure + `!fs !fs-ro !try` shell | Wave 9 SQL engine: `INNER`/`LEFT`/`RIGHT` Hash Join (`w9-hash-join`) and Sort-Merge Join (`w9-sort-merge-join`) with SQL `NULL` semantics, WAL-replicated composite B+Tree indexes (`CREATE [UNIQUE] INDEX i ON t (a, b [, c])`, `w9-cidx-seek` / `w9-cidx-range`), materialized views (`CREATE` / `REFRESH` / `DROP MATERIALIZED VIEW`), `ANALYZE`, `CREATE TABLE ... USING pager` tables, and `BACKUP TO` / `VACUUM` / `CHECKPOINT`. |
| `lib/exp/db/sql_cidx_core.aln` | Pure (`--caps none`) | Order-preserving, NUL-free composite key encoder (exact IEEE-754 `f64` order, `NaN` last) and DML maintenance core shared by `sql_compat` and `sql_w9_engine`, so embedded and PG wire DML keep composite indexes identical. |
| `lib/exp/db/acr_dist_w9.aln` | `!actors !io` | Wave 9 distributed SQL helpers for `acr_dist_sql`: exact cross-shard vector and BM25 ranking, co-located and broadcast joins, distributed Cahill SSI certification over pinned shard snapshots, live `SELECT aliendb_merge(k)` range merges, and rebalance policy. |
| `lib/exp/db/fts_codec.aln` | Pure (`--caps none`) | `AFTS` v1 wire codec and bytewise token normalization split out of `exp.db.fts` (exports unchanged; non-Boolean tombstones rejected even under a valid CRC). |
| `lib/exp/db/pager_wb.aln` | Pure + fd helpers | `pager-put-batch` ordering (stable LSD radix sort, last put of a repeated key wins) plus the CRC32C page seal, layout checks, meta page codec and positional I/O helpers of `exp.db.pager`. |
| `lib/exp/db/acr_pg_fast.aln` | Pure (`--caps none`) | PG v3 Extended Query fast paths for `acr_pg_srv`: cached `NoData` Describe answers, per-statement `RowDescription` memo (`PgDescMemo`) keyed by a schema fingerprint, and the READ COMMITTED commit-replay log (`PgRLog`) that re-executes additive-increment blocks on a fresh snapshot instead of answering `40001`. |

---

## 3. Schema & Query DSL (`exp.db.dsl`)

`exp.db.dsl` compiles table declarations and hot queries into native Alien structs, checked schemas, typed functions, SIMD loops, and SQL ASTs at compile time:

```lisp
(import exp.db.types :as dbt)
(import exp.db.dsl :as dsl)
(import exp.db.sql_render :as sr)

;; 1. Declare a typed table: emits struct Account, account-schema, account->dbrow, and HAMT helpers
(dsl/deftable Account
  (:id 1) (:version 1) (:sync raft)
  (:pk id i64)
  (:col name str)
  (:col balance i64 (>= balance 0))
  (:col tier i64)
  (:index idx_tier tier))

;; 2. Compile a typed PK point lookup (first-class function + SQL QueryAst)
(dsl/defquery-pk q-get-account Account "id")

;; 3. Compile a 4x-unrolled SIMD filtered-SUM scan over packed i64-vec + SQL QueryAst
(dsl/defquery-sum-ge q-sum-rich Account "balance")

;; 4. Pure transaction with inline refinement contract verified by --verify-native and Lean 4 --verify
(dsl/deftxn transfer-balance
    ((src-bal i64 (and (>= src-bal 0) (<= src-bal 500000000000000000)))
     (dst-bal i64 (and (>= dst-bal 0) (<= dst-bal 500000000000000000)))
     (amount i64 (and (>= amount 0) (<= amount src-bal))))
    -> (i64 (= result (+ src-bal dst-bal)))
  (+ (- src-bal amount) (+ dst-bal amount)))

;; 5. Render the exact same schema & query to parameterized PostgreSQL or SQLite SQL
(let* ((ddl-pg (sr/db-render-ddl (sr/DialectPostgres) (account-schema)))
       (sql-pg (sr/db-render-query (sr/DialectPostgres) (q-sum-rich-ast 500))))
  ...)
```

**Numeric contract**: Alien `i64` is a signed 61-bit fixnum (`[-2^60, 2^60 - 1]`). Use `dbt/db-i64-add`, `dbt/db-i64-sub`, and `dbt/db-i64-mul` when checked overflow detection is required; non-finite `DbReal` (`NaN`, `+/-Inf`) and invalid UTF-8 / embedded NUL strings fail closed at the store and codec boundaries.

---

## 4. Authoritative MVCC Store, Indexes, SIMD Analytics & SI (`exp.db.store`)

All tables, primary key HAMTs, secondary hash/ordered indexes, schema versions, and commit history live under one immutable root (`DbSnap`), giving **lock-free MVCC snapshot reads** with zero copy-on-read overhead.

### Single-Writer Strictly Serializable Transactions (`db-exec-txn`)

```lisp
(import result :as res)
(import exp.db.store :as st)

(let* ((eng0 (st/db-engine-new "0123456789abcdef" 100000))
       (res1 (st/db-exec-txn eng0
               (lambda ((tx st/DbTxn))
                 (match (st/db-txn-create-table tx (account-schema))
                   ((res/Err e) (res/Err e))
                   ((res/Ok tx1)
                    (match (st/db-txn-put tx1 1 (account->dbrow (make-account 1 "alice" 500 1)))
                      ((res/Err e) (res/Err e))
                      ((res/Ok tx2) (res/Ok (cons tx2 'ok))))))))))
  ;; On Ok: returns (tuple eng1 'ok committed-ops)
  ...)
```

### Optimistic First-Committer-Wins Snapshot Isolation (`db-begin-si` / `db-commit-si`)

For concurrent readers/writers, `db-begin-si` issues a bounded lease (`lease-id`, `snap-tx`, `deadline-ms`). At commit time, `db-commit-si` enforces **4 fail-closed preconditions**:
1. Active lease exists (`lid > 0`, registered in `leases`, not expired against `now-ms`).
2. `db-uuid` and `snap-tx` match the engine's committed state.
3. No schema version drift occurred on any touched table since `snap-tx`.
4. **First-Committer-Wins**: no committed transaction after `snap-tx` modified any `(table-id, pk)` in the staged write set (overlapping writes return `DbErrConflict`; disjoint writes both commit cleanly).

Call `(st/db-prune-expired eng now-ms)` periodically to reclaim abandoned leases and advance the MVCC history watermark.

### Snapshot-Keyed SIMD Analytics (`ColSegment`)

`(st/db-ensure-col-segment snap tid col-idx)` materializes a contiguous `i64-vec` column projection cached by `(tid, col-idx)` inside `snap` and automatically invalidated on table writes. Pair it with `dsl/defquery-sum-ge` or `st/db-col-sum-where-ge` for **~1.0 ms** 1,000,000-row filtered scans (7.7x faster than DuckDB, 31x faster than SQLite3).

---

## 5. Durability Tiers, WAL, Checkpoints & Crash Recovery (`exp.db.storage`, `exp.db.wal`)

AlienDB distinguishes three explicit durability tiers so applications never mistake buffered writes for power-loss durability:

| Mode | Mechanism | Writer Lock | Recovery |
|---|---|---|---|
| `DurableMemory` (Tier 0) | In-memory `DbEngine` only | None | Volatile |
| `DurableWalBuffered` (Tier 1) | Persistent open `O_APPEND` WAL fd (`fd-write-append`; one `pwrite` per commit, falling back to `append-file` when it is `ENOSYS`, as on the Apple PAL) | `<dir>/LOCK` (`LOCK_EX \| LOCK_NB`; kept unlocked where `flock` is `ENOSYS`, as on the Apple and Windows PAL) | Survives process crash; no per-txn `fdatasync` |
| `DurableTier2Sync` (Tier 2) | Persistent open WAL fd + one real `fd-fdatasync` per commit + `fd-fsync-dir` on epoch roll; the WAL extent grows in 256 KiB `fd-fallocate-keep-size` chunks so EOF always equals the logical WAL end | `<dir>/LOCK` (`LOCK_EX \| LOCK_NB`) | Crash & power-loss durable |

### Opening, Transacting, Group Commit & Fencing

```lisp
(import exp.db.storage :as stor)

;; Create or reopen a Tier 2 fdatasync database
(match (stor/disk-db-create "/tmp/my_alndb" "0123456789abcdef"
                            (stor/DurableTier2Sync) 100000 1048576)
  ((res/Err e) ...)
  ((res/Ok ddb0)
   ;; Always prefer disk-db-exec-txn-checked so uncertain I/O errors fence the handle!
   (match (stor/disk-db-exec-txn-checked ddb0
            (lambda ((tx st/DbTxn)) ...))
     ((stor/DiskTxnOk ddb1 ret)
      ;; Group-commit N transactions into ONE fdatasync (one write per 64 MiB chunk)
      (match (stor/disk-db-exec-batch-checked ddb1 txn-bodies)
        ((stor/DiskTxnOk ddb2 rets) (stor/disk-db-close ddb2))
        ((stor/DiskTxnErr ddb-fenced e) (stor/disk-db-close ddb-fenced))))
     ((stor/DiskTxnErr ddb-fenced e)
      ;; Handle is fenced: close and reopen via disk-db-open-mode to recover active epoch
      (stor/disk-db-close ddb-fenced)))))
```

### On-Disk Format & Offline Salvage

- **Epoch pairing**: `MANIFEST` (`64B` `ADBM v1`, atomically renamed after `fdatasync` + `fd-fsync-dir`) points to immutable `ckpt.<E>.adbc` + `wal.<E>.adbw`.
- **Compact & multi-op WAL frames**: Single-op transactions write one self-contained `WAL-F-SINGLE-OP` frame (`107 B` for a 4-int row, header CRC32C + payload CRC32C); multi-op transactions write non-interleaved `BEGIN`/`OP`/`COMMIT` frames.
- **Torn tail vs mid-log corruption**: `disk-db-open-mode` automatically discards an incomplete EOF tail and rolls epoch `E -> E+1` cleanly; any mid-log CRC or FSM violation fails closed (`DbErrCorruptWal`). For offline disaster recovery, `(wal/wal-salvage base-snap epoch raw-wal)` recovers the longest valid committed prefix before corruption.

### Shared Low-Level `fd-*`, Read-Only `mmap`, and Persistent `io_uring` Builtins (Linux x86-64 & AArch64)

Alien provides 29 portable storage I/O builtins shared across AlienDB and AlienDW, plus two pure CRC32C builtins:
- **15 fd syscalls (`src/xa_air_rt_w1_fd.aln`)**: `fd-open` (`0=RDONLY, 1=WRONLY, 2=RDWR, 4=CREAT, 8=EXCL, 16=TRUNC, 32=APPEND, 64=NOFOLLOW`, always forcing `O_CLOEXEC`), `fd-close`, `fd-size`, `fd-pread`, `fd-pwrite`, `fd-write-append`, `fd-pread-u8`, `fd-pwrite-u8` (alias `fd-pwrite-u8-slice`), `fd-fdatasync`, `fd-ftruncate`, `fd-fallocate` (`fallocate(fd, 0, off, len)`: reserves and zero-extends EOF), `fd-fallocate-keep-size` (`FALLOC_FL_KEEP_SIZE`: reserves blocks, EOF unchanged), `fd-fsync-dir`, and `fd-flock` (a descriptor outside `0..2^31-1` fails with `-9` (`-EBADF`) before reaching the kernel, or raises in `fd-pread`/`fd-pread-u8`, preventing 32-bit truncation aliasing; `fd-fallocate*` return `-22` for `off < 0` or `len <= 0` and `-38` (`-ENOSYS`) on the Apple and Windows PAL).
- **2 pure CRC32C builtins (`src/xa_air_rt_w1_fd.aln`, allowed under `--caps none`)**: `(crc32c-u8-vec seed buf off len)` and `(crc32c-str seed s off len)` chain a finished Castagnoli CRC exactly like `dbt/crc32c-update`. x86-64 uses the SSE4.2 `crc32` instruction (`rt_crc32c_hw`, about 18 ns per 128 bytes) when the startup CPUID probe (or, in C-hosted objects and libraries, the first call) finds SSE4.2 and `ALIEN_NO_SSE42=1` is unset; AArch64, Wasm and older x86-64 CPUs use a bit-identical slicing-by-4 loop (about 0.9 ns per byte).
- **7 read-only `mmap` handle builtins (`src/xa_air_rt_w1_uring.aln`)**: `fd-mmap-ro` (`S_IFREG` + `fstat` EOF guard `offset + len <= st_size` against `SIGBUS`, returning an opaque spinlock-protected generation-checked handle `(gen << 8) | slot_idx`), `fd-munmap`, `fd-mmap-len`, `fd-mmap-read-u8`, `fd-mmap-read-i64`, and zero-decode bulk typed readers `fd-mmap-read-i64-vec` & `fd-mmap-read-f64-vec` (allocating genuine `i64-vec`/`f64-vec` slices for checkpoints and columnar stripes).
- **7 `io_uring` batch & persistent-ring builtins (`src/xa_air_rt_w1_uring.aln`)**: ephemeral `uring-probe`, `uring-batch-pwrite-sync`, `uring-batch-pread-u8`, plus 64-slot persistent mapped ring handles `uring-open` (maps SQ/CQ/SQEs once with `IORING_FEAT_SINGLE_MMAP` & transparent fallback), `uring-close` (drains active users before unmap/close while preserving monotonic generation), `uring-ring-pwrite-sync`, and `uring-ring-pread-u8` (zero-GC direct `io_uring_enter` submission with `-EBUSY` concurrency guard and `>sq_entries` chunking). In `exp.db.storage`, `disk-db-read-ckpt-mmap`, `disk-db-put-row-fast`, and `disk-db-exec-batch-uring` build directly on these primitives.
- **8 pure SIMD gather-dot & best-first beam builtins (`src/xa_air_rt_w1_data.aln`, `src/xa_air_rt_w1_data_bytes.aln`, allowed under `--caps none`)**: `f32-vec-dot-batch`, `f32-vec-dot-rows`, `f32-vec-dot-at` (4-row interleaved AVX2+FMA / NEON / scalar), `f64-beam-{reset,merge,pop,sort}`, `f32-beam-step`, and `f32-vec-rng-select`, powering `exp.db.vector` with zero-allocation old-space FBIP updates when unshared and live `qemu-aarch64` parity.

### Automatic Tier 2.5 Cold Segments, LZ4/Delta Checkpoints & Background Compactor (`exp.db.tier25`, `exp.db.tier25_auto`)

- **Mmap cold columnar segments (`ACOL` v1)**: `tier25-write-cold-segment` writes 8-byte-aligned columnar payloads with per-column `(min, max)` zone maps and trailing Castagnoli CRC32C atomically (`fdatasync` + `sys-rename` + `fd-fsync-dir`). `tier25-open-cold-segment` maps via `fd-mmap-ro` without hydrating columns onto the GC heap; `tier25-cold-read-i64-slice`, `tier25-cold-read-f64-slice`, `tier25-cold-sum-i64`, `tier25-cold-range-sum-i64`, and `tier25-cold-batch-read-pages` stream cold chunks on demand.
- **Automatic hot->cold storage engine (`Tier25Db` in `exp.db.tier25_auto`)**: automatically spills hot rows into immutable `ACOL` segments past `spill-threshold`, compacts `ACZ4` LZ4 (>5x ratio: `132,668 B -> 26,066 B`) + `ADLT` delta chains + WAL tail atomically on reopen, and pushes `SUM`/`COUNT`/SQL `BETWEEN` range predicates into cold `(min, max)` zone maps (**1.03-1.10 ms** selective scan across **2,010,000 rows** using only **3.19 MB** peak live GC heap vs **32.16 MB** cold payload).
- **LZ4-compressed checkpoints (`ACZ4` v1), incremental deltas (`ADLT` v1) & async ACR compactor**: 64 MiB decompression bomb cap, pre-decompression CRC32C + post-decompression `xxh32` validation, bit-exact deltas (`tier25-diff-snap`/`tier25-apply-delta`), and off-writer background compaction (`tier25-compactor-*`).

---

## 6. Unified AlienGraph & 2-Tier ACR Cache (`exp.db.graph`, `exp.db.graph_acr`)

Instead of stitching together separate relational, cache, graph, and invalidation stacks, AlienDB implements the AlienGraph Object/Edge model natively over its packed cache-line B+Tree (`IntOrdTree`) and ACR green actors:

```lisp
(import exp.db.graph :as gr)
(import exp.db.graph_acr :as gacr)

;; 1. Pure embedded AlienGraph
(let* ((g0 (gr/graph-register-inverse (gr/graph-empty) 'peer 'peer))
       (g1 (gr/graph-obj-add g0 1 'service "gateway"))
       (g2 (gr/graph-obj-add g1 2 'service "router"))
       ;; Atomic same-shard bidirectional inverse maintenance + O(1) count + time-ordered B+Tree
       (g3 (gr/graph-edge-add g2 1 'peer 2 1700000001 "primary"))
       (cnt (gr/graph-edge-count g3 1 'peer))                    ;; => 1 in O(1)
       (top (gr/graph-edge-range g3 1 'peer 0 10))               ;; => newest-first (time DESC, id2 DESC)
       (hop2 (gr/graph-2hop-neighbors g3 1 'peer 5 5)))          ;; => 2-hop distinct neighbor count
  ...)

;; 2. Distributed 2-tier ACR cluster: 4 authoritative Leader shards + 2 read-through Follower caches
(let* ((cl (gacr/graph-cluster-start 4 2 4096))
       (_  (gacr/graph-cluster-register-inverse cl 'peer 'peer))
       (_  (gacr/graph-cluster-obj-add cl 0 10 'service "gateway"))  ;; update-before-ack RYW on follower 0
       (_  (gacr/graph-cluster-edge-add cl 0 10 'peer 21 1700000005 "link"))
       (o  (gacr/graph-cluster-obj-get cl 1 10))                     ;; read-through miss -> refill on follower 1
       (_  (gacr/graph-cluster-anti-entropy-sync cl))                ;; repairs any dropped async inverse edges
       (_  (gacr/graph-cluster-stop cl)))
  ...)
```

**Consistency guarantees**:
- **Same-shard**: atomic forward + inverse updates (proved in Lean 4 for both distinct and self-inverse types).
- **Cross-shard**: canonical write-owner routing (`shard(min(id1, id2))` for self-inverse types like `PEER`) assigns monotonic `(ver, tombstone)`, replicates idempotently, and converges under `graph-cluster-anti-entropy-sync`.
- **Follower refill fencing**: followers maintain monotonic `inv-ver` maps preserved across `GraphFFlushAll`, rejecting any delayed in-flight refill with `ver < inv-ver` (proved in Lean 4).

---

## 7. Distributed ACR Shards, CDC, 3-Process TCP Raft & CRDTs (`exp.db.acr_shard`, `exp.db.acr_raft_tcp`)

### Shared-Nothing N-Shard ACR Cluster + Bounded CDC

```lisp
(import exp.db.acr_shard :as sh)
(import exp.db.storage :as stor)

;; Start an 8-shard shared-nothing cluster (overflow-safe partition routing across full i61 PK range)
(match (sh/db-cluster-start 8 "/tmp/alndb_cluster" (stor/DurableWalBuffered) 100000 65536)
  ((res/Err e) ...)
  ((res/Ok cl)
   (let* ((_ (sh/db-cluster-create-table cl (account-schema) 2000))
          (_ (sh/db-cluster-put cl 1 (account->dbrow (make-account 42 "ada" 900 1)) 2000))
          (r (sh/db-cluster-get cl 1 42 2000))
          (n (sh/db-cluster-scatter-count cl 1 2000))
          (_ (sh/db-cluster-stop cl)))
     ...)))
```

Subscribe to real-time change streams via `sh/db-shard-subscribe` (emits `DbChangeMsg` and explicit `DbChangeGap` on subscriber backpressure overflow so downstream consumers such as AlienDW can resync cleanly). Use `sh/dedup-check-and-apply` for exactly-once client retry deduplication.

### Real Multi-Process TCP Raft (`exp.db.acr_raft_tcp`)

`acr_raft_tcp.aln` runs each Raft replica in an independent OS process over loopback `127.0.0.1` TCP sockets (`lib/acr_net.aln`) with:
- Length-prefixed CRC32C-framed RPCs (`<= 4 MiB`), monotonic deadlines, and fail-closed `fdatasync` persistence of `raft_meta.bin` (`term`, `voted_for`, `applied_idx`) and `raft_log.bin` before granting votes or acknowledging `AppendEntries`.
- Content-CRC32C-verified `SnapReq` snapshot installation and Raft Section 6.4 ReadIndex linearizable reads.
- Tested end-to-end in `tests/db/raft_tcp_test.aln` with real `SIGKILL` (`kill -9`) leader termination (**~327 ms** failover election, **~78 ms** restarted-leader catch-up to byte-identical CRC32C state).

---

## 8. SQL Rendering, SQL Compatibility & PostgreSQL v3.0 Wire Server

### SQL Rendering (`exp.db.sql_render`)
- `sr/db-render-ddl` renders `TableSchema` to PostgreSQL or SQLite DDL with strict `CHECK` whitelisting; every `CHECK` body is parenthesized, so a bare bool column or `t`/`nil` renders as `CHECK (active)` or `CHECK (TRUE)`.
- `sr/db-render-query` optimizes `QueryAst` via `opt-query-plan` and emits **mandatory parameterized SQL** (`$1` for PostgreSQL, `?1` for SQLite) plus `sr/db-render-explain` (`PkSeek`, `HashIdxSeek`, `OrdIdxRange`, `SeqScan`).
- `sr/sql-quote-ident` rejects control bytes, NUL bytes, empty identifiers, and oversized names fail-closed.

### SQL Compatibility (`exp.db.sql_compat`)
- `sc/db-sql-query` executes parameterized `SELECT` queries against any immutable `DbSnap`, using a direct `DbSnap` fast path for hot filtered integer aggregates and falling back seamlessly to `exp.sql` (`sql-bulk-insert`) for arbitrary SQL (`JOIN`, `GROUP BY`, `ORDER BY`, `LIMIT`, subqueries).
- `sc/db-sql-exec` routes SQL `INSERT`/`UPDATE`/`DELETE` through the authoritative single-writer `DbEngine` lane with diff-only WAL staging.
- SQL writes are validated before staging: values are coerced to the column types (`INTEGER` 0/1 to `bool`, an integer to `f64`) and any other mismatch fails closed with `DbErrConstraint`, an integer past 61 bits or a real that overflows to +/-Inf fails with `DbErrRange` (as it does in `sc/db-sql-query` results), and every column `CHECK` (the closed subset `sr/db-render-ddl` renders: column references, `=` `!=` `<` `<=` `>` `>=` `+` `-` `and` `or` `not`, and `sr/check-literal` literals) is enforced on each inserted or changed row with SQL three-valued logic. Rows a statement leaves untouched are never rewritten, a changed row keeps the stored value of every column the statement did not change, and a column an `UPDATE` assigns takes the assigned value even when a mistyped stored value reads back the same (`SET s = '42'` turns a stored `DbInt 42` in a `str` column into `DbText "42"`).

### Wave 9 SQL Engine, Distributed SQL, PG Wire Fast Paths & 1M Vectors (`exp.db.sql_w9_engine`, `exp.db.acr_dist_w9`, `exp.db.acr_pg_fast`, `exp.db.vector_1m`)

- **Joins (`sql_w9_engine`, `sql_plan`)**: `w9-hash-join` (O(N+M) affine-map build and probe) and `w9-sort-merge-join` support `INNER` / `LEFT` / `RIGHT`, multi-key equi-joins, duplicate key groups and exact SQL `NULL` non-matching; the cost-based planner picks Nested Loop, Hash or Sort-Merge Join and shows it in `EXPLAIN [ANALYZE]`. A 5,000 x 5,000 equi-join takes **1.92 ms** (hash) / **2.98 ms** (sort-merge) through the AlienQL calls.
- **Composite B+Tree indexes**: `CREATE [UNIQUE] INDEX i ON t (a, b [, c])` builds a WAL-replicated backing table keyed by an order-preserving, NUL-free encoding (`sql_cidx_core`: exact IEEE-754 `f64` order with `NaN` last, escaped text and bytes). `w9-cidx-seek` serves leftmost-prefix equality and `w9-cidx-range` equality plus range; `INSERT` / `UPDATE` / `DELETE` maintain the index from both `sql_compat` and the PG server, and `sql_plan` emits `CompositeIdxSeek` / `CompositeIdxRange`.
- **Materialized views, `ANALYZE` and admin commands**: `CREATE` / `REFRESH` / `DROP MATERIALIZED VIEW [IF EXISTS]` keep a WAL-replicated precomputed table that stays stale until an atomic `REFRESH`; `ANALYZE t` caches table statistics for the planner; `VACUUM`, `CHECKPOINT` and `BACKUP TO '<dir>'` run through `exp.db.pitr` (the backup path is confined to the configured root: empty, absolute, `..` and symlinked paths fail with `22023`, a missing root with `42501`).
- **`CREATE TABLE ... USING pager`**: an `(id INTEGER PRIMARY KEY, val INTEGER)` table stored in the `exp.db.pager` 4 KiB buffer-pool B+Tree, with multi-row `INSERT`, `UPDATE`, `DELETE`, PK `SELECT`, `BETWEEN` range scans and streaming `COUNT(*)` / `SUM(...)` (`22003` on overflow); each statement opens the pager, runs, checkpoints and closes it.
- **Pager write batches**: `pg/pager-put-batch` applies a batch in ascending key order (stable LSD radix sort in `pager_wb`, the last put of a repeated key wins) and merges each run of keys that falls into one cached leaf in one pass, while every key is still WAL-logged as its own record.
- **Distributed SQL (`acr_dist_w9` + `acr_dist_sql`)**: exact cross-shard vector top-k and BM25 ranking, co-located and broadcast joins, distributed Cahill SSI certification over pinned shard snapshots (Lean 4 models in `AlienDbSafety.lean`), and live `SELECT aliendb_merge(k)` range merges next to `aliendb_split(k)`. In-memory 8 shards, 120 requests per path: **2,656.80** vector top-10 QPS, **1,411.30** co-located join QPS, **495.34** broadcast join QPS, complete split / merge RPCs **0.268 ms** / **0.220 ms** (`bench/db/bench_dist_w9.aln`).
- **PG wire fast paths (`acr_pg_fast`)**: `NoData` Describe answers from cached statement words, a per-statement `RowDescription` memo (`PgDescMemo`) keyed by a schema fingerprint and recomputed after DDL, and READ COMMITTED commit replay: a block that loses first-committer-wins only through additive self-increments (`UPDATE ... SET c = c +/- x`), relational `SELECT`s and `INSERT`s is re-executed on a fresh snapshot (up to 8 attempts) and commits only when every answer is identical; blind overwrites, `DELETE`, savepoints, `COPY`, explicit `REPEATABLE READ` and `SERIALIZABLE` keep `40001`.
- **1M vectors (`vector_1m`, `vector_1m_io`) and adaptive filtered HNSW (`vector`, `vector_sql`)**: `CompactSq8` / `CompactSq2` / `CompactBq1` IVF indexes hold 1,000,000 x 128-d vectors in **133.5 / 42.0 / 26.7 MiB** of index RAM (peak RSS `209-263 MiB` with exact `f32` disk rerank), and `hnsw-search-filtered-adaptive` picks an exact SIMD pre-filter scan (selectivity `<= 2%`), an ACORN-style 2-hop expansion (`2%-30%`) or an inline-bitmap beam (`> 30%`); `vector_sql` uses it for `WHERE ... ORDER BY col <-> '[...]' LIMIT k`.
- **Zero-clang AArch64 AOT**: `tests/db/w9_strict_aot_test.aln` (store, `sql_render` `CHECK`, `sql_compat`, `fts`, `jsonb`, `vector` and a 5,000-key file-backed pager with reopen) passes 7/7 sections under `--strict-types -O2` on x86-64 and as an `--target aarch64-linux --bin` ELF under `qemu-aarch64` without any external assembler, linker or C compiler.

### HA Raft-Per-Shard Cross-Shard 2PC, Native SIMD Vector Search & Zero-ETL AlienDW HTAP (`exp.db.acr_2pc`, `exp.db.acr_raft_2pc`, `exp.db.vector`, `exp.db.dw_bridge`)

- **Cross-shard 2PC & HA Raft-per-shard 2PC (`exp.db.acr_2pc`, `exp.db.acr_raft_2pc`)**: `coord-open`, `coord-run-2pc`, `coord-recover-from-log`, and `part-start` execute atomic multi-shard transactions over loopback TCP with durable CRC32C + `fdatasync` coordinator decision logs (`2pc_coord.log`), participant prepare logs (`2pc_part.log`, replayed on restart), CAS `expected-ver` checks, 4 MiB frame caps, and strict `LogComplete` gating (`tests/db/jepsen_2pc_test.aln`). `exp.db.acr_raft_2pc` layers 2PC over 3-replica persistent Raft shard groups so killing a shard leader between `PREPARE` and `COMMIT` still commits atomically via leader failover (`tests/db/fullstack_tier25_raft2pc_test.aln`).
- **2PC log durability (`tests/db/twopc_log_tail_test.aln`)**: `coord-open` and `part-start` truncate an interrupted final append (zero fill, or a strict prefix of a frame the writer can produce) before appending again, and fail closed on a complete but unreadable frame or an impossible header: `coord-open` then has `log-fd` -1 and no entries, `part-start` returns `nil`, and the bytes are kept. `coord-recover-from-log` acts only on an open log that ends exactly at its entries and makes `LogAbortDecision` durable before aborting an undecided transaction. A failed append (short write such as `EFBIG`/`ENOSPC`, or an `fdatasync` error) is truncated back to the last frame, and every append first checks that the log still ends there. `coord-open-strict` never modifies the log; the copy-on-write `exp.db.acr_raft_2pc` journal uses it.
- **Native SIMD Vector Search (`exp.db.vector`)**: pure `--caps none --strict-types` `HnswIndex`, `FlatVecIndex`, and `IvfSq8Index` over contiguous `f32-vec` slabs with L2 (`<->`), Cosine (`<=>`), and Inner-Product (`<#>`) metrics, tombstone deletion, filtered hybrid `DbSnap` metadata+vector search, and `AVEC` v1 binary codec. Beats C++ `-O3 -march=native` `hnswlib` v0.8.0 on 10k x 128-d HNSW (**23,528 QPS / 956 ms build** vs `16,866 QPS / 1,274 ms build` at higher Recall@10) and runs **38x-46x** faster than DuckDB 1.1.3 on exact flat SIMD (`10,614 QPS`).
- **Zero-ETL AlienDB <-> AlienDW HTAP (`exp.db.dw_bridge`)**: `db-colseg->dw-stripe` and `db-snap->dw-table-fast` hand AlienDB's packed `ColSegment` vectors directly into AlienDW `DwStripe`/`DwTable` (**71.8x-82.7x faster** than row-by-row ingest: `1.48-1.63 ms` vs `117-123 ms` for 50k rows), while `htap-actor-*` (with ephemeral-proxy RPC mailbox isolation) streams committed CDC deltas to lock-free analytical snapshots (**178,312 tx/s** OLTP + **1,099 rollups/s** OLAP concurrently with bit-exact checksum parity).

### Live PostgreSQL v3.0 Wire Server & Relational SQL (`exp.db.sql_exec`, `exp.db.sql_adv`, `exp.db.acr_pg_auth`, `exp.db.acr_pg_srv`)
Bind a loopback `127.0.0.1` PostgreSQL v3.0 wire endpoint directly onto any `DbShard` - **certified live against real `pg8000` 1.31.8 (`17/17 PASS` across cleartext, RFC 5802 `SCRAM-SHA-256`, and real Python OpenSSL TLS 1.3 `SSLRequest -> 'S'` + `acr_tls` + `SCRAM-SHA-256`)**:
- **Relational & advanced SQL (`exp.db.sql_exec`, `exp.db.sql_adv`, `exp.db.sql_compat`)**: `INNER` / `LEFT` hash `JOIN`, `GROUP BY` / `HAVING` + aggregates (`COUNT`, `SUM`, `MIN`, `MAX`, `AVG`), multi-column `ORDER BY`, `LIMIT` / `OFFSET`, `DISTINCT`, `INSERT ... RETURNING`, multi-row `VALUES`, `UPSERT` (`ON CONFLICT (...) DO NOTHING / DO UPDATE SET ... EXCLUDED.*`), multi-CTE `WITH`, `EXPLAIN`, `SAVEPOINT` / `RELEASE` / `ROLLBACK TO`, `COPY FROM STDIN / TO STDOUT`, and `CREATE [UNIQUE] INDEX`.
- **Protocol, Auth, TLS & `pg_catalog` parity**: `SSLRequest` (`'S'` TLS 1.3 upgrade via `lib/acr_tls.aln` when configured, `'N'` plaintext fallback), RFC 5802 `SCRAM-SHA-256` (`lib/exp/crypto.aln` SHA-NI), binary wire (`format=1`) for `int2`/`int4`/`int8`/`float8`/`bool`/`text`, `ParameterDescription ('t')` OIDs, `CancelRequest`, `ParameterStatus` + `BackendKeyData`, `SET` / `SHOW` / `DEALLOCATE ALL` / `DISCARD ALL`, `pg_catalog` introspection (`version()`, `current_database()`, `pg_tables`, `pg_class`, `pg_attribute`), constant-time password check, Slowloris monotonic read deadlines, quote-aware multi-statement `;` rejection, 10,000-row cap, 16 MiB response cap (SQLSTATE `54000`), and 24 distinct PostgreSQL SQLSTATE codes. Verified by `tests/db/pg_real_client_test.aln`, `tests/db/pg8000_interop_probe.py`, `tests/db/pg_ext_r55_test.aln` (21/21), `tests/db/r93_pg_wire_regress_test.aln`, `tests/db/r93_sql_storage_regress_test.aln`, and `tests/db/sql_diff_oracle_test.aln` (600/600 bit-exact vs SQLite3).
- **Simple & Extended Query**: `Query ('Q')`, `Parse ('P')`, `Bind ('B')` (multi-digit `$1`..`$256` + NULL parameters), `Describe ('D')`, `Execute ('E')`, `Close ('C')` (invalidates dependent portals), `Flush ('H')`, `Sync ('S')`. An `Execute` with `max_rows` below the row count sends `PortalSuspended ('s')` and later `Execute`s continue the same portal (suspended rows are capped at 16 MiB per connection); a portal runs its statement once, so re-executing a finished write portal fails with `55000` instead of applying it twice.
- **Statement scope & hardening (`tests/db/w6_bugswarm_c1_test.aln`)**: each SQL statement projects only the tables it names into `exp.sql`, so a table past the 10,000-row projection cap fails only the statements that use it. `CREATE TABLE` refuses a name equal to an existing table up to case. `COPY FROM STDIN` rejects a key that already exists or repeats in the payload (`23505`), keeps quoted CSV fields that contain newlines, and decodes the PostgreSQL text escapes `\NNN` (octal) and `\xHH`. `ON CONFLICT DO UPDATE` that would affect one row twice fails with `21000`. Division by zero, integer overflow, `CHECK` and `NOT NULL` failures report `22012`, `22003`, `23514` and `23502`. Shard snapshot, begin and commit requests use a fresh correlation ref per request, so the late reply of a timed-out commit can never answer a later commit.
- **DML & SI Transactions**: `INSERT`, `UPDATE`, `DELETE`, and `BEGIN` / `COMMIT` / `ROLLBACK` backed by `db-begin-si` / `db-commit-si`. Autocommit DML runs as a one-statement SI transaction that re-evaluates on a fresh snapshot after a write-write conflict (SQLSTATE `40001` once its retries run out). As in PostgreSQL, an error inside `BEGIN` leaves the block in the failed-transaction (`'E'`) state until `ROLLBACK` (a `COMMIT` there also rolls back), while a `COMMIT` that loses a write-write conflict returns `40001` and ends the block; every session exit releases the block's snapshot lease.
- **Wave 7 unified engines (`exp.db.pg_w7_dispatch`, `tests/db/pg_w7_unified_test.aln`)**: an allocation-free byte classifier (`sql-w7-route-p`) sends only statements that need them to the Wave 6 engines, so the `pgbench` PK fast paths are untouched. Over Simple and Extended Query (with `$n` parameters inlined as literals): window functions (`ROW_NUMBER`, `RANK`, `DENSE_RANK`, `LAG`, `LEAD`, aggregate `OVER`) and `IN (SELECT ...)`, `EXISTS`, scalar and derived subqueries run through `exp.db.sql_win`; `CREATE TABLE` with `REFERENCES` / `FOREIGN KEY` (`ON DELETE RESTRICT | CASCADE | SET NULL`) and `CHECK` stores the constraints in a hidden, WAL-replicated catalog table and enforces them after every staged statement (`23503`, `23514`); `VECTOR(d)` / `JSONB` columns are stored as text; `CREATE INDEX ... USING hnsw | flat | bq1` registers a vector index and `ORDER BY col <-> | <=> | <#> '[...]' LIMIT k` (with simple `WHERE` filters) runs through `exp.db.vector_sql`, while other distance expressions become per-row values; `CREATE FTS INDEX name ON t (col) [USING english]` plus `fts_match(col, q)`, `fts_bm25(col, q)` and `fts_hybrid(col, q, vcol, '[...]')` (BM25 + vector RRF) run through `exp.db.fts`; JSONB `->`, `->>`, `#>`, `#>>`, `@>`, `<@`, `?`, `?|`, `?&`, `jsonb_extract_path[_text]`, `jsonb_typeof` and `jsonb_build_object` / `jsonb_build_array` run through `exp.db.jsonb` (also in `UPDATE` / `DELETE` predicates); `::jsonb` / `::vector` casts are dropped and `::int` / `::float` become `CAST`; `EXPLAIN [ANALYZE]` of a `SELECT` returns the `exp.db.sql_plan` cost-based tree (with actual rows and elapsed time for `ANALYZE`). `BEGIN ISOLATION LEVEL SERIALIZABLE`, `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE` (before the first write) and `SET default_transaction_isolation = 'serializable'` open transactions in one server-level `exp.db.ssi` coordinator actor: each connection keeps its SIREAD locks (a table lock per table a statement names, key locks for primary-key `UPDATE` / `DELETE`), and `COMMIT` registers reads and writes, runs the SSI dangerous-structure check and publishes to the shard in one coordinator step, so the classic two-client write skew aborts one writer with `40001`. Rewrites that expand to per-row `CASE` / `IN` lists are limited to 20,000 rows per table; autocommit statements are not SSI-tracked.
- **Isolation**: a runtime error while evaluating one statement fails only that statement, with SQLSTATE `XX000` (the shard actor, the connection and its transaction block survive), and an integer bind value outside its type's range (61 bits for `int8`) is refused instead of wrapping. A `Bind` whose value count differs from its statement's parameter count is an error (inside `BEGIN` it aborts the block), a value outside the AlienDB numeric domain (an integer past 61 bits, a real overflowed to +/-Inf) is SQLSTATE `22003`, and an internal error while handling any frame answers SQLSTATE `XX000` and closes the session, releasing its snapshot lease.

---

## 9. Embedded Mobile & C-ABI (`--lib` for iOS, macOS, Android, Linux)

Compile `lib/exp/db/embed_c.aln` (or your own `(export-c ...)` module importing `exp.db.*`) with `--lib` to embed AlienDB natively inside Swift, Objective-C, Kotlin/JNI, C, or C++ apps with zero external assembler:

```bash
# Linux x86-64 relocatable .o + deterministic C99/C++ header + Clang modulemap
build/alien --target x86-64-linux --lib -O2 --lib-dir lib \
  --file lib/exp/db/embed_c.aln --out-obj build/alndb_linux.o \
  --emit-header build/alndb.h --emit-modulemap build/module.modulemap

# Apple Silicon macOS / iOS / iOS Simulator Mach-O arm64 .o
build/alien --target aarch64-apple-darwin --lib -O2 --lib-dir lib \
  --file lib/exp/db/embed_c.aln --out-obj build/alndb_darwin.o --emit-header build/alndb.h
build/alien --target aarch64-apple-ios --lib -O2 --lib-dir lib \
  --file lib/exp/db/embed_c.aln --out-obj build/alndb_ios.o --emit-header build/alndb.h

# Android AArch64 ELF64 .o
build/alien --target aarch64-linux-android --lib -O2 --lib-dir lib \
  --file lib/exp/db/embed_c.aln --out-obj build/alndb_android.o --emit-header build/alndb.h
```

From C / Swift / JNI, call `alien_lib_init()` once, invoke exported `alndb_*` functions directly (checking `alien_last_error()`), and tear down cleanly with `alien_lib_thread_detach()` + `alien_lib_shutdown()`. See `bench/db/bench_embed_c.c` for a complete same-process C harness compiling cleanly under `-O3 -Wall -Wextra -Werror`.

---

## 10. Formal Verification, Deterministic Chaos & Differential Fuzzing

| Verification Layer | Artifact | Scope & Guarantee |
|---|---|---|
| **Native Certifying Verifier** (`--verify-native`) | `tests/db/verify_txns.aln` | **10 contracts, 215 VCs, 150 kernel certs** (~35 ms, pure `--caps none`): 61-bit balance transfer conservation, FCW SI commit guard, WAL non-interleaved FSM, AlienGraph refill-version fencing, O(1) `edge_count` non-negativity, overflow-safe shard modulo. |
| **Extracted Lean 4 Proofs** (`--verify`) | `tests/db/verify_txns.aln` | **10 mechanically extracted Lean 4 theorems (`0 sorry`)** compiled directly from the Alien AST. |
| **Hand-Modeled Lean 4 Safety Proofs** (`--verify-acr-file`) | `bench/verify/db/AlienDbSafety.lean` | **129 sealed public theorems (each with a `#print axioms` audit; `37` private helper lemmas; `0 sorry`, `0` custom axioms, only `propext` / `Quot.sound` / `Classical.choice`; kernel-checked with Lean 4.36.0), `139` public proofs with the `10` extracted via `--verify`** covering secondary index coherence, multi-txn WAL crash-recovery atomicity + fail-closed FSM, MVCC immutability + FCW SI lease/schema guards + Cahill et al. True SSI write-skew/read-only/phantom-range/sticky-GC proofs, relational optimizer rewrites, AlienGraph count exactness & post-`GraphFFlushAll` refill safety, stateful cross-shard 2PC `CoordLog` recovery & conservation, stateful `MmapTable` lifecycle ABA immunity & reader/close mutual exclusion, multi-key delta+WAL replay equivalence & LZ4 fail-closed decoding, and (Wave 9) broadcast / left join equivalence with exact `NULL` padding, distributed SSI cross-shard pivot aborts and write-skew impossibility, zero false aborts on disjoint shards, and key conservation across live range merges. |
| **Deterministic Crash Simulation & Jepsen 2PC** | `tests/db/run_db_tests.aln`, `tests/db/jepsen_2pc_test.aln` | **100 deterministic `ChaosDisk` crash seeds** (power loss, torn WAL tails, bit flips, EIO fencing) + **7 Jepsen 2PC chaos tests** (real `SIGKILL` coordinator crashes before/after `COMMIT_DECISION`, asymmetric partition + heal, delayed/dropping relay, CAS concurrent linearizability, participant log replay). |
| **Wave 9 SQL Oracles & Chaos** | `tests/db/sql_diff_oracle_w9.py`, `tests/db/w9_sqlancer_fuzz_test.aln`, `tests/db/w9_chaos_suite_test.aln` | **1,600/1,600** bit-exact results against SQLite 3.46.1 (plus 2 dialect checks), **520/520** SQLancer-style TLP + PQS trials (**2,600** SQL statements), **600/600** corruption and torn-frame cases, and **500/500** SSI chaos schedules. |
| **Differential & Storage/Wire Chaos Fuzzers** | `tests/db/fuzz_db_test.aln`, `tests/db/fuzz_storage_wire_test.aln` | **3,150+ seeded fuzz cases** testing packed B+Tree bulk delete/reinsert, 500 corrupt mutations + every-offset truncation across Manifest/Ckpt/WAL & PG v3 binary codecs (`xa-try` 0 traps), multi-table SI schedules, SQL quoting/escaping, 256-slot `fd-mmap-*` ABA exhaustion, and 1..128-entry `io_uring` batch boundaries under `--gc-size 65536`. |

---

## 11. Head-to-Head Benchmarks (7 Databases + Mobile Hardware)

All comparisons use identical datasets, schemas, and strictly asserted bit-exact checksums (`bench/db/bench_aliendb.aln`, `bench/db/bench_alienql_vs_sql.aln`, `bench/db/bench_graph_alndb.aln`, `bench/db/bench_oss_dbs.cpp`, `bench/db/bench_embed_c.c`). Every table reports AlienDB twice: **AlienDB (AlienQL)** is the native typed path (`exp.db.dsl` queries, `exp.db.store`, `exp.db.pager`, `exp.db.vector`, `exp.db.fts`, `exp.db.jsonb` and the `w9-*` operators called directly), and **AlienDB (SQL)** is the same engine reached through SQL strings (`exp.db.sql_compat`, `exp.db.sql_w9_engine`, `exp.db.vector_sql`, the `exp.db.pg_w7_dispatch` rewriter, or the PG v3 wire server). OSS rows come from the recorded runs named in each table; where a row was not measured it shows `--`.

![AlienDB vs. 6 Open-Source Databases](assets/bench-db.svg)

### Paired AlienQL vs SQL on Identical Datasets (`bench/db/bench_alienql_vs_sql.aln`)

One `--strict-types -O2` binary runs both paths over the same snapshots, pager layouts and document sets in the same run window (shared 192-core Linux x86-64 host, load average 28-41, unpinned; median of 3 runs; every run's checksum is compared against a ground truth computed outside the timers from the generators, or from an exact flat scan for vectors; disk phases run in `mktemp -d` directories removed with `rm -rf --`). SQL is the in-process AlienDB SQL layer, without wire costs. Raw numbers: [`bench/db/results_alienql_vs_sql.json`](../bench/db/results_alienql_vs_sql.json). The `dsl/defquery-pk` and `dsl/defquery-sum-ge` rows use the definitions those macros emit, written out in the benchmark: this program also imports `exp.db.pg_w8_ext`, and with that import closure any user macro call exhausts the compiler's macro-expansion fuel (a toolchain limit outside `lib/exp/db`).

| Workload (exact N) | AlienDB (AlienQL) | AlienDB (SQL) | OSS reference, per operation |
|---|---:|---:|---|
| **Point PK**, 50,000-row table | `dsl/defquery-pk`: 500,000 lookups in **20.50 ms** = **0.041 us** (24.4M/s); `st/db-snap-get`: 500,000 in **110.95 ms** = **0.221 us** | `SELECT bal FROM acct WHERE id = ?`: 50,000 in **159.87 ms** = **3.197 us** (313k/s) | W1 (500k on 50k rows): LMDB 0.290 us, SQLite3 `:memory:` 0.451, LevelDB 0.517, Valkey pipe 0.567, RocksDB 0.601, SQLite3 WAL 1.006, DuckDB 131.9 |
| **Secondary** `code =`, 10,000 rows | `st/db-index-eq`: 10,000 in **2.09 ms** = **0.209 us** | `SELECT id FROM acct WHERE code = ?`: 100 in **1,031.98 ms** = **10,320 us** | W2 (50k on 50k rows): LMDB 0.637 us, SQLite3 0.864, LevelDB 1.112, RocksDB 1.418, DuckDB 132.1 |
| **Composite** `(a, b) =`, 10,000 rows | `w9/w9-cidx-seek`: 10,000 in **36.92 ms** = **3.692 us** | `SELECT id FROM acct WHERE a = ? AND b = ?`: 100 in **1,144.75 ms** = **11,448 us** | -- |
| **Filtered SUM**, 1,000,000-row column | `dsl/defquery-sum-ge`: 10 scans in **10.20 ms** = **1.02 ms/scan** (980M rows/s) | -- (1M rows exceed the 10,000-row SQL scan projection cap) | W3 (1M row visits): LMDB 5.53 ms, DuckDB 7.96, LevelDB 28.74, SQLite3 32.07, RocksDB 54.78 |
| **Filtered SUM**, 20 x 50,000 rows (1M visits) | `st/db-col-sum-where-ge`: **2.35 ms** (424M rows/s) | `SELECT SUM(bal) FROM acct WHERE bal >= ?` x 20: **207.20 ms** (4.8M rows/s) | same W3 row |
| **Filtered SUM**, 100 x 10,000 rows (1M visits) | `st/db-col-sum-where-ge`: **2.37 ms** (421M rows/s) | same statement x 100: **102.32 ms** (9.7M rows/s) | same W3 row |
| **Equi-join** 5,000 x 5,000 (5,000 matches) | `w9/w9-hash-join`: **1.92 ms**; `w9/w9-sort-merge-join`: **2.98 ms** | `SELECT COUNT(*), SUM(jr.v) FROM jl JOIN jr ON jl.k = jr.k`: **10.51 ms** | SQLite3 3.34.1 CLI `:memory:` (automatic index), same query and window: 3-4 ms |
| **Pager** 100,000 rows, 128-frame (512 KiB) pool: load | `pg/pager-put-batch` + commit per 1,000 rows: **186.20 ms** = **1.862 us/row** | `INSERT INTO kv (id, val) VALUES ...` x 1,000 rows: **1,075.29 ms** = **10.752 us/row** | -- |
| Pager 100k: point get | `pg/pager-get`: 20,000 in **46.07 ms** = **2.303 us** | `SELECT val FROM kv WHERE id = k`: 500 in **550.55 ms** = **1,101 us** | -- |
| Pager 100k: 100-key range | `pg/pager-scan-range`: 1,000 in **1.08 ms** = **1.080 us** | `SELECT SUM(val) FROM kv WHERE id BETWEEN lo AND lo+99`: 100 in **109.58 ms** = **1,096 us** | -- |
| Pager 100k: full `SUM` | **1.22 ms** | `SELECT SUM(val) FROM kv`: **3.11 ms** | -- |
| **Pager** 1,000,000 rows, 4,096-frame (16 MiB) pool: load | 1,000-row batches: **1,052.19 ms** = **1.052 us/row** | 1,000-row `INSERT`s: **44,534.27 ms** = **44.534 us/row** | 1M load (W9-1 window, 10k-row batches): RocksDB WriteBatch 816.3 ms, LMDB 1,614.0, SQLite3 1,965.1 |
| Pager 1M: point get | 1,000,000 in **1,109.52 ms** = **1.109 us** | 500 in **984.98 ms** = **1,970 us** | 1M gets: LMDB 0.743 us, SQLite3 1.565, RocksDB 3.417 |
| Pager 1M: 100-key range | 10,000 in **17.76 ms** = **1.776 us** | 100 in **189.95 ms** = **1,900 us** | 10k x 100 scans: LMDB 2.29 us, SQLite3 8.91, RocksDB 18.41 |
| Pager 1M: full `SUM` | **6.67 ms** | **25.20 ms** | -- |
| **HNSW** 10,000 x 128-d (`M=16`, `ef_construction=100`, `ef_search=64`, K=10) | `vec/hnsw-search`: 500 q in **26.25 ms** = **52.5 us** (**19,045 QPS**, Recall@10 0.707) | `SELECT id FROM items ORDER BY emb <-> '[...]' LIMIT 10`: **86.85 ms** = **173.7 us** (**5,756 QPS**, Recall@10 0.707) | `hnswlib` v0.8.0 16,866 QPS (Recall@10 0.7094, pinned core); DuckDB exact scan 230-278 QPS |
| **HNSW, 1% filter** (`id mod 100 = 7`) | `vec/hnsw-search-filtered-adaptive`: **18.85 ms** = **37.7 us** (**26,515 QPS**, Recall@10 1.000) | `... WHERE cat = 7 ORDER BY emb <-> '[...]' LIMIT 10`: **594.04 ms** = **1,188 us** (**841 QPS**, Recall@10 1.000) | at 100k x 128-d, 1%: `hnswlib` filter functor 451 QPS (Recall@10 0.9995) |
| **BM25** 1-term top-10, 10,000 docs | `fts/fts-search-bm25`: 500 q in **1.74 ms** = **3.5 us** (**285,880 QPS**) | `SELECT id, fts_bm25(body, q) AS s FROM docs WHERE fts_match(body, q) ORDER BY s DESC, id LIMIT 10`: 100 q in **1,175.78 ms** = **11,758 us** (85 QPS) | SQLite FTS5, 20k docs: 176 us/q (5,682 QPS) |
| **JSONB `@>`**, 10,000 docs | `jb/jsonb-gin-contains`: 1,000 q in **25.15 ms** = **25.2 us** (39,746 QPS) | `SELECT id FROM jdocs WHERE doc @> '{...}'`: 20 q in **447.96 ms** = **22,398 us** (44 QPS) | SQLite JSON: unindexed 4,105 us/q, 3-column expression index 7.57 us/q |

Builds (same run): `vec/hnsw-build-batch` 884.71 ms vs SQL `CREATE INDEX ... USING hnsw` 1,069.20 ms; `fts/fts-build` 46.74 ms vs 125.30 ms for the first SQL `fts_bm25` query (server FTS cache build); `jb/jsonb-gin-build` 5.63 ms.

**Reading the paired table honestly:**
- AlienQL is the fast path: it beats every OSS reference above on PK, secondary, columnar `SUM`, join (vs SQLite3), pager range scans, HNSW (vs `hnswlib`), BM25 and JSONB GIN lookups (the OSS secondary-index and BM25 references ran on 50,000 rows and 20,000 documents). It does **not** win everywhere: at 1M rows in this run, AlienQL pager point gets (1.109 us) trail LMDB (0.743 us) and the 1,000-row-batch load (1,052 ms) trails RocksDB WriteBatch (816 ms); the dedicated `bench/db/bench_pager_alndb.aln` run with 10,000-row batches measured 501 ms gets and a 777 ms load (W10 table below). JSONB GIN (25.2 us) trails a SQLite3 3-column expression index (7.57 us) that only covers the indexed paths.
- SQL is the compatibility path and is slower than AlienQL on every row (3.3x for HNSW to over 40,000x for secondary lookups). Its point PK lookups (3.2 us) trail every OSS engine except DuckDB, and its join and `SUM` trail SQLite3. The causes are visible in the code: a non-PK `SELECT` re-projects up to 10,000 snapshot rows into `exp.sql` on every statement (about 10 ms on 10,000 rows), a `USING pager` statement opens, checkpoints and closes the pager each time (about 1-2 ms), and `fts_bm25` / `@>` rewrite into per-row SQL expressions over the matching rows. SQL HNSW (Recall@10 0.707) still answers 21x-25x more queries per second than DuckDB's exact scan (Recall@10 1.0).

### Linux x86-64: AlienDB (AlienQL and SQL) `-O2` vs 6 Popular Open-Source Databases (3-run median, ms)

| Engine | W1: 500k PK | W2: 50k SecIdx | W3: 20x Agg (1M) | W4a: 50k Bulk | W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`) |
|---|---:|---:|---:|---:|---:|
| **AlienDB (AlienQL) `-O2`** | **17.48** | **5.55** | **1.03** col (22.2 row) | **10.98** | **0.55** `:mem` / **4.12** WAL (**2.30** gc100) / **483** T2 sync (**14.7** T2 gc50) |
| **AlienDB (SQL) `-O2`** (paired run) | 159.87 for 50k (3.197 us/op; 500k not run) | 1,031.98 for 100 on 10k rows (10,320 us/op) | 207.20 | -- | -- |
| **LMDB 0.9.33** | 145.14 | 31.86 | 5.53 | 29.02 | 12.67 (`NOSYNC`) / 2,079.15 (`SYNC`) |
| **SQLite3 3.46.1 (`:memory:`)** | 225.45 | 43.18 | 32.07 | 43.61 | 2.02 (`:mem`) |
| **SQLite3 3.46.1 (WAL)** | 502.97 | 73.85 | 32.62 | 44.81 | 12.85 (`OFF`) / 32.34 (`NORMAL`) |
| **LevelDB 1.23** | 258.52 | 55.59 | 28.74 | 37.20 | 3.47 (`off`) / 641.89 (`on`) |
| **RocksDB 9.7.3** | 300.74 | 70.88 | 54.78 | 51.77 | 4.37 (`off`) / 514.35 (`on`) |
| **Valkey / Redis 8.0.1 (pipe)** | 283.45 | -- | -- | 38.78 | 1.60 (pipelined) / 43.77 (1-RTT) |
| **DuckDB 1.1.3 (`:memory:`)** | 65,937.55 | 6,606.99 | 7.96 | 26.15 | 523.15 |

AlienDB (AlienQL) is from `bench/db/bench_aliendb.aln`; the paired run measured the same W1 / W3 paths at 20.50 ms (`dsl/defquery-pk`) and 2.35 ms (`st/db-col-sum-where-ge`, 20 x 50k). The AlienDB (SQL) row is from `bench/db/bench_alienql_vs_sql.aln`. Where OSS wins: LevelDB's buffered WAL commit (3.47 ms for 2,000 commits here; 2.82 ms vs AlienDB 3.57 ms median in the W9-1 window, kernel floor 1.55 ms) and Valkey's pipelined writes (1.60 ms) beat AlienDB's 4.12 ms buffered WAL path, and every OSS engine except DuckDB beats AlienDB (SQL) point lookups.

### W7 AlienGraph Entity-Link Graph (10k Nodes, 200k Edges; 3-run median, ms)

| Engine | G0: Load 200k | G1: `obj_get` 200k | G2: `edge_range` 50k | G3: `edge_count` 200k | G4: 2-Hop 5k |
|---|---:|---:|---:|---:|---:|
| **AlienDB (AlienQL) AlienGraph `-O2`** | **21.83** | **3.24** | **6.03** | **4.96** | **2.42** |
| **AlienDB (SQL)** | -- | -- | -- | -- | -- |
| **LMDB 0.9.33 Graph** | 56.69 | 44.22 | 28.49 | 42.19 | 13.91 |
| **SQLite3 Graph (`:memory:`)** | 200.79 | 82.86 | 66.70 | 239.94 | 29.43 |
| **RocksDB 9.7.3 Graph** | 105.42 | 103.03 | 73.97 | 104.34 | 34.59 |
| **Valkey 8.0.1 Graph (pipe)** | 145.23 | 109.51 | 67.76 | 87.05 | 30.12 |
| **DuckDB 1.1.3 Graph** | 48.84 | 26,361.56 | 21,762.17 | 59,557.48 | 13,138.50 |

AlienGraph has no SQL execution path in this benchmark (`exp.db.graph` renders AlienGraph SQL for review only), so the AlienDB (SQL) row is not measured.

### W8 Native SIMD Vector Search (`exp.db.vector`, `vector_quant`, `vector_acr`, `vector_sql`)

**10k x 128-d (`M=16, ef_con=100, ef_search=64, K=10`, single pinned core, median of 3 interleaved runs):**

| Engine | Uniform Build (ms) | Uniform QPS (Recall@10) | Clustered Build (ms) | Clustered QPS (Recall@10) |
|---|---:|---:|---:|---:|
| **AlienDB (AlienQL) HNSW (`-O2`, pure `--caps none`)** | **956** | **23,528** (**0.7098**) | **307** | **69,799** (**0.9999**) |
| **AlienDB (AlienQL) HNSW, paired run** (unpinned, loaded host) | 885 | 19,045 (0.707) | -- | -- |
| **AlienDB (SQL) `ORDER BY emb <-> '[...]' LIMIT 10`, paired run** | 1,069 (`CREATE INDEX ... USING hnsw`) | 5,756 (0.707) | -- | -- |
| **`hnswlib` v0.8.0 (C++ `-O3 -march=native`)** | 1,274 | 16,866 (0.7094) | 380 | 48,470 (0.9999) |
| **AlienDB Flat Exact SIMD (`-O2`)** | **0.28** | **10,614** (1.000) | 0.28 | 12,550 (1.000) |
| **AlienDB IVF-SQ8 (`-O2`, nprobe=8)** | 284 | **29,143** (0.502) | 284 | 20,532 |
| **DuckDB 1.1.3 (exact scan)** | 5,531 | 230-278 (1.000) | -- | -- |

**100k x 128-d Multi-Core Scaling & Compressed Quantization (`10,000` HNSW / `1,000` quant queries, 8 pinned cores):**
- **1 core**: AlienDB beats `hnswlib` on all 4 metrics - Clustered build **7.76-8.10 s** vs `9.24 s`, Clustered QPS **14,585-14,884** vs `11,695`, Uniform build **18.7-20.8 s** vs `23.9 s`, Uniform QPS **9,725-10,347** vs `7,878`.
- **4 cores**: AlienDB beats 4-thread `hnswlib` on both Clustered (`vec-shared-pool` **55,186**, `--acr` replicated **54,794** vs `42,485` QPS) and Uniform (`vec-shared-pool` **37,189**, `--acr` replicated **34,104** vs `30,282` QPS).
- **8 cores**: Zero-copy `vec-shared-pool` (`67.6 MB` total RAM, `0.7 ms` start, bounded width `min(nq, w)`) beats 8-thread `hnswlib` on both Clustered (**111,499** vs `83,520` QPS, **+33.5%**) and Uniform (**76,128** vs `62,035` QPS, **+22.8%**); `--acr` replicated dynamic micro-batch pool (`vec-acr-pool-*`) hits **66,715** Clustered / **48,888** Uniform with chunked `<= 32 MiB` flat+graph transfer supporting `> 64 MiB` indexes.
- **Wave 9 1M x 128-d (`bench/db/bench_vector_1m.aln` vs `bench/db/bench_vector_1m_oss.cpp`, 64-cluster SIFT-class data, exact streaming ground truth untimed, `taskset -c 0-7`)**: AlienDB (AlienQL) `CompactSq8` (`nlist=64`, `nprobe=3`, rerank 64) builds in **1,860 ms** on 1 thread with **133.5 MiB** index RAM (`216-263 MiB` peak RSS) and answers **202 QPS** with disk rerank on 1 thread / **951 QPS** on 8 threads at Recall@10 **0.9665**; `CompactBq1` reaches **3,134 / 5,594 QPS** (1T / 8T) in **26.7 MiB**. C++ `hnswlib` builds in **36,016 ms** on 8 threads with **1,228.6 MiB** peak RSS and answers **6,464 / 22,859 QPS** (1T / 8T) at Recall@10 **0.6375**: `hnswlib` wins raw QPS, AlienDB wins build time, memory and recall. No AlienDB (SQL) row was measured at 1M.
- **Wave 9 100k x 128-d filtered HNSW**: at 1% selectivity the adaptive planner (exact SIMD pre-filter) answers **29,789 QPS** (Recall@10 **1.0000**) vs `hnswlib` filter functor **451 QPS** (0.9995); at 5% the ACORN-style 2-hop path answers **1,900 QPS** (0.9405) while `hnswlib` answers **3,125 QPS** (0.9995), so `hnswlib` wins at 5%. Build: AlienDB 7,914 ms vs `hnswlib` 10,419 ms (1 thread). The paired 10k run shows the SQL `WHERE cat = 7 ORDER BY emb <-> ...` path at **841 QPS** with Recall@10 **1.000**.
- **100k x 128-d Compressed Quantization (`bench/db/bench_vector_quant.aln`, raw `f32` = `51.2 MB`)**: `Bq1Index` (`1.6 MB` codes = **32x smaller**) hits **25,082 QPS** raw / **8,965 QPS** (`nl=64, np=8, os=20`) + rerank (**+52.1%**); `Pq8Index` hits **0.9705** Recall@10 at `3.2 MB` (**16x smaller**) and **1.0000** Recall@10 at `6.4 MB` (**8x smaller**).

### W9 Pure BM25 Full-Text Search, Hybrid RRF & Binary JSONB (`exp.db.fts`, `exp.db.jsonb`, 5-run median, pinned core)

| Workload (20k docs Zipf corpus / 10k JSONB docs) | AlienDB (AlienQL) (`-O2`, `--caps none`) | AlienDB (SQL), paired run (10k docs / 10k JSONB docs) | SQLite 3.46.1 FTS5 / JSON (`-O3`) | AlienQL speedup vs SQLite |
|---|---:|---:|---:|---:|
| **FTS Index Build (20k docs)** | **86.13 ms** | 125.30 ms (first `fts_bm25` query builds the server FTS cache, 10k docs) | 129.68 ms | **1.51x** |
| **1-term BM25 Top-10 (500q)** | **1.60 ms (312,379 QPS)** | 11,758 us/q (85 QPS, 100 q) | 88.00 ms (5,682 QPS) | **55.0x** |
| **2-term AND BM25 Top-10 (500q)** | **2.09 ms (239,774 QPS)** | -- | 26.85 ms (18,624 QPS) | **12.9x** |
| **3-term OR BM25 Top-10 (500q)** | **13.84 ms (36,121 QPS)** | -- | 292.94 ms (1,707 QPS) | **21.2x** |
| **JSONB GIN Build (10k docs)** | **7.62 ms** (full GIN) | -- (the SQL `@>` rewrite evaluates rows, no GIN) | 9.26 ms (3-col expr idx; +5.76 ms load) | **1.22x** |
| **JSONB GIN `@>` (1,000q)** | **25.29 ms (39,534 QPS)** | 22,398 us/q (44 QPS, 20 q) | 4,105.48 ms unidx (244 QPS) / 7.57 ms 3-col expr idx | **162x** vs unidx (expr idx wins **3.3x**) |
| **Hybrid HNSW + BM25 RRF (10k x 128-d, 500q)** | **40.58 ms (12,321 QPS, 0.081 ms/q)** | -- | -- | -- |

AlienDB (SQL) trails SQLite3 on both measured rows: `fts_match` / `fts_bm25` rewrite into an `IN` list and a per-row `CASE` score over the matching rows, and `@>` is evaluated per row through `exp.db.jsonb` instead of a GIN index.

### W10 Larger-than-RAM 4 KiB Buffer-Pool B+Tree (`exp.db.pager`, 1M rows in fixed 16 MiB pool) & Live `pgbench` TCP OLTP

**1,000,000 rows, fixed 16 MiB buffer pool (`bench/db/bench_pager_alndb.aln` vs `bench/db/bench_pager_oss.cpp`, W9-1 window on a shared 192-core host, median of 5 runs, identical checksums; the AlienDB (SQL) row is the paired `--run main-pager-1m` run of `bench/db/bench_alienql_vs_sql.aln`, median of 3):**

| Engine | Load 1M (ms) | Point Get 1M (ms) | Range Scan 10k x 100 (ms) | Random Update 200k (ms) | Sorted Bulk Load 1M (ms) |
|---|---:|---:|---:|---:|---:|
| **AlienDB (AlienQL) `pg/pager-put-batch`** (10k-row batches, one commit each) | **777.4** | **501.2** | **13.4** | 198.0 | **37.5-38.9** (+38 ms ckpt, W8 run) |
| **AlienDB (AlienQL) single `pg/pager-put`** | 1,102.9 | 522.7 | 13.8 | 203.9 | -- |
| **AlienDB (SQL) `CREATE TABLE ... USING pager`** | 44,534 (1,000-row `INSERT`s) | 1,970 us per `SELECT ... WHERE id = k` (500 measured) | 1,900 us per `BETWEEN` `SUM` (100 measured) | -- | -- |
| SQLite3 3.36 (WAL, `synchronous=OFF`, 16 MiB cache) | 1,965.1 | 1,565.2 | 89.1 | 1,110.9 | -- |
| LMDB 0.9.33 (`NOSYNC`, whole-file mmap) | 1,614.0 | 742.7 | 22.9 | 543.6 | -- |
| RocksDB 9.7.3 (`WriteBatch`, 16 MiB cache + 16 MiB memtable) | 816.3 | 3,416.6 | 184.1 | **186.4** | -- |

AlienDB (AlienQL) `pager-put-batch` beats RocksDB on load in this window (777 vs 816 ms; in an earlier quieter window RocksDB loaded in 677.6 ms against 688.7-735.8 ms), gets **6.8x** and scans **13.7x**, and beats SQLite3 and LMDB on all 4 columns. **RocksDB wins random updates** (186 vs 198 ms here, 142 vs 192 ms in the quieter window): a B+Tree update must read its leaf, while an LSM update is a blind memtable insert. AlienDB (SQL) pays a pager open, checkpoint and close on every statement, so it trails every engine on this workload.

- **Larger-than-pool scaling (`--run scale`, fixed 16 MiB pool)**: **2M rows** (`2.2x` pool: load `5.63 s` = `355k puts/s`, get `1.87 s` = `535k gets/s`, scan `32.1 ms`, update `947 ms`, `fd 3->3, err=0`) and **5M rows** (`5.5x` pool: `22,606` pages, `2.58 s` 1M gets, `44.8 ms` scan, `fd 3->3, err=0`). Hardened by 45-check mutation-tested `tests/db/pager_chaos_test.aln` + 48-check `tests/db/w8_wal_pager_test.aln`.
- **Distributed Multi-Shard SQL (`bench/db/bench_dist_sql.aln`, 16 clients, 1 -> 4 -> 8 shards)**: Point reads **77k -> 193k -> 247k ops/s**, single-shard updates **87k -> 238k -> 270k ops/s**, cross-shard durable 2PC transfers (`3x fdatasync` journal) **1.07k ops/s**, parallel scatter-gather aggregates **449 -> 1,390 ops/s**; 2 live zero-downtime online shard splits under concurrent OLTP verified (`0` errors, `480/480` rows exact).
- **Live PG v3 Incremental Server Cache (`tests/db/pg_w8_live_probe.py`, 5k-row live `pg8000` TCP)**: HNSW `<->` k-NN **70.2 ms cold -> 0.18-0.21 ms p50** across connections; BM25 `fts_match` **13.7 ms cold -> 0.25-0.30 ms p50** (0 stale rows under 4w/4r stress).
- **Bit-Exact SQLite 3.46.1 Differential Oracle (`tests/db/run_sql_diff_oracle.py`, Wave 9 `tests/db/sql_diff_oracle_w9.py`)**: **1,600/1,600** exact row-for-row matches (0 mismatches), plus **520/520** TLP + PQS trials (2,600 statements) in `tests/db/w9_sqlancer_fuzz_test.aln`.
- **Wave 9 Distributed SQL (`bench/db/bench_dist_w9.aln`, in-memory 8 shards, 120 requests per path, AlienDB (SQL) through `dist-sql-run`)**: **2,656.80** vector top-10 QPS, **1,411.30** co-located join QPS, **495.34** broadcast join QPS; complete split and merge RPCs **0.268 ms** and **0.220 ms**.

**PostgreSQL 17.2 head-to-head (`bench/db/bench_pg17_compare.py`, `pgbench -M prepared` TPC-B-like with 10k accounts / 16 tellers / 4 branches and `pg8000`, same run window, all runs verified, TPS at 1 / 4 / 8 / 16 clients)**: a SQL-over-the-wire workload, so only AlienDB (SQL) has numbers; the AlienQL path is in-process and has no PG wire equivalent.

| Engine | `pgbench` TPS 1c / 4c / 8c / 16c | `pg8000` TPS 1c / 4c / 8c / 16c | `pgbench` p50 ms | `pgbench` p99 ms |
|---|---:|---:|---:|---:|
| **AlienDB (SQL) over PG v3, `DurableTier2Sync`** | 1,583 / 2,485 / 2,804 / 2,212 | 1,359 / 2,455 / 2,481 / 2,244 | **0.559** / 1.438 / 2.353 / 4.999 | **0.826** / **3.295** / **8.018** / 37.23 |
| PostgreSQL 17.2 `synchronous_commit=on` | **1,623 / 2,753 / 3,083 / 3,170** | **1,384 / 2,813 / 3,043 / 3,419** | 0.587 / **1.268** / **2.140** / **3.464** | 1.305 / 3.326 / 8.167 / **21.24** |
| **AlienDB (SQL) over PG v3, `DurableWalBuffered`** | 3,817 / 7,876 / 6,366 / 4,859 | **3,523** / 6,927 / 7,427 / 6,383 | -- | -- |
| PostgreSQL 17.2 `synchronous_commit=off` | **4,977 / 17,753 / 27,292 / 33,319** | 3,346 / **11,656 / 18,427 / 23,499** | -- | -- |
| **AlienDB (AlienQL)** | -- (no wire protocol) | -- | -- | -- |

AlienDB matches PostgreSQL 17.2 at 1 client with `fdatasync` (p50 0.559 vs 0.587 ms, p99 0.826 vs 1.305 ms) and stays within 10-20% at 4-8 clients; **PostgreSQL wins** at 16 clients (hot-row replays and per-`BEGIN` snapshot deltas still cost AlienDB about 30%), and asynchronous PostgreSQL (which acknowledges before its WAL write, while AlienDB buffered writes the WAL record to the OS first) is 4x-7x ahead at 4+ clients. AlienDB is not #1 against PostgreSQL 17.2.

**Live `pgbench`-style OLTP (`bench/db/bench_pgbench_alndb.py`, real `pg8000` 1.31.8 over loopback TCP + `DurableTier2Sync` per-shard group commit vs in-process SQLite3 WAL FULL, 200 txns/client):**
- **1 client**: AlienDB **1,440.60 TPS** (p50 `0.674 ms`, 0 retries) vs SQLite3 `1,208.05 TPS` (**1.19x**).
- **4 clients**: AlienDB **2,111.57 TPS** (p50 `1.815 ms`, 9 retries) vs SQLite3 `1,159.12 TPS` (126 retries) (**1.82x**).
- **8 clients**: AlienDB **1,483.99 TPS** (p50 `2.767 ms`) vs SQLite3 `1,135.15 TPS` (**1.31x**).

### Distributed ACR, Tier 2.5 Cold Storage & Real Mobile Hardware

- **Tier 2.5 Cold Mmap Segments (`bench/db/bench_tier25_cold.aln`, 2,010,000 rows: 20 cold `ACOL` segments + 10k hot)**: **1.10 ms** at 1% selectivity (`19/20` segments pruned), **1.03 ms** at 10% (`18/20` pruned), **6.06 ms** full 2M cold scan - peak live GC heap **3.19 MB** vs **32.16 MB** cold dataset payload.
- **Multi-Shard ACR Scaling (`bench/db/bench_aliendb_acr.aln`, 1 -> 32 shards)**: **55.2M reads/s** (1 shard) -> **214.1M reads/s** (4 shards) and **3.43M writes/s** (1 shard) -> **11.43M writes/s** (4 shards), **10.03M writes/s** at 32 shards.
- **Zero-ETL AlienDB <-> AlienDW HTAP (`bench/db/bench_htap_dw.aln`)**: 50,000-row zero-copy `ColSegment` handoff in **1.48-1.63 ms** (**71.8x-82.7x** vs row ingest); live concurrent ACR HTAP sustains **178,312 tx/s** OLTP + **1,099 rollups/s** OLAP on the same snapshot with bit-exact checksum parity (`dw=243513136 == db=243513136`).
- **8-Shard ACR Cluster (`W5`, 160k parallel reads)**: AlienDB ACR (`8` workers) **0.36 ms** vs 8-file SQLite3 pthreads **65 ms** (**~180x**).
- **Apple Silicon M4 Pro (`arm64` macOS, Apple `clang -O3`, `214 KiB` reactive / `263 KiB` full `--lib` Mach-O `.o`, same-process vs system `-lsqlite3`, 3-run median)**:
  - `W1` 500k PK (AlienDB includes table build): **12.28 ms** vs SQLite3 **161.63 ms** (**13.2x**).
  - `W2` 50k secondary index (AlienDB includes index build): **11.37 ms** vs SQLite3 **30.80 ms** (**2.7x**).
  - `W3` 20x columnar agg (1M row visits): **0.60 ms** vs SQLite3 **19.81 ms** (**33.0x**).
  - `W7` AlienGraph 200k edges (full load + G1 + G2 + G3): **16.46 ms**; `embed_reactive.aln` (`214 KiB` `.o`) verified live with Apple `clang -O3`.
- **Android 15 AArch64 (`arm64-v8a`, static zero-libc ELF64, `425 KiB` AlienGraph / `679 KiB` Vector / `902 KiB` FTS binaries)**:
  - `W3` 1M SIMD col agg **0.96 ms**, `W4b` 2k single-txn WAL **2.91 ms** (Tier 2 `fdatasync` **4.09 ms**, group-commit `gc50` **2.26 ms**), `W7` AlienGraph load **22.03 ms**, 2-hop **3.77 ms**.
  - **Live Android 15 Wave 6-8 Pager + PITR + FTS + JSONB + Vector (`460 KiB` pager ELF)**: 1M-row 16 MiB pool random Load **1,178 ms**, Point Get **695.9 ms (1.44M/s)**, Range Scan **16.19 ms** (beats desktop LMDB!), Update 200k **256.2 ms**, 1M WAL-logged sorted bulk load **47.02 ms (21.3M rows/s)** + `25.0 ms` ckpt; 36/36 `pitr_test` PASS; 20k-doc FTS build **109.28 ms**, 1-term BM25 **1.92 ms (260,630 QPS)**, 2-term AND **3.14 ms (159,275 QPS)**, 3-term OR **15.62 ms (32,010 QPS)**, JSONB GIN `@>` **27.41 ms (36,489 QPS)**, Hybrid HNSW+BM25 RRF **58.03 ms (8,616 QPS)**, IVF-SQ8 (Recall 1.0) **19,735 QPS**, filtered HNSW **10,500 QPS**.
