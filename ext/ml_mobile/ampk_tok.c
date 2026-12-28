/* AMPK tokenizer validation, Region-1 trie, Lean-verified piece scanning, bounded-heap BPE & decode.
 * Thin target-independent C11 wrapper over Typed Alien-S leaves (ampk_view_s.aln + ml_mobile_tok_native.aln). Cold (-Os). */
#include "ampk_rt_internal.h"
#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_TOK_NOINLINE static __attribute__((noinline))
#else
#define AMPK_TOK_NOINLINE static
#endif

/* Target-independent fixed-width ABI descriptor (zero pointers, identical on LP64 and ILP32/Wasm32). */
typedef struct {
    uint64_t tok_tab_off, merge_off, range_off, blob_off;
    uint32_t family, vocab, merges, ranges;
    uint32_t blob_bytes, specials, special_bytes;
    uint32_t trie_nodes, has_user_defined, vocab_idx_len;
    uint32_t flags, out_cap;
} ampk_tok_e9_desc;

_Static_assert(sizeof(ampk_tok_e9_desc) == 80u && offsetof(ampk_tok_e9_desc, family) == 32u &&
               offsetof(ampk_tok_e9_desc, trie_nodes) == 60u && offsetof(ampk_tok_e9_desc, flags) == 72u &&
               offsetof(ampk_tok_e9_desc, out_cap) == 76u, "ampk_tok_e9_desc ABI layout mismatch");
_Static_assert(sizeof(ampk_trie_node) == 16u && sizeof(((ampk_tok_info *)0)->byte_tok) == 1024u &&
               AMPK_TOKENIZER_INPUT_CAP == 65536u && AMPK_TOKENIZER_SCRATCH_BYTES == 1572864u &&
               AMPK_META_PREFIX_BYTES == 512u && AMPK_TOK_PARSE_SPECIAL == 1u &&
               SIZE_MAX == UINTPTR_MAX, "tokenizer ABI constant mismatch");

/* Section 7.8. Lean-verified pre-tokenizer piece scanner in ampk_view_s.aln (hidden definition). */
AMPK_INTERNAL int64_t ampk_view_piece(const uint8_t *s_base, int64_t s_len, const uint8_t *r_base,
                                      int64_t r_len, int64_t family);
AMPK_INTERNAL int64_t ampk_view_tokenize_args(uint64_t text, uint64_t size, int64_t flags, uint64_t out,
                                            int64_t cap, int64_t family, int64_t ranges, uint64_t address_max);
/* Validation, vocab index, trie scan and BPE leaves in ml_mobile_tok_native.aln (hidden definitions). */
int64_t ampk_tok_e9_validate(const uint8_t *meta, int64_t meta_len, const uint8_t *sec, int64_t sec_len,
                             uint8_t *rank_bmp, int64_t rank_bmp_len, uint8_t *trie_mem, int64_t trie_len,
                             uint8_t *desc, int64_t desc_len, uint8_t *byte_tok, int64_t byte_tok_len);
int64_t ampk_tok_e9_token_span(const uint8_t *sec, int64_t sec_len, int64_t tab_off, int64_t blob_off,
                               int64_t vocab, int64_t token);
int64_t ampk_tok_e9_build_vocab_idx(const uint8_t *sec, int64_t sec_len, const uint8_t *desc, int64_t desc_len,
                                    uint8_t *buf, int64_t buf_len, uint8_t *stk, int64_t stk_len);
int64_t ampk_tok_e9_tokenize(const uint8_t *sec, int64_t sec_len, const uint8_t *trie, int64_t trie_len,
                             const uint8_t *vidx, int64_t vidx_len, uint8_t *desc, int64_t desc_len,
                             const uint8_t *btok, int64_t btok_len, uint8_t *scratch, int64_t scratch_len,
                             const uint8_t *text, int64_t text_len, uint8_t *out, int64_t out_len);

AMPK_TOK_NOINLINE int tok_err(ampk_err *e, int code, const char *msg) { return ampk_set_err(e, code, msg); }
#define tok_arg(e, m) tok_err((e), AMPK_ERR_ARG, (m))

static void tok_pack_desc(const ampk_tok_info *t, ampk_tok_e9_desc *d) {
    *d = (ampk_tok_e9_desc){
        t->tok_tab_off, t->merge_off, t->range_off, t->blob_off,
        t->family, t->vocab, t->merges, t->ranges, t->blob_bytes, t->specials, t->special_bytes,
        t->trie_nodes, t->has_user_defined, t->vocab_idx_len, 0u, 0u
    };
}

