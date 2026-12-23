# K4: AlienOS density, RPC and fault recovery

**Follow-up result:** All 13 benchmark rows passed on the revised code, including real `/dev/kvm`. This report supersedes the initial `b7631bead` measurements. The new measurements, chart and review fixes are committed locally as `84dbce617ca06fa16f2763b40bc55836c0e9d1b2` on `os-swarm/k4-density-pipeline`. The worktree is clean. Nothing was pushed or merged.

**Isolation boundary:** Layer 2 is capability-scoped ACR, not an end-to-end certified Verified-MIR SIP. Its pure RPC admission and transform leaves passed strict unprivileged MIR verification. Layer 1 uses separate hardware MMU CR3 roots with ring-3 domains in a real KVM guest. The guest has one vCPU. Linux uses separate OS processes. Go goroutines and C pthreads are shared-address-space controls, not isolation substitutes.

## Review dispositions

1. **Full KVM address-space recovery.** After each real ring-3 `#UD`, restore supervisor CR3, revoke the old
   capability epoch, detach the mappings, scrub all six pages and release the set to a bounded retired-frame
   pool. Teardown covers the PML4, PDPT, PD, PT, state and stack. A replacement takes a different scrubbed
   set and rebuilds every level using checked Typed Alien-S PTE writes before accepting its new grant.
   The timer sums the fault/teardown and healthy-service/rebuild intervals. Zero writes and address-space
   rebuilding are timed; the redundant full-page zero audit between the two intervals and uniqueness scans
   outside them are not. This is real teardown and rebuild within the same guest backing allocation, not
   returning pages to the host or booting another VM.
2. **Sweep methodology.** Same 1,000 request/reply pairs, two different execution modes. ACR, Linux, Go and pthreads are labeled `batched`: dispatch to all endpoints before draining any replies. Go and pthread sends may wait for acceptance; this is offered concurrency, not a simultaneous start. KVM is labeled `serial`: at most one outstanding request. Both the SVG and JSON disclose the mode; density sweep times are not equal-concurrency latency comparisons.
3. **ACR mailbox discipline.** Registration and all storm phases use selective receive. Replies must match the exact generation, phase and endpoint range; restart events must match canonical child names and prior/fresh PIDs. The coordinator quiesces direct workers, waits for supervisor shutdown, and rejects leftover messages before admitting a sample. Shutdown and that final validation are outside the recovery timer.
4. **KVM layout and bounds.** The supervisor and IRQ stack windows are separated by at least 64 KiB. The Typed Alien-S rebind leaf bounds-checks the owner and uses an unsigned slot check against the number of complete entries before multiplying by the entry size.
5. **Host-side KVM attestation.** After READY and the live memory snapshot, the stopped VMM checks paging
   registers and walks all 1,000 PML4 roots. It rejects aliased or out-of-range private frames, unexpected
   page entries or permissions, and a user-code target other than the linker-fixed instruction page.
   Supervisor mappings are U/S-clear; user code is read-only and private data and stack are writable and NX.
   The ring-3 protection probe still requires a permission fault. The assembly counts CR3 loads into
   domains, excluding restores to the supervisor. It reports **3,001** per density run: one protection probe
   and 1,000 each for READY, warm sweep and timed sweep. The host validates the intermediate counts 1,001
   and 2,001 as well.
6. **Native controls.** Linux sends all 100 `SIGKILL`s first. For each victim, it dispatches to nine distinct healthy peers, closes the old endpoint, verifies killed status, spawns and validates READY, sends a fresh health request and drains the healthy replies before validating the replacement's health. The baseline fails an unsuccessful syscall check even when `errno` is zero. The Go binary explicitly sets `runtime.GOMAXPROCS(4)`.

## Revised measurements

Seven retained rounds, one discarded warm-up round per workload, with rotating arm order and fresh processes
for every sample. All workload processes ran on Linux CPUs `44,45,46,47`; each reported a distinct visible
SMT sibling group. This guarantees process affinity, not exclusive hypervisor placement. The host was x86-64
AMD EPYC Genoa, Linux 6.16.1, GCC 14.4.1 and Go 1.27.3. Load averages were `5.71 4.68 4.39` before and
`6.96 5.14 4.56` after. The JSON contains tool provenance and all 91 retained observations.

