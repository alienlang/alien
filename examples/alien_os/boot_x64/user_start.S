/* Initial RDI is the kernel-assigned role. Align the stack for freestanding C. */
.section .text.start,"ax",@progbits
.global user_entry
user_entry:
    call user_main
    ud2
.section .note.GNU-stack,"",@progbits
