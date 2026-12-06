<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-warehouse-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-warehouse-icon.svg">
    <img src="assets/alien-warehouse-icon.svg" alt="AlienDW icon" width="44">
  </picture>
</p>

# AlienDW User Guide (`exp.dw`)

**AlienDW (`exp.dw`)** is an opt-in, pure-by-default, formally verified columnar analytical engine and lakehouse (`lib/exp/dw/`, 35 modules) built directly on Alien. It unifies:

- **Native columnar lakehouse storage (`ALNDW1` / `ALNDWC1`) & open formats**: Immutable Castagnoli CRC32C-checksummed stripes (`<= 65,536` rows per stripe, fixed `2,048`-row vectorized chunks; `NONE`/`DEFLATE`/`LZ4`/`SNAPPY`/`ZSTD`/`LZMA` page codecs), per-stripe total-order zone maps, 256-bit split-block Bloom filters (SBBF), dictionary/RLE/PLAIN encodings, crash-safe multi-writer MVCC snapshots (`fd-flock` + online reader leases), plus pure-Alien CSV, Apache Arrow IPC, Apache Parquet, and Apache Iceberg v2 interop.
- **Staged, vectorized, out-of-core, distributed & GPU query execution**: Compile-time typed schemas (`deftable`) and hygienic query macros (`defquery-global-agg`, `defquery-direct-group`, `defquery-udf-filter-agg`) expand straight into monomorphic Alien `-O2` loops, paired with a `2,048`-row vectorized `DwPlan` engine (joins, `ASOF JOIN`, window functions, HLL/t-digest sketches, CBO join planning, `pmap` multicore), out-of-core `fd-pread`/`io_uring` streaming, distributed `acr_raft` / SigV4 S3 / TCP `ALNX1` + Arrow Flight exchange, multimodal BM25+HNSW+Gorilla TSDB, and native Alien PTX/CUDA single-GPU and 8x A100 multi-GPU OLAP.
- **Full pure SQL-99 / analytical frontend**: Pure bounded-depth SQL parser, binder, and full SQL engine (`exp.dw.sql_parser`, `exp.dw.sql_bridge`, `exp.dw.sql_engine`: `WITH` CTEs, `UNION`/`INTERSECT`/`EXCEPT`, `DISTINCT`, `HAVING`, `OVER` windows, `APPROX_COUNT_DISTINCT`/`APPROX_QUANTILE`, `ASOF JOIN`, `IN`/`NOT IN` subqueries, and `EXPLAIN [ANALYZE]`) executing over the exact same `DwTable` instances.
- **Zero-ETL AlienDB bridge & direct Alien-ML chunk sharing**: Directly adopts immutable `exp.db` `DbSnap` / `ColSegment` tables and live durable HTAP CDC delete vectors (`exp.dw.db_bridge`, `exp.dw.db_cdc_actor`, `exp.db.dw_bridge`), and shares `2,048`-row `f32-vec` chunks or exports dense `[N, D]` feature matrices and filtered ANN retrieval straight into Alien-ML (`exp.dw.ml_bridge`) with zero intermediate serialization.
- **Zero core Alien bloat**: Lives strictly under `lib/exp/dw/`, adding zero bytes to default Alien binaries that do not import it.

For full binary format layouts, commit/recovery state machines, arithmetic specifications, and the multi-milestone roadmap, see the **[AlienDW Design Specification](ALIEN-DW-DESIGN.md)**.

> **Related docs:** [Alien Stack Home](../README.md) · [Docs Index](README.md) · [AlienDW Design Spec](ALIEN-DW-DESIGN.md) · [AlienDB User Guide](ALIEN-DB-GUIDE.md) · [Alien-ML User Guide](ML-GUIDE.md) · [Verification & Security](verification-and-security.md)

---

## 1. 60-Second Quickstart

Run the full AlienDW test suite, Zero-ETL HTAP benchmark, and verification gates directly from the repository root:

