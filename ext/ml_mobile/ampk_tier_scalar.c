/* AMPK scalar tier: portable C11 reference kernels every other tier must match bit-for-bit
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3, 5.3, 5.4 and 5.5). Compiled minsize on AArch64/Wasm32. */
#include "ampk_kernels.h"

#if (defined(__aarch64__) || defined(__wasm__)) && defined(__clang__)
#pragma clang attribute push(__attribute__((minsize)), apply_to = function)
#endif

#if defined(__aarch64__) || defined(__wasm__)
#define AMPK_SCALAR_L1_TILE 1u
#else
#define AMPK_SCALAR_L1_TILE 4u
#endif

static int scan_amax_scalar(const float *x, size_t n, uint32_t *out_amax_bits) {
    uint32_t amax_bits = 0u;
    for (size_t j = 0u; j < n; j++) {
        uint32_t u = ampk_f32_bits(x[j]);
        if ((u & 0x7F800000u) == 0x7F800000u) return 0;
        if ((u & 0x7FFFFFFFu) > amax_bits) amax_bits = u & 0x7FFFFFFFu;
    }
    *out_amax_bits = amax_bits;
    return 1;
}

static int16_t quant_group32(const float *x, float id, uint8_t *dst) {
    int32_t s = 0;
    for (int j = 0; j < 32; j++) {
        int32_t q = (int32_t)ampk_rne_small(x[j] * id);
        if (q > 127) q = 127; else if (q < -127) q = -127;
        dst[j] = (uint8_t)(int8_t)q;
        s += q;
    }
    return (int16_t)s;
}

static int quant_a8_scalar(int is_256, const float *x, size_t k, uint8_t *out) {
    size_t blk_elems = is_256 ? 256u : 32u, blk_bytes = is_256 ? AMPK_A8_256_BYTES : AMPK_A8_32_BYTES;
    if (k % blk_elems != 0u) return AMPK_ERR_ARG;
    for (size_t b = 0u; b < k / blk_elems; b++) {
        const float *xb = x + b * blk_elems;
        uint8_t *blk = out + b * blk_bytes;
        uint32_t amax_bits = 0u;
        if (!scan_amax_scalar(xb, blk_elems, &amax_bits)) return AMPK_ERR_NONFINITE;
        float amax = ampk_bits_f32(amax_bits);
        if (is_256) {
            if (amax_bits > AMPK_A8_256_MAX_BITS) return AMPK_ERR_RANGE;
            if (amax_bits < AMPK_A8_256_MIN_BITS) { AMPK_MEMSET(blk, 0, AMPK_A8_256_BYTES); continue; }
            float id = 127.0f / amax;
            ampk_store_u32(blk, ampk_f32_bits(amax / 127.0f));
            for (int g = 0; g < 8; g++)
                ampk_store_u16(blk + 4 + g * 2, (uint16_t)quant_group32(xb + g * 32, id, blk + 20 + g * 32));
        } else {
            uint16_t h = ampk_f32_to_f16(amax / 127.0f);
            if (h == 0x7C00u) return AMPK_ERR_RANGE;
            if (h == 0u) { AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES); continue; }
            ampk_store_u16(blk, h);
            ampk_store_u16(blk + 2, (uint16_t)quant_group32(xb, 127.0f / amax, blk + 4));
        }
    }
    return AMPK_OK;
}

static inline int32_t dot_s8_n(const uint8_t *w, const uint8_t *a, size_t n) {
    int32_t isum = 0;
    for (size_t j = 0u; j < n; j++) isum += (int32_t)(int8_t)w[j] * (int32_t)(int8_t)a[j];
    return isum;
}

static inline int32_t dot_q4_x88_n(const uint8_t *w, const uint8_t *a0, const uint8_t *a1, size_t n) {
    int32_t sum16 = 0;
    for (size_t j = 0u; j < n; j++) {
        sum16 += (int32_t)(int8_t)(uint8_t)(w[j] << 4) * (int32_t)(int8_t)a0[j] +
                 (int32_t)(int8_t)(uint8_t)(w[j] & 0xF0u) * (int32_t)(int8_t)a1[j];
    }
    return sum16;
}

