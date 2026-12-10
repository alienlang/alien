/* examples/alien_os/unified_a64/user_a64.ld -- Static EM_AARCH64 EL0 Capstone service linker script.
 * Maps strict W^X PT_LOAD segments inside [0x00400000, 0x00500000) with page-congruent offsets
 * (p_offset & 4095 == p_vaddr & 4095 == 0) passing elf_hdr_check_a64 and <= 64 pages total. */
OUTPUT_FORMAT("elf64-littleaarch64")
OUTPUT_ARCH(aarch64)
ENTRY(_start)

PHDRS {
  text   PT_LOAD FLAGS(5); /* PF_R | PF_X */
  rodata PT_LOAD FLAGS(4); /* PF_R */
  data   PT_LOAD FLAGS(6); /* PF_R | PF_W */
}

SECTIONS {
  . = 0x00400000;

  .text ALIGN(4096) : {
    *(.text.start)
    *(.text .text.*)
  } :text

  . = ALIGN(4096);
  .rodata ALIGN(4096) : {
    *(.rodata .rodata.*)
  } :rodata

  . = ALIGN(4096);
  .data ALIGN(4096) : {
    *(.data.ctrl)
    *(.data .data.*)
  } :data

  .bss ALIGN(16) : {
    *(.bss .bss.* COMMON)
  } :data

  ASSERT(. <= 0x00500000, "EL0 service image exceeds [0x00400000, 0x00500000) window")
  /DISCARD/ : { *(.comment .eh_frame* .note*) }
}
