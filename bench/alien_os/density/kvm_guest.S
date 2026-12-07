#include "kvm_abi.h"

.section .text.k4_start,"ax",@progbits
.global k4_start
.type k4_start,@function
k4_start:
    cli
    cld
    mov $K4_STACK_TOP, %esp
    call k4_main
    ud2
.size k4_start, .-k4_start

/* Single-vCPU continuation. The interrupt stack is separate from this stack. */
.section .bss
.align 8
k4_saved_rsp: .zero 8
.global k4_pf_error
k4_pf_error: .zero 8

.section .text
.global k4_enter_user
.type k4_enter_user,@function
k4_enter_user:
    push %rbp
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15
    /* Guard CVE-2012-0217 and pin Ring-3 entry to the single mapped user code and stack pages. */
    mov %rsi, %rax
    shr $12, %rax
    mov $K4_USER_BASE_PFN, %ecx
    cmp %rcx, %rax
    jne k4_unexpected_trap
    mov %rdx, %rax
    shr $12, %rax
    mov $K4_USER_STACK_PFN, %ecx
    cmp %rcx, %rax
    jne k4_unexpected_trap
    mov %rsp, k4_saved_rsp(%rip)
    mov %rdi, %cr3
    incq K4_SHARED + K4_CR3_LOADS_OFFSET /* count only successful loads of domain roots */
    mov %rsi, %rcx                       /* sysretq target RIP (lower-half canonical user page) */
    mov $2, %r11d                        /* sysretq target RFLAGS (IF=0, reserved bit 1=1) */
    mov %rdx, %rsp                       /* private Ring-3 stack */
    /* Do not expose the supervisor continuation or arguments in user registers. */
    xor %eax, %eax
    xor %ebx, %ebx
    xor %edx, %edx
    xor %esi, %esi
    xor %edi, %edi
    xor %ebp, %ebp
    xor %r8d, %r8d
    xor %r9d, %r9d
    xor %r10d, %r10d
    xor %r12d, %r12d
    xor %r13d, %r13d
    xor %r14d, %r14d
    xor %r15d, %r15d
    sysretq
.size k4_enter_user, .-k4_enter_user

.global k4_user_syscall, k4_user_invalid, k4_user_page_fault, k4_unexpected_trap
k4_user_syscall:
    /* SYSCALL does not switch RSP; never dereference user RSP before restoring k4_saved_rsp. */
    cld
    mov $K4_PML4, %eax
    mov %rax, %cr3
    mov %rcx, %rdx
    shr $12, %rdx
    mov $K4_USER_BASE_PFN, %eax
    cmp %rax, %rdx                       /* saved user RIP must lie inside the user code page */
    jne .Lsyscall_bad
    mov k4_saved_rsp(%rip), %rax
    test %rax, %rax
    jz .Lsyscall_bad
    movq $0, k4_saved_rsp(%rip)          /* single-use continuation; prevent stale reuse */
    mov %rax, %rsp
    mov %rcx, %rdx                       /* return {vector=0x80, RIP=RCX} in RAX:RDX */
    mov $0x80, %eax
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    pop %rbp
    cld
    ret
.Lsyscall_bad:
    /* Load a known-good kernel stack before entering k4_unexpected_trap so CPL0 never uses user RSP. */
    mov $K4_STACK_TOP, %esp
    jmp k4_unexpected_trap
k4_user_invalid:
    cld                                  /* interrupt gates do not clear DF; defend against hostile Ring-3 std */
    mov $6, %eax
    jmp .Luser_exit
k4_user_page_fault:
    cld                                  /* interrupt gates do not clear DF; defend against hostile Ring-3 std */
    pop %rax                             /* hardware page-fault error code */
    mov %rax, k4_pf_error(%rip)
    mov $14, %eax
.Luser_exit:
    cld
    cmpq $0x23, 8(%rsp)                  /* saved CS must be Ring 3 */
    jne k4_unexpected_trap
    mov (%rsp), %rdx                     /* return {vector, RIP} in RAX:RDX */
    mov $K4_PML4, %ecx
    mov %rcx, %cr3
    mov k4_saved_rsp(%rip), %rcx
    test %rcx, %rcx
    jz k4_unexpected_trap
    movq $0, k4_saved_rsp(%rip)          /* single-use continuation; prevent stale reuse */
    mov %rcx, %rsp
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    pop %rbp
    cld
    ret
k4_unexpected_trap:
    mov $K4_PML4, %ecx
    mov %rcx, %cr3
    mov $K4_STACK_TOP, %esp
    cld
    mov $0xff, %edi
    xor %esi, %esi
    call k4_fatal
    ud2

.section .note.GNU-stack,"",@progbits
