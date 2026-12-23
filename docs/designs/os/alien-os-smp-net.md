# AlienOS SMP + VirtIO-Net on x86-64 `/dev/kvm`

This guide covers the multi-vCPU AlienOS guest in [`examples/alien_os/smp_net_x64/`](../../../examples/alien_os/smp_net_x64/README.md): INIT-SIPI-SIPI bring-up of 1, 2, or 4 vCPUs, preemptive LAPIC-timer round-robin scheduling, cross-vCPU TLB shootdown IPIs, and a Typed Alien-S virtio-mmio v2 driver with Ethernet/ARP/IPv4/UDP, echo, HTTP/1.0, and framed RPC.

It also documents [`tests/os/run_os_smp_net_test.aln`](../../../tests/os/run_os_smp_net_test.aln) and [`bench/alien_os/run_smp_net_bench.aln`](../../../bench/alien_os/run_smp_net_bench.aln). See [`alien-os-design.md`](alien-os-design.md), [`os-boot.md`](../../os-boot.md), and [`alien-s.md`](../../alien-s.md).

<p align="center"><img src="../../assets/charts/bench-os-smp-net.svg" alt="AlienOS SMP and virtio-net benchmark: UDP echo round trips, per-frame leaf cost, preemptive scheduling and TLB shootdown latency" width="420"></p>

## Quickstart

```sh
export PATH="$PWD/build:$PATH"
build/alien-run --lib-dir lib tests/os/run_os_smp_net_test.aln            # 69 checks
WORK=$(mktemp -d)
build/alien-run --lib-dir lib examples/alien_os/smp_net_x64/build_smp_net.aln "$WORK"
"$WORK/kvm_smp_net" --kernel "$WORK/smpnet-aos.elf" --cpus 4 --script-text $'smp\nsched 300 6 1000\nshoot 32\nhalt\n'
build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  bench/alien_os/results/smp_net_results.json docs/assets/charts/bench-os-smp-net.svg
```

Requirements: `cc`, `as`, `ld`, `build/alien-compiler`, `build/alien-ir-verify` (the build fails closed without it), `/dev/kvm` with `KVM_CAP_IRQCHIP` (rootless; no TAP device or `NET_ADMIN`), and `taskset` for benchmarks. Missing optional prerequisites print `[SKIP]`.

## 1. Components

- **`net_emit.aln`:**
  - Typed Alien-S leaves and emitter covering the virtio-net driver, network stack and services, scheduler core, and LAPIC timer, IPI, and TLB shootdown protocol.
  - Emits the x86-64 leaf blob at the compiler's checked text VMA (`0x4000c0`), an assembler export wrapper, and x86-64 and AArch64 MIR dumps.
- **`build_smp_net.aln`:**
  - Unlinks stale outputs before emitting, then gates linking on `alien-ir-verify --strict-unpriv` (45/45 x86-64 and 45/45 AArch64 leaf functions with identical names) and exact `.globl` export parity (21 wrapper exports verified in both dumps).
  - Supports `--check-mir WORK [VERIFIER]` to re-run only the verification gate.
- **`net_c.c`:** Bare-metal C twin of all 21 exported leaves (`gcc -O3 -mgeneral-regs-only`) with identical layouts, S1 capability rules (retired objects never resurrect, epochs saturate to `-1`, non-positive epochs never authorize), and modulo-2^64 cursors; failed checks trap with `ud2`.
- **`smp_entry.S`:** Xen PVH 32-bit entry, kernel page tables and long mode, real-mode AP trampoline at `0x8000`, uniform 22-quadword trap frame stubs with `SWAPGS`, and Ring-3 domain code.
- **`smp_kernel_leaves.aln`:** Freestanding Typed Alien-S Ring-0 leaves (`16/16` `--strict-unpriv` x86-64 MIR leaves, `smp-kernel-leaves.o`) for kernel W^X page tables, PVH cmdline/decimal parsing, per-CPU GDT/TSS/IDT setup and live CR0/CR4/EFER checks, domain setup, expected O(n) 3-way quickselect latency stats, witness fault validation, and port-table lookup.
- **`smp_kernel.c`:** Freestanding glue for per-CPU GDT, TSS, and IST stacks, `IA32_GS_BASE`, xAPIC setup, AP bring-up, per-domain page tables, scheduler/shootdown orchestration, and the serial shell.
- **`kvm_smp_net_{main,cli,frames,wire}.aln`, `kvm_smp_net.c`, `vmm_vnet.h`, `wire_frames.h`, `vnet_unit_test.aln`:** Rootless VMM combining Pure-Alien strict CLI parsing and the 405-check scripted wire client (`kvm_smp_net_{main,cli,frames,wire}.aln`) with thin C multi-vCPU KVM/VirtIO-Net shims (`kvm_smp_net.c`, 64 MiB RAM, 1..4 vCPU threads on the in-kernel irqchip, line-buffered COM1, ACPI poweroff, and VirtIO 1.2 network device `vmm_vnet.h` + `vnet_unit_test.aln`).
- **`net_linux.c`, `leaf_bench.c`, `leaf_security_test.aln`:** Linux socket baselines, direct-call leaf benchmark, and Pure-Alien negative security parity probe across both twins (with a thin C blob/trap shim [`leaf_security_shim.c`](../../../examples/alien_os/smp_net_x64/leaf_security_shim.c)).

