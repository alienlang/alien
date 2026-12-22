/* AMPK fixed worker thread pool (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.3 step 8 and 7.6).
 * Lives inside Region 0 of the static slab: zero heap allocation after open, guided dynamic
 * chunking over work items, cache-line-isolated dispatch/cursor/waiter/per-worker completion
 * stamps with time-bounded (250 us) spinning and automatic short-spin fallback under CPU
 * oversubscription, then futex (Linux/Android) or Dekker-guarded condvar (Apple/POSIX),
 * Android/Linux cpufreq/cpu_capacity big-core pinning (intersected with inherited affinity and
 * sized for all eff_threads so workers never collapse onto fewer cores than active threads) and
 * Apple user-interactive QoS (each disabled by opts.disable_thread_pinning), ampk_fenv_call once
 * per worker task, and measured stack touch at startup. */
#define _DARWIN_C_SOURCE 1
#define _GNU_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

#if defined(AMPK_AUDIT_POSIX_SHIM) && !defined(__wasm__)
#define AMPK_POSIX_POOL 1
#elif defined(__has_include)
#if __has_include(<pthread.h>) && !defined(__wasm__)
#define AMPK_POSIX_POOL 1
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(__wasm__)
#define AMPK_POSIX_POOL 1
#endif

#if defined(AMPK_POSIX_POOL)
#if defined(AMPK_AUDIT_POSIX_SHIM)
/* Minimal POSIX/Linux/Apple declarations for cross-target AArch64 ISA auditing without a sysroot. */
typedef struct { uint64_t _opaque[8]; } pthread_mutex_t, pthread_cond_t, pthread_attr_t;
typedef uint64_t pthread_t;
int pthread_mutex_init(pthread_mutex_t *, const void *), pthread_mutex_destroy(pthread_mutex_t *),
    pthread_mutex_lock(pthread_mutex_t *), pthread_mutex_unlock(pthread_mutex_t *),
    pthread_cond_init(pthread_cond_t *, const void *), pthread_cond_destroy(pthread_cond_t *),
    pthread_cond_wait(pthread_cond_t *, pthread_mutex_t *), pthread_cond_signal(pthread_cond_t *),
    pthread_cond_broadcast(pthread_cond_t *), pthread_attr_init(pthread_attr_t *),
    pthread_attr_destroy(pthread_attr_t *), pthread_attr_setstacksize(pthread_attr_t *, size_t),
    pthread_create(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *), pthread_join(pthread_t, void **);
struct timespec { long tv_sec, tv_nsec; };
int clock_gettime(int, struct timespec *);
#if defined(__linux__)
#define AMPK_USE_FUTEX 1
#define SYS_futex 98
#define FUTEX_WAIT_PRIVATE 128
#define FUTEX_WAKE_PRIVATE 129
#define INT_MAX 2147483647
#define O_RDONLY 0
#define O_CLOEXEC 02000000
#define EINTR 4
#define CPU_SETSIZE 1024
#define CLOCK_MONOTONIC 1
typedef struct { uint64_t bits[16]; } cpu_set_t;
static inline void CPU_ZERO(cpu_set_t *s) { AMPK_MEMSET(s, 0, sizeof(*s)); }
typedef long ssize_t;
extern int ampk_audit_errno(void);
long syscall(long, ...);
int open(const char *, int, ...), close(int), sched_getaffinity(int, size_t, cpu_set_t *),
    sched_setaffinity(int, size_t, const cpu_set_t *);
ssize_t read(int, void *, size_t);
#elif defined(__APPLE__)
#define QOS_CLASS_USER_INTERACTIVE 0x21u
#define CLOCK_MONOTONIC 6
#define _SC_NPROCESSORS_ONLN 58
int pthread_set_qos_class_self_np(unsigned, int);
long sysconf(int);
#endif
#else
#include <pthread.h>
#include <time.h>
#include <unistd.h>
#if defined(__linux__)
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/futex.h>
#include <sched.h>
#include <sys/syscall.h>
#define AMPK_USE_FUTEX 1
#elif defined(__APPLE__)
#include <pthread/qos.h>
#endif
#endif
#include <stdatomic.h>

