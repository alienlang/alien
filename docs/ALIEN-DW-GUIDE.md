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
  - Executes on a fused affine-FBIP vectorized & multi-core `pmap` physical engine (`dw.aql_exec_{vec,agg,fast,par}`), with W^X sandboxed native UDFs (`dw.udf_jit`), interactive/batch CLI/REPL (`tools/dw/alien_dw.aln`), and `2.76 MiB` zero-dependency **`AlienDW-Wasm`** + AArch64 `--lib` C-ABI (`dw.embed_wasm`).
  - Streaming disk-spilling external HashAgg & Grace Join (`dw.exec_spill`: 8M rows / 3M groups in **850 ms at 107.7 MB RSS** while DuckDB OOMs up to 128 MB).
  - Provides **26 statically verified Alien-S-GPU PTX kernel families**, including columnar decode and dense/jagged preprocessing. Existing OLAP and ML workloads scale from 1x to 8x NVIDIA A100 GPUs (**600M-row SF100**, **1B rows in `1.86-8.76 ms`**, **10B-row 480 GB out-of-VRAM streaming**, and zero-copy 8-GPU VRAM OLAP->Alien-ML SGD & DDP ReLU MLP training).
- **SQL strictly for rendering (`dw.sql_render`) & native binary `ALNR` RPC**:
  - AlienDW executes **AlienQL (`AQL`) only** (zero SQL parsing/execution and zero legacy PGWire surface).
  - For exporting schemas or queries to external databases, pure `--caps none --strict-types` `dw.sql_render` projects typed `DwSchema` DDL and `DwPlan` queries into SQLi-immune parameterized PostgreSQL / DuckDB / SQLite SQL (`$1` / `?1`).
  - Network access uses native authenticated binary `ALNR` RPC and HTTP `/query/aql` returning CSV or Arrow IPC streams (`dw.server_wire`).
- **Zero-ETL AlienDB bridge & Zero-Copy GPU/CPU Alien-ML integration**:
  - Directly adopts immutable `db` `DbSnap` / `ColSegment` tables (`92.3×` speedup) and transaction-framed CDC delete vectors (`dw.db_bridge`, `dw.db_cdc_actor`: `154.6k` OLTP tx/s + `2.5k` OLAP rollups/s).
  - Shares `2,048`-row CPU `f32-vec` chunks (`dw.ml_bridge`) and packs GPU VRAM OLAP columns straight into `ml` CUDA kernels with zero PCIe round-trip (`dw.gpu_ml_bridge`).
- **Zero core Alien bloat**: Lives strictly under `lib/dw/`, adding zero bytes to default Alien binaries that do not import it.

For full binary format layouts, commit/recovery state machines, arithmetic specifications, and the multi-milestone roadmap, see the **[AlienDW Design Specification](ALIEN-DW-DESIGN.md)**.

> **Related docs:** [Alien Stack Home](../README.md) · [Docs Index](README.md) · [AlienDW Design Spec](ALIEN-DW-DESIGN.md) · [AlienDB User Guide](ALIEN-DB-GUIDE.md) · [Alien-ML User Guide](ML-GUIDE.md) · [Verification & Security](verification-and-security.md)

---

## 1. 60-Second Quickstart

Run the full AlienDW test suite, Zero-ETL HTAP benchmark, and verification gates directly from the repository root:

```bash
# 1. Full AlienDW M1a-W7 test, differential parity, fault-injection, CDC, ASOF, AlienQL + sql_render,
#    ALNR wire, Iceberg v2, disk-spill HashAgg/Grace join/sort, 11 PTX kernels & wire fuzzer (21/21 PASS)
build/alien -O2 --lib-dir lib --file tests/dw/run_dw_tests.aln --run main

# 2. All 4 verification modes (-O1, -O2, -O1 GC64K, -O2 GC64K) + strict pure regressions (12/12 PASS)
PATH="$PWD/build:$PATH" ./tests/run_pkg_test.aln dw

# 3. Standalone AlienQL CLI & Interactive REPL (`tools/dw/alien_dw.aln`)
build/alien -O2 --strict-types --lib-dir lib --file tools/dw/alien_dw.aln --out-elf /tmp/alien-dw
/tmp/alien-dw --call main -- -e '(create-table s ((k i32) (v f64))) (insert s ((1 10.5) (2 20.5))) (query :from s :group (k) :select ((count *) (sum v)) :order ((asc k)))'

# 4. Zero-dependency native contract verifier on pure AlienDW invariants (7 contracts, 20 VCs)
build/alien --strict-types --caps none --file lib/dw/verify_dw.aln --verify-native --json

# 5. Mechanized Lean 4.36.0 proofs (requires lean)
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
  - [`lib/dw/aql_exec_vec.aln`](../lib/dw/aql_exec_vec.aln) *(Pure `--caps none`)*: Vectorized physical `DwPlan` executor (`dw-vec-eval-plan`), flat columnar `DwVecHashTable`, early-stop `PlanLimit`, and bounded `PlanTopN`.
  - [`lib/dw/aql_exec_agg.aln`](../lib/dw/aql_exec_agg.aln) *(Pure `--caps none`)*: O(stripes) metadata global agg, fused `F64ExprKind`, column-at-a-time SoA affine-FBIP grouped agg (`Direct1`/`Direct2`/`HashI64`/`HashStr`), aggregate CSE, `COUNT(DISTINCT)` bitset/hash-set, and unboxed Top-N.
  - [`lib/dw/aql_exec_fast.aln`](../lib/dw/aql_exec_fast.aln) *(Pure `--caps none`)*: Zero-materialization `FastStarHT` fused star-join+agg, `ChunkStrDict` DirectArray group-by, band-local parallel Top-K, and 1-pass fused `f64` range+expression scans.
  - [`lib/dw/aql_exec_semi.aln`](../lib/dw/aql_exec_semi.aln) *(Pure `--caps none`)*: Streaming filtering-join bitsets, fused probe aggregation, and sorted `COUNT(DISTINCT)` fast paths.
  - [`lib/dw/aql_exec_ext.aln`](../lib/dw/aql_exec_ext.aln) *(Pure `--caps none`)*: Zero-flatten dense bitset SEMI/ANTI joins, columnar `ExprLit`/`ExprBin` projection, vectorized `CASE WHEN` conditional agg, stripe-disjoint Direct1+HAVING, fused LEFT JOIN+COUNT, multi-key `COUNT(DISTINCT)`, and zero-boxing `PlanTopN`.
  - [`lib/dw/parquet_footer_fast.aln`](../lib/dw/parquet_footer_fast.aln) *(Pure `--caps none`)*: Zero-DOM streaming Thrift Compact Parquet footer & V1 PLAIN page decoder (`10x` faster footer open, `5/5 #1` direct-on-disk Parquet sweep).
  - [`lib/dw/htap_delta.aln`](../lib/dw/htap_delta.aln) *(Pure `--caps none`)*: Incremental HTAP delta-stripe ingestion with strict monotonic LSN watermark fencing, O(1) snapshots, and automatic compaction (companion to `db.dw_live_bridge`).
  - [`lib/dw/embed_lite_wasm.aln`](../lib/dw/embed_lite_wasm.aln) *(Pure `--caps none`)*: Pay-for-what-you-use **`85.9 KiB` raw / `39.5 KiB` gzip** `AlienDW-Lite` wasm32 (**>400x smaller** than ~35 MiB DuckDB-Wasm; `<90 KiB` raw / `<40 KiB` gzip gate in `tests/dw/dw_w9d_lite_wasm_test.aln`) & `224 KiB` AArch64 `--lib` C-ABI edge OLAP library.
  - [`lib/dw/aql_exec_par.aln`](../lib/dw/aql_exec_par.aln) *(`!actors`)*: Multi-core `pmap` morsel physical `DwPlan` executor (`dw-par-eval-plan`, `dw-aql-exec-par`) with deterministic ascending reductions.
  - [`lib/dw/exec_par.aln`](../lib/dw/exec_par.aln) *(`!actors`)*: Multicore `pmap` morsel execution with canonical ascending `0..M-1` reduction (`T=1 == T=W` parity).
  - [`lib/dw/aql_session.aln`](../lib/dw/aql_session.aln) *(`!io !fs !fs-ro !actors !try`)*: Stateful AlienQL session (`create-table`, `insert`, `load/save-parquet|csv|arrow|iceberg`, parallel `query`, `render-sql`, `explain`, `tables`, `set-threads`) backing `tools/dw/alien_dw.aln`.
  - [`lib/dw/sql_render.aln`](../lib/dw/sql_render.aln) *(Pure `--caps none`)*: **SQL strictly for rendering**: SQLi-immune identifier quoting (`sql-quote-ident`), `DwSchema` DDL (`dw-render-ddl`), and parameterized PostgreSQL / DuckDB / SQLite SQL export (`dw-render-query`, `dw-render-explain`).
  - [`lib/dw/udf_jit.aln`](../lib/dw/udf_jit.aln) *(`!jit !try`, stock non-ACR)*: W^X sandboxed native batch UDF JIT (`xa-jit-sandbox`, `caps="none"`, memory + step fuel caps) for AlienQL expressions.
