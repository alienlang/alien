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

/* Baseline ARMv8.0-A fcvtl widening of 4 little-endian f16 values to f32x4 (FPCR.AHP/FZ16/DN == 0). */
static inline float32x4_t i8mm_f16x4_to_f32x4(const uint8_t *p) {
    uint16_t tmp[4];
    AMPK_MEMCPY(tmp, p, 8);
    return vcvt_f32_f16(vreinterpret_f16_u16(vld1_u16(tmp)));
}

/* Baseline ARMv8.0-A scalar f16-to-f32 widening via fcvtl/fcvt (no FEAT_FP16 arithmetic). */
static inline float i8mm_f16_to_f32(uint16_t h) {
    return vgetq_lane_f32(vcvt_f32_f16(vreinterpret_f16_u16(vdup_n_u16(h))), 0);
}

/* Commit 4 rows of one token's smmla int32 sums into f32x4 accumulator (zero FMA, exact >> 4 for Q4_0). */
static inline void i8mm_commit_vec4(float32x4_t *acc, int32x4_t sums, float32x4_t dw, float da, int shift4) {
    if (shift4) sums = vshrq_n_s32(sums, 4);
    float32x4_t term = vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(dw, da));
    *acc = vaddq_f32(*acc, term);
}

/* Inline de-interleave (vuzp1/vuzp2) & commit of 4 row-pairs x 4 token-pairs into parity accumulators. */
static inline void i8mm_commit_block(float32x4_t acc_lo[8], float32x4_t acc_hi[8],
                                     int32x4_t a00, int32x4_t a10, int32x4_t a20, int32x4_t a30,
                                     int32x4_t a01, int32x4_t a11, int32x4_t a21, int32x4_t a31,
                                     int32x4_t a02, int32x4_t a12, int32x4_t a22, int32x4_t a32,
                                     int32x4_t a03, int32x4_t a13, int32x4_t a23, int32x4_t a33,
                                     size_t mt, float32x4_t dw_lo, float32x4_t dw_hi, const float da[8], int shift4) {
    i8mm_commit_vec4(&acc_lo[0], vuzp1q_s32(a00, a10), dw_lo, da[0], shift4);
    i8mm_commit_vec4(&acc_hi[0], vuzp1q_s32(a20, a30), dw_hi, da[0], shift4);
    i8mm_commit_vec4(&acc_lo[1], vuzp2q_s32(a00, a10), dw_lo, da[1], shift4);
    i8mm_commit_vec4(&acc_hi[1], vuzp2q_s32(a20, a30), dw_hi, da[1], shift4);
    if (__builtin_expect(mt == 8u, 1)) {
        i8mm_commit_vec4(&acc_lo[2], vuzp1q_s32(a01, a11), dw_lo, da[2], shift4);
        i8mm_commit_vec4(&acc_hi[2], vuzp1q_s32(a21, a31), dw_hi, da[2], shift4);
        i8mm_commit_vec4(&acc_lo[3], vuzp2q_s32(a01, a11), dw_lo, da[3], shift4);
        i8mm_commit_vec4(&acc_hi[3], vuzp2q_s32(a21, a31), dw_hi, da[3], shift4);
        i8mm_commit_vec4(&acc_lo[4], vuzp1q_s32(a02, a12), dw_lo, da[4], shift4);
        i8mm_commit_vec4(&acc_hi[4], vuzp1q_s32(a22, a32), dw_hi, da[4], shift4);
        i8mm_commit_vec4(&acc_lo[5], vuzp2q_s32(a02, a12), dw_lo, da[5], shift4);
        i8mm_commit_vec4(&acc_hi[5], vuzp2q_s32(a22, a32), dw_hi, da[5], shift4);
        i8mm_commit_vec4(&acc_lo[6], vuzp1q_s32(a03, a13), dw_lo, da[6], shift4);
        i8mm_commit_vec4(&acc_hi[6], vuzp1q_s32(a23, a33), dw_hi, da[6], shift4);
        i8mm_commit_vec4(&acc_lo[7], vuzp2q_s32(a03, a13), dw_lo, da[7], shift4);
        i8mm_commit_vec4(&acc_hi[7], vuzp2q_s32(a23, a33), dw_hi, da[7], shift4);
        return;
    }
    if (mt > 2u) {
        i8mm_commit_vec4(&acc_lo[2], vuzp1q_s32(a01, a11), dw_lo, da[2], shift4);
        i8mm_commit_vec4(&acc_hi[2], vuzp1q_s32(a21, a31), dw_hi, da[2], shift4);
    }
    if (mt > 3u) {
        i8mm_commit_vec4(&acc_lo[3], vuzp2q_s32(a01, a11), dw_lo, da[3], shift4);
        i8mm_commit_vec4(&acc_hi[3], vuzp2q_s32(a21, a31), dw_hi, da[3], shift4);
    }
    if (mt > 4u) {
        i8mm_commit_vec4(&acc_lo[4], vuzp1q_s32(a02, a12), dw_lo, da[4], shift4);
        i8mm_commit_vec4(&acc_hi[4], vuzp1q_s32(a22, a32), dw_hi, da[4], shift4);
    }
    if (mt > 5u) {
        i8mm_commit_vec4(&acc_lo[5], vuzp2q_s32(a02, a12), dw_lo, da[5], shift4);
        i8mm_commit_vec4(&acc_hi[5], vuzp2q_s32(a22, a32), dw_hi, da[5], shift4);
    }
    if (mt > 6u) {
        i8mm_commit_vec4(&acc_lo[6], vuzp1q_s32(a03, a13), dw_lo, da[6], shift4);
        i8mm_commit_vec4(&acc_hi[6], vuzp1q_s32(a23, a33), dw_hi, da[6], shift4);
    }
}

