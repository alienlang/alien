/* AMPK speech & VAD op executors: thin freestanding C11 thread-pool/view dispatch over Wave E10
 * Typed Alien-S FP/SIMD leaves in lib/ml_mobile_speech_native.aln (0-ULP across all targets). */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#define SP_META(m, k) ampk_meta32(&(m)->pi, (k))
#define SP_F32(m, v, r) ampk_view_f32_row((m), (v), (r))
#define SP_TEN(m, v) ampk_view_ten_f32((m), (v))

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ml_mobile_speech_native.aln assumes little-endian");
#endif
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_NONFINITE == 5 && sizeof(float) == 4u &&
               AMPK_STFT_N_FFT == 400u && AMPK_STFT_HOP == 160u, "ml_mobile_speech_native ABI pin");

AMPK_INTERNAL int64_t ampk_speech_e10_check_finite(const float *x, int64_t n);
AMPK_INTERNAL int64_t ampk_speech_e10_unary(const float *x, int64_t xn, float *y, int64_t yn, int64_t is_sig);
AMPK_INTERNAL int64_t ampk_speech_e10_reflect_pad(const float *in, int64_t inn, float *out, int64_t outn,
                                                  int64_t pad_l, int64_t pad_r, int64_t zero_r);
AMPK_INTERNAL int64_t ampk_speech_e10_magnitude(const float *in, int64_t inn, float *out, int64_t outn);
AMPK_INTERNAL int64_t ampk_speech_e10_fill_twiddles400(float *tw, int64_t twn);
AMPK_INTERNAL float ampk_speech_e10_mel_max(const float *row, int64_t n, float cur);
AMPK_INTERNAL int64_t ampk_speech_e10_mel_scale(float *row, int64_t n, float floor_v);
AMPK_INTERNAL int64_t ampk_speech_e10_stft_frame(const float *frame, int64_t fn, const float *hann, int64_t hn,
                                                 const float *tw, int64_t twn, float *out, int64_t on,
                                                 float *tmp, int64_t tn);
AMPK_INTERNAL int64_t ampk_speech_e10_lstm_gates(float *gates, int64_t gn, const float *bias, int64_t bn,
                                                 const float *c_in, int64_t cn, float *h_out, int64_t hon,
                                                 float *c_out, int64_t con, int64_t hid, int64_t j0);

AMPK_COLD_OP static int sp_gemm_4x4(const ampk_model *m, const float *w, const float *bias, const float *const *xptrs,
                                    float *const *outs, uint32_t mt, uint32_t o_begin, uint32_t o_end,
                                    uint32_t kdim, float mel_min) {
    return ampk_gemm_f32_4x4_tile(m, w, bias, xptrs, outs, mt, o_begin, o_end, kdim, mel_min);
}

