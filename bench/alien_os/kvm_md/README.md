# AlienOS multi-domain `/dev/kvm` hardware-MMU microkernel benchmark

This benchmark boots a small two-vCPU microkernel under Linux KVM and measures real hardware isolation work: cross-address-space IPC with `CR3` switches (with and without PCID), `#PF` demand paging with `INVLPG`, fault isolation with domain respawn, a virtio-mmio block device, and cross-core xAPIC IPIs for TLB shootdown and IPC. The Ring-0 handlers are compiled Typed Alien-S (S1 checked slices and struct layouts, S2 checked MMIO and hardware fences). The same guest is also run with a bare-metal C (`gcc -O3`) twin of the handlers, and both are compared with host Linux processes doing the analogous work on the same pinned cores. The handlers also run as direct calls in one address space, and AlienOS Layer-2 ACR actors run the IPC and restart workloads. Together these show the cost of each isolation level.

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
KMD_REQUIRE_KVM=1 taskset -c 28-29 ./build/alien-run --lib-dir lib bench/alien_os/kvm/run_kvm_md_bench.aln \
  "$WORK" 9 200000 28 29 "$WORK/results.json"
# Optional: benchmark only single-vCPU workloads (reusing $WORK/kvm_md, $WORK/aos.elf and
# $WORK/offsets.txt built by the first command), with no peer or Linux arms.
KMD_REQUIRE_KVM=1 KMD_SINGLE_VCPU=1 KMD_NO_LINUX=1 taskset -c 28 timeout 300 \
  "$WORK/kvm_md" "$WORK/aos.elf" "$WORK/offsets.txt" 9 200000 28 28
