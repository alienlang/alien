# AlienOS SMP + VirtIO-Net on x86-64 `/dev/kvm`

This guide covers the multi-vCPU AlienOS guest in [`examples/alien_os/smp_net_x64/`](../../../examples/alien_os/smp_net_x64/README.md): INIT-SIPI-SIPI bring-up of 1, 2, or 4 vCPUs, preemptive LAPIC-timer round-robin scheduling, cross-vCPU TLB shootdown IPIs, and a Typed Alien-S virtio-mmio v2 driver with Ethernet/ARP/IPv4/UDP, echo, HTTP/1.0, and framed RPC.

It also documents [`tests/os/run_os_smp_net_test.aln`](../../../tests/os/run_os_smp_net_test.aln) and [`bench/alien_os/run_smp_net_bench.aln`](../../../bench/alien_os/run_smp_net_bench.aln). See [`alien-os-design.md`](alien-os-design.md), [`os-boot.md`](../../os-boot.md), and [`alien-s.md`](../../alien-s.md).

<p align="center"><img src="../../assets/charts/bench-os-smp-net.svg" alt="AlienOS SMP and virtio-net benchmark: UDP echo round trips, per-frame leaf cost, preemptive scheduling and TLB shootdown latency" width="420"></p>

## Quickstart

```sh
export PATH="$PWD/build:$PATH"
build/alien-run --lib-dir lib tests/os/run_os_smp_net_test.aln            # 73 checks
WORK=$(mktemp -d)
build/alien-run --lib-dir lib examples/alien_os/smp_net_x64/build_smp_net.aln "$WORK"
"$WORK/kvm_smp_net" --kernel "$WORK/smpnet-aos.elf" --cpus 4 --script-text $'smp\nsched 300 6 1000\nshoot 32\nhalt\n'
build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  bench/alien_os/results/smp_net_results.json docs/assets/charts/bench-os-smp-net.svg
```

Requirements: `cc`, `as`, `ld`, `build/alien-compiler`, `build/alien-ir-verify` (the build fails closed without it), `/dev/kvm` with `KVM_CAP_IRQCHIP` (rootless; no TAP device or `NET_ADMIN`), and `taskset` for benchmarks. Missing optional prerequisites print `[SKIP]`.

## 1. Components

- **`net_emit.aln`:** Typed Alien-S leaves for the virtio-net driver, stack, services, scheduler core, LAPIC timer, IPI and TLB shootdown; emits the x86-64 leaf blob at the checked text VMA (`0x4000c0`), an export wrapper, and x86-64/AArch64 MIR dumps.
- **`build_smp_net.aln`:** unlinks stale outputs, then gates linking on `alien-ir-verify --strict-unpriv` (45/45 x86-64 and 45/45 AArch64 leaves, identical names) and exact `.globl` parity (21 exports in both dumps); `--check-mir WORK [VERIFIER]` re-runs only the gate.
- **`net_c.c`:** bare-metal C twin of all 21 exported leaves (`gcc -O3 -mgeneral-regs-only`) with identical layouts, S1 capability rules (retired objects never resurrect, epochs saturate to `-1`, non-positive epochs never authorize), and modulo-2^64 cursors; failed checks trap with `ud2`.
- **`smp_entry.S`:** Xen PVH 32-bit entry, long mode, real-mode AP trampoline at `0x8000`, 22-quadword trap frame stubs with `SWAPGS`, Ring-3 domain code.
- **`smp_kernel_leaves.aln`:** Typed Alien-S Ring-0 leaves (`68/68` `--strict-unpriv` x86-64, `smp-kernel-leaves.o`): W^X page tables, PVH cmdline/decimal parsing, per-CPU GDT/TSS/IDT and live CR0/CR4/EFER checks, domain setup, expected O(n) 3-way quickselect latency stats, witness fault validation, port-table lookup.
- **`smp_ring0_emit.aln`, `smp_guest_entry.als`:** Ring-0 kernel object for per-CPU GDT/TSS/IST stacks, `IA32_GS_BASE`, xAPIC, AP bring-up, domain page tables, scheduler/shootdown orchestration, serial shell.
- **`kvm_smp_net_{main,cli,kvm,vmm,threads,frames,wire}.aln`, `kvm_smp_net_{device,policy}.als`, `vnet_unit_test.aln`:** rootless Pure-Alien VMM with no C: strict CLI, 405-check wire client, and a Typed Alien-S host module for storage, admission and device events (64 MiB RAM, 1..4 vCPU threads on the in-kernel irqchip, line-buffered COM1, ACPI poweroff, VirtIO 1.2 device).
- **`net_linux.aln` and `net_linux_serve.als`, `leaf_bench_main.aln`, `leaf_security_test.aln`:** Linux baselines over the same libc socket calls a C program would make, direct-call leaf benchmark, Pure-Alien negative security parity probe across both twins. `smp_net_abi.aln` renders the twin's layout header into the work directory, checking each layout against the leaf constants first.

