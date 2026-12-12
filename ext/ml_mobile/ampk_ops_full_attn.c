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
#elif defined(AMPK_X64_SIMD)
    ampk_vf32x4 vej = ampk_x64_splat(ej);
    uint32_t d = 0u;
    for (; d + 4u <= hd; d += 4u) ampk_x64_st4(ot + d, ampk_x64_ld4(ot + d) + vej * ampk_x64_ld4(vp + d));
    for (; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
#else
    for (uint32_t d = 0u; d < hd; d++) ot[d] = ot[d] + ej * vp[d];
#endif
}

#if defined(__aarch64__)
/* Register-resident 4-query x 16-dim outer-d P*V accumulation for FULL_ATTN (16 accs, 0-ULP, zero FMA). */
__attribute__((noinline))
static void full_attn_pv4_neon(const float *const v_ptrs[64], const float sc4[4][64],
                               uint32_t tlen, uint32_t hd, float ot4[4][256]) {
    uint32_t d = 0u;
    for (; d + 16u <= hd; d += 16u) {
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t o00 = zf, o01 = zf, o02 = zf, o03 = zf;
        float32x4_t o10 = zf, o11 = zf, o12 = zf, o13 = zf;
        float32x4_t o20 = zf, o21 = zf, o22 = zf, o23 = zf;
        float32x4_t o30 = zf, o31 = zf, o32 = zf, o33 = zf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (uint32_t jv = 0u; jv < tlen; jv++) {
            const float *vp = v_ptrs[jv] + d;
            float32x4_t v0 = vld1q_f32(vp), v1 = vld1q_f32(vp + 4u), v2 = vld1q_f32(vp + 8u), v3 = vld1q_f32(vp + 12u);
            float e0 = sc4[0][jv], e1 = sc4[1][jv], e2 = sc4[2][jv], e3 = sc4[3][jv];
            o00 = vaddq_f32(o00, vmulq_n_f32(v0, e0)); o01 = vaddq_f32(o01, vmulq_n_f32(v1, e0));
            o02 = vaddq_f32(o02, vmulq_n_f32(v2, e0)); o03 = vaddq_f32(o03, vmulq_n_f32(v3, e0));
            o10 = vaddq_f32(o10, vmulq_n_f32(v0, e1)); o11 = vaddq_f32(o11, vmulq_n_f32(v1, e1));
            o12 = vaddq_f32(o12, vmulq_n_f32(v2, e1)); o13 = vaddq_f32(o13, vmulq_n_f32(v3, e1));
            o20 = vaddq_f32(o20, vmulq_n_f32(v0, e2)); o21 = vaddq_f32(o21, vmulq_n_f32(v1, e2));
            o22 = vaddq_f32(o22, vmulq_n_f32(v2, e2)); o23 = vaddq_f32(o23, vmulq_n_f32(v3, e2));
            o30 = vaddq_f32(o30, vmulq_n_f32(v0, e3)); o31 = vaddq_f32(o31, vmulq_n_f32(v1, e3));
            o32 = vaddq_f32(o32, vmulq_n_f32(v2, e3)); o33 = vaddq_f32(o33, vmulq_n_f32(v3, e3));
        }
        vst1q_f32(ot4[0] + d, o00); vst1q_f32(ot4[0] + d + 4u, o01); vst1q_f32(ot4[0] + d + 8u, o02); vst1q_f32(ot4[0] + d + 12u, o03);
        vst1q_f32(ot4[1] + d, o10); vst1q_f32(ot4[1] + d + 4u, o11); vst1q_f32(ot4[1] + d + 8u, o12); vst1q_f32(ot4[1] + d + 12u, o13);
        vst1q_f32(ot4[2] + d, o20); vst1q_f32(ot4[2] + d + 4u, o21); vst1q_f32(ot4[2] + d + 8u, o22); vst1q_f32(ot4[2] + d + 12u, o23);
        vst1q_f32(ot4[3] + d, o30); vst1q_f32(ot4[3] + d + 4u, o31); vst1q_f32(ot4[3] + d + 8u, o32); vst1q_f32(ot4[3] + d + 12u, o33);
    }
    for (; d < hd; d++) {
        float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
        for (uint32_t jv = 0u; jv < tlen; jv++) {
            float vd = v_ptrs[jv][d];
            a0 = a0 + sc4[0][jv] * vd; a1 = a1 + sc4[1][jv] * vd;
            a2 = a2 + sc4[2][jv] * vd; a3 = a3 + sc4[3][jv] * vd;
        }
        ot4[0][d] = a0; ot4[1][d] = a1; ot4[2][d] = a2; ot4[3][d] = a3;
    }
}
#endif

