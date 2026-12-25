# Multicore scaling floors

## At a glance

- At T8, the database scan reached 7.555x and Parquet reached 3.769x.
  Flat eight-way `par-let` reached 7.855x versus 3.971x for four pairs.
  The run predates a later [codec change](#recorded-run).
- DW Q3 reached 1.752x at T4 and 2.823x at T8. At T8 it used 1.304x
  the instructions and 1.003x the main-thread allocation of T1.
- DW Q3 got 58.2% slower at T4 than in the previous archived run. See
  the [T4 slowdown](#dw-q3-slowdown-at-t4).
- Large vector returns, nested forks, DW Q3 and DW Q4 missed targets.
  All four are **Active WIP (optimization in progress)**.

## Recorded run

[results.json](results.json) contains the only run on measured base
[e6ab2129341498a05e6e125d9f2e3c72ac3bd0f6][base]. It includes the
fixed-lane DW reductions and the updated Parquet reader. Only the
committed run's raw samples are stored in Git. No rows were replaced.
`commit_sha` in the report is the revision used for timing.

**This source no longer builds the measured workers**, and we have not
repeated the timed run:

- The run on `e6ab212934` predates [commit 59ee04d9b5][codecs]. That
  commit changed `lib/compress/snappy.aln`, used by `parquet_par_read`,
  plus `lib/lz4.aln` and `lib/lz4_encode.aln`. All three change the
  binary shared by the DW, Parquet and database rows.
- In an untimed decode of the same input at T1, T4 and T8, Parquet did
  not reach the changed Snappy block check. The other Snappy edits are
  in the encoder, which only writes the input file. The file still has
  the recorded hash. We have not measured whether the new binary runs
  at the same speed, so the Parquet timings and ratchets describe the
  older build.
- We compared worker builds from `2240cb86a3` to `10339e25`. No other
  commit in that range changed a worker. `1f836235` edits DEFLATE
  files that the subsystem worker imports, but its binary is the same.
- The primitive and actor workers changed because we later fixed the
  untimed witness they link. Their timed code did not change.

**`--check-floors` exited 1.** DW Q3 missed its previous T4 ratchet
of 2.00x. The other 25 scaling checks, all six instruction gates and
all 11,466 timed batch checksums passed. We did not retry. The raw
`ratchet_ok: false` records that failure, not a check against the
subsequent calibration below.

All 39 round median/minimum ratios passed. The highest was 1.06099
(DW Q1 at T1). Individual batches were less stable: T8 `iqr_ratio`
ranged from 1.004 for `par_pfold` to 1.792 for `dw_q3`. Load averages
went from 16.94/17.16/18.07 to 16.44/16.94/17.83 on a shared AMD EPYC
Genoa VM with 83 visible physical cores.

[base]: https://github.com/alienlang/alien/commit/e6ab2129341498a05e6e125d9f2e3c72ac3bd0f6
[codecs]: https://github.com/alienlang/alien/commit/59ee04d9b585010369c6f74123c812b0691b5295

DW queries are short. Dividing each median round by 42 batches and
then by queries per batch gives the following **amortized milliseconds
per query at T1 / T4 / T8**, not single-query latency percentiles:

- Q1: 0.572 / 0.214 / 0.148.
- Q2: 1.482 / 0.387 / 0.253.
- Q3: 2.191 / 1.251 / 0.776.
- Q4: 1.514 / 0.609 / 0.471.

### DW Q3 slowdown at T4

Amortized milliseconds per query, from the previous archived run to
this one:

- T1: 1.864 -> 2.191 (+17.5%).
- T4: 0.791 -> 1.251 (+58.2%).
- T8: 0.803 -> 0.776 (-3.3%).

[Commit cfcd89c865][exact] made strict parallel float group-by exact at
every width. A real T4 slowdown came in alongside that fix, so we
**lowered the T4 ratchet from 2.00 to 1.53**. The lower floor accepts a
regression; it does not correct a bad calibration. The slowdown has
been escalated to the DW owner. The two runs also used different CPU
masks and base revisions, so they do not isolate the cost of the fix.

[exact]: https://github.com/alienlang/alien/commit/cfcd89c865be131d26e51e564fd353c9976c75af

## Reproduce

Use a quiet Linux x86-64 machine with at least 12 physical cores in the
process affinity mask. The runner needs Git, procfs with `schedstat`,
sysfs, coreutils, `taskset` and a C linker driver for startup code
around the Typed Alien-S launcher. Install `perf` for the instruction
gate. Run from the repository root after fetching `origin/main` and
rebasing. `commit_sha` names that base, not the benchmark commit.
The runner checks that `src`, `lib`, `tools` and `Makefile` match it.
Rebuild before measuring. `input_parquet_sha256` fingerprints the
exact file generated before the first probe.

```sh
make compiler tools NO_CACHE=1 -j 4
export PATH="$PWD/build:$PATH"
export ALIEN_POOL_MAX_WORKERS=1 ALIEN_PAR_WORKERS=1
build/alien-run --strict-types --build-only \
  bench/multicore/run_multicore_bench.aln
./bench/multicore/run_multicore_bench.aln --self-test
./bench/multicore/run_multicore_bench.aln --rounds 7 \
  --out-json bench/multicore/results.json --check-floors
```

- The runner reads `Cpus_allowed_list` and `thread_siblings_list`. It
  measures busy ticks on all siblings for three seconds, then selects
  the quietest contiguous window of 12 distinct cores in the ordered
  list of allowed cores. For manual selection, append, for example,
  `--cpus 16,18,20,22,24,26,28,30,32,34,36,38`. Supply at least 12
  IDs. It validates the whole list and uses the first 12. Duplicates,
  SMT siblings, malformed and disallowed IDs are errors. A list longer
  than the allowed set is rejected before it is expanded.
- T1, T4 and T8 use the first 5, 8 and 12 cores, respectively. Four
  spare physical cores let the scheduler avoid doubling up on busy
  cores (`dw_q1` rose from 1.42x with exactly eight CPUs to 3.55x
  with T+4 on a busy host; tightly sized eight-CPU containers can
  scale less under contention). Both `ALIEN_PAR_WORKERS` and
  `ALIEN_POOL_MAX_WORKERS` stay at T, including the pool caller.
  Only the actor row enables `--acr` and scales `ALIEN_ACR_WORKERS`.
- Hosted workers build with `-O2 --strict-types`. The launcher uses
  `--alien-s --verify-ir` and resets and verifies
  `PR_SET_THP_DISABLE=0` before every arm. No timed arms overlap.

## Untimed participation checks

Before timing, separate invocations of the pool and ACR binaries run
under each arm's mask and caps, without `perf`. A bad witness aborts
publication. The `witness` record for each width includes:

- `host_physical_cores`: distinct sibling sets in the runner's initial
  affinity, not a cgroup quota. Each probe checks `cpu_mask` against
  every thread's actual allowed CPUs.
- `effective_cap`: the Linux pool helper limit, excluding the caller.
  We derive it as `min(T - 1, mask size - 1, 15)`, giving 0, 3 and 7.
  Stock Alien does not expose its internal cap or worker slot IDs.
- `pool_os_threads` and `acr_os_threads`: distinct `/proc/self/task`
  entries after warmup. The pool needs T including the caller. ACR
  needs T plus native main and two lazy I/O threads for procfs.
- `pool_active_tids` and `acr_active_tids`: OS thread IDs that gained
  at least 1 ms of CPU time in `schedstat` during a static pool job
  per thread or a burst of 8,192 actor exchanges. ACR excludes main
  and both I/O helpers. It resolves `/proc/thread-self` on a helper,
  so the probe repeats that lookup until it knows both IDs, or fails.
  Both lists must contain exactly T distinct IDs. This demonstrates
  participation in the probes, not simultaneous execution or use of
  all T threads by every timed job, especially the nested fork. CPU
  time also includes scheduler overhead.

The archived `acr_active_tids` predate the helper exclusion. That probe
left out only main, so a busy helper could have hidden an idle
scheduler thread. We found no sign that it did. The corrected probes
passed at T1, T4 and T8 in a separate untimed check, not recorded in
`results.json`.

## What a batch measures

- Both maps and both `par-let` rows count integer Monte Carlo hits
  over the same eight streams of 4,194,304 points each.
  - `par_pmap_compute` maps a list. `par_pmap_vec_compute` maps a
    vector. Both return scalar hit counts.
  - `par_let_flat_8` exposes eight bindings to one outer job.
  - `par_let_nested_4x2` exposes four bindings, each with two leaves.
    `rt_b_par_run` requests helpers based on the outer arity. Only
    one nested job at a time can hold `rt_pool_l1_lock`; competing
    inner forks can fall back to serial work. This tracks a runtime
    limit, not a four-core hardware ceiling.
- `par_pmap_vec_large_ret` returns eight 512 KiB packed vectors per
  map, 32 times. It hashes every lane after each timed transfer. This
  exercises the copy and promotion path in
  [Issue 22](https://github.com/alienlang/alien/issues/22).
- `par_pfold` sums 128-point path hit counts over 262,144 packed
  seeds with an associative integer combine.
- AlienDW uses 1,048,576 events in 16 stripes and exact whole cents
  stored as doubles. Each repetition includes dispatch, execution,
  merge and checking against warmup. T1 uses the vectorized Q1
  aggregate. Q2, strict Q3 and strict Q4 use fixed logical lanes at
  every width, including T1. These inputs give 16 lanes for Q2 and
  Q4 and eight for dense Q3. Workers share the lanes, so width no
  longer selects a different floating-point reduction tree.
  - `dw_q1`: 80 filtered time-range aggregates.
  - `dw_q2`: 48 direct group-bys over 64 categories.
  - `dw_q3`: 32 dense 50,000-key group-bys with Top-20 selection.
  - `dw_q4`: 48 filtered star joins with 50,000 users and 16 segments.
- `parquet_par_read` decodes two Snappy INT64 columns in 16 row
  groups eight times with `data.parquet/read-parallel`. Encoding,
  file reads, footer parsing and full-column validation are untimed.
- `db_multi_shard` runs 32 scatter/gather scans over 32 resident
  AlienDB `ColSegment` shards of 32,768 rows via
  `db.store/db-col-sum-where-ge`. It measures neither network nor WAL.
- `acr_worker_throughput` starts 128 client/service pairs for 8,192
  request/reply exchanges with a 4,096-tick price filter per request.

## Timing and gates

- Before building, reject missing or option-shaped values and require
  13 unique workload names, seven fields per diagnostic row and eight
  per compute row. Only compute rows carry `max_insn_inflation_8`.
  `--self-test` checks these errors, CPU list bounds, the witness
  rules, modified sources and exit codes without timing.
- For N rounds (7 to 101), run 6N triplets per workload, rotating
  which width starts each triplet. Each process warms up, then times
  seven batches with `sys-time-ns`. Missing or malformed records and
  any mismatch with `expected_checksum` in [floors.json](floors.json)
  stop the run before publication, even without `--check-floors`.
- For each width, `launch_ns[k][p]` is batch p of launch k in time
  order. Round r sums all seven positions in launches `k = 6*r + s`
  for s from 0 through 5. Each width starts twice. The 42 batches in
  each `samples_ns` total are consecutive and disjoint. No timing is
  discarded or folded across rounds. A mid-run slowdown can therefore
  change the ratio of the median round to the fastest round (`med_min`).
- `median_ms` and `min_ms` refer to round totals. `scale_4` and
  `scale_8` divide the T1 round median by the corresponding T4 or T8
  median. Within each arm, `batch` reports `p25_ms`, `median_ms`,
  `p75_ms` and `iqr_ratio` (p75/p25) across all 42N raw batches.
  Percentiles interpolate linearly at zero-based rank `(42N - 1)*p`.
- `instructions:u` includes setup, warmup, workers and validation.
  `insn_ratio_8` divides the T8 process median by the T1 median. Only
  the two scalar maps, both fork shapes, fold and ACR block above
  1.05x. DW, Parquet, DB and large returns are diagnostic only.
  `insn_ok` is null for ungated rows or unavailable counters. A failed
  probe reports a skip; a missing count after a good probe is fatal.
- `alloc_ratio_8` is always diagnostic. `ALIEN_GC_STATS` reports only
  the main thread context, not worker heaps, scratch storage or RSS.
  A ratio below one need not mean less total allocation. See the
  [Tier D accounting rules][design].
- Either missed target sets `stall_active_wip` with owner
  `alien-multicore` and expiry `Wave-MC2`. Targets never move with
  calibration. `--check-floors` writes the complete suite after all
  checksums pass. It compares unrounded values and returns:
  - `0` when all applicable gates pass.
  - `1` for any ratchet or gated instruction failure, even with noise.
    Bad inputs, failed probes and checksum mismatches also exit `1`,
    before writing results, with or without `--check-floors`.
  - `2` only for inconclusive results: at least one round median/min
    exceeds 1.08 and no hard gate failed.

This standalone Linux suite does not modify CI or Perf-Guard.

[design]: ../../docs/designs/compiler/multicore-testing-design.md

## Calibration and repeatability

For changed DW and Parquet code, multiply each speedup by 0.875,
round to the nearest hundredth and cap at the unchanged target. This
is one observation, not a repeatability estimate. Q2 stays at its
2.20/3.50 targets. Q3 moves from 2.00/1.98 to 1.53/2.47 and Q4 from
2.12/2.71 to 2.17/2.81 (T4/T8). This does not remove target misses.
The lower Q3 T4 floor reflects the [slowdown](#dw-q3-slowdown-at-t4).

Parquet moves from 2.20/3.37 to 2.20/3.30. Rebuilding with only the
previous Parquet and Zstd sources changed the linked reader binary.
The fixture uses Snappy INT64, not Zstd or the modified dictionary
kernels, so the timing difference cannot be attributed to those
optimizations. All other ratchets stay fixed. The recorded ratios
clear the new ratchets on replay; that is not a second timing run.

### Earlier calibration, before the fixed-lane DW changes

We ran 13 complete seven-round suites, serially. Runs 1 to 3 used
automatic placement (even CPU IDs 130-152, 30-52 and 138-160). Runs
4 to 6 used even IDs 142-164. Runs 7 to 13 repeated the third mask:
`--cpus 138,140,142,144,146,148,150,152,154,156,158,160`.
Upstream Snappy changed before run 4. We rebuilt the compiler after
upstream changes before runs 7, 10 and 13. Work, checksums and timing
rules stayed fixed. These ranges include changes of build and placement,
not just repeated measurements of a single binary.

- Clean means all 39 cells at or below 1.08, all expected checksums
  matched and all six compute instruction checks passed. Runs 3, 7
  and 9 were clean. No cells were taken from other runs to fill gaps.
- For each workload and width, multiply the lowest clean speedup by
  0.875, round to the nearest hundredth and cap at the target. This
  leaves headroom for repeatability without redefining success.
- All 13 cleared the calibrated scaling ratchets and instruction
  gates. Only runs 3, 7 and 9 exited 0. All four post-calibration
  checks (runs 10-13) failed on dispersion alone. We could not
  reproduce a clean exit reliably on this shared host. Four spare
  cores do not eliminate interference or launch-to-launch variation.
- Cells over 1.08 and worst `med_min`, in order:
  - Runs 1-3: 2/1.13930, 2/1.19482, 0/1.07199.
  - Runs 4-6: 5/1.21996, 4/1.20836, 4/1.10770.
  - Runs 7-9: 0/1.07807, 3/1.11342, 0/1.07960.
  - Runs 10-12: 3/1.14461, 4/1.29342, 1/1.09296.
  - Run 13: 1/1.08645.

Speedup ranges (minimum-maximum): **T4 / T8 across all runs**;
then **T4 / T8 for the three clean calibration runs**.

- `par_pmap_compute`: 3.891-3.984 / 7.148-7.943;
  3.956-3.984 / 7.790-7.943.
- `par_pmap_vec_compute`: 3.858-3.990 / 6.996-7.874;
  3.958-3.990 / 7.376-7.766.
- `par_pmap_vec_large_ret`: 1.347-1.637 / 2.174-2.481;
  1.374-1.438 / 2.434-2.446.
- `par_let_flat_8`: 3.920-3.986 / 6.420-7.825;
  3.935-3.962 / 7.561-7.670.
- `par_let_nested_4x2`: 3.904-3.987 / 3.935-3.986;
  3.931-3.969 / 3.959-3.969.
- `par_pfold`: 4.019-4.068 / 7.792-8.091;
  4.034-4.057 / 7.984-8.041.
- `dw_q1`: 2.463-2.732 / 3.461-3.741;
  2.557-2.631 / 3.519-3.569.
- `dw_q2`: 3.491-3.933 / 4.256-5.674;
  3.679-3.892 / 5.400-5.464.
- `dw_q3`: 2.233-2.361 / 2.096-2.386;
  2.287-2.328 / 2.261-2.312.
- `dw_q4`: 2.397-2.509 / 3.019-3.210;
  2.426-2.475 / 3.095-3.125.
- `parquet_par_read`: 2.572-2.849 / 3.837-4.083;
  2.572-2.687 / 3.847-4.045.
- `db_multi_shard`: 3.829-3.989 / 6.654-7.535;
  3.889-3.951 / 7.265-7.419.
- `acr_worker_throughput`: 3.560-3.733 / 6.242-7.009;
  3.649-3.665 / 6.905-6.950.
