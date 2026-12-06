# AlienOS multi-domain `/dev/kvm` hardware-MMU microkernel benchmark

This benchmark boots a small two-vCPU microkernel under Linux KVM and measures real hardware isolation work: cross-address-space IPC with `CR3` switches (with and without PCID), `#PF` demand paging with `INVLPG`, fault isolation with domain respawn, a virtio-mmio block device, and cross-core xAPIC IPIs for TLB shootdown and IPC. The Ring-0 handlers are compiled Typed Alien-S (S1 checked slices and struct layouts, S2 checked MMIO and hardware fences). The same guest is also run with a bare-metal C (`gcc -O3`) twin of the handlers, and both are compared with host Linux processes doing the analogous work on the same pinned cores. The handlers also run as direct calls in one address space, and AlienOS Layer-2 ACR actors run the IPC and restart workloads. Together these show the cost of each isolation level.

```sh
PATH="$PWD/build:$PATH" alien-run --lib-dir lib bench/alien_os/run_kvm_md_bench.aln WORK [ROUNDS [ITERS [CPU0 [CPU1 [OUT_JSON [OUT_SVG]]]]]]
# the committed results: 3 VMM processes x 9 rounds, base 200000 iterations, cores 20 and 21
alien-run --lib-dir lib bench/alien_os/run_kvm_md_bench.aln /tmp/kvm_md 9 200000 20 21 \
  bench/alien_os/kvm_md_results.json docs/assets/bench-os-linux.svg
```

Requirements: `gcc`, `timeout`, `build/alien-compiler` and `/dev/kvm` with `KVM_CAP_IRQCHIP` and two vCPUs. `build/alien` and `taskset` are needed for the ACR arms. Without `/dev/kvm`, or with `ALIEN_KVM_MD_NO_KVM=1`, the guest arms print `[SKIP]` and the direct-call, Linux and ACR arms still run (exit 0). `ALIEN_KVM_MD_PROCS` (default 3) sets how many independent VMM processes are pooled. For profiling, `KMD_ONLY=<workload>` and `KMD_NO_LINUX=1` restrict the VMM binary.

## Files

| File | Role |
| --- | --- |
| [`kvm_md.h`](kvm_md.h) | Guest physical layout, descriptor and TCB layouts, syscall numbers (shared by C and assembly) |
| [`kvm_md_stubs.S`](kvm_md_stubs.S) | Per-vCPU Ring-0 entry stubs (SYSCALL, 32 exception vectors, 3 IPI vectors), floors, and the Ring-3 domain code |
| [`kvm_md_kernels.aln`](kvm_md_kernels.aln) | Typed Alien-S handlers and the kernel image emitter |
| [`kvm_md_c_kernel.h`](kvm_md_c_kernel.h) | Bare-metal C twin of every handler (same checks; a failed check traps with `ud2`) |
| [`kvm_md_bench.c`](kvm_md_bench.c) | VMM: VM and vCPU setup, page tables, virtio-mmio device model, probes, fuzz, direct-call arms, timing loop |
| [`kvm_md_linux.c`](kvm_md_linux.c) | Host Linux arms, each in a freshly spawned measurement process |
| [`../run_kvm_md_bench.aln`](../run_kvm_md_bench.aln) | Pure-Alien driver: builds, runs, pools processes, checks checksums, prints tables, writes JSON and SVG |
| [`../kvm_md_results.json`](../kvm_md_results.json) | Committed results (schema `alien-os-kvm-md-bench/1`, raw samples included) |

## Guest design

