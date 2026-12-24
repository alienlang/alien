/* AMPK prefix and TENSORS C ABI adapters. Validation lives in ampk_view_s.aln. */
#include "ampk_internal.h"
#define F(s,f,o,t) (offsetof(ampk_##s,f) == (o) && _Generic(&((ampk_##s *)0)->f, t: 1, default: 0))
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__ && sizeof(int) == 4 && sizeof(ampk_section) == 32 &&
    F(section,kind,0,uint32_t *) && F(section,flags,4,uint32_t *) && F(section,offset,8,uint64_t *) &&
    F(section,size,16,uint64_t *) && F(section,align,24,uint32_t *) && sizeof(ampk_prefix_info) == 576 &&
    F(prefix_info,file_size,0,uint64_t *) && F(prefix_info,count,8,uint32_t *) && F(prefix_info,idx,528,int (*)[7]) &&
    F(prefix_info,sec,16,ampk_section (*)[16]) && F(prefix_info,unknown_optional,560,uint64_t *) &&
    F(prefix_info,meta,568,const uint8_t **) && sizeof(ampk_diag) == 16 && F(diag,check,0,uint32_t *) &&
    F(diag,where,8,uint64_t *), "manifest ABI");
#undef F
#define A(k, n) (AMPK_##k == (n))
_Static_assert(A(MAGIC, 0x4b504d41) && A(MAJOR, 1) && A(HEADER_BYTES, 128) && A(H_MAGIC, 0) && A(H_MAJOR, 4) &&
    A(H_HEADER_SIZE, 8) && A(H_SECTION_COUNT, 12) && A(H_FILE_SIZE, 16) && A(H_FLAGS, 24) && A(H_RESERVED0, 28) &&
    A(H_PACKER, 32) && A(H_PACKER_BYTES, 24) && A(H_HASH, 56) && A(H_RESERVED1, 64) && A(FILE_LIMIT, 1ull << 40) &&
    A(FILE_LIMIT_WASM32, 1ull << 32) && A(PREFIX_BYTES, 1152) && A(TABLE_OFFSET, 128) && A(META_OFFSET, 640) &&
    A(SLOTS, 16) && A(SLOT_BYTES, 32) && A(S_KIND, 0) && A(S_FLAGS, 4) && A(S_OFFSET, 8) && A(S_SIZE, 16) &&
    A(S_ALIGN, 24) && A(S_RESERVED, 28) && A(SEC_META, 1) && A(SEC_TENSORS, 2) && A(SEC_WEIGHTS, 3) &&
    A(SEC_PLAN, 4) && A(SEC_MEMPLAN, 5) && A(SEC_TOKENIZER, 6) && A(SEC_FLAG_OPTIONAL, 1) && A(ALIGN_MIN, 6) &&
    A(ALIGN_MAX, 16) && A(META_PREFIX_BYTES, 512) && A(META_CAP, 65536) && A(UNKNOWN_OPTIONAL_CAP, 16777216) &&
    A(TOKENIZER_CAP, 50331648) && A(TENSOR_COUNT_MAX, 16384) && A(SPAN_COUNT_MAX, 1024) && A(TENSORS_HEADER, 16) &&
    A(TENSOR_ENTRY, 64) && A(SPAN_ENTRY, 16) && A(SPAN_ALIGN, 16384) && A(SPAN_SIZE_MAX, 1u << 30) &&
    A(ARRAY_ALIGN, 64) && A(CHK_TENSORS_LENGTH, 60) && A(M_MAX_THREADS, 172) && A(M_NORM_EPS, 176), "AMPK wire ABI");
#undef A
AMPK_INTERNAL int64_t ampk_view_prefix(const uint8_t *p_base, int64_t p_len, int64_t observed, int64_t wasm,
                                       uint8_t *pi_base, int64_t pi_len);
AMPK_INTERNAL int64_t ampk_view_tensors(const uint8_t *ts_base, int64_t ts_len, const uint8_t *pi_base, int64_t pi_len);
int ampk_validate_prefix(const uint8_t *p, uint64_t observed, int wasm32, ampk_prefix_info *out, ampk_diag *d) {
    int64_t result = ampk_view_prefix(p, AMPK_PREFIX_BYTES, observed, wasm32, (uint8_t *)out, sizeof(*out));
    *d = (ampk_diag){0};
    if (result) return ampk_reject(d, result & 255, result >> 8);
    out->meta = p + AMPK_META_OFFSET;
    AMPK_MEMCPY(out->sec, p + AMPK_TABLE_OFFSET, sizeof(out->sec));
    return AMPK_OK;
}
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *d) {
    int64_t result = ampk_view_tensors(sec, len, (const uint8_t *)pi, sizeof(*pi));
    *d = (ampk_diag){0};
    if (result < 0) return AMPK_ERR_ARG;
    return result ? ampk_reject(d, result & 255, result >> 8) : AMPK_OK;
}