```bash
# 1. Full AlienDW M1-M3 + Waves 5A-6C test, differential parity, out-of-core, Arrow/Parquet/Iceberg,
#    Raft/S3/TCP, multimodal, PTX/GPU, full SQL engine, PG v3 wire server, wire fuzzer, and GC64K suite (20/20 suites, M1a-W6C)
build/alien -O2 --lib-dir lib --file tests/dw/run_dw_tests.aln --run main

# 2. Zero-ETL AlienDB -> AlienDW handoff (50k rows) + live concurrent ACR HTAP benchmark
build/alien --acr -O2 --lib-dir lib --file bench/db/bench_htap_dw.aln --run main

# 3. Zero-dependency native contract verifier on pure AlienDW invariants (7 contracts, 20 VCs)
build/alien --strict-types --caps none --file lib/exp/dw/verify_dw.aln --verify-native --json

# 4. Mechanized Lean 4 model-level proofs (53 public / 57 total theorems, zero unproven gaps; requires lean)
build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/dw/DwOptProofs.lean
```

---

## 2. Quick Example: Typed Table, Staged Aggregation & SQL on One Table

Save the pure `--strict-types --caps none` program below as `dw_demo.aln`. It defines a typed `sales` table with `deftable`, compiles a monomorphic grouped aggregation (`rev-by-region`) directly over packed columnar vectors with `defquery-direct-group`, and runs the equivalent SQL query over the exact same `DwTable` via `dw-sql-exec`:

```lisp
(import result :as res)
(import exp.dw.schema :as s)
(import exp.dw.column :as c)
(import exp.dw.query_dsl :as dsl)
(import exp.dw.sql_bridge :as sql)

;; Compile-time typed columnar table + staged grouped aggregation (-O2 packed loops, 0 SQL parse)
(dsl/deftable sales-schema "sales"
  (("id" (s/DwI64) nil)
   ("region" (s/DwI32) nil)
   ("amount" (s/DwF64) nil))
  (0))

(dsl/defquery-direct-group rev-by-region sales-schema 1 2 4)

(def- mk-row ((id i64) (reg i64) (amt f64)) -> (pvec s/DwVal)
  (s/dw-pvec-from-list (list (s/DwValI64 id) (s/DwValI32 reg) (s/DwValF64 amt))))

(def- fmt-sql ((rows (list (pvec s/DwVal))) (acc str)) -> str
  (if (null rows)
    acc
    (let* ((r (car rows))
           (line (cat "r" (s/dw-val-to-str (pvec-ref r 0))
                      ":cnt=" (s/dw-val-to-str (pvec-ref r 1))
                      ",sum=" (s/dw-val-to-str (pvec-ref r 2)))))
      (fmt-sql (cdr rows) (if (fx= (len acc) 0) line (cat acc " | " line))))))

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
         (sql-out
           (match (sql/dw-sql-exec
                    (s/dw-default-config) catalog
                    "SELECT region, COUNT(*) AS cnt, SUM(amount) AS total FROM sales GROUP BY region ORDER BY region ASC")
             ((res/Ok rs) (fmt-sql rs ""))
             ((res/Err e) (cat "err:" (s/dw-err-msg e))))))
    (cat "native=[" native-out "] sql=[" sql-out "]")))
```

Compile and run with `-O2 --strict-types --caps none`:

```bash
build/alien -O2 --strict-types --caps none --lib-dir lib --file dw_demo.aln --run main
# => "native=[r0:cnt=2,sum=200.0 | r1:cnt=2,sum=125.0 | r2:cnt=1,sum=250.0] sql=[r0:cnt=2,sum=200.0 | r1:cnt=2,sum=125.0 | r2:cnt=1,sum=250.0]"
```

Both the compile-time staged query (`rev-by-region`) and the SQL-99 frontend (`dw-sql-exec`) execute purely (`--caps none`) over the same immutable `DwTable` and agree bit-for-bit.

---

## 3. Core Capabilities & Module Map

All **35** checked-in modules under [`lib/exp/dw/`](../lib/exp/dw/) split cleanly between a pure `--caps none --strict-types` analytical core and thin effectful shells for multicore, streaming I/O, distributed lakehouse networking, and GPU execution:

