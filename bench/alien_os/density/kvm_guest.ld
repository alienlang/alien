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
    /* Entry and exception stubs, and at K4_LINK the table of image addresses that the supervisor reads. */
    .k4_boot : {
        KEEP(*(.text.k4_start))
        KEEP(*(.k4_trap))
        . = 0x800;
        KEEP(*(.k4_link))
    } :text

    /* Fixed guest-physical address so the host can verify the target without
     * relying on guest metadata (K4_USER_CODE_PAGE in kvm_abi.aln). */
    .k4_user 0x11000 : ALIGN(4096) {
        k4_user_page = .;
        KEEP(*(.k4_user.start))
        KEEP(*(.k4_user .k4_user.*))
        k4_user_end = .;
        . = ALIGN(4096);
    } :text

    .text : { *(.text .text.*) } :text
    .k4_typed : { KEEP(*(.k4_typed)) } :text
    .rodata : { *(.rodata .rodata.*) } :text
    .iplt : { *(.iplt) } :text
    . = ALIGN(4096);
    k4_text_end = .;

    .data : ALIGN(4096) { *(.data .data.*) } :data
    .got : { *(.got .got.plt .igot.plt) } :data
    .rela.dyn : { *(.rela .rela.*) } :data
    k4_image_end = .;
    .bss ALIGN(4096) (NOLOAD) : ALIGN(4096) {
        k4_bss_start = .;
        *(.bss .bss.* COMMON)
        k4_bss_end = .;
    } :data
    k4_bss_page_end = ALIGN(k4_bss_end, 4096);

    /* Host-only build metadata extracted via objcopy into host .rodata;
     * (INFO) keeps it out of kvm_guest.bin and out of guest RAM. */
    .k4_layout 0 (INFO) : {
        QUAD(0x4b344c41594f5554); /* K4_LAYOUT_MAGIC ("K4LAYOUT") */
        QUAD(3);                  /* K4_LAYOUT_VERSION */
        QUAD(k4_start);
        QUAD(k4_user_page);
        QUAD(k4_user_end);
        QUAD(k4_text_end);
        QUAD(k4_image_end);
        QUAD(k4_bss_start);
        QUAD(k4_bss_end);
        QUAD(k4_bss_page_end);
        QUAD(k4_user_syscall);
    } :NONE

    /DISCARD/ : { *(.comment .note.* .eh_frame .eh_frame.* .llvm_addrsig) }

    /* Link-time ascending region order contract:
     * domains (0x6000..0x8000) <= pt0 (0x8000..0x9000) < entry (0x10000) <
     * user (0x11000) < text_end <= image_end <= bss < samples (0x200000) <
     * responses (0x280000) < irq page (0x3df000) < stack (0x400000) <= heap (0x410000). */
    ASSERT(0x6000 + 0x2000 <= 0x8000 && 0x8000 + 0x1000 <= k4_start,
           "K4 domain roots and boot PT0 must precede guest entry")
    ASSERT(k4_start == 0x10000, "K4 entry must be at 0x10000")
    ASSERT(k4_user_page == 0x11000, "K4 user page must be at K4_USER_CODE_PAGE")
    ASSERT(k4_link == 0x10800, "K4 link table must be at K4_LINK")
    ASSERT(k4_user_start == k4_user_page, "K4 Ring-3 entry stub must be first in the user page")
    ASSERT(SIZEOF(.k4_typed) > 0, "K4 Typed Alien-S supervisor is missing")
    ASSERT(k4_user_end > k4_user_page && k4_user_end - k4_user_page <= 4096,
           "K4 user payload must fit in one nonempty page")
    ASSERT((k4_text_end & 4095) == 0 && k4_text_end >= k4_user_page + 4096 &&
           k4_text_end <= k4_image_end,
           "K4 W^X text end must be page-aligned between user page and image end")
    ASSERT(k4_image_end > k4_text_end,
           "K4 guest image must include writable data after page-aligned text")
    ASSERT(SIZEOF(.got) + SIZEOF(.iplt) + SIZEOF(.rela.dyn) == 0,
           "K4 guest must not use a GOT, PLT, or dynamic relocations")
    ASSERT((k4_bss_start & 4095) == 0 && k4_bss_start == ALIGN(k4_image_end, 4096),
           "K4 BSS must begin page-aligned immediately after guest image")
    ASSERT(k4_bss_end > k4_bss_start, "K4 BSS must be nonempty")
    ASSERT((k4_bss_page_end & 4095) == 0 && k4_bss_page_end >= k4_bss_end,
           "K4 BSS page end must be page-aligned")
    ASSERT(k4_bss_page_end <= 0x200000,
           "K4 page-aligned BSS exceeds the sample area boundary")
    ASSERT(0x200000 + 0x62000 <= 0x280000, "K4_SAMPLES must precede K4_RESPONSES")
    ASSERT(0x280000 + 0x62000 <= 0x3e0000 - 0x1000,
           "K4_RESPONSES must precede K4 IRQ stack page")
    ASSERT(0x3e0000 + 0x10000 <= 0x400000 - 0x10000 && 0x400000 + 0x10000 <= 0x410000,
           "K4 IRQ and supervisor stacks must stay ordered before heap")
    ASSERT(k4_user_syscall >= k4_user_page + 4096 && k4_user_syscall < k4_text_end,
           "K4 SYSCALL entry must lie inside verified supervisor text")
    ASSERT(SIZEOF(.k4_layout) == 88, "K4 host layout metadata size mismatch")
}

/* The user page runs at an alias, so forbid user-to-supervisor relocations. */
NOCROSSREFS_TO(.k4_boot .k4_user)
NOCROSSREFS_TO(.text .k4_user)
NOCROSSREFS_TO(.k4_typed .k4_user)
NOCROSSREFS_TO(.rodata .k4_user)
NOCROSSREFS_TO(.data .k4_user)
NOCROSSREFS_TO(.bss .k4_user)
