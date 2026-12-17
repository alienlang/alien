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
  - Executes on a fused affine-FBIP vectorized & multi-core `pmap` physical engine (`dw.aql_exec_{vec,agg,fast,ext,semi,cd,fused_join,util,par,par_ext}`), with W^X sandboxed native UDFs (`dw.udf_jit`), interactive/batch CLI/REPL (`tools/dw/alien_dw.aln`), **`42.1 KiB` raw / `16.2 KiB` gz `AlienDW-Lite`** (`--wasm-strip`) + **`1.85 MiB` raw / `565.5 KiB` gz** full `AlienDW-Wasm` + **`103.8 KiB`** AArch64 `--lib` C-ABI.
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

For full binary format layouts, commit/recovery state machines, arithmetic specifications, and the multi-milestone roadmap, see the **[AlienDW Design Specification](ALIEN-DW-DESIGN.md)**.

> **Related docs:** [Alien Stack Home](../README.md) · [Docs Index](README.md) · [AlienDW Design Spec](ALIEN-DW-DESIGN.md) · [AlienDB User Guide](ALIEN-DB-GUIDE.md) · [Alien-ML User Guide](ML-GUIDE.md) · [Verification & Security](verification-and-security.md)

---

## 1. 60-Second Quickstart

Run the full AlienDW test suite, Zero-ETL HTAP benchmark, and verification gates directly from the repository root:

```bash
# 1. Core AlienDW test suite: differential parity, fault-injection, CDC, ASOF, AlienQL + sql_render,
#    ALNR wire, Iceberg v2, disk-spill HashAgg/Grace join/sort, 26 PTX kernels, Nimble & CLI checks (34/34 PASS)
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
  - [`lib/dw/aql_exec_vec.aln`](../lib/dw/aql_exec_vec.aln) *(Pure `--caps none`)*: Vectorized physical `DwPlan` executor (`dw-vec-eval-plan`), flat columnar `DwVecHashTable`, early-stop `PlanLimit`, and bounded `PlanTopN`.
  - [`lib/dw/aql_exec_agg.aln`](../lib/dw/aql_exec_agg.aln) *(Pure `--caps none`)*: O(stripes) metadata global agg, fused `F64ExprKind`, column-at-a-time SoA affine-FBIP grouped agg (`Direct1`/`Direct2`/`HashI64`/`HashStr`), aggregate CSE, `COUNT(DISTINCT)` bitset/hash-set, and unboxed Top-N.
  - [`lib/dw/aql_exec_fast.aln`](../lib/dw/aql_exec_fast.aln) *(Pure `--caps none`)*: Zero-materialization `FastStarHT` fused star-join+agg, `ChunkStrDict` DirectArray group-by, band-local parallel Top-K, and 1-pass fused `f64` range+expression scans.
  - [`lib/dw/aql_exec_semi.aln`](../lib/dw/aql_exec_semi.aln) *(Pure `--caps none`)*: Streaming filtering-join bitsets, fused multi-way unique-key join chains (`DwMpBuild`), fused probe aggregation, and sorted `COUNT(DISTINCT)` fast paths.
  - [`lib/dw/aql_exec_util.aln`](../lib/dw/aql_exec_util.aln) *(Pure `--caps none`)*: Shared AQL executor helpers (sound disjunctive/conjunctive side-predicate extraction & pushdown, totality guards, and flat slot hashing).
  - [`lib/dw/aql_exec_ext.aln`](../lib/dw/aql_exec_ext.aln) *(Pure `--caps none`)*: Zero-flatten dense bitset SEMI/ANTI joins, columnar `ExprLit`/`ExprBin` projection, vectorized `CASE WHEN` conditional agg, stripe-disjoint Direct1+HAVING, fused LEFT JOIN+COUNT, partitioned multi-key `COUNT(DISTINCT)`, and zero-boxing `PlanTopN`.
  - [`lib/dw/parquet_footer_fast.aln`](../lib/dw/parquet_footer_fast.aln) *(Pure `--caps none`)*: Zero-DOM streaming Thrift Compact Parquet footer & V1 PLAIN page decoder with bounded decompression caps and 61-bit `INT64` range checks.
  - [`lib/dw/htap_delta.aln`](../lib/dw/htap_delta.aln) *(Pure `--caps none`)*: Incremental HTAP delta-stripe ingestion with strict monotonic LSN watermark fencing, O(1) snapshots, and automatic compaction (companion to `db.dw_live_bridge`).
  - [`lib/dw/embed_lite_wasm.aln`](../lib/dw/embed_lite_wasm.aln) *(Pure `--caps none`)*: Import-free, stripped **`42.1 KiB` raw (`43,116 B`) / `16.2 KiB` deterministic gzip (`16,633 B`)** `AlienDW-Lite` wasm32 (**>800x smaller** than ~35 MiB DuckDB-Wasm; `<88 KiB` raw / `<40 KiB` gzip ratchet in `tests/dw/dw_w9d_lite_wasm_test.aln`) & **`103.8 KiB` (`106,248 B`, `38.9 KiB` gz)** AArch64 `--lib` C-ABI edge OLAP library.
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
  - [`lib/dw/embed_wasm.aln`](../lib/dw/embed_wasm.aln) & [`lib/dw/embed_lite_wasm.aln`](../lib/dw/embed_lite_wasm.aln) *(Pure `--caps none`)*:
    - Zero-dependency stripped `AlienDW-Wasm` (**`1.85 MiB` raw / `565.5 KiB` gzip** full AQL/HLL/SQL renderer) and **`42.1 KiB` raw / `16.2 KiB` gzip `AlienDW-Lite`** (**>800x smaller** than ~35 MiB DuckDB-Wasm, plus **`103.8 KiB`** AArch64 `--lib` C-ABI).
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
    - Core OLAP kernels: Q6, Q1, 100K-group f32 atomics, semi-join, open-addressing hash-join, 64-way striped radix histogram, bounded-range Top-K compaction, and SF10/shard synthesizers.
    - Advanced analytics kernels: HLL `p=10` distinct sketch, f64 Top-K compaction, Hillis-Steele Window prefix-sum, branchless `ChunkStrDict` LUT hist, bit-packed i32 decode, late-materialization f64 gather, 3-table Star-Join, conditional CASE-Ratio, and SEMI/ANTI bitset compaction.
    - ML kernels: `dw_gpu_feature_pack_f32`, `dw_gpu_linear_sgd_grad_f32`, register-resident 2-layer ReLU MLP `dw_gpu_mlp_fwd_bwd_f32`, and zero-copy VRAM z-score feature-store normalizer `dw_gpu_vram_feature_norm_f32`.
  - [`lib/dw/gpu_kernels_jagged.aln`](../lib/dw/gpu_kernels_jagged.aln) *(Pure `--caps none`)*:
    - Four additional statically verified `:checked t` columnar and jagged CSR kernel families (k23..k26), with five entry points on both `sm_80` and `sm_90`.
    - `dw_gpu_rle_delta_decode_i32`: run-length / per-run delta `i32` stream decode into a contiguous column (binary-searched runs, clamped to `n_runs`, `n_out` and every slice length).
    - `dw_gpu_dense_preproc_f32` and `dw_gpu_dense_preproc_bf16`: fused `[B, D]` non-finite imputation, `[lo, hi]` clamp, optional `log1p(max(0, x))`, and per-column z-score. Select the BF16 entry to write one round-to-nearest-even 16-bit value per cell without an f32 intermediate (use `bf16`, `RtDtype` **8**; code `7` is IEEE f16).
    - `dw_gpu_jagged_hash_mod_i64`: hashes feature-major CSR values with MurmurHash3 `fmix64` over `(bits(value) XOR seed) * mult` (wrapping u64, unsigned 64-bit seed).
      - A nonzero `modulus` reduces the hash before per-feature table-size modulo and offset remapping (`mult=1, modulus=0` runs plain seeded `fmix64`; invalid or overflowing mappings write `-1`).
    - `dw_gpu_jagged_trunc_pad_i64`: packs CSR rows into a fixed `[B, max_len]` dense slab (keep-first or keep-last truncation, `pad_val` padding, clamped `out_lengths`).
    - Loading & launch ABI: `dw-gpu-jagged-kernel-catalog arch` returns verified `(name . ptx)` pairs for `alien_ml_dlpack_load_ptx`.
      - Launch with grid `(gx, 1, 1)`, block `256x1x1`, zero shared memory, and checked mode enabled for the trailing fault pointer (nonzero Y/Z blocks do no work; checked launches are not CUDA Graph capturable; PTX 7.8 buffers pass adjacent pointer and signed i64 element-count parameters).
  - [`lib/dw/gpu_plan.aln`](../lib/dw/gpu_plan.aln) *(`!io !fs !fs-ro !net !exec !try`)*:
    - GPU AlienQL `DwPlan` router and live launchers for kernels 12..22, including 600M-row SF100 Star-Join and CASE-Ratio execution.
    - Drives 8x A100 multi-pass 10B-row out-of-VRAM streaming and zero-copy 8-GPU DDP ReLU MLP training (`dw-mgpu-ddp-mlp-train`).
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

AlienDW backs its query optimizer, pruning rules, and storage invariants with **machine-checked mathematical proofs** over formal models of the optimizer and storage invariants (within each theorem's stated model and assumptions), checked by Lean's proof kernel with `0 sorry` (zero skipped proof steps inside Lean):

- **Machine-checked model theorems** in [`bench/verify/dw/DwOptProofs.lean`](../bench/verify/dw/DwOptProofs.lean) (Lean 4.36.0, 0 `sorryAx`; see the [proof inventory](verification-and-security.md#complete-lean-4-verification-inventory) for counts):
  - **GPU batch slab and CSR**: the natural-number model proves alignment, pairwise non-overlap, stride containment, the double-buffer budget inequality, and monotone offsets bounded by `nnz`. These are model properties, not a proof of the Alien implementation or CUDA ABI; the slab tests check those layout and encoding rules on the CPU.
  - **SEMI/ANTI bitset, Parquet/Snappy, HTAP & Iceberg union invariants (20 theorems)**:
    - Probe-range SEMI/ANTI pruning, bitset span overflow guard, multi-way semi-join bitset pushdown & intersection exactness, Snappy SWAR8/overlap causality, fast Parquet PLAIN bounds, and HLL zero-count & linear-counting monotonicity.
    - Multi-stripe HTAP LSN fencing, row conservation, idempotent compaction & schema compatibility, Iceberg schema-match & multi-file union row conservation, and non-NaN Top-N trichotomy & cutoff pruning.
  - **Join pushdown, conditional agg, Top-N, Parquet/Iceberg & GPU DDP invariants (26 theorems)**:
    - Build-side 32-bit bitset bijection & SEMI/ANTI soundness, direct-head slot injectivity, `[bmin, bmax]` range pushdown, inner-join build-side flip commutativity, vectorized `CASE WHEN` conditional sum & 3VL else soundness, and stripe-disjoint Direct1+HAVING partition exactness.
    - Zero-boxing `PlanTopN` cutoff completeness, unique-left `LEFT JOIN + COUNT` equivalence, 3-key 61-bit `pack3`/`unpack3` bijection, 3VL `PredAnd` commutativity, interior-RG filter-column elision soundness, and Thrift Compact ZigZag roundtrip.
    - Multi-file Iceberg pruning & row conservation, 1-RG streaming fold equivalence, GPU K17-K22 & DDP all-reduce invariants, and HTAP delta-stripe LSN monotonicity & compaction preservation.
  - **Zone-map pruning (`Int` / `Option Int`, 16 theorems)**: proving that skipping a stripe on `<`, `<=`, `=`, `>=`, `>`, `<>`, `BETWEEN`, `IS NULL`, or `IS NOT NULL` can never drop a matching row.
  - **3-valued logic (`Option Bool`) & bag relational rewrites (8 theorems)**: covering filter splitting/merging, projection pruning, join pushdowns, and an explicit counterexample proving why `LEFT JOIN` right-side pushdown is forbidden.
  - **Exact & total-order aggregation monoids (6 theorems)**: guaranteeing morsel-partitioned aggregations produce the exact same result regardless of partitioning.
  - **Bloom semi-join soundness (3 theorems)**: proving SBBF pushdown is sound for `INNER`/`SEMI` joins and explicitly forbidden for `LEFT`/`ANTI` joins.
  - **`ASOF JOIN` causality & tie-break (3 theorems)**: guaranteeing availability filtering runs before nearest-timestamp selection (zero future-data leakage) and tie-breaking is deterministic.
  - **Storage, lakehouse, window & HLL invariants (17 theorems)**:
    - Subtraction-safe format bounds, real mark-and-sweep MVCC stripe reclamation, Raft single-CAS catalog linearizability, and content-addressed immutability.
    - Van Herk sliding-window decomposition, signed `i61` no-overflow ASOF & bitset probes, trailing-slash GC prefix disjointness & metadata protection, and HLL register-max monoid laws.
  - **Iceberg v2 transforms, deletes, Grace join, merge-sort & GPU radix bounds (7 theorems)**:
    - Apache Iceberg v2 Euclidean `truncate[W]`, `bucket[N]` range, and positional (`<=`) / equality (`<`) delete sequence causality.
    - Grace hash-join `partFilter` completeness, K-way merge monotonicity, big-endian 32-bit wire framing roundtrip, and 64-way GPU radix-stripe bounds.
  - **Join/conjunct optimization, aggregate CSE, range fusion & disk-spill partitioning (6 theorems)**:
    - Right-side `JoinInner` filter pushdown soundness (`filter_push_inner_right`), per-stripe conjunct simplification (`stripe_simplify_conjunct_sound`), and aggregate CSE sum/avg reuse (`agg_cse_same_col_sound`).
    - Commutative range-pair fusion (`range_pair_comm_sound`), disk-spilling HashAgg partition disjointness & completeness (`spill_hash_agg_partition_unique`), and dense `FastStarHT` DirectArray index bounds (`star_direct_array_index_in_bounds`).
  - **Set ops, windows, CTEs, Parquet pruning, multi-GPU streaming & SQL quoting (20 theorems)**:
    - Set-op union/intersect/except/union-all laws, window `ROW_NUMBER` monotonicity & `RANK >= DENSE_RANK`, `PlanWith` CTE substitution equivalence, `HashI64Pair` composite-key injectivity & exact `/` `%` unpack, 2-key `PlanHashJoin` secondary-filter soundness, and 3VL Kleene `PredOr` union & `PredIn` soundness.
    - Parquet row-group min/max pruning, footer `COUNT(*)` exactness & column projection invariance, GPU HLL check-before-atomic, Hillis-Steele prefix scan, Top-K threshold completeness, multi-GPU OOV pass reduction, and `sql_render` quoting injectivity.
- **1,000-query 4-oracle differential fuzzer** ([`bench/dw/fuzz_w8d_aql_4oracle.aln`](../bench/dw/fuzz_w8d_aql_4oracle.aln) + [`bench/dw/fuzz_w8d_4oracle.py`](../bench/dw/fuzz_w8d_4oracle.py)):
  - Verified **1,000 / 1,000** bit-exact parity across `ref_eval == aql_exec_vec == aql_exec_par (T=4) == DuckDB 1.4.5(sql_render(plan))` over randomized CTEs, windows, joins, set ops, and 3VL NULLs.
- **7 native-verified contracts** in [`lib/dw/verify_dw.aln`](../lib/dw/verify_dw.aln) checked directly by `build/alien --verify-native` with zero external tools.

Further reading on Alien verification:

- **[Why Formal Verification (and Why Lean 4)?](verification-and-security.md#why-formal-verification-and-why-lean-4)**: plain-English introduction.
- **[Empirical Proof: Real Bugs Caught by Verification](verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**: real bugs caught across the codebase.

---

## 5. Benchmarks

### Head-to-Head OLAP Benchmarks (`N = 1,000,000` Rows)

Verified head-to-head results on **AMD EPYC Genoa** (`N = 1,000,000` deterministic LCG rows, `seed = 42`, pinned quiet cores, interleaved p50 latency in ms, exact discrete & `<1e-9` relative float checksum parity across all compared engines; synced directly with [`bench/dw/results.json`](../bench/dw/results.json)):

- Leads **DuckDB 2.0.1**, **Polars 2.2.0**, **Apache DataFusion 55.0.0**, and **SQLite 3.53.1** across all **13/13** Core 1M OLAP configurations (`Q1`-`Q4` at `T=1` & `T=8`; `Q5`, `Q6`, `Q7`, `Q9`, `Q10` at `T=1`):
  - `Q1` filtered scan (`T=8`): **0.35 ms** vs DuckDB `1.39 ms` (**3.97x** faster)
  - `Q2` low-card group-by (`T=8`): **0.94 ms** vs DuckDB `2.93 ms` (**3.12x** faster) and Polars `3.39 ms` (**3.61x** faster)
  - `Q3` Top-20 (`T=1` / `T=8`): **2.17 / 1.85 ms** vs best rival `14.16 / 8.91 ms` (**6.53x / 4.82x** faster)
  - `Q4` star join (`T=1` / `T=8`): **1.93 / 0.65 ms** vs DuckDB `6.60 / 4.34 ms` (**3.42x / 6.68x** faster)
  - `Q5` dict string prefix (`T=1`): **3.45 ms** vs DataFusion `12.86 ms` (**3.73x** faster) and DuckDB `17.87 ms` (**5.18x** faster)
  - `Q6` `ASOF JOIN` (`T=1`): **11.31 ms** vs Polars `106.88 ms` (**9.45x** faster) and DuckDB `243.09 ms` (**21.49x** faster)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-1-light.svg"><img src="assets/bench/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-2-light.svg"><img src="assets/bench/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-3-light.svg"><img src="assets/bench/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/dw-4-light.svg"><img src="assets/bench/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
</p>

<details>
<summary>Full Head-to-Head Core 1M OLAP breakdown (N = 1,000,000 rows, synced with bench/dw/results.json)</summary>

- **Q1** (`T=1`): Sorted-range filtered agg:
  - **AlienDW (`-O2`):** **0.67 ms**
  - **DuckDB `2.0.1`:** 1.64 ms
  - **Polars `2.2.0`:** 2.85 ms
  - **DataFusion `55.0.0`:** 4.73 ms
  - **SQLite `3.53.1`:** 51.71 ms
- **Q1** (`T=8`): Sorted-range filtered agg:
  - **AlienDW (`-O2`):** **0.35 ms**
  - **DuckDB `2.0.1`:** 1.39 ms
  - **Polars `2.2.0`:** 2.05 ms
  - **DataFusion `55.0.0`:** 3.17 ms
- **Q2** (`T=1` / `T=8`): Low-card `GROUP BY` (`64` groups):
  - **AlienDW (`-O2`):** **2.40 / 0.94 ms**
  - **DataFusion `55.0.0`:** 6.83 / 4.26 ms
  - **DuckDB `2.0.1`:** 7.80 / 2.93 ms
  - **Polars `2.2.0`:** 9.69 / 3.39 ms
  - **SQLite `3.53.1` (`T=1`):** 285.15 ms
- **Q3** (`T=1` / `T=8`): High-card `GROUP BY` + Top-20 (`50k` groups):
  - **AlienDW (`-O2`):** **2.17 / 1.85 ms**
  - **DataFusion `55.0.0`:** 14.16 / 11.34 ms
  - **DuckDB `2.0.1`:** 15.33 / 8.91 ms
  - **Polars `2.2.0`:** 32.02 / 15.16 ms
  - **SQLite `3.53.1` (`T=1`):** 452.02 ms
- **Q4** (`T=1` / `T=8`): Star-schema hash join + filter + `GROUP BY`:
  - **AlienDW (`-O2`):** **1.93 / 0.65 ms**
  - **DuckDB `2.0.1`:** 6.60 / 4.34 ms
  - **DataFusion `55.0.0`:** 6.61 / 5.85 ms
  - **Polars `2.2.0`:** 16.24 / 8.04 ms
  - **SQLite `3.53.1` (`T=1`):** 388.03 ms
- **Q5** (`T=1`): Dict string prefix filter + `GROUP BY`:
  - **AlienDW (`-O2`):** **3.45 ms**
  - **DataFusion `55.0.0`:** 12.86 ms
  - **DuckDB `2.0.1`:** 17.87 ms
  - **Polars `2.2.0`:** 25.81 ms
  - **SQLite `3.53.1`:** 141.01 ms
- **Q6** (`T=1`): Point-in-time `ASOF JOIN` -> `[100k, 4]` `f32` features:
  - **AlienDW (`-O2`):** **11.31 ms**
  - **Polars `2.2.0`:** 106.88 ms
  - **DuckDB `2.0.1`:** 243.09 ms
- **Q7** (`T=1`): Cold file-to-result `Q1` (`ALNDW1` mmap vs Parquet / `.duckdb`):
  - **AlienDW (`-O2`):** **2.48 ms**
  - **Polars `2.2.0`:** 3.19 ms (pq)
  - **DuckDB `2.0.1`:** 8.43 ms (pq) · 51.91 ms (db)
  - **DataFusion `55.0.0`:** 10.08 ms (pq)
- **Q9** (`T=1`): Unsorted + nullable multi-key `GROUP BY`:
  - **AlienDW (`-O2`):** **5.64 ms**
  - **DuckDB `2.0.1`:** 10.96 ms
  - **DataFusion `55.0.0`:** 12.94 ms
  - **Polars `2.2.0`:** 16.63 ms
  - **SQLite `3.53.1`:** 334.84 ms
- **Q10** (`T=1`): High-card non-dict string prefix filter + agg:
  - **AlienDW (`-O2`):** **2.28 ms**
  - **DataFusion `55.0.0`:** 3.61 ms
  - **Polars `2.2.0`:** 9.03 ms
  - **DuckDB `2.0.1`:** 13.22 ms
  - **SQLite `3.53.1`:** 68.74 ms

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

The pinned [Parquet sweep](../bench/dw/results.json) wins **5/5 `#1`** against DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0.0, and `chdb` 4.5.1 using direct-on-page raw streaming (zero extra `bytes-to-vec` copies on unfiltered Q1 `sp <= 8` and Q6 `disc`/`qty`/`ep` pages), bounded `w`-RG waves for Q1 (resetting each worker's scratch nursery per RG), and data-only half-RG Q6 page partitioning batched across `<= w` workers with O(1) bounded accumulator storage (`<= 384 KiB/worker`, separate from per-page inflation buffers). All five queries are live-verified bit-exact between AlienDW `T=1` and `T=8` (with identical internal `rgs`/`cols`/`bytes` scan statistics) and match external engines on exact discrete values and `<1e-12` relative finite float sums.

