# AlienOS benchmark

![AlienOS benchmark: pinned IPC, fan-out, recovery, and primitive controls](../../docs/assets/bench-os.svg)

On this x86-64 host, **Alien ACR led all three scheduled workloads**: 141 ns per IPC round-trip (62% lower latency than Go), 9.99 million completed requests/s on four CPUs (1.47× Go), and 3.93 µs to crash and replace a supervised actor. Matched C controls were faster than Alien-S on all three local Layer-0 primitives. These are different layers and different isolation guarantees; the results are not a claim that a green actor replaces a Linux process.

[Raw timings and tool versions](results.json) · [AlienOS design](../../docs/ALIEN-OS-DESIGN.md) · [App SDK](../../docs/ALIEN-OS-API.md)

## Reproduce

Run from the repo root on x86-64 Linux with the built Alien tools. Pick an idle CPU and four distinct idle CPUs (prefer different physical cores; avoid sharing SMT siblings). The numbers below are examples, not required CPU IDs. Use a new private work directory for each run.

```sh
export PATH="$PWD/build:$HOME/.local/bin:$PATH"
WORK=$(mktemp -d)
timeout 240 ./bench/alien_os/run_os_bench.aln "$WORK" 2 2,3,4,5 7
```

The driver writes `results.json` and `bench-os.svg` into `WORK`. A missing optional tool is reported as `[SKIP]`; a tool that is present but fails a build, times out, or produces a wrong checksum aborts the run. For C and Go comparisons, install GCC and Go. Node defaults to `/usr/bin/node`; set `NODE_REAL` to an absolute path to a real Node binary if installed elsewhere. The driver runs the resolved `process.execPath` directly. Install `qemu-aarch64` for the guest rows. For freestanding guest C, use `aarch64-linux-gnu-gcc` or Clang with LLD (`AARCH64_CLANG` can name a different Clang binary). The guest pthread and `fork` arms additionally require a cross GCC with a static Linux libc. No JavaScript packages are installed.

### Measurements

- **Sampling.** Seven rounds on an AMD EPYC Genoa Linux VM, one warm-up pass discarded. The first arm rotates each round. Each sample is a fresh process and uses its own monotonic clock; its timer excludes harness, compiler, and process startup except where replacement is the operation. Placement was CPU 140 for single-CPU tests and 140–143 for fan-out. The driver verifies the effective affinity and clears inherited runtime tuning before each sample. C used GCC 14.4.1 `-O3`; native Alien used the self-hosted fixed-point compiler at base `d4eed4911` with `-O2`; Go was 1.27.3, Node v22.23.4. No host exclusivity or fixed frequency is assumed; use the retained sample distributions rather than interpreting small differences as wins.
- **Scheduled ping-pong.** Two independently scheduled endpoints do 100,000 dependent scalar round-trips, one request in flight, starting at zero. The responder increments and echoes each token. The final token must equal the iteration count. C uses blocking `pipe2`, `AF_UNIX` stream `socketpair`, `eventfd`, or an acquire/release futex mailbox over pthreads; `eventfd` offsets tokens by one. Go uses unbuffered channels. Node uses a transferred `MessageChannel` port. ACR sends immediate integers between two actors on one runtime worker. The compare point is latency at these APIs, not equal copying or kernel crossings.
- **Fan-out / fan-in.** Four persistent workers handle 262,144 scalar requests per sample. A wave sends up to 64 individual requests per worker round-robin, then collects one echo per request. No multi-token messages, actor creation, or thread creation in the timer. Count a request once (there are two one-way messages); verify the number drained and the triangular checksum. ACR and Go use one collector mailbox/channel. Node collects from four ports in arrival order. C uses dedicated request/reply pipes and drains replies in request order, so a late worker can hold up the collector. All arms warm one full wave. ACR and Go use four runtime scheduler workers/processors on the same four-CPU mask.
- **Crash and replacement.** After one untimed replacement, each arm runs 100 cycles from a deliberate failure request through reaping or supervision to a ready replacement. ACR times an uncaught actor error, the library's one-for-one policy and restart-intensity accounting, and validates the replacement and supervisor notice. Linux times child `_exit(1)`, `waitpid`, a fresh `fork`, and pipe readiness. Node times an uncaught Worker exception, Worker exit and a fresh isolate's readiness. These deliberately measure each mechanism's normal recovery path; separate Linux address spaces, ACR actor heaps, and Node Worker isolates are not equivalent faults or security boundaries.
- **SDK reference simulator.** Native and wasm32-web run the same 100-cycle driver workload after an eight-cycle warm-up on separate state. Each cycle allocates one live frame, invalidates a principal, reclaims its frame, rehydrates the default grant, and verifies the successor and ordered crash/respawn effects. The batch includes one manifest boot, but excludes Node and WebAssembly instantiation. This is a pure kernel state-machine measurement, not a scheduler or process restart.
- **Layer-0 controls.** Two local rings execute four push/pop calls around an incremented token; CapSlot times mint/check/revoke; Frame times bitmap alloc/free. Each performs 2,000,000 operations with checked results. These are real Typed Alien-S leaves from the [S1 fixture](../../tests/alien_s_os_selftest.aln), not scheduled IPC, page mapping, or physical allocation. Same-work C is freestanding and retains the primitive call boundaries (native GCC `noipa`, guest Clang `noinline`). Linux `mmap`/first-byte touch/`munmap` and raw `getpid` are shown as context only, not as equivalent controls for Frame or CapSlot.

