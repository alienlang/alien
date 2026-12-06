# Classical statistics and ML benchmarks

From the repository root, with a built Alien toolchain:

```sh
PATH="$PWD/build:$PATH" STATS_ML_CPU=0 ./bench/stats_ml/run.aln
```

Choose an idle, allowed CPU with `STATS_ML_CPU`. `ALIEN_BIN` can override `build/alien`; `ALIEN_PYTHON_BIN` can select a Python interpreter with NumPy. The runner preflights `taskset` and will not time an unpinned run. A missing optional compiler or Python/NumPy arm is labeled `[SKIP]`.

| Workload | Input | Timed regions |
|---|---|---|
| K-means++ | 50,000 × 32, 16 clusters, 20 Lloyd updates and final assignment | Fit |
| Exact KD-tree 10-NN | 50,000 × 8, 2,000 queries, original ID tie break | Build, queries |
| Histogram GBDT | 20,000 × 16, 50 regression trees, 256 bins, depth 6 | Train including quantile binning, inference |
| Rosenbrock L-BFGS | 500 deterministic starts in 100 dimensions, history 12, gradient tolerance `1e-7` | All 500 solves |

All arms generate the same data using Park-Miller and exactly representable dyadic coordinates. The C, Rust, and Go executables use independent native implementations and solve the same objectives. C uses `-O3 -march=native -ffp-contract=off`; Rust uses `-O -C target-cpu=native`; Go uses its standard optimizer with no Cgo. The NumPy arm covers only K-means++, using single-threaded BLAS assignments. The Alien library arm uses `-O2`, serial assignment, and a fixed 20-update fit for a fair single-CPU comparison; the normal `kmeans-fit` API stops early after assignments stabilize. Input generation and output serialization are excluded from the monotonic clocks.

Before timing each workload, the runner checks every output lane, including all K-means labels and centers, every neighbor ID and distance, the GBDT loss history and predictions, and every optimized parameter and objective. KD-tree and K-means labels must match exactly. Floating-point tolerances are `1e-10` for GBDT predictions and K-means centers, `1e-6` for K-means inertia, and `1e-9` for cross-arm Rosenbrock result matching. Every Rosenbrock solution must independently have objective below `1e-12` and coordinates within `1e-6` of the known optimum.

The runner records `uptime` before and after, rotates the leading arm in each of seven rounds, prints every sample as `BENCH_SAMPLE`, and reports in-process medians in milliseconds as `BENCH_MEDIAN`. Benchmarks never run as part of the correctness gate. See the [library documentation](../../lib/exp/README.md) for the public interfaces.

## Measured comparison

One pinned CPU on an AMD EPYC Genoa host, seven interleaved rounds, medians in milliseconds. Host load averages were `20.73, 24.31, 23.74` before and `18.74, 23.25, 23.40` after on 192 logical CPUs. The selected CPU was 83.5% idle just before the run, so small timing differences should not be interpreted as performance changes.

| Workload | Alien `-O2` | C `-O3` | Rust `-O` | Go | NumPy |
|---|---:|---:|---:|---:|---:|
| K-means++ fit | 262.32 | 36.39 | 43.85 | 63.73 | 185.20 |
| KD-tree build | 41.85 | 14.33 | 13.20 | 12.14 | n/a |
| KD-tree queries | 600.80 | 168.61 | 171.05 | 237.55 | n/a |
| GBDT training | 1823.28 | 217.18 | 141.19 | 246.99 | n/a |
| GBDT inference | 174.02 | 26.64 | 14.43 | 30.78 | n/a |
| Rosenbrock L-BFGS | 183.85 | 35.24 | 40.42 | 88.35 | n/a |

All enabled arms passed verification. KD-tree IDs/distances and the GBDT losses/predictions matched bit-for-bit; maximum absolute differences were `2.82e-8` for K-means inertia and `3.82e-13` for L-BFGS. For this GBDT workload, exploiting unit Hessians and native zero-filled workspaces reduced Alien training time from about 2.67 s to 1.82 s across the two measurements. The baseline run used the earlier compiler build, so that comparison does not isolate either optimization. Alien still trails the native baselines.
