# AlienOS SMP + VirtIO-Net on x86-64 `/dev/kvm`

This guide covers the multi-vCPU AlienOS guest in [`examples/alien_os/smp_net_x64/`](../examples/alien_os/smp_net_x64/README.md): real INIT-SIPI-SIPI bring-up of 1, 2 or 4 vCPUs, a preemptive LAPIC-timer round-robin scheduler, cross-vCPU TLB shootdown IPIs on capability revocation, and a virtio-mmio v2 network device driven by a Typed Alien-S driver and an Ethernet/ARP/IPv4/UDP stack with an echo service, a minimal HTTP/1.0 echo micro-service and a framed RPC. It also documents the verification suite ([`tests/run_os_smp_net_test.aln`](../tests/run_os_smp_net_test.aln)) and the pinned benchmark ([`bench/alien_os/run_smp_net_bench.aln`](../bench/alien_os/run_smp_net_bench.aln)).

For the three-layer architecture see [`ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md); for the single-vCPU boot image and its block device see [`ALIEN-OS-BOOT.md`](ALIEN-OS-BOOT.md); for the Typed Alien-S subset see [`ALIEN-S.md`](ALIEN-S.md).

<p align="center"><img src="assets/bench-os-smp-net.svg" alt="AlienOS SMP and virtio-net benchmark: UDP echo round trips, per-frame leaf cost, preemptive scheduling and TLB shootdown latency" width="420"></p>

## Quickstart

```sh
export PATH="$PWD/build:$PATH"
build/alien-run --lib-dir lib tests/run_os_smp_net_test.aln            # 44 checks, about 25 s
WORK=$(mktemp -d)
build/alien-run --lib-dir lib examples/alien_os/smp_net_x64/build_smp_net.aln "$WORK"
"$WORK/kvm_smp_net" --kernel "$WORK/smpnet-aos.elf" --cpus 4 --script-text $'smp\nsched 300 6 1000\nshoot 32\nhalt\n'
build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  bench/alien_os/smp_net_results.json docs/assets/bench-os-smp-net.svg
```

Requirements: `cc`, `as`, `ld`, `build/alien-compiler`, `build/alien-ir-verify` (the build itself fails closed without it), `/dev/kvm` with `KVM_CAP_IRQCHIP` (the guest runs as an ordinary user; no root, TAP device or `NET_ADMIN`) and `taskset` for the benchmark. Missing optional prerequisites print `[SKIP]`.

## 1. Components

- **`net_emit.aln`:** Typed Alien-S leaves and their emitter. The leaves are the virtio-net driver, the network stack and services, the scheduler core and the LAPIC timer, IPI and TLB shootdown protocol. The emitter writes the x86-64 leaf blob at the compiler's checked text VMA (`0x4000c0`), an assembler wrapper exporting each leaf, and x86-64 and AArch64 MIR dumps.
- **`build_smp_net.aln`:** Build driver. It unlinks every earlier output before emitting, then gates the build on `alien-ir-verify --strict-unpriv` (45/45 x86-64 and 45/45 AArch64 leaf functions, the same 45 names in both dumps) and exact `.globl` export parity (21 wrapper exports, each aliasing into the blob and verified in both dumps) before it links any guest; `--check-mir WORK [VERIFIER]` re-runs only that gate.
- **`net_c.c`:** Bare-metal C twin of every exported leaf (`gcc -O3 -mgeneral-regs-only`), with the same layouts and checks, including the hardened S1 capability rules (retired objects never resurrect, epochs saturate to `-1` instead of wrapping, non-positive epochs never authorize) and modulo-2^64 unsigned cursor arithmetic; a failed check traps with `ud2`
- **`smp_entry.S`:** Xen PVH 32-bit entry, kernel page tables and long mode, the real-mode AP trampoline linked at `0x8000`, uniform 22-quadword trap frame stubs with `SWAPGS`, and the Ring-3 domain code
- **`smp_kernel.c`:** Freestanding platform glue: per-CPU GDT, TSS and IST stacks, `IA32_GS_BASE`, xAPIC setup, AP bring-up, per-domain page tables, scheduler and shootdown orchestration, the serial shell
- **`kvm_smp_net.c`, `vmm_vnet.h`, `vmm_wire.h`, `wire_frames.h`, `vnet_unit_test.c`:** Rootless VMM: 64 MiB RAM, 1 to 4 vCPU threads on the in-kernel irqchip, line-buffered COM1, ACPI-style poweroff, the VirtIO 1.2 network device (`vmm_vnet.h` plus its host unit test `vnet_unit_test.c`) and the scripted wire client
- **`net_linux.c`, `leaf_bench.c`, `leaf_security_test.c`:** Linux socket baselines, the direct-call leaf benchmark and the negative security parity probe of both twins

The guest links the same entry stubs and glue twice, once against the Alien-S blob (`smpnet-aos.elf`) and once against the C twin (`smpnet-c.elf`); only the leaf implementation differs.

## 2. SMP bring-up

- **BSP.** The VMM enters `boot32` through the Xen PVH note with `EBX = hvm_start_info` and a command line `cpus=N tsc_khz=K` (from `KVM_GET_TSC_KHZ`). The BSP maps 1 GiB of global 2 MiB supervisor pages plus the uncached 3 to 4 GiB device window, clears `EFER.SCE` (this kernel has no `SYSCALL` entry), enables PAE, PGE, `EFER.LME|NXE` and `CR0.PG|WP|NE|TS|MP|PE`, and enters long mode. Before bringing up APs, `protect_kernel` demotes the 2 MiB pages holding the trampoline, kernel image and Alien-S leaves to 4 KiB W^X pages, unmaps physical page 0, and sets `NX` across all data and MMIO mappings.
- **APs.** The VMM creates every vCPU after `KVM_CREATE_IRQCHIP`, so KVM holds the APs in wait-for-SIPI. The BSP sends INIT, waits 10 ms, and then sends SIPI with vector `0x08` (and a second SIPI if the AP is not up after 200 ms) to each AP through the xAPIC ICR (the `ipi_send` leaf), following the MultiProcessor Specification timing. Each AP starts in real mode at `0x0800:0000`, loads a trampoline GDT (with Accessed bits pre-set so the trampoline page stays strictly read/execute under `CR0.WP`), uses a `.bss` bootstrap stack to enter long mode on the protected kernel page tables, and calls `ap_main` on its own 16 KiB kernel stack indexed by its LAPIC id. APs start one at a time, so they share the bootstrap stack safely.
- **Per-CPU state and isolation.** Every CPU gets its own GDT with its own 64-bit TSS. `RSP0` takes Ring-3 exceptions, IST1 takes `#DF`, IST2 takes the timer, shootdown and kick vectors, and **IST3** (`nmi_stacks[c]`) takes fatal NMIs (`isr_2`), halting immediately via a lock-free, GS-independent shutdown write (`G_SHUTDOWN_NMI` to `G_SHUTDOWN_PORT`) so an NMI can never overwrite a `#DF` frame or race with `SWAPGS`. Each CPU enables `CR0.TS|MP` (trapping Ring-3 x87/SSE so unsaved vector state cannot leak across preemptive switches) and `CR4.SMEP|SMAP|UMIP` when advertised by CPUID, writes `IA32_GS_BASE` to its per-CPU block and keeps `IA32_KERNEL_GS_BASE = 0` for Ring 3. Trap stubs `SWAPGS` on every Ring-3 entry and exit.
- **Flag discipline.** The BSP (after the PVH entry) and every AP (in the trampoline) load `RFLAGS = 2` as soon as they have a stack, so `AC`, `DF`, `IF`, `TF`, `NT` and `IOPL` start clear whatever the entry state was. Every trap stub clears `RFLAGS.AC` (the SMAP override, with `pushfq`/`popfq` so it works with or without SMAP) and `DF` before any Ring-0 C code. The Ring-3 counting and spinning domains deliberately set `DF` and `AC` (both are writable at CPL 3), and every Ring-0 C entry point (`kernel_main`, `ap_main`, `trap_dispatch`) reads `RFLAGS` and counts any `AC` or `DF` it sees, so `sched` reports `dirty_traps` (ticks that interrupted a domain with both set) next to `flag_leaks`, which must be 0 (`prot` also requires it). Removing the stub's `cld` and `AC` clear makes both commands fail (`flag_leaks` equals the dirty ticks).
- **Vectors.** All 32 architectural exception vectors have their own stub with the right error-code shape (including `#VC` and `#SX`, which push one), so a stray exception never produces a misaligned frame. Only exceptions a Ring-3 domain can raise itself (`#DE`, `#DB`, `#BP`, `#OF`, `#BR`, `#UD`, `#NM`, `#TS`, `#NP`, `#SS`, `#GP`, `#PF`, `#MF`, `#AC`, `#XM`, `#CP`) retire the domain; `#DF`, `#MC`, reserved and virtualization vectors panic even when the saved `CS` is Ring 3. The PVH `start_info` pointer and its command line must lie in `[0x1000, 0x7000)` (page 0 is never trusted), the command-line scan never leaves that page, and decimal parsing in the boot command line and the shell saturates instead of wrapping into an accepted range. Boot checks `gs:0` (self pointer) and `gs:8` (CPU index) on each CPU and prints `gs=ok`; the `prot` shell command verifies live per-CPU `CR0` (`PG|WP|TS|MP|PE`), `CR4` (`PAE`, `SMEP`/`SMAP`), `IA32_EFER` (`NXE|LMA`, `SCE=0`), `CR3 == kernel_pml4`, W^X, page-0 unmapping, and `nmi_ist=1` across all online CPUs (ignoring stale/duplicate kicks via `prot_req_gen`).

## 3. Preemptive round-robin scheduler

- **Domains.** Each domain has its own PML4, PDPT, PD and PT. The kernel half (`PDPT[0]`, global supervisor pages) and the device window (`PDPT[3]`) are shared, and the user window at 1 GiB maps a shared read/execute code page and a private RW/NX data page (plus a shared page for the shootdown probes).
- **Timer.** Each CPU programs its own LAPIC timer in periodic mode at vector `0x30`. The count comes from calibrating the LAPIC against the TSC (KVM's LAPIC runs at about 1 GHz), and the quantum is 1 ms in the tests and the benchmark.
- **Switch.** The timer stub saves the 22-quadword frame and calls `sched_tick` under one spinlock. The leaf saves the frame into the current domain (or the CPU's idle context when it interrupted the idle loop), picks the next runnable domain whose affinity mask allows this CPU after the CPU's round-robin cursor, loads that context over the live frame, and updates the run, preemption and migration counters. The glue then switches `CR3` (a `mov cr3` serializes, so the new current-domain store is visible before any walk with the new tables) and sends EOI through the `lapic_eoi` leaf. Faults from Ring 3 go through `sched_fault`, which records vector, CPU, `CR2`, RIP and error code, retires the domain and schedules the next one.
- **No starvation.** `sched <ms> <counters> <quantum_us>` runs domain 0 (`jmp .` forever, pinned to vCPU 0) with counting domains: odd ones are pinned to vCPU 0 and even ones float across vCPUs. The run passes only if the spinner was preempted and every counter advanced.

## 4. TLB shootdown on capability revocation

`shoot <iters>` runs one probe domain per AP. Each probe reads the shared page at `U_SHARED` in a loop, records the value it read and counts. Its mapping exists only while a capability (an S1 `CapSlot` over an `ObjEntry`) to the shared frame is live. One revocation:

1. Under the scheduler lock, `tlb_unmap` clears the PTE in every probe's page table, `obj_revoke_all` bumps the object epoch (every derived capability is now stale), and the BSP collects the CPUs whose current domain is a probe. A CPU that switches to a probe later reloads `CR3` after the lock is released, so its page walk already sees the cleared PTE.
2. `tlb_shoot` publishes the address and a new sequence number with release ordering, then sends vector `0x40`. When the target set is every other CPU it uses one ICR write with the all-excluding-self shorthand; otherwise it sends one IPI per CPU. `tlb_wait` spins until every target acknowledged the sequence.
3. On each target, the handler first reads the sequence (acquire), then the address, runs `INVLPG`, and `tlb_ack` stores exactly that captured sequence after a full fence and sends EOI. An acknowledgement therefore never covers an address the CPU has not flushed.
4. The BSP then requires every probe to fault: vector 14, `CR2 = U_SHARED`, a not-present user read, the probe's own CPU and RIP, and the magic value as the last successful read. The probe may complete at most one more loop iteration after the acknowledgement (a load that was already done before the IPI). On non-final iterations (`i + 1 < iters`), the capabilities are re-minted at the new epoch, the page is remapped and the probes restart; after the final iteration the probes remain revoked, and after stopping the APs the BSP asserts that every probe is `DS_FAULTED` with a zero `U_SHARED` PTE and failing `cap_check`, reporting `final_revoked=1`.

## 5. VirtIO-Net device and Typed Alien-S driver

- **Device** (`vmm_vnet.h`) and **VMM validation** (`kvm_smp_net.c`): virtio-mmio version 2 at `0xd0000000`, `DeviceID = 1`, `VIRTIO_NET_HDR_SIZE = 12`. The device offers only `VIRTIO_F_VERSION_1`, `VIRTIO_F_IN_ORDER` and `VIRTIO_NET_F_MAC`, uses queue 0 for receive and queue 1 for transmit, and accepts at most 256 entries. Its wire is one end of `socketpair(AF_UNIX, SOCK_DGRAM)`, one datagram per Ethernet frame. Every guest ring and buffer address is confined strictly to the dedicated network DMA aperture `[G_NET + NET_DMA_OFF, G_NET + NET_LEN)` (verified by `vnet_gpa` and never permitted to touch the rest of guest RAM) and verified not to overlap any active ring. The aperture starts at the first ring (`NET_DMA_OFF = 0x1000`), so the guest's control page (header, counters, port table and the S1 capability and object tables of the services) is never device-visible, even to a corrupted descriptor. Descriptor fields and avail entries are read exactly once with single-copy atomic loads (the host mapping must be page-congruent with the aperture), so a racing vCPU cannot change a value between its check and its use. `QueueReady` accepts only `0` or `1`, validates alignment and pairwise disjointness across both queues, and resets `last_avail` and `used_idx` on every toggle. `Status` enforces VirtIO 1.2 monotonic driver bits (`VM_DRV_FEAT` requires `ACKNOWLEDGE|DRIVER` without `NEEDS_RESET`; `FEATURES_OK` clears itself unless `VERSION_1` is set and no unoffered feature bits are requested; `DRIVER_OK` requires `ACKNOWLEDGE|DRIVER|FEATURES_OK` plus both queues ready). Descriptor chains detect cycles via a 256-bit visited mask and reject zero-length, oversized (`> 1526` B), unnegotiated-header-flag, or invalid-flag descriptors; an avail index more than one ring ahead or any malformed request stops the device in `DEVICE_NEEDS_RESET` (VirtIO 1.2 section 2.1.2) and fails the VM (`vnet.broken` checked on shutdown). No frame moves in either direction before `DRIVER_OK`. A guest that sees a malformed used ring (including `len > 1526`) resets the device (`vnet_reset`) and stops using it. `kvm_smp_net.c` also validates `KVM_EXIT_IO` metadata (direction, width `{1,2,4}`, nonzero count, `data_offset >= sizeof(struct kvm_run)` within `run_size`) and fails closed on the port: COM1 accepts only byte-wide accesses, the shutdown port only one 16-bit `OUT`, and any other port stops the VM (the PIC is in-kernel). It validates `KVM_EXIT_MMIO` (`is_write <= 1`, 4-byte aligned accesses inside the 512-byte window), `KVM_GET_VCPU_MMAP_SIZE >= sizeof(struct kvm_run)`, and every command-line value (strict decimal ranges for `--cpus`, `--pin`, `--dev-cpu`, `--wire-cpu`, `--bench-net` and `--timeout`; anything else exits 2). COM1 recognizes `net: ready` one character at a time, so a prompt line longer than the 511-byte flush still starts its wire phase (the previous whole-line `strstr` missed a split marker and hung the wire until the timeout).
  - **ELF64 loader.** The kernel image is read into host memory once (no file mapping that a concurrent truncation could fault) and fully validated before `/dev/kvm` is opened; only then are its segments copied into guest RAM, so a rejected image never writes a guest byte. The bar matches the `boot_x64` loader: ELF64 LSB x86-64 `ET_EXEC` with a consistent header and an in-bounds program header table, no `PT_INTERP`/`PT_DYNAMIC`/`PT_TLS`, overflow-safe file spans for every program header, and for each `PT_LOAD`: `p_filesz <= p_memsz`, only `PF_R|PF_W|PF_X` flags with `PF_R` set and never `W+X`, a power-of-two `p_align >= 4096` with `p_offset` congruent to `p_vaddr`, identity linking (`p_vaddr == p_paddr`), an overflow-safe span inside guest RAM above page 0 that overlaps neither the PVH `start_info` page, the virtio-net DMA region nor the domain pool, no byte overlap with another segment, and no 4 KiB page shared by segments whose `W` or `X` permissions differ. Strict `PT_NOTE` / `XEN_ELFNOTE_PHYS32_ENTRY` parsing (`descsz == 4`, non-conflicting entries, non-truncated headers and payloads) must yield the entry, `e_entry` must equal it, and it must lie in file-backed bytes of an executable segment.
  - **Doorbell (`notify`) mode.** The `QueueNotify` write traps to the vCPU thread, which transmits synchronously; a blocking RX thread fills receive buffers.
  - **`poll` mode.** The device sets `VIRTQ_USED_F_NO_NOTIFY` on the transmit used ring, and one device thread busy-polls both the socket and the transmit avail ring, so the steady state has no VM exits. The guest sets `VIRTQ_AVAIL_F_NO_INTERRUPT` and polls its used rings; no interrupt is injected.
- **Driver** (`vnet_init`, `net_poll`): `vnet_init` reads `MagicValue`, `Version` and `DeviceID` before any write. It then resets the device, negotiates exactly MAC, `VERSION_1` and `IN_ORDER`, checks `FEATURES_OK`, installs both 64-entry split queues, posts every 2 KiB receive buffer, reads the MAC under a stable `ConfigGeneration` and enters `DRIVER_OK`. `net_poll` drains up to 32 used receive buffers, reading both RX and TX used indices before a single acquire fence (refreshing TX used only if the cached snapshot looks full). For each frame it checks `12 <= len <= 1526`, reserves the transmit slot of its avail index (`IN_ORDER` makes slot reuse safe once fewer than 64 transmissions are in flight), runs the stack and queues the reply. It then reposts the buffer, publishes both avail indices after a release fence (`fence-rel`), issues a full fence (written `fence-rw` in the source and expanded to `fence-seq`, which is `mfence` on x86-64) before reading the device's suppression flags, and rings `QueueNotify` only when they ask for it. Every register access is a checked `mmio-load-u32`/`mmio-put-u32!`, and the shared ring indices use volatile MMIO-width accesses.

## 6. Network stack and services

- **Ethernet.** Frames must be `14..1514` bytes and unicast to the device MAC or broadcast; broadcast is accepted only for ARP, even when the device reports `ff:ff:ff:ff:ff:ff` as its MAC.
- **ARP.** The stack answers requests for `10.0.2.15` (htype 1, ptype `0x0800`, lengths 6/4, opcode 1); the Alien-S leaf packs adjacent ARP reply fields into 64-bit stores inside the checked 54-byte TX window.
- **IPv4.** The stack requires version 4, IHL of at least 5 (options are skipped), consistent total length, no RFC 791 reserved flag (`0x8000`) and no fragment (`MF` clear and offset 0: `(flags_frag & 0xbfff) == 0`, allowing only DF), our destination address, and a valid header checksum.
- **UDP.** The stack checks the length (`8 <= ulen <= tot - ihl`) and, when the checksum field is nonzero, the pseudo-header checksum (RFC 768 allows zero). Checksums use the RFC 1071 byte-order-independent sum over little-endian words; reply IPv4 and UDP header checksums are accumulated in registers to avoid store-to-load forwarding stalls. Replies carry DF, TTL 64, a fresh IP id and both checksums.
- **Services.** Each port is bound to a service capability (`CapSlot` plus `ObjEntry` inside the net region). `svc_cap_ok` applies the S1 `cap_check` rule (a live slot and object, matching epoch, required rights) to every datagram.
  - **Port 7: UDP echo.**
  - **Port 80: HTTP/1.0 echo.** `GET /path HTTP/1.0\r\n` or `GET /path HTTP/1.1\r\n` (path at most 1024 bytes) answers `200` with the path as a `text/plain` body; anything else (bad method, bad minor version, truncated version, missing CRLF, missing leading `/`, or overlong path) answers `400`.
  - **Port 9000: framed RPC.** The request is big-endian: magic `ARPC`, op, id and two 64-bit arguments. The ops are add, FNV-1a of trailing bytes, frames received, echo, and stop the service loop.
- **Revocation.** `netcap revoke 80` bumps the HTTP object's epoch, so port 80 datagrams are dropped while echo and RPC keep working. `netcap grant 80` mints a capability at the new epoch.

The wire client (`vmm_wire.h`) builds frames with an independent big-endian checksum, then validates every reply: addresses, lengths, TTL and DF, both checksums and the payload. Each test that expects a drop sends a witness echo right after the bad frame and requires that echo to be the first reply. The basic phase covers ARP (valid, wrong IP, truncated, and reply opcode), nine echo sizes up to 1472 bytes, zero checksum, IPv4 options, bad IP and UDP checksums, fragments (MF and non-zero offset), RFC 791 reserved IPv4 flag (`0x8000`), foreign/multicast MAC, broadcast UDP, truncated Ethernet/IPv4 frames, invalid IPv4 version, `IHL < 5` and `IHL > total_len`, `total_len < IHL + 8` and `total_len > frame_len`, non-UDP protocol, `UDP len < 8` and `UDP len > payload`, unbound port, IPv6, a 48-frame burst, 300 echoes that wrap both rings, nine HTTP cases (valid and malformed) and seven RPC cases. Two more phases check port 80 while its capability is revoked and after it is granted again.

## 7. Verification

`tests/run_os_smp_net_test.aln` (accepting `--require-kvm` to fail closed on any non-host skip) builds everything and runs **69 checks** (all `69/69` passing on `/dev/kvm`):

- **VirtIO 1.2, DMA aperture & ELF64 VMM guards.** `vnet_unit_test.c` directly tests `vmm_vnet.h` against invalid status transitions, feature negotiation (`FEATURES_OK` and `DRIVER_OK` queue-ready gating), queue-register mutations and redundant `QueueReady=1` while ready, ring overlaps, `QueueReady` cursor resets and bad values, TX socket backpressure (`EAGAIN`) + clean retry, empty/oversized RX drops, zero-length/oversized/chained/cyclic/ring-overlapping TX descriptors, malformed RX buffers, strict DMA aperture confinement and 16-bit avail/used index wraparound handoff (`test_aperture_and_wrap`), the production aperture that excludes the control page (`test_control_page_exclusion`: rings, TX sources and RX buffers there are refused, the device reports `DEVICE_NEEDS_RESET`, stays stopped, and the page is never written), and `DRIVER_OK` gating plus page-congruent host mappings (`test_driver_ok_gate`).
- **ELF64 loader, arguments and port policy.** Malformed kernel images and non-regular paths (`W+X`, executable `PT_GNU_STACK`, missing `PF_R`, unknown `p_flags`, `p_align` of 16 or 6144, `p_offset` not congruent to `p_vaddr`, a non-identity segment, PA 0, `filesz > memsz`, byte overlap, an RW segment sharing the trampoline's RX page, overlap with the PVH page, the virtio-net DMA region or the domain pool, a span past guest RAM and one that wraps 2^64, a truncated note payload, `PT_DYNAMIC`, a wrong machine, type or class, a zero `e_phoff`, `e_entry` disagreeing with the PVH note, a PVH entry in data, a truncated file, a 32-byte file, and FIFO/directory/empty/missing paths opened with `O_NONBLOCK`) are each rejected with exit `1` and their own diagnostic before `/dev/kvm` is opened (verified against `--kvm-dev /nonexistent/...`, never exiting `77`). `--kvm-dev` also verifies `EXIT_NO_KVM` (`77`) propagation on missing or non-KVM devices across every mode, strict CLI validation exits `2` with `Usage:` on malformed, repeated, conflicting or out-of-range options, and `--script` is snapshotted as a regular file before KVM starts. The guest's `io-test` probe shows that an unmodeled port, a 16-bit COM1 read and a read of the shutdown port each stop the VM with their own diagnostic before the guest continues.
- **Build MIR gate.** The build prints `MIR-GATE PASS x64=45/45 a64=45/45 exports=21/21 parity=ok`, requiring offset-0 raw-stdout `IR-VERIFY PASS (` verification, structural MIR parsing, canonical `.elf.map` entries, and byte-exact `.S` export wrappers bound to the blob. The test re-runs `build_smp_net.aln --check-mir` on an unmodified copy (must pass) and on tampered artifact and fake-verifier sets (tampered dumps, maps, wrappers, blobs, missing verifier, and fake verifiers returning non-anchored PASS output), each failing for the expected reason. `nm` (when present) confirms that the C twin defines all 21 exported leaves.
- **COM1 `net: ready` split.** 126 blank prompts put `net: ready` across the 511-byte flush boundary (columns 508 to 517); all three wire phases must still run.
- **Boot, architectural witnesses & CPUID-masked negatives.** Both guests boot with 1, 2 and 4 vCPUs (`apic=0,1,2,3 gs=ok,ok,ok,ok`), pass repeated live 4-vCPU `prot` checks (`cr0_ts=1`, `smep=1`, `smap=1`, `wx=1`, `no_sce=1`, `nmi_ist=1`, `flag_leaks=0`, `page0=unmapped`, plus `umip` as advertised), and pass the live Ring-3 `witness` command on 1 and 4 vCPUs (`dirty_traps=3 flag_leaks=0` across `#UD`/`#PF`/`#GP` plus `sgdt -> #GP` `umip_vec=13` when UMIP is advertised, or `skip-host` on pre-UMIP host CPUs). Live `--nosmap` and `--noumip` CPUID-masked negative runs confirm `CR4.SMAP`/`CR4.UMIP` clear as expected while `pushfq`/`popfq` trap stubs still scrub `AC`/`DF` with `flag_leaks=0` and `sgdt` falls back cleanly under `--noumip`.
- **Fatal NMI IST3 gate.** `nmi-test` on a 4-vCPU guest verifies the dedicated IST3 fatal NMI vector exits cleanly with `guest halted on NMI` (exit status `1`, zero kernel panic, no return to the serial shell).
- **Scheduler & SMP stress.** `sched 200 6 1000` passes on 1, 2 and 4 vCPUs with exact `dirty_traps == ticks - idle_ticks` (`dirty_traps > 0`) and `flag_leaks = 0` (Ring-3 `AC`/`DF` never reach Ring-0 C code), and a 4-vCPU back-to-back stress run executes 16 domains at 200 us quantum interleaved with 192 TLB shootdowns (576 remote faults) on both `aos` and `c`.
- **SMP race stress.** For both guests, 24 back-to-back `shoot 1` and 12 `sched 1 2 50` runs on 4 vCPUs pinned to the first two allowed host CPUs from `/proc/self/status` `Cpus_allowed_list` (falling back to unpinned if pinning is denied) verify release-acquire fault publication, latched-tick gating, AP stop handshakes, and clean per-CPU tick invariants (`ticks > 0`, `idle <= ticks`, `switches <= ticks`).
- **Shootdown.** `shoot 32` passes on 2 and 4 vCPUs: every revocation produces one fault per remote probe, no probe reads more than once after the acknowledgement, and `final_revoked=1` confirms the final shootdown stays unmapped and revoked.
- **Network & stdout atomicity.** The three-phase wire suite (405 checks, including RFC 791 reserved IPv4 flag rejection) passes for both guests in both device modes with identical reply digests across all four runs, plus repeated stability checks in both `poll` (5x) and `notify` (3x) modes verifying line-buffered COM1 and locked `stdout` never interleave.
- **Leaf edge parity.** A direct host probe runs the Alien-S blob and the C twin on the same inputs. It verifies `net_poll` with `budget <= 0`, including on a misaligned net region (both return 0 before any ring access and leave the region untouched), strict CRLF `HTTP/1.0`/`HTTP/1.1` version termination (rejecting `HTTP/1.`, `HTTP/1.9`, `HTTP/1.10`, `HTTP/1.1x`, `HTTP/1.01`, bare `HTTP/1.1`, `HTTP/1.1\n`, and `HTTP/1.1\r`), malformed framed RPC `op == 1` inputs (bad magic and short lengths 27, 6, and 0 bytes plus valid `op == 1` add replies), and a broadcast-MAC demux matrix (device MAC normal or `ff:ff:ff:ff:ff:ff` against unicast UDP, broadcast UDP and ARP frames), where both twins must leave byte-identical net regions.
- **Negative security parity.** [`leaf_security_test.c`](../examples/alien_os/smp_net_x64/leaf_security_test.c) maps the Alien-S blob next to the C twin and drives both with the same hostile inputs; each group must return the expected values and leave byte-identical tables, rings and registers in both. It covers retired-object resurrection through `obj_init` and `obj_revoke_all` (epochs `-1`, `-5`, `INT64_MIN` and uninitialized `0`), `INT64_MAX` saturation to `-1` instead of wraparound, `cap_mint` at epoch `0` or `-1` and out-of-range slots and object ids, forged `cap_check` slots whose epoch is `-1` (matching the out-of-range sentinel), `0`, `-5` or `INT64_MIN`, missing rights (including required bits above 32), slot indices that would wrap when scaled, short and negative table, net region, scheduler table, trap frame, mailbox and page-table lengths, corrupted used rings (an index more than one ring ahead, out-of-range ids and lengths after a good frame, 16-bit index wraparound, `INT64_MAX` driver cursors and a full TX ring), doorbells with notification suppression on and off, device bring-up over plain memory (bad identity, missing features, zero, unaligned or negative ring bases, and queue addresses that wrap modulo 2^64), `csum_fold` edge sums, corrupted scheduler cursors and counters, mailbox sequence wrap and bounded shootdown waits, and 22 inputs that must trap in both twins (out-of-range or misaligned net and MMIO slices, oversized checksum windows, and out-of-range narrow register or field values); each runs in a child process whose `SIGILL` handler requires the faulting instruction to be a `ud2` inside that twin's own code, so a stray fault or an actual out-of-bounds access fails the check. A seeded differential fuzz then runs 200,000 capability operations with raw table corruption and 50,000 polls of mutated ARP, UDP echo, HTTP and RPC frames (with and without repaired checksums, starting just below the 16-bit ring wrap, with service capabilities revoked, forged and re-granted through each twin's own leaves) and requires identical results and memory after every step. Linked against the previous twin, the probe fails 24 checks (resurrection, wraparound, forged epochs, minting at epoch `0`, the signed run-counter test in `sched_enter`, and both fuzzers).
- **COM1 long-line flush.** A scripted run emitting 130 blank lines (over 511 bytes of prompts) before `smp` verifies atomic chunk flushing with zero dropped characters.
- **Bounds trap.** A checksum request over a truncated 64-byte slice stops in the Alien-S leaf with `#UD` (`rt_prim_oob`), and the kernel reports `(Alien-S bounds trap)`.
- **`alien-ir-verify --strict-unpriv`.** **45/45 x86-64 AND 45/45 AArch64** SMP+Net leaves pass `alien-ir-verify --strict-unpriv` directly with zero known-limits or stubbing. The AArch64 MIR covers all 45 leaves of the same Typed Alien-S module through `xa-dump-air-a64-s-mir-to`. For the x86-64 bytes in the guest image, the emitter dumps the exact emitted per-leaf instruction lists, renaming only labels into the verifier's `xfn:` namespace and dropping the align32 padding before an entry label. CFG-exact CRF `cs -> r11` demotion in [`src/xa_be_x64_opts_a.aln`](../src/xa_be_x64_opts_a.aln) eliminated the final three frameless-`rbx`-save cases (`vnet_init`, `sched_fault`, `tlb_wait`) and unlocked tail-call emission in `sched_fault`. The build gate and the test both run `build/alien-ir-verify --strict-unpriv --air-file` directly on both untouched dumps and require exit 0, `IR-VERIFY PASS` and `mir_fns == 45` on both targets. A missing `build/alien-compiler` or `build/alien-ir-verify` is a failure, not a skip.

## 8. Benchmark

The driver pins every process inside four CPUs `BASE..BASE+3`. `BASE` comes from `SMP_NET_CPU_BASE` (default `16`): the 1-vCPU guest thread runs on `BASE`, the device thread on `BASE+1`, the wire client on `BASE+2`, the Linux server on `BASE` and its client on `BASE+2`, `leaf_bench` on `BASE+1`, and 2- and 4-vCPU guests on `BASE..BASE+3`. The report records `cpu_list`, `cpu_base` and the exact `cpu_roles`, and the chart subtitle names the CPU range; an invalid value exits 2.

The committed benchmark run ([`bench/alien_os/smp_net_results.json`](../bench/alien_os/smp_net_results.json), schema `alien-os-smp-net-bench/1`) uses the default CPUs 16 to 19: vCPU thread on 16, device thread on 17, wire client on 18, Linux server on 16 and client on 18, `leaf_bench` on 17, and 4-vCPU guests on 16 to 19. Each of 31 rounds runs all 18 arms in a rotated order. Figures below are medians across rounds; paired ratios are medians of the same-round Alien-S/C ratios. Each round uses 2,000 timed round trips per latency arm, a 16,000-frame throughput run with 32 frames in flight, 20,000 iterations per direct-call leaf, a 200 ms scheduler run, or 64 revocations for shootdown.

**Environment.** AMD EPYC-Genoa Processor (a KVM virtual CPU, so the guests here are nested L2 guests), Linux 6.16.1. The one-minute host load average was 14.27 before and 16.11 after the run.

To reproduce the benchmark with the recorded CPU and workload settings, writing results to a scratch directory:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
taskset -c 16-19 build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  "$WORK/smp_net_results.json" "$WORK/bench-os-smp-net-raw.svg"
# the same suite on CPUs 24-27
SMP_NET_CPU_BASE=24 taskset -c 24-27 build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  "$WORK/smp_net_results.json" "$WORK/bench-os-smp-net-raw.svg"
```

### 8.1 Network: AlienOS vs C -O3 guest

- **Poll mode (no VM exits in steady state):** AlienOS stays within 0.8% of the bare-metal C `-O3` twin on all paired metrics (`0.997x-1.008x`).
- **Doorbell mode (`notify`):** paired ratios stay within 1.2% (`0.988x-1.003x`). Each transmission adds one nested `KVM_EXIT_MMIO` (about 12 us per round trip).
- **Guest cycle share:** 1,456 Alien-S vs 1,453 C cycles per frame (`1.000x` paired, measured around `net_poll` calls returning frames).

<details>
<summary>Full network matrix: AlienOS vs C -O3 (poll & doorbell modes)</summary>

- **UDP echo, 64 B:**
  - **AlienOS poll:** 10.66
  - **C -O3 poll:** 10.70
  - **Alien-S/C (wins):** 1.008 (11/31)
  - **AlienOS doorbell:** 22.83
  - **C -O3 doorbell:** 22.79
  - **Alien-S/C (wins):** 0.997 (16/31)
- **RPC add:**
  - **AlienOS poll:** 11.60
  - **C -O3 poll:** 11.51
  - **Alien-S/C (wins):** 1.003 (12/31)
  - **AlienOS doorbell:** 23.09
  - **C -O3 doorbell:** 23.20
  - **Alien-S/C (wins):** 0.991 (18/31)
- **HTTP/1.0 GET:**
  - **AlienOS poll:** 11.68
  - **C -O3 poll:** 11.59
  - **Alien-S/C (wins):** 0.997 (16/31)
  - **AlienOS doorbell:** 23.31
  - **C -O3 doorbell:** 23.36
  - **Alien-S/C (wins):** 0.998 (16/31)
- **UDP echo, 1472 B:**
  - **AlienOS poll:** 14.91
  - **C -O3 poll:** 14.88
  - **Alien-S/C (wins):** 1.002 (15/31)
  - **AlienOS doorbell:** 26.54
  - **C -O3 doorbell:** 26.38
  - **Alien-S/C (wins):** 1.003 (13/31)
- **Throughput, 64 B, 32 in flight (kpps, higher is better):**
  - **AlienOS poll:** 358.5
  - **C -O3 poll:** 356.6
  - **Alien-S/C (wins):** 1.002 (17/31)
  - **AlienOS doorbell:** 203.5
  - **C -O3 doorbell:** 205.0
  - **Alien-S/C (wins):** 0.988 (11/31)

</details>

### 8.2 Network: AlienOS vs Linux on the same CPUs

- **64 B UDP echo:** AlienOS poll (**10.66 us**) is **1.78x faster** than Linux UDP loopback (18.98 us) and **1.47x faster** than a blocking Linux Unix socketpair server (15.68 us).
- **RPC add & HTTP/1.0 GET:** AlienOS poll (**11.60 us** / **11.68 us**) beats Linux UDP loopback (19.13 us / 19.20 us) and blocking Unix socketpair (15.89 us / 16.08 us).
- **1472 B UDP echo:** AlienOS poll (**14.91 us**) beats Linux UDP loopback (19.51 us) and blocking Unix socketpair (16.51 us).
- **64 B throughput (32 in flight):** AlienOS poll (**358.5 kpps**) delivers **1.82x** Linux UDP loopback throughput (197.0 kpps). A busy-spinning Linux Unix socket server (8.75 us / 460.8 kpps) shows the floor for this VMM's Unix-socketpair wire. At 64 B the AlienOS path adds one guest hop through the device thread (about 1.9 us).

<details>
<summary>Full AlienOS vs Linux baseline table</summary>

- **UDP echo, 64 B:**
  - **AlienOS poll:** 10.66
  - **Linux UDP loopback:** 18.98
  - **Linux Unix socketpair:** 15.68
  - **Linux Unix, spinning server:** **8.75**
- **RPC add:**
  - **AlienOS poll:** 11.60
  - **Linux UDP loopback:** 19.13
  - **Linux Unix socketpair:** 15.89
  - **Linux Unix, spinning server:** **9.33**
- **HTTP/1.0 GET:**
  - **AlienOS poll:** 11.68
  - **Linux UDP loopback:** 19.20
  - **Linux Unix socketpair:** 16.08
  - **Linux Unix, spinning server:** **9.45**
- **UDP echo, 1472 B:**
  - **AlienOS poll:** 14.91
  - **Linux UDP loopback:** 19.51
  - **Linux Unix socketpair:** 16.51
  - **Linux Unix, spinning server:** **9.93**
- **Throughput, 64 B (kpps):**
  - **AlienOS poll:** 358.5
  - **Linux UDP loopback:** 197.0
  - **Linux Unix socketpair:** **469.2**
  - **Linux Unix, spinning server:** 460.8

</details>

### 8.3 Leaf code generation: direct calls, no VM exits

`leaf_bench` calls the Alien-S blob (mapped executable on the host) and the C `-O3` twin over identical frames with a simulated in-order device, reporting trimmed-mean cycles per frame. Every reply frame, the final net header and counters, and the `sched_tick` results and final scheduler table must match between the two implementations.

**Alien-S beats GCC `-O3` on all 7 direct-call workloads**, with a **`0.933x` geomean** of the seven 31-round paired medians in the committed capture (`bench/alien_os/smp_net_results.json`). Ratios range from `0.861x` for 1472 B UDP echo to `0.987x` for ARP. The scheduler tick, 1472 B UDP echo, and HTTP/1.0 GET win all 31 paired rounds. In a separate uncommitted local verification run of standalone `leaf_bench` on AMD EPYC Genoa (31 rotated `ROUND`-aware rounds after adding `budget <= 0` and broadcast-MAC parity, RFC 791 reserved IPv4 flag rejection, and packed 64-bit ARP reply stores without modifying the GCC `-O3` baseline), Alien-S maintained **7/7 wins at `0.934x` geomean**.

The committed capture predates the hardened C twin (section 7). Against the hardened twin, three uncommitted local 31-round rotated standalone runs pinned to CPU 24 (20,000 iterations per leaf, `ROUND` rotation and alternating arm order, byte-identical replies in every round) kept **7/7 Alien-S wins at `0.936x` geomean** (median of the three runs per leaf; the runs measured `0.9360x`, `0.9356x` and `0.9347x`). Three interleaved uncommitted runs of the previous twin on the same CPU measured `0.933x` (`0.9305x`, `0.9340x`, `0.9329x`). The Alien-S cycle counts did not move; the hardened C twin became slightly faster, mostly in `sched_tick` (71.29 to 69.64 cycles) and 1472 B UDP echo (583.3 to 573.0 cycles), so no win depends on a weaker comparator. The S1 capability leaves run only during `leaf_bench` setup, not on a timed path.

<details>
<summary>Paired Alien-S/C medians against the previous and the hardened C twin (uncommitted local runs: CPU 24, 31 rounds, median of 3 runs)</summary>

- **`sched_tick` (7 runnable domains):**
  - **Previous twin:** 0.905
  - **Hardened twin:** 0.930
- **UDP echo, 1472 B:**
  - **Previous twin:** 0.856
  - **Hardened twin:** 0.872
- **HTTP/1.0 GET:**
  - **Previous twin:** 0.879
  - **Hardened twin:** 0.889
- **UDP echo, 64 B:**
  - **Previous twin:** 0.991
  - **Hardened twin:** 0.986
- **RPC add:**
  - **Previous twin:** 0.982
  - **Hardened twin:** 0.982
- **ARP reply:**
  - **Previous twin:** 0.973
  - **Hardened twin:** 0.963
- **UDP echo, 64 B, 32 frames per poll:**
  - **Previous twin:** 0.953
  - **Hardened twin:** 0.937
- **Geomean:**
  - **Previous twin:** **0.933**
  - **Hardened twin:** **0.936**

</details>

<details>
<summary>Full 7-workload direct-call leaf table</summary>

- **`sched_tick` (7 runnable domains):**
  - **Alien-S:** **65.41**
  - **C -O3:** 70.78
  - **Alien-S/C (Alien-S wins):** 0.923 (31/31)
- **UDP echo, 1472 B:**
  - **Alien-S:** **510.38**
  - **C -O3:** 592.57
  - **Alien-S/C (Alien-S wins):** 0.861 (31/31)
- **HTTP/1.0 GET:**
  - **Alien-S:** **168.38**
  - **C -O3:** 193.12
  - **Alien-S/C (Alien-S wins):** 0.870 (31/31)
- **UDP echo, 64 B:**
  - **Alien-S:** **151.70**
  - **C -O3:** 155.42
  - **Alien-S/C (Alien-S wins):** 0.977 (28/31)
- **RPC add:**
  - **Alien-S:** **150.26**
  - **C -O3:** 154.67
  - **Alien-S/C (Alien-S wins):** 0.975 (28/31)
- **ARP reply:**
  - **Alien-S:** **109.30**
  - **C -O3:** 110.81
  - **Alien-S/C (Alien-S wins):** 0.987 (24/31)
- **UDP echo, 64 B, 32 frames per poll:**
  - **Alien-S:** **52.58**
  - **C -O3:** 55.65
  - **Alien-S/C (Alien-S wins):** 0.945 (30/31)

</details>

Key optimizations include shared hot-path changes, x86-64 leaf codegen improvements, and Alien-S leaf restructuring (leaving the C twin and protocol checks unchanged):

- Each per-frame leaf checks its buffer windows once against constants, so the S expander elides every header access check that follows.
- The checksum loop takes 16 bytes per step, the common 20-byte IPv4 header checksum runs inline, and IPv4/UDP reply header checksums are accumulated in registers to eliminate store-to-load forwarding stalls.
- `net_poll` reads both RX and TX used indices before a single acquire fence (eliminating per-frame `lfence` stalls inside the batch loop).
- `tail-leaf` and `splice-into!` splice the per-frame leaves into `net_poll` (the S inliner leaves large leaves out of line, while GCC inlines the C twin's static functions), and reply headers are built in the receive leaf.
- Leaf codegen adds shared base-pointer displacement emission, static narrow-store range proofs, literal MMIO alignment propagation, direct spill-load ALU folding, and unused callee-saved trimming.
- Leaf restructuring keeps alignment proofs live through `net_poll`, uses a bottom-tested batch loop, and shares transmit-buffer base addresses. Fixed-slot port lookup and an inline RPC-add fast path reduce spills without bringing cold copy and hash loops into `net_poll`.

### 8.4 SMP scheduling and shootdown

- **Preemptive scheduling work (higher is better):**
  - 1 vCPU: **376.1 M/s** vs C 370.6 M/s (`1.026x`, 20/31).
  - 2 vCPUs: **792.7 M/s** vs C 824.9 M/s (`0.971x`, 14/31).
  - 4 vCPUs: **1,653.6 M/s** vs C 1,675.2 M/s (`0.992x`, 15/31).
- **Scaling:** Alien-S work grows **2.11x** from 1 to 2 vCPUs and **4.40x** from 1 to 4. The vCPU-0 spinner takes one seventh of the only CPU in the 1-vCPU run and a smaller share with more vCPUs; it is preempted 29, 36 and 50 times in 200 ms.
- **Tick cost (1 vCPU):** 10,211 Alien-S vs 10,020 C cycles (`1.015x` paired), dominated by the nested exit of the xAPIC EOI write. The direct-call `sched_tick` itself takes **65.41 cycles** vs C's 70.78.
- **TLB shootdown (lower is better):**
  - 2 vCPUs (1 target): **24.86 us** vs C 24.93 us (`0.994x`, 19/31).
  - 4 vCPUs (3 targets): **28.38 us** vs C 28.29 us (`1.006x`, 13/31). With the all-excluding-self ICR shorthand, three targets cost about 14% more than one.

<details>
<summary>Full SMP scheduling and shootdown matrix</summary>

- **Domain work, 1 vCPU (M increments/s):**
  - **Alien-S:** **376.1**
  - **C -O3:** 370.6
  - **Alien-S/C (Alien-S wins):** 1.026 (20/31)
- **Domain work, 2 vCPUs (M increments/s):**
  - **Alien-S:** 792.7
  - **C -O3:** **824.9**
  - **Alien-S/C (Alien-S wins):** 0.971 (14/31)
- **Domain work, 4 vCPUs (M increments/s):**
  - **Alien-S:** 1,653.6
  - **C -O3:** **1,675.2**
  - **Alien-S/C (Alien-S wins):** 0.992 (15/31)
- **Timer tick, 1 vCPU (cycles, glue + leaf + EOI):**
  - **Alien-S:** 10,211
  - **C -O3:** **10,020**
  - **Alien-S/C (Alien-S wins):** 1.015 (7/31)
- **TLB shootdown, 2 vCPUs, 1 target (us):**
  - **Alien-S:** **24.86**
  - **C -O3:** 24.93
  - **Alien-S/C (Alien-S wins):** 0.994 (19/31)
- **TLB shootdown, 4 vCPUs, 3 targets (us):**
  - **Alien-S:** 28.38
  - **C -O3:** **28.29**
  - **Alien-S/C (Alien-S wins):** 1.006 (13/31)

</details>

### 8.5 Uncommitted capture on CPUs 24-27 (hardened C twin, hardened VMM and kernel)

A full 31-round run of the suite above with `SMP_NET_CPU_BASE=24` (CPUs 24-27; 2,000 iterations; host load average 6.5 before and 6.2 after) measured the hardened C twin together with this guide's hardened VMM, entry stubs and kernel glue. It is not committed: the JSON, the chart and the headline in [`docs/benchmarks.md`](benchmarks.md) stay on the CPU 16-19 capture above, because two Linux baselines still beat the guest (below) and a refresh would have to regenerate all of them together. An earlier 31-round run on the same CPUs, built with the previous compiler revision (same C twin, VMM and kernel), measured a `0.935x` leaf geomean and paired guest ratios within 1.7% of the ones below.

- **Direct-call leaves:** Alien-S wins **7/7** against the hardened twin at a **`0.923x` geomean**: 1472 B UDP echo `0.817x` (31/31 rounds, 469.06 vs 580.78 cycles), HTTP/1.0 GET `0.884x` (30/31), `sched_tick` `0.910x` (31/31, 63.52 vs 69.67 cycles), 32-frame 64 B batch `0.934x` (31/31), RPC add `0.966x` (29/31), ARP `0.978x` (29/31) and 64 B UDP echo `0.987x` (25/31).
- **Guest network, scheduling and shootdown against C `-O3`:** every paired ratio lies within `0.989x-1.010x` with 11 to 20 of 31 rounds won, the nested-KVM noise floor: poll-mode 64 B echo 10.88 us vs 10.73 us (paired `0.995x`), doorbell-mode 64 B echo 22.42 us vs 22.45 us, guest cycles per frame 1,464 vs 1,477 (`0.998x`), domain work on 1, 2 and 4 vCPUs `0.990x`, `0.999x` and `1.007x` (2.14x and 4.37x scaling from 1 vCPU), shootdown 25.22 us vs 25.13 us (2 vCPUs) and 28.72 us vs 28.55 us (4 vCPUs), and the full timer tick (glue, leaf and the nested xAPIC EOI exit) 10,350 vs 10,368 cycles (`1.005x`, 14/31).
- **Against Linux on the same CPUs:** the poll-mode guest is **1.74x faster** than Linux UDP loopback (18.97 us) and **1.42x faster** than a blocking Linux Unix socketpair server (15.48 us) on 64 B echo, and delivers **1.74x** the UDP loopback throughput (346.5 vs 199.6 kpps). The busy-spinning Linux Unix server (8.76 us, 1.24x faster than the guest) and the blocking socketpair's 477.8 kpps still beat it: both run on the same socketpair that is this VMM's wire, while the guest path adds a device-thread hop and the guest stack (about 2.1 us), so they mark the floor of the wire rather than a code generation gap.
- **Throughput varies with host scheduling.** In some rounds both twins run 1.5x to 2x faster than in the rest (in the earlier run, doorbell mode clustered near 210 and 320 kpps and poll mode near 345 and 620 kpps), so throughput medians move between runs; the same-round paired ratios (`0.993x` poll, `1.009x` doorbell) are the stable comparison.

## 9. Limits

- The guest is a measurement and verification kernel, not a general OS. It has no interrupt-driven receive (the driver polls with `VIRTQ_AVAIL_F_NO_INTERRUPT`), no IOAPIC routing, a single 64-entry queue pair, no TCP and no IP fragmentation or reassembly. The HTTP/1.0 service runs over UDP datagrams, and the network service loop runs on the BSP in Ring 0 while the APs idle.
- The VMM is meant for test and benchmark use. It validates the kernel image, every exit and every virtio ring and buffer address, but other guest behavior (for example COM1 output volume) is not rate limited.
- Nested KVM hides some hardware behavior. The shootdown test checks the positive path: every remote probe faults on its next access after the acknowledgement. A negative control without `INVLPG` is not reported, because nested SVM flushes the L2 TLB on the transitions that deliver the IPI.
- The shootdown's `cap_check` is the shared S1 leaf, which requires a positive epoch equal to the object's but does not read the object's live state (`obj_init` and `obj_revoke_all` clear that state only when they retire the entry to epoch `-1`, which no positive capability epoch can match). The C twin mirrors it exactly. The network path's `svc_cap_ok` checks both.
