<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../assets/alien-db-icon.svg">
    <img src="../../assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# AlienDB: Native Embedded & Distributed Database for Alien (`db`)

- **Status**: Draft v3.2 (Mature verified sync: AlienQL-only, 434 machine-checked public proofs, 63 modules / 40,376 LOC split into 27 core / lite and 36 opt-in modules)
- **Scope**: Opt-in Extension (`lib/db/`, `tests/db/`, `bench/db/`, `bench/verify/db/`, `docs/designs/db/alien-db-design.md`)
- **Core Alien Impact**: **Zero stock cost** (same principle as ACR: zero bytes added to default Alien compiler, embedded stdlib, or static ELF64 binaries unless explicitly imported or enabled; gated by build artifact byte-parity check)

---

## 1. Motivation, Goals & Non-Goals

Mainstream databases pay a steep impedance tax at every boundary: schemas live in SQL DDL while application logic lives in a host language, queries cross string parsing and dynamic tuple boxing on every request, stored procedures lack static determinism or formal guarantees, and embedded local/mobile databases (SQLite, LMDB, Realm) share almost nothing with distributed OLTP backends (PostgreSQL, FoundationDB, CockroachDB, Spanner).

**AlienDB** applies the exact same architectural principle as **ACR** to data storage: one zero-dependency, pure-by-default Alien core that compiles natively across **embedded targets** (Linux x86-64/AArch64 static binaries, Apple iOS/macOS Mach-O `--lib`, Android NDK ELF `--lib`, Win64, Wasm32) and scales horizontally into a **distributed backend** over ACR green actors (`acr_supervisor`, `acr_raft`, `acr_crdt`, `acr_cluster`, `acr_qos`, `acr_tls`, `acr_quic`).

### Primary Goals
1. **Beat existing engines for Alien-native clients**: Eliminate SQL lexing/parsing/planning, dynamic row boxing, ORM marshaling, and client-server serialization on the Alien-native path. Macro-compiled typed queries, affine `!T` in-place batch updates, and snapshot-aligned SIMD columnar scans target beating C `-O3` SQLite3 (and competing directly with LMDB/DuckDB/Redis) on matched durability and caching tiers.
2. **Start small embedded, scale out on one pure core (eliminating disjoint stacks)**: Unify local embedded storage (SQLite/LMDB-style OLTP, secondary indexes, SIMD columnar analytics, crash-safe WAL, offline CRDT sync) and horizontally sharded distributed backends (multi-process `ALNR` shard clusters, Raft consensus, change streams, distributed AlienQL over live shards `db.acr_dist_aql_alnr`, and optional AlienGraph entity-link workloads) in one pure engine so applications never rewrite their data layer as they grow.
3. **Full vertical integration across the Alien stack**:
   - **Type System**: Schemas are native Alien types; refinement predicates are statically verified row/scalar constraints; pure `--caps none` transactions returning `Result` guarantee deterministic state-machine execution without ambient I/O.
   - **Compiler & Optimizer**: Hygienic macros compile schemas and queries directly into monomorphic AIR loops and SIMD columnar kernels; relational rewrite laws integrate with Alien's proof-carrying e-graph optimizer (`alien-opt`, Phase 2).
   - **SQL Rendering (Human Review Views)**: Following `alien-render`, `db-render-sql` renders closed typed AlienDB schema and query ASTs into clean, strictly parameterized PostgreSQL and SQLite SQL for human/DBA review and differential testing.
   - **AlienQL Only (Wave 10)**: AlienDB executes AlienQL (`db.aql`, `db.cidx`, `db.acr_dist_aql_alnr`) exclusively. The SQL compatibility adapter, SQL execution engines and PostgreSQL v3 wire servers were removed in Wave 10 as low return on investment; SQL text exists only as rendered output of `db.sql_render` for external databases and exports. Network clients use the typed binary `ALNR` v1 RPC (`db.acr_alnr_srv`, §3.7) and browser / edge hosts embed the pure `wasm32` AQL library (`db.embed_wasm`).
   - **Formal Verification & Deterministic Simulation**: Three explicitly bounded layers: (a) automated `--verify-native` / `--verify` (Lean 4) extraction on pure user schemas and transactions, (b) hand-modeled Lean 4 (`0 sorry`, sealed `--verify-acr-file` gate) inductive engine safety proofs with documented abstraction boundaries and differential conformance traces, and (c) FoundationDB/TigerBeetle-style deterministic crash/power-loss/partition simulation via `acr_chaos`.

### Explicit Non-Goals (M0 Baseline & Ongoing Discipline)
- No SQL execution, PL/pgSQL or PostgreSQL v3.0 wire protocol (removed in Wave 10; AlienDB executes AlienQL only, serves network clients over `ALNR` v1, and renders SQL for export).
- No shared mutable cross-actor buffer pool (fights ACR heap isolation; AlienDB is strictly shared-nothing per shard).
- No composite secondary indexes or Calvin deterministic transactions in M0 (cross-shard 2PC and HA Raft-per-shard 2PC subsequently landed in M2, True Serializable Snapshot Isolation in M4-M5, and composite B+Tree indexes in M7 (`db.cidx` since Wave 10); Calvin remains deferred; see §7).
- No untrusted-storage cryptographic MAC / anti-rollback guarantee in M0 (CRC32C detects accidental bitrot and torn writes; full authenticated storage over manifest + checkpoint + WAL + anti-rollback root remains deferred).
- Every durability tier and benchmark discloses its exact sync boundary honestly (§4.3): M0 shipped Tier 0/1 buffered WAL without kernel sync claims, and M1 subsequently landed Tier 2 `fd-fdatasync`, `fd-fsync-dir`, `fd-ftruncate`, `fd-flock`, and `io_uring` syscalls (§4.3, §7).

---

## 2. System Architecture: One Pure Core, Two Deployment Profiles

