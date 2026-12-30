# AlienDB Technical Internals, Module Map, Formal Proofs & Full Benchmarks (`db`)

> **Looking for the developer quickstart, schema/AQL examples, durability, clusters, and mobile C-ABI guide?** Start with the **[AlienDB User Guide](../db.md)** (and **[AlienDB Mobile Guide](../db-mobile.md)**).

This appendix covers the module inventory, Lean 4 and ChaosDisk verification, and detailed database benchmarks. See [AlienDB](../db.md) for the user guide.

---

## 2. Module Map

The main AlienDB library under `lib/db/` has **65 modules** (50 at the top level, 15 in the topic folders `embed_mods/`, `acr_mods/` and `log_mods/`) and three distributed helpers, [`protocol_guard`](../../lib/db/dist_mods/protocol_guard.aln), [`replica_rule`](../../lib/db/dist_mods/replica_rule.aln) and [`shard_move`](../../lib/db/dist_mods/shard_move.aln) (`44,154 LOC` in total; the largest files are `acr_dist_alnr_node.aln` at `1,996 LOC` and `acr_raft_tcp.aln` at `1,913 LOC`, both within the `2,000 LOC` cap), split cleanly between a pure `--caps none --strict-types` core and thin host/ACR shells.

- **Strict build and format gate:** targets all 65 modules with `--strict-types -O2` and `alien-fmt --check`. The distributed helpers are built as imported dependencies:
  - ACR modules build with `--acr` (with `acr_dist_alnr`, `acr_dist_aql_alnr`, `acr_dist_aql_join`, and `acr_dist_stream` built as `--acr` ELFs for `!exec`).
  - C-ABI and Wasm `--lib` modules (`embed_c`, `embed_reactive`, `embed_wasm`, `embed_lite_wasm`, `embed_lite_c`) build as stock `--strict-types -O2 --lib` objects and as `--acr -O2 --lib` objects (`embed_reactive_core` and `embed_lite_core` are export-free cores for `--acr` and `--out-elf` programs).
- **Unified architecture:** the distributed stack runs over the multi-process TCP / mTLS `ALNR` engine (`acr_dist_alnr*`, `acr_raft_tcp`, `acr_dist_aql_{alnr,push,join}`, `acr_dist_stream`, `acr_mtls`), graph workloads use pure `graph` / `graph_sql`, release Wasm stripping uses native `--wasm-strip`, and the `ChaosDisk` simulator lives in `tests/db/fixtures/chaos_disk.aln`.

### Pay-For-What-You-Use Core vs Opt-In Modules

AlienDB splits its 65 modules into two strict profiles so nothing outside the core is linked unless your program imports it:

- **Core / lite** (28 modules, 18,099 LOC)
  - **Engine & AQL:** `types`, `btree`, `cidx`, `store`, `dense`, `dsl`, `ssi`, `aql`, `aql_opt`
  - **Storage & pager:** `wal`, `wal_fast`, `log_tail`, `storage`, `pager`, `pager_wb`, `pager_gap`, `pager_inline`, `pager_mmap`, `pager_schema`, `pitr`
  - **Embedding & network:** `embed_c`, `embed_reactive`, `embed_reactive_core`, `embed_wasm_accounts`, `embed_lite_core`, `embed_lite_wasm`, `embed_lite_c`, `acr_alnr_srv`
  - **Use it for:** Typed tables, MVCC, SI and SSI, composite indexes, AQL with the cost-based optimizer, WALs, the larger-than-RAM pager, PITR, lite embedding, and the `ALNR` v1 server
- **Opt-in** (37 modules, plus two distributed helpers)
  - **Storage, RowPack, HTAP & edge:** `rowpack`, `backup_enc`, `pager_vacuum`, `dw_bridge`, `dw_live_bridge`, `dw_htap_delta`, `dw_dist_htap`, `embed_wasm`, `embed_wasm_host_rows`, `embed_wasm_wal`
  - **Multimodal & SQL export:** `aql_multi`, `branch`, `sql_render`, `graph`, `graph_sql`, `vector`, `vector_quant`, `vector_1m`, `vector_1m_io`, `fts`, `fts_codec`, `jsonb`, `jsonb_gin`, `ai_memory`, `pitr_multi`, `pager_schema_jsonb`
  - **Cluster (11 ACR modules):** `acr_raft_tcp`, `acr_mtls`, `acr_dist_alnr_node`, `acr_dist_alnr_side`, `acr_dist_alnr`, `acr_dist_aql_push`, `acr_dist_aql_alnr`, `acr_dist_aql_join`, `acr_dist_stream`, `acr_alnr_client`, `vector_acr`
  - **Use it for:** Multimodal search, JSONB, graph, branching, SQL export, online vacuum, encrypted backups, agent memory, single/multi-shard HTAP, full-featured Wasm, and multi-process `ALNR` clusters with distributed AQL, joins, and change streams
- **Import-graph gate:** `tests/db/w12_lite_import_gate_test.aln` computes each core module's transitive closure and fails on any disallowed import (currently **28/28** core modules with `0` violations, modeled in Lean section 33), and builds/runs both lite profiles on Node, Bun, and C11 (`[SKIP]` when absent).
- **Measured profile footprints** (`gzip -9 -n`, [`results_lite_sizes_w12.json`](../../bench/db/results/results_lite_sizes_w12.json), via `bench/db/bench_lite_sizes_w12.aln`):
  - **`wasm32` (`--wasm-strip --wasm-compact --wasm-no-eh --wasm-min-pages 16`):** `embed_lite_wasm` **32.6 KiB** (`33,387 B` gzip / `84,732 B` raw, `16`-page `1.0 MiB` startup), **60.38%** smaller than `embed_wasm` (`82.3 KiB` gz / `219,118 B` raw) and **10.08x** smaller than `sql.js` (`328.5 KiB`).
  - **Standalone ELF:** `aql` core **319.2 KiB** vs `aql_multi` `588.3 KiB` on x86-64 (**45.74%** smaller) and **253.1 KiB** vs `459.4 KiB` on AArch64 Linux (**44.90%** smaller).
  - **C-ABI objects:** `embed_lite_c` **177.5 KiB** on arm64 Darwin, **181.5 KiB** on AArch64 Linux, and **193.1 KiB** on x86-64 (comparable to `embed_wasm` on native targets where the shared store and runtime dominate).
- **Opt-in API modules:** import `db.jsonb_gin` for GIN containment, `db.aql_multi` for multimodal AQL helpers, `db.pager_schema_jsonb` for AJNB-validated `pager_schema` `jsonb` columns, `db.pitr_multi` for HNSW/BM25 tombstone vacuum, and `db.graph_sql` for AlienGraph SQL rendering.

- **`lib/db/types.aln`** (`Pure (--caps none)`)
  - `DbErr`, `DbVal`, `ColDef`, `TableSchema`, 61-bit checked math (`db-i64-*`), RFC 3629 UTF-8/NUL validation, fail-closed LE binary codecs, L1 Slicing-by-4 Castagnoli CRC32C (`crc32c-*`).
- **`lib/db/btree.aln`** (`Pure (--caps none)`)
  - Persistent packed cache-line B+Tree (`IntOrdTree`, fanout 16..32, O(1) `iord-size`, zero-`reverse` `iord-top-desc`, `iord-range-desc`) and generic AVL `OrdTree` (`ord-append-asc` adds a strictly ascending run above the current maximum in O(k + log N)).
- **`lib/db/store.aln`** (`Pure (--caps none)`)
  - Authoritative `DbSnap` root, hash & ordered secondary indexes with HOT skip-unchanged updates, snapshot-keyed SIMD `ColSegment` (`i64-vec`).
  - Strictly serializable `db-exec-txn` and 4-precondition First-Committer-Wins SI (`db-begin-si`, `db-commit-si`, `db-prune-expired`).
  - `db-snap-bulk-put-rows` builds ordered secondary indexes in bulk (O(N) counting sort when keys allow it, heapsort otherwise).
- **`lib/db/wal.aln`** (`Pure codec + fd writer`)
  - 64B `ADBM v1` manifest, `ADBC v1` checkpoint, 36B `ADBW v1` WAL header, 32B header-CRC32C `ADBF` frames (both `WAL-F-SINGLE-OP` compact atomic frames and multi-op `BEGIN`/`OP`/`COMMIT` frames).
  - Strict replay FSM (`wal-replay`), offline prefix recovery (`wal-salvage`), 3-tier positional `WalWriter` (`WalSyncUnbuffered`, opt-in 32 KiB `WalSyncBuffered`, `WalSyncAlways`) with generation-tagged fencing, and the `WalDb` handle (`wal-db-*`).
- **[`db.log_tail`](../../lib/db/log_mods/log_tail.aln)** (`!fs !fs-ro !try`)
  - Keeps the bytes that an open cuts off a log in a synced file beside it (`<log>.cut-<offset>`), cuts only after that, and builds the text for the caller. It knows nothing of the format of a log, so any open of a log can use it. No open calls it yet.
  - The first line of the file is `ADBX1 <log> <offset> <bytes> <crc32c>`, filled up with blanks; the bytes follow. With a sync (`TailSynced`, `TailPowerSafe`) that line is written last, when the bytes and the name of the file are on the disk; with `TailUnsynced` nothing orders them there. A copy is whole only when the line has exactly this form, fits the name of the file and the number of bytes behind it, and has their checksum.
  - Each call writes a new file with mode 0600 under the next free name. On a file system that doesn't set the mode, the copy must not be more open to the group and others than the log is, or nothing is kept. Nothing here reads, uses or removes a file that is there. After 1,000 of them for one place the open only reads, until somebody removes some, under the lock of the store. An open that is killed after the cut has told nobody, so each open of a store also reports the copies that lie there, of all its logs (`tail-copies`).
  - It is for the stores of this library: the header of the module lists what a caller has to hold, first of all the exclusive lock of its store from before it read the log. The folder has to be on the file system of the log; a copy in another mount than the log is refused, or on another device where the system doesn't tell the mounts.
  - All this is for storage where a successful `fsync` means written, which no program can see: not an overlay mounted `volatile`, not a drive whose write cache loses its content with the power. On macOS and iOS `fsync` leaves data in the cache of the drive. There a copy that the caller asked for with `TailSynced` is safe when the process or the system ends, not when the power fails, and `TailPowerSafe` is refused.
- **[`db.wal_fast`](../../lib/db/wal_fast.aln)** (`!fs !fs-ro !try`)
  - Opt-in fixed-width integer KV WAL, not a replacement for relational `WalDb`. One writer owns a preallocated affine buffer combining reusable frame scratch with a dense index. Its file format is separate from the relational WAL.
- **`tests/db/fixtures/chaos_disk.aln`** (test fixture, `Pure (--caps none)`)
  - Deterministic crash/power-loss/torn-append/bit-flip/EIO disk simulator (`ChaosDisk`) for reproducible recovery testing.
- **`lib/db/dsl.aln`** (`Pure (--caps none)`)
  - Hygienic compile-time schema & query macros: `deftable`, `deftxn`, `defquery-pk`, `defquery-sum-ge`.
- **`lib/db/sql_render.aln`** (`Pure (--caps none)`)
  - SQL rendering only: relational query optimizer (`opt-query-plan`), SQLi-immune identifier quoting (`sql-quote-ident`), parameterized PostgreSQL (`$1`) and SQLite (`?1`) DDL/query/EXPLAIN renderers for external databases and exports (AlienDB never executes SQL).
- **`lib/db/cidx.aln`** (`Pure (--caps none)`)
  - Multi-column composite B+Tree index (`Cidx`): order-preserving, NUL-free `(v1, ..., vn, pk)` key encoding (exact IEEE-754 `f64` order, `-0.0 == +0.0`, `NaN` last), `cidx-seek` / `cidx-prefix-scan` / `cidx-range-scan`, `UNIQUE`, and `TxnOp` maintenance.
- **`lib/db/aql.aln`** (`Pure (--caps none)`)
  - AlienQL (AQL) core engine over `DbSnap`: PK / secondary / composite access, typed three-valued predicates, project / order / limit / distinct / top-k, overflow-checked aggregates and `GROUP BY`, window functions, hash and sort-merge joins (`INNER` / `LEFT`), data-defined plans, and materialized views.
- **`lib/db/aql_opt.aln`** (`Pure (--caps none)`)
  - Cost-based AQL core optimizer: `aql-analyze` statistics with equi-depth histograms, access-path choice (PK, secondary, composite), join ordering, and `aql-explain` plan trees.
- **`lib/db/aql_multi.aln`** (`Pure (--caps none)`)
  - Opt-in multimodal AQL and optimizer facade: vector k-NN (`aql-vec-knn`, `aql-vec-knn-where`, `aql-vec-exact`), BM25 FTS (`aql-fts`), hybrid RRF (`aql-hybrid`), JSONB / graph AQL helpers, and multimodal / SQL-render optimizer entry points (`aql-opt-vector`, `aql-opt-fts`, `aql-opt-render-sql`).
- **`lib/db/branch.aln`** (`Pure (--caps none)`)
  - O(1) zero-copy copy-on-write branches over `DbSnap` (`branch-fork`), LSN / timestamp time travel (`branch-as-of`), structural `branch-diff`, and 3-way `branch-merge` with explicit conflicts.
- **`lib/db/graph.aln`** (`Pure (--caps none)`)
  - Unified AlienGraph entity-link store: `GraphObj`, `GraphEdge`, dual `by-id2` HAMT + packed B+Tree `by-time` indexes, O(1) `edge_count`, bidirectional inverses, versioned tombstones, refill-fence predicate, and 2-hop neighbor traversal.
- **`lib/db/graph_sql.aln`** (`Pure (--caps none)`)
  - Opt-in AlienGraph SQL rendering (`graph-render-ddl`, `graph-render-edge-range-sql`) over `sql_render` for external DBA review and export.
- **`lib/db/storage.aln`** (`!fs !fs-ro !try`)
  - Tier 0 (`DurableMemory`), Tier 1 (`DurableWalBuffered`, persistent open WAL fd), and Tier 2 (`DurableTier2Sync`, persistent `<dir>/LOCK` `flock`, `fdatasync`, `fd-fsync-dir`, `disk-db-exec-batch-checked` group commit, writer fencing via `DiskTxnOut`).
