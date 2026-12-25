/* AArch64 Linux startup and C ABI adapters for rt_nolibc.aln and rt_freestanding_mem.aln. */
#define HX_FREESTANDING_IMPL
#include "harness_io.h"

static uint8_t g_file[(64u << 20) + 1];
static const unsigned long *g_auxv;
extern int64_t hx_write(int64_t, const uint8_t *);
extern int64_t hx_read_into(const uint8_t *, uint8_t *, int64_t);
extern void *hx_map(int64_t, int64_t, int64_t);
extern int64_t hx_unmap(void *, int64_t, int64_t, int64_t);

/* The CPU detector reads HWCAP/HWCAP2; Alien --lib also needs the real page size. */
unsigned long getauxval(unsigned long type) {
    for (const unsigned long *p = g_auxv; p && p[0]; p += 2) if (p[0] == type) return p[1];
    return 0;
}
int getpagesize(void) {
    unsigned long pg = getauxval(6);
    return pg ? (int)pg : 4096;
}
void hx_puts(int fd, const char *s) { hx_write(fd, (const uint8_t *)s); }
int64_t hx_read_file(const char *path, char **out) {
    int64_t n = hx_read_into((const uint8_t *)path, g_file, sizeof g_file - 1);
    if (n >= 0) *out = (char *)g_file;
    return n;
}
void *hx_guarded(uint64_t n) { return hx_map(n, getpagesize(), 0); }
void *hx_guarded_lead(uint64_t n) { return hx_map(n, getpagesize(), 1); }
void *hx_alloc_untyped(size_t n) { return hx_guarded(n); }
void hx_guarded_free(void *p, uint64_t n, int lead) { hx_unmap(p, n, getpagesize(), lead != 0); }
void *hx_buf_alloc(uint32_t n) { return hx_map(n, getpagesize(), -1); }
void hx_buf_free(void *p, uint32_t n) { hx_unmap(p, n, getpagesize(), -1); }

#if defined(AMPK_GUARD_BRIDGE)
const void *hx_scalar_tier(void) { return &ampk_tier_scalar; }
#endif

/* ENOSYS triggers the Alien stack-limit fallback rather than inventing a stack base. */
unsigned long pthread_self(void) { return 1ul; }
int pthread_getattr_np(unsigned long t, void *a) { (void)t; (void)a; return 38; }
int pthread_attr_getstack(void *a, void **addr, size_t *sz) { (void)a; return addr && sz ? 38 : 22; }
int pthread_attr_destroy(void *a) { (void)a; return 0; }

/* Initial stack: argc, argv[], NULL, envp[], NULL, auxv[]. */
extern int main(int argc, char **argv, char **envp);
__attribute__((used)) static void hx_cstart(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1), **envp = argv + argc + 1, **end = envp;
    while (*end) end++;
    g_auxv = (const unsigned long *)(end + 1);
    register long rc __asm__("x0") = main(argc, argv, envp);
    __asm__ __volatile__("mov x8, #93\n  svc #0" :: "r"(rc) : "x8", "memory");
    __builtin_unreachable();
}
__asm__(".text\n.global _start\n_start:\n  mov x0, sp\n  b hx_cstart\n");