**AlienDB Pay-For-What-You-Use Architecture.** The [current module inventory](../../internals/db-internals.md#2-module-map) separates 28 core modules from 37 opt-in extensions and lists mobile storage separately. AlienQL is the execution language; SQL is rendered, never executed.

<blockquote>

**`CORE / LITE` · 27 modules**

- **Engine:** `types`, `btree`, `cidx`, `store`, `dense`, `dsl`, `ssi`, `aql`, `aql_opt`
- **Storage:** `wal`, `wal_fast`, `storage`, `pitr`, `pager*`
- **Embedded:** `embed_lite_core`, `embed_lite_wasm`, `embed_lite_c`, `embed_c`, `embed_reactive*`, `embed_wasm_accounts`
- **Network:** `acr_alnr_srv`
- **Footprints & gate:** `32.6 KiB` gz `wasm32` (`33,387 B`, `10.08x` smaller than `sql.js`) via `--wasm-strip`, `177.5 KiB` gz arm64 Darwin (`181.5 KiB` AArch64 Linux) C-ABI, enforced by `w12_lite_import_gate` (`0` disallowed imports)

</blockquote>

<blockquote>

**`OPT-IN`: 37 extensions and 63 `lib/db_mobile/` modules**

Linked only when imported (opt-in modules import core, never the reverse):

- **Edge:** `embed_wasm_wal` (`ADBW` v3 binary snapshots), `embed_wasm`, `embed_wasm_host_rows`
- **Mobile storage (`lib/db_mobile/`):** `ADMN` v1 manifests, `ADMS` v1 segments, `ADMQ`/`ADMR` v1 codecs, R2 `ext-bytes` `mmap` views (`ADRS v2`, `ADMF`/`ADMD`), `ADMH v1` HNSW vector snapshots, `ADME v1` encryption, crash recovery, Merkle/ADMC v1 sync, BM25 search & admission control (`63` modules, `47,826 LOC`)
- **Storage:** `pager_vacuum`, `backup_enc` (`ADBE` v1), `vector_1m_io`
- **HTAP:** `dw_dist_htap`, `dw_htap_delta`, `dw_live_bridge`, `dw_bridge`
- **Cluster (`11` ACR modules):** `ALNR`, Raft, 2PC, distributed AQL/joins, change streams, mTLS
- **Multimodal:** `aql_multi`, `ai_memory`, `jsonb_gin`, `vector`, `fts`, `graph`, `branch`

</blockquote>

<blockquote>

**`VERIFIED & CHAOS-TESTED`**

- **Formal proofs:** `434` public proofs (`356` Lean 4.36.0 model theorems + `68` theorems over `alien-lean` extractions of `11` shipped `lib/db` modules with `0`-drift gate + `10` `--verify` contracts; `0 sorry`, Init-only)
- **Chaos & fuzzing:** `12,100` chaos-swarm trials (`0` lingering processes) and `4,000+` fuzz seeds
- **CI coverage:** `make test-db` selects 75 suites.

</blockquote>

<blockquote>

**`DOGFOODED APPS` · `examples/db/`**

- **`notes_web_app`:** AlienWeb service over `pager_schema`, `embed_reactive_core`, and encrypted backups (verified in CI)
- **`offline_wasm_app`:** `embed_wasm_wal` ledger with torn-tail recovery on Node & Bun (verified in CI)

</blockquote>

**Wave 11 additions** (each detailed below): the cost-based optimizer `aql_opt.aln` and O(1) copy-on-write `branch.aln` in the pure core (§3.8); covering indexes, the opt-in `pager_mmap.aln` read path (§4.4) and the 3-tier `WalWriter` (§4.5) in storage; `OP_PIPELINE` and the mTLS arm for `ALNR` v1 (§3.7); and the multi-process `acr_dist_alnr.aln` / `acr_dist_alnr_node.aln` cluster (§3.9).

**Wave 12 additions**: the pay-for-what-you-use split into 25 core / lite and 37 opt-in modules with a fail-closed import-graph gate (§2.4); the opt-in `wal_fast` KV WAL, inline small-row leaves (`pager_inline`), frame-local gap leaves (`pager_gap`) and opt-in `pager_schema_jsonb` in storage (§4.7); the opt-in `jsonb_gin`, `ai_memory` and `dw_live_bridge` modules; pipelined shard group commit, paged online moves, follower rejoin, an online 2PC reaper and the keep-alive `acr_alnr_client` mTLS pool for distributed `ALNR` (§3.10); and the featherweight `embed_lite_wasm` / `embed_lite_c` profiles plus affine `embed_wasm_host_rows` staging. The text diagram below shows the long-standing layering.

**Wave 13 additions**: the `pager-open-wb` bounded write buffer, streaming sorted-run leaf builder and opt-in `pager-nowal` / `pschema-nowal` bulk ingest in the core pager (§4.8); the opt-in pure `embed_wasm_wal.aln` Wasm WAL codec and a `99.1 KiB` lite `wasm32` profile (§4.9); the zero-wait async fast path of the shard node, rolling `ADD_REPLICA` / `REMOVE_REPLICA` membership with epoch fencing and CRC-checked snapshot-stream rejoin, and the opt-in distributed AQL pushdown (`acr_dist_aql_push.aln`, `acr_dist_aql_alnr.aln`) over plaintext TCP or keep-alive mTLS shard connections (§3.11); and the opt-in live HTAP bridge `dw_htap_delta.aln` into the AlienDW `DwDeltaTable` (§3.12). At Wave 13 the tree held 67 modules (25 core / lite, 42 opt-in), backed by 306 sealed Lean theorems and the 3,000-trial Cycle 9 swarm (§5).

**Wave 14 additions**: six opt-in modules and no new core module, for 73 modules (25 core / lite, 48 opt-in): `pager_vacuum.aln` online compaction (§4.10); `wasm_release.aln` build-time Wasm stripping, which brought `embed_lite_wasm` to `89.75 KiB` gzip (§4.9; replaced in Wave 15 by the native `--wasm-strip` flag); `acr_dist_aql_join.aln` distributed joins and secondary-index scatter-gather and `acr_dist_stream.aln` multi-shard change streams (§3.13); `dw_dist_htap.aln` multi-shard HTAP (§3.14); and `backup_enc.aln` `ADBE` v1 encrypted backups (§3.15). The core pager gained a one-pass batch inline encoder and leaner sorted-batch and WAL paths (`pager.aln` `1,974` LOC), and shard nodes gained 2PC `COMMIT` coalescing. Lean sections 39-43 bring `AlienDbSafety.lean` to 356 sealed public theorems, and the Cycle 10 swarm runs 3,500 trials (§5).

**Wave 15 additions**: a de-bloat pass that leaves 73 modules (27 core / lite, 46 opt-in). Release Wasm builds use the compiler's native `--wasm-strip --wasm-min-pages 16` flags, so `wasm_release.aln` is gone and the stripped `embed_lite_wasm` is `86,271 B` gzip (`84.25 KiB`, §2.4); the ChaosDisk simulator moved out of the library to `tests/db/fixtures/chaos_disk.aln`; two export-free core modules were split out, `embed_lite_core.aln` (fixture generators and PK / index / `ColSegment` / reactive kernels shared by `embed_lite_wasm` and `embed_lite_c`) and the pure-Alien `embed_reactive_core.aln` (the reactive tables behind the `alndb_react_*` C ABI, importable from `--acr` and `--out-elf` programs); and `wal.aln` (`1,892` LOC), `embed_wasm.aln` (`254`), `embed_lite_wasm.aln` (`236`) and `embed_lite_c.aln` (`122`) shrank. `embed_wasm_wal.aln` writes `ADBW v3` checkpoints with packed binary integer tables and bulk-load replay while still reading v2 logs (§4.9); `pager_schema.aln` unlinks `schema.aps.tmp` when the `sys-rename` of `schema.aps` fails with `EIO`; `AlienDbExtractedProof.lean` adds 30 public theorems over `alien-lean` extractions of six shipped modules (§5); and `examples/db/` holds two dogfooding apps tested in CI (§7.2).

**Tier-1 pruning**: ten superseded modules (`7,747` LOC) were removed, leaving 63 modules (27 core / lite, 36 opt-in, 38,683 LOC). The in-process distributed generation (`acr_shard`, `acr_dist_aql`, `acr_2pc`, `acr_raft_2pc`, `acr_elastic`, `acr_cdc_durable`, `acr_aql_stream`) is superseded by the multi-process TCP / mTLS `ALNR` stack, so AlienDB's distributed profile is unified on one engine: `acr_dist_alnr*` (sharding, 2PC, quorum replication, split / merge, membership), `acr_raft_tcp`, `acr_dist_aql_{alnr,push,join}` (distributed AQL and joins), `acr_dist_stream` (change streams), `acr_mtls` and `acr_alnr_client`. The hyperscaler Tier 2.5 cold object-store tiering (`tier25`, `tier25_auto`) and the sharded actor property graph (`graph_acr`) were removed too; the pure `graph` and `graph_sql` modules remain (§2.3). The Lean models of the removed protocols stay in `AlienDbSafety.lean` as protocol-level proofs.

```text
                       +---------------------------------------------------+
                       |  Alien App / Agent / ALNR v1 Client / wasm32 Host  |
                       +-------------------------+-------------------------+
                                                 |
            +------------------------------------+------------------------------------+
            | AlienQL (AQL) Execution Path       |  SQL Rendering Only (Export)       |
            |  (deftable) (defquery) (deftxn)    |   sql_render.aln (PG / SQLite SQL) |
            |  aql.aln / cidx.aln (typed plans)  |   never parsed or executed         |
            |  acr_dist_aql_alnr.aln (dist. AQL) |                                    |
            |  acr_alnr_srv.aln (ALNR v1 RPC)    |  embed_wasm.aln: pure wasm32 AQL   |
            +-----------------+------------------+------------------+-----------------+
                              |                                     |
                              +------------------+------------------+
                                                 v
          +---------------------------------------------------------------------------+
          |         PURE FUNCTIONAL CORE (--caps none --strict-types --verify)        |
          |  * Single Authoritative Commit Root (DbSnap: tables + indexes + schema)   |
          |  * 32-Way HAMT PK + Hash Equality Indexes + Ordered B-Tree Range Indexes  |
          |  * Snapshot-Keyed Immutable Columnar Segments (i64-vec / f64-vec SIMD)    |
          |  * Single-Writer Serializable Lane + First-Committer-Wins SI (Not SSI)    |
          |  * ADBW v1 Binary WAL + Manifest-Selected Epoch Checkpoint Codec          |
          |  * Relational Algebra AST, Certified Rewrites & Parameterized SQL Render  |
          +----------------------+----------------------------------+-----------------+
                                 |                                  |
         +-----------------------v---------------+  +---------------v--------------------+
         |  EMBEDDED PROFILE (Mobile / Local)    |  | DISTRIBUTED PROFILE (--acr)        |
         |  * Zero-hop in-process handle         |  | * Multi-process ALNR shard nodes   |
         |  * Single-writer + O(1) snap handle   |  | * acr_supervisor + acr_qos quotas  |
         |  * Manifest + epoch WAL/ckpt files    |  | * acr_raft (CP: Raft log = WAL)    |
         |  * iOS/Android --lib + touch UI  |  | * acr_crdt (AP: CRDT-only tables)  |
         |  * Memory cap (<50 MiB prototype)     |  | * Single-shard linearizable txns   |
         |  * Offline acr_crdt cloud sync        |  | * Bounded best-effort actor CDC    |
         +-----------------------+---------------+  +---------------+--------------------+
                                 |                                  |
                                 +----------------+-----------------+
                                                  v
          +---------------------------------------------------------------------------+
          |                     THIN STORAGE & CHAOS SHELL                            |
          |  * Prototype (Tier 0/1): memory, or buffered WAL + manifest atomic rename |
          |  * Phase 1 (Tier 2): async io_uring / dirty-pool pread/pwrite/fdatasync   |
          |  * pager.aln + pager_schema.aln: 4 KiB pool, 10M rows in 16 MiB           |
          |  * Verification: ChaosDisk (volatile vs synced file & dir metadata)       |
          +---------------------------------------------------------------------------+
```

### 2.1 Embedded Profile (Mobile Native, CLI, Single-Node Services)
- Compiles inside the host Alien binary or C-ABI `--lib` shared/static library across all supported Alien targets (see Target Matrix in §4.3).
- **Single Authoritative Commit Root**: All tables, primary keys, authoritative secondary indexes, schema registry, and `tx_id` live inside one immutable `DbSnap` root. A commit publishes the new `DbSnap` atomically only after WAL append/sync completes cleanly (never partially exposing rows without updated indexes).
- **Snapshot Lifetime & Memory Accounting**: Creating a `DbSnap` handle is `O(1)` (pointer share), **not** zero memory cost: live readers pin old HAMT/B-tree nodes, and writes copy modified tree paths (FBIP in-place mutation applies only when a structure is uniquely owned `!T` during uncommitted batch construction). `DbEngine` tracks `min_active_snap_tx_id` via an explicit snapshot registry with configurable `max_retained_snaps`, `snap_lease_ms`, and `max_mem_bytes` soft budget (evicting unpinned `ColSegment` caches first, oldest `snap_tx_id` first, then rejecting new writers with `Err(DbErrMemLimit)`).
- **Prototype Dataset Envelope**: Because Prototype Embedded keeps active indexes in memory (3x-6x raw payload footprint with secondary indexes), it explicitly targets embedded datasets `< 50 MiB` on mobile and `< 1 GiB` on servers until Phase 1b paged out-of-RAM storage (`!PageBuf`) lands.
- **Writer Ownership & Uncertain Write Fencing**:
  - **Tier 1 (Prototype)** requires externally enforced single-process writer ownership on `<db_dir>` (an advisory `LOCK` file is checked on open as a guard against accidental misuse; atomic kernel `flock(2)` directory ownership is added in Phase 1 Tier 2).
  - **Uncertain Write Fencing**: If an append, sync, or manifest-switch operation returns an uncertain I/O failure (`EIO`, short write, partial rename), the writer transitions immediately to `FENCED` state, returns `Err(DbErrUncertainWrite)` (never claiming a definite abort when the frame may already have persisted and replay as committed), and refuses further writes until explicit recovery resolves the active epoch and committed prefix.

### 2.2 Distributed Profile (`--acr`, Backend Scale)
The distributed profile is unified on the multi-process TCP / mTLS `ALNR` engine; every module below is opt-in and built with `--acr`:
- **Shard processes (`acr_dist_alnr_node.aln`)**: every replica is an independent OS process with its own durable `DiskDb` WAL directory and TCP port. A node owns one contiguous route-key interval, every mutation (including its ownership bump) is one WAL transaction, and a primary acknowledges only after a strict majority of its replica group holds the `REPL` frame (§3.9, §3.10).
- **Coordinator (`acr_dist_alnr.aln`)**: persistent sessions with a routing view rebuilt from `HEALTH` replies; cross-shard 2PC with read-version certification at `PREPARE`, a durable decision on the primary participant (presumed abort) and `dist-alnr-recover`; online split / merge and paged moves; rolling `ADD_REPLICA` / `REMOVE_REPLICA` membership with snapshot-stream rejoin (§3.11).
- **Consensus (`acr_raft_tcp.aln`)**: real multi-process loopback TCP Raft over Tier 2 `DiskDb` with CRC32C snapshots and ReadIndex linearizable reads.
- **Query and streams**: distributed AQL scan, aggregate, top-k and RRF pushdown (`acr_dist_aql_alnr.aln`, `acr_dist_aql_push.aln`), distributed joins and secondary-index scatter-gather (`acr_dist_aql_join.aln`), and exactly-once multi-shard change streams (`acr_dist_stream.aln`) (§3.11, §3.13).
- **Transport and trust**: `acr_mtls.aln` (TLS 1.3, pinned server keys, PSK transcript MAC) and the keep-alive `acr_alnr_client.aln` pool; request ids are correlation only, so uncertain non-idempotent writes are reported, never blindly retried.
- **Removed generation**: the in-process ACR shard actors (`acr_shard`), in-process distributed AQL (`acr_dist_aql`), loopback 2PC and HA Raft-per-shard 2PC (`acr_2pc`, `acr_raft_2pc`), elastic Raft splits (`acr_elastic`), durable CDC / `LISTEN`-`NOTIFY` (`acr_cdc_durable`) and push streams (`acr_aql_stream`) were superseded by the modules above and removed in the Tier-1 pruning.

### 2.3 Unified AlienGraph Entity-Link Model
To avoid running separate relational + graph stacks for entity-link graph workloads, AlienDB treats **AlienGraph Objects & Edges** as a first-class data model over the exact same pure core (`lib/db/graph.aln`, `lib/db/graph_sql.aln`):
- **Data Model**:
  - **Objects (`GraphObj`)**: `(id: i64, otype: sym, version: u60, data: str)` stored in the shard's primary HAMT (`obj_get`, `obj_add`, `obj_update`, `obj_del`).
  - **Edges (`GraphEdge`)**: `(id1: i64, atype: sym, id2: i64, time: i64, data: str)` partitioned by `id1` and indexed per `(id1, atype)` by a dual persistent structure:
    1. `by-id2`: 32-way HAMT `(map i64 GraphEdge)` for `O(log32 D)` `edge_get(id1, atype, id2_list)` and overwrite detection;
    2. `by-time`: unboxed persistent `IntOrdTree` ordered by `(time, id2)` giving **`O(1)` `edge_count(id1, atype)`** via subtree size, **`O(log D + limit)` `edge_range(id1, atype, offset, limit)`** in `(time DESC, id2 DESC)` order, and **`O(log D + limit)` `edge_time_range(id1, atype, high, low, limit)`**.
- **Bidirectional Inverse Edges**:
  - Schemas register inverse pairs `(atype <-> inv_atype)` (e.g., `PEER <-> PEER`, `OWNS <-> OWNED_BY`, `DEPENDS_ON <-> DEPENDED_BY`).
  - Forward and inverse edges update **atomically in one commit** (strict symmetry invariant proved in Lean 4 for both distinct `atype != inv` and self-inverse `atype == inv`).
- **Removed sharded cache**: the in-process 2-tier ACR `GraphLeader` / `GraphFollower` cluster (`graph_acr.aln`, cross-shard canonical write owners, anti-entropy and refill fencing) was removed in the Tier-1 pruning; its refill-fencing model remains in `AlienDbSafety.lean`.
- **SQL Rendering for AlienGraph (`lib/db/graph_sql.aln`)**: opt-in `graph-render-ddl` and `graph-render-edge-range-sql` render AlienGraph object/edge schemas and queries into standard PostgreSQL/SQLite SQL for human DBA review and SQL interoperability, keeping `graph.aln` free of `sql_render` dependencies.


### 2.4 Pay-For-What-You-Use Core / Opt-In Boundary (Wave 12)
- **Rule**: a core / lite module may import only `result`, `std/*`, `math` and other core modules; `acr_alnr_srv` alone may also import `acr_net`. Opt-in modules may import the core, never the reverse, so a program that imports only core modules links none of the vector, FTS, JSONB GIN, graph, SQL-render, agent-memory, HTAP or cluster code.
- **Enforcement**: `tests/db/w12_lite_import_gate_test.aln` parses every `(import ...)` form in `lib/db/` outside strings and comments, computes each core module's transitive closure and fails closed on any other module, including 2-hop and external leaks (its unit regressions check `db.vector_quant`, `dw.db_bridge`, `acr_raft` and `acr_net`). It reports 27/27 core modules with 0 disallowed imports. Lean section 33 proves closed-allowlist closure soundness and the unreachability of heavy modules.
- **Refactors that made the split possible**: GIN containment moved from `jsonb` to `jsonb_gin`; multimodal AQL from `aql` to `aql_multi`; AJNB column validation from `pager_schema` to `pager_schema_jsonb`; HNSW / BM25 vacuum from `pitr` to `pitr_multi`; AlienGraph SQL from `graph` to `graph_sql`; the shared Wasm accounts schema into `embed_wasm_accounts`.
- **Measured effect** (`gzip -9 -n`, `bench/db/results/results_lite_sizes_w12.json`, native `--wasm-strip --wasm-compact --wasm-no-eh --wasm-min-pages 16` release Wasm & current C-ABI): `embed_lite_wasm` `33,387 B` (**32.6 KiB**, `84,732 B` raw, `16`-page `1.0 MiB` startup) vs `84,260 B` (`82.3 KiB`, `219,118 B` raw) for `embed_wasm` (**60.38%** smaller, **10.08x** smaller than `sql.js` at `336,396 B`); `embed_lite_c` `177.5 KiB` on arm64 Darwin, `181.5 KiB` on AArch64 Linux and `193.1 KiB` on x86-64.
- **Boundary cost**: lite profiles do not include multimodal search or JSONB containment. On native targets the lite C-ABI object is now about the size of the slimmed full `embed_wasm` built for the same target (`3.15%` smaller on x86-64, `0.96%` / `0.90%` larger on AArch64 Linux / arm64 Darwin) because the store, B+Tree and runtime dominate native objects, while the Wasm saving is `49.73%`.
---

## 3. Type System, Compiler, SQL Renderer & AlienQL Integration

### 3.1 Numeric, String & `NULL` Domain Contract (61-Bit Fixnum Safe)
Alien's native `i64` is a **61-bit signed fixnum** `[-2^60, 2^60 - 1]` (`[-1152921504606846976, 1152921504606846975]`). Values outside this range promote to `BigInt` at runtime. AlienDB enforces a strict, uniform numeric contract across disk, memory, `ALNR` wire, rendered SQL, and C-ABI boundaries:

- **`i64`**
  - **Exact Value Domain:** Signed 61-bit `[-2^60, 2^60 - 1]`
  - **On-Disk LE Encoding:** 8-byte signed LE (top 4 bits must sign-extend bit 60)
  - **SQL Dialect Mapping:** PG `BIGINT` / SQLite `INTEGER`
  - **Out-of-Range / Edge Behavior:** **Fail closed** (`Err(DbErrRange)`) on disk decode, arithmetic overflow via checked `db-i64-*`, SQL/PG ingest, and C-ABI ingress
- **`u60`** *(metadata: `lsn`, `tx_id`, `epoch`)*
  - **Exact Value Domain:** Unsigned 60-bit `[0, 2^60 - 1]`
  - **On-Disk LE Encoding:** 8-byte unsigned LE (top 4 bits MUST be `0`)
  - **SQL Dialect Mapping:** Internal metadata
  - **Out-of-Range / Edge Behavior:** **Fail closed** on decode or exhaustion (wraparound strictly forbidden)
- **`f64`**
  - **Exact Value Domain:** Finite IEEE-754 double (`NaN` rejected fail-closed in strict mode; `-0.0` normalized to `+0.0` in indexed keys while preserved in non-key columns)
  - **On-Disk LE Encoding:** 8-byte IEEE-754 LE
  - **SQL Dialect Mapping:** PG `DOUBLE PRECISION` / SQLite `REAL`
  - **Out-of-Range / Edge Behavior:** Reject `NaN` fail-closed in strict mode & indexed keys
- **`bool`**
  - **Exact Value Domain:** `nil` (`0`) or `t` (`1`)
  - **On-Disk LE Encoding:** 1-byte (`0` or `1`)
  - **SQL Dialect Mapping:** PG `BOOLEAN` / SQLite `INTEGER`
  - **Out-of-Range / Edge Behavior:** Fail closed on non-`0`/`1` byte
- **`str`**
  - **Exact Value Domain:** Valid UTF-8, length-prefixed (`u32 <= 4 MiB`), **no embedded NUL (`0x00`)** at SQL/C-ABI boundaries
  - **On-Disk LE Encoding:** `u32 len` + UTF-8 bytes
  - **SQL Dialect Mapping:** PG `TEXT` / SQLite `TEXT`
  - **Out-of-Range / Edge Behavior:** Fail closed on invalid UTF-8, over-limit length, or embedded NUL
- **`bytes`**
  - **Exact Value Domain:** Raw immutable byte string (`u32 <= 4 MiB`)
  - **On-Disk LE Encoding:** `u32 len` + raw bytes
  - **SQL Dialect Mapping:** PG `BYTEA` / SQLite `BLOB`
  - **Out-of-Range / Edge Behavior:** Fail closed on over-limit length
- **`(? T)`**
  - **Exact Value Domain:** Nullable column (`None` = SQL `NULL`, `Some v` = value)
  - **On-Disk LE Encoding:** 1-byte presence tag (`0` or `1`) + payload
  - **SQL Dialect Mapping:** Nullable column (`NULL` allowed)
  - **Out-of-Range / Edge Behavior:** 3-valued SQL logic mapped explicitly at SQL boundary; excluded from `NOT NULL`

*(Full signed 64-bit `i64-raw` packed columns for external 64-bit IDs are deferred to Phase 1 as an explicit opt-in type.)*

### 3.2 Schema Declaration (`deftable`) & Schema Evolution
```lisp
(deftable Account
  (:version 1)
  (:pk id i64)
  (:col owner str)
  (:col balance i64 (>= balance 0))
  (:col tier i64 (and (>= tier 0) (<= tier 3)))
  (:index idx-owner owner)              ; single-column hash equality index (HAMT)
  (:ordered-index idx-balance balance)) ; single-column ordered range/sort index (B-tree)
```

At compile time, `(deftable Account ...)` expands hygienically into:
1. Native immutable `(struct Account (id i64) (owner str) (balance i64) (tier i64))` + constructors/accessors.
2. Pure row-invariant validator `(def Account-valid-p ((r Account)) -> bool ...)` plus a refined checked constructor whose inline contract is directly provable by `--verify-native` and `--verify` (Lean 4).
3. Canonical versioned binary row codec (`Account-encode` / `Account-decode`) prefixed with **`schema_version:u32`** (uniform `u32` width across row codecs, catalog, and `SCHEMA_REG` WAL records), enforcing exact bounds, UTF-8 validity, and 61-bit range checks fail-closed.
4. Typed index key extractors and a pure `TableSchema` value (`Account-schema`) holding table name, `schema_version:u32`, column types, refinement ASTs, and index specs.
5. **Schema Evolution**: `TableSchema` carries monotonic `schema_version:u32` persisted in checkpoints and `SCHEMA_REG` WAL records. Tables bind by persisted `(table_id, table_name, schema_version)` so reordering `(deftable ...)` declarations across restarts never corrupts data. Pure migration functions `(OldRow -> (Result NewRow DbErr))` upgrade rows lazily on decode or eagerly on checkpoint.

### 3.3 Native Compiled Queries (`defquery`) & Index / Physical Plan Contract
Queries bind explicitly to a table's generated schema descriptor (working cleanly across modules without hidden global macro state):

```lisp
(defquery rich-accounts ((snap DbSnap) (min-tier i64) (min-bal i64))
  (:from Account :pk id :cols (id owner balance tier) :indexes ((idx-balance :ordered balance)))
  (:where (and (= tier min-tier) (>= balance min-bal)))
  (:order-by balance :desc :tie-break id :asc)
  (:limit 20)
  (:select id owner balance))
```

**Explicit Index & Physical Plan Contracts**:
- **Primary Key (`:pk`)**: 32-way HAMT `(map Pk Row)` -> `O(log32 N)` lookup/update/delete; `O(1)` snapshot handle share.
- **Hash Equality Secondary Index (`:index`)**: Single-column `(map IdxKey (map Pk bool))` -> `O(log32 N + K)` exact equality lookup (`=`), `O(log32 N)` insert/delete. Intended for medium/high cardinality (packed PK vector / bitmap storage remains deferred). **Never used for range queries.**
- **Composite B+Tree Index (`db.cidx`, landed in M7, AlienQL-only since Wave 10)**: a persistent `Cidx` keyed by an order-preserving, NUL-free encoding of the column values plus the PK (exact IEEE-754 `f64` order with `-0.0 == +0.0` and `NaN` last, escaped text and bytes) -> leftmost-prefix equality (`cidx-seek`, `cidx-prefix-scan`, `aql-cidx-seek`) and equality + range (`cidx-range-scan`, `aql-cidx-range`), maintained from staged `TxnOp`s by `cidx-maintain`.
- **Ordered Secondary / PK Range Index (`:ordered-index`)**: Single-column persistent copy-on-write B+tree (branching factor 32, leaf chunks of 16-32 sorted `(IdxKey, Pk)` pairs) -> `O(log32 N)` insert/delete, `O(log32 N + K)` ordered range scans (`>=`, `<=`, `between`) and `ORDER BY` prefix walks with deterministic `Pk` tie-breaking.
- **Snapshot-Keyed Immutable Columnar Segments (`ColSegment`)**:
  - Columnar SIMD caches are **never mutated in place** across live MVCC snapshots.
  - Each `ColSegment` is an immutable struct keyed by **`(db_uuid, table_id, snap_tx_id)`** covering the complete table snapshot (`row_count` rows in canonical PK-sorted order) with packed `i64-vec` / `f64-vec` arrays and validity bitmaps for nullable columns.
  - **Eviction**: Segments whose `snap_tx_id` has zero live readers in the snapshot registry are immediately eligible for eviction; under `max_mem_bytes` pressure, `DbEngine` evicts oldest `snap_tx_id` segments first.
  - **Equivalence Contract**: Integer `SUM`/`COUNT`/`MIN`/`MAX` use checked 61-bit arithmetic (returning `Err(DbErrRange)` identically on overflow across both row and columnar paths; empty input returns `COUNT=0` and `None` for `SUM`/`MIN`/`MAX`/`AVG`; `NULL` rows excluded identically). Because IEEE-754 `f64` addition is non-associative, `f64` columnar sums explicitly specify deterministic left-to-right canonical PK order (matching the row scan order) or label SIMD parallel `f64` reduction as an opt-in `:approx-fp` fast path!
- **Deterministic Ordering & `LIMIT` Pushdown**: `LIMIT k` without `ORDER BY` is explicitly unordered; `ORDER BY col` always breaks ties deterministically by primary key. Top-K selection (`O(N log K)`) is used when `ORDER BY` does not match an ordered index; `LIMIT` never pushes below a non-order-preserving `Filter` or `Sort`.

### 3.4 Pure Effect-Checked Transactions (`deftxn`): Concrete Calling Convention
Transactions are 100% pure (`--caps none --strict-types`), using Alien's Layer-2 `Result` type (`lib/result.aln`, zero `!try` capability needed) and checked 61-bit arithmetic (`db-i64-add`, `db-i64-sub`):

```lisp
;; Pure row/scalar invariant verified directly by --verify-native and --verify (Lean 4)
(def debit-checked ((bal i64 (>= bal 0)) (amt i64 (>= amt 0)))
    -> (i64 (and (>= result 0) (<= result bal)))
  (if (> amt bal) bal (- bal amt)))

;; Pure database transaction over immutable DbTxn staging context (zero !io / !try)
(deftxn transfer-account ((tx DbTxn) (from-id i64) (to-id i64) (amt i64)) -> (Result (pair DbTxn i64) DbErr)
  (cond
    ((<= amt 0) (Err (DbErrConstraint "transfer amount must be positive")))
    ((= from-id to-id) (Err (DbErrConstraint "self-transfer forbidden")))
    (t
     (let-result ((src (db-txn-get-Account tx from-id))
                  (dst (db-txn-get-Account tx to-id)))
       (if (< (account-balance src) amt)
         (Err (DbErrConstraint "insufficient funds"))
         (let-result ((new-src-bal (db-i64-sub (account-balance src) amt))
                      (new-dst-bal (db-i64-add (account-balance dst) amt)))
           (let* ((src2 (account-with-balance src new-src-bal))
                  (dst2 (account-with-balance dst new-dst-bal))
                  (tx1  (db-txn-put-Account tx from-id src2))
                  (tx2  (db-txn-put-Account tx1 to-id dst2)))
             (Ok (cons tx2 new-src-bal)))))))))
```

**Execution & Isolation Contract**:
1. **Single-Writer Strictly Serializable Lane (`db-exec-txn`, Default)**: Inside the embedded writer or ACR shard actor, `db-exec-txn` binds `tx` to the latest committed `DbSnap`, executes the pure `deftxn`, validates all modified row refinements, appends the atomic write-set to the WAL (or Raft log), waits for durability per tier, and atomically publishes the new `DbSnap` root. Because read, compute, and commit serialize inside the writer lane, **single-shard transactions in this lane are Strictly Serializable** (zero write skew).
2. **Optimistic Snapshot Isolation (`db-begin-si` / `db-commit-si`, Opt-In)**: `db-begin-si` pins an immutable `DbSnap` at `base_tx_id` with a `lease_deadline_ms` in the snapshot registry. At commit, the writer validates ALL four preconditions before merging the staged write-set onto the latest committed root:
   - (a) **Lease live**: `now_ms <= snap.lease_deadline_ms` (else `Err(DbErrLeaseExpired)`);
   - (b) **Conflict history retained**: `base_tx_id >= min_retained_conflict_tx_id` (else `Err(DbErrHistoryPruned)`);
   - (c) **Zero write-write overlap**: no key in the staged write-set was modified by any committed transaction with `tx_id > base_tx_id` (else `Err(DbErrConflict)`);
   - (d) **Zero schema conflict**: for every accessed table `T`, `current_snap.schema_version[T] == base_snap.schema_version[T]` (else `Err(DbErrConflict)`).
   `db-commit-si` itself implements **First-Committer-Wins Snapshot Isolation (SI)** (write skew is possible when using SI directly). **True Serializable Snapshot Isolation (SSI)** subsequently landed in M4-M5 (`db.ssi`, Cahill et al. `SIREAD` key/range/table locks, rw-antidependency pivot abort `40001`, sticky GC conflict flags, 18 Lean 4 SSI proofs; the Wave 10 cross-shard Cahill certifier lived in the since-removed `db.acr_dist_aql`, see §7). Conflict history older than `min_active_snap_tx_id` is pruned on every commit.

### 3.5 SQL Rendering (`sql_render.aln`): Closed AST & Zero SQLi
Following `tools/xa_render.aln`, `sql_render.aln` (`--caps none --strict-types`) renders closed typed `TableSchema` and `QueryAst` values into `--dialect postgres` or `--dialect sqlite`:
- **Mandatory Parameterization**: Every query literal/parameter renders strictly as a numbered placeholder (`$1, $2, ...` in Postgres; `?1, ?2, ...` in SQLite) paired with a typed `(list ParamVal)` bind list. **No inline string-escaped user literals are ever emitted.**
- **Strict Identifier Quoting**: Identifiers must be valid non-empty UTF-8 with zero NUL/control bytes (`< 0x20` rejected fail-closed). Identifiers matching `^[A-Za-z_][A-Za-z0-9_]*$` (excluding SQL reserved keywords) render clean or double-quoted; any other allowed identifier is double-quoted with `"` doubled (`""`) in both Postgres and SQLite.
- **Restricted DDL `CHECK` Rendering**: Only a closed pure arithmetic/comparison AST subset (`=`, `!=`, `<`, `<=`, `>`, `>=`, `and`, `or`, `not`, `+`, `-`, column refs, integer literals) renders into SQL `CHECK (...)`; any unsupported predicate fails closed with `Err` rather than silently dropping a constraint.
- **Provenance Comments**: Optional `-- AlienDB: <query-name>` comments reject `\r`, `\n`, and control characters fail-closed.

### 3.6 AlienQL Only: Typed Query Engine (`aql.aln`) & Distributed AQL
Wave 10 removed every SQL execution path (`sql_compat`, `sql_exec`, `sql_adv`, `sql_win`, `sql_plan`, `sql_w9_engine`, `vector_sql`) and every PostgreSQL wire server (`acr_pg_srv`, `acr_pg_fast`, `pg_w7_dispatch`, `pg_w8_ext`, `acr_dist_pg`, `acr_dist_sql`) as low return on investment. AlienDB executes AlienQL only:
1. **`lib/db/aql.aln` (Pure, `--caps none`)**: typed `AqlPred` predicates with SQL three-valued logic and `AqlPlan` trees evaluated directly over the single authoritative `DbSnap`: PK / secondary / composite access, project / order / limit / distinct / top-k, overflow-checked aggregates and grouped aggregates, window functions, hash and sort-merge joins (`INNER` / `LEFT`, `-0.0 == +0.0`, NULL and `NaN` keys never match), and materialized views. Writes stay on the single-writer `DbEngine` lane and First-Committer-Wins SI (§3.4). Opt-in multimodal composition (`aql-vec-knn`, `aql-vec-knn-where`, `aql-fts`, `aql-hybrid`, JSONB, graph, `aql-opt-vector`, `aql-opt-fts`, `aql-opt-render-sql`) lives in **`lib/db/aql_multi.aln`**.
2. **Distributed AQL (`acr_dist_aql_alnr.aln`, `acr_dist_aql_push.aln`, `acr_dist_aql_join.aln`, `--acr`)**: scan, aggregate, top-k, RRF and joins pushed down to live multi-process `ALNR` shards (§3.11, §3.13). The in-process `acr_dist_aql.aln` shard-actor cluster of Wave 10 was removed in the Tier-1 pruning.
3. **`lib/db/sql_render.aln`** (§3.5) keeps rendering parameterized SQL for external databases and exports; nothing in AlienDB parses it back.
4. **`lib/db/cidx.aln` (Pure, 224 LOC)**: the composite B+Tree index behind `aq/aql-cidx-*` (§3.3).
5. **`lib/db/embed_mods/embed_wasm.aln` / `embed_lite_wasm.aln` / `embed_lite_c.aln` (Pure, `--caps none`, `--lib`)**: zero-JS-glue `wasm32` and C-ABI embedded profiles. `embed_lite_wasm.aln` (`32.6 KiB` gzip native `--wasm-strip` release) and `embed_lite_c.aln` provide core `DbSnap`, B+Tree, `ColSegment`, WAL, and reactive views with zero multimodal dependencies over the shared `embed_lite_core.aln` kernels, while `embed_wasm.aln` (`82.3 KiB` gzip) adds HNSW and BM25. Opt-in multimodal PITR vacuum (`pitr-vacuum-vector`, `pitr-vacuum-fts`) lives in **`lib/db/pitr_multi.aln`**.

### 3.7 Native Typed Binary RPC (`acr_alnr_srv.aln`, `ALNR` v1)
With the PostgreSQL wire servers gone, network clients reach AlienDB through one small typed binary protocol whose server is a thin `--acr` shell around the same verified `DbEngine` and `DiskDb`:
- **Frame**: 13-byte little-endian header (`"ALDB"`, `u32` body length, `u8` opcode, `u32` request id) and a 1 MiB body cap checked before any body is accumulated or a reply encoded. Replies echo opcode and id and lead with a status byte (`0` OK, `1` not found, `2` invalid request, `3` rejected, `4` unavailable or uncertain, `5` response too large). Table ids, column and limit fields are `u32`; keys, deltas and sums are canonical signed 61-bit integers (`dbt/enc-i61`), and rows are canonical `DbRow` codecs. Trailing bytes and unknown nested opcodes fail closed before storage is touched.
- **Opcodes**: `PING` (1), `GET` (2), `PUT` (3), `DEL` (4), `RANGE` (5, at most 4,096 rows and only while the reply fits the cap), AQL `SUM >=` (6, `aq/aql-sum-ge` over the snapshot), `TRANSFER` (7, the four-write account / branch / teller / history transaction), `BATCH` (8), `CHECKPOINT` (9), sync mode (10) and `STATS` (11: commits, batches, active TCP clients, mode, max batch).
- **Actor topology**: an accept loop spawns one worker actor per persistent loopback TCP connection (at most 64 at once; `PING` and malformed requests never reach the writer) and forwards reads as `Query` and decoded writes as `Job` messages to a single `DiskDb` owner actor (a 30 s reply timeout is reported as status `4`). The owner recovers or creates the database itself, so a large `DbSnap` never crosses a mailbox, and it answers reads and durability controls in mailbox order, so a read sees every earlier acknowledged write.
- **WAL group commit**: the owner drains up to 64 queued writes or 4 MiB of bodies into one group, never crossing a read or durability barrier, and commits it as one WAL append. In `fsync` mode the group ends in one `fdatasync` before any reply; in `async` mode replies follow the OS append and a periodic `fdatasync` (due even under a continuously nonempty queue) bounds the loss window. An application error inside a group is isolated by recommitting its requests one by one, so other valid requests are kept; an uncertain I/O or background sync error fences the handle until an explicit reopen, the WAL is checkpointed at 16 MiB (well below the 64 MiB replay cap), and only successful groups are counted in `STATS`.
- **Retry and trust contract**: request ids are correlation only, not deduplication keys, so clients must never blindly retry an uncertain non-idempotent write. Authentication is layered on top: `rpc/alnr-srv-dispatch` adapts a complete authenticated payload to an `acr_mtls` TLS listener, and the caller authorizes every operation.
- **Verification**: `tests/db/acr_alnr_srv_w10_test.aln` drives a live server over loopback (strict transfers acknowledged before abrupt exit, exact committed rows and balances after a process crash, writer lock released on recovery); the WAL group-commit framing, torn-tail prefix recovery and transfer conservation are modeled in `AlienDbSafety.lean` section 22.
- **`OP_PIPELINE` (opcode 12, Wave 11)**: one exchange carries a `u32` count of `(u8 opcode, u32 size, body)` entries for opcodes 1..8, and the reply repeats the layout with status-prefixed sub-bodies in request order. Entries are independent transactions (reads observe earlier successful writes), consecutive writes coalesce into one WAL flush, reads and malformed sub-bodies are ordering barriers rather than pipeline-wide rollbacks, nested pipelines and control opcodes are rejected, an invalid envelope executes nothing, and an oversized sub-reply becomes status `5`. Coalesced group commit and pipeline fencing are modeled in `AlienDbSafety.lean` section 24.
- **mTLS arm (Wave 11)**: the benchmark measures `alnr-srv-dispatch` behind `acr_mtls` with a fresh TCP connection, TLS 1.3 handshake (pinned server key) and client PSK per exchange (`466.9 TPS` `fsync`, `666.4 TPS` `async`), so it bounds the full handshake cost rather than a persistent TLS session.

### 3.8 Cost-Based Optimizer (`aql_opt.aln`) & O(1) Copy-on-Write Branching (`branch.aln`, Wave 11)
Both modules are pure (`--caps none`) and operate on immutable `DbSnap` roots:
- **`aql_opt.aln`**: `aql-analyze` collects per-table statistics (row count, distinct non-null values, nulls, extrema and at most sixteen equi-depth buckets per column); `aql-opt-catalog` binds them to one exact snapshot so estimates and indexes cannot drift, and `aql-opt-add-composite` builds composite indexes only from the catalog's own rows. `aql-opt-plan` chooses access paths (PK, secondary, composite, scan) and an inner-join order by estimated page and tuple work, `aql-opt-execute` runs the plan through `aql.aln` (results are unordered bags unless ordered explicitly), and `aql-explain` returns the plan tree without executing it. Opt-in `aql_multi.aln` provides `aql-opt-render-sql` (delegating to `sql_render` without any SQL execution path), `aql-opt-vector` (verified bitmap for narrow filters, adaptive HNSW for broad ones), and `aql-opt-fts` (BM25 index). Plan equivalence is modeled in `AlienDbSafety.lean` section 27.
- **`branch.aln` (161 LOC)**: `branch-fork` shares the entire persistent root and history (no traversal, no copy: `7.36 ns` at 100k rows); `branch-commit` appends monotonically numbered revisions with branch-local LSNs and timestamps supplied by the caller; `branch-as-of` / `branch-revision-as-of` give LSN time travel; `branch-diff` returns exact row-only changes in table-id then PK order (DDL is not a row change); `branch-merge` performs a 3-way merge from an explicit ancestor and returns `Merged` or `Conflicted` with per-key `MergeConflict` records. Modeled in `AlienDbSafety.lean` section 28.

### 3.9 Multi-Process Distributed `ALNR` (Wave 11)
- **Shard nodes (`acr_dist_alnr_node.aln`, 1,683 LOC in Wave 11; 1,754 after Wave 13)**: every replica is an independent OS process (the same binary started with `--dan-node` under `timeout -s KILL`) with its own `DiskDb` and TCP port. A node owns one contiguous route-key interval (range mode, or a 30-bit key mix in hash mode) and stores KV rows, durable 2PC intents, multimodal documents, primary commit records and its ownership row in five tables; every mutation, including its ownership sequence bump, is one WAL transaction. A primary ships each committed mutation to its followers as a `REPL` frame and acknowledges only after a strict majority of its group holds it. Replies extend the `ALNR` status byte with `6` not owner, `7` migrating and `8` not primary.
- **Coordinator (`acr_dist_alnr.aln`, 918 LOC in Wave 11; 1,009 after Wave 13)**: a client library whose `DanSess` keeps persistent TCP sessions and a routing view rebuilt from `HEALTH` replies, so ownership changes from splits, merges and failover are discovered, never assumed. Cross-shard transfers run 2PC with read-version certification at `PREPARE` and the decision recorded durably on the primary participant (presumed abort); `dist-alnr-recover` resolves every in-doubt prepare after crashes. Searches fan out in parallel and merge vector top-k, globally normalized BM25 (statistics round, then scoring round) and RRF hybrid ranking at the coordinator. `dist-alnr-split` / `dist-alnr-merge` freeze, export, import and drop the moved interval with checksum verification, and `dist-alnr-kill9` / `-restart` / `-promote` drive Jepsen-style failover. 2PC recovery and quorum safety are modeled in `AlienDbSafety.lean` section 26.
- **Push streams**: the Wave 11 loopback push-subscription server (`acr_aql_stream.aln`) was removed in the Tier-1 pruning; exactly-once multi-shard change streams are served by `acr_dist_stream.aln` (§3.13).


### 3.10 Distributed `ALNR` Group Commit, Paged Moves, Rejoin & Keep-Alive mTLS (Wave 12)
- **Pipelined shard group commit**: connection workers forward every buffered frame as one batch; the owner plans the writes of all queued sessions in order against a virtual snapshot and appends them as one WAL write. On the `fsync` tier without followers the `fdatasync` runs on a syncer actor, so the owner keeps appending, pure reads are served from the last durable snapshot, and every write reply is held until a covering `fdatasync` completes (fail-stop status `4` on failure). Replicating primaries commit with a 100 µs window and ship each group as one `REPL` burst.
- **Last-agent 2PC**: `COMMIT_LA` (op 37) certifies, applies and records the decision at the primary participant in one durable transaction; delta writes skip the read round, the secondary `COMMIT` is pipelined, and table-4 abort tombstones reject a late `PREPARE` or `COMMIT_LA` after recovery or the reaper aborted it.
- **Paged online moves and follower rejoin**: `PAGE` / `IMPORT_PAGE` / `FREEZE` / `MIG_COMMIT` (ops 51-54) copy a range in cursor pages with a dirty-key tracker and then a delta, verified by `(rows, KV sum)` checksums. `REJOIN` (59) pins a primary snapshot and pages tables 1..4, `INSTALL` (61) wipes and installs it on the follower (sequence `0` until done), then the primary replays its WAL tail and attaches the follower. `AGED` (60) lists aged in-doubt prepares for `dist-alnr-reap-online`.
- **Keep-alive mTLS pool (`acr_alnr_client.aln`, 318 LOC, opt-in)**: one TLS 1.3 session per slot, pinned to the server's Ed25519 key and authenticated once with the client PSK (the `acr_mtls` proof), reused for request frames and `OP_PIPELINE` batches. Only requests that provably did not execute reconnect and retry. It removes the per-exchange handshake measured by the Wave 11 mTLS arm: at 1 client with `fsync`, `2,247.2 TPS` vs `426.5 TPS` for a fresh handshake per transfer in the same run.
- Modeled in `AlienDbSafety.lean` section 31 (durable read boundary, held-reply release, `COMMIT_LA` fencing, paged copy conservation, `INSTALL` promotion safety, exact-once TLS close); verified live by `tests/db/w12_dist_rejoin_mtls_test.aln` and the Cycle 8 swarm.

### 3.11 Async Fast Path, Rolling Membership & Distributed AQL Pushdown (Wave 13)
- **Async fast path**: on the buffered tier a primary without followers serves each batch directly. Every write is planned against the committed snapshot, executed once and appended to the buffered WAL, then answered at once; the gather, virtual replanning and commit window of the group-commit path are skipped. The `fsync` tier keeps the coalesced group commit and acknowledges only after the covering `fdatasync`.
- **Durable membership (table 6)**: `(epoch, replica count, replica ports)`. `ADD_REPLICA` (62) and `REMOVE_REPLICA` (63) are replicated, epoch-fenced writes: one applies only at the expected epoch and only when the result is the current set plus or minus the target. It commits with a strict majority and immediately becomes the quorum base. The primary attaches, and streams snapshots to, member ports only.
- **Snapshot-stream rejoin**: `SNAP_CHUNK` (64) pages tables 1-4 and 6 of a pinned snapshot in chunks of at most 64 KiB of entries, each with a CRC32C that the follower verifies before an idempotent install. The ownership row with the snapshot seq lands last, and the WAL tail replay then attaches the follower, so a replica past the 4,096-entry replication log catches up with seq 0 while half-installed (which doesn't prevent its promotion, see the [known problems](../../db.md#known-problems-acknowledged-writes-can-be-lost)).
- **Distributed AQL (`acr_dist_aql_alnr.aln` + `acr_dist_aql_push.aln`, opt-in)**: `SCAN_FILTER` (65), `AGG` (66) and `TOPK` (67) evaluate typed `AqlPred` predicates over a shard's owned KV rows. The coordinator merges scans in pk order, combines `GROUP BY` bucket partials with exact 61-bit sums, k-way merges top-k lists (pk breaks ties) and fuses several pushed-down rankings with RRF. Every query shape equals the single-node `aql` answer. Shard client actors hold keep-alive plaintext or mTLS connections; the mTLS front end runs inside each shard process (TLS 1.3, pinned Ed25519 key, `acr_alnr_client` PSK proof) and relays frames to the node over loopback.
- The search sidecars moved to `acr_dist_alnr_side.aln` (pure) to keep the node at 1,754 LOC; verified live by `tests/db/distributed/w13_dist_aql_membership_test.aln`.

### 3.12 Live Zero-ETL HTAP Delta Table (`dw_htap_delta.aln`, Wave 13, opt-in)
- **Model**: an `HtapDeltaSession` pairs the OLTP `DbSnap` with an AlienDW Wave 9D `DwDeltaTable` (`lib/dw/htap_delta.aln`): an immutable columnar base plus delta stripes, with string columns dictionary-encoded as `DwStrDict` and columns packed directly from rows (no `DwVal` boxing).
- **Apply**: `htap-delta-apply-batch` accepts one committed `TxnOp` micro-batch only with a strictly increasing `(tx-id, lsn)`; upserts and deletes suppress older versions through exact PK liveness and zone-map pruning, so a row is never counted twice. `htap-delta-apply-wal` replays ADBW bytes through `wal-replay`, applies commits past the watermark, truncates a torn tail and fails closed on corruption, stale epochs, schema or PK changes.
- **Read**: AlienDW AQL and `DwPlan` queries run on an O(1) live snapshot; `htap-delta-compact` folds the stripes into the base with an unchanged watermark. Modeled in Lean section 38 (stale-`tx-id` fencing, compaction preserving `SUM` and `COUNT`); verified by `tests/db/w13_htap_dw_delta_test.aln` and 600 Cycle 9 trials. 100 mutations into 100k rows take `6.04 ms` end to end vs `233.9 ms` for a full rebuild in W13; on the refreshed tree they take `1.46 ms` (`331 us` apply) vs `295.4 ms` stock rebuild (`202.8x`, §6.1).

### 3.13 Distributed Joins, Secondary-Index Scatter-Gather & Change Streams (Wave 14, opt-in)
- **Joins (`acr_dist_aql_join.aln`, 146 LOC)**: three shard opcodes on the `acr_dist_aql_alnr` session. `BJOIN` (69) ships a compact build relation to every primary, each shard hash-joins its owned KV rows locally (`INNER` or `LEFT`) and the coordinator k-way merges by probe pk; `CJOIN` (70) joins the KV and document tables on `id`, which route by the same key, so every pair is shard-local and nothing is shuffled (rows, or `COUNT` / `SUM(val)` / body-byte partials with 61-bit overflow failing closed); `SIDX` (71) answers `val = v` and `lo <= val <= hi` from a per-shard sorted `(val, pk)` index built lazily from the committed snapshot and never maintained by writes. Replies are cursor-paginated per shard; a build relation that does not fit one frame fails closed. Every shape equals the single-node oracle (`NULL` / `NaN` keys never match, `LEFT` pads exactly like `aql-hash-join`); modeled in Lean section 41 together with the 2PC `COMMIT` coalescing of the shard node (a `COMMIT`-only group waits at most 1 ms for the next `fdatasync`, and every held reply is released only after it, or failed with it).
- **Change streams (`acr_dist_stream.aln`, 229 LOC)**: `CDC_SINCE` (72) returns a primary's committed mutations after a cursor seq, read from the replication log (4,096-seq window) without blocking writers. A replicated primary answers only with a majority of its group attached, so any event served should survive a promotion (it doesn't always, see the [known problems](../../db.md#known-problems-acknowledged-writes-can-be-lost)). `DistChangeStream` keeps a per-shard LSN watermark vector and advances it as far as a poll has read, also when it delivers nothing; a failed, refused or leaderless group is rediscovered from `HEALTH`, and the numbering need not go on without gaps or repeats after a promotion, so events can be missing after a `kill -9` failover (the same list says when). The seq belongs to a log entry: a transaction with two keys gives two events with the same number. Cursors behind the window or ahead of the high water fail closed. Modeled in Lean section 42.
- Verified live by `tests/db/distributed/w14_dist_join_stream_test.aln` (TCP and mTLS parity, 4 x 3 failover stream) and Swarms 4 and 5 of the Cycle 10 swarm.

### 3.14 Multi-Shard HTAP Collector (`dw_dist_htap.aln`, Wave 14, opt-in)
- **Model**: a `DistHtapCollector` owns one AlienDW `DwDeltaTable` (through `dw_htap_delta.aln`), the disjoint `ShardRange` PK interval of every shard and a per-shard LSN vector watermark.
- **Apply**: `dist-htap-apply-shard-batch` accepts a shard's committed batch only when its LSN is strictly above that shard's watermark and every PK lies in that shard's range; batches of different shards may arrive in any order and commute because their PK sets are disjoint. A stale, duplicate or out-of-range batch leaves the collector unchanged. Upserts, deletes and delete + reinsert reuse the exact PK suppression of §3.12.
- **Parity**: `dist-htap-verify-parity` compares any AlienDW AQL query with a rebuild from the union of the shard snapshots; Lean section 43 proves disjoint-range PK uniqueness, batch commutation, stale / out-of-range rejection and `SUM` / `COUNT` parity with the union rebuild. 8 shards answer CDC plus `GROUP BY` over 50k rows in `4.08 ms` end to end (§6.1).

### 3.15 `ADBE` v1 Authenticated Encrypted Backups (`backup_enc.aln`, Wave 14, opt-in)
- **Scope**: pure `--caps none` code (native, mobile and `wasm32`) over the existing `lib/crypto.aln` and `lib/crypto_safe.aln` primitives, which it only reads; callers own the file I/O and must pass a fresh 16-byte CSPRNG salt per backup. This addresses the backup half of the M0 non-goal on authenticated, anti-rollback storage; live `MANIFEST` / checkpoint / WAL files remain CRC32C-only (§4.2).
- **Format**: a 64-byte authenticated header (magic `ADBE`, version `1`, suite, monotonic generation, base LSN, salt, chunk size, chunk count, plaintext length, reserved zero) followed by chunks of at most 16 MiB (64 KiB by default), each with a 16-byte tag.
- **Keys and nonces**: HKDF-SHA256(salt, master key, `"aliendb-backup-v1" || header`) yields a 32-byte subkey and a 12-byte base nonce, so the whole header is domain-separated in `info`. Chunk `i` uses nonce `base XOR LE64(i)` and AAD `header || LE64(i) || is_final`.
- **Suites**: Suite 1 ChaCha20-Poly1305 (RFC 8439); Suite 2 RFC 8452 AES-256-GCM-SIV, which stays safe when key, salt, header and length all repeat. `backup-enc-open` dispatches only on suites 1 and 2.
- **Fail-closed checks**: all-zero keys and salts are rejected in constant time; chunk-size and length arithmetic is pre-guarded against fixnum wrap and `u32` bounds before any allocation; reordered, duplicated, truncated or extended chunk streams and any header bit flip fail authentication; `min-expected-gen` rejects rollback to an older generation. `backup-enc-snap-export*` / `backup-enc-snap-restore*` wrap a `DbSnap` plus an optional WAL tail, and restore replays the tail through `wal-replay`.
- Modeled in Lean section 43 (suite dispatch, header-bound HKDF info, zero key / salt rejection, the length pre-guard, unique chunk nonces, anti-rollback fencing); seal and open run at about `150 MB/s` (§6.1).
---

## 4. Storage Engine, Crash-Safe Manifest/WAL Protocol & Durability Tiers

### 4.1 Crash-Safe Manifest + Epoch-Paired Checkpoint & WAL Protocol
Every durable database directory uses **immutable epoch-named files selected by one atomic manifest**:

```text
<db_dir>/
  MANIFEST              ; atomic-renamed 64-byte manifest selecting active (db_uuid, epoch, ckpt_lsn)
  ckpt.<epoch>.adbc     ; immutable checkpoint snapshot at exact committed LSN ckpt_lsn
  wal.<epoch>.adbw      ; append-only WAL containing committed frames with lsn > ckpt_lsn
  LOCK                  ; advisory lockfile (upgraded to kernel flock(2) in Tier 2)
```

**Manifest File Format (`ADBM v1`, fixed 64 bytes; future schema bumps advance `version`)**:
- `0..3`: `magic` = bytes `0x41 0x44 0x42 0x4D` (`"ADBM"`)
- `4..5`: `version:u16` = `1`
- `6..7`: `flags:u16` = `0` (reserved, fail-closed)
- `8..23`: `db_uuid:16B` (generated from OS CSPRNG `/dev/urandom` / `getrandom(2)` / WASI `random_get`, or explicitly supplied by deterministic test harnesses; fail-closed if no entropy source exists)
- `24..31`: `epoch:u60` (8-byte LE, top 4 bits `0`, monotonic starting at `1`)
- `32..39`: `ckpt_lsn:u60` (8-byte LE, exact last committed LSN baked into `ckpt.<epoch>.adbc`)
- `40..47`: `ckpt_tx_id:u60` (8-byte LE, exact last committed `tx_id` baked into `ckpt.<epoch>.adbc`)
- `48..59`: `reserved:12B` (`0`, fail-closed)
- `60..63`: `crc32c:u32` (Castagnoli CRC32C over bytes `0..59`)

**Database Initialization (`db-create`)**:
1. Write valid empty `ckpt.1.adbc` (`db_uuid, epoch=1, ckpt_lsn=0, ckpt_tx_id=0`, CRC32C footer) and valid empty `wal.1.adbw` (36-byte file header for `db_uuid, epoch=1`).
2. Sync both files (Tier 2).
3. Write `MANIFEST.tmp` (`db_uuid, epoch=1, ckpt_lsn=0, ckpt_tx_id=0`), sync (Tier 2), atomically `sys-rename("MANIFEST.tmp", "MANIFEST")`, sync directory (Tier 2).

**Crash-Safe Checkpoint Handover (`epoch E -> E+1`, Writer Paused at Committed LSN `C`)**:
1. Write full immutable snapshot at LSN `C` to `ckpt.<E+1>.adbc` (carrying `db_uuid, epoch=E+1, ckpt_lsn=C, ckpt_tx_id=T`, CRC32C footer), piece by piece (each time 4 MiB or more are waiting) with a running CRC32C, so that its size is not bounded by the 64 MiB string cap. Recovery checks the CRC32C of a larger file in one pass before it decodes the file in a second one.
2. Create successor WAL `wal.<E+1>.adbw` containing its valid 36-byte header (`db_uuid, epoch=E+1`, header CRC32C).
3. In Tier 2: `fdatasync(ckpt.<E+1>.adbc)`, `fdatasync(wal.<E+1>.adbw)`, and `fsync(dir)`.
4. Write `MANIFEST.tmp` pointing to `(db_uuid, epoch=E+1, ckpt_lsn=C, ckpt_tx_id=T)`, `fdatasync` (Tier 2), atomically `sys-rename("MANIFEST.tmp", "MANIFEST")`, `fsync(dir)` (Tier 2).
5. Resume writer appending to `wal.<E+1>.adbw` (starting at LSN `C + 1`).
6. Only *after* Step 4 succeeds, garbage-collect `ckpt.<E>.adbc` and `wal.<E>.adbw`.
7. A failed `sys-rename` (reported as `nil`, never as a raise) is resolved by reading `MANIFEST` back: epoch `E` with `MANIFEST.tmp` still present is a definite abort (the writer keeps appending to `wal.<E>.adbw`), epoch `E+1` means the rename landed and Step 4 continues with `fsync(dir)`, and anything else, like any failure after the rename, leaves the writer `FENCED` with every epoch file kept, so recovery uses whichever epoch `MANIFEST` durably names. A `FENCED` writer refuses checkpoints like every other write, and a torn-tail rollover that ends `FENCED` fails the open rather than returning the fenced handle.

**Post-Torn-Tail Recovery Rollover Rule (CRITICAL for Tier 1)**:
- Whenever recovery recovers cleanly at `last_valid_offset < file_size` (discarding an uncommitted torn EOF tail), the engine **MUST NOT append new frames after those torn bytes**. Before opening the writer:
  - In **Tier 2**, call `fd-ftruncate` on `wal.<E>.adbw` at `last_valid_offset` + `fd-fdatasync` (both builtins landed in M1; see §4.3). The code does not do this yet, it rolls over in Tier 2 too: a file that is only cut keeps what an earlier failed sync left in memory alone, so checkpoint, WAL and `MANIFEST` would have to be written again first.
  - In **Tier 1** (which avoids truncating an active buffered WAL in place and supports platforms where `fd-ftruncate` is unavailable), **immediately execute a checkpoint + epoch rollover `E -> E+1`** (using only create + atomic `MANIFEST` rename) so the writer starts on a clean `wal.<E+1>.adbw`!
- A missing or 0-byte `MANIFEST`, `ckpt.<E>.adbc`, or `wal.<E>.adbw` is **always a hard error** (never silently treated as an empty database).

### 4.2 Exact Binary WAL Format (`ADBW v1`) & Header-CRC Replay FSM

**WAL File Header (exact 36 bytes)**:
- `0..3`: `magic` = bytes `0x41 0x44 0x42 0x57` (`"ADBW"`, ASCII byte order)
- `4..5`: `version:u16` = `1`
- `6..7`: `flags:u16` = `0` (reserved in M0, fail-closed)
- `8..23`: `db_uuid:16B` (must match `MANIFEST.db_uuid`)
- `24..31`: `epoch:u60` (8-byte LE, top 4 bits `0`, must match `MANIFEST.epoch`)
- `32..35`: `header_crc32c:u32` (Castagnoli CRC32C over bytes `0..31`)

**WAL Frame Layout (exact 32-byte integrity-checked header + payload + 4-byte payload CRC32C)**:
- `0..3`: `frame_magic` = bytes `0x41 0x44 0x42 0x46` (`"ADBF"`)
- `4`: `op:u8` (`1=TXN_BEGIN`, `2=PUT`, `3=DEL`, `4=TXN_COMMIT`, `5=SCHEMA_REG`)
- `5..7`: `reserved:3B` (MUST be `0x00 0x00 0x00`, fail-closed)
- `8..15`: `lsn:u60` (8-byte LE, top 4 bits `0`; **strictly `prev_lsn + 1` on EVERY frame**, starting at `ckpt_lsn + 1`)
- `16..23`: `tx_id:u60` (8-byte LE, top 4 bits `0`; allocated monotonically at `TXN_BEGIN`, non-interleaved single-writer in v1)
- `24..27`: `payload_len:u32` (`<= 16 MiB`; checked before any addition/allocation)
- `28..31`: **`header_crc32c:u32`** (Castagnoli CRC32C over header bytes `0..27`! Authenticates `payload_len`, `op`, `lsn`, and `tx_id` *before* using `payload_len` to inspect remaining bytes!)
- `32..(32 + payload_len - 1)`: `payload`:
  - `TXN_BEGIN`: `0` bytes
  - `SCHEMA_REG`: `table_id:u32, schema_version:u32, name_len:u16, name_utf8, col_spec_len:u32, col_spec_bytes`
  - `PUT`: `table_id:u32, key_len:u32, key_bytes, val_len:u32, val_bytes` (validated `12 + key_len + val_len == payload_len` without overflow)
  - `DEL`: `table_id:u32, key_len:u32, key_bytes` (validated `8 + key_len == payload_len`)
  - `TXN_COMMIT`: `first_lsn:u60 (8B), op_count:u32 (4B)` (exact 12 bytes, where **`op_count` is the exact number of body frames (`PUT`/`DEL`/`SCHEMA_REG`), excluding `TXN_BEGIN` and `TXN_COMMIT`**, so `commit_lsn == first_lsn + op_count + 1` and `first_lsn` is the `TXN_BEGIN` LSN!)
- `tail (4 bytes)`: `payload_crc32c:u32` over bytes `0..(32 + payload_len - 1)`.

**Replay State Machine & Corruption vs Genuine Torn-Tail Detection**:
- Non-interleaved single-writer FSM: `IDLE` --(`TXN_BEGIN`, `tx_id == last_tx + 1`)--> `IN_TXN(first_lsn=lsn, ops=[], op_count=0, bytes=0)` --(`PUT`/`DEL`/`SCHEMA_REG`, same `tx_id`, `bytes <= 64 MiB`)--> `IN_TXN` --(`TXN_COMMIT`, same `tx_id`, exact `first_lsn` and `op_count` match)--> apply ops atomically to `DbSnap`, advance `last_valid_offset = frame_end`, return to `IDLE`.
- **Two-Stage Header-CRC Verification & Fail-Closed Automatic Recovery**:
  1. If `remaining < 32`: genuine short/truncated header at EOF -> stop at `last_valid_offset` (discarding any uncommitted `IN_TXN` buffer).
  2. Verify `header_crc32c` over bytes `0..27` FIRST, **before trusting `payload_len`**.
     - If `header_crc32c` **fails**: **automatic recovery always fails closed with `Err(DbErrCorruptWal offset)`** (whether mid-log or at EOF, because a complete corrupted 32+ byte region cannot be distinguished from damage to an acknowledged commit without an external sync boundary). Explicit offline `wal-salvage` may scan ahead and truncate damaged trailing bytes only under operator approval.
     - If `header_crc32c` **passes**, validate ALL semantic header fields BEFORE checking remaining payload bytes: `frame_magic == "ADBF"`, `op in 1..5`, `reserved == 0`, `lsn` in `u60` and `lsn == prev_lsn + 1`, `tx_id` in `u60` and legal for current FSM state (`IDLE` requires `TXN_BEGIN` with `tx_id == last_tx + 1`; `IN_TXN` requires `PUT`/`DEL`/`SCHEMA_REG`/`TXN_COMMIT` with matching `tx_id`), `payload_len <= 16 MiB`, exact/minimum payload lengths per opcode (`TXN_BEGIN == 0`, `TXN_COMMIT == 12`, `PUT >= 12`, `DEL >= 8`, `SCHEMA_REG >= 14`), AND `pending_txn_bytes + payload_len <= 64 MiB` (`max_pending_txn_bytes`). If ANY semantic header field or budget check fails, **fail closed immediately with `Err(DbErrCorruptWal offset)`** (never auto-truncating a semantically invalid complete header).
     - Only after both `header_crc32c` AND all semantic header checks pass:
       - If `remaining < 32 + payload_len + 4`: genuine incomplete payload write at EOF -> stop at `last_valid_offset` (discarding any uncommitted `IN_TXN` buffer).
       - Otherwise verify `payload_crc32c`: if it fails, **automatic recovery fails closed with `Err(DbErrCorruptWal offset)`** (never silently discarding a potentially acknowledged `TXN_COMMIT`); operator-approved truncation is strictly restricted to offline `wal-salvage`.
  3. If EOF is reached cleanly while `IN_TXN` (all trailing frames valid, no `TXN_COMMIT` written yet), discard the uncommitted `IN_TXN` buffer and stop at `last_valid_offset` (triggering Tier 1 epoch rollover `E -> E+1` or Tier 2 `ftruncate` before accepting new writes).
- **Resource & DoS Caps**: `max_frame_bytes = 16 MiB`, `max_pending_txn_bytes = 64 MiB`, `max_row_bytes = 4 MiB`, `max_wal_bytes_before_auto_ckpt = 64 MiB` (configurable). All length additions check bounds prior to allocation (safe on Wasm32 and 64-bit targets).
- **Threat Model (M0 vs Phase 1)**: M0 CRC32C protects local embedded files against accidental bitrot and torn writes; distributed replication runs over authenticated channels (`acr_tls` / HMAC peer transport). Full untrusted-storage MAC authentication across `MANIFEST` + `ckpt` + `wal` with anti-rollback root binding is deferred to Phase 1. An offline `wal-salvage` helper (in M0 `wal.aln`) supports explicit operator-approved prefix truncation on damaged logs.

### 4.3 Durability Tiers & Target Support Matrix

- **Tier 0 (`:memory`)**
  - **Sync Boundary:** None (in-memory MVCC)
  - **Crash Guarantee:** Volatile
  - **Target Availability:** All targets (Linux x64/A64, iOS, macOS, Android, Win64, Wasm32); **Prototype**
- **Tier 1 (`:wal-buffered`)**
  - **Sync Boundary:** `append-file` WAL + atomic manifest `sys-rename` (no kernel `fdatasync` / `dir-fsync`; post-torn-tail rollover `E -> E+1`)
  - **Crash Guarantee:** **Process-crash safe** (OS page cache preserves written frames after app crash); **NOT power-loss safe**
  - **Target Availability:** Linux x64/A64, macOS, iOS, Android (stock & ACR dirty-I/O); **Prototype**
- **Tier 2 (`:wal-sync`)**
  - **Sync Boundary:** Kernel `fd-pwrite-u8` + `fd-fallocate-keep-size` + `fd-fdatasync` + `fd-fsync-dir` + `fd-ftruncate` + `fd-flock` + SSE4.2 HW `crc32c` + persistent mapped `io_uring` rings (`uring-open`/`uring-ring-*`)
  - **Crash Guarantee:** **Full power-loss & crash safe** (only acknowledges commit after WAL range synced; `5,847.19 ms` single-txn `aliendb_t2_sync` vs RocksDB `4,830.12` / LevelDB `5,126.21 ms` on shared btrfs where 2,000 individual `fdatasync`s dominate ~99% of wall time at ~2.4-2.9 ms/call, `101.72 ms` for 50-txn group commit `gc50` in `results.json`, and `5,242.6` vs LevelDB `5,729.8 ms` = `1.09x` for dedicated `db.wal_fast` `FastSync` in `results_wal_w11.json`)
  - **Target Availability:** **Implemented**: Linux x86-64 & AArch64 (`io_uring` + `pwrite64` fallback), Apple PAL (`-ENOSYS` Tier 1 fallback), Android 15 AArch64 (`4.09 ms` `fdatasync`)

**Implemented Shared Runtime Builtins (`src/air/rt/xa_air_rt_w1_fd.aln`, `src/air/rt/xa_air_rt_w1_uring.aln`, `src/xa_air_rt_w1_data*.aln`)**:
- **15 fd syscalls**: `fd-open` (`O_CLOEXEC`), `fd-close`, `fd-size`, `fd-pread`, `fd-pwrite`, `fd-write-append`, `fd-pread-u8`, `fd-pwrite-u8`, `fd-pwrite-u8-slice`, `fd-fdatasync`, `fd-ftruncate`, `fd-fallocate`, `fd-fallocate-keep-size`, `fd-fsync-dir`, `fd-flock` (with descriptor range checks `0..2^31-1`).
- **2 pure HW CRC32C builtins**: `crc32c-u8-vec` and `crc32c-str` (`--caps none`, SSE4.2 `crc32q`/`crc32b` `17 ns`/128 B + Slicing-by-4 AArch64/Wasm fallback).
- **7 read-only `mmap` handles**: `fd-mmap-ro` (256-slot spinlock-protected `rt_mmap_tab` with monotonic generation handles, `S_IFREG` + `fstat` EOF guard), `fd-munmap`, `fd-mmap-len`, `fd-mmap-read-{u8,i64,i64-vec,f64-vec}`.
- **7 `io_uring` batch & persistent ring handles**: `uring-probe`, `uring-batch-pwrite-sync`, `uring-batch-pread-u8`, plus 64-slot `rt_uring_tab` (`uring-open`, `uring-close`, `uring-ring-pwrite-sync`, `uring-ring-pread-u8`).
- **8 pure SIMD vector & beam builtins**: `f32-vec-dot-{batch,rows,at}`, `f64-beam-{reset,merge,pop,sort}`, `f32-beam-step`, `f32-vec-rng-select` powering `lib/db/vector.aln` (HNSW/IVF-SQ8/Flat beating C++ `hnswlib` v0.8.0 and 38x-46x DuckDB).

### 4.4 Variable-Schema Larger-than-RAM Tables (`pager_schema.aln`, Wave 10)
`db.pager` stores fixed 8-byte keys and values in 4 KiB `APG1` pages; `db.pager_schema` (`!fs !fs-ro !try`, 1,472 LOC) layers typed, variable-width rows and secondary indexes on top without a second WAL:
- **Files per table directory**: `pager.db` / `pager.wal` (one pager B+Tree holding the primary index and every secondary index, so all of them commit atomically through one WAL), `heap.dat` (the row heap) and `schema.aps` (columns and indexes, written atomically).
- **Heap**: append-only 4 KiB pages of `[u32 len][u32 CRC32C][i64 pk][row bytes]` records; a record never straddles a page boundary unless it is larger than a page (the gap is zero padding, so the heap tail is always the file size). Row bytes are a `u16` value count followed by tagged values (`0` null, `1` `i64`, `2` `f64`, `3` `str`, `4` false, `5` true, `6` `jsonb`).
- **Keys**: primary entries map `pk` (`0 <= pk < 2^31`) to `loc = heap_offset * 2^16 + record_length`; secondary slot `s` (1..7) entries map `s * 2^57 + prefix * 2^31 + pk` to the same `loc`, where `prefix` is a 26-bit order-preserving prefix of the column value (exact for `i64` in `[-2^25, 2^25)` and for `bool`).
- **Lookup soundness**: every secondary candidate is re-checked: its `loc` must still be the pk's current `loc` (so entries left by an overwrite or delete never match), and an inexact prefix bucket compares the stored value itself. This re-check is why RocksDB led 10M-row secondary lookups in Wave 10; Wave 11 covering indexes skip it (§6.1).
- **Crash ordering**: heap writes always reach the OS before the WAL, and in sync mode the heap is `fdatasync`ed before every WAL write, also when a full pool or WAL buffer makes the pager write records ahead of the commit (register `pager-ix-dep`: the module names the file that is behind, the pager syncs it before records or pages can be durable, also at a checkpoint in no-WAL mode); every update orders its steps (new index entries, then the pk entry, then removal of old entries) so any durable WAL prefix, including one an eviction wrote early, leaves index and rows in agreement (an index entry too many fails the `loc` check). `pschema-close` and reopen recovers the last `pschema-commit`; after a kill or a power failure the next open can also have a part of the transaction that was open, and without sync mode a power failure can lose older rows ([known problem](../../db.md#known-problem-older-rows-without-sync-mode-and-parts-of-an-open-transaction-dbpager_schema)); an `ENOSYS` append falls back like the rest of the storage layer.
- **Pager floors it relies on**: key-sorted `pager-update-batch` (one leaf locate per run from a cached parent, last write wins) and cascading redistribution through one or two full neighbours before a split (random-insert fill about 89% to 93%, 1M rows 4,524 to 4,297 pages). Lean section 23 models the `APG1` leaf packing, the redistribution invariants and the heap + index update coherence.
- **Covering indexes and mmap mode (Wave 11-2)**: `pschema-add-covering-index` keeps an index exact under every put, batch (overwrites and repeated pks) and delete, so queries skip the per-candidate primary lookup; crash safety comes from a dirty marker (pager key `-1`) staged before the first change after each commit and reset at every commit point, and an open that recovers it set rebuilds the covering slots. `pschema-open-mmap` reads through `db.pager_mmap` (resident frames first, then a CRC32C-swept read-only mapping of `pager.db`, plus a `heap.dat` mapping), falling back to the pool where `fd-mmap-ro` fails. At 10M rows the 16 MiB pool sweeps RocksDB 5/5 (index equality `305.6` vs `457.1 ms`, range `46.0` vs `131.4 ms`) and mmap mode beats LMDB on index and scan reads ([User Guide, Larger-Than-RAM Pager](../../internals/db-internals.md#larger-than-ram-pager--online-vacuum-vs-rocksdb-lmdb--sqlite3)).

### 4.5 3-Tier `WalWriter` Durability Contract (`wal.aln`, Wave 11)
`wal.aln` keeps its pure codec and replay FSM and adds a positional `WalWriter` (with the `WalDb` handle built on it) whose `WalSyncMode` states exactly what an acknowledgement means:
- **`WalSyncUnbuffered`**: one positional `pwrite` per commit; survives `SIGKILL`, not power loss (the LevelDB 1.23 `sync=false` contract).
- **`WalSyncBuffered`** (opt-in): a 32 KiB userspace buffer flushed when full, on a `sync=true` override, on flush, checkpoint and close; up to 32 KiB of acknowledged commits may be lost on `SIGKILL`.
- **`WalSyncAlways`**: `pwrite` + `fdatasync` per commit; power-loss durable (the LevelDB 1.23 `sync=true` contract).
- **Fencing**: every operation returns `WalWriteOk` or `WalWriteErr` carrying a fenced writer; generation-tagged tokens stop a stale handle from writing after a fence, and a failed checkpoint fences the handle so neither a retry nor close can write past it. Token fencing and the O(N) bulk `OrdTree` ingest of `store.aln` are modeled in `AlienDbSafety.lean` section 25; `tests/db/storage/w11_wal_buf_test.aln` covers every tier.

### 4.6 Current `--acr` Compiler Constraints (Honest Boundary)
Today `--acr` fails closed on CLI `--caps <restrictive>`, `--check-contracts`, and in-process `xa-jit-sandbox` (`docs/acr.md`).
- **Prototype**: All pure `lib/db/*.aln` core modules and user `(deftxn ...)` modules are verified in CI/tests with `--caps none --strict-types --verify-native --verify`. The `--acr` binary imports the exact same verified pure modules (and Alien's compiler still checks per-function effect purity inside `--acr`). Dynamic queries run as data-defined AQL plans (`aq/aql-run`).
- **Phase 1**: Lift CLI `--check-contracts` and per-module `--caps` enforcement under `--acr`, and add bounded out-of-process / worker JIT compilation for dynamic AQL plans if needed.


### 4.7 Opt-In Fast KV WAL, Inline Leaves & Gap Leaves (Wave 12)
- **`wal_fast.aln` (337 LOC, core, opt-in to use)**: an `ADBW/KV v1` log separate from the relational WAL: a 24-byte header (magic, base LSN, checkpoint count, CRC32C) and fixed 48-byte records (magic, LSN, PK, three signed 61-bit values, CRC32C) at `24 + 48 * n`. One owner threads an affine `!u8-vec` (frame scratch plus a dense key index) through every put, so a commit does no hashing, allocation or schema check. `FastUnbuffered` (positional write before ack), `FastSync` (plus `fdatasync`) and opt-in `FastBuffered` (up to 32 KiB in userspace) state the guarantee. A final record of at most 48 bytes that fails its CRC is a torn tail; any other corruption fails closed; uncertain I/O fences every alias; generation-tagged one-shot tokens defeat fd reuse; checkpoints use temp file, `rename` and directory `fsync`. Modeled in Lean section 29.
- **Inline tables (`pager_inline.aln`, 255 LOC)**: rows whose compact encoding is at most 64 bytes live in the primary B+Tree (pk owns pager keys `pk * 32 .. pk * 32 + 31`, slot 31 the head word); larger rows overflow to `heap.dat`. Updates write new data words into slots disjoint from the old row before the head, so any crash prefix keeps a whole row, and index entries of inline tables are kept exact (dirty-marker rebuild at open).
- **Gap leaves (`pager_gap.aln`, 446 LOC after Wave 13)**: the in-page layout of `pager.aln` plus a frame-local leaf gap at the insert cursor, encoded in the leaf's otherwise unused header word `w5` while in the pool. The gap is closed before any image, eviction, scan, batch, delete, split, sibling shift or layered reader sees the leaf. Sorted batches skip the radix sort, appends past a leaf's last key are WAL-logged as one bulk record, and sequential appends split without moving entries.
- **`pager_schema_jsonb.aln` (53 LOC, opt-in)**: the core `pager_schema` stores `jsonb` values as raw `DbBytes`; AJNB validation lives here so tables without JSON do not link `db.jsonb`.

### 4.8 Pager Write Buffer, Streaming Sorted Runs & No-WAL Bulk Ingest (Wave 13)
- **`pager-open-wb`**: single-row puts and batches become blind writes, each WAL-logged at once as a logical record (`sput`), so commit durability is unchanged. The buffer borrows the page words of the last frames of the same pool (at most an eighth), so the pager state never grows. A full buffer, and any buffer before a scan, delete, update batch, checkpoint or close, is applied through the sorted batch path; `pager-get` and `pager-mmap-get` answer buffered keys, and recovery re-applies the logged puts after the last flush marker (`sflush`). A buffer that held mostly existing keys sends the next buffer-full of puts straight to the tree.
- **Streaming sorted runs**: ascending runs past a leaf's last key are copied into the leaf tail as one bulk record, append splits log only the old leaf's sibling link (`rsib`), and the new keys of a merged run are one multi-insert record (`mins`).
- **`pager-nowal` / `pschema-nowal`**: opt-in bulk ingest that writes no WAL and is durable at checkpoints. CLOCK never writes back a page that predates the last checkpoint, and each checkpoint first syncs the newer pages, then commits the older dirty pages, the tree shape and the row count as one WAL block, so a crash in the middle replays the whole checkpoint. Pools below 512 frames refuse the mode.
- The page-id directory, key searches, buffer layout and image / `fsync` helpers moved to `pager_gap` / `pager_wb`, keeping `pager.aln` at `1,996` LOC (`1,974` after Wave 14 moved the bulk-node helpers to `pager_gap` and the meta record bounds to `pager_wb`). Modeled in Lean section 34; covered by `tests/db/storage/w13_pager_ceilings_test.aln` and 600 Cycle 9 trials.

### 4.9 Portable Wasm WAL (`embed_wasm_wal.aln`, Wave 13, opt-in)
- **Format**: `ADBW` v2 / v3, little-endian and distinct from the `wal.aln` v1 and `wal_fast` formats: a 36-byte header (magic, version, caller schema id, generation, base LSN, base length, header CRC32C), a mandatory CRC-checked base with every row, then one frame per commit (length, opcode, LSN, header CRC32C, payload, whole-frame CRC32C) with consecutive LSNs. Frames are identical in v2 and v3; only the base differs: v2 stores one atomic batch, v3 stores a table count and one section per nonempty table (id, schema version, codec, row count, payload length), where codec 1 packs the PK and every schema-order signed `i61` value in 8-byte lanes and codec 0 keeps length-prefixed canonical rows, all in ascending PK order.
- **Contract**: the codec is pure (no I/O, host imports or retained roots) and builds native or as `wasm32 --lib`. `wasm-wal-replay` drops only a truncated final append; any complete corrupt frame is an error. The host serializes writers, truncates a recovered tail durably before appending, acknowledges a commit only after its bytes are durable, and publishes a checkpoint generation atomically before deleting the old one. Modeled in Lean section 35; covered by `tests/db/storage/w13_wasm_wal_test.aln`, the Node / Bun `wasm32` fixture and 600 Cycle 9 trials.
- **Wave 14 persistence and release builds**: persisting a 100-row commit appends a `6,228 B` delta instead of exporting a `278,528 B` SQLite image (`6.22x` faster on Node, `5.36x` on Bun than `sql.js`), while a cold reload of 1,000 commits was `61x`-`70x` slower than opening a SQLite image. The Wave 14 `wasm_release.aln` build step stripped the debug custom sections (Lean section 40 models the strip as never growing a module and keeping every other section verbatim); Wave 15 replaced it with the compiler's native `--wasm-strip`, which omits the only custom section the compiler emits (`name`).
- **Wave 15 `ADBW v3` binary snapshots**: `wasm-wal-checkpoint` writes v3 bases (empty snapshots keep the 4-byte v2 base) and replay bulk-loads each table from its sorted rows, rebuilding indexes in one pass; malformed v3 table spans are rejected. The new export `wasm-wal-encode-header-version` rebuilds a v2 or v3 header for hosts that store headers separately, so they must keep the version with the sealed base size, LSN and generation. Upgrade every recovery reader before publishing a nonempty v3 checkpoint: a v2-only reader cannot open one. Many tiny tables can make a v3 base larger than v2 under the same 16 MiB budget. Measured on the same host before and after (`results_wasm_wal_w14.json` `wave_15_2`, nine samples, 16 MiB nursery): checkpoint-only cold reload `97.85` to `11.24 ms` on Node (**8.71x**) and `121.13` to `9.18 ms` on Bun (**13.20x**), full reload + query + torn-tail repair `116.24` to `24.28 ms` (**4.79x**) and `129.27` to `25.35 ms` (**5.10x**), checkpoint encode + copy `20.92` to `6.96 ms` (**3.00x**) and `24.64` to `8.92 ms` (**2.76x**), with the checkpoint shrinking from `682,044` to `440,064 B`. The 100-row commit still writes `6,228 B` vs `278,528 B` (`44.7x` less) and is `3.93x` (Node) / `4.00x` (Bun) faster than `sql.js` `db.export()`.

### 4.10 Online Vacuum (`pager_vacuum.aln`, Wave 14, opt-in)
- **Why**: `db.pager` never frees a page, so deletes leave sparse leaves, pages cut off by a bulk load stay allocated and `pager.db` keeps the size of its largest past. The vacuum is opt-in (443 LOC, imported by no core module).
- **Measure**: `pager-vacuum-stats` checkpoints (applying any write buffer) and walks the on-disk tree: live keys, file bytes and pages, reachable tree pages, unreachable pages, free leaf slots, the page count a compaction would leave and the reclaimable share.
- **Compact**: `pager-vacuum` checkpoints, streams every live entry along the leaf chain into the sibling `pager.db.vac` as a freshly bulk-built tree (95% full leaves, internal levels, both meta slots, pages `2 .. n-1` contiguous), `fdatasync`s it, requires an empty WAL, renames it over `pager.db`, `fsync`s the directory and reopens with the same pool, sync flag, write buffer and mapping, holding the original `flock` until the rename. `pschema-vacuum` does the same for a `pager_schema` table: the primary rows and all secondary (covering) indexes share `pager.db`, and `heap.dat` is append-only, so its record locations stay valid.
- **Crash and error contract**: the original `pager.db` is never written before the rename. Any failure before it (including an `EIO` from `sys-rename`, whose return value is checked since `81351b72`) deletes the sibling and hands back the open, untouched original; a crash before it leaves at most a stale sibling that nothing reads and the next vacuum replaces; after it, the compact file is durable beside an empty WAL. Lean section 39 proves the pre-rename preservation, the empty-WAL precondition, live-key conservation without resurrection and a dead-page-free result; `tests/db/storage/w14_pager_vacuum_test.aln` runs 20 `strace` crash children and Swarm 1 of the Cycle 10 swarm injects real `fdatasync`, `pwrite64` and `renameat` faults.
- **Effect**: a 50,000-row inline table with 80% deleted shrinks from `2,478,080` to `528,384 B` (`78.7%`, `4.69x`) with full row, index and scan parity.
---

## 5. Formal Verification & Deterministic Simulation Matrix

- **User `(deftxn)` / `(deftable)` row & scalar invariants**
  - **Verification Method:** **Mechanically extracted** (`--verify-native` & Lean 4 `--verify`, `0 sorry`)
  - **Scope & Abstraction Boundary:** Extracted directly from macro-expanded pure Alien functions (scalar/row refinements like `balance >= 0`, bounds, checked transfer conservation). Whole-table quantified invariants over maps are NOT claimed for automatic extraction.
- **WAL Crash-Recovery Atomicity** (`AlienDbSafety.lean`)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`, sealed `--verify-acr-file` gate)
  - **Scope & Abstraction Boundary:** Abstract frame-list transition system parameterized on an opaque integrity predicate `ValidFrame`. Proves exact recovery of last complete `TXN_COMMIT` prefix under arbitrary tail truncation and non-interleaved FSM transitions; includes non-vacuity witnesses. Byte-level LE framing, `header_crc32c`, and corrupted-length rejection are bridged via conformance tests and `ChaosDisk` fuzzing.
- **MVCC Snapshot Isolation & True SSI** (`AlienDbSafety.lean`)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`, 0 custom axioms, Lean 4.36.0: 356 sealed public theorems with `#print axioms` audits plus 154 private helper lemmas in `AlienDbSafety.lean`; 434 public proofs with the 68 extracted-code theorems of `AlienDbExtractedProof.lean` across 11 shipped modules and the 10 `--verify` contracts)
  - **Scope & Abstraction Boundary:** Models `DbSnap` as abstract `Nat -> Option Row` (explicit assumption: Alien's 32-way HAMT implements finite-map semantics; tested by differential property checks). Proves snapshot immutability, monotonic reads (`tx_id <= snap_v`), First-Committer-Wins write-write conflict soundness for SI, and (landed in M4) 18 Cahill et al. True SSI theorems covering rw-antidependency pivot aborts, write-skew prevention, read-only optimization, phantom-range locks, and sticky-GC safety.
- **Secondary Index Coherence** (`AlienDbSafety.lean`)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`)
  - **Scope & Abstraction Boundary:** Proves `(k, pk) ∈ idx ⇔ table[pk] = Some r ∧ key(r) = k` across insert, update, delete, and atomic root commit. All prototype authoritative indexes commit synchronously in `DbSnap`.
- **Relational Rewrite Soundness** (`AlienDbSafety.lean`)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`)
  - **Scope & Abstraction Boundary:** Proves `Filter p1 (Filter p2 r) = Filter (p1 ∧ p2) r`, `Filter` commutation (for pure total predicates), and `IndexSeek` equivalence under index coherence over finite sets/lists (explicitly scoped to pure total predicates without `ORDER BY`/`LIMIT`/float NaN).
- **Raft & CRDT Protocols**
  - **Verification Method:** **Existing Lean 4 proofs** (`RaftSafety.lean`, `CrdtSec.lean`, `0 sorry`)
  - **Scope & Abstraction Boundary:** Existing repo proofs covering Raft Figure 8 / log matching / snapshots and CRDT SEC. Database-level apply-index persistence, dedup snapshot state, and ReadIndex wait-for-apply are tested in `tests/db/`.
- **AlienGraph Safety** (`AlienDbSafety.lean`)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`)
  - **Scope & Abstraction Boundary:** Proves exact `edge_count` cardinality on add, overwrite, and delete, atomic same-shard bidirectional inverse symmetry for both distinct and self-inverse types, and post-invalidation read-through freshness (with versioned refill fencing).
- **Wave 9 Joins, Distributed SSI & Range Merges** (`AlienDbSafety.lean`)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`)
  - **Scope & Abstraction Boundary:** Broadcast left join equals the global left join and pads unmatched rows with exact `NULL`s; distributed SSI lifts local rw-antidependencies to the global graph, aborts cross-shard pivots, makes cross-shard write skew impossible and never aborts transactions on disjoint shards (and shows a local-only check is insufficient); live range merges conserve every key.
- **Wave 10 AlienQL, Group-Commit & Pager Proofs** (`AlienDbSafety.lean` sections 16-23)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`)
  - **Scope & Abstraction Boundary:** Distributed scatter-gather top-k merge equivalence; co-located and broadcast join equivalence; distributed cross-shard SSI certifier safety; elastic shard merge and auto-rebalance linearizability; `cidx` order-preserving, injective, NUL-free key encoding with IEEE-754 sign-flip float order; `aql` hash / sort-merge / nested-loop join equivalence, filter and projection laws, `colSumGe` pushdown and aggregate shard homomorphism, materialized-view staleness and refresh idempotence; `ADBW` v1 group-commit framing, all-or-nothing group durability, torn-tail prefix recovery and transfer conservation; `APG1` leaf packing, cascading redistribution and `pager_schema` heap + index update coherence.
- **Wave 11 Pipeline, WAL, Distributed, Optimizer & Branching Proofs** (`AlienDbSafety.lean` sections 24-28, 40 theorems)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`)
  - **Scope & Abstraction Boundary:** Coalesced `ALNR` v1 group commit and `OP_PIPELINE` fencing (8); generation-tagged `WalWriter` token fencing and O(N) bulk `OrdTree` ingest (8); multi-process distributed `ALNR` 2PC recovery and quorum safety (8); cost-based `aql_opt` plan equivalence (7); O(1) CoW branching, 3-way merge and reactive stream delta soundness (9). Wave 11 totals: **212** sealed public theorems (86 private lemmas) + **10** `--verify` = **222** public proofs.
- **Wave 12 Fast WAL, GIN, Distributed, Agent Memory, HTAP & Import-Gate Proofs** (`AlienDbSafety.lean` sections 29-33, 44 theorems)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`, 0 custom axioms, Lean 4.36.0)
  - **Scope & Abstraction Boundary:** `wal_fast` positional framing, durable-before-visible `FastSync`, I/O fencing, one-shot token retirement, torn-tail truncation vs fail-closed corruption and atomic checkpoint (9, plus 5 private lemmas); `jsonb_gin` posting monotonicity, zero false negatives and positives, exact containment, snapshot isolation on put / delete and covering-tuple injectivity up to numeric canonicalization (9, plus 15); distributed pipelined group commit, `COMMIT_LA` fencing, paged copy conservation, `INSTALL` promotion and exact-once TLS close (9); `ai_memory` scope isolation, decay monotonicity, strict ranking order and episode fork / merge, plus `dw_live_bridge` partition cover and `COUNT` / `SUM` parity (9, plus 1); closed-allowlist import closure, heavy-module unreachability, `acr_net` isolation and affine Wasm staging bounds and atomicity (8). Wave 12 totals: **256** sealed public theorems (107 private lemmas, 363 total) + **10** `--verify` = **266** public proofs.
- **Wave 13 Pager, Wasm WAL, Membership, Distributed AQL & HTAP Delta Proofs** (`AlienDbSafety.lean` sections 34-38, 50 theorems)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`, 0 custom axioms, Lean 4.36.0)
  - **Scope & Abstraction Boundary:** §34 pager write buffer, no-WAL crash barrier, mmap error fencing and the 16 MiB pool budget (10, plus 1 private lemma); §35 portable Wasm WAL codec and the accounts fast-path fallback (10, plus 1); §36 async `direct-items` fast-path guard, rolling membership and snapshot-chunk rejoin (10, plus 2); §37 distributed AQL scatter-gather pushdown merge soundness (10, plus 7); §38 live Zero-ETL HTAP delta table (10, plus 1). Totals: **306** sealed public theorems (119 private lemmas, 425 total) + **10** `--verify` = **316** public proofs.
- **Wave 14 Vacuum, Wasm Release, Distributed Joins, Change Streams, Multi-Shard HTAP & `ADBE` Proofs** (`AlienDbSafety.lean` sections 39-43, 50 theorems)
  - **Verification Method:** **Hand-modeled Lean 4** (`0 sorry`, 0 custom axioms, Lean 4.36.0)
  - **Scope & Abstraction Boundary:** See the section breakdown below. Totals: **356** sealed public theorems (154 private lemmas, 510 total) + **10** `--verify` = **366** public proofs; every public theorem has a `#print axioms` audit and depends only on `propext`, `Quot.sound` and `Classical.choice`.
- **Extracted-Code Proofs** (`AlienDbExtractedProof.lean` over `AlienDbExtracted.lean`)
  - **Verification Method:** **Mechanically extracted + Lean 4** (`alien-lean` extraction, `0 sorry`, Init-only, 0 custom axioms, Lean 4.36.0)
  - **Scope & Abstraction Boundary:** **68** sealed public theorems (48 private lemmas, 116 total), each with a `#print axioms` audit, stated directly over `alien-lean` output of 11 shipped `lib/db/*.aln` modules rather than a hand-written model: `backup_enc` `ADBE` v1 u32, suite, chunk-count and tag-overhead fixnum bounds; `embed_wasm_wal` `ADBW` v2/v3 frame u32, frame-length, opcode and overflow bounds; `types` u60 / i61 range predicates and size caps; `pager_wb` `APG1` `fixp` parity and `layout_word` injectivity; `pager_vacuum` error-code positivity and distinctness; `dw_dist_htap` `ShardRange` ownership and disjointness; `embed_reactive_core` PAL buffer offset disjointness, int64 guard and 128-bit sum; `embed_wasm_accounts` staging row-count cap and linear-memory byte bounds; `acr_dist_alnr` interval routing, reroute safety and `move-ranges`; `sql_render` SQL identifier whitelist; and `pager_inline` entry/word bounds. `run_verify.aln --check-crypto-extraction AlienDbExtracted` re-extracts the modules and fails on any drift from the checked-in `AlienDbExtracted.lean`; `make verify-db` runs it before both proof files. AlienDB totals: **424** sealed Lean theorems (356 model + 68 extracted-code) + **10** `--verify` = **434** public proofs.
- **Wave 14 Cycle 10 Property, Differential & Chaos Swarm**
  - **Verification Method:** **Property, differential & live chaos testing** (`tests/db/w14_chaos_c10_test.aln`)
  - **Scope & Abstraction Boundary:** **3,500/3,500 trials, 0 failures, `lingering=0`**: 700 `pager_vacuum` / inline-codec trials with real `strace` `fdatasync` `EIO`, `pwrite64` `ENOSPC`, `renameat` `EIO` and `renameat` `SIGKILL` injection; 700 native `--wasm-strip` / ordered-lane / `embed_wasm_wal` trials including 200 real `wasm32 --lib` runs under Node; 700 4- and 8-shard `dw_dist_htap` and `backup_enc` Suite 1 / Suite 2 trials; 700 live 4-shard TCP / mTLS join and `SIDX` trials; 700 live 4 x 3 replicated change-stream trials with leader failover and leaderless-window rediscovery.
- **Wave 13 Cycle 9 Property, Differential & Chaos Swarm**
  - **Verification Method:** **Property, differential & live chaos testing** (`tests/db/w13_chaos_c9_test.aln`)
  - **Scope & Abstraction Boundary:** **3,000/3,000 trials, 0 failures, `lingering=0`**: 600 pager trials (450 `pager-open-wb`, 100 `pager-nowal` with `fdatasync` checkpoints, 50 `pager-mmap-get` error fences), 600 `embed_wasm_wal` trials (400 native, 200 real `wasm32 --lib` under Node), 600 `dw_htap_delta` trials against a full-rebuild oracle (micro-batches, compaction, stale-LSN fences, ADBW WAL replay), 600 live 4-shard TCP / mTLS distributed AQL trials with `ROLE` / `PUT` fencing, and 600 live `rf = 3` rolling-membership trials (`REMOVE_REPLICA`, `ADD_REPLICA`, `OP_SNAP_CHUNK` rejoin, `kill -9`, promotion).
- **Wave 12 Cycle 8 Property, Differential & Chaos Swarm**
  - **Verification Method:** **Property, differential & live chaos testing** (`tests/db/w12_chaos_c8_test.aln`)
  - **Scope & Abstraction Boundary:** **2,500/2,500 trials, 0 failures**: 500 `wal_fast` (modes, checkpoints, torn tails, token fencing, reopen), 600 `jsonb_gin` against a `jsonb-contains?` oracle plus covering-tuple equality, 500 `ai_memory` against a brute-force oracle (recall, isolation, decay, episodes, time travel), 500 `dw_live_bridge` micro-batches against a full `dw-db-ingest-snap` rebuild, and 400 live multi-process `acr_dist_alnr` trials (2PC, reaper, paged split / merge, keep-alive mTLS pool with FD stability) plus `embed_lite_wasm` / `embed_wasm` staging atomicity.
- **Wave 11 Cycle 7 Property, Differential & Chaos Swarm**
  - **Verification Method:** **Property, differential & live chaos testing** (`tests/db/w11_chaos_c7_test.aln`)
  - **Scope & Abstraction Boundary:** **1,800/1,800 trials, 0 failures**: 500 `aql_opt` plans vs a brute-force scan oracle, 400 branching / time-travel / diff / 3-way merge trials, 400 bulk `OrdTree` ingest trials, 400 3-tier `WalWriter` fencing, checkpoint and torn-tail trials, and 100 live `acr_dist_alnr` trials on a 2-shard x 3-replica, 6-process loopback TCP cluster.
- **Wave 10 Cycle 6 AQL Property & Chaos Swarm**
  - **Verification Method:** **Property, differential & chaos fuzzing** (`tests/db/w10_aql_chaos_c6_test.aln`)
  - **Scope & Abstraction Boundary:** **1,300/1,300 trials, 0 failures**: 500 `cidx` ordering / NUL-freedom / `-0.0 == +0.0` / prefix and range trials, 500 `aql` differential trials (hash == sort-merge == nested-loop joins, aggregates, windows, materialized views), 300 adversarial pager / WAL / JSONB / FTS / HNSW inputs.
- **AlienQL Suites & Chaos (Waves 9-10)**
  - **Verification Method:** **Differential & metamorphic testing** (`tests/db/aql_engine_w10_test.aln`, `tests/db/w9_chaos_suite_test.aln`)
  - **Scope & Abstraction Boundary:** Hash vs sort-merge join multiset equality, SIMD vs scalar vs index aggregate parity, Cahill SSI anomaly schedules (write skew, committed pivot, write-write), **600/600** corruption and torn-frame cases and **500/500** SSI chaos schedules.
- **Disk / Power-Loss / Partition Faults**
  - **Verification Method:** **Deterministic Simulation** (`acr_chaos` + `ChaosDisk` + `ALIEN_ACR_SIM_SEED`)
  - **Scope & Abstraction Boundary:** Models separate volatile write buffer, synced file bytes, and synced directory metadata (`rename` reordering on unsynced dir, short writes, mid-write `EIO`/`ENOSPC`, corrupted `payload_len` followed by valid commits, byte & 512B/4KiB sector-torn tails, bit flips, epoch-rollover crash cuts, Raft partitions) with deterministic replay and `chaos-shrink`.

**Wave 14 Lean sections (`AlienDbSafety.lean`, counted from the file):**

- **§39:** Online vacuum and staged-block / mins-replay `EIO` safety (`pager_vacuum`, `pager_wb`, `pager`): `10` public, `2` private
- **§40:** Wasm release stripping (native `--wasm-strip`, formerly `wasm_release`) and the zero-allocation ordered-lane fast path (`embed_wasm_accounts`, `store`): `10` public, `13` private
- **§41:** Distributed joins, `SIDX` and 2PC `COMMIT` coalescing (`acr_dist_aql_join`, `acr_dist_aql_push`, `acr_dist_alnr_node`): `10` public, `10` private
- **§42:** Multi-shard change streams and leaderless-window rediscovery (`acr_dist_stream`, `acr_dist_alnr_node`): `10` public, `0` private
- **§43:** Multi-shard HTAP vector watermarks and `ADBE` v1 AEAD / GCM-SIV (`dw_dist_htap`, `backup_enc`): `10` public, `10` private
- **§1-§38:** Waves 1-13 (no theorems in sections 14 and 15): `306` public, `119` private
- **Total (41 sections):** **`356`** public, **`154`** private

---

## 6. Benchmarking Methodology & Honest Comparison Rules

All benchmarks run on quiet hardware with alternating arm order, explicit warmup, verified output checksums, p50/p99 latency, throughput, peak RSS, and bytes written. Speedup goals are **hypotheses to be measured**, never pre-claimed:

- **W1: Point PK Lookup (100k ops)**
  - **Baseline Arms (C `-O3`):** SQLite3 3.46.1 (`:memory:` & warm-cache WAL, prepared stmt), LMDB
  - **AlienDB Arms:** AlienDB compiled PK HAMT lookup (embedded)
  - **Matched Conditions:** Warm cache, identical 100k keys & checksums
- **W2: Secondary Index Lookup (50k ops)**
  - **Baseline Arms (C `-O3`):** SQLite3 3.46.1 (`:memory:` & warm WAL, indexed prepared stmt)
  - **AlienDB Arms:** AlienDB compiled hash/ordered index lookup
  - **Matched Conditions:** Identical cardinality & result counts
- **W3: Range Scan & Numeric Aggregation (100k rows)**
  - **Baseline Arms (C `-O3`):** SQLite3 3.46.1 (`:memory:` & warm WAL); notes columnar vs row format clearly
  - **AlienDB Arms:** AlienDB row scan AND AlienDB `ColSegment` SIMD scan (**reporting both warm-segment and build+scan cost**)
  - **Matched Conditions:** Identical predicates, deterministic sums
- **W4: Transactional Writes + WAL (10k txns, single & batched)**
  - **Baseline Arms (C `-O3`):** SQLite3 3.46.1 (`:memory:`, WAL `synchronous=OFF`, WAL `synchronous=NORMAL`)
  - **AlienDB Arms:** AlienDB Tier 0 (`:memory`) & Tier 1 (`:wal-buffered`), **including index + optional segment maintenance**
  - **Matched Conditions:** Exact matched sync boundary disclosed per row
- **W5: Concurrent Sharded OLTP (8 shards x actors)**
  - **Baseline Arms (C `-O3`):** 1-file SQLite3 AND **8-file partitioned SQLite3 / LMDB**
  - **AlienDB Arms:** 8-shard ACR actors (`bench_aliendb_acr.aln`)
  - **Matched Conditions:** Same total keyspace & op mix; compares both single-instance and partitioned baselines
- **W6: Query-Dispatch Microbenchmark (Native vs AQL pipeline)**
  - **Baseline Arms (C `-O3`):** AlienDB `aql.aln` typed filter + checked `SUM` pipeline
  - **AlienDB Arms:** AlienDB `defquery` compiled native column loop
  - **Matched Conditions:** Quantifies typed-plan dispatch and row-vector overhead on the same engine
- **W7: AlienGraph (Objects, `edge_range`, `edge_count`, 2-Hop, Inverses)**
  - **Baseline Arms (C `-O3`):** C `-O3` SQLite3 AlienGraph relational schema (`graph_objects` + `graph_edges` indexed on `(id1, atype, time DESC, id2 DESC)`)
  - **AlienDB Arms:** AlienDB `graph.aln` native graph store
  - **Matched Conditions:** Identical 50k nodes, 250k bidirectional edges, exact result checksums

### 6.1 Verified Results (Summary)

<blockquote>

**`OLTP, WAL & DISTRIBUTED`**

- **Durable OLTP:** `14,323 TPS` durable TPCB with `fsync` (`1.6x-1.7x` PostgreSQL 17.2 across all `8` configs)
- **Distributed `ALNR`:** `262.9k` 8-shard async ops/s and `6,330` `fsync` 2PC transfers/s (`4,604` on 2x3 quorum, quiet-window `wave_14_3`; post-hardening `maturation_m3` verified `9/9` at `215.8k` on a busy host)
- **10M bulk ingest:** `1.62x` faster than LMDB (no-WAL `mmap`, `2,791.6` vs `4,526.1 ms`) and `2.80x` faster than RocksDB (WAL-logged pool, `5,196.8` vs `14,568.8 ms`)
- **Live Zero-ETL HTAP:** `202.8x` faster incremental delta apply vs stock rebuild (`331 us` apply, `1.46 ms` E2E; `1.10 ms` 4-shard 50k)

</blockquote>

<blockquote>

**`EMBEDDED, EDGE WASM & SIZE`**

- **Embedded reads & analytics:** `2.9x-9.1x` faster `500k` PK lookups (`55.01 ms`) and `5.8x-57.8x` faster `1M` columnar aggs (`1.38 ms`)
- **Compact footprints:** `32.6 KiB` gz `embed_lite_wasm` (`33,387 B` gz / `84,732 B` raw, `10.08x` smaller than `sql.js`; `82.3 KiB` full multimodal) and `177.5 KiB` gz arm64 Darwin (`181.5 KiB` AArch64 Linux) C-ABI
- **Edge Wasm queries & WAL:** Bun `5/5` `#1` (`16m` `1.31x` full / `1.61x` lite, `2.04x` staged; `4m` `1.14x`/`1.70x`), Node `16m` lite `1.21x` & staged `1.39x` `#1`; `ADBW` v3 single-buffer checkpoint codec `4.89 ms` (`4x` faster) and `3.38x-3.56x` faster 100-row commit persist (`4.24` / `1.84 ms`)

</blockquote>

<blockquote>

**`PROOFS & RELIABILITY`**

- **Machine-checked proofs:** `434` public proofs (`356` model + `68` extracted-code across `11` modules + `10` `--verify`, `0 sorry`)
- **Strict build gate:** the DB library is checked with `--strict-types -O2`. `make test-db` selects 75 suites.
- **Chaos testing:** `12,100` chaos-swarm trials (`0` lingering processes)

</blockquote>

Full methodology, every arm, and honest gaps: [User Guide Section 11](../../internals/db-internals.md#11-head-to-head-benchmarks-7-databases--mobile-hardware). Every number below comes from `bench/db/results/` (the mTLS pool: `bench/db/results_mtls_pool_w12.json`); ratios are OSS time (or TPS) over AlienDB's, and rows that Wave 15 did not rerun keep their Wave 11 to 14 values.

- **`ALNR` v1 TPCB vs PostgreSQL 17.2, `fsync` + `async`, 1/4/8/16 clients, 72 verified trials (`results_alnr_vs_pg17`)**
  - **AlienDB (AlienQL):** **14,322.9 TPS** at 16c `fsync`, **84,579.2** at 16c `async`
  - **Strongest OSS arm:** PL/pgSQL 8,992.3 / 78,129.2; SQL 8,358.4 / 45,686.6 TPS
  - **Result:** **8/8** vs both arms (1.08x-1.90x PL/pgSQL, 1.52x-5.85x SQL)
- **`ALNR` `OP_PIPELINE` (8c x 16 tx) / mTLS per-exchange handshake (`results_alnr_vs_pg17`)**
  - **AlienDB (AlienQL):** 25,111.7 / 466.9 TPS `fsync`
  - **Result:** Reported separately, no PostgreSQL counterpart
- **1M single-row `pager-put` with `pager-open-wb`: load / get / scan / update (`results_pager_w11`, `wave_13_1`)**
  - **AlienDB (AlienQL):** **721.8 / 513.4 / 11.8 / 139.3 ms**
  - **Strongest OSS arm:** RocksDB 906.5 load / 193.1 update, LMDB 825.5 get / 26.3 scan
  - **Result:** **4/4** vs the best of RocksDB, LMDB, SQLite3; batch paths 710.9 / 740.9 ms load, also 4/4
- **10M `pager_schema`, 16 MiB pool + covering index, WAL-logged: load / get / eq / range / scan (`wave_13_1`)**
  - **AlienDB (AlienQL):** **3,118.9 / 4,001.9 / 325.8 / 47.3 / 44.8 ms**
  - **Strongest OSS arm:** RocksDB 9.7.3 10,907.6 / 6,750.4 / 2,218.4 / 149.9 / 167.0 ms
  - **Result:** **5/5** (1.69x-6.81x; load 3.5x), `170 MiB` VmHWM vs RocksDB `49 MiB`
- **10M inline mmap, WAL-logged: load / get / eq / range / scan (`wave_13_1`)**
  - **AlienDB (AlienQL):** 3,777.4 / **1,282.2 / 114.0 / 20.5 / 29.6 ms**
  - **Strongest OSS arm:** LMDB 0.9.33 **2,780.1** / 1,289.7 / 161.1 / 29.8 / 34.0 ms
  - **Result:** **4/5**, `620` vs `647 MiB`; LMDB wins load
- **10M no-WAL bulk ingest + `fdatasync` checkpoint vs LMDB `MDB_NOSYNC`, paired 9 rounds (`results_pager_w11`, `wave_14_1`)**
  - **AlienDB (AlienQL):** Load **2,119.0**, load + ckpt **2,276.6** ms; get / eq / range / scan **1,154.6 / 125.6 / 20.9 / 27.9 ms**, `621 MiB`
  - **Strongest OSS arm:** LMDB 0.9.33 2,963.9 / 3,073.6 ms; 1,208.8 / 144.4 / 26.9 / 29.2 ms, `647 MiB`
  - **Result:** **7/7**, 9/9 rounds won on load and load + ckpt (1.40x / 1.35x); eight-arm run also 7/7 (`2,142.4` vs `3,184.9 ms`)
- **10M inline mmap, WAL-logged vs RocksDB, dedicated 5 rounds (`wave_14_1`)**
  - **AlienDB (AlienQL):** Load **2,897.4** ms; get **1,114.8** ms
  - **Strongest OSS arm:** RocksDB 9.7.3 10,769.7 / 10,922.3 ms
  - **Result:** **6/6** time metrics (load 3.72x); RocksDB keeps the smaller VmHWM (`47` vs `618 MiB`)
- **Online vacuum, 50k-row inline table with 80% deleted (`wave_14_1` `vacuum`)**
  - **AlienDB (AlienQL):** `pager.db` **2,478,080 -> 528,384 B**
  - **Result:** 78.7% smaller (4.69x), full parity (same-engine)
- **10M no-WAL bulk ingest + `fdatasync` checkpoint vs LMDB (`wave_13_1`, three campaigns)**
  - **AlienDB (AlienQL):** Pooled 24 rounds: load **2,616.3**, load + ckpt **2,835.2** ms, `622.5 MiB`; paired 9 rounds: load **2,560.1** ms
  - **Strongest OSS arm:** LMDB 2,709.0 / 2,958.1 ms, `647 MiB`; paired 2,697.5 ms
  - **Result:** Pooled **7/7**; paired 8/9 load wins, get 2% slower; full 7-arm run loses load (`2,798.4` vs `2,780.1`)
- **W4b 2k commits, `SIGKILL`-safe (`results_wal_w11`, W16)**
  - **AlienDB (AlienQL):** **1.847 ms** `wal_fast` unbuffered; relational `WalSyncUnbuffered` 4.771 ms
  - **Strongest OSS arm:** LevelDB 1.23 `sync=false` 2.612 ms
  - **Result:** `wal_fast` wins 1.41x; relational loses (0.55x)
- **W4b 2k commits, power-loss durable (`results_wal_w11`, W16)**
  - **AlienDB (AlienQL):** **5,242.6 ms** `wal_fast`, **5,401.6 ms** relational `fdatasync`
  - **Strongest OSS arm:** LevelDB 1.23 `sync=true` 5,729.8 ms
  - **Result:** Win 1.09x / 1.06x
- **`jsonb_gin` nested `@>` / array `@>` / covering tuple, 10k docs (`results_jsonb_w12`)**
  - **AlienDB (AlienQL):** **595 / 1,172 / 465 ns** (`48 ns` prepared key)
  - **Strongest OSS arm:** SQLite 3.54.1 2,106 / 4,150 ns (index + `json_tree`), 616 ns covering expression index
  - **Result:** **3/3** (including **1.04x** faster than SQLite's nested-specific covering index on nested `@>`)
- **Lite profiles, `gzip -9 -n` (`results_lite_sizes_w12`, native `--wasm-strip --wasm-compact --wasm-no-eh --wasm-min-pages 16` release)**
  - **AlienDB (AlienQL):** `embed_lite_wasm` **32.6 KiB** (`33,387 B` gz / `84,732 B` raw, `16`-page `1.0 MiB` startup); `embed_wasm` **82.3 KiB** (`84,260 B` gz / `219,118 B` raw); `embed_lite_c` **177.5 KiB** arm64 Darwin / **181.5 KiB** AArch64 Linux / **193.1 KiB** x86-64
  - **Strongest OSS / reference arm:** `sql.js` `328.5 KiB` (`336,396 B` gz / `688,280 B` raw)
  - **Result:** **60.38%** smaller than full `embed_wasm`; **10.08x** smaller than `sql.js` (`90.08%` reduction)
- **`wasm32` vs `sql.js` 1.17.0, 16 MiB nursery, Node 24.19.0: packed build / per-row host calls / 50k PK / 5k secondary / aggregate (`results_edge_w10`, `wave_13_2`)**
  - **AlienDB (AlienQL):** **5.996 / 7.816 / 10.00 / 11.58 / 0.326 ms**
  - **Strongest OSS arm:** `sql.js` 13.081 / 15.838 / 481.5 / 52.97 / 2.91 ms
  - **Result:** **5/5**; default nursery 4/5 (packed build 20.4 vs 12.2 ms)
- **Same sweep on Bun 1.3.11 (`wave_13_2`)**
  - **AlienDB (AlienQL):** **7.94 / 12.42 / 13.78 / 22.40 / 0.296 ms**
  - **Strongest OSS arm:** `sql.js` 18.85 / 24.10 / 908.8 / 87.35 / 3.27 ms
  - **Result:** **5/5**; default-nursery wins within noise
- **`wasm32` vs `sql.js` rerun, 16 MiB nursery, Node 24.19.0 / Bun 1.3.11: packed / staged / 50k PK (`results_edge_w10`, `wave_14_2`)**
  - **AlienDB (AlienQL):** Node **6.86 / 7.46 / 9.42 ms**; Bun **8.44 / 8.11 / 11.32 ms**
  - **Strongest OSS arm:** Node 12.30 / 15.05 / 484.0 ms; Bun 12.63 / 16.93 / 739.2 ms
  - **Result:** **5/5** on both; default nursery 4/5 Node, 3/5 Bun
- **`embed_wasm_wal` vs `sql.js` `db.export()`: persist 100 / 1,000 rows, Node / Bun (`results_wasm_wal_w14`)**
  - **AlienDB (AlienQL):** **0.769 / 2.573 ms** Node, **0.729 / 2.376 ms** Bun
  - **Strongest OSS arm:** 4.785 / 4.794 ms Node, 3.910 / 3.406 ms Bun
  - **Result:** 6.22x / 1.86x Node, 5.36x / 1.43x Bun; reload 61x-70x and checkpoint ~7x slower
- **`ADBW` v3 vs v2 Wasm WAL, same host before / after, Node / Bun, 9 samples (`results_wasm_wal_w14` `wave_15_2`)**
  - **AlienDB (AlienQL):** Cold checkpoint reload **11.24 / 9.18 ms**; reload + query + torn tail **24.28 / 25.35 ms**; checkpoint encode + copy **6.96 / 8.92 ms**
  - **Baseline (`ADBW` v2):** 97.85 / 121.13; 116.24 / 129.27; 20.92 / 24.64 ms
  - **Result:** **8.71x / 13.20x**, **4.79x / 5.10x**, **3.00x / 2.76x** (same-engine baseline)
- **`embed_wasm_wal` v3 vs `sql.js` `db.export()`: persist 100 rows & full reload, Node / Bun (`results_wasm_wal_w14` `maturation_m2`)**
  - **AlienDB (AlienQL):** 100-row persist **0.859 / 0.733 ms** (`6,228 B`); cold checkpoint reload **8.96 / 8.50 ms**; full reload + query **21.18 / 21.99 ms**; checkpoint publish **10.20 / 11.10 ms**
  - **Strongest OSS arm:** `sql.js` 3.831 / 3.238 ms (`278,528 B`); reload + query 1.809 / 1.895 ms
  - **Result:** **4.46x / 4.42x** commit persist, 44.7x fewer bytes; full reload + query 11.7x / 11.6x slower
- **`wasm32` vs `sql.js` rerun, Node / Bun (`results_edge_w10` `maturation_m2`, 9 samples)**
  - **AlienDB (AlienQL):** 16 MiB nursery: 50k PK **2.83 / 4.38 ms**, 50x `SUM` **1.43 / 1.23 ms**, 10k host-rows **6.85 / 7.55 ms**; solo `sum_ge(50000)` peak RAM **193 pages (`12.1 MiB`, -137.6 MiB vs prior)**
  - **Strongest OSS arm:** 499.23 / 762.84 ms PK; 26.58 / 28.07 ms `SUM`; 19.49 / 16.54 ms host-rows
  - **Result:** **176.2x / 174.1x** PK lookups, **18.6x-23.1x** `SUM` across 4 MiB and 16 MiB nurseries
- **Distributed `ALNR` group commit, `fsync` (`results_dist_alnr_w11`, W12-3)**
  - **AlienDB (AlienQL):** 2PC **13,048.4** (1x1) to 4,053.4 (8x1) committed/s; point 23,193.7-28,920.3 ops/s
  - **Baseline:** Wave 11 baseline 1,313.4-1,666.6 2PC/s, 5,637.7-14,247.2 point ops/s
  - **Result:** 2PC 2.43x-9.93x, point 1.80x-4.11x; `async` point 0.77x-0.84x
- **Distributed `ALNR` async fast path (`results_dist_alnr_w11` `wave_13_3`, W13-3)**
  - **AlienDB (AlienQL):** `async` point **203,684.2** (8x1) and 90,859.6-173,379.0 ops/s (1x1-4x1); `fsync` 1x1 point 34,574.2, 2PC 15,423.2 committed/s
  - **Baseline:** Wave 12 `async` point 74,340.1-164,475.4 ops/s
  - **Result:** `async` point 1.21x-1.23x over W12 (0.94x-1.04x of W11); `fsync` 1.00x-1.49x point
- **Distributed `ALNR` W14-3 quiet-window & post-hardening verification (`results_dist_alnr_w11` `wave_14_3` + `maturation_m3`)**
  - **AlienDB (AlienQL, quiet-window `wave_14_3`, `loadavg=30.82`):** `async` point **262,938.4** (8x1); `fsync` 2PC **6,329.8** (8x1), **21,107.0** (1x1); 2x3 quorum 2PC **4,603.7**
  - **Post-hardening verification (`maturation_m3`, `loadavg=63.17`):** `async` point **215,810.3** (8x1); `fsync` 2PC **5,233.8** (8x1), **18,623.9** (1x1); 2x3 quorum 2PC **3,431.1**; **9/9** configs `checksum_verified=true` with 2PC payload digest & durable primary epoch fencing active
  - **Baseline:** Wave 13 203,684.2 / 4,260.1 / 15,423.2 / 3,109.0
  - **Result:** Quiet-window 1.29x / 1.48x / 1.36x / 1.48x (same-project baseline); post-hardening run verifies all 9 configs under busy-host load
- **Distributed joins and `SIDX`, 40k rows, 1 vs 8 shards (`results_dist_aql_w13` `wave_14_3`)**
  - **AlienDB (AlienQL):** broadcast join **429.5** (`430 q/s`), co-partitioned agg **6,085.2**, rows **3,382.8**, `SIDX` range **6,884.6** q/s; 0 parity mismatches
  - **Baseline:** 1 shard: 43.6 / 512.9 / 491.0 / 4,517.1 q/s
  - **Result:** 9.85x / 11.86x / 6.88x / 1.52x; `SIDX` eq 0.33x (fan-out)
- **Multi-shard change stream, 4 shards (`results_dist_aql_w13` `wave_14_3`)**
  - **AlienDB (AlienQL):** `4,000/4,000` exactly once, **p50 261 us**, p99 14,010 us
  - **Result:** 32,785 events/s
- **`dw_dist_htap` 4 / 8 shards, 50k rows, end to end (`results_htap_dw_delta_w13` `wave_14_4`)**
  - **AlienDB (AlienQL):** **1.10 / 1.54 ms** (100k rows: 1.94 / 2.34 ms)
  - **Result:** Under 1.6 ms at 50k rows (same-engine)
- **`dw_htap_delta` 100 / 1,000 / 5,000 mutations into 100k rows, end to end (`results_htap_dw_delta_w13`, `wave_14_4`)**
  - **AlienDB (AlienQL):** **1.46 / 3.50 / 13.92 ms** (`331 us` apply for 100 muts; W13: `6.04 / 8.26 / 19.01 ms`); 10-stripe compaction **0.113 ms**
  - **Baseline:** Full stock AlienDW rebuild 295.4 / 289.7 / 258.3 ms (dict rebuild 124.6 / 124.7 / 116.3 ms)
  - **Result:** **202.8x / 82.7x / 18.6x** vs stock rebuild (**85.5x / 35.6x / 8.4x** vs dict rebuild; same-engine baseline)
- **Distributed AQL pushdown, 40k rows, 1 vs 8 shards (`results_dist_aql_w13`)**
  - **AlienDB (AlienQL):** scan **779.9**, `GROUP BY` **532.0**, top-10 **967.1**, RRF **550.3** q/s on 8 shards; every result equal to the single-node `aql` answer
  - **Baseline:** Same queries on 1 shard: 71.3 / 38.8 / 68.5 / 33.5 q/s
  - **Result:** 10.9x-16.4x (all shards on one host)
- **Keep-alive mTLS pool, `fsync` 1 / 4 / 8 clients (`results_mtls_pool_w12`)**
  - **AlienDB (AlienQL):** **2,247.2 / 4,264.1 / 9,017.5 TPS**; 15,534.3 pipelined
  - **Baseline:** Fresh handshake 426.5 / 1,550.4 / 2,409.1 TPS
  - **Result:** 5.27x at 1 client (same-project baseline)
- **`ai_memory` 20k rows / `dw_live_bridge` 1,000 mutations into 100k rows (`results_aimem_htap_w12`)**
  - **AlienDB (AlienQL):** Recall@10 **100%**, **3,294 QPS**, p50 302 µs, fork **12.89 ns** / **0.675 ms**
  - **Baseline:** Exhaustive ranking 1,471 µs per query / full snapshot ingest 161.4 ms
  - **Result:** 239x vs full rebuild (same-engine baselines)
- **`aql_opt` PK plan vs scan / chosen vs bad join order; `branch-fork` (`results_opt_stream_w11`)**
  - **AlienDB (AlienQL):** **94.2 ns** / **39,687 ns**; **7.36 ns** fork at 100k rows
  - **Baseline:** Same engine: 26,678,208 / 20,463,873 ns
  - **Result:** 283,228x / 515.6x (same-engine baselines)
- **JSONB path-expression equality / 10-key range (Wave 10)**
  - **AlienDB (AlienQL):** **317 / 1,074 ns**
  - **Strongest OSS arm:** SQLite 3.54.1 705 / 1,799 ns
  - **Result:** Win 2.22x / 1.68x

**Honest ceilings (current refreshed runs)**:
- **Pager**: the no-WAL wins (`2,791.6` vs LMDB `4,526.1 ms`, `1.62x`) are durable only at checkpoints, like LMDB with `MDB_NOSYNC`; the `mmap` modes trade memory for speed (`574`-`594 MiB` VmHWM vs `158 MiB` for the 16 MiB pool, which reflects Alien's 2-space copying GC on `27.9 MB` live state, and `47 MiB` for RocksDB); unbuffered single-row 1M load (`1,712.4` vs RocksDB `1,334.8 ms`) is a documented loss (process-wide `strace -c` totals on the isolated `single_load1M` run: `17` `fdatasync` = `17.8 ms`, `4,632` `pwrite64` = `30.95 ms`, `108` `io_uring_enter` = `33.1 ms`, `5` `fsync` = `231.3 ms` with `4` outside the timed load, residual gap unattributed; `wb_single`, `mmap`, `batch`, and `wb_batch` all win `#1` at `1,052-1,307 ms`).
- **WAL**: `wal_fast` covers dense fixed-width integer KV with **2/2 matched-durability `#1` wins** vs LevelDB 1.23 (`FastUnbuffered` `1.847` vs `2.612 ms` = `1.41x` `SIGKILL`-safe; `FastSync` `5,242.6` vs `5,729.8 ms` = `1.09x` power-loss durable), while opt-in `FastBuffered` (`0.295 ms` = `8.85x`, 32 KiB userspace buffer, NOT `SIGKILL`-safe) is reported separately; relational `WalSyncUnbuffered` (`4.771 ms`) trails LevelDB `sync=false`, and single-txn relational `aliendb_t2_sync` (`5,847.19 ms`) trails RocksDB (`4,830.12 ms`) / LevelDB (`5,126.21 ms`) on shared btrfs where 2,000 individual `fdatasync`s dominate ~99% of wall time (50-txn group commit `gc50` is `101.72 ms`; buffered `gc100` `3.22 ms` beats LevelDB `3.39 ms` / RocksDB `5.00 ms`, while single-txn `t1_buf` is `6.34 ms`).
- **JSONB**: `jsonb_gin` beats SQLite 3.54.1 3/3 (`595` vs `616 ns` nested, `1,172` vs `4,150 ns` array, `465` vs `616 ns` composite).
- **Edge**: the `sql.js` sweep uses the opt-in 16 MiB nursery (stock 4 MiB nursery: Bun `1.14x` full / `1.70x` lite packed build, Node `149.0x` PK / `29.5x` `SUM`); AlienDB batches lookups into one Wasm call; even with `ADBW` v3 the Wasm WAL's checkpoint-only cold reload (`8.33` vs `0.344 ms` on Node) and full reload + query (`24.48` vs `2.14 ms`) stay slower than opening a `sql.js` image (eager full CRC32C + rehydration vs SQLite deferred page open), and publishing a checkpoint takes `12.87` vs `8.35 ms`, measured through a POSIX filesystem proxy.
- **Distributed**: `SIDX` equality loses throughput with fan-out (`0.34x` at 8 shards), hybrid search peaks at 4 shards, the W14-3 A/B attributes most of the async point gain to the toolchain and host, scaling stays sublinear on one host, and there is no external distributed baseline.
- **Baselines**: lite sizes, the mTLS pool, `dw_htap_delta`, `dw_dist_htap`, `pager_vacuum`, `ai_memory`, `dw_live_bridge`, `aql_opt`, `branch` and `backup_enc` throughput compare against other AlienDB or AlienDW paths (or nothing), not external systems.

---

## 7. Modular Architecture & Phased Delivery Plan

Every `.aln` module obeys Alien's Wave R0 modularity caps (`<= 2,000 LOC/file`, `<= 150 LOC/fn`, target `<= 80-100 LOC/fn`, concise `;;` docblocks, zero em dashes, `alien-fmt --check`).

### 7.1 Module Map (63 Modules, 40,376 LOC)

The [current module map](../../internals/db-internals.md#2-module-map) records the core import graph, source sizes, and opt-in modules. The layer counts below describe the earlier 63-module design snapshot. There are no SQL execution or PostgreSQL wire modules; `sql_render.aln` only renders. The `ChaosDisk` simulator lives in `tests/db/fixtures/chaos_disk.aln`. Release Wasm stripping uses `--wasm-strip`.

- **Core: pure engine** (`--caps none`, 9 modules, 5,624 LOC)
  - `types` (826), `btree` (1,026), `cidx` (224), `store` (1,272), `dense` (140), `dsl` (194), `ssi` (635), `aql` (839), `aql_opt` (468)
- **Core: storage & durability** (`!fs !fs-ro !try`; `wal` keeps a pure codec, `pager_gap` / `pager_inline` are pure, 10 modules, 10,275 LOC)
  - `wal` (1,996), `wal_fast` (340), `storage` (1,017), `pager` (1,996), `pager_wb` (553), `pager_gap` (512), `pager_inline` (373), `pager_mmap` (616), `pager_schema` (1,641), `pitr` (1,231)
- **Core: embedded lite** (`--lib`; `embed_lite_core` and `embed_reactive_core` are export-free, 7 modules, 1,479 LOC)
  - `embed_c` (261), `embed_reactive` (91), `embed_reactive_core` (348), `embed_wasm_accounts` (311), `embed_lite_core` (110), `embed_lite_wasm` (236), `embed_lite_c` (122)
- **Core: network server** (`--acr`, 1 module, 744 LOC)
  - `acr_alnr_srv` (744)
- **Opt-in: pure multimodal & tooling** (`--caps none`, 14 modules, 9,520 LOC)
  - `aql_multi` (214), `branch` (161), `sql_render` (598), `graph` (354), `graph_sql` (63), `vector` (1,604), `vector_quant` (797), `vector_1m` (890), `fts` (1,389), `fts_codec` (540), `jsonb` (1,352), `jsonb_gin` (1,077), `ai_memory` (401), `pitr_multi` (80)
- **Opt-in: storage extensions & backup** (`!fs !fs-ro !try`; `backup_enc` is pure, 4 modules, 1,741 LOC)
  - `pager_schema_jsonb` (53), `pager_vacuum` (453), `vector_1m_io` (482), `backup_enc` (753)
- **Opt-in: distributed `ALNR` shells** (`--acr`, 11 modules, 7,473 LOC)
  - `acr_raft_tcp` (1,529), `acr_mtls` (141), `acr_dist_alnr_node` (1,959), `acr_dist_alnr_side` (121), `acr_dist_alnr` (1,024), `acr_dist_aql_push` (683), `acr_dist_aql_alnr` (575), `acr_dist_aql_join` (161), `acr_dist_stream` (248), `acr_alnr_client` (334), `vector_acr` (698)
- **Opt-in: HTAP bridges** (pure, 4 modules, 2,630 LOC)
  - `dw_bridge` (862), `dw_live_bridge` (289), `dw_htap_delta` (1,066), `dw_dist_htap` (413)
- **Opt-in: full embedded & Wasm WAL** (`--lib`, 3 modules, 890 LOC)
  - `embed_wasm` (254), `embed_wasm_host_rows` (47), `embed_wasm_wal` (589)

Wave 10 added `cidx`, `aql`, `acr_dist_aql`, `pager_schema`, `acr_alnr_srv` and `embed_wasm` (§3.6, §3.7, §4.4). Wave 11 added `pager_mmap` (§4.4), `aql_opt` and `branch` (§3.8), and `acr_dist_alnr_node`, `acr_dist_alnr` and `acr_aql_stream` (§3.9); `wal` gained the 3-tier `WalWriter` (§4.5). Wave 12 added `wal_fast`, `pager_gap`, `pager_inline` (§4.7), `pager_schema_jsonb`, `jsonb_gin`, `aql_multi`, `pitr_multi`, `graph_sql`, `ai_memory`, `dw_live_bridge`, `acr_alnr_client` (§3.10), `embed_lite_wasm`, `embed_lite_c`, `embed_wasm_accounts` and `embed_wasm_host_rows`, and drew the core / opt-in boundary (§2.4). Wave 13 added `acr_dist_alnr_side`, `acr_dist_aql_push` and `acr_dist_aql_alnr` (§3.11), `dw_htap_delta` (§3.12) and `embed_wasm_wal` (§4.9), and grew `pager` / `pager_wb` / `pager_gap` with the write buffer and no-WAL mode (§4.8). Wave 14 added `pager_vacuum` (§4.10), `wasm_release` (§4.9), `acr_dist_aql_join` and `acr_dist_stream` (§3.13), `dw_dist_htap` (§3.14) and `backup_enc` (§3.15). Wave 15 added the core `embed_lite_core` and `embed_reactive_core` (§2), removed `wasm_release` (replaced by native `--wasm-strip`) and moved `chaos_disk` to `tests/db/fixtures/`. The Tier-1 pruning removed ten superseded modules (`acr_shard`, `acr_dist_aql`, `acr_2pc`, `acr_raft_2pc`, `acr_elastic`, `acr_cdc_durable`, `acr_aql_stream`, `tier25`, `tier25_auto`, `graph_acr`; `7,747` LOC) and unified the distributed profile on the multi-process `ALNR` engine (§2.2).

### 7.2 Milestone Table

- **M0: Prototype Core, Storage, DSL, SQL Render/Compat, ACR, AlienGraph, Lean Proofs & Benches** (**Landed**)
  - **Modules / Deliverables:** `lib/db/{types,btree,store,wal,chaos_disk,dsl,sql_render,sql_compat,storage,acr_shard,acr_pg_srv,graph,graph_acr}.aln`, `bench/verify/db/AlienDbSafety.lean`, `tests/db/*`, `bench/db/*`
  - **Acceptance Criteria:** All pure modules pass `--strict-types --caps none`; 10 `--verify` contracts + 38 Lean 4 theorems (`0 sorry`); 100 `ChaosDisk` crash seeds; 7-DB benchmarks beating SQLite3, LMDB, DuckDB, RocksDB, LevelDB, Valkey
- **M1: Tier 2 Durability, Shared Storage I/O (`fd-*`/`mmap`/`io_uring`/HW CRC32C), Live TCP Raft & Real PG Interop** (**Landed**)
  - **Modules / Deliverables:** `src/xa_air_rt_w1_{fd,uring}.aln`, `lib/db/{acr_raft_tcp,acr_pg_auth,sql_exec,sql_adv}.aln`, `tests/db/{distributed/raft_tcp_test,pg_sql_test,pg_ext_r55_test,pg_real_client_test,pg8000_interop_probe.py,storage/w51_wal_crc32c_test}.aln`
  - **Acceptance Criteria:** Stage-2==Stage-3 fixed point, x86-64 + AArch64 parity; Tier 2 `fdatasync` `483 ms` (beating RocksDB `514 ms` & LevelDB `566 ms`), group-commit `14.7 ms`; live 3-process `SIGKILL` TCP Raft failover; live `pg8000` 1.31.8 `17/17 PASS` across cleartext, SCRAM-SHA-256 & TLS 1.3
- **M2: Tier 2.5 Larger-than-RAM Storage, Zero-ETL AlienDW HTAP, Cross-Shard HA Raft-2PC, 78 Lean 4 Proofs & Diff Fuzz** (**Landed**)
  - **Modules / Deliverables:** `lib/db/{tier25,tier25_auto,dw_bridge,acr_2pc,acr_raft_2pc}.aln`, `bench/verify/db/AlienDbSafety.lean` (68 sealed theorems + 10 `--verify` = **78 total, 0 sorry**), `tests/db/{tier25_test,dw_bridge_test,jepsen_2pc_test,fullstack_tier25_raft2pc_test,sql_diff_oracle_test,storage/fuzz_wave5_test}.aln`
  - **Acceptance Criteria:** 2M cold `ACOL` rows queried in `1.03 ms` (`3.19 MB` peak live GC heap); >5x `ACZ4` LZ4 + `ADLT` delta recovery; 72x-83x Zero-ETL AlienDW handoff (178k OLTP + 1.1k OLAP/s); 7 Jepsen 2PC + HA Raft-per-shard leader-kill tests; 300/300 bit-exact SQLite3 differential SQL oracle
- **M3: Mobile Native (`--lib`) & Native SIMD Vector Search (`db.vector*`)** (**Landed**)
  - **Modules / Deliverables:** `lib/db/{embed_c,embed_reactive,vector,vector_quant,vector_acr,vector_sql}.aln`, `src/xa_air_rt_w1_data*.aln` (11 pure gather-dot, fused `f32-beam-search`, and BQ1/PQ8 code-scan builtins), `tests/db/{embed_c_abi_test,embed_reactive_test,vector/vector_test,vector/vector_oob_test,vector/vector_w6_test}.aln`, `bench/db/{bench_embed_c.c,bench_vector_alndb.aln,bench_vector_acr.aln,bench_vector_oss*.cpp}`
  - **Acceptance Criteria:** 5-target `--lib` (`214 KiB` reactive / `263 KiB` full Apple M4 Pro `.o`: **13.2x** SQLite3 W1, **33.0x** W3; Android 15 AArch64 live); pure `--caps none` HNSW beats C++ `-O3 -march=native` `hnswlib` v0.8.0 on **both** Uniform (**23,528 vs 16,866 QPS**, **956 vs 1,274 ms** build) and Clustered (**69,799 vs 48,470 QPS**, **307 vs 380 ms** build) + 100k x 128-d 1/4/8-core (**111.5k vs 83.5k** QPS clustered, **76.1k vs 62.0k** uniform) + `pgvector` SQL + live `qemu-aarch64` PASS
- **M4: Wave 6 Production Engine - True SSI (117 Public / 139 Total Proofs), 4 KiB Paged B+Tree, BM25 FTS/JSONB, Elastic Raft Splits & Live `pgbench`** (**Landed**)
  - **Modules / Deliverables:** `lib/db/{ssi,sql_win,sql_plan,pager,fts,jsonb,acr_elastic,acr_cdc_durable,acr_mtls}.aln`, `bench/verify/db/AlienDbSafety.lean` (**107 public / 129 total theorems + 10 `--verify` = 117 public / 139 total, 0 sorry**), `tests/db/{ssi_test,sql_win_plan_test,storage/pager_test,fts_jsonb_test,jepsen_elastic_test,pg_multi_client_test,w6_bugswarm_c1_test,w6_bugswarm_c2_test}.aln`
  - **Acceptance Criteria:** True Cahill et al. SSI with sticky-GC & phantom-range Lean 4 proofs; **600/600** bit-exact SQLite3 diff oracle (windows, subqueries, FK/CHECK, cost-based `EXPLAIN ANALYZE`); 1M-row 16 MiB `pager.aln` beats SQLite3 **4/4**; pure BM25 FTS beats SQLite3 FTS5 **1.51x-55.0x** + Hybrid RRF (**12.3k QPS**, **8.6k QPS** Android 15) + JSONB GIN (**162x** unidx); live Node.js 22 + `pg8000` TLS 1.3/SCRAM + per-shard group-commit `pgbench` **1,441-2,112 TPS** (**1.19x-1.82x** in-process SQLite3); online Raft shard splits, `ReadIndex` follower reads, resumable CDC + `LISTEN`/`NOTIFY`
- **M5: Wave 7 Unified Live PG v3 Server, Zero-Copy Multi-Core Vector Slabs, B*-Redistributed Pager & Cycle 3 Fuzz Swarm** (**Landed**)
  - **Modules / Deliverables:** `lib/db/pg_w7_dispatch.aln`, `lib/db/{acr_pg_srv,sql_exec,sql_adv,pager,vector,vector_acr,vector_quant,ssi,sql_win,sql_plan,fts,jsonb,acr_elastic,acr_mtls}.aln`, `tests/db/{pg_w7_unified_test.aln,pg_w7_unified_probe.py,pg_w7_unified_node.mjs,vector/vector_w7_test.aln,storage/pager_chaos_test.aln,w7_bugswarm_c3_test.aln}`, `bench/db/bench_vector_quant.aln`
  - **Acceptance Criteria:** Live PG v3.0 server wires windows, subqueries, WAL-replicated FK/CHECK, `pgvector` `<->`/`<=>`/`<#>`, BM25/hybrid FTS, `JSONB`, `EXPLAIN ANALYZE` & live 2-client `SERIALIZABLE` SSI (`40001`) (**66/66** live `pg8000` + Node.js 22 PASS, zero `pgbench` regression); zero-copy `vec-shared-pool` beats 8T `hnswlib` (**76.1k** Uniform / **111.5k** Clustered in `67.6 MB`), `>64 MiB` chunked flat+graph ACR slabs, `+52.1%` 100k BQ1; `pager.aln` beats SQLite3 **4/4** AND LMDB on scan (**13.9-16.0 ms**) & updates (**234-251 ms**), leak-free to **5M rows** + 45-check chaos suite; **19 bugs** fixed across 7 Wave 6 modules + **850-seed** fuzz suite
- **M6: Wave 8 Pager > LMDB 4/4, Live PG Push `LISTEN`/`NOTIFY` & 1,000-Query Oracle, Distributed Multi-Shard SQL, PITR & 117 Lean 4 Proofs** (**Landed**)
  - **Modules / Deliverables:** `lib/db/{pg_w8_ext,acr_dist_sql,acr_dist_pg,pitr}.aln`, `lib/db/{pager,store,acr_pg_srv,acr_shard,pg_w7_dispatch,sql_compat,sql_exec,sql_win,vector,vector_acr,vector_quant,vector_sql,tier25,acr_2pc,acr_raft_2pc,dw_bridge}.aln`, `bench/verify/db/AlienDbSafety.lean` (**107 sealed public + 10 `--verify` = 117 total, 22 private lemmas, 0 sorry**), `tests/db/{storage/w8_wal_pager_test,pg_w8_live_test,dist_sql_test,storage/pitr_test,w8_bugswarm_c4_test}.aln`, `bench/db/bench_dist_sql.aln`
  - **Acceptance Criteria:** `pager.aln` beats **both SQLite3 4/4 AND LMDB mmap 4/4** (`480-503 ms` 1M get, `11.6-12.5 ms` scan, `190-203 ms` update, `963-1,004 ms` random load + `37.5 ms` WAL-logged 1M sorted bulk load; live Android 15 `696 ms` get / `16.2 ms` scan / `47.0 ms` bulk load + `qemu-aarch64` PASS); live PG v3 transactional `LISTEN`/`NOTIFY` (`'A'` frames), `0.18-0.21 ms` HNSW / `0.25-0.30 ms` BM25 shared incremental cache (0 stale rows under 4w/4r), `RETURNING`/`ALTER TABLE`/`VIEW`/`DISTINCT ON`, **1,000/1,000** bit-exact SQLite3 oracle; distributed multi-shard SQL (`247k` reads/s, `270k` writes/s, durable 2PC, live online splits, `60/60` PASS); online hot backup + live `DiskDb` WAL archiving + exact PITR + unified vacuum (`36/36` PASS); Cycle 4 **1,560-case** fuzz swarm hardening across vector/Tier 2.5/HTAP/2PC
- **M7: Wave 9 SQL Engine (Hash/Sort-Merge Joins, Composite Indexes, Materialized Views, `USING pager`, SQL Admin), 1M-Vector Quantization, Distributed Ranking/Joins/SSI/Merges, PG Wire Fast Paths, Pager Write Batches, `--strict-types` Sweep & Paired AlienQL vs SQL Benchmark** (**Landed**)
  - **Modules / Deliverables:** `lib/db/{sql_w9_engine,sql_cidx_core,vector_1m,vector_1m_io,acr_dist_w9,fts_codec,pager_wb,acr_pg_fast}.aln` (50 modules, 46,792 LOC, every file `<= 1,972` LOC), `bench/verify/db/AlienDbSafety.lean` (**129 sealed public theorems + 10 `--verify` = 139 public proofs, 37 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**), `tests/db/{sql_w9_engine_test,vector/vector_w9_test,acr_dist_w9_test,storage/pager_w9_test,pg_fast_w9_test,w9_sqlancer_fuzz_test,w9_chaos_suite_test,w9_strict_aot_test}.aln`, `tests/db/sql_diff_oracle_w9.py`, `bench/db/{bench_alienql_vs_sql,bench_vector_1m,bench_dist_w9}.aln`, `bench/db/bench_pg17_compare.py`
  - **Acceptance Criteria:** `INNER`/`LEFT`/`RIGHT` Hash and Sort-Merge Joins (5k x 5k in **1.92 / 2.98 ms**), IEEE-754-ordered NUL-free composite B+Tree indexes, materialized views, `CREATE TABLE ... USING pager`, `ANALYZE` / `VACUUM` / `CHECKPOINT` / `BACKUP TO`; 1M x 128-d `CompactSq8` in **133.5 MiB** (Recall@10 0.9665) and adaptive filtered HNSW (**29,789 QPS** at 1% vs `hnswlib` 451); distributed vector / FTS ranking, co-located and broadcast joins, Cahill SSI certification and live `aliendb_merge`; PG wire Describe cache + READ COMMITTED commit replay (`pgbench` 8c **88 -> 6,871 TPS** buffered; PostgreSQL 17.2 parity at 1 client with `fdatasync`); `pager-put-batch` beats RocksDB load (**777 vs 816 ms**); **1,600/1,600** SQLite oracle, **520** TLP+PQS trials, **600** corruption and **500** SSI chaos cases; **50/50** modules build with `--strict-types -O2` (48/50 also as `--acr --strict-types -O2` ELFs, the 2 C-ABI modules as stock `--strict-types` and `--acr -O2 --lib` objects); zero-clang AArch64 AOT under `qemu-aarch64`; paired AlienQL vs SQL benchmark (retired with the SQL engine in Wave 10)
- **M8: Wave 10 AlienQL-Only Pivot (SQL Execution & PG Wire Removed; SQL Kept for Rendering)** (**Landed**)
  - **Modules / Deliverables:** New `lib/db/{cidx,aql,acr_dist_aql}.aln`; removed the 15 SQL-execution and PG-wire modules of M0-M7 (`sql_compat`, `sql_plan`, `sql_exec`, `sql_adv`, `sql_win`, `sql_w9_engine`, `sql_cidx_core`, `vector_sql`, `pg_w7_dispatch`, `pg_w8_ext`, `acr_pg_srv`, `acr_pg_fast`, `acr_dist_sql`, `acr_dist_pg`, `acr_dist_w9`) with their SQL-only tests and benchmarks; `sql_render` kept as a render-only exporter; `tier25_auto` exposes the typed `tier25-db-aql-range`; `tests/db/{aql_engine_w10_test,acr_dist_aql_w10_test}.aln`
  - **Acceptance Criteria:** Every remaining `lib/db/*.aln` builds under `--strict-types -O2`; AQL engine, composite index, joins, windows, aggregates, materialized views and multimodal helpers pass; 8-shard distributed AQL matches a single-snapshot reference and aborts Cahill SSI anomalies; zero imports of removed modules.
- **M9: Wave 10-A Storage Floors, `pager_schema`, `ALNR` v1 RPC, `wasm32` Edge Library, 182 Proofs & Cycle 6 Swarm** (**Landed**)
  - **Modules / Deliverables:** New `lib/db/{pager_schema,acr_alnr_srv}.aln` and the pure `embed_wasm.aln` AQL edge library; `pager.aln` / `pager_wb.aln` key-sorted `pager-update-batch` and cascading leaf redistribution; `jsonb.aln` `JsonbExprIdx`; `bench/verify/db/AlienDbSafety.lean` (**172 sealed public theorems + 10 `--verify` = 182 public proofs, 67 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{storage/w10_storage_floors_test,acr_alnr_srv_w10_test,w10_wasm32_test,w10_aql_chaos_c6_test}.aln`; `bench/db/{bench_pager_alndb,bench_10m_pager,bench_jsonb_expr,bench_alnr_srv,bench_alnr_vs_pg17,bench_mobile_w10}.aln`, `bench/db/{bench_10m_oss.cpp,bench_jsonb_expr_sqlite.c,bench_wasm_vs_sqljs.mjs}`, `bench/db/results/{results_alnr_vs_pg17,results_edge_w10}.json`
  - **Acceptance Criteria:** 40 modules / 32,232 LOC, **40/40** `--strict-types -O2`; 1M-row 16 MiB pager sweeps RocksDB, LMDB and SQLite3 **4/4** (`786.6` load, `411.9` get, `9.9` scan, `118.5 ms` update); 10M `pager_schema` rows in a 16 MiB pool (`168 MiB` VmHWM) beat RocksDB on load / get / scan; JSONB expression index **2.22x** SQLite 3.54.1; `ALNR` beats PostgreSQL 17.2 SQL **8/8** and PL/pgSQL **6/8** over 72 verified trials; `wasm32` AQL `230,124 B` gzip vs `360,275 B` `sql.js` with **80.7x** 50k PK lookups; **1,600/1,600** Cycle 6 AQL property and chaos trials. Honest gaps (§6.1): RocksDB leads 10M secondary lookups, LMDB leads at 10M with an unbounded mmap, PL/pgSQL leads at 8 clients, `sql.js` wins the mutable 10k build, LevelDB leads `W4b` buffered WAL.
- **M10: Wave 11 Pipelined RPC, Storage Floors, 3-Tier WAL, Multi-Process Distributed `ALNR`, Optimizer, Branching, Push Streams, 222 Proofs & Cycle 7 Swarm** (**Landed**)
  - **Modules / Deliverables:** New `lib/db/{pager_mmap,aql_opt,branch,acr_dist_alnr_node,acr_dist_alnr,acr_aql_stream}.aln`; `acr_alnr_srv.aln` (`OP_PIPELINE`, coalesced group commit), `pager.aln` (single-put leaf / parent cursor hints) and `pager_schema.aln` (covering indexes with crash-time rebuild, `pschema-open-mmap`), `wal.aln` (3-tier `WalWriter`, generation-tagged fencing), `store.aln` (O(N) bulk `OrdTree` ingest), `embed_wasm.aln` (`alndb_put_batch`); `bench/verify/db/AlienDbSafety.lean` sections 24-28 (**212 sealed public theorems + 10 `--verify` = 222 public proofs, 86 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{storage/w11_pager_mmap_test,storage/w11_wal_buf_test,distributed/w11_dist_alnr_jepsen_test,w11_opt_stream_branch_test,w11_chaos_c7_test}.aln`; `bench/db/{bench_wal_w11,bench_dist_alnr_scale,bench_opt_stream_branch}.aln`, `bench/db/bench_stream_vs_pg17.py`, `bench/db/results/{results_alnr_vs_pg17,results_pager_w11,results_wal_w11,results_edge_w10,results_dist_alnr_w11,results_opt_stream_w11}.json`
  - **Acceptance Criteria:** 47 modules / 36,801 LOC, **47/47** `--strict-types -O2`; `ALNR` beats PostgreSQL 17.2 **8/8** against both PL/pgSQL and SQL; 10M `pager_schema` in a 16 MiB pool sweeps RocksDB **5/5**, the 1M pager sweeps RocksDB, LMDB and SQLite3 **4/4**, opt-in mmap beats LMDB **4/5** at 1M and **3/5** at 10M; `WalSyncAlways` ties LevelDB `sync=true` (`622.1` vs `626.7 ms`); `wasm32` wins every packed-batch, lookup, aggregate, size and cold-start row against `sql.js` on Node and Bun; distributed `ALNR` scales to `208,119` ops/s on 8 processes with a live `kill -9` Jepsen test; push streams beat PostgreSQL 17.2 `LISTEN/NOTIFY` 1.53x-2.40x; **2,000/2,000** Cycle 7 trials. Honest gaps (§6.1): single-row 1M put trails RocksDB by 3.6%, LMDB leads load and 10M gets, LevelDB `sync=false` leads `WalSyncUnbuffered` (`2.580` vs `3.712 ms`), one-call-per-row `wasm32` ingest trails `sql.js`, distributed scaling is sublinear and hybrid search peaks at 4 shards.
- **M11: Wave 12 Pay-For-What-You-Use Modules, Fast KV WAL, JSONB GIN, Inline Pager, Distributed Group Commit & mTLS Pool, Agent Memory, Live HTAP, Lite Profiles, 266 Proofs & Cycle 8 Swarm** (**Landed**)
  - **Modules / Deliverables:** New `lib/db/{wal_fast,jsonb_gin,aql_multi,pitr_multi,graph_sql,pager_gap,pager_inline,pager_schema_jsonb,acr_alnr_client,ai_memory,dw_live_bridge,embed_lite_wasm,embed_lite_c,embed_wasm_accounts,embed_wasm_host_rows}.aln`; `pager.aln` / `pager_schema.aln` / `pager_mmap.aln` (inline tables, gap leaves, bulk-logged appends), `acr_dist_alnr_node.aln` / `acr_dist_alnr.aln` (pipelined group commit, last-agent 2PC, paged moves, rejoin, online reaper); `bench/verify/db/AlienDbSafety.lean` sections 29-33 (**256 sealed public theorems + 10 `--verify` = 266 public proofs, 107 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{w12_lite_import_gate_test,storage/w12_wal_gin_test,storage/w12_pager_inline_test,w12_dist_rejoin_mtls_test,w12_aimem_htap_test,w12_chaos_c8_test}.aln`; `bench/db/{bench_lite_sizes_w12,bench_aimem_htap}.aln`, `bench/db/{results/results_lite_sizes_w12,results/results_jsonb_w12,results_mtls_pool_w12,results/results_aimem_htap_w12}.json` plus Wave 12 reruns in `results_wal_w11`, `results_pager_w11` (`wave_12_2`), `results_dist_alnr_w11` and `results_edge_w10`
  - **Acceptance Criteria:** 62 modules / 41,114 LOC, **62/62** `--strict-types -O2`; **25/25** core / lite modules pass the import-graph gate with 0 disallowed imports (37 opt-in); `embed_lite_wasm` `115.4 KiB` gzip (38.24% below `embed_wasm`), `aql` core ELF 47.58% below `aql_multi`, `embed_lite_c` `198.8 KiB` arm64 Darwin; `wal_fast` beats LevelDB 1.23 at both guarantees (`2.021` vs `2.561 ms`, `556.2` vs `615.8 ms`); `jsonb_gin` beats SQLite 3.54.1 **3/3**; 10M `pager_schema` sweeps RocksDB **5/5** with load cut 32% to `4,131.6 ms`, inline mmap beats LMDB **4/5** at 10M, the 1M batch path sweeps **4/4**; `fsync` 2PC 2.43x-9.93x over Wave 11; keep-alive mTLS `2,247.2 / 4,264.1 / 9,017.5 TPS`; `ai_memory` 100% Recall@10 at 3,294 QPS; `dw_live_bridge` 239x vs full rebuild; host-row staging 1.15x `sql.js` on Bun; **2,500/2,500** Cycle 8 trials. Honest ceilings (§6.1): single-row 1M put trails RocksDB (`991.3` vs `807.9 ms`), LMDB leads the 10M load, the relational unbuffered WAL trails LevelDB, a nested-specific SQLite covering index beats GIN, per-row Wasm ingest and the packed build trail `sql.js` on Node, `async` distributed point throughput is 0.77x-0.84x of Wave 11.
- **M12: Wave 13 Pager Write Buffer & No-WAL Ingest, Portable Wasm WAL & Sub-100 KiB Lite Wasm, Async Fast Path, Rolling Membership & Distributed AQL, Live HTAP `DwDeltaTable`, 316 Proofs & Cycle 9 Swarm** (**Landed**)
  - **Modules / Deliverables:** New `lib/db/{embed_wasm_wal,dw_htap_delta,acr_dist_alnr_side,acr_dist_aql_push,acr_dist_aql_alnr}.aln`; `pager.aln` / `pager_wb.aln` / `pager_gap.aln` (`pager-open-wb`, streaming sorted runs, `pager-nowal`), `pager_schema.aln` (`pschema-nowal`, typed inline fast path), `embed_lite_wasm.aln` / `embed_wasm_accounts.aln` / `embed_wasm.aln` (Wasm ingestion), `acr_dist_alnr_node.aln` / `acr_dist_alnr.aln` (async fast path, membership, `SNAP_CHUNK` rejoin); `bench/verify/db/AlienDbSafety.lean` sections 34-38 (**306 sealed public theorems + 10 `--verify` = 316 public proofs, 119 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{storage/w13_pager_ceilings_test,storage/w13_wasm_wal_test,distributed/w13_dist_aql_membership_test,w13_htap_dw_delta_test,w13_chaos_c9_test}.aln`; `bench/db/{bench_dist_aql_w13,bench_htap_dw_delta_w13}.aln`, `bench/db/results/{results_dist_aql_w13,results_htap_dw_delta_w13}.json` plus Wave 13 sections in `results_pager_w11` (`wave_13_1`), `results_edge_w10` (`wave_13_2`), `results_lite_sizes_w12` and `results_dist_alnr_w11` (`wave_13_3`)
  - **Acceptance Criteria:** 67 modules / 44,136 LOC, **67/67** `--strict-types -O2`, **25/25** core / lite modules with 0 disallowed imports (42 opt-in); 1M write-buffered single-row load `721.8` vs RocksDB `906.5 ms` (4/4); 10M WAL-logged pool load `3,118.9` vs `10,907.6 ms` (5/5); no-WAL ingest beats LMDB 7/7 over 24 pooled rounds (`2,616.3` vs `2,709.0 ms` load); `wasm32` sweeps `sql.js` 5/5 on Node 24.19.0 and Bun 1.3.11 with a 16 MiB nursery and `embed_lite_wasm` is `99.1 KiB` gzip; async point `203,684` ops/s on 8 shards (1.23x Wave 12); 8-shard distributed AQL 10.2x-15.2x with 0 parity mismatches; `dw_htap_delta` 38.8x faster than a full rebuild for 100 mutations; **3,000/3,000** Cycle 9 trials with `lingering=0`. Honest ceilings (§6.1): LMDB leads the WAL-logged 10M load and the full-run no-WAL load, the write buffer slows point gets, the `sql.js` sweep needs the tuned nursery, lite C-ABI objects grew about 7 KiB, the 215k async goal was missed.
- **M13: Wave 14 Lean Pager Ingest & Online Vacuum, Stripped 89.75 KiB Lite Wasm & Wasm WAL Persistence, Distributed Joins & Change Streams, Multi-Shard HTAP, `ADBE` v1 Encrypted Backups, 366 Proofs & Cycle 10 Swarm** (**Landed**)
  - **Modules / Deliverables:** New `lib/db/{pager_vacuum,wasm_release,acr_dist_aql_join,acr_dist_stream,dw_dist_htap,backup_enc}.aln`; `pager_inline.aln` / `pager_schema.aln` / `pager.aln` / `pager_wb.aln` / `pager_gap.aln` (one-pass batch inline encoder, identity batch order, one-builder WAL blocks, checked `sys-rename`), `embed_lite_wasm.aln` / `embed_lite_c.aln` / `embed_wasm_accounts.aln` / `store.aln` (smaller, lower-allocation embedding), `acr_dist_alnr_node.aln` / `acr_dist_alnr.aln` / `acr_dist_aql_alnr.aln` / `acr_dist_aql_push.aln` (`BJOIN` / `CJOIN` / `SIDX` / `CDC_SINCE` opcodes 69-72, 2PC `COMMIT` coalescing, two ACR workers per node); `bench/verify/db/AlienDbSafety.lean` sections 39-43 (**356 sealed public theorems + 10 `--verify` = 366 public proofs, 154 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{storage/w14_pager_vacuum_test,distributed/w14_dist_join_stream_test,w14_dist_htap_backup_enc_test,w14_chaos_c10_test}.aln`; `bench/db/{bench_wasm_wal_fixture.aln,bench_wasm_wal_vs_sqljs.mjs}`, `bench/db/results/results_wasm_wal_w14.json` plus Wave 14 sections in `results_pager_w11` (`wave_14_1`), `results_edge_w10` (`wave_14_2`), `results_lite_sizes_w12`, `results_dist_alnr_w11` and `results_dist_aql_w13` (`wave_14_3`) and `results_htap_dw_delta_w13` (`wave_14_4`)
  - **Acceptance Criteria:** 73 modules / 46,997 LOC, **73/73** `--strict-types -O2`, **25/25** core / lite modules with 0 disallowed imports (48 opt-in), largest file `1,995` LOC; 10M no-WAL ingest beats LMDB 0.9.33 on all 7 metrics with 9/9 paired load wins (`2,119.0` vs `2,963.9 ms`, load + checkpoint `2,276.6` vs `3,073.6 ms`) and in the eight-arm run (`2,142.4` vs `3,184.9 ms`); 10M WAL-logged load `2,897.4` vs RocksDB `10,769.7 ms` (3.72x); 1M write-buffered loads sweep 4/4 in both campaigns; online vacuum shrinks an 80%-deleted table `78.7%`; stripped `embed_lite_wasm` `91,904 B` (`89.75 KiB`) and `embed_lite_c` `191.0 KiB` arm64 Darwin / `194.3 KiB` AArch64 Linux; `wasm32` sweeps `sql.js` 5/5 on Node and Bun with a 16 MiB nursery and the Wasm WAL persists 100-row commits `6.22x` (Node) / `5.36x` (Bun) faster than an export; async point `262,938` ops/s on 8 shards, `fsync` 8x1 2PC `6,330`/s (+49%), 2x3 quorum 2PC `4,604`/s; 8-shard broadcast join `8.1x` and co-partitioned aggregate `5.4x` one shard with 0 parity mismatches; exactly-once change streams at `130 µs` p50; single-shard HTAP 100-mutation apply `0.335 ms` (`53.4x` end to end vs rebuild) and 8-shard `dw_dist_htap` `4.08 ms`; `ADBE` v1 seal / open about `150 MB/s`; **3,500/3,500** Cycle 10 trials with `lingering=0`. Honest ceilings (§6.1): no-WAL durability only at checkpoints, mmap memory vs the pool and RocksDB, the default Wasm nursery (4/5 Node, 3/5 Bun), Wasm WAL cold reload and checkpoint slower than `sql.js`, `SIDX` equality fan-out, sublinear one-host scaling and same-engine baselines.
- **M14: Wave 15 De-Bloat & Native `--wasm-strip` 84.25 KiB Lite Wasm, `ADBW` v3 Binary Snapshots, 30 Extracted-Code Lean Proofs (396 Public Proofs) & `examples/db/` Dogfooding Apps** (**Landed**)
  - **Modules / Deliverables:** New core `lib/db/{embed_lite_core,embed_reactive_core}.aln`; removed `lib/db/wasm_release.aln` (native `--wasm-strip --wasm-min-pages 16` release builds) and moved `chaos_disk.aln` to `tests/db/fixtures/`; `wal.aln` (`1,892` LOC), `tier25.aln` (`1,358`), `embed_wasm.aln` (`254`), `embed_lite_wasm.aln` (`236`), `embed_lite_c.aln` (`122`), `store.aln`, `types.aln` slimmed; `embed_wasm_wal.aln` `ADBW` v3 packed binary integer-table checkpoints, bulk-load replay and `wasm-wal-encode-header-version` (v2 logs still replay); `pager_schema.aln` unlinks `schema.aps.tmp` when the `schema.aps` `sys-rename` fails with `EIO` (`tests/db/storage/opus_r44_storage_seal.aln` `strace` case); `bench/verify/db/{AlienDbExtracted,AlienDbExtractedProof}.lean` + `run_verify.aln --check-crypto-extraction AlienDbExtracted` (**30** extracted-code public theorems, 27 private lemmas, 0-drift gate in `make verify-db`; with the **356** model theorems and **10** `--verify` = **396** public proofs, 0 sorry, Init-only, Lean 4.36.0); `examples/db/{notes_web_app.aln,offline_wasm_app.aln,offline_wasm_demo.mjs,README.md}`, `tests/db/w15_dogfood_apps_test.aln`; `wave_15_2` sections in `results_wasm_wal_w14` and `results_edge_w10`, refreshed `results_lite_sizes_w12`
  - **Acceptance Criteria:** 73 modules / 46,409 LOC, **73/73** `--strict-types -O2` and `alien-fmt --check`, **27/27** core / lite modules with 0 disallowed imports (46 opt-in), largest file `1,974` LOC; stripped `embed_lite_wasm` `86,271 B` (`84.25 KiB`, 49.73% below the `171,629 B` full `embed_wasm`, 3.90x smaller than `sql.js`) and `embed_lite_c` `190.8 KiB` arm64 Darwin / `194.0 KiB` AArch64 Linux; `ADBW` v3 cold checkpoint reload `8.71x` (Node, `97.85` to `11.24 ms`) and `13.20x` (Bun, `121.13` to `9.18 ms`) faster, full reload + query + torn-tail repair `4.79x` / `5.10x`, checkpoint encode + copy `3.00x` / `2.76x`, 100-row commit `3.93x` / `4.00x` faster than `sql.js` `db.export()` with `44.7x` fewer bytes; `wasm32` sweeps `sql.js` 5/5 on Node 24.19.0 and Bun 1.3.11 with a 16 MiB nursery; `notes_web_app` (AlienWeb over `db.pager_schema`, `db.embed_reactive_core` and `db.backup_enc` Suite 2 AES-256-GCM-SIV) and `offline_wasm_app` (`db.embed_wasm_wal` on Node and Bun) pass end to end in `make test-db` (**71/71** suites). Honest ceilings (§6.1): the stock 4 MiB Wasm nursery wins only 3/5 (Node) and 4/5 (Bun), Wasm WAL cold reload and checkpoint publication stay slower than `sql.js`, nonempty v3 checkpoints need upgraded readers, and native lite C-ABI objects are no smaller than the slimmed full `embed_wasm` on ARM64.
- **M15: Tier-1 Pruning (Distributed Stack Unified on Multi-Process `ALNR`)** (**Landed**)
  - **Modules / Deliverables:** Removed `lib/db/{acr_shard,acr_dist_aql,acr_2pc,acr_raft_2pc,acr_elastic,acr_cdc_durable,acr_aql_stream,tier25,tier25_auto,graph_acr}.aln` (`7,747` LOC) with their sole-purpose suites (`tests/db/{acr_db_test,acr_dist_aql_w10_test,fullstack_tier25_raft2pc_test,jepsen_2pc_test,jepsen_elastic_test,r66_raft2pc_journal_compact_test,tier25_test,twopc_log_tail_test,w6_bugswarm_c1_test}.aln`) and benchmarks (`bench/db/bench_tier25_cold.aln`, `bench/db/bench_stream_vs_pg17.py`); mixed suites keep every surviving-module case
  - **Acceptance Criteria:** 63 modules / 38,683 LOC (27 core / lite, 36 opt-in), **63/63** `--strict-types -O2` and `alien-fmt --check`; `make test-db` **62/62** suites; `make verify-db` unchanged (356 model + 30 extracted-code theorems, 0 sorry); zero imports of removed modules
- **M16: Durability, Security & Wasm Hardening, 63 Extracted-Code Proofs (429 Public Proofs) & Refreshed Benchmarks** (**Landed**)
  - **Modules / Deliverables:** Pager `sync=0` WAL `fdatasync` barrier, single-`pwrite` WAL block, and per-file vacuum generation word (`pager.aln`, `pager_wb.aln`, `pager_vacuum.aln`); `O_CREAT|O_EXCL|O_NOFOLLOW` `schema.aps.tmp` staging (`pager_schema.aln`); `wal_fast.aln` 32 KiB batched checkpoint; streaming chunked WAL replay and sticky `last-ckpt-err` (`wal.aln`, `storage.aln`); 2PC payload digest verification and durable primary epoch fencing (`acr_dist_alnr*.aln`); Raft torn-tail atomic truncation and corrupt-metadata fail-closed (`acr_raft_tcp.aln`); persisted monotonic `backup_gen` and atomic `CDashboard` in `examples/db/notes_web_app.aln`; `AlienDbExtractedProof.lean` expanded to **63** public theorems across **11** shipped `lib/db/*.aln` modules (**429** public proofs total, 0 sorry, 0-drift gate); refreshed `results_lite_sizes_w12.json`, `results_edge_w10.json` (`maturation_m2` + `wasm_peak_memory_pages`), `results_wasm_wal_w14.json` (`maturation_m2`), and `results_dist_alnr_w11.json` (`maturation_m3`)
  - **Acceptance Criteria:** 63 modules / 39,318 LOC (27 core / lite `17,788` LOC + 36 opt-in `21,530` LOC; max file `pager.aln` `1,995` LOC, `wal.aln` `1,994` LOC), **63/63** `--strict-types -O2` and `alien-fmt --check`; `make test-db` **62/62** suites; `make verify-db` **429** public proofs (356 model + 63 extracted-code across 11 modules + 10 `--verify`, `0 sorry`); stripped `embed_lite_wasm` **82.75 KiB** (`84,741 B` gz / `200,607 B` raw, `16`-page `1.0 MiB` startup, `3.97x` smaller than `sql.js`), solo `sum_ge(50000)` peak RAM **193 pages (`12.1 MiB`, `-137.6 MiB`)**, Wasm PK **176.2x** Node / **174.1x** Bun, Wasm WAL **4.46x / 4.42x** 100-row commit persist, and **9/9** `checksum_verified=true` on post-hardening `ALNR` `maturation_m3` (`215.8k` on busy host vs `262.9k` quiet-window `wave_14_3`)
- **M17: Maturation & Audit Sealing (Zero-Alloc Pager/JSONB/Wasm, Fresh Suite Refresh & 434 Public Proofs)** (**Sealing Commit; Pre-Push**)
  - **Modules / Deliverables:** `dflsn`-aware CLOCK victim selection & zero-alloc `mmap` B+Tree descent (`pager`, `pager_mmap`, `pager_inline`, `pager_gap`, `pager_schema`), `JSONB` GIN 3/3 `#1` sweep (`jsonb_gin`, with incremental 16 MiB key-slab / 4 KiB per-key budget fallback), single-buffer `ADBW` v3 checkpoint codec & O(N) `OrdTree` bulk load (`embed_wasm_wal`, `btree`, `store`, `embed_wasm_accounts`), 5 new extracted-code proofs (`68` extracted + `356` model + `10` `--verify` = `434` public proofs wired into `make verify-db`), and fresh benchmark measurements across all 13 runnable suites with exact per-suite provenance (code commit `03e147d8` for pager, core OLTP, HTAP, distributed `ALNR`, and mTLS; code commit `f455fe10` for `results_wal_w11.json` (`lib/db/wal_fast.aln` unchanged since `f455fe10`); code commit `8c8ab76b` for Wasm and `ADBW`; this final sealing commit for `JSONB` GIN post-key-slab-cap and lite binary sizes; unavailable host engines DuckDB 1.1.3, Valkey 8.0.1, PostgreSQL 17.2 carried forward explicitly untouched).
  - **Acceptance Criteria:** 63 modules / 40,466 LOC (27 core / lite + 36 opt-in; max files `wal.aln` and `pager.aln` at `1,996` LOC), **63/63** `--strict-types -O2` and `alien-fmt --check`; `make test-db` **63/63** suites; `make verify-db` **434** public proofs (`356` model + `68` extracted-code + `10` `--verify`, `0 sorry`); `embed_lite_wasm` **32.6 KiB** (`33,387 B` gz / `84,732 B` raw, `10.08x` smaller than `sql.js`), `embed_wasm` **82.3 KiB** (`84,260 B` gz); `JSONB` GIN **3/3** `#1` vs SQLite 3.54.1 (`595`/`1,172`/`465 ns`, `48 ns` prepared key); 10M `mmap` **7/7** `#1` vs LMDB 0.9.33 (`2,792` vs `4,526 ms`, `574` vs `646 MiB` VmHWM); `pager_1m` `wb_single`/`mmap`/`batch`/`wb_batch` beat RocksDB 9.7.3 (`1,052`-`1,307` vs `1,335 ms`, `update200k` `308.0` vs `309.3 ms`); `wal_fast` **2/2 matched-durability `#1` wins** vs LevelDB 1.23 (`1.41x` `SIGKILL`-safe unbuffered, `1.09x` `FastSync` `fdatasync`; opt-in `FastBuffered` `0.295 ms` = `8.85x`, 32 KiB userspace buffer, NOT `SIGKILL`-safe, reported separately); Wasm WAL `checkpoint_codec` **4.89 ms** (`4x` faster); live Zero-ETL HTAP **1.46 ms** E2E (**202.8x** vs stock rebuild); documented losses & verified ceilings stated honestly (unbuffered `single_load1M` `1,712.4` vs `1,334.8 ms` documented loss with process-wide `strace -c` counts, 4 of 5 `fsync` calls outside the timed load, and unattributed residual gap; 10M pool 2-space copying-GC VmHWM `158` vs `47 MiB` for `27.9 MB` live state; Wasm `single_row` 10k separate persistent immutable MVCC transactions vs 1 mutable SQLite transaction; Wasm WAL eager CRC32C+rehydration vs SQLite deferred page open).

### 7.3 Dogfooding Apps (`examples/db/`)

Two small applications exercise AlienDB the way a product would, and `tests/db/w15_dogfood_apps_test.aln` builds and runs both inside `make test-db` (every run must exit `0` with `lingering=0`; details in the [User Guide](../../db.md#dogfooding-apps-examplesdb)):
- **`notes_web_app.aln`** (`--acr --strict-types -O2 --out-elf`): an AlienWeb notes service whose rows live on disk in `db.pager_schema`, whose live counts and priority sums come from `db.embed_reactive_core` subscriptions, and whose `POST /api/backup` seals every row with `db.backup_enc` Suite 2 (AES-256-GCM-SIV). Its `--self-test` drives real HTTP on an ephemeral port and checks recompute parity, tamper, key and rollback rejection, restore and restart durability.
- **`offline_wasm_app.aln`** + **`offline_wasm_demo.mjs`** (`wasm32 --lib --caps none --wasm-strip --wasm-min-pages 16`): an offline-first ledger that frames every commit with `db.embed_wasm_wal` inside Wasm while a zero-dependency ESM host on Node and Bun only stores bytes; the demo tears a tail, recovers the committed prefix, rejects corruption, checkpoints to a new generation and rejects the stale one.
