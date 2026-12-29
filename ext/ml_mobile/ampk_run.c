/* AMPK reader, kernel and FP environment bridge for the model state machines in runtime/ampk_run_s.als. */
#include "ampk_rt_internal.h"
#define AMPK_FILE_LIMIT ((uint64_t)1 << 40)
/* META offsets, the vision model kind, the operators and the flag that the encoders name, and model roles. */
enum { AMPK_M_ARCH = 4, AMPK_M_EMBED = 44, AMPK_M_HEADS = 52, AMPK_M_KV_HEADS = 56, AMPK_M_HEAD_DIM = 60, AMPK_M_P = 72, AMPK_M_T_SRC = 88,
       AMPK_M_IMAGE_SIZE = 96, AMPK_M_EMBEDDING_OUT = 100, AMPK_M_PATCH_SIZE = 156, AMPK_KIND_VISION = 4, AMPK_OPF_BIAS = 4 };
enum { AMPK_OP_LAYERNORM = 3, AMPK_OP_QUANT_A8 = 5, AMPK_OP_MATMUL = 6, AMPK_OP_ADD = 7, AMPK_OP_GELU = 11, AMPK_OP_POS_EMBED = 17, AMPK_OP_ATTN = 20,
       AMPK_OP_IMAGE_NORM = 30, AMPK_OP_PATCH_EMBED = 31, AMPK_OP_CLS_PREPEND = 32, AMPK_OP_POOL = 33 };
enum { AMPK_ROLE_TOKENS_IN = 1, AMPK_ROLE_RGB_IN = 3, AMPK_ROLE_LOGITS_OUT = 4, AMPK_ROLE_EMBEDDING_OUT = 5, AMPK_ROLE_TOKEN_HISTORY = 7,
       AMPK_ROLE_ENCODER_KV = 8, AMPK_ROLE_SAMPLER_SCRATCH = 11, AMPK_ROLE_LOGIT_MASK = 13 };
static inline uint64_t ampk_le64(const uint8_t *p) { return (uint64_t)ampk_le32(p) | ((uint64_t)ampk_le32(p + 4) << 32); }

uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi);
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi);
/* ampk_sample_s.als: logits, mask, history, scratch and sampling, then the texts that its samp_fail finds by offset. */
size_t ampk_sample_core(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, uint64_t philox_pos, int32_t *out_token, ampk_err *e, const char *texts);
static const char sample_texts[] = "invalid sampling arguments\0sampler scratch too small\0non-finite logit in sampler\0all tokens masked";
typedef struct { uint64_t v[4], total; uint32_t memsize; uint8_t mem[32]; } ampk_xxh64_state;
AMPK_INTERNAL int64_t ampk_xxh64_e11_init(AMPK_RW), ampk_xxh64_e11_update(AMPK_RW, AMPK_RW, AMPK_RO), ampk_xxh64_e11_final(AMPK_RO);
AMPK_INTERNAL int64_t ampk_open_layout(uint8_t *l_base, int64_t l_len, const uint8_t *s_base, int64_t s_len,
    const uint8_t *m_base, int64_t m_len, const uint8_t *o_base, int64_t o_len, uint8_t *b_base, int64_t b_len);
AMPK_INTERNAL int64_t ampk_open_programs(const uint8_t *p_base, int64_t p_len, uint8_t *idx_base, int64_t idx_len,
    int64_t kind);
AMPK_INTERNAL int64_t ampk_run_init(AMPK_RW, AMPK_RO), ampk_run_sizes(AMPK_RO, AMPK_RW, int64_t region0, int64_t stack),
    ampk_run_prefill(AMPK_RO, const int32_t *toks, int64_t n),
    ampk_run_commit(AMPK_RW, int64_t n, int64_t rc), ampk_run_ready(AMPK_RO, int64_t args, int64_t decode),
    ampk_run_reset(AMPK_RW, int64_t keep), ampk_run_audio(AMPK_RW, const float *pcm, int64_t n),
    ampk_run_audio_end(AMPK_RW, int64_t rc), ampk_run_vad(AMPK_RO, const float *pcm, int64_t n),
    ampk_run_vad_end(AMPK_RO, float *out, int64_t rc), ampk_run_vad_reset(AMPK_RO), ampk_run_vocab(AMPK_RO), ampk_run_greedy(AMPK_RO, AMPK_RO),
    ampk_run_profile(AMPK_RO), ampk_run_kv(AMPK_RO, int64_t i),
    ampk_whisper_admit(ampk_model *m, const int32_t *toks, int64_t n);
#define MODEL_FULL(m) (m), (int64_t)sizeof(*(m))
#define MODEL(m) (m), (m) ? (int64_t)sizeof(*(m)) : 0
/* Messages 1..31 are statuses of the leaves (1..6 of ampk_open_layout). The leading digit is the ampk_err code, or 0
 * for the code of the failed call. */
static const char run_text[] =
    "1invalid weights mode\0" "1eff_ctx must be >= 1\0" "1vision max_input exceeds 4096\0" "2layout overflow\0"
    "2budget overflow\0" "3model exceeds 4 GiB WebAssembly linear memory limit\0" "1null model\0"
    "4model lacks text STEP program\0" "1Whisper encoder state not valid\0" "1invalid prefill state or token count\0"
    "1token id out of vocab range\0" "1token violates Whisper prompt grammar\0" "0STEP execution failed\0"
    "1model not in READY state or null output\0" "1invalid decode state or context full\0" "1Whisper header incomplete\0"
    "1Whisper header incomplete or already at end of text\0" "1keep_pos out of range\0"
    "4model lacks Whisper AUDIO_ENCODE program\0" "1invalid PCM input or sample count\0"
    "5non-finite PCM sample in audio_encode\0" "8PCM_IN role unavailable\0" "0AUDIO_ENCODE execution failed\0"
    "4model lacks VAD_STEP program\0" "1null pcm_512 or out_prob\0" "5non-finite PCM sample in vad_step\0"
    "8VAD roles unavailable\0" "0VAD_STEP execution failed\0" "5non-finite VAD output or state\0"
    "4model is not a VAD model\0" "2missing required program\0" "1invalid Whisper history\0" "1invalid reader\0"
    "2invalid package size\0" "2short prefix read\0" "2prefix validation failed\0" "2short read during hash verification\0"
    "2trailing bytes past file size\0" "2XXH64 hash mismatch\0" "4Whisper runtime not linked\0" "4vision runtime not linked\0"
    "0Metal argmax command buffer failed\0" "0Metal argmax failed";
