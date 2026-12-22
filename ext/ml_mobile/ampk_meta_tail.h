/* Shared Appendix A.7 META variable-tail validator (RFC 3629 UTF-8 + unique keys + token-id bounds).
 * Included by native ampk_open.c and freestanding ampk_wasm.c so neither duplicates the checks. */
#ifndef AMPK_META_TAIL_H
#define AMPK_META_TAIL_H

#include "ampk_rt_internal.h"

/* Strict RFC 3629 UTF-8 check (no overlong encodings, no surrogates, <= U+10FFFF). */
static int ampk_valid_utf8(const uint8_t *s, uint32_t n) {
    uint32_t i = 0u;
    while (i < n) {
        uint8_t b0 = s[i];
        if (b0 < 0x80u) { i++; continue; }
        if (b0 >= 0xC2u && b0 <= 0xDFu) {
            if (i + 1u >= n || (s[i + 1u] & 0xC0u) != 0x80u) return 0;
            i += 2u;
        } else if (b0 >= 0xE0u && b0 <= 0xEFu) {
            if (i + 2u >= n || (s[i + 1u] & 0xC0u) != 0x80u || (s[i + 2u] & 0xC0u) != 0x80u) return 0;
            uint32_t cp = ((uint32_t)(b0 & 0x0Fu) << 12) | ((uint32_t)(s[i + 1u] & 0x3Fu) << 6) |
                          (s[i + 2u] & 0x3Fu);
            if (cp < 0x800u || (cp >= 0xD800u && cp <= 0xDFFFu)) return 0;
            i += 3u;
        } else if (b0 >= 0xF0u && b0 <= 0xF4u) {
            if (i + 3u >= n || (s[i + 1u] & 0xC0u) != 0x80u || (s[i + 2u] & 0xC0u) != 0x80u ||
                (s[i + 3u] & 0xC0u) != 0x80u) return 0;
            uint32_t cp = ((uint32_t)(b0 & 0x07u) << 18) | ((uint32_t)(s[i + 1u] & 0x3Fu) << 12) |
                          ((uint32_t)(s[i + 2u] & 0x3Fu) << 6) | (s[i + 3u] & 0x3Fu);
            if (cp < 0x10000u || cp > 0x10FFFFu) return 0;
            i += 4u;
        } else {
            return 0;
        }
    }
    return 1;
}

/* Validate Appendix A.7 META variable tail: u32 count, count * (u32 key, u32 off, u32 len), unique keys,
 * bounds in [4 + 12*count, tail_len], UTF-8 payloads for keys 1..2, and u32 token-id arrays < vocab for 3..16.
 * Keys 5..16 (the Whisper inventory) are unknown keys for every model kind except Whisper.
 * Mirrored by meta-tail-error in lib/ml_mobile/ampk_format.aln. */
static int ampk_validate_meta_tail(const uint8_t *tail, uint64_t tail_len, uint32_t vocab, uint32_t model_kind,
                                   ampk_err *e) {
    if (tail_len == 0u) return AMPK_OK;
    if (tail_len < 4u) return ampk_set_err(e, AMPK_ERR_FORMAT, "META variable tail truncated");
    uint32_t cnt = ampk_le32(tail);
    if (cnt > 64u || 4ull + 12ull * cnt > tail_len) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "META variable tail count exceeds section");
    }
    uint64_t blob_start = 4ull + 12ull * cnt;
    uint32_t seen_keys[64];
    for (uint32_t i = 0; i < cnt; i++) {
        const uint8_t *rec = tail + 4ull + 12ull * i;
        uint32_t key = ampk_le32(rec);
        uint32_t off = ampk_le32(rec + 4u);
        uint32_t len = ampk_le32(rec + 8u);
        if (key < 1u || key > 16u) return ampk_set_err(e, AMPK_ERR_FORMAT, "unknown META tail key");
        if (key >= AMPK_META_K_WHISPER_EOT && model_kind != AMPK_KIND_WHISPER) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "Whisper META tail key in a non-Whisper package");
        }
        for (uint32_t j = 0; j < i; j++) {
            if (seen_keys[j] == key) return ampk_set_err(e, AMPK_ERR_FORMAT, "duplicate META tail key");
        }
        seen_keys[i] = key;
        if ((uint64_t)off < blob_start || (uint64_t)off > tail_len || (uint64_t)len > tail_len - (uint64_t)off) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "META tail entry out of bounds");
        }
        const uint8_t *payload = tail + off;
        if (key <= 2u) {
            if (!ampk_valid_utf8(payload, len)) return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid UTF-8 in META tail");
        } else {
            if ((len & 3u) != 0u || vocab == 0u) return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid token-id array in META tail");
            for (uint32_t j = 0; j < len; j += 4u) {
                if (ampk_le32(payload + j) >= vocab) return ampk_set_err(e, AMPK_ERR_FORMAT, "META tail token id >= vocab");
            }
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
    if (ampk_validate_tensors(m->tensors_sec, ten_sz, &m->pi, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "TENSORS validation failed");
    }
    if (ampk_validate_plan_full(m->plan_sec, plan_sz, m->memplan_sec, mp_sz, m->tensors_sec, ten_sz,
                                &m->pi, r1 + m->lay.plan_work_off, (size_t)m->lay.plan_work_size, &diag) != AMPK_OK) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "PLAN/MEMPLAN validation failed");
    }
    if (m->pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        uint64_t tok_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TOKENIZER]].size;
        int rc = ampk_validate_tokenizer(&m->pi, r1 + m->lay.tok_off, tok_sz, r1 + m->lay.rank_bmp_off,
                                         m->lay.rank_bmp_size, r1 + m->lay.trie_off, m->lay.trie_size, &m->tok, e);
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
