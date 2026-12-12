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

The [software-only comparison](run_acr_go.aln) accepts the main suite's binaries or a separately built pair. The runner defaults to CPU `0` for one worker and `0-3` for four. `--cpu-base N` selects `N` and `N` through `N+3` instead. It rejects an unavailable or narrowed mask and records the verified affinity. For example, the W9-2 matrix used CPU `28` and CPUs `28-31` for the two widths:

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

### Equal-width pinned rerun

The [equal-width matrix](acr_go_results.json) retains 220 samples (11 rounds per profile and workload, plus 1 discarded warmup round per workload) pinned to CPU `66` (1-worker arms) and CPUs `66-69` (4-worker arms) on an AMD EPYC-Genoa host (Linux 6.16.1; `run_acr_go.aln` recorded `/proc/loadavg` `20.65 26.19 32.03` before and `19.95 25.95 31.92` after), with exact flags, matched-sweep checksums, placement probes, and executable fingerprints. Both runtimes used the same CPU mask at each width. All headline ratios below compare against the **fastest Go profile** on each row, with both `Go default` and `Go GOGC=off` medians listed explicitly.

- **Compact PSS:** Compact ACR uses **1,512 KiB** (1w) and **2,636 KiB** (4w) on `density_1000`, and **1,508 KiB** (1w) and **2,924 KiB** (4w) on matched handoffs. Even against the smaller Go profile on each row (`5,080` to `5,392 KiB`), Go uses **1.84x to 3.37x** as much READY PSS (Go default `5,080` to `5,408 KiB`, `1.85x` to `3.38x`; Go `GOGC=off` `5,080` to `5,392 KiB`, `1.84x` to `3.37x`). These are whole-process READY snapshots, not bytes per parked image.
- **READY:** Compact ACR leads the fastest Go profile on all 4 workloads:
  - 1-worker full batch (`density_1000`): **0.809 ms** vs fastest Go **1.628 ms** (`Go GOGC=off`, **2.01x** faster; `Go default` **1.685 ms**, **2.08x**).
  - 4-worker full batch (`density_1000`): **1.039 ms** vs fastest Go **1.562 ms** (`Go default`, **1.50x** faster; `Go GOGC=off` **1.583 ms**, **1.52x**).
  - 1-worker matched handoff (`density_matched_1`): **0.756 ms** vs fastest Go **1.595 ms** (`Go GOGC=off`, **2.11x** faster; `Go default` **1.624 ms**, **2.15x**).
  - 4-worker matched handoff (`density_matched_4`): **1.200 ms** vs fastest Go **1.442 ms** (`Go default`, **1.20x** faster; `Go GOGC=off` **1.461 ms**, **1.22x**).
  - Default and hot ACR retain resident actor pages and trail Go on READY launch (`2.698` to `5.068 ms`).
- **Sweep:**
  - 1-worker full batch (`density_1000`): hot ACR wins at **0.235 ms** (Q1..Q3 `[0.233..0.243] ms`, **1.49x** faster than fastest Go `Go GOGC=off` **0.350 ms** Q1..Q3 `[0.341..0.434] ms`; `Go default` **0.367 ms**, **1.56x**; default ACR **0.270 ms**, **1.29x** vs fastest Go).
  - 4-worker full batch (`density_1000`): default ACR wins at **0.201 ms** (Q1..Q3 `[0.190..0.210] ms`, **1.17x** faster than fastest Go `Go GOGC=off` **0.235 ms** Q1..Q3 `[0.219..0.252] ms`; `Go default` **0.249 ms**, **1.24x**; hot ACR **0.239 ms**, within 1.6% of `Go GOGC=off`; compact ACR **0.549 ms**), with disjoint Q1..Q3 intervals.
  - 1-worker matched handoff (`density_matched_1`): hot ACR wins at **0.321 ms** (Q1..Q3 `[0.308..0.333] ms`, **1.29x** faster than fastest Go `Go default` **0.415 ms** Q1..Q3 `[0.384..0.450] ms`; `Go GOGC=off` **0.427 ms**, **1.33x**; default ACR **0.324 ms**, **1.28x** vs fastest Go).
  - **4-worker matched handoff (`density_matched_4`):** **Go leads on median**, **0.209 ms** (`Go GOGC=off`, Q1..Q3 `[0.195..0.234] ms`) and **0.220 ms** (`Go default`, Q1..Q3 `[0.198..0.228] ms`) vs **0.253 ms** for hot ACR (Q1..Q3 `[0.167..0.407] ms`, **1.21x** slower than fastest Go) and **0.311 ms** for default ACR (Q1..Q3 `[0.152..0.471] ms`, **1.49x** slower; compact ACR **0.978 ms**). Both 4-worker ACR profiles show wide sample spread (`0.129-0.542 ms` across the 11 rounds) on cross-core 4-shard handoffs; no single ACR profile wins all three metrics (PSS, READY, sweep) simultaneously.

