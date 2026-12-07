<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-db-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-db-icon.svg">
    <img src="assets/alien-db-icon.svg" alt="AlienDB icon" width="44">
  </picture>
</p>

# AlienDB: Native Embedded & Distributed Database for Alien (`exp.db`)

- **Status**: Draft v2.7 (Wave 12 sync: AlienQL-only, 266 machine-checked public proofs; after Wave 13: 67 modules / 43,494 LOC split into 25 core / lite and 42 opt-in modules)
- **Scope**: Opt-in Extension (`lib/exp/db/`, `tests/db/`, `bench/db/`, `bench/verify/db/`, `docs/ALIEN-DB-DESIGN.md`)
- **Core Alien Impact**: **Zero stock cost** (same principle as ACR: zero bytes added to default Alien compiler, embedded stdlib, or static ELF64 binaries unless explicitly imported or enabled; gated by build artifact byte-parity check)

---

## 1. Motivation, Goals & Non-Goals

Mainstream databases pay a steep impedance tax at every boundary: schemas live in SQL DDL while application logic lives in a host language, queries cross string parsing and dynamic tuple boxing on every request, stored procedures lack static determinism or formal guarantees, and embedded local/mobile databases (SQLite, LMDB, Realm) share almost nothing with distributed OLTP backends (PostgreSQL, FoundationDB, CockroachDB, Spanner).

**AlienDB** applies the exact same architectural principle as **ACR** to data storage: one zero-dependency, pure-by-default Alien core that compiles natively across **embedded targets** (Linux x86-64/AArch64 static binaries, Apple iOS/macOS Mach-O `--lib`, Android NDK ELF `--lib`, Win64, Wasm32) and scales horizontally into a **distributed backend** over ACR green actors (`acr_supervisor`, `acr_raft`, `acr_crdt`, `acr_cluster`, `acr_qos`, `acr_tls`, `acr_quic`).

### Primary Goals
1. **Beat existing engines for Alien-native clients**: Eliminate SQL lexing/parsing/planning, dynamic row boxing, ORM marshaling, and client-server serialization on the Alien-native path. Macro-compiled typed queries, affine `!T` in-place batch updates, and snapshot-aligned SIMD columnar scans target beating C `-O3` SQLite3 (and competing directly with LMDB/DuckDB/Redis) on matched durability and caching tiers.
2. **Start small embedded, scale out on one pure core (eliminating disjoint stacks)**: Unify local embedded storage (SQLite/LMDB-style OLTP, secondary indexes, SIMD columnar analytics, crash-safe WAL, offline CRDT sync) and horizontally sharded distributed backends (ACR shards, Raft consensus, CDC, the distributed AlienQL cluster `exp.db.acr_dist_aql`, and optional AlienGraph entity-link/cache workloads) in one pure engine so applications never rewrite their data layer as they grow.
3. **Full vertical integration across the Alien stack**:
   - **Type System**: Schemas are native Alien types; refinement predicates are statically verified row/scalar constraints; pure `--caps none` transactions returning `Result` guarantee deterministic state-machine execution without ambient I/O.
   - **Compiler & Optimizer**: Hygienic macros compile schemas and queries directly into monomorphic AIR loops and SIMD columnar kernels; relational rewrite laws integrate with Alien's proof-carrying e-graph optimizer (`alien-opt`, Phase 2).
   - **SQL Rendering (Human Review Views)**: Following `alien-render`, `db-render-sql` renders closed typed AlienDB schema and query ASTs into clean, strictly parameterized PostgreSQL and SQLite SQL for human/DBA review and differential testing.
   - **AlienQL Only (Wave 10)**: AlienDB executes AlienQL (`exp.db.aql`, `exp.db.cidx`, `exp.db.acr_dist_aql`) exclusively. The SQL compatibility adapter, SQL execution engines and PostgreSQL v3 wire servers were removed in Wave 10 as low return on investment; SQL text exists only as rendered output of `exp.db.sql_render` for external databases and exports. Network clients use the typed binary `ALNR` v1 RPC (`exp.db.acr_alnr_srv`, §3.7) and browser / edge hosts embed the pure `wasm32` AQL library (`exp.db.embed_wasm`).
   - **Formal Verification & Deterministic Simulation**: Three explicitly bounded layers: (a) automated `--verify-native` / `--verify` (Lean 4) extraction on pure user schemas and transactions, (b) hand-modeled Lean 4 (`0 sorry`, sealed `--verify-acr-file` gate) inductive engine safety proofs with documented abstraction boundaries and differential conformance traces, and (c) FoundationDB/TigerBeetle-style deterministic crash/power-loss/partition simulation via `acr_chaos`.

### Explicit Non-Goals (M0 Baseline & Ongoing Discipline)
- No SQL execution, PL/pgSQL or PostgreSQL v3.0 wire protocol (removed in Wave 10; AlienDB executes AlienQL only, serves network clients over `ALNR` v1, and renders SQL for export).
- No shared mutable cross-actor buffer pool (fights ACR heap isolation; AlienDB is strictly shared-nothing per shard).
- No composite secondary indexes or Calvin deterministic transactions in M0 (cross-shard 2PC and HA Raft-per-shard 2PC subsequently landed in M2, True Serializable Snapshot Isolation in M4-M5, and composite B+Tree indexes in M7 (`exp.db.cidx` since Wave 10); Calvin remains deferred; see §7).
- No untrusted-storage cryptographic MAC / anti-rollback guarantee in M0 (CRC32C detects accidental bitrot and torn writes; full authenticated storage over manifest + checkpoint + WAL + anti-rollback root remains deferred).
- Every durability tier and benchmark discloses its exact sync boundary honestly (§4.3): M0 shipped Tier 0/1 buffered WAL without kernel sync claims, and M1 subsequently landed Tier 2 `fd-fdatasync`, `fd-fsync-dir`, `fd-ftruncate`, `fd-flock`, and `io_uring` syscalls (§4.3, §7).

---

## 2. System Architecture: One Pure Core, Two Deployment Profiles

<p align="center">
  <img src="assets/aliendb-arch.svg" alt="AlienDB Wave 12 modular architecture: 25 core and lite modules, 37 opt-in extensions, lite binary sizes, 266 public proofs and the Cycle 8 chaos swarm" width="600">
</p>

**Wave 11 additions** (each detailed below): the cost-based optimizer `aql_opt.aln` and O(1) copy-on-write `branch.aln` in the pure core (§3.8); covering indexes, the opt-in `pager_mmap.aln` read path (§4.4) and the 3-tier `WalWriter` (§4.5) in storage; `OP_PIPELINE` and the mTLS arm for `ALNR` v1 (§3.7); and the multi-process `acr_dist_alnr.aln` / `acr_dist_alnr_node.aln` cluster plus `acr_aql_stream.aln` push streams (§3.9).

**Wave 12 additions**: the pay-for-what-you-use split into 25 core / lite and 37 opt-in modules with a fail-closed import-graph gate (§2.4); the opt-in `wal_fast` KV WAL, inline small-row leaves (`pager_inline`), frame-local gap leaves (`pager_gap`) and opt-in `pager_schema_jsonb` in storage (§4.7); the opt-in `jsonb_gin`, `ai_memory` and `dw_live_bridge` modules; pipelined shard group commit, paged online moves, follower rejoin, an online 2PC reaper and the keep-alive `acr_alnr_client` mTLS pool for distributed `ALNR` (§3.10); and the featherweight `embed_lite_wasm` / `embed_lite_c` profiles plus affine `embed_wasm_host_rows` staging. The text diagram below shows the long-standing layering.

**Wave 13 additions** (§3.11): the zero-wait async fast path of the shard node, rolling `ADD_REPLICA` / `REMOVE_REPLICA` membership with epoch fencing and CRC-checked snapshot-stream rejoin, and the opt-in distributed AQL pushdown (`acr_dist_aql_push.aln`, `acr_dist_aql_alnr.aln`) over plaintext TCP or keep-alive mTLS shard connections; the tree now holds 67 modules (25 core / lite, 42 opt-in).

