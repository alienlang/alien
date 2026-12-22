# AlienDW: Native Verified Columnar Data Warehouse & Lakehouse for Alien (`dw`)

- **Status**: Approved v2.24 (Unanimous 3/3 APPROVE across Opus, Codex/Sol, and Neon: 0 CRITICAL / 0 HIGH / 0 MEDIUM)
- **Scope**: Opt-in Extension (`lib/dw/`, `tests/dw/`, `bench/dw/`, `bench/verify/dw/`, `docs/designs/db/alien-dw-design.md`)
- **Core Alien Impact**:
  - **M1a (Zero `src/` changes)**: Zero bytes added to the default Alien compiler, embedded stdlib, or static ELF64 binaries that do not import `dw`. Verified via Stage-2 == Stage-3 fixed-point parity AND reproducible pre/post SHA-256 + byte-size comparison of default compiler, embedded stdlib, and a no-import `hello_pure` binary under identical build flags.
  - **M1b / M2 (Profile-driven, general-purpose `src/` upgrades)**: Targeted compiler/runtime improvements (inline `i32`/`f32`/`u8` vector refs and nursery-fast-path vector sets, bulk byte-to-vector copy, hardware CRC32C, and shared `fd-*`/`io_uring` syscalls co-designed with AlienDB) land only as separate, cross-model-reviewed PRs preserving zero regression on stock programs that do not use them.

---

## 1. Executive Summary & Core Philosophy

Modern data-and-AI systems split across four incompatible runtimes: an OLTP database, a CDC/ETL pipeline, a columnar analytical engine, and an ML framework. Every boundary pays serialization, dynamic-boxing, and verification-loss overhead.

**AlienDW (`dw`)** completes the four-pillar Alien stack:

```text
AlienWeb (web: HTTP/H2/H3, ALNR v1 / ABV1 binary RPC)
   |
   v
AlienDB (db, on main @ 916dfe4c: OLTP, MVCC, Raft/CRDT, AlienGraph, bounded CDC)
   |  immutable DbSnap / ColSegment + txn-framed (tx_id, seq) CDC & delete vectors
   v
AlienDW (dw: ALNDW1 columnar lakehouse, staged + vectorized OLAP, ASOF + ANN)
   |  pure chunk-level vector share / explicit pinned DLPack copy
   v
Alien-ML (ml: FeatPrep, ANN, Autograd, RecSys/DLRM/HSTU, LLM Train/Serve)
   |
   v
AlienWeb (live serving & dashboards via ColumnarStreamCap)
```

### Two-Tier Philosophy: Alien-Native Optimal Core + Pragmatic Legacy Adapters

1. **Tier 1 -- Full Alien-Native Stack (Optimal Performance + Maximum Verifiability + Zero External Deps)**:
   - **Native Columnar Format (`ALNDW1`)**: Immutable, Castagnoli CRC32C-checksummed stripes (bounded by BOTH `<= 65,536` rows AND byte watermarks: `<= 32 MiB` aggregate uncompressed stripe, `<= 16 MiB` per column, `<= 64 MiB` encoded file, `<= 8 MiB` total SBBF, `<= 4 MiB` single cell, fixed `chunk_rows = 2048` in v1) with per-stripe total-order zone maps, NDV-sized 256-bit split-block Bloom filters (tabulation-hashed, zero 61-bit multiply overflow), dictionary/RLE/PLAIN encodings, and versioned immutable MVCC manifests (`ALNDWC1`).
   - **Native Typed Schema & Staged Query Compilation (`(deftable ...)` / `(defquery ...)`)**: Compile-time typed schemas emit a canonical schema descriptor + `u60` `schema_hash` fast guard (verified against canonical schema binding at open/bind time). Hygienic `(defquery ...)` macros (M1a: single-table scan/filter/project/scalar+direct agg) expand into monomorphic Alien `-O2` loops over packed vectors (`i64-vec`/`f64-vec`), eliminating SQL parsing, virtual operator dispatch, and null checks on `NotNull` columns.
   - **Promotion-Safe, Nursery-Budgeted Vectorized Engine**: Dynamic plans execute over `2,048`-row `DataChunk` batches with selection vectors (`SelVec`), late materialization (per-chunk decode skipping), per-stripe dictionary-code LUT predicates, per-morsel fresh-nursery zero-alloc accumulation, and fanout-bounded multi-pass radix-partitioned flat hash tables driven by an explicit `DwExecConfig.nursery_budget` (preventing FBIP old-gen `O(N^2)` copy cliffs even under `--gc-size 65536`).
   - **Formal Verification (Model-Level Lean 4 `4.36.0`, Init-Only, `0 sorry` + Executable Conformance)**: Pure relational algebra rewrites (over 3-valued `Option Bool` + bag multisets), `Int` zone-map pruning (`16` theorems), exact integer & local `DwTotalOrder` partial-agg monoids, Bloom semi-join soundness, `ASOF` event+availability causality and tie-break determinism, subtraction-safe format bounds, conditional-CAS MVCC monotonicity, and Wave 5E distributed lakehouse/window/sketch invariants are mechanized in `bench/verify/dw/DwOptProofs.lean` (`53` public / `57` total theorems, `0 sorry`, `0 sorryAx`, strict axiom allowlist), paired with Lean `#eval` conformance vectors executed against `lib/dw/`.
   - **Native Stack Integration**: Directly ingests `db` snapshots/ColSegments and transaction-framed `(tx_id, seq)` CDC + merge-on-read delete vectors, shares immutable `2,048`-row vector chunks directly with pure `ml` (or explicitly copies into pinned `ext/ml` buffers for DLPack/GPU), and streams `ABV1` columnar batches to `web` over `ALNR` v1 (`ColumnarStreamCap`).