#if defined(AMPK_USE_FUTEX)
_Static_assert(sizeof(_Atomic uint32_t) == sizeof(uint32_t) && _Alignof(_Atomic uint32_t) == _Alignof(uint32_t),
               "futex requires _Atomic uint32_t to match uint32_t layout");
#endif

#define AMPK_POOL_MAX_WORKERS 64u
#define AMPK_POOL_FAST_SPINS 2048u
#define AMPK_POOL_OVERSUB_SPINS 32u
#define AMPK_POOL_SPIN_NS 250000ull
#define AMPK_POOL_MAX_TIME_SPINS 2097152u

static inline void ampk_cpu_pause(void) {
#if defined(__aarch64__) && defined(__has_builtin)
#if __has_builtin(__builtin_arm_yield)
    __builtin_arm_yield();
#endif
#elif defined(__x86_64__)
    __builtin_ia32_pause();
#endif
}

static inline uint64_t pool_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0 || ts.tv_sec < 0 || ts.tv_nsec < 0) return 0u;
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static uint32_t detect_avail_cpus(void) {
#if defined(AMPK_USE_FUTEX)
    cpu_set_t allowed;
    CPU_ZERO(&allowed);
    if (sched_getaffinity(0, sizeof(allowed), &allowed) == 0) {
        uint32_t limit = (CPU_SETSIZE < 1024) ? (uint32_t)CPU_SETSIZE : 1024u;
        int64_t n = ampk_pool_e3_collect_cpus(&allowed, (int64_t)sizeof(allowed), NULL, 0, (int64_t)limit, 0);
        if (n > 0) return (uint32_t)n;
    }
    return 1u;
#else
    long n = sysconf(_SC_NPROCESSORS_ONLN);
    return (n > 0) ? (uint32_t)n : 1u;
#endif
}

typedef struct ampk_pool ampk_pool;
typedef struct { ampk_pool *pool; uint32_t tid; } ampk_worker_arg;

/* Cache-line isolated per-worker completion stamp and status so 8+ workers never false-share. */
typedef struct { _Alignas(64) _Atomic uint64_t done_gen; int rc; } ampk_worker_slot;

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile_host_native.aln assumes little-endian");
#endif

#if defined(AMPK_USE_FUTEX)
typedef uint32_t ampk_gen_val_t;
#else
typedef uint64_t ampk_gen_val_t;
#endif

struct ampk_pool {
    uint32_t n_threads, created, fast_spins; int disable_pinning; uint64_t spin_budget_ns;
#if defined(AMPK_USE_FUTEX)
    int has_big_mask; cpu_set_t big_mask;
#else
    pthread_mutex_t mu; pthread_cond_t cv_work, cv_done;
#endif
    _Alignas(64) _Atomic ampk_gen_val_t gen; _Atomic uint32_t stop;
    ampk_par_task_fn fn; void *ctx; uint32_t total_items, static_n, dyn_chunk;
    _Alignas(64) _Atomic uint64_t next_item; _Atomic uint32_t err_flag;
    _Alignas(64) _Atomic uint32_t work_waiters;
#if defined(AMPK_USE_FUTEX)
    _Alignas(64) _Atomic uint32_t done_seq; _Atomic uint32_t done_waiter;
#else
    _Alignas(64) _Atomic uint32_t done_waiter;
#endif
    _Atomic uint32_t ready_cnt;
    _Alignas(64) _Atomic uint32_t max_stack;
    uintptr_t worker_top[AMPK_POOL_MAX_WORKERS];
    pthread_t threads[AMPK_POOL_MAX_WORKERS];
    ampk_worker_arg args[AMPK_POOL_MAX_WORKERS];
    ampk_worker_slot slots[AMPK_POOL_MAX_WORKERS];
};

#define A_LD(p, o) atomic_load_explicit((p), memory_order_##o)
#define A_ST(p, v, o) atomic_store_explicit((p), (v), memory_order_##o)
#define A_ADD(p, v, o) atomic_fetch_add_explicit((p), (v), memory_order_##o)
#define A_SUB(p, v, o) atomic_fetch_sub_explicit((p), (v), memory_order_##o)

