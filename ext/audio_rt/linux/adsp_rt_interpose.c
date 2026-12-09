/* ext/audio_rt/linux/adsp_rt_interpose.c -- LD_PRELOAD real-time-safety interposer for Linux
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md section 6.7).
 *
 * Aborts immediately (raw SYS_write + abort()) when any intercepted allocation, lock, sleep,
 * blocking wait, or I/O function (including glibc _FORTIFY_SOURCE aliases) is called on a thread
 * currently inside an adsp_rt_enter_callback() .. adsp_rt_leave_callback() scope.
 *
 * Uses a single-writer atomic 3-state initialization gate (0=uninit, 1=init, 2=ready), initial-exec
 * TLS to avoid __tls_get_addr inside callbacks, memcpy-based dlsym loading (strict-aliasing safe),
 * and a max_align_t size-tagged bootstrap arena for dlsym() re-entrancy.
 *
 * Build:
 *   clang -O2 -shared -fPIC -Wall -Wextra -Werror \
 *     ext/audio_rt/linux/adsp_rt_interpose.c -ldl -pthread -o libadsp_rt_interpose.so
 */
#define _GNU_SOURCE
#undef _FORTIFY_SOURCE
#include "adsp_rt_interpose.h"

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

/* Initial-exec TLS ensures callback depth checks never reach __tls_get_addr. */
static _Thread_local __attribute__((tls_model("initial-exec"))) int g_cb_depth = 0;
static _Thread_local __attribute__((tls_model("initial-exec"))) int g_resolving = 0;

/* Single-writer init state: 0 = uninitialized, 1 = resolving, 2 = ready. */
static int g_init_state = 0;

/* Aligned, size-tagged static bootstrap arena for allocator re-entrancy during dlsym(). */
#define BOOT_ARENA_BYTES 65536u
#define BOOT_ALIGN 16u
static _Alignas(max_align_t) unsigned char g_boot_buf[BOOT_ARENA_BYTES];
static size_t g_boot_off = 0;

static int is_boot_ptr(const void *p) {
  uintptr_t a = (uintptr_t)p;
  uintptr_t lo = (uintptr_t)g_boot_buf;
  return a >= lo && a < lo + BOOT_ARENA_BYTES;
}

static void *boot_alloc(size_t sz, int zero) {
  if (sz > BOOT_ARENA_BYTES - 32u) return NULL;
  size_t req = (sz == 0u) ? BOOT_ALIGN : sz;
  size_t total = BOOT_ALIGN + ((req + (BOOT_ALIGN - 1u)) & ~(size_t)(BOOT_ALIGN - 1u));
  size_t cur = __atomic_load_n(&g_boot_off, __ATOMIC_RELAXED);
  for (;;) {
    if (total > BOOT_ARENA_BYTES || cur > BOOT_ARENA_BYTES - total) return NULL;
    if (__atomic_compare_exchange_n(&g_boot_off, &cur, cur + total, 1,
                                    __ATOMIC_RELAXED, __ATOMIC_RELAXED)) {
      unsigned char *base = g_boot_buf + cur;
      memcpy(base, &sz, sizeof(sz));
      void *payload = base + BOOT_ALIGN;
      if (zero) memset(payload, 0, req);
      return payload;
    }
  }
}

static size_t boot_alloc_size(const void *p) {
  uintptr_t a = (uintptr_t)p;
  uintptr_t lo = (uintptr_t)g_boot_buf;
  if (a < lo + BOOT_ALIGN || a >= lo + BOOT_ARENA_BYTES) return 0u;
  const unsigned char *base = (const unsigned char *)p - BOOT_ALIGN;
  size_t sz = 0u;
  memcpy(&sz, base, sizeof(sz));
  return sz;
}

/* Resolved real libc function pointers (published atomically via g_init_state == 2). */
static void *(*real_malloc)(size_t) = NULL;
static void *(*real_calloc)(size_t, size_t) = NULL;
static void *(*real_realloc)(void *, size_t) = NULL;
static void *(*real_reallocarray)(void *, size_t, size_t) = NULL;
static void (*real_free)(void *) = NULL;
static int (*real_posix_memalign)(void **, size_t, size_t) = NULL;
static void *(*real_aligned_alloc)(size_t, size_t) = NULL;
static void *(*real_memalign)(size_t, size_t) = NULL;
static void *(*real_valloc)(size_t) = NULL;
static void *(*real_mmap)(void *, size_t, int, int, int, off_t) = NULL;
static void *(*real_mmap64)(void *, size_t, int, int, int, off64_t) = NULL;
static int (*real_munmap)(void *, size_t) = NULL;
static void *(*real_mremap)(void *, size_t, size_t, int, ...) = NULL;

static int (*real_pthread_mutex_lock)(pthread_mutex_t *) = NULL;
static int (*real_pthread_mutex_trylock)(pthread_mutex_t *) = NULL;
static int (*real_pthread_mutex_timedlock)(pthread_mutex_t *, const struct timespec *) = NULL;
static int (*real_pthread_rwlock_rdlock)(pthread_rwlock_t *) = NULL;
static int (*real_pthread_rwlock_wrlock)(pthread_rwlock_t *) = NULL;
static int (*real_pthread_rwlock_timedrdlock)(pthread_rwlock_t *, const struct timespec *) = NULL;
static int (*real_pthread_rwlock_timedwrlock)(pthread_rwlock_t *, const struct timespec *) = NULL;
static int (*real_pthread_spin_lock)(pthread_spinlock_t *) = NULL;
static int (*real_pthread_cond_wait)(pthread_cond_t *, pthread_mutex_t *) = NULL;
static int (*real_pthread_cond_timedwait)(pthread_cond_t *, pthread_mutex_t *, const struct timespec *) = NULL;
static int (*real_sem_wait)(sem_t *) = NULL;
static int (*real_sem_timedwait)(sem_t *, const struct timespec *) = NULL;
static int (*real_pthread_join)(pthread_t, void **) = NULL;

