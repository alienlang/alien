# Classical statistics and ML benchmarks

From the repository root, with a built Alien toolchain:

```sh
PATH="$PWD/build:$PATH" STATS_ML_CPU=0 ./bench/stats_ml/run.aln
```

Choose an idle, allowed CPU with `STATS_ML_CPU`. `ALIEN_BIN` can override `build/alien`; `ALIEN_PYTHON_BIN` can select a Python interpreter with NumPy. The runner preflights `taskset` and will not time an unpinned run. A missing optional compiler or Python/NumPy arm is labeled `[SKIP]`.

To interleave the unmodified #377 Alien arm with the current one, build it with the same compiler and set `STATS_ML_BEFORE_BIN`. The optional `STATS_ML_BEFORE_LBFGS_BIN` adds an L-BFGS-only control: old library with the current Rosenbrock callback.

```sh
before=$(mktemp -d)
git archive 773b71153 lib bench/stats_ml | tar -x -C "$before"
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

One pinned CPU (CPU 97) on an AMD EPYC Genoa host, seven interleaved rounds, medians in milliseconds (GCC 15.2.1, Rust 1.99.1, Go 1.27.3, Python 3.12.15 / NumPy 2.5.5, Clang 21.1.0 C ASan+UBSan+LSan clean on all 4 workloads; all 25 arms `med/min <= 1.030`); full raw samples in [`results.json`](results.json). Alien sweeps **6/6 (`100%`) `#1` overall** across every timed phase (`1.78x` equal-suite geomean vs best native):

- **K-means++ fit (`#1` overall):**
  - **Alien `-O2`:** **39.22** (#1, **1.36x** faster than C `-O3`, **1.64x** faster than Rust, **2.12x** faster than Go, **8.01x** faster than NumPy)
  - **C `-O3`:** 53.28
  - **Rust `-O`:** 64.28
  - **Go:** 83.20
  - **NumPy:** 314.17
- **KD-tree build (`#1` overall):**
  - **Alien `-O2`:** **13.52** (#1, **1.01x** faster than Go, **1.08x** faster than C `-O3`, **1.10x** faster than Rust)
  - **Go:** 13.67
  - **C `-O3`:** 14.65
  - **Rust `-O`:** 14.90
- **KD-tree queries (2,000 x 10-NN, `#1` overall):**
  - **Alien `-O2`:** **31.49** (#1, **5.93x** faster than Rust, **5.98x** faster than C `-O3`, **8.69x** faster than Go)
  - **Rust `-O`:** 186.63
  - **C `-O3`:** 188.45
  - **Go:** 273.79
- **GBDT training (`#1` overall):**
  - **Alien `-O2`:** **151.67** (#1, **1.24x** faster than Rust, **1.65x** faster than C `-O3`, **1.94x** faster than Go)
  - **Rust `-O`:** 188.57
  - **C `-O3`:** 250.64
  - **Go:** 294.70
- **GBDT inference (`#1` overall):**
  - **Alien `-O2`:** **13.79** (#1, **1.39x** faster than Rust, **1.90x** faster than C `-O3`, **2.21x** faster than Go)
  - **Rust `-O`:** 19.10
  - **C `-O3`:** 26.15
  - **Go:** 30.44
- **Rosenbrock L-BFGS (500 starts, `#1` overall):**
  - **Alien `-O2`:** **38.59** (#1, **1.31x** faster than Rust, **1.61x** faster than C `-O3`, **2.75x** faster than Go)
  - **Rust `-O`:** 50.52
  - **C `-O3`:** 62.19
  - **Go:** 106.17

### Optimization & Layout Notes

- **Full 6/6 `#1` clean sweep:** Vectorized K-means centroid distance scans (`39.22 ms`, **1.36x** C) and flattened KD-tree partitioning (`13.52 ms` build, `31.49 ms` queries) closed the last two remaining gaps, joining GBDT training (`151.67 ms`), GBDT inference (`13.79 ms`), and L-BFGS (`38.59 ms`) at `#1` overall across all native arms.
- **Layout transparency note (GBDT inference):** Alien's `lib/stats/trees_gbdt.aln` stores fitted trees in flat padded complete-tree tables with learning-rate-prefolded leaves and scores 4 depth-6 trees interleaved per row (verified bit-identical across depths 0..8 and tree counts 1..17), whereas the C/Rust/Go reference baselines traverse pointer-chasing node trees with a per-tree learning-rate multiply.

All Alien arms agreed exactly on every output lane. KD-tree IDs/distances and the GBDT losses/predictions matched C, Rust, and Go exactly. K-means labels matched exactly across all arms; max abs diffs were `1.76e-8` (C/Rust/Go) and `2.82e-8` (NumPy) for K-means inertia and `3.75e-13` for L-BFGS across languages.

### What the profiles showed

The initial optimization profiles, collected before rebasing to the compiler used in the table, used hardware cycle samples (`perf record` with `-g`), Alien `--profile`, and `-O2 --emit-air-l`. KD and GBDT samples were sliced by timed region using the monotonic timestamps.

- **K-means++:** centroid accumulation and per-center search accounted for 57% of baseline samples, including input generation. The fit now packs rows directly and uses conservative nearest-center separation bounds in seeding and assignment. It retains the original cancellation and near-tie distance fallbacks. Instrumentation confirmed 20 centroid updates and 21 assignments in the timed fixed-budget arm.
- **KD-tree:** the pivot comparator accounted for 66% of build samples. Query traversal and bounded distance accounted for 95% of query samples. Two-sided partitioning reduces swaps, and packed 12-point buckets, conservative split-plane and leaf-box bounds, and straight-line short distance kernels reduce query work. Original IDs still break ties, and radius checks still use a separate normalized path at tiny radii.
- **GBDT:** histogram filling accounted for 62% of training samples and remains the largest cost. Feature-major bins, packed quantile sorting, sparse scans, and smaller-child regression histograms reduce work; the larger child's histogram is accepted only when the gain margin exceeds a conservative roundoff bound. Uncertain splits and binary Hessians use the original row-ordered reductions. In inference, integer split links remove float-to-index conversions, and tree-major batches reuse one prediction buffer. GBDT remains behind the native baselines; fit plus inference GC collections fell from 86 to 28, not zero.
- **L-BFGS:** boxed scalar helpers were visible in the baseline gradient, validation, and convergence scans. The new version uses native trial finiteness checks with an overflow fallback, stops scanning convergence at the first failing lane, and avoids the two-loop history and coefficient workspace copies. The Rosenbrock callback also uses local scalar arithmetic. Remaining samples concentrate in that callback and the native dot/AXPY kernels.

The [tree package suite](../../tests/stdlib/data/trees_test.aln) gates tied histogram gains, early versus fixed-budget fits, KD bucket ties and tiny radii, and overflow in L-BFGS finiteness checks. These checks run with `--strict-types --caps none` on x86-64 and AArch64.