### Scale-Out, AlienQL, Direct-on-Parquet `io_uring`, Streaming Spill & 8x A100 GPU Benchmarks

The four primary 53-query CPU suites (Core 1M `13/13`, TPC-H SF1 Dynamic AQL `22/22`, ClickBench 1M `13/13`, and Direct-on-Disk Parquet Lake 6M `5/5`) are measured interleaved on pinned quiet Genoa cores against one unified latest rival baseline (**DuckDB `2.0.1`**, **Polars `2.2.0`**, **Apache DataFusion `55.0.0`**, **PyArrow `26.0.1`**, **ClickHouse `chdb` `4.5.1`**, and **SQLite `3.53.1`**); additional spill, multimodal, distributed, and 8x A100 GPU suites below retain their checked-in harness baselines:

- **Dynamic AQL 22-Query TPC-H SF1 (`T=8`, `22/22 #1`):**
  - Full 22-query total: **`331.1 ms`** (**2.46x** faster than DuckDB 2.0.1's `815.7 ms` and **3.63x** faster than DataFusion 55.0.0's `1,201.8 ms`; **22/22 `#1`** with every single query **1.11x-7.85x** faster than the best rival, deterministic `T=8` SHA-256 across runs, and DuckDB 2.0.1 row-count and first-row 2-decimal checksum parity).
  - Key queries: `Q1` in **15.19 ms** (`1.62x`), `Q2` in **3.62 ms** (`3.15x`), `Q3` in **14.14 ms** (`1.29x`), `Q4` in **8.15 ms** (`1.93x`), `Q5` in **10.37 ms** (`1.95x`), `Q6` in **3.86 ms** (`1.99x`), `Q12` in **12.56 ms** (`1.40x`), `Q14` in **5.84 ms** (`1.93x`), `Q16` in **5.65 ms** (`2.05x`), `Q17` in **10.89 ms** (`7.85x`), `Q19` in **9.66 ms** (`2.01x`), `Q21` in **67.39 ms** (`4.23x`), and `Q22` in **7.53 ms** (`2.22x`).