```

Requirements: `gcc`, `timeout`, `build/alien-compiler`, `build/alien-ir-verify` and `/dev/kvm` with `KVM_CAP_IRQCHIP`, guest NX/SMEP/SMAP/XSAVE and two vCPUs for the full suite. `build/alien` and `taskset` are needed for the ACR arms. At entry, `kvm_md_build.aln` and `xa-os-kmd-emit` unlink all stale outputs (`aos.elf`, `offsets.txt`, `.x64.mir`, `.a64.mir`, `.map`, `.S`, `aos_layout.bin`, `kvm_md_bench`) including dangling symlinks via `sys-lstat`, assert 1-to-1 instruction identity between the verified x86-64 MIR and the ELF-flattened stream (up to `xfn_` local-label renaming), cross-check exact 20/20 `.globl`/`.type`/`.set` wrapper export parity against `aos.elf.map` (unique, strictly increasing in-blob offsets), and verify all 20 emitted K3 routines with `alien-ir-verify --air-file ... --strict-unpriv` on both x86-64 (20/20, 1,720 insts) and AArch64 (20/20, 1,605 insts) before linking. The builder also verifies the MIR and the object of the VMM, which is Typed Alien-S itself. Verification failure, a missing verifier, or a mismatched routine count stops the build with zero stale outputs left behind. Run the standalone hardening and parity suite with `taskset -c 16-19 ./build/alien-run --lib-dir lib tests/os/run_os_kvm_md_test.aln --require-kvm`. The benchmark guest still runs on x86-64; AArch64 coverage is MIR verification, not an AArch64 KVM run.

If KVM is unavailable, or with `ALIEN_KVM_MD_NO_KVM=1`, the guest arms print `[SKIP]` and the direct-call, Linux and ACR arms can still run. Set `KMD_REQUIRE_KVM=1` to fail instead of accepting a skipped guest. `ALIEN_KVM_MD_PROCS` (default 3) sets the number of independent VMM processes to pool, and `KMD_WATCHDOG_SECS` overrides the scaled per-run watchdog timeout. For profiling, `KMD_ONLY=<workload>` and `KMD_NO_LINUX=1` restrict the VMM binary. The direct binary's `KMD_SINGLE_VCPU=1` mode takes the same CPU twice and explicitly omits SMP workloads and probes.

## Files

- **[`kvm_md.h`](kvm_md.h):** Guest physical layout, descriptor and TCB layouts, syscall numbers (shared by C and assembly)
- **[`kvm_md_stubs.S`](kvm_md_stubs.S):** Per-vCPU Ring-0 entry stubs (SYSCALL, 32 exception vectors, 3 IPI vectors), floors, and the Ring-3 domain code
- **[`kvm_md_kernels.aln`](kvm_md_kernels.aln):** Typed Alien-S handlers, strict MIR emitter, `.elf.map` and `.S` export wrapper generator
- **[`kvm_md_build.aln`](kvm_md_build.aln):** Gated scratch builder (`20/20` x86-64 + `20/20` AArch64 `--strict-unpriv` MIR gate, `.globl`/map parity, `--check-mir`, stale cleanup, embedded AOS build)
- **VMM in Typed Alien-S** (one freestanding module, joined in this order by the builder):
  - **[`kvm_md_host_abi.aln`](kvm_md_host_abi.aln):** Linux, KVM and guest layout constants, kernel record layouts, host state
  - **[`kvm_md_host_leaves.aln`](kvm_md_host_leaves.aln):** Text output, argument words, port policy, ELF64, handler offsets and layout validation (no system calls)
  - **[`kvm_md_host_virtio.aln`](kvm_md_host_virtio.aln):** Fail-closed virtio-mmio block device model (status lifecycle, DMA window, bounded avail work) and its self-check
  - **[`kvm_md_host_sys.aln`](kvm_md_host_sys.aln):** Exits, teardown, watchdog, pre-`/dev/kvm` image loader, guest page and descriptor tables, VM and vCPU setup, `KVM_RUN`, vCPU 1's thread
  - **[`kvm_md_host_guest.aln`](kvm_md_host_guest.aln):** Guest state for each run, timed runs, table audits, witnesses, isolation and hardening probes
  - **[`kvm_md_host_main.aln`](kvm_md_host_main.aln):** Arguments, the step machine (modes, direct-call probes, fuzz, arms, Linux arms) and the samples
- **[`kvm_md_policy.h`](kvm_md_policy.h):** C oracle of the port, payload, layout and command line rules. The suite compares the exported leaves of the VMM with it.
- **[`kvm_policy_probe.aln`](../../../tests/os/kvm_policy_probe.aln):** Strict Alien tests for `kvm_md_policy.h`, including all 65,536 ports and single-field mutations of all 12 layout words. The header adapter rejects `-DNDEBUG`.
- **[`kvm_md_c_kernel.h`](kvm_md_c_kernel.h):** Bare-metal C twin of every handler (same checks; a failed check traps with `ud2`)
- **[`kvm_md_bench.c`](kvm_md_bench.c):** Process boundary in C (158 lines): `main` and its strings, the two state arenas, signal and thread entry points, slices from mapped addresses, `RDTSC`, the vDSO clock, exactly typed calls of the handlers, and the timed direct-call loop
- **[`kvm_md_linux.c`](kvm_md_linux.c):** Host Linux arms, each in a freshly spawned measurement process
- **[`../kvm/run_kvm_md_bench.aln`](../kvm/run_kvm_md_bench.aln):** Pure-Alien driver: parses options and `KMD_*` variables (`--vmm-args`, used by the launcher `$WORK/kvm_md`), builds, runs, reports the host, pools processes, checks checksums, prints tables, writes JSON and SVG
- **[`../../../tests/os/run_os_kvm_md_test.aln`](../../../tests/os/run_os_kvm_md_test.aln):** Standalone K3 hardening and functional parity suite (`--require-kvm`)
- **[`../results/kvm_md_results.json`](../results/kvm_md_results.json):** Committed results (schema `alien-os-kvm-md-bench/1`, raw samples included)

## Guest design

- **Two hardware-isolated domains.** Domains A and B each own a PML4, PDPT, PD and PT. The shared supervisor identity map leaves page zero and eight 4 KiB low-end stack guard pages (below each vCPU's kernel stack and below each NMI/`#DF`/`#MC` IST stack) unmapped, and splits to 4 KiB pages where image permissions differ. Code is RX, read-only data is NX, host writable RW/GOT/BSS segments are left unmapped in the guest (so neither stubs nor C handlers can reference host globals or TLS), and writable guest RAM and uncached MMIO are NX. Ring-3 code is shared RX with a read-only, NX kernel alias. Stack, data and secret pages are private RW+NX frames, and the same virtual address maps to different frames in A and B. With PCID, A uses PCID 1 and B uses PCID 2; `CR3` switches request no flush. Respawn explicitly invalidates B's translations with `INVPCID` or a flushing `CR3` reload. Non-PCID switches flush the user TLB. The VMM requires and checks `EFER.NXE`, `CR4.SMEP`, `CR4.SMAP` and `CR0.WP`; `SFMASK` clears `AC`, `RF`, `NT`, `IOPL`, `DF`, `IF` and `TF` (enforced by `_Static_assert` in `kvm_md.h`), and every trap/IRQ/spurious entry executes `clac` and `cld`. `kmd_irq_sample` is reached exclusively by vector `0x40` after `INVLPG` and opens SMAP only for one fixed load written strictly to `MBOX_SHOOT_SAMPLE`; `kmd_irq42_` jumps directly to `kmd_irq_run`, and the test-only negative control uses its own dedicated `kmd_irq_noinv_sample1` stub bound in `IDT1[IPI_TLB_NOINV]` strictly during `P_NOINV` (disarmed to `kmd_spurious1` in all normal runs). `CR0.TS` prevents sharing SIMD state and the C guest is built for general registers only without stack-protector TLS accesses.
- **One stub for every arm.** `kvm_md_stubs.S` holds every privileged instruction (`mov cr3`, `invlpg`, `invpcid`, `sysretq`, `iretq`, the `rep stos` frame clear). Each vCPU gets its own copy, with its own `LSTAR`, IDT, TSS and per-CPU block, so no GS base is needed. A syscall saves the user context into the current TCB and dispatches through that domain's 64-byte descriptor (handler address, continuation kind and six ABI words: kernel objects bound as `(ptr, len)` slices). Only the handler addresses differ between the Alien-S, C and floor arms. The handlers make every policy decision: capability checks, IPC rings, frame allocation and page-table teardown, the virtio driver and the IPI protocol. The shared stub only validates, zeroes and then maps the frames a fault handler reserved, and completes every interrupt.
- **IPC fastpath.** A send handle carries a slot index (low 32 bits) and that slot's generation (high 32 bits). The send handler checks the CapSlot (live, endpoint kind, SEND right, slot generation, endpoint id and epoch) and pushes onto the endpoint's IpcRing, whose `u32` head and tail wrap modulo `2^32`. Only an accepted send (`0`) makes the stub switch `CR3` to the receiver and run its pending receive, which copies the message to a private result word. The receiver gets the payload in `rax` and the status in `rdx`, so a negative payload is never mistaken for an error.
- **Faults.** A Ring-3 `#PF`, `#GP` or `#BP` calls the current TCB's fault descriptor. Domain A's descriptor is the demand pager: it accepts only a user, not-present data fault (read or write, no reserved, instruction-fetch or protection-key bits) inside its window and reserves a frame without touching the page table. The stub checks that the frame lies in the pool, zeroes it, and only then stores the present PTE and returns with `IRETQ`. Domain B's descriptor is the respawner: it revokes every CapSlot (bumping each slot generation), discards pending IPC, clears all 512 PTEs and returns every owned frame, then reserves the three new frames or rolls the bitmap back. It also gives B's outgoing endpoint a new epoch and re-mints B's send capability. The stub validates and zeroes the frames before it maps them, flushes B's PCID (`INVPCID` type 1), resets B's context, hands B its new send handle and resumes A with B's new generation.
- **SMP.** The VMM creates the in-kernel irqchip and two vCPUs, which run in host threads pinned to `CPU0` and `CPU1`. vCPU 1 runs a Ring-3 thread of domain A that keeps the shootdown page hot in its TLB, or a Ring-0 polling server. IPIs are xAPIC `ICR` writes from the S2 `mmio-put-u32!` handler (the destination is latched in `ICR` high). The receiver acknowledges through shared memory; the stub writes `EOI` after every dispatched IPI, including a handler error. The SMP rings use wrapping `u64` sequence counters, and a reply travels in a result word, separate from the dequeue status.
- **Virtio.** A virtio-mmio v2 block device (one 8-entry split queue, 64-sector RAM disk) is emulated in the VMM. The `QueueNotify` doorbell write is a `KVM_EXIT_MMIO` that completes the request synchronously. The S2 driver publishes the 3-descriptor chain with release fences, rings the doorbell, and then either polls the used ring or reads and acknowledges `InterruptStatus`. The device model follows the virtio status lifecycle and feature negotiation (only `VIRTIO_F_VERSION_1`), freezes the queue configuration once the queue is ready, and confines DMA to the queue memory, split into disjoint ring, driver-metadata and buffer regions. A kick may admit at most the queue size of new requests. Each chain must be exactly three distinct descriptors whose buffers are disjoint from each other and from the rings. Any violation sets `DEVICE_NEEDS_RESET` and performs no DMA.

