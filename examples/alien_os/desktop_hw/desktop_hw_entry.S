/* examples/alien_os/desktop_hw/desktop_hw_entry.S -- Bare-metal 64-bit KVM guest entry, GDT/IDT & Ring-3 transitions */
.section .text.boot, "ax"
.global _start
.global dhw_load_gdt_and_tss
.global dhw_load_idt
.global dhw_write_cr3
.global dhw_enter_ring3
.global dhw_return_to_ring0
.global isr_gp_stub
.global isr_pf_stub
.global isr_ss_stub
.global isr_syscall_stub
.global isr_timer_stub
.global isr_spurious_stub
.global isr_unhandled_stub
.global isr_unhandled_err_stub
.global ring3_exit_trampoline

.extern guest_main
.extern __bss_start
.extern __bss_end
.extern g_r3_ctx
.extern ring0_fault_handler
.extern ring0_syscall_dispatch

/* Offsets inside DhwRing3Ctx (must match desktop_hw_guest.c) */
.equ CTX_R0_RSP,    0
.equ CTX_R0_RBP,    8
.equ CTX_R0_RBX,    16
.equ CTX_R0_R12,    24
.equ CTX_R0_R13,    32
.equ CTX_R0_R14,    40
.equ CTX_R0_R15,    48
.equ CTX_R0_RFLAGS, 56
.equ CTX_KERN_CR3,  64
.equ CTX_APP_CR3,   72

_start:
    cli
    cld
    movq $0x00080000, %rsp
    /* Zero .bss */
    leaq __bss_start(%rip), %rdi
    leaq __bss_end(%rip), %rcx
    subq %rdi, %rcx
    xorl %eax, %eax
    rep stosb
    /* Run bare-metal guest desktop scenarios */
    call guest_main
    /* Clean VMM shutdown via port 0x604 */
    movw $0x604, %dx
    movw $0x2000, %ax
    outw %ax, %dx
1:
    hlt
    jmp 1b

/* void dhw_load_gdt_and_tss(const void *gdtr, uint16_t tss_sel) */
dhw_load_gdt_and_tss:
    lgdt (%rdi)
    pushq $0x08
    leaq 1f(%rip), %rax
    pushq %rax
    lretq
1:
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %fs
    movw %ax, %gs
    movw %ax, %ss
    ltr %si
    ret

/* void dhw_load_idt(const void *idtr) */
dhw_load_idt:
    lidt (%rdi)
    ret

/* void dhw_write_cr3(uint64_t cr3) */
dhw_write_cr3:
    movq %rdi, %cr3
    ret

/* int dhw_enter_ring3(DhwRing3Ctx *ctx, uint64_t entry_rip, uint64_t user_rsp, uint64_t arg0) */
dhw_enter_ring3:
    /* Save Ring-0 callee-saved registers, stack pointer, and clean RFLAGS in ctx */
    movq %rsp, CTX_R0_RSP(%rdi)
    movq %rbp, CTX_R0_RBP(%rdi)
    movq %rbx, CTX_R0_RBX(%rdi)
    movq %r12, CTX_R0_R12(%rdi)
    movq %r13, CTX_R0_R13(%rdi)
    movq %r14, CTX_R0_R14(%rdi)
    movq %r15, CTX_R0_R15(%rdi)
    pushfq
    popq %rax
    andq $~0x00040400, %rax   /* guarantee saved Ring-0 RFLAGS has DF=0 (bit 10) and AC=0 (bit 18) */
    movq %rax, CTX_R0_RFLAGS(%rdi)

    /* Load per-domain app_cr3 and prepare IRETQ frame on current Ring-0 stack */
    movq CTX_APP_CR3(%rdi), %rax
    movq %rax, %cr3

    /* Build hardware Ring-3 IRETQ frame: SS, RSP, RFLAGS, CS, RIP */
    pushq $0x1B          /* User DS (0x18 | RPL 3) */
    pushq %rdx           /* user_rsp (8 mod 16, return addr = ring3_exit_trampoline) */
    pushq $0x0202        /* RFLAGS (IF=1 for LAPIC preemption, IOPL=0, DF=0, AC=0, reserved bit 1) */
    pushq $0x23          /* User CS (0x20 | RPL 3) */
    pushq %rsi           /* entry_rip */

    /* Load user data segments and pass arg0 in %rdi; scrub all other GPRs */
    movw $0x1B, %ax
    movw %ax, %ds
    movw %ax, %es
    movq %rcx, %rdi
    xorl %eax, %eax
    xorl %ebx, %ebx
    xorl %ecx, %ecx
    xorl %edx, %edx
    xorl %esi, %esi
    xorl %ebp, %ebp
    xorq %r8, %r8
    xorq %r9, %r9
    xorq %r10, %r10
    xorq %r11, %r11
    xorq %r12, %r12
    xorq %r13, %r13
    xorq %r14, %r14
    xorq %r15, %r15
    iretq

/* void dhw_return_to_ring0(DhwRing3Ctx *ctx, int ret_val) -- noreturn */
dhw_return_to_ring0:
    cld
    movq CTX_KERN_CR3(%rdi), %rax
    movq %rax, %cr3
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    movq CTX_R0_RSP(%rdi), %rsp
    movq CTX_R0_RBP(%rdi), %rbp
    movq CTX_R0_RBX(%rdi), %rbx
    movq CTX_R0_R12(%rdi), %r12
    movq CTX_R0_R13(%rdi), %r13
    movq CTX_R0_R14(%rdi), %r14
    movq CTX_R0_R15(%rdi), %r15
    movq CTX_R0_RFLAGS(%rdi), %rax
    andq $~0x00040400, %rax   /* enforce DF=0 (bit 10) and AC=0 (bit 18) on Ring-0 return */
    pushq %rax
    popfq
    movl %esi, %eax
    ret

