/* Native hosted white-box thread-pool audit harness (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 7.4).
 * Exercises ampk_pool_init / ampk_pool_run / ampk_pool_run_dyn concurrent C11 _Atomic callbacks
 * across 2/4/8 worker pthreads, 64-bit dynamic cursor near UINT32_MAX, alignment/stack/NULL-fn
 * guards, idempotent destroy, and post-destroy fallback.
 * Note: sampler/layout1/l2-pad live in tests/ml_mobile/rt_kernel_unit.aln; E2E, stack/RSS evidence,
 * and FFI handle-table checks live in tests/ml_mobile/rt_runtime_alien.aln; state machine and
 * admission checks live in tests/ml_mobile/rt_runtime_state.aln; zero-allocation hot-interval checks
 * live in tests/ml_mobile/rt_hot_alloc.aln. */
#define _POSIX_C_SOURCE 200809L

#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"
#include "ampk_rt_internal.h"

typedef struct {
    _Atomic uint64_t total_count;
    _Atomic uint64_t calls;
    uint32_t expected_total;
} pool_huge_ctx;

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

typedef struct {
    _Atomic uint32_t seen[64];
    uint32_t total;
    uint32_t fail_item;
} pool_exact_ctx;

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

/* Regression checks for ampk_pool.c: 64-bit dynamic cursor (no u32 wrap near UINT32_MAX),
 * minimum stack size / alignment / NULL fn validation, idempotent destroy, and post-destroy run. */
static int cmd_pool_audit(void) {
    size_t sz = ampk_pool_struct_bytes(8u);
    void *mem = NULL;
    if (posix_memalign(&mem, 64u, sz + 64u) != 0 || !mem) return 1;
    if (ampk_pool_init((uint8_t *)mem + 8u, 2u, AMPK_MIN_WORKER_STACK, 1, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: misaligned mem accepted\n");
        free(mem);
        return 1;
    }
    if (ampk_pool_init(mem, 2u, 16384u, 1, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: undersized stack accepted\n");
        free(mem);
        return 1;
    }
    if (ampk_pool_run(mem, 16u, NULL, NULL) != AMPK_ERR_ARG) {
        fprintf(stderr, "[FAIL] pool-audit: NULL fn accepted\n");
        free(mem);
        return 1;
    }
    static const uint32_t nts[3] = {2u, 4u, 8u};
    static const uint32_t totals[3] = {0xFFFFFFFFu, 0xFFFFFFFEu, 0xFFFFFF01u};
    for (size_t ni = 0u; ni < 3u; ni++) {
        uint32_t nt = nts[ni];
        if (ampk_pool_init(mem, nt, AMPK_MIN_WORKER_STACK, 1, NULL) != AMPK_OK) {
            fprintf(stderr, "[FAIL] pool-audit: init nt=%u failed\n", nt);
            free(mem);
            return 1;
        }
        if (ampk_pool_run(mem, 16u, NULL, NULL) != AMPK_ERR_ARG ||
            ampk_pool_run_dyn(mem, 16u, NULL, NULL) != AMPK_ERR_ARG) {
            fprintf(stderr, "[FAIL] pool-audit: NULL fn on active pool accepted\n");
            ampk_pool_destroy(mem);
            free(mem);
            return 1;
        }
        for (size_t ti = 0u; ti < 3u; ti++) {
            for (int dyn = 0; dyn < 2; dyn++) {
                pool_huge_ctx hc = {0u, 0u, totals[ti]};
                int rc = dyn ? ampk_pool_run_dyn(mem, totals[ti], pool_huge_task_fn, &hc)
                             : ampk_pool_run(mem, totals[ti], pool_huge_task_fn, &hc);
                uint64_t got = atomic_load_explicit(&hc.total_count, memory_order_relaxed);
                if (rc != AMPK_OK || got != (uint64_t)totals[ti]) {
                    fprintf(stderr, "[FAIL] pool-audit: dyn=%d nt=%u total=0x%X rc=%d got=%llu\n",
                            dyn, nt, totals[ti], rc, (unsigned long long)got);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
            }
        }
        static const uint32_t smalls[6] = {1u, 2u, 3u, 5u, 9u, 37u};
        for (size_t si = 0u; si < 6u; si++) {
            for (int dyn = 0; dyn < 2; dyn++) {
                pool_exact_ctx ec;
                memset(&ec, 0, sizeof(ec));
                ec.total = smalls[si];
                ec.fail_item = UINT32_MAX;
                int rc = dyn ? ampk_pool_run_dyn(mem, ec.total, pool_exact_fn, &ec)
                             : ampk_pool_run(mem, ec.total, pool_exact_fn, &ec);
                if (rc != AMPK_OK) {
                    fprintf(stderr, "[FAIL] pool-audit: exact dyn=%d nt=%u n=%u rc=%d\n", dyn, nt, ec.total, rc);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
                for (uint32_t k = 0u; k < ec.total; k++) {
                    if (atomic_load_explicit(&ec.seen[k], memory_order_relaxed) != 1u) {
                        fprintf(stderr, "[FAIL] pool-audit: exact dyn=%d nt=%u n=%u slot=%u\n", dyn, nt, ec.total, k);
                        ampk_pool_destroy(mem);
                        free(mem);
                        return 1;
                    }
                }
                memset(&ec, 0, sizeof(ec));
                ec.total = smalls[si];
                ec.fail_item = ec.total - 1u;
                rc = dyn ? ampk_pool_run_dyn(mem, ec.total, pool_exact_fn, &ec)
                         : ampk_pool_run(mem, ec.total, pool_exact_fn, &ec);
                if (rc != AMPK_ERR_NONFINITE) {
                    fprintf(stderr, "[FAIL] pool-audit: err prop dyn=%d nt=%u n=%u rc=%d\n", dyn, nt, ec.total, rc);
                    ampk_pool_destroy(mem);
                    free(mem);
                    return 1;
                }
            }
        }
        ampk_pool_destroy(mem);
        ampk_pool_destroy(mem);
        _Atomic uint64_t post = 0u;
        if (ampk_pool_run(mem, 37u, pool_noop_fn, &post) != AMPK_OK ||
            atomic_load_explicit(&post, memory_order_relaxed) != 37u) {
            fprintf(stderr, "[FAIL] pool-audit: post-destroy fallback failed\n");
            free(mem);
            return 1;
        }
    }
    free(mem);
    printf("[PASS] pool-audit: u64 cursor, stack/align/fn guards, idempotent destroy\n");
    return 0;
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "pool-audit") == 0) return cmd_pool_audit();
    return 2;
}
