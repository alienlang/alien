/* examples/alien_os/boot_stage1/stage1_kvm_guest.ld
 * Bare-metal Stage 1 + verified kernel allowlist memory map for /dev/kvm:
 *   0x010000 .. 0x04FFFF : Stage 1 code + Alien Typed-S leaves + rodata/data/bss
 *   0x050000 .. 0x08FFFF : Stage 1 scratch RAM + poisoned secret-salt pages + bump arena + Stage 1 stack (256 KiB, scrubbed!)
 *   0x100000 .. 0x17FFFF : Allowlist #1: Verified Kernel (.kernel, .kernel.trampoline) + Kernel stack (0x17F000)
 *   0x180000 .. 0x180FFF : Allowlist #3: BootHandoff B.13 (4 KiB)
 *   0x181000 .. 0x181FFF : Allowlist #4: Secret page AOSSEC1 (4 KiB)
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
    .data   : ALIGN(16) { *(.data .data.*) }
    .bss    : ALIGN(16) {
        __bss_start = .;
        *(.bss .bss.* COMMON)
        __bss_end = .;
    }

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