The guest links the exact same entry stubs and glue twice, once against the Alien-S blob (`smpnet-aos.elf`) and once against the C twin (`smpnet-c.elf`).

## 2. SMP bring-up

- **BSP:**
  - Enters `boot32` via the Xen PVH note with `EBX = hvm_start_info` and command line `cpus=N tsc_khz=K` (from `KVM_GET_TSC_KHZ`).
  - Maps 1 GiB of global 2 MiB supervisor pages plus the uncached 3..4 GiB device window, clears `EFER.SCE`, enables PAE, PGE, `EFER.LME|NXE`, and `CR0.PG|WP|NE|TS|MP|PE`, and enters long mode.
  - Before starting APs, `protect_kernel` demotes pages covering the trampoline, kernel image, and Alien-S leaves to 4 KiB W^X pages, unmaps page 0, and sets `NX` on all data and MMIO mappings.
- **APs:**
  - Created after `KVM_CREATE_IRQCHIP`, so KVM holds APs in wait-for-SIPI. The BSP sends INIT, waits 10 ms, and sends SIPI with vector `0x08` (plus a second SIPI after 200 ms if needed) through `ipi_send`.
  - Each AP starts in real mode at `0x0800:0000`, loads a trampoline GDT with Accessed bits pre-set (keeping the page RX under `CR0.WP`), transitions to long mode on a shared `.bss` bootstrap stack one AP at a time, and calls `ap_main` on its own 16 KiB LAPIC-indexed stack.
- **Per-CPU state and isolation:**
  - Every CPU owns a GDT and 64-bit TSS: `RSP0` handles Ring-3 exceptions, IST1 handles `#DF`, IST2 handles timer/shootdown/kick vectors, and **IST3** (`nmi_stacks[c]`) handles fatal NMIs (`isr_2`) via a lock-free, GS-independent shutdown write (`G_SHUTDOWN_NMI` to `G_SHUTDOWN_PORT`).
  - Each CPU enables `CR0.TS|MP` (trapping Ring-3 x87/SSE so vector state cannot leak) and advertised `CR4.SMEP|SMAP|UMIP`, sets `IA32_GS_BASE` to its per-CPU block, keeps `IA32_KERNEL_GS_BASE = 0` for Ring 3, and executes `SWAPGS` on Ring-3 trap entry/exit.
- **Flag discipline:**
  - The BSP and every AP load `RFLAGS = 2` as soon as they have a stack, clearing `AC`, `DF`, `IF`, `TF`, `NT`, and `IOPL`.
  - Every trap stub clears `RFLAGS.AC` (`pushfq`/`popfq`, working with or without SMAP) and `DF` before Ring-0 C code runs.
  - Ring-3 domains deliberately set `DF` and `AC`; every Ring-0 entry (`kernel_main`, `ap_main`, `trap_dispatch`) checks `RFLAGS` so `sched` and `prot` verify `dirty_traps > 0` and `flag_leaks = 0`.
- **Exception vectors & boot checks:**
  - All 32 architectural exception vectors have dedicated stubs matching their error-code shape (including `#VC` and `#SX`). User-triggerable vectors (`#DE`, `#DB`, `#BP`, `#OF`, `#BR`, `#UD`, `#NM`, `#TS`, `#NP`, `#SS`, `#GP`, `#PF`, `#MF`, `#AC`, `#XM`, `#CP`) retire the domain; `#DF`, `#MC`, reserved, and virtualization vectors panic even from Ring 3.
  - PVH `start_info` and its command line must lie in `[0x1000, 0x7000)` (never page 0), and decimal parsing saturates instead of wrapping.
  - Boot verifies `gs:0` (self pointer) and `gs:8` (CPU index), printing `gs=ok`; `prot` checks live per-CPU `CR0`, `CR4`, `IA32_EFER`, `CR3 == kernel_pml4`, W^X, page-0 unmapping, and `nmi_ist=1` across all online CPUs (filtering duplicate kicks via `prot_req_gen`).

## 3. Preemptive round-robin scheduler

- **Domains:** Each domain owns its own PML4, PDPT, PD, and PT. Kernel (`PDPT[0]`) and device (`PDPT[3]`) mappings are shared; the 1 GiB user window maps a shared RX code page, a private RW/NX data page, and a shared page for shootdown probes.
- **Timer:** Each CPU programs its LAPIC timer in periodic mode at vector `0x30`, calibrated against TSC (about 1 GHz on KVM), using a 1 ms quantum in tests and benchmarks.
- **Context switch & faults:**
  - The timer stub saves the 22-quadword frame and calls `sched_tick` under one spinlock to save the outgoing context, pick the next runnable affinity-matching domain after the CPU's round-robin cursor, load its context, and update counters.
  - Glue switches `CR3` (serializing the current-domain store) and sends EOI via `lapic_eoi`. Ring-3 faults call `sched_fault` to record vector, CPU, `CR2`, RIP, and error code, retire the domain, and schedule the next one.
- **No starvation:** `sched <ms> <counters> <quantum_us>` runs domain 0 (`jmp .` pinned to vCPU 0) alongside counting domains (odd pinned to vCPU 0, even floating), passing only if the spinner is preempted and every counter advances.

## 4. TLB shootdown on capability revocation

`shoot <iters>` runs one probe domain per AP reading the shared page at `U_SHARED` in a loop while its S1 `CapSlot` over `ObjEntry` is live. Each revocation executes four steps:

