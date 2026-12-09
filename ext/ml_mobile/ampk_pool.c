/* AMPK fixed worker thread pool (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.3 step 8 and 7.6).
 * Lives inside Region 0 of the static slab: zero heap allocation after open, static work-range
 * dispatch, bounded spin then condvar park, ampk_fenv_call on every worker task, and measured
 * stack touch at startup. */
#define _POSIX_C_SOURCE 200809L

#include "ampk_rt_internal.h"

#if defined(__has_include)
#if __has_include(<pthread.h>) && !defined(__wasm__)
#define AMPK_POSIX_POOL 1
#endif
#elif defined(__STDC_HOSTED__) && __STDC_HOSTED__ == 1 && !defined(__wasm__)
#define AMPK_POSIX_POOL 1
#endif

#if defined(AMPK_POSIX_POOL)
#include <pthread.h>
#include <stdatomic.h>

#define AMPK_POOL_MAX_WORKERS 64u
#define AMPK_POOL_SPIN_ITERS 200u

typedef struct ampk_pool ampk_pool;

typedef struct {
    ampk_pool *pool;
    uint32_t tid;
} ampk_worker_arg;

struct ampk_pool {
    uint32_t n_threads;
    uint32_t created;
    pthread_mutex_t mu;
    pthread_cond_t cv_work;
    pthread_cond_t cv_done;
    _Atomic uint64_t gen;
    _Atomic uint32_t done_cnt;
    _Atomic uint32_t ready_cnt;
    _Atomic uint32_t stop;
    _Atomic uint32_t max_stack;
    ampk_par_task_fn fn;
    void *ctx;
    uint32_t total_items;
    int rc[AMPK_POOL_MAX_WORKERS];
    pthread_t threads[AMPK_POOL_MAX_WORKERS];
    ampk_worker_arg args[AMPK_POOL_MAX_WORKERS];
};

/* Touch `AMPK_STACK_TOUCH_BYTES` of the worker stack so startup pages are charged before open returns
 * and return the measured byte delta from the caller's anchor address. */
#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
static uint32_t touch_worker_stack(uintptr_t top_addr) {
    volatile uint8_t probe[AMPK_STACK_TOUCH_BYTES];
    for (size_t i = 0; i < sizeof(probe); i += 4096u) probe[i] = 0u;
    probe[sizeof(probe) - 1u] = 0u;
    uintptr_t bot_addr = (uintptr_t)&probe[0];
    uintptr_t end_addr = (uintptr_t)&probe[sizeof(probe) - 1u];
    uintptr_t d1 = (top_addr >= bot_addr) ? (top_addr - bot_addr) : (bot_addr - top_addr);
    uintptr_t d2 = (top_addr >= end_addr) ? (top_addr - end_addr) : (end_addr - top_addr);
    uintptr_t diff = d1 > d2 ? d1 : d2;
    return (diff > UINT32_MAX) ? UINT32_MAX : (uint32_t)diff;
}

typedef struct {
    ampk_par_task_fn fn;
    void *ctx;
    uint32_t tid;
    uint32_t begin;
    uint32_t end;
} worker_fenv_ctx;

static int worker_fenv_trampoline(void *p) {
    worker_fenv_ctx *c = (worker_fenv_ctx *)p;
    return c->fn(c->ctx, c->tid, c->begin, c->end);
}

static void record_stack_depth(ampk_pool *pool, uint32_t used) {
    uint32_t prev = atomic_load_explicit(&pool->max_stack, memory_order_relaxed);
    while (used > prev &&
           !atomic_compare_exchange_weak_explicit(&pool->max_stack, &prev, used,
                                                  memory_order_relaxed, memory_order_relaxed)) {
    }
}

static void slice_for(uint32_t tid, uint32_t nt, uint32_t total, uint32_t *begin, uint32_t *end) {
    uint32_t base = total / nt;
    uint32_t rem = total % nt;
    *begin = tid * base + (tid < rem ? tid : rem);
    *end = *begin + base + (tid < rem ? 1u : 0u);
}

static void *worker_main(void *arg) {
    volatile uint8_t anchor = 0u;
    uintptr_t top_addr = (uintptr_t)&anchor;
    ampk_worker_arg *wa = (ampk_worker_arg *)arg;
    ampk_pool *p = wa->pool;
    uint32_t tid = wa->tid;
    record_stack_depth(p, touch_worker_stack(top_addr));

    /* Signal startup warm-up complete. */
    pthread_mutex_lock(&p->mu);
    atomic_fetch_add_explicit(&p->ready_cnt, 1u, memory_order_release);
    pthread_cond_signal(&p->cv_done);
    uint64_t seen_gen = 0u;
    pthread_mutex_unlock(&p->mu);

    for (;;) {
        uint64_t g = atomic_load_explicit(&p->gen, memory_order_acquire);
        uint32_t spins = 0u;
        while (g == seen_gen && !atomic_load_explicit(&p->stop, memory_order_acquire) &&
               spins < AMPK_POOL_SPIN_ITERS) {
            spins++;
            g = atomic_load_explicit(&p->gen, memory_order_acquire);
        }
        if (g == seen_gen) {
            pthread_mutex_lock(&p->mu);
            while ((g = atomic_load_explicit(&p->gen, memory_order_acquire)) == seen_gen &&
                   !atomic_load_explicit(&p->stop, memory_order_acquire)) {
                pthread_cond_wait(&p->cv_work, &p->mu);
            }
            pthread_mutex_unlock(&p->mu);
        }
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

        uint32_t finished = atomic_fetch_add_explicit(&p->done_cnt, 1u, memory_order_acq_rel) + 1u;
        if (finished == p->n_threads - 1u) {
            pthread_mutex_lock(&p->mu);
            pthread_cond_signal(&p->cv_done);
            pthread_mutex_unlock(&p->mu);
        }
    }
    return NULL;
}