- **Direct-on-Disk `io_uring` Parquet (100% pure zero-C Alien, 6M rows, 60 RGs, `T=8`, `5/5 #1`):**
  - `PQ1` footer metadata (`63,550 B` logical footer / `65,540 B` physical `pread` of `4 B` header + `64 KiB` tail): **`0.28 ms`** (**2.65x** faster than best rival DataFusion `0.74 ms`).
  - `PQ2` pruned 5% scan: **`2.06 ms`** (**1.28x** faster than best rival Polars `2.63 ms`).
  - `PQ3` Q6 on disk: **`3.58 ms`** (**1.17x** faster than best rival Polars `4.19 ms`).
  - `PQ4` Q1 Snappy: **`25.81 ms`** (**1.12x** faster than best rival DuckDB `28.80 ms`).
  - `PQ5` ZSTD pruned scan: **`1.45 ms`** (**1.55x** faster than best rival Polars `2.25 ms`).
- **Verified PTX Kernels, 8x A100 SF100 (600M Rows), 10B-Row OOV & DDP MLP:**
  - Single-kernel throughput: `K17` bit-unpack in **`0.52 ms`** (`123.4 GB/s`), `K21` SEMI 75M in **`1.21 ms`** (`62.1B rows/s`), and `K18` gather in **`0.31 ms`** (`95.6 GB/s`).
  - 8x A100 **600M-row SF100**: Q6 in **`7.28 ms`**, Q1 in **`19.8 ms`**, plus K19 3-table Star-Join and K20 CASE-Ratio.
  - 8-GPU zero-copy VRAM feature-store to DDP ReLU MLP (64M rows): MSE `0.245 -> 0.145` with zero host copies.
  - 8x A100 **10B-row 480 GB out-of-VRAM**: Q6 in **`1.98 s`** and Q1 in **`2.20 s`** with zero OOM.