In a **historical W9 21-round `perf stat` capture** (prior run, not the CPU 66-69 capture above), hot ACR took 45.97 ms of total CPU time, 37.27M user cycles and 6,447 minor faults per four-worker batch, vs 18.12 ms, 20.00M cycles and 1,220 faults for default Go. Hot ACR retired fewer user instructions (11.14M vs 13.53M). These counters include setup and teardown, not just the timed sweep.

In a **historical W9 30-round dispatch/drain probe** (prior run), splitting the timed sweep after the last send showed hot ACR spent **0.681 ms dispatching and 0.062 ms draining**, vs **0.286 and 0.241 ms** for default Go (separate phase medians). Default ACR dispatched in 0.489 ms and drained in 0.200 ms. The gap was in dispatch, not reply draining. ACR's single green coordinator routes and wakes 1,000 distinct PIDs; Go uses per-endpoint channels. Dispatch overlaps receiver execution, so this does not isolate individual lookup, queue, or wake costs.

The historical main-suite JSON ([`../density_results.json`](../density_results.json)) and SVG charts above (`docs/assets/bench/os-den-{1..4}-{light,dark}.svg` and `docs/assets/bench-os-density.svg`) are separate from this software-only matrix and were **not** regenerated for the post-hardening rerun below (they remain the historical W7-6b snapshot). In an **uncommitted local 11-round verification run** on AMD EPYC Genoa nested KVM (`ALIEN_DENSITY_CPU_BASE=16`: CPUs `16-19` for `density_1000`, `rpc_pipeline`, `fault_storm_100`, and `density_matched_4`; single CPU `16` for `density_matched_1`; `host_loadavg_before = "9.98 7.19 6.45"` to `host_loadavg_after = "8.06 7.10 6.46"`, vs a matched pre-optimization 7-round baseline on the same CPUs `16-19` measured at ~6-8 1-minute host loadavg) after switching KVM Ring-3 transitions from `IRETQ`/`INT 0x80` to canonical/page-pinned `SYSRETQ`/`SYSCALL` (with `cld; rep stosq` frame scrubbing, `IA32_FMASK = 0x57700`, host `KVM_GET_MSRS` SYSCALL/SYSENTER attestation, pass-by-pointer supervisor dispatch, and build-time ELF64 PHDR W^X + fail-closed 9/9 MIR export-parity gates):

