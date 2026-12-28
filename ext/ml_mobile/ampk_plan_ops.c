/* C ABI adapters for ampk_plan_leaf_s.als. The prefix, tensors and structural records are validated first. */
#include "ampk_internal.h"
#include "ampk_plan.h"

_Static_assert(AMPK_OP_SLOTS == 6 && AMPK_VIEW_COUNT_MAX == 65536 && AMPK_BUFFER_COUNT_MAX == 1024 &&
               AMPK_BUF_MAX_OPS_PER_PROG == 256 && AMPK_INIT_RECENT_WRITES == 16 && AMPK_OP_COUNT_MAX == 65536 &&
               AMPK_VALUE_LIMIT == (UINT64_C(1) << 48) && AMPK_STATIC_REGION_MAX == (UINT64_C(1) << 32),
               "PLAN workspace and packed key bounds");
int64_t ampk_view_scratch(const uint8_t *a_base, int64_t a_len, int64_t validate);
int64_t ampk_plan_need(int64_t nb, int64_t nv);
int64_t ampk_plan_ops(const uint8_t *plan_base, int64_t plan_len, const uint8_t *m_base, int64_t m_len,
                      const uint8_t *ts_base, int64_t ts_len, const uint8_t *a_base, int64_t a_len,
                      uint8_t *w_base, int64_t w_len, uint8_t *df_base, int64_t df_len, int64_t scratch);

uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi) {
    return ampk_view_scratch(pi->meta, AMPK_META_PREFIX_BYTES, 0);
}
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi) {
    return ampk_plan_need(ampk_meta32(pi, AMPK_M_BUFFER_COUNT), ampk_meta32(pi, AMPK_M_VIEW_COUNT));
}
int ampk_validate_plan_ops(const uint8_t *plan, const uint8_t *memplan, const uint8_t *tensors,
                           const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *d) {
    size_t need = ampk_plan_work_bytes(pi);
    if (!work || work_bytes < need) return AMPK_ERR_ARG;
    /* Supply a borrowed frame: 256 layers, logits and program, padding, six 16-byte operand slots. */
    uint8_t frame[264 + AMPK_OP_SLOTS * 16];
    uint8_t *aligned = (uint8_t *)(((uintptr_t)work + 7u) & ~(uintptr_t)7u);
    int64_t result = ampk_plan_ops(plan, pi->sec[pi->idx[AMPK_SEC_PLAN]].size,
                                  memplan, pi->sec[pi->idx[AMPK_SEC_MEMPLAN]].size,
                                  tensors, pi->sec[pi->idx[AMPK_SEC_TENSORS]].size, pi->meta, AMPK_META_PREFIX_BYTES,
                                  aligned, need - 7, frame, sizeof frame,
                                  ampk_view_scratch(pi->meta, AMPK_META_PREFIX_BYTES, 1));
    return result ? ampk_reject(d, result & 255, result >> 8) : AMPK_OK;
}
int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                            const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi,
                            void *work, size_t work_bytes, ampk_diag *d) {
    if (!work || work_bytes < ampk_plan_work_bytes(pi)) {
        d->check = AMPK_CHK_OK;
        d->where = 0;
        return AMPK_ERR_ARG;
    }
    int rc = ampk_validate_plan(plan, plan_len, memplan, memplan_len, tensors, tensors_len, pi, d);
    return rc != AMPK_OK ? rc : ampk_validate_plan_ops(plan, memplan, tensors, pi, work, work_bytes, d);
}