## Workloads and arms

- **`cr3_pcid_ipc`:**
  - **One iteration:** A calls B and B replies: 2 SYSCALL, 2 capability checks, 2 ring pushes and pops, 2 `CR3` switches, 2 SYSRET
  - **Arms:** `floor`, `aos`, `c` with and without PCID; `aos_sip`, `c_sip`; Linux `pipe2`, `AF_UNIX`, `eventfd`, `futex`, `io_uring` (one core); ACR actor ping
- **`pf_demand_page`:**
  - **One iteration:** Ring-3 write to an unmapped page: `#PF`, frame alloc, PTE, zero 4 KiB, `IRETQ`; read back; unmap syscall with `INVLPG`
  - **Arms:** `floor_exc` (`int3` round trip), `aos`, `c`, `*_sip`; Linux `mmap`+touch+`munmap`, `MADV_DONTNEED`+touch
- **`fault_respawn`:**
  - **One iteration:** A calls B with a crash request; B faults (`#PF` on odd, `#GP` on even iterations) and is torn down and respawned
  - **Arms:** `aos`, `c`, `*_sip`; Linux `fork` or `posix_spawn` + `SIGSEGV` + `waitpid`; ACR supervisor restart
- **`virtio_mmio_io`:**
  - **One iteration:** 512 B write and read-back of one sector with `InterruptStatus` read and ACK (6 MMIO exits)
  - **Arms:** `floor_mmio` (6 trapped writes), `aos`, `c`; Linux `pwrite`+`pread` (tmpfs, `O_DIRECT`), `io_uring`
