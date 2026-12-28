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

/* Dispatch-leaf ABI values (see adsp_rt_interpose_leaf_s.aln). */
enum { IP_REAL = 0, IP_BOOT = 1, IP_NONE = 2, IP_BOOT_PTR = 3,
       IP_ENOMEM = 4, IP_ALT = 5, IP_ABORT = 6, IP_FALLBACK = 7 };

/* C spellings of the four layouts in adsp_interpose_s.aln. The cursor and gate below are the storage itself,
 * while blocks sit inside the byte arena, and a report is the smallest buffer the formatter accepts. */
struct adsp_ip_block_t { int64_t size; _Alignas(16) uint8_t payload[16]; };
struct adsp_ip_cursor_t { uint64_t used; };
struct adsp_ip_gate_t { uint64_t state; };
struct adsp_ip_report_t { uint8_t prefix[20], name[14], suffix[30]; };

/* USE_S selects the linked leaves even with STANDALONE set. The public header can be force-included
 * because it holds no copies and no libc headers: those stay here, after the fortify undef. */
#if defined(ADSP_INTERPOSE_USE_S) && (ADSP_INTERPOSE_USE_S)
#include <adsp_interpose_s.h>
#include <adsp_rt_interpose_leaf_s.h>
/* Pin every layout constant the generated arena header carries. The dispatch header carries none, and the
 * leaf test also requires exactly these eleven, so a new layout can't land here unpinned. */
#define IP_SIZE(t) (sizeof(struct t) == t##_SIZEOF)
#define IP_OFF(t, f) (offsetof(struct t, f) == t##_OFF_##f)
_Static_assert(IP_SIZE(adsp_ip_block_t) && IP_OFF(adsp_ip_block_t, size) && IP_OFF(adsp_ip_block_t, payload),
               "adsp_ip_block_t layout mismatch");
_Static_assert(IP_SIZE(adsp_ip_cursor_t) && IP_OFF(adsp_ip_cursor_t, used), "adsp_ip_cursor_t layout mismatch");
_Static_assert(IP_SIZE(adsp_ip_gate_t) && IP_OFF(adsp_ip_gate_t, state), "adsp_ip_gate_t layout mismatch");
_Static_assert(IP_SIZE(adsp_ip_report_t) && IP_OFF(adsp_ip_report_t, prefix) && IP_OFF(adsp_ip_report_t, name) &&
               IP_OFF(adsp_ip_report_t, suffix), "adsp_ip_report_t layout mismatch");
#else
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

#define BOOT_ARENA_BYTES 65536
_Static_assert(sizeof(void *) == 8 && sizeof(size_t) == 8 && sizeof(uint64_t) == 8,
               "adsp_rt_interpose requires 64-bit LP64 Linux target");

/* Initial-exec TLS ensures callback depth checks never reach __tls_get_addr. */
static _Thread_local __attribute__((tls_model("initial-exec"))) int g_cb_depth = 0;
static _Thread_local __attribute__((tls_model("initial-exec"))) int g_resolving = 0;

/* 8-byte aligned atomic 3-state init word (0=uninit, 1=resolving, 2=ready) and bootstrap arena. */
static struct adsp_ip_gate_t g_init_state;
static _Alignas(16) unsigned char g_boot_buf[BOOT_ARENA_BYTES];
static struct adsp_ip_cursor_t g_boot_off;

static inline int is_boot_ptr(const void *p) { return (int)adsp_s_ip_boot_in_range((int64_t)(uintptr_t)p, (int64_t)(uintptr_t)g_boot_buf, BOOT_ARENA_BYTES); }
static inline void *boot_alloc(size_t sz, int zero) {
  int64_t off = adsp_s_ip_boot_alloc(g_boot_buf, BOOT_ARENA_BYTES, (uint8_t *)&g_boot_off, (int64_t)sizeof(g_boot_off), (int64_t)sz, (int64_t)zero);
  return (off < 0) ? NULL : (void *)(g_boot_buf + off);
}
static inline size_t boot_alloc_size(const void *p) { return (size_t)adsp_s_ip_boot_size(g_boot_buf, BOOT_ARENA_BYTES, (int64_t)(uintptr_t)p, (int64_t)(uintptr_t)g_boot_buf); }

