/* Identity-linked freestanding ELF. Keep both discovery headers in the first 32 KiB. */
OUTPUT_FORMAT(elf64-x86-64)
ENTRY(boot32)
PHDRS {
    text PT_LOAD FLAGS(5);
    note PT_NOTE FLAGS(4);
    ro PT_LOAD FLAGS(4);
    data PT_LOAD FLAGS(6);
    cold PT_LOAD FLAGS(6);
    leaves PT_LOAD FLAGS(5);
}
SECTIONS {
    . = 0x100000;
    __kernel_text_start = .;
    .multiboot2 : { KEEP(*(.multiboot2)) } :text
    .note.Xen : { KEEP(*(.note.Xen)) } :text :note
    .text : { *(.text .text.*) } :text
    . = ALIGN(4096);
    __kernel_text_end = .;
    .rodata : { KEEP(*user-images.o(.rodata)) *(.rodata .rodata.*) } :ro
    ASSERT(((elf_kv | elf_mover | elf_rogue) & 15) == 0, "misaligned embedded user ELF")
    ASSERT(elf_kv < elf_kv_end && elf_kv_end <= elf_mover && elf_mover < elf_mover_end &&
           elf_mover_end <= elf_rogue && elf_rogue < elf_rogue_end && elf_rogue_end <= .,
           "overlapping or empty user ELF")
    . = ALIGN(4096);
    __kernel_ro_end = .;
    .data : { *(.data .data.*) } :data
    .bss (NOLOAD) : {
        . = ALIGN(4096);
        *(EXCLUDE_FILE (*user-domain.o) .bss .bss.? .bss.?? .bss.??? .bss.[!c]* .bss.c[!o]* .bss.co[!l]* .bss.col[!d]* .bss.cold?* COMMON)
        /* Pack the process records into the tail of the last warm page. */
        . = ALIGN(16);
        __ud_hot = .;
        *user-domain.o(.bss)
        ASSERT(ud_proc == __ud_hot && ud_owners == ud_proc + 1920 && . == ud_owners + 64,
               "invalid process or owner array");
        . = ALIGN(4096);
        __hot_bss_end = .;
    } :data
    .bss.cold (NOLOAD) : {
        __cold_bss_start = .;
        *user-domain.o(.bss.cold)
        ASSERT(ud_table == __cold_bss_start && (ud_table & 4095) == 0 && . == ud_table + 65536,
               "invalid per-domain page tables");
        *(.bss.cold)
        . = ALIGN(4096);
        __bss_end = .;
    } :cold
    ASSERT(__hot_bss_end == __cold_bss_start, "gap between hot and cold BSS")
    ASSERT(__hot_bss_end - __kernel_ro_end <= 98304, "hot RW segment exceeds 96 KiB warm slot budget")
    ASSERT(__bss_end > __cold_bss_start, ".bss.cold unexpectedly empty or absorbed into .bss")
    ASSERT(__bss_end <= 0x400000, "bootstrap data overlaps Alien-S leaves")
    /* Match the original VMA used to resolve the verified machine-code blob. */
    ASSERT(__alien_leaves_vma == 0x4000b0 || __alien_leaves_vma == 0x4000c0, "unexpected Alien-S leaves VMA")
    .alien.leaves __alien_leaves_vma : { *(.alien.leaves) . = ALIGN(16); *(.alien.isa) } :leaves
    __alien_leaves_end = .;
    ASSERT(__alien_leaves_end <= 0x7fe000, "Alien-S leaves overlap high warm witness pages [0x7fe000, 0x800000)")
    __image_end = .;        /* kernel_main requires boot RAM to cover [0x100000, here). */
    ASSERT(. <= 0x800000, "guest image exceeds minimum RAM")
    /DISCARD/ : { *(.comment .eh_frame* .note.GNU-stack .note.gnu.build-id .note.gnu.property) }
}
