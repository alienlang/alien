/* ext/audio_rt/linux/adsp_rt_interpose.c -- Thin Linux LD_PRELOAD RT-safety interposer delegating to
 * freestanding Typed Alien-S (zero GC, zero UND, STV_HIDDEN): ../native/adsp_interpose_s.aln holds the
 * bootstrap arena, atomic init gate, callback depth, bounds checks and violation text, while
 * adsp_rt_interpose_leaf_s.aln determines allocator precedence, fortified abort or forward behavior,
 * and fallback routes. C handles symbol lookup and presence checks, intercepted signatures and varargs,
 * initial-exec TLS, raw syscall fallbacks and arena pointer translation.
 *
 * Build (with the Typed Alien-S leaves):
 *   build/alien --alien-s --hidden -O2 --verify-ir --file ext/audio_rt/native/adsp_interpose_s.aln \
 *     --out-obj adsp_interpose_s.o --emit-header adsp_interpose_s.h
 *   build/alien --alien-s --hidden -O2 --verify-ir --file ext/audio_rt/linux/adsp_rt_interpose_leaf_s.aln \
 *     --out-obj adsp_rt_interpose_leaf_s.o --emit-header adsp_rt_interpose_leaf_s.h
 *   clang -O2 -D_FORTIFY_SOURCE=2 -DADSP_INTERPOSE_USE_S=1 -shared -fPIC -Wall -Wextra -Werror -I. \
 *     ext/audio_rt/linux/adsp_rt_interpose.c adsp_interpose_s.o adsp_rt_interpose_leaf_s.o -ldl -pthread -o libadsp_rt_interpose.so
 */
#define _GNU_SOURCE
#undef _FORTIFY_SOURCE
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_rt_interpose requires a little-endian target"
#endif
#include "adsp_rt_interpose.h"

/* Dispatch-leaf ABI values (see adsp_rt_interpose_leaf_s.aln). */
enum { IP_REAL = 0, IP_BOOT = 1, IP_NONE = 2, IP_BOOT_PTR = 3,
       IP_ENOMEM = 4, IP_ALT = 5, IP_ABORT = 6, IP_FALLBACK = 7 };

/* USE_S selects the linked leaves even with STANDALONE set. The public header can be force-included
 * because the standalone copies and their libc headers live here, after the fortify undef. */
#if defined(ADSP_INTERPOSE_USE_S) && (ADSP_INTERPOSE_USE_S)
#include <adsp_interpose_s.h>
#include <adsp_rt_interpose_leaf_s.h>
#else
#include <stdint.h>
#include <string.h>

