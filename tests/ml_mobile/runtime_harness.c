/* C entries, type and status pins for the pool-audit callbacks of rt_pool_callbacks.aln (Section 7.4). The pool calls
 * C functions of type ampk_par_task_fn, so the compiler and UBSan's function-type check cover every indirect call. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_rt_internal.h"

_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_NONFINITE == 5 && AMPK_MIN_WORKER_STACK == 65536u &&
               sizeof(ampk_par_task_fn) == 8 && sizeof(size_t) == 8, "pool-audit status, stack and LP64 ABI pin");

#define CB(name) int mlm_pool_##name(void *, uint32_t, uint32_t, uint32_t); \
    static int name##_cb(void *c, uint32_t t, uint32_t b, uint32_t e) { return mlm_pool_##name(c, t, b, e); }
CB(huge) CB(noop) CB(exact)

/* 0=huge, 1=noop, 2=exact; NULL otherwise. */
ampk_par_task_fn mlm_pool_audit_cb(uint32_t kind);
ampk_par_task_fn mlm_pool_audit_cb(uint32_t kind) {
    static const ampk_par_task_fn cb[3] = {huge_cb, noop_cb, exact_cb};
    return kind < 3u ? cb[kind] : NULL;
}
