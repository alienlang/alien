/* AMPK I8MM tier: ARMv8.2-A smmla 8x8 prefill kernels over Layout 2 (R=8, C=8) for Q8_0 and XOR-0x88
 * Q4_0 (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3, 7.1, 8.1 and 8.2). Built with
 * -march=armv8.2-a+dotprod+i8mm; dispatch selects it only when the CPU reports BOTH DotProd and I8MM.
 * Decode (m == 1) and non-Layout-2 kernels delegate to ampk_tier_dotprod (sdot) / ampk_tier_neon. */
#include "ampk_kernels.h"

#if defined(__aarch64__)
#if !defined(__ARM_FEATURE_DOTPROD) || !defined(__ARM_FEATURE_MATMUL_INT8)
#error "ampk_tier_i8mm.c needs -march=armv8.2-a+dotprod+i8mm"
#endif

#include <arm_neon.h>

/* Commit one 4-row-pair x np-token-pair block of smmla int32 sums into two-accumulator f32 state. */
__attribute__((noinline))
static void i8mm_commit_block(float acc_f[8][8][2], const int32x4_t acc_i[4][4], size_t b,
                              size_t mt, size_t np, const float dw[8], const float da[8], int div16) {
    size_t par = b & 1u;
    for (size_t p = 0; p < 4u; p++) {
        size_t l0 = 2u * p, l1 = l0 + 1u;
        for (size_t tp = 0; tp < np; tp++) {
            size_t tk0 = 2u * tp, tk1 = tk0 + 1u;
            int32_t s00 = vgetq_lane_s32(acc_i[p][tp], 0);
            int32_t s10 = vgetq_lane_s32(acc_i[p][tp], 2);
            if (div16) { s00 /= 16; s10 /= 16; }
            acc_f[tk0][l0][par] += (float)s00 * (dw[l0] * da[tk0]);
            acc_f[tk0][l1][par] += (float)s10 * (dw[l1] * da[tk0]);
            if (tk1 < mt) {
                int32_t s01 = vgetq_lane_s32(acc_i[p][tp], 1);
                int32_t s11 = vgetq_lane_s32(acc_i[p][tp], 3);
                if (div16) { s01 /= 16; s11 /= 16; }
                acc_f[tk1][l0][par] += (float)s01 * (dw[l0] * da[tk1]);
                acc_f[tk1][l1][par] += (float)s11 * (dw[l1] * da[tk1]);
            }
        }
    }
}

void ampk_dot_q8_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t t = 0; t < m; t++) {
            for (size_t l = 0; l < 8u; l++) out[t * 8u + l] = 0.0f;
        }
        return;
    }
    for (size_t t0 = 0; t0 < m; t0 += 8u) {
        size_t mt = (m - t0 < 8u) ? (m - t0) : 8u;
        if (mt == 1u) {
            ampk_dot_q8_0_l2_a8_32_dotprod(wq, ws, a_ptrs + t0, 1u, nb, out + t0 * 8u);
            continue;
        }
        float acc_f[8][8][2];
        AMPK_MEMSET(acc_f, 0, sizeof acc_f);
        size_t np = (mt + 1u) / 2u;
        for (size_t b = 0; b < nb; b++) {
            const uint8_t *wb = wq + b * 256u;
            const uint8_t *ab[8];
            float dw[8], da[8];
            for (size_t l = 0; l < 8u; l++) dw[l] = ampk_f16_to_f32(ampk_load_u16(ws + (b * 8u + l) * 2u));
            for (size_t tk = 0; tk < mt; tk++) {
                ab[tk] = a_ptrs[t0 + tk] + b * AMPK_A8_32_BYTES;
                da[tk] = ampk_f16_to_f32(ampk_load_u16(ab[tk]));
            }
            int32x4_t acc_i[4][4];
            for (size_t p = 0; p < 4u; p++) {
                for (size_t tp = 0; tp < np; tp++) acc_i[p][tp] = vdupq_n_s32(0);
            }
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t c = 0; c < 4u; c++) {
                int8x16_t wv[4];
                for (size_t p = 0; p < 4u; p++) {
                    wv[p] = vld1q_s8((const int8_t *)(wb + c * 64u + p * 16u));
                }
                for (size_t tp = 0; tp < np; tp++) {
                    size_t tk0 = 2u * tp;
                    size_t tk1 = (tk0 + 1u < mt) ? (tk0 + 1u) : tk0;
                    int8x16_t av = vcombine_s8(vld1_s8((const int8_t *)(ab[tk0] + 4u + c * 8u)),
                                               vld1_s8((const int8_t *)(ab[tk1] + 4u + c * 8u)));
                    for (size_t p = 0; p < 4u; p++) acc_i[p][tp] = vmmlaq_s32(acc_i[p][tp], wv[p], av);
                }
            }
            i8mm_commit_block(acc_f, acc_i, b, mt, np, dw, da, 0);
        }
        for (size_t tk = 0; tk < mt; tk++) {
            for (size_t l = 0; l < 8u; l++) out[(t0 + tk) * 8u + l] = acc_f[tk][l][0] + acc_f[tk][l][1];
        }
    }
}

