# AlienDW: Native Verified Columnar Data Warehouse & Lakehouse for Alien (`dw`)

- **Status**: Approved v2.24 (Unanimous 3/3 APPROVE across Opus, Codex/Sol, Neon: `0C/0H/0M`). Landed on `main` (see [AlienDW User Guide](../../dw.md)).
- **Scope**: Opt-in extension (`lib/dw/`, `tests/dw/`, `bench/dw/`, `bench/verify/dw/`).
- **Core Alien Impact**: M1a `+0 B` in `src/` (verified on `hello_pure`); M1b/M2 added general-purpose inline `i32`/`f32`/`u8` vector refs, `bytes<->*-vec`, `crc32c`, and POSIX `fd-*` syscalls.

---

## 1. Executive Summary & Core Philosophy

AlienDW (`dw`) completes the four-pillar Alien stack (`AlienWeb -> AlienDB -> AlienDW -> Alien-ML`) with a two-tier architecture:

- **Tier 1 (Alien-Native Core):** Immutable Castagnoli CRC32C `ALNDW1` columnar stripes (`<= 65,536` rows, `<= 32 MiB` raw, `<= 16 MiB` col, `<= 64 MiB` encoded, `chunk_rows = 2,048` ) + `ALNDWC1` MVCC catalog; compile-time typed `(deftable)` / `(defquery)` (`u60` `schema_hash` ); promotion-safe nursery-budgeted (`DwExecConfig.nursery_budget`) vectorized engine; Init-only Lean 4 model proofs (`bench/verify/dw/DwOptProofs.lean`,
  `0 sorry` ) bridged by `#eval` conformance; native AlienDB CDC/delete-vector and Alien-ML/AlienWeb integration.
- **Tier 2 (Isolated Legacy Adapters):** Standalone SQL-99/DuckDB-subset parser (`sql_parser.aln` + `sql_bridge.aln`), pure CSV/Arrow IPC/sharded Parquet codecs (optional non-ACR `!ffi` C11 Zstd/Arrow adapter verified with ASan/UBSan), and `--acr` network servers (`server_{alnr,pg,http,flight}.aln`).
- **Scope & durability boundaries:** Wave R0 (`<= 2,000` LOC/file, `<= 150` LOC/fn, `0 !dyn` pure core); OLTP stays in AlienDB; M1a/M1b single-writer `.commit.lockdir` (offline vacuum only), M2 multi-writer durable `fd-flock` + `fd-fdatasync`/`fd-fsync-dir` + online reader leases, M3 `acr_raft` distributed lakehouse.

---

## 2. System Architecture, Mode Matrix & Copy Matrix

- **Runtime modes:** Both Stock AOT and `--acr` support `--strict-types` on `lib/dw/`. Stock enforces `--caps none` at compile time, `--check-contracts`, `pmap` /`future` parallelism (`exec_par.aln`), `xa-jit-sandbox` UDFs (`udf_jit.aln`), and `!ffi` adapters. `--acr` runs ACR green-actor parallelism (`exec_acr.aln`), a metered pure-Alien UDF interpreter, and network servers (non-loopback requires auth + `acr_tls` ), rejecting
  `--check-contracts` and `!ffi`.
- **Ownership & copy matrix:** Single `2,048` -row NotNull `DwChunk -> ml.tensor` is zero-copy (multi-chunk flattening = 1 copy); `DwChunk -> ext/ml` C11/DLPack copies explicitly via `rtf-upload-*` (never exposing GC pointers); `db.store/ColSegment -> DwChunk` adopts zero-copy if `<= 2,048`; stock `pmap` borrows read-only inputs (`mbytes == 0`) and copies back compact `< 8 KiB` per-morsel partials; ACR moves coalesced `>= 64 KiB`
  affine vectors in O(1); M1a/M1b skips decode via zone maps/projection (M2 `fd-pread` skips disk reads).

---

## 3. Data Model, Fixnum Arithmetic, Float Total Order & Promotion-Safe Memory

