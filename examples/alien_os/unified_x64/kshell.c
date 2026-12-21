/* AlienOS unified x86-64 kernel: COM1 shell entrypoint delegating to the unified kernel trampoline
 * in kernel.c and MIR-verified Typed Alien-S leaves (capstone_kcore{,2,3,4,5,6}_leaves.aln). */
#include "kernel.h"

_Noreturn void shell_loop(void) {
    (void)kern_exec(18, 0, 0, 0, 0, 0, 0);
    for (;;) __asm__ volatile("cli; hlt");
}
