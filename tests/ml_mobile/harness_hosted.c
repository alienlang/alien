/* Hosted (POSIX) entry and I/O for the ml_mobile C test programs; see harness_io.h. */
#define _POSIX_C_SOURCE 200809L
#include <fcntl.h>
#include <unistd.h>

#if defined(__linux__)
#include <sys/auxv.h>
#endif

#include "harness_io.h"

/* Large enough for every vector file the suites write (about 12 MB today). */
#define HX_FILE_MAX (64u << 20)
static char g_file[HX_FILE_MAX + 1];

static size_t hx_len(const char *s) {
    size_t n = 0;
    while (s[n]) n++;
    return n;
}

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

unsigned long hx_getauxval(unsigned long type) {
#if defined(__linux__)
    return getauxval(type);
#else
    (void)type;
    return 0;
#endif
}

int main(int argc, char **argv) {
    return hx_main(argc, argv);
}
