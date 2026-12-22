/* Internal runtime state, 6-region slab layout, streaming XXH64 and pool interfaces shared
 * across ampk_open.c, ampk_pool.c, ampk_ops_text.c, ampk_run.c and ampk_sample.c.
 * Freestanding safe: uses zero OS headers so ampk_ops_text.c, ampk_run.c and ampk_sample.c build
 * with -nostdlibinc across AArch64 and -ffreestanding on wasm32. */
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
#include "ampk_vision_abi.h"

/* Text state machine states (Section 7.2). */
enum {
    AMPK_STATE_EMPTY = 0,
    AMPK_STATE_READY = 1,
    AMPK_STATE_NO_LOGITS = 2,
    AMPK_STATE_POISONED = 3
};

/* Fixed Region 0 bounce buffer size (Section 6.3, Section 7.3 step 7). */
#define AMPK_BOUNCE_BYTES 65536u
/* Default admission margin floor: 32 MiB (Section 7.3 step 4, Section 7.4). */
#define AMPK_MARGIN_FLOOR (32ull * 1024ull * 1024ull)
/* Unknown optional section cap (Section 4.1). */
#define AMPK_UNKNOWN_OPT_CAP (16ull * 1024ull * 1024ull)
/* Minimum worker stack size (Section 7.3 step 8). */
#define AMPK_MIN_WORKER_STACK 65536u
/* Measured touch reserve on each worker stack (Section 7.3 step 8). */
#define AMPK_STACK_TOUCH_BYTES 16384u

/* Parallel task callback: executes items [begin, end) on worker thread `tid` (0..eff_threads-1).
 * Returns AMPK_OK or first error code; pool records first non-zero error deterministically by tid. */
typedef int (*ampk_par_task_fn)(void *ctx, uint32_t tid, uint32_t begin, uint32_t end);
typedef int (*ampk_par_run_fn)(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);

/* Computed 6-region slab offsets and sizes (Section 6.3). */
typedef struct {
    uint64_t r0_off, r0_size;
    uint64_t r0_gpu_off;
    uint64_t r1_off, r1_size;
    uint64_t r2_off, r2_size;
    uint64_t r3_off, r3_size;
    uint64_t r4_off, r4_size;
    uint64_t r5_off, r5_size;
    uint64_t slab_size;
    uint64_t per_thread_scratch;
    uint64_t kv_row_bytes;
    uint64_t kv_head_stride;
    uint64_t kv_side_stride;
    uint64_t kv_layer_stride;
    uint64_t plan_work_off;
    uint64_t plan_work_size;
    uint64_t rank_bmp_off;
    uint64_t rank_bmp_size;
    uint64_t trie_off;
    uint64_t trie_size;
    uint64_t vocab_idx_off;
    uint64_t vocab_idx_size;
    uint64_t meta_off, tensors_off, plan_off, memplan_off, tok_off;
    uint64_t wasm_ingress_off, wasm_ingress_size;
    uint64_t vis_ws_off, vis_ws_size; /* vision resize workspace in Region 4 (0 size for other kinds) */
    uint32_t eff_ctx;
    uint32_t eff_threads;
} ampk_layout;

/* Immutable 16-byte special-token trie node stored in Region 1 (Section 6.3, Section 7.8). */
typedef struct {
    uint32_t first_child;
    uint32_t child_count;
    int32_t token_id;
    uint8_t edge_byte;
    uint8_t tok_flags; /* 1 = control special (PARSE_SPECIAL only), 2 = user-defined added (always matched) */
    uint8_t pad[2];
} ampk_trie_node;

/* Token table offsets and immutable open-time lookup structures parsed from TOKENIZER (Appendix A.8). */
typedef struct {
    const uint8_t *sec;
    uint64_t sec_size;
    uint32_t family;
    uint32_t vocab;
    uint32_t merges;
    uint32_t ranges;
    uint32_t blob_bytes;
    uint32_t specials;
    uint32_t special_bytes;
    uint64_t tok_tab_off;
    uint64_t merge_off;
    uint64_t range_off;
    uint64_t blob_off;
    const ampk_trie_node *trie;
    uint32_t trie_nodes;
    uint32_t has_user_defined;
    const uint32_t *vocab_idx;
    uint32_t vocab_idx_len;
    int32_t byte_tok[256];
} ampk_tok_info;

/* Incremental Whisper grammar & timestamp summary synchronized with TOKEN_HISTORY[0..len-1],
 * eliminating O(T^2) history rescans across sequential decode steps (Section 7.2). */
