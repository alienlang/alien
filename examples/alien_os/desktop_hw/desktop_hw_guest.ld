/* examples/alien_os/desktop_hw/desktop_hw_guest.ld -- Bare-metal 64-bit KVM guest linker script */
ENTRY(_start)
SECTIONS {
    . = 0x00100000;
    __kernel_text_start = .;
    .text : {
        *(.text.boot)
        *(.text .text.*)
    }
    __kernel_text_end = .;
    .rodata : ALIGN(4096) {
        *(.rodata .rodata.*)
    }
    .data : ALIGN(4096) {
        *(.data .data.*)
    }
    .bss : ALIGN(4096) {
        __bss_start = .;
        *(.bss .bss.* COMMON)
        __bss_end = .;
    }
    /* Dedicated page-aligned Ring-3 app code section (strictly separate from Ring-0 pages). */
    . = 0x00400000;
    .user_text : ALIGN(4096) {
        __user_text_start = .;
        *(.user_text .user_text.*)
        . = ALIGN(4096);
        __user_text_end = .;
    }
    /DISCARD/ : {
        *(.comment)
        *(.eh_frame)
        *(.note.*)
    }
}
