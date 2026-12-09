<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-banner-light.svg">
    <img src="assets/alien-db-banner-light.svg" alt="AlienDB: Embedded and Distributed Verified Database" width="440">
  </picture>
</p>

# AlienDB User Guide (`db`)

**AlienDB** (`lib/db/`) is a pure-by-default, formally verified, high-performance database built directly on the Alien language, type system, compiler, Lean 4 verifier, and ACR green-actor runtime. One immutable storage core serves:

- **Embedded workloads** (in-process Linux, macOS, iOS, and Android `--lib` C-ABI native libraries with zero libc/FFI overhead for Alien callers).
- **Distributed backend workloads** (multi-process `ALNR` shard clusters over TCP / mTLS with 2PC, quorum replication and online split / merge, plus 3-process loopback TCP Raft with Tier 2 `fdatasync` WAL).
- **Unified AlienGraph entity-link workloads** (typed Objects, time-ordered Edges, `O(1)` counts, bidirectional inverses, 2-hop traversals, and opt-in SQL rendering through `db.graph_sql`).
- **Native typed network clients** (`db.acr_alnr_srv`: the binary `ALNR` v1 TCP RPC server, one `DiskDb` owner actor with WAL group commit, `OP_PIPELINE` batching, plus an `alnr-srv-dispatch` adapter for `acr_mtls` TLS listeners).
- **Multi-process distributed clusters and live streams** (`db.acr_dist_alnr` + `db.acr_dist_alnr_node`: independent shard processes over loopback TCP with 2PC, quorum log shipping and online split / merge, rolling `ADD_REPLICA` / `REMOVE_REPLICA` membership with snapshot-stream rejoin; `db.acr_dist_aql_alnr`: opt-in distributed AQL scan, `GROUP BY`, top-k and RRF pushdown over plaintext TCP or keep-alive mTLS; `db.acr_dist_stream`: exactly-once multi-shard change streams).
- **Planning and versioning** (`db.aql_opt`: a pure cost-based AQL optimizer; `db.branch`: O(1) copy-on-write database branches with time travel, diff and 3-way merge).
- **Browser, edge and mobile embedding** (`db.embed_wasm`: a pure `--caps none` `wasm32` / ARM64 AQL library with `DbSnap`, B+Tree, `ColSegment`, HNSW, BM25 and reactive views; `db.embed_lite_wasm`: the `84.25 KiB` gzip lite profile built with native `--wasm-strip`; `db.embed_wasm_wal`: an opt-in pure WAL codec with `ADBW` v3 binary checkpoints and torn-tail replay for Wasm hosts).
- **SQL rendering for external databases and exports** (`db.sql_render` emits parameterized PostgreSQL / SQLite DDL and queries from AlienDB schemas and AQL plans; it never executes SQL).
- **Pay for what you use (Wave 12+)**: a 27-module core / lite profile that never imports the 36 opt-in extensions (enforced by `tests/db/w12_lite_import_gate_test.aln`), so an app that only needs tables, indexes and a WAL ships none of the vector, FTS, JSONB GIN, graph, agent-memory or cluster code ([section 2](#pay-for-what-you-use-core-vs-opt-in-modules)).
- **Live Zero-ETL HTAP (Wave 13)**: the opt-in `db.dw_htap_delta` streams committed OLTP micro-batches and ADBW WAL replay into an AlienDW `DwDeltaTable`, so analytical queries see every commit without a rebuild ([section 8](#opt-in-live-zero-etl-htap-into-aliendw-dwdeltatable-dbdw_htap_delta-wave-13)).
- **Maintenance, distributed joins & streams, multi-shard HTAP and encrypted backups (Wave 14)**: the opt-in `db.pager_vacuum` compacts a pager file online ([section 5](#opt-in-online-vacuum-dbpager_vacuum-wave-14)); `db.acr_dist_aql_join` adds distributed joins and secondary-index scatter-gather ([section 8](#distributed-aql-joins--secondary-index-scatter-gather-dbacr_dist_aql_join-wave-14)) and `db.acr_dist_stream` exactly-once multi-shard change streams ([section 7](#live-multi-shard-change-streams-dbacr_dist_stream-wave-14)); `db.dw_dist_htap` merges CDC from many shards into one AlienDW table and `db.backup_enc` seals `ADBE` v1 encrypted backups ([section 8](#opt-in-encrypted-backups-dbbackup_enc-adbe-v1-wave-14)).
- **Leaner builds, faster Wasm reloads, extracted-code proofs and dogfooding apps (Wave 15)**: native `--wasm-strip` release builds bring the lite Wasm to `84.25 KiB` gzip; `ADBW` v3 binary snapshots reload a Wasm WAL checkpoint `8.7x`-`13.2x` faster ([section 9](#adbw-v3-binary-snapshots-dbembed_wasm_wal-wave-15)); 30 Lean theorems now run directly over `alien-lean` extractions of shipped modules ([section 10](#10-formal-verification-deterministic-chaos--differential-fuzzing)); and two apps in `examples/db/` run in CI ([section 9](#dogfooding-apps-examplesdb)).

AlienDB executes **AlienQL (AQL)** only: the native typed path (`deftable` / `defquery-*` / `deftxn`, `db.store`, the composable `db.aql` engine with `db.cidx` composite indexes, distributed AQL over live `ALNR` shards (`db.acr_dist_aql_alnr`), the `ALNR` v1 RPC server, and the pager, `pager_schema`, vector, FTS, JSONB and graph APIs).

There is no SQL execution engine and no PostgreSQL wire protocol; SQL text exists only as rendered output (see [section 8](#8-alienql-aql-query-engine-distributed-aql--sql-rendering)).

For full architectural rationale, binary format layouts, and formal proof tables, see the [AlienDB Design Specification](ALIEN-DB-DESIGN.md).

**AlienDB Pay-For-What-You-Use Architecture** (`63` `lib/db/*.aln` modules · `38,843 LOC` · `63/63` `--strict-types -O2`: `27` core/lite + `36` opt-in, plus `7` `lib/db_mobile/*.aln` mobile storage modules · `5,058 LOC`; AlienQL only, SQL is rendered, never executed):

<blockquote>

**`CORE / LITE` · 27 modules**

- **Engine:** `types`, `btree`, `cidx`, `store`, `dense`, `dsl`, `ssi`, `aql`, `aql_opt`
- **Storage:** `wal`, `wal_fast`, `storage`, `pitr`, `pager*`
- **Embedded:** `embed_lite_core`, `embed_lite_wasm`, `embed_lite_c`, `embed_c`, `embed_reactive*`, `embed_wasm_accounts`
- **Network:** `acr_alnr_srv`
- **Footprints & gate:** `84.25 KiB` gz `wasm32` via `--wasm-strip`, `190.8 KiB` gz arm64 C-ABI, enforced by `w12_lite_import_gate` (`0` disallowed imports)

</blockquote>

<blockquote>

**`OPT-IN` · 36 extensions + 7 `lib/db_mobile/` modules**

Linked only when imported (opt-in modules import core, never the reverse):

- **Edge:** `embed_wasm_wal` (`ADBW` v3 binary snapshots), `embed_wasm`, `embed_wasm_host_rows`
- **Mobile storage (`lib/db_mobile/`):** `ADMN` v1 manifests, `ADMS` v1 segments, `ADMQ`/`ADMR` v1 codecs, crash recovery & admission control (`7` modules, `5,058 LOC`)
- **Storage:** `pager_vacuum`, `backup_enc` (`ADBE` v1), `vector_1m_io`
- **HTAP:** `dw_dist_htap`, `dw_htap_delta`, `dw_live_bridge`, `dw_bridge`
- **Cluster (`11` ACR modules):** `ALNR`, Raft, 2PC, distributed AQL/joins, change streams, mTLS
- **Multimodal:** `aql_multi`, `ai_memory`, `jsonb_gin`, `vector`, `fts`, `graph`, `branch`

</blockquote>

<blockquote>

**`VERIFIED & CHAOS-TESTED`**

- **Formal proofs:** `396` public proofs (`356` Lean 4.36.0 model theorems + `30` theorems over `alien-lean` extractions of `6` shipped `lib/db` modules with `0`-drift gate + `10` `--verify` contracts; `0 sorry`, Init-only)
- **Chaos & fuzzing:** `12,100` chaos-swarm trials (`0` lingering processes) and `4,000+` fuzz seeds
- **CI coverage:** `62` CI suites (`make test-db`)

</blockquote>

<blockquote>

**`DOGFOODED APPS` · `examples/db/`**

- **`notes_web_app`:** AlienWeb service over `pager_schema`, `embed_reactive_core`, and encrypted backups (verified in CI)
- **`offline_wasm_app`:** `embed_wasm_wal` ledger with torn-tail recovery on Node & Bun (verified in CI)

</blockquote>

---

## Table of Contents

1. [60-Second Quickstart](#1-60-second-quickstart)
2. [Module Map](#2-module-map)
3. [Schema & Query DSL (`db.dsl`)](#3-schema--query-dsl-dbdsl)
4. [Authoritative MVCC Store, Indexes, SIMD Analytics & SI (`db.store`)](#4-authoritative-mvcc-store-indexes-simd-analytics--si-dbstore)
5. [Durability Tiers, WAL, Checkpoints & Crash Recovery (`db.storage`, `db.wal`)](#5-durability-tiers-wal-checkpoints--crash-recovery-dbstorage-dbwal)
6. [Unified AlienGraph (`db.graph`, `db.graph_sql`)](#6-unified-aliengraph-dbgraph-dbgraph_sql)
7. [Distributed Clusters: Multi-Process `ALNR`, TCP Raft & Change Streams (`db.acr_dist_alnr`, `db.acr_raft_tcp`)](#7-distributed-clusters-multi-process-alnr-tcp-raft--change-streams-dbacr_dist_alnr-dbacr_raft_tcp)
8. [AlienQL (AQL) Query Engine, Distributed AQL & SQL Rendering](#8-alienql-aql-query-engine-distributed-aql--sql-rendering)
9. [Embedded Mobile & C-ABI (`--lib` for iOS, macOS, Android, Linux)](#9-embedded-mobile--c-abi---lib-for-ios-macos-android-linux)
10. [Formal Verification, Deterministic Chaos & Differential Fuzzing](#10-formal-verification-deterministic-chaos--differential-fuzzing)
11. [Head-to-Head Benchmarks (7 Databases + Mobile Hardware)](#11-head-to-head-benchmarks-7-databases--mobile-hardware)

---

## 1. 60-Second Quickstart

Run the full AlienDB verification, test, fuzzing, distributed Raft, and benchmark suites directly from the repository root:

```bash
# 1. Core store, packed B+Tree, MVCC/SI, 100-seed ChaosDisk, SQL rendering, Tier 1/2 fd-* storage
build/alien -O2 --lib-dir lib --file tests/db/run_db_tests.aln --run main

# 2. Deterministic 1,400-seed differential fuzz suite (B+Tree, WAL codecs, SI, AQL aggregates, AlienGraph)
build/alien -O2 --lib-dir lib --file tests/db/fuzz_db_test.aln --run main

# 3. Multi-process distributed ALNR cluster: 2PC, quorum replication, live kill -9 Jepsen failover
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w11_dist_alnr_jepsen_test.aln --run main

# 4. Real 3-process loopback TCP Raft cluster with SIGKILL leader failover & restart catch-up
build/alien --acr -O2 --lib-dir lib --file tests/db/raft_tcp_test.aln --run main

# 5. Unified AlienGraph: objects, time-ordered edges, O(1) counts, inverses, 2-hop traversal & SQL render
build/alien -O2 --lib-dir lib --file tests/db/graph_test.aln --run main

# 6. Formal verification: native verifier + 10 --verify contracts + 356 model theorems (AlienDbSafety.lean)
#    + 30 extracted-code theorems (AlienDbExtractedProof.lean) = 396 public proofs, 0 sorry; `make verify-db` runs all three
build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify-native --json
build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify --json
build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/db/AlienDbSafety.lean
./bench/verify/db/check-db-extraction.aln --check   # 0-drift gate: AlienDbExtracted.lean == fresh alien-lean output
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

# 10. Wave 10: Cycle 6 AQL chaos swarm (1,300 trials), storage floors + pager_schema, live ALNR RPC, wasm32 embed
build/alien --lib-dir lib --strict-types -O2 --file tests/db/w10_aql_chaos_c6_test.aln --run main
build/alien -O2 --strict-types --lib-dir lib --file tests/db/w10_storage_floors_test.aln --run main
build/alien --acr -O2 --lib-dir lib --file tests/db/acr_alnr_srv_w10_test.aln --run main
build/alien-run --lib-dir lib tests/db/w10_wasm32_test.aln   # needs node and/or bun; prints [SKIP] otherwise

# 11. Wave 11: Cycle 7 swarm (1,800 trials), pager_mmap + covering indexes, 3-tier WalWriter,
#     and optimizer + branching
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w11_chaos_c7_test.aln --run main
build/alien -O2 --strict-types --lib-dir lib --file tests/db/w11_pager_mmap_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w11_wal_buf_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w11_opt_stream_branch_test.aln --run main

# 12. Wave 12: lite import gate + lite Wasm / C-ABI profiles, fast KV WAL + JSONB GIN, inline pager leaves,
#     dist ALNR rejoin + keep-alive mTLS pool, agent memory + live HTAP, Cycle 8 swarm (2,500 trials)
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w12_lite_import_gate_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w12_wal_gin_test.aln --run main
build/alien -O2 --strict-types --lib-dir lib --file tests/db/w12_pager_inline_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w12_dist_rejoin_mtls_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w12_aimem_htap_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w12_chaos_c8_test.aln --run main

# 13. Wave 13: pager write buffer + no-WAL bulk ingest, portable Wasm WAL, distributed AQL over TCP / mTLS shards
#     with rolling membership, live HTAP into AlienDW DwDeltaTable, and the Cycle 9 swarm (3,000 trials)
build/alien -O2 --strict-types --lib-dir lib --file tests/db/w13_pager_ceilings_test.aln --run main
build/alien --caps none --strict-types -O2 --lib-dir lib --file tests/db/w13_wasm_wal_test.aln --run main
node tests/db/fixtures/w13_wasm_wal_host.cjs   # real wasm32 --lib checks on Node and Bun; needs node
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w13_dist_aql_membership_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w13_htap_dw_delta_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w13_chaos_c9_test.aln --run main

# 14. Wave 14: online vacuum, distributed joins + secondary-index scatter-gather + change streams,
#     multi-shard HTAP + encrypted backups, and the Cycle 10 swarm (3,500 trials; strace and node optional)
build/alien -O2 --strict-types --lib-dir lib --file tests/db/w14_pager_vacuum_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w14_dist_join_stream_test.aln --run main
build/alien --strict-types -O2 --lib-dir lib --file tests/db/w14_dist_htap_backup_enc_test.aln --run main
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w14_chaos_c10_test.aln --run main

# 15. Wave 15: examples/db dogfooding apps (AlienWeb notes service + offline Wasm ledger on Node / Bun) and every suite
build/alien --acr --strict-types -O2 --lib-dir lib --file tests/db/w15_dogfood_apps_test.aln --run main
make test-db   # all 62 suites in tests/db/, in parallel
```

---

## 2. Module Map

All AlienDB library code lives under `lib/db/` as **63 opt-in modules (38,843 LOC; the largest file, `pager.aln`, has `1,983` LOC against the 2,000 LOC cap, and `wal.aln` is down to `1,892`)**, split cleanly between a pure `--caps none --strict-types` core and thin host/ACR shells.

All 63 modules build under `--strict-types -O2` and pass `alien-fmt --check` (**63/63 PASS**: the ACR modules with `--acr`, the C-ABI and Wasm modules as `--lib` objects, and the four ACR modules whose imports need `!exec` (`acr_dist_alnr`, `acr_dist_aql_alnr`, `acr_dist_aql_join`, `acr_dist_stream`) as `--acr` ELFs). The Tier-1 pruning removed ten superseded modules (`7,747` LOC): the in-process distributed generation (`acr_shard`, `acr_dist_aql`, `acr_2pc`, `acr_raft_2pc`, `acr_elastic`, `acr_cdc_durable`, `acr_aql_stream`), the Tier 2.5 cold object-store tiering (`tier25`, `tier25_auto`) and the sharded actor property graph `graph_acr`. The distributed stack is unified on the multi-process TCP / mTLS `ALNR` engine (`acr_dist_alnr*`, `acr_raft_tcp`, `acr_dist_aql_{alnr,push,join}`, `acr_dist_stream`, `acr_mtls`), and the pure `graph` / `graph_sql` modules remain. Wave 15 added the export-free core modules `embed_lite_core` (shared lite fixture and benchmark kernels) and `embed_reactive_core`, removed `wasm_release` (release builds use the compiler's native `--wasm-strip`), moved the `ChaosDisk` simulator to `tests/db/fixtures/chaos_disk.aln`, and slimmed `wal` (`1,892` LOC), `embed_wasm` (`254`), `embed_lite_wasm` (`236`) and `embed_lite_c` (`122`). Wave 14 added the opt-in `pager_vacuum`, `wasm_release`, `acr_dist_aql_join`, `acr_dist_stream`, `dw_dist_htap` and `backup_enc` modules. Wave 11 added `pager_mmap`, `aql_opt`, `branch`, `acr_dist_alnr_node` and `acr_dist_alnr`. Wave 12 added `wal_fast`, `jsonb_gin`, `aql_multi`, `pitr_multi`, `graph_sql`, `pager_gap`, `pager_inline`, `pager_schema_jsonb`, `acr_alnr_client`, `ai_memory`, `dw_live_bridge`, `embed_lite_wasm`, `embed_lite_c`, `embed_wasm_accounts` and `embed_wasm_host_rows`, mostly by moving optional code out of the core modules. Wave 13 added `embed_wasm_wal`, `dw_htap_delta`, `acr_dist_alnr_side` (the shard search sidecars, moved out of `acr_dist_alnr_node`), `acr_dist_aql_push` and `acr_dist_aql_alnr`, plus the `pager-open-wb` write buffer and `pager-nowal` bulk-ingest mode inside the core pager. The C-ABI / wasm `--lib` modules (`embed_c`, `embed_reactive`, `embed_wasm`; `embed_reactive_core` is the export-free implementation that `--acr` and `--out-elf` programs import) build as stock `--strict-types -O2 --lib` objects and as `--acr -O2 --lib` objects (the CLI refuses `--acr` together with `--strict-types` for ACR objects):

### Pay-For-What-You-Use Core vs Opt-In Modules

Wave 12 splits the modules (63 today) into two profiles. Nothing outside the core is linked unless your program imports it.

- **Core / lite** (27 modules, 17,489 LOC)
  - **Modules:** `types`, `btree`, `cidx`, `store`, `dense`, `dsl`, `ssi`, `aql`, `aql_opt`, `wal`, `wal_fast`, `storage`, `pager`, `pager_wb`, `pager_gap`, `pager_inline`, `pager_mmap`, `pager_schema`, `pitr`, `embed_c`, `embed_reactive`, `embed_reactive_core`, `embed_wasm_accounts`, `embed_lite_core`, `embed_lite_wasm`, `embed_lite_c`, `acr_alnr_srv`
  - **Use it for:** Typed tables, MVCC, SI and SSI, composite indexes, AQL with the cost-based optimizer, WALs, the larger-than-RAM pager, PITR, lite embedding and the `ALNR` v1 server
- **Opt-in** (36 modules, 21,354 LOC)
  - **Modules:** `aql_multi`, `backup_enc`, `pager_vacuum`, `dw_htap_delta`, `dw_dist_htap`, `embed_wasm_wal`, `branch`, `sql_render`, `graph`, `graph_sql`, `vector`, `vector_quant`, `vector_1m`, `vector_1m_io`, `fts`, `fts_codec`, `jsonb`, `jsonb_gin`, `ai_memory`, `pitr_multi`, `pager_schema_jsonb`, `dw_bridge`, `dw_live_bridge`, `embed_wasm`, `embed_wasm_host_rows`, and the 11 ACR modules (`acr_raft_tcp`, `acr_mtls`, `acr_dist_alnr_node`, `acr_dist_alnr_side`, `acr_dist_alnr`, `acr_dist_aql_push`, `acr_dist_aql_alnr`, `acr_dist_aql_join`, `acr_dist_stream`, `acr_alnr_client`, `vector_acr`)
  - **Use it for:** Multimodal search, JSONB, graph, branching, SQL export, online vacuum, encrypted backups, agent memory, single/multi-shard HTAP, full-featured Wasm, multi-process `ALNR` clusters with distributed AQL, joins and change streams

- **Gate**: `tests/db/w12_lite_import_gate_test.aln` parses every `(import ...)` in `lib/db/`, computes each core module's transitive closure and fails if it reaches anything except `result`, `std/*`, `math`, other core modules, or `acr_net` (allowed for `acr_alnr_srv` only). It currently reports **27/27** core modules with 0 disallowed imports and builds and runs both lite profiles (Node.js, Bun and a C11 harness, each reported as `[SKIP]` when absent). Lean section 33 models the allowlist closure.
- **Measured savings** (`gzip -9 -n`, [`results_lite_sizes_w12.json`](../bench/db/results_lite_sizes_w12.json), regenerated by `bench/db/bench_lite_sizes_w12.aln`):
  - `wasm32` (native `--wasm-strip --wasm-min-pages 16` release binary): `embed_lite_wasm` **84.25 KiB** (`86,271 B` gzip / `200.4 KiB` raw; Wave 14 `89.75 KiB`, W13-2 `99.1 KiB`) vs `embed_wasm` `167.6 KiB` (`171,629 B`, **49.73%** smaller) and `sql.js` `328.5 KiB` (**3.90x** smaller), nearly 6 KiB under 90 KiB and well under the gate test's **100 KiB** budget.
  - Standalone ELF: the `aql` core **292.8 KiB** vs `aql_multi` `537.5 KiB` on x86-64 (**45.53%** smaller) and **215.3 KiB** vs `396.5 KiB` on AArch64 Linux (**45.68%**).
  - C-ABI objects: `embed_lite_c` **190.8 KiB** on arm64 Darwin, **194.0 KiB** on AArch64 Linux and **205.8 KiB** on x86-64. Since Wave 15 slimmed `embed_wasm` too, the lite object is `3.15%` smaller on x86-64 but `0.90%` (Darwin) and `0.96%` (AArch64 Linux) larger than `embed_wasm` built for the same target: the store and runtime dominate native objects.
- **Moved APIs**: GIN containment moved from `db.jsonb` to `db.jsonb_gin`; multimodal AQL helpers moved to `db.aql_multi`; AJNB validation of `pager_schema` `jsonb` columns moved to `db.pager_schema_jsonb`; HNSW / BM25 tombstone vacuum moved to `db.pitr_multi`; AlienGraph SQL rendering moved to `db.graph_sql`. Import the opt-in module when you need these.

- **`lib/db/types.aln`** (`Pure (--caps none)`)
  - `DbErr`, `DbVal`, `ColDef`, `TableSchema`, 61-bit checked math (`db-i64-*`), RFC 3629 UTF-8/NUL validation, fail-closed LE binary codecs, L1 Slicing-by-4 Castagnoli CRC32C (`crc32c-*`).
- **`lib/db/btree.aln`** (`Pure (--caps none)`)
  - Persistent packed cache-line B+Tree (`IntOrdTree`, fanout 16..32, O(1) `iord-size`, zero-`reverse` `iord-top-desc`, `iord-range-desc`) and generic AVL `OrdTree` (`ord-append-asc` adds a strictly ascending run above the current maximum, such as new auto-increment PKs, with one balanced build and one join in O(k + log N)).
- **`lib/db/store.aln`** (`Pure (--caps none)`)
  - Authoritative `DbSnap` root, hash & ordered secondary indexes with HOT skip-unchanged updates, snapshot-keyed SIMD `ColSegment` (`i64-vec`).
  - Strictly serializable `db-exec-txn` and 4-precondition First-Committer-Wins SI (`db-begin-si`, `db-commit-si`, `db-prune-expired`).
  - `db-snap-bulk-put-rows` builds ordered secondary indexes in bulk (O(N) counting sort when keys allow it, heapsort otherwise).
- **`lib/db/wal.aln`** (`Pure codec + fd writer`)
  - 64B `ADBM v1` manifest, `ADBC v1` checkpoint, 36B `ADBW v1` WAL header, 32B header-CRC32C `ADBF` frames (both `WAL-F-SINGLE-OP` compact atomic frames and multi-op `BEGIN`/`OP`/`COMMIT` frames).
  - Strict replay FSM (`wal-replay`) and offline prefix recovery (`wal-salvage`).
  - Wave 11 3-tier positional `WalWriter` (`WalSyncUnbuffered`, opt-in 32 KiB `WalSyncBuffered`, `WalSyncAlways`) with generation-tagged fencing, plus the `WalDb` handle (`wal-db-*`).
- **[`db.wal_fast`](../lib/db/wal_fast.aln)** (`!fs !fs-ro !try`)
  - Opt-in fixed-width integer KV WAL, not a replacement for relational `WalDb`. One writer owns a preallocated affine buffer combining reusable frame scratch with a dense index. Its file format is separate from the relational WAL.
- **`tests/db/fixtures/chaos_disk.aln`** (test fixture, `Pure (--caps none)`; moved out of `lib/db/` in Wave 15)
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
- **`lib/db/acr_raft_tcp.aln`** (`!actors !net !fs !fs-ro !try`)
  - Real multi-process loopback TCP Raft database cluster over `acr_net` + Tier 2 `DiskDb`, content-CRC32C snapshots, ReadIndex linearizable reads, and `raft-tcp-node-main` CLI runner.
- **`lib/db/pitr.aln`** (`!fs !fs-ro !io !try`)
  - Online MVCC hot backup (`APIT` v1 atomic `.tmp`+`fdatasync`+`rename`), continuous live `DiskDb` `ADBW` WAL archiving (`APWS`/`APIA` v1, CRC32C-authenticated headers & segments).
  - Exact Point-in-Time Recovery (`pitr-restore-to-lsn` / `pitr-restore-to-ts`) and `DiskDb` WAL epoch vacuum.
- **`lib/db/pitr_multi.aln`** (`Pure (--caps none)`)
  - Opt-in multimodal tombstone vacuum (`pitr-vacuum-vector`, `pitr-vacuum-fts`) for HNSW and BM25 indexes.
- **`lib/db/embed_c.aln`** (`Pure (--caps none, --lib)`)
  - Stateless C-ABI `(export-c ...)` library surface cross-compilable to Linux x86-64, macOS/iOS/iOS-Sim arm64, and Android aarch64.
- **`lib/db/embed_lite_c.aln`** (`Pure (--caps none, --lib)`)
  - Featherweight core-only C-ABI `(export-c ...)` profile (PK, B+Tree, `ColSegment`, WAL roundtrip, reactive deltas) with zero multimodal dependencies.
- **`lib/db/embed_lite_wasm.aln`** (`Pure (--caps none, --lib)`)
  - Featherweight core-only `wasm32` AQL library (`DbSnap`, B+Tree, `ColSegment`, packed `alndb_put_batch`, reactive views) with zero vector/FTS bloat (`84.25 KiB` gzip native `--wasm-strip` release, under a 100 KiB budget).
- **`lib/db/embed_wasm.aln`** (`Pure (--caps none, --lib)`)
  - Full multimodal AlienQL (AQL) `wasm32` / ARM64 edge library (`alndb-wasm-*` exports): `db.store` (`DbSnap`), ordered B+Tree secondary index, `ColSegment`, HNSW / flat recall, BM25, and incremental reactive views.
- **[`db.embed_lite_core`](../lib/db/embed_lite_core.aln)** (core, `Pure (--caps none)`, no `export-c`)
  - Shared deterministic fixture generators and PK / secondary-index / `ColSegment` / reactive benchmark kernels that `embed_lite_wasm` and `embed_lite_c` link instead of carrying copies. Release Wasm stripping, formerly the build-time `db.wasm_release`, is now the compiler's native `--wasm-strip` flag ([section 9](#stripped-release-wasm--wasm-wal-persistence---wasm-strip-wave-14)).
- **[`db.backup_enc`](../lib/db/backup_enc.aln)** (opt-in, `Pure (--caps none)`, native, mobile and `wasm32`)
  - `ADBE` v1 authenticated encrypted backups over `lib/crypto.aln` and `lib/crypto_safe.aln`: Suite 1 ChaCha20-Poly1305 and Suite 2 RFC 8452 AES-256-GCM-SIV, both keyed by HKDF-SHA256 ([section 8](#opt-in-encrypted-backups-dbbackup_enc-adbe-v1-wave-14)).
- **[`db.dw_dist_htap`](../lib/db/dw_dist_htap.aln)** (opt-in, `Pure (--caps none)`)
  - Multi-shard HTAP collector: ordered CDC batches from many shards land in one AlienDW `DwDeltaTable` through `db.dw_htap_delta`, fenced by a per-shard LSN vector watermark ([section 8](#opt-in-multi-shard-htap-collector-dbdw_dist_htap-wave-14)).
- **`lib/db/acr_alnr_srv.aln`** (`!actors !fs !fs-ro !io !try`)
  - Native typed binary `ALNR` v1 RPC server: persistent loopback TCP sessions, 13-byte `ALDB` frame header with a 1 MiB body cap, and an `alnr-srv-dispatch` adapter for `acr_mtls` TLS listeners.
  - One `DiskDb` owner actor drains its mailbox into WAL group commits (`fdatasync` per group, or OS append before ack plus periodic `fdatasync` in async mode) across 12 opcodes (`PING`, `GET`, `PUT`, `DEL`, `RANGE`, AQL `SUM >=`, `TRANSFER`, `BATCH`, `CHECKPOINT`, sync mode, `STATS`, and the Wave 11 `PIPELINE`).
- **`lib/db/acr_dist_alnr_node.aln`** (`!actors !io !fs !fs-ro !try`)
  - One durable `ALNR` v1 shard node process: a contiguous route-key interval in one `DiskDb` (KV rows, 2PC intents, documents, commit records, ownership, membership), quorum log shipping to followers (`REPL`), online `ADD_REPLICA` / `REMOVE_REPLICA`, CRC-checked `SNAP_CHUNK` rejoin, the zero-wait async fast path, and node-side search and AQL pushdown.
- **`lib/db/acr_dist_alnr.aln`** (`!actors !io !exec !try`)
  - Multi-process cluster coordinator: launches, kills (`dist-alnr-kill9`), restarts and promotes shard processes; range or hash routing from `HEALTH` replies; 2PC transfers with `dist-alnr-recover`; scatter-gather vector, BM25 and RRF hybrid search; online `dist-alnr-split` / `dist-alnr-merge`; rolling `dist-alnr-add-replica` / `dist-alnr-remove-replica` membership.
- **`lib/db/acr_dist_alnr_side.aln`** (`Pure`)
  - Shard search sidecars shared by every node and the coordinator's oracle: BM25 postings, the L2 HNSW index and the deterministic `(value, pk)` top-k order.
- **`lib/db/acr_dist_aql_push.aln`** (`Pure`)
  - Shard-side AQL pushdown: value and `AqlPred` wire codecs and the `SCAN_FILTER` / `AGG` / `TOPK` evaluators over a node's owned KV rows, with mergeable `DaqPart` partials.
- **`lib/db/acr_dist_aql_alnr.aln`** (`!actors !io !fs-ro !try`; the mTLS helpers add `!fs !exec`)
  - Opt-in coordinator for distributed AQL scan, aggregate, top-k and RRF over live shard processes (plaintext TCP or keep-alive mTLS), single-node oracles, and the shard-side mTLS front end (`dist-aql-node-main`).
- **[`db.acr_dist_aql_join`](../lib/db/acr_dist_aql_join.aln)** (opt-in, `!actors`, `--acr`)
  - Distributed broadcast and co-partitioned joins and secondary-index equality / range lookups over live shard processes (`BJOIN` 69, `CJOIN` 70, `SIDX` 71), with single-node oracles.
- **[`db.acr_dist_stream`](../lib/db/acr_dist_stream.aln)** (opt-in, `!actors !io !fs-ro !try`, `--acr`)
  - Live multi-shard change streams: `CDC_SINCE` (72) log-tail polls and a `DistChangeStream` with a per-shard LSN watermark vector, exactly-once delivery and failover resume.
- **`lib/db/pager_schema.aln`** (`!fs !fs-ro !try`)
  - Variable-schema larger-than-RAM tables (`i64` / `f64` / `str` / `bool` / `jsonb`, nullable) over `db.pager` with an append-only 4 KiB CRC32C record heap.
  - One pager B+Tree for the primary index plus up to 7 disk secondary indexes committed atomically through one WAL, crash-safe step order, and atomic `schema.aps` (10M rows in a 16 MiB pool); a failed write or `sys-rename` (such as `renameat` `EIO`, covered by an `strace` case in `tests/db/opus_r44_storage_seal.aln`) fails the open and unlinks `schema.aps.tmp`.
  - Wave 11 covering indexes (`pschema-add-covering-index`, rebuilt after a crash) and the mmap read mode (`pschema-open-mmap`); Wave 13 `pschema-nowal` bulk ingest and a type-checked inline load fast path.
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
  - Larger-than-RAM 4 KiB slotted-page (`APG1`) CLOCK buffer-pool B+Tree with persistent `io_uring`, physiological CRC32C WAL, dual-meta fuzzy checkpoint & `flock`.
  - Key-sorted `pager-update-batch` and cascading leaf redistribution (beats RocksDB, LMDB and SQLite3 4/4 on 1M rows in a 16 MiB pool), plus Wave 11 single-put leaf and parent cursor hints.
  - Wave 13 `pager-open-wb` bounded write buffer (single-row puts WAL-logged at once and applied through the sorted batch path), streaming sorted-run leaf builder, and opt-in `pager-nowal` no-WAL bulk ingest that is durable at checkpoints.
  - Wave 14 one-pass batch inline encoder, identity batch order for strictly ascending batches and one-builder WAL blocks (10M no-WAL load: `35.57 G` to `26.82 G` user instructions); `pager.aln` is `1,974` LOC.
- **[`db.pager_vacuum`](../lib/db/pager_vacuum.aln)** (opt-in, `!fs !fs-ro !try`)
  - Online compaction of a `db.pager` or `db.pager_schema` database: `pager-vacuum-stats`, `pager-vacuum`, `pschema-vacuum` (and the test hook `pager-vacuum-at`). Imported by no core module ([section 5](#opt-in-online-vacuum-dbpager_vacuum-wave-14)).
- **`lib/db/pager_mmap.aln`** (`!fs !fs-ro !try`)
  - Opt-in read-only `mmap` read path (`pager-mmap-open`, `pager-mmap-get`, `pager-mmap-scan`): pages are CRC32C-swept once when mapped, resident pool frames win over the mapping, and a failed `fd-mmap-ro` (such as `-ENOSYS` on the Apple PAL) falls back to the pool.
- **`lib/db/fts.aln`** (`Pure (--caps none)`)
  - Pure BM25 full-text search (delta-varint `AFTS` v1 codec, AND/OR/phrase/prefix, stemming, stopwords, tombstones) + Hybrid Vector+BM25 RRF beating SQLite FTS5 1.5x-55x.
- **`lib/db/jsonb.aln`** (`Pure (--caps none)`)
  - Compact binary `JSONB` (`AJNB` v1, sorted binary-searchable keys, `->`/`->>`/`#>`/`#>>`/`@>`/`?`/`?|`/`?&`/`jsonb-set`) and `JsonbExprIdx` path-expression index.
- **[`db.jsonb_gin`](../lib/db/jsonb_gin.aln)** (`--caps none --strict-types`)
  - Import separately for `JsonbGinIdx` and `jsonb-gin-*`, previously in `db.jsonb`. The index intersects sorted path/value postings then runs exact `jsonb-contains?`, so matches on different elements of an array cannot combine into a false result. `put` and `del` return new snapshots, sharing the base and copying only affected posting lists.
- **`lib/db/acr_mtls.aln`** (`!actors !io !fs-ro !try`)
  - Authenticated loopback/inter-node TLS 1.3 framed RPC adapter over `lib/acr_tls.aln` with pinned server keys, 32-byte PSK transcript MAC, and exact 4 MiB frame cap.
- **`lib/db/embed_reactive.aln`** (`--lib C-ABI`) over **`lib/db/embed_reactive_core.aln`** (export-free, importable from `--acr` and `--out-elf` programs)
  - Ultra-compact (`214 KiB` arm64 `.o`) zero-dependency reactive query/subscription C-ABI layer (`alndb_react_*`) with dirty-table tracking, exact 128-bit sums, and slot-reusing unsubscribe.
- **`lib/db/vector_1m.aln`** (`Pure (--caps none)`)
  - Wave 9 1M-scale compact quantized vector index (`CompactVecIndex`: `CompactSq8` 128 B/vec, residual `CompactSq2` 32 B/vec, residual `CompactBq1` 16 B/vec) over IVF coarse lists (up to 4,096), L2/Cosine/IP, tombstones, and CRC32C-sealed `AV1M` v1 fail-closed codec.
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
- **`lib/db/acr_alnr_client.aln`** (opt-in, `!actors !io !fs-ro !try`, `--acr`)
  - Keep-alive `ALNR` v1 client pool over plaintext TCP or mTLS (TLS 1.3, pinned Ed25519 server key, one PSK proof per connection), with automatic reconnect for requests that provably did not execute, plus a keep-alive server adapter for `acr_alnr_srv`.
- **`lib/db/ai_memory.aln`** (opt-in, `Pure (--caps none)`)
  - Hybrid agent memory over `db.store`, `vector`, `fts`, `graph` and `branch`: `mem-put` / `mem-recall` with namespace, metadata and 2-hop graph scopes, recency decay, `mem-as-of` time travel and O(1) `mem-fork-episode` / `mem-diff-episode` / `mem-commit-episode`.
- **`lib/db/dw_live_bridge.aln`** (opt-in, `Pure (--caps none)`)
  - Incremental AlienDB to AlienDW CDC: each signed 512-PK range owns one immutable columnar stripe, and a committed micro-batch (`live-apply-ops`, `live-apply-snap`, `live-apply-wal`) repacks only the touched ranges.
- **`lib/db/embed_wasm_accounts.aln`** (core, `Pure (--caps none)`)
  - Shared accounts schema and bulk-load path used by the Wasm embeddings.
- **`lib/db/embed_wasm_host_rows.aln`** (opt-in, `--caps ffi --lib`)
  - Optional `wasm32` host staging ABI (`alndb_stage_row`, `alndb_put_staged_batch`): rows are staged in caller-owned linear memory with null, alignment and 4 GiB bounds checks, then committed in one batch. No host imports and no persistent database roots.
- **[`db.embed_wasm_wal`](../lib/db/embed_wasm_wal.aln)** (opt-in, `Pure (--caps none)`, native or `wasm32 --lib`)
  - Portable `ADBW` v2 / v3 WAL codec for Wasm and other hosts that own their own storage: `wasm-wal-init`, `wasm-wal-append-put` / `-del` / `-batch` (one frame per commit, consecutive LSNs), `wasm-wal-checkpoint` (v3 packed binary table snapshots), `wasm-wal-replay` (v2 and v3 bases, bulk-load replay) and `wasm-wal-encode-header-version`. No I/O, host imports or retained roots; the host persists the bytes and acknowledges only after a durable write.
- **[`db.dw_htap_delta`](../lib/db/dw_htap_delta.aln)** (opt-in, `Pure (--caps none)`)
  - Live Zero-ETL HTAP session over the AlienDW `DwDeltaTable` (`lib/dw/htap_delta.aln`): `htap-delta-open`, `htap-delta-apply-batch`, `htap-delta-apply-wal`, `htap-delta-compact` and AlienDW AQL / `DwPlan` queries on an O(1) live snapshot, with `DwStrDict` string columns and strict `(tx-id, lsn)` fencing.

---

## 3. Schema & Query DSL (`db.dsl`)

`db.dsl` compiles table declarations and hot queries into native Alien structs, checked schemas, typed functions, SIMD loops, and SQL ASTs at compile time:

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

`(st/db-ensure-col-segment snap tid col-idx)` materializes a contiguous `i64-vec` column projection cached by `(tid, col-idx)` inside `snap` and automatically invalidated on table writes.

Pair it with `dsl/defquery-sum-ge` or `st/db-col-sum-where-ge` for **~1.0 ms** 1,000,000-row filtered scans (7.7x faster than DuckDB, 31x faster than SQLite3).

---

## 5. Durability Tiers, WAL, Checkpoints & Crash Recovery (`db.storage`, `db.wal`)

AlienDB distinguishes three explicit durability tiers so applications never mistake buffered writes for power-loss durability:

- **`DurableMemory` (Tier 0)**
  - **Mechanism**: in-memory `DbEngine` only.
  - **Writer Lock**: none.
  - **Recovery**: volatile.
- **`DurableWalBuffered` (Tier 1)**
  - **Mechanism**: persistent open `O_APPEND` WAL fd (`fd-write-append`; one `pwrite` per commit, falling back to `append-file` when it is `ENOSYS`, as on the Apple PAL).
  - **Writer Lock**: `<dir>/LOCK` (`LOCK_EX | LOCK_NB`; kept unlocked where `flock` is `ENOSYS`, as on the Apple and Windows PAL).
  - **Recovery**: survives process crash; no per-txn `fdatasync`.
- **`DurableTier2Sync` (Tier 2)**
  - **Mechanism**: persistent open WAL fd + one real `fd-fdatasync` per commit + `fd-fsync-dir` on epoch roll; the WAL extent grows in 256 KiB `fd-fallocate-keep-size` chunks so EOF always equals the logical WAL end.
  - **Writer Lock**: `<dir>/LOCK` (`LOCK_EX | LOCK_NB`).
  - **Recovery**: crash & power-loss durable.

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

### On-Disk Format & Offline Salvage

- **Epoch pairing**: `MANIFEST` (`64B` `ADBM v1`, atomically renamed after `fdatasync` + `fd-fsync-dir`) points to immutable `ckpt.<E>.adbc` + `wal.<E>.adbw`.
- **Compact & multi-op WAL frames**: Single-op transactions write one self-contained `WAL-F-SINGLE-OP` frame (`107 B` for a 4-int row, header CRC32C + payload CRC32C); multi-op transactions write non-interleaved `BEGIN`/`OP`/`COMMIT` frames.
- **Torn tail vs mid-log corruption**:
  - `disk-db-open-mode` automatically discards an incomplete EOF tail and rolls epoch `E -> E+1` cleanly; any mid-log CRC or FSM violation fails closed (`DbErrCorruptWal`).
  - For offline disaster recovery, `(wal/wal-salvage base-snap epoch raw-wal)` recovers the longest valid committed prefix before corruption.

### Shared Low-Level `fd-*`, Read-Only `mmap`, and Persistent `io_uring` Builtins (Linux x86-64 & AArch64)

Alien provides 29 portable storage I/O builtins shared across AlienDB and AlienDW, plus two pure CRC32C builtins:

- **15 fd syscalls (`src/xa_air_rt_w1_fd.aln`)**:
  - `fd-open` (`0=RDONLY, 1=WRONLY, 2=RDWR, 4=CREAT, 8=EXCL, 16=TRUNC, 32=APPEND, 64=NOFOLLOW`, always forcing `O_CLOEXEC`), `fd-close`, `fd-size`, `fd-pread`, `fd-pwrite`, `fd-write-append`, `fd-pread-u8`, `fd-pwrite-u8` (alias `fd-pwrite-u8-slice`), `fd-fdatasync`, `fd-ftruncate`, `fd-fsync-dir`, and `fd-flock`.
  - Allocation calls: `fd-fallocate` (`fallocate(fd, 0, off, len)`: reserves and zero-extends EOF) and `fd-fallocate-keep-size` (`FALLOC_FL_KEEP_SIZE`: reserves blocks, EOF unchanged).
  - Error guards: a descriptor outside `0..2^31-1` fails with `-9` (`-EBADF`) before reaching the kernel, or raises in `fd-pread`/`fd-pread-u8`, preventing 32-bit truncation aliasing; `fd-fallocate*` return `-22` for `off < 0` or `len <= 0` and `-38` (`-ENOSYS`) on the Apple and Windows PAL.
- **2 pure CRC32C builtins (`src/xa_air_rt_w1_fd.aln`, allowed under `--caps none`)**:
  - `(crc32c-u8-vec seed buf off len)` and `(crc32c-str seed s off len)` chain a finished Castagnoli CRC exactly like `dbt/crc32c-update`.
  - x86-64 uses the SSE4.2 `crc32` instruction (`rt_crc32c_hw`, about 18 ns per 128 bytes) when the startup CPUID probe (or, in C-hosted objects and libraries, the first call) finds SSE4.2 and `ALIEN_NO_SSE42=1` is unset; AArch64, Wasm and older x86-64 CPUs use a bit-identical slicing-by-4 loop (about 0.9 ns per byte).
- **7 read-only `mmap` handle builtins (`src/xa_air_rt_w1_uring.aln`)**:
  - `fd-mmap-ro` (`S_IFREG` + `fstat` EOF guard `offset + len <= st_size` against `SIGBUS`, returning an opaque spinlock-protected generation-checked handle `(gen << 8) | slot_idx`), `fd-munmap`, `fd-mmap-len`, `fd-mmap-read-u8`, and `fd-mmap-read-i64`.
  - Zero-decode bulk typed readers `fd-mmap-read-i64-vec` & `fd-mmap-read-f64-vec` allocate genuine `i64-vec`/`f64-vec` slices for checkpoints and columnar stripes.
- **7 `io_uring` batch & persistent-ring builtins (`src/xa_air_rt_w1_uring.aln`)**:
  - Ephemeral `uring-probe`, `uring-batch-pwrite-sync`, and `uring-batch-pread-u8`.
  - 64-slot persistent mapped ring handles: `uring-open` (maps SQ/CQ/SQEs once with `IORING_FEAT_SINGLE_MMAP` & transparent fallback) and `uring-close` (drains active users before unmap/close while preserving monotonic generation).
  - Direct submission: `uring-ring-pwrite-sync` and `uring-ring-pread-u8` (zero-GC direct `io_uring_enter` submission with `-EBUSY` concurrency guard and `>sq_entries` chunking).
  - In `db.storage`, `disk-db-read-ckpt-mmap`, `disk-db-put-row-fast`, and `disk-db-exec-batch-uring` build directly on these primitives.
- **8 pure SIMD gather-dot & best-first beam builtins (`src/xa_air_rt_w1_data.aln`, `src/xa_air_rt_w1_data_bytes.aln`, allowed under `--caps none`)**:
  - `f32-vec-dot-batch`, `f32-vec-dot-rows`, `f32-vec-dot-at` (4-row interleaved AVX2+FMA / NEON / scalar), `f64-beam-{reset,merge,pop,sort}`, `f32-beam-step`, and `f32-vec-rng-select`.
  - Powers `db.vector` with zero-allocation old-space FBIP updates when unshared and live `qemu-aarch64` parity.

### Variable-Schema Larger-than-RAM Paged Tables (`db.pager_schema`, Wave 10)

- **Layout**: one directory per table holds `pager.db` / `pager.wal` (a single `db.pager` B+Tree, so the primary index and every secondary index commit atomically through one WAL).
  - Row payloads live in `heap.dat` (append-only 4 KiB pages of `[u32 len][u32 CRC32C][i64 pk][row bytes]` records) and `schema.aps` (columns and indexes, written atomically).
- **Columns**: `i64`, `f64`, `str`, `bool` and `jsonb`, all nullable, encoded as compact tagged values.
- **Up to 7 disk secondary indexes** (`pschema-idx-create`, `pschema-idx-lookup`, `pschema-idx-range`):
  - Each entry is keyed by slot, a 26-bit order-preserving prefix of the value and the pk, and maps to the row location.
  - Every candidate is re-checked against the pk's current location (and, for inexact prefix buckets, against the stored value), so entries left by an overwrite or delete never match.
- **Durability**:
  - Changes are staged in the WAL and become durable at `pschema-commit` (in sync mode the heap is `fdatasync`ed before the WAL); every update orders its steps (new index entries, the pk entry, then old entries) so any crash prefix only leaves entries the location check filters.
  - Covered by `tests/db/w10_storage_floors_test.aln`; scales to **10M rows in a 16 MiB pool** (`165 MiB` VmHWM, [section 11](#w11-2-10m-row-pager_schema--opt-in-mmap-vs-rocksdb--lmdb)).
- **Covering indexes (Wave 11)**: `pschema-add-covering-index` keeps an index exact under every put, batch (overwrites and repeated pks) and delete, so a query skips the per-candidate primary lookup.
  - A dirty marker (pager key `-1`) is staged before the first change after each commit and reset at every commit point; an open that finds it set rebuilds the covering slots.

### Opt-In `mmap` Read Path (`db.pager_mmap`, Wave 11)

- **Open**: `pager-mmap-open` is `pager-open` plus a read-only mapping of `pager.db`; `pschema-open-mmap` also maps `heap.dat`. The default `pager-open` keeps the bounded pool.
- **Coherence**: a page resident in the pool is always read from its frame (it may be newer than the file); a non-resident page is current in `pager.db`, because an eviction writes a dirty page before it leaves the pool.
- **Safety**: every mapped page passed its magic, page id, layout and CRC32C check when it was first mapped; headers and child page ids are rechecked before use, so a mapped page can never steer a read outside the mapping.
- **Fallback**: a page past the mapped length, a bad header, or a failed `fd-mmap-ro` (for example `-ENOSYS` on the Apple PAL) falls back to the pool path, which also reports any error. Writes always go through the 16 MiB pool; `pager-mmap-remap` picks up growth after commits.
- **Cost**: the mapping trades memory for read speed (`902 MiB` VmHWM at 10M rows vs `165 MiB` in pool mode). Covered by `tests/db/w11_pager_mmap_test.aln`.

### 3-Tier `WalWriter` Durability (`db.wal`, Wave 11)

`wal-writer-open` takes one `WalSyncMode`, so every handle states exactly what a commit acknowledgement means:
- **`WalSyncUnbuffered`**: one positional `pwrite` per commit. Survives `SIGKILL` (the bytes are in the OS page cache); comparable to LevelDB 1.23 `sync=false`.
- **`WalSyncBuffered`** (opt-in): a 32 KiB userspace buffer flushed when full, on a `sync=true` override, and on `wal-writer-flush`, checkpoint and close. Up to 32 KiB of acknowledged commits can be lost on `SIGKILL`.
- **`WalSyncAlways`**: `pwrite` + `fdatasync` per commit, power-loss durable; comparable to LevelDB 1.23 `sync=true`.
- **Fencing**: every writer operation returns `WalWriteOk` or `WalWriteErr` with a fenced writer, and generation-tagged tokens stop a stale handle from writing after a fence (Lean section 25). The `WalDb` handle (`wal-db-create`, `wal-db-put-row-checked`, `wal-db-flush-checked`, `wal-db-checkpoint-checked`, `wal-db-close`) builds on it.
- Covered by `tests/db/w11_wal_buf_test.aln`; benchmarked in [section 11](#w11-3-3-tier-walwriter-vs-leveldb-123-2k-commits).

### Opt-In Fast KV WAL (`db.wal_fast`, Wave 12)

`wal_fast` is a separate, workload-specific WAL for dense integer keys (an account or counter table). It does not replace the relational `WalDb`, and its `ADBW/KV v1` file format is distinct:
- **Format**: a 24-byte header (magic, base LSN, checkpoint count, CRC32C), then fixed 48-byte records (magic, LSN, PK, three signed 61-bit values, CRC32C), all little-endian, so record `n` sits at offset `24 + 48 * n`.
- **Ownership**: `wal-fast-create` / `wal-fast-open` return a `WalFastLog`; claim its affine buffer once with `wal-fast-state` and thread the returned `!u8-vec` through every `wal-fast-put` / `wal-fast-flush`. One owner per log, no shared handles across actors. Keys lie in `[0, capacity)`, and the buffer holds frame scratch plus the dense key index, so a put does no hashing, allocation or schema check.
- **Modes** (`WalFastMode`): `FastUnbuffered` issues one positional write before each acknowledgement (survives `SIGKILL`); `FastSync` adds `fdatasync` (power-loss durable); opt-in `FastBuffered` keeps up to 32 KiB in userspace and can lose acknowledged commits on `SIGKILL`.
- **Recovery and fencing**: a CRC-bad or partial final record of at most 48 bytes is a torn tail and is dropped; corruption anywhere else fails closed. An uncertain I/O result fences every alias of the handle, and a generation-tagged one-shot token stops a recycled fd number from being reused. `wal-fast-checkpoint` uses a temp file, `rename` and directory `fsync`, then returns a fresh generation to claim. Close with `wal-fast-close` (flush and release the lock) or `wal-fast-abort` (drop pending buffered writes).
- Covered by `tests/db/w12_wal_gin_test.aln`, Lean section 29 and the 500 `wal_fast` trials of the Cycle 8 swarm; benchmarked in [section 11](#w12-1-fast-kv-wal-and-opt-in-jsonb-containment).

### Inline Small-Row Leaves, Gap Leaves & Opt-In JSONB Columns (`pager_inline`, `pager_gap`, `pager_schema_jsonb`, Wave 12)

- **Inline tables** (`pschema-open-inline`): rows whose compact `pager_inline` encoding is at most 64 bytes live directly in the primary B+Tree (pk owns pager keys `pk * 32` to `pk * 32 + 31`, slot 31 holds the head word), so a lookup is one leaf range read and a load writes no heap record. Larger rows overflow to `heap.dat`. Updates write new data words into slots disjoint from the old row before the head, so every crash prefix keeps a whole row; read rows with `pschema-cur-row`.
- **Gap leaves** (`pager_gap`): a second insert next to a leaf's insert cursor re-lays the leaf with a gap at the cursor, so clustered single puts execute fewer instructions (`7.39 G` to `6.68 G` over 1M puts, `9.6%`). Sorted batches skip the radix sort, 4 or more keys appended past a leaf's last key are WAL-logged as one bulk record, and a sequential append splits without moving entries.
- **Opt-in JSONB columns** (`pager_schema_jsonb`): the core `pager_schema` stores `jsonb` values as raw `DbBytes` and no longer imports `db.jsonb`. Import `db.pager_schema_jsonb` for `pschema-jsonb`, `pschema-val-jsonb` and the validating `pschema-put-jsonb` / `pschema-put-batch-jsonb`.
- **mmap helpers**: `pager-mmap-run` serves short ranges from one window read, and `pager-mmap-scan-mask` scans inline row heads.
- Covered by `tests/db/w12_pager_inline_test.aln`; benchmarked in [section 11](#w12-2-inline-mmap-pager-vs-rocksdb-lmdb--sqlite3).

### Write Buffer, Streaming Sorted Runs & No-WAL Bulk Ingest (`pager-open-wb`, `pager-nowal`, `pschema-nowal`, Wave 13)

- **Write buffer (`pg/pager-open-wb dir cap sync rows`)**: `pager-put` and `pager-put-batch` become blind writes. Each put is WAL-logged at once as a logical record, so commit durability is unchanged, and buffered. The buffer borrows the page words of the last frames of the same pool (at most an eighth), so memory never grows past the pool. A full buffer is applied through the sorted batch path, as is any buffer before a scan, delete, update batch, checkpoint, close or `pager-wb-flush`. `pager-get` and `pager-mmap-get` answer buffered keys, so reads see every put, and recovery re-applies the logged puts after the last flush marker. Pools below 64 frames get no buffer.
- **Streaming sorted runs**: strictly ascending runs past a leaf's last key are copied straight into the leaf tail as one bulk record; append splits log only the old leaf's sibling link, and the new keys of a merged run are one multi-insert record.
- **No-WAL bulk ingest (`pg/pager-nowal st 1`, `pschema-nowal`)**: while on, commits write no WAL and changes become durable at the next checkpoint (`pager-checkpoint`, close, switching off, or an automatic one at an operation boundary). A page that predates the last checkpoint is never written back in between, and each checkpoint commits through one WAL block, so a crash recovers the last checkpoint and a crash inside a checkpoint replays it whole. Pools below 512 frames refuse the mode. Use it for loads you can restart, not for acknowledged transactions.
- Covered by `tests/db/w13_pager_ceilings_test.aln` (interleaved puts, overwrites, deletes and scans against a model, the memory bound, crash and replay, torn tails, a crash inside a no-WAL checkpoint injected with `strace`, inline 63 / 64 / 65-byte rows), Lean section 34 and the 600 pager trials of the Cycle 9 swarm; benchmarked in [section 11](#w13-1-write-buffered-pager--no-wal-bulk-ingest-vs-rocksdb-lmdb--sqlite3).
- **Wave 14 load path**: `inl-encode-batch` encodes a whole fresh batch into one string with the column type check fused into the value pass, strictly ascending batches keep their order without a rescan and fill leaves without an ordering pass, and each WAL block is built in one payload builder. A 10M no-WAL load drops from `35.57 G` to `26.82 G` user instructions (`-25%`) and the WAL arm from `39.27 G` to `30.23 G` (`-23%`); benchmarked in [section 11](#w14-1-pager-vs-lmdb--rocksdb-and-online-vacuum).

### Opt-In Online Vacuum (`db.pager_vacuum`, Wave 14)

`db.pager` never frees a page: deletes leave sparse leaves and pages cut off by a bulk load stay allocated, so `pager.db` keeps the size of its largest past. Import `db.pager_vacuum` (no core module does) to measure and remove that slack while the database stays open:
- **`pv/pager-vacuum-stats st`**: checkpoints (applying any write buffer), walks the tree on disk and fills the result registers read with `pv/pager-vacuum-ix` and the `PV-*` indexes: live keys, file bytes and pages, reachable tree pages, unreachable (dead) pages, free leaf slots, the page count a compaction would leave and `PV-DEAD-PCT`.
- **`pv/pager-vacuum st`**: checkpoints, streams every live entry along the leaf chain into the sibling file `pager.db.vac` as a freshly bulk-built tree (95% full leaves in key order, both meta slots, no holes), `fdatasync`s it, checks that the WAL is empty, renames it over `pager.db`, `fsync`s the directory and reopens with the same pool, sync flag, write buffer and mapping. It returns found `1` and the bytes reclaimed, or found `0` with a `PV-ERR-*` code and the original database open and untouched. The reopened handle is in WAL mode.
- **`pv/pschema-vacuum st`**: the same for a `db.pager_schema` table: the primary rows and every secondary (covering) index share `pager.db`, so one pass compacts them; the schema registers, heap fd and heap mapping carry over (`heap.dat` is append-only, so its record locations stay valid).
- **Crash contract**: until the rename the original `pager.db` is never written. A crash before it leaves the original and at most a stale `pager.db.vac`, which nothing reads and the next vacuum replaces; a crash after it leaves the `fdatasync`ed compact file beside an empty WAL. A failed `sys-rename` (`EIO`) is detected from its return value and rolls back to the original (fixed in `de93c6d0` for both `pager_vacuum` and `pager_schema`).
- **Measured** (`vacuum` in [`results_pager_w11.json`](../bench/db/results_pager_w11.json), `wave_14_1`): a 50,000-row inline table (covering `ts` index, `str`, `f64` and `bool` columns, mapped) with 80% of its rows deleted shrinks from `2,478,080` to **`528,384 B`** (**78.7%** smaller, **4.69x**), with every row, index lookup and scan equal to the model before and after, after a reopen, after 2,000 puts, 5,000 updates and 1,000 deletes and after a second vacuum; no deleted row comes back.
- Verified by `tests/db/w14_pager_vacuum_test.aln` (plain and write-buffered pagers, heap-layout and overflow tables, injected rollbacks mid-write, before the `fdatasync` and before the rename, a truncated stale sibling, and 20 `strace` children: `fdatasync` `EIO` at syncs 1 to 10, a kill at `fsync`s 1 to 6, `pwrite` `ENOSPC` from the 20th and 60th call, a failed rename and a kill at the rename, all reopening to the full model), Lean section 39 and the 700 Swarm 1 trials of the Cycle 10 swarm.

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

The earlier in-process sharded actor graph cache (`graph_acr`) was removed in the Tier-1 pruning; multi-node AlienDB deployments use the `ALNR` cluster of [section 7](#7-distributed-clusters-multi-process-alnr-tcp-raft--change-streams-dbacr_dist_alnr-dbacr_raft_tcp).

---

## 7. Distributed Clusters: Multi-Process `ALNR`, TCP Raft & Change Streams (`db.acr_dist_alnr`, `db.acr_raft_tcp`)

AlienDB's distributed stack is unified on the multi-process TCP / mTLS `ALNR` engine: every shard replica is an independent OS process with its own durable `DiskDb`, and the opt-in modules layer sharding, 2PC, quorum replication, online split / merge and rolling membership (`acr_dist_alnr*`), real TCP Raft (`acr_raft_tcp`), distributed AQL and joins (`acr_dist_aql_{alnr,push,join}`, [section 8](#distributed-aql-over-live-alnr-shards-dbacr_dist_aql_alnr-wave-13)), exactly-once change streams (`acr_dist_stream`) and authenticated transport (`acr_mtls`, `acr_alnr_client`) on top. The earlier in-process generation (`acr_shard`, `acr_dist_aql`, `acr_2pc`, `acr_raft_2pc`, `acr_elastic`, `acr_cdc_durable`, `acr_aql_stream`) was superseded by this stack and removed in the Tier-1 pruning.

### Real Multi-Process TCP Raft (`db.acr_raft_tcp`)

`acr_raft_tcp.aln` runs each Raft replica in an independent OS process over loopback `127.0.0.1` TCP sockets (`lib/acr_net.aln`) with:
- Length-prefixed CRC32C-framed RPCs (`<= 4 MiB`), monotonic deadlines, and fail-closed `fdatasync` persistence of `raft_meta.bin` (`term`, `voted_for`, `applied_idx`) and `raft_log.bin` before granting votes or acknowledging `AppendEntries`.
- Content-CRC32C-verified `SnapReq` snapshot installation and Raft Section 6.4 ReadIndex linearizable reads.
- Tested end-to-end in `tests/db/raft_tcp_test.aln` with real `SIGKILL` (`kill -9`) leader termination (**~327 ms** failover election, **~78 ms** restarted-leader catch-up to byte-identical CRC32C state).

### Native Binary `ALNR` v1 RPC Server & WAL Group Commit (`db.acr_alnr_srv`, Wave 10)

`acr_alnr_srv.aln` serves AlienDB to network clients without SQL text or the PostgreSQL wire protocol:
- **Framing**:
  - Every request and reply starts with a 13-byte header (`"ALDB"`, `u32` body length, `u8` opcode, `u32` request id, all little-endian) with a 1 MiB body cap enforced before accumulation; replies echo opcode and id and lead with a status byte (`0` OK, `1` not found, `2` invalid, `3` rejected, `4` unavailable / uncertain, `5` response too large).
  - Keys, deltas and sums are canonical signed 61-bit integers; trailing bytes and unknown nested opcodes are rejected before anything reaches storage.
- **Opcodes**: `PING`, `GET`, `PUT`, `DEL`, `RANGE` (up to 4,096 rows), AQL `SUM >=` (`aq/aql-sum-ge`), the 4-write `TRANSFER` (account, branch, teller, history), `BATCH`, `CHECKPOINT`, sync mode and `STATS` (commits, batches, active clients, mode, max batch).
- **`OP_PIPELINE` (opcode 12, Wave 11)**: one exchange carries a `u32` count of `(u8 opcode, u32 size, body)` entries for opcodes 1..8; the reply repeats that layout with status-prefixed sub-bodies in request order.
  - Entries are independent transactions and reads observe earlier successful writes; consecutive writes share one WAL flush, and reads or malformed sub-bodies act as ordering barriers, not pipeline-wide rollbacks.
  - Nested pipelines and control opcodes are rejected, an invalid envelope executes nothing, and an oversized sub-reply becomes status `5` (Lean section 24).
- **Group commit**:
  - One `DiskDb` owner actor processes requests in mailbox order and commits each drained group in one WAL write; with `fsync` every group ends in one `fdatasync` before any reply, while `async` acknowledges after the OS append and runs a periodic `fdatasync`.
  - Application errors in one request never discard the other valid requests of its group, and an uncertain I/O error fences the handle. Request ids are correlation only: never blindly retry an uncertain non-idempotent write.
- **TLS**: `rpc/alnr-srv-dispatch` adapts a complete authenticated payload to an `acr_mtls` listener (TLS 1.3 with a pinned server key and a client PSK); the caller authenticates and authorizes every operation.
- Verified live by `tests/db/acr_alnr_srv_w10_test.aln` (`--acr`); benchmarked against PostgreSQL 17.2, with separate pipeline and mTLS arms, in [section 11](#w11-1-alnr-v1-rpc-vs-postgresql-172-tpcb-1-rtt--6-rtt).

### Multi-Process Distributed `ALNR` Cluster (`db.acr_dist_alnr`, Wave 11)

Every shard replica is an independent OS process (the same binary started with `--dan-node`, routed by `da/dist-alnr-child-p`) with its own durable `DiskDb` WAL directory and TCP port:
- **Nodes (`db.acr_dist_alnr_node`)**: a node owns one contiguous route-key interval (the key itself, or a 30-bit mix in hash mode); every mutation, including its ownership sequence bump, is one WAL transaction.
  - A primary ships each committed mutation to its followers as a `REPL` frame and acknowledges only after a strict majority of its replica group holds it. Reply status `6` means not owner, `7` migrating and `8` not primary.
- **Sessions and routing**: `da/dist-alnr-session` keeps persistent TCP sessions and a routing view rebuilt from `HEALTH` replies, so ownership changes from splits, merges and failover are discovered, never assumed. Point calls are `da/dist-alnr-put` / `-get` / `-del` / `-range` / `-agg-sum`.
- **2PC**: `da/dist-alnr-transfer` certifies read versions at `PREPARE` and records the commit decision durably on the primary participant (presumed abort); it returns `TxCommitted`, `TxAborted` or `TxInDoubt`, and `da/dist-alnr-recover` resolves every in-doubt prepare after crashes (Lean section 26).
- **Search**: `da/dist-alnr-vec-search`, `da/dist-alnr-fts-search` (a statistics round, then globally normalized BM25 scoring) and `da/dist-alnr-hybrid` (RRF) fan out in parallel and merge at the coordinator; `dist-alnr-oracle-*` give single-node reference answers for tests.
- **Elasticity and faults**: `da/dist-alnr-split` / `da/dist-alnr-merge` freeze the moved interval, export, import and drop with checksum verification; `da/dist-alnr-kill9`, `-restart` and `-promote` drive failover.
- Verified by the live Jepsen-style `tests/db/w11_dist_alnr_jepsen_test.aln` (real `kill -9` of shard processes); benchmarked in [section 11](#w11-4-multi-process-distributed-alnr-scaling).

### Pipelined Group Commit, Paged Moves, Follower Rejoin & Keep-Alive mTLS Pool (`acr_dist_alnr*`, `db.acr_alnr_client`, Wave 12)

- **Shard group commit**: connection workers forward every buffered frame as one batch, and the owner plans the writes of all queued sessions against a virtual snapshot and appends them as one WAL write. On the `fsync` tier without followers the `fdatasync` runs on a syncer actor: the owner keeps appending, pure reads are served from the last durable snapshot, and every write reply waits for a covering `fdatasync` (fail-stop status `4` if it fails). Replicating primaries commit with a 100 µs window and ship each group as one `REPL` burst.
- **Last-agent 2PC**: `COMMIT_LA` certifies, applies and records the decision at the primary participant in one durable transaction; delta writes need no read round, and abort tombstones fence a late `PREPARE` or `COMMIT_LA` against recovery and the reaper.
- **Online moves and rejoin**: `da/dist-alnr-move-paged` copies a range in 256 KiB cursor pages with dirty-key tracking, then a delta, verified by `(rows, KV sum)` checksums (the test splits and merges more than 2 MiB under live writers). `da/dist-alnr-rejoin` pins a primary snapshot, installs it on a restarted follower and replays the WAL tail; `da/dist-alnr-wait-followers` awaits the attach. `da/dist-alnr-reap-online` resolves aged in-doubt prepares while 2PC traffic continues.
- **Keep-alive mTLS pool (`db.acr_alnr_client`)**: `alnr-pool-open` with `alnr-pool-mtls-cfg` opens one TLS 1.3 session per slot (pinned Ed25519 server key, PSK proof once per connection) and reuses it for `alnr-pool-call` and `alnr-pool-pipeline`; `alnr-mtls-srv-start` is the matching keep-alive adapter for `acr_alnr_srv`. A request that provably did not execute reconnects automatically; an uncertain one is reported, never blindly retried. The test runs 20 keep-alive mTLS connect / `PING` / close cycles with no descriptor growth.
- Verified by `tests/db/w12_dist_rejoin_mtls_test.aln` (double failover with rejoin `rf 3 -> 2 -> 3 -> 2`, online reaper under live 2PC, group-commit crash recovery, bad keys, reconnect after restart), Lean section 31 and the 400 live-cluster trials of the Cycle 8 swarm; benchmarked in [section 11](#w12-3-distributed-alnr-group-commit--keep-alive-mtls-pool).

### Async Fast Path, Rolling Membership & Snapshot-Stream Rejoin (`acr_dist_alnr*`, Wave 13)
- **Zero-wait async fast path**: on the buffered (`async`) tier a primary without followers no longer routes writes through the group-commit gather. Each batch is planned against the committed snapshot, committed directly (one in-memory execution and one buffered WAL append, no virtual replanning, no commit window) and answered at once. The `fsync` tier keeps the coalesced group commit with `fdatasync` before every acknowledgement. Client sessions also skip the per-call liveness probe on a connection that answered within the last 2 ms.
- **Durable membership (table 6)**: one row holds the group's epoch, replica count and replica ports. `OP_ADD_REPLICA` (62) and `OP_REMOVE_REPLICA` (63) carry the expected epoch, the target port and the resulting member set. Each change is an ordinary replicated write: it bumps the epoch, commits with a strict majority of the group and changes the quorum base for the writes that follow, so writers keep running. A stale epoch is fenced with status `3`, a repeat of an applied change answers `0` without a new epoch, and the primary attaches (or streams snapshots to) member ports only.
- **Coordinator**: `da/dist-alnr-remove-replica` drops a failed or decommissioned replica (killing it when still alive). `da/dist-alnr-add-replica` spawns a fresh follower with its own empty directory and adds its port. `da/dist-alnr-members` reports the epoch, replica count, member ports and the snapshot chunks a replica installed.
- **Snapshot-stream rejoin (`OP_SNAP_CHUNK`, 64)**: a follower whose gap exceeds the 4,096-entry replication log pins the primary's snapshot (`REJOIN` phase 0) and pulls tables 1, 2, 3, 4 and 6 in cursor-paginated chunks of at most 64 KiB of entries (a single larger row travels alone), each carrying a CRC32C that the follower checks before installing (a mismatch refetches the same cursor up to 3 times). Installs are idempotent, the replica stays at seq 0 until the final ownership row lands (so a half-installed replica never wins promotion), and the primary then replays the WAL tail and attaches it as a quorum member.
- Verified by `tests/db/w13_dist_aql_membership_test.aln`: `rf = 3` under live writers, `kill -9` of a follower, `REMOVE_REPLICA`, a fresh 4th replica, `ADD_REPLICA`, snapshot-stream rejoin past the WAL retention window (4 chunks, largest `65,504 B`), `kill -9` of the leader, promotion within the new membership, 100% of the acknowledged writes durable with an exact `SUM` / `COUNT` (zero duplicates), plus stale-epoch fencing and idempotent repeats.

### Live Multi-Shard Change Streams (`db.acr_dist_stream`, Wave 14)

The opt-in `db.acr_dist_stream` streams committed KV mutations from every shard of a multi-process `db.acr_dist_alnr` cluster through one `db.acr_dist_aql_alnr` session (plaintext TCP or keep-alive mTLS, every shard polled in parallel):
- **`CDC_SINCE` (72)**: given a cursor seq and a maximum count (`ds/dist-stream-max-seqs`, 4,096), a shard primary returns its committed mutations `(seq, op, key, value after the change)` in seq order plus its high-water seq, read from the replication log without blocking writers (2PC commits carry their applied rows). A replicated primary answers only while a majority of its group is attached, so every event served is held by any follower that can be promoted; non-primaries refuse.
- **`DistChangeStream`**: `ds/dist-stream-open` starts at the current high water and `ds/dist-stream-resume` at a saved watermark vector of `(group id . seq)`; `ds/dist-stream-poll` runs one parallel round and returns `DStreamEv` events grouped by shard, seq ascending; `ds/dist-stream-watermarks`, `ds/dist-stream-high-water`, `ds/dist-stream-groups` and `ds/dist-stream-close` inspect and end it; `ds/dist-stream-subscribe` / `ds/dist-stream-unsubscribe` run a poller actor that pushes `SEvents` batches to a subscriber.
- **Delivery contract**: exactly once per `(shard, seq)`. The watermark moves only past delivered events; a failed, refused or leaderless shard is retried after rediscovering its primary from `HEALTH`, and the promoted follower continues the same seq numbering, so a resumed stream neither loses nor repeats an event. A cursor older than the retained 4,096-seq window, or ahead of the high water, fails closed with a recorded gap error.
- **Measured** ([`results_dist_aql_w13.json`](../bench/db/results_dist_aql_w13.json), `wave_14_3`): 4 shards, 4 writers, `4,000/4,000` events delivered exactly once (0 duplicates), `52,746` events/s, publish to receive **p50 130 µs**, p99 `622 µs`.
- Verified by `tests/db/w14_dist_join_stream_test.aln` (a stream over mTLS, then 4 groups x 3 replicas on the `fdatasync` tier with a leader `kill -9`, failover and resume), Lean section 42 and the 700 Swarm 5 trials of the Cycle 10 swarm.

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
- **Multimodal (`db.aql_multi`)**: `am/aql-vec-knn`, filtered `am/aql-vec-knn-where` (adaptive HNSW), exact `am/aql-vec-exact`, `am/aql-fts` (BM25), `aq/aql-rrf` / `am/aql-hybrid` (Reciprocal Rank Fusion), `am/aql-jsonb-contains` / `am/aql-jsonb-path-eq`, and `am/aql-graph-1hop` / `-2hop` / `-bfs`.
- Verified by `tests/db/aql_engine_w10_test.aln` (`--strict-types -O2`).

### Distributed AQL over Live `ALNR` Shards (`db.acr_dist_aql_alnr`, Wave 13)

This opt-in module runs typed AQL over the KV table `(id, val, ver)` of a live multi-process `db.acr_dist_alnr` cluster. No core or lite module imports it. Shards evaluate the shard-side pushdown (`db.acr_dist_aql_push`), and every result equals the single-node reference `daq/dist-aql-oracle-*` over the union of the shards' rows.
- **Sessions**: `daq/dist-aql-open` takes `daq/dist-aql-endpoints` of a cluster and spawns one shard client actor per replica. Each actor owns one keep-alive connection: plaintext TCP, or keep-alive mTLS when given a `DaqTls`. Every round writes its requests to all primaries in parallel; a round refused while a shard migrates (`7`), is no longer primary (`8`) or is unreachable is retried on a refreshed `HEALTH` view.
- **`daq/dist-aql-scan`**: `SELECT * WHERE id BETWEEN lo AND hi AND pred ORDER BY id LIMIT n` through `SCAN_FILTER` (65). Each shard returns at most `n` rows in cursor pages of up to 4,096 rows, and the coordinator merges them in pk order.
- **`daq/dist-aql-agg`**: `COUNT(*)`, `COUNT`, `SUM`, `MIN`, `MAX` and `AVG`, optionally `GROUP BY floor(col / width)`, through `AGG` (66). Shards return mergeable per-group partials, never raw rows, and the output rows match `aq/aql-agg-group` / `aq/aql-agg`.
- **`daq/dist-aql-topk`**: `ORDER BY keys, id LIMIT k` through `TOPK` (67). Shards keep a bounded top k and the coordinator runs a k-way merge, exactly the global sort plus `LIMIT k`.
- **`daq/dist-aql-rrf`**: several rankings pushed to every shard in one round, merged globally per ranking and fused by Reciprocal Rank Fusion (`1 / (k + rank)`, ties by pk).
- **mTLS**: `daq/dist-aql-tls-new` creates a self-signed Ed25519 identity and a client PSK. `daq/dist-aql-tls-write` stores them as `<cluster base>/mtls.cfg` (mode `0600`) before `da/dist-alnr-launch`. Children routed to `daq/dist-aql-node-main` then also serve a keep-alive mTLS front end: TLS 1.3, a pinned key and the `db.acr_alnr_client` PSK proof, relaying frames to the node over loopback. Its port is the 4th `READY` field (`da/danproc-tport`).
- Verified by `tests/db/w13_dist_aql_membership_test.aln`: exact parity for 9 query shapes over 4 live shards through plaintext TCP and through mTLS (20,000 rows, two cursor pages per shard), a wrong PSK rejected, and no descriptor growth in the client or the shard across 10 mTLS session cycles. Benchmarked in [section 11](#w13-3-async-fast-path--distributed-aql-pushdown).

### Distributed AQL Joins & Secondary-Index Scatter-Gather (`db.acr_dist_aql_join`, Wave 14)

The opt-in `db.acr_dist_aql_join` runs over the same `daq/DaqSess` (no core or lite module imports it) and adds three shard opcodes. Every result equals the single-node reference `dj/dist-aql-oracle-*` over the union of the shards' rows: a join emits probe ++ build for every match in build order, `NULL` and `NaN` keys never match, `LEFT` pads with `NULL`s exactly like `aq/aql-hash-join`, and output is ordered by probe pk. Replies are cursor-paginated per shard, so no reply exceeds the frame limit.
- **`dj/dist-aql-broadcast-join` (`BJOIN`, 69)**: a compact build relation (a dimension or lookup table, normalized with `dj/dist-aql-build-norm`) is shipped to every primary, each shard hash-joins its own KV rows locally (`INNER` or `LEFT`), and the coordinator k-way merges the joined rows in pk order. A build side too large for one request fails closed (`nil`).
- **`dj/dist-aql-copart-join` / `dj/dist-aql-copart-agg` (`CJOIN`, 70)**: the KV table joined with the document table on `id`. Both route by the same key, so every pair is shard-local and nothing is shuffled; `copart-agg` pushes `COUNT`, `SUM(val)` and body bytes down as per-shard partials (61-bit overflow fails closed).
- **`dj/dist-aql-sec-idx-eq` / `dj/dist-aql-sec-idx-range` (`SIDX`, 71)**: `val = v` or `lo <= val <= hi` through each shard's sorted `(val, pk)` index, built lazily from the committed snapshot (never maintained by writes) and merged in pk order.
- Verified by `tests/db/w14_dist_join_stream_test.aln` (exact parity across 4 shard processes over plaintext TCP and keep-alive mTLS for `INNER` / `LEFT` joins with duplicate and `NULL` build keys, multi-page outputs, co-partitioned rows and aggregates, and secondary equality / range lookups), Lean section 41 and the 700 Swarm 4 trials of the Cycle 10 swarm; benchmarked in [section 11](#w14-3-distributed-alnr-joins--change-streams).

### Cost-Based Optimizer (`db.aql_opt`, Wave 11)
- **Statistics**: `ao/aql-analyze` gathers the row count and, per column, distinct non-null values, nulls, extrema and at most sixteen equi-depth buckets. `ao/aql-opt-catalog` binds statistics to one exact immutable `DbSnap`, so indexes and estimates cannot drift; `ao/aql-opt-add-composite` builds a composite index from the catalog's own rows.
- **Planning**: `ao/aql-opt-plan` takes relations with local predicates, join edges and a projection, picks access paths (PK, secondary, composite or scan) and an inner-join order by estimated cost (relative page and tuple work, not time), and `ao/aql-opt-execute` runs the plan through `db.aql`. Results are unordered bags unless the caller orders them.
- **Explain and render**: `ao/aql-explain` returns the plan tree (node, estimated rows, cost, index, children) without executing it; opt-in `am/aql-opt-render-sql` (`db.aql_multi`) delegates parameterized SQL generation to `sql_render` and never executes SQL.
- **Multimodal (`db.aql_multi`)**: `am/aql-opt-vector` builds a verified bitmap for narrow filters and uses adaptive HNSW traversal for broad ones; `am/aql-opt-fts` uses the BM25 inverted index.
- Plan equivalence is modeled in Lean section 27; benchmarked in [section 11](#w11-5-optimizer--branching).

### O(1) Copy-on-Write Branching & Time Travel (`db.branch`, Wave 11)
- `br/branch-create` starts a branch at a root and time; `br/branch-fork` shares the entire persistent root and history with no traversal or copying (`7.36 ns` at 100k rows).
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
  - `tests/db/w9_strict_aot_test.aln` (store, `sql_render` `CHECK`, `aql` + `cidx`, `fts`, `jsonb`, `vector` and a 5,000-key file-backed pager with reopen) passes 7/7 sections under `--strict-types -O2` on x86-64.
  - Also passes as an `--target aarch64-linux --bin` ELF under `qemu-aarch64` without any external assembler, linker or C compiler.

### Native SIMD Vector Search & Zero-ETL AlienDW HTAP (`db.vector`, `db.dw_bridge`)

Cross-shard transactions run as `ALNR` 2PC with durable decisions and `da/dist-alnr-recover` ([section 7](#multi-process-distributed-alnr-cluster-dbacr_dist_alnr-wave-11)).

- **Native SIMD Vector Search (`db.vector`)**:
  - Pure `--caps none --strict-types` `HnswIndex`, `FlatVecIndex`, and `IvfSq8Index` over contiguous `f32-vec` slabs with L2 (`<->`), Cosine (`<=>`), and Inner-Product (`<#>`) metrics, tombstone deletion, filtered hybrid `DbSnap` metadata+vector search, and `AVEC` v1 binary codec.
  - Beats C++ `-O3 -march=native` `hnswlib` v0.8.0 on 10k x 128-d HNSW (**23,528 QPS / 956 ms build** vs `16,866 QPS / 1,274 ms build` at higher Recall@10) and runs **38x-46x** faster than DuckDB 1.1.3 on exact flat SIMD (`10,614 QPS`).
- **Zero-ETL AlienDB <-> AlienDW HTAP (`db.dw_bridge`)**:
  - `db-colseg->dw-stripe` and `db-snap->dw-table-fast` hand AlienDB's packed `ColSegment` vectors directly into AlienDW `DwStripe`/`DwTable` (**71.8x-82.7x faster** than row-by-row ingest: `1.48-1.63 ms` vs `117-123 ms` for 50k rows).
  - `htap-actor-*` (with ephemeral-proxy RPC mailbox isolation) streams committed CDC deltas to lock-free analytical snapshots (**178,312 tx/s** OLTP + **1,099 rollups/s** OLAP concurrently with bit-exact checksum parity).

### Opt-In JSONB GIN & Covering Tuples (`db.jsonb_gin`, Wave 12)

- **Containment**: `jsonb-gin-build` indexes leaf path / value and container-type postings over a `(vec Jsonb)`; `jsonb-gin-contains` intersects the sorted postings, then runs exact `jsonb-contains?` on each candidate, so matches on different elements of one array never combine into a false result. `jsonb-gin-has-key` answers key existence.
- **Persistence**: `jsonb-gin-put` and `jsonb-gin-del` return new snapshots that share the base and copy only the affected posting lists.
- **Covering tuples (`JsonbMultiExprIdx`)**: `jsonb-multi-expr-idx-build` (or `jsonb-gin-add-composite-path` on an existing GIN) keys documents by a tuple of paths such as `(city, role, active)`; `jsonb-multi-expr-idx-lookup` encodes the probe from a JSONB value, and `jsonb-multi-expr-idx-lookup-key` takes a key prepared once with `jsonb-multi-expr-idx-key`. Numeric values are canonicalized, so `1` and `1.0` match.
- Covered by `tests/db/w12_wal_gin_test.aln`, Lean section 30 and the 600 GIN trials of the Cycle 8 swarm; benchmarked in [section 11](#w12-1-fast-kv-wal-and-opt-in-jsonb-containment).

### Opt-In Agent Memory (`db.ai_memory`, Wave 12)

- **Model**: `mem-new` creates a `MemSpace` for one embedding dimension; `MemItem` rows carry a namespace, text, an `f32` embedding, a timestamp, an importance weight, entity ids and an opaque metadata string. `mem-put`, `mem-put-batch` and `mem-delete` publish the relational root and its HNSW, BM25 and graph indexes together, and callers supply revision LSNs and clocks explicitly.
- **Recall**: `mem-recall` ranks dense, BM25 and 2-hop graph evidence with recency decay (`lambda-per-ms`, future timestamps clamped), optionally scoped by namespace or metadata, in a deterministic `(score desc, pk asc)` order. A candidate pool of `0` selects exhaustive ranking.
- **Episodes**: `mem-fork-episode` is an O(1) copy-on-write fork over `db.branch`; `mem-diff-episode` lists changes and `mem-commit-episode` merges back, returning `MemConflicted` instead of a partial merge. `mem-as-of` reads an earlier revision.
- Covered by `tests/db/w12_aimem_htap_test.aln`, Lean section 32 and the 500 agent-memory trials of the Cycle 8 swarm; benchmarked in [section 11](#w12-5-opt-in-agent-memory--live-htap).

### Opt-In Live HTAP CDC (`db.dw_live_bridge`, Wave 12)

- `live-open` builds an AlienDW table from one `DbSnap` table. Each signed 512-PK range owns one immutable columnar stripe with zone maps.
- `live-apply-ops`, `live-apply-snap` and `live-apply-wal` apply a committed micro-batch (inserts, updates and deletes) and repack only the touched ranges; the next snapshot must advance the LSN and transaction id strictly. `live-query-exact` runs AlienDW AQL on the live table, and `live-watermark` reports the applied LSN.
- `COUNT` / `SUM` / `MIN` / `MAX` parity with a full `dw-db-ingest-snap` rebuild is checked by the 500 HTAP trials of the Cycle 8 swarm and proved for `COUNT` / `SUM` in Lean section 32.

### Opt-In Live Zero-ETL HTAP into AlienDW `DwDeltaTable` (`db.dw_htap_delta`, Wave 13)

- **Open**: `htap-delta-open` builds an `HtapDeltaSession` from one `DbSnap` table and its `TableSchema`, packing columns directly (no `DwVal` boxing) and dictionary-encoding string columns as `DwStrDict` (`htap-delta-open-opts` turns that off). The base lives in an AlienDW Wave 9D `DwDeltaTable` (`lib/dw/htap_delta.aln`).
- **Apply**: `htap-delta-apply-batch` takes one committed `TxnOp` micro-batch with a strictly increasing `(tx-id, lsn)`; upserts and deletes suppress the old row through exact PK liveness and zone-map pruning, so nothing is counted twice. `htap-delta-apply-wal` replays raw ADBW bytes through `db.wal/wal-replay`, streams commits past the watermark, truncates a torn tail and fails closed on corruption, stale epochs and schema or PK mismatches.
- **Query and compact**: `htap-delta-query-aql`, `htap-delta-query-plan` and `htap-delta-query-exact` run AlienDW AQL on an O(1) live snapshot (`htap-delta-query-snapshot`); `htap-delta-compact` folds delta stripes into the base with the same watermark and results.
- Verified by `tests/db/w13_htap_dw_delta_test.aln` (`COUNT`, `SUM`, `AVG`, `MIN`, `MAX` and `GROUP BY` parity against a full rebuild across inserts, upserts, deletes, compaction and WAL replay), Lean section 38 and the 600 HTAP trials of the Cycle 9 swarm; benchmarked in [section 11](#w13-4-live-htap-into-aliendw-dwdeltatable).

### Opt-In Multi-Shard HTAP Collector (`db.dw_dist_htap`, Wave 14)

- **Open**: `dist-htap-open` (or `dist-htap-open-opts`) takes the shards' disjoint `ShardRange`s (`dist-htap-uniform-ranges` builds uniform ones), one `DbSnap` per shard and the table schema, and builds one `DistHtapCollector` over a single AlienDW `DwDeltaTable` (through `db.dw_htap_delta`, `DwStrDict` columns by default).
- **Apply**: `dist-htap-apply-shard-batch` takes one committed batch of one shard with that shard's LSN. Shards may arrive in any order, but each shard's LSN must strictly increase (`dist-htap-watermark` / `dist-htap-watermarks` report the per-shard vector), and a PK outside the shard's range is rejected. Stale, duplicate and out-of-range batches fail closed and leave the collector unchanged; upserts, deletes and delete + reinsert never leave ghost rows or count a row twice.
- **Query and verify**: `dist-htap-query-aql`, `dist-htap-query-plan`, `dist-htap-query-exact` and `dist-htap-query-snapshot` run AlienDW queries on the live table; `dist-htap-compact` folds stripes (also automatic past a threshold); `dist-htap-rebuild-union` and `dist-htap-verify-parity` compare against a rebuild from the union of the shard snapshots.
- Verified by `tests/db/w14_dist_htap_backup_enc_test.aln` (4- and 8-shard interleaved out-of-order batches across `DwStrDict`, `i64` and `f64` columns, cross-shard PK rejection, stale and duplicate LSNs, compaction, exact `GROUP BY` / `SUM` / `COUNT` / `MIN` / `MAX` parity), Lean section 43 and the Swarm 3 trials of the Cycle 10 swarm; benchmarked in [section 11](#w14-4-htap-and-encrypted-backup).

### Opt-In Encrypted Backups (`db.backup_enc`, `ADBE` v1, Wave 14)

`db.backup_enc` is pure (`--caps none --strict-types`), so the same code seals and opens backups on native, mobile and `wasm32` hosts; it is read-only over `lib/crypto.aln` and `lib/crypto_safe.aln` and imported by no core module. The caller does the file I/O.
- **Format**: a 64-byte authenticated header (magic `ADBE`, version `1`, cipher suite, monotonic generation, base LSN, 16-byte salt, chunk size, chunk count, plaintext length, reserved zero), then the plaintext in chunks (64 KiB by default, at most 16 MiB) each sealed with a 16-byte tag.
- **Suites**: Suite 1 (`BACKUP-CIPHER-CHACHA20-POLY1305`) is ChaCha20-Poly1305; Suite 2 (`BACKUP-CIPHER-AES256-GCM-SIV`) is RFC 8452 AES-256-GCM-SIV, which stays safe even when key, salt, header and plaintext length all repeat (nonce-misuse resistance). Both derive a 32-byte subkey and 12-byte base nonce with HKDF-SHA256 over `"aliendb-backup-v1" || header`, so the whole 64-byte header is bound into `info`.
- **Integrity**: each chunk nonce is the base nonce XOR the little-endian chunk index, and the AAD binds the header, the chunk index and a final-chunk flag, so reordering, duplication, truncation, trailing bytes and header tampering fail closed. All-zero master keys and salts are rejected in constant time, `backup-enc-open` pre-guards chunk-size and length arithmetic against fixnum wrap (a hostile `csize = 1`, `2^57`-chunk header is rejected), and `min-expected-gen` enforces anti-rollback.
- **API**: `backup-enc-seal` / `backup-enc-seal-opts` (Suite 1), `backup-enc-seal-siv` / `backup-enc-seal-siv-opts` (Suite 2), `backup-enc-seal-suite-opts` (explicit suite), `backup-enc-open` (dispatches on the header suite), `backup-enc-parse-header` and the `BackupHeader` accessors; for databases, `backup-enc-snap-export` / `-opts`, `backup-enc-snap-export-siv` / `-opts` (a live `DbSnap` plus an optional raw WAL tail), `backup-enc-snap-restore` and `backup-enc-snap-restore-with-wal` (which also replays the WAL tail and fails closed on a replay error). Callers must supply a fresh random 16-byte salt from a CSPRNG for every backup.
- **Measured**: about **150 MB/s** to seal and to open a 1 MiB Suite 1 payload (one local run of the test's throughput probe: `151.6` / `140.7 MB/s`).
- Verified by `tests/db/w14_dist_htap_backup_enc_test.aln` (round trips for both suites from empty to 5 chunks and at boundary sizes, live `DbSnap` + WAL tail export / restore with hash and ordered index parity, wrong key, header / ciphertext / tag bit flips, chunk swap, duplicate, truncation and trailing garbage, anti-rollback, identical-header GCM-SIV misuse and the fixnum-wrap guard), Lean section 43 and the Swarm 3 trials of the Cycle 10 swarm.

---

## 9. Embedded Mobile & C-ABI (`--lib` for iOS, macOS, Android, Linux)

Compile `lib/db/embed_c.aln` (or your own `(export-c ...)` module importing `db.*`) with `--lib` to embed AlienDB natively inside Swift, Objective-C, Kotlin/JNI, C, or C++ apps with zero external assembler:

```bash
# Linux x86-64 relocatable .o + deterministic C99/C++ header + Clang modulemap
build/alien --target x86-64-linux --lib -O2 --lib-dir lib \
  --file lib/db/embed_c.aln --out-obj build/alndb_linux.o \
  --emit-header build/alndb.h --emit-modulemap build/module.modulemap

# Apple Silicon macOS / iOS / iOS Simulator Mach-O arm64 .o
build/alien --target aarch64-apple-darwin --lib -O2 --lib-dir lib \
  --file lib/db/embed_c.aln --out-obj build/alndb_darwin.o --emit-header build/alndb.h
build/alien --target aarch64-apple-ios --lib -O2 --lib-dir lib \
  --file lib/db/embed_c.aln --out-obj build/alndb_ios.o --emit-header build/alndb.h

# Android AArch64 ELF64 .o
build/alien --target aarch64-linux-android --lib -O2 --lib-dir lib \
  --file lib/db/embed_c.aln --out-obj build/alndb_android.o --emit-header build/alndb.h
```

From C / Swift / JNI, call `alien_lib_init()` once, invoke exported `alndb_*` functions directly (checking `alien_last_error()`), and tear down cleanly with `alien_lib_thread_detach()` + `alien_lib_shutdown()`.

See `bench/db/bench_embed_c.c` for a complete same-process C harness compiling cleanly under `-O3 -Wall -Wextra -Werror`.

### Pure AQL `wasm32` & ARM64 Edge Library (`db.embed_wasm`, Wave 10)

`embed_wasm.aln` is a pure `--caps none --strict-types` AlienQL library with zero SQL parser and zero JS glue.

It bundles `DbSnap` tables over `db.store`, ordered B+Tree secondary indexes, `ColSegment` SIMD sums, HNSW and flat vector recall, BM25 full-text search and incremental reactive views, exported as `alndb-wasm-*` functions:

```bash
build/alien --target wasm32 --caps none --strict-types -O2 --lib-dir lib \
  --file lib/db/embed_wasm.aln --out-obj /tmp/alndb.wasm
```

`tests/db/w10_wasm32_test.aln` compiles it and checks every export against independent JS ground-truth checksums on Node.js and Bun (each reported as `[SKIP]` when absent).

The same module builds as AOT `--lib` objects for 6 targets (gzip; recorded run in `bench/db/results_edge_w10.json`, later rebuilds of the evolving module differ by a few percent):
- `wasm32-unknown-unknown`: `224.5 KiB`
- `aarch64-apple-darwin`: `195.4 KiB`
- `aarch64-apple-ios`: `198.4 KiB`
- `aarch64-linux-android`: `195.9 KiB`
- `aarch64-linux`: `195.9 KiB`
- `x86-64-linux`: `219 KiB`

### Featherweight Lite Profiles (`db.embed_lite_wasm`, `db.embed_lite_c`, Wave 12)

Both lite profiles import only core modules (`db.types`, `db.store`, `db.embed_wasm_accounts` and the shared `db.embed_lite_core` kernels, plus `db.wal` for the C-ABI), so they carry no vector, FTS, JSONB, graph or SQL-render code:
- **`embed_lite_wasm`**: a pure `--caps none --strict-types` `wasm32` library with `DbSnap`, the ordered B+Tree secondary index, `ColSegment` sums, packed `alndb_put_batch`, in-Wasm staged builds and reactive views (10 exports, checked by the gate test to contain zero heavy exports). Recorded size: `84.25 KiB` gzip (`86,271 B`, native `--wasm-strip --wasm-min-pages 16` release) vs `167.6 KiB` for the full `embed_wasm`, under the gate test's 100 KiB budget.
- **`embed_lite_c`**: a C-ABI profile (PK lookups, B+Tree, `ColSegment`, pure WAL / checkpoint round trip, reactive aggregates) for x86-64, AArch64 Linux and Apple arm64: `190.8 KiB` gzip on arm64 Darwin, `194.0 KiB` on AArch64 Linux, and `205.8 KiB` on x86-64.

```bash
build/alien --target wasm32 --caps none --strict-types -O2 --lib --wasm-strip --wasm-min-pages 16 --lib-dir lib \
  --file lib/db/embed_lite_wasm.aln --out-obj /tmp/alndb_lite.wasm
build/alien --target aarch64-apple-darwin --strict-types -O2 --lib --lib-dir lib \
  --file lib/db/embed_lite_c.aln --out-obj /tmp/alndb_lite_darwin.o
```

### Affine Host-Row Staging (`db.embed_wasm_host_rows`, Wave 12)

`embed_wasm_host_rows` targets hosts that produce rows one at a time in JavaScript. Build it with `--caps ffi` (not `--caps none`):
- `alndb_stage_row(ptr, idx, pk, balance, code)` writes one 24-byte little-endian row into caller-owned linear memory after rejecting null, misaligned and wrapping spans (up to 4 GiB); `alndb_put_staged_batch(ptr, n, thresh)` commits the staged rows into one snapshot and secondary index.
- The module has no Wasm imports and keeps no persistent database roots: only the caller's buffer survives a call. Overflow past 200k rows poisons the batch, and a duplicate PK aborts it atomically (Lean section 33).
- Measured on 10,000 rows in Wave 13 with a 16 MiB Wasm nursery: `7.816` vs `15.838 ms` for `sql.js` on Node and `12.415` vs `24.097 ms` on Bun (Wave 12 lost on Node, `13.509` vs `12.824 ms`); see [section 11](#w13-2-wasm32-vs-sqljs-sweep--sub-100-kib-lite-wasm).

### Crash-Safe Portable Wasm WAL (`db.embed_wasm_wal`, Wave 13)

`embed_wasm_wal` lets a browser, edge or mobile host keep a durable log of a Wasm `DbSnap` without giving the module any I/O. It is pure (`--caps none --strict-types`) and builds native or as `wasm32 --lib`:
- **Format (`ADBW` v2 / v3, little-endian)**: a 36-byte header (magic, version, caller schema id, generation, base LSN, base length, header CRC32C), a mandatory CRC-checked base holding every row (v3 since Wave 15, see [below](#adbw-v3-binary-snapshots-dbembed_wasm_wal-wave-15)), then one frame per commit (length, opcode `1` put / `2` delete / `3` batch, LSN, header CRC32C, payload, whole-frame CRC32C). It is separate from the `db.wal` v1 and `wal_fast` formats.
- **Write**: `wasm-wal-init` starts a zero-LSN generation from an empty schema template; `wasm-wal-append-put`, `wasm-wal-append-del` and `wasm-wal-append-batch` encode one commit each with the next consecutive LSN; `wasm-wal-checkpoint` serializes all rows as a new base and keeps the snapshot LSN.
- **Recover**: `wasm-wal-replay` returns the snapshot, the last LSN and the valid byte offset. Only a truncated final append is dropped; any complete corrupt frame, wrong schema id or generation, or LSN gap is an error.
- **Host contract**: serialize writers, append at the returned offset after durably truncating a recovered tail, and acknowledge a commit only after its bytes are durable. A checkpoint writes the new generation to staging, persists and publishes it atomically, and only then deletes the old one.
- Verified by `tests/db/w13_wasm_wal_test.aln` (native), `tests/db/fixtures/w13_wasm_wal_host.cjs` (real `wasm32 --lib` builds with zero imports on Node 24 and Bun 1.3.11), Lean section 35 and the 600 Wasm WAL trials of the Cycle 9 swarm.

### Stripped Release Wasm & Wasm WAL Persistence (`--wasm-strip`, Wave 14)

- **Release stripping**: Wave 14 stripped release modules with a build-time `wasm_release` step; since Wave 15 the compiler's native `--wasm-strip` flag omits the only custom section it emits (`name`), so `bench/db/bench_lite_sizes_w12.aln`, the lite import gate and the Cycle 10 swarm build release modules with `--wasm-strip --wasm-min-pages 16` directly. Lean section 40 models the release strip as never growing a module and keeping every other section verbatim, and Swarm 2 of the Cycle 10 swarm checks that the native stripped build equals the plain build minus its debug sections.
- **Sizes** ([`results_lite_sizes_w12.json`](../bench/db/results_lite_sizes_w12.json)): stripped `embed_lite_wasm` is `86,271 B` gzip (**84.25 KiB**, `3.90x` smaller than `sql.js`; Wave 14 `91,904 B`). The lite C-ABI measures `195,366 B` (`190.8 KiB`) on arm64 Darwin, `198,700 B` (`194.0 KiB`) on AArch64 Linux and `210,784 B` (`205.8 KiB`) on x86-64.
- **Zero-allocation ingestion fast path**: `embed_wasm_accounts` loads ordered lanes into an empty snapshot when the PKs are strictly ascending (otherwise it takes the general put path) and fills `ColSegment` PKs directly (Lean section 40).
- **Persistence vs `sql.js`** ([`results_wasm_wal_w14.json`](../bench/db/results_wasm_wal_w14.json)): persisting a 100-row commit appends and `fdatasync`s a `6,228 B` `embed_wasm_wal` delta, while `sql.js` exports and atomically publishes its whole `278,528 B` image (**44.7x** fewer bytes); see [W14-2](#w14-2-wasm32-vs-sqljs-wasm-wal-persistence--release-sizes) and [W15-2](#w15-2-adbw-v3-wasm-wal-snapshots--wasm32-rerun) for timings and the reload and checkpoint costs.

### `ADBW` v3 Binary Snapshots (`db.embed_wasm_wal`, Wave 15)

- **What changed**: `wasm-wal-checkpoint` now writes a v3 base: a table count, then one section per nonempty table (table id, schema version, codec, row count, payload length). Codec 1 packs the PK and every schema-order signed `i61` value in 8-byte lanes; codec 0 keeps length-prefixed canonical rows for tables with other column types. Rows are in ascending PK order, so `wasm-wal-replay` bulk-loads each table and rebuilds its indexes in one pass instead of replaying a batch. An empty snapshot still writes the 4-byte v2 base, and commit frames are unchanged.
- **Compatibility**: v2 logs replay unchanged. A v2-only reader cannot open a nonempty v3 base, so **upgrade every recovery reader before publishing a nonempty v3 checkpoint**. Hosts that store headers separately use the new export `wasm-wal-encode-header-version` (version `2` or `3`) and must keep the version with the sealed base size, LSN and generation. Malformed v3 table spans are rejected, and the 16 MiB budget includes the v3 table headers (many tiny tables can make a v3 base larger than v2).
- **Measured** (same compiler, host and 16 MiB nursery, nine samples before and after; [`results_wasm_wal_w14.json`](../bench/db/results_wasm_wal_w14.json) `wave_15_2`):
  - Checkpoint-only cold reload: `97.85` to **11.24 ms** on Node (**8.71x**) and `121.13` to **9.18 ms** on Bun (**13.20x**).
  - Full reload of 1,000 commits + query + torn-tail repair: `116.24` to **24.28 ms** on Node (**4.79x**) and `129.27` to **25.35 ms** on Bun (**5.10x**).
  - Checkpoint encode + copy: `20.92` to **6.96 ms** on Node (**3.00x**) and `24.64` to **8.92 ms** on Bun (**2.76x**); the checkpoint shrinks from `682,044` to `440,064 B`.
  - A 100-row commit still writes `6,228 B` vs `278,528 B` (**44.7x** less write amplification) and is **3.93x** (Node) and **4.00x** (Bun) faster than `sql.js` `db.export()`.
- Covered by `tests/db/w13_wasm_wal_test.aln` (v2 / v3 round trips, malformed spans) and the real `wasm32 --lib` host fixture `tests/db/fixtures/w13_wasm_wal_host.cjs`; the frame bounds are proved over extracted code in `AlienDbExtractedProof.lean`.

### Dogfooding Apps (`examples/db/`)

Two self-tested apps use AlienDB the way a product would ([`examples/db/README.md`](../examples/db/README.md)):
- **[`notes_web_app.aln`](../examples/db/notes_web_app.aln)**: an AlienWeb notes service (`web.router`, `web.server`, `web.html`, `web.types`) whose rows live on disk in `db.pager_schema`. Live counts and priority sums come from `db.embed_reactive_core` subscriptions (the export-free core behind `db.embed_reactive`, since `--acr` ELFs cannot use `export-c`), and `POST /api/backup` seals every row with `db.backup_enc` Suite 2 (AES-256-GCM-SIV). `--self-test` drives real HTTP on an ephemeral port and checks recompute parity, escaping, tamper, key and rollback rejection, restore into a fresh directory and restart durability.
- **[`offline_wasm_app.aln`](../examples/db/offline_wasm_app.aln)** with **[`offline_wasm_demo.mjs`](../examples/db/offline_wasm_demo.mjs)**: an offline-first task ledger built as `wasm32 --lib --caps none --wasm-strip --wasm-min-pages 16` over `db.embed_wasm_wal`. The zero-dependency ESM host only stores bytes (so a browser can use IndexedDB, OPFS or `localStorage`); the demo tears a tail, recovers the committed prefix, rejects corruption, checkpoints to a new generation and rejects the stale one on Node and Bun.
- **CI**: [`tests/db/w15_dogfood_apps_test.aln`](../tests/db/w15_dogfood_apps_test.aln) builds and runs both apps (plus a non-ACR `db.embed_reactive` driver via `--link-exe`, `[SKIP]` without `cc`; Bun `[SKIP]` when absent) and requires exit `0` and `lingering=0`. `make test-db` picks it up with the other suites (**62/62** suites).

```bash
build/alien --acr --strict-types -O2 --lib-dir lib --file examples/db/notes_web_app.aln --out-elf /tmp/notes-app
/tmp/notes-app -- --self-test
build/alien --target wasm32 --lib --caps none --strict-types -O2 --wasm-strip --wasm-min-pages 16 \
  --lib-dir lib --file examples/db/offline_wasm_app.aln --out-obj /tmp/offline.wasm
node examples/db/offline_wasm_demo.mjs /tmp/offline.wasm
```

---

## 10. Formal Verification, Deterministic Chaos & Differential Fuzzing

- **Native Certifying Verifier (`--verify-native`)**
  - **Artifact**: `tests/db/verify_txns.aln`
  - **Scope & Guarantee**: **10 contracts, 215 VCs, 150 kernel certs** (~35 ms, pure `--caps none`): 61-bit balance transfer conservation, FCW SI commit guard, WAL non-interleaved FSM, AlienGraph refill-version fencing, O(1) `edge_count` non-negativity, overflow-safe shard modulo.
- **Extracted Lean 4 Proofs (`--verify`)**
  - **Artifact**: `tests/db/verify_txns.aln`
  - **Scope & Guarantee**: **10 mechanically extracted Lean 4 theorems (`0 sorry`)** compiled directly from the Alien AST.
- **Hand-Modeled Lean 4 Safety Proofs (`--verify-acr-file`)**
  - **Artifact**: `bench/verify/db/AlienDbSafety.lean`
  - **Proof count & audit**: **356 sealed public theorems** (each with a `#print axioms` audit; `154` private helper lemmas, `510` total; `0 sorry`, `0` custom axioms, only `propext` / `Quot.sound` / `Classical.choice`; kernel-checked with Lean 4.36.0); with the `30` extracted-code theorems below and the `10` `--verify` contracts, AlienDB has **`396` public proofs** (`386` sealed Lean 4.36.0 theorems).
  - **Core storage, MVCC & graph**: secondary index coherence, multi-txn WAL crash-recovery atomicity + fail-closed FSM, MVCC immutability + FCW SI lease/schema guards + Cahill et al. True SSI write-skew/read-only/phantom-range/sticky-GC proofs, relational optimizer rewrites, AlienGraph count exactness & post-`GraphFFlushAll` refill safety.
  - **2PC, mmap & delta replay models**: stateful cross-shard 2PC `CoordLog` recovery & conservation, stateful `MmapTable` lifecycle ABA immunity & reader/close mutual exclusion, multi-key delta+WAL replay equivalence & LZ4 fail-closed decoding.
  - **Wave 9 distributed SSI & joins**: broadcast / left join equivalence with exact `NULL` padding, distributed SSI cross-shard pivot aborts and write-skew impossibility, zero false aborts on disjoint shards, and key conservation across live range merges.
  - **Wave 10 distributed AQL & `cidx`**: distributed top-k merge equivalence, co-located and broadcast join equivalence, elastic shard merge and auto-rebalance linearizability, `cidx` order-preserving NUL-free key encoding, and `aql` hash / sort-merge / nested-loop join equivalence with aggregate shard homomorphism and materialized-view refresh.
  - **Wave 10 `ADBW` & `APG1`**: `ADBW` group-commit framing with torn-tail prefix recovery and transfer conservation, plus `APG1` leaf packing, cascading redistribution and `pager_schema` heap + index coherence.
  - **Wave 11 (sections 24-28, 40 new theorems)**: coalesced `ALNR` group commit and `OP_PIPELINE` fencing (8), generation-tagged `WalWriter` token fencing and O(N) bulk `OrdTree` ingest (8), multi-process distributed `ALNR` 2PC recovery and quorum safety (8), cost-based `aql_opt` plan equivalence (7), and O(1) CoW branching, 3-way merge and reactive stream delta soundness (9).
  - **Wave 12 (sections 29-33, 44 new theorems)**: `wal_fast` durability, fencing and torn-tail recovery (9); `jsonb_gin` zero false negatives / positives and covering-tuple exactness (9); distributed pipelined group commit, paged split / merge, follower rejoin and exact-once mTLS close (9); `ai_memory` hybrid ranking and `dw_live_bridge` incremental parity (9); the core / lite import-graph allowlist and affine Wasm staging (8).
  - **Wave 13 (sections 34-38, 50 new theorems)**: pager write buffer, no-WAL crash barrier, mmap error fencing and the 16 MiB pool budget (10); the portable Wasm WAL codec and the accounts fast-path fallback (10); the async fast-path guard, rolling membership and snapshot-chunk rejoin (10); distributed AQL scatter-gather pushdown merge soundness (10); and the live HTAP `DwDeltaTable` delta table (10).
  - **Wave 14 (sections 39-43, 50 new theorems, 35 new private lemmas)**: online vacuum (pre-rename errors preserve `pager.db`, an empty WAL before the rename, live keys conserved with no resurrection, compaction leaves zero dead pages) and the staged-block / mins-replay `EIO` fixes (10, plus 2); release stripping (header kept, only debug custom sections dropped, never grows; now the native `--wasm-strip`) and the zero-allocation ordered-lane load fast path (empty snapshot, strictly ascending PKs, equal to the general put) (10, plus 13); broadcast `INNER` / `LEFT` and co-partitioned joins equal to the oracle, the aggregate homomorphism, `SIDX` scatter-gather exactness and 2PC `COMMIT` coalescing that holds replies until synced (10, plus 10); change-stream watermark monotonicity, exact dedup, primary / quorum / high-water gating, fail-closed gaps and leaderless-window rediscovery (10); and `dw_dist_htap` vector watermarks with `ADBE` suite dispatch, header-bound HKDF info, zero key / salt rejection, the length pre-guard, unique chunk nonces and anti-rollback (10, plus 10).
- **Extracted-Code Lean 4 Proofs (Wave 15)**
  - **Artifacts**: `bench/verify/db/AlienDbExtracted.lean` (generated by `alien-lean` from six shipped `lib/db` modules), `bench/verify/db/AlienDbExtractedProof.lean`, `bench/verify/db/check-db-extraction.aln`
  - **Proof count & audit**: **30 sealed public theorems** (`27` private lemmas, `57` total; `0 sorry`, Init-only, only standard axioms, every public theorem `#print axioms` audited) stated directly over the extracted definitions, so there is no hand-written model in between.
  - **Scope**: `backup_enc` `ADBE` v1 u32, suite, chunk-count and tag-overhead fixnum bounds (8); `embed_wasm_wal` `ADBW` v2/v3 frame u32, frame-length, opcode and overflow bounds (7); `types` u60 / i61 range predicates and size caps with `pager_wb` `APG1` `fixp` parity and `layout_word` injectivity (8); `pager_vacuum` error-code positivity and pairwise distinctness (2); `dw_dist_htap` `ShardRange` ownership and disjointness (5).
  - **Drift gate**: `check-db-extraction.aln --check` re-runs `alien-lean` and fails if the checked-in extraction differs, and `make verify-db` runs it before checking `AlienDbSafety.lean` and `AlienDbExtractedProof.lean`.
- **Deterministic Crash Simulation & Live Jepsen**
  - **Artifacts**: `tests/db/run_db_tests.aln`, `tests/db/w11_dist_alnr_jepsen_test.aln`
  - **Scope & Guarantee**: **100 deterministic `ChaosDisk` crash seeds** (power loss, torn WAL tails, bit flips, EIO fencing) + a live multi-process `ALNR` Jepsen run (real `kill -9` of shard processes, 2PC recovery, quorum replication and failover).
- **Wave 9 Chaos & Wave 10 AlienQL Suites**
  - **Artifacts**: `tests/db/w9_chaos_suite_test.aln`, `tests/db/aql_engine_w10_test.aln`
  - **Scope & Guarantee**: **600/600** corruption and torn-frame cases and **500/500** SSI chaos schedules; AQL engine, composite-index, join, window, aggregate and materialized-view checks.
- **Wave 10 Cycle 6 AQL Property & Chaos Swarm**
  - **Artifact**: `tests/db/w10_aql_chaos_c6_test.aln`
  - **Scope & Guarantee (1,300/1,300 trials, 0 failures):**
    - 500 `cidx` composite-key ordering, NUL-freedom, `-0.0 == +0.0` and prefix / range-scan trials.
    - 500 `aql` differential trials (hash == sort-merge == nested-loop `INNER` / `LEFT` joins, `aql-sum-ge`, `aql-agg-group`, windows, materialized-view refresh parity).
    - 300 adversarial pager / WAL / JSONB / FTS / HNSW inputs (torn WAL frames, corrupt page CRCs, edge-case Unicode / empty / huge documents, malformed vector queries).
- **Wave 11 Cycle 7 Property, Differential & Chaos Swarm**
  - **Artifact**: `tests/db/w11_chaos_c7_test.aln` (`--acr --strict-types -O2`)
  - **Scope & Guarantee (1,800/1,800 trials, 0 failures):**
    - 500 cost-based `aql_opt` plans against a brute-force scan oracle and 400 branching, time-travel, diff and 3-way merge trials.
    - 400 bulk `OrdTree` ingest trials against sequential `db-snap-put` and 400 3-tier `WalWriter` trials (fencing, checkpoints, torn-tail recovery).
    - 100 live `acr_dist_alnr` trials on a live 2-shard x 3-replica (6-process) loopback TCP cluster (90 randomized 2PC transfers with hybrid RRF checks, 5 dangling-prepare recoveries, 5 isolated-primary quorum rejections).
- **Wave 12 Cycle 8 Property, Differential & Chaos Swarm**
  - **Artifact**: `tests/db/w12_chaos_c8_test.aln` (`--acr --strict-types -O2`)
  - **Scope & Guarantee (2,500/2,500 trials, 0 failures):**
    - 500 `wal_fast` trials (modes, checkpoints, torn-tail recovery, token fencing, reopen continuity) and 600 `jsonb_gin` trials (nested documents, arrays, updates, deletes, numeric canonicalization) against a `jsonb-contains?` oracle plus a covering-tuple equality oracle.
    - 500 `ai_memory` trials (multimodal recall, graph / namespace / metadata isolation, temporal decay, episode fork / diff / merge / conflict / time travel) against a brute-force oracle, and 500 `dw_live_bridge` micro-batch trials (negative and boundary PKs, emptied partitions, truncated WAL) against a full `dw-db-ingest-snap` rebuild.
    - 400 live trials on a multi-process `acr_dist_alnr` TCP cluster (2PC transfers, reaper, paged split / merge, keep-alive mTLS pool with FD stability) plus `embed_lite_wasm` / `embed_wasm` staging atomicity.
- **Wave 13 Cycle 9 Property, Differential & Chaos Swarm**
  - **Artifact**: `tests/db/w13_chaos_c9_test.aln` (`--acr --strict-types -O2`)
  - **Scope & Guarantee (3,000/3,000 trials, 0 failures, `lingering=0` processes at exit):**
    - 600 pager trials: 450 `pager-open-wb` schedules, 100 `pager-nowal` bulk ingests with `fdatasync` checkpoints and 50 `pager-mmap-get` error fences.
    - 600 `embed_wasm_wal` trials: 400 native and 200 real `wasm32 --lib` runs (`embed_lite_wasm` + `embed_wasm_wal`) under Node.
    - 600 `dw_htap_delta` trials against a full-rebuild oracle: 420 micro-batches, 60 compactions, 60 stale `(tx-id, lsn)` fences and 60 ADBW WAL replays (valid, torn tail, corrupted).
    - 600 live 4-shard distributed AQL trials over TCP and mTLS (scan, aggregate, top-k, RRF) with pipelined `ROLE` / `PUT` fencing, and 600 live `rf = 3` rolling-membership trials (`REMOVE_REPLICA`, `ADD_REPLICA`, `OP_SNAP_CHUNK` rejoin, `kill -9`, promotion).
- **Wave 14 Cycle 10 Property, Differential & Chaos Swarm**
  - **Artifact**: `tests/db/w14_chaos_c10_test.aln` (`--acr --strict-types -O2`; the `strace` and Node parts print `[SKIP]` when the tool is absent)
  - **Scope & Guarantee (3,500/3,500 trials, 0 failures, `lingering=0` processes at exit):**
    - Swarm 1 (700): `pager_vacuum`, `pschema-vacuum` and write-buffered vacuums plus the batch inline codec against models, and real `strace` fault injection into a vacuum child (`fdatasync` `EIO`, `pwrite64` `ENOSPC`, `renameat` `EIO` and `renameat` `SIGKILL`), each verified to have fired and to reopen intact.
    - Swarm 2 (700): native `--wasm-strip` builds checked against the plain build minus its debug sections, ordered-lane loads and `ColSegment` fills, native `embed_wasm_wal`, and 200 real `wasm32 --lib` trials under Node on a stripped module with zero imports.
    - Swarm 3 (700): 4- and 8-shard `dw_dist_htap` schedules against a union-rebuild oracle, and `backup_enc` Suite 1 and Suite 2 round trips, tampering and rollback.
    - Swarm 4 (700): live 4-shard broadcast and co-partitioned joins, pushed-down aggregates and `SIDX` lookups alternating plaintext TCP and mTLS, plus mTLS handshake and shutdown checks.
    - Swarm 5 (700): live 4 x 3 replicated change streams with leader failover and leaderless-window rediscovery.
- **Differential & Storage/Wire Chaos Fuzzers**
  - **Artifacts**: `tests/db/fuzz_db_test.aln`, `tests/db/fuzz_storage_wire_test.aln`
  - **Scope & Guarantee**: **3,150+ seeded fuzz cases** testing packed B+Tree bulk delete/reinsert, 500 corrupt mutations + every-offset truncation across Manifest/Ckpt/WAL binary codecs (`xa-try` 0 traps), multi-table SI schedules, SQL rendering quoting/escaping.
  - Also verifies AQL SIMD / index / scalar aggregate parity, 256-slot `fd-mmap-*` ABA exhaustion, and 1..128-entry `io_uring` batch boundaries under `--gc-size 65536`.

---

## 11. Head-to-Head Benchmarks (7 Databases + Mobile Hardware)

All comparisons use identical datasets, schemas, and strictly asserted bit-exact checksums (`bench/db/bench_aliendb.aln`, `bench/db/bench_graph_alndb.aln`, `bench/db/bench_oss_dbs.cpp`, `bench/db/bench_embed_c.c`).

**AlienDB (AlienQL)** is the native typed path (`db.dsl` queries, `db.store`, `db.aql`, `db.pager`, `db.vector`, `db.fts` and `db.jsonb` called directly); AlienDB has no SQL execution path to benchmark. OSS rows come from the recorded runs named in each table; where a row was not measured it shows `--`.

<blockquote>

**`OLTP, WAL & DISTRIBUTED`**

- **Durable OLTP:** `14,323 TPS` durable TPCB with `fsync` (`1.6x-1.7x` PostgreSQL 17.2 across all `8` configs)
- **Distributed `ALNR`:** `262.9k` 8-shard async ops/s and `6,330` `fsync` 2PC transfers/s
- **10M bulk ingest:** `1.40x` faster than LMDB (no-WAL) and `3.72x` faster than RocksDB (WAL)
- **Live Zero-ETL HTAP:** `53.4x` faster incremental delta apply vs rebuild

</blockquote>

<blockquote>

**`EMBEDDED, EDGE WASM & SIZE`**

- **Embedded reads & analytics:** `8.3x-17.2x` faster `500k` PK lookups and `5.4x-31.1x` faster `1M` columnar aggs
- **Compact footprints:** `84.25 KiB` gz `embed_lite_wasm` (`3.90x` smaller than `sql.js`) and `190.8 KiB` gz arm64 C-ABI
- **Edge Wasm queries:** `48x-66x` faster `wasm32` PK lookups than `sql.js` (`5/5` sweep at `16 MiB` nursery)
- **`ADBW` v3 Wasm WAL:** `8.71x` (Node) / `13.20x` (Bun) faster cold reload, `44.7x` less write amplification, and `3.93x-4.00x` faster commits than `sql.js`

</blockquote>

<blockquote>

**`PROOFS & RELIABILITY`**

- **Machine-checked proofs:** `396` public proofs (`356` model + `30` extracted-code + `10` `--verify`, `0 sorry`)
- **Strict build gate:** `63/63` `lib/db` modules passing `--strict-types -O2`
- **Chaos testing:** `12,100` chaos-swarm trials (`0` lingering processes)

</blockquote>

Every number above comes from `bench/db/results_*.json`; see full per-wave breakdowns below ([W15-2](#w15-2-adbw-v3-wasm-wal-snapshots--wasm32-rerun), [W12-0](#w12-0-lite-profile-binary-sizes-remeasured-in-w13-2--w14--w15), [W14-1](#w14-1-pager-vs-lmdb--rocksdb-and-online-vacuum), [W14-2](#w14-2-wasm32-vs-sqljs-wasm-wal-persistence--release-sizes), [W14-3](#w14-3-distributed-alnr-joins--change-streams), [W14-4](#w14-4-htap-and-encrypted-backup), [W13-1](#w13-1-write-buffered-pager--no-wal-bulk-ingest-vs-rocksdb-lmdb--sqlite3), [W13-2](#w13-2-wasm32-vs-sqljs-sweep--sub-100-kib-lite-wasm), [W13-3](#w13-3-async-fast-path--distributed-aql-pushdown), [W13-4](#w13-4-live-htap-into-aliendw-dwdeltatable), [W12-1](#w12-1-fast-kv-wal-and-opt-in-jsonb-containment), [W11-1](#w11-1-alnr-v1-rpc-vs-postgresql-172-tpcb-1-rtt--6-rtt)) and [Honest Remaining Gaps](#honest-remaining-gaps-wave-15).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db-1-light.svg"><img src="assets/bench/db-1-light.svg" alt="AlienDB: 500k PK Lookup (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db-2-light.svg"><img src="assets/bench/db-2-light.svg" alt="AlienDB: 50k Secondary Index (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db-3-light.svg"><img src="assets/bench/db-3-light.svg" alt="AlienDB: 1M Columnar Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db-4-light.svg"><img src="assets/bench/db-4-light.svg" alt="AlienDB: 50k Bulk Load (ms)" width="390"></picture>
</p>

### Linux x86-64: AlienDB (AlienQL) `-O2` vs 6 Popular Open-Source Databases (3-run median, ms)

**Headline results:**
- **Leads W1-W4a:** 500k PK **17.48 ms** (**8.3x** LMDB, **12.9x** SQLite `:memory:`, **17.2x** RocksDB), 50k SecIdx **5.55 ms** (**5.7x** LMDB), 1M columnar agg **1.03 ms** (**5.4x** LMDB, **7.7x** DuckDB, **31.1x** SQLite), 50k bulk **10.98 ms**.
- **2k Tx (W4b):** **0.55 ms** `:mem` (**3.7x** SQLite `:mem`), **4.12 ms** buffered WAL (**2.30 ms** `gc100`), **483 ms** Tier 2 `fdatasync` (**14.7 ms** `gc50`, faster than RocksDB `514.35 ms`, LevelDB `641.89 ms`, and LMDB `2,079.15 ms`).

<details>
<summary>Full Linux x86-64 7-database benchmark table (3-run median, ms)</summary>

- **AlienDB (AlienQL) `-O2`**
  - **W1: 500k PK:** **17.48**
  - **W2: 50k SecIdx:** **5.55**
  - **W3: 20x Agg (1M):** **1.03** col (22.2 row)
  - **W4a: 50k Bulk:** **10.98**
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** **0.55** `:mem` / **4.12** WAL (**2.30** gc100) / **483** T2 sync (**14.7** T2 gc50)
- **LMDB 0.9.33**
  - **W1: 500k PK:** 145.14
  - **W2: 50k SecIdx:** 31.86
  - **W3: 20x Agg (1M):** 5.53
  - **W4a: 50k Bulk:** 29.02
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 12.67 (`NOSYNC`) / 2,079.15 (`SYNC`)
- **SQLite3 3.46.1 (`:memory:`)**
  - **W1: 500k PK:** 225.45
  - **W2: 50k SecIdx:** 43.18
  - **W3: 20x Agg (1M):** 32.07
  - **W4a: 50k Bulk:** 43.61
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 2.02 (`:mem`)
- **SQLite3 3.46.1 (WAL)**
  - **W1: 500k PK:** 502.97
  - **W2: 50k SecIdx:** 73.85
  - **W3: 20x Agg (1M):** 32.62
  - **W4a: 50k Bulk:** 44.81
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 12.85 (`OFF`) / 32.34 (`NORMAL`)
- **LevelDB 1.23**
  - **W1: 500k PK:** 258.52
  - **W2: 50k SecIdx:** 55.59
  - **W3: 20x Agg (1M):** 28.74
  - **W4a: 50k Bulk:** 37.20
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 3.47 (`off`) / 641.89 (`on`)
- **RocksDB 9.7.3**
  - **W1: 500k PK:** 300.74
  - **W2: 50k SecIdx:** 70.88
  - **W3: 20x Agg (1M):** 54.78
  - **W4a: 50k Bulk:** 51.77
  - **W4b: 2k Tx (`:mem` / buffered WAL / `fdatasync`):** 4.37 (`off`) / 514.35 (`on`)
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

AlienDB (AlienQL) is from `bench/db/bench_aliendb.aln`.

Where OSS wins: LevelDB's buffered WAL commit (3.47 ms for 2,000 commits here) and Valkey's pipelined writes (1.60 ms) beat AlienDB's 4.12 ms buffered WAL path. In the Wave 12 `W4b_2k_wal` rerun LevelDB `sync=false` (`2.561 ms`) still leads the relational `WalSyncUnbuffered` (`3.763 ms`), while the opt-in `wal_fast` beats it (`2.021 ms`, [W12-1](#w12-1-fast-kv-wal-and-opt-in-jsonb-containment)).

### W7 AlienGraph Entity-Link Graph (10k Nodes, 200k Edges; 3-run median, ms)

**Headline results:**
- **Sweeps 5/5 graph operations:** Load 200k **21.83 ms** (**2.2x** DuckDB, **2.6x** LMDB), `obj_get` 200k **3.24 ms** (**13.6x** LMDB), `edge_range` 50k **6.03 ms** (**4.7x** LMDB).
- **O(1) counts & 2-hop:** `edge_count` 200k **4.96 ms** (**8.5x** LMDB, **48.4x** SQLite3) and 2-hop 5k **2.42 ms** (**5.7x** LMDB, **12.2x** SQLite3).

<details>
<summary>Full W7 AlienGraph 6-database benchmark table (3-run median, ms)</summary>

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

AlienGraph rows use the native `db.graph` API (`db.graph` also renders AlienGraph SQL for export only).

### W8 Native SIMD Vector Search (`db.vector`, `vector_quant`, `vector_acr`)

**10k x 128-d (`M=16, ef_con=100, ef_search=64, K=10`, single pinned core, median of 3 interleaved runs):**
- **Beats C++ `hnswlib` v0.8.0 (`-O3 -march=native`) on both datasets:** Uniform **23,528 QPS** / **956 ms** build (vs `16,866` / `1,274 ms`, higher Recall@10 `0.7098` vs `0.7094`); Clustered **69,799 QPS** / **307 ms** build (vs `48,470` / `380 ms`, Recall@10 `0.9999`).
- **Exact Flat SIMD & IVF-SQ8:** Flat Exact SIMD hits **10,614 QPS** (Uniform, `0.28 ms` build, **38x-46x** DuckDB 1.1.3); IVF-SQ8 (`nprobe=8`) hits **29,143 QPS** Uniform / **20,532 QPS** Clustered.

<details>
<summary>Full W8 10k x 128-d SIMD vector search table</summary>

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
- **1 core**: AlienDB beats `hnswlib` on all 4 metrics - Clustered build **7.76-8.10 s** vs `9.24 s`, Clustered QPS **14,585-14,884** vs `11,695`, Uniform build **18.7-20.8 s** vs `23.9 s`, Uniform QPS **9,725-10,347** vs `7,878`.
- **4 cores**: AlienDB beats 4-thread `hnswlib` on both Clustered (`vec-shared-pool` **55,186**, `--acr` replicated **54,794** vs `42,485` QPS) and Uniform (`vec-shared-pool` **37,189**, `--acr` replicated **34,104** vs `30,282` QPS).
- **8 cores**:
  - Zero-copy `vec-shared-pool` (`67.6 MB` total RAM, `0.7 ms` start, bounded width `min(nq, w)`) beats 8-thread `hnswlib` on both Clustered (**111,499** vs `83,520` QPS, **+33.5%**) and Uniform (**76,128** vs `62,035` QPS, **+22.8%**).
  - `--acr` replicated dynamic micro-batch pool (`vec-acr-pool-*`) hits **66,715** Clustered / **48,888** Uniform with chunked `<= 32 MiB` flat+graph transfer supporting `> 64 MiB` indexes.
- **Wave 9 1M x 128-d (`bench/db/bench_vector_1m.aln` vs `bench/db/bench_vector_1m_oss.cpp`, 64-cluster SIFT-class data, exact streaming ground truth untimed, `taskset -c 0-7`)**:
  - AlienDB (AlienQL) `CompactSq8` (`nlist=64`, `nprobe=3`, rerank 64) builds in **1,860 ms** on 1 thread with **133.5 MiB** index RAM (`216-263 MiB` peak RSS) and answers **202 QPS** with disk rerank on 1 thread / **951 QPS** on 8 threads at Recall@10 **0.9665**; `CompactBq1` reaches **3,134 / 5,594 QPS** (1T / 8T) in **26.7 MiB**.
  - C++ `hnswlib` builds in **36,016 ms** on 8 threads with **1,228.6 MiB** peak RSS and answers **6,464 / 22,859 QPS** (1T / 8T) at Recall@10 **0.6375**: `hnswlib` wins raw QPS, AlienDB wins build time, memory and recall.
- **Wave 9 100k x 128-d filtered HNSW**:
  - At 1% selectivity the adaptive planner (exact SIMD pre-filter) answers **29,789 QPS** (Recall@10 **1.0000**) vs `hnswlib` filter functor **451 QPS** (0.9995).
  - At 5% the ACORN-style 2-hop path answers **1,900 QPS** (0.9405) while `hnswlib` answers **3,125 QPS** (0.9995), so `hnswlib` wins at 5%. Build: AlienDB 7,914 ms vs `hnswlib` 10,419 ms (1 thread).
- **100k x 128-d Compressed Quantization (`bench/db/bench_vector_quant.aln`, raw `f32` = `51.2 MB`)**:
  - `Bq1Index` (`1.6 MB` codes = **32x smaller**) hits **25,082 QPS** raw / **8,965 QPS** (`nl=64, np=8, os=20`) + rerank (**+52.1%**).
  - `Pq8Index` hits **0.9705** Recall@10 at `3.2 MB` (**16x smaller**) and **1.0000** Recall@10 at `6.4 MB` (**8x smaller**).

### W9 Pure BM25 Full-Text Search, Hybrid RRF & Binary JSONB (`db.fts`, `db.jsonb`, 5-run median, pinned core)

**Headline results:**
- **BM25 FTS vs SQLite 3.46.1 FTS5:** **1.51x** build (`86.13` vs `129.68 ms`), **55.0x** 1-term (`312,379 QPS`), **12.9x** 2-term AND (`239,774 QPS`), **21.2x** 3-term OR (`36,121 QPS`).
- **JSONB GIN & Hybrid RRF:** GIN `@>` hits **39,534 QPS** (**162x** unindexed SQLite; SQLite 3-col expr idx wins `3.3x`, superseded by `JsonbExprIdx` below); Hybrid HNSW + BM25 RRF runs at **12,321 QPS** (`0.081 ms/q`).

<details>
<summary>Full W9 BM25 FTS, Hybrid RRF & JSONB table (5-run median)</summary>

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

### W11-2 1M-Row 16 MiB Pager vs RocksDB, LMDB & SQLite3

**1,000,000 scattered keys, fixed 16 MiB pool (`bench/db/bench_pager_alndb.aln` vs `bench/db/bench_pager_oss.cpp`, `bench/db/results_pager_w11.json`): median of 5 interleaved runs (AlienDB and OSS processes alternate), identical checksums. The batched pool path sweeps RocksDB, LMDB and SQLite3 4/4.**

- **Batched pool path:** Load **764.1 ms** (RocksDB `810.2`, **1.06x**), Point Get **451.8 ms** (LMDB `699.2`, **1.55x**), Range Scan **11.4 ms** (LMDB `23.3`, **2.04x**), Update 200k **133.9 ms** (RocksDB `174.4`, **1.30x**).
- **Single-row `pg/pager-put`:** the leaf and parent cursor hints cut the 1M load from `979.1 ms` (pre-wave tree, same flags) to **839.3 ms** (14% faster), still `3.6%` behind RocksDB's `810.2 ms`.
- **Opt-in mmap read path:** `pager-mmap-get` answers 1M gets in **362.4 ms** (**1.93x** LMDB) and scans in **9.0 ms** (**2.58x** LMDB).

<details>
<summary>Full W11-2 1M-row 16 MiB pager table (median of 5, ms)</summary>

- **AlienDB batch** (`pg/pager-put-batch` / `pg/pager-update-batch`)
  - **Load 1M:** 764.1
  - **Point Get 1M:** 451.8
  - **Range Scan 10k x 100:** 11.4
  - **Random Update 200k:** **133.9**
- **AlienDB single-row (`pg/pager-put` / `pg/pager-get`)**
  - **Load 1M:** 839.3
  - **Point Get 1M:** 439.4
  - **Range Scan 10k x 100:** 11.7
  - **Random Update 200k:** 143.0
- **AlienDB opt-in mmap (`db.pager_mmap`, writes through the pool)**
  - **Load 1M:** **739.8**
  - **Point Get 1M:** **362.4**
  - **Range Scan 10k x 100:** **9.0**
  - **Random Update 200k:** 139.1
- **RocksDB 9.7.3 (16 MiB cache + 16 MiB memtable, WAL `sync=false`)**
  - **Load 1M:** 810.2
  - **Point Get 1M:** 3,345.4
  - **Range Scan 10k x 100:** 176.8
  - **Random Update 200k:** 174.4
- **LMDB 0.9.33 (`MDB_NOSYNC`, whole-file mmap)**
  - **Load 1M:** 1,554.1
  - **Point Get 1M:** 699.2
  - **Range Scan 10k x 100:** 23.3
  - **Random Update 200k:** 557.0
- **SQLite3 (system library, WAL, `synchronous=OFF`, 16 MiB cache)**
  - **Load 1M:** 1,817.4
  - **Point Get 1M:** 1,509.2
  - **Range Scan 10k x 100:** 86.5
  - **Random Update 200k:** 1,074.6

</details>

Updates use `pager-update-batch`: a stable key-sorted walk (last write wins) that locates each leaf once from a cached parent and overwrites the run in place. Full leaves cascade a redistribution through one or two neighbours before splitting.

The campaign ran on a shared x86-64 VM (load average about 45), so absolute times are noisier than the Wave 10 run (`786.6 / 411.9 / 9.9 / 118.5 ms`); compare rows within one table.

- **Larger-than-pool scaling (`--run scale`, fixed 16 MiB pool, Wave 10 run)**:
  - **2M rows** (`2.2x` pool): load `5.63 s` = `355k puts/s`, get `1.87 s` = `535k gets/s`, scan `32.1 ms`, update `947 ms`, `fd 3->3, err=0`.
  - **5M rows** (`5.5x` pool): `22,606` pages, `2.58 s` 1M gets, `44.8 ms` scan, `fd 3->3, err=0`. Hardened by 45-check mutation-tested `tests/db/pager_chaos_test.aln` + 48-check `tests/db/w8_wal_pager_test.aln`; the WAL-logged sorted bulk load of the Wave 8 run took `37.5-38.9 ms` for 1M rows.

### W11-2 10M-Row `pager_schema` & Opt-In mmap vs RocksDB & LMDB

**`bench/db/bench_10m_pager.aln` vs `bench/db/bench_10m_oss.cpp` (`bench/db/results_pager_w11.json`, median of 5 interleaved runs, ms): every AlienDB read checksum matches its closed form in every run, and OSS checksums are identical.**

- **16 MiB pool + covering index sweeps RocksDB 9.7.3 5/5:** Load **5,755.6** (**1.77x**), Get 1M **3,423.1** (**1.40x**), Index Eq **305.6** (**1.50x**), Index Range **46.0** (**2.85x**), Scan **42.1** (**3.67x**) in `165 MiB` VmHWM.
- **Opt-in mmap mode beats LMDB 0.9.33 3/5 at 10M:** Index Eq **93.8** vs `135.1` (**1.44x**), Index Range **19.6** vs `25.6` (**1.31x**), Scan **18.5** vs `28.8` (**1.56x**). LMDB wins Load (`2,642.2` vs `5,762.3`) and Get 1M (`1,108.8` vs `1,140.1`, `2.8%`).
- **At 1M rows mmap mode beats LMDB 4/5:** Get **744.9** vs `768.8`, Eq **59.4** vs `68.6`, Range **14.4** vs `17.3`, Scan **12.7** vs `23.3`; LMDB wins Load (`257.3` vs `559.5`).

<details>
<summary>Full W11-2 10M-row and 1M-row pager_schema tables (median of 5, ms)</summary>

**10M rows:**

- **AlienDB pool + covering index**
  - **Load:** 5,755.6
  - **Get 1M:** 3,423.1
  - **Index Eq 100k:** 305.6
  - **Index Range 10k x 25:** 46.0
  - **Scan 10k x 100:** 42.1
  - **VmHWM:** 165 MiB
- **AlienDB mmap + covering index**
  - **Load:** 5,762.3
  - **Get 1M:** 1,140.1
  - **Index Eq 100k:** **93.8**
  - **Index Range 10k x 25:** **19.6**
  - **Scan 10k x 100:** **18.5**
  - **VmHWM:** 902 MiB
- **AlienDB pool, standard index (pre-wave tree)**
  - **Load:** 5,860.8
  - **Get 1M:** 3,510.6
  - **Index Eq 100k:** 668.9
  - **Index Range 10k x 25:** 227.7
  - **Scan 10k x 100:** 40.2
  - **VmHWM:** 168 MiB
- **RocksDB 9.7.3**
  - **Load:** 10,212.9
  - **Get 1M:** 4,782.0
  - **Index Eq 100k:** 457.1
  - **Index Range 10k x 25:** 131.4
  - **Scan 10k x 100:** 154.2
  - **VmHWM:** 48 MiB
- **LMDB 0.9.33 (whole-file mmap)**
  - **Load:** **2,642.2**
  - **Get 1M:** **1,108.8**
  - **Index Eq 100k:** 135.1
  - **Index Range 10k x 25:** 25.6
  - **Scan 10k x 100:** 28.8
  - **VmHWM:** 647 MiB

**1M rows:**

- **AlienDB mmap + covering index**
  - **Load:** 559.5
  - **Get 1M:** **744.9**
  - **Index Eq 100k:** 59.4
  - **Index Range 10k x 25:** 14.4
  - **Scan 10k x 100:** **12.7**
  - **VmHWM:** 185 MiB
- **AlienDB pool + covering index**
  - **Load:** 587.1
  - **Get 1M:** 836.7
  - **Index Eq 100k:** **58.4**
  - **Index Range 10k x 25:** **12.3**
  - **Scan 10k x 100:** 18.6
  - **VmHWM:** 120 MiB
- **RocksDB 9.7.3**
  - **Load:** 990.5
  - **Get 1M:** 3,841.0
  - **Index Eq 100k:** 289.0
  - **Index Range 10k x 25:** 111.4
  - **Scan 10k x 100:** 131.8
  - **VmHWM:** 40 MiB
- **LMDB 0.9.33 (whole-file mmap)**
  - **Load:** **257.3**
  - **Get 1M:** 768.8
  - **Index Eq 100k:** 68.6
  - **Index Range 10k x 25:** 17.3
  - **Scan 10k x 100:** 23.3
  - **VmHWM:** 73 MiB

</details>

Covering indexes removed the per-candidate primary lookup that let RocksDB lead 10M secondary lookups in Wave 10 (`668.9` to `305.6 ms` equality, `227.7` to `46.0 ms` range). The pre-wave build predates the closed-form read check, so its row is for scale only.

Honest gaps: **LMDB wins bulk load at 1M and 10M and 10M gets by `2.8%`**, and mmap mode spends far more memory (`902 MiB` VmHWM vs `165 MiB` in pool mode and `48 MiB` for RocksDB).

### W12-2 Inline mmap Pager vs RocksDB, LMDB & SQLite3

**`bench/db/bench_10m_pager.aln` vs `bench/db/bench_10m_oss.cpp` and `bench/db/bench_pager_alndb.aln` vs `bench/db/bench_pager_oss.cpp` ([`results_pager_w11.json`](../bench/db/results_pager_w11.json), `wave_12_2`): median of 5 runs per arm, ms.** The host was a shared 192-vCPU x86-64 VM (load average 25 to 50); every 10M run compares all four read checksums with their closed forms, and OSS checksums are identical.

- **10M rows, 16 MiB pool + covering index, sweeps RocksDB 9.7.3 5/5:** Load **4,131.6** vs `10,322.9` (**2.50x**; down **32%** from `6,079.8` before the wave), Get 1M **3,916.7** vs `5,796.1`, Index Eq **320.2** vs `502.7`, Index Range **49.3** vs `139.8`, Scan **46.0** vs `155.2`, in `171 MiB` VmHWM.
- **10M rows, opt-in inline tables with mmap, beat LMDB 0.9.33 4/5:** Get 1M **1,111.4** vs `1,125.8`, Index Eq **106.4** vs `140.4`, Index Range **20.5** vs `26.7`, Scan **27.4** vs `29.7`, with a smaller `626 MiB` VmHWM vs `647 MiB`. LMDB wins Load (`2,665.7` vs `5,839.0`; LMDB writes no WAL).
- **1M scattered keys, 16 MiB pool:** `pager-put-batch` sweeps the best OSS arm 4/4 (Load **800.1** vs RocksDB `807.9`, Get **428.3** vs LMDB `699.1`, Scan **10.4** vs LMDB `23.2`, Update 200k **127.3** vs RocksDB `164.8`); the opt-in mmap path gets in **375.5** and scans in **9.6**.
- **Clustered single puts (`pager_gap`):** 1M single `pager-put` calls from 64 interleaved ascending streams inside existing leaves drop from `7.39 G` to `6.68 G` user-mode instructions (**9.6%**) and from `1.48 G` to `1.29 G` median cycles.

<details>
<summary>Full W12-2 10M-row and 1M-row tables (median of 5, ms)</summary>

**10M rows:**

- **AlienDB pool + covering (heap layout)**
  - **Load:** 4,131.6
  - **Get 1M:** 3,916.7
  - **Index Eq 100k:** 320.2
  - **Index Range 10k x 25:** 49.3
  - **Scan 10k x 100:** 46.0
  - **VmHWM:** 171 MiB
- **AlienDB inline tables + mmap**
  - **Load:** 5,839.0
  - **Get 1M:** **1,111.4**
  - **Index Eq 100k:** 106.4
  - **Index Range 10k x 25:** **20.5**
  - **Scan 10k x 100:** 27.4
  - **VmHWM:** 626 MiB
- **AlienDB heap layout + mmap**
  - **Load:** 4,436.9
  - **Get 1M:** 1,232.2
  - **Index Eq 100k:** **104.9**
  - **Index Range 10k x 25:** 20.6
  - **Scan 10k x 100:** **18.3**
  - **VmHWM:** 906 MiB
- **AlienDB pool + covering, before the wave**
  - **Load:** 6,079.8
  - **Get 1M:** 3,719.7
  - **Index Eq 100k:** 303.0
  - **Index Range 10k x 25:** 46.1
  - **Scan 10k x 100:** 42.4
  - **VmHWM:** 165 MiB
- **RocksDB 9.7.3**
  - **Load:** 10,322.9
  - **Get 1M:** 5,796.1
  - **Index Eq 100k:** 502.7
  - **Index Range 10k x 25:** 139.8
  - **Scan 10k x 100:** 155.2
  - **VmHWM:** 48 MiB
- **LMDB 0.9.33 (whole-file mmap)**
  - **Load:** **2,665.7**
  - **Get 1M:** 1,125.8
  - **Index Eq 100k:** 140.4
  - **Index Range 10k x 25:** 26.7
  - **Scan 10k x 100:** 29.7
  - **VmHWM:** 647 MiB

**1M scattered keys (after the wave):**

- **AlienDB batch** (`pager-put-batch` / `pager-update-batch`)
  - **Load 1M:** 800.1
  - **Point Get 1M:** 428.3
  - **Range Scan 10k x 100:** 10.4
  - **Random Update 200k:** **127.3**
- **AlienDB single-row (`pager-put` / `pager-get`)**
  - **Load 1M:** 991.3
  - **Point Get 1M:** 445.0
  - **Range Scan 10k x 100:** 11.5
  - **Random Update 200k:** 136.1
- **AlienDB opt-in mmap**
  - **Load 1M:** **748.0**
  - **Point Get 1M:** **375.5**
  - **Range Scan 10k x 100:** **9.6**
  - **Random Update 200k:** 158.8
- **RocksDB 9.7.3**
  - **Load 1M:** 807.9
  - **Point Get 1M:** 3,346.1
  - **Range Scan 10k x 100:** 177.8
  - **Random Update 200k:** 164.8
- **LMDB 0.9.33**
  - **Load 1M:** 1,611.0
  - **Point Get 1M:** 699.1
  - **Range Scan 10k x 100:** 23.2
  - **Random Update 200k:** 536.9
- **SQLite3 (system library, WAL)**
  - **Load 1M:** 1,946.9
  - **Point Get 1M:** 1,435.0
  - **Range Scan 10k x 100:** 88.1
  - **Random Update 200k:** 1,062.8

</details>

Honest gaps: the single-row 1M `pager-put` load (`991.3 ms`) trails RocksDB (`807.9 ms`) and missed the wave's `760 ms` target; the 10M inline mmap get (`1,111.4 ms`) missed its `950 ms` target; LMDB still wins the 10M load. The heap-layout mmap arm has the fastest index equality and scan reads but uses `906 MiB`.

### W13-1 Write-Buffered Pager & No-WAL Bulk Ingest vs RocksDB, LMDB & SQLite3

**`bench/db/bench_pager_alndb.aln` vs `bench/db/bench_pager_oss.cpp` and `bench/db/bench_10m_pager.aln` vs `bench/db/bench_10m_oss.cpp` ([`results_pager_w11.json`](../bench/db/results_pager_w11.json), `wave_13_1`): median of 7 rounds (1M) and 5 rounds (10M) in rotating arm order, ms.** The host was a shared 192-vCPU x86-64 VM (load average 35 to 100 during the 1M campaign, 41 to 66 during the 10M campaign). Every 10M run matches all four read checksums with their closed forms, and OSS checksums are identical. RocksDB, LMDB and SQLite3 run in the same configurations as W11-2.

- **1M single-row puts, 16 MiB pool:** `pager-open-wb` loads in **721.8 ms** vs RocksDB `906.5` (**1.26x**; `857.5 ms` unbuffered, `949.8 ms` before the wave) and sweeps the best OSS arm 4/4: Get **513.4** vs LMDB `825.5`, Scan **11.8** vs LMDB `26.3`, Update 200k **139.3** vs RocksDB `193.1`.
- **1M batches:** write-buffered **710.9 ms** and plain `pager-put-batch` **740.9 ms** (`836.5` before the wave), both 4/4.
- **10M rows, 16 MiB pool + covering index, WAL-logged:** Load **3,118.9** vs RocksDB `10,907.6` (**3.5x**, down from `4,002.3` before the wave), sweeping RocksDB 5/5 (Get 1M `4,001.9` vs `6,750.4`, Eq `325.8` vs `2,218.4`, Range `47.3` vs `149.9`, Scan `44.8` vs `167.0`) in `170 MiB` VmHWM.
- **10M WAL-logged inline mmap:** Load drops from `5,268.5` to **3,777.4 ms**; it beats LMDB on Get (`1,282.2` vs `1,289.7`), Eq (`114.0` vs `161.1`), Range (`20.5` vs `29.8`), Scan (`29.6` vs `34.0`) and VmHWM (`620` vs `647 MiB`), while LMDB wins Load (`2,780.1`).
- **10M no-WAL bulk ingest (`pschema-nowal`) + `fdatasync` checkpoint vs LMDB 0.9.33**, every campaign reported:
  - Pooled over 24 rounds (four campaigns of the final load path): Load **2,616.3** vs `2,709.0`, Load + checkpoint **2,835.2** vs `2,958.1`, Get **1,122.6** vs `1,166.4`, Eq **108.9** vs `143.3`, Range **20.9** vs `28.0`, Scan **28.5** vs `31.9`, VmHWM **622.5** vs `647 MiB` (7/7).
  - Dedicated paired campaign (9 rounds, alternating which engine runs first): Load **2,560.1** vs `2,697.5` (8 of 9 rounds won), Load + checkpoint **2,793.2** vs `2,905.8`; Get loses by 2% (`1,161.4` vs `1,139.1`).
  - Full 7-arm campaign: Load `2,798.4` vs LMDB **2,780.1** (0.7% behind) and Load + checkpoint `3,020.4` vs **3,012.2**, while the four reads and VmHWM win.

<details>
<summary>Full W13-1 1M-row and 10M-row tables (ms)</summary>

**1M scattered keys, 16 MiB pool (median of 7):**

- **AlienDB write-buffered single-row** (`pager-open-wb`)
  - **Load 1M:** 721.8
  - **Point Get 1M:** 513.4
  - **Range Scan 10k x 100:** 11.8
  - **Random Update 200k:** 139.3
- **AlienDB write-buffered batch**
  - **Load 1M:** **710.9**
  - **Point Get 1M:** 471.2
  - **Range Scan 10k x 100:** 12.1
  - **Random Update 200k:** 152.8
- **AlienDB batch (`pager-put-batch` / `pager-update-batch`)**
  - **Load 1M:** 740.9
  - **Point Get 1M:** 441.5
  - **Range Scan 10k x 100:** 10.4
  - **Random Update 200k:** **131.0**
- **AlienDB single-row (`pager-put` / `pager-get`)**
  - **Load 1M:** 857.5
  - **Point Get 1M:** 451.6
  - **Range Scan 10k x 100:** 11.0
  - **Random Update 200k:** 136.0
- **AlienDB opt-in mmap**
  - **Load 1M:** 740.7
  - **Point Get 1M:** **342.7**
  - **Range Scan 10k x 100:** **9.1**
  - **Random Update 200k:** 156.8
- **AlienDB single-row, before the wave**
  - **Load 1M:** 949.8
  - **Point Get 1M:** 464.9
  - **Range Scan 10k x 100:** 11.4
  - **Random Update 200k:** 148.5
- **AlienDB batch, before the wave**
  - **Load 1M:** 836.5
  - **Point Get 1M:** 456.9
  - **Range Scan 10k x 100:** 11.4
  - **Random Update 200k:** 141.5
- **RocksDB 9.7.3**
  - **Load 1M:** 906.5
  - **Point Get 1M:** 3,977.1
  - **Range Scan 10k x 100:** 193.2
  - **Random Update 200k:** 193.1
- **LMDB 0.9.33**
  - **Load 1M:** 1,823.5
  - **Point Get 1M:** 825.5
  - **Range Scan 10k x 100:** 26.3
  - **Random Update 200k:** 579.0
- **SQLite3 (system library, WAL)**
  - **Load 1M:** 2,173.5
  - **Point Get 1M:** 1,679.3
  - **Range Scan 10k x 100:** 86.2
  - **Random Update 200k:** 1,295.6

**10M rows, 16 MiB pool (median of 5):**

- **AlienDB pool + covering, WAL-logged**
  - **Load:** 3,118.9
  - **Load + ckpt:** 3,246.6
  - **Get 1M:** 4,001.9
  - **Index Eq 100k:** 325.8
  - **Index Range 10k x 25:** 47.3
  - **Scan 10k x 100:** 44.8
  - **VmHWM:** 170 MiB
- **AlienDB pool + covering, before the wave**
  - **Load:** 4,002.3
  - **Load + ckpt:** 4,101.2
  - **Get 1M:** 4,055.0
  - **Index Eq 100k:** 333.4
  - **Index Range 10k x 25:** 48.8
  - **Scan 10k x 100:** 43.5
  - **VmHWM:** 169 MiB
- **AlienDB inline mmap, WAL-logged**
  - **Load:** 3,777.4
  - **Load + ckpt:** 3,837.8
  - **Get 1M:** 1,282.2
  - **Index Eq 100k:** 114.0
  - **Index Range 10k x 25:** **20.5**
  - **Scan 10k x 100:** 29.6
  - **VmHWM:** 620 MiB
- **AlienDB inline mmap, WAL-logged, before the wave**
  - **Load:** 5,268.5
  - **Load + ckpt:** 5,316.3
  - **Get 1M:** **1,147.4**
  - **Index Eq 100k:** **113.9**
  - **Index Range 10k x 25:** 21.4
  - **Scan 10k x 100:** **29.4**
  - **VmHWM:** 626 MiB
- **AlienDB inline mmap, no-WAL bulk ingest**
  - **Load:** 2,798.4
  - **Load + ckpt:** 3,020.4
  - **Get 1M:** 1,224.6
  - **Index Eq 100k:** 117.1
  - **Index Range 10k x 25:** 21.5
  - **Scan 10k x 100:** 29.9
  - **VmHWM:** 622 MiB
- **RocksDB 9.7.3**
  - **Load:** 10,907.6
  - **Load + ckpt:** 10,978.4
  - **Get 1M:** 6,750.4
  - **Index Eq 100k:** 2,218.4
  - **Index Range 10k x 25:** 149.9
  - **Scan 10k x 100:** 167.0
  - **VmHWM:** **49 MiB**
- **LMDB 0.9.33 (whole-file mmap)**
  - **Load:** **2,780.1**
  - **Load + ckpt:** **3,012.2**
  - **Get 1M:** 1,289.7
  - **Index Eq 100k:** 161.1
  - **Index Range 10k x 25:** 29.8
  - **Scan 10k x 100:** 34.0
  - **VmHWM:** 647 MiB

An earlier full campaign at a higher host load (load average 87 to 139, before the type-checked inline encoder landed) is kept under `campaign1` in the JSON: there the no-WAL arm trailed LMDB on load (`3,081.2` vs `2,966.5 ms`) and load + checkpoint (`3,259.2` vs `3,221.0 ms`) while winning the four reads and VmHWM.

</details>

Honest gaps: LMDB still leads the WAL-logged 10M load and the full-run no-WAL load; the write buffer trades point-get speed for load speed (`513.4` vs `451.6 ms` unbuffered); the WAL-logged inline mmap get rose from `1,147.4` to `1,282.2 ms` in this campaign; and the mmap modes use `620` to `622 MiB` against `170 MiB` for the pool and `49 MiB` for RocksDB.

### W14-1 Pager vs LMDB & RocksDB and Online Vacuum

**`bench/db/bench_10m_pager.aln` vs `bench/db/bench_10m_oss.cpp` and `bench/db/bench_pager_alndb.aln` vs `bench/db/bench_pager_oss.cpp` ([`results_pager_w11.json`](../bench/db/results_pager_w11.json), `wave_14_1`), ms.** Four campaigns: the 10M eight-arm campaign (5 rounds, rotating order reversed every other round), a paired no-WAL vs LMDB campaign (9 rounds, alternating which engine runs first), a dedicated WAL vs RocksDB campaign in a quieter window (5 rounds), and two 1M campaigns (7 and 5 rounds). The host was a shared 192-vCPU x86-64 VM under page-cache pressure (load average 39.9 to 71.2). Every 10M Alien run matched its four read checksums with their closed forms and re-checked 1,000 reopened rows; every LMDB and RocksDB run printed the same checksums. RocksDB runs with `sync=false` WAL writes, LMDB with `MDB_NOSYNC | MDB_NOMETASYNC`, and each engine's checkpoint (`Flush` / `mdb_env_sync(force)`) is reported separately.

- **No WAL on either side (paired, 9 rounds):** AlienDB inline mmap with `pschema-nowal` loads 10M rows in **2,119.0** vs LMDB `2,963.9 ms` (**1.40x**, all 9 rounds won) and load + `fdatasync` checkpoint in **2,276.6** vs `3,073.6 ms` (**1.35x**, 9/9), and wins every metric: Get 1M **1,154.6** vs `1,208.8`, Eq **125.6** vs `144.4`, Range **20.9** vs `26.9`, Scan **27.9** vs `29.2`, VmHWM **621** vs `647 MiB`.
- **Eight-arm campaign (5 rounds):** the no-WAL arm again wins all 7 metrics against LMDB (load **2,142.4** vs `3,184.9`, load + checkpoint **2,306.2** vs `3,211.2`), down from `2,673.2 ms` before the wave.
- **WAL-logged vs RocksDB (dedicated, 5 rounds):** inline mmap with the WAL loads in **2,897.4** vs `10,769.7 ms` (**3.72x**; every AlienDB round faster than every RocksDB round) and wins all six time metrics; RocksDB keeps the smaller VmHWM (`47` vs `618 MiB`). In the busier eight-arm campaign the same arm took `3,082.3 ms` (**3.49x**).
- **Instruction profile:** a 10M load-only driver drops from `35.57 G` to `26.82 G` user instructions in the no-WAL arm (`-25%`) and from `39.27 G` to `30.23 G` with the WAL (`-23%`).
- **1M scattered keys, 16 MiB pool:** the write-buffered single-row load takes **790.7** vs RocksDB `994.3 ms` (campaign 1) and **729.5** vs `879.7 ms` (campaign 2), and the `wb-single`, `batch`, `wb-batch` and `mmap` modes sweep the best of RocksDB, LMDB and SQLite3 **4/4** in both campaigns.
- **Online vacuum (`db.pager_vacuum`):** a 50,000-row inline table with 80% of its rows deleted shrinks from `2,478,080` to **`528,384 B`** (**78.7%** smaller, **4.69x**) with full row, index and scan parity (test: `tests/db/w14_pager_vacuum_test.aln`).

<details>
<summary>Full W14-1 10M-row and 1M-row tables (ms)</summary>

**10M rows, 16 MiB pool, eight-arm campaign (median of 5):**

- **AlienDB inline mmap, no-WAL bulk ingest**
  - **Load:** **2,142.4**
  - **Load + ckpt:** **2,306.2**
  - **Get 1M:** **1,153.3**
  - **Index Eq 100k:** **119.5**
  - **Index Range 10k x 25:** **20.7**
  - **Scan 10k x 100:** **28.9**
  - **VmHWM:** 620 MiB
- **AlienDB inline mmap, no-WAL, before the wave**
  - **Load:** 2,673.2
  - **Load + ckpt:** 2,788.6
  - **Get 1M:** 1,236.7
  - **Index Eq 100k:** 137.8
  - **Index Range 10k x 25:** 21.2
  - **Scan 10k x 100:** 28.8
  - **VmHWM:** 621 MiB
- **AlienDB inline mmap, WAL-logged**
  - **Load:** 3,082.3
  - **Load + ckpt:** 3,147.0
  - **Get 1M:** 1,302.0
  - **Index Eq 100k:** 125.2
  - **Index Range 10k x 25:** 21.0
  - **Scan 10k x 100:** 30.1
  - **VmHWM:** 618 MiB
- **AlienDB inline mmap, WAL-logged, before the wave**
  - **Load:** 3,605.4
  - **Load + ckpt:** 3,665.5
  - **Get 1M:** 1,264.4
  - **Index Eq 100k:** 119.9
  - **Index Range 10k x 25:** 22.3
  - **Scan 10k x 100:** 31.8
  - **VmHWM:** 617 MiB
- **AlienDB pool + covering, heap layout, WAL-logged**
  - **Load:** 2,979.9
  - **Load + ckpt:** 3,069.2
  - **Get 1M:** 8,327.2
  - **Index Eq 100k:** 1,144.7
  - **Index Range 10k x 25:** 53.7
  - **Scan 10k x 100:** 47.0
  - **VmHWM:** 168 MiB
- **AlienDB pool + covering, before the wave**
  - **Load:** 3,135.9
  - **Load + ckpt:** 3,293.9
  - **Get 1M:** 7,699.2
  - **Index Eq 100k:** 1,174.5
  - **Index Range 10k x 25:** 52.8
  - **Scan 10k x 100:** 45.6
  - **VmHWM:** 170 MiB
- **LMDB 0.9.33 (`MDB_NOSYNC`, whole-file mmap)**
  - **Load:** 3,184.9
  - **Load + ckpt:** 3,211.2
  - **Get 1M:** 1,283.9
  - **Index Eq 100k:** 164.1
  - **Index Range 10k x 25:** 29.2
  - **Scan 10k x 100:** 32.0
  - **VmHWM:** 647 MiB
- **RocksDB 9.7.3 (`sync=false` WAL)**
  - **Load:** 10,767.0
  - **Load + ckpt:** 10,816.0
  - **Get 1M:** 11,545.1
  - **Index Eq 100k:** 3,796.5
  - **Index Range 10k x 25:** 150.9
  - **Scan 10k x 100:** 167.3
  - **VmHWM:** **50 MiB**

**10M paired no-WAL vs LMDB (median of 9) and dedicated WAL vs RocksDB (median of 5):**

- **AlienDB inline mmap, no-WAL** (paired)
  - **Load:** **2,119.0**
  - **Load + ckpt:** **2,276.6**
  - **Get 1M:** **1,154.6**
  - **Index Eq 100k:** **125.6**
  - **Index Range 10k x 25:** **20.9**
  - **Scan 10k x 100:** **27.9**
  - **VmHWM:** **621 MiB**
- **LMDB 0.9.33 (paired)**
  - **Load:** 2,963.9
  - **Load + ckpt:** 3,073.6
  - **Get 1M:** 1,208.8
  - **Index Eq 100k:** 144.4
  - **Index Range 10k x 25:** 26.9
  - **Scan 10k x 100:** 29.2
  - **VmHWM:** 647 MiB
- **AlienDB inline mmap, WAL-logged** (dedicated)
  - **Load:** **2,897.4**
  - **Load + ckpt:** **2,962.5**
  - **Get 1M:** **1,114.8**
  - **Index Eq 100k:** **127.1**
  - **Index Range 10k x 25:** **21.7**
  - **Scan 10k x 100:** **27.8**
  - **VmHWM:** 618 MiB
- **AlienDB inline mmap, WAL-logged, before the wave (dedicated)**
  - **Load:** 3,417.5
  - **Load + ckpt:** 3,480.1
  - **Get 1M:** 1,230.1
  - **Index Eq 100k:** 128.7
  - **Index Range 10k x 25:** 20.3
  - **Scan 10k x 100:** 26.9
  - **VmHWM:** 621 MiB
- **RocksDB 9.7.3 (dedicated)**
  - **Load:** 10,769.7
  - **Load + ckpt:** 10,834.5
  - **Get 1M:** 10,922.3
  - **Index Eq 100k:** 3,745.0
  - **Index Range 10k x 25:** 149.5
  - **Scan 10k x 100:** 165.5
  - **VmHWM:** **47 MiB**

**1M scattered keys, 16 MiB pool (campaign 1, median of 7 / campaign 2, median of 5):**

- **AlienDB write-buffered single-row** (`pager-open-wb`)
  - **Load 1M:** 790.7 / **729.5**
  - **Point Get 1M:** 457.5 / 482.4
  - **Range Scan 10k x 100:** 11.3 / 12.4
  - **Random Update 200k:** **141.3** / **147.1**
- **AlienDB write-buffered batch**
  - **Load 1M:** **750.7** / 773.7
  - **Point Get 1M:** 442.9 / 503.8
  - **Range Scan 10k x 100:** 11.2 / 14.7
  - **Random Update 200k:** 146.1 / 176.5
- **AlienDB batch (`pager-put-batch` / `pager-update-batch`)**
  - **Load 1M:** 774.9 / 807.0
  - **Point Get 1M:** 489.2 / 468.2
  - **Range Scan 10k x 100:** 11.1 / 11.2
  - **Random Update 200k:** 152.2 / 157.4
- **AlienDB single-row, unbuffered**
  - **Load 1M:** 935.7 / 1,010.8
  - **Point Get 1M:** 449.1 / 489.6
  - **Range Scan 10k x 100:** 10.8 / 12.1
  - **Random Update 200k:** 143.7 / 154.6
- **AlienDB opt-in mmap**
  - **Load 1M:** 775.3 / 799.9
  - **Point Get 1M:** **375.8** / **386.0**
  - **Range Scan 10k x 100:** **9.2** / **9.2**
  - **Random Update 200k:** 162.3 / 180.6
- **RocksDB 9.7.3**
  - **Load 1M:** 994.3 / 879.7
  - **Point Get 1M:** 3,848.3 / 3,935.8
  - **Range Scan 10k x 100:** 186.6 / 202.2
  - **Random Update 200k:** 185.4 / 203.5
- **LMDB 0.9.33**
  - **Load 1M:** 2,067.8 / 2,165.4
  - **Point Get 1M:** 824.4 / 835.4
  - **Range Scan 10k x 100:** 26.2 / 29.2
  - **Random Update 200k:** 1,162.9 / 1,122.3
- **SQLite3 (system library, WAL)**
  - **Load 1M:** 2,252.1 / 2,298.1
  - **Point Get 1M:** 1,493.3 / 1,641.3
  - **Range Scan 10k x 100:** 85.6 / 87.7
  - **Random Update 200k:** 1,864.7 / 1,579.8

</details>

Honest gaps: the no-WAL mode is durable only at checkpoints (the same contract as LMDB with `MDB_NOSYNC`), so use it for restartable loads; in the eight-arm campaign the WAL-logged inline mmap arm trails LMDB on Get 1M (`1,302.0` vs `1,283.9 ms`); the heap-layout pool arm is slow on point gets (`8,327 ms`); the mmap modes use `618` to `621 MiB` VmHWM vs `168 MiB` for the pool and `47` to `50 MiB` for RocksDB; and the unbuffered single-row 1M load lost campaign 2 to RocksDB (`1,010.8` vs `879.7 ms`) while winning campaign 1.

### W10 JSONB Path-Expression Index (`JsonbExprIdx`, 10k Docs, Median of 5)

**`bench/db/bench_jsonb_expr.aln` vs `bench/db/bench_jsonb_expr_sqlite.c` (SQLite 3.54.1 expression index), every result checked against an independent full scan:**

- **Equality:** **317 ns** (down from `249,616 ns`, **787x**) vs SQLite 3.54.1 `705 ns` (**2.22x** speedup).
- **10-key Range:** **1,074 ns** vs SQLite 3.54.1 `1,799 ns` (**1.68x** speedup).

<details>
<summary>Full W10 JSONB path-expression index benchmark table</summary>

- **Equality**
  - **AlienDB (AlienQL):** **317 ns** (down from `249,616 ns`, **787x**)
  - **SQLite 3.54.1:** 705 ns
  - **AlienQL speedup:** **2.22x**
- **10-key Range**
  - **AlienDB (AlienQL):** **1,074 ns**
  - **SQLite 3.54.1:** 1,799 ns
  - **AlienQL speedup:** **1.68x**

</details>

### W11-1 `ALNR` v1 RPC vs PostgreSQL 17.2 (TPCB, 1-RTT & 6-RTT)

**`bench/db/bench_alnr_srv.aln` + `bench/db/bench_alnr_vs_pg17.py` (`bench/db/results_alnr_vs_pg17.json`)**:
- **Workload & verification:** pgbench-style transaction (update account, teller and branch balances, insert one history row) over loopback TCP on `100,000` accounts, `1,000` transactions per client, x86-64, `btrfs`, 192-CPU affinity, 4 `ALNR` server workers; row counts and both balance sums are verified after every trial, and arm order rotates per trial.
- **Three arms:** AlienDB `ALNR` v1 (1-RTT binary RPC), PostgreSQL 17.2 1-RTT PL/pgSQL function, and PostgreSQL 17.2 6-RTT `pgbench` SQL (extended query mode).
- **Durability modes & metric:** `fsync` means `ALNR` `fdatasync` per group vs PostgreSQL `synchronous_commit=on`; `async` means `ALNR` OS append before ack plus periodic `fdatasync` vs `synchronous_commit=off`. Median TPS of 3 trials (72 verified trials, plus 12 for the extra arms), mean latency in ms.

**Headline results:**
- **Sweeps both PostgreSQL arms 8/8:** `fsync` hits **2,033 TPS** at 1c (**1.33x** PL/pgSQL, **1.69x** SQL) and **14,323 TPS** at 16c (**1.59x** / **1.71x**); `async` hits **27,070 TPS** at 1c (**1.90x** / **5.85x**) and **84,579 TPS** at 16c (**1.08x** / **1.85x**).
- **Closed Wave 10 gap:** PL/pgSQL led at 8 clients in Wave 10; `ALNR` now leads there too (`9,924.0` vs `7,213.3 TPS` with `fsync`, `76,302.1` vs `63,136.3 TPS` `async`).

<details>
<summary>Full W11-1 ALNR v1 vs PostgreSQL 17.2 table (72 verified trials)</summary>

- **`fsync` · 1 client**
  - **`ALNR` v1 TPS (ms):** **2,033.2** (0.492)
  - **PG 17.2 PL/pgSQL TPS (ms):** 1,533.7 (0.652)
  - **PG 17.2 SQL TPS (ms):** 1,200.5 (0.833)
  - **`ALNR` vs PL/pgSQL:** **1.33x**
  - **`ALNR` vs SQL:** **1.69x**
- **`fsync` · 4 clients**
  - **`ALNR` v1 TPS (ms):** **6,505.4** (0.610)
  - **PG 17.2 PL/pgSQL TPS (ms):** 3,450.7 (1.159)
  - **PG 17.2 SQL TPS (ms):** 3,446.6 (1.161)
  - **`ALNR` vs PL/pgSQL:** **1.89x**
  - **`ALNR` vs SQL:** **1.89x**
- **`fsync` · 8 clients**
  - **`ALNR` v1 TPS (ms):** **9,924.0** (0.774)
  - **PG 17.2 PL/pgSQL TPS (ms):** 7,213.3 (1.109)
  - **PG 17.2 SQL TPS (ms):** 6,515.7 (1.228)
  - **`ALNR` vs PL/pgSQL:** **1.38x**
  - **`ALNR` vs SQL:** **1.52x**
- **`fsync` · 16 clients**
  - **`ALNR` v1 TPS (ms):** **14,322.9** (1.099)
  - **PG 17.2 PL/pgSQL TPS (ms):** 8,992.3 (1.779)
  - **PG 17.2 SQL TPS (ms):** 8,358.4 (1.914)
  - **`ALNR` vs PL/pgSQL:** **1.59x**
  - **`ALNR` vs SQL:** **1.71x**
- **`async` · 1 client**
  - **`ALNR` v1 TPS (ms):** **27,069.9** (0.037)
  - **PG 17.2 PL/pgSQL TPS (ms):** 14,250.1 (0.070)
  - **PG 17.2 SQL TPS (ms):** 4,625.1 (0.216)
  - **`ALNR` vs PL/pgSQL:** **1.90x**
  - **`ALNR` vs SQL:** **5.85x**
- **`async` · 4 clients**
  - **`ALNR` v1 TPS (ms):** **53,253.8** (0.073)
  - **PG 17.2 PL/pgSQL TPS (ms):** 37,492.9 (0.107)
  - **PG 17.2 SQL TPS (ms):** 15,354.1 (0.261)
  - **`ALNR` vs PL/pgSQL:** **1.42x**
  - **`ALNR` vs SQL:** **3.47x**
- **`async` · 8 clients**
  - **`ALNR` v1 TPS (ms):** **76,302.1** (0.102)
  - **PG 17.2 PL/pgSQL TPS (ms):** 63,136.3 (0.127)
  - **PG 17.2 SQL TPS (ms):** 24,231.7 (0.330)
  - **`ALNR` vs PL/pgSQL:** **1.21x**
  - **`ALNR` vs SQL:** **3.15x**
- **`async` · 16 clients**
  - **`ALNR` v1 TPS (ms):** **84,579.2** (0.183)
  - **PG 17.2 PL/pgSQL TPS (ms):** 78,129.2 (0.205)
  - **PG 17.2 SQL TPS (ms):** 45,686.6 (0.350)
  - **`ALNR` vs PL/pgSQL:** **1.08x**
  - **`ALNR` vs SQL:** **1.85x**

</details>

**Extra arms (reported separately, no PostgreSQL counterpart):**
- **`OP_PIPELINE`** (8 clients, 16 transactions per exchange, persistent TCP): **25,111.7 TPS** with `fsync` (`5.030 ms` per exchange) and **96,606.7 TPS** `async` (`1.250 ms`).
- **mTLS** (1 client, a fresh TCP connection + TLS 1.3 handshake + client PSK per exchange): `466.9 TPS` with `fsync` (`2.141 ms`) and `666.4 TPS` `async` (`1.500 ms`); this arm measures the full per-exchange handshake, not a persistent TLS session.

`ALNR` latency is the mean client RPC duration from in-memory timings; `pgbench` latency is its summary average (no per-transaction log), so the latency columns are indicative rather than percentiles.

### W12-4 Pure AQL `wasm32` vs `sql.js`, Lite Profile & Host-Row Staging

**`bench/db/bench_wasm_vs_sqljs.mjs` + `bench/db/bench_mobile_w10.aln` ([`results_edge_w10.json`](../bench/db/results_edge_w10.json), Wave 12 rerun)**: 10k rows, 50k PK lookups, 10k secondary-index lookups, 50x filtered `SUM`, median of 5, identical checksums on Node v24.19.0 and Bun 1.3.11 (run sequentially on the same prebuilt Wasm files).

Cold start uses a fresh child process per sample for both engines so Wasm compilation caches start cold. "In-wasm" times a batch loop inside the module; "+boundary" adds the measured JS-to-Wasm call cost per lookup; "stateless" runs each query end to end from JS.

**Headline results:**
- **Size & start:** the full AQL module is **194,399 B** gzip with zero JS glue vs `360,275 B` for `sql.js` (**1.85x** smaller), and the lite profile is `121,388 B`; cold start **4.315 ms** vs `12.641 ms` on Node (**2.93x**) and **34.029** vs `54.830 ms` on Bun (**1.61x**).
- **Queries:** 50k PK lookups **9.869 ms** in-wasm vs `473.240 ms` on Node (**47.95x**; **55.26x** on Bun), 10k secondary lookups **4.30x** / **5.37x**, 50x `SUM >=` **9.65x** / **10.25x**; the stateless end-to-end paths also beat `sql.js`.
- **Host-row staging (`embed_wasm_host_rows`):** 10,000 JS calls to `alndb_stage_row` plus one `alndb_put_staged_batch` take **14.198 ms** vs `16.265 ms` for a `sql.js` per-row prepared insert in one transaction on Bun (**1.15x**), but `13.509` vs `12.824 ms` on Node (**0.95x**).
- **Builds:** the in-wasm build beats `sql.js` (`9.175` vs `10.398 ms` Node, `15.581` vs `18.930 ms` Bun) and the JS-packed build wins on Bun (`16.890` vs `18.930 ms`) but loses on Node (`17.089` vs `10.398 ms`).
- **Multimodal in-wasm:** HNSW (`99.4%` Recall@10 against exact brute force), BM25 (exact ground truth) and reactive views run in the same module.

<details>
<summary>Full W12-4 pure AQL wasm32 vs sql.js table (Node 24.19 & Bun 1.3.11, ms unless noted)</summary>

- **Total gzip size** (full AQL / lite / host rows)
  - **AlienDB Node:** **194,399 / 121,388 / 105,014 B**
  - **`sql.js` Node:** 360,275 B
  - **AlienDB Bun:** **194,326 / 121,350 / 104,995 B**
  - **`sql.js` Bun:** 360,102 B
- **Cold start** (full AQL / lite)
  - **AlienDB Node:** **4.315 / 2.700**
  - **`sql.js` Node:** 12.641
  - **AlienDB Bun:** **34.029 / 28.870**
  - **`sql.js` Bun:** 54.830
- **Build 10k rows (JS-packed `alndb_put_batch`, full / lite)**
  - **AlienDB Node:** 17.089 / 14.280
  - **`sql.js` Node:** **10.398**
  - **AlienDB Bun:** **16.890 / 14.220**
  - **`sql.js` Bun:** 18.930
- **Build 10k rows (in-wasm loop)**
  - **AlienDB Node:** **9.175**
  - **`sql.js` Node:** 10.398
  - **AlienDB Bun:** **15.581**
  - **`sql.js` Bun:** 18.930
- **Build 10k rows (in-wasm staged, full / lite)**
  - **AlienDB Node:** 15.264 / 13.968
  - **`sql.js` Node:** 10.398
  - **AlienDB Bun:** **17.743 / 17.181**
  - **`sql.js` Bun:** 18.930
- **Build 10k rows (one Wasm call per row)**
  - **AlienDB Node:** 90.333
  - **`sql.js` Node:** **10.398**
  - **AlienDB Bun:** 98.459
  - **`sql.js` Bun:** **18.930**
- **10k per-row JS inserts (`embed_wasm_host_rows` stage + commit)**
  - **AlienDB Node:** 13.509
  - **`sql.js` Node:** **12.824**
  - **AlienDB Bun:** **14.198**
  - **`sql.js` Bun:** 16.265
- **50k PK lookups** (in-wasm / +boundary / stateless)
  - **AlienDB Node:** **9.869 / 16.147 / 22.092**
  - **`sql.js` Node:** 473.240
  - **AlienDB Bun:** **13.935 / 17.998 / 27.055**
  - **`sql.js` Bun:** 770.069
- **10k secondary lookups** (in-wasm / +boundary / stateless)
  - **AlienDB Node:** **24.179 / 25.498 / 42.994**
  - **`sql.js` Node:** 104.053
  - **AlienDB Bun:** **29.511 / 30.336 / 48.182**
  - **`sql.js` Bun:** 158.371
- **50x `SUM >=`** (in-wasm / stateless)
  - **AlienDB Node:** **2.662 / 19.311**
  - **`sql.js` Node:** 25.681
  - **AlienDB Bun:** **2.769 / 15.996**
  - **`sql.js` Bun:** 28.375
- **HNSW 1k x 64-d build / 50 queries**
  - **AlienDB Node:** 1,034.913 / 37.610
  - **`sql.js` Node:** --
  - **AlienDB Bun:** 996.779 / 22.169
  - **`sql.js` Bun:** --
- **BM25 2k docs build / 200 queries**
  - **AlienDB Node:** 3.213 / 4.976
  - **`sql.js` Node:** --
  - **AlienDB Bun:** 2.288 / 4.585
  - **`sql.js` Bun:** --
- **Reactive view, 10k ticks**
  - **AlienDB Node:** 10.195
  - **`sql.js` Node:** --
  - **AlienDB Bun:** 12.199
  - **`sql.js` Bun:** --

</details>

Honest gaps: per-row ingest from JS still trails `sql.js` on Node (`13.509` vs `12.824 ms` staged, `90.333 ms` with one Wasm call per row), and the JS-packed full build loses on Node (`17.089` vs `10.398 ms`). The recorded pre-change run on the same host measured `11.941` vs `9.498 ms` for the packed Node build (`results_edge_w10.json`, `before`).

**Native x86-64 and AArch64 (`bench/db/bench_mobile_w10.aln`, same AQL module as a static ELF):**
- **x86-64 native highlights:** 50k PK **5.635 ms** (vs `67.330 ms` SQLite3/CPython), 10k sec idx **10.553 ms**, 50x `SUM >=` **0.910 ms**, durable pager load 10k / get 50k **3.014 / 3.822 ms** (`1.59 MB` static ELF).
- **AArch64 portability:** same module passes under `qemu-aarch64` 11.0.3 (`1.17 MB` static ELF) with identical checksums and `99.40%` HNSW Recall@10.

<details>
<summary>Full W10 native x86-64 & AArch64 static ELF benchmark table (ms)</summary>

- **Build 10k rows**
  - **x86-64 Linux (median of 5):** 21.307
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 200.517
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** **8.700**
- **50k PK lookups**
  - **x86-64 Linux (median of 5):** **5.635**
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 27.730
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** 67.330
- **10k secondary lookups**
  - **x86-64 Linux (median of 5):** **10.553**
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 69.458
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** 22.153
- **50x columnar `SUM >=`**
  - **x86-64 Linux (median of 5):** **0.910**
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 16.091
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** 16.831
- **Reactive 10k ticks**
  - **x86-64 Linux (median of 5):** 1.448
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 17.649
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** --
- **HNSW 1k x 64-d build / 50 queries (Recall@10 99.40%)**
  - **x86-64 Linux (median of 5):** 25.323 / 1.024
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 642.139 / 20.100
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** --
- **BM25 2k docs build / 200 queries**
  - **x86-64 Linux (median of 5):** 0.829 / 1.608
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 8.451 / 26.349
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** --
- **Durable pager load 10k / get 50k**
  - **x86-64 Linux (median of 5):** 3.014 / 3.822
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 29.056 / 86.136
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** 7.533 / 103.690 (WAL)
- **Static ELF size**
  - **x86-64 Linux (median of 5):** 1,588,960 B
  - **AArch64 Linux under `qemu-aarch64` 11.0.3 user-mode emulation (median of 3):** 1,174,816 B
  - **SQLite3 3.34.1 via CPython driver, x86-64 (reference):** --

</details>

The AArch64 column is emulated on an x86-64 host, so it shows portability and correctness rather than device speed. The SQLite3 reference includes per-lookup CPython driver overhead on point queries; SQLite3 still builds the 10k-row table faster.

### W13-2 `wasm32` vs `sql.js` Sweep & Sub-100 KiB Lite Wasm

**`bench/db/bench_wasm_vs_sqljs.mjs` ([`results_edge_w10.json`](../bench/db/results_edge_w10.json), `wave_13_2`, `sql.js` 1.17.0) and `bench/db/bench_lite_sizes_w12.aln` ([`results_lite_sizes_w12.json`](../bench/db/results_lite_sizes_w12.json)).** Same harness and host as W12-4 with CPU affinity 140-147: five timed samples per row after one warmup, identical rows, probes and independent checksums, and each arm measures its own `sql.js` reference.

- **5/5 sweep on both runtimes with a 16 MiB Wasm nursery** (`alien_gc_size_bytes = 16777216`, `[AlienDB, sql.js]` medians in ms):
  - **Node 24.19.0:** packed 10k build **5.996** vs `13.081`, 10k per-row host calls **7.816** vs `15.838`, 50k PK **10.00** vs `481.5`, 5k secondary **11.58** vs `52.97`, 50k-row aggregate **0.326** vs `2.91`.
  - **Bun 1.3.11:** **7.94** vs `18.85`, **12.42** vs `24.10`, **13.78** vs `908.8`, **22.40** vs `87.35`, **0.296** vs `3.27`.
  - A post-review recheck also measured 5/5 on both runtimes (the first Bun attempt had an inconclusive marginal aggregate estimate and was not counted).
- **Lite size under 100 KiB:** `embed_lite_wasm` measured `101,462 B` (`99.1 KiB`) in W13-2, down from `118,180 B` in Wave 12 (Wave 14 stripped release `91,904 B`, Wave 15 native `--wasm-strip` `86,271 B`).
- **Default nursery:** Node wins 4/5 and loses the packed build (`20.43` vs `12.17 ms`); Bun wins 5/5, but its packed and staged wins are within run-to-run noise on a busy host. The default nursery was not changed.

<details>
<summary>Full W13-2 wasm32 vs sql.js table (median of 5, ms)</summary>

- **Packed 10k build** (16 MiB nursery)
  - **AlienDB Node:** **5.996**
  - **`sql.js` Node:** 13.081
  - **AlienDB Bun:** **7.936**
  - **`sql.js` Bun:** 18.851
- **10k per-row host calls** (staged, 16 MiB)
  - **AlienDB Node:** **7.816**
  - **`sql.js` Node:** 15.838
  - **AlienDB Bun:** **12.415**
  - **`sql.js` Bun:** 24.097
- **50k PK lookups, stateless** (16 MiB)
  - **AlienDB Node:** **10.000**
  - **`sql.js` Node:** 481.475
  - **AlienDB Bun:** **13.777**
  - **`sql.js` Bun:** 908.770
- **5k secondary lookups, stateless** (16 MiB)
  - **AlienDB Node:** **11.576**
  - **`sql.js` Node:** 52.969
  - **AlienDB Bun:** **22.402**
  - **`sql.js` Bun:** 87.352
- **50k-row aggregate, marginal per scan** (16 MiB)
  - **AlienDB Node:** **0.326**
  - **`sql.js` Node:** 2.910
  - **AlienDB Bun:** **0.296**
  - **`sql.js` Bun:** 3.267
- **Packed 10k build (default nursery)**
  - **AlienDB Node:** 20.426
  - **`sql.js` Node:** **12.165**
  - **AlienDB Bun:** **14.167**
  - **`sql.js` Bun:** 19.488
- **10k per-row host calls (default)**
  - **AlienDB Node:** **12.288**
  - **`sql.js` Node:** 16.491
  - **AlienDB Bun:** **15.068**
  - **`sql.js` Bun:** 20.609
- **50k PK lookups (default)**
  - **AlienDB Node:** **16.823**
  - **`sql.js` Node:** 500.247
  - **AlienDB Bun:** **19.091**
  - **`sql.js` Bun:** 775.581
- **5k secondary lookups (default)**
  - **AlienDB Node:** **22.521**
  - **`sql.js` Node:** 59.189
  - **AlienDB Bun:** **30.069**
  - **`sql.js` Bun:** 80.628
- **50k-row aggregate (default)**
  - **AlienDB Node:** **0.343**
  - **`sql.js` Node:** 3.013
  - **AlienDB Bun:** **0.494**
  - **`sql.js` Bun:** 3.132
- **Full AQL module gzip / cold start (16 MiB)**
  - **AlienDB Node:** **186,267 B / 2.84**
  - **`sql.js` Node:** 360,275 B / 11.874
  - **AlienDB Bun:** **186,209 B / 44.805**
  - **`sql.js` Bun:** 360,102 B / 48.055

</details>

Comparability: the PK and secondary AlienDB timings include a fresh snapshot build while `sql.js` queries a prebuilt database, and AlienDB runs those lookups inside one Wasm batch call while `sql.js` makes one JS call per lookup (at the measured crossing cost of up to about 2 ms per 10k calls, per-call AlienDB lookups would still take about 12 ms vs about 480 ms on Node). The aggregate row compares `sql.js` on its prebuilt table with AlienDB's marginal per-scan cost; a stateless single scan including the build takes `82.6 ms` on Node, slower than `sql.js`. At Wave 13 the size cut temporarily grew the lite C-ABI objects by about 7 KiB (`205.8 / 206.5 / 224.3 KiB`), which Wave 14 reversed (`191.0 / 194.3 / 206.9 KiB`, while stripping `embed_lite_wasm` down to `89.75 KiB`; Wave 15: `190.8 / 194.0 / 205.8 KiB` and `84.25 KiB`).

### W14-2 `wasm32` vs `sql.js`, Wasm WAL Persistence & Release Sizes

**`bench/db/bench_wasm_vs_sqljs.mjs` ([`results_edge_w10.json`](../bench/db/results_edge_w10.json), `wave_14_2`), `bench/db/bench_wasm_wal_vs_sqljs.mjs` ([`results_wasm_wal_w14.json`](../bench/db/results_wasm_wal_w14.json)) and `bench/db/bench_lite_sizes_w12.aln` ([`results_lite_sizes_w12.json`](../bench/db/results_lite_sizes_w12.json)), `sql.js` 1.17.0.** Nine measured samples after one warmup for the sweep and five for persistence; both engines share the same four-core affinity on a shared Linux host, and every row checks the same checksums.

- **5/5 sweep with a 16 MiB Wasm nursery on both runtimes** (`[AlienDB, sql.js]` medians in ms):
  - **Node 24.19.0:** packed 10k build **6.86** vs `12.30`, 10k per-row host calls **7.46** vs `15.05`, 50k PK **9.42** vs `483.96` (**51x**), 5k secondary **14.66** vs `55.02`, 50k-row aggregate **0.193** vs `2.906`.
  - **Bun 1.3.11:** **8.44** vs `12.63`, **8.11** vs `16.93`, **11.32** vs `739.17` (**65x**), **14.57** vs `78.64`, **0.187** vs `2.708`.
- **Default (stock) nursery:** Node wins 4/5, losing the packed build (`12.66` vs `11.17 ms`) and narrowly winning the staged build (`15.75` vs `15.89 ms`); Bun wins 3/5, losing both builds (`16.80` vs `13.43`, `14.61` vs `14.23 ms`). A Node `--prof` run of the packed ingest sampled 85 of 527 ticks in the Alien minor GC scanner, and the stock timings vary between reruns, so one stock sweep does not establish a stable win.
- **Wasm WAL persistence vs `sql.js` `db.export()`** (10,000 base rows, 16 MiB nursery; AlienDB encodes and `fdatasync`s the WAL delta, `sql.js` exports and atomically publishes the whole image; applying the transaction is excluded on both sides):
  - 100-row commit: **0.769** vs `4.785 ms` on Node (**6.22x**) and **0.729** vs `3.910 ms` on Bun (**5.36x**), writing `6,228 B` vs `278,528 B` (**44.7x** less).
  - 1,000-row commit: **2.573** vs `4.794 ms` on Node (**1.86x**) and **2.376** vs `3.406 ms` on Bun (**1.43x**), writing `62,028 B` vs `303,104 B`.
- **Release sizes (Wave 14, superseded by [W12-0](#w12-0-lite-profile-binary-sizes-remeasured-in-w13-2--w14--w15)):** stripped `embed_lite_wasm` `91,904 B` gzip (**89.75 KiB**, **3.66x** smaller than `sql.js` `336,396 B`); the unstripped non-`--lib` build in the sweep is `97,060 B`. `embed_lite_c` is `195,608 B` (**191.0 KiB**) on arm64 Darwin, `198,954 B` (**194.3 KiB**) on AArch64 Linux and `211,822 B` on x86-64.

<details>
<summary>Full W14-2 tables (ms)</summary>

**`wasm32` vs `sql.js` sweep (median of 9):**

- **Packed 10k build** (16 MiB nursery)
  - **AlienDB Node:** **6.860**
  - **`sql.js` Node:** 12.304
  - **AlienDB Bun:** **8.436**
  - **`sql.js` Bun:** 12.629
- **10k per-row host calls** (staged, 16 MiB)
  - **AlienDB Node:** **7.459**
  - **`sql.js` Node:** 15.048
  - **AlienDB Bun:** **8.109**
  - **`sql.js` Bun:** 16.927
- **50k PK lookups, stateless** (16 MiB)
  - **AlienDB Node:** **9.416**
  - **`sql.js` Node:** 483.960
  - **AlienDB Bun:** **11.317**
  - **`sql.js` Bun:** 739.172
- **5k secondary lookups, stateless** (16 MiB)
  - **AlienDB Node:** **14.663**
  - **`sql.js` Node:** 55.016
  - **AlienDB Bun:** **14.567**
  - **`sql.js` Bun:** 78.639
- **50k-row aggregate, marginal per scan** (16 MiB)
  - **AlienDB Node:** **0.193**
  - **`sql.js` Node:** 2.906
  - **AlienDB Bun:** **0.187**
  - **`sql.js` Bun:** 2.708
- **Packed 10k build (default nursery)**
  - **AlienDB Node:** 12.663
  - **`sql.js` Node:** **11.170**
  - **AlienDB Bun:** 16.796
  - **`sql.js` Bun:** **13.426**
- **10k per-row host calls (default)**
  - **AlienDB Node:** **15.751**
  - **`sql.js` Node:** 15.890
  - **AlienDB Bun:** 14.611
  - **`sql.js` Bun:** **14.227**
- **50k PK lookups (default)**
  - **AlienDB Node:** **13.553**
  - **`sql.js` Node:** 515.165
  - **AlienDB Bun:** **21.461**
  - **`sql.js` Bun:** 736.755
- **5k secondary lookups (default)**
  - **AlienDB Node:** **18.024**
  - **`sql.js` Node:** 54.675
  - **AlienDB Bun:** **20.461**
  - **`sql.js` Bun:** 80.453
- **50k-row aggregate (default)**
  - **AlienDB Node:** **0.218**
  - **`sql.js` Node:** 3.127
  - **AlienDB Bun:** **0.232**
  - **`sql.js` Bun:** 2.794

**Wasm WAL vs `sql.js` persistence (median of 5, 16 MiB nursery):**

- **Persist 100-row commit**
  - **AlienDB Node:** **0.769**
  - **`sql.js` Node:** 4.785
  - **AlienDB Bun:** **0.729**
  - **`sql.js` Bun:** 3.910
  - **Bytes (AlienDB / `sql.js`):** 6,228 / 278,528
- **Persist 1,000-row commit**
  - **AlienDB Node:** **2.573**
  - **`sql.js` Node:** 4.794
  - **AlienDB Bun:** **2.376**
  - **`sql.js` Bun:** 3.406
  - **Bytes (AlienDB / `sql.js`):** 62,028 / 303,104
- **Reload 1,000 commits + torn tail, then query**
  - **AlienDB Node:** 127.995
  - **`sql.js` Node:** **2.099**
  - **AlienDB Bun:** 152.767
  - **`sql.js` Bun:** **2.175**
  - **Bytes (AlienDB / `sql.js`):** 710,071 / 303,104
- **Checkpoint (publish a new generation)**
  - **AlienDB Node:** 27.179
  - **`sql.js` Node:** **3.900**
  - **AlienDB Bun:** 28.886
  - **`sql.js` Bun:** **4.236**
  - **Bytes (AlienDB / `sql.js`):** 682,044 / 303,104

</details>

Honest gaps: the persistence benchmark uses a POSIX filesystem proxy (not OPFS or IndexedDB latency) and has no power-loss test; with `ADBW` v2 a cold reload that replays 1,000 commits and repairs a torn tail was `61x` (Node) to `70x` (Bun) slower than opening a pre-paged SQLite image, and a full checkpoint is about `7x` slower than a `sql.js` export; the advantage shrinks to `1.43x`-`1.86x` for 1,000-row commits; the sweep needs the opt-in 16 MiB nursery; and AlienDB runs its lookups inside one Wasm batch call while `sql.js` makes one JS call per lookup.

### W15-2 `ADBW` v3 Wasm WAL Snapshots & `wasm32` Rerun

**`bench/db/bench_wasm_wal_vs_sqljs.mjs` ([`results_wasm_wal_w14.json`](../bench/db/results_wasm_wal_w14.json), `wave_15_2`) and `bench/db/bench_wasm_vs_sqljs.mjs` ([`results_edge_w10.json`](../bench/db/results_edge_w10.json), `wave_15_2`), `sql.js` 1.17.0.** Same compiler, host and four-core affinity for `ADBW` v2 (before) and v3 (after), run sequentially with nine samples each and checksums verified outside the timer; the earlier five-sample W14-2 runs are kept above. Cold reload opens a fresh database from an in-memory checkpoint (warm compiled modules, no WAL tail, filesystem or query in the timer; SQLite may defer page work until its query). Full reload recovers 1,000 commits, runs a weighted balance query and repairs a 27-byte torn tail.

- **`ADBW` v3 vs v2** (16 MiB nursery, `[v2, v3]` medians in ms):
  - **Node 24.19.0:** cold checkpoint reload `97.85` / **11.24** (**8.71x**), reload + query + torn tail `116.24` / **24.28** (**4.79x**), checkpoint encode + copy `20.92` / **6.96** (**3.00x**), publish a checkpoint `28.26` / **10.68** (**2.65x**).
  - **Bun 1.3.11:** `121.13` / **9.18** (**13.20x**), `129.27` / **25.35** (**5.10x**), `24.64` / **8.92** (**2.76x**), `29.30` / **14.05** (**2.09x**).
  - Bytes: checkpoint `682,044` to `440,064 B`, log with torn tail `710,071` to `490,091 B`.
- **v3 vs `sql.js` `db.export()`**: a 100-row commit writes `6,228 B` vs `278,528 B` (**44.7x** less write amplification) in **0.761** vs `2.986 ms` on Node (**3.93x**) and **0.784** vs `3.136 ms` on Bun (**4.00x**); a 1,000-row commit **2.736** vs `3.972 ms` (**1.45x**) and **2.578** vs `3.706 ms` (**1.44x**).
- **`wasm32` vs `sql.js` sweep rerun** (`[AlienDB, sql.js]` medians in ms, after the change):
  - **16 MiB nursery, 5/5 on both runtimes:** Node packed 10k build **7.03** vs `9.22`, staged **7.07** vs `12.34`, 50k PK **10.09** vs `494.13`, 5k secondary **11.52** vs `52.83`, aggregate **0.148** vs `2.627`; Bun **8.76** vs `12.21`, **9.98** vs `16.51`, **11.03** vs `778.84`, **14.45** vs `80.75`, **0.169** vs `2.683`.
  - **Stock 4 MiB nursery:** Node **3/5** (loses packed `10.05` vs `8.76` and staged `13.09` vs `12.14`), Bun **4/5** (loses packed `12.66` vs `12.09`). Before the change the same harness measured 4/5 on Node and 5/5 on Bun, and a separate Node `--prof` probe of the packed build still samples `140` of `676` ticks in the optimized minor-GC scanner (`125` of `644` before), so the stock nursery remains the ceiling.

<details>
<summary>Full W15-2 tables (median of 9, ms)</summary>

**`ADBW` v2 vs v3 vs `sql.js` (16 MiB nursery):**

- **Persist 100-row commit**
  - **Node v2:** 0.687
  - **Node v3:** **0.761**
  - **`sql.js` Node:** 2.986
  - **Bun v2:** 0.853
  - **Bun v3:** **0.784**
  - **`sql.js` Bun:** 3.136
- **Persist 1,000-row commit**
  - **Node v2:** 2.182
  - **Node v3:** **2.736**
  - **`sql.js` Node:** 3.972
  - **Bun v2:** 2.481
  - **Bun v3:** **2.578**
  - **`sql.js` Bun:** 3.706
- **Cold checkpoint reload**
  - **Node v2:** 97.850
  - **Node v3:** 11.239
  - **`sql.js` Node:** **0.295**
  - **Bun v2:** 121.127
  - **Bun v3:** 9.175
  - **`sql.js` Bun:** **0.480**
- **Reload 1,000 commits + query + torn tail**
  - **Node v2:** 116.243
  - **Node v3:** 24.281
  - **`sql.js` Node:** **1.805**
  - **Bun v2:** 129.267
  - **Bun v3:** 25.348
  - **`sql.js` Bun:** **2.137**
- **Checkpoint encode + copy**
  - **Node v2:** 20.924
  - **Node v3:** 6.964
  - **`sql.js` Node:** **0.686**
  - **Bun v2:** 24.643
  - **Bun v3:** 8.924
  - **`sql.js` Bun:** **1.214**
- **Checkpoint publish (new generation)**
  - **Node v2:** 28.262
  - **Node v3:** 10.675
  - **`sql.js` Node:** **4.158**
  - **Bun v2:** 29.298
  - **Bun v3:** 14.046
  - **`sql.js` Bun:** **4.473**

**`wasm32` vs `sql.js` sweep (after):**

- **Packed 10k build** (16 MiB nursery)
  - **AlienDB Node:** **7.034**
  - **`sql.js` Node:** 9.224
  - **AlienDB Bun:** **8.755**
  - **`sql.js` Bun:** 12.206
- **10k per-row host calls** (staged, 16 MiB)
  - **AlienDB Node:** **7.067**
  - **`sql.js` Node:** 12.337
  - **AlienDB Bun:** **9.979**
  - **`sql.js` Bun:** 16.509
- **50k PK lookups, stateless** (16 MiB)
  - **AlienDB Node:** **10.086**
  - **`sql.js` Node:** 494.126
  - **AlienDB Bun:** **11.033**
  - **`sql.js` Bun:** 778.838
- **5k secondary lookups, stateless** (16 MiB)
  - **AlienDB Node:** **11.519**
  - **`sql.js` Node:** 52.826
  - **AlienDB Bun:** **14.451**
  - **`sql.js` Bun:** 80.747
- **50k-row aggregate, marginal per scan** (16 MiB)
  - **AlienDB Node:** **0.148**
  - **`sql.js` Node:** 2.627
  - **AlienDB Bun:** **0.169**
  - **`sql.js` Bun:** 2.683
- **Packed 10k build (stock nursery)**
  - **AlienDB Node:** 10.053
  - **`sql.js` Node:** **8.762**
  - **AlienDB Bun:** 12.663
  - **`sql.js` Bun:** **12.086**
- **10k per-row host calls (stock)**
  - **AlienDB Node:** 13.087
  - **`sql.js` Node:** **12.140**
  - **AlienDB Bun:** **12.569**
  - **`sql.js` Bun:** 15.868
- **50k PK lookups (stock)**
  - **AlienDB Node:** **12.728**
  - **`sql.js` Node:** 488.287
  - **AlienDB Bun:** **14.809**
  - **`sql.js` Bun:** 733.002
- **5k secondary lookups (stock)**
  - **AlienDB Node:** **13.731**
  - **`sql.js` Node:** 53.609
  - **AlienDB Bun:** **16.541**
  - **`sql.js` Bun:** 82.478
- **50k-row aggregate (stock)**
  - **AlienDB Node:** **0.135**
  - **`sql.js` Node:** 2.540
  - **AlienDB Bun:** **0.106**
  - **`sql.js` Bun:** 2.855

</details>

Honest gaps: v3 does not close the reload gap with `sql.js`, whose image open stays faster (cold `11.24` vs `0.295 ms` on Node, full reload + query `24.28` vs `1.805 ms`), and publishing a checkpoint still takes `10.68` vs `4.16 ms`; the 100-row persist ratio on Node fell from `6.21x` (v2, same nine-sample harness) to `3.93x`, partly because the `sql.js` arm measured faster on this run (`4.265` to `2.986 ms`) and partly because the commit took `0.687` to `0.761 ms`; the host is a shared machine with sample-to-sample variance; nonempty v3 checkpoints need upgraded readers.

### W11-3 3-Tier `WalWriter` vs LevelDB 1.23 (2k Commits)

Historical `W4b_2k_wal` medians (2,000 single-row commits, five runs). The current [WAL results](../bench/db/results_wal_w11.json) rerun these baselines alongside Wave 12's opt-in fast KV writer:

- **Power-loss durable (`WalSyncAlways` vs `sync=true`):** **622.1 ms** vs `626.7 ms` (**1.00x**, a tie at the `fdatasync` floor).
- **`SIGKILL`-safe (`WalSyncUnbuffered` vs `sync=false`):** `3.712 ms` vs LevelDB **2.580 ms** (**0.69x**, a loss); the `db.storage` single-`pwrite` reference takes `3.314 ms`.
- **Opt-in 32 KiB `WalSyncBuffered`:** **2.032 ms** (**1.82x** faster than unbuffered). It can lose up to 32 KiB of acknowledged commits on `SIGKILL`, so it is not a like-for-like match for LevelDB `sync=false` (`2.580 ms`).

<details>
<summary>Full W11-3 WAL durability table (2,000 commits, median of 5, ms)</summary>

- **`WalSyncAlways` (power loss)**
  - **AlienDB:** **622.117**
  - **LevelDB 1.23 (same guarantee):** 626.692 (`sync=true`)
- **`WalSyncUnbuffered` (`SIGKILL`)**
  - **AlienDB:** 3.712
  - **LevelDB 1.23 (same guarantee):** **2.580** (`sync=false`)
- **`db.storage` unbuffered reference (`SIGKILL`)**
  - **AlienDB:** 3.314
  - **LevelDB 1.23 (same guarantee):** **2.580** (`sync=false`)
- **`WalSyncBuffered` 32 KiB (up to 32 KiB loss on `SIGKILL`)**
  - **AlienDB:** 2.032
  - **LevelDB 1.23 (same guarantee):** --

</details>

### W12-0 Lite Profile Binary Sizes (Remeasured in W13-2 / W14 / W15)

**`bench/db/bench_lite_sizes_w12.aln` ([`results_lite_sizes_w12.json`](../bench/db/results_lite_sizes_w12.json)): deterministic `gzip -9 -n` sizes of checked-in sources, each lite module against its full counterpart for the same target (current native `--wasm-strip` Wasm & C-ABI measurements; historical Wave 12 values in parentheses).**

- **`wasm32` (`--caps none --strict-types -O2 --lib --wasm-strip --wasm-min-pages 16`):** `embed_lite_wasm` **84.25 KiB** (`86,271 B` gzip / `200.4 KiB` raw) vs `embed_wasm` `167.6 KiB` (`171,629 B`, **49.73%** smaller; **3.90x** smaller than `sql.js` `328.5 KiB`; Wave 14 `89.75 KiB`, W13-2 `99.1 KiB`, Wave 12 `115.4 KiB`).
- **C-ABI objects (`--strict-types -O2 --lib`):** `embed_lite_c` **205.8 KiB** x86-64 Linux (**3.15%** smaller than `embed_wasm` for the same target), **194.0 KiB** AArch64 Linux (`0.96%` larger), **190.8 KiB** arm64 Darwin (`0.90%` larger) (Wave 14 `206.9 / 194.3 / 191.0 KiB`, Wave 12 `216.8 / 199.2 / 198.8 KiB`); Wave 15 slimmed the full `embed_wasm` objects too, so on ARM64 the lite object no longer saves bytes.
- **Standalone ELF (`--caps none --strict-types -O2`):** `aql` core **292.8 KiB** vs `aql_multi` `537.5 KiB` on x86-64 (**45.53%** smaller) and **215.3 KiB** vs `396.5 KiB` on AArch64 Linux (**45.68%**) (Wave 12 `276.2` and `210.4 KiB`).

### W12-1 Fast KV WAL and Opt-In JSONB Containment

For a dense integer workload, call `wal-fast-create` or `wal-fast-open`, then claim `wal-fast-state` once. Thread the returned `!u8-vec` through each put or flush without modifying its bytes directly. Keys are in `[0, capacity)` and values are three signed fixnums. Reopen with capacity for every persisted key. Use one owner, not concurrent actors sharing a handle. Checkpoint returns a fresh generation from which to claim new state. Use `wal-fast-close` to flush and release the lock, or `wal-fast-abort` to discard pending buffered writes. Creation stages the synced header under `fast.adbw.tmp` and renames it into place, so a failed or interrupted `wal-fast-create` leaves the directory creatable instead of leaving a header-less log that both create and open reject.

- [WAL measurements](../bench/db/results_wal_w11.json): five interleaved samples of 2,000 updates over 2,000 prefilled keys. Unbuffered issues a positional write before acknowledging each commit. Sync adds `fdatasync`; buffered uses up to 32 KiB in userspace and is **not** durability-equivalent to LevelDB `sync=false`. The benchmark flushes before stopping the timer and verifies every fast KV and LevelDB value after reopening.
  - To profile the relational reference, run the [WAL benchmark](../bench/db/bench_wal_w11.aln) with `--profile-json --run profile-relational`. The inclusive counters separate the snapshot/index update path from frame encoding and positional I/O. Do not use the instrumented run as a latency baseline.
- [GIN measurements](../bench/db/results_jsonb_w12.json): five samples of 10,000 prepared JSONB probes over 10,000 documents. The SQLite 3.54.1 comparison uses an expression index to prefilter and `json_tree` to confirm containment; a covering index specialized for the entire nested predicate is reported separately. Both sides check exact IDs, including the array correlation decoy.

**Headline results:**
- **`wal_fast` beats LevelDB 1.23 at both matched guarantees:** `SIGKILL`-safe `FastUnbuffered` **2.021 ms** vs `sync=false` `2.561 ms` (**1.27x**); power-loss durable `FastSync` **556.2 ms** vs `sync=true` `615.8 ms` (**1.11x**). Opt-in `FastBuffered` takes **0.222 ms** with a weaker crash guarantee.
- **`jsonb_gin` beats SQLite 3.54.1 3/3:** nested `@>` **734 ns** vs `1,636 ns` (index + `json_tree`, **2.23x**), array `@>` **1,349 ns** vs `3,150 ns` (**2.34x**), and the `(city, role, active)` covering tuple **341 ns** vs `508 ns` (**1.49x**; `44 ns` with a prepared key).

<details>
<summary>Full W12-1 WAL and JSONB tables (median of 5)</summary>

**2,000 commits, ms ([`results_wal_w11.json`](../bench/db/results_wal_w11.json)):**

- **`wal_fast` `FastUnbuffered` (`SIGKILL`)**
  - **AlienDB:** **2.021**
  - **LevelDB 1.23:** 2.561 (`sync=false`)
- **`wal_fast` `FastSync` (power loss)**
  - **AlienDB:** **556.238**
  - **LevelDB 1.23:** 615.839 (`sync=true`)
- **`wal_fast` `FastBuffered` 32 KiB (up to 32 KiB loss on `SIGKILL`)**
  - **AlienDB:** 0.222
  - **LevelDB 1.23:** --
- **Relational `WalWriter` unbuffered (`SIGKILL`)**
  - **AlienDB:** 3.763
  - **LevelDB 1.23:** **2.561** (`sync=false`)
- **Relational `WalWriter` buffered 32 KiB**
  - **AlienDB:** 2.314
  - **LevelDB 1.23:** --
- **Relational `WalWriter` `fdatasync` (power loss)**
  - **AlienDB:** **589.752**
  - **LevelDB 1.23:** 615.839 (`sync=true`)
- **`db.storage` unbuffered reference (`SIGKILL`)**
  - **AlienDB:** 3.435
  - **LevelDB 1.23:** **2.561** (`sync=false`)

**10,000 probes over 10,000 documents, ns per probe ([`results_jsonb_w12.json`](../bench/db/results_jsonb_w12.json)):**

- **Nested `@>`**
  - **AlienDB `jsonb_gin`:** **734**
  - **SQLite 3.54.1:** 1,636 (index + `json_tree`) / **508** (covering index for this exact predicate)
- **Array `@>`**
  - **AlienDB `jsonb_gin`:** **1,349**
  - **SQLite 3.54.1:** 3,150 (index + `json_tree`)
- **Covering tuple `(city, role, active)`**
  - **AlienDB `jsonb_gin`:** **341** (`44` prepared key)
  - **SQLite 3.54.1:** 508 (covering expression index)

</details>

### W11-4 Multi-Process Distributed `ALNR` Scaling

**`bench/db/bench_dist_alnr_scale.aln` (Wave 11 run, kept as the `w11_baseline_*` fields of `bench/db/results_dist_alnr_w11.json`; the Wave 12 rerun is [W12-3](#w12-3-distributed-alnr-group-commit--keep-alive-mtls-pool)): independent shard processes over loopback TCP on a 192-CPU host, median of 5 runs.** Each run drives 16 point clients x 500 operations (50% `PUT`, 50% `GET`), 16 transfer clients x 80 cross-shard 2PC transfers over 256 accounts, and 8 search clients x 16 RRF hybrid top-10 queries over 400 documents. Every run verifies exact `SUM` / `COUNT`, zero in-doubt intents, and hybrid results equal to a single-node oracle.

- **Point operations scale 1x1 to 8x1:** `async` **88,792** to **208,119 ops/s** (**2.34x**); `fsync` **5,638** to **14,247 ops/s** (**2.53x**).
- **2PC transfers:** `async` **15,400** to **36,099** committed/s on 1 to 8 nodes, `fsync` `1,313` to `1,667`/s; between `724` and `828` of the `1,280` transfers per run do not commit (`unsuccessful_ops`), and balances still verify exactly.
- **Replication:** a 2-shard x 3-replica quorum cluster (6 processes, `fsync`) sustains `3,459` point ops/s and `564.7` 2PC transfers/s; live `kill -9` failover is exercised by `tests/db/w11_dist_alnr_jepsen_test.aln` and the Cycle 7 swarm.

<details>
<summary>Full W11-4 distributed ALNR scaling table (median of 5)</summary>

- **1x1 (`fsync`)**
  - **Point ops/s:** 5,637.7
  - **2PC committed/s:** 1,313.4
  - **Hybrid queries/s:** 1,884.0
- **2x1 (`fsync`)**
  - **Point ops/s:** 8,504.0
  - **2PC committed/s:** 1,338.9
  - **Hybrid queries/s:** 3,371.5
- **4x1 (`fsync`)**
  - **Point ops/s:** 11,578.5
  - **2PC committed/s:** 1,461.2
  - **Hybrid queries/s:** **4,046.5**
- **8x1 (`fsync`)**
  - **Point ops/s:** **14,247.2**
  - **2PC committed/s:** **1,666.6**
  - **Hybrid queries/s:** 3,550.1
- **1x1 (`async`)**
  - **Point ops/s:** 88,792.2
  - **2PC committed/s:** 15,399.5
  - **Hybrid queries/s:** 2,274.9
- **2x1 (`async`)**
  - **Point ops/s:** 129,412.8
  - **2PC committed/s:** 19,685.2
  - **Hybrid queries/s:** 3,471.1
- **4x1 (`async`)**
  - **Point ops/s:** 182,712.0
  - **2PC committed/s:** 26,514.5
  - **Hybrid queries/s:** **4,384.7**
- **8x1 (`async`)**
  - **Point ops/s:** **208,119.3**
  - **2PC committed/s:** **36,098.7**
  - **Hybrid queries/s:** 3,478.0
- **2x3 quorum (`fsync`, 6 processes)**
  - **Point ops/s:** 3,459.0
  - **2PC committed/s:** 564.7
  - **Hybrid queries/s:** 3,275.1

</details>

Honest gaps: scaling is sublinear (2.3x-2.5x on 8 nodes, all on one host), hybrid search peaks at 4 shards because every query fans out to every shard, and there is no external distributed database baseline in this run.

### W12-3 Distributed `ALNR` Group Commit & Keep-Alive mTLS Pool

**`bench/db/bench_dist_alnr_scale.aln` ([`results_dist_alnr_w11.json`](../bench/db/results_dist_alnr_w11.json), Wave 12 rerun of the W11-4 workload) and the mTLS pool benchmark ([`results_mtls_pool_w12.json`](../bench/db/results_mtls_pool_w12.json)).** Same host, clients and verification as W11-4; the `w11_baseline` values in the JSON are the W11-4 table above.

- **`fsync` 2PC transfers, 2.4x-9.9x over Wave 11:** **13,048** committed/s on 1x1 (**9.93x**), **8,169** on 2x1 (**6.10x**), **5,816** on 4x1 (**3.97x**), **4,053** on 8x1 (**2.43x**) and **3,432** on the 2x3 quorum cluster (**6.07x**).
- **`fsync` point operations:** **23,194** to **28,920** ops/s on 1 to 8 nodes (**1.80x-4.11x** over Wave 11); the 2x3 quorum cluster reaches **9,877** ops/s (**2.85x**).
- **Keep-alive mTLS pool (`acr_alnr_client`, separate `ALNR` server, 100,000 accounts, median of 3):** `fsync` **2,247 / 4,264 / 9,018 TPS** at 1 / 4 / 8 clients vs `426.5 / 1,550.4 / 2,409.1` with a fresh handshake per transfer (**5.27x** at 1 client), and **15,534 TPS** pipelined (8 clients x 16 transfers); `async` **19,521 / 48,281 / 29,690 TPS**.

<details>
<summary>Full W12-3 distributed ALNR and mTLS pool tables</summary>

**Distributed `ALNR` (median of 5; speedup vs the W11-4 baseline):**

- **1x1 (`fsync`)**
  - **Point ops/s:** 23,193.7 (4.11x)
  - **2PC committed/s:** **13,048.4** (9.93x)
  - **Hybrid queries/s:** 2,291.6 (1.21x)
- **2x1 (`fsync`)**
  - **Point ops/s:** **28,920.3** (3.40x)
  - **2PC committed/s:** 8,168.8 (6.10x)
  - **Hybrid queries/s:** 3,894.8 (1.15x)
- **4x1 (`fsync`)**
  - **Point ops/s:** 25,475.9 (2.20x)
  - **2PC committed/s:** 5,815.5 (3.97x)
  - **Hybrid queries/s:** **4,332.8** (1.07x)
- **8x1 (`fsync`)**
  - **Point ops/s:** 25,661.8 (1.80x)
  - **2PC committed/s:** 4,053.4 (2.43x)
  - **Hybrid queries/s:** 3,421.0 (0.96x)
- **1x1 (`async`)**
  - **Point ops/s:** 74,340.1 (0.83x)
  - **2PC committed/s:** 40,261.1 (2.61x)
  - **Hybrid queries/s:** 2,267.3 (0.99x)
- **2x1 (`async`)**
  - **Point ops/s:** 109,567.9 (0.84x)
  - **2PC committed/s:** 31,329.5 (1.59x)
  - **Hybrid queries/s:** 3,726.7 (1.07x)
- **4x1 (`async`)**
  - **Point ops/s:** 142,233.6 (0.77x)
  - **2PC committed/s:** 32,681.9 (1.23x)
  - **Hybrid queries/s:** **3,914.2** (0.89x)
- **8x1 (`async`)**
  - **Point ops/s:** **164,475.4** (0.79x)
  - **2PC committed/s:** **54,790.7** (1.51x)
  - **Hybrid queries/s:** 3,571.9 (1.02x)
- **2x3 quorum (`fsync`, 6 processes)**
  - **Point ops/s:** 9,876.6 (2.85x)
  - **2PC committed/s:** 3,431.8 (6.07x)
  - **Hybrid queries/s:** 3,219.6 (0.98x)

**mTLS pool (TPS, median of 3; every transfer acknowledged and matched by a server history row):**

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

Honest gaps: `async` point throughput is `0.77x-0.84x` of Wave 11 (the group-commit pipeline favors durable writes; the W13-3 async fast path lifts it 1.21x-1.23x, see [W13-3](#w13-3-async-fast-path--distributed-aql-pushdown)), between `392` and `576` of the `1,280` multi-shard transfers per run do not commit, hybrid search still peaks at 4 shards, and the `async` mTLS trials are noisy (8 clients: `12,629` to `59,862 TPS`).

### W13-3 Async Fast Path & Distributed AQL Pushdown

**`bench/db/bench_dist_alnr_scale.aln` (the `wave_13_3` section of [`results_dist_alnr_w11.json`](../bench/db/results_dist_alnr_w11.json), same workload and verification as W11-4, W12-3 and W11-4 medians as baselines) and `bench/db/bench_dist_aql_w13.aln` ([`results_dist_aql_w13.json`](../bench/db/results_dist_aql_w13.json)).** The shared 192-CPU host had a one-minute load average of about 53 at the end of both runs.

- **`async` point operations, 1.21x-1.23x over Wave 12:** **203,684** ops/s on 8x1 (W12 `164,475`, W11 `208,119`), **173,379** on 4x1, **135,604** on 2x1 and **90,860** on 1x1, back to `0.94x-1.04x` of Wave 11.
- **`fsync` kept or improved:** point **34,574** ops/s on 1x1 (**1.49x** over W12) and **25,891-33,494** on 2 to 8 nodes; 2PC **15,423** committed/s on 1x1 (**1.18x**), **9,199** / **7,157** / **4,260** on 2x1 / 4x1 / 8x1. The 2x3 quorum cluster measured `9,467` point ops/s and `3,109` 2PC/s (`0.95x` / `0.90x` of its W12 run).
- **Interleaved same-load A/B** of the W12 and W13 binaries (quick mode, medians of 6, load average about 115 to 150; recorded in the W13-3 commit message, not in the JSON): async 8x1 point `131,280` to **174,994** ops/s (**1.33x**) and async 8x1 2PC `35,084` to **54,653** committed/s (**1.56x**); `fsync` 1x1 point `23,999` to `28,724` and 2PC `12,131` to `12,460`; the 2x3 quorum rows did not change (`6,805` to `6,691` point, `2,243` to `2,227` 2PC).
- **Distributed AQL (40,000 rows, 4 concurrent query sessions, median of 3; every query result equal to the single-node reference):** on 8 shards the selective filtered scan runs **683.1 q/s** (**10.7x** one shard), `GROUP BY floor(val / 1000)` partials **361.1 q/s** (**10.2x**), `ORDER BY val DESC LIMIT 10` **782.7 q/s** (**14.0x**) and RRF over two pushed-down rankings **464.6 q/s** (**15.2x**). Through keep-alive mTLS on 4 shards they reach `299.1 / 187.3 / 412.7 / 168.7 q/s`, `0.74x-0.95x` of plaintext TCP.

<details>
<summary>Full W13-3 tables</summary>

**Distributed `ALNR` (median of 5; speedup vs W12-3, then vs W11-4):**

- **1x1 (`fsync`)**
  - **Point ops/s:** **34,574.2** (1.49x, 6.13x)
  - **2PC committed/s:** **15,423.2** (1.18x, 11.74x)
  - **Hybrid queries/s:** 2,377.1 (1.03x, 1.26x)
- **2x1 (`fsync`)**
  - **Point ops/s:** 33,493.8 (1.15x, 3.93x)
  - **2PC committed/s:** 9,198.7 (1.12x, 6.87x)
  - **Hybrid queries/s:** 4,136.6 (1.06x, 1.22x)
- **4x1 (`fsync`)**
  - **Point ops/s:** 29,861.0 (1.17x, 2.57x)
  - **2PC committed/s:** 7,157.2 (1.23x, 4.89x)
  - **Hybrid queries/s:** **5,082.4** (1.17x, 1.25x)
- **8x1 (`fsync`)**
  - **Point ops/s:** 25,890.9 (1.00x, 1.81x)
  - **2PC committed/s:** 4,260.1 (1.05x, 2.55x)
  - **Hybrid queries/s:** 3,664.1 (1.07x, 1.03x)
- **1x1 (`async`)**
  - **Point ops/s:** 90,859.6 (1.22x, 1.02x)
  - **2PC committed/s:** 40,000.2 (0.99x, 2.59x)
  - **Hybrid queries/s:** 2,330.6 (1.02x, 1.02x)
- **2x1 (`async`)**
  - **Point ops/s:** 135,603.2 (1.23x, 1.04x)
  - **2PC committed/s:** 37,607.2 (1.20x, 1.91x)
  - **Hybrid queries/s:** 3,948.1 (1.05x, 1.13x)
- **4x1 (`async`)**
  - **Point ops/s:** 173,379.0 (1.21x, 0.94x)
  - **2PC committed/s:** 46,250.1 (1.41x, 1.74x)
  - **Hybrid queries/s:** 4,281.1 (1.09x, 0.97x)
- **8x1 (`async`)**
  - **Point ops/s:** **203,684.2** (1.23x, 0.97x)
  - **2PC committed/s:** **60,474.4** (1.10x, 1.67x)
  - **Hybrid queries/s:** 3,618.7 (1.01x, 1.04x)
- **2x3 quorum (`fsync`, 6 processes)**
  - **Point ops/s:** 9,467.0 (0.95x, 2.73x)
  - **2PC committed/s:** 3,109.0 (0.90x, 5.50x)
  - **Hybrid queries/s:** 4,061.0 (1.26x, 1.23x)

**Distributed AQL (queries/s, median of 3; speedup vs one shard; p50 / p99 latency in ms over every query for 1 and 8 shards, all in the JSON):**

- **1 shard (`tcp`)**
  - **Filtered scan:** 63.7 (60.4 / 89.1)
  - **`GROUP BY` partials:** 35.5 (111.3 / 125.3)
  - **Top-10:** 56.0 (79.5 / 116.0)
  - **RRF (2 rankings):** 30.6 (132.2 / 179.6)
- **2 shards (`tcp`)**
  - **Filtered scan:** 116.7, 1.83x
  - **`GROUP BY` partials:** 98.4, 2.77x
  - **Top-10:** 131.1, 2.34x
  - **RRF (2 rankings):** 90.5, 2.95x
- **4 shards (`tcp`)**
  - **Filtered scan:** 363.9, 5.71x
  - **`GROUP BY` partials:** 207.2, 5.83x
  - **Top-10:** 561.1, 10.01x
  - **RRF (2 rankings):** 178.4, 5.83x
- **4 shards (keep-alive mTLS)**
  - **Filtered scan:** 299.1, 4.69x
  - **`GROUP BY` partials:** 187.3, 5.27x
  - **Top-10:** 412.7, 7.36x
  - **RRF (2 rankings):** 168.7, 5.51x
- **8 shards (`tcp`)**
  - **Filtered scan:** **683.1**, 10.72x (5.5 / 10.8)
  - **`GROUP BY` partials:** **361.1**, 10.17x (9.7 / 14.8)
  - **Top-10:** **782.7**, 13.97x (4.6 / 8.5)
  - **RRF (2 rankings):** **464.6**, 15.18x (8.5 / 14.8)

</details>

Honest gaps: the `async` 8x1 point median is `203,684` ops/s, short of the `215,000` goal and `0.97x` of the Wave 11 run, on a shared host whose load average varied between about 50 and 300 during this wave. The 2x3 quorum row is within run-to-run noise of W12. The distributed AQL speedups above 1x per added shard come from each shard scanning a smaller table and from 4 concurrent sessions overlapping on more processes; all shards share one host, and every query fans out to every primary.

### W14-3 Distributed `ALNR`, Joins & Change Streams

**`bench/db/bench_dist_alnr_scale.aln` (`wave_14_3` in [`results_dist_alnr_w11.json`](../bench/db/results_dist_alnr_w11.json), same workload and verification as W13-3) and `bench/db/bench_dist_aql_w13.aln` (`wave_14_3` in [`results_dist_aql_w13.json`](../bench/db/results_dist_aql_w13.json)).** The changes measured here: shard nodes run two ACR scheduler workers instead of one per CPU, node data directories are created no-copy-on-write where supported (`chattr +C` on btrfs; `fdatasync` semantics and WAL CRCs unchanged), `fsync`-tier groups holding only 2PC secondary `COMMIT`s wait up to 1 ms to share the next `fdatasync` (replies still held until it completes), and a request behind owed pipelined `COMMIT` replies is written at once. The shared 192-CPU host ended the runs at a one-minute load average of 30.8 and 44.5.

- **`async` point operations:** **262,938** ops/s on 8x1 (**1.29x** Wave 13, **1.26x** Wave 11), **244,666** on 4x1 (**1.41x**), **149,061** on 2x1 and **113,941** on 1x1.
- **`fsync` tier:** 8x1 2PC **6,330** committed/s (**+49%** over `4,260`), 1x1 point **45,638** ops/s (**1.32x**) and 2PC **21,107**/s (**1.36x**); the 2x3 quorum cluster commits **4,604** 2PC/s (**1.48x** Wave 13, **8.15x** Wave 11) and `11,202` point ops/s.
- **Attribution:** an alternating A/B of the Wave 13 and Wave 14 trees (reported with this change, not stored in the JSON) attributes about +5% of the async point gain to the library changes and the rest to a newer toolchain and a quieter host, and reproduces about +50% for `fsync` 8x1 2PC.
- **Distributed joins and `SIDX` (40,000 KV rows and 4,000 documents, 4 concurrent sessions, median of 3, `async` tier; every result equal to the single-node reference over TCP):** on 8 shards the broadcast join against a 500-row dimension runs **400.6 QPS** (**8.1x** one shard), the co-partitioned KV x document aggregate **5,227 QPS** (**5.4x**) and its row output **2,982 QPS** (**4.2x**); the `SIDX` range lookup over 101 values grows to **6,498 QPS** (**1.6x**), while `SIDX` equality drops from `79,600` to `27,668 QPS` because every point lookup now fans out to every shard.
- **Change stream (4 shards, 4 writers):** `4,000/4,000` puts delivered exactly once (0 duplicates suppressed, `52,746` events/s), publish to receive **p50 130 µs**, p99 `622 µs`.

<details>
<summary>Full W14-3 tables</summary>

**Distributed `ALNR` (median of 5; speedup vs Wave 13):**

- **1x1 (`fsync`)**
  - **Point ops/s:** **45,638.2** (1.32x)
  - **2PC committed/s:** **21,107.0** (1.36x)
  - **Hybrid queries/s:** 2,907.4 (1.22x)
- **2x1 (`fsync`)**
  - **Point ops/s:** 43,863.8 (1.30x)
  - **2PC committed/s:** 12,499.5 (1.35x)
  - **Hybrid queries/s:** 6,710.5 (1.62x)
- **4x1 (`fsync`)**
  - **Point ops/s:** 36,248.7 (1.21x)
  - **2PC committed/s:** 8,438.9 (1.17x)
  - **Hybrid queries/s:** **7,990.7** (1.57x)
- **8x1 (`fsync`)**
  - **Point ops/s:** 34,035.9 (1.31x)
  - **2PC committed/s:** 6,329.8 (1.48x)
  - **Hybrid queries/s:** 7,091.4 (1.93x)
- **1x1 (`async`)**
  - **Point ops/s:** 113,940.5 (1.25x)
  - **2PC committed/s:** 56,814.4 (1.42x)
  - **Hybrid queries/s:** 3,281.5 (1.40x)
- **2x1 (`async`)**
  - **Point ops/s:** 149,060.5 (1.09x)
  - **2PC committed/s:** 47,278.5 (1.25x)
  - **Hybrid queries/s:** 5,564.2 (1.40x)
- **4x1 (`async`)**
  - **Point ops/s:** 244,665.5 (1.41x)
  - **2PC committed/s:** 69,884.3 (1.51x)
  - **Hybrid queries/s:** **8,229.1** (1.92x)
- **8x1 (`async`)**
  - **Point ops/s:** **262,938.4** (1.29x)
  - **2PC committed/s:** **85,959.7** (1.42x)
  - **Hybrid queries/s:** 6,432.6 (1.77x)
- **2x3 quorum (`fsync`, 6 processes)**
  - **Point ops/s:** 11,202.3 (1.18x)
  - **2PC committed/s:** 4,603.7 (1.48x)
  - **Hybrid queries/s:** 6,307.4 (1.55x)

**Distributed joins and secondary-index lookups (QPS, median of 3; speedup vs one shard; p50 / p99 latency in ms):**

- **1 shard**
  - **Broadcast join (500-row dim):** 49.2 (81.1 / 111.9)
  - **Co-partitioned agg:** 960.8 (4.0 / 21.7)
  - **Co-partitioned rows:** 711.4 (4.7 / 13.2)
  - **`SIDX` eq:** **79,600.4** (0.04 / 22.7)
  - **`SIDX` range (101 values):** 4,003.1 (0.9 / 15.7)
- **2 shards**
  - **Broadcast join (500-row dim):** 127.6, 2.59x
  - **Co-partitioned agg:** 1,928.0, 2.00x
  - **Co-partitioned rows:** 1,619.9, 2.27x
  - **`SIDX` eq:** 63,641.9, 0.79x
  - **`SIDX` range (101 values):** 5,586.0, 1.39x
- **4 shards**
  - **Broadcast join (500-row dim):** 254.1, 5.16x
  - **Co-partitioned agg:** 2,524.9, 2.62x
  - **Co-partitioned rows:** 2,250.9, 3.16x
  - **`SIDX` eq:** 45,730.1, 0.57x
  - **`SIDX` range (101 values):** 5,162.4, 1.28x
- **8 shards**
  - **Broadcast join (500-row dim):** **400.6**, 8.14x (8.4 / 20.5)
  - **Co-partitioned agg:** **5,227.0**, 5.44x (0.7 / 3.2)
  - **Co-partitioned rows:** **2,982.4**, 4.19x (1.0 / 13.5)
  - **`SIDX` eq:** 27,668.3, 0.34x (0.1 / 17.2)
  - **`SIDX` range (101 values):** **6,497.7**, 1.62x (0.5 / 3.5)

</details>

Honest gaps: `SIDX` equality loses throughput as shards are added (`0.34x` at 8 shards) because the coordinator queries every shard for each value, and the first run of each `SIDX` configuration pays the lazy index build (for example `2,057 QPS` at 1 shard); `438` to `578` of the multi-shard 2PC transfers per configuration do not commit; the joins were measured over plaintext TCP (mTLS parity is checked by the test, not timed); all shards share one host, scaling stays sublinear, and there is still no external distributed database baseline.

### W11-5 Optimizer & Branching

**`bench/db/bench_opt_stream_branch.aln` (`bench/db/results_opt_stream_w11.json`).**

- **Cost-based `aql_opt` (native, against intentionally poor plans on the same engine):**
  - Prepared PK plan **94.2 ns** vs the equivalent residual-filtered full scan of 100k rows `26,678,208 ns` (**283,228x**); the plan is checked to be a `PkLookup` with identical results.
  - Optimized 3-way join **39,687 ns** vs a fixed bad order with a large many-to-many intermediate `20,463,873 ns` (**515.6x**), with identical results.
- **`branch` forks:** `7.43 ns` per fork at 100 rows and **7.36 ns** at 100k rows (O(1): the child shares the parent head).

### W12-5 Opt-In Agent Memory & Live HTAP

**`bench/db/bench_aimem_htap.aln` ([`results_aimem_htap_w12.json`](../bench/db/results_aimem_htap_w12.json)).** Both baselines are the same engine: exhaustive flat ranking for `ai_memory` and a full snapshot rebuild for `dw_live_bridge`.

- **`ai_memory`** (20,000 rows, 8 dimensions, 128 queries, candidate pool 128): **100%** Recall@10 at **3,294 QPS**, p50 **302 µs**, p99 `370 µs` (exhaustive ranking `1,471 µs` per query); O(1) `mem-fork-episode` in **12.89 ns**; build `335 ms`.
- **`dw_live_bridge`** (100,000 base rows, mutations in two contiguous PK ranges, median of 5): 1,000 mutations apply in **0.675 ms** vs `161.4 ms` for a full snapshot ingest (**239x**) and `30.5 ms` for a layout rebuild (**45x**).

<details>
<summary>Full W12-5 dw_live_bridge table (median of 5)</summary>

- **100 mutations**
  - **Incremental:** **0.300 ms**
  - **Full snapshot ingest:** 164.3 ms
  - **Speedup vs full ingest:** 548.7x
  - **Layout rebuild:** 30.0 ms
  - **Speedup vs layout rebuild:** 100.2x
- **1,000 mutations**
  - **Incremental:** **0.675 ms**
  - **Full snapshot ingest:** 161.4 ms
  - **Speedup vs full ingest:** 239.0x
  - **Layout rebuild:** 30.5 ms
  - **Speedup vs layout rebuild:** 45.2x
- **5,000 mutations**
  - **Incremental:** **2.461 ms**
  - **Full snapshot ingest:** 176.7 ms
  - **Speedup vs full ingest:** 71.8x
  - **Layout rebuild:** 30.8 ms
  - **Speedup vs layout rebuild:** 12.5x

</details>

### W13-4 Live HTAP into AlienDW `DwDeltaTable`

**`bench/db/bench_htap_dw_delta_w13.aln` ([`results_htap_dw_delta_w13.json`](../bench/db/results_htap_dw_delta_w13.json)): 100,000 base rows (`id:i64`, `region:DwStrDict`, `category:DwStrDict`, `amount:i64`), median of 5 samples per case, every case checksum-verified.** End to end means applying the micro-batch plus running the analytical query; the baselines rebuild the AlienDW table from the snapshot (stock columns, or with dictionary columns) and run the same query.

- **100 mutations:** **6.04 ms** end to end (`1.10 ms` apply, `4.90 ms` query) vs `233.9 ms` for a stock full rebuild (**38.8x**) and `106.5 ms` for a dictionary rebuild (**17.7x**).
- **1,000 mutations:** **8.26 ms** (`3.33 ms` apply) vs `244.4 ms` (**29.6x**) and `112.3 ms` (**13.6x**).
- **5,000 mutations:** **19.01 ms** (`14.24 ms` apply) vs `223.1 ms` (**11.7x**) and `106.0 ms` (**5.6x**).
- **Compaction and open:** folding 10 delta stripes of 100 mutations each takes **0.58 ms**; opening the 100k-row session takes `27.7 ms`.
- **Post-`c89d367` single-shard & multi-shard CDC (`wave_14_4` in `results_htap_dw_delta_w13.json`):** single-shard 100 / 1,000 / 5,000 mutations drop to **5.21 / 6.73 / 17.64 ms** end to end (**53.4x / 34.9x / 13.4x** vs stock rebuild; 100-mutation apply **0.335 ms**); `dw_dist_htap` multi-shard CDC ingests 100 mutations across 4 shards in **5.40 ms** (`0.70 ms` ingest) and 96 mutations across 8 shards in **5.86 ms** (`1.18 ms` ingest) on 100k base rows.

<details>
<summary>Full W13-4 dw_htap_delta table (median of 5, ms)</summary>

- **100 mutations**
  - **Apply:** 1.102
  - **Query:** 4.902
  - **Incremental end to end:** **6.035**
  - **Stock rebuild:** 233.866
  - **Dictionary rebuild:** 106.533
  - **Speedup (stock / dict):** 38.8x / 17.7x
- **1,000 mutations**
  - **Apply:** 3.331
  - **Query:** 4.844
  - **Incremental end to end:** **8.262**
  - **Stock rebuild:** 244.438
  - **Dictionary rebuild:** 112.305
  - **Speedup (stock / dict):** 29.6x / 13.6x
- **5,000 mutations**
  - **Apply:** 14.244
  - **Query:** 4.840
  - **Incremental end to end:** **19.014**
  - **Stock rebuild:** 223.102
  - **Dictionary rebuild:** 106.000
  - **Speedup (stock / dict):** 11.7x / 5.6x

</details>

Honest gaps: both baselines are AlienDW rebuilds on the same engine, not an external HTAP system, and the advantage shrinks as batches grow because apply time scales with the mutations while the rebuild cost stays flat.

### W14-4 HTAP and Encrypted Backup

**`bench/db/bench_htap_dw_delta_w13.aln` (`wave_14_4` in [`results_htap_dw_delta_w13.json`](../bench/db/results_htap_dw_delta_w13.json)): median of 5 samples per case, every case checksum-verified against the rebuilt table.** The single-shard rows rerun W13-4 after `c89d367` (the `dw_htap_delta` column re-chunk); the multi-shard rows feed `dw_dist_htap` with out-of-order shard batches and run a `GROUP BY` over the unified table.

- **Single shard, 100k rows:** 100 mutations apply in **0.335 ms** (**3.29x** faster than W13's `1.102 ms`) and finish end to end in **5.21 ms** vs `278.1 ms` for a stock AlienDW rebuild (**53.4x**) and `119.6 ms` for a dictionary rebuild (**23.0x**); 1,000 mutations apply in **1.98 ms** and finish in **6.73 ms** (**34.9x**).
- **Multi-shard `dw_dist_htap`:** 4 shards x 25 mutations into 50k rows in **4.17 ms** end to end (`1.00 ms` ingest) and 8 shards x 12 mutations in **4.08 ms** (`1.18 ms` ingest), both under 5 ms; on 100k rows **5.40 / 5.86 ms**. Every case is checksum-verified, and `tests/db/w14_dist_htap_backup_enc_test.aln` checks exact parity against the union rebuild.
- **`backup_enc`:** sealing and opening a 1 MiB Suite 1 payload runs at about **150 MB/s** (`151.6` / `140.7 MB/s` in one local run of the throughput probe in `tests/db/w14_dist_htap_backup_enc_test.aln`; not stored in a JSON).

<details>
<summary>Full W14-4 tables (ms)</summary>

**Single shard, 100k base rows (median of 5):**

- **100 mutations**
  - **Apply:** 0.335
  - **Query:** 4.893
  - **Incremental end to end:** **5.206**
  - **Stock rebuild:** 278.142
  - **Dictionary rebuild:** 119.591
  - **Speedup (stock / dict):** 53.4x / 23.0x
- **1,000 mutations**
  - **Apply:** 1.980
  - **Query:** 4.715
  - **Incremental end to end:** **6.728**
  - **Stock rebuild:** 235.009
  - **Dictionary rebuild:** 107.305
  - **Speedup (stock / dict):** 34.9x / 15.9x
- **5,000 mutations**
  - **Apply:** 12.856
  - **Query:** 5.111
  - **Incremental end to end:** **17.644**
  - **Stock rebuild:** 236.114
  - **Dictionary rebuild:** 112.368
  - **Speedup (stock / dict):** 13.4x / 6.4x

Folding 10 delta stripes of 100 mutations each takes `0.691 ms`; opening the 100k-row session takes `31.7 ms`.

**Multi-shard `dw_dist_htap` CDC (median of 5):**

- **4 shards · 50,000 base rows · 100 mutations**
  - **Ingest:** 1.003
  - **Query:** 3.195
  - **End to end:** **4.171**
- **8 shards · 50,000 base rows · 96 mutations**
  - **Ingest:** 1.183
  - **Query:** 3.028
  - **End to end:** **4.083**
- **4 shards · 100,000 base rows · 100 mutations**
  - **Ingest:** 0.700
  - **Query:** 4.697
  - **End to end:** **5.397**
- **8 shards · 100,000 base rows · 96 mutations**
  - **Ingest:** 1.178
  - **Query:** 4.718
  - **End to end:** **5.859**

</details>

Honest gaps: the HTAP baselines are AlienDW rebuilds on the same engine, not an external HTAP system, and the advantage shrinks as batches grow; the multi-shard collector runs in one process over shard snapshots, so network transport is not included; the `backup_enc` throughput comes from a single 1 MiB probe without an external baseline.

### Multi-Shard ACR, HTAP & Real Mobile Hardware

- **Multi-Shard ACR Scaling (`bench/db/bench_aliendb_acr.aln`, 1 -> 32 shards)**: **55.2M reads/s** (1 shard) -> **214.1M reads/s** (4 shards) and **3.43M writes/s** (1 shard) -> **11.43M writes/s** (4 shards), **10.03M writes/s** at 32 shards.
- **Zero-ETL AlienDB <-> AlienDW HTAP (`bench/db/bench_htap_dw.aln`)**:
  - 50,000-row zero-copy `ColSegment` handoff in **1.48-1.63 ms** (**71.8x-82.7x** vs row ingest).
  - Live concurrent ACR HTAP sustains **178,312 tx/s** OLTP + **1,099 rollups/s** OLAP on the same snapshot with bit-exact checksum parity (`dw=243513136 == db=243513136`).
- **8-Shard ACR Cluster (`W5`, 160k parallel reads)**: AlienDB ACR (`8` workers) **0.36 ms** vs 8-file SQLite3 pthreads **65 ms** (**~180x**).
- **Apple Silicon M4 Pro (`arm64` macOS, Apple `clang -O3`, `214 KiB` reactive / `263 KiB` full `--lib` Mach-O `.o`, same-process vs system `-lsqlite3`, 3-run median)**:
  - `W1` 500k PK (AlienDB includes table build): **12.28 ms** vs SQLite3 **161.63 ms** (**13.2x**).
  - `W2` 50k secondary index (AlienDB includes index build): **11.37 ms** vs SQLite3 **30.80 ms** (**2.7x**).
  - `W3` 20x columnar agg (1M row visits): **0.60 ms** vs SQLite3 **19.81 ms** (**33.0x**).
  - `W7` AlienGraph 200k edges (full load + G1 + G2 + G3): **16.46 ms**; `embed_reactive.aln` (`214 KiB` `.o`) verified live with Apple `clang -O3`.
- **Android 15 AArch64 (`arm64-v8a`, static zero-libc ELF64, `425 KiB` AlienGraph / `679 KiB` Vector / `902 KiB` FTS binaries)**:
  - `W3` 1M SIMD col agg **0.96 ms**, `W4b` 2k single-txn WAL **2.91 ms** (Tier 2 `fdatasync` **4.09 ms**, group-commit `gc50` **2.26 ms**), `W7` AlienGraph load **22.03 ms**, 2-hop **3.77 ms**.
  - **Live Android 15 Wave 6-8 Pager + PITR (`460 KiB` pager ELF)**: 1M-row 16 MiB pool random Load **1,178 ms**, Point Get **695.9 ms (1.44M/s)**, Range Scan **16.19 ms** (beats desktop LMDB!), Update 200k **256.2 ms**, 1M WAL-logged sorted bulk load **47.02 ms (21.3M rows/s)** + `25.0 ms` ckpt; 36/36 `pitr_test` PASS.
  - **Live Android 15 FTS + JSONB + Vector**: 20k-doc FTS build **109.28 ms**, 1-term BM25 **1.92 ms (260,630 QPS)**, 2-term AND **3.14 ms (159,275 QPS)**, 3-term OR **15.62 ms (32,010 QPS)**, JSONB GIN `@>` **27.41 ms (36,489 QPS)**, Hybrid HNSW+BM25 RRF **58.03 ms (8,616 QPS)**, IVF-SQ8 (Recall 1.0) **19,735 QPS**, filtered HNSW **10,500 QPS**.

### Honest Remaining Gaps (Wave 15)

- **No-WAL durability:** the 10M no-WAL ingest beats LMDB in every campaign but is durable only at checkpoints (LMDB is measured with `MDB_NOSYNC`, the same contract); acknowledged transactions need the WAL-logged modes.
- **Pager reads and memory:** in the eight-arm campaign the WAL-logged inline mmap arm trails LMDB on Get 1M (`1,302.0` vs `1,283.9 ms`), the heap-layout pool arm takes `8,327 ms` for 1M gets, and the mmap modes use `618` to `621 MiB` VmHWM vs `168 MiB` for the 16 MiB pool and `47` to `50 MiB` for RocksDB; the unbuffered single-row 1M load lost the second 1M campaign to RocksDB (`1,010.8` vs `879.7 ms`).
- **Relational `SIGKILL`-safe WAL commits:** LevelDB 1.23 `sync=false` (`2.561 ms`) still leads the relational `WalSyncUnbuffered` (`3.763 ms`); `wal_fast` wins, but only for dense fixed-width integer KV workloads.
- **Specialized JSONB indexes:** a SQLite covering expression index built for one exact nested predicate (`508 ns`) beats generic GIN containment (`734 ns`).
- **Wasm:** the 5/5 sweep uses the opt-in 16 MiB nursery; with the stock 4 MiB nursery the W15-2 rerun wins 3/5 on Node (packed build `10.05` vs `8.76 ms`) and 4/5 on Bun, the minor-GC nursery ceiling. AlienDB batches its lookups into one Wasm call while `sql.js` makes one JS call per lookup. `ADBW` v3 made the Wasm WAL's cold reload `8.7x`-`13.2x` faster, but opening a `sql.js` image is still faster (`11.24` vs `0.295 ms` cold, `24.28` vs `1.805 ms` with replay and query on Node) and publishing a checkpoint takes `10.68` vs `4.16 ms`, measured through a POSIX filesystem proxy rather than OPFS or IndexedDB; nonempty v3 checkpoints need upgraded readers.
- **Binary size:** the lite C-ABI saves `3.15%` on x86-64 and is `0.90%`-`0.96%` larger than the slimmed full `embed_wasm` on ARM64, against Wasm's `49.73%`, because the store and runtime dominate native objects.
- **Distributed:** `SIDX` equality loses throughput as shards are added (`0.34x` at 8 shards), hybrid search peaks at 4 shards, `438` to `578` multi-shard 2PC transfers per configuration do not commit, the W14-3 A/B attributes most of the async point gain to the toolchain and host rather than library changes, scaling stays sublinear on one host, and there is no external distributed database baseline yet.
- **Same-engine baselines:** the `dw_htap_delta`, `dw_dist_htap`, `pager_vacuum`, `ai_memory`, `dw_live_bridge`, `aql_opt` and `branch` results compare against other AlienDB or AlienDW code paths, and `backup_enc` throughput has no external baseline.
- **Benchmark noise:** the Wave 15 `wave_15_2` runs used a shared host with a fixed four-core affinity and nine samples per arm; the Wave 14 runs used a shared 192-vCPU VM (load average 39.9 to 71.2 for the pager campaigns, 30.8 and 44.5 at the end of the distributed runs); medians are reported, but absolute times differ between waves.

---

## Using AlienDB with Universal AlienMVC (Web, AlienTouch, Desktop & AlienOS)

**[Universal AlienMVC (`mvc`)](ALIEN-MVC-GUIDE.md)** uses AlienDB (`db.types`, `db.store`, `db.storage/DiskDb`, and typed AQL/MVCC queries) as its single storage layer across all four application targets:

- **Web servers (`mvc.model`)**: single-writer `DiskDb` (`MvcRepo`) with `O(|ops|)` delta-replicated reader actors, `AmortizedLease`, optimistic `row-ver` CAS, and forward-only migrations (`mvc.migrate`).
- **AlienTouch & WebAssembly**: direct `--caps none --strict-types` import of pure `db.store` repositories and `defschema`/`Changeset` codecs for AOT and `wasm32-web` builds (or `alien-mvc gen touch-schema` for `.ambc`).
- **Native Desktop (`mvc.desktop`)**: one authoritative local `DiskDb` opened explicitly via `disk-db-open-mode` / empty-dir-only `disk-db-create`, executing app writes and local sync metadata (reserved table `65500`) in one atomic `disk-db-exec-txn-checked` transaction.
- **AlienOS (`mvc.os`)**: pure `db.store` MVCC tables persisted as compact versioned JSON snapshots (`<= 65,536 B`) through an injected `/app` `FileCap`.

See the **[AlienMVC User Guide](ALIEN-MVC-GUIDE.md)**, **[Alien App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, and the 4-platform **[Universal AlienPic](../examples/alienpic/mvc/README.md)** sample sharing [`alienpic_store.aln`](../examples/alienpic/mvc/alienpic_store.aln) across every platform.

For Level 2-4 apps, AlienDB also hosts the restart-durable privacy deny fence and cleanup journal (`lib/privacy/erasure.aln`, tables `65510..65511`) feeding privacy-filtered AlienDW CDC (`lib/mvc/warehouse.aln`) and Alien-ML (`lib/mvc/ml.aln`); see the **[Verified Privacy Guide](ALIEN-PRIVACY-GUIDE.md)**.