/* glibc exports the fortified entry points but declares them only in fortified builds. */
int __poll_chk(struct pollfd *, nfds_t, int, size_t);
int __ppoll_chk(struct pollfd *, nfds_t, const struct timespec *, const sigset_t *, size_t);
int __open_2(const char *, int), __open64_2(const char *, int);
int __openat_2(int, const char *, int), __openat64_2(int, const char *, int);
ssize_t __read_chk(int, void *, size_t, size_t), __pread_chk(int, void *, size_t, off_t, size_t);
ssize_t __pread64_chk(int, void *, size_t, off64_t, size_t);
size_t __fread_chk(void *, size_t, size_t, size_t, FILE *), __fread_unlocked_chk(void *, size_t, size_t, size_t, FILE *);
int __vfprintf_chk(FILE *, int, const char *, va_list), __vdprintf_chk(int, int, const char *, va_list);
int _IO_putc(int, FILE *);

/* Every libc symbol the wrappers forward to, listed once. Each name yields its typed slot, taken from the declared
 * prototype, and its dlsym string, so the two can't drift apart. Slots stay null until the gate reaches 2 and publishes them. */
#define IP_SYMS(X) \
  X(malloc) X(calloc) X(realloc) X(reallocarray) X(free) X(posix_memalign) X(aligned_alloc) X(memalign) X(valloc) \
  X(mmap) X(mmap64) X(munmap) X(mremap) X(pthread_mutex_lock) X(pthread_mutex_trylock) X(pthread_mutex_timedlock) \
  X(pthread_rwlock_rdlock) X(pthread_rwlock_wrlock) X(pthread_rwlock_timedrdlock) X(pthread_rwlock_timedwrlock) \
  X(pthread_spin_lock) X(pthread_cond_wait) X(pthread_cond_timedwait) X(sem_wait) X(sem_timedwait) X(pthread_join) \
  X(nanosleep) X(clock_nanosleep) X(usleep) X(sleep) X(sched_yield) X(poll) X(__poll_chk) X(ppoll) X(__ppoll_chk) \
  X(select) X(epoll_wait) X(pause) X(open) X(open64) X(openat) X(openat64) X(__open_2) X(__open64_2) X(__openat_2) \
  X(__openat64_2) X(close) X(read) X(__read_chk) X(pread) X(pread64) X(__pread_chk) X(__pread64_chk) X(write) \
  X(pwrite) X(pwrite64) X(writev) X(fopen) X(fopen64) X(fclose) X(fwrite) X(fread) X(__fread_chk) X(fread_unlocked) \
  X(__fread_unlocked_chk) X(vfprintf) X(__vfprintf_chk) X(vdprintf) X(__vdprintf_chk) X(puts) X(fputs) X(putchar) \
  X(fputc) X(putc) X(_IO_putc) X(fflush)
#define IP_SLOT(n) static __typeof__(n) *real_##n;
IP_SYMS(IP_SLOT)

static void adsp_rt_fail(const char *fn_name) {
  uint8_t msg[128];
  g_cb_depth = 0;
  int64_t n = adsp_s_ip_fmt_violation(msg, (int64_t)sizeof(msg), (const uint8_t *)fn_name);
  if (n > 0) (void)syscall(SYS_write, 2, msg, (size_t)n);
  abort();
}