- **Open Formats, Storage, Streaming Spill & Bridges**:
  - [`lib/dw/codec_csv.aln`](../lib/dw/codec_csv.aln) *(Pure `--caps none`)*: Chunked pure-Alien CSV/TSV reader and writer.
  - [`lib/dw/codec_arrow.aln`](../lib/dw/codec_arrow.aln) *(Pure `--caps none`)*: Pure-Alien Apache Arrow IPC File & Stream reader/writer (`dw-table->arrow-ipc-file`, `dw-arrow-ipc->table`).
  - [`lib/dw/codec_parquet.aln`](../lib/dw/codec_parquet.aln) *(Pure `--caps none`)*: Pure-Alien Apache Parquet reader/writer (`PLAIN`/`RLE`/`DICT` -> zero-copy `ChunkStrDict`, `UNCOMPRESSED`/`SNAPPY`/`GZIP`/`LZ4`/`ZSTD`), footer-only metadata `COUNT`/`MIN`/`MAX`, and sound 3VL row-group min/max pruning.
  - [`lib/dw/parquet_scan.aln`](../lib/dw/parquet_scan.aln) *(`!fs !fs-ro !actors !try`)*:
    - Direct-on-disk batched `io_uring` (`uring-ring-pread-u8`) Parquet lakehouse engine with footer-only metadata, byte-range column projection, row-group pruning, bulk PLAIN `bytes-to-vec` decode, and 1-pass worker-local fused evaluation.
  - [`lib/dw/embed_wasm.aln`](../lib/dw/embed_wasm.aln) & [`lib/dw/embed_lite_wasm.aln`](../lib/dw/embed_lite_wasm.aln) *(Pure `--caps none`)*: Zero-dependency `AlienDW-Wasm` (`2.76 MiB` full AQL/HLL/SQL renderer) and **`85.9 KiB` raw / `39.5 KiB` gzip `AlienDW-Lite`** (`>400x` smaller than ~35 MiB DuckDB-Wasm, plus `224 KiB` AArch64 `--lib` C-ABI).
  - [`lib/dw/codec_iceberg.aln`](../lib/dw/codec_iceberg.aln) *(Pure `--caps none`)*: Pure Apache Iceberg v2 metadata/manifest JSON codec (RFC 8259 string/depth-aware scanner) and scoped S3 orphan GC planner.
  - [`lib/dw/codec_nimble.aln`](../lib/dw/codec_nimble.aln) *(Pure `--caps none`)*: Pure zero-C Nimble-inspired columnar & jagged CSR stream codec (`ALNNMB1`, `Trivial`/`RLE`/`Dict`/`Delta`/`BitPack`, optional `LZ4`/`ZSTD`, NULL bitmaps, directory-indexed projection).
  - [`lib/dw/iceberg_ext.aln`](../lib/dw/iceberg_ext.aln) *(Pure `--caps none`)*:
    - Full Apache Iceberg v2 extensions: Appendix B Murmur3-32 and hidden partition transforms (`year`/`month`/`day`/`bucket[N]`/`truncate[W]` with UTF-8 code-point truncation).
    - Merge-on-Read positional (`del_seq >= data_seq`) & multi-column AND equality (`del_seq > data_seq`) deletes, plus REST Catalog CAS codec.
  - [`lib/dw/storage.aln`](../lib/dw/storage.aln) *(`!fs !fs-ro !io !try`)*: Local MVCC catalog (`dw-create-table!`, `dw-open-table`, `dw-open-table-version`, `dw-commit-append!`, `dw-verify-table!`, `dw-vacuum-offline!`) with fail-closed `CURRENT > v_max` detection and path-traversal guards.
  - [`lib/dw/exec_stream.aln`](../lib/dw/exec_stream.aln) *(`!fs-ro !io`)*: Out-of-core stripe streaming (`20M+` rows) over `ALNDW1` (`NONE`/`DEFLATE`/`LZ4`/`SNAPPY`/`ZSTD`/`LZMA`) with zone-map skipping and 16 MiB page caps.
  - [`lib/dw/exec_spill.aln`](../lib/dw/exec_spill.aln) *(`!io !fs !fs-ro !try`)*: Streaming disk-spilling external HashAgg, Grace Hash-Join & K-Way Merge-Sort over Castagnoli CRC32C-verified `ALNSP1` files created exclusively with `O_EXCL|O_NOFOLLOW` mode `0600`.
  - [`lib/dw/db_bridge.aln`](../lib/dw/db_bridge.aln) *(Pure `--caps none`)*: Pure AlienDB (`db`) schema mapping, `DbSnap` baseline ingest, baseline PK validation, transaction-framed CDC collapsing, and merge-on-read suppression.
  - [`lib/dw/db_cdc_actor.aln`](../lib/dw/db_cdc_actor.aln) *(`!actors !fs`)*: Reactive ACR AlienDB-to-AlienDW live HTAP CDC actor with transaction-framed delete vectors and compaction.
  - [`lib/dw/ml_bridge.aln`](../lib/dw/ml_bridge.aln) *(Pure `--caps none`)*: Zero-copy `2,048`-row `f32-vec` chunk sharing (`dw-chunk-share-f32`), 1-copy contiguous `[N, D]` `f32` matrix export (`dw-table-export-f32-matrix`), and filtered exact `ANN_TOPK` (`dw-ann-topk-filtered`).
  - [`lib/dw/multimodal.aln`](../lib/dw/multimodal.aln) *(Pure `--caps none`)*: Opaque `DwHybridTable` fusing structured predicates with `search` BM25 + AVX2 HNSW RRF and Gorilla `tsdb` downsampling/anomaly/causal ASOF joins.
