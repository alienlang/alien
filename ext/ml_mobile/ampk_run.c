/* AMPK callback, FP environment and error bridge for the model state machines in ampk_run_s.als. */
#include "ampk_rt_internal.h"
#if defined(AMPK_SPEECH_STRONG)
#include "ampk_speech_abi.h"
#endif
#if defined(__clang__)
#define RUN_MINSIZE __attribute__((minsize))
#else
#define RUN_MINSIZE
#endif
#define RUN_COLD AMPK_NOINLINE RUN_MINSIZE

AMPK_INTERNAL int64_t ampk_xxh64_e11_init(AMPK_RW), ampk_xxh64_e11_update(AMPK_RW, AMPK_RW, AMPK_RO), ampk_xxh64_e11_final(AMPK_RO);
AMPK_INTERNAL int64_t ampk_open_vis_ws(int64_t s);
AMPK_INTERNAL int64_t ampk_open_layout(uint8_t *l_base, int64_t l_len, const uint8_t *s_base, int64_t s_len,
    const uint8_t *m_base, int64_t m_len, const uint8_t *o_base, int64_t o_len, uint8_t *b_base, int64_t b_len);
AMPK_INTERNAL int64_t ampk_open_programs(const uint8_t *p_base, int64_t p_len, uint8_t *idx_base, int64_t idx_len,
    int64_t kind);
AMPK_INTERNAL int64_t ampk_run_init(AMPK_RW, AMPK_RO), ampk_run_sync(AMPK_RW), ampk_run_prefill(AMPK_RO, int64_t n),
    ampk_run_commit(AMPK_RW, int64_t n, int64_t rc), ampk_run_ready(AMPK_RO, int64_t args, int64_t decode),
    ampk_run_reset(AMPK_RW, int64_t keep), ampk_run_audio(AMPK_RW, const float *pcm, int64_t n),
    ampk_run_audio_end(AMPK_RW, int64_t rc), ampk_run_vad(AMPK_RO, const float *pcm, int64_t n),
    ampk_run_vad_end(AMPK_RO, float *out, int64_t rc), ampk_run_vad_reset(AMPK_RO), ampk_run_vocab(AMPK_RO),
    ampk_run_profile(AMPK_RO), ampk_run_kv(AMPK_RO, int64_t i);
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
    "1invalid sampling arguments\0" "0Metal argmax command buffer failed\0" "0Metal argmax failed\0" "1token iterator failed";
enum {
    RUN_NULL = 7, RUN_PREFILL = 10, RUN_TOKEN, RUN_GRAMMAR, RUN_HEADER = 16, RUN_PROGRAM = 31, RUN_HISTORY, RUN_READER, RUN_SIZE, RUN_PREFIX,
    RUN_CHECK, RUN_SHORT, RUN_TRAILING, RUN_HASH, RUN_NO_SPEECH, RUN_NO_VISION, RUN_SAMPLING, RUN_MTL_CMD, RUN_MTL, RUN_ITER
};

/* Finish an entry point: clear the roles a status names (bit 8 is Region 3), then report its message. */
RUN_COLD int run_end(ampk_model *m, ampk_err *e, int64_t status, int rc) {
    for (uint32_t r = 0, roles = (uint32_t)(status >> 8); roles; r++, roles >>= 1) {
        void *p = r ? m->role_ptr[r] : m->r3_kv; uint64_t n = r ? m->role_size[r] : m->lay.r3_size;
        if ((roles & 1u) && p && n) AMPK_MEMSET(p, 0, (size_t)n);
    }
    const char *s = run_text; uint32_t k = status & 255; if (!k) return AMPK_OK;
    while (--k) while (*s++) {}
    return ampk_set_err(e, *s == '0' ? rc : *s - '0', s + 1);
}
#define run_fail(e, k) run_end(NULL, (e), (k), 0)
void ampk_xxh64_init(ampk_xxh64_state *s) { ampk_xxh64_e11_init(s, sizeof(*s)); }
void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len) {
    if (len) ampk_xxh64_e11_update(s, sizeof(s->v), (uint8_t *)s + sizeof(s->v), 44, data, (int64_t)len);
}
uint64_t ampk_xxh64_final(const ampk_xxh64_state *s) { return (uint64_t)ampk_xxh64_e11_final(s, sizeof(*s)); }
int ampk_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    for (size_t done = 0u, got; done < n; done += got)
        if (ampk_read_once(r, off + done, dst + done, n - done, &got) || !got || got > n - done) return 0;
    return 1;
}
RUN_MINSIZE int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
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
RUN_MINSIZE int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *o, uint64_t base,
                                    uint64_t stack_or_retained, ampk_layout *lay, ampk_budget_info *bi, ampk_err *e) {
    uint64_t sizes[13] = {0};
    for (unsigned k = 1; k <= 6; ++k) if (pi->idx[k] >= 0) sizes[k-1] = pi->sec[pi->idx[k]].size;
    sizes[6] = base; sizes[7] = ampk_per_thread_scratch(pi); sizes[8] = ampk_plan_work_bytes(pi);
    if (sizes[5]) sizes[9] = ampk_tok_vocab_idx_bytes(ampk_meta32(pi, AMPK_M_ARCH), ampk_meta32(pi, AMPK_M_VOCAB),
                                                      ampk_meta32(pi, AMPK_M_MERGES));
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION)
        sizes[10] = (uint64_t)ampk_open_vis_ws(ampk_meta32(pi, AMPK_M_IMAGE_SIZE));
    sizes[12] = stack_or_retained;
#if defined(__wasm__)
    sizes[11] = ampk_wasm_initial_extent();
#endif
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    return run_fail(e, ampk_open_layout((void *)lay, sizeof(*lay), (const void *)sizes, sizeof(sizes), pi->meta, AMPK_META_PREFIX_BYTES,
        (const void *)(o ? o : &(ampk_open_opts){0}), sizeof(*o), (void *)bi, bi ? sizeof(*bi) : 0));
}
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
#define IDX offsetof(ampk_model, step_first_op)
_Static_assert(P(ampk_model, step_first_op, IDX, 4u) && P(ampk_model, step_op_count, IDX + 4u, 4u) &&
    P(ampk_model, audio_first_op, IDX + 8u, 4u) && P(ampk_model, audio_op_count, IDX + 12u, 4u) &&
    P(ampk_model, vad_first_op, IDX + 16u, 4u) && P(ampk_model, vad_op_count, IDX + 20u, 4u) &&
    P(ampk_model, image_first_op, IDX + 24u, 4u) && P(ampk_model, image_op_count, IDX + 28u, 4u) &&
    AMPK_P_PROGRAMS==0 && AMPK_PLAN_HEADER==16 &&
    AMPK_PROGRAM_ENTRY==16 && AMPK_PG_KIND==0 && AMPK_PG_FIRST==4 && AMPK_PG_COUNT==8 && AMPK_PROG_STEP==1 &&
    AMPK_PROG_AUDIO_ENCODE==2 && AMPK_PROG_VAD_STEP==3 && AMPK_PROG_IMAGE_ENCODE==4 && AMPK_KIND_TEXT==1 &&
    AMPK_KIND_WHISPER==2 && AMPK_KIND_VAD==3 && AMPK_KIND_VISION==4, "ampk_open_programs ABI");