- **`virtio_mmio_io_poll`:**
  - **One iteration:** the same with used-ring polling (2 MMIO exits)
  - **Arms:** `floor_mmio` (2 trapped writes), `aos`, `c`; the same Linux arms
- **`smp_tlb_shootdown`:**
  - **One iteration:** vCPU 0 retargets a shared PTE, IPIs vCPU 1, waits for the acknowledgement after vCPU 1's `INVLPG`
  - **Arms:** `floor_ipi`, `aos`, `c`; Linux `mprotect` RW to RO with a peer thread reading the page on the other core (only the downgrade is timed), and without the peer
- **`smp_ipc`:**
  - **One iteration:** cross-core request through a sequence-tagged SPSC ring and an IPI, reply ring polled
  - **Arms:** `floor_ipi`, `aos`, `c`; Linux `pipe2`, `AF_UNIX`, `eventfd`, `futex`, `io_uring` across two cores
- **`smp_ipc_poll`:**
  - **One iteration:** the same against a Ring-0 polling server on vCPU 1 (no IPI)
  - **Arms:** `aos`, `c`; Linux shared-memory spin ring between two processes

`floor` arms run the identical stubs and hardware path with no kernel work: null IPC handlers, an `int3` exception round trip (`#UD` would not work because KVM always intercepts it), trapped writes to an ignored device register, and an assembly IPI plus acknowledgement.

## Correctness probes (every run, before timing)

