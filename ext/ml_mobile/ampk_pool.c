/* OS and C callback ABI for the Typed Alien-S worker pool and native open. */
#define _GNU_SOURCE 1
#include "ampk_rt_internal.h"
#if !defined(__wasm__) && (defined(AMPK_AUDIT_POSIX_SHIM) || __has_include(<pthread.h>))
#if defined(AMPK_AUDIT_POSIX_SHIM)
typedef uint64_t pthread_t;
typedef struct { uint64_t opaque[8]; } pthread_attr_t, pthread_mutex_t, pthread_cond_t;
extern int ampk_audit_errno(void);
#define errno ampk_audit_errno()
int pthread_attr_init(pthread_attr_t *), pthread_attr_destroy(pthread_attr_t *), pthread_attr_setstacksize(pthread_attr_t *, size_t),
    pthread_create(pthread_t *, const pthread_attr_t *, void *(*)(void *), void *), pthread_join(pthread_t, void **);
struct timespec { long tv_sec, tv_nsec; };
int clock_gettime(int, struct timespec *);
#if defined(__linux__)
typedef struct { uint64_t bits[16]; } cpu_set_t;
enum { SYS_futex = 98, FUTEX_WAIT_PRIVATE = 128, FUTEX_WAKE_PRIVATE = 129, O_CLOEXEC = 02000000, CLOCK_MONOTONIC = 1, EINTR = 4 };
int open(const char *, int, ...), close(int), sched_getaffinity(int, size_t, cpu_set_t *), sched_setaffinity(int, size_t, const cpu_set_t *);
long syscall(long, ...), read(int, void *, size_t);
#else
enum { QOS_CLASS_USER_INTERACTIVE = 0x21, CLOCK_MONOTONIC = 6, _SC_NPROCESSORS_ONLN = 58 };
int pthread_mutex_init(pthread_mutex_t *, const void *), pthread_mutex_destroy(pthread_mutex_t *), pthread_mutex_lock(pthread_mutex_t *), pthread_mutex_unlock(pthread_mutex_t *),
    pthread_cond_init(pthread_cond_t *, const void *), pthread_cond_destroy(pthread_cond_t *), pthread_cond_wait(pthread_cond_t *, pthread_mutex_t *),
    pthread_cond_signal(pthread_cond_t *), pthread_cond_broadcast(pthread_cond_t *), pthread_set_qos_class_self_np(unsigned, int);
long sysconf(int);
#endif
#else
#include <errno.h>
#include <pthread.h>
#include <time.h>
#include <unistd.h>
#if defined(__linux__)
#include <fcntl.h>
#include <linux/futex.h>
#include <sched.h>
#include <sys/syscall.h>
#elif defined(__APPLE__)
#include <pthread/qos.h>
#endif
#endif

/* ampk_pool_s.als borrows these records. AMPK_POOL_FORCE_POSIX_CONDVAR gives a Linux test the waits of xa-mlm-pool-posix. */
typedef struct pool_os pool_os;
typedef struct { pool_os *pool; int64_t tid; } worker_arg;
typedef struct { uint32_t threads, created; uint32_t flags, fast; uint64_t spin_ns; uint32_t max_stack, pinned; } pool_config;
typedef struct { uint32_t generation, reserved; uint64_t fn, ctx, plan; uint32_t total, chunk; } pool_job;
typedef struct { _Alignas(64) uint64_t generation; uint64_t result, anchor, reserved; ampk_fenv_saved fenv; } pool_slot;
typedef union {
    pool_slot slots[64];
    struct { uint8_t mask[128]; uint32_t cpus[256]; uint64_t freqs[256]; char path[80], text[32]; } affinity;
} pool_slots;
typedef union {
    uint8_t bytes[5568];
    struct {
        _Alignas(64) pool_config config;
        _Alignas(64) pool_job job;
        _Alignas(64) uint64_t claim;
        _Alignas(64) uint32_t work_waiters;
        _Alignas(64) uint32_t done_seq;
        uint32_t done_waiter;
        pool_slots work;
        worker_arg args[63];
        _Alignas(64) uint8_t mask[128];
    } layout;
} pool_state;
struct pool_os {
    pool_state state;
    pthread_t threads[63];
#if !defined(__linux__) || defined(AMPK_POOL_FORCE_POSIX_CONDVAR)
    pthread_mutex_t mutex;
    pthread_cond_t work, done;
#endif
};
_Static_assert(sizeof(worker_arg) == 16 && offsetof(worker_arg, pool) == 0 && offsetof(worker_arg, tid) == 8, "pool argument ABI");
_Static_assert(sizeof(uintptr_t) == 8 && sizeof(ampk_par_task_fn) == 8 && sizeof(int) == 4, "pool callback ABI");
_Static_assert(sizeof(pool_config) == 32 && offsetof(pool_config, threads) == 0 && offsetof(pool_config, created) == 4 &&
    offsetof(pool_config, flags) == 8 && offsetof(pool_config, fast) == 12 && offsetof(pool_config, spin_ns) == 16 &&
    offsetof(pool_config, max_stack) == 24 && offsetof(pool_config, pinned) == 28, "pool configuration ABI");
