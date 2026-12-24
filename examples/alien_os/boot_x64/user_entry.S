/* UdRegs layout is checked against user_domain.aln. Never use the user's RSP in Ring 0. */
#include "user_abi.h"
.text
.global os_enter_user, os_syscall_entry, os_leave_user
.type os_enter_user,@function
os_enter_user:
    push %rbx
    push %rbp
    push %r12
    push %r13
    push %r14
    push %r15
    mov %rsp, resume_sp(%rip)
    pushq $0x2b
    pushq UD_RSP(%rdi)
    pushq UD_FLAGS(%rdi)
    pushq $0x33
    pushq UD_RIP(%rdi)
    mov %rdi, %rax
    mov 8(%rax), %rbx
    mov 16(%rax), %rdx
    mov 24(%rax), %rsi
    mov 32(%rax), %rdi
    mov 40(%rax), %rbp
    mov 48(%rax), %r8
    mov 56(%rax), %r9
    mov 64(%rax), %r10
    mov 72(%rax), %r12
    mov 80(%rax), %r13
    mov 88(%rax), %r14
    mov 96(%rax), %r15
    mov UD_RIP(%rax), %rcx
    mov UD_FLAGS(%rax), %r11
    mov 0(%rax), %rax
    iretq

.type os_syscall_entry,@function
os_syscall_entry:
    swapgs
    lfence
    mov %rsp, %gs:UD_USER_SP
    mov %gs:0, %rsp
    pushq %gs:UD_USER_SP
    push %r11
    push %rcx
    push %r15
    push %r14
    push %r13
    push %r12
    push %r10
    push %r9
    push %r8
    push %rbp
    push %rdi
    push %rsi
    push %rdx
    push %rbx
    push %rax
    /* FMASK cleared AC/DF before SWAPGS. Reassert both on the trusted stack,
     * after saving all 16 words of user_regs and before passing its address. */
    cld
    call boot_entry_clac
    mov %rsp, %rdi
    call os_user_syscall
    test %eax, %eax
    jnz .Lschedule
    pop %rax
    pop %rbx
    pop %rdx
    pop %rsi
    pop %rdi
    pop %rbp
    pop %r8
    pop %r9
    pop %r10
    pop %r12
    pop %r13
    pop %r14
    pop %r15
    pop %rcx
    pop %r11
    mov (%rsp), %rsp
    swapgs
    sysretq
.Lschedule:
    swapgs
.type os_leave_user,@function
os_leave_user:
    /* The syscall path has swapped GS back; the fault path never swapped it. */
    mov resume_sp(%rip), %rsp
    xor %eax, %eax
    mov %ax, %fs
    mov %ax, %gs
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbp
    pop %rbx
    ret
.bss
.balign 8
resume_sp: .skip 8
.section .note.GNU-stack,"",@progbits
