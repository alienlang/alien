# AlienDW (`exp.dw`) -- Complete Roadmap Delivery & Benchmark Report

**Status:** ALL 4 WAVES COMPLETE & LANDED ON `origin/main`  
**Final Commit (Wave 4 / M3):** `4c0b8d550832009152fd4125d484deab45fad545`  
**Rival Engines Compared (pinned cores `0-7`, bit-exact checksum parity):** DuckDB 2.0.1, Polars 2.2.0, Apache DataFusion 55.0.0, PyArrow 26.0.1, NumPy, SQLite 3.36.0  
**Overall Score:** **44 / 44 benchmark cells won (100% undefeated across every wave)**

---

## 1. Landed Milestones on `origin/main`

- **Design:** Milestone: `docs/ALIEN-DW-DESIGN.md` v2.24; Commit SHA: `4b5bd2b1`; Key Capabilities Delivered: Two-tier architecture (`ALNDW1`/`ALNDWC1`/`ALNDVD1`), 3VL/MVCC/ASOF/CDC formal specs, unanimous 3/3 sign-off
- **Wave 1a:** Milestone: **M1a** Pure-Alien Core; Commit SHA: `0eb9905d`; Key Capabilities Delivered: `--caps none --strict-types`, `0 !dyn`, columnar engine, 3VL/joins/ASOF, ALNDW1/C1/D1, SQL/CSV, **43/43 Lean 4 theorems**
- **Wave 1b:** Milestone: **M1b** Packed-Vector Lowering & DSL; Commit SHA: `a178eddf0`; Key Capabilities Delivered: `src/air/xa_air_lower_tvec.aln`, `(deftable)` / `(defquery)` macro DSL, 12/12 Q1--Q10 in-memory sweep
- **Wave 1c:** Milestone: **M1c** AVX2 Codegen, LZ4/CRC32C & Hotfix; Commit SHA: `aefd86fb5` + `b21f18ab3`; Key Capabilities Delivered: AVX2 `vcmppd`/`vpcmpgtd`/`vmovmsk`, vectorized runtime builtins, slicing-by-8 CRC32C, `CODEC-LZ4`, **30/30 undefeated sweep** (Q1--Q10, Q7 cold-file, TPC-H SF1 6M, ClickBench 2M)
- **Wave 2:** Milestone: **M2a** Multi-Writer Storage, Out-of-Core Streaming & Live HTAP; Commit SHA: `7c68b7791`; Key Capabilities Delivered: Crash-safe `ALNDWC1` `LOCK-MODE-M2` (`dw-upgrade-lock-mode!`, linearizable `leases/.gate.flock` online vacuum, `dw-commit-cdc-compact!`), 20M-row out-of-core streaming (`exec_stream.aln`: mmap/pread/`io_uring`), live Zero-ETL AlienDB HTAP CDC actor (`db_cdc_actor.aln`)
- **Wave 3:** Milestone: **M2b** Arrow/Parquet Interop, ACR Wire Server, Hybrid ANN & UDF JIT; Commit SHA: `599eb61c9`; Key Capabilities Delivered: Pure `--caps none` Arrow IPC (`codec_arrow.aln`) & Parquet (`codec_parquet.aln`) with PyArrow/DuckDB/Polars binary interop, hardened ACR multi-protocol server (`server_wire.aln`: ALNR/HTTP/PG v3), Hybrid SIMD Exact + IVF-Flat `ANN_TOPK` (`ml_bridge.aln`), hygienic NULL-safe UDF JIT macro `(defquery-udf-filter-agg)` (`query_dsl.aln`)
- **Wave 4:** Milestone: **M3** Distributed Cloud Lakehouse; Commit SHA: `4c0b8d5508`; Key Capabilities
  Delivered: 3-node `acr_raft` linearizable catalog (`lakehouse.aln`, single-CAS `dw/catalog/index`, leader
  failover), pure-Alien AWS SigV4 S3/HTTP client + embedded SigV4 mock S3 (Howard Hinnant UTC conversion,
  +/-15 min replay window, Content-Length & 206/200 range verification), persistent multi-node ACR worker
  cluster & 2-stage adaptive AVX2 exchange shuffle (`dist_exec.aln`), deterministic `acr_chaos` DST verifier

---

## 2. Undefeated Cross-Wave Benchmark Summary (p50 ms, pinned cores `0-7`, bit-exact parity)

### Wave 1 (M1c) -- 30 / 30 Won
- **In-Memory Q1--Q10 (12/12):** Q1 `0.635 ms` (T=1) / `0.180 ms` (T=8); Q2 `4.71` / `0.674 ms`; zero regressions across Q1--Q10.
- **Q7 Cold-File (2/2):** Q7-Q1 `1.76 ms` (1.50x Polars, 3.07x DuckDB); Q7-Q2 `7.77 ms` T=1 / `3.48 ms` T=8 (1.22x Polars, 1.41x DuckDB).
- **Held-Out 6M TPC-H SF1 + 2M ClickBench (16/16, T=1 / T=8):**
  - TPC-H Q1 `57.15 / 10.34 ms`, Q6 `4.86 / 0.80 ms`, Q3 `23.77 / 4.05 ms`, Q12 `15.38 / 2.15 ms`, Q18 `18.40 / 7.22 ms`
  - ClickBench Q1 `25.12 / 8.23 ms`, Q2 `14.09 / 1.98 ms`, Q3 `7.30 / 3.13 ms`

