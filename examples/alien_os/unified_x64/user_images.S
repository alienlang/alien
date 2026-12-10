/* The in-memory image table of SYS_DOMAIN_SPAWN: the bench ELF, embedded verbatim with its headers. */
.section .rodata
.balign 16
.global img_bench, img_bench_end
img_bench: .incbin "bench.elf"
img_bench_end:
.section .note.GNU-stack,"",@progbits
