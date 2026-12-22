/* ext/audio_rt/linux/adsp_rt_interpose.c -- Thin Linux LD_PRELOAD RT-safety interposer delegating
 * bootstrap arena allocation/tagging, atomic 3-state init gating, callback depth/trap classification,
 * overflow/FORTIFY bounds checks, and violation formatting to freestanding Typed Alien-S
 * (`ext/audio_rt/native/adsp_interpose_s.aln`; zero GC, zero UND, STV_HIDDEN).
 *
 * Build (with Typed Alien-S leaf):
 *   build/alien --alien-s --hidden -O2 --verify-ir --file ext/audio_rt/native/adsp_interpose_s.aln --out-obj adsp_interpose_s.o
 *   clang -O2 -D_FORTIFY_SOURCE=2 -DADSP_INTERPOSE_USE_S=1 -shared -fPIC -Wall -Wextra -Werror \
 *     ext/audio_rt/linux/adsp_rt_interpose.c adsp_interpose_s.o -ldl -pthread -o libadsp_rt_interpose.so
 */
#define _GNU_SOURCE
#undef _FORTIFY_SOURCE
#if !defined(ADSP_INTERPOSE_USE_S) || !(ADSP_INTERPOSE_USE_S)
#define ADSP_INTERPOSE_STANDALONE 1
#endif
#include "adsp_rt_interpose.h"
#include "../native/adsp_shim_leaf_s.h"

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <malloc.h>
#include <poll.h>
#include <pthread.h>
#include <sched.h>
#include <semaphore.h>
#include <signal.h>
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/mman.h>
#include <sys/select.h>
#include <sys/syscall.h>
#include <sys/uio.h>
#include <time.h>
#include <unistd.h>

#define BOOT_ARENA_BYTES 65536
_Static_assert(sizeof(void *) == 8 && sizeof(size_t) == 8 && sizeof(uint64_t) == 8,
               "adsp_rt_interpose requires 64-bit LP64 Linux target");

/* Initial-exec TLS ensures callback depth checks never reach __tls_get_addr. */
static _Thread_local __attribute__((tls_model("initial-exec"))) int g_cb_depth = 0;
static _Thread_local __attribute__((tls_model("initial-exec"))) int g_resolving = 0;

/* 8-byte aligned atomic 3-state init word (0=uninit, 1=resolving, 2=ready) and bootstrap arena. */
static _Alignas(8) uint64_t g_init_state = 0;
static _Alignas(16) unsigned char g_boot_buf[BOOT_ARENA_BYTES];
static _Alignas(8) uint64_t g_boot_off = 0;

static inline int is_boot_ptr(const void *p) {
  return (int)adsp_s_ip_boot_in_range((int64_t)(uintptr_t)p, (int64_t)(uintptr_t)g_boot_buf, BOOT_ARENA_BYTES);
}
static inline void *boot_alloc(size_t sz, int zero) {
  int64_t off = adsp_s_ip_boot_alloc(g_boot_buf, BOOT_ARENA_BYTES, (uint8_t *)&g_boot_off, 8, (int64_t)sz, (int64_t)zero);
  return (off < 0) ? NULL : (void *)(g_boot_buf + off);
}
static inline size_t boot_alloc_size(const void *p) {
  return (size_t)adsp_s_ip_boot_size(g_boot_buf, BOOT_ARENA_BYTES, (int64_t)(uintptr_t)p, (int64_t)(uintptr_t)g_boot_buf);
}

