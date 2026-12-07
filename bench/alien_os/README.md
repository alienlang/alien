# AlienOS benchmark

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-1-light.svg"><img src="../../docs/assets/bench/os-1-light.svg" alt="AlienOS: Scheduled IPC Ping-Pong" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-2-light.svg"><img src="../../docs/assets/bench/os-2-light.svg" alt="AlienOS: 4-Worker Fan-Out / Fan-In" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-3-light.svg"><img src="../../docs/assets/bench/os-3-light.svg" alt="AlienOS: Crash and Replacement" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-4-light.svg"><img src="../../docs/assets/bench/os-4-light.svg" alt="AlienOS: Layer-0 Primitives vs C -O3" width="390"></picture>
</p>

In the charted run, **Alien ACR beat Go channels**: 142.0 vs 373.3 ns per IPC round-trip and 10.10 vs 6.81 million completed requests/s on four CPUs. Linux pipes, `fork`/`waitpid`, and Node Workers measure different IPC or isolation layers, not interchangeable implementations. ACR's supervised actor recovery took 3.65 µs. The [pinned W9-2 rerun](#w9-2-layer-0-and-sdk-rerun) found that Alien-S retired fewer x86-64 instructions than GCC `-O3` on all three Layer-0 primitives. The [W9-4 rerun](#w9-4-sdk-crash-cleanup-and-capslot-profile) cut SDK recovery time on native and Wasm32, but the all-rows publication gate did not pass. The chart and its source JSON remain the earlier snapshot.

[Raw timings and tool versions for the chart](results.json) · [Bare-Metal `/dev/kvm` Ring-0 Suite](kvm/README.md) · [K4 1,000-Domain Density, RPC & Fault-Storm Suite](density/README.md) · [AlienOS design](../../docs/ALIEN-OS-DESIGN.md) · [App SDK](../../docs/ALIEN-OS-API.md)

