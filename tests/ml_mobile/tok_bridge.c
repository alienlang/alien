/* Minimal C11 static-slab & ampk_tok bridge for Pure-Alien tokenizer harness (rt_tok_core.aln)
 * across hosted x86-64, --wrap zero-alloc, freestanding AArch64, and Wasm32. */
#include "ampk_rt_internal.h"
#include "harness_io.h"

_Static_assert(sizeof(ampk_trie_node) == 16u && offsetof(ampk_trie_node, first_child) == 0u &&
               offsetof(ampk_trie_node, child_count) == 4u && offsetof(ampk_trie_node, token_id) == 8u &&
               offsetof(ampk_trie_node, edge_byte) == 12u && offsetof(ampk_trie_node, tok_flags) == 13u,
               "ampk_trie_node 16-byte ABI pin");

#if defined(AMPK_HAVE_INTERPOSE)
void ampk_interpose_arm(int on);
uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

static uint8_t g_meta[AMPK_META_PREFIX_BYTES];
static uint8_t g_rank_bmp[16384u];
static ampk_trie_node g_trie[32768u];
static uint32_t g_vocab_idx[8192u];
static _Alignas(16) uint8_t g_scratch[AMPK_TOKENIZER_SCRATCH_BYTES];
static ampk_model g_model;
static ampk_err g_err;

int32_t tk_setup_model(uint32_t fam, uint32_t vocab, uint32_t merges, uint32_t sp_bytes,
                       const void *tok_sec, uint32_t tok_len, int32_t expect_valid);
const char *tk_err_msg(void);
int32_t tk_tokenize(const void *text, uint32_t tlen, uint32_t flags, void *out, int32_t cap, void *out_n);
const void *tk_token_bytes(int32_t tok_id, void *out_len4, void *out_rc4);
const void *tk_trie_ptr(void);
int32_t tk_info(int32_t field);
int64_t tk_ip_ctrl(int32_t op);

int32_t tk_setup_model(uint32_t fam, uint32_t vocab, uint32_t merges, uint32_t sp_bytes,
                       const void *tok_sec, uint32_t tok_len, int32_t expect_valid) {
    AMPK_MEMSET(&g_model, 0, sizeof(g_model));
    AMPK_MEMSET(g_meta, 0, sizeof(g_meta));
    uint32_t kind = (fam == 4u) ? AMPK_KIND_WHISPER : AMPK_KIND_TEXT;
    uint32_t arch = (fam == 1u) ? AMPK_ARCH_LLAMA : (fam == 2u) ? AMPK_ARCH_QWEN2
                    : (fam == 3u) ? AMPK_ARCH_SMOLLM2 : AMPK_ARCH_WHISPER;
    ampk_store_u32(g_meta + AMPK_M_MODEL_KIND, kind);
    ampk_store_u32(g_meta + AMPK_M_ARCH, arch);
    ampk_store_u32(g_meta + AMPK_M_VOCAB, vocab);
    ampk_store_u32(g_meta + AMPK_M_MERGES, merges);
    ampk_store_u32(g_meta + AMPK_M_SPECIAL_BYTES, sp_bytes);
    g_model.pi.meta = g_meta;
    g_err = (ampk_err){0, NULL};
    int rc = ampk_validate_tokenizer(&g_model.pi, (const uint8_t *)tok_sec, tok_len, g_rank_bmp, sizeof(g_rank_bmp),
                                     (uint8_t *)(void *)g_trie, sizeof(g_trie), &g_model.tok, &g_err);
    if (!expect_valid) return (rc == AMPK_OK) ? 1 : 0;
    if (rc != AMPK_OK) return 2;
    ampk_tok_build_vocab_idx(&g_model.tok, (uint8_t *)(void *)g_vocab_idx, sizeof(g_vocab_idx));
    if (fam == 1u && merges > 0u && !g_model.tok.vocab_idx) return 3;
    g_model.has_tok = 1u;
    g_model.role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH] = g_scratch;
    g_model.role_size[AMPK_ROLE_TOKENIZER_SCRATCH] = sizeof(g_scratch);
    return 0;
}
const char *tk_err_msg(void) { return g_err.message ? g_err.message : ""; }
int32_t tk_tokenize(const void *text, uint32_t tlen, uint32_t flags, void *out, int32_t cap, void *out_n) {
    g_err = (ampk_err){0, NULL};
    return ampk_tokenize(&g_model, (const uint8_t *)text, (size_t)tlen, flags,
                         (int32_t *)out, cap, (int32_t *)out_n, &g_err);
}
const void *tk_token_bytes(int32_t tok_id, void *out_len4, void *out_rc4) {
    const uint8_t *p = NULL; size_t l = 0u;
    *(int32_t *)out_rc4 = (int32_t)ampk_token_bytes(&g_model, tok_id, &p, &l);
    *(uint32_t *)out_len4 = (uint32_t)l;
    return p;
}
const void *tk_trie_ptr(void) { return g_model.tok.trie; }
int32_t tk_info(int32_t field) {
    if (field >= 16) return g_model.tok.byte_tok[(field - 16) & 255];
    if (field == 0) return (int32_t)g_model.tok.family;
    if (field == 1) return (int32_t)g_model.tok.has_user_defined;
    return (int32_t)g_model.tok.trie_nodes;
}
int64_t tk_ip_ctrl(int32_t op) {
#if defined(AMPK_HAVE_INTERPOSE)
    if (op == 0) return 1;
    if (op == 1 || op == 2) { ampk_interpose_arm(op == 1 ? 1 : 0); return 0; }
    uint64_t na = 0, nm = 0, nt = 0;
    return (int64_t)ampk_interpose_total(&na, &nm, &nt);
#else
    (void)op; return 0;
#endif
}
