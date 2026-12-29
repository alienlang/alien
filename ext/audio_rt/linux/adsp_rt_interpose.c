/* ext/audio_rt/linux/adsp_rt_interpose.c -- The parts of the Linux LD_PRELOAD RT-safety interposer that have to be C.
 * adsp_rt_interpose_s.als is the interposer itself, but Typed Alien-S emits no unwind tables. Canceling a thread unwinds its
 * stack, which stops at a frame without them. So this file defines every replaced function that POSIX requires or allows to be
 * a cancellation point. Each asks its hidden Alien-S leaf, adsp_ip_<name>, which function to call. The leaf has checked the
 * callback depth and returned before that call starts. Initial-exec TLS in a shared library, a constructor, variadic
 * definitions, symbols with a leading underscore and system call numbers are here because the dialect can't express them.
 *
 * Build, with all three Typed Alien-S objects:
 *   S="build/alien --alien-s --hidden -O2 --verify-ir"
 *   $S --file ext/audio_rt/native/adsp_interpose_s.aln --out-obj adsp_interpose_s.o
 *   $S --file ext/audio_rt/linux/adsp_rt_interpose_leaf_s.aln --out-obj adsp_rt_interpose_leaf_s.o
 *   $S --allow-static-mut --allow-extern-c --allow-extern-object adsp_ip_host:52:4:linker \
 *     --file ext/audio_rt/linux/adsp_rt_interpose_s.als --out-obj adsp_rt_interpose_s.o
 *   clang -O2 -fasynchronous-unwind-tables -shared -fPIC -Wall -Wextra -Werror ext/audio_rt/linux/adsp_rt_interpose.c \
 *     adsp_interpose_s.o adsp_rt_interpose_leaf_s.o adsp_rt_interpose_s.o -ldl -pthread -o libadsp_rt_interpose.so
 */
#define _GNU_SOURCE
#undef _FORTIFY_SOURCE
#if !defined(__BYTE_ORDER__) || __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_rt_interpose requires a little-endian target"
#endif
#ifndef __LP64__
#error "adsp_rt_interpose requires a 64-bit target"
#endif
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <semaphore.h>
#include <signal.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/epoll.h>
#include <sys/mman.h>
#include <sys/select.h>
#include <sys/syscall.h>
#include <sys/uio.h>
#include <time.h>
#include <unistd.h>

_Static_assert(ENOMEM == 12 && ENOSYS == 38 && MREMAP_FIXED == 2 && AT_FDCWD == -100 && EOF == -1,
               "adsp_rt_interpose_s.als has other values");
#define IP_HIDDEN __attribute__((visibility("hidden")))
/* struct Host in adsp_rt_interpose_s.als, in its field order. */
IP_HIDDEN extern const int adsp_ip_host[13];
const int adsp_ip_host[13] = {SYS_mmap, SYS_munmap, SYS_mremap, SYS_nanosleep, SYS_clock_nanosleep, SYS_sched_yield,
                              SYS_openat, SYS_close, SYS_read, SYS_pread64, SYS_write, SYS_pwrite64, SYS_writev};
/* This thread's callback depth and resolving mark. Initial-exec TLS never reaches __tls_get_addr, which may allocate. */
IP_HIDDEN int *adsp_ip_tls(void) { static _Thread_local __attribute__((tls_model("initial-exec"))) int words[2]; return words; }
IP_HIDDEN void adsp_ip_start(void);
__attribute__((constructor)) static void adsp_rt_interpose_init(void) { adsp_ip_start(); }

