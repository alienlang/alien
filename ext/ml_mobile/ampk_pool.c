/* AMPK fixed worker thread pool (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.3 step 8 and 7.6).
 * Lives inside Region 0 of the static slab: zero heap allocation after open, static work-range
 * dispatch, lock-free per-worker 64B-isolated completion stamps with time-bounded (40 us) spinning
 * and automatic short-spin fallback under CPU oversubscription, then futex (Linux/Android) or
 * Dekker-guarded condvar (Apple/POSIX), Android/Linux cpufreq big-core pinning (intersected with
 * inherited affinity and never collapsing workers onto fewer cores than worker count) and Apple
 * user-interactive QoS (each disabled by opts.disable_thread_pinning), ampk_fenv_call on every
 * worker task, and measured stack touch at startup. */
#define _DARWIN_C_SOURCE 1
#define _GNU_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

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
/* Minimal POSIX/Linux/Apple declarations for cross-target AArch64 ISA auditing without a sysroot:
 * Linux/Android targets audit the REAL futex + cpufreq + sched_setaffinity code path, while Apple
 * targets audit the REAL condvar + QoS code path, verifying zero LSE/FMA in shipped code. */
typedef struct { uint64_t _opaque[8]; } pthread_mutex_t;
typedef struct { uint64_t _opaque[8]; } pthread_cond_t;
typedef struct { uint64_t _opaque[8]; } pthread_attr_t;
typedef uint64_t pthread_t;
int pthread_mutex_init(pthread_mutex_t *, const void *);
int pthread_mutex_destroy(pthread_mutex_t *);
int pthread_mutex_lock(pthread_mutex_t *);
int pthread_mutex_unlock(pthread_mutex_t *);
int pthread_cond_init(pthread_cond_t *, const void *);
int pthread_cond_destroy(pthread_cond_t *);
int pthread_cond_wait(pthread_cond_t *, pthread_mutex_t *);
int pthread_cond_signal(pthread_cond_t *);
int pthread_cond_broadcast(pthread_cond_t *);
int pthread_attr_init(pthread_attr_t *);
int pthread_attr_destroy(pthread_attr_t *);
int pthread_attr_setstacksize(pthread_attr_t *, size_t);
int pthread_create(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *);
int pthread_join(pthread_t, void **);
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
typedef struct { uint64_t bits[16]; } cpu_set_t;
static inline void CPU_ZERO(cpu_set_t *s) { AMPK_MEMSET(s, 0, sizeof(*s)); }
static inline void CPU_SET(int c, cpu_set_t *s) { s->bits[(unsigned)c >> 6] |= 1ull << ((unsigned)c & 63u); }
static inline int CPU_ISSET(int c, const cpu_set_t *s) { return (int)((s->bits[(unsigned)c >> 6] >> ((unsigned)c & 63u)) & 1ull); }
typedef long ssize_t;
extern int ampk_audit_errno(void);
long syscall(long, ...);
int open(const char *, int, ...);
ssize_t read(int, void *, size_t);
int close(int);
int sched_getaffinity(int, size_t, cpu_set_t *);
int sched_setaffinity(int, size_t, const cpu_set_t *);
#define CLOCK_MONOTONIC 1
struct timespec { long tv_sec; long tv_nsec; };
int clock_gettime(int, struct timespec *);
#elif defined(__APPLE__)
#define QOS_CLASS_USER_INTERACTIVE 0x21u
int pthread_set_qos_class_self_np(unsigned, int);
#define CLOCK_MONOTONIC 6
#define _SC_NPROCESSORS_ONLN 58
struct timespec { long tv_sec; long tv_nsec; };
int clock_gettime(int, struct timespec *);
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
#define AMPK_POOL_FAST_SPINS 256u
#define AMPK_POOL_OVERSUB_SPINS 32u
#define AMPK_POOL_SPIN_NS 40000ull
#define AMPK_POOL_MAX_TIME_SPINS 65536u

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
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0u;
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static uint32_t detect_avail_cpus(void) {
#if defined(AMPK_USE_FUTEX)
    cpu_set_t allowed;
    CPU_ZERO(&allowed);
    if (sched_getaffinity(0, sizeof(allowed), &allowed) == 0) {
        uint32_t limit = (CPU_SETSIZE < 1024) ? (uint32_t)CPU_SETSIZE : 1024u;
        uint32_t n = 0u;
        for (uint32_t c = 0u; c < limit; c++) {
            if (CPU_ISSET((int)c, &allowed)) n++;
        }
        if (n > 0u) return n;
    }
    return 1u;
#else
    long n = sysconf(_SC_NPROCESSORS_ONLN);
    return (n > 0) ? (uint32_t)n : 1u;
#endif
}