- **Fixnum-safe arithmetic (`[-2^60, 2^60 - 1]`):**
  - `u56` simple tabulation hashing (`8 x 256` `i64-vec`, seeded via `DwExecConfig.hash_seed`) + position-dependent keyed string hashing (zero multiplications, zero BigInts). Persisted `ALNDW1` SBBF uses deterministic `SHA-256("ALNDW1-SBBF-V1\0" || u32_le(block_idx))` tables (`SHA-256(T) = dbe2aee2...c094`; golden vectors pinned for `DwI64(42)`, `DwI32(-7)`, `DwF32(qNaN)`, `DwStr("alien")`; separate from Parquet `xxHash64`).
  - Exact integer `SUM` uses 117-bit signed split `(hi, lo56)`; `DwDec64(scale in 0..9)` uses symmetric `[-(2^60-1), 2^60-1]` with 3-limb 21-bit sign-magnitude multiplication and exact schoolbook rescaling (`Err(DwErrOverflow)` fail-closed).
  - `DwF64`/`DwF32` use `lib/ml/bin_codec.aln` in M1a and bulk `bytes<->*-vec` in M1b; `Nullable` validity packs 56 bits per `i64-vec` word (`NotNull` = `nil`); strings use unsigned UTF-8 byte order, nondecreasing 7-byte BE `u56` prefix, and self-describing `Local | Global(dict_epoch, dict_sha256)` bijective dictionaries; ML-native `DwFixedF32(dim)` and `DwListI64`.
- **Float total order & `SafeNeumaier` :** Canonicalizes `-0.0 -> +0.0` and quiet `NaN` (`0x7FF8000000000000`) under `-Inf < finite < +Inf < NaN` (`FltZone` `[eff_min, eff_max]` prunes all 7 comparison ops). `SafeNeumaier(sum, comp, pos_inf, neg_inf, has_nan, count)` prevents `(+Inf - +Inf) = NaN`, with explicit `safe-neumaier-merge` guaranteeing bit-identical `T=1 == T=W == (defquery)` over `4,096` -row morsels on `GlobalScalar`
  /`DirectArray` (and optional `strict_float_det = true` on `RadixHash` ).
- **Promotion-safe nursery strategy (`DwExecConfig.nursery_budget`, verified under `--gc-size 65536` ):** Immutable `2,048` -row chunks (`<= 16 KiB`); per-morsel fresh-nursery `DirectArray` folded via non-mutating coordinator merge (`O(M * cap)`, never mutating promoted vectors); fanout-bounded multi-pass `RadixHash` and grace-`HashJoin` using one contiguous scatter slab `<= nursery_budget / 4`, skew/progress/probe-length bounds
  (`max_size_passes = 8`, `max_exec_steps` ).

---

## 4. Storage Format (`ALNDW1`) & Crash-Safe MVCC Catalog (`ALNDWC1`)

- **`ALNDW1` stripe & `ALNDVD1` delete-vector contracts:** 64 B LE header (`"ALNDW1\0\0"`, `major=1`, `must_understand_flags`, top-byte `< 2^56` checks), subtraction-based bounds, structural caps (`<= 65,536` rows, `<= 32 MiB` raw, `<= 16 MiB` col, `<= 8 MiB` compressed page, `<= 4 MiB` SBBF, `<= 64 MiB` file), header/footer CRC32C on open + chunk CRC32C on first decode (`dw-verify-table!` checks all). `ALNDVD1` (32 B header +
  strictly ascending `(pk_canonical_bytes, tx_id, seq)` records, `pk <= 4,096 B` ). Explicit `TrustWarehouse` vs `TrustUntrusted` (`<= 64 MiB` bounded buffer verified by `dw-import-verify!` ).
- **`ALNDWC1` MVCC catalog, atomic init & two-phase M1->M2 upgrade:** `TABLE_META` pins `(lock_mode: M1_LOCKDIR | M2_FLOCK, mode_epoch, init_synced)`. `dw-create-table!` stages in hidden sibling `.creating/`, guards publication under `.create.lockdir` (rejecting even empty existing dirs -> `Err(DwErrExists)` ), syncs `warehouse_dir` +`table_dir` in M2, and commits `init_synced = 1` (re-fenced at Commit STATE 0).
  `dw-upgrade-lock-mode!` upgrades offline in two durable phases.