static int (*real_nanosleep)(const struct timespec *, struct timespec *) = NULL;
static int (*real_clock_nanosleep)(clockid_t, int, const struct timespec *, struct timespec *) = NULL;
static int (*real_usleep)(useconds_t) = NULL;
static unsigned int (*real_sleep)(unsigned int) = NULL;
static int (*real_sched_yield)(void) = NULL;
static int (*real_poll)(struct pollfd *, nfds_t, int) = NULL;
static int (*real_poll_chk)(struct pollfd *, nfds_t, int, size_t) = NULL;
static int (*real_ppoll)(struct pollfd *, nfds_t, const struct timespec *, const sigset_t *) = NULL;
static int (*real_ppoll_chk)(struct pollfd *, nfds_t, const struct timespec *, const sigset_t *, size_t) = NULL;
static int (*real_select)(int, fd_set *, fd_set *, fd_set *, struct timeval *) = NULL;
static int (*real_epoll_wait)(int, struct epoll_event *, int, int) = NULL;
static int (*real_pause)(void) = NULL;

static int (*real_open)(const char *, int, ...) = NULL;
static int (*real_open64)(const char *, int, ...) = NULL;
static int (*real_openat)(int, const char *, int, ...) = NULL;
static int (*real_openat64)(int, const char *, int, ...) = NULL;
static int (*real_open_2)(const char *, int) = NULL;
static int (*real_open64_2)(const char *, int) = NULL;
static int (*real_openat_2)(int, const char *, int) = NULL;
static int (*real_openat64_2)(int, const char *, int) = NULL;
static int (*real_close)(int) = NULL;
static ssize_t (*real_read)(int, void *, size_t) = NULL;
static ssize_t (*real_read_chk)(int, void *, size_t, size_t) = NULL;
static ssize_t (*real_pread)(int, void *, size_t, off_t) = NULL;
static ssize_t (*real_pread64)(int, void *, size_t, off64_t) = NULL;
static ssize_t (*real_pread_chk)(int, void *, size_t, off_t, size_t) = NULL;
static ssize_t (*real_pread64_chk)(int, void *, size_t, off64_t, size_t) = NULL;
static ssize_t (*real_write)(int, const void *, size_t) = NULL;
static ssize_t (*real_pwrite)(int, const void *, size_t, off_t) = NULL;
static ssize_t (*real_pwrite64)(int, const void *, size_t, off64_t) = NULL;
static ssize_t (*real_writev)(int, const struct iovec *, int) = NULL;
static FILE *(*real_fopen)(const char *, const char *) = NULL;
static FILE *(*real_fopen64)(const char *, const char *) = NULL;
static int (*real_fclose)(FILE *) = NULL;
static size_t (*real_fwrite)(const void *, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread)(void *, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread_chk)(void *, size_t, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread_unlocked)(void *, size_t, size_t, FILE *) = NULL;
static size_t (*real_fread_unlocked_chk)(void *, size_t, size_t, size_t, FILE *) = NULL;
static int (*real_vfprintf)(FILE *, const char *, va_list) = NULL;
static int (*real_vfprintf_chk)(FILE *, int, const char *, va_list) = NULL;
static int (*real_vdprintf)(int, const char *, va_list) = NULL;
static int (*real_vdprintf_chk)(int, int, const char *, va_list) = NULL;
static int (*real_puts)(const char *) = NULL;
static int (*real_fputs)(const char *, FILE *) = NULL;
static int (*real_putchar)(int) = NULL;
static int (*real_fputc)(int, FILE *) = NULL;
static int (*real_putc)(int, FILE *) = NULL;
static int (*real_io_putc)(int, FILE *) = NULL;
static int (*real_fflush)(FILE *) = NULL;

static void raw_write_str(const char *s) {
  size_t n = 0;
  while (s[n] != '\0') n++;
  (void)syscall(SYS_write, 2, s, n);
}

static void adsp_rt_fail(const char *fn_name) {
  g_cb_depth = 0;
  raw_write_str("[ADSP_RT_VIOLATION] ");
  raw_write_str(fn_name);
  raw_write_str(" called inside audio callback\n");
  abort();
}

static void load_sym(void *dst_fn_ptr, const char *name) {
  void *sym = dlsym(RTLD_NEXT, name);
  memcpy(dst_fn_ptr, &sym, sizeof(sym));
}