typedef struct ampk_pool ampk_pool;

typedef struct {
    ampk_pool *pool;
    uint32_t tid;
} ampk_worker_arg;

/* Cache-line isolated per-worker completion stamp so 8+ workers never contend on one LL/SC counter. */
typedef struct {
    _Alignas(64) _Atomic uint64_t done_gen;
} ampk_worker_slot;

struct ampk_pool {
    uint32_t n_threads;
    uint32_t created;
    int disable_pinning;
    uint32_t fast_spins;
    uint64_t spin_budget_ns;
#if defined(AMPK_USE_FUTEX)
    int has_big_mask;
    cpu_set_t big_mask;
    _Alignas(64) _Atomic uint32_t gen;
    _Atomic uint32_t work_waiters;
    _Atomic uint32_t stop;
    _Alignas(64) _Atomic uint32_t done_seq;
    _Atomic uint32_t done_waiter;
    _Atomic uint32_t ready_cnt;
#else
    pthread_mutex_t mu;
    pthread_cond_t cv_work;
    pthread_cond_t cv_done;
    _Alignas(64) _Atomic uint64_t gen;
    _Atomic uint32_t work_waiters;
    _Atomic uint32_t stop;
    _Alignas(64) _Atomic uint32_t done_waiter;
    _Atomic uint32_t ready_cnt;
#endif
    _Alignas(64) _Atomic uint32_t max_stack;
    ampk_par_task_fn fn;
    void *ctx;
    uint32_t total_items;
    int rc[AMPK_POOL_MAX_WORKERS];
    uintptr_t worker_top[AMPK_POOL_MAX_WORKERS];
    pthread_t threads[AMPK_POOL_MAX_WORKERS];
    ampk_worker_arg args[AMPK_POOL_MAX_WORKERS];
    ampk_worker_slot slots[AMPK_POOL_MAX_WORKERS];
};

#if defined(AMPK_USE_FUTEX)
static void futex_wait(_Atomic uint32_t *addr, uint32_t expected) {
    (void)syscall(SYS_futex, (uint32_t *)addr, FUTEX_WAIT_PRIVATE, expected, NULL, NULL, 0);
}

static void futex_wake(_Atomic uint32_t *addr, int count) {
    (void)syscall(SYS_futex, (uint32_t *)addr, FUTEX_WAKE_PRIVATE, count, NULL, NULL, 0);
}

/* Format `/sys/devices/system/cpu/cpu<id>/cpufreq/cpuinfo_max_freq` without stdio/malloc. */
static void fmt_cpufreq_path(uint32_t cpu, char out[80]) {
    static const char pfx[] = "/sys/devices/system/cpu/cpu";
    static const char sfx[] = "/cpufreq/cpuinfo_max_freq";
    size_t p = 0u;
    for (size_t i = 0u; pfx[i]; i++) out[p++] = pfx[i];
    char dig[12];
    size_t nd = 0u;
    uint32_t v = cpu;
    do { dig[nd++] = (char)('0' + (v % 10u)); v /= 10u; } while (v > 0u);
    while (nd > 0u) out[p++] = dig[--nd];
    for (size_t i = 0u; sfx[i]; i++) out[p++] = sfx[i];
    out[p] = '\0';
}