### AArch64 under QEMU user mode

The following ran as **AArch64 ELFs under QEMU 11.0.3 on the same x86-64 host**, not on AArch64 hardware. The C guest controls and raw Linux syscall context were built statically with Clang 21.1.0 and LLD. Guest pthreads and `fork` were skipped (no `aarch64-linux-gnu-gcc`); their x86-64 numbers were not substituted. QEMU translates instructions and forwards guest Linux system calls to the host. The guest/host ratio is not an architecture speedup.

| Workload | Unit | Alien guest | C/Linux guest |
|---|---|---:|---:|
| ACR ping-pong | ns/round-trip | 1,252.06 | skipped |
| ACR fan-out | M completed requests/s | 0.86 | skipped |
| ACR supervised recovery | µs/restart | 49.86 | skipped |
| Two-ring IPC | ns/round-trip | 140.08 | 88.15 |
| CapSlot mint/check/revoke | ns/cycle | 131.62 | 88.60 |
| Frame bitmap alloc/free | ns/cycle | 59.40 | 34.14 |
| `mmap` + touch + `munmap` | ns/cycle | not equivalent | 4,295.16 |
| `getpid` | ns/call | not equivalent | 168.11 |

### What limits the current Layer-0 leaves?

In the chart run, native C was 1.43× faster for ring IPC, 1.29× for CapSlot, and 1.12× for Frame. A separate `perf stat` profile (CPU 150, median of three samples per arm, 5 million operations each, same binaries) counted:

| Workload | Alien-S instructions/op | C instructions/op | Alien-S cycles/op | C cycles/op |
|---|---:|---:|---:|---:|
| Two-ring IPC | 215.4 | 166.4 | 33.0 | 22.5 |
| CapSlot | 209.4 | 145.4 | 27.2 | 20.4 |
| Frame | 68.4 | 47.4 | 10.2 | 9.3 |

Both arms recorded fewer than 0.001 branch misses per operation. The residual gap is in the generated checked code and leaf-call sequences, not a syscall, scheduler, or branch-misprediction limit. The compiler still emits more address/bounds work and call-boundary spill/reload traffic than GCC; Frame also uses separate bit scan, mask and memory operations where GCC can use shorter bit instructions. This is a measured **current code-generation limit**, not a hardware floor. Removing required checks or substituting a different workload would not close the comparison. A trial that skipped a redundant reference-kernel lookup on already reclaimed frames showed no native improvement over seven alternating samples and was not retained.
