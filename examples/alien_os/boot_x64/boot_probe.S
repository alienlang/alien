/* Linux process entry is not a SysV function call. */
.global _start
.text
_start:
    lea ready(%rip), %rdi
    call boot_probe
    ud2
.section .rodata
ready: .ascii "ready\n"
.section .note.GNU-stack,"",@progbits
