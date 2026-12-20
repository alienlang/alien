/* Hosted (POSIX) entry and I/O for the ml_mobile C test programs; see harness_io.h. */
#define _DEFAULT_SOURCE 1  /* MAP_ANONYMOUS on glibc */
#define _DARWIN_C_SOURCE 1 /* MAP_ANON on Apple platforms */
#define _POSIX_C_SOURCE 200809L
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>

#if !defined(MAP_ANONYMOUS) && defined(MAP_ANON)
#define MAP_ANONYMOUS MAP_ANON
#endif

#if defined(__linux__)
#include <sys/auxv.h>
#endif

#include "harness_io.h"

/* Large enough for every vector file the suites write (about 12 MB today). */
#define HX_FILE_MAX (64u << 20)
static char g_file[HX_FILE_MAX + 1];

void hx_puts(int fd, const char *s) {
    size_t n = hx_len(s), off = 0;
    while (off < n) {
        ssize_t w = write(fd, s + off, n - off);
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
    int fd = open(path, O_RDONLY);
    if (fd < 0) return -1;
    size_t len = 0;
    for (;;) {
        if (len == HX_FILE_MAX) {
            close(fd);
            return -1;
        }
        ssize_t r = read(fd, g_file + len, HX_FILE_MAX - len);
        if (r < 0) {
            close(fd);
            return -1;
        }
        if (r == 0) break;
        len += (size_t)r;
    }
    close(fd);
    g_file[len] = '\0';
    *out = g_file;
    return (long)len;
}

void *hx_guarded(size_t bytes) {
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) return 0;
    size_t pg = (size_t)page;
    if (bytes > ~(size_t)0 - 2 * pg) return 0;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    unsigned char *base = mmap(0, data + pg, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (base == MAP_FAILED) return 0;
    if (mprotect(base + data, pg, PROT_NONE) != 0) {
        munmap(base, data + pg);
        return 0;
    }
    return base + data - bytes;
}

void *hx_guarded_lead(size_t bytes) {
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) return 0;
    size_t pg = (size_t)page;
    if (bytes > ~(size_t)0 - 2 * pg) return 0;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    unsigned char *base = mmap(0, pg + data, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (base == MAP_FAILED) return 0;
    if (mprotect(base, pg, PROT_NONE) != 0) {
        munmap(base, pg + data);
        return 0;
    }
    return base + pg;
}

void *hx_alloc_untyped(size_t bytes) {
    return hx_guarded(bytes);
}

unsigned long hx_getauxval(unsigned long type) {
#if defined(__linux__)
    return getauxval(type);
#else
    (void)type;
    return 0;
#endif
}

#ifndef AMPK_HOSTED_NO_MAIN
int main(int argc, char **argv) {
    return hx_main(argc, argv);
}
#endif
