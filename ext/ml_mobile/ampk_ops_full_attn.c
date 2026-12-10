/* AMPK full-mode F32 attention (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.6, 9.3 and 9.4): op 20 mode 1 of the
 * Whisper and vision encoders and the single-query POOL attention probe of SigLIP. One small unit shared by the
 * speech, vision and full profiles, so the text profile links 0 bytes of it and a vision-only build needs none of
 * the speech front end (STFT, MEL_LOG, CONV1D, LSTM). ampk_run.c carries no weak fallback: a build linking
 * ampk_ops_speech.c or ampk_ops_vision.c without this unit fails at link time instead of reporting
 * AMPK_ERR_UNSUPPORTED at run time.
 * 100% freestanding C11: zero OS headers, zero libm, zero heap allocations, bit-exact across all CPU tiers and
 * thread counts. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__clang__)
#define AMPK_FA_COLD __attribute__((noinline, minsize))
#elif defined(__GNUC__)
#define AMPK_FA_COLD __attribute__((noinline, optimize("Os", "fp-contract=off")))
#else
#define AMPK_FA_COLD
#endif

/* Shared noinline exp(a - b) wrapper so the online-softmax rescale emits once. */
AMPK_FA_COLD static float fa_expdiff(float a, float b) { return ampk_expdiff_f32(a, b); }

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

/* Vectorized 0-ULP P*V accumulation for F32 value row: ot[d] += ej * vp[d] (zero FMA). */
static inline void attn_acc_v_f32(float *ot, const float *vp, float ej, uint32_t hd) {
#if defined(__aarch64__)
    uint32_t d = 0u;
    for (; d + 4u <= hd; d += 4u) {
        vst1q_f32(ot + d, vaddq_f32(vld1q_f32(ot + d), vmulq_n_f32(vld1q_f32(vp + d), ej)));
    }
    for (; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
#elif defined(__wasm_simd128__)
    v128_t vej = wasm_f32x4_splat(ej);
    uint32_t d = 0u;
    for (; d + 4u <= hd; d += 4u) {
        wasm_v128_store(ot + d, wasm_f32x4_add(wasm_v128_load(ot + d), wasm_f32x4_mul(vej, wasm_v128_load(vp + d))));
    }
    for (; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
#else
    for (uint32_t d = 0u; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
#endif
}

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
                    float ej = fa_expdiff(sc[j], m_t);
                    ep[j & 7u] += ej;
                    const float *vp = (const float *)(const void *)ampk_view_buf_row(m, c->v_v, t0 + j) + (uint64_t)kh * hd;
                    attn_acc_v_f32(ot, vp, ej, hd);
                }
                float l_t = ((ep[0] + ep[1]) + (ep[2] + ep[3])) + ((ep[4] + ep[5]) + (ep[6] + ep[7]));
                if (t0 == 0u) {
                    M = m_t;
                    L = l_t;
                    for (uint32_t d = 0u; d < hd; d++) O[d] = ot[d];
                } else {
                    float m_new = ampk_fmax(M, m_t);
                    float a = fa_expdiff(M, m_new);
                    float b = fa_expdiff(m_t, m_new);
                    L = L * a + l_t * b;
                    ampk_attn_rescale_f32(O, ot, a, b, hd);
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