/* Resolved real libc function pointers (published atomically via g_init_state == 2). */
static void *(*real_malloc)(size_t) = NULL;
static void *(*real_calloc)(size_t, size_t) = NULL;
static void *(*real_realloc)(void *, size_t) = NULL;
static void *(*real_reallocarray)(void *, size_t, size_t) = NULL;
static void (*real_free)(void *) = NULL;
static int (*real_posix_memalign)(void **, size_t, size_t) = NULL;
static void *(*real_aligned_alloc)(size_t, size_t) = NULL, *(*real_memalign)(size_t, size_t) = NULL;
static void *(*real_valloc)(size_t) = NULL;
static void *(*real_mmap)(void *, size_t, int, int, int, off_t) = NULL;
static void *(*real_mmap64)(void *, size_t, int, int, int, off64_t) = NULL;
static int (*real_munmap)(void *, size_t) = NULL;
static void *(*real_mremap)(void *, size_t, size_t, int, ...) = NULL;
static int (*real_pthread_mutex_lock)(pthread_mutex_t *) = NULL;
static int (*real_pthread_mutex_trylock)(pthread_mutex_t *) = NULL;
static int (*real_pthread_mutex_timedlock)(pthread_mutex_t *, const struct timespec *) = NULL;
static int (*real_pthread_rwlock_rdlock)(pthread_rwlock_t *) = NULL, (*real_pthread_rwlock_wrlock)(pthread_rwlock_t *) = NULL;
static int (*real_pthread_rwlock_timedrdlock)(pthread_rwlock_t *, const struct timespec *) = NULL;
static int (*real_pthread_rwlock_timedwrlock)(pthread_rwlock_t *, const struct timespec *) = NULL;
static int (*real_pthread_spin_lock)(pthread_spinlock_t *) = NULL;
static int (*real_pthread_cond_wait)(pthread_cond_t *, pthread_mutex_t *) = NULL;
static int (*real_pthread_cond_timedwait)(pthread_cond_t *, pthread_mutex_t *, const struct timespec *) = NULL;
static int (*real_sem_wait)(sem_t *) = NULL, (*real_sem_timedwait)(sem_t *, const struct timespec *) = NULL;
static int (*real_pthread_join)(pthread_t, void **) = NULL;
static int (*real_nanosleep)(const struct timespec *, struct timespec *) = NULL;
static int (*real_clock_nanosleep)(clockid_t, int, const struct timespec *, struct timespec *) = NULL;
static int (*real_usleep)(useconds_t) = NULL, (*real_sched_yield)(void) = NULL, (*real_pause)(void) = NULL;
static unsigned int (*real_sleep)(unsigned int) = NULL;
static int (*real_poll)(struct pollfd *, nfds_t, int) = NULL;
static int (*real_poll_chk)(struct pollfd *, nfds_t, int, size_t) = NULL;
static int (*real_ppoll)(struct pollfd *, nfds_t, const struct timespec *, const sigset_t *) = NULL;
static int (*real_ppoll_chk)(struct pollfd *, nfds_t, const struct timespec *, const sigset_t *, size_t) = NULL;
static int (*real_select)(int, fd_set *, fd_set *, fd_set *, struct timeval *) = NULL;
static int (*real_epoll_wait)(int, struct epoll_event *, int, int) = NULL;
static int (*real_open)(const char *, int, ...) = NULL, (*real_open64)(const char *, int, ...) = NULL;
static int (*real_openat)(int, const char *, int, ...) = NULL, (*real_openat64)(int, const char *, int, ...) = NULL;
static int (*real_open_2)(const char *, int) = NULL, (*real_open64_2)(const char *, int) = NULL;
static int (*real_openat_2)(int, const char *, int) = NULL, (*real_openat64_2)(int, const char *, int) = NULL;
static int (*real_close)(int) = NULL;
static ssize_t (*real_read)(int, void *, size_t) = NULL, (*real_read_chk)(int, void *, size_t, size_t) = NULL;
static ssize_t (*real_pread)(int, void *, size_t, off_t) = NULL, (*real_pread64)(int, void *, size_t, off64_t) = NULL;
static ssize_t (*real_pread_chk)(int, void *, size_t, off_t, size_t) = NULL;
static ssize_t (*real_pread64_chk)(int, void *, size_t, off64_t, size_t) = NULL;
static ssize_t (*real_write)(int, const void *, size_t) = NULL;
static ssize_t (*real_pwrite)(int, const void *, size_t, off_t) = NULL, (*real_pwrite64)(int, const void *, size_t, off64_t) = NULL;
static ssize_t (*real_writev)(int, const struct iovec *, int) = NULL;
static FILE *(*real_fopen)(const char *, const char *) = NULL, *(*real_fopen64)(const char *, const char *) = NULL;
static int (*real_fclose)(FILE *) = NULL, (*real_fflush)(FILE *) = NULL;
static size_t (*real_fwrite)(const void *, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread)(void *, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread_chk)(void *, size_t, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread_unlocked)(void *, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread_unlocked_chk)(void *, size_t, size_t, size_t, FILE *) = NULL;
static int (*real_vfprintf)(FILE *, const char *, va_list) = NULL;
static int (*real_vfprintf_chk)(FILE *, int, const char *, va_list) = NULL;
static int (*real_vdprintf)(int, const char *, va_list) = NULL;
static int (*real_vdprintf_chk)(int, int, const char *, va_list) = NULL;
static int (*real_puts)(const char *) = NULL, (*real_fputs)(const char *, FILE *) = NULL;
static int (*real_putchar)(int) = NULL, (*real_fputc)(int, FILE *) = NULL;
static int (*real_putc)(int, FILE *) = NULL, (*real_io_putc)(int, FILE *) = NULL;

