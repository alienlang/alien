/* Internal runtime state, 6-region slab layout, streaming XXH64 and pool interfaces (freestanding safe). */
#ifndef AMPK_RT_INTERNAL_H
#define AMPK_RT_INTERNAL_H
#include <stddef.h>
#include <stdint.h>
#include "ampk.h"
#include "ampk_fenv.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
/* AMPK v1 wire, validator, plan and speech ABI of the C and ObjC files. mlm_abi_pins.aln pins the layouts and values. */
enum { AMPK_SLOTS = 16u, AMPK_META_OFFSET = 640u, AMPK_META_PREFIX_BYTES = 512u, AMPK_PREFIX_BYTES = 1152u,
       AMPK_PLAN_HEADER = 16u, AMPK_PROGRAM_ENTRY = 16u, AMPK_MEMPLAN_HEADER = 16u };
#define AMPK_FILE_LIMIT ((uint64_t)1 << 40)
enum { AMPK_M_MODEL_KIND = 0u, AMPK_M_ARCH = 4u, AMPK_M_EMBED = 44u, AMPK_M_HEADS = 52u, AMPK_M_KV_HEADS = 56u,
       AMPK_M_HEAD_DIM = 60u, AMPK_M_VOCAB = 64u, AMPK_M_P = 72u, AMPK_M_KV_FORMAT = 76u, AMPK_M_ROPE_MODE = 80u,
       AMPK_M_T_SRC = 88u, AMPK_M_AUDIO_WINDOW = 92u, AMPK_M_IMAGE_SIZE = 96u, AMPK_M_EMBEDDING_OUT = 100u,
       AMPK_M_PATCH_SIZE = 156u, AMPK_M_MERGES = 164u, AMPK_M_MAX_THREADS = 172u };
enum { AMPK_SEC_TENSORS = 2, AMPK_SEC_WEIGHTS = 3, AMPK_SEC_PLAN = 4, AMPK_SEC_MEMPLAN = 5, AMPK_SEC_TOKENIZER = 6 };
enum { AMPK_KIND_TEXT = 1, AMPK_KIND_WHISPER = 2, AMPK_KIND_VAD = 3, AMPK_KIND_VISION = 4 };
enum { AMPK_ARCH_LLAMA = 1, AMPK_ARCH_CLIP = 8 };
enum { AMPK_ROPE_NORMAL = 1 };
enum { AMPK_DT_F32 = 0, AMPK_DT_F16 = 1, AMPK_DT_Q4_0 = 2, AMPK_DT_Q8_0 = 8, AMPK_DT_Q4_K = 12, AMPK_DT_Q6_K = 14 };
enum { AMPK_LAYOUT_GGUF = 0, AMPK_LAYOUT_I4 = 1, AMPK_LAYOUT_I8 = 2, AMPK_LAYOUT_SPLIT = 3 };
static inline uint16_t ampk_le16(const uint8_t *p) { return (uint16_t)(p[0] | (p[1] << 8)); }
static inline uint32_t ampk_le32(const uint8_t *p) { return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24); }
static inline uint64_t ampk_le64(const uint8_t *p) { return (uint64_t)ampk_le32(p) | ((uint64_t)ampk_le32(p + 4) << 32); }
typedef struct { uint32_t kind, flags; uint64_t offset, size; uint32_t align; } ampk_section;
typedef struct { uint64_t file_size; uint32_t count; ampk_section sec[AMPK_SLOTS]; int idx[7]; uint64_t unknown_optional; const uint8_t *meta; } ampk_prefix_info;
typedef struct { uint32_t check; uint64_t where; } ampk_diag;
int ampk_validate_prefix(const uint8_t *prefix, uint64_t observed_size, int wasm32, ampk_prefix_info *out, ampk_diag *diag);
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *diag);
static inline uint32_t ampk_meta32(const ampk_prefix_info *pi, uint32_t off) { return ampk_le32(pi->meta + off); }
enum { AMPK_P_PROGRAMS = 0u, AMPK_P_VIEWS = 8u, AMPK_PG_KIND = 0u, AMPK_PG_FIRST = 4u, AMPK_PG_COUNT = 8u,
       AMPK_V_TARGET = 0u, AMPK_V_MODE = 4u, AMPK_V_OFFSET = 8u, AMPK_V_STRIDE = 16u, AMPK_V_ROWS = 24u,
       AMPK_O_OPCODE = 0u, AMPK_O_FLAGS = 2u, AMPK_O_OPERANDS = 4u, AMPK_O_VIEWS = 8u, AMPK_O_INTS = 32u, AMPK_O_F32 = 56u,
       AMPK_MP_REGION = 0u, AMPK_B_OFFSET = 8u, AMPK_B_SIZE = 16u };
