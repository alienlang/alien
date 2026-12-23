/* Platform storage, C layout and size_t adapters for rt_format_core.aln. */
#include "ampk_internal.h"
#include "ampk_plan.h"
#include "harness_io.h"

_Static_assert(AMPK_META_OFFSET == 640 && AMPK_M_PROGRAM_COUNT == 24 && AMPK_M_BUFFER_COUNT == 16 &&
               AMPK_M_VIEW_COUNT == 32 && offsetof(ampk_diag, check) == 0 && offsetof(ampk_diag, where) == 8,
               "format harness layout");
static ampk_prefix_info pi[2];
static ampk_diag diag[2];
static char *file;

uint32_t fh_cap(int32_t id) {
    if (id == 0) return AMPK_PREFIX_BYTES;
    if (id == 1) return AMPK_TENSORS_HEADER + AMPK_TENSOR_ENTRY * AMPK_TENSOR_COUNT_MAX +
                        AMPK_SPAN_ENTRY * AMPK_SPAN_COUNT_MAX;
    if (id == 2) return 16u + 16u * AMPK_PROGRAM_COUNT_MAX + 32u * AMPK_VIEW_COUNT_MAX + 64u * AMPK_OP_COUNT_MAX;
    return 16u + 32u * AMPK_BUFFER_COUNT_MAX + 8u * AMPK_ROLE_COUNT_MAX;
}
void *fh_alloc(uint32_t n, int32_t lead) {
    return lead ? hx_guarded_lead(n) : hx_alloc_untyped(n);
}
int64_t fh_load(const char *path) { return hx_read_file(path, &file); }
void *fh_file(void) { return file; }
void *fh_pi(int32_t lead) { return &pi[lead != 0]; }
void *fh_diag(int32_t lead) { return &diag[lead != 0]; }
int32_t fh_plan(int32_t lead, const void *ten, uint32_t tlen, const void *plan, uint32_t pllen,
                const void *mem, uint32_t mlen, void *work, uint32_t bytes) {
    return ampk_validate_plan_full(plan, pllen, mem, mlen, ten, tlen, fh_pi(lead), work, bytes, fh_diag(lead));
}
int32_t fh_canary(int32_t lead) {
    volatile uint8_t *p = lead ? hx_guarded_lead(64) : hx_guarded(64);
    if (!p) {
        hx_puts(2, "[FAIL] format harness canary: no guard page\n");
        return 2;
    }
    uint8_t x = lead ? p[-1] : p[64];
    hx_puts(2, "[FAIL] format harness canary: the guard page did not fault\n");
    return 1 + (x & 0);
}