typedef struct {
    uint32_t len;
    uint32_t st;
    uint32_t hdr_len;
    uint32_t last_ts; /* last sampled token strictly > wm.first_ts, or 0 if none */
    int has_nots;
    int valid;
} ampk_wpg_cache;

/* Runtime model instance stored at the start of Region 0 (64 KiB aligned). */
struct ampk_model {
    uint32_t state;
    uint32_t committed_pos;
    uint32_t eff_ctx;
    uint32_t eff_threads;
    uint32_t weights_mode;
    uint32_t ledger_slot;
    uint32_t has_tok;
    uint32_t max_stack_used;
    uint8_t *slab_base;
    uint64_t slab_size;
    const uint8_t *weights_base;
    uint64_t weights_size;
    void *weights_map_base;
    uint64_t weights_map_size;
    uint64_t owned_bytes;
    uint64_t budget_b;
    uint64_t budget_b_cg;
    ampk_prefix_info pi;
    ampk_layout lay;
    ampk_tok_info tok;
    const uint8_t *meta_sec;
    const uint8_t *tensors_sec;
    const uint8_t *plan_sec;
    const uint8_t *memplan_sec;
    uint8_t *r2_static;
    uint8_t *r3_kv;
    uint8_t *r4_scratch;
    uint8_t *r0_bounce;
    uint8_t *role_ptr[14];
    uint64_t role_size[14];
    const ampk_tier *tier;
    void *pool;
    ampk_par_run_fn par_run;
    ampk_par_run_fn par_run_dyn;
    void (*record_sp)(void *pool, uint32_t tid, uintptr_t leaf_addr);
    /* Program slices for STEP, AUDIO_ENCODE, VAD_STEP; Whisper encoder state & META inventory. */
    uint32_t step_first_op;
    uint32_t step_op_count;
    uint32_t audio_first_op;
    uint32_t audio_op_count;
    uint32_t vad_first_op;
    uint32_t vad_op_count;
    uint32_t image_first_op;
    uint32_t image_op_count;
    uint32_t enc_state;
    ampk_whisper_meta wm;
    ampk_wpg_cache wpg;
    ampk_wpg_cache wpg_tent;
    uint8_t *wasm_ingress_ptr;
    uint32_t wasm_ingress_cap;
    uint32_t wasm_max_input;
    uint32_t wasm_ingress_valid;
    int32_t ffi_tok_count;
    int32_t ffi_emb_dim;
    /* Metal backend state (Sections 6.3, 7.3 step 9, 8.4). */
    void *metal_ctx;
    uint32_t metal_active;
    uint32_t metal_obj_created;
    ampk_metal_open_stats metal_stats;
    int (*metal_exec_step)(struct ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
    int (*metal_sample_argmax)(struct ampk_model *m, int32_t *out_token);
};

/* Streaming XXH64 (Appendix A.1). */
typedef struct {
    uint64_t v1, v2, v3, v4;
    uint64_t total;
    uint32_t memsize;
    uint8_t mem[32];
} ampk_xxh64_state;

void ampk_xxh64_init(ampk_xxh64_state *s);
void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len);
uint64_t ampk_xxh64_final(const ampk_xxh64_state *s);

/* Helper to populate optional ampk_err. */
static inline int ampk_set_err(ampk_err *e, int code, const char *msg) {
    if (e) {
        e->code = code;
        e->message = msg;
    }
    return code;
}

/* Overflow-checked align_up for power-of-two a <= 65536 below 2^48. */
static inline int ampk_align_up_checked(uint64_t v, uint64_t a, uint64_t *out) {
    if (v > AMPK_VALUE_LIMIT - a) return 0;
    *out = (v + a - 1u) & ~(a - 1u);
    return *out < AMPK_VALUE_LIMIT;
}

/* Overflow-checked addition below 2^48. */
static inline int ampk_add48(uint64_t a, uint64_t b, uint64_t *out) {
    if (a >= AMPK_VALUE_LIMIT || b >= AMPK_VALUE_LIMIT) return 0;
    if (a > AMPK_VALUE_LIMIT - 1u - b) return 0;
    *out = a + b;
    return 1;
}

#if defined(__GNUC__) || defined(__clang__)
#define AMPK_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_INTERNAL
#endif

