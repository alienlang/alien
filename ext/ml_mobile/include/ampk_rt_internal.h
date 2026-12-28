/* Internal runtime state, 6-region slab layout, streaming XXH64 and pool interfaces (freestanding safe). */
#ifndef AMPK_RT_INTERNAL_H
#define AMPK_RT_INTERNAL_H
#include <stddef.h>
#include <stdint.h>
#include "ampk.h"
#include "ampk_fenv.h"
#include "ampk_format.h"
#include "ampk_internal.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_metal.h"
#include "ampk_plan.h"
#include "ampk_speech_abi.h"
#include "ampk_validate.h"
#ifdef __cplusplus
extern "C" {
#endif
/* Raw-path FFI binding can coexist with callers declaring ampk_open_path as c-str. */
AMPK_INTERNAL int ampk_open_path_raw(const char *path, const ampk_open_opts *opts, ampk_model **out, ampk_err *err);

enum { AMPK_STATE_EMPTY = 0, AMPK_STATE_READY = 1, AMPK_STATE_NO_LOGITS = 2, AMPK_STATE_POISONED = 3 };
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_ALWAYS_INLINE static inline __attribute__((always_inline))
#define AMPK_NOINLINE static __attribute__((noinline))
#else
#define AMPK_ALWAYS_INLINE static inline
#define AMPK_NOINLINE static
#endif
#if defined(__has_include)
#define AMPK_HAS_HEADER(h) __has_include(h)
#else
#define AMPK_HAS_HEADER(h) (__STDC_HOSTED__ == 1)
#endif
#define AMPK_BOUNCE_BYTES 65536u
#define AMPK_MARGIN_FLOOR (32ull * 1024ull * 1024ull)
#define AMPK_MIN_WORKER_STACK 65536u
#define AMPK_STACK_TOUCH_BYTES 16384u
#define AMPK_VIS_MAX_EDGE 4096u
#define AMPK_VIS_MAX_STRIDE 1048576u
#define AMPK_POOL_PROBE 2u
/* The most stack that the full attention callback uses in any build, with its scratch and its leaf. */
#define AMPK_FA_STACK_BOUND 12288u
typedef int (*ampk_par_task_fn)(void *ctx, uint32_t tid, uint32_t begin, uint32_t end);
typedef int (*ampk_par_run_fn)(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
typedef struct {
    uint64_t r0_off, r0_size, r0_gpu_off, r1_off, r1_size, r2_off, r2_size, r3_off, r3_size, r4_off, r4_size, r5_off, r5_size, slab_size;
    uint64_t per_thread_scratch, kv_row_bytes, kv_head_stride, kv_side_stride, kv_layer_stride;
    uint64_t plan_work_off, plan_work_size, rank_bmp_off, rank_bmp_size, trie_off, trie_size, vocab_idx_off, vocab_idx_size;
    uint64_t meta_off, tensors_off, plan_off, memplan_off, tok_off, wasm_ingress_off, wasm_ingress_size, vis_ws_off, vis_ws_size;
    uint32_t eff_ctx, eff_threads;
} ampk_layout;
typedef struct { uint32_t first_child, child_count; int32_t token_id; uint8_t edge_byte, tok_flags, pad[2]; } ampk_trie_node;
typedef struct {
    const uint8_t *sec; uint64_t sec_size;
    uint32_t family, vocab, merges, ranges, blob_bytes, specials, special_bytes;
    uint64_t tok_tab_off, merge_off, range_off, blob_off;
    const ampk_trie_node *trie; uint32_t trie_nodes, has_user_defined;
    const uint32_t *vocab_idx; uint32_t vocab_idx_len; int32_t byte_tok[256];
} ampk_tok_info;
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
#if !defined(__cplusplus) && UINTPTR_MAX == UINT64_MAX
/* LP64 layout consumed by lib/ml_mobile/rt_native.aln. */
#define AMPK_FFI_OFF(T, F, N) _Static_assert(offsetof(T, F) == (N), "AMPK FFI offset: " #F)
AMPK_FFI_OFF(ampk_open_opts, weights, 0); AMPK_FFI_OFF(ampk_open_opts, max_ctx, 4);
AMPK_FFI_OFF(ampk_open_opts, threads, 8); AMPK_FFI_OFF(ampk_open_opts, memory_ceiling, 16);
AMPK_FFI_OFF(ampk_open_opts, disable_avail_check, 32);
_Static_assert(sizeof(ampk_open_opts) == 64 && sizeof(ampk_err) == 16 && sizeof(ampk_sampling) == 48,
               "AMPK FFI structure sizes");
AMPK_FFI_OFF(ampk_err, message, 8);
AMPK_FFI_OFF(ampk_sampling, temperature, 0); AMPK_FFI_OFF(ampk_sampling, top_k, 8);
AMPK_FFI_OFF(ampk_sampling, top_p, 16); AMPK_FFI_OFF(ampk_sampling, min_p, 24);
AMPK_FFI_OFF(ampk_sampling, repetition_penalty, 32); AMPK_FFI_OFF(ampk_sampling, seed, 40);
AMPK_FFI_OFF(ampk_model, pi.meta, 672); AMPK_FFI_OFF(ampk_model, lay.vis_ws_size, 960);
AMPK_FFI_OFF(ampk_model, r0_bounce, 2168); AMPK_FFI_OFF(ampk_model, role_ptr[AMPK_ROLE_PCM_IN], 2192);
AMPK_FFI_OFF(ampk_model, role_ptr[AMPK_ROLE_RGB_IN], 2200);
AMPK_FFI_OFF(ampk_model, role_ptr[AMPK_ROLE_EMBEDDING_OUT], 2216);
AMPK_FFI_OFF(ampk_model, image_op_count, 2468);
AMPK_FFI_OFF(ampk_model, ffi_tok_count, 3644); AMPK_FFI_OFF(ampk_model, ffi_emb_dim, 3648);
_Static_assert(sizeof(((ampk_model *)0)->lay.vis_ws_size) == 8 &&
               sizeof(((ampk_model *)0)->ffi_tok_count) == 4 && sizeof(((ampk_model *)0)->ffi_emb_dim) == 4,
               "AMPK FFI field widths");
_Static_assert(AMPK_ERR_ARG == 1 && AMPK_ERR_MEMORY == 3 && AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_BACKEND == 8,
               "AMPK FFI status codes");
_Static_assert(AMPK_BOUNCE_BYTES == 65536 && AMPK_VIS_MAX_EDGE == 4096 && AMPK_M_MODEL_KIND == 0 &&
               AMPK_M_AUDIO_WINDOW == 92 && AMPK_META_PREFIX_BYTES >= 96, "AMPK FFI constants");
#undef AMPK_FFI_OFF
#endif
typedef struct { uint64_t v[4], total; uint32_t memsize; uint8_t mem[32]; } ampk_xxh64_state;
AMPK_INTERNAL void ampk_xxh64_init(ampk_xxh64_state *s);
AMPK_INTERNAL void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len);
AMPK_INTERNAL uint64_t ampk_xxh64_final(const ampk_xxh64_state *s);
static inline int ampk_set_err(ampk_err *e, int code, const char *msg) { if (e) { e->code = code; e->message = msg; } return code; }
static inline int ampk_add48(uint64_t a, uint64_t b, uint64_t *out) {
    if (a >= AMPK_VALUE_LIMIT || b >= AMPK_VALUE_LIMIT || a > AMPK_VALUE_LIMIT - 1u - b) return 0;
    *out = a + b; return 1;
}
#if !defined(__cplusplus) && defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile Typed Alien-S assumes little-endian");
#endif
AMPK_INTERNAL int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes, uint64_t stack_or_retained, ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e);
AMPK_INTERNAL int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size, uint8_t *rank_bmp, uint64_t rank_bmp_size, uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e);
static inline uint64_t ampk_tok_vocab_idx_bytes(uint32_t arch, uint32_t vocab, uint32_t merges) {
    return (arch == AMPK_ARCH_LLAMA && merges != 0u && vocab != 0u && vocab <= 262144u) ? 4ull * (uint64_t)vocab : 0u;
}
AMPK_INTERNAL void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz);
AMPK_INTERNAL int ampk_init_roles(ampk_model *m, ampk_err *e);
static inline int ampk_read_once(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    *got = 0;
    return r->read_at ? r->read_at(r->ctx, off, dst, n, got) : r->read_seq(r->ctx, dst, n, got);
}
AMPK_INTERNAL int ampk_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n);
#if defined(__wasm__)
/* Wasm32 C bridge to ampk_wasm_s.als, with slices passed as base and length. */
typedef struct ampk_wasm_io {
    uint64_t size, off, total;
    size_t buf, got;
    uint32_t n, gen, req, pos, kind, seq, state, pass, width, height;
    size_t model, out_w, out_h;
} ampk_wasm_io;
_Static_assert(sizeof(ampk_wasm_io) == 88 && offsetof(ampk_wasm_io, buf) == 24 && offsetof(ampk_wasm_io, got) == 28 &&
    offsetof(ampk_wasm_io, n) == 32 && offsetof(ampk_wasm_io, kind) == 48 && offsetof(ampk_wasm_io, state) == 56 &&
    offsetof(ampk_wasm_io, model) == 72 && offsetof(ampk_wasm_io, out_h) == 80, "Wasm open I/O ABI");