- **Commit, crash recovery, reader leases & vacuum:** Open reads advisory `CURRENT` first then scans `snapshots/v_*.alndwc`, failing closed (`Err(DwErrCorrupt)`) if `hint_ver > v_max`. M1 allows offline vacuum only; M2 uses two-lock hierarchy `.commit.flock -> .lease.flock` (readers never block on writers), Linux `>= 5.6` `(boot_id, time_ns_id)` monotonic single-owner non-revivable reader leases (`Err(DwErrLeaseExpired)` checked
  before & after reads), CRC-checked `v_k.superseded` sidecars, and mandatory pre-unlink + pre-sweep `fd-fsync-dir("snapshots")` barriers.

---

## 5. Query Compilation, Execution Engine & Verified Optimizer

- **Relational algebra, 3VL & verified optimizer (`plan.aln`):** `DwPlan` (`Scan`, `Filter`, `Project`, `HashAgg`, `HashJoin(Inner|Left|Semi|Anti|NullAwareAnti, residual_on)`, `AsofJoin`, `TopN`, `AnnTopK` ). Exact 3VL/bag/empty-`GlobalAgg` (`1` row) semantics; rewrites require proven-total (`error-free`) predicates/expressions. Every rewrite (`filter_and_split_merge`, `filter_unsat_empty`, `project_prune_equiv`,
  `filter_push_project`, `filter_push_{inner,semi_anti}`, `left_null_reject_to_inner`, `bloom_inner_semi_sound`, `zm_skip_*`, `agg_monoid_*` ) maps directly to `DwOptProofs.lean`.
- **Staged DSL (`query_dsl.aln`):** `(deftable)` + `(defquery)` emit `O(1)` canonical `schema_hash` entry guards and fused scan/filter/agg loops (`GlobalScalar`/`DirectArray`, falling back to `DwPlan` when delete vectors, `RadixHash`, or `ASOF` apply).
- **Operators & parallelism (`exec_{scan,agg,join,par,acr}.aln`):** Late-materialized `SelVec` scans; complete `ASOF JOIN` (backward/forward, symmetric non-negative tolerance, compaction-stable `_row_seq` `LastSeq` /`FirstSeq` tie-breaks, `O(N+M)` when globally sorted, `O(N log N + (N+M) log M)` per-cutoff `avail_filter` anti-leakage sweep); filtered approximate `ANN_TOPK` with exact fallback; `4,096` -row canonical morsels and 2-phase
  exact parallel high-card Group-By + Top-K (`Q3`).

---

## 6. Ecosystem Integration, SQL Subset & Resource Governor

- **AlienDB zero-ETL & lossless CDC (`db_bridge.aln`, `db_cdc_actor.aln` ):** Vendored CRC32C keeps standalone `dw` decoupled from `db`. Lossless transaction-framed `(tx_id, seq)` CDC buffers per `tx_id`, writes supersession tombstones on `Put`, commits rows + delete vectors + `last_complete_tx_id` atomically, and executes a subscribe-first `(source_id, stream_incarnation, stream_start_tx_id)` replacement-baseline resync state
  machine (`max_resync_retries = 8`, terminal `Err(DwErrSourceMismatch)` ). Uses landed `src/air/rt/xa_air_rt_w1_fd.aln` `fd-*` syscalls.
- **Alien-ML, AlienWeb, SQL & Governor:** Pure `ml_bridge.aln` + non-ACR `!ffi` `ml_ffi_bridge.aln`; ACR `server_alnr.aln` (`ALNR` v1 + `ABV1` `CREDIT` streaming); bounded standalone `sql_parser.aln` (`max_sql_bytes=65536`, `max_tokens=8192`, `max_ast_nodes=4096`, `max_ast_depth=64`, `max_exec_steps`, `max_query_mem_bytes`, `allow_cross_join=false`, `query_timeout_ms`, explicit injected `hash_seed`).

---

## 7. Formal Verification & Operational Testing

- **Lean 4 proofs (`bench/verify/dw/DwOptProofs.lean`, `make verify-dw`, Init-only `0 sorry`, `#print axioms` ):** Design target `53` public (`57` total) theorems across `Int` zone maps (`16`), 3VL/bag rewrites (`8`), exact/total-order agg monoids (`6`), Bloom semi-join (`3`), `ASOF` causality/ties (`3`), bounds & conditional MVCC (`7`), and Wave 5E lakehouse/windows/sketches (`10`), bridged to `lib/dw/verify_dw.aln` via `#eval`
  conformance (expanded on `main` to `150` public / `159` total).
