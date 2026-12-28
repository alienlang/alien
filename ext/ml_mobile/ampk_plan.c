/* AMPK structural validation. PLAN and MEMPLAN checks live in ampk_view_leaf_s.als. */
#include "ampk_internal.h"
#include "ampk_plan.h"

int64_t ampk_view_plan(const uint8_t *p_base, int64_t p_len, const uint8_t *ts_base, int64_t ts_len,
                       const uint8_t *a_base, int64_t a_len);
int64_t ampk_view_memory(const uint8_t *m_base, int64_t m_len, const uint8_t *a_base, int64_t a_len,
                         uint8_t *bound_base, int64_t bound_len, int64_t tok);

int ampk_validate_plan(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len,
                       const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, ampk_diag *d) {
    d->check = AMPK_CHK_OK;
    d->where = 0;
    if (pi->idx[AMPK_SEC_TENSORS] < 0 || pi->idx[AMPK_SEC_PLAN] < 0 || pi->idx[AMPK_SEC_MEMPLAN] < 0 ||
        tensors_len < 16 || ampk_meta32(pi, AMPK_M_BUFFER_COUNT) > AMPK_BUFFER_COUNT_MAX ||
        tensors_len != pi->sec[pi->idx[AMPK_SEC_TENSORS]].size ||
        tensors_len != 16u + 64u * (uint64_t)ampk_le32(tensors) + 16u * (uint64_t)ampk_le32(tensors + 4))
        return AMPK_ERR_ARG;
    int64_t result = ampk_view_plan(plan, plan_len, tensors, tensors_len, pi->meta, AMPK_META_PREFIX_BYTES);
    if (!result) {
        uint8_t bound[AMPK_BUFFER_COUNT_MAX / 8] = {0};
        result = ampk_view_memory(memplan, memplan_len, pi->meta, AMPK_META_PREFIX_BYTES,
                                  bound, sizeof bound, pi->idx[AMPK_SEC_TOKENIZER] >= 0);
    }
    return result ? ampk_reject(d, result & 255, result >> 8) : AMPK_OK;
}