The same entry stubs and glue link twice: Alien-S blob (`smpnet-aos.elf`) and C twin (`smpnet-c.elf`).

## 2. SMP bring-up

- **BSP:** enters `boot32` via the Xen PVH note with `EBX = hvm_start_info` and command line `cpus=N tsc_khz=K` (from `KVM_GET_TSC_KHZ`); maps 1 GiB of global 2 MiB supervisor pages and the uncached 3..4 GiB device window, clears `EFER.SCE`, enables PAE, PGE, `EFER.LME|NXE`, and `CR0.PG|WP|NE|TS|MP|PE`, and enters long mode.
  - Before APs start, `protect_kernel` demotes trampoline, kernel image and Alien-S leaf pages to 4 KiB W^X, unmaps page 0, and sets `NX` on all data and MMIO mappings.
- **APs:** created after `KVM_CREATE_IRQCHIP` (KVM holds them in wait-for-SIPI); the BSP sends INIT, waits 10 ms, and sends SIPI vector `0x08` (a second after 200 ms if needed) via `ipi_send`.
  - Each AP starts in real mode at `0x0800:0000`, loads a trampoline GDT with Accessed bits pre-set (page stays RX under `CR0.WP`), enters long mode on a shared `.bss` bootstrap stack one AP at a time, and calls `ap_main` on its own 16 KiB LAPIC-indexed stack.
- **Per-CPU state:** a GDT and 64-bit TSS per CPU: `RSP0` for Ring-3 exceptions, IST1 `#DF`, IST2 timer/shootdown/kick, **IST3** (`nmi_stacks[c]`) fatal NMIs (`isr_2`) via a lock-free, GS-independent shutdown write (`G_SHUTDOWN_NMI` to `G_SHUTDOWN_PORT`).
  - Each CPU enables `CR0.TS|MP` (Ring-3 x87/SSE traps, so vector state cannot leak) and advertised `CR4.SMEP|SMAP|UMIP`, points `IA32_GS_BASE` at its per-CPU block, keeps `IA32_KERNEL_GS_BASE = 0` for Ring 3, and runs `SWAPGS` on Ring-3 trap entry/exit.
- **Flag discipline:** BSP and APs load `RFLAGS = 2` once they have a stack (clearing `AC`, `DF`, `IF`, `TF`, `NT`, `IOPL`); every trap stub clears `RFLAGS.AC` (`pushfq`/`popfq`, with or without SMAP) and `DF` before Ring-0 C runs.
  - Ring-3 domains deliberately set `DF` and `AC`; every Ring-0 entry (`kernel_main`, `ap_main`, `trap_dispatch`) checks `RFLAGS` so `sched` and `prot` verify `dirty_traps > 0` and `flag_leaks = 0`.