int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size, uint8_t *rank_bmp,
                            uint64_t rank_bmp_size, uint8_t *trie_mem, uint64_t trie_size,
                            ampk_tok_info *out, ampk_err *e) {
    static const char *const k_msg[24] = {
        "", "tokenizer section truncated", "tokenizer header mismatch", "tokenizer family mismatch",
        "bad whisper tokenizer", "tokenizer forbidden for this model kind", "tokenizer exact length mismatch",
        "bad token entry", "empty special token", "special count/bytes mismatch", "missing single-byte token",
        "special index out of range", "special index non-special", "special index not strictly sorted",
        "rank bitmap too small", "merge entry out of range", "merge table not strictly sorted",
        "duplicate merge rank", "merge references special token", "merge length mismatch",
        "merge concat mismatch", "invalid unicode range", "trie memory too small", "trie overflow"
    };
    ampk_tok_e9_desc d = {0};
    int64_t rc = ampk_tok_e9_validate(pi ? pi->meta : NULL, (int64_t)AMPK_META_PREFIX_BYTES,
                                      sec, (int64_t)sec_size, rank_bmp, (int64_t)rank_bmp_size,
                                      trie_mem, (int64_t)trie_size, (uint8_t *)(void *)&d, (int64_t)sizeof(d),
                                      (uint8_t *)(void *)out->byte_tok, (int64_t)sizeof(out->byte_tok));
    if (rc != 0) return tok_err(e, AMPK_ERR_FORMAT, (rc > 0 && rc < 24) ? k_msg[rc] : "bad tokenizer");
    out->sec = sec; out->sec_size = sec_size; out->family = d.family; out->vocab = d.vocab; out->merges = d.merges;
    out->ranges = d.ranges; out->blob_bytes = d.blob_bytes; out->specials = d.specials;
    out->special_bytes = d.special_bytes; out->has_user_defined = d.has_user_defined;
    out->tok_tab_off = d.tok_tab_off; out->merge_off = d.merge_off;
    out->range_off = d.range_off; out->blob_off = d.blob_off;
    out->trie = d.trie_nodes ? (const ampk_trie_node *)(const void *)trie_mem : NULL;
    out->trie_nodes = d.trie_nodes;
    return AMPK_OK;
}

int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len) {
    if (!m || !bytes || !len) return AMPK_ERR_ARG;
    if (!m->has_tok) return AMPK_ERR_UNSUPPORTED;
    int64_t r = ampk_tok_e9_token_span(m->tok.sec, (int64_t)m->tok.sec_size, (int64_t)m->tok.tok_tab_off,
                                       (int64_t)m->tok.blob_off, (int64_t)m->tok.vocab, (int64_t)token);
    if (r < 0) return AMPK_ERR_ARG;
    *bytes = m->tok.sec + ((uint64_t)r & 0xFFFFFFFFu);
    *len = (size_t)((uint64_t)r >> 32);
    return AMPK_OK;
}

void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz) {
    if (!tok) return;
    tok->vocab_idx = NULL; tok->vocab_idx_len = 0u;
    if (!buf) return;
    ampk_tok_e9_desc d;
    uint32_t stk[96];
    tok_pack_desc(tok, &d);
    int64_t n = ampk_tok_e9_build_vocab_idx(tok->sec, (int64_t)tok->sec_size, (const uint8_t *)(const void *)&d,
                                            (int64_t)sizeof(d), buf, (int64_t)buf_sz,
                                            (uint8_t *)(void *)stk, (int64_t)sizeof(stk));
    if (n >= 0) { tok->vocab_idx = (const uint32_t *)(const void *)buf; tok->vocab_idx_len = (uint32_t)n; }
}

static int encode_literal_span(const ampk_tok_info *tok, ampk_tok_e9_desc *d, uint8_t *scratch,
                               const uint8_t *s, size_t start, size_t end,
                               int32_t *out, int32_t cap, int32_t *out_cnt) {
    for (size_t pos = start; pos < end;) {
        int64_t n = ampk_view_piece(s + pos, (int64_t)(end - pos), tok->sec + tok->range_off,
                                    12ll * (int64_t)tok->ranges, (int64_t)tok->family);
        if (n <= 0 || (uint64_t)n > end - pos) return AMPK_ERR_ARG;
        uint32_t rem = (uint32_t)(cap - *out_cnt);
        d->flags = out ? 2u : 0u;
        d->out_cap = rem;
        uint8_t *dst = out ? (uint8_t *)(void *)(out + *out_cnt) : NULL;
        int64_t dst_len = out ? (int64_t)((uint64_t)rem * 4u) : 0;
        int64_t w = ampk_tok_e9_tokenize(
            tok->sec, (int64_t)tok->sec_size, NULL, 0,
            (const uint8_t *)(const void *)tok->vocab_idx, (int64_t)tok->vocab_idx_len * 4,
            (uint8_t *)(void *)d, (int64_t)sizeof(*d),
            (const uint8_t *)(const void *)tok->byte_tok, (int64_t)sizeof(tok->byte_tok),
            scratch, (int64_t)AMPK_TOKENIZER_SCRATCH_BYTES, s + pos, n, dst, dst_len);
        if (w < 0 || w > (int64_t)rem) return AMPK_ERR_ARG;
        *out_cnt += (int32_t)w;
        pos += (size_t)n;
    }
    return AMPK_OK;
}

