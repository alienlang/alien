/* Identity-linked unified kernel. The AP trampoline is its own segment at the SIPI page; text, rodata and
 * data are 4 KiB W^X pages below 4 MiB and the verified Alien-S leaves are RX pages at 4 MiB. */
OUTPUT_FORMAT(elf64-x86-64)
ENTRY(boot32)
PHDRS {
    tramp PT_LOAD FLAGS(5);
    text PT_LOAD FLAGS(5);
    note PT_NOTE FLAGS(4);
    rodata PT_LOAD FLAGS(4);
    data PT_LOAD FLAGS(6);
    leaves PT_LOAD FLAGS(5);
}
SECTIONS {
    . = 0x8000;
    .ap_tramp : { KEEP(*(.ap_tramp)) } :tramp
    ASSERT(. <= 0x9000, "AP trampoline exceeds its page")
    . = 0x100000;
    __kernel_text_start = .;
    .note.Xen : { KEEP(*(.note.Xen)) } :text :note
    .text : { *(.text.boot) *(.text) *(EXCLUDE_FILE(*mldsa65-leaf.x64.o) .text.*) } :text
    . = ALIGN(4096);
    __kernel_text_end = .;
    .rodata : { *(.rodata .rodata.*) } :rodata
    . = ALIGN(4096);
    __kernel_ro_end = .;
    ASSERT(__kernel_ro_end <= 0x200000, "kernel text and rodata exceed the first 2 MiB W^X window")
    . = 0x200000;
    .data : { *(.data .data.*) } :data
    .bss (NOLOAD) : {
        . = ALIGN(4096);
        *(.bss .bss.* COMMON)
        . = ALIGN(4096);
        __bss_end = .;
    } :data
    ASSERT(__bss_end <= 0x400000, "kernel data overlaps the Alien-S leaves")
    ASSERT(__alien_leaves_vma == 0x4000b0 || __alien_leaves_vma == 0x4000c0, "unexpected Alien-S leaves VMA")
    .alien.leaves __alien_leaves_vma : { *(.alien.leaves) . = ALIGN(16); *(.alien.isa) . = ALIGN(16); *(.alien.capstone) . = ALIGN(16); *(.alien.kern) . = ALIGN(32); *(.text.alien_mldsa65) } :leaves
    __alien_leaves_end = .;
    ASSERT(__alien_leaves_end <= 0x600000, "Alien-S leaves exceed their 2 MiB W^X window")
    __image_end = .;
    /DISCARD/ : { *(.comment .eh_frame* .note.GNU-stack .note.gnu.build-id .note.gnu.property) }
}