### Wave 2 (M2a) -- 7 / 7 Won (20M-Row Out-of-Core Streaming + Live HTAP)
- `OOC_Q1` (T=1 / T=8): **13.56 / 5.78 ms** (beats DuckDB 2.0.1, Polars 2.2.0, DataFusion 55.0)
- `OOC_Q2` (T=1 / T=8): **61.88 / 13.01 ms**
- `OOC_Q3` (T=1 / T=8): **244.39 / 51.49 ms**
- `OOC_URING` persistent `io_uring`: **36.81 ms**
- Peak RSS on 20M-row out-of-core workload: **112.1 MB**
- Live Zero-ETL AlienDB HTAP freshness latency: **79.4 us p50**

### Wave 3 (M2b) -- 3 / 3 Won (Arrow/Parquet Interop + UDF JIT + Hybrid ANN)
- `M2B_ARROW_READ_1M`: **1.52 ms** vs PyArrow 26.0 `1.75 ms` (1.15x faster)
- `M2B_UDF_JIT_1M`: **0.92 ms** vs Polars native `1.16 ms` (1.26x), DuckDB native `3.41 ms` (3.71x)
- `M2B_ANN_IVF_100K`: **0.256 ms** vs NumPy `0.816 ms` (3.19x), DuckDB `3.016 ms` (11.78x)
- Cross-engine binary interop PASS with PyArrow 26.0 / DuckDB 2.0.1 / Polars 2.2.0; live ACR TCP wire server `WIRE_E2E_ALL_OK=t`.

### Wave 4 (M3) -- 4 / 4 Won (16M-Row Distributed Scale-Out + Raft/S3/Chaos DST)

- ****`M3_DIST_Q1` (P=1)**:** **AlienDW (ACR)**: **14.78 ms**; Polars 2.2.0: 22.77 ms; DuckDB 2.0.1: 39.51 ms; DataFusion 55.0: 49.35 ms; AlienDW Speedup vs Best Rival: **1.54x** (vs Polars)
- ****`M3_DIST_Q1` (P=8)**:** **AlienDW (ACR)**: **2.03 ms**; Polars 2.2.0: 6.96 ms; DuckDB 2.0.1: 8.88 ms; DataFusion 55.0: 14.67 ms; AlienDW Speedup vs Best Rival: **3.43x** (vs Polars) / **7.27x** P1->P8 scaling
- ****`M3_DIST_SHUFFLE_TOPN` (P=1)**:** **AlienDW (ACR)**: **94.69 ms**; Polars 2.2.0: 482.15 ms; DuckDB 2.0.1: 189.65 ms; DataFusion 55.0: 146.72 ms; AlienDW Speedup vs Best Rival: **1.55x** (vs DataFusion)
- ****`M3_DIST_SHUFFLE_TOPN` (P=8)**:** **AlienDW (ACR)**: **41.04 ms**; Polars 2.2.0: 98.40 ms; DuckDB 2.0.1: 56.15 ms; DataFusion 55.0: 51.56 ms; AlienDW Speedup vs Best Rival: **1.26x** (vs DataFusion)

- **Live 3-Node `acr_raft` + SigV4 S3 Failover E2E:** `RAFT_S3_FAILOVER_OK=t` (`ldr1=0 -> kill -> ldr2=1`, linearizable read `rows=3`), plus SigV4 Hinnant UTC round-trip (`1700000000 -> 20231114T221320Z`), malformed ISO-8601 rejection, and >15 min stale replay 403 rejection verified.
- **Deterministic `acr_chaos` DST:** `CHAOS_DST_50_SEEDS_OK=t` across 50 seeds with 20% drops, 20% duplicates, network partition/heal, negative values, and idempotent retry convergence.

---

## 3. Formal Verification, Adversarial Review & Quality Gates

- **Lean 4.36.0 (`bench/verify/dw/DwOptProofs.lean`):** **43 / 43 theorems verified** (zone-map pruning, predicate pushdown, join rewrites, monoid aggregations, Bloom filters, ASOF causality, bounds/page safety, MVCC + lease vacuum invariants).
- **Cross-Model Adversarial Reviews (independent reviewer + independent reviewer):** Unanimous `APPROVE` on every wave (Design 3/3, M1c 4/4, M2a 2/2, M2b 2/2, M3 2/2).
- **Functional & Stress Test Suite (`tests/dw/run_dw_tests.aln`):** **13 / 13 PASS** across `-O1`, `-O2`, and `GC64K` (`--gc-size 65536`).
- **Compiler & Repo Hygiene:** Phase 0 PASS (`151-mod==all`, `size ratchet OK`), `sync-doc-links --check` PASS (`2329 links, 0 errors, 0 drift`), `alien-fmt --check` PASS, zero `src/` modifications in Waves 2--4, zero em-dashes, clean OSS hygiene.