static float dot_q_l0_scalar(int is_q4, const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    size_t wstride = is_q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES;
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * wstride, *ab = a + b * AMPK_A8_32_BYTES;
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

static void dot_q_l1_mt_scalar(int is_q4, const uint8_t *wq, const uint8_t *ws,
                               const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { for (size_t i = 0u; i < m * 4u; i++) out[i] = 0.0f; return; }
    size_t qstride = is_q4 ? 16u : 32u;
    for (size_t t0 = 0u; t0 < m; t0 += AMPK_SCALAR_L1_TILE) {
        size_t mt = (m - t0 < AMPK_SCALAR_L1_TILE) ? (m - t0) : AMPK_SCALAR_L1_TILE;
        float acc[AMPK_SCALAR_L1_TILE][4][2];
        for (size_t tk = 0u; tk < mt; tk++)
            for (size_t l = 0u; l < 4u; l++) { acc[tk][l][0] = 0.0f; acc[tk][l][1] = 0.0f; }
        for (size_t b = 0u; b < nb; b++) {
            size_t aoff = b * AMPK_A8_32_BYTES;
            float da[AMPK_SCALAR_L1_TILE];
            for (size_t tk = 0u; tk < mt; tk++) da[tk] = ampk_f16_to_f32(ampk_load_u16(a_ptrs[t0 + tk] + aoff));
            for (size_t l = 0u; l < 4u; l++) {
                const uint8_t *ql = wq + (b * 4u + l) * qstride;
                float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * 4u + l) * 2u));
#if AMPK_SCALAR_L1_TILE > 1u
                uint8_t wlo[16], whi[16];
                if (is_q4) for (int j = 0; j < 16; j++) { wlo[j] = (uint8_t)(ql[j] << 4); whi[j] = (uint8_t)(ql[j] & 0xF0u); }
#endif
                for (size_t tk = 0u; tk < mt; tk++) {
                    const uint8_t *ab = a_ptrs[t0 + tk] + aoff + 4u;
                    int32_t isum = is_q4 ?
#if AMPK_SCALAR_L1_TILE > 1u
                        ((dot_s8_n(wlo, ab, 16u) + dot_s8_n(whi, ab + 16u, 16u)) / 16)
#else
                        (dot_q4_x88_n(ql, ab, ab + 16u, 16u) / 16)
#endif
                        : dot_s8_n(ql, ab, 32u);
                    acc[tk][l][b & 1u] += (float)isum * (dw * da[tk]);
                }
            }
        }
        for (size_t tk = 0u; tk < mt; tk++)
            for (size_t l = 0u; l < 4u; l++) out[(t0 + tk) * 4u + l] = acc[tk][l][0] + acc[tk][l][1];
    }
}

static void dot_q_l2_scalar(int is_q4, const uint8_t *wq, const uint8_t *ws,
                            const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    size_t bstride = is_q4 ? 128u : 256u, nchunks = is_q4 ? 2u : 4u;
    for (size_t t = 0u; t < m; t++) {
        float acc[8][2] = {{0.0f}};
        const uint8_t *a = nb ? a_ptrs[t] : NULL;
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *ab = a + b * AMPK_A8_32_BYTES, *wb = wq + b * bstride;
            float da = ampk_f16_to_f32(ampk_load_u16(ab));
            for (size_t l = 0u; l < 8u; l++) {
                int32_t sum = 0;
                for (size_t c = 0u; c < nchunks; c++) {
                    const uint8_t *qc = wb + (c * 8u + l) * 8u;
                    sum += is_q4 ? dot_q4_x88_n(qc, ab + 4u + c * 8u, ab + 20u + c * 8u, 8u)
                                 : dot_s8_n(qc, ab + 4u + c * 8u, 8u);
                }
                float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * 8u + l) * 2u));
                acc[l][b & 1u] += (float)(is_q4 ? (sum / 16) : sum) * (dw * da);
            }
        }
        for (size_t l = 0u; l < 8u; l++) out[t * 8u + l] = acc[l][0] + acc[l][1];
    }
}

static float dot_q4_k_strided_scalar(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
                                     size_t q_stride, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *hb = hdr + s * h_stride, *qb = qs + s * q_stride, *ab = a + s * AMPK_A8_256_BYTES;
        int32_t sum_s = 0, sum_m = 0;
        for (unsigned p = 0u; p < 4u; p++) {
            const uint8_t *qp = qb + p * 32u, *ap0 = ab + 20u + p * 64u;
            for (unsigned h = 0u; h < 2u; h++) {
                int32_t sc, mn, is = 0;
                ampk_q4_k_decode_sc_m(hb + 4, 2u * p + h, &sc, &mn);
                for (int j = 0; j < 32; j++)
                    is += (int32_t)(h ? (qp[j] >> 4) : (qp[j] & 15u)) * (int32_t)(int8_t)ap0[h * 32u + (unsigned)j];
                sum_s += sc * is;
                sum_m += mn * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + h) * 2u);
            }
        }
        float dw = ampk_f16_to_f32(ampk_load_u16(hb)), dmin = ampk_f16_to_f32(ampk_load_u16(hb + 2));
        float da = ampk_bits_f32(ampk_load_u32(ab));
        acc[s & 1u] += ((float)sum_s * (dw * da) - (float)sum_m * (dmin * da));
    }
    return acc[0] + acc[1];
}