/* Full-mode F32 self-attention worker (Section 5.6, 64-pos KV tiles, 4-query-row K/V sharing):
 * stores running O directly in the non-overlapping v_out view and evaluates expdiff in-place in sc4
 * so stack usage stays ~6 KiB (well below 16 KiB AMPK_STACK_TOUCH_BYTES). */
AMPK_FA_COLD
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
                uint32_t j = 0u;
                if (mc == 4u) {
                    for (; j + 4u <= tlen; j += 4u) {
                        const float *k_ptrs[4];
                        float dots16[16];
                        for (uint32_t kj = 0u; kj < 4u; kj++) {
                            k_ptrs[kj] = (const float *)(const void *)ampk_view_buf_row(m, c->v_k, t0 + j + kj) + (uint64_t)kh * hd;
                        }
                        ampk_dot_f32_4x4(k_ptrs, q_ptrs, hd, dots16);
                        for (uint32_t kj = 0u; kj < 4u; kj++) {
                            for (uint32_t rk = 0u; rk < 4u; rk++) {
                                float sj = dots16[kj * 4u + rk] * c->scale;
                                if (!ampk_is_finite(sj)) return AMPK_ERR_NONFINITE;
                                sc4[rk][j + kj] = sj;
                                m_t[rk] = (j + kj == 0u) ? sj : ampk_fmax(m_t[rk], sj);
                            }
                        }
                    }
                }
                for (; j < tlen; j++) {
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
                float l_t[4];
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    ampk_expdiff_row_f32(sc4[rk], m_t[rk], tlen);
                    l_t[rk] = ampk_sum_f32(sc4[rk], tlen);
                }
#if defined(__aarch64__)
                if (mc == 4u) {
                    const float *v_ptrs[64];
                    for (uint32_t jv = 0u; jv < tlen; jv++) {
                        v_ptrs[jv] = (const float *)(const void *)ampk_view_buf_row(m, c->v_v, t0 + jv) + (uint64_t)kh * hd;
                    }
                    full_attn_pv4_neon(v_ptrs, sc4, tlen, hd, ot4);
                } else
#endif
                {
                    for (uint32_t rk = 0u; rk < mc; rk++) {
                        for (uint32_t d = 0u; d < hd; d++) ot4[rk][d] = 0.0f;
                    }
                    for (uint32_t jv = 0u; jv < tlen; jv++) {
                        const float *vp = (const float *)(const void *)ampk_view_buf_row(m, c->v_v, t0 + jv) + (uint64_t)kh * hd;
                        for (uint32_t rk = 0u; rk < mc; rk++) attn_acc_v_f32(ot4[rk], vp, sc4[rk][jv], hd);
                    }
                }
                for (uint32_t rk = 0u; rk < mc; rk++) {
                    if (t0 == 0u) {
                        M[rk] = m_t[rk];
                        L[rk] = l_t[rk];
                        for (uint32_t d = 0u; d < hd; d++) o_ptrs[rk][d] = ot4[rk][d];
                    } else {
                        float m_new = ampk_fmax(M[rk], m_t[rk]);
                        float a = fa_expdiff(M[rk], m_new);
                        float b = fa_expdiff(m_t[rk], m_new);
                        L[rk] = L[rk] * a + l_t[rk] * b;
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