typedef int64_t ampk_wasm_step_fn(uint8_t *, int64_t, uint8_t *, int64_t, const uint32_t *, uint32_t *, ptrdiff_t);
AMPK_INTERNAL ampk_wasm_step_fn ampk_wasm_s_step, ampk_wasm_s_image_step;
AMPK_INTERNAL uint64_t ampk_wasm_initial_extent(void);
AMPK_INTERNAL uint64_t ampk_wasm_retained_bytes(void);
AMPK_INTERNAL int64_t ampk_wasm_s_unsupported(const uint32_t *opts);
AMPK_INTERNAL int64_t ampk_wasm_s_admit(size_t begin, const uint8_t *prefix, size_t n, uint64_t size,
    const uint32_t *opts, uint8_t *out, uint32_t *gen, uint32_t *err);
AMPK_INTERNAL int64_t ampk_wasm_s_prefix(size_t tier_ok, size_t validate_rc);
AMPK_INTERNAL int64_t ampk_wasm_s_begin(int64_t planned, uint64_t size, const uint8_t *prefix, int64_t prefix_len,
    const uint32_t *opts, const uint8_t *prep, int64_t prep_len, uint8_t *slab, int64_t slab_len,
    uint8_t *reads, int64_t reads_len, uint32_t *gen);
