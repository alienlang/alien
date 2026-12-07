# AlienOS SMP + VirtIO-Net guest (x86-64, `/dev/kvm`)

A bootable multi-vCPU AlienOS kernel and its rootless VMM: INIT-SIPI-SIPI bring-up of 1 to 4 vCPUs, a preemptive LAPIC-timer scheduler, cross-vCPU TLB shootdown on capability revocation, and a virtio-mmio v2 network device served by a Typed Alien-S driver and Ethernet/ARP/IPv4/UDP stack (echo, HTTP-shaped request lines over UDP, and a framed RPC). The driver is paired with the bundled VMM, which confines DMA to the network region and publishes one used entry per completed descriptor. The Unix datagram wire carries logical Ethernet frames without physical-layer padding or FCS. The full guide, verification and benchmark results are in [`docs/ALIEN-OS-SMP-NET.md`](../../../docs/ALIEN-OS-SMP-NET.md).

| File | Role |
|---|---|
| [`net_emit.aln`](net_emit.aln) | Typed Alien-S S1/S2 leaves (virtio-net driver, network stack and services, scheduler core, LAPIC/IPI/TLB shootdown) and their emitter: leaf blob, assembler wrapper, x86-64 and AArch64 MIR dumps for `alien-ir-verify` |
| [`net_c.c`](net_c.c) | Bare-metal C (`-O3`) twin of every exported leaf, with the same checks (a failed check traps with `ud2`), including the hardened S1 rules: retired objects never resurrect, epochs saturate to `-1` instead of wrapping, and non-positive epochs or missing rights never authorize. Cursor and counter arithmetic is unsigned, so it wraps exactly like Alien-S instead of being signed-overflow undefined behavior |
| [`leaf_security_test.c`](leaf_security_test.c) | Negative security parity probe: drives the Alien-S blob and the C twin with the same hostile S1 epochs and forged capabilities, short and negative slices, corrupted rings and cursors, 22 must-trap inputs and a seeded differential fuzz (200,000 capability operations, 50,000 mutated frames); both must give the expected results and byte-identical memory |
| [`smp_entry.S`](smp_entry.S) | Xen PVH entry (clearing `EFER.SCE`), real-mode AP trampoline at `0x8000`, SWAPGS-aware trap stubs, IST3 lock-free fatal NMI halt (`isr_2`), and the Ring-3 domain code |
| [`smp_kernel.c`](smp_kernel.c) | Freestanding platform glue: per-CPU GDT/TSS/IST1-IST3 stacks and `GS_BASE`, AP bring-up, domain address spaces, `final_revoked=1` shootdown verification, live `prot` checks, serial shell |
| [`kernel.ld`](kernel.ld) | Identity-linked image: trampoline segment, kernel below 4 MiB, leaf blob at the emitter's checked VMA |
| [`smp_net.h`](smp_net.h) | Layouts shared by the guest, the C twin and the VMM |
| [`kvm_smp_net.c`](kvm_smp_net.c), [`vmm_vnet.h`](vmm_vnet.h), [`vmm_wire.h`](vmm_wire.h), [`wire_frames.h`](wire_frames.h), [`vnet_unit_test.c`](vnet_unit_test.c) | VMM: in-kernel irqchip, one thread per vCPU, validated KVM IO/MMIO and ELF64 PVH-note loading, COM1, the virtio-net device confined to `[G_NET, G_NET + NET_LEN)` on a Unix `socketpair`, its host unit test (`vnet_unit_test.c`), and the 405-check scripted wire client |
| [`net_linux.c`](net_linux.c) | Linux UDP loopback and Unix socket baselines with the same services |
| [`leaf_bench.c`](leaf_bench.c) | Direct-call cost of the Alien-S blob against the C twin over a simulated in-order device (7/7 wins at 0.933x geomean in the committed capture; 7/7 wins at 0.934x geomean in a 31-round local verification run on AMD EPYC Genoa after protocol-hardening updates; 7/7 wins at 0.936x geomean against the hardened C twin, median of three uncommitted local 31-round runs pinned to CPU 24). Standalone sweeps pass the optional zero-based `ROUND` to rotate workloads and alternate the timed arm order. |
| [`build_smp_net.aln`](build_smp_net.aln) | Builds both guest images, the VMM, the baselines and the MIR dumps (45/45 x86-64 and 45/45 AArch64 `--strict-unpriv`) |

```sh
# 39/39 checks (45/45 x86-64 & AArch64 MIR --strict-unpriv, leaf security parity, VirtIO/ELF/NMI/shootdown/wire suites)
PATH=$PWD/build:$PATH build/alien-run --lib-dir lib tests/run_os_smp_net_test.aln
WORK=$(mktemp -d) && build/alien-run --lib-dir lib examples/alien_os/smp_net_x64/build_smp_net.aln "$WORK"
"$WORK/kvm_smp_net" --kernel "$WORK/smpnet-aos.elf" --cpus 4 --script-text $'smp\nsched 300 6 1000\nshoot 32\nhalt\n'
```