```text
                       +---------------------------------------------------+
                       |  Alien App / Agent / ALNR v1 Client / wasm32 Host  |
                       +-------------------------+-------------------------+
                                                 |
            +------------------------------------+------------------------------------+
            | AlienQL (AQL) Execution Path       |  SQL Rendering Only (Export)       |
            |  (deftable) (defquery) (deftxn)    |   sql_render.aln (PG / SQLite SQL) |
            |  aql.aln / cidx.aln (typed plans)  |   never parsed or executed         |
            |  acr_dist_aql.aln (sharded AQL)    |                                    |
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
         |  * Zero-hop in-process handle         |  | * Shared-nothing DbShard actors    |
         |  * Single-writer + O(1) snap handle   |  | * acr_supervisor + acr_qos quotas  |
         |  * Manifest + epoch WAL/ckpt files    |  | * acr_raft (CP: Raft log = WAL)    |
         |  * iOS/Android --lib + exp.touch UI  |  | * acr_crdt (AP: CRDT-only tables)  |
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
- **Shared-Nothing `DbShard` Green Actors**: Keyspaces partition into logical shards by hash or range. Each shard is an ACR actor with its own isolated heap (16 KiB initial nursery, zero stop-the-world global GC), supervised by `acr_supervisor` (`one-for-one` restart + WAL/Raft recovery), bounded by `acr_qos` heap quotas and mailbox watermarks so per-actor GC stays short and never trips Raft election timeouts.
- **Per-Table Replication Modes (Mutually Exclusive Within One Transaction)**:
  - **Strongly Consistent (`:sync raft`)**:
    - **Single authoritative log (zero double-logging)**: In `:sync raft` mode, `acr_raft`'s replicated log *is* the sole durability log; no second shard `ADBW` WAL is written.
    - **Deterministic Apply, Leadership Barrier & Snapshot Compaction Contract**: Only committed Raft entries apply to `DbSnap` in log order, and **a replica's current term never affects whether a committed entry takes effect** (a later leader applies older-term committed entries identically; any optimistic CAS/version validation compares strictly against replicated state, never local term). After winning an election, a new leader MUST commit its current-term no-op entry and **apply all entries through that barrier index** before evaluating any new physical write transaction against `DbSnap` (guaranteeing no inherited entry can commit ahead of an evaluated transaction). Local checkpoints / Raft `InstallSnapshot` images atomically persist `(DbSnap, last_included_index, last_included_term, cluster_membership, min_live_client_id, dedup_table)` and restore all six fields atomically on snapshot install. Log compaction truncates entries `<= last_included_index` **only after** the snapshot is durably installed.
    - **Idempotency & ReadIndex Contract**: Deduplication uses **latest-only per-client sequence replay** (`client_id -> (highest_seq, cached_reply)`) plus a replicated, snapshotted monotonic `min_live_client_id` floor (starting at `1`), updated deterministically inside the Raft apply loop:
      - If `client_id < min_live_client_id`: fail closed with `Err(DbErrClientEvicted)` without executing.
      - If `client_id` is new (not in `dedup_table`): MUST have `req_seq == 1` (executes and records `(1, reply)`); any `req_seq != 1` fails closed with `Err(DbErrSeqGap)` without executing.
      - If `client_id` is present with `(highest_seq, cached_reply)`: `req_seq == highest_seq` returns `cached_reply`; `req_seq == highest_seq + 1` executes and updates `(highest_seq + 1, reply)`; `req_seq < highest_seq` fails closed with `Err(DbErrDedupEvicted)`; `req_seq > highest_seq + 1` fails closed with `Err(DbErrSeqGap)` without executing.
      - Client retirement runs exclusively through a committed Raft entry `RETIRE_CLIENTS(new_floor)` that sets `min_live_client_id = max(min_live_client_id, new_floor)` and deletes entries with `client_id < min_live_client_id`, guaranteeing retired clients can never be treated as new even across snapshot install.
      - Linearizable reads invoke `raft-read-ready` / ReadIndex and **wait until local `last_applied >= read_index`** before reading `DbSnap`.
  - **Multi-Master / Geo-Replicated (`:sync crdt`)**:
    - Restricted strictly to CRDT-typed columns (`GCounter`, `PNCounter`, `LWWRegister`, `ORSet`, `MVRegister` from `acr_crdt`) and merge-preserved constraints only (no arbitrary cross-column `CHECK` invariants, global uniqueness, or balance conservation).
    - Local secondary indexes update atomically inside the shard actor on every gossip merge (`acr_cluster`/`acr_swim`). **TTL-only tombstone garbage collection is disabled in M0** (full causal context is retained; causal-stability GC with retired-replica fencing is deferred to Phase 2 so offline replicas can never resurrect deleted ORSet elements).
  - **No Mixed-Mode Atomic Transactions**: Attempting a single transaction spanning a `:sync raft` table and a `:sync crdt` table is rejected fail-closed at compile/plan time.
- **Transaction Scope (M0 Single-Shard vs Landed M2 Cross-Shard 2PC)**:
  - **M0 / Single-Shard Fast Path**: Atomic transactions are **single-shard linearizable** strictly in the single-writer serializable lane (1 actor hop locally, 1 Raft round for `:sync raft`). Scatter/gather multi-shard reads are explicitly labeled **non-snapshot across shards** (`db-scatter-read`, no global cross-shard snapshot guarantee).
  - **Cross-Shard 2PC (Landed in M2) & Calvin (Deferred)**:
    - *Cross-Shard 2PC & HA Raft-Per-Shard 2PC (Landed in M2, §7)*: `exp.db.acr_2pc` and `exp.db.acr_raft_2pc` provide atomic multi-shard transactions over loopback TCP with `fdatasync` CRC32C coordinator decision logs, participant prepare logs, CAS `expected-ver` checks, and 3-replica persistent Raft shard failover.
    - *Calvin Deterministic Mode (Deferred)*: Replicated global sequencer layer, complete statically declared read/write key sets, deterministic cross-shard read forwarding, and replay recovery remain future work.
- **Reactive & Durable CDC (`db-subscribe`, `exp.db.acr_cdc_durable`)**:
  - Subscribers register a typed `(pid DbChangeMsg)` with a shard actor and a bounded credit/queue cap (default `max_buffered = 1024`).
  - Commits never block on slow subscribers. When credit hits 0 or an `acr_qos` watermark trips, the shard drops notifications for that subscriber and sets `gap_detected = true`. Once capacity returns, the shard delivers **exactly one** `(DbChangeGap last_delivered_tx current_tx)` notice per backpressure episode (clearing `gap_detected`) so the subscriber resyncs from a fresh snapshot. Durable WAL-backed resumable CDC (`acked-lsn + 1`) and transactional `LISTEN`/`NOTIFY` pub/sub (`exp.db.acr_cdc_durable`) subsequently landed in M4 (§7).
- **Cross-Actor Result Transfer**: Small rows copy across isolated ACR heaps via standard actor messages; bulk numeric result batches (`>= 64 KiB` `!i64-vec`/`!f64-vec` on Linux x86-64) can opt into `acr_linear` O(1) `mremap` page moves (with transparent copy fallback on AArch64 / non-Linux / smaller batches, benchmarked explicitly).

### 2.3 Unified AlienGraph Entity-Link Model & 2-Tier ACR Leader/Follower Cache
To avoid running separate relational + cache + graph + invalidation stacks for entity-link graph workloads, AlienDB treats **AlienGraph Objects & Edges** as a first-class data model over the exact same pure core and ACR actor runtime (`lib/exp/db/graph.aln`, `lib/exp/db/graph_acr.aln`):
- **Data Model**:
  - **Objects (`GraphObj`)**: `(id: i64, otype: sym, version: u60, data: str)` stored in the shard's primary HAMT (`obj_get`, `obj_add`, `obj_update`, `obj_del`).
  - **Edges (`GraphEdge`)**: `(id1: i64, atype: sym, id2: i64, time: i64, data: str)` partitioned by `id1` and indexed per `(id1, atype)` by a dual persistent structure:
    1. `by-id2`: 32-way HAMT `(map i64 GraphEdge)` for `O(log32 D)` `edge_get(id1, atype, id2_list)` and overwrite detection;
    2. `by-time`: unboxed persistent `IntOrdTree` ordered by `(time, id2)` giving **`O(1)` `edge_count(id1, atype)`** via subtree size, **`O(log D + limit)` `edge_range(id1, atype, offset, limit)`** in `(time DESC, id2 DESC)` order, and **`O(log D + limit)` `edge_time_range(id1, atype, high, low, limit)`**.
- **Bidirectional Inverse Edges & Canonical Write Owner**:
  - Schemas register inverse pairs `(atype <-> inv_atype)` (e.g., `PEER <-> PEER`, `OWNS <-> OWNED_BY`, `DEPENDS_ON <-> DEPENDED_BY`).
  - **Same-shard (embedded or co-located `id1`, `id2`)**: Forward and inverse edges update **atomically in one commit** (strict symmetry invariant proved in Lean 4 for both distinct `atype != inv` and self-inverse `atype == inv`).
  - **Cross-shard (`shard(id1) != shard(id2)`)**: Each logical edge designates one **canonical write owner** (for asymmetric pairs, the forward `atype` on `shard(id1)`; for self-inverse pairs like `PEER`, `min(id1, id2)` routes canonical writes to `shard(min(id1, id2))`!). The canonical owner assigns a monotonic `(edge_ver, tombstone)` and replicates the inverse edge asynchronously to the peer shard; periodic shard-to-shard anti-entropy scans (independent of best-effort CDC) repair missed deliveries in Phase 1 (M0 delivers best-effort async inverse messages within one ACR process).
- **2-Tier Leader / Follower ACR Cache & Consistency Contract**:
  - **Leader Tier**: `N` authoritative `GraphLeader` ACR actors owning shard state (`id1 % N`) and WAL/Raft durability.
  - **Follower Tier**: `M` horizontally scalable `GraphFollower` ACR actors caching hot objects and edge counts with bounded single-entry eviction (`max_entries`).
  - **Read-Through, Read-Your-Writes (RYW) & Refill Fencing**:
    - Originating-follower **RYW** is guaranteed via **session affinity + update-before-ack**: the follower updates its local cache from the committed leader reply *before* acknowledging the client, while the leader skips invalidating the originating follower and pushes invalidations to peer followers.
    - Peer followers provide eventual consistency within push latency (strong reads bypass followers and hit `GraphLeader` directly, or pass a minimum-version token in Phase 1).
    - **Refill Fencing & Gap Recovery**: In Phase 1, refills carry leader object `version` so a stale in-flight refill (`refill_ver < invalidated_ver`) is rejected, and a CDC `DbChangeGap` or leader restart triggers full follower cache flush so no dropped invalidation can leave stale entries cached indefinitely.
- **SQL Rendering for AlienGraph (`lib/exp/db/graph_sql.aln`)**: opt-in `graph-render-ddl` and `graph-render-edge-range-sql` render AlienGraph object/edge schemas and queries into standard PostgreSQL/SQLite SQL for human DBA review and SQL interoperability, keeping `graph.aln` free of `sql_render` dependencies.


### 2.4 Pay-For-What-You-Use Core / Opt-In Boundary (Wave 12)
- **Rule**: a core / lite module may import only `result`, `std/*`, `math` and other core modules; `acr_alnr_srv` alone may also import `acr_net`. Opt-in modules may import the core, never the reverse, so a program that imports only core modules links none of the vector, FTS, JSONB GIN, graph, SQL-render, agent-memory, HTAP or cluster code.
- **Enforcement**: `tests/db/w12_lite_import_gate_test.aln` parses every `(import ...)` form in `lib/exp/db/` outside strings and comments, computes each core module's transitive closure and fails closed on any other module, including 2-hop and external leaks (its unit regressions check `exp.db.vector_quant`, `exp.dw.db_bridge`, `acr_raft` and `acr_net`). It reports 25/25 core modules with 0 disallowed imports. Lean section 33 proves closed-allowlist closure soundness and the unreachability of heavy modules.
- **Refactors that made the split possible**: GIN containment moved from `jsonb` to `jsonb_gin`; multimodal AQL from `aql` to `aql_multi`; AJNB column validation from `pager_schema` to `pager_schema_jsonb`; HNSW / BM25 vacuum from `pitr` to `pitr_multi`; AlienGraph SQL from `graph` to `graph_sql`; the shared Wasm accounts schema into `embed_wasm_accounts`.
- **Measured effect** (`gzip -9 -n`, `bench/db/results_lite_sizes_w12.json`): `embed_lite_wasm` `115.4 KiB` vs `186.9 KiB` for `embed_wasm` (38.24% smaller); the `aql` core ELF `276.2 KiB` vs `526.8 KiB` for `aql_multi` on x86-64 (47.58%); `embed_lite_c` `198.8 KiB` on arm64 Darwin and `199.2 KiB` on AArch64 Linux.
- **Boundary cost**: lite profiles do not include multimodal search or JSONB containment, and C-ABI savings are smaller than Wasm savings (`5.79%` to `8.52%`) because the store, B+Tree and runtime dominate those objects.
---

## 3. Type System, Compiler, SQL Renderer & AlienQL Integration

### 3.1 Numeric, String & `NULL` Domain Contract (61-Bit Fixnum Safe)
Alien's native `i64` is a **61-bit signed fixnum** `[-2^60, 2^60 - 1]` (`[-1152921504606846976, 1152921504606846975]`). Values outside this range promote to `BigInt` at runtime. AlienDB enforces a strict, uniform numeric contract across disk, memory, `ALNR` wire, rendered SQL, and C-ABI boundaries:

| AlienDB Type | Exact Value Domain | On-Disk LE Encoding | SQL Dialect Mapping | Out-of-Range / Edge Behavior |
|---|---|---|---|---|
| `i64` | Signed 61-bit `[-2^60, 2^60 - 1]` | 8-byte signed LE (top 4 bits must sign-extend bit 60) | PG `BIGINT` / SQLite `INTEGER` | **Fail closed** (`Err(DbErrRange)`) on disk decode, arithmetic overflow via checked `db-i64-*`, SQL/PG ingest, and C-ABI ingress |
| `u60` *(metadata: `lsn`, `tx_id`, `epoch`)* | Unsigned 60-bit `[0, 2^60 - 1]` | 8-byte unsigned LE (top 4 bits MUST be `0`) | Internal metadata | **Fail closed** on decode or exhaustion (wraparound strictly forbidden) |
| `f64` | Finite IEEE-754 double (`NaN` rejected fail-closed in strict mode; `-0.0` normalized to `+0.0` in indexed keys while preserved in non-key columns) | 8-byte IEEE-754 LE | PG `DOUBLE PRECISION` / SQLite `REAL` | Reject `NaN` fail-closed in strict mode & indexed keys |
| `bool` | `nil` (`0`) or `t` (`1`) | 1-byte (`0` or `1`) | PG `BOOLEAN` / SQLite `INTEGER` | Fail closed on non-`0`/`1` byte |
| `str` | Valid UTF-8, length-prefixed (`u32 <= 4 MiB`), **no embedded NUL (`0x00`)** at SQL/C-ABI boundaries | `u32 len` + UTF-8 bytes | PG `TEXT` / SQLite `TEXT` | Fail closed on invalid UTF-8, over-limit length, or embedded NUL |
| `bytes` | Raw immutable byte string (`u32 <= 4 MiB`) | `u32 len` + raw bytes | PG `BYTEA` / SQLite `BLOB` | Fail closed on over-limit length |
| `(? T)` | Nullable column (`None` = SQL `NULL`, `Some v` = value) | 1-byte presence tag (`0` or `1`) + payload | Nullable column (`NULL` allowed) | 3-valued SQL logic mapped explicitly at SQL boundary; excluded from `NOT NULL` |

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
- **Composite B+Tree Index (`exp.db.cidx`, landed in M7, AlienQL-only since Wave 10)**: a persistent `Cidx` keyed by an order-preserving, NUL-free encoding of the column values plus the PK (exact IEEE-754 `f64` order with `-0.0 == +0.0` and `NaN` last, escaped text and bytes) -> leftmost-prefix equality (`cidx-seek`, `cidx-prefix-scan`, `aql-cidx-seek`) and equality + range (`cidx-range-scan`, `aql-cidx-range`), maintained from staged `TxnOp`s by `cidx-maintain`.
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
   `db-commit-si` itself implements **First-Committer-Wins Snapshot Isolation (SI)** (write skew is possible when using SI directly). **True Serializable Snapshot Isolation (SSI)** subsequently landed in M4-M5 (`exp.db.ssi`, Cahill et al. `SIREAD` key/range/table locks, rw-antidependency pivot abort `40001`, sticky GC conflict flags, 18 Lean 4 SSI proofs, and the cross-shard Cahill certifier of `exp.db.acr_dist_aql`; see §3.6 and §7). Conflict history older than `min_active_snap_tx_id` is pruned on every commit.

### 3.5 SQL Rendering (`sql_render.aln`): Closed AST & Zero SQLi
Following `tools/xa_render.aln`, `sql_render.aln` (`--caps none --strict-types`) renders closed typed `TableSchema` and `QueryAst` values into `--dialect postgres` or `--dialect sqlite`:
- **Mandatory Parameterization**: Every query literal/parameter renders strictly as a numbered placeholder (`$1, $2, ...` in Postgres; `?1, ?2, ...` in SQLite) paired with a typed `(list ParamVal)` bind list. **No inline string-escaped user literals are ever emitted.**
- **Strict Identifier Quoting**: Identifiers must be valid non-empty UTF-8 with zero NUL/control bytes (`< 0x20` rejected fail-closed). Identifiers matching `^[A-Za-z_][A-Za-z0-9_]*$` (excluding SQL reserved keywords) render clean or double-quoted; any other allowed identifier is double-quoted with `"` doubled (`""`) in both Postgres and SQLite.
- **Restricted DDL `CHECK` Rendering**: Only a closed pure arithmetic/comparison AST subset (`=`, `!=`, `<`, `<=`, `>`, `>=`, `and`, `or`, `not`, `+`, `-`, column refs, integer literals) renders into SQL `CHECK (...)`; any unsupported predicate fails closed with `Err` rather than silently dropping a constraint.
- **Provenance Comments**: Optional `-- AlienDB: <query-name>` comments reject `\r`, `\n`, and control characters fail-closed.

### 3.6 AlienQL Only: Typed Query Engine (`aql.aln`) & Distributed AQL (`acr_dist_aql.aln`)
Wave 10 removed every SQL execution path (`sql_compat`, `sql_exec`, `sql_adv`, `sql_win`, `sql_plan`, `sql_w9_engine`, `vector_sql`) and every PostgreSQL wire server (`acr_pg_srv`, `acr_pg_fast`, `pg_w7_dispatch`, `pg_w8_ext`, `acr_dist_pg`, `acr_dist_sql`) as low return on investment. AlienDB executes AlienQL only:
1. **`lib/exp/db/aql.aln` (Pure, `--caps none`)**: typed `AqlPred` predicates with SQL three-valued logic and `AqlPlan` trees evaluated directly over the single authoritative `DbSnap`: PK / secondary / composite access, project / order / limit / distinct / top-k, overflow-checked aggregates and grouped aggregates, window functions, hash and sort-merge joins (`INNER` / `LEFT`, `-0.0 == +0.0`, NULL and `NaN` keys never match), and materialized views. Writes stay on the single-writer `DbEngine` lane and First-Committer-Wins SI (§3.4). Opt-in multimodal composition (`aql-vec-knn`, `aql-vec-knn-where`, `aql-fts`, `aql-hybrid`, JSONB, graph, `aql-opt-vector`, `aql-opt-fts`, `aql-opt-render-sql`) lives in **`lib/exp/db/aql_multi.aln`**.
2. **`lib/exp/db/acr_dist_aql.aln` (`--acr`, `!actors !io`)**: range-partitioned shard actors with one-hop point operations, scatter-gather ranges and aggregate pushdown, exact vector and global BM25 top-k, co-located and broadcast joins, Cahill cross-shard SSI over pinned multi-version shard snapshots (READ COMMITTED never contacts the certifier), and epoch-fenced online split / merge with telemetry-driven rebalance.
3. **`lib/exp/db/sql_render.aln`** (§3.5) keeps rendering parameterized SQL for external databases and exports; nothing in AlienDB parses it back.
4. **`lib/exp/db/cidx.aln` (Pure, 224 LOC)**: the composite B+Tree index behind `aq/aql-cidx-*` (§3.3).
5. **`lib/exp/db/embed_wasm.aln` / `embed_lite_wasm.aln` / `embed_lite_c.aln` (Pure, `--caps none`, `--lib`)**: zero-JS-glue `wasm32` and C-ABI embedded profiles. `embed_lite_wasm.aln` (`115.4 KiB` gzip) and `embed_lite_c.aln` provide core `DbSnap`, B+Tree, `ColSegment`, WAL, and reactive views with zero multimodal dependencies, while `embed_wasm.aln` adds HNSW and BM25. Opt-in multimodal PITR vacuum (`pitr-vacuum-vector`, `pitr-vacuum-fts`) lives in **`lib/exp/db/pitr_multi.aln`**.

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

### 3.9 Multi-Process Distributed `ALNR` & Live Push Streams (Wave 11)
- **Shard nodes (`acr_dist_alnr_node.aln`, 1,683 LOC in Wave 11; 1,753 after Wave 13)**: every replica is an independent OS process (the same binary started with `--dan-node` under `timeout -s KILL`) with its own `DiskDb` and TCP port. A node owns one contiguous route-key interval (range mode, or a 30-bit key mix in hash mode) and stores KV rows, durable 2PC intents, multimodal documents, primary commit records and its ownership row in five tables; every mutation, including its ownership sequence bump, is one WAL transaction. A primary ships each committed mutation to its followers as a `REPL` frame and acknowledges only after a strict majority of its group holds it. Replies extend the `ALNR` status byte with `6` not owner, `7` migrating and `8` not primary.
- **Coordinator (`acr_dist_alnr.aln`, 918 LOC in Wave 11; 1,009 after Wave 13)**: a client library whose `DanSess` keeps persistent TCP sessions and a routing view rebuilt from `HEALTH` replies, so ownership changes from splits, merges and failover are discovered, never assumed. Cross-shard transfers run 2PC with read-version certification at `PREPARE` and the decision recorded durably on the primary participant (presumed abort); `dist-alnr-recover` resolves every in-doubt prepare after crashes. Searches fan out in parallel and merge vector top-k, globally normalized BM25 (statistics round, then scoring round) and RRF hybrid ranking at the coordinator. `dist-alnr-split` / `dist-alnr-merge` freeze, export, import and drop the moved interval with checksum verification, and `dist-alnr-kill9` / `-restart` / `-promote` drive Jepsen-style failover. 2PC recovery and quorum safety are modeled in `AlienDbSafety.lean` section 26.
- **Push streams (`acr_aql_stream.aln`, 312 LOC)**: a loopback-only `ALNR` v1 extension server with one synchronous WAL owner. `SUBSCRIBE` (12) registers one typed query per dedicated connection (table, mode rows / `COUNT` / `SUM`, predicate `true` / `EQ` / `GE` / `LE`), `UNSUBSCRIBE` (13) is a barrier, and both ACKs return the current LSN. After each synchronous WAL write, `PUSH` (14) frames carry the LSN, a monotonic commit time and either the old and new rows or a `COUNT` / `SUM` delta (applied with a wide accumulator); unchanged results emit nothing. There is no initial snapshot or replay, only writes through this owner are streamed, EOF, truncation or a write timeout means loss of synchronization, and an uncertain WAL outcome disconnects every subscriber. Stream delta soundness is modeled in `AlienDbSafety.lean` section 28.


### 3.10 Distributed `ALNR` Group Commit, Paged Moves, Rejoin & Keep-Alive mTLS (Wave 12)
- **Pipelined shard group commit**: connection workers forward every buffered frame as one batch; the owner plans the writes of all queued sessions in order against a virtual snapshot and appends them as one WAL write. On the `fsync` tier without followers the `fdatasync` runs on a syncer actor, so the owner keeps appending, pure reads are served from the last durable snapshot, and every write reply is held until a covering `fdatasync` completes (fail-stop status `4` on failure). Replicating primaries commit with a 100 µs window and ship each group as one `REPL` burst.
- **Last-agent 2PC**: `COMMIT_LA` (op 37) certifies, applies and records the decision at the primary participant in one durable transaction; delta writes skip the read round, the secondary `COMMIT` is pipelined, and table-4 abort tombstones reject a late `PREPARE` or `COMMIT_LA` after recovery or the reaper aborted it.
- **Paged online moves and follower rejoin**: `PAGE` / `IMPORT_PAGE` / `FREEZE` / `MIG_COMMIT` (ops 51-54) copy a range in cursor pages with a dirty-key tracker and then a delta, verified by `(rows, KV sum)` checksums. `REJOIN` (59) pins a primary snapshot and pages tables 1..4, `INSTALL` (61) wipes and installs it on the follower (sequence `0` until done), then the primary replays its WAL tail and attaches the follower. `AGED` (60) lists aged in-doubt prepares for `dist-alnr-reap-online`.
- **Keep-alive mTLS pool (`acr_alnr_client.aln`, 318 LOC, opt-in)**: one TLS 1.3 session per slot, pinned to the server's Ed25519 key and authenticated once with the client PSK (the `acr_mtls` proof), reused for request frames and `OP_PIPELINE` batches. Only requests that provably did not execute reconnect and retry. It removes the per-exchange handshake measured by the Wave 11 mTLS arm: at 1 client with `fsync`, `2,247.2 TPS` vs `426.5 TPS` for a fresh handshake per transfer in the same run.
- Modeled in `AlienDbSafety.lean` section 31 (durable read boundary, held-reply release, `COMMIT_LA` fencing, paged copy conservation, `INSTALL` promotion safety, exact-once TLS close); verified live by `tests/db/w12_dist_rejoin_mtls_test.aln` and the Cycle 8 swarm.

### 3.11 Async Fast Path, Rolling Membership & Distributed AQL Pushdown (Wave 13)
- **Async fast path**: on the buffered tier a primary without followers serves each batch directly. Every write is planned against the committed snapshot, executed once and appended to the buffered WAL, then answered at once; the gather, virtual replanning and commit window of the group-commit path are skipped. The `fsync` tier keeps the coalesced group commit and acknowledges only after the covering `fdatasync`.
- **Durable membership (table 6)**: `(epoch, replica count, replica ports)`. `ADD_REPLICA` (62) and `REMOVE_REPLICA` (63) are replicated, epoch-fenced writes: one applies only at the expected epoch and only when the result is the current set plus or minus the target. It commits with a strict majority and immediately becomes the quorum base. The primary attaches, and streams snapshots to, member ports only.
- **Snapshot-stream rejoin**: `SNAP_CHUNK` (64) pages tables 1-4 and 6 of a pinned snapshot in chunks of at most 64 KiB of entries, each with a CRC32C that the follower verifies before an idempotent install. The ownership row with the snapshot seq lands last, and the WAL tail replay then attaches the follower, so a replica past the 4,096-entry replication log catches up without ever being promotable while half-installed.
- **Distributed AQL (`acr_dist_aql_alnr.aln` + `acr_dist_aql_push.aln`, opt-in)**: `SCAN_FILTER` (65), `AGG` (66) and `TOPK` (67) evaluate typed `AqlPred` predicates over a shard's owned KV rows. The coordinator merges scans in pk order, combines `GROUP BY` bucket partials with exact 61-bit sums, k-way merges top-k lists (pk breaks ties) and fuses several pushed-down rankings with RRF. Every query shape equals the single-node `aql` answer. Shard client actors hold keep-alive plaintext or mTLS connections; the mTLS front end runs inside each shard process (TLS 1.3, pinned Ed25519 key, `acr_alnr_client` PSK proof) and relays frames to the node over loopback.
- The search sidecars moved to `acr_dist_alnr_side.aln` (pure) to keep the node at 1,753 LOC; verified live by `tests/db/w13_dist_aql_membership_test.aln`.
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
1. Write full immutable snapshot at LSN `C` to `ckpt.<E+1>.adbc` (carrying `db_uuid, epoch=E+1, ckpt_lsn=C, ckpt_tx_id=T`, CRC32C footer).
2. Create successor WAL `wal.<E+1>.adbw` containing its valid 36-byte header (`db_uuid, epoch=E+1`, header CRC32C).
3. In Tier 2: `fdatasync(ckpt.<E+1>.adbc)`, `fdatasync(wal.<E+1>.adbw)`, and `fsync(dir)`.
4. Write `MANIFEST.tmp` pointing to `(db_uuid, epoch=E+1, ckpt_lsn=C, ckpt_tx_id=T)`, `fdatasync` (Tier 2), atomically `sys-rename("MANIFEST.tmp", "MANIFEST")`, `fsync(dir)` (Tier 2).
5. Resume writer appending to `wal.<E+1>.adbw` (starting at LSN `C + 1`).
6. Only *after* Step 4 succeeds, garbage-collect `ckpt.<E>.adbc` and `wal.<E>.adbw`.
7. A failed `sys-rename` (reported as `nil`, never as a raise) is resolved by reading `MANIFEST` back: epoch `E` with `MANIFEST.tmp` still present is a definite abort (the writer keeps appending to `wal.<E>.adbw`), epoch `E+1` means the rename landed and Step 4 continues with `fsync(dir)`, and anything else, like any failure after the rename, leaves the writer `FENCED` with every epoch file kept, so recovery uses whichever epoch `MANIFEST` durably names. A `FENCED` writer refuses checkpoints like every other write, and a torn-tail rollover that ends `FENCED` fails the open rather than returning the fenced handle.

**Post-Torn-Tail Recovery Rollover Rule (CRITICAL for Tier 1)**:
- Whenever recovery recovers cleanly at `last_valid_offset < file_size` (discarding an uncommitted torn EOF tail), the engine **MUST NOT append new frames after those torn bytes**. Before opening the writer:
  - In **Tier 2**, call `fd-ftruncate` on `wal.<E>.adbw` at `last_valid_offset` + `fd-fdatasync` (both builtins landed in M1; see §4.3).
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

| Tier | Sync Boundary | Crash Guarantee | Target Availability |
|---|---|---|---|
| **Tier 0 (`:memory`)** | None (in-memory MVCC) | Volatile | All targets (Linux x64/A64, iOS, macOS, Android, Win64, Wasm32); **Prototype** |
| **Tier 1 (`:wal-buffered`)** | `append-file` WAL + atomic manifest `sys-rename` (no kernel `fdatasync` / `dir-fsync`; post-torn-tail rollover `E -> E+1`) | **Process-crash safe** (OS page cache preserves written frames after app crash); **NOT power-loss safe** | Linux x64/A64, macOS, iOS, Android (stock & ACR dirty-I/O); **Prototype** |
| **Tier 2 (`:wal-sync`)** | Kernel `fd-pwrite-u8` + `fd-fallocate-keep-size` + `fd-fdatasync` + `fd-fsync-dir` + `fd-ftruncate` + `fd-flock` + SSE4.2 HW `crc32c` + persistent mapped `io_uring` rings (`uring-open`/`uring-ring-*`) | **Full power-loss & crash safe** (only acknowledges commit after WAL range synced; `483 ms` single-txn / `14.7 ms` group-commit) | **Implemented**: Linux x86-64 & AArch64 (`io_uring` + `pwrite64` fallback), Apple PAL (`-ENOSYS` Tier 1 fallback), Android 15 AArch64 (`4.09 ms` `fdatasync`) |
| **Tier 2.5 (`Tier25Db`)** | Automatic hot->cold `ACOL` mmap columnar segments (`fd-mmap-ro` + `S_IFREG` + EOF guard + zone maps), `ACZ4` LZ4 checkpoints (>5x ratio), `ADLT` incremental deltas, async ACR compactor | **Larger-than-RAM crash-safe** (`ACZ4` + `ADLT` chain + WAL replay; `1.03 ms` selective scan over 2M cold rows in `3.19 MB` peak live GC heap) | **Implemented**: `lib/exp/db/tier25.aln` + `lib/exp/db/tier25_auto.aln` |

**Implemented Shared Runtime Builtins (`src/xa_air_rt_w1_fd.aln`, `src/xa_air_rt_w1_uring.aln`, `src/xa_air_rt_w1_data*.aln`)**:
- **15 fd syscalls**: `fd-open` (`O_CLOEXEC`), `fd-close`, `fd-size`, `fd-pread`, `fd-pwrite`, `fd-write-append`, `fd-pread-u8`, `fd-pwrite-u8`, `fd-pwrite-u8-slice`, `fd-fdatasync`, `fd-ftruncate`, `fd-fallocate`, `fd-fallocate-keep-size`, `fd-fsync-dir`, `fd-flock` (with descriptor range checks `0..2^31-1`).
- **2 pure HW CRC32C builtins**: `crc32c-u8-vec` and `crc32c-str` (`--caps none`, SSE4.2 `crc32q`/`crc32b` `17 ns`/128 B + Slicing-by-4 AArch64/Wasm fallback).
- **7 read-only `mmap` handles**: `fd-mmap-ro` (256-slot spinlock-protected `rt_mmap_tab` with monotonic generation handles, `S_IFREG` + `fstat` EOF guard), `fd-munmap`, `fd-mmap-len`, `fd-mmap-read-{u8,i64,i64-vec,f64-vec}`.
- **7 `io_uring` batch & persistent ring handles**: `uring-probe`, `uring-batch-pwrite-sync`, `uring-batch-pread-u8`, plus 64-slot `rt_uring_tab` (`uring-open`, `uring-close`, `uring-ring-pwrite-sync`, `uring-ring-pread-u8`).
- **8 pure SIMD vector & beam builtins**: `f32-vec-dot-{batch,rows,at}`, `f64-beam-{reset,merge,pop,sort}`, `f32-beam-step`, `f32-vec-rng-select` powering `lib/exp/db/vector.aln` (HNSW/IVF-SQ8/Flat beating C++ `hnswlib` v0.8.0 and 38x-46x DuckDB).

### 4.4 Variable-Schema Larger-than-RAM Tables (`pager_schema.aln`, Wave 10)
`exp.db.pager` stores fixed 8-byte keys and values in 4 KiB `APG1` pages; `exp.db.pager_schema` (`!fs !fs-ro !try`, 1,472 LOC) layers typed, variable-width rows and secondary indexes on top without a second WAL:
- **Files per table directory**: `pager.db` / `pager.wal` (one pager B+Tree holding the primary index and every secondary index, so all of them commit atomically through one WAL), `heap.dat` (the row heap) and `schema.aps` (columns and indexes, written atomically).
- **Heap**: append-only 4 KiB pages of `[u32 len][u32 CRC32C][i64 pk][row bytes]` records; a record never straddles a page boundary unless it is larger than a page (the gap is zero padding, so the heap tail is always the file size). Row bytes are a `u16` value count followed by tagged values (`0` null, `1` `i64`, `2` `f64`, `3` `str`, `4` false, `5` true, `6` `jsonb`).
- **Keys**: primary entries map `pk` (`0 <= pk < 2^31`) to `loc = heap_offset * 2^16 + record_length`; secondary slot `s` (1..7) entries map `s * 2^57 + prefix * 2^31 + pk` to the same `loc`, where `prefix` is a 26-bit order-preserving prefix of the column value (exact for `i64` in `[-2^25, 2^25)` and for `bool`).
- **Lookup soundness**: every secondary candidate is re-checked: its `loc` must still be the pk's current `loc` (so entries left by an overwrite or delete never match), and an inexact prefix bucket compares the stored value itself. This re-check is why RocksDB led 10M-row secondary lookups in Wave 10; Wave 11 covering indexes skip it (§6.1).
- **Crash ordering**: heap writes always reach the OS before the WAL, and in sync mode the heap is `fdatasync`ed before the WAL commit; every update orders its steps (new index entries, then the pk entry, then removal of old entries) so any durable WAL prefix, including one an eviction wrote early, leaves only entries the `loc` check filters. Close and reopen recovers the last `pschema-commit`; an `ENOSYS` append falls back like the rest of the storage layer.
- **Pager floors it relies on**: key-sorted `pager-update-batch` (one leaf locate per run from a cached parent, last write wins) and cascading redistribution through one or two full neighbours before a split (random-insert fill about 89% to 93%, 1M rows 4,524 to 4,297 pages). Lean section 23 models the `APG1` leaf packing, the redistribution invariants and the heap + index update coherence.
- **Covering indexes and mmap mode (Wave 11-2)**: `pschema-add-covering-index` keeps an index exact under every put, batch (overwrites and repeated pks) and delete, so queries skip the per-candidate primary lookup; crash safety comes from a dirty marker (pager key `-1`) staged before the first change after each commit and reset at every commit point, and an open that recovers it set rebuilds the covering slots. `pschema-open-mmap` reads through `exp.db.pager_mmap` (resident frames first, then a CRC32C-swept read-only mapping of `pager.db`, plus a `heap.dat` mapping), falling back to the pool where `fd-mmap-ro` fails. At 10M rows the 16 MiB pool sweeps RocksDB 5/5 (index equality `305.6` vs `457.1 ms`, range `46.0` vs `131.4 ms`) and mmap mode beats LMDB on index and scan reads ([User Guide, W11-2](ALIEN-DB-GUIDE.md#w11-2-10m-row-pager_schema--opt-in-mmap-vs-rocksdb--lmdb)).

### 4.5 3-Tier `WalWriter` Durability Contract (`wal.aln`, Wave 11)
`wal.aln` keeps its pure codec and replay FSM and adds a positional `WalWriter` (with the `WalDb` handle built on it) whose `WalSyncMode` states exactly what an acknowledgement means:
- **`WalSyncUnbuffered`**: one positional `pwrite` per commit; survives `SIGKILL`, not power loss (the LevelDB 1.23 `sync=false` contract).
- **`WalSyncBuffered`** (opt-in): a 32 KiB userspace buffer flushed when full, on a `sync=true` override, on flush, checkpoint and close; up to 32 KiB of acknowledged commits may be lost on `SIGKILL`.
- **`WalSyncAlways`**: `pwrite` + `fdatasync` per commit; power-loss durable (the LevelDB 1.23 `sync=true` contract).
- **Fencing**: every operation returns `WalWriteOk` or `WalWriteErr` carrying a fenced writer; generation-tagged tokens stop a stale handle from writing after a fence, and a failed checkpoint fences the handle so neither a retry nor close can write past it. Token fencing and the O(N) bulk `OrdTree` ingest of `store.aln` are modeled in `AlienDbSafety.lean` section 25; `tests/db/w11_wal_buf_test.aln` covers every tier.

### 4.6 Current `--acr` Compiler Constraints (Honest Boundary)
Today `--acr` fails closed on CLI `--caps <restrictive>`, `--check-contracts`, and in-process `xa-jit-sandbox` (`docs/ACR.md`).
- **Prototype**: All pure `lib/exp/db/*.aln` core modules and user `(deftxn ...)` modules are verified in CI/tests with `--caps none --strict-types --verify-native --verify`. The `--acr` binary imports the exact same verified pure modules (and Alien's compiler still checks per-function effect purity inside `--acr`). Dynamic queries run as data-defined AQL plans (`aq/aql-run`).
- **Phase 1**: Lift CLI `--check-contracts` and per-module `--caps` enforcement under `--acr`, and add bounded out-of-process / worker JIT compilation for dynamic AQL plans if needed.


### 4.7 Opt-In Fast KV WAL, Inline Leaves & Gap Leaves (Wave 12)
- **`wal_fast.aln` (319 LOC, core, opt-in to use)**: an `ADBW/KV v1` log separate from the relational WAL: a 24-byte header (magic, base LSN, checkpoint count, CRC32C) and fixed 48-byte records (magic, LSN, PK, three signed 61-bit values, CRC32C) at `24 + 48 * n`. One owner threads an affine `!u8-vec` (frame scratch plus a dense key index) through every put, so a commit does no hashing, allocation or schema check. `FastUnbuffered` (positional write before ack), `FastSync` (plus `fdatasync`) and opt-in `FastBuffered` (up to 32 KiB in userspace) state the guarantee. A final record of at most 48 bytes that fails its CRC is a torn tail; any other corruption fails closed; uncertain I/O fences every alias; generation-tagged one-shot tokens defeat fd reuse; checkpoints use temp file, `rename` and directory `fsync`. Modeled in Lean section 29.
- **Inline tables (`pager_inline.aln`, 228 LOC)**: rows whose compact encoding is at most 64 bytes live in the primary B+Tree (pk owns pager keys `pk * 32 .. pk * 32 + 31`, slot 31 the head word); larger rows overflow to `heap.dat`. Updates write new data words into slots disjoint from the old row before the head, so any crash prefix keeps a whole row, and index entries of inline tables are kept exact (dirty-marker rebuild at open).
- **Gap leaves (`pager_gap.aln`, 222 LOC)**: the in-page layout of `pager.aln` plus a frame-local leaf gap at the insert cursor, encoded in the leaf's otherwise unused header word `w5` while in the pool. The gap is closed before any image, eviction, scan, batch, delete, split, sibling shift or layered reader sees the leaf. Sorted batches skip the radix sort, appends past a leaf's last key are WAL-logged as one bulk record, and sequential appends split without moving entries.
- **`pager_schema_jsonb.aln` (53 LOC, opt-in)**: the core `pager_schema` stores `jsonb` values as raw `DbBytes`; AJNB validation lives here so tables without JSON do not link `exp.db.jsonb`.
---

## 5. Formal Verification & Deterministic Simulation Matrix

| Property / Component | Verification Method | Exact Scope & Abstraction Boundary |
|---|---|---|
| **User `(deftxn)` / `(deftable)` row & scalar invariants** | **Mechanically extracted** (`--verify-native` & Lean 4 `--verify`, `0 sorry`) | Extracted directly from macro-expanded pure Alien functions (scalar/row refinements like `balance >= 0`, bounds, checked transfer conservation). Whole-table quantified invariants over maps are NOT claimed for automatic extraction. |
| **WAL Crash-Recovery Atomicity** (`AlienDbSafety.lean`) | **Hand-modeled Lean 4** (`0 sorry`, sealed `--verify-acr-file` gate) | Abstract frame-list transition system parameterized on an opaque integrity predicate `ValidFrame`. Proves exact recovery of last complete `TXN_COMMIT` prefix under arbitrary tail truncation and non-interleaved FSM transitions; includes non-vacuity witnesses. Byte-level LE framing, `header_crc32c`, and corrupted-length rejection are bridged via conformance tests and `ChaosDisk` fuzzing. |
| **MVCC Snapshot Isolation & True SSI** (`AlienDbSafety.lean`) | **Hand-modeled Lean 4** (`0 sorry`, 0 custom axioms, Lean 4.36.0: 256 sealed public theorems with `#print axioms` audits plus 107 private helper lemmas in `AlienDbSafety.lean`; 266 public proofs with the 10 `--verify` contracts) | Models `DbSnap` as abstract `Nat -> Option Row` (explicit assumption: Alien's 32-way HAMT implements finite-map semantics; tested by differential property checks). Proves snapshot immutability, monotonic reads (`tx_id <= snap_v`), First-Committer-Wins write-write conflict soundness for SI, and (landed in M4) 18 Cahill et al. True SSI theorems covering rw-antidependency pivot aborts, write-skew prevention, read-only optimization, phantom-range locks, and sticky-GC safety. |
| **Secondary Index Coherence** (`AlienDbSafety.lean`) | **Hand-modeled Lean 4** (`0 sorry`) | Proves `(k, pk) ∈ idx ⇔ table[pk] = Some r ∧ key(r) = k` across insert, update, delete, and atomic root commit. All prototype authoritative indexes commit synchronously in `DbSnap`. |
| **Relational Rewrite Soundness** (`AlienDbSafety.lean`) | **Hand-modeled Lean 4** (`0 sorry`) | Proves `Filter p1 (Filter p2 r) = Filter (p1 ∧ p2) r`, `Filter` commutation (for pure total predicates), and `IndexSeek` equivalence under index coherence over finite sets/lists (explicitly scoped to pure total predicates without `ORDER BY`/`LIMIT`/float NaN). |
| **Raft & CRDT Protocols** | **Existing Lean 4 proofs** (`RaftSafety.lean`, `CrdtSec.lean`, `0 sorry`) | Existing repo proofs covering Raft Figure 8 / log matching / snapshots and CRDT SEC. Database-level apply-index persistence, dedup snapshot state, and ReadIndex wait-for-apply are tested in `tests/db/`. |
| **AlienGraph Safety** (`AlienDbSafety.lean`) | **Hand-modeled Lean 4** (`0 sorry`) | Proves exact `edge_count` cardinality on add, overwrite, and delete, atomic same-shard bidirectional inverse symmetry for both distinct and self-inverse types, and post-invalidation read-through freshness (with versioned refill fencing). |
| **Wave 9 Joins, Distributed SSI & Range Merges** (`AlienDbSafety.lean`) | **Hand-modeled Lean 4** (`0 sorry`) | Broadcast left join equals the global left join and pads unmatched rows with exact `NULL`s; distributed SSI lifts local rw-antidependencies to the global graph, aborts cross-shard pivots, makes cross-shard write skew impossible and never aborts transactions on disjoint shards (and shows a local-only check is insufficient); live range merges conserve every key. |
| **Wave 10 AlienQL, Group-Commit & Pager Proofs** (`AlienDbSafety.lean` sections 16-23) | **Hand-modeled Lean 4** (`0 sorry`) | Distributed scatter-gather top-k merge equivalence; co-located and broadcast join equivalence; distributed cross-shard SSI certifier safety; elastic shard merge and auto-rebalance linearizability; `cidx` order-preserving, injective, NUL-free key encoding with IEEE-754 sign-flip float order; `aql` hash / sort-merge / nested-loop join equivalence, filter and projection laws, `colSumGe` pushdown and aggregate shard homomorphism, materialized-view staleness and refresh idempotence; `ADBW` v1 group-commit framing, all-or-nothing group durability, torn-tail prefix recovery and transfer conservation; `APG1` leaf packing, cascading redistribution and `pager_schema` heap + index update coherence. |
| **Wave 11 Pipeline, WAL, Distributed, Optimizer & Branching Proofs** (`AlienDbSafety.lean` sections 24-28, 40 theorems) | **Hand-modeled Lean 4** (`0 sorry`) | Coalesced `ALNR` v1 group commit and `OP_PIPELINE` fencing (8); generation-tagged `WalWriter` token fencing and O(N) bulk `OrdTree` ingest (8); multi-process distributed `ALNR` 2PC recovery and quorum safety (8); cost-based `aql_opt` plan equivalence (7); O(1) CoW branching, 3-way merge and reactive stream delta soundness (9). Wave 11 totals: **212** sealed public theorems (86 private lemmas) + **10** `--verify` = **222** public proofs. |
| **Wave 12 Fast WAL, GIN, Distributed, Agent Memory, HTAP & Import-Gate Proofs** (`AlienDbSafety.lean` sections 29-33, 44 theorems) | **Hand-modeled Lean 4** (`0 sorry`, 0 custom axioms, Lean 4.36.0) | `wal_fast` positional framing, durable-before-visible `FastSync`, I/O fencing, one-shot token retirement, torn-tail truncation vs fail-closed corruption and atomic checkpoint (9, plus 5 private lemmas); `jsonb_gin` posting monotonicity, zero false negatives and positives, exact containment, snapshot isolation on put / delete and covering-tuple injectivity up to numeric canonicalization (9, plus 15); distributed pipelined group commit, `COMMIT_LA` fencing, paged copy conservation, `INSTALL` promotion and exact-once TLS close (9); `ai_memory` scope isolation, decay monotonicity, strict ranking order and episode fork / merge, plus `dw_live_bridge` partition cover and `COUNT` / `SUM` parity (9, plus 1); closed-allowlist import closure, heavy-module unreachability, `acr_net` isolation and affine Wasm staging bounds and atomicity (8). Totals: **256** sealed public theorems (107 private lemmas, 363 total) + **10** `--verify` = **266** public proofs. |
| **Wave 12 Cycle 8 Property, Differential & Chaos Swarm** | **Property, differential & live chaos testing** (`tests/db/w12_chaos_c8_test.aln`) | **2,500/2,500 trials, 0 failures**: 500 `wal_fast` (modes, checkpoints, torn tails, token fencing, reopen), 600 `jsonb_gin` against a `jsonb-contains?` oracle plus covering-tuple equality, 500 `ai_memory` against a brute-force oracle (recall, isolation, decay, episodes, time travel), 500 `dw_live_bridge` micro-batches against a full `dw-db-ingest-snap` rebuild, and 400 live multi-process `acr_dist_alnr` trials (2PC, reaper, paged split / merge, keep-alive mTLS pool with FD stability) plus `embed_lite_wasm` / `embed_wasm` staging atomicity. |
| **Wave 11 Cycle 7 Property, Differential & Chaos Swarm** | **Property, differential & live chaos testing** (`tests/db/w11_chaos_c7_test.aln`) | **2,000/2,000 trials, 0 failures**: 500 `aql_opt` plans vs a brute-force scan oracle, 400 branching / time-travel / diff / 3-way merge trials, 400 bulk `OrdTree` ingest trials, 400 3-tier `WalWriter` fencing, checkpoint and torn-tail trials, and 300 live trials (200 `acr_aql_stream` row / `COUNT` / `SUM` subscriber schedules and 100 `acr_dist_alnr` trials on a 2-shard x 3-replica, 6-process loopback TCP cluster). |
| **Wave 10 Cycle 6 AQL Property & Chaos Swarm** | **Property, differential & chaos fuzzing** (`tests/db/w10_aql_chaos_c6_test.aln`) | **1,600/1,600 trials, 0 failures**: 500 `cidx` ordering / NUL-freedom / `-0.0 == +0.0` / prefix and range trials, 500 `aql` differential trials (hash == sort-merge == nested-loop joins, aggregates, windows, materialized views), 300 `acr_dist_aql` SSI and split / merge schedules, 300 adversarial pager / WAL / JSONB / FTS / HNSW inputs. |
| **AlienQL Suites & Chaos (Waves 9-10)** | **Differential & metamorphic testing** (`tests/db/aql_engine_w10_test.aln`, `tests/db/acr_dist_aql_w10_test.aln`, `tests/db/w9_chaos_suite_test.aln`) | Hash vs sort-merge join multiset equality, SIMD vs scalar vs index aggregate parity, 8-shard vs single-snapshot reference parity for ranges, aggregates, joins and BM25, Cahill SSI anomaly schedules (write skew, committed pivot, write-write), **600/600** corruption and torn-frame cases and **500/500** SSI chaos schedules. |
| **Disk / Power-Loss / Partition Faults** | **Deterministic Simulation** (`acr_chaos` + `ChaosDisk` + `ALIEN_ACR_SIM_SEED`) | Models separate volatile write buffer, synced file bytes, and synced directory metadata (`rename` reordering on unsynced dir, short writes, mid-write `EIO`/`ENOSPC`, corrupted `payload_len` followed by valid commits, byte & 512B/4KiB sector-torn tails, bit flips, epoch-rollover crash cuts, Raft partitions) with deterministic replay and `chaos-shrink`. |

---

## 6. Benchmarking Methodology & Honest Comparison Rules

All benchmarks run on quiet hardware with alternating arm order, explicit warmup, verified output checksums, p50/p99 latency, throughput, peak RSS, and bytes written. Speedup goals are **hypotheses to be measured**, never pre-claimed:

| Workload | Baseline Arms (C `-O3`) | AlienDB Arms | Matched Conditions |
|---|---|---|---|
| **W1: Point PK Lookup (100k ops)** | SQLite3 3.46.1 (`:memory:` & warm-cache WAL, prepared stmt), LMDB | AlienDB compiled PK HAMT lookup (embedded) | Warm cache, identical 100k keys & checksums |
| **W2: Secondary Index Lookup (50k ops)** | SQLite3 3.46.1 (`:memory:` & warm WAL, indexed prepared stmt) | AlienDB compiled hash/ordered index lookup | Identical cardinality & result counts |
| **W3: Range Scan & Numeric Aggregation (100k rows)** | SQLite3 3.46.1 (`:memory:` & warm WAL); notes columnar vs row format clearly | AlienDB row scan AND AlienDB `ColSegment` SIMD scan (**reporting both warm-segment and build+scan cost**) | Identical predicates, deterministic sums |
| **W4: Transactional Writes + WAL (10k txns, single & batched)** | SQLite3 3.46.1 (`:memory:`, WAL `synchronous=OFF`, WAL `synchronous=NORMAL`) | AlienDB Tier 0 (`:memory`) & Tier 1 (`:wal-buffered`), **including index + optional segment maintenance** | Exact matched sync boundary disclosed per row |
| **W5: Concurrent Sharded OLTP (8 shards x actors)** | 1-file SQLite3 AND **8-file partitioned SQLite3 / LMDB** | 8-shard ACR `DbCluster` actors | Same total keyspace & op mix; compares both single-instance and partitioned baselines |
| **W6: Query-Dispatch Microbenchmark (Native vs AQL pipeline)** | AlienDB `aql.aln` typed filter + checked `SUM` pipeline | AlienDB `defquery` compiled native column loop | Quantifies typed-plan dispatch and row-vector overhead on the same engine |
| **W7: AlienGraph (Objects, `edge_range`, `edge_count`, 2-Hop, Inverses, 2-Tier Cache)** | C `-O3` SQLite3 AlienGraph relational schema (`graph_objects` + `graph_edges` indexed on `(id1, atype, time DESC, id2 DESC)`) | AlienDB `graph.aln` native graph store + ACR 2-tier `GraphLeader`/`GraphFollower` cluster | Identical 50k nodes, 250k bidirectional edges, exact result checksums |

### 6.1 Wave 12 Verified Results (Summary)

<p align="center">
  <img src="assets/aliendb-bench.svg" alt="AlienDB Wave 12 benchmark scorecard: LevelDB WAL, SQLite JSONB GIN, RocksDB and LMDB pager, distributed ALNR group commit, keep-alive mTLS pool, sql.js host-row staging, agent memory and HTAP, PostgreSQL 17.2" width="600">
</p>

Full tables with methodology, every arm and honest gaps live in the [User Guide, section 11](ALIEN-DB-GUIDE.md#11-head-to-head-benchmarks-7-databases--mobile-hardware); every number below comes from `bench/db/results_*.json`. Ratios are OSS time (or TPS) over AlienDB's.

| Workload (source JSON) | AlienDB (AlienQL) | Strongest OSS arm | Result |
|---|---:|---:|---|
| `ALNR` v1 TPCB vs PostgreSQL 17.2, `fsync` + `async`, 1/4/8/16 clients, 72 verified trials (`results_alnr_vs_pg17`) | **14,322.9 TPS** at 16c `fsync`, **84,579.2** at 16c `async` | PL/pgSQL 8,992.3 / 78,129.2; SQL 8,358.4 / 45,686.6 TPS | **8/8** vs both arms (1.08x-1.90x PL/pgSQL, 1.52x-5.85x SQL) |
| `ALNR` `OP_PIPELINE` (8c x 16 tx) / mTLS per-exchange handshake (`results_alnr_vs_pg17`) | 25,111.7 / 466.9 TPS `fsync` | -- | Reported separately, no PostgreSQL counterpart |
| 10M `pager_schema`, 16 MiB pool + covering index: load / get / eq / range / scan (`results_pager_w11`, `wave_12_2`) | **4,131.6 / 3,916.7 / 320.2 / 49.3 / 46.0 ms** | RocksDB 9.7.3 10,322.9 / 5,796.1 / 502.7 / 139.8 / 155.2 ms | **5/5** (1.48x-3.38x), load 32% below Wave 11, `171 MiB` VmHWM |
| 10M opt-in inline tables + mmap: load / get / eq / range / scan (`wave_12_2`) | 5,839.0 / **1,111.4 / 106.4 / 20.5 / 27.4 ms** | LMDB 0.9.33 **2,665.7** / 1,125.8 / 140.4 / 26.7 / 29.7 ms | **4/5**, `626` vs `647 MiB` VmHWM; LMDB wins load (no WAL) |
| 1M pager, 16 MiB pool, batch path: load / get / scan / update (`wave_12_2`) | **800.1 / 428.3 / 10.4 / 127.3 ms** | RocksDB 807.9 load, LMDB 699.1 get / 23.2 scan, RocksDB 164.8 update | **4/4** vs the best of RocksDB, LMDB, SQLite3 |
| 1M single-row `pager-put` load (`wave_12_2`) | 991.3 ms | RocksDB 9.7.3 **807.9 ms** | RocksDB wins; `pager_gap` cuts clustered single puts from 7.39 G to 6.68 G instructions |
| W4b 2k commits, `SIGKILL`-safe (`results_wal_w11`, W12-1) | **2.021 ms** `wal_fast` unbuffered; relational `WalSyncUnbuffered` 3.763 ms | LevelDB 1.23 `sync=false` 2.561 ms | `wal_fast` wins 1.27x; relational loses (0.68x) |
| W4b 2k commits, power-loss durable (`results_wal_w11`, W12-1) | **556.2 ms** `wal_fast`, **589.8 ms** relational `fdatasync` | LevelDB 1.23 `sync=true` 615.8 ms | Win 1.11x / 1.04x |
| `jsonb_gin` nested `@>` / array `@>` / covering tuple, 10k docs (`results_jsonb_w12`) | **734 / 1,349 / 341 ns** (`44 ns` prepared key) | SQLite 3.54.1 1,636 / 3,150 ns (index + `json_tree`), 508 ns covering expression index | **3/3**; the nested-specific covering index (508 ns) beats GIN on nested `@>` |
| Lite profiles, `gzip -9 -n` (`results_lite_sizes_w12`) | `embed_lite_wasm` **115.4 KiB**; `aql` core ELF **276.2 KiB**; `embed_lite_c` **198.8 KiB** arm64 Darwin | `embed_wasm` 186.9 KiB; `aql_multi` 526.8 KiB; `embed_wasm` 211.1 KiB | 38.24% / 47.58% / 5.79% smaller (same-project baselines) |
| `wasm32` vs `sql.js`, Node 24.19 / Bun 1.3.11 (`results_edge_w10`, W12-4) | 50k PK **9.869 / 13.935 ms**, `194,399 B` gzip, cold start **4.315 / 34.029 ms** | `sql.js` 473.240 / 770.069 ms, `360,275 B`, 12.641 / 54.830 ms | Size, cold start, every lookup and aggregate row; packed build loses on Node (17.089 vs 10.398 ms) |
| `embed_wasm_host_rows` 10k per-row JS inserts, Bun / Node (`results_edge_w10`) | **14.198** / 13.509 ms | `sql.js` 16.265 / **12.824 ms** | Bun 1.15x; Node 0.95x |
| Distributed `ALNR` group commit, `fsync` (`results_dist_alnr_w11`, W12-3) | 2PC **13,048.4** (1x1) to 4,053.4 (8x1) committed/s; point 23,193.7-28,920.3 ops/s | Wave 11 baseline 1,313.4-1,666.6 2PC/s, 5,637.7-14,247.2 point ops/s | 2PC 2.43x-9.93x, point 1.80x-4.11x; `async` point 0.77x-0.84x |
| Distributed `ALNR` async fast path (`results_dist_alnr_w11` `wave_13_3`, W13-3) | `async` point **203,684.2** (8x1) and 90,859.6-173,379.0 ops/s (1x1-4x1); `fsync` 1x1 point 34,574.2, 2PC 15,423.2 committed/s | Wave 12 `async` point 74,340.1-164,475.4 ops/s | `async` point 1.21x-1.23x over W12 (0.94x-1.04x of W11); `fsync` 1.00x-1.49x point |
| Distributed AQL pushdown, 40k rows, 1 vs 8 shards (`results_dist_aql_w13`) | scan **683.1**, `GROUP BY` **361.1**, top-10 **782.7**, RRF **464.6** q/s on 8 shards; every result equal to the single-node `aql` answer | Same queries on 1 shard: 63.7 / 35.5 / 56.0 / 30.6 q/s | 10.2x-15.2x (all shards on one host) |
| Keep-alive mTLS pool, `fsync` 1 / 4 / 8 clients (`results_mtls_pool_w12`) | **2,247.2 / 4,264.1 / 9,017.5 TPS**; 15,534.3 pipelined | Fresh handshake 426.5 / 1,550.4 / 2,409.1 TPS | 5.27x at 1 client (same-project baseline) |
| `ai_memory` 20k rows / `dw_live_bridge` 1,000 mutations into 100k rows (`results_aimem_htap_w12`) | Recall@10 **100%**, **3,294 QPS**, p50 302 µs, fork **12.89 ns** / **0.675 ms** | Exhaustive ranking 1,471 µs per query / full snapshot ingest 161.4 ms | 239x vs full rebuild (same-engine baselines) |
| Push streams vs PostgreSQL 17.2 `LISTEN/NOTIFY` + re-query, request to delivery p50 (`results_opt_stream_w11`) | **348 / 475 / 889 µs** at 1 / 4 / 16 subscribers | PG 17.2 531 / 781 / 2,137 µs | 1.53x-2.40x |
| `aql_opt` PK plan vs scan / chosen vs bad join order; `branch-fork` (`results_opt_stream_w11`) | **94.2 ns** / **39,687 ns**; **7.36 ns** fork at 100k rows | Same engine: 26,678,208 / 20,463,873 ns | 283,228x / 515.6x (same-engine baselines) |
| JSONB path-expression equality / 10-key range (Wave 10) | **317 / 1,074 ns** | SQLite 3.54.1 705 / 1,799 ns | Win 2.22x / 1.68x |

**Honest ceilings (Wave 12)**:
- **Pager**: single-row 1M `pager-put` loads trail RocksDB (`991.3` vs `807.9 ms`, the `760 ms` target was missed), LMDB wins the 10M load (`2,665.7` vs `5,839.0 ms`), the 10M inline mmap get (`1,111.4 ms`) missed its `950 ms` target, and mmap modes trade memory for speed (`626` to `906 MiB` VmHWM).
- **WAL**: `wal_fast` only covers dense fixed-width integer KV; the relational `WalSyncUnbuffered` still trails LevelDB `sync=false`.
- **JSONB**: a covering expression index specialized to one nested predicate still beats generic GIN containment.
- **Edge**: per-row JS ingest trails `sql.js` on Node, and the JS-packed full build loses on Node.
- **Distributed**: `async` point throughput fell to `0.77x-0.84x` of Wave 11, scaling stays sublinear on one host, hybrid search peaks at 4 shards, and there is no external distributed baseline.
- **Baselines**: lite sizes, the mTLS pool, `ai_memory`, `dw_live_bridge`, `aql_opt` and `branch` compare against other AlienDB paths, not external systems.

---

## 7. Modular Architecture & Phased Delivery Plan

Every `.aln` module obeys Alien's Wave R0 modularity caps (`<= 2,000 LOC/file`, `<= 150 LOC/fn`, target `<= 80-100 LOC/fn`, concise `;;` docblocks, zero em dashes, `alien-fmt --check`).

### 7.1 Module Map (67 Modules, 43,494 LOC)

The 62 Wave 12 `lib/exp/db/*.aln` modules build under `--strict-types -O2` (**62/62 PASS**) and the three Wave 13 opt-in modules (`acr_dist_alnr_side`, `acr_dist_aql_push`, `acr_dist_aql_alnr`) under `--acr --strict-types -O2`; the largest file is `wal.aln` at `1,994` LOC (cap `2,000`). There are zero SQL execution modules and zero PostgreSQL wire modules; `sql_render.aln` only renders. Per-module responsibilities are in the [User Guide module map](ALIEN-DB-GUIDE.md#2-module-map). The first four layers are the 25-module core / lite profile (16,480 LOC) checked by the import-graph gate (§2.4); the last five are the 37 opt-in modules (24,634 LOC).

| Layer | Modules (LOC) | Total |
|---|---|---:|
| **Core: pure engine** (`--caps none`) | `types` (824), `btree` (791), `cidx` (224), `store` (1,189), `dense` (139), `dsl` (194), `ssi` (638), `aql` (839), `aql_opt` (468) | 9 modules, 5,306 LOC |
| **Core: storage & durability** (`!fs !fs-ro !try`; `wal` keeps a pure codec, `pager_gap` / `pager_inline` are pure) | `wal` (1,994), `wal_fast` (319), `storage` (952), `pager` (1,945), `pager_wb` (341), `pager_gap` (222), `pager_inline` (228), `pager_mmap` (470), `pager_schema` (1,472), `pitr` (1,171) | 10 modules, 9,114 LOC |
| **Core: embedded lite** (`--lib`) | `embed_c` (261), `embed_reactive` (360), `embed_wasm_accounts` (51), `embed_lite_wasm` (401), `embed_lite_c` (261) | 5 modules, 1,334 LOC |
| **Core: network server** (`--acr`) | `acr_alnr_srv` (726) | 1 module, 726 LOC |
| **Opt-in: pure multimodal & tooling** (`--caps none`) | `aql_multi` (214), `branch` (161), `chaos_disk` (269), `sql_render` (567), `graph` (354), `graph_sql` (61), `vector` (1,598), `vector_quant` (789), `vector_1m` (870), `fts` (1,499), `fts_codec` (537), `jsonb` (1,300), `jsonb_gin` (648), `ai_memory` (401), `pitr_multi` (80) | 15 modules, 9,348 LOC |
| **Opt-in: storage extensions** (`!fs !fs-ro !try`) | `pager_schema_jsonb` (53), `tier25` (1,502), `tier25_auto` (612), `vector_1m_io` (442) | 4 modules, 2,609 LOC |
| **Opt-in: distributed ACR shells** (`--acr`) | `acr_shard` (1,137), `acr_raft_tcp` (1,399), `acr_2pc` (1,103), `acr_raft_2pc` (445), `acr_elastic` (502), `acr_cdc_durable` (413), `acr_mtls` (134), `acr_dist_aql` (1,114), `acr_dist_alnr_node` (1,753), `acr_dist_alnr_side` (121), `acr_dist_alnr` (1,009), `acr_dist_aql_push` (387), `acr_dist_aql_alnr` (540), `acr_alnr_client` (318), `acr_aql_stream` (312), `graph_acr` (751), `vector_acr` (698) | 17 modules, 12,136 LOC |
| **Opt-in: HTAP bridges** | `dw_bridge` (862), `dw_live_bridge` (289) | 2 modules, 1,151 LOC |
| **Opt-in: full embedded** (`--lib`) | `embed_wasm` (554), `embed_wasm_host_rows` (45, `--caps ffi`) | 2 modules, 599 LOC |

Wave 10 added `cidx`, `aql`, `acr_dist_aql`, `pager_schema`, `acr_alnr_srv` and `embed_wasm` (§3.6, §3.7, §4.4). Wave 11 added `pager_mmap` (§4.4), `aql_opt` and `branch` (§3.8), and `acr_dist_alnr_node`, `acr_dist_alnr` and `acr_aql_stream` (§3.9); `wal` gained the 3-tier `WalWriter` (§4.5). Wave 12 added `wal_fast`, `pager_gap`, `pager_inline` (§4.7), `pager_schema_jsonb`, `jsonb_gin`, `aql_multi`, `pitr_multi`, `graph_sql`, `ai_memory`, `dw_live_bridge`, `acr_alnr_client` (§3.10), `embed_lite_wasm`, `embed_lite_c`, `embed_wasm_accounts` and `embed_wasm_host_rows`, and drew the core / opt-in boundary (§2.4). Wave 13 added `acr_dist_alnr_side`, `acr_dist_aql_push` and `acr_dist_aql_alnr` (§3.11).

### 7.2 Milestone Table

| Milestone | Status | Modules / Deliverables | Acceptance Criteria |
|---|---|---|---|
| **M0: Prototype Core, Storage, DSL, SQL Render/Compat, ACR, AlienGraph, Lean Proofs & Benches** | **Landed** | `lib/exp/db/{types,btree,store,wal,chaos_disk,dsl,sql_render,sql_compat,storage,acr_shard,acr_pg_srv,graph,graph_acr}.aln`, `bench/verify/db/AlienDbSafety.lean`, `tests/db/*`, `bench/db/*` | All pure modules pass `--strict-types --caps none`; 10 `--verify` contracts + 38 Lean 4 theorems (`0 sorry`); 100 `ChaosDisk` crash seeds; 7-DB benchmarks beating SQLite3, LMDB, DuckDB, RocksDB, LevelDB, Valkey |
| **M1: Tier 2 Durability, Shared Storage I/O (`fd-*`/`mmap`/`io_uring`/HW CRC32C), Live TCP Raft & Real PG Interop** | **Landed** | `src/xa_air_rt_w1_{fd,uring}.aln`, `lib/exp/db/{acr_raft_tcp,acr_pg_auth,sql_exec,sql_adv}.aln`, `tests/db/{raft_tcp_test,pg_sql_test,pg_ext_r55_test,pg_real_client_test,pg8000_interop_probe.py,w51_wal_crc32c_test}.aln` | Stage-2==Stage-3 fixed point, x86-64 + AArch64 parity; Tier 2 `fdatasync` `483 ms` (beating RocksDB `514 ms` & LevelDB `566 ms`), group-commit `14.7 ms`; live 3-process `SIGKILL` TCP Raft failover; live `pg8000` 1.31.8 `17/17 PASS` across cleartext, SCRAM-SHA-256 & TLS 1.3 |
| **M2: Tier 2.5 Larger-than-RAM Storage, Zero-ETL AlienDW HTAP, Cross-Shard HA Raft-2PC, 78 Lean 4 Proofs & Diff Fuzz** | **Landed** | `lib/exp/db/{tier25,tier25_auto,dw_bridge,acr_2pc,acr_raft_2pc}.aln`, `bench/verify/db/AlienDbSafety.lean` (68 sealed theorems + 10 `--verify` = **78 total, 0 sorry**), `tests/db/{tier25_test,dw_bridge_test,jepsen_2pc_test,fullstack_tier25_raft2pc_test,sql_diff_oracle_test,fuzz_wave5_test}.aln` | 2M cold `ACOL` rows queried in `1.03 ms` (`3.19 MB` peak live GC heap); >5x `ACZ4` LZ4 + `ADLT` delta recovery; 72x-83x Zero-ETL AlienDW handoff (178k OLTP + 1.1k OLAP/s); 7 Jepsen 2PC + HA Raft-per-shard leader-kill tests; 300/300 bit-exact SQLite3 differential SQL oracle |
| **M3: Mobile Native (`--lib`) & Native SIMD Vector Search (`exp.db.vector*`)** | **Landed** | `lib/exp/db/{embed_c,embed_reactive,vector,vector_quant,vector_acr,vector_sql}.aln`, `src/xa_air_rt_w1_data*.aln` (11 pure gather-dot, fused `f32-beam-search`, and BQ1/PQ8 code-scan builtins), `tests/db/{embed_c_abi_test,embed_reactive_test,vector_test,vector_oob_test,vector_w6_test}.aln`, `bench/db/{bench_embed_c.c,bench_vector_alndb.aln,bench_vector_acr.aln,bench_vector_oss*.cpp}` | 5-target `--lib` (`214 KiB` reactive / `263 KiB` full Apple M4 Pro `.o`: **13.2x** SQLite3 W1, **33.0x** W3; Android 15 AArch64 live); pure `--caps none` HNSW beats C++ `-O3 -march=native` `hnswlib` v0.8.0 on **both** Uniform (**23,528 vs 16,866 QPS**, **956 vs 1,274 ms** build) and Clustered (**69,799 vs 48,470 QPS**, **307 vs 380 ms** build) + 100k x 128-d 1/4/8-core (**111.5k vs 83.5k** QPS clustered, **76.1k vs 62.0k** uniform) + `pgvector` SQL + live `qemu-aarch64` PASS |
| **M4: Wave 6 Production Engine - True SSI (117 Public / 139 Total Proofs), 4 KiB Paged B+Tree, BM25 FTS/JSONB, Elastic Raft Splits & Live `pgbench`** | **Landed** | `lib/exp/db/{ssi,sql_win,sql_plan,pager,fts,jsonb,acr_elastic,acr_cdc_durable,acr_mtls}.aln`, `bench/verify/db/AlienDbSafety.lean` (**107 public / 129 total theorems + 10 `--verify` = 117 public / 139 total, 0 sorry**), `tests/db/{ssi_test,sql_win_plan_test,pager_test,fts_jsonb_test,jepsen_elastic_test,pg_multi_client_test,w6_bugswarm_c1_test,w6_bugswarm_c2_test}.aln` | True Cahill et al. SSI with sticky-GC & phantom-range Lean 4 proofs; **600/600** bit-exact SQLite3 diff oracle (windows, subqueries, FK/CHECK, cost-based `EXPLAIN ANALYZE`); 1M-row 16 MiB `pager.aln` beats SQLite3 **4/4**; pure BM25 FTS beats SQLite3 FTS5 **1.51x-55.0x** + Hybrid RRF (**12.3k QPS**, **8.6k QPS** Android 15) + JSONB GIN (**162x** unidx); live Node.js 22 + `pg8000` TLS 1.3/SCRAM + per-shard group-commit `pgbench` **1,441-2,112 TPS** (**1.19x-1.82x** in-process SQLite3); online Raft shard splits, `ReadIndex` follower reads, resumable CDC + `LISTEN`/`NOTIFY` |
| **M5: Wave 7 Unified Live PG v3 Server, Zero-Copy Multi-Core Vector Slabs, B*-Redistributed Pager & Cycle 3 Fuzz Swarm** | **Landed** | `lib/exp/db/pg_w7_dispatch.aln`, `lib/exp/db/{acr_pg_srv,sql_exec,sql_adv,pager,vector,vector_acr,vector_quant,ssi,sql_win,sql_plan,fts,jsonb,acr_elastic,acr_mtls}.aln`, `tests/db/{pg_w7_unified_test.aln,pg_w7_unified_probe.py,pg_w7_unified_node.mjs,vector_w7_test.aln,pager_chaos_test.aln,w7_bugswarm_c3_test.aln}`, `bench/db/bench_vector_quant.aln` | Live PG v3.0 server wires windows, subqueries, WAL-replicated FK/CHECK, `pgvector` `<->`/`<=>`/`<#>`, BM25/hybrid FTS, `JSONB`, `EXPLAIN ANALYZE` & live 2-client `SERIALIZABLE` SSI (`40001`) (**66/66** live `pg8000` + Node.js 22 PASS, zero `pgbench` regression); zero-copy `vec-shared-pool` beats 8T `hnswlib` (**76.1k** Uniform / **111.5k** Clustered in `67.6 MB`), `>64 MiB` chunked flat+graph ACR slabs, `+52.1%` 100k BQ1; `pager.aln` beats SQLite3 **4/4** AND LMDB on scan (**13.9-16.0 ms**) & updates (**234-251 ms**), leak-free to **5M rows** + 45-check chaos suite; **19 bugs** fixed across 7 Wave 6 modules + **850-seed** fuzz suite |
| **M6: Wave 8 Pager > LMDB 4/4, Live PG Push `LISTEN`/`NOTIFY` & 1,000-Query Oracle, Distributed Multi-Shard SQL, PITR & 117 Lean 4 Proofs** | **Landed** | `lib/exp/db/{pg_w8_ext,acr_dist_sql,acr_dist_pg,pitr}.aln`, `lib/exp/db/{pager,store,acr_pg_srv,acr_shard,pg_w7_dispatch,sql_compat,sql_exec,sql_win,vector,vector_acr,vector_quant,vector_sql,tier25,acr_2pc,acr_raft_2pc,dw_bridge}.aln`, `bench/verify/db/AlienDbSafety.lean` (**107 sealed public + 10 `--verify` = 117 total, 22 private lemmas, 0 sorry**), `tests/db/{w8_wal_pager_test,pg_w8_live_test,dist_sql_test,pitr_test,w8_bugswarm_c4_test}.aln`, `bench/db/bench_dist_sql.aln` | `pager.aln` beats **both SQLite3 4/4 AND LMDB mmap 4/4** (`480-503 ms` 1M get, `11.6-12.5 ms` scan, `190-203 ms` update, `963-1,004 ms` random load + `37.5 ms` WAL-logged 1M sorted bulk load; live Android 15 `696 ms` get / `16.2 ms` scan / `47.0 ms` bulk load + `qemu-aarch64` PASS); live PG v3 transactional `LISTEN`/`NOTIFY` (`'A'` frames), `0.18-0.21 ms` HNSW / `0.25-0.30 ms` BM25 shared incremental cache (0 stale rows under 4w/4r), `RETURNING`/`ALTER TABLE`/`VIEW`/`DISTINCT ON`, **1,000/1,000** bit-exact SQLite3 oracle; distributed multi-shard SQL (`247k` reads/s, `270k` writes/s, durable 2PC, live online splits, `60/60` PASS); online hot backup + live `DiskDb` WAL archiving + exact PITR + unified vacuum (`36/36` PASS); Cycle 4 **1,560-case** fuzz swarm hardening across vector/Tier 2.5/HTAP/2PC |
| **M7: Wave 9 SQL Engine (Hash/Sort-Merge Joins, Composite Indexes, Materialized Views, `USING pager`, SQL Admin), 1M-Vector Quantization, Distributed Ranking/Joins/SSI/Merges, PG Wire Fast Paths, Pager Write Batches, `--strict-types` Sweep & Paired AlienQL vs SQL Benchmark** | **Landed** | `lib/exp/db/{sql_w9_engine,sql_cidx_core,vector_1m,vector_1m_io,acr_dist_w9,fts_codec,pager_wb,acr_pg_fast}.aln` (50 modules, 46,792 LOC, every file `<= 1,972` LOC), `bench/verify/db/AlienDbSafety.lean` (**129 sealed public theorems + 10 `--verify` = 139 public proofs, 37 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**), `tests/db/{sql_w9_engine_test,vector_w9_test,acr_dist_w9_test,pager_w9_test,pg_fast_w9_test,w9_sqlancer_fuzz_test,w9_chaos_suite_test,w9_strict_aot_test}.aln`, `tests/db/sql_diff_oracle_w9.py`, `bench/db/{bench_alienql_vs_sql,bench_vector_1m,bench_dist_w9}.aln`, `bench/db/bench_pg17_compare.py` | `INNER`/`LEFT`/`RIGHT` Hash and Sort-Merge Joins (5k x 5k in **1.92 / 2.98 ms**), IEEE-754-ordered NUL-free composite B+Tree indexes, materialized views, `CREATE TABLE ... USING pager`, `ANALYZE` / `VACUUM` / `CHECKPOINT` / `BACKUP TO`; 1M x 128-d `CompactSq8` in **133.5 MiB** (Recall@10 0.9665) and adaptive filtered HNSW (**29,789 QPS** at 1% vs `hnswlib` 451); distributed vector / FTS ranking, co-located and broadcast joins, Cahill SSI certification and live `aliendb_merge`; PG wire Describe cache + READ COMMITTED commit replay (`pgbench` 8c **88 -> 6,871 TPS** buffered; PostgreSQL 17.2 parity at 1 client with `fdatasync`); `pager-put-batch` beats RocksDB load (**777 vs 816 ms**); **1,600/1,600** SQLite oracle, **520** TLP+PQS trials, **600** corruption and **500** SSI chaos cases; **50/50** modules build with `--strict-types -O2` (48/50 also as `--acr --strict-types -O2` ELFs, the 2 C-ABI modules as stock `--strict-types` and `--acr -O2 --lib` objects); zero-clang AArch64 AOT under `qemu-aarch64`; paired AlienQL vs SQL benchmark (retired with the SQL engine in Wave 10) |
| **M8: Wave 10 AlienQL-Only Pivot (SQL Execution & PG Wire Removed; SQL Kept for Rendering)** | **Landed** | New `lib/exp/db/{cidx,aql,acr_dist_aql}.aln`; removed the 15 SQL-execution and PG-wire modules of M0-M7 (`sql_compat`, `sql_plan`, `sql_exec`, `sql_adv`, `sql_win`, `sql_w9_engine`, `sql_cidx_core`, `vector_sql`, `pg_w7_dispatch`, `pg_w8_ext`, `acr_pg_srv`, `acr_pg_fast`, `acr_dist_sql`, `acr_dist_pg`, `acr_dist_w9`) with their SQL-only tests and benchmarks; `sql_render` kept as a render-only exporter; `tier25_auto` exposes the typed `tier25-db-aql-range`; `tests/db/{aql_engine_w10_test,acr_dist_aql_w10_test}.aln` | Every remaining `lib/exp/db/*.aln` builds under `--strict-types -O2`; AQL engine, composite index, joins, windows, aggregates, materialized views and multimodal helpers pass; 8-shard distributed AQL matches a single-snapshot reference and aborts Cahill SSI anomalies; zero imports of removed modules. |
| **M9: Wave 10-A Storage Floors, `pager_schema`, `ALNR` v1 RPC, `wasm32` Edge Library, 182 Proofs & Cycle 6 Swarm** | **Landed** | New `lib/exp/db/{pager_schema,acr_alnr_srv}.aln` and the pure `embed_wasm.aln` AQL edge library; `pager.aln` / `pager_wb.aln` key-sorted `pager-update-batch` and cascading leaf redistribution; `jsonb.aln` `JsonbExprIdx`; `bench/verify/db/AlienDbSafety.lean` (**172 sealed public theorems + 10 `--verify` = 182 public proofs, 67 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{w10_storage_floors_test,acr_alnr_srv_w10_test,w10_wasm32_test,w10_aql_chaos_c6_test}.aln`; `bench/db/{bench_pager_alndb,bench_10m_pager,bench_jsonb_expr,bench_alnr_srv,bench_mobile_w10}.aln`, `bench/db/{bench_10m_oss.cpp,bench_jsonb_expr_sqlite.c,bench_alnr_vs_pg17.py,bench_wasm_vs_sqljs.mjs}`, `bench/db/{results_alnr_vs_pg17,results_edge_w10}.json` | 40 modules / 32,232 LOC, **40/40** `--strict-types -O2`; 1M-row 16 MiB pager sweeps RocksDB, LMDB and SQLite3 **4/4** (`786.6` load, `411.9` get, `9.9` scan, `118.5 ms` update); 10M `pager_schema` rows in a 16 MiB pool (`168 MiB` VmHWM) beat RocksDB on load / get / scan; JSONB expression index **2.22x** SQLite 3.54.1; `ALNR` beats PostgreSQL 17.2 SQL **8/8** and PL/pgSQL **6/8** over 72 verified trials; `wasm32` AQL `230,124 B` gzip vs `360,275 B` `sql.js` with **80.7x** 50k PK lookups; **1,600/1,600** Cycle 6 AQL property and chaos trials. Honest gaps (§6.1): RocksDB leads 10M secondary lookups, LMDB leads at 10M with an unbounded mmap, PL/pgSQL leads at 8 clients, `sql.js` wins the mutable 10k build, LevelDB leads `W4b` buffered WAL. |
| **M10: Wave 11 Pipelined RPC, Storage Floors, 3-Tier WAL, Multi-Process Distributed `ALNR`, Optimizer, Branching, Push Streams, 222 Proofs & Cycle 7 Swarm** | **Landed** | New `lib/exp/db/{pager_mmap,aql_opt,branch,acr_dist_alnr_node,acr_dist_alnr,acr_aql_stream}.aln`; `acr_alnr_srv.aln` (`OP_PIPELINE`, coalesced group commit), `pager.aln` (single-put leaf / parent cursor hints) and `pager_schema.aln` (covering indexes with crash-time rebuild, `pschema-open-mmap`), `wal.aln` (3-tier `WalWriter`, generation-tagged fencing), `store.aln` (O(N) bulk `OrdTree` ingest), `embed_wasm.aln` (`alndb_put_batch`); `bench/verify/db/AlienDbSafety.lean` sections 24-28 (**212 sealed public theorems + 10 `--verify` = 222 public proofs, 86 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{w11_pager_mmap_test,w11_wal_buf_test,w11_dist_alnr_jepsen_test,w11_opt_stream_branch_test,w11_chaos_c7_test}.aln`; `bench/db/{bench_wal_w11,bench_dist_alnr_scale,bench_opt_stream_branch}.aln`, `bench/db/bench_stream_vs_pg17.py`, `bench/db/{results_alnr_vs_pg17,results_pager_w11,results_wal_w11,results_edge_w10,results_dist_alnr_w11,results_opt_stream_w11}.json` | 47 modules / 36,801 LOC, **47/47** `--strict-types -O2`; `ALNR` beats PostgreSQL 17.2 **8/8** against both PL/pgSQL and SQL; 10M `pager_schema` in a 16 MiB pool sweeps RocksDB **5/5**, the 1M pager sweeps RocksDB, LMDB and SQLite3 **4/4**, opt-in mmap beats LMDB **4/5** at 1M and **3/5** at 10M; `WalSyncAlways` ties LevelDB `sync=true` (`622.1` vs `626.7 ms`); `wasm32` wins every packed-batch, lookup, aggregate, size and cold-start row against `sql.js` on Node and Bun; distributed `ALNR` scales to `208,119` ops/s on 8 processes with a live `kill -9` Jepsen test; push streams beat PostgreSQL 17.2 `LISTEN/NOTIFY` 1.53x-2.40x; **2,000/2,000** Cycle 7 trials. Honest gaps (§6.1): single-row 1M put trails RocksDB by 3.6%, LMDB leads load and 10M gets, LevelDB `sync=false` leads `WalSyncUnbuffered` (`2.580` vs `3.712 ms`), one-call-per-row `wasm32` ingest trails `sql.js`, distributed scaling is sublinear and hybrid search peaks at 4 shards. |
| **M11: Wave 12 Pay-For-What-You-Use Modules, Fast KV WAL, JSONB GIN, Inline Pager, Distributed Group Commit & mTLS Pool, Agent Memory, Live HTAP, Lite Profiles, 266 Proofs & Cycle 8 Swarm** | **Landed** | New `lib/exp/db/{wal_fast,jsonb_gin,aql_multi,pitr_multi,graph_sql,pager_gap,pager_inline,pager_schema_jsonb,acr_alnr_client,ai_memory,dw_live_bridge,embed_lite_wasm,embed_lite_c,embed_wasm_accounts,embed_wasm_host_rows}.aln`; `pager.aln` / `pager_schema.aln` / `pager_mmap.aln` (inline tables, gap leaves, bulk-logged appends), `acr_dist_alnr_node.aln` / `acr_dist_alnr.aln` (pipelined group commit, last-agent 2PC, paged moves, rejoin, online reaper); `bench/verify/db/AlienDbSafety.lean` sections 29-33 (**256 sealed public theorems + 10 `--verify` = 266 public proofs, 107 private lemmas, 0 sorry, 0 custom axioms, Lean 4.36.0**); `tests/db/{w12_lite_import_gate_test,w12_wal_gin_test,w12_pager_inline_test,w12_dist_rejoin_mtls_test,w12_aimem_htap_test,w12_chaos_c8_test}.aln`; `bench/db/{bench_lite_sizes_w12,bench_aimem_htap}.aln`, `bench/db/{results_lite_sizes_w12,results_jsonb_w12,results_mtls_pool_w12,results_aimem_htap_w12}.json` plus Wave 12 reruns in `results_wal_w11`, `results_pager_w11` (`wave_12_2`), `results_dist_alnr_w11` and `results_edge_w10` | 62 modules / 41,114 LOC, **62/62** `--strict-types -O2`; **25/25** core / lite modules pass the import-graph gate with 0 disallowed imports (37 opt-in); `embed_lite_wasm` `115.4 KiB` gzip (38.24% below `embed_wasm`), `aql` core ELF 47.58% below `aql_multi`, `embed_lite_c` `198.8 KiB` arm64 Darwin; `wal_fast` beats LevelDB 1.23 at both guarantees (`2.021` vs `2.561 ms`, `556.2` vs `615.8 ms`); `jsonb_gin` beats SQLite 3.54.1 **3/3**; 10M `pager_schema` sweeps RocksDB **5/5** with load cut 32% to `4,131.6 ms`, inline mmap beats LMDB **4/5** at 10M, the 1M batch path sweeps **4/4**; `fsync` 2PC 2.43x-9.93x over Wave 11; keep-alive mTLS `2,247.2 / 4,264.1 / 9,017.5 TPS`; `ai_memory` 100% Recall@10 at 3,294 QPS; `dw_live_bridge` 239x vs full rebuild; host-row staging 1.15x `sql.js` on Bun; **2,500/2,500** Cycle 8 trials. Honest ceilings (§6.1): single-row 1M put trails RocksDB (`991.3` vs `807.9 ms`), LMDB leads the 10M load, the relational unbuffered WAL trails LevelDB, a nested-specific SQLite covering index beats GIN, per-row Wasm ingest and the packed build trail `sql.js` on Node, `async` distributed point throughput is 0.77x-0.84x of Wave 11. |