1. **Unmap & revoke:** Under the scheduler lock, `tlb_unmap` clears each probe's PTE, `obj_revoke_all` bumps the object epoch (invalidating all derived capabilities), and the BSP records CPUs currently running a probe. Later switches reload `CR3` after unlock and see the cleared PTE.
2. **Shootdown IPI:** `tlb_shoot` publishes the address and new sequence number with release ordering and sends vector `0x40` (using all-excluding-self ICR shorthand when targeting all other CPUs, else per-CPU IPIs). `tlb_wait` spins until all targets acknowledge.
3. **Target flush:** Each target reads the sequence (acquire), reads the address, executes `INVLPG`, stores the captured sequence after a full fence in `tlb_ack`, and sends EOI.
4. **Fault & final state:** Every probe must fault with vector 14 (`CR2 = U_SHARED`, not-present user read, matching CPU/RIP, magic last read), executing at most one already-in-flight iteration past acknowledgement. Non-final iterations re-mint and restart probes; after the final iteration, probes remain `DS_FAULTED` with zero `U_SHARED` PTE and failing `cap_check` (`final_revoked=1`).

## 5. VirtIO-Net device and Typed Alien-S driver

- **Device (`vmm_vnet.h`) & VMM validation (`kvm_smp_net.c`):**
  - VirtIO-MMIO v2 at `0xd0000000` (`DeviceID = 1`, `VIRTIO_NET_HDR_SIZE = 12`), offering only `VIRTIO_F_VERSION_1`, `VIRTIO_F_IN_ORDER`, and `VIRTIO_NET_F_MAC`, with queue 0 (RX) and queue 1 (TX) up to 256 entries over `socketpair(AF_UNIX, SOCK_DGRAM)`.
  - Every ring and buffer GPA is confined to `[G_NET + NET_DMA_OFF, G_NET + NET_LEN)` (`vnet_gpa`, non-overlapping with active rings). Because `NET_DMA_OFF = 0x1000`, the guest control page (header, counters, port table, S1 capability/object tables) is never device-visible.
  - Descriptor fields and avail entries are read once via single-copy atomic loads on a page-congruent host mapping. `QueueReady` accepts only `0` or `1`, validates alignment and disjointness, and resets cursors on toggle.
  - `Status` enforces VirtIO 1.2 monotonic transitions (`ACKNOWLEDGE|DRIVER`, `FEATURES_OK`, `DRIVER_OK` requiring both queues ready). No frame moves before `DRIVER_OK`.
  - Descriptor chains detect cycles with a 256-bit visited mask and reject zero-length, oversized (`> 1526` B), or invalid-flag descriptors; malformed requests or out-of-window avail indices latch `DEVICE_NEEDS_RESET` and `vnet.broken` (failing the VM). A guest seeing a malformed used ring calls `vnet_reset`.
  - `kvm_smp_net.c` validates `KVM_EXIT_IO` metadata (byte-wide COM1, single 16-bit shutdown OUT, all other ports fail closed), `KVM_EXIT_MMIO` (4-byte aligned within the 512-byte window), `KVM_GET_VCPU_MMAP_SIZE`, strict CLI ranges (exit `2` on invalid args), and byte-by-byte COM1 recognition of `net: ready` across 511-byte flushes.
- **ELF64 loader:**
  - Reads the kernel image into host memory once and validates everything before opening `/dev/kvm`, writing zero guest bytes on rejection.
  - Requires ELF64 LSB x86-64 `ET_EXEC`, no `PT_INTERP`/`PT_DYNAMIC`/`PT_TLS`, overflow-safe spans, `p_filesz <= p_memsz`, `PF_R` set with no `W+X`, power-of-two `p_align >= 4096` congruent with `p_vaddr`, identity linking (`p_vaddr == p_paddr`), and no overlap with page 0, PVH, DMA, domain pool, or sibling segments (and no shared 4 KiB page with differing W/X flags).
  - Strict `XEN_ELFNOTE_PHYS32_ENTRY` (`descsz == 4`) must match `e_entry` inside file-backed executable bytes.
- **Transport modes:**
  - **Doorbell (`notify`):** `QueueNotify` traps to the vCPU thread for synchronous TX; a blocking RX thread fills receive buffers.
  - **`poll` mode:** Device sets `VIRTQ_USED_F_NO_NOTIFY` and one device thread busy-polls socket and TX avail ring; guest sets `VIRTQ_AVAIL_F_NO_INTERRUPT` and polls used rings with zero steady-state VM exits.
- **Typed Alien-S driver (`vnet_init`, `net_poll`):**
  - `vnet_init` checks `MagicValue`, `Version`, and `DeviceID` before writing, resets the device, negotiates MAC, `VERSION_1`, and `IN_ORDER`, configures both 64-entry split queues, posts 2 KiB RX buffers, reads MAC under stable `ConfigGeneration`, and sets `DRIVER_OK`.
  - `net_poll` drains up to 32 RX buffers after reading both RX/TX used indices before a single acquire fence, verifies `12 <= len <= 1526`, runs the stack, queues replies, reposts buffers, publishes avail indices after `fence-rel`, runs `fence-seq` (`mfence`) before checking suppression flags, and rings `QueueNotify` only when requested. All register accesses use checked `mmio-load-u32`/`mmio-put-u32!`.

## 6. Network stack and services