enum {
    RUN_NULL = 7, RUN_PROGRAM = 31, RUN_READER = 33, RUN_SIZE, RUN_PREFIX, RUN_CHECK, RUN_SHORT, RUN_TRAILING, RUN_HASH,
    RUN_NO_SPEECH, RUN_NO_VISION, RUN_MTL_CMD, RUN_MTL
};
/* String k >= 1 of a table of zero-terminated strings. */
AMPK_NOINLINE const char *run_string(const char *s, uint32_t k) { while (--k) while (*s++) {} return s; }

/* Finish an entry point: clear the roles a status names (bit 8 is Region 3), then report its message. */
AMPK_NOINLINE int run_end(ampk_model *m, ampk_err *e, int64_t status, int rc) {
    for (uint32_t r = 0, roles = (uint32_t)(status >> 8); roles; r++, roles >>= 1) {
        void *p = r ? m->role_ptr[r] : m->r3_kv; uint64_t n = r ? m->role_size[r] : m->lay.r3_size;
        if ((roles & 1u) && p && n) AMPK_MEMSET(p, 0, (size_t)n);
    }
    if (!(status & 255)) return AMPK_OK;
    const char *s = run_string(run_text, status & 255); return ampk_set_err(e, *s == '0' ? rc : *s - '0', s + 1);
}
#define run_fail(e, k) run_end(NULL, (e), (k), 0)
AMPK_INTERNAL void ampk_xxh64_init(ampk_xxh64_state *s) { ampk_xxh64_e11_init(s, sizeof(*s)); }
AMPK_INTERNAL void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len) {
    if (len) ampk_xxh64_e11_update(s, sizeof(s->v), (uint8_t *)s + sizeof(s->v), 44, data, (int64_t)len);
}
AMPK_INTERNAL uint64_t ampk_xxh64_final(const ampk_xxh64_state *s) { return (uint64_t)ampk_xxh64_e11_final(s, sizeof(*s)); }
int ampk_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    for (size_t done = 0u, got; done < n; done += got)
        if (ampk_read_once(r, off + done, dst + done, n - done, &got) || !got || got > n - done) return 0;
    return 1;
}
int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
    if (!r || !r->size || (!r->read_at && !r->read_seq)) return run_fail(e, RUN_READER);
    uint64_t size = 0u, want = 0u; size_t n = AMPK_PREFIX_BYTES, extra = 0u;
    if (r->size(r->ctx, &size) != 0 || size < AMPK_PREFIX_BYTES || size >= AMPK_FILE_LIMIT) return run_fail(e, RUN_SIZE);
    uint8_t buf[4096]; ampk_prefix_info pi; ampk_diag diag; ampk_xxh64_state st; ampk_xxh64_init(&st);
    for (uint64_t pos = 0u; pos < size; pos += n, n = size - pos < sizeof(buf) ? (size_t)(size - pos) : sizeof(buf)) {
        if (!ampk_read_exact(r, pos, buf, n)) return run_fail(e, pos ? RUN_SHORT : RUN_PREFIX);
        if (!pos) {
            if (ampk_validate_prefix(buf, size, 0, &pi, &diag) != AMPK_OK) return run_fail(e, RUN_CHECK);
            want = ampk_le64(buf + 56u); AMPK_MEMSET(buf + 56u, 0, 8u);
        }
        ampk_xxh64_update(&st, buf, n);
    }
    if (ampk_read_once(r, size, buf, 1u, &extra) || extra) return run_fail(e, RUN_TRAILING);
    return ampk_xxh64_final(&st) == want ? AMPK_OK : run_fail(e, RUN_HASH);
}
int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *o, uint64_t base,
                        uint64_t stack_or_retained, ampk_layout *lay, ampk_budget_info *bi, ampk_err *e) {
    uint64_t sizes[13] = {[7] = ampk_per_thread_scratch(pi), [8] = ampk_plan_work_bytes(pi)};
#if defined(__wasm__)
    sizes[11] = ampk_wasm_initial_extent();
#endif
    ampk_run_sizes(pi, sizeof(*pi), sizes, sizeof(sizes), (int64_t)base, (int64_t)stack_or_retained);
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    return run_fail(e, ampk_open_layout((void *)lay, sizeof(*lay), (const void *)sizes, sizeof(sizes), pi->meta, AMPK_META_PREFIX_BYTES,
        (const void *)(o ? o : &(ampk_open_opts){0}), sizeof(*o), (void *)bi, bi ? sizeof(*bi) : 0));
}
int ampk_init_roles(ampk_model *m, ampk_err *e) {
    int64_t bad = ampk_run_init(MODEL_FULL(m), m->memplan_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size);
    uint8_t *idx = (uint8_t *)m + offsetof(ampk_model, step_first_op);
    if (!bad && !ampk_open_programs(m->plan_sec, m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size, idx, 32,
                                    ampk_meta32(&m->pi, AMPK_M_MODEL_KIND))) bad = RUN_PROGRAM;
    return run_end(m, e, bad, 0);
}
#define AMPK_WEAK __attribute__((weak, noinline))
#if defined(AMPK_SPEECH_STRONG) || defined(AMPK_VISION_STRONG)
/* One GEMM or KV store: Tile of ampk_ops_speech_s.als and its pointers. test_abi_pins.aln compares the layouts. */
typedef struct {
    uint64_t base[4]; uint32_t kind, rows, outs, dim; float floor; uint32_t pad;
    const float *w, *bias, *x[32]; float *y[32];
} ampk_tile;
/* ampk_ops_full_attn_s.als finds the record of PLAN operator k, the data of a tensor view and the rows of a buffer view. ampk_ops_text_s.als decodes
 * the record and runs the F32 tiles of m rows xs into m rows ys. Then come the kernels that both encoders share. */
AMPK_INTERNAL const void *ampk_enc_op(const uint8_t *plan, int64_t k), *ampk_enc_tensor(const uint8_t *tensors, const uint8_t *plan, const uint8_t *weights, int64_t vid);
AMPK_INTERNAL void *ampk_enc_row(const uint8_t *plan, const uint8_t *mem, const uint8_t *r2, int64_t vid, int64_t r);
AMPK_INTERNAL int64_t ampk_enc_stride(const uint8_t *plan, int64_t vid), ampk_enc_rows(const uint8_t *plan, int64_t vid);
AMPK_INTERNAL size_t ampk_decode_op_rec(const uint8_t *o, ampk_op_rec *r);
int64_t ampk_gemm_f32_rows(const float *w, const float *bias, const float *const *xs, float *const *ys, int64_t m, int64_t n, int64_t o, int64_t end);
AMPK_INTERNAL int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v, uint32_t v_out, uint32_t rows, float scale),
    ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r);