- **Networking, Distributed Lakehouse & Multi-GPU CUDA**:
  - [`lib/dw/server_wire.aln`](../lib/dw/server_wire.aln) *(`!net !actors !io`)*: Authenticated ACR binary `ALNR` RPC (`ALNR-OP-AQL-CSV`/`ARROW`, `INGEST-ARROW`, `EXPORT-PARQUET`) and HTTP `/query/aql` server.
  - [`lib/dw/lakehouse.aln`](../lib/dw/lakehouse.aln) *(`!actors !net !io`)*: Single-CAS 3-node `acr_raft` catalog (`dw/catalog/index`), content-addressed S3 manifests/stripes, pure AWS SigV4 client, and mock S3 actor.
  - [`lib/dw/dist_exec.aln`](../lib/dw/dist_exec.aln) *(`!actors !io`)*: Persistent shard-owning ACR distributed OLAP cluster with adaptive AVX2/scatter-add shuffle and signed `acr_chaos` DST.
  - [`lib/dw/dist_net.aln`](../lib/dw/dist_net.aln) *(`!io !fs !net !actors`)*: Loopback TCP `ALNX1` RPC & Arrow Flight streaming exchange, atomic Iceberg v2 directory I/O, and idempotent S3 GC executor.
  - [`lib/dw/gpu_kernels.aln`](../lib/dw/gpu_kernels.aln) *(Pure `--caps none`)*:
    - 22 statically-verified (`ml.gpu_verify/verify-kernel`) `:checked t` Alien-S-GPU PTX OLAP & ML kernels (`sm_80`/`sm_90`).
    - Covers Q6, Q1, 100K-group f32 atomics, semi-join, open-addressing hash-join, 64-way striped radix histogram, bounded-range Top-K compaction, SF10/shard synthesizers, HLL `p=10` distinct sketch, f64 Top-K compaction, Hillis-Steele Window prefix-sum, branchless `ChunkStrDict` LUT hist, bit-packed i32 decode, late-materialization f64 gather, 3-table Star-Join, conditional CASE-Ratio, and SEMI/ANTI bitset compaction.
    - ML kernels: `dw_gpu_feature_pack_f32`, `dw_gpu_linear_sgd_grad_f32`, register-resident 2-layer ReLU MLP `dw_gpu_mlp_fwd_bwd_f32`, and zero-copy VRAM z-score feature-store normalizer `dw_gpu_vram_feature_norm_f32`.
  - [`lib/dw/gpu_kernels_jagged.aln`](../lib/dw/gpu_kernels_jagged.aln) *(Pure `--caps none`)*:
    - Four more statically verified `:checked t` columnar and jagged CSR kernel families (k23..k26), with five entry points on both `sm_80` and `sm_90`.
    - `dw_gpu_rle_delta_decode_i32`: run-length / per-run delta `i32` stream decode into a contiguous column (binary-searched runs, clamped to `n_runs`, `n_out` and every slice length).
    - `dw_gpu_dense_preproc_f32` and `dw_gpu_dense_preproc_bf16`: fused `[B, D]` non-finite imputation, `[lo, hi]` clamp, optional `log1p(max(0, x))`, and per-column z-score. Select the BF16 entry to write one round-to-nearest-even 16-bit value per cell without an f32 intermediate. Use `bf16` (`RtDtype` **8**); code `7` is IEEE f16 in this runtime.
    - `dw_gpu_jagged_hash_mod_i64`: hash feature-major CSR values with MurmurHash3 `fmix64` over `(bits(value) XOR seed) * mult` (wrapping u64). A nonzero `modulus` reduces the hash before per-feature table-size modulo and table-offset remapping. Use `mult=1, modulus=0` for seeded `fmix64` with just the per-feature reduction. Invalid or overflowing mappings write `-1`.
    - `dw_gpu_jagged_trunc_pad_i64`: CSR rows to a fixed `[B, max_len]` dense slab (keep-first or keep-last truncation, `pad_val` padding, clamped `out_lengths`).
    - `dw-gpu-jagged-kernel-catalog arch` returns verified `(name . ptx)` pairs for in-memory loading via `alien_ml_dlpack_load_ptx`. Launch with grid `(gx, 1, 1)`, block `256x1x1`, zero shared memory, and checked mode enabled for the trailing runtime-supplied fault pointer. Nonzero Y/Z blocks do no work. Checked launches are not CUDA Graph capturable. Buffers use adjacent pointer and signed i64 element-count parameters in PTX 7.8.
    - If updating from the earlier topic-branch ABI, remove `out_bf16` and `emit_bf16` from the f32 launch; use the separate BF16 entry and its sole packed output instead. For hash launches use the seed's unsigned 64-bit representation and append `mult=1, modulus=0` to preserve the earlier hash.
  - [`lib/dw/gpu_plan.aln`](../lib/dw/gpu_plan.aln) *(`!io !fs !fs-ro !net !exec !try`)*: GPU AlienQL `DwPlan` router, live launchers for kernels 12..22, 8x A100 multi-wave 10B-row out-of-VRAM streaming, 600M-row SF100 Star-Join/CASE-Ratio, and zero-copy 8-GPU DDP ReLU MLP sync (`dw-mgpu-ddp-mlp-train`).
  - [`lib/dw/gpu_exec.aln`](../lib/dw/gpu_exec.aln) *(`!io !fs !net !exec !try`)*: Single-GPU CUDA OLAP execution engine with opaque typed `DwGpuCol` pre-launch bounds checks, host open-addressing hash-table builder, and async launch/collect pairs.
  - [`lib/dw/gpu_multi.aln`](../lib/dw/gpu_multi.aln) *(`!io !fs !net !exec !try`)*: 1..8 GPU multi-GPU sharded cluster coordinator with fail-closed rollback, sync-before-free teardown, deterministic ascending reductions, and exact 4-pass Radix Histogram + Real-Index Top-K over 1B+ rows.
  - [`lib/dw/gpu_ml_bridge.aln`](../lib/dw/gpu_ml_bridge.aln) *(`!io !fs !net !exec !try`)*: Zero-copy GPU VRAM OLAP→Alien-ML feature packing and CUDA SGD training bridge (eliminating Host PCIe D2H+H2D bounce; **11.7× faster** on NVIDIA A100).

