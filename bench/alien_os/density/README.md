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

Run from the repository root on x86-64 Linux with `build/alien`, `build/alien-compiler`, `build/alien-run` and `build/alien-ir-verify` available. CPUs `36-39` must be in the effective affinity mask by default (set `ALIEN_DENSITY_CPU_BASE=N` to pin to `N..N+3`, with single-worker handoffs on CPU `N`). Set these CPUs aside for the run; both single-worker handoff arms use only the base CPU. GCC, GNU binutils and Linux KVM headers build the native controls and guest; Go builds the goroutine control. Missing optional tools and unavailable KVM are reported as `[SKIP]`. There is no emulated or simulated substitute for `/dev/kvm`. Existing tools that fail a build, bad workload output and timeouts are errors, not skips.

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
systemd-run --user --scope --quiet -p MemoryMax=2048M -p TasksMax=1400 -- \
  timeout -k 5 380 taskset -c 36-39 ./bench/alien_os/run_density_bench.aln "$WORK" 11
```

`systemd-run` is an optional way to cap aggregate memory and tasks. Use an equivalent cap if needed. Allow at least 1,000 additional processes or threads and over 1,000 open descriptors in the Linux coordinator. The runner caps address space per process, bounds subprocess time, and writes the JSON and a chart generated from those same medians to `WORK/results/` together. A compact run uses `3` rounds. The runner discards one complete warm-up round per workload, rotates the starting arm, and launches a fresh process per sample. The affinity is verified in Linux; it does not prove host exclusivity or physical vCPU placement. JSON preserves every retained sample and reports public tool and CPU metadata.

## Equal-width ACR and Go

The [software-only comparison](run_acr_go.aln) accepts the main suite's binaries or a separately built pair. The runner defaults to CPU `0` for one worker and `0-3` for four. `--cpu-base N` selects `N` and `N` through `N+3` instead. It rejects an unavailable or narrowed mask and records the verified affinity. The W9-2 matrix used CPU `28` and CPUs `28-31` for the two widths:

```sh
BIN=$(mktemp -d)
SRC=bench/alien_os/density
taskset -c 28-31 ./build/alien --acr -O2 --caps actors,io,fs --lib-dir lib \
  --file "$SRC/actors.aln" --out-elf "$BIN/density-acr"
taskset -c 28-31 env CGO_ENABLED=0 GOTOOLCHAIN=local GOENV=off GOFLAGS= GOWORK=off \
  go build -o "$BIN/baseline-go" "$SRC/baseline.go"
timeout -k 5 120 taskset -c 28-31 ./build/alien-run "$SRC/run_acr_go.aln" \
  "$BIN/density-acr" "$BIN/baseline-go" 11 --cpu-base 28 > "$BIN/acr_go_results.json"