/* Read unsigned integer frequency from sysfs cpufreq file (0 if unreadable). */
static uint64_t read_cpu_max_freq(uint32_t cpu) {
    char path[80];
    fmt_cpufreq_path(cpu, path);
    int fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return 0u;
    char buf[32];
    ssize_t n;
    do {
        n = read(fd, buf, sizeof(buf) - 1u);
    } while (n < 0
#if !defined(AMPK_AUDIT_POSIX_SHIM)
             && errno == EINTR
#else
             && ampk_audit_errno() == EINTR
#endif
    );
    close(fd);
    if (n <= 0) return 0u;
    uint64_t v = 0u;
    for (ssize_t i = 0; i < n; i++) {
        if (buf[i] >= '0' && buf[i] <= '9') v = v * 10u + (uint64_t)(buf[i] - '0');
        else break;
    }
    return v;
}

/* Detect fastest heterogeneous cores within the process's inherited affinity mask (Section 7.6):
 * picks descending frequency tiers until at least `need_cores` (worker count) cores are selected so
 * 1+4+4 / 1+3+2+2 Android SoCs never collapse all workers onto one prime core, and never widens host
 * cpuset/taskset masks. Returns 1 iff a strict subset of allowed cores with >= need_cores was built. */
static int detect_big_cores(uint32_t need_cores, cpu_set_t *out_mask) {
    cpu_set_t allowed;
    CPU_ZERO(&allowed);
    if (sched_getaffinity(0, sizeof(allowed), &allowed) != 0) return 0;
    uint32_t limit = (CPU_SETSIZE < 1024) ? (uint32_t)CPU_SETSIZE : 1024u;
    uint32_t cpus[256];
    uint64_t freqs[256];
    uint32_t n_avail = 0u;
    uint64_t fmax = 0u, fmin = UINT64_MAX;
    for (uint32_t c = 0u; c < limit; c++) {
        if (!CPU_ISSET((int)c, &allowed)) continue;
        if (n_avail >= 256u) return 0; /* >256 allowed CPUs: never truncate mask, leave unpinned */
        uint64_t f = read_cpu_max_freq(c);
        if (f == 0u) return 0; /* incomplete cpufreq visibility: leave unpinned */
        cpus[n_avail] = c;
        freqs[n_avail] = f;
        if (f > fmax) fmax = f;
        if (f < fmin) fmin = f;
        n_avail++;
    }
    if (n_avail <= need_cores || fmax <= fmin) return 0;
    CPU_ZERO(out_mask);
    uint32_t picked = 0u;
    uint64_t ceil_f = UINT64_MAX;
    while (picked < need_cores) {
        uint64_t tier_f = 0u;
        for (uint32_t i = 0u; i < n_avail; i++) {
            if (freqs[i] < ceil_f && freqs[i] > tier_f) tier_f = freqs[i];
        }
        if (tier_f == 0u) break;
        for (uint32_t i = 0u; i < n_avail; i++) {
            if (freqs[i] == tier_f) {
                CPU_SET((int)cpus[i], out_mask);
                picked++;
            }
        }
        ceil_f = tier_f;
    }
    return picked >= need_cores && picked < n_avail;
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

typedef struct {
    ampk_par_task_fn fn;
    void *ctx;
    uint32_t tid;
    uint32_t begin;
    uint32_t end;
} worker_fenv_ctx;

static void record_stack_depth(ampk_pool *pool, uint32_t used) {
    uint32_t prev = atomic_load_explicit(&pool->max_stack, memory_order_relaxed);
    while (used > prev &&
           !atomic_compare_exchange_weak_explicit(&pool->max_stack, &prev, used,
                                                  memory_order_relaxed, memory_order_relaxed)) {
    }
}

void ampk_pool_record_sp(void *pool_mem, uint32_t tid, uintptr_t leaf_addr) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || tid == 0u || tid >= p->n_threads) return;
    uintptr_t top = p->worker_top[tid];
    if (top == 0u) return;
    uintptr_t diff = (top >= leaf_addr) ? (top - leaf_addr) : (leaf_addr - top);
    record_stack_depth(p, (diff > UINT32_MAX) ? UINT32_MAX : (uint32_t)diff);
}

