/* AMPK tokenizer C ABI: pointer fields and error text. Validation, vocabulary index, piece scan, special tokens and BPE
 * are the Typed Alien-S leaves of tok_native.o, which share ampk_tok_info as their context record. Cold (-Oz). */
#include "ampk_rt_internal.h"
enum { AMPK_ROLE_TOKENIZER_SCRATCH = 12, AMPK_TOKENIZER_SCRATCH_BYTES = 1572864 }; /* 24 bytes for each of up to 65536 input bytes */
AMPK_INTERNAL int64_t /* A slice is a base and a length. */
    ampk_view_tokenize_args(uint64_t text, uint64_t size, int64_t flags, uint64_t out, int64_t cap, int64_t family, int64_t ranges, uint64_t address_max),
    ampk_tok_e9_validate(AMPK_RO /* META */, AMPK_RO /* section */, AMPK_RW /* rank bitmap */, AMPK_RW /* trie */, AMPK_RW /* context */),
    ampk_tok_e9_token_span(AMPK_RO /* context */, AMPK_RO /* section */, int64_t token),
    ampk_tok_e9_build_vocab_idx(AMPK_RO /* section */, AMPK_RW /* context */, AMPK_RW /* index */, AMPK_RW /* stack */),
    ampk_tok_s_encode(AMPK_RO /* context */, AMPK_RO /* section */, AMPK_RO /* trie */, AMPK_RO /* index */, AMPK_RW /* scratch */, AMPK_RO /* text */, AMPK_RW /* out */, int64_t flags);

static int ampk_set_listed_err(ampk_err *e, int code, const char *list, int64_t i) { /* message i of a NUL-separated list */
    while (i-- > 0) while (*list++) {}
    return ampk_set_err(e, code, list);
}
int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size, uint8_t *rank_bmp, uint64_t rank_bmp_size,
                            uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e) {
    static const char errors[] =
        "tokenizer section truncated\0tokenizer header mismatch\0tokenizer family mismatch\0bad whisper tokenizer\0"
        "tokenizer forbidden for this model kind\0tokenizer exact length mismatch\0bad token entry\0empty special token\0"
        "special count/bytes mismatch\0missing single-byte token\0special index out of range\0special index non-special\0"
        "special index not strictly sorted\0rank bitmap too small\0merge entry out of range\0merge table not strictly sorted\0"
        "duplicate merge rank\0merge references special token\0merge length mismatch\0merge concat mismatch\0"
        "invalid unicode range\0trie memory too small\0trie overflow";
    int64_t rc = ampk_tok_e9_validate(pi ? pi->meta : NULL, AMPK_META_PREFIX_BYTES, sec, (int64_t)sec_size, rank_bmp,
                                      (int64_t)rank_bmp_size, trie_mem, (int64_t)trie_size, out, sizeof *out);
    if (rc) return ampk_set_listed_err(e, AMPK_ERR_FORMAT, errors, rc - 1);
    out->sec = sec;
    out->trie = out->trie_nodes ? trie_mem : NULL;
    return AMPK_OK;
}

int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len) {
    if (!m || !bytes || !len) return AMPK_ERR_ARG;
    if (!m->has_tok) return AMPK_ERR_UNSUPPORTED;
    int64_t span = ampk_tok_e9_token_span(&m->tok, sizeof m->tok, m->tok.sec, (int64_t)m->tok.sec_size, token);
    if (span < 0) return AMPK_ERR_ARG;
    *bytes = m->tok.sec + (uint32_t)span;
    *len = (size_t)(span >> 32);
    return AMPK_OK;
}

void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz) {
    uint32_t stack[96];
    if (tok) tok->vocab_idx = ampk_tok_e9_build_vocab_idx(tok->sec, (int64_t)tok->sec_size, tok, sizeof *tok, buf, (int64_t)buf_sz, stack, sizeof stack) < 0
                                  ? NULL : (const uint32_t *)(const void *)buf;
}

int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags, int32_t *out, int32_t cap, int32_t *out_n, ampk_err *e) {
    static const char errors[] = "unknown tokenize flags\0null text\0invalid output buffer\0model lacks an encoding tokenizer\0"
        "tokenize input exceeds 65536 bytes\0tokenize output capacity overflow\0tokenize text and out buffers overlap";
    if (!m || !out_n) return ampk_set_err(e, AMPK_ERR_ARG, "null model or out_n");
    const ampk_tok_info *t = &m->tok;
    int64_t rc = ampk_view_tokenize_args((uintptr_t)text, len, flags, (uintptr_t)out, cap, m->has_tok ? t->family : 0u, t->ranges, UINTPTR_MAX);
    if (rc) return ampk_set_listed_err(e, rc == 4 ? AMPK_ERR_UNSUPPORTED : AMPK_ERR_ARG, errors, rc - 1);
    uint8_t *scratch = m->role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH];
    if (!scratch || m->role_size[AMPK_ROLE_TOKENIZER_SCRATCH] < AMPK_TOKENIZER_SCRATCH_BYTES)
        return ampk_set_err(e, AMPK_ERR_BACKEND, "tokenizer scratch unavailable");
    int64_t n = ampk_tok_s_encode(t, sizeof *t, t->sec, (int64_t)t->sec_size, t->trie, 16ll * t->trie_nodes, t->vocab_idx, 4ll * t->vocab_idx_len,
                                  scratch, AMPK_TOKENIZER_SCRATCH_BYTES, text, (int64_t)len, out, 4ll * cap, flags);
    if (n < 0) return ampk_set_err(e, AMPK_ERR_ARG, "tokenize output buffer too small");
    *out_n = (int32_t)n;
    return AMPK_OK;
}