/* #PF (vector 14) handler: CPU pushed SS, RSP, RFLAGS, CS, RIP, ERR_CODE */
isr_pf_stub:
    cld
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    movq %cr2, %rsi
    movq (%rsp), %rdx     /* err_code */
    movq 8(%rsp), %rcx    /* faulting RIP */
    movq 16(%rsp), %r8    /* faulting CS */
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3
    movq $14, %rdi
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b

/* #GP (vector 13) handler: CPU pushed SS, RSP, RFLAGS, CS, RIP, ERR_CODE */
isr_gp_stub:
    cld
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    xorl %esi, %esi       /* cr2 = 0 */
    movq (%rsp), %rdx     /* err_code */
    movq 8(%rsp), %rcx    /* faulting RIP */
    movq 16(%rsp), %r8    /* faulting CS */
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3
    movq $13, %rdi
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b

/* #SS (vector 12) handler: CPU pushed SS, RSP, RFLAGS, CS, RIP, ERR_CODE */
isr_ss_stub:
    cld
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    xorl %esi, %esi       /* cr2 = 0 */
    movq (%rsp), %rdx     /* err_code */
    movq 8(%rsp), %rcx    /* faulting RIP */
    movq 16(%rsp), %r8    /* faulting CS */
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3
    movq $12, %rdi
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b

/* Error-code exception stub (vectors 8, 10, 11, 17, 21, 29, 30): err=0(%rsp), rip=8(%rsp), cs=16(%rsp) */
isr_unhandled_err_stub:
    cld
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    xorl %esi, %esi       /* cr2 = 0 */
    movq (%rsp), %rdx     /* err_code */
    movq 8(%rsp), %rcx    /* faulting RIP */
    movq 16(%rsp), %r8    /* faulting CS */
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3
    movq $254, %rdi
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b

/* Non-error-code unexpected exception stub: rip=0(%rsp), cs=8(%rsp) */
isr_unhandled_stub:
    cld
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    xorl %esi, %esi
    xorl %edx, %edx
    movq (%rsp), %rcx
    movq 8(%rsp), %r8
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3
    movq $255, %rdi
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b

/* LAPIC one-shot preemption timer (vector 0x20, DPL=0; no CPU error code). */
isr_timer_stub:
    cld
    testq $3, 8(%rsp)
    jz .Ltimer_r0_drain
    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    xorl %esi, %esi       /* cr2 = 0 */
    xorl %edx, %edx       /* err = 0 */
    movq (%rsp), %rcx     /* preempted RIP */
    movq 8(%rsp), %r8     /* preempted CS */
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3
    /* Disarm LAPIC timer and issue EOI (zero-extended 32-bit physical addresses). */
    movl $0xFEE00320, %eax
    movl $0x00010020, (%rax)
    movl $0xFEE00380, %eax
    movl $0, (%rax)
    movl $0xFEE000B0, %eax
    movl $0, (%rax)
    movq $0x20, %rdi      /* DHW_VEC_PREEMPT (32) */
    andq $-16, %rsp
    call ring0_fault_handler
1:
    hlt
    jmp 1b

.Ltimer_r0_drain:
    pushq %rax
    movl $0xFEE00320, %eax
    movl $0x00010020, (%rax)
    movl $0xFEE00380, %eax
    movl $0, (%rax)
    movl $0xFEE000B0, %eax
    movl $0, (%rax)
    popq %rax
    iretq

/* LAPIC spurious interrupt vector (0xFF, DPL=0). */
isr_spurious_stub:
    cld
    iretq

/* INT 0x80 syscall entry from Ring-3 (DPL=3 interrupt gate; no CPU error code).
 * DhwTrapFrame layout on stack (15 qwords): r15, r14, r13, r12, r11, r10, r9, r8,
 * rbp, rdi, rsi, rdx, rcx, rbx, rax. */
isr_syscall_stub:
    cld
    pushq %rax
    pushq %rbx
    pushq %rcx
    pushq %rdx
    pushq %rsi
    pushq %rdi
    pushq %rbp
    pushq %r8
    pushq %r9
    pushq %r10
    pushq %r11
    pushq %r12
    pushq %r13
    pushq %r14
    pushq %r15

    movw $0x10, %ax
    movw %ax, %ds
    movw %ax, %es
    leaq g_r3_ctx(%rip), %rax
    movq CTX_KERN_CR3(%rax), %rax
    movq %rax, %cr3

    /* Stack is 16-byte aligned (5 CPU qwords + 15 pushed qwords = 160 B). */
    movq %rsp, %rdi
    call ring0_syscall_dispatch

    leaq g_r3_ctx(%rip), %rax
    movq CTX_APP_CR3(%rax), %rax
    movq %rax, %cr3
    movw $0x1B, %ax
    movw %ax, %ds
    movw %ax, %es

    popq %r15
    popq %r14
    popq %r13
    popq %r12
    popq %r11
    popq %r10
    popq %r9
    popq %r8
    popq %rbp
    popq %rdi
    popq %rsi
    popq %rdx
    popq %rcx
    popq %rbx
    popq %rax
    iretq

/* SysV 8-mod-16 Ring-3 return trampoline in .user_text: clean SYS_APP_EXIT(0) on function ret. */
.section .user_text, "ax"
ring3_exit_trampoline:
    movq $2, %rax         /* DHW_SYS_APP_EXIT */
    xorl %edi, %edi       /* exit_code = 0 */
    int $0x80
1:
    jmp 1b