- **Ethernet:** Accepts `14..1514` B frames unicast to the device MAC or broadcast (broadcast allowed only for ARP, even if device MAC is `ff:ff:ff:ff:ff:ff`).
- **ARP:** Answers requests for `10.0.2.15` (`htype 1`, `ptype 0x0800`, lengths 6/4, opcode 1); the Alien-S leaf packs adjacent reply fields into 64-bit stores inside the checked 54-byte TX window.
- **IPv4:** Requires version 4, `IHL >= 5` (skipping options), consistent length, zero RFC 791 reserved flag (`0x8000`), no fragmentation (`(flags_frag & 0xbfff) == 0`), matching destination IP, and valid header checksum.
- **UDP:** Checks `8 <= ulen <= tot - ihl` and nonzero pseudo-header checksums using RFC 1071 little-endian word sums accumulated in registers to avoid store-to-load stalls. Replies carry DF, TTL 64, fresh IP id, and both checksums.
- **Capability-gated services:** Each port binds a `CapSlot` + `ObjEntry` checked on every datagram via `svc_cap_ok` (S1 `cap_check` rule):
  - **Port 7 (UDP echo):** echoes payload verbatim.
  - **Port 80 (HTTP/1.0 echo):** `GET /path HTTP/1.0\r\n` or `HTTP/1.1\r\n` (path `<= 1024` B) returns `200` `text/plain` with the path; malformed requests return `400`.
  - **Port 9000 (framed RPC):** big-endian header (`ARPC`, op, id, two 64-bit args) supporting add, FNV-1a of trailing bytes, received frame count, echo, and loop stop.
- **Revocation:** `netcap revoke 80` bumps port 80's object epoch so HTTP datagrams drop while echo and RPC keep running; `netcap grant 80` mints a new capability at the updated epoch.

The Pure-Alien wire client (`kvm_smp_net_{frames,wire}.aln`) computes independent big-endian checksums, verifies every reply field, and follows each expected drop with a witness echo.

Its three-phase suite validates ARP edge cases, nine echo sizes (up to 1,472 B), zero checksum, IPv4 options, bad checksums, fragments, reserved flag `0x8000`, foreign/multicast/broadcast MACs, malformed IPv4/UDP headers, unbound ports, IPv6, a 48-frame burst, 300 ring-wrapping echoes, nine HTTP cases, seven RPC cases, and port-80 revoke/re-grant phases.

## 7. Verification

`tests/os/run_os_smp_net_test.aln` (accepting `--require-kvm` to fail closed on non-host skips) builds everything and runs **69 checks** (`69/69` passing on `/dev/kvm`):

- **VirtIO 1.2 & DMA aperture unit tests (`vnet_unit_test.aln`):**
  - Tests invalid status transitions, `FEATURES_OK`/`DRIVER_OK` gating, queue mutations while ready, ring overlaps, `QueueReady` cursor resets, TX `EAGAIN` retry, oversized/empty RX drops, and cyclic/chained/invalid TX descriptors.
  - Verifies strict DMA aperture confinement, 16-bit avail/used wraparound (`test_aperture_and_wrap`), control-page exclusion (`test_control_page_exclusion`), and page-congruent host mappings (`test_driver_ok_gate`).
- **ELF64 loader, CLI & port policy:**
  - Rejects malformed kernel ELFs and non-regular paths (`W+X`, executable `PT_GNU_STACK`, missing `PF_R`, invalid `p_flags`/`p_align`, non-identity segments, PA 0, `filesz > memsz`, overlaps with PVH/DMA/domain pool/trampoline, overflow spans, bad `PT_NOTE`, `e_entry` mismatches, FIFO/directory paths) with exit `1` before `/dev/kvm` is opened (`--kvm-dev /nonexistent/...`, never `77`).
  - Verifies `EXIT_NO_KVM` (`77`), strict CLI exit `2` with `Usage:`, pre-KVM `--script` snapshotting, and `io-test` unmodeled/bad-width port rejection.
- **Build MIR gate:**
  - Verifies `MIR-GATE PASS x64=45/45 a64=45/45 exports=21/21 parity=ok` via offset-0 `IR-VERIFY PASS (`, structural MIR parsing, canonical `.elf.map`, and `.S` export parity.
  - Re-runs `build_smp_net.aln --check-mir` on pristine and tampered artifacts (dumps, maps, wrappers, blobs, missing/fake verifiers) and confirms C-twin symbol exports with `nm`.
- **COM1 flush & `net: ready` split:** 126 blank prompts split `net: ready` across the 511-byte boundary (columns 508..517) with all three wire phases passing; 130 blank lines verify atomic chunk flushing with zero dropped characters.
- **Boot, architectural witnesses & CPUID negatives:**
  - Boots both twins with 1, 2, and 4 vCPUs (`apic=0,1,2,3 gs=ok,ok,ok,ok`), passes repeated 4-vCPU `prot` checks (`cr0_ts=1`, `smep=1`, `smap=1`, `wx=1`, `no_sce=1`, `nmi_ist=1`, `flag_leaks=0`, `page0=unmapped`), and runs Ring-3 `witness` (`dirty_traps=3 flag_leaks=0` plus `sgdt -> #GP` `umip_vec=13` or `skip-host`).
  - Live `--nosmap` and `--noumip` controls confirm `CR4.SMAP`/`CR4.UMIP` clear cleanly while `pushfq`/`popfq` stubs maintain `flag_leaks=0`.