- **Stripped Edge Wasm, AArch64 C-ABI & CLI Deployment Matrix:**
  - `AlienDW-Lite` Wasm32 (`embed_lite_wasm.aln`, `--wasm-strip`): **`42.1 KiB` raw (`43,116 B`) / `16.2 KiB` deterministic `gzip -9 -n` (`16,633 B`)** (**>800x smaller** than ~35 MiB DuckDB-Wasm; `<88 KiB` raw / `<40 KiB` gz ratchet).
  - `AlienDW-Lite` AArch64 `--lib` (`alndw_lite.o`): **`103.8 KiB` raw (`106,248 B`) / `38.9 KiB` `gzip -9 -n` (`39,860 B`)** with verified C header syntax.
  - `AlienDW` Full Wasm32 (`embed_wasm.aln`, `--wasm-strip`): **`1.85 MiB` raw (`1,944,299 B`) / `565.5 KiB` `gzip -9 -n` (`579,045 B`)**.
  - Standalone `alien-dw` native x86-64 CLI: **`9.33 MiB` raw (`9,787,280 B`) / `2.74 MiB` `gzip -9 -n` (`2,876,081 B`)**.
  - Live `AlienDW-Lite` execution (`dw_w9d_lite_wasm_test.aln`): Node.js `0.98 ms` instantiation (`q1=0.60 ms`, `sj=0.98 ms`, `topn=0.93 ms`), Bun `31.54 ms` instantiation (`q1=0.38 ms`, `sj=1.06 ms`, `topn=0.87 ms`), exact-oracle HLL within `<= 3.9%` across `1..10,000` keys; the 4-oracle fuzzer passes **2,500/2,500** queries against DuckDB.