static void *view_row(const ampk_model *m, uint32_t vid, uint32_t r) { return ampk_enc_row(m->plan_sec, m->memplan_sec, m->r2_static, vid, r); }
#endif
#if !defined(AMPK_SPEECH_STRONG)
AMPK_WEAK int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *t, uint64_t l, ampk_err *e) { (void)m; (void)t; (void)l; return run_fail(e, RUN_NO_SPEECH); }
AMPK_WEAK int64_t ampk_whisper_admit(ampk_model *m, const int32_t *t, int64_t n) { (void)m; (void)t; (void)n; return RUN_NO_SPEECH; }
AMPK_WEAK int ampk_exec_logit_rules(ampk_model *m, uint32_t t) { (void)m; (void)t; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_audio_encode(void *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_vad_step(void *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
#else
/* The typed leaf returns a diagnostic index. The public error object is output-only. */
AMPK_INTERNAL int ampk_whisper_meta_check(ampk_model *m, const uint8_t *tail, uint64_t len, uint64_t raw_len);
int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t n, ampk_err *e) {
    static const char errors[] = "Whisper META tail malformed\0Whisper META tail out of bounds\0"
        "duplicate Whisper META key\0Whisper META key misaligned\0Whisper EOT key must have 1 id\0"
        "Whisper SOT key must have 1 id\0Whisper PREV key must have 1 id\0Whisper NOTS key must have 1 id\0"
        "Whisper BLANK key must have 1 id\0Whisper FIRST_TS key must have 1 id\0Whisper SUPPRESS exceeds cap\0"
        "Whisper TRANSCRIBE key must have 1 id\0Whisper TRANSLATE key must have 1 id\0Whisper LANGUAGES count invalid\0"
        "Whisper SOLM key must have 1 id\0Whisper PARAMS key must have 3 values\0missing required Whisper META key\0"
        "partial multilingual Whisper META keys\0Whisper eot/first_ts ordering invalid\0"
        "Whisper blank token must be a text token\0Whisper control id outside [eot, first_ts)\0"
        "Whisper task id outside [eot, first_ts)\0Whisper language id outside [eot, first_ts)\0"
        "Whisper suppress id outside [eot, first_ts)\0Whisper logit-rule params out of range\0"
        "Whisper non-speech suppression unsupported in v1\0Whisper named token ids collide\0"
        "Whisper model requires family-4 TOKENIZER\0Whisper model missing META tail keys\0"
        "Whisper blank token bytes must be single space\0null model";
    /* Keep the checked slice in range even when the raw length has bit 63 set. */
    uint64_t len = n > 16777216u ? 16777216u : n;
    int k = ampk_whisper_meta_check(m, tail, len, n);
    return k ? ampk_set_err(e, k == 31 ? AMPK_ERR_ARG : AMPK_ERR_FORMAT, run_string(errors, (uint32_t)k)) : AMPK_OK;
}

/* Speech and VAD programs. Typed Alien-S can neither call C nor take a leaf's address, so this bridge owns the thread
 * pool callback, the GEMM and KV store calls, and the ops shared with the text and vision executors. */
typedef struct { uint32_t op, flags, mode, phase, items, floor; int64_t kv; uint64_t kv_size; uint32_t ints[12]; uint64_t views[12]; } ampk_speech_op;
AMPK_INTERNAL int64_t ampk_speech_next(void *op, int64_t op_len, const void *meta, const void *plan, const void *mem, const void *ten,
                                       float *arena, int64_t an, const float *weights, int64_t wn, int64_t index, int64_t vad);
AMPK_INTERNAL int64_t ampk_speech_task(const void *op, int64_t op_len, void *tile, int64_t tile_len, float *arena, int64_t an,
                                       const float *weights, int64_t wn, float *scratch, int64_t sn, float *work, int64_t work_n,
                                       float *twiddles, int64_t tn, int64_t pos, int64_t end);
typedef struct { ampk_speech_op op; const ampk_model *m; float *arena; int64_t an; const float *weights; int64_t wn; } speech_ctx;
static int speech_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const speech_ctx *c = (const speech_ctx *)p; const ampk_model *m = c->m; float work[2400]; ampk_tile t;
    float *scratch = (float *)(void *)(m->r4_scratch + (uint64_t)tid * m->lay.per_thread_scratch);
    t.base[0] = (uintptr_t)c->arena; t.base[1] = (uintptr_t)c->weights; t.base[2] = (uintptr_t)scratch; t.base[3] = (uintptr_t)work;
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&work[0]);
    for (int64_t pos = begin; pos < (int64_t)end;) {
        int rc = AMPK_OK; t.kind = 0u; t.bias = NULL;
        pos = ampk_speech_task(&c->op, sizeof(c->op), &t, sizeof(t), c->arena, c->an, c->weights, c->wn, scratch,
                               (int64_t)(m->lay.per_thread_scratch / 4u), work, 2400, work + 1600, 800, pos, end);
        if (pos < 0) return (int)-pos;
        if (t.kind == 1u) {
            rc = (int)ampk_gemm_f32_rows(t.w, t.bias, t.x, t.y, t.rows, t.dim, 0, t.outs);
            for (uint32_t r = 0u; t.floor > 0.0f && rc == AMPK_OK && r < t.rows; r++)
                for (float *y = t.y[r], *last = y + t.outs; y != last; y++) *y = ampk_math_e10_log10_f32(ampk_fmax(*y, t.floor));
        } else if (t.kind == 2u) for (uint32_t k = 0u; k < t.rows && rc == AMPK_OK; k++) rc = ampk_store_kv_row(m, t.x[k], (uint8_t *)t.y[k], t.dim, t.outs);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
static int speech_program(const ampk_model *m, uint32_t first, uint32_t count, int vad) {
    const uint8_t *kv = m->role_ptr[AMPK_ROLE_ENCODER_KV];
    speech_ctx c = {.m = m, .arena = (float *)(void *)m->r2_static, .an = (int64_t)(ampk_le64(m->memplan_sec) / 4u),
                    .weights = (const float *)(const void *)m->weights_base, .wn = (int64_t)(m->weights_size / 4u)};
    c.op.kv = kv ? (int64_t)(kv - m->r2_static) : -1;
    c.op.kv_size = m->role_size[AMPK_ROLE_ENCODER_KV];
    for (uint32_t i = 0u; i < count; i++) {
        c.op.phase = 0u;
        do {
            int rc = (int)ampk_speech_next(&c.op, sizeof(c.op), m->pi.meta, m->plan_sec, m->memplan_sec, m->tensors_sec,
                                           c.arena, c.an, c.weights, c.wn, (int64_t)first + i, vad);
            if (rc == AMPK_OK && c.op.mode == 3u) {
                ampk_op_rec r; ampk_decode_op_rec(ampk_enc_op(m->plan_sec, (int64_t)first + i), &r); rc = ampk_exec_encoder_common_op(m, &r);
            } else if (rc == AMPK_OK) rc = (c.op.mode == 2u) ? ampk_run_par(m, c.op.items, speech_worker, &c, 0) : speech_worker(&c, 0u, 0u, c.op.items);
            if (rc != AMPK_OK) return rc;
        } while (c.op.phase == 1u);
    }
    return AMPK_OK;
}
int ampk_exec_audio_encode(void *model) { const ampk_model *m = (const ampk_model *)model; return speech_program(m, m->audio_first_op, m->audio_op_count, 0); }
int ampk_exec_vad_step(void *model) { const ampk_model *m = (const ampk_model *)model; return speech_program(m, m->vad_first_op, m->vad_op_count, 1); }
#endif
#if defined(AMPK_VISION_STRONG)
/* ampk_ops_vision_s.als checks, resizes and runs the vision ops. C supplies what Typed Alien-S cannot call: the worker
 * pool with its F32 tiles, the shared encoder ops and the FP bracket. */
AMPK_INTERNAL int64_t ampk_vis_admit(int64_t ready, int64_t w, int64_t h, int64_t edge, int64_t stride, int64_t len, int64_t gap, int64_t cap),
    ampk_vis_resize(AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RO, AMPK_RW), ampk_vis_e10_patch_gather(AMPK_RO, AMPK_RW, int64_t s, int64_t ps, int64_t p0),
    ampk_vis_op(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RW, int64_t sin, int64_t sout);
AMPK_INTERNAL int64_t ampk_enc_room(const uint8_t *plan, const uint8_t *mem, int64_t vid), ampk_enc_finite(const float *x, int64_t n);
static const float *view_ten(const ampk_model *m, uint32_t vid) { return ampk_enc_tensor(m->tensors_sec, m->plan_sec, m->weights_base, vid); }
static int vis_tile_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid; const ampk_tile *t = (const ampk_tile *)p; uint32_t o_end = end * 4u > t->outs ? t->outs : end * 4u;
    return (int)ampk_gemm_f32_rows(t->w, t->bias, t->x, t->y, t->rows, t->dim, begin * 4u, o_end);
}
/* Gather up to 32 patches at a time into the larger of the vision workspace and one thread's scratch. */
AMPK_NOINLINE int vis_patch_embed(const ampk_model *m, const ampk_op_rec *r) {
    uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE), ps = ampk_meta32(&m->pi, AMPK_M_PATCH_SIZE), n = r->i[0], k = 3u * ps * ps;
    int ws = m->lay.vis_ws_size > m->lay.per_thread_scratch; float *buf = (float *)(void *)(m->r4_scratch + (ws ? m->lay.vis_ws_off : 0u));
    /* Open has already validated s and ps. Keep the scratch division total in internal callers too. */
    uint64_t cap = k ? (ws ? m->lay.vis_ws_size : m->lay.per_thread_scratch) / (4ull * k) : 0u;
    if (!cap) return AMPK_ERR_BACKEND;
    ampk_tile t = {.w = view_ten(m, r->v[1]), .bias = (r->fl & AMPK_OPF_BIAS) ? view_ten(m, r->v[3]) : NULL,
                   .outs = ampk_meta32(&m->pi, AMPK_M_EMBED), .dim = k};
    for (uint32_t p = 0u, rows = cap > 32u ? 32u : (uint32_t)cap; p < n; p += rows) {
        t.rows = rows = n - p < rows ? n - p : rows;
        for (uint32_t j = 0u; j < rows; j++) {
            float *x = buf + (size_t)j * k; t.x[j] = x; t.y[j] = view_row(m, r->v[2], p + j);
            if (!ampk_vis_e10_patch_gather(view_row(m, r->v[0], 0u), 3 * (int64_t)s * s, x, k, s, ps, p + j)) return AMPK_ERR_BACKEND;
        }
        int rc = ampk_run_par(m, (t.outs + 3u) / 4u, vis_tile_worker, &t, 0);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
/* The leaf checks the rows it needs against the room from the first row to the end of the buffer. One dense output has at most 2^28
 * floats, the strided rows of CLS_PREPEND more. IMAGE_NORM keeps its 1 KiB table at the start of R4: every vision model reserves at
 * least one 12 KiB source row. */
AMPK_NOINLINE int vis_leaf_op(const ampk_model *m, const uint8_t *o, const ampk_op_rec *r) {
    int cls = r->op == AMPK_OP_CLS_PREPEND; uint32_t vi = r->v[0], vo = r->v[1 + cls];
    const uint8_t *plan = m->plan_sec, *mem = m->memplan_sec; const void *in = view_row(m, vi, 0u);
    int64_t outs = ampk_enc_room(plan, mem, vo) / 4; if (!cls && outs > (1 << 28)) outs = 1 << 28;
    return (int)ampk_vis_op(o, 64, m->pi.meta, AMPK_META_PREFIX_BYTES, in, ampk_enc_room(plan, mem, vi), in, r->i[0],
        cls ? view_ten(m, r->v[1]) : NULL, cls ? 4ll * ampk_meta32(&m->pi, AMPK_M_EMBED) : 0, view_row(m, vo, 0u), outs,
        m->r4_scratch, 256, ampk_enc_stride(plan, vi), ampk_enc_stride(plan, vo));
}
int ampk_exec_image_encode(ampk_model *m) {
    const uint8_t *o = ampk_enc_op(m->plan_sec, m->image_first_op); int rc = AMPK_OK;
    for (uint32_t i = 0u; i < m->image_op_count && rc == AMPK_OK; i++, o += 64) {
        ampk_op_rec r; ampk_decode_op_rec(o, &r);
        if (r.op == AMPK_OP_PATCH_EMBED) rc = vis_patch_embed(m, &r);
        /* POOL mode 2 attends a fixed query, the probe. */
        else if (r.op == AMPK_OP_POOL && r.i[0] == 2u) rc = ampk_full_attn(m, 0u, view_ten(m, r.v[0]), r.v[1], r.v[2], r.v[3], 1u, r.f0);
        else rc = r.op >= AMPK_OP_IMAGE_NORM ? vis_leaf_op(m, o, &r) : ampk_exec_encoder_common_op(m, &r);
    }
    return rc;
}
typedef struct { ampk_model *m; const uint8_t *rgb; int64_t len; uint32_t w, h, stride; } vis_image;
static int vis_image_program(void *p) {
    const vis_image *c = (const vis_image *)p; ampk_model *m = c->m; uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE);
    uint32_t st[8] = {ampk_meta32(&m->pi, AMPK_M_ARCH), s, c->w, c->h, c->stride};
    uint8_t *ws = m->r4_scratch + m->lay.vis_ws_off; int64_t n = (int64_t)m->lay.vis_ws_size;
    int rc = -(int)ampk_vis_resize(st, sizeof(st), ws, n, ws, n, c->rgb, c->len, m->role_ptr[AMPK_ROLE_RGB_IN], 3 * (int64_t)s * s);
    if (rc == AMPK_OK) rc = ampk_exec_image_encode(m);
    return rc != AMPK_OK ? rc : (int)ampk_enc_finite((const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT], ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT));
}
int ampk_image_embed(ampk_model *m, const uint8_t *rgb, size_t len, int32_t w, int32_t h, int32_t stride, const float **oe, int32_t *od, ampk_err *e) {
    static const char errors[] = "model lacks vision IMAGE_ENCODE program\0invalid image size or null output\0image exceeds max_input\0"
        "null image or invalid row stride\0image buffer shorter than its extent\0image span outside the WebAssembly ingress buffer";
    if (!m) return run_fail(e, RUN_NULL);
    vis_image c = {m, rgb, (uint64_t)len > INT64_MAX ? INT64_MAX : (int64_t)len, (uint32_t)w, (uint32_t)h, (uint32_t)stride};
    uint8_t *emb = m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]; int64_t edge = 4096, gap = 0, cap = INT64_MAX;
