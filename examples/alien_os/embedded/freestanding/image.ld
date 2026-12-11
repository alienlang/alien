ENTRY(_start)
PHDRS
{
  code PT_LOAD FLAGS(5);
  constants PT_LOAD FLAGS(4);
  writable PT_LOAD FLAGS(6);
  stack PT_LOAD FLAGS(6);
}
SECTIONS
{
  . = image_base;
  .text : { KEEP(*(.text.start)) KEEP(*(.text.afs_leaves)) } :code
  . = ALIGN(4096);
  .rodata : { KEEP(*(.rodata.afs)) } :constants
  . = ALIGN(4096);
  .data : { KEEP(*(.data.afs)) } :writable
  .bss (NOLOAD) : { KEEP(*(.bss.afs)) } :writable
  . = ALIGN(4096) + 4096;
  .stack (NOLOAD) : {
    stack_bottom = .;
    . += 4096;
    stack_top = .;
  } :stack
  ASSERT(stack_top + 4096 <= image_base + 0x02000000, "image exceeds load window")
  /DISCARD/ : { *(.note.GNU-stack) *(.note.gnu.property) *(.comment) }
}