<details>
<summary>Full scale-out, AlienQL, Parquet io_uring, disk spill & GPU benchmark breakdown</summary>

- **22-Query TPC-H SF1 Dynamic AQL Suite (6M rows, adapted SF1 schema, T=8, 22/22 `#1`):**
  - **Workload:** All 22 queries Q1-Q22 dynamically (`bench/dw/bench_w8a_tpch22_aql.aln` matching `bench/dw/bench_w5b_rivals.py`: O(1)-state fixed data-block zero-SelVec Q6 and 2-way cross-build equality Q5 fast paths, disjoint-stripe Top-K hash agg, fused INNER+ANTI+3-key `COUNT(DISTINCT)`, `DwIdIdx` CASE scan, band-merge Direct1 Top-K, sound side-predicate pushdown)
  - **AlienDW (AlienQL):** **`331.1 ms` total** (`Q1=15.19`, `Q2=3.62`, `Q3=14.14`, `Q4=8.15`, `Q5=10.37`, `Q6=3.86`, `Q7=19.10`, `Q8=15.20`, `Q9=36.44`, `Q10=19.72`, `Q11=5.41`, `Q12=12.56`, `Q13=13.87`, `Q14=5.84`, `Q15=6.17`, `Q16=5.65`, `Q17=10.89`, `Q18=24.25`, `Q19=9.66`, `Q20=16.07`, `Q21=67.39`, `Q22=7.53 ms`)
  - **DuckDB 2.0.1 / DataFusion 55.0.0:** `815.7 ms` / `1,201.8 ms` total (full per-query rival timings in [`bench/dw/results.json`](../bench/dw/results.json))
  - **Notes:** **22/22 `#1`** (**1.11x-7.85x** per query), **2.46x faster** than DuckDB 2.0.1 and **3.63x faster** than DataFusion 55.0.0 on total 22-query wall time