#if defined(__wasm__)
    edge = m->wasm_max_input ? m->wasm_max_input : 2048u; cap = m->wasm_ingress_cap;
    gap = m->wasm_ingress_ptr ? (int64_t)(uintptr_t)rgb - (int64_t)(uintptr_t)m->wasm_ingress_ptr : -1;
#endif
    int64_t bad = ampk_vis_admit(ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION && m->image_op_count && m->role_ptr[AMPK_ROLE_RGB_IN] &&
        emb && m->lay.vis_ws_size, oe && od ? w : 0, h, edge, rgb ? stride : 0, c.len, gap, cap);
    if (bad) return ampk_set_err(e, bad == 1 ? AMPK_ERR_UNSUPPORTED : AMPK_ERR_ARG, run_string(errors, (uint32_t)bad));
    int rc = ampk_fenv_call(vis_image_program, &c);
    if (rc != AMPK_OK) { AMPK_MEMSET(emb, 0, (size_t)m->role_size[AMPK_ROLE_EMBEDDING_OUT]); return ampk_set_err(e, rc, "IMAGE_ENCODE execution failed"); }
    *oe = (const float *)(const void *)emb; *od = (int32_t)ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT); return AMPK_OK;
}
#else
int ampk_image_embed(ampk_model *m, const uint8_t *rgb, size_t l, int32_t w, int32_t h, int32_t s, const float **oe, int32_t *od, ampk_err *e) { (void)rgb; (void)l; (void)w; (void)h; (void)s; (void)oe; (void)od; return run_fail(e, m ? RUN_NO_VISION : RUN_NULL); }
#endif
#if defined(AMPK_SPEECH_STRONG) || defined(AMPK_VISION_STRONG)
/* Pool adapter of the Typed Alien-S attention leaf. Only profiles with an encoder build it, so text doesn't carry it. */
enum { AMPK_FA_STACK_BOUND = 12288 }; /* the most stack that the callback uses in any build, with its scratch and its leaf */
AMPK_INTERNAL int64_t ampk_full_attn_rows(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, AMPK_RW, AMPK_RW, int64_t begin, int64_t end, float scale);
typedef struct { int64_t stride[4], rows, heads, kv_heads, head_dim, t_src; } fa_geom;
typedef struct { const ampk_model *m; uint8_t *view[4]; int64_t len[4]; fa_geom g; float scale; } fa_ctx;
_Static_assert(sizeof(fa_geom) == 72u, "ampk_ops_full_attn_s.als geometry layout");
_Static_assert(AMPK_FA_STACK_BOUND + 2500 <= 16384, "attention stays on the stack that touch_stack in ampk_pool_s.als maps");
/* The stack-usage audit gives this callback its own frame ceiling. */
#if defined(__clang__)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wframe-larger-than"
#endif
static AMPK_COLD_OP int fa_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const fa_ctx *c = (const fa_ctx *)p; struct { float packed[1300], sums[1024]; } w;
    /* Count from the caller's stack pointer, because redzones, spills and outgoing arguments lie below the scratch. */
    if (c->m->record_sp && c->m->pool && tid > 0u) c->m->record_sp(c->m->pool, tid, (uintptr_t)__builtin_dwarf_cfa() - AMPK_FA_STACK_BOUND);
    return (int)ampk_full_attn_rows(c->view[0], c->len[0], c->view[1], c->len[1], c->view[2], c->len[2], c->view[3], c->len[3],
        &c->g, sizeof(c->g), w.packed, sizeof(w.packed), w.sums, sizeof(w.sums), begin, end, c->scale);
}
#if defined(__clang__)
#pragma clang diagnostic pop
#endif
/* Attend `rows` query rows, or the fixed query q_fixed, over the T_src rows of the key and value views. */
AMPK_INTERNAL AMPK_COLD_OP int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v, uint32_t v_out, uint32_t rows, float scale) {
    const uint32_t ids[4] = {v_q, v_k, v_v, v_out}; const ampk_prefix_info *pi = &m->pi;
    fa_ctx c = {.m = m, .scale = scale, .g = {.rows = rows, .heads = ampk_meta32(pi, AMPK_M_HEADS), .kv_heads = ampk_meta32(pi, AMPK_M_KV_HEADS),
        .head_dim = ampk_meta32(pi, AMPK_M_HEAD_DIM), .t_src = ampk_meta32(pi, AMPK_M_T_SRC)}};
    for (uint32_t i = 0u; i < 4u; i++) {
        int kv = i == 1u || i == 2u, fixed = !i && q_fixed;
        c.g.stride[i] = fixed ? 0 : ampk_enc_stride(m->plan_sec, ids[i]);
        c.view[i] = fixed ? (uint8_t *)(uintptr_t)q_fixed : view_row(m, ids[i], 0u);
        c.len[i] = ((kv ? c.g.t_src : c.g.rows) - 1) * c.g.stride[i] + 4 * (kv ? c.g.kv_heads : c.g.heads) * c.g.head_dim;
    }
    return ampk_run_par(m, ((rows + 3u) / 4u) * (uint32_t)c.g.kv_heads, fa_worker, &c, 0);
}
/* Dispatch ops with the same semantics in the speech and vision encoders. */
AMPK_INTERNAL AMPK_COLD_OP int ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r) {
    switch (r->op) {
        case AMPK_OP_LAYERNORM: case AMPK_OP_QUANT_A8: case AMPK_OP_MATMUL: case AMPK_OP_ADD: case AMPK_OP_GELU: case AMPK_OP_POS_EMBED:
            return ampk_exec_ops(m, r, 0u, (uint32_t)ampk_enc_rows(m->plan_sec, r->v[r->op == AMPK_OP_MATMUL]), 1);
        case AMPK_OP_ATTN:
            return (r->i[1] == 1u) ? ampk_full_attn(m, r->v[0], NULL, r->v[1], r->v[2], r->v[3], ampk_meta32(&m->pi, AMPK_M_T_SRC), r->f0) : AMPK_ERR_UNSUPPORTED;
        default: return AMPK_ERR_UNSUPPORTED;
    }
}
#endif
int ampk_prefill(ampk_model *m, const int32_t *t, int32_t n, ampk_err *e) {
    int64_t bad = ampk_run_prefill(MODEL(m), t, n);
    if (!bad && ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) bad = ampk_whisper_admit(m, t, n);
    if (bad) return run_fail(e, bad);
    /* Token and grammar checks precede the canonical-FP execution pass. */
    ampk_fenv_saved env; int rc = AMPK_OK; ampk_fenv_enter(&env);
    uint32_t cap = ampk_meta32(&m->pi, AMPK_M_P), count = (uint32_t)n, pos = m->committed_pos;
    for (uint32_t done = 0u, k; rc == AMPK_OK && done < count; done += k, pos += k) {
        k = count - done < cap ? count - done : cap;
        AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_TOKENS_IN], t + done, 4u * (size_t)k);
        AMPK_MEMCPY(m->role_ptr[AMPK_ROLE_TOKEN_HISTORY] + 4u * (size_t)pos, t + done, 4u * (size_t)k);