- **Fatal NMI IST3 gate:** `nmi-test` on 4 vCPUs verifies dedicated IST3 exits with `guest halted on NMI` (exit `1`, no panic, no shell return).
- **Scheduler, SMP race & shootdown stress:**
  - `sched 200 6 1000` passes on 1, 2, and 4 vCPUs (`dirty_traps == ticks - idle_ticks`, `flag_leaks = 0`), plus a 4-vCPU stress run of 16 domains at 200 us quantum interleaved with 192 TLB shootdowns (576 remote faults).
  - 24 back-to-back `shoot 1` and 12 `sched 1 2 50` runs on 4 vCPUs pinned to 2 host CPUs check fault publication, latched ticks, and AP stop handshakes; `shoot 32` passes on 2 and 4 vCPUs with `final_revoked=1`.
- **Network & stdout atomicity:** Three-phase wire suite (405 checks) passes for both twins in `poll` and `notify` modes with identical reply digests, plus repeated `poll` (5x) and `notify` (3x) stability checks.
- **Leaf edge & negative security parity (`leaf_security_test.aln`):**
  - Direct host probe checks `net_poll` with `budget <= 0`, strict CRLF `HTTP/1.0`/`HTTP/1.1` version parsing, malformed framed RPC `op == 1`, and the broadcast-MAC demux matrix across both twins for byte-identical net regions.
  - Hostile input matrix verifies retired-object non-resurrection, `INT64_MAX` saturation to `-1`, forged `cap_check` epochs (`-1`, `0`, `-5`, `INT64_MIN`), scaling overflow, short/negative lengths, corrupted used rings and 16-bit wraparound, bad device bring-up, `csum_fold` edges, corrupted scheduler state, and 22 inputs that must trap on `ud2` inside each twin's own code (`SIGILL` verified in child processes).
  - Seeded differential fuzzer executes 200,000 capability ops with table corruption and 50,000 mutated frame polls across both twins requiring byte-identical memory and results.
- **Bounds trap:** A truncated 64-byte checksum slice stops in the Alien-S leaf with `#UD` (`rt_prim_oob`), reported as `(Alien-S bounds trap)`.
- **`alien-ir-verify --strict-unpriv`:**
  - **45/45 x86-64 and 45/45 AArch64** leaves pass directly with zero exclusions (`xa-dump-air-a64-s-mir-to` for AArch64; exact emitted instruction lists for x86-64). Missing compiler or verifier binaries fail closed.
  - CFG-exact CRF `cs -> r11` demotion in [`src/xa_be_x64_opts_a.aln`](../../../src/xa_be_x64_opts_a.aln) eliminates frameless `rbx` saves in `vnet_init`, `sched_fault`, and `tlb_wait` and enables tail-call emission in `sched_fault`.

## 8. Benchmark

The benchmark driver pins processes to four CPUs `BASE..BASE+3` from `SMP_NET_CPU_BASE` (default `16`):

- 1-vCPU guest / Linux server: `BASE`
- Device thread / `leaf_bench`: `BASE+1`
- Wire client / Linux client: `BASE+2`
- 2- and 4-vCPU guests: `BASE..BASE+3`

The committed capture ([`bench/alien_os/results/smp_net_results.json`](../../../bench/alien_os/results/smp_net_results.json), schema `alien-os-smp-net-bench/1`) pins CPUs 72..75 on a 192-CPU AMD EPYC-Genoa host (nested L2 KVM, Linux 6.16.1, recorded host loadavg `43.60 38.80 49.34` before -> `29.77 35.59 46.79` after).

Each of 31 rotated rounds runs all 18 arms: 2,000 timed round trips per latency arm, 16,000-frame throughput (32 in flight), 20,000 direct-call leaf iterations, a 200 ms scheduler run, or 64 TLB shootdowns. Figures are medians across rounds; paired ratios are medians of same-round Alien-S/C ratios.