- **Direct-on-Disk `io_uring` Parquet Pushdown (6M rows, 60 RGs, T=8, 5/5 `#1`):**
  - **`PQ1` footer meta (`0/60` RGs, `63,550 B` logical / `65,540 B` physical `pread`):** **0.28 ms** vs `0.74 ms` DataFusion 55.0.0 (`2.65x`)
  - **`PQ2` pruned 5% (`4/60` RGs, `2/10` cols):** **2.06 ms** vs `2.63 ms` Polars 2.2.0 (`1.28x`)
  - **`PQ3` Q6 disk (`9/60` RGs, `4/10` cols):** **3.58 ms** vs `4.19 ms` Polars 2.2.0 (`1.17x`)
  - **`PQ4` Q1 Snappy (`58/60` RGs, `7/10` cols):** **25.81 ms** vs `28.80 ms` DuckDB 2.0.1 (`1.12x`)
  - **`PQ5` ZSTD pruned (`3/60` RGs, `3/10` cols):** **1.45 ms** vs `2.25 ms` Polars 2.2.0 (`1.55x`)
  - **Notes:** 100% pure zero-C Alien; multi-page V1 PLAIN raw streaming (zero extra `bytes-to-vec` copy on unfiltered Q1 `sp <= 8` & Q6 `disc`/`qty`/`ep` pages), bounded `w`-RG Q1 waves (resetting each worker's scratch nursery per RG), data-only half-RG Q6 split batched across `<= w` workers (live-verified `T=1 == T=8` exact parity across all 5 queries), O(1) bounded worker accumulator memory (`<= 384 KiB/worker`, separate from per-page inflation buffers)
- **Verified PTX Kernels, 8x A100 SF100 (600M rows) & 8-GPU DDP MLP:**
  - **Single kernels:** `K17` bit-unpack (`0.52 ms`), `K21` SEMI 75M (`1.21 ms`), `K18` gather (`0.31 ms`)
  - **600M-row SF100 (8x A100):** Q6 **7.28 ms** (**82.5B rows/s**), Q1 **19.8 ms**
  - **600M-row joins & expressions (8x A100):** Star3 **97.2 ms**, CASE **88.5 ms**
  - **64M-row 8-GPU DDP MLP:** 12 epochs in **1.22 s** (MSE `0.245 -> 0.145`), zero host copies across 8x A100
  - **Notes:** All 26 OLAP/ML/jagged PTX kernel families verified `:checked t` on `sm_80` and `sm_90`
- **`AlienDW-Lite` Edge Wasm & AArch64 `--lib`:**
  - **Artifact (`lib/dw/embed_lite_wasm.aln`, `--wasm-strip`):** **`42.1 KiB` raw (`43,116 B`) / `16.2 KiB` deterministic gzip (`16,633 B`)** (`103.8 KiB` AArch64 `alndw_lite.o`)
  - **Latency (Node.js):** `0.98 ms` instantiation, `0.60 ms` Q1, `0.98 ms` StarJoin, `0.93 ms` TopN (Bun: `31.54 ms` instantiation, `0.38 ms` Q1, `1.06 ms` StarJoin, `0.87 ms` TopN)
  - **Size comparison:** **>800x smaller** than DuckDB-Wasm (~35 MiB raw / ~11 MiB gzip)
  - **Parity:** **2,500/2,500** 4-oracle fuzzer parity; HLL within `<= 3.9%` across `1..10,000` distinct keys
- **Dynamic AQL ClickBench 1M (T=8, 13/13 `#1`):**
  - **ClickBench latencies (`0.003-1.087 ms`, `4.66 ms` total vs DuckDB 2.0.1 `54.26 ms` / `chdb` 4.5.1 `59.20 ms` / Polars 2.2.0 `60.88 ms` / DataFusion 55.0.0 `62.01 ms`):** `CB_Q0` **0.003 ms** (`7.00x`), `CB_Q1` **0.389 ms** (`2.15x`), `CB_Q2` **0.177 ms** (`1.31x`), `CB_Q3` **0.174 ms** (`2.13x`), `CB_Q4` **0.518 ms** (`12.25x`), `CB_Q5` **0.350 ms** (`11.01x`), `CB_Q6` **0.008 ms** (`22.62x`), `CB_Q7` **0.424 ms** (`3.17x`), `CB_Q8` **0.481 ms** (`4.09x`), `CB_Q11` **0.403 ms** (`14.25x`), `CB_Q16` **1.087 ms** (`7.94x`), `CB_Q20` **0.287 ms** (`18.23x`), `CB_Q21` **0.358 ms** (`20.18x`)
- **10B-Row Out-of-VRAM (480 GB) & GPU Analytics (8x A100-40GB):**
  - **Single-GPU analytics:** HLL 5M (**0.48 ms**), Dict LUT 60M (**1.71 ms**), Window 60M (**13.5 ms**)
  - **Single-GPU VRAM ReLU MLP:** 8.4M rows x 15 epochs in **53.0 ms** (MSE `1.46 -> 0.031`)
  - **10B-row 480 GB OOV (10 x 1B passes):** Q6 in **1.98 s** (**5.06B rows/s**), Q1 in **2.20 s** with zero OOM (1.5x cluster VRAM)
- **`AlienDW-Wasm` Full Edge OLAP:**
  - **Artifact (`lib/dw/embed_wasm.aln`, `--wasm-strip`):** **`1.85 MiB` raw (`1,944,299 B`) / `565.5 KiB` gzip (`579,045 B`)** (**>19x smaller** than ~11 MiB gz DuckDB-Wasm)
  - **Latency (Node.js):** `6.44 ms` instantiation, `9.07 ms` Q1 (20K), `11.00 ms` Join (20K) (Bun: `81.09 ms` instantiation, `8.66 ms` Q1, `9.06 ms` Join)
  - **Parity:** **1,000/1,000** 4-oracle parity
- **Core OLAP 1M (T=8, Dynamic & Staged AQL):**
  - **Workload:** Q0-Q7 (Metadata, Range, Grp64, Grp50K, StarJoin, Prefix, Rev, Dist)
  - **AlienDW (AlienQL):** **0.004-4.03 ms** (Dynamic), **0.0002-3.03 ms** (Staged)
  - **Best Rival (DuckDB / `chdb` / Polars / DataFusion):** `0.25-15.1 ms` (**2.0x-56x** faster)
- **Streaming Disk-to-Disk Spill (8M rows, 3M groups):**
  - **Workload:** External HashAgg under RAM cap (`128 MB` input)
  - **AlienDW (AlienQL):** **850.0 ms** at **107.7 MB measured peak RSS**
  - **DuckDB 1.4.5:** **OOM** at `48/64/96/128 MB` `memory_limit`; runs `929.4 ms` at `256 MB` `memory_limit` (**1.09x** faster, **2.4x** below DuckDB 1.4.5's lowest passing tested `memory_limit`)
- **Zero-Copy GPU VRAM OLAP->Alien-ML SGD (NVIDIA A100):**
  - **Workload:** 15.3M rows x 4 features pack + 10-epoch CUDA SGD in HBM2e
  - **AlienDW (AlienQL):** **6.88 ms** (`2.99 ms` pack + `3.89 ms` train; MSE `3.66 -> 0.0085`)
  - **PCIe CPU-bounce baseline:** **80.44 ms** for D2H+H2D transfer alone (`612.9 MB`; AlienDW is **11.7x faster**)
- **1B Rows (8x NVIDIA A100 PTX):**
  - **`Q6_1B` / `HASH_JOIN_1B`:** **1.86 ms** (up to 537B rows/s) and **2.63 ms**
  - **`Q1_1B` / `GROUP_100K_1B`:** **3.61 ms** and **8.76 ms**
  - **CPU estimate:** ~356-1,564 ms (**~179x-432x** speedup)
- **60M Rows (1x A100 PTX vs T=8 CPU):**
  - **`Q6` / `Q1`:** **0.66-1.50 ms** (vs `21.37 ms` CPU) and **2.20-2.47 ms** (vs `82.32 ms` CPU)
  - **`GROUP_100K` / `HASH_JOIN`:** **5.16-5.62 ms** (vs `93.81 ms` CPU) and **1.18-2.08 ms** (vs `68.16 ms` CPU)
  - **Speedup:** **18.2x-57.8x** faster than T=8 CPU
- **Staged 22-Query TPC-H SF1 (6M rows, T=8 CPU):**
  - **AlienDW (AlienQL):** **0.63-6.93 ms** across Q1-Q22
  - **Best Rival:** `4.52-128.78 ms` (**2.21x-94.6x** faster)
- **Windows (2M) & HLL (6M) (T=8 CPU):**
  - **`ROWNUM_SUM` / `MOVAVG`:** **27.84 ms** (vs `71.70 ms`) and **31.56 ms** (vs `65.73 ms`)
  - **`HLL_DISTINCT`:** **3.02 ms** (vs `3.39 ms`; **1.12x-2.58x** faster across all three)
- **Multimodal Lakehouse (T=8 CPU):**
  - **`BM25+HNSW 10K`:** **0.301 ms** vs `1.328 ms` rival
  - **`Gorilla 1M` / `ASOF 1M`:** **1.983 ms** (vs `3.831 ms`) and **2.026 ms** (vs `3.566 ms`; **1.76x-4.41x** faster)
- **Distributed Cluster (16M rows):**
  - **`DIST_Q1 P8` / `TCP_Q1_16M`:** **1.87 ms** and **4.86 ms** vs `6.96 ms` rival
  - **`SHUFFLE_TOPN P8`:** **17.68 ms** vs `51.56 ms` rival (**1.43x-3.72x** faster)

</details>

### Cross-Engine Open-Format Interop & Standalone Tooling

- **Open-format interop (`bench/dw/test_w7d_open_interop.py`):** Verified bidirectional Parquet and Arrow IPC value/aggregate parity with **PyArrow 26.0.1**, read parity on AlienDW-written Parquet in **DuckDB 2.0.1** and **ClickHouse (`chdb` 4.5.1)**, and AlienDW **Apache Iceberg v2** metadata/snapshot round-trip.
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