static void adsp_rt_fail(const char *fn_name) {
  uint8_t msg[128];
  g_cb_depth = 0;
  int64_t n = adsp_s_ip_fmt_violation(msg, (int64_t)sizeof(msg), (const uint8_t *)fn_name);
  if (n > 0) (void)syscall(SYS_write, 2, msg, (size_t)n);
  abort();
}

static void ensure_initialized(void) {
  if (__builtin_expect(adsp_s_ip_init_is_ready((const uint8_t *)&g_init_state, 8) != 0, 1)) return;
  if (g_resolving) return;
  /* TLS guard is raised before the CAS publishes RESOLVING and dropped only after READY is published, so an async
   * signal on the resolving thread in either window takes the boot-arena path instead of spinning on itself forever. */
  g_resolving = 1; __asm__ __volatile__("" ::: "memory");
  int64_t tok = adsp_s_ip_init_try((uint8_t *)&g_init_state, 8);
  if (tok == 0) {
    static const struct { void *slot; const char *name; } syms[] = {
      {&real_malloc,"malloc"},{&real_calloc,"calloc"},{&real_realloc,"realloc"},{&real_reallocarray,"reallocarray"},
      {&real_free,"free"},{&real_posix_memalign,"posix_memalign"},{&real_aligned_alloc,"aligned_alloc"},
      {&real_memalign,"memalign"},{&real_valloc,"valloc"},{&real_mmap,"mmap"},{&real_mmap64,"mmap64"},
      {&real_munmap,"munmap"},{&real_mremap,"mremap"},{&real_pthread_mutex_lock,"pthread_mutex_lock"},
      {&real_pthread_mutex_trylock,"pthread_mutex_trylock"},{&real_pthread_mutex_timedlock,"pthread_mutex_timedlock"},
      {&real_pthread_rwlock_rdlock,"pthread_rwlock_rdlock"},{&real_pthread_rwlock_wrlock,"pthread_rwlock_wrlock"},
      {&real_pthread_rwlock_timedrdlock,"pthread_rwlock_timedrdlock"},{&real_pthread_rwlock_timedwrlock,"pthread_rwlock_timedwrlock"},
      {&real_pthread_spin_lock,"pthread_spin_lock"},{&real_pthread_cond_wait,"pthread_cond_wait"},
      {&real_pthread_cond_timedwait,"pthread_cond_timedwait"},{&real_sem_wait,"sem_wait"},{&real_sem_timedwait,"sem_timedwait"},
      {&real_pthread_join,"pthread_join"},{&real_nanosleep,"nanosleep"},{&real_clock_nanosleep,"clock_nanosleep"},
      {&real_usleep,"usleep"},{&real_sleep,"sleep"},{&real_sched_yield,"sched_yield"},{&real_poll,"poll"},
      {&real_poll_chk,"__poll_chk"},{&real_ppoll,"ppoll"},{&real_ppoll_chk,"__ppoll_chk"},{&real_select,"select"},
      {&real_epoll_wait,"epoll_wait"},{&real_pause,"pause"},{&real_open,"open"},{&real_open64,"open64"},
      {&real_openat,"openat"},{&real_openat64,"openat64"},{&real_open_2,"__open_2"},{&real_open64_2,"__open64_2"},
      {&real_openat_2,"__openat_2"},{&real_openat64_2,"__openat64_2"},{&real_close,"close"},{&real_read,"read"},
      {&real_read_chk,"__read_chk"},{&real_pread,"pread"},{&real_pread64,"pread64"},{&real_pread_chk,"__pread_chk"},
      {&real_pread64_chk,"__pread64_chk"},{&real_write,"write"},{&real_pwrite,"pwrite"},{&real_pwrite64,"pwrite64"},
      {&real_writev,"writev"},{&real_fopen,"fopen"},{&real_fopen64,"fopen64"},{&real_fclose,"fclose"},
      {&real_fwrite,"fwrite"},{&real_fread,"fread"},{&real_fread_chk,"__fread_chk"},{&real_fread_unlocked,"fread_unlocked"},
      {&real_fread_unlocked_chk,"__fread_unlocked_chk"},{&real_vfprintf,"vfprintf"},{&real_vfprintf_chk,"__vfprintf_chk"},
      {&real_vdprintf,"vdprintf"},{&real_vdprintf_chk,"__vdprintf_chk"},{&real_puts,"puts"},{&real_fputs,"fputs"},
      {&real_putchar,"putchar"},{&real_fputc,"fputc"},{&real_putc,"putc"},{&real_io_putc,"_IO_putc"},{&real_fflush,"fflush"}
    };
    for (size_t i = 0; i < sizeof(syms) / sizeof(syms[0]); i++) { void *s = dlsym(RTLD_NEXT, syms[i].name); memcpy(syms[i].slot, &s, sizeof(s)); }
    (void)adsp_s_ip_init_finish((uint8_t *)&g_init_state, 8);
  }
  __asm__ __volatile__("" ::: "memory"); g_resolving = 0; /* CAS losers (tok == 1) drop the guard before spinning. */
  if (tok == 1) {
    while (!adsp_s_ip_init_is_ready((const uint8_t *)&g_init_state, 8)) {
#if defined(__x86_64__)
      __builtin_ia32_pause();
#elif defined(__aarch64__)
      __asm__ __volatile__("yield");
#endif
    }
  }
}

