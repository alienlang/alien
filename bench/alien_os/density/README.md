# AlienOS density, RPC and fault recovery

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-den-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-den-1-light.svg"><img src="../../../docs/assets/bench/os-den-1-light.svg" alt="AlienOS: 1,000 Domains Launch Time" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-den-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-den-2-light.svg"><img src="../../../docs/assets/bench/os-den-2-light.svg" alt="AlienOS: 1,000 Domains Live PSS Footprint" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-den-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-den-3-light.svg"><img src="../../../docs/assets/bench/os-den-3-light.svg" alt="AlienOS: 50k 4-Stage RPC Throughput" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-den-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-den-4-light.svg"><img src="../../../docs/assets/bench/os-den-4-light.svg" alt="AlienOS: 100-Domain Fault Storm Recovery" width="390"></picture>
</p>

[Raw rounds and measurements](../density_results.json) · [Full chart](../../../docs/assets/bench-os-density.svg) · [Runner](../run_density_bench.aln) · [AlienOS design](../../../docs/ALIEN-OS-DESIGN.md)

The linked parent JSON and chart are the W7-6b snapshot (`f2bfcb2e9`), captured before W8-5 introduced 32-endpoint ACR launch windows and direct `fd-pread` PSS sampling. In that historical run, matched sweeps took **0.272 ms ACR vs 0.433 ms Go** with one worker, and **0.230 ms vs 0.325 ms** with four. Go reached READY faster and used lower PSS than the cached ACR profile. Go also won the separate full-batch sweep, which used one ACR worker versus four Go workers. Hardware KVM reached READY in **23.73 ms** vs **146.12 ms** for Linux processes. KVM then ran a `serial/1` sweep while Linux ran a `batched/1000` sweep. All 11 KVM rounds reported `prefault=on`.