static int worker_fenv_trampoline(void *p) {
    worker_fenv_ctx *c = (worker_fenv_ctx *)p;
    return c->fn(c->ctx, c->tid, c->begin, c->end);
}

static void slice_for(uint32_t tid, uint32_t nt, uint32_t total, uint32_t *begin, uint32_t *end) {
    uint32_t base = total / nt;
    uint32_t rem = total % nt;
    *begin = tid * base + (tid < rem ? tid : rem);
    *end = *begin + base + (tid < rem ? 1u : 0u);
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

static void *worker_main(void *arg) {
    volatile uint8_t anchor = 0u;
    ampk_worker_arg *wa = (ampk_worker_arg *)arg;
    ampk_pool *p = wa->pool;
    uint32_t tid = wa->tid;
    p->worker_top[tid] = (uintptr_t)&anchor;
    apply_worker_placement(p);
    touch_worker_stack();

#if defined(AMPK_USE_FUTEX)
    uint32_t seen_gen = 0u;
    atomic_fetch_add_explicit(&p->ready_cnt, 1u, memory_order_seq_cst);
    futex_wake(&p->ready_cnt, 1);
    for (;;) {
        uint32_t g = atomic_load_explicit(&p->gen, memory_order_relaxed);
        uint32_t spins = 0u;
        uint64_t t0 = 0u;
        while (g == seen_gen && !atomic_load_explicit(&p->stop, memory_order_relaxed)) {
            if (spins >= p->fast_spins) {
                if (p->spin_budget_ns == 0u || spins >= AMPK_POOL_MAX_TIME_SPINS) break;
                if ((spins & 255u) == 0u) {
                    uint64_t now = pool_now_ns();
                    if (t0 == 0u) t0 = now;
                    else if (now == 0u || now - t0 >= p->spin_budget_ns) break;
                }
            }
            ampk_cpu_pause();
            spins++;
            g = atomic_load_explicit(&p->gen, memory_order_relaxed);
        }
        if (g == seen_gen && !atomic_load_explicit(&p->stop, memory_order_acquire)) {
            atomic_fetch_add_explicit(&p->work_waiters, 1u, memory_order_seq_cst);
            while ((g = atomic_load_explicit(&p->gen, memory_order_seq_cst)) == seen_gen &&
                   !atomic_load_explicit(&p->stop, memory_order_seq_cst)) {
                futex_wait(&p->gen, seen_gen);
            }
            atomic_fetch_sub_explicit(&p->work_waiters, 1u, memory_order_relaxed);
        }
        atomic_thread_fence(memory_order_acquire);
        if (atomic_load_explicit(&p->stop, memory_order_acquire)) break;
        seen_gen = g;
        uint32_t beg = 0u, end = 0u;
        slice_for(tid, p->n_threads, p->total_items, &beg, &end);
        int rc = AMPK_OK;
        if (beg < end) {
            worker_fenv_ctx fc = {p->fn, p->ctx, tid, beg, end};
            rc = ampk_fenv_call(worker_fenv_trampoline, &fc);
        }
        p->rc[tid] = rc;
        atomic_store_explicit(&p->slots[tid].done_gen, (uint64_t)g, memory_order_seq_cst);
        if (atomic_load_explicit(&p->done_waiter, memory_order_seq_cst) != 0u) {
            atomic_fetch_add_explicit(&p->done_seq, 1u, memory_order_seq_cst);
            futex_wake(&p->done_seq, 1);
        }
    }
#else
    pthread_mutex_lock(&p->mu);
    atomic_fetch_add_explicit(&p->ready_cnt, 1u, memory_order_release);
    pthread_cond_signal(&p->cv_done);
    uint64_t seen_gen = 0u;
    pthread_mutex_unlock(&p->mu);
    for (;;) {
        uint64_t g = atomic_load_explicit(&p->gen, memory_order_relaxed);
        uint32_t spins = 0u;
        uint64_t t0 = 0u;
        while (g == seen_gen && !atomic_load_explicit(&p->stop, memory_order_relaxed)) {
            if (spins >= p->fast_spins) {
                if (p->spin_budget_ns == 0u || spins >= AMPK_POOL_MAX_TIME_SPINS) break;
                if ((spins & 255u) == 0u) {
                    uint64_t now = pool_now_ns();
                    if (t0 == 0u) t0 = now;
                    else if (now == 0u || now - t0 >= p->spin_budget_ns) break;
                }
            }
            ampk_cpu_pause();
            spins++;
            g = atomic_load_explicit(&p->gen, memory_order_relaxed);
        }
        if (g == seen_gen && !atomic_load_explicit(&p->stop, memory_order_acquire)) {
            pthread_mutex_lock(&p->mu);
            atomic_fetch_add_explicit(&p->work_waiters, 1u, memory_order_seq_cst);
            while ((g = atomic_load_explicit(&p->gen, memory_order_seq_cst)) == seen_gen &&
                   !atomic_load_explicit(&p->stop, memory_order_seq_cst)) {
                pthread_cond_wait(&p->cv_work, &p->mu);
            }
            atomic_fetch_sub_explicit(&p->work_waiters, 1u, memory_order_relaxed);
            pthread_mutex_unlock(&p->mu);
        }
        atomic_thread_fence(memory_order_acquire);
        if (atomic_load_explicit(&p->stop, memory_order_acquire)) break;
        seen_gen = g;
        uint32_t beg = 0u, end = 0u;
        slice_for(tid, p->n_threads, p->total_items, &beg, &end);
        int rc = AMPK_OK;
        if (beg < end) {
            worker_fenv_ctx fc = {p->fn, p->ctx, tid, beg, end};
            rc = ampk_fenv_call(worker_fenv_trampoline, &fc);
        }
        p->rc[tid] = rc;
        atomic_store_explicit(&p->slots[tid].done_gen, g, memory_order_seq_cst);
        if (atomic_load_explicit(&p->done_waiter, memory_order_seq_cst) != 0u) {
            pthread_mutex_lock(&p->mu);
            pthread_cond_signal(&p->cv_done);
            pthread_mutex_unlock(&p->mu);
        }
    }
#endif
    return NULL;
}

size_t ampk_pool_struct_bytes(uint32_t eff_threads) {
    return (eff_threads > 1u) ? ((sizeof(ampk_pool) + 63u) & ~(size_t)63u) : 0u;
}

int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used) {
    if (eff_threads <= 1u) {
        if (out_stack_used) *out_stack_used = 0u;
        return AMPK_OK;
    }
    if (!mem || eff_threads > AMPK_POOL_MAX_WORKERS) return AMPK_ERR_ARG;
    ampk_pool *p = (ampk_pool *)mem;
    AMPK_MEMSET(p, 0, sizeof(*p));
    p->n_threads = eff_threads;
    p->disable_pinning = disable_pinning;
    uint32_t avail_cpus = detect_avail_cpus();
    if (eff_threads > avail_cpus) {
        p->fast_spins = AMPK_POOL_OVERSUB_SPINS;
        p->spin_budget_ns = 0u;
    } else {
        p->fast_spins = AMPK_POOL_FAST_SPINS;
        p->spin_budget_ns = AMPK_POOL_SPIN_NS;
    }
    uint32_t workers = eff_threads - 1u;
#if defined(AMPK_USE_FUTEX)
    if (!disable_pinning) p->has_big_mask = detect_big_cores(workers, &p->big_mask);
#else
    if (pthread_mutex_init(&p->mu, NULL) != 0) return AMPK_ERR_MEMORY;
    if (pthread_cond_init(&p->cv_work, NULL) != 0) { pthread_mutex_destroy(&p->mu); return AMPK_ERR_MEMORY; }
    if (pthread_cond_init(&p->cv_done, NULL) != 0) {
        pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu); return AMPK_ERR_MEMORY;
    }
