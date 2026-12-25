/* Static userspace: no interpreter, relocations, runtime, or implicit stack mapping. */
OUTPUT_FORMAT(elf64-x86-64)
ENTRY(user_entry)
PHDRS {
    instructions PT_LOAD FLAGS(5);
    state PT_LOAD FLAGS(6);
}
SECTIONS {
    . = 0x40000000;
    .text : { *(.text .text.*) *(.user.leaves) *(.rodata .rodata.*) } :instructions
    ASSERT(user_entry == 0x40000000 && . <= 0x40008000, "invalid user text window")
    .request 0x40008000 (NOLOAD) : { KEEP(*(.bss.request)) } :state
    ASSERT(SIZEOF(.request) == (DEFINED(request) ? 320 : 0), "invalid service mailbox size")
    ASSERT(DEFINED(request) ? request == 0x40008000 : 1, "service mailbox moved")
    . = 0x40009000;
    .data : { *(.data .data.*) } :state
    .bss : { *(.bss .bss.* COMMON) } :state
    ASSERT(. <= 0x40010000, "user data overlaps moved-page slot")
    /DISCARD/ : { *(.comment .eh_frame* .note*) }
}