- **Two hardware-isolated domains.** Domains A and B each own a PML4, PDPT, PD and PT. The kernel's 2 MiB identity pages (global, supervisor) and the uncached MMIO window (virtio at `0xd0000000`, xAPIC at `0xfee00000`) are shared. Each domain's Ring-3 window at 1 GiB uses 4 KiB user pages. Code pages are shared read-only image frames. Stack, data and secret pages are private frames from a bitmap-managed pool, and the same virtual address maps to different frames in A and B. With PCID, A uses PCID 1 and B uses PCID 2, and `CR3` writes set bit 63 (no flush). Without PCID, every `CR3` write flushes the user TLB. `EFER.NXE`, `CR4.SMEP` and `CR0.WP` are on. `CR0.TS` is set, so any SIMD use traps (`#NM`) and no vector state can cross domains. The C kernel is built for general registers only, like a production kernel.
- **One stub for every arm.** `kvm_md_stubs.S` holds every privileged instruction (`mov cr3`, `invlpg`, `invpcid`, `sysretq`, `iretq`, the `rep stos` frame clear). Each vCPU gets its own copy, with its own `LSTAR`, IDT, TSS and per-CPU block, so no GS base is needed. A syscall saves the user context into the current TCB and dispatches through that domain's 64-byte descriptor (handler address, continuation kind and six ABI words: kernel objects bound as `(ptr, len)` slices). Only the handler addresses differ between the Alien-S, C and floor arms. Every decision is made in the handler: capability checks, IPC rings, frame allocation, page-table writes, the virtio driver and the IPI protocol.
- **IPC fastpath.** A send handler checks a CapSlot (live, SEND right, endpoint id and epoch) and pushes onto the endpoint's IpcRing. If the result is `>= 0`, the stub switches `CR3` to the receiver and runs the receiver's pending-receive descriptor (an IpcRing pop) before `SYSRET`.
- **Faults.** A Ring-3 `#PF`, `#GP` or `#BP` calls the current TCB's fault descriptor. Domain A's descriptor is the demand pager: it resolves only a not-present user fault inside its window, and the stub then zeroes the frame and returns with `IRETQ`. Domain B's descriptor is the respawner: it revokes every CapSlot, returns every owned frame, rebuilds the window from the image record, allocates fresh stack, data and secret frames, and re-mints the initial capability. The stub then zeroes the new frames, flushes B's PCID (`INVPCID` type 1), resets B's context and resumes A with B's new generation.
- **SMP.** The VMM creates the in-kernel irqchip and two vCPUs, which run in host threads pinned to `CPU0` and `CPU1`. vCPU 1 runs a Ring-3 thread of domain A that keeps the shootdown page hot in its TLB, or a Ring-0 polling server. IPIs are xAPIC `ICR` writes from the S2 `mmio-put-u32!` handler (the destination is latched in `ICR` high). The receiver acknowledges through shared memory and then writes `EOI`.
- **Virtio.** A virtio-mmio v2 block device (one 8-entry split queue, 64-sector RAM disk) is emulated in the VMM. The `QueueNotify` doorbell write is a `KVM_EXIT_MMIO` that completes the request synchronously. The S2 driver publishes the 3-descriptor chain with release fences, rings the doorbell, and then either polls the used ring or reads and acknowledges `InterruptStatus`.

## Workloads and arms

| Workload | One iteration | Arms |
| --- | --- | --- |
| `cr3_pcid_ipc` | A calls B and B replies: 2 SYSCALL, 2 capability checks, 2 ring pushes and pops, 2 `CR3` switches, 2 SYSRET | `floor`, `aos`, `c` with and without PCID; `aos_sip`, `c_sip`; Linux `pipe2`, `AF_UNIX`, `eventfd`, `futex`, `io_uring` (one core); ACR actor ping |
| `pf_demand_page` | Ring-3 write to an unmapped page: `#PF`, frame alloc, PTE, zero 4 KiB, `IRETQ`; read back; unmap syscall with `INVLPG` | `floor_exc` (`int3` round trip), `aos`, `c`, `*_sip`; Linux `mmap`+touch+`munmap`, `MADV_DONTNEED`+touch |
| `fault_respawn` | A calls B with a crash request; B faults (`#PF` on odd, `#GP` on even iterations) and is torn down and respawned | `aos`, `c`, `*_sip`; Linux `fork` or `posix_spawn` + `SIGSEGV` + `waitpid`; ACR supervisor restart |
| `virtio_mmio_io` | 512 B write and read-back of one sector with `InterruptStatus` read and ACK (6 MMIO exits) | `floor_mmio` (6 trapped writes), `aos`, `c`; Linux `pwrite`+`pread` (tmpfs, `O_DIRECT`), `io_uring` |
| `virtio_mmio_io_poll` | the same with used-ring polling (2 MMIO exits) | `floor_mmio` (2 trapped writes), `aos`, `c`; the same Linux arms |
| `smp_tlb_shootdown` | vCPU 0 retargets a shared PTE, IPIs vCPU 1, waits for the acknowledgement after vCPU 1's `INVLPG` | `floor_ipi`, `aos`, `c`; Linux `mprotect` RW to RO with a peer thread reading the page on the other core (only the downgrade is timed), and without the peer |
| `smp_ipc` | cross-core request through a sequence-tagged SPSC ring and an IPI, reply ring polled | `floor_ipi`, `aos`, `c`; Linux `pipe2`, `AF_UNIX`, `eventfd`, `futex`, `io_uring` across two cores |
| `smp_ipc_poll` | the same against a Ring-0 polling server on vCPU 1 (no IPI) | `aos`, `c`; Linux shared-memory spin ring between two processes |

`floor` arms run the identical stubs and hardware path with no kernel work: null IPC handlers, an `int3` exception round trip (`#UD` would not work because KVM always intercepts it), trapped writes to an ignored device register, and an assembly IPI plus acknowledgement.

## Correctness probes (every run, before timing)