- **Operational tests (`tests/dw/run_dw_tests.aln`):** 3-tier oracles (`ref_eval.aln`, `verify_dw.aln`, opt-in DuckDB/SQLite differential `[SKIP]`), adversarial edge-case/fault corpus (`+/-2^60`, `Dec64` rescale bounds, `SafeNeumaier` `[+Inf, 1.0]`, `NOT IN`, `Del+Put`), `-O1 == -O2 == GC64K` parity, Phase 0, `alien-fmt --check`, and ASan/UBSan on `!ffi`.

---

## 8. Small-Scale-First Benchmark Plan & Fair Iteration Loop

- **Dataset (`seed = 42`):** `events` (`1,000,000` rows, `16` stripes, `68 B/row` numeric), `users` (`50,000`), `labels` (`100,000`).
- **10 queries (`Q1..Q10`):** Sorted-range agg (`Q1`), low-card Group-By (`Q2`), high-card Group-By+Top-20 (`Q3`), star-schema join (`Q4`), dict prefix filter (`Q5`), ML PIT `ASOF JOIN` + `[100K, 4]` `f32` prep (`Q6`), cold-process file-to-result (`Q7`), `T=8` vs `T=1` scaling (`Q8`), unsorted nullable multi-key Group-By (`Q9`), non-dict `DwStrView` literal prefix (`Q10`).
- **Protocol:** Matched rivals (DuckDB `2.0.1`, Polars `2.2.0`, PyArrow `26.0.1`, DataFusion `55.0.0`, SQLite) across warm in-memory, cold-process file, and held-out TPC-H/ClickBench regimes; `taskset` pinned, `30` interleaved runs after `5` warmups, exact/rel-tol parity, and up to `3` M1b profile-fix-rebenchmark cycles targeting `<=` fastest rival.

---

## 9. Unified Milestone Roadmap (`M1a -> M1b -> M2 -> M3`)

**Landed status on `main`:** AlienQL (`AQL`)-only analytical lakehouse with `52` `lib/dw/` modules, `150` public (`159` total) `#print axioms`-verified Lean 4 theorems, and `33` core test suites:

- **M1a (Landed):** Zero-`src/` pure core, Lean proofs, tests, honest baseline.
- **M1b/M1c (Landed):** General-purpose `src/` vector/codec/CRC32C acceleration.
- **M2a/M2b (Landed):** Durable `fd-flock` MVCC, online leases, `fd-pread`/streaming, Arrow/Parquet, wire servers, `ANN_TOPK`, CDC actor.
- **M3 & Waves 5A-6C (Landed):** `acr_raft` catalog, SigV4 S3 lakehouse, `ALNX1` shuffle, Iceberg, windows, multimodal, 1B-row multi-GPU OLAP, PG v3 wire server.

---

## 10. Module Inventory & Wave R0 Size Budget (`<= 2,000 LOC` / file, `<= 150 LOC` / fn)

- **M1a Pure (`--caps none`):** `schema` (`<= 650`), `column` (`<= 1,200`), `format` (`<= 1,600`), `plan` (`<= 1,200`), `query_dsl` (`<= 900`), `exec_scan` (`<= 950`), `exec_agg` (`<= 1,350`), `exec_join` (`<= 1,350`), `ref_eval` (`<= 800`), `sql_parser` (`<= 1,200`), `sql_bridge` (`<= 1,000`), `codec_csv` (`<= 800`), `ml_bridge` (`<= 550`), `db_bridge` (`<= 650`), `verify_dw` (`<= 600`).
- **M1a Effectful & Lean:** `exec_par` (`<= 600`, `!actors`), `storage` (`<= 750`, `!fs`), `bench/verify/dw/DwOptProofs.lean` (`<= 1,600`).
- **M2 Pure & Effectful:** `codec_lz4` (`<= 900`), `codec_arrow` (`<= 1,400`), `codec_parquet_{thrift,pages,rw}` (`3 x <= 1,400`), `udf_jit` (`<= 450`, `!jit`), `ml_ffi_bridge` (`<= 500`, `!ffi`), `codec_parquet_ffi` (`<= 600`, `!ffi`), `exec_acr` (`<= 800`, `!actors`), `db_cdc_actor` (`<= 750`, `!actors !fs`), `server_{alnr,pg,http,flight}` (`4 x <= 1,200`, `!net !actors`).
