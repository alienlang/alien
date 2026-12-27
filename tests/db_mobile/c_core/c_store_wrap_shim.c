/* Linker-wrapped libc entry points of the store for c_store_wrap_suite.aln, which decides what fails. */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <stdarg.h>
#include <stdint.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

extern int __real_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
extern long __real_syscall(long nr, ...);
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);
extern int64_t *adm_t_words(void);

/* fstatat: the errno to fail with, or 0. getdents64: the new length of the n bytes of entries in buf[0..cap). */
static int (*g_fstatat_hook)(const char *pathname);
static int64_t (*g_dents_hook)(uint8_t *buf, int64_t n, int64_t cap);
void adm_wrap_hooks(int (*fst)(const char *), int64_t (*dents)(uint8_t *, int64_t, int64_t)) { g_fstatat_hook = fst; g_dents_hook = dents; }

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags) {
    int e = (g_fstatat_hook != NULL && pathname != NULL) ? g_fstatat_hook(pathname) : 0;
    if (e == 0) return __real_fstatat(dirfd, pathname, statbuf, flags);
    errno = e;
    return -1;
}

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
    return (n > 0 && g_dents_hook != NULL) ? (long)g_dents_hook(buf, n, (int64_t)cap) : n;
}

/* Words 5 and 6 of the suites: the longest read to pass on (0: any), and the number of cut reads that returned data. */
ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset) {
    int64_t *w = adm_t_words();
    if (w[5] == 0 || count <= (size_t)w[5]) return __real_pread(fd, buf, count, offset);
    ssize_t n = __real_pread(fd, buf, (size_t)w[5], offset);
    if (n > 0) w[6]++;
    return n;
}
