/* EL1 entry and exceptions. boot_a64.aln owns BSS clearing, translation tables,
 * MMU policy, identity teardown and PSCI. Typed Alien-S has no stackless entry,
 * linker-symbol addresses, PAN, MMFR1/CPACR/CNTKCTL/VBAR, SP switch or ERET. */
.section .text.boot, "ax", @progbits
.globl _start
.globl a64_vectors
.globl a64_copy_from_user_safe
.globl a64_enter_el0
.globl a64_idle_el1_trampoline

/* Select a 16 KiB EL1 stack. Only the fatal path may clamp instead of rejecting. */
.macro SET_EL1_SP reg_base, reg_id
  and   \reg_id, \reg_id, #3
  add   \reg_id, \reg_id, #1
  adrp  \reg_base, __el1_stacks_base
  add   \reg_base, \reg_base, :lo12:__el1_stacks_base
  add   \reg_base, \reg_base, \reg_id, lsl #14
  mov   sp, \reg_base
.endm

/* Fail closed rather than aliasing another CPU's stack on normal entries. */
.macro LOAD_PERCPU_EL1_SP reg_base, reg_id
  mrs   \reg_id, tpidr_el1
  cmp   \reg_id, #4
  b.hs  .Lhalt_no_pan
  SET_EL1_SP \reg_base, \reg_id
.endm

_start:
  /* No exceptions or use of a firmware SP_EL0 during bring-up. Keep dtb_pa in x19. */
  msr   daifset, #0xf
  msr   spsel, #1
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

  /* Set up a checked physical SP_EL1 before any compiled code. Both linkers
   * reserve the stacks after __bss_end, outside the range cleared by the leaf. */
  mrs   x10, mpidr_el1
  and   x10, x10, #0xff
  cmp   x10, #4
  b.hs  .Lhalt_no_pan
  msr   tpidr_el1, x10
  isb
  SET_EL1_SP x9, x10

  /* AAPCS64: table PA, three contiguous section ends, BSS (base, byte count).
   * PC-relative addresses remain physical while translation is disabled. */
  adrp  x0, g_boot_pt
  add   x0, x0, :lo12:g_boot_pt
  adrp  x1, __kernel_text_end
  add   x1, x1, :lo12:__kernel_text_end
  adrp  x2, __kernel_rodata_end
  add   x2, x2, :lo12:__kernel_rodata_end
  adrp  x3, __kernel_rw_end
  add   x3, x3, :lo12:__kernel_rw_end
  adrp  x4, __bss_start
  add   x4, x4, :lo12:__bss_start
  adrp  x5, __bss_end
  add   x5, x5, :lo12:__bss_end
  sub   x5, x5, x4
  bl    a64_boot_prepare
  cbz   x0, .Lhalt_no_pan

  /* An ordinary leaf epilogue could access the physical stack after M=1.
   * Cross the RX-only identity block without a single data or stack access. */
  adr   x9, .Lhigh_half_entry
  orr   x9, x9, #0xffff000000000000
  mov   x10, sp
  orr   x10, x10, #0xffff000000000000
  msr   sctlr_el1, x0
  isb
  br    x9

.Lhigh_half_entry:
  mov   sp, x10
  adrp  x0, g_idle_ttbr0_pg
  add   x0, x0, :lo12:g_idle_ttbr0_pg
  bl    a64_boot_drop_identity
  msr   pan, #1
  adrp  x9, a64_vectors
  add   x9, x9, :lo12:a64_vectors
  msr   vbar_el1, x9
  isb
  mov   x0, x19
  mov   x19, xzr
  bl    a64_kernel_main

/* No compiler frame is safe if PAN or the per-CPU stack check failed. */
.Lhalt_no_pan:
  wfe
  b     .Lhalt_no_pan

/* No AArch64 hardware ISR ABI in Typed Alien-S: retain the exact 16 x 128-byte
 * vector layout and distinct register save, scrub and ERET contracts below. */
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
  /* Switch to clean, 16-byte aligned per-CPU EL1 stack (clamped to cpu 0..3) before entering handler */
  mrs   x10, tpidr_el1
  SET_EL1_SP x9, x10
  mrs   x0, esr_el1
  mrs   x1, far_el1
  mrs   x2, elr_el1
  bl    a64_el1_fatal_fault
  b     a64_el1_wfe_halt

/* Typed Alien-S lacks LDTRB and fault-PC fixups. Keep original dst/length live
 * across the precise fault site for the PAN-safe zero-on-error path.
 * Bounds-checked, PAN-safe EL0 byte copy using unprivileged ldtrb with EL1 fault fixup:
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