#endif
    pthread_attr_t attr;
    if (pthread_attr_init(&attr) != 0) {
#if !defined(AMPK_USE_FUTEX)
        pthread_cond_destroy(&p->cv_done); pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu);
#endif
        return AMPK_ERR_MEMORY;
    }
    if (pthread_attr_setstacksize(&attr, stack_bytes) != 0) {
        pthread_attr_destroy(&attr);
#if !defined(AMPK_USE_FUTEX)
        pthread_cond_destroy(&p->cv_done); pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu);
#endif
        return AMPK_ERR_MEMORY;
    }
    for (uint32_t i = 0; i < workers; i++) {
        p->args[i].pool = p;
        p->args[i].tid = i + 1u;
        if (pthread_create(&p->threads[i], &attr, worker_main, &p->args[i]) != 0) {
            pthread_attr_destroy(&attr);
            p->created = i;
            ampk_pool_destroy(p);
            return AMPK_ERR_MEMORY;
        }
        p->created = i + 1u;
    }
    pthread_attr_destroy(&attr);
#if defined(AMPK_USE_FUTEX)
    uint32_t rc;
    while ((rc = atomic_load_explicit(&p->ready_cnt, memory_order_seq_cst)) < workers) {
        futex_wait(&p->ready_cnt, rc);
    }
