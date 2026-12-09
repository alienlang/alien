/* The AArch64 Advanced SIMD kernels shared by the NEON and DotProd tiers (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 5.4, 5.5 and 7.1). Each tier unit defines AMPK_NEON_TIER (its name suffix) and, for DotProd,
 * AMPK_NEON_DOTPROD, then includes this header once. Every kernel performs the scalar tier's operation
 * sequence lane by lane, so results are bit-identical:
 * - A8_32: the same finiteness check, done on the bits before any floating-point instruction touches an
 *   input (a signaling NaN must not raise the invalid flag), the exact maximum of absolute values as an
 *   unsigned maximum of the sign-cleared bits (order-preserving for finite values), the same scalar division and
 *   integer binary16 narrowing, a binary32 multiply per lane and fcvtns (round to nearest, ties to even,
 *   independent of FPCR), the same clamp and an exact integer sum.
 * - Q8_0 and Q4_0 with A8_32: the exact int32 block sum (smull and sadalp, or sdot), then the scalar
 *   block arithmetic and the two-accumulator rule.
 * - f32: the eight partials live in two vectors (lanes 0 to 3 and 4 to 7), each updated with a separate
 *   multiply and add, a scalar tail, and the fixed pairwise combine. */
#ifndef AMPK_NEON_IMPL_H
#define AMPK_NEON_IMPL_H

#include <arm_neon.h>

#include "ampk_kernels.h"

#define AMPK_CAT2(a, b) a##b
#define AMPK_CAT(a, b) AMPK_CAT2(a, b)
#define AMPK_TIER_FN(name) AMPK_CAT(name, AMPK_NEON_TIER)

/* Exact int32 sum of 16 products of int8 lanes (the dot of a and b). */
static inline int32x4_t ampk_neon_dot16(int32x4_t acc, int8x16_t a, int8x16_t b) {
#if defined(AMPK_NEON_DOTPROD)
    return vdotq_s32(acc, a, b);
#else
    int16x8_t lo = vmull_s8(vget_low_s8(a), vget_low_s8(b));
    int16x8_t hi = vmull_s8(vget_high_s8(a), vget_high_s8(b));
    return vpadalq_s16(vpadalq_s16(acc, lo), hi);
#endif
}

/* Quantize one block of 32 inputs; the Section 5.4 steps in order. */
static int ampk_neon_quant_block(const float *x, uint8_t *blk) {
    float32x4_t v[8];
    uint32x4_t bad = vdupq_n_u32(0);
    uint32x4_t mag = vdupq_n_u32(0);
    const uint32x4_t expo = vdupq_n_u32(0x7F800000u);
    const uint32x4_t abs_mask = vdupq_n_u32(0x7FFFFFFFu);
    for (int i = 0; i < 8; i++) {
        v[i] = vld1q_f32(x + 4 * i);
        uint32x4_t u = vreinterpretq_u32_f32(v[i]);
        bad = vorrq_u32(bad, vceqq_u32(vandq_u32(u, expo), expo));
        mag = vmaxq_u32(mag, vandq_u32(u, abs_mask));
    }
    if (vmaxvq_u32(bad) != 0) return AMPK_ERR_NONFINITE;
    float amax = ampk_bits_f32(vmaxvq_u32(mag));
    uint16_t h = ampk_f32_to_f16(amax / 127.0f);
    if (h == 0x7C00u) return AMPK_ERR_RANGE;
    if (h == 0) {
        AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES);
        return AMPK_OK;
    }
    float id = 127.0f / amax;
    const int32x4_t lo = vdupq_n_s32(-127), hi = vdupq_n_s32(127);
    int32x4_t sum = vdupq_n_s32(0);
    int8_t q[32];
    for (int i = 0; i < 8; i += 2) {
        int32x4_t q0 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(v[i], id)), lo), hi);
        int32x4_t q1 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(v[i + 1], id)), lo), hi);
        sum = vaddq_s32(sum, vaddq_s32(q0, q1));
        int16x8_t q16 = vcombine_s16(vmovn_s32(q0), vmovn_s32(q1));
        vst1_s8(q + 4 * i, vmovn_s16(q16));
    }
    int32_t s = vaddvq_s32(sum);
    ampk_store_u16(blk, h);
    ampk_store_u16(blk + 2, (uint16_t)(int16_t)s);
    AMPK_MEMCPY(blk + 4, q, 32);
    return AMPK_OK;
}

