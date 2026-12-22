/* AMPK scalar tier: portable C11 reference kernels every other tier must match bit-for-bit
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3, 5.3, 5.4 and 5.5). Compiled minsize on AArch64/Wasm32. */
#include "ampk_kernels.h"

#if (defined(__aarch64__) || defined(__wasm__)) && defined(__clang__)
#pragma clang attribute push(__attribute__((minsize)), apply_to = function)
#endif

static int scan_amax_scalar(const float *x, size_t n, uint32_t *out_bits) {
    uint32_t amax = 0u;
    for (size_t j = 0u; j < n; j++) {
        uint32_t u = ampk_f32_bits(x[j]);
        if ((u & 0x7F800000u) == 0x7F800000u) return 0;
        if ((u & 0x7FFFFFFFu) > amax) amax = u & 0x7FFFFFFFu;
    }
    *out_bits = amax; return 1;
}

static int16_t quant_group32(const float *x, float id, uint8_t *dst) {
    int32_t s = 0;
    for (int j = 0; j < 32; j++) {
        int32_t q = (int32_t)ampk_rne_small(x[j] * id);
        if (q > 127) q = 127; else if (q < -127) q = -127;
        dst[j] = (uint8_t)(int8_t)q; s += q;
    }
    return (int16_t)s;
}

AMPK_DEF_QUANT_A8(static, quant_a8_scalar, scan_amax_scalar, quant_group32, ampk_f32_to_f16, )

static inline int32_t dot_s8_n(const uint8_t *w, const uint8_t *a, size_t n) {
    int32_t s = 0;
    for (size_t j = 0u; j < n; j++) s += (int32_t)(int8_t)w[j] * (int32_t)(int8_t)a[j];
    return s;
}

static inline int32_t dot_q4_x88_n(const uint8_t *w, const uint8_t *a0, const uint8_t *a1, size_t n) {
    int32_t s = 0;
    for (size_t j = 0u; j < n; j++)
        s += (int32_t)(int8_t)(uint8_t)(w[j] << 4) * (int32_t)(int8_t)a0[j] +
             (int32_t)(int8_t)(uint8_t)(w[j] & 0xF0u) * (int32_t)(int8_t)a1[j];
    return s;
}

static float dot_q_l0_scalar(int is_q4, const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    size_t ws = is_q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES;
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * ws, *ab = a + b * AMPK_A8_32_BYTES;
        int32_t isum = 0;
        if (is_q4) {
            for (int j = 0; j < 16; j++)
                isum += ((int32_t)(wb[2 + j] & 15u) - 8) * (int32_t)(int8_t)ab[4 + j] +
                        ((int32_t)(wb[2 + j] >> 4) - 8) * (int32_t)(int8_t)ab[20 + j];
        } else {
            isum = dot_s8_n(wb + 2, ab + 4, 32u);
        }
        acc[b & 1u] += (float)isum * (ampk_f16_to_f32(ampk_load_u16(wb)) * ampk_f16_to_f32(ampk_load_u16(ab)));
    }
    return acc[0] + acc[1];
}

/* Unified Layout-1 (is_l2=0: 4 rows, 1 chunk) / Layout-2 (is_l2=1: 8 rows, 2 or 4 chunks) Q8_0/Q4_0 dot. */
static void dot_q_l12_scalar(int is_l2, int is_q4, const uint8_t *wq, const uint8_t *ws,
                             const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    size_t nr = is_l2 ? 8u : 4u, nch = is_l2 ? (is_q4 ? 2u : 4u) : 1u, clen = is_l2 ? 8u : (is_q4 ? 16u : 32u);
    size_t bstride = nr * nch * clen;
    for (size_t t = 0u; t < m; t++) {
        float acc[8][2] = {{0.0f}};
        const uint8_t *a = nb ? a_ptrs[t] : NULL;
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *ab = a + b * AMPK_A8_32_BYTES, *wb = wq + b * bstride;
            float da = ampk_f16_to_f32(ampk_load_u16(ab));
            for (size_t l = 0u; l < nr; l++) {
                int32_t sum = 0;
                for (size_t c = 0u; c < nch; c++) {
                    const uint8_t *qc = wb + (c * nr + l) * clen;
                    sum += is_q4 ? dot_q4_x88_n(qc, ab + 4u + c * clen, ab + 20u + c * clen, clen)
                                 : dot_s8_n(qc, ab + 4u + c * clen, clen);
                }
                float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * nr + l) * 2u));
                acc[l][b & 1u] += (float)(is_q4 ? (sum / 16) : sum) * (dw * da);
            }
        }
        for (size_t l = 0u; l < nr; l++) out[t * nr + l] = acc[l][0] + acc[l][1];
    }
}

static float dot_q4_k_strided_scalar(const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qst, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *hb = hdr + s * hs, *qb = qs + s * qst, *ab = a + s * AMPK_A8_256_BYTES;
        int32_t sum_s = 0, sum_m = 0;
        for (unsigned p = 0u; p < 4u; p++) {
            const uint8_t *qp = qb + p * 32u, *ap0 = ab + 20u + p * 64u;
            for (unsigned h = 0u; h < 2u; h++) {
                int32_t sc, mn, is = 0; ampk_q4_k_decode_sc_m(hb + 4, 2u * p + h, &sc, &mn);
                for (int j = 0; j < 32; j++)
                    is += (int32_t)(h ? (qp[j] >> 4) : (qp[j] & 15u)) * (int32_t)(int8_t)ap0[h * 32u + (unsigned)j];
                sum_s += sc * is; sum_m += mn * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + h) * 2u);
            }
        }
        float dw = ampk_f16_to_f32(ampk_load_u16(hb)), dm = ampk_f16_to_f32(ampk_load_u16(hb + 2)), da = ampk_bits_f32(ampk_load_u32(ab));
        acc[s & 1u] += ((float)sum_s * (dw * da) - (float)sum_m * (dm * da));
    }
    return acc[0] + acc[1];
}

