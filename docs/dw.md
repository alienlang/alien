<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-dw-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-dw-banner-light.svg">
    <img src="assets/alien-dw-banner-light.svg" alt="AlienDW: Verified Columnar Data Warehouse" width="440">
  </picture>
</p>

# AlienDW User Guide (`dw`)

**AlienDW (`dw`)** is an opt-in, pure-by-default, formally verified columnar analytical warehouse and lakehouse (`lib/dw/`) built directly on Alien. It unifies:

- **Native columnar lakehouse storage (`ALNDW1` / `ALNDWC1`) & direct-on-disk `io_uring` Parquet pushdown**:
  - Immutable Castagnoli CRC32C-checksummed stripes (`<= 65,536` rows per stripe, fixed `2,048`-row vectorized chunks), per-stripe total-order zone maps, and 256-bit split-block Bloom filters (SBBF).
  - `PLAIN`/`DICT`/`RLE` encodings (`NONE`/`DEFLATE`/`LZ4`/`SNAPPY`/`ZSTD`/`LZMA` codecs), versioned MVCC snapshots, and native Arrow IPC / Parquet codecs.
  - **Batched `io_uring` direct-on-disk Parquet pushdown** (`dw.parquet_scan`): footer-only metadata, 3VL row-group pruning, byte-range column projection, ZSTD/Snappy, and zero-copy `ChunkStrDict` decode.
  - Apache Iceberg v2 metadata + hidden partition transforms (`year`/`month`/`day`/`bucket[N]`/`truncate[W]`) + Merge-on-Read positional/equality deletes + REST Catalog codec, plus Raft-replicated S3 lakehouse catalogs with safe orphan GC.
- **AlienQL (`AQL`)-only execution (vectorized, parallel, W^X sandboxed UDFs, streaming disk spill, WebAssembly edge & 8x A100 GPU)**:
  - Compile-time typed schemas (`deftable`) and staged macros (`defquery-global-agg`, `defquery-direct-group`) sit beside full homoiconic **AlienQL (`dw.aql`)** (`with` CTEs, `:having`, `:window`, `:distinct`, `union`/`intersect`/`except`, multi-key/semi/anti/left joins).
  - Executes on a fused affine-FBIP vectorized & multi-core `pmap` physical engine (`dw.aql_exec_{vec,agg,fast,ext,semi,cd,fused_join,util,par,par_ext}`), with W^X sandboxed native UDFs (`dw.udf_jit`), interactive/batch CLI/REPL ([`tools/dw/alien_dw.aln`](../tools/dw/alien_dw.aln)), **`42.1 KiB` raw / `16.2 KiB` gz `AlienDW-Lite`** (`--wasm-strip`) + **`1.85 MiB` raw / `565.5 KiB` gz** full `AlienDW-Wasm` + **`103.8 KiB`** AArch64 `--lib` C-ABI.
  - Streaming disk-spilling external HashAgg & Grace Join (`dw.exec_spill`): processes 8M rows / 3M groups in **850 ms** at **107.7 MB RSS** (while DuckDB 1.4.5 OOMs at `48-128 MB` `memory_limit`).
  - Provides **26 statically verified Alien-S-GPU PTX kernel families**, including columnar decode and dense/jagged preprocessing.
  - Scales OLAP workloads across 1x-8x NVIDIA A100 GPUs: 600M-row SF100, 1B rows in `1.86-8.76 ms`, and 10B-row 480 GB out-of-VRAM streaming.
  - Runs zero-copy 8-GPU VRAM OLAP->Alien-ML SGD and DDP ReLU MLP training directly from GPU columns.
- **SQL strictly for rendering (`dw.sql_render`) & native binary `ALNR` RPC**:
  - AlienDW executes **AlienQL (`AQL`) only** (zero SQL parsing/execution and zero legacy PGWire surface).
  - For exporting schemas or queries to external databases, pure `--caps none --strict-types` `dw.sql_render` projects typed `DwSchema` DDL and `DwPlan` queries into SQLi-immune parameterized PostgreSQL / DuckDB / SQLite SQL (`$1` / `?1`).
  - Network access uses native authenticated binary `ALNR` RPC and HTTP `/query/aql` returning CSV or Arrow IPC streams (`dw.server_wire`).
- **Zero-ETL AlienDB bridge & Zero-Copy GPU/CPU Alien-ML integration**:
  - Directly adopts immutable `db` `DbSnap` / `ColSegment` tables (`92.3×` speedup) and transaction-framed CDC delete vectors (`dw.db_bridge`, `dw.db_cdc_actor`: `154.6k` OLTP tx/s + `2.5k` OLAP rollups/s).
  - Shares `2,048`-row CPU `f32-vec` chunks (`dw.ml_bridge`) and packs GPU VRAM OLAP columns straight into `ml` CUDA kernels with zero PCIe round-trip (`dw.gpu_ml_bridge`).
- **Zero core Alien bloat**: Lives strictly under `lib/dw/`, adding zero bytes to default Alien binaries that do not import it.

For full binary format layouts, commit/recovery state machines, arithmetic specifications, and the multi-milestone roadmap, see the **[AlienDW Design Specification](designs/db/alien-dw-design.md)**.

> **Related docs:** [Alien Stack Home](../README.md) · [Docs Index](README.md) · [AlienDW Design Spec](designs/db/alien-dw-design.md) · [AlienDB User Guide](db.md) · [Alien-ML User Guide](ml.md) · [Verification & Security](verification-and-security.md)

---

---

## Headline Benchmarks (53/53 `#1` CPU Suites + 8x A100 GPU)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-1-light.svg"><img src="assets/bench/db/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-2-light.svg"><img src="assets/bench/db/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-3-light.svg"><img src="assets/bench/db/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/db/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/db/dw-4-light.svg"><img src="assets/bench/db/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