int AMPK_TIER_FN(ampk_quant_a8_32_)(const float *x, size_t k, uint8_t *out) {
    if (k % 32 != 0) return AMPK_ERR_ARG;
    for (size_t b = 0; b < k / 32; b++) {
        int rc = ampk_neon_quant_block(x + b * 32, out + b * AMPK_A8_32_BYTES);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}

/* The scalar block step: p = f32(isum) * (dw * da), added to acc[b & 1]. */
static inline void ampk_neon_block_step(float acc[2], size_t b, int32_t isum, const uint8_t *wb, const uint8_t *ab) {
    float dw = ampk_f16_to_f32(ampk_load_u16(wb));
    float da = ampk_f16_to_f32(ampk_load_u16(ab));
    float p = (float)isum * (dw * da);
    acc[b & 1] += p;
}

float AMPK_TIER_FN(ampk_dot_q8_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q8_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        int32x4_t s = vdupq_n_s32(0);
        s = ampk_neon_dot16(s, vld1q_s8((const int8_t *)(wb + 2)), vld1q_s8((const int8_t *)(ab + 4)));
        s = ampk_neon_dot16(s, vld1q_s8((const int8_t *)(wb + 18)), vld1q_s8((const int8_t *)(ab + 20)));
        ampk_neon_block_step(acc, b, vaddvq_s32(s), wb, ab);
    }
    return acc[0] + acc[1];
}

float AMPK_TIER_FN(ampk_dot_q4_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    const uint8x16_t low_mask = vdupq_n_u8(0x0F);
    const int8x16_t eight = vdupq_n_s8(8);
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q4_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        uint8x16_t packed = vld1q_u8(wb + 2);
        /* Low nibbles are elements 0 to 15, high nibbles 16 to 31; each weight is n - 8. */
        int8x16_t w_lo = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(packed, low_mask)), eight);
        int8x16_t w_hi = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(packed, 4)), eight);
        int32x4_t s = vdupq_n_s32(0);
        s = ampk_neon_dot16(s, w_lo, vld1q_s8((const int8_t *)(ab + 4)));
        s = ampk_neon_dot16(s, w_hi, vld1q_s8((const int8_t *)(ab + 20)));
        ampk_neon_block_step(acc, b, vaddvq_s32(s), wb, ab);
    }
    return acc[0] + acc[1];
}

void AMPK_TIER_FN(ampk_dot_q8_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
    float acc[4][2] = {{0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        int8x16_t a0 = vld1q_s8((const int8_t *)(ab + 4));
        int8x16_t a1 = vld1q_s8((const int8_t *)(ab + 20));
        float da = ampk_f16_to_f32(ampk_load_u16(ab));
        for (size_t l = 0; l < 4u; l++) {
            const uint8_t *ql = wq + (b * 4u + l) * 32u;
            int32x4_t s = vdupq_n_s32(0);
            s = ampk_neon_dot16(s, vld1q_s8((const int8_t *)ql), a0);
            s = ampk_neon_dot16(s, vld1q_s8((const int8_t *)(ql + 16)), a1);
            float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * 4u + l) * 2u));
            acc[l][b & 1u] += (float)vaddvq_s32(s) * (dw * da);
        }
    }
    for (size_t l = 0; l < 4u; l++) out[l] = acc[l][0] + acc[l][1];
}

void AMPK_TIER_FN(ampk_dot_q4_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
    float acc[4][2] = {{0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}, {0.0f, 0.0f}};
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        int8x16_t a0 = vld1q_s8((const int8_t *)(ab + 4));
        int8x16_t a1 = vld1q_s8((const int8_t *)(ab + 20));
        float da = ampk_f16_to_f32(ampk_load_u16(ab));
        for (size_t l = 0; l < 4u; l++) {
            const uint8_t *ql = wq + (b * 4u + l) * 16u;
            uint8x16_t packed = vld1q_u8(ql);
            int8x16_t w_lo = vreinterpretq_s8_u8(vshlq_n_u8(packed, 4));
            int8x16_t w_hi = vreinterpretq_s8_u8(vandq_u8(packed, hi_mask));
            int32x4_t s = vdupq_n_s32(0);
            s = ampk_neon_dot16(s, w_lo, a0);
            s = ampk_neon_dot16(s, w_hi, a1);
            int32_t isum = vaddvq_s32(s) / 16;
            float dw = ampk_f16_to_f32(ampk_load_u16(ws + (b * 4u + l) * 2u));
            acc[l][b & 1u] += (float)isum * (dw * da);
        }
    }
    for (size_t l = 0; l < 4u; l++) out[l] = acc[l][0] + acc[l][1];
}

float AMPK_TIER_FN(ampk_dot_f32_)(const float *x, const float *y, size_t n) {
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = vdupq_n_f32(0.0f);
    size_t e = 0;
    for (; e + 8 <= n; e += 8) {
        p03 = vaddq_f32(p03, vmulq_f32(vld1q_f32(x + e), vld1q_f32(y + e)));
        p47 = vaddq_f32(p47, vmulq_f32(vld1q_f32(x + e + 4), vld1q_f32(y + e + 4)));
    }
    float p[8];
    vst1q_f32(p, p03);
    vst1q_f32(p + 4, p47);
    for (size_t j = 0; e < n; e++, j++) {
        float prod = x[e] * y[e];
        p[j] += prod;
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

#endif /* AMPK_NEON_IMPL_H */
