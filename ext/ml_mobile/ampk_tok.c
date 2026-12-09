/* AMPK tokenizer validation and token byte decoding (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.1,
 * 7.2, 7.8 and Appendix A.8). Freestanding C11, cold (-Os), zero heap allocations. */
#include "ampk_rt_internal.h"

static int bytes_lt(const uint8_t *a, uint32_t na, const uint8_t *b, uint32_t nb) {
    uint32_t m = na < nb ? na : nb;
    for (uint32_t i = 0; i < m; i++) {
        if (a[i] != b[i]) return a[i] < b[i];
    }
    return na < nb;
}

int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size,
                            uint8_t *rank_bmp, uint64_t rank_bmp_size, ampk_tok_info *out, ampk_err *e) {
    if (sec_size < 32u) return ampk_set_err(e, AMPK_ERR_FORMAT, "tokenizer section truncated");
    uint32_t fam = ampk_le32(sec + 0u), vocab = ampk_le32(sec + 4u);
    uint32_t merges = ampk_le32(sec + 8u), ranges = ampk_le32(sec + 12u);
    uint32_t blob_bytes = ampk_le32(sec + 16u), specials = ampk_le32(sec + 20u);
    uint32_t sp_bytes = ampk_le32(sec + 24u), res = ampk_le32(sec + 28u);
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND);
    uint32_t arch = ampk_meta32(pi, AMPK_M_ARCH);
    if (res != 0u || vocab != ampk_meta32(pi, AMPK_M_VOCAB) ||
        merges != ampk_meta32(pi, AMPK_M_MERGES) || sp_bytes != ampk_meta32(pi, AMPK_M_SPECIAL_BYTES) ||
        specials > 1024u) {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "tokenizer header mismatch");
    }
    if (kind == AMPK_KIND_TEXT) {
        uint32_t want_fam = (arch == AMPK_ARCH_LLAMA) ? 1u
                            : (arch == AMPK_ARCH_QWEN2 || arch == AMPK_ARCH_QWEN3) ? 2u
                            : (arch == AMPK_ARCH_SMOLLM2) ? 3u : 0u;
        if (want_fam == 0u || fam != want_fam) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "tokenizer family does not match text architecture");
        }
    } else if (kind == AMPK_KIND_WHISPER) {
        if (fam != 4u || merges != 0u || ranges != 0u) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "bad whisper tokenizer header");
        }
    } else {
        return ampk_set_err(e, AMPK_ERR_FORMAT, "tokenizer forbidden for this model kind");
    }
    uint64_t need = 32ull + 12ull * vocab + 4ull * specials + 16ull * merges + 12ull * ranges + blob_bytes;
    if (sec_size != need) return ampk_set_err(e, AMPK_ERR_FORMAT, "tokenizer exact length mismatch");

    uint64_t tok_off = 32u;
    uint64_t sp_idx_off = tok_off + 12ull * vocab;
    uint64_t merge_off = sp_idx_off + 4ull * specials;
    uint64_t range_off = merge_off + 16ull * merges;
    uint64_t blob_off = range_off + 12ull * ranges;
    const uint8_t *blob = sec + blob_off;

    uint32_t sp_cnt = 0u;
    uint64_t sp_sum = 0u;
    uint8_t byte_seen[256];
    AMPK_MEMSET(byte_seen, 0, sizeof(byte_seen));
    for (uint32_t i = 0; i < vocab; i++) {
        const uint8_t *te = sec + tok_off + 12ull * i;
        uint32_t toff = ampk_le32(te), tlen = ampk_le32(te + 4u), tfl = ampk_le32(te + 8u);
        if ((tfl & ~1u) != 0u || tlen > 256u || toff > blob_bytes || tlen > blob_bytes - toff) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "bad token entry");
        }
        if (tlen == 1u && tfl == 0u) byte_seen[blob[toff]] = 1u;
        if (tfl == 1u) {
            if (tlen == 0u) return ampk_set_err(e, AMPK_ERR_FORMAT, "empty special token");
            sp_cnt++;
            sp_sum += tlen;
        }
    }
    if (sp_cnt != specials || sp_sum != sp_bytes) return ampk_set_err(e, AMPK_ERR_FORMAT, "special token count/bytes mismatch");
    if (fam <= 3u) {
        for (uint32_t b = 0; b < 256u; b++) {
            if (!byte_seen[b]) return ampk_set_err(e, AMPK_ERR_FORMAT, "missing single-byte token");
        }
    }

    const uint8_t *prev_sp = NULL;
    uint32_t prev_sp_len = 0u;
    for (uint32_t i = 0; i < specials; i++) {
        uint32_t sid = ampk_le32(sec + sp_idx_off + 4ull * i);
        if (sid >= vocab) return ampk_set_err(e, AMPK_ERR_FORMAT, "special index out of range");
        const uint8_t *te = sec + tok_off + 12ull * sid;
        if (ampk_le32(te + 8u) != 1u) return ampk_set_err(e, AMPK_ERR_FORMAT, "special index names non-special token");
        const uint8_t *sp = blob + ampk_le32(te);
        uint32_t slen = ampk_le32(te + 4u);
        if (prev_sp && !bytes_lt(prev_sp, prev_sp_len, sp, slen)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "special index not strictly sorted");
        }
        prev_sp = sp;
        prev_sp_len = slen;
    }

    if (merges > 0u) {
        if (!rank_bmp || rank_bmp_size < ((uint64_t)merges + 7u) / 8u) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "rank bitmap too small");
        }
        AMPK_MEMSET(rank_bmp, 0, (size_t)(((uint64_t)merges + 7u) / 8u));
        uint64_t prev_key = 0u;
        for (uint32_t i = 0; i < merges; i++) {
            const uint8_t *me = sec + merge_off + 16ull * i;
            uint32_t l = ampk_le32(me), r = ampk_le32(me + 4u), dst = ampk_le32(me + 8u), rk = ampk_le32(me + 12u);
            if (l >= vocab || r >= vocab || dst >= vocab || rk >= merges) {
                return ampk_set_err(e, AMPK_ERR_FORMAT, "merge entry out of range");
            }
            uint64_t key = ((uint64_t)l << 32) | r;
            if (i > 0u && key <= prev_key) return ampk_set_err(e, AMPK_ERR_FORMAT, "merge table not strictly sorted");
            prev_key = key;
            if ((rank_bmp[rk >> 3] >> (rk & 7u)) & 1u) return ampk_set_err(e, AMPK_ERR_FORMAT, "duplicate merge rank");
            rank_bmp[rk >> 3] |= (uint8_t)(1u << (rk & 7u));
            const uint8_t *tl = sec + tok_off + 12ull * l, *tr = sec + tok_off + 12ull * r, *td = sec + tok_off + 12ull * dst;
            uint32_t ll = ampk_le32(tl + 4u), rl = ampk_le32(tr + 4u), dl = ampk_le32(td + 4u);
            if (dl != ll + rl) return ampk_set_err(e, AMPK_ERR_FORMAT, "merge length mismatch");
            const uint8_t *bl = blob + ampk_le32(tl), *br = blob + ampk_le32(tr), *bd = blob + ampk_le32(td);
            for (uint32_t j = 0; j < ll; j++) if (bd[j] != bl[j]) return ampk_set_err(e, AMPK_ERR_FORMAT, "merge concat mismatch");
            for (uint32_t j = 0; j < rl; j++) if (bd[ll + j] != br[j]) return ampk_set_err(e, AMPK_ERR_FORMAT, "merge concat mismatch");
        }
    }

    uint32_t prev_last = 0u;
    for (uint32_t i = 0; i < ranges; i++) {
        const uint8_t *re = sec + range_off + 12ull * i;
        uint32_t f = ampk_le32(re), l = ampk_le32(re + 4u);
        if (f > l || l > 0x10FFFFu || (i > 0u && f <= prev_last)) {
            return ampk_set_err(e, AMPK_ERR_FORMAT, "invalid unicode range");
        }
        prev_last = l;
    }

    out->sec = sec;
    out->sec_size = sec_size;
    out->family = fam;
    out->vocab = vocab;
    out->merges = merges;
    out->ranges = ranges;
    out->blob_bytes = blob_bytes;
    out->specials = specials;
    out->special_bytes = sp_bytes;
    out->tok_tab_off = tok_off;
    out->blob_off = blob_off;
    return AMPK_OK;
}

int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len) {
    if (!m || !bytes || !len) return AMPK_ERR_ARG;
    if (!m->has_tok) return AMPK_ERR_UNSUPPORTED;
    if (token < 0 || (uint32_t)token >= m->tok.vocab) return AMPK_ERR_ARG;
    const uint8_t *te = m->tok.sec + m->tok.tok_tab_off + 12ull * (uint32_t)token;
    uint32_t toff = ampk_le32(te);
    uint32_t tlen = ampk_le32(te + 4u);
    *bytes = m->tok.sec + m->tok.blob_off + toff;
    *len = (size_t)tlen;
    return AMPK_OK;
}

int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags,
                  int32_t *out, int32_t cap, int32_t *out_n, ampk_err *e) {
    (void)text; (void)len; (void)flags; (void)out; (void)cap; (void)out_n;
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "BPE encode lands in Wave 2");
}