- **Isolation (Alien-S and C kernels, with and without PCID).** A reading B's private page (`#PF`, not present), A reading kernel memory (`#PF`, protection violation), A executing `mov cr3` (`#GP`), and A executing an SSE or x87 instruction (`#NM`, from `CR0.TS`) all stop at an unrecoverable fault. An empty slot, a RECV-only cap, a stale-epoch cap and an out-of-range slot are rejected with distinct codes. The legal IPC channel still returns B's secret, and B's data word differs from A's at the same virtual address.
- **S1 and S2 traps in Ring 0.** A truncated endpoint slice (bounds), a ring tail at `2^32-1` (u32 store range) and a misaligned MMIO slice must stop Alien-S in `rt_prim_oob` (its `SYSCALL` return rip must lie in the kernel image, so a Ring-3 `rax=60` cannot pass for a trap) and C in `ud2` at CPL 0. The return path refuses a non-canonical user rip before loading the user stack (the CVE-2012-0217 pattern); a probe boots A at `0x800000000000`.
- **TLB.** On one vCPU, retargeting a cached PTE without `INVLPG` keeps reading the old frame, and after `INVLPG` the new frame is read. Each shootdown iteration checks that vCPU 1 read the new frame. In the negative control, vCPU 1 acknowledges without `INVLPG`. Its stale count is only reported, because nested SVM flushes the L2 TLB on the transitions that deliver the IPI.
- **Agreement.** Every Alien-S and C arm of a workload, in the guest or as direct calls, must produce the same checksum (sum of results folded with an FNV-1a hash of the final kernel objects, page tables, image record and virtqueue), in every pooled process. Every Linux arm must reproduce its closed-form checksum. A 200000-step differential fuzz of the host-callable handlers with edge-case arguments must hash identically. Domain B checks that a fresh instance sees a zeroed data page. The virtio device validates every ring and descriptor address.

## Method and caveats

- Guest arms read `RDTSC` in Ring 3 around the loop. The other arms read the host TSC. Cycles become ns through `KVM_GET_TSC_KHZ` (the host calibration is cross-checked). Arms are interleaved and rotated every round, and Linux and ACR arms rotate too. The medians pool `ALIEN_KVM_MD_PROCS` VMM processes, because host page placement and the hypervisor's placement of vCPUs move medians between processes (cross-core latency varies by up to 3x between processes on this host). Every arm warms up before it is timed.
- The benchmark host is itself a KVM guest, so this VM is nested: every MMIO exit and every IPI crosses two hypervisors. These are architectural ceilings of the platform, and the floor arms measure them directly. Linux runs one virtualization level higher (fewer hops).
- Linux arms do more general work than the microkernel handlers: VMAs, file descriptors, the scheduler, FPU state. They show what full Linux isolation costs, not equivalent kernels. Same-core IPC pins both processes to `CPU0`. Cross-core arms put the peer on `CPU1`. Crash children disable core dumps with `PR_SET_DUMPABLE`, and each arm runs in a freshly spawned process (not a fork of the VMM, whose 64 MiB guest mapping would slow `fork`).
- Workloads other than the PCID-specific IPC arms run with PCID when the guest CPUID offers it, and without it otherwise. `KMD_NO_PCID=1` forces the no-PCID path.
- The Ring-3 exit syscall (`rax >= 16`) ends the whole VM run. This is the harness protocol for collecting results, not a domain-exit primitive. A domain can stop the benchmark but cannot pass for a kernel trap or reach another domain's state.
- Not modeled: FPU and SIMD state (domains are integer-only and `CR0.TS` enforces it), multi-threaded demand paging, and interrupt-driven virtio completion (the device completes synchronously inside the doorbell exit).

## Results (committed run)

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-kvm-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-kvm-1-light.svg"><img src="../../../docs/assets/bench/os-kvm-1-light.svg" alt="AlienOS KVM HW-MMU: CR3+PCID IPC" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-kvm-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-kvm-2-light.svg"><img src="../../../docs/assets/bench/os-kvm-2-light.svg" alt="AlienOS KVM HW-MMU: Demand Page Fault" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-kvm-3-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-kvm-3-light.svg"><img src="../../../docs/assets/bench/os-kvm-3-light.svg" alt="AlienOS KVM HW-MMU: Fault and Respawn" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench/os-kvm-4-dark.svg"><source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench/os-kvm-4-light.svg"><img src="../../../docs/assets/bench/os-kvm-4-light.svg" alt="AlienOS KVM HW-MMU: Cross-Core Poll IPC" width="390"></picture>
</p>

