/* AMPK speech & VAD op executors: REFLECT_PAD, STFT_POWER (400-pt 5*5*4*4 Stockham FFT),
 * MEL_LOG, CONV1D, MAGNITUDE, CONCAT, COPY, RELU, SIGMOID, LSTM, full-mode ATTN, CROSS_KV,
 * CROSS_ATTN, AUDIO_ENCODE and VAD_STEP (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5, 6.1, 9.2, 9.3;
 * ext/ml_mobile/ampk_speech_abi.h).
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

/* Shared noinline math wrappers so sigmoid/tanh/expdiff emit once instead of duplicating across ops. */
AMPK_SP_COLD static float sp_expdiff(float a, float b) { return ampk_expdiff_f32(a, b); }
AMPK_SP_COLD static float sp_sigmoid(float x) { return ampk_sigmoid_f32(x); }
AMPK_SP_COLD static float sp_tanh(float x) { return ampk_tanh_f32(x); }
AMPK_SP_COLD static float sp_sqrt(float x) { return ampk_sqrt_f32(x); }
AMPK_SP_COLD static float sp_log10(float x) { return ampk_log10_f32(x); }

/* Static row count of a validated non-STEP buffer view (mode ONE -> 1, mode CONST -> rows). */
static inline uint32_t view_rows_static(const ampk_model *m, uint32_t vid) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    const uint8_t *v = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * vid;
    uint32_t mode = ampk_le32(v + AMPK_V_MODE);
    return (mode == AMPK_ROWS_ONE) ? 1u : ampk_le32(v + AMPK_V_ROWS);
}

/* Op 12: RELU (Section 5.2, 5.7). Checks finite before comparison; maps -0.0f to +0.0f. */
AMPK_SP_COLD
static int exec_relu(const ampk_model *m, const uint32_t *v, uint32_t count) {
    uint32_t rows = view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        const float *x = (const float *)(const void *)ampk_view_buf_row(m, v[0], r);
        float *y = (float *)(void *)ampk_view_buf_row(m, v[1], r);
        for (uint32_t j = 0u; j < count; j++) {
            float xv = x[j];
            if (!ampk_is_finite(xv)) return AMPK_ERR_NONFINITE;
            y[j] = ampk_relu_f32(xv);
        }
    }
    return AMPK_OK;
}

/* Op 13: SIGMOID (Section 5.2, 5.7). Checks finite before sigmoid. */
AMPK_SP_COLD
static int exec_sigmoid(const ampk_model *m, const uint32_t *v, uint32_t count) {
    uint32_t rows = view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        const float *x = (const float *)(const void *)ampk_view_buf_row(m, v[0], r);
        float *y = (float *)(void *)ampk_view_buf_row(m, v[1], r);
        for (uint32_t j = 0u; j < count; j++) {
            float xv = x[j];
            if (!ampk_is_finite(xv)) return AMPK_ERR_NONFINITE;
            y[j] = sp_sigmoid(xv);
        }
    }
    return AMPK_OK;
}

/* Op 14: COPY (byte-exact copy of nbytes per row). */
AMPK_SP_COLD
static int exec_copy(const ampk_model *m, const uint32_t *v, uint32_t nbytes) {
    uint32_t rows = view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        AMPK_MEMCPY(ampk_view_buf_row(m, v[1], r), ampk_view_buf_row(m, v[0], r), (size_t)nbytes);
    }
    return AMPK_OK;
}

/* Op 15: CONCAT (concatenate bytes_a and bytes_b per row). */
AMPK_SP_COLD
static int exec_concat(const ampk_model *m, const uint32_t *v, uint32_t bytes_a, uint32_t bytes_b) {
    uint32_t rows = view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        uint8_t *dst = ampk_view_buf_row(m, v[2], r);
        AMPK_MEMCPY(dst, ampk_view_buf_row(m, v[0], r), (size_t)bytes_a);
        AMPK_MEMCPY(dst + bytes_a, ampk_view_buf_row(m, v[1], r), (size_t)bytes_b);
    }
    return AMPK_OK;
}

/* Op 16: REFLECT_PAD (mirror in[pad_l - i] on left and in[n - 2 - i] on right, or zeros on the right
 * with AMPK_OPF_PAD_ZERO_R as whisper.cpp's log_mel_spectrogram pads; finite check). */
AMPK_SP_COLD
static int exec_reflect_pad(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t n, uint32_t pad_l,
                            uint32_t pad_r) {
    uint32_t rows = view_rows_static(m, v[0]);
    int zero_r = (fl & AMPK_OPF_PAD_ZERO_R) != 0u;
    for (uint32_t r = 0u; r < rows; r++) {
        const float *in = (const float *)(const void *)ampk_view_buf_row(m, v[0], r);
        float *out = (float *)(void *)ampk_view_buf_row(m, v[1], r);
        for (uint32_t j = 0u; j < n; j++) {
            if (!ampk_is_finite(in[j])) return AMPK_ERR_NONFINITE;
        }
        for (uint32_t i = 0u; i < pad_l; i++) out[i] = in[pad_l - i];
        AMPK_MEMCPY(out + pad_l, in, (size_t)n * sizeof(float));
        for (uint32_t i = 0u; i < pad_r; i++) out[pad_l + n + i] = zero_r ? 0.0f : in[n - 2u - i];
    }
    return AMPK_OK;
}

