/* AMPK I8MM tier: ARMv8.2-A smmla 8x4 prefill & single-pass 8x1 decode kernels over Layout 2 (R=8, C=8)
 * for Q8_0 and XOR-0x88 Q4_0 (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3, 7.1, 8.1 and 8.2). Built with
 * -march=armv8.2-a+dotprod+i8mm; dispatch selects it only when the CPU reports BOTH DotProd and I8MM.
 * Non-Layout-2 kernels delegate to ampk_tier_dotprod (sdot) / ampk_tier_neon. */
#include "ampk_kernels.h"

#if defined(__aarch64__)
#if !defined(__ARM_FEATURE_DOTPROD) || !defined(__ARM_FEATURE_MATMUL_INT8)
#error "ampk_tier_i8mm.c needs -march=armv8.2-a+dotprod+i8mm"
#endif

#include <arm_neon.h>

#include "ampk_neon_f16.h"

/* Commit 4 rows of one token's smmla int32 sums into even/odd f32x4 accumulator (zero FMA, exact >> 4 for Q4_0). */
static inline __attribute__((always_inline))
float32x4_t i8mm_term_vec4(int32x4_t sums, float32x4_t dw, float da, int shift4) {
    if (shift4) sums = vshrq_n_s32(sums, 4);
    return vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(dw, da));
}

/* Fold 8 smmla int32 accumulators into even or odd parity float32x4 accumulators (single body, zero dup). */
static inline __attribute__((always_inline))
void i8mm_commit_parity(float32x4_t *e_lo0, float32x4_t *e_lo1, float32x4_t *e_lo2, float32x4_t *e_lo3,
                        float32x4_t *e_hi0, float32x4_t *e_hi1, float32x4_t *e_hi2, float32x4_t *e_hi3,
                        float32x4_t *o_lo0, float32x4_t *o_lo1, float32x4_t *o_lo2, float32x4_t *o_lo3,
                        float32x4_t *o_hi0, float32x4_t *o_hi1, float32x4_t *o_hi2, float32x4_t *o_hi3,
                        int32x4_t a00, int32x4_t a10, int32x4_t a20, int32x4_t a30,
                        int32x4_t a01, int32x4_t a11, int32x4_t a21, int32x4_t a31,
                        const uint8_t *ws_b, const uint8_t *ab0, const uint8_t *ab1,
                        const uint8_t *ab2, const uint8_t *ab3, size_t mt, int shift4, size_t parity) {
    float32x4_t dw_lo = ampk_neon_f16x4_to_f32x4(ws_b);
    float32x4_t dw_hi = ampk_neon_f16x4_to_f32x4(ws_b + 8u);
    float32x4_t zf = vdupq_n_f32(0.0f);
    float da0 = ampk_neon_f16_to_f32(ampk_load_u16(ab0));
    float32x4_t tlo0 = i8mm_term_vec4(vuzp1q_s32(a00, a10), dw_lo, da0, shift4);
    float32x4_t thi0 = i8mm_term_vec4(vuzp1q_s32(a20, a30), dw_hi, da0, shift4);
    float32x4_t tlo1 = zf, thi1 = zf, tlo2 = zf, thi2 = zf, tlo3 = zf, thi3 = zf;
    if (__builtin_expect(mt > 1u, 1)) {
        float da1 = ampk_neon_f16_to_f32(ampk_load_u16(ab1));
        tlo1 = i8mm_term_vec4(vuzp2q_s32(a00, a10), dw_lo, da1, shift4);
        thi1 = i8mm_term_vec4(vuzp2q_s32(a20, a30), dw_hi, da1, shift4);
    }
    if (__builtin_expect(mt > 2u, 1)) {
        float da2 = ampk_neon_f16_to_f32(ampk_load_u16(ab2));
        tlo2 = i8mm_term_vec4(vuzp1q_s32(a01, a11), dw_lo, da2, shift4);
        thi2 = i8mm_term_vec4(vuzp1q_s32(a21, a31), dw_hi, da2, shift4);
    }
    if (__builtin_expect(mt > 3u, 1)) {
        float da3 = ampk_neon_f16_to_f32(ampk_load_u16(ab3));
        tlo3 = i8mm_term_vec4(vuzp2q_s32(a01, a11), dw_lo, da3, shift4);
        thi3 = i8mm_term_vec4(vuzp2q_s32(a21, a31), dw_hi, da3, shift4);
    }
    if (parity) {
        *o_lo0 = vaddq_f32(*o_lo0, tlo0); *o_hi0 = vaddq_f32(*o_hi0, thi0);
        *o_lo1 = vaddq_f32(*o_lo1, tlo1); *o_hi1 = vaddq_f32(*o_hi1, thi1);
        *o_lo2 = vaddq_f32(*o_lo2, tlo2); *o_hi2 = vaddq_f32(*o_hi2, thi2);
        *o_lo3 = vaddq_f32(*o_lo3, tlo3); *o_hi3 = vaddq_f32(*o_hi3, thi3);
    } else {
        *e_lo0 = vaddq_f32(*e_lo0, tlo0); *e_hi0 = vaddq_f32(*e_hi0, thi0);
        *e_lo1 = vaddq_f32(*e_lo1, tlo1); *e_hi1 = vaddq_f32(*e_hi1, thi1);
        *e_lo2 = vaddq_f32(*e_lo2, tlo2); *e_hi2 = vaddq_f32(*e_hi2, thi2);
        *e_lo3 = vaddq_f32(*e_lo3, tlo3); *e_hi3 = vaddq_f32(*e_hi3, thi3);
    }
}

