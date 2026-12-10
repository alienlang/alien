/* examples/alien_os/desktop_hw/desktop_hw_guest.ld -- Bare-metal 64-bit KVM guest linker script */
ENTRY(_start)
SECTIONS {
    . = 0x00100000;
    .text : {
        *(.text.boot)
        *(.text .text.*)
    }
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
    /DISCARD/ : {
        *(.comment)
        *(.eh_frame)
        *(.note.*)
    }
}