| Group | Modules (`lib/exp/dw/`) | Purity / Effects | Responsibility |
|---|---|---|---|
| **Schema, Storage & Open Formats (8)** | `schema.aln`, `column.aln`, `format.aln`, `codec_csv.aln`, `codec_arrow.aln`, `codec_parquet.aln`, `codec_iceberg.aln`, `storage.aln` | Pure (`--caps none`); `storage.aln` `!fs !fs-ro !io !try` | `DwType`/`DwSchema`/`DwVal`, exact 117-bit `IntSum117`, checked `DwDec64`, `SafeNeumaier`, `2,048`-row `DwChunk` + zone maps + 256-bit SBBF, `ALNDW1` (`NONE`/`DEFLATE`/`LZ4`/`SNAPPY`/`ZSTD`/`LZMA`) + `ALNDVD1` + `ALNDWC1`, RFC-4180 CSV, Arrow IPC (File & Stream), Parquet, Iceberg v2 metadata + safe S3 GC planner, and M1 lockdir / M2 `fd-flock` + online-lease MVCC catalog. |
| **Planner, Staged DSL & Vectorized / Streaming Execution (9)** | `plan.aln`, `query_dsl.aln`, `exec_scan.aln`, `exec_agg.aln`, `exec_join.aln`, `exec_window.aln`, `ref_eval.aln`, `exec_par.aln`, `exec_stream.aln` | Pure (`--caps none`); `exec_par.aln` `!actors`; `exec_stream.aln` `!fs !fs-ro !actors !try` | `DwPlan` 3VL/bag optimizer, staged `(deftable)`/`(defquery-*)` + UDF JIT macros, `2,048`-row vectorized scan/filter/dict LUT, `GlobalScalar`/`DirectArray`/`RadixHash`/`TopN`, 5 hash-join kinds + `ASOF JOIN`, partitioned window functions (incl. Van Herk O(N) moving AVG) + HLL/t-digest/CMS sketches + CBO join planner, reference oracle, `pmap` morsel parallelism, and out-of-core `fd-pread` / `mmap` / persistent `io_uring` streaming. |
| **Full SQL Engine (4)** | `sql_parser.aln`, `sql_bridge.aln`, `sql_engine.aln`, `sql_engine_util.aln` | Pure (`--caps none`) | Bounded SQL-99 lexer/parser, `DwPlan` binder, and Wave 6A full analytical SQL engine (`WITH` CTEs, `UNION`/`INTERSECT`/`EXCEPT`, `DISTINCT`, `HAVING`, `OVER` windows, `APPROX_COUNT_DISTINCT`/`APPROX_QUANTILE`, `ASOF JOIN`, `IN`/`NOT IN` subqueries, constant `SELECT`, `EXPLAIN [ANALYZE]`). |
| **Distributed Lakehouse, Wire Servers & Bridges (9)** | `lakehouse.aln`, `dist_exec.aln`, `dist_net.aln`, `server_wire.aln`, `pgwire_codec.aln`, `pgwire_server.aln`, `db_bridge.aln`, `db_cdc_actor.aln`, `ml_bridge.aln` | Pure (`pgwire_codec`, `db_bridge`, `ml_bridge`); `!actors !net !fs !try` for ACR/distributed | 3-node `acr_raft` catalog + SigV4 S3 client, distributed ACR exchange shuffle + `acr_chaos` DST, multi-socket TCP/`ALNX1` + Arrow Flight exchange + Iceberg v2 I/O + S3 GC executor, multi-protocol ACR wire server (ALNR, HTTP/Arrow, PG v3), Wave 6C standalone PostgreSQL v3.0 wire protocol codec & loopback ACR TCP server (`pgwire_codec.aln`, `pgwire_server.aln`), AlienDB zero-ETL snapshot/CDC bridge + durable HTAP CDC actor, and Alien-ML `f32` chunk sharing / filtered `ANN_TOPK`. |
| **Multimodal & Native GPU OLAP (4)** | `multimodal.aln`, `gpu_kernels.aln`, `gpu_exec.aln`, `gpu_multi.aln` | Pure (`multimodal`, `gpu_kernels`); `!io !fs !exec !try` (`gpu_exec`, `gpu_multi`) | Unified structured + BM25/HNSW hybrid search + Gorilla TSDB/ASOF (`multimodal.aln`), 9 statically verified Alien-S-GPU `sm_80`/`sm_90` PTX OLAP kernels (`gpu_kernels.aln`), single-GPU A100 executor (`gpu_exec.aln`), and 1..8x A100 multi-GPU billion-row sharded OLAP & exact radix Top-K (`gpu_multi.aln`). |
| **Formal Contracts (1)** | `verify_dw.aln` | Pure (`--caps none`) | Executable contract-verified invariants (`--verify-native`) mirroring the Lean 4 proof suite. |

