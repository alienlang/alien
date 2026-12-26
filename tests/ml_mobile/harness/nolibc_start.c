/* AArch64 Linux startup for the freestanding harnesses. rt_nolibc.aln and rt_freestanding_mem.aln supply libc. */
#define HX_FREESTANDING_IMPL
#include "harness_io.h"

extern int64_t hx_init_auxv(const uint64_t *), hx_exit(int64_t);
extern int main(int argc, char **argv, char **envp);

/* Initial stack: argc, argv[], NULL, envp[], NULL, auxv[]. */
__attribute__((used)) static void hx_cstart(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1), **envp = argv + argc + 1, **end = envp;
    while (*end) end++;
    hx_init_auxv((const uint64_t *)(end + 1));
    hx_exit(main(argc, argv, envp));
}
__asm__(".text\n.global _start\n_start:\n  mov x0, sp\n  b hx_cstart\n");