__attribute__((constructor)) static void adsp_rt_interpose_init(void) { ensure_initialized(); }
void adsp_rt_enter_callback(void) { ensure_initialized(); g_cb_depth = (int)adsp_s_ip_depth_step(g_cb_depth, 1); }
void adsp_rt_leave_callback(void) { g_cb_depth = (int)adsp_s_ip_depth_step(g_cb_depth, -1); }
int adsp_rt_in_callback(void) { return (int)adsp_s_ip_depth_step(g_cb_depth, 0); }
static inline void check_rt(const char *fn) {
  if (__builtin_expect(adsp_s_ip_should_trap(g_cb_depth, g_resolving) != 0, 0)) adsp_rt_fail(fn);
}
static inline int open_needs_mode(int flags) {
#ifdef O_TMPFILE
  int64_t ot = (int64_t)O_TMPFILE;
#else
  int64_t ot = 0;
#endif
  return (int)adsp_s_ip_open_needs_mode((int64_t)flags, (int64_t)O_CREAT, ot);
}

/* --- Allocations --- */
void *malloc(size_t sz) { check_rt("malloc"); ensure_initialized(); return (g_resolving || !real_malloc) ? boot_alloc(sz, 0) : real_malloc(sz); }
void *calloc(size_t nmemb, size_t sz) {
  check_rt("calloc"); ensure_initialized();
  if (g_resolving || !real_calloc) return adsp_s_ip_mul_ovf((int64_t)nmemb, (int64_t)sz) ? NULL : boot_alloc(nmemb * sz, 1);
  return real_calloc(nmemb, sz);
}
void *realloc(void *ptr, size_t sz) {
  check_rt("realloc"); ensure_initialized();
  if (is_boot_ptr(ptr)) {
    size_t old_sz = boot_alloc_size(ptr);
    void *nptr = (!g_resolving && real_malloc) ? real_malloc(sz) : boot_alloc(sz, 0);
    if (nptr && old_sz > 0u) (void)adsp_s_ip_copy_u8((uint8_t *)nptr, (const uint8_t *)ptr, (int64_t)(sz < old_sz ? sz : old_sz));
    return nptr;
  }
  return (g_resolving || !real_realloc) ? (ptr ? NULL : boot_alloc(sz, 0)) : real_realloc(ptr, sz);
}
void *reallocarray(void *ptr, size_t nmemb, size_t sz) {
  check_rt("reallocarray"); ensure_initialized();
  if (adsp_s_ip_mul_ovf((int64_t)nmemb, (int64_t)sz)) { errno = ENOMEM; return NULL; }
  size_t total = nmemb * sz;
  if (is_boot_ptr(ptr)) return realloc(ptr, total);
  if (g_resolving) return ptr ? NULL : boot_alloc(total, 0);
  return real_reallocarray ? real_reallocarray(ptr, nmemb, sz) : (real_realloc ? real_realloc(ptr, total) : NULL);
}
void free(void *ptr) { check_rt("free"); if (!ptr || is_boot_ptr(ptr)) return; ensure_initialized(); if (!g_resolving && real_free) real_free(ptr); }
void *mremap(void *oa, size_t osz, size_t nsz, int flags, ...) {
  check_rt("mremap"); ensure_initialized();
  if ((flags & MREMAP_FIXED) != 0) {
    va_list ap; va_start(ap, flags); void *na = va_arg(ap, void *); va_end(ap);
    return real_mremap ? real_mremap(oa, osz, nsz, flags, na) : (void *)syscall(SYS_mremap, oa, osz, nsz, flags, na);
  }
  return real_mremap ? real_mremap(oa, osz, nsz, flags) : (void *)syscall(SYS_mremap, oa, osz, nsz, flags);
}