### Zero-ETL AlienDB & Alien-ML Integration

- **From AlienDB (`exp.db`)**: Use `exp.db.dw_bridge/db-snap->dw-table-fast` (see [`bench/db/bench_htap_dw.aln`](../bench/db/bench_htap_dw.aln)) to adopt immutable AlienDB `ColSegment` buffers straight into a `DwTable` without row-by-row re-parsing, or stream transaction-framed CDC updates (`exp.dw.db_bridge`) into a live concurrent HTAP actor (`htap-actor-start`, `htap-actor-push-cdc`, `htap-actor-query-agg`).
- **Into Alien-ML (`exp.ml`)**: Call `exp.dw.ml_bridge/dw-chunk-share-f32` to share immutable `2,048`-row `f32-vec` chunks directly with pure `exp.ml` code, or `dw-table-export-f32-matrix` to materialize a contiguous `[N, D]` `DwMlTensor` for training, FeatPrep, or filtered vector search (`dw-ann-topk-filtered`).

---

## 4. Formal Verification (Plain English)

Analytical databases fail in subtle, silent ways: an off-by-one zone-map check skips a stripe containing matching rows, a query optimizer pushes a filter past a `LEFT JOIN` and drops NULL-extended rows, an `ASOF JOIN` leaks future feature data into a training label, or a corrupt file header overflows a slice offset. Unit tests only check the few datasets someone thought to construct.

AlienDW backs its query optimizer, pruning rules, and storage invariants with **machine-checked mathematical proofs** that hold for **every possible input**, checked by a small proof kernel with zero skipped steps and zero unproven gaps:

- **53 public (`57` total) machine-checked optimizer & lakehouse safety theorems** in [`bench/verify/dw/DwOptProofs.lean`](../bench/verify/dw/DwOptProofs.lean) (self-contained, `0 sorry`, `0 sorryAx`, zero unproven assumptions):
  - **16 `Int` / `Option Int` zone-map pruning theorems**: proving that skipping a stripe on `<`, `<=`, `=`, `>=`, `>`, `<>`, `BETWEEN`, `IS NULL`, or `IS NOT NULL` can never drop a matching row.
  - **8 3-valued logic (`Option Bool`) & bag relational rewrite theorems**: covering filter splitting/merging, projection pruning, join pushdowns, and an explicit counterexample proving why `LEFT JOIN` right-side pushdown is forbidden.
  - **6 exact & total-order aggregation monoid theorems**: guaranteeing morsel-partitioned aggregations produce the exact same result regardless of partitioning.
  - **3 Bloom semi-join soundness theorems**: proving SBBF pushdown is sound for `INNER`/`SEMI` joins and explicitly forbidden for `LEFT`/`ANTI` joins.
  - **3 `ASOF JOIN` causality & tie-break theorems**: guaranteeing availability filtering runs before nearest-timestamp selection (zero future-data leakage) and tie-breaking is deterministic.
  - **7 subtraction-safe format bounds, layout & conditional MVCC theorems**: ruling out offset/length addition overflow and proving snapshot immutability and monotonic version progression.
  - **10 Wave 5E distributed lakehouse, window & sketch theorems**: mark-and-sweep MVCC vacuum reclamation (`mvcc_vacuum_reclaims_unreferenced`), Raft catalog CAS linearizability & content-addressed immutability, Van Herk sliding-window exactness (`rangeSum_split`, `van_herk_block_decomp_exact`), tolerance-bounded ASOF & signed `i61` bitset probe exactness, scoped S3 lakehouse GC prefix disjointness & live/metadata protection, and HLL register-max monoid laws (`hll_register_max_monoid`).
- **7 native-verified contracts** in [`lib/exp/dw/verify_dw.aln`](../lib/exp/dw/verify_dw.aln) checked directly by `build/alien --verify-native` with zero external tools.

