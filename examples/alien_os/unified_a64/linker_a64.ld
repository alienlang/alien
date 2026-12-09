/* examples/alien_os/unified_a64/linker_a64.ld -- Freestanding EL1 AArch64 kernel linker script.
 * Maps kernel VA at TTBR1_EL1 base 0xffff000040000000 with PA LMA at 0x40000000 (QEMU virt RAM). */
ENTRY(_start)

SECTIONS {
  . = 0xffff000040000000;

  .text ALIGN(4096) : AT(ADDR(.text) - 0xffff000000000000) {
    *(.text.boot)
    *(.text .text.*)
  }

  .rodata ALIGN(4096) : AT(ADDR(.rodata) - 0xffff000000000000) {
    *(.rodata .rodata.*)
  }

  .data ALIGN(4096) : AT(ADDR(.data) - 0xffff000000000000) {
    *(.data .data.*)
  }

  .bss ALIGN(4096) : AT(ADDR(.bss) - 0xffff000000000000) {
    *(.bss .bss.*)
    *(COMMON)
    . = ALIGN(4096);
    . += 65536;
    __el1_stack_top = .;
  }
}
