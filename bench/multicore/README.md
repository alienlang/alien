# Multicore scaling floors

## At a glance

- **All 13 of 13 workloads met both T4 and T8 scaling targets on x86-64**
  (up from 9 of 13 on `d7abdc1cfa`, zero Active WIP rows remaining).
- At T8, `par_pfold` reached 8.126x, flat eight-way `par-let` reached
  7.940x, `par_pmap_compute` reached 7.925x, `par_pmap_vec_compute`
  reached 7.908x, nested four-by-two `par-let` reached 7.845x (up from
  3.999x after Wave W3D-5), DW Q2 reached 7.097x, the database scan
  reached 7.088x, ACR reached 6.162x, DW Q1 reached 5.920x, and
  Parquet reached 5.826x.
- `par_pmap_vec_large_ret` cut T4 wall time by 62.7% (1,364.14 to
  509.15 ms) and T8 wall time by 46.1% (681.93 to 367.35 ms) after
  Wave W3C-2 zero-copy 64 KiB..1 MiB leaf adoption, lifting scaling
  from 1.280x/2.560x to 2.842x/3.938x (`target_met`).
- DW Q3 cut T4/T8 wall time by 70.4%/67.6% (1,657.35 to 490.28 ms and
  954.93 to 309.16 ms, lifting scaling from 1.762x/3.057x to
  2.972x/4.713x) and DW Q4 cut T4/T8 wall time by 52.5%/58.3% (lifting
  scaling from 2.374x/3.074x to 2.930x/4.313x); both now clear their
  2.2x/3.5x targets.

## Recorded run

[results.json](results.json) holds the complete seven-round capture on
measured base [4e42fa57342df1f5ec376f7eedd54fdea2aa49d8][base]. It
includes Wave W3C-2 zero-copy 64 KiB..1 MiB leaf adoption
([7171f0e3c5][w3c2]), Wave W3D-5 nested L1 scaling and deadlock fixes
([4e42fa5734][base]), and all Pillar 3 data/codec/DW runtime updates.
All three measured worker binaries were built directly from clean
`commit_sha` `4e42fa57342df1f5ec376f7eedd54fdea2aa49d8`, and the
witness records include helper-excluded ACR thread IDs. Only this
single committed run's raw samples are stored in Git, with no rows
replaced.

**`--check-floors` exited 0.** All 26 scaling ratchets, all six
compute instruction gates, all 39 round median/minimum checks and all
11,466 timed batch checksums passed in a single exit-0 capture. The
highest round `med_min` was 1.04192 (DW Q1 at T8). Worst-case T8
batch spread narrowed sharply from 1.867 (`dw_q3`) to 1.205
(`dw_q1`); T8 `iqr_ratio` ranged from 1.008 (`par_pfold`) to 1.205
(`dw_q1`). The run pinned twelve contiguous physical CPUs
(`128` through `139`) on an AMD EPYC Genoa VM with 192 visible
physical cores; load averages moved from `4.01/4.64/4.40` to
`4.29/4.41/4.35`. `input_parquet_sha256` matches the prior run.

[base]: https://github.com/alienlang/alien/commit/4e42fa57342df1f5ec376f7eedd54fdea2aa49d8
[w3c2]: https://github.com/alienlang/alien/commit/7171f0e3c5c8053af320522c6fd8a5834ebd341b
[prev]: https://github.com/alienlang/alien/commit/d7abdc1cfabe7f49eec2f66ef2b9d3d1f9ca66aa

DW queries are short. Dividing each median round by 42 batches and
then by queries per batch gives the following **amortized milliseconds
per query at T1 / T4 / T8**, not single-query latency percentiles:

- Q1: 0.306 / 0.085 / 0.052.
- Q2: 0.885 / 0.232 / 0.125.
- Q3: 1.084 / 0.365 / 0.230.
- Q4: 0.868 / 0.296 / 0.201.

### Comparison against [d7abdc1cfa][prev]

Both runs used AMD EPYC Genoa VMs but different host capacities and
loads (`4.0-4.6` on 192 cores vs `12.2-13.7` on 83 cores) plus
runtime, compiler and library changes across Waves W3B-W3F, so
single-run wall deltas combine algorithmic wins and host differences:

- `par_pmap_vec_large_ret` (Wave W3C-2): T1 1,745.91 -> 1,446.78 ms
  (-17.1%), T4 1,364.14 -> 509.15 ms (-62.7%), T8 681.93 -> 367.35 ms
  (-46.1%), scaling 1.280x/2.560x -> 2.842x/3.938x (`target_met`).
  Each returned 512 KiB `i64-vec` tile now moves via zero-copy worker
  LOS slab adoption (reducing main-thread `alloc_ratio_8` to 0.0045).
- `par_let_nested_4x2` (Wave W3D-5): T8 1,228.65 -> 552.95 ms (-55.0%),
  scaling 3.999x/3.999x -> 3.986x/7.845x (`target_met`), as 16
  CAS-allocated L1 slots with slot-owned scratch and propagated
  fan-out engage all eight threads.
