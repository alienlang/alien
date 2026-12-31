# Timing Tests: Work Counts, Deadline Polling and Variance-Derived Bounds

Status: design, with the census in place and no test converted yet. The census describes
[commit 6756c6d06ba5](https://github.com/alienlang/alien/commit/6756c6d06ba5a8de6ba1dbb5ce95cb15d7aea543)
exactly, and it changes no threshold. Nothing here weakens a bound to get CI green.

## At a Glance

- **85.3%** of the timing sites aren't really about time (`share.not-genuine`), because a work
  counter or a completion signal answers their question directly.
- **46.4%** check scaling or asymptotic cost (`share.scaling`), so work counts are the largest
  single conversion.
- **38.9%** check promptness or thread behavior (`share.promptness`), and most only need the
  test to wait for a state it can already name.
- **14.7%** measure genuine time or footprint (`share.genuine`), where no counter can honestly
  replace the clock or the resident memory.
- **80.3%** run in ordinary CI beside other work (`share.default`), while **74.6%** judge a
  single sample (`share.single`).
- **59.7%** do both at once (`share.default-and-single`), and that's the combination a release
  gate can't trust.

The census counts 2,008 source-level sites in 668 files (`sites`, `files`). Many bounds are
loose, hang-scale limits that may not flake soon, so the plan starts with shared helpers and
tight clusters. It doesn't treat every site as equally urgent.

## How to Check Every Count

Run this from the repository root:

```bash
build/alien-run --lib-dir lib tools/scripts/timing_census/timing_census.aln --check
```

[The census script](../../../tools/scripts/timing_census/timing_census.aln) didn't exist before
this design, so it ships with the design. It reads the reviewed sites in
[`sites.sexp`](../../../tools/scripts/timing_census/sites.sexp), validates their vocabulary,
recomputes every count from the sites, and checks each anchor two ways: the registry's bound
is exact source text rather than a paraphrase, so the script requires those bytes inside the
site's short line range, and it requires the range's hash to match. The first check is what
gives the second meaning, since a hash alone pins a blank, setup, message or
neighbouring-comparison line just as faithfully as the line that judges the bound. Key names in parentheses below are the names it prints. Add `--list` for the
whole inventory, one site per line, or `--root DIR` to check the anchors against another tree.
`--self-test` covers parsing, counting, duplicate and vocabulary refusal, path escape, and
a correctly hashed line that doesn't hold its bound.

The script doesn't rediscover or reclassify sites. A clock can guard a hang, label an outcome,
or judge a regression, and the text alone doesn't reliably say which one it does. Classification
therefore stays a review judgment in the registry, while the script does the mechanical half:
it won't trust a stored total, and a moved or edited line shows up as drift to review. Examples
below are registry sites or public CI files, linked to their source.

## Why Single-Sample Timing Fails as a Release Gate

A single sample can't separate the code from the machine it happened to run on. The public
[Multi-Target workflow](../../../.github/workflows/multi-target.yml) runs its Linux jobs on
GitHub-hosted `ubuntu-24.04` runners, in parallel pools and shards, with AArch64 suites under
qemu. Neighbouring jobs, process startup, page faults, thermal state and plain scheduling all
land inside a wall-clock window. One sample gives no distribution, so a failure doesn't tell a
maintainer whether the code got slower or the runner got busier. The next run may pass either
way, which means it teaches nothing.

The release workflow makes that ambiguity expensive.
[release workflow](../../../.github/workflows/release.yml) requires the most recent completed
Multi-Target and Lean Verification runs on the exact tagged commit to be green. An older green
run can't mask a newer failed one, and that rule is right: a release shouldn't ship on stale
evidence. But it also means one scheduling hiccup in the newest run blocks the tag, and rerunning
turns the release into a lottery. A gate whose honest remedy is "run it again and hope" isn't
gating on the code.

Three shapes make the problem worse than a plain absolute bound:

- **Ratios of two windows** need both windows to meet the same machine. A pause on one side and
  not the other reports a quadratic algorithm that isn't one, and a fast first call can even
  tighten the bound the second call has to meet.
- **Worst-of-many checks** take an extreme over many samples. They measure the busiest moment of
  the run more than the code, so adding cases makes the gate stricter without anyone deciding
  that it should be.
- **Sleep-then-sample checks** fail in both directions. Load can delay a real signal past the
  sleep and produce a false failure, or delay a wrongful kill past the window and produce a
  false pass.

Best-of-n and interleaving help, and the tree should keep them where time is the property. They
don't fix the underlying mismatch, though. When the claim is about work or state, the test should
measure work or state.

## The Inventory

One site is one source-level pass/fail timing or footprint bound, or one sleep-then-sample check.
A helper called over a table counts once, with its expansion recorded, because fixing the helper
fixes the table. That keeps the census honest about work to do, though it understates how many
chances a run has to flake; 337 sites record such an expansion (`expanded-sites`).

Scope covers everything under `tests/`, the self-tests under `tools/`, and the desktop DSP checks
under `bench/` that an OS test invokes. It includes embedded JavaScript, C, shell and Python inside
those tests, child processes that report a timing the parent then bounds, and throughput measured
as work inside a fixed window. `bench/` as a whole stays out, and Perf Guard stays out too, since
this design uses it as the model for genuine time rather than counting it as part of the problem.

Things that look like timing but can't flake from load also stay out. Validity checks, best-of
selection comparisons, deadline and poll-loop control, safety timeouts that only stop a hang,
simulated clocks, fixture constants, clock-derived names and ports, informational prints, Wasm
page peaks, and the deterministic GC counters `PEAK_LIVE` and `ALLOC_BYTES` don't count.
Load-safe lower bounds don't count either, because a timer that must not fire early can't fail
just because the runner was busy. Negative sleeps do count, since load can hide the bug.

### Scaling

- **Sites:** 931 in 356 files (`shape.scaling`, `scaling.files`)
- **Schedule:** 844 default, 77 alone, 7 hardware and 3 opt-in (`scaling.gate.*`)
- **Kinds:** 570 absolute bounds and 209 wall-clock ratios (`scaling.kind.absolute-bound`,
  `scaling.kind.ratio`)
- **Resident memory:** 116 sites, split into 63 sampled and 53 peak (`rss.scaling`,
  `scaling.kind.sampled-rss`, `scaling.kind.peak-rss`)
- **Sampling:** 557 single, 277 best-of-n, 92 interleaved-best and 5 median
  (`scaling.sampling.*`), so this shape already samples better than the others

### Promptness

- **Sites:** 781 in 256 files (`shape.promptness`, `promptness.files`)
- **Schedule:** 579 default, 173 alone and 29 hardware (`promptness.gate.*`)
- **Kinds:** 397 absolute bounds, 197 sleep-then-sample checks and 162 timeout gates
  (`promptness.kind.*`)
- **Sampling:** 752 single (`promptness.sampling.single`), because promptness checks almost
  never get repeated or interleaved treatment

### Genuine Time or Footprint

- **Sites:** 296 in 150 files (`shape.genuine`, `genuine.files`)
- **Schedule:** 190 default, 27 alone, 43 hardware and 36 opt-in (`genuine.gate.*`)
- **Kinds:** 71 ratios, 58 absolute bounds, 50 throughput floors, 23 latency tails and 8
  constant-time checks (`genuine.kind.*`)
- **Resident memory:** 73 sites that measure trim, reclaim, cold footprint or a kernel-visible
  ceiling (`rss.genuine`), where resident memory is the property itself

Across all three shapes, 1,613 sites run by default, 277 run alone under every ordinary schedule,
79 need hardware and 39 are opt-in (`gate.*`). Sampling splits into 1,497 single, 342 best-of-n,
111 interleaved-best, 33 statistical and 25 median (`sampling.*`). The strict reading of "alone"
matters here: a site counts only when no ordinary schedule leaves it in a parallel pool. The ACR
runners don't agree today, since
[`test-audit-regressions`](../../../tests/acr/ets/t74_acr_ets_packed.aln#L767) sits in the
AArch64 serial tail while the x86-64 runner leaves it parallel, and
[`guard-big-read`](../../../tests/acr/io_uring/t60_acr_uring_pbuf.aln#L987) does the
reverse. The package runner's
[`alone-files`](../../../tests/run_pkg_test.aln#L1486) list has a similar gap, because the queue
takes a file's plain `main` row while other rows of that file can stay in the pool. "It runs alone"
isn't a property of a test today.

## What Already Works

The tree already has the right tools, which is the encouraging part.

- [the Wasm counter](../../../tests/stdlib/growth/wasm_count.aln) counts Wasm fuel and
  allocated bytes for a pure call. Its own header states the limits plainly: copying memory costs
  little fuel, and a copy inside memory the call already owns is invisible.
- [`suites`](../../../tests/stdlib/growth/growth_test.aln#L91) already covers CSV, XLSX,
  Arrow, JPEG, JSON Patch and SOCKS5 with those counts.
- The splay check in
  [`wasm_embedded_gc_peak_test.aln`](../../../tests/multi_target/wasm32/wasm_embedded_gc_peak_test.aln)
  goes further. It weaves counter globals into a copy of the named module, requires per-size
  ceilings beside the ratios, and proves the check still bites by disabling the rotations.
- Perf Guard gates deterministic instruction counts directly. Its
  [README](../../../bench/perf_guard/README.md) keeps wall time advisory while instruction
  counts exist, and it reserves a failing wall bound for quiet cores with repeated samples.
- Most wide-SIMD benches sit behind a bench variable, and several actor checks already wait on a
  control signal or count their own ticks instead of guessing a sleep.

So this program isn't inventing a philosophy. It applies patterns the tree already trusts to the
clusters that haven't had them yet.

## Work Counts for Scaling

Nearly all 931 scaling sites can become deterministic (`shape.scaling`), though they need a few
different counters rather than one.

### Pure library work belongs in the growth harness

The package runner alone has 98 scaling sites (`cluster.package-runner.scaling`), stdlib adds 248
(`cluster.stdlib.scaling`), and browser regressions contribute 30 in-process absolutes with no shared helper (`cluster.browser.scaling`).
[`checked-timed-ns`](../../../tests/run_pkg_test.aln#L7577) shows the core problem in one comment:
it takes the best wall time including process startup. Startup is exactly the wrong thing to price
when the claim is that hostile input gets refused in constant work.

Fuel plus allocated bytes settles these, with two qualifications worth stating plainly:

- The growth harness needs absolute per-size ceilings, as the splay check has. Today a case uses
  the small call's current fuel as its base and never goes below the recorded number, so code that
  gets slower by the same factor at every size can pass well past where it should. The comment in [the harness](../../../tests/stdlib/growth/growth_test.aln) says the
  native millisecond limits exist partly to cover that gap. They can't retire until the harness
  covers it deterministically.
- Where in-place copying is the risk, the case needs a woven counter or an allocation figure beside
  the fuel. A bigger fuel allowance would only price the wrong work more generously.

### Fuzz and hostile suites should screen by wall and judge by counter

Scaling sites in hostile or fuzz paths number 67 (`cluster.hostile-or-fuzz-path.scaling`), and
many bound the worst mutant out of a large sweep. Replaying every mutant under a Wasm interpreter
would cost far more than the suite is worth, so the shape is two-stage, though the screening stage
can't decide anything by itself. The wall clock nominates suspects, and a deterministic replay
judges every suspect, not the slowest one. That distinction carries the coverage: a scheduling
pause can make an ordinary mutant the slowest thing in the sweep while a genuinely quadratic one
sits second, and replaying only the winner would pass the sweep on the safe input's evidence.

No unreconciled suspect may become a pass. The screen therefore keeps every candidate over its
threshold, replays all of them, and fails on any replay over the work ceiling, with each seed in
the message. The threshold needs the same care, since a candidate the screen never nominates is
just as unexamined: it sits low enough that over-ceiling work can't plausibly slip under it on that
host class, and a planted quadratic input beside a deliberately paused safe one is the acceptance
test. Where that threshold can't be defended, the counter belongs inside the sweep instead.

Two helpers deserve attention for a different reason. In [`timed`](../../../tests/stdlib/data/tsdb_hostile_test.aln#L390) in the TSDB suite and
[`timed`](../../../tests/stdlib/formats/arrow_ipc_hostile_test.aln#L408) in the Arrow suite,
the work argument comes before the clock argument, and argument evaluation order isn't specified.
Those bounds may measure almost nothing today, so converting them is also a coverage fix.

### Compiler passes and native kernels need counters that don't exist yet

The compiler and tooling cluster has 197 scaling sites (`cluster.compiler-tooling.scaling`), and
ML has 197 (`cluster.ml.scaling`). Fuel won't settle a native compiler pass, a host call, a SIMD
kernel, or a native-only slowdown. What these need is a work counter at the pass or kernel boundary:
blocks, instructions, map probes and rescans visited; nodes, edges and bytes scanned; calls traced
with `--trace`; or `ALLOC_BYTES` where allocation tracks the pass closely enough.

That counter interface is the one genuinely new piece of infrastructure in this plan, and it's worth
building once. Compiler passes already reuse a few timing shapes, and ML repeats its linear-time
helpers in many places, so a shared counter-based helper replaces a lot of absolute millisecond
bounds at once.

### Memory growth is usually a GC counter, not RSS

Resident-memory sites total 189 (`rss.sites`), and 184 of them look once (`rss.single`). The split
matters more than the total. About 116 catch growth or leaks (`rss.scaling`), and `TRUE_PEAK_LIVE`
plus `ALLOC_BYTES` in a fresh process say that directly, without page size, transparent huge pages,
or a neighbour's memory pressure in the answer. The other 73 measure trim or footprint
(`rss.genuine`), where a counter would be a lie by substitution. Where memory lives outside the GC
heap, the answer is a native allocation counter rather than a looser resident-memory bound.

## Deadline Polling for Promptness

Promptness is the largest source of meaningless flakes, because most of these tests don't care how
fast anything is. They care that a kill reaped a child, a socket closed, or a leader stepped down,
and they use elapsed time as a proxy for a state they could read.

The fix has a consistent shape. Assert the completion signal or state counter under a generous
harness deadline, and keep any real latency budget in a serialized perf job sized from hosted
variance. A generous deadline isn't a weakened threshold here, since the property was never the
duration. It's the hang guard, and the assertion becomes stricter because it names the state.

Crowd checks need sorting by what the regression actually does, because only some of them scan.
A kill beside thousands of unrelated waiters, a read beside stuck writers, and hops beside ten
thousand sleepers all price visited nodes, so counters say those exactly.
[`test-tls-silent`](../../../tests/acr/net/http2/t47_acr_grpc_h2_tls.aln#L1374) doesn't: a serial
accept loop waits out a handshake timeout while scanning almost nothing, which is exactly the bug
the test exists for. FIFOs opened before their type gets checked, descendants holding a pipe open,
poll deadlines and readiness waits fail the same way. Those sites assert completion, refusal or
cleanup under a generous deadline, and a counter may sit beside them but can't retire them.

Three patterns account for most of the 781 sites (`shape.promptness`):

- **Kill, sleep, then sample.** Cache, rate-gate, live-registry and TLS socket tests repeat a kill
  followed by a sleep before checking slots, sockets or descriptors. Later cases in the same files
  already poll, and a test hook that exposes actor death and mailbox drainage would fix whole
  clusters together. Distributed database suites do the same thing with a process set they could
  simply poll.
- **Elapsed time as a label.**
  [`outcome`](../../../tests/acr/net/http/t107_acr_http_handoff.aln#L60) calls a connection closed
  only when a three-second read returns inside 2.9 seconds. Scheduling delay changes what the test
  thinks happened, and the helper's reach makes that broader than any single assertion. The outcome
  should come from socket and actor state, with the read deadline as a backstop.
- **Real clocks inside virtual ones.** ML teardown probes are mostly virtual and deterministic, but
  one helper still judges a table with the real clock under sanitizers. Those suites already have
  the handshakes and injected clocks they need.

A few promptness checks really are about lateness, and they belong with genuine time. Timer storms
and deadline windows need hosted distributions by architecture, while their not-early halves can
stay everywhere they are.

One site needs a decision rather than a counter or a signal. The Raft case at
[`test-different-lists`](../../../tests/acr/net/distribution/t_w11e_raft_wal_membership.aln#L469)
bounds a randomized election at 25 seconds, while its own comment says the election has no upper
limit and model runs have reached 25 seconds. Runner load isn't the only source of variance there,
so the test should seed or control the randomization instead of bounding it.

## Variance-Derived Bounds for Genuine Time

No genuine site should get a new bound from the data that exists today. The tree has no hosted
variance ledger for test timings: [the CI perf checker](../../../tools/scripts/check_ci_perf.aln)
can read one, but `bench/history/ci_hosted.jsonl` isn't in the tree, and the metrics it describes
are workflow durations rather than test samples. Public CI uploads build artifacts and a Perf Guard
report, and nothing records what a timing check actually saw. That's the central constraint, so the
first step records data and changes no verdict.

### What the recorder needs to capture

- **Raw samples, not the best of them.** Best-of-n and whole-run retries hide exactly the
  distribution a bound has to come from.
- **Host class in enough detail to split the data.** Runner image, architecture, CPU count and
  effective affinity, qemu or native, pool width and shard, load at the start, compiler mode, and
  whether process startup sits inside the window. Resident-memory rows also need page size and
  huge-page settings, and GPU rows need the device.
- **The commit,** so a real regression doesn't get averaged into the noise baseline.

With that data, a bound comes from the observed distribution and from what the check must catch. The
honest test is separation: plant the regression the check exists for, measure it on the same host
class, and place the bound where the two distributions don't overlap at the false-failure rate the
suite can afford. When they do overlap, the check can't gate in that shard at any bound. It has to
move somewhere quieter, count something else, or become a recorded measurement rather than a gate.
Estimating a tail needs many runs rather than a handful, which is why recording starts before the
conversion work instead of after it.

A dedicated shard also needs honest naming. One suite at a time on a hosted runner removes our own
neighbours, and that's worth a lot, but it doesn't make the machine quiet. Perf Guard already
measures whether the cores it used stayed quiet, and this design copies the measurement while
keeping test gates stricter than an advisory warning: an unquiet host makes the measurement invalid
and worth rerunning, never silently green.

### Which genuine sites need which data

- **Hosted CI variance: 217 sites** (`genuine.default-or-alone`). These cover serve and FSM bench
  harnesses, recsys QPS floors, parallel pool latency, audio commit latency, FFI call cost, native
  constant-factor budgets in scale suites, and resident-memory trim and cold footprint.
  [`gate5-live-loadgen!`](../../../tests/ml/recsys/m12_recsys_perf_c4_test.aln#L843) shows the
  shape: a 15,000 QPS floor from a live server and load generator in default CI.
- **Device and bench-host variance: 79 sites** (`genuine.hardware-or-opt-in`). GPU sweeps, wide-SIMD
  tables and opt-in benches need distributions by device and CPU rather than by CI shard.
  [`dyn-m-sweeps!`](../../../tests/ml/recsys_perf/m13_cr12_lt_autotune_test.aln#L972) allows zero
  stalls across repeated sweeps of single samples, so one host hiccup anywhere fails the gate.
- **Constant-time statistics: 8 sites** (`kind.constant-time`). A counter can't prove that real
  execution doesn't leak, so these stay timed.
  [`verdict`](../../../tests/crypto/constant_time/ct_dudect_linked.aln#L324) already
  refuses to judge noisy runs, but its timing mode needs idle pinned CPUs and a family-wise account
  across its gated trials. A ratio of minima under shared load isn't a sound statistic at all.

Fixed-workload thread speedups belong here too, even when the suite calls them scaling.
[`check-scaling!`](../../../tests/ml/cpu/m12_opt7_gemm_bwd_fused_test.aln#L769) requires eight
threads to beat one on identical BMM and SDPA work, and a serialized fallback does exactly the
same arithmetic more slowly. A work counter would therefore report no change while the property
died. Counters may add algorithmic coverage beside these gates, but the speedup itself stays
timed, quiet and sized from data.

Native constant-factor budgets deserve a word of their own, because they look like scaling checks and
aren't. [`check-cr-linear`](../../../tests/stdlib/formats/csv_scale_test.aln#L45) bounds a
100,000-row parse in native code, which catches a codegen or runtime slowdown that fuel can't see,
even though the growth harness counts CSV growth. Those budgets should move to a quiet shard with
recorded variance, or into Perf Guard where instruction counts already gate the same work. Deleting
them as "already counted" would lose real coverage.

## Sequenced Plan

Variance recording starts first because it needs calendar time, even though the counter and polling
conversions deliver most of the payoff.

### Wave 0: measure, and tell the truth about schedules

1. **Record hosted timing samples without changing a verdict.** Emit raw samples with host class,
   pool width, load, mode and commit for genuine sites and tight promptness lateness, then upload
   them from public CI and keep a ledger. Acceptance: the runs can be split by host class, and no
   bound has moved.
2. **Derive every runner's alone list from one classification.** Align the ACR x86-64 alone units
   with the AArch64 serial tail, make the package runner's list cover rows rather than files, and
   fix the places that look isolated and aren't. Acceptance: a test can state its schedule once, a
   checker fails when a runner disagrees, and the CI cost of serial tails is measured rather than
   assumed free.
3. **Grow the registry into a hygiene gate for new sites.** The census already anchors every current
   site, so the gate should require a new clock or resident-memory bound to declare its shape and,
   for genuine time, its variance source. Taint analysis won't catch every helper, so the gate
   should catch the clear cases and make the rest visible in review. Acceptance: the count can only
   go down without someone saying why.

### Wave 1: the foundations

4. **Give the growth harness absolute per-size ceilings.** Ratios plus ceilings, as the splay check
   does, with woven counters where in-place copies are the risk. Acceptance: a uniform slowdown at
   every size fails deterministically.
5. **Add a native work-counter interface for compiler passes and kernels.** Blocks, instructions,
   probes, rescans, nodes and bytes, reported the way `--gc-stats` reports allocation. Acceptance:
   one compiler suite and one ML kernel suite convert without bespoke plumbing, and a planted
   quadratic pass fails the counter.
6. **Build causal wait helpers.** Poll actor death and mailbox drainage, descriptor and socket
   state, process sets and file appearance under a generous deadline, with the state named in the
   failure. Acceptance: the HTTP handoff helper stops deriving outcomes from elapsed time.

### Wave 2: convert by helper, not by file

7. **Package runner: 98 scaling sites** (`cluster.package-runner.scaling`). Convert the timed
   helpers and their callers to counted growth, which makes this the single largest lever in the tree.
8. **Stdlib: 248 scaling sites** (`cluster.stdlib.scaling`), with two-stage judging for hostile
   and fuzz paths and the argument-order fix in the TSDB and Arrow helpers. Hostile or fuzz scaling
   totals 67 (`cluster.hostile-or-fuzz-path.scaling`), and 14 of those sit outside stdlib
   (`cluster.hostile-or-fuzz-outside-stdlib.scaling`), so the two-stage helper has to be shared
   rather than stdlib-local.
9. **ML: 197 scaling sites** (`cluster.ml.scaling`). One counter-based helper in place of the
   repeated linear-time helpers, plus runtime counters for leak and growth rows that read resident
   memory today.
10. **Compiler, tooling and browser: 227 scaling sites**
    (`cluster.compiler-tooling-or-browser.scaling`). Pass counters where fuel can't see the work, and
    a common node, rule, selector and byte counter for browser regressions.
11. **Actor and web promptness clusters.** ACR holds 334 (`cluster.acr.promptness`), MVC 78
    (`cluster.mvc.promptness`), web 74 (`cluster.web.promptness`), crypto 54
    (`cluster.crypto.promptness`) and the database suites 28 (`cluster.db.promptness`). Kill and
    cleanup, cache and live registry, TLS sockets and distributed process sets come first, since each
    helper retires a table. Timer lateness stays timed and moves to Wave 3.
12. **ML promptness: 111 sites** (`cluster.ml.promptness`). Virtual clocks and readiness handshakes
    where the probes already support them, with the real clock left as a hang guard.
13. **The tails the big clusters don't cover: 161 scaling and 102 promptness sites**
    (`cluster.other.scaling`, `cluster.other.promptness`). Actor scaling is the largest piece of
    the first tail, and touch, telemetry, multi-target and OS suites make up much of the second.
    These sites don't need new machinery, since the Wave 1 counters and wait helpers already say
    what they claim; they need naming so Wave 2 can't finish by arithmetic while leaving them
    timed.

### Wave 3: genuine time, once the data exists

14. **Move hosted genuine gates to a quiet shard or into Perf Guard: 217 sites**
    (`genuine.default-or-alone`). That's the 190 that run by default (`genuine.gate.default`) plus the 27 (`genuine.gate.alone`) that already run
    alone, because running alone on a hosted runner doesn't make the machine quiet; the 19 non-RSS alone sites (`genuine.alone-non-rss`) need distributions just as much. Bounds come from Wave 0 distributions and planted
    regressions, and an unquiet host makes a measurement invalid rather than green.
15. **Resident-memory trim, reclaim and cold footprint: 73 sites** (`rss.genuine`). Medians over
    fresh processes, absolute guards sized from hosted samples, and a probe that separates trim from
    allocator reuse.
16. **Hardware and opt-in benches: 79 genuine sites** (`genuine.hardware-or-opt-in`). Size GPU and
    SIMD gates from device distributions, and keep wide-path clusters behind a bench variable the way
    their peers already are. Zero-stall sweeps need a stall budget derived from data or a different
    statistic, since zero over many samples isn't a bound anyone measured.
17. **Constant-time statistics: 8 sites** (`kind.constant-time`). Idle pinned CPUs, a family-wise
    account across trials, and a replacement for the ratio of minima.

### Wave 4: ratchet

18. **Retire alone lists and native budgets that counters now cover, and tighten the registry.**
    Serialization that only protected a converted check is CI time spent for nothing, though the
    recorded data should show that before anyone removes it. The hygiene gate keeps the class from
    growing back.

## Guardrails

- A screen isn't a verdict. Any stage that selects candidates by one wall sample has to hand every
  suspect to the deterministic stage, and the planted case pairs a real regression with a noisier
  safe one.
- A registry row isn't evidence about its own mechanism. Read the source first, since a crowd can
  scan or block, a ratio can price growth or speedup, and a memory-sounding bound can be a clock.
- A conversion isn't done until a planted regression fails it. Counters can price the wrong work
  very precisely, and the splay check's disabled-rotation mutant is the standard to copy.
- Never set a bound from a round number, a local run, or a single hosted run. If the good and bad
  distributions overlap on that host class, say the check can't gate there.
- Don't retry a whole run to hide noise. Retries destroy the variance data and turn a tail into a
  coin flip.
- Keep process startup out of a window that claims to price library work, or say clearly that
  startup is part of the property.
- Verify effective CPU affinity before calling any timing pinned, since a host can report success
  without restricting the mask.
- Removing serialization and removing a native budget both need evidence. They belong in their own
  tickets with data attached, not as cleanup inside a conversion.

## Method and Limits

The registry comes from a static review of clock reads, `clock_gettime` wrappers, child-reported
timings, resident-memory readers, sleep sites, and embedded JavaScript, C, shell and Python clocks.
Candidates were classified under one set of rules, conditional
serialization was normalized to the strict reading, and sites were sampled against the source to
check that the rules held across domains. This is a starting inventory, not a proved
classification of all 2,008 sites (`sites`). Review kept finding rows whose mechanism a sampled
reading had misjudged, so a conversion builder has to verify the mechanism in source before
trusting a row's shape or note, and fix the row when the source disagrees. The census script then requires each site's exact bound to
sit inside its anchored lines, so the inventory can't quietly drift away from the tree it
describes, and a bound edited under a stale anchor fails instead of passing on a neighbouring
line's hash.

Static reading has limits worth naming:

- A helper can still hide a bound behind a tuple, a callback, generated source, or a child that
  reports only success. Read 2,008 as a well-supported census rather than a proof that no site was
  missed (`sites`), and note that the hygiene ticket exists partly to keep it current.
- The census didn't run the suites, so it can't estimate current flake rates or say which loose
  bounds hosted runners actually approach. That's what Wave 0 is for.
- The boundary between a harness deadline and a timing assertion isn't mechanical. The review used
  the caller's budget and the property being proved rather than a millisecond cutoff, so a
  multi-second election limit can count while a similar receive deadline doesn't.
- Table expansions are approximate where conditional modes or generated cases decide the final
  number. A few actor sleeps might also be causally safe because a synchronous query lands in the
  same mailbox after the mutation, and a maintainer with mailbox diagrams could retire those
  without changing tests.
- Anchor drift is a review prompt, not a verdict. Lines can move because unrelated code grew above
  them, so whoever updates the registry should recheck the site rather than only refreshing its
  hash; the bound check at least keeps a refreshed hash from landing on lines that no longer
  judge anything.