size_t ampk_pool_struct_bytes(uint32_t eff_threads) {
    return (eff_threads > 1u) ? ((sizeof(ampk_pool) + 63u) & ~(size_t)63u) : 0u;
}

int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used) {
    (void)disable_pinning;
    if (eff_threads <= 1u) {
        if (out_stack_used) *out_stack_used = 0u;
        return AMPK_OK;
    }
    if (!mem || eff_threads > AMPK_POOL_MAX_WORKERS) return AMPK_ERR_ARG;
    ampk_pool *p = (ampk_pool *)mem;
    AMPK_MEMSET(p, 0, sizeof(*p));
    p->n_threads = eff_threads;
    if (pthread_mutex_init(&p->mu, NULL) != 0) return AMPK_ERR_MEMORY;
    if (pthread_cond_init(&p->cv_work, NULL) != 0) {
        pthread_mutex_destroy(&p->mu);
        return AMPK_ERR_MEMORY;
    }
    if (pthread_cond_init(&p->cv_done, NULL) != 0) {
        pthread_cond_destroy(&p->cv_work);
        pthread_mutex_destroy(&p->mu);
        return AMPK_ERR_MEMORY;
    }
    pthread_attr_t attr;
    if (pthread_attr_init(&attr) != 0) {
        pthread_cond_destroy(&p->cv_done);
        pthread_cond_destroy(&p->cv_work);
        pthread_mutex_destroy(&p->mu);
        return AMPK_ERR_MEMORY;
    }
    if (pthread_attr_setstacksize(&attr, stack_bytes) != 0) {
        pthread_attr_destroy(&attr);
        pthread_cond_destroy(&p->cv_done);
        pthread_cond_destroy(&p->cv_work);
        pthread_mutex_destroy(&p->mu);
        return AMPK_ERR_MEMORY;
    }
    uint32_t workers = eff_threads - 1u;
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
    /* Wait for every worker to complete startup stack touch. */
    pthread_mutex_lock(&p->mu);
    while (atomic_load_explicit(&p->ready_cnt, memory_order_acquire) < workers) {
        pthread_cond_wait(&p->cv_done, &p->mu);
    }
    pthread_mutex_unlock(&p->mu);
    if (out_stack_used) *out_stack_used = atomic_load_explicit(&p->max_stack, memory_order_acquire);
    return AMPK_OK;
}

int ampk_pool_run(void *pool_mem, uint32_t total_items, ampk_par_task_fn fn, void *ctx) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || p->n_threads <= 1u || total_items <= 1u) {
        return fn(ctx, 0u, 0u, total_items);
    }
    uint32_t workers = p->n_threads - 1u;
    p->fn = fn;
    p->ctx = ctx;
    p->total_items = total_items;
    for (uint32_t i = 0; i < p->n_threads; i++) p->rc[i] = AMPK_OK;
    atomic_store_explicit(&p->done_cnt, 0u, memory_order_relaxed);

    pthread_mutex_lock(&p->mu);
    atomic_fetch_add_explicit(&p->gen, 1u, memory_order_release);
    pthread_cond_broadcast(&p->cv_work);
    pthread_mutex_unlock(&p->mu);

    /* Calling thread executes slice 0 (already inside ampk_fenv_call). */
    uint32_t beg0 = 0u, end0 = 0u;
    slice_for(0u, p->n_threads, total_items, &beg0, &end0);
    if (beg0 < end0) p->rc[0] = fn(ctx, 0u, beg0, end0);

    uint32_t spins = 0u;
    while (atomic_load_explicit(&p->done_cnt, memory_order_acquire) < workers && spins < AMPK_POOL_SPIN_ITERS) {
        spins++;
    }
    if (atomic_load_explicit(&p->done_cnt, memory_order_acquire) < workers) {
        pthread_mutex_lock(&p->mu);
        while (atomic_load_explicit(&p->done_cnt, memory_order_acquire) < workers) {
            pthread_cond_wait(&p->cv_done, &p->mu);
        }
        pthread_mutex_unlock(&p->mu);
    }
    for (uint32_t i = 0; i < p->n_threads; i++) {
        if (p->rc[i] != AMPK_OK) return p->rc[i];
    }
    return AMPK_OK;
}

void ampk_pool_destroy(void *pool_mem) {
    ampk_pool *p = (ampk_pool *)pool_mem;
    if (!p || p->n_threads <= 1u) return;
    pthread_mutex_lock(&p->mu);
    atomic_store_explicit(&p->stop, 1u, memory_order_release);
    pthread_cond_broadcast(&p->cv_work);
    pthread_mutex_unlock(&p->mu);
    for (uint32_t i = 0; i < p->created; i++) pthread_join(p->threads[i], NULL);
    pthread_cond_destroy(&p->cv_done);
    pthread_cond_destroy(&p->cv_work);
    pthread_mutex_destroy(&p->mu);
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
uint32_t ampk_pool_max_stack_used(const void *pool) { (void)pool; return 0u; }
#endif
