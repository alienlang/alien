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
static int32_t g_out[AMPK_TOKENIZER_INPUT_CAP];
static uint8_t g_big[AMPK_TOKENIZER_INPUT_CAP + 2u];
static uint8_t g_exp_bytes[AMPK_TOKENIZER_INPUT_CAP];
static int32_t g_ov[2];
static ampk_model g_model;
static ampk_err g_err;
static int32_t g_out_n;
static const uint8_t *g_tb_p;
static size_t g_tb_l;
static void *g_file_p;

void *tk_buf(int32_t id);
int64_t tk_read_file(const char *path);
int32_t tk_setup_model(uint32_t fam, uint32_t vocab, uint32_t merges, uint32_t sp_bytes,
                       const void *tok_sec, uint32_t tok_len, int32_t expect_valid);
const char *tk_err_msg(void);
int32_t tk_tokenize(const void *text, uint32_t tlen, uint32_t flags, void *out, int32_t cap);
int32_t tk_token_bytes(int32_t tok_id);
int32_t tk_info(int32_t field);
int32_t tk_byte_tok(int32_t b);
int32_t tk_has_interpose(void);
void tk_ip_arm(int32_t on);
uint64_t tk_ip_total(void);
int32_t tk_is_32bit(void);

void *tk_buf(int32_t id) {
    if (id == 0) return g_out;
    if (id == 1) return g_big;
    if (id == 2) return g_exp_bytes;
    if (id == 3) return g_ov;
    if (id == 4) return &g_out_n;
    if (id == 5) return (void *)g_tb_p;
    if (id == 6) return (void *)(uintptr_t)g_tb_l;
    if (id == 7) return g_file_p;
    if (id == 8) return (void *)g_model.tok.trie;
    return NULL;
}
int64_t tk_read_file(const char *path) {
    char *p = NULL; long n = hx_read_file(path, &p); g_file_p = p; return (int64_t)n;
}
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
int32_t tk_tokenize(const void *text, uint32_t tlen, uint32_t flags, void *out, int32_t cap) {
    g_err = (ampk_err){0, NULL};
    return ampk_tokenize(&g_model, (const uint8_t *)text, (size_t)tlen, flags, (int32_t *)out, cap, &g_out_n, &g_err);
}
int32_t tk_token_bytes(int32_t tok_id) {
    g_tb_p = NULL; g_tb_l = 0u;
    return ampk_token_bytes(&g_model, tok_id, &g_tb_p, &g_tb_l);
}
int32_t tk_info(int32_t field) {
    if (field == 0) return (int32_t)g_model.tok.family;
    if (field == 1) return (int32_t)g_model.tok.has_user_defined;
    if (field == 2) return (int32_t)g_model.tok.trie_nodes;
    if (field == 3) return (int32_t)g_tb_l;
    return 0;
}
int32_t tk_byte_tok(int32_t b) { return g_model.tok.byte_tok[b & 255]; }
int32_t tk_has_interpose(void) {
#if defined(AMPK_HAVE_INTERPOSE)
    return 1;
#else
    return 0;
#endif
}
void tk_ip_arm(int32_t on) {
#if defined(AMPK_HAVE_INTERPOSE)
    ampk_interpose_arm(on);
#else
    (void)on;
#endif
}
uint64_t tk_ip_total(void) {
#if defined(AMPK_HAVE_INTERPOSE)
    uint64_t na = 0, nm = 0, nt = 0;
    return ampk_interpose_total(&na, &nm, &nt);
#else
    return 0u;
#endif
}
int32_t tk_is_32bit(void) { return ((size_t)0x40000001u > SIZE_MAX / sizeof(int32_t)) ? 1 : 0; }
