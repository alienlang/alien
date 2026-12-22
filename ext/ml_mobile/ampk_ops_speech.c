/* AMPK speech & VAD op executors: REFLECT_PAD, STFT_POWER (400-pt 5*5*4*4 Stockham FFT),
 * MEL_LOG, CONV1D, MAGNITUDE, CONCAT, COPY, RELU, SIGMOID, LSTM, full-mode ATTN (the shared ampk_full_attn of
 * ampk_ops_full_attn.c), CROSS_KV, CROSS_ATTN, AUDIO_ENCODE and VAD_STEP (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 5, 6.1, 9.2, 9.3; ext/ml_mobile/ampk_speech_abi.h).
 * 100% freestanding C11: zero OS headers, zero libm, zero heap allocations, bit-exact across all
 * CPU tiers and thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__clang__)
#define AMPK_SP_COLD __attribute__((noinline, minsize))
#elif defined(__GNUC__)
#define AMPK_SP_COLD __attribute__((noinline, optimize("Os", "fp-contract=off")))
#else
#define AMPK_SP_COLD
#endif

/* Shared noinline math, finite-check & GEMM wrappers so exp/sqrt/finite-scan/tile emit once across speech ops. */
AMPK_SP_COLD static float sp_exp(float x) { return ampk_exp_f32(x); }
AMPK_SP_COLD static float sp_sqrt(float x) { return ampk_sqrt_f32(x); }
AMPK_SP_COLD static int sp_check_finite(const float *x, size_t n) { return ampk_check_finite_f32(x, n); }
AMPK_SP_COLD static int sp_gemm_4x4(const ampk_model *m, const float *w, const float *bias,
                                    const float *const *xptrs, float *const *outs, uint32_t mt,
                                    uint32_t o_begin, uint32_t o_end, uint32_t kdim, float mel_min) {
    return ampk_gemm_f32_4x4_tile(m, w, bias, xptrs, outs, mt, o_begin, o_end, kdim, mel_min);
}

/* Binary32 sigmoid sharing sp_exp (0-ULP identical to ampk_sigmoid_f32). */
AMPK_SP_COLD static float sp_sigmoid(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float e = sp_exp(ampk_bits_f32(ux | 0x80000000u));
    return (x >= 0.0f ? 1.0f : e) / (1.0f + e);
}

/* Binary32 tanh sharing sp_exp (0-ULP identical to ampk_tanh_f32). */
AMPK_SP_COLD static float sp_tanh(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float ax = ampk_bits_f32(ux & 0x7FFFFFFFu);
    if (ax >= 9.0109138f) return (ux & 0x80000000u) ? -1.0f : 1.0f;
    if (ax == 0.0f) return x;
    float e2 = sp_exp(-2.0f * ax);
    float r = (1.0f - e2) / (1.0f + e2);
    return (ux & 0x80000000u) ? -r : r;
}

/* Op 12/13: finite-checked unary RELU (maps -0.0f to +0.0f) or SIGMOID (Section 5.2, 5.7). */
AMPK_SP_COLD static int exec_unary(const ampk_model *m, uint32_t op, const uint32_t *v, uint32_t count) {
    uint32_t rows = ampk_view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        const float *x = ampk_view_f32_row(m, v[0], r);
        float *y = ampk_view_f32_row(m, v[1], r);
        if (sp_check_finite(x, count) != AMPK_OK) return AMPK_ERR_NONFINITE;
        if (op == AMPK_OP_RELU) {
            for (uint32_t j = 0u; j < count; j++) {
                float xv = x[j];
                y[j] = ampk_relu_f32(xv);
            }
        } else {
            for (uint32_t j = 0u; j < count; j++) y[j] = sp_sigmoid(x[j]);
        }
    }
    return AMPK_OK;
}

/* Op 14/15: COPY (is_concat == 0) or CONCAT (is_concat == 1) per row. */
AMPK_SP_COLD static int exec_copy_concat(const ampk_model *m, const uint32_t *v, uint32_t bytes_a,
                                         uint32_t bytes_b, int is_concat) {
    uint32_t rows = ampk_view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        uint8_t *dst = ampk_view_buf_row(m, v[is_concat ? 2 : 1], r);
        AMPK_MEMCPY(dst, ampk_view_buf_row(m, v[0], r), (size_t)bytes_a);
        if (is_concat) AMPK_MEMCPY(dst + bytes_a, ampk_view_buf_row(m, v[1], r), (size_t)bytes_b);
    }
    return AMPK_OK;
}