- **AlienOS L1 / KVM (Hardware MMU CR3, 1 vCPU on CPUs `16-19`)**: **293,941 req/s** on 50k 4-stage RPC (`p50 = 3.22 us`, `p99 = 3.75 us`; up **+19.6%** from `245,667 req/s` / `p50 = 3.96 us` / `p99 = 4.64 us` before optimization on the same CPUs, and **9.13x** Linux `32,182 req/s` / **10.76x** C pthreads `27,321 req/s`; for context, shared-AS Go at `GOMAXPROCS=4` ran `1,218,734 req/s` at `p50 = 0.63 us`, `p99 = 3.76 us` without hardware CR3 isolation), **0.825 ms** 1,000-domain `serial/1` ping sweep (**-14.2%** vs `0.962 ms` before; **6.48x** faster than Linux `batched/1000` `5.342 ms`), **1.855 ms** 100-domain fault-storm recovery (**-6.4%** vs `1.982 ms` before; **15.6x** faster than Linux `29.001 ms`), and **26.27 ms** READY launch (`24,358 KiB` PSS, `24,192 KiB` guest resident, `3,001` CR3 loads, `11/11` `prefault=on`; **4.61x** faster than Linux `121.08 ms`). Phase profiling isolated **~15.0 ms** of KVM READY launch to first-touch nested-KVM L0 shadow-NPT faults across the 6,000 4 KiB domain pages (`MADV_NOHUGEPAGE`), vs `0.64 ms` on a warm second read and `0.045 ms` in `build_domain`: nested-KVM first-touch NPT overhead rather than guest code overhead.
- **AlienOS L2 / ACR (uncommitted local verification)**: **1.071 ms** READY launch and **1,504 KiB** (`1.47 MiB`) live PSS on `density_1000` (1 worker, `TC_CACHE=0`, CPUs `16-19`: **1.49x** faster launch and **3.48x** lower PSS than Go `GOMAXPROCS=4` at `1.594 ms` / `5,236 KiB`), **2,640,664 req/s** on 4-stage RPC (1 worker, `TC_CACHE=1024`, CPUs `16-19`: `p50 = 0.331 us`, `p99 = 0.421 us`; **2.17x** Go `1,218,734 req/s`), **1.145 ms** fault-storm recovery (1 worker, `TC_CACHE=1024`, CPUs `16-19`; **25.3x** faster than Linux `29.001 ms`), and matched handoff sweeps of **0.305 ms** (1 worker on CPU `16`, `TC_CACHE=1024`, vs Go `GOMAXPROCS=1` `0.461 ms`, **1.51x**) and **0.211 ms** (4 workers on CPUs `16-19`, `TC_CACHE=1024`, vs Go `GOMAXPROCS=4` `0.309 ms`, **1.46x**).

<details>
<summary>Median READY / PSS / sweep (ms / KiB / ms, CPUs 66 and 66-69)</summary>

**Matched handoffs**

- **ACR default:**
  - **1 worker:** 5.000 / 17224 / 0.324
  - **4 workers:** 3.012 / 17500 / 0.311
- **Go default:**
  - **1 worker:** 1.624 / 5092 / 0.415
  - **4 workers:** 1.442 / 5408 / 0.220
- **ACR compact:**
  - **1 worker:** 0.756 / 1508 / 0.985
  - **4 workers:** 1.200 / 2924 / 0.978
- **ACR hot:**
  - **1 worker:** 4.953 / 17224 / 0.321
  - **4 workers:** 2.994 / 17440 / 0.253
- **Go `GOGC=off`:**
  - **1 worker:** 1.595 / 5088 / 0.427
  - **4 workers:** 1.461 / 5392 / 0.209

**Full batch**

- **ACR default:**
  - **1 worker:** 5.068 / 17236 / 0.270
  - **4 workers:** 2.698 / 17524 / 0.201
- **Go default:**
  - **1 worker:** 1.685 / 5080 / 0.367
  - **4 workers:** 1.562 / 5292 / 0.249
- **ACR compact:**
  - **1 worker:** 0.809 / 1512 / 0.804
  - **4 workers:** 1.039 / 2636 / 0.549
- **ACR hot:**
  - **1 worker:** 4.984 / 17236 / 0.235
  - **4 workers:** 3.045 / 17524 / 0.239
- **Go `GOGC=off`:**
  - **1 worker:** 1.628 / 5080 / 0.350
  - **4 workers:** 1.583 / 5296 / 0.235

</details>

The trade-off is resident execution state, not reserved stack size. Default and hot ACR retain touched context, nursery and stack pages, enabling direct handoffs between attached actors. Compact ACR recycles those pages and stores a parked image, using the template-delta format when eligible. Each wake then pays to restore the receiver before it parks again. The compact sweep was slower than Go in all four comparisons.