_Static_assert(sizeof(pool_job) == 40 && offsetof(pool_job, generation) == 0 && offsetof(pool_job, fn) == 8 &&
    offsetof(pool_job, ctx) == 16 && offsetof(pool_job, plan) == 24 && offsetof(pool_job, total) == 32 &&
    offsetof(pool_job, chunk) == 36, "pool job ABI");
_Static_assert(sizeof(pool_slot) == 64 && offsetof(pool_slot, generation) == 0 && offsetof(pool_slot, result) == 8 &&
    offsetof(pool_slot, anchor) == 16 && offsetof(pool_slot, fenv) == 32 && sizeof(ampk_fenv_saved) == 16, "worker slot ABI");
_Static_assert(sizeof(pool_state) == 5568 && sizeof(((pool_state *)0)->layout) == 5568 && _Alignof(pool_state) == 64 &&
    offsetof(pool_os, state) == 0 && offsetof(pool_os, threads) == 5568, "pool slab ABI");
_Static_assert(offsetof(pool_state, layout.config) == 0 && offsetof(pool_state, layout.job) == 64 &&
    offsetof(pool_state, layout.claim) == 128 && offsetof(pool_state, layout.work_waiters) == 192 &&
    offsetof(pool_state, layout.done_seq) == 256 && offsetof(pool_state, layout.done_waiter) == 260 &&
    offsetof(pool_state, layout.work) == 320 && offsetof(pool_state, layout.args) == 4416 &&
    offsetof(pool_state, layout.mask) == 5440, "pool cache lines");
_Static_assert(offsetof(pool_state, layout.work.affinity.cpus) == 448 && offsetof(pool_state, layout.work.affinity.freqs) == 1472 &&
    offsetof(pool_state, layout.work.affinity.path) == 3520 && offsetof(pool_state, layout.work.affinity.text) == 3600, "affinity scratch ABI");
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_MEMORY == 3 && AMPK_MIN_WORKER_STACK == 65536, "pool status and stack ABI");
_Static_assert(AMPK_STACK_TOUCH_BYTES == 16384, "touch_stack in ampk_pool_s.als clears this many bytes");
#if defined(__linux__)
_Static_assert(sizeof(cpu_set_t) == 128, "affinity mask ABI");
#endif

int64_t ampk_pool_init_s(void *, int64_t, int64_t, int64_t, int64_t, uint32_t *, void *, uintptr_t);
int64_t ampk_pool_run_s(void *, int64_t, int64_t, ampk_par_task_fn, void *, int64_t, uintptr_t);
int64_t ampk_pool_destroy_s(void *, int64_t, uintptr_t), ampk_pool_worker_s(void *, int64_t, int64_t, uintptr_t, ampk_fenv_saved *);
static void *worker(void *arg) {
    worker_arg *w = arg; ampk_fenv_saved env;
    ampk_pool_worker_s(w->pool, sizeof(w->pool->state), w->tid, (uintptr_t)w->pool, &env);
    return NULL;
}

/* ABI witnesses for the six i64 arguments and i64 return declared by extern-leaf. */
#if defined(__APPLE__)
#define POOL_ASM_PREFIX "_"
#else
#define POOL_ASM_PREFIX ""
#endif
__attribute__((visibility("hidden"))) const char ampk_pool_host_abi
    __asm__(POOL_ASM_PREFIX "xa_leafsig_ampk_pool_host_975a923d94cd522e") = 0;
__attribute__((visibility("hidden"))) const char ampk_open_run_abi
    __asm__(POOL_ASM_PREFIX "xa_leafsig_ampk_open_run_975a923d94cd522e") = 0;