static float dot_q6_k_strided_scalar(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
                                     size_t q_stride, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *hb = hdr + s * h_stride, *qb = qs + s * q_stride, *ab = a + s * AMPK_A8_256_BYTES;
        int32_t sum_s = 0;
        for (unsigned half = 0u; half < 2u; half++) {
            const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u;
            const uint8_t *sc = hb + half * 8u, *aq = ab + 20u + half * 128u;
            for (unsigned is = 0u; is < 2u; is++) {
                int32_t d[4] = {0, 0, 0, 0};
                for (unsigned j = 0u; j < 16u; j++) {
                    unsigned l = is * 16u + j;
                    for (unsigned g = 0u; g < 4u; g++) {
                        uint8_t lv = ql[l + (g & 1u) * 32u];
                        int32_t q = (int32_t)(((g >= 2u) ? (lv >> 4) : (lv & 0x0Fu)) |
                                              (((qh[l] >> (g * 2u)) & 3u) << 4)) - 32;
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

static void dot_qk_mt_scalar(int is_q6, const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
                             size_t q_stride, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    for (size_t t = 0u; t < m; t++)
        out[t] = nb ? (is_q6 ? dot_q6_k_strided_scalar(hdr, h_stride, qs, q_stride, a_ptrs[t], nb)
                             : dot_q4_k_strided_scalar(hdr, h_stride, qs, q_stride, a_ptrs[t], nb)) : 0.0f;
}

int ampk_quant_a8_32_scalar(const float *x, size_t k, uint8_t *out) { return quant_a8_scalar(0, x, k, out); }
int ampk_quant_a8_256_scalar(const float *x, size_t k, uint8_t *out) { return quant_a8_scalar(1, x, k, out); }

#define AMPK_SCALAR_Q_WRAPPERS(Q, IS_Q4)                                                                          \
    float ampk_dot_##Q##_a8_32_scalar(const uint8_t *w, const uint8_t *a, size_t nb)                              \
        { return dot_q_l0_scalar((IS_Q4), w, a, nb); }                                                            \
    void ampk_dot_##Q##_l1_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb,        \
                                        float out[4]) { dot_q_l1_mt_scalar((IS_Q4), wq, ws, &a, 1u, nb, out); }   \
    void ampk_dot_##Q##_l1_mt_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,    \
                                           size_t m, size_t nb, float *out)                                       \
        { dot_q_l1_mt_scalar((IS_Q4), wq, ws, a_ptrs, m, nb, out); }                                              \
    void ampk_dot_##Q##_l2_a8_32_scalar(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,       \
                                        size_t m, size_t nb, float *out)                                          \
        { dot_q_l2_scalar((IS_Q4), wq, ws, a_ptrs, m, nb, out); }

#define AMPK_SCALAR_QK_WRAPPERS(Q, IS_Q6, FN, BYTES, HOFF, QOFF, HBYTES, QBYTES)                                  \
    float ampk_dot_##Q##_a8_256_scalar(const uint8_t *w, const uint8_t *a, size_t nb)                             \
        { return nb ? FN(w + (HOFF), (BYTES), w + (QOFF), (BYTES), a, nb) : 0.0f; }                               \
    float ampk_dot_##Q##_l3_a8_256_scalar(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb)      \
        { return FN(wh, (HBYTES), wq, (QBYTES), a, nb); }                                                         \
    void ampk_dot_##Q##_mt_a8_256_scalar(const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qs_,            \
                                         const uint8_t *const *a, size_t m, size_t nb, float *out)                \
        { dot_qk_mt_scalar((IS_Q6), hdr, hs, qs, qs_, a, m, nb, out); }

AMPK_SCALAR_Q_WRAPPERS(q8_0, 0)
AMPK_SCALAR_Q_WRAPPERS(q4_0, 1)
AMPK_SCALAR_QK_WRAPPERS(q4_k, 0, dot_q4_k_strided_scalar, AMPK_Q4_K_BYTES, 0u, 16u, AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES)
AMPK_SCALAR_QK_WRAPPERS(q6_k, 1, dot_q6_k_strided_scalar, AMPK_Q6_K_BYTES, 192u, 0u, AMPK_Q6_K_HDR_BYTES, AMPK_Q6_K_Q_BYTES)
#undef AMPK_SCALAR_Q_WRAPPERS
#undef AMPK_SCALAR_QK_WRAPPERS

/* Eight interleaved partial sums, element e into p[e mod 8], combined pairwise (Section 5.5). */
float ampk_dot_f32_scalar(const float *x, const float *y, size_t n) {
    float p[8] = {0.0f};
    for (size_t e = 0u; e < n; e++) p[e & 7u] += x[e] * y[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

const ampk_tier ampk_tier_scalar = {
    "scalar",
    ampk_quant_a8_32_scalar, ampk_quant_a8_256_scalar,
    ampk_dot_q8_0_a8_32_scalar, NULL, ampk_dot_q4_0_a8_32_scalar,
    ampk_dot_q8_0_l1_a8_32_scalar, ampk_dot_q8_0_l1_mt_a8_32_scalar,
    ampk_dot_q4_0_l1_a8_32_scalar, ampk_dot_q4_0_l1_mt_a8_32_scalar,
    ampk_dot_q8_0_l2_a8_32_scalar, NULL, ampk_dot_q4_0_l2_a8_32_scalar,
    ampk_dot_q4_k_a8_256_scalar, ampk_dot_q4_k_l3_a8_256_scalar, ampk_dot_q4_k_mt_a8_256_scalar,
    ampk_dot_q6_k_a8_256_scalar, ampk_dot_q6_k_l3_a8_256_scalar, ampk_dot_q6_k_mt_a8_256_scalar,
    NULL, NULL,
    ampk_dot_f32_scalar,
};

#if (defined(__aarch64__) || defined(__wasm__)) && defined(__clang__)
#pragma clang attribute pop
#endif