## Isolation boundaries

- **AlienOS L2 / ACR:** Capability-scoped prototype in one Linux process. One ACR scheduler worker for the original controls; one or four workers for the matched sweeps. Actor-local state and fixed PID routes, with application-level grant/epoch checks. The pure RPC admission and transform leaves pass strict unprivileged MIR verification; the actor pipeline and runtime are not a certified end-to-end Verified-MIR SIP.
- **AlienOS L1 / KVM:** Hardware MMU CR3. A single real KVM VM and one vCPU serialize ring-3 domains behind distinct four-level x86-64 roots. Supervisor boot paging unmaps physical NULL page 0, maps guest text/rodata read-only executable (W^X), and marks supervisor data, stacks, RPC buffers, and the 24 MiB domain heap non-executable. The shared user instruction page is read-only, private state and stack are writable and NX, and the kernel identity map is supervisor-only. Normal ring-3 transitions use `SYSRETQ`/`SYSCALL` (pinning target RIP and RSP to the mapped user code/stack pages to prevent CVE-2012-0217, zeroing all user GPRs, setting `IA32_FMASK = 0x57700` to clear `TF|IF|DF|IOPL|NT|RF|AC`, capturing raw CPL0 `RFLAGS` into `k4_entry_rflags` on `SYSCALL` entry before any `cld`/`clac`, disarming `CSTAR`/`SYSENTER_*` MSRs, keeping all 256 IDT gates Ring-0 only, switching to a kernel stack before `k4_unexpected_trap` on any failed `SYSCALL` validation, and enforcing a single-use `k4_saved_rsp` continuation), while all 32 architectural exception vectors (`0..31`) own dedicated IDT stubs executing unconditional `cld; clac`, verifying Ring-3 CS (`0x23`), normalizing CPL0 data/stack segments (`0x10`), and consuming single-use `k4_saved_rsp`. Host setup and guest `trap_setup` verify CPUID and enable `CR4.SMEP`, `CR4.SMAP` (both required before installing `clac`-prefixed IDT gates), and `CR4.UMIP` (conditional on host CPUID UMIP support). At `PROBE`, `WITNESS`, and `READY`, `kvm_host.c` attests `CR0.PG|WP`, `CR4.PAE|SMEP|SMAP[|UMIP]`, `EFER.SCE|LME|LMA|NXE`, `STAR`, exact `LSTAR`, `CSTAR`, `FMASK`, and `SYSENTER_*` via `KVM_GET_SREGS`/`KVM_GET_MSRS` (with poisoned readback slots) plus kernel `CS=0x08`/`SS=0x10`, and `probe`/`witness` run live Ring-3 `AC`/`DF` flag-leak witnesses (`dirty_traps=3`, `flag_leaks=0` across raw `IA32_FMASK` `SYSCALL`, `#UD`, and `#PF` plus lower guard-page preservation across `zero_page`) and, when host CPUID advertises UMIP, a live Ring-3 UMIP witness (`sgdt -> #GP`, `umip_vec=13`). Before opening `/dev/kvm`, `kvm_host.c` runs a validate-then-copy ELF64 loader over the embedded `kvm_guest.elf` (or `--kernel PATH` via `O_NONBLOCK` regular-file reads) enforcing 4 KiB page-level W^X, PA 0 and reserved-region disjointness, non-overlapping spans, file-backed RX entry, and `.k4_layout` parity; it also enforces fail-closed `KVM_EXIT_IO` port/width/direction/payload bounds (`kvm_policy.h`), strict CLI parsing (exit `2` with `Usage:`), `EXIT_NO_KVM` (`77`) propagation, and full resource teardown on every error path. Checked Typed Alien-S allocates guest frames, writes actual per-domain PTEs (`k4_write_pte` checks alignment, non-null present frames `< K4_RAM`, and `P/W/U/NX` flags, allowing non-leaf directory pointers `PML4E`/`PDPTE`/`PDE` to clear `NX` while `build_domain` and host `READY` walks verify leaf W^X across all 1,000 domains), and issues/revokes capability records; at build time `kvm_build.aln` fails closed if `build/alien-ir-verify` is absent, removes all stale artifacts (including dangling symlinks) before emission and on failure, parses both MIR dumps structurally, verifies 9/9 x86-64 and 9/9 AArch64 `--strict-unpriv` MIR with exact `.globl`/`.type`/`.set` wrapper export parity against `kvm_leaves.elf.map` and unique, strictly increasing in-blob offsets (also exposed via `--check-mir`), and checks ELF64 PHDR 4 KiB page-level W^X on `kvm_guest.elf`. Freestanding C and assembly handle boot, traps, scheduling and application transport. The timed launch batches writable backing for the active guest ranges. Where supported, `KVM_PRE_FAULT_MEMORY` avoids the per-page nested faults. Every density sample reports `prefault`: `on` means all nested pre-fault requests completed, `unsupported` means the feature was unavailable, and `partial` means the kernel did not complete all requests. Guest pages without a prepared nested mapping fault in on demand. Recycled domain pages are still scrubbed (`cld; rep stosq`) and checked.
- **Linux:** Linux OS Process. Density and storm use 1,000 `posix_spawn`-launched workers (a freestanding static C executable, no libc), and a separate coordinator. RPC is four OS processes including the client, with directed `AF_UNIX` notifications over a `memfd`-backed payload ring.
- **Go:** Shared-AS Goroutine. Standard goroutines and channels. The runner sets `GOMAXPROCS=1` or `4` for the matched sweeps and `4` for the original controls. No process or VM isolation.
- **C pthreads:** Shared-AS Thread. Pthreads with a handoff mailbox (futex-based rendezvous) and 64 KiB reserved stacks for density. No process or VM isolation.

