# AlienOS SMP + VirtIO-Net guest (x86-64, `/dev/kvm`)

A bootable multi-vCPU AlienOS kernel and its rootless VMM: INIT-SIPI-SIPI bring-up of 1 to 4 vCPUs, a preemptive LAPIC-timer scheduler, cross-vCPU TLB shootdown on capability revocation, and a virtio-mmio v2 network device served by a Typed Alien-S driver and Ethernet/ARP/IPv4/UDP stack (echo, HTTP-shaped request lines over UDP, and a framed RPC). The driver is paired with the bundled VMM, which confines DMA to the network region and publishes one used entry per completed descriptor. The Unix datagram wire carries logical Ethernet frames without physical-layer padding or FCS. The full guide, verification and benchmark results are in [`docs/ALIEN-OS-SMP-NET.md`](../../../docs/ALIEN-OS-SMP-NET.md).

| File | Role |
|---|---|
| [`net_emit.aln`](net_emit.aln) | Typed Alien-S S1/S2 leaves (virtio-net driver, network stack and services, scheduler core, LAPIC/IPI/TLB shootdown) and their emitter: leaf blob, assembler wrapper, x86-64 and AArch64 MIR dumps for `alien-ir-verify` |
| [`net_c.c`](net_c.c) | Bare-metal C (`-O3`) twin of every exported leaf, with the same checks (a failed check traps with `ud2`) |
| [`smp_entry.S`](smp_entry.S) | Xen PVH entry, real-mode AP trampoline at `0x8000`, SWAPGS-aware trap stubs and the Ring-3 domain code |
| [`smp_kernel.c`](smp_kernel.c) | Freestanding platform glue: per-CPU GDT/TSS/IST stacks and `GS_BASE`, AP bring-up, domain address spaces, serial shell |
| [`kernel.ld`](kernel.ld) | Identity-linked image: trampoline segment, kernel below 4 MiB, leaf blob at the emitter's checked VMA |
| [`smp_net.h`](smp_net.h) | Layouts shared by the guest, the C twin and the VMM |
| [`kvm_smp_net.c`](kvm_smp_net.c), [`vmm_vnet.h`](vmm_vnet.h), [`vmm_wire.h`](vmm_wire.h), [`wire_frames.h`](wire_frames.h) | VMM: in-kernel irqchip, one thread per vCPU, COM1, the virtio-net device on a Unix `socketpair`, and the scripted wire test/benchmark client |
| [`net_linux.c`](net_linux.c) | Linux UDP loopback and Unix socket baselines with the same services |
| [`leaf_bench.c`](leaf_bench.c) | Direct-call cost of the Alien-S blob against the C twin over a simulated in-order device. Standalone sweeps pass the optional zero-based `ROUND` to rotate workloads and alternate the timed arm order. |
| [`build_smp_net.aln`](build_smp_net.aln) | Builds both guest images, the VMM, the baselines and the MIR dumps |

```sh
PATH=$PWD/build:$PATH build/alien-run --lib-dir lib tests/run_os_smp_net_test.aln
WORK=$(mktemp -d) && build/alien-run --lib-dir lib examples/alien_os/smp_net_x64/build_smp_net.aln "$WORK"
"$WORK/kvm_smp_net" --kernel "$WORK/smpnet-aos.elf" --cpus 4 --script-text $'smp\nsched 300 6 1000\nshoot 32\nhalt\n'
```