static void ensure_initialized(void) {
  if (__builtin_expect(adsp_s_ip_init_is_ready((const uint8_t *)&g_init_state, (int64_t)sizeof(g_init_state)) != 0, 1)) return;
  if (g_resolving) return;
  /* TLS guard is raised before the CAS publishes RESOLVING and dropped only after READY is published, so an async
   * signal on the resolving thread in either window takes the boot-arena path instead of spinning on itself forever. */
  g_resolving = 1; __asm__ __volatile__("" ::: "memory");
  int64_t tok = adsp_s_ip_init_try((uint8_t *)&g_init_state, (int64_t)sizeof(g_init_state));
  if (tok == 0) {
#define IP_SYM(n) {&real_##n, #n},
    static const struct { void *slot; const char *name; } syms[] = { IP_SYMS(IP_SYM) };
    for (size_t i = 0; i < sizeof(syms) / sizeof(syms[0]); i++) { void *s = dlsym(RTLD_NEXT, syms[i].name); memcpy(syms[i].slot, &s, sizeof(s)); }
    (void)adsp_s_ip_init_finish((uint8_t *)&g_init_state, (int64_t)sizeof(g_init_state));
  }
  __asm__ __volatile__("" ::: "memory"); g_resolving = 0; /* CAS losers (tok == 1) drop the guard before spinning. */
  if (tok == 1) {
    while (!adsp_s_ip_init_is_ready((const uint8_t *)&g_init_state, (int64_t)sizeof(g_init_state))) {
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
static inline int open_needs_mode(int flags) { return (int)adsp_s_ip_open_needs_mode(flags, O_CREAT, O_TMPFILE); }

/* --- Allocations --- */
static inline void *fresh_alloc(size_t sz) { return adsp_rt_ip_alloc_route(g_resolving, real_malloc != NULL) == IP_BOOT ? boot_alloc(sz, 0) : real_malloc(sz); }
void *malloc(size_t sz) { check_rt("malloc"); ensure_initialized(); return fresh_alloc(sz); }
void *calloc(size_t nmemb, size_t sz) {
  check_rt("calloc"); ensure_initialized();
  int64_t rt = adsp_rt_ip_calloc_route(g_resolving, real_calloc != NULL, adsp_s_ip_mul_ovf((int64_t)nmemb, (int64_t)sz));
  return rt == IP_REAL ? real_calloc(nmemb, sz) : (rt == IP_BOOT ? boot_alloc(nmemb * sz, 1) : NULL);
}
void *realloc(void *ptr, size_t sz) {
  check_rt("realloc"); ensure_initialized();
  int64_t rt = adsp_rt_ip_realloc_route(is_boot_ptr(ptr), g_resolving, real_realloc != NULL, ptr != NULL);
  if (rt == IP_BOOT_PTR) {
    void *nptr = fresh_alloc(sz);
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
#define IP_W(RET, NAME, PARAMS, ARGS, FALLBACK) \
  RET NAME PARAMS { check_rt(#NAME); ensure_initialized(); if (!real_##NAME) { FALLBACK; } return real_##NAME ARGS; }
#define IP_ENOSYS(NAME, PARAMS, ARGS) IP_W(int, NAME, PARAMS, ARGS, return ENOSYS)
#define IP_ERR_M1(NAME, PARAMS, ARGS) IP_W(int, NAME, PARAMS, ARGS, errno = ENOSYS; return -1)
#define IP_CHAIN(A, B) int64_t rt = adsp_rt_ip_chain_route((A) != NULL, (B) != NULL)
/* One fortified form, with bounds computed even when the checked symbol wins, so the leaves keep a
 * single decision site; the macro only supplies the signature each glibc alias has to keep. */
#define IP_CHK(RET, NAME, PARAMS, ARGS, COUNT, ELEM, BUFLEN, FALLBACK) \
  RET NAME PARAMS { \
    check_rt(#NAME); ensure_initialized(); \
    int64_t rt = adsp_rt_ip_chk_route(real_##NAME != NULL, adsp_s_ip_chk_bounds(COUNT, ELEM, BUFLEN)); \
    if (rt == IP_ABORT) abort(); \
    return rt == IP_REAL ? real_##NAME ARGS : (FALLBACK); \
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

IP_CHK(int, __poll_chk, (struct pollfd *fds, nfds_t nfds, int tmo, size_t fdslen), (fds, nfds, tmo, fdslen),
       (int64_t)nfds, (int64_t)sizeof(struct pollfd), (int64_t)fdslen,
       real_poll ? real_poll(fds, nfds, tmo) : (errno = ENOSYS, -1))
IP_CHK(int, __ppoll_chk, (struct pollfd *fds, nfds_t nfds, const struct timespec *tmo, const sigset_t *sig, size_t fdslen),
       (fds, nfds, tmo, sig, fdslen), (int64_t)nfds, (int64_t)sizeof(struct pollfd), (int64_t)fdslen,
       real_ppoll ? real_ppoll(fds, nfds, tmo, sig) : (errno = ENOSYS, -1))

/* --- I/O and glibc FORTIFY aliases --- */
#define IP_OPEN_BODY(NAME, DFD, M_ARGS, P_ARGS) \
  { \
    check_rt(#NAME); ensure_initialized(); \
    if (open_needs_mode(fl)) { \
      va_list ap; va_start(ap, fl); mode_t m = (mode_t)va_arg(ap, unsigned int); va_end(ap); \
      return real_##NAME ? real_##NAME M_ARGS : (int)syscall(SYS_openat, DFD, p, fl, m); \
    } \
    return real_##NAME ? real_##NAME P_ARGS : (int)syscall(SYS_openat, DFD, p, fl, 0); \
  }
#define IP_OPEN_VA(NAME) int NAME(const char *p, int fl, ...) IP_OPEN_BODY(NAME, AT_FDCWD, (p, fl, m), (p, fl))
#define IP_OPENAT_VA(NAME) int NAME(int dfd, const char *p, int fl, ...) IP_OPEN_BODY(NAME, dfd, (dfd, p, fl, m), (dfd, p, fl))
IP_OPEN_VA(open)
IP_OPEN_VA(open64)
IP_OPENAT_VA(openat)
IP_OPENAT_VA(openat64)

#define IP_OPEN2(NAME, PARAMS, ARGS, DFD) IP_W(int, NAME, PARAMS, ARGS, return (int)syscall(SYS_openat, DFD, p, fl, 0))
IP_OPEN2(__open_2, (const char *p, int fl), (p, fl), AT_FDCWD)
IP_OPEN2(__open64_2, (const char *p, int fl), (p, fl), AT_FDCWD)
IP_OPEN2(__openat_2, (int dfd, const char *p, int fl), (dfd, p, fl), dfd)
IP_OPEN2(__openat64_2, (int dfd, const char *p, int fl), (dfd, p, fl), dfd)
IP_W(int, close, (int fd), (fd), return (int)syscall(SYS_close, fd))
IP_W(ssize_t, read, (int fd, void *b, size_t n), (fd, b, n), return (ssize_t)syscall(SYS_read, fd, b, n))
IP_W(ssize_t, pread, (int fd, void *b, size_t n, off_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_W(ssize_t, pread64, (int fd, void *b, size_t n, off64_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_W(ssize_t, write, (int fd, const void *b, size_t n), (fd, b, n), return (ssize_t)syscall(SYS_write, fd, b, n))
IP_W(ssize_t, pwrite, (int fd, const void *b, size_t n, off_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pwrite64, fd, b, n, o))
IP_W(ssize_t, pwrite64, (int fd, const void *b, size_t n, off64_t o), (fd, b, n, o), return (ssize_t)syscall(SYS_pwrite64, fd, b, n, o))
IP_W(ssize_t, writev, (int fd, const struct iovec *i, int c), (fd, i, c), return (ssize_t)syscall(SYS_writev, fd, i, c))
IP_CHK(ssize_t, __read_chk, (int fd, void *b, size_t n, size_t bl), (fd, b, n, bl),
       (int64_t)n, 1, (int64_t)bl, (ssize_t)syscall(SYS_read, fd, b, n))
IP_CHK(ssize_t, __pread_chk, (int fd, void *b, size_t n, off_t o, size_t bl), (fd, b, n, o, bl),
       (int64_t)n, 1, (int64_t)bl, (ssize_t)syscall(SYS_pread64, fd, b, n, o))
IP_CHK(ssize_t, __pread64_chk, (int fd, void *b, size_t n, off64_t o, size_t bl), (fd, b, n, o, bl),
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
IP_CHK(size_t, __fread_chk, (void *p, size_t pl, size_t sz, size_t n, FILE *s), (p, pl, sz, n, s),
       (int64_t)n, (int64_t)sz, (int64_t)pl, real_fread ? real_fread(p, sz, n, s) : 0u)
IP_CHK(size_t, __fread_unlocked_chk, (void *p, size_t pl, size_t sz, size_t n, FILE *s), (p, pl, sz, n, s),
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
IP_VCA(__printf_chk, (int fl, const char *f, ...), real___vfprintf_chk, real_vfprintf, (stdout, fl, f, ap), (stdout, f, ap))
IP_VCA(__fprintf_chk, (FILE *s, int fl, const char *f, ...), real___vfprintf_chk, real_vfprintf, (s, fl, f, ap), (s, f, ap))
IP_VC(__vprintf_chk, (int fl, const char *f, va_list ap), real___vfprintf_chk, real_vfprintf, (stdout, fl, f, ap), (stdout, f, ap))
IP_VC(__vfprintf_chk, (FILE *s, int fl, const char *f, va_list ap), real___vfprintf_chk, real_vfprintf, (s, fl, f, ap), (s, f, ap))
IP_VCA(__dprintf_chk, (int fd, int fl, const char *f, ...), real___vdprintf_chk, real_vdprintf, (fd, fl, f, ap), (fd, f, ap))
IP_VC(__vdprintf_chk, (int fd, int fl, const char *f, va_list ap), real___vdprintf_chk, real_vdprintf, (fd, fl, f, ap), (fd, f, ap))

IP_W(int, puts, (const char *s), (s), return EOF)
IP_W(int, fputs, (const char *s, FILE *st), (s, st), return EOF)
IP_W(int, putchar, (int c), (c), return EOF)
IP_W(int, fputc, (int c, FILE *st), (c, st), return EOF)
int (putc)(int c, FILE *st) { check_rt("putc"); ensure_initialized(); return real_putc ? real_putc(c, st) : EOF; }
IP_W(int, _IO_putc, (int c, FILE *st), (c, st), return EOF)
IP_W(int, fflush, (FILE *st), (st), return EOF)