/* Op 16: REFLECT_PAD (mirror in[pad_l - i] on left and in[n - 2 - i] on right, or zeros on the right
 * with AMPK_OPF_PAD_ZERO_R as whisper.cpp's log_mel_spectrogram pads; finite check). */
AMPK_SP_COLD static int exec_reflect_pad(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n,
                                         uint32_t pad_l, uint32_t pad_r) {
    uint32_t rows = ampk_view_rows_static(m, v[0]);
    int zero_r = (fl & AMPK_OPF_PAD_ZERO_R) != 0u;
    for (uint32_t r = 0u; r < rows; r++) {
        const float *in = ampk_view_f32_row(m, v[0], r);
        float *out = ampk_view_f32_row(m, v[1], r);
        if (sp_check_finite(in, n) != AMPK_OK) return AMPK_ERR_NONFINITE;
        for (uint32_t i = 0u; i < pad_l; i++) out[i] = in[pad_l - i];
        AMPK_MEMCPY(out + pad_l, in, (size_t)n * sizeof(float));
        for (uint32_t i = 0u; i < pad_r; i++) out[pad_l + n + i] = zero_r ? 0.0f : in[n - 2u - i];
    }
    return AMPK_OK;
}

/* Op 26: MAGNITUDE (sqrt(re^2 + im^2) over interleaved complex pairs, finite check). */
AMPK_SP_COLD static int exec_magnitude(const ampk_model *m, const uint32_t *v, uint32_t bins) {
    uint32_t rows = ampk_view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        const float *in = ampk_view_f32_row(m, v[0], r);
        float *out = ampk_view_f32_row(m, v[1], r);
        if (sp_check_finite(in, 2u * (size_t)bins) != AMPK_OK) return AMPK_ERR_NONFINITE;
        for (uint32_t j = 0u; j < bins; j++) {
            float re = in[2u * j], im = in[2u * j + 1u], sq = re * re + im * im;
            if (!ampk_is_finite(sq)) return AMPK_ERR_NONFINITE;
            out[j] = sp_sqrt(sq);
        }
    }
    return AMPK_OK;
}

/* Exact first-quadrant binary32 cos(2*pi*k/400) for k = 0..99 (fallback when STFT_POWER has n == 3). */
static const uint32_t g_qcos400[100] = {
    0x3F800000u, 0x3F7FF7EAu, 0x3F7FDFA9u, 0x3F7FB73Fu, 0x3F7F7EAEu, 0x3F7F35F9u, 0x3F7EDD26u, 0x3F7E743Au,
    0x3F7DFB3Bu, 0x3F7D7231u, 0x3F7CD925u, 0x3F7C3020u, 0x3F7B772Du, 0x3F7AAE59u, 0x3F79D5AEu, 0x3F78ED3Cu,
    0x3F77F511u, 0x3F76ED3Cu, 0x3F75D5CFu, 0x3F74AEDAu, 0x3F737871u, 0x3F7232A6u, 0x3F70DD90u, 0x3F6F7943u,
    0x3F6E05D5u, 0x3F6C835Eu, 0x3F6AF1F8u, 0x3F6951BAu, 0x3F67A2BFu, 0x3F65E523u, 0x3F641901u, 0x3F623E77u,
    0x3F6055A2u, 0x3F5E5EA3u, 0x3F5C5997u, 0x3F5A46A0u, 0x3F5825E0u, 0x3F55F779u, 0x3F53BB8Du, 0x3F517243u,
    0x3F4F1BBDu, 0x3F4CB822u, 0x3F4A4799u, 0x3F47CA4Au, 0x3F45405Bu, 0x3F42A9F7u, 0x3F400747u, 0x3F3D5877u,
    0x3F3A9DB0u, 0x3F37D720u, 0x3F3504F3u, 0x3F322757u, 0x3F2F3E7Bu, 0x3F2C4A8Cu, 0x3F294BBCu, 0x3F26423Au,
    0x3F232E38u, 0x3F200FE7u, 0x3F1CE77Au, 0x3F19B524u, 0x3F167918u, 0x3F13338Bu, 0x3F0FE4B2u, 0x3F0C8CC2u,
    0x3F092BF2u, 0x3F05C277u, 0x3F02508Au, 0x3EFDACC2u, 0x3EF6A86Bu, 0x3EEF947Fu, 0x3EE87171u, 0x3EE13FB5u,
    0x3ED9FFBEu, 0x3ED2B203u, 0x3ECB56F8u, 0x3EC3EF15u, 0x3EBC7AD2u, 0x3EB4FAA8u, 0x3EAD6F0Fu, 0x3EA5D881u,
    0x3E9E377Au, 0x3E968C74u, 0x3E8ED7ECu, 0x3E871A5Eu, 0x3E7EA890u, 0x3E6F0C4Du, 0x3E5F60F1u, 0x3E4FA779u,
    0x3E3FE0E3u, 0x3E300E2Fu, 0x3E20305Bu, 0x3E10486Au, 0x3E00575Bu, 0x3DE0BC62u, 0x3DC0BBDCu, 0x3DA0AF2Au,
    0x3D809851u, 0x3D40F2B2u, 0x3D00A891u, 0x3C80ACA2u
};