static int tokenize_pass(const ampk_tok_info *tok, ampk_tok_e9_desc *d, uint8_t *scratch, const uint8_t *text,
                         size_t len, uint32_t parse_sp, int32_t *out, int32_t cap, int32_t *out_cnt) {
    int32_t cnt = 0;
    int rc = AMPK_OK;
    if (!parse_sp && !tok->has_user_defined) {
        rc = encode_literal_span(tok, d, scratch, text, 0u, len, out, cap, &cnt);
    } else {
        for (size_t lit = 0u; lit < len;) {
            d->flags = 4u | parse_sp;
            d->out_cap = 0u;
            int64_t m = ampk_tok_e9_tokenize(
                tok->sec, (int64_t)tok->sec_size,
                (const uint8_t *)(const void *)tok->trie, (int64_t)tok->trie_nodes * 16,
                NULL, 0, (uint8_t *)(void *)d, (int64_t)sizeof(*d),
                NULL, 0, NULL, 0, text + lit, (int64_t)(len - lit), NULL, 0);
            if (m < 0) {
                rc = encode_literal_span(tok, d, scratch, text, lit, len, out, cap, &cnt);
                break;
            }
            size_t rel = (size_t)d->out_cap;
            size_t sp_len = (size_t)((uint64_t)m >> 32);
            int32_t sp_tok = (int32_t)((uint64_t)m & 0xFFFFFFFFu);
            if (rel > len - lit || sp_len == 0u || sp_len > (len - lit) - rel) return AMPK_ERR_ARG;
            if (rel > 0u &&
                (rc = encode_literal_span(tok, d, scratch, text, lit, lit + rel, out, cap, &cnt)) != AMPK_OK)
                return rc;
            if (cnt >= cap) return AMPK_ERR_ARG;
            if (out) out[cnt] = sp_tok;
            cnt++;
            lit += rel + sp_len;
        }
    }
    if (rc == AMPK_OK) *out_cnt = cnt;
    return rc;
}

int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags, int32_t *out, int32_t cap,
                  int32_t *out_n, ampk_err *e) {
    static const char errors[] =
        "unknown tokenize flags\0" "null text\0" "invalid output buffer\0"
        "model lacks an encoding tokenizer\0" "tokenize input exceeds 65536 bytes\0"
        "tokenize output capacity overflow\0" "tokenize text and out buffers overlap";
    if (!m || !out_n) return tok_arg(e, "null model or out_n");
    int64_t rc = ampk_view_tokenize_args((uintptr_t)text, len, flags, (uintptr_t)out, cap,
                                       m->has_tok ? m->tok.family : 0u, m->tok.ranges, UINTPTR_MAX);
    if (rc) {
        const char *message = errors;
        for (int64_t i = 1; i < rc; ++i) while (*message++) {}
        return tok_err(e, rc == 4 ? AMPK_ERR_UNSUPPORTED : AMPK_ERR_ARG, message);
    }
    uint8_t *scratch = m->role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH];
    if (!scratch || m->role_size[AMPK_ROLE_TOKENIZER_SCRATCH] < AMPK_TOKENIZER_SCRATCH_BYTES)
        return tok_err(e, AMPK_ERR_BACKEND, "tokenizer scratch unavailable");
    if (!len) { *out_n = 0; return AMPK_OK; }
    uint32_t parse_sp = (((flags & AMPK_TOK_PARSE_SPECIAL) != 0u) && (m->tok.specials > 0u)) ? 1u : 0u;
    ampk_tok_e9_desc d;
    tok_pack_desc(&m->tok, &d);
    int32_t cnt = 0;
    if (((size_t)cap < len && tokenize_pass(&m->tok, &d, scratch, text, len, parse_sp, NULL, cap, &cnt) != AMPK_OK) ||
        tokenize_pass(&m->tok, &d, scratch, text, len, parse_sp, out, cap, &cnt) != AMPK_OK)
        return tok_arg(e, "tokenize output buffer too small");
    *out_n = cnt;
    return AMPK_OK;
}
#if defined(__clang__)
#pragma clang attribute pop
#endif
