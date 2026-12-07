# AlienOS benchmark

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-1-light.svg"><img src="../../docs/assets/bench/os-1-light.svg" alt="AlienOS: Scheduled IPC Ping-Pong" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-2-light.svg"><img src="../../docs/assets/bench/os-2-light.svg" alt="AlienOS: 4-Worker Fan-Out / Fan-In" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-3-light.svg"><img src="../../docs/assets/bench/os-3-light.svg" alt="AlienOS: Crash and Replacement" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../docs/assets/bench/os-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../docs/assets/bench/os-4-light.svg"><img src="../../docs/assets/bench/os-4-light.svg" alt="AlienOS: Layer-0 Primitives vs C -O3" width="390"></picture>
</p>

Among the in-process schedulers on this x86-64 host, **Alien ACR beat Go channels**: 142.0 vs 373.3 ns per IPC round-trip, and 10.10 vs 6.81 million completed requests/s on four CPUs. Linux pipes, `fork`/`waitpid`, and Node Workers measure different IPC or isolation layers, not interchangeable implementations. ACR's supervised actor recovery took 3.65 µs. On the local Layer-0 primitives, **Alien-S beat GCC `-O3`** on two-ring IPC (6.82 vs 7.50 ns) and frame alloc/free (3.10 vs 3.25 ns), while CapSlot was within 0.6% (7.17 vs 7.13 ns).

[Raw timings and tool versions](results.json) · [Bare-Metal `/dev/kvm` Ring-0 Suite](kvm/README.md) · [K4 1,000-Domain Density, RPC & Fault-Storm Suite](density/README.md) · [AlienOS design](../../docs/ALIEN-OS-DESIGN.md) · [App SDK](../../docs/ALIEN-OS-API.md)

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

### AArch64 under QEMU user mode

The following ran as **AArch64 ELFs under QEMU 11.0.3 on the same x86-64 host**, not on AArch64 hardware. The C guest controls were built statically with Clang 21.1.0 and LLD. Guest `mmap`/`getpid` use the freestanding `page`/`syscall` modes in [`layer0.c`](layer0.c); the native rows use the glibc-linked [`baseline.c`](baseline.c). Guest pthreads and `fork` were skipped (no `aarch64-linux-gnu-gcc`); their x86-64 numbers were not substituted. QEMU translates instructions and forwards guest Linux system calls to the host. The guest/host ratio is not an architecture speedup.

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

### Layer-0 x86-64 parity and residual code-generation profile

In the current chart run ([`results.json`](results.json), after 32-byte `.text` alignment and IPRA/codegen updates), native x86-64 **Alien-S beat GCC `-O3`** on two-ring IPC (6.82 vs 7.50 ns, -9.1%) and Frame bitmap alloc/free (3.10 vs 3.25 ns, -4.6%), and matched CapSlot within 0.6% (7.17 vs 7.13 ns). Prior to the 32-byte alignment pass, native C led at 7.48 vs 8.92 ns for two-ring IPC, 7.12 vs 7.46 ns for CapSlot, and 3.05 vs 3.41 ns for Frame (down from 10.90 ns ring and 9.29 ns CapSlot before the earlier compiler pass). An earlier `perf stat` profile (CPU 150, median of three samples per arm, 5 million operations each) counted:

| Workload | Alien-S instructions/op | C instructions/op | Alien-S cycles/op | C cycles/op |
|---|---:|---:|---:|---:|
| Two-ring IPC | 190.4 | 166.4 | 26.6 | 22.3 |
| CapSlot | 171.4 | 145.4 | 22.5 | 20.3 |
| Frame | 66.4 | 47.4 | 10.2 | 9.2 |

Both arms recorded fewer than 0.001 branch misses per operation. The residual gap is in the generated checked code and leaf-call sequences, not a syscall, scheduler, or branch-misprediction limit. The compiler still emits more address/bounds work and call-boundary spill/reload traffic than GCC; Frame also uses separate bit scan, mask and memory operations where GCC can use shorter bit instructions. This is a measured **current code-generation limit**, not a hardware floor. Removing required checks or substituting a different workload would not close the comparison. A trial that skipped a redundant reference-kernel lookup on already reclaimed frames showed no native improvement over seven alternating samples and was not retained.