/* Load a pair of 8-byte activation slices into one int8x16 vector for smmla. */
static inline __attribute__((always_inline))
int8x16_t i8mm_load_act_pair(const uint8_t *a0, const uint8_t *a1, size_t off) {
    return vcombine_s8(vld1_s8((const int8_t *)(a0 + off)), vld1_s8((const int8_t *)(a1 + off)));
}

/* One Q8_0 Layout-2 block across mt <= 4 tokens x 8 rows into parity float32x4 accumulators. */
static inline __attribute__((always_inline))
void i8mm_q8_block4(float32x4_t *e_lo0, float32x4_t *e_lo1, float32x4_t *e_lo2, float32x4_t *e_lo3,
                    float32x4_t *e_hi0, float32x4_t *e_hi1, float32x4_t *e_hi2, float32x4_t *e_hi3,
                    float32x4_t *o_lo0, float32x4_t *o_lo1, float32x4_t *o_lo2, float32x4_t *o_lo3,
                    float32x4_t *o_hi0, float32x4_t *o_hi1, float32x4_t *o_hi2, float32x4_t *o_hi3,
                    const uint8_t *wb, const uint8_t *ws_b,
                    const uint8_t *ab0, const uint8_t *ab1, const uint8_t *ab2, const uint8_t *ab3,
                    size_t mt, size_t parity) {
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t a00 = z, a10 = z, a20 = z, a30 = z;
    int32x4_t a01 = z, a11 = z, a21 = z, a31 = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
    for (size_t c = 0; c < 4u; c++) {
        size_t aoff = 4u + c * 8u;
        int8x16_t w0 = vld1q_s8((const int8_t *)(wb + c * 64u + 0u));
        int8x16_t w1 = vld1q_s8((const int8_t *)(wb + c * 64u + 16u));
        int8x16_t w2 = vld1q_s8((const int8_t *)(wb + c * 64u + 32u));
        int8x16_t w3 = vld1q_s8((const int8_t *)(wb + c * 64u + 48u));
        int8x16_t av0 = i8mm_load_act_pair(ab0, ab1, aoff);
        a00 = vmmlaq_s32(a00, w0, av0); a10 = vmmlaq_s32(a10, w1, av0);
        a20 = vmmlaq_s32(a20, w2, av0); a30 = vmmlaq_s32(a30, w3, av0);
        if (__builtin_expect(mt > 2u, 1)) {
            int8x16_t av1 = i8mm_load_act_pair(ab2, ab3, aoff);
            a01 = vmmlaq_s32(a01, w0, av1); a11 = vmmlaq_s32(a11, w1, av1);
            a21 = vmmlaq_s32(a21, w2, av1); a31 = vmmlaq_s32(a31, w3, av1);
        }
    }
    i8mm_commit_parity(e_lo0, e_lo1, e_lo2, e_lo3, e_hi0, e_hi1, e_hi2, e_hi3,
                       o_lo0, o_lo1, o_lo2, o_lo3, o_hi0, o_hi1, o_hi2, o_hi3,
                       a00, a10, a20, a30, a01, a11, a21, a31, ws_b, ab0, ab1, ab2, ab3, mt, 0, parity);
}