/* Shared freestanding Typed Alien-S Linux sysfs/proc u64 parser (open_native_proc.o). */
#if defined(__linux__) && !defined(__wasm__)
AMPK_INTERNAL int64_t ampk_open_parse_u64(const char *src, int64_t slen, int64_t pos, int64_t mode,
                                          uint64_t *out, int64_t olen);
#endif

/* Freestanding layout & tokenizer validation & execution helpers (ampk_run.c). */
AMPK_INTERNAL int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *opts, uint64_t r0_struct_bytes,
                                      uint64_t worker_stack_bytes, ampk_layout *lay, ampk_budget_info *binfo, ampk_err *e);
AMPK_INTERNAL int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size,
                                          uint8_t *rank_bmp, uint64_t rank_bmp_size,
                                          uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e);
static inline uint64_t ampk_tok_vocab_idx_bytes(uint32_t arch, uint32_t vocab, uint32_t merges) {
    if (arch != AMPK_ARCH_LLAMA || merges == 0u || vocab == 0u || vocab > 262144u) return 0u;
    return 4ull * (uint64_t)vocab;
}
AMPK_INTERNAL void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz);
AMPK_INTERNAL int ampk_init_roles(ampk_model *m, ampk_err *e);
#if defined(__wasm__)
AMPK_INTERNAL int ampk_wasm_is_open_model(const ampk_model *m);
#endif
typedef int (*ampk_tok_iter_fn)(const void *ctx, uint32_t idx, int32_t *out);
AMPK_INTERNAL int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e);

/* Resolved tensor view reference shared between ampk_ops_text.c and ampk_ops_speech.c. */
typedef struct {
    uint32_t dt;
    uint32_t layout;
    uint32_t d0;
    uint32_t rows;
    const uint8_t *q;
    const uint8_t *s;
} ampk_ten_ref;

/* Return the 32-byte PLAN view descriptor for validated view `vid`. */
static inline const uint8_t *ampk_plan_view(const ampk_model *m, uint32_t vid) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    return m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * vid;
}

/* Resolve a validated buffer view `vid` to its byte pointer at row `r`. */
static inline uint8_t *ampk_view_buf_row(const ampk_model *m, uint32_t vid, uint32_t r) {
    const uint8_t *v = ampk_plan_view(m, vid);
    uint32_t bid = ampk_le32(v + AMPK_V_TARGET);
    uint64_t voff = ampk_le64(v + AMPK_V_OFFSET);
    uint32_t stride = ampk_le32(v + AMPK_V_STRIDE);
    const uint8_t *b = m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * bid;
    uint64_t boff = ampk_le64(b + AMPK_B_OFFSET);
    return m->r2_static + boff + voff + (uint64_t)r * stride;
}

/* Resolve a validated F32 buffer view `vid` to its float pointer at row `r`. */
static inline float *ampk_view_f32_row(const ampk_model *m, uint32_t vid, uint32_t r) {
    return (float *)(void *)ampk_view_buf_row(m, vid, r);
}

/* Static row count of a validated non-STEP buffer view (mode ONE -> 1, mode CONST -> rows). */
static inline uint32_t ampk_view_rows_static(const ampk_model *m, uint32_t vid) {
    const uint8_t *v = ampk_plan_view(m, vid);
    return (ampk_le32(v + AMPK_V_MODE) == AMPK_ROWS_ONE) ? 1u : ampk_le32(v + AMPK_V_ROWS);
}

/* Decoded 64-byte PLAN op record shared across program executors. */
typedef struct {
    uint32_t op, fl, n_ops;
    uint32_t v[6];
    uint32_t i[6];
    float f0;
} ampk_op_rec;

/* Base pointer of the validated PLAN op-record array. */
static inline const uint8_t *ampk_plan_ops_base(const ampk_model *m) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    return m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * nv;
}

/* Decode one 64-byte PLAN op record at `o` into `r`. */
static inline void ampk_decode_op_rec(const uint8_t *o, ampk_op_rec *r) {
    r->op = ampk_le16(o + AMPK_O_OPCODE);
    r->fl = ampk_le16(o + AMPK_O_FLAGS);
    r->n_ops = o[AMPK_O_OPERANDS];
    for (uint32_t k = 0u; k < 6u; k++) {
        r->v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
        r->i[k] = ampk_le32(o + AMPK_O_INTS + 4u * k);
    }
    r->f0 = ampk_bits_f32(ampk_le32(o + AMPK_O_F32));
}

