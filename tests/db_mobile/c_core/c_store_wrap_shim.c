/* Thin link-time --wrap={fstatat,syscall,pread} interposer shim for c_store_wrap_suite.aln. */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

extern int __real_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
extern long __real_syscall(long nr, ...);
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);

static char g_fstatat_target[128];
static int g_fstatat_errno, g_fstatat_once, g_fstatat_hits, g_fstatat_max_hits;

void adm_wrap_set_fstatat(const char *tgt, int err_kind, int once, int max_hits) {
    snprintf(g_fstatat_target, sizeof(g_fstatat_target), "%s", tgt ? tgt : "");
    g_fstatat_errno = (err_kind == 1) ? ENOENT : EIO;
    g_fstatat_once = once; g_fstatat_hits = 0; g_fstatat_max_hits = max_hits;
}
int adm_wrap_fstatat_hits(void) { return g_fstatat_hits; }
void adm_wrap_fstatat_reset_hits(void) { g_fstatat_hits = 0; }

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags) {
    if (*g_fstatat_target && pathname && strcmp(pathname, g_fstatat_target) == 0) {
        g_fstatat_hits++;
        if (g_fstatat_max_hits > 0 && g_fstatat_hits > g_fstatat_max_hits) { errno = EIO; return -1; }
        if (g_fstatat_once) *g_fstatat_target = '\0';
        errno = g_fstatat_errno; return -1;
    }
    return __real_fstatat(dirfd, pathname, statbuf, flags);
}

static char g_readdir_trigger[128];
static size_t g_readdir_long_len = 0u;
static int g_readdir_hits = 0;

void adm_wrap_set_readdir(const char *trig, size_t long_len) {
    snprintf(g_readdir_trigger, sizeof(g_readdir_trigger), "%s", trig ? trig : "");
    g_readdir_long_len = long_len; g_readdir_hits = 0;
}
int adm_wrap_readdir_hits(void) { return g_readdir_hits; }

/* The adapter's sole direct syscall is getdents64. */
long __wrap_syscall(long nr, ...) {
    if (nr != SYS_getdents64) { errno = ENOSYS; return -1; }
    va_list ap;
    va_start(ap, nr);
    int fd = va_arg(ap, int);
    uint8_t *buf = va_arg(ap, uint8_t *);
    size_t cap = va_arg(ap, size_t);
    va_end(ap);
    long n = __real_syscall(nr, fd, buf, cap);
    if (!*g_readdir_trigger || !g_readdir_long_len || g_readdir_long_len > UINT16_MAX - 27u) return n;
    uint16_t rl;
    for (long p = 0; p < n; p += rl) {
        memcpy(&rl, buf + p + 16, sizeof(rl));
        if (strcmp((char *)buf + p + 19, g_readdir_trigger) != 0) continue;
        rl = (uint16_t)((g_readdir_long_len + 27u) & ~(size_t)7u);
        if (rl > cap) return n;
        g_readdir_hits++;
        memset(buf, 0, rl);
        memcpy(buf + 16, &rl, sizeof(rl));
        memset(buf + 19, 'L', g_readdir_long_len);
        return rl;
    }
    return n;
}

static size_t g_pread_max_chunk = 0u;
static int g_pread_short_hits = 0;
void adm_wrap_set_pread(size_t max_chunk) { g_pread_max_chunk = max_chunk; g_pread_short_hits = 0; }
int adm_wrap_pread_hits(void) { return g_pread_short_hits; }

ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset) {
    if (g_pread_max_chunk > 0u && count > g_pread_max_chunk) {
        ssize_t n = __real_pread(fd, buf, g_pread_max_chunk, offset);
        if (n > 0) g_pread_short_hits++;
        return n;
    }
    return __real_pread(fd, buf, count, offset);
}