For a plain-English introduction to how Alien's verification works and real bugs it has caught across the codebase, see **[Why Formal Verification (and Why Lean 4)?](verification-and-security.md#why-formal-verification-and-why-lean-4)** and **[Empirical Proof: Real Bugs Caught by Verification](verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**.

---

## 5. Benchmarks

### Head-to-Head OLAP Benchmarks (`N = 1,000,000` Rows, M1b)

Verified head-to-head results on **AMD EPYC Genoa** (`N = 1,000,000` deterministic LCG rows, `seed = 42`, pinned cores `0-7`, p50 latency in ms, bit-exact parity across all engines). AlienDW beats **DuckDB 2.0.1**, **Polars 2.2.0**, **Apache DataFusion 55.0.0**, and **SQLite3** across every query `Q1`-`Q10` at both single-thread (`T=1`) and 8-thread (`T=8`):

![AlienDW vs. DuckDB, Polars, DataFusion & SQLite](assets/bench-dw.svg)

| Workload (`N = 1,000,000` rows, p50 ms) | **AlienDW (`-O2`)** | DuckDB `2.0.1` | Polars `2.2.0` | DataFusion `55.0.0` | SQLite3 |
|---|---:|---:|---:|---:|---:|
| **Q1** (`T=1`): Sorted-range filtered agg | **0.67 ms** | 1.31 ms | 1.54 ms | 3.64 ms | 37.85 ms |
| **Q1** (`T=8`): Sorted-range filtered agg | **0.16 ms** | 1.12 ms | 0.81 ms | 2.42 ms | n/a |
| **Q2** (`T=1` / `T=8`): Low-card `GROUP BY` (`64` groups) | **4.85 / 0.66 ms** | 5.32 / 1.72 ms | 6.67 / 2.17 ms | 4.86 / 2.35 ms | n/a |
| **Q3** (`T=1` / `T=8`): High-card `GROUP BY` + Top-20 (`50k` groups) | **5.00 / 1.61 ms** | 10.76 / 5.10 ms | 23.09 / 8.05 ms | 10.33 / 6.22 ms | n/a |
| **Q4** (`T=1` / `T=8`): Star-schema hash join + filter + `GROUP BY` | **3.23 / 0.65 ms** | 4.56 / 3.03 ms | 10.90 / 4.81 ms | 4.82 / 3.96 ms | n/a |
| **Q5** (`T=1`): Dict string prefix filter + `GROUP BY` | **2.87 ms** | 16.30 ms | 31.06 ms | 9.77 ms | 115.80 ms |
| **Q6** (`T=1`): Point-in-time `ASOF JOIN` -> `[100k, 4]` `f32` features | **17.16 ms** | 187.69 ms | 49.46 ms | n/a | n/a |
| **Q7**: Cold file-to-result `Q1` (`ALNDW1` mmap vs Parquet / `.duckdb`) | **3.55 ms** | 5.38 ms (pq) · 18.75 ms (db) | n/a | 7.47 ms (pq) | n/a |
| **Q9** (`T=1`): Unsorted + nullable multi-key `GROUP BY` | **7.69 ms** | 7.99 ms | 10.32 ms | 9.89 ms | 262.17 ms |
| **Q10** (`T=1`): High-card non-dict string prefix filter + agg | **2.25 ms** | 9.97 ms | 6.14 ms | 2.48 ms | 54.55 ms |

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

1. **50,000-row Zero-ETL handoff**: compares zero-copy `ColSegment` handoff (`exp.db.dw_bridge/db-snap->dw-table-fast`) against row-by-row `exp.dw.db_bridge/dw-db-ingest-snap`.
2. **Concurrent `--acr -O2` HTAP**: runs a live OLTP writer (`2,000` mixed update/insert/delete transactions streaming CDC to an HTAP actor) concurrently with an OLAP reader executing `20` analytical `GROUP BY region SUM(amount)` rollups, asserting bit-exact final checksum parity.

<a id="upcoming-benchmarks-m2--m3-placeholders"></a>
### Landed M2, M3 & Waves 5A-6C Suites (Out-of-Core, Open Formats, Distributed, GPU, Full SQL & PG Wire)