/* Op 26: MAGNITUDE (sqrt(re^2 + im^2) over interleaved complex pairs, finite check). */
AMPK_SP_COLD
static int exec_magnitude(const ampk_model *m, const uint32_t *v, uint32_t bins) {
    uint32_t rows = view_rows_static(m, v[0]);
    for (uint32_t r = 0u; r < rows; r++) {
        const float *in = (const float *)(const void *)ampk_view_buf_row(m, v[0], r);
        float *out = (float *)(void *)ampk_view_buf_row(m, v[1], r);
        for (uint32_t j = 0u; j < bins; j++) {
            float re = in[2u * j], im = in[2u * j + 1u];
            if (!ampk_is_finite(re) || !ampk_is_finite(im)) return AMPK_ERR_NONFINITE;
            float sq = re * re + im * im;
            if (!ampk_is_finite(sq)) return AMPK_ERR_NONFINITE;
            out[j] = sp_sqrt(sq);
        }
    }
    return AMPK_OK;
}

/* Exact first-quadrant binary32 cos(2*pi*k/400) for k = 0..99 (fallback when STFT_POWER has n == 3). */
static const uint32_t g_qcos400[100] = {
    0x3F800000u, 0x3F7FF7EAu, 0x3F7FDFA9u, 0x3F7FB73Fu, 0x3F7F7EAEu, 0x3F7F35F9u,
    0x3F7EDD26u, 0x3F7E743Au, 0x3F7DFB3Bu, 0x3F7D7231u, 0x3F7CD925u, 0x3F7C3020u,
    0x3F7B772Du, 0x3F7AAE59u, 0x3F79D5AEu, 0x3F78ED3Cu, 0x3F77F511u, 0x3F76ED3Cu,
    0x3F75D5CFu, 0x3F74AEDAu, 0x3F737871u, 0x3F7232A6u, 0x3F70DD90u, 0x3F6F7943u,
    0x3F6E05D5u, 0x3F6C835Eu, 0x3F6AF1F8u, 0x3F6951BAu, 0x3F67A2BFu, 0x3F65E523u,
    0x3F641901u, 0x3F623E77u, 0x3F6055A2u, 0x3F5E5EA3u, 0x3F5C5997u, 0x3F5A46A0u,
    0x3F5825E0u, 0x3F55F779u, 0x3F53BB8Du, 0x3F517243u, 0x3F4F1BBDu, 0x3F4CB822u,
    0x3F4A4799u, 0x3F47CA4Au, 0x3F45405Bu, 0x3F42A9F7u, 0x3F400747u, 0x3F3D5877u,
    0x3F3A9DB0u, 0x3F37D720u, 0x3F3504F3u, 0x3F322757u, 0x3F2F3E7Bu, 0x3F2C4A8Cu,
    0x3F294BBCu, 0x3F26423Au, 0x3F232E38u, 0x3F200FE7u, 0x3F1CE77Au, 0x3F19B524u,
    0x3F167918u, 0x3F13338Bu, 0x3F0FE4B2u, 0x3F0C8CC2u, 0x3F092BF2u, 0x3F05C277u,
    0x3F02508Au, 0x3EFDACC2u, 0x3EF6A86Bu, 0x3EEF947Fu, 0x3EE87171u, 0x3EE13FB5u,
    0x3ED9FFBEu, 0x3ED2B203u, 0x3ECB56F8u, 0x3EC3EF15u, 0x3EBC7AD2u, 0x3EB4FAA8u,
    0x3EAD6F0Fu, 0x3EA5D881u, 0x3E9E377Au, 0x3E968C74u, 0x3E8ED7ECu, 0x3E871A5Eu,
    0x3E7EA890u, 0x3E6F0C4Du, 0x3E5F60F1u, 0x3E4FA779u, 0x3E3FE0E3u, 0x3E300E2Fu,
    0x3E20305Bu, 0x3E10486Au, 0x3E00575Bu, 0x3DE0BC62u, 0x3DC0BBDCu, 0x3DA0AF2Au,
    0x3D809851u, 0x3D40F2B2u, 0x3D00A891u, 0x3C80ACA2u
};

/* Populate exact 400-pt twiddle table cos(-2*pi*k/400), sin(-2*pi*k/400) from quadrant table. */
AMPK_SP_COLD
static void fill_default_twiddles400(float *re, float *im) {
    for (uint32_t k = 0u; k < AMPK_STFT_N_FFT; k++) {
        uint32_t cb, sb;
        if (k == 0u) { cb = 0x3F800000u; sb = 0x00000000u; }
        else if (k < 100u) { cb = g_qcos400[k]; sb = g_qcos400[100u - k] ^ 0x80000000u; }
        else if (k == 100u) { cb = 0x00000000u; sb = 0xBF800000u; }
        else if (k < 200u) { cb = g_qcos400[200u - k] ^ 0x80000000u; sb = g_qcos400[k - 100u] ^ 0x80000000u; }
        else if (k == 200u) { cb = 0xBF800000u; sb = 0x00000000u; }
        else if (k < 300u) { cb = g_qcos400[k - 200u] ^ 0x80000000u; sb = g_qcos400[300u - k]; }
        else if (k == 300u) { cb = 0x00000000u; sb = 0x3F800000u; }
        else { cb = g_qcos400[400u - k]; sb = g_qcos400[k - 300u]; }
        re[k] = ampk_bits_f32(cb);
        im[k] = ampk_bits_f32(sb);
    }
}

