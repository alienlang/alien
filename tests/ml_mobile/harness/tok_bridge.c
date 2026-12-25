/* C11 ABI pins and the allocation-probe fallback for the Pure-Alien tokenizer harness (rt_tok_core.aln)
 * across hosted x86-64, --wrap zero-alloc, freestanding AArch64, and Wasm32. */
#include "ampk_rt_internal.h"
#include "harness_io.h"

_Static_assert(sizeof(ampk_trie_node) == 16u && offsetof(ampk_trie_node, first_child) == 0u &&
               offsetof(ampk_trie_node, child_count) == 4u && offsetof(ampk_trie_node, token_id) == 8u &&
               offsetof(ampk_trie_node, edge_byte) == 12u && offsetof(ampk_trie_node, tok_flags) == 13u,
               "ampk_trie_node 16-byte ABI pin");
_Static_assert(AMPK_M_MODEL_KIND == 0 && AMPK_M_ARCH == 4 && AMPK_M_VOCAB == 64 &&
               AMPK_M_MERGES == 164 && AMPK_M_SPECIAL_BYTES == 168 && AMPK_META_PREFIX_BYTES == 512u &&
               AMPK_KIND_TEXT == 1 && AMPK_KIND_WHISPER == 2 && AMPK_ARCH_LLAMA == 1 && AMPK_ARCH_QWEN2 == 2 &&
               AMPK_ARCH_SMOLLM2 == 4 && AMPK_ARCH_WHISPER == 5 && AMPK_OK == 0, "tokenizer META ABI pin");
#define FIELD(T, f, off, n) (offsetof(T, f) == (off) && sizeof(((T *)0)->f) == (n))
#define MODEL(f, off, n) FIELD(ampk_model, f, off, n)
_Static_assert(MODEL(has_tok, 24, 4) && MODEL(pi, 104, 576) && MODEL(tok.family, 992, 4) &&
               AMPK_ROLE_TOKENIZER_SCRATCH == 12 && AMPK_TOKENIZER_SCRATCH_BYTES == 1572864u &&
               FIELD(ampk_err, code, 0, 4), "tokenizer model offsets shared by LP64 and ILP32");
#if UINTPTR_MAX == UINT64_MAX
_Static_assert(sizeof(ampk_model) == 3792u && sizeof(ampk_err) == 16u && FIELD(ampk_err, message, 8, 8) &&
               sizeof(size_t) == 8u && MODEL(pi.meta, 672, 8) && MODEL(tok, 976, 1136) && MODEL(tok.trie, 1056, 8) &&
               MODEL(tok.trie_nodes, 1064, 4) && MODEL(tok.has_user_defined, 1068, 4) &&
               MODEL(tok.vocab_idx, 1072, 8) && MODEL(tok.byte_tok, 1084, 1024) && MODEL(role_ptr[12], 2272, 8) &&
               MODEL(role_size[12], 2384, 8), "tokenizer LP64 ABI pin");
#elif UINTPTR_MAX == UINT32_MAX
_Static_assert(sizeof(ampk_model) == 3656u && sizeof(ampk_err) == 8u && FIELD(ampk_err, message, 4, 4) &&
               sizeof(size_t) == 4u && MODEL(pi.meta, 672, 4) && MODEL(tok, 976, 1128) && MODEL(tok.trie, 1056, 4) &&
               MODEL(tok.trie_nodes, 1060, 4) && MODEL(tok.has_user_defined, 1064, 4) &&
               MODEL(tok.vocab_idx, 1068, 4) && MODEL(tok.byte_tok, 1076, 1024) && MODEL(role_ptr[12], 2184, 4) &&
               MODEL(role_size[12], 2288, 8), "tokenizer ILP32 ABI pin");
#else
#error "unsupported pointer width"
#endif

/* Optional link-time allocation interposer, never present on Wasm32. */
int32_t ampk_wb_has_interpose(void);
#if defined(AMPK_HAVE_INTERPOSE)
int32_t ampk_wb_has_interpose(void) { return 1; }
#else
void ampk_interpose_arm(int on);
uint64_t ampk_interpose_total(uint64_t *oa, uint64_t *om, uint64_t *ot);
int32_t ampk_wb_has_interpose(void) { return 0; }
void ampk_interpose_arm(int on) { (void)on; }
uint64_t ampk_interpose_total(uint64_t *oa, uint64_t *om, uint64_t *ot) { (void)oa; (void)om; (void)ot; return 0; }
#endif
