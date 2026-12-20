/* Freestanding AArch64 Linux entry and I/O for ml_mobile C (`hx_main`) and compiled Alien (`main`) tests,
 * so the tiers run under qemu-aarch64 without a sysroot (built with -ffreestanding -nostdlib -static); see harness_io.h. */
#include "harness_io.h"

#define HX_FILE_MAX (64u << 20)
static char g_file[HX_FILE_MAX + 1];
static const unsigned long *g_auxv;

static long sys3(long n, long a, long b, long c) {
    register long x8 __asm__("x8") = n;
    register long x0 __asm__("x0") = a;
    register long x1 __asm__("x1") = b;
    register long x2 __asm__("x2") = c;
    __asm__ __volatile__("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
    return x0;
}

static long sys4(long n, long a, long b, long c, long d) {
    register long x8 __asm__("x8") = n;
    register long x0 __asm__("x0") = a;
    register long x1 __asm__("x1") = b;
    register long x2 __asm__("x2") = c;
    register long x3 __asm__("x3") = d;
    __asm__ __volatile__("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3) : "memory");
    return x0;
}

/* The compiler may emit calls to these four even in freestanding code. */
void *memcpy(void *d, const void *s, size_t n) {
    unsigned char *dp = d;
    const unsigned char *sp = s;
    while (n--) *dp++ = *sp++;
    return d;
}

void *memmove(void *d, const void *s, size_t n) {
    unsigned char *dp = d;
    const unsigned char *sp = s;
    if ((uintptr_t)dp < (uintptr_t)sp) {
        while (n--) *dp++ = *sp++;
    } else {
        while (n--) dp[n] = sp[n];
    }
    return d;
}

void *memset(void *d, int v, size_t n) {
    unsigned char *dp = d;
    while (n--) *dp++ = (unsigned char)v;
    return d;
}

int memcmp(const void *a, const void *b, size_t n) {
    const unsigned char *x = a, *y = b;
    for (size_t i = 0; i < n; i++) {
        if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
    }
    return 0;
}

void hx_puts(int fd, const char *s) {
    size_t n = hx_len(s), off = 0;
    while (off < n) {
        long w = sys3(64, fd, (long)(s + off), (long)(n - off));
        if (w <= 0) return;
        off += (size_t)w;
    }
}

void hx_put_dec(int fd, uint64_t v) {
    char b[24];
    int i = 23;
    b[i] = '\0';
    do {
        b[--i] = (char)('0' + (int)(v % 10u));
        v /= 10u;
    } while (v != 0 && i > 0);
    hx_puts(fd, b + i);
}

void hx_put_hex32(int fd, uint32_t v) {
    char b[9];
    for (int i = 7; i >= 0; i--) {
        b[i] = "0123456789abcdef"[v & 15u];
        v >>= 4;
    }
    b[8] = '\0';
    hx_puts(fd, b);
}

long hx_read_file(const char *path, char **out) {
    long fd = sys4(56, -100, (long)path, 0, 0); /* openat(AT_FDCWD, path, O_RDONLY) */
    if (fd < 0) return -1;
    size_t len = 0;
    for (;;) {
        if (len == HX_FILE_MAX) {
            sys3(57, fd, 0, 0);
            return -1;
        }
        long r = sys3(63, fd, (long)(g_file + len), (long)(HX_FILE_MAX - len));
        if (r < 0) {
            sys3(57, fd, 0, 0);
            return -1;
        }
        if (r == 0) break;
        len += (size_t)r;
    }
    sys3(57, fd, 0, 0);
    g_file[len] = '\0';
    *out = g_file;
    return (long)len;
}

static long sys6(long n, long a, long b, long c, long d, long e, long f) {
    register long x8 __asm__("x8") = n;
    register long x0 __asm__("x0") = a;
    register long x1 __asm__("x1") = b;
    register long x2 __asm__("x2") = c;
    register long x3 __asm__("x3") = d;
    register long x4 __asm__("x4") = e;
    register long x5 __asm__("x5") = f;
    __asm__ __volatile__("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5) : "memory");
    return x0;
}

unsigned long hx_getauxval(unsigned long type);

void *hx_guarded(size_t bytes) {
    size_t pg = (size_t)hx_getauxval(6); /* AT_PAGESZ */
    if (pg == 0) pg = 4096;
    if (bytes > ~(size_t)0 - 2 * pg) return 0;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    /* mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0), then mprotect the last page. */
    long base = sys6(222, 0, (long)(data + pg), 3, 0x22, -1, 0);
    if (base < 0 && base > -4096) return 0;
    if (sys3(226, base + (long)data, (long)pg, 0) != 0) {
        sys3(215, base, (long)(data + pg), 0); /* munmap */
        return 0;
    }
    return (unsigned char *)base + data - bytes;
}

void *hx_guarded_lead(size_t bytes) {
    size_t pg = (size_t)hx_getauxval(6); /* AT_PAGESZ */
    if (pg == 0) pg = 4096;
    if (bytes > ~(size_t)0 - 2 * pg) return 0;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    /* mmap the guard page and the data, then mprotect the first page. */
    long base = sys6(222, 0, (long)(pg + data), 3, 0x22, -1, 0);
    if (base < 0 && base > -4096) return 0;
    if (sys3(226, base, (long)pg, 0) != 0) {
        sys3(215, base, (long)(pg + data), 0); /* munmap */
        return 0;
    }
    return (unsigned char *)base + pg;
}

void *hx_alloc_untyped(size_t bytes) {
    return hx_guarded(bytes);
}

unsigned long hx_getauxval(unsigned long type) {
    for (const unsigned long *p = g_auxv; p != 0 && p[0] != 0; p += 2) {
        if (p[0] == type) return p[1];
    }
    return 0;
}

/* The libc entry ext/ml_mobile/ampk_cpu.c calls for CPU features on Linux. */
unsigned long getauxval(unsigned long type) {
    return hx_getauxval(type);
}

/* The POSIX page-size entry Alien --lib objects call via rt_lib_eb_pagesz. */
int getpagesize(void) {
    unsigned long pg = hx_getauxval(6); /* AT_PAGESZ */
    return pg != 0 ? (int)pg : 4096;
}

#if defined(AMPK_NOLIBC_ALIEN_MAIN)
/* Freestanding AArch64 compiled Alien binaries call main(argc, argv, envp) and link 4 pthread stack-query
 * symbols from rt_pal_stack_limit_raw. On Linux main threads rt_pal_stack_limit_raw queries prlimit64 + auxv
 * directly; returning ENOSYS (38) avoids fabricating an unverified stack base and lets it use its safe fallback. */
extern int main(int argc, char **argv, char **envp);
unsigned long pthread_self(void);
int pthread_getattr_np(unsigned long t, void *a);
int pthread_attr_getstack(void *a, void **addr, size_t *sz);
int pthread_attr_destroy(void *a);

unsigned long pthread_self(void) { return 1ul; }
int pthread_getattr_np(unsigned long t, void *a) { (void)t; (void)a; return 38; }
int pthread_attr_getstack(void *a, void **addr, size_t *sz) {
    (void)a;
    if (!addr || !sz) return 22;
    return 38;
}
int pthread_attr_destroy(void *a) { (void)a; return 0; }
#endif

/* Called from _start with the initial stack pointer: argc, argv[], NULL, envp[], NULL, auxv[]. */
void hx_cstart(long *sp);

__attribute__((used)) void hx_cstart(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1);
    char **envp0 = argv + argc + 1;
    char **envp = envp0;
    while (*envp) envp++;
    g_auxv = (const unsigned long *)(envp + 1);
#if defined(AMPK_NOLIBC_ALIEN_MAIN)
    int rc = main(argc, argv, envp0);
#else
    int rc = hx_main(argc, argv);
#endif
    sys3(93, rc, 0, 0);
    for (;;) {
    }
}

__asm__(".text\n.global _start\n_start:\n  mov x0, sp\n  b hx_cstart\n");
