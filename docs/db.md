<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-banner-light.svg">
    <img src="assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

# AlienDB User Guide (`db`)

**AlienDB** ([`lib/db/`](../lib/db/)) is a pure-by-default, formally verified, high-performance database built directly on the Alien language, type system, compiler, Lean 4 verifier, and ACR green-actor runtime. One immutable storage core serves:

- **Embedded workloads** (in-process Linux, macOS, iOS, and Android `--lib` C-ABI native libraries with zero libc/FFI overhead for Alien callers).
- **Distributed backend workloads** (multi-process `ALNR` shard clusters over TCP / mTLS with 2PC, quorum replication and online split / merge, plus 3-process loopback TCP Raft with Tier 2 `fdatasync` WAL).
- **Unified AlienGraph entity-link workloads** (typed Objects, time-ordered Edges, `O(1)` counts, bidirectional inverses, 2-hop traversals, and opt-in SQL rendering through [`db.graph_sql`](../lib/db/graph_sql.aln)).
- **Native typed network clients** ([`db.acr_alnr_srv`](../lib/db/acr_mods/acr_alnr_srv.aln): the binary `ALNR` v1 TCP RPC server, one `DiskDb` owner actor with WAL group commit, `OP_PIPELINE` batching, plus an `alnr-srv-dispatch` adapter for `acr_mtls` TLS listeners).
- **Multi-process distributed clusters and live streams**:
  - [`db.acr_dist_alnr`](../lib/db/acr_dist_alnr.aln) + [`db.acr_dist_alnr_node`](../lib/db/acr_dist_alnr_node.aln): independent shard processes over loopback TCP with 2PC, quorum log shipping, online split / merge, and rolling `ADD_REPLICA` / `REMOVE_REPLICA` membership with snapshot-stream rejoin.
  - [`db.acr_dist_aql_alnr`](../lib/db/acr_mods/acr_dist_aql_alnr.aln) & [`db.acr_dist_aql_join`](../lib/db/acr_mods/acr_dist_aql_join.aln): opt-in distributed AQL scan, `GROUP BY`, top-k, RRF pushdown, broadcast/co-partitioned joins, and secondary-index scatter-gather over TCP or keep-alive mTLS.
  - [`db.acr_dist_stream`](../lib/db/acr_mods/acr_dist_stream.aln): multi-shard change streams. The cluster and Raft have [known problems](#known-problems-acknowledged-writes-can-be-lost): acknowledged writes can be lost.
- **Planning and versioning** ([`db.aql_opt`](../lib/db/aql_opt.aln): a pure cost-based AQL optimizer; [`db.branch`](../lib/db/branch.aln): O(1) copy-on-write database branches with time travel, diff and 3-way merge).
- **Browser, edge and mobile embedding**:
  - [`db.embed_wasm`](../lib/db/embed_mods/embed_wasm.aln): a pure `--caps none` `wasm32` / ARM64 AQL library with `DbSnap`, B+Tree, `ColSegment`, HNSW, BM25, and reactive views.
  - [`db.embed_lite_wasm`](../lib/db/embed_mods/embed_lite_wasm.aln): `32.6 KiB` gzip lite profile built with native `--wasm-strip` (`33,387 B`, `10.08x` smaller than `sql.js`, `16`-page `1.0 MiB` startup).
  - [`db.embed_wasm_wal`](../lib/db/embed_wasm_wal.aln): opt-in pure WAL codec with `ADBW` v3 binary checkpoints and torn-tail replay for Wasm hosts.
- **SQL rendering for external databases and exports** ([`db.sql_render`](../lib/db/sql_render.aln) emits parameterized PostgreSQL / SQLite DDL and queries from AlienDB schemas and AQL plans; it never executes SQL).
- **Pay-for-what-you-use modularity**: a 28-module core / lite profile that never imports the 37 opt-in extensions (enforced by [`tests/db/w12_lite_import_gate_test.aln`](../tests/db/w12_lite_import_gate_test.aln)), so an app needing only tables, indexes, and a WAL ships zero vector, FTS, JSONB GIN, graph, agent-memory, or cluster code ([section 2](internals/db-internals.md#pay-for-what-you-use-core-vs-opt-in-modules)).
- **Live Zero-ETL HTAP**: opt-in [`db.dw_htap_delta`](../lib/db/dw_htap_delta.aln) streams committed OLTP micro-batches and `ADBW` WAL replay into an AlienDW `DwDeltaTable`, and [`db.dw_dist_htap`](../lib/db/dw_dist_htap.aln) merges multi-shard CDC into one table so analytical queries see every commit without a rebuild ([section 8](#opt-in-live-zero-etl-htap-into-aliendw-dwdeltatable-dbdw_htap_delta)).
- **Online maintenance & encrypted backups**: opt-in [`db.pager_vacuum`](../lib/db/pager_vacuum.aln) compacts pager files online ([section 5](#opt-in-online-vacuum-dbpager_vacuum)), and [`db.backup_enc`](../lib/db/backup_enc.aln) seals `ADBE` v1 authenticated encrypted backups ([section 8](#opt-in-encrypted-backups-dbbackup_enc-adbe-v1)).
- **Extracted-code proofs & self-tested apps**: 68 Lean theorems run directly over `alien-lean` extractions of 11 shipped `lib/db` modules ([section 10](internals/db-internals.md#10-formal-verification-deterministic-chaos--differential-fuzzing)), and two full applications in `examples/db/` run in CI ([section 9](#dogfooding-apps-examplesdb)).

AlienDB executes **AlienQL (AQL)** only: the native typed path (`deftable` / `defquery-*` / `deftxn`, [`db.store`](../lib/db/store.aln), the composable [`db.aql`](../lib/db/aql.aln) engine with [`db.cidx`](../lib/db/cidx.aln) composite indexes, distributed AQL over live `ALNR` shards (`db.acr_dist_aql_alnr`), the `ALNR` v1 RPC server, and the pager, `pager_schema`, vector, FTS, JSONB and graph APIs).

There is no SQL execution engine and no PostgreSQL wire protocol; SQL text exists only as rendered output (see [section 8](#8-alienql-aql-query-engine-distributed-aql--sql-rendering)).

For full architectural rationale, binary format layouts, and formal proof tables, see the [AlienDB Design Specification](designs/db/alien-db-design.md).

**AlienDB Pay-For-What-You-Use Architecture:**

- `lib/db/` has 65 modules (50 at the top level, 15 in the topic folders `embed_mods/`, `acr_mods/` and `log_mods/`) and two distributed helpers (43,828 lines total). All compile with `--strict-types -O2`.
  - 28 core and lite modules.
  - 37 opt-in modules.
- `lib/db_mobile/` has 63 mobile storage modules (47,826 lines).
- AlienDB executes AlienQL. It renders SQL for export only.

<blockquote>

**`CORE / LITE`: 28 modules**

- **Engine:** `types`, `btree`, `cidx`, `store`, `dense`, `dsl`, `ssi`, `aql`, `aql_opt`
- **Storage:** `wal`, `wal_fast`, `log_tail`, `storage`, `pitr`, `pager*`
- **Embedded:** `embed_lite_core`, `embed_lite_wasm`, `embed_lite_c`, `embed_c`, `embed_reactive*`, `embed_wasm_accounts`
- **Network:** `acr_alnr_srv`
- **Footprints & gate:** `32.6 KiB` gz `wasm32` (`33,387 B`, `10.08x` smaller than `sql.js`) via `--wasm-strip`, `177.5 KiB` gz arm64 Darwin (`181.5 KiB` AArch64 Linux) C-ABI, enforced by `w12_lite_import_gate` (`0` disallowed imports)

</blockquote>

<blockquote>

**`OPT-IN`: 37 extensions and 63 [`lib/db_mobile/`](../lib/db_mobile/) modules**

Linked only when imported (opt-in modules import core, never the reverse):

- **Edge:** `embed_wasm_wal` (`ADBW` v3 binary snapshots), `embed_wasm`, `embed_wasm_host_rows`
- **Mobile storage (`lib/db_mobile/`):** `ADMN` v1 manifests, `ADMS` v1/v2 (64 KiB lazy block-CRC) segments, R2 `ext-bytes` POSIX `mmap` zero-copy `ADRS` v2, `ADMF`/`ADMD`, & `ADMH` v1 HNSW vector views, `ADMQ`/`ADMR` v1 codecs, crash recovery, Merkle/ADMC v1 sync, BM25 search, end-to-end opt-in `ADME` v1 encryption with online DEK rotation, opt-in SQL join/migration adapter & admission control (`63` modules)
- **Storage:** `pager_vacuum`, `backup_enc` (`ADBE` v1), `vector_1m_io`
- **HTAP:** `dw_dist_htap`, `dw_htap_delta`, `dw_live_bridge`, `dw_bridge`
- **Cluster (`11` ACR modules):** `ALNR`, Raft, 2PC, distributed AQL/joins, change streams, mTLS
- **Multimodal:** `aql_multi`, `ai_memory`, `jsonb_gin`, `vector`, `fts`, `graph`, `branch`

</blockquote>

<blockquote>

**`VERIFIED & CHAOS-TESTED`**

- **Formal proofs:** `434` public proofs (`356` Lean 4.36.0 model theorems + `68` theorems over `alien-lean` extractions of `11` shipped `lib/db` modules with `0`-drift gate + `10` `--verify` contracts; `0 sorry`, Init-only)
- **Chaos & fuzzing:** `12,100+` chaos-swarm trials (`0` lingering processes) and `4,000+` fuzz seeds
- **CI coverage:** `make test-db` selects `82` suites

</blockquote>

<blockquote>

**`DOGFOODED APPS`: `examples/db/`**

- **`notes_web_app`:** AlienWeb service over `pager_schema`, `embed_reactive_core`, and encrypted backups (verified in CI)
- **`offline_wasm_app`:** `embed_wasm_wal` ledger with torn-tail recovery on Node & Bun (verified in CI)

</blockquote>

---

---

## Headline Benchmarks (7 Databases + Mobile & Wasm32)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-1-light.svg"><img src="assets/bench/db/db-1-light.svg" alt="AlienDB: 500k PK Lookup (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-2-light.svg"><img src="assets/bench/db/db-2-light.svg" alt="AlienDB: 50k Secondary Index (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-3-light.svg"><img src="assets/bench/db/db-3-light.svg" alt="AlienDB: 1M Columnar Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/db-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/db-4-light.svg"><img src="assets/bench/db/db-4-light.svg" alt="AlienDB: 50k Bulk Load (ms)" width="390"></picture>
</p>

- **In-memory & columnar OLTP/OLAP:** Beats SQLite 3, PostgreSQL 17.2, DuckDB, RocksDB, LMDB, and LevelDB across primary-key lookup, secondary index scans, bulk load, and columnar aggregation ([`bench/db/results.json`](../bench/db/results.json)).
- **Larger-than-RAM 4 KiB Pager & WAL:**
  - **10M-row WAL-logged pool load:** **5,197 ms** vs RocksDB 9.7.3 `14,569 ms` (**2.80x** faster)
  - **10M-row no-WAL `mmap` vs LMDB** (leads on 5 of 7 recorded medians):
    - Load: **2,792 ms** vs `4,526 ms` (**1.62x** faster)
    - Index equality (Active WIP loss): `178.8` vs `172.8 ms`
    - Scan (Active WIP loss): `34.2` vs `33.5 ms`
  - `wal_fast` matched-durability KV WAL: **2/2 `#1`** vs LevelDB 1.23 (`1.847` vs `2.612 ms` unbuffered `SIGKILL`-safe; `5,243` vs `5,730 ms` `fdatasync`).
- **Networked & Distributed Clusters (`ALNR` v1 RPC):** Sweeps PostgreSQL 17.2 `8/8`, scales to **95.3k-262.9k ops/s** across 8 shards, and streams live Zero-ETL HTAP deltas into [AlienDW](dw.md) in **1.46 ms** E2E (`202.8x` faster than full rebuild).
- **Compact Embedding & Verification:** **`32.6 KiB`** gzip `embed_lite_wasm` (`10.08x` smaller than `sql.js`), **434** public Lean 4.36.0 proofs (`0 sorry`, including 68 over `alien-lean`-extracted code), and 12,100 ChaosDisk trials. Full 7-database methodology and per-workload tables live in **[`docs/internals/db-internals.md`](internals/db-internals.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)**.

---

## 1. 60-Second Quickstart

Run the full AlienDB verification, test, fuzzing, distributed Raft, and benchmark suites directly from the repository root:

```bash
# 1. Core store, packed B+Tree, MVCC/SI, 100-seed ChaosDisk, SQL rendering, Tier 1/2 fd-* storage
build/alien -O2 --lib-dir lib --file tests/db/run_db_tests.aln --run main

# 2. Deterministic 1,400-seed differential fuzz suite (B+Tree, WAL codecs, SI, AQL aggregates, AlienGraph)
build/alien -O2 --lib-dir lib --file tests/db/fuzz_db_test.aln --run main

# 3. Multi-process distributed ALNR cluster: 2PC, quorum replication, live kill -9 Jepsen failover
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/distributed/w11_dist_alnr_jepsen_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/distributed/dist_alnr_move_test.aln --run main

# 4. Real 3-process loopback TCP Raft cluster with SIGKILL leader failover & restart catch-up
build/alien --acr -O2 --lib-dir lib --file tests/db/distributed/raft_tcp_test.aln --run main

# 5. Unified AlienGraph: objects, time-ordered edges, O(1) counts, inverses, 2-hop traversal & SQL render
build/alien -O2 --lib-dir lib --file tests/db/graph_test.aln --run main

# 6. Formal verification: native verifier + 10 --verify contracts + 356 model theorems (AlienDbSafety.lean)
#    + 68 extracted-code theorems across 11 shipped modules (AlienDbExtractedProof.lean) = 434 public proofs, 0 sorry; `make verify-db` runs all three
build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify-native --json
build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify --json
build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/db/AlienDbSafety.lean
./bench/verify/run_verify.aln --check-crypto-extraction AlienDbExtracted   # 0-drift gate: AlienDbExtracted.lean == fresh alien-lean output
build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/db/AlienDbExtractedProof.lean

# 7. Native -O2 relational, AlienGraph entity-link, and 8-shard ACR benchmarks
build/alien -O2 --lib-dir lib --file bench/db/bench_aliendb.aln --out-elf /tmp/bench_alndb && /tmp/bench_alndb --call main
build/alien -O2 --lib-dir lib --file bench/db/bench_graph_alndb.aln --out-elf /tmp/bench_graph && /tmp/bench_graph --call main
build/alien --acr -O2 --lib-dir lib --file bench/db/bench_aliendb_acr.aln --out-elf /tmp/bench_acr && ALIEN_ACR_WORKERS=8 /tmp/bench_acr --call main

# 8. --strict-types embedded stack (store, sql_render, aql + cidx, fts, jsonb, vector, pager) as a zero-clang AArch64 ELF
build/alien --target aarch64-linux -O2 --strict-types --lib-dir lib --file tests/db/w9_strict_aot_test.aln --bin /tmp/w9_aot
qemu-aarch64 /tmp/w9_aot   # or run natively on an AArch64 Linux host; prints W9_STRICT_AOT_OK

# 9. AlienQL engine + composite index + SQL rendering
build/alien --strict-types -O2 --lib-dir lib --file tests/db/aql_engine_w10_test.aln --run main

# 10. AQL chaos swarm (1,300 trials), storage floors + pager_schema, live ALNR RPC, wasm32 embed
build/alien --lib-dir lib --strict-types -O2 --file tests/db/w10_aql_chaos_c6_test.aln --run main
build/alien -O2 --strict-types --lib-dir lib --file tests/db/storage/w10_storage_floors_test.aln --run main
build/alien --acr -O2 --lib-dir lib --file tests/db/acr_alnr_srv_w10_test.aln --run main
build/alien-run --lib-dir lib tests/db/w10_wasm32_test.aln   # needs node and/or bun; prints [SKIP] otherwise

# 11. Optimizer + branching, pager_mmap + covering indexes, 3-tier WalWriter, and 1,800-trial swarm
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w11_chaos_c7_test.aln --run main
build/alien -O2 --strict-types --lib-dir lib --file tests/db/storage/w11_pager_mmap_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/storage/w11_wal_buf_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w11_opt_stream_branch_test.aln --run main

# 12. Lite import gate, fast KV WAL + JSONB GIN, inline pager leaves, dist rejoin + mTLS pool,
#     agent memory + live HTAP, and 2,500-trial swarm
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w12_lite_import_gate_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/storage/w12_wal_gin_test.aln --run main
build/alien -O2 --strict-types --lib-dir lib --file tests/db/storage/w12_pager_inline_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w12_dist_rejoin_mtls_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w12_aimem_htap_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w12_chaos_c8_test.aln --run main

# 13. Pager write buffer + no-WAL bulk ingest, portable Wasm WAL, distributed AQL over TCP / mTLS
#     with rolling membership, live HTAP into AlienDW DwDeltaTable, and 3,000-trial swarm
build/alien -O2 --strict-types --lib-dir lib --file tests/db/storage/w13_pager_ceilings_test.aln --run main
build/alien --caps none --strict-types -O2 --lib-dir lib --file tests/db/storage/w13_wasm_wal_test.aln --run main
node tests/db/fixtures/w13_wasm_wal_host.cjs   # real wasm32 --lib checks on Node 24 and Bun 1.3.11; needs node
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/distributed/w13_dist_aql_membership_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w13_htap_dw_delta_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w13_chaos_c9_test.aln --run main

# 14. Online vacuum, distributed joins + secondary-index scatter-gather + change streams,
#     multi-shard HTAP + encrypted backups, and 3,501-trial swarm (strace and node optional)
build/alien -O2 --strict-types --lib-dir lib --file tests/db/storage/w14_pager_vacuum_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/distributed/w14_dist_join_stream_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w14_dist_htap_backup_enc_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w14_chaos_c10_test.aln --run main

# 15. Self-tested examples/db apps (AlienWeb notes service + offline Wasm ledger on Node / Bun) and full suite
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w15_dogfood_apps_test.aln --run main
make test-db   # all 82 suites under tests/db/, in parallel (the Lean mutant suite prints [SKIP] without Lean 4.36.0)
```

---

---

## 3. Schema & Query DSL (`db.dsl`)

[`db.dsl`](../lib/db/dsl.aln) compiles table declarations and hot queries into native Alien structs, checked schemas, typed functions, SIMD loops, and SQL ASTs at compile time:

```lisp
(import db.types :as dbt)
(import db.dsl :as dsl)
(import db.sql_render :as sr)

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

## 4. Authoritative MVCC Store, Indexes, SIMD Analytics & SI (`db.store`)

All tables, primary key HAMTs, secondary hash/ordered indexes, schema versions, and commit history live under one immutable root (`DbSnap`), giving **lock-free MVCC snapshot reads** with zero copy-on-read overhead.

### Single-Writer Strictly Serializable Transactions (`db-exec-txn`)

```lisp
(import result :as res)
(import db.store :as st)

(let* ((eng0 (st/db-empty-engine "0123456789abcdef" 100000))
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

`(st/db-ensure-col-segment snap tid col-idx)` materializes a contiguous `i64-vec` column projection cached by `(tid, col-idx)` inside `snap` and automatically invalidated on table writes.

Pair it with `dsl/defquery-sum-ge` or `st/db-col-sum-where-ge` for **1.38 ms** 1,000,000-row filtered scans (**5.8x** faster than DuckDB, **29.7x** faster than SQLite3).

---

## 5. Durability Tiers, WAL, Checkpoints & Crash Recovery (`db.storage`, `db.wal`)

AlienDB distinguishes three explicit durability tiers so applications never mistake buffered writes for power-loss durability:

- **`DurableMemory` (Tier 0)**
  - **Mechanism**: in-memory `DbEngine` only.
  - **Writer Lock**: none.
  - **Recovery**: volatile.
- **`DurableWalBuffered` (Tier 1)**
  - **Mechanism**: persistent open `O_APPEND` WAL fd (`fd-write-append`; one `pwrite` per commit, falling back to `append-file` when it is `ENOSYS`, as on the Apple PAL).
  - **Writer Lock**: `<dir>/LOCK` (`LOCK_EX | LOCK_NB`; kept unlocked where `flock` is `ENOSYS`, as on the Apple PAL).
  - **Recovery**: survives process crash; no per-txn `fdatasync`.
- **`DurableTier2Sync` (Tier 2)**
  - **Mechanism**: persistent open WAL fd + one real `fd-fdatasync` per commit + `fd-fsync-dir` on epoch roll; the WAL extent grows in 256 KiB `fd-fallocate-keep-size` chunks so EOF always equals the logical WAL end.
  - **Writer Lock**: `<dir>/LOCK` (`LOCK_EX | LOCK_NB`).
  - **Recovery**: crash & power-loss durable.

**Whoever can write the directory of a store is trusted.** AlienDB doesn't defend against a program that removes, replaces
or renames files there: it can destroy the data in any case. Protect the directory (`chmod 700`).

**Don't fork with a store open, unless the child calls `sys-exec` or exits right away.** A child of a fork shares the parent's
handles, and with them their locks:

- A child that uses a handle writes into the parent's files.
- `WalDb` and an AlienDW reader lease give their lock back by name when they are closed or released. A child that does that
  takes the lock away from the parent, and another process gets in beside it.
- `db.pager` (also under `db.pager_schema` and `db.pager_mmap`), `db.storage` and `db.wal_fast` only close their files. A child
  that goes on living keeps their locks, also after the parent has closed: the store stays locked until the child ends.

### Opening, Transacting, Group Commit & Fencing

```lisp
(import db.storage :as stor)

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

`disk-db-create` and `pitr-restore-to-dir` look and write under the `LOCK` of their directory, so neither writes over
a database that was made there while it ran, and they refuse a directory that somebody else has locked. A restore
holds the lock until the handle that it returns. Where the system can't lock a file, `DurableTier2Sync` fails before
any file of a database is written (the directory and `LOCK` can be made), and the other modes go on without a lock. In
`DurableMemory` a create writes no file and takes no lock. `pitr-restore-to-dir` also refuses a database whose
`MANIFEST` is missing; a restore that was stopped can leave files with rows that look like one: delete them only if
you don't need the rows. **Known problem:** `disk-db-create` looks for `MANIFEST` only. Don't call it on a directory
that has lost it, or it writes over the rows there.

### Known problem: older handles aren't refused (`db.storage`)

Every commit, group commit, checkpoint and [`db.pitr`](#known-problem-archiving-after-a-restore-dbpitr) vacuum that
succeeds returns a new handle. **Don't use an older one again for anything, not even to close it.** Nothing stops you yet, and what happens
then is not defined: the call can be refused, the database may not open any more, or commits that were acknowledged can
be removed without an error.
- **Pass each returned handle on to the next call,** and let one owner write. With actors, one actor owns the handle and
  the others send it their work, as [`MvcRepo`](mvc.md#3-pure-schemas-models--delta-replicated-mvcrepo) does.
  Give readers a snapshot, not a handle, and no handle to a background job that commits or takes checkpoints.
- **After `disk-db-exec-batch-uring`** on a database on disk, close the returned handle and open the database again before
  you do anything else with it: write, checkpoint, take a snapshot or a backup.
- **After an error that comes without a new handle** on a database on disk: when the error is about I/O
  (`uncertain-write`, for example), use the handle no more, not even to close it; end the process and open the database
  in a new one. A refused transaction (a constraint, a range, a table that exists) changes nothing, and the handle stays
  the newest. Use the checked calls: they return a handle with the error.
- **If it has happened:** stop all writers and keep the whole directory. Look at backups, archives and the files of other
  epochs in it before you give anything up.

### On-Disk Format & Offline Salvage

- **Epoch pairing**: `MANIFEST` (`64B` `ADBM v1`, atomically renamed after `fdatasync` + `fd-fsync-dir`) points to immutable `ckpt.<E>.adbc` + `wal.<E>.adbw`.
- **Compact & multi-op WAL frames**: Single-op transactions write one self-contained `WAL-F-SINGLE-OP` frame (`107 B` for a 4-int row, header CRC32C + payload CRC32C); multi-op transactions write non-interleaved `BEGIN`/`OP`/`COMMIT` frames.
- **Torn tail vs mid-log corruption**:
  - `disk-db-open-mode` automatically discards an incomplete EOF tail. It then writes a checkpoint and rolls epoch `E -> E+1`, so this open takes as long as a checkpoint and needs disk space for a second copy of the database. If that fails, so does the open. Any mid-log CRC or FSM violation fails closed (`DbErrCorruptWal`), and so do 32 or more bytes at the end that are neither zeros nor the start of a frame that was cut off, because they could be a damaged commit.
  - For offline disaster recovery, `(wal/wal-salvage base-snap epoch raw-wal)` recovers the longest valid committed prefix before corruption. `base-snap` is the snapshot of the checkpoint of the same epoch, and `raw-wal` comes from `read-file`, which reads at most 256 MiB. It doesn't help when the header of the WAL is damaged (`corrupt-wal@0`).
- **Checkpoints**: `disk-db-checkpoint` writes all rows to `ckpt.<E+1>.adbc` piece by piece, each time 4 MiB or more are waiting, so the file may be larger than the 64 MiB of one string (which 1.6 million rows with 10 bytes of text fill). An older version opens a checkpoint of up to 256 MiB and refuses a larger one with an error.
  - A checkpoint needs disk space for a second copy of the database. If it fails before `MANIFEST` is renamed, it returns an error, the database goes on at epoch `E`, and the new files are removed; one that can't be removed stays and does no harm.
  - If the rename reports an error but has happened, the database goes on at epoch `E+1`. If it isn't clear whether it has happened, or a step after it fails, all files stay and the returned handle is fenced: open the database again.
- **Size of a database**: all rows are in memory, and the heap of a program holds at most 8 GiB, with the garbage that isn't collected yet. **Give a row limit**: the fourth argument of `disk-db-create` and the second of `disk-db-open-mode`. A write past it is refused with `mem-limit`; `0` means no limit. Without one, commits can succeed until the database is too large to be opened again.
  - Measured with one `i64` column: 28 million rows (a checkpoint of 756 MB) opened and took a checkpoint, with a peak of 16 GB of memory. With 31 million the database opened, but the checkpoint failed with `Out of memory`. A database filled to 30.5 million rows, the last 1.5 million of them in the WAL, didn't open again, and neither did one with 32.5 million in the checkpoint. Larger rows reach the limit earlier. 14 million rows had a peak of 8 GB.
  - After `Out of memory` the program can't go on with the database: start it again.
- **WAL size**: a WAL holds at most 256 MiB. After that every commit is refused with nothing written, until `disk-db-checkpoint` succeeds. To let commits do that, pass a number of WAL bytes as the last argument of `disk-db-create` (the third of `disk-db-open-mode`), for example `67108864`. `0` means never.
  - If such an automatic checkpoint fails, the commit is still durable. `disk-db-ckpt-failed-p` and `disk-db-last-ckpt-err` report it, and the next commit tries again.

### Known problem: checkpoints above 64 MiB (`WalDb`, `db.pitr`, AlienMVC)

`db.storage` writes a checkpoint in pieces. `WalDb`, the backups of `db.pitr` and the database of AlienMVC
(`mvc.migrate`) still build it as one string, and a string can't be longer than 67,108,864 bytes. That is the limit for
the whole checkpoint: headers, table descriptions, the encoded rows of all tables, and the checksum.
- The limit comes early with small rows, because each row has a fixed part. For a table `(id i64, v text)` that is 32
  bytes. The largest amount of text that still takes a checkpoint:
  - 10 bytes in each row: 15.2 MiB (1.6 million rows)
  - 100 bytes: 48.5 MiB
  - 1,000 bytes: 62.0 MiB
  - 1 MiB: 63 rows
- **`WalDb` and AlienMVC**: past the limit no checkpoint works any more. After a crash, a kill or a power failure in the
  middle of a WAL write, so with an incomplete end of the WAL, the database doesn't open again: `range: checkpoint encode
  failed: String length limit exceeded (limit 67108864 bytes)`. With a complete WAL it still opens.
  - The files have the format of `db.storage`. Stop everything that uses the database, copy its directory, and open it
    once with `disk-db-open-mode` of `db.storage` and `DurableTier2Sync`. That drops the incomplete end and starts a new
    epoch, and then the database opens again as before, if its checkpoint is not above 256 MiB. The limit stays for later checkpoints of `WalDb` and AlienMVC.
  - `disk-db-checkpoint` works on such a directory too, but then stay with `db.storage`: `WalDb` and AlienMVC read a
    checkpoint of up to 256 MiB and can't open the directory with a larger one.
  - Don't cut the WAL by hand: a wrong place drops transactions without an error.
- **`db.pitr`**: `pitr-backup-online` raises `String length limit exceeded (limit 67108864 bytes)` for a database past the
  limit instead of returning an error, so such a database can't be backed up this way, and `pitr-restore-to-dir` can't write one.
- An opened database has the state of the checkpoint and every complete transaction up to the incomplete end of the WAL.
  It can't tell which of them were acknowledged. A transaction whose sync failed (`uncertain-write`) can be in it. The
  last acknowledged one can be missing if its final bytes are zero, because that looks like a crash in the middle of
  the write. With `DurableWalBuffered`, acknowledged writes can be missing after a crash of the system or a power
  failure, and with `WalSyncBuffered` also after the process alone was killed.
- None of this helps after damage of another kind (`corrupt-wal`).

### Known problem: a failed sync and a new open (`db.storage`)

After a failed `fdatasync` or `fsync`, Linux can take pages for written that never reached the disk. When the sync of a
commit fails, or that of the directory after `MANIFEST` was renamed, the handle is fenced, but the next
`disk-db-open-mode` reads these pages from memory and believes them, and later syncs skip them. Commits acknowledged
after that can be lost in a power failure, or the database doesn't open any more. The same holds for a database that was
last written with `DurableWalBuffered` and is then opened with `DurableTier2Sync`: its files were never synced. This was
shown in a model of the disk, not on a failing device.
- A sync that fails in a checkpoint before `MANIFEST` is renamed does no harm: the new files are dropped, and the handle
  stays usable.
- An open with an incomplete end of the WAL is not affected, because it writes and syncs all files anew.
- After an error that fenced the handle, and at the change to `DurableTier2Sync`, call `disk-db-checkpoint` directly after the
  open and before the first commit. It writes and syncs all files anew. Only when it returns a handle for which
  `diskdb-fenced-p` is false, commits are safe. If it fails, don't commit; free space or mend the cause, and open again.

### Known problem: archiving after a restore (`db.pitr`)

A restored database gives out the same LSNs again. `pitr-archive-disk-wal` decides by LSNs alone whether commits
belong behind the archive. If the archiver goes on with the old archive and the cursor of the old database, the new
commits land behind the old ones, and a later restore can return rows of both histories. `pitr-verify-archive` can
report no error, and `pitr-vacuum-wal-with-archive` can remove WAL that was never archived.
- After every restore, take a new base backup with `pitr-backup-online`, archive into a new, empty directory, and
  start the cursor at the LSN of the new base. All three are needed. The old backup and archive still restore the old
  state.
- With `DurableWalBuffered` the same can happen after a power failure, because the WAL isn't synced before it is
  archived. Use `DurableTier2Sync` for a database that is archived, and pass it at every opening with
  `disk-db-open-mode` and at a restore with `pitr-restore-to-dir`: `disk-db-open` goes back to `DurableWalBuffered`.
- After a failed write or sync there is no safe way yet to go on with the archive, also not after opening the database
  again.

### Shared Low-Level `fd-*`, Read-Only `mmap`, and Persistent `io_uring` Builtins (Linux x86-64 & AArch64)

Alien provides 29 portable storage I/O builtins shared across AlienDB and AlienDW, plus two pure CRC32C builtins:

- **15 fd syscalls ([`src/air/rt/xa_air_rt_w1_fd.aln`](../src/air/rt/xa_air_rt_w1_fd.aln))**:
  - `fd-open` (`0=RDONLY, 1=WRONLY, 2=RDWR, 4=CREAT, 8=EXCL, 16=TRUNC, 32=APPEND, 64=NOFOLLOW`, always forcing `O_CLOEXEC`), `fd-close`, `fd-size`, `fd-pread`, `fd-pwrite`, `fd-write-append`, `fd-pread-u8`, `fd-pwrite-u8` (alias `fd-pwrite-u8-slice`), `fd-fdatasync`, `fd-ftruncate`, `fd-fsync-dir`, and `fd-flock`.
  - Allocation calls: `fd-fallocate` (`fallocate(fd, 0, off, len)`: reserves and zero-extends EOF) and `fd-fallocate-keep-size` (`FALLOC_FL_KEEP_SIZE`: reserves blocks, EOF unchanged).
  - Error guards: a descriptor outside `0..2^31-1` fails with `-9` (`-EBADF`) before reaching the kernel, or raises in `fd-pread`/`fd-pread-u8`, preventing 32-bit truncation aliasing; `fd-fallocate*` return `-22` for `off < 0` or `len <= 0` and `-38` (`-ENOSYS`) on the Apple and Windows PAL.
- **2 pure CRC32C builtins (`src/air/rt/xa_air_rt_w1_fd.aln`, allowed under `--caps none`)**:
  - `(crc32c-u8-vec seed buf off len)` and `(crc32c-str seed s off len)` chain a finished Castagnoli CRC exactly like `dbt/crc32c-update`.
  - x86-64 uses the SSE4.2 `crc32` instruction (`rt_crc32c_hw`, about 18 ns per 128 bytes) when the startup CPUID probe (or, in C-hosted objects and libraries, the first call) finds SSE4.2 and `ALIEN_NO_SSE42=1` is unset; AArch64, Wasm and older x86-64 CPUs use a bit-identical slicing-by-4 loop (about 0.9 ns per byte).
- **7 read-only `mmap` handle builtins ([`src/air/rt/xa_air_rt_w1_uring.aln`](../src/air/rt/xa_air_rt_w1_uring.aln))**:
  - `fd-mmap-ro` (`S_IFREG` + `fstat` EOF guard `offset + len <= st_size` against `SIGBUS`, returning an opaque spinlock-protected generation-checked handle `(gen << 8) | slot_idx`), `fd-munmap`, `fd-mmap-len`, `fd-mmap-read-u8`, and `fd-mmap-read-i64`.
  - Zero-decode bulk typed readers `fd-mmap-read-i64-vec` & `fd-mmap-read-f64-vec` allocate genuine `i64-vec`/`f64-vec` slices for checkpoints and columnar stripes.
- **7 `io_uring` batch & persistent-ring builtins (`src/air/rt/xa_air_rt_w1_uring.aln`)**:
  - Ephemeral `uring-probe`, `uring-batch-pwrite-sync`, and `uring-batch-pread-u8`.
  - 64-slot persistent mapped ring handles: `uring-open` (maps SQ/CQ/SQEs once with `IORING_FEAT_SINGLE_MMAP` & transparent fallback) and `uring-close` (drains active users before unmap/close while preserving monotonic generation).
  - Direct submission: `uring-ring-pwrite-sync` and `uring-ring-pread-u8` (zero-GC direct `io_uring_enter` submission with `-EBUSY` concurrency guard and `>sq_entries` chunking).
  - In [`db.storage`](../lib/db/storage.aln), `disk-db-read-ckpt-mmap`, `disk-db-put-row-fast`, and `disk-db-exec-batch-uring` build directly on these primitives.
    `disk-db-exec-batch-uring` doesn't update its handle: close the handle after a batch. An ordinary commit on the same
    handle makes the database unreadable.
- **8 pure SIMD gather-dot & best-first beam builtins ([`src/air/rt/xa_air_rt_w1_data.aln`](../src/air/rt/xa_air_rt_w1_data.aln), [`src/air/rt/xa_air_rt_w1_data_bytes.aln`](../src/air/rt/xa_air_rt_w1_data_bytes.aln), allowed under `--caps none`)**:
  - `f32-vec-dot-batch`, `f32-vec-dot-rows`, `f32-vec-dot-at` (4-row interleaved AVX2+FMA / NEON / scalar), `f64-beam-{reset,merge,pop,sort}`, `f32-beam-step`, and `f32-vec-rng-select`.
  - Powers [`db.vector`](../lib/db/vector.aln) with zero-allocation old-space FBIP updates when unshared and live `qemu-aarch64` parity.

### Variable-Schema Larger-than-RAM Paged Tables (`db.pager_schema`)

- **Layout**: one directory per table holds `pager.db` / `pager.wal` (a single [`db.pager`](../lib/db/pager.aln) B+Tree, so the primary index and every secondary index commit atomically through one WAL).
  - Row payloads live in `heap.dat` (append-only 4 KiB pages of `[u32 len][u32 CRC32C][i64 pk][row bytes]` records) and `schema.aps` (columns and indexes, written atomically). A new index keeps the rights of `schema.aps`. When a file of a table is missing and an open makes it again, it gets the tightest rights that the other files have, under the [rules of `WalDb`](#3-tier-walwriter-durability-dbwal); when only `schema.aps` is left, it gets `0600`. A `heap.dat` that is a link to nothing is refused with `PS-ERR-IO`. An open that fails removes no file. An empty one that it made stays, and the next open uses it, provided that its owner may read and write it; give it these rights first (`chmod u+rw`) if a umask took them.
- **One handle at a time**: while a table is open, a second open is refused: `pschema-ix-err` is `PS-ERR-PAGER`, and
  `pager-ix-err` is `PG-ERR-LOCKED`. A `db.pager` that you open yourself reports `PG-ERR-LOCKED` in `pager-ix-err`. Where the
  system has no `flock`, a second open isn't refused, and keeping to one handle is up to you.
  - Under load, an open right after a close can, rarely, still be refused. If you closed the other handle yourself and nothing
    else should have the table open, try a few more times with a pause, then report the error.
- **Columns**: `i64`, `f64`, `str`, `bool` and `jsonb`, all nullable, encoded as compact tagged values.
- **Up to 7 disk secondary indexes** (`pschema-idx-create`, `pschema-idx-lookup`, `pschema-idx-range`):
  - Each entry is keyed by slot, a 26-bit order-preserving prefix of the value and the pk, and maps to the row location.
  - Every candidate is re-checked against the pk's current location (and, for inexact prefix buckets, against the stored value), so entries left by an overwrite or delete never match.
- **Durability**:
  - Changes are staged in the WAL and become durable at `pschema-commit` (in sync mode the heap is `fdatasync`ed before the WAL, also when a full pool or WAL buffer makes the pager write records ahead of the commit; a transaction of many single puts then has one sync more each time that happens, and `pschema-put-batch` none; [without sync mode nothing does that](#known-problem-older-rows-without-sync-mode-and-parts-of-an-open-transaction-dbpager_schema)); every update orders its steps (new index entries, the pk entry, then old entries) so that index and rows agree after any crash prefix (an index entry too many fails the location check). The rows can then include a part of the open transaction ([known problem](#known-problem-older-rows-without-sync-mode-and-parts-of-an-open-transaction-dbpager_schema)).
  - After an error nothing staged since the last commit is written any more, also not by `pschema-close`, which returns the error. A refused query counts as one: after `pschema-idx-lookup` on a column without an index, `pschema-close` drops the rows that were staged before it.
  - Covered by [`tests/db/storage/w10_storage_floors_test.aln`](../tests/db/storage/w10_storage_floors_test.aln); scales to **10M rows in a 16 MiB pool** (`158 MiB` VmHWM, [section 11](internals/db-internals.md#larger-than-ram-pager--online-vacuum-vs-rocksdb-lmdb--sqlite3)).
- **Covering indexes**: `pschema-add-covering-index` keeps an index exact under every put, batch (overwrites and repeated pks) and delete, so a query skips the per-candidate primary lookup.
  - A dirty marker (pager key `-1`) is staged before the first change after each commit and reset at every commit point; an open that finds it set rebuilds the covering slots.

### Known problem: older rows without sync mode, and parts of an open transaction (`db.pager_schema`)

- **Without sync mode a power failure or a crash of the system can destroy older rows.** The rows go to `heap.dat`, the
  index to `pager.wal`, and nothing makes the kernel write `heap.dat` first. A row that a later transaction wrote over can
  then be lost in both versions, also one of a transaction long before. With a covering index or an inline table the whole
  table can refuse to open (`PS-ERR-CORRUPT`). Without them it opens without an error, and the row count can be wrong. A lost
  row is absent, or it is found and can't be read: `pschema-ix-found` is 1 and `pschema-cur-row` gives `nil`. In sync mode the pager syncs `heap.dat` before the log, whenever it writes it.
- **In every mode a part of a transaction that was never committed can be there** after a kill of the process, a power
  failure or a crash: when the pool or the log buffer is full before the commit, the pager writes what it has so far, and
  the next open takes it, also a delete.
- **After a power failure or a crash of the system without sync mode,** check a table that was being written to: read every
  row, also through each index, take a `nil` for a lost row, and compare with what you expect.

### Damaged Meta Pages (`db.pager`)

- **Two meta pages**: pages 0 and 1 of `pager.db` name the root of the tree. Each checkpoint writes the other one, so one good page is left if the power fails during that write. Every successful open and every close writes a checkpoint.
- **One bad page**: `pager-open` replays the WAL on the other one in memory and reads the whole tree. It goes on only if everything agrees: each page can be read, its keys fit between those of its parent, the leaves are linked in the order of the tree, and the row count and height are those that the good meta page and the WAL give. If the data pages are newer than both, the tree itself is the newest state, and the WAL may not change it, nor hold buffered puts. Then the open writes a checkpoint, which makes the bad page good again. If it is stopped before that is done, the next open starts again.
- **Refused**: otherwise the open fails with `PG-ERR-CRC` (or `PG-ERR-WAL`, if the WAL itself is wrong) and changes neither file. That is so
  - if the good page is the older one, the WAL doesn't lead to the newer data pages and the root was split since. Under the old root most keys would be missing without an error.
  - if a page of the tree can't be read, whichever meta page is bad. If the reason was a read that failed for a while, the next open works.
  - if a page has the content of an earlier time, because the disk lost a write, and that contradicts the other pages.
  - if both meta pages are bad.

  After `PG-ERR-CRC` the value register (`pager-ix-val`) names the bad meta page: `1` for page 0, `2` for page 1, `3` for both.
- **Not noticed**: if the newer meta page is bad *and* the disk lost the write of a data page, the older content of that page can fit all the others. The file then looks like an honest one from earlier, and it opens in that state. If the newer content of the page comes back later, its rows are there again, but the row count stays too low until a delete meets 0 rows and counts again. A bulk load looks into the table and is refused. With the older meta page bad that can happen too, but only if the older content has the same number of keys; then the count is right. The checksums find damage, not a file or a log that somebody has changed on purpose: such a log of 64 MiB can also make the open take about 4 GiB of memory. With two good meta pages an open doesn't read the tree. So a leaf whose link leads past the next one, with a good checksum, isn't noticed either: a scan misses the rows between them, while a look for a key finds them, and a count of the rows is that of the scan. The pager doesn't write such a page. If an older version has already opened a file with a bad meta page, the old root or a wrong count can be in both meta pages, and the file opens without an error.
- **`pager.wal` of another database**: each new database gets a random number, which is in its meta pages and in its WAL. An open with a WAL of another number fails with `PG-ERR-WAL` and changes neither file. Databases that an older version created have the number 0 until their first vacuum, so among those a wrong WAL can still go unnoticed. Always copy `pager.db` and `pager.wal` together.
- **What to do**: restore a backup. Without one, copy all files of the database first. Then collect the rows in the leaves of `pager.db`. They are candidates, not the table: a leaf doesn't say whether it belongs to it. There is no tool for this; the functions `candidates` and `disputed` in the test below do it.
  - Go through all pages from page 2 on. Don't follow the tree or the right siblings: page 2 can be a leaf of a deleted tree, whose chain has no rows.
  - A sound page starts with `APG1`, has its page number as `i64` at byte 8, and at byte 56 the CRC32C (`u32`) of bytes 0 to 55 and 64 to 4095. It is a leaf if the `u32` at byte 4 is `2`. All numbers are little-endian.
  - A leaf has `n` rows (`i64` at byte 24) from slot `s` (`u32` at byte 36) on, with `n` at least 0 and `s + n` at most 252: row `i` is the key and the value (two `i64`) at byte `64 + 16 * (s + i)`.
  - If `pager.wal` is empty, every row of the table is among them, except those in damaged leaves.
  - **Two questions are left to you, for every key.** Was it in the table at all? Leaves of a bulk load that was broken off were never part of it, and their keys can stand there once and without a contradiction. And if a key has two different values, which one is right? Neither the higher LSN nor the place in the file tells: a leaf that was written in no-WAL mode has LSN 0, and an old one of a broken-off bulk load can have a higher LSN. Compare the keys with what you know about the data before you put them into a new database.
  - If `pager.wal` isn't empty, the changes since the last checkpoint may be only there. The rescue doesn't read them, so rows can be missing, have an old value, or be back after a delete.
  - For a `db.pager_schema` table, `pager.db` holds the index entries and, except for small rows of an inline table, only the place of each row in `heap.dat`. Put copies of `heap.dat` and `schema.aps` from the same directory beside the new `pager.db`. Without that `heap.dat` these rows are lost.
- **Tests**: covered by [`tests/db/storage/pager_meta_test.aln`](../tests/db/storage/pager_meta_test.aln), and by [`pager_meta_search_test.aln`](../tests/db/storage/pager_meta_search_test.aln), which tries every small history with every fault.

### Opt-In `mmap` Read Path (`db.pager_mmap`)

- **Open**: `pager-mmap-open` is `pager-open` plus a read-only mapping of `pager.db`; `pschema-open-mmap` also maps `heap.dat`. The default `pager-open` keeps the bounded pool.
- **Coherence**: a page resident in the pool is always read from its frame (it may be newer than the file); a non-resident page is current in `pager.db`, because an eviction writes a dirty page before it leaves the pool.
- **Safety**: every mapped page passed its magic, page id, layout and CRC32C check when it was first mapped; headers and child page ids are rechecked before use, so a mapped page can never steer a read outside the mapping.
- **Fallback**: a page past the mapped length, a bad header, or a failed `fd-mmap-ro` (for example `-ENOSYS` on the Apple PAL) falls back to the pool path, which also reports any error. Writes always go through the 16 MiB pool; `pager-mmap-remap` picks up growth after commits.
- **Cost**: the mapping trades memory for read speed. VmHWM at 10M rows:
  - Inline tables with `mmap`: `574-594 MiB`
  - Pool mode: `158 MiB`
- **Tests**: covered by [`tests/db/storage/w11_pager_mmap_test.aln`](../tests/db/storage/w11_pager_mmap_test.aln).

### 3-Tier `WalWriter` Durability (`db.wal`)

`WalDb` can't take a checkpoint above 64 MiB ([known problem](#known-problem-checkpoints-above-64-mib-waldb-dbpitr-alienmvc)). `wal-writer-open` takes one `WalSyncMode`, so every handle states exactly what a commit acknowledgement means:
- **`WalSyncUnbuffered`**: one positional `pwrite` per commit. Survives `SIGKILL` (the bytes are in the OS page cache); comparable to LevelDB 1.23 `sync=false`.
- **`WalSyncBuffered`** (opt-in): a 32 KiB userspace buffer flushed when full, on a `sync=true` override, and on `wal-writer-flush`, checkpoint and close. Up to 32 KiB of acknowledged commits can be lost on `SIGKILL`.
- **`WalSyncAlways`**: `pwrite` + `fdatasync` per commit, power-loss durable; comparable to LevelDB 1.23 `sync=true`.
- **`MANIFEST` is missing**: `wal-db-create` refuses a directory without `MANIFEST` that has a `wal.1.adbw` with rows (more than 36 bytes), a `ckpt.1.adbc` with a table (more than 56), or a `wal.<E>.adbw` or `ckpt.<E>.adbc` of another epoch. The same holds with `.tmp` behind the name, and for a folder, a link or a FIFO with the name of the first two. A `MANIFEST` that is there but can't be read is a database too. It changes none of them (it can make `LOCK`) and names them. When it can't look at a file, it returns an I/O error. Restore the whole directory from a copy. Delete the files only if you don't need the rows. After a create that was killed you can call it again. If it then says that a database exists, the first one had got as far as `MANIFEST`: open it. A program that writes such a directory itself can ask `wal-no-database` under its lock.
- **File rights** (Linux and macOS): a checkpoint gives each new file the rights of the one that it replaces, so a private database (`0600`) stays private. Before, it made them with `0644`, readable for everybody: check databases that you protected this way.
  - The library can't see or set the group of a file. The group therefore gets no more rights than everybody has, in every directory: `0640` and `0660` become `0600`, and `0664` becomes `0644`. **You have to act if a group reads or writes your database:** it loses that access at the next checkpoint. This also hits a program with umask `0027`, whose new database files are `0640`. Set the rights again after each checkpoint, or let the group reach the data through the program that has the database open.
  - Rights that aren't known never widen. When the old file is missing or can't be looked at, or is no regular file (a link, a folder, a device), or the rights can't be set, only the owner can read and write the new one, and the checkpoint goes on. The owner always keeps read and write.
  - `LOCK` of `WalDb` and `db.wal_fast` is made once and never removed, and the rights of one that is there are never changed. It has to be a regular file that you can read and write; a link is refused. `WalDb` writes one byte into an empty one. Don't delete it while a program has the store open. When a umask takes the owner's read or write from a new `LOCK` and they can't be set, the create or open is an error before anything else is made. That `LOCK` stays, and later calls can't open it: while no program has the store open, delete it, or run `chmod u+rw` on it. `wal-fast-create` and `wal-fast-open` only answer nil in that case, so look at the rights of `LOCK` when they do. Under such a umask a second program that opens the store in the very moment when `LOCK` is made can get an I/O error in place of "locked"; its next try gets the right answer.
  - Rights are not synced on their own. A file that replaces another is made with `0600` and then gets its rights, so after a power failure it can have `0600` in place of them, never more. A umask that takes rights from the owner also takes them from that `0600`, and from the files of a new database.
  - A new epoch counts only when each of its files could be opened by its name. When a umask took rights from the owner too and they can't be set, the checkpoint returns an error, and the database stays at the old epoch.
  - The new files belong to whoever writes them. A new database follows the umask. To protect one whatever happens to its files, protect its directory (`chmod 700`).
  - **Whoever can write the directory of a database is trusted with it.** The rights of the files decide who reads them. They don't protect against somebody who can write the directory: that user can delete, rename or replace each file in it.
  - **On Windows none of this holds.** The library can't read or set rights there, and new files get what their folder gives them: protect the folder.
- **Fencing**: every writer operation returns `WalWriteOk` or `WalWriteErr` with a fenced writer, and generation-tagged tokens stop a stale handle from writing after a fence (Lean section 25). The `WalDb` handle (`wal-db-create`, `wal-db-put-row-checked`, `wal-db-flush-checked`, `wal-db-checkpoint-checked`, `wal-db-close`) builds on it.
  - **Checkpoint contract**: a successful checkpoint retires every handle from before it, so continue only with the returned handle. A checkpoint needs 1 free mapping slot (of 256 per process). Without one it fails before changing any file and the handle stays usable. A checkpoint that fails after claiming LOCK fences its handle and releases LOCK immediately, so the database can be reopened at once.
  - **Close contract**: a close and a checkpoint of the same handle exclude each other. `wal-db-close` returns `Ok t` once the WAL is closed and LOCK is free, or `Ok nil`, touching no file, if the handle was already closed or retired.
- Covered by [`tests/db/storage/w11_wal_buf_test.aln`](../tests/db/storage/w11_wal_buf_test.aln); benchmarked in [section 11](internals/db-internals.md#fast-kv-wal-relational-wal--opt-in-jsonb-containment).

### Opt-In Fast KV WAL (`db.wal_fast`)

`wal_fast` is a separate, workload-specific WAL for dense integer keys (an account or counter table). It does not replace the relational `WalDb`, and its `ADBW/KV v1` file format is distinct:
- **Format**: a 24-byte header (magic, base LSN, checkpoint count, CRC32C), then fixed 48-byte records (magic, LSN, PK, three signed 61-bit values, CRC32C), all little-endian, so record `n` sits at offset `24 + 48 * n`.
- **Ownership**: `wal-fast-create` / `wal-fast-open` return a `WalFastLog`; claim its affine buffer once with `wal-fast-state` and thread the returned `!u8-vec` through every `wal-fast-put` / `wal-fast-flush`.
  - One owner per log (no shared handles across actors). Keys lie in `[0, capacity)`, and the buffer holds frame scratch plus the dense key index, avoiding hashing, allocation, and schema checks per put.
- **Modes** (`WalFastMode`):
  - `FastUnbuffered`: one positional write before each acknowledgement (survives `SIGKILL`).
  - `FastSync`: adds `fdatasync` (power-loss durable).
  - `FastBuffered` (opt-in): buffers up to 32 KiB in userspace (can lose acknowledged commits on `SIGKILL`).
- **Recovery and fencing**:
  - A CRC-bad or partial final record of at most 48 bytes is a torn tail and is dropped; corruption anywhere else fails closed.
  - Uncertain I/O fences every alias via a generation-tagged one-shot token. `wal-fast-checkpoint` uses temp file + `rename` + directory `fsync` and returns a fresh generation; close via `wal-fast-close` or discard buffered writes via `wal-fast-abort`.
  - A checkpoint gives the new log the rights of the old one, under the same rules as [`WalDb`](#3-tier-walwriter-durability-dbwal). Before, it made a private log (`0600`) readable for everybody: check the rights of yours.
- Covered by [`tests/db/storage/w12_wal_gin_test.aln`](../tests/db/storage/w12_wal_gin_test.aln), Lean section 29, and 500 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#fast-kv-wal-relational-wal--opt-in-jsonb-containment).

### Inline Small-Row Leaves, Gap Leaves & Opt-In JSONB Columns (`pager_inline`, `pager_gap`, `pager_schema_jsonb`)

- **Inline tables** (`pschema-open-inline`): rows whose compact `pager_inline` encoding is at most 64 bytes live directly in the primary B+Tree (`pk * 32` to `pk * 32 + 31`, slot 31 holding the head word), so lookups are a single leaf range read with zero heap writes; larger rows overflow to `heap.dat`.
  - Updates write new data words into slots disjoint from the old row before updating the head, so every crash prefix retains a complete row (as long as `heap.dat` has the larger ones, see the [known problem](#known-problem-older-rows-without-sync-mode-and-parts-of-an-open-transaction-dbpager_schema)); read rows with `pschema-cur-row`.
- **Gap leaves** (`pager_gap`): a second insert next to a leaf's insert cursor re-lays the leaf with a gap at the cursor, cutting instructions on clustered single puts (`7.39 G` to `6.68 G` over 1M puts, `9.6%`). Sorted batches skip the radix sort, 4+ appended keys log as one bulk record, and sequential appends split without shifting entries.
- **Opt-in JSONB columns** (`pager_schema_jsonb`): core `pager_schema` stores `jsonb` values as raw `DbBytes` without importing [`db.jsonb`](../lib/db/jsonb.aln). Import [`db.pager_schema_jsonb`](../lib/db/pager_schema_jsonb.aln) for `pschema-jsonb`, `pschema-val-jsonb`, and validating `pschema-put-jsonb` / `pschema-put-batch-jsonb`.
- **mmap helpers**: `pager-mmap-run` serves short ranges from one window read, and `pager-mmap-scan-mask` scans inline row heads.
- Covered by [`tests/db/storage/w12_pager_inline_test.aln`](../tests/db/storage/w12_pager_inline_test.aln); benchmarked in [section 11](internals/db-internals.md#larger-than-ram-pager--online-vacuum-vs-rocksdb-lmdb--sqlite3).

### Write Buffer, Streaming Sorted Runs & No-WAL Bulk Ingest (`pager-open-wb`, `pager-nowal`, `pschema-nowal`)

- **Write buffer (`pg/pager-open-wb dir cap sync rows`)**:
  - `pager-put` and `pager-put-batch` log each put to the WAL immediately (preserving commit durability) and buffer updates inside borrowed tail frames of the same pool (at most one-eighth of the pool, zero extra memory; pools below 64 frames disable buffering).
  - Full buffers flush via the sorted batch path (also flushed before scans, deletes, update batches, checkpoints, close, or `pager-wb-flush`). `pager-get` and `pager-mmap-get` read buffered keys directly, and crash recovery replays logged puts past the last flush marker.
- **Streaming sorted runs**: strictly ascending runs past a leaf's last key copy straight into the leaf tail as one bulk record; append splits log only the old leaf's sibling link, and merged runs emit one multi-insert record.
- **No-WAL bulk ingest (`pg/pager-nowal st 1`, `pschema-nowal`)**:
  - Disables per-commit WAL writes. With the pager alone, changes become durable at the next checkpoint
    (`pager-checkpoint`, close, switching off, or an automatic one in between). Pre-checkpoint pages are never overwritten
    in place, and each checkpoint commits via one WAL block.
  - With `db.pager_schema`, every checkpoint syncs the rows in `heap.dat` before the index that names them, also an automatic
    one in between.
  - Requires at least 512 pool frames; use for restartable bulk loads, not acknowledged transactions.
- **One-pass batch load path**: `inl-encode-batch` fuses column type checks into one-pass string encoding, strictly ascending batches fill leaves directly without rescanning or sorting, and each WAL block builds in one payload buffer (`26.82 G` user instructions for a 10M no-WAL load; `30.23 G` with WAL).
- Covered by [`tests/db/storage/w13_pager_ceilings_test.aln`](../tests/db/storage/w13_pager_ceilings_test.aln), Lean section 34, and 600 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#larger-than-ram-pager--online-vacuum-vs-rocksdb-lmdb--sqlite3).

### Opt-In Online Vacuum (`db.pager_vacuum`)

`db.pager` keeps allocated pages after deletes or bulk-load cutoffs. Import `db.pager_vacuum` (never imported by core modules) to measure and reclaim slack online:

- **`pv/pager-vacuum-stats st`**: checkpoints (flushing any write buffer), walks the on-disk tree, and populates `pv/pager-vacuum-ix` registers (`PV-*`): live keys, file bytes/pages, reachable vs dead pages, free leaf slots, compacted page count, and `PV-DEAD-PCT`.
- **`pv/pager-vacuum st`**:
  - Checkpoints, streams live entries along the leaf chain into `pager.db.vac` as a freshly bulk-built tree (95% full leaves, both meta slots, zero holes), `fdatasync`s it, confirms an empty WAL, atomically renames over `pager.db`, `fsync`s the directory, and reopens with the same pool, sync flag, write buffer, and mapping (in WAL mode).
  - Returns found `1` with reclaimed bytes, or found `0` with a `PV-ERR-*` code leaving the original database open and untouched.
  - **`PV-ERR-IDENT` on a file system without file numbers** (some Windows ones): a pager opens and works there as it did, but
    can't be vacuumed, because an open beside the vacuum couldn't notice the new file. A vacuum by another system that shares
    the disk and does see numbers isn't noticed either.
- **`pv/pschema-vacuum st`**: compacts a [`db.pager_schema`](../lib/db/pager_schema.aln) table's primary rows and covering/secondary indexes in one pass while preserving schema registers, heap fd, and heap mapping (`heap.dat` is append-only).
- **Before the rename** the vacuum opens `pager.db.vac` and `pager.wal` once for writing. When one of them can't be opened (its rights were taken away while the table was open), it returns `PV-ERR-SWAP`, and the handle goes on with the old file.
- **Crash contract**: `pager.db` is untouched until the atomic rename. Crashes before rename leave only an unused `pager.db.vac`; crashes after rename leave the `fdatasync`ed compact file beside an empty WAL. Failed `sys-rename` (`EIO`) rolls back to the original cleanly.
- **File rights** (Linux and macOS): the new `pager.db` has the rights of the old one, under the [rules of `WalDb`](#3-tier-walwriter-durability-dbwal). Before, a vacuum made it with `0644`, so everybody could read the rows of a private one (`0600`): check the rights of tables that you vacuumed. A `pager.db.vac` that an interrupted vacuum left can have `0644` too; the next vacuum replaces it, or delete it while no vacuum runs. On Windows rights are not kept.
- **Measured compaction** ([`results_pager_w11.json`](../bench/db/results/results_pager_w11.json)): a 50,000-row inline table with 80% of rows deleted shrinks from `2,478,080` to **`528,384 B`** (**78.7%** smaller, **4.69x**) with full row, index, and scan parity across reopen and subsequent mutations.
- Verified by [`tests/db/storage/w14_pager_vacuum_test.aln`](../tests/db/storage/w14_pager_vacuum_test.aln) (including 20 `strace` fault-injection children covering `fdatasync` `EIO`, `pwrite` `ENOSPC`, and `rename` `EIO`/`SIGKILL`), Lean section 39, and 700 chaos-swarm trials.

---

## 6. Unified AlienGraph (`db.graph`, `db.graph_sql`)

Instead of stitching together separate relational, graph, and invalidation stacks, AlienDB implements the AlienGraph Object/Edge model natively over its packed cache-line B+Tree (`IntOrdTree`):

```lisp
(import db.graph :as gr)
(import db.graph_sql :as gsql)

;; Pure embedded AlienGraph
(let* ((g0 (gr/graph-register-inverse (gr/graph-empty) 'peer 'peer))
       (g1 (gr/graph-obj-add g0 1 'service "gateway"))
       (g2 (gr/graph-obj-add g1 2 'service "router"))
       ;; Atomic bidirectional inverse maintenance + O(1) count + time-ordered B+Tree
       (g3 (gr/graph-edge-add g2 1 'peer 2 1700000001 "primary"))
       (cnt (gr/graph-edge-count g3 1 'peer))                    ;; => 1 in O(1)
       (top (gr/graph-edge-range g3 1 'peer 0 10))               ;; => newest-first (time DESC, id2 DESC)
       (hop2 (gr/graph-2hop-neighbors g3 1 'peer 5 5)))          ;; => 2-hop distinct neighbor count
  ...)
```

**Consistency guarantees**:
- **Atomic inverses**: forward + inverse updates land in one persistent snapshot (proved in Lean 4 for both distinct and self-inverse types).
- **Exact counts**: `edge_count` stays exact across add, overwrite and delete, with versioned tombstones.
- **SQL export**: the opt-in `gsql/graph-render-ddl` and `gsql/graph-render-edge-range-sql` render the graph schema and edge-range queries as parameterized PostgreSQL / SQLite SQL for review and export.

For multi-node AlienDB deployments, use the `ALNR` cluster of [section 7](#7-distributed-clusters-multi-process-alnr-tcp-raft--change-streams-dbacr_dist_alnr-dbacr_raft_tcp).

---

## 7. Distributed Clusters: Multi-Process `ALNR`, TCP Raft & Change Streams (`db.acr_dist_alnr`, `db.acr_raft_tcp`)

AlienDB's distributed stack runs on the multi-process TCP / mTLS `ALNR` engine: every shard replica is an independent OS process with its own durable `DiskDb`.

Opt-in modules layer sharding, 2PC, quorum replication, online split/merge, and rolling membership (`acr_dist_alnr*`), plus multi-process TCP Raft (`acr_raft_tcp`).

Additional opt-in layers add distributed AQL and joins (`acr_dist_aql_{alnr,push,join}`, [section 8](#distributed-aql-over-live-alnr-shards-dbacr_dist_aql_alnr)), change streams (`acr_dist_stream`), and authenticated transport (`acr_mtls`, `acr_alnr_client`).

### Known problems: acknowledged writes can be lost

**Don't use the `ALNR` cluster or TCP Raft for data that you can't restore from elsewhere.** The faults below were shown
with live processes, except where it says something else, and aren't repaired yet. Where another sentence in this guide
promises more, this list counts. Advice is given only where a test has shown that it works. For the other cases there is
no safe way yet.

`ALNR` cluster with replicas (`db.acr_dist_alnr`). Status `4` means "uncertain", not "refused without effect":
- **An old primary comes back:** a primary keeps a write that it answered with `4`. If it is restarted with
  `da/dist-alnr-restart` and the group is promoted again, or if it is attached again, that write can replace an
  acknowledged one.
  - `da/dist-alnr-rejoin` replaces the data of a replica with the data of the first process that says it is primary. It
    helps only if that process has the right data. Rejoining a good replica to a wrong primary destroys the good copy.
  - So stop the old primary, copy the directories of all replicas (never start one on such a copy, see below), make
    sure that the only running primary is the one with the right data, and only then rejoin the old one. The call
    returns when the process has started. No call shows that it has all the data: `da/dist-alnr-wait-followers` can
    return the wanted number while the replica is still empty. If the old replica has the higher epoch, it never
    attaches.
- **Older copy of a directory:** a replica that is started on an older copy of its directory (a backup, `cp -a`, a snapshot
  of the machine) has forgotten what it has confirmed since, and nothing notices that. In a test with three replicas two
  acknowledged writes were gone after the next failover, because the group counted it as a copy. Copies of directories
  are for reading and comparing. Never start a replica of the group on one. Treat it like a lost disk: the replica needs
  all its data from the primary again.
- **Promotion:** `da/dist-alnr-promote` accepts any number of living replicas, also a single one that lacks an
  acknowledged write or was just emptied by a rejoin. That write is then lost. In a group of two, promoting the last
  one isn't safe either, and with two of three replicas an acknowledged write was lost in a test too. There is no safe
  way yet.
- **Rejoining a replica that isn't outdated:** `da/dist-alnr-rejoin` empties the replica before the new copy has
  arrived. If the primary fails in between, an acknowledged write that was only on these two is lost.
  `da/dist-alnr-restart` isn't a safe way around it: it repeats the rejoin for a replica that was rejoined before, and
  it brings an old primary back. The number from `da/dist-alnr-followers` doesn't show which replicas have the data;
  it can count a dead one and one that is still empty. There is no safe way yet.
- **Membership:** `da/dist-alnr-remove-replica` can leave a primary that is its own majority. What it acknowledges
  alone is lost at the next failover. This happens when it has lost its followers, and also when one of three replicas
  is dead and the living follower is removed. Removing the dead replica is safe only while a living one stays attached
  and only if the caller's own list of processes contains every replica: a group that never changed takes its members
  from that list, so a living replica that is missing there is dropped as well. A change that is answered with `4` can
  still be in force on the primary.
- **Adding a replica to a group that just has its majority:** `da/dist-alnr-add-replica` counts the new replica before it
  has the data. If the living replicas are no majority of the larger group, the call fails with
  `membership change refused: 4`, and the group takes no writes any more. In tests this happened every time to a group of
  one, and to a group of three with one dead replica. Healthy groups of two and three could be enlarged. The group then
  answers writes, `TXSTATUS` and `CDC_SINCE` with `4`. `GET` at the primary still worked.
  - The call has ended the process of the new replica, but its port is still on the list of members. Restarting the
    primary of a group of one didn't help. Removing that port did: the next write was acknowledged, and the earlier
    data was there.
  - `da/dist-alnr-members` shows only ports. First ask each of them with `da/dist-alnr-health`. Write down the port that
    says it is the primary, and never pass it to `da/dist-alnr-remove-replica`: the call accepts it and ends the primary.
  - A port without an answer can also belong to a slow process. Make sure that the process of the new replica has ended,
    and only then remove its port.
  - After that the group has no more copies than before. A group of one still has only one.
  - Pass a replica number that the group doesn't use. By reading the code: if the call fails, it ends the first process
    with that number, and that can be the primary.
- **Reads without a majority:** a primary without a majority also shows writes that it answered with `4`. This holds for
  `GET`, `RANGE`, `AGG`, `HEALTH`, AQL and search.
- **Power failure on the `async` tier** (mode `1` of `da/dist-alnr-launch`): a replica confirms a write before the write is
  on its disk. A power failure or a crash of the operating system on a single server can therefore lose a write that a
  majority has acknowledged, if a second failure follows: the server has forgotten the write, and when all others that have
  it are down, the rest of the group can be promoted without it. `kill -9` alone doesn't make a server forget a write; the
  other problems of this list remain. Mode `0` waits for `fdatasync` before it confirms. A database that ran in mode `1`
  isn't made durable by opening it in mode `0`. `strace` shows the order of the calls on live processes. The loss itself was
  found by reading the code and with a run in Lean, not yet with a power failure.
- **Directory of another cluster or shard:** a replica can't tell which cluster its directory belongs to. If a directory of another
  cluster with the same group number is started in the place of a replica, it counts as a follower. After a failover the
  acknowledged writes of the group were gone, and writes of the other cluster were there.
  The same happens with a directory of another shard of the same cluster. In a test it had as many entries as the others
  and was promoted. The shard then refused its own keys with `6`.
- **Change streams:** a stream can skip acknowledged writes without an error, if it was opened while the primary had
  no majority or while an old primary was running. `ds/dist-stream-resume` takes the same start for a shard without a
  saved position. After an old primary has taken over, a stream doesn't report that earlier events no longer hold.
  After a failover, stop the old primary, wait until the right one and its attached followers are a majority of the
  group (one follower of three replicas, two of five), and only then open a new stream and read the data again.

`ALNR` cluster, also with one replica for each shard:
- **Interrupted split, merge or move:** if the outcome of a move is unknown, or its coordinator died, the range can be out
  of service: a `PUT` or `DEL` returns status `7` after some seconds of retries and `da/dist-alnr-get` returns `nil`, unless
  the destination serves the range already. `RANGE`, aggregates and searches over all shards fail while the source is frozen.
  This lasts until `da/dist-alnr-move-recover` has settled the move ([interrupted moves](#multi-process-distributed-alnr-cluster-dbacr_dist_alnr)).
  - Finish open moves before an upgrade from a version without `da/dist-alnr-move-recover`. A source that such a version
    left frozen stays frozen, and no tool lifts that yet.
- **Wrong port in a session:** `da/dist-alnr-session` doesn't notice that a port belongs to another cluster. If the range
  fits, that cluster takes the reads and writes and acknowledges them.
- **Stale reads in transactions:** `PREPARE` and `COMMIT_LA` compare the version of a key. A version can come back with
  another value after a delete and an insert, and after a failover. That includes a failover of the destination of a move
  before a majority had its `MIG_COMMIT`: the move is undone, and the source gives the version again. The transaction
  then overwrites an acknowledged write.
  - `da/dist-alnr-transfer` sends amounts and no versions, so it isn't affected.
  - Against the first case it helps to write a marker value in place of the delete.

TCP Raft (`db.acr_raft_tcp`):
- **Size limits:** a cluster takes at most 100,000 rows, and no node makes snapshots. Once the log is full, at 224 MiB, it
  [can only be read](#the-size-limits-of-a-raft-cluster).

The embedded database, its WAL and the single-node server don't use this replication code.

### Real Multi-Process TCP Raft (`db.acr_raft_tcp`)

[`acr_raft_tcp.aln`](../lib/db/acr_mods/acr_raft_tcp.aln) runs each Raft replica in an independent OS process over loopback `127.0.0.1` TCP sockets ([`lib/acr_mods/acr_net.aln`](../lib/acr_mods/acr_net.aln)) with:
- Length-prefixed CRC32C-framed RPCs (`<= 4 MiB`), monotonic deadlines, and fail-closed `fdatasync` persistence of `raft_meta.bin` (`term`, `voted_for`, `applied_idx`) and `raft_log.bin` before granting votes or acknowledging `AppendEntries`.
- Defined behavior on disk errors: a node never acknowledges, votes or counts an entry that isn't on its disk (see below).
- A follower that is behind gets the missing entries in requests of at most 64 entries, whose payload is at most 4 MiB (the frame has 8 bytes more). The leader refuses a row that wouldn't fit into a request of its own (more than 4,194,214 encoded bytes) with `RAFT-ST-ERR`, before it is in the log. Older versions took up to 69 bytes more. An entry with such a row is sent alone, in a request that is longer by as much; its sender and its receiver both have to run this version.
- Content-CRC32C-verified `SnapReq` snapshot installation and Raft Section 6.4 ReadIndex linearizable reads.
- Tested end-to-end in [`tests/db/distributed/raft_tcp_test.aln`](../tests/db/distributed/raft_tcp_test.aln) with real `SIGKILL` (`kill -9`) leader termination (**~327 ms** failover election, **~78 ms** restarted-leader catch-up to byte-identical CRC32C state).
- Disk faults and damaged files are tested on real processes in [`raft_tcp_disk_test.aln`](../tests/db/distributed/raft_tcp_disk_test.aln), the size limits in [`raft_tcp_limit_test.aln`](../tests/db/distributed/raft_tcp_limit_test.aln), and large rows and nodes that are far behind in [`raft_tcp_request_test.aln`](../tests/db/distributed/raft_tcp_request_test.aln).

#### The number of nodes is fixed

Every node records in `raft_size.bin` how many nodes `--ports` named when it first started with this version, and refuses to start with another number. Each start writes the file again. A node that can't read or write it doesn't start. A majority counts only among these nodes. Started with a shorter list, two of five nodes would be a majority of their own, and rows that they acknowledge are gone once all run again. The ports themselves may change.

- **To have another number of nodes:** there is no safe way from the old directories, also not with all nodes stopped, since a majority of the new set need not have met a majority of the old one. Start a new cluster with new directories and write the rows into it (see [Taking the rows out of a stopped cluster](#taking-the-rows-out-of-a-stopped-cluster)).
- **If the record itself is wrong,** because the first start with this version already had the wrong list: stop the node, delete its `raft_size.bin` and start it with the right list. Compare `--ports` with that of the other nodes first.
- **Not covered:** a node whose first start with this version has the wrong list records that, so start every node once with the whole list. An older version ignores the file and takes any list. Nothing notices a port that leads to a node of another cluster.

#### What a node does when its disk fails

- **A write that fails or is short, such as on a full disk:** the node cuts the log back to its last good length, syncs that and refuses the entry. It goes on. A leader answers `RAFT-ST-ERR` and steps down, and it waits 2 s longer than usual before it campaigns again, so a node with room is elected first.
- **A failed `fdatasync`, rename or directory sync, a log that can't be cut back, or a failed write to the row WAL:** the node stops. Nothing says any more what is on disk, and a later `fdatasync` that succeeds proves nothing. The process ends with a nonzero status and `raft node stopped: ...` on standard error, before it answers anything.
- **No more memory:** a node whose core, listener or ticker gets none ends with a message and a nonzero status, so that a supervisor can start it again. A leader sees at its next heartbeat that a request was lost for lack of memory, and sends another one; a candidate asks again in its next election. The notice that the listener or the ticker has ended needs memory as well. If that is lost too, the process stays and answers nothing, or never campaigns, so a supervisor should also ask a node for its status.
- **A slow disk:** a follower whose writes take long doesn't campaign for that, since the ticks that waited while it wrote count as one. A leader sends no heartbeat while it writes and syncs, though. When that takes longer than the others wait (250 to 450 ms in a cluster of three), they elect another leader. With quick disks on the others the cluster then settles; when every node that can win is slow, elections can go on and on. Writes wait or fail meanwhile; acknowledged rows stay.
- **The cluster:** three nodes go on with one stopped. With two stopped, no write is acknowledged.
- **The client:** after an error, or no answer, it doesn't know whether its write survives. Both are possible. Read the row, or write it again.

A stopped node can be started again. A start first reads the metadata, the log and the rows, and compares them. Storage opens a row WAL that has lost its end without an error, so the start looks for applied rows that are missing or older than in the log, says how many there are, and writes them again from the log. If one of them can't come from the log, or the files don't fit together, it refuses to start, and leaves every file as it was.

Then the node writes the log, the metadata and the row WAL again and syncs them before it listens, because after a failed `fdatasync` the kernel can go on showing bytes that aren't on disk. On a development machine, a start took about 0.5 s with 50 MiB of large rows in the log and as much in the row WAL, about 2 s with 240 MiB of each, and about 9 s with 600,000 small rows (52 MiB of log). With small rows the number of entries counts more than their size. The node answers nothing during that time. The other two keep their leader and go on.

All files of a new node follow the umask (`0644` without one). Later, a new log, new metadata, a new node count (`raft_size.bin`) and a snapshot keep the rights of the files that they replace. One that replaces none gets what all files with rows allow that are there (the log, a snapshot, and the checkpoint and WAL of the rows), and `0600` when there is none or a link is in its place. So a node whose files have mode `0600` stays private, as far as these files go. The group of a file can't be seen, so it never gets more rights than everybody has: `0640` and `0660` become `0600`, and `0664` becomes `0644`. **You have to act if a group reads the files of a node:** it loses that access when they are next written, also those of a node that was made under umask `027`. Give the files `0644` once, which they then keep, and keep others out at the directory (`chgrp` it to the group, then `chmod 750`). To protect a node altogether, protect its directory (`chmod 700`). **Whoever can write the directory of a node is trusted.** Such a user can replace or delete any of its files; the node does not defend itself against that.

#### The size limits of a Raft cluster

There are two limits, and `RAFT-ST-FULL` (status 4) is the answer to a write past either of them. Nothing of such a write is in the log. Linearizable and local reads, elections and restarts go on.

- **100,000 rows (`RAFT-ROW-LIMIT`):** a write of a new row is refused. Rows that are there can be written and deleted, and each delete makes room for one new row.
- **224 MiB of log or row WAL (`RAFT-LOG-LIMIT`):** no node makes snapshots, so both files only grow. A write that would take either of them past the limit on the leader is refused. A delete needs space too, so it is refused as well, and nothing frees any.

If a delete is refused with status 4 too, the log is full. The leader counts the entries that aren't applied yet for both limits.

"Full" depends on the size of the write and on the leader's own files. A smaller write can still be taken, and another leader can have more room. So a cluster that answers `RAFT-ST-FULL` can go on acknowledging other writes.

- **The way out of a full log:** write the rows to a new cluster. A client can read only keys that it knows, and no call lists them, so the rows have to come from the files:
  1. Stop all three nodes. If you stop only the leader, the other two go on and can acknowledge smaller writes, which its files then lack.
  2. Go on with [Taking the rows out of a stopped cluster](#taking-the-rows-out-of-a-stopped-cluster).
- **Other nodes:** the row WAL of a follower can be longer than the leader's, because a node that crashes between writing rows and recording them writes those rows again. When its WAL reaches the 256 MiB that storage allows, a node starts a new one with a checkpoint. If that can't be written, on a full disk for example, the node stops with a message, and the others go on. With room again it starts and goes on.
- **Clusters of older versions** had neither limit:
  - After a write of row 100,001, every later write was answered with `RAFT-ST-ERR`, deletes too, and linearizable reads got no answer. Starting the nodes again didn't help. Start them with this version, all at once or one after the other. The entries behind that row are still in the log and are applied then, so **writes that were answered with an error can appear**. While the nodes are updated one after the other, they can be visible on an updated node before there is a new leader. Compare the rows before you write such a change again. New rows are refused until there are fewer than 100,000.
  - Past 256 MiB of row WAL, writes were committed but never applied, and a node with a log of more than 256 MiB didn't start. This version starts them and applies what is left.

#### A Raft node that refuses to start

A start drops only a last log entry that was never written completely: its frame runs past the end of the file, or it breaks off somewhere and only zeros follow, over its whole checksum. Such an entry was never acknowledged. Everything else that can't be read is damage. Then the node prints `raft node N refuses to start: ...`, exits with a nonzero status, and leaves its files as they are.

A last entry with a wrong checksum is refused too, also when only a part of the checksum is missing. A power cut can leave one that was never acknowledged, but so can damage to an entry that was. Nobody can tell which.

- **Never start an empty node under the same id.** It has forgotten its vote and the entries it has acknowledged. It could then help to elect a leader that lacks acknowledged rows.
- **The number of nodes doesn't fit, or `raft_size.bin` is damaged:** the files of the node are fine. See [The number of nodes is fixed](#the-number-of-nodes-is-fixed). A damaged `raft_size.bin` can be deleted: the next start writes it again from `--ports`.
- **Keep the directory of the damaged node.** Copy it before you try anything. Older versions, which print neither of the two messages above, cut the log at the first broken frame even when they then refused to start, so don't start them on damaged files.

**One node of three refuses and the other two are healthy.** Replace its files by those of the leader:

1. Leave the damaged node stopped. Send a linearizable read of any key (`raft-tcp-client-get` with `t`) to the other two nodes. The one that answers with status 0 (found) or 2 (not found) is the leader. It has every acknowledged entry. Status 1 means that it isn't the leader. If neither of them is, ask again a second later: the election takes a moment. This also works when the log is full.
2. Stop that leader. The third node alone can't acknowledge anything.
3. Move the directory of the damaged node away (`node_1`, for example), and copy the leader's directory to its place, under the damaged node's name.
4. Start both nodes.

The copy also has the leader's term and vote. That is safe: the read in step 1 needed an answer from both other nodes after the damaged one had stopped. So neither had been a candidate in a later term, and nobody can hold a vote from there that the copy forgets.

Don't copy the directory of a follower: it can lack an entry that only the leader and the damaged node had.

**Two or three nodes refuse.** Stop the node that still runs. Keep all three directories and ask for help. An acknowledged row may be on one node only, and nothing on a single disk can tell whether something is missing there.

#### Taking the rows out of a stopped cluster

This is for a cluster whose three nodes are healthy, for example one with a full log. If one of them refuses to start, replace its files first, as above.

All three nodes are stopped, and nothing may start them behind your back. From here on, never let two of them run at the same time: together they can acknowledge writes.

1. Copy the three directories away, and leave these copies alone.
2. Start each node alone. When it prints `READY`, stop it, and only then start the next one. It has compared its rows with its log then, and has written missing ones again. If one of them doesn't print `READY`, go back to the section above.
3. Get the number of the last entry that each node has applied. With `node_0` as an example, on a little-endian machine:

   ```bash
   od -An -t d8 -j 36 -N 8 node_0/raft_meta.bin
   ```

4. Take the node with the highest number. A leader records an entry as applied before it answers, so this node has every acknowledged row.
5. Read its rows. `(wal/wal-db-recover dir)` returns them and changes no file. Write them to a new cluster with new directories. **Give the new cluster other ports**, or make sure that no old node ever starts again: nodes don't notice that a request comes from another cluster, and rows get lost then. It has the same limits as the old one, so this helps as far as the old log held more writes than there are rows.

This program does step 5 for the rows in `node_0` and a new cluster on ports 9101, 9102 and 9103. Build it with `--acr`:

```lisp
(import result :as res)
(import db.types :as dbt)
(import db.store :as st)
(import db.wal :as wal)
(import db.acr_raft_tcp :as rtcp)

;; Write one row, asking the nodes in turn until one has acknowledged it.
(def put-row ((row dbt/DbRow) (i i64)) -> bool (!io !actors)
  (let ((r (rtcp/raft-tcp-client-put "127.0.0.1" (+ 9101 (mod i 3)) 1 row 4000)))
    (match r
      ((res/Ok pr)
       (cond
         ((= (car pr) (rtcp/RAFT-ST-OK)) t)
         ((= (car pr) (rtcp/RAFT-ST-FULL)) (error "the new cluster is full"))
         (t (let ((_ (recv-timeout 50))) (put-row row (+ i 1))))))
      ((res/Err _) (let ((_ (recv-timeout 50))) (put-row row (+ i 1)))))))

;; Write all rows and count them.
(def put-rows ((rows (list dbt/DbRow)) (n i64)) -> i64 (!io !actors)
  (if (null rows) n (let ((_ (put-row (car rows) 0))) (put-rows (cdr rows) (+ n 1)))))

(def main () -> i64 (!io !fs !fs-ro !try !actors)
  (match (wal/wal-db-recover "node_0")
    ((res/Err e) (error (dbt/db-err-msg e)))
    ((res/Ok snap)
     (let ((n (put-rows (st/db-pk-range snap 1 (dbt/DB-I61-MIN) (dbt/DB-I61-MAX) -1) 0)))
       (print (cat (str n) " rows are in the new cluster"))
       0))))
```

### Native Binary `ALNR` v1 RPC Server & WAL Group Commit (`db.acr_alnr_srv`)

`acr_alnr_srv.aln` serves AlienDB to network clients without SQL text or the PostgreSQL wire protocol:
- **Framing**:
  - Every request and reply starts with a 13-byte little-endian header (`"ALDB"`, `u32` body length, `u8` opcode, `u32` request id) with a 1 MiB body cap enforced before accumulation; replies echo opcode/id and lead with a status byte (`0` OK, `1` not found, `2` invalid, `3` rejected, `4` unavailable/uncertain, `5` response too large).
  - Keys, deltas and sums are canonical signed 61-bit integers; trailing bytes and unknown nested opcodes are rejected before anything reaches storage.
- **Opcodes**: `PING`, `GET`, `PUT`, `DEL`, `RANGE` (up to 4,096 rows), AQL `SUM >=` (`aq/aql-sum-ge`), the 4-write `TRANSFER` (account, branch, teller, history), `BATCH`, `CHECKPOINT`, sync mode and `STATS` (commits, batches, active clients, mode, max batch).
- **`OP_PIPELINE` (opcode 12)**: one exchange carries a `u32` count of `(u8 opcode, u32 size, body)` entries for opcodes 1..8; the reply repeats that layout with status-prefixed sub-bodies in request order.
  - Entries are independent transactions and reads observe earlier successful writes; consecutive writes share one WAL flush, and reads or malformed sub-bodies act as ordering barriers, not pipeline-wide rollbacks.
  - Nested pipelines and control opcodes are rejected, an invalid envelope executes nothing, and an oversized sub-reply becomes status `5` (Lean section 24).
- **Group commit**:
  - One `DiskDb` owner actor processes requests in mailbox order and commits each drained group in one WAL write; with `fsync` every group ends in one `fdatasync` before any reply, while `async` acknowledges after the OS append and runs a periodic `fdatasync`.
  - Application errors in one request never discard the other valid requests of its group, and an uncertain I/O error fences the handle. Request ids are correlation only: never blindly retry an uncertain non-idempotent write.
- **TLS**: `rpc/alnr-srv-dispatch` adapts a complete authenticated payload to an `acr_mtls` listener (TLS 1.3 with a pinned server key and a client PSK); the caller authenticates and authorizes every operation.
- Verified live by [`tests/db/acr_alnr_srv_w10_test.aln`](../tests/db/acr_alnr_srv_w10_test.aln) (`--acr`); benchmarked against PostgreSQL 17.2, with separate pipeline and mTLS arms, in [section 11](internals/db-internals.md#alnr-v1-rpc-vs-postgresql-172-tpcb-1-rtt--6-rtt).

### Multi-Process Distributed `ALNR` Cluster (`db.acr_dist_alnr`)

Every shard replica is an independent OS process (the same binary started with `--dan-node`, routed by `da/dist-alnr-child-p`) with its own durable `DiskDb` WAL directory and TCP port:
- **Nodes (`db.acr_dist_alnr_node`)**: a node owns one contiguous route-key interval (the key itself, or a 30-bit mix in hash mode); every mutation, including its ownership sequence bump, is one WAL transaction.
  - A primary ships each committed mutation to its followers as a `REPL` frame and acknowledges only after a strict majority of its replica group holds it. After a failover or a membership change that isn't enough to keep the write ([known problems](#known-problems-acknowledged-writes-can-be-lost)). Reply status `6` means not owner, `7` migrating and `8` not primary.
- **Sessions and routing**: `da/dist-alnr-session` keeps persistent TCP sessions and a routing view rebuilt from `HEALTH` replies, so ownership changes from splits, merges and failover are discovered, never assumed. Point calls are `da/dist-alnr-put` / `-get` / `-del` / `-range` / `-agg-sum`.
- **2PC**: `da/dist-alnr-transfer` sends amounts. The primary participant checks the debit in `COMMIT_LA`; `PREPARE` carries the
  credit to the other shard, and a transfer within one shard needs none. The coordinator records the
  commit decision durably on the primary participant (presumed abort); it returns
  `TxCommitted`, `TxAborted` or `TxInDoubt`, and `da/dist-alnr-recover` resolves every
  in-doubt prepare after crashes (Lean section 26 in `AlienDbSafety.lean`, frozen under
  `debt:uncoupled` in `proof_value.lock`, models the untagged single-attempt recovery and
  quorum invariants; tagged replay, fences and `TXSTATUS` re-read are verified in `w12`).
  - Shards name each attempt by `(txid, tag)`. The 44-bit tag (`1..2^44 - 1`, derived from
    monotonic ns modulo `2^44 - 1`, which wraps after ~4.9 hours, and stepped per re-route)
    travels in the primary reference (`gid + 65536 * tag`, see `dan-prim-ref`) of `PREPARE`,
    `COMMIT_LA` and `TxInDoubt`. A node refuses to start with a group id outside `0..65535`.
  - A repeated `PREPARE` or committed `COMMIT_LA` is idempotent only when `prim`, the 61-bit
    digest and the exact canonical ordered write set match (otherwise status `2`), and
    `COMMIT_LA` verifies `dan-prim-gid` equals the node's own `gid`.
  - `ABORT(txid, tag)` rejects explicit tags outside `0..2^44 - 1` (status `2`) before
    touching table 4. For `tag >= 1`, it drops matching staged intents (without fencing on a
    secondary while intents are staged; fencing on the primary or when no intents match),
    stores up to 30 distinct aborted tags per `txid` as tag-scoped abort fences so retries
    under fresh tags succeed, and on the 31st distinct aborted tag returns retryable status
    `4` if another tag is staged or otherwise falls back fail-closed to a wildcard tombstone
    (`d = 0`, which `PREPARE`, `COMMIT` and `COMMIT_LA` all refuse). If the same `txid` is
    reused in opposite directions across two groups that both saturated all 30 fence slots,
    `ABORT` on both primaries returns status `4` until an operator verifies neither side
    committed and sends `ABORT(txid, tag)` directly to one secondary (safety and balances
    remain preserved).
  - 16-byte `ABORT(txid, 0)` is strictly scoped to pre-tag (`tag == 0`) rows: it refuses
    with status `3` only on a pre-tag commit, drops only staged `tag == 0` intents, never
    touches live `tag >= 1` intents, and writes no table-4 tombstone. Legacy 8-byte
    `ABORT(txid)` returns `3` on any commit, refuses with retryable status `4` if any live
    `tag >= 1` intent is staged, and otherwise drops staged `tag == 0` intents and writes
    the wildcard tombstone `d = 0`.
  - Table-4 commit records (canonical ordered write-set bytes) and abort fences/tombstones
    are retained across WAL checkpoints for idempotent replay and late-message fencing, so
    checkpoint size grows linearly with committed/aborted transactions (at most 30 fence
    rows per `txid`).
  - **Upgrades**: stop all coordinators, reapers and replicas and upgrade them together.
    Nodes refuse an untagged `PREPARE` or `COMMIT_LA` (status `2`), legacy 8-byte `COMMIT`
    applies only pre-tag (`tag == 0`) intents (and matches only `d == 1` pre-tag commits)
    and returns `1` on tagged (`tag >= 1`) intents or tagged commits (never applies another
    attempt's staged writes), legacy 8-byte `ABORT` refuses live tagged intents (status `4`)
    and otherwise fences all attempts, 16-byte `ABORT(txid, 0)` affects only pre-tag rows,
    legacy 8-byte `TXSTATUS(txid)` matches any committed tag and is retained only for
    pre-tag upgrades (new coordinators and reapers always send 16-byte `(txid, tag)`), and
    replicas of one group must compute the same digest. Stored pre-tag rows remain readable
    and count as tag 0.
  - A primary without an attached majority answers `TXSTATUS`, `ABORT` and `COMMIT` of its
    own decisions with status `4`; prepares stay in doubt until a majority returns or
    failover settles them.
- **Search**: `da/dist-alnr-vec-search`, `da/dist-alnr-fts-search` (a statistics round, then globally normalized BM25 scoring) and `da/dist-alnr-hybrid` (RRF) fan out in parallel and merge at the coordinator; `dist-alnr-oracle-*` give single-node reference answers for tests.
- **Elasticity and faults**: `da/dist-alnr-split` / `da/dist-alnr-merge` copy the moved interval, freeze it, ship the rest and hand it over; `da/dist-alnr-kill9`, `-restart` and `-promote` drive failover.
- **Interrupted moves**: a move is a transaction that its destination decides. Both shards keep a durable record of the open move and, for good, its decision (one table-4 row per move). A record and a decision count for one move only: its name, its source, its destination and its interval.
  - `MIG_COMMIT` commits only if the destination holds the row count and KV sum of the frozen source. When a step fails, also when the destination refused the reservation, the destination is asked: it records an abort or confirms a commit, each with a majority. `Ok` means that this very move has committed and that the source has dropped the interval.
  - A frozen source thaws only after that, for whoever asks. `MIG_ABORT` has to say that the abort is recorded at the destination; without it the source answers `7` and stays frozen. That a coordinator says it never sent `MIG_COMMIT` is no proof, because a message can arrive late or twice. So a destination that is lost between the freeze and the commit keeps the interval out of service until it, or a replica that took over, answers. The coordinator asks for about 2 s, then returns an error.
    - `in doubt: ...`: nobody could tell yet, and the source is frozen.
    - `committed, but the source still holds the interval: ...`: the destination has it, and the source has not dropped its copy.
    - `undone, but the destination could not be told ...`: no commit of this move can come, because the source was never frozen for it. The source has recorded the abort and serves the interval, unless another move has frozen it or taken it over since.
    - `undone, but the destination still has a record of it: ...`: the same, and the destination refuses other moves until recovery.
    - An error without `run dist-alnr-move-recover` means that nothing of this move is left at either shard: it was undone, or it never began (`unknown group`, `interval is not a movable edge`, `the system gave no random bytes, ...`). Another move can have done or begun the same at that moment. Then the error says `another move is open there`, `another move has brought the interval to the destination`, or both; if the coordinator of an open one is gone, run `da/dist-alnr-move-recover`.
  - A move can also return `Ok` while the destination still has its record, when only `MIG_CLOSE` got lost. Then the destination refuses the next move with status `3` until recovery.
  - **Names of moves**: for each move, the coordinator draws 16 random bytes from the system once. They are in every message, record and decision of the move, the same in repeated messages, and are always compared as a whole. So no two moves have the same name (2^32 moves: a chance of about 2^-65), no shard has to remember which names are used, and a commit that the destination confirms is always one of this very move.
    - Random names protect against accidents, not against forgery. Whoever can send messages to the shards can also commit or abort a move that it knows the name of. Only coordinators and shards may reach the ports of a cluster: use mTLS or a closed network.
    - A shard that loses its data also loses its decisions. When the destination is set up again with an empty directory after its commit and before the source has dropped the interval, the commit is gone together with the moved rows. Recovery then undoes the move at the source, which still has its rows; writes that the destination acknowledged since are lost.
    - A shard of an older version refuses the messages of this one with status `2`, and the other way round.
  - Meanwhile the interval has at most one shard that serves it. If the destination owns it, clients find it there after a routing refresh. If not, or if it is down, point writes return status `7` and `da/dist-alnr-get` returns `nil`.
  - `RANGE`, aggregates and searches over all shards fail while the source of an open move is frozen, or while a destination that has an interval of its own holds a reservation. A reservation at an empty destination doesn't stop them.
  - `da/dist-alnr-move-recover` is the way out, also after a coordinator died: it settles every open move and returns `(finished, undone, left)`.
    - `left` is 0 only when all of this holds; else run it again later. `da/dist-alnr-move-report` does the same and returns a text for each thing that is left, with the number of the group, port or move.
      - Each group has answered through its primary, with a majority of its replicas that acknowledged this very question. The question is a write that changes nothing, so a replica that is down at that moment has to rejoin afterwards. It takes a number in the log of 4,096 entries, so a recovery that runs again and again can make the cursor of an old change stream too old.
      - No port of the list is unexplained. A port that doesn't answer is explained when a group that answered has it as a replica. After a promotion, a group that never changed its members doesn't know the port of the dead primary: take it off the list, or let that replica rejoin.
      - No move is open.
      - The groups that answered have every key exactly once. Else a group is missing on the list, or keys have no owner or two. Open the session for the mode of the cluster (by hash or by range), which says where the keys end.
    - Give the session the ports of all replicas of all shards. A shard without keys that is on no list, and that no open move of another shard names, can't be missed.
    - Recovery is safe beside a running move, which it may undo.
  - The destination remembers a move until the source has dropped or thawed the interval (`MIG_CLOSE`), so a source that is down is not forgotten.
  - A shard with an open move refuses every other move with status `3`. A copy that has not frozen its source yet is no open move there: another move from the same source takes its place, and the first one fails and is undone.
  - **Upgrades**: finish or undo moves before stopping an older version, because this one can't settle them. A version without `da/dist-alnr-move-recover` kept no record. A source that it left frozen is counted as `left` and stays frozen, because nothing says which shard has the interval.
- Verified by the live Jepsen-style [`tests/db/distributed/w11_dist_alnr_jepsen_test.aln`](../tests/db/distributed/w11_dist_alnr_jepsen_test.aln) (real `kill -9` of shard processes) and, for interrupted moves, [`dist_alnr_move_test.aln`](../tests/db/distributed/dist_alnr_move_test.aln); benchmarked in [section 11](internals/db-internals.md#multi-process-distributed-alnr-scaling--keep-alive-mtls-pool).

### Pipelined Group Commit, Paged Moves, Follower Rejoin & Keep-Alive mTLS Pool (`acr_dist_alnr*`, `db.acr_alnr_client`)

- **Shard group commit**:
  - Connection workers forward every buffered frame as one batch; the owner plans queued writes against a virtual snapshot and appends them in one WAL write.
  - On the `fsync` tier without followers, a syncer actor runs `fdatasync` while the owner keeps appending, pure reads serve from the last durable snapshot, and write replies wait for a covering `fdatasync` (fail-stop status `4` on error). Replicating primaries batch with a 100 us window and ship one `REPL` burst.
- **Last-agent 2PC**: `COMMIT_LA` checks, applies and records the decision at the primary participant in one durable transaction; delta writes need no read round, and abort tombstones fence a late `PREPARE` or `COMMIT_LA` against recovery and the reaper.
- **Online moves and rejoin**:
  - `da/dist-alnr-move-paged` copies a range in 256 KiB cursor pages with dirty-key tracking and delta sync; the destination verifies the `(rows, KV sum)` checksum before it takes ownership.
  - `da/dist-alnr-rejoin` pins a primary snapshot, installs it on a restarted follower, and
    replays the WAL tail (`da/dist-alnr-wait-followers` awaits attach);
    `da/dist-alnr-reap-online` resolves aged in-doubt prepares under live 2PC traffic. A
    primary whose WAL is full refuses writes with status `4`, so its prepares stay in doubt
    until it can write again.
- **Keep-alive mTLS pool ([`db.acr_alnr_client`](../lib/db/acr_mods/acr_alnr_client.aln))**:
  - `alnr-pool-open` with `alnr-pool-mtls-cfg` holds one TLS 1.3 session per slot (pinned Ed25519 key, PSK proof once per connection) for `alnr-pool-call` and `alnr-pool-pipeline`; `alnr-mtls-srv-start` is the matching keep-alive server adapter.
  - Requests that provably did not execute reconnect automatically; uncertain outcomes are reported without blind retry (20 connect/`PING`/close cycles verified with zero descriptor growth).
- Verified by
  [`tests/db/w12_dist_rejoin_mtls_test.aln`](../tests/db/w12_dist_rejoin_mtls_test.aln),
  Lean section 31 (frozen `debt:uncoupled` design model of pipelined sync and the untagged
  single-attempt 2PC protocol), and 400 live-cluster chaos-swarm trials; benchmarked in
  [section 11](internals/db-internals.md#multi-process-distributed-alnr-scaling--keep-alive-mtls-pool).

### Async Fast Path, Rolling Membership & Snapshot-Stream Rejoin (`acr_dist_alnr*`)

- **Zero-wait async fast path**: on the buffered (`async`) tier, a primary without followers commits each batch directly against the committed snapshot (one in-memory execution, one buffered WAL append, zero commit window) and replies immediately.
  - The `fsync` tier keeps coalesced group commit with `fdatasync` before every ack, and client sessions skip per-call liveness probes within 2 ms of the last reply.
- **Durable membership (table 6)**:
  - One row stores the group's epoch, replica count, and member ports. `OP_ADD_REPLICA` (62) and `OP_REMOVE_REPLICA` (63) carry expected epoch, target port, and new member set as ordinary replicated writes that bump the epoch and shift the quorum base without pausing writers.
  - Stale epochs fail with status `3`, idempotent repeats answer `0` without bumping epoch, and the primary attaches or streams snapshots only to member ports.
- **Coordinator**: `da/dist-alnr-remove-replica` removes a failed or decommissioned replica, `da/dist-alnr-add-replica` spawns and joins a fresh follower with an empty directory, and `da/dist-alnr-members` reports epoch, replica count, ports, and installed snapshot chunks.
  All nodes of a group and the coordinator must run the same version; stop the group before replacing the executable.
- **Snapshot-stream rejoin (`OP_SNAP_CHUNK`, 64)**:
  - A follower past the 4,096-entry replication log pins the primary snapshot (`REJOIN` stage 0) and pulls tables 1, 2, 3, 4, and 6 in CRC32C-checked `<= 64 KiB` cursor chunks (retrying a bad CRC up to 3 times).
  - Installs are idempotent and hold seq at 0 until the final ownership row lands, after which the primary replays the WAL tail and attaches the follower to quorum. A replica with seq 0 can still be promoted when no better one is reachable ([known problems](#known-problems-acknowledged-writes-can-be-lost)).
- Verified by [`tests/db/distributed/w13_dist_aql_membership_test.aln`](../tests/db/distributed/w13_dist_aql_membership_test.aln) (live `rf = 3` writers, follower `kill -9`, `REMOVE_REPLICA`/`ADD_REPLICA`, snapshot-stream rejoin past WAL retention, leader `kill -9` failover, exact `SUM`/`COUNT` durability, and stale-epoch fencing).

### Live Multi-Shard Change Streams (`db.acr_dist_stream`)

The opt-in `db.acr_dist_stream` streams committed KV mutations from every shard of a multi-process `db.acr_dist_alnr` cluster through one `db.acr_dist_aql_alnr` session (plaintext TCP or keep-alive mTLS, every shard polled in parallel):
- **`CDC_SINCE` (72)**: given a cursor seq and max count (`ds/dist-stream-max-seqs`, 4,096), a shard primary reads committed mutations `(seq, op, key, value)` and high-water seq from its replication log without blocking writers (including 2PC rows). Replicated primaries answer `CDC_SINCE` only with a majority attached, but a new stream takes its start from `HEALTH`, which doesn't need one; non-primaries refuse.
- **`DistChangeStream` API**: `ds/dist-stream-open` starts from high water and `ds/dist-stream-resume` resumes from saved `(group id . seq)` watermarks; `ds/dist-stream-poll` returns per-shard ascending `DStreamEv` events.
  - Manage lifecycle with `ds/dist-stream-watermarks`, `-high-water`, `-groups`, and `-close`, or push `SEvents` batches to a subscriber actor via `ds/dist-stream-subscribe` / `-unsubscribe`.
- **Delivery**: each poll returns the events after the position of the shard, in ascending order. The number belongs to a log entry: a transaction with two rows gives two events with the same number, and an entry such as `PREPARE` moves the position without an event. After a failover, events can be missing ([known problems](#known-problems-acknowledged-writes-can-be-lost)). Watermarks advance as far as the poll has read, also when it delivers nothing; failed or leaderless shards rediscover the new primary from `HEALTH`, where the numbering need not go on without gaps or repeats, while cursors outside the 4,096-seq window fail closed with a gap error.
- **Measured** ([`results_dist_aql_w13.json`](../bench/db/results/results_dist_aql_w13.json)): 4 shards, 4 writers, `4,000/4,000` events delivered exactly once (0 duplicates), `32,785` events/s, publish to receive **p50 261 us**, p99 `14,010 us`.
- Verified by [`tests/db/distributed/w14_dist_join_stream_test.aln`](../tests/db/distributed/w14_dist_join_stream_test.aln) (mTLS stream + 4x3 `fdatasync` failover resume), Lean section 42, and 700 chaos-swarm trials.

---

## 8. AlienQL (AQL) Query Engine, Distributed AQL & SQL Rendering

AlienDB executes AlienQL only. Queries are typed Alien values (`aq/AqlPred`, `aq/AqlPlan`) evaluated directly over immutable `DbSnap` snapshots; there is no SQL parser, no SQL executor and no PostgreSQL wire server.

### AQL Engine (`db.aql`) & Composite Indexes (`db.cidx`)
- **Access paths**: `aq/aql-pk`, `aq/aql-pk-range`, `aq/aql-idx-eq` / `aq/aql-idx-range` (hash and ordered secondary indexes) and `aq/aql-cidx-seek` / `aq/aql-cidx-prefix` / `aq/aql-cidx-range` over a `cx/Cidx` composite index. Rows are the snapshot's own `(vec DbVal)` value vectors (zero copy).
- **Composite indexes**:
  - `cx/cidx-of-snap` builds a persistent `(a, b, ...)` index whose keys use an order-preserving, NUL-free encoding (exact IEEE-754 `f64` order with `-0.0 == +0.0` and `NaN` last, sign-correct 61-bit integers, escaped text and bytes).
  - `cx/cidx-put` enforces `UNIQUE` (NULL tuples exempt) and `cx/cidx-maintain` replays staged `TxnOp`s.
- **Pipeline**: `aq/aql-filter` / `aq/aql-where` with SQL three-valued logic (`AqlEq` ... `AqlBetween`, `AqlIn`, `AqlIsNull`, `AqlAnd` / `AqlOr` / `AqlNot`), `aq/aql-project`, stable `aq/aql-order-by`, `aq/aql-limit`, `aq/aql-distinct`, `aq/aql-top-k`.
- **Aggregates**: `aq/aql-agg` (`COUNT(*)`, `COUNT`, `SUM`, `MIN`, `MAX`, `AVG`; integer sums are exact and fail with `DbErrRange` past 61 bits, real sums are Neumaier-compensated), `aq/aql-agg-merge` for distributed partials, `aq/aql-agg-group`, and the columnar SIMD `aq/aql-sum-ge`.
- **Windows**: `aq/aql-win-row-number`, `aq/aql-win-rank`, `aq/aql-win-dense-rank`, `aq/aql-win-running-sum` (overflow-checked), `aq/aql-win-moving-avg` and `aq/aql-win-lag-lead` over sorted partitions.
- **Joins**: `aq/aql-hash-join` (O(N+M)) and `aq/aql-sort-merge-join`, `INNER` / `LEFT`, multi-key, with `-0.0 == +0.0` and NULL / `NaN` keys never matching; both return the same multiset.
- **Plans & materialized views**: `aq/aql-run` evaluates an `AqlPlan` tree (scan, ranges, filter, project, order, limit, distinct, hash / merge join, group); `aq/aql-matview-create` / `-refresh` / `-query` / `-drop` keep precomputed results with advisory `aq/aql-matview-stale-p`.
- **Multimodal ([`db.aql_multi`](../lib/db/aql_multi.aln))**: `am/aql-vec-knn`, filtered `am/aql-vec-knn-where` (adaptive HNSW), exact `am/aql-vec-exact`, `am/aql-fts` (BM25), `aq/aql-rrf` / `am/aql-hybrid` (Reciprocal Rank Fusion), `am/aql-jsonb-contains` / `am/aql-jsonb-path-eq`, and `am/aql-graph-1hop` / `-2hop` / `-bfs`.
- Verified by [`tests/db/aql_engine_w10_test.aln`](../tests/db/aql_engine_w10_test.aln) (`--strict-types -O2`).

### Distributed AQL over Live `ALNR` Shards (`db.acr_dist_aql_alnr`)

This opt-in module runs typed AQL over the KV table `(id, val, ver)` of a live multi-process `db.acr_dist_alnr` cluster (never imported by core or lite modules). Shards evaluate pushdown ([`db.acr_dist_aql_push`](../lib/db/acr_mods/acr_dist_aql_push.aln)), and every result matches the single-node reference `daq/dist-aql-oracle-*` over the union of rows:

- **Sessions**: `daq/dist-aql-open` spawns one shard client actor per replica with a keep-alive TCP or mTLS (`DaqTls`) connection. Rounds issue requests to all primaries in parallel and retry on a refreshed `HEALTH` view if a shard is migrating (`7`), no longer primary (`8`), or unreachable.
- **`daq/dist-aql-scan`**: `SELECT * WHERE id BETWEEN lo AND hi AND pred ORDER BY id LIMIT n` via `SCAN_FILTER` (65), returning `<= n` rows per shard in `<= 4,096`-row cursor pages merged in pk order.
- **`daq/dist-aql-agg`**: `COUNT(*)`, `COUNT`, `SUM`, `MIN`, `MAX`, and `AVG` (optionally `GROUP BY floor(col / width)`) via `AGG` (66); shards return mergeable per-group partials matching `aq/aql-agg-group` / `aq/aql-agg`.
- **`daq/dist-aql-topk`**: `ORDER BY keys, id LIMIT k` via `TOPK` (67), k-way merged at the coordinator to match a global sort + `LIMIT k`.
- **`daq/dist-aql-rrf`**: pushes multiple rankings to every shard in one round, merges globally per ranking, and fuses via Reciprocal Rank Fusion (`1 / (k + rank)`, ties by pk).
- **mTLS**: `daq/dist-aql-tls-new` and `daq/dist-aql-tls-write` write `<cluster base>/mtls.cfg` (`0600`) with an Ed25519 identity and PSK before `da/dist-alnr-launch`. Children routed to `daq/dist-aql-node-main` expose a keep-alive TLS 1.3 front end on the 4th `READY` port (`da/danproc-tport`).
  - **Config file**: the writer makes the check that the shards make (`daq/dist-aql-tls-read`) before it touches the disk: at most 65,536 bytes, 4 lines, an Ed25519 certificate, a 32-byte seed whose public key is the one in the certificate, a 32-byte PSK, and a peer id of 1 to 255 bytes without spaces or control characters. It creates a missing base with mode `0700`, fills a new `0600` file, syncs it, renames it into place and syncs the base. It also syncs the parent of every new directory where the parent can be read. A failure before the rename keeps the old config, and the writer tries to remove the temporary file. Umasks such as `0000`, `0022` and `0077` all give these modes. The writer refuses when a umask that takes rights from the owner, such as `0277`, keeps the file from getting `0600` or a new base from getting `0700`.
  - **Refusals**: a refused config or base raises, and a shard then does not start.
    - The base path must not be empty or have a `.` or `..` segment.
    - The base must not be a symlink (even a dangling one), another user's, or give group or others write access (read access is fine). Shards check this for plaintext clusters too, because whoever can write the base can also remove `mtls.cfg`. A missing base, or a safe base without `mtls.cfg`, means plaintext only.
    - `mtls.cfg` must be a regular file of the same user that group and others cannot access.
  - **Trusted parents**: only the base itself is checked. Every directory above it must be trusted, because whoever can write one of them can replace the base.
  - **`/proc`**: both sides read their user id from the owner of `/proc/self`. Without a mounted `/proc` they refuse every existing base.
  - **Upgrading**: run `chmod 0700 <base>` and `chmod 0600 <base>/mtls.cfg` on deployments with looser modes. A base created as `0775` by the old version under umask `002` is now refused at launch, restart, rejoin, and add-replica; check `mtls.cfg`, then run `chmod 0700 <base>`. `da/dist-alnr-launch` creates missing parents, base and node directories with mode `0700` regardless of umask, keeps an existing safe base unchanged (for example `0755`), tightens an existing non-writable caller-owned non-sticky node directory to `0700`, and refuses empty paths, `.` or `..` segments, the root directory, symlinks (live or dangling), non-directories, foreign owners, sticky directories, group- or other-writable directories, and existing bases lacking `u+rwx` (GNU `stat` is required; macOS was not tested). Only the error message for the base names `mtls.cfg`; the node directory message only says `chmod 0700 <dir>`.
- Verified by `tests/db/distributed/w13_dist_aql_membership_test.aln` (9 query shapes across 4 live shards over TCP and mTLS, wrong-PSK and unknown-peer rejection, config file refusals and I/O failures, zero descriptor growth across 10 mTLS cycles); benchmarked in [section 11](internals/db-internals.md#distributed-aql-pushdown-joins-secondary-indexes--change-streams).

### Distributed AQL Joins & Secondary-Index Scatter-Gather (`db.acr_dist_aql_join`)

The opt-in `db.acr_dist_aql_join` runs over `daq/DaqSess` (never imported by core or lite modules) with three shard opcodes matching single-node `dj/dist-aql-oracle-*` semantics (`probe ++ build`, `NULL`/`NaN` non-matching, `LEFT` NULL padding, pk-ordered cursor-paginated replies):

- **`dj/dist-aql-broadcast-join` (`BJOIN`, 69)**: ships a compact build relation (`dj/dist-aql-build-norm`) to every primary for local hash join (`INNER`/`LEFT`) and k-way merges in pk order (fails closed with `nil` if the build relation exceeds one frame).
- **`dj/dist-aql-copart-join` / `dj/dist-aql-copart-agg` (`CJOIN`, 70)**: shard-local join of KV rows with the co-partitioned document table on `id` (zero shuffle); `copart-agg` pushes down `COUNT`, `SUM(val)`, and body bytes with fail-closed 61-bit overflow checks.
- **`dj/dist-aql-sec-idx-eq` / `dj/dist-aql-sec-idx-range` (`SIDX`, 71)**: `val = v` or `lo <= val <= hi` via each shard's lazily built sorted `(val, pk)` index over the committed snapshot, merged in pk order.
- Verified by `tests/db/distributed/w14_dist_join_stream_test.aln` (4 shards over TCP and mTLS), Lean section 41, and 700 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#distributed-aql-pushdown-joins-secondary-indexes--change-streams).

### Cost-Based Optimizer (`db.aql_opt`)
- **Statistics**: `ao/aql-analyze` gathers the row count and, per column, distinct non-null values, nulls, extrema and at most sixteen equi-depth buckets. `ao/aql-opt-catalog` binds statistics to one exact immutable `DbSnap`, so indexes and estimates cannot drift; `ao/aql-opt-add-composite` builds a composite index from the catalog's own rows.
- **Planning**: `ao/aql-opt-plan` takes relations with local predicates, join edges and a projection, picks access paths (PK, secondary, composite or scan) and an inner-join order by estimated cost (relative page and tuple work, not time), and `ao/aql-opt-execute` runs the plan through `db.aql`. Results are unordered bags unless the caller orders them.
- **Explain and render**: `ao/aql-explain` returns the plan tree (node, estimated rows, cost, index, children) without executing it; opt-in `am/aql-opt-render-sql` (`db.aql_multi`) delegates parameterized SQL generation to `sql_render` and never executes SQL.
- **Multimodal (`db.aql_multi`)**: `am/aql-opt-vector` builds a verified bitmap for narrow filters and uses adaptive HNSW traversal for broad ones; `am/aql-opt-fts` uses the BM25 inverted index.
- Plan equivalence is modeled in Lean section 27; benchmarked in [section 11](internals/db-internals.md#cost-based-optimizer-copy-on-write-branching--agent-memory).

### O(1) Copy-on-Write Branching & Time Travel (`db.branch`)
- `br/branch-create` starts a branch at a root and time. `br/branch-fork` shares the persistent root and history without traversing or copying either. See the [fork timings at two table sizes](internals/db-internals.md#cost-based-optimizer-copy-on-write-branching--agent-memory).
- `br/branch-commit` appends a monotonically numbered revision with a caller-supplied LSN and timestamp (branch-local), and the previous branch value stays valid.
- `br/branch-as-of` returns the historical `DbSnap` at or before an LSN for ordinary read-only AQL; `br/branch-revision-as-of` returns the revision itself.
- `br/branch-diff` computes an exact row-only diff (`Inserted`, `Updated`, `Deleted`) in table-id then PK order; DDL is not a row change.
- `br/branch-merge` performs a 3-way merge from an explicit common ancestor and returns `Merged` or `Conflicted` with `MergeConflict` rows (table, key, base, ours, theirs); commit the merged root separately. Modeled in Lean section 28.

### SQL Rendering Only (`db.sql_render`)
- `sr/db-render-ddl` renders `TableSchema` to PostgreSQL or SQLite DDL with strict `CHECK` whitelisting; every `CHECK` body is parenthesized, so a bare bool column or `t`/`nil` renders as `CHECK (active)` or `CHECK (TRUE)`.
- `sr/db-render-query` optimizes `QueryAst` via `opt-query-plan` and emits **mandatory parameterized SQL** (`$1` for PostgreSQL, `?1` for SQLite) plus `sr/db-render-explain` (`PkSeek`, `HashIdxSeek`, `OrdIdxRange`, `SeqScan`).
- `sr/sql-quote-ident` rejects control bytes, NUL bytes, empty identifiers, and oversized names fail-closed.
- The rendered text is for external databases and exports; AlienDB itself never parses or executes it.

### 1M Vectors & Zero-Clang AArch64 AOT (`db.vector_1m`)
- **1M vectors (`vector_1m`, `vector_1m_io`) and adaptive filtered HNSW (`vector`)**:
  - `CompactSq8` / `CompactSq2` / `CompactBq1` IVF indexes hold 1,000,000 x 128-d vectors in **133.5 / 42.0 / 26.7 MiB** of index RAM (peak RSS `209-263 MiB` with exact `f32` disk rerank).
  - `hnsw-search-filtered-adaptive` picks an exact SIMD pre-filter scan (selectivity `<= 2%`), an ACORN-style 2-hop expansion (`2%-30%`) or an inline-bitmap beam (`> 30%`); `am/aql-vec-knn-where` (`db.aql_multi`) uses it for predicate-filtered k-NN.
- **Pager write batches**: `pg/pager-put-batch` applies a batch in ascending key order (stable LSD radix sort in `pager_wb`, the last put of a repeated key wins) and merges each run of keys that falls into one cached leaf in one pass, while every key is still WAL-logged as its own record.
- **Zero-clang AArch64 AOT**:
  - [`tests/db/w9_strict_aot_test.aln`](../tests/db/w9_strict_aot_test.aln) (store, `sql_render` `CHECK`, `aql` + `cidx`, `fts`, `jsonb`, `vector` and a 5,000-key file-backed pager with reopen) passes 7/7 sections under `--strict-types -O2` on x86-64.
  - Also passes as an `--target aarch64-linux --bin` ELF under `qemu-aarch64` without any external assembler, linker or C compiler.

### Native SIMD Vector Search & Zero-ETL AlienDW HTAP (`db.vector`, `db.dw_bridge`)

Cross-shard transactions run as `ALNR` 2PC with durable decisions and `da/dist-alnr-recover` ([section 7](#multi-process-distributed-alnr-cluster-dbacr_dist_alnr)).

- **Native SIMD Vector Search (`db.vector`)**:
  - Pure `--caps none --strict-types` `HnswIndex`, `FlatVecIndex`, and `IvfSq8Index` over contiguous `f32-vec` slabs with L2 (`<->`), Cosine (`<=>`), and Inner-Product (`<#>`) metrics, tombstone deletion, filtered hybrid `DbSnap` metadata+vector search, and `AVEC` v1 binary codec.
  - Beats C++ `-O3 -march=native` `hnswlib` v0.8.0 on 10k x 128-d HNSW (**23,528 QPS / 956 ms build** vs `16,866 QPS / 1,274 ms build` at higher Recall@10) and runs **38x-46x** faster than DuckDB 1.1.3 on exact flat SIMD (`10,614 QPS`).
- **Zero-ETL AlienDB <-> AlienDW HTAP ([`db.dw_bridge`](../lib/db/dw_bridge.aln))**:
  - `db-colseg->dw-stripe` and `db-snap->dw-table-fast` hand AlienDB's packed `ColSegment` vectors directly into AlienDW `DwStripe`/`DwTable` (**71.8x-82.7x faster** than row-by-row ingest: `1.48-1.63 ms` vs `117-123 ms` for 50k rows).
  - `htap-actor-*` (with ephemeral-proxy RPC mailbox isolation) streams committed CDC deltas to lock-free analytical snapshots (**178,312 tx/s** OLTP + **1,099 rollups/s** OLAP concurrently with bit-exact checksum parity).

### Opt-In JSONB GIN & Covering Tuples (`db.jsonb_gin`)

- **Containment**: `jsonb-gin-build` indexes leaf path / value and container-type postings over a `(vec Jsonb)`; `jsonb-gin-contains` intersects sorted postings, and `jsonb-gin-has-key` answers key existence. A match is confirmed against the document (`jsonb-contains?`, `jsonb-has-key?`) unless the postings prove it. A proof needs exact index keys (`jsonb-gin-exact-p`), a document not edited since the build, and no array element with several members in the needle, so matches on different elements of one array never combine into a false result.
- **Valid documents only**: documents must come from `jsonb-parse` or `jsonb-from-raw`, which guarantee sorted object keys. `make-jsonb` checks nothing, and an index over invalid documents can return wrong matches.
- **Persistence**: `jsonb-gin-put` and `jsonb-gin-del` return new snapshots that share the base and copy only the affected posting lists.
- **Covering tuples (`JsonbMultiExprIdx`)**: `jsonb-multi-expr-idx-build` (or `jsonb-gin-add-composite-path`) keys documents by a tuple of paths such as `(city, role, active)`; `jsonb-multi-expr-idx-lookup` encodes from JSONB, and `jsonb-multi-expr-idx-lookup-key` takes a prepared key from `jsonb-multi-expr-idx-key` (with numeric canonicalization so `1` and `1.0` match).
- Covered by `tests/db/storage/w12_wal_gin_test.aln`, Lean section 30, and 600 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#fast-kv-wal-relational-wal--opt-in-jsonb-containment).

### Opt-In Agent Memory (`db.ai_memory`)

- **Model**: `mem-new` creates a `MemSpace` for one embedding dimension; `MemItem` rows carry namespace, text, `f32` embedding, timestamp, importance weight, entity ids, and opaque metadata. `mem-put`, `mem-put-batch`, and `mem-delete` publish the relational root alongside HNSW, BM25, and graph indexes with explicit LSNs and clocks.
- **Recall**: `mem-recall` ranks dense, BM25 and 2-hop graph evidence with recency decay (`lambda-per-ms`, future timestamps clamped), optionally scoped by namespace or metadata, in a deterministic `(score desc, pk asc)` order. A candidate pool of `0` selects exhaustive ranking.
- **Episodes**: `mem-fork-episode` is an O(1) copy-on-write fork over `db.branch`; `mem-diff-episode` lists changes and `mem-commit-episode` merges back, returning `MemConflicted` instead of a partial merge. `mem-as-of` reads an earlier revision.
- Covered by [`tests/db/w12_aimem_htap_test.aln`](../tests/db/w12_aimem_htap_test.aln), Lean section 32, and 500 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#cost-based-optimizer-copy-on-write-branching--agent-memory).

### Opt-In Live HTAP CDC (`db.dw_live_bridge`)

- `live-open` builds an AlienDW table from one `DbSnap` table. Each signed 512-PK range owns one immutable columnar stripe with zone maps.
- `live-apply-ops`, `live-apply-snap` and `live-apply-wal` apply a committed micro-batch (inserts, updates and deletes) and repack only the touched ranges; the next snapshot must advance the LSN and transaction id strictly. `live-query-exact` runs AlienDW AQL on the live table, and `live-watermark` reports the applied LSN.
- `COUNT` / `SUM` / `MIN` / `MAX` parity with a full `dw-db-ingest-snap` rebuild is checked by 500 chaos-swarm trials and proved for `COUNT` / `SUM` in Lean section 32.

### Opt-In Live Zero-ETL HTAP into AlienDW `DwDeltaTable` (`db.dw_htap_delta`)

- **Open**: `htap-delta-open` builds an `HtapDeltaSession` from one `DbSnap` table and its `TableSchema`, packing columns directly (zero `DwVal` boxing) with `DwStrDict` string dictionary encoding (`htap-delta-open-opts` toggles it) backed by AlienDW `DwDeltaTable` ([`lib/dw/htap_delta.aln`](../lib/dw/htap_delta.aln)).
- **Apply**:
  - `htap-delta-apply-batch` ingests a committed `TxnOp` micro-batch with strictly increasing `(tx-id, lsn)`; upserts and deletes suppress replaced rows via exact PK liveness and zone-map pruning.
  - `htap-delta-apply-wal` replays raw `ADBW` bytes through `db.wal/wal-replay`, streaming commits past the watermark, truncating torn tails, and failing closed on corruption, stale epochs, or schema/PK mismatches.
- **Query and compact**: `htap-delta-query-aql`, `htap-delta-query-plan`, and `htap-delta-query-exact` query an O(1) live snapshot (`htap-delta-query-snapshot`); `htap-delta-compact` folds delta stripes into the base while preserving watermark and results.
- Verified by [`tests/db/w13_htap_dw_delta_test.aln`](../tests/db/w13_htap_dw_delta_test.aln), Lean section 38, and 600 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#live-zero-etl-htap-dwdeltatable-multi-shard-cdc--encrypted-backups).

### Opt-In Multi-Shard HTAP Collector (`db.dw_dist_htap`)

- **Open**: `dist-htap-open` (or `dist-htap-open-opts`) takes disjoint `ShardRange`s (`dist-htap-uniform-ranges`), one `DbSnap` per shard, and the `TableSchema`, building one `DistHtapCollector` over an AlienDW `DwDeltaTable` (`db.dw_htap_delta`, `DwStrDict` on by default).
- **Apply**: `dist-htap-apply-shard-batch` accepts out-of-order shard arrivals while requiring each shard's LSN to strictly increase (`dist-htap-watermark` / `-watermarks`) and checking PK range membership. Stale, duplicate, and out-of-range batches fail closed without modifying state.
- **Query and verify**: `dist-htap-query-aql`, `-plan`, `-exact`, and `-snapshot` query the live table; `dist-htap-compact` folds stripes (also automatic past threshold); `dist-htap-rebuild-union` and `dist-htap-verify-parity` cross-check against a full union rebuild.
- Verified by [`tests/db/w14_dist_htap_backup_enc_test.aln`](../tests/db/w14_dist_htap_backup_enc_test.aln) (4- and 8-shard interleaved batches across `DwStrDict`, `i64`, and `f64`), Lean section 43, and 700 chaos-swarm trials; benchmarked in [section 11](internals/db-internals.md#live-zero-etl-htap-dwdeltatable-multi-shard-cdc--encrypted-backups).

### Opt-In Encrypted Backups (`db.backup_enc`, `ADBE` v1)

`db.backup_enc` is pure (`--caps none --strict-types`), running identically on native, mobile, and `wasm32` hosts over [`lib/crypto.aln`](../lib/crypto.aln) and [`lib/crypto_safe.aln`](../lib/crypto_safe.aln) (never imported by core modules; callers perform file I/O):

- **Format**: a 64-byte authenticated header (magic `ADBE`, version `1`, cipher suite, monotonic generation, base LSN, 16-byte salt, chunk size, chunk count, plaintext length, reserved zero), followed by plaintext chunks (64 KiB default, up to 16 MiB) each sealed with a 16-byte tag.
- **Suites**: Suite 1 (`BACKUP-CIPHER-CHACHA20-POLY1305`) uses ChaCha20-Poly1305; Suite 2 (`BACKUP-CIPHER-AES256-GCM-SIV`) uses RFC 8452 AES-256-GCM-SIV for nonce-misuse resistance. Both derive a 32-byte subkey and 12-byte base nonce via HKDF-SHA256 over `"aliendb-backup-v1" || header`.
- **Integrity & anti-rollback**:
  - Chunk nonces XOR the base nonce with the little-endian chunk index, and AAD binds header, chunk index, and final-chunk flag so reordering, duplication, truncation, trailing bytes, or header edits fail closed.
  - All-zero keys and salts fail in constant time, `backup-enc-open` guards chunk-size and length arithmetic against fixnum wrap, and `min-expected-gen` enforces anti-rollback.
- **API**:
  - Payload sealing/opening: `backup-enc-seal` / `-opts` (Suite 1), `backup-enc-seal-siv` / `-opts` (Suite 2), `backup-enc-seal-suite-opts`, `backup-enc-open`, and `backup-enc-parse-header`.
  - Database export/restore: `backup-enc-snap-export` / `-siv` (live `DbSnap` + optional WAL tail) and `backup-enc-snap-restore` / `-with-wal`. Supply a fresh CSPRNG 16-byte salt per backup.
- **Measured throughput**: about **150 MB/s** (`151.6` seal / `140.7 MB/s` open on a 1 MiB Suite 1 payload).
- Verified by `tests/db/w14_dist_htap_backup_enc_test.aln`, Lean section 43, and chaos-swarm trials.

---

## 9. Embedded Mobile & C-ABI (`--lib` for iOS, macOS, Android, Linux)

Compile [`lib/db/embed_mods/embed_c.aln`](../lib/db/embed_mods/embed_c.aln) (or your own `(export-c ...)` module importing `db.*`) with `--lib` to embed AlienDB natively inside Swift, Objective-C, Kotlin/JNI, C, or C++ apps with zero external assembler:

```bash
# Linux x86-64 relocatable .o + deterministic C99/C++ header + Clang modulemap
build/alien --target x86-64-linux --lib -O2 --lib-dir lib \
  --file lib/db/embed_mods/embed_c.aln --out-obj build/alndb_linux.o \
  --emit-header build/alndb.h --emit-modulemap build/module.modulemap

# Apple Silicon macOS / iOS / iOS Simulator Mach-O arm64 .o
build/alien --target aarch64-apple-darwin --lib -O2 --lib-dir lib \
  --file lib/db/embed_mods/embed_c.aln --out-obj build/alndb_darwin.o --emit-header build/alndb.h
build/alien --target aarch64-apple-ios --lib -O2 --lib-dir lib \
  --file lib/db/embed_mods/embed_c.aln --out-obj build/alndb_ios.o --emit-header build/alndb.h

# Android AArch64 ELF64 .o
build/alien --target aarch64-linux-android --lib -O2 --lib-dir lib \
  --file lib/db/embed_mods/embed_c.aln --out-obj build/alndb_android.o --emit-header build/alndb.h
```

From C / Swift / JNI, call `alien_lib_init()` once, invoke exported `alndb_*` functions directly (checking `alien_last_error()`), and tear down cleanly with `alien_lib_thread_detach()` + `alien_lib_shutdown()`.

See [`bench/db/bench_embed_c.c`](../bench/db/bench_embed_c.c) for a complete same-process C harness compiling cleanly under `-O3 -Wall -Wextra -Werror`.

### Pure AQL `wasm32` & ARM64 Edge Library (`db.embed_wasm`)

`embed_wasm.aln` is a pure `--caps none --strict-types` AlienQL library with zero SQL parser and zero JS glue.

It bundles `DbSnap` tables over `db.store`, ordered B+Tree secondary indexes, `ColSegment` SIMD sums, HNSW and flat vector recall, BM25 full-text search and incremental reactive views, exported as `alndb-wasm-*` functions:

```bash
build/alien --target wasm32 --caps none --strict-types -O2 --lib-dir lib \
  --file lib/db/embed_mods/embed_wasm.aln --out-obj /tmp/alndb.wasm
```

[`tests/db/w10_wasm32_test.aln`](../tests/db/w10_wasm32_test.aln) compiles it and checks every export against independent JS ground-truth checksums on Node.js and Bun (each reported as `[SKIP]` when absent).

The same module builds as AOT `--lib` objects for 6 targets (`gzip`; recorded sizes in [`bench/db/results/results_edge_w10.json`](../bench/db/results/results_edge_w10.json)):
- `wasm32-unknown-unknown`: `224.5 KiB` (stripped `--lib --wasm-strip`: `167.6 KiB`)
- `aarch64-apple-darwin`: `195.4 KiB`
- `aarch64-apple-ios`: `198.4 KiB`
- `aarch64-linux-android`: `195.9 KiB`
- `aarch64-linux`: `195.9 KiB`
- `x86-64-linux`: `219 KiB`

### Featherweight Lite Profiles (`db.embed_lite_wasm`, `db.embed_lite_c`)

Both lite profiles import only core modules ([`db.types`](../lib/db/types.aln), `db.store`, [`db.embed_wasm_accounts`](../lib/db/embed_wasm_accounts.aln), and [`db.embed_lite_core`](../lib/db/embed_mods/embed_lite_core.aln), plus [`db.wal`](../lib/db/wal.aln) for C-ABI), shipping zero vector, FTS, JSONB, graph, or SQL-render code:
- **`embed_lite_wasm`**: pure `--caps none --strict-types` `wasm32` library with `DbSnap`, ordered B+Tree secondary index, `ColSegment` sums, packed `alndb_put_batch`, in-Wasm staged builds, and reactive views (10 exports). Size: **32.6 KiB** gzip (`33,387 B` gz / `84,732 B` raw with `--wasm-strip --wasm-compact --wasm-no-eh --wasm-min-pages 16`, `16`-page `1.0 MiB` startup) vs `82.3 KiB` full `embed_wasm` (`219,118 B` raw), **10.08x** smaller than `sql.js`.
- **`embed_lite_c`**: C-ABI profile (PK lookups, B+Tree, `ColSegment`, pure WAL/checkpoint round trip, reactive aggregates) at **177.5 KiB** gzip on arm64 Darwin, **181.5 KiB** on AArch64 Linux, and **193.1 KiB** on x86-64.

```bash
build/alien --target wasm32 --caps none --strict-types -O2 --lib --wasm-strip --wasm-min-pages 16 --lib-dir lib \
  --file lib/db/embed_mods/embed_lite_wasm.aln --out-obj /tmp/alndb_lite.wasm
build/alien --target aarch64-apple-darwin --strict-types -O2 --lib --lib-dir lib \
  --file lib/db/embed_mods/embed_lite_c.aln --out-obj /tmp/alndb_lite_darwin.o
```

### Affine Host-Row Staging (`db.embed_wasm_host_rows`)

`embed_wasm_host_rows` targets hosts that produce rows one at a time in JavaScript. Build it with `--caps ffi` (not `--caps none`):
- `alndb_stage_row(ptr, idx, pk, balance, code)` writes one 24-byte little-endian row into caller-owned linear memory after rejecting null, misaligned and wrapping spans (up to 4 GiB); `alndb_put_staged_batch(ptr, n, thresh)` commits the staged rows into one snapshot and secondary index.
- The module has no Wasm imports and keeps no persistent database roots: only the caller's buffer survives a call. Overflow past 200k rows poisons the batch, and a duplicate PK aborts it atomically (Lean section 33).
- Measured on 10,000 rows with a 16 MiB Wasm nursery: **6.85 ms** vs `19.49 ms` for `sql.js` on Node and **7.55 ms** vs `16.54 ms` on Bun ([section 11](internals/db-internals.md#edge-webassembly-wasm32-vs-sqljs--adbw-v3-wasm-wal)).

### Crash-Safe Portable Wasm WAL (`db.embed_wasm_wal`)

`embed_wasm_wal` lets a browser, edge or mobile host keep a durable log of a Wasm `DbSnap` without giving the module any I/O. It is pure (`--caps none --strict-types`) and builds native or as `wasm32 --lib`:
- **Format (`ADBW` v2 / v3, little-endian)**:
  - 36-byte header (magic, version, caller schema id, generation, base LSN, base length, header CRC32C) plus a mandatory CRC-checked base holding every row (v3 binary snapshots, see [below](#adbw-v3-binary-snapshots-dbembed_wasm_wal)).
  - Followed by one frame per commit (length, opcode `1` put / `2` delete / `3` batch, LSN, header CRC32C, payload, whole-frame CRC32C); separate from `db.wal` v1 and `wal_fast`.
- **Write**: `wasm-wal-init` starts a zero-LSN generation from an empty schema template; `wasm-wal-append-put`, `wasm-wal-append-del` and `wasm-wal-append-batch` encode one commit each with the next consecutive LSN; `wasm-wal-checkpoint` serializes all rows as a new base and keeps the snapshot LSN.
- **Recover**: `wasm-wal-replay` returns the snapshot, the last LSN and the valid byte offset. Only a truncated final append is dropped; any complete corrupt frame, wrong schema id or generation, or LSN gap is an error.
- **Host contract**: serialize writers, append at the returned offset after durably truncating a recovered tail, and acknowledge a commit only after its bytes are durable. A checkpoint writes the new generation to staging, persists and publishes it atomically, and only then deletes the old one.
- Verified by [`tests/db/storage/w13_wasm_wal_test.aln`](../tests/db/storage/w13_wasm_wal_test.aln) (native), [`tests/db/fixtures/w13_wasm_wal_host.cjs`](../tests/db/fixtures/w13_wasm_wal_host.cjs) (real `wasm32 --lib` builds with zero imports on Node 24 and Bun 1.3.11), Lean section 35, and 600 chaos-swarm trials.

### Stripped Release Wasm & Wasm WAL Persistence (`--wasm-strip`)

- **Native release stripping (`--wasm-strip`)**: the compiler omits debug custom sections (`name`) directly during `--wasm-strip --wasm-min-pages 16` builds (modeled in Lean section 40 and differential-checked against plain builds minus debug sections).
- **Sizes** ([`results_lite_sizes_w12.json`](../bench/db/results/results_lite_sizes_w12.json)):
  - `embed_lite_wasm`: **32.6 KiB** gzip (`33,387 B` gz / `84,732 B` raw, `16`-page `1.0 MiB` startup, **10.08x** smaller than `sql.js`).
  - `embed_lite_c`: **177.5 KiB** (`181,807 B`) arm64 Darwin, **181.5 KiB** (`185,875 B`) AArch64 Linux, **193.1 KiB** (`197,712 B`) x86-64.
  - Peak solo linear memory on `sum_ge(50000)` dropped to **193 pages (`12.1 MiB`)** from `2,395 pages` (`149.7 MiB`, **-137.6 MiB**), staying within `<= 1,010 / 1,024` pages across 20x repeated `build_10k_single` + 20x `sum_ge(50000)` (`results_edge_w10.json`).
- **Zero-allocation ingestion fast path**: `embed_wasm_accounts` loads ordered lanes into an empty snapshot when PKs are strictly ascending (falling back to general puts otherwise) and fills `ColSegment` PKs directly (Lean section 40).
- **Persistence vs `sql.js`** ([`results_wasm_wal_w14.json`](../bench/db/results/results_wasm_wal_w14.json)): persisting a 100-row commit appends and `fdatasync`s a `6,228 B` `embed_wasm_wal` delta vs `sql.js`'s `278,528 B` full export (**44.7x** fewer bytes; full timings in [section 11](internals/db-internals.md#edge-webassembly-wasm32-vs-sqljs--adbw-v3-wasm-wal)).

### `ADBW` v3 Binary Snapshots (`db.embed_wasm_wal`)

- **Binary table layout**: `wasm-wal-checkpoint` writes a v3 base with a table count and one section per nonempty table (table id, schema version, codec, row count, payload length).
  - Codec 1 packs PK and schema-order signed `i61` values in 8-byte lanes; codec 0 preserves length-prefixed canonical rows for other column types.
  - Because rows are stored in ascending PK order, `wasm-wal-replay` bulk-loads each table and rebuilds indexes in one pass (empty snapshots still write the 4-byte v2 base; commit frames are unchanged).
- **Compatibility**: v2 logs replay unchanged, while nonempty v3 bases require v3-capable recovery readers (**upgrade every recovery reader before publishing nonempty v3 checkpoints**).
  - Hosts storing headers separately use `wasm-wal-encode-header-version` (version `2` or `3`) and preserve the version alongside base size, LSN, and generation; the 16 MiB budget includes v3 table headers.
- **Measured `ADBW` v3 vs v2** (16 MiB nursery, 9 samples; [`results_wasm_wal_w14.json`](../bench/db/results/results_wasm_wal_w14.json)):
  - **Cold checkpoint reload:** **8.33 ms** vs `97.85 ms` on Node (**11.7x**); **12.24 ms** vs `121.13 ms` on Bun (**9.9x**).
  - **Full reload (1,000 commits + query + torn-tail repair):** **24.48 ms** vs `116.24 ms` on Node (**4.75x**); **26.23 ms** vs `129.27 ms` on Bun (**4.93x**).
  - **Checkpoint publish & codec:** **12.87 ms** (Node, `4.89 ms` single-buffer codec) / **15.53 ms** (Bun, `6.71 ms` codec); size drops from `682,044 B` to `440,064 B`.
  - **100-row commit persistence:** writes `6,228 B` vs `278,528 B` (**44.7x** less write amplification) and runs **3.38x** (Node, `4.24` vs `14.31 ms`) and **3.56x** (Bun, `1.84` vs `6.53 ms`) faster than `sql.js` `db.export()`.
- Covered by `tests/db/storage/w13_wasm_wal_test.aln` and `tests/db/fixtures/w13_wasm_wal_host.cjs`, with frame bounds proved over extracted code in [`AlienDbExtractedProof.lean`](../bench/verify/db/AlienDbExtractedProof.lean).

### Dogfooding Apps (`examples/db/`)

Two self-tested applications exercise AlienDB end to end ([`examples/db/README.md`](../examples/db/README.md)):
- **[`notes_web_app.aln`](../examples/db/notes_web_app.aln)**: an AlienWeb notes service ([`web.router`](../lib/web/router.aln), [`web.server`](../lib/web/server.aln), [`web.html`](../lib/web/html.aln), [`web.types`](../lib/web/types.aln)) backed by `db.pager_schema`, live [`db.embed_reactive_core`](../lib/db/embed_reactive_core.aln) subscriptions, and `POST /api/backup` sealing rows with `db.backup_enc` Suite 2 (AES-256-GCM-SIV).
  - `--self-test` drives live HTTP on an ephemeral port and checks recompute parity, escaping, tamper/key/rollback rejection, fresh-directory restore, and restart durability.
- **[`offline_wasm_app.aln`](../examples/db/offline_wasm_app.aln)** with **[`offline_wasm_demo.mjs`](../examples/db/offline_wasm_demo.mjs)**: an offline-first task ledger built as `wasm32 --lib --caps none --wasm-strip --wasm-min-pages 16` over `db.embed_wasm_wal`.
  - The zero-dependency ESM host only persists bytes (portable to IndexedDB, OPFS, or `localStorage`), tearing tails, recovering committed prefixes, rejecting corruption, checkpointing to new generations, and rejecting stale ones on Node and Bun.
- **CI**: [`tests/db/w15_dogfood_apps_test.aln`](../tests/db/w15_dogfood_apps_test.aln) builds and runs both apps (plus a non-ACR [`db.embed_reactive`](../lib/db/embed_mods/embed_reactive.aln) driver via `--link-exe`, `[SKIP]` without `cc`; Bun `[SKIP]` when absent) requiring exit `0` and `lingering=0`, wired into `make test-db` (82 suites).

```bash
build/alien --acr --strict-types -O2 --lib-dir lib --file examples/db/notes_web_app.aln --out-elf /tmp/notes-app
/tmp/notes-app -- --self-test
build/alien --target wasm32 --lib --caps none --strict-types -O2 --wasm-strip --wasm-min-pages 16 \
  --lib-dir lib --file examples/db/offline_wasm_app.aln --out-obj /tmp/offline.wasm
node examples/db/offline_wasm_demo.mjs /tmp/offline.wasm
```

---

---

## Using AlienDB with Universal AlienMVC (Web, AlienTouch, Desktop & AlienOS)

**[Universal AlienMVC (`mvc`)](mvc.md)** uses AlienDB (`db.types`, `db.store`, `db.storage/DiskDb`, and typed AQL/MVCC queries) as its single storage layer across all four application targets:

- **Web servers ([`mvc.model`](../lib/mvc/model.aln))**: single-writer `DiskDb` (`MvcRepo`) with `O(|ops|)` delta-replicated reader actors, `AmortizedLease`, optimistic `row-ver` CAS, and forward-only migrations ([`mvc.migrate`](../lib/mvc/shell_mods/migrate.aln)).
- **AlienTouch & WebAssembly**: direct `--caps none --strict-types` import of pure `db.store` repositories and `defschema`/`Changeset` codecs for AOT and `wasm32-web` builds (or `alien-mvc gen touch-schema` for `.ambc`).
- **Native Desktop ([`mvc.desktop`](../lib/mvc/shell_mods/desktop.aln))**: one authoritative local `DiskDb` opened explicitly via `disk-db-open-mode` / empty-dir-only `disk-db-create`, executing app writes and local sync metadata (reserved table `65500`) in one atomic `disk-db-exec-txn-checked` transaction.
- **AlienOS ([`mvc.os`](../lib/mvc/os.aln))**: pure `db.store` MVCC tables persisted as compact versioned JSON snapshots (`<= 65,536 B`) through an injected `/app` `FileCap`.

See the **[AlienMVC User Guide](mvc.md)**, **[Alien App Builder Guide](app-builder.md)**, and the 4-platform **[Universal AlienPic](../examples/alienpic/mvc/README.md)** sample sharing [`alienpic_store.aln`](../examples/alienpic/mvc/alienpic_store.aln) across every platform.

For Level 2-4 apps, AlienDB also hosts the restart-durable privacy deny fence and cleanup journal ([`lib/privacy/erasure.aln`](../lib/privacy/erasure.aln), tables `65510..65511`) feeding privacy-filtered AlienDW CDC ([`lib/mvc/shell_mods/warehouse.aln`](../lib/mvc/shell_mods/warehouse.aln)) and Alien-ML ([`lib/mvc/ml.aln`](../lib/mvc/ml.aln)); see the **[Verified Privacy Guide](privacy.md)**.

---

## Technical Internals, Proofs & Full Benchmark Appendix

All deep reference inventories and multi-database scorecards live in **[`docs/internals/db-internals.md`](internals/db-internals.md)** (and [`docs/designs/db/alien-db-design.md`](designs/db/alien-db-design.md)):

- **[Complete 65-Module Map (`28` Core / `37` Opt-In)](internals/db-internals.md#2-module-map)**
- **[Formal Verification, Deterministic Chaos & Differential Fuzzing (434 Public Proofs)](internals/db-internals.md#10-formal-verification-deterministic-chaos--differential-fuzzing)**
- **[Full 7-Database Head-to-Head Benchmark Matrix & Mobile Hardware Results](internals/db-internals.md#11-head-to-head-benchmarks-7-databases--mobile-hardware)**
