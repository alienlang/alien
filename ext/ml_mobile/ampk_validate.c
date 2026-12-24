/* AMPK prefix and TENSORS boundaries. ampk_view_s.aln checks the section table, META and tensor storage. */
#include "ampk_internal.h"
#define REJ(k, w) ampk_reject(d, AMPK_CHK_##k, (w))
int64_t ampk_view_meta(const uint8_t *a_base, int64_t a_len, int64_t plan, int64_t mem, int64_t tok);
int ampk_validate_prefix(const uint8_t *p, uint64_t observed, int wasm32, ampk_prefix_info *out, ampk_diag *d) {
    *d = (ampk_diag){0};
    if (ampk_le32(p + AMPK_H_MAGIC) != AMPK_MAGIC) return REJ(MAGIC, AMPK_H_MAGIC);
    if (ampk_le16(p + AMPK_H_MAJOR) != AMPK_MAJOR) return REJ(VERSION, AMPK_H_MAJOR);
    if (ampk_le32(p + AMPK_H_HEADER_SIZE) != AMPK_HEADER_BYTES) return REJ(HEADER_SIZE, AMPK_H_HEADER_SIZE);
    uint32_t count = ampk_le32(p + AMPK_H_SECTION_COUNT);
    if (count < 5 || count > AMPK_SLOTS) return REJ(SECTION_COUNT, AMPK_H_SECTION_COUNT);
    uint64_t fsize = ampk_le64(p + AMPK_H_FILE_SIZE);
    if (fsize != observed || fsize < AMPK_PREFIX_BYTES) return REJ(FILE_SIZE, AMPK_H_FILE_SIZE);
    if (fsize >= (wasm32 ? AMPK_FILE_LIMIT_WASM32 : AMPK_FILE_LIMIT)) return REJ(FILE_LIMIT, AMPK_H_FILE_SIZE);
    out->file_size = fsize;
    out->count = count;
    out->meta = p + AMPK_META_OFFSET;
    out->unknown_optional = 0;
    for (int k = 0; k < 7; k++) out->idx[k] = -1;
    for (uint32_t i = 0; i < count; i++) {
        const uint8_t *s = p + AMPK_TABLE_OFFSET + AMPK_SLOT_BYTES * i;
        uint32_t kind = ampk_le32(s);
        out->sec[i] = (ampk_section){kind, ampk_le32(s + 4), ampk_le64(s + 8), ampk_le64(s + 16), ampk_le32(s + 24)};
        if (kind <= AMPK_SEC_TOKENIZER) out->idx[kind] = (int)i;
        else out->unknown_optional += out->sec[i].size;
    }
    int plan = out->idx[AMPK_SEC_PLAN], mem = out->idx[AMPK_SEC_MEMPLAN];
    int64_t prefix = ampk_view_meta(p, AMPK_PREFIX_BYTES, plan < 0 ? 0 : out->sec[plan].size,
                                    mem < 0 ? 0 : out->sec[mem].size, out->idx[AMPK_SEC_TOKENIZER] >= 0);
    return prefix ? ampk_reject(d, prefix & 255, prefix >> 8) : AMPK_OK;
}

int64_t ampk_view_tensors(const uint8_t *ts_base, int64_t ts_len, int64_t weights);
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    *d = (ampk_diag){0};
    if (pi->idx[AMPK_SEC_TENSORS] < 0 || pi->idx[AMPK_SEC_WEIGHTS] < 0) return AMPK_ERR_ARG;
    if (len != pi->sec[pi->idx[AMPK_SEC_TENSORS]].size) return REJ(TENSORS_LENGTH, 0);
    int64_t result = ampk_view_tensors(sec, len, pi->sec[pi->idx[AMPK_SEC_WEIGHTS]].size);
    return result ? ampk_reject(d, result & 255, result >> 8) : AMPK_OK;
}