AMPK_INTERNAL int64_t ampk_wasm_s_abort(size_t gen), ampk_wasm_s_finish(size_t gen, uint64_t size, uint32_t *out);
AMPK_INTERNAL ptrdiff_t ampk_wasm_s_settle(size_t gen, ptrdiff_t rc);
AMPK_INTERNAL int64_t ampk_wasm_s_write(size_t gen, size_t request, size_t offset, size_t n,
    const uint8_t *stage, int64_t stage_len, uint8_t *slab, int64_t slab_len);
AMPK_INTERNAL int64_t ampk_wasm_s_bulk(uint8_t *slab, int64_t slab_len), ampk_wasm_s_close(const uint8_t *model);
AMPK_INTERNAL void *ampk_wasm_s_ingress(const uint8_t *slab, int64_t slab_len, uint32_t *cap);
AMPK_INTERNAL ptrdiff_t ampk_wasm_s_stat(size_t rc, const uint8_t *record, int64_t record_len, uint64_t *out);
AMPK_INTERNAL int64_t ampk_wasm_s_move(uint8_t *dst, int64_t dst_len, const uint8_t *src, int64_t src_len);
AMPK_INTERNAL int64_t ampk_wasm_s_fill(uint8_t *dst, int64_t dst_len, size_t v);
AMPK_INTERNAL int64_t ampk_wasm_s_compare(const uint8_t *a, int64_t a_len, const uint8_t *b, int64_t b_len);
AMPK_INTERNAL int ampk_wasm_run(struct ampk_wasm_io *io, const ampk_reader *r, const ampk_open_opts *o, void *out, ampk_err *e,
    ampk_wasm_step_fn *step);