#if !defined(__wasm__)
        if (m->metal_active && m->metal_exec_step) { rc = m->metal_exec_step(m, pos, k, done + k == count); continue; }
#endif
        rc = ampk_exec_step(m, pos, k, done + k == count);
    }
    ampk_fenv_leave(&env); return run_end(m, e, ampk_run_commit(MODEL_FULL(m), n, rc), rc);
}
int ampk_append(ampk_model *m, int32_t token, ampk_err *e) { return ampk_prefill(m, &token, 1, e); }
static int sample_logits(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) {
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
#if !defined(__wasm__)
    if (m->metal_sample_argmax && ampk_run_greedy(MODEL_FULL(m), s, sizeof(*s))) {
        int rc = m->metal_sample_argmax(m, out);
        return rc == AMPK_OK ? rc : run_end(m, e, rc == AMPK_ERR_BACKEND ? RUN_MTL_CMD : RUN_MTL, rc);
    }
#endif
    return ampk_sample_core(m->role_ptr[AMPK_ROLE_LOGITS_OUT], m->role_ptr[AMPK_ROLE_LOGITS_OUT] ? vocab : 0, m->role_ptr[AMPK_ROLE_LOGIT_MASK], (vocab + 7ll) / 8,
                            m->role_ptr[AMPK_ROLE_TOKEN_HISTORY], 4ll * m->committed_pos, m->role_ptr[AMPK_ROLE_SAMPLER_SCRATCH], (int64_t)m->role_size[AMPK_ROLE_SAMPLER_SCRATCH],
                            s, (int64_t)sizeof(*s), m->committed_pos, out, e, sample_texts);
}
AMPK_NOINLINE int run_sample(ampk_model *m, const ampk_sampling *s, int32_t *out, int decode, ampk_err *e) {
    int64_t bad = ampk_run_ready(MODEL(m), s && out, decode);
    if (!bad && ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) bad = ampk_whisper_admit(m, NULL, -decode);
    if (bad) return run_fail(e, bad);
    ampk_fenv_saved env; ampk_fenv_enter(&env); int rc = sample_logits(m, s, out, e); ampk_fenv_leave(&env); return rc;
}
int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) { return run_sample(m, s, out, 0, e); }
int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out_token, ampk_err *e) {
    int32_t tok = -1; int rc = run_sample(m, s, out_token ? &tok : NULL, 1, e);
    if (rc != AMPK_OK || (rc = ampk_append(m, tok, e)) != AMPK_OK) return rc;
    *out_token = tok; return AMPK_OK;
}
int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e) { return run_end(m, e, ampk_run_reset(MODEL(m), keep_pos), 0); }
const float *ampk_logits(const ampk_model *m, int32_t *out_vocab) {
    int32_t n = (int32_t)ampk_run_vocab(MODEL(m)); if (out_vocab) *out_vocab = n;
    return n ? (const float *)m->role_ptr[AMPK_ROLE_LOGITS_OUT] : NULL;
}
uint64_t ampk_test_model_kv_hash(const ampk_model *m) {
    ampk_xxh64_state st; ampk_xxh64_init(&st); int64_t i = 0, off;
    for (; (off = ampk_run_kv(MODEL(m), i)) >= 0; i++) ampk_xxh64_update(&st, m->r3_kv + off, (size_t)(m->committed_pos * m->lay.kv_row_bytes));
    return i ? ampk_xxh64_final(&st) : 0u;
}
int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e) {
    int rc = 0; int64_t st = ampk_run_audio(MODEL(m), pcm_16k, pcm_16k ? n_samples : 0);
    if (!st) { rc = ampk_fenv_call(ampk_exec_audio_encode, m); st = ampk_run_audio_end(MODEL_FULL(m), rc); }
    return run_end(m, e, st, rc);
}
int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e) {
    int rc = 0; int64_t st = ampk_run_vad(MODEL(m), pcm_512, pcm_512 && out_prob ? 512 : 0);
    if (!st) { rc = ampk_fenv_call(ampk_exec_vad_step, m); st = ampk_run_vad_end(MODEL_FULL(m), out_prob, rc); }
    return run_end(m, e, st, rc);
}
int ampk_vad_reset(ampk_model *m, ampk_err *e) { return run_end(m, e, ampk_run_vad_reset(MODEL(m)), 0); }
uint32_t ampk_metal_active_profile(const ampk_model *m) { return (uint32_t)ampk_run_profile(MODEL(m)); }

