# AlienOS Unified AArch64 (`examples/alien_os/unified_a64/`)

Dual-tier AArch64 bring-up for AlienOS Capstone (`CAPSTONE-A64-V1`), implementing [`docs/ALIEN-OS-UNIFIED-A64-DESIGN.md`](../../../docs/ALIEN-OS-UNIFIED-A64-DESIGN.md).

## Layout

- **Tier 1 (Native `EM_AARCH64` Leaf Execution & Provenance)**:
  - `a64_platform_leaves.aln`: Class (c) pure Typed Alien-S AArch64 platform leaves (`elf_hdr_check_a64`, `a64_pte_encode`, `a64_pte_tombstone`, `a64_pte_classify`).
  - `a64_leaf_emitter.aln`: Stage-0 emitter compiling all 65 Tier-1 leaves (60 Class (a) Capstone leaves, 1 Class (b) legacy `elf_hdr_check`, 4 Class (c) AArch64 platform leaves) to both `EM_X86_64` and `EM_AARCH64` plus the 64-leaf Tier-2 freestanding EL1 object (`a64_tier2_leaves.S`, strictly excluding Class (b) `elf_hdr_check`), dumping `--strict-unpriv` MIR, and verifying per-symbol byte-for-byte AArch64 provenance.
  - `build_a64_leaves.aln`: CLI driver (`--emit-vectors`, `--check`, `--build`).
  - `leaf_vectors.bin`: SHA-256-pinned binary vector manifest covering all 30 public leaf entrypoints.
- **Tier 2 (Freestanding EL1/EL0 AArch64 Microkernel)**:
  - `unified_a64.h`: Shared ABI, `TTBR1_EL1`/`TCR_EL1`/`MAIR_EL1`, `AOSFLR1` dual-mirror layout, `AOSH1-A64` VirtIO-MMIO slots (`INTID 48/49/50`), linked Tier-2 Alien-S leaf declarations, and `0..26` syscall constants.
  - `entry_a64.S` & `user_a64_start.S`: `FEAT_PAN` bootstrap check, immediate `PSTATE.PAN = 1` + `SCTLR_EL1.SPAN = 0`, static `TTBR1_EL1` strict W^X page tables (`.text` RX, `.rodata` RO/NX, `.data`/`.bss` RW/NX, MMIO Device-nGnRnE UXN/PXN, NC DMA) + temporary identity `TTBR0_EL1` trampoline, `SCTLR_EL1.M | C | I | WXN` activation with immediate identity teardown to `g_idle_ttbr0_pg`, clean EL1 `SP` reset in `a64_enter_el0` (`AOS_HW_FP = 0`) and `a64_idle_el1_trampoline`, split `SVC #0` vs IRQ return paths, PAN-safe user-copy in `[0x00400000, 0x00600000)`, and EL0 startup.
  - `mmu_a64.c`, `gicv3_a64.c`, `virtio_mmio_a64.c`, `kernel_a64.c`, `linker_a64.ld`, `host_test_a64_kernel.c`: Break-Before-Make page mapping & moved-page tombstoning via `a64_pte_encode`/`a64_pte_tombstone`/`a64_pte_classify`, 8-bit pinned ASID, `cut1_end_locked`, real Cut-2 slot reclamation (`a64_domain_reap_cut2`), monotonic `g_next_dom_gen`, GICv3, EL1-mediated VirtIO-MMIO v2 with `VIRTIO_F_VERSION_1` + `VIRTIO_BLK_F_FLUSH` negotiation, `used->ring[].id` validation, dedicated kernel-only Stage-1 (`A64_DMA_STAGE1_PA`) and floor (`A64_DMA_FLOOR_PA`) apertures, pre-handoff device reset, and permanent `VIRTIO_QUARANTINED` on timeout (plus permanent `g_stage1_dma_quarantined` on probe timeout, ring-ID mismatch, or reset failure); fail-closed `a64_boot_or_halt` refusing Stage-1 with 0 domains on topology/INTID mismatch; full `CAPSTONE-A64-V1` Stage-1 verification supporting both Slot A and Slot B via `cap_aosc_check`, alignment-safe LE readers, `init(2)`-seeded capability enforcement on `SYS_FLOOR_OP` and `SYS_DOMAIN_SPAWN_CERT`, duplicate `dom_id` rejection (`-EEXIST`), zero FP/SIMD/FPCR/FPSR across all EL1 objects and linked zero-stub `unified_a64_full.elf`, and an executed `-DA64_HOST_TEST` host unit harness (live `qemu-system-aarch64` EL1 boot is gated behind `--require-a64-qemu` and reported `[SKIP]` when `qemu-system-aarch64` is absent).
  - `a64_hal_leaves.aln` & `a64_hal_emitter.aln`: 13 MIR-verified Typed Alien-S `EM_AARCH64` HW-HAL leaves (8 `--strict-unpriv` GICv3/VirtIO-MMIO register and policy leaves + 5 privileged D4a `ICC_*`/`MPIDR_EL1`/barrier CPU-interface leaves) linked into `a64_hal_leaves.o` and the full Tier-2 EL1 kernel via `linker_a64.ld`; `gicv3_a64.c` delegates all GICv3 MMIO, sysreg, barrier, and INTID ownership operations to these leaves, while `virtio_mmio_a64.c` delegates slot probing, role classification, device reset, and `SYS_BLK_IO` admission to these leaves and uses C11 atomic MMIO/fence ops for VirtIO-MMIO v2 split-virtqueue transport (both with zero `asm`/`__asm__`/`volatile` tokens).
- **Disk Packer & Policy Signing (`tools/os_capstone_pack.aln`)**:
  - `--arch aarch64`: enforces `EM_AARCH64` (`e_machine = 183`) on every input ELF (rejecting pure x86-64 and mixed x86-64/AArch64 bundles with zero signed output), requires the strict `CAPSTONE-A64-V1` service shape (`--blk`, `--files`, `--nic`, rejecting `--display`/`--alienpic`/`--alienai`/`--probe`/`multi_caller`), and signs `AOSH1-A64` (VirtIO-MMIO `0x0a000000`/`0x0a000200` slots; slot 2 `0x0a000400` / `INTID 50` kernel-only `floor_blk`), `AOSN1-A64` (direct connected-UDP export for `files`), and `AOSI1-A64`.
  - `--verify-disk DISK.img --arch aarch64|x86_64`: verifies dual AOSC mirror equality + SVN/slot consistency, AOSSLOT1 framing, SIG-HYBRID-1 threshold signature, all six arch-pinned AOSU1 policy digests, kernel/init/bundle AOSB1 CIDs, ELF `e_machine`, contiguous bundle layout with zero trailing bytes, and Region 3 AlienFS mount.

## Verification

- `./build/alien-run --lib-dir lib examples/alien_os/unified_a64/build_a64_leaves.aln --check`
- `./build/alien-run --lib-dir lib tools/os_capstone_pack.aln --self-test`
- `./build/alien-run --lib-dir lib tools/os_capstone_pack.aln --arch aarch64 --emit-policy-header /tmp/capstone_a64_policy.h`
- `make test-os-unified-a64`
- `./build/alien-run --lib-dir lib tests/run_os_hal_capstone_a64_test.aln`