#if defined(AMPK_USE_FUTEX)
static void futex_wait(_Atomic uint32_t *a, uint32_t exp) {
    (void)syscall(SYS_futex, (uint32_t *)a, FUTEX_WAIT_PRIVATE, exp, NULL, NULL, 0);
}
static void futex_wake(_Atomic uint32_t *a, int n) {
    (void)syscall(SYS_futex, (uint32_t *)a, FUTEX_WAKE_PRIVATE, n, NULL, NULL, 0);
}

/* Read unsigned integer metric from `/sys/devices/system/cpu/cpu<id>/<sfx>` (0 if unreadable/invalid;
 * accepts leading blanks; fails closed with 0 on uint64 overflow). */
static uint64_t read_cpu_sysfs_u64(uint32_t cpu, const char *sfx) {
    char path[80], buf[32]; size_t slen = 0u;
    if (sfx) while (sfx[slen] && slen < 79u) slen++;
    (void)ampk_pool_e3_fmt_sysfs(path, 80, sfx, (int64_t)slen, (int64_t)cpu);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0u;
    ssize_t n;
    do { n = read(fd, buf, sizeof(buf) - 1u); } while (n < 0 &&
#if !defined(AMPK_AUDIT_POSIX_SHIM)
             errno == EINTR
#else
             ampk_audit_errno() == EINTR
#endif
    );
    close(fd);
    uint64_t v = 0u;
    return (n > 0 && ampk_open_parse_u64(buf, (int64_t)n, 0, 0, &v, 8)) ? v : 0u;
}

/* Read one consistent sysfs performance metric across all allowed CPUs (returns 1 iff all readable & heterogeneous). */
static int read_cpu_metric_all(const uint32_t *cpus, uint32_t n_avail, const char *sfx, uint64_t *vals) {
    uint64_t fmax = 0u, fmin = UINT64_MAX;
    for (uint32_t i = 0u; i < n_avail; i++) {
        uint64_t f = read_cpu_sysfs_u64(cpus[i], sfx);
        if (f == 0u) return 0;
        vals[i] = f; if (f > fmax) fmax = f; if (f < fmin) fmin = f;
    }
    return fmax > fmin;
}

/* Detect fastest heterogeneous cores within the inherited affinity mask (Section 7.6): tries
 * cpuinfo_max_freq, scaling_max_freq, then ARM EAS cpu_capacity (comparing one consistent unit across
 * the inherited CPU set; picks descending tiers until >= need_cores so workers never collapse onto
 * fewer cores than active threads, without widening host cpuset/taskset masks). */
static int detect_big_cores(uint32_t need_cores, cpu_set_t *out_mask) {
    static const char *const k_m[3] = {"/cpufreq/cpuinfo_max_freq", "/cpufreq/scaling_max_freq", "/cpu_capacity"};
    cpu_set_t allowed; CPU_ZERO(&allowed);
    if (sched_getaffinity(0, sizeof(allowed), &allowed) != 0) return 0;
    uint32_t limit = (CPU_SETSIZE < 1024) ? (uint32_t)CPU_SETSIZE : 1024u, cpus[256];
    uint64_t freqs[256];
    int64_t na = ampk_pool_e3_collect_cpus(&allowed, (int64_t)sizeof(allowed), cpus, (int64_t)sizeof(cpus),
                                           (int64_t)limit, 256);
    if (na <= (int64_t)need_cores) return 0;
    int found = 0;
    for (int m = 0; m < 3 && !found; m++) found = read_cpu_metric_all(cpus, (uint32_t)na, k_m[m], freqs);
    if (!found) return 0;
    AMPK_MEMSET(out_mask, 0, sizeof(*out_mask));
    AMPK_MEMCPY(out_mask, &need_cores, sizeof(need_cores));
    return (int)ampk_pool_e3_select_big_tiers(cpus, na * 4, freqs, na * 8, out_mask, (int64_t)sizeof(*out_mask));
}
#else
static void pool_destroy_sync(ampk_pool *p) {
    pthread_cond_destroy(&p->cv_done); pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu);
}
#endif

