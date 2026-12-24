/* Minimal C11 static-slab & ampk_tok bridge for Pure-Alien tokenizer harness (rt_tok_core.aln)
 * across hosted x86-64, --wrap zero-alloc, freestanding AArch64, and Wasm32. */
#include "ampk_rt_internal.h"
#include "harness_io.h"

_Static_assert(sizeof(ampk_trie_node) == 16u && offsetof(ampk_trie_node, first_child) == 0u &&
               offsetof(ampk_trie_node, child_count) == 4u && offsetof(ampk_trie_node, token_id) == 8u &&
               offsetof(ampk_trie_node, edge_byte) == 12u && offsetof(ampk_trie_node, tok_flags) == 13u,
               "ampk_trie_node 16-byte ABI pin");

_Static_assert(AMPK_M_MODEL_KIND == 0 && AMPK_M_ARCH == 4 && AMPK_M_VOCAB == 64 &&
               AMPK_M_MERGES == 164 && AMPK_M_SPECIAL_BYTES == 168 && AMPK_META_PREFIX_BYTES >= 172 &&
               AMPK_KIND_TEXT == 1 && AMPK_KIND_WHISPER == 2 && AMPK_ARCH_LLAMA == 1 && AMPK_ARCH_QWEN2 == 2 &&
               AMPK_ARCH_SMOLLM2 == 4 && AMPK_ARCH_WHISPER == 5 && AMPK_OK == 0, "tokenizer META ABI pin");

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

void *tk_reset_meta(void);
int32_t tk_validate(const void *tok_sec, uint32_t tok_len);
int32_t tk_bind(void);
const char *tk_err_msg(void);
int32_t tk_tokenize(const void *text, uint32_t tlen, uint32_t flags, void *out, int32_t cap, void *out_n);
const void *tk_token_bytes(int32_t tok_id, void *out_len4, void *out_rc4);
const void *tk_trie_ptr(void);
int32_t tk_info(int32_t field);
int64_t tk_ip_ctrl(int32_t op);

void *tk_reset_meta(void) {
    AMPK_MEMSET(&g_model, 0, sizeof(g_model));
    AMPK_MEMSET(g_meta, 0, sizeof(g_meta));
    g_model.pi.meta = g_meta;
    g_err = (ampk_err){0, NULL};
    return g_meta;
}
int32_t tk_validate(const void *tok_sec, uint32_t tok_len) {
    return ampk_validate_tokenizer(&g_model.pi, tok_sec, tok_len, g_rank_bmp, sizeof(g_rank_bmp),
                                   (uint8_t *)(void *)g_trie, sizeof(g_trie), &g_model.tok, &g_err);
}
int32_t tk_bind(void) {
    ampk_tok_build_vocab_idx(&g_model.tok, (uint8_t *)(void *)g_vocab_idx, sizeof(g_vocab_idx));
    g_model.has_tok = 1u;
    g_model.role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH] = g_scratch;
    g_model.role_size[AMPK_ROLE_TOKENIZER_SCRATCH] = sizeof(g_scratch);
    return g_model.tok.vocab_idx != NULL;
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