### 1,000 endpoints

- **AlienOS L2, ACR capability scope (Verified-MIR SIP prototype):** Sweep mode: Batched; Launch to READY (ms): 1.181; Full sweep (ms): 1.076; PSS (MiB): 2.340; RSS (MiB): 2.344; PSS / RSS per endpoint (KiB): 2.396 / 2.400
- **AlienOS L1, Hardware MMU CR3:** Sweep mode: Serial; Launch to READY (ms): 140.219; Full sweep (ms): 0.905; PSS (MiB): 23.768; RSS (MiB): 24.988; PSS / RSS per endpoint (KiB): 24.338 / 25.588
- **Linux OS Process:** Sweep mode: Batched; Launch to READY (ms): 139.243; Full sweep (ms): 5.341; PSS (MiB): 6.599; RSS (MiB): 11.965; PSS / RSS per endpoint (KiB): 6.757 / 12.252
- **Shared-AS Goroutine:** Sweep mode: Batched; Launch to READY (ms): 1.494; Full sweep (ms): 0.472; PSS (MiB): 5.082; RSS (MiB): 5.090; PSS / RSS per endpoint (KiB): 5.204 / 5.212
- **Shared-AS Thread:** Sweep mode: Batched; Launch to READY (ms): 26.160; Full sweep (ms): 15.319; PSS (MiB): 8.439; RSS (MiB): 9.941; PSS / RSS per endpoint (KiB): 8.642 / 10.180

Launch ends when every unique endpoint reports READY. The memory snapshot is taken at that barrier, before warm and timed sweeps. Linux sums exact `Pss:` and `Rss:` values from `/proc/<pid>/smaps_rollup` for the coordinator and all 1,000 live workers. Workers are freestanding static C without libc; the coordinator is dynamic. PSS apportions shared resident pages; RSS may count them repeatedly. The per-endpoint columns divide the full total, including coordinator cost, by 1,000.

**Accounting asymmetry:** Linux mapping totals exclude `VmPTE` (kernel page-table memory), kernel stacks,
and other kernel allocations. KVM's resident guest page tables are userspace-backed and included in the
VMM's PSS/RSS; host kernel and KVM allocations are not fully captured. KVM separately measured **24,180
KiB** of guest backing with `mincore` and THP disabled, including **24,000 KiB** for six private pages per
endpoint and the rest for boot/image/supervisor overhead. Do not add the backing to the VMM totals.
These measurements do not establish whole-system physical memory rankings.

### 50,000 end-to-end RPCs

- **AlienOS L2, ACR capability scope (Verified-MIR SIP prototype):** p50 (us): 0.330; p99 (us): 0.421; Requests/s: 2,660,366
- **AlienOS L1, Hardware MMU CR3:** p50 (us): 3.675; p99 (us): 4.176; Requests/s: 262,929
- **Linux OS Process:** p50 (us): 31.857; p99 (us): 41.272; Requests/s: 31,964
- **Shared-AS Goroutine:** p50 (us): 0.620; p99 (us): 4.286; Requests/s: 1,218,770
- **Shared-AS Thread:** p50 (us): 34.763; p99 (us): 45.088; Requests/s: 28,038

Client, Router/CapAuth, Worker and KV return one reply per request, with one request in flight in every arm.
A cap-18 request is rejected before timing. Valid cap-17 requests apply eight rounds of `(33*x+17)&1048575`;
KV reads and replaces the value for one of 256 keys. An independent affine oracle verifies each reply and
all retained samples returned exact checksum `27347974960210088`. Linux uses four processes, `AF_UNIX`
notifications and a `memfd` payload ring. KVM uses four ring-3 address spaces with supervisor-mediated
transport and Typed Alien-S cap checks. Quantiles are nearest-rank; response checking and sorting occur
after timing. Throughput is from the median of enclosing elapsed time, not the reciprocal of p50.
This measures closed-loop throughput, not saturation.

### 100 faults in a population of 1,000

