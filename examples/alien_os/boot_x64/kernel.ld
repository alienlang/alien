/* Identity-linked freestanding ELF. Keep both discovery headers in the first 32 KiB. */
OUTPUT_FORMAT(elf64-x86-64)
ENTRY(boot32)
PHDRS {
    text PT_LOAD FLAGS(5);
    note PT_NOTE FLAGS(4);
    data PT_LOAD FLAGS(6);
    leaves PT_LOAD FLAGS(5);
}
SECTIONS {
    . = 0x100000;
    .multiboot2 : { KEEP(*(.multiboot2)) } :text
    .note.Xen : { KEEP(*(.note.Xen)) } :text :note
    .text : { *(.text .text.*) } :text
    .rodata : { *(.rodata .rodata.*) } :text
    . = ALIGN(4096);
    .data : { *(.data .data.*) } :data
    .bss (NOLOAD) : {
        . = ALIGN(4096);
        *(.bss .bss.* COMMON)
        . = ALIGN(4096);
        __bss_end = .;
    } :data
    ASSERT(__bss_end <= 0x400000, "bootstrap data overlaps Alien-S leaves")
    .alien.leaves 0x4000b0 : { *(.alien.leaves) } :leaves
    __image_end = .;        /* kernel_main requires boot RAM to cover [0x100000, here). */
    ASSERT(. <= 0x800000, "guest image exceeds minimum RAM")
    /DISCARD/ : { *(.comment .eh_frame* .note.GNU-stack .note.gnu.build-id .note.gnu.property) }
}