/* Touch `AMPK_STACK_TOUCH_BYTES` of the worker stack so startup pages are charged before open returns. */
#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
static void touch_worker_stack(void) {
    volatile uint8_t probe[AMPK_STACK_TOUCH_BYTES];
    for (size_t i = 0; i < sizeof(probe); i += 4096u) probe[i] = 0u;
    probe[sizeof(probe) - 1u] = 0u;
}

typedef struct { ampk_pool *pool; uint32_t tid; } worker_fenv_ctx;

void ampk_pool_record_sp(void *pool_mem, uint32_t tid, uintptr_t leaf_addr) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || tid == 0u || tid >= p->n_threads || p->worker_top[tid] == 0u) return;
    uintptr_t top = p->worker_top[tid], diff = (top >= leaf_addr) ? (top - leaf_addr) : (leaf_addr - top);
    uint32_t used = (diff > UINT32_MAX) ? UINT32_MAX : (uint32_t)diff, prev = A_LD(&p->max_stack, relaxed);
    while (used > prev && !atomic_compare_exchange_weak_explicit(&p->max_stack, &prev, used,
                                                                 memory_order_relaxed, memory_order_relaxed)) {}
}

static inline int pool_call_task(ampk_pool *p, uint32_t tid, uint32_t beg, uint32_t end) {
    int rc = p->fn(p->ctx, tid, beg, end);
    if (rc != AMPK_OK) A_ST(&p->err_flag, 1u, relaxed);
    return rc;
}