/* Stockham radix-5 stage (m * 5 * q == 400), bit-exact with lib/ml_mobile/ref_speech.aln. */
static void stockham_r5(const float *in_re, const float *in_im, float *out_re, float *out_im,
                        const float *tw_re, const float *tw_im, uint32_t m, uint32_t q) {
    float c1 = tw_re[80], s1 = tw_im[80];
    float c2 = tw_re[160], s2 = tw_im[160];
    for (uint32_t k = 0u; k < q; k++) {
        for (uint32_t j = 0u; j < m; j++) {
            float are[5], aim[5];
            for (uint32_t p = 0u; p < 5u; p++) {
                uint32_t idx = (k + q * p) * m + j;
                float xr = in_re[idx], xi = in_im[idx];
                if (p == 0u || j == 0u) {
                    are[p] = xr;
                    aim[p] = xi;
                } else {
                    uint32_t tw = (q * j * p) % AMPK_STFT_N_FFT;
                    float wr = tw_re[tw], wi = tw_im[tw];
                    are[p] = xr * wr - xi * wi;
                    aim[p] = xr * wi + xi * wr;
                }
            }
            float t1r = are[1] + are[4], t1i = aim[1] + aim[4];
            float t2r = are[2] + are[3], t2i = aim[2] + aim[3];
            float d1r = are[1] - are[4], d1i = aim[1] - aim[4];
            float d2r = are[2] - are[3], d2i = aim[2] - aim[3];
            float m1r = are[0] + (c1 * t1r + c2 * t2r), m1i = aim[0] + (c1 * t1i + c2 * t2i);
            float m2r = are[0] + (c2 * t1r + c1 * t2r), m2i = aim[0] + (c2 * t1i + c1 * t2i);
            float n1r = s1 * d1r + s2 * d2r, n1i = s1 * d1i + s2 * d2i;
            float n2r = s2 * d1r - s1 * d2r, n2i = s2 * d1i - s1 * d2i;
            uint32_t base = k * (5u * m) + j;
            out_re[base] = are[0] + (t1r + t2r);
            out_im[base] = aim[0] + (t1i + t2i);
            out_re[base + m] = m1r - n1i;
            out_im[base + m] = m1i + n1r;
            out_re[base + 2u * m] = m2r - n2i;
            out_im[base + 2u * m] = m2i + n2r;
            out_re[base + 3u * m] = m2r + n2i;
            out_im[base + 3u * m] = m2i - n2r;
            out_re[base + 4u * m] = m1r + n1i;
            out_im[base + 4u * m] = m1i - n1r;
        }
    }
}

/* Stockham radix-4 stage (m * 4 * q == 400). */
static void stockham_r4(const float *in_re, const float *in_im, float *out_re, float *out_im,
                        const float *tw_re, const float *tw_im, uint32_t m, uint32_t q) {
    for (uint32_t k = 0u; k < q; k++) {
        for (uint32_t j = 0u; j < m; j++) {
            float are[4], aim[4];
            for (uint32_t p = 0u; p < 4u; p++) {
                uint32_t idx = (k + q * p) * m + j;
                float xr = in_re[idx], xi = in_im[idx];
                if (p == 0u || j == 0u) {
                    are[p] = xr;
                    aim[p] = xi;
                } else {
                    uint32_t tw = (q * j * p) % AMPK_STFT_N_FFT;
                    float wr = tw_re[tw], wi = tw_im[tw];
                    are[p] = xr * wr - xi * wi;
                    aim[p] = xr * wi + xi * wr;
                }
            }
            float t0r = are[0] + are[2], t0i = aim[0] + aim[2];
            float t1r = are[0] - are[2], t1i = aim[0] - aim[2];
            float t2r = are[1] + are[3], t2i = aim[1] + aim[3];
            float t3r = are[1] - are[3], t3i = aim[1] - aim[3];
            uint32_t base = k * (4u * m) + j;
            out_re[base] = t0r + t2r;
            out_im[base] = t0i + t2i;
            out_re[base + m] = t1r + t3i;
            out_im[base + m] = t1i - t3r;
            out_re[base + 2u * m] = t0r - t2r;
            out_im[base + 2u * m] = t0i - t2i;
            out_re[base + 3u * m] = t1r - t3i;
            out_im[base + 3u * m] = t1i + t3r;
        }
    }
}

typedef struct {
    const ampk_model *m;
    const float *pcm;
    const float *hann;
    const float *tw_re;
    const float *tw_im;
    uint32_t v_out;
    uint32_t fft_bins;
} stft_ctx;

