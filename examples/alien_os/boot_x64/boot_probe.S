/* The Linux comparison arms all exec this same static, libc-free readiness probe. */
.global _start
.section .text
_start:
    mov $1, %eax
    mov $1, %edi
    lea ready(%rip), %rsi
    mov $6, %edx
    syscall
    cmp $6, %rax
    setne %dil
    movzbl %dil, %edi
    mov $60, %eax
    syscall
.section .rodata
ready: .ascii "ready\n"
.section .note.GNU-stack,"",@progbits
