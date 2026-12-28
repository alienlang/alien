/* AMPK Whisper META tail validation (keys 5..16), prompt grammar automaton, and greedy LOGIT_RULES
 * (Sections 6.1, 7.2, 9.2, A.7); thin C11 wrapper over lib/ml_mobile_whisper_native.aln. Cold (-Os).
 * Ends with the C calls that the speech and VAD executor in ampk_ops_speech_s.als cannot make itself. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile_whisper_native.aln assumes little-endian");
#endif
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
_Static_assert(sizeof(ampk_whisper_meta) == 1096u && P(ampk_whisper_meta, valid, 0u, 4u) &&
               P(ampk_whisper_meta, vocab, 4u, 4u) && P(ampk_whisper_meta, multilingual, 8u, 4u) &&
               P(ampk_whisper_meta, eot, 12u, 4u) && P(ampk_whisper_meta, sot, 16u, 4u) &&
               P(ampk_whisper_meta, prev, 20u, 4u) && P(ampk_whisper_meta, nots, 24u, 4u) &&
               P(ampk_whisper_meta, blank, 28u, 4u) && P(ampk_whisper_meta, first_ts, 32u, 4u) &&
               P(ampk_whisper_meta, transcribe, 36u, 4u) && P(ampk_whisper_meta, translate, 40u, 4u) &&
               P(ampk_whisper_meta, has_solm, 44u, 4u) && P(ampk_whisper_meta, solm, 48u, 4u) &&
               P(ampk_whisper_meta, suppress_blank, 52u, 4u) && P(ampk_whisper_meta, suppress_nst, 56u, 4u) &&
               P(ampk_whisper_meta, max_init_ts_ticks, 60u, 4u) && P(ampk_whisper_meta, lang_count, 64u, 4u) &&
               P(ampk_whisper_meta, suppress_count, 68u, 4u) && P(ampk_whisper_meta, langs, 72u, 512u) &&
               P(ampk_whisper_meta, suppress, 584u, 512u) && AMPK_WHISPER_MAX_LANGS == 128u &&
               AMPK_WHISPER_MAX_SUPPRESS == 128u && AMPK_META_K_WHISPER_EOT == 5u &&
               AMPK_META_K_WHISPER_PARAMS == 16u && AMPK_WPG_START == 0u && AMPK_WPG_AFTER_EOT == 6u,
               "ml_mobile_whisper_native ABI pin");
#undef P
AMPK_INTERNAL int64_t ampk_whisper_e9_meta_phase1(const void *tail, int64_t tlen, void *wm, int64_t wlen,
                                             int64_t vocab, int64_t tlen_raw);
AMPK_INTERNAL int64_t ampk_whisper_e9_meta_phase2(void *wm, int64_t wlen, void *ids, int64_t ilen);
AMPK_INTERNAL int64_t ampk_whisper_e9_grammar_run(const void *wm, int64_t wlen, const void *toks, int64_t tlen,
                                             int64_t st, int64_t base, int64_t cnt, void *io8, int64_t iolen);
AMPK_INTERNAL int64_t ampk_whisper_e9_logit_prep(const void *wm, int64_t wlen, const void *hist, int64_t hlen,
                                            void *mask, int64_t mlen, void *io32, int64_t iolen);
#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
static __attribute__((noinline)) int w_fmt(ampk_err *e, const char *msg) {
    return ampk_set_err(e, AMPK_ERR_FORMAT, msg);
}
static const char *const k_werr[28] = {
    NULL, "Whisper META tail malformed", "Whisper META tail out of bounds", "duplicate Whisper META key",
    "Whisper META key misaligned", "Whisper EOT key must have 1 id", "Whisper SOT key must have 1 id",
    "Whisper PREV key must have 1 id", "Whisper NOTS key must have 1 id", "Whisper BLANK key must have 1 id",
    "Whisper FIRST_TS key must have 1 id", "Whisper SUPPRESS exceeds cap", "Whisper TRANSCRIBE key must have 1 id",
    "Whisper TRANSLATE key must have 1 id", "Whisper LANGUAGES count invalid", "Whisper SOLM key must have 1 id",
    "Whisper PARAMS key must have 3 values", "missing required Whisper META key",
    "partial multilingual Whisper META keys", "Whisper eot/first_ts ordering invalid",
    "Whisper blank token must be a text token", "Whisper control id outside [eot, first_ts)",
    "Whisper task id outside [eot, first_ts)", "Whisper language id outside [eot, first_ts)",
    "Whisper suppress id outside [eot, first_ts)", "Whisper logit-rule params out of range",
    "Whisper non-speech suppression unsupported in v1", "Whisper named token ids collide"
};
static __attribute__((noinline)) int w_rc(ampk_err *e, int64_t rc) { return w_fmt(e, (rc > 0 && rc < 28) ? k_werr[rc] : k_werr[1]); }
int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t tail_len, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    AMPK_MEMSET(&m->wm, 0, sizeof(m->wm));
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_WHISPER) return AMPK_OK;
    if (!m->has_tok || m->tok.family != 4u) return w_fmt(e, "Whisper model requires family-4 TOKENIZER");
    if (!tail || tail_len < 4u) return w_fmt(e, "Whisper model missing META tail keys");
    ampk_whisper_meta wm; uint32_t ids[272];
    int64_t tslen = (int64_t)(tail_len > 16777216u ? 16777216u : tail_len);
    int64_t rc = ampk_whisper_e9_meta_phase1(tail, tslen, &wm, 1096,
                                             (int64_t)ampk_meta32(&m->pi, AMPK_M_VOCAB), (int64_t)tail_len);
    if (rc != 0) return w_rc(e, rc);
    const uint8_t *blank_b = NULL; size_t blank_len = 0u;
    if (ampk_token_bytes(m, (int32_t)wm.blank, &blank_b, &blank_len) != AMPK_OK ||
        blank_len != 1u || !blank_b || blank_b[0] != 0x20u)
        return w_fmt(e, "Whisper blank token bytes must be single space");
    if ((rc = ampk_whisper_e9_meta_phase2(&wm, 1096, ids, 1088)) != 0) return w_rc(e, rc);
    m->wm = wm; return AMPK_OK;
}
uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *wm, uint32_t st, int32_t tok, uint32_t idx,
                                   uint32_t *io_hdr_len, int *io_has_nots) {
    if (!wm || !wm->valid || tok < 0) return UINT32_MAX;
    /* Sentinel io={idx,0} preserves BASE write-only semantics (grammar_run writes idx+1!=idx and 1). */
    uint32_t io[2] = { idx, 0u };
    uint32_t r = (uint32_t)ampk_whisper_e9_grammar_run(wm, 1096, &tok, 4, (int64_t)st, (int64_t)idx, 1, io, 8);
    if (io_hdr_len && io[0] != idx) *io_hdr_len = io[0];
    if (io_has_nots && io[1] != 0u) *io_has_nots = (int)io[1];
    return r;
}
uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t len,
                                    uint32_t *out_hdr_len, int *out_has_nots) {
    uint32_t io[2] = { 0u, 0u }, st = UINT32_MAX;
    if (wm && wm->valid && (!len || hist))
        st = (uint32_t)ampk_whisper_e9_grammar_run(wm, 1096, hist, (int64_t)(4u * (uint64_t)len),
                                              AMPK_WPG_START, 0, (int64_t)len, io, 8);
    if (out_hdr_len) *out_hdr_len = io[0];
    if (out_has_nots) *out_has_nots = (int)io[1];
    return st;
}
int ampk_whisper_grammar_accept(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t cur_len,
                                const int32_t *add, uint32_t n_add) {
    if (!wm || !wm->valid || (n_add > 0u && !add)) return 0;
    uint32_t io[2] = { 0u, 0u }; int has_nots = 0;
    uint32_t st = ampk_whisper_grammar_state(wm, hist, cur_len, &io[0], &has_nots);
    io[1] = (uint32_t)has_nots;
    if (st == UINT32_MAX) return 0;
    return (uint32_t)ampk_whisper_e9_grammar_run(wm, 1096, add, (int64_t)(4u * (uint64_t)n_add), (int64_t)st,
                                            (int64_t)cur_len, (int64_t)n_add, io, 8) != UINT32_MAX;
}
/* Vectorized finiteness check and eligible-range fmax over float logits (SIMD128/NEON/SSE2 fast paths). */
static int logits_all_finite(const float *logits, uint32_t vocab) {
    uint32_t id = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4u em = ampk_v4u_splat(0x7F800000u), b0 = ampk_v4u_splat(0u), b1 = b0;
    for (; id + 8u <= vocab; id += 8u) {
        b0 = ampk_v4u_or(b0, ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(ampk_v4f_ld(logits + id)), em), em));
        b1 = ampk_v4u_or(b1, ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(ampk_v4f_ld(logits + id + 4u)), em), em));
    }
    if (__builtin_expect(ampk_v4u_any(ampk_v4u_or(b0, b1)), 0)) return 0;
