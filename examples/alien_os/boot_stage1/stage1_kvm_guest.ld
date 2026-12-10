/* examples/alien_os/boot_stage1/stage1_kvm_guest.ld
 * Bare-metal Stage 1 + verified kernel allowlist memory map for /dev/kvm:
 *   0x010000 .. 0x04FFFF : Stage 1 immutable code + Alien Typed-S leaves + rodata
 *   0x050000 .. 0x08FFFF : ALL Stage 1 writable RAM (256 KiB, 100% scrubbed by stage1_scrub_and_enter!):
 *                          .data + .bss (0x50000..0x50FFF), 64 KiB secret-salt scratch (0x51000..0x60FFF),
 *                          128 KiB instrumented bump arena (0x61000..0x80FFF), 56 KiB Stage-1 stack (0x81000..0x8F000)
 *   0x100000 .. 0x17FFFF : Allowlist #1: Verified Kernel (.kernel.entry @ 0x100000, .kernel.trampoline, .kernel) + stack (0x17F000)
 *   0x180000 .. 0x180FFF : Allowlist #3: Appendix B.13 BootHandoff (4 KiB)
 *   0x181000 .. 0x181FFF : Allowlist #4: Appendix B.13 Secret Page (4 KiB)
 *   0x182000 .. 0x18FFFF : Allowlist #2: Verified Init image stub (56 KiB)
 *   0x200000 .. 0x20FFFF : Boot media image (dual AOSC mirrors + release metadata)
 */
ENTRY(_start)
SECTIONS
{
    . = 0x10000;
    .text : {
        *(.text.entry)
        *(.text .text.*)
        *(.alien.bpk_s1)
    }
    .rodata : ALIGN(16) { *(.rodata .rodata.*) }

    /* Place ALL writable Stage-1 .data and .bss inside [0x50000, 0x90000) so stage1_scrub_and_enter wipes 100% of them! */
    . = 0x50000;
    __data_start = .;
    .data : ALIGN(16) { *(.data .data.*) }
    __data_end = .;
    .bss : ALIGN(16) {
        __bss_start = .;
        *(.bss .bss.* COMMON)
        __bss_end = .;
    }
    ASSERT(__bss_end <= 0x51000, "Stage-1 .data/.bss exceeds 4 KiB slot before S1_SALT_SCRATCH")

    . = 0x100000;
    __kernel_start = .;
    .kernel : ALIGN(4096) {
        *(.kernel.entry)
        *(.kernel.trampoline)
        *(.kernel .kernel.*)
    }
    __kernel_end = .;

    /DISCARD/ : { *(.eh_frame*) *(.comment) *(.note*) }
}
