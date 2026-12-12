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

One pinned CPU (CPU 96) on an AMD EPYC Genoa host, seven interleaved rounds, medians in milliseconds (GCC 15.2.1, Rust 1.100.1, Go 1.27.3, Python 3.14.10 / NumPy 2.5.5; C ASan+UBSan+LSan clean on all 4 workloads); full raw samples in [`results.json`](results.json).

- **K-means++ fit:**
  - **Alien `-O2`:** 74.43
  - **C `-O3`:** 52.51
  - **Rust `-O`:** 60.25
  - **Go:** 82.33
  - **NumPy:** 309.57
- **KD-tree build:**
  - **Alien `-O2`:** 19.20
  - **C `-O3`:** 14.49
  - **Rust `-O`:** 14.77
  - **Go:** 13.56
- **KD-tree queries (2,000 x 10-NN):**
  - **Alien `-O2`:** 58.04 (#1, 3.23x faster than C)
  - **C `-O3`:** 187.43
  - **Rust `-O`:** 186.32
  - **Go:** 282.89
- **GBDT training:**
  - **Alien `-O2`:** 242.51 (beats C `-O3` and Go)
  - **C `-O3`:** 253.19
  - **Rust `-O`:** 191.64
  - **Go:** 294.12
- **GBDT inference:**
  - **Alien `-O2`:** 30.28
  - **C `-O3`:** 26.06
  - **Rust `-O`:** 19.27
  - **Go:** 30.24
- **Rosenbrock L-BFGS (500 starts):**
  - **Alien `-O2`:** 48.10 (1.30x faster than C `-O3`, 2.20x faster than Go)
  - **C `-O3`:** 62.32
  - **Rust `-O`:** 40.21
  - **Go:** 105.76

### Open Compiler Optimization Opportunities

- **K-means++ & GBDT:** Remaining gaps to C/Rust are in auto-vectorizing strided centroid distance scans and histogram scatter-add inner loops (`trees_kmeans` / `trees_gbdt`).
- **L-BFGS:** `perf` shows `rt_w1x_f64_dot_avx` (30.4%) and `rt_w1x_f64_axpy_avx` (12.5%) call-dispatch overhead on short 100-lane vectors inside `optim_diff`; inlining small-vector SIMD kernels is an open compiler optimization opportunity.

All Alien arms agreed exactly on every output lane. KD-tree IDs/distances and the GBDT losses/predictions matched C, Rust, and Go exactly. K-means labels matched exactly across all arms; max abs diffs were `1.76e-8` (C/Rust/Go) and `2.82e-8` (NumPy) for K-means inertia and `3.75e-13` for L-BFGS across languages.

### What the profiles showed

The initial optimization profiles, collected before rebasing to the compiler used in the table, used hardware cycle samples (`perf record` with `-g`), Alien `--profile`, and `-O2 --emit-air-l`. KD and GBDT samples were sliced by timed region using the monotonic timestamps.

- **K-means++:** centroid accumulation and per-center search accounted for 57% of baseline samples, including input generation. The fit now packs rows directly and uses conservative nearest-center separation bounds in seeding and assignment. It retains the original cancellation and near-tie distance fallbacks. Instrumentation confirmed 20 centroid updates and 21 assignments in the timed fixed-budget arm.
- **KD-tree:** the pivot comparator accounted for 66% of build samples. Query traversal and bounded distance accounted for 95% of query samples. Two-sided partitioning reduces swaps, and packed 12-point buckets, conservative split-plane and leaf-box bounds, and straight-line short distance kernels reduce query work. Original IDs still break ties, and radius checks still use a separate normalized path at tiny radii.
- **GBDT:** histogram filling accounted for 62% of training samples and remains the largest cost. Feature-major bins, packed quantile sorting, sparse scans, and smaller-child regression histograms reduce work; the larger child's histogram is accepted only when the gain margin exceeds a conservative roundoff bound. Uncertain splits and binary Hessians use the original row-ordered reductions. In inference, integer split links remove float-to-index conversions, and tree-major batches reuse one prediction buffer. GBDT remains behind the native baselines; fit plus inference GC collections fell from 86 to 28, not zero.
- **L-BFGS:** boxed scalar helpers were visible in the baseline gradient, validation, and convergence scans. The new version uses native trial finiteness checks with an overflow fallback, stops scanning convergence at the first failing lane, and avoids the two-loop history and coefficient workspace copies. The Rosenbrock callback also uses local scalar arithmetic. Remaining samples concentrate in that callback and the native dot/AXPY kernels.

The [tree package suite](../../tests/trees_test.aln) gates tied histogram gains, early versus fixed-budget fits, KD bucket ties and tiny radii, and overflow in L-BFGS finiteness checks. These checks run with `--strict-types --caps none` on x86-64 and AArch64.
