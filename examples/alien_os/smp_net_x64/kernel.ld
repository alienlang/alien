/* Identity-linked freestanding SMP guest. The AP trampoline is its own segment at the SIPI page. */
OUTPUT_FORMAT(elf64-x86-64)
ENTRY(boot32)
PHDRS {
    tramp PT_LOAD FLAGS(5);
    text PT_LOAD FLAGS(5);
    note PT_NOTE FLAGS(4);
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
    .text : { *(.text.boot) *(.text .text.*) } :text
    . = ALIGN(4096);
    .user_text : { __user_text_start = .; KEEP(*(.user_text)) __user_text_end = .; } :text
    . = ALIGN(4096);   /* the Ring-3 code page never shares a frame with kernel .rodata */
    __kernel_text_end = .;
    .rodata : { *(.rodata .rodata.*) } :text
    . = ALIGN(4096);
    __kernel_ro_end = .;
    ASSERT(__kernel_ro_end <= 0x200000, "kernel text and rodata exceed kernel_pt0 2 MiB W^X window")
    .data : { *(.data .data.*) } :data
    .bss (NOLOAD) : {
        . = ALIGN(4096);
        *(.bss .bss.* COMMON)
        . = ALIGN(4096);
        __bss_end = .;
    } :data
    /* The 32-bit clear spans exactly the four Typed Alien-S page tables. Check the
       actual linked offsets, not just the alignment requested by each declaration. */
    ASSERT((kernel_pml4 & 4095) == 0 && kernel_pdpt == kernel_pml4 + 4096 &&
           kernel_pd == kernel_pdpt + 4096 && kernel_pd_mmio == kernel_pd + 4096,
           "bootstrap page tables must be contiguous and page aligned")
    bsp_boot_stack_top = bsp_boot_stack + 1024;
    ap_boot_stack_top = ap_boot_stack + 1024;
    kstack_top0 = kstacks + 16384;
    ASSERT(bsp_boot_stack == kernel_pd_mmio + 4096 && ap_boot_stack == bsp_boot_stack_top &&
           boot_info == ap_boot_stack_top && kstacks == kernel_pml4 + 5 * 4096 &&
           sk_kernel_pt0 == kstacks + 4 * 16384, "unexpected bootstrap or kernel stack layout")
    ASSERT((sk_percpu & 63) == 0 && sk_mbox - sk_percpu == 4 * 192 && sk_tss - sk_mbox == 512 &&
           sk_kmem - sk_tss == 4 * 104 && sk_kout - sk_idt == 256 * 16 && sk_idt - sk_st == 8192,
           "Ring-0 storage disagrees with guest ABI strides")
    ASSERT(__bss_end <= 0x400000, "kernel data overlaps the Alien-S leaves")
    ASSERT(__alien_leaves_vma == 0x4000b0 || __alien_leaves_vma == 0x4000c0, "unexpected Alien-S leaves VMA")
    .alien.leaves __alien_leaves_vma : { *(.alien.leaves) . = ALIGN(16); *(.alien.isa) } :leaves
    __alien_leaves_end = .;
    ASSERT(__alien_leaves_end <= 0x600000, "Alien-S leaves exceed kernel_pt2 2 MiB W^X window")
    __image_end = .;
    ASSERT(. <= 0x1000000, "guest image overlaps the domain pool")
    /DISCARD/ : { *(.comment .eh_frame* .note.GNU-stack .note.gnu.build-id .note.gnu.property) }
}
