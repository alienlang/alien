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

/* In-place 4-wide 0-ULP exp(sc[j] - m_t) across tlen <= 64 scores (speech/vision only, 0 B in text builds). */
__attribute__((noinline))
static void fa_expdiff_inplace(float *sc, float m_t, uint32_t tlen) {
    uint32_t j = 0u;
#if defined(__aarch64__)
    float32x4_t vm = vdupq_n_f32(m_t);
    uint32x4_t abs_m = vdupq_n_u32(0x7FFFFFFFu), lim = vdupq_n_u32(0x42AE0000u);
    for (; j + 4u <= tlen; j += 4u) {
        float32x4_t d = vsubq_f32(vld1q_f32(sc + j), vm);
        if (__builtin_expect(vmaxvq_u32(vcgeq_u32(vandq_u32(vreinterpretq_u32_f32(d), abs_m), lim)) != 0u, 0)) {
            for (uint32_t k = 0u; k < 4u; k++) sc[j + k] = fa_expdiff(sc[j + k], m_t);
            continue;
        }
        vst1q_f32(sc + j, ampk_exp_f32x4_fast(d));
    }
#elif defined(__wasm_simd128__)
    v128_t vm = wasm_f32x4_splat(m_t);
    v128_t abs_m = wasm_i32x4_splat(0x7FFFFFFF), lim = wasm_i32x4_splat(0x42AE0000);
    for (; j + 4u <= tlen; j += 4u) {
        v128_t d = wasm_f32x4_sub(wasm_v128_load(sc + j), vm);
        if (__builtin_expect(wasm_v128_any_true(wasm_u32x4_ge(wasm_v128_and(d, abs_m), lim)), 0)) {
            for (uint32_t k = 0u; k < 4u; k++) sc[j + k] = fa_expdiff(sc[j + k], m_t);
            continue;
        }
        wasm_v128_store(sc + j, ampk_exp_f32x4_fast(d));
    }
#endif
    for (; j < tlen; j++) sc[j] = fa_expdiff(sc[j], m_t);
}

typedef struct {
    const ampk_model *m;
    const float *q_fixed; /* non-NULL: the single query row of a POOL attention probe (vision) */
    uint32_t v_q;
    uint32_t v_k;
    uint32_t v_v;
    uint32_t v_out;
    uint32_t rows;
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

/* Full-mode F32 self-attention worker (Section 5.6, 64-pos KV tiles, 4-query-row K/V sharing):
 * stores running O directly in the non-overlapping v_out view and evaluates expdiff in-place in sc4
 * so stack usage stays ~5.5 KiB (well below 16 KiB AMPK_STACK_TOUCH_BYTES). */
static int full_attn_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const full_attn_ctx *c = (const full_attn_ctx *)p;
    const ampk_model *m = c->m;
    uint32_t heads = ampk_meta32(&m->pi, AMPK_M_HEADS);
    uint32_t kvh = ampk_meta32(&m->pi, AMPK_M_KV_HEADS);
    uint32_t hd = ampk_meta32(&m->pi, AMPK_M_HEAD_DIM);
    uint32_t qpk = heads / kvh;
    float sc4[4][64], ot4[4][256];
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&ot4[0][0]);

    for (uint32_t item = begin; item < end; item++) {
        uint32_t r0 = (item / kvh) * 4u;
        uint32_t mc = (c->rows - r0 < 4u) ? (c->rows - r0) : 4u;
        uint32_t kh = item % kvh;
        for (uint32_t qi = 0u; qi < qpk; qi++) {
            uint32_t qh = kh * qpk + qi;
            const float *q_ptrs[4];
            float *o_ptrs[4];
            for (uint32_t rk = 0u; rk < mc; rk++) {
                const float *qr = c->q_fixed ? c->q_fixed
                                             : (const float *)(const void *)ampk_view_buf_row(m, c->v_q, r0 + rk);
                q_ptrs[rk] = qr + (uint64_t)qh * hd;
                o_ptrs[rk] = (float *)(void *)ampk_view_buf_row(m, c->v_out, r0 + rk) + (uint64_t)qh * hd;
            }
            float M[4] = {0.0f, 0.0f, 0.0f, 0.0f};
            float L[4] = {0.0f, 0.0f, 0.0f, 0.0f};
            for (uint32_t t0 = 0u; t0 < c->t_src; t0 += 64u) {
                uint32_t tlen = (c->t_src - t0 < 64u) ? (c->t_src - t0) : 64u;
                float m_t[4] = {0.0f, 0.0f, 0.0f, 0.0f};
                for (uint32_t j = 0u; j < tlen; j++) {
                    const float *kp = (const float *)(const void *)ampk_view_buf_row(m, c->v_k, t0 + j) + (uint64_t)kh * hd;
                    float dots[4];
                    if (mc == 1u) dots[0] = m->tier->dot_f32(kp, q_ptrs[0], hd);
                    else ampk_dot_f32_mt(kp, q_ptrs, mc, hd, dots);
                    for (uint32_t rk = 0u; rk < mc; rk++) {
                        float sj = dots[rk] * c->scale;
                        if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                        sc4[rk][j] = sj;
                        m_t[rk] = (j == 0u) ? sj : ampk_fmax(m_t[rk], sj);
                    }
                }
                float ep[4][8];
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    fa_expdiff_inplace(sc4[rk], m_t[rk], tlen);
                    for (uint32_t u = 0u; u < 8u; u++) ep[rk][u] = 0.0f;
                    for (uint32_t d = 0u; d < hd; d++) ot4[rk][d] = 0.0f;
                }
                for (uint32_t j = 0u; j < tlen; j++) {
                    const float *vp = (const float *)(const void *)ampk_view_buf_row(m, c->v_v, t0 + j) + (uint64_t)kh * hd;
                    for (uint32_t rk = 0u; rk < mc; rk++) {
                        float ej = sc4[rk][j];
                        ep[rk][j & 7u] += ej;
                        attn_acc_v_f32(ot4[rk], vp, ej, hd);
                    }
                }
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    float l_t = ((ep[rk][0] + ep[rk][1]) + (ep[rk][2] + ep[rk][3])) +
                                ((ep[rk][4] + ep[rk][5]) + (ep[rk][6] + ep[rk][7]));
                    if (t0 == 0u) {
                        M[rk] = m_t[rk];
                        L[rk] = l_t;
                        for (uint32_t d = 0u; d < hd; d++) o_ptrs[rk][d] = ot4[rk][d];
                    } else {
                        float m_new = ampk_fmax(M[rk], m_t[rk]);
                        float a = fa_expdiff(M[rk], m_new);
                        float b = fa_expdiff(m_t[rk], m_new);
                        L[rk] = L[rk] * a + l_t * b;
                        ampk_attn_rescale_f32(o_ptrs[rk], ot4[rk], a, b, hd);
                        M[rk] = m_new;
                    }
                }
            }
            for (uint32_t rk = 0u; rk < mc; rk++) {
                float *dst = o_ptrs[rk];
                for (uint32_t d = 0u; d < hd; d++) {
                    float ov = dst[d] / L[rk];
                    if (!ampk_is_finite(ov)) return AMPK_ERR_NONFINITE;
                    dst[d] = ov;
                }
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
    full_attn_ctx c = {m, q_fixed, v_q, v_k, v_v, v_out, rows, t_src, scale};
    uint32_t rgrps = (rows + 3u) / 4u;
    return ampk_run_par(m, rgrps * kvh, full_attn_worker, &c);
}
