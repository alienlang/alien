/* The loader enters with a 16-byte-aligned stack and interrupts masked. */
.section .text.start,"ax",%progbits
.global _start, afs_complete
.type _start,%function
_start:
.ifdef .Laudit_probe
    mov x0, #41
    bl xfn_footprint_probe
    sub x0, x0, #42
    adr x1, afs_result
    str w0, [x1]
.else
    mov x0, #0
.endif
afs_complete:
    b afs_complete
.size _start, .-_start

.include "result.inc"