#undef IDX
#undef P
RUN_MINSIZE int ampk_init_roles(ampk_model *m, ampk_err *e) {
    int64_t bad = ampk_run_init(MODEL_FULL(m), m->memplan_sec, (int64_t)m->pi.sec[m->pi.idx[AMPK_SEC_MEMPLAN]].size);
    uint8_t *idx = (uint8_t *)m + offsetof(ampk_model, step_first_op);
    if (!bad && !ampk_open_programs(m->plan_sec, m->pi.sec[m->pi.idx[AMPK_SEC_PLAN]].size, idx, 32,
                                    ampk_meta32(&m->pi, AMPK_M_MODEL_KIND))) bad = RUN_PROGRAM;
    return run_end(m, e, bad, 0);
}
#define AMPK_WEAK __attribute__((weak, noinline))
#if !defined(AMPK_SPEECH_STRONG)
AMPK_WEAK int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *t, uint64_t l, ampk_err *e) { (void)m; (void)t; (void)l; return run_fail(e, RUN_NO_SPEECH); }
AMPK_WEAK uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *w, uint32_t s, int32_t t, uint32_t i, uint32_t *oh, int *on) { (void)w; (void)s; (void)t; (void)i; (void)oh; (void)on; return UINT32_MAX; }
AMPK_WEAK uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *w, const int32_t *h, uint32_t l, uint32_t *oh, int *on) { (void)w; (void)h; (void)l; if (oh) *oh = 0u; if (on) *on = 0; return UINT32_MAX; }
AMPK_WEAK int ampk_whisper_grammar_accept(const ampk_whisper_meta *w, const int32_t *h, uint32_t c, const int32_t *a, uint32_t n) { (void)w; (void)h; (void)c; (void)a; (void)n; return 0; }
AMPK_WEAK int ampk_exec_logit_rules(ampk_model *m, uint32_t t) { (void)m; (void)t; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t l, float s, uint32_t n) { (void)m; (void)v; (void)l; (void)s; (void)n; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_audio_encode(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_vad_step(ampk_model *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
#else
/* The typed leaf returns a diagnostic index. The public error object is output-only. */
AMPK_INTERNAL int ampk_whisper_meta_check(ampk_model *m, const uint8_t *tail, uint64_t len, uint64_t raw_len);
RUN_MINSIZE int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t n, ampk_err *e) {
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
    int rc = ampk_whisper_meta_check(m, tail, len, n);
    if (rc == 0) return AMPK_OK;
    const char *msg = errors;
    for (int i = 1; i < rc; i++) {
        while (*msg) msg++;
        msg++;
    }
    return ampk_set_err(e, rc == 31 ? AMPK_ERR_ARG : AMPK_ERR_FORMAT, msg);
}

/* Speech and VAD programs. Typed Alien-S can neither call C nor take a leaf's address, so this bridge owns the thread
 * pool callback, the tier-dispatched GEMM and KV store, and the ops shared with the text and vision executors. */
typedef struct { uint32_t op, flags, mode, phase, items, floor; int64_t kv; uint64_t kv_size; uint32_t ints[12]; uint64_t views[12]; } ampk_speech_op;
typedef struct {
    uint64_t base[4]; uint32_t kind, rows, outs, dim; float floor; uint32_t pad;
    const float *w, *bias, *x[32]; float *y[32];
} ampk_speech_tile;
_Static_assert(sizeof(ampk_speech_op) == 184u && offsetof(ampk_speech_op, kv) == 24u && offsetof(ampk_speech_op, kv_size) == 32u &&
               offsetof(ampk_speech_op, mode) == 8u && offsetof(ampk_speech_op, phase) == 12u &&
               offsetof(ampk_speech_op, items) == 16u && offsetof(ampk_speech_op, floor) == 20u &&
               offsetof(ampk_speech_op, ints) == 40u && offsetof(ampk_speech_op, views) == 88u &&
               offsetof(ampk_speech_tile, kind) == 32u && offsetof(ampk_speech_tile, rows) == 36u &&
               offsetof(ampk_speech_tile, outs) == 40u && offsetof(ampk_speech_tile, dim) == 44u &&
               offsetof(ampk_speech_tile, floor) == 48u && offsetof(ampk_speech_tile, w) == 56u &&
               offsetof(ampk_speech_tile, y) == 56u + 34u * sizeof(void *) && AMPK_ROWS_ONE == 2 && AMPK_DT_F16 == 1 &&
               AMPK_OPF_BIAS == 4u && AMPK_OPF_CONV_PAD1 == 16u && AMPK_OPF_PAD_ZERO_R == 16u && AMPK_MEL_MIN_BITS == 0x2EDBE6FFu &&
               AMPK_STFT_N_FFT == 400u && AMPK_STFT_HOP == 160u && AMPK_OP_RELU == 12 && AMPK_OP_LSTM == 29, "ampk_ops_speech_s ABI");
AMPK_INTERNAL int64_t ampk_speech_next(void *op, int64_t op_len, const void *meta, const void *plan, const void *mem, const void *ten,
                                       float *arena, int64_t an, const float *weights, int64_t wn, int64_t index, int64_t vad);
AMPK_INTERNAL int64_t ampk_speech_task(const void *op, int64_t op_len, void *tile, int64_t tile_len, float *arena, int64_t an,
                                       const float *weights, int64_t wn, float *scratch, int64_t sn, float *work, int64_t work_n,
                                       float *twiddles, int64_t tn, int64_t pos, int64_t end);
typedef struct { ampk_speech_op op; const ampk_model *m; float *arena; int64_t an; const float *weights; int64_t wn; } speech_ctx;
RUN_MINSIZE static int speech_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const speech_ctx *c = (const speech_ctx *)p; const ampk_model *m = c->m; float work[2400]; ampk_speech_tile t;
    float *scratch = (float *)(void *)(m->r4_scratch + (uint64_t)tid * m->lay.per_thread_scratch);
    t.base[0] = (uintptr_t)c->arena; t.base[1] = (uintptr_t)c->weights; t.base[2] = (uintptr_t)scratch; t.base[3] = (uintptr_t)work;
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&work[0]);
    for (int64_t pos = begin; pos < (int64_t)end;) {
        int rc = AMPK_OK; t.kind = 0u; t.bias = NULL;
        pos = ampk_speech_task(&c->op, sizeof(c->op), &t, sizeof(t), c->arena, c->an, c->weights, c->wn, scratch,
                               (int64_t)(m->lay.per_thread_scratch / 4u), work, 2400, work + 1600, 800, pos, end);
        if (pos < 0) return (int)-pos;
        if (t.kind == 1u) rc = ampk_gemm_f32_4x4_tile(m, t.w, t.bias, t.x, t.y, t.rows, 0u, t.outs, t.dim, t.floor);
        else if (t.kind == 3u) ampk_dot_f32_mt(t.w, t.x, t.rows, t.dim, t.y[0]);
        else if (t.kind == 2u) for (uint32_t k = 0u; k < t.rows && rc == AMPK_OK; k++) rc = ampk_store_kv_row(m, t.x[k], (uint8_t *)t.y[k], t.dim, t.outs);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
RUN_MINSIZE static int speech_program(const ampk_model *m, uint32_t first, uint32_t count, int vad) {
    const uint8_t *kv = m->role_ptr[AMPK_ROLE_ENCODER_KV];
    speech_ctx c = {.m = m, .arena = (float *)(void *)m->r2_static, .an = (int64_t)(ampk_le64(m->memplan_sec + AMPK_MP_REGION) / 4u),
                    .weights = (const float *)(const void *)m->weights_base, .wn = (int64_t)(m->weights_size / 4u)};
    c.op.kv = kv ? (int64_t)(kv - m->r2_static) : -1;
    c.op.kv_size = m->role_size[AMPK_ROLE_ENCODER_KV];
    for (uint32_t i = 0u; i < count; i++) {
        c.op.phase = 0u;
        do {
            int rc = (int)ampk_speech_next(&c.op, sizeof(c.op), m->pi.meta, m->plan_sec, m->memplan_sec, m->tensors_sec,
                                           c.arena, c.an, c.weights, c.wn, (int64_t)first + i, vad);
            if (rc == AMPK_OK && c.op.mode == 3u) {
                ampk_op_rec r; ampk_decode_op_rec(ampk_plan_ops_base(m) + 64ull * (first + i), &r); rc = ampk_exec_encoder_common_op(m, &r);
            } else if (rc == AMPK_OK) rc = (c.op.mode == 2u) ? ampk_run_par(m, c.op.items, speech_worker, &c) : speech_worker(&c, 0u, 0u, c.op.items);
            if (rc != AMPK_OK) return rc;
        } while (c.op.phase == 1u);
    }
    return AMPK_OK;
}
RUN_MINSIZE int ampk_exec_audio_encode(ampk_model *m) { return speech_program(m, m->audio_first_op, m->audio_op_count, 0); }
RUN_MINSIZE int ampk_exec_vad_step(ampk_model *m) { return speech_program(m, m->vad_first_op, m->vad_op_count, 1); }
RUN_MINSIZE int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n) {
    const uint8_t *kv = m->role_ptr[AMPK_ROLE_ENCODER_KV]; uint32_t src = ampk_meta32(&m->pi, AMPK_M_T_SRC), dim = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint64_t row = (ampk_meta32(&m->pi, AMPK_M_KV_FORMAT) == AMPK_DT_F16) ? 2ull * dim : 34ull * (dim / 32u);
    uint64_t head = src * row, side = ampk_meta32(&m->pi, AMPK_M_KV_HEADS) * head;
    return kv ? ampk_op_kv_attn(m, v, kv, 2u * side, side, head, row, layer, scale, 0u, n, 0, src) : AMPK_ERR_BACKEND;
}
#endif
#if defined(AMPK_VISION_STRONG)
/* ampk_ops_vision_s.als checks, resizes and runs the vision ops. C supplies what Typed Alien-S cannot call: the row
 * provider, the worker pool with its F32 tiles, the shared encoder ops and the FP bracket. */
_Static_assert(AMPK_VIS_MAX_EDGE == 4096u && AMPK_VIS_MAX_STRIDE == 1048576u && AMPK_ARCH_CLIP == 8 && AMPK_M_ARCH == 4u &&
    AMPK_M_EMBED == 44u && AMPK_M_T_SRC == 88u && AMPK_M_IMAGE_SIZE == 96u && AMPK_O_OPCODE == 0u && AMPK_O_INTS == 32u &&
    AMPK_OP_IMAGE_NORM == 30 && AMPK_OP_CLS_PREPEND == 32 && AMPK_OP_POOL == 33 && AMPK_OP_L2_NORM == 34 &&
    AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_BACKEND == 8, "ampk_ops_vision_s ABI");
AMPK_INTERNAL int64_t ampk_vis_admit(int64_t ready, int64_t w, int64_t h, int64_t edge, int64_t raw, int64_t stride, int64_t len, int64_t gap, int64_t cap),
    ampk_vis_resize_step(AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RO, AMPK_RW), ampk_vis_e10_patch_gather(AMPK_RO, AMPK_RW, int64_t s, int64_t ps, int64_t p0),
    ampk_vis_op(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RW, int64_t sin, int64_t sout);
typedef struct { const ampk_model *m; const float *w, *bias, *x[32]; float *y[32]; uint32_t mt, k, emb; } vis_tiles;
static int vis_tile_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid; const vis_tiles *c = (const vis_tiles *)p; uint32_t o_end = end * 4u > c->emb ? c->emb : end * 4u;
    return ampk_gemm_f32_4x4_tile(c->m, c->w, c->bias, c->x, c->y, c->mt, begin * 4u, o_end, c->k, 0.0f);
}
/* Gather up to 32 patches at a time into the larger of the vision workspace and one thread's scratch. */
RUN_COLD int vis_patch_embed(const ampk_model *m, const ampk_op_rec *r) {
    uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE), ps = ampk_meta32(&m->pi, AMPK_M_PATCH_SIZE), n = r->i[0];
    /* Open has already validated s and ps. Keep the scratch division total in internal callers too. */
    if (!ps) return AMPK_ERR_BACKEND;
    vis_tiles c = {.m = m, .w = ampk_view_ten_f32(m, r->v[1]), .bias = (r->fl & AMPK_OPF_BIAS) ? ampk_view_ten_f32(m, r->v[3]) : NULL,
                   .k = 3u * ps * ps, .emb = ampk_meta32(&m->pi, AMPK_M_EMBED)};
    int ws = m->lay.vis_ws_size > m->lay.per_thread_scratch;
    float *buf = (float *)(void *)(m->r4_scratch + (ws ? m->lay.vis_ws_off : 0u));
    uint64_t cap = (ws ? m->lay.vis_ws_size : m->lay.per_thread_scratch) / (4ull * c.k);
    if (!cap) return AMPK_ERR_BACKEND;
    uint32_t batch = cap > 32u ? 32u : (uint32_t)cap;
    const float *img = ampk_view_f32_row(m, r->v[0], 0u);
    for (uint32_t p = 0u; p < n; p += c.mt) {
        c.mt = n - p < batch ? n - p : batch;
        for (uint32_t j = 0u; j < c.mt; j++) {
            float *x = buf + (size_t)j * c.k; c.x[j] = x; c.y[j] = ampk_view_f32_row(m, r->v[2], p + j);
            if (!ampk_vis_e10_patch_gather(img, 3 * (int64_t)s * s, x, c.k, s, ps, p + j)) return AMPK_ERR_BACKEND;
        }
        int rc = ampk_run_par(m, (c.emb + 3u) / 4u, vis_tile_worker, &c);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
/* Bytes from the start of the first of n rows of w bytes in view v to the end of the last, or 0 past the buffer's end.
 * A validated region holds up to 4 GiB, so strided rows may span more than the 2^28 floats of one dense operand. */
static int64_t vis_span(const ampk_model *m, const uint8_t *v, uint64_t n, uint64_t w) {
    uint64_t room = ampk_le64(m->memplan_sec + AMPK_MEMPLAN_HEADER + 32ull * ampk_le32(v + AMPK_V_TARGET) + AMPK_B_SIZE) - ampk_le64(v + AMPK_V_OFFSET);
    uint64_t need = n ? (n - 1u) * ampk_le32(v + AMPK_V_STRIDE) + w : 0u;
    return need <= room ? (int64_t)need : 0;
}
/* IMAGE_NORM keeps its 1 KiB table at the start of R4: every vision model reserves at least one 12 KiB source row. */
RUN_COLD int vis_leaf_op(const ampk_model *m, const uint8_t *o, const ampk_op_rec *r) {
    int cls = r->op == AMPK_OP_CLS_PREPEND, norm = r->op == AMPK_OP_IMAGE_NORM; uint32_t vi = r->v[0], vo = r->v[1 + cls], s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE);
    const uint8_t *in = ampk_view_buf_row(m, vi, 0u), *pi = ampk_plan_view(m, vi), *po = ampk_plan_view(m, vo);
    /* Every op but CLS_PREPEND and the POOL mean reads one row, and every op but CLS_PREPEND writes one. */
    uint64_t emb = 4ull * ampk_meta32(&m->pi, AMPK_M_EMBED), w = norm ? 12ull * s * s : r->op == AMPK_OP_L2_NORM ? 4ull * r->i[0] : emb;
    uint64_t n = cls ? r->i[0] : r->op == AMPK_OP_POOL && r->i[0] ? ampk_meta32(&m->pi, AMPK_M_T_SRC) : 1u;
    /* Open validates the views, so these float spans point into R2 and R4. */
    return (int)ampk_vis_op(o, 64, m->pi.meta, AMPK_META_PREFIX_BYTES, in, vis_span(m, pi, n, norm ? w / 4u : w), in, r->i[0],
        cls ? ampk_view_ten_f32(m, r->v[1]) : NULL, cls ? (int64_t)emb : 0, ampk_view_f32_row(m, vo, 0u), vis_span(m, po, cls ? n + 1u : 1u, w) / 4,
        m->r4_scratch, 256, ampk_le32(pi + AMPK_V_STRIDE), ampk_le32(po + AMPK_V_STRIDE));
}
int ampk_exec_image_encode(ampk_model *m) {
    const uint8_t *o = ampk_plan_ops_base(m) + 64ull * m->image_first_op; int rc = AMPK_OK;
    for (uint32_t i = 0u; i < m->image_op_count && rc == AMPK_OK; i++, o += 64) {
        ampk_op_rec r; ampk_decode_op_rec(o, &r);
        if (r.op == AMPK_OP_PATCH_EMBED) rc = vis_patch_embed(m, &r);
        else if (r.op == AMPK_OP_POOL && r.i[0] == AMPK_POOL_PROBE) rc = ampk_full_attn(m, 0u, ampk_view_ten_f32(m, r.v[0]), r.v[1], r.v[2], r.v[3], 1u, r.f0);
        else rc = r.op >= AMPK_OP_IMAGE_NORM ? vis_leaf_op(m, o, &r) : ampk_exec_encoder_common_op(m, &r);
    }
    return rc;
}
typedef struct { ampk_model *m; const uint8_t *src; int64_t len; ampk_img_row_fn row; void *ctx; uint32_t w, h, stride; } vis_image;
/* A strided image is resized in one step. Otherwise each positive result asks for source row r - 1. */
static int vis_fenv_body(void *p) {
    vis_image *c = (vis_image *)p; ampk_model *m = c->m; uint32_t s = ampk_meta32(&m->pi, AMPK_M_IMAGE_SIZE);
    _Alignas(uint64_t) uint32_t st[16] = {ampk_meta32(&m->pi, AMPK_M_ARCH), s, c->w, c->h, c->stride}; uint8_t *ws = m->r4_scratch + m->lay.vis_ws_off;
    int64_t n = (int64_t)m->lay.vis_ws_size, r;
    while ((r = ampk_vis_resize_step(st, sizeof(st), ws, n, ws, n, c->src, c->len, m->role_ptr[AMPK_ROLE_RGB_IN], 3 * (int64_t)s * s)) > 0) {
        if (!c->row || !(c->src = c->row(c->ctx, (uint32_t)r - 1u, ws + st[5]))) return AMPK_ERR_ARG;
        c->len = 3 * (int64_t)c->w;
    }
    int rc = r ? (int)-r : ampk_exec_image_encode(m);
    return rc != AMPK_OK ? rc : ampk_check_finite_f32((const float *)(const void *)m->role_ptr[AMPK_ROLE_EMBEDDING_OUT], ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT));
}
RUN_COLD int vis_embed(vis_image *c, int32_t w, int32_t h, int32_t stride, const float **oe, int32_t *od, ampk_err *e) {
    static const char msg[][52] = {"model lacks vision IMAGE_ENCODE program", "invalid image size or null output",
        "image exceeds max_input", "null image or invalid row stride", "image buffer shorter than its extent",
        "image span outside the WebAssembly ingress buffer"};
    ampk_model *m = c->m; uint8_t *emb = m->role_ptr[AMPK_ROLE_EMBEDDING_OUT]; int64_t edge = AMPK_VIS_MAX_EDGE, gap = 0, cap = INT64_MAX;
#if defined(__wasm__)
    edge = m->wasm_max_input ? m->wasm_max_input : 2048u; cap = m->wasm_ingress_cap;
    gap = m->wasm_ingress_ptr ? (int64_t)(uintptr_t)c->src - (int64_t)(uintptr_t)m->wasm_ingress_ptr : -1;
#endif
    int64_t bad = ampk_vis_admit(ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION && m->image_op_count && m->role_ptr[AMPK_ROLE_RGB_IN] &&
        emb && m->lay.vis_ws_size, oe && od ? w : 0, h, edge, !c->row, c->src ? stride : 0, c->len, gap, cap);
    if (bad) return ampk_set_err(e, bad == 1 ? AMPK_ERR_UNSUPPORTED : AMPK_ERR_ARG, msg[bad - 1]);
    c->w = (uint32_t)w; c->h = (uint32_t)h; c->stride = (uint32_t)stride;
    int rc = ampk_fenv_call(vis_fenv_body, c);
    if (rc != AMPK_OK) { AMPK_MEMSET(emb, 0, (size_t)m->role_size[AMPK_ROLE_EMBEDDING_OUT]); return ampk_set_err(e, rc, "IMAGE_ENCODE execution failed"); }
    *oe = (const float *)(const void *)emb; *od = (int32_t)ampk_meta32(&m->pi, AMPK_M_EMBEDDING_OUT); return AMPK_OK;
}
int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb, size_t len, int32_t w, int32_t h, int32_t stride, const float **oe, int32_t *od, ampk_err *e) {
#if SIZE_MAX > INT64_MAX
    if (len > INT64_MAX) len = INT64_MAX;
#endif
    vis_image c = {.m = m, .src = rgb, .len = (int64_t)len}; return vis_embed(&c, w, h, stride, oe, od, e);
}
int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn row, void *ctx, int32_t w, int32_t h, const float **oe, int32_t *od, ampk_err *e) {
    if (!m || !row) return ampk_set_err(e, AMPK_ERR_ARG, "null model or row provider");
    vis_image c = {.m = m, .row = row, .ctx = ctx}; return vis_embed(&c, w, h, 0, oe, od, e);
}
#else
AMPK_WEAK int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb, size_t l, int32_t w, int32_t h, int32_t s, const float **oe, int32_t *od, ampk_err *e) { (void)m; (void)rgb; (void)l; (void)w; (void)h; (void)s; (void)oe; (void)od; return run_fail(e, RUN_NO_VISION); }
AMPK_WEAK int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn r, void *c, int32_t w, int32_t h, const float **oe, int32_t *od, ampk_err *e) { (void)m; (void)r; (void)c; (void)w; (void)h; (void)oe; (void)od; return run_fail(e, RUN_NO_VISION); }
#endif
#if defined(AMPK_SPEECH_STRONG) || defined(AMPK_VISION_STRONG)
/* Pool adapter of the Typed Alien-S attention leaf. Only profiles with an encoder build it, so text doesn't carry it. */
typedef struct { int64_t stride[4], rows, heads, kv_heads, head_dim, t_src; } fa_geom;
typedef struct { const ampk_model *m; uint8_t *view[4]; int64_t len[4]; fa_geom g; float scale; } fa_ctx;
_Static_assert(sizeof(fa_geom) == 72u, "ampk_ops_full_attn_s.als geometry layout");
_Static_assert(AMPK_FA_STACK_BOUND + 2500u <= AMPK_STACK_TOUCH_BYTES, "attention stays on touched worker stack");
/* The stack-usage audit gives this callback its own frame ceiling. */
#if defined(__clang__)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wframe-larger-than"
#endif
RUN_COLD int fa_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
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
AMPK_INTERNAL RUN_MINSIZE int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v, uint32_t v_out, uint32_t rows, float scale) {
    const uint32_t ids[4] = {v_q, v_k, v_v, v_out}; const uint8_t *meta = m->pi.meta;
    fa_ctx c = {.m = m, .scale = scale, .g = {.rows = rows, .heads = ampk_le32(meta + AMPK_M_HEADS), .kv_heads = ampk_le32(meta + AMPK_M_KV_HEADS),
        .head_dim = ampk_le32(meta + AMPK_M_HEAD_DIM), .t_src = ampk_le32(meta + AMPK_M_T_SRC)}};
    for (uint32_t i = 0u; i < 4u; i++) {
        int kv = i == 1u || i == 2u, fixed = !i && q_fixed;
        c.g.stride[i] = fixed ? 0 : ampk_le32(ampk_plan_view(m, ids[i]) + AMPK_V_STRIDE);
        c.view[i] = fixed ? (uint8_t *)(uintptr_t)q_fixed : ampk_view_buf_row(m, ids[i], 0u);
        c.len[i] = ((kv ? c.g.t_src : c.g.rows) - 1) * c.g.stride[i] + 4 * (kv ? c.g.kv_heads : c.g.heads) * c.g.head_dim;
    }
    return ampk_run_par(m, ((rows + 3u) / 4u) * (uint32_t)c.g.kv_heads, fa_worker, &c);
}
/* Shared 4x4 weight-reusing F32 GEMM tile used by MEL_LOG, CONV1D, and PATCH_EMBED (0-ULP bit-exact). */
AMPK_INTERNAL AMPK_COLD_OP int ampk_gemm_f32_4x4_tile(const ampk_model *m, const float *w, const float *bias, const float *const *xptrs,
                                         float *const *outs, uint32_t mt, uint32_t o_begin, uint32_t o_end, uint32_t kdim, float mel_min) {
    for (uint32_t o = o_begin; o < o_end; ) {
        uint32_t nr = (mt >= 4u && o + 4u <= o_end) ? 4u : 1u;
        const float *wptrs[4];
        for (uint32_t ri = 0u; ri < nr; ri++) wptrs[ri] = w + (size_t)(o + ri) * kdim;
        for (uint32_t tk = 0u; tk < mt; ) {
            uint32_t nt = (mt - tk >= 4u) ? 4u : (mt - tk); float y16[16];
            if (nr == 4u && nt == 4u) ampk_dot_f32_4x4(wptrs, xptrs + tk, kdim, y16);
            else for (uint32_t ri = 0u; ri < nr; ri++)
                if (nt == 1u) y16[ri * nt] = m->tier->dot_f32(wptrs[ri], xptrs[tk], kdim);
                else ampk_dot_f32_mt(wptrs[ri], xptrs + tk, nt, kdim, y16 + ri * nt);
            for (uint32_t ri = 0u; ri < nr; ri++) {
                float bv = bias ? bias[o + ri] : 0.0f;
                for (uint32_t j = 0u; j < nt; j++) {
                    float acc = bias ? (y16[ri * nt + j] + bv) : y16[ri * nt + j];
                    if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE;
                    if (mel_min > 0.0f) { acc = ampk_log10_f32(ampk_fmax(acc, mel_min)); if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE; }
                    outs[tk + j][o + ri] = acc;
                }
            }
            tk += nt;
        }
        o += nr;
    }
    return AMPK_OK;
}
/* Dispatch ops with the same semantics in the speech and vision encoders. */
AMPK_INTERNAL AMPK_COLD_OP int ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r) {
    switch (r->op) {
        case AMPK_OP_LAYERNORM: return ampk_op_norm(m, r->op, r->fl, r->v, r->i[0], r->f0, ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_QUANT_A8: return ampk_op_quant_a8(m, r->fl, r->v, r->i[0], ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_MATMUL: return ampk_op_matmul(m, r->fl, r->v, ampk_view_rows_static(m, r->v[1]));
        case AMPK_OP_ADD: case AMPK_OP_GELU: case AMPK_OP_POS_EMBED:
            return ampk_op_elem(m, r->op, r->fl, r->v, r->i[0], r->i[1], 0u, ampk_view_rows_static(m, r->v[0]));
        case AMPK_OP_ATTN:
            return (r->i[1] == 1u) ? ampk_full_attn(m, r->v[0], NULL, r->v[1], r->v[2], r->v[3], ampk_meta32(&m->pi, AMPK_M_T_SRC), r->f0) : AMPK_ERR_UNSUPPORTED;
        default: return AMPK_ERR_UNSUPPORTED;
    }
}
#endif
RUN_COLD int run_advance(const ampk_whisper_meta *w, ampk_wpg_cache *c, int32_t tok, uint32_t i) {
    uint32_t st = ampk_whisper_grammar_step(w, c->st, tok, i, &c->hdr_len, &c->has_nots);
    if (st == UINT32_MAX) return 0;
    if (st == AMPK_WPG_SAMPLED && i >= c->hdr_len && (uint32_t)tok > w->first_ts) c->last_ts = (uint32_t)tok;
    c->st = st; c->len = i + 1; return 1;
}
RUN_COLD uint32_t run_sync(ampk_model *m) {
    ampk_wpg_cache *c = &m->wpg; ampk_run_sync(MODEL_FULL(m));
    const int32_t *hist = (const int32_t *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    if (!hist) return (c->st = UINT32_MAX);
    while (c->len < m->committed_pos)
        if (!run_advance(&m->wm, c, hist[c->len], c->len)) return (c->st = UINT32_MAX);
    return c->st;
}
static int array_tok_iter(const void *ctx, uint32_t idx, int32_t *out) { *out = ((const int32_t *)ctx)[idx]; return 1; }
RUN_MINSIZE int ampk_prefill_iter(ampk_model *m, int32_t n, ampk_tok_iter_fn iter, const void *ctx, ampk_err *e) {
    int64_t bad = ampk_run_prefill(MODEL(m), iter ? n : 0); if (bad) return run_fail(e, bad);
    /* Validation and grammar callbacks precede the canonical-FP execution pass. */
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    for (int32_t i = 0; i < n; i++) {
        int32_t t = 0; if (!iter(ctx, (uint32_t)i, &t) || (uint32_t)t >= vocab) return run_fail(e, RUN_TOKEN);
    }
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER) {
        if (run_sync(m) == UINT32_MAX) return run_fail(e, RUN_HISTORY);
        ampk_wpg_cache tent = m->wpg;
        for (int32_t i = 0; i < n; i++) {
            int32_t t = 0; if (!iter(ctx, (uint32_t)i, &t)) return run_fail(e, RUN_ITER);
            if (!run_advance(&m->wm, &tent, t, m->committed_pos + (uint32_t)i)) return run_fail(e, RUN_GRAMMAR);
        }
        m->wpg_tent = tent;
    }
    int32_t *hist = (int32_t *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY], *in = (int32_t *)m->role_ptr[AMPK_ROLE_TOKENS_IN];
    uint32_t cap = ampk_meta32(&m->pi, AMPK_M_P), count = (uint32_t)n, pos = m->committed_pos;
    ampk_fenv_saved env; int rc = AMPK_OK; ampk_fenv_enter(&env);
    for (uint32_t done = 0, k; rc == AMPK_OK && done < count; done += k, pos += k) {
        k = count - done < cap ? count - done : cap;
        for (uint32_t i = 0; i < k; i++) {
            int32_t t = 0; if (!iter(ctx, done + i, &t)) { rc = AMPK_ERR_ARG; goto finish; }
            in[i] = hist[pos + i] = t;
        }
#if !defined(__wasm__)
        if (m->metal_active && m->metal_exec_step) { rc = m->metal_exec_step(m, pos, k, done + k == count); continue; }
#endif
        rc = ampk_exec_step(m, pos, k, done + k == count);
    }
finish:
    ampk_fenv_leave(&env); return run_end(m, e, ampk_run_commit(MODEL_FULL(m), n, rc), rc);
}
int ampk_prefill(ampk_model *m, const int32_t *t, int32_t n, ampk_err *e) { return t ? ampk_prefill_iter(m, n, array_tok_iter, t, e) : run_fail(e, RUN_PREFILL); }
int ampk_append(ampk_model *m, int32_t token, ampk_err *e) { return ampk_prefill(m, &token, 1, e); }
static int sample_logits(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) {
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
#if !defined(__wasm__)
    if (m->metal_active && m->metal_sample_argmax) {
        if (!ampk_validate_sampling_params(s, vocab)) return run_fail(e, RUN_SAMPLING);
        if (s->temperature == 0.0 && s->repetition_penalty == 1.0 && !m->role_ptr[AMPK_ROLE_LOGIT_MASK]) {
            int rc = m->metal_sample_argmax(m, out);
            return rc == AMPK_OK ? rc : run_end(m, e, rc == AMPK_ERR_BACKEND ? RUN_MTL_CMD : RUN_MTL, rc);
        }
    }
#endif
    return ampk_sample_core(m->role_ptr[AMPK_ROLE_LOGITS_OUT], m->role_ptr[AMPK_ROLE_LOGITS_OUT] ? vocab : 0, m->role_ptr[AMPK_ROLE_LOGIT_MASK], (vocab + 7ll) / 8,
                            m->role_ptr[AMPK_ROLE_TOKEN_HISTORY], 4ll * m->committed_pos, m->role_ptr[AMPK_ROLE_SAMPLER_SCRATCH], (int64_t)m->role_size[AMPK_ROLE_SAMPLER_SCRATCH],
                            s, (int64_t)sizeof(*s), m->committed_pos, out, e, AMPK_SAMPLE_TEXTS);
}
RUN_COLD int run_sample(ampk_model *m, const ampk_sampling *s, int32_t *out, int decode, ampk_err *e) {
    int64_t bad = ampk_run_ready(MODEL(m), s && out, decode); if (bad) return run_fail(e, bad);
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_WHISPER &&
        run_sync(m) - AMPK_WPG_HDR_DONE >= (uint32_t)(3 - decode)) return run_fail(e, RUN_HEADER + decode);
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
static int run_audio_program(void *model) { return ampk_exec_audio_encode(model); }
static int run_vad_program(void *model) { return ampk_exec_vad_step(model); }
RUN_MINSIZE int ampk_audio_encode(ampk_model *m, const float *pcm_16k, int32_t n_samples, ampk_err *e) {
    int rc = 0; int64_t st = ampk_run_audio(MODEL(m), pcm_16k, pcm_16k ? n_samples : 0);
    if (!st) { rc = ampk_fenv_call(run_audio_program, m); st = ampk_run_audio_end(MODEL_FULL(m), rc); }
    return run_end(m, e, st, rc);
}
RUN_MINSIZE int ampk_vad_step(ampk_model *m, const float *pcm_512, float *out_prob, ampk_err *e) {
    int rc = 0; int64_t st = ampk_run_vad(MODEL(m), pcm_512, pcm_512 && out_prob ? 512 : 0);
    if (!st) { rc = ampk_fenv_call(run_vad_program, m); st = ampk_run_vad_end(MODEL_FULL(m), out_prob, rc); }
    return run_end(m, e, st, rc);
}
int ampk_vad_reset(ampk_model *m, ampk_err *e) { return run_end(m, e, ampk_run_vad_reset(MODEL(m)), 0); }
int ampk_image_embed(ampk_model *m, const uint8_t *rgb8, size_t len, int32_t w, int32_t h, int32_t stride, const float **out_emb, int32_t *out_dim, ampk_err *e) {
    return m ? ampk_exec_image_embed(m, rgb8, len, w, h, stride, out_emb, out_dim, e) : run_fail(e, RUN_NULL);
}
uint32_t ampk_metal_active_profile(const ampk_model *m) { return (uint32_t)ampk_run_profile(MODEL(m)); }

#if !defined(__wasm__)
/* Section 8.4 Metal metadata boundary. ampk_metal_meta_s.als owns qualification, eligibility, stats and emulated commands.
 * C keeps the blocking open and hook mutexes, the test hooks, the host probe, and every call into a test callback. */
#define P(T,f,o,s) (offsetof(T,f)==(o)&&sizeof(((const T*)0)->f)==(s))
typedef ampk_budget_info B0; typedef ampk_metal_envelope E0; typedef ampk_metal_plan_demand M0; typedef ampk_metal_open_stats S0; typedef ampk_metal_qual_entry Q0; typedef ampk_metal_test_env T0; typedef ampk_model D1; typedef ampk_open_opts U0;
_Static_assert(sizeof(B0)==88u&&P(B0,total_bytes,0u,8u)&&P(B0,measured_bytes,16u,8u)&&P(B0,cgroup_bytes,24u,8u)&&P(B0,margin_bytes,32u,8u)&&P(B0,mapped_weights_bytes,56u,8u)&&P(U0,margin_bytes,24u,8u)&&P(U0,metal_profile_policy,56u,4u)&&
    sizeof(E0)==48u&&P(E0,max_P,0u,4u)&&P(E0,max_dispatches,4u,4u)&&P(E0,max_bindings_per_cmd,8u,4u)&&P(E0,max_grid_x,12u,4u)&&P(E0,max_scratch_bytes,16u,8u)&&P(E0,max_spans,24u,4u)&&P(E0,max_wrapped_bytes,32u,8u)&&P(E0,max_pipelines,40u,4u)&&P(E0,max_vocab,44u,4u)&&
    sizeof(M0)==48u&&P(M0,P,0u,4u)&&P(M0,dispatches,4u,4u)&&P(M0,bindings_per_cmd,8u,4u)&&P(M0,max_grid_x,12u,4u)&&P(M0,scratch_bytes,16u,8u)&&P(M0,spans,24u,4u)&&P(M0,wrapped_bytes,32u,8u)&&P(M0,pipelines,40u,4u)&&P(M0,vocab,44u,4u)&&
    sizeof(S0)==104u&&P(S0,active,0u,4u)&&P(S0,profile,4u,4u)&&P(S0,fallback_reason,8u,4u)&&P(S0,object_created,12u,4u)&&P(S0,residual_bytes,16u,8u)&&P(S0,gpu_family,32u,32u)&&P(S0,os_build,64u,32u)&&P(S0,allowance_bytes,96u,8u)&&P(ampk_mtl_gpu_ctrl,argmax_idx,4u,4u)&&P(ampk_mtl_gpu_ctrl,argmax_val,8u,4u)&&sizeof(ampk_mtl_gpu_ctrl)==64u&&
    sizeof(Q0)==120u&&P(Q0,device_model_prefix,0u,8u)&&P(Q0,gpu_family,8u,8u)&&P(Q0,os_build,16u,8u)&&P(Q0,msl_hash,24u,8u)&&P(Q0,compile_opts_tag,32u,8u)&&P(Q0,allowance_bytes,40u,8u)&&P(Q0,profile,48u,4u)&&P(Q0,highest_apple_gpu_family,52u,4u)&&P(Q0,mtl_device_name,56u,8u)&&P(Q0,ftz.input_daz,64u,1u)&&P(Q0,ftz.tininess_rule,65u,1u)&&P(Q0,ftz.compare_daz,66u,1u)&&P(Q0,ftz.daz_sign,67u,1u)&&P(Q0,ftz.ftz_sign,68u,1u)&&P(Q0,env,72u,48u)&&
    sizeof(T0)==192u&&P(T0,device_model,8u,8u)&&P(T0,os_build,16u,8u)&&P(T0,is_ios_on_mac,24u,4u)&&P(T0,has_override_entry,28u,4u)&&P(T0,skip_msl_hash_check,32u,4u)&&P(T0,custom_table,176u,8u)&&P(T0,custom_table_count,184u,8u)&&P(ampk_prefix_info,meta,568u,8u)&&
    P(D1,eff_ctx,8u,4u)&&P(D1,weights_mode,16u,4u)&&P(D1,slab_base,32u,8u)&&P(D1,slab_size,40u,8u)&&P(D1,weights_size,56u,8u)&&P(D1,pi.sec[0].size,136u,8u)&&P(D1,pi.sec[1].size,168u,8u)&&P(D1,pi.idx,632u,28u)&&P(D1,pi.meta,672u,8u)&&P(D1,lay.r0_gpu_off,696u,8u)&&P(D1,lay.r4_size,760u,8u)&&P(D1,lay.r5_off,768u,8u)&&P(D1,tensors_sec,2120u,8u)&&P(D1,plan_sec,2128u,8u)&&P(D1,memplan_sec,2136u,8u)&&P(D1,role_ptr[AMPK_ROLE_LOGITS_OUT],2208u,8u)&&P(D1,role_size[AMPK_ROLE_LOGITS_OUT],2320u,8u)&&P(D1,step_first_op,2440u,4u)&&P(D1,step_op_count,2444u,4u)&&P(D1,metal_ctx,3656u,8u)&&P(D1,metal_active,3664u,4u)&&P(D1,metal_stats,3672u,104u), "ampk_metal_meta_s.als LP64 ABI pin");
#undef P
#if __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING) && AMPK_HAS_HEADER(<pthread.h>)
#include <pthread.h>
static pthread_mutex_t g_mtl_open_mu = PTHREAD_MUTEX_INITIALIZER, g_mtl_hook_mu = PTHREAD_MUTEX_INITIALIZER;
void ampk_metal_open_lock(void) { pthread_mutex_lock(&g_mtl_open_mu); } void ampk_metal_open_unlock(void) { pthread_mutex_unlock(&g_mtl_open_mu); }
AMPK_NOINLINE void mtl_hlock(void) { pthread_mutex_lock(&g_mtl_hook_mu); } AMPK_NOINLINE void mtl_hunlock(void) { pthread_mutex_unlock(&g_mtl_hook_mu); }
#define MTL_LOCKED(body) do { mtl_hlock(); body; mtl_hunlock(); } while (0)
#else
void ampk_metal_open_lock(void) {} void ampk_metal_open_unlock(void) {}
#define MTL_LOCKED(body) do { body; } while (0)
#endif
static ampk_metal_test_env g_test_env; static uint64_t g_test_max_buf = 0u; static uint32_t g_test_cmd_err_mask = 0u; static int g_test_cmd_err_oneshot = 0;
static ampk_metal_create_cb_fn g_test_create_cb = NULL; static ampk_metal_footprint_hook_fn g_test_fp_hook = NULL; static void *g_test_create_ctx = NULL, *g_test_fp_ctx = NULL;
#define MTL_SET1(fn, T, g) void fn(T v) { MTL_LOCKED(g = v); }
#define MTL_SET2(fn, T1, g1, T2, g2) void fn(T1 a, T2 b) { MTL_LOCKED(g1 = a; g2 = b); }
#define MTL_GET(fn, R, expr) R fn(void) { R r; MTL_LOCKED(r = (expr)); return r; }
void ampk_metal_test_set_env_hook(const ampk_metal_test_env *e) { MTL_LOCKED(if (e && e->active) g_test_env = *e; else AMPK_MEMSET(&g_test_env, 0, sizeof(g_test_env))); }
MTL_SET1(ampk_metal_test_set_max_buf_hook, uint64_t, g_test_max_buf) MTL_SET2(ampk_metal_test_set_cmd_err_hook, uint32_t, g_test_cmd_err_mask, int, g_test_cmd_err_oneshot)
MTL_SET2(ampk_metal_test_set_create_cb, ampk_metal_create_cb_fn, g_test_create_cb, void *, g_test_create_ctx) MTL_SET2(ampk_metal_test_set_footprint_hook, ampk_metal_footprint_hook_fn, g_test_fp_hook, void *, g_test_fp_ctx)
MTL_GET(ampk_metal_test_get_max_buf_hook, uint64_t, g_test_max_buf) MTL_GET(ampk_metal_test_has_footprint_hook, int, g_test_fp_hook != NULL)
MTL_GET(ampk_metal_test_skip_msl_hash, int, g_test_env.active ? g_test_env.skip_msl_hash_check : 0)
int ampk_metal_test_consume_cmd_err(uint32_t target) { int hit; MTL_LOCKED(hit = (g_test_cmd_err_mask & target) != 0u; if (hit && g_test_cmd_err_oneshot) g_test_cmd_err_mask &= ~target); return hit; }
void ampk_metal_test_notify_create(void) { ampk_metal_create_cb_fn cb; void *ctx; MTL_LOCKED(cb = g_test_create_cb; ctx = g_test_create_ctx); if (cb) cb(ctx); }
int ampk_metal_test_measure_footprint(uint64_t *out_bytes) { ampk_metal_footprint_hook_fn fn; void *ctx; MTL_LOCKED(fn = g_test_fp_hook; ctx = g_test_fp_ctx); return (fn && out_bytes) ? fn(ctx, out_bytes) : 0; }
int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name) { int hit; MTL_LOCKED(hit = g_test_env.active && g_test_env.has_live_device_mock; if (hit) { if (out_fam) *out_fam = g_test_env.live_gpu_family; if (out_name) *out_name = g_test_env.live_device_name; }); return hit; }
#undef MTL_GET
#undef MTL_SET2
#undef MTL_SET1
#if defined(__APPLE__)
#if AMPK_HAS_HEADER(<TargetConditionals.h>)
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
AMPK_INTERNAL int64_t ampk_mtl_plan_reason(const ampk_model *, const ampk_metal_envelope *, ampk_metal_plan_demand *), ampk_mtl_match(const char *, const char *, int64_t, int64_t),
    ampk_mtl_prefix_eligible(const ampk_prefix_info *, int64_t, int64_t, const ampk_budget_info *, const ampk_open_opts *, ampk_metal_qual_entry *, ampk_budget_info *, uint64_t, const char *, const ampk_metal_test_env *),
    ampk_mtl_init_check(const ampk_model *, const ampk_metal_qual_entry *, uint64_t, const char *, int64_t), ampk_mtl_init_limits(const ampk_model *, const ampk_metal_qual_entry *, uint64_t *, uint64_t), ampk_mtl_sample_argmax(const ampk_model *, void *, int32_t *);
AMPK_INTERNAL void *ampk_mtl_begin_cmd(const ampk_model *); AMPK_INTERNAL void ampk_mtl_close(ampk_model *);
/* No device is qualified yet: the built-in table has no rows. */
const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *count) { static ampk_metal_qual_entry table[1]; if (count) *count = 0u; return table; }
static int mtl_report(uint32_t *out, int64_t reason) { if (out) *out = (uint32_t)reason; return reason == AMPK_MTL_OK; }
RUN_MINSIZE int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env, ampk_metal_plan_demand *dem, uint32_t *r) { return mtl_report(r, ampk_mtl_plan_reason(m, env, dem)); }
RUN_MINSIZE int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t w, int ios, const ampk_budget_info *cpu, const ampk_open_opts *o, ampk_metal_qual_entry *qe, ampk_budget_info *b, uint32_t *r) {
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
RUN_MINSIZE int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) {
    static const char errors[] = "invalid Metal init arguments\0invalid Metal qualification profile or binding\0plan outside Metal eligibility or envelope\0"
        "Metal MSL hash or compile options tag mismatch\0Metal init footprint query failed\0live Metal device family or name mismatch\0Metal init footprint allowance overflow\0"
        "weight span exceeds Metal maxBufferLength\0slab exceeds Metal maxBufferLength\0Metal init footprint exceeded allowance";
    const char *msg = errors, *name = NULL; uint64_t before = 0u, after = 0u, limits[2]; uint32_t family = 0u; int code = AMPK_ERR_ARG; int64_t rc = 0;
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
    for (int64_t n = rc & 255; n; msg++) n -= !*msg;
    return ampk_set_err(e, code, msg);
}
static void *mtl_begin_cmd(const ampk_model *m, uint32_t target) { void *ctrl = ampk_mtl_begin_cmd(m); return ctrl && !ampk_metal_test_consume_cmd_err(target) ? ctrl : NULL; }
RUN_MINSIZE int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { return mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_STEP) ? ampk_exec_step(m, p, n, rt) : AMPK_ERR_BACKEND; }
RUN_MINSIZE int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { void *ctrl = ot ? mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_SAMPLE) : NULL; return ctrl ? (int)ampk_mtl_sample_argmax(m, ctrl, ot) : AMPK_ERR_BACKEND; }
void ampk_metal_close(ampk_model *m) { ampk_mtl_close(m); }
#elif !defined(AMPK_METAL_APPLE_STRONG)
__attribute__((weak)) int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) { (void)m; (void)qe; if (oc) *oc = 0; return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "ampk_metal.m not linked"); }
__attribute__((weak)) int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { (void)m; (void)p; (void)n; (void)rt; return AMPK_ERR_BACKEND; }
__attribute__((weak)) int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { (void)m; (void)ot; return AMPK_ERR_BACKEND; }
__attribute__((weak)) void ampk_metal_close(ampk_model *m) { ampk_mtl_close(m); }
#endif
#undef MTL_LOCKED
#endif