AMD EPYC-Genoa (the CPUID string of a KVM virtual CPU: the host is a VM, so this guest is nested), Linux 6.16.1, cores 20 and 21, 3 VMM processes x 9 rounds, base 200000 iterations, guest TSC 1,547,672 kHz. The table shows median TSC cycles per iteration, with ns in parentheses. "Paired" counts the rounds in which AlienOS beat C in the same process and round (27 pairs).

| Workload | Floor | AlienOS | C `-O3` | AlienOS/C (paired) | Matched Linux | AlienOS speedup |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| `cr3_pcid_ipc` (PCID) | 357.1 | **358.7** (232 ns) | 357.2 | 1.00x (14/27) | `pipe2`, 3576.6 | **10.0x** |
| `cr3_pcid_ipc` (no PCID) | 798.8 | 800.2 | 798.2 | 1.00x (14/27) | | 4.5x |
| `pf_demand_page` | 169.2 (`int3`) | 717.6 (464 ns) | 712.7 | 1.01x (11/27) | `mmap`+touch+`munmap`, 3411.2 | **4.8x** (2.1x vs `MADV_DONTNEED`) |
| `fault_respawn` | | 1201.7 (776 ns) | 1184.8 | 1.01x (4/27) | `fork`+`SIGSEGV`+`waitpid`, 128163.9 | **107x** |
| `virtio_mmio_io` (6 exits) | 96193.9 | 97248.3 | 97072.2 | 1.00x (11/27) | `pwrite`+`pread` tmpfs, 484.2 | 0.005x (1.8x vs `O_DIRECT`) |
| `virtio_mmio_io_poll` (2 exits) | 32230.9 | 32978.3 | 32771.4 | 1.01x (6/27) | same | 0.01x (5.2x vs `O_DIRECT`) |
| `smp_tlb_shootdown` | 37728.5 | 37745.0 | 37710.6 | 1.00x (13/27) | `mprotect` RW to RO with a remote reader, 7177.5 | 0.19x |
| `smp_ipc` (IPI) | 37835.3 | 37921.4 | 37928.0 | 1.00x (14/27) | `futex`, two cores, 11653.3 | 0.31x |
| `smp_ipc_poll` | 851.7 | **1040.3** (672 ns) | 1128.0 | 0.92x (27/27) | shared-memory spin, 1003.6 | 0.96x |

- AlienOS ties the C kernel within ±0.5% on IPC (with and without PCID), virtio, shootdown and IPI IPC, and beats it by 8% on polled SMP IPC (every paired round). Respawn (+1.3%) and demand paging (+1.1%) are small consistent gaps, which come from the handler code generation shown by the direct-call arms below.
- AlienOS is within about 1% of the floor on IPC (+0.4%), virtio (+1.1%; +2.3% in poll mode, where the remainder is the device's real work inside the exit), shootdown (+0.0%) and IPI IPC (+0.2%). On this platform those workloads are bound by `SYSCALL`/`CR3`, nested `KVM_EXIT_MMIO` round trips (about 16k cycles each) and nested xAPIC IPI delivery (about 37k cycles). Polled SMP IPC costs 1.22x the bare one-word cache-line ping-pong floor, which is the price of the ring protocol: sequence-tagged slots, a cached consumer head and release/acquire fences.
- Linux wins wherever the work needs a VM exit in a nested guest: a device doorbell or an IPI. Linux runs one virtualization level up and serves `pwrite`/`pread` from the page cache without any device. Polled cross-core IPC through the kernel is within 4% of Linux's kernel-free shared-memory spin.
- Isolation spectrum (IPC round trip): Alien-S direct call 17.1 cycles, ACR actors 220.9, hardware MMU domains 358.7 (PCID) or 800.2 (no PCID), Linux processes 3435.9 (`eventfd`). Respawn: 246.5 direct, ACR supervisor restart 35048, hardware domain respawn 1202, Linux `fork` 128164.
- Direct calls (one address space) expose handler code differences that the ring crossing hides. C is 5% faster on the IPC handlers and 7% faster on the respawn handler, and the two tie on demand paging. The cause is Alien-S x86-64 code generation: guards inside inlined S1 leaves that the AIR-L optimizer does not fold, loop-invariant guards around volatile loads that are not hoisted, and callee-saved frame setup. See the K3 report for the measured details.
- Probes in this run: 7 Ring-0 probes (S1/S2 traps, with the Alien-S trap origin checked against the kernel image, plus the refused non-canonical `SYSRET`), and 4 isolation probe sets (including Ring-3 SSE and x87 raising `#NM`). Differential fuzz hash `77469038ce3e9df3`. 1000/1000 stale single-vCPU reads without `INVLPG`, and 0/2000 stale remote reads in the negative control (nested SVM flushes the L2 TLB on IPI delivery). The no-PCID host path is exercised with `KMD_NO_PCID=1`, which hides PCID and INVPCID from the guest CPUID.
