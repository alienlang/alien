/* Preserve the kernel-assigned role in RDI. CALL supplies the SysV return slot. */
.section .text.start,"ax",@progbits
.global user_entry
user_entry:
    call user_main
    ud2
.section .note.GNU-stack,"",@progbits