#if !defined(__wasm__)
_Static_assert(sizeof(void *) == 8u, "ampk_metal_meta_s.als reads LP64 records");
/* Runtime shader qualification pins. The emulator checks the actual embedded bytes. */
#define AMPK_METAL_MSL_XXH64 0xfe531c1c59f8b074ULL
#define AMPK_MTL_COMPILE_TAG "safe-precise-nocontract"
/* The rejection reasons and the injected command failures that C names. ampk_metal_s.als lists all reasons. */
enum { AMPK_MTL_OK = 0, AMPK_MTL_REJ_FOOTPRINT = 27, AMPK_MTL_REJ_DEVICE_BIND = 30, AMPK_MTL_CMD_ERR_STEP = 1, AMPK_MTL_CMD_ERR_SAMPLE = 2 };
/* A qualification row, whose FTZ rules and envelope only the leaves read, and what a test injects: a host identity, a row or table, a device. */
typedef struct {
    const char *device_model_prefix, *gpu_family, *os_build; uint64_t msl_hash; const char *compile_opts_tag; uint64_t allowance_bytes;
    uint32_t profile, highest_apple_gpu_family; const char *mtl_device_name; uint8_t ftz[8]; uint64_t env[6];
} ampk_metal_qual_entry;
typedef struct {
    int active; const char *device_model, *os_build; int is_ios_on_mac, has_override_entry, skip_msl_hash_check, has_live_device_mock;
    uint32_t live_gpu_family; const char *live_device_name; ampk_metal_qual_entry override_entry; const ampk_metal_qual_entry *custom_table; size_t custom_table_count;
} ampk_metal_test_env;
typedef void (*ampk_metal_create_cb_fn)(void *ctx); typedef int (*ampk_metal_footprint_hook_fn)(void *ctx, uint64_t *out_bytes);
AMPK_INTERNAL void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason, uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe);
/* Section 8.4 Metal metadata boundary. ampk_metal_meta_s.als owns qualification, eligibility, stats and emulated commands.
 * C keeps the blocking open and hook mutexes, the test hooks, the host probe, and every call into a test callback. */