- **`lib/db/acr_mods/acr_raft_tcp.aln`** (`!actors !net !fs !fs-ro !try`)
  - Real multi-process loopback TCP Raft database cluster over `acr_net` + Tier 2 `DiskDb`, content-CRC32C snapshots, ReadIndex linearizable reads, and `raft-tcp-node-main` CLI runner. See the [known problems](../db.md#known-problems-acknowledged-writes-can-be-lost).
- **`lib/db/pitr.aln`** (`!fs !fs-ro !io !try`)
  - Online MVCC hot backup (`APIT` v1 atomic `.tmp`+`fdatasync`+`rename`), continuous live `DiskDb` `ADBW` WAL archiving (`APWS`/`APIA` v1, CRC32C-authenticated headers & segments).
  - Exact Point-in-Time Recovery (`pitr-restore-to-lsn` / `pitr-restore-to-ts`) and `DiskDb` WAL epoch vacuum. After a restore, take a new base backup and start a new archive and cursor ([known problem](../db.md#known-problem-archiving-after-a-restore-dbpitr)).
- **`lib/db/pitr_multi.aln`** (`Pure (--caps none)`)
  - Opt-in multimodal tombstone vacuum (`pitr-vacuum-vector`, `pitr-vacuum-fts`) for HNSW and BM25 indexes.
- **`lib/db/embed_mods/embed_c.aln`** (`Pure (--caps none, --lib)`)
  - Stateless C-ABI `(export-c ...)` library surface cross-compilable to Linux x86-64, macOS/iOS/iOS-Sim arm64, and Android aarch64.
- **`lib/db/embed_mods/embed_lite_c.aln`** (`Pure (--caps none, --lib)`)
  - Featherweight core-only C-ABI `(export-c ...)` profile (PK, B+Tree, `ColSegment`, WAL roundtrip, reactive deltas) with zero multimodal dependencies.
- **`lib/db/embed_mods/embed_lite_wasm.aln`** (`Pure (--caps none, --lib)`)
  - Featherweight core-only `wasm32` AQL library (`DbSnap`, B+Tree, `ColSegment`, packed `alndb_put_batch`, reactive views) with zero vector/FTS bloat (`32.6 KiB` gzip native `--wasm-strip` release, `16`-page `1.0 MiB` startup, `10.08x` smaller than `sql.js`).
- **`lib/db/embed_mods/embed_wasm.aln`** (`Pure (--caps none, --lib)`)
  - Full multimodal AlienQL (AQL) `wasm32` / ARM64 edge library (`alndb-wasm-*` exports): `db.store` (`DbSnap`), ordered B+Tree secondary index, `ColSegment`, HNSW / flat recall, BM25, and incremental reactive views.
- **[`db.embed_lite_core`](../../lib/db/embed_mods/embed_lite_core.aln)** (core, `Pure (--caps none)`, no `export-c`)
  - Shared deterministic fixture generators and PK / secondary-index / `ColSegment` / reactive benchmark kernels linked by `embed_lite_wasm` and `embed_lite_c`. Release Wasm stripping uses the compiler's native `--wasm-strip` flag ([section 9](../db.md#stripped-release-wasm--wasm-wal-persistence---wasm-strip)).
- **[`db.backup_enc`](../../lib/db/backup_enc.aln)** (opt-in, `Pure (--caps none)`, native, mobile and `wasm32`)
  - `ADBE` v1 authenticated encrypted backups over `lib/crypto.aln` and `lib/crypto_safe.aln`: Suite 1 ChaCha20-Poly1305 and Suite 2 RFC 8452 AES-256-GCM-SIV, both keyed by HKDF-SHA256 ([section 8](../db.md#opt-in-encrypted-backups-dbbackup_enc-adbe-v1)).
- **[`db.dw_dist_htap`](../../lib/db/dw_dist_htap.aln)** (opt-in, `Pure (--caps none)`)
  - Multi-shard HTAP collector: ordered CDC batches from many shards land in one AlienDW `DwDeltaTable` through `db.dw_htap_delta`, fenced by a per-shard LSN vector watermark ([section 8](../db.md#opt-in-multi-shard-htap-collector-dbdw_dist_htap)).
- **`lib/db/acr_mods/acr_alnr_srv.aln`** (`!actors !fs !fs-ro !io !try`)
  - Native typed binary `ALNR` v1 RPC server: persistent loopback TCP sessions, 13-byte `ALDB` frame header with a 1 MiB body cap, and an `alnr-srv-dispatch` adapter for `acr_mtls` TLS listeners.
  - One `DiskDb` owner actor drains its mailbox into WAL group commits (`fdatasync` per group, or OS append before ack plus periodic `fdatasync` in async mode) across 12 opcodes (`PING`, `GET`, `PUT`, `DEL`, `RANGE`, AQL `SUM >=`, `TRANSFER`, `BATCH`, `CHECKPOINT`, sync mode, `STATS`, and `PIPELINE`).
- **`lib/db/acr_dist_alnr_node.aln`** (`!actors !io !fs !fs-ro !try`)
  - One durable `ALNR` v1 shard node process: a contiguous route-key interval in one `DiskDb` (KV rows, 2PC intents, documents, commit records, ownership, membership), quorum log shipping to followers (`REPL`), online `ADD_REPLICA` / `REMOVE_REPLICA`, CRC-checked `SNAP_CHUNK` rejoin, the zero-wait async fast path, and node-side search and AQL pushdown. See the [known problems](../db.md#known-problems-acknowledged-writes-can-be-lost).
- **`lib/db/acr_dist_alnr.aln`** (`!actors !io !exec !try`)
  - Multi-process cluster coordinator: launches, kills (`dist-alnr-kill9`), restarts and promotes shard processes; settles interrupted shard moves (`dist-alnr-move-recover`, `dist-alnr-move-report`); range or hash routing from `HEALTH` replies; 2PC transfers with `dist-alnr-recover`; scatter-gather vector, BM25 and RRF hybrid search; online `dist-alnr-split` / `dist-alnr-merge`, with `dist-alnr-move-recover` for interrupted ones; rolling `dist-alnr-add-replica` / `dist-alnr-remove-replica` membership.
- **`lib/db/acr_dist_alnr_side.aln`** (`Pure`)
  - Shard search sidecars shared by every node and the coordinator's oracle: BM25 postings, the L2 HNSW index and the deterministic `(value, pk)` top-k order.
- **`lib/db/acr_mods/acr_dist_aql_push.aln`** (`Pure`)
  - Shard-side AQL pushdown: value and `AqlPred` wire codecs and the `SCAN_FILTER` / `AGG` / `TOPK` evaluators over a node's owned KV rows, with mergeable `DaqPart` partials.
- **`lib/db/acr_mods/acr_dist_aql_alnr.aln`** (`!actors !io !fs-ro !try`; the mTLS helpers add `!fs`)
  - Opt-in coordinator for distributed AQL scan, aggregate, top-k and RRF over live shard processes (plaintext TCP or keep-alive mTLS), single-node oracles, and the shard-side mTLS front end (`dist-aql-node-main`). Its nodes start only from a base directory of their own user without group or other write access. The config writer syncs the parent of each new directory where the parent can be read; see [the config file rules](../db.md#distributed-aql-over-live-alnr-shards-dbacr_dist_aql_alnr).
- **[`db.acr_dist_aql_join`](../../lib/db/acr_mods/acr_dist_aql_join.aln)** (opt-in, `!actors`, `--acr`)
  - Distributed broadcast and co-partitioned joins and secondary-index equality / range lookups over live shard processes (`BJOIN` 69, `CJOIN` 70, `SIDX` 71), with single-node oracles.
- **[`db.acr_dist_stream`](../../lib/db/acr_mods/acr_dist_stream.aln)** (opt-in, `!actors !io !fs-ro !try`, `--acr`)
  - Live multi-shard change streams: `CDC_SINCE` (72) log-tail polls and a `DistChangeStream` with a per-shard LSN watermark vector, ascending delivery by log entry, and resume from a saved position (with [known problems](../db.md#known-problems-acknowledged-writes-can-be-lost)).
- **`lib/db/pager_schema.aln`** (`!fs !fs-ro !try`)
  - Variable-schema larger-than-RAM tables (`i64` / `f64` / `str` / `bool` / `jsonb`, nullable) over `db.pager` with an append-only 4 KiB CRC32C record heap.
  - One pager B+Tree for the primary index plus up to 7 disk secondary indexes committed atomically through one WAL, crash-safe step order, and atomic `schema.aps` (10M rows in a 16 MiB pool; failed writes or `sys-rename` errors fail the open and unlink `schema.aps.tmp`).
  - Supports covering indexes (`pschema-add-covering-index`, rebuilt after a crash), mmap read mode (`pschema-open-mmap`), `pschema-nowal` bulk ingest, and a type-checked inline load fast path.
- **`lib/db/dw_bridge.aln`** (`Pure + !actors`)
  - Zero-ETL AlienDB <-> AlienDW `ColSegment` fast path (72x-83x vs row ingest) and isolated-RPC live concurrent ACR HTAP view (178k tx/s OLTP + 1.1k rollups/s OLAP).
- **`lib/db/vector.aln`** (`Pure (--caps none)`)
  - Native SIMD Vector Search (`HnswIndex`, `FlatVecIndex`, `IvfSq8Index`, fused `f32-beam-search`, L2/Cosine/IP, tombstones, hybrid `DbSnap` filter, `AVEC` v1) beating C++ `hnswlib` on both uniform & clustered.
- **`lib/db/vector_quant.aln`** (`Pure (--caps none)`)
  - Compressed ANN quantization (`Bq1Index` 32x smaller 1-bit codes + rerank, `Pq8Index` 8x-16x product quantization, `AVQ1` CRC32C codec).
- **`lib/db/vector_acr.aln`** (`!actors`)
  - Multi-core ACR parallel HNSW search pools, `pmap` shared-index search (beating 8-thread `hnswlib` at 100k x 128-d), and parallel sharded builds.
- **`lib/db/ssi.aln`** (`Pure (--caps none)`)
  - True Serializable Snapshot Isolation (Cahill et al. `SIREAD` key/range/table locks, rw-antidependency pivot abort `40001`, sticky GC conflict flags, 18 Lean 4 SSI proofs).
- **`lib/db/pager.aln`** (`!fs !fs-ro !try`)
  - Larger-than-RAM 4 KiB slotted-page (`APG1`) CLOCK buffer-pool B+Tree with persistent `io_uring`, physiological CRC32C WAL, dual-meta fuzzy checkpoint, and `flock`.
  - Key-sorted `pager-update-batch`, cascading leaf redistribution, single-put leaf/parent cursor hints, `pager-open-wb` bounded write buffer, streaming sorted-run leaf builder, and opt-in `pager-nowal` bulk ingest (durable at checkpoints).
  - One-pass batch inline encoder, identity batch order for strictly ascending batches, and one-builder WAL blocks.
- **[`db.pager_vacuum`](../../lib/db/pager_vacuum.aln)** (opt-in, `!fs !fs-ro !try`)
  - Online compaction of a `db.pager` or `db.pager_schema` database: `pager-vacuum-stats`, `pager-vacuum`, `pschema-vacuum` (and the test hook `pager-vacuum-at`). Imported by no core module ([section 5](../db.md#opt-in-online-vacuum-dbpager_vacuum)).
- **`lib/db/pager_mmap.aln`** (`!fs !fs-ro !try`)
  - Opt-in read-only `mmap` read path (`pager-mmap-open`, `pager-mmap-get`, `pager-mmap-scan`): pages are CRC32C-swept once when mapped, resident pool frames win over the mapping, and a failed `fd-mmap-ro` (such as `-ENOSYS` on the Apple PAL) falls back to the pool.
- **`lib/db/fts.aln`** (`Pure (--caps none)`)
  - Pure BM25 full-text search (delta-varint `AFTS` v1 codec, AND/OR/phrase/prefix, stemming, stopwords, tombstones) + Hybrid Vector+BM25 RRF beating SQLite FTS5 1.5x-55x.
- **`lib/db/jsonb.aln`** (`Pure (--caps none)`)
  - Compact binary `JSONB` (`AJNB` v1, sorted binary-searchable keys, `->`/`->>`/`#>`/`#>>`/`@>`/`?`/`?|`/`?&`/`jsonb-set`) and `JsonbExprIdx` path-expression index.
- **[`db.jsonb_gin`](../../lib/db/jsonb_gin.aln)** (`--caps none --strict-types`)
  - Opt-in `JsonbGinIdx` and `jsonb-gin-*` containment index. Intersects sorted path/value postings and confirms with exact `jsonb-contains?`, so matches across distinct array elements never combine into false positives. `put` and `del` return new persistent snapshots copying only affected posting lists.
- **`lib/db/acr_mtls.aln`** (`!actors !io !fs-ro !try`)
  - Authenticated loopback/inter-node TLS 1.3 framed RPC adapter over `lib/acr_tls_mods/acr_tls.aln` with pinned server keys, 32-byte PSK transcript MAC, and exact 4 MiB frame cap.
- **`lib/db/embed_mods/embed_reactive.aln`** (`--lib C-ABI`) over **`lib/db/embed_reactive_core.aln`** (export-free, importable from `--acr` and `--out-elf` programs)
  - Ultra-compact (`214 KiB` arm64 `.o`) zero-dependency reactive query/subscription C-ABI layer (`alndb_react_*`) with dirty-table tracking, exact 128-bit sums, and slot-reusing unsubscribe.
- **`lib/db/vector_1m.aln`** (`Pure (--caps none)`)
  - 1M-scale compact quantized vector index (`CompactVecIndex`: `CompactSq8` 128 B/vec, residual `CompactSq2` 32 B/vec, residual `CompactBq1` 16 B/vec) over IVF coarse lists (up to 4,096), L2/Cosine/IP, tombstones, and CRC32C-sealed `AV1M` v1 fail-closed codec.
- **`lib/db/vector_1m_io.aln`** (`!fs !fs-ro !try`)
  - 2-pass streaming `CompactVecIndex` build from raw `.f32` files (512-vector chunks), exact `f32` rerank via `fd-pread-u8` / `fd-mmap-ro`, and atomic `AV1M` save (`.tmp` + `fdatasync` + `rename`) and load.
- **`lib/db/fts_codec.aln`** (`Pure (--caps none)`)
  - `AFTS` v1 wire codec and bytewise token normalization split out of `db.fts` (exports unchanged; non-Boolean tombstones rejected even under a valid CRC).
- **`lib/db/pager_wb.aln`** (`Pure + fd helpers`)
  - `pager-put-batch` ordering (stable LSD radix sort, last put of a repeated key wins) plus the CRC32C page seal, layout checks, meta page codec and positional I/O helpers of `db.pager`.
- **`lib/db/dense.aln`** (`Pure (--caps none)`)
  - Single-owner in-place dense-key table of fixed-width `i64` rows in one affine `!i64-vec`: borrowing `dense-ref`/`dense-has` read macros, all-or-nothing ordered `dense-set-batch` (last write of a repeated key wins).
  - `dense-from-snap` loads from a committed `db.store` table and `dense-export-rows` writes back into MVCC. No snapshot history: the owning actor serializes reads and writes.
- **`lib/db/pager_gap.aln`** (core, `Pure (--caps none)`)
  - In-page `APG1` entry layout split out of `db.pager`: shifts, re-lays and a frame-local leaf gap at the insert cursor, so a cluster of nearby single puts moves fewer entries. The gap is closed before any page image, eviction, scan, batch, delete, split or sibling shift sees the leaf.
- **`lib/db/pager_inline.aln`** (core, `Pure (--caps none)`)
  - Compact inline-row codec for `pager_schema` inline tables: a 2-bit null / bool bitmap, varint integers, half-integer `f64` varints and length-prefixed strings, with strict decoding. Rows up to 64 encoded bytes live in the primary B+Tree.
- **`lib/db/pager_schema_jsonb.aln`** (opt-in, `!fs !fs-ro !try`)
  - AJNB validation for `pager_schema` `jsonb` columns (`pschema-jsonb`, `pschema-val-jsonb`, `pschema-put-jsonb`, `pschema-put-batch-jsonb`); the core table module stores raw `DbBytes` and never imports `db.jsonb`.
- **`lib/db/acr_mods/acr_alnr_client.aln`** (opt-in, `!actors !io !fs-ro !try`, `--acr`)
  - Keep-alive `ALNR` v1 client pool over plaintext TCP or mTLS (TLS 1.3, pinned Ed25519 server key, one PSK proof per connection), with automatic reconnect for requests that provably did not execute, plus a keep-alive server adapter for `acr_alnr_srv`.
- **`lib/db/ai_memory.aln`** (opt-in, `Pure (--caps none)`)
  - Hybrid agent memory over `db.store`, `vector`, `fts`, `graph` and `branch`: `mem-put` / `mem-recall` with namespace, metadata and 2-hop graph scopes, recency decay, `mem-as-of` time travel and O(1) `mem-fork-episode` / `mem-diff-episode` / `mem-commit-episode`.
- **`lib/db/dw_live_bridge.aln`** (opt-in, `Pure (--caps none)`)
  - Incremental AlienDB to AlienDW CDC: each signed 512-PK range owns one immutable columnar stripe, and a committed micro-batch (`live-apply-ops`, `live-apply-snap`, `live-apply-wal`) repacks only the touched ranges.
- **`lib/db/embed_wasm_accounts.aln`** (core, `Pure (--caps none)`)
  - Shared accounts schema and bulk-load path used by the Wasm embeddings.
- **`lib/db/embed_mods/embed_wasm_host_rows.aln`** (opt-in, `--caps ffi --lib`)
  - Optional `wasm32` host staging ABI (`alndb_stage_row`, `alndb_put_staged_batch`): rows are staged in caller-owned linear memory with null, alignment and 4 GiB bounds checks, then committed in one batch. No host imports and no persistent database roots.
- **[`db.embed_wasm_wal`](../../lib/db/embed_wasm_wal.aln)** (opt-in, `Pure (--caps none)`, native or `wasm32 --lib`)
  - Portable `ADBW` v2 / v3 WAL codec for Wasm and other hosts that own their own storage: `wasm-wal-init`, `wasm-wal-append-put` / `-del` / `-batch` (one frame per commit, consecutive LSNs), `wasm-wal-checkpoint` (v3 packed binary table snapshots), `wasm-wal-replay` (v2 and v3 bases, bulk-load replay) and `wasm-wal-encode-header-version`.
  - Contains zero I/O, host imports, or retained roots; the host persists bytes and acknowledges only after a durable write.
- **[`db.dw_htap_delta`](../../lib/db/dw_htap_delta.aln)** (opt-in, `Pure (--caps none)`)
  - Live Zero-ETL HTAP session over the AlienDW `DwDeltaTable` (`lib/dw/htap_delta.aln`): `htap-delta-open`, `htap-delta-apply-batch`, `htap-delta-apply-wal`, `htap-delta-compact` and AlienDW AQL / `DwPlan` queries on an O(1) live snapshot, with `DwStrDict` string columns and strict `(tx-id, lsn)` fencing.

---

---

## 10. Formal Verification, Deterministic Chaos & Differential Fuzzing

- **Native Certifying Verifier (`--verify-native`)**
  - **Artifact**: `tests/db/verify_txns.aln`
  - **Scope & Guarantee**: **10 contracts, 215 VCs, 150 kernel certs** (~35 ms, pure `--caps none`): 61-bit balance transfer conservation, FCW SI commit guard, WAL non-interleaved FSM, AlienGraph refill-version fencing, O(1) `edge_count` non-negativity, overflow-safe shard modulo.
- **Extracted Lean 4 Contracts (`--verify`)**
  - **Artifact**: `tests/db/verify_txns.aln`
  - **Scope & Guarantee**: **10 mechanically extracted Lean 4 theorems (`0 sorry`, zero skipped proof steps inside Lean)** compiled directly from the Alien AST.
- **Hand-Modeled Lean 4 Safety Proofs (`--verify-acr-file`)**
  - **Artifact**: `bench/verify/db/AlienDbSafety.lean`
  - **Proof count & audit**: **356 sealed public theorems** (`154` private helpers, `510` total; `0 sorry`, `0` custom axioms, `#print axioms` audited on every public theorem under Lean 4.36.0). Combined with the `68` extracted-code theorems and `10` `--verify` contracts, AlienDB totals **`434` public proofs** (`424` sealed Lean 4.36.0 theorems).
  - **Core storage, MVCC, SSI & graph**: secondary index coherence, WAL crash-recovery atomicity and fail-closed FSM, MVCC immutability, FCW SI lease/schema guards, Cahill et al. True SSI (write-skew, read-only, phantom-range, sticky-GC), relational optimizer rewrites, and AlienGraph count exactness & refill safety.
  - **2PC, mmap & delta replay**: stateful cross-shard 2PC `CoordLog` recovery and conservation, stateful `MmapTable` lifecycle ABA immunity and reader/close mutual exclusion, and multi-key delta+WAL replay with fail-closed LZ4 decoding.
  - **Distributed SSI, AQL & `cidx`**: broadcast/left join equivalence with `NULL` padding, distributed SSI cross-shard pivot aborts, elastic shard merge linearizability, `cidx` order-preserving NUL-free keys, `aql` hash/sort-merge/nested-loop join equivalence, aggregate shard homomorphism, and materialized-view refresh.
  - **`ADBW`, `APG1` & `ALNR` pipelines (sections 24-28, 40 theorems)**:
    - `ADBW` group-commit framing and torn-tail recovery, `APG1` leaf packing and `pager_schema` coherence, coalesced `ALNR` `OP_PIPELINE` fencing (8), and generation-tagged `WalWriter` tokens / bulk `OrdTree` ingest (8).
    - Multi-process `ALNR` 2PC recovery and quorum safety (8), `aql_opt` plan equivalence (7), and O(1) CoW branching / 3-way merge / reactive deltas (9).
  - **Fast WAL, GIN, rejoin, agent memory & lite gate (sections 29-33, 44 theorems)**:
    - `wal_fast` durability, fencing, and torn-tail recovery (9); `jsonb_gin` zero false negatives/positives and covering-tuple exactness (9).
    - Pipelined group commit, paged split/merge, follower rejoin, and exact-once mTLS close (9); `ai_memory` hybrid ranking and `dw_live_bridge` parity (9); core/lite import-graph allowlist and affine Wasm staging (8).
  - **Pager ceilings, Wasm WAL, membership, dist AQL & HTAP delta (sections 34-38, 50 theorems)**:
    - Pager write buffer, no-WAL crash barrier, mmap fencing, and 16 MiB pool budget (10); portable Wasm WAL codec and accounts fast-path fallback (10).
    - Async fast-path guard, rolling membership, and snapshot-chunk rejoin (10); distributed AQL pushdown merge soundness (10); live HTAP `DwDeltaTable` parity (10).
  - **Online vacuum, release stripping, joins, change streams & encrypted backups (sections 39-43, 50 theorems, 35 private lemmas)**:
    - Online vacuum (`pager.db` preserved on pre-rename errors, empty WAL before rename, key conservation, zero dead pages) and staged-block `EIO` fixes (10).
    - Native `--wasm-strip` preservation and zero-allocation ordered-lane load equivalence (10).
    - Broadcast `INNER`/`LEFT` and co-partitioned join oracle parity, aggregate homomorphism, `SIDX` exactness, and 2PC `COMMIT` reply holding (10).
    - Change-stream watermark monotonicity, exact dedup, quorum/high-water gating, fail-closed gaps, and leaderless-window rediscovery (10).
    - `dw_dist_htap` vector watermarks plus `ADBE` suite dispatch, header-bound HKDF info, zero key/salt rejection, fixnum length guard, unique chunk nonces, and anti-rollback (10).
- **Extracted-Code Lean 4 Proofs**
  - **Artifacts**: `bench/verify/db/AlienDbExtracted.lean` (extracted by `alien-lean` from 11 shipped `lib/db` modules), `bench/verify/db/AlienDbExtractedProof.lean`, `run_verify.aln --check-crypto-extraction AlienDbExtracted`
  - **Proof count & audit**: **68 sealed public theorems** (`48` private lemmas, `116` total; `0 sorry`, Init-only, every public theorem `#print axioms` audited) stated directly over the extracted Alien definitions with no hand-written model in between.
  - **Scope (storage & edge):** `backup_enc` `ADBE` v1 bounds; `embed_wasm_wal` `ADBW` v2/v3 frame and overflow bounds; `types` u60/i61 caps; `pager_wb` `APG1` `fixp`/`layout_word` injectivity; `pager_vacuum` error-code distinctness; `pager_inline` entry/word bounds.
  - **Scope (HTAP, Wasm & cluster):** `dw_dist_htap` `ShardRange` ownership and disjointness; `embed_reactive_core` PAL buffer disjointness and 128-bit sum; `embed_wasm_accounts` row-count cap and linear-memory bounds; `acr_dist_alnr` interval routing and `move-ranges`; `sql_render` SQLi identifier whitelist.
  - **Drift gate**: `run_verify.aln --check-crypto-extraction AlienDbExtracted` re-runs `alien-lean` and fails on any byte drift; `make verify-db` runs it before checking both Lean files.
- **Deterministic Crash Simulation & Live Jepsen**
  - **Artifacts**: `tests/db/run_db_tests.aln`, `tests/db/distributed/w11_dist_alnr_jepsen_test.aln`
  - **Scope & Guarantee**: **100 deterministic `ChaosDisk` crash seeds** (power loss, torn WAL tails, bit flips, EIO fencing) plus a live multi-process `ALNR` Jepsen suite (real `kill -9`, 2PC recovery, quorum replication, and failover).
- **Corruption, SSI & AQL Suites**
  - **Artifacts**: `tests/db/w9_chaos_suite_test.aln`, `tests/db/aql_engine_w10_test.aln`
  - **Scope & Guarantee**: **600/600** corruption and torn-frame cases, **500/500** SSI chaos schedules, and full AQL engine, composite-index, join, window, aggregate, and materialized-view checks.
- **Chaos & Property Swarms (`12,100+` total trials, `0` failures, `lingering=0` processes)**
  - **AQL & storage swarm (`tests/db/w10_aql_chaos_c6_test.aln`, `1,300` trials):** 500 `cidx` ordering/range trials, 500 `aql` differential join/aggregate/matview trials, and 300 adversarial pager/WAL/JSONB/FTS/HNSW corruption inputs.
  - **Optimizer, branching, WAL & live 6-process cluster swarm (`tests/db/w11_chaos_c7_test.aln`, `1,800` trials):** 500 `aql_opt` oracle plans, 400 branching/merge trials, 400 bulk `OrdTree` trials, 400 3-tier `WalWriter` trials, and 100 live 2x3 `acr_dist_alnr` 2PC/quorum trials.
  - **Fast WAL, GIN, agent memory, HTAP & mTLS cluster swarm (`tests/db/w12_chaos_c8_test.aln`, `2,500` trials):** 500 `wal_fast`, 600 `jsonb_gin`, 500 `ai_memory`, 500 `dw_live_bridge`, and 400 live `acr_dist_alnr` TCP/mTLS + Wasm staging trials.
  - **Pager ceilings, Wasm WAL, HTAP delta, dist AQL & membership swarm (`tests/db/w13_chaos_c9_test.aln`, `3,000` trials):** 600 pager (`pager-open-wb`, `pager-nowal`, `pager-mmap-get`), 600 `embed_wasm_wal` (400 native + 200 live `wasm32 --lib` under Node), 600 `dw_htap_delta`, 600 live 4-shard dist AQL (TCP/mTLS), and 600 live `rf = 3` rolling-membership trials.
  - **Vacuum, release Wasm, multi-shard HTAP, joins & streams swarm (`tests/db/w14_chaos_c10_test.aln`, `3,501` trials; `strace`/Node `[SKIP]` if absent):**
    - 700 `pager_vacuum` / `pschema-vacuum` trials including real `strace` fault injection (`fdatasync` `EIO`, `pwrite64` `ENOSPC`, `renameat` `EIO`/`SIGKILL`).
    - 701 native `--wasm-strip`, `--wasm-compact`, ordered-lane load, and `embed_wasm_wal` trials (200 live `wasm32 --lib` under Node).
    - 700 4-/8-shard `dw_dist_htap` + `backup_enc` Suite 1/2 trials.
    - 700 live 4-shard broadcast/co-partitioned join and `SIDX` trials alternating TCP and mTLS.
    - 700 live 4x3 replicated change-stream trials with leader failover and leaderless-window rediscovery.
- **Differential & Storage/Wire Chaos Fuzzers**
  - **Artifacts**: `tests/db/fuzz_db_test.aln`, `tests/db/storage/fuzz_storage_wire_test.aln`
  - **Scope & Guarantee**: **3,150+ seeded fuzz cases** testing packed B+Tree bulk delete/reinsert, 500 corrupt mutations + every-offset truncation across Manifest/Ckpt/WAL codecs (`xa-try` 0 traps), multi-table SI schedules, and SQL rendering quoting.
  - Also verifies AQL SIMD/index/scalar aggregate parity, 256-slot `fd-mmap-*` ABA exhaustion, and 1..128-entry `io_uring` batch boundaries under `--gc-size 65536`.
- **Durability & Security Hardening Invariants (covered by `make test-db`, which selects `82` suites):**
  - **Pager & `pager_schema`:** `sync=0` WAL `fdatasync` barrier before checkpoint publication, single-`pwrite` WAL block writes, per-file vacuum generation word to fence stale readers across online compaction, and `O_CREAT|O_EXCL|O_NOFOLLOW` temp staging for `schema.aps.tmp`.
  - **WAL & `wal_fast`:** 32 KiB batched checkpoint writes in `wal_fast`, streaming chunked WAL replay to bound recovery memory, and sticky `last-ckpt-err` latching so failed checkpoints never silently advance.
  - **Distributed 2PC & Raft:** 2PC payload digest verification and durable primary epoch fencing across `acr_dist_alnr*`, plus Raft torn-tail atomic truncation and corrupt-metadata fail-closed startup in `acr_raft_tcp`. See the [known problems](../db.md#known-problems-acknowledged-writes-can-be-lost).
  - **Dogfooded apps:** persisted monotonic `backup_gen` anti-rollback counter and atomic `CDashboard` state updates in `examples/db/notes_web_app.aln`.

---

## 11. Head-to-Head Benchmarks (7 Databases + Mobile Hardware)

All comparisons use identical datasets, schemas, and strictly asserted bit-exact checksums (`bench/db/bench_aliendb.aln`, `bench/db/bench_graph_alndb.aln`, `bench/db/bench_oss_dbs.cpp`, `bench/db/bench_embed_c.c`).

**AlienDB (AlienQL)** is the native typed path (`db.dsl` queries, `db.store`, `db.aql`, `db.pager`, `db.vector`, `db.fts` and `db.jsonb` called directly); AlienDB has no SQL execution path to benchmark. OSS rows come from the recorded runs named in each table; where a row was not measured it shows `--`.

<blockquote>

**`OLTP, WAL & DISTRIBUTED`**

- **Durable OLTP:** `14,323 TPS` durable TPCB with `fsync` (`1.6x-1.7x` PostgreSQL 17.2 across all `8` configs)
- **Distributed `ALNR`:** `262.9k` 8-shard async ops/s and `6,330` `fsync` 2PC transfers/s (`4,604` on 2x3 quorum, quiet-window baseline)
- **10M bulk ingest:**
  - `1.62x` faster than LMDB (no-WAL `mmap`; that mode trails LMDB on index equality and scan)
  - `2.80x` faster than RocksDB (WAL-logged pool)
- **Live Zero-ETL HTAP:** `202.8x` faster incremental delta apply vs stock rebuild (`331 us` apply, `1.46 ms` E2E; `1.10 ms` 4-shard 50k)

</blockquote>

<blockquote>

**`EMBEDDED, EDGE WASM & SIZE`**

- **Embedded reads & analytics:** `2.9x-9.1x` faster `500k` PK lookups (`55.01 ms`) and `5.8x-57.8x` faster `1M` columnar aggs (`1.38 ms`)
- **Compact footprints:** `32.6 KiB` gz `embed_lite_wasm` (`10.08x` smaller than `sql.js`; `82.3 KiB` full multimodal) and `177.5 KiB` gz arm64 Darwin C-ABI
- **Edge Wasm queries & WAL:** Bun `5/5` `#1` (`16m` `1.31x` full / `1.61x` lite, `2.04x` staged); `ADBW` v3 single-buffer checkpoint codec `4.89 ms` (`4x` faster) and `3.38x-3.56x` faster 100-row commit persist (`4.24` / `1.84 ms`)

</blockquote>

<blockquote>

**`PROOFS & RELIABILITY`**

- **Machine-checked proofs:** `434` public proofs (`356` model + `68` extracted-code across `11` modules + `10` `--verify`, `0 sorry`)
- **Strict build gate:** checks the 65 `lib/db` modules under `--strict-types -O2`. The default `make test-db` target selects `82` suites.
- **Chaos testing:** `12,100+` chaos-swarm trials (`0` lingering processes)

</blockquote>

Every number above comes from `bench/db/results/` (the mTLS pool: `bench/db/results_mtls_pool_w12.json`); jump to a full breakdown below:
- [Pager & Vacuum](#larger-than-ram-pager--online-vacuum-vs-rocksdb-lmdb--sqlite3) | [`ALNR` vs PostgreSQL 17.2](#alnr-v1-rpc-vs-postgresql-172-tpcb-1-rtt--6-rtt) | [Edge `wasm32` & Wasm WAL](#edge-webassembly-wasm32-vs-sqljs--adbw-v3-wasm-wal) | [Lite Profile Sizes](#lite-profile-binary-sizes)
- [WAL & JSONB GIN](#fast-kv-wal-relational-wal--opt-in-jsonb-containment) | [Distributed `ALNR` & mTLS](#multi-process-distributed-alnr-scaling--keep-alive-mtls-pool) | [Distributed AQL, Joins & Streams](#distributed-aql-pushdown-joins-secondary-indexes--change-streams)
- [Live HTAP & Encrypted Backups](#live-zero-etl-htap-dwdeltatable-multi-shard-cdc--encrypted-backups) | [Current Ceilings & Known Limits](#current-ceilings--known-limits)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/db-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/db-1-light.svg"><img src="../assets/bench/db/db-1-light.svg" alt="AlienDB: 500k PK Lookup (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/db-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/db-2-light.svg"><img src="../assets/bench/db/db-2-light.svg" alt="AlienDB: 50k Secondary Index (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/db-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/db-3-light.svg"><img src="../assets/bench/db/db-3-light.svg" alt="AlienDB: 1M Columnar Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/db-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/db-4-light.svg"><img src="../assets/bench/db/db-4-light.svg" alt="AlienDB: 50k Bulk Load (ms)" width="390"></picture>
</p>

### Linux x86-64: AlienDB (AlienQL) `-O2` vs 6 Popular Open-Source Databases (3-run median, ms)

**Headline results:**
- **500k PK lookups:** **55.01 ms** (**2.9x** LMDB, **4.5x** SQLite 3.54.1 `:memory:`, **5.7x** LevelDB, **9.1x** RocksDB).
- **50k secondary index lookups:** **11.66 ms** (**4.0x** LMDB, **4.3x** SQLite `:memory:`, **9.0x** LevelDB, **9.7x** RocksDB).
- **1M columnar aggregation:** **1.38 ms** (**5.8x** DuckDB, **6.9x** LMDB, **28.2x** LevelDB, **29.7x** SQLite, **57.8x** RocksDB).
- **50k bulk load:** **21.16 ms** (**1.2x** DuckDB, **1.9x** LMDB, **2.3x** LevelDB, **2.4x** SQLite, **5.1x** RocksDB).
- **2k transactions (in-memory & buffered WAL):** **1.39 ms** `:mem` (**1.5x** SQLite `:mem`); buffered WAL `gc100` (**3.22 ms**) beats LevelDB `sync=off` (`3.39 ms`) and RocksDB `sync=off` (`5.00 ms`), while single-txn buffered WAL (`t1_buf`) is **6.34 ms**.
- **2k transactions (Tier 2 `fdatasync`):** 50-txn group commit `gc50` takes **101.72 ms** (**47.5x** vs
  RocksDB per-txn sync `4,830.12 ms`, **50.4x** vs LevelDB per-txn sync `5,126.21 ms`, **135.6x** vs LMDB
  per-txn sync `13,795.80 ms`; note `gc50` amortizes 50 transactions per `fdatasync` vs rivals' per-txn
  sync). Single-txn `aliendb_t2_sync` is **5,847.19 ms** on shared btrfs (where 2,000 individual `fdatasync`
  calls dominate ~99% of wall time at ~2.4-2.9 ms/call), while dedicated `db.wal_fast` `FastSync` beats
  LevelDB `sync=true` (**5,242.6** vs `5,729.8 ms`, **1.09x**,
  [`results_wal_w11.json`](../../bench/db/results/results_wal_w11.json)).

<details>
<summary>Full Linux x86-64 7-database benchmark breakdown (3-run median, ms)</summary>

- **AlienDB (AlienQL) `-O2`**
  - **W1: 500k PK:** **55.01**
  - **W2: 50k SecIdx:** **11.66**
  - **W3: 20x Agg (1M):** **1.38** col (32.5 row)
  - **W4a: 50k Bulk:** **21.16**
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** **1.39** `:mem` / **6.34** `t1_buf` (**3.22** `gc100`) / **5,847.19** single-txn T2 sync (**101.72** 50-txn `gc50`)
- **LMDB 0.9.33**
  - **W1: 500k PK:** 161.59
  - **W2: 50k SecIdx:** 46.62
  - **W3: 20x Agg (1M):** 9.56
  - **W4a: 50k Bulk:** 39.28
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 14.13 (`NOSYNC`) / 13,795.80 (`SYNC`)
- **SQLite3 3.54.1 (`:memory:` & WAL)**
  - **W1: 500k PK:** 247.41
  - **W2: 50k SecIdx:** 50.00
  - **W3: 20x Agg (1M):** 41.01
  - **W4a: 50k Bulk:** 51.35
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 2.09 (`:mem`) / 16.04 (`WAL OFF`) / 53.61 (`WAL NORMAL`)
- **LevelDB 1.23**
  - **W1: 500k PK:** 311.12
  - **W2: 50k SecIdx:** 104.78
  - **W3: 20x Agg (1M):** 38.95
  - **W4a: 50k Bulk:** 49.20
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 3.39 (`off`) / 5,126.21 (`on`)
- **RocksDB 9.7.3**
  - **W1: 500k PK:** 501.83
  - **W2: 50k SecIdx:** 113.38
  - **W3: 20x Agg (1M):** 79.74
  - **W4a: 50k Bulk:** 108.62
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 5.00 (`off`) / 4,830.12 (`on`)
- **Valkey / Redis 8.0.1 (pipe)**
  - **W1: 500k PK:** 283.45
  - **W2: 50k SecIdx:** --
  - **W3: 20x Agg (1M):** --
  - **W4a: 50k Bulk:** 38.78
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 1.60 (pipelined) / 43.77 (1-RTT)
- **DuckDB 1.1.3 (`:memory:`)**
  - **W1: 500k PK:** 65,937.55
  - **W2: 50k SecIdx:** 6,606.99
  - **W3: 20x Agg (1M):** 7.96
  - **W4a: 50k Bulk:** 26.15
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 523.15

</details>

AlienDB (AlienQL) is measured via `bench/db/bench_aliendb.aln`. Where OSS leads: LevelDB `sync=false` (`2.612 ms`) beats the relational `WalSyncUnbuffered` path (`4.771 ms`), while opt-in `wal_fast` beats LevelDB (`1.847 ms` unbuffered, `5,242.6` vs `5,729.8 ms` `fdatasync`, [WAL & JSONB GIN](#fast-kv-wal-relational-wal--opt-in-jsonb-containment)).

### AlienGraph Entity-Link Graph (10k Nodes, 200k Edges; 3-run median, ms)

**Headline results:**
- **Load 200k edges:** **21.83 ms** (**2.2x** DuckDB, **2.6x** LMDB).
- **`obj_get` 200k:** **3.24 ms** (**13.6x** LMDB, **25.6x** SQLite3).
- **`edge_range` 50k:** **6.03 ms** (**4.7x** LMDB, **11.1x** SQLite3).
- **`edge_count` 200k (`O(1)`):** **4.96 ms** (**8.5x** LMDB, **48.4x** SQLite3).
- **2-hop 5k traversals:** **2.42 ms** (**5.7x** LMDB, **12.2x** SQLite3).

<details>
<summary>Full AlienGraph 6-database benchmark breakdown (3-run median, ms)</summary>

- **AlienDB (AlienQL) AlienGraph `-O2`**
  - **G0: Load 200k:** **21.83**
  - **G1: `obj_get` 200k:** **3.24**
  - **G2: `edge_range` 50k:** **6.03**
  - **G3: `edge_count` 200k:** **4.96**
  - **G4: 2-Hop 5k:** **2.42**
- **LMDB 0.9.33 Graph**
  - **G0: Load 200k:** 56.69
  - **G1: `obj_get` 200k:** 44.22
  - **G2: `edge_range` 50k:** 28.49
  - **G3: `edge_count` 200k:** 42.19
  - **G4: 2-Hop 5k:** 13.91
- **SQLite3 Graph (`:memory:`)**
  - **G0: Load 200k:** 200.79
  - **G1: `obj_get` 200k:** 82.86
  - **G2: `edge_range` 50k:** 66.70
  - **G3: `edge_count` 200k:** 239.94
  - **G4: 2-Hop 5k:** 29.43
- **RocksDB 9.7.3 Graph**
  - **G0: Load 200k:** 105.42
  - **G1: `obj_get` 200k:** 103.03
  - **G2: `edge_range` 50k:** 73.97
  - **G3: `edge_count` 200k:** 104.34
  - **G4: 2-Hop 5k:** 34.59
- **Valkey 8.0.1 Graph (pipe)**
  - **G0: Load 200k:** 145.23
  - **G1: `obj_get` 200k:** 109.51
  - **G2: `edge_range` 50k:** 67.76
  - **G3: `edge_count` 200k:** 87.05
  - **G4: 2-Hop 5k:** 30.12
- **DuckDB 1.1.3 Graph**
  - **G0: Load 200k:** 48.84
  - **G1: `obj_get` 200k:** 26,361.56
  - **G2: `edge_range` 50k:** 21,762.17
  - **G3: `edge_count` 200k:** 59,557.48
  - **G4: 2-Hop 5k:** 13,138.50

</details>

AlienGraph rows use the native `db.graph` API (`db.graph_sql` renders AlienGraph SQL for export only).

### Native SIMD Vector Search (`db.vector`, `vector_quant`, `vector_acr`)

**10k x 128-d (`M=16, ef_con=100, ef_search=64, K=10`, single pinned core, median of 3 interleaved runs):**
- **Uniform HNSW vs C++ `hnswlib` v0.8.0 (`-O3 -march=native`):** **23,528 QPS** (**1.39x** `hnswlib` `16,866 QPS`), **956 ms** build (vs `1,274 ms`), Recall@10 **0.7098** (vs `0.7094`).
- **Clustered HNSW vs C++ `hnswlib`:** **69,799 QPS** (**1.44x** `hnswlib` `48,470 QPS`), **307 ms** build (vs `380 ms`), Recall@10 **0.9999**.
- **Exact Flat SIMD:** **10,614 QPS** Uniform (`0.28 ms` build, **38x-46x** DuckDB 1.1.3) and **12,550 QPS** Clustered.
- **IVF-SQ8 (`nprobe=8`):** **29,143 QPS** Uniform and **20,532 QPS** Clustered (`284 ms` build).

<details>
<summary>Full 10k x 128-d SIMD vector search breakdown</summary>

- **AlienDB (AlienQL) HNSW (`-O2`, pure `--caps none`)**
  - **Uniform Build (ms):** **956**
  - **Uniform QPS (Recall@10):** **23,528** (**0.7098**)
  - **Clustered Build (ms):** **307**
  - **Clustered QPS (Recall@10):** **69,799** (**0.9999**)
- **`hnswlib` v0.8.0 (C++ `-O3 -march=native`)**
  - **Uniform Build (ms):** 1,274
  - **Uniform QPS (Recall@10):** 16,866 (0.7094)
  - **Clustered Build (ms):** 380
  - **Clustered QPS (Recall@10):** 48,470 (0.9999)
- **AlienDB Flat Exact SIMD (`-O2`)**
  - **Uniform Build (ms):** **0.28**
  - **Uniform QPS (Recall@10):** **10,614** (1.000)
  - **Clustered Build (ms):** 0.28
  - **Clustered QPS (Recall@10):** 12,550 (1.000)
- **AlienDB IVF-SQ8 (`-O2`, nprobe=8)**
  - **Uniform Build (ms):** 284
  - **Uniform QPS (Recall@10):** **29,143** (0.502)
  - **Clustered Build (ms):** 284
  - **Clustered QPS (Recall@10):** 20,532
- **DuckDB 1.1.3 (exact scan)**
  - **Uniform Build (ms):** 5,531
  - **Uniform QPS (Recall@10):** 230-278 (1.000)
  - **Clustered Build (ms):** --
  - **Clustered QPS (Recall@10):** --

</details>

**100k x 128-d Multi-Core Scaling & Compressed Quantization (`10,000` HNSW / `1,000` quant queries, 8 pinned cores):**
- **1 core (Clustered):** build **7.76-8.10 s** (vs `hnswlib` `9.24 s`), QPS **14,585-14,884** (vs `11,695`).
- **1 core (Uniform):** build **18.7-20.8 s** (vs `hnswlib` `23.9 s`), QPS **9,725-10,347** (vs `7,878`).
- **4 cores:** Clustered **55,186 QPS** `vec-shared-pool` / **54,794** `--acr` (vs `hnswlib` `42,485`); Uniform **37,189 QPS** / **34,104** `--acr` (vs `30,282`).
- **8 cores (`vec-shared-pool`, `67.6 MB` RAM, `0.7 ms` start):** Clustered **111,499 QPS** (**+33.5%** vs `hnswlib` `83,520`) and Uniform **76,128 QPS** (**+22.8%** vs `62,035`); `--acr` replicated pool hits **66,715** Clustered / **48,888** Uniform.
- **1M x 128-d (`bench/db/bench_vector_1m.aln` vs `bench/db/bench_vector_1m_oss.cpp`, `taskset -c 0-7`):**
  - `CompactSq8` (`nlist=64`, `nprobe=3`, rerank 64): **1,860 ms** 1T build, **133.5 MiB** index RAM (`216-263 MiB` RSS), **202 QPS** (1T) / **951 QPS** (8T) at Recall@10 **0.9665**.
  - `CompactBq1`: **3,134 QPS** (1T) / **5,594 QPS** (8T) in **26.7 MiB** RAM.
  - C++ `hnswlib`: **36,016 ms** 8T build, **1,228.6 MiB** RSS, **6,464 / 22,859 QPS** at Recall@10 **0.6375** (`hnswlib` leads raw QPS; AlienDB leads build time, RAM, and recall).
- **100k x 128-d filtered HNSW (1T build `7,914 ms` vs `hnswlib` `10,419 ms`):**
  - 1% selectivity: adaptive exact SIMD pre-filter **29,789 QPS** (Recall@10 **1.0000**) vs `hnswlib` **451 QPS** (`0.9995`).
  - 5% selectivity: ACORN 2-hop **1,900 QPS** (`0.9405`) vs `hnswlib` **3,125 QPS** (`0.9995`; `hnswlib` leads at 5%).
- **100k x 128-d compressed quantization (`bench/db/bench_vector_quant.aln`, raw `f32` = `51.2 MB`):**
  - `Bq1Index` (`1.6 MB`, **32x smaller**): **25,082 QPS** raw / **8,965 QPS** (`nl=64, np=8, os=20`) + rerank.
  - `Pq8Index`: **0.9705** Recall@10 at `3.2 MB` (**16x smaller**) and **1.0000** Recall@10 at `6.4 MB` (**8x smaller**).

### Pure BM25 Full-Text Search, Hybrid RRF & Binary JSONB (`db.fts`, `db.jsonb`, 5-run median, pinned core)

**Headline results:**
- **FTS index build (20k docs):** **86.13 ms** (**1.51x** SQLite 3.46.1 FTS5 at `129.68 ms`).
- **1-term BM25 Top-10:** **312,379 QPS** (**55.0x** SQLite FTS5).
- **2-term AND BM25 Top-10:** **239,774 QPS** (**12.9x** SQLite FTS5).
- **3-term OR BM25 Top-10:** **36,121 QPS** (**21.2x** SQLite FTS5).
- **Hybrid HNSW + BM25 RRF:** **12,321 QPS** (`0.081 ms/q`).
- **JSONB GIN `@>`:** **39,534 QPS** (**162x** unindexed SQLite; for specialized path queries, see [JSONB Path-Expression Index](#jsonb-path-expression-index-jsonbexpridx-10k-docs-median-of-5) and [Opt-In JSONB Containment](#fast-kv-wal-relational-wal--opt-in-jsonb-containment)).

<details>
<summary>Full BM25 FTS, Hybrid RRF & JSONB breakdown (5-run median)</summary>

- **FTS Index Build (20k docs)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **86.13 ms**
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** 129.68 ms
  - **AlienQL speedup vs SQLite:** **1.51x**
- **1-term BM25 Top-10 (500q)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **1.60 ms (312,379 QPS)**
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** 88.00 ms (5,682 QPS)
  - **AlienQL speedup vs SQLite:** **55.0x**
- **2-term AND BM25 Top-10 (500q)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **2.09 ms (239,774 QPS)**
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** 26.85 ms (18,624 QPS)
  - **AlienQL speedup vs SQLite:** **12.9x**
- **3-term OR BM25 Top-10 (500q)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **13.84 ms (36,121 QPS)**
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** 292.94 ms (1,707 QPS)
  - **AlienQL speedup vs SQLite:** **21.2x**
- **JSONB GIN Build (10k docs)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **7.62 ms** (full GIN)
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** 9.26 ms (3-col expr idx; +5.76 ms load)
  - **AlienQL speedup vs SQLite:** **1.22x**
- **JSONB GIN `@>` (1,000q)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **25.29 ms (39,534 QPS)**
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** 4,105.48 ms unidx (244 QPS) / 7.57 ms 3-col expr idx
  - **AlienQL speedup vs SQLite:** **162x** vs unidx (expr idx wins **3.3x**)
- **Hybrid HNSW + BM25 RRF (10k x 128-d, 500q)**
  - **AlienDB (AlienQL) (`-O2`, `--caps none`):** **40.58 ms (12,321 QPS, 0.081 ms/q)**
  - **SQLite 3.46.1 FTS5 / JSON (`-O3`):** --
  - **AlienQL speedup vs SQLite:** --

</details>

### Larger-than-RAM Pager & Online Vacuum vs RocksDB, LMDB & SQLite3

All timings are in ms, on a shared x86-64 VM, from [`results_pager_w11.json`](../../bench/db/results/results_pager_w11.json):

- **Harnesses:**
  - 10M rows: `bench/db/bench_10m_pager.aln` vs `bench/db/bench_10m_oss.cpp`
  - 1M rows: `bench/db/bench_pager_alndb.aln` vs `bench/db/bench_pager_oss.cpp`
- **Sampling:** medians of 5 runs per engine, with AlienDB and OSS processes interleaved.
- **Host load:**
  - The timings below have no load reading of their own. The file reports a load of about 45 under an earlier campaign label.
  - Its `39.9` to `71.2` load range belongs to separate, earlier campaigns.
- **Checks:**
  - Every 10M Alien run verifies all four read checksums against closed forms and re-checks 1,000 reopened rows.
  - OSS checksums match identically.
- **Durability settings:**
  - RocksDB runs with `sync=false` WAL writes.
  - LMDB runs with `MDB_NOSYNC | MDB_NOMETASYNC`.
  - Checkpoints (`Flush` / `mdb_env_sync(force)`) are timed separately.

**10M rows, no-WAL inline `mmap` vs LMDB 0.9.33**

- **Leads on 5 of 7 medians:**
  - Load 10M: **2,791.6 ms** vs `4,526.1 ms` (**1.62x**)
  - Load + `fdatasync` checkpoint: **2,943.9 ms** vs `4,560.1 ms` (**1.55x**)
  - Get 1M: **1,379.6 ms** vs `1,714.3 ms`
  - Index Range: **21.9 ms** vs `28.9 ms`
  - VmHWM: **574 MiB** vs `646 MiB`
- **Active WIP losses:**
  - Index Eq: `178.8` vs `172.8 ms` (`3.4%` slower)
  - Scan: `34.2` vs `33.5 ms` (`2.1%` slower)
  - Checkpoint alone (outside the 7 medians): `156.5` vs `89.3 ms`

**10M rows, WAL-logged inline `mmap` vs LMDB 0.9.33**

- **Leads on all four reads and VmHWM:**
  - Get 1M: **1,390.2 ms** vs `1,714.3 ms`
  - Index Eq: **156.6 ms** vs `172.8 ms`
  - Index Range: **21.9 ms** vs `28.9 ms`
  - Scan: **31.6 ms** vs `33.5 ms`
  - VmHWM: **594 MiB** vs `646 MiB`
- **Active WIP losses:**
  - Load: `4,530.1` vs `4,526.1 ms`
  - Load + ckpt: `4,629.5` vs `4,560.1 ms`
- **No single mode sweeps LMDB:** the results file's all-win LMDB verdict holds only when the better mode is taken per metric.

**10M rows, WAL-logged 16 MiB pool vs RocksDB 9.7.3**

- **Load 10M:**
  - Pool: **5,196.8 ms** vs `14,568.8 ms` (**2.80x**)
  - WAL-logged inline `mmap`: **4,530.1 ms** vs `14,568.8 ms` (**3.22x**)
- **Get 1M:**
  - Pool: **12,815.3 ms** vs `15,455.2 ms`
  - WAL-logged inline `mmap`: **1,390.2 ms** vs `15,455.2 ms`
- **Index Eq (pool):** **1,360.7 ms** vs `6,674.7 ms`
- **Index Range (pool):** **60.6 ms** vs `201.0 ms`
- **Scan (pool):** **56.7 ms** vs `226.0 ms`
- **VmHWM (loss):**
  - Pool: `158` vs `47 MiB`
  - WAL-logged inline `mmap`: `594` vs `47 MiB`

**1M scattered keys, 16 MiB pool**

- **Single-row load:**
  - AlienDB write-buffered: **1,062.4 ms**
  - AlienDB `mmap`: **1,052.0 ms**
  - RocksDB: `1,334.8 ms`
  - SQLite3: `2,917.6 ms`
  - LMDB: `3,328.8 ms`
- **1M gets:** `mmap` **542.0 ms** vs LMDB `1,098.4 ms`
- **200k random updates vs RocksDB (`309.3 ms`):**
  - `wb-single`: **308.0 ms**, a `0.4%` gap with overlapping runs
  - The other four Alien modes (Active WIP losses): `340.1-408.4 ms`

**Instruction counts, scaling and vacuum**

- **10M instruction profile** (from a separate, earlier load-only profile, not remeasured with the timings above):
  - No-WAL load: `26.82 G` user instructions
  - WAL-logged load: `30.23 G` user instructions
- **Clustered single puts (`pager_gap`):** 1M puts across 64 interleaved ascending streams drop from `7.39 G` to `6.68 G` user instructions (**9.6%**).
- **Larger-than-pool scaling (`--run scale`, 16 MiB pool; these figures are not in the results file):**
  - **2M rows (`2.2x` pool):**
    - Load: `5.63 s` (`355k puts/s`)
    - Get: `1.87 s` (`535k gets/s`)
    - Scan: `32.1 ms`
    - Update: `947 ms`
  - **5M rows (`5.5x` pool, `22,606` pages, `fd 3->3, err=0`):**
    - 1M gets: `2.58 s`
    - Scan: `44.8 ms`
- **Online vacuum (`db.pager_vacuum`):** a 50,000-row inline table with 80% of its rows deleted compacts from `2,478,080 B` to **`528,384 B`** (**78.7%** smaller, **4.69x**) with full row, index, and scan parity (`tests/db/storage/w14_pager_vacuum_test.aln`).

<details>
<summary>Full 10M-row and 1M-row pager benchmark breakdown (ms)</summary>

**10M rows, 16 MiB pool, interleaved sweep (median of 5, [`results_pager_w11.json`](../../bench/db/results/results_pager_w11.json)):**

- **AlienDB inline mmap, no-WAL bulk ingest**
  - **Load:** **2,791.6**
  - **Load + ckpt:** **2,943.9**
  - **Get 1M:** **1,379.6**
  - **Index Eq 100k:** 178.8
  - **Index Range 10k x 25:** **21.9**
  - **Scan 10k x 100:** 34.2
  - **VmHWM:** **574 MiB**
- **AlienDB inline mmap, WAL-logged**
  - **Load:** 4,530.1
  - **Load + ckpt:** 4,629.5
  - **Get 1M:** 1,390.2
  - **Index Eq 100k:** **156.6**
  - **Index Range 10k x 25:** 21.9
  - **Scan 10k x 100:** **31.6**
  - **VmHWM:** 594 MiB
- **AlienDB pool + covering, heap layout, WAL-logged**
  - **Load:** **5,196.8**
  - **Load + ckpt:** **5,339.1**
  - **Get 1M:** **12,815.3**
  - **Index Eq 100k:** **1,360.7**
  - **Index Range 10k x 25:** **60.6**
  - **Scan 10k x 100:** **56.7**
  - **VmHWM:** 158 MiB
- **LMDB 0.9.33 (`MDB_NOSYNC`, whole-file mmap)**
  - **Load:** 4,526.1
  - **Load + ckpt:** 4,560.1
  - **Get 1M:** 1,714.3
  - **Index Eq 100k:** 172.8
  - **Index Range 10k x 25:** 28.9
  - **Scan 10k x 100:** 33.5
  - **VmHWM:** 646 MiB
- **RocksDB 9.7.3 (`sync=false` WAL)**
  - **Load:** 14,568.8
  - **Load + ckpt:** 14,661.8
  - **Get 1M:** 15,455.2
  - **Index Eq 100k:** 6,674.7
  - **Index Range 10k x 25:** 201.0
  - **Scan 10k x 100:** 226.0
  - **VmHWM:** **47 MiB**

**1M scattered keys, 16 MiB pool (median of 5 interleaved rounds, [`results_pager_w11.json`](../../bench/db/results/results_pager_w11.json)):**

- **AlienDB write-buffered single-row (`pager-open-wb`)**
  - **Load 1M:** **1,062.4**
  - **Point Get 1M:** 640.2
  - **Range Scan 10k x 100:** 21.6
  - **Random Update 200k:** **308.0**
- **AlienDB write-buffered batch**
  - **Load 1M:** 1,307.5
  - **Point Get 1M:** 940.5
  - **Range Scan 10k x 100:** 18.8
  - **Random Update 200k:** 408.4
- **AlienDB batch (`pager-put-batch` / `pager-update-batch`)**
  - **Load 1M:** 1,223.7
  - **Point Get 1M:** 626.9
  - **Range Scan 10k x 100:** **15.9**
  - **Random Update 200k:** 340.1
- **AlienDB single-row, unbuffered**
  - **Load 1M:** 1,712.4
  - **Point Get 1M:** 685.9
  - **Range Scan 10k x 100:** 19.2
  - **Random Update 200k:** 378.0
- **AlienDB opt-in mmap**
  - **Load 1M:** **1,052.0**
  - **Point Get 1M:** **542.0**
  - **Range Scan 10k x 100:** 16.9
  - **Random Update 200k:** 369.4
- **RocksDB 9.7.3**
  - **Load 1M:** 1,334.8
  - **Point Get 1M:** 5,629.4
  - **Range Scan 10k x 100:** 276.0
  - **Random Update 200k:** 309.3
- **LMDB 0.9.33**
  - **Load 1M:** 3,328.8
  - **Point Get 1M:** 1,098.4
  - **Range Scan 10k x 100:** 34.1
  - **Random Update 200k:** 1,906.4
- **SQLite3 (system library, WAL)**
  - **Load 1M:** 2,917.6
  - **Point Get 1M:** 2,058.2
  - **Range Scan 10k x 100:** 99.2
  - **Random Update 200k:** 2,306.3

</details>

Tradeoffs: no-WAL bulk ingest is durable only at checkpoints (matching LMDB `MDB_NOSYNC`); mmap modes use `574-594 MiB` VmHWM vs `158 MiB` for the pool and `47 MiB` for RocksDB; and heap-layout pool reads take `12,815 ms` on 10M point gets (still beating RocksDB `15,455 ms`).

### JSONB Path-Expression Index (`JsonbExprIdx`, 10k Docs, Median of 5)

Measured with `bench/db/bench_jsonb_expr.aln` vs `bench/db/bench_jsonb_expr_sqlite.c` (SQLite 3.54.1 expression index), every result verified against an independent full scan:

- **Equality:** **317 ns** vs SQLite 3.54.1 `705 ns` (**2.22x** faster).
- **10-key Range:** **1,074 ns** vs SQLite 3.54.1 `1,799 ns` (**1.68x** faster).

<details>
<summary>Full JSONB path-expression index breakdown</summary>

- **Equality**
  - **AlienDB (AlienQL):** **317 ns**
  - **SQLite 3.54.1:** 705 ns
  - **AlienQL speedup:** **2.22x**
- **10-key Range**
  - **AlienDB (AlienQL):** **1,074 ns**
  - **SQLite 3.54.1:** 1,799 ns
  - **AlienQL speedup:** **1.68x**

</details>

### `ALNR` v1 RPC vs PostgreSQL 17.2 (TPCB, 1-RTT & 6-RTT)

Measured with `bench/db/bench_alnr_srv.aln` + `bench/db/bench_alnr_vs_pg17.aln` ([`results_alnr_vs_pg17.json`](../../bench/db/results/results_alnr_vs_pg17.json)):
- **Workload & verification:** pgbench-style transaction (account, teller, branch updates + history insert) over loopback TCP on `100,000` accounts (`1,000` txns/client, x86-64, `btrfs`, 4 `ALNR` workers), verifying row counts and balance sums after every trial in rotating arm order.
- **Three arms & durability modes:** AlienDB `ALNR` v1 (1-RTT binary RPC), PostgreSQL 17.2 1-RTT PL/pgSQL, and PostgreSQL 17.2 6-RTT `pgbench` SQL. `fsync` compares `fdatasync` per group vs `synchronous_commit=on`; `async` compares OS append + periodic `fdatasync` vs `synchronous_commit=off` (median TPS of 3 trials, 72 verified trials + 12 extra-arm trials).

**Headline results:**
- **`fsync` 1 client:** **2,033 TPS** (**1.33x** PL/pgSQL, **1.69x** SQL).
- **`fsync` 8 clients:** **9,924 TPS** (**1.38x** PL/pgSQL, **1.52x** SQL).
- **`fsync` 16 clients:** **14,323 TPS** (**1.59x** PL/pgSQL, **1.71x** SQL).
- **`async` 1 client:** **27,070 TPS** (**1.90x** PL/pgSQL, **5.85x** SQL).
- **`async` 8 clients:** **76,302 TPS** (**1.21x** PL/pgSQL, **3.15x** SQL).
- **`async` 16 clients:** **84,579 TPS** (**1.08x** PL/pgSQL, **1.85x** SQL).

<details>
<summary>Full ALNR v1 vs PostgreSQL 17.2 breakdown (72 verified trials)</summary>

- **`fsync`, 1 client**
  - **`ALNR` v1 TPS (ms):** **2,033.2** (0.492)
  - **PG 17.2 PL/pgSQL TPS (ms):** 1,533.7 (0.652)
  - **PG 17.2 SQL TPS (ms):** 1,200.5 (0.833)
  - **`ALNR` vs PL/pgSQL:** **1.33x**
  - **`ALNR` vs SQL:** **1.69x**
- **`fsync`, 4 clients**
  - **`ALNR` v1 TPS (ms):** **6,505.4** (0.610)
  - **PG 17.2 PL/pgSQL TPS (ms):** 3,450.7 (1.159)
  - **PG 17.2 SQL TPS (ms):** 3,446.6 (1.161)
  - **`ALNR` vs PL/pgSQL:** **1.89x**
  - **`ALNR` vs SQL:** **1.89x**
- **`fsync`, 8 clients**
  - **`ALNR` v1 TPS (ms):** **9,924.0** (0.774)
  - **PG 17.2 PL/pgSQL TPS (ms):** 7,213.3 (1.109)
  - **PG 17.2 SQL TPS (ms):** 6,515.7 (1.228)
  - **`ALNR` vs PL/pgSQL:** **1.38x**
  - **`ALNR` vs SQL:** **1.52x**
- **`fsync`, 16 clients**
  - **`ALNR` v1 TPS (ms):** **14,322.9** (1.099)
  - **PG 17.2 PL/pgSQL TPS (ms):** 8,992.3 (1.779)
  - **PG 17.2 SQL TPS (ms):** 8,358.4 (1.914)
  - **`ALNR` vs PL/pgSQL:** **1.59x**
  - **`ALNR` vs SQL:** **1.71x**
- **`async`, 1 client**
  - **`ALNR` v1 TPS (ms):** **27,069.9** (0.037)
  - **PG 17.2 PL/pgSQL TPS (ms):** 14,250.1 (0.070)
  - **PG 17.2 SQL TPS (ms):** 4,625.1 (0.216)
  - **`ALNR` vs PL/pgSQL:** **1.90x**
  - **`ALNR` vs SQL:** **5.85x**
- **`async`, 4 clients**
  - **`ALNR` v1 TPS (ms):** **53,253.8** (0.073)
  - **PG 17.2 PL/pgSQL TPS (ms):** 37,492.9 (0.107)
  - **PG 17.2 SQL TPS (ms):** 15,354.1 (0.261)
  - **`ALNR` vs PL/pgSQL:** **1.42x**
  - **`ALNR` vs SQL:** **3.47x**
- **`async`, 8 clients**
  - **`ALNR` v1 TPS (ms):** **76,302.1** (0.102)
  - **PG 17.2 PL/pgSQL TPS (ms):** 63,136.3 (0.127)
  - **PG 17.2 SQL TPS (ms):** 24,231.7 (0.330)
  - **`ALNR` vs PL/pgSQL:** **1.21x**
  - **`ALNR` vs SQL:** **3.15x**
- **`async`, 16 clients**
  - **`ALNR` v1 TPS (ms):** **84,579.2** (0.183)
  - **PG 17.2 PL/pgSQL TPS (ms):** 78,129.2 (0.205)
  - **PG 17.2 SQL TPS (ms):** 45,686.6 (0.350)
  - **`ALNR` vs PL/pgSQL:** **1.08x**
  - **`ALNR` vs SQL:** **1.85x**

</details>

**Extra arms (reported separately, no PostgreSQL counterpart):**
- **`OP_PIPELINE`** (8 clients, 16 transactions per exchange, persistent TCP): **25,111.7 TPS** with `fsync` (`5.030 ms` per exchange) and **96,606.7 TPS** `async` (`1.250 ms`).
- **Fresh-handshake mTLS** (1 client, full TCP + TLS 1.3 + PSK handshake per exchange): `466.9 TPS` with `fsync` (`2.141 ms`) and `666.4 TPS` `async` (`1.500 ms`); see the keep-alive mTLS pool benchmarks below.

`ALNR` latency is the mean client RPC duration from in-memory timings; `pgbench` latency is its summary average, so latency columns are indicative rather than percentiles.

### Edge WebAssembly (`wasm32`) vs `sql.js` & `ADBW` v3 Wasm WAL

The published numbers were measured with the former JavaScript drivers of [`bench_wasm_vs_sqljs.aln`](../../bench/db/bench_wasm_vs_sqljs.aln) ([`results_edge_w10.json`](../../bench/db/results/results_edge_w10.json)) and [`bench_wasm_wal_vs_sqljs.aln`](../../bench/db/bench_wasm_wal_vs_sqljs.aln) ([`results_wasm_wal_w14.json`](../../bench/db/results/results_wasm_wal_w14.json)) against `sql.js` 1.17.0 on Node 24.19.0 and Bun 1.3.11 (nine samples per arm, three for HNSW, four-core affinity, checksums verified outside the timer).

The recorded FTS checksum `13380` comes from an earlier tie order; today's is `912`. Each query has 123 to 999 documents
tied for the top BM25 score. Ties now go to the lowest document ID, and relevance did not change.

The drivers are now Alien programs that compute the expected answers, check the results, take the medians and write the
reports. They refuse a run with missing samples, wrong answers, negative times or a median time of zero. A JavaScript
worker next to each one holds the timed loops, cold starts and zlib sizes: both databases must pay the same costs in one
engine process.

The timed workloads are unchanged. Between the timers, the checksums, buffer frees and read-backs keep their old order, but
some bookkeeping moved: the workers now keep every answer until the end, and Alien takes the medians after the last timer.
The first program also checks its answers only then. Equal timed code does not guarantee equal times. In alternating runs of
old and new (16 pairs per engine for the first program, 30 for the second, medians of the paired ratios), every `sql.js`
time stays within 3% on Node 24.19.0 and Bun 1.3.11. AlienDB times stay within 6% on Node, with no significant
difference. On Bun, five AlienDB times are 2% to 7% slower than before, most of all the single-row build (6%) and the
reactive ticks (7%).

To run them from the repository root, with `sql.js` installed in `$NODE_PATH`:

```bash
R="build/alien-run --lib-dir lib --lib-dir bench/playground"
$R bench/db/bench_wasm_vs_sqljs.aln --gc-size 16777216 --json edge.json
$R bench/db/bench_wasm_wal_vs_sqljs.aln --engine bun --json wal.json
```

`--engine` takes `node` (the default), `bun` or a path. On Node 22 the `checkpoint_codec` time of `sql.js` switches
between about 0.8 and 1.8 ms from run to run, depending on when V8 collects garbage. Use the pinned Node 24.

**Query & ingest sweep (`16 MiB` Wasm nursery, `alien_gc_size_bytes = 16777216`):**
- **Packed 10k build:** lite **9.40 ms** (`13.40 ms` full) vs `sql.js` `11.41 ms` on Node (**1.21x** lite); lite **8.54 ms** (`10.48 ms` full) vs `13.75 ms` on Bun (**1.61x** lite / **1.31x** full).
- **10k per-row host calls (`embed_wasm_host_rows`):** **11.71 ms** vs `16.25 ms` on Node (**1.39x**); **9.13 ms** vs `18.66 ms` on Bun (**2.04x**).
- **50k PK lookups (in-Wasm batch):** **11.30 ms** vs `595.20 ms` on Node (**52.7x**; **149.0x** at 4 MiB stock nursery); **8.42 ms** vs `868.75 ms` on Bun (**103.2x**).
- **10k secondary lookups (in-Wasm batch):** **16.07 ms** vs `127.33 ms` on Node (**7.92x**); **20.14 ms** vs `195.72 ms` on Bun (**9.72x**).
- **50x `SUM` aggregate (`sum_ge`):** **1.23 ms** vs `34.11 ms` on Node (**27.7x**; `29.5x` at 4 MiB); **1.12 ms** vs `34.48 ms` on Bun (**30.7x**; `29.6x` at 4 MiB).
- **Peak linear memory (`sum_ge(50000)`):** **193 pages (`12.1 MiB`)** solo vs `2,395 pages` (`149.7 MiB`) prior (**-137.6 MiB**), staying `<= 1,010 / 1,024` pages across 20x repeated `build_10k_single` + 20x `sum_ge(50000)`.
- **Stock 4 MiB nursery:** **149.0x** (Node) / **59.3x** (Bun) PK lookups, **29.5x** / **29.6x** `SUM`, **6.75x** / **11.92x** secondary lookups; packed 10k build is `14.44` full / `11.43` lite vs `11.01 ms` on Node, and **17.57** full / **11.75** lite vs `19.99 ms` on Bun (**1.14x** / **1.70x**).
- **Cold start (Node):** **2.58 ms** (lite) / **3.00 ms** (full) vs `13.09 ms` `sql.js` (**4.37x** full).
- **Multimodal in-Wasm (Node / Bun):** HNSW 1k x 64-d (`99.4%` Recall@10, `0.52 / 16.47 ms` for 50 queries), BM25 2k docs (`4.29 / 5.07 ms` for 200 queries), and 10k reactive ticks (`9.90 / 9.61 ms`).

**`ADBW` v3 Wasm WAL persistence vs `sql.js` `db.export()` (10,000 base rows, `16 MiB` nursery):**
- **100-row commit persistence:** **4.238 ms** vs `14.306 ms` on Node (**3.38x**) and **1.836 ms** vs `6.530 ms` on Bun (**3.56x**), writing `6,228 B` vs `278,528 B` (**44.7x** less write amplification).
- **1,000-row commit persistence:** **4.704 ms** vs `9.016 ms` on Node (**1.92x**) and **4.059 ms** vs `8.386 ms` on Bun (**2.07x**), writing `62,028 B` vs `303,104 B`.
- **Cold checkpoint reload (`ADBW` v3 vs v2):** **8.326 ms** vs `97.850 ms` on Node (**11.7x**); **12.239 ms** vs `121.127 ms` on Bun (**9.9x**).
- **Full reload (1,000 commits + query + torn tail):** **24.476 ms** vs `116.243 ms` on Node (**4.75x**); **26.231 ms** vs `129.267 ms` on Bun (**4.93x**).
- **Checkpoint publish & codec:** **12.874 ms** (Node, `4.886 ms` single-buffer codec) / **15.529 ms** (Bun, `6.713 ms` codec), checkpoint size `440,064 B` (down from `682,044 B` in v2).

<details>
<summary>Full Edge WebAssembly & ADBW v3 Wasm WAL breakdown (median of 9, ms)</summary>

**`ADBW` v2 vs v3 vs `sql.js` (16 MiB nursery):**

- **Persist 100-row commit**
  - **Node v2:** 0.687
  - **Node v3:** **4.238**
  - **`sql.js` Node:** 14.306
  - **Bun v2:** 0.853
  - **Bun v3:** **1.836**
  - **`sql.js` Bun:** 6.530
- **Persist 1,000-row commit**
  - **Node v2:** 2.182
  - **Node v3:** **4.704**
  - **`sql.js` Node:** 9.016
  - **Bun v2:** 2.481
  - **Bun v3:** **4.059**
  - **`sql.js` Bun:** 8.386
- **Cold checkpoint reload**
  - **Node v2:** 97.850
  - **Node v3:** 8.326
  - **`sql.js` Node:** **0.344**
  - **Bun v2:** 121.127
  - **Bun v3:** 12.239
  - **`sql.js` Bun:** **0.433**
- **Reload 1,000 commits + query + torn tail**
  - **Node v2:** 116.243
  - **Node v3:** 24.476
  - **`sql.js` Node:** **2.141**
  - **Bun v2:** 129.267
  - **Bun v3:** 26.231
  - **`sql.js` Bun:** **2.265**
- **Checkpoint publish (new generation)**
  - **Node v2:** 28.262
  - **Node v3:** 12.874 (`4.886` codec)
  - **`sql.js` Node:** **8.351**
  - **Bun v2:** 29.298
  - **Bun v3:** 15.529 (`6.713` codec)
  - **`sql.js` Bun:** **8.421**

**`wasm32` vs `sql.js` sweep:**

- **Packed 10k build (16 MiB nursery)**
  - **AlienDB Node:** **9.399** lite (`13.403` full)
  - **`sql.js` Node:** 11.408
  - **AlienDB Bun:** **8.544** lite (`10.480` full)
  - **`sql.js` Bun:** 13.752
- **10k per-row host calls (staged, 16 MiB)**
  - **AlienDB Node:** **11.714**
  - **`sql.js` Node:** 16.247
  - **AlienDB Bun:** **9.132**
  - **`sql.js` Bun:** 18.662
- **50k PK lookups, in-Wasm batch (16 MiB)**
  - **AlienDB Node:** **11.303**
  - **`sql.js` Node:** 595.203
  - **AlienDB Bun:** **8.420**
  - **`sql.js` Bun:** 868.751
- **10k secondary lookups, in-Wasm batch (16 MiB)**
  - **AlienDB Node:** **16.067**
  - **`sql.js` Node:** 127.329
  - **AlienDB Bun:** **20.141**
  - **`sql.js` Bun:** 195.720
- **50x `SUM` aggregate, in-Wasm batch (16 MiB)**
  - **AlienDB Node:** **1.231**
  - **`sql.js` Node:** 34.111
  - **AlienDB Bun:** **1.123**
  - **`sql.js` Bun:** 34.480
- **Packed 10k build (4 MiB stock nursery)**
  - **AlienDB Node:** 11.431 lite (`14.439` full)
  - **`sql.js` Node:** **11.010**
  - **AlienDB Bun:** **11.749** lite (`17.574` full)
  - **`sql.js` Bun:** 19.991
- **10k per-row host calls (stock)**
  - **AlienDB Node:** 16.465
  - **`sql.js` Node:** **13.890**
  - **AlienDB Bun:** 19.908
  - **`sql.js` Bun:** **18.354**
- **50k PK lookups (stock)**
  - **AlienDB Node:** **3.957**
  - **`sql.js` Node:** 589.590
  - **AlienDB Bun:** **15.325**
  - **`sql.js` Bun:** 909.193
- **5k secondary lookups (stock)**
  - **AlienDB Node:** **19.670**
  - **`sql.js` Node:** 59.231
  - **AlienDB Bun:** **19.181**
  - **`sql.js` Bun:** 92.604
- **50k-row aggregate (stock)**
  - **AlienDB Node:** **0.121**
  - **`sql.js` Node:** 3.545
  - **AlienDB Bun:** **0.111**
  - **`sql.js` Bun:** 3.458

</details>

Comparability notes: AlienDB batches lookups inside one Wasm call (whereas `sql.js` crosses JS once per lookup; adding the measured crossing cost still leaves AlienDB at `17.33 ms` vs `595.20 ms` on Node), and the aggregate row reports marginal per-scan cost.

Opening a pre-paged `sql.js` image remains faster than `ADBW` v3 reload (`0.344` vs `8.326 ms` cold; `2.141` vs `24.476 ms` full reload + query) and checkpoint publish (`8.351` vs `12.874 ms`), and the persistence harness proxies through POSIX files rather than OPFS/IndexedDB.

### Native x86-64 & AArch64 Static ELF Embedding

Measured with `bench/db/bench_mobile_w10.aln` compiling the same AQL module as a static ELF:
- **x86-64 native highlights (`1.59 MB` static ELF):**
  - 50k PK: **5.635 ms** (vs `67.330 ms` SQLite3/CPython).
  - 10k secondary index: **10.553 ms**; 50x `SUM >=`: **0.910 ms**.
  - Durable pager (10k load / 50k get): **3.014 ms** / **3.822 ms**.
- **AArch64 portability:** passes under `qemu-aarch64` 11.0.3 (`1.17 MB` static ELF) with identical checksums and `99.40%` HNSW Recall@10.

<details>
<summary>Full native x86-64 & AArch64 static ELF benchmark breakdown (ms)</summary>

- **Build 10k rows**
  - **x86-64 Linux (median of 5):** 21.307
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 200.517
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** **8.700**
- **50k PK lookups**
  - **x86-64 Linux (median of 5):** **5.635**
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 27.730
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** 67.330
- **10k secondary lookups**
  - **x86-64 Linux (median of 5):** **10.553**
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 69.458
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** 22.153
- **50x columnar `SUM >=`**
  - **x86-64 Linux (median of 5):** **0.910**
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 16.091
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** 16.831
- **Reactive 10k ticks**
  - **x86-64 Linux (median of 5):** 1.448
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 17.649
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** --
- **HNSW 1k x 64-d build / 50 queries (Recall@10 99.40%)**
  - **x86-64 Linux (median of 5):** 25.323 / 1.024
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 642.139 / 20.100
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** --
- **BM25 2k docs build / 200 queries**
  - **x86-64 Linux (median of 5):** 0.829 / 1.608
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 8.451 / 26.349
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** --
- **Durable pager load 10k / get 50k**
  - **x86-64 Linux (median of 5):** 3.014 / 3.822
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 29.056 / 86.136
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** 7.533 / 103.690 (WAL)
- **Static ELF size**
  - **x86-64 Linux (median of 5):** 1,588,960 B
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 (median of 3):** 1,174,816 B
  - **SQLite3 3.34.1 via CPython, x86-64 (reference):** --

</details>

The AArch64 column runs under user-mode emulation (showing portability rather than hardware speed). The SQLite3 reference includes per-lookup CPython overhead on point queries and builds the 10k-row table faster.

### Lite Profile Binary Sizes

Measured with `bench/db/bench_lite_sizes_w12.aln` ([`results_lite_sizes_w12.json`](../../bench/db/results/results_lite_sizes_w12.json), deterministic `gzip -9 -n`):

- **`wasm32` (`--caps none --strict-types -O2 --lib --wasm-strip --wasm-compact --wasm-no-eh --wasm-min-pages 16`):** `embed_lite_wasm` **32.6 KiB** (`33,387 B` gzip / `84,732 B` raw, `16`-page `1.0 MiB` startup), **60.38%** smaller than `embed_wasm` (`82.3 KiB` gz / `219,118 B` raw) and **10.08x** smaller than `sql.js` (`328.5 KiB`).
- **C-ABI objects (`--strict-types -O2 --lib`):** `embed_lite_c` **177.5 KiB** arm64 Darwin, **181.5 KiB** AArch64 Linux, and **193.1 KiB** x86-64 Linux (comparable to `embed_wasm` on native targets where the store and runtime dominate).
- **Standalone ELF (`--caps none --strict-types -O2`):** `aql` core **319.2 KiB** vs `aql_multi` `588.3 KiB` on x86-64 (**45.74%** smaller) and **253.1 KiB** vs `459.4 KiB` on AArch64 Linux (**44.90%** smaller).

### Fast KV WAL, Relational WAL & Opt-In JSONB Containment

For dense integer workloads, call `wal-fast-create` or `wal-fast-open`, claim `wal-fast-state` once, and thread the returned `!u8-vec` through puts and flushes (single owner; keys in `[0, capacity)`, three signed fixnum values).

Creation stages the synced header under `fast.adbw.tmp` before atomic rename, checkpoints return a fresh generation, and `wal-fast-close` / `wal-fast-abort` release the lock.

- **[WAL benchmark](../../bench/db/results/results_wal_w11.json):** 5 interleaved samples of 2,000 updates over 2,000 prefilled keys, verifying every fast KV and LevelDB value after reopen. Profile the relational path with `bench/db/bench_wal_w11.aln --profile-json --run profile-relational`.
- **[JSONB GIN benchmark](../../bench/db/results/results_jsonb_w12.json):** 5 samples of 10,000 prepared JSONB probes over 10,000 documents vs SQLite 3.54.1 (expression index + `json_tree`, with a predicate-specific covering index reported separately), checking exact IDs including the array correlation decoy.

**Headline results:**
- **`wal_fast` `FastUnbuffered` (`SIGKILL`-safe):** **1.847 ms** vs LevelDB 1.23 `sync=false` `2.612 ms` (**1.41x**).
- **`wal_fast` `FastSync` (power-loss durable):** **5,242.6 ms** vs LevelDB 1.23 `sync=true` `5,729.8 ms` (**1.09x**).
- **`wal_fast` `FastBuffered` (32 KiB userspace buffer):** **0.295 ms** (**8.85x** faster than LevelDB `sync=false`; weaker crash guarantee than `sync=false`).
- **Relational `WalWriter`:** **5,401.6 ms** `fdatasync` (beats LevelDB `5,729.8 ms`); `4.771 ms` unbuffered; `2.641 ms` buffered.
- **`jsonb_gin` nested `@>`:** **595 ns** vs SQLite 3.54.1 `616 ns` (covering expression index, **1.04x**) and `2,106 ns` (`json_tree`, **3.54x**).
- **`jsonb_gin` array `@>`:** **1,172 ns** vs SQLite 3.54.1 `4,150 ns` (**3.54x**).
- **`jsonb_gin` covering tuple `(city, role, active)`:** **465 ns** (`48 ns` with prepared key) vs SQLite 3.54.1 `616 ns` (**1.32x**).

<details>
<summary>Full WAL and JSONB GIN benchmark breakdown (median of 5)</summary>

**2,000 commits, ms ([`results_wal_w11.json`](../../bench/db/results/results_wal_w11.json)):**

- **`wal_fast` `FastUnbuffered` (`SIGKILL`)**
  - **AlienDB:** **1.847**
  - **LevelDB 1.23:** 2.612 (`sync=false`)
- **`wal_fast` `FastSync` (power loss)**
  - **AlienDB:** **5,242.569**
  - **LevelDB 1.23:** 5,729.794 (`sync=true`)
- **`wal_fast` `FastBuffered` 32 KiB (up to 32 KiB loss on `SIGKILL`)**
  - **AlienDB:** **0.295**
  - **LevelDB 1.23:** --
- **Relational `WalWriter` unbuffered (`SIGKILL`)**
  - **AlienDB:** 4.771
  - **LevelDB 1.23:** **2.612** (`sync=false`)
- **Relational `WalWriter` buffered 32 KiB**
  - **AlienDB:** 2.641
  - **LevelDB 1.23:** --
- **Relational `WalWriter` `fdatasync` (power loss)**
  - **AlienDB:** **5,401.626**
  - **LevelDB 1.23:** 5,729.794 (`sync=true`)
- **`db.storage` unbuffered reference (`SIGKILL`)**
  - **AlienDB:** 3.435
  - **LevelDB 1.23:** **2.561** (`sync=false`)

**10,000 probes over 10,000 documents, ns per probe ([`results_jsonb_w12.json`](../../bench/db/results/results_jsonb_w12.json)):**

- **Nested `@>`**
  - **AlienDB `jsonb_gin`:** **595**
  - **SQLite 3.54.1:** 2,106 (index + `json_tree`) / 616 (covering index for this exact predicate)
- **Array `@>`**
  - **AlienDB `jsonb_gin`:** **1,172**
  - **SQLite 3.54.1:** 4,150 (index + `json_tree`)
- **Covering tuple `(city, role, active)`**
  - **AlienDB `jsonb_gin`:** **465** (`48` prepared key)
  - **SQLite 3.54.1:** 616 (covering expression index)

</details>

### Multi-Process Distributed `ALNR` Scaling & Keep-Alive mTLS Pool

Measured with `bench/db/bench_dist_alnr_scale.aln` ([`results_dist_alnr_w11.json`](../../bench/db/results/results_dist_alnr_w11.json), median of 5 runs) and the mTLS pool benchmark ([`results_mtls_pool_w12.json`](../../bench/db/results_mtls_pool_w12.json), median of 3 runs) on a 192-CPU Linux host.

Each distributed run drives 16 point clients x 500 ops (50% `PUT`, 50% `GET`), 16 transfer clients x 80 cross-shard 2PC transfers over 256 accounts, and 8 search clients x 16 RRF hybrid top-10 queries over 400 documents.

Every run verifies exact `SUM`/`COUNT`, zero in-doubt intents, and single-node oracle parity. Shard nodes run 2 ACR scheduler workers with `chattr +C` on `btrfs` where supported and 1 ms coalesced secondary `COMMIT` batching on the `fsync` tier.

**Headline results:**
- **`async` point operations:** **113,941 ops/s** (1x1), **149,061 ops/s** (2x1), **244,666 ops/s** (4x1), and **262,938 ops/s** (8x1).
- **`async` 2PC transfers:** **56,814** (1x1) up to **85,960** committed/s (8x1).
- **`fsync` point & 2PC:** **45,638 ops/s** / **21,107** 2PC/s on 1x1; **34,036 ops/s** / **6,330** 2PC/s on 8x1.
- **2x3 replicated quorum cluster (`fsync`, 6 processes):** **11,202** point ops/s, **4,604** 2PC/s, and **6,307** hybrid queries/s (quiet-window baseline at `loadavg=30.82`; a post-hardening verification run with 2PC payload digest and durable primary epoch fencing active on a busy host at `loadavg=63.17` passed `9/9` checksum-verified configs at `215.8k` 8x1 async point / `5,234` 8x1 `fsync` 2PC / `3,431` 2x3 quorum).
- **Keep-alive mTLS pool (`acr_alnr_client`, 100k accounts):**
  - `fsync`: **2,247** (1c), **4,264** (4c), and **9,018 TPS** (8c) vs `426.5 / 1,550.4 / 2,409.1 TPS` with fresh handshakes (**5.27x** at 1 client); **15,534 TPS** pipelined (8c x 16).
  - `async`: **19,521** (1c), **48,281** (4c), and **29,690 TPS** (8c); **32,995 TPS** pipelined.

<details>
<summary>Full distributed ALNR scaling & keep-alive mTLS pool breakdown</summary>

**Multi-process distributed `ALNR` (median of 5):**

- **1x1 (`fsync`)**
  - **Point ops/s:** **45,638.2**
  - **2PC committed/s:** **21,107.0**
  - **Hybrid queries/s:** 2,907.4
- **2x1 (`fsync`)**
  - **Point ops/s:** 43,863.8
  - **2PC committed/s:** 12,499.5
  - **Hybrid queries/s:** 6,710.5
- **4x1 (`fsync`)**
  - **Point ops/s:** 36,248.7
  - **2PC committed/s:** 8,438.9
  - **Hybrid queries/s:** **7,990.7**
- **8x1 (`fsync`)**
  - **Point ops/s:** 34,035.9
  - **2PC committed/s:** 6,329.8
  - **Hybrid queries/s:** 7,091.4
- **1x1 (`async`)**
  - **Point ops/s:** 113,940.5
  - **2PC committed/s:** 56,814.4
  - **Hybrid queries/s:** 3,281.5
- **2x1 (`async`)**
  - **Point ops/s:** 149,060.5
  - **2PC committed/s:** 47,278.5
  - **Hybrid queries/s:** 5,564.2
- **4x1 (`async`)**
  - **Point ops/s:** 244,665.5
  - **2PC committed/s:** 69,884.3
  - **Hybrid queries/s:** **8,229.1**
- **8x1 (`async`)**
  - **Point ops/s:** **262,938.4**
  - **2PC committed/s:** **85,959.7**
  - **Hybrid queries/s:** 6,432.6
- **2x3 quorum (`fsync`, 6 processes)**
  - **Point ops/s:** 11,202.3
  - **2PC committed/s:** 4,603.7
  - **Hybrid queries/s:** 6,307.4

**Keep-alive mTLS pool (TPS, median of 3; every transfer matched by a server history row):**

- **`fsync` plaintext TCP**
  - **1 client:** 2,421.3
  - **4 clients:** 6,169.8
  - **8 clients:** 10,586.1
- **`fsync` keep-alive mTLS**
  - **1 client:** 2,247.2
  - **4 clients:** 4,264.1
  - **8 clients:** 9,017.5
- **`fsync` fresh-handshake mTLS**
  - **1 client:** 426.5
  - **4 clients:** 1,550.4
  - **8 clients:** 2,409.1
- **`async` plaintext TCP**
  - **1 client:** 30,090.3
  - **4 clients:** 52,186.3
  - **8 clients:** 68,821.5
- **`async` keep-alive mTLS**
  - **1 client:** 19,521.2
  - **4 clients:** 48,281.1
  - **8 clients:** 29,689.8
- **`async` fresh-handshake mTLS**
  - **1 client:** 550.0
  - **4 clients:** 2,402.0
  - **8 clients:** 3,210.3

Pipelined (8 clients x 16 transfers per exchange): keep-alive mTLS **15,534.3** `fsync` / **32,994.6** `async`; plaintext `15,421.2` / `25,650.8`.

</details>

### Distributed AQL Pushdown, Joins, Secondary Indexes & Change Streams

Measured with `bench/db/bench_dist_aql_w13.aln` ([`results_dist_aql_w13.json`](../../bench/db/results/results_dist_aql_w13.json), 40,000 KV rows and 4,000 documents, 4 concurrent sessions, median of 3, every result matched against the single-node oracle):

- **Distributed AQL pushdown on 8 shards (vs 1 shard):**
  - **Filtered scan:** **779.9 q/s** (**10.93x**, p50 `4.6 ms`, p99 `9.0 ms`).
  - **`GROUP BY` partials:** **532.0 q/s** (**13.71x**, p50 `7.7 ms`, p99 `13.5 ms`).
  - **`ORDER BY val DESC LIMIT 10`:** **967.1 q/s** (**14.11x**, p50 `4.2 ms`, p99 `8.2 ms`).
  - **RRF over two rankings:** **550.3 q/s** (**16.42x**, p50 `8.2 ms`, p99 `14.1 ms`).
  - **4-shard keep-alive mTLS:** `400.8 / 209.9 / 296.8 / 217.7 q/s`.
- **Distributed joins & secondary-index scatter-gather on 8 shards (vs 1 shard):**
  - **Broadcast join (500-row dim):** **430 q/s** (`429.5`, **9.85x**).
  - **Co-partitioned KV x document aggregate:** **6,085 q/s** (`6,085.2`, **11.86x**).
  - **Co-partitioned row output:** **3,383 q/s** (`3,382.8`, **6.88x**).
  - **`SIDX` range (101 values):** **6,885 q/s** (`6,884.6`, **1.52x**).
  - **`SIDX` equality:** `23,896 q/s` (`0.33x` of 1-shard `72,306 q/s` because point lookups fan out to all shards).
- **Multi-shard change stream (4 shards, 4 writers):** `4,000/4,000` puts delivered exactly once (0 duplicates), **32,785 events/s**, publish-to-receive **p50 261 us**, p99 `14,010 us`.

<details>
<summary>Full distributed AQL pushdown, join & SIDX breakdown (median of 3)</summary>

**Distributed AQL pushdown (queries/s; p50 / p99 latency in ms for 1 and 8 shards):**

- **1 shard (`tcp`)**
  - **Filtered scan:** 71.3 (58.1 / 95.7)
  - **`GROUP BY` partials:** 38.8 (101.0 / 113.7)
  - **Top-10:** 68.5 (55.5 / 81.2)
  - **RRF (2 rankings):** 33.5 (117.6 / 156.4)
- **2 shards (`tcp`)**
  - **Filtered scan:** 96.0 (1.34x)
  - **`GROUP BY` partials:** 84.8 (2.18x)
  - **Top-10:** 112.4 (1.64x)
  - **RRF (2 rankings):** 48.3 (1.44x)
- **4 shards (`tcp`)**
  - **Filtered scan:** 469.4 (6.58x)
  - **`GROUP BY` partials:** 320.5 (8.26x)
  - **Top-10:** 704.8 (10.28x)
  - **RRF (2 rankings):** 291.9 (8.71x)
- **4 shards (keep-alive mTLS)**
  - **Filtered scan:** 400.8 (5.62x)
  - **`GROUP BY` partials:** 209.9 (5.40x)
  - **Top-10:** 296.8 (4.33x)
  - **RRF (2 rankings):** 217.7 (6.49x)
- **8 shards (`tcp`)**
  - **Filtered scan:** **779.9**, 10.93x (4.6 / 9.0)
  - **`GROUP BY` partials:** **532.0**, 13.71x (7.7 / 13.5)
  - **Top-10:** **967.1**, 14.11x (4.2 / 8.2)
  - **RRF (2 rankings):** **550.3**, 16.42x (8.2 / 14.1)

**Distributed joins and secondary-index lookups (QPS):**

- **1 shard**
  - **Broadcast join (500-row dim):** 43.6
  - **Co-partitioned agg:** 512.9
  - **Co-partitioned rows:** 491.0
  - **`SIDX` eq:** **72,306.1**
  - **`SIDX` range (101 values):** 4,517.1
- **2 shards**
  - **Broadcast join (500-row dim):** 109.4 (2.50x)
  - **Co-partitioned agg:** 1,820.8 (3.55x)
  - **Co-partitioned rows:** 1,363.2 (2.77x)
  - **`SIDX` eq:** 45,967.7 (0.63x)
  - **`SIDX` range (101 values):** 5,636.9 (1.24x)
- **4 shards**
  - **Broadcast join (500-row dim):** 215.4 (4.94x)
  - **Co-partitioned agg:** 2,733.9 (5.33x)
  - **Co-partitioned rows:** 2,006.1 (4.08x)
  - **`SIDX` eq:** 32,957.8 (0.45x)
  - **`SIDX` range (101 values):** 5,576.8 (1.23x)
- **8 shards**
  - **Broadcast join (500-row dim):** **429.5**, 9.85x
  - **Co-partitioned agg:** **6,085.2**, 11.86x
  - **Co-partitioned rows:** **3,382.8**, 6.88x
  - **`SIDX` eq:** 23,895.8, 0.33x
  - **`SIDX` range (101 values):** **6,884.6**, 1.52x

</details>

### Cost-Based Optimizer, Copy-on-Write Branching & Agent Memory

Both result files report measurements from [commit `03e147d8`](https://github.com/alienlang/alien/commit/03e147d884) (December 11, 2026), not the latest code. Where a baseline is shown, it is an alternative path on the same engine, not another database or an earlier release.

- **Cost-based optimizer** ([benchmark](../../bench/db/bench_opt_stream_branch.aln), [recorded timings](../../bench/db/results/results_opt_stream_w11.json)):
  - A prepared primary-key lookup took **104.3 ns** per query. Scanning 100,000 rows and applying the same filter took **35.72 ms**.
  - The optimized three-way join took **47.11 us** per query. A deliberately poor join order that builds a large intermediate result took **27.43 ms**.
- **Copy-on-write forks:** `branch-fork` shares the root rather than copying rows. The benchmark checks root identity on every fork. The timings are averages over 100,000 forks, not a scaling curve.
  - 100 rows: **82.04 ns** per fork.
  - 100,000 rows: **8.26 ns** per fork.
- **Agent memory** ([benchmark](../../bench/db/bench_aimem_htap.aln), [recorded run](../../bench/db/results/results_aimem_htap_w12.json), 20,000 rows, eight dimensions, 128 queries, candidate pool of 128):
  - Recall@10: **100%**.
  - Throughput: **2,754 queries/s**.
  - Median latency: **360 us**.
  - 99th percentile latency: **412 us**.
  - Exhaustive search: **1,691 us** on average.
  - `mem-fork-episode`: **15.20 ns** on average.
  - Index build: **400 ms**.
- **Incremental updates with `dw_live_bridge`** (100,000 base rows, mixed puts and deletes in two contiguous primary-key ranges, median of five):
  - 100 mutations: **0.336 ms**.
    - `673.4x` the speed of a full snapshot rebuild.
    - `99.2x` the speed of a layout rebuild.
  - 1,000 mutations: **0.812 ms**.
    - `270.9x` the speed of a full snapshot rebuild.
    - `39.75x` the speed of a layout rebuild.
  - 5,000 mutations: **2.147 ms**.
    - `94.5x` the speed of a full snapshot rebuild.
    - `15.3x` the speed of a layout rebuild.

### Live Zero-ETL HTAP (`DwDeltaTable`, Multi-Shard CDC) & Encrypted Backups

Measured with `bench/db/bench_htap_dw_delta_w13.aln` ([`results_htap_dw_delta_w13.json`](../../bench/db/results/results_htap_dw_delta_w13.json), 100k base rows with `id:i64`, `region:DwStrDict`, `category:DwStrDict`, `amount:i64`, median of 5, checksum-verified against rebuilt tables):

- **Single-shard `dw_htap_delta` (100k rows, end-to-end apply + query):**
  - **100 mutations:** **1.46 ms** (`331 us` apply, `1.11 ms` query) vs `295.4 ms` stock AlienDW rebuild (**202.8x**) and `124.6 ms` dictionary rebuild (**85.5x**).
  - **1,000 mutations:** **3.50 ms** (`2.297 ms` apply) vs `289.7 ms` stock rebuild (**82.7x**) and `124.7 ms` dictionary rebuild (**35.6x**).
  - **5,000 mutations:** **13.92 ms** (`12.740 ms` apply) vs `258.3 ms` stock rebuild (**18.6x**) and `116.3 ms` dictionary rebuild (**8.4x**).
  - **Compaction & open:** folding 10 delta stripes of 100 mutations takes `0.113 ms`; opening a 100k-row session takes `34.4 ms`.
- **Multi-shard `dw_dist_htap` CDC (out-of-order shard batches + unified `GROUP BY`):**
  - **50k base rows:** **1.10 ms** (4 shards x 25 mutations, `0.57 ms` ingest) and **1.54 ms** (8 shards x 12 mutations, `1.00 ms` ingest).
  - **100k base rows:** **1.94 ms** (4 shards, `0.77 ms` ingest) and **2.34 ms** (8 shards, `1.14 ms` ingest).
- **`db.backup_enc` Suite 1 (`ADBE` v1 ChaCha20-Poly1305):** about **150 MB/s** (`151.6 MB/s` seal / `140.7 MB/s` open on a 1 MiB payload).

<details>
<summary>Full Live Zero-ETL HTAP breakdown (median of 5, ms)</summary>

**Single shard, 100k base rows:**

- **100 mutations**
  - **Apply:** 0.331
  - **Query:** 1.107
  - **Incremental end to end:** **1.457**
  - **Stock rebuild:** 295.401
  - **Dictionary rebuild:** 124.593
  - **Speedup (stock / dict):** 202.8x / 85.5x
- **1,000 mutations**
  - **Apply:** 2.297
  - **Query:** 1.233
  - **Incremental end to end:** **3.501**
  - **Stock rebuild:** 289.670
  - **Dictionary rebuild:** 124.723
  - **Speedup (stock / dict):** 82.7x / 35.6x
- **5,000 mutations**
  - **Apply:** 12.740
  - **Query:** 1.172
  - **Incremental end to end:** **13.916**
  - **Stock rebuild:** 258.306
  - **Dictionary rebuild:** 116.307
  - **Speedup (stock / dict):** 18.6x / 8.4x

**Multi-shard `dw_dist_htap` CDC:**

- **4 shards, 50,000 base rows, 100 mutations**
  - **Ingest:** 0.572
  - **Query:** 0.531
  - **End to end:** **1.103**
- **8 shards, 50,000 base rows, 96 mutations**
  - **Ingest:** 1.005
  - **Query:** 0.544
  - **End to end:** **1.541**
- **4 shards, 100,000 base rows, 100 mutations**
  - **Ingest:** 0.769
  - **Query:** 1.183
  - **End to end:** **1.939**
- **8 shards, 100,000 base rows, 96 mutations**
  - **Ingest:** 1.141
  - **Query:** 1.136
  - **End to end:** **2.336**

</details>

### Multi-Shard ACR, HTAP & Real Mobile Hardware

- **Multi-Shard ACR Scaling (`bench/db/bench_aliendb_acr.aln`, 1 -> 32 shards):**
  - Reads: **55.2M reads/s** (1 shard) -> **214.1M reads/s** (4 shards).
  - Writes: **3.43M writes/s** (1 shard) -> **11.43M writes/s** (4 shards), **10.03M writes/s** (32 shards).
- **Zero-ETL AlienDB <-> AlienDW HTAP (`bench/db/bench_htap_dw.aln`):**
  - 50k-row zero-copy `ColSegment` handoff: **1.48-1.63 ms** (**71.8x-82.7x** vs row ingest).
  - Live concurrent ACR HTAP: **178,312 tx/s** OLTP + **1,099 rollups/s** OLAP with bit-exact checksum parity (`dw=243513136 == db=243513136`).
- **8-Shard ACR Cluster (160k parallel reads):** AlienDB ACR (8 workers) **1.03 ms** (`155.3M ops/s`) vs 8-file SQLite3 pthreads `65.0 ms` (**~63x**).
- **Apple Silicon M4 Pro (`arm64` macOS, Apple `clang -O3`, `214 KiB` reactive / `263 KiB` full `--lib` Mach-O `.o`, vs system `-lsqlite3`, 3-run median):**
  - 500k PK (including table build): **12.28 ms** vs SQLite3 `161.63 ms` (**13.2x**).
  - 50k secondary index (including index build): **11.37 ms** vs SQLite3 `30.80 ms` (**2.7x**).
  - 20x columnar agg (1M row visits): **0.60 ms** vs SQLite3 `19.81 ms` (**33.0x**).
  - AlienGraph 200k edges (full load + G1 + G2 + G3): **16.46 ms**; `embed_reactive.aln` (`214 KiB` `.o`) verified live with Apple `clang -O3`.
- **Android 15 AArch64 (`arm64-v8a`, static zero-libc ELF64; `425 KiB` AlienGraph, `460 KiB` Pager, `679 KiB` Vector, `902 KiB` FTS):**
  - **Core & WAL:** 1M SIMD col agg **0.96 ms**; 2k WAL **2.91 ms** (Tier 2 `fdatasync` **4.09 ms**, `gc50` **2.26 ms**).
  - **AlienGraph:** 200k load **22.03 ms**; 2-hop **3.77 ms**.
  - **Pager + PITR (1M rows, 16 MiB pool):** random load **1,178 ms**, point get **695.9 ms** (`1.44M/s`), range scan **16.19 ms**, update 200k **256.2 ms**.
  - **Pager sorted WAL bulk load:** **47.02 ms** (`21.3M rows/s`) + `25.0 ms` ckpt; 36/36 `pitr_test` PASS.
  - **BM25 FTS (20k docs):** build **109.28 ms**, 1-term **260,630 QPS** (`1.92 ms`), 2-term AND **159,275 QPS** (`3.14 ms`), 3-term OR **32,010 QPS** (`15.62 ms`).
  - **JSONB & Vector:** JSONB GIN `@>` **36,489 QPS** (`27.41 ms`), Hybrid RRF **8,616 QPS** (`58.03 ms`), IVF-SQ8 (Recall 1.0) **19,735 QPS**, filtered HNSW **10,500 QPS**.

### Current Ceilings & Known Limits

- **10M no-WAL `mmap` bulk ingest vs LMDB:**
  - Load (win): `2,792` vs `4,526 ms`
  - VmHWM (win): `574` vs `646 MiB`
  - Index equality (Active WIP loss): `178.8` vs `172.8 ms`
  - Scan (Active WIP loss): `34.2` vs `33.5 ms`
  - Durability: durable only at checkpoints (matching LMDB `MDB_NOSYNC`); acknowledged transactions require WAL-logged modes.
- **Unbuffered single-row 1M load (`single_load1M`):**
  - `1,712.4` vs RocksDB `1,334.8 ms`: a documented loss, not a verified ceiling.
  - Process-wide `strace -c` totals on the isolated run (`336.6 ms` across all syscalls):
    - `fdatasync`: `17` calls, `17.8 ms`
    - `pwrite64`: `4,632` calls, `30.95 ms`
    - `io_uring_enter`: `108` calls, `33.1 ms`
    - `fsync`: `5` calls, `231.3 ms` (`4` of the calls occur outside the timed load)
  - The residual gap is unattributed.
- **Other 1M write modes vs RocksDB (same 16 MiB pool budget):**
  - Load (`1,334.8 ms`): `wb_single` (`1,062.4 ms`), `batch` (`1,223.7 ms`), `wb_batch`, and `mmap` all win, at `1,052-1,307 ms`.
  - `update200k` (`309.3 ms`): only `wb_single` edges it, at `308.0 ms`.
  - `update200k`, all other modes: trail at `340.1-408.4 ms`.
- **10M pool VmHWM and copying GC:**
  - `158 MiB` vs RocksDB `47 MiB`.
  - Reflects Alien's 2-space copying GC reserving `2 x 64 MiB` (`128 MiB` `RssAnon`) once `27.9 MB` of live state crosses 50% of the 32 MiB semispace (`--gc-stats`).
- **Relational `SIGKILL`-safe WAL commits:** LevelDB 1.23 `sync=false` (`2.612 ms`) leads relational `WalSyncUnbuffered` (`4.771 ms`); for dense fixed-width integer KV tables, `wal_fast` achieves **2/2 matched-durability `#1` wins** (`FastUnbuffered` `1.847` vs `2.612 ms` = `1.41x` `SIGKILL`-safe; `FastSync` `5,242.6` vs `5,729.8 ms` = `1.09x` power-loss durable), while opt-in `FastBuffered` (`0.295 ms` = `8.85x`, 32 KiB userspace buffer, NOT `SIGKILL`-safe) is reported separately.
- **Edge WebAssembly (`wasm32`):**
  - `build_10k_single_row_ms` runs 10,000 separate persistent immutable MVCC transactions (passing only the latest root forward, incurring per-commit persistent HAMT + AVL path-copy allocations) vs `sql.js` mutating 1 B-tree in place inside 1 single `BEGIN...COMMIT` transaction (mismatched transaction granularity, not an unavoidable MVCC ceiling).
  - Opening a pre-paged `sql.js` image remains faster than `ADBW` v3 reload (`0.344` vs `8.33 ms` cold, `2.14` vs `24.48 ms` full reload + query on Node) and `checkpoint_codec` (`0.78` vs `4.89 ms`) because AlienDB eagerly validates full CRC32C and rehydrates all rows/trees while `sql.js` defers page parsing until query time; nonempty v3 checkpoints require upgraded readers.
- **Native C-ABI binary size:** `embed_lite_c` is within a few percent of `embed_wasm` on native targets (compared to `60.38%` savings on Wasm) because the shared store and runtime dominate native objects.
- **Benchmark provenance:** All 13 runnable benchmark suites are freshly measured on this host against live SQLite 3.54.1, LMDB 0.9.33, LevelDB 1.23, RocksDB 9.7.3, and `sql.js`; unavailable host engines (DuckDB 1.1.3, Valkey 8.0.1, PostgreSQL 17.2) are carried forward explicitly untouched.
- **Distributed cluster scaling:** `SIDX` equality loses throughput as shards increase (`0.34x` at 8 shards due to all-shard fan-out), hybrid search peaks at 4 shards, `438-578` contended multi-shard 2PC transfers per run abort cleanly, scaling stays sublinear on a single host, and there is no external distributed DB baseline yet.
- **Same-engine baselines:** `dw_htap_delta`, `dw_dist_htap`, `pager_vacuum`, `ai_memory`, `dw_live_bridge`, `aql_opt`, and `branch` compare against other AlienDB/AlienDW paths, and `backup_enc` throughput comes from a 1 MiB local probe without an external baseline.
- **Shared-host variance:** benchmarks run on a shared 192-vCPU Linux VM (load averages `30` to `71`) using multi-run medians; compare rows within each matched sweep rather than across unrelated runs.

---