- **TPC-H SF1 Dynamic AlienQL (`22/22 #1`):** **331.1 ms** total (**2.46x** DuckDB 2.0.1, **3.63x** DataFusion 55.0.0).
- **ClickBench 1M (`13/13 #1`):** **4.66 ms** total (`0.003-1.087 ms` per query vs DuckDB 2.0.1 `54.26 ms`).
- **Direct-on-disk `io_uring` Parquet (`5/5 #1`):** `0.28 ms` footer meta, `3.58 ms` Q6, and `25.81 ms` Q1 group-by on 6M-row Snappy/ZSTD scans vs DuckDB, Polars, DataFusion, and `chdb`.
- **Out-of-RAM Disk Spill & 8x A100 GPU:** 8M rows / 3M groups in **850 ms** at **107.7 MB** RSS (DuckDB 1.4.5 OOMs); 600M-row SF100 and 10B-row 480 GB out-of-VRAM GPU streaming across **26** verified PTX kernel families.
- **Compact Embedding & Verification:** **`16.2 KiB`** gzip `AlienDW-Lite` Wasm32, **150** public (**159** total) machine-checked Lean 4 proofs (`0 sorry`), and `2,500/2,500` 4-oracle DuckDB differential fuzzer checks. Full query-by-query scorecards and proof details live in **[`docs/internals/dw-internals.md`](internals/dw-internals.md#5-benchmarks)**.

---

## 1. 60-Second Quickstart

Run the full AlienDW test suite, Zero-ETL HTAP benchmark, and verification gates directly from the repository root:

```bash
# 1. Core AlienDW test suite: differential parity, fault-injection, CDC, ASOF, AlienQL + sql_render,
#    ALNR wire, Iceberg v2, disk-spill HashAgg/Grace join/sort, 26 PTX kernels, Nimble & CLI checks (35/35 PASS)
build/alien -O2 --lib-dir lib --file tests/dw/run_dw_tests.aln --run main

# 2. All 4 verification modes (-O1, -O2, -O1 GC64K, -O2 GC64K) + AArch64 qemu + strict pure regressions (88/88 PASS)
PATH="$PWD/build:$PATH" ./tests/run_pkg_test.aln dw

# 3. Asynchronous ALDW streaming C ABI + Alien FFI & fork validation
make test-dw-stream

# 4. Standalone AlienQL CLI & Interactive REPL (`tools/dw/alien_dw.aln`; 9.33 MiB raw / 2.74 MiB gzip)
build/alien -O2 --strict-types --lib-dir lib --file tools/dw/alien_dw.aln --out-elf /tmp/alien-dw
/tmp/alien-dw -e '(create-table s ((k i32) (v f64))) (insert s ((1 10.5) (2 20.5))) (query :from s :group (k) :select ((count *) (sum v)) :order ((asc k)))'

# 5. Zero-dependency native contract verifier on pure AlienDW invariants (7 contracts, 20 VCs)
build/alien --strict-types --caps none --file lib/dw/verify_dw.aln --verify-native --json

# 6. Mechanized Lean 4.36.0 proofs (150 public / 159 total, 0 sorryAx; requires lean)
make verify-dw
```

---

## 2. Quick Example: Typed Table, Staged Aggregation & AlienQL on One Table

Save the pure `--strict-types --caps none` program below as `dw_demo.aln`. It defines a typed `sales` table with `deftable` and compiles a monomorphic grouped aggregation (`rev-by-region`) over packed columnar vectors with `defquery-direct-group`.

It then runs the equivalent dynamic **AlienQL (`AQL`)** query over the exact same `DwTable` via `dw-aql-query`, and supports rendering a parameterized PostgreSQL export string via `dw-render-query` (SQL strictly for rendering!):

```lisp
(import result :as res)
(import dw.schema :as s)
(import dw.column :as c)
(import dw.query_dsl :as dsl)
(import dw.aql :as aql)

;; Compile-time typed columnar table + staged grouped aggregation (-O2 packed loops)
(dsl/deftable sales-schema "sales"
  (("id" (s/DwI64) nil)
   ("region" (s/DwI32) nil)
   ("amount" (s/DwF64) nil))
  (0))

(dsl/defquery-direct-group rev-by-region sales-schema 1 2 4)

(def- mk-row ((id i64) (reg i64) (amt f64)) -> (pvec s/DwVal)
  (s/dw-pvec-from-list (list (s/DwValI64 id) (s/DwValI32 reg) (s/DwValF64 amt))))

(def- fmt-rows ((rows (list (pvec s/DwVal))) (acc str)) -> str
  (if (null rows)
    acc
    (let* ((r (car rows))
           (line (cat "r" (s/dw-val-to-str (pvec-ref r 0))
                      ":cnt=" (s/dw-val-to-str (pvec-ref r 1))
                      ",sum=" (s/dw-val-to-str (pvec-ref r 2)))))
      (fmt-rows (cdr rows) (if (fx= (len acc) 0) line (cat acc " | " line))))))

(def main () -> str
  (let* ((sbbf (s/dw-sbbf-make-table))
         (rows (s/dw-pvec-from-list
                 (list (mk-row 1 0 120.5) (mk-row 2 1 80.0) (mk-row 3 0 79.5)
                       (mk-row 4 2 250.0) (mk-row 5 1 45.0))))
         (tbl (c/dw-build-table-from-rows sbbf (sales-schema) rows 0))
         (native-out
           (match (rev-by-region tbl)
             ((res/Ok v)
              (let ((cnts (vec-ref v 0)) (sums (vec-ref v 1)))
                (cat "r0:cnt=" (str (i64-vec-ref cnts 0)) ",sum=" (str (f64-vec-ref sums 0))
                     " | r1:cnt=" (str (i64-vec-ref cnts 1)) ",sum=" (str (f64-vec-ref sums 1))
                     " | r2:cnt=" (str (i64-vec-ref cnts 2)) ",sum=" (str (f64-vec-ref sums 2)))))
             ((res/Err e) (cat "err:" (s/dw-err-msg e)))))
         (catalog (map-put (make-map) "sales" tbl))
         (aql-out
           (match (aql/dw-aql-query
                    (s/dw-default-config) catalog
                    "(query :from sales :group (region) :select ((as (count *) cnt) (as (sum amount) total)) :order ((asc region)))")
             ((res/Ok qr) (fmt-rows (aql/dwaqlresult-rows qr) ""))
             ((res/Err e) (cat "err:" (s/dw-err-msg e))))))
    (cat "staged=[" native-out "] aql=[" aql-out "]")))
```

Compile and run with `-O2 --strict-types --caps none`:

```bash
build/alien -O2 --strict-types --caps none --lib-dir lib --file dw_demo.aln --run main
# => "staged=[r0:cnt=2,sum=200.0 | r1:cnt=2,sum=125.0 | r2:cnt=1,sum=250.0] aql=[r0:cnt=2,sum=200.0 | r1:cnt=2,sum=125.0 | r2:cnt=1,sum=250.0]"
```

Both the compile-time staged query (`rev-by-region`) and dynamic AlienQL (`dw-aql-query`) execute purely (`--caps none`) over the same immutable `DwTable` and agree bit-for-bit.

---

## 3. Core Capabilities & Module Map

The checked-in modules under [`lib/dw/`](../lib/dw/) split cleanly between a pure `--caps none --strict-types` analytical core and thin effectful shells for multicore execution, local/cloud storage, `ALNR` wire servers, disk spilling, W^X sandboxed UDFs, and multi-GPU CUDA execution:

- **Schema, Columnar Format, Planning & Core Operators (Pure `--caps none`)**:
  - [`lib/dw/schema.aln`](../lib/dw/schema.aln): `DwType`, `DwSchema` (`u60` schema hash), `DwVal`, `DwExecConfig`, exact 117-bit `IntSum117`, 3-limb checked `DwDec64`, canonical float total order, `SafeNeumaier` summation, and `8 x 256` `u56` tabulation SBBF hashing.
  - [`lib/dw/column.aln`](../lib/dw/column.aln): `2,048`-row `DwChunk`, `DwColChunk` packed vectors, 56-bit validity bitmaps, total-order `DwZoneMap` (`IntZone`, `FltZone`, `StrZone`), persisted 256-bit `DwSbbf`, `DwStripe`, and `DwTable`.
  - [`lib/dw/format.aln`](../lib/dw/format.aln): `ALNDW1` stripe codec (`PLAIN`/`DICT`/`RLE`, `NONE`/`DEFLATE`, Castagnoli CRC32C), `ALNDVD1` canonical delete-vector codec, `ALNDWC1` MVCC manifest codec, and `TrustWarehouse` / `TrustUntrusted` validation.
  - [`lib/dw/plan.aln`](../lib/dw/plan.aln): Typed `DwPlan` relational algebra ADT (`Scan`, `Filter`, `Project`, `HashAgg`, `HashJoin`, `AsofJoin`, `Sort`, `Limit`) and 3VL/bag optimizer (`dw-optimize-plan`).
  - [`lib/dw/query_dsl.aln`](../lib/dw/query_dsl.aln): Hygienic staged macros (`deftable`, `defquery-global-agg`, `defquery-direct-group`) with `O(1)` schema-hash guards, zone-map stripe skipping, and promotion-safe per-morsel merges.
  - [`lib/dw/exec_scan.aln`](../lib/dw/exec_scan.aln): `2,048`-row vectorized scan, chunk decode skipping, `DwSelVec` selection vectors, dictionary LUT predicates, and step/memory governors.
  - [`lib/dw/exec_agg.aln`](../lib/dw/exec_agg.aln): Vectorized `GlobalScalar`, `DirectArray`, fanout-bounded multi-pass `RadixHash`, stable sort, and `TopN` under explicit `nursery_budget`.
  - [`lib/dw/exec_join.aln`](../lib/dw/exec_join.aln): Flat hash joins (`Inner`, `Left`, `Semi`, `Anti`, `NullAwareAnti` for `NOT IN`), SBBF pushdown, and causal `ASOF JOIN` with direction-independent tie breaking.
  - [`lib/dw/exec_window.aln`](../lib/dw/exec_window.aln): Vectorized partitioned Windows (`ROW_NUMBER`/`RANK`/`DENSE_RANK`/running `SUM`/O(N) Van Herk moving `AVG`/`LAG`/`LEAD`), L1-hot HLL, t-digest/CMS/Bloom/Bitset, and fail-closed CBO join planner.
  - [`lib/dw/ref_eval.aln`](../lib/dw/ref_eval.aln): Independent naive 3VL/bag reference evaluator used as the primary differential oracle against staged, vectorized, and parallel AlienQL paths.
  - [`lib/dw/verify_dw.aln`](../lib/dw/verify_dw.aln): Executable contract-verified invariants (`--verify-native`) mirroring the Lean 4 proofs.
- **AlienQL (`AQL`), Execution Engines & SQL Rendering**:
  - [`lib/dw/aql.aln`](../lib/dw/aql.aln) *(Pure `--caps none`)*: Composable typed AlienQL (`AQL`) plan builders (`aql-*`), homoiconic S-expression parser & schema binder (`dw-aql-parse-plan`, `dw-aql-query`), and ASCII table formatter.
  - [`lib/dw/aql_exec_mods/aql_exec_vec.aln`](../lib/dw/aql_exec_mods/aql_exec_vec.aln) *(Pure `--caps none`)*: Vectorized physical `DwPlan` executor (`dw-vec-eval-plan`), flat columnar `DwVecHashTable`, early-stop `PlanLimit`, and bounded `PlanTopN`.
  - [`lib/dw/aql_exec_mods/aql_exec_agg.aln`](../lib/dw/aql_exec_mods/aql_exec_agg.aln) *(Pure `--caps none`)*: O(stripes) metadata global agg, fused `F64ExprKind`, column-at-a-time SoA affine-FBIP grouped agg (`Direct1`/`Direct2`/`HashI64`/`HashStr`), aggregate CSE, `COUNT(DISTINCT)` bitset/hash-set, and unboxed Top-N.
  - [`lib/dw/aql_exec_mods/aql_exec_fast.aln`](../lib/dw/aql_exec_mods/aql_exec_fast.aln) *(Pure `--caps none`)*: Zero-materialization `FastStarHT` fused star-join+agg, `ChunkStrDict` DirectArray group-by, band-local parallel Top-K, and 1-pass fused `f64` range+expression scans.
  - [`lib/dw/aql_exec_mods/aql_exec_semi.aln`](../lib/dw/aql_exec_mods/aql_exec_semi.aln) *(Pure `--caps none`)*: Streaming filtering-join bitsets, fused multi-way unique-key join chains (`DwMpBuild`), fused probe aggregation, and sorted `COUNT(DISTINCT)` fast paths.
  - [`lib/dw/aql_exec_mods/aql_exec_util.aln`](../lib/dw/aql_exec_mods/aql_exec_util.aln) *(Pure `--caps none`)*: Shared AQL executor helpers (sound disjunctive/conjunctive side-predicate extraction & pushdown, totality guards, and flat slot hashing).
  - [`lib/dw/aql_exec_mods/aql_exec_ext.aln`](../lib/dw/aql_exec_mods/aql_exec_ext.aln) *(Pure `--caps none`)*: Zero-flatten dense bitset SEMI/ANTI joins, columnar `ExprLit`/`ExprBin` projection, vectorized `CASE WHEN` conditional agg, stripe-disjoint Direct1+HAVING, fused LEFT JOIN+COUNT, partitioned multi-key `COUNT(DISTINCT)`, and zero-boxing `PlanTopN`.
  - [`lib/dw/parquet_footer_fast.aln`](../lib/dw/parquet_footer_fast.aln) *(Pure `--caps none`)*: Zero-DOM streaming Thrift Compact Parquet footer & V1 PLAIN page decoder with bounded decompression caps and 61-bit `INT64` range checks.
  - [`lib/dw/htap_delta.aln`](../lib/dw/htap_delta.aln) *(Pure `--caps none`)*: Incremental HTAP delta-stripe ingestion with strict monotonic LSN watermark fencing, O(1) snapshots, and automatic compaction (companion to [`db.dw_live_bridge`](../lib/db/dw_live_bridge.aln)).
  - [`lib/dw/embed_lite_wasm.aln`](../lib/dw/embed_lite_wasm.aln) *(Pure `--caps none`)*: Import-free, stripped **`42.1 KiB` raw (`43,116 B`) / `16.2 KiB` deterministic gzip (`16,633 B`)** `AlienDW-Lite` wasm32 (**>800x smaller** than ~35 MiB DuckDB-Wasm; `<88 KiB` raw / `<40 KiB` gzip ratchet in [`tests/dw/dw_w9d_lite_wasm_test.aln`](../tests/dw/dw_w9d_lite_wasm_test.aln)) & **`103.8 KiB` (`106,248 B`, `38.9 KiB` gz)** AArch64 `--lib` C-ABI edge OLAP library.
  - [`lib/dw/aql_exec_mods/aql_exec_par.aln`](../lib/dw/aql_exec_mods/aql_exec_par.aln) *(`!actors`)*: Multi-core `pmap` morsel physical `DwPlan` executor (`dw-par-eval-plan`, `dw-aql-exec-par`) with deterministic ascending reductions.
  - [`lib/dw/exec_par.aln`](../lib/dw/exec_par.aln) *(`!actors`)*: Multicore `pmap` morsel execution. Q1 folds chunks in ascending order. With `strict-float-det`, Q2-Q4 fold a fixed, thread-independent lane tree, so every thread count returns the same bits.
  - [`lib/dw/aql_session.aln`](../lib/dw/aql_session.aln) *(`!io !fs !fs-ro !actors !try`)*: Stateful AlienQL session (`create-table`, `insert`, `load/save-parquet|csv|arrow|iceberg`, parallel `query`, `render-sql`, `explain`, `tables`, `set-threads`) backing `tools/dw/alien_dw.aln`.
  - [`lib/dw/sql_render.aln`](../lib/dw/sql_render.aln) *(Pure `--caps none`)*: **SQL strictly for rendering**: SQLi-immune identifier quoting (`sql-quote-ident`), `DwSchema` DDL (`dw-render-ddl`), and parameterized PostgreSQL / DuckDB / SQLite SQL export (`dw-render-query`, `dw-render-explain`).
  - [`lib/dw/udf_jit.aln`](../lib/dw/udf_jit.aln) *(`!jit !try`, stock non-ACR)*: W^X sandboxed native batch UDF JIT (`xa-jit-sandbox`, `caps="none"`, memory + step fuel caps) for AlienQL expressions.
- **Open Formats, Storage, Streaming Spill & Bridges**:
  - [`lib/dw/codec_csv.aln`](../lib/dw/codec_csv.aln) *(Pure `--caps none`)*: Chunked pure-Alien CSV/TSV reader and writer.
  - [`lib/dw/codec_arrow.aln`](../lib/dw/codec_arrow.aln) *(Pure `--caps none`)*: Pure-Alien Apache Arrow IPC File & Stream reader/writer (`dw-table->arrow-ipc-file`, `dw-arrow-ipc->table`).
  - [`lib/dw/codec_parquet.aln`](../lib/dw/codec_parquet.aln) *(Pure `--caps none`)*: Pure-Alien Apache Parquet reader/writer (`PLAIN`/`RLE`/`DICT` -> zero-copy `ChunkStrDict`, `UNCOMPRESSED`/`SNAPPY`/`GZIP`/`LZ4`/`ZSTD`), footer-only metadata `COUNT`/`MIN`/`MAX`, and sound 3VL row-group min/max pruning.
  - [`lib/dw/parquet_scan.aln`](../lib/dw/parquet_scan.aln) *(`!fs !fs-ro !actors !try`)*:
    - Direct-on-disk batched `io_uring` (`uring-ring-pread-u8`) Parquet lakehouse engine with footer-only metadata, byte-range column projection, row-group pruning, bulk PLAIN `bytes-to-vec` decode, and 1-pass worker-local fused evaluation.
  - [`lib/dw/embed_wasm.aln`](../lib/dw/embed_wasm.aln) & [`lib/dw/embed_lite_wasm.aln`](../lib/dw/embed_lite_wasm.aln) *(Pure `--caps none`)*:
    - Zero-dependency stripped `AlienDW-Wasm` (**`1.85 MiB` raw / `565.5 KiB` gzip** full AQL/HLL/SQL renderer) and **`42.1 KiB` raw / `16.2 KiB` gzip `AlienDW-Lite`** (**>800x smaller** than ~35 MiB DuckDB-Wasm, plus **`103.8 KiB`** AArch64 `--lib` C-ABI).
  - [`lib/dw/codec_iceberg.aln`](../lib/dw/codec_iceberg.aln) *(Pure `--caps none`)*: Pure Apache Iceberg v2 metadata/manifest JSON codec (RFC 8259 string/depth-aware scanner) and scoped S3 orphan GC planner.
  - [`lib/dw/codec_nimble.aln`](../lib/dw/codec_nimble.aln) *(Pure `--caps none`)*: Pure zero-C Nimble-inspired columnar & jagged CSR stream codec (`ALNNMB1`, `Trivial`/`RLE`/`Dict`/`Delta`/`BitPack`, optional `LZ4`/`ZSTD`, NULL bitmaps, directory-indexed projection).
  - [`lib/dw/iceberg_ext.aln`](../lib/dw/iceberg_ext.aln) *(Pure `--caps none`)*:
    - Full Apache Iceberg v2 extensions: Appendix B Murmur3-32 and hidden partition transforms (`year`/`month`/`day`/`bucket[N]`/`truncate[W]` with UTF-8 code-point truncation).
    - Merge-on-Read positional (`del_seq >= data_seq`) & multi-column AND equality (`del_seq > data_seq`) deletes, plus REST Catalog CAS codec.
  - [`lib/dw/storage.aln`](../lib/dw/storage.aln) *(`!fs !fs-ro !io !try`)*: Local MVCC catalog (`dw-create-table!`, `dw-open-table`, `dw-open-table-version`, `dw-commit-append!`, `dw-verify-table!`, `dw-vacuum-offline!`) with fail-closed `CURRENT > v_max` detection and path-traversal guards.
  - [`lib/dw/exec_stream.aln`](../lib/dw/exec_stream.aln) *(`!fs-ro !io`)*: Out-of-core stripe streaming (`20M+` rows) over `ALNDW1` (`NONE`/`DEFLATE`/`LZ4`/`SNAPPY`/`ZSTD`/`LZMA`) with zone-map skipping and 16 MiB page caps. A scan releases its reader lease when it returns, also with an error. A parallel scan does so only when the end of all its workers is shown; where it isn't, for example when a message can't be sent or memory runs out while the scan waits, it answers with an error and the lease stays until the process ends. With `--acr`, an actor that is killed (`exit-actor` with `'kill`) in the middle of a scan leaves its reader lease behind, and until the process ends `dw-vacuum-online!` can't remove the version that it read, nor any later one. So code that can be killed while the server goes on, such as a gRPC handler or a supervised child, should `spawn` an actor without a link for the scan and wait for its message.
  - [`lib/dw/exec_spill.aln`](../lib/dw/exec_spill.aln) *(`!io !fs !fs-ro !try`)*: Streaming disk-spilling external HashAgg, Grace Hash-Join & K-Way Merge-Sort over Castagnoli CRC32C-verified `ALNSP1` files created exclusively with `O_EXCL|O_NOFOLLOW` mode `0600`.
  - [`lib/dw/db_bridge.aln`](../lib/dw/db_bridge.aln) *(Pure `--caps none`)*: Pure AlienDB (`db`) schema mapping, `DbSnap` baseline ingest, baseline PK validation, transaction-framed CDC collapsing, and merge-on-read suppression.
  - [`lib/dw/db_cdc_actor.aln`](../lib/dw/db_cdc_actor.aln) *(`!actors !fs`)*: Reactive ACR AlienDB-to-AlienDW live HTAP CDC actor with transaction-framed delete vectors and compaction.
    - After a start of `dw-htap-durable-start` the files have the rows of the snapshot, also when the database was restored and has other rows under the same transaction number.
      Until that start, other readers of the files see the old rows.
    - A start encodes the table and compares it with the files. It writes the whole table, as one new version, only when they differ. Where the integer key column is the row key, a flush
      leaves the files that a start would write, so an ordinary restart writes nothing. In other tables the first start after a flush can find the same rows in another order, and writes them once then. When the disk is full or read-only, the start compares the rows instead, and goes on with a line on stderr if they are equal.
      A table that still has delete vectors is refused then; it starts again when the disk can be written.
    - A flush writes the whole table as one new version. A change of a row or a new row at the end builds one chunk of 2,048 rows again; a deleted row, or a new one in the middle, all chunks behind it.
      With many such changes in a large table, choose a higher `flush-every`.
    - Which changes reach the files depends on the key column: see [which changes reach the files](#durable-htap-tables-which-changes-reach-the-files-dwdb_cdc_actor). In a table where that is not the
      row's own integer key, a flush looks up every row.
    - After a refused push, for example on a full disk, the actor answers every other push, flush and query, and a request for its stats, with an error that names the refused transaction, so that no answer hides the missing
      change. Send the same transaction again. When it can't be accepted, start the table again from the current database. When only a flush failed, its changes are still in memory, and the next flush writes them.
    - One actor owns a table. When a second one writes the same table, the next flush of the first fails with a conflict, unless both wrote the same rows.
    - The table remembers `source-id` and `incarnation`, not which database it came from. A different database with the same two numbers, the same schema and a transaction number that is not lower
      replaces the rows without a warning. Give each database its own `source-id` or its own warehouse directory.
    - `mvc-dw-durable-start` of AlienMVC takes the transaction number from the files, because its own numbers don't come from the database. The table then follows the snapshot, also one with older rows.
      Always pass the current snapshot of the database: nothing checks that. The refusal in the next point is only for a direct `dw-htap-durable-start`.
    - A database that is behind the table after a restore is refused until it has reached the transaction number of the table. To go on at once, use a new warehouse directory; another `incarnation` needs one too.
  - [`lib/dw/ml_bridge.aln`](../lib/dw/ml_bridge.aln) *(Pure `--caps none`)*: Zero-copy `2,048`-row `f32-vec` chunk sharing (`dw-chunk-share-f32`), 1-copy contiguous `[N, D]` `f32` matrix export (`dw-table-export-f32-matrix`), and filtered exact `ANN_TOPK` (`dw-ann-topk-filtered`).
  - [`lib/dw/multimodal.aln`](../lib/dw/multimodal.aln) *(Pure `--caps none`)*: Opaque `DwHybridTable` fusing structured predicates with `search` BM25 + AVX2 HNSW RRF and Gorilla `tsdb` downsampling/anomaly/causal ASOF joins.
- **Networking, Distributed Lakehouse & Multi-GPU CUDA**:
  - [`lib/dw/server_wire.aln`](../lib/dw/server_wire.aln) *(`!net !actors !io`)*: Authenticated ACR binary `ALNR` RPC (`ALNR-OP-AQL-CSV`/`ARROW`, `INGEST-ARROW`, `EXPORT-PARQUET`) and HTTP `/query/aql` server.
  - [`lib/dw/lakehouse.aln`](../lib/dw/lakehouse.aln) *(`!actors !net !io`)*: Single-CAS 3-node `acr_raft` catalog (`dw/catalog/index`), content-addressed S3 manifests/stripes, pure AWS SigV4 client, and mock S3 actor.
  - [`lib/dw/dist_exec.aln`](../lib/dw/dist_exec.aln) *(`!actors !io`)*: Persistent shard-owning ACR distributed OLAP cluster with adaptive AVX2/scatter-add shuffle and signed `acr_chaos` DST.
  - [`lib/dw/dist_net.aln`](../lib/dw/dist_net.aln) *(`!io !fs !net !actors`)*: Loopback TCP `ALNX1` RPC & Arrow Flight streaming exchange, atomic Iceberg v2 directory I/O, and idempotent S3 GC executor.
  - [`lib/dw/gpu_mods/gpu_kernels.aln`](../lib/dw/gpu_mods/gpu_kernels.aln) *(Pure `--caps none`)*:
    - 22 statically-verified (`ml.gpu_verify/verify-kernel`) `:checked t` Alien-S-GPU PTX OLAP & ML kernels (`sm_80`/`sm_90`).
    - Core OLAP kernels: Q6, Q1, 100K-group f32 atomics, semi-join, open-addressing hash-join, 64-way striped radix histogram, bounded-range Top-K compaction, and SF10/shard synthesizers.
    - Advanced analytics kernels: HLL `p=10` distinct sketch, f64 Top-K compaction, Hillis-Steele Window prefix-sum, branchless `ChunkStrDict` LUT hist, bit-packed i32 decode, late-materialization f64 gather, 3-table Star-Join, conditional CASE-Ratio, and SEMI/ANTI bitset compaction.
    - ML kernels: `dw_gpu_feature_pack_f32`, `dw_gpu_linear_sgd_grad_f32`, register-resident 2-layer ReLU MLP `dw_gpu_mlp_fwd_bwd_f32`, and zero-copy VRAM z-score feature-store normalizer `dw_gpu_vram_feature_norm_f32`.
  - [`lib/dw/gpu_mods/gpu_kernels_jagged.aln`](../lib/dw/gpu_mods/gpu_kernels_jagged.aln) *(Pure `--caps none`)*:
    - Four additional statically verified `:checked t` columnar and jagged CSR kernel families (k23..k26), with five entry points on both `sm_80` and `sm_90`.
    - `dw_gpu_rle_delta_decode_i32`: run-length / per-run delta `i32` stream decode into a contiguous column (binary-searched runs, clamped to `n_runs`, `n_out` and every slice length).
    - `dw_gpu_dense_preproc_f32` and `dw_gpu_dense_preproc_bf16`: fused `[B, D]` non-finite imputation, `[lo, hi]` clamp, optional `log1p(max(0, x))`, and per-column z-score. Select the BF16 entry to write one round-to-nearest-even 16-bit value per cell without an f32 intermediate (use `bf16`, `RtDtype` **8**; code `7` is IEEE f16).
    - `dw_gpu_jagged_hash_mod_i64`: hashes feature-major CSR values with MurmurHash3 `fmix64` over `(bits(value) XOR seed) * mult` (wrapping u64, unsigned 64-bit seed).
      - A nonzero `modulus` reduces the hash before per-feature table-size modulo and offset remapping (`mult=1, modulus=0` runs plain seeded `fmix64`; invalid or overflowing mappings write `-1`).
    - `dw_gpu_jagged_trunc_pad_i64`: packs CSR rows into a fixed `[B, max_len]` dense slab (keep-first or keep-last truncation, `pad_val` padding, clamped `out_lengths`).
    - Loading & launch ABI: `dw-gpu-jagged-kernel-catalog arch` returns verified `(name . ptx)` pairs for `alien_ml_dlpack_load_ptx`.
      - Launch with grid `(gx, 1, 1)`, block `256x1x1`, zero shared memory, and checked mode enabled for the trailing fault pointer (nonzero Y/Z blocks do no work; checked launches are not CUDA Graph capturable; PTX 7.8 buffers pass adjacent pointer and signed i64 element-count parameters).
  - [`lib/dw/gpu_mods/gpu_plan.aln`](../lib/dw/gpu_mods/gpu_plan.aln) *(`!io !fs !fs-ro !net !exec !try`)*:
    - GPU AlienQL `DwPlan` router and live launchers for kernels 12..22, including 600M-row SF100 Star-Join and CASE-Ratio execution.
    - Drives 8x A100 multi-pass 10B-row out-of-VRAM streaming and zero-copy 8-GPU DDP ReLU MLP training (`dw-mgpu-ddp-mlp-train`).
  - [`lib/dw/gpu_mods/gpu_exec.aln`](../lib/dw/gpu_mods/gpu_exec.aln) *(`!io !fs !net !exec !try`)*: Single-GPU CUDA OLAP execution engine with opaque typed `DwGpuCol` pre-launch bounds checks, host open-addressing hash-table builder, and async launch/collect pairs.
  - [`lib/dw/gpu_mods/gpu_multi.aln`](../lib/dw/gpu_mods/gpu_multi.aln) *(`!io !fs !net !exec !try`)*: 1..8 GPU multi-GPU sharded cluster coordinator with fail-closed rollback, sync-before-free teardown, deterministic ascending reductions, and exact 4-pass Radix Histogram + Real-Index Top-K over 1B+ rows.
  - [`lib/dw/gpu_mods/gpu_ml_bridge.aln`](../lib/dw/gpu_mods/gpu_ml_bridge.aln) *(`!io !fs !net !exec !try`)*: Zero-copy GPU VRAM OLAP→Alien-ML feature packing and CUDA SGD training bridge (eliminating Host PCIe D2H+H2D bounce; **11.7× faster** on NVIDIA A100).

### GPU Batch Slabs and Jagged CSR

[`dw.gpu_dlpack_slab`](../lib/dw/gpu_mods/gpu_dlpack_slab.aln) is a pure, `--caps none` layout API. Call
`dw-gpu-slab-plan` with `B`, `D`, the dense dtype, a list of CSR group specs, and a byte budget. The dense
matrix is row-major and uses f32 (`0`), f64 (`1`), f16 (`7`), or bf16 (`8`). These are Alien-ML's
[`RtDtype`](../ext/ml/rt_common.h) codes, not DLPack `DLDataType.code` values. For each
`make-dwjaggedspec` pass the table count, `nnz`, and the dtypes of values, lengths, offsets and weights in
that order. Values, lengths and offsets independently use i32 (`2`) or i64 (`4`); weights use f32 (`0`),
f16 (`7`), or `-1` to omit them. A group is table-major: table `k` and batch row `b` use logical row
`k * B + b`. The offsets have `B * tables + 1` entries, including the terminal `nnz` sentinel. Even a
zero-row group has one offset. If `nnz` exceeds the signed i32 limit, use i64 lengths and offsets: the
planner has no per-row counts and must allow for one row containing all the values.

The plan lists `dense`, then `jagged.0.values`, `jagged.0.lengths`, `jagged.0.offsets`, optional
`jagged.0.weights`, and so on. The slices occupy disjoint half-open byte ranges with 256-byte-aligned
starts; empty slices occupy no bytes and may share an address. `total-bytes` includes padding for an
aligned slot stride. The planner refuses a stride greater than `budget / 2` before any device allocation.
The budget covers the two slab slots, not CUDA Graph staging or other runtime workspace. At most
1,024 slices are allowed, so the entire batch fits in one ABI input array.

For host data, `dw-jagged-col` validates the offsets, values and optional f32/f64 weights.
`dw-jagged-row` returns a borrowed span (backing vectors, start and count), and `dw-jagged-truncate`
keeps a logical prefix without slicing or copying the vectors. Truncation is over flattened rows, not
independently over each table. `dw-jagged-encode` takes the same batch size and group spec as the planner
and returns contiguous little-endian buffers, one per CSR tensor, without padding. It rejects i32
narrowing overflow and any staging buffer larger than 64 MiB. The caller can copy each payload to its
slice offset or place it in a single host staging slab for one H2D transfer. Device producers can fill
those offsets directly and skip host serialization entirely.

For [DLPack ABI v1](../ext/ml/rt_dlpack.h), allocate two aligned slots or a single ring allocation with
slot bases `base` and `base + total_bytes`. `dw-gpu-slab-bind` computes the logical `(dev_ptr, numel,
dtype, flags)` fields; marshal them into native `RtDlPtrArg` records in the compiled plan's input/output
order. These are not Alien structs to cast to C. Load kernels with `alien_ml_dlpack_load_ptx` and use
`alien_ml_dlpack_wrap_cuda` only when a handle is needed. Submit pointer plans on the caller CUDA stream
with `RT_DLPACK_RUN_ASYNC`. Keep rotating inputs unmarked (`flags = 0`); graph replay may stage them
with device-to-device copies. Order producers before consumers on the stream (or insert stream waits),
then record one batch completion event after the final consumer. Wait for that event before reusing or
freeing the slot, and release any wrapped handles before freeing their storage. The pure module does not
allocate device memory, submit CUDA work or manage events.

### Live ALDW Batch Streaming

The [native streaming C API](../ext/ml/rt_dw_stream.h) reads ALDW v1 batches from regular files,
POSIX byte streams, or borrowed memory. A shard is a sequence of little-endian batch frames. Each
frame has raw, RLE, or fixed-bit-width column chunks; ALDW uses Nimble-style encodings but does
not read ALNNMB1 or Parquet files directly.

- Configure fixed tensor dimensions and maximum frame and ID counts before starting. The reader
  fills three preallocated host slots without allocating per batch. The CUDA backend pins the
  slots and uses a dedicated stream for transfers and fused preprocessing.
- Poll acquire until it returns a 256-byte-aligned slab lease. CUDA acquire adds a dependency to
  the caller's compute stream without synchronizing the host. The slab exposes BF16 dense values,
  table-major CSR offsets and hashed IDs, recent UHM IDs with zero padding, labels, and weights
  as `RtDlPtrArg` entries. Release on the same stream after submitting the last use.
- CUDA uses the caller's current context on an `sm_80` or newer device. The CPU backend exposes
  the same slab layout with host pointers. Run `make test-dw-stream` to validate both paths; the
  test reports a skip for live CUDA if no supported device is available. Set
  `RT_DW_REQUIRE_CUDA=1` to make that skip fail the test on a CUDA test host.

- From Alien, link with `libalien_ml_rt` and use [`ml.data_ffi`](../lib/ml/train_mods/data_ffi.aln).
  Open one regular-file shard per session with `aldw-open`; poll `aldw-next-batch` into
  preallocated tensor handles until it returns `ok`, `again`, `eof`, or an error.
  CUDA copies are ordered on the session compute stream. `aldw-close` drains the stream
  without freeing the target tensors. `make test-dw-stream` also runs the Alien binding
  and session lifetime tests when a prebuilt Alien compiler is available.

### Who can read the files of a table (`dw.storage`)

The first files of a table have the rights `0644` less the umask. After that, no commit, flush, compaction or upgrade opens a
table to more people: a new file can be read by more than its owner only when `TABLE_META`, `CURRENT` and the newest snapshot,
stripe and delete vector can all be read by everybody. So `chmod 0600` on the files of a table is enough to keep it private, and to open it again, all of
them need the new rights.

- **Groups:** a program can't see here which group a file has, and a new file can get another one. So the rights of a group alone
  are never passed on, in any directory: next to files with `0640` a new one is `0600`. So it is next to `0604`, where the group is
  shut out: in a file of another group its members would count as others. Next to `0664` a new file is `0644`. To share a table
  with a group alone, give the rights again after each commit and flush. This also concerns a table that was made under the umask
  `0027`: its first files are `0640`, and those of the next commit `0600`.
- **Access control lists** are not looked at. A user whom only the list of an old file shuts out can read a new file that
  everybody can read, unless a default list of the directory shuts that user out too.
- **Locks:** lock and lease files are made `0600`. They hold no data. Earlier versions made lock files `0644`, and whoever can
  read such a file can hold its lock and block the writers, so the next use by its owner takes that read right away. A lock file
  that a group or others may write keeps their rights: to share a table with writers, `chmod` the lock files too.
- **Windows** has no such rights. There the access list of the directory decides.
- **Size:** a file of more than 64 MiB can't be one of a table and is refused with an error.

### Zero-ETL AlienDB & Alien-ML Integration

- **From AlienDB (`db`)**:
  - Use `db.dw_bridge/db-snap->dw-table-fast` (see [`bench/db/bench_htap_dw.aln`](../bench/db/bench_htap_dw.aln)) to adopt immutable AlienDB `ColSegment` buffers straight into a `DwTable` without row-by-row re-parsing.
  - Or stream transaction-framed CDC updates (`dw.db_bridge`) into a live concurrent HTAP actor (`htap-actor-start`, `htap-actor-push-cdc`, `htap-actor-query-agg`).
- **Into Alien-ML (`ml`)**: Call `dw.ml_bridge/dw-chunk-share-f32` to share immutable `2,048`-row `f32-vec` chunks directly with pure `ml` code, or `dw-table-export-f32-matrix` to materialize a contiguous `[N, D]` `DwMlTensor` for training, FeatPrep, or filtered vector search (`dw-ann-topk-filtered`).

---

---

### Durable HTAP tables: which changes reach the files (`dw.db_cdc_actor`)

This concerns tables on disk: `dw-htap-durable-start`, and `mvc-dw-durable-start` on top of it. AlienDB itself keeps
every change. Whether the files can follow depends on the key column, because they don't have the row's own key in
AlienDB (`dbrow-pk`), and a delete names only that one.

- **An integer key column that equals the row's own key in every row:** inserts, updates and deletes reach the files. A
  row with another key value is refused.
- **Any other key column** (text, bytes, float, bool, or an integer with other values): use the table for data that only
  grows, or start it again after each batch of changes. A delete is refused. An update is right as long as the key value
  stays the same. Two changes are still wrong without an error: an update of the key value leaves the old row, and a new
  row with the key value of another row replaces that one.
- The first transaction into an empty table decides, as a whole, which of the two kinds it is.

**After an error** from a push, the actor answers every flush, query and request for its stats, and a push of any other new
transaction, with an error that names the refused one, until that is sent again and accepted. So an `ok` from a flush proves
that nothing is missing, apart from the two changes above. (A stop, and a push of a transaction that is applied already, still
get an `ok`.) When the transaction can't be
accepted, start the table again from the current snapshot of the database. The same directory is fine: the start
compares the rows and writes them when they differ. A start refuses rows whose key is null or there twice, and names
them.

**AlienMVC:** the table follows the snapshot that you pass to `mvc-dw-durable-start`. Always pass the current one, since
nothing can tell that it is old.

**Tables from earlier versions** can lack changes, hold a row twice, or have wrong values in the key column. The next start
from the current snapshot puts them right. For a direct `dw-htap-durable-start` the snapshot must not be behind the
transaction number of the files.

## 6. Further Reading

- **[AlienDW Design Specification](designs/db/alien-dw-design.md)**:
  - [Section 2: System Architecture, Mode Matrix & Copy Matrix](designs/db/alien-dw-design.md#2-system-architecture-mode-matrix--copy-matrix)
  - [Section 3: Data Model, Fixnum Arithmetic, Float Total Order & Promotion-Safe Memory](designs/db/alien-dw-design.md#3-data-model-fixnum-arithmetic-float-total-order--promotion-safe-memory)
  - [Section 4: Storage Format (`ALNDW1`) & Crash-Safe MVCC Catalog (`ALNDWC1`)](designs/db/alien-dw-design.md#4-storage-format-alndw1--crash-safe-mvcc-catalog-alndwc1)
  - [Section 7: Formal Verification & Operational Testing](designs/db/alien-dw-design.md#7-formal-verification--operational-testing)
  - [Section 8: Small-Scale-First Benchmark Plan & Fair Iteration Loop](designs/db/alien-dw-design.md#8-small-scale-first-benchmark-plan--fair-iteration-loop)
  - [Section 9: Unified Milestone Roadmap (`M1a -> M1b -> M2 -> M3`)](designs/db/alien-dw-design.md#9-unified-milestone-roadmap-m1a---m1b---m2---m3)
- **[AlienDB User Guide](db.md)** & **[Alien-ML User Guide](ml.md)**: The OLTP and ML layers that connect directly to AlienDW.

---

## Using AlienDW with Universal AlienMVC & Verified Privacy (Level 3)

Applications built on Universal AlienMVC can attach live, zero-ETL AlienDW analytics directly onto their AlienDB store via [`lib/mvc/shell_mods/warehouse.aln`](../lib/mvc/shell_mods/warehouse.aln) and [`lib/mvc/shell_mods/dw_proj.aln`](../lib/mvc/shell_mods/dw_proj.aln):

- **Physical PII stripping before storage**: `mvc-dw-derive-schema` and `mvc-dw-project-snap` build a privacy-projected shadow `DbSnap` that physically omits `VIS-OWNER` and non-`PURP-ANALYTICS` fields before calling `dw.db_cdc_actor/dw-htap-durable-start`, and verify `.mvc_dw_projection.sha256` on startup.
- **Pre-filtered owner-scoped AQL**: `mvc-dw-query-owner-aql` materializes an owner-exclusive `DwTable` via `mvc-dw-filter-table-rows` before AQL binding and structurally rejects joins; admin rollups (`mvc-dw-query-admin-aql`) enforce trusted role checks and the live erasure/consent deny fence.
- **Reference sample**: See [`examples/alienpic/mvc/alienpic_analytics.aln`](../examples/alienpic/mvc/alienpic_analytics.aln), the **[App Builder Guide](app-builder.md)**, and the **[Verified Privacy Guide](privacy.md)**.

- **[Technical Appendix: Formal Verification & Full Benchmark Matrices (`docs/internals/dw-internals.md`)](internals/dw-internals.md)**
