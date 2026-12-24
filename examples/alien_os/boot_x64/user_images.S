/* Only fixed, position-independent Ring-3 fault images need exact instruction
 * boundaries. boot_ud_emit.aln packages the standalone ELF programs. */
.global probe_pf, probe_gp, probe_ud, probe_end
probe_pf:
    mov 0x100000, %rax       /* Real U/S protection fault on present kernel memory. */
    ud2
probe_gp:
    cli                      /* A privileged instruction from CPL 3, with IOPL=0. */
    ud2
probe_ud:
    ud2
probe_end:
