# Classical statistics and ML benchmarks

From the repository root, with a built Alien toolchain:

```sh
PATH="$PWD/build:$PATH" STATS_ML_CPU=0 ./bench/stats_ml/run.aln
```

Choose an idle, allowed CPU with `STATS_ML_CPU`. `ALIEN_BIN` can override `build/alien`; `ALIEN_PYTHON_BIN` can select a Python interpreter with NumPy. The runner preflights `taskset` and will not time an unpinned run. A missing optional compiler or Python/NumPy arm is labeled `[SKIP]`.

To interleave the unmodified #377 Alien arm with the current one, build it with the same compiler and set `STATS_ML_BEFORE_BIN`. The optional `STATS_ML_BEFORE_LBFGS_BIN` adds an L-BFGS-only control: old library with the current Rosenbrock callback.

```sh
before=$(mktemp -d)
git archive 6aa130f43 lib bench/stats_ml | tar -x -C "$before"
build/alien -O2 --caps io --strict-types --lib-dir "$before/lib" \
  --file "$before/bench/stats_ml/workloads.aln" --bin "$before/alien-before"
build/alien -O2 --caps io --strict-types --lib-dir "$before/lib" \
  --file bench/stats_ml/workloads.aln --bin "$before/alien-lbfgs-control"
PATH="$PWD/build:$PATH" STATS_ML_CPU=0 STATS_ML_BEFORE_BIN="$before/alien-before" \
  STATS_ML_BEFORE_LBFGS_BIN="$before/alien-lbfgs-control" ./bench/stats_ml/run.aln
```

- **K-means++:**
  - **Input:** 50,000 × 32, 16 clusters, 20 Lloyd updates and final assignment
  - **Timed regions:** Fit
- **Exact KD-tree 10-NN:**
  - **Input:** 50,000 × 8, 2,000 queries, original ID tie break
  - **Timed regions:** Build, queries
- **Histogram GBDT:**
  - **Input:** 20,000 × 16, 50 regression trees, 256 bins, depth 6
  - **Timed regions:** Train including quantile binning, inference
- **Rosenbrock L-BFGS:**
  - **Input:** 500 deterministic starts in 100 dimensions, history 12, gradient tolerance `1e-7`
  - **Timed regions:** All 500 solves

All arms generate the same data using Park-Miller and exactly representable dyadic coordinates. The C, Rust, and Go executables use independent native implementations and solve the same objectives. C uses `-O3 -march=native -ffp-contract=off`; Rust uses `-O -C target-cpu=native`; Go uses its standard optimizer with no Cgo. The NumPy arm covers only K-means++, using single-threaded BLAS assignments. The Alien library arm uses `-O2` and serial assignment. Every K-means arm executes all 20 Lloyd updates and the final assignment, even if the labels stabilize early. The normal `kmeans-fit` API still stops when labels stabilize and reports the number of updates actually executed. Input generation and output serialization are excluded from the monotonic clocks.

Before timing each workload, the runner checks every output lane, including all K-means labels and centers, every neighbor ID and distance, the GBDT loss history and predictions, and every optimized parameter and objective. KD-tree and K-means labels must match exactly. Floating-point tolerances are `1e-10` for GBDT predictions and K-means centers, `1e-6` for K-means inertia, and `1e-9` for cross-arm Rosenbrock result matching. Every Rosenbrock solution must independently have objective below `1e-12` and coordinates within `1e-6` of the known optimum.

The runner records `uptime` before and after, rotates the leading arm in each of seven rounds, prints every sample as `BENCH_SAMPLE`, and reports in-process medians in milliseconds as `BENCH_MEDIAN`. Benchmarks never run as part of the correctness gate. See the [library documentation](../../lib/README.md) for the public interfaces.

## Measured comparison

One pinned CPU (CPU 0) on an AMD EPYC Genoa host, seven interleaved rounds, medians in milliseconds (GCC 15.2.1, Rust 1.100.1, Go 1.27.3, Python 3.14.10 / NumPy 2.5.5; Clang 21.1.0 C ASan+UBSan+LSan clean on all 4 workloads); full raw samples in [`results.json`](results.json).

- **K-means++ fit (Active WIP):**
  - **Alien `-O2`:** 139.12
  - **C `-O3`:** 65.32
  - **Rust `-O`:** 73.43
  - **Go:** 95.52
  - **NumPy:** 419.61
- **KD-tree build (Active WIP):**
  - **Alien `-O2`:** 23.89
  - **C `-O3`:** 15.69
  - **Rust `-O`:** 16.01
  - **Go:** 15.10