The test checks protocol outcomes, not adversarial safety of the whole runtime. In particular, ACR benchmark grants are integer tags held on trusted routes, not unforgeable tokens for arbitrary code running in the same address space. Linux uses descriptor/PID lifecycle and application checks rather than an AlienOS CapSlot table. The KVM arm has hardware page protection but is not a booted general-purpose OS.

## Workloads

- **`density_1000`**: Measure launch from before workload resource creation through 1,000 distinct readiness checks. KVM also includes VM creation and entry. Take the live memory snapshot at that barrier while all workers remain alive, then warm one full ping sweep and time the next full sweep. ACR, Linux, Go and pthreads use **batched** sweeps: dispatch to all 1,000 peers before draining any replies. This is offered concurrency; a Go or pthread send can block until the peer accepts it. KVM uses a **serial** sweep on its single vCPU with one request in flight. JSON and the chart label the difference; the sweep times are not equal-concurrency latency comparisons. At READY, outside launch and sweep timing, the stopped VMM checks vCPU paging state and walks all 1,000 distinct roots, permissions and private frames. KVM counts 3,001 domain CR3 loads: one protection probe, 1,000 readiness checks, 1,000 warm pings and 1,000 timed pings. Returns to the supervisor CR3 are not counted. Linux sums exact `Pss:` and `Rss:` values from all live workers and the coordinator. PSS apportions resident shared pages; RSS can count them repeatedly. Single-process arms read their own `smaps_rollup`. Per-domain KiB divides the full total, including the coordinator, by 1,000. Linux PSS/RSS exclude `VmPTE` (kernel page-table memory), kernel stacks, and other kernel allocations. The VMM PSS/RSS include resident guest page-table frames because they are userspace-backed, but do not include all host kernel or KVM memory. Separately reported `mincore`-resident guest backing (THP disabled) is already part of the VMM footprint and must not be added to it.
- **`rpc_pipeline`**: Client, Router/CapAuth, Worker, KV, then back to Client. A bad grant (18) must be denied without writing KV. Measure 50,000 ordered requests with grant 17 and one request in flight. For sequence `i` the worker applies eight rounds of `x = (33*x + 17) & 1048575` starting at `i`. KV uses `(i-1) & 255`, reads the previous value (initially zero), writes `x`, and replies with `x + (previous << 20)`. The client verifies every reply against an independent affine oracle and every arm must return checksum `27347974960210088`. Quantiles are nearest-rank; checking all responses and sorting occur after the timer. Each throughput median is derived from median elapsed wall time, not the reciprocal of a percentile. KVM uses guest TSC deltas converted with `KVM_GET_TSC_KHZ`; host-side arms use monotonic clocks. This is closed-loop throughput, not throughput at maximum concurrency.
- **`fault_storm_100`**: Queue 100 faults against a warm 1,000-endpoint population before replacement; require a response from each of 900 untouched endpoints and a successful post-ready health check from each of 100 replacements. This is one healthy sweep during the recovery window, not steady external load or 100 physical cores faulting at once. ACR uses the actual one-for-one supervisor, requires fresh PIDs, and verifies stale generation denial. It selectively receives generation- and phase-tagged replies throughout the storm to keep supervisor notices distinct, and splits healthy traffic around replacement registration. KVM validates ring-3 `#UD`, revokes stale capabilities, retires and scrubs all four page-table frames plus private state and stack, and rebuilds the complete hierarchy from reclaimed frames of a different retired domain. The reported time sums the teardown and recovery phases. A redundant zero scan between those phases is not timed; detaching, writing zeros, allocating and rebuilding are timed. KVM serves nine distinct healthy peers per replacement. Linux sends all `SIGKILL`s first. Per replacement, it dispatches to nine distinct healthy workers, closes the stale descriptor, verifies the killed status, spawns and checks the new READY, and drains the nine healthy replies before verifying the replacement's final health reply. It does not pretend to expose AlienOS capabilities. Go and pthreads have no isolated fault-storm row.

