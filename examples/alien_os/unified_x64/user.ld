/* Static Ring-3 programs: RX text, R rodata and RW data in separate PT_LOAD segments of the user ELF window;
 * the control page (.data.ctrl) is the first data page at U_CTRL. No interpreter, relocations or TLS. */
OUTPUT_FORMAT(elf64-x86-64)
ENTRY(user_entry)
PHDRS {
    text PT_LOAD FLAGS(5);
    rodata PT_LOAD FLAGS(4);
    data PT_LOAD FLAGS(6);
}
SECTIONS {
    . = 0x40000000;
    .text : { *(.text.start) *(.text .text.*) } :text
    . = ALIGN(4096);
    .rodata : { *(.rodata .rodata.*) } :rodata
    ASSERT(. <= 0x40080000, "user text and rodata overlap the control page")
    . = 0x40080000;
    .data : { KEEP(*(.data.ctrl)) *(.data .data.*) } :data
    .bss : { *(.bss .bss.* COMMON) } :data
    ASSERT(. <= 0x40100000, "user image exceeds the ELF window")
    /DISCARD/ : { *(.comment .eh_frame* .note*) }
}