/* One Q4_0 Layout-2 block across mt <= 4 tokens x 8 rows into parity float32x4 accumulators. */
static inline __attribute__((always_inline))
void i8mm_q4_block4(float32x4_t *e_lo0, float32x4_t *e_lo1, float32x4_t *e_lo2, float32x4_t *e_lo3,
                    float32x4_t *e_hi0, float32x4_t *e_hi1, float32x4_t *e_hi2, float32x4_t *e_hi3,
                    float32x4_t *o_lo0, float32x4_t *o_lo1, float32x4_t *o_lo2, float32x4_t *o_lo3,
                    float32x4_t *o_hi0, float32x4_t *o_hi1, float32x4_t *o_hi2, float32x4_t *o_hi3,
                    const uint8_t *wb, const uint8_t *ws_b,
                    const uint8_t *ab0, const uint8_t *ab1, const uint8_t *ab2, const uint8_t *ab3,
                    size_t mt, uint8x16_t hi_mask, size_t parity) {
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t a00 = z, a10 = z, a20 = z, a30 = z;
    int32x4_t a01 = z, a11 = z, a21 = z, a31 = z;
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
        int8x16_t alo_v0 = i8mm_load_act_pair(ab0, ab1, lo_off);
        int8x16_t ahi_v0 = i8mm_load_act_pair(ab0, ab1, hi_off);
        a00 = vmmlaq_s32(vmmlaq_s32(a00, wlo0, alo_v0), whi0, ahi_v0);
        a10 = vmmlaq_s32(vmmlaq_s32(a10, wlo1, alo_v0), whi1, ahi_v0);
        a20 = vmmlaq_s32(vmmlaq_s32(a20, wlo2, alo_v0), whi2, ahi_v0);
        a30 = vmmlaq_s32(vmmlaq_s32(a30, wlo3, alo_v0), whi3, ahi_v0);
        if (__builtin_expect(mt > 2u, 1)) {
            int8x16_t alo_v1 = i8mm_load_act_pair(ab2, ab3, lo_off);
            int8x16_t ahi_v1 = i8mm_load_act_pair(ab2, ab3, hi_off);
            a01 = vmmlaq_s32(vmmlaq_s32(a01, wlo0, alo_v1), whi0, ahi_v1);
            a11 = vmmlaq_s32(vmmlaq_s32(a11, wlo1, alo_v1), whi1, ahi_v1);
            a21 = vmmlaq_s32(vmmlaq_s32(a21, wlo2, alo_v1), whi2, ahi_v1);
            a31 = vmmlaq_s32(vmmlaq_s32(a31, wlo3, alo_v1), whi3, ahi_v1);
        }
    }
    i8mm_commit_parity(e_lo0, e_lo1, e_lo2, e_lo3, e_hi0, e_hi1, e_hi2, e_hi3,
                       o_lo0, o_lo1, o_lo2, o_lo3, o_hi0, o_hi1, o_hi2, o_hi3,
                       a00, a10, a20, a30, a01, a11, a21, a31, ws_b, ab0, ab1, ab2, ab3, mt, 1, parity);
}