/* Dispatch execution on thread `tid` (equal static split if dyn_chunk==0, else static prefix + dynamic tail). */
static int pool_exec_chunks(ampk_pool *p, uint32_t tid) {
    uint32_t total = p->total_items, nt = p->n_threads, chunk = p->dyn_chunk;
    if (chunk == 0u) {
        uint32_t q = total / nt, rem = total % nt;
        uint32_t beg = tid * q + (tid < rem ? tid : rem), end = beg + q + (tid < rem ? 1u : 0u);
        return (beg < end) ? pool_call_task(p, tid, beg, end) : AMPK_OK;
    }
    if (p->static_n > 0u) {
        int rc = pool_call_task(p, tid, tid * p->static_n, (tid + 1u) * p->static_n);
        if (rc != AMPK_OK) return rc;
    }
    while (A_LD(&p->err_flag, relaxed) == 0u && A_LD(&p->next_item, relaxed) < (uint64_t)total) {
        uint64_t beg64 = A_ADD(&p->next_item, (uint64_t)chunk, relaxed);
        if (beg64 >= (uint64_t)total) break;
        uint32_t beg = (uint32_t)beg64, end = (total - beg < chunk) ? total : (beg + chunk);
        int rc = pool_call_task(p, tid, beg, end);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

static int worker_fenv_trampoline(void *arg) {
    worker_fenv_ctx *c = (worker_fenv_ctx *)arg;
    return pool_exec_chunks(c->pool, c->tid);
}

static inline int pool_spin_expired(const ampk_pool *p, uint32_t spins, uint64_t *t0) {
    if (spins < p->fast_spins) return 0;
    if (p->spin_budget_ns == 0u || spins >= AMPK_POOL_MAX_TIME_SPINS) return 1;
    if ((spins & 1023u) == 0u) {
        uint64_t now = pool_now_ns();
        if (now == 0u) return 1;
        if (*t0 == 0u) *t0 = now;
        else if (now < *t0 || now - *t0 >= p->spin_budget_ns) return 1;
    }
    return 0;
}

static void apply_worker_placement(const ampk_pool *p) {
    if (p->disable_pinning) return;
#if defined(AMPK_USE_FUTEX)
    if (p->has_big_mask) (void)sched_setaffinity(0, sizeof(cpu_set_t), &p->big_mask);
#elif defined(__APPLE__)
    (void)pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
#else
    (void)p;
#endif
}

/* Wait until p->gen advances past seen_gen or p->stop is set; returns the new generation. */
static ampk_gen_val_t worker_wait_gen(ampk_pool *p, ampk_gen_val_t seen_gen) {
    ampk_gen_val_t g = A_LD(&p->gen, relaxed);
    uint32_t spins = 0u; uint64_t t0 = 0u;
    while (g == seen_gen && !pool_spin_expired(p, spins, &t0)) {
        ampk_cpu_pause(); spins++; g = A_LD(&p->gen, relaxed);
    }
    if (g == seen_gen && !A_LD(&p->stop, acquire)) {
#if !defined(AMPK_USE_FUTEX)
        pthread_mutex_lock(&p->mu);
#endif
        A_ADD(&p->work_waiters, 1u, seq_cst);
        while ((g = A_LD(&p->gen, seq_cst)) == seen_gen && !A_LD(&p->stop, seq_cst)) {
#if defined(AMPK_USE_FUTEX)
            futex_wait(&p->gen, seen_gen);
#else
            pthread_cond_wait(&p->cv_work, &p->mu);
#endif
        }
        A_SUB(&p->work_waiters, 1u, release);
#if !defined(AMPK_USE_FUTEX)
        pthread_mutex_unlock(&p->mu);
#endif
    }
    return g;
}

static inline void pool_call_wake(ampk_pool *p) {
#if defined(AMPK_USE_FUTEX)
    futex_wake(&p->gen, INT_MAX);
#else
    pthread_mutex_lock(&p->mu); pthread_cond_broadcast(&p->cv_work); pthread_mutex_unlock(&p->mu);
#endif
}
static inline void pool_sig_ready(ampk_pool *p) {
#if defined(AMPK_USE_FUTEX)
    A_ADD(&p->ready_cnt, 1u, seq_cst); futex_wake(&p->ready_cnt, 1);
#else
    pthread_mutex_lock(&p->mu); A_ADD(&p->ready_cnt, 1u, release);
    pthread_cond_signal(&p->cv_done); pthread_mutex_unlock(&p->mu);
#endif
}
static inline void pool_sig_done(ampk_pool *p) {
#if defined(AMPK_USE_FUTEX)
    A_ADD(&p->done_seq, 1u, seq_cst); futex_wake(&p->done_seq, 1);
#else
    pthread_mutex_lock(&p->mu); pthread_cond_signal(&p->cv_done); pthread_mutex_unlock(&p->mu);
#endif
}

static void *worker_main(void *arg) {
    volatile uint8_t anchor = 0u;
    ampk_worker_arg *wa = (ampk_worker_arg *)arg;
    ampk_pool *p = wa->pool; uint32_t tid = wa->tid;
    p->worker_top[tid] = (uintptr_t)&anchor;
    apply_worker_placement(p); touch_worker_stack();
    ampk_gen_val_t seen_gen = 0u;
    pool_sig_ready(p);
    for (;;) {
        ampk_gen_val_t g = worker_wait_gen(p, seen_gen);
        atomic_thread_fence(memory_order_acquire);
        if (A_LD(&p->stop, acquire)) break;
        seen_gen = g;
        int rc = AMPK_OK;
        if (p->total_items > p->n_threads || tid < p->total_items) {
            worker_fenv_ctx fc = {p, tid};
            rc = ampk_fenv_call(worker_fenv_trampoline, &fc);
        }
        p->slots[tid].rc = rc;
        A_ST(&p->slots[tid].done_gen, (uint64_t)g, seq_cst);
        if (A_LD(&p->done_waiter, seq_cst) != 0u) pool_sig_done(p);
    }
    return NULL;
}

size_t ampk_pool_struct_bytes(uint32_t eff_threads) {
    return (eff_threads > 1u) ? ((sizeof(ampk_pool) + 63u) & ~(size_t)63u) : 0u;
}

_Static_assert(AMPK_POOL_MAX_WORKERS == 64u && _Alignof(ampk_pool) == 64u &&
               AMPK_MIN_WORKER_STACK == 65536u && AMPK_POOL_OVERSUB_SPINS == 32u &&
               AMPK_POOL_FAST_SPINS == 2048u && AMPK_POOL_SPIN_NS == 250000ull && sizeof(uint64_t) == 8u,
               "ml_mobile_host_native.aln pool init & hetero config pin");

int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used) {
    if (eff_threads <= 1u) { if (out_stack_used) *out_stack_used = 0u; return AMPK_OK; }
    uint64_t cfg[2] = {0u, 0u};
    if (!ampk_pool_e4_init_cfg((int64_t)(uintptr_t)mem, (int64_t)eff_threads, (int64_t)stack_bytes,
                               (int64_t)detect_avail_cpus(), cfg, 16)) return AMPK_ERR_ARG;
    ampk_pool *p = (ampk_pool *)mem; AMPK_MEMSET(p, 0, sizeof(*p));
    p->n_threads = eff_threads; p->disable_pinning = disable_pinning;
    p->fast_spins = (uint32_t)cfg[0]; p->spin_budget_ns = cfg[1];
    uint32_t workers = eff_threads - 1u;
#if defined(AMPK_USE_FUTEX)
    if (!disable_pinning) p->has_big_mask = detect_big_cores(eff_threads, &p->big_mask);
#else
    if (pthread_mutex_init(&p->mu, NULL) != 0) return AMPK_ERR_MEMORY;
    if (pthread_cond_init(&p->cv_work, NULL) != 0) { pthread_mutex_destroy(&p->mu); return AMPK_ERR_MEMORY; }
    if (pthread_cond_init(&p->cv_done, NULL) != 0) {
        pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu); return AMPK_ERR_MEMORY;
    }
#endif
    pthread_attr_t attr;
    int attr_ok = (pthread_attr_init(&attr) == 0);
    if (!attr_ok || pthread_attr_setstacksize(&attr, stack_bytes) != 0) {
        if (attr_ok) pthread_attr_destroy(&attr);
#if !defined(AMPK_USE_FUTEX)
        pool_destroy_sync(p);
#endif
        return AMPK_ERR_MEMORY;
    }
    for (uint32_t i = 0; i < workers; i++) {
        p->args[i] = (ampk_worker_arg){p, i + 1u};
        if (pthread_create(&p->threads[i], &attr, worker_main, &p->args[i]) != 0) {
            pthread_attr_destroy(&attr); p->created = i; ampk_pool_destroy(p); return AMPK_ERR_MEMORY;
        }
        p->created = i + 1u;
    }
    pthread_attr_destroy(&attr);
#if defined(AMPK_USE_FUTEX)
    uint32_t rc;
    while ((rc = A_LD(&p->ready_cnt, seq_cst)) < workers) futex_wait(&p->ready_cnt, rc);
#else
    pthread_mutex_lock(&p->mu);
    while (A_LD(&p->ready_cnt, acquire) < workers) pthread_cond_wait(&p->cv_done, &p->mu);
    pthread_mutex_unlock(&p->mu);
#endif
    if (out_stack_used) *out_stack_used = A_LD(&p->max_stack, acquire);
    return AMPK_OK;
}

