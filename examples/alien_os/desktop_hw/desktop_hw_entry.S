/* examples/alien_os/desktop_hw/desktop_hw_entry.S -- Irreducible x86-64 veneers for the KVM desktop guest.
 * Only what Typed Alien-S cannot express: first-stack setup, far CS reload, the Ring-0 context switch,
 * noreturn or CR3-switching trap entry, and the Ring-3 exit trampoline. LGDT/LTR/LIDT/CR3 loads and the
 * spurious ISR live in desktop_hw_isa_leaves.aln. */

/* Offsets inside g_r3_ctx (desktop_hw_r0_emit.aln): saved Ring-0 state, then the two page-table roots. */
.equ CTX_R0_RSP, 0
.equ CTX_R0_RFLAGS, 56
.equ CTX_KERN_CR3, 64
.equ CTX_APP_CR3, 72

.macro LOAD_DS_ES sel
    movw $\sel, %ax
    movw %ax, %ds
    movw %ax, %es
.endm

/* Clobbers %rax. */
.macro SWITCH_CR3 off
    leaq g_r3_ctx(%rip), %rax
    movq \off(%rax), %rax
    movq %rax, %cr3
.endm

/* Mask the LAPIC timer LVT, zero its initial count, and issue EOI. Clobbers %eax. */
.macro LAPIC_DISARM_EOI
    movl $0xFEE00320, %eax
    movl $0x00010020, (%rax)
    movl $0xFEE00380, %eax
    movl $0, (%rax)
    movl $0xFEE000B0, %eax
    movl $0, (%rax)
.endm

/* Noreturn tail: ring0_fault_handler(vec, cr2=%rsi, err=%rdx, rip=%rcx, cs=%r8) on the kernel CR3. */
.macro FAULT_TAIL vec, lapic=0
    SWITCH_CR3 CTX_KERN_CR3
.if \lapic
    LAPIC_DISARM_EOI
.endif
    movq $\vec, %rdi
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b
.endm

/* Exception stub: err=1 vectors have an error code at 0(%rsp) below RIP and CS; cr2=1 captures %cr2. */
.macro FAULT_STUB name, vec, err, cr2=0
.global \name
\name:
    cld
    LOAD_DS_ES 0x10
.if \cr2
    movq %cr2, %rsi
.else
    xorl %esi, %esi
.endif
.if \err
    movq (%rsp), %rdx
    movq 8(%rsp), %rcx
    movq 16(%rsp), %r8
.else
    xorl %edx, %edx
    movq (%rsp), %rcx
    movq 8(%rsp), %r8
.endif
    FAULT_TAIL \vec
.endm

.section .text.boot, "ax"
.global _start
_start:
    cli
    cld
    movq $0x00080000, %rsp
    leaq __bss_start(%rip), %rdi
    leaq __bss_end(%rip), %rcx
    subq %rdi, %rcx
    xorl %eax, %eax
    rep stosb
    call guest_main
    call dhw_isa_shutdown       /* noreturn: ACPI port 0x604 power-off, then hlt loop */

/* void dhw_reload_segs(void): reload CS=0x08 and SS/DS/ES/FS/GS=0x10 from the freshly loaded GDT. */
.global dhw_reload_segs
dhw_reload_segs:
    pushq $0x08
    leaq 1f(%rip), %rax
    pushq %rax
    lretq
1:
    LOAD_DS_ES 0x10
    movw %ax, %fs
    movw %ax, %gs
    movw %ax, %ss
    ret

