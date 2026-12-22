/* AMPK fixed worker thread pool (Sections 7.3 step 8, 7.6): Region 0 static slab (zero heap alloc),
 * guided dynamic chunking, cache-line-isolated completion stamps, 250 us spinning + oversubscription
 * fallback, futex (Linux/Android) or Dekker condvar (Apple/POSIX), big-core pinning / QoS, fenv. */
#define _DARWIN_C_SOURCE 1
#define _GNU_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include "ampk_rt_internal.h"
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if !defined(__wasm__)
#if defined(AMPK_AUDIT_POSIX_SHIM)
#define AMPK_POSIX_POOL 1
#elif defined(__has_include)
#if __has_include(<pthread.h>)
#define AMPK_POSIX_POOL 1
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1
#define AMPK_POSIX_POOL 1
#endif
#endif
#if defined(AMPK_POSIX_POOL)
#if defined(AMPK_AUDIT_POSIX_SHIM)
typedef struct { uint64_t _o[8]; } pthread_mutex_t, pthread_cond_t, pthread_attr_t;
typedef uint64_t pthread_t;
int pthread_mutex_init(pthread_mutex_t *, const void *), pthread_mutex_destroy(pthread_mutex_t *), pthread_mutex_lock(pthread_mutex_t *), pthread_mutex_unlock(pthread_mutex_t *), pthread_cond_init(pthread_cond_t *, const void *), pthread_cond_destroy(pthread_cond_t *), pthread_cond_wait(pthread_cond_t *, pthread_mutex_t *), pthread_cond_signal(pthread_cond_t *), pthread_cond_broadcast(pthread_cond_t *), pthread_attr_init(pthread_attr_t *), pthread_attr_destroy(pthread_attr_t *), pthread_attr_setstacksize(pthread_attr_t *, size_t), pthread_create(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *), pthread_join(pthread_t, void **);
struct timespec { long tv_sec, tv_nsec; }; int clock_gettime(int, struct timespec *);
#if defined(__linux__)
#define AMPK_USE_FUTEX 1
enum { SYS_futex = 98, FUTEX_WAIT_PRIVATE = 128, FUTEX_WAKE_PRIVATE = 129, INT_MAX = 2147483647, O_RDONLY = 0, O_CLOEXEC = 02000000, EINTR = 4, CPU_SETSIZE = 1024, CLOCK_MONOTONIC = 1 };
typedef struct { uint64_t bits[16]; } cpu_set_t; typedef long ssize_t;
static inline void CPU_ZERO(cpu_set_t *s) { AMPK_MEMSET(s, 0, sizeof(*s)); }
extern int ampk_audit_errno(void); long syscall(long, ...); ssize_t read(int, void *, size_t); int open(const char *, int, ...), close(int), sched_getaffinity(int, size_t, cpu_set_t *), sched_setaffinity(int, size_t, const cpu_set_t *);
#elif defined(__APPLE__)
enum { QOS_CLASS_USER_INTERACTIVE = 0x21u, CLOCK_MONOTONIC = 6, _SC_NPROCESSORS_ONLN = 58 };
int pthread_set_qos_class_self_np(unsigned, int); long sysconf(int);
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
_Static_assert(sizeof(_Atomic uint32_t) == sizeof(uint32_t) && _Alignof(_Atomic uint32_t) == _Alignof(uint32_t), "futex requires _Atomic uint32_t layout");
#endif
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile_host_native.aln assumes little-endian");
#endif
#if defined(__GNUC__) || defined(__clang__)
#define POOL_NOINLINE static __attribute__((noinline))
#define POOL_AINLINE static inline __attribute__((always_inline))
#else
#define POOL_NOINLINE static
#define POOL_AINLINE static inline
#endif
enum { AMPK_POOL_MAX_WORKERS = 64u, AMPK_POOL_FAST_SPINS = 2048u, AMPK_POOL_OVERSUB_SPINS = 32u, AMPK_POOL_MAX_TIME_SPINS = 2097152u };
#define AMPK_POOL_SPIN_NS 250000ull
AMPK_INTERNAL int64_t ampk_pool_e7_spin_expired(int64_t spins, int64_t fast, int64_t bud, int64_t now, void *t0, int64_t tl);
static inline void ampk_cpu_pause(void) {
#if defined(__aarch64__) && defined(__has_builtin)
#if __has_builtin(__builtin_arm_yield)
    __builtin_arm_yield();
#endif
#elif defined(__x86_64__)
    __builtin_ia32_pause();
#endif
}
static inline uint64_t pool_now_ns(void) { struct timespec ts; return (!clock_gettime(CLOCK_MONOTONIC, &ts) && ts.tv_sec >= 0 && ts.tv_nsec >= 0) ? (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec : 0u; }
typedef struct ampk_pool ampk_pool;
typedef struct { ampk_pool *pool; uint32_t tid; } ampk_worker_arg;
typedef struct { _Alignas(64) _Atomic uint64_t done_gen; int rc; } ampk_worker_slot; /* cache-line isolated */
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
    _Alignas(64) _Atomic uint32_t done_seq;
    _Atomic uint32_t done_waiter;
#else
    _Alignas(64) _Atomic uint32_t done_waiter;
#endif
    _Atomic uint32_t ready_cnt;
    _Alignas(64) _Atomic uint32_t max_stack;
    uintptr_t worker_top[AMPK_POOL_MAX_WORKERS]; pthread_t threads[AMPK_POOL_MAX_WORKERS];
    ampk_worker_arg args[AMPK_POOL_MAX_WORKERS]; ampk_worker_slot slots[AMPK_POOL_MAX_WORKERS];
};
#define A_LD(p, o) atomic_load_explicit((p), memory_order_##o)
#define A_ST(p, v, o) atomic_store_explicit((p), (v), memory_order_##o)
#define A_ADD(p, v, o) atomic_fetch_add_explicit((p), (v), memory_order_##o)
#define A_SUB(p, v, o) atomic_fetch_sub_explicit((p), (v), memory_order_##o)
#if defined(AMPK_USE_FUTEX)
static void futex_op(_Atomic uint32_t *a, int op, uint32_t v) { (void)syscall(SYS_futex, (uint32_t *)a, op, v, NULL, NULL, 0); }
#define futex_wait(a, e) futex_op((a), FUTEX_WAIT_PRIVATE, (e))
#define futex_wake(a, n) futex_op((a), FUTEX_WAKE_PRIVATE, (uint32_t)(n))
#define POOL_LOCK(p) ((void)0)
#define POOL_UNLOCK(p) ((void)0)
#define pool_wait_work(p, g) futex_wait(&(p)->gen, (g))
#define pool_wake_work(p) futex_wake(&(p)->gen, INT_MAX)
#define pool_destroy_sync(p) ((void)0)
#if !defined(AMPK_AUDIT_POSIX_SHIM)
#define POOL_ERRNO() (errno)
#else
#define POOL_ERRNO() (ampk_audit_errno())
#endif
POOL_AINLINE int64_t collect_aff_cpus(uint32_t *out, int64_t ob, int64_t maxc) {
    cpu_set_t a; CPU_ZERO(&a);
    return sched_getaffinity(0, sizeof(a), &a) ? 0 : ampk_pool_e3_collect_cpus(&a, (int64_t)sizeof(a), out, ob, CPU_SETSIZE < 1024 ? CPU_SETSIZE : 1024, maxc);
}
static uint32_t detect_avail_cpus(void) { int64_t n = collect_aff_cpus(NULL, 0, 0); return n > 0 ? (uint32_t)n : 1u; }
static int detect_big_cores(uint32_t need_cores, cpu_set_t *out_mask) {
    static const char *const k_m[3] = {"/cpufreq/cpuinfo_max_freq", "/cpufreq/scaling_max_freq", "/cpu_capacity"};
    static const uint8_t k_ml[3] = {sizeof("/cpufreq/cpuinfo_max_freq") - 1u, sizeof("/cpufreq/scaling_max_freq") - 1u, sizeof("/cpu_capacity") - 1u};
    uint32_t cpus[256]; uint64_t freqs[256]; int64_t na = collect_aff_cpus(cpus, (int64_t)sizeof(cpus), 256); if (na <= (int64_t)need_cores) return 0;
    int found = 0;
    for (int m = 0; m < 3 && !found; m++) {
        uint64_t fmax = 0u, fmin = UINT64_MAX; found = 1;
        for (uint32_t i = 0u; i < (uint32_t)na; i++) {
            char path[80], buf[32]; (void)ampk_pool_e3_fmt_sysfs(path, 80, k_m[m], (int64_t)k_ml[m], (int64_t)cpus[i]);
            int fd = open(path, O_RDONLY | O_CLOEXEC); ssize_t n = -1;
            if (fd >= 0) { do { n = read(fd, buf, sizeof(buf) - 1u); } while (n < 0 && POOL_ERRNO() == EINTR); close(fd); }
            uint64_t f = 0u; if (n <= 0 || !ampk_open_parse_u64(buf, (int64_t)n, 0, 0, &f, 8) || !f) { found = 0; break; }
            freqs[i] = f; if (f > fmax) fmax = f; if (f < fmin) fmin = f;
        } if (found) found = (fmax > fmin);
    }
    if (!found) return 0;
    AMPK_MEMSET(out_mask, 0, sizeof(*out_mask)); AMPK_MEMCPY(out_mask, &need_cores, sizeof(need_cores));
    return (int)ampk_pool_e3_select_big_tiers(cpus, na * 4, freqs, na * 8, out_mask, (int64_t)sizeof(*out_mask));
}
static inline void pool_sig_done(ampk_pool *p, int r) { _Atomic uint32_t *a = r ? &p->ready_cnt : &p->done_seq; A_ADD(a, 1u, seq_cst); futex_wake(a, 1); }
#else
#define POOL_LOCK(p) pthread_mutex_lock(&(p)->mu)
#define POOL_UNLOCK(p) pthread_mutex_unlock(&(p)->mu)
#define pool_wait_work(p, g) pthread_cond_wait(&(p)->cv_work, &(p)->mu)
#define pool_wake_work(p) pthread_cond_broadcast(&(p)->cv_work)
static uint32_t detect_avail_cpus(void) { long n = sysconf(_SC_NPROCESSORS_ONLN); return n > 0 ? (uint32_t)n : 1u; }
static void pool_destroy_sync(ampk_pool *p) { pthread_cond_destroy(&p->cv_done); pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu); }
static inline void pool_sig_done(ampk_pool *p, int r) { POOL_LOCK(p); if (r) A_ADD(&p->ready_cnt, 1u, release); pthread_cond_signal(&p->cv_done); POOL_UNLOCK(p); }
#endif
POOL_NOINLINE void touch_worker_stack(void) { volatile uint8_t b[AMPK_STACK_TOUCH_BYTES]; for (size_t i = 0; i < sizeof(b); i += 4096u) b[i] = 0u; b[sizeof(b) - 1u] = 0u; }
void ampk_pool_record_sp(void *pm, uint32_t tid, uintptr_t leaf) {
    ampk_pool *p = (ampk_pool *)pm; if (!p || !tid || tid >= p->n_threads || !p->worker_top[tid]) return;
    uintptr_t top = p->worker_top[tid], d = top >= leaf ? top - leaf : leaf - top;
    uint32_t u = d > UINT32_MAX ? UINT32_MAX : (uint32_t)d, prev = A_LD(&p->max_stack, relaxed);
    while (u > prev && !atomic_compare_exchange_weak_explicit(&p->max_stack, &prev, u, memory_order_relaxed, memory_order_relaxed)) {}
}
static inline int pool_call_task(ampk_pool *p, uint32_t t, uint32_t b, uint32_t e) { int rc = p->fn(p->ctx, t, b, e); if (rc != AMPK_OK) A_ST(&p->err_flag, 1u, relaxed); return rc; }
static int pool_exec_chunks(ampk_pool *p, uint32_t tid) {
    uint32_t total = p->total_items, chunk = p->dyn_chunk;
    if (!chunk) { uint32_t nt = p->n_threads, q = total / nt, r = total % nt, b = tid * q + (tid < r ? tid : r), e = b + q + (tid < r); return b < e ? pool_call_task(p, tid, b, e) : AMPK_OK; }
    if (p->static_n) { int rc = pool_call_task(p, tid, tid * p->static_n, (tid + 1u) * p->static_n); if (rc != AMPK_OK) return rc; }
    while (!A_LD(&p->err_flag, relaxed) && A_LD(&p->next_item, relaxed) < (uint64_t)total) {
        uint64_t b64 = A_ADD(&p->next_item, (uint64_t)chunk, relaxed); if (b64 >= (uint64_t)total) break;
        uint32_t b = (uint32_t)b64, e = (total - b < chunk) ? total : (b + chunk); int rc = pool_call_task(p, tid, b, e); if (rc != AMPK_OK) return rc;
    } return AMPK_OK;
}
static int worker_fenv_trampoline(void *arg) { ampk_worker_arg *c = (ampk_worker_arg *)arg; return pool_exec_chunks(c->pool, c->tid); }
/* Split slow clock-poll path from tiny always-inline fast-spin check (0 stack frame / 0 spills at -Oz). */
POOL_NOINLINE int pool_spin_expired_slow(const ampk_pool *p, uint32_t spins, uint64_t *t0) {
    for (uint64_t now = 0u;;) {
        int64_t r = ampk_pool_e7_spin_expired((int64_t)spins, (int64_t)p->fast_spins, (int64_t)p->spin_budget_ns, (int64_t)now, t0, 8);
        if (r != 2) return (int)r;
        if (!(now = pool_now_ns())) return 1;
    }
}
POOL_AINLINE int pool_spin_expired(const ampk_pool *p, uint32_t spins, uint64_t *t0) { return (spins < p->fast_spins) ? 0 : pool_spin_expired_slow(p, spins, t0); }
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
static ampk_gen_val_t worker_wait_gen(ampk_pool *p, ampk_gen_val_t seen) {
    ampk_gen_val_t g = A_LD(&p->gen, relaxed); uint32_t spins = 0u; uint64_t t0 = 0u;
    while (g == seen && !pool_spin_expired(p, spins, &t0)) { ampk_cpu_pause(); spins++; g = A_LD(&p->gen, relaxed); }
    if (g == seen && !A_LD(&p->stop, acquire)) {
        POOL_LOCK(p); A_ADD(&p->work_waiters, 1u, seq_cst);
        while ((g = A_LD(&p->gen, seq_cst)) == seen && !A_LD(&p->stop, seq_cst)) pool_wait_work(p, seen);
        A_SUB(&p->work_waiters, 1u, release); POOL_UNLOCK(p);
    } return g;
}
static void *worker_main(void *arg) {
    volatile uint8_t anchor = 0u; ampk_worker_arg *wa = (ampk_worker_arg *)arg; ampk_pool *p = wa->pool; uint32_t tid = wa->tid; ampk_gen_val_t seen = 0u;
    p->worker_top[tid] = (uintptr_t)&anchor; apply_worker_placement(p); touch_worker_stack(); pool_sig_done(p, 1);
    for (;;) {
        ampk_gen_val_t g = worker_wait_gen(p, seen); atomic_thread_fence(memory_order_acquire); if (A_LD(&p->stop, acquire)) break;
        seen = g; int rc = AMPK_OK;
        if (p->total_items > p->n_threads || tid < p->total_items) { ampk_worker_arg fc = {p, tid}; rc = ampk_fenv_call(worker_fenv_trampoline, &fc); }
        p->slots[tid].rc = rc; A_ST(&p->slots[tid].done_gen, (uint64_t)g, seq_cst); if (A_LD(&p->done_waiter, seq_cst)) pool_sig_done(p, 0);
    } return NULL;
}
size_t ampk_pool_struct_bytes(uint32_t t) { return (t > 1u) ? (size_t)((sizeof(ampk_pool) + 63ull) & ~63ull) : 0u; }
_Static_assert(AMPK_POOL_MAX_WORKERS == 64u && _Alignof(ampk_pool) == 64u && AMPK_MIN_WORKER_STACK == 65536u && AMPK_POOL_OVERSUB_SPINS == 32u && AMPK_POOL_FAST_SPINS == 2048u && AMPK_POOL_SPIN_NS == 250000ull && AMPK_POOL_MAX_TIME_SPINS == 2097152u && sizeof(uint64_t) == 8u, "host_native pool pin");
int ampk_pool_init(void *mem, uint32_t eff_t, size_t stack_b, int dis_pin, uint32_t *out_used) {
    if (eff_t <= 1u) { if (out_used) *out_used = 0u; return AMPK_OK; }
    uint64_t cfg[2] = {0u, 0u}; if (!ampk_pool_e4_init_cfg((int64_t)(uintptr_t)mem, (int64_t)eff_t, (int64_t)stack_b, (int64_t)detect_avail_cpus(), cfg, 16)) return AMPK_ERR_ARG;
    ampk_pool *p = (ampk_pool *)mem; AMPK_MEMSET(p, 0, sizeof(*p)); p->n_threads = eff_t; p->disable_pinning = dis_pin; p->fast_spins = (uint32_t)cfg[0]; p->spin_budget_ns = cfg[1]; uint32_t w = eff_t - 1u;
#if defined(AMPK_USE_FUTEX)
    if (!dis_pin) p->has_big_mask = detect_big_cores(eff_t, &p->big_mask);
#else
    if (pthread_mutex_init(&p->mu, NULL)) return AMPK_ERR_MEMORY;
    if (pthread_cond_init(&p->cv_work, NULL)) { pthread_mutex_destroy(&p->mu); return AMPK_ERR_MEMORY; }
    if (pthread_cond_init(&p->cv_done, NULL)) { pthread_cond_destroy(&p->cv_work); pthread_mutex_destroy(&p->mu); return AMPK_ERR_MEMORY; }
#endif
    pthread_attr_t attr; int aok = !pthread_attr_init(&attr);
    if (!aok || pthread_attr_setstacksize(&attr, stack_b)) { if (aok) pthread_attr_destroy(&attr); pool_destroy_sync(p); return AMPK_ERR_MEMORY; }
    for (uint32_t i = 0; i < w; i++) {
        p->args[i] = (ampk_worker_arg){p, i + 1u};
        if (pthread_create(&p->threads[i], &attr, worker_main, &p->args[i])) { pthread_attr_destroy(&attr); p->created = i; ampk_pool_destroy(p); return AMPK_ERR_MEMORY; }
        p->created = i + 1u;
    } pthread_attr_destroy(&attr);
#if defined(AMPK_USE_FUTEX)
    for (uint32_t rc; (rc = A_LD(&p->ready_cnt, seq_cst)) < w;) futex_wait(&p->ready_cnt, rc);
#else
    POOL_LOCK(p); while (A_LD(&p->ready_cnt, acquire) < w) pthread_cond_wait(&p->cv_done, &p->mu); POOL_UNLOCK(p);
#endif
    if (out_used) *out_used = A_LD(&p->max_stack, acquire);
    return AMPK_OK;
}
static inline uint32_t advance_done_tid(const ampk_pool *p, uint32_t t, uint64_t g, memory_order o) { while (t < p->n_threads && atomic_load_explicit(&p->slots[t].done_gen, o) == g) t++; return t; }
static int pool_run_impl(void *pm, uint32_t tot, ampk_par_task_fn fn, void *ctx, int dyn) {
    if (!fn) return AMPK_ERR_ARG;
    ampk_pool *p = (ampk_pool *)pm; if (!p || p->n_threads <= 1u || tot <= 1u) return fn(ctx, 0u, 0u, tot);
    p->fn = fn; p->ctx = ctx; p->total_items = tot; p->static_n = p->dyn_chunk = 0u;
    if (dyn && tot > p->n_threads) {
        uint32_t nt = p->n_threads, sn = (tot >> 1) / nt, send = sn * nt, den = 3u * nt, dc = (uint32_t)(((uint64_t)(tot - send) + den - 1u) / den);
        p->static_n = sn; p->dyn_chunk = dc ? dc : 1u; A_ST(&p->next_item, (uint64_t)send, relaxed);
    }
    A_ST(&p->err_flag, 0u, relaxed); ampk_gen_val_t ng = A_LD(&p->gen, relaxed) + 1u; if (!ng) ng = 1u; A_ST(&p->gen, ng, seq_cst);
    if (A_LD(&p->work_waiters, seq_cst)) { POOL_LOCK(p); pool_wake_work(p); POOL_UNLOCK(p); }
    uint64_t tgt = (uint64_t)ng, t0 = 0u; p->slots[0].rc = pool_exec_chunks(p, 0u); uint32_t dt = 1u, sp = 0u;
    while ((dt = advance_done_tid(p, dt, tgt, memory_order_relaxed)) < p->n_threads && !pool_spin_expired(p, sp, &t0)) { ampk_cpu_pause(); sp++; }
    if ((dt = advance_done_tid(p, dt, tgt, memory_order_acquire)) < p->n_threads) {
        POOL_LOCK(p); A_ST(&p->done_waiter, 1u, seq_cst);
#if defined(AMPK_USE_FUTEX)
        for (uint32_t sq; (sq = A_LD(&p->done_seq, seq_cst)), (dt = advance_done_tid(p, dt, tgt, memory_order_seq_cst)) < p->n_threads;) futex_wait(&p->done_seq, sq);
#else
        while ((dt = advance_done_tid(p, dt, tgt, memory_order_seq_cst)) < p->n_threads) pthread_cond_wait(&p->cv_done, &p->mu);
#endif
        A_ST(&p->done_waiter, 0u, release); POOL_UNLOCK(p);
    }
    atomic_thread_fence(memory_order_acquire);
    for (uint32_t i = 0u; i < p->n_threads; i++) if (p->slots[i].rc != AMPK_OK) return p->slots[i].rc;
    return AMPK_OK;
}
int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn fn, void *c) { return pool_run_impl(p, n, fn, c, 0); } int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn fn, void *c) { return pool_run_impl(p, n, fn, c, 1); }
void ampk_pool_destroy(void *pm) {
    ampk_pool *p = (ampk_pool *)pm; if (!p || p->n_threads <= 1u) return;
    POOL_LOCK(p); A_ST(&p->stop, 1u, seq_cst); A_ADD(&p->gen, 1u, seq_cst); pool_wake_work(p); POOL_UNLOCK(p);
    for (uint32_t i = 0; i < p->created; i++) pthread_join(p->threads[i], NULL);
    pool_destroy_sync(p); p->created = p->n_threads = 0u;
} uint32_t ampk_pool_max_stack_used(const void *p) { return p ? A_LD(&((const ampk_pool *)p)->max_stack, acquire) : 0u; }
#undef A_LD
#undef A_ST
#undef A_ADD
#undef A_SUB
#else
size_t ampk_pool_struct_bytes(uint32_t t) { (void)t; return 0u; } int ampk_pool_init(void *m, uint32_t t, size_t s, int d, uint32_t *u) { (void)m; (void)t; (void)s; (void)d; if (u) *u = 0u; return AMPK_OK; }
int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn f, void *c) { (void)p; return f ? f(c, 0u, 0u, n) : AMPK_ERR_ARG; } int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn f, void *c) { return ampk_pool_run(p, n, f, c); }
void ampk_pool_destroy(void *p) { (void)p; } void ampk_pool_record_sp(void *p, uint32_t t, uintptr_t a) { (void)p; (void)t; (void)a; } uint32_t ampk_pool_max_stack_used(const void *p) { (void)p; return 0u; }
#endif
#if defined(__clang__) && !defined(__wasm__)
#pragma clang attribute pop
#endif
