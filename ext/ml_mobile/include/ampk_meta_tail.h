/* Shared Appendix A.7 META variable-tail & loaded-section validators (ampk_open.c & ampk_wasm.c). */
#ifndef AMPK_META_TAIL_H
#define AMPK_META_TAIL_H
#include "ampk_rt_internal.h"
AMPK_INTERNAL int64_t ampk_view_tail(const uint8_t *s_base, int64_t s_len, int64_t vocab, int64_t kind);
static inline int ampk_set_listed_err(ampk_err *e, int code, const char *list, int64_t i) { /* message i of a NUL-separated list */
    while (i-- > 0) while (*list++) {}
    return ampk_set_err(e, code, list);
}
static inline int ampk_validate_meta_tail(const uint8_t *tail, uint64_t n, uint32_t vocab, uint32_t kind, ampk_err *e) {
    /* The cold error path uses a string pool instead of a table of dynamic pointers. */
    static const char errors[] = "META variable tail truncated\0META variable tail count exceeds section\0"
        "unknown META tail key\0Whisper META tail key in a non-Whisper package\0duplicate META tail key\0"
        "META tail entry out of bounds\0invalid UTF-8 in META tail\0invalid token-id array in META tail\0"
        "META tail token id >= vocab";
    int64_t bad = ampk_view_tail(tail, n, vocab, kind);
    return bad ? ampk_set_listed_err(e, AMPK_ERR_FORMAT, errors, bad - 1) : AMPK_OK;
}
static inline int ampk_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *e) {
    ampk_diag diag;
    uint64_t ten_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size, plan_sz = m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    uint64_t mp_sz = m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    if (ampk_validate_tensors(m->tensors_sec, ten_sz, &m->pi, &diag) != AMPK_OK)
        return ampk_set_err(e, AMPK_ERR_FORMAT, "TENSORS validation failed");
    if (ampk_validate_plan_full(m->plan_sec, plan_sz, m->memplan_sec, mp_sz, m->tensors_sec, ten_sz,
                                &m->pi, r1 + m->lay.plan_work_off, (size_t)m->lay.plan_work_size, &diag) != AMPK_OK)
        return ampk_set_err(e, AMPK_ERR_FORMAT, "PLAN/MEMPLAN validation failed");
    if (m->pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        int rc = ampk_validate_tokenizer(&m->pi, r1 + m->lay.tok_off, m->pi.sec[m->pi.idx[AMPK_SEC_TOKENIZER]].size,
                                         r1 + m->lay.rank_bmp_off, m->lay.rank_bmp_size, r1 + m->lay.trie_off, m->lay.trie_size, &m->tok, e);
        if (rc != AMPK_OK) return rc;
        ampk_tok_build_vocab_idx(&m->tok, r1 + m->lay.vocab_idx_off, m->lay.vocab_idx_size);
        m->has_tok = 1u;
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER)
        return ampk_whisper_parse_meta(m, (const uint8_t *)m->meta_sec + AMPK_META_PREFIX_BYTES,
                                       meta_end > AMPK_PREFIX_BYTES ? meta_end - AMPK_PREFIX_BYTES : 0u, e);
    return AMPK_OK;
}
#endif /* AMPK_META_TAIL_H */