#if __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING) && __has_include(<pthread.h>)
#include <pthread.h>
static pthread_mutex_t g_mtl_open_mu = PTHREAD_MUTEX_INITIALIZER, g_mtl_hook_mu = PTHREAD_MUTEX_INITIALIZER;
AMPK_INTERNAL void ampk_metal_open_lock(void) { pthread_mutex_lock(&g_mtl_open_mu); } AMPK_INTERNAL void ampk_metal_open_unlock(void) { pthread_mutex_unlock(&g_mtl_open_mu); }
AMPK_NOINLINE void mtl_hlock(void) { pthread_mutex_lock(&g_mtl_hook_mu); } AMPK_NOINLINE void mtl_hunlock(void) { pthread_mutex_unlock(&g_mtl_hook_mu); }
#define MTL_LOCKED(body) do { mtl_hlock(); body; mtl_hunlock(); } while (0)
#else
AMPK_INTERNAL void ampk_metal_open_lock(void) {} AMPK_INTERNAL void ampk_metal_open_unlock(void) {}
#define MTL_LOCKED(body) do { body; } while (0)
#endif
static ampk_metal_test_env g_test_env; static uint64_t g_test_max_buf = 0u; static uint32_t g_test_cmd_err_mask = 0u; static int g_test_cmd_err_oneshot = 0;
static ampk_metal_create_cb_fn g_test_create_cb = NULL; static ampk_metal_footprint_hook_fn g_test_fp_hook = NULL; static void *g_test_create_ctx = NULL, *g_test_fp_ctx = NULL;
#define MTL_SET1(fn, T, g) AMPK_INTERNAL void fn(T v) { MTL_LOCKED(g = v); }
#define MTL_SET2(fn, T1, g1, T2, g2) AMPK_INTERNAL void fn(T1 a, T2 b) { MTL_LOCKED(g1 = a; g2 = b); }
#define MTL_GET(fn, R, expr) AMPK_INTERNAL R fn(void) { R r; MTL_LOCKED(r = (expr)); return r; }
AMPK_INTERNAL void ampk_metal_test_set_env_hook(const ampk_metal_test_env *e) { MTL_LOCKED(if (e && e->active) g_test_env = *e; else AMPK_MEMSET(&g_test_env, 0, sizeof(g_test_env))); }
MTL_SET1(ampk_metal_test_set_max_buf_hook, uint64_t, g_test_max_buf) MTL_SET2(ampk_metal_test_set_cmd_err_hook, uint32_t, g_test_cmd_err_mask, int, g_test_cmd_err_oneshot)
MTL_SET2(ampk_metal_test_set_create_cb, ampk_metal_create_cb_fn, g_test_create_cb, void *, g_test_create_ctx) MTL_SET2(ampk_metal_test_set_footprint_hook, ampk_metal_footprint_hook_fn, g_test_fp_hook, void *, g_test_fp_ctx)
MTL_GET(ampk_metal_test_get_max_buf_hook, uint64_t, g_test_max_buf) MTL_GET(ampk_metal_test_has_footprint_hook, int, g_test_fp_hook != NULL)
MTL_GET(ampk_metal_test_skip_msl_hash, int, g_test_env.active ? g_test_env.skip_msl_hash_check : 0)
AMPK_INTERNAL int ampk_metal_test_consume_cmd_err(uint32_t target) { int hit; MTL_LOCKED(hit = (g_test_cmd_err_mask & target) != 0u; if (hit && g_test_cmd_err_oneshot) g_test_cmd_err_mask &= ~target); return hit; }
AMPK_INTERNAL void ampk_metal_test_notify_create(void) { ampk_metal_create_cb_fn cb; void *ctx; MTL_LOCKED(cb = g_test_create_cb; ctx = g_test_create_ctx); if (cb) cb(ctx); }
AMPK_INTERNAL int ampk_metal_test_measure_footprint(uint64_t *out_bytes) { ampk_metal_footprint_hook_fn fn; void *ctx; MTL_LOCKED(fn = g_test_fp_hook; ctx = g_test_fp_ctx); return (fn && out_bytes) ? fn(ctx, out_bytes) : 0; }
AMPK_INTERNAL int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name) { int hit; MTL_LOCKED(hit = g_test_env.active && g_test_env.has_live_device_mock; if (hit) { if (out_fam) *out_fam = g_test_env.live_gpu_family; if (out_name) *out_name = g_test_env.live_device_name; }); return hit; }
#undef MTL_GET
#undef MTL_SET2
#undef MTL_SET1
#if defined(__APPLE__)
#if __has_include(<TargetConditionals.h>)
#include <TargetConditionals.h>
#endif
#if (defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE) || defined(__ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__)
#define MTL_HW_MODEL "hw.machine"
#else
#define MTL_HW_MODEL "hw.model"
#endif
int sysctlbyname(const char *, void *, size_t *, void *, size_t);
static void mtl_probe_id(const char *key, char *out) { size_t len = 63u; out[sysctlbyname(key, out, &len, NULL, 0u) == 0 && len < 64u ? len : 0u] = 0; }
#endif
AMPK_INTERNAL int64_t ampk_mtl_e3_fp_over_limit(int64_t, int64_t, int64_t, int64_t), ampk_mtl_plan_reason(const ampk_model *, const void *env, void *demand), ampk_mtl_match(const char *, const char *, int64_t, int64_t),
    ampk_mtl_prefix_eligible(const ampk_prefix_info *, int64_t, int64_t, const ampk_budget_info *, const ampk_open_opts *, ampk_metal_qual_entry *, ampk_budget_info *, uint64_t, const char *, const ampk_metal_test_env *),
    ampk_mtl_init_check(const ampk_model *, const ampk_metal_qual_entry *, uint64_t, const char *, int64_t), ampk_mtl_init_limits(const ampk_model *, const ampk_metal_qual_entry *, uint64_t *, uint64_t), ampk_mtl_sample_argmax(const ampk_model *, void *, int32_t *);
