/* examples/alien_os/unified_a64/entry_a64.S -- Freestanding EL1 bootstrap, FEAT_PAN check,
 * split SVC #0 vs IRQ/Fault return paths, and PAN-safe user-copy fixup table. */
.section .text.boot, "ax", @progbits
.globl _start
.globl a64_vectors
.globl a64_copy_from_user_safe

_start:
  /* Fail closed if FEAT_PAN (ID_AA64MMFR1_EL1[23:20]) == 0 */
  mrs   x9, id_aa64mmfr1_el1
  ubfx  x9, x9, #20, #4
  cbz   x9, .Lhalt_no_pan

  /* Set SCTLR_EL1.SPAN = 0 so PSTATE.PAN = 1 automatically on EL1 entry */
  mrs   x9, sctlr_el1
  bic   x9, x9, #(1 << 23)
  msr   sctlr_el1, x9

  /* Trap all EL0 FP/SIMD (CPACR_EL1.FPEN = 0b00) and EL0 CNTVCT_EL0 (CNTKCTL_EL1.EL0VCTEN = 0) */
  msr   cpacr_el1, xzr
  mrs   x9, cntkctl_el1
  bic   x9, x9, #(1 << 1)
  msr   cntkctl_el1, x9
  isb

  /* Install EL1 exception vector table and stack */
  adrp  x9, a64_vectors
  add   x9, x9, :lo12:a64_vectors
  msr   vbar_el1, x9
  isb

  adrp  x9, __el1_stack_top
  add   x9, x9, :lo12:__el1_stack_top
  mov   sp, x9

  bl    a64_kernel_main

.Lhalt_no_pan:
  wfe
  b     .Lhalt_no_pan

/* 2 KiB-aligned EL1 exception vector table (16 slots x 128 bytes) */
.balign 2048
a64_vectors:
  /* Current EL with SP0 */
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_irq
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_sync_fault
  /* Current EL with SPx */
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_irq
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_sync_fault
  /* Lower EL using AArch64 (EL0 -> EL1) */
  .balign 128
  b     .Lel0_sync
  .balign 128
  b     .Lel0_irq
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_sync_fault
  /* Lower EL using AArch32 (disallowed) */
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_sync_fault
  .balign 128
  b     .Lel1_sync_fault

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

/* EL1 synchronous fault: redirect faulting a64_copy_from_user_safe load to .Lcfu_fault, else halt */
.Lel1_sync_fault:
  stp   x9, x10, [sp, #-16]!
  mrs   x9, elr_el1
  adrp  x10, .Lcfu_load_inst
  add   x10, x10, :lo12:.Lcfu_load_inst
  cmp   x9, x10
  b.ne  .Lel1_sync_halt
  adrp  x10, .Lcfu_fault
  add   x10, x10, :lo12:.Lcfu_fault
  msr   elr_el1, x10
  ldp   x9, x10, [sp], #16
  eret
.Lel1_sync_halt:
  ldp   x9, x10, [sp], #16
.Lel1_sync_spin:
  wfe
  b     .Lel1_sync_spin

/* Bounds-checked, PAN-safe EL0 byte copy using unprivileged ldtrb with EL1 fault fixup:
 * int64_t a64_copy_from_user_safe(void *dst, const void *usrc, uint64_t n) */
a64_copy_from_user_safe:
  cbz   x2, .Lcfu_ok
  /* Enforce [usrc, usrc + n) subset of [A64_U_LO=0x40000000, A64_U_HI=0x40200000) without overflow */
  movz  x4, #0x4000, lsl #16
  cmp   x1, x4
  b.lo  .Lcfu_fault
  movz  x5, #0x4020, lsl #16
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
  msr   pan, #1
  mov   x0, #-14 /* AOS_EFAULT */
  ret