#endif
typedef int (*ampk_tok_iter_fn)(const void *ctx, uint32_t idx, int32_t *out);
AMPK_INTERNAL int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e);
typedef struct { uint32_t dt, layout, d0, rows; const uint8_t *q, *s; } ampk_ten_ref;
typedef struct { uint32_t op, fl, n_ops, v[6], i[6]; float f0; } ampk_op_rec;
static inline const uint8_t *ampk_plan_view(const ampk_model *m, uint32_t vid) {
    return m->plan_sec + AMPK_PLAN_HEADER + 16ull * ampk_le32(m->plan_sec + AMPK_P_PROGRAMS) + 32ull * vid;
}
static inline uint8_t *ampk_view_buf_row(const ampk_model *m, uint32_t vid, uint32_t r) {
    const uint8_t *v = ampk_plan_view(m, vid), *b = m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * ampk_le32(v + AMPK_V_TARGET);
    return m->r2_static + ampk_le64(b + AMPK_B_OFFSET) + ampk_le64(v + AMPK_V_OFFSET) + (uint64_t)r * ampk_le32(v + AMPK_V_STRIDE);
}
static inline float *ampk_view_f32_row(const ampk_model *m, uint32_t vid, uint32_t r) { return (float *)(void *)ampk_view_buf_row(m, vid, r); }
static inline uint32_t ampk_view_rows_static(const ampk_model *m, uint32_t vid) {
    const uint8_t *v = ampk_plan_view(m, vid); return (ampk_le32(v + AMPK_V_MODE) == AMPK_ROWS_ONE) ? 1u : ampk_le32(v + AMPK_V_ROWS);
}
static inline const uint8_t *ampk_plan_ops_base(const ampk_model *m) {
    return m->plan_sec + AMPK_PLAN_HEADER + 16ull * ampk_le32(m->plan_sec + AMPK_P_PROGRAMS) + 32ull * ampk_le32(m->plan_sec + AMPK_P_VIEWS);
}
static inline void ampk_decode_op_rec(const uint8_t *o, ampk_op_rec *r) {
    r->op = ampk_le16(o + AMPK_O_OPCODE); r->fl = ampk_le16(o + AMPK_O_FLAGS); r->n_ops = o[AMPK_O_OPERANDS];
    for (uint32_t k = 0u; k < 6u; k++) { r->v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k); r->i[k] = ampk_le32(o + AMPK_O_INTS + 4u * k); }
    r->f0 = ampk_bits_f32(ampk_le32(o + AMPK_O_F32));
}
/* Typed Alien-S leaves of ampk_ops_text_s.o. Lengths count lanes, and x_ptrs holds m rows. */
int64_t ampk_tx_view_ten(int64_t tensors, int64_t plan, int64_t weights, int64_t vid, AMPK_RW),
    ampk_expdiff_row_f32(float *sc, float m_t, int64_t tlen),
    ampk_dot_f32_mt(const float *w, const float *const *x_ptrs, int64_t m, int64_t n, float *out),
    ampk_dot_f32_4x4(const float *const w_ptrs[4], const float *const x_ptrs[4], int64_t n, float out[16]);
