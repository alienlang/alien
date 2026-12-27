# AlienOS Unified x86-64 Kernel (`unified_x64`)

One bootable microkernel that combines the Ring-3 ELF64 domains of [`boot_x64/`](../boot_x64/README.md) with the 1-4 vCPU preemptive SMP of [`smp_net_x64/`](../smp_net_x64/README.md), adds per-domain FPU/SIMD state, dynamic ELF spawning from VirtIO-Blk, IRQ-driven VirtIO-Blk and VirtIO-Net, and exposes one stable 28-call Layer-0 syscall ABI ([`kabi_spec.aln`](kabi_spec.aln)). It runs under its own rootless `/dev/kvm` VMM ([`kvm_unified_main.aln`](vmm/kvm_unified_main.aln)) and is verified end to end by [`tests/os/run_os_unified_test.aln`](../../../tests/os/run_os_unified_test.aln).

## Architecture

- **Boot and SMP**: Xen PVH entry, real-mode AP trampoline and INIT-SIPI-SIPI bring-up of 1, 2 or 4 vCPUs. Every CPU gets its own GDT, TSS (RSP0 plus IST1 #DF, IST2 NMI, IST3 #MC, IST4 #DB, IST5 #PF) and `GS_BASE`.
- **Protection**: the kernel image (0-6 MiB) is mapped with 4 KiB W^X pages, page 0 is unmapped and all other RAM and MMIO is NX. SMEP, SMAP and PCID are on when the CPU has them. `SYSCALL` uses `SWAPGS` and a per-CPU stack. `SYSRETQ` is taken only for a validated user RIP/RSP with a canonical RCX re-check in assembly; any other return uses `IRETQ`, and a domain with an invalid return state is killed.
- **FPU/SIMD**: SSE/AVX are enabled (`CR0.MP`, `EM = TS = 0`, `CR4.OSFXSR|OSXMMEXCPT|OSXSAVE`, `XCR0 = x87|SSE|AVX`). Each domain owns a 64-byte aligned XSAVE area (FXSAVE fallback). Typed Alien-S leaves in [`fpu_state_xsave.als`](fpu_state_xsave.als) and [`fpu_state_fxsave.als`](fpu_state_fxsave.als) save and restore the area under the scheduler lock on every timer preemption, yield, block, exit and fault switch. The boot CPU caches the CPU profile once, after it sets `XCR0`, so a switch runs no `CPUID` and no `XGETBV`; the fallback stays in its own module because the probe traps on a CPU without XSAVE. A spawned domain starts from a scrubbed area, so no XMM/YMM/x87 data crosses domains.
- **Domains**: each domain has a fresh CR3 (own PML4/PDPT/PD/PT from the frame pool, kernel half supervisor-only). Its static `ET_EXEC` ELF must fit `[U_LO, U_ELF_HI)` with W^X, page-disjoint `PT_LOAD`s and an entry in an executable segment. `.bss` and the 16 KiB stack are zeroed. Children inherit attenuated capabilities and never get `GRANT`.
- **Scheduler**: preemptive LAPIC-timer round robin over 16 domains with per-domain CPU affinity. Blocking calls (`ipc_wait`, `irq_wait`) park the domain and restart the `SYSCALL` on wake-up, so the kernel never sleeps on a kernel stack.
- **Devices**: virtio-mmio v2 block (`0xd0001000`, GSI 16) and net (`0xd0000000`, GSI 17). The in-kernel IOAPIC delivers edge-triggered interrupts. Kernel ELF reads sleep in `HLT` until the completion IRQ. A Ring-3 driver domain registers an IRQ capability, blocks in `SYS_IRQ_WAIT`, and acknowledges with `SYS_IRQ_ACK` (the pin stays masked in between). IRQ ownership and in-flight block/net requests are released when domains are reaped at the end of a shell `run` batch, so a sibling that registers the same IRQ line after its owner ended inside that batch gets `AOS_EBUSY`.

### Verified Typed Alien-S Layer-0 leaves

[`kernel_emit.aln`](kernel_emit.aln) emits 52 leaves into one blob at 4 MiB. Every leaf passes `build/alien-ir-verify --strict-unpriv` as x86-64 and as AArch64 MIR:

- Shared S1 leaves ([`tests/alien_s_os_selftest.aln`](../../../tests/alien_s_os_selftest.aln)): frame bitmap allocator, ObjectTable and CapTable with 64-bit monotonic epochs, PTE codec and the bounded IPC ring.
- Shared [`smp_net_x64/net_emit.aln`](../smp_net_x64/net_emit.aln) leaves: the round-robin scheduler core, LAPIC timer/EOI/IPI and the TLB shootdown protocol.
- New leaves: W^X user page tables with moved-page tombstones (`upt_*`), ELF64 header and segment policy (`elf_*`), the cross-domain attenuated grant (`cap_grant`), IPC receive (`ipc_take`), blocking-state transitions (`sched_wake`, `sched_set`), virtqueues (`vq_*`), virtio-mmio v2 bring-up and interrupts (`vdev_*`), block and net requests (`blk_*`, `net_*`) and IOAPIC routing (`ioapic_*`).

The Ring-0 kernel emitters ([`x64_kern_emit.aln`](x64_kern_emit.aln), [`x64_kdom_emit.aln`](x64_kdom_emit.aln), [`x64_kdev_emit.aln`](x64_kdev_emit.aln), [`x64_el0_emit.aln`](x64_el0_emit.aln)) and the C policy-table and AlienFS lock glue ([`kcapstone.c`](kcapstone.c)) emit zero SIMD/x87 (`-mgeneral-regs-only -mno-sse`), so only domains ever own vector state.

## Layer-0 syscall ABI

`SYSCALL` with `RAX` = number and arguments in `RDI RSI RDX R10 R8 R9`. Capability arguments are CapTable slots (`CAP_*` in [`kabi_spec.aln`](kabi_spec.aln)).

- **0-2:**
  - **Call:** `mem_alloc_pages`, `mem_unmap`, `dma_alloc_pinned`
  - **Arguments:** `(va, n)`, `(va, n)`, `(dma_cap, va)`
- **3-5:**
  - **Call:** `cap_derive`, `cap_revoke`, `cap_inspect`
  - **Arguments:** `(src, dst, mask)`, `(slot)`, `(slot)`
- **6-8:**
  - **Call:** `ipc_send_move`, `ipc_recv`, `ipc_wait`
  - **Arguments:** `(dst_cap, msg, page_va)`, `(self_cap)`
- **9-10:**
  - **Call:** `domain_spawn`, `domain_kill`
  - **Arguments:** `(spawn_cap, image, mask)`, `(dom_cap)`
- **11-12:**
  - **Call:** `irq_register`, `irq_ack`
  - **Arguments:** `(irq_cap)`
- **13-14:**
  - **Call:** `clock_ns`, `yield`
  - **Arguments:** `()`
- **15-16:**
  - **Call:** `console_write`, `exit`
  - **Arguments:** `(cap, va, len)`, `(code)`
- **17:**
  - **Call:** `irq_wait`
  - **Arguments:** `(irq_cap)`
- **18:**
  - **Call:** `domain_spawn_elf`
  - **Arguments:** `(spawn_cap, sector, len, mask)`
- **19:**
  - **Call:** `blk_io`
  - **Arguments:** `(dev_cap, op, arg, va)`

Errors are negative (`AOS_EPERM`, `AOS_EAGAIN`, `AOS_ENOEXEC`, `AOS_ERR_MOVED`, ...). A moved IPC page leaves a tombstone: a second send returns `ERR_MOVED` and a sender access faults and is reported as `moved=1`. `mem_unmap` of a `U_MOVE` slot whose message is still queued returns `AOS_EBUSY`, and a send that finds no free slot returns `AOS_ENOMEM` or `AOS_EBUSY` without touching the sender's page.

## Files

- [`kabi_spec.aln`](kabi_spec.aln), [`kabi_kernel.aln`](kabi_kernel.aln), [`kabi_files.aln`](kabi_files.aln), [`kabi_render.aln`](kabi_render.aln): the single source of the syscall ABI, guest layout, IPC structs and Ring-0/Files state layouts. The build renders them into WORKDIR as the C views (`unified_abi.h`, `kernel_abi.h`, `files_abi.h`, `policy_abi.h`) that the remaining C effect loops compile against, with one `_Static_assert` per struct covering its size and every field offset. [`kabi_pins.aln`](kabi_pins.aln) holds an independent literal value for every one of those constants, so changing one in only one place fails the build. Prototypes of the standalone Typed Alien-S modules come from the compiler's own `--emit-header` output.
- [`x64_entry_emit.aln`](x64_entry_emit.aln), [`kernel.ld`](kernel.ld): Pure-Alien emitter of the irreducible hardware stubs: PVH entry, AP trampoline, trap and `SYSCALL` stubs, Ring-3 startup, the live-register FPU stress kernel, the embedded bench image and the Ring-3 keystore benchmark stub.
- [`x64_kern_emit.aln`](x64_kern_emit.aln): CPU, FPU, SMP, scheduler, and kernel `.bss` (`k_kernel.o`). [`x64_kdom_emit.aln`](x64_kdom_emit.aln): frames, address spaces, the ELF loader, capabilities, IPC, syscalls, and domain `.bss` (`k_kdomain.o`). [`x64_kdev_emit.aln`](x64_kdev_emit.aln): VirtIO devices, IRQs, and `kdev_kd`/lock state (`k_kdev.o`; ABI locks live in [`kabi_kernel.aln`](kabi_kernel.aln)). [`x64_el0_emit.aln`](x64_el0_emit.aln): Pure-Alien x86-64 ELF64 emitter for `k_kshell.o` (COM1 shell), `x64_uapp_rt.o`, the 7 Ring-3 Capstone services, and the 7 Ring-3 test ELFs (bench, FPU stress/probe, spawner, child, IRQ I/O, mover, rogue).
- [`user.ld`](user.ld): Ring-3 link layout paired with [`x64_el0_emit.aln`](x64_el0_emit.aln).
- [`kvm_unified_main.aln`](vmm/kvm_unified_main.aln), [`kvm_unified_cli.aln`](vmm/kvm_unified_cli.aln), [`kvm_unified_elf.aln`](vmm/kvm_unified_elf.aln), [`kvm_unified_host.aln`](vmm/kvm_unified_host.aln), [`kvm_unified_kvm.aln`](vmm/kvm_unified_kvm.aln), [`kvm_unified_wire.aln`](vmm/kvm_unified_wire.aln), [`kvm_unified_tpm.aln`](vmm/kvm_unified_tpm.aln), [`kvm_unified_tpm_ops.aln`](vmm/kvm_unified_tpm_ops.aln), [`kvm_unified_tpm_state.aln`](vmm/kvm_unified_tpm_state.aln), [`kvm_unified_vmm_leaves.aln`](vmm/kvm_unified_vmm_leaves.aln), [`kvm_unified_vmm2_leaves.aln`](vmm/kvm_unified_vmm2_leaves.aln), [`x64_kvm_emit.aln`](x64_kvm_emit.aln), [`kvm_uapi_locks.aln`](kvm_uapi_locks.aln): the Pure-Alien VMM (CLI parsing, POSIX/KVM VM/RAM/CPUID/PVH/BSP setup, pre-KVM ELF64/PVH loader validation, host-side VirtIO-Net L2-echo and Capstone static-MAC IPv4/UDP peer, all 26 CAPSTONE-VTPM-V1 commands, 89 dual-arch MIR-verified freestanding Typed Alien-S VMM leaves, and Pure-Alien host sync/atomic/signal/fstat/entry shims) with zero C code. The build renders the Linux/KVM UAPI locks of [`kvm_uapi_locks.aln`](kvm_uapi_locks.aln) into a probe and compiles it (`cc -std=c11 -Wall -Wextra -Werror -pthread -fsyntax-only`) before linking.
- [`capstone_afs_leaves.aln`](capstone_kernel/capstone_afs_leaves.aln): the pure wrapper decisions of the AlienFS store authority (live scans, reply routing, grant and policy words, user ranges and Space prechecks) as dual-arch MIR-verified Typed Alien-S leaves. `kcapstone_afs.inc` keeps the locks, atomics and external hooks, the test-only expiry hook lives in `capstone_ktest/capstone_afs_test_leaves.aln`, and [`test_capstone_afs_leaves.aln`](test_capstone_afs_leaves.aln) differentially tests them against the caller's original contract.
- [`test_kabi.aln`](test_kabi.aln): pins the emitted hardware stubs, kills ABI and host-UAPI lock mutants, and differentially tests the spawn capability mask, the grant-zone lookups and the FPU state leaves against the raw instructions they replaced.
- [`build_unified.aln`](build_unified.aln): pure-Alien build of everything plus `disk.img` (sector pattern, test ELFs and 14 malformed ELF variants) and its `disk.map`. [`linux_baseline.aln`](vmm/linux_baseline.aln) is the host syscall baseline, with its measured loops in [`linux_baseline.als`](vmm/linux_baseline.als).

## Kernel test scripts

The Capstone Wave-1, Wave-2 and AlienFS test modes of `unified_test.elf` are data, not kernel code:

- **Scripts:** `capstone_ktest/capstone_kt_{w1,w2,afs_*}.aln` read top to bottom as "do an action, state what must hold". Failure tags, pass banners and struct field names appear in place. Field offsets come from `kabi_*.aln`.
- **Compiler:** [`ktest_table_emit.aln`](ktest_table_emit.aln) documents the script language and compiles all scripts into one step table at build time. It rejects unknown fields, reused names, wrong operand counts, constants it cannot represent, sums of an address and an offset that leave the buffer, stores that name a read-only kernel buffer (any other store to one traps in the runner) and temporaries that would have to survive an action, and it checks the stack effect of every emitted instruction.
- **Runner:** [`capstone_kt_run_s.als`](capstone_ktest/capstone_kt_run_s.als), a MIR-verified Typed Alien-S leaf, embeds the table and resumes a script after each action. For Wave-1 and Wave-2, [`kcapstone_w1w2_leaves.aln`](capstone_ktest/kcapstone_w1w2_leaves.aln) then plans the action, packs its trap frames and performs its atomics, which [`test_kcapstone_w1w2_leaves.aln`](test_kcapstone_w1w2_leaves.aln) checks against the old C decisions and the ABI tables. The C files `capstone_ktest/kcapstone_*_tests.inc` keep the locks and kernel calls.

Release kernels contain neither the table nor the runner.

## Quickstart

```sh
export PATH="$PWD/build:$PATH"
build/alien-run --lib-dir lib tests/os/run_os_unified_test.aln          # build + 24 live checks
WORK=$(mktemp -d) && build/alien-run --lib-dir lib examples/alien_os/unified_x64/build_unified.aln "$WORK"
"$WORK/kvm_unified" --kernel "$WORK/unified.elf" --disk "$WORK/disk.img" --cpus 4 --net-echo \
  --script-text $'smp\nprot\nsched 300 6 1000\nshoot 32\nhalt\n'
```

`spawn-elf <sector> <len> <cap-mask> <aff-mask> <a0> <a1> <a2> [peer]` queues a domain from the disk (sectors and lengths are in `disk.map`), and `run <ms> [quantum_us]` runs every queued domain and reports its exit or fault.

## Measured results

The figures below come from one run of the test suite on an AMD EPYC (Genoa) host under nested KVM with no CPU pinning. They are illustrative, not a pinned benchmark.

- All 24 checks pass. FPU isolation is checked with 2 stress domains per vCPU on 1, 2 and 4 vCPUs. Each stress domain was preempted at least 5 times, and every checksum matches a value recomputed independently in the test. Without the XSAVE switch, the same test reports corrupted checksums and a fresh-domain probe sees 64 non-zero lanes.
- TLB shootdown (the kernel `shoot` command unmaps a shared probe page, revokes its capability and shoots down the other vCPUs; `SYS_CAP_REVOKE` itself only invalidates capability slots) takes about 30-34 us median per revocation (2-4 vCPUs) with at most one stale read after the acknowledgement.
- A Ring-3 `SYSCALL`+`SYSRETQ` round trip (`clock_ns`) takes about 128 cycles in the guest. A raw `getppid` on the host Linux kernel takes about 92 cycles. The comparison is guest under KVM against the host kernel, so it is not like-for-like.