#endif
    for (; id < vocab; id++) if (!ampk_is_finite(logits[id])) return 0;
    return 1;
}
static int max_elig_range(const float *logits, const uint8_t *mask, uint32_t lo, uint32_t hi, float *out_max) {
    uint32_t id = lo; float mv = 0.0f; int has = 0;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vm0 = ampk_v4f_splat(-FLT_MAX), vm1 = vm0; ampk_v4u sgn = ampk_v4u_splat(0x80000000u); int has_v = 0;
#endif
    while (id < hi) {
        if ((id & 7u) == 0u && id + 8u <= hi) {
            uint8_t mb = mask[id >> 3];
            if (mb == 0x00u) { id += 8u; continue; }
#if defined(AMPK_HAVE_V4)
            if (mb == 0xFFu) {
                vm0 = ampk_v4f_fmax_finite(vm0, ampk_v4f_ld(logits + id), sgn);
                vm1 = ampk_v4f_fmax_finite(vm1, ampk_v4f_ld(logits + id + 4u), sgn);
                has_v = 1; id += 8u; continue;
            }
#endif
        }
        if ((mask[id >> 3] >> (id & 7u)) & 1u) mv = has ? ampk_fmax(mv, logits[id]) : (has = 1, logits[id]);
        id++;
    }
#if defined(AMPK_HAVE_V4)
    if (has_v) {
        float l[4]; ampk_v4f_st(l, ampk_v4f_fmax_finite(vm0, vm1, sgn));
        for (uint32_t j = 0u; j < 4u; j++) mv = has ? ampk_fmax(mv, l[j]) : (has = 1, l[j]);
    }
#endif
    *out_max = mv; return has;
}
/* Exact 8-partial sum of expdiff(logits[id], max_ts) over contiguous eligible [ts_lo, ts_hi). */
static float sum_ts_expdiff(const float *logits, uint32_t ts_lo, uint32_t ts_hi, float max_ts) {
    float tmp[64], p[8] = {0.0f};
#if defined(AMPK_HAVE_V4)
    ampk_v4f p0 = ampk_v4f_splat(0.0f), p1 = p0;
#endif
    for (uint32_t pos = ts_lo, cnt; pos < ts_hi; pos += cnt) {
        cnt = (ts_hi - pos > 64u) ? 64u : (ts_hi - pos);
        AMPK_MEMCPY(tmp, logits + pos, (size_t)cnt * sizeof(float)); ampk_expdiff_row_f32(tmp, max_ts, cnt);
#if defined(AMPK_HAVE_V4)
        uint32_t pad = cnt; while ((pad & 7u) != 0u) tmp[pad++] = 0.0f;
        for (uint32_t k = 0u; k < pad; k += 8u) {
            p0 = ampk_v4f_add(p0, ampk_v4f_ld(tmp + k));
            p1 = ampk_v4f_add(p1, ampk_v4f_ld(tmp + k + 4u));
        }
#else
        for (uint32_t k = 0u; k < cnt; k++) p[k & 7u] += tmp[k];
#endif
    }
#if defined(AMPK_HAVE_V4)
    ampk_v4f_st(p, p0); ampk_v4f_st(p + 4, p1);
#endif
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}
int ampk_exec_logit_rules(ampk_model *m, uint32_t total_len) {
    if (!m || !m->wm.valid) return AMPK_ERR_UNSUPPORTED;
    if (m->wm.suppress_nst != 0u) return AMPK_ERR_FORMAT;
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB), mbytes = (vocab + 7u) / 8u;
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    uint8_t *mask = m->role_ptr[AMPK_ROLE_LOGIT_MASK];
    if (!logits || !hist || !mask) return AMPK_ERR_BACKEND;
    if (!logits_all_finite(logits, vocab)) return AMPK_ERR_NONFINITE;
    uint32_t io[8] = {
        total_len, vocab, (m->wpg_tent.valid && m->wpg_tent.len == total_len) ? 1u : 0u,
        m->wpg_tent.st, m->wpg_tent.hdr_len, (uint32_t)m->wpg_tent.has_nots, m->wpg_tent.last_ts, 0u
    };
    int64_t rc = ampk_whisper_e9_logit_prep(&m->wm, 1096, hist, (int64_t)(4u * (uint64_t)total_len),
                                       mask, (int64_t)mbytes, io, 32);
    if (rc < 0) return AMPK_ERR_ARG;
    if (rc == 1) {
        float max_text = 0.0f, max_ts = 0.0f;
        if (max_elig_range(logits, mask, io[0], io[1], &max_text) &&
            max_elig_range(logits, mask, io[2], io[3], &max_ts) &&
            max_ts + ampk_log_f32(sum_ts_expdiff(logits, io[2], io[3], max_ts)) > max_text) {
            uint32_t ft = m->wm.first_ts;
            if (ft >= 8u) AMPK_MEMSET(mask, 0, (size_t)(ft >> 3));
            if (ft & 7u) mask[ft >> 3] &= (uint8_t)(0xFFu << (ft & 7u));
        }
    }
    return AMPK_OK;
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
static int speech_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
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
static int speech_program(const ampk_model *m, uint32_t first, uint32_t count, int vad) {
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
int ampk_exec_audio_encode(ampk_model *m) { return speech_program(m, m->audio_first_op, m->audio_op_count, 0); }
int ampk_exec_vad_step(ampk_model *m) { return speech_program(m, m->vad_first_op, m->vad_op_count, 1); }
int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n) {
    const uint8_t *kv = m->role_ptr[AMPK_ROLE_ENCODER_KV]; uint32_t src = ampk_meta32(&m->pi, AMPK_M_T_SRC), dim = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint64_t row = (ampk_meta32(&m->pi, AMPK_M_KV_FORMAT) == AMPK_DT_F16) ? 2ull * dim : 34ull * (dim / 32u);
    uint64_t head = src * row, side = ampk_meta32(&m->pi, AMPK_M_KV_HEADS) * head;
    return kv ? ampk_op_kv_attn(m, v, kv, 2u * side, side, head, row, layer, scale, 0u, n, 0, src) : AMPK_ERR_BACKEND;
}
#if defined(__clang__)
#pragma clang attribute pop
#endif