/* A function that passes its arguments on as they are. Leaf names have no upper case. */
#define adsp_ip__IO_putc adsp_ip_io_putc
#define IP_CALL(RET, NAME, PARAMS, ARGS) \
  IP_HIDDEN RET (*adsp_ip_##NAME(void)) PARAMS; \
  RET (NAME) PARAMS { return adsp_ip_##NAME() ARGS; }
IP_CALL(int, pthread_rwlock_rdlock, (pthread_rwlock_t *l), (l))
IP_CALL(int, pthread_rwlock_wrlock, (pthread_rwlock_t *l), (l))
IP_CALL(int, pthread_rwlock_timedrdlock, (pthread_rwlock_t *l, const struct timespec *t), (l, t))
IP_CALL(int, pthread_rwlock_timedwrlock, (pthread_rwlock_t *l, const struct timespec *t), (l, t))
IP_CALL(int, pthread_cond_wait, (pthread_cond_t *c, pthread_mutex_t *m), (c, m))
IP_CALL(int, pthread_cond_timedwait, (pthread_cond_t *c, pthread_mutex_t *m, const struct timespec *t), (c, m, t))
IP_CALL(int, pthread_join, (pthread_t t, void **r), (t, r))
IP_CALL(int, sem_wait, (sem_t *s), (s))
IP_CALL(int, sem_timedwait, (sem_t *s, const struct timespec *t), (s, t))
IP_CALL(int, nanosleep, (const struct timespec *t, struct timespec *left), (t, left))
IP_CALL(int, clock_nanosleep, (clockid_t id, int fl, const struct timespec *t, struct timespec *left), (id, fl, t, left))
IP_CALL(int, usleep, (useconds_t us), (us))
IP_CALL(unsigned, sleep, (unsigned s), (s))
IP_CALL(int, pause, (void), ())
IP_CALL(int, poll, (struct pollfd *p, nfds_t n, int ms), (p, n, ms))
IP_CALL(int, ppoll, (struct pollfd *p, nfds_t n, const struct timespec *t, const sigset_t *s), (p, n, t, s))
IP_CALL(int, select, (int n, fd_set *r, fd_set *w, fd_set *e, struct timeval *t), (n, r, w, e, t))
IP_CALL(int, epoll_wait, (int fd, struct epoll_event *e, int n, int ms), (fd, e, n, ms))
IP_CALL(int, __open_2, (const char *p, int fl), (p, fl))
IP_CALL(int, __open64_2, (const char *p, int fl), (p, fl))
IP_CALL(int, __openat_2, (int dir, const char *p, int fl), (dir, p, fl))
IP_CALL(int, __openat64_2, (int dir, const char *p, int fl), (dir, p, fl))
IP_CALL(int, close, (int fd), (fd))
IP_CALL(ssize_t, read, (int fd, void *b, size_t n), (fd, b, n))
IP_CALL(ssize_t, pread, (int fd, void *b, size_t n, off_t o), (fd, b, n, o))
IP_CALL(ssize_t, pread64, (int fd, void *b, size_t n, off64_t o), (fd, b, n, o))
IP_CALL(ssize_t, write, (int fd, const void *b, size_t n), (fd, b, n))
IP_CALL(ssize_t, pwrite, (int fd, const void *b, size_t n, off_t o), (fd, b, n, o))
IP_CALL(ssize_t, pwrite64, (int fd, const void *b, size_t n, off64_t o), (fd, b, n, o))
IP_CALL(ssize_t, writev, (int fd, const struct iovec *v, int n), (fd, v, n))
IP_CALL(FILE *, fopen, (const char *p, const char *mode), (p, mode))
IP_CALL(FILE *, fopen64, (const char *p, const char *mode), (p, mode))
IP_CALL(int, fclose, (FILE *s), (s))
IP_CALL(int, fflush, (FILE *s), (s))
IP_CALL(size_t, fread, (void *b, size_t sz, size_t n, FILE *s), (b, sz, n, s))
IP_CALL(size_t, fread_unlocked, (void *b, size_t sz, size_t n, FILE *s), (b, sz, n, s))
IP_CALL(size_t, fwrite, (const void *b, size_t sz, size_t n, FILE *s), (b, sz, n, s))
IP_CALL(int, puts, (const char *t), (t))
IP_CALL(int, fputs, (const char *t, FILE *s), (t, s))
IP_CALL(int, putchar, (int c), (c))
IP_CALL(int, fputc, (int c, FILE *s), (c, s))
IP_CALL(int, putc, (int c, FILE *s), (c, s))
IP_CALL(int, _IO_putc, (int c, FILE *s), (c, s))
IP_CALL(int, vfprintf, (FILE *s, const char *f, va_list ap), (s, f, ap))

/* A fortified function. Its leaf aborts when COUNT items of SIZE bytes don't fit in CAP bytes and libc has no symbol that
 * checks it, and returns null when they fit, for the plain call. That goes to the leaf of PLAIN, not to the public function,
 * which can bind to a caller's own. */
#define IP_CHK(RET, NAME, PARAMS, ARGS, COUNT, SIZE, CAP, PLAIN, PLAIN_ARGS) \
  IP_HIDDEN RET (*adsp_ip_##NAME(size_t, size_t, size_t)) PARAMS; \
  RET NAME PARAMS { RET (*fn) PARAMS = adsp_ip_##NAME(COUNT, SIZE, CAP); return fn ? fn ARGS : adsp_ip_##PLAIN() PLAIN_ARGS; }
IP_CHK(int, __poll_chk, (struct pollfd *p, nfds_t n, int ms, size_t cap), (p, n, ms, cap), n, sizeof(*p), cap, poll, (p, n, ms))
IP_CHK(int, __ppoll_chk, (struct pollfd *p, nfds_t n, const struct timespec *t, const sigset_t *s, size_t cap), (p, n, t, s, cap),
       n, sizeof(*p), cap, ppoll, (p, n, t, s))
IP_CHK(ssize_t, __read_chk, (int fd, void *b, size_t n, size_t cap), (fd, b, n, cap), n, 1, cap, read, (fd, b, n))
IP_CHK(ssize_t, __pread_chk, (int fd, void *b, size_t n, off_t o, size_t cap), (fd, b, n, o, cap), n, 1, cap, pread, (fd, b, n, o))
IP_CHK(ssize_t, __pread64_chk, (int fd, void *b, size_t n, off64_t o, size_t cap), (fd, b, n, o, cap),
       n, 1, cap, pread64, (fd, b, n, o))
IP_CHK(size_t, __fread_chk, (void *b, size_t cap, size_t sz, size_t n, FILE *s), (b, cap, sz, n, s), n, sz, cap, fread, (b, sz, n, s))
IP_CHK(size_t, __fread_unlocked_chk, (void *b, size_t cap, size_t sz, size_t n, FILE *s), (b, cap, sz, n, s),
       n, sz, cap, fread_unlocked, (b, sz, n, s))

/* An open call, which has a mode argument only when its flags say so. */
IP_HIDDEN int64_t adsp_s_ip_open_needs_mode(int64_t flags, int64_t creat, int64_t tmpfile);
#define IP_REST(...) __VA_ARGS__
#define IP_OPEN(NAME, PARAMS, ARGS) \
  IP_HIDDEN __typeof__(NAME) *adsp_ip_##NAME(void); \
  int NAME(IP_REST PARAMS, ...) { \
    mode_t mode = 0; \
    if (adsp_s_ip_open_needs_mode(fl, O_CREAT, O_TMPFILE)) { va_list ap; va_start(ap, fl); mode = va_arg(ap, mode_t); va_end(ap); } \
    return adsp_ip_##NAME()(IP_REST ARGS, mode); \
  }
IP_OPEN(open, (const char *p, int fl), (p, fl))
IP_OPEN(open64, (const char *p, int fl), (p, fl))
IP_OPEN(openat, (int dir, const char *p, int fl), (dir, p, fl))
IP_OPEN(openat64, (int dir, const char *p, int fl), (dir, p, fl))

/* Formatted output through the va_list form REAL, or its fortified form with the plain one as the second choice. The leaf runs
 * in a statement of its own, so that ARGS reads stdout after the symbols are there. */
int __vfprintf_chk(FILE *, int, const char *, va_list), __vdprintf_chk(int, int, const char *, va_list);
IP_HIDDEN __typeof__(vfprintf) *adsp_ip_fprintf(void), *adsp_ip_vprintf(void), *adsp_ip_printf(void);
IP_HIDDEN __typeof__(vdprintf) *adsp_ip_vdprintf(void), *adsp_ip_dprintf(void);
#define IP_VIA(NAME, REAL, ARGS) __typeof__(REAL) *fn = adsp_ip_##NAME(); int r = fn ARGS
#define IP_VIA_CHK(NAME, REAL, ARGS, PLAIN_ARGS) \
  IP_HIDDEN __typeof__(__##REAL##_chk) *adsp_ip_##NAME(void); \
  __typeof__(__##REAL##_chk) *fn = adsp_ip_##NAME(); int r = fn ? fn ARGS : adsp_ip_##REAL() PLAIN_ARGS
#define IP_VA(NAME, PARAMS, CALL) int NAME PARAMS { va_list ap; va_start(ap, f); CALL; va_end(ap); return r; }
#define IP_V(NAME, PARAMS, CALL) int NAME PARAMS { CALL; return r; }
IP_V(vprintf, (const char *f, va_list ap), IP_VIA(vprintf, vfprintf, (stdout, f, ap)))
IP_VA(printf, (const char *f, ...), IP_VIA(printf, vfprintf, (stdout, f, ap)))
IP_VA(fprintf, (FILE *s, const char *f, ...), IP_VIA(fprintf, vfprintf, (s, f, ap)))
IP_VA(dprintf, (int fd, const char *f, ...), IP_VIA(dprintf, vdprintf, (fd, f, ap)))
IP_V(__vprintf_chk, (int lv, const char *f, va_list ap), IP_VIA_CHK(__vprintf_chk, vfprintf, (stdout, lv, f, ap), (stdout, f, ap)))
IP_VA(__printf_chk, (int lv, const char *f, ...), IP_VIA_CHK(__printf_chk, vfprintf, (stdout, lv, f, ap), (stdout, f, ap)))
IP_V(__vfprintf_chk, (FILE *s, int lv, const char *f, va_list ap), IP_VIA_CHK(__vfprintf_chk, vfprintf, (s, lv, f, ap), (s, f, ap)))
IP_VA(__fprintf_chk, (FILE *s, int lv, const char *f, ...), IP_VIA_CHK(__fprintf_chk, vfprintf, (s, lv, f, ap), (s, f, ap)))
IP_V(__vdprintf_chk, (int fd, int lv, const char *f, va_list ap), IP_VIA_CHK(__vdprintf_chk, vdprintf, (fd, lv, f, ap), (fd, f, ap)))
IP_VA(__dprintf_chk, (int fd, int lv, const char *f, ...), IP_VIA_CHK(__dprintf_chk, vdprintf, (fd, lv, f, ap), (fd, f, ap)))