All M2a/M2b, M3, and Waves 5A-6C milestones are now landed on `main` (covered by 20 test suites in [`tests/dw/run_dw_tests.aln`](../tests/dw/run_dw_tests.aln), `M1a-W6C`, and reproducible benchmarks under [`bench/dw/`](../bench/dw/)):

| Milestone / Wave | Benchmark / Engine | Verified Highlights (Pinned Cores `0-7` / A100 GPUs, Bit-Exact Parity) |
|---|---|---|
| **M2a: Out-of-Core Streaming & Durable HTAP** | [`bench/dw/bench_m2a_ooc.aln`](../bench/dw/bench_m2a_ooc.aln) (`fd-pread`, `io_uring`, `fd-flock`) | 20M rows (640 MB on disk): `OOC_Q1_PRUNED` **13.56 / 5.78 ms** (`T=1/8`), `OOC_Q2_FULL` **61.88 / 13.01 ms**, `OOC_Q3_TOPN` **244.39 / 51.49 ms**, `OOC_Q1_URING` (per-page CRC32C) **36.81 ms**; peak RSS **112.1 MB** (`21.7x` lower than rivals); live HTAP freshness **79.4 us** p50. |
| **M2b: Arrow IPC, Parquet, Wire Servers & UDF JIT** | [`bench/dw/bench_m2b.aln`](../bench/dw/bench_m2b.aln) (`codec_arrow`, `codec_parquet`, `server_wire`) | `M2B_ARROW_READ_1M` **1.52 ms** (vs PyArrow `1.75 ms`, Polars `8.73 ms`); `M2B_UDF_JIT_1M` **0.92 ms** (beats Polars native `1.16 ms` & DuckDB native `3.41 ms`); `M2B_ANN_IVF_100K` **0.260 ms** (`3.14x` NumPy BLAS, `11.6x` DuckDB); cross-engine PyArrow/DuckDB/Polars interop PASS. |
| **M3 + Wave 5E: Distributed Raft/S3 & ACR Shuffle** | [`bench/dw/bench_m3_dist.aln`](../bench/dw/bench_m3_dist.aln) (`lakehouse`, `dist_exec`) | 16M rows: `M3_DIST_Q1` **14.78 / 2.03 ms** (`P=1/8`); `M3_DIST_SHUFFLE_TOPN` **40.33 / 17.68-19.92 ms** (`P=1/8`, `-57%` via Wave 5E scatter-add, `2.59x-4.70x` faster than DataFusion/DuckDB); 3-node Raft leader failover, 50-seed `acr_chaos` DST, and 2,400-case hostile wire fuzzer PASS. |
| **Wave 5A: 60M-Row Single-GPU A100 OLAP** | [`bench/dw/bench_w5a_gpu_olap.aln`](../bench/dw/bench_w5a_gpu_olap.aln) (`gpu_kernels`, `gpu_exec`) | Live NVIDIA A100-40GB 60M rows (SF10, pure Alien PTX, zero `nvcc`): Q6 **0.63 ms** (`34x-94x` 8-core CPU rivals), Q1 **2.05 ms** (`40x-63x`), 100K group-by **5.15 ms** (`18x-40x`), semi-join **1.12 ms** (`61x-453x`). |
| **Wave 5B: 22-Query TPC-H, Windows, Sketches & CBO** | [`bench/dw/bench_w5b_tpch22.aln`](../bench/dw/bench_w5b_tpch22.aln) (`exec_window`, Snappy/Zstd/LZMA) | `27/27` clean sweep at `T=8` vs DuckDB `2.0.1`, Polars `2.2.0`, DataFusion `55.0`: 2M windows **27.84-31.56 ms**, 6M HLL **3.02 ms**, **22/22** TPC-H SF1 (`0.63-6.93 ms`), TPC-H SF10 (60M) Q6 **10.12 ms** / Q1 **50.17 ms**. |
| **Wave 5C: Multimodal BM25+HNSW & Gorilla TSDB** | [`bench/dw/bench_w5c_multimodal.aln`](../bench/dw/bench_w5c_multimodal.aln) (`multimodal`) | `3/3` sweep: 10K structured BM25+HNSW hybrid **0.301 ms** (`4.41x` Polars+NumPy, `12.42x` DuckDB), 1M Gorilla TSDB downsample **1.983 ms** (`1.93x-2.04x`), 1M TSDB backward ASOF **2.026 ms** (`1.76x-7.82x`). |
| **Wave 5D: TCP/`ALNX1`, Arrow Flight & Iceberg v2** | [`bench/dw/bench_w5d_net_iceberg.aln`](../bench/dw/bench_w5d_net_iceberg.aln) (`dist_net`, `codec_iceberg`) | 4 live loopback TCP workers 16M Q1 **4.86 ms** (vs Polars `6.96`, DuckDB `8.88`, DataFusion `14.67 ms`), TCP Arrow Flight 2K **0.54 ms**, PyArrow + DuckDB Iceberg v2 interop PASS, scoped S3 orphan GC. |
| **Wave 6A: Full Pure SQL Engine** | `lib/exp/dw/sql_engine.aln`, `sql_engine_util.aln` (`--caps none`) | `WITH` CTEs, `UNION`/`INTERSECT`/`EXCEPT [ALL]`, `SELECT DISTINCT`, `HAVING`, `OVER` windows (`ROW_NUMBER`/`RANK`/`DENSE_RANK`/`SUM`/`AVG`/`LAG`/`LEAD`), `APPROX_COUNT_DISTINCT`/`APPROX_QUANTILE`, `ASOF JOIN`, `IN`/`NOT IN` subqueries, and `EXPLAIN [ANALYZE]`. |
| **Wave 6B: 1B-Row Multi-GPU A100 OLAP** | [`bench/dw/bench_w6b_billion_gpu.aln`](../bench/dw/bench_w6b_billion_gpu.aln) (`gpu_multi`, 9 verified PTX kernels) | Live 1,000,000,000 rows (TPC-H SF167) across 8x / 7x A100-40GB GPUs: Q6 **1.86 ms** (`537B rows/s`), 1B x 50K hash-join **2.63 ms**, Q1 **3.61 ms**, 100K group-by **8.76 ms**, exact 4-pass radix Top-1000 **33.21 ms** (7x A100). |

