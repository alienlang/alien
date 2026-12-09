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

One pinned CPU on an AMD EPYC Genoa host, seven interleaved rounds, medians in milliseconds. All Alien arms used the same compiler, built from `db9037444`. The selected CPU was 89.4% idle before the run; host load averages were `26.43, 28.71, 31.30` before and `27.14, 28.47, 31.08` after on 192 CPUs. Small differences between languages are not conclusive.

- **K-means++ fit:**
  - **Alien before:** 187.88
  - **Alien after:** 125.18
  - **Speedup:** 1.50×
  - **C `-O3`:** 36.37
  - **Rust `-O`:** 43.43
  - **Go:** 64.23
  - **NumPy:** 185.17
- **KD-tree build:**
  - **Alien before:** 35.62
  - **Alien after:** 24.51
  - **Speedup:** 1.45×
  - **C `-O3`:** 14.65
  - **Rust `-O`:** 13.53
  - **Go:** 12.36
  - **NumPy:** n/a
- **KD-tree queries:**
  - **Alien before:** 475.83
  - **Alien after:** 109.74
  - **Speedup:** 4.34×
  - **C `-O3`:** 174.17
  - **Rust `-O`:** 175.68
  - **Go:** 256.09
  - **NumPy:** n/a
- **GBDT training:**
  - **Alien before:** 1,512.24
  - **Alien after:** 520.60
  - **Speedup:** 2.90×
  - **C `-O3`:** 219.80
  - **Rust `-O`:** 143.69
  - **Go:** 250.70
  - **NumPy:** n/a
- **GBDT inference:**
  - **Alien before:** 152.53
  - **Alien after:** 40.65
  - **Speedup:** 3.75×
  - **C `-O3`:** 26.96
  - **Rust `-O`:** 14.52
  - **Go:** 30.96
  - **NumPy:** n/a
- **Rosenbrock L-BFGS:**
  - **Alien before:** 186.57
  - **Alien after:** 64.44
  - **Speedup:** 2.90×
  - **C `-O3`:** 35.73
  - **Rust `-O`:** 40.90
  - **Go:** 89.54
  - **NumPy:** n/a

The equal-work K-means arm beats NumPy, but still trails C, Rust, and Go. KD queries beat all three native baselines; construction still trails them. GBDT remains behind the native baselines in both regions.

**L-BFGS attribution:** on the old solver, changing only the callback took the 500-start workload from 186.57 to 112.76 ms (1.65×). Holding that new callback fixed, the library changes took it from 112.76 to 64.44 ms (1.75×). The table's 2.90× includes both changes.

All Alien arms agreed exactly on every output lane. KD-tree IDs/distances and the GBDT losses/predictions also matched C, Rust, and Go exactly. K-means labels matched exactly across all arms; the largest absolute differences were `2.82e-8` for K-means inertia and `3.82e-13` for L-BFGS across languages.

### What the profiles showed

The initial optimization profiles, collected before rebasing to the compiler used in the table, used hardware cycle samples (`perf record` with `-g`), Alien `--profile`, and `-O2 --emit-air-l`. KD and GBDT samples were sliced by timed region using the monotonic timestamps.

- **K-means++:** centroid accumulation and per-center search accounted for 57% of baseline samples, including input generation. The fit now packs rows directly and uses conservative nearest-center separation bounds in seeding and assignment. It retains the original cancellation and near-tie distance fallbacks. Instrumentation confirmed 20 centroid updates and 21 assignments in the timed fixed-budget arm.
- **KD-tree:** the pivot comparator accounted for 66% of build samples. Query traversal and bounded distance accounted for 95% of query samples. Two-sided partitioning reduces swaps, and packed 12-point buckets, conservative split-plane and leaf-box bounds, and straight-line short distance kernels reduce query work. Original IDs still break ties, and radius checks still use a separate normalized path at tiny radii.
- **GBDT:** histogram filling accounted for 62% of training samples and remains the largest cost. Feature-major bins, packed quantile sorting, sparse scans, and smaller-child regression histograms reduce work; the larger child's histogram is accepted only when the gain margin exceeds a conservative roundoff bound. Uncertain splits and binary Hessians use the original row-ordered reductions. In inference, integer split links remove float-to-index conversions, and tree-major batches reuse one prediction buffer. GBDT remains behind the native baselines; fit plus inference GC collections fell from 86 to 28, not zero.
- **L-BFGS:** boxed scalar helpers were visible in the baseline gradient, validation, and convergence scans. The new version uses native trial finiteness checks with an overflow fallback, stops scanning convergence at the first failing lane, and avoids the two-loop history and coefficient workspace copies. The Rosenbrock callback also uses local scalar arithmetic. Remaining samples concentrate in that callback and the native dot/AXPY kernels.

The [tree package suite](../../tests/trees_test.aln) gates tied histogram gains, early versus fixed-budget fits, KD bucket ties and tiny radii, and overflow in L-BFGS finiteness checks. These checks run with `--strict-types --caps none` on x86-64 and AArch64.