/* Compute 400-pt Hann-windowed Stockham 5*5*4*4 FFT power spectrum for frames [begin, end). */
static int stft_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const stft_ctx *c = (const stft_ctx *)p;
    float a_re[AMPK_STFT_N_FFT], a_im[AMPK_STFT_N_FFT];
    float b_re[AMPK_STFT_N_FFT], b_im[AMPK_STFT_N_FFT];
    if (c->m->record_sp && c->m->pool && tid > 0u) {
        c->m->record_sp(c->m->pool, tid, (uintptr_t)&b_im[0]);
    }
    for (uint32_t t = begin; t < end; t++) {
        const float *frame = c->pcm + (uint64_t)t * AMPK_STFT_HOP;
        for (uint32_t i = 0u; i < AMPK_STFT_N_FFT; i++) {
            float s = frame[i];
            if (!ampk_is_finite(s)) return AMPK_ERR_NONFINITE;
            float wv = s * c->hann[i];
            if (!ampk_is_finite(wv)) return AMPK_ERR_NONFINITE;
            a_re[i] = wv;
            a_im[i] = 0.0f;
        }
        stockham_r5(a_re, a_im, b_re, b_im, c->tw_re, c->tw_im, 1u, 80u);
        stockham_r5(b_re, b_im, a_re, a_im, c->tw_re, c->tw_im, 5u, 16u);
        stockham_r4(a_re, a_im, b_re, b_im, c->tw_re, c->tw_im, 25u, 4u);
        stockham_r4(b_re, b_im, a_re, a_im, c->tw_re, c->tw_im, 100u, 1u);
        float *out = (float *)(void *)ampk_view_buf_row(c->m, c->v_out, t);
        for (uint32_t k = 0u; k < c->fft_bins; k++) {
            float pwr = a_re[k] * a_re[k] + a_im[k] * a_im[k];
            if (!ampk_is_finite(pwr)) return AMPK_ERR_NONFINITE;
            out[k] = pwr;
        }
    }
    return AMPK_OK;
}

/* Op 23: STFT_POWER (n == 3 uses built-in exact twiddle table; n == 4 uses packed [400, 2] v[3]). */
AMPK_SP_COLD
static int exec_stft_power(const ampk_model *m, uint32_t n_ops, const uint32_t *v, uint32_t n_frames) {
    ampk_ten_ref ht;
    ampk_view_ten(m, v[1], &ht);
    const float *hann = (const float *)(const void *)ht.q;
    for (uint32_t i = 0u; i < AMPK_STFT_N_FFT; i++) {
        if (!ampk_is_finite(hann[i])) return AMPK_ERR_NONFINITE;
    }
    float def_re[AMPK_STFT_N_FFT], def_im[AMPK_STFT_N_FFT];
    const float *tw_re = def_re;
    const float *tw_im = def_im;
    if (n_ops == 4u) {
        ampk_ten_ref twt;
        ampk_view_ten(m, v[3], &twt);
        tw_re = (const float *)(const void *)twt.q;
        tw_im = tw_re + AMPK_STFT_N_FFT;
        for (uint32_t i = 0u; i < 2u * AMPK_STFT_N_FFT; i++) {
            if (!ampk_is_finite(tw_re[i])) return AMPK_ERR_NONFINITE;
        }
    } else {
        fill_default_twiddles400(def_re, def_im);
    }
    stft_ctx c;
    c.m = m;
    c.pcm = (const float *)(const void *)ampk_view_buf_row(m, v[0], 0u);
    c.hann = hann;
    c.tw_re = tw_re;
    c.tw_im = tw_im;
    c.v_out = v[2];
    c.fft_bins = ampk_meta32(&m->pi, AMPK_M_FFT_BINS);
    return ampk_run_par(m, n_frames, stft_worker, &c);
}

typedef struct {
    const ampk_model *m;
    const float *mel_w;
    uint32_t v_in;
    uint32_t v_out;
    uint32_t fft_bins;
    uint32_t mel_bins;
    float floor_v;
} mel_ctx;

/* Pass 1 of MEL_LOG: 8-partial dot over fft_bins, clamp to 1e-10f, binary32 log10. */
static int mel_log_pass1(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const mel_ctx *c = (const mel_ctx *)p;
    const float mel_min = ampk_bits_f32(AMPK_MEL_MIN_BITS);
    for (uint32_t t = begin; t < end; t++) {
        const float *in = (const float *)(const void *)ampk_view_buf_row(c->m, c->v_in, t);
        float *out = (float *)(void *)ampk_view_buf_row(c->m, c->v_out, t);
        for (uint32_t k = 0u; k < c->fft_bins; k++) {
            if (!ampk_is_finite(in[k])) return AMPK_ERR_NONFINITE;
        }
        for (uint32_t b = 0u; b < c->mel_bins; b++) {
            const float *wb = c->mel_w + (uint64_t)b * c->fft_bins;
            float acc = c->m->tier->dot_f32(wb, in, c->fft_bins);
            if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE;
            float cl = ampk_fmax(acc, mel_min);
            float lg = sp_log10(cl);
            if (!ampk_is_finite(lg)) return AMPK_ERR_NONFINITE;
            out[b] = lg;
        }
    }
    return AMPK_OK;
}

/* Pass 3 of MEL_LOG: dynamic-range floor (max_lg - 8.0f) and Whisper scaling (v + 4.0f) * 0.25f. */
static int mel_log_pass3(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    (void)tid;
    const mel_ctx *c = (const mel_ctx *)p;
    for (uint32_t t = begin; t < end; t++) {
        float *out = (float *)(void *)ampk_view_buf_row(c->m, c->v_out, t);
        for (uint32_t b = 0u; b < c->mel_bins; b++) {
            float s = (ampk_fmax(out[b], c->floor_v) + 4.0f) * 0.25f;
            if (!ampk_is_finite(s)) return AMPK_ERR_NONFINITE;
            out[b] = s;
        }
    }
    return AMPK_OK;
}