- **`density_matched_1` and `density_matched_4`**: Both runtimes start 1,000 distinct workers, install a generation-1 grant at each endpoint and wait for all readiness replies. They warm one complete sweep and time a second. One shard owns all 1,000 endpoints at width one; four live shards of 250 endpoints run at width four. Every shard has one ping in flight, validates the exact endpoint and phase token, and contributes to the global checksum `9716500` (the sum of tokens `9217..10216`). The coordinator releases all shards for a phase before waiting for their results. These are matched handoff measurements, not replacements for the full-batch density control. As with the original density control, PSS is snapshotted at the readiness barrier.

The main runner still uses `ALIEN_ACR_TC_CACHE=0` for full-batch ACR and `1024` for RPC, storm and matched ACR. The matched arms set `ALIEN_ACR_BUDGET=200`, and the four-worker arm uses native-main fan-out and disables stealing. Each ACR shard installs grants in windows of 32 so it can start multiple endpoints before draining READY without flooding the local run queue. It validates every READY token in the window, including duplicates and phase errors. The first placement probe reports with the warmup checksum; both probes are outside the timed sweep. The PSS snapshot reads `smaps_rollup` directly instead of starting a dirty-I/O pool for that one read. This does not change any endpoint's stack, nursery, state or lifetime. None of these controls equates the isolation guarantees of the implementations.

## K4 KVM hardening and paired verification

Run the standalone K4 KVM security and parity regression suite from the repository root (`--require-kvm` fails closed if any KVM check skips):

```sh
taskset -c 16-19 ./build/alien-run --lib-dir lib tests/run_os_density_test.aln --require-kvm
```