static void ensure_initialized(void) {
  if (__builtin_expect(__atomic_load_n(&g_init_state, __ATOMIC_ACQUIRE) == 2, 1)) return;
  if (g_resolving) return;

  int expected = 0;
  if (__atomic_compare_exchange_n(&g_init_state, &expected, 1, 0,
                                  __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
    g_resolving = 1;

    load_sym(&real_malloc, "malloc");
    load_sym(&real_calloc, "calloc");
    load_sym(&real_realloc, "realloc");
    load_sym(&real_reallocarray, "reallocarray");
    load_sym(&real_free, "free");
    load_sym(&real_posix_memalign, "posix_memalign");
    load_sym(&real_aligned_alloc, "aligned_alloc");
    load_sym(&real_memalign, "memalign");
    load_sym(&real_valloc, "valloc");
    load_sym(&real_mmap, "mmap");
    load_sym(&real_mmap64, "mmap64");
    load_sym(&real_munmap, "munmap");
    load_sym(&real_mremap, "mremap");

    load_sym(&real_pthread_mutex_lock, "pthread_mutex_lock");
    load_sym(&real_pthread_mutex_trylock, "pthread_mutex_trylock");
    load_sym(&real_pthread_mutex_timedlock, "pthread_mutex_timedlock");
    load_sym(&real_pthread_rwlock_rdlock, "pthread_rwlock_rdlock");
    load_sym(&real_pthread_rwlock_wrlock, "pthread_rwlock_wrlock");
    load_sym(&real_pthread_rwlock_timedrdlock, "pthread_rwlock_timedrdlock");
    load_sym(&real_pthread_rwlock_timedwrlock, "pthread_rwlock_timedwrlock");
    load_sym(&real_pthread_spin_lock, "pthread_spin_lock");
    load_sym(&real_pthread_cond_wait, "pthread_cond_wait");
    load_sym(&real_pthread_cond_timedwait, "pthread_cond_timedwait");
    load_sym(&real_sem_wait, "sem_wait");
    load_sym(&real_sem_timedwait, "sem_timedwait");
    load_sym(&real_pthread_join, "pthread_join");

    load_sym(&real_nanosleep, "nanosleep");
    load_sym(&real_clock_nanosleep, "clock_nanosleep");
    load_sym(&real_usleep, "usleep");
    load_sym(&real_sleep, "sleep");
    load_sym(&real_sched_yield, "sched_yield");
    load_sym(&real_poll, "poll");
    load_sym(&real_poll_chk, "__poll_chk");
    load_sym(&real_ppoll, "ppoll");
    load_sym(&real_ppoll_chk, "__ppoll_chk");
    load_sym(&real_select, "select");
    load_sym(&real_epoll_wait, "epoll_wait");
    load_sym(&real_pause, "pause");

    load_sym(&real_open, "open");
    load_sym(&real_open64, "open64");
    load_sym(&real_openat, "openat");
    load_sym(&real_openat64, "openat64");
    load_sym(&real_open_2, "__open_2");
    load_sym(&real_open64_2, "__open64_2");
    load_sym(&real_openat_2, "__openat_2");
    load_sym(&real_openat64_2, "__openat64_2");
    load_sym(&real_close, "close");
    load_sym(&real_read, "read");
    load_sym(&real_read_chk, "__read_chk");
    load_sym(&real_pread, "pread");
    load_sym(&real_pread64, "pread64");
    load_sym(&real_pread_chk, "__pread_chk");
    load_sym(&real_pread64_chk, "__pread64_chk");
    load_sym(&real_write, "write");
    load_sym(&real_pwrite, "pwrite");
    load_sym(&real_pwrite64, "pwrite64");
    load_sym(&real_writev, "writev");
    load_sym(&real_fopen, "fopen");
    load_sym(&real_fopen64, "fopen64");
    load_sym(&real_fclose, "fclose");
    load_sym(&real_fwrite, "fwrite");
    load_sym(&real_fread, "fread");
    load_sym(&real_fread_chk, "__fread_chk");
    load_sym(&real_fread_unlocked, "fread_unlocked");
    load_sym(&real_fread_unlocked_chk, "__fread_unlocked_chk");
    load_sym(&real_vfprintf, "vfprintf");
    load_sym(&real_vfprintf_chk, "__vfprintf_chk");
    load_sym(&real_vdprintf, "vdprintf");
    load_sym(&real_vdprintf_chk, "__vdprintf_chk");
    load_sym(&real_puts, "puts");
    load_sym(&real_fputs, "fputs");
    load_sym(&real_putchar, "putchar");
    load_sym(&real_fputc, "fputc");
    load_sym(&real_putc, "putc");
    load_sym(&real_io_putc, "_IO_putc");
    load_sym(&real_fflush, "fflush");

    g_resolving = 0;
    __atomic_store_n(&g_init_state, 2, __ATOMIC_RELEASE);
  } else {
    while (__atomic_load_n(&g_init_state, __ATOMIC_ACQUIRE) != 2) {
#if defined(__x86_64__)
      __builtin_ia32_pause();
#elif defined(__aarch64__)
      __asm__ __volatile__("yield");
#endif
    }
  }
}

__attribute__((constructor))
static void adsp_rt_interpose_init(void) {
  ensure_initialized();
}

void adsp_rt_enter_callback(void) {
  ensure_initialized();
  g_cb_depth++;
}

void adsp_rt_leave_callback(void) {
  if (g_cb_depth > 0) g_cb_depth--;
}

int adsp_rt_in_callback(void) {
  return g_cb_depth > 0 ? 1 : 0;
}

static inline void check_rt(const char *fn_name) {
  if (__builtin_expect(g_cb_depth > 0 && !g_resolving, 0)) {
    adsp_rt_fail(fn_name);
  }
}

static inline int open_needs_mode(int flags) {
  if ((flags & O_CREAT) != 0) return 1;
#ifdef O_TMPFILE
  if ((flags & O_TMPFILE) == O_TMPFILE) return 1;
#endif
  return 0;
}

/* --- Allocations --- */

void *malloc(size_t sz) {
  check_rt("malloc");
  ensure_initialized();
  if (g_resolving || !real_malloc) return boot_alloc(sz, 0);
  return real_malloc(sz);
}

void *calloc(size_t nmemb, size_t sz) {
  check_rt("calloc");
  ensure_initialized();
  if (g_resolving || !real_calloc) {
    if (nmemb != 0u && sz > SIZE_MAX / nmemb) return NULL;
    return boot_alloc(nmemb * sz, 1);
  }
  return real_calloc(nmemb, sz);
}

void *realloc(void *ptr, size_t sz) {
  check_rt("realloc");
  ensure_initialized();
  if (is_boot_ptr(ptr)) {
    size_t old_sz = boot_alloc_size(ptr);
    void *nptr = (!g_resolving && real_malloc) ? real_malloc(sz) : boot_alloc(sz, 0);
    if (nptr && old_sz > 0u) {
      size_t cp = (sz < old_sz) ? sz : old_sz;
      memcpy(nptr, ptr, cp);
    }
    return nptr;
  }
  if (g_resolving || !real_realloc) {
    return (ptr == NULL) ? boot_alloc(sz, 0) : NULL;
  }
  return real_realloc(ptr, sz);
}

void *reallocarray(void *ptr, size_t nmemb, size_t sz) {
  check_rt("reallocarray");
  ensure_initialized();
  if (nmemb != 0u && sz > SIZE_MAX / nmemb) {
    errno = ENOMEM;
    return NULL;
  }
  size_t total = nmemb * sz;
  if (is_boot_ptr(ptr)) return realloc(ptr, total);
  if (g_resolving) {
    return (ptr == NULL) ? boot_alloc(total, 0) : NULL;
  }
  if (!real_reallocarray) {
    return real_realloc ? real_realloc(ptr, total) : NULL;
  }
  return real_reallocarray(ptr, nmemb, sz);
}

void free(void *ptr) {
  check_rt("free");
  if (!ptr || is_boot_ptr(ptr)) return;
  ensure_initialized();
  if (!g_resolving && real_free) real_free(ptr);
}

int posix_memalign(void **memptr, size_t alignment, size_t sz) {
  check_rt("posix_memalign");
  ensure_initialized();
  if (!real_posix_memalign) return ENOMEM;
  return real_posix_memalign(memptr, alignment, sz);
}

void *aligned_alloc(size_t alignment, size_t sz) {
  check_rt("aligned_alloc");
  ensure_initialized();
  if (!real_aligned_alloc) return NULL;
  return real_aligned_alloc(alignment, sz);
}

void *memalign(size_t alignment, size_t sz) {
  check_rt("memalign");
  ensure_initialized();
  if (!real_memalign) return NULL;
  return real_memalign(alignment, sz);
}

void *valloc(size_t sz) {
  check_rt("valloc");
  ensure_initialized();
  if (!real_valloc) return NULL;
  return real_valloc(sz);
}

void *mmap(void *addr, size_t length, int prot, int flags, int fd, off_t offset) {
  check_rt("mmap");
  ensure_initialized();
  if (!real_mmap) {
    return (void *)syscall(SYS_mmap, addr, length, prot, flags, fd, offset);
  }
  return real_mmap(addr, length, prot, flags, fd, offset);
}

void *mmap64(void *addr, size_t length, int prot, int flags, int fd, off64_t offset) {
  check_rt("mmap64");
  ensure_initialized();
  if (!real_mmap64) {
    return (void *)syscall(SYS_mmap, addr, length, prot, flags, fd, offset);
  }
  return real_mmap64(addr, length, prot, flags, fd, offset);
}

int munmap(void *addr, size_t length) {
  check_rt("munmap");
  ensure_initialized();
  if (!real_munmap) return (int)syscall(SYS_munmap, addr, length);
  return real_munmap(addr, length);
}

void *mremap(void *old_addr, size_t old_sz, size_t new_sz, int flags, ...) {
  check_rt("mremap");
  ensure_initialized();
  if ((flags & MREMAP_FIXED) != 0) {
    va_list ap;
    va_start(ap, flags);
    void *new_addr = va_arg(ap, void *);
    va_end(ap);
    if (!real_mremap) return (void *)syscall(SYS_mremap, old_addr, old_sz, new_sz, flags, new_addr);
    return real_mremap(old_addr, old_sz, new_sz, flags, new_addr);
  }
  if (!real_mremap) return (void *)syscall(SYS_mremap, old_addr, old_sz, new_sz, flags);
  return real_mremap(old_addr, old_sz, new_sz, flags);
}

/* --- Locks and Waits --- */

int pthread_mutex_lock(pthread_mutex_t *m) {
  check_rt("pthread_mutex_lock");
  ensure_initialized();
  if (!real_pthread_mutex_lock) return ENOSYS;
  return real_pthread_mutex_lock(m);
}

int pthread_mutex_trylock(pthread_mutex_t *m) {
  check_rt("pthread_mutex_trylock");
  ensure_initialized();
  if (!real_pthread_mutex_trylock) return ENOSYS;
  return real_pthread_mutex_trylock(m);
}

int pthread_mutex_timedlock(pthread_mutex_t *m, const struct timespec *abstime) {
  check_rt("pthread_mutex_timedlock");
  ensure_initialized();
  if (!real_pthread_mutex_timedlock) return ENOSYS;
  return real_pthread_mutex_timedlock(m, abstime);
}

int pthread_rwlock_rdlock(pthread_rwlock_t *l) {
  check_rt("pthread_rwlock_rdlock");
  ensure_initialized();
  if (!real_pthread_rwlock_rdlock) return ENOSYS;
  return real_pthread_rwlock_rdlock(l);
}

int pthread_rwlock_wrlock(pthread_rwlock_t *l) {
  check_rt("pthread_rwlock_wrlock");
  ensure_initialized();
  if (!real_pthread_rwlock_wrlock) return ENOSYS;
  return real_pthread_rwlock_wrlock(l);
}

int pthread_rwlock_timedrdlock(pthread_rwlock_t *l, const struct timespec *abstime) {
  check_rt("pthread_rwlock_timedrdlock");
  ensure_initialized();
  if (!real_pthread_rwlock_timedrdlock) return ENOSYS;
  return real_pthread_rwlock_timedrdlock(l, abstime);
}

int pthread_rwlock_timedwrlock(pthread_rwlock_t *l, const struct timespec *abstime) {
  check_rt("pthread_rwlock_timedwrlock");
  ensure_initialized();
  if (!real_pthread_rwlock_timedwrlock) return ENOSYS;
  return real_pthread_rwlock_timedwrlock(l, abstime);
}

int pthread_spin_lock(pthread_spinlock_t *l) {
  check_rt("pthread_spin_lock");
  ensure_initialized();
  if (!real_pthread_spin_lock) return ENOSYS;
  return real_pthread_spin_lock(l);
}

int pthread_cond_wait(pthread_cond_t *c, pthread_mutex_t *m) {
  check_rt("pthread_cond_wait");
  ensure_initialized();
  if (!real_pthread_cond_wait) return ENOSYS;
  return real_pthread_cond_wait(c, m);
}

int pthread_cond_timedwait(pthread_cond_t *c, pthread_mutex_t *m, const struct timespec *abstime) {
  check_rt("pthread_cond_timedwait");
  ensure_initialized();
  if (!real_pthread_cond_timedwait) return ENOSYS;
  return real_pthread_cond_timedwait(c, m, abstime);
}

int sem_wait(sem_t *s) {
  check_rt("sem_wait");
  ensure_initialized();
  if (!real_sem_wait) { errno = ENOSYS; return -1; }
  return real_sem_wait(s);
}

int sem_timedwait(sem_t *s, const struct timespec *abstime) {
  check_rt("sem_timedwait");
  ensure_initialized();
  if (!real_sem_timedwait) { errno = ENOSYS; return -1; }
  return real_sem_timedwait(s, abstime);
}

int pthread_join(pthread_t thread, void **retval) {
  check_rt("pthread_join");
  ensure_initialized();
  if (!real_pthread_join) return ENOSYS;
  return real_pthread_join(thread, retval);
}

/* --- Sleeps and Blocking Calls --- */

int nanosleep(const struct timespec *req, struct timespec *rem) {
  check_rt("nanosleep");
  ensure_initialized();
  if (!real_nanosleep) return (int)syscall(SYS_nanosleep, req, rem);
  return real_nanosleep(req, rem);
}

int clock_nanosleep(clockid_t clockid, int flags, const struct timespec *req, struct timespec *rem) {
  check_rt("clock_nanosleep");
  ensure_initialized();
  if (!real_clock_nanosleep) {
    long r = syscall(SYS_clock_nanosleep, clockid, flags, req, rem);
    return (r == 0) ? 0 : (errno ? errno : ENOSYS);
  }
  return real_clock_nanosleep(clockid, flags, req, rem);
}

int usleep(useconds_t usec) {
  check_rt("usleep");
  ensure_initialized();
  if (!real_usleep) { errno = ENOSYS; return -1; }
  return real_usleep(usec);
}

unsigned int sleep(unsigned int seconds) {
  check_rt("sleep");
  ensure_initialized();
  if (!real_sleep) return seconds;
  return real_sleep(seconds);
}

int sched_yield(void) {
  check_rt("sched_yield");
  ensure_initialized();
  if (!real_sched_yield) return (int)syscall(SYS_sched_yield);
  return real_sched_yield();
}

int poll(struct pollfd *fds, nfds_t nfds, int timeout) {
  check_rt("poll");
  ensure_initialized();
  if (!real_poll) { errno = ENOSYS; return -1; }
  return real_poll(fds, nfds, timeout);
}

int __poll_chk(struct pollfd *fds, nfds_t nfds, int timeout, size_t fdslen) {
  check_rt("__poll_chk");
  ensure_initialized();
  if (!real_poll_chk) {
    if (nfds > fdslen / sizeof(struct pollfd)) abort();
    if (!real_poll) { errno = ENOSYS; return -1; }
    return real_poll(fds, nfds, timeout);
  }
  return real_poll_chk(fds, nfds, timeout, fdslen);
}

int ppoll(struct pollfd *fds, nfds_t nfds, const struct timespec *tmo_p, const sigset_t *sigmask) {
  check_rt("ppoll");
  ensure_initialized();
  if (!real_ppoll) { errno = ENOSYS; return -1; }
  return real_ppoll(fds, nfds, tmo_p, sigmask);
}

int __ppoll_chk(struct pollfd *fds, nfds_t nfds, const struct timespec *tmo_p,
                const sigset_t *sigmask, size_t fdslen) {
  check_rt("__ppoll_chk");
  ensure_initialized();
  if (!real_ppoll_chk) {
    if (nfds > fdslen / sizeof(struct pollfd)) abort();
    if (!real_ppoll) { errno = ENOSYS; return -1; }
    return real_ppoll(fds, nfds, tmo_p, sigmask);
  }
  return real_ppoll_chk(fds, nfds, tmo_p, sigmask, fdslen);
}

int select(int nfds, fd_set *r, fd_set *w, fd_set *e, struct timeval *tv) {
  check_rt("select");
  ensure_initialized();
  if (!real_select) { errno = ENOSYS; return -1; }
  return real_select(nfds, r, w, e, tv);
}

int epoll_wait(int epfd, struct epoll_event *evs, int maxevents, int timeout) {
  check_rt("epoll_wait");
  ensure_initialized();
  if (!real_epoll_wait) { errno = ENOSYS; return -1; }
  return real_epoll_wait(epfd, evs, maxevents, timeout);
}

int pause(void) {
  check_rt("pause");
  ensure_initialized();
  if (!real_pause) { errno = ENOSYS; return -1; }
  return real_pause();
}

/* --- I/O and glibc FORTIFY Aliases --- */

int open(const char *pathname, int flags, ...) {
  check_rt("open");
  ensure_initialized();
  if (open_needs_mode(flags)) {
    va_list ap;
    va_start(ap, flags);
    mode_t mode = (mode_t)va_arg(ap, unsigned int);
    va_end(ap);
    if (!real_open) return (int)syscall(SYS_openat, AT_FDCWD, pathname, flags, mode);
    return real_open(pathname, flags, mode);
  }
  if (!real_open) return (int)syscall(SYS_openat, AT_FDCWD, pathname, flags, 0);
  return real_open(pathname, flags);
}

int open64(const char *pathname, int flags, ...) {
  check_rt("open64");
  ensure_initialized();
  if (open_needs_mode(flags)) {
    va_list ap;
    va_start(ap, flags);
    mode_t mode = (mode_t)va_arg(ap, unsigned int);
    va_end(ap);
    if (!real_open64) return (int)syscall(SYS_openat, AT_FDCWD, pathname, flags, mode);
    return real_open64(pathname, flags, mode);
  }
  if (!real_open64) return (int)syscall(SYS_openat, AT_FDCWD, pathname, flags, 0);
  return real_open64(pathname, flags);
}

int openat(int dirfd, const char *pathname, int flags, ...) {
  check_rt("openat");
  ensure_initialized();
  if (open_needs_mode(flags)) {
    va_list ap;
    va_start(ap, flags);
    mode_t mode = (mode_t)va_arg(ap, unsigned int);
    va_end(ap);
    if (!real_openat) return (int)syscall(SYS_openat, dirfd, pathname, flags, mode);
    return real_openat(dirfd, pathname, flags, mode);
  }
  if (!real_openat) return (int)syscall(SYS_openat, dirfd, pathname, flags, 0);
  return real_openat(dirfd, pathname, flags);
}

int openat64(int dirfd, const char *pathname, int flags, ...) {
  check_rt("openat64");
  ensure_initialized();
  if (open_needs_mode(flags)) {
    va_list ap;
    va_start(ap, flags);
    mode_t mode = (mode_t)va_arg(ap, unsigned int);
    va_end(ap);
    if (!real_openat64) return (int)syscall(SYS_openat, dirfd, pathname, flags, mode);
    return real_openat64(dirfd, pathname, flags, mode);
  }
  if (!real_openat64) return (int)syscall(SYS_openat, dirfd, pathname, flags, 0);
  return real_openat64(dirfd, pathname, flags);
}

int __open_2(const char *pathname, int flags) {
  check_rt("__open_2");
  ensure_initialized();
  if (!real_open_2) return (int)syscall(SYS_openat, AT_FDCWD, pathname, flags, 0);
  return real_open_2(pathname, flags);
}

int __open64_2(const char *pathname, int flags) {
  check_rt("__open64_2");
  ensure_initialized();
  if (!real_open64_2) return (int)syscall(SYS_openat, AT_FDCWD, pathname, flags, 0);
  return real_open64_2(pathname, flags);
}

int __openat_2(int dirfd, const char *pathname, int flags) {
  check_rt("__openat_2");
  ensure_initialized();
  if (!real_openat_2) return (int)syscall(SYS_openat, dirfd, pathname, flags, 0);
  return real_openat_2(dirfd, pathname, flags);
}

int __openat64_2(int dirfd, const char *pathname, int flags) {
  check_rt("__openat64_2");
  ensure_initialized();
  if (!real_openat64_2) return (int)syscall(SYS_openat, dirfd, pathname, flags, 0);
  return real_openat64_2(dirfd, pathname, flags);
}

int close(int fd) {
  check_rt("close");
  ensure_initialized();
  if (!real_close) return (int)syscall(SYS_close, fd);
  return real_close(fd);
}

ssize_t read(int fd, void *buf, size_t count) {
  check_rt("read");
  ensure_initialized();
  if (!real_read) return (ssize_t)syscall(SYS_read, fd, buf, count);
  return real_read(fd, buf, count);
}

ssize_t __read_chk(int fd, void *buf, size_t nbytes, size_t buflen) {
  check_rt("__read_chk");
  ensure_initialized();
  if (!real_read_chk) {
    if (nbytes > buflen) abort();
    return (ssize_t)syscall(SYS_read, fd, buf, nbytes);
  }
  return real_read_chk(fd, buf, nbytes, buflen);
}

ssize_t pread(int fd, void *buf, size_t count, off_t offset) {
  check_rt("pread");
  ensure_initialized();
  if (!real_pread) return (ssize_t)syscall(SYS_pread64, fd, buf, count, offset);
  return real_pread(fd, buf, count, offset);
}

ssize_t pread64(int fd, void *buf, size_t count, off64_t offset) {
  check_rt("pread64");
  ensure_initialized();
  if (!real_pread64) return (ssize_t)syscall(SYS_pread64, fd, buf, count, offset);
  return real_pread64(fd, buf, count, offset);
}

ssize_t __pread_chk(int fd, void *buf, size_t nbytes, off_t offset, size_t buflen) {
  check_rt("__pread_chk");
  ensure_initialized();
  if (!real_pread_chk) {
    if (nbytes > buflen) abort();
    return (ssize_t)syscall(SYS_pread64, fd, buf, nbytes, offset);
  }
  return real_pread_chk(fd, buf, nbytes, offset, buflen);
}

ssize_t __pread64_chk(int fd, void *buf, size_t nbytes, off64_t offset, size_t buflen) {
  check_rt("__pread64_chk");
  ensure_initialized();
  if (!real_pread64_chk) {
    if (nbytes > buflen) abort();
    return (ssize_t)syscall(SYS_pread64, fd, buf, nbytes, offset);
  }
  return real_pread64_chk(fd, buf, nbytes, offset, buflen);
}

ssize_t write(int fd, const void *buf, size_t count) {
  check_rt("write");
  ensure_initialized();
  if (!real_write) return (ssize_t)syscall(SYS_write, fd, buf, count);
  return real_write(fd, buf, count);
}

ssize_t pwrite(int fd, const void *buf, size_t count, off_t offset) {
  check_rt("pwrite");
  ensure_initialized();
  if (!real_pwrite) return (ssize_t)syscall(SYS_pwrite64, fd, buf, count, offset);
  return real_pwrite(fd, buf, count, offset);
}

ssize_t pwrite64(int fd, const void *buf, size_t count, off64_t offset) {
  check_rt("pwrite64");
  ensure_initialized();
  if (!real_pwrite64) return (ssize_t)syscall(SYS_pwrite64, fd, buf, count, offset);
  return real_pwrite64(fd, buf, count, offset);
}

ssize_t writev(int fd, const struct iovec *iov, int iovcnt) {
  check_rt("writev");
  ensure_initialized();
  if (!real_writev) return (ssize_t)syscall(SYS_writev, fd, iov, iovcnt);
  return real_writev(fd, iov, iovcnt);
}

FILE *fopen(const char *path, const char *mode) {
  check_rt("fopen");
  ensure_initialized();
  if (!real_fopen) return NULL;
  return real_fopen(path, mode);
}

FILE *fopen64(const char *path, const char *mode) {
  check_rt("fopen64");
  ensure_initialized();
  if (!real_fopen64) return NULL;
  return real_fopen64(path, mode);
}

int fclose(FILE *stream) {
  check_rt("fclose");
  ensure_initialized();
  if (!real_fclose) return EOF;
  return real_fclose(stream);
}

size_t fwrite(const void *ptr, size_t size, size_t nmemb, FILE *stream) {
  check_rt("fwrite");
  ensure_initialized();
  if (!real_fwrite) return 0u;
  return real_fwrite(ptr, size, nmemb, stream);
}

size_t fread(void *ptr, size_t size, size_t nmemb, FILE *stream) {
  check_rt("fread");
  ensure_initialized();
  if (!real_fread) return 0u;
  return real_fread(ptr, size, nmemb, stream);
}

size_t __fread_chk(void *ptr, size_t ptrlen, size_t size, size_t nmemb, FILE *stream) {
  check_rt("__fread_chk");
  ensure_initialized();
  if (!real_fread_chk) {
    if (size != 0u && nmemb > ptrlen / size) abort();
    return real_fread ? real_fread(ptr, size, nmemb, stream) : 0u;
  }
  return real_fread_chk(ptr, ptrlen, size, nmemb, stream);
}

size_t (fread_unlocked)(void *ptr, size_t size, size_t nmemb, FILE *stream) {
  check_rt("fread_unlocked");
  ensure_initialized();
  if (!real_fread_unlocked) return real_fread ? real_fread(ptr, size, nmemb, stream) : 0u;
  return real_fread_unlocked(ptr, size, nmemb, stream);
}

size_t __fread_unlocked_chk(void *ptr, size_t ptrlen, size_t size, size_t nmemb, FILE *stream) {
  check_rt("__fread_unlocked_chk");
  ensure_initialized();
  if (!real_fread_unlocked_chk) {
    if (size != 0u && nmemb > ptrlen / size) abort();
    if (real_fread_unlocked) return real_fread_unlocked(ptr, size, nmemb, stream);
    return real_fread ? real_fread(ptr, size, nmemb, stream) : 0u;
  }
  return real_fread_unlocked_chk(ptr, ptrlen, size, nmemb, stream);
}

int vfprintf(FILE *stream, const char *fmt, va_list ap) {
  check_rt("vfprintf");
  ensure_initialized();
  if (!real_vfprintf) return -1;
  return real_vfprintf(stream, fmt, ap);
}

int vprintf(const char *fmt, va_list ap) {
  check_rt("vprintf");
  ensure_initialized();
  if (!real_vfprintf) return -1;
  return real_vfprintf(stdout, fmt, ap);
}

int fprintf(FILE *stream, const char *fmt, ...) {
  check_rt("fprintf");
  ensure_initialized();
  if (!real_vfprintf) return -1;
  va_list ap;
  va_start(ap, fmt);
  int r = real_vfprintf(stream, fmt, ap);
  va_end(ap);
  return r;
}

int printf(const char *fmt, ...) {
  check_rt("printf");
  ensure_initialized();
  if (!real_vfprintf) return -1;
  va_list ap;
  va_start(ap, fmt);
  int r = real_vfprintf(stdout, fmt, ap);
  va_end(ap);
  return r;
}

int dprintf(int fd, const char *fmt, ...) {
  check_rt("dprintf");
  ensure_initialized();
  if (!real_vdprintf) return -1;
  va_list ap;
  va_start(ap, fmt);
  int r = real_vdprintf(fd, fmt, ap);
  va_end(ap);
  return r;
}

/* FORTIFY_SOURCE wrappers: forward flag to libc __vfprintf_chk/__vdprintf_chk when resolved. */
int __printf_chk(int flag, const char *fmt, ...) {
  check_rt("__printf_chk");
  ensure_initialized();
  if (!real_vfprintf_chk && !real_vfprintf) return -1;
  va_list ap;
  va_start(ap, fmt);
  int r = real_vfprintf_chk ? real_vfprintf_chk(stdout, flag, fmt, ap) : real_vfprintf(stdout, fmt, ap);
  va_end(ap);
  return r;
}

int __fprintf_chk(FILE *stream, int flag, const char *fmt, ...) {
  check_rt("__fprintf_chk");
  ensure_initialized();
  if (!real_vfprintf_chk && !real_vfprintf) return -1;
  va_list ap;
  va_start(ap, fmt);
  int r = real_vfprintf_chk ? real_vfprintf_chk(stream, flag, fmt, ap) : real_vfprintf(stream, fmt, ap);
  va_end(ap);
  return r;
}

int __vprintf_chk(int flag, const char *fmt, va_list ap) {
  check_rt("__vprintf_chk");
  ensure_initialized();
  if (real_vfprintf_chk) return real_vfprintf_chk(stdout, flag, fmt, ap);
  if (!real_vfprintf) return -1;
  return real_vfprintf(stdout, fmt, ap);
}

int __vfprintf_chk(FILE *stream, int flag, const char *fmt, va_list ap) {
  check_rt("__vfprintf_chk");
  ensure_initialized();
  if (real_vfprintf_chk) return real_vfprintf_chk(stream, flag, fmt, ap);
  if (!real_vfprintf) return -1;
  return real_vfprintf(stream, fmt, ap);
}

int __dprintf_chk(int fd, int flag, const char *fmt, ...) {
  check_rt("__dprintf_chk");
  ensure_initialized();
  if (!real_vdprintf_chk && !real_vdprintf) return -1;
  va_list ap;
  va_start(ap, fmt);
  int r = real_vdprintf_chk ? real_vdprintf_chk(fd, flag, fmt, ap) : real_vdprintf(fd, fmt, ap);
  va_end(ap);
  return r;
}

int __vdprintf_chk(int fd, int flag, const char *fmt, va_list ap) {
  check_rt("__vdprintf_chk");
  ensure_initialized();
  if (real_vdprintf_chk) return real_vdprintf_chk(fd, flag, fmt, ap);
  if (!real_vdprintf) return -1;
  return real_vdprintf(fd, fmt, ap);
}

int puts(const char *s) {
  check_rt("puts");
  ensure_initialized();
  if (!real_puts) return EOF;
  return real_puts(s);
}

int fputs(const char *s, FILE *stream) {
  check_rt("fputs");
  ensure_initialized();
  if (!real_fputs) return EOF;
  return real_fputs(s, stream);
}

int putchar(int c) {
  check_rt("putchar");
  ensure_initialized();
  if (!real_putchar) return EOF;
  return real_putchar(c);
}

int fputc(int c, FILE *stream) {
  check_rt("fputc");
  ensure_initialized();
  if (!real_fputc) return EOF;
  return real_fputc(c, stream);
}

int (putc)(int c, FILE *stream) {
  check_rt("putc");
  ensure_initialized();
  if (!real_putc) return EOF;
  return real_putc(c, stream);
}

int _IO_putc(int c, FILE *stream) {
  check_rt("_IO_putc");
  ensure_initialized();
  if (!real_io_putc) return EOF;
  return real_io_putc(c, stream);
}

int fflush(FILE *stream) {
  check_rt("fflush");
  ensure_initialized();
  if (!real_fflush) return EOF;
  return real_fflush(stream);
}