/* Populate exact 400-pt twiddle table cos(-2*pi*k/400), sin(-2*pi*k/400) from quadrant table. */
AMPK_SP_COLD static void fill_default_twiddles400(float *re, float *im) {
    re[0] = 1.0f; re[100] = 0.0f; re[200] = -1.0f; re[300] = 0.0f;
    for (uint32_t k = 1u; k < 100u; k++) {
        float c = ampk_bits_f32(g_qcos400[k]);
        re[k] = c; re[200u - k] = -c; re[200u + k] = -c; re[400u - k] = c;
    }
    for (uint32_t k = 0u; k < AMPK_STFT_N_FFT; k++) im[k] = re[(k + 100u) % AMPK_STFT_N_FFT];
}

/* Compile-time radix-specialized Stockham stage (R == 4 or R == 5, m * R * q == 400), 0-ULP bit-exact. */
static inline __attribute__((always_inline)) void
stockham_stage_impl(const float *in_re, const float *in_im, float *out_re, float *out_im,
                    const float *tw_re, const float *tw_im, uint32_t m, uint32_t q, const uint32_t R) {
    float c1 = (R == 5u) ? tw_re[80] : 0.0f, s1 = (R == 5u) ? tw_im[80] : 0.0f;
    float c2 = (R == 5u) ? tw_re[160] : 0.0f, s2 = (R == 5u) ? tw_im[160] : 0.0f;
    for (uint32_t k = 0u; k < q; k++) {
        for (uint32_t j = 0u; j < m; j++) {
            float are[5], aim[5];
            for (uint32_t p = 0u; p < R; p++) {
                uint32_t idx = (k + q * p) * m + j;
                float xr = in_re[idx], xi = in_im[idx];
                if (p == 0u || j == 0u) {
                    are[p] = xr; aim[p] = xi;
                } else {
                    uint32_t tw = (q * j * p) % AMPK_STFT_N_FFT;
                    float wr = tw_re[tw], wi = tw_im[tw];
                    are[p] = xr * wr - xi * wi;
                    aim[p] = xr * wi + xi * wr;
                }
            }
            uint32_t base = k * (R * m) + j;
            if (R == 5u) {
                float t1r = are[1] + are[4], t1i = aim[1] + aim[4];
                float t2r = are[2] + are[3], t2i = aim[2] + aim[3];
                float d1r = are[1] - are[4], d1i = aim[1] - aim[4];
                float d2r = are[2] - are[3], d2i = aim[2] - aim[3];
                float m1r = are[0] + (c1 * t1r + c2 * t2r), m1i = aim[0] + (c1 * t1i + c2 * t2i);
                float m2r = are[0] + (c2 * t1r + c1 * t2r), m2i = aim[0] + (c2 * t1i + c1 * t2i);
                float n1r = s1 * d1r + s2 * d2r, n1i = s1 * d1i + s2 * d2i;
                float n2r = s2 * d1r - s1 * d2r, n2i = s2 * d1i - s1 * d2i;
                out_re[base] = are[0] + (t1r + t2r); out_im[base] = aim[0] + (t1i + t2i);
                out_re[base + m] = m1r - n1i;        out_im[base + m] = m1i + n1r;
                out_re[base + 2u * m] = m2r - n2i;   out_im[base + 2u * m] = m2i + n2r;
                out_re[base + 3u * m] = m2r + n2i;   out_im[base + 3u * m] = m2i - n2r;
                out_re[base + 4u * m] = m1r + n1i;   out_im[base + 4u * m] = m1i - n1r;
            } else {
                float t0r = are[0] + are[2], t0i = aim[0] + aim[2];
                float t1r = are[0] - are[2], t1i = aim[0] - aim[2];
                float t2r = are[1] + are[3], t2i = aim[1] + aim[3];
                float t3r = are[1] - are[3], t3i = aim[1] - aim[3];
                out_re[base] = t0r + t2r;          out_im[base] = t0i + t2i;
                out_re[base + m] = t1r + t3i;      out_im[base + m] = t1i - t3r;
                out_re[base + 2u * m] = t0r - t2r; out_im[base + 2u * m] = t0i - t2i;
                out_re[base + 3u * m] = t1r - t3i; out_im[base + 3u * m] = t1i + t3r;
            }
        }
    }
}