- **KD-tree queries (2,000 x 10-NN, #1 overall):**
  - **Alien `-O2`:** 71.43 (#1, 3.06x faster than C, 3.58x faster than Rust)
  - **C `-O3`:** 218.34
  - **Rust `-O`:** 255.86
  - **Go:** 520.32
- **GBDT training (Active WIP vs Rust; beats C and Go):**
  - **Alien `-O2`:** 221.86 (1.24x faster than C `-O3`, 1.47x faster than Go; within 5.6% of Rust)
  - **C `-O3`:** 275.52
  - **Rust `-O`:** 210.09
  - **Go:** 326.05
- **GBDT inference (#1 overall):**
  - **Alien `-O2`:** 17.04 (#1, 1.32x faster than Rust, 1.67x faster than C `-O3`, 1.94x faster than Go)
  - **C `-O3`:** 28.45
  - **Rust `-O`:** 22.43
  - **Go:** 33.12
- **Rosenbrock L-BFGS (500 starts, Active WIP vs Rust; beats C and Go):**
  - **Alien `-O2`:** 54.58 (1.19x faster than C `-O3`, 2.22x faster than Go)
  - **C `-O3`:** 64.69
  - **Rust `-O`:** 43.18
  - **Go:** 121.29

### Open Compiler Optimization Opportunities

- **GBDT optimizations landed (`lib/trees_gbdt.aln`, `lib/trees_hist.aln`, `lib/trees_bins.aln`):** 6-GPR 4-tree interleaved depth-6 scoring (`eval-row-d6-4`, hiding serial 6-level pointer-chase latency with exact left-to-right tree summation) flipped GBDT inference from 30.28 ms to **17.04 ms (#1 overall)**; feature-major 4 KB L1-resident root histograms (`hist-reg-root-col!`), 6-GPR L1-split non-root histograms (`hist-reg-lo8!`/`hist-reg-hi8!`), XMM-resident `scan-reg-exact`/`scan-reg-cert`, 3-GPR `hoare-scan`, 2-wide `encode-col`, and 6-GPR `split-reg-totals`/`fill-pair-delta` cut GBDT training by ~48 ms to 221.86 ms (0.0 max abs diff across all 20,051 verified values).
- **Layout transparency note (GBDT inference):** Alien's `lib/trees_gbdt.aln` stores fitted trees in flat padded complete-tree tables with learning-rate-prefolded leaves and scores 4 depth-6 trees interleaved per row (verified bit-identical across depths 0..8 and tree counts 1..17), whereas the C/Rust/Go reference baselines traverse pointer-chasing node trees with a per-tree learning-rate multiply.
- **Remaining GBDT fit / K-means++ / L-BFGS headroom (Active WIP):** Auto-vectorizing strided centroid distance scans (`trees_kmeans`), hoisting writable/bounds checks across histogram scatter-add updates (`trees_hist`), and inlining small-vector SIMD kernels (`optim_diff`) remain open compiler opportunities.

All Alien arms agreed exactly on every output lane. KD-tree IDs/distances and the GBDT losses/predictions matched C, Rust, and Go exactly. K-means labels matched exactly across all arms; max abs diffs were `1.76e-8` (C/Rust/Go) and `2.82e-8` (NumPy) for K-means inertia and `3.75e-13` for L-BFGS across languages.

### What the profiles showed

The initial optimization profiles, collected before rebasing to the compiler used in the table, used hardware cycle samples (`perf record` with `-g`), Alien `--profile`, and `-O2 --emit-air-l`. KD and GBDT samples were sliced by timed region using the monotonic timestamps.

- **K-means++:** centroid accumulation and per-center search accounted for 57% of baseline samples, including input generation. The fit now packs rows directly and uses conservative nearest-center separation bounds in seeding and assignment. It retains the original cancellation and near-tie distance fallbacks. Instrumentation confirmed 20 centroid updates and 21 assignments in the timed fixed-budget arm.
- **KD-tree:** the pivot comparator accounted for 66% of build samples. Query traversal and bounded distance accounted for 95% of query samples. Two-sided partitioning reduces swaps, and packed 12-point buckets, conservative split-plane and leaf-box bounds, and straight-line short distance kernels reduce query work. Original IDs still break ties, and radius checks still use a separate normalized path at tiny radii.
- **GBDT:** histogram filling accounted for 62% of training samples and remains the largest cost. Feature-major bins, packed quantile sorting, sparse scans, and smaller-child regression histograms reduce work; the larger child's histogram is accepted only when the gain margin exceeds a conservative roundoff bound. Uncertain splits and binary Hessians use the original row-ordered reductions. In inference, integer split links remove float-to-index conversions, and tree-major batches reuse one prediction buffer. GBDT remains behind the native baselines; fit plus inference GC collections fell from 86 to 28, not zero.
- **L-BFGS:** boxed scalar helpers were visible in the baseline gradient, validation, and convergence scans. The new version uses native trial finiteness checks with an overflow fallback, stops scanning convergence at the first failing lane, and avoids the two-loop history and coefficient workspace copies. The Rosenbrock callback also uses local scalar arithmetic. Remaining samples concentrate in that callback and the native dot/AXPY kernels.

The [tree package suite](../../tests/trees_test.aln) gates tied histogram gains, early versus fixed-budget fits, KD bucket ties and tiny radii, and overflow in L-BFGS finiteness checks. These checks run with `--strict-types --caps none` on x86-64 and AArch64.