static float dot_q6_k_strided_scalar(const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qst, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *hb = hdr + s * hs, *qb = qs + s * qst, *ab = a + s * AMPK_A8_256_BYTES;
        int32_t sum_s = 0;
        for (unsigned half = 0u; half < 2u; half++) {
            const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u, *sc = hb + half * 8u, *aq = ab + 20u + half * 128u;
            for (unsigned is = 0u; is < 2u; is++) {
                int32_t d[4] = {0, 0, 0, 0};
                for (unsigned j = 0u; j < 16u; j++) {
                    unsigned l = is * 16u + j;
                    for (unsigned g = 0u; g < 4u; g++) {
                        uint8_t lv = ql[l + (g & 1u) * 32u];
                        int32_t q = (int32_t)(((g >= 2u) ? (lv >> 4) : (lv & 0x0Fu)) | (((qh[l] >> (g * 2u)) & 3u) << 4)) - 32;
                        d[g] += q * (int32_t)(int8_t)aq[l + g * 32u];
                    }
                }
                for (unsigned g = 0u; g < 4u; g++) sum_s += (int32_t)(int8_t)sc[is + g * 2u] * d[g];
            }
        }
        acc[s & 1u] += (float)sum_s * (ampk_f16_to_f32(ampk_load_u16(hb + 16)) * ampk_bits_f32(ampk_load_u32(ab)));
    }
    return acc[0] + acc[1];
}

static void dot_qk_mt_scalar(int is_q6, const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qst, const uint8_t *const *a, size_t m, size_t nb, float *out) {
    for (size_t t = 0u; t < m; t++)
        out[t] = nb ? (is_q6 ? dot_q6_k_strided_scalar(hdr, hs, qs, qst, a[t], nb) : dot_q4_k_strided_scalar(hdr, hs, qs, qst, a[t], nb)) : 0.0f;
}

int ampk_quant_a8_32_scalar(const float *x, size_t k, uint8_t *out) { return quant_a8_scalar(0, x, k, out); }
int ampk_quant_a8_256_scalar(const float *x, size_t k, uint8_t *out) { return quant_a8_scalar(1, x, k, out); }

#define AMPK_SCALAR_Q_WRAP(Q, Q4) \
    float ampk_dot_##Q##_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb) { return dot_q_l0_scalar((Q4), w, a, nb); } \
    void ampk_dot_##Q##_l1_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float o[4]) { dot_q_l12_scalar(0, (Q4), wq, ws, &a, 1u, nb, o); } \
    void ampk_dot_##Q##_l1_mt_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { dot_q_l12_scalar(0, (Q4), wq, ws, a, m, nb, o); } \
    void ampk_dot_##Q##_l2_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { dot_q_l12_scalar(1, (Q4), wq, ws, a, m, nb, o); }
#define AMPK_SCALAR_QK_WRAP(Q, Q6, FN, B, HO, QO, HB, QB) \
    float ampk_dot_##Q##_a8_256_scalar(const uint8_t *w, const uint8_t *a, size_t nb) { return nb ? FN(w + (HO), (B), w + (QO), (B), a, nb) : 0.0f; } \
    float ampk_dot_##Q##_l3_a8_256_scalar(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) { return FN(wh, (HB), wq, (QB), a, nb); } \
    void ampk_dot_##Q##_mt_a8_256_scalar(const uint8_t *h, size_t hs, const uint8_t *q, size_t qs, const uint8_t *const *a, size_t m, size_t nb, float *o) { dot_qk_mt_scalar((Q6), h, hs, q, qs, a, m, nb, o); }
AMPK_SCALAR_Q_WRAP(q8_0, 0)
AMPK_SCALAR_Q_WRAP(q4_0, 1)
AMPK_SCALAR_QK_WRAP(q4_k, 0, dot_q4_k_strided_scalar, AMPK_Q4_K_BYTES, 0u, 16u, AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES)
AMPK_SCALAR_QK_WRAP(q6_k, 1, dot_q6_k_strided_scalar, AMPK_Q6_K_BYTES, 192u, 0u, AMPK_Q6_K_HDR_BYTES, AMPK_Q6_K_Q_BYTES)
#undef AMPK_SCALAR_Q_WRAP
#undef AMPK_SCALAR_QK_WRAP

/* Eight interleaved partial sums, element e into p[e mod 8], combined pairwise (Section 5.5). */
float ampk_dot_f32_scalar(const float *x, const float *y, size_t n) {
    float p[8] = {0.0f};
    for (size_t e = 0u; e < n; e++) p[e & 7u] += x[e] * y[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

const ampk_tier ampk_tier_scalar = AMPK_TIER_INIT(
    "scalar", scalar, scalar, NULL, scalar, ampk_dot_q8_0_l2_a8_32_scalar, NULL,
    ampk_dot_q4_0_l2_a8_32_scalar, scalar, NULL, NULL);

#if (defined(__aarch64__) || defined(__wasm__)) && defined(__clang__)
#pragma clang attribute pop
#endif
