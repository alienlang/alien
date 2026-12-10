/* examples/alien_os/unified_a64/linker_a64.ld -- Freestanding EL1 AArch64 kernel linker script.
 * Maps kernel VA at TTBR1_EL1 base 0xffff000040000000 with PA LMA at 0x40000000 (QEMU virt RAM)
 * and exports 4 KiB-aligned RX / RO-NX / RW-NX section boundaries for strict W^X TTBR1_EL1 mapping. */
ENTRY(_start)

SECTIONS {
  . = 0xffff000040000000;

  __kernel_text_start = .;
  .text ALIGN(4096) : AT(ADDR(.text) - 0xffff000000000000) {
    *(.text.boot)
    *(.text .text.*)
  }
  . = ALIGN(4096);
  __kernel_text_end = .;

  __kernel_rodata_start = .;
  .rodata ALIGN(4096) : AT(ADDR(.rodata) - 0xffff000000000000) {
    *(.rodata .rodata.*)
  }
  . = ALIGN(4096);
  __kernel_rodata_end = .;

  __kernel_rw_start = .;
  .data ALIGN(4096) : AT(ADDR(.data) - 0xffff000000000000) {
    *(.data .data.*)
  }

  .bss ALIGN(4096) : AT(ADDR(.bss) - 0xffff000000000000) {
    __bss_start = .;
    *(.bss.boot_pt)
    *(.bss .bss.*)
    *(COMMON)
    . = ALIGN(8);
    __bss_end = .;
    . = ALIGN(4096);
    __el1_stacks_base = .;
    . += 65536; /* A64_MAX_CPUS (4) * 16384 B per-CPU EL1 stacks */
    __el1_stack_top = .;
  }
  . = ALIGN(4096);
  __kernel_rw_end = .;
  __kernel_pa_start = __kernel_text_start - 0xffff000000000000;
  __kernel_pa_end = __kernel_rw_end - 0xffff000000000000;
}
