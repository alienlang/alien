/* AMPK prefix and TENSORS C ABI adapters. Validation lives in ampk_view_leaf_s.als. */
#include "ampk_internal.h"
#define REJ(k, w) ampk_reject(d, AMPK_CHK_##k, (w))
/* All runtime targets are little-endian; the zero reserved slot word becomes struct padding. */
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "AMPK native byte order");
_Static_assert(sizeof(ampk_section) == AMPK_SLOT_BYTES && offsetof(ampk_section, kind) == AMPK_S_KIND &&
    offsetof(ampk_section, flags) == AMPK_S_FLAGS && offsetof(ampk_section, offset) == AMPK_S_OFFSET &&
    offsetof(ampk_section, size) == AMPK_S_SIZE && offsetof(ampk_section, align) == AMPK_S_ALIGN, "AMPK slot ABI");
AMPK_INTERNAL int64_t ampk_view_prefix(const uint8_t *p_base, int64_t p_len, int64_t observed, int64_t wasm);
int ampk_validate_prefix(const uint8_t *p, uint64_t observed, int wasm32, ampk_prefix_info *out, ampk_diag *d) {
    int64_t result = ampk_view_prefix(p, AMPK_PREFIX_BYTES, observed, wasm32);
    *d = (ampk_diag){0};
    if (result >= 0) return ampk_reject(d, result & 255, result >> 8);
    uint64_t idx = (uint64_t)~result;
    out->file_size = observed;
    out->count = ampk_le32(p + AMPK_H_SECTION_COUNT);
    out->meta = p + AMPK_META_OFFSET;
    out->unknown_optional = idx >> 35;
    for (int k = 0; k < 7; k++, idx >>= 5) out->idx[k] = (int)(idx & 31) - 1;
    AMPK_MEMCPY(out->sec, p + AMPK_TABLE_OFFSET, sizeof(out->sec));
    return AMPK_OK;
}

int64_t ampk_view_tensors(const uint8_t *ts_base, int64_t ts_len, int64_t weights);
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    *d = (ampk_diag){0};
    if (pi->idx[AMPK_SEC_TENSORS] < 0 || pi->idx[AMPK_SEC_WEIGHTS] < 0) return AMPK_ERR_ARG;
    if (len != pi->sec[pi->idx[AMPK_SEC_TENSORS]].size) return REJ(TENSORS_LENGTH, 0);
    int64_t result = ampk_view_tensors(sec, len, pi->sec[pi->idx[AMPK_SEC_WEIGHTS]].size);
    return result ? ampk_reject(d, result & 255, result >> 8) : AMPK_OK;
}
