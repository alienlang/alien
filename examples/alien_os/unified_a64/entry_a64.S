/* examples/alien_os/unified_a64/entry_a64.S -- Freestanding EL1 bootstrap, FEAT_PAN check,
 * static TTBR1_EL1 + temporary identity TTBR0_EL1 MMU enable (SCTLR_EL1.M|C|I|WXN, SPAN=0),
 * split SVC #0 vs IRQ/Fault return paths, PAN-safe user-copy fixup, and clean EL0/idle entries. */
.section .text.boot, "ax", @progbits
.globl _start
.globl a64_vectors
.globl a64_copy_from_user_safe
.globl a64_enter_el0
.globl a64_idle_el1_trampoline
.globl a64_el1_psci_system_off
.globl a64_el1_wfe_halt

/* Select per-CPU 16 KiB EL1 stack: sp = __el1_stacks_base + ((tpidr_el1 & 3) + 1) * 16384.
 * Fails closed if cpu_id >= A64_MAX_CPUS (4). Uses only reg_base and reg_id. */
.macro LOAD_PERCPU_EL1_SP reg_base, reg_id
  mrs   \reg_id, tpidr_el1
  cmp   \reg_id, #4
  b.hs  .Lhalt_no_pan
  and   \reg_id, \reg_id, #3
  add   \reg_id, \reg_id, #1
  adrp  \reg_base, __el1_stacks_base
  add   \reg_base, \reg_base, :lo12:__el1_stacks_base
  add   \reg_base, \reg_base, \reg_id, lsl #14
  mov   sp, \reg_base
.endm

_start:
  /* Preserve x0 = dtb_pa in callee-saved x19 across early MMU bring-up */
  mov   x19, x0

  /* Fail closed if FEAT_PAN (ID_AA64MMFR1_EL1[23:20]) == 0 */
  mrs   x9, id_aa64mmfr1_el1
  ubfx  x9, x9, #20, #4
  cbz   x9, .Lhalt_no_pan

  /* Assert PSTATE.PAN = 1 immediately in EL1 and clear SCTLR_EL1.SPAN so PAN=1 on all EL1 entries */
  msr   pan, #1
  mrs   x9, sctlr_el1
  bic   x9, x9, #(1 << 23)
  msr   sctlr_el1, x9

  /* Trap all EL0 FP/SIMD (CPACR_EL1.FPEN = 0b00) and EL0 CNTVCT_EL0 (CNTKCTL_EL1.EL0VCTEN = 0) */
  msr   cpacr_el1, xzr
  mrs   x9, cntkctl_el1
  bic   x9, x9, #(1 << 1)
  msr   cntkctl_el1, x9
  isb

  /* Zero .bss (including .bss.boot_pt) at physical addresses using integer-only stores */
  adrp  x9, __bss_start
  add   x9, x9, :lo12:__bss_start
  adrp  x10, __bss_end
  add   x10, x10, :lo12:__bss_end
.Lbss_zero_loop:
  cmp   x9, x10
  b.hs  .Lbss_zero_done
  str   xzr, [x9], #8
  b     .Lbss_zero_loop
