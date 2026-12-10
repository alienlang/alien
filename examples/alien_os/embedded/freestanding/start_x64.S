/* The loader enters with a 16-byte-aligned stack and interrupts masked. */
.section .text.start,"ax",@progbits
.global _start, afs_complete
.type _start,@function
_start:
.ifdef .Laudit_probe
    mov $41, %edi
    call xfn_footprint_probe
    sub $42, %rax
    mov %eax, afs_result(%rip)
.else
    xor %eax, %eax
.endif
afs_complete:
    jmp afs_complete
.size _start, .-_start

.include "result.inc"