- **Exception vectors:** all 32 have stubs matching their error-code shape (incl. `#VC`, `#SX`); user-triggerable (`#DE`, `#DB`, `#BP`, `#OF`, `#BR`, `#UD`, `#NM`, `#TS`, `#NP`, `#SS`, `#GP`, `#PF`, `#MF`, `#AC`, `#XM`, `#CP`) retire the domain; `#DF`, `#MC`, reserved, and virtualization vectors panic even from Ring 3.
- **Boot checks:** PVH `start_info` and its command line must lie in `[0x1000, 0x7000)` (never page 0), and decimal parsing saturates instead of wrapping. Boot verifies `gs:0` (self pointer) and `gs:8` (CPU index), printing `gs=ok`.
  - `prot` checks live per-CPU `CR0`, `CR4`, `IA32_EFER`, `CR3 == kernel_pml4`, W^X, page-0 unmapping, and `nmi_ist=1` across all online CPUs (filtering duplicate kicks via `prot_req_gen`).

## 3. Preemptive round-robin scheduler

- **Domains:** each owns its PML4, PDPT, PD, PT; kernel (`PDPT[0]`) and device (`PDPT[3]`) mappings are shared; the 1 GiB user window maps a shared RX code page, a private RW/NX data page, and a shared shootdown-probe page.
- **Timer:** periodic LAPIC timer at vector `0x30` per CPU, TSC-calibrated (about 1 GHz on KVM), 1 ms quantum in tests and benchmarks.
- **Context switch & faults:** the timer stub saves the 22-quadword frame and calls `sched_tick` under one spinlock (save context, pick the next runnable affinity-matching domain after the CPU's round-robin cursor, load it, update counters); glue switches `CR3` (serializing the current-domain store) and sends EOI via `lapic_eoi`.
  - Ring-3 faults call `sched_fault` to record vector, CPU, `CR2`, RIP, and error code, retire the domain, and schedule the next one.
- **No starvation:** `sched <ms> <counters> <quantum_us>` runs domain 0 (`jmp .` pinned to vCPU 0) alongside counting domains (odd pinned to vCPU 0, even floating), passing only if the spinner is preempted and every counter advances.

## 4. TLB shootdown on capability revocation

`shoot <iters>` runs one probe domain per AP looping on reads of `U_SHARED` while its S1 `CapSlot` over `ObjEntry` is live. Each revocation:

1. **Unmap & revoke:** under the scheduler lock, `tlb_unmap` clears each probe's PTE, `obj_revoke_all` bumps the object epoch (invalidating all derived capabilities), and the BSP records CPUs running a probe; later switches reload `CR3` after unlock.
2. **Shootdown IPI:** `tlb_shoot` publishes address and new sequence (release) and sends vector `0x40` (all-excluding-self ICR shorthand when targeting all other CPUs, else per-CPU IPIs); `tlb_wait` spins until all targets acknowledge.
3. **Target flush:** each target reads the sequence (acquire), reads the address, executes `INVLPG`, stores the captured sequence after a full fence in `tlb_ack`, and sends EOI.
4. **Fault & final state:** every probe must fault with vector 14 (`CR2 = U_SHARED`, not-present user read, matching CPU/RIP, magic last read), at most one in-flight iteration past acknowledgement. Non-final iterations re-mint and restart probes; finally probes remain `DS_FAULTED` with zero `U_SHARED` PTE and failing `cap_check` (`final_revoked=1`).

## 5. VirtIO-Net device and Typed Alien-S driver

- **Device (`kvm_smp_net_device.als`, `vmm_vnet_leaves.aln`):** VirtIO-MMIO v2 at `0xd0000000` (`DeviceID = 1`, `VIRTIO_NET_HDR_SIZE = 12`) offering only `VIRTIO_F_VERSION_1`, `VIRTIO_F_IN_ORDER`, `VIRTIO_NET_F_MAC`; queue 0 (RX) and 1 (TX), up to 256 entries, over `socketpair(AF_UNIX, SOCK_DGRAM)`.
  - Ring and buffer GPAs are confined to `[G_NET + NET_DMA_OFF, G_NET + NET_LEN)` (`vnet_aln_gpa_ok`, not overlapping active rings); `NET_DMA_OFF = 0x1000` keeps the guest control page (header, counters, port table, S1 capability/object tables) device-invisible.
  - Descriptor fields and avail entries are read once (single-copy atomic loads, page-congruent host mapping); `QueueReady` accepts only `0` or `1`, validates alignment and disjointness, and resets cursors on toggle; `Status` enforces VirtIO 1.2 monotonic transitions (`ACKNOWLEDGE|DRIVER`, `FEATURES_OK`, `DRIVER_OK` requiring both queues ready), and no frame moves before `DRIVER_OK`.
  - Chains detect cycles (256-bit visited mask) and reject zero-length, oversized (`> 1526` B) or invalid-flag descriptors; malformed requests or out-of-window avail indices latch `DEVICE_NEEDS_RESET` and `vnet.broken` (failing the VM); a guest seeing a malformed used ring calls `vnet_reset`.
- **VMM (`kvm_smp_net_policy.als`, `kvm_smp_net_device.als`) validates** `KVM_EXIT_IO` (byte-wide COM1, single 16-bit shutdown OUT, all other ports fail closed), `KVM_EXIT_MMIO` (4-byte aligned within the 512-byte window), `KVM_GET_VCPU_MMAP_SIZE`, strict CLI ranges (exit `2` on invalid args), and byte-by-byte COM1 recognition of `net: ready` across 511-byte flushes.
- **ELF64 loader:** validates the whole image before opening `/dev/kvm` (zero guest bytes written on rejection). Requires ELF64 LSB x86-64 `ET_EXEC`, no `PT_INTERP`/`PT_DYNAMIC`/`PT_TLS`, overflow-safe spans, `p_filesz <= p_memsz`, `PF_R` set with no `W+X`, and power-of-two `p_align >= 4096` congruent with `p_vaddr`.
  - Also requires identity linking (`p_vaddr == p_paddr`), no overlap with page 0, PVH, DMA, domain pool, or sibling segments (and no shared 4 KiB page with differing W/X flags), and a strict `XEN_ELFNOTE_PHYS32_ENTRY` (`descsz == 4`) matching `e_entry` inside file-backed executable bytes.
- **Transport modes:** doorbell (`notify`): `QueueNotify` traps to the vCPU thread for synchronous TX; a blocking RX thread fills buffers. `poll`: the device sets `VIRTQ_USED_F_NO_NOTIFY` and one thread busy-polls socket and TX avail ring; the guest sets `VIRTQ_AVAIL_F_NO_INTERRUPT` and polls used rings (zero steady-state VM exits).
- **Typed Alien-S driver:** `vnet_init` checks `MagicValue`, `Version`, `DeviceID` before writing, resets, negotiates MAC, `VERSION_1`, `IN_ORDER`, configures both 64-entry split queues, posts 2 KiB RX buffers, reads MAC under stable `ConfigGeneration`, and sets `DRIVER_OK`.
  - `net_poll` reads both used indices before one acquire fence, drains up to 32 RX buffers (`12 <= len <= 1526`), runs the stack, queues replies, reposts buffers, publishes avail indices after `fence-rel`, runs `fence-seq` (`mfence`) before checking suppression flags, and rings `QueueNotify` only when requested; all register accesses use checked `mmio-load-u32`/`mmio-put-u32!`.

## 6. Network stack and services

- **Ethernet:** accepts `14..1514` B frames unicast to the device MAC or broadcast (broadcast only for ARP, even if the device MAC is `ff:ff:ff:ff:ff:ff`).
- **ARP:** answers requests for `10.0.2.15` (`htype 1`, `ptype 0x0800`, lengths 6/4, opcode 1); the Alien-S leaf packs adjacent reply fields into 64-bit stores inside the checked 54-byte TX window.
- **IPv4:** requires version 4, `IHL >= 5` (skipping options), consistent length, zero RFC 791 reserved flag (`0x8000`), no fragmentation (`(flags_frag & 0xbfff) == 0`), matching destination IP, and a valid header checksum.
- **UDP:** checks `8 <= ulen <= tot - ihl` and nonzero pseudo-header checksums (RFC 1071 little-endian word sums accumulated in registers); replies carry DF, TTL 64, fresh IP id, and both checksums.
- **Capability-gated services:** each port binds a `CapSlot` + `ObjEntry` checked on every datagram via `svc_cap_ok` (S1 `cap_check` rule): **port 7** UDP echo (payload verbatim); **port 80** HTTP/1.0 echo (`GET /path HTTP/1.0\r\n` or `HTTP/1.1\r\n`, path `<= 1024` B, returns `200` `text/plain` with the path, malformed requests `400`).
  - **Port 9000 (framed RPC):** big-endian header (`ARPC`, op, id, two 64-bit args) supporting add, FNV-1a of trailing bytes, received frame count, echo, and loop stop.
- **Revocation:** `netcap revoke 80` bumps port 80's object epoch (HTTP drops, echo and RPC continue); `netcap grant 80` mints a capability at the new epoch.
- **Wire client** (`kvm_smp_net_{frames,wire}.aln`): independent checksums, every reply field verified, a witness echo after each expected drop; suite: ARP edge cases, nine echo sizes (up to 1,472 B), zero checksum, IPv4 options, bad checksums, fragments, reserved flag `0x8000`, foreign/multicast/broadcast MACs, malformed IPv4/UDP headers, unbound ports, IPv6, a 48-frame burst, 300 ring-wrapping echoes, nine HTTP cases, seven RPC cases, and port-80 revoke/re-grant.

## 7. Verification

`tests/os/run_os_smp_net_test.aln` (`--require-kvm` fails closed on non-host skips) builds everything and runs **73 checks** (`73/73` on `/dev/kvm`):

- **VirtIO 1.2 & DMA aperture (`vnet_unit_test.aln`):** status transitions, `FEATURES_OK`/`DRIVER_OK` gating, mutations while ready, ring overlaps, `QueueReady` cursor resets, TX `EAGAIN` retry, oversized/empty RX, cyclic/chained/invalid TX descriptors, aperture confinement, 16-bit avail/used wraparound (`test_aperture_and_wrap`), control-page exclusion (`test_control_page_exclusion`), and page-congruent host mappings (`test_driver_ok_gate`).
- **ELF64 loader, CLI & port policy:** bad ELFs and non-regular paths (`W+X`, executable `PT_GNU_STACK`, missing `PF_R`, invalid `p_flags`/`p_align`, non-identity segments, PA 0, `filesz > memsz`, overlaps with PVH/DMA/domain pool/trampoline, overflow spans, bad `PT_NOTE`, `e_entry` mismatches, FIFO/directory paths) exit `1` before `/dev/kvm` is opened (`--kvm-dev /nonexistent/...`, never `77`).
  - Plus `EXIT_NO_KVM` (`77`), CLI exit `2` with `Usage:`, pre-KVM `--script` snapshotting, and `io-test` unmodeled/bad-width port rejection.
- **Build MIR gate:** `MIR-GATE PASS x64=45/45 a64=45/45 exports=21/21 parity=ok` (offset-0 `IR-VERIFY PASS (`, structural MIR parsing, canonical `.elf.map`, `.S` export parity); `build_smp_net.aln --check-mir` reruns on pristine and tampered dumps, maps, wrappers, blobs and missing/fake verifiers; `nm` confirms C-twin exports.
- **COM1 flush & `net: ready` split:** 126 blank prompts split `net: ready` across the 511-byte boundary (columns 508..517) and all wire stages still pass; 130 blank lines verify atomic chunk flushing (zero dropped characters).
- **Boot, architectural witnesses & CPUID negatives:** both twins boot with 1, 2, and 4 vCPUs (`apic=0,1,2,3 gs=ok,ok,ok,ok`), passes repeated 4-vCPU `prot` checks (`cr0_ts=1`, `smep=1`, `smap=1`, `wx=1`, `no_sce=1`, `nmi_ist=1`, `flag_leaks=0`, `page0=unmapped`), and runs Ring-3 `witness` (`dirty_traps=3 flag_leaks=0` plus `sgdt -> #GP` `umip_vec=13` or `skip-host`).
  - `--nosmap` / `--noumip` controls clear `CR4.SMAP`/`CR4.UMIP` while `pushfq`/`popfq` stubs keep `flag_leaks=0`; **fatal NMI IST3 gate**: `nmi-test` on 4 vCPUs exits via IST3 with `guest halted on NMI` (exit `1`, no panic, no shell return).
- **Scheduler, SMP race & shootdown stress:** `sched 200 6 1000` passes on 1, 2, and 4 vCPUs (`dirty_traps == ticks - idle_ticks`, `flag_leaks = 0`), plus a 4-vCPU stress run of 16 domains at 200 us quantum interleaved with 192 TLB shootdowns (576 remote faults).
  - 24 `shoot 1` and 12 `sched 1 2 50` runs on 4 vCPUs pinned to 2 host CPUs check fault publication, latched ticks and AP stop handshakes; `shoot 32` passes on 2 and 4 vCPUs (`final_revoked=1`).
- **Network & stdout atomicity:** the 405-check wire suite passes for both twins in `poll` and `notify` with identical reply digests, repeated `poll` (5x) and `notify` (3x).
- **Leaf edge & negative security parity (`leaf_security_test.aln`):** byte-identical net regions across both twins for `net_poll` with `budget <= 0`, strict CRLF `HTTP/1.0`/`HTTP/1.1` parsing, malformed RPC `op == 1`, and the broadcast-MAC demux matrix.
  - Hostile inputs: retired-object non-resurrection, `INT64_MAX` saturation to `-1`, forged `cap_check` epochs (`-1`, `0`, `-5`, `INT64_MIN`), scaling overflow, short/negative lengths, corrupted used rings and 16-bit wraparound, bad device bring-up, `csum_fold` edges, corrupted scheduler state, and 22 inputs that must trap on `ud2` inside each twin's own code (`SIGILL` verified in child processes).
  - A seeded differential fuzzer runs 200,000 capability ops with table corruption and 50,000 mutated frame polls on both twins (byte-identical memory and results). **Bounds trap:** a truncated 64-byte checksum slice stops in the Alien-S leaf with `#UD` (`rt_prim_oob`), reported as `(Alien-S bounds trap)`.
- **`alien-ir-verify --strict-unpriv`:** **45/45 x86-64 and 45/45 AArch64** leaves pass with zero exclusions (`xa-dump-air-a64-s-mir-to` for AArch64; exact emitted instructions for x86-64); missing compiler or verifier binaries fail closed. CFG-exact CRF `cs -> r11` demotion in [`src/be/x64/xa_be_x64_opts_a.aln`](../../../src/be/x64/xa_be_x64_opts_a.aln) removes frameless `rbx` saves in `vnet_init`, `sched_fault`, `tlb_wait` and enables a tail call in `sched_fault`.

## 8. Benchmark

- **Pinning** (`SMP_NET_CPU_BASE`, default `16`): 1-vCPU guest / Linux server on `BASE`; device thread / `leaf_bench` on `BASE+1`; wire client / Linux client on `BASE+2`; 2- and 4-vCPU guests on `BASE..BASE+3`.
- **Committed captures** (schema `alien-os-smp-net-bench/1`, 192-CPU AMD EPYC-Genoa host, nested L2 KVM, Linux 6.16.1): the SVG chart ([`bench-os-smp-net.svg`](../../assets/charts/bench-os-smp-net.svg)) and Section 8 tables below record the CPUs 72..75 capture (loadavg `43.60 38.80 49.34` -> `29.77 35.59 46.79`); [`bench/alien_os/results/smp_net_results.json`](../../../bench/alien_os/results/smp_net_results.json) holds a subsequent CPUs 88..91 31-round capture on the same host.
- **Method:** 31 rotated rounds of all 18 arms (2,000 round trips per latency arm, 16,000-frame throughput with 32 in flight, 20,000 leaf iterations, a 200 ms scheduler run, or 64 shootdowns); medians across rounds, paired ratios are medians of same-round Alien-S/C ratios.

Reproduce into a scratch directory:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
SMP_NET_CPU_BASE=72 taskset -c 72-75 build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  "$WORK/smp_net_results.json" "$WORK/bench-os-smp-net-raw.svg"
```

### 8.1 Network: AlienOS vs C -O3 guest

- **Poll mode (zero steady-state VM exits)** stays within 0.5% of bare-metal C `-O3` on paired medians (raw throughput trails -3.6%); **doorbell mode (`notify`)** edges C on all 5 metrics, each TX adding one nested `KVM_EXIT_MMIO` (~12.5 us per round trip). Guest cycles per frame: `1,531` vs `1,529` (`1.001x` raw, `0.987x` paired around `net_poll`, 22/31 wins).
- **Matrix** (AlienOS vs C `-O3` us; Alien-S/C raw / paired, wins):
  - UDP echo 64 B: poll 10.89 vs 10.81 (1.008 / 1.000, 14/31); doorbell 23.35 vs 23.55 (0.992 / 0.991, 17/31).
  - RPC add: poll 11.80 vs 11.80 (1.000 / 1.000, 14/31); doorbell 23.59 vs 23.82 (0.990 / 0.994, 18/31).
  - HTTP/1.0 GET: poll 11.90 vs 11.78 (1.010 / 1.005, 12/31); doorbell 23.58 vs 24.05 (0.981 / 0.984, 22/31).
  - UDP echo 1472 B: poll 15.03 vs 14.91 (1.008 / 1.002, 14/31); doorbell 26.75 vs 27.24 (0.982 / 0.989, 19/31).
  - Throughput 64 B, 32 in flight (kpps, higher is better): poll 351.5 vs 364.5 (0.964 / 1.001, 16/31); doorbell 222.1 vs 220.6 (1.007 / 1.011, 20/31).

### 8.2 Network: AlienOS vs Linux on the same CPUs

- **Latency** (AlienOS poll vs Linux UDP loopback / blocking Unix socketpair / spinning Unix server, us): 64 B echo **10.89** vs 20.00 / 15.68 / 8.19 (**1.84x** and **1.44x** faster than the first two); RPC add **11.80** vs 20.06 / 15.91 / 7.66; HTTP/1.0 GET **11.90** vs 20.23 / 16.03 / 9.34; 1472 B echo **15.03** vs 20.39 / 16.54 / 9.61.
- **64 B throughput (32 in flight, kpps):** AlienOS poll **351.5** (**1.63x** Linux UDP loopback 215.2); Linux Unix socketpair 470.9, spinning server 470.3.
- **Wire floor:** the spinning Unix server (8.19 us / 470.3 kpps) bounds this VMM's socketpair wire; the guest adds one device-thread hop (~2.7 us at 64 B).

### 8.3 Leaf code generation: direct calls, no VM exits

`leaf_bench` calls the Alien-S blob and C `-O3` twin directly on identical frames (simulated in-order device), reporting trimmed-mean cycles per frame and asserting byte-identical replies, headers, counters and scheduler tables.

- **Committed capture:** **7/7** wins vs GCC `-O3`, **`0.946x` paired geomean** (`0.947x` raw); Alien-S vs C cycles (paired, wins):
  - `sched_tick` (7 runnable domains) **65.24** vs 70.59 (0.926, 27/31); UDP echo 1472 B **472.04** vs 525.13 (0.896, 28/31; `0.899x` raw); HTTP/1.0 GET **170.49** vs 189.08 (0.903, 29/31); UDP echo 64 B **154.32** vs 157.33 (0.977, 28/31).
  - RPC add **151.95** vs 153.34 (0.987, 23/31); ARP reply **110.40** vs 111.01 (0.997, 17/31; `0.995x` raw); UDP echo 64 B, 32 frames per poll **53.21** vs 56.55 (0.942, 28/31).
  - The 6-bar SVG panel ([`docs/assets/charts/bench-os-smp-net.svg`](../../assets/charts/bench-os-smp-net.svg)) omits `rpc_add`, which stays in the JSON.
- **Historical hardened-twin capture** (prior CPU-24 run, median of 3): **7/7 wins at `0.936x` geomean** (`0.9360x`, `0.9356x`, `0.9347x`). S1 capability leaves run during setup only.
- **Hot-path techniques** (C twin and checks unchanged): buffer windows checked once against constants (inner header checks elided), 16-byte checksum steps, one acquire fence per poll, `tail-leaf` / `splice-into!` inlining into `net_poll`, narrow-store range proofs, MMIO alignment propagation, spill-load ALU folding, fixed-slot port lookup.

### 8.4 SMP scheduling and shootdown

- **Preemptive scheduling work (M increments/s, higher is better):** 1 vCPU **405.2** vs C 405.2 (`1.000x` raw / `1.017x` paired, 17/31); 2 vCPUs **831.0** vs C 843.6 (`0.985x` / `0.984x`, 14/31); 4 vCPUs **1,721.9** vs C 1,722.2 (`1.000x` / `1.002x`, 16/31).
- **Scaling:** **2.05x** (1 -> 2 vCPUs) and **4.25x** (1 -> 4); the vCPU-0 spinner is preempted 29, 36, and 50 times in 200 ms.
- **Tick cost (1 vCPU, glue + leaf + EOI):** **11,211** vs **11,017** C cycles (`1.018x` raw, **`1.000x` paired**, `15/31`); `leaf/sched_tick` (`0.924x` raw / `0.926x` paired) is `< 1%` of it (`>99%` is glue/EOI/VM-exit cost).
- **TLB shootdown (us):** 2 vCPUs (1 target) **25.32** vs C 25.18 (`1.006x` raw / `1.007x` paired, 11/31); 4 vCPUs (3 targets) **28.53** vs 28.90 (`0.987x` / `1.000x`, 15/31), ~12.7% above one target via all-excluding-self shorthand.

### 8.5 Historical uncommitted capture on CPUs 24-27 (hardened C twin, VMM, and kernel)

- A 31-round local capture (`SMP_NET_CPU_BASE=24`, 2,000 iterations) of the hardened C twin, VMM, stubs and glue (the committed SVG uses CPUs 72..75 and the committed JSON uses CPUs 88..91; see Section 8): leaves 7/7 Alien-S wins at `0.923x` geomean (`0.817x` on 1,472 B echo to `0.987x` on 64 B echo; `sched_tick` `0.910x`).
- Guest vs C `-O3` paired `0.989x-1.010x` (nested-KVM noise floor; 2.14x and 4.37x scaling); vs Linux, 64 B echo **1.74x faster** than UDP loopback (18.97 us) and **1.42x** than blocking socketpair (15.48 us), throughput **1.74x** (346.5 vs 199.6 kpps).

## 9. Limits

- A measurement/verification kernel, not a general OS: no interrupt-driven RX (`VIRTQ_AVAIL_F_NO_INTERRUPT`), IOAPIC routing, TCP or IP fragmentation; one 64-entry queue pair; HTTP/1.0 over UDP; the service loop runs on the BSP in Ring 0 while APs idle.
- The VMM validates the image, every exit and every virtio ring/buffer address, but does not rate-limit other guest output (e.g. COM1 volume).
- Nested KVM (SVM) flushes the L2 TLB on IPI delivery, so the shootdown test verifies the positive fault path, not a negative control without `INVLPG`.
- Shootdown's `cap_check` is the shared S1 leaf (positive epoch equal to the object's; `obj_init` and `obj_revoke_all` retire entries to `-1`, which no positive epoch matches), mirrored by the C twin; the network path's `svc_cap_ok` checks epoch and live state.