- **AlienOS L2, ACR capability scope (Verified-MIR SIP prototype):** Recovery (ms): 1.143; Recovered: 100; Healthy replies: 900
- **AlienOS L1, Hardware MMU CR3:** Recovery (ms): 1.971; Recovered: 100; Healthy replies: 900
- **Linux OS Process:** Recovery (ms): 30.792; Recovered: 100; Healthy replies: 900

Each arm batches the faults before replacement, then requires fresh readiness and post-ready health for
every replacement and one response from each of 900 healthy peers in the recovery window. The ACR supervisor
handles an early and late healthy wave around replacement registration. KVM and Linux interleave nine
healthy peers per replacement, serialized on the KVM vCPU and with replies in flight during respawn on
Linux. This is a checked healthy sweep, not independently saturated traffic or 100 physically simultaneous
faults. No isolated storm result is claimed for Go or pthreads.

## Interpretation

- At the revised settings, ACR delivered **83.23x** Linux's RPC throughput and **2.18x** Go's. KVM delivered **8.23x** Linux's RPC throughput and **15.62x** faster batch recovery. These are workload ratios across different isolation mechanisms, not evidence of equivalent protection.
- The KVM teardown changes moved its storm median from 1.886 to 1.971 ms; the revised Linux interleaving measured 30.792 ms versus 26.144 ms initially. The two runs differ in scheduling, verification and host conditions; these are observations, not isolated causal estimates.
- KVM and Linux launch intervals overlap (KVM 129.19-153.58 ms, Linux 127.99-144.83 ms); no clear launch winner. Earlier traced diagnostics put about 134 ms in the first guest run through READY versus under 2 ms combined in VM/vCPU creation. That locates the cost but does not establish a hardware ceiling.
- Go's shared-address-space sweep beats the ACR memory-first sweep. Earlier spare-CPU diagnostics found that increasing `ALIEN_ACR_TC_CACHE` from 0 to 1024 lowered median sweep from 1.079 to 0.325 ms but raised PSS from 2,392 to 21,364 KiB. The published ACR density uses cache 0, while RPC and storm use cache 1024. No result combines the two configurations, and no universal number-one or hardware ceiling is claimed.

## Reproduce and verify

Run from the repository root with prebuilt Alien tools, GCC/binutils, Go and a working KVM device. Provide enough descriptors and tasks for the process baseline.

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
systemd-run --user --scope --quiet -p MemoryMax=2048M -p TasksMax=1400 -- \
  timeout -k 5 380 taskset -c 44,45,46,47 ./bench/alien_os/run_density_bench.aln "$WORK" 7
```

The pure-Alien runner validates the toolchain, affinity and each one-line record. Known unavailable accelerator conditions are explicit skips, not simulated data. Other errors fail closed. It publishes the JSON and SVG together under `WORK/results/`. Schema 2 records per-arm sweep concurrency and KVM CR3 loads and retains the raw samples.

**Passed:** Alien formatting, Phase 0, doc links (3,398 across 102 docs), Go formatting, `git diff --check`,
OSS identifier scan (`IP_HITS=0`), SVG XML and layout checks with three fonts, and independent validation of
every sample and median. Strict unprivileged MIR verification passed for the pure RPC payload.
The ACR builds at `-O1`, `-O2`, and `-O2 --gc-size 65536` agreed on values and counts. The previously
re-seeded scratch compiler's final stages remain byte-identical; this follow-up did not touch compiler
sources. Lean was unavailable and the full repository suite was not run.

**Regression checks:** Typed rebind rejected 15 boundary cases without mutation and accepted two
edge-success cases. Real KVM rejected duplicate roots, out-of-range table pointers, bad U/S or NX flags, and
a skipped scrub in scratch variants. The ACR mailbox regression injected distinguishable stray notices
throughout recovery and shutdown and proved they stayed unconsumed until validation. Runner wire tests
rejected the old KVM arity, excessive guest residency and a bad load count. Linux syscall tracing verified
the 100-by-nine schedule; injected zero-`errno` failure emitted no benchmark row. Go runtime tracing
confirmed four processors despite an external request for one. Independent reviews covered the guest/VMM,
native controls and the ACR/runner/chart changes.