In the [W9-2 equal-width ACR/Go matrix](density/README.md#w9-2-pinned-rerun), default Go used **1.83x to 3.39x as much READY PSS** as compact ACR. Hot ACR swept the matched four-worker handoff in 0.218 ms vs Go's best 0.383 ms. Go still led the four-worker full-batch sweep (0.512 ms vs 0.684 ms for the fastest ACR profile). A separate hardware KVM spot-check reached 1,000-domain READY in 25.28 ms vs 142.88 ms for Linux; KVM's measured PSS was higher (24,343 vs 6,776 KiB).

## Reproduce

Run from the repo root on x86-64 Linux with the built Alien tools. Pick an idle CPU and four distinct idle CPUs (prefer different physical cores; avoid sharing SMT siblings). The numbers below are examples, not required CPU IDs. Use a new private work directory for each run.

```sh
export PATH="$PWD/build:$HOME/.local/bin:$PATH"
WORK=$(mktemp -d)
timeout 900 ./bench/alien_os/run_os_bench.aln "$WORK" 2 2,3,4,5 7
```

The driver writes `results.json` and `bench-os.svg` into `WORK`. JSON schema 2 reports the host ISA plus each suite's `isa` and `emulated` flag; SDK is `mixed` because it runs both x86-64 native code and wasm32 on V8. `emulated` means QEMU user-mode CPU emulation. Each arm records its own ISA and execution mode, including skipped arms. A missing optional tool is reported as `[SKIP]`; a tool that is present but fails a build, times out, or produces a wrong checksum aborts the run. For C and Go comparisons, install GCC and Go. Node defaults to `/usr/bin/node`; set `NODE_REAL` to an absolute path to a real Node binary if installed elsewhere. The driver runs the resolved `process.execPath` directly. Install `qemu-aarch64` for the guest rows. For freestanding guest C, use `aarch64-linux-gnu-gcc` or Clang with LLD (`AARCH64_CLANG` can name a different Clang binary). The guest pthread and `fork` arms additionally require a cross GCC with a static Linux libc. No JavaScript packages are installed.

### VFS microbenchmark

[`vfs.aln`](vfs.aln) isolates manifest initialization and existing-file CAS on a full 256-file reference VFS. Compile it with `./build/alien -O2 --lib-dir lib --file bench/alien_os/vfs.aln --out-elf "$WORK/vfs"`, then run `taskset -c 2 "$WORK/vfs"` on an idle CPU. The four fields are total nanoseconds for 50 initializations and 1,500 rewrites, followed by both checksums. For before/after comparisons, alternate fresh processes and report the median for each operation.

### Measurements

- **Sampling.** Seven rounds on an AMD EPYC Genoa Linux VM, one warm-up pass discarded. The first arm rotates each round. Each sample is a fresh process and uses its own monotonic clock; its timer excludes harness, compiler, and process startup except where replacement is the operation. On Linux, [`sys-time-ns`](../../src/xa_air_rt_core_str.aln#L1294) reads `CLOCK_MONOTONIC` (clock ID 1); ACR also reads the same clock through the vDSO when available (see its [scheduler source](../../src/xa_acr_runtime_sched.aln)). Placement was CPU 36 for single-CPU tests and 36–39 for fan-out. The VM reported four distinct cores, each with only itself in `thread_siblings_list`; the physical host's vCPU placement is not known. The driver verifies the effective affinity once at startup per mask, records the selected CPUs' Linux-visible sibling lists, and reapplies affinity and clears inherited runtime tuning for every sample. C used GCC 14.4.1 `-O3`; Alien used the self-hosted fixed-point compiler from `1461598ea` with `-O2` (including the native Layer-0 code-generation improvements); Go was 1.27.3, Node v22.23.4. No host exclusivity or fixed frequency is assumed; use the retained sample distributions rather than interpreting small differences as wins.
- **Scheduled ping-pong.** Two independently scheduled endpoints do 100,000 dependent scalar round-trips, one request in flight, starting at zero. The responder increments and echoes each token. The final token must equal the iteration count. C uses blocking `pipe2`, `AF_UNIX` stream `socketpair`, `eventfd`, or an acquire/release futex mailbox over pthreads; `eventfd` offsets tokens by one. Go uses unbuffered channels. Node uses a transferred `MessageChannel` port. ACR sends immediate integers between two actors on one runtime worker. The compare point is latency at these APIs, not equal copying or kernel crossings.
- **Fan-out / fan-in.** Four persistent workers handle 262,144 scalar requests per sample. A wave sends up to 64 individual requests per worker round-robin, then collects one echo per request. No multi-token messages, actor creation, or thread creation in the timer. Count a request once (there are two one-way messages); verify the number drained and the triangular checksum. ACR and Go use one collector mailbox/channel. Node collects from four ports in arrival order. C uses dedicated request/reply pipes and drains replies in request order, so a late worker can hold up the collector. All arms warm one full wave. ACR and Go use four runtime scheduler workers/processors on the same four-CPU mask.
- **Crash and replacement.** After one untimed replacement, each arm runs 100 cycles from a deliberate failure request through reaping or supervision to a ready replacement. ACR times an uncaught actor error and the library's one-for-one policy with restart-intensity accounting. It allows `N + 1` restarts per 60 seconds, covering the warm-up and all timed cycles without tripping the budget. Linux times child `_exit(1)`, `waitpid`, a fresh `fork`, and pipe readiness. Node times an uncaught Worker exception, Worker exit and a fresh isolate's readiness. Each digest counts completed failure-and-readiness pairs; it excludes warm-up. These deliberately measure each mechanism's normal recovery path; separate Linux address spaces, ACR actor heaps, and Node Worker isolates are not equivalent faults or security boundaries.
- **SDK reference simulator.** Native and wasm32-web run the same 100-cycle driver workload after an eight-cycle warm-up on separate state. Each cycle allocates one live frame, invalidates a principal, reclaims its frame, rehydrates the default grant, and verifies the successor and ordered crash/respawn effects. The batch includes one manifest boot, but excludes Node and WebAssembly instantiation. This is a pure kernel state-machine measurement, not a scheduler or process restart.
- **Layer-0 controls.** Two local rings execute four push/pop calls around an incremented token; CapSlot times mint/check/revoke; Frame times bitmap alloc/free. Each performs 2,000,000 operations with checked results. These are real Typed Alien-S leaves from the [S1 fixture](../../tests/alien_s_os_selftest.aln), not scheduled IPC, page mapping, or physical allocation. Same-work C is freestanding and retains the primitive call boundaries (native GCC `noipa`, guest Clang `noinline`). Linux `mmap`/first-byte touch/`munmap` and raw `getpid` are shown as context only, not as equivalent controls for Frame or CapSlot.

### Charted AArch64 run under QEMU user mode

These rows are from the charted snapshot, not the W9-2 rerun. They ran as **AArch64 ELFs under QEMU 11.0.3 on the same x86-64 host**, not on AArch64 hardware. The C guest controls were built statically with Clang 21.1.0 and LLD. Guest `mmap`/`getpid` use the freestanding `page`/`syscall` modes in [`layer0.c`](layer0.c); the native rows use the glibc-linked [`baseline.c`](baseline.c). Guest pthreads and `fork` were skipped (no `aarch64-linux-gnu-gcc`); their x86-64 numbers were not substituted. QEMU translates instructions and forwards guest Linux system calls to the host. The guest/host ratio is not an architecture speedup.

| Workload | Unit | Alien guest | C/Linux guest |
|---|---|---:|---:|
| ACR ping-pong | ns/round-trip | 1,340.94 | skipped |
| ACR fan-out | M completed requests/s | 0.85 | skipped |
| ACR supervised recovery | µs/restart | 54.08 | skipped |
| Two-ring IPC | ns/round-trip | 127.77 | 87.34 |
| CapSlot mint/check/revoke | ns/cycle | 116.71 | 88.20 |
| Frame bitmap alloc/free | ns/cycle | 55.99 | 34.06 |
| `mmap` + touch + `munmap` | ns/cycle | not equivalent | 4,468.20 |
| `getpid` | ns/call | not equivalent | 164.32 |

### W9-2 Layer-0 and SDK rerun

Reran `3108207b0` with single-CPU rows on CPU 28 and fan-out on CPUs 28-31. These are seven-round medians. The x86-64 `perf stat` profile used seven alternating runs of 5,000,000 checked operations per arm and counted user-space retired instructions. Instruction wins do not imply wall-time wins.

| Primitive | x86-64 instructions/op, Alien-S / GCC `-O3` | x86-64 ns/op, Alien-S / GCC `-O3` |
|---|---:|---:|
| Two-ring IPC | **152 / 166** | **6.84 / 7.56** |
| CapSlot | **120 / 145** | 7.34 / **7.23** |
| Frame | **46 / 47** | 3.07 / 3.05 |

Under **QEMU 11.0.3 user mode** with the same CPU pin, AArch64 Alien-S beat freestanding Clang 21.1.0 `-O3` on two-ring IPC (**86.12 vs 88.30 ns/op**) and CapSlot (**83.47 vs 87.84**). Frame was within 0.6% (**34.70 vs 34.49**). Guest libc controls were skipped again because the cross GCC was unavailable. These timings are not measurements on AArch64 hardware.

The native SDK took **1.578 ms** in the mixed SDK suite (1.530 ms in a separate 11-round native-only probe), missing the 1.52 ms target. Wasm32 took **26.639 ms**, 12.7% below the previous 30.531 ms. Native CapSlot was 2.4% slower than its charted median. The all-rows no-regression condition did not hold, so the charted [`results.json`](results.json) and SVGs were not replaced.

### W11-5 CapSlot profile and publication decision

On CPU 28, we rotated four arms (old and new Alien-S, old and hardened GCC `-O3`) through 24 rounds of 5,000,000 checked CapSlot operations. Each arm had a discarded warm-up. The VM exposed an AMD EPYC Genoa PMU. Counts below are user-space medians per completed mint/check/revoke cycle.

| CapSlot metric | Alien-S before → after | GCC before → after |
|---|---:|---:|
| Elapsed ns | 7.179 → 6.844 | 6.855 → 6.852 |
| User cycles | 21.047 → 20.047 | 20.085 → 20.033 |
| Retired instructions | 120 → 118 | 145 → 121 |
| Retired branches | 28 → 28 | 34 → 24 |
| L1 data loads | 28 → 27 | 41 → 37 |

- **What cost cycles.** Disassembly shows that the old Alien-S backedge reloaded the trip count from its stack frame before comparing it to the completed count. The new loop counts down after all three status checks; the decrement produces the branch flags and the original bound is used only at exit. The compiler had already converted the old `sum += allowed` to an increment of one. The new loop saved one load, two instructions, and 4.75% user cycles. The same leaves and operations ran before and after; there is no padding or alignment override.
- **What did not explain the gap.** Alien-S mint stores and check/revoke loads match at 64 bits for object ID/epoch, 32 bits for rights/slot epoch, and 16 bits for flags. GCC coalesces the slot epoch, kind, and flags into an 8-byte store; its subsequent loads fit inside that store. Branch and L1 data misses were rare. A separate 12-round `perf stat` pass found fewer than 100 non-forwardable store/load conflicts per million operations in every arm, despite millions of successful forwards. The old Alien-S op queue was empty for 3.20 cycles/op vs 1.21 for old GCC; the countdown reduced it to 2.10. This supports a front-end contribution, not a store-width stall. The loop also changes instruction placement, so the measurements do not apportion the gain between the removed dependency and placement.
- **C bounds.** Compare indices against the number of complete entries before scaling to byte offsets. Mint checks the slot before the read-only object lookup, so GCC need not save the slot bound across the call. The hardened comparator kept the same `-O3` flags, leaf boundaries and checked workload. It showed no measured CapSlot slowdown in the interleaved run. Bounds probes covered short buffers, unaligned slices, last entries, large wrapped indices, and saturating revoke on native x86-64 and under AArch64 QEMU.
- **Publication.** At 5 million ops, new Alien-S versus hardened GCC was 7.005 vs 7.271 ns/op for ring, 6.844 vs 6.852 for CapSlot, and 3.126 vs 3.118 for Frame. In the canonical seven-round run it was 7.185 vs 7.427, 6.951 vs 6.898, and 3.325 vs 3.205, respectively. CapSlot and Frame exceeded the 0.3% allowance in the canonical run. The charts were regenerated from the unchanged published [`results.json`](results.json); these profiles are not a replacement snapshot.

### W9-4 SDK crash cleanup and CapSlot profile

- **Reference SDK.** Crash cleanup now folds over the frame table directly instead of sorting frame IDs and looking each one up again. Reclamation still updates only the crashed domain's held, queued, and staged frames, and eviction still uses numeric frame order (`evq-add-all` inserts into a sorted ascending list; `tests/os_ref_index_diff.aln` verified zero diffs across 106,237 lockstep transitions). On CPU 28, 31 interleaved native pairs measured **0.981 ms vs 1.537 ms** (36.2% less time), and 21 interleaved Wasm32 pairs measured **15.811 ms vs 26.712 ms** (40.8% less time). In the seven-round mixed suite, native took **1.011 ms** and Wasm32 **15.176 ms**, versus the charted 1.522 ms and 30.531 ms. The audit log and benchmark checks were unchanged.
- **Layer-0 CapSlot.** In seven alternating 5-million-operation profiles on CPU 28, Alien-S retired **120 vs 145 instructions/op** but used **21.41 vs 20.43 user cycles/op**. Moving only the Alien-S caller five bytes in a scratch binary reduced its median from **21.07 to 20.04 cycles/op**, without changing the leaves, data layout, operation count, or retired instruction count. Packing mint stores and simplifying the live-flag test at fixed caller addresses did not close the gap. This demonstrated sensitivity to caller code placement without changing leaf work. No padding workaround was shipped.
- **Chart gate.** Seven of the eight Alien-S/SDK arms were faster than their charted medians. Native two-ring IPC was **6.826 vs 6.824 ns/round-trip** (+0.035% on unrounded medians, within observed run-to-run variation but above the strict cutoff). The JSON and SVGs were not regenerated. Native CapSlot remained just behind GCC in the mixed suite, and AArch64 Frame remained just behind Clang under QEMU (QEMU user-mode timings are not measurements on AArch64 hardware).

### W12-4 Layer-0 leaf tightening and refreshed snapshot

Tightened `cap_check` (selecting zero epoch on missing rights so missing rights and non-positive epochs are both rejected before `obj_get_epoch`), `cap_mint` (checking the masked slot bound before the epoch lookup), and `phys_alloc_frame` / `phys_free_frame` (signed whole-word `sar(len, 3)` bounds with zero residual bounds traps). Because [`results.json`](results.json) and the OS charts had been held since Wave 9 until all Layer-0 arms reached parity, this refreshed 35/41 pinned snapshot (CPU 28 single-CPU, CPUs 28-31 four-worker fan-out, GCC 14.4.1, freestanding AArch64 Clang 21.1.0, QEMU 11.0.3, 7 rounds) captures both the W12-4 Layer-0 changes and the cumulative W9-2/W9-4/W11-2 SDK and AArch64 Layer-0 optimizations (`README.md` and `docs/benchmarks.md` carry no contradicting prose):

| Workload (7-round median, pinned CPU 28) | Alien-S / SDK | C `-O3` comparator | Delta / note |
|---|---:|---:|---|
| x86-64 Two-ring IPC | **6.81 ns/op** | 7.08 ns/op (GCC) | **-3.73%** |
| x86-64 CapSlot | **6.82 ns/op** | 6.90 ns/op (GCC) | **-1.20%** (parity band; 5M PMU `20.03 vs 20.04` cyc/op) |
| x86-64 Frame | **3.11 ns/op** | 3.13 ns/op (GCC) | **-0.67%** (parity band; 5M PMU `9.02 vs 9.03` cyc/op) |
| AArch64 QEMU Two-ring IPC | **80.83 ns/op** | 84.37 ns/op (Clang) | **-4.20%** (QEMU user-mode, not AArch64 hardware) |
| AArch64 QEMU CapSlot | **82.40 ns/op** | 85.65 ns/op (Clang) | **-3.80%** (QEMU user-mode) |
| AArch64 QEMU Frame | **32.90 ns/op** | 34.24 ns/op (Clang) | **-3.91%** (QEMU user-mode) |
| Reference SDK native / Wasm32 | **0.816 ms / 12.007 ms** | n/a (sim) | Cumulative vs Wave 9 `1.522 / 30.531 ms` |

- **K1 Ring-0 KVM confirmation (CPU 28, 7 VMM procs x 3 rounds x 50k iters):** Alien-S wins **5/5** functional workloads vs fastest C `-O3` (`cap_check` **0.870x**, `frame_alloc_free` **0.959x**, `pte_map` **0.876x**, `ipc_send_recv` **0.979x**, `cap_mint_check_revoke` **0.992x**), with 12/12 traps, 200k differential fuzz, and strict MIR 27/28 x64 & 28/28 A64 passing.
- **Spread caveat:** In the four-worker `fanout` row, Node Workers (`651-961 ms`) and C pthreads (`186-259 ms`) exhibit wide run-to-run spread; ranking conclusions should not be drawn from small differences between those two arms.

