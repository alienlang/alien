/* Minimal C11 _Atomic thread-pool worker callback bridge and LP64 ABI _Static_assert pins for
 * Pure-Alien --pool-audit in tests/ml_mobile/rt_runtime_state.aln (Section 7.4).
 * Worker pthreads execute these callbacks concurrently without an Alien GC thread context. */
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_rt_internal.h"

typedef struct {
    _Atomic uint64_t total_count;
    _Atomic uint64_t calls;
    uint32_t expected_total;
} pool_huge_ctx;

typedef struct {
    _Atomic uint32_t seen[64];
    uint32_t total;
    uint32_t fail_item;
} pool_exact_ctx;

_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_NONFINITE == 5 && AMPK_MIN_WORKER_STACK == 65536u,
               "pool-audit status/stack ABI pin");
_Static_assert(sizeof(pool_huge_ctx) == 24 && offsetof(pool_huge_ctx, total_count) == 0 &&
               offsetof(pool_huge_ctx, calls) == 8 && offsetof(pool_huge_ctx, expected_total) == 16,
               "pool_huge_ctx ABI");
_Static_assert(sizeof(pool_exact_ctx) == 264 && offsetof(pool_exact_ctx, seen) == 0 &&
               offsetof(pool_exact_ctx, total) == 256 && offsetof(pool_exact_ctx, fail_item) == 260,
               "pool_exact_ctx ABI");
_Static_assert(sizeof(ampk_par_task_fn) == 8 && sizeof(size_t) == 8 && sizeof(void *) == 8, "LP64 fn-ptr ABI");

static int pool_huge_task_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    pool_huge_ctx *hc = (pool_huge_ctx *)ctx;
    if (atomic_fetch_add_explicit(&hc->calls, 1u, memory_order_relaxed) > 2000u) return AMPK_ERR_ARG;
    if (end < begin || end > hc->expected_total) return AMPK_ERR_ARG;
    atomic_fetch_add_explicit(&hc->total_count, (uint64_t)(end - begin), memory_order_relaxed);
    return AMPK_OK;
}

static int pool_noop_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    _Atomic uint64_t *acc = (_Atomic uint64_t *)ctx;
    if (acc) atomic_fetch_add_explicit(acc, (uint64_t)(end - begin), memory_order_relaxed);
    return AMPK_OK;
}

static int pool_exact_fn(void *ctx, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    pool_exact_ctx *ec = (pool_exact_ctx *)ctx;
    if (end < begin || end > ec->total) return AMPK_ERR_ARG;
    for (uint32_t i = begin; i < end; i++) {
        if (i == ec->fail_item) return AMPK_ERR_NONFINITE;
        atomic_fetch_add_explicit(&ec->seen[i], 1u, memory_order_relaxed);
    }
    return AMPK_OK;
}

/* Return one of the three concurrent C11 _Atomic pool-audit callbacks (0=huge, 1=noop, 2=exact). */
ampk_par_task_fn mlm_pool_audit_cb(uint32_t kind);
ampk_par_task_fn mlm_pool_audit_cb(uint32_t kind) {
    if (kind == 0u) return pool_huge_task_fn;
    if (kind == 1u) return pool_noop_fn;
    if (kind == 2u) return pool_exact_fn;
    return NULL;
}
