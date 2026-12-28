/* Loader: 16B-aligned stack, interrupts masked; see docs/alien-s.md. */
.section .text.start,"ax",@progbits
.global _start, afs_complete
.type _start,@function
_start:
.ifdef .Laudit_probe
    mov $41, %edi
    call afs_footprint_probe
    sub $42, %rax
    mov %eax, afs_result(%rip)
.else
    xor %eax, %eax
.endif
afs_complete:
    jmp afs_complete
.size _start, .-_start