Reproduce into a scratch directory:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
SMP_NET_CPU_BASE=72 taskset -c 72-75 build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  "$WORK/smp_net_results.json" "$WORK/bench-os-smp-net-raw.svg"
```

### 8.1 Network: AlienOS vs C -O3 guest

- **Poll mode (zero steady-state VM exits):** Same-round paired medians stay within 0.5% of bare-metal C `-O3` (`1.000x`-`1.005x` latency, `1.001x` throughput, 16/31 wins), while raw median throughput differs by -3.6% (`351.5` vs `364.5 kpps`, raw ratio `0.964x`) and raw median latencies are within 0.0%-1.02% (`10.89` vs `10.81 us` on 64 B echo, `11.80` vs `11.80 us` on RPC add, `11.90` vs `11.78 us` on HTTP GET, `15.03` vs `14.91 us` on 1,472 B echo).
- **Doorbell mode (`notify`):** AlienOS edges C `-O3` on both raw and paired medians across all 5 metrics (`0.984x`-`0.994x` paired / `0.981x`-`0.992x` raw latency, `1.011x` paired / `1.007x` raw throughput, winning 17-22/31 rounds); each TX adds one nested `KVM_EXIT_MMIO` (~12.5 us per round trip).
- **Guest cycle share:** Raw medians are `1,531` Alien-S vs `1,529` C cycles per frame (`1.001x` raw), with a `0.987x` paired median around `net_poll` (Alien-S winning 22/31 rounds).

<details>
<summary>Full network matrix: AlienOS vs C -O3 (poll & doorbell modes)</summary>

- **UDP echo, 64 B:**
  - **AlienOS poll:** 10.89 us
  - **C -O3 poll:** 10.81 us
  - **Alien-S/C (raw / paired, wins):** 1.008 / 1.000 (14/31)
  - **AlienOS doorbell:** 23.35 us
  - **C -O3 doorbell:** 23.55 us
  - **Alien-S/C (raw / paired, wins):** 0.992 / 0.991 (17/31)
- **RPC add:**
  - **AlienOS poll:** 11.80 us
  - **C -O3 poll:** 11.80 us
  - **Alien-S/C (raw / paired, wins):** 1.000 / 1.000 (14/31)
  - **AlienOS doorbell:** 23.59 us
  - **C -O3 doorbell:** 23.82 us
  - **Alien-S/C (raw / paired, wins):** 0.990 / 0.994 (18/31)
- **HTTP/1.0 GET:**
  - **AlienOS poll:** 11.90 us
  - **C -O3 poll:** 11.78 us
  - **Alien-S/C (raw / paired, wins):** 1.010 / 1.005 (12/31)
  - **AlienOS doorbell:** 23.58 us
  - **C -O3 doorbell:** 24.05 us
  - **Alien-S/C (raw / paired, wins):** 0.981 / 0.984 (22/31)
- **UDP echo, 1472 B:**
  - **AlienOS poll:** 15.03 us
  - **C -O3 poll:** 14.91 us
  - **Alien-S/C (raw / paired, wins):** 1.008 / 1.002 (14/31)
  - **AlienOS doorbell:** 26.75 us
  - **C -O3 doorbell:** 27.24 us
  - **Alien-S/C (raw / paired, wins):** 0.982 / 0.989 (19/31)
- **Throughput, 64 B, 32 in flight (kpps, higher is better):**
  - **AlienOS poll:** 351.5
  - **C -O3 poll:** 364.5
  - **Alien-S/C (raw / paired, wins):** 0.964 (-3.6%) / 1.001 (16/31)
  - **AlienOS doorbell:** 222.1
  - **C -O3 doorbell:** 220.6
  - **Alien-S/C (raw / paired, wins):** 1.007 / 1.011 (20/31)

</details>

### 8.2 Network: AlienOS vs Linux on the same CPUs

- **64 B UDP echo:** AlienOS poll (**10.89 us**) is **1.84x faster** than Linux UDP loopback (20.00 us) and **1.44x faster** than a blocking Linux Unix socketpair server (15.68 us).
- **RPC add:** AlienOS poll (**11.80 us**) beats Linux UDP loopback (20.06 us) and blocking Unix socketpair (15.91 us).
- **HTTP/1.0 GET:** AlienOS poll (**11.90 us**) beats Linux UDP loopback (20.23 us) and blocking Unix socketpair (16.03 us).
- **1472 B UDP echo:** AlienOS poll (**15.03 us**) beats Linux UDP loopback (20.39 us) and blocking Unix socketpair (16.54 us).
- **64 B throughput (32 in flight):** AlienOS poll (**351.5 kpps**) delivers **1.63x** Linux UDP loopback throughput (215.2 kpps).
- **Wire floor:** A busy-spinning Linux Unix socket server (8.19 us / 470.3 kpps) sets the floor for this VMM's Unix-socketpair wire; the guest path adds one device-thread hop (~2.7 us at 64 B).

<details>
<summary>Full AlienOS vs Linux baseline table</summary>

- **UDP echo, 64 B:**
  - **AlienOS poll:** 10.89 us
  - **Linux UDP loopback:** 20.00 us
  - **Linux Unix socketpair:** 15.68 us
  - **Linux Unix, spinning server:** **8.19 us**
- **RPC add:**
  - **AlienOS poll:** 11.80 us
  - **Linux UDP loopback:** 20.06 us
  - **Linux Unix socketpair:** 15.91 us
  - **Linux Unix, spinning server:** **7.66 us**
- **HTTP/1.0 GET:**
  - **AlienOS poll:** 11.90 us
  - **Linux UDP loopback:** 20.23 us
  - **Linux Unix socketpair:** 16.03 us
  - **Linux Unix, spinning server:** **9.34 us**
- **UDP echo, 1472 B:**
  - **AlienOS poll:** 15.03 us
  - **Linux UDP loopback:** 20.39 us
  - **Linux Unix socketpair:** 16.54 us
  - **Linux Unix, spinning server:** **9.61 us**
- **Throughput, 64 B (kpps):**
  - **AlienOS poll:** 351.5
  - **Linux UDP loopback:** 215.2
  - **Linux Unix socketpair:** **470.9**
  - **Linux Unix, spinning server:** 470.3

</details>

### 8.3 Leaf code generation: direct calls, no VM exits

`leaf_bench` invokes the executable Alien-S blob and the C `-O3` twin directly on identical frames with a simulated in-order device, reporting trimmed-mean cycles per frame and asserting byte-identical reply frames, headers, counters, and scheduler tables.

- **Committed capture (`bench/alien_os/results/smp_net_results.json`):** Alien-S beats GCC `-O3` on all **7/7** direct-call workloads with a **`0.946x` paired geomean** (`0.947x` raw geomean; `0.896x` paired / `0.899x` raw on 1,472 B UDP echo to `0.997x` paired / `0.995x` raw on ARP); HTTP/1.0 GET (`29/31`), 1,472 B UDP echo (`28/31`), 64 B echo (`28/31`), 32-frame batch (`28/31`), and `sched_tick` (`27/31`) all win decisively. The compact 6-bar mobile SVG leaf panel ([`docs/assets/charts/bench-os-smp-net.svg`](../../assets/charts/bench-os-smp-net.svg)) plots `sched_tick` alongside the 5 network leaves, while all 7 direct-call leaves (including `rpc_add`) remain in the prose and JSON.
- **Historical standalone hardened-twin capture (prior CPU-24 run, 31 rotated rounds, median of 3 runs):** Alien-S kept **7/7 wins at `0.936x` geomean** (`0.9360x`, `0.9356x`, `0.9347x`), confirming wins held against the hardened C twin (`sched_tick` 69.64 cycles, 1,472 B UDP echo 573.0 cycles). S1 capability leaves run during setup only.

<details>
<summary>Full 7-workload direct-call leaf table (committed capture)</summary>

- **`sched_tick` (7 runnable domains):**
  - **Alien-S:** **65.24 cycles**
  - **C -O3:** 70.59 cycles
  - **Alien-S/C (Alien-S wins):** 0.926 (27/31)
- **UDP echo, 1472 B:**
  - **Alien-S:** **472.04 cycles**
  - **C -O3:** 525.13 cycles
  - **Alien-S/C (Alien-S wins):** 0.896 (28/31)
- **HTTP/1.0 GET:**
  - **Alien-S:** **170.49 cycles**
  - **C -O3:** 189.08 cycles
  - **Alien-S/C (Alien-S wins):** 0.903 (29/31)
- **UDP echo, 64 B:**
  - **Alien-S:** **154.32 cycles**
  - **C -O3:** 157.33 cycles
  - **Alien-S/C (Alien-S wins):** 0.977 (28/31)
- **RPC add:**
  - **Alien-S:** **151.95 cycles**
  - **C -O3:** 153.34 cycles
  - **Alien-S/C (Alien-S wins):** 0.987 (23/31)
- **ARP reply:**
  - **Alien-S:** **110.40 cycles**
  - **C -O3:** 111.01 cycles
  - **Alien-S/C (Alien-S wins):** 0.997 (17/31)
- **UDP echo, 64 B, 32 frames per poll:**
  - **Alien-S:** **53.21 cycles**
  - **C -O3:** 56.55 cycles
  - **Alien-S/C (Alien-S wins):** 0.942 (28/31)

</details>

<details>
<summary>Historical hardened C twin paired Alien-S/C medians (prior CPU-24 capture, 31 rounds, median of 3 runs)</summary>

- **`sched_tick` (7 runnable domains):** 0.930x
- **UDP echo, 1472 B:** 0.872x
- **HTTP/1.0 GET:** 0.889x
- **UDP echo, 64 B:** 0.986x
- **RPC add:** 0.982x
- **ARP reply:** 0.963x
- **UDP echo, 64 B, 32 frames per poll:** 0.937x
- **Geomean:** **0.936x**

</details>

Key hot-path and codegen techniques (leaving the C twin and protocol checks unchanged):

- Per-frame leaves check buffer windows once against constants so the Alien-S expander elides inner header checks.
- The checksum loop advances 16 bytes per step, inlines the 20-byte IPv4 header checksum, and accumulates IPv4/UDP reply checksums in registers to avoid store-to-load stalls.
- `net_poll` reads both RX and TX used indices before a single acquire fence, avoiding per-frame `lfence` stalls.
- `tail-leaf` and `splice-into!` inline per-frame leaves into `net_poll`, building reply headers directly in the receive path.
- Leaf codegen uses shared base-pointer displacements, static narrow-store range proofs, literal MMIO alignment propagation, spill-load ALU folding, and unused callee-saved trimming.
- Leaf layout preserves alignment proofs across `net_poll`, uses a bottom-tested batch loop, shares TX buffer base pointers, uses fixed-slot port lookup, and keeps cold copy/hash loops out of line.

### 8.4 SMP scheduling and shootdown

- **Preemptive scheduling work (higher is better):**
  - 1 vCPU: **405.2 M/s** vs C 405.2 M/s (`1.000x` raw / `1.017x` paired, 17/31).
  - 2 vCPUs: **831.0 M/s** vs C 843.6 M/s (`0.985x` raw / `0.984x` paired, 14/31).
  - 4 vCPUs: **1,721.9 M/s** vs C 1,722.2 M/s (`1.000x` raw / `1.002x` paired, 16/31).
- **Scaling:** Alien-S scales **2.05x** (1 -> 2 vCPUs) and **4.25x** (1 -> 4 vCPUs); the vCPU-0 spinner is preempted 29, 36, and 50 times in 200 ms.
- **Tick cost (1 vCPU):** **11,211** Alien-S vs **11,017** C median cycles (`1.018x` raw / +1.8%, **`1.000x` paired median ratio**, `15/31` wins). Compared with the directly measured `leaf/sched_tick` direct call (**65.24 cycles** Alien-S vs **70.59 cycles** C, `0.924x` raw / `0.926x` paired, 27/31 wins), `sched_tick` itself accounts for `< 1%` of the ~11,000-cycle KVM timer tick (the remaining `>99%` is unattributed glue/EOI/VM-exit cost).
- **TLB shootdown (lower is better):**
  - 2 vCPUs (1 target): **25.32 us** vs C 25.18 us (`1.006x` raw / `1.007x` paired, 11/31).
  - 4 vCPUs (3 targets): **28.53 us** vs C 28.90 us (`0.987x` raw / `1.000x` paired, 15/31), about 12.7% above one target with all-excluding-self ICR shorthand.

<details>
<summary>Full SMP scheduling and shootdown matrix</summary>

- **Domain work, 1 vCPU (M increments/s):**
  - **Alien-S:** **405.2**
  - **C -O3:** 405.2
  - **Alien-S/C (raw / paired, wins):** 1.000 / 1.017 (17/31)
- **Domain work, 2 vCPUs (M increments/s):**
  - **Alien-S:** 831.0
  - **C -O3:** **843.6**
  - **Alien-S/C (raw / paired, wins):** 0.985 / 0.984 (14/31)
- **Domain work, 4 vCPUs (M increments/s):**
  - **Alien-S:** 1,721.9
  - **C -O3:** 1,722.2
  - **Alien-S/C (raw / paired, wins):** 1.000 / 1.002 (16/31)
- **Timer tick, 1 vCPU (cycles, glue + leaf + EOI):**
  - **Alien-S:** 11,211
  - **C -O3:** 11,017
  - **Alien-S/C (raw / paired, wins):** 1.018 / 1.000 (15/31)
- **TLB shootdown, 2 vCPUs, 1 target (us):**
  - **Alien-S:** 25.32
  - **C -O3:** **25.18**
  - **Alien-S/C (raw / paired, wins):** 1.006 / 1.007 (11/31)
- **TLB shootdown, 4 vCPUs, 3 targets (us):**
  - **Alien-S:** **28.53**
  - **C -O3:** 28.90
  - **Alien-S/C (raw / paired, wins):** 0.987 / 1.000 (15/31)

</details>

### 8.5 Historical uncommitted capture on CPUs 24-27 (hardened C twin, VMM, and kernel)

A historical 31-round local capture with `SMP_NET_CPU_BASE=24` (CPUs 24..27, 2,000 iterations, load average 6.5 -> 6.2) measured the hardened C twin, VMM, entry stubs, and kernel glue together. The committed JSON and SVG use the CPU 72..75 capture in sections 8.1-8.4 above.

- **Direct-call leaves (7/7 Alien-S wins, `0.923x` geomean):**
  - 1,472 B UDP echo: `0.817x` (469.06 vs 580.78 cycles, 31/31)
  - HTTP/1.0 GET: `0.884x` (30/31)
  - `sched_tick`: `0.910x` (63.52 vs 69.67 cycles, 31/31)
  - 32-frame 64 B batch: `0.934x` (31/31)
  - RPC add: `0.966x` (29/31)
  - ARP reply: `0.978x` (29/31)
  - 64 B UDP echo: `0.987x` (25/31)
- **Guest network, scheduling & shootdown vs C `-O3` (paired ratios `0.989x-1.010x`, nested-KVM noise floor):**
  - 64 B echo: 10.88 vs 10.73 us poll (`0.995x`), 22.42 vs 22.45 us doorbell
  - Guest cycles/frame: 1,464 vs 1,477 (`0.998x`)
  - Domain work (1 / 2 / 4 vCPUs): `0.990x` / `0.999x` / `1.007x` (2.14x and 4.37x scaling)
  - Shootdown: 25.22 vs 25.13 us (2 vCPUs), 28.72 vs 28.55 us (4 vCPUs)
  - Full 1-vCPU timer tick: 10,350 vs 10,368 cycles (`1.005x`, 14/31)
- **Against Linux on CPUs 24..27:**
  - 64 B echo: poll-mode guest is **1.74x faster** than Linux UDP loopback (18.97 us) and **1.42x faster** than blocking Unix socketpair (15.48 us).
  - 64 B throughput: **1.74x** Linux UDP loopback (346.5 vs 199.6 kpps).
  - Wire floor: busy-spinning Linux Unix server (8.76 us) and blocking socketpair (477.8 kpps) run directly on the VMM's socketpair wire without the ~2.1 us device-thread hop.
- **Host scheduling variance:** Absolute throughput varies across runs with host scheduling, while same-round paired ratios (`0.993x` poll, `1.009x` doorbell) remain stable.

## 9. Limits

- The guest is a measurement and verification kernel, not a general OS: no interrupt-driven RX (`VIRTQ_AVAIL_F_NO_INTERRUPT`), no IOAPIC routing, one 64-entry queue pair, no TCP, and no IP fragmentation. HTTP/1.0 runs over UDP, and the network service loop runs on the BSP in Ring 0 while APs idle.
- The VMM validates the kernel image, every exit, and every virtio ring and buffer address, but does not rate-limit other guest output (such as COM1 volume).
- Nested KVM (SVM) flushes the L2 TLB on IPI delivery transitions, so the shootdown test verifies the positive fault path rather than a negative control without `INVLPG`.
- Shootdown's `cap_check` is the shared S1 leaf checking a positive epoch equal to the object's (`obj_init` and `obj_revoke_all` retire entries to `-1`, which no positive epoch matches). The C twin mirrors it; the network path's `svc_cap_ok` checks both epoch and live state.
