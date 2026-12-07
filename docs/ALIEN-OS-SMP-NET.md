# AlienOS SMP + VirtIO-Net on x86-64 `/dev/kvm`

This guide covers the multi-vCPU AlienOS guest in [`examples/alien_os/smp_net_x64/`](../examples/alien_os/smp_net_x64/README.md): real INIT-SIPI-SIPI bring-up of 1, 2 or 4 vCPUs, a preemptive LAPIC-timer round-robin scheduler, cross-vCPU TLB shootdown IPIs on capability revocation, and a virtio-mmio v2 network device driven by a Typed Alien-S driver and an Ethernet/ARP/IPv4/UDP stack with an echo service, a minimal HTTP/1.0 echo micro-service and a framed RPC. It also documents the verification suite ([`tests/run_os_smp_net_test.aln`](../tests/run_os_smp_net_test.aln)) and the pinned benchmark ([`bench/alien_os/run_smp_net_bench.aln`](../bench/alien_os/run_smp_net_bench.aln)).

For the three-layer architecture see [`ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md); for the single-vCPU boot image and its block device see [`ALIEN-OS-BOOT.md`](ALIEN-OS-BOOT.md); for the Typed Alien-S subset see [`ALIEN-S.md`](ALIEN-S.md).

<p align="center"><img src="assets/bench-os-smp-net.svg" alt="AlienOS SMP and virtio-net benchmark: UDP echo round trips, per-frame leaf cost, preemptive scheduling and TLB shootdown latency" width="420"></p>

## Quickstart

```sh
export PATH="$PWD/build:$PATH"
build/alien-run --lib-dir lib tests/run_os_smp_net_test.aln            # 37 checks, about 35 s
WORK=$(mktemp -d)
build/alien-run --lib-dir lib examples/alien_os/smp_net_x64/build_smp_net.aln "$WORK"
"$WORK/kvm_smp_net" --kernel "$WORK/smpnet-aos.elf" --cpus 4 --script-text $'smp\nsched 300 6 1000\nshoot 32\nhalt\n'
build/alien-run --lib-dir lib bench/alien_os/run_smp_net_bench.aln "$WORK" 31 2000 \
  bench/alien_os/smp_net_results.json docs/assets/bench-os-smp-net.svg
```

Requirements: `cc`, `as`, `ld`, `build/alien-compiler`, `/dev/kvm` with `KVM_CAP_IRQCHIP` (the guest runs as an ordinary user; no root, TAP device or `NET_ADMIN`), `build/alien-ir-verify` for the MIR checks and `taskset` for the benchmark. Missing prerequisites print `[SKIP]`.

## 1. Components

| Path | Role |
|---|---|
| `net_emit.aln` | Typed Alien-S leaves and their emitter. The leaves are the virtio-net driver, the network stack and services, the scheduler core and the LAPIC timer, IPI and TLB shootdown protocol. The emitter writes the x86-64 leaf blob at the compiler's checked text VMA (`0x4000c0`), an assembler wrapper exporting each leaf, and x86-64 and AArch64 MIR dumps. |
| `net_c.c` | Bare-metal C twin of every exported leaf (`gcc -O3 -mgeneral-regs-only`), with the same layouts and checks; a failed check traps with `ud2` |
| `smp_entry.S` | Xen PVH 32-bit entry, kernel page tables and long mode, the real-mode AP trampoline linked at `0x8000`, uniform 22-quadword trap frame stubs with `SWAPGS`, and the Ring-3 domain code |
| `smp_kernel.c` | Freestanding platform glue: per-CPU GDT, TSS and IST stacks, `IA32_GS_BASE`, xAPIC setup, AP bring-up, per-domain page tables, scheduler and shootdown orchestration, the serial shell |
| `kvm_smp_net.c`, `vmm_vnet.h`, `vmm_wire.h`, `wire_frames.h`, `vnet_unit_test.c` | Rootless VMM: 64 MiB RAM, 1 to 4 vCPU threads on the in-kernel irqchip, line-buffered COM1, ACPI-style poweroff, the VirtIO 1.2 network device (`vmm_vnet.h` plus its host unit test `vnet_unit_test.c`) and the scripted wire client |
| `net_linux.c`, `leaf_bench.c` | Linux socket baselines and the direct-call leaf benchmark |

The guest links the same entry stubs and glue twice, once against the Alien-S blob (`smpnet-aos.elf`) and once against the C twin (`smpnet-c.elf`); only the leaf implementation differs.

## 2. SMP bring-up

- **BSP.** The VMM enters `boot32` through the Xen PVH note with `EBX = hvm_start_info` and a command line `cpus=N tsc_khz=K` (from `KVM_GET_TSC_KHZ`). The BSP maps 1 GiB of global 2 MiB supervisor pages plus the uncached 3 to 4 GiB device window, enables PAE, PGE, `EFER.LME|NXE` and `CR0.PG|WP|NE|TS|MP|PE`, and enters long mode. Before bringing up APs, `protect_kernel` demotes the 2 MiB pages holding the trampoline, kernel image and Alien-S leaves to 4 KiB W^X pages, unmaps physical page 0, and sets `NX` across all data and MMIO mappings.
- **APs.** The VMM creates every vCPU after `KVM_CREATE_IRQCHIP`, so KVM holds the APs in wait-for-SIPI. The BSP sends INIT, waits 10 ms, and then sends SIPI with vector `0x08` (and a second SIPI if the AP is not up after 200 ms) to each AP through the xAPIC ICR (the `ipi_send` leaf), following the MultiProcessor Specification timing. Each AP starts in real mode at `0x0800:0000`, loads a trampoline GDT (with Accessed bits pre-set so the trampoline page stays strictly read/execute under `CR0.WP`), uses a `.bss` bootstrap stack to enter long mode on the protected kernel page tables, and calls `ap_main` on its own 16 KiB kernel stack indexed by its LAPIC id. APs start one at a time, so they share the bootstrap stack safely.
- **Per-CPU state and isolation.** Every CPU gets its own GDT with its own 64-bit TSS. `RSP0` takes Ring-3 exceptions, IST1 takes `#DF` and NMI, and IST2 takes the timer, shootdown and kick vectors. Each CPU enables `CR0.TS|MP` (trapping Ring-3 x87/SSE so unsaved vector state cannot leak across preemptive switches) and `CR4.SMEP|SMAP` when advertised by CPUID, writes `IA32_GS_BASE` to its per-CPU block and keeps `IA32_KERNEL_GS_BASE = 0` for Ring 3. Trap stubs clear `RFLAGS.AC` and `SWAPGS` on every Ring-3 entry and exit. Boot checks `gs:0` (self pointer) and `gs:8` (CPU index) on each CPU and prints `gs=ok`; the `prot` shell command verifies W^X, page-0 unmapping, `CR0.TS|MP`, and `SMEP`/`SMAP` across all online CPUs.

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
4. The BSP then requires every probe to fault: vector 14, `CR2 = U_SHARED`, a not-present user read, the probe's own CPU and RIP, and the magic value as the last successful read. The probe may complete at most one more loop iteration after the acknowledgement (a load that was already done before the IPI). Then the capabilities are re-minted at the new epoch, the page is remapped and the probes restart.

## 5. VirtIO-Net device and Typed Alien-S driver

- **Device** (`vmm_vnet.h`): virtio-mmio version 2 at `0xd0000000`, `DeviceID = 1`, `VIRTIO_NET_HDR_SIZE = 12`. The device offers only `VIRTIO_F_VERSION_1`, `VIRTIO_F_IN_ORDER` and `VIRTIO_NET_F_MAC`, uses queue 0 for receive and queue 1 for transmit, and accepts at most 256 entries. Its wire is one end of `socketpair(AF_UNIX, SOCK_DGRAM)`, one datagram per Ethernet frame. Every guest ring and buffer address is bounds-checked against guest RAM and verified not to overlap any active ring. `QueueReady` accepts only `0` or `1`, validates alignment and pairwise disjointness across both queues, and resets `last_avail` and `used_idx` on every toggle. `Status` enforces VirtIO 1.2 monotonic driver bits (`DRIVER_OK` requires `ACKNOWLEDGE|DRIVER|FEATURES_OK` and `VERSION_1`). Descriptor chains detect cycles via a 256-bit visited mask and reject zero-length, oversized (`> 1526` B), unnegotiated-header-flag, or invalid-flag descriptors; an avail index more than one ring ahead or any malformed request stops the device and the VM. A guest that sees a malformed used ring (including `len > 1526`) resets the device (`vnet_reset`) and stops using it.
  - **Doorbell (`notify`) mode.** The `QueueNotify` write traps to the vCPU thread, which transmits synchronously; a blocking RX thread fills receive buffers.
  - **`poll` mode.** The device sets `VIRTQ_USED_F_NO_NOTIFY` on the transmit used ring, and one device thread busy-polls both the socket and the transmit avail ring, so the steady state has no VM exits. The guest sets `VIRTQ_AVAIL_F_NO_INTERRUPT` and polls its used rings; no interrupt is injected.
- **Driver** (`vnet_init`, `net_poll`): `vnet_init` reads `MagicValue`, `Version` and `DeviceID` before any write. It then resets the device, negotiates exactly MAC, `VERSION_1` and `IN_ORDER`, checks `FEATURES_OK`, installs both 64-entry split queues, posts every 2 KiB receive buffer, reads the MAC under a stable `ConfigGeneration` and enters `DRIVER_OK`. `net_poll` drains up to 32 used receive buffers, reading both RX and TX used indices before a single acquire fence (refreshing TX used only if the cached snapshot looks full). For each frame it checks `12 <= len <= 1526`, reserves the transmit slot of its avail index (`IN_ORDER` makes slot reuse safe once fewer than 64 transmissions are in flight), runs the stack and queues the reply. It then reposts the buffer, publishes both avail indices after a release fence (`fence-rel`), issues a full fence (written `fence-rw` in the source and expanded to `fence-seq`, which is `mfence` on x86-64) before reading the device's suppression flags, and rings `QueueNotify` only when they ask for it. Every register access is a checked `mmio-load-u32`/`mmio-put-u32!`, and the shared ring indices use volatile MMIO-width accesses.

## 6. Network stack and services

- **Ethernet.** Frames must be `14..1514` bytes and unicast to the device MAC or broadcast; broadcast is accepted only for ARP.
- **ARP.** The stack answers requests for `10.0.2.15` (htype 1, ptype `0x0800`, lengths 6/4, opcode 1).
- **IPv4.** The stack requires version 4, IHL of at least 5 (options are skipped), consistent total length, no fragment (`MF` clear and offset 0), our destination address and a valid header checksum.
- **UDP.** The stack checks the length (`8 <= ulen <= tot - ihl`) and, when the checksum field is nonzero, the pseudo-header checksum (RFC 768 allows zero). Checksums use the RFC 1071 byte-order-independent sum over little-endian words; reply IPv4 and UDP header checksums are accumulated in registers to avoid store-to-load forwarding stalls. Replies carry DF, TTL 64, a fresh IP id and both checksums.
- **Services.** Each port is bound to a service capability (`CapSlot` plus `ObjEntry` inside the net region). `svc_cap_ok` applies the S1 `cap_check` rule (a live slot and object, matching epoch, required rights) to every datagram.
  - **Port 7: UDP echo.**
  - **Port 80: HTTP/1.0 echo.** `GET /path HTTP/1.0\r\n` or `GET /path HTTP/1.1\r\n` (path at most 1024 bytes) answers `200` with the path as a `text/plain` body; anything else (bad method, bad minor version, truncated version, missing CRLF, missing leading `/`, or overlong path) answers `400`.
  - **Port 9000: framed RPC.** The request is big-endian: magic `ARPC`, op, id and two 64-bit arguments. The ops are add, FNV-1a of trailing bytes, frames received, echo, and stop the service loop.
- **Revocation.** `netcap revoke 80` bumps the HTTP object's epoch, so port 80 datagrams are dropped while echo and RPC keep working. `netcap grant 80` mints a capability at the new epoch.

The wire client (`vmm_wire.h`) builds frames with an independent big-endian checksum, then validates every reply: addresses, lengths, TTL and DF, both checksums and the payload. Each test that expects a drop sends a witness echo right after the bad frame and requires that echo to be the first reply. The basic phase covers ARP (valid, wrong IP, truncated, and reply opcode), nine echo sizes up to 1472 bytes, zero checksum, IPv4 options, bad IP and UDP checksums, fragments (MF and non-zero offset), foreign/multicast MAC, broadcast UDP, truncated Ethernet/IPv4 frames, invalid IPv4 version, `IHL < 5` and `IHL > total_len`, `total_len < IHL + 8` and `total_len > frame_len`, non-UDP protocol, `UDP len < 8` and `UDP len > payload`, unbound port, IPv6, a 48-frame burst, 300 echoes that wrap both rings, nine HTTP cases (valid and malformed) and seven RPC cases. Two more phases check port 80 while its capability is revoked and after it is granted again.

## 7. Verification

`tests/run_os_smp_net_test.aln` builds everything and runs 37 checks:

- **VirtIO 1.2 & ELF64 VMM guards.** `vnet_unit_test.c` directly tests `vmm_vnet.h` against invalid status transitions, post-`FEATURES_OK` feature writes, queue-register mutations and redundant `QueueReady=1` while ready, ring overlaps, `QueueReady` cursor resets and bad values, TX socket backpressure (`EAGAIN`) + clean retry, empty/oversized RX drops, zero-length/oversized/chained/cyclic/ring-overlapping TX descriptors, and malformed RX buffers; `kvm_smp_net` ELF loader checks reject W+X, PA 0 alias, `filesz > memsz`, and overlapping `PT_LOAD` segments with specific diagnostics.
- **Boot & kernel isolation.** Both guests boot with 1, 2 and 4 vCPUs (`apic=0,1,2,3 gs=ok,ok,ok,ok`) and pass the live 4-vCPU `prot` check (`cr0_ts=1`, `smep=1`, `smap=1`, `wx=1`, `no_sce=1`, `page0=unmapped`).
- **Scheduler & SMP stress.** `sched 200 6 1000` passes on 1, 2 and 4 vCPUs, and a 4-vCPU back-to-back stress run executes 16 domains at 200 us quantum interleaved with 192 TLB shootdowns (576 remote faults) on both `aos` and `c`.
- **SMP race stress.** For both guests, 24 back-to-back `shoot 1` and 12 `sched 1 2 50` runs on 4 vCPUs pinned to the first two allowed host CPUs from `/proc/self/status` `Cpus_allowed_list` (falling back to unpinned if pinning is denied) verify release-acquire fault publication, latched-tick gating, AP stop handshakes, and clean per-CPU tick invariants (`ticks > 0`, `idle <= ticks`, `switches <= ticks`).
- **Shootdown.** `shoot 32` passes on 2 and 4 vCPUs: every revocation produces one fault per remote probe, and no probe reads more than once after the acknowledgement.
- **Network & stdout atomicity.** The three-phase wire suite (404 checks) passes for both guests in both device modes with identical reply digests across all four runs, plus repeated stability checks in both `poll` (5x) and `notify` (3x) modes verifying line-buffered COM1 and locked `stdout` never interleave.
- **Leaf edge parity.** A direct host probe verifies `net_poll` with `budget <= 0` and strict CRLF `HTTP/1.0`/`HTTP/1.1` version termination (rejecting `HTTP/1.`, `HTTP/1.9`, `HTTP/1.10`, `HTTP/1.1x`, `HTTP/1.01`, bare `HTTP/1.1`, `HTTP/1.1\n`, and `HTTP/1.1\r`) on both the Alien-S blob and the C twin.
- **COM1 long-line flush.** A scripted run emitting 130 blank lines (over 511 bytes of prompts) before `smp` verifies atomic chunk flushing with zero dropped characters.
- **Bounds trap.** A checksum request over a truncated 64-byte slice stops in the Alien-S leaf with `#UD` (`rt_prim_oob`), and the kernel reports `(Alien-S bounds trap)`.
- **`alien-ir-verify --strict-unpriv`.** The AArch64 MIR of all 45 leaves (the same Typed Alien-S module, through `xa-dump-air-a64-s-mir-to`) passes. For the x86-64 bytes in the guest image, the emitter dumps the exact emitted per-leaf instruction lists, renaming only labels into the verifier's `xfn:` namespace and dropping the align32 padding before an entry label. 42 of 45 leaves pass. The other 3 (`vnet_init`, `sched_fault`, `tlb_wait`) are rejected only for an x86-64 verifier modeling gap in noguard leaves: a frameless `push rbx`/`pop rbx` save is not recognized as a callee-save. The test pins those exact three leaves to their exact diagnostics and fails on any other rejection or on fewer than 42 passing leaves. A missing `build/alien-compiler` or `build/alien-ir-verify` is a failure, not a skip.

## 8. Benchmark

The committed 31-round run ([`bench/alien_os/smp_net_results.json`](../bench/alien_os/smp_net_results.json), schema `alien-os-smp-net-bench/1`) pins every process inside CPUs 20 to 23 (`taskset -c 20-23`, matching `run_smp_net_bench.aln` with the CPU tuple shifted to 20..23: vCPU thread on 20, device thread on 21, wire client on 22, Linux server on 20 and client on 22, `leaf_bench` on 21, and 4-vCPU guests on 20..23). Each of 31 rounds runs all 18 arms in a rotated order, and every figure below is the median of the 31 per-round values. A per-round value is the median of 2,000 timed round trips (latency arms), a 16,000-frame run with 32 frames in flight (throughput), a 200 ms scheduler run, or 64 revocations (shootdown). The paired columns use per-round ratios.

**Environment.** AMD EPYC-Genoa Processor (a KVM virtual CPU, so every guest here is a nested L2 guest), Linux 6.16.1, gcc 14.4.1, host load average 6.1 to 6.4 on 192 vCPUs with CPUs 20 to 23 dedicated to the run.

To reproduce the exact CPUs 20-23 run recorded in [`bench/alien_os/smp_net_results.json`](../bench/alien_os/smp_net_results.json) (without modifying the tracked driver's default `16-19` tuple):

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
sed -e 's/"16-19"/"20-23"/g' -e 's/"16,17,18,19"/"20,21,22,23"/g' \
    -e 's/"16"/"20"/g' -e 's/"17"/"21"/g' -e 's/"18"/"22"/g' -e 's/"19"/"23"/g' \
    -e 's/CPUs 16-19/CPUs 20-23/g' \
    bench/alien_os/run_smp_net_bench.aln > "$WORK/run_smp_net_c20.aln"
taskset -c 20-23 build/alien-run --lib-dir lib "$WORK/run_smp_net_c20.aln" "$WORK" 31 2000 \
  bench/alien_os/smp_net_results.json "$WORK/bench-os-smp-net-raw.svg"
```

### 8.1 Network: AlienOS vs C -O3 guest

- **Poll mode (no VM exits in steady state):** AlienOS matches the bare-metal C `-O3` twin at parity across every paired metric (paired `0.995x-1.000x`, Alien-S wins 15-17 of 31 rounds):
  - UDP echo, 64 B: **10.70 us** vs C 10.67 us (paired **0.995x**, Alien-S wins 17/31).
  - RPC add: **11.54 us** vs C 11.55 us (paired **1.000x**, 15/31).
  - HTTP/1.0 GET: **11.66 us** vs C 11.61 us (paired **0.996x**, Alien-S wins 17/31).
  - UDP echo, 1472 B: **14.80 us** vs C 14.80 us (paired **0.998x**, Alien-S wins 17/31).
  - Throughput, 64 B (32 in flight): **366.3 kpps** vs C 360.4 kpps (paired **1.000x**, 15/31 wins; unpaired medians sit within normal round-to-round spread).
- **Doorbell mode (`notify`):** parity (`1.000x-1.011x`), with AlienOS slightly ahead on throughput (`213.7` vs `213.0` kpps, 19/31 wins). Each transmission adds one nested `KVM_EXIT_MMIO` (~12 us per round trip).
- **Guest cycle share:** 1,458 Alien-S vs 1,446 C cycles per frame (`1.007x`, measured around `net_poll` calls returning frames).

<details>
<summary>Full network matrix: AlienOS vs C -O3 (poll & doorbell modes)</summary>

| Workload (median RTT, us) | AlienOS poll | C -O3 poll | Alien-S/C (wins) | AlienOS doorbell | C -O3 doorbell | Alien-S/C (wins) |
|---|---:|---:|---:|---:|---:|---:|
| UDP echo, 64 B | 10.70 | 10.67 | 0.995 (17/31) | 22.83 | 22.85 | 1.000 (14/31) |
| RPC add | 11.54 | 11.55 | 1.000 (15/31) | 23.27 | 23.18 | 1.003 (13/31) |
| HTTP/1.0 GET | 11.66 | 11.61 | 0.996 (17/31) | 23.30 | 23.33 | 1.002 (13/31) |
| UDP echo, 1472 B | 14.80 | 14.80 | 0.998 (17/31) | 26.81 | 26.62 | 1.011 (9/31) |
| Throughput, 64 B, 32 in flight (kpps, higher is better) | 366.3 | 360.4 | 1.000 (15/31) | 213.7 | 213.0 | 1.010 (19/31) |

</details>

### 8.2 Network: AlienOS vs Linux on the same CPUs

- **64 B UDP echo:** AlienOS poll (**10.70 us**) is **1.78x faster** than Linux UDP loopback (19.07 us) and **1.47x faster** than a blocking Linux Unix socketpair server (15.70 us).
- **RPC add & HTTP/1.0 GET:** AlienOS poll (**11.54 us** / **11.66 us**) beats Linux UDP loopback (19.03 us / 19.23 us, **1.65x faster**) and blocking Unix socketpair (15.79 us / 15.87 us).
- **1472 B UDP echo:** AlienOS poll (**14.80 us**) beats Linux UDP loopback (19.45 us, **1.31x faster**) and blocking Unix socketpair (16.36 us).
- **64 B throughput (32 in flight):** AlienOS poll (**366.3 kpps**) is **1.88x faster** than Linux UDP loopback (195.3 kpps). With a busy-spinning server, Linux Unix sockets (8.92 us / 465.6 kpps) set the floor that this VMM's Unix-socketpair wire builds on: the AlienOS path adds one guest hop through the device thread (~1.8 us at 64 B).

<details>
<summary>Full AlienOS vs Linux baseline table</summary>

| Workload (median RTT, us) | AlienOS poll | Linux UDP loopback | Linux Unix socketpair | Linux Unix, spinning server |
|---|---:|---:|---:|---:|
| UDP echo, 64 B | **10.70** | 19.07 | 15.70 | 8.92 |
| RPC add | **11.54** | 19.03 | 15.79 | 9.29 |
| HTTP/1.0 GET | **11.66** | 19.23 | 15.87 | 9.49 |
| UDP echo, 1472 B | **14.80** | 19.45 | 16.36 | 9.93 |
| Throughput, 64 B (kpps) | 366.3 | 195.3 | 464.5 | 465.6 |

</details>

### 8.3 Leaf code generation: direct calls, no VM exits

`leaf_bench` calls the Alien-S blob (mapped executable on the host) and the C `-O3` twin over identical frames with a simulated in-order device, reporting trimmed-mean cycles per frame. Every reply frame, the final net header and counters, and the `sched_tick` results and final scheduler table must match between the two implementations.

- **7-workload geomean Alien-S / C `-O3` = `0.996x`** (`0.9963x` after W7-6c leaf codegen and symmetric W8-2b hot-path optimizations): Alien-S beats C on 3/7 workloads (`0.900x-0.934x`, winning 31/31 rounds on `sched_tick`, `udp_echo_1472`, and `http_get`) and trails narrowly on 4/7 small-frame workloads (`1.030x-1.100x` on `udp_echo_64`, `rpc_add`, `arp`, and `udp_echo_64_x32`):
  - `sched_tick` (7 runnable domains): **65.0** vs C 72.0 cyc = **`0.900x`** (**31/31** wins).
  - UDP echo, 1472 B: **527.5** vs C 577.7 cyc = **`0.915x`** (**31/31** wins).
  - HTTP/1.0 GET: **175.3** vs C 187.9 cyc = **`0.934x`** (**31/31** wins).
  - UDP echo, 64 B: **160.5** vs C 155.0 cyc = `1.030x` (-23.6% vs prior 210.0 cyc baseline).
  - RPC add: **160.1** vs C 151.6 cyc = `1.054x` (-22.6% vs prior 207.0 cyc baseline).
  - ARP reply: **118.6** vs C 112.1 cyc = `1.061x` (-18.2% vs prior 145.0 cyc baseline).
  - UDP echo, 64 B, 32 frames/poll: **61.3** vs C 55.7 cyc/frame = `1.100x` (-42.4% vs prior 106.3 cyc baseline).

<details>
<summary>Full 7-workload direct-call leaf table</summary>

| Leaf path (cycles per frame) | Alien-S | C -O3 | Alien-S/C (Alien-S wins) |
|---|---:|---:|---:|
| `sched_tick` (7 runnable domains) | **65.0** | 72.0 | 0.900 (31/31) |
| UDP echo, 1472 B | **527.5** | 577.7 | 0.915 (31/31) |
| HTTP/1.0 GET | **175.3** | 187.9 | 0.934 (31/31) |
| UDP echo, 64 B | 160.5 | 155.0 | 1.030 (1/31) |
| RPC add | 160.1 | 151.6 | 1.054 (1/31) |
| ARP reply | 118.6 | 112.1 | 1.061 (1/31) |
| UDP echo, 64 B, 32 frames per poll | 61.3 | 55.7 | 1.100 (0/31) |

</details>

Key optimizations (applied symmetrically to both Alien-S and C `-O3` at source level, plus W7-6c x86-64 leaf codegen):

- Each per-frame leaf checks its buffer windows once against constants, so the S expander elides every header access check that follows.
- The checksum loop takes 16 bytes per step, the common 20-byte IPv4 header checksum runs inline, and IPv4/UDP reply header checksums are accumulated in registers to eliminate store-to-load forwarding stalls.
- `net_poll` reads both RX and TX used indices before a single acquire fence (eliminating per-frame `lfence` stalls inside the batch loop).
- `tail-leaf` and `splice-into!` splice the per-frame leaves into `net_poll` (the S inliner leaves large leaves out of line, while GCC inlines the C twin's static functions), and reply headers are built in the receive leaf.
- W7-6c leaf codegen adds shared base-pointer displacement emission, static narrow-store range proofs, literal MMIO alignment propagation, direct spill-load ALU folding, and unused callee-saved trimming. The residual small-frame gap (`1.03x-1.10x` on 64 B / ARP / RPC) is register pressure across the spliced mega-leaf (`net_poll` saves callee-saved registers where GCC keeps values in scratch registers).

### 8.4 SMP scheduling and shootdown

- **Preemptive scheduling work (higher is better):**
  - 1 vCPU: **370.9 M/s** vs C 373.5 M/s (`0.986x`, 13/31).
  - 2 vCPU: **782.7 M/s** vs C 790.7 M/s (`1.000x`, 15/31).
  - 4 vCPU: **1,620.1 M/s** vs C 1,612.4 M/s (**`1.002x`**, Alien-S wins **16/31**).
- **Scaling:** Work grows **2.11x** from 1 to 2 vCPUs and **4.37x** from 1 to 4. The vCPU-0 spinner takes one seventh of the only CPU in the 1-vCPU run and a smaller share with more vCPUs; it is preempted every quantum (29, 36 and 50 times in 200 ms).
- **Tick cost (1 vCPU):** 10,168 Alien-S vs 10,036 C cycles (`1.013x`), dominated by the nested exit of the xAPIC EOI write; `sched_tick` itself is **65.0 cycles** (10% faster than C's 72.0 cycles).
- **TLB shootdown (lower is better):**
  - 2 vCPU (1 target): **24.85 us** vs C 24.89 us (`1.000x`, 15/31).
  - 4 vCPU (3 targets): **28.37 us** vs C 28.13 us (`1.004x`, 11/31). The all-excluding-self ICR shorthand makes three targets only 14% dearer than one.

<details>
<summary>Full SMP scheduling and shootdown matrix</summary>

| Metric | Alien-S | C -O3 | Alien-S/C (Alien-S wins) |
|---|---:|---:|---:|
| Domain work, 1 vCPU (M increments/s) | 370.9 | 373.5 | 0.986 (13/31) |
| Domain work, 2 vCPU (M increments/s) | 782.7 | 790.7 | 1.000 (15/31) |
| Domain work, 4 vCPU (M increments/s) | **1,620.1** | 1,612.4 | 1.002 (16/31) |
| Timer tick, 1 vCPU (cycles, glue + leaf + EOI) | 10,168 | 10,036 | 1.013 (8/31) |
| TLB shootdown, 2 vCPU, 1 target (us) | **24.85** | 24.89 | 1.000 (15/31) |
| TLB shootdown, 4 vCPU, 3 targets (us) | 28.37 | 28.13 | 1.004 (11/31) |

</details>

## 9. Limits

- The guest is a measurement and verification kernel, not a general OS. It has no interrupt-driven receive (the driver polls with `VIRTQ_AVAIL_F_NO_INTERRUPT`), no IOAPIC routing, a single 64-entry queue pair, no TCP and no IP fragmentation or reassembly. The HTTP/1.0 service runs over UDP datagrams, and the network service loop runs on the BSP in Ring 0 while the APs idle.
- The VMM trusts its guest image and is meant for test and benchmark use. It validates every virtio ring and buffer address, but other guest state (for example COM1 output volume) is not rate limited.
- Nested KVM hides some hardware behavior. The shootdown test checks the positive path: every remote probe faults on its next access after the acknowledgement. A negative control without `INVLPG` is not reported, because nested SVM flushes the L2 TLB on the transitions that deliver the IPI.
- `alien-ir-verify` passes 42 of the 45 x86-64 leaves; the 3 rejections (`vnet_init`, `sched_fault`, `tlb_wait`) are the modeling gap described in section 7.
- The shootdown's `cap_check` is the shared S1 leaf, which compares epochs but not the object's live state (`obj_revoke_all` clears that state only at epoch saturation). The C twin mirrors it exactly. The network path's `svc_cap_ok` checks both.