enum { AMPK_PROG_STEP = 1, AMPK_PROG_AUDIO_ENCODE = 2, AMPK_PROG_VAD_STEP = 3, AMPK_PROG_IMAGE_ENCODE = 4 };
enum { AMPK_ROWS_N = 1, AMPK_ROWS_ONE = 2 };
enum { AMPK_OPF_QUANT_A8_32 = 1u, AMPK_OPF_QUANT_A8_256 = 2u, AMPK_OPF_BIAS = 4u, AMPK_OPF_FUSED_ROPE = 8u, AMPK_OPF_CONV_PAD1 = 16u, AMPK_OPF_PAD_ZERO_R = 16u };
enum { AMPK_OP_EMBED = 1, AMPK_OP_RMSNORM = 2, AMPK_OP_LAYERNORM = 3, AMPK_OP_HEAD_RMSNORM = 4, AMPK_OP_QUANT_A8 = 5,
       AMPK_OP_MATMUL = 6, AMPK_OP_ADD = 7, AMPK_OP_MUL = 8, AMPK_OP_SILU = 9, AMPK_OP_SWIGLU = 10, AMPK_OP_GELU = 11,
       AMPK_OP_RELU = 12, AMPK_OP_POS_EMBED = 17, AMPK_OP_ROPE = 18, AMPK_OP_KV_WRITE = 19, AMPK_OP_ATTN = 20,
       AMPK_OP_LOGITS = 21, AMPK_OP_LOGIT_RULES = 22, AMPK_OP_CROSS_ATTN = 28, AMPK_OP_LSTM = 29, AMPK_OP_IMAGE_NORM = 30,
       AMPK_OP_PATCH_EMBED = 31, AMPK_OP_CLS_PREPEND = 32, AMPK_OP_POOL = 33, AMPK_OP_L2_NORM = 34 };
enum { AMPK_ROLE_TOKENS_IN = 1, AMPK_ROLE_PCM_IN = 2, AMPK_ROLE_RGB_IN = 3, AMPK_ROLE_LOGITS_OUT = 4, AMPK_ROLE_EMBEDDING_OUT = 5,
       AMPK_ROLE_TOKEN_HISTORY = 7, AMPK_ROLE_ENCODER_KV = 8, AMPK_ROLE_SAMPLER_SCRATCH = 11, AMPK_ROLE_TOKENIZER_SCRATCH = 12, AMPK_ROLE_LOGIT_MASK = 13 };
#define AMPK_TOKENIZER_INPUT_CAP 65536u
#define AMPK_TOKENIZER_SCRATCH_BYTES (24u * AMPK_TOKENIZER_INPUT_CAP)
uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi);
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi);
int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len, const uint8_t *tensors, uint64_t tensors_len, const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *diag);
enum { AMPK_ENC_NONE = 0u, AMPK_ENC_VALID = 1u, AMPK_WPG_IN_PREV = 1u, AMPK_WPG_HDR_DONE = 4u, AMPK_WPG_SAMPLED = 5u, AMPK_WPG_AFTER_EOT = 6u,
       AMPK_MEL_MIN_BITS = 0x2EDBE6FFu, AMPK_STFT_N_FFT = 400u, AMPK_STFT_HOP = 160u };
