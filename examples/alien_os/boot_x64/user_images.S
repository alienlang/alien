/* Embed the exact standalone ELFs, including their program header tables. */
.section .user.elf,"a",@progbits
.balign 16
.global elf_kv, elf_kv_end, elf_mover, elf_mover_end, elf_rogue, elf_rogue_end
elf_kv: .incbin "kv-svc.elf"
elf_kv_end:
.balign 16
elf_mover: .incbin "mover-worker.elf"
elf_mover_end:
.balign 16
elf_rogue: .incbin "rogue-fault.elf"
elf_rogue_end:
.section .note.GNU-stack,"",@progbits
