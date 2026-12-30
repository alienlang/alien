/* Runtime state and the 6-region slab layout, which the C files share with each other and with Typed Alien-S (freestanding safe).
 * mlm_abi_pins.aln pins the layouts, the values and the types of the functions that Alien-S calls by name. */
#ifndef AMPK_RT_INTERNAL_H
#define AMPK_RT_INTERNAL_H
#include "ampk.h"
/* FP-environment bracket (Section 5.1): save/set contract FPCR/MXCSR and restore. */
typedef struct { uint64_t control, status; } ampk_fenv_saved;
int ampk_fenv_call(int (*fn)(void *ctx), void *ctx);
void ampk_fenv_enter(ampk_fenv_saved *saved);
void ampk_fenv_leave(const ampk_fenv_saved *saved);
void ampk_fenv_read(uint64_t *control, uint64_t *status);
#include "ampk_kernels.h"
#include "ampk_math.h"
#define AMPK_NOINLINE static __attribute__((noinline))
/* Bytes of the package prefix and of the META prefix in it, two META offsets, a model kind and two section kinds. */
enum { AMPK_META_PREFIX_BYTES = 512, AMPK_PREFIX_BYTES = 1152, AMPK_M_MODEL_KIND = 0, AMPK_M_VOCAB = 64, AMPK_KIND_WHISPER = 2, AMPK_SEC_PLAN = 4, AMPK_SEC_MEMPLAN = 5 };
typedef struct { uint32_t kind, flags; uint64_t offset, size; uint32_t align; } ampk_section;
typedef struct { uint64_t file_size; uint32_t count; ampk_section sec[16]; int idx[7]; uint64_t unknown_optional; const uint8_t *meta; } ampk_prefix_info;
typedef struct { uint32_t check; uint64_t where; } ampk_diag;
static inline uint32_t ampk_le32(const uint8_t *p) { return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static inline uint32_t ampk_meta32(const ampk_prefix_info *pi, uint32_t off) { return ampk_le32(pi->meta + off); }
typedef int (*ampk_par_task_fn)(void *ctx, uint32_t tid, uint32_t begin, uint32_t end);
typedef int (*ampk_par_run_fn)(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
typedef struct {
    uint64_t r0_off, r0_size, r0_gpu_off, r1_off, r1_size, r2_off, r2_size, r3_off, r3_size, r4_off, r4_size, r5_off, r5_size, slab_size;
    uint64_t per_thread_scratch, kv_row_bytes, kv_head_stride, kv_side_stride, kv_layer_stride;
    uint64_t plan_work_off, plan_work_size, rank_bmp_off, rank_bmp_size, trie_off, trie_size, vocab_idx_off, vocab_idx_size;
    uint64_t meta_off, tensors_off, plan_off, memplan_off, tok_off, wasm_ingress_off, wasm_ingress_size, vis_ws_off, vis_ws_size;
    uint32_t eff_ctx, eff_threads;
} ampk_layout;
typedef struct {
    const uint8_t *sec; uint64_t sec_size;
    uint32_t family, vocab, merges, ranges, blob_bytes, specials, special_bytes;
    uint64_t tok_tab_off, merge_off, range_off, blob_off;
    const uint8_t *trie; uint32_t trie_nodes, has_user_defined;
    const uint32_t *vocab_idx; uint32_t vocab_idx_len; int32_t byte_tok[256];
} ampk_tok_info;
typedef struct {
    uint32_t valid, vocab, multilingual, eot, sot, prev, nots, blank, first_ts, transcribe, translate, has_solm, solm, suppress_blank, suppress_nst;
    uint32_t max_init_ts_ticks, lang_count, suppress_count, langs[128], suppress[128];
} ampk_whisper_meta;
typedef struct {
    uint32_t active, profile, fallback_reason, object_created; uint64_t residual_bytes, step_metal_bytes; char gpu_family[32], os_build[32];
    uint64_t allowance_bytes;
} ampk_metal_open_stats;
typedef struct { uint32_t len, st, hdr_len, last_ts; int has_nots, valid; } ampk_wpg_cache;
struct ampk_model {
    uint32_t state, committed_pos, eff_ctx, eff_threads, weights_mode, ledger_slot, has_tok, max_stack_used;
    uint8_t *slab_base; uint64_t slab_size; const uint8_t *weights_base; uint64_t weights_size;
    void *weights_map_base; uint64_t weights_map_size, owned_bytes, budget_b, budget_b_cg;
    ampk_prefix_info pi; ampk_layout lay; ampk_tok_info tok;
    const uint8_t *meta_sec, *tensors_sec, *plan_sec, *memplan_sec;
    uint8_t *r2_static, *r3_kv, *r4_scratch, *r0_bounce, *role_ptr[14]; uint64_t role_size[14];
    const ampk_tier *tier; void *pool; ampk_par_run_fn par_run, par_run_dyn;
    void (*record_sp)(void *pool, uint32_t tid, uintptr_t leaf_addr);
    uint32_t step_first_op, step_op_count, audio_first_op, audio_op_count, vad_first_op, vad_op_count, image_first_op, image_op_count, enc_state;
    ampk_whisper_meta wm; ampk_wpg_cache wpg, wpg_tent;
    uint8_t *wasm_ingress_ptr; uint32_t wasm_ingress_cap, wasm_max_input, wasm_ingress_valid; int32_t ffi_tok_count, ffi_emb_dim;
    void *metal_ctx; uint32_t metal_active, metal_obj_created; ampk_metal_open_stats metal_stats;
    int (*metal_exec_step)(struct ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
    int (*metal_sample_argmax)(struct ampk_model *m, int32_t *out_token);
};
static inline int ampk_set_err(ampk_err *e, int code, const char *msg) { if (e) { e->code = code; e->message = msg; } return code; }
static inline int ampk_set_listed_err(ampk_err *e, int code, const char *list, int64_t i) { /* message i of a NUL-separated list */
    while (i-- > 0) while (*list++) {}
    return ampk_set_err(e, code, list);
}
static inline int ampk_read_once(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    *got = 0;
    return r->read_at ? r->read_at(r->ctx, off, dst, n, got) : r->read_seq(r->ctx, dst, n, got);
}
AMPK_INTERNAL int ampk_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n);
int ampk_validate_prefix(const uint8_t *prefix, uint64_t observed_size, int wasm32, ampk_prefix_info *out, ampk_diag *diag);
AMPK_INTERNAL int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes, uint64_t stack_or_retained,
    ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e);
AMPK_INTERNAL int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size, uint8_t *rank_bmp, uint64_t rank_bmp_size,
    uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e);
AMPK_INTERNAL void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz);
AMPK_INTERNAL int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t tail_len, ampk_err *e);
AMPK_INTERNAL int ampk_init_roles(ampk_model *m, ampk_err *e);
typedef struct { uint32_t op, fl, n_ops, v[6], i[6]; float f0; } ampk_op_rec;
/* Run fn over total items in the pool, balanced when dyn is set. */
int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx, int dyn);
int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt);
/* Run the text operator r over n rows from pos on, or the STEP program when r is NULL. Only run_terminal runs LOGITS and LOGIT_RULES. CROSS_ATTN
 * without an encoder cache is AMPK_ERR_BACKEND in every build. */
int ampk_exec_ops(const ampk_model *m, const ampk_op_rec *r, uint32_t pos, uint32_t n, int run_terminal);
int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
int ampk_exec_logit_rules(ampk_model *m, uint32_t total_len);
#endif /* AMPK_RT_INTERNAL_H */