#define AMPK_WHISPER_MAX_LANGS 128u
typedef struct { uint32_t valid, vocab, multilingual, eot, sot, prev, nots, blank, first_ts, transcribe, translate, has_solm, solm, suppress_blank, suppress_nst, max_init_ts_ticks, lang_count, suppress_count, langs[AMPK_WHISPER_MAX_LANGS], suppress[128u]; } ampk_whisper_meta;
#include "ampk_metal.h"
#ifdef __cplusplus
extern "C" {
#endif
/* Raw-path FFI binding can coexist with callers declaring ampk_open_path as c-str. */
AMPK_INTERNAL int ampk_open_path_raw(const char *path, const ampk_open_opts *opts, ampk_model **out, ampk_err *err);
AMPK_INTERNAL int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t wmode, int is_ios_on_mac, const ampk_budget_info *cpu_bi, const ampk_open_opts *opts, ampk_metal_qual_entry *out_qe, ampk_budget_info *out_metal_bi, uint32_t *out_reason);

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
typedef struct { uint64_t v[4], total; uint32_t memsize; uint8_t mem[32]; } ampk_xxh64_state;
AMPK_INTERNAL void ampk_xxh64_init(ampk_xxh64_state *s);
AMPK_INTERNAL void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len);
AMPK_INTERNAL uint64_t ampk_xxh64_final(const ampk_xxh64_state *s);
static inline int ampk_set_err(ampk_err *e, int code, const char *msg) { if (e) { e->code = code; e->message = msg; } return code; }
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
AMPK_INTERNAL int64_t ampk_view_tail(const uint8_t *s_base, int64_t s_len, int64_t vocab, int64_t kind);
static inline int ampk_set_listed_err(ampk_err *e, int code, const char *list, int64_t i) { /* message i of a NUL-separated list */
    while (i-- > 0) while (*list++) {}
    return ampk_set_err(e, code, list);
}
static inline int ampk_validate_meta_tail(const uint8_t *tail, uint64_t n, uint32_t vocab, uint32_t kind, ampk_err *e) {
    /* The cold error path uses a string pool instead of a table of dynamic pointers. */
    static const char errors[] = "META variable tail truncated\0META variable tail count exceeds section\0"
        "unknown META tail key\0Whisper META tail key in a non-Whisper package\0duplicate META tail key\0"
        "META tail entry out of bounds\0invalid UTF-8 in META tail\0invalid token-id array in META tail\0"
        "META tail token id >= vocab";
    int64_t bad = ampk_view_tail(tail, n, vocab, kind);
    return bad ? ampk_set_listed_err(e, AMPK_ERR_FORMAT, errors, bad - 1) : AMPK_OK;
}
static inline int ampk_validate_loaded_sections(ampk_model *m, uint8_t *r1, uint64_t meta_end, ampk_err *e) {
    ampk_diag diag;
    uint64_t ten_sz = m->pi.sec[m->pi.idx[AMPK_SEC_TENSORS]].size, plan_sz = m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size;
    uint64_t mp_sz = m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size;
    if (ampk_validate_tensors(m->tensors_sec, ten_sz, &m->pi, &diag) != AMPK_OK) return ampk_set_err(e, AMPK_ERR_FORMAT, "TENSORS validation failed");
    if (ampk_validate_plan_full(m->plan_sec, plan_sz, m->memplan_sec, mp_sz, m->tensors_sec, ten_sz, &m->pi, r1 + m->lay.plan_work_off, (size_t)m->lay.plan_work_size, &diag) != AMPK_OK)
        return ampk_set_err(e, AMPK_ERR_FORMAT, "PLAN/MEMPLAN validation failed");
    if (m->pi.idx[AMPK_SEC_TOKENIZER] >= 0) {
        int rc = ampk_validate_tokenizer(&m->pi, r1 + m->lay.tok_off, m->pi.sec[m->pi.idx[AMPK_SEC_TOKENIZER]].size, r1 + m->lay.rank_bmp_off, m->lay.rank_bmp_size, r1 + m->lay.trie_off, m->lay.trie_size, &m->tok, e);
        if (rc != AMPK_OK) return rc;
        ampk_tok_build_vocab_idx(&m->tok, r1 + m->lay.vocab_idx_off, m->lay.vocab_idx_size);
        m->has_tok = 1u;
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER)
        return ampk_whisper_parse_meta(m, (const uint8_t *)m->meta_sec + AMPK_META_PREFIX_BYTES, meta_end > AMPK_PREFIX_BYTES ? meta_end - AMPK_PREFIX_BYTES : 0u, e);
    return AMPK_OK;
}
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
    ampk_open_parse_u64(AMPK_RO, int64_t, int64_t, AMPK_RW), ampk_open_e6_scan_line(AMPK_RO, AMPK_RW, AMPK_RW),
    ampk_open_admit(AMPK_RW, AMPK_RO, AMPK_RO, int64_t, int64_t, int64_t),
    ampk_open_ledger_set(AMPK_RW, int64_t, int64_t, int64_t, int64_t), ampk_open_parse_cg2_mount(AMPK_RO, AMPK_RW, AMPK_RW),
    ampk_pool_e3_fmt_sysfs(AMPK_RW, AMPK_RO, int64_t), ampk_pool_e3_collect_cpus(AMPK_RO, AMPK_RW, int64_t, int64_t),
    ampk_pool_e3_select_big_tiers(AMPK_RO, AMPK_RO, AMPK_RW, int64_t);
#ifdef __cplusplus
}
#endif
#endif /* AMPK_RT_INTERNAL_H */