/* Alien-S cannot call through a pointer. ampk_open_step names each call in its record s: a callee, then its ten words from
 * s[2]. Every argument is one word of the platform ABI, whatever its type in the prototype of the callee. A variadic callee
 * (open and fcntl) on x86-64 also reads in %al how many vector registers hold arguments. This call has none and leaves %al
 * undefined, so at worst the callee saves registers that it never reads. */
typedef int64_t call_fn(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
AMPK_INTERNAL int64_t ampk_open_step(int64_t *, int64_t, int64_t, int64_t);
AMPK_INTERNAL __attribute__((no_sanitize("undefined"))) int64_t ampk_open_run(int64_t a, int64_t b, int64_t c, int64_t d, int64_t kind, int64_t first) {
    int64_t s[2948] = {kind, first, a, b, c, d}, rc = 0;
    while (ampk_open_step(s, sizeof(s), rc, errno))
        rc = ((call_fn *)(uintptr_t)s[0])(s[2], s[3], s[4], s[5], s[6], s[7], s[8], s[9], s[10], s[11]);
    return s[0];
}
#if defined(__APPLE__) || defined(AMPK_METAL_CALLS)
/* The same loop for ampk_metal_host_s.als. Only Metal apps link that module, so it passes the address of its step function. ampk_mtl_qual_next takes
 * all 15 words. */
__attribute__((visibility("hidden"))) const char ampk_metal_calls_abi
    __asm__(POOL_ASM_PREFIX "xa_leafsig_ampk_metal_calls_9fd382f40bb27037") = 0;
typedef int64_t metal_fn(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
AMPK_INTERNAL int64_t ampk_metal_calls(int64_t *, int64_t, int64_t (*)(int64_t *, int64_t, int64_t));
AMPK_INTERNAL __attribute__((no_sanitize("undefined"))) int64_t ampk_metal_calls(int64_t *s, int64_t n, int64_t (*step)(int64_t *, int64_t, int64_t)) {
    for (int64_t rc = 0; step(s, n, rc);)
        rc = ((metal_fn *)(uintptr_t)s[0])(s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8], s[9], s[10], s[11], s[12], s[13], s[14], s[15]);
    return s[0];
}
#endif

AMPK_INTERNAL int64_t ampk_pool_host(int64_t base, int64_t op, int64_t a, int64_t b, int64_t c, int64_t d) {
    if (op == 6) return ((ampk_par_task_fn)(uintptr_t)a)((void *)(uintptr_t)b, c, (uint32_t)d, (uint64_t)d >> 32);
    pool_os *p = (void *)(uintptr_t)base;
    switch (op) {
    case 1: return pthread_attr_init((void *)(uintptr_t)a);
    case 2: return pthread_attr_setstacksize((void *)(uintptr_t)a, (size_t)b);
    case 3: return pthread_attr_destroy((void *)(uintptr_t)a);
    case 4: return pthread_create(&p->threads[a], (void *)(uintptr_t)b, worker, (void *)(uintptr_t)c);
    case 5: return pthread_join(p->threads[a], NULL);
    case 7: ampk_fenv_enter((void *)(uintptr_t)a); return 0;
    case 8: ampk_fenv_leave((void *)(uintptr_t)a); return 0;
    case 9: { struct timespec ts; return clock_gettime(CLOCK_MONOTONIC, &ts) ? 0 : (uint64_t)ts.tv_sec * 1000000000u + ts.tv_nsec; }
#if defined(__linux__) && !defined(AMPK_POOL_FORCE_POSIX_CONDVAR)
    case 16: case 17: return syscall(SYS_futex, p->state.bytes + a, op == 16 ? FUTEX_WAIT_PRIVATE : FUTEX_WAKE_PRIVATE, (uint32_t)b, NULL, NULL, 0);
    case 18: return sched_getaffinity(0, (size_t)b, (void *)(uintptr_t)a);
    case 19: return sched_setaffinity(0, (size_t)b, (void *)(uintptr_t)a);
    case 20: {
        char *text = (void *)(uintptr_t)b;
        int fd = open((const char *)(uintptr_t)a, O_CLOEXEC);
        if (fd < 0) return 0;
        long n;
        do { n = read(fd, text, sizeof(p->state.layout.work.affinity.text) - 1); } while (n < 0 && errno == EINTR);
        close(fd);
        uint64_t *value = (void *)(uintptr_t)c;
        return n > 0 && ampk_open_parse_u64(text, n, 0, 0, value, sizeof *value) && *value != 0;
    }
#else
    case 10: return pthread_mutex_init(&p->mutex, NULL);
    case 11: return pthread_mutex_destroy(&p->mutex);
    case 12: return pthread_cond_init(a ? &p->done : &p->work, NULL);
    case 13: return pthread_cond_destroy(a ? &p->done : &p->work);
    case 14: return pthread_mutex_lock(&p->mutex);
    case 15: return pthread_mutex_unlock(&p->mutex);
    case 16: return pthread_cond_wait(a == offsetof(pool_state, layout.job) ? &p->work : &p->done, &p->mutex);
    case 17: {
        if (a == offsetof(pool_state, layout.job)) return pthread_cond_broadcast(&p->work);
        /* Pair with the coordinator's predicate check before pthread_cond_wait. */
        pthread_mutex_lock(&p->mutex);
        int rc = pthread_cond_signal(&p->done);
        pthread_mutex_unlock(&p->mutex);
        return rc;
    }
    case 18: return sysconf(_SC_NPROCESSORS_ONLN);
#if defined(__APPLE__)
    case 19: return pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
#endif
#endif
#if defined(__aarch64__)
    case 21: __asm__ __volatile__("yield"); return 0;
#endif
    case 22: return ampk_pool_e3_collect_cpus((void *)(uintptr_t)a, 128, (void *)(uintptr_t)b, c, 1024, d);
    case 23: {
        static const char suffix[][sizeof("/cpufreq/cpuinfo_max_freq")] = {
            "/cpufreq/cpuinfo_max_freq", "/cpufreq/scaling_max_freq", "/cpu_capacity"
        };
        return ampk_pool_e3_fmt_sysfs((void *)(uintptr_t)a, sizeof(p->state.layout.work.affinity.path),
            suffix[b], b == 2 ? sizeof("/cpu_capacity") - 1 : sizeof(suffix[b]) - 1, d);
    }
    case 25: return ampk_pool_e3_select_big_tiers((void *)(uintptr_t)(base + offsetof(pool_state, layout.work.affinity.cpus)), a * 4, (void *)(uintptr_t)(base + offsetof(pool_state, layout.work.affinity.freqs)), a * 8, (void *)(uintptr_t)(base + offsetof(pool_state, layout.mask)), 128, b);
    default: return 0;
    }
}
size_t ampk_pool_struct_bytes(uint32_t n) { return n > 1 ? sizeof(pool_os) : 0; }
int ampk_pool_init(void *p, uint32_t n, size_t stack, int unpinned, uint32_t *used) {
    pthread_attr_t attr;
    return (int)ampk_pool_init_s(p, p ? sizeof(pool_state) : 0, n, stack, !!unpinned, used, &attr, (uintptr_t)p);
}
int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn f, void *ctx) { return (int)ampk_pool_run_s(p, p ? sizeof(pool_state) : 0, n, f, ctx, 0, (uintptr_t)p); }
int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn f, void *ctx) { return (int)ampk_pool_run_s(p, p ? sizeof(pool_state) : 0, n, f, ctx, 1, (uintptr_t)p); }
void ampk_pool_destroy(void *p) { if (p) ampk_pool_destroy_s(p, sizeof(pool_state), (uintptr_t)p); }
void ampk_pool_record_sp(void *p, uint32_t t, uintptr_t a) {
    extern int64_t ampk_pool_record_s(void *, int64_t, int64_t, int64_t);
    if (p) ampk_pool_record_s(p, sizeof(pool_state), t, a);
}
uint32_t ampk_pool_max_stack_used(const void *p) {
    extern int64_t ampk_pool_stack_s(const void *, int64_t);
    return p ? (uint32_t)ampk_pool_stack_s(p, sizeof(pool_state)) : 0;
}
#else
size_t ampk_pool_struct_bytes(uint32_t n) { (void)n; return 0; }
int ampk_pool_init(void *p, uint32_t n, size_t s, int d, uint32_t *u) { (void)p; (void)n; (void)s; (void)d; if (u) *u = 0; return AMPK_OK; }
int ampk_pool_run(void *p, uint32_t n, ampk_par_task_fn f, void *c) { (void)p; return f ? f(c, 0, 0, n) : AMPK_ERR_ARG; }
int ampk_pool_run_dyn(void *p, uint32_t n, ampk_par_task_fn f, void *c) { return ampk_pool_run(p, n, f, c); }
void ampk_pool_destroy(void *p) { (void)p; }
void ampk_pool_record_sp(void *p, uint32_t t, uintptr_t a) { (void)p; (void)t; (void)a; }
uint32_t ampk_pool_max_stack_used(const void *p) { (void)p; return 0; }
#endif