static inline void ampk_view_ten(const ampk_model *m, uint32_t vid, ampk_ten_ref *out) {
    if (ampk_tx_view_ten((int64_t)(uintptr_t)m->tensors_sec, (int64_t)(uintptr_t)m->plan_sec, (int64_t)(uintptr_t)m->weights_base, vid, out, sizeof *out) != 0) __builtin_trap(); /* A size mismatch leaves out unset. */
}
static inline const float *ampk_view_ten_f32(const ampk_model *m, uint32_t vid) { ampk_ten_ref t; ampk_view_ten(m, vid, &t); return (const float *)(const void *)t.q; }
void ampk_f16_dot_4x2(const uint8_t *w_f16, size_t w_stride, const uint8_t *const *x_ptrs, size_t n, float *out, size_t out_stride);
int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx);
int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt);
int ampk_op_norm(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v, uint32_t dim, float eps, uint32_t n);
int ampk_op_quant_a8(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t dim, uint32_t n);
int ampk_op_matmul(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n);
int ampk_op_elem(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v, uint32_t i0, uint32_t i1, uint32_t pos, uint32_t n);
int ampk_op_kv_attn(const ampk_model *m, const uint32_t *v, const uint8_t *kv_base, uint64_t layer_stride, uint64_t side_stride, uint64_t head_stride, uint64_t row_bytes, uint32_t layer, float scale, uint32_t pos, uint32_t n, int is_causal, uint32_t vis_fixed);
int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
AMPK_INTERNAL int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t tail_len, ampk_err *e);
AMPK_INTERNAL uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *wm, uint32_t st, int32_t tok, uint32_t idx, uint32_t *io_hdr_len, int *io_has_nots);
AMPK_INTERNAL uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t len, uint32_t *out_hdr_len, int *out_has_nots);
AMPK_INTERNAL int ampk_whisper_grammar_accept(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t cur_len, const int32_t *add, uint32_t n_add);
int ampk_exec_logit_rules(ampk_model *m, uint32_t total_len);
#if !defined(__cplusplus)
#define AMPK_WH_AT(f, lp64, ilp32) (offsetof(ampk_model, f) == (sizeof(void *) == 8u ? (lp64) : (ilp32)))
_Static_assert(AMPK_WH_AT(has_tok, 24u, 24u) && AMPK_WH_AT(pi.meta, 672u, 672u) && AMPK_WH_AT(tok.sec, 976u, 976u) &&
               AMPK_WH_AT(tok.sec_size, 984u, 984u) && AMPK_WH_AT(tok.family, 992u, 992u) && AMPK_WH_AT(tok.vocab, 996u, 996u) &&
               AMPK_WH_AT(tok.tok_tab_off, 1024u, 1024u) && AMPK_WH_AT(tok.blob_off, 1048u, 1048u) &&
               AMPK_WH_AT(role_ptr, 2176u, 2136u) && AMPK_WH_AT(wm, 2476u, 2360u) && AMPK_WH_AT(wpg_tent, 3596u, 3480u) &&
               offsetof(ampk_wpg_cache, len) == 0u && offsetof(ampk_wpg_cache, st) == 4u &&
               offsetof(ampk_wpg_cache, hdr_len) == 8u && offsetof(ampk_wpg_cache, last_ts) == 12u &&
               offsetof(ampk_wpg_cache, has_nots) == 16u && offsetof(ampk_wpg_cache, valid) == 20u, "ampk_whisper_s.als model layout");
#undef AMPK_WH_AT
#endif
int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n);
int ampk_exec_audio_encode(ampk_model *m);
int ampk_exec_vad_step(ampk_model *m);
int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v, uint32_t v_out, uint32_t rows, float scale);
#ifdef __cplusplus
extern "C"
#endif
AMPK_INTERNAL int64_t ampk_full_attn_rows(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, AMPK_RW, AMPK_RW, int64_t begin, int64_t end, float);
static inline int ampk_check_finite_f32(const float *x, size_t n) {
    for (size_t i = 0u; i < n; i++) if (!ampk_is_finite(x[i])) return AMPK_ERR_NONFINITE;
    return AMPK_OK;
}
AMPK_INTERNAL int ampk_gemm_f32_4x4_tile(const ampk_model *m, const float *w, const float *bias, const float *const *xptrs,
                                       float *const *outs, uint32_t mt, uint32_t o_begin, uint32_t o_end, uint32_t kdim,
                                       float mel_min);