void ampk_dot_q8_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t t = 0; t < m; t++) {
            for (size_t l = 0; l < 8u; l++) out[t * 8u + l] = 0.0f;
        }
        return;
    }
    for (size_t t0 = 0; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        const uint8_t *ap0 = a_ptrs[t0];
        const uint8_t *ap1 = (mt > 1u) ? a_ptrs[t0 + 1u] : ap0;
        const uint8_t *ap2 = (mt > 2u) ? a_ptrs[t0 + 2u] : ap0;
        const uint8_t *ap3 = (mt > 3u) ? a_ptrs[t0 + 3u] : ap2;
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e_lo0 = zf, e_lo1 = zf, e_lo2 = zf, e_lo3 = zf;
        float32x4_t e_hi0 = zf, e_hi1 = zf, e_hi2 = zf, e_hi3 = zf;
        float32x4_t o_lo0 = zf, o_lo1 = zf, o_lo2 = zf, o_lo3 = zf;
        float32x4_t o_hi0 = zf, o_hi1 = zf, o_hi2 = zf, o_hi3 = zf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t b = 0; b < nb; b++) {
            size_t ao = b * AMPK_A8_32_BYTES;
            i8mm_q8_block4(&e_lo0, &e_lo1, &e_lo2, &e_lo3, &e_hi0, &e_hi1, &e_hi2, &e_hi3,
                           &o_lo0, &o_lo1, &o_lo2, &o_lo3, &o_hi0, &o_hi1, &o_hi2, &o_hi3,
                           wq + b * 256u, ws + b * 16u, ap0 + ao, ap1 + ao, ap2 + ao, ap3 + ao, mt, b & 1u);
        }
        float *dst = out + t0 * 8u;
        vst1q_f32(dst + 0u, vaddq_f32(e_lo0, o_lo0));
        vst1q_f32(dst + 4u, vaddq_f32(e_hi0, o_hi0));
        if (mt > 1u) {
            vst1q_f32(dst + 8u, vaddq_f32(e_lo1, o_lo1));
            vst1q_f32(dst + 12u, vaddq_f32(e_hi1, o_hi1));
        }
        if (mt > 2u) {
            vst1q_f32(dst + 16u, vaddq_f32(e_lo2, o_lo2));
            vst1q_f32(dst + 20u, vaddq_f32(e_hi2, o_hi2));
        }
        if (mt > 3u) {
            vst1q_f32(dst + 24u, vaddq_f32(e_lo3, o_lo3));
            vst1q_f32(dst + 28u, vaddq_f32(e_hi3, o_hi3));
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
    for (size_t t0 = 0; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        const uint8_t *ap0 = a_ptrs[t0];
        const uint8_t *ap1 = (mt > 1u) ? a_ptrs[t0 + 1u] : ap0;
        const uint8_t *ap2 = (mt > 2u) ? a_ptrs[t0 + 2u] : ap0;
        const uint8_t *ap3 = (mt > 3u) ? a_ptrs[t0 + 3u] : ap2;
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e_lo0 = zf, e_lo1 = zf, e_lo2 = zf, e_lo3 = zf;
        float32x4_t e_hi0 = zf, e_hi1 = zf, e_hi2 = zf, e_hi3 = zf;
        float32x4_t o_lo0 = zf, o_lo1 = zf, o_lo2 = zf, o_lo3 = zf;
        float32x4_t o_hi0 = zf, o_hi1 = zf, o_hi2 = zf, o_hi3 = zf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t b = 0; b < nb; b++) {
            size_t ao = b * AMPK_A8_32_BYTES;
            i8mm_q4_block4(&e_lo0, &e_lo1, &e_lo2, &e_lo3, &e_hi0, &e_hi1, &e_hi2, &e_hi3,
                           &o_lo0, &o_lo1, &o_lo2, &o_lo3, &o_hi0, &o_hi1, &o_hi2, &o_hi3,
                           wq + b * 128u, ws + b * 16u, ap0 + ao, ap1 + ao, ap2 + ao, ap3 + ao, mt, hi_mask, b & 1u);
        }
        float *dst = out + t0 * 8u;
        vst1q_f32(dst + 0u, vaddq_f32(e_lo0, o_lo0));
        vst1q_f32(dst + 4u, vaddq_f32(e_hi0, o_hi0));
        if (mt > 1u) {
            vst1q_f32(dst + 8u, vaddq_f32(e_lo1, o_lo1));
            vst1q_f32(dst + 12u, vaddq_f32(e_hi1, o_hi1));
        }
        if (mt > 2u) {
            vst1q_f32(dst + 16u, vaddq_f32(e_lo2, o_lo2));
            vst1q_f32(dst + 20u, vaddq_f32(e_hi2, o_hi2));
        }
        if (mt > 3u) {
            vst1q_f32(dst + 24u, vaddq_f32(e_lo3, o_lo3));
            vst1q_f32(dst + 28u, vaddq_f32(e_hi3, o_hi3));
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
    ampk_dot_q8_0_l1_mt_a8_32_dotprod,
    ampk_dot_q4_0_l1_a8_32_dotprod,
    ampk_dot_q4_0_l1_mt_a8_32_dotprod,
    ampk_dot_q8_0_l2_a8_32_i8mm,
    ampk_dot_q4_0_l2_a8_32_i8mm,
    ampk_dot_q4_k_a8_256_dotprod,
    ampk_dot_q4_k_l3_a8_256_dotprod,
    ampk_dot_q4_k_mt_a8_256_dotprod,
    ampk_dot_q6_k_a8_256_dotprod,
    ampk_dot_q6_k_l3_a8_256_dotprod,
    ampk_dot_q6_k_mt_a8_256_dotprod,
    ampk_dot_f32_neon,
};
#else
/* Other targets compile this unit to nothing. */
typedef int ampk_tier_i8mm_absent;
#endif