void ampk_dot_q4_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t t = 0; t < m; t++) {
            for (size_t l = 0; l < 8u; l++) out[t * 8u + l] = 0.0f;
        }
        return;
    }
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (size_t t0 = 0; t0 < m; t0 += 8u) {
        size_t mt = (m - t0 < 8u) ? (m - t0) : 8u;
        if (mt == 1u) {
            ampk_dot_q4_0_l2_a8_32_dotprod(wq, ws, a_ptrs + t0, 1u, nb, out + t0 * 8u);
            continue;
        }
        float acc_f[8][8][2];
        AMPK_MEMSET(acc_f, 0, sizeof acc_f);
        size_t np = (mt + 1u) / 2u;
        for (size_t b = 0; b < nb; b++) {
            const uint8_t *wb = wq + b * 128u;
            const uint8_t *ab[8];
            float dw[8], da[8];
            for (size_t l = 0; l < 8u; l++) dw[l] = ampk_f16_to_f32(ampk_load_u16(ws + (b * 8u + l) * 2u));
            for (size_t tk = 0; tk < mt; tk++) {
                ab[tk] = a_ptrs[t0 + tk] + b * AMPK_A8_32_BYTES;
                da[tk] = ampk_f16_to_f32(ampk_load_u16(ab[tk]));
            }
            int32x4_t acc_i[4][4];
            for (size_t p = 0; p < 4u; p++) {
                for (size_t tp = 0; tp < np; tp++) acc_i[p][tp] = vdupq_n_s32(0);
            }
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t c = 0; c < 2u; c++) {
                int8x16_t wlo[4], whi[4];
                for (size_t p = 0; p < 4u; p++) {
                    uint8x16_t packed = vld1q_u8(wb + c * 64u + p * 16u);
                    wlo[p] = vreinterpretq_s8_u8(vshlq_n_u8(packed, 4));
                    whi[p] = vreinterpretq_s8_u8(vandq_u8(packed, hi_mask));
                }
                for (size_t tp = 0; tp < np; tp++) {
                    size_t tk0 = 2u * tp;
                    size_t tk1 = (tk0 + 1u < mt) ? (tk0 + 1u) : tk0;
                    int8x16_t alo = vcombine_s8(vld1_s8((const int8_t *)(ab[tk0] + 4u + c * 8u)),
                                                vld1_s8((const int8_t *)(ab[tk1] + 4u + c * 8u)));
                    int8x16_t ahi = vcombine_s8(vld1_s8((const int8_t *)(ab[tk0] + 20u + c * 8u)),
                                                vld1_s8((const int8_t *)(ab[tk1] + 20u + c * 8u)));
                    for (size_t p = 0; p < 4u; p++) {
                        acc_i[p][tp] = vmmlaq_s32(vmmlaq_s32(acc_i[p][tp], wlo[p], alo), whi[p], ahi);
                    }
                }
            }
            i8mm_commit_block(acc_f, acc_i, b, mt, np, dw, da, 1);
        }
        for (size_t tk = 0; tk < mt; tk++) {
            for (size_t l = 0; l < 8u; l++) out[(t0 + tk) * 8u + l] = acc_f[tk][l][0] + acc_f[tk][l][1];
        }
    }
}

const ampk_tier ampk_tier_i8mm = {
    "i8mm",
    ampk_quant_a8_32_neon,
    ampk_quant_a8_256_neon,
    ampk_dot_q8_0_a8_32_dotprod,
    ampk_dot_q4_0_a8_32_dotprod,
    ampk_dot_q8_0_l1_a8_32_dotprod,
    ampk_dot_q4_0_l1_a8_32_dotprod,
    ampk_dot_q8_0_l2_a8_32_i8mm,
    ampk_dot_q4_0_l2_a8_32_i8mm,
    ampk_dot_q4_k_a8_256_dotprod,
    ampk_dot_q4_k_l3_a8_256_dotprod,
    ampk_dot_q6_k_a8_256_dotprod,
    ampk_dot_q6_k_l3_a8_256_dotprod,
    ampk_dot_f32_neon,
};
#else
/* Other targets compile this unit to nothing. */
typedef int ampk_tier_i8mm_absent;
#endif