#else
    pthread_mutex_lock(&p->mu);
    while (atomic_load_explicit(&p->ready_cnt, memory_order_acquire) < workers) {
        pthread_cond_wait(&p->cv_done, &p->mu);
    }
    pthread_mutex_unlock(&p->mu);
#endif
    if (out_stack_used) *out_stack_used = atomic_load_explicit(&p->max_stack, memory_order_acquire);
    return AMPK_OK;
}

static int all_workers_done(const ampk_pool *p, uint64_t target, memory_order ord) {
    for (uint32_t tid = 1u; tid < p->n_threads; tid++) {
        if (atomic_load_explicit(&p->slots[tid].done_gen, ord) != target) return 0;
    }
    return 1;
}

int ampk_pool_run(void *pool_mem, uint32_t total_items, ampk_par_task_fn fn, void *ctx) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || p->n_threads <= 1u || total_items <= 1u) return fn(ctx, 0u, 0u, total_items);
    p->fn = fn;
    p->ctx = ctx;
    p->total_items = total_items;
    for (uint32_t i = 0; i < p->n_threads; i++) p->rc[i] = AMPK_OK;
#if defined(AMPK_USE_FUTEX)
    uint32_t next_g = atomic_load_explicit(&p->gen, memory_order_relaxed) + 1u;
    atomic_store_explicit(&p->gen, next_g, memory_order_seq_cst);
    if (atomic_load_explicit(&p->work_waiters, memory_order_seq_cst) > 0u) {
        futex_wake(&p->gen, INT_MAX);
    }
    uint64_t target = (uint64_t)next_g;
#else
    uint64_t target = atomic_load_explicit(&p->gen, memory_order_relaxed) + 1u;
    atomic_store_explicit(&p->gen, target, memory_order_seq_cst);
    if (atomic_load_explicit(&p->work_waiters, memory_order_seq_cst) > 0u) {
        pthread_mutex_lock(&p->mu);
        pthread_cond_broadcast(&p->cv_work);
        pthread_mutex_unlock(&p->mu);
    }