### GPU Batch Slabs and Jagged CSR

[`dw.gpu_dlpack_slab`](../lib/dw/gpu_dlpack_slab.aln) is a pure, `--caps none` layout API. Call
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

- From Alien, link with `libalien_ml_rt` and use [`ml.data_ffi`](../lib/ml/data_ffi.aln).
  Open one regular-file shard per session with `aldw-open`; poll `aldw-next-batch` into
  preallocated tensor handles until it returns `ok`, `again`, `eof`, or an error.
  CUDA copies are ordered on the session compute stream. `aldw-close` drains the stream
  without freeing the target tensors. `make test-dw-stream` also runs the Alien binding
  and session lifetime tests when a prebuilt Alien compiler is available.

### Zero-ETL AlienDB & Alien-ML Integration

- **From AlienDB (`db`)**:
  - Use `db.dw_bridge/db-snap->dw-table-fast` (see [`bench/db/bench_htap_dw.aln`](../bench/db/bench_htap_dw.aln)) to adopt immutable AlienDB `ColSegment` buffers straight into a `DwTable` without row-by-row re-parsing.
  - Or stream transaction-framed CDC updates (`dw.db_bridge`) into a live concurrent HTAP actor (`htap-actor-start`, `htap-actor-push-cdc`, `htap-actor-query-agg`).
- **Into Alien-ML (`ml`)**: Call `dw.ml_bridge/dw-chunk-share-f32` to share immutable `2,048`-row `f32-vec` chunks directly with pure `ml` code, or `dw-table-export-f32-matrix` to materialize a contiguous `[N, D]` `DwMlTensor` for training, FeatPrep, or filtered vector search (`dw-ann-topk-filtered`).

---

## 4. Formal Verification (Plain English)

Analytical databases fail in subtle, silent ways: an off-by-one zone-map check skips matching rows, an optimizer pushes a filter past a `LEFT JOIN` and drops NULL-extended rows, an `ASOF JOIN` leaks future features into a training label, or a corrupt header overflows a slice offset.

Unit tests only check the few datasets someone thought to construct.

AlienDW backs its query optimizer, pruning rules, and storage invariants with **machine-checked mathematical proofs** that hold for **every possible input**, checked by a small proof kernel with zero skipped steps and zero unproven gaps:

- **Machine-checked model theorems** in [`bench/verify/dw/DwOptProofs.lean`](../bench/verify/dw/DwOptProofs.lean) (Lean 4.36.0, 0 `sorryAx`; see the [proof inventory](verification-and-security.md#complete-lean-4-verification-inventory) for counts):
  - **GPU batch slab and CSR**: the natural-number model proves alignment, pairwise non-overlap, stride containment, the double-buffer budget inequality, and monotone offsets bounded by `nnz`. These are model properties, not a proof of the Alien implementation or CUDA ABI; the slab tests check those layout and encoding rules on the CPU.
  - **20 Wave 10 theorems**: probe-range SEMI/ANTI pruning, bitset span overflow guard, multi-way semi-join bitset pushdown & intersection exactness, Snappy SWAR8/overlap causality, fast Parquet PLAIN bounds, HLL zero-count & linear-counting monotonicity, multi-stripe HTAP LSN fencing, row conservation, idempotent compaction & schema compatibility, Iceberg schema-match & multi-file union row conservation, and non-NaN Top-N trichotomy & cutoff pruning.
  - **26 Wave 9 theorems**: build-side 32-bit bitset bijection & SEMI/ANTI soundness, direct-head slot injectivity, `[bmin, bmax]` range pushdown, inner-join build-side flip commutativity, vectorized `CASE WHEN` conditional sum & 3VL else soundness, stripe-disjoint Direct1+HAVING partition exactness, zero-boxing `PlanTopN` cutoff completeness, unique-left `LEFT JOIN + COUNT` equivalence, 3-key 61-bit `pack3`/`unpack3` bijection, 3VL `PredAnd` commutativity, interior-RG filter-column elision soundness, Thrift Compact ZigZag roundtrip, multi-file Iceberg pruning & row conservation, 1-RG streaming fold equivalence, GPU K17–K22 & DDP all-reduce invariants, and HTAP delta-stripe LSN monotonicity & compaction preservation.
  - **16 `Int` / `Option Int` zone-map pruning theorems**: proving that skipping a stripe on `<`, `<=`, `=`, `>=`, `>`, `<>`, `BETWEEN`, `IS NULL`, or `IS NOT NULL` can never drop a matching row.
  - **8 3-valued logic (`Option Bool`) & bag relational rewrite theorems**: covering filter splitting/merging, projection pruning, join pushdowns, and an explicit counterexample proving why `LEFT JOIN` right-side pushdown is forbidden.
  - **6 exact & total-order aggregation monoid theorems**: guaranteeing morsel-partitioned aggregations produce the exact same result regardless of partitioning.
  - **3 Bloom semi-join soundness theorems**: proving SBBF pushdown is sound for `INNER`/`SEMI` joins and explicitly forbidden for `LEFT`/`ANTI` joins.
  - **3 `ASOF JOIN` causality & tie-break theorems**: guaranteeing availability filtering runs before nearest-timestamp selection (zero future-data leakage) and tie-breaking is deterministic.
  - **17 storage, lakehouse, window & HLL theorems**:
    - Subtraction-safe format bounds, real mark-and-sweep MVCC stripe reclamation, Raft single-CAS catalog linearizability, and content-addressed immutability.
    - Van Herk sliding-window decomposition, signed `i61` no-overflow ASOF & bitset probes, trailing-slash GC prefix disjointness & metadata protection, and HLL register-max monoid laws.
  - **7 Wave 6 theorems**: Apache Iceberg v2 Euclidean `truncate[W]`, `bucket[N]` range, positional (`<=`) & equality (`<`) delete sequence causality, Grace hash-join `partFilter` completeness, K-way merge monotonicity, big-endian 32-bit wire framing roundtrip, and 64-way GPU radix-stripe bounds.
  - **6 Wave 7 theorems**:
    - Right-side `JoinInner` filter pushdown soundness (`filter_push_inner_right`), per-stripe conjunct simplification (`stripe_simplify_conjunct_sound`), and aggregate CSE sum/avg reuse (`agg_cse_same_col_sound`).
    - Commutative range-pair fusion (`range_pair_comm_sound`), disk-spilling HashAgg partition disjointness & completeness (`spill_hash_agg_partition_unique`), and dense `FastStarHT` DirectArray index bounds (`star_direct_array_index_in_bounds`).
  - **20 Wave 8 theorems**:
    - Set-op union/intersect/except/union-all laws, window `ROW_NUMBER` monotonicity & `RANK >= DENSE_RANK`, `PlanWith` CTE substitution equivalence, `HashI64Pair` composite-key injectivity & exact `/` `%` unpack, 2-key `PlanHashJoin` secondary-filter soundness, and 3VL Kleene `PredOr` union & `PredIn` soundness.
    - Parquet row-group min/max pruning, footer `COUNT(*)` exactness & column projection invariance, GPU HLL check-before-atomic, Hillis-Steele prefix scan, Top-K threshold completeness, multi-GPU OOV wave reduction, and `sql_render` quoting injectivity.
- **1,000-query 4-oracle differential fuzzer** ([`bench/dw/fuzz_w8d_aql_4oracle.aln`](../bench/dw/fuzz_w8d_aql_4oracle.aln) + [`bench/dw/fuzz_w8d_4oracle.py`](../bench/dw/fuzz_w8d_4oracle.py)):
  - Verified **1,000 / 1,000** bit-exact parity across `ref_eval == aql_exec_vec == aql_exec_par (T=4) == DuckDB 1.4.5(sql_render(plan))` over randomized CTEs, windows, joins, set ops, and 3VL NULLs.
- **7 native-verified contracts** in [`lib/dw/verify_dw.aln`](../lib/dw/verify_dw.aln) checked directly by `build/alien --verify-native` with zero external tools.

Further reading on Alien verification:

- **[Why Formal Verification (and Why Lean 4)?](verification-and-security.md#why-formal-verification-and-why-lean-4)**: plain-English introduction.
- **[Empirical Proof: Real Bugs Caught by Verification](verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**: real bugs caught across the codebase.

---

## 5. Benchmarks

### Head-to-Head OLAP Benchmarks (`N = 1,000,000` Rows, M1b)

Verified head-to-head results on **AMD EPYC Genoa** (`N = 1,000,000` deterministic LCG rows, `seed = 42`, pinned cores `0-7`, p50 latency in ms, bit-exact parity across all engines):

- AlienDW beats **DuckDB 2.0.1**, **Polars 2.2.0**, **Apache DataFusion 55.0.0**, and **SQLite3** across every query `Q1`-`Q10` at both single-thread (`T=1`) and 8-thread (`T=8`).
- Key highlights: `Q1` (`T=8`) **0.15 ms** vs DuckDB `1.12 ms` (**7.5x**), `Q3` Top-20 (`T=8`) **1.21 ms** vs `5.10 ms` (**4.2x**), `Q4` star join (`T=8`) **0.61 ms** vs `3.03 ms` (**5.0x**), and `Q6` `ASOF JOIN` **14.65 ms** vs `187.69 ms` (**12.8x**).

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-1-light.svg"><img src="assets/bench/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-2-light.svg"><img src="assets/bench/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-3-light.svg"><img src="assets/bench/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-4-light.svg"><img src="assets/bench/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

<details>
<summary>Full Head-to-Head OLAP benchmark table (N = 1,000,000 rows, Q1-Q10)</summary>

- **Q1** (`T=1`): Sorted-range filtered agg:
  - **AlienDW (`-O2`):** **0.46 ms**
  - **DuckDB `2.0.1`:** 1.31 ms
  - **Polars `2.2.0`:** 1.54 ms
  - **DataFusion `55.0.0`:** 3.64 ms
  - **SQLite3:** 37.85 ms
- **Q1** (`T=8`): Sorted-range filtered agg:
  - **AlienDW (`-O2`):** **0.15 ms**
  - **DuckDB `2.0.1`:** 1.12 ms
  - **Polars `2.2.0`:** 0.81 ms
  - **DataFusion `55.0.0`:** 2.42 ms
  - **SQLite3:** n/a
- **Q2** (`T=1` / `T=8`): Low-card `GROUP BY` (`64` groups):
  - **AlienDW (`-O2`):** **2.31 / 0.60 ms**
  - **DuckDB `2.0.1`:** 5.32 / 1.72 ms
  - **Polars `2.2.0`:** 6.67 / 2.17 ms
  - **DataFusion `55.0.0`:** 4.86 / 2.35 ms
  - **SQLite3:** n/a
- **Q3** (`T=1` / `T=8`): High-card `GROUP BY` + Top-20 (`50k` groups):
  - **AlienDW (`-O2`):** **2.35 / 1.21 ms**
  - **DuckDB `2.0.1`:** 10.76 / 5.10 ms
  - **Polars `2.2.0`:** 23.09 / 8.05 ms
  - **DataFusion `55.0.0`:** 10.33 / 6.22 ms
  - **SQLite3:** n/a
- **Q4** (`T=1` / `T=8`): Star-schema hash join + filter + `GROUP BY`:
  - **AlienDW (`-O2`):** **1.76 / 0.61 ms**
  - **DuckDB `2.0.1`:** 4.56 / 3.03 ms
  - **Polars `2.2.0`:** 10.90 / 4.81 ms
  - **DataFusion `55.0.0`:** 4.82 / 3.96 ms
  - **SQLite3:** n/a
- **Q5** (`T=1`): Dict string prefix filter + `GROUP BY`:
  - **AlienDW (`-O2`):** **2.87 ms**
  - **DuckDB `2.0.1`:** 16.30 ms
  - **Polars `2.2.0`:** 31.06 ms
  - **DataFusion `55.0.0`:** 9.77 ms
  - **SQLite3:** 115.80 ms
- **Q6** (`T=1`): Point-in-time `ASOF JOIN` -> `[100k, 4]` `f32` features:
  - **AlienDW (`-O2`):** **14.65 ms**
  - **DuckDB `2.0.1`:** 187.69 ms
  - **Polars `2.2.0`:** 49.46 ms
  - **DataFusion `55.0.0`:** n/a
  - **SQLite3:** n/a
- **Q7**: Cold file-to-result `Q1` (`ALNDW1` mmap vs Parquet / `.duckdb`):
  - **AlienDW (`-O2`):** **3.55 ms**
  - **DuckDB `2.0.1`:** 5.38 ms (pq) · 18.75 ms (db)
  - **Polars `2.2.0`:** n/a
  - **DataFusion `55.0.0`:** 7.47 ms (pq)
  - **SQLite3:** n/a
- **Q9** (`T=1`): Unsorted + nullable multi-key `GROUP BY`:
  - **AlienDW (`-O2`):** **5.10 ms**
  - **DuckDB `2.0.1`:** 7.99 ms
  - **Polars `2.2.0`:** 10.32 ms
  - **DataFusion `55.0.0`:** 9.89 ms
  - **SQLite3:** 262.17 ms
- **Q10** (`T=1`): High-card non-dict string prefix filter + agg:
  - **AlienDW (`-O2`):** **2.21 ms**
  - **DuckDB `2.0.1`:** 9.97 ms
  - **Polars `2.2.0`:** 6.14 ms
  - **DataFusion `55.0.0`:** 2.48 ms
  - **SQLite3:** 54.55 ms

</details>

Reproduce locally:

```bash
# AlienDW Q1-Q10 in-memory & T=1/T=8 benchmark (N = 1,000,000 rows, seed = 42)
build/alien -O2 --lib-dir lib --file bench/dw/bench_dw.aln --out-elf /tmp/bench_dw
taskset -c 0-7 /tmp/bench_dw --call main

# AlienDW Q7 cold-file-to-result benchmark (16 ALNDW1 stripes on disk via fd-mmap-ro)
build/alien -O2 --lib-dir lib --file bench/dw/bench_q7.aln --out-elf /tmp/bench_q7
taskset -c 0-7 /tmp/bench_q7 --call main

# Matched DuckDB / Polars / DataFusion / SQLite3 baselines on the exact same LCG dataset
taskset -c 0-7 python3 bench/dw/bench_rivals.py
```

### Live Zero-ETL HTAP Benchmark (Available Today)

Run the checked-in Zero-ETL AlienDB-to-AlienDW handoff and concurrent ACR HTAP benchmark:

```bash
build/alien --acr -O2 --lib-dir lib --file bench/db/bench_htap_dw.aln --run main
```

[`bench/db/bench_htap_dw.aln`](../bench/db/bench_htap_dw.aln) measures two live workloads with bit-exact checksum verification between AlienDB and AlienDW:

1. **50,000-row Zero-ETL handoff**: compares zero-copy `ColSegment` handoff (`db.dw_bridge/db-snap->dw-table-fast`) against row-by-row `dw.db_bridge/dw-db-ingest-snap`.
2. **Concurrent `--acr -O2` HTAP**: runs a live OLTP writer (`2,000` mixed update/insert/delete transactions streaming CDC to an HTAP actor) concurrently with an OLAP reader executing `20` analytical `GROUP BY region SUM(amount)` rollups, asserting bit-exact final checksum parity.

The current [pinned Parquet A/B sweep](../bench/dw/results.json) records **37.85 ms before and 33.51 ms after** for the 6M-row Snappy PQ4 group-by. Packing four price totals per group reduces the live accumulator state without changing the summation order. All five queries matched bit-for-bit, with identical row-group and column reads. The cross-engine runs below are historical comparisons on their original builds.

### Multi-Wave Scale-Out, AlienQL Core/ClickBench/TPC-H, Direct-on-Parquet `io_uring`, Streaming Spill & 8x A100 GPU Benchmarks (Waves 2-9)

All Wave 2-9 scale-out, AlienQL, ClickBench, 22-query TPC-H, direct-on-disk Parquet `io_uring`, disk-spilling, WebAssembly edge, multimodal, and GPU suites are checked in and verified bit-exact against DuckDB 1.4.5/2.0.1, ClickHouse (`chdb` 4.5.1), Polars 1.36.1/2.2.0, and Apache DataFusion 50.1/55.0:

- **Wave 9A Dynamic AQL 22-Query TPC-H SF1 (`T=8`)**: **5.0x** end-to-end speedup over Wave 8A (`5,980 ms -> 1,180 ms`, beating DuckDB 1.4.5's `1,258 ms` full-suite wall time!): `Q18` `2,695 -> 24.9 ms` (**108x**, #1 over DataFusion & DuckDB), `Q13` `420 -> 13.9 ms` (**30x**, #1), `Q12` `495 -> 31.4 ms` (**15.8x**), `Q22` `132 -> 9.0 ms` (**14.7x**, #1).
- **Wave 9B Direct-on-Disk `io_uring` Parquet (`5/5 #1` clean sweep, 100% pure zero-C Alien!)**: `PQ1` footer meta **`0.227 ms`** (3.6x-460x faster), `PQ2` pruned 5% **`2.03 ms`** (1.6x-34.5x), `PQ3` Q6 disk **`3.93 ms`** (1.24x-19.4x), `PQ4` Q1 Snappy **`24.4 ms`** (beats DuckDB/Polars/DataFusion/chdb), `PQ5` ZSTD pruned **`0.87 ms`** (3.7x-141x).
- **Wave 9C 22/22 Verified PTX, 8x A100 SF100 (600M Rows) & DDP MLP**: `K17` bit-unpack `0.52 ms` (`123.4 GB/s`), `K21` SEMI 75M `1.21 ms` (`62.1B rows/s`), `K18` gather `0.31 ms` (`95.6 GB/s`), 8x A100 **600M-row SF100** Q6 `7.28 ms` / Q1 `19.8 ms` / K19 3-table Star-Join / K20 CASE-Ratio + **64M-row 8-GPU zero-copy VRAM feature-store → DDP ReLU MLP** (`MSE 0.245 -> 0.145`, 0 host copies); plus Wave 8C **10B-row 480 GB OOV** in `1.98 s` Q6 / `2.20 s` Q1.
- **Wave 9D/10 `<90 KiB` `AlienDW-Lite` Wasm, HTAP Delta-Stripe & 2,500-Query Fuzzer**: `embed_lite_wasm.aln` compiles to **`85.9 KiB` raw (`87,939 B`) / `39.5 KiB` gzip (`40,425 B`)** (**>400x smaller** than ~35 MiB DuckDB-Wasm, `1.12 ms` Node inst / `1.02 ms` StarJoin live in `dw_w9d_lite_wasm_test.aln`, `224 KiB` AArch64 `--lib`), with **2,500/2,500** 4-oracle DuckDB parity.

<details>
<summary>Full Multi-Wave scale-out, AlienQL, Parquet io_uring, disk spill & GPU benchmark table (Waves 2-9)</summary>

- **Wave 9A: Full 22-Query TPC-H SF1 Dynamic AQL (6M, T=8):**
  - **Workload:** All 22 queries Q1-Q22 dynamically (`bench/dw/bench_w8a_tpch22_aql.aln`: direct-index/bitset/flipped/projected joins, CASE/CD/HAVING/TopN)
  - **AlienDW (AlienQL):** **`1,180 ms` total** (`Q1=13.3`, `Q2=5.9`, `Q6=5.0`, `Q13=13.9`, `Q18=24.9`, `Q22=9.0 ms`)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** `1,258 ms` total DuckDB 1.4.5 (`Q13=36.8`, `Q18=58.2`, `Q22=27.3 ms`)
  - **Speedup / Notes:** **5.0x vs W8A; beats DuckDB 1.4.5 total 22-query time!**
- **Wave 9B: Direct-on-Disk `io_uring` Parquet Pushdown (6M, 60 RGs, T=8):**
  - **Workload:** `PQ1` footer meta · `PQ2` pruned 5% · `PQ3` Q6 disk · `PQ4` Q1 Snappy · `PQ5` ZSTD pruned (zero-DOM footer/V1-page + interior-RG elision)
  - **AlienDW (AlienQL):** **0.227 / 2.03 / 3.93 / 24.4 / 0.87 ms** (100% pure zero-C Alien!)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 0.82 / 3.20 / 4.89 / 24.84 / 3.24 ms (best of DuckDB / Polars / DataFusion / chdb)
  - **Speedup / Notes:** **5/5 #1 clean sweep (1.02x-460x faster!)**
- **Wave 9C: 22/22 Verified PTX, 8x A100 SF100 (600M) & 8-GPU DDP MLP:**
  - **Workload:** `K17` bit-unpack (`0.52 ms`) · `K21` SEMI 75M (`1.21 ms`) · `K18` gather (`0.31 ms`) · 600M Q6 (`7.28 ms`) / Q1 (`19.8 ms`) / Star3 (`97.2 ms`) / CASE (`88.5 ms`) · **64M-row DDP MLP**
  - **AlienDW (AlienQL):** **82.5B rows/s** SF100 Q6 · **64M VRAM rows -> 12-ep DDP MLP** (`1.22 s`, MSE `0.245->0.145`)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** Zero feature rows leave HBM2e across 8x A100
  - **Speedup / Notes:** **22/22 PTX verified (`sm_80`+`sm_90`); 8-GPU DDP**
- **Wave 9D/10: `AlienDW-Lite` Edge Wasm & AArch64 `--lib`:**
  - **Workload:** Pay-for-what-you-use `lib/dw/embed_lite_wasm.aln` (Node.js & Bun) + `libaliendw_lite_a64.o`
  - **AlienDW (AlienQL):** **`85.9 KiB` raw / `39.5 KiB` gzip** (`1.12 ms` Node inst · `1.02 ms` StarJoin) · `224 KiB` A64 `.o`
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** DuckDB-Wasm (~35 MiB raw / ~11 MiB gzip)
  - **Speedup / Notes:** **>400x smaller than ~35 MiB DuckDB-Wasm; 2,500/2,500 4-oracle fuzz**
- **Wave 8A: Dynamic AQL Ceiling Push (T=8):**
  - **Workload:** `TPCH_Q1_6M` / `CB_Q20_LIKE` / `CB_Q11_SP` / `CB_Q21_URL` / `CB_Q16_UID`
  - **AlienDW (AlienQL):** **8.65-14.4 / 0.215 / 0.559 / 0.538 / 2.12 ms** (Dyn AQL)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 31.21 ms DuckDB Q1 · 1.84 / 2.70 / 2.08 / 6.32 ms W7 baseline
  - **Speedup / Notes:** **2.2x-8.6x vs W7; 2.2x-13.6x vs DuckDB Q1**
- **Wave 8A: Full 22-Query TPC-H SF1 Dynamic AQL (6M, T=8):**
  - **Workload:** All 22 queries Q1-Q22 dynamically via CTEs, Semi/Anti/2-Key Joins, Having (`bench/dw/bench_w8a_tpch22_aql.aln`)
  - **AlienDW (AlienQL):** **6.19 ms** Q2 · **8.65 ms** Q1 · **8.59 ms** Q6 · **11.5 ms** Q15 · **35.6 ms** Q17 (22/22 bit-exact!)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 43.6 / 117.8 / 112.5 / 97.8 / 160.2 ms (DuckDB 1.4.5)
  - **Speedup / Notes:** **22/22 dynamic AQL parity; 4.5x-13.6x on core queries**
- **Wave 8B: Direct-on-Disk `io_uring` Parquet Pushdown (6M, 60 RGs, T=8):**
  - **Workload:** Footer meta (`0/60` RGs) · Pruned 5% (`4/60` RGs, `2/10` cols) · Q1 disk (`58/60` RGs, pure-Alien Snappy) · ZSTD (`3/60` RGs)
  - **AlienDW (AlienQL):** **2.95 / 9.56 / 73.1 / 9.50 ms** (`0.08%`-`19.3%` file bytes read)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 4.36 / 3.07 / 116.6 / 106.5 ms (DuckDB / ClickHouse `chdb`)
  - **Speedup / Notes:** **Beats DuckDB/Polars on footer meta & ClickHouse 5/5**
- **Wave 8C: 16/16 Verified PTX Kernels & 8x A100 10B-Row OOV + ReLU MLP:**
  - **Workload:** GPU HLL 5M (`0.48 ms`) · Dict LUT 60M (`1.71 ms`) · Window 60M (`13.5 ms`) · VRAM ReLU MLP 8.4M×15ep (`53.0 ms`, MSE `1.46->0.031`) · **10B-row 480 GB OOV** (10×1B waves)
  - **AlienDW (AlienQL):** **1.98 s** Q6 · **2.20 s** Q1 across **10,000,000,000 rows** (8x A100-40GB, 0 OOM)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** Exceeds 320 GB cluster VRAM (`1.5x` OOV)
  - **Speedup / Notes:** **5.06B rows/s end-to-end OOV; 16/16 PTX verified**
- **Wave 8D: `AlienDW-Wasm` Edge OLAP & AArch64 `--lib`:**
  - **Workload:** Zero-dep wasm32 (`lib/dw/embed_wasm.aln`, Node.js & Bun) + AArch64 `--lib` C-ABI
  - **AlienDW (AlienQL):** **`2.76 MiB`** wasm (`5.89 ms` inst · `8.92 ms` Q1 20K · `12.98 ms` Q6 20K)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** DuckDB-Wasm (~35 MiB)
  - **Speedup / Notes:** **12.7x smaller than DuckDB-Wasm; 1,000/1,000 4-oracle fuzz**
- **Wave 7B: Core OLAP 1M (T=8, Dynamic & Staged AQL):**
  - **Workload:** Q0-Q7 (Metadata, Range, Grp64, Grp50K, StarJoin, Prefix, Rev, Dist)
  - **AlienDW (AlienQL):** **0.004-4.03 ms** (Dyn) · **0.0002-3.03 ms** (Staged)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 0.25-15.1 ms (DuckDB 1.4.5 / chdb 4.5.1 / Polars / DataFusion)
  - **Speedup / Notes:** **8/8 won (2.0x-56x)**
- **Wave 7B: Streaming Disk-to-Disk Spill (8M rows, 3M groups):**
  - **Workload:** External HashAgg under RAM cap (`128 MB` input)
  - **AlienDW (AlienQL):** **850.0 ms @ 107.7 MB peak RSS**
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** DuckDB 1.4.5 **OOM** at 48/64/96/128 MB (929.4 ms @ 256 MB)
  - **Speedup / Notes:** **1.09x faster, 2.4x less RAM**
- **Wave 7C: Zero-Copy GPU VRAM OLAP→Alien-ML SGD (NVIDIA A100):**
  - **Workload:** 15.3M rows × 4 features pack + 10-epoch CUDA SGD in HBM2e
  - **AlienDW (AlienQL):** **6.88 ms** (`2.99` pack + `3.89` train; MSE `3.66 -> 0.0085`)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** **80.44 ms** PCIe D2H+H2D CPU bounce alone (`612.9 MB`)
  - **Speedup / Notes:** **11.7x faster**
- **Wave 6B: 1,000,000,000 rows (8× NVIDIA A100 PTX):**
  - **Workload:** `W6B_MGPU8_Q6_1B` / `HASH_JOIN_1B` / `Q1_1B` / `GROUP_100K_1B`
  - **AlienDW (AlienQL):** **1.86 / 2.63 / 3.61 / 8.76 ms** (up to 537B rows/s)
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** ~356–1,564 ms (CPU est.)
  - **Speedup / Notes:** **~179x–432x**
- **Wave 5A/7C: 60,000,000 rows (1× A100 PTX vs T=8 CPU):**
  - **Workload:** `GPU_Q6` / `Q1` / `GROUP_100K` / `HASH_JOIN`
  - **AlienDW (AlienQL):** **0.66–1.50 / 2.20–2.47 / 5.16–5.62 / 1.18–2.08 ms**
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 21.37 / 82.32 / 93.81 / 68.16 ms
  - **Speedup / Notes:** **18.2x–57.8x**
- **Wave 5B: Full 22-Query TPC-H SF1 (6M, T=8 CPU):**
  - **Workload:** All 22 queries Q1-Q22 (22/22 won)
  - **AlienDW (AlienQL):** **0.63-6.93 ms**
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 4.52-128.78 ms
  - **Speedup / Notes:** **2.21x-94.6x**
- **Wave 5B: Windows (2M) & HLL (6M) (T=8 CPU):**
  - **Workload:** `ROWNUM_SUM` / `MOVAVG` / `HLL_DISTINCT`
  - **AlienDW (AlienQL):** **27.84 / 31.56 / 3.02 ms**
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 71.70 / 65.73 / 3.39 ms
  - **Speedup / Notes:** **1.12x-2.58x**
- **Wave 5C: Multimodal Lakehouse (T=8 CPU):**
  - **Workload:** `BM25+HNSW 10K` / `Gorilla 1M` / `ASOF 1M`
  - **AlienDW (AlienQL):** **0.301 / 1.983 / 2.026 ms**
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 1.328 / 3.831 / 3.566 ms
  - **Speedup / Notes:** **1.76x-4.41x**
- **Wave 4/5D/5E: Distributed Cluster (16M rows):**
  - **Workload:** `DIST_Q1 P8` / `SHUFFLE_TOPN P8` / `TCP_Q1_16M`
  - **AlienDW (AlienQL):** **1.87 / 17.68 / 4.86 ms**
  - **Best Rival (DuckDB / ClickHouse / Polars / DataFusion):** 6.96 / 51.56 / 6.96 ms
  - **Speedup / Notes:** **1.43x-3.72x**

</details>

### Cross-Engine Open-Format Interop & Standalone Tooling

- **Open-format round-trip (`bench/dw/test_w7d_open_interop.py`)**: Verified bit-exact bidirectional interop across **AlienDW (pure AQL) ↔ PyArrow 21.0.0 ↔ DuckDB 1.4.5 ↔ ClickHouse (`chdb` 4.5.1) ↔ Apache Iceberg v2** (Parquet, Arrow IPC, CSV, and Iceberg v2 snapshots).
- **Standalone AQL CLI / REPL (`tools/dw/alien_dw.aln`)**: Batch (`-e`, `-f`) and interactive stdin REPL supporting schema DDL, inserts, Parquet/Arrow/CSV/Iceberg load/save, parallel AlienQL queries, and parameterized `(render-sql :postgres|:duckdb|:sqlite ...)` export.
- **Zero-Clang AArch64 AOT**: Pure AlienDW (`--target aarch64-linux --strict-types --caps none`) compiles directly to static AArch64 ELF64 binaries and passes all differential regressions under `qemu-aarch64`.

---

## 6. Further Reading

- **[AlienDW Design Specification](ALIEN-DW-DESIGN.md)**:
  - [Section 2: System Architecture, Mode Matrix & Copy Matrix](ALIEN-DW-DESIGN.md#2-system-architecture-mode-matrix--copy-matrix)
  - [Section 3: Data Model, Fixnum Arithmetic, Float Total Order & Promotion-Safe Memory](ALIEN-DW-DESIGN.md#3-data-model-fixnum-arithmetic-float-total-order--promotion-safe-memory)
  - [Section 4: Storage Format (`ALNDW1`) & Crash-Safe MVCC Catalog (`ALNDWC1`)](ALIEN-DW-DESIGN.md#4-storage-format-alndw1--crash-safe-mvcc-catalog-alndwc1)
  - [Section 7: Formal Verification & Operational Testing](ALIEN-DW-DESIGN.md#7-formal-verification--operational-testing)
  - [Section 8: Small-Scale-First Benchmark Plan & Fair Iteration Loop](ALIEN-DW-DESIGN.md#8-small-scale-first-benchmark-plan--fair-iteration-loop)
  - [Section 9: Unified Milestone Roadmap (`M1a -> M1b -> M2 -> M3`)](ALIEN-DW-DESIGN.md#9-unified-milestone-roadmap-m1a---m1b---m2---m3)
- **[AlienDB User Guide](ALIEN-DB-GUIDE.md)** & **[Alien-ML User Guide](ML-GUIDE.md)**: The OLTP and ML layers that connect directly to AlienDW.

---

## Using AlienDW with Universal AlienMVC & Verified Privacy (Level 3)

Applications built on Universal AlienMVC can attach live, zero-ETL AlienDW analytics directly onto their AlienDB store via [`lib/mvc/warehouse.aln`](../lib/mvc/warehouse.aln) and [`lib/mvc/dw_proj.aln`](../lib/mvc/dw_proj.aln):

- **Physical PII stripping before storage**: `mvc-dw-derive-schema` and `mvc-dw-project-snap` build a privacy-projected shadow `DbSnap` that physically omits `VIS-OWNER` and non-`PURP-ANALYTICS` fields before calling `dw.db_cdc_actor/dw-htap-durable-start`, and verify `.mvc_dw_projection.sha256` on startup.
- **Pre-filtered owner-scoped AQL**: `mvc-dw-query-owner-aql` materializes an owner-exclusive `DwTable` via `mvc-dw-filter-table-rows` before AQL binding and structurally rejects joins; admin rollups (`mvc-dw-query-admin-aql`) enforce trusted role checks and the live erasure/consent deny fence.
- **Reference sample**: See [`examples/alienpic/mvc/alienpic_analytics.aln`](../examples/alienpic/mvc/alienpic_analytics.aln), the **[App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, and the **[Verified Privacy Guide](ALIEN-PRIVACY-GUIDE.md)**.