/* The unit oracle compiles these standalone copies in this translation unit. */
static inline int64_t adsp_s_ip_boot_in_range(int64_t p, int64_t lo, int64_t cap) { return (cap > 0 && (uint64_t)p >= (uint64_t)lo && (uint64_t)p - (uint64_t)lo < (uint64_t)cap) ? 1 : 0; }
static inline int64_t adsp_s_ip_boot_alloc(uint8_t *a, int64_t cap, uint8_t *os, int64_t ol, int64_t sz, int64_t z) {
  if (cap < 32 || ol < 8 || (uint64_t)sz > (uint64_t)(cap - 32)) return -1;
  uint64_t req = sz ? (uint64_t)sz : 16u, tot = 16u + ((req + 15u) & ~15ull), cur = __atomic_load_n((uint64_t *)os, __ATOMIC_ACQUIRE);
  while (tot <= (uint64_t)cap && cur <= (uint64_t)cap - tot) {
    if (__atomic_compare_exchange_n((uint64_t *)os, &cur, cur + tot, 1, __ATOMIC_SEQ_CST, __ATOMIC_ACQUIRE)) {
      memcpy(a + cur, &sz, 8); if (z) memset(a + cur + 16, 0, (size_t)req); return (int64_t)(cur + 16);
    }
  }
  return -1;
}
static inline int64_t adsp_s_ip_boot_size(const uint8_t *a, int64_t cap, int64_t p, int64_t lo) {
  if (cap < 16 || (uint64_t)p < (uint64_t)lo) return 0;
  uint64_t r = (uint64_t)p - (uint64_t)lo; int64_t sz = 0;
  if (r < 16 || r >= (uint64_t)cap) return 0;
  memcpy(&sz, a + r - 16, 8); return sz;
}
static inline int64_t adsp_s_ip_copy_u8(uint8_t *d, const uint8_t *s, int64_t n) { if (!d || !s || n <= 0) return 0; memcpy(d, s, (size_t)n); return n; }
static inline int64_t adsp_s_ip_mul_ovf(int64_t a, int64_t b) { return (a != 0 && (uint64_t)b > UINT64_MAX / (uint64_t)a) ? 1 : 0; }
static inline int64_t adsp_s_ip_chk_bounds(int64_t c, int64_t e, int64_t b) { return (!adsp_s_ip_mul_ovf(c, e) && (uint64_t)c * (uint64_t)e <= (uint64_t)b) ? 1 : 0; }
static inline int64_t adsp_s_ip_init_try(uint8_t *st, int64_t l) {
  if (l < 8) return 1;
  uint64_t cur = __atomic_load_n((uint64_t *)st, __ATOMIC_ACQUIRE), exp = 0;
  if (cur == 2) return 2;
  return (cur == 0 && __atomic_compare_exchange_n((uint64_t *)st, &exp, 1, 0, __ATOMIC_SEQ_CST, __ATOMIC_ACQUIRE)) ? 0 : 1;
}
static inline int64_t adsp_s_ip_init_finish(uint8_t *st, int64_t l) { if (l < 8) return -1; __atomic_store_n((uint64_t *)st, 2, __ATOMIC_RELEASE); return 0; }
static inline int64_t adsp_s_ip_init_is_ready(const uint8_t *st, int64_t l) { return (l >= 8 && __atomic_load_n((const uint64_t *)st, __ATOMIC_ACQUIRE) == 2) ? 1 : 0; }
static inline int64_t adsp_s_ip_depth_step(int64_t d, int64_t dl) { return dl > 0 ? (d < 2147483647 ? d + 1 : 2147483647) : (dl < 0 ? (d > 0 ? d - 1 : 0) : (d > 0 ? 1 : 0)); }
static inline int64_t adsp_s_ip_should_trap(int64_t d, int64_t r) { return (d > 0 && r == 0) ? 1 : 0; }
static inline int64_t adsp_s_ip_open_needs_mode(int64_t f, int64_t oc, int64_t ot) { return ((f & oc) != 0 || (ot != 0 && (f & ot) == ot)) ? 1 : 0; }
static inline int64_t adsp_s_ip_fmt_violation(uint8_t *o, int64_t cap, const uint8_t *fn) {
  if (cap < 64) return 0;
  static const char p[] = "[ADSP_RT_VIOLATION] ", s[] = " called inside audio callback\n";
  memcpy(o, p, 20); int64_t pos = 20, lim = cap - 30;
  if (fn) for (int64_t i = 0; pos < lim && fn[i]; i++) o[pos++] = fn[i];
  memcpy(o + pos, s, 30); return pos + 30;
}
static inline int64_t adsp_rt_ip_alloc_route(int64_t r, int64_t h) { return (r || !h) ? IP_BOOT : IP_REAL; }
static inline int64_t adsp_rt_ip_calloc_route(int64_t r, int64_t h, int64_t ov) { return (!r && h) ? IP_REAL : (ov ? IP_NONE : IP_BOOT); }
static inline int64_t adsp_rt_ip_realloc_route(int64_t b, int64_t r, int64_t h, int64_t p) { return b ? IP_BOOT_PTR : ((!r && h) ? IP_REAL : (p ? IP_NONE : IP_BOOT)); }
static inline int64_t adsp_rt_ip_reallocarray_route(int64_t ov, int64_t b, int64_t r, int64_t p, int64_t a, int64_t re) { return ov ? IP_ENOMEM : (b ? IP_BOOT_PTR : (r ? (p ? IP_NONE : IP_BOOT) : (a ? IP_REAL : (re ? IP_ALT : IP_NONE)))); }
static inline int64_t adsp_rt_ip_free_early(int64_t p, int64_t b) { return (!p || b) ? 1 : 0; }
static inline int64_t adsp_rt_ip_copy_len(int64_t n, int64_t o) { return (uint64_t)n < (uint64_t)o ? n : o; }
static inline int64_t adsp_rt_ip_chk_route(int64_t c, int64_t ok) { return c ? IP_REAL : (ok ? IP_FALLBACK : IP_ABORT); }
static inline int64_t adsp_rt_ip_chain_route(int64_t a, int64_t b) { return a ? IP_REAL : (b ? IP_ALT : IP_NONE); }
static inline int64_t adsp_rt_ip_mremap_fixed(int64_t f, int64_t m) { return (f & m) ? 1 : 0; }
static inline int64_t adsp_rt_ip_clock_nanosleep_result(int64_t rc, int64_t e, int64_t en) { return !rc ? 0 : (e ? e : en); }
#endif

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