#endif
    uint32_t beg0 = 0u, end0 = 0u;
    slice_for(0u, p->n_threads, total_items, &beg0, &end0);
    if (beg0 < end0) p->rc[0] = fn(ctx, 0u, beg0, end0);
    uint32_t spins = 0u;
    uint64_t t0 = 0u;
    while (!all_workers_done(p, target, memory_order_relaxed)) {
        if (spins >= p->fast_spins) {
            if (p->spin_budget_ns == 0u || spins >= AMPK_POOL_MAX_TIME_SPINS) break;
            if ((spins & 255u) == 0u) {
                uint64_t now = pool_now_ns();
                if (t0 == 0u) t0 = now;
                else if (now == 0u || now - t0 >= p->spin_budget_ns) break;
            }
        }
        ampk_cpu_pause();
        spins++;
    }
#if defined(AMPK_USE_FUTEX)
    if (!all_workers_done(p, target, memory_order_acquire)) {
        atomic_store_explicit(&p->done_waiter, 1u, memory_order_seq_cst);
        for (;;) {
            uint32_t seq = atomic_load_explicit(&p->done_seq, memory_order_seq_cst);
            if (all_workers_done(p, target, memory_order_seq_cst)) break;
            futex_wait(&p->done_seq, seq);
        }
        atomic_store_explicit(&p->done_waiter, 0u, memory_order_relaxed);
    }
#else
    if (!all_workers_done(p, target, memory_order_acquire)) {
        pthread_mutex_lock(&p->mu);
        atomic_store_explicit(&p->done_waiter, 1u, memory_order_seq_cst);
        while (!all_workers_done(p, target, memory_order_seq_cst)) {
            pthread_cond_wait(&p->cv_done, &p->mu);
        }
        atomic_store_explicit(&p->done_waiter, 0u, memory_order_relaxed);
        pthread_mutex_unlock(&p->mu);
    }
#endif
    atomic_thread_fence(memory_order_acquire);
    for (uint32_t i = 0; i < p->n_threads; i++) {
        if (p->rc[i] != AMPK_OK) return p->rc[i];
    }
    return AMPK_OK;
}

void ampk_pool_destroy(void *pool_mem) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || p->n_threads <= 1u) return;
#if defined(AMPK_USE_FUTEX)
    atomic_store_explicit(&p->stop, 1u, memory_order_seq_cst);
    atomic_fetch_add_explicit(&p->gen, 1u, memory_order_seq_cst);
    futex_wake(&p->gen, INT_MAX);
    for (uint32_t i = 0; i < p->created; i++) pthread_join(p->threads[i], NULL);
#else
    pthread_mutex_lock(&p->mu);
    atomic_store_explicit(&p->stop, 1u, memory_order_seq_cst);
    pthread_cond_broadcast(&p->cv_work);
    pthread_mutex_unlock(&p->mu);
    for (uint32_t i = 0; i < p->created; i++) pthread_join(p->threads[i], NULL);
    pthread_cond_destroy(&p->cv_done);
    pthread_cond_destroy(&p->cv_work);
    pthread_mutex_destroy(&p->mu);
#endif
}

uint32_t ampk_pool_max_stack_used(const void *pool_mem) {
    const ampk_pool *p = (const ampk_pool *)pool_mem;
    if (!p) return 0u;
    return atomic_load_explicit(&p->max_stack, memory_order_acquire);
}
#else
size_t ampk_pool_struct_bytes(uint32_t eff_threads) { (void)eff_threads; return 0u; }
int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used) {
    (void)mem; (void)eff_threads; (void)stack_bytes; (void)disable_pinning;
    if (out_stack_used) *out_stack_used = 0u;
    return AMPK_OK;
}
int ampk_pool_run(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx) {
    (void)pool;
    return fn(ctx, 0u, 0u, total_items);
}
void ampk_pool_destroy(void *pool) { (void)pool; }
void ampk_pool_record_sp(void *pool, uint32_t tid, uintptr_t leaf_addr) { (void)pool; (void)tid; (void)leaf_addr; }
uint32_t ampk_pool_max_stack_used(const void *pool) { (void)pool; return 0u; }
#endif