static inline uint32_t advance_done_tid(const ampk_pool *p, uint32_t tid, uint64_t target, memory_order ord) {
    while (tid < p->n_threads && atomic_load_explicit(&p->slots[tid].done_gen, ord) == target) tid++;
    return tid;
}

static int pool_run_impl(void *pool_mem, uint32_t total_items, ampk_par_task_fn fn, void *ctx, int dynamic) {
    if (!fn) return AMPK_ERR_ARG;
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || p->n_threads <= 1u || total_items <= 1u) return fn(ctx, 0u, 0u, total_items);
    p->fn = fn; p->ctx = ctx; p->total_items = total_items;
    uint32_t nt = p->n_threads;
    if (!dynamic || total_items <= nt) {
        p->static_n = 0u; p->dyn_chunk = 0u;
    } else {
        uint32_t sn = (total_items / 2u) / nt, static_end = sn * nt;
        uint64_t denom = 3ull * (uint64_t)nt;
        uint32_t dc = (uint32_t)(((uint64_t)(total_items - static_end) + denom - 1ull) / denom);
        p->static_n = sn; p->dyn_chunk = dc < 1u ? 1u : dc;
        A_ST(&p->next_item, (uint64_t)static_end, relaxed);
    }
    A_ST(&p->err_flag, 0u, relaxed);
    ampk_gen_val_t next_g = A_LD(&p->gen, relaxed) + 1u;
    if (next_g == 0u) next_g = 1u;
    A_ST(&p->gen, next_g, seq_cst);
    if (A_LD(&p->work_waiters, seq_cst) > 0u) pool_call_wake(p);
    uint64_t target = (uint64_t)next_g;
    p->slots[0].rc = pool_exec_chunks(p, 0u);
    uint32_t done_tid = 1u, spins = 0u; uint64_t t0 = 0u;
    while ((done_tid = advance_done_tid(p, done_tid, target, memory_order_relaxed)) < p->n_threads &&
           !pool_spin_expired(p, spins, &t0)) { ampk_cpu_pause(); spins++; }
    done_tid = advance_done_tid(p, done_tid, target, memory_order_acquire);
    if (done_tid < p->n_threads) {
#if defined(AMPK_USE_FUTEX)
        A_ST(&p->done_waiter, 1u, seq_cst);
        for (;;) {
            uint32_t seq = A_LD(&p->done_seq, seq_cst);
            if ((done_tid = advance_done_tid(p, done_tid, target, memory_order_seq_cst)) >= p->n_threads) break;
            futex_wait(&p->done_seq, seq);
        }
        A_ST(&p->done_waiter, 0u, release);
#else
        pthread_mutex_lock(&p->mu);
        A_ST(&p->done_waiter, 1u, seq_cst);
        while ((done_tid = advance_done_tid(p, done_tid, target, memory_order_seq_cst)) < p->n_threads)
            pthread_cond_wait(&p->cv_done, &p->mu);
        A_ST(&p->done_waiter, 0u, release);
        pthread_mutex_unlock(&p->mu);
#endif
    }
    atomic_thread_fence(memory_order_acquire);
    for (uint32_t i = 0u; i < p->n_threads; i++) if (p->slots[i].rc != AMPK_OK) return p->slots[i].rc;
    return AMPK_OK;
}

