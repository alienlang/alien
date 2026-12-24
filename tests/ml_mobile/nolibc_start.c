/* Freestanding AArch64 Linux entry and I/O for compiled Pure-Alien ml_mobile tests under qemu-aarch64
 * (built with -ffreestanding -nostdlib -static); see harness_io.h. */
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

int64_t hx_read_file(const char *path, char **out) {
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
    return (int64_t)len;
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

static size_t hx_page_sz(void) {
    size_t pg = (size_t)hx_getauxval(6); /* AT_PAGESZ */
    return pg ? pg : 4096u;
}

static void *hx_guarded_impl(uint64_t bytes, int lead) {
    size_t pg = hx_page_sz();
    if (bytes > ~(size_t)0 - 2 * pg) return 0;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    /* mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0), then mprotect guard page. */
    long base = sys6(222, 0, (long)(data + pg), 3, 0x22, -1, 0);
    if (base < 0 && base > -4096) return 0;
    if (sys3(226, lead ? base : base + (long)data, (long)pg, 0) != 0) {
        sys3(215, base, (long)(data + pg), 0); /* munmap */
        return 0;
    }
    return lead ? (unsigned char *)base + pg : (unsigned char *)base + data - bytes;
}

void *hx_guarded(uint64_t bytes) { return hx_guarded_impl(bytes, 0); }
void *hx_guarded_lead(uint64_t bytes) { return hx_guarded_impl(bytes, 1); }
void *hx_alloc_untyped(size_t bytes) { return hx_guarded_impl(bytes, 0); }

void hx_guarded_free(void *ptr, uint64_t bytes, int lead) {
    if (!ptr) return;
    size_t pg = hx_page_sz();
    if (bytes > ~(size_t)0 - 2 * pg) return;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    unsigned char *base = lead ? (unsigned char *)ptr - pg : (unsigned char *)ptr - (data - bytes);
    sys3(215, (long)base, (long)(data + pg), 0); /* munmap */
}

void *hx_buf_alloc(uint32_t bytes) {
    size_t pg = hx_page_sz(), n = bytes ? (size_t)bytes : 1u;
    if (n > ~(size_t)0 - pg) return 0;
    long p = sys6(222, 0, (long)((n + pg - 1) / pg * pg), 3, 0x22, -1, 0);
    return (p < 0 && p > -4096) ? 0 : (void *)p;
}

void hx_buf_free(void *ptr, uint32_t bytes) {
    if (!ptr) return;
    size_t pg = hx_page_sz(), n = bytes ? (size_t)bytes : 1u;
    if (n <= ~(size_t)0 - pg) sys3(215, (long)ptr, (long)((n + pg - 1) / pg * pg), 0);
}

#if defined(AMPK_GUARD_BRIDGE)
const void *hx_scalar_tier(void);
const void *hx_scalar_tier(void) { return (const void *)&ampk_tier_scalar; }
#endif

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

extern int main(int argc, char **argv, char **envp);

/* Freestanding AArch64 compiled Alien objects link 4 pthread stack-query symbols from rt_pal_stack_limit_raw.
 * Returning ENOSYS (38) avoids fabricating an unverified stack base and lets rt_pal_stack_limit_raw use its fallback. */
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

/* Called from _start with the initial stack pointer: argc, argv[], NULL, envp[], NULL, auxv[]. */
void hx_cstart(long *sp);

__attribute__((used)) void hx_cstart(long *sp) {
    int argc = (int)sp[0];
    char **argv = (char **)(sp + 1);
    char **envp0 = argv + argc + 1;
    char **envp = envp0;
    while (*envp) envp++;
    g_auxv = (const unsigned long *)(envp + 1);
    int rc = main(argc, argv, envp0);
    sys3(93, rc, 0, 0);
    for (;;) {
    }
}

__asm__(".text\n.global _start\n_start:\n  mov x0, sp\n  b hx_cstart\n");