AMPK_SP_COLD static void stockham_stage_r5(const float *in_re, const float *in_im, float *out_re, float *out_im,
                                           const float *tw_re, const float *tw_im, uint32_t m, uint32_t q) {
    stockham_stage_impl(in_re, in_im, out_re, out_im, tw_re, tw_im, m, q, 5u);
}

AMPK_SP_COLD static void stockham_stage_r4(const float *in_re, const float *in_im, float *out_re, float *out_im,
                                           const float *tw_re, const float *tw_im, uint32_t m, uint32_t q) {
    stockham_stage_impl(in_re, in_im, out_re, out_im, tw_re, tw_im, m, q, 4u);
}

typedef struct {
    const ampk_model *m;
    const float *pcm, *hann, *tw_re, *tw_im;
    uint32_t v_out, fft_bins;
} stft_ctx;

/* Compute 400-pt Hann-windowed Stockham 5*5*4*4 FFT power spectrum for frames [begin, end). */
AMPK_SP_COLD static int stft_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    static const uint8_t k_stg[4][2] = {{1u, 80u}, {5u, 16u}, {25u, 4u}, {100u, 1u}};
    const stft_ctx *c = (const stft_ctx *)p;
    float a_re[AMPK_STFT_N_FFT], a_im[AMPK_STFT_N_FFT], b_re[AMPK_STFT_N_FFT], b_im[AMPK_STFT_N_FFT];
    if (c->m->record_sp && c->m->pool && tid > 0u) c->m->record_sp(c->m->pool, tid, (uintptr_t)&b_im[0]);
    for (uint32_t t = begin; t < end; t++) {
        const float *frame = c->pcm + (uint64_t)t * AMPK_STFT_HOP;
        if (sp_check_finite(frame, AMPK_STFT_N_FFT) != AMPK_OK) return AMPK_ERR_NONFINITE;
        for (uint32_t i = 0u; i < AMPK_STFT_N_FFT; i++) {
            float wv = frame[i] * c->hann[i];
            if (!ampk_is_finite(wv)) return AMPK_ERR_NONFINITE;
            a_re[i] = wv; a_im[i] = 0.0f;
        }
        float *cr = a_re, *ci = a_im, *nr = b_re, *ni = b_im;
        for (uint32_t s = 0u; s < 4u; s++) {
            if (s < 2u) stockham_stage_r5(cr, ci, nr, ni, c->tw_re, c->tw_im, k_stg[s][0], k_stg[s][1]);
            else stockham_stage_r4(cr, ci, nr, ni, c->tw_re, c->tw_im, k_stg[s][0], k_stg[s][1]);
            float *tr = cr, *ti = ci; cr = nr; ci = ni; nr = tr; ni = ti;
        }
        float *out = ampk_view_f32_row(c->m, c->v_out, t);
        for (uint32_t k = 0u; k < c->fft_bins; k++) {
            float pwr = a_re[k] * a_re[k] + a_im[k] * a_im[k];
            if (!ampk_is_finite(pwr)) return AMPK_ERR_NONFINITE;
            out[k] = pwr;
        }
    }
    return AMPK_OK;
}

