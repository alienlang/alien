/* Syscall stack layout is struct user_regs. A user can never choose the kernel RSP. */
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
    pushq 120(%rdi)
    pushq 112(%rdi)
    pushq $0x33
    pushq 104(%rdi)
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
    mov 104(%rax), %rcx
    mov 112(%rax), %r11
    mov 0(%rax), %rax
    iretq

.type os_syscall_entry,@function
os_syscall_entry:
    swapgs
    lfence
    mov %rsp, %gs:8
    mov %gs:0, %rsp
    pushq %gs:8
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
    /* FMASK clears AC/DF before SWAPGS; enforce it again on the trusted stack.
     * Inspect CR4 only after saving all user registers, including RAX. */
    mov %cr4, %rax
    bt $21, %rax
    jnc 1f
    clac
1:  cld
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
