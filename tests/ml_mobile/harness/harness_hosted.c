/* Hosted (POSIX) entry and I/O for the ml_mobile C test programs; see harness_io.h. */
#define _DEFAULT_SOURCE 1  /* MAP_ANONYMOUS on glibc */
#define _DARWIN_C_SOURCE 1 /* MAP_ANON on Apple platforms */
#define _POSIX_C_SOURCE 200809L
#include <fcntl.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <unistd.h>

#if !defined(MAP_ANONYMOUS) && defined(MAP_ANON)
#define MAP_ANONYMOUS MAP_ANON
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

int64_t hx_read_file(const char *path, char **out) {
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
    return (int64_t)len;
}

static void *hx_guarded_impl(uint64_t bytes, int lead) {
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) return 0;
    size_t pg = (size_t)page;
    if (bytes > ~(size_t)0 - 2 * pg) return 0;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    unsigned char *base = mmap(0, data + pg, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (base == MAP_FAILED) return 0;
    if (mprotect(lead ? base : base + data, pg, PROT_NONE) != 0) {
        munmap(base, data + pg);
        return 0;
    }
    return lead ? base + pg : base + data - bytes;
}

void *hx_guarded(uint64_t bytes) { return hx_guarded_impl(bytes, 0); }
void *hx_guarded_lead(uint64_t bytes) { return hx_guarded_impl(bytes, 1); }
void *hx_alloc_untyped(size_t bytes) { return hx_guarded_impl(bytes, 0); }

void hx_guarded_free(void *ptr, uint64_t bytes, int lead) {
    if (!ptr) return;
    long page = sysconf(_SC_PAGESIZE);
    if (page <= 0) return;
    size_t pg = (size_t)page;
    if (bytes > ~(size_t)0 - 2 * pg) return;
    size_t data = (bytes + pg - 1) / pg * pg;
    if (data == 0) data = pg;
    unsigned char *base = lead ? (unsigned char *)ptr - pg : (unsigned char *)ptr - (data - bytes);
    munmap(base, data + pg);
}

void *hx_buf_alloc(uint32_t bytes) { return calloc(1u, bytes ? (size_t)bytes : 1u); }
void hx_buf_free(void *ptr, uint32_t bytes) { (void)bytes; free(ptr); }

#if defined(AMPK_GUARD_BRIDGE)
const void *hx_scalar_tier(void);
const void *hx_scalar_tier(void) { return (const void *)&ampk_tier_scalar; }
#endif