The standalone runner validates 18 end-to-end checks (0 skips on KVM hosts with CPUID UMIP):
- **Fail-closed MIR build gate (`kvm_build.aln`, `kvm_leaves.aln`)**: `9/9` x86-64 (`292` insts) and `9/9` AArch64 (`255` insts) `--strict-unpriv` MIR verification via `build/alien-ir-verify`, structural S-expression dump parsing, exact `.globl`/`.type`/`.set` wrapper export parity cross-checked against `kvm_leaves.elf.map` with unique, strictly increasing in-blob offsets, `13/13` tampered MIR/wrapper/map/verifier rejections via `--check-mir`, and stale-artifact cleanup across regular files, dangling symlinks, and directory blockers.
- **Pre-`/dev/kvm` ELF64 loader, I/O port policy, and CLI (`kvm_host.c`, `kvm_policy.h`, `kvm_policy_test.c`)**: `27/27` malformed ELF64 images (including W+X, verified same-page 4 KiB W^X conflict, PA 0, reserved low/high region overlap, RAM wrap, bad alignment/congruence, non-identity segment, `PT_INTERP`, bad entry, corrupted `.k4_layout`, and a `mkfifo` FIFO) rejected with exit `1` before opening `/dev/kvm`; `23/23` invalid or overflowing CLI invocations exiting `2` with `Usage:`; `5/5` unavailable-KVM invocations exiting `77` (`EXIT_NO_KVM`); pure C host unit tests (`kvm_policy_test.c`) plus `4/4` live `KVM_EXIT_IO` port-policy aborts (`io_test` unmodeled port `0x80`, 2-byte/4-byte `OUT`, and `IN` on `0xe9`); and C ABI negative security checks over the emitted Typed Alien-S leaves (`kvm_rebind_test.c`).
- **Guest x86-64 architectural witnesses (`kvm_guest.S`, `kvm_guest.c`)**: CPUID `SMEP`/`SMAP` verification and `CR4` enablement run before installing the 32 distinct exception IDT stubs (`0..31`) starting with unconditional `cld; clac` (so non-SMAP vCPUs report diagnostic `49` without faulting on `clac`). Live Ring-3 `AC`/`DF` flag-leak witnesses prove `dirty_traps=3`, `flag_leaks=0` across raw `IA32_FMASK` `SYSCALL` entry (captured into pre-poisoned `k4_entry_rflags` before any `cld`/`clac`), `#UD`, and `#PF`. `CR4.SMEP` and `CR4.SMAP` are required on all hosts; `CR4.UMIP` and the live Ring-3 UMIP witness (`sgdt -> #GP`, `umip=1 umip_gp=1 umip_vec=13`) are conditional on host CPUID UMIP support (emitting `[SKIP]` and `umip=0 umip_gp=0 umip_vec=0` when host CPUID lacks `umip`).
- **Paired 11-round interleaved A/B confirmation on CPUs `16-19`** (nested KVM on AMD EPYC Genoa, 1 discarded warmup + 11 interleaved rounds per workload; all medians stay within run-to-run nested-KVM variance, while parent `../density_results.json` and top-level SVGs remain unchanged):
  - `density_1000` READY launch: before `26.453 ms` (IQR `26.351..27.294`, range `26.008..30.856`) vs after `26.251 ms` (IQR `25.600..27.138`, range `25.380..29.665`), delta `-0.76%`; `serial/1` sweep before `0.851 ms` (IQR `0.815..0.871`, range `0.780..0.906`) vs after `0.874 ms` (IQR `0.839..0.885`, range `0.774..0.995`), delta `+2.70%`; guest resident `24,192 KiB` vs `24,192 KiB` (`0.00%`); VMM PSS `24,381 KiB` vs `24,429 KiB` (`+0.20%`, embedded ELF64 + RX verify buffer); `3,001` CR3 loads; `11/11` `prefault=on`.
  - `rpc_pipeline`: before `285,561 req/s` (`175.094 ms`, IQR `276,800..289,347`, range `271,406..291,602`; `p50 = 3.374 us`, `p99 = 3.845 us`) vs after `291,911 req/s` (`171.285 ms`, IQR `284,654..300,021`, range `281,692..308,713`; `p50 = 3.295 us`, `p99 = 3.796 us`), deltas `+2.22%` req/s and `-2.34%` p50; exact checksum `27347974960210088`.
  - `fault_storm_100`: before `1.826 ms` (IQR `1.765..1.862`, range `1.756..1.905`) vs after `1.791 ms` (IQR `1.779..1.865`, range `1.764..2.198`), delta `-1.93%`; `100` recovered, `900` healthy.