```

The executable arguments must be absolute paths without `=`. Use four consecutive available CPUs and change both `taskset` and `--cpu-base` if needed. To run only the input and sample checks, pass `--self-test` instead.

- **Defaults:** Set only scheduler width (`ALIEN_ACR_WORKERS` or `GOMAXPROCS`). Default ACR workers may steal and migrate shards. `--allow-migration` records how many distinct shard threads the two probes actually saw without enforcing locality. A four-worker configuration need not use all four threads in a given sweep. Per-shard protocol and checksum checks are unchanged.
- **Tuned ACR:** `ALIEN_ACR_TC_CACHE=0` (compact) or `1024` (hot). The reduction budget (`ALIEN_ACR_BUDGET`) is `200`, except four-worker compact handoffs use `16` to preempt the grant sender sooner. Only the tuned four-worker handoffs use `ALIEN_ACR_WORK_STEAL=0` and require four distinct, stable shard threads at the probes. The full-batch coordinator leaves stealing on so other workers can help with its run queue.
- **Tuned Go:** `GOGC=off` is measured alongside unmodified Go at both widths. It changes only the GC setting, not the channels, checks, or barrier. Compare against Go defaults as well; turning off GC is not inherently an improvement.

READY measures each implementation's launch, not `exec` to READY or a matched spawn microbenchmark. Full-batch and one-worker handoff ACR start inside the green coordinator after scheduler initialization. Four-worker handoff ACR starts in native main before its first spawn. Go starts after Go runtime startup. In the four-worker handoff, ACR installs grants asynchronously and drains READY in windows of 32 per shard. Go sends unbuffered grants and waits on each endpoint's READY before proceeding in that shard. The launch pacing differs; the timed handoff sweeps still use the same one-in-flight limit per shard and the same checks. In the separate full batch, ACR installs checked grants while the Go channel control sends phase tokens without grant installation.

### W9-2 pinned rerun

The [equal-width matrix](acr_go_results.json) was measured on `3108207b0`, which includes ACR Wave 12D. It retains 220 samples (11 rounds per profile and workload), with exact flags, matched-sweep checksums, placement probes, and executable fingerprints. Both runtimes used the same CPU mask at each width. This is a different CPU slot from W8-5, so the before/after medians are not a paired attribution test.

- **Compact PSS:** Full batch fell from 2,256 to 1,760 KiB at one worker and from 3,016 to 2,472 KiB at four (22% and 18%). Matched handoff fell from 2,256 to 1,504 KiB at one worker but rose from 2,660 to 2,944 KiB at four. Go default used 1.83x to 3.39x the compact ACR PSS across these four rows. These are whole-process READY snapshots, not bytes per parked image.
- **READY:** Compact ACR led default Go by 1.33x and 1.06x in the full batch at one and four workers, and by 1.51x in the one-worker handoff. Default Go led compact ACR at four-worker handoff (1.308 vs 1.346 ms). Hot four-worker full-batch READY fell 5.1% from W8-5 (11.034 to 10.473 ms) but still trailed Go's 1.634 ms. The full-batch coordinator is a green actor, so its fan-in does not take the native-main lane.
- **Sweep:** Hot ACR beat the faster Go profile by 1.20x and 1.75x on the matched handoffs. Default ACR was fastest at one-worker full batch (0.307 vs the fastest Go profile's 0.416 ms, 1.36x). **Default Go still won the four-worker full batch**, 0.512 ms vs 0.684 ms for default ACR and 0.737 ms for hot ACR. Default ACR's four-worker handoff saw two to four distinct shard threads before warmup and three to four after the sweep; its 0.544 ms median trailed both Go profiles. No ACR profile won all three metrics at once.

A separate 21-round `perf stat` comparison found hot ACR took 45.97 ms of total CPU time, 37.27M user cycles and 6,447 minor faults per four-worker batch, vs 18.12 ms, 20.00M cycles and 1,220 faults for default Go. Hot ACR retired fewer user instructions (11.14M vs 13.53M). These counters include setup and teardown, not just the timed sweep.

A separate 30-round probe split the timed sweep after the last send. Hot ACR spent **0.681 ms dispatching and 0.062 ms draining**, vs **0.286 and 0.241 ms** for default Go (separate phase medians). Default ACR dispatched in 0.489 ms and drained in 0.200 ms. The gap was in dispatch, not reply draining. ACR's single green coordinator routes and wakes 1,000 distinct PIDs; Go uses per-endpoint channels. Dispatch overlaps receiver execution, so this does not isolate individual lookup, queue, or wake costs.

The historical main-suite JSON and charts above are separate from this software-only matrix. A fresh two-arm spot-check ran just the unchanged `density_1000` KVM and Linux binaries on CPUs `28-31` (seven retained pairs, one warm-up pair). Real KVM reached READY in **25.28 ms vs 142.88 ms** for Linux (5.65x), with **24,343 vs 6,776 KiB PSS**. All seven KVM samples reported pre-faulting on and 3,001 domain CR3 loads. KVM was single-vCPU and serial in the sweep; Linux was batched. Their PSS excludes different kernel costs, as described below.

<details>
<summary>Median READY / PSS / sweep (ms / KiB / ms)</summary>

**Matched handoffs**

| Profile | 1 worker | 4 workers |
| --- | --- | --- |
| ACR default | 5.430 / 17224 / 0.366 | 10.779 / 17448 / 0.544 |
| Go default | 1.485 / 5092 / 0.427 | 1.308 / 5384 / 0.388 |
| ACR compact | 0.984 / 1504 / 1.644 | 1.346 / 2944 / 1.187 |
| ACR hot | 5.412 / 17224 / 0.357 | 10.256 / 17696 / 0.218 |
| Go `GOGC=off` | 1.491 / 5092 / 0.453 | 1.365 / 5372 / 0.383 |

**Full batch**

| Profile | 1 worker | 4 workers |
| --- | --- | --- |
| ACR default | 5.006 / 17224 / 0.307 | 10.764 / 17360 / 0.684 |
| Go default | 1.382 / 5076 / 0.421 | 1.634 / 5248 / 0.512 |
| ACR compact | 1.038 / 1760 / 1.028 | 1.545 / 2472 / 0.946 |
| ACR hot | 5.178 / 17224 / 0.321 | 10.473 / 17412 / 0.737 |
| Go `GOGC=off` | 1.313 / 5084 / 0.416 | 1.677 / 5256 / 0.517 |

</details>

The trade-off is resident execution state, not reserved stack size. Default and hot ACR retain touched context, nursery and stack pages, enabling direct handoffs between attached actors. Compact ACR recycles those pages and stores a parked image, using the template-delta format when eligible. Each wake then pays to restore the receiver before it parks again. The compact sweep was slower than Go in all four comparisons.

## Isolation boundaries

| Arm | Isolation and execution |
| --- | --- |
| AlienOS L2 / ACR | Capability-scoped prototype in one Linux process. One ACR scheduler worker for the original controls; one or four workers for the matched sweeps. Actor-local state and fixed PID routes, with application-level grant/epoch checks. The pure RPC admission and transform leaves pass strict unprivileged MIR verification; the actor pipeline and runtime are not a certified end-to-end Verified-MIR SIP. |
| AlienOS L1 / KVM | Hardware MMU CR3. A single real KVM VM and one vCPU serialize ring-3 domains behind distinct four-level x86-64 roots. Supervisor boot paging unmaps physical NULL page 0, maps guest text/rodata read-only executable (W^X), and marks supervisor data, stacks, RPC buffers, and the 24 MiB domain heap non-executable. The shared user instruction page is read-only, private state and stack are writable and NX, and the kernel identity map is supervisor-only. A ring-3 read probe verifies a permission page fault. Checked Typed Alien-S allocates guest frames, writes actual per-domain PTEs (`k4_write_pte` checks alignment, non-null present frames `< K4_RAM`, and `P/W/U/NX` flags, allowing non-leaf directory pointers `PML4E`/`PDPTE`/`PDE` to clear `NX` while `build_domain` and host `READY` walks verify leaf W^X across all 1,000 domains), and issues/revokes capability records; all 9 K4 Typed Alien-S leaves pass `alien-ir-verify --strict-unpriv` on both x86-64 and AArch64 at build time. Freestanding C and assembly handle boot, traps, scheduling and application transport. The timed launch batches writable backing for the active guest ranges. Where supported, `KVM_PRE_FAULT_MEMORY` avoids the per-page nested faults. Every density sample reports `prefault`: `on` means all nested pre-fault requests completed, `unsupported` means the feature was unavailable, and `partial` means the kernel did not complete all requests. Guest pages without a prepared nested mapping fault in on demand. Recycled domain pages are still scrubbed and checked. |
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