/* Text STEP executor & shared op helpers (ampk_ops_text.c). */
void ampk_view_ten(const ampk_model *m, uint32_t vid, ampk_ten_ref *out);

/* Resolve a validated F32 tensor view `vid` directly to its read-only float pointer. */
static inline const float *ampk_view_ten_f32(const ampk_model *m, uint32_t vid) {
    ampk_ten_ref t;
    ampk_view_ten(m, vid, &t);
    return (const float *)(const void *)t.q;
}
void ampk_expdiff_row_f32(float *sc, float m_t, uint32_t tlen);
void ampk_dot_f16_f32_mt(const uint8_t *w_f16, const float *const *x_ptrs, size_t m, size_t n, float *out);
void ampk_dot_f16_f32_4x3(const uint8_t *w_base, size_t w_stride, const float *const x_ptrs[3], size_t n, float out[12]);
void ampk_dot_f32_mt(const float *w, const float *const *x_ptrs, size_t m, size_t n, float *out);
void ampk_dot_f32_4x4(const float *const w_ptrs[4], const float *const x_ptrs[4], size_t n, float out[16]);
int ampk_run_par(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx);
int ampk_run_par_dyn(const ampk_model *m, uint32_t total, ampk_par_task_fn fn, void *ctx);
int ampk_store_kv_row(const ampk_model *m, const float *src, uint8_t *dst, uint32_t hd, uint32_t kv_fmt);
int ampk_op_norm(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t dim, float eps, uint32_t n);
int ampk_op_quant_a8(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t dim, uint32_t n);
int ampk_op_matmul(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n);
int ampk_op_elem(const ampk_model *m, uint32_t op, uint32_t fl, const uint32_t *v,
                 uint32_t i0, uint32_t i1, uint32_t pos, uint32_t n);
int ampk_op_kv_attn(const ampk_model *m, const uint32_t *v, const uint8_t *kv_base,
                    uint64_t layer_stride, uint64_t side_stride, uint64_t head_stride, uint64_t row_bytes,
                    uint32_t layer, float scale, uint32_t pos, uint32_t n, int is_causal, uint32_t vis_fixed);
int ampk_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);

/* Whisper META/grammar/LOGIT_RULES (ampk_whisper.c; weak fallbacks in ampk_run.c for text-only builds). */
int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t tail_len, ampk_err *e);
uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *wm, uint32_t st, int32_t tok,
                                   uint32_t idx, uint32_t *io_hdr_len, int *io_has_nots);
uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t len,
                                    uint32_t *out_hdr_len, int *out_has_nots);
int ampk_whisper_grammar_accept(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t cur_len,
                                const int32_t *add, uint32_t n_add);
int ampk_exec_logit_rules(ampk_model *m, uint32_t total_len);

/* Speech & VAD op executors (ampk_ops_speech.c; weak fallbacks in ampk_run.c for text-only builds). */
int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n);
int ampk_exec_audio_encode(ampk_model *m);
int ampk_exec_vad_step(ampk_model *m);
/* Full-mode F32 attention & encoder helpers shared by speech and vision (ampk_ops_full_attn.c, no weak fallback). */
int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v,
                   uint32_t v_out, uint32_t rows, float scale);
/* Verify every binary32 value in x[0..n-1] is finite (shared by speech and vision executors). */
static inline int ampk_check_finite_f32(const float *x, size_t n) {
    for (size_t i = 0u; i < n; i++) {
        if (!ampk_is_finite(x[i])) return AMPK_ERR_NONFINITE;
    }
    return AMPK_OK;
}
/* Shared 4x4 weight-reusing F32 GEMM tile used by MEL_LOG, CONV1D, and PATCH_EMBED:
 * iterates o = o_begin..o_end OUTER and tk = 0..mt INNER so each 4 weight rows stay L1D-hot across
 * up to 32 input vectors, cutting weight traffic up to 8x-32x (0-ULP bit-exact). */