/* Load a pair of 8-byte activation slices into one int8x16 vector for smmla. */
static inline int8x16_t i8mm_load_act_pair(const uint8_t *a0, const uint8_t *a1, size_t off) {
    return vcombine_s8(vld1_s8((const int8_t *)(a0 + off)), vld1_s8((const int8_t *)(a1 + off)));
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
        float32x4_t acc_lo[2][8], acc_hi[2][8];
        for (size_t tk = 0; tk < 8u; tk++) {
            acc_lo[0][tk] = vdupq_n_f32(0.0f);
            acc_lo[1][tk] = vdupq_n_f32(0.0f);
            acc_hi[0][tk] = vdupq_n_f32(0.0f);
            acc_hi[1][tk] = vdupq_n_f32(0.0f);
        }
        for (size_t b = 0; b < nb; b++) {
            const uint8_t *wb = wq + b * 256u;
            const uint8_t *ab[8];
            float da[8];
            for (size_t tk = 0; tk < mt; tk++) {
                ab[tk] = a_ptrs[t0 + tk] + b * AMPK_A8_32_BYTES;
                da[tk] = i8mm_f16_to_f32(ampk_load_u16(ab[tk]));
            }
            for (size_t tk = mt; tk < 8u; tk++) {
                ab[tk] = ab[0];
                da[tk] = 0.0f;
            }
            int32x4_t z = vdupq_n_s32(0);
            int32x4_t a00 = z, a10 = z, a20 = z, a30 = z;
            int32x4_t a01 = z, a11 = z, a21 = z, a31 = z;
            int32x4_t a02 = z, a12 = z, a22 = z, a32 = z;
            int32x4_t a03 = z, a13 = z, a23 = z, a33 = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t c = 0; c < 4u; c++) {
                size_t aoff = 4u + c * 8u;
                int8x16_t w0 = vld1q_s8((const int8_t *)(wb + c * 64u + 0u));
                int8x16_t w1 = vld1q_s8((const int8_t *)(wb + c * 64u + 16u));
                int8x16_t w2 = vld1q_s8((const int8_t *)(wb + c * 64u + 32u));
                int8x16_t w3 = vld1q_s8((const int8_t *)(wb + c * 64u + 48u));
                int8x16_t av0 = i8mm_load_act_pair(ab[0], ab[1], aoff);
                a00 = vmmlaq_s32(a00, w0, av0); a10 = vmmlaq_s32(a10, w1, av0);
                a20 = vmmlaq_s32(a20, w2, av0); a30 = vmmlaq_s32(a30, w3, av0);
                int8x16_t av1 = i8mm_load_act_pair(ab[2], ab[3], aoff);
                a01 = vmmlaq_s32(a01, w0, av1); a11 = vmmlaq_s32(a11, w1, av1);
                a21 = vmmlaq_s32(a21, w2, av1); a31 = vmmlaq_s32(a31, w3, av1);
                int8x16_t av2 = i8mm_load_act_pair(ab[4], ab[5], aoff);
                a02 = vmmlaq_s32(a02, w0, av2); a12 = vmmlaq_s32(a12, w1, av2);
                a22 = vmmlaq_s32(a22, w2, av2); a32 = vmmlaq_s32(a32, w3, av2);
                int8x16_t av3 = i8mm_load_act_pair(ab[6], ab[7], aoff);
                a03 = vmmlaq_s32(a03, w0, av3); a13 = vmmlaq_s32(a13, w1, av3);
                a23 = vmmlaq_s32(a23, w2, av3); a33 = vmmlaq_s32(a33, w3, av3);
            }
            float32x4_t dw_lo = i8mm_f16x4_to_f32x4(ws + b * 16u);
            float32x4_t dw_hi = i8mm_f16x4_to_f32x4(ws + b * 16u + 8u);
            size_t par = b & 1u;
            i8mm_commit_block(acc_lo[par], acc_hi[par],
                              a00, a10, a20, a30, a01, a11, a21, a31,
                              a02, a12, a22, a32, a03, a13, a23, a33,
                              mt, dw_lo, dw_hi, da, 0);
        }
        for (size_t tk = 0; tk < mt; tk++) {
            float *dst = out + (t0 + tk) * 8u;
            vst1q_f32(dst, vaddq_f32(acc_lo[0][tk], acc_lo[1][tk]));
            vst1q_f32(dst + 4u, vaddq_f32(acc_hi[0][tk], acc_hi[1][tk]));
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
        float32x4_t acc_lo[2][8], acc_hi[2][8];
        for (size_t tk = 0; tk < 8u; tk++) {
            acc_lo[0][tk] = vdupq_n_f32(0.0f);
            acc_lo[1][tk] = vdupq_n_f32(0.0f);
            acc_hi[0][tk] = vdupq_n_f32(0.0f);
            acc_hi[1][tk] = vdupq_n_f32(0.0f);
        }
        for (size_t b = 0; b < nb; b++) {
            const uint8_t *wb = wq + b * 128u;
            const uint8_t *ab[8];
            float da[8];
            for (size_t tk = 0; tk < mt; tk++) {
                ab[tk] = a_ptrs[t0 + tk] + b * AMPK_A8_32_BYTES;
                da[tk] = i8mm_f16_to_f32(ampk_load_u16(ab[tk]));
            }
            for (size_t tk = mt; tk < 8u; tk++) {
                ab[tk] = ab[0];
                da[tk] = 0.0f;
            }
            int32x4_t z = vdupq_n_s32(0);
            int32x4_t a00 = z, a10 = z, a20 = z, a30 = z;
            int32x4_t a01 = z, a11 = z, a21 = z, a31 = z;
            int32x4_t a02 = z, a12 = z, a22 = z, a32 = z;
            int32x4_t a03 = z, a13 = z, a23 = z, a33 = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t c = 0; c < 2u; c++) {
                uint8x16_t p0 = vld1q_u8(wb + c * 64u + 0u), p1 = vld1q_u8(wb + c * 64u + 16u);
                uint8x16_t p2 = vld1q_u8(wb + c * 64u + 32u), p3 = vld1q_u8(wb + c * 64u + 48u);
                int8x16_t wlo0 = vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)), whi0 = vreinterpretq_s8_u8(vandq_u8(p0, hi_mask));
                int8x16_t wlo1 = vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)), whi1 = vreinterpretq_s8_u8(vandq_u8(p1, hi_mask));
                int8x16_t wlo2 = vreinterpretq_s8_u8(vshlq_n_u8(p2, 4)), whi2 = vreinterpretq_s8_u8(vandq_u8(p2, hi_mask));
                int8x16_t wlo3 = vreinterpretq_s8_u8(vshlq_n_u8(p3, 4)), whi3 = vreinterpretq_s8_u8(vandq_u8(p3, hi_mask));
                size_t lo_off = 4u + c * 8u, hi_off = 20u + c * 8u;
                int8x16_t alo0 = i8mm_load_act_pair(ab[0], ab[1], lo_off);
                int8x16_t ahi0 = i8mm_load_act_pair(ab[0], ab[1], hi_off);
                a00 = vmmlaq_s32(vmmlaq_s32(a00, wlo0, alo0), whi0, ahi0);
                a10 = vmmlaq_s32(vmmlaq_s32(a10, wlo1, alo0), whi1, ahi0);
                a20 = vmmlaq_s32(vmmlaq_s32(a20, wlo2, alo0), whi2, ahi0);
                a30 = vmmlaq_s32(vmmlaq_s32(a30, wlo3, alo0), whi3, ahi0);
                int8x16_t alo1 = i8mm_load_act_pair(ab[2], ab[3], lo_off);
                int8x16_t ahi1 = i8mm_load_act_pair(ab[2], ab[3], hi_off);
                a01 = vmmlaq_s32(vmmlaq_s32(a01, wlo0, alo1), whi0, ahi1);
                a11 = vmmlaq_s32(vmmlaq_s32(a11, wlo1, alo1), whi1, ahi1);
                a21 = vmmlaq_s32(vmmlaq_s32(a21, wlo2, alo1), whi2, ahi1);
                a31 = vmmlaq_s32(vmmlaq_s32(a31, wlo3, alo1), whi3, ahi1);
                int8x16_t alo2 = i8mm_load_act_pair(ab[4], ab[5], lo_off);
                int8x16_t ahi2 = i8mm_load_act_pair(ab[4], ab[5], hi_off);
                a02 = vmmlaq_s32(vmmlaq_s32(a02, wlo0, alo2), whi0, ahi2);
                a12 = vmmlaq_s32(vmmlaq_s32(a12, wlo1, alo2), whi1, ahi2);
                a22 = vmmlaq_s32(vmmlaq_s32(a22, wlo2, alo2), whi2, ahi2);
                a32 = vmmlaq_s32(vmmlaq_s32(a32, wlo3, alo2), whi3, ahi2);
                int8x16_t alo3 = i8mm_load_act_pair(ab[6], ab[7], lo_off);
                int8x16_t ahi3 = i8mm_load_act_pair(ab[6], ab[7], hi_off);
                a03 = vmmlaq_s32(vmmlaq_s32(a03, wlo0, alo3), whi0, ahi3);
                a13 = vmmlaq_s32(vmmlaq_s32(a13, wlo1, alo3), whi1, ahi3);
                a23 = vmmlaq_s32(vmmlaq_s32(a23, wlo2, alo3), whi2, ahi3);
                a33 = vmmlaq_s32(vmmlaq_s32(a33, wlo3, alo3), whi3, ahi3);
            }
            float32x4_t dw_lo = i8mm_f16x4_to_f32x4(ws + b * 16u);
            float32x4_t dw_hi = i8mm_f16x4_to_f32x4(ws + b * 16u + 8u);
            size_t par = b & 1u;
            i8mm_commit_block(acc_lo[par], acc_hi[par],
                              a00, a10, a20, a30, a01, a11, a21, a31,
                              a02, a12, a22, a32, a03, a13, a23, a33,
                              mt, dw_lo, dw_hi, da, 1);
        }
        for (size_t tk = 0; tk < mt; tk++) {
            float *dst = out + (t0 + tk) * 8u;
            vst1q_f32(dst, vaddq_f32(acc_lo[0][tk], acc_lo[1][tk]));
            vst1q_f32(dst + 4u, vaddq_f32(acc_hi[0][tk], acc_hi[1][tk]));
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