/* Row operations: RELU, SIGMOID, REFLECT_PAD and MAGNITUDE. */
AMPK_COLD_OP static int exec_row_op(const ampk_model *m, const ampk_op_rec *rec) {
    const uint32_t *v = rec->v, *ii = rec->i; uint32_t op = rec->op;
    for (uint32_t r = 0u, rows = ampk_view_rows_static(m, v[0]); r < rows; r++) {
        const float *in = SP_F32(m, v[0], r); float *out = SP_F32(m, v[1], r); int rc;
        if (op == AMPK_OP_REFLECT_PAD) {
            int64_t out_n = (int64_t)ii[1] + (int64_t)ii[0] + (int64_t)ii[2];
            rc = (int)ampk_speech_e10_reflect_pad(in, (int64_t)ii[0], out, out_n, (int64_t)ii[1], (int64_t)ii[2],
                                                  (rec->fl & AMPK_OPF_PAD_ZERO_R) ? 1 : 0);
        } else if (op == AMPK_OP_MAGNITUDE) {
            rc = (int)ampk_speech_e10_magnitude(in, 2 * (int64_t)ii[0], out, (int64_t)ii[0]);
        } else {
            rc = (int)ampk_speech_e10_unary(in, ii[0], out, ii[0], op != AMPK_OP_RELU);
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
AMPK_COLD_OP static int exec_copy_concat(const ampk_model *m, const uint32_t *v, uint32_t ba, uint32_t bb, int is_concat) {
    for (uint32_t r = 0u, rows = ampk_view_rows_static(m, v[0]); r < rows; r++) {
        uint8_t *dst = ampk_view_buf_row(m, v[is_concat ? 2 : 1], r);
        AMPK_MEMCPY(dst, ampk_view_buf_row(m, v[0], r), (size_t)ba);
        if (is_concat) AMPK_MEMCPY(dst + ba, ampk_view_buf_row(m, v[1], r), (size_t)bb);
    }
    return AMPK_OK;
}

typedef struct { const ampk_model *m; const float *pcm, *hann, *tw; uint32_t v_out, fft_bins; } stft_ctx;

AMPK_COLD_OP static int stft_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const stft_ctx *c = (const stft_ctx *)p;
    float tmp[4u * AMPK_STFT_N_FFT];
    if (c->m->record_sp && c->m->pool && tid > 0u) c->m->record_sp(c->m->pool, tid, (uintptr_t)&tmp[0]);
    for (uint32_t t = begin; t < end; t++) {
        const float *frame = c->pcm + (uint64_t)t * AMPK_STFT_HOP;
        int rc = (int)ampk_speech_e10_stft_frame(frame, 400, c->hann, 400, c->tw, 800,
                                                 SP_F32(c->m, c->v_out, t), (int64_t)c->fft_bins, tmp, 1600);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Op 23: STFT_POWER (n == 3 uses built-in twiddle table; n == 4 uses packed [400, 2] v[3]). */
AMPK_COLD_OP static int exec_stft_power(const ampk_model *m, uint32_t n_ops, const uint32_t *v, uint32_t n_frames) {
    const float *hann = SP_TEN(m, v[1]);
    if (ampk_speech_e10_check_finite(hann, AMPK_STFT_N_FFT) != AMPK_OK) return AMPK_ERR_NONFINITE;
    float def_tw[2u * AMPK_STFT_N_FFT]; const float *tw = def_tw;
    if (n_ops == 4u) {
        tw = SP_TEN(m, v[3]);
        if (ampk_speech_e10_check_finite(tw, 2 * AMPK_STFT_N_FFT) != AMPK_OK) return AMPK_ERR_NONFINITE;
    } else (void)ampk_speech_e10_fill_twiddles400(def_tw, 2 * AMPK_STFT_N_FFT);
    stft_ctx c = {m, SP_F32(m, v[0], 0u), hann, tw, v[2], SP_META(m, AMPK_M_FFT_BINS)};
    return ampk_run_par(m, n_frames, stft_worker, &c);
}

typedef struct { const ampk_model *m; const float *mel_w; uint32_t v_in, v_out, fft_bins, mel_bins; float floor_v; } mel_ctx;

AMPK_COLD_OP static int mel_log_pass1(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid; const mel_ctx *c = (const mel_ctx *)p; const float mel_min = ampk_bits_f32(AMPK_MEL_MIN_BITS);
    for (uint32_t t0 = begin; t0 < end; t0 += 32u) {
        uint32_t mt = (end - t0 < 32u) ? (end - t0) : 32u; const float *in_ptrs[32]; float *out_ptrs[32];
        for (uint32_t tk = 0u; tk < mt; tk++) {
            in_ptrs[tk] = SP_F32(c->m, c->v_in, t0 + tk); out_ptrs[tk] = SP_F32(c->m, c->v_out, t0 + tk);
            if (ampk_speech_e10_check_finite(in_ptrs[tk], (int64_t)c->fft_bins) != AMPK_OK) return AMPK_ERR_NONFINITE;
        }
        int rc = sp_gemm_4x4(c->m, c->mel_w, NULL, in_ptrs, out_ptrs, mt, 0u, c->mel_bins, c->fft_bins, mel_min);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
AMPK_COLD_OP static int mel_log_pass3(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid; const mel_ctx *c = (const mel_ctx *)p;
    for (uint32_t t = begin; t < end; t++) {
        int rc = (int)ampk_speech_e10_mel_scale(SP_F32(c->m, c->v_out, t), (int64_t)c->mel_bins, c->floor_v);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
AMPK_COLD_OP static int exec_mel_log(const ampk_model *m, const uint32_t *v, uint32_t n_frames) {
    uint32_t fft = SP_META(m, AMPK_M_FFT_BINS), mel = SP_META(m, AMPK_M_MEL_BINS); const float *mw = SP_TEN(m, v[1]);
    if (ampk_speech_e10_check_finite(mw, (int64_t)fft * (int64_t)mel) != AMPK_OK) return AMPK_ERR_NONFINITE;
    mel_ctx c = {m, mw, v[0], v[2], fft, mel, 0.0f}; int rc = ampk_run_par(m, n_frames, mel_log_pass1, &c);
    if (rc != AMPK_OK) return rc;
    float max_lg = SP_F32(m, v[2], 0u)[0];
    for (uint32_t t = 0u; t < n_frames; t++) max_lg = ampk_speech_e10_mel_max(SP_F32(m, v[2], t), (int64_t)mel, max_lg);
    c.floor_v = max_lg - 8.0f; return ampk_run_par(m, n_frames, mel_log_pass3, &c);
}

typedef struct { const ampk_model *m; const float *w, *bias; uint32_t v_in, v_out, in_stride, c_in, c_out, k_w, stride, in_len, pad; } conv1d_ctx;

AMPK_COLD_OP static int conv1d_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const conv1d_ctx *c = (const conv1d_ctx *)p;
    float *patch = (float *)(void *)(c->m->r4_scratch + (uint64_t)tid * c->m->lay.per_thread_scratch);
    uint32_t kdim = c->k_w * c->c_in, max_scr = (kdim > 0u) ? (uint32_t)(c->m->lay.per_thread_scratch / ((uint64_t)kdim * sizeof(float))) : 1u;
    if (max_scr < 1u) max_scr = 1u;
    const uint8_t *in_base = ampk_view_buf_row(c->m, c->v_in, 0u); size_t row_b = (size_t)c->c_in * sizeof(float);
    int contig = (c->in_stride == row_b);
    for (uint32_t t0 = begin, mt; t0 < end; t0 += mt) {
        const float *pptrs[32]; float *outs[32]; uint32_t scr_used = 0u;
        for (mt = 0u; t0 + mt < end && mt < 32u; mt++) {
            uint32_t t = t0 + mt; uint64_t ts = (uint64_t)t * c->stride;
            if (contig && ts >= c->pad && (ts - c->pad) + c->k_w <= c->in_len)
                pptrs[mt] = (const float *)(const void *)(in_base + (ts - c->pad) * c->in_stride);
            else {
                if (scr_used >= max_scr) break;
                float *pt = patch + (size_t)scr_used++ * kdim;
                for (uint32_t k = 0u; k < c->k_w; k++) {
                    uint32_t r = t * c->stride + k; float *dst = pt + (uint64_t)k * c->c_in;
                    if (r < c->pad || r - c->pad >= c->in_len) AMPK_MEMSET(dst, 0, row_b);
                    else AMPK_MEMCPY(dst, ampk_view_buf_row(c->m, c->v_in, r - c->pad), row_b);
                }
                pptrs[mt] = pt;
            }
            outs[mt] = SP_F32(c->m, c->v_out, t);
        }
        int rc = sp_gemm_4x4(c->m, c->w, c->bias, pptrs, outs, mt, 0u, c->c_out, kdim, 0.0f);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Op 25: CONV1D (weight [c_in * k_w, c_out], optional bias/pad1, parallel over out_len). */
AMPK_COLD_OP static int exec_conv1d(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t c_in,
                                    uint32_t c_out, uint32_t k_w, uint32_t stride, uint32_t in_len, uint32_t out_len) {
    for (uint32_t r = 0u; r < in_len; r++)
        if (ampk_speech_e10_check_finite(SP_F32(m, v[0], r), (int64_t)c_in) != AMPK_OK) return AMPK_ERR_NONFINITE;
    const float *bias = (fl & AMPK_OPF_BIAS) ? SP_TEN(m, v[3]) : NULL;
    if (bias && ampk_speech_e10_check_finite(bias, (int64_t)c_out) != AMPK_OK) return AMPK_ERR_NONFINITE;
    conv1d_ctx c = {m, SP_TEN(m, v[1]), bias, v[0], v[2], ampk_le32(ampk_plan_view(m, v[0]) + AMPK_V_STRIDE),
                    c_in, c_out, k_w, stride, in_len, (fl & AMPK_OPF_CONV_PAD1) ? 1u : 0u};
    return ampk_run_par(m, out_len, conv1d_worker, &c);
}

/* Op 29: LSTM (gates [i, f, g, o], optional bias, writes h_new and VAD_STAGE [h_new, c_new]). */
AMPK_COLD_OP static int exec_lstm(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t in_dim, uint32_t hid) {
    const float *x = SP_F32(m, v[0], 0u), *st_in = SP_F32(m, v[1], 0u), *w = SP_TEN(m, v[2]), *bias = (fl & AMPK_OPF_BIAS) ? SP_TEN(m, v[5]) : NULL;
    if (ampk_speech_e10_check_finite(x, (int64_t)in_dim) != AMPK_OK ||
        ampk_speech_e10_check_finite(st_in, 2 * (int64_t)hid) != AMPK_OK) return AMPK_ERR_NONFINITE;
    float u[2048], *out_h = SP_F32(m, v[3], 0u), *st_out = SP_F32(m, v[4], 0u);
    AMPK_MEMCPY(u, x, (size_t)in_dim * sizeof(float)); AMPK_MEMCPY(u + in_dim, st_in, (size_t)hid * sizeof(float));
    uint32_t dim = in_dim + hid;
    for (uint32_t j0 = 0u; j0 < hid; j0 += 64u) {
        uint32_t cnt = (hid - j0 < 64u) ? (hid - j0) : 64u;
        float gates[256]; const float *ws[64];
        for (uint32_t g = 0u; g < 4u; g++) {
            const float *wg = w + ((size_t)g * hid + j0) * dim;
            for (uint32_t k = 0u; k < cnt; k++) ws[k] = wg + (size_t)k * dim;
            ampk_dot_f32_mt(u, ws, cnt, dim, gates + (size_t)g * cnt);
        }
        int rc = (int)ampk_speech_e10_lstm_gates(gates, 4 * (int64_t)cnt, bias ? bias : x, bias ? 4 * (int64_t)hid : 0,
                                                 st_in + hid + j0, (int64_t)cnt, out_h + j0, (int64_t)cnt,
                                                 st_out + hid + j0, (int64_t)cnt, (int64_t)hid, (int64_t)j0);
        if (rc != AMPK_OK) return rc;
    }
    AMPK_MEMCPY(st_out, out_h, (size_t)hid * sizeof(float));
    return AMPK_OK;
}

AMPK_COLD_OP static uint8_t *enc_kv_strides(const ampk_model *m, uint64_t st[4]) {
    uint32_t kvh = SP_META(m, AMPK_M_KV_HEADS), hd = SP_META(m, AMPK_M_HEAD_DIM), kv_fmt = SP_META(m, AMPK_M_KV_FORMAT), t_src = SP_META(m, AMPK_M_T_SRC);
    st[0] = (kv_fmt == AMPK_DT_F16) ? (2ull * hd) : (34ull * (hd / 32u)); st[1] = (uint64_t)t_src * st[0]; st[2] = (uint64_t)kvh * st[1]; st[3] = 2ull * st[2];
    return m->role_ptr[AMPK_ROLE_ENCODER_KV];
}

typedef struct { const ampk_model *m; uint32_t v_k, v_v, kvh, hd, kv_fmt; uint8_t *k_layer, *v_layer; uint64_t head_s, row_b; } cross_kv_ctx;
AMPK_COLD_OP static int cross_kv_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid; const cross_kv_ctx *c = (const cross_kv_ctx *)p;
    for (uint32_t pos = begin; pos < end; pos++) {
        const float *krow = SP_F32(c->m, c->v_k, pos), *vrow = SP_F32(c->m, c->v_v, pos);
        for (uint32_t h = 0u; h < c->kvh; h++) {
            uint64_t off = (uint64_t)h * c->head_s + (uint64_t)pos * c->row_b;
            int rc = ampk_store_kv_row(c->m, krow + (uint64_t)h * c->hd, c->k_layer + off, c->hd, c->kv_fmt);
            if (rc == AMPK_OK) rc = ampk_store_kv_row(c->m, vrow + (uint64_t)h * c->hd, c->v_layer + off, c->hd, c->kv_fmt);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}
AMPK_COLD_OP static int exec_cross_kv(const ampk_model *m, const uint32_t *v, uint32_t layer) {
    uint64_t st[4]; uint8_t *enc_kv = enc_kv_strides(m, st); if (!enc_kv) return AMPK_ERR_BACKEND;
    uint8_t *k_layer = enc_kv + (uint64_t)layer * st[3];
    cross_kv_ctx c = {m, v[0], v[1], SP_META(m, AMPK_M_KV_HEADS), SP_META(m, AMPK_M_HEAD_DIM),
                      SP_META(m, AMPK_M_KV_FORMAT), k_layer, k_layer + st[2], st[1], st[0]};
    return ampk_run_par(m, SP_META(m, AMPK_M_T_SRC), cross_kv_worker, &c);
}
AMPK_COLD_OP int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n) {
    uint64_t st[4]; const uint8_t *enc_kv = enc_kv_strides(m, st); if (!enc_kv) return AMPK_ERR_BACKEND;
    return ampk_op_kv_attn(m, v, enc_kv, st[3], st[2], st[1], st[0], layer, scale, 0u, n, 0, SP_META(m, AMPK_M_T_SRC));
}

/* Shared interpreter for AUDIO_ENCODE (is_vad == 0) and VAD_STEP (is_vad == 1) with strict allowlists. */
AMPK_COLD_OP static int sp_exec_prog(ampk_model *m, uint32_t first_op, uint32_t op_count, int is_vad) {
    const uint8_t *ops_base = ampk_plan_ops_base(m);
    for (uint32_t idx = 0u; idx < op_count; idx++) {
        ampk_op_rec r; ampk_decode_op_rec(ops_base + 64ull * (first_op + idx), &r); int rc;
        if (r.op == AMPK_OP_REFLECT_PAD) rc = exec_row_op(m, &r);
        else if (r.op == AMPK_OP_CONV1D) rc = exec_conv1d(m, r.fl, r.v, r.i[0], r.i[1], r.i[2], r.i[3], r.i[4], r.i[5]);
        else if (is_vad) switch (r.op) {
            case AMPK_OP_RELU: case AMPK_OP_SIGMOID: case AMPK_OP_MAGNITUDE: rc = exec_row_op(m, &r); break;
            case AMPK_OP_COPY:      rc = exec_copy_concat(m, r.v, r.i[0], 0u, 0); break;
            case AMPK_OP_CONCAT:    rc = exec_copy_concat(m, r.v, r.i[0], r.i[1], 1); break;
            case AMPK_OP_LSTM:      rc = exec_lstm(m, r.fl, r.v, r.i[0], r.i[1]); break;
            default:                rc = AMPK_ERR_UNSUPPORTED; break;
        } else switch (r.op) {
            case AMPK_OP_STFT_POWER: rc = exec_stft_power(m, r.n_ops, r.v, r.i[0]); break;
            case AMPK_OP_MEL_LOG:    rc = exec_mel_log(m, r.v, r.i[0]); break;
            case AMPK_OP_CROSS_KV:   rc = exec_cross_kv(m, r.v, r.i[0]); break;
            default:                 rc = ampk_exec_encoder_common_op(m, &r); break;
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
AMPK_COLD_OP int ampk_exec_audio_encode(ampk_model *m) { return sp_exec_prog(m, m->audio_first_op, m->audio_op_count, 0); }
AMPK_COLD_OP int ampk_exec_vad_step(ampk_model *m) { return sp_exec_prog(m, m->vad_first_op, m->vad_op_count, 1); }