static inline int ampk_gemm_f32_4x4_tile(const ampk_model *m, const float *w, const float *bias,
                                         const float *const *xptrs, float *const *outs,
                                         uint32_t mt, uint32_t o_begin, uint32_t o_end,
                                         uint32_t kdim, float mel_min) {
    for (uint32_t o = o_begin; o < o_end; ) {
        uint32_t nr = (mt >= 4u && o + 4u <= o_end) ? 4u : 1u;
        const float *wptrs[4];
        for (uint32_t ri = 0u; ri < nr; ri++) wptrs[ri] = w + (size_t)(o + ri) * kdim;
        for (uint32_t tk = 0u; tk < mt; ) {
            uint32_t nt = (mt - tk >= 4u) ? 4u : (mt - tk);
            float y16[16];
            if (nr == 4u && nt == 4u) {
                ampk_dot_f32_4x4(wptrs, xptrs + tk, kdim, y16);
            } else {
                for (uint32_t ri = 0u; ri < nr; ri++) {
                    if (nt == 1u) y16[ri * nt] = m->tier->dot_f32(wptrs[ri], xptrs[tk], kdim);
                    else ampk_dot_f32_mt(wptrs[ri], xptrs + tk, nt, kdim, y16 + ri * nt);
                }
            }
            for (uint32_t ri = 0u; ri < nr; ri++) {
                float bv = bias ? bias[o + ri] : 0.0f;
                for (uint32_t j = 0u; j < nt; j++) {
                    float acc = y16[ri * nt + j];
                    if (bias) acc = acc + bv;
                    if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE;
                    if (mel_min > 0.0f) {
                        acc = ampk_log10_f32(ampk_fmax(acc, mel_min));
                        if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE;
                    }
                    outs[tk + j][o + ri] = acc;
                }
            }
            tk += nt;
        }
        o += nr;
    }
    return AMPK_OK;
}
/* Shared non-STEP transformer-encoder op dispatch used by AUDIO_ENCODE and IMAGE_ENCODE. */
static inline int ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r) {
    switch (r->op) {
        case AMPK_OP_LAYERNORM:
            return ampk_op_norm(m, r->op, r->fl, r->v, r->i[0], r->f0, ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_QUANT_A8:
            return ampk_op_quant_a8(m, r->fl, r->v, r->i[0], ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_MATMUL:
            return ampk_op_matmul(m, r->fl, r->v, ampk_view_rows_static(m, r->v[1]));
        case AMPK_OP_ADD:
        case AMPK_OP_GELU:
        case AMPK_OP_POS_EMBED:
            return ampk_op_elem(m, r->op, r->fl, r->v, r->i[0], r->i[1], 0u, ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_ATTN:
            return (r->i[1] == 1u)
                ? ampk_full_attn(m, r->v[0], NULL, r->v[1], r->v[2], r->v[3],
                                 ampk_meta32(&m->pi, AMPK_M_T_SRC), r->f0)
                : AMPK_ERR_UNSUPPORTED;
        default: return AMPK_ERR_UNSUPPORTED;
    }
}

/* Vision (ampk_ops_vision.c; weak fallbacks in ampk_run.c for builds without AMPK_VISION_STRONG). A row provider
 * returns source row y (3 * w bytes), decoding it into `scratch` (3 * 4096 bytes) when it has no direct pointer;
 * the resize requests each needed row exactly once, in ascending order. */
typedef const uint8_t *(*ampk_img_row_fn)(void *ctx, uint32_t y, uint8_t *scratch);
int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h, int32_t stride,
                          const float **out_embedding, int32_t *out_dim, ampk_err *e);
int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn row, void *ctx, int32_t w, int32_t h,
                          const float **out_embedding, int32_t *out_dim, ampk_err *e);
int ampk_vis_resize(uint32_t arch, uint32_t s, uint8_t *ws, uint64_t ws_size, ampk_img_row_fn row, void *ctx,
                    uint32_t w, uint32_t h, uint8_t *out);
int ampk_exec_image_encode(ampk_model *m);

/* Sampler core (ampk_sample.c), executed under ampk_fenv_call.
 * Validation helper is static inline so it is never exported outside the library and never
 * creates a hidden cross-component relocation between ampk_run.c and ampk_sample.c. */
static inline int ampk_validate_sampling_params(const ampk_sampling *s, uint32_t vocab) {
    if (!s || vocab == 0u) return 0;
    if (!ampk_f64_is_finite(s->temperature)) return 0;
    if (!(s->temperature == 0.0 || (s->temperature >= 0.001 && s->temperature <= 100.0))) return 0;
    if (s->top_k < 0 || (uint64_t)s->top_k > (uint64_t)vocab) return 0;
    if (!ampk_f64_is_finite(s->top_p) || !(s->top_p > 0.0 && s->top_p <= 1.0)) return 0;
    if (!ampk_f64_is_finite(s->min_p) || !(s->min_p >= 0.0 && s->min_p <= 1.0)) return 0;
    if (!ampk_f64_is_finite(s->repetition_penalty) ||
        !(s->repetition_penalty >= 1.0 && s->repetition_penalty <= 10.0)) return 0;
    return 1;
}
int ampk_sample_core(const float *logits, uint32_t vocab, const uint8_t *mask,
                     const int32_t *hist, uint32_t hist_len, uint64_t philox_pos,
                     uint8_t *scratch, uint64_t scratch_size,
                     const ampk_sampling *s, int32_t *out_token, ampk_err *e);

/* POSIX thread pool (ampk_pool.c). */
size_t ampk_pool_struct_bytes(uint32_t eff_threads);
int ampk_pool_init(void *mem, uint32_t eff_threads, size_t stack_bytes, int disable_pinning, uint32_t *out_stack_used);
int ampk_pool_run(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
int ampk_pool_run_dyn(void *pool, uint32_t total_items, ampk_par_task_fn fn, void *ctx);
void ampk_pool_destroy(void *pool);
void ampk_pool_record_sp(void *pool, uint32_t tid, uintptr_t leaf_addr);
uint32_t ampk_pool_max_stack_used(const void *pool);

/* Test hooks for deterministic admission & stack-depth testing (implemented in ampk_open.c). */
typedef uint64_t (*ampk_avail_hook_fn)(void *ctx, int *valid);
void ampk_test_set_avail_hook(ampk_avail_hook_fn fn, void *ctx);
void ampk_test_set_cgroup_hook(ampk_avail_hook_fn fn, void *ctx);
uint32_t ampk_test_model_stack_bytes(const ampk_model *m);
uint64_t ampk_test_model_kv_hash(const ampk_model *m);
void ampk_test_ledger_totals(uint64_t *out_reserved, uint64_t *out_reserved_cg);
AMPK_INTERNAL int ampk_test_find_cgroup2_mount_fd(int fd, char *mnt_out, size_t mnt_cap, char *root_out, size_t root_cap);

#if !defined(__wasm__)
/* Wave E3/E4 freestanding Typed Alien-S leaves (host_e3_native.o from lib/ml_mobile_host_native.aln). */
AMPK_INTERNAL int64_t ampk_ffi_e3_hex_op(const void *hex, int64_t hlen, void *dst, int64_t dlen,
                                         int64_t arg, int64_t mode);
AMPK_INTERNAL int64_t ampk_ffi_e3_slot_op(void *slots, int64_t slen, void *out16, int64_t olen,
                                          int64_t arg, int64_t mode);
AMPK_INTERNAL int64_t ampk_pool_e3_fmt_sysfs(void *out, int64_t cap, const void *sfx, int64_t slen, int64_t cpu);
AMPK_INTERNAL int64_t ampk_pool_e3_collect_cpus(const void *bits, int64_t blen, void *cpus_out, int64_t clen,
                                                int64_t lim, int64_t max_c);
AMPK_INTERNAL int64_t ampk_pool_e3_select_big_tiers(const void *cpus, int64_t clen, const void *freqs, int64_t flen,
                                                    void *out_mask, int64_t mlen);
/* Wave E4 open/ledger/options/pool-dispatch leaves (host_e3_native.o). */
AMPK_INTERNAL int64_t ampk_open_e4_ledger_op(void *tab, int64_t tlen, void *io32, int64_t ilen,
                                             int64_t slot, int64_t mode);
AMPK_INTERNAL int64_t ampk_open_e4_validate_opts(const void *opts, int64_t olen, int64_t flags, int64_t is_phys_ios);
AMPK_INTERNAL int64_t ampk_open_e4_mem_is_zero(const void *buf, int64_t blen);
AMPK_INTERNAL int64_t ampk_open_e4_slab_align(int64_t raw_p, int64_t slab_sz, void *out24, int64_t olen);
AMPK_INTERNAL int64_t ampk_pool_e4_init_cfg(int64_t mem_addr, int64_t eff_t, int64_t stack_b,
                                            int64_t avail_cpus, void *out16, int64_t olen);
AMPK_INTERNAL int64_t ampk_ffi_e4_sampling_bits(const void *in28, int64_t ilen, void *out48, int64_t olen);
AMPK_INTERNAL int64_t ampk_ffi_e5_tok_slice(const void *buf, int64_t blen, int64_t a, int64_t b,
                                            int64_t c, int64_t mode);
#endif

#endif /* AMPK_RT_INTERNAL_H */