/* int dhw_enter_ring3(ctx, entry_rip, user_rsp, arg0): returns through dhw_return_to_ring0. */
.global dhw_enter_ring3
dhw_enter_ring3:
    .set i, CTX_R0_RSP
    .irp r, rsp, rbp, rbx, r12, r13, r14, r15
    movq %\r, i(%rdi)
    .set i, i + 8
    .endr
    pushfq
    popq %rax
    andq $~0x00040400, %rax     /* saved Ring-0 RFLAGS always has DF=0 and AC=0 */
    movq %rax, CTX_R0_RFLAGS(%rdi)
    movq CTX_APP_CR3(%rdi), %rax
    movq %rax, %cr3
    pushq $0x1B                 /* SS: user DS, RPL 3 */
    pushq %rdx                  /* user RSP (8 mod 16, return address = ring3_exit_trampoline) */
    pushq $0x0202               /* RFLAGS: IF=1 for LAPIC preemption, IOPL=0, DF=0, AC=0 */
    pushq $0x23                 /* CS: user code, RPL 3 */
    pushq %rsi                  /* RIP */
    LOAD_DS_ES 0x1B
    movq %rcx, %rdi             /* arg0; every other GPR is scrubbed */
    .irp r, eax, ebx, ecx, edx, esi, ebp, r8d, r9d, r10d, r11d, r12d, r13d, r14d, r15d
    xorl %\r, %\r
    .endr
    iretq

/* void dhw_return_to_ring0(ctx, int ret_val): noreturn unwind to the dhw_enter_ring3 caller. */
.global dhw_return_to_ring0
dhw_return_to_ring0:
    cld
    movq CTX_KERN_CR3(%rdi), %rax
    movq %rax, %cr3
    LOAD_DS_ES 0x10
    .set i, CTX_R0_RSP
    .irp r, rsp, rbp, rbx, r12, r13, r14, r15
    movq i(%rdi), %\r
    .set i, i + 8
    .endr
    movq CTX_R0_RFLAGS(%rdi), %rax
    andq $~0x00040400, %rax
    pushq %rax
    popfq
    movl %esi, %eax
    ret

FAULT_STUB isr_pf_stub, 14, 1, 1
FAULT_STUB isr_gp_stub, 13, 1
FAULT_STUB isr_ss_stub, 12, 1
FAULT_STUB isr_unhandled_err_stub, 254, 1   /* vectors 8, 10, 11, 17, 21, 29, 30 */
FAULT_STUB isr_unhandled_stub, 255, 0

/* LAPIC preemption timer (vector 0x20): Ring-3 is terminated, a late Ring-0 tick is drained and resumed. */
.global isr_timer_stub
isr_timer_stub:
    cld
    testq $3, 8(%rsp)
    jz .Ltimer_r0_drain
    LOAD_DS_ES 0x10
    xorl %esi, %esi
    xorl %edx, %edx
    movq (%rsp), %rcx
    movq 8(%rsp), %r8
    FAULT_TAIL 0x20, 1
.Ltimer_r0_drain:
    pushq %rax
    LAPIC_DISARM_EOI
    popq %rax
    iretq

/* INT 0x80 from Ring-3: DhwTrapFrame = r15..r8, rbp, rdi, rsi, rdx, rcx, rbx, rax + the 5 CPU qwords (160 B). */
.global isr_syscall_stub
isr_syscall_stub:
    cld
    .irp r, rax, rbx, rcx, rdx, rsi, rdi, rbp, r8, r9, r10, r11, r12, r13, r14, r15
    pushq %\r
    .endr
    LOAD_DS_ES 0x10
    SWITCH_CR3 CTX_KERN_CR3
    movq %rsp, %rdi
    call ring0_syscall_dispatch
    SWITCH_CR3 CTX_APP_CR3
    LOAD_DS_ES 0x1B
    .irp r, r15, r14, r13, r12, r11, r10, r9, r8, rbp, rdi, rsi, rdx, rcx, rbx, rax
    popq %\r
    .endr
    iretq

/* Ring-3 function-return trampoline: SYS_APP_EXIT(0). */
.section .user_text, "ax"
.global ring3_exit_trampoline
ring3_exit_trampoline:
    movq $2, %rax
    xorl %edi, %edi
    int $0x80
1:
    jmp 1b