static inline int is_boot_ptr(const void *p) { return (int)adsp_s_ip_boot_in_range((int64_t)(uintptr_t)p, (int64_t)(uintptr_t)g_boot_buf, BOOT_ARENA_BYTES); }
static inline void *boot_alloc(size_t sz, int zero) {
  int64_t off = adsp_s_ip_boot_alloc(g_boot_buf, BOOT_ARENA_BYTES, (uint8_t *)&g_boot_off, 8, (int64_t)sz, (int64_t)zero);
  return (off < 0) ? NULL : (void *)(g_boot_buf + off);
}
static inline size_t boot_alloc_size(const void *p) { return (size_t)adsp_s_ip_boot_size(g_boot_buf, BOOT_ARENA_BYTES, (int64_t)(uintptr_t)p, (int64_t)(uintptr_t)g_boot_buf); }

/* Resolved real libc function pointers, zero until g_init_state == 2 publishes them atomically. */
#define IP_PTR(RET, NAME, PARAMS) static RET (*real_##NAME) PARAMS;
IP_PTR(void *, malloc, (size_t)) IP_PTR(void *, calloc, (size_t, size_t)) IP_PTR(void *, realloc, (void *, size_t))
IP_PTR(void *, reallocarray, (void *, size_t, size_t)) IP_PTR(void, free, (void *)) IP_PTR(int, posix_memalign, (void **, size_t, size_t))
IP_PTR(void *, aligned_alloc, (size_t, size_t)) IP_PTR(void *, memalign, (size_t, size_t)) IP_PTR(void *, valloc, (size_t))
IP_PTR(void *, mmap, (void *, size_t, int, int, int, off_t)) IP_PTR(void *, mmap64, (void *, size_t, int, int, int, off64_t))
IP_PTR(int, munmap, (void *, size_t)) IP_PTR(void *, mremap, (void *, size_t, size_t, int, ...))
IP_PTR(int, pthread_mutex_lock, (pthread_mutex_t *)) IP_PTR(int, pthread_mutex_trylock, (pthread_mutex_t *))
IP_PTR(int, pthread_mutex_timedlock, (pthread_mutex_t *, const struct timespec *))
IP_PTR(int, pthread_rwlock_rdlock, (pthread_rwlock_t *)) IP_PTR(int, pthread_rwlock_wrlock, (pthread_rwlock_t *))
IP_PTR(int, pthread_rwlock_timedrdlock, (pthread_rwlock_t *, const struct timespec *))
IP_PTR(int, pthread_rwlock_timedwrlock, (pthread_rwlock_t *, const struct timespec *))
IP_PTR(int, pthread_spin_lock, (pthread_spinlock_t *)) IP_PTR(int, pthread_cond_wait, (pthread_cond_t *, pthread_mutex_t *))
IP_PTR(int, pthread_cond_timedwait, (pthread_cond_t *, pthread_mutex_t *, const struct timespec *))
IP_PTR(int, sem_wait, (sem_t *)) IP_PTR(int, sem_timedwait, (sem_t *, const struct timespec *)) IP_PTR(int, pthread_join, (pthread_t, void **))
IP_PTR(int, nanosleep, (const struct timespec *, struct timespec *)) IP_PTR(int, clock_nanosleep, (clockid_t, int, const struct timespec *, struct timespec *))
IP_PTR(int, usleep, (useconds_t)) IP_PTR(int, sched_yield, (void)) IP_PTR(int, pause, (void)) IP_PTR(unsigned int, sleep, (unsigned int))
IP_PTR(int, poll, (struct pollfd *, nfds_t, int)) IP_PTR(int, poll_chk, (struct pollfd *, nfds_t, int, size_t))
IP_PTR(int, ppoll, (struct pollfd *, nfds_t, const struct timespec *, const sigset_t *))
IP_PTR(int, ppoll_chk, (struct pollfd *, nfds_t, const struct timespec *, const sigset_t *, size_t))
IP_PTR(int, select, (int, fd_set *, fd_set *, fd_set *, struct timeval *)) IP_PTR(int, epoll_wait, (int, struct epoll_event *, int, int))
IP_PTR(int, open, (const char *, int, ...)) IP_PTR(int, open64, (const char *, int, ...))
IP_PTR(int, openat, (int, const char *, int, ...)) IP_PTR(int, openat64, (int, const char *, int, ...))
IP_PTR(int, open_2, (const char *, int)) IP_PTR(int, open64_2, (const char *, int))
IP_PTR(int, openat_2, (int, const char *, int)) IP_PTR(int, openat64_2, (int, const char *, int)) IP_PTR(int, close, (int))
IP_PTR(ssize_t, read, (int, void *, size_t)) IP_PTR(ssize_t, read_chk, (int, void *, size_t, size_t))
IP_PTR(ssize_t, pread, (int, void *, size_t, off_t)) IP_PTR(ssize_t, pread64, (int, void *, size_t, off64_t))
IP_PTR(ssize_t, pread_chk, (int, void *, size_t, off_t, size_t)) IP_PTR(ssize_t, pread64_chk, (int, void *, size_t, off64_t, size_t))
IP_PTR(ssize_t, write, (int, const void *, size_t)) IP_PTR(ssize_t, pwrite, (int, const void *, size_t, off_t))
IP_PTR(ssize_t, pwrite64, (int, const void *, size_t, off64_t)) IP_PTR(ssize_t, writev, (int, const struct iovec *, int))
IP_PTR(FILE *, fopen, (const char *, const char *)) IP_PTR(FILE *, fopen64, (const char *, const char *))
IP_PTR(int, fclose, (FILE *)) IP_PTR(int, fflush, (FILE *)) IP_PTR(size_t, fwrite, (const void *, size_t, size_t, FILE *))
IP_PTR(size_t, fread, (void *, size_t, size_t, FILE *)) IP_PTR(size_t, fread_chk, (void *, size_t, size_t, size_t, FILE *))
IP_PTR(size_t, fread_unlocked, (void *, size_t, size_t, FILE *)) IP_PTR(size_t, fread_unlocked_chk, (void *, size_t, size_t, size_t, FILE *))
IP_PTR(int, vfprintf, (FILE *, const char *, va_list)) IP_PTR(int, vfprintf_chk, (FILE *, int, const char *, va_list))
IP_PTR(int, vdprintf, (int, const char *, va_list)) IP_PTR(int, vdprintf_chk, (int, int, const char *, va_list))
IP_PTR(int, puts, (const char *)) IP_PTR(int, fputs, (const char *, FILE *)) IP_PTR(int, putchar, (int))
IP_PTR(int, fputc, (int, FILE *)) IP_PTR(int, putc, (int, FILE *)) IP_PTR(int, io_putc, (int, FILE *))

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
    /* One name generates both the slot and the dlsym string, so the two can't drift apart; fortified
     * and _2 forms carry glibc's leading underscores, and _IO_putc is the only irregular name. */