2. **Tier 2 -- Legacy Client & Ecosystem Adapters (Explicit, Isolated Perf & Verifiability Tradeoffs)**:
   - Isolated strictly at the perimeter so legacy compatibility never degrades Tier 1:
     - **Standalone SQL-99 / DuckDB-Subset Frontend (`sql_parser.aln` + `sql_bridge.aln`)**: Dedicated pure parser (independent of `sql`'s unexported internals) with explicit grammar subset and token/node/depth bounds. *Tradeoff*: pays runtime SQL parse/bind cost and SQL 3-valued NULL coercion semantics.
     - **Legacy File Codecs**: Pure-Alien CSV/TSV (`codec_csv.aln`, M1a), Arrow IPC (`codec_arrow.aln`, M2), and sharded Parquet (`codec_parquet_{thrift,pages,rw}.aln`, M2). Optional C11 FFI adapter (`codec_parquet_ffi.aln`, non-ACR stock mode only) is fenced behind `!ffi` and verified via differential fuzzing + GCC `-Werror` + Clang ASan/UBSan rather than `--caps none` / Lean 4.
     - **Legacy Network Protocols (`server_{alnr,pg,http,flight}.aln`, `--acr` mode, M2)**: PostgreSQL v3.0 wire (`lib/acr_pg.aln`, loopback-default Simple Query -> TLS + Extended Query), HTTP/1.1 JSON/NDJSON/CSV (`lib/acr_http.aln`), and Arrow Flight gRPC (`lib/acr_grpc.aln` + `acr_h2.aln` + `acr_tls.aln`).

### Explicit Scope Boundaries & Non-Goals
- **Wave R0 Compliance**: Every `lib/dw/*.aln` module is `<= 2,000 LOC`, every function is `<= 150 LOC`, `0 !dyn` in all pure modules, docstrings on every `def`/`def-`, zero em dashes, strict `alien-fmt --check`, and strict OSS IP hygiene.
- **No OLTP Duplication**: Row-level OLTP mutations, B-tree point lookups, and AlienGraph entity-link graphs live in AlienDB (`db`). AlienDW handles append-only columnar analytics, compaction, and merge-on-read delete vectors.
- **Honest Durability, Concurrency & Trust Boundaries**:
  - **M1a/M1b (Single-Writer Local)**: Serializes writers via atomic lockdir (`sys-mkdir <table_dir>/.commit.lockdir`), always scans `snapshots/v_*.alndwc` under lock to compute head version `N` (never trusts advisory `CURRENT`), publishes via unique `.tmp` + `sys-rename`, and discloses buffered writes (atomic reader-visible publication on process crash, NOT power-loss durability). **Online vacuum is disabled in M1** (offline-only `dw-vacuum-offline!` under `.commit.lockdir`); race-free online vacuum with `.lease.flock` ships in M2. Local trust boundary is warehouse directory permissions; untrusted M1 imports accept **caller-supplied bounded byte buffers** rather than arbitrary filesystem paths.
  - **M2 (Multi-Writer Local Durable)**: Serializes commits under kernel **`fd-flock`** on `.commit.flock` (auto-released on process death; table lock mode persisted in `TABLE_META` so M1 and M2 never concurrently mount the same table), writes stripes + delete vectors + unique `.tmp` manifest with `FD_O_CREAT|FD_O_EXCL|FD_O_NOFOLLOW`, `fd-fdatasync`s all new files + `fd-fsync-dir("stripes")` + `fd-fsync-dir("deletes")`, `fd-fdatasync`s the temp manifest, atomically `sys-rename`s to `snapshots/v_<N+1>.alndwc` (reader-visible publication point), and `fd-fsync-dir("snapshots")` (durable acknowledgement point). Readers NEVER observe a zero-byte or partial manifest! Power-loss durability applies strictly after `fd-fsync-dir("snapshots")`.
  - **M3 (Distributed Lakehouse)**: `acr_raft` replicated catalog, S3/HTTP object store over `acr_tls`/`acr_h2`, multi-node ACR shuffle, `acr_chaos` DST.
- **Honest Formal Verification Boundary**: Lean 4 proves model-level algebraic, `Int` zone-map, Bloom, exact-integer/total-order monoid, `ASOF`, bounds, and conditional-CAS MVCC properties. It does **NOT** model IEEE-754 float arithmetic, `u56`-prefix string pruning, 61-bit fixnum <-> BigInt transitions, Castagnoli CRC32C bit decoding, `!ffi` C11 code, OS filesystem crash ordering, or ACR scheduler interleavings (all verified operationally via differential oracles, fuzzing, and sanitizers).

---

## 2. System Architecture, Mode Matrix & Copy Matrix

### 2.1 Layer Architecture

```text
+--------------------------------------------------------------------------------------+
|                                 CLIENT INTERFACES                                    |
+------------------------------------------+-------------------------------------------+
| TIER 1: ALIEN-NATIVE FAST PATH           | TIER 2: LEGACY CLIENT ADAPTERS            |
| - (deftable) + (defquery) AOT DSL        | - Standalone SQL parser (sql_parser.aln)  |
| - Typed DwPlan API (zero SQL parse)      | - PostgreSQL v3 wire (server_pg.aln, M2)  |
| - Pure chunk share -> ml.tensor      | - Arrow Flight (server_flight.aln, M2)    |
| - Zero-ETL db DbSnap / CDC bridge    | - HTTP/JSON/CSV (server_http.aln, M2)     |
| - Native ALNR/ABV1 (server_alnr.aln, M2) | - CSV (M1a), Arrow IPC / Parquet (M2)     |
+---------------------+--------------------+---------------------+---------------------+
                      |                                          |
                      +--------------------+---------------------+
                                           v
+--------------------------------------------------------------------------------------+
|            PURE ANALYTICAL CORE (--caps none --strict-types, 0 !dyn)                 |
|  * schema.aln: DwType, DwSchema, canonical check + u60 schema_hash, (deftable)       |
|  * column.aln: Packed vecs, 56b ValidityBits, DictStrCol (u56 BE prefix), DataChunk, |
|                SafeNeumaier float total order, tabulation hashing                    |
|  * format.aln: ALNDW1 codec (M1a: PLAIN/DICT/RLE/NONE/DEFLATE), vendored CRC32C,     |
|                total-order ZoneMap, 256b tabulation SBBF, ALNDWC1 manifest           |
|  * plan.aln:   Typed DwPlan ADT (incl. Join residual ON), 3VL/bag optimizer          |
|  * query_dsl.aln: Hygienic (defquery) macro (M1a: single-table scan/filter/agg)      |
|  * exec_scan.aln / exec_agg.aln / exec_join.aln: 2048-row vectorized engine,         |
|    per-morsel fresh-nursery aggs, fanout-bounded multi-pass radix hash, TopN, ASOF   |
|  * ref_eval.aln: Independent naive 3VL/bag reference evaluator (primary oracle)      |
|  * ml_bridge.aln (pure) / db_bridge.aln (pure) / codec_csv.aln (pure)                |
+------------------------------------------+-------------------------------------------+
                                           |
          +--------------------------------+--------------------------------+
          v                                v                                v
+--------------------------+   +--------------------------+   +-------------------------+
| EFFECTFUL SHELLS (STOCK) |   | EFFECTFUL SHELLS (--acr) |   | OPTIONAL !ffi (STOCK)   |
| - exec_par.aln (!actors) |   | - exec_acr.aln (!actors, |   | - ml_ffi_bridge.aln     |
|   pmap morsel workers    |   |   M2): actor morsels     |   |   (pinned DLPack copy)  |
| - storage.aln (!fs)      |   | - server_{alnr,pg,http,  |   | - codec_parquet_ffi.aln |
| - udf_jit.aln (!jit, M2) |   |   flight}.aln (!net      |   |   (M2: Zstd / Arrow C)  |
|   xa-jit-sandbox UDFs    |   |   !actors, M2)           |   |   [NON-ACR ONLY]        |
|                          |   | - db_cdc_actor.aln (M2)  |   |                         |
+--------------------------+   +--------------------------+   +-------------------------+
```

### 2.2 Runtime Mode Compatibility Matrix

Because Alien's `--acr` compiler mode currently rejects restrictive `--caps`, `--check-contracts`, `xa-jit-sandbox`, and `--link-exe` (`extern-c`), AlienDW defines two explicitly separated deployment profiles (tested separately in CI, including negative compile tests proving `--acr` rejects `!ffi` adapter imports):

- **`--strict-types` on `lib/dw/`:**
  - **Stock AOT / Embedded Mode:** Supported
  - **ACR Server / Distributed Mode (`--acr`):** Supported
- **`--caps none` static enforcement on pure core:**
  - **Stock AOT / Embedded Mode:** Enforced at build time
  - **ACR Server / Distributed Mode (`--acr`):** Verified on pure core in Stock CI build (note: Stock CI is NOT a runtime sandbox for ACR server!)
- **`--check-contracts`:**
  - **Stock AOT / Embedded Mode:** Supported
  - **ACR Server / Distributed Mode (`--acr`):** Not supported (fail-closed)
- **Parallel query execution:**
  - **Stock AOT / Embedded Mode:** `pmap` / `future` worker pool (`exec_par.aln`)
  - **ACR Server / Distributed Mode (`--acr`):** ACR green actors (`exec_acr.aln`, M2)
- **Dynamic untrusted UDFs:**
  - **Stock AOT / Embedded Mode:** `xa-jit-sandbox` (`udf_jit.aln`, W^X, `--caps none`, memory + fuel)
  - **ACR Server / Distributed Mode (`--acr`):** **Metered pure-Alien expression interpreter** (every primitive charged against step & byte budgets) or isolated non-ACR worker subprocess
- **`!ffi` adapters (`ml_ffi_bridge`, `codec_parquet_ffi`):**
  - **Stock AOT / Embedded Mode:** Supported via `--link-exe`
  - **ACR Server / Distributed Mode (`--acr`):** **Not supported** (strictly non-ACR; IPC/subprocess bridge if needed)
- **Network servers (`server_{alnr,pg,http,flight}`):**
  - **Stock AOT / Embedded Mode:** Not applicable
  - **ACR Server / Distributed Mode (`--acr`):** Supported (M2; non-loopback refused unless BOTH auth AND `acr_tls` are active)

### 2.3 Ownership, Copy & Lifetime Matrix

- **Single `2,048`-row `DwChunk` (`i64`/`f64`/`f32`/`i32`-vec) -> pure `ml.tensor`:**
  - **Actual Data Movement:** **Zero-copy share** (immutable managed vector)
  - **Lifetime / Safety Contract:** Only when layout & NotNull match; multi-chunk flattening (e.g., Q6 `[100K, 4]` `f32`) or null-mask conversion performs **1 explicit copy**
- **`DwChunk` -> `ext/ml` C11 / DLPack / GPU (`ml_ffi_bridge`):**
  - **Actual Data Movement:** **Explicit copy** via `rtf-upload-*` into pinned C11/CUDA buffers
  - **Lifetime / Safety Contract:** Never exposes raw nursery/GC pointers to C or DLPack (eliminates minor-GC dangling pointers)
- **`db.store/ColSegment` -> `DwChunk` (same process):**
  - **Actual Data Movement:** **Zero-copy adopt** ONLY when `len <= 2048` and types match; otherwise **1 explicit chunk-split copy**
  - **Lifetime / Safety Contract:** Preserves the `DW_VEC_LEN = 2048` chunk invariant everywhere
- **Stock `pmap` morsel inputs (`cnt <= 126` slices):**
  - **Actual Data Movement:** **Read-only borrow** (`rt_b_pmap` `mbytes == 0`, verified `src/xa_air_rt_w2_par.aln:5195`)
  - **Lifetime / Safety Contract:** Input stripes/chunks are read-only; empirically verified on nested structs
- **Stock `pmap` worker return values:**
  - **Actual Data Movement:** **Copied back across heaps** (`rt_w2p_pool_dec_out`)
  - **Lifetime / Safety Contract:** Mitigated via compact per-morsel summaries (`< 8 KiB` total for Q1/Q2/Q4) and partitioned Top-K merges (Q3)
- **ACR inter-actor bulk column transfer:**
  - **Actual Data Movement:** **Copy** for `2,048`-row (`<= 16 KiB`) chunks; **O(1) page move** ONLY for coalesced uniquely-owned `!i64-vec`/`!f64-vec >= 64 KiB` on Linux x86-64 (`acr_linear`)
  - **Lifetime / Safety Contract:** Colocated actor page moves are NOT wire zero-copy; `ALNR`/`ABV1` TCP/H2 always encodes wire frames
- **Disk `ALNDW1` -> in-memory vector (M1a / M1b):**
  - **Actual Data Movement:** **Full stripe `read-file` + decode copy** (M1a: pure fixnum loop via `bin_codec`; M1b: bulk `bytes->*-vec` copy)
  - **Lifetime / Safety Contract:** M1 claims **decode skipping** (zone maps / column projection / per-chunk framing), NOT disk-read skipping; partial reads via `fd-pread-u8` arrive in M2

### 2.4 Tradeoff Summary: Tier 1 Native vs. Tier 2 Legacy

- **Query Planning:**
  - **Tier 1: Alien-Native (`ALNDW1` + `(defquery)`):** Compile-time via `(deftable)` + `(defquery)` + canonical schema check
  - **Tier 2: Legacy (`SQL` / `Parquet` / `PG` / `Flight`):** Runtime `sql_parser.aln` + bind + `plan.aln`
- **Type & Null Safety:**
  - **Tier 1: Alien-Native (`ALNDW1` + `(defquery)`):** Static `--strict-types`; `NotNull` default (0 branch checks)
  - **Tier 2: Legacy (`SQL` / `Parquet` / `PG` / `Flight`):** Dynamic SQL 3-valued NULL & coercions
- **Execution:**
  - **Tier 1: Alien-Native (`ALNDW1` + `(defquery)`):** M1a staged fused loop (scan/filter/agg) / vectorized `DwPlan`
  - **Tier 2: Legacy (`SQL` / `Parquet` / `PG` / `Flight`):** Vectorized 2,048-row pipeline
- **Storage:**
  - **Tier 1: Alien-Native (`ALNDW1` + `(defquery)`):** `ALNDW1`: flat LE header, CRC32C, total-order zone maps, tabulation SBBF
  - **Tier 2: Legacy (`SQL` / `Parquet` / `PG` / `Flight`):** CSV (M1a), Arrow IPC & Parquet (M2)
- **Verification:**
  - **Tier 1: Alien-Native (`ALNDW1` + `(defquery)`):** `--caps none`, Lean 4 `0 sorry` model proofs + `#eval` conformance
  - **Tier 2: Legacy (`SQL` / `Parquet` / `PG` / `Flight`):** Pure SQL/CSV/Arrow/Parquet; optional `!ffi` Zstd/DLPack verified operationally
- **Benchmark Goal:**
  - **Tier 1: Alien-Native (`ALNDW1` + `(defquery)`):** Competitive & measured scorecard vs DuckDB/Polars/DataFusion/SQLite + held-out TPC-H/ClickBench
  - **Tier 2: Legacy (`SQL` / `Parquet` / `PG` / `Flight`):** Drop-in compatibility with measured, documented adapter overhead

---

## 3. Data Model, Fixnum Arithmetic, Float Total Order & Promotion-Safe Memory

### 3.1 Columnar Types, 61-Bit Wrapping `fx*` & Exact Arithmetic

Verified Alien runtime facts:
1. **`i64-vec-ref` (`src/xa_air_lower.aln:12217-12232`)**: `i64-vec` stores raw 64-bit signed integers. `-O2` inline `i64-vec-ref` checks `((x << 3) >> 3) == x`; values in `[-2^60, 2^60 - 1]` stay unboxed in registers, and values outside that range branch cleanly to `rt_b_i64_vec_ref` and box losslessly into BigInts (zero silent truncation; regression-tested at `+/- (2^63-1)`, `-2^63`, `+/- 2^60` across `-O1`/`-O2`/`GC64K`).
2. **Wrapping `fx*` (`docs/api-reference.md:448-454`)**: `fx+`, `fx-`, `fx*`, `fxshl` wrap modulo 61 bits without promoting to BigInt and **trap** if passed a BigInt. Consequently, ANY `32 x 32`-bit product (`> 2^60 - 1`) wraps incorrectly under `fx*`!
3. **Existing pure IEEE-754 bit codec (`lib/ml/bin_codec.aln`)**: Already on `origin/main` (`--caps none`); exports `f64-to-bits` / `bits-to-f64` (returning `(lo32 . hi32)` fixnum pairs, ZERO BigInt allocation!), `f32-to-bits` / `bits-to-f32`, `pack-f64-vec-le` / `unpack-f64-vec-le`, `pack-f32-vec-le` / `unpack-f32-vec-le`, `pack-u32-le` / `unpack-u32-le`.

**Strict Fixnum-Safe Internal Representation & Arithmetic Rules**:
- **Tabulation Hashing & Order-Sensitive String Hashing (Zero Multiplications, Flood-Resistant, Zero BigInts)**:
  - Rather than multiplicative `splitmix64` or `u32 * SALT` (which overflow 61-bit `fx*`), AlienDW uses **`u56` simple tabulation hashing** (`8 x 256` `i64-vec` of random `u56` words `[0, 2^56 - 1]`, `16 KiB` total, immutable once initialized from `DwExecConfig.hash_seed`).
  - **Fixed-width keys**: Split into `(lo32, hi32)` bytes (`i64` via bit shifts/masks or BigInt fallback outside `[-2^60, 2^60-1]`; `f64` via `ml.bin_codec/f64-to-bits` precomputed in the scan/prep phase after canonicalizing `-0.0 -> +0.0` and `NaN -> qNaN`) and XOR the 8 `u56` table entries -- 3-independent, 0 multiplications, 0 61-bit wrap, 0 BigInt allocations!
  - **Order-sensitive keyed string hashing**: Never uses commutative block-XOR folding. Instead runs a position-dependent keyed byte mixer `h = fxxor (T[(fxand (fxxor h b) 255) + ((pos & 7) * 256)]) (fxshr h 8)` (all values masked to `u56`), so permutations and colliding blocks separate cleanly across re-seeds!
  - **Persisted `ALNDW1` SBBF Bit Layout, Wire Format & Normative Key Hash**: Supported strictly on scalar types (`DwI64`, `DwI32`, `DwF64`, `DwF32`, `DwBool`, `DwDate32`, `DwTsUs`, `DwDec64`, `DwStrDict`, `DwStrView`, `DwBytes`); composite ML types **`DwFixedF32` and `DwListI64` are explicitly excluded from SBBF indexing**! **NULLs are NEVER inserted into or probed against SBBF** (`NULL != NULL` for equality joins/predicates). Probe/build keys MUST be coerced to the stripe column's exact `DwType` before canonical encoding (preventing cross-width `DwI32` vs `DwI64` or scale mismatch false negatives). Uses **fixed format-constant `8 x 256` `u56` tabulation tables** normatively derived via SHA-256 counter mode (`lib/crypto.aln`): for `block_idx = 0..511`, compute `d = sha256("ALNDW1-SBBF-V1\0" || u32_le(block_idx))` (`32 B`), split `d` into four 8-byte LE slices `d[0..8), d[8..16), d[16..24), d[24..32)`, and mask each slice to low 56 bits (`& (2^56 - 1)`) to fill `T[4*block_idx + 0..3]`. **Canonical key encoding**: `DwI64`/`DwTsUs`/`DwDec64` -> 8B LE; `DwI32`/`DwDate32` -> 4B LE; `DwBool` -> 1B (`0`/`1`); `DwF64` -> canonical 8B LE bits (`-0.0 -> 0x0000000000000000`, `NaN -> 0x7FF8000000000000`); `DwF32` -> canonical 4B LE bits (`-0.0f -> 0x00000000`, `NaN -> 0x7FC00000`); strings/bytes -> `u32_le(len) || raw_bytes`. Fixed-width 8B keys XOR `T[i*256 + byte_i]` for `i = 0..7`; variable-length/1B/4B keys initialize `h0 = 0x9E3779B97F4A7C` (`u56`) and fold every canonical byte (`pos = 0..len-1`, counting the 4-byte length prefix) via `h = fxxor (T[((pos & 7) * 256) + (fxand (fxxor h b) 255)]) (fxshr h 8)` (masked to `u56`). **Serialized Wire Layout & Validation**: Absent SBBF sets `bloom_len = 0`; any present SBBF MUST contain `n_blocks` complete 32-byte blocks with **`1 <= n_blocks <= 2048` and `bloom_len == n_blocks * 32`** (fail closed `Err(DwErrCorrupt)` otherwise!). Block `b` (`0 <= b < n_blocks`) occupies bytes `[b*32 .. b*32 + 32)` as **`8` little-endian `u32` lane words `W[b][0..7]`** (`W[b][k]` at byte offset `b*32 + 4*k`), where top `16` bits (`h >> 40`) select block `b = fxmod h_hi n_blocks` and lane `k` (`k = 0..7`) sets bit `lane_k = (h >> (5*k)) & 31` (`1 << lane_k`, LSB = bit 0). **Normative Golden Test Vectors**:
    - `SHA-256(u64_le(T[0..2047]))` = `dbe2aee2b200d771b6e90780020e17c41943cf1e2f0fb2ca432e1e5f13f9c094` (`T[0] = 0xf286e3b06065a5`, `T[2047] = 0x247c9f953ee955`).
    - `DwI64(42)` (`n_blocks=16`) -> `u56=0x46b20ca10bdc95`, `block=2`, `lanes=[21,4,23,23,16,16,18,1]`.
    - `DwI32(-7)` (`n_blocks=16`) -> `u56=0xd05ff83cab0126`, `block=15`, `lanes=[6,9,0,22,10,30,0,31]`.
    - `DwF32(qNaN=0x7FC00000)` (`n_blocks=16`) -> `u56=0x5050cf2e7435a9`, `block=0`, `lanes=[9,13,13,8,7,23,28,25]`.
    - `DwStr("alien")` (`n_blocks=64`) -> `u56=0xe28adc8de9eb87`, `block=10`, `lanes=[7,28,26,19,30,6,18,27]`.
    - **Byte-Level Serialized SBBF Golden (`n_blocks=1`, inserting `DwI64(42)` + `DwI32(-7)`)**: 32 bytes LE hex `4000200010020000010080000000c00000040100000001400100040002000080` (`SHA-256 = 40b6cd4218ac4637d84f0cb1464955d634aea0bf33b8299807b536bd81e659d9`).
    Explicitly **NOT** bit-compatible with Parquet's `xxHash64` SBBF (M2 Parquet import uses 16-bit/21-bit limb multiplication for Parquet interop).
- **Exact Signed Integer `SUM` (`DwI64`, `DwI32`)**:
  - Accumulates in a fixnum-safe **exact 117-bit signed split accumulator `(hi: i64, lo: i64)`** (`lo in [0, 2^56 - 1]`, `hi in [-2^60, 2^60 - 1]`, representing `hi * 2^56 + lo`, holding up to `2^53` max-`i64` rows without overflow).
  - For any input `x` in fixnum range `[-2^60, 2^60 - 1]`, split `x` into `(x_hi, x_lo56)` (`x_lo56 = fxand x (2^56 - 1)`, `x_hi = fxshr_arith x 56`) BEFORE adding to `(hi, lo)` so `lo + x_lo56 < 2^57 < 2^60` NEVER wraps `fx+`! Inputs outside `[-2^60, 2^60 - 1]` route to a separate exact BigInt slow-pass (never executed inside the zero-alloc inner loop).
  - Partial sums stay exact across all morsels until finalization (so partitioning can never turn a cancellable sum into spurious overflow). Finalization returns exact `i64` (or `Err(DwErrOverflow)` if outside signed 64-bit range; optional exact BigInt output for SQL parity with DuckDB `HUGEINT`).
- **Fixed-Point `DwDec64(scale)` (`scale in 0..9`, symmetric domain `[-(2^60 - 1), 2^60 - 1]`)**:
  - Symmetric domain guarantees `|a| <= 2^60 - 1` is ALWAYS a positive fixnum (avoiding `-2^60` wrap in `fx-`; values equal to `-2^60` or outside `[-(2^60 - 1), 2^60 - 1]` are rejected fail-closed with `Err(DwErrOverflow)`).
  - **Addition / Subtraction / `SUM`**: Promote scalar `Dec64` `+`/`-` via exact widened arithmetic (or split `(hi, lo56)` 117-bit accumulation for `SUM`) and check result against `[-(2^60 - 1), 2^60 - 1]` (`Err(DwErrOverflow)`), preventing `|a| + |b| = 2^61 - 2` wrap under `fx+`/`fx-`.
  - **Multiplication**: Uses **sign-magnitude 3-limb 21-bit decomposition**: `|a| = a2*2^42 + a1*2^21 + a0` (`a0, a1, a2 in [0, 2^21 - 1]`). Every pairwise limb product is `< 2^42`, and every partial column sum is `<= 3 * 2^42 < 2^44 << 2^60` (100% impossible to wrap 61-bit `fx*`/`fx+`!).
  - **Rescaling & Overflow Gate**: Rescales the 6-limb base-`2^21` product by `10^scale` (`< 2^30` for `scale in 0..9`) via schoolbook long division across the 6 limbs (each step `rem * 2^21 + limb < 2^51 << 2^60`). Applies exact **round-half-even `+1` carry INSIDE the 6-limb array FIRST** (guarding post-rounding overflow at `2^60 - 1 + 0.5`!), THEN asserts **`q5 == 0 && q4 == 0 && q3 == 0 && q2 < 2^18`** BEFORE fixnum reassembly (`q2 < 2^18` bounds the 3 retained limbs strictly `< 2^60`, eliminating `2^31 * 2^30 = 2^61` `fxshl q2 42` wrap at `scale = 0`!). Mandatory corpus tests `+/- (2^60 - 1) * +/- (2^60 - 1)`, `2^31 * 2^30` at `scale = 0`, `(2^60 - 1) + 0.5` round-up overflow, `scale = 9`, and rejection of `-2^60`.
- **M1a `DwF64`/`DwF32` Disk Encode/Decode**:
  - M1a uses `ml.bin_codec/f64-to-bits` & `bits-to-f64` (fixnum `(lo32, hi32)` pairs, zero BigInts; decode latency microbenched explicitly in M1a!). M1b replaces byte loops with bulk `bytes->f64-vec` / `f64-vec->bytes` runtime memcpy.
- **Validity Bitmaps**: `NotNull` -> `nil` (0 allocs, 0 checks). `Nullable` -> **56 validity bits per `i64-vec` word** (`ceil(N / 56)` words, `[0, 2^56 - 1]`, always unboxed fixnum).
- **Strings (`DwStrDict` & `DwStrView`)**:
  - Collation is exact unsigned UTF-8 byte order (identical to DuckDB default `BINARY` / Polars).
  - **7-byte big-endian unsigned prefix (`u56`)** in `[0, 2^56 - 1]`: **nondecreasing** under byte lexicographic order (0-padding makes `"abc"` and `"abc\0"` share a prefix). Therefore `p1 < p2` implies `s1 < s2` directly, while `p1 == p2` ALWAYS falls through to exact full `(len, bytes)` comparison!
  - **Dictionaries (`DwStrDict`)**: Each stripe tags `dict_mode: Local | Global(dict_epoch, dict_sha256)` so every stripe is self-describing on import/recovery. Canonical `dict_sha256` hashes `SHA-256("ALNDW1-GDICT-V1\0" || u32_le(entry_count) || concat_{id=0..entry_count-1}(u32_le(len(s_id)) || raw_bytes(s_id)))` in strict code-ID order `0..entry_count-1`. **Bijection Requirement**: Every `Local` and `Global` dictionary MUST contain **strictly unique byte strings (zero duplicate strings across distinct IDs)**, enforced by writers AND verified fail-closed (`Err(DwErrCorrupt)`) on open/import BEFORE enabling raw-ID equality (preventing two IDs for the same string from splitting groups or missing joins!). Global dictionaries (manifest-versioned, capped at `<= 65,536` entries AND **`<= 16 MiB` total bytes**; overflow OR projected manifest size `> 24 MiB` soft headroom switches new stripes seamlessly to `Local` and triggers automatic background compaction to retire old epochs/stripes/delete-vectors before hitting the `32 MiB` hard cap; every `ALNDWC1` manifest is capped `<= 32 MiB` checked pre-STATE-3 with `Err(DwErrValueTooLarge)`, retains every dictionary epoch referenced by its active stripes, and retires unreferenced epochs during compaction) share raw equality IDs across stripes ONLY when **BOTH `dict_epoch` AND `dict_sha256` match verbatim**! Cross-epoch, mismatched-hash, or `Local` stripes build a `local_code -> canonical_id` remap (`O(D_stripe)`) before `GROUP BY` or `JOIN` (separately built tables join on canonical string bytes, never raw dict IDs!). `ORDER BY` NEVER compares insertion-order dict IDs directly; it maps via a precomputed `dict_code -> lexical_sort_rank` LUT (unless tagged `DICT_SORTED_ASC`).
  - `DwStrView` stores flat strings per `2,048`-row chunk `(offsets: i64-vec, bytes: str, prefix7: i64-vec)`.
- **ML-Native Columns**: `DwFixedF32(dim)` (per-chunk `f32-vec`), `DwListI64` (`(offsets: i64-vec, values: i64-vec)` matching `ml.recsys/CsrBag`).

### 3.2 Canonical Floating-Point Total Order & Worker-Invariant `SafeNeumaier` Reduction

1. **Canonicalization & Total Order (DuckDB / PostgreSQL compatible)**:
   - Canonicalize `-0.0 -> +0.0` and all `NaN` payloads -> quiet `NaN` (`0x7FF8000000000000`) before hashing, grouping, Bloom insertion, sorting, or `MIN`/`MAX` output (exact diff vs SQLite/`sql` documented in Oracle Diff Table, including `-0.0` print normalization).
   - Total order: `-Inf < finite floats (-0.0 == +0.0) < +Inf < NaN` (`NaN == NaN` and `NaN > +Inf`).
2. **Inf/NaN-Safe Compensated Summation (`SafeNeumaier`) & Explicit Merge Operator**:
   - Ordinary Neumaier arithmetic on `[+Inf, 1.0]` produces `(+Inf - +Inf) = NaN` in `comp`!
   - AlienDW represents every float sum accumulator as **`SafeNeumaier(sum: f64, comp: f64, pos_inf: i64, neg_inf: i64, has_nan: bool, count: i64)`**:
     - `NaN` sets `has_nan = true`; `+Inf`/`-Inf` increment `pos_inf`/`neg_inf` (NEVER touching `sum`/`comp`!).
     - Finite values update Neumaier `(sum, comp)`; if `t = sum + x` overflows to `+/- Inf`, absorb overflow into `pos_inf`/`neg_inf` and reset `(sum, comp) = (0.0, 0.0)`. (Note: absorbing finite overflow as infinity means `[1e308, 1e308, -1e308, -1e308]` yields `NaN` rather than IEEE sequential `+Inf`; explicitly documented in the Oracle Diff Table and test corpus!)
     - **Explicit Merge Operator `safe-neumaier-merge(a, b)`**: combines `has_nan = a.has_nan || b.has_nan`, `pos_inf = a.pos_inf + b.pos_inf`, `neg_inf = a.neg_inf + b.neg_inf`, `count = a.count + b.count`, then applies one Neumaier finite step for `b.sum` into `a.(sum, comp)` followed by one Neumaier finite step for `b.comp` (absorbing any finite overflow identically).
     - Finalize: `count == 0` -> `NULL`; `has_nan` or `(pos_inf > 0 && neg_inf > 0)` -> `NaN`; `pos_inf > 0` -> `+Inf`; `neg_inf > 0` -> `-Inf`; else canonicalize `(sum + comp)` (`-0.0 -> +0.0`). `AVG` computes `finalize() / f64(count)` (`NULL` if `count == 0`).
   - `DwF32` widens to `f64` during `SUM`/`AVG` accumulation (matching `f32-vec-sum` in `docs/api-reference.md:381` and DuckDB).
3. **Scoped Worker-Count-Invariant Reduction (`T=1 == T=W == (defquery)`)**:
   - **Exact Scope**: For any fixed physical stripe/morsel layout (not across table compaction/re-layout):
     - Exact types (`Int`, `Dec64`, `COUNT`, `MIN`, `MAX`): **bit-identical `T=1 == T=W == (defquery)`** across ALL operators (including high-card `RadixHash`).
     - Float `SUM`/`AVG` on `GlobalScalar` and `DirectArray`: every path (`(defquery)`, vectorized `T=1`, parallel `T=W`, SQL) reduces identical `4,096`-row morsels `0 .. M-1` using ONE pinned canonical reduction shape -- **ascending linear `safe-neumaier-merge` fold over `0, 1, ..., M-1`** (M1b SIMD float sums fix the identical 4-lane tree order inside each chunk) -- guaranteeing **bit-identical `T=1 == T=W == (defquery)`**!
     - Float `SUM`/`AVG` on 2-phase high-cardinality `RadixHash` (Q3): in default fast mode (`strict_float_det = false`), Phase 1 pre-combines per-worker partition groups, so floating-point sums and rankings are **explicitly worker-count-dependent** (even at finite/overflow boundaries such as `[0, 1e308, 1e308, -1e308]` where `T=1` overflows to `+Inf` while `T=2` cancels to finite `1e308`!). Whenever worker-count-invariant float sums or Top-K rankings are required, callers enable **`strict_float_det = true`** which preserves per-morsel `SafeNeumaier` partials per group and folds strictly in ascending morsel order `0 .. M-1`.
4. **Total-Order `FltZone` Bounds**:
   - Whenever `non_null_count > 0`, compute effective total-order bounds `[eff_min, eff_max]` over `-Inf < finite < +Inf < NaN`:
     - `eff_min = -Inf` if `HAS_NEG_INF`, else `min_fin` if `fin_cnt > 0`, else `+Inf` if `HAS_POS_INF`, else `NaN`.
     - `eff_max = NaN` if `HAS_NAN`, else `+Inf` if `HAS_POS_INF`, else `max_fin` if `fin_cnt > 0`, else `-Inf`.
   - All 7 comparison predicates (including `= NaN`, `< NaN`, `<= NaN`, `+/- Inf`, `fin_cnt == 0`) prune uniformly against `[eff_min, eff_max]`.

### 3.3 Promotion-Safe Nursery Strategy (`DwExecConfig.nursery_budget`)

Because Alien's guarded FBIP `*-vec-set` copies the full vector when that vector is not writable in place (an old-gen vector inside a `with-arena` scope or a sandbox; outside them packed and flat vectors are updated in place in old-gen too), sizing payload alone is NOT sufficient. AlienDW enforces **three concrete promotion-safety mechanisms** parameterized by explicit `DwExecConfig.nursery_budget` (default `2 MiB`; set to `16 KiB` under `--gc-size 65536` tests -- zero runtime introspection primitive required in M1a!):

1. **Chunked Immutable Materialization (`DW_VEC_LEN = 2048`)**:
   - Output tables, decoded columns, and multi-chunk tensors (e.g., Q6's `100K x 4` `f32` matrix) are built as immutable `2,048`-row chunks (`<= 16 KiB` per 8B col, `<= 32 KiB` per 4-float row chunk) and concatenated at most once at export -- never mutating a multi-MB vector in place.
2. **Per-Morsel Fresh-Nursery Zero-Alloc Accumulation & Canonical Non-Mutating Coordinator Merge (`DirectArray` & `GlobalScalar`)**:
   - For streaming scans over `M` morsels (`4,096` rows = `2` immutable `2,048`-row chunks), decode/filter each chunk FIRST and precompute any `f64` bit-hashes into immutable micro-chunks (`<= nursery_budget / 4`, keeping `f64-to-bits` cons-pair allocations strictly outside the mutable inner loop; M1b replaces `f64-to-bits` with a non-consing `f64-bits-lo/hi` primitive, and M1a GC64K tests cover the prep loop!). Out-of-fixnum `i64` values (`|x| >= 2^60`) route to a dedicated BigInt slow pass. THEN allocate fresh young `DirectArray` accumulators (capped at `cap <= min(4096, prev_pow2(nursery_budget / (bytes_per_slot * 4)))`, verified at runtime against key domain) and execute a **strictly zero-allocation inner loop** over that morsel!
   - **Canonical Promotion-Safe Coordinator Merge**: NEVER mutate a long-lived promoted coordinator `DirectArray` vector in place! Fold immutable morsel partials in strict ascending morsel order `0, 1, ..., M-1` (matching §3.2's single canonical reduction shape), allocating a **fresh young** merged accumulator per fold step (`O(M * cap)` total, never `O(M * cap^2)`!).
3. **Fanout-Bounded Multi-Pass Radix Partitioning & Bounded Fallbacks (`RadixHash` & `HashJoin`)**:
   - Both `RadixHash` AND `HashJoin` (whenever the join build side exceeds `nursery_budget / 4`, grace-hash style) bound scatter fanout `F` so that the entire single scatter slab (`(F + F * buf_rows * slots_per_row) * 8 <= nursery_budget / 4`, where `slots_per_row = ceil(row_bytes / 8)`, e.g. under `nursery_budget = 16 KiB`, `F = 4`, `buf_rows = 32`, `slots_per_row = 2` -> `2,080 B` total including count words!).
   - **Single Contiguous Scatter Slab (Counts + Data Packed Together)**: Instead of separate micro-buffers or a separate `counts` vector (where flushing could promote a sibling vector), scatter writes into **ONE single contiguous packed `i64-vec` slab** of length `F + F * buf_rows * slots_per_row` (slots `[0 .. F-1]` hold the `F` partition counts, slots `[F + p*buf_rows*slots_per_row ..]` hold partition `p`'s buffered rows)! Whenever ANY partition `p` hits `buf_rows`, extract all non-empty partition slices into immutable chunks (chunk metadata accounted in `max_query_mem_bytes`, coalescing small leaf chunks before hash-table build) and allocate **ONE fresh young slab** (zero separate counter or sibling promotion hazard!).
   - Once a leaf partition fits `<= max_slots`, all its immutable chunks and precomputed hashes are already materialized; allocate ONE fresh young hash table and probe/update in a **strictly zero-allocation fast-case inner loop** (string keys reference `(chunk_id, offset, len)` into immutable chunk bytes; out-of-range BigInt keys route to a separate slow pass; `HashJoin` stores **distinct key -> row-run** index ranges so duplicate build-side keys never inflate open-addressed probe chains!).
   - **Skew, Progress, Probe-Length & Candidate-Work Bounds**: Keyed position-sensitive hashing defeats adversarial collisions. Radix size-reduction passes cap at **`max_size_passes = 8`** AND check **strict progress** (`max_child_rows <= 0.75 * parent_rows`): if a pass makes no size reduction or hits `max_size_passes`, OR if ANY partition exceeds **`70%` load factor OR probe-chain length `> 16`**, it retries with the next hash salt (skew-salt counter `<= 4`), then falls back to **immutable sort-merge aggregation / sort-merge join**. Both **HashJoin row-run probes AND sort-merge duplicate-key runs** can examine `sum(d_L * d_R)` candidate pairs (worst-case `O(N * M)` even when `residual_on` rejects all pairs); the candidate-pair inner loop in **BOTH `HashJoin` and sort-merge join** MUST charge `max_exec_steps` and check cancellation every `256` candidate pairs so adversarial many-to-many joins abort cleanly with `Err(DwErrStepLimit)` / `Err(DwErrTimeout)`! Exceeding `max_query_mem_bytes` returns `Err(DwErrMemLimit)`.
4. **Verification Gate**: `tests/dw/` tests forced minor GCs with live builders, partially occupied nursery, and high key skew under `--gc-size 65536`, asserting bounded allocation/copy counts AND bounded wall time.

---

## 4. Storage Format (`ALNDW1`) & Crash-Safe MVCC Catalog (`ALNDWC1`)

### 4.1 `ALNDW1` Columnar Stripe Binary Contract

Stripes flush **BEFORE appending any row** that would exceed ANY reader-enforced cap: `row_count + 1 > 65,536`, `stripe_raw_bytes + next_row_uncomp_bytes > 32 MiB`, **for ANY column `c` (fixed-width, `DwFixedF32`, `DwListI64`, string, or bytes)**, `col_uncomp_bytes[c] + next_cell_uncomp_bytes[c] > 16 MiB`, OR `projected_encoded_len > 64 MiB` (tracking header + data/dict/bitmap pages + chunk dirs + footer + SBBF + trailer). Definition: `uncomp_len` for every column (identical in writer and reader) counts all stripe-local uncompressed data bytes plus validity bitmap bytes (for `Local` `DICT`, uncompressed code array + local dictionary bytes + offsets; for `Global(dict_epoch, dict_sha256)` `DICT`, uncompressed code array + validity bitmaps only -- excluding manifest-resident global dictionary bytes so every stripe is self-verifying!). Total persisted SBBF bytes per stripe are capped **`<= 8 MiB`** (dropping lowest-selectivity filters first if exceeded), and any compressed page where `DEFLATE` output `>= input` automatically falls back to codec `NONE`, guaranteeing every committed stripe satisfies `encoded_file_len <= 64 MiB`! Maximum single cell size is capped at `4 MiB` and maximum single row aggregate uncompressed width at `16 MiB` (rejecting oversized cells/rows fail-closed with `Err(DwErrValueTooLarge)`). In format v1, `chunk_rows` is **fixed at `2048`** (non-2048 rejected fail-closed; final partial chunk has `actual_chunk_rows = row_count - (num_chunks - 1) * 2048`).

```text
+-------------------------------------------------------------------+
| Header (64 bytes, LE; all reserved bytes MUST be 0)               |
|  [0..7]   magic = "ALNDW1\0\0"                                    |
|  [8..9]   major_ver = 1 (u16; != 1 -> fail closed)                |
|  [10..11] minor_ver = 0 (u16)                                     |
|  [12..15] must_understand_flags (u32; unknown bit -> fail closed) |
|  [16..23] row_count (u64; top byte checked 0 -> < 2^56, 1..65536) |
|  [24..27] col_count (u32, checked in 1..1024)                     |
|  [28..31] chunk_rows = 2048 (u32, MUST equal 2048 in v1)          |
|  [32..39] footer_offset (u64; top byte 0, subtraction-checked)    |
|  [40..43] footer_len (u32, MUST equal trailer.footer_len)         |
|  [44..47] header_crc32c (u32 Castagnoli over bytes [0..43])       |
|  [48..63] reserved (16 zero bytes; any non-zero -> fail closed)   |
+-------------------------------------------------------------------+
| Chunk-Framed Column Pages (independently decodable per 2048 rows) |
|  M1a codecs: encoding in {PLAIN, DICT, RLE}, codec in             |
|  {NONE, DEFLATE (via deflate)}. M1b/M2 adds BITPACK & LZ4.    |
|  For each col c in [0..col_count):                                |
|   - Optional dictionary payload + offsets (if DICT), dict_crc32c  |
|   - Per-chunk sub-pages (each with actual_chunk_rows <= 2048):    |
|     * Optional 56b-word validity bitmap (null_crc32c)             |
|     * Encoded data page (page_crc32c)                             |
+-------------------------------------------------------------------+
| Stripe Footer (covered by footer_crc32c)                          |
|  - schema_hash (u60), col_metas[col_count] (offsets, lengths,     |
|    uncomp_len, enc, codec, dict_mode (Local|Global(epoch,sha256)),|
|    chunk_dir_off, chunk_count, dict_count, CRCs)                  |
|  - zone_maps[col_count]: tagged union by DwType:                  |
|      IntZone(min_i64, max_i64, null_cnt, flags)                   |
|      FltZone(min_fin, max_fin, fin_cnt, null_cnt, nan_cnt, flags) |
|      StrZone(min_u56, max_u56, min_str<=64B, max_str<=64B,        |
|              has_max_str, null_cnt, flags)                        |
|      flags bitmask (u16):                                         |
|        bit0=SORTED_ASC, bit1=SORTED_DESC, bit2=ALL_NOT_NULL,      |
|        bit3=HAS_NEG_ZERO, bit4=HAS_POS_INF, bit5=HAS_NEG_INF,     |
|        bit6=HAS_NAN                                               |
|  - Optional Tabulation SBBF (256-bit = 8 x u32 words per block,   |
|    sized ~10 bits/NDV, capped <= 64 KiB/col; omitted if NDV high) |
+-------------------------------------------------------------------+
| Trailer (16 bytes)                                                |
|  footer_len (u32, MUST match header), footer_crc32c (u32),        |
|  magic = "1WDNLA\0\0" (8B)                                        |
+-------------------------------------------------------------------+
```

**Fail-Closed Validation & Trust Tiers**:
- Wide `u64` header fields check the top byte `== 0` (ensuring `< 2^56`) **before** assembling into a fixnum!
- Subtraction-based bounds checks (`off <= file_len && len <= file_len - off`), non-overlapping page ranges, **structural format caps (checked by open & `dw-verify-table!` -> `Err(DwErrCorrupt)`): per-column `uncomp_len <= 16 MiB`, aggregate `sum(uncomp_len) <= 32 MiB`, `encoded_file_len <= 64 MiB`, and total stripe SBBF bytes `<= 8 MiB`** (exceeding a smaller per-query `max_query_mem_bytes` during execution returns `Err(DwErrMemLimit)`, NEVER `Err(DwErrCorrupt)`!), **open-time page-sum check & hard streaming decode cap** (at stripe open, validate that the sum of every chunk's `declared_page_uncomp_len` plus local dict/bitmap lengths equals column `uncomp_len`; on every accessed page decode, the decompressor enforces hard streaming `output_bytes <= declared_page_uncomp_len` DURING decoding -- aborting bombs immediately with `Err(DwErrCorrupt)` before allocating -- and asserts exact `actual_decoded_bytes == declared_page_uncomp_len` so partial-column scans verify every accessed page cleanly!), `dict_count <= row_count` for `Local` dicts, **`Global(dict_epoch, dict_sha256)` cryptographic binding & uniqueness** (on open, verify `0 <= code < global_dict(dict_epoch).len`, exact 32-byte `dict_sha256` match against the manifest dictionary's canonical `ALNDW1-GDICT-V1` hash, AND strict uniqueness of all dictionary strings in BOTH `Local` and `Global` dicts -- `Err(DwErrCorrupt)` on any duplicate string!; M1 rejects ALL standalone `Global`-dict stripes on `TrustUntrusted` import fail-closed with `Err(DwErrInvalidImport)`, deferring verified manifest+dict bundle import to M2!), monotonic `dict_offsets <= len(dict_bytes)`, bounds-checked `0 <= code < dict_count`, exact RLE run sum `== actual_chunk_rows`, and `StrZone` `min_str`/`max_str` capped `<= 64 B` (exact string stored when `<= 64 B`; when truncating `> 64 B`, plain prefix for `min_str <= actual_min`, and for `max_str >= actual_max` increment the **rightmost non-`0xFF` byte** within the 64B prefix and truncate after it, setting `has_max_str = false` only if all 64 bytes are `0xFF`).
- **CRC verification schedule**: Header + trailer + footer CRC32C are checked on stripe open; per-chunk page/null/dict CRCs are checked on first decode of each accessed chunk (and all CRCs checked eagerly by `dw-verify-table!`).
- **Delete-Vector Binary Contract (`ALNDVD1`, `deletes/d_*.alndvd`)**:
  - `32`-byte LE header: `[0..7] magic = "ALNDVD1\0"`, `[8..9] major_ver = 1 (u16; != 1 -> fail closed)`, `[10..11] minor_ver = 0 (u16)`, `[12..15] flags = 0 (u32; non-zero -> fail closed)`, `[16..19] entry_count (u32; <= 1,048,576)`, `[20..23] payload_len (u32; <= 16 MiB; MUST equal file_len - 32)`, `[24..27] header_crc32c (u32 Castagnoli over [0..23])`, `[28..31] payload_crc32c (u32 Castagnoli over bytes [32 .. 32 + payload_len))`.
  - Body (`payload_len` bytes, ALL integer fields **little-endian**): `entry_count` sequential records `(pk_len: u32_le, pk_bytes[pk_len], tx_id: i64_le, seq: i64_le)` with `1 <= pk_len <= 4096`, top-byte check `== 0` ensuring fixnum-safe `1 <= tx_id < 2^56` and `0 <= seq < 2^56`, exact byte sum `== payload_len`, sorted strictly ascending by `(unsigned-byte lexicographic pk_bytes, tx_id, seq)`.
  - **Normative Canonical Primary-Key Byte Encoding (`pk_canonical_bytes`, identical on writers & readers for single and composite PKs)**: `u16_le(pk_col_count) || concat_{j=0..pk_col_count-1}(col_canonical_bytes(pk_j))` where each non-NULL scalar PK column uses the exact §3.1 canonical LE encoding (`DwI64`/`DwTsUs`/`DwDec64` -> 8B LE; `DwI32`/`DwDate32` -> 4B LE; `DwBool` -> 1B; `DwF64` -> canonical 8B LE bits; `DwF32` -> canonical 4B LE bits; strings/bytes -> `u32_le(len) || raw_bytes`; NULL PK columns are forbidden on CDC tables). Writers reject any encoded `pk_canonical_bytes` exceeding `4,096` bytes BEFORE publication (`Err(DwErrValueTooLarge)`). Both open-on-read AND `dw-verify-table!` (including `dw-upgrade-lock-mode!`) verify header/payload CRCs, exact length, field bounds, strict sort order, **AND exact canonical decoding of every record's `pk_bytes` against the table's PK schema** (`u16_le(pk_col_count) == len(schema.pk_cols)`, exact per-column canonical byte consumption with zero trailing bytes, canonical float/bool validation; `Err(DwErrCorrupt)` on any mismatch!).
- **Two Trust Tiers**:
  - `TrustWarehouse`: Files written by this warehouse under its controlled directory; pruning metadata trusted.
  - `TrustUntrusted`: External/imported inputs (in M1, accepted strictly as **caller-supplied bounded byte buffers `<= 64 MiB`** matching `encoded_file_len`, NOT arbitrary filesystem paths!). Defaults to **pruning disabled + full structural/NotNull/sortedness validation on decode**, or explicit `dw-import-verify!` which recomputes `ZoneMap`, `SORTED_ASC`, and SBBF before promoting into `TrustWarehouse`.

### 4.2 `ALNDWC1` MVCC Catalog: Explicit Commit, Recovery & Vacuum State Machines

- `TABLE_META`: CRC32C-checked table metadata recording persistent `(lock_mode: M1_LOCKDIR | M2_FLOCK, mode_epoch: u32, init_synced: u8)`. M1 and M2 engines refuse to open a table whose `lock_mode` mismatches (`Err(DwErrModeMismatch)`).
- **Fenced Atomic Table Initialization (`dw-create-table!`, M1 & M2 Mandatory Durable Gate)**:
  1. Stage the complete new table inside a hidden sibling staging directory `<warehouse_dir>/.<table_name>.<rand16>.creating/` (`stripes/`, `deletes/`, `snapshots/`, `leases/`, `TABLE_META` with `lock_mode = M1_LOCKDIR` (M1) or `M2_FLOCK` (M2), `mode_epoch = 1`, `init_synced = 0`, and initial empty manifest `snapshots/v_0.alndwc` with `commit_kind = NonCdc`, `(0, 0, 0)`).
  2. In M2, call `fd-fdatasync` on `TABLE_META` and `v_0.alndwc`, and `fd-fsync-dir` on `snapshots/`, `stripes/`, `deletes/`, `leases/`, and the staging directory BEFORE publishing!
  3. **Strict No-Replace Publication (Shared Cross-Mode Guard & Guaranteed Cleanup)**: BOTH M1 and M2 `dw-create-table!` acquire the shared warehouse guard `<warehouse_dir>/.create.lockdir` (with offline `dw-break-create-lock!` if stale after a crash in either mode; M2 additionally acquires `<warehouse_dir>/.create.flock (LOCK_EX)`), verify `<table_name>` does NOT exist (even as an empty directory! Returning **`Err(DwErrExists)`** if present -- never allowing POSIX `rename` to silently replace an existing empty directory; on Linux, prefer `renameat2(RENAME_NOREPLACE)` where available to also exclude out-of-band `mkdir`), then atomically publish via `sys-rename(".<table_name>.<rand16>.creating", "<table_name>")` (**mapping any `EEXIST`/`ENOTEMPTY` rename collision to `Err(DwErrExists)`** after removing the staging dir; abandoned `.<table_name>.<rand16>.creating/` dirs are cleaned by offline warehouse sweep; no concurrent reader/writer can EVER see a half-created table!).
  4. **Finalization & Guaranteed Guard Release (BOTH M1 & M2, Success & Every Handled Error)**:
     - **M1**: Release `<warehouse_dir>/.create.lockdir` immediately after step 3 (and unconditionally on EVERY handled error path via cleanup unwind!).
     - **M2**: Acquire `<table_dir>/.commit.flock (LOCK_EX)`, call **`fd-fsync-dir("<warehouse_dir>")`** + **`fd-fsync-dir("<table_dir>")`**, atomically update `TABLE_META` to `init_synced = 1` (preserving `mode_epoch = 1` verbatim!) via unique `TABLE_META.<rand16>.tmp` + `fd-fdatasync` + `sys-rename` + `fd-fsync-dir("<table_dir>")`, and release `.commit.flock`, `.create.flock`, and `.create.lockdir` unconditionally on BOTH success and EVERY handled error path!
  5. **Durable Initialization & Mode-Fence Gate (Commit STATE 0 & Recovery)**: In M2, EVERY commit (including `AlreadyApplied`!) and vacuum checks `TABLE_META.init_synced` under `.commit.flock (LOCK_EX)`: if `init_synced == 0` (e.g., `dw-create-table!` or `dw-upgrade-lock-mode!` crashed right after rename), it FIRST removes any leftover `.commit.lockdir` (if present), runs `fd-fsync-dir("<warehouse_dir>")` AND `fd-fsync-dir("<table_dir>")` (making the table directory entry, lockdir removal, AND `M2_FLOCK` `TABLE_META` record durable!), then flips `TABLE_META.init_synced = 1` preserving `TABLE_META.mode_epoch` verbatim (`TABLE_META.<rand16>.tmp` + `fdatasync` + `rename` + `fsync-dir(table_dir)`) BEFORE entering STATE 1 or returning any durable acknowledgment!
- **Two-Phase Durable Offline M1 -> M2 Upgrade (`dw-upgrade-lock-mode!`)**: Operator ensures zero active M1 processes, acquires `.commit.lockdir` FIRST, then acquires **`.commit.flock (LOCK_EX)` BEFORE Phase 1** (holding `.commit.flock` continuously through Phase 2 so NO concurrent M2 writer can race the upgrade!). Under both locks, reads `CURRENT` FIRST (if present and CRC-valid -> `hint_ver`) then scans `snapshots/v_*.alndwc` (aborting fail-closed with `Err(DwErrCorrupt)` if `hint_ver > v_max`!), asserts `old_mode_epoch < 0xFFFFFFFF` (`Err(DwErrOverflow)` otherwise), runs **full `dw-verify-table!` across EVERY retained `snapshots/v_*.alndwc` manifest AND EVERY referenced stripe (header/trailer/footer/dict/null/page CRC32C & structural bounds) and `ALNDVD1` delete vector (header/payload CRC32C, exact length, field bounds, sort order, and canonical PK decode per §4.1)** (rejecting any M1 power-loss truncated/corrupt data -- including in retained non-head snapshots -- fail-closed with `Err(DwErrCorrupt)` BEFORE publishing `M2_FLOCK`!), then calls **`fd-fdatasync` on EVERY retained manifest, stripe, delete vector, `.superseded` sidecar, and `CURRENT` (only if present)**, and **`fd-fsync-dir` on `stripes/`, `deletes/`, `snapshots/`, `leases/`, `<table_dir>/`, AND `<warehouse_dir>/`**. Let `E_new = old_mode_epoch + 1`:
  1. Publish `TABLE_META` (`lock_mode = M2_FLOCK`, `mode_epoch = E_new`, **`init_synced = 0`**) via unique `TABLE_META.<rand16>.tmp` + `fd-fdatasync` + `sys-rename` + **`fd-fsync-dir("<table_dir>")`** (making `M2_FLOCK` durable BEFORE `init_synced = 1` is ever written -- if crash occurs before `fsync-dir`, recovery sees `init_synced == 0`, cleans `.commit.lockdir`, and fences `<warehouse_dir>` + `<table_dir>` first; if crash occurs after `fsync-dir`, power loss can NEVER revert to `M1_LOCKDIR`!).
  2. Remove `.commit.lockdir` (synced via `fd-fsync-dir("<table_dir>")`), then publish `TABLE_META` (`lock_mode = M2_FLOCK`, `mode_epoch = E_new` preserved verbatim, `init_synced = 1`) via unique `TABLE_META.<rand16>.tmp` + `fd-fdatasync` + `sys-rename` + `fd-fsync-dir("<table_dir>")`, and finally release `.commit.flock`!
- `stripes/s_<ver>_<file_seq>_<rand16>.alndw` (strict basename `^s_[0-9]{1,18}_[0-9]{1,9}_[0-9a-f]{16}\.alndw$`)
- `deletes/d_<ver>_<file_seq>_<rand16>.alndvd` (strict basename `^d_[0-9]{1,18}_[0-9]{1,9}_[0-9a-f]{16}\.alndvd$`)
- `snapshots/v_<version>.alndwc` (`^v_[0-9]{1,18}\.alndwc$`), plus optional CRC32C-checked expiry sidecar `snapshots/v_<version>.superseded` (`^v_[0-9]{1,18}\.superseded$`, written atomically via `.tmp` + `fdatasync` + `rename` + `fsync-dir`)
- `leases/r_<uuid>.lease` (M2 online reader leases)
- `CURRENT` (64-byte CRC32C-checked **advisory acceleration hint ONLY**; temp writes use `^CURRENT\.[0-9a-f]{16}\.tmp$`)

#### Commit State Machine (M1 Single-Writer & M2 Multi-Writer Durable)

```text
STATE 0 (VERIFY_MODE_AND_ACQUIRE_LOCK):
  - Verify `TABLE_META.lock_mode` matches active runtime mode (fail closed on mismatch!).
  - M1 (`M1_LOCKDIR`): atomic `sys-mkdir <table_dir>/.commit.lockdir` (returns Err(DwErrLocked)
        if held; stale lock requires explicit offline `dw-break-lock!` after confirming writer dead).
  - M2 (`M2_FLOCK`): `fd-open(.commit.flock, FD_O_RDWR|FD_O_CREAT|FD_O_NOFOLLOW)` + exclusive
        kernel `fd-flock(LOCK_EX)` (kernel auto-releases on process death).

STATE 1 (RESOLVE_AND_VALIDATE_HEAD_UNDER_LOCK):
  - Read `CURRENT` (if present and CRC-valid -> `hint_ver`) FIRST, THEN scan `snapshots/v_*.alndwc`
    (ignoring `*.tmp`) to find highest committed `N`. (Reading `CURRENT` before scanning ensures
    monotonic commits never produce a false `hint_ver > N`!)
  - If `hint_ver > N`, unlock and **FAIL CLOSED with `Err(DwErrCorrupt)`** (lost head manifest).
  - **Validate head manifest `v_N` (CRC32C + canonical schema + referenced file existence)**
    BEFORE any commit decision or mutation (fail closed with `Err(DwErrCorrupt)` on failure!).
  - **CDC Lineage, Idempotency, Intra-Batch & Predecessor Continuity & Baseline Monotonicity Gate (Evaluated BEFORE `expected_parent`!)**:
    * Every CDC-backed manifest persists the unified fixnum-safe checkpoint tuple **`(source_id: u56, stream_incarnation: u56, last_complete_tx_id: u56)`** (canonical non-CDC / unbootstrapped tuple is **`(0, 0, 0)`**; all active CDC sources use `1 <= source_id < 2^56`, `1 <= stream_incarnation < 2^56`; supported CDC source ranges matching `ALNDVD1` wire encoding are **`0 <= snap_tx_id < 2^56`**, **`1 <= tx_id < 2^56`**, **`0 <= prev_tx_id < 2^56`**, and **`1 <= event_seq < 2^56`** (giving tombstone `seq in [0, 2^56 - 1]`); ANY batch or baseline carrying an out-of-range `source_id`, `stream_incarnation`, `snap_tx_id`, `tx_id`, `prev_tx_id`, or `seq` is rejected fail-closed with **`Err(DwErrOverflow)`** BEFORE staging!). `last_complete_tx_id = 0` is reserved strictly for a **source incarnation with ZERO committed transactions** (a zero-row table after a committed `DELETE` retains the `tx_id >= 1` of that last committed transaction!), with the incarnation's first committed transaction (`tx_id >= 1`) carrying `prev_tx_id = 0`.
    * **Source Lineage & Incarnation Check (FIRST -- before any idempotency/overlap/baseline decision!)**:
      - For CDC delta batches carrying `(source_id >= 1, stream_incarnation >= 1)` and a **source-verified contiguous slice** `[(prev_0, tx_0), ..., (prev_{k-1}, tx_{k-1})]` (`k >= 1`):
        0. Assert `head.source_id != 0` (else unlock & return **`Err(DwErrNotBootstrapped)`**).
        1. Assert `batch.source_id == head.source_id` (else unlock & fail closed with terminal **`Err(DwErrSourceMismatch)`**), THEN assert `batch.stream_incarnation == head.stream_incarnation` (else unlock & fail closed with retryable **`Err(DwErrIncarnationMismatch)`** -- NEVER accepting or returning `AlreadyApplied` for a batch from a different shard or restored stream incarnation!).
        2. **Intra-Batch Sanity & Contiguity Check**: Assert `prev_0 >= 0 && prev_0 < tx_0` and for every `i in 1..k-1`, `prev_i == tx_{i-1} && tx_{i-1} < tx_i` (reject any malformed or internally gapped batch such as `[105, 120]` missing `110` fail-closed with `Err(DwErrCdcGap)`!). Let `tx_lo = tx_0`, `tx_hi = tx_{k-1}`.
        3. If `tx_hi <= head.last_complete_tx_id`: in M2, FIRST call `fd-fsync-dir("snapshots")` to guarantee `v_N` is durably persisted on disk (closing the crash-before-fsync retry window!), then unlock and return idempotent `Ok(AlreadyApplied)`.
        4. If `tx_lo <= head.last_complete_tx_id < tx_hi`: unlock and return `Err(DwErrPartialOverlap)` (caller drops `tx_i <= head.last_complete_tx_id` from the front of the contiguous slice and **preserves the authentic source `prev_j` of the first remaining transaction** -- NEVER synthesizing `prev` from `head.last_complete_tx_id`!).
        5. **Head-to-Batch Predecessor Continuity Check**: Verify `prev_0 == head.last_complete_tx_id`! If `prev_0 != head.last_complete_tx_id`, unlock and **FAIL CLOSED with `Err(DwErrCdcGap)`** (triggering full `DbChangeGap` resync -- guaranteeing NO complete transaction can EVER be skipped either before OR within a batch, even with sparse `tx_id`s!).
      - For CDC `DbChangeGap` / initial full-replacement baseline commits tagged `(source_id >= 1, stream_incarnation >= 1, snap_tx_id >= 0)`:
        1. If table already has a CDC baseline (`head.source_id != 0`), assert `baseline.source_id == head.source_id` (else terminal **`Err(DwErrSourceMismatch)`** -- re-pointing to a different `source_id` requires an explicit offline admin command).
        2. Reject `baseline.stream_incarnation < head.stream_incarnation` with `Err(DwErrStaleBaseline)`; if `baseline.stream_incarnation == head.stream_incarnation`:
           - If `snap_tx_id < head.last_complete_tx_id`, return `Err(DwErrStaleBaseline)`.
           - If `snap_tx_id == head.last_complete_tx_id` and `head.commit_kind == Baseline` at `(source_id, stream_incarnation, snap_tx_id)`, call M2 `fd-fsync-dir("snapshots")` and return idempotent `Ok(AlreadyApplied)`; if `head.commit_kind in {Delta, NonCdc}` at `snap_tx_id`, proceed to publish the full replacement baseline (logically equivalent checkpoint).
           - If `snap_tx_id > head.last_complete_tx_id`, proceed to publish the full replacement baseline advancing `last_complete_tx_id := snap_tx_id` (the standard `DbChangeGap` resync path).
        3. If `baseline.stream_incarnation > head.stream_incarnation` (explicit restored/rebuilt source epoch), allow full replacement resetting `(stream_incarnation, last_complete_tx_id := snap_tx_id)`.
      - For `NonCdc` maintenance commits (e.g., compaction) on a CDC-backed table: MUST copy `(source_id, stream_incarnation, last_complete_tx_id)` verbatim from `head` (never clearing or altering the CDC checkpoint!).
  - Verify `N == expected_parent` (else unlock & return `Err(DwErrConflict)`).
  - Verify **`N < 999_999_999_999_999_999`** (`10^18 - 1`, ensuring `N+1` stays within the 18-digit `^v_[0-9]{1,18}\.alndwc$` scan grammar AND 61-bit fixnum range) and planned per-commit file count **`file_seq < 1_000_000_000`** (`[0-9]{1,9}` basename grammar, ALSO re-checked on every file allocation in STATE 2 before publish; else unlock & return `Err(DwErrOverflow)`!).
  - Assert `snapshots/v_<N+1>.alndwc` does NOT exist (else unlock & return `Err(DwErrCorrupt)`).

STATE 2 (STAGE_DATA):
  - Write new immutable stripes & delete vectors using unique `<rand16>` names
    (M2: `FD_O_CREAT|FD_O_EXCL|FD_O_NOFOLLOW`, `fd-fdatasync` each file, then
    `fd-fsync-dir("stripes")` AND `fd-fsync-dir("deletes")`).
  - Write complete manifest (recording `timestamp_us`, `commit_kind: Baseline | Delta | NonCdc`,
    `(source_id, stream_incarnation, last_complete_tx_id)`, etc.)
    to unique temp `snapshots/v_<N+1>.<rand16>.tmp` (M2: `fd-fdatasync` temp manifest).

STATE 3 (PUBLISH -- READER-VISIBLE LINEARIZATION POINT):
  - Atomic `sys-rename("snapshots/v_<N+1>.<rand16>.tmp", "snapshots/v_<N+1>.alndwc")`.
    (Readers NEVER see a 0-byte or partial manifest!)

STATE 4 (DURABLE_ACK & HINT):
  - M2: `fd-fsync-dir("snapshots")` -> **durable acknowledgement point**.
  - Write `CURRENT.<rand16>.tmp` -> (M2: `fd-fdatasync`) -> `sys-rename` to `CURRENT`
    -> (M2: `fd-fsync-dir(table_dir)`).
  - Release lock.
```

**Failure Schedule (Process Crash vs. Power Loss) & Fail-Closed Open**:
- **Process crash** in STATE 2 (before rename): `v_<N+1>.alndwc` does not exist; abandoned `.tmp` and unreferenced stripes are ignored on open and cleaned up safely by vacuum under lock.
- **Process crash** between STATE 3 (rename) and STATE 4 (`CURRENT` update): `snapshots/` scan on next open or commit finds complete CRC-valid `v_<N+1>.alndwc` (never hidden by stale `CURRENT`, never overwritten!). A CDC retry hits the STATE 1 idempotency check BEFORE `expected_parent`, runs `fd-fsync-dir("snapshots")` in M2 to ensure durability, and returns `Ok(AlreadyApplied)`.
- **Power loss**:
  - In M1 (buffered OS writes, no `fdatasync`): power loss can persist `CURRENT` ahead of `v_<N+1>.alndwc`, leaving `CURRENT > v_max`; open, commit, and vacuum all fail closed with `Err(DwErrCorrupt)` until offline operator repair (`dw-repair-truncate!`).
  - In M2: power loss before STATE 4 `fd-fsync-dir("snapshots")` may either keep the complete CRC-valid `v_<N+1>` or leave clean `v_N` (never a partial manifest). "Zero silent rollback" applies strictly to **durably acknowledged** snapshots (post-STATE 4 in M2).
- **Fail-Closed Open (Read-`CURRENT`-First Ordering, Metadata vs. Decode Integrity)**: Open checks `TABLE_META.lock_mode`, **reads advisory `CURRENT` FIRST (getting `hint_ver` if present and CRC-valid), THEN scans `snapshots/v_*.alndwc` (ignoring `*.tmp`) to resolve `v_max`**! Because snapshot versions advance monotonically, reading `CURRENT` before scanning ensures a concurrent healthy commit can only yield `v_max >= hint_ver`, NEVER a false `hint_ver > v_max`! If `hint_ver > v_max`, open fails closed (`Err(DwErrCorrupt)`). Open validates the target snapshot (`v_max` or requested `AS OF VERSION v_target`) manifest CRC32C, canonical schema equality, and stripe/delete-vector file existence (`O(num_stripes)` metadata check); stripe header/footer CRCs are checked on stripe open and chunk page CRCs on first chunk decode (or all eagerly in `dw-verify-table!`). Any failure returns `Err(DwErrCorrupt)` -- NEVER silent rollback!

#### Offline Vacuum (M1) & Race-Free Lease + Vacuum State Machine (M2)

- **M1 (`M1_LOCKDIR`) -- Offline Vacuum ONLY**: Because M1 lacks kernel shared/exclusive locks (`fd-flock`), **online vacuum is explicitly disabled in M1** (eliminating any check-then-write renewal race!). M1 maintenance runs exclusive offline `dw-vacuum-offline!` under `.commit.lockdir` with zero active readers.
- **M2 (`M2_FLOCK`) -- Separate Two-Lock Hierarchy (`.commit.flock -> .lease.flock`)**:
  - Writers acquire ONLY `.commit.flock (LOCK_EX)` -- readers NEVER block on writer commits or stripe `fdatasync`!
  - Readers acquire ONLY `.lease.flock (LOCK_SH)` briefly during initial pin and lease renewal (and release immediately before scanning -- zero self-deadlock with same-process commits!).
  - Vacuum acquires `.commit.flock (LOCK_EX)` FIRST, then `.lease.flock (LOCK_EX)` SECOND. (Note: while vacuum briefly waits for active readers to release `.lease.flock (LOCK_SH)` during pin/renew -- microsecond critical sections -- commits wait on `.commit.flock`; normal reads hold NO lock!)
- **Persisted `superseded_at_us` Sidecar Ordering (M2)**:
  - For non-head `v_k`, `superseded_at_us(v_k) = min{ manifest(v_m).timestamp_us | v_m > v_k retained }` (or CRC32C-checked `snapshots/v_k.superseded` when `v_{k+1}` expires while `v_k` is pinned).
  - Following Step 4's mandatory pre-unlink `fd-fsync-dir("snapshots")` barrier and BEFORE unlinking `v_{k+1}` while `v_k` remains pinned, Vacuum writes `snapshots/v_k.superseded.<rand>.tmp` -> `fd-fdatasync` -> `sys-rename` to `snapshots/v_k.superseded` -> `fd-fsync-dir("snapshots")`, and unlinks `v_k.superseded` only after `v_k` itself is unlinked!
- **Serialized Reader Lease, Monotonic Clock Domain & Non-Revivable Renewal Protocol (M2 -- Head & `AS OF VERSION` Reads)**:
  - **Deployment Scope & Clock Domain Contract**: M2 local-FS online-lease MVCC targets **Linux `>= 5.6` (with `/proc/self/ns/time`), single host, single Linux time namespace, and local POSIX filesystem (no NFS)** (non-Linux hosts or kernels lacking `/proc/self/ns/time` run M1/offline vacuum or fail closed with `Err(DwErrUnsupported)` on M2 online lease APIs). All lease deadlines use `sys-time-ns` (verified `CLOCK_MONOTONIC` in `src/xa_air_rt_w1_sys.aln:3553` & `src/xa_air_rt_pal.aln:587` -- immune to wall-clock NTP jumps!) paired with `(boot_id, time_ns_id)` (read from `/proc/sys/kernel/random/boot_id` and `/proc/self/ns/time`). Every lease stores `(boot_id, time_ns_id, pinned_version, mono_heartbeat_us, ttl_us)`. Any lease whose `boot_id != current_boot_id` belongs to a dead prior boot and is immediately reaped; any lease matching `current_boot_id` with **`time_ns_id != current_time_ns_id`** fails closed with **`Err(DwErrClockDomain)`** BEFORE evaluating expiry (never comparing cross-namespace `CLOCK_MONOTONIC` offsets! Recovery from a dead foreign-namespace lease uses explicit offline `dw-reap-leases-offline!` under `.commit.flock (LOCK_EX) -> .lease.flock (LOCK_EX)` once operators confirm zero active readers). Disclosed behavior: unpinned snapshot `retention_us` uses wall-clock `timestamp_us`/`now_us` (safe for all pinned readers, though a large forward wall-clock jump can expire unpinned historical snapshots early -> `Err(DwErrNotFound)` on `AS OF VERSION`).
  - **Initial Pin (Head or Historical `AS OF VERSION target_ver`)**: Acquire `.lease.flock (LOCK_SH)` -> check `TABLE_META.mode_epoch` -> read `CURRENT` first then scan `snapshots/v_*.alndwc` to resolve `v_max` (fail closed if `hint_ver > v_max`) -> set `v = target_ver` if `AS OF VERSION` requested else `v_max` -> **validate `snapshots/v_<v>.alndwc` exists and passes manifest CRC32C + schema + referenced file existence** (matching Open validation; returning `Err(DwErrNotFound)` if expired/absent or `Err(DwErrCorrupt)` if corrupt!) -> write `leases/r_<uuid>.<rand>.tmp` `(boot_id, time_ns_id, pinned_version=v, mono_heartbeat_us=mono_now, ttl_us=T)` -> `sys-rename` to `leases/r_<uuid>.lease` -> release `.lease.flock`. (Protects historical `AS OF VERSION` reads identically to head reads!)
  - **Non-Revivable Single-Owner Renewal & Irreversible Expiry Latch**: Each lease `r_<uuid>.lease` has strictly **ONE non-cloneable owner handle (coordinator-owned; `pmap` workers receive only a read-only heartbeat snapshot)** with an **irreversible `expired` latch**, at most ONE renewal in flight, and **strictly non-overlapping read vs. renewal turns** (renewal runs only between coordinator read steps -- NEVER concurrently with a read guard -- so a renewal can NEVER publish or extend a handle after a read guard has observed expiry!). Once ANY read guard (coordinator or `pmap` worker, propagating `DwErrLeaseExpired` back to the coordinator!) or renewal observes `mono_now >= mono_heartbeat_us + ttl_us`, the handle latches `expired = true` permanently and rejects every subsequent read or renewal with `Err(DwErrLeaseExpired)`. Renewal checks `!expired` -> acquires `.lease.flock (LOCK_SH)` -> verifies `TABLE_META.mode_epoch` AND `boot_id == current_boot_id` AND `time_ns_id == current_time_ns_id` AND `mono_now < old_mono_heartbeat_us + ttl_us` AND `snapshots/v_<v>.alndwc` STILL exists! If expired OR manifest absent, latches `expired = true`, releases lock, and returns **`Err(DwErrLeaseExpired)`** without writing! Otherwise writes+renames renewed lease (`new_mono_heartbeat_us >= old_mono_heartbeat_us`), advances in-memory `mono_heartbeat_us` only after rename succeeds, and releases `.lease.flock`. Because Vacuum holds `.lease.flock (LOCK_EX)`, renewal and expiry are strictly serialized (zero TOCTOU!).
  - **Mid-Read Expiry Guard (ALL Leased File Reads & Error Paths)**: Readers check `mono_now < mono_heartbeat_us + ttl_us` **BOTH before AND after EVERY leased file open/read -- stripes, delete vectors, AND manifests -- INCLUDING when an open/read fails with `ENOENT`/I/O error**! If expired (before read, after read, OR after a failed read due to post-expiry vacuum unlink), discard any partial data and return **`Err(DwErrLeaseExpired)`** (NEVER misreporting a post-expiry vacuum unlink as `Err(DwErrNotFound)` or `Err(DwErrCorrupt)`!).
- **Vacuum Protocol (M2 holds `.commit.flock (LOCK_EX) -> .lease.flock (LOCK_EX)`; M1 offline holds `.commit.lockdir`)**:
  1. Verify `TABLE_META.lock_mode` and acquire lock(s); read `CURRENT` first then scan `snapshots/v_*.alndwc` -> fail closed (`Err(DwErrCorrupt)`) if `hint_ver > v_max`.
  2. **Pre-Mutation Validation FIRST**: Validate **EVERY** `snapshots/v_*.alndwc` manifest in place (CRC32C + canonical schema + referenced stripe/delete-vector existence) AND check every live-boot `leases/*.lease` for `time_ns_id == current_time_ns_id` (aborting fail-closed with `Err(DwErrCorrupt)` or `Err(DwErrClockDomain)`!) BEFORE mutating or unlinking ANY file! Only after all checks pass, clean abandoned `*.tmp` in `snapshots/`, `stripes/`, `deletes/`, `CURRENT.*.tmp`, AND (in M2 under `.lease.flock (LOCK_EX)`, where zero reader pins/renewals can be in flight!) reap abandoned `leases/*.tmp`, prior-boot `leases/*.lease` (`boot_id != current_boot_id`), and expired `leases/*.lease` using the **exact same `mono_now > mono_heartbeat_us + ttl_us + mono_grace` threshold** as Step 3!
  3. **Read Active Pins (M2)**: Scan remaining live `leases/*.lease` (all matching `(current_boot_id, current_time_ns_id)` with `mono_now <= mono_heartbeat_us + ttl_us + mono_grace`) to collect `active_pins`.
  4. **Pre-Unlink Durability Barrier & Expire Unpinned Snapshots**: Identify every `v_k < v_max` where `superseded_at_us(v_k) + retention_us < now_us` AND `k not in active_pins`. If the expiration set is non-empty:
     - **M2 Pre-Unlink Barrier (Mandatory!)**: FIRST call **`fd-fsync-dir("snapshots")`** BEFORE unlinking ANY predecessor manifest `v_k < v_max`! (Guarantees `v_max` -- even if its writer crashed between STATE 3 rename and STATE 4 `fsync-dir` -- is durably persisted on disk BEFORE the last previously acknowledged `v_k` can ever be unlinked, preventing double-loss on power cut!)
     - Atomically persist any required `v_j.superseded` sidecars (`tmp` + `fdatasync` + `rename` + `fsync-dir`), then unlink expired `v_k.alndwc` (and their `v_k.superseded`).
  5. **Unconditional Pre-Sweep Durability Barrier & Data Sweep**:
     - **M2 Unconditional `fd-fsync-dir("snapshots")` Barrier**: ALWAYS call **`fd-fsync-dir("snapshots")`** BEFORE unlinking ANY committed data file (`s_*.alndw` in `stripes/` or `d_*.alndvd` in `deletes/`; abandoned `*.tmp` files unlinked in Step 2 can never be referenced by any committed manifest) -- **EVEN WHEN Step 4's expiration set was empty!** (Handles the crash-restart case where a prior vacuum unlinked an expired manifest and crashed before its post-unlink `fsync-dir`, guaranteeing a power cut can NEVER resurrect an unlinked manifest whose data files were swept!)
     - Delete committed stripes/delete vectors in `stripes/` or `deletes/` NOT referenced by any remaining `snapshots/v_*.alndwc`. Release lock(s).

---

## 5. Query Compilation, Execution Engine & Verified Optimizer

### 5.1 Relational Algebra, 3VL Semantics, Error Policy & Optimizer Matrix (`plan.aln`)

Typed `DwPlan` ADT: `Scan`, `Filter`, `Project`, `HashAgg`, `HashJoin(Inner|Left|Semi|Anti|NullAwareAnti, keys, residual_on)`, `AsofJoin(Inner|Left, Le|Lt|Ge|Gt)`, `AnnTopK`, `TopN`, `Sort`, `Limit`, `Empty`.

**Explicit 3VL, Bag, Empty-Input & Error Policy**:
- `Filter` keeps rows iff predicate is `Some(true)`.
- `HashJoin`: `NULL != NULL`; `residual_on` evaluates ONLY during join matching (non-equi `ON` predicates on `Left` join produce NULL-extended unmatched left rows, never dropping them!).
- `HashAgg`: `NULL == NULL` (one NULL group). `COUNT(*)` counts all rows; `COUNT(col)` counts non-NULLs. `GlobalAgg(group_keys = [], Empty)` emits **1 row** (`COUNT=0, SUM/MIN/MAX/AVG=NULL`, tracked via `seen_nonnull`); grouped `HashAgg` over `Empty` emits **0 rows**.
- `NOT EXISTS` -> `AntiJoin`. `NOT IN` handles BOTH nullable left operands (`NULL NOT IN (1) -> UNKNOWN`, `NULL NOT IN () -> TRUE`) AND nullable right operands (`1 NOT IN (2, NULL) -> UNKNOWN`) via `NullAwareAntiJoin` (or rejects unsupported correlated forms with `Err(DwErrUnsupported)`).
- **Error-Preservation Policy**: Any rewrite that reorders, splits, pushes down, or eliminates evaluations (`Filter` split/merge, pushdown past `Project`, projection pruning, pushdown past `Join`) requires that **BOTH the moved predicate AND every expression whose evaluation could be skipped or reordered (including `residual_on`, sibling `WHERE` terms, and projected expressions)** are statically total (`error-free`). Any potentially-erroring expression (checked division, checked cast, checked `Dec64` rescale) is marked `ImpureError` and acts as a strict rewrite barrier!

**Verified Optimizer Rewrite Matrix**:

- **Conjunctive Filter Split / Merge:**
  - **Verified Preconditions:** Both preds total (`error-free`)
  - **Named Lean Theorem (`DwOptProofs.lean`):** `filter_and_split_merge`
- **Unsatisfiable `WHERE` Fold (`Empty`):**
  - **Verified Preconditions:** Filter context ONLY; child exprs total; never removes `GlobalAgg` 1-row output!
  - **Named Lean Theorem (`DwOptProofs.lean`):** `filter_unsat_empty`
- **Projection Pruning:**
  - **Verified Preconditions:** Dropped exprs total & unreferenced
  - **Named Lean Theorem (`DwOptProofs.lean`):** `project_prune_equiv`
- **Filter Pushdown Past `Project`:**
  - **Verified Preconditions:** Pred AND all other projected exprs total; pred uses pass-through cols
  - **Named Lean Theorem (`DwOptProofs.lean`):** `filter_push_project`
- **Filter Pushdown Past `Join`:**
  - **Verified Preconditions:** Pushed pred AND `residual_on` AND sibling join filters ALL total; `Inner`: both; `Semi`/`Anti`: left; `Left`: left only (right only after null-rejecting check on null-extended right row converts `Left -> Inner`!)
  - **Named Lean Theorem (`DwOptProofs.lean`):** `filter_push_inner`, `filter_push_semi_anti`, `left_null_reject_to_inner`, `left_right_push_counterexample`
- **Build Min/Max & SBBF Pushdown:**
  - **Verified Preconditions:** Canonical equality; all skipped/reordered probe exprs & `residual_on` total; **`Inner` & `Semi` probe ONLY** (forbidden on `Left` preserved & `Anti`!)
  - **Named Lean Theorem (`DwOptProofs.lean`):** `bloom_inner_semi_sound`, `bloom_left_anti_forbidden`
- **Zone-Map / Sorted-Chunk Pruning:**
  - **Verified Preconditions:** `TrustWarehouse` (or validated import); total-order `[eff_min, eff_max]`; all non-pushed predicates/projections on skipped stripes are total (so pruning cannot hide a checked-expression error; tested explicitly!)
  - **Named Lean Theorem (`DwOptProofs.lean`):** `zm_skip_*` (16 `Int` theorems)
- **Parallel Partial-Agg Split:**
  - **Verified Preconditions:** Exact `Int` `SUM`, `COUNT`, `AVG(sum,cnt)`, `DwTotalOrder` `MIN`/`MAX`
  - **Named Lean Theorem (`DwOptProofs.lean`):** `agg_monoid_*` (6 theorems)

### 5.2 Hygienic Staged Query Compiler (`(deftable)` + `(defquery)` in `query_dsl.aln`)

- `(deftable events ...)` binds compile-time column names, `DwType`, nullability, canonical schema descriptor, and `u60` `schema_hash`.
- `(defquery q1 :table events ...)` resolves columns at compile time, emits an O(1) entry guard validating canonical schema binding (`schema_hash` + schema-id match, failing closed with `Err(DwErrSchemaMismatch)`), uses fresh gensym binders for all internal loop variables, rejects column/parameter name clashes at macro-expansion time, keeps all template helper references module-qualified (`dw.*`, zero struct type names in macro bundles for Tier-1 macro cache hits), bounds emitted AST size, and factors helpers `<= 150 LOC`.
- **Honest M1a Scope**: `(defquery ...)` compiles single-table **Scan + Filter + Project + GlobalScalar / Per-Morsel DirectArray Aggregation** (using the exact same canonical ascending linear `0..M-1` `safe-neumaier-merge` fold so `(defquery)` and vectorized `DwPlan` outputs are bit-identical!). At entry, `(defquery ...)` checks `(null (dw-table-delete-vectors tbl))` and falls back transparently to the vectorized merge-on-read engine when CDC delete vectors are present. Joins, high-card `RadixHash`, and `ASOF JOIN` run on the vectorized `DwPlan` engine in M1 (labeled accurately in benchmarks!), with multi-operator macro codegen deferred to M2.

### 5.3 Vectorized Operators, Complete `ASOF JOIN` & `ANN_TOPK`

- **Scan (`exec_scan.aln`)**: `2,048`-row chunks, `SelVec`, late materialization (per-chunk decode skip when `sel_len == 0`), per-stripe dict LUT filtering.
- **Aggregation (`exec_agg.aln`)**: Per-morsel fresh-nursery `GlobalScalar` / runtime-checked `DirectArray`, fanout-bounded multi-pass seeded `RadixHash` with sort-merge skew fallback, bounded `K`-element packed heap `TopN` using total order + deterministic tie-break.
- **Hash Join (`exec_join.aln`)**: Flat open-addressed packed hash table + NDV-sized tabulation SBBF + `[min, max]` pushdown (`Inner`/`Semi` only) + `residual_on` evaluation.
- **Complete `ASOF JOIN` Contract (`exec_join.aln`)**:
  - `AsofJoin(left, right, eq-keys, ts-key, join-kind: Inner | Left, op: Le | Lt | Ge | Gt, tolerance: (? i64), avail_filter: (? (col, cutoff_col)), tie-break: LastSeq | FirstSeq)`.
  - **Symmetric tolerance**: `tol < 0` rejected fail-closed (`Err(DwErrInvalidArg)`). Backward (`Le`/`Lt`): `right_ts <=/< left_ts` and checked `(left_ts - right_ts) <= tol`. Forward (`Ge`/`Gt`): `right_ts >=/> left_ts` and checked `(right_ts - left_ts) <= tol`.
  - **NULL rules**: NULL `eq-key`, NULL `ts-key`, or NULL `left.cutoff_ts` never matches (emits NULL right cols in `Left` mode, drops row in `Inner` mode); right rows with NULL `right.avail_ts` are NEVER inserted into the availability sweep tree (never treated as "always available"!).
  - **Compaction-Stable Tie-Breaking (Independent of Backward/Forward Direction)**: Every ingested row carries a persisted monotonic logical sequence `_row_seq` (or explicit tie-break key) preserved verbatim across compaction. Matching ALWAYS executes in **two steps**: (1) find the nearest qualifying timestamp `ts*` (maximum `right.ts <=/< left.ts` for backward `Le`/`Lt`, or minimum `right.ts >=/> left.ts` for forward `Ge`/`Gt`), THEN (2) among rows sharing `(eq_key, ts*)`, select `max(_row_seq)` for `LastSeq` (tree lookup at `(ts*, +Inf)`) or `min(_row_seq)` for `FirstSeq` (tree lookup at `(ts*, -Inf)`) -- guaranteeing identical `FirstSeq`/`LastSeq` semantics regardless of backward vs. forward direction!
  - **Per-Cutoff Availability / Backfill Anti-Leakage & Complexity**:
    - **Without `avail_filter`**: `O(N + M)` linear two-pointer merge ONLY when both tables carry verified **global composite `(eq_key, ts)` sort order** across stripes; otherwise radix-partition + per-partition sort (`O(N log N + M log M)`, charged explicitly in Q6!).
    - **With per-row `avail_filter` (`right.avail_ts <= left.cutoff_ts`)**: Partition by `eq_key`; within each key group, sort left rows by `cutoff_ts` ascending (`O(N log N)`) and non-NULL-avail right rows by `avail_ts` ascending (`O(M log M)`); sweep `cutoff_ts` inserting newly available right rows (`right.avail_ts <= left.cutoff_ts`) into a per-group balanced ordered tree keyed by `(right.ts, _row_seq)`, find nearest `ts*`, and apply step (2) `FirstSeq`/`LastSeq` lookup! Exact total complexity: **`O(N log N + (N + M) log M)`** per group (charged explicitly; guarantees zero backfill leakage for arbitrary per-row cutoffs!). Historical table-level PIT reconstruction uses `AS OF VERSION` snapshots.
- **Filtered `ANN_TOPK` (`ml_bridge.aln`)**: Explicitly approximate (`ml.ann`), with configurable over-fetch factor and fallback to exact filtered brute-force scan when post-filter survivors `< k`; gated by recall@K tests.

### 5.4 Parallelism (`exec_par.aln` Stock / `exec_acr.aln` M2)

- **Fine-Grained Canonical Morsels**: Surviving stripes slice into `4,096`-row (`2`-chunk) morsels `0 .. M-1`, assigned in balanced chunks to `W` workers (`W <= 64`, within `pmap`'s `<= 126` read-only borrow path).
- **Scoped Worker-Invariant Merge**: Workers return compact per-morsel partials (`SafeNeumaier` / 117-bit `IntSum` / `DirectArray`) folded in fixed ascending morsel order `0 .. M-1` (`T=1 == T=W` bit-identical for all exact aggs and for `GlobalScalar`/`DirectArray` float aggs; see §3.2 for the fast-mode `strict_float_det = false` 2-phase `RadixHash` float caveat).
- **Two-Phase Exact Parallel High-Card Group-By + Top-K (Q3)**:
  - **Phase 1**: Workers scan disjoint morsels and produce `W` hash-partitioned partial aggregates (partitioned by `hash(key) % W`, so every key's complete partials route to ONE partition `p`).
  - **Phase 2**: Worker `p` merges all workers' partition-`p` partials (yielding exact full aggregates per key!) and extracts its exact local Top-K (`K` rows); main merges `W * K` rows -> exact global Top-K. Full Phase 1 + Phase 2 time and cross-heap return bytes are measured and charged honestly in Q8!

---

## 6. Ecosystem Integration, SQL Subset & Resource Governor

### 6.1 AlienDB Zero-ETL Bridge (`db_bridge.aln` Pure, `db_cdc_actor.aln` M2)

`db` is live on `origin/main` (`916dfe4c`). `format.aln` vendors its own Castagnoli CRC32C so standalone AlienDW has zero mandatory dependency on `db`; `db_bridge.aln` is opt-in.
- **Initial Snapshot Ingest (Standalone PIT Snapshot & Mandatory Subscribe-First Live-CDC Handoff)**: Maps `db.types/TableSchema` -> `DwSchema`, adopts `db.store/ColSegment` (zero-copy if `<= 2048` rows, chunk-split otherwise), runs the **shared baseline PK validator** on EVERY row BEFORE publishing (rejecting ANY NULL PK component with **`Err(DwErrInvalidArg)`** and ANY encoded `pk_canonical_bytes > 4,096` bytes with **`Err(DwErrValueTooLarge)`** as a terminal operator error so baseline rows can NEVER admit keys that later `ALNDVD1` updates/deletes cannot encode!), and publishes ALL THREE fields of the unified CDC checkpoint tuple atomically from the **SAME `DbSnap` object**: **`(source_id = snap.source_id, stream_incarnation = snap.stream_incarnation, last_complete_tx_id = snap.tx_id)`** (NEVER mixing `shard.*` metadata with `snap.tx_id` across a restore boundary!; `snap.tx_id = 0` strictly when the incarnation has **ZERO committed transactions** -- a zero-row snapshot after a committed `DELETE` MUST retain that last committed `tx_id >= 1`! -- matching `prev_tx_id = 0` on the incarnation's first committed transaction `tx_id >= 1`, or `snap.tx_id >= 1` otherwise; base rows carry `(_cdc_tx_id = snap.tx_id, _cdc_seq = 0)`). **Live-CDC Handoff Rule**: Standalone snapshot ingest produces a point-in-time table snapshot ONLY; starting or attaching live CDC streaming (whether on a fresh table OR after a standalone snapshot!) MUST execute the **fenced subscribe-first protocol** (`DbChangeGap` Resync Steps 1 -> 2 -> 3 below: subscribe FIRST -> capture `DbSnap` -> publish baseline -> drain deltas) so NO commit between snapshot capture and subscription can EVER be missed even if the source subsequently goes idle!
- **Lossless Transaction-Framed CDC State Machine, Upsert Suppression & Delete Vectors**:
  - **Base & Delta Row Watermarks**: Base snapshot rows carry `(_cdc_tx_id = snap_tx_id, _cdc_seq = 0)` (`0 <= snap_tx_id < 2^56`). All CDC events inside a transaction `tx_id` (`1 <= tx_id < 2^56`) carry 1-based monotonic `seq` in `[1, 2^56 - 1]` (out-of-range `tx_id`/`seq` rejected fail-closed with `Err(DwErrOverflow)` before staging, matching `ALNDVD1` wire bounds!), and delete-vector entries store `(pk_canonical_bytes, tx_id, seq)` (supporting arbitrary and composite PKs!).
  - **Transaction Framing, Bounded In-Flight Buffer & Upsert Supersession**: Incoming `DbChangeMsg` events buffer per `tx_id` inside a **bounded in-flight transaction buffer** (`max_inflight_tx_bytes` and `max_inflight_tx_ops`, separate from the complete-transaction queue) until complete transaction commit (if the in-flight buffer overflows on a huge/stalled transaction, discard all partial in-flight transactions without advancing `last_complete_tx_id` and enter the `DbChangeGap` resync state machine at step 1 charging the unified `resync_retries` budget below!). On commit, collapse multiple ops on the same `pk` within one `tx_id` to its final op at `(tx_id, max_seq)`:
    - Final **`Put(pk, val)`** at `(tx_id, max_seq)` writes **BOTH** the new delta row `(pk, val, tx_id, max_seq)` **AND** a supersession tombstone `(pk_bytes, tx_id, max_seq - 1)` in the delete vector!
    - Final **`Del(pk)`** at `(tx_id, max_seq)` writes a delete-vector tombstone `(pk_bytes, tx_id, max_seq)`.
    - Rows, delete vectors, and `last_complete_tx_id` commit together in ONE atomic `ALNDWC1` snapshot -- the watermark NEVER advances past an incomplete transaction!
  - **Read-Path Merge**: Suppresses any base or delta row `r` iff a delete-vector entry exists for `r.pk` with lexicographic `(del_tx, del_seq) > (r.tx, r.seq)`. Thus a `Put` at `(2, 5)` emits tombstone `(2, 4)` which suppresses all prior versions `(1, *)` and base `(1, 0)` while leaving the new `(2, 5)` row visible, and `Del; Put` or `Put; Del` within one transaction resolves cleanly! Manifest-only `COUNT(*)` shortcuts are **strictly disabled** whenever `delete_vectors` is non-empty!
  - **Lossless Subscribe-First / `DbChangeGap` Resync State Machine (Unified Retry Budget, Terminal Source-Mismatch Gate, Works for Bootstrap, Sparse `tx_id`s, Zero-Row-After-Delete, Idle DBs & Restores)**:
    * **Unified Retry Budget & Terminal Errors**: A single `resync_retries` counter (cap **`max_resync_retries = 8`** with exponential backoff -> terminal **`Err(DwErrResyncExhausted)`**) governs **EVERY retryable Step 1 restart across Steps 1, 2, and 3**, and resets to `0` ONLY after a baseline publishes cleanly AND buffered events drain cleanly (entering live steady-state). Permanent **`Err(DwErrSourceMismatch)`** (table already bound to a different `source_id`), NULL PK **`Err(DwErrInvalidArg)`**, and oversized PK **`Err(DwErrValueTooLarge)`** are **TERMINAL operator errors** and NEVER restart Step 1!
    1. Register a fresh subscriber with `DbShard`; `DbShard` returns an explicit atomic subscription fence **`(sub_source_id, sub_incarnation, stream_start_tx_id)`** (co-designed M2 extensions to the former in-process `db-shard-subscribe` API, removed with `acr_shard` in the AlienDB Tier-1 pruning; live multi-shard CDC now flows through `db.acr_dist_stream`, where `db` durably bumps `stream_incarnation` on any restore/PITR/rebuild that can reuse `tx_id`s, keeps `stream_start_tx_id = last_committed_tx_id` even if all rows were deleted, using `0` strictly for an incarnation with zero commits, and guarantees every complete committed txn of `(sub_source_id, sub_incarnation)` with `tx_id > stream_start_tx_id` is delivered in order unless `DbChangeGap` or an incarnation-change notice is emitted). If the table already has `head.source_id != 0 && sub_source_id != head.source_id`, fail immediately with terminal **`Err(DwErrSourceMismatch)`**! Buffer incoming events inside the bounded in-flight transaction buffer and bounded complete-transaction queue (if a `DbChangeGap`, an **incarnation-change notice** even with zero subsequent txns, in-flight buffer or queue overflow, OR any event with `ev_incarnation != sub_incarnation` arrives, discard all buffered/partial state without advancing `last_complete_tx_id`, increment `resync_retries`, and restart at step 1; any event with `ev_source_id != sub_source_id` fails terminally with `Err(DwErrSourceMismatch)`!).
    2. Capture immutable `DbSnap` carrying atomic **`(snap.source_id, snap.stream_incarnation, snap.tx_id)`** where `snap.tx_id` is the **exact `tx_id` of the last committed transaction visible in `DbSnap`** (`0` strictly when the incarnation has **ZERO committed transactions** -- a zero-row snapshot after a committed `DELETE` MUST retain that `DELETE`'s `tx_id >= 1`, NOT `0`!). **BEFORE comparing `snap.tx_id` against `stream_start_tx_id`**: if `snap.source_id != sub_source_id`, fail terminally with `Err(DwErrSourceMismatch)`; if `snap.stream_incarnation != sub_incarnation` OR `snap.tx_id < stream_start_tx_id`, discard snapshot & queue, increment `resync_retries`, and restart at step 1! Run the **exact same shared baseline PK validator** on EVERY row BEFORE publishing: reject ANY NULL PK component with **`Err(DwErrInvalidArg)`** and ANY canonical PK `> 4,096` bytes with **`Err(DwErrValueTooLarge)`** as a **terminal error surfaced to the operator** (never looping back to step 1!).
    3. Atomically publish a **full replacement baseline snapshot** (replacing ALL prior `active_stripes` and `delete_vectors`, NOT appending!) tagged with `commit_kind = Baseline` and the exact atomic `DbSnap` tuple `(snap.source_id, snap.stream_incarnation, last_complete_tx_id = snap.tx_id)` (with base rows tagged `(snap.tx_id, 0)`). **Concurrent-writer outcomes on baseline publish**:
       - On `Ok(Committed)` or `Ok(AlreadyApplied)`: proceed below.
       - On `Err(DwErrSourceMismatch)`: fail **terminally** (never restart Step 1!).
       - On `Err(DwErrConflict)`: refresh current table `head` (`expected_parent := head.ver`); if `head.source_id != 0 && snap.source_id != head.source_id`, fail terminally with `Err(DwErrSourceMismatch)`; if (`head.source_id == 0` OR (`snap.stream_incarnation > head.stream_incarnation` OR (`snap.stream_incarnation == head.stream_incarnation && snap.tx_id >= head.last_complete_tx_id`))) AND `conflict_retries < 8`, increment `conflict_retries` and retry publishing this baseline against the new `expected_parent`; otherwise discard the snapshot and queue, increment `resync_retries`, and restart at step 1!
       - On `Err(DwErrStaleBaseline)`: discard the snapshot and queue, increment `resync_retries`, and restart at step 1 with a fresh subscription!
       **ONLY for buffered events already verified to match `(snap.source_id, snap.stream_incarnation)`**, discard events with `tx_id <= snap.tx_id`, and drain ALL remaining buffered complete transactions (`tx_id > snap.tx_id`) in contiguous batches through the STATE 1 lineage + intra-batch + predecessor continuity fence (handling delta outcomes uniformly during BOTH buffered drain AND live steady-state, resetting `conflict_retries := 0` per baseline attempt and per delta batch after a successful commit: `Ok(Committed)` / `Ok(AlreadyApplied)` -> advance; `Err(DwErrPartialOverlap)` -> trim `tx_i <= head.last_complete_tx_id` preserving authentic `prev_j` and retry; `Err(DwErrConflict)` -> refresh `expected_parent` and retry up to `conflict_retries < 8`, else discard queue, increment `resync_retries`, and restart at step 1; any `Err(DwErrCdcGap)`, `Err(DwErrIncarnationMismatch)`, standalone incarnation-change notice, or incoming event with a new incarnation discards the queue, increments `resync_retries`, and restarts at step 1; `Err(DwErrSourceMismatch)` and any unlisted error such as `Err(DwErrValueTooLarge)` or `Err(DwErrOverflow)` fail terminally!). **ONLY AFTER the buffered queue has drained cleanly** (including zero buffered events on an idle source) -- transitioning into live steady-state -- **reset `resync_retries := 0`**!
- **Landed Shared M2 `src/` `fd-*` Syscalls (Live on `origin/main` @ `88b88af`, `src/xa_air_rt_w1_fd.aln`)**: `fd-open` (`FD_O_RDONLY=0`, `FD_O_WRONLY=1`, `FD_O_RDWR=2`, `FD_O_CREAT=4`, `FD_O_EXCL=8`, `FD_O_TRUNC=16`, `FD_O_APPEND=32`, `FD_O_NOFOLLOW=64`, `O_CLOEXEC` always forced), `fd-pread` (`<= 64 MiB`), `fd-pwrite`, `fd-pread-u8`, `fd-pwrite-u8`, `fd-write-append`, `fd-fdatasync`, `fd-ftruncate`, `fd-fsync-dir`, `fd-flock` (`1=LOCK_SH`, `2=LOCK_EX`, `4=LOCK_NB`, `8=LOCK_UN`), `fd-size`, `fd-close`.

### 6.2 Alien-ML & AlienWeb Integration
- **Alien-ML**: `ml_bridge.aln` (pure `--caps none`) shares compatible immutable `2,048`-row chunks directly with `ml.tensor`/`featprep`/`ann` (explicit 1-copy flatten for multi-chunk tensors). `ml_ffi_bridge.aln` (`!ffi`, non-ACR M2) uploads explicitly into pinned `libalien_ml_rt.so` DLPack/GPU buffers.
- **AlienWeb (`server_alnr.aln`, `--acr` M2)**: Implements `ALNR` v1 + `ABV1` (`16B` LE header, `kind 1..10`, odd `stream_id:u32`, `payload_len <= 16 MiB`, canonical `RpcCode 0..17`, `u60 schema_hash`, contiguous `i64-vec`/`f64-vec` `ABV1` payloads, `ColumnarStreamCap` item+byte `CREDIT` flow control).

### 6.3 Standalone SQL Subset (`sql_parser.aln`) & Resource Governor
- **Explicit M1a SQL Grammar Subset**: `SELECT [DISTINCT] <exprs> FROM <table_name> [AS alias] [(INNER|LEFT|SEMI|ANTI|LEFT ASOF|INNER ASOF) JOIN ... ON <expr>] [WHERE <expr>] [GROUP BY <exprs>] [HAVING <expr>] [ORDER BY <expr [ASC|DESC] [NULLS FIRST|LAST]>] [LIMIT n [OFFSET m]]`, `WITH <cte> AS (...)`, literals, arithmetic, comparisons, `BETWEEN`, `IN`/`NOT IN`, `IS [NOT] NULL`, `LIKE [ESCAPE]`, `CASE WHEN`, `COUNT(*|col)`, `SUM`, `AVG`, `MIN`, `MAX`. Unsupported syntax (correlated subqueries, window frames, `ROLLUP/CUBE`, DDL/DML mutations) fails closed with `Err(DwErrUnsupportedSql)`.
- **Strict Governor & Cancellation Architecture**:
  - **Pure Deterministic Budgets (enforced inside `--caps none` core)**: `max_sql_bytes = 65536`, `max_tokens = 8192`, `max_ast_nodes = 4096`, `max_ast_depth = 64` (checked during recursion, not post-parse!), `max_exec_steps` (checked at every chunk scan, join probe & every `256` candidate pairs in hash/sort-merge runs, agg insert, codec block, and metered UDF primitive!), `max_query_mem_bytes` (explicit cumulative byte counter across decoded chunks, hash tables, `ASOF` per-group ordered trees, sort-merge run buffers, join fan-out, and `pmap` return estimates), `max_result_rows`, `allow_cross_join = false`.
  - **Effectful Wall-Clock & Server Limits**: Effectful shells (`storage.aln`, `exec_par.aln`, `server_*.aln`) additionally enforce `query_timeout_ms` via cooperative cancellation checkpoints, `max_conns`, PG message cap `16 MiB`, HTTP body cap `1 MiB`, and ACR-side total queued-byte + concurrent-query caps independent of client `CREDIT`. Non-loopback bind is **refused fail-closed** unless BOTH auth AND `acr_tls` are enabled.
  - **Entropy Injection**: Per-query random `hash_seed` is generated by the effectful shell and passed explicitly in `DwExecConfig.hash_seed` (pure core remains 100% deterministic for any given `DwExecConfig`).

---

## 7. Formal Verification & Operational Testing

### 7.1 Model-Level Lean 4 Proofs (`bench/verify/dw/DwOptProofs.lean`, Lean `4.36.0`, Init-Only, `0 sorry`)

Verified via `make verify-dw` invoking `lean` directly (zero Mathlib dependency; uses local `DwTotalOrder` typeclass; `#print axioms` strictly allowlisted to `propext`, `Quot.sound`, `Classical.choice`; `0 sorry`, `0 sorryAx`). Bridged to `lib/dw/` via Lean `#eval` conformance vectors executed as mandatory unit tests:

- **`Int` Zone-Map Pruning:**
  - **Count:** **16**
  - **Model Types & Named Theorems:** `7` ops (`<, <=, =, >=, >, <>, BETWEEN`) x `{NotNull, Nullable}` + `IS NULL` / `IS NOT NULL` over `Int` / `Option Int` (`zm_skip_*`). (Float & `u56`-prefix pruning are verified operationally, not modeled here.)
- **3VL & Bag Relational Rewrites:**
  - **Count:** **8**
  - **Model Types & Named Theorems:** Over `Option Bool` + `List.Perm`: `filter_and_split_merge`, `filter_unsat_empty`, `project_prune_equiv`, `filter_push_project`, `filter_push_inner`, `filter_push_semi_anti`, `left_null_reject_to_inner`, `left_right_push_counterexample` (incl. `residual_on` preservation).
- **Exact / Total-Order Agg Monoids:**
  - **Count:** **6**
  - **Model Types & Named Theorems:** `agg_monoid_int_sum`, `agg_monoid_count`, `agg_monoid_avg_pair`, `agg_monoid_min`, `agg_monoid_max`, `agg_morsel_partition_equiv` (over `Int` & local `DwTotalOrder`; IEEE `f64` explicitly excluded).
- **Bloom Semi-Join Soundness:**
  - **Count:** **3**
  - **Model Types & Named Theorems:** `bloom_insert_mono`, `bloom_inner_semi_sound`, `bloom_left_anti_forbidden`.
- **`ASOF JOIN` Causality & Ties:**
  - **Count:** **3**
  - **Model Types & Named Theorems:** `asof_backward_avail_causality` (availability filter BEFORE nearest event-time), `asof_forward_causality`, `asof_tie_seq_det`.
- **Bounds & Conditional MVCC:**
  - **Count:** **7**
  - **Model Types & Named Theorems:** `bounds_sub_no_overflow`, `pages_non_overlap`, `chunk_rows_partition`, `mvcc_snap_immutable_cond`, `mvcc_version_mono_cond`, `mvcc_lease_gc_safe_cond`, and layout bounds (explicitly conditional on atomic publish + lease protocol).
- **Wave 5E Lakehouse, Windows & Sketches:**
  - **Count:** **10**
  - **Model Types & Named Theorems:** `mvcc_vacuum_reclaims_unreferenced`, `raft_catalog_cas_linearizable`, `raft_content_addressed_no_overwrite`, `rangeSum_split`, `van_herk_block_decomp_exact`, `asof_within_tol_exact`, `bitset_probe_range_exact`, `lakehouse_gc_prefix_disjoint`, `lakehouse_gc_protects_live_and_meta`, `hll_register_max_monoid`.
- **Total:**
  - **Count:** **53 public (`57` total)**
  - **Model Types & Named Theorems:** Plus executable contract checks via `--verify-native` in `lib/dw/verify_dw.aln`.

### 7.2 Operational & Differential Verification (`tests/dw/run_dw_tests.aln`)

- **3-Tier Oracles**: (1) `lib/dw/ref_eval.aln` (independent naive 3VL/bag evaluator mirroring Lean, plus optimized-vs-unoptimized plan differential); (2) `lib/sql.aln` public API (with documented NaN/overflow diff table); (3) External DuckDB (`2.0.1`) & system SQLite3 (version logged verbatim per run; tested on `3.36.0`) oracle when available (prints `[SKIP]` if absent; ASOF oracle dedupes ties on DuckDB where tie policy is unspecified).
- **Mandatory Edge-Case & Fault Corpus**: Empty tables (`GlobalAgg` 1 row vs grouped 0 rows), 1-row tables, all-NULLs, `+/- 2^60`, `+/- (2^63-1)`, `-2^63`, `Dec64` `+/- (2^60-1) * +/- (2^60-1)` & `2^31 * 2^30` at `scale=0,9` & `(2^60-1)+0.5` round-up overflow, `-0.0`/`+0.0`, `NaN` payloads, `+/- Inf`, `[+Inf, 1.0]`, `[1e308, 1e308, -1e308, -1e308]`, `[1e16, -1e16, 1.0]`, `NOT IN` with NULLs on left/right/empty RHS, `LEFT JOIN ... ON` residual predicates, CDC insert->update / `Del+Put` in one tx / base-row update / cross-shard source mismatch (terminal `DwErrSourceMismatch`) / incarnation mismatch (`DwErrIncarnationMismatch`) / stale baseline / baseline retry after publish before dir `fsync` / same-incarnation baseline replacing a delta or `NonCdc` compaction head at `snap_tx_id == head.last_complete_tx_id` / incarnation-bump resync + standalone incarnation-change notice / zero-commit `snap_tx_id = 0` bootstrap (`prev = 0`) & zero-row-after-delete retaining `tx_id >= 1` / standalone baseline followed by one source commit before subscribe-first live attach on an idle source (asserting the commit is captured without waiting for another write) / oversized or NULL baseline PK rejected at both Initial Ingest and Resync Step 2 (`DwErrValueTooLarge` / `DwErrInvalidArg`) / in-flight transaction buffer overflow discarding partial state & restarting Step 1 without advancing watermark / repeated post-baseline drain-time gap failures exhausting `max_resync_retries = 8` -> `DwErrResyncExhausted` / `file_seq` overflow at `10^9`, vacuum crash after manifest unlink before `fsync-dir` followed by restart sweeping data (asserting unconditional pre-sweep `fsync-dir("snapshots")`), corrupt `ALNDVD1` delete vector in a retained non-head snapshot during `dw-upgrade-lock-mode!` (asserting `Err(DwErrCorrupt)` and `M2_FLOCK` NOT published), foreign-namespace lease (`DwErrClockDomain`) + `dw-reap-leases-offline!`, post-expiry stripe / delete-vector / manifest failed I/O -> `DwErrLeaseExpired`, SBBF table SHA-256 + byte-level serialized golden vectors, `ASOF` ties/NULLs/negative tolerance/backfill availability, truncated/bit-flipped/decompression-bomb/path-traversal files, forced minor-GC skew tests under `--gc-size 65536`.
- **Mandatory Gates**: `-O1 == -O2 == GC64K` parity + GC64K allocation/latency gate, `./build/alien-test --only 0`, `alien-fmt --check`, `0 !dyn`, pre/post zero-stock-cost binary comparison (M1a), Stock-vs-ACR negative compile checks, and GCC `-Werror` + Clang ASan/UBSan on any `!ffi` code (M2).

---

## 8. Small-Scale-First Benchmark Plan & Fair Iteration Loop

### 8.1 Dataset (`N = 1,000,000` rows, Deterministic `seed = 42`)

- **`events`** (`1,000,000` rows = `15` full `65,536`-row stripes + `1` partial `16,960`-row stripe = `16` stripes; fixed-width numeric columns = **`68 B/row`** = `68 MB` before validity bitmaps and strings):
  - `ts: DwTsUs` (8B, sorted ascending), `unsorted_val: DwI64` (8B, uniform unsorted `[0, 10^9)`), `user_id: DwI64` (8B, `[0, 50_000)` Zipf+uniform), `category_id: DwI32` (4B, `[0, 64)`), `region: DwI32` (4B, `[0, 8)`), `qty: DwI32` (4B, `[1, 20]`), `price: DwF64` (8B), `discount: DwF64` (8B), `amount: DwF64` (8B), `opt_metric: Nullable DwF64` (8B, 10% NULLs), `country: DwStrDict` (32 codes), `url: DwStrDict` (1,024 URLs, ~18% `"https://shop/"`), `raw_tag: DwStrView` (~250K distinct strings, ~10% starting with `"promo-42-"`).
- **`users`** (`50,000` rows): `user_id` (PK), `segment: DwI32` (`[0, 16)`), `tier: DwI32` (`[0, 4)`), `signup_ts: DwTsUs`.
- **`labels`** (`100,000` rows, unique `(user_id, label_ts)`): `user_id: DwI64`, `label_ts: DwTsUs`, `clicked: DwI32`.

### 8.2 The 10 Small-Scale Queries & Honest M1a Arm Labels

- **Q1:**
  - **Query Pattern:** Sorted-Range Filtered Agg (`ts BETWEEN t0 AND t1 AND region = 3 AND amount > 10.0`)
  - **M1a Native Arm:** Staged `(defquery)` + Vectorized `DwPlan`
  - **Fairness Controls:** Identical sort order & 65,536 row-groups in rivals
- **Q2:**
  - **Query Pattern:** Low-Card Group-By (`GROUP BY category_id` [64])
  - **M1a Native Arm:** Staged `(defquery)` + Vectorized `DwPlan`
  - **Fairness Controls:** Runtime-detected `DirectArray` (never hardcoded)
- **Q3:**
  - **Query Pattern:** High-Card Group-By + Top-20 (`GROUP BY user_id` [50K] `ORDER BY rev DESC, user_id ASC LIMIT 20`)
  - **M1a Native Arm:** Vectorized `DwPlan` (explicitly NOT labeled staged)
  - **Fairness Controls:** Deterministic tie-break (`rev DESC, user_id ASC`)
- **Q4:**
  - **Query Pattern:** Star-Schema Hash Join + Filter + Group-By (`events JOIN users ON user_id WHERE tier >= 2 AND ts >= t0 GROUP BY segment`)
  - **M1a Native Arm:** Vectorized `DwPlan`
  - **Fairness Controls:** Identical build/probe inputs
- **Q5:**
  - **Query Pattern:** Dict String Prefix Filter + Group-By (`WHERE url LIKE 'https://shop/%' GROUP BY country`)
  - **M1a Native Arm:** Vectorized `DwPlan`
  - **Fairness Controls:** DuckDB `ENUM` & Polars `Categorical` given parity
- **Q6:**
  - **Query Pattern:** ML PIT `ASOF JOIN` + `[100K, 4]` `f32` Feature Prep (`labels LEFT ASOF JOIN events ON user_id, events.ts <= label_ts`)
  - **M1a Native Arm:** Vectorized `DwPlan` + `ml_bridge` (sort & concat cost charged!)
  - **Fairness Controls:** SQLite & DataFusion marked `N/A` (no native ASOF)
- **Q7:**
  - **Query Pattern:** Cold-Process File-to-Result (Warm OS Page Cache, explicitly labeled): `ALNDW1` vs **DuckDB `.duckdb`**, DuckDB/Polars/DataFusion Parquet, SQLite `.db` (Q1+Q2)
  - **M1a Native Arm:** Staged + Vectorized; separately reports I/O, CRC32C, decode, exec
  - **Fairness Controls:** SQLite `.db` noted as B-tree row-store baseline
- **Q8:**
  - **Query Pattern:** Multi-Core Scaling (`T=8` vs `T=1` on Q1-Q4; SQLite marked `N/A`)
  - **M1a Native Arm:** `exec_par.aln` (two-phase exact Q3 charged in full!)
  - **Fairness Controls:** Matched `SET threads=T`, `POLARS_MAX_THREADS=T`, `target_partitions=T`
- **Q9:**
  - **Query Pattern:** Unsorted + Nullable + Multi-Key Group-By (`WHERE unsorted_val > 500000000 GROUP BY region, category_id` -> `COUNT(*), COUNT(opt_metric), SUM(opt_metric)`)
  - **M1a Native Arm:** Vectorized `DwPlan`
  - **Fairness Controls:** Tests unsorted scan + 56b NULL bitmap + `COUNT(col)`
- **Q10:**
  - **Query Pattern:** High-Card Non-Dict `DwStrView` Literal Prefix (`WHERE raw_tag LIKE 'promo-42-%'` -> `COUNT(*), SUM(amount)`)
  - **M1a Native Arm:** Vectorized `DwPlan`
  - **Fairness Controls:** Uses `-` (no unescaped SQL `_` wildcard!)

### 8.3 Rigorous Protocol & Falsifiable Scorecard Criteria

- **Verified Installed Rivals**: DuckDB `2.0.1`, Polars `2.2.0`, PyArrow `26.0.1`, DataFusion `55.0.0`, SQLite (`sqlite3` system library version logged verbatim per run; invoked via clean venv `sys.executable`, zero telemetry wrappers).
- **Three Regimes**: (1) Warm prepared/in-memory (Arrow/NumPy fetch excluding Python row marshaling; reports AlienDW Native, Dynamic `DwPlan`, AND Legacy SQL side by side); (2) Cold-process file-to-result (warm OS page cache); (3) **Frozen Held-Out Generalization Suite** (TPC-H SF1 `Q1, Q3, Q5, Q6, Q12, Q14` + ClickBench subset, frozen before M1b tuning!).
- **Statistical & Parity Discipline**: Pinned cores (`taskset`), **30 interleaved iterations** after 5 warmups, reporting p50, p95, peak RSS, effective threads. Canonical output check: **exact equality** for all `Int`/`Dec64`/string/count outputs; separate `NaN`/`Inf` equality check + finite tolerance `|a-b| <= max(1e-12, 1e-9 * max(|a|, |b|))`; deterministic Top-20 boundary check (no near-ties within `1e-9` at rank 20/21 in seeded dataset).
- **Falsifiable M1b Stopping Rule**: Run up to **3 measured profile -> compiler/runtime fix -> adversarial review -> re-benchmark cycles** targeting median p50 `<=` best rival on Q1-Q10 (`T=1` & `T=8`) and competitive parity on the frozen held-out TPC-H SF1 / ClickBench suite; any remaining gap is documented with hardware counter evidence (`perf stat` instructions/cycles/LLC/bandwidth).

---

## 9. Unified Milestone Roadmap (`M1a -> M1b -> M2 -> M3`)

**Status on `main`:** AlienDW is now an **AlienQL (`AQL`)-only** analytical lakehouse comprising **52 modules** in `lib/dw/`, **150 public (`159` total)** `#print axioms`-verified Lean 4 theorems, **33 core test suites** (`88` multi-mode + AArch64 package checks), and the asynchronous ALDW streaming C ABI (`ext/ml/rt_dw_stream*`). For the live module map, deployment footprint, and reproduction commands, see the **[AlienDW User Guide](../../dw.md)**; the sections below preserve the original milestone design record and initial M1a budgets (note that the legacy SQL parser/engine and PGWire modules listed in the historical M1a/Wave 6C plan were retired in favor of pure AlienQL execution and `dw.sql_render` export-only rendering).

*Historical design milestone summary (original M1a-Wave 6C plan):*

- **M1a (Landed -- Zero `src/` Changes, Pure Core, Proofs, Tests & Honest Baseline)**: Pure `lib/dw/` core modules (§10), Lean 4 `0 sorry` theorems (now expanded to `53` public / `57` total) + `#eval` conformance vectors, `-O1`/`-O2`/`GC64K` tests, Wave R0 Phase 0, zero-stock-cost SHA-256 parity, cross-model adversarial review APPROVE, and Q1-Q10 scorecard.
- **M1b / M1c (Landed -- Profile-Driven General-Purpose `src/` Acceleration & Benchmark Iteration)**: Separate reviewed `src/` PRs: inline `i32`/`f32`/`u8` vec refs & nursery-fast-path `*-vec-set`, bulk `bytes<->*-vec` copy, hardware Castagnoli `crc32c`, SIMD range-filter/gather/min/max, and AVX2 vectorized kernels.
- **M2a & M2b (Landed -- Durable Multi-Writer Storage, Out-of-Core Streaming, Arrow/Parquet & Wire Servers)**: Durable `fd-flock` + online reader leases + `fd-pread`/`io_uring` 20M-row out-of-core streaming (`exec_stream.aln`, `storage.aln`), live HTAP CDC actor (`db_cdc_actor.aln`), pure-Alien Arrow IPC (`codec_arrow.aln`) & Parquet (`codec_parquet.aln`), multi-protocol ACR wire server (`server_wire.aln`), filtered `ANN_TOPK` (`ml_bridge.aln`), and compile-time UDF JIT (`query_dsl.aln`).
- **M3 & Waves 5A-6C (Landed -- Distributed Lakehouse, TPC-H 22, Multimodal, Full SQL, 1B-Row Multi-GPU OLAP & PG v3 Wire Server)**: `acr_raft` catalog & SigV4 S3 (`lakehouse.aln`), distributed ACR scatter-add shuffle & `acr_chaos` DST (`dist_exec.aln`), multi-socket TCP/`ALNX1` + Arrow Flight + Iceberg v2 + S3 GC (`dist_net.aln`, `codec_iceberg.aln`), Snappy/Zstd/LZMA + windows + HLL/t-digest sketches + CBO + 22-query TPC-H (`exec_window.aln`), multimodal BM25+HNSW + Gorilla TSDB/ASOF (`multimodal.aln`), full pure SQL engine (`sql_engine.aln`, `sql_engine_util.aln`), native Alien PTX/CUDA single-A100 60M-row & 8x A100 1B-row multi-GPU OLAP (`gpu_kernels.aln`, `gpu_exec.aln`, `gpu_multi.aln`), and Wave 6C loopback PostgreSQL v3.0 wire protocol codec & ACR TCP server (`pgwire_codec.aln`, `pgwire_server.aln`).

---

## 10. Module Inventory & Wave R0 Size Budget (`<= 2,000 LOC` / file, `<= 150 LOC` / fn)

- **`lib/dw/schema.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** `DwType`, `DwSchema`, canonical check + `u60` `schema_hash`, `(deftable)`
  - **Budget LOC:** `<= 650`
  - **Caps:** `none`
- **`lib/dw/column.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Packed vecs, 56b `ValidityBits`, `DictStrCol` (`u56` BE prefix), `SafeNeumaier`, tabulation hash
  - **Budget LOC:** `<= 1,200`
  - **Caps:** `none`
- **`lib/dw/format.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** `ALNDW1` (`PLAIN`/`DICT`/`RLE`, `NONE`/`DEFLATE` via `deflate`), vendored CRC32C, `ZoneMap`, tabulation SBBF, `ALNDWC1`
  - **Budget LOC:** `<= 1,600`
  - **Caps:** `none`
- **`lib/dw/plan.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** `DwPlan` ADT (incl. `residual_on`, `NullAwareAnti`), 3VL/bag optimizer, error barriers
  - **Budget LOC:** `<= 1,200`
  - **Caps:** `none`
- **`lib/dw/query_dsl.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Hygienic `(defquery)` macro (M1a: single-table scan/filter/agg, canonical schema guard)
  - **Budget LOC:** `<= 900`
  - **Caps:** `none`
- **`lib/dw/exec_scan.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** `2,048`-row scan, chunk decode skip, `SelVec`, dict LUT filter, step/mem governor
  - **Budget LOC:** `<= 950`
  - **Caps:** `none`
- **`lib/dw/exec_agg.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Per-morsel fresh-nursery `GlobalScalar`/`DirectArray`, fanout-bounded multi-pass `RadixHash`, `TopN`
  - **Budget LOC:** `<= 1,350`
  - **Caps:** `none`
- **`lib/dw/exec_join.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Flat hash join, SBBF pushdown (`Inner`/`Semi`), `Left`/`Anti`/`NullAwareAnti`, complete `ASOF JOIN`
  - **Budget LOC:** `<= 1,350`
  - **Caps:** `none`
- **`lib/dw/ref_eval.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Independent naive 3VL/bag reference evaluator mirroring Lean model
  - **Budget LOC:** `<= 800`
  - **Caps:** `none`
- **`lib/dw/sql_parser.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Standalone bounded-depth/token/node SQL-99/DuckDB-subset lexer & parser
  - **Budget LOC:** `<= 1,200`
  - **Caps:** `none`
- **`lib/dw/sql_bridge.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** SQL AST binder & lowering -> `DwPlan`
  - **Budget LOC:** `<= 1,000`
  - **Caps:** `none`
- **`lib/dw/codec_csv.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Pure-Alien chunked CSV/TSV scanner/writer (strict f64 rounding via `str`)
  - **Budget LOC:** `<= 800`
  - **Caps:** `none`
- **`lib/dw/ml_bridge.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Pure chunk share `DwChunk` <-> `ml.tensor`/`featprep`/`ann` (explicit flatten copy)
  - **Budget LOC:** `<= 550`
  - **Caps:** `none`
- **`lib/dw/db_bridge.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Pure `db` schema/`DbSnap`/`ColSegment`/txn-framed delete-vector adapter (opt-in)
  - **Budget LOC:** `<= 650`
  - **Caps:** `none`
- **`lib/dw/exec_par.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Stock `pmap` morsel coordinator, `0..M-1` ordered merge, 2-phase exact Top-K
  - **Budget LOC:** `<= 600`
  - **Caps:** `!actors`
- **`lib/dw/storage.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Thin filesystem shell (lockdir / M2 `fd-flock` commit, fail-closed recovery, lease/retention vacuum)
  - **Budget LOC:** `<= 750`
  - **Caps:** `!fs`
- **`lib/dw/verify_dw.aln`:**
  - **Milestone:** M1a
  - **Responsibility:** Executable contract specs (`--verify-native`) & Lean `#eval` conformance runner
  - **Budget LOC:** `<= 600`
  - **Caps:** `none`
- **`bench/verify/dw/DwOptProofs.lean`:**
  - **Milestone:** M1a / W5E
  - **Responsibility:** `53` public (`57` total) Init-only Lean `4.36.0` `0 sorry` model theorems + `#eval` conformance generator
  - **Budget LOC:** `<= 1,600`
  - **Caps:** Lean 4
- **`lib/dw/codec_lz4.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Pure-Alien LZ4 block + bitpacking codecs for `ALNDW1`
  - **Budget LOC:** `<= 900`
  - **Caps:** `none`
- **`lib/dw/codec_arrow.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Pure-Alien Arrow IPC (File & Stream) reader/writer
  - **Budget LOC:** `<= 1,400`
  - **Caps:** `none`
- **`lib/dw/codec_parquet_{thrift,pages,rw}.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Sharded pure-Alien Parquet reader/writer (PLAIN/RLE/Dict/Snappy/Gzip/LZ4)
  - **Budget LOC:** `3 x <= 1,400`
  - **Caps:** `none`
- **`lib/dw/udf_jit.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Stock-only W^X `xa-jit-sandbox` UDF executor (non-ACR)
  - **Budget LOC:** `<= 450`
  - **Caps:** `!jit`
- **`lib/dw/ml_ffi_bridge.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Non-ACR `!ffi` pinned DLPack/GPU upload bridge (`libalien_ml_rt.so`)
  - **Budget LOC:** `<= 500`
  - **Caps:** `!ffi`
- **`lib/dw/codec_parquet_ffi.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Non-ACR `!ffi` optional C11 Zstd / Arrow C Data Interface adapter
  - **Budget LOC:** `<= 600`
  - **Caps:** `!ffi`
- **`lib/dw/exec_acr.aln`:**
  - **Milestone:** M2
  - **Responsibility:** ACR green-actor parallel morsel executor & metered UDF interpreter
  - **Budget LOC:** `<= 800`
  - **Caps:** `!actors`
- **`lib/dw/db_cdc_actor.aln`:**
  - **Milestone:** M2
  - **Responsibility:** ACR reactive AlienDB CDC compactor (`DbChangeMsg`/`DbChangeGap`, txn-framed)
  - **Budget LOC:** `<= 750`
  - **Caps:** `!actors !fs`
- **`lib/dw/server_{alnr,pg,http,flight}.aln`:**
  - **Milestone:** M2
  - **Responsibility:** Sharded ACR servers (`ALNR`/ABV1, PG v3, HTTP/JSON, Arrow Flight; loopback+TLS/auth)
  - **Budget LOC:** `4 x <= 1,200`
  - **Caps:** `!net !actors`