/* Op 24: MEL_LOG (Section 5.7, 9.2). */
AMPK_SP_COLD
static int exec_mel_log(const ampk_model *m, const uint32_t *v, uint32_t n_frames) {
    uint32_t fft = ampk_meta32(&m->pi, AMPK_M_FFT_BINS);
    uint32_t mel = ampk_meta32(&m->pi, AMPK_M_MEL_BINS);
    ampk_ten_ref mt;
    ampk_view_ten(m, v[1], &mt);
    const float *mw = (const float *)(const void *)mt.q;
    uint64_t total_w = (uint64_t)fft * mel;
    for (uint64_t i = 0u; i < total_w; i++) {
        if (!ampk_is_finite(mw[i])) return AMPK_ERR_NONFINITE;
    }
    mel_ctx c = {m, mw, v[0], v[2], fft, mel, 0.0f};
    int rc = ampk_run_par(m, n_frames, mel_log_pass1, &c);
    if (rc != AMPK_OK) return rc;
    float max_lg = ((const float *)(const void *)ampk_view_buf_row(m, v[2], 0u))[0];
    for (uint32_t t = 0u; t < n_frames; t++) {
        const float *row = (const float *)(const void *)ampk_view_buf_row(m, v[2], t);
        for (uint32_t b = 0u; b < mel; b++) max_lg = ampk_fmax(max_lg, row[b]);
    }
    c.floor_v = max_lg - 8.0f;
    return ampk_run_par(m, n_frames, mel_log_pass3, &c);
}

typedef struct {
    const ampk_model *m;
    const float *w;
    const float *bias;
    uint32_t v_in;
    uint32_t v_out;
    uint32_t c_in;
    uint32_t c_out;
    uint32_t k_w;
    uint32_t stride;
    uint32_t in_len;
    uint32_t pad;
} conv1d_ctx;

/* CONV1D worker across output frames [begin, end): gathers patch into Region-4 per-thread scratch
 * (taps outside [0, in_len) read zero when padded) and evaluates exact 8-partial dot over
 * e = k * c_in + c via tier->dot_f32. exec_conv1d has already checked every input row finite. */
static int conv1d_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const conv1d_ctx *c = (const conv1d_ctx *)p;
    float *patch = (float *)(void *)(c->m->r4_scratch + (uint64_t)tid * c->m->lay.per_thread_scratch);
    uint32_t kdim = c->k_w * c->c_in;
    for (uint32_t t = begin; t < end; t++) {
        for (uint32_t k = 0u; k < c->k_w; k++) {
            uint32_t r = t * c->stride + k;
            float *dst = patch + (uint64_t)k * c->c_in;
            if (r < c->pad || r - c->pad >= c->in_len) {
                for (uint32_t ch = 0u; ch < c->c_in; ch++) dst[ch] = 0.0f;
                continue;
            }
            AMPK_MEMCPY(dst, ampk_view_buf_row(c->m, c->v_in, r - c->pad), (size_t)c->c_in * sizeof(float));
        }
        float *out = (float *)(void *)ampk_view_buf_row(c->m, c->v_out, t);
        for (uint32_t o = 0u; o < c->c_out; o++) {
            float acc = c->m->tier->dot_f32(c->w + (uint64_t)o * kdim, patch, kdim);
            if (c->bias) acc = acc + c->bias[o];
            if (!ampk_is_finite(acc)) return AMPK_ERR_NONFINITE;
            out[o] = acc;
        }
    }
    return AMPK_OK;
}

/* Op 25: CONV1D (weight layout [d0 = c_in * k_w, d1 = c_out], optional bias, optional one-frame zero
 * padding per side, parallel over out_len). Every one of the in_len input rows is checked finite first,
 * exactly as ref-conv1d checks its whole input. */
AMPK_SP_COLD
static int exec_conv1d(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t c_in,
                       uint32_t c_out, uint32_t k_w, uint32_t stride, uint32_t in_len, uint32_t out_len) {
    for (uint32_t r = 0u; r < in_len; r++) {
        const float *xr = (const float *)(const void *)ampk_view_buf_row(m, v[0], r);
        for (uint32_t ch = 0u; ch < c_in; ch++) {
            if (!ampk_is_finite(xr[ch])) return AMPK_ERR_NONFINITE;
        }
    }
    ampk_ten_ref wt;
    ampk_view_ten(m, v[1], &wt);
    const float *bias = NULL;
    if ((fl & AMPK_OPF_BIAS) != 0u) {
        ampk_ten_ref bt;
        ampk_view_ten(m, v[3], &bt);
        bias = (const float *)(const void *)bt.q;
        for (uint32_t o = 0u; o < c_out; o++) {
            if (!ampk_is_finite(bias[o])) return AMPK_ERR_NONFINITE;
        }
    }
    uint32_t pad = (fl & AMPK_OPF_CONV_PAD1) != 0u ? 1u : 0u;
    conv1d_ctx c = {m, (const float *)(const void *)wt.q, bias, v[0], v[2], c_in, c_out, k_w, stride, in_len, pad};
    return ampk_run_par(m, out_len, conv1d_worker, &c);
}