int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn fn, void *ctx) { return pool_run_impl(p, n, fn, ctx, 0); }
int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn fn, void *ctx) { return pool_run_impl(p, n, fn, ctx, 1); }

void ampk_pool_destroy(void *pool_mem) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || p->n_threads <= 1u) return;
#if !defined(AMPK_USE_FUTEX)
    pthread_mutex_lock(&p->mu);
#endif
    A_ST(&p->stop, 1u, seq_cst);
    A_ADD(&p->gen, 1u, seq_cst);
#if defined(AMPK_USE_FUTEX)
    futex_wake(&p->gen, INT_MAX);
#else
    pthread_cond_broadcast(&p->cv_work); pthread_mutex_unlock(&p->mu);
#endif
    for (uint32_t i = 0; i < p->created; i++) pthread_join(p->threads[i], NULL);
#if !defined(AMPK_USE_FUTEX)
    pool_destroy_sync(p);
#endif
    p->created = 0u; p->n_threads = 0u;
}

uint32_t ampk_pool_max_stack_used(const void *p) { return p ? A_LD(&((const ampk_pool *)p)->max_stack, acquire) : 0u; }
#undef A_LD
#undef A_ST
#undef A_ADD
#undef A_SUB
#else
size_t ampk_pool_struct_bytes(uint32_t t) { (void)t; return 0u; }
int ampk_pool_init(void *m, uint32_t t, size_t s, int d, uint32_t *u) {
    (void)m; (void)t; (void)s; (void)d; if (u) *u = 0u; return AMPK_OK;
}
int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn fn, void *ctx) {
    (void)p; return fn ? fn(ctx, 0u, 0u, n) : AMPK_ERR_ARG;
}
int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn fn, void *ctx) { return ampk_pool_run(p, n, fn, ctx); }
void ampk_pool_destroy(void *p) { (void)p; }
void ampk_pool_record_sp(void *p, uint32_t t, uintptr_t a) { (void)p; (void)t; (void)a; }
uint32_t ampk_pool_max_stack_used(const void *p) { (void)p; return 0u; }
#endif

#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute pop
#endif
