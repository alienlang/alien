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
    uint64_t sizes[13] = {0}; ampk_vis_ws_layout vw = {0};
    for (unsigned k = 1; k <= 6; ++k) if (pi->idx[k] >= 0) sizes[k-1] = pi->sec[pi->idx[k]].size;
    sizes[6] = base; sizes[7] = ampk_per_thread_scratch(pi); sizes[8] = ampk_plan_work_bytes(pi);
    if (sizes[5]) sizes[9] = ampk_tok_vocab_idx_bytes(ampk_meta32(pi, AMPK_M_ARCH), ampk_meta32(pi, AMPK_M_VOCAB),
                                                      ampk_meta32(pi, AMPK_M_MERGES));
    if (ampk_meta32(pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION) ampk_vis_ws(ampk_meta32(pi, AMPK_M_IMAGE_SIZE), &vw);
    sizes[10] = vw.size; sizes[12] = stack_or_retained;
#if defined(__wasm__)
    sizes[11] = ampk_wasm_initial_extent();
#endif
    AMPK_MEMSET(lay, 0, sizeof(*lay));
    return run_fail(e, ampk_open_layout((void *)lay, sizeof(*lay), (const void *)sizes, sizeof(sizes), pi->meta, AMPK_META_PREFIX_BYTES,
        (const void *)(o ? o : &(ampk_open_opts){0}), sizeof(*o), (void *)bi, bi ? sizeof(*bi) : 0));
}
#define I(f,n) (offsetof(ampk_model,f) == offsetof(ampk_model,step_first_op) + (n))
_Static_assert(I(step_op_count,4) && I(audio_first_op,8) && I(audio_op_count,12) && I(vad_first_op,16) &&
    I(vad_op_count,20) && I(image_first_op,24) && I(image_op_count,28) && AMPK_P_PROGRAMS==0 && AMPK_PLAN_HEADER==16 &&
    AMPK_PROGRAM_ENTRY==16 && AMPK_PG_KIND==0 && AMPK_PG_FIRST==4 && AMPK_PG_COUNT==8 && AMPK_PROG_STEP==1 &&
    AMPK_PROG_AUDIO_ENCODE==2 && AMPK_PROG_VAD_STEP==3 && AMPK_PROG_IMAGE_ENCODE==4 && AMPK_KIND_TEXT==1 &&
    AMPK_KIND_WHISPER==2 && AMPK_KIND_VAD==3 && AMPK_KIND_VISION==4, "ampk_open_programs ABI");
#undef I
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
#if !defined(AMPK_VISION_STRONG)
AMPK_WEAK int ampk_exec_image_embed(ampk_model *m, const uint8_t *rgb, size_t l, int32_t w, int32_t h, int32_t s, const float **oe, int32_t *od, ampk_err *e) { (void)m; (void)rgb; (void)l; (void)w; (void)h; (void)s; (void)oe; (void)od; return run_fail(e, RUN_NO_VISION); }
AMPK_WEAK int ampk_image_embed_rows(ampk_model *m, ampk_img_row_fn r, void *c, int32_t w, int32_t h, const float **oe, int32_t *od, ampk_err *e) { (void)m; (void)r; (void)c; (void)w; (void)h; (void)oe; (void)od; return run_fail(e, RUN_NO_VISION); }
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
