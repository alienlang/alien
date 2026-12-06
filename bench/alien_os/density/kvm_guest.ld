/* Flat, identity-mapped K4 guest. The host loads the raw file at 0x10000. */
OUTPUT_FORMAT(elf64-x86-64)
OUTPUT_ARCH(i386:x86-64)
ENTRY(k4_start)

PHDRS {
    text PT_LOAD FLAGS(5); /* R+X */
    data PT_LOAD FLAGS(6); /* R+W */
}

SECTIONS {
    . = 0x10000;
    .k4_boot : { KEEP(*(.text.k4_start)) } :text

    /* Fixed guest-physical address so the host can verify the target without
     * relying on guest metadata (K4_USER_CODE_PAGE in kvm_abi.h). */
    .k4_user 0x11000 : ALIGN(4096) {
        k4_user_page = .;
        KEEP(*(.k4_user .k4_user.*))
        k4_user_end = .;
        . = ALIGN(4096);
    } :text

    .text : { *(.text .text.*) } :text
    .k4_typed : { KEEP(*(.k4_typed)) } :text
    .rodata : { *(.rodata .rodata.*) } :text
    .iplt : { *(.iplt) } :text

    .data : { *(.data .data.*) } :data
    .got : { *(.got .got.plt .igot.plt) } :data
    .rela.dyn : { *(.rela .rela.*) } :data
    .bss ALIGN(4096) (NOLOAD) : ALIGN(4096) {
        k4_bss_start = .;
        *(.bss .bss.* COMMON)
        k4_bss_end = .;
    } :data

    /DISCARD/ : { *(.comment .note.* .eh_frame .eh_frame.* .llvm_addrsig) }

    ASSERT(k4_start == 0x10000, "K4 entry must be at 0x10000")
    ASSERT(SIZEOF(.k4_typed) > 0, "K4 typed leaf image is missing")
    ASSERT(k4_user_end > k4_user_page && k4_user_end - k4_user_page <= 4096,
           "K4 user payload must fit in one nonempty page")
    ASSERT(SIZEOF(.got) + SIZEOF(.iplt) + SIZEOF(.rela.dyn) == 0,
           "K4 guest must not use a GOT, PLT, or dynamic relocations")
    ASSERT(k4_bss_end <= 0x200000, "K4 guest image or BSS exceeds the identity map")
}

/* The user page runs at an alias, so forbid user-to-supervisor relocations. */
NOCROSSREFS_TO(.k4_boot .k4_user)
NOCROSSREFS_TO(.text .k4_user)
NOCROSSREFS_TO(.k4_typed .k4_user)
NOCROSSREFS_TO(.rodata .k4_user)
NOCROSSREFS_TO(.data .k4_user)
NOCROSSREFS_TO(.bss .k4_user)