#define IP_SYM(n) {&real_##n, #n},
#define IP_SYM_G(n) {&real_##n, "__" #n},
    static const struct { void *slot; const char *name; } syms[] = {
      IP_SYM(malloc) IP_SYM(calloc) IP_SYM(realloc) IP_SYM(reallocarray) IP_SYM(free) IP_SYM(posix_memalign)
      IP_SYM(aligned_alloc) IP_SYM(memalign) IP_SYM(valloc) IP_SYM(mmap) IP_SYM(mmap64) IP_SYM(munmap) IP_SYM(mremap)
      IP_SYM(pthread_mutex_lock) IP_SYM(pthread_mutex_trylock) IP_SYM(pthread_mutex_timedlock)
      IP_SYM(pthread_rwlock_rdlock) IP_SYM(pthread_rwlock_wrlock) IP_SYM(pthread_rwlock_timedrdlock)
      IP_SYM(pthread_rwlock_timedwrlock) IP_SYM(pthread_spin_lock) IP_SYM(pthread_cond_wait)
      IP_SYM(pthread_cond_timedwait) IP_SYM(sem_wait) IP_SYM(sem_timedwait) IP_SYM(pthread_join) IP_SYM(nanosleep)
      IP_SYM(clock_nanosleep) IP_SYM(usleep) IP_SYM(sleep) IP_SYM(sched_yield) IP_SYM(poll) IP_SYM_G(poll_chk)
      IP_SYM(ppoll) IP_SYM_G(ppoll_chk) IP_SYM(select) IP_SYM(epoll_wait) IP_SYM(pause) IP_SYM(open) IP_SYM(open64)
      IP_SYM(openat) IP_SYM(openat64) IP_SYM_G(open_2) IP_SYM_G(open64_2) IP_SYM_G(openat_2) IP_SYM_G(openat64_2)
      IP_SYM(close) IP_SYM(read) IP_SYM_G(read_chk) IP_SYM(pread) IP_SYM(pread64) IP_SYM_G(pread_chk) IP_SYM_G(pread64_chk)
      IP_SYM(write) IP_SYM(pwrite) IP_SYM(pwrite64) IP_SYM(writev) IP_SYM(fopen) IP_SYM(fopen64) IP_SYM(fclose)
      IP_SYM(fwrite) IP_SYM(fread) IP_SYM_G(fread_chk) IP_SYM(fread_unlocked) IP_SYM_G(fread_unlocked_chk)
      IP_SYM(vfprintf) IP_SYM_G(vfprintf_chk) IP_SYM(vdprintf) IP_SYM_G(vdprintf_chk) IP_SYM(puts) IP_SYM(fputs)
      IP_SYM(putchar) IP_SYM(fputc) IP_SYM(putc) {&real_io_putc, "_IO_putc"}, IP_SYM(fflush)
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
static inline void check_rt(const char *fn) { if (__builtin_expect(adsp_s_ip_should_trap(g_cb_depth, g_resolving) != 0, 0)) adsp_rt_fail(fn); }
static inline int open_needs_mode(int flags) {
#ifdef O_TMPFILE
  return (int)adsp_s_ip_open_needs_mode(flags, O_CREAT, O_TMPFILE);
#else
  return (int)adsp_s_ip_open_needs_mode(flags, O_CREAT, 0);
#endif
}

/* --- Allocations --- */
void *malloc(size_t sz) { check_rt("malloc"); ensure_initialized(); return adsp_rt_ip_alloc_route(g_resolving, real_malloc != NULL) == IP_BOOT ? boot_alloc(sz, 0) : real_malloc(sz); }
void *calloc(size_t nmemb, size_t sz) {
  check_rt("calloc"); ensure_initialized();
  int64_t rt = adsp_rt_ip_calloc_route(g_resolving, real_calloc != NULL, adsp_s_ip_mul_ovf((int64_t)nmemb, (int64_t)sz));
  return rt == IP_REAL ? real_calloc(nmemb, sz) : (rt == IP_BOOT ? boot_alloc(nmemb * sz, 1) : NULL);
}
void *realloc(void *ptr, size_t sz) {
  check_rt("realloc"); ensure_initialized();
  int64_t rt = adsp_rt_ip_realloc_route(is_boot_ptr(ptr), g_resolving, real_realloc != NULL, ptr != NULL);
  if (rt == IP_BOOT_PTR) {
    void *nptr = adsp_rt_ip_alloc_route(g_resolving, real_malloc != NULL) == IP_BOOT ? boot_alloc(sz, 0) : real_malloc(sz);
    if (nptr) (void)adsp_s_ip_copy_u8((uint8_t *)nptr, (const uint8_t *)ptr,
                                      adsp_rt_ip_copy_len((int64_t)sz, (int64_t)boot_alloc_size(ptr)));
    return nptr;
  }
  return rt == IP_REAL ? real_realloc(ptr, sz) : (rt == IP_BOOT ? boot_alloc(sz, 0) : NULL);
}
void *reallocarray(void *ptr, size_t nmemb, size_t sz) {
  check_rt("reallocarray"); ensure_initialized();
  int64_t rt = adsp_rt_ip_reallocarray_route(adsp_s_ip_mul_ovf((int64_t)nmemb, (int64_t)sz), is_boot_ptr(ptr),
                                             g_resolving, ptr != NULL, real_reallocarray != NULL, real_realloc != NULL);
  if (rt == IP_ENOMEM) { errno = ENOMEM; return NULL; }
  size_t total = nmemb * sz; /* Exact: the route rejected overflow. */
  if (rt == IP_BOOT_PTR) return realloc(ptr, total);
  if (rt == IP_REAL) return real_reallocarray(ptr, nmemb, sz);
  return rt == IP_ALT ? real_realloc(ptr, total) : (rt == IP_BOOT ? boot_alloc(total, 0) : NULL);
}
void free(void *ptr) { check_rt("free"); if (adsp_rt_ip_free_early(ptr != NULL, is_boot_ptr(ptr))) return; ensure_initialized(); if (adsp_rt_ip_alloc_route(g_resolving, real_free != NULL) == IP_REAL) real_free(ptr); }
void *mremap(void *oa, size_t osz, size_t nsz, int flags, ...) {
  check_rt("mremap"); ensure_initialized();
  if (adsp_rt_ip_mremap_fixed(flags, MREMAP_FIXED)) {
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
#define IP_W(RET, NAME, PARAMS, ARGS, FALLBACK) IP_WRAP(RET, NAME, real_##NAME, PARAMS, ARGS, FALLBACK)
#define IP_CHAIN(A, B) int64_t rt = adsp_rt_ip_chain_route((A) != NULL, (B) != NULL)
/* One fortified form, with bounds computed even when the checked symbol wins, so the leaves keep a
 * single decision site; the macro only supplies the signature each glibc alias has to keep. */
#define IP_CHK(RET, NAME, REAL, PARAMS, ARGS, COUNT, ELEM, BUFLEN, FALLBACK) \
  RET NAME PARAMS { \
    check_rt(#NAME); ensure_initialized(); \
    int64_t rt = adsp_rt_ip_chk_route(REAL != NULL, adsp_s_ip_chk_bounds(COUNT, ELEM, BUFLEN)); \
    if (rt == IP_ABORT) abort(); \
    return rt == IP_REAL ? REAL ARGS : (FALLBACK); \
  }

IP_W(int, posix_memalign, (void **m, size_t a, size_t s), (m, a, s), return ENOMEM)
IP_W(void *, aligned_alloc, (size_t a, size_t s), (a, s), return NULL)
IP_W(void *, memalign, (size_t a, size_t s), (a, s), return NULL)
IP_W(void *, valloc, (size_t s), (s), return NULL)
IP_W(void *, mmap, (void *a, size_t l, int p, int f, int fd, off_t o), (a, l, p, f, fd, o), return (void *)syscall(SYS_mmap, a, l, p, f, fd, o))
IP_W(void *, mmap64, (void *a, size_t l, int p, int f, int fd, off64_t o), (a, l, p, f, fd, o), return (void *)syscall(SYS_mmap, a, l, p, f, fd, o))
IP_W(int, munmap, (void *a, size_t l), (a, l), return (int)syscall(SYS_munmap, a, l))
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
IP_W(int, nanosleep, (const struct timespec *req, struct timespec *rem), (req, rem), return (int)syscall(SYS_nanosleep, req, rem))
IP_W(int, clock_nanosleep, (clockid_t id, int fl, const struct timespec *req, struct timespec *rem), (id, fl, req, rem),
        long r = syscall(SYS_clock_nanosleep, id, fl, req, rem); return (int)adsp_rt_ip_clock_nanosleep_result(r, errno, ENOSYS))
IP_ERR_M1(usleep, (useconds_t u), (u))
IP_W(unsigned int, sleep, (unsigned int s), (s), return s)
IP_W(int, sched_yield, (void), (), return (int)syscall(SYS_sched_yield))
IP_ERR_M1(poll, (struct pollfd *f, nfds_t n, int t), (f, n, t))
IP_ERR_M1(ppoll, (struct pollfd *f, nfds_t n, const struct timespec *t, const sigset_t *s), (f, n, t, s))
IP_ERR_M1(select, (int n, fd_set *r, fd_set *w, fd_set *e, struct timeval *tv), (n, r, w, e, tv))
IP_ERR_M1(epoll_wait, (int fd, struct epoll_event *e, int m, int t), (fd, e, m, t))
IP_ERR_M1(pause, (void), ())

IP_CHK(int, __poll_chk, real_poll_chk, (struct pollfd *fds, nfds_t nfds, int tmo, size_t fdslen), (fds, nfds, tmo, fdslen),
       (int64_t)nfds, (int64_t)sizeof(struct pollfd), (int64_t)fdslen,
       real_poll ? real_poll(fds, nfds, tmo) : (errno = ENOSYS, -1))
IP_CHK(int, __ppoll_chk, real_ppoll_chk, (struct pollfd *fds, nfds_t nfds, const struct timespec *tmo, const sigset_t *sig, size_t fdslen),
       (fds, nfds, tmo, sig, fdslen), (int64_t)nfds, (int64_t)sizeof(struct pollfd), (int64_t)fdslen,
       real_ppoll ? real_ppoll(fds, nfds, tmo, sig) : (errno = ENOSYS, -1))

/* --- I/O and glibc FORTIFY aliases --- */
#define IP_OPEN_BODY(NAME, REAL, DFD, M_ARGS, P_ARGS) \
  { \
    check_rt(#NAME); ensure_initialized(); \
    if (open_needs_mode(fl)) { \
      va_list ap; va_start(ap, fl); mode_t m = (mode_t)va_arg(ap, unsigned int); va_end(ap); \
      return REAL ? REAL M_ARGS : (int)syscall(SYS_openat, DFD, p, fl, m); \
    } \
    return REAL ? REAL P_ARGS : (int)syscall(SYS_openat, DFD, p, fl, 0); \
  }
#define IP_OPEN_VA(NAME, REAL) int NAME(const char *p, int fl, ...) IP_OPEN_BODY(NAME, REAL, AT_FDCWD, (p, fl, m), (p, fl))
#define IP_OPENAT_VA(NAME, REAL) int NAME(int dfd, const char *p, int fl, ...) IP_OPEN_BODY(NAME, REAL, dfd, (dfd, p, fl, m), (dfd, p, fl))
IP_OPEN_VA(open, real_open)
IP_OPEN_VA(open64, real_open64)
IP_OPENAT_VA(openat, real_openat)
IP_OPENAT_VA(openat64, real_openat64)

#define IP_OPEN2(NAME, REAL, PARAMS, ARGS, DFD) IP_WRAP(int, NAME, REAL, PARAMS, ARGS, return (int)syscall(SYS_openat, DFD, p, fl, 0))
IP_OPEN2(__open_2, real_open_2, (const char *p, int fl), (p, fl), AT_FDCWD)
IP_OPEN2(__open64_2, real_open64_2, (const char *p, int fl), (p, fl), AT_FDCWD)
IP_OPEN2(__openat_2, real_openat_2, (int dfd, const char *p, int fl), (dfd, p, fl), dfd)
IP_OPEN2(__openat64_2, real_openat64_2, (int dfd, const char *p, int fl), (dfd, p, fl), dfd)
IP_W(int, close, (int fd), (fd), return (int)syscall(SYS_close, fd))
IP_W(ssize_t, read, (int fd, void *b, size_t n), (fd, b, n), return (ssize_t)syscall(SYS_read, fd, b, n))
IP_W(ssize_t, pread, (int fd, void *b, size_t n, off_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_W(ssize_t, pread64, (int fd, void *b, size_t n, off64_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_W(ssize_t, write, (int fd, const void *b, size_t n), (fd, b, n), return (ssize_t)syscall(SYS_write, fd, b, n))
IP_W(ssize_t, pwrite, (int fd, const void *b, size_t n, off_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pwrite64, fd, b, n, o))
IP_W(ssize_t, pwrite64, (int fd, const void *b, size_t n, off64_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pwrite64, fd, b, n, o))
IP_W(ssize_t, writev, (int fd, const struct iovec *i, int c), (fd, i, c), return (ssize_t)syscall(SYS_writev, fd, i, c))
IP_CHK(ssize_t, __read_chk, real_read_chk, (int fd, void *b, size_t n, size_t bl), (fd, b, n, bl),
       (int64_t)n, 1, (int64_t)bl, (ssize_t)syscall(SYS_read, fd, b, n))
IP_CHK(ssize_t, __pread_chk, real_pread_chk, (int fd, void *b, size_t n, off_t o, size_t bl), (fd, b, n, o, bl),
       (int64_t)n, 1, (int64_t)bl, (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_CHK(ssize_t, __pread64_chk, real_pread64_chk, (int fd, void *b, size_t n, off64_t o, size_t bl), (fd, b, n, o, bl),
       (int64_t)n, 1, (int64_t)bl, (ssize_t)syscall(SYS_pread64, fd, b, n, o))

IP_W(FILE *, fopen, (const char *p, const char *m), (p, m), return NULL)
IP_W(FILE *, fopen64, (const char *p, const char *m), (p, m), return NULL)
IP_W(int, fclose, (FILE *s), (s), return EOF)
IP_W(size_t, fwrite, (const void *p, size_t sz, size_t n, FILE *s), (p, sz, n, s), return 0u)
IP_W(size_t, fread, (void *p, size_t sz, size_t n, FILE *s), (p, sz, n, s), return 0u)
/* Stay local when the checked symbol is missing: the public symbol can bind to a caller's shim. */
static inline size_t fread_unlocked_fallback(void *p, size_t sz, size_t n, FILE *s) {
  IP_CHAIN(real_fread_unlocked, real_fread);
  return rt == IP_REAL ? real_fread_unlocked(p, sz, n, s) : (rt == IP_ALT ? real_fread(p, sz, n, s) : 0u);
}
size_t (fread_unlocked)(void *p, size_t sz, size_t n, FILE *s) {
  check_rt("fread_unlocked"); ensure_initialized();
  return fread_unlocked_fallback(p, sz, n, s);
}
IP_CHK(size_t, __fread_chk, real_fread_chk, (void *p, size_t pl, size_t sz, size_t n, FILE *s), (p, pl, sz, n, s),
       (int64_t)n, (int64_t)sz, (int64_t)pl, real_fread ? real_fread(p, sz, n, s) : 0u)
IP_CHK(size_t, __fread_unlocked_chk, real_fread_unlocked_chk, (void *p, size_t pl, size_t sz, size_t n, FILE *s), (p, pl, sz, n, s),
       (int64_t)n, (int64_t)sz, (int64_t)pl, fread_unlocked_fallback(p, sz, n, s))

/* Stdio formatting: plain va_list, variadic, and the fortified chain the leaves route. Every
 * variadic form names its format f, which is the last named parameter va_start needs. */
#define IP_V(NAME, PARAMS, EXPR) int NAME PARAMS { check_rt(#NAME); ensure_initialized(); return EXPR; }
#define IP_VA(NAME, PARAMS, REAL, ARGS) \
  int NAME PARAMS { check_rt(#NAME); ensure_initialized(); if (!REAL) return -1; va_list ap; va_start(ap, f); int r = REAL ARGS; va_end(ap); return r; }
#define IP_VC(NAME, PARAMS, A, B, A_ARGS, B_ARGS) \
  int NAME PARAMS { check_rt(#NAME); ensure_initialized(); IP_CHAIN(A, B); return rt == IP_REAL ? A A_ARGS : (rt == IP_ALT ? B B_ARGS : -1); }
#define IP_VCA(NAME, PARAMS, A, B, A_ARGS, B_ARGS) \
  int NAME PARAMS { check_rt(#NAME); ensure_initialized(); IP_CHAIN(A, B); if (rt == IP_NONE) return -1; va_list ap; va_start(ap, f); int r = rt == IP_REAL ? A A_ARGS : B B_ARGS; va_end(ap); return r; }
IP_V(vfprintf, (FILE *s, const char *f, va_list ap), real_vfprintf ? real_vfprintf(s, f, ap) : -1)
IP_V(vprintf, (const char *f, va_list ap), real_vfprintf ? real_vfprintf(stdout, f, ap) : -1)
IP_VA(fprintf, (FILE *s, const char *f, ...), real_vfprintf, (s, f, ap))
IP_VA(printf, (const char *f, ...), real_vfprintf, (stdout, f, ap))
IP_VA(dprintf, (int fd, const char *f, ...), real_vdprintf, (fd, f, ap))
IP_VCA(__printf_chk, (int fl, const char *f, ...), real_vfprintf_chk, real_vfprintf, (stdout, fl, f, ap), (stdout, f, ap))
IP_VCA(__fprintf_chk, (FILE *s, int fl, const char *f, ...), real_vfprintf_chk, real_vfprintf, (s, fl, f, ap), (s, f, ap))
IP_VC(__vprintf_chk, (int fl, const char *f, va_list ap), real_vfprintf_chk, real_vfprintf, (stdout, fl, f, ap), (stdout, f, ap))
IP_VC(__vfprintf_chk, (FILE *s, int fl, const char *f, va_list ap), real_vfprintf_chk, real_vfprintf, (s, fl, f, ap), (s, f, ap))
IP_VCA(__dprintf_chk, (int fd, int fl, const char *f, ...), real_vdprintf_chk, real_vdprintf, (fd, fl, f, ap), (fd, f, ap))
IP_VC(__vdprintf_chk, (int fd, int fl, const char *f, va_list ap), real_vdprintf_chk, real_vdprintf, (fd, fl, f, ap), (fd, f, ap))

IP_W(int, puts, (const char *s), (s), return EOF)
IP_W(int, fputs, (const char *s, FILE *st), (s, st), return EOF)
IP_W(int, putchar, (int c), (c), return EOF)
IP_W(int, fputc, (int c, FILE *st), (c, st), return EOF)
int (putc)(int c, FILE *st) { check_rt("putc"); ensure_initialized(); return real_putc ? real_putc(c, st) : EOF; }
IP_WRAP(int, _IO_putc, real_io_putc, (int c, FILE *st), (c, st), return EOF)
IP_W(int, fflush, (FILE *st), (st), return EOF)