Reproduce any of the landed M2-Wave 6B benchmarks locally:

```bash
# M2a 20M-row out-of-core & M2b Arrow/Parquet/ANN/UDF benchmarks
build/alien -O2 --lib-dir lib --file bench/dw/bench_m2a_ooc.aln --out-elf /tmp/bench_m2a && taskset -c 0-7 /tmp/bench_m2a --call main
build/alien -O2 --lib-dir lib --file bench/dw/bench_m2b.aln --out-elf /tmp/bench_m2b && taskset -c 0-7 /tmp/bench_m2b --call main

# M3 distributed Raft/S3/shuffle, Wave 5B 22-query TPC-H, Wave 5C multimodal, Wave 5D TCP/Iceberg
build/alien --acr -O2 --lib-dir lib --file bench/dw/bench_m3_dist.aln --out-elf /tmp/bench_m3 && taskset -c 0-7 /tmp/bench_m3 --call main
build/alien -O2 --lib-dir lib --file bench/dw/bench_w5b_tpch22.aln --out-elf /tmp/bench_w5b && taskset -c 0-7 /tmp/bench_w5b --call main
build/alien -O2 --lib-dir lib --file bench/dw/bench_w5c_multimodal.aln --out-elf /tmp/bench_w5c && taskset -c 0-7 /tmp/bench_w5c --call main
build/alien --acr -O2 --lib-dir lib --file bench/dw/bench_w5d_net_iceberg.aln --out-elf /tmp/bench_w5d && taskset -c 0-7 /tmp/bench_w5d --call main

# Wave 5A (60M single-A100) and Wave 6B (1B 8x A100) GPU OLAP (requires NVIDIA GPU + ext/ml/build/alien-ml-rt)
build/alien -O2 --lib-dir lib --file bench/dw/bench_w5a_gpu_olap.aln --out-elf /tmp/bench_w5a && /tmp/bench_w5a --call main
build/alien -O2 --lib-dir lib --file bench/dw/bench_w6b_billion_gpu.aln --out-elf /tmp/bench_w6b && /tmp/bench_w6b --call main
```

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