- DW, Parquet and DB gains: `dw_q1` T8 497.01 -> 173.45 ms (-65.1%,
  scaling 2.374x/3.507x -> 3.599x/5.920x), `dw_q2` T8 503.77 ->
  251.26 ms (-50.1%, 3.490x/5.301x -> 3.812x/7.097x), `dw_q3` T4/T8
  -70.4%/-67.6% (1.762x/3.057x -> 2.972x/4.713x, `target_met`),
  `dw_q4` T4/T8 -52.5%/-58.3% (2.374x/3.074x -> 2.930x/4.313x,
  `target_met`), `parquet_par_read` T8 438.21 -> 258.18 ms (-41.1%,
  2.617x/4.037x -> 3.514x/5.826x), and `db_multi_shard` T1/T4/T8
  -52.3%/-50.7%/-49.9% (scaling 3.895x/7.437x -> 3.771x/7.088x).
- Slower cells vs `d7abdc1cfa`: `acr_worker_throughput` T4 851.59 ->
  931.84 ms (+9.4%) and T8 441.57 -> 503.35 ms (+14.0%, scaling
  3.644x/7.028x -> 3.328x/6.162x, still well above its 2.8x/5.0x
  targets). All 13 workloads cleared every prior and updated ratchet.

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

The archived `acr_active_tids` in [results.json](results.json) now
come directly from the corrected helper-excluded probe: 1 of 4 OS
threads at T1, 4 of 7 at T4 and 8 of 11 at T8.

## What a batch measures

- Both maps and both `par-let` rows count integer Monte Carlo hits
  over the same eight streams of 4,194,304 points each.
  - `par_pmap_compute` maps a list. `par_pmap_vec_compute` maps a
    vector. Both return scalar hit counts.
  - `par_let_flat_8` exposes eight bindings to one outer job.
  - `par_let_nested_4x2` exposes four bindings, each with two leaves.
    `rt_b_par_run` propagates fan-out through `j1+24` and allocates
    from 16 concurrent L1 slots by CAS on `rt_pool_hot+768` with
    slot-owned scratch at `j1+456` under the `rt_pool_hot+640` L1
    active-slot bitmask.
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

[design]: ../../docs/designs/compiler/multicore-testing-design.md

## Perf-Guard

[Perf-Guard](../perf_guard/README.md) runs a short form of all 13
workloads in `--full`, never in `--quick`. The suite itself takes about
35 seconds. `--only mc_par` or `--only mc_dw` narrows it. `--only mc`
runs all 13 in about two minutes, because the names of the four
`bench_a64_mc_*` compiles also match:

```sh
build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln \
  --full --only mc --cpus 96-111
```

Perf-Guard starts this runner with `--mode perf-guard --dir <dir>`,
plus `--cpus`, `--only <name,name>` and `--reps <1-9>`. You can run it
by hand. It needs no linker, `perf` or clean tree. It prints, with one
sample per repetition:

- `runtime.mc_<workload>_t{1,4,8}.median_us`: median batch time.
- `runtime.mc_<workload>_scale_{4,8}.x100`: 100 times the T1 / T ratio.
- `FLOOR <scale id> <x100>`: the ratchet from [floors.json](floors.json).
- `RESULT multicore reps=<n> cores=<n> verify=OK`: the last line.

Every batch must match `expected_checksum`. A mismatch, a missing or
repeated row, a missing `FLOOR`, or a `RESULT` line that does not name
the requested repetitions and cores makes Perf-Guard exit `2`. The
number of physical cores decides what runs:

- 12 or more: T1, T4 and T8, with T4 and T8 floors.
- 8 to 11: T1, T4 and T8. The T4 floor applies. The T8 floor does not,
  because it was calibrated with four spare cores. A T8 budget in the
  host profile still applies.
- 4 to 7: T1 and T4, with the T4 floor. T8 is skipped.
- Fewer than 4: the suite is skipped.

Without `--cpus`, Perf-Guard adds the core of CPU 0 when the other
cores do not fill the mask of 12. Perf-Guard pins the SHA-256 of
`floors.json`, the runner, `mc_host.aln` and the three worker sources.
An edit to any of them needs a `Perf-Workload-Update:` trailer.

## Calibration and repeatability

Following the clean exit-0 capture on `4e42fa57342d` (13/13
`target_met`), we tightened eight remaining sub-target ratchets upward
across five workloads in `bench/multicore/floors.json` (zero floors
lowered, zero targets changed; seven rose to full `target_floor_*`,
bringing 25 of 26 ratchets to full target, while
`par_pmap_vec_large_ret` T8 was raised conservatively to `3.36`,
giving 14.7% headroom below the recorded 3.938x vs the 3.45 that
`round(0.875 * 3.938, 2)` yields):

- `par_pmap_vec_large_ret`: T4 `1.20 -> 2.2` (measured `2.842x`),
  T8 `2.24 -> 3.36` (measured `3.938x`).
- `par_let_nested_4x2`: T8 `3.46 -> 5.0` (measured `7.845x`).
- `dw_q1`: T8 `3.08 -> 3.5` (measured `5.920x`).
- `dw_q3`: T4 `1.53 -> 2.2` (measured `2.972x`), T8 `2.68 -> 3.5`
  (measured `4.713x`).
- `dw_q4`: T4 `2.17 -> 2.2` (measured `2.930x`), T8 `2.81 -> 3.5`
  (measured `4.313x`).

All other ratchets and all targets remain unchanged, and
`bench/perf_guard/budgets.json` updates the pinned SHA-256 of
`bench/multicore/floors.json`. The recorded ratios clear every updated
ratchet on replay; that is not a second timing run. Earlier calibration
on `d7abdc1cfabe` had raised `par_pmap_vec_large_ret` T8 (`2.13 ->
2.24`), `dw_q3` T8 (`2.47 -> 2.68`), and `parquet_par_read` T8
(`3.30 -> 3.5`).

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
