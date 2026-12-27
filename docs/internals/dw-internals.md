# AlienDW Technical Internals, Formal Verification & Full Benchmarks (`dw`)

> **Looking for the developer quickstart, AlienQL examples, and module overview?** Start with the **[AlienDW User Guide](../dw.md)** (and **[AlienDB User Guide](../db.md)**).

This technical appendix holds the formal Lean 4 proof breakdown (`150` public / `159` total theorems, `0 sorry`) and the complete per-query TPC-H SF1, ClickBench 1M, `io_uring` Parquet pushdown, streaming disk-spill, and 8x A100 GPU benchmark matrices extracted verbatim from [`docs/dw.md`](../dw.md).

---

## 4. Formal Verification (Plain English)

Analytical databases fail in subtle, silent ways: an off-by-one zone-map check skips matching rows, an optimizer pushes a filter past a `LEFT JOIN` and drops NULL-extended rows, an `ASOF JOIN` leaks future features into a training label, or a corrupt header overflows a slice offset.

Unit tests only check the few datasets someone thought to construct.

AlienDW backs its query optimizer, pruning rules, and storage invariants with **machine-checked mathematical proofs** over formal models of the optimizer and storage invariants (within each theorem's stated model and assumptions), checked by Lean's proof kernel with `0 sorry` (zero skipped proof steps inside Lean):

- **Pruning proofs over shipped code** in [`bench/verify/dw/DwZonePruneProofs.lean`](../../bench/verify/dw/DwZonePruneProofs.lean), extracted from `lib/dw/column.aln`: a stripe that an integer or string zone prunes holds no matching row, for every operator and for NULL, when the literal has the kind of its column. The step that ensures this, `zone-literal` in `lib/dw/exec_scan.aln`, is not extracted. For float zones only the choice of bounds and the final decision are proved, given a total order of doubles, and dropping a check that every row passes is proved for integers only. `make verify-dw` also plants 40 faults in the shipped code and requires the proofs to reject each one. Double arithmetic and the code that builds zone maps are not extracted. The [boundary test](../../tests/dw/dw_zone_prune_boundary_test.aln) checks those against the rows. The [wide-domain test](../../tests/dw/dw_wide_domain_test.aln) checks that the dense group-by, distinct and join paths refuse a key range that only looks small because its width overflowed, and runs the fixed queries at each edge of a zone. Some code reads zone bounds or tests a key span itself; the proof file lists it.
- **Machine-checked model theorems** in [`bench/verify/dw/DwOptProofs.lean`](../../bench/verify/dw/DwOptProofs.lean) (Lean 4.36.0, 0 `sorryAx`; see the [proof inventory](../verification-and-security.md#complete-lean-4-verification-inventory) for counts):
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
- **1,000-query 4-oracle differential fuzzer** ([`bench/dw/fuzz_w8d_aql_4oracle.aln`](../../bench/dw/fuzz_w8d_aql_4oracle.aln) + [`bench/dw/fuzz_w8d_4oracle.py`](../../bench/dw/fuzz_w8d_4oracle.py)):
  - Verified **1,000 / 1,000** bit-exact parity across `ref_eval == aql_exec_vec == aql_exec_par (T=4) == DuckDB 1.4.5(sql_render(plan))` over randomized CTEs, windows, joins, set ops, and 3VL NULLs.
- **7 native-verified contracts** in [`lib/dw/verify_dw.aln`](../../lib/dw/verify_dw.aln) checked directly by `build/alien --verify-native` with zero external tools.

Further reading on Alien verification:

- **[Why Formal Verification (and Why Lean 4)?](../verification-and-security.md#why-formal-verification-and-why-lean-4)**: plain-English introduction.
- **[Empirical Proof: Real Bugs Caught by Verification](../verification-and-security.md#empirical-proof-real-bugs-caught-by-verification)**: real bugs caught across the codebase.

---

## 5. Benchmarks

### Head-to-Head OLAP Benchmarks (`N = 1,000,000` Rows)

Verified head-to-head results on **AMD EPYC Genoa** (`N = 1,000,000` deterministic LCG rows, `seed = 42`, pinned quiet cores, interleaved p50 latency in ms, exact discrete & `<1e-9` relative float checksum parity across all compared engines; synced directly with [`bench/dw/results.json`](../../bench/dw/results.json)):

- Leads **DuckDB 2.0.1**, **Polars 2.2.0**, **Apache DataFusion 55.0.0**, and **SQLite 3.53.1** across all **13/13** Core 1M OLAP configurations (`Q1`-`Q4` at `T=1` & `T=8`; `Q5`, `Q6`, `Q7`, `Q9`, `Q10` at `T=1`):
  - `Q1` filtered scan (`T=8`): **0.35 ms** vs DuckDB `1.39 ms` (**3.97x** faster)
  - `Q2` low-card group-by (`T=8`): **0.94 ms** vs DuckDB `2.93 ms` (**3.12x** faster) and Polars `3.39 ms` (**3.61x** faster)
  - `Q3` Top-20 (`T=1` / `T=8`): **2.17 / 1.85 ms** vs best rival `14.16 / 8.91 ms` (**6.53x / 4.82x** faster)
  - `Q4` star join (`T=1` / `T=8`): **1.93 / 0.65 ms** vs DuckDB `6.60 / 4.34 ms` (**3.42x / 6.68x** faster)
  - `Q5` dict string prefix (`T=1`): **3.45 ms** vs DataFusion `12.86 ms` (**3.73x** faster) and DuckDB `17.87 ms` (**5.18x** faster)
  - `Q6` `ASOF JOIN` (`T=1`): **11.31 ms** vs Polars `106.88 ms` (**9.45x** faster) and DuckDB `243.09 ms` (**21.49x** faster)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/dw-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/dw-1-light.svg"><img src="../assets/bench/db/dw-1-light.svg" alt="AlienDW Q1: Filtered Scan and Agg (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/dw-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/dw-2-light.svg"><img src="../assets/bench/db/dw-2-light.svg" alt="AlienDW Q3: Top-20 Group-By (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/dw-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/dw-3-light.svg"><img src="../assets/bench/db/dw-3-light.svg" alt="AlienDW Q4: Star Hash Join (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../assets/bench/db/dw-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../assets/bench/db/dw-4-light.svg"><img src="../assets/bench/db/dw-4-light.svg" alt="AlienDW Q5: String Filter and Group (ms)" width="390"></picture>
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

[`bench/db/bench_htap_dw.aln`](../../bench/db/bench_htap_dw.aln) measures two live workloads with bit-exact checksum verification between AlienDB and AlienDW:

1. **50,000-row Zero-ETL handoff**: compares zero-copy `ColSegment` handoff (`db.dw_bridge/db-snap->dw-table-fast`) against row-by-row `dw.db_bridge/dw-db-ingest-snap`.
2. **Concurrent `--acr -O2` HTAP**: runs a live OLTP writer (`2,000` mixed update/insert/delete transactions streaming CDC to an HTAP actor) concurrently with an OLAP reader executing `20` analytical `GROUP BY region SUM(amount)` rollups, asserting bit-exact final checksum parity.

The pinned [Parquet sweep](../../bench/dw/results.json) wins **5/5 `#1`** against DuckDB 2.0.1, Polars 2.2.0,
DataFusion 55.0.0, and `chdb` 4.5.1 using direct-on-page raw streaming (zero extra `bytes-to-vec` copies on
unfiltered Q1 `sp <= 8` and Q6 `disc`/`qty`/`ep` pages), bounded `w`-RG waves for Q1 (resetting each
worker's scratch nursery per RG), and data-only half-RG Q6 page partitioning batched across `<= w` workers
with O(1) bounded accumulator storage (`<= 384 KiB/worker`, separate from per-page inflation buffers).
All five queries are live-verified bit-exact between AlienDW `T=1` and `T=8` (with identical internal
`rgs`/`cols`/`bytes` scan statistics) and match external engines on exact discrete values and `<1e-12`
relative finite float sums.

### Scale-Out, AlienQL, Direct-on-Parquet `io_uring`, Streaming Spill & 8x A100 GPU Benchmarks

The four primary 53-query CPU suites (Core 1M `13/13`, TPC-H SF1 Dynamic AQL `22/22`, ClickBench 1M `13/13`,
and Direct-on-Disk Parquet Lake 6M `5/5`) are measured interleaved on pinned quiet Genoa cores against one
unified latest rival baseline (**DuckDB `2.0.1`**, **Polars `2.2.0`**, **Apache DataFusion `55.0.0`**,
**PyArrow `26.0.1`**, **ClickHouse `chdb` `4.5.1`**, and **SQLite `3.53.1`**); additional spill, multimodal,
distributed, and 8x A100 GPU suites below retain their checked-in harness baselines:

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
  - **DuckDB 2.0.1 / DataFusion 55.0.0:** `815.7 ms` / `1,201.8 ms` total (full per-query rival timings in [`bench/dw/results.json`](../../bench/dw/results.json))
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
  - **ClickBench latencies (`0.003-1.087 ms`, `4.66 ms` total vs DuckDB 2.0.1 `54.26 ms` / `chdb` 4.5.1
    `59.20 ms` / Polars 2.2.0 `60.88 ms` / DataFusion 55.0.0 `62.01 ms`):** `CB_Q0` **0.003 ms** (`7.00x`),
    `CB_Q1` **0.389 ms** (`2.15x`), `CB_Q2` **0.177 ms** (`1.31x`), `CB_Q3` **0.174 ms** (`2.13x`), `CB_Q4`
    **0.518 ms** (`12.25x`), `CB_Q5` **0.350 ms** (`11.01x`), `CB_Q6` **0.008 ms** (`22.62x`), `CB_Q7`
    **0.424 ms** (`3.17x`), `CB_Q8` **0.481 ms** (`4.09x`), `CB_Q11` **0.403 ms** (`14.25x`), `CB_Q16`
    **1.087 ms** (`7.94x`), `CB_Q20` **0.287 ms** (`18.23x`), `CB_Q21` **0.358 ms** (`20.18x`)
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

- **Open-format interop ([`bench/dw/test_w7d_open_interop.aln`](../../bench/dw/test_w7d_open_interop.aln)):** AlienDW checks every row it reads from PyArrow-written Parquet and Arrow IPC, and PyArrow reads every column back from the files AlienDW wrote, with **PyArrow 27.0.0**. **DuckDB 2.0.1** and **ClickHouse (`chdb` 4.6.0)** check only a count and a sum over AlienDW-written Parquet, so their side is an aggregate check, while AlienDW reads back every row of the **Apache Iceberg v2** table it wrote, and the test checks the format version and that a snapshot exists. The test skips only when the engines are absent, because an installed engine that does not import is a failure.
- **Standalone AQL CLI / REPL (`tools/dw/alien_dw.aln`)**: Batch (`-e`, `-f`) and interactive stdin REPL supporting schema DDL, inserts, Parquet/Arrow/CSV/Iceberg load/save, parallel AlienQL queries, and parameterized `(render-sql :postgres|:duckdb|:sqlite ...)` export.
- **Zero-Clang AArch64 AOT**: Pure AlienDW (`--target aarch64-linux --strict-types --caps none`) compiles directly to static AArch64 ELF64 binaries and passes all differential regressions under `qemu-aarch64`.

---