AMPK_INTERNAL int ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r);
typedef const uint8_t *(*ampk_img_row_fn)(void *ctx, uint32_t y, uint8_t *scratch);
int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h, int32_t stride, const float **out_embedding, int32_t *out_dim, ampk_err *e);
int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn row, void *ctx, int32_t w, int32_t h, const float **out_embedding, int32_t *out_dim, ampk_err *e);
static inline int ampk_validate_sampling_params(const ampk_sampling *s, uint32_t vocab) {
    if (!s || vocab == 0u || !ampk_f64_is_finite(s->temperature)) return 0;
    if (!(s->temperature == 0.0 || (s->temperature >= 0.001 && s->temperature <= 100.0))) return 0;
    if (s->top_k < 0 || (uint64_t)s->top_k > (uint64_t)vocab) return 0;
    if (!ampk_f64_is_finite(s->top_p) || !(s->top_p > 0.0 && s->top_p <= 1.0)) return 0;
    if (!ampk_f64_is_finite(s->min_p) || !(s->min_p >= 0.0 && s->min_p <= 1.0)) return 0;
    if (!ampk_f64_is_finite(s->repetition_penalty) || !(s->repetition_penalty >= 1.0 && s->repetition_penalty <= 10.0)) return 0;
    return 1;
}
/* Typed Alien-S sampler ABI: logits (count), mask, history, scratch, sampling, then error message storage. */
#define AMPK_SAMPLE_TEXTS "invalid sampling arguments\0sampler scratch too small\0non-finite logit in sampler\0all tokens masked"
#ifdef __cplusplus
extern "C"
#endif
size_t ampk_sample_core(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, uint64_t philox_pos, int32_t *out_token, ampk_err *e, const char *texts);
size_t ampk_pool_struct_bytes(uint32_t eff_threads);
int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used);
int ampk_pool_run(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
int ampk_pool_run_dyn(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
void ampk_pool_destroy(void *pool);
void ampk_pool_record_sp(void *pool, uint32_t tid, uintptr_t leaf_addr);
uint32_t ampk_pool_max_stack_used(const void *pool);
typedef uint64_t (*ampk_avail_hook_fn)(void *ctx, int *valid);
AMPK_INTERNAL int ampk_test_find_cgroup2_mount_fd(int fd, char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap);
/* Typed Alien-S leaves called by the native open and pool code. */
AMPK_INTERNAL int64_t
    ampk_open_parse_u64(AMPK_RO, int64_t, int64_t, AMPK_RW), ampk_open_e4_validate_opts(AMPK_RO, int64_t, int64_t),
    ampk_open_e4_mem_is_zero(AMPK_RO), ampk_open_e4_slab_align(int64_t, int64_t, AMPK_RW),
    ampk_open_e6_scan_line(AMPK_RO, AMPK_RW, AMPK_RW), ampk_open_e7_cg_parent(AMPK_RO, int64_t, int64_t),
    ampk_open_e8_prep_sizing(int64_t, int64_t, int64_t, int64_t, AMPK_RW),
    ampk_open_admit(AMPK_RW, AMPK_RO, AMPK_RO, int64_t, int64_t, int64_t),
    ampk_open_ledger_set(AMPK_RW, int64_t, int64_t, int64_t, int64_t),
    ampk_open_parse_cg2_mount(AMPK_RO, AMPK_RW, AMPK_RW), ampk_open_parse_meminfo(AMPK_RO, AMPK_RW),
    ampk_open_find_cg0(AMPK_RO), ampk_open_build_cg_dir(AMPK_RO, AMPK_RW, AMPK_RO),
    ampk_pool_e3_fmt_sysfs(AMPK_RW, AMPK_RO, int64_t), ampk_pool_e3_collect_cpus(AMPK_RO, AMPK_RW, int64_t, int64_t),
    ampk_pool_e3_select_big_tiers(AMPK_RO, AMPK_RO, AMPK_RW, int64_t),
    ampk_pool_e11_plan(int64_t, int64_t, int64_t, int64_t);
#ifdef __cplusplus
}
#endif
#endif /* AMPK_RT_INTERNAL_H */