The [equal-width comparison](#equal-width-acr-and-go) below repeats both sweep shapes with default and tuned settings.

## Reproduce

Run from the repository root on x86-64 Linux with `build/alien`, `build/alien-compiler`, `build/alien-run` and `build/alien-ir-verify` available. CPUs `36-39` must be in the effective affinity mask. Set these CPUs aside for the run; both single-worker handoff arms use only CPU `36`. GCC, GNU binutils and Linux KVM headers build the native controls and guest; Go builds the goroutine control. Missing optional tools and unavailable KVM are reported as `[SKIP]`. There is no emulated or simulated substitute for `/dev/kvm`. Existing tools that fail a build, bad workload output and timeouts are errors, not skips.

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
systemd-run --user --scope --quiet -p MemoryMax=2048M -p TasksMax=1400 -- \
  timeout -k 5 380 taskset -c 36-39 ./bench/alien_os/run_density_bench.aln "$WORK" 11
```

`systemd-run` is an optional way to cap aggregate memory and tasks. Use an equivalent cap if needed. Allow at least 1,000 additional processes or threads and over 1,000 open descriptors in the Linux coordinator. The runner caps address space per process, bounds subprocess time, and writes the JSON and a chart generated from those same medians to `WORK/results/` together. A compact run uses `3` rounds. The runner discards one complete warm-up round per workload, rotates the starting arm, and launches a fresh process per sample. The affinity is verified in Linux; it does not prove host exclusivity or physical vCPU placement. JSON preserves every retained sample and reports public tool and CPU metadata.

## Equal-width ACR and Go

Run the [software-only comparison](run_acr_go.aln) on the binaries from the main runner, without rebuilding or patching Go. The runner defaults to CPU `0` for one worker and `0-3` for four. `--cpu-base N` selects `N` and `N` through `N+3` instead. It rejects an unavailable or narrowed mask and records the verified affinity in the result. Set aside four consecutive CPUs allowed by your cpuset. To reproduce the published CPU placement, use `--cpu-base 36`:

```sh
set -- "$WORK"/density-build.*
test "$#" -eq 1 && test -x "$1/density-acr" && test -x "$1/baseline-go" &&
  timeout -k 5 120 taskset -c 36-39 ./bench/alien_os/density/run_acr_go.aln \
    "$1/density-acr" "$1/baseline-go" 11 --cpu-base 36 > "$WORK/acr_go_results.json"
```

The executable arguments must be absolute paths without `=`. To run only the input and sample checks, pass `--self-test` instead. On hosts without CPUs `36-39`, you can build the software pair without the main runner:

```sh
export PATH="$PWD/build:$PATH"
BIN=$(mktemp -d)
SRC=bench/alien_os/density
build/alien --acr -O2 --caps actors,io,fs --lib-dir lib --file "$SRC/actors.aln" --out-elf "$BIN/density-acr"
CGO_ENABLED=0 GOTOOLCHAIN=local GOENV=off GOFLAGS= GOWORK=off go build -o "$BIN/baseline-go" "$SRC/baseline.go"
```

Use these two binaries in the comparison command and replace both `taskset` and `--cpu-base` values with your chosen range and its first CPU.

- **Defaults:** Set only scheduler width (`ALIEN_ACR_WORKERS` or `GOMAXPROCS`). Default ACR workers may steal and migrate shards. `--allow-migration` records how many distinct shard threads the two probes actually saw without enforcing locality. A four-worker configuration need not use all four threads in a given sweep. Per-shard protocol and checksum checks are unchanged.
- **Tuned ACR:** `ALIEN_ACR_TC_CACHE=0` (compact) or `1024` (hot). The reduction budget (`ALIEN_ACR_BUDGET`) is `200`, except four-worker compact handoffs use `16` to preempt the grant sender sooner. Only the tuned four-worker handoffs use `ALIEN_ACR_WORK_STEAL=0` and require four distinct, stable shard threads at the probes. The full-batch coordinator leaves stealing on so other workers can help with its run queue.
- **Tuned Go:** `GOGC=off` is measured alongside unmodified Go at both widths. It changes only the GC setting, not the channels, checks, or barrier. Compare against Go defaults as well; turning off GC is not inherently an improvement.

READY measures each implementation's launch, not Linux `exec` to READY or a matched spawn microbenchmark. The full-batch and one-worker handoff ACR samples start inside the green coordinator, after scheduler initialization. Four-worker handoff ACR starts in native main before its first spawn. Go starts after Go runtime startup. ACR sends grants asynchronously and, at four workers, drains readiness in windows of 32 per shard. Go uses unbuffered grants and, at four workers, waits on each endpoint's READY before proceeding to the next. This launch-pacing difference is included in READY; the timed handoff sweeps still use the same one-in-flight limit and checks.

### Pinned rerun

The [W8-5 equal-width matrix](acr_go_results.json) retains all 11 software rounds with exact flags, checksums, observed placement, and executable fingerprints. In this Genoa run, compact ACR had lower median READY and PSS than both Go profiles at both widths, with the launch-pacing difference above. Hot ACR beat both Go profiles on the matched sweeps and on the **one-worker full batch**. Go still won the **four-worker full batch**. Default four-worker ACR handoff saw three or four distinct shard threads at each probe; its sweep median was slower than Go's. No ACR profile won all three metrics at once.

The main suite keeps the original unequal software worker widths for the full-batch control; the following medians use equal widths instead. The historical main-suite JSON and charts above are separate from this software-only matrix.

<details>
<summary>Median READY / PSS / sweep (ms / KiB / ms)</summary>

**Matched handoffs**

| Profile | 1 worker | 4 workers |
| --- | --- | --- |
| ACR default | 5.457 / 17212 / 0.371 | 11.114 / 17364 / 0.414 |
| Go default | 1.514 / 5092 / 0.424 | 1.402 / 5372 / 0.380 |
| ACR compact | 0.927 / 2256 / 1.222 | 1.336 / 2660 / 1.055 |
| ACR hot | 5.538 / 17216 / 0.380 | 11.082 / 17556 / 0.221 |
| Go `GOGC=off` | 1.489 / 5088 / 0.426 | 1.382 / 5372 / 0.382 |

**Full batch**

| Profile | 1 worker | 4 workers |
| --- | --- | --- |
| ACR default | 5.368 / 17212 / 0.341 | 9.952 / 17400 / 0.777 |
| Go default | 1.407 / 5080 / 0.414 | 1.655 / 5244 / 0.572 |
| ACR compact | 0.906 / 2256 / 0.797 | 1.462 / 3016 / 0.955 |
| ACR hot | 5.318 / 17212 / 0.327 | 11.034 / 17400 / 0.768 |
| Go `GOGC=off` | 1.472 / 5080 / 0.420 | 1.685 / 5296 / 0.543 |

</details>

The trade-off is resident execution state, not reserved stack size. The default cache leaves each actor's touched context, nursery and stack pages resident, and allows the scheduler to hand off directly between attached actors. Compact ACR saves a small parked image and recycles those pages. Its READY phase faults fewer pages, but each ping then pays to restore and park the receiver.

## Isolation boundaries

| Arm | Isolation and execution |
| --- | --- |
| AlienOS L2 / ACR | Capability-scoped prototype in one Linux process. One ACR scheduler worker for the original controls; one or four workers for the matched sweeps. Actor-local state and fixed PID routes, with application-level grant/epoch checks. The pure RPC admission and transform leaves pass strict unprivileged MIR verification; the actor pipeline and runtime are not a certified end-to-end Verified-MIR SIP. |
| AlienOS L1 / KVM | Hardware MMU CR3. A single real KVM VM and one vCPU serialize ring-3 domains behind distinct four-level x86-64 roots. The shared user instruction page is read-only, private state and stack are writable and NX, and the kernel identity map is supervisor-only. A ring-3 read probe verifies a permission page fault. Checked Typed Alien-S allocates guest frames, writes actual per-domain PTEs, and issues/revokes capability records. Freestanding C and assembly handle boot, traps, scheduling and application transport. The timed launch batches writable backing for the active guest ranges. Where supported, `KVM_PRE_FAULT_MEMORY` avoids the per-page nested faults. Every density sample reports `prefault`: `on` means all nested pre-fault requests completed, `unsupported` means the feature was unavailable, and `partial` means the kernel did not complete all requests. Guest pages without a prepared nested mapping fault in on demand. Recycled domain pages are still scrubbed and checked. |
| Linux | Linux OS Process. Density and storm use 1,000 `posix_spawn`-launched workers (a freestanding static C executable, no libc), and a separate coordinator. RPC is four OS processes including the client, with directed `AF_UNIX` notifications over a `memfd`-backed payload ring. |
| Go | Shared-AS Goroutine. Standard goroutines and channels. The runner sets `GOMAXPROCS=1` or `4` for the matched sweeps and `4` for the original controls. No process or VM isolation. |
| C pthreads | Shared-AS Thread. Pthreads with a handoff mailbox (futex-based rendezvous) and 64 KiB reserved stacks for density. No process or VM isolation. |

The test checks protocol outcomes, not adversarial safety of the whole runtime. In particular, ACR benchmark grants are integer tags held on trusted routes, not unforgeable tokens for arbitrary code running in the same address space. Linux uses descriptor/PID lifecycle and application checks rather than an AlienOS CapSlot table. The KVM arm has hardware page protection but is not a booted general-purpose OS.

## Workloads

- **`density_1000`**: Measure launch from before workload resource creation through 1,000 distinct readiness checks. KVM also includes VM creation and entry. Take the live memory snapshot at that barrier while all workers remain alive, then warm one full ping sweep and time the next full sweep. ACR, Linux, Go and pthreads use **batched** sweeps: dispatch to all 1,000 peers before draining any replies. This is offered concurrency; a Go or pthread send can block until the peer accepts it. KVM uses a **serial** sweep on its single vCPU with one request in flight. JSON and the chart label the difference; the sweep times are not equal-concurrency latency comparisons. At READY, outside launch and sweep timing, the stopped VMM checks vCPU paging state and walks all 1,000 distinct roots, permissions and private frames. KVM counts 3,001 domain CR3 loads: one protection probe, 1,000 readiness checks, 1,000 warm pings and 1,000 timed pings. Returns to the supervisor CR3 are not counted. Linux sums exact `Pss:` and `Rss:` values from all live workers and the coordinator. PSS apportions resident shared pages; RSS can count them repeatedly. Single-process arms read their own `smaps_rollup`. Per-domain KiB divides the full total, including the coordinator, by 1,000. Linux PSS/RSS exclude `VmPTE` (kernel page-table memory), kernel stacks, and other kernel allocations. The VMM PSS/RSS include resident guest page-table frames because they are userspace-backed, but do not include all host kernel or KVM memory. Separately reported `mincore`-resident guest backing (THP disabled) is already part of the VMM footprint and must not be added to it.
- **`rpc_pipeline`**: Client, Router/CapAuth, Worker, KV, then back to Client. A bad grant (18) must be denied without writing KV. Measure 50,000 ordered requests with grant 17 and one request in flight. For sequence `i` the worker applies eight rounds of `x = (33*x + 17) & 1048575` starting at `i`. KV uses `(i-1) & 255`, reads the previous value (initially zero), writes `x`, and replies with `x + (previous << 20)`. The client verifies every reply against an independent affine oracle and every arm must return checksum `27347974960210088`. Quantiles are nearest-rank; checking all responses and sorting occur after the timer. Each throughput median is derived from median elapsed wall time, not the reciprocal of a percentile. KVM uses guest TSC deltas converted with `KVM_GET_TSC_KHZ`; host-side arms use monotonic clocks. This is closed-loop throughput, not throughput at maximum concurrency.
- **`fault_storm_100`**: Queue 100 faults against a warm 1,000-endpoint population before replacement; require a response from each of 900 untouched endpoints and a successful post-ready health check from each of 100 replacements. This is one healthy sweep during the recovery window, not steady external load or 100 physical cores faulting at once. ACR uses the actual one-for-one supervisor, requires fresh PIDs, and verifies stale generation denial. It selectively receives generation- and phase-tagged replies throughout the storm to keep supervisor notices distinct, and splits healthy traffic around replacement registration. KVM validates ring-3 `#UD`, revokes stale capabilities, retires and scrubs all four page-table frames plus private state and stack, and rebuilds the complete hierarchy from reclaimed frames of a different retired domain. The reported time sums the teardown and recovery phases. A redundant zero scan between those phases is not timed; detaching, writing zeros, allocating and rebuilding are timed. KVM serves nine distinct healthy peers per replacement. Linux sends all `SIGKILL`s first. Per replacement, it dispatches to nine distinct healthy workers, closes the stale descriptor, verifies the killed status, spawns and checks the new READY, and drains the nine healthy replies before verifying the replacement's final health reply. It does not pretend to expose AlienOS capabilities. Go and pthreads have no isolated fault-storm row.

- **`density_matched_1` and `density_matched_4`**: Both runtimes start 1,000 distinct workers, install a generation-1 grant at each endpoint and wait for all readiness replies. They warm one complete sweep and time a second. One shard owns all 1,000 endpoints at width one; four live shards of 250 endpoints run at width four. Every shard has one ping in flight, validates the exact endpoint and phase token, and contributes to the global checksum `9716500` (the sum of tokens `9217..10216`). The coordinator releases all shards for a phase before waiting for their results. These are matched handoff measurements, not replacements for the full-batch density control. As with the original density control, PSS is snapshotted at the readiness barrier.

The main runner still uses `ALIEN_ACR_TC_CACHE=0` for full-batch ACR and `1024` for RPC, storm and matched ACR. The matched arms set `ALIEN_ACR_BUDGET=200`, and the four-worker arm uses native-main fan-out and disables stealing. Each ACR shard installs grants in windows of 32 so it can start multiple endpoints before draining READY without flooding the local run queue. It validates every READY token in the window, including duplicates and phase errors. The first placement probe reports with the warmup checksum; both probes are outside the timed sweep. The PSS snapshot reads `smaps_rollup` directly instead of starting a dirty-I/O pool for that one read. This does not change any endpoint's stack, nursery, state or lifetime. None of these controls equates the isolation guarantees of the implementations.
