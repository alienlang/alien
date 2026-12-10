#include "kvm_abi.h"

.section .text.k4_start,"ax",@progbits
.global k4_start
.type k4_start,@function
k4_start:
    cli
    cld
    mov $K4_STACK_TOP, %esp
    pushq $2                             /* normalize RFLAGS: AC=DF=IF=TF=NT=0, IOPL=0 */
    popfq
    call k4_main
    ud2
.size k4_start, .-k4_start

/* Single-vCPU continuation and trap flag telemetry (kept on one hot cache line). */
.section .bss
.align 64
k4_saved_rsp: .zero 8
.global k4_trap_saved_rflags, k4_entry_rflags, k4_pf_error
k4_trap_saved_rflags: .zero 8
k4_entry_rflags: .zero 8
k4_pf_error: .zero 8

.section .text
.p2align 6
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

.p2align 6
.global k4_user_syscall, k4_unexpected_trap
k4_user_syscall:
    /* SYSCALL does not switch RSP; IA32_FMASK clears DF|AC before instruction 0.
     * Never dereference user RSP before restoring k4_saved_rsp, and do not run cld/clac
     * before capturing k4_entry_rflags so Witness 1 observes raw IA32_FMASK hardware state. */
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
    mov %r11, k4_trap_saved_rflags(%rip) /* hardware-saved Ring-3 RFLAGS for live AC/DF witness */
    mov %rax, %rsp
    pushfq
    popq %rax
    mov %rax, k4_entry_rflags(%rip)      /* raw CPL0 RFLAGS from IA32_FMASK before any cld/clac */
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
    cld
    clac
    mov $K4_STACK_TOP, %esp
    jmp k4_unexpected_trap

/* Every architectural exception (0..31) owns a dedicated IDT stub starting with unconditional cld; clac
 * because interrupt gates do not clear DF or AC (IA32_FMASK covers SYSCALL only). */
.macro k4_isr vector
.pushsection .rodata,"a",@progbits
    .quad k4_isr_\vector
.popsection
k4_isr_\vector:
    cld
    clac
.if (\vector != 8) && (\vector != 10) && (\vector != 11) && (\vector != 12) && (\vector != 13) && (\vector != 14) && (\vector != 17) && (\vector != 21) && (\vector != 29) && (\vector != 30)
    pushq $0
.endif
    pushq $\vector
    jmp k4_exc_common
.endm

.pushsection .rodata,"a",@progbits
.balign 8
.global k4_exception_vectors
k4_exception_vectors:
.popsection
.irp v,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
k4_isr \v
.endr

k4_exc_common:
    /* Stack layout: 0=vector, 8=error_code, 16=rip, 24=cs, 32=rflags, 40=rsp, 48=ss. */
    cmpq $0x23, 24(%rsp)                 /* saved CS must be Ring 3 */
    jne k4_unexpected_trap
    pushfq
    popq %rcx
    mov %rcx, k4_entry_rflags(%rip)      /* live CPL0 RFLAGS immediately after stub cld; clac */
    mov $0x10, %ecx
    mov %cx, %ds
    mov %cx, %es
    mov %cx, %ss
    mov 0(%rsp), %rax                    /* exception vector (0..31) */
    mov 8(%rsp), %rcx                    /* hardware error code (or synthetic 0) */
    mov %rcx, k4_pf_error(%rip)
    mov 16(%rsp), %rdx                   /* return {vector, RIP} in RAX:RDX */
    mov 32(%rsp), %rcx                   /* hardware-saved Ring-3 RFLAGS */
    mov %rcx, k4_trap_saved_rflags(%rip)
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
    cld
    clac
    mov $0x10, %ecx
    mov %cx, %ds
    mov %cx, %es
    mov %cx, %ss
    mov $K4_PML4, %ecx
    mov %rcx, %cr3
    mov $K4_STACK_TOP, %esp
    mov $0xff, %edi
    xor %esi, %esi
    call k4_fatal
    ud2

.section .note.GNU-stack,"",@progbits