/* --- Compact wrapper macros for irreducible libc symbol interposition --- */
#define IP_WRAP(RET, NAME, REAL, PARAMS, ARGS, FALLBACK) \
  RET NAME PARAMS { check_rt(#NAME); ensure_initialized(); if (!REAL) { FALLBACK; } return REAL ARGS; }
#define IP_ENOSYS(NAME, PARAMS, ARGS) IP_WRAP(int, NAME, real_##NAME, PARAMS, ARGS, return ENOSYS)
#define IP_ERR_M1(NAME, PARAMS, ARGS) IP_WRAP(int, NAME, real_##NAME, PARAMS, ARGS, errno = ENOSYS; return -1)

IP_WRAP(int, posix_memalign, real_posix_memalign, (void **m, size_t a, size_t s), (m, a, s), return ENOMEM)
IP_WRAP(void *, aligned_alloc, real_aligned_alloc, (size_t a, size_t s), (a, s), return NULL)
IP_WRAP(void *, memalign, real_memalign, (size_t a, size_t s), (a, s), return NULL)
IP_WRAP(void *, valloc, real_valloc, (size_t s), (s), return NULL)
IP_WRAP(void *, mmap, real_mmap, (void *a, size_t l, int p, int f, int fd, off_t o), (a, l, p, f, fd, o), return (void *)syscall(SYS_mmap, a, l, p, f, fd, o))
IP_WRAP(void *, mmap64, real_mmap64, (void *a, size_t l, int p, int f, int fd, off64_t o), (a, l, p, f, fd, o), return (void *)syscall(SYS_mmap, a, l, p, f, fd, o))
IP_WRAP(int, munmap, real_munmap, (void *a, size_t l), (a, l), return (int)syscall(SYS_munmap, a, l))

/* --- Locks, waits, sleeps, and blocking calls --- */
IP_ENOSYS(pthread_mutex_lock, (pthread_mutex_t *m), (m))
IP_ENOSYS(pthread_mutex_trylock, (pthread_mutex_t *m), (m))
IP_ENOSYS(pthread_mutex_timedlock, (pthread_mutex_t *m, const struct timespec *t), (m, t))
IP_ENOSYS(pthread_rwlock_rdlock, (pthread_rwlock_t *l), (l))
IP_ENOSYS(pthread_rwlock_wrlock, (pthread_rwlock_t *l), (l))
IP_ENOSYS(pthread_rwlock_timedrdlock, (pthread_rwlock_t *l, const struct timespec *t), (l, t))
IP_ENOSYS(pthread_rwlock_timedwrlock, (pthread_rwlock_t *l, const struct timespec *t), (l, t))
IP_ENOSYS(pthread_spin_lock, (pthread_spinlock_t *l), (l))
IP_ENOSYS(pthread_cond_wait, (pthread_cond_t *c, pthread_mutex_t *m), (c, m))
IP_ENOSYS(pthread_cond_timedwait, (pthread_cond_t *c, pthread_mutex_t *m, const struct timespec *t), (c, m, t))
IP_ENOSYS(pthread_join, (pthread_t t, void **r), (t, r))
IP_ERR_M1(sem_wait, (sem_t *s), (s))
IP_ERR_M1(sem_timedwait, (sem_t *s, const struct timespec *t), (s, t))
IP_WRAP(int, nanosleep, real_nanosleep, (const struct timespec *req, struct timespec *rem), (req, rem), return (int)syscall(SYS_nanosleep, req, rem))
IP_WRAP(int, clock_nanosleep, real_clock_nanosleep, (clockid_t id, int fl, const struct timespec *req, struct timespec *rem), (id, fl, req, rem),
        long r = syscall(SYS_clock_nanosleep, id, fl, req, rem); return r == 0 ? 0 : (errno ? errno : ENOSYS))
IP_ERR_M1(usleep, (useconds_t u), (u))
IP_WRAP(unsigned int, sleep, real_sleep, (unsigned int s), (s), return s)
IP_WRAP(int, sched_yield, real_sched_yield, (void), (), return (int)syscall(SYS_sched_yield))
IP_ERR_M1(poll, (struct pollfd *f, nfds_t n, int t), (f, n, t))
IP_ERR_M1(ppoll, (struct pollfd *f, nfds_t n, const struct timespec *t, const sigset_t *s), (f, n, t, s))
IP_ERR_M1(select, (int n, fd_set *r, fd_set *w, fd_set *e, struct timeval *tv), (n, r, w, e, tv))
IP_ERR_M1(epoll_wait, (int fd, struct epoll_event *e, int m, int t), (fd, e, m, t))
IP_ERR_M1(pause, (void), ())

int __poll_chk(struct pollfd *fds, nfds_t nfds, int tmo, size_t fdslen) {
  check_rt("__poll_chk"); ensure_initialized();
  if (real_poll_chk) return real_poll_chk(fds, nfds, tmo, fdslen);
  if (!adsp_s_ip_chk_bounds((int64_t)nfds, (int64_t)sizeof(struct pollfd), (int64_t)fdslen)) abort();
  if (!real_poll) { errno = ENOSYS; return -1; }
  return real_poll(fds, nfds, tmo);
}
int __ppoll_chk(struct pollfd *fds, nfds_t nfds, const struct timespec *tmo, const sigset_t *sig, size_t fdslen) {
  check_rt("__ppoll_chk"); ensure_initialized();
  if (real_ppoll_chk) return real_ppoll_chk(fds, nfds, tmo, sig, fdslen);
  if (!adsp_s_ip_chk_bounds((int64_t)nfds, (int64_t)sizeof(struct pollfd), (int64_t)fdslen)) abort();
  if (!real_ppoll) { errno = ENOSYS; return -1; }
  return real_ppoll(fds, nfds, tmo, sig);
}

/* --- I/O and glibc FORTIFY aliases --- */
#define IP_OPEN_VA(NAME, REAL) \
  int NAME(const char *p, int fl, ...) { \
    check_rt(#NAME); ensure_initialized(); \
    if (open_needs_mode(fl)) { \
      va_list ap; va_start(ap, fl); mode_t m = (mode_t)va_arg(ap, unsigned int); va_end(ap); \
      return REAL ? REAL(p, fl, m) : (int)syscall(SYS_openat, AT_FDCWD, p, fl, m); \
    } \
    return REAL ? REAL(p, fl) : (int)syscall(SYS_openat, AT_FDCWD, p, fl, 0); \
  }
#define IP_OPENAT_VA(NAME, REAL) \
  int NAME(int dfd, const char *p, int fl, ...) { \
    check_rt(#NAME); ensure_initialized(); \
    if (open_needs_mode(fl)) { \
      va_list ap; va_start(ap, fl); mode_t m = (mode_t)va_arg(ap, unsigned int); va_end(ap); \
      return REAL ? REAL(dfd, p, fl, m) : (int)syscall(SYS_openat, dfd, p, fl, m); \
    } \
    return REAL ? REAL(dfd, p, fl) : (int)syscall(SYS_openat, dfd, p, fl, 0); \
  }
IP_OPEN_VA(open, real_open)
IP_OPEN_VA(open64, real_open64)
IP_OPENAT_VA(openat, real_openat)
IP_OPENAT_VA(openat64, real_openat64)

IP_WRAP(int, __open_2, real_open_2, (const char *p, int fl), (p, fl), return (int)syscall(SYS_openat, AT_FDCWD, p, fl, 0))
IP_WRAP(int, __open64_2, real_open64_2, (const char *p, int fl), (p, fl), return (int)syscall(SYS_openat, AT_FDCWD, p, fl, 0))
IP_WRAP(int, __openat_2, real_openat_2, (int dfd, const char *p, int fl), (dfd, p, fl), return (int)syscall(SYS_openat, dfd, p, fl, 0))
IP_WRAP(int, __openat64_2, real_openat64_2, (int dfd, const char *p, int fl), (dfd, p, fl), return (int)syscall(SYS_openat, dfd, p, fl, 0))
IP_WRAP(int, close, real_close, (int fd), (fd), return (int)syscall(SYS_close, fd))
IP_WRAP(ssize_t, read, real_read, (int fd, void *b, size_t n), (fd, b, n), return (ssize_t)syscall(SYS_read, fd, b, n))
IP_WRAP(ssize_t, pread, real_pread, (int fd, void *b, size_t n, off_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_WRAP(ssize_t, pread64, real_pread64, (int fd, void *b, size_t n, off64_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_WRAP(ssize_t, write, real_write, (int fd, const void *b, size_t n), (fd, b, n), return (ssize_t)syscall(SYS_write, fd, b, n))
IP_WRAP(ssize_t, pwrite, real_pwrite, (int fd, const void *b, size_t n, off_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pwrite64, fd, b, n, o))
IP_WRAP(ssize_t, pwrite64, real_pwrite64, (int fd, const void *b, size_t n, off64_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pwrite64, fd, b, n, o))
IP_WRAP(ssize_t, writev, real_writev, (int fd, const struct iovec *i, int c), (fd, i, c), return (ssize_t)syscall(SYS_writev, fd, i, c))

ssize_t __read_chk(int fd, void *b, size_t n, size_t bl) {
  check_rt("__read_chk"); ensure_initialized();
  if (real_read_chk) return real_read_chk(fd, b, n, bl);
  if (!adsp_s_ip_chk_bounds((int64_t)n, 1, (int64_t)bl)) abort();
  return (ssize_t)syscall(SYS_read, fd, b, n);
}
ssize_t __pread_chk(int fd, void *b, size_t n, off_t o, size_t bl) {
  check_rt("__pread_chk"); ensure_initialized();
  if (real_pread_chk) return real_pread_chk(fd, b, n, o, bl);
  if (!adsp_s_ip_chk_bounds((int64_t)n, 1, (int64_t)bl)) abort();
  return (ssize_t)syscall(SYS_pread64, fd, b, n, o);
}
ssize_t __pread64_chk(int fd, void *b, size_t n, off64_t o, size_t bl) {
  check_rt("__pread64_chk"); ensure_initialized();
  if (real_pread64_chk) return real_pread64_chk(fd, b, n, o, bl);
  if (!adsp_s_ip_chk_bounds((int64_t)n, 1, (int64_t)bl)) abort();
  return (ssize_t)syscall(SYS_pread64, fd, b, n, o);
}

IP_WRAP(FILE *, fopen, real_fopen, (const char *p, const char *m), (p, m), return NULL)
IP_WRAP(FILE *, fopen64, real_fopen64, (const char *p, const char *m), (p, m), return NULL)
IP_WRAP(int, fclose, real_fclose, (FILE *s), (s), return EOF)
IP_WRAP(size_t, fwrite, real_fwrite, (const void *p, size_t sz, size_t n, FILE *s), (p, sz, n, s), return 0u)
IP_WRAP(size_t, fread, real_fread, (void *p, size_t sz, size_t n, FILE *s), (p, sz, n, s), return 0u)
size_t (fread_unlocked)(void *p, size_t sz, size_t n, FILE *s) {
  check_rt("fread_unlocked"); ensure_initialized();
  return real_fread_unlocked ? real_fread_unlocked(p, sz, n, s) : (real_fread ? real_fread(p, sz, n, s) : 0u);
}
size_t __fread_chk(void *p, size_t pl, size_t sz, size_t n, FILE *s) {
  check_rt("__fread_chk"); ensure_initialized();
  if (real_fread_chk) return real_fread_chk(p, pl, sz, n, s);
  if (!adsp_s_ip_chk_bounds((int64_t)n, (int64_t)sz, (int64_t)pl)) abort();
  return real_fread ? real_fread(p, sz, n, s) : 0u;
}
size_t __fread_unlocked_chk(void *p, size_t pl, size_t sz, size_t n, FILE *s) {
  check_rt("__fread_unlocked_chk"); ensure_initialized();
  if (real_fread_unlocked_chk) return real_fread_unlocked_chk(p, pl, sz, n, s);
  if (!adsp_s_ip_chk_bounds((int64_t)n, (int64_t)sz, (int64_t)pl)) abort();
  return real_fread_unlocked ? real_fread_unlocked(p, sz, n, s) : (real_fread ? real_fread(p, sz, n, s) : 0u);
}

int vfprintf(FILE *s, const char *f, va_list ap) { check_rt("vfprintf"); ensure_initialized(); return real_vfprintf ? real_vfprintf(s, f, ap) : -1; }
int vprintf(const char *f, va_list ap) { check_rt("vprintf"); ensure_initialized(); return real_vfprintf ? real_vfprintf(stdout, f, ap) : -1; }
int fprintf(FILE *s, const char *f, ...) { check_rt("fprintf"); ensure_initialized(); if (!real_vfprintf) return -1; va_list ap; va_start(ap, f); int r = real_vfprintf(s, f, ap); va_end(ap); return r; }
int printf(const char *f, ...) { check_rt("printf"); ensure_initialized(); if (!real_vfprintf) return -1; va_list ap; va_start(ap, f); int r = real_vfprintf(stdout, f, ap); va_end(ap); return r; }
int dprintf(int fd, const char *f, ...) { check_rt("dprintf"); ensure_initialized(); if (!real_vdprintf) return -1; va_list ap; va_start(ap, f); int r = real_vdprintf(fd, f, ap); va_end(ap); return r; }
int __printf_chk(int fl, const char *f, ...) { check_rt("__printf_chk"); ensure_initialized(); if (!real_vfprintf_chk && !real_vfprintf) return -1; va_list ap; va_start(ap, f); int r = real_vfprintf_chk ? real_vfprintf_chk(stdout, fl, f, ap) : real_vfprintf(stdout, f, ap); va_end(ap); return r; }
int __fprintf_chk(FILE *s, int fl, const char *f, ...) { check_rt("__fprintf_chk"); ensure_initialized(); if (!real_vfprintf_chk && !real_vfprintf) return -1; va_list ap; va_start(ap, f); int r = real_vfprintf_chk ? real_vfprintf_chk(s, fl, f, ap) : real_vfprintf(s, f, ap); va_end(ap); return r; }
int __vprintf_chk(int fl, const char *f, va_list ap) { check_rt("__vprintf_chk"); ensure_initialized(); return real_vfprintf_chk ? real_vfprintf_chk(stdout, fl, f, ap) : (real_vfprintf ? real_vfprintf(stdout, f, ap) : -1); }
int __vfprintf_chk(FILE *s, int fl, const char *f, va_list ap) { check_rt("__vfprintf_chk"); ensure_initialized(); return real_vfprintf_chk ? real_vfprintf_chk(s, fl, f, ap) : (real_vfprintf ? real_vfprintf(s, f, ap) : -1); }
int __dprintf_chk(int fd, int fl, const char *f, ...) { check_rt("__dprintf_chk"); ensure_initialized(); if (!real_vdprintf_chk && !real_vdprintf) return -1; va_list ap; va_start(ap, f); int r = real_vdprintf_chk ? real_vdprintf_chk(fd, fl, f, ap) : real_vdprintf(fd, f, ap); va_end(ap); return r; }
int __vdprintf_chk(int fd, int fl, const char *f, va_list ap) { check_rt("__vdprintf_chk"); ensure_initialized(); return real_vdprintf_chk ? real_vdprintf_chk(fd, fl, f, ap) : (real_vdprintf ? real_vdprintf(fd, f, ap) : -1); }

IP_WRAP(int, puts, real_puts, (const char *s), (s), return EOF)
IP_WRAP(int, fputs, real_fputs, (const char *s, FILE *st), (s, st), return EOF)
IP_WRAP(int, putchar, real_putchar, (int c), (c), return EOF)
IP_WRAP(int, fputc, real_fputc, (int c, FILE *st), (c, st), return EOF)
int (putc)(int c, FILE *st) { check_rt("putc"); ensure_initialized(); return real_putc ? real_putc(c, st) : EOF; }
IP_WRAP(int, _IO_putc, real_io_putc, (int c, FILE *st), (c, st), return EOF)
IP_WRAP(int, fflush, real_fflush, (FILE *st), (st), return EOF)
