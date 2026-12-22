/* Shared Appendix A.7 META variable-tail & loaded-section validators (ampk_open.c & ampk_wasm.c). */
#ifndef AMPK_META_TAIL_H
#define AMPK_META_TAIL_H

#include "ampk_rt_internal.h"

/* Strict RFC 3629 UTF-8 check (no overlong encodings, no surrogates, <= U+10FFFF). */
static int ampk_valid_utf8(const uint8_t *s, uint32_t n) {
    for (uint32_t i = 0u; i < n;) {
        uint8_t b0 = s[i];
        if (b0 < 0x80u) { i++; continue; }
        uint32_t nb = (b0 >= 0xC2u && b0 <= 0xDFu) ? 2u : (b0 >= 0xE0u && b0 <= 0xEFu) ? 3u
                    : (b0 >= 0xF0u && b0 <= 0xF4u) ? 4u : 0u;
        if (nb == 0u || nb > n - i) return 0;
        uint32_t cp = b0 & (0x7Fu >> nb);
        for (uint32_t k = 1u; k < nb; k++) {
            if ((s[i + k] & 0xC0u) != 0x80u) return 0;
            cp = (cp << 6) | (s[i + k] & 0x3Fu);
        }
        if ((nb == 3u && (cp < 0x800u || (cp >= 0xD800u && cp <= 0xDFFFu))) ||
            (nb == 4u && (cp < 0x10000u || cp > 0x10FFFFu))) return 0;
        i += nb;
    }
    return 1;
}

/* Validate Appendix A.7 META variable tail (unique keys 1..16, UTF-8 for 1..2, token ids < vocab for 3..16). */
static int ampk_validate_meta_tail(const uint8_t *tail, uint64_t tail_len, uint32_t vocab, uint32_t model_kind,
                                   ampk_err *e) {
    if (tail_len == 0u) return AMPK_OK;
    if (tail_len < 4u) return ampk_set_err(e, AMPK_ERR_FORMAT, "META variable tail truncated");
    uint32_t cnt = ampk_le32(tail), seen = 0u;
    if (cnt > 64u || 4ull + 12ull * cnt > tail_len)
        return ampk_set_err(e, AMPK_ERR_FORMAT, "META variable tail count exceeds section");
    uint64_t blob_start = 4ull + 12ull * cnt;
    for (uint32_t i = 0; i < cnt; i++) {
        const uint8_t *rec = tail + 4ull + 12ull * i;
        uint32_t key = ampk_le32(rec), off = ampk_le32(rec + 4u), len = ampk_le32(rec + 8u);
        if (key < 1u || key > 16u) return ampk_set_err(e, AMPK_ERR_FORMAT, "unknown META tail key");
        if (key >= AMPK_META_K_WHISPER_EOT && model_kind != AMPK_KIND_WHISPER)
            return ampk_set_err(e, AMPK_ERR_FORMAT, "Whisper META tail key in a non-Whisper package");
        if (seen & (1u << key)) return ampk_set_err(e, AMPK_ERR_FORMAT, "duplicate META tail key");
        seen |= (1u << key);
        if ((uint64_t)off < blob_start || (uint64_t)off > tail_len || (uint64_t)len > tail_len - (uint64_t)off)
            return ampk_set_err(e, AMPK_ERR_FORMAT, "META tail entry out of bounds");
        const uint8_t *payload = tail + off;
        if (key <= 2u) {
            if (!ampk_valid_utf8(payload, len)) return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid UTF-8 in META tail");
        } else {
            if ((len & 3u) != 0u || vocab == 0u) return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid token-id array in META tail");
            for (uint32_t j = 0; j < len; j += 4u)
                if (ampk_le32(payload + j) >= vocab) return ampk_set_err(e, AMPK_ERR_FORMAT, "META tail token id >= vocab");
        }
    }
    return AMPK_OK;
}

/* Shared Step 6 structural validation of loaded TENSORS, PLAN/MEMPLAN, TOKENIZER, and Whisper META tail. */
static inline int ampk_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *e) {
    ampk_diag diag;
    uint64_t ten_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size;
    uint64_t plan_sz = m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    uint64_t mp_sz = m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    if (ampk_validate_tensors(m->tensors_sec, ten_sz, &m->pi, &diag) != AMPK_OK)
        return ampk_set_err(e, AMPK_ERR_FORMAT, "TENSORS validation failed");
    if (ampk_validate_plan_full(m->plan_sec, plan_sz, m->memplan_sec, mp_sz, m->tensors_sec, ten_sz,
                                &m->pi, r1 + m->lay.plan_work_off, (size_t)m->lay.plan_work_size, &diag) != AMPK_OK)
        return ampk_set_err(e, AMPK_ERR_FORMAT, "PLAN/MEMPLAN validation failed");
    if (m->pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        int rc = ampk_validate_tokenizer(&m->pi, r1 + m->lay.tok_off, m->pi.sec[m->pi.idx[AMPK_SEC_TOKENIZER]].size,
                                         r1 + m->lay.rank_bmp_off, m->lay.rank_bmp_size,
                                         r1 + m->lay.trie_off, m->lay.trie_size, &m->tok, e);
        if (rc != AMPK_OK) return rc;
        ampk_tok_build_vocab_idx(&m->tok, r1 + m->lay.vocab_idx_off, m->lay.vocab_idx_size);
        m->has_tok = 1u;
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) {
        uint64_t tail_len = (meta_end > AMPK_PREFIX_BYTES) ? (meta_end - AMPK_PREFIX_BYTES) : 0u;
        return ampk_whisper_parse_meta(m, (const uint8_t *)m->meta_sec + AMPK_META_PREFIX_BYTES, tail_len, e);
    }
    return AMPK_OK;
}

#endif /* AMPK_META_TAIL_H */