- **Isolation (Alien-S and C kernels, with and without PCID).** Hardware fault enforcement is verified live on `/dev/kvm` for both kernels: A reading B's private page (`#PF`, `err=4`), A writing B's private page (`#PF(W|U)`, `err=6`, with B's 4 KiB frame verified untouched), A writing its own RO code page (`#PF(P|W|U)`, `err=7`, with the code page verified untouched), A jumping to a writable NX data page (`#PF(P|U|I/D)`, `err=21`, `frip=cr2=U_DATA`), A reading kernel memory (`#PF`, `err=5`), A executing `mov cr3` (`#GP`), and A executing an SSE or x87 instruction (`#NM`, from `CR0.TS`) all stop at an unrecoverable fault. A Ring-3 register-hygiene probe confirms `r8`, `r9`, `r10` and `rdi` are zeroed before `SYSRETQ` on both boot and syscall returns. An empty slot, a RECV-only cap, a stale-epoch cap and an out-of-range slot are rejected with distinct codes. The legal IPC channel still returns B's secret, and B's data word differs from A's at the same virtual address.
- **S1 and S2 traps in Ring 0.** A truncated endpoint slice, an out-of-range `u32` store and a misaligned MMIO slice must stop Alien-S in `rt_prim_oob` (with return RIP checked strictly inside `(trap_off, aos.size]` at the end of the RX segment) and C in `ud2` at CPL 0. VMM-owned boot fixtures check that invalid RIP, stack and flags stop both arms on the kernel stack. `SYSRETQ` uses fixed STAR selectors; the `IRETQ` paths validate exact Ring-3 CS/SS, RIP, RSP and RFLAGS right before `IRETQ` (so fatal faults such as an NX fetch on a data RIP report the true hardware `#PF` rather than `X_BADRET`). Neither vCPU exposes a Ring-3 compatibility-mode descriptor, and CSTAR points to a stackless reject stub.
- **VMM boundaries.** Local fixtures verify ELF header and aperture checks (`p_align` exactly 4096 for the guest image, any power of two `>= 4096` and zero-bias `ET_DYN` for the host executable), byte-wide OUT metadata, and a full 512-entry scan across boot and per-domain PML4, PDPT, PD and 4 KiB PTs (confirming `U=0` on kernel/MMIO links, zero stray `U=1` or `PS=1` entries, unmapped NULL and 8 stack guard pages, unmapped host RW segments, TSS `RSP0`/`IST1..3`, IDT IST fields for NMI/`#DF`/`#MC`, disarmed `IPI_TLB_NOINV`, and disjoint user PTEs). The ELF loader accepts trusted compiler output only and never maps host RW/GOT/data into the guest. Each guest run has a fail-stop watchdog (scaled by workload/iterations or overridden via `KMD_WATCHDOG_SECS`), and `--timeout` bounds the whole process. A timer signal counts only when the `CLOCK_MONOTONIC` deadline has passed: a foreign `SIGALRM` is ignored, a clock error exits with `1`, and a timeout exits with `124` after one message. `SIGALRM` can be late, so the VMM also checks the deadline before it replaces or clears one, before every sample and before it reports success. Peer shutdown is bounded to 3 s. Test-only TLB, no-`INVLPG` and virtio descriptors are bound only for their probes.
- **TLB.** On one vCPU, retargeting a cached PTE without `INVLPG` keeps reading the old frame, and after `INVLPG` the new frame is read. Each shootdown iteration checks that vCPU 1 read the new frame. In the negative control, vCPU 1 acknowledges without `INVLPG`. Its stale count is only reported, because nested SVM flushes the L2 TLB on the transitions that deliver the IPI.
- **Defensive hardening (Alien-S and C, every run).** The VMM checks the handlers on the host and in the guest. Demand paging must reject every other error code, both window edges and a full bitmap without changing state, and must reserve without publishing. First reads of dirty pages at both ends of the window must see zeroes. A respawn must reclaim a PTE in slot 511, give B a fresh slot generation and endpoint epoch, reject retired handles, and roll back both partial allocation failures with no PTE or live capability left. IPC must deliver a negative payload across wrapping endpoint and SMP counters, and a full reply ring must still leave the LAPIC in-service bit clear. The shared continuations must refuse a reserved frame outside the pool, a misaligned frame and a respawn record with one bad frame, before any store. A hostile Ring-0 driver submits nine malformed requests through real doorbell exits. The device must refuse each one without DMA, and the arm's own driver must then re-initialize it and do real I/O. The device model's self-check covers the status, feature, queue and DMA rules. Timed runs fail if the device refused any driver action.
- **Sparse teardown.** Both Alien-S (`kmd_dom_teardown`) and the C `-O3` twin (`c_dom_teardown`) run the identical four-entry empty-group fast-skip algorithm and per-entry reclamation policy. A local fixture covers mixed groups, the last PTE, bitmap-byte edges, and refusal to reclaim a fixed frame.
- **Agreement.** Every Alien-S and C arm of a workload, in the guest or as direct calls, must produce the same checksum (sum of results folded with an FNV-1a hash of the final kernel objects, page tables, image record and virtqueue), in every pooled process. Every Linux arm must reproduce its closed-form checksum. Each non-floor guest run also checks its payload against a closed-form oracle; virtio must complete exactly two requests per iteration. A 200000-step differential fuzz of the host-callable handlers with edge-case arguments must hash identically. Domain B checks that a fresh instance sees a zeroed data page. The virtio device validates every ring and descriptor address.

## Method and caveats

- The VMM's Typed Alien-S leaves cannot call a function pointer. `k3_step` therefore returns to `kvm_md_bench.c` for every direct handler call, and C runs the timed direct-call loop. The C kernel twin still compiles from `kvm_md_c_kernel.h` with `gcc -O3` to the same instructions as with the former C VMM. The guest stubs are linked at a fixed virtual address (`kmd_sc0` at `0x415200`, the address it had in the former C VMM), because the IPC timing without PCID depends on it. The size of the VMM therefore does not move them, and the suite checks the address.
- Each kernel builds domain B's boot state once per process with its own respawn handler. Every run starts from a copy of that state.
- Guest arms read `RDTSC` in Ring 3 around the loop. The other arms read the host TSC. Cycles become ns through `KVM_GET_TSC_KHZ` (the host calibration is cross-checked). Arms are interleaved and rotated every round, and Linux and ACR arms rotate too. The medians pool `ALIEN_KVM_MD_PROCS` VMM processes, because host page placement and the hypervisor's placement of vCPUs move medians between processes (cross-core latency varies by up to 3x between processes on this host). Every arm warms up before it is timed.
- The benchmark host is itself a KVM guest, so this VM is nested: every MMIO exit and every IPI crosses two hypervisors. These are architectural ceilings of the platform, and the floor arms measure them directly. Linux runs one virtualization level higher (fewer hops).
- Linux arms do more general work than the microkernel handlers: VMAs, file descriptors, the scheduler, FPU state. They show what full Linux isolation costs, not equivalent kernels. Same-core IPC pins both processes to `CPU0`. Cross-core arms put the peer on `CPU1`. Crash children disable core dumps with `PR_SET_DUMPABLE`, and each arm runs in a freshly spawned process (not a fork of the VMM, whose 64 MiB guest mapping would slow `fork`).
- Workloads other than the PCID-specific IPC arms run with PCID when the guest CPUID offers it, and without it otherwise. `KMD_NO_PCID=1` hides PCID and INVPCID. `KMD_NO_INVPCID=1` keeps PCID but uses the flushing `CR3` fallback for respawn.
- The Ring-3 exit syscall (`rax >= 16`) ends the whole VM run. This is the harness protocol for collecting results, not a domain-exit primitive. A domain can stop the benchmark but cannot pass for a kernel trap or reach another domain's state.
- Not modeled: FPU and SIMD state (domains are integer-only and `CR0.TS` enforces it), multi-threaded demand paging, and interrupt-driven virtio completion (the device completes synchronously inside the doorbell exit).

## Results (committed run)

These charts describe the checked-in benchmark snapshot, not the latest audit measurements.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-kvm-1-light.svg"><img src="../../../docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os/os-kvm-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os/os-kvm-2-light.svg"><img src="../../../docs/assets/bench/os/os-kvm-2-light.svg" alt="AlienOS KVM HW-MMU: Demand Page Fault" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-kvm-3-light.svg"><img src="../../../docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os/os-kvm-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os/os-kvm-4-light.svg"><img src="../../../docs/assets/bench/os/os-kvm-4-light.svg" alt="AlienOS KVM HW-MMU: Cross-Core Poll IPC" width="390"></picture>
</p>

AMD EPYC-Genoa (the CPUID string of a KVM virtual CPU: the host is a VM, so this guest is nested), Linux 6.16.1, cores 32 and 33, 3 VMM processes x 9 rounds, base 200000 iterations, guest TSC 1,547,672 kHz. The summary below matches the refreshed [`bench/alien_os/results/kvm_md_results.json`](../results/kvm_md_results.json) capture (cores 32-33). Figures are median TSC cycles per iteration, with ns in parentheses. "Paired" counts the rounds in which AlienOS beat C in the same process and round (27 pairs).

- **`cr3_pcid_ipc` (PCID):**
  - **Floor:** 382.0
  - **AlienOS:** **404.9** (261.6 ns)
  - **C `-O3`:** 405.0
  - **AlienOS/C (paired):** **1.00x** (10/27)
  - **Matched Linux:** `pipe2`, 3755.8
  - **AlienOS speedup:** **9.28x**
- **`cr3_pcid_ipc` (no PCID):**
  - **Floor:** 854.7
  - **AlienOS:** **872.0** (563.4 ns)
  - **C `-O3`:** 908.2
  - **AlienOS/C (paired):** **0.96x** (15/27)
  - **AlienOS speedup:** 4.31x
- **`pf_demand_page`:**
  - **Floor:** 266.7 (`int3`)
  - **AlienOS:** **831.6** (537.3 ns)
  - **C `-O3`:** 843.2
  - **AlienOS/C (paired):** **0.99x** (15/27)
  - **Matched Linux:** `mmap`+touch+`munmap`, 3764.2
  - **AlienOS speedup:** **4.53x** (1.94x vs `MADV_DONTNEED`)
- **`fault_respawn`:**
  - **AlienOS:** **1415.3** (914.5 ns)
  - **C `-O3`:** 1421.3
  - **AlienOS/C (paired):** **0.996x** (17/27)
  - **Matched Linux:** `fork`+`SIGSEGV`+`waitpid`, 151259.1
  - **AlienOS speedup:** **106.9x**
- **`virtio_mmio_io` (6 exits):**
  - **Floor:** 105563.2
  - **AlienOS:** **105867.9**
  - **C `-O3`:** 106917.1
  - **AlienOS/C (paired):** **0.99x** (13/27)
  - **Matched Linux:** `pwrite`+`pread` tmpfs, 481.2
  - **AlienOS speedup:** 0.005x (2.37x vs `O_DIRECT`)
- **`virtio_mmio_io_poll` (2 exits):**
  - **Floor:** 34719.5
  - **AlienOS:** 35983.5
  - **C `-O3`:** 35799.5
  - **AlienOS/C (paired):** 1.005x (14/27)
  - **Matched Linux:** same
  - **AlienOS speedup:** 0.013x (6.99x vs `O_DIRECT`)
- **`smp_tlb_shootdown`:**
  - **Floor:** 39452.5
  - **AlienOS:** 39900.9
  - **C `-O3`:** 39708.6
  - **AlienOS/C (paired):** 1.005x (12/27)
  - **Matched Linux:** `mprotect` RW to RO with a remote reader, 7941.7
  - **AlienOS speedup:** 0.20x
- **`smp_ipc` (IPI):**
  - **Floor:** 39206.1
  - **AlienOS:** **38687.5**
  - **C `-O3`:** 38817.1
  - **AlienOS/C (paired):** **0.997x** (12/27)
  - **Matched Linux:** `futex`, two cores, 19822.6
  - **AlienOS speedup:** 0.51x
- **`smp_ipc_poll`:**
  - **Floor:** 890.1
  - **AlienOS:** **1153.5** (745.3 ns)
  - **C `-O3`:** 1182.8
  - **AlienOS/C (paired):** **0.975x** (22/27)
  - **Matched Linux:** shared-memory spin, 1025.8
  - **AlienOS speedup:** 0.89x

- **Refreshed baseline vs C `-O3` (cores 32-33, shared busy host)**: In the refreshed cores 32-33 capture (absolute KVM cycle counts shifted upward `~2-21%` vs the quieter prior baseline due to shared-host contention), AlienOS leads C `-O3` on both median and paired rounds in 4 of 9 KVM hardware arms (`cr3_pcid_ipc` no-PCID `0.960x` [`15/27`], `pf_demand_page` `0.986x` [`15/27`], `fault_respawn` `0.996x` [`17/27`], and `smp_ipc_poll` `0.975x` [`22/27`]), sits at parity within the nested-KVM noise band on 3 arms (`cr3_pcid_ipc` PCID `1.000x` [`10/27`], `virtio_mmio_io` `0.990x` [`13/27`], and `smp_ipc` `0.997x` [`12/27`]), and trails by `+0.5%` on 2 arms (`virtio_mmio_io_poll` `1.005x` [`14/27`] and `smp_tlb_shootdown` `1.005x` [`12/27`], both `Active WIP (optimization in progress)`).
- **Post-hardening paired 11-round A/B verification (CPUs 16-19)**: After elevating K3 to the full hardening bar (fail-closed `20/20` x86-64 + `20/20` AArch64 `--strict-unpriv` MIR gate with anchored verifier stdout checks, `.globl`/`.elf.map` export parity, and stale-artifact cleanup; pre-`/dev/kvm` validate-then-copy ELF64 loader over embedded and `--kernel`/`--offsets`/`--layout` images with `O_NONBLOCK` FIFO rejection and 4 KiB page-level W^X; shared fail-closed `KVM_EXIT_IO` and overflow-safe payload policy with `EXIT_NO_KVM = 77`, fail-closed `KMD_REQUIRE_KVM=1` exit `1`, strict CLI exit-2 parsing, and bounded teardown; guest Ring-0 CPUID SMEP/SMAP/UMIP preflight before installing 32 distinct `cld; clac`-prefixed IDT stubs for both vCPU0 and vCPU1 with exact Ring-3 `USER_CS64` checks, canonical CPL0 `DS/ES/SS = 0x10` reload, single-use `PC_SAVED_RSP`, and witness-gated `PC_WITNESS_RFL` capture so regular benchmark exceptions skip `pushfq`; live Ring-3 `dirty_traps=3 flag_leaks=0` where SYSCALL `PC_ENTRY_RFL` captures raw pre-scrub CPL0 `RFLAGS` before any `cld`/`clac`, `#UD`/`#PF` `F_RFL` (`PC_TRAP_RFL`) preserves raw pre-scrub Ring-3 `RFLAGS` while `PC_ENTRY_RFL` samples post-stub `cld; clac` CPL0 `RFLAGS`, plus DF guard-page preservation and conditional `CR4.UMIP` `sgdt -> #GP`), a paired 11-round interleaved A/B KVM run (`ITERS=200000`, vCPU0=16, vCPU1=17, guest TSC 1,547,672 kHz, `KMD_NO_LINUX=1`) measured the following Before vs After medians (with IQR spreads in cycles/iter):
  - `cr3_pcid_ipc`: PCID AlienOS `359.73` (IQR `8.37`) -> `364.57` (IQR `70.40`, `+1.35%`, within IQR noise; vs C `-O3` `361.63`, IQR `53.18`, `+0.81%`, `4/11` paired wins; SIP `14.91` vs `15.34`, `-2.82%`, `9/11` paired wins). No-PCID AlienOS `801.46` (IQR `29.80`) -> `833.95` (IQR `50.50`, `+4.05%`, within IQR noise; vs C `-O3` `818.74`, IQR `78.28`, `+1.86%`, `4/11` paired wins; floor no-PCID `777.25` -> `802.99`, IQR `105.23`).
  - `pf_demand_page`: AlienOS `739.06` (IQR `19.03`) -> `791.74` (IQR `21.72`, `+7.13%`), C `-O3` `731.54` (IQR `22.69`) -> `794.25` (IQR `27.42`, `+8.57%`), and `floor_exc` `176.28` (IQR `2.14`) -> `247.11` (IQR `9.84`, `+70.83` cycles symmetrically from unconditional canonical CPL0 `DS/ES/SS = 0x10` reload and single-use `PC_SAVED_RSP` consumption on every exception; witness `pushfq` is gated off the hot path). AlienOS beats C `-O3` by `-0.32%` (`7/11` paired wins; SIP `66.74` vs `67.03`, `-0.44%`, `7/11` paired wins).
  - `fault_respawn`: AlienOS `1397.40` (IQR `37.41`) -> `1406.24` (IQR `70.57`, `+0.63%`), C `-O3` `1312.13` (IQR `41.80`) -> `1380.90` (IQR `44.60`, `+5.24%`). Immediately after hardening, AlienOS trailed C `-O3` by `+1.84%` (`1/11` paired wins; SIP `392.10` vs `334.39`, `+17.26%`, `0/11`). General-purpose AIR-L/RA/x86-64 codegen improvements (reducible loop-IV BCE, unattributed `i64` comparison GVN and complements, counted early-exit scan-loop unrolling with exact `0..U-1` tails, inner-loop RPO depth, and unlabeled post-terminator dead-block stripping) then flipped `fault_respawn` to an **11/11 paired sweep beating C `-O3` on both KVM (`1298.00` vs `1348.14` cyc/iter, `-3.72%`, `-8.01%` vs pre-optimization `1410.95`) and SIP (`293.48` vs `339.95` cyc/iter, `-13.67%`, `-24.92%` vs `390.89`)** with zero regressions across the other seven K3 workloads.
  - `smp_ipc_poll`: AlienOS `1043.39` (IQR `21.81`) -> `1031.92` (IQR `37.18`, `-1.10%`), beating C `-O3` `1084.48` (IQR `43.11`) by `-4.85%` (`11/11` paired wins).
  - `virtio_mmio_io`, `virtio_mmio_io_poll`, `smp_tlb_shootdown`, and `smp_ipc`: all stayed flat within `-0.75%..+0.53%` nested-KVM exit noise (After vs Before: `virtio_mmio_io` `100159.85` IQR `805.35` vs `100814.32`, `-0.65%`, `9/11` wins; `virtio_mmio_io_poll` `33996.58` IQR `503.87` vs `33817.27`, `+0.53%`, `4/11`; `smp_tlb_shootdown` `37773.80` IQR `720.87` vs `38059.63`, `-0.75%`, `6/11` wins; `smp_ipc` `37590.72` IQR `420.03` vs `37666.34`, `-0.20%`, `7/11` wins).
  - Committed [`bench/alien_os/results/kvm_md_results.json`](../results/kvm_md_results.json) and published SVGs were subsequently refreshed on cores 32-33 (see the refreshed summary above).
- AlienOS is within about 1-6% of the hardware floor on IPC (+6.0% PCID, +2.0% no-PCID), virtio (+0.3%; +3.6% in poll mode, where the remainder is the device's real work inside the exit), shootdown (+1.1%), and IPI IPC (-1.3% within nested exit noise). On this platform those workloads are bound by `SYSCALL`/`CR3`, nested `KVM_EXIT_MMIO` round trips (about 16k cycles each) and nested xAPIC IPI delivery (about 39k cycles). Polled SMP IPC costs 1.30x the bare one-word cache-line ping-pong floor, which is the price of the ring protocol: sequence-tagged slots, a cached consumer head and release/acquire fences.
- Linux wins wherever the work needs a VM exit in a nested guest: a device doorbell or an IPI. Linux runs one virtualization level up and serves `pwrite`/`pread` from the page cache without any device. Polled cross-core IPC through the kernel is within 12.5% of Linux's kernel-free shared-memory spin.
- Isolation spectrum (IPC round trip): Alien-S direct call `15.6` cycles, ACR actors `213.8`, hardware MMU domains `404.9` (PCID) or `872.0` (no PCID), Linux processes `3581.5` (`eventfd`). Respawn: `311.0` direct, ACR supervisor restart `14963`, hardware domain respawn `1415`, Linux `fork` `151259`.
- Direct calls (one address space) in the refreshed run: Alien-S beats C `-O3` on all 3/3 workloads: **10.1% faster** on `cr3_pcid_ipc` (`15.61` vs `17.36` cycles), **0.3% faster** on `pf_demand_page` (`70.86` vs `71.05` cycles), and **0.9% faster** on `fault_respawn` (`311.03` vs `313.79` cycles).
- Probes in this run: 7 Ring-0 probes (S1/S2 traps, with the Alien-S trap origin checked against the kernel image, plus the refused non-canonical `SYSRET`), 4 isolation probe sets (including Ring-3 SSE and x87 raising `#NM`), and the full defensive hardening probe set on every run (9 hostile doorbell requests, partial-allocation respawn rollback, wrapping counters with negative payloads, LAPIC ISR clear after failed reply, and continuation frame checks). Differential fuzz hash `60cb09d837001fa0`. 1000/1000 stale single-vCPU reads without `INVLPG`, and 0/2000 stale remote reads in the negative control (nested SVM flushes the L2 TLB on IPI delivery). The no-PCID host path is exercised with `KMD_NO_PCID=1`, which hides PCID and INVPCID from the guest CPUID.