/* Op 23: STFT_POWER (n == 3 uses built-in exact twiddle table; n == 4 uses packed [400, 2] v[3]). */
AMPK_SP_COLD static int exec_stft_power(const ampk_model *m, uint32_t n_ops, const uint32_t *v, uint32_t n_frames) {
    const float *hann = ampk_view_ten_f32(m, v[1]);
    if (sp_check_finite(hann, AMPK_STFT_N_FFT) != AMPK_OK) return AMPK_ERR_NONFINITE;
    float def_re[AMPK_STFT_N_FFT], def_im[AMPK_STFT_N_FFT];
    const float *tw_re = def_re, *tw_im = def_im;
    if (n_ops == 4u) {
        tw_re = ampk_view_ten_f32(m, v[3]);
        tw_im = tw_re + AMPK_STFT_N_FFT;
        if (sp_check_finite(tw_re, 2u * AMPK_STFT_N_FFT) != AMPK_OK) return AMPK_ERR_NONFINITE;
    } else {
        fill_default_twiddles400(def_re, def_im);
    }
    stft_ctx c = {m, ampk_view_f32_row(m, v[0], 0u), hann, tw_re, tw_im, v[2], ampk_meta32(&m->pi, AMPK_M_FFT_BINS)};
    return ampk_run_par(m, n_frames, stft_worker, &c);
}

typedef struct {
    const ampk_model *m;
    const float *mel_w;
    uint32_t v_in, v_out, fft_bins, mel_bins;
    float floor_v;
} mel_ctx;

/* Pass 1 of MEL_LOG: 8-partial dot over fft_bins (up to 32 frames x 4 mel bins via ampk_dot_f32_4x4
 * with o-outer blocking so mel_w stays L1D-hot), clamp to 1e-10f, binary32 log10 (0-ULP bit-exact). */