/* Op 29: LSTM (gate order [i, f, g, o], optional bias, writes h_new and VAD_STAGE [h_new, c_new]). */
AMPK_SP_COLD
static int exec_lstm(const ampk_model *m, uint32_t fl, const uint32_t *v, uint32_t in_dim, uint32_t hid) {
    const float *x = (const float *)(const void *)ampk_view_buf_row(m, v[0], 0u);
    const float *st_in = (const float *)(const void *)ampk_view_buf_row(m, v[1], 0u);
    const float *h_prev = st_in;
    const float *c_prev = st_in + hid;
    ampk_ten_ref wt;
    ampk_view_ten(m, v[2], &wt);
    const float *w = (const float *)(const void *)wt.q;
    const float *bias = NULL;
    if ((fl & AMPK_OPF_BIAS) != 0u) {
        ampk_ten_ref bt;
        ampk_view_ten(m, v[5], &bt);
        bias = (const float *)(const void *)bt.q;
    }
    float u[2048];
    for (uint32_t i = 0u; i < in_dim; i++) {
        if (!ampk_is_finite(x[i])) return AMPK_ERR_NONFINITE;
        u[i] = x[i];
    }
    for (uint32_t i = 0u; i < hid; i++) {
        if (!ampk_is_finite(h_prev[i]) || !ampk_is_finite(c_prev[i])) return AMPK_ERR_NONFINITE;
        u[in_dim + i] = h_prev[i];
    }
    float *out_h = (float *)(void *)ampk_view_buf_row(m, v[3], 0u);
    float *st_out = (float *)(void *)ampk_view_buf_row(m, v[4], 0u);
    float *stage_h = st_out;
    float *stage_c = st_out + hid;
    uint32_t dim = in_dim + hid;
    for (uint32_t j = 0u; j < hid; j++) {
        float gi = m->tier->dot_f32(w + (uint64_t)j * dim, u, dim);
        float gf = m->tier->dot_f32(w + (uint64_t)(hid + j) * dim, u, dim);
        float gg = m->tier->dot_f32(w + (uint64_t)(2u * hid + j) * dim, u, dim);
        float go = m->tier->dot_f32(w + (uint64_t)(3u * hid + j) * dim, u, dim);
        if (bias) {
            gi = gi + bias[j];
            gf = gf + bias[hid + j];
            gg = gg + bias[2u * hid + j];
            go = go + bias[3u * hid + j];
        }
        if (!ampk_is_finite(gi) || !ampk_is_finite(gf) || !ampk_is_finite(gg) || !ampk_is_finite(go)) {
            return AMPK_ERR_NONFINITE;
        }
        float c_new = sp_sigmoid(gf) * c_prev[j] + sp_sigmoid(gi) * sp_tanh(gg);
        if (!ampk_is_finite(c_new)) return AMPK_ERR_NONFINITE;
        float h_new = sp_sigmoid(go) * sp_tanh(c_new);
        if (!ampk_is_finite(h_new)) return AMPK_ERR_NONFINITE;
        out_h[j] = h_new;
        stage_h[j] = h_new;
        stage_c[j] = c_new;
    }
    return AMPK_OK;
}

typedef struct {
    const ampk_model *m;
    const float *q_fixed; /* non-NULL: the single query row of a POOL attention probe (vision) */
    uint32_t v_q;
    uint32_t v_k;
    uint32_t v_v;
    uint32_t v_out;
    uint32_t t_src;
    float scale;
} full_attn_ctx;