.Lbss_zero_done:

  /* Build static EL1 TTBR1_EL1 page tables (PA = VA - 0xffff000000000000):
   *   L0[0] -> L1
   *   L1[0] (0..1 GiB) -> L2_mmio: Device-nGnRnE UXN|PXN 2 MiB blocks for 0x08000000..0x0bffffff
   *   L1[1] (1..2 GiB) -> L2_ram:
   *     L2_ram[0..7]   -> L3[0..7] (4 KiB pages: .text RX, .rodata RO/NX, .data/.bss RW/NX)
   *     L2_ram[32..33] -> 2 MiB Normal-NC DMA blocks for 0x44000000..0x443fffff (UXN|PXN) */
  adrp  x9, g_boot_kern_l0
  add   x9, x9, :lo12:g_boot_kern_l0
  adrp  x10, g_boot_kern_l1
  add   x10, x10, :lo12:g_boot_kern_l1
  orr   x11, x10, #3
  str   x11, [x9, #0]

  adrp  x11, g_boot_kern_l2_mmio
  add   x11, x11, :lo12:g_boot_kern_l2_mmio
  orr   x12, x11, #3
  str   x12, [x10, #0]

  adrp  x11, g_boot_kern_l2_ram
  add   x11, x11, :lo12:g_boot_kern_l2_ram
  orr   x12, x11, #3
  str   x12, [x10, #8]

  /* Populate L2_mmio[64..95] (0x08000000..0x0bffffff): Device-nGnRnE, EL1 RW, AF, UXN|PXN, Block */
  adrp  x9, g_boot_kern_l2_mmio
  add   x9, x9, :lo12:g_boot_kern_l2_mmio
  mov   x10, #64
  movz  x11, #0x0800, lsl #16
  movz  x14, #0x0020, lsl #16
  movz  x13, #0x0405
  movk  x13, #0x0060, lsl #48
.Lmmio_l2_loop:
  cmp   x10, #96
  b.hs  .Lmmio_l2_done
  orr   x12, x11, x13
  str   x12, [x9, x10, lsl #3]
  add   x11, x11, x14
  add   x10, x10, #1
  b     .Lmmio_l2_loop
.Lmmio_l2_done:

  /* Link L2_ram[0..7] -> L3[0..7] (16 MiB kernel 4 KiB page window at 0x40000000..0x40ffffff) */
  adrp  x9, g_boot_kern_l2_ram
  add   x9, x9, :lo12:g_boot_kern_l2_ram
  adrp  x15, g_boot_kern_l3
  add   x15, x15, :lo12:g_boot_kern_l3
  mov   x10, #0
  mov   x11, x15
.Ll2_ram_link_loop:
  cmp   x10, #8
  b.hs  .Ll2_ram_link_done
  orr   x12, x11, #3
  str   x12, [x9, x10, lsl #3]
  add   x11, x11, #4096
  add   x10, x10, #1
  b     .Ll2_ram_link_loop
.Ll2_ram_link_done:

  /* Map single 4 KiB page A64_BOOT_INFO_GPA (0x43fff000 = L2_ram[31] -> L3[511]) as EL1 RO / PXN / UXN */
  adrp  x11, g_boot_kern_l3_bootinfo
  add   x11, x11, :lo12:g_boot_kern_l3_bootinfo
  orr   x12, x11, #3
  str   x12, [x9, #(31 * 8)]
  movz  x13, #0x0783
  movk  x13, #0x0060, lsl #48 /* EL1 RO/NX: AP=EL1_RO, PXN=1, UXN=1, SH=IS, AF=1, Attr0 */
  movz  x12, #0xf000
  movk  x12, #0x43ff, lsl #16 /* PA 0x43fff000, strictly disjoint from kernel RAM & DMA 0x44000000 */
  orr   x12, x12, x13
  str   x12, [x11, #(511 * 8)]

  /* Map L2_ram[32..33] (0x44000000..0x443fffff): Normal NC DMA (Attr2), OS, AF, EL1 RW, UXN|PXN */
  movz  x13, #0x0609
  movk  x13, #0x0060, lsl #48
  movz  x11, #0x4400, lsl #16
  orr   x12, x11, x13
  str   x12, [x9, #(32 * 8)]
  movz  x11, #0x4420, lsl #16
  orr   x12, x11, x13
  str   x12, [x9, #(33 * 8)]

  /* Map 4 KiB L3 pages with strict W^X: .text=RX, .rodata=RO/NX, .data+.bss+stack=RW/NX */
  movz  x14, #0x4000, lsl #16
  adrp  x11, __kernel_text_start
  add   x11, x11, :lo12:__kernel_text_start
  adrp  x12, __kernel_text_end
  add   x12, x12, :lo12:__kernel_text_end
  movz  x13, #0x0783
  movk  x13, #0x0040, lsl #48 /* EL1 RX: AP=EL1_RO, PXN=0, UXN=1, SH=IS, AF=1, Attr0 */
  bl    .Lmap_l3_range

  adrp  x11, __kernel_rodata_start
  add   x11, x11, :lo12:__kernel_rodata_start
  adrp  x12, __kernel_rodata_end
  add   x12, x12, :lo12:__kernel_rodata_end
  movz  x13, #0x0783
  movk  x13, #0x0060, lsl #48 /* EL1 RO/NX: AP=EL1_RO, PXN=1, UXN=1, SH=IS, AF=1, Attr0 */
  bl    .Lmap_l3_range

  adrp  x11, __kernel_rw_start
  add   x11, x11, :lo12:__kernel_rw_start
  adrp  x12, __kernel_rw_end
  add   x12, x12, :lo12:__kernel_rw_end
  movz  x13, #0x0703
  movk  x13, #0x0060, lsl #48 /* EL1 RW/NX: AP=EL1_RW, PXN=1, UXN=1, SH=IS, AF=1, Attr0 */
  bl    .Lmap_l3_range

  /* Build temporary identity TTBR0_EL1 trampoline (2 MiB EL1-RX block at 0x40000000 for WXN-safe MMU enable) */
  adrp  x9, g_boot_id_l0
  add   x9, x9, :lo12:g_boot_id_l0
  adrp  x10, g_boot_id_l1
  add   x10, x10, :lo12:g_boot_id_l1
  adrp  x11, g_boot_id_l2
  add   x11, x11, :lo12:g_boot_id_l2
  orr   x12, x10, #3
  str   x12, [x9, #0]
  orr   x12, x11, #3
  str   x12, [x10, #8]
  movz  x12, #0x4000, lsl #16
  movz  x13, #0x0781
  movk  x13, #0x0040, lsl #48 /* 2 MiB Block EL1 RX: AP=EL1_RO, PXN=0, UXN=1, SH=IS, AF=1, Attr0 */
  orr   x12, x12, x13
  str   x12, [x11, #0]

  /* Configure MAIR_EL1, TCR_EL1, TTBR1_EL1, TTBR0_EL1, flush TLB, and enable SCTLR_EL1.M|C|I|WXN */
  movz  x9, #0x00ff
  movk  x9, #0x0044, lsl #16
  msr   mair_el1, x9

  movz  x9, #0x3510
  movk  x9, #0xb510, lsl #16
  msr   tcr_el1, x9

  adrp  x9, g_boot_kern_l0
  add   x9, x9, :lo12:g_boot_kern_l0
  msr   ttbr1_el1, x9

  adrp  x9, g_boot_id_l0
  add   x9, x9, :lo12:g_boot_id_l0
  msr   ttbr0_el1, x9

  isb
  tlbi  vmalle1is
  dsb   ish
  isb

  mrs   x9, sctlr_el1
  bic   x9, x9, #(1 << 23)     /* SPAN = 0 -> PSTATE.PAN=1 on exception entry */
  orr   x9, x9, #(1 << 0)      /* M = 1 (MMU enable) */
  orr   x9, x9, #(1 << 2)      /* C = 1 (Data cache enable) */
  orr   x9, x9, #(1 << 12)     /* I = 1 (Instruction cache enable) */
  orr   x9, x9, #(1 << 19)     /* WXN = 1 (Hardware W^X enforcement) */
  msr   sctlr_el1, x9
  isb

  /* Jump cleanly from physical identity trampoline to TTBR1_EL1 high-half VA */
  adrp  x9, .Lhigh_half_entry
  add   x9, x9, :lo12:.Lhigh_half_entry
  movz  x10, #0xffff, lsl #48
  orr   x9, x9, x10
  br    x9

.Lhigh_half_entry:
  /* Tear down temporary identity TTBR0_EL1 immediately: switch to idle zero page + EPD0=1 + TLBI */
  adrp  x9, g_idle_ttbr0_pg
  add   x9, x9, :lo12:g_idle_ttbr0_pg
  movz  x10, #0xffff, lsl #48
  bic   x9, x9, x10
  msr   ttbr0_el1, x9
  mrs   x9, tcr_el1
  orr   x9, x9, #(1 << 7)      /* EPD0 = 1 (disable TTBR0 walks until EL0 domain dispatch) */
  msr   tcr_el1, x9
  isb
  tlbi  vmalle1is
  dsb   ish
  isb

  /* Re-assert PSTATE.PAN = 1, install high-half EL1 exception vectors, bind tpidr_el1 & per-CPU EL1 stack */
  msr   pan, #1
  adrp  x9, a64_vectors
  add   x9, x9, :lo12:a64_vectors
  msr   vbar_el1, x9
  isb

  mrs   x10, mpidr_el1
  and   x10, x10, #0xff
  cmp   x10, #4
  b.hs  .Lhalt_no_pan
  msr   tpidr_el1, x10
  isb
  LOAD_PERCPU_EL1_SP x9, x10

  mov   x0, x19
  mov   x19, xzr
  bl    a64_kernel_main

.Lhalt_no_pan:
  wfe
  b     .Lhalt_no_pan

/* Helper called before MMU enable: map [x11, x12) (4 KiB aligned PAs) into g_boot_kern_l3 (x15)
 * relative to RAM base x14 (0x40000000) with descriptor flags x13. */
.Lmap_l3_range:
  cmp   x11, x12
  b.hs  .Lmap_l3_done
  sub   x16, x11, x14
  lsr   x16, x16, #12
  cmp   x16, #4096
  b.hs  .Lmap_l3_done
  orr   x17, x11, x13
  str   x17, [x15, x16, lsl #3]
  add   x11, x11, #4096
  b     .Lmap_l3_range
.Lmap_l3_done:
  ret

/* 2 KiB-aligned EL1 exception vector table (16 slots x 128 bytes) */
.balign 2048
a64_vectors:
  /* Current EL with SP0 (never expected; never touch potentially invalid SP_EL0) */
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_irq
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_sync_fatal_nostk
  /* Current EL with SPx */
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_irq
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_sync_fatal_nostk
  /* Lower EL using AArch64 (EL0 -> EL1) */
  .balign 128
  b     .Lel0_sync
  .balign 128
  b     .Lel0_irq
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_sync_fatal_nostk
  /* Lower EL using AArch32 (disallowed) */
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_sync_fatal_nostk
  .balign 128
  b     .Lel1_sync_fatal_nostk

.macro SAVE_EL0_FRAME
  sub   sp, sp, #272
  stp   x0,  x1,  [sp, #0]
  stp   x2,  x3,  [sp, #16]
  stp   x4,  x5,  [sp, #32]
  stp   x6,  x7,  [sp, #48]
  stp   x8,  x9,  [sp, #64]
  stp   x10, x11, [sp, #80]
  stp   x12, x13, [sp, #96]
  stp   x14, x15, [sp, #112]
  stp   x16, x17, [sp, #128]
  stp   x18, x19, [sp, #144]
  stp   x20, x21, [sp, #160]
  stp   x22, x23, [sp, #176]
  stp   x24, x25, [sp, #192]
  stp   x26, x27, [sp, #208]
  stp   x28, x29, [sp, #224]
  mrs   x9,  sp_el0
  stp   x30, x9,  [sp, #240]
  mrs   x10, elr_el1
  mrs   x11, spsr_el1
  stp   x10, x11, [sp, #256]
.endm

/* Synchronous EL0 entry (SVC #0 vs fault): zero X5..X18 (including X8) on return, preserve X19..X30 */
.Lel0_sync:
  SAVE_EL0_FRAME
  mov   x0, sp
  mrs   x1, esr_el1
  bl    a64_handle_el0_sync
  ldp   x10, x11, [sp, #256]
  msr   elr_el1, x10
  msr   spsr_el1, x11
  ldp   x30, x9, [sp, #240]
  msr   sp_el0, x9
  ldp   x0,  x1,  [sp, #0]
  ldp   x2,  x3,  [sp, #16]
  ldr   x4,       [sp, #32]
  mov   x5,  xzr
  mov   x6,  xzr
  mov   x7,  xzr
  mov   x8,  xzr
  mov   x9,  xzr
  mov   x10, xzr
  mov   x11, xzr
  mov   x12, xzr
  mov   x13, xzr
  mov   x14, xzr
  mov   x15, xzr
  mov   x16, xzr
  mov   x17, xzr
  mov   x18, xzr
  ldp   x19, x20, [sp, #152]
  ldp   x21, x22, [sp, #168]
  ldp   x23, x24, [sp, #184]
  ldp   x25, x26, [sp, #200]
  ldp   x27, x28, [sp, #216]
  ldr   x29,      [sp, #232]
  add   sp, sp, #272
  eret

/* Asynchronous EL0 IRQ: restore ALL X0..X30, SP_EL0, ELR_EL1, SPSR_EL1 transparently */
.Lel0_irq:
  SAVE_EL0_FRAME
  mov   x0, sp
  bl    a64_handle_irq
  ldp   x10, x11, [sp, #256]
  msr   elr_el1, x10
  msr   spsr_el1, x11
  ldp   x30, x9, [sp, #240]
  msr   sp_el0, x9
  ldp   x0,  x1,  [sp, #0]
  ldp   x2,  x3,  [sp, #16]
  ldp   x4,  x5,  [sp, #32]
  ldp   x6,  x7,  [sp, #48]
  ldp   x8,  x9,  [sp, #64]
  ldp   x10, x11, [sp, #80]
  ldp   x12, x13, [sp, #96]
  ldp   x14, x15, [sp, #112]
  ldp   x16, x17, [sp, #128]
  ldp   x18, x19, [sp, #144]
  ldp   x20, x21, [sp, #160]
  ldp   x22, x23, [sp, #176]
  ldp   x24, x25, [sp, #192]
  ldp   x26, x27, [sp, #208]
  ldp   x28, x29, [sp, #224]
  add   sp, sp, #272
  eret

/* Asynchronous EL1 IRQ: save caller-saved registers, ack/EOI via a64_handle_irq, restore, eret */
.Lel1_irq:
  sub   sp, sp, #192
  stp   x0,  x1,  [sp, #0]
  stp   x2,  x3,  [sp, #16]
  stp   x4,  x5,  [sp, #32]
  stp   x6,  x7,  [sp, #48]
  stp   x8,  x9,  [sp, #64]
  stp   x10, x11, [sp, #80]
  stp   x12, x13, [sp, #96]
  stp   x14, x15, [sp, #112]
  stp   x16, x17, [sp, #128]
  stp   x18, x29, [sp, #144]
  mrs   x9,  elr_el1
  mrs   x10, spsr_el1
  stp   x30, x9,  [sp, #160]
  str   x10,      [sp, #176]
  mov   x0, xzr
  bl    a64_handle_irq
  ldr   x10,      [sp, #176]
  ldp   x30, x9,  [sp, #160]
  msr   elr_el1, x9
  msr   spsr_el1, x10
  ldp   x18, x29, [sp, #144]
  ldp   x16, x17, [sp, #128]
  ldp   x14, x15, [sp, #112]
  ldp   x12, x13, [sp, #96]
  ldp   x10, x11, [sp, #80]
  ldp   x8,  x9,  [sp, #64]
  ldp   x6,  x7,  [sp, #48]
  ldp   x4,  x5,  [sp, #32]
  ldp   x2,  x3,  [sp, #16]
  ldp   x0,  x1,  [sp, #0]
  add   sp, sp, #192
  eret

/* EL1 synchronous fault (SPx only): redirect faulting a64_copy_from_user_safe Data Abort (EC=0x25)
 * at .Lcfu_load_inst to .Lcfu_fault; all other sync faults, FIQs, SErrors, SP0, and AArch32 traps
 * enter .Lel1_sync_fatal_nostk directly (never touching old sp), mark HEALTH_DEGRADED + record
 * (esr, far, elr) via a64_el1_fatal_fault, and halt via PSCI SYSTEM_OFF. */
.Lel1_sync_fault:
  stp   x9, x10, [sp, #-16]!
  mrs   x9, esr_el1
  ubfx  x9, x9, #26, #6
  cmp   x9, #0x25
  b.ne  .Lel1_sync_fatal
  mrs   x9, elr_el1
  adrp  x10, .Lcfu_load_inst
  add   x10, x10, :lo12:.Lcfu_load_inst
  cmp   x9, x10
  b.ne  .Lel1_sync_fatal
  adrp  x10, .Lcfu_fault
  add   x10, x10, :lo12:.Lcfu_fault
  msr   elr_el1, x10
  ldp   x9, x10, [sp], #16
  eret
.Lel1_sync_fatal:
  ldp   x9, x10, [sp], #16
.Lel1_sync_fatal_nostk:
  msr   daifset, #0xf
  msr   pan, #1
  /* Switch to clean, 16-byte aligned per-CPU EL1 stack (clamped to cpu 0..3) before entering C handler */
  mrs   x10, tpidr_el1
  and   x10, x10, #3
  add   x10, x10, #1
  adrp  x9, __el1_stacks_base
  add   x9, x9, :lo12:__el1_stacks_base
  add   x9, x9, x10, lsl #14
  mov   sp, x9
  mrs   x0, esr_el1
  mrs   x1, far_el1
  mrs   x2, elr_el1
  bl    a64_el1_fatal_fault
  b     a64_el1_wfe_halt
a64_el1_psci_system_off:
  /* PSCI 0.2+ SYSTEM_OFF (0x84000008) over HVC #0, followed by deterministic WFE halt */
  movz  x0, #0x0008
  movk  x0, #0x8400, lsl #16
  hvc   #0
a64_el1_wfe_halt:
.Lel1_sync_spin:
  wfe
  b     .Lel1_sync_spin

/* Bounds-checked, PAN-safe EL0 byte copy using unprivileged ldtrb with EL1 fault fixup:
 * int64_t a64_copy_from_user_safe(void *dst, const void *usrc, uint64_t n)
 * Zeroes [orig_dst, orig_dst + orig_n) on any bounds check or mid-copy load fault (L1). */
a64_copy_from_user_safe:
  cbz   x2, .Lcfu_ok
  mov   x6, x0
  mov   x7, x2
  /* Enforce [usrc, usrc + n) subset of [A64_U_LO=0x00400000, A64_U_HI=0x00600000) without overflow */
  movz  x4, #0x0040, lsl #16
  cmp   x1, x4
  b.lo  .Lcfu_fault
  movz  x5, #0x0060, lsl #16
  cmp   x1, x5
  b.hs  .Lcfu_fault
  sub   x5, x5, x1
  cmp   x2, x5
  b.hi  .Lcfu_fault
.Lcfu_loop:
.Lcfu_load_inst:
  ldtrb w3, [x1]
  add   x1, x1, #1
  strb  w3, [x0], #1
  subs  x2, x2, #1
  b.ne  .Lcfu_loop
.Lcfu_ok:
  msr   pan, #1
  mov   x0, #0
  ret
.Lcfu_fault:
  cbz   x6, .Lcfu_fault_done
  cbz   x7, .Lcfu_fault_done
.Lcfu_zero_loop:
  strb  wzr, [x6], #1
  subs  x7, x7, #1
  b.ne  .Lcfu_zero_loop
.Lcfu_fault_done:
  msr   pan, #1
  mov   x0, #-14 /* AOS_EFAULT */
  ret

/* Clean EL1 idle entry trampoline (L1+L2+H3): resets EL1 SP to this CPU's dedicated 16 KiB stack,
 * asserts PSTATE.PAN=1, and branches cleanly into a64_idle_el1 with zero leftover exception frames. */
a64_idle_el1_trampoline:
  msr   pan, #1
  LOAD_PERCPU_EL1_SP x9, x10
  b     a64_idle_el1

/* Clean EL1 -> EL0 domain entry (void a64_enter_el0(uint64_t entry_va, uint64_t sp_el0)).
 * Resets EL1 SP to this CPU's dedicated 16 KiB stack (L2+H3), sets ELR_EL1 = entry_va, SP_EL0 = sp_el0,
 * SPSR_EL1 = 0 (EL0t, DAIF=0), zeroes all GPRs including X3 = 0 (AOS_HW_FP = 0), and executes ERET. */
a64_enter_el0:
  LOAD_PERCPU_EL1_SP x9, x10
  msr   elr_el1, x0
  msr   sp_el0, x1
  msr   spsr_el1, xzr
  mov   x0,  xzr
  mov   x1,  xzr
  mov   x2,  xzr
  mov   x3,  xzr
  mov   x4,  xzr
  mov   x5,  xzr
  mov   x6,  xzr
  mov   x7,  xzr
  mov   x8,  xzr
  mov   x9,  xzr
  mov   x10, xzr
  mov   x11, xzr
  mov   x12, xzr
  mov   x13, xzr
  mov   x14, xzr
  mov   x15, xzr
  mov   x16, xzr
  mov   x17, xzr
  mov   x18, xzr
  mov   x19, xzr
  mov   x20, xzr
  mov   x21, xzr
  mov   x22, xzr
  mov   x23, xzr
  mov   x24, xzr
  mov   x25, xzr
  mov   x26, xzr
  mov   x27, xzr
  mov   x28, xzr
  mov   x29, xzr
  mov   x30, xzr
  eret

#ifndef A64_NO_WEAK_CAP_FALLBACK
/* Fail-closed weak defaults for HAL-only stub links (run_os_hal_capstone_a64_test.aln).
 * Overridden by strong STB_GLOBAL symbols in mldsa65-leaf.a64.o & a64_tier2_leaves.o
 * and completely omitted from unified_a64_full.elf (-DA64_NO_WEAK_CAP_FALLBACK). */
.weak cap_mldsa65_verify
.type cap_mldsa65_verify, %function
cap_mldsa65_verify:
  mov   x0, #1
  ret

.weak cap_hybrid_sig_count
.type cap_hybrid_sig_count, %function
cap_hybrid_sig_count:
  mov   x0, #0
  ret
#endif

/* Static 4 KiB-aligned early EL1 TTBR1_EL1 and temporary identity TTBR0_EL1 page tables */
.section .bss.boot_pt, "aw", @nobits
.balign 4096
g_boot_kern_l0:
  .space 4096
.balign 4096
g_boot_kern_l1:
  .space 4096
.balign 4096
g_boot_kern_l2_mmio:
  .space 4096
.balign 4096
g_boot_kern_l2_ram:
  .space 4096
.balign 4096
g_boot_kern_l3:
  .space 32768
.balign 4096
g_boot_kern_l3_bootinfo:
  .space 4096
.balign 4096
g_boot_id_l0:
  .space 4096
.balign 4096
g_boot_id_l1:
  .space 4096
.balign 4096
g_boot_id_l2:
  .space 4096