AMPK_INTERNAL void *ampk_mtl_begin_cmd(const ampk_model *); AMPK_INTERNAL void ampk_mtl_close(ampk_model *);
/* No device is qualified yet: the built-in table has no rows. */
AMPK_INTERNAL const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *count) { static ampk_metal_qual_entry table[1]; if (count) *count = 0u; return table; }
static int mtl_report(uint32_t *out, int64_t reason) { if (out) *out = (uint32_t)reason; return reason == AMPK_MTL_OK; }
AMPK_INTERNAL int ampk_metal_plan_eligible(const ampk_model *m, const void *env, void *dem, uint32_t *r) { return mtl_report(r, ampk_mtl_plan_reason(m, env, dem)); }
AMPK_INTERNAL int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t w, int ios, const ampk_budget_info *cpu, const ampk_open_opts *o, ampk_metal_qual_entry *qe, ampk_budget_info *b, uint32_t *r) {
    ampk_metal_test_env env; MTL_LOCKED(env = g_test_env);
#if defined(__APPLE__)
    char dev[64], os[64];
    if (!env.has_override_entry && !env.device_model && !env.os_build) {
        mtl_probe_id(MTL_HW_MODEL, dev); mtl_probe_id("kern.osversion", os); env.device_model = dev; env.os_build = os;
    }
#endif
    if (env.has_override_entry) { env.custom_table = &env.override_entry; env.custom_table_count = 1u; }
    else if (!env.custom_table) env.custom_table = ampk_metal_qual_table(&env.custom_table_count);
    return mtl_report(r, ampk_mtl_prefix_eligible(pi, w, ios, cpu, o, qe, b, AMPK_METAL_MSL_XXH64, AMPK_MTL_COMPILE_TAG, &env));
}
#if !defined(__APPLE__)
AMPK_INTERNAL int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) {
    static const char errors[] = "invalid Metal init arguments\0invalid Metal qualification profile or binding\0plan outside Metal eligibility or envelope\0"
        "Metal MSL hash or compile options tag mismatch\0Metal init footprint query failed\0live Metal device family or name mismatch\0Metal init footprint allowance overflow\0"
        "weight span exceeds Metal maxBufferLength\0slab exceeds Metal maxBufferLength\0Metal init footprint exceeded allowance";
    const char *name = NULL; uint64_t before = 0u, after = 0u, limits[2]; uint32_t family = 0u; int code = AMPK_ERR_ARG; int64_t rc = 0;
    if (oc) *oc = 0;
    if (m && qe) {
        ampk_metal_open_lock();
        int fp = ampk_metal_test_has_footprint_hook();
        rc = ampk_mtl_init_check(m, qe, AMPK_METAL_MSL_XXH64, AMPK_MTL_COMPILE_TAG, ampk_metal_test_skip_msl_hash());
        if (!rc && fp && !ampk_metal_test_measure_footprint(&before)) rc = AMPK_MTL_REJ_FOOTPRINT << 8 | 4;
        if (!rc) {
            if (oc) { *oc = 1; } ampk_metal_test_notify_create();
            rc = ampk_metal_test_get_live_device_mock(&family, &name) && (family != qe->highest_apple_gpu_family || !ampk_mtl_match(name, qe->mtl_device_name, 0, 0))
                ? AMPK_MTL_REJ_DEVICE_BIND << 8 | 5 : ampk_mtl_init_limits(m, qe, limits, ampk_metal_test_get_max_buf_hook());
        }
        for (int tries = 0; !rc && fp && (!ampk_metal_test_measure_footprint(&after) || ampk_mtl_e3_fp_over_limit((int64_t)limits[0], 0, (int64_t)before, (int64_t)after)); tries++)
            if (tries) rc = AMPK_MTL_REJ_FOOTPRINT << 8 | 9;
        if (!rc) m->metal_ctx = (void *)(uintptr_t)1u;
        ampk_metal_fill_stats(&m->metal_stats, !rc, (uint32_t)(rc >> 8), !rc || (rc & 255) > 4, 0u, qe); /* messages 5.. follow the create hook */
        ampk_metal_open_unlock();
        if (!rc) return AMPK_OK;
        code = rc >> 8 == AMPK_MTL_REJ_FOOTPRINT ? AMPK_ERR_MEMORY : AMPK_ERR_UNSUPPORTED;
    }
    return ampk_set_err(e, code, run_string(errors, (uint32_t)(rc & 255) + 1u));
}
static void *mtl_begin_cmd(const ampk_model *m, uint32_t target) { void *ctrl = ampk_mtl_begin_cmd(m); return ctrl && !ampk_metal_test_consume_cmd_err(target) ? ctrl : NULL; }
AMPK_INTERNAL int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { return mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_STEP) ? ampk_exec_step(m, p, n, rt) : AMPK_ERR_BACKEND; }
AMPK_INTERNAL int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { void *ctrl = ot ? mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_SAMPLE) : NULL; return ctrl ? (int)ampk_mtl_sample_argmax(m, ctrl, ot) : AMPK_ERR_BACKEND; }
AMPK_INTERNAL void ampk_metal_close(ampk_model *m) { ampk_mtl_close(m); }
#elif !defined(AMPK_METAL_APPLE_STRONG)
__attribute__((weak)) AMPK_INTERNAL int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) { (void)m; (void)qe; if (oc) *oc = 0; return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "ampk_metal_host_s.o not linked"); }
__attribute__((weak)) AMPK_INTERNAL int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { (void)m; (void)p; (void)n; (void)rt; return AMPK_ERR_BACKEND; }
__attribute__((weak)) AMPK_INTERNAL int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { (void)m; (void)ot; return AMPK_ERR_BACKEND; }
__attribute__((weak)) AMPK_INTERNAL void ampk_metal_close(ampk_model *m) { ampk_mtl_close(m); }
#endif
#undef MTL_LOCKED
#endif