/* Full-mode F32 self-attention worker (Section 5.6, 64-pos tiles, item = row * kvh + kh). */
static int full_attn_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const full_attn_ctx *c = (const full_attn_ctx *)p;
    const ampk_model *m = c->m;
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t qpk = heads / kvh;
    uint8_t *scr = m->r4_scratch + (uint64_t)tid * m->lay.per_thread_scratch;
    float *scores = (float *)(void *)scr;
    float *O_arr = scores + (uint64_t)qpk * 66u;
    float ot[256];
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&ot[0]);

    for (uint32_t item = begin; item < end; item++) {
        uint32_t row = item / kvh;
        uint32_t kh = item % kvh;
        const float *q_row = c->q_fixed ? c->q_fixed : (const float *)(const void *)ampk_view_buf_row(m, c->v_q, row);
        float *out_row = (float *)(void *)ampk_view_buf_row(m, c->v_out, row);
        for (uint32_t qi = 0u; qi < qpk; qi++) {
            uint32_t qh = kh * qpk + qi;
            const float *qp = q_row + (uint64_t)qh * hd;
            float *sc = scores + (uint64_t)qi * 64u;
            float *O = O_arr + (uint64_t)qi * hd;
            float M = 0.0f, L = 0.0f;
            for (uint32_t t0 = 0u; t0 < c->t_src; t0 += 64u) {
                uint32_t tlen = (c->t_src - t0 < 64u) ? (c->t_src - t0) : 64u;
                float m_t = 0.0f;
                for (uint32_t j = 0u; j < tlen; j++) {
                    const float *kp = (const float *)(const void *)ampk_view_buf_row(m, c->v_k, t0 + j) + (uint64_t)kh * hd;
                    float sj = m->tier->dot_f32(kp, qp, hd) * c->scale;
                    if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                    sc[j] = sj;
                    m_t = (j == 0u) ? sj : ampk_fmax(m_t, sj);
                }
                float ep[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
                for (uint32_t d = 0u; d < hd; d++) ot[d] = 0.0f;
                for (uint32_t j = 0u; j < tlen; j++) {
                    float ej = sp_expdiff(sc[j], m_t);
                    ep[j & 7u] += ej;
                    const float *vp = (const float *)(const void *)ampk_view_buf_row(m, c->v_v, t0 + j) + (uint64_t)kh * hd;
                    for (uint32_t d = 0u; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
                }
                float l_t = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
                if (t0 == 0u) {
                    M = m_t;
                    L = l_t;
                    for (uint32_t d = 0u; d < hd; d++) O[d] = ot[d];
                } else {
                    float m_new = ampk_fmax(M, m_t);
                    float a = sp_expdiff(M, m_new);
                    float b = sp_expdiff(m_t, m_new);
                    L = L * a + l_t * b;
                    for (uint32_t d = 0u; d < hd; d++) O[d] = O[d] * a + ot[d] * b;
                    M = m_new;
                }
            }
            float *dst = out_row + (uint64_t)qh * hd;
            for (uint32_t d = 0u; d < hd; d++) {
                float ov = O[d] / L;
                if (!ampk_is_finite(ov)) return AMPK_ERR_NONFINITE;
                dst[d] = ov;
            }
        }
    }
    return AMPK_OK;
}

/* Full-mode F32 attention of `rows` query rows (or one fixed query row, q_fixed) over the T_src key and value
 * rows of buffer views: op 20 mode 1 (Whisper and vision encoders) and the vision POOL attention probe. */
int ampk_full_attn(const ampk_model *m, uint32_t v_q, const float *q_fixed, uint32_t v_k, uint32_t v_v,
                   uint32_t v_out, uint32_t rows, float scale) {
    uint32_t t_src = ampk_meta32(&m->pi, AMPK_M_T_SRC);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    full_attn_ctx c = {m, q_fixed, v_q, v_k, v_v, v_out, t_src, scale};
    return ampk_run_par(m, rows * kvh, full_attn_worker, &c);
}

/* Op 20 (mode 1): full-mode F32 ATTN over Q, K, V buffer views. */
static int exec_full_attn(const ampk_model *m, const uint32_t *v, float scale) {
    return ampk_full_attn(m, v[0], NULL, v[1], v[2], v[3], ampk_meta32(&m->pi, AMPK_M_T_SRC), scale);
}

/* Closed-form ENCODER_KV strides matching Appendix A.6 and theorem B35. */
static void enc_kv_strides(const ampk_model *m, uint64_t *row_b, uint64_t *head_s,
                           uint64_t *side_s, uint64_t *layer_s) {
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    uint32_t t_src = ampk_meta32(&m->pi, AMPK_M_T_SRC);
    *row_b = (kv_fmt == AMPK_DT_F16) ? (2ull * hd) : (34ull * (hd / 32u));
    *head_s = (uint64_t)t_src * (*row_b);
    *side_s = (uint64_t)kvh * (*head_s);
    *layer_s = 2ull * (*side_s);
}

/* Op 27: CROSS_KV (writes ENCODER_KV role at (layer, K/V, kv_head, src_pos) in F16 or Q8_0). */
AMPK_SP_COLD
static int exec_cross_kv(const ampk_model *m, const uint32_t *v, uint32_t layer) {
    uint8_t *enc_kv = m->role_ptr[AMPK_ROLE_ENCODER_KV];
    if (!enc_kv) return AMPK_ERR_BACKEND;
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t kv_fmt = ampk_meta32(&m->pi, AMPK_M_KV_FORMAT);
    uint32_t t_src = ampk_meta32(&m->pi, AMPK_M_T_SRC);
    uint64_t row_b = 0u, head_s = 0u, side_s = 0u, layer_s = 0u;
    enc_kv_strides(m, &row_b, &head_s, &side_s, &layer_s);
    uint8_t *k_layer = enc_kv + (uint64_t)layer * layer_s;
    uint8_t *v_layer = k_layer + side_s;
    for (uint32_t p = 0u; p < t_src; p++) {
        const float *krow = (const float *)(const void *)ampk_view_buf_row(m, v[0], p);
        const float *vrow = (const float *)(const void *)ampk_view_buf_row(m, v[1], p);
        for (uint32_t h = 0u; h < kvh; h++) {
            uint64_t off = (uint64_t)h * head_s + (uint64_t)p * row_b;
            int rc = ampk_store_kv_row(m, krow + (uint64_t)h * hd, k_layer + off, hd, kv_fmt);
            if (rc != AMPK_OK) return rc;
            rc = ampk_store_kv_row(m, vrow + (uint64_t)h * hd, v_layer + off, hd, kv_fmt);
            if (rc != AMPK_OK) return rc;
        }
    }
    return AMPK_OK;
}

/* Op 28: CROSS_ATTN (reads ENCODER_KV role for decoder layer `layer` across T_src positions). */
int ampk_exec_cross_attn(const ampk_model *m, const uint32_t *v, uint32_t layer, float scale, uint32_t n) {
    const uint8_t *enc_kv = m->role_ptr[AMPK_ROLE_ENCODER_KV];
    if (!enc_kv) return AMPK_ERR_BACKEND;
    uint32_t t_src = ampk_meta32(&m->pi, AMPK_M_T_SRC);
    uint64_t row_b = 0u, head_s = 0u, side_s = 0u, layer_s = 0u;
    enc_kv_strides(m, &row_b, &head_s, &side_s, &layer_s);
    return ampk_op_kv_attn(m, v, enc_kv, layer_s, side_s, head_s, row_b, layer, scale, 0u, n, 0, t_src);
}

/* Execute the AUDIO_ENCODE program (Whisper front end + encoder + CROSS_KV). */
AMPK_SP_COLD
int ampk_exec_audio_encode(ampk_model *m) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    const uint8_t *ops_base = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * nv;
    for (uint32_t idx = 0u; idx < m->audio_op_count; idx++) {
        const uint8_t *o = ops_base + 64ull * (m->audio_first_op + idx);
        uint32_t op = ampk_le16(o + AMPK_O_OPCODE);
        uint32_t fl = ampk_le16(o + AMPK_O_FLAGS);
        uint32_t n_ops = o[AMPK_O_OPERANDS];
        uint32_t v[6];
        for (uint32_t k = 0u; k < 6u; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
        uint32_t i0 = ampk_le32(o + AMPK_O_INTS);
        uint32_t i1 = ampk_le32(o + AMPK_O_INTS + 4u);
        uint32_t i2 = ampk_le32(o + AMPK_O_INTS + 8u);
        uint32_t i3 = ampk_le32(o + AMPK_O_INTS + 12u);
        uint32_t i4 = ampk_le32(o + AMPK_O_INTS + 16u);
        uint32_t i5 = ampk_le32(o + AMPK_O_INTS + 20u);
        float f0 = ampk_bits_f32(ampk_le32(o + AMPK_O_F32));
        int rc = AMPK_OK;
        switch (op) {
            case AMPK_OP_LAYERNORM: rc = ampk_op_norm(m, op, fl, v, i0, f0, view_rows_static(m, v[0])); break;
            case AMPK_OP_QUANT_A8: rc = ampk_op_quant_a8(m, fl, v, i0, view_rows_static(m, v[0])); break;
            case AMPK_OP_MATMUL: rc = ampk_op_matmul(m, fl, v, view_rows_static(m, v[1])); break;
            case AMPK_OP_ADD:
            case AMPK_OP_GELU:
            case AMPK_OP_POS_EMBED: rc = ampk_op_elem(m, op, fl, v, i0, i1, 0u, view_rows_static(m, v[0])); break;
            case AMPK_OP_REFLECT_PAD: rc = exec_reflect_pad(m, fl, v, i0, i1, i2); break;
            case AMPK_OP_STFT_POWER: rc = exec_stft_power(m, n_ops, v, i0); break;
            case AMPK_OP_MEL_LOG: rc = exec_mel_log(m, v, i0); break;
            case AMPK_OP_CONV1D: rc = exec_conv1d(m, fl, v, i0, i1, i2, i3, i4, i5); break;
            case AMPK_OP_ATTN: rc = (i1 == 1u) ? exec_full_attn(m, v, f0) : AMPK_ERR_UNSUPPORTED; break;
            case AMPK_OP_CROSS_KV: rc = exec_cross_kv(m, v, i0); break;
            default: rc = AMPK_ERR_UNSUPPORTED; break;
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* Execute the VAD_STEP program (Silero VAD v5). */
AMPK_SP_COLD
int ampk_exec_vad_step(ampk_model *m) {
    uint32_t np = ampk_le32(m->plan_sec + AMPK_P_PROGRAMS);
    uint32_t nv = ampk_le32(m->plan_sec + AMPK_P_VIEWS);
    const uint8_t *ops_base = m->plan_sec + AMPK_PLAN_HEADER + 16ull * np + 32ull * nv;
    for (uint32_t idx = 0u; idx < m->vad_op_count; idx++) {
        const uint8_t *o = ops_base + 64ull * (m->vad_first_op + idx);
        uint32_t op = ampk_le16(o + AMPK_O_OPCODE);
        uint32_t fl = ampk_le16(o + AMPK_O_FLAGS);
        uint32_t v[6];
        for (uint32_t k = 0u; k < 6u; k++) v[k] = ampk_le32(o + AMPK_O_VIEWS + 4u * k);
        uint32_t i0 = ampk_le32(o + AMPK_O_INTS);
        uint32_t i1 = ampk_le32(o + AMPK_O_INTS + 4u);
        uint32_t i2 = ampk_le32(o + AMPK_O_INTS + 8u);
        uint32_t i3 = ampk_le32(o + AMPK_O_INTS + 12u);
        uint32_t i4 = ampk_le32(o + AMPK_O_INTS + 16u);
        uint32_t i5 = ampk_le32(o + AMPK_O_INTS + 20u);
        int rc = AMPK_OK;
        switch (op) {
            case AMPK_OP_RELU: rc = exec_relu(m, v, i0); break;
            case AMPK_OP_SIGMOID: rc = exec_sigmoid(m, v, i0); break;
            case AMPK_OP_COPY: rc = exec_copy(m, v, i0); break;
            case AMPK_OP_CONCAT: rc = exec_concat(m, v, i0, i1); break;
            case AMPK_OP_REFLECT_PAD: rc = exec_reflect_pad(m, fl, v, i0, i1, i2); break;
            case AMPK_OP_CONV1D: rc = exec_conv1d(m, fl, v, i0, i1, i2, i3, i4, i5); break;
            case AMPK_OP_MAGNITUDE: rc = exec_magnitude(m, v, i0); break;
            case AMPK_OP_LSTM: rc = exec_lstm(m, fl, v, i0, i1); break;
            default: rc = AMPK_ERR_UNSUPPORTED; break;
        }
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