AMPK_SP_COLD static int mel_log_pass1(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const mel_ctx *c = (const mel_ctx *)p;
    const float mel_min = ampk_bits_f32(AMPK_MEL_MIN_BITS);
    for (uint32_t t0 = begin; t0 < end; t0 += 32u) {
        uint32_t mt = (end - t0 < 32u) ? (end - t0) : 32u;
        const float *in_ptrs[32];
        float *out_ptrs[32];
        for (uint32_t tk = 0u; tk < mt; tk++) {
            in_ptrs[tk] = ampk_view_f32_row(c->m, c->v_in, t0 + tk);
            out_ptrs[tk] = ampk_view_f32_row(c->m, c->v_out, t0 + tk);
            if (sp_check_finite(in_ptrs[tk], c->fft_bins) != AMPK_OK) return AMPK_ERR_NONFINITE;
        }
        int rc = sp_gemm_4x4(c->m, c->mel_w, NULL, in_ptrs, out_ptrs, mt, 0u, c->mel_bins,
                                        c->fft_bins, mel_min);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Pass 3 of MEL_LOG: dynamic-range floor (max_lg - 8.0f) and Whisper scaling (v + 4.0f) * 0.25f. */
AMPK_SP_COLD static int mel_log_pass3(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const mel_ctx *c = (const mel_ctx *)p;
    for (uint32_t t = begin; t < end; t++) {
        float *out = ampk_view_f32_row(c->m, c->v_out, t);
        for (uint32_t b = 0u; b < c->mel_bins; b++) {
            float s = (ampk_fmax(out[b], c->floor_v) + 4.0f) * 0.25f;
            if (!ampk_is_finite(s)) return AMPK_ERR_NONFINITE;
            out[b] = s;
        }
    }
    return AMPK_OK;
}

/* Op 24: MEL_LOG (Section 5.7, 9.2). */
AMPK_SP_COLD static int exec_mel_log(const ampk_model *m, const uint32_t *v, uint32_t n_frames) {
    uint32_t fft = ampk_meta32(&m->pi, AMPK_M_FFT_BINS), mel = ampk_meta32(&m->pi, AMPK_M_MEL_BINS);
    const float *mw = ampk_view_ten_f32(m, v[1]);
    if (sp_check_finite(mw, (size_t)fft * mel) != AMPK_OK) return AMPK_ERR_NONFINITE;
    mel_ctx c = {m, mw, v[0], v[2], fft, mel, 0.0f};
    int rc = ampk_run_par(m, n_frames, mel_log_pass1, &c);
    if (rc != AMPK_OK) return rc;
    float max_lg = ampk_view_f32_row(m, v[2], 0u)[0];
    for (uint32_t t = 0u; t < n_frames; t++) {
        const float *row = ampk_view_f32_row(m, v[2], t);
        for (uint32_t b = 0u; b < mel; b++) max_lg = ampk_fmax(max_lg, row[b]);
    }
    c.floor_v = max_lg - 8.0f;
    return ampk_run_par(m, n_frames, mel_log_pass3, &c);
}

typedef struct {
    const ampk_model *m;
    const float *w, *bias;
    uint32_t v_in, v_out, in_stride, c_in, c_out, k_w, stride, in_len, pad;
} conv1d_ctx;

/* Gather one CONV1D input patch for output frame `t` into `patch[0..k_w*c_in-1]`. */
AMPK_SP_COLD static void conv1d_gather(const conv1d_ctx *c, uint32_t t, float *patch) {
    size_t row_b = (size_t)c->c_in * sizeof(float);
    for (uint32_t k = 0u; k < c->k_w; k++) {
        uint32_t r = t * c->stride + k;
        float *dst = patch + (uint64_t)k * c->c_in;
        if (r < c->pad || r - c->pad >= c->in_len) AMPK_MEMSET(dst, 0, row_b);
        else AMPK_MEMCPY(dst, ampk_view_buf_row(c->m, c->v_in, r - c->pad), row_b);
    }
}

/* CONV1D worker across output frames [begin, end): batches up to 32 frames (zero-copy direct
 * pointers into contiguous v_in for interior frames, Region-4 scratch for boundary/strided frames)
 * and runs o-outer ampk_gemm_f32_4x4_tile so 4 weight rows stay L1D-hot across all 32 frames (0-ULP). */
AMPK_SP_COLD static int conv1d_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const conv1d_ctx *c = (const conv1d_ctx *)p;
    float *patch = (float *)(void *)(c->m->r4_scratch + (uint64_t)tid * c->m->lay.per_thread_scratch);
    uint32_t kdim = c->k_w * c->c_in;
    uint32_t max_scr = (kdim > 0u) ? (uint32_t)(c->m->lay.per_thread_scratch / ((uint64_t)kdim * sizeof(float))) : 1u;
    if (max_scr < 1u) max_scr = 1u;
    const uint8_t *in_base = ampk_view_buf_row(c->m, c->v_in, 0u);
    int contig = (c->in_stride == (uint64_t)c->c_in * sizeof(float));
    for (uint32_t t0 = begin, mt; t0 < end; t0 += mt) {
        const float *pptrs[32];
        float *outs[32];
        uint32_t scr_used = 0u;
        for (mt = 0u; t0 + mt < end && mt < 32u; mt++) {
            uint32_t t = t0 + mt;
            uint64_t ts = (uint64_t)t * c->stride;
            if (contig && ts >= c->pad && (ts - c->pad) + c->k_w <= c->in_len) {
                pptrs[mt] = (const float *)(const void *)(in_base + (ts - c->pad) * c->in_stride);
            } else {
                if (scr_used >= max_scr) break;
                float *pt = patch + (size_t)scr_used++ * kdim;
                conv1d_gather(c, t, pt);
                pptrs[mt] = pt;
            }
            outs[mt] = ampk_view_f32_row(c->m, c->v_out, t);
        }
        int rc = sp_gemm_4x4(c->m, c->w, c->bias, pptrs, outs, mt, 0u, c->c_out, kdim, 0.0f);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Op 25: CONV1D (weight layout [d0 = c_in * k_w, d1 = c_out], optional bias, optional one-frame zero
 * padding per side, parallel over out_len). Every one of the in_len input rows is checked finite first,
 * exactly as ref-conv1d checks its whole input. */
AMPK_SP_COLD static int exec_conv1d(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t c_in,
                                    uint32_t c_out, uint32_t k_w, uint32_t stride, uint32_t in_len, uint32_t out_len) {
    for (uint32_t r = 0u; r < in_len; r++) {
        if (sp_check_finite(ampk_view_f32_row(m, v[0], r), c_in) != AMPK_OK) return AMPK_ERR_NONFINITE;
    }
    const float *bias = (fl & AMPK_OPF_BIAS) ? ampk_view_ten_f32(m, v[3]) : NULL;
    if (bias && sp_check_finite(bias, c_out) != AMPK_OK) return AMPK_ERR_NONFINITE;
    conv1d_ctx c = {m, ampk_view_ten_f32(m, v[1]), bias, v[0], v[2],
                    ampk_le32(ampk_plan_view(m, v[0]) + AMPK_V_STRIDE),
                    c_in, c_out, k_w, stride, in_len, (fl & AMPK_OPF_CONV_PAD1) ? 1u : 0u};
    return ampk_run_par(m, out_len, conv1d_worker, &c);
}

/* Op 29: LSTM (gate order [i, f, g, o], optional bias, writes h_new and VAD_STAGE [h_new, c_new]).
 * Reuses shared 0-ULP ampk_dot_f32_mt (commutativity: dot(u, w_g) == dot(w_g, u) bit-for-bit on finite inputs). */
AMPK_SP_COLD static int exec_lstm(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t in_dim, uint32_t hid) {
    const float *x = ampk_view_f32_row(m, v[0], 0u), *st_in = ampk_view_f32_row(m, v[1], 0u);
    const float *w = ampk_view_ten_f32(m, v[2]);
    const float *bias = (fl & AMPK_OPF_BIAS) ? ampk_view_ten_f32(m, v[5]) : NULL;
    if (sp_check_finite(x, in_dim) != AMPK_OK || sp_check_finite(st_in, 2u * hid) != AMPK_OK) {
        return AMPK_ERR_NONFINITE;
    }
    float u[2048];
    AMPK_MEMCPY(u, x, (size_t)in_dim * sizeof(float));
    AMPK_MEMCPY(u + in_dim, st_in, (size_t)hid * sizeof(float));
    float *out_h = ampk_view_f32_row(m, v[3], 0u), *st_out = ampk_view_f32_row(m, v[4], 0u);
    uint32_t dim = in_dim + hid;
    size_t hstride = (size_t)hid * dim;
    for (uint32_t j = 0u; j < hid; j++) {
        const float *w0 = w + (size_t)j * dim;
        const float *ws[4] = {w0, w0 + hstride, w0 + 2u * hstride, w0 + 3u * hstride};
        float g4[4];
        ampk_dot_f32_mt(u, ws, 4u, dim, g4);
        for (uint32_t g = 0u; g < 4u; g++) {
            if (bias) g4[g] = g4[g] + bias[(size_t)g * hid + j];
            if (!ampk_is_finite(g4[g])) return AMPK_ERR_NONFINITE;
        }
        float c_new = sp_sigmoid(g4[1]) * st_in[hid + j] + sp_sigmoid(g4[0]) * sp_tanh(g4[2]);
        if (!ampk_is_finite(c_new)) return AMPK_ERR_NONFINITE;
        float h_new = sp_sigmoid(g4[3]) * sp_tanh(c_new);
        if (!ampk_is_finite(h_new)) return AMPK_ERR_NONFINITE;
        out_h[j] = h_new; st_out[j] = h_new; st_out[hid + j] = c_new;
    }
    return AMPK_OK;
}

/* Closed-form ENCODER_KV strides st[0..3] = {row_b, head_s, side_s, layer_s} matching Appendix A.6 & B35.
 * Returns ENCODER_KV role pointer or NULL when absent. */
AMPK_SP_COLD static uint8_t *enc_kv_strides(const ampk_model *m, uint64_t st[4]) {
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS), hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT), t_src = ampk_meta32(&m->pi, AMPK_M_T_SRC);
    st[0] = (kv_fmt == AMPK_DT_F16) ? (2ull * hd) : (34ull * (hd / 32u));
    st[1] = (uint64_t)t_src * st[0];
    st[2] = (uint64_t)kvh * st[1];
    st[3] = 2ull * st[2];
    return m->role_ptr[AMPK_ROLE_ENCODER_KV];
}

typedef struct {
    const ampk_model *m;
    uint32_t v_k, v_v, kvh, hd, kv_fmt;
    uint8_t *k_layer, *v_layer;
    uint64_t head_s, row_b;
} cross_kv_ctx;

AMPK_SP_COLD static int cross_kv_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const cross_kv_ctx *c = (const cross_kv_ctx *)p;
    for (uint32_t pos = begin; pos < end; pos++) {
        const float *krow = ampk_view_f32_row(c->m, c->v_k, pos), *vrow = ampk_view_f32_row(c->m, c->v_v, pos);
        for (uint32_t h = 0u; h < c->kvh; h++) {
            uint64_t off = (uint64_t)h * c->head_s + (uint64_t)pos * c->row_b;
            int rc = ampk_store_kv_row(c->m, krow + (uint64_t)h * c->hd, c->k_layer + off, c->hd, c->kv_fmt);
            if (rc == AMPK_OK) {
                rc = ampk_store_kv_row(c->m, vrow + (uint64_t)h * c->hd, c->v_layer + off, c->hd, c->kv_fmt);
            }
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* Op 27: CROSS_KV (writes ENCODER_KV role at (layer, K/V, kv_head, src_pos) in F16 or Q8_0). */
AMPK_SP_COLD static int exec_cross_kv(const ampk_model *m, const uint32_t *v, uint32_t layer) {
    uint64_t st[4];
    uint8_t *enc_kv = enc_kv_strides(m, st);
    if (!enc_kv) return AMPK_ERR_BACKEND;
    uint8_t *k_layer = enc_kv + (uint64_t)layer * st[3];
    cross_kv_ctx c = {m, v[0], v[1], ampk_meta32(&m->pi, AMPK_M_KV_HEADS), ampk_meta32(&m->pi, AMPK_M_HEAD_DIM),
                      ampk_meta32(&m->pi, AMPK_M_KV_FORMAT), k_layer, k_layer + st[2], st[1], st[0]};
    return ampk_run_par(m, ampk_meta32(&m->pi, AMPK_M_T_SRC), cross_kv_worker, &c);
}

/* Op 28: CROSS_ATTN (reads ENCODER_KV role for decoder layer `layer` across T_src positions). */
AMPK_SP_COLD int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n) {
    uint64_t st[4];
    const uint8_t *enc_kv = enc_kv_strides(m, st);
    if (!enc_kv) return AMPK_ERR_BACKEND;
    return ampk_op_kv_attn(m, v, enc_kv, st[3], st[2], st[1], st[0], layer, scale, 0u, n, 0,
                           ampk_meta32(&m->pi, AMPK_M_T_SRC));
}

/* Shared program interpreter for AUDIO_ENCODE (is_vad == 0) and VAD_STEP (is_vad == 1) with strict allowlists. */
AMPK_SP_COLD static int sp_exec_prog(ampk_model *m, uint32_t first_op, uint32_t op_count, int is_vad) {
    const uint8_t *ops_base = ampk_plan_ops_base(m);
    for (uint32_t idx = 0u; idx < op_count; idx++) {
        ampk_op_rec r;
        ampk_decode_op_rec(ops_base + 64ull * (first_op + idx), &r);
        int rc;
        if (r.op == AMPK_OP_REFLECT_PAD) rc = exec_reflect_pad(m, r.fl, r.v, r.i[0], r.i[1], r.i[2]);
        else if (r.op == AMPK_OP_CONV1D) rc = exec_conv1d(m, r.fl, r.v, r.i[0], r.i[1], r.i[2], r.i[3], r.i[4], r.i[5]);
        else if (is_vad) {
            switch (r.op) {
                case AMPK_OP_RELU:
                case AMPK_OP_SIGMOID: rc = exec_unary(m, r.op, r.v, r.i[0]); break;
                case AMPK_OP_COPY: rc = exec_copy_concat(m, r.v, r.i[0], 0u, 0); break;
                case AMPK_OP_CONCAT: rc = exec_copy_concat(m, r.v, r.i[0], r.i[1], 1); break;
                case AMPK_OP_MAGNITUDE: rc = exec_magnitude(m, r.v, r.i[0]); break;
                case AMPK_OP_LSTM: rc = exec_lstm(m, r.fl, r.v, r.i[0], r.i[1]); break;
                default: rc = AMPK_ERR_UNSUPPORTED; break;
            }
        } else {
            switch (r.op) {
                case AMPK_OP_STFT_POWER: rc = exec_stft_power(m, r.n_ops, r.v, r.i[0]); break;
                case AMPK_OP_MEL_LOG: rc = exec_mel_log(m, r.v, r.i[0]); break;
                case AMPK_OP_CROSS_KV: rc = exec_cross_kv(m, r.v, r.i[0]); break;
                default: rc = ampk_exec_encoder_common_op(m, &r); break;
            }
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Execute the AUDIO_ENCODE program (Whisper front end + encoder + CROSS_KV). */
AMPK_SP_COLD int ampk_exec_audio_encode(ampk_model *m) {
    return sp_exec_prog(m, m->audio_first_op, m->audio_op_count, 0);
}

/* Execute the VAD_STEP program (Silero VAD v5). */
AMPK_SP_COLD int ampk_exec_vad_step(ampk_model *m) {
    return sp_exec_prog(m, m->vad_first_op, m->vad_op_count, 1);
}
