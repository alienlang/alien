/* The AArch64 Advanced SIMD kernels shared by the NEON and DotProd tiers (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 4.3, 5.3, 5.4, 5.5 and 7.1). Each tier unit defines AMPK_NEON_TIER (its name suffix) and, for
 * DotProd, AMPK_NEON_DOTPROD, then includes this header once. Baseline-only kernels (A8_32, A8_256, f32)
 * are emitted once in the NEON unit and shared by DotProd and I8MM to minimize binary size. */
#ifndef AMPK_NEON_IMPL_H
#define AMPK_NEON_IMPL_H

#include <arm_neon.h>

#include "ampk_kernels.h"
#include "ampk_neon_f16.h"

#define AMPK_CAT2(a, b) a##b
#define AMPK_CAT(a, b) AMPK_CAT2(a, b)
#define AMPK_TIER_FN(name) AMPK_CAT(name, AMPK_NEON_TIER)

/* On baseline ARMv8.0 (non-DotProd fallback), mark non-shared dot fallbacks minsize to keep
 * the shipped multi-tier binary well under the 78 KB kernel budget without touching DotProd/I8MM
 * or the shared quant_a8_32 / quant_a8_256 / dot_f32 kernels. */
#if !defined(AMPK_NEON_DOTPROD) && defined(__clang__)
#define AMPK_NEON_BASE_DOT __attribute__((minsize))
#else
#define AMPK_NEON_BASE_DOT
#endif

/* Force-inline Layout-2 step4 on DotProd (full -O2 speed on DotProd-only phones), outline on baseline NEON. */
#if defined(AMPK_NEON_DOTPROD)
#define AMPK_NEON_L2_INLINE static inline __attribute__((always_inline))
#elif defined(__clang__)
#define AMPK_NEON_L2_INLINE __attribute__((noinline, minsize)) static
#else
#define AMPK_NEON_L2_INLINE __attribute__((noinline)) static
#endif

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

/* Pairwise horizontal sum of 4 int32x4 dot vectors into one int32x4 [sum(s0), sum(s1), sum(s2), sum(s3)]. */
static inline int32x4_t ampk_neon_hsum4_s32(int32x4_t s0, int32x4_t s1, int32x4_t s2, int32x4_t s3) {
    return vpaddq_s32(vpaddq_s32(s0, s1), vpaddq_s32(s2, s3));
}

#if !defined(AMPK_NEON_DOTPROD)
/* Quantize 32 finite floats with multiplier id into 32 int8 quants, returning their exact sum.
 * Shared noinline between quant_a8_32 and quant_a8_256 to avoid duplicate NEON code. */
__attribute__((noinline))
static int32_t ampk_neon_quant32(const float *x, float id, uint8_t *dst) {
    const int32x4_t lo = vdupq_n_s32(-127), hi = vdupq_n_s32(127);
    int32x4_t sum = vdupq_n_s32(0);
    int8_t q[32];
    for (int i = 0; i < 8; i += 2) {
        int32x4_t q0 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + 4 * i), id)), lo), hi);
        int32x4_t q1 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + 4 * i + 4), id)), lo), hi);
        sum = vaddq_s32(sum, vaddq_s32(q0, q1));
        int16x8_t q16 = vcombine_s16(vmovn_s32(q0), vmovn_s32(q1));
        vst1_s8(q + 4 * i, vmovn_s16(q16));
    }
    AMPK_MEMCPY(dst, q, 32);
    return vaddvq_s32(sum);
}

/* Scan n_vec4 * 4 floats for non-finite bits and max magnitude bits; returns 0 on non-finite. */
__attribute__((noinline))
static int ampk_neon_scan_amax(const float *x, int n_vec4, uint32_t *out_amax_bits) {
    uint32x4_t bad = vdupq_n_u32(0);
    uint32x4_t mag = vdupq_n_u32(0);
    const uint32x4_t expo = vdupq_n_u32(0x7F800000u);
    const uint32x4_t abs_mask = vdupq_n_u32(0x7FFFFFFFu);
    for (int i = 0; i < n_vec4; i++) {
        uint32x4_t u = vreinterpretq_u32_f32(vld1q_f32(x + 4 * i));
        bad = vorrq_u32(bad, vceqq_u32(vandq_u32(u, expo), expo));
        mag = vmaxq_u32(mag, vandq_u32(u, abs_mask));
    }
    if (vmaxvq_u32(bad) != 0) return 0;
    *out_amax_bits = vmaxvq_u32(mag);
    return 1;
}

#if defined(__clang__)
__attribute__((minsize))
#endif
int ampk_quant_a8_32_neon(const float *x, size_t k, uint8_t *out) {
    if (k % 32 != 0) return AMPK_ERR_ARG;
    for (size_t b = 0; b < k / 32; b++) {
        uint32_t amax_bits = 0u;
        uint8_t *blk = out + b * AMPK_A8_32_BYTES;
        if (!ampk_neon_scan_amax(x + b * 32, 8, &amax_bits)) return AMPK_ERR_NONFINITE;
        float amax = ampk_bits_f32(amax_bits);
        uint16_t h = ampk_f32_to_f16(amax / 127.0f);
        if (h == 0x7C00u) return AMPK_ERR_RANGE;
        if (h == 0) {
            AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES);
        } else {
            int32_t s = ampk_neon_quant32(x + b * 32, 127.0f / amax, blk + 4);
            ampk_store_u16(blk, h);
            ampk_store_u16(blk + 2, (uint16_t)(int16_t)s);
        }
    }
    return AMPK_OK;
}

#if defined(__clang__)
__attribute__((minsize))
#endif
int ampk_quant_a8_256_neon(const float *x, size_t k, uint8_t *out) {
    if (k % 256 != 0) return AMPK_ERR_ARG;
    for (size_t b = 0; b < k / 256; b++) {
        uint32_t amax_bits = 0u;
        uint8_t *blk = out + b * AMPK_A8_256_BYTES;
        if (!ampk_neon_scan_amax(x + b * 256, 64, &amax_bits)) return AMPK_ERR_NONFINITE;
        if (amax_bits > AMPK_A8_256_MAX_BITS) return AMPK_ERR_RANGE;
        if (amax_bits < AMPK_A8_256_MIN_BITS) {
            AMPK_MEMSET(blk, 0, AMPK_A8_256_BYTES);
        } else {
            float amax = ampk_bits_f32(amax_bits);
            float d = amax / 127.0f;
            float id = 127.0f / amax;
            ampk_store_u32(blk, ampk_f32_bits(d));
            for (int g = 0; g < 8; g++) {
                int32_t bs = ampk_neon_quant32(x + b * 256 + g * 32, id, blk + 20 + g * 32);
                ampk_store_u16(blk + 4 + g * 2, (uint16_t)(int16_t)bs);
            }
        }
    }
    return AMPK_OK;
}

float ampk_dot_f32_neon(const float *x, const float *y, size_t n) {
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
#endif /* !AMPK_NEON_DOTPROD */

/* The scalar block step: p = f32(isum) * (dw * da), added to acc[b & 1]. */
static inline void ampk_neon_block_step(float acc[2], size_t b, int32_t isum, const uint8_t *wb, const uint8_t *ab) {
    float dw = ampk_neon_f16_to_f32(ampk_load_u16(wb));
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    float p = (float)isum * (dw * da);
    acc[b & 1] += p;
}

#if defined(__clang__)
__attribute__((minsize))
#endif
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

#if defined(__clang__)
__attribute__((minsize))
#endif
float AMPK_TIER_FN(ampk_dot_q4_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    const uint8x16_t low_mask = vdupq_n_u8(0x0F);
    const int8x16_t eight = vdupq_n_s8(8);
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q4_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        uint8x16_t packed = vld1q_u8(wb + 2);
        int8x16_t w_lo = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(packed, low_mask)), eight);
        int8x16_t w_hi = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(packed, 4)), eight);
        int32x4_t s = vdupq_n_s32(0);
        s = ampk_neon_dot16(s, w_lo, vld1q_s8((const int8_t *)(ab + 4)));
        s = ampk_neon_dot16(s, w_hi, vld1q_s8((const int8_t *)(ab + 20)));
        ampk_neon_block_step(acc, b, vaddvq_s32(s), wb, ab);
    }
    return acc[0] + acc[1];
}

#if !defined(AMPK_NEON_DOTPROD)
/* One 4-row Layout-1 Q8_0 block term (zero FMA). */
static inline float32x4_t ampk_neon_q8_l1_block(const uint8_t *wq_b, const uint8_t *ws_b, const uint8_t *ab) {
    int8x16_t a0 = vld1q_s8((const int8_t *)(ab + 4)), a1 = vld1q_s8((const int8_t *)(ab + 20));
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t s0 = ampk_neon_dot16(ampk_neon_dot16(z, vld1q_s8((const int8_t *)(wq_b + 0u)), a0),
                                   vld1q_s8((const int8_t *)(wq_b + 16u)), a1);
    int32x4_t s1 = ampk_neon_dot16(ampk_neon_dot16(z, vld1q_s8((const int8_t *)(wq_b + 32u)), a0),
                                   vld1q_s8((const int8_t *)(wq_b + 48u)), a1);
    int32x4_t s2 = ampk_neon_dot16(ampk_neon_dot16(z, vld1q_s8((const int8_t *)(wq_b + 64u)), a0),
                                   vld1q_s8((const int8_t *)(wq_b + 80u)), a1);
    int32x4_t s3 = ampk_neon_dot16(ampk_neon_dot16(z, vld1q_s8((const int8_t *)(wq_b + 96u)), a0),
                                   vld1q_s8((const int8_t *)(wq_b + 112u)), a1);
    return vmulq_f32(vcvtq_f32_s32(ampk_neon_hsum4_s32(s0, s1, s2, s3)),
                     vmulq_n_f32(ampk_neon_f16x4_to_f32x4(ws_b), da));
}
#endif

/* Single-token Layout-1 Q8_0 (delegates to shared L1_MT on DotProd to avoid duplicate code). */
#if defined(__clang__)
__attribute__((minsize))
#endif
void AMPK_TIER_FN(ampk_dot_q8_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
#if defined(AMPK_NEON_DOTPROD)
    AMPK_TIER_FN(ampk_dot_q8_0_l1_mt_a8_32_)(wq, ws, &a, 1u, nb, out);
#else
    float32x4_t acc0 = vdupq_n_f32(0.0f), acc1 = vdupq_n_f32(0.0f);
    for (size_t b = 0; b < nb; b++) {
        float32x4_t term = ampk_neon_q8_l1_block(wq + b * 128u, ws + b * 8u, a + b * AMPK_A8_32_BYTES);
        if (b & 1u) acc1 = vaddq_f32(acc1, term);
        else acc0 = vaddq_f32(acc0, term);
    }
    vst1q_f32(out, vaddq_f32(acc0, acc1));
#endif
}

/* One token's 4-row block term for Q8_0 (zero FMA, shared by Layout-1 and Layout-2). */
static inline __attribute__((always_inline))
float32x4_t ampk_neon_q8_tok_term(const uint8_t *ab, float32x4_t dw,
                                  int8x16_t w00, int8x16_t w10, int8x16_t w01, int8x16_t w11,
                                  int8x16_t w02, int8x16_t w12, int8x16_t w03, int8x16_t w13) {
    int8x16_t a0 = vld1q_s8((const int8_t *)(ab + 4));
    int8x16_t a1 = vld1q_s8((const int8_t *)(ab + 20));
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t s0 = ampk_neon_dot16(ampk_neon_dot16(z, w00, a0), w10, a1);
    int32x4_t s1 = ampk_neon_dot16(ampk_neon_dot16(z, w01, a0), w11, a1);
    int32x4_t s2 = ampk_neon_dot16(ampk_neon_dot16(z, w02, a0), w12, a1);
    int32x4_t s3 = ampk_neon_dot16(ampk_neon_dot16(z, w03, a0), w13, a1);
    return vmulq_f32(vcvtq_f32_s32(ampk_neon_hsum4_s32(s0, s1, s2, s3)), vmulq_n_f32(dw, da));
}

AMPK_NEON_BASE_DOT
void AMPK_TIER_FN(ampk_dot_q8_0_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                             size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t i = 0; i < m * 4u; i++) out[i] = 0.0f;
        return;
    }
#if defined(AMPK_NEON_DOTPROD)
    for (size_t t0 = 0; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e[4] = {zf, zf, zf, zf}, o[4] = {zf, zf, zf, zf};
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t b = 0; b < nb; b++) {
            const uint8_t *wq_b = wq + b * 128u;
            size_t ao = b * AMPK_A8_32_BYTES;
            int8x16_t w00 = vld1q_s8((const int8_t *)(wq_b + 0u)), w10 = vld1q_s8((const int8_t *)(wq_b + 16u));
            int8x16_t w01 = vld1q_s8((const int8_t *)(wq_b + 32u)), w11 = vld1q_s8((const int8_t *)(wq_b + 48u));
            int8x16_t w02 = vld1q_s8((const int8_t *)(wq_b + 64u)), w12 = vld1q_s8((const int8_t *)(wq_b + 80u));
            int8x16_t w03 = vld1q_s8((const int8_t *)(wq_b + 96u)), w13 = vld1q_s8((const int8_t *)(wq_b + 112u));
            float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws + b * 8u);
            float32x4_t *dst = (b & 1u) ? o : e;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t tk = 0u; tk < mt; tk++) {
                dst[tk] = vaddq_f32(dst[tk], ampk_neon_q8_tok_term(a_ptrs[t0 + tk] + ao, dw,
                                                                   w00, w10, w01, w11, w02, w12, w03, w13));
            }
        }
        for (size_t tk = 0u; tk < mt; tk++) vst1q_f32(out + (t0 + tk) * 4u, vaddq_f32(e[tk], o[tk]));
    }
#else
    for (size_t t = 0; t < m; t++) AMPK_TIER_FN(ampk_dot_q8_0_l1_a8_32_)(wq, ws, a_ptrs[t], nb, out + t * 4u);
#endif
}

/* One token's 4-row block term for XOR-0x88 Q4_0 (exact >> 4, zero FMA, shared by L1 and L2). */
static inline __attribute__((always_inline))
float32x4_t ampk_neon_q4_tok_term(const uint8_t *ab, float32x4_t dw,
                                  int8x16_t wlo0, int8x16_t whi0, int8x16_t wlo1, int8x16_t whi1,
                                  int8x16_t wlo2, int8x16_t whi2, int8x16_t wlo3, int8x16_t whi3) {
    int8x16_t a0 = vld1q_s8((const int8_t *)(ab + 4));
    int8x16_t a1 = vld1q_s8((const int8_t *)(ab + 20));
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t s0 = ampk_neon_dot16(ampk_neon_dot16(z, wlo0, a0), whi0, a1);
    int32x4_t s1 = ampk_neon_dot16(ampk_neon_dot16(z, wlo1, a0), whi1, a1);
    int32x4_t s2 = ampk_neon_dot16(ampk_neon_dot16(z, wlo2, a0), whi2, a1);
    int32x4_t s3 = ampk_neon_dot16(ampk_neon_dot16(z, wlo3, a0), whi3, a1);
    int32x4_t sums = vshrq_n_s32(ampk_neon_hsum4_s32(s0, s1, s2, s3), 4);
    return vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(dw, da));
}

#if defined(__clang__)
__attribute__((minsize))
#endif
void AMPK_TIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                             size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t i = 0; i < m * 4u; i++) out[i] = 0.0f;
        return;
    }
#if defined(AMPK_NEON_DOTPROD)
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (size_t t0 = 0; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e[4] = {zf, zf, zf, zf}, o[4] = {zf, zf, zf, zf};
        for (size_t b = 0; b < nb; b++) {
            const uint8_t *wq_b = wq + b * 64u;
            size_t ao = b * AMPK_A8_32_BYTES;
            uint8x16_t p0 = vld1q_u8(wq_b + 0u), p1 = vld1q_u8(wq_b + 16u);
            uint8x16_t p2 = vld1q_u8(wq_b + 32u), p3 = vld1q_u8(wq_b + 48u);
            int8x16_t wlo0 = vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)), whi0 = vreinterpretq_s8_u8(vandq_u8(p0, hi_mask));
            int8x16_t wlo1 = vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)), whi1 = vreinterpretq_s8_u8(vandq_u8(p1, hi_mask));
            int8x16_t wlo2 = vreinterpretq_s8_u8(vshlq_n_u8(p2, 4)), whi2 = vreinterpretq_s8_u8(vandq_u8(p2, hi_mask));
            int8x16_t wlo3 = vreinterpretq_s8_u8(vshlq_n_u8(p3, 4)), whi3 = vreinterpretq_s8_u8(vandq_u8(p3, hi_mask));
            float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws + b * 8u);
            float32x4_t *dst = (b & 1u) ? o : e;
            for (size_t tk = 0u; tk < mt; tk++) {
                dst[tk] = vaddq_f32(dst[tk], ampk_neon_q4_tok_term(a_ptrs[t0 + tk] + ao, dw,
                                                                   wlo0, whi0, wlo1, whi1, wlo2, whi2, wlo3, whi3));
            }
        }
        for (size_t tk = 0u; tk < mt; tk++) vst1q_f32(out + (t0 + tk) * 4u, vaddq_f32(e[tk], o[tk]));
    }
#else
    for (size_t t = 0; t < m; t++) AMPK_TIER_FN(ampk_dot_q4_0_l1_a8_32_)(wq, ws, a_ptrs[t], nb, out + t * 4u);
#endif
}

#if !defined(AMPK_NEON_DOTPROD)
/* One 4-row Layout-1 XOR-0x88 Q4_0 block term: exact >> 4 on multiples of 16, zero divisions. */
static inline float32x4_t ampk_neon_q4_l1_block(const uint8_t *wq_b, const uint8_t *ws_b, const uint8_t *ab,
                                                uint8x16_t hi_mask) {
    int8x16_t a0 = vld1q_s8((const int8_t *)(ab + 4));
    int8x16_t a1 = vld1q_s8((const int8_t *)(ab + 20));
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    int32x4_t z = vdupq_n_s32(0);
    uint8x16_t p0 = vld1q_u8(wq_b + 0u), p1 = vld1q_u8(wq_b + 16u);
    uint8x16_t p2 = vld1q_u8(wq_b + 32u), p3 = vld1q_u8(wq_b + 48u);
    int32x4_t s0 = ampk_neon_dot16(ampk_neon_dot16(z, vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)), a0),
                                   vreinterpretq_s8_u8(vandq_u8(p0, hi_mask)), a1);
    int32x4_t s1 = ampk_neon_dot16(ampk_neon_dot16(z, vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)), a0),
                                   vreinterpretq_s8_u8(vandq_u8(p1, hi_mask)), a1);
    int32x4_t s2 = ampk_neon_dot16(ampk_neon_dot16(z, vreinterpretq_s8_u8(vshlq_n_u8(p2, 4)), a0),
                                   vreinterpretq_s8_u8(vandq_u8(p2, hi_mask)), a1);
    int32x4_t s3 = ampk_neon_dot16(ampk_neon_dot16(z, vreinterpretq_s8_u8(vshlq_n_u8(p3, 4)), a0),
                                   vreinterpretq_s8_u8(vandq_u8(p3, hi_mask)), a1);
    int32x4_t sums = vshrq_n_s32(ampk_neon_hsum4_s32(s0, s1, s2, s3), 4);
    float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws_b);
    return vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(dw, da));
}
#endif

AMPK_NEON_BASE_DOT
void AMPK_TIER_FN(ampk_dot_q4_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
#if defined(AMPK_NEON_DOTPROD)
    AMPK_TIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(wq, ws, &a, 1u, nb, out);
#else
    float32x4_t acc0 = vdupq_n_f32(0.0f), acc1 = vdupq_n_f32(0.0f);
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (size_t b = 0; b < nb; b++) {
        float32x4_t term = ampk_neon_q4_l1_block(wq + b * 64u, ws + b * 8u, a + b * AMPK_A8_32_BYTES, hi_mask);
        if (b & 1u) acc1 = vaddq_f32(acc1, term);
        else acc0 = vaddq_f32(acc0, term);
    }
    vst1q_f32(out, vaddq_f32(acc0, acc1));
#endif
}

/* One 4-row x mt-token Layout-2 Q8_0 block step (shared across m==1 and m>1). */
AMPK_NEON_L2_INLINE
void ampk_neon_q8_l2_step4(float32x4_t *e0, float32x4_t *e1, float32x4_t *e2, float32x4_t *e3,
                           float32x4_t *o0, float32x4_t *o1, float32x4_t *o2, float32x4_t *o3,
                           const uint8_t *wb, const uint8_t *ws_r0,
                           const uint8_t *ab0, const uint8_t *ab1, const uint8_t *ab2, const uint8_t *ab3,
                           size_t mt, size_t r0, size_t parity) {
    int8x16_t w00 = vcombine_s8(vld1_s8((const int8_t *)(wb + (r0 + 0u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 64u + (r0 + 0u) * 8u)));
    int8x16_t w10 = vcombine_s8(vld1_s8((const int8_t *)(wb + 128u + (r0 + 0u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 192u + (r0 + 0u) * 8u)));
    int8x16_t w01 = vcombine_s8(vld1_s8((const int8_t *)(wb + (r0 + 1u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 64u + (r0 + 1u) * 8u)));
    int8x16_t w11 = vcombine_s8(vld1_s8((const int8_t *)(wb + 128u + (r0 + 1u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 192u + (r0 + 1u) * 8u)));
    int8x16_t w02 = vcombine_s8(vld1_s8((const int8_t *)(wb + (r0 + 2u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 64u + (r0 + 2u) * 8u)));
    int8x16_t w12 = vcombine_s8(vld1_s8((const int8_t *)(wb + 128u + (r0 + 2u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 192u + (r0 + 2u) * 8u)));
    int8x16_t w03 = vcombine_s8(vld1_s8((const int8_t *)(wb + (r0 + 3u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 64u + (r0 + 3u) * 8u)));
    int8x16_t w13 = vcombine_s8(vld1_s8((const int8_t *)(wb + 128u + (r0 + 3u) * 8u)),
                                vld1_s8((const int8_t *)(wb + 192u + (r0 + 3u) * 8u)));
    float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws_r0);
    const uint8_t *abs[4] = {ab0, ab1, ab2, ab3};
    float32x4_t *acs[4] = {parity ? o0 : e0, parity ? o1 : e1, parity ? o2 : e2, parity ? o3 : e3};
    for (size_t tk = 0u; tk < mt; tk++) {
        *acs[tk] = vaddq_f32(*acs[tk], ampk_neon_q8_tok_term(abs[tk], dw, w00, w10, w01, w11, w02, w12, w03, w13));
    }
}

/* Layout-2 (R=8, C=8) single-pass 8-row x mt-token tiles for NEON / DotProd (Section 8.2). */
AMPK_NEON_BASE_DOT
void AMPK_TIER_FN(ampk_dot_q8_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                          size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t i = 0; i < m * 8u; i++) out[i] = 0.0f;
        return;
    }
    for (size_t t0 = 0; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        const uint8_t *ap0 = a_ptrs[t0];
        const uint8_t *ap1 = (mt > 1u) ? a_ptrs[t0 + 1u] : ap0;
        const uint8_t *ap2 = (mt > 2u) ? a_ptrs[t0 + 2u] : ap0;
        const uint8_t *ap3 = (mt > 3u) ? a_ptrs[t0 + 3u] : ap0;
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e[2][4] = {{zf, zf, zf, zf}, {zf, zf, zf, zf}};
        float32x4_t o[2][4] = {{zf, zf, zf, zf}, {zf, zf, zf, zf}};
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t b = 0; b < nb; b++) {
            size_t ao = b * AMPK_A8_32_BYTES;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t h = 0u; h < 2u; h++) {
                ampk_neon_q8_l2_step4(&e[h][0], &e[h][1], &e[h][2], &e[h][3],
                                      &o[h][0], &o[h][1], &o[h][2], &o[h][3],
                                      wq + b * 256u, ws + (b * 8u + h * 4u) * 2u,
                                      ap0 + ao, ap1 + ao, ap2 + ao, ap3 + ao, mt, h * 4u, b & 1u);
            }
        }
        for (size_t tk = 0u; tk < mt; tk++) {
            vst1q_f32(out + (t0 + tk) * 8u, vaddq_f32(e[0][tk], o[0][tk]));
            vst1q_f32(out + (t0 + tk) * 8u + 4u, vaddq_f32(e[1][tk], o[1][tk]));
        }
    }
}

/* One 4-row x mt-token Layout-2 XOR-0x88 Q4_0 block step (compact loop). */
#if defined(__clang__)
__attribute__((noinline, minsize)) static
#else
__attribute__((noinline)) static
#endif
void ampk_neon_q4_l2_step4(float32x4_t *e0, float32x4_t *e1, float32x4_t *e2, float32x4_t *e3,
                           float32x4_t *o0, float32x4_t *o1, float32x4_t *o2, float32x4_t *o3,
                           const uint8_t *wb, const uint8_t *ws_r0,
                           const uint8_t *ab0, const uint8_t *ab1, const uint8_t *ab2, const uint8_t *ab3,
                           size_t mt, size_t r0, uint8x16_t hi_mask, size_t parity) {
    uint8x16_t p0 = vcombine_u8(vld1_u8(wb + (r0 + 0u) * 8u), vld1_u8(wb + 64u + (r0 + 0u) * 8u));
    uint8x16_t p1 = vcombine_u8(vld1_u8(wb + (r0 + 1u) * 8u), vld1_u8(wb + 64u + (r0 + 1u) * 8u));
    uint8x16_t p2 = vcombine_u8(vld1_u8(wb + (r0 + 2u) * 8u), vld1_u8(wb + 64u + (r0 + 2u) * 8u));
    uint8x16_t p3 = vcombine_u8(vld1_u8(wb + (r0 + 3u) * 8u), vld1_u8(wb + 64u + (r0 + 3u) * 8u));
    int8x16_t wlo0 = vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)), whi0 = vreinterpretq_s8_u8(vandq_u8(p0, hi_mask));
    int8x16_t wlo1 = vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)), whi1 = vreinterpretq_s8_u8(vandq_u8(p1, hi_mask));
    int8x16_t wlo2 = vreinterpretq_s8_u8(vshlq_n_u8(p2, 4)), whi2 = vreinterpretq_s8_u8(vandq_u8(p2, hi_mask));
    int8x16_t wlo3 = vreinterpretq_s8_u8(vshlq_n_u8(p3, 4)), whi3 = vreinterpretq_s8_u8(vandq_u8(p3, hi_mask));
    float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws_r0);
    const uint8_t *abs[4] = {ab0, ab1, ab2, ab3};
    float32x4_t *acs[4] = {parity ? o0 : e0, parity ? o1 : e1, parity ? o2 : e2, parity ? o3 : e3};
    for (size_t tk = 0u; tk < mt; tk++) {
        *acs[tk] = vaddq_f32(*acs[tk], ampk_neon_q4_tok_term(abs[tk], dw, wlo0, whi0, wlo1, whi1, wlo2, whi2, wlo3, whi3));
    }
}

#if defined(__clang__)
__attribute__((minsize))
#endif
void AMPK_TIER_FN(ampk_dot_q4_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                          size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t i = 0; i < m * 8u; i++) out[i] = 0.0f;
        return;
    }
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (size_t t0 = 0; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        const uint8_t *ap0 = a_ptrs[t0];
        const uint8_t *ap1 = (mt > 1u) ? a_ptrs[t0 + 1u] : ap0;
        const uint8_t *ap2 = (mt > 2u) ? a_ptrs[t0 + 2u] : ap0;
        const uint8_t *ap3 = (mt > 3u) ? a_ptrs[t0 + 3u] : ap0;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t r0 = 0; r0 < 8u; r0 += 4u) {
            float32x4_t zf = vdupq_n_f32(0.0f);
            float32x4_t e0 = zf, e1 = zf, e2 = zf, e3 = zf;
            float32x4_t o0 = zf, o1 = zf, o2 = zf, o3 = zf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (size_t b = 0; b < nb; b++) {
                size_t ao = b * AMPK_A8_32_BYTES;
                ampk_neon_q4_l2_step4(&e0, &e1, &e2, &e3, &o0, &o1, &o2, &o3, wq + b * 128u, ws + (b * 8u + r0) * 2u,
                                      ap0 + ao, ap1 + ao, ap2 + ao, ap3 + ao, mt, r0, hi_mask, b & 1u);
            }
            vst1q_f32(out + (t0 + 0u) * 8u + r0, vaddq_f32(e0, o0));
            if (mt > 1u) vst1q_f32(out + (t0 + 1u) * 8u + r0, vaddq_f32(e1, o1));
            if (mt > 2u) vst1q_f32(out + (t0 + 2u) * 8u + r0, vaddq_f32(e2, o2));
            if (mt > 3u) vst1q_f32(out + (t0 + 3u) * 8u + r0, vaddq_f32(e3, o3));
        }
    }
}

/* Compact 1-token Q4_K tail helper (hot 4-row path runs via dot_q4_k_4r on DotProd/I8MM). */
static inline void ampk_neon_q4k_tok1(const uint8_t *hb, const uint8_t *qb, const uint8_t *ab,
                                      uint8x16_t low_mask, int32x4_t z, float *acc) {
    int32_t sum_s = 0, sum_m = 0;
    for (unsigned p = 0; p < 4u; p++) {
        const uint8_t *qp = qb + p * 32u;
        uint8x16_t q0 = vld1q_u8(qp), q1 = vld1q_u8(qp + 16);
        for (unsigned hi = 0u; hi < 2u; hi++) {
            int32_t sc, mn;
            ampk_q4_k_decode_sc_m(hb + 4, 2u * p + hi, &sc, &mn);
            const uint8_t *ap = ab + 20u + p * 64u + hi * 32u;
            int8x16_t w0 = vreinterpretq_s8_u8(hi ? vshrq_n_u8(q0, 4) : vandq_u8(q0, low_mask));
            int8x16_t w1 = vreinterpretq_s8_u8(hi ? vshrq_n_u8(q1, 4) : vandq_u8(q1, low_mask));
            int32x4_t dv = ampk_neon_dot16(ampk_neon_dot16(z, w0, vld1q_s8((const int8_t *)ap)),
                                           w1, vld1q_s8((const int8_t *)(ap + 16u)));
            sum_s += sc * vaddvq_s32(dv);
            sum_m += mn * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + hi) * 2u);
        }
    }
    float dw = ampk_neon_f16_to_f32(ampk_load_u16(hb)), dmin = ampk_neon_f16_to_f32(ampk_load_u16(hb + 2));
    float da = ampk_bits_f32(ampk_load_u32(ab));
    *acc += ((float)sum_s * (dw * da) - (float)sum_m * (dmin * da));
}

/* Internal static strided 0-ULP Q4_K 1-row tail core (4-row hot path runs via dot_q4_k_4r on DotProd/I8MM). */
#if defined(__clang__)
__attribute__((minsize))
#endif
static void ampk_neon_q4k_mt_core(const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                  const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t i = 0; i < m; i++) out[i] = 0.0f;
        return;
    }
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu);
    const int32x4_t z = vdupq_n_s32(0);
    for (size_t t0 = 0; t0 < m; t0++) {
        float acc[2] = {0.0f, 0.0f};
        for (size_t s = 0; s < nb; s++) {
            ampk_neon_q4k_tok1(hdr + s * h_stride, qs + s * q_stride, a_ptrs[t0] + s * AMPK_A8_256_BYTES,
                               low_mask, z, &acc[s & 1u]);
        }
        out[t0] = acc[0] + acc[1];
    }
}

AMPK_NEON_BASE_DOT
void AMPK_TIER_FN(ampk_dot_q4_k_mt_a8_256_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                           const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_neon_q4k_mt_core(hdr, h_stride, qs, q_stride, a_ptrs, m, nb, out);
}

AMPK_NEON_BASE_DOT
float AMPK_TIER_FN(ampk_dot_q4_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float r = 0.0f;
    if (nb != 0u) ampk_neon_q4k_mt_core(w, AMPK_Q4_K_BYTES, w + 16, AMPK_Q4_K_BYTES, &a, 1u, nb, &r);
    return r;
}

AMPK_NEON_BASE_DOT
float AMPK_TIER_FN(ampk_dot_q4_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) {
    float r = 0.0f;
    ampk_neon_q4k_mt_core(wh, AMPK_Q4_K_HDR_BYTES, wq, AMPK_Q4_K_Q_BYTES, &a, 1u, nb, &r);
    return r;
}

/* Compact 1-token Q6_K tail helper (hot 4-row path runs via dot_q6_k_4r on DotProd/I8MM). */
static inline void ampk_neon_q6k_tok1(const uint8_t *hb, const uint8_t *qb, const uint8_t *ab,
                                      uint8x16_t m0f, uint8x16_t m03, int8x16_t c32, int32x4_t z, float *acc) {
    int32x4_t v_sum = z;
    for (unsigned half = 0; half < 2u; half++) {
        const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u, *aq = ab + 20u + half * 128u;
        for (unsigned is = 0; is < 2u; is++) {
            unsigned o = is * 16u;
            uint8x16_t qh0 = vld1q_u8(qh + o);
            for (unsigned g = 0u; g < 4u; g++) {
                uint8x16_t lv = vld1q_u8(ql + o + ((g & 1u) << 5));
                uint8x16_t lo = (g >= 2u) ? vshrq_n_u8(lv, 4) : vandq_u8(lv, m0f);
                uint8x16_t hi = vandq_u8(vshlq_u8(qh0, vdupq_n_s8(-(int8_t)(g * 2u))), m03);
                int8x16_t qv = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(lo, vshlq_n_u8(hi, 4))), c32);
                int32x4_t dv = ampk_neon_dot16(z, qv, vld1q_s8((const int8_t *)(aq + o + g * 32u)));
                v_sum = vmlaq_n_s32(v_sum, dv, (int32_t)(int8_t)hb[half * 8u + is + g * 2u]);
            }
        }
    }
    float dw = ampk_neon_f16_to_f32(ampk_load_u16(hb + 16));
    float da = ampk_bits_f32(ampk_load_u32(ab));
    *acc += (float)vaddvq_s32(v_sum) * (dw * da);
}

/* Internal static strided 0-ULP Q6_K 1-row tail core (4-row hot path runs via dot_q6_k_4r on DotProd/I8MM). */
#if defined(__clang__)
__attribute__((minsize))
#endif
static void ampk_neon_q6k_mt_core(const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                  const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) {
        for (size_t i = 0; i < m; i++) out[i] = 0.0f;
        return;
    }
    const uint8x16_t m0f = vdupq_n_u8(0x0Fu), m03 = vdupq_n_u8(0x03u);
    const int8x16_t c32 = vdupq_n_s8(32);
    const int32x4_t z = vdupq_n_s32(0);
    for (size_t t0 = 0; t0 < m; t0++) {
        float acc[2] = {0.0f, 0.0f};
        for (size_t s = 0; s < nb; s++) {
            ampk_neon_q6k_tok1(hdr + s * h_stride, qs + s * q_stride, a_ptrs[t0] + s * AMPK_A8_256_BYTES,
                               m0f, m03, c32, z, &acc[s & 1u]);
        }
        out[t0] = acc[0] + acc[1];
    }
}

AMPK_NEON_BASE_DOT
void AMPK_TIER_FN(ampk_dot_q6_k_mt_a8_256_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                           const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_neon_q6k_mt_core(hdr, h_stride, qs, q_stride, a_ptrs, m, nb, out);
}

AMPK_NEON_BASE_DOT
float AMPK_TIER_FN(ampk_dot_q6_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float r = 0.0f;
    if (nb != 0u) ampk_neon_q6k_mt_core(w + 192, AMPK_Q6_K_BYTES, w, AMPK_Q6_K_BYTES, &a, 1u, nb, &r);
    return r;
}

AMPK_NEON_BASE_DOT
float AMPK_TIER_FN(ampk_dot_q6_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) {
    float r = 0.0f;
    ampk_neon_q6k_mt_core(wh, AMPK_Q6_K_HDR_BYTES, wq, AMPK_Q6_K_Q_BYTES, &a, 1u, nb, &r);
    return r;
}

#if defined(AMPK_NEON_DOTPROD)
/* Register-only 64-bit unpack of Q4_K 8 scales and 8 mins (zero stack arrays). */
static inline void ampk_dp_q4k_unpack_u64(const uint8_t *sc12, uint64_t *osc, uint64_t *omn) {
    uint32_t u0 = ampk_load_u32(sc12), u1 = ampk_load_u32(sc12 + 4u), u2 = ampk_load_u32(sc12 + 8u);
    *osc = (uint64_t)(u0 & 0x3F3F3F3Fu) | ((uint64_t)((u2 & 0x0F0F0F0Fu) | ((u0 >> 2) & 0x30303030u)) << 32);
    *omn = (uint64_t)(u1 & 0x3F3F3F3Fu) | ((uint64_t)(((u2 >> 4) & 0x0F0F0F0Fu) | ((u1 >> 2) & 0x30303030u)) << 32);
}

/* Sum of 8 (mn[g] * bsum[g]) for one Q4_K row purely in registers (zero stack memory). */
static inline int32x4_t ampk_dp_q4k_mprod_u64(uint64_t mn_u64, int16x8_t vbs) {
    int16x8_t vm = vreinterpretq_s16_u16(vmovl_u8(vcreate_u8(mn_u64)));
    return vmlal_s16(vmull_s16(vget_low_s16(vm), vget_low_s16(vbs)), vget_high_s16(vm), vget_high_s16(vbs));
}

static inline float32x4_t ampk_dp_f16x4_regs(uint16_t h0, uint16_t h1, uint16_t h2, uint16_t h3) {
    uint64_t pk = (uint64_t)h0 | ((uint64_t)h1 << 16) | ((uint64_t)h2 << 32) | ((uint64_t)h3 << 48);
    return vcvt_f32_f16(vreinterpret_f16_u64(vcreate_u64(pk)));
}

static inline int32x4_t ampk_dp_s32x4_regs(int32_t a, int32_t b, int32_t c, int32_t d) {
    uint64_t lo = (uint64_t)(uint32_t)a | ((uint64_t)(uint32_t)b << 32);
    uint64_t hi = (uint64_t)(uint32_t)c | ((uint64_t)(uint32_t)d << 32);
    return vreinterpretq_s32_u64(vcombine_u64(vcreate_u64(lo), vcreate_u64(hi)));
}

/* Zero-stack, zero-stall 4-row x 1-token Q4_K DotProd decode kernel (all 4 rows in registers). */
__attribute__((noinline))
static void ampk_dp_q4k_4r_tok1(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                const uint8_t *a, size_t nb, float out[4]) {
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu);
    const int32x4_t z = vdupq_n_s32(0);
    float32x4_t ve = vdupq_n_f32(0.0f), vo = vdupq_n_f32(0.0f);
    for (size_t s = 0; s < nb; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES;
        const uint8_t *h0 = hdr + s * h_stride, *h1 = h0 + h_row_stride;
        const uint8_t *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
        const uint8_t *q0 = qs + s * q_stride, *q1 = q0 + q_row_stride;
        const uint8_t *q2 = q1 + q_row_stride, *q3 = q2 + q_row_stride;
        uint64_t sc0, sc1, sc2, sc3, mn0, mn1, mn2, mn3;
        ampk_dp_q4k_unpack_u64(h0 + 4u, &sc0, &mn0); ampk_dp_q4k_unpack_u64(h1 + 4u, &sc1, &mn1);
        ampk_dp_q4k_unpack_u64(h2 + 4u, &sc2, &mn2); ampk_dp_q4k_unpack_u64(h3 + 4u, &sc3, &mn3);
        int16x8_t vbs = vld1q_s16((const int16_t *)(ab + 4u));
        int32x4_t vsm = ampk_neon_hsum4_s32(ampk_dp_q4k_mprod_u64(mn0, vbs), ampk_dp_q4k_mprod_u64(mn1, vbs),
                                            ampk_dp_q4k_mprod_u64(mn2, vbs), ampk_dp_q4k_mprod_u64(mn3, vbs));
        int32x4_t vss = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (unsigned p = 0u; p < 4u; p++) {
            unsigned po = 20u + p * 64u, qo = p * 32u;
            int8x16_t al0 = vld1q_s8((const int8_t *)(ab + po)), al1 = vld1q_s8((const int8_t *)(ab + po + 16u));
            int8x16_t ah0 = vld1q_s8((const int8_t *)(ab + po + 32u)), ah1 = vld1q_s8((const int8_t *)(ab + po + 48u));
            uint8x16_t b00 = vld1q_u8(q0 + qo), b01 = vld1q_u8(q0 + qo + 16u);
            uint8x16_t b10 = vld1q_u8(q1 + qo), b11 = vld1q_u8(q1 + qo + 16u);
            uint8x16_t b20 = vld1q_u8(q2 + qo), b21 = vld1q_u8(q2 + qo + 16u);
            uint8x16_t b30 = vld1q_u8(q3 + qo), b31 = vld1q_u8(q3 + qo + 16u);
            int32x4_t dl0 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vandq_u8(b00, low_mask)), al0),
                                      vreinterpretq_s8_u8(vandq_u8(b01, low_mask)), al1);
            int32x4_t dl1 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vandq_u8(b10, low_mask)), al0),
                                      vreinterpretq_s8_u8(vandq_u8(b11, low_mask)), al1);
            int32x4_t dl2 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vandq_u8(b20, low_mask)), al0),
                                      vreinterpretq_s8_u8(vandq_u8(b21, low_mask)), al1);
            int32x4_t dl3 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vandq_u8(b30, low_mask)), al0),
                                      vreinterpretq_s8_u8(vandq_u8(b31, low_mask)), al1);
            int32x4_t dh0 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vshrq_n_u8(b00, 4)), ah0),
                                      vreinterpretq_s8_u8(vshrq_n_u8(b01, 4)), ah1);
            int32x4_t dh1 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vshrq_n_u8(b10, 4)), ah0),
                                      vreinterpretq_s8_u8(vshrq_n_u8(b11, 4)), ah1);
            int32x4_t dh2 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vshrq_n_u8(b20, 4)), ah0),
                                      vreinterpretq_s8_u8(vshrq_n_u8(b21, 4)), ah1);
            int32x4_t dh3 = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vshrq_n_u8(b30, 4)), ah0),
                                      vreinterpretq_s8_u8(vshrq_n_u8(b31, 4)), ah1);
            int32x4_t vsc0 = ampk_dp_s32x4_regs((int32_t)(sc0 & 0xFFu), (int32_t)(sc1 & 0xFFu),
                                                (int32_t)(sc2 & 0xFFu), (int32_t)(sc3 & 0xFFu));
            int32x4_t vsc1 = ampk_dp_s32x4_regs((int32_t)((sc0 >> 8) & 0xFFu), (int32_t)((sc1 >> 8) & 0xFFu),
                                                (int32_t)((sc2 >> 8) & 0xFFu), (int32_t)((sc3 >> 8) & 0xFFu));
            sc0 >>= 16; sc1 >>= 16; sc2 >>= 16; sc3 >>= 16;
            vss = vmlaq_s32(vss, ampk_neon_hsum4_s32(dl0, dl1, dl2, dl3), vsc0);
            vss = vmlaq_s32(vss, ampk_neon_hsum4_s32(dh0, dh1, dh2, dh3), vsc1);
        }
        float32x4_t vdw = ampk_dp_f16x4_regs(ampk_load_u16(h0), ampk_load_u16(h1), ampk_load_u16(h2), ampk_load_u16(h3));
        float32x4_t vdm = ampk_dp_f16x4_regs(ampk_load_u16(h0 + 2u), ampk_load_u16(h1 + 2u), ampk_load_u16(h2 + 2u), ampk_load_u16(h3 + 2u));
        float da = ampk_bits_f32(ampk_load_u32(ab));
        float32x4_t vt = vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss), vmulq_n_f32(vdw, da)),
                                   vmulq_f32(vcvtq_f32_s32(vsm), vmulq_n_f32(vdm, da)));
        if (s & 1u) vo = vaddq_f32(vo, vt);
        else ve = vaddq_f32(ve, vt);
    }
    vst1q_f32(out, vaddq_f32(ve, vo));
}

/* Compact 4-row x 4-token DotProd fallback prefill (I8MM devices run ampk_dot_q4_k_4r_a8_256_i8mm). */
#if defined(__clang__)
__attribute__((noinline, minsize))
#else
__attribute__((noinline))
#endif
static void ampk_dp_q4k_4r_mt4(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                               const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                               const uint8_t *const *a_ptrs, size_t m4, size_t nb, float *out) {
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu);
    const int32x4_t z = vdupq_n_s32(0);
    for (size_t t0 = 0u; t0 < m4; t0 += 4u) {
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t ve[4] = {zf, zf, zf, zf}, vo[4] = {zf, zf, zf, zf};
        for (size_t s = 0; s < nb; s++) {
            size_t ao = s * AMPK_A8_256_BYTES;
            const uint8_t *abs[4] = {a_ptrs[t0] + ao, a_ptrs[t0 + 1u] + ao, a_ptrs[t0 + 2u] + ao, a_ptrs[t0 + 3u] + ao};
            const uint8_t *hs[4] = {hdr + s * h_stride, hdr + s * h_stride + h_row_stride,
                                    hdr + s * h_stride + 2u * h_row_stride, hdr + s * h_stride + 3u * h_row_stride};
            const uint8_t *qps[4] = {qs + s * q_stride, qs + s * q_stride + q_row_stride,
                                     qs + s * q_stride + 2u * q_row_stride, qs + s * q_stride + 3u * q_row_stride};
            uint64_t sc[4], mn[4];
            for (unsigned r = 0u; r < 4u; r++) ampk_dp_q4k_unpack_u64(hs[r] + 4u, &sc[r], &mn[r]);
            int32x4_t vss[4] = {z, z, z, z};
            for (unsigned p = 0u; p < 4u; p++) {
                unsigned po = 20u + p * 64u, qo = p * 32u;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                for (unsigned hi = 0u; hi < 2u; hi++) {
                    unsigned bo = po + hi * 32u;
                    int8x16_t w0[4], w1[4];
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                    for (unsigned r = 0u; r < 4u; r++) {
                        uint8x16_t b0 = vld1q_u8(qps[r] + qo), b1 = vld1q_u8(qps[r] + qo + 16u);
                        w0[r] = vreinterpretq_s8_u8(hi ? vshrq_n_u8(b0, 4) : vandq_u8(b0, low_mask));
                        w1[r] = vreinterpretq_s8_u8(hi ? vshrq_n_u8(b1, 4) : vandq_u8(b1, low_mask));
                    }
                    int32x4_t vsc = ampk_dp_s32x4_regs((int32_t)(sc[0] & 0xFFu), (int32_t)(sc[1] & 0xFFu),
                                                       (int32_t)(sc[2] & 0xFFu), (int32_t)(sc[3] & 0xFFu));
                    sc[0] >>= 8; sc[1] >>= 8; sc[2] >>= 8; sc[3] >>= 8;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                    for (unsigned tk = 0u; tk < 4u; tk++) {
                        int8x16_t a0 = vld1q_s8((const int8_t *)(abs[tk] + bo)), a1 = vld1q_s8((const int8_t *)(abs[tk] + bo + 16u));
                        vss[tk] = vmlaq_s32(vss[tk], ampk_neon_hsum4_s32(
                                vdotq_s32(vdotq_s32(z, w0[0], a0), w1[0], a1), vdotq_s32(vdotq_s32(z, w0[1], a0), w1[1], a1),
                                vdotq_s32(vdotq_s32(z, w0[2], a0), w1[2], a1), vdotq_s32(vdotq_s32(z, w0[3], a0), w1[3], a1)), vsc);
                    }
                }
            }
            float32x4_t vdw = ampk_dp_f16x4_regs(ampk_load_u16(hs[0]), ampk_load_u16(hs[1]), ampk_load_u16(hs[2]), ampk_load_u16(hs[3]));
            float32x4_t vdm = ampk_dp_f16x4_regs(ampk_load_u16(hs[0] + 2u), ampk_load_u16(hs[1] + 2u), ampk_load_u16(hs[2] + 2u), ampk_load_u16(hs[3] + 2u));
            float32x4_t *dst_acc = (s & 1u) ? vo : ve;
            for (unsigned tk = 0u; tk < 4u; tk++) {
                int16x8_t bs = vld1q_s16((const int16_t *)(abs[tk] + 4u));
                int32x4_t mp[4];
                for (unsigned r = 0u; r < 4u; r++) mp[r] = ampk_dp_q4k_mprod_u64(mn[r], bs);
                int32x4_t vsm = ampk_neon_hsum4_s32(mp[0], mp[1], mp[2], mp[3]);
                float da = ampk_bits_f32(ampk_load_u32(abs[tk]));
                float32x4_t vt = vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss[tk]), vmulq_n_f32(vdw, da)),
                                           vmulq_f32(vcvtq_f32_s32(vsm), vmulq_n_f32(vdm, da)));
                dst_acc[tk] = vaddq_f32(dst_acc[tk], vt);
            }
        }
        for (unsigned tk = 0u; tk < 4u; tk++) vst1q_f32(out + (t0 + tk) * 4u, vaddq_f32(ve[tk], vo[tk]));
    }
}

void ampk_dot_q4_k_4r_a8_256_dotprod(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                     const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                     const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) {
        for (size_t i = 0; i < m * 4u; i++) out[i] = 0.0f;
        return;
    }
    size_t m4 = m & ~(size_t)3u;
    if (m4 > 0u) ampk_dp_q4k_4r_mt4(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, a_ptrs, m4, nb, out);
    for (size_t t0 = m4; t0 < m; t0++) {
        ampk_dp_q4k_4r_tok1(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, a_ptrs[t0], nb, out + t0 * 4u);
    }
}

/* Zero-stack 4-row x 1-token Q6_K DotProd decode kernel (full -O2 register-resident, 0 spills). */
static void ampk_dp_q6k_4r_tok1(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                const uint8_t *a, size_t nb, float out[4]) {
    const uint8x16_t m0f = vdupq_n_u8(0x0Fu), m03 = vdupq_n_u8(0x03u);
    const int8x16_t c32 = vdupq_n_s8(32);
    const int32x4_t z = vdupq_n_s32(0);
    float32x4_t ve = vdupq_n_f32(0.0f), vo = vdupq_n_f32(0.0f);
    for (size_t s = 0; s < nb; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES;
        const uint8_t *h0 = hdr + s * h_stride, *h1 = h0 + h_row_stride;
        const uint8_t *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
        const uint8_t *q0 = qs + s * q_stride, *q1 = q0 + q_row_stride;
        const uint8_t *q2 = q1 + q_row_stride, *q3 = q2 + q_row_stride;
        int32x4_t vs0 = z, vs1 = z, vs2 = z, vs3 = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (unsigned half = 0u; half < 2u; half++) {
            int8x8_t sc80 = vld1_s8((const int8_t *)(h0 + half * 8u)), sc81 = vld1_s8((const int8_t *)(h1 + half * 8u));
            int8x8_t sc82 = vld1_s8((const int8_t *)(h2 + half * 8u)), sc83 = vld1_s8((const int8_t *)(h3 + half * 8u));
            int32x4_t se0 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp1_s8(sc80, sc80)))), so0 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp2_s8(sc80, sc80))));
            int32x4_t se1 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp1_s8(sc81, sc81)))), so1 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp2_s8(sc81, sc81))));
            int32x4_t se2 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp1_s8(sc82, sc82)))), so2 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp2_s8(sc82, sc82))));
            int32x4_t se3 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp1_s8(sc83, sc83)))), so3 = vmovl_s16(vget_low_s16(vmovl_s8(vuzp2_s8(sc83, sc83))));
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (unsigned is = 0u; is < 2u; is++) {
                unsigned o = is * 16u;
                const uint8_t *aq = ab + 20u + half * 128u + o;
                int8x16_t aq0 = vld1q_s8((const int8_t *)(aq)), aq1 = vld1q_s8((const int8_t *)(aq + 32u));
                int8x16_t aq2 = vld1q_s8((const int8_t *)(aq + 64u)), aq3 = vld1q_s8((const int8_t *)(aq + 96u));
#define AMPK_DP_Q6R(QP, VS, SC) do { \
    const uint8_t *ql_ = (QP) + half * 64u + o, *qh_ = (QP) + 128u + half * 32u + o; \
    uint8x16_t ql0_ = vld1q_u8(ql_), ql1_ = vld1q_u8(ql_ + 32u), qh0_ = vld1q_u8(qh_); \
    int8x16_t r1_ = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(vandq_u8(ql0_, m0f), vshlq_n_u8(vandq_u8(qh0_, m03), 4))), c32); \
    int8x16_t r2_ = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(vandq_u8(ql1_, m0f), vshlq_n_u8(vandq_u8(vshrq_n_u8(qh0_, 2), m03), 4))), c32); \
    int8x16_t r3_ = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(vshrq_n_u8(ql0_, 4), vshlq_n_u8(vandq_u8(vshrq_n_u8(qh0_, 4), m03), 4))), c32); \
    int8x16_t r4_ = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(vshrq_n_u8(ql1_, 4), vshlq_n_u8(vshrq_n_u8(qh0_, 6), 4))), c32); \
    (VS) = vmlaq_s32((VS), (SC), ampk_neon_hsum4_s32(vdotq_s32(z, r1_, aq0), vdotq_s32(z, r2_, aq1), \
                                                     vdotq_s32(z, r3_, aq2), vdotq_s32(z, r4_, aq3))); \
} while (0)
                AMPK_DP_Q6R(q0, vs0, is ? so0 : se0);
                AMPK_DP_Q6R(q1, vs1, is ? so1 : se1);
                AMPK_DP_Q6R(q2, vs2, is ? so2 : se2);
                AMPK_DP_Q6R(q3, vs3, is ? so3 : se3);
#undef AMPK_DP_Q6R
            }
        }
        float32x4_t vdw = ampk_dp_f16x4_regs(ampk_load_u16(h0 + 16u), ampk_load_u16(h1 + 16u),
                                             ampk_load_u16(h2 + 16u), ampk_load_u16(h3 + 16u));
        float da = ampk_bits_f32(ampk_load_u32(ab));
        float32x4_t vt = vmulq_f32(vcvtq_f32_s32(ampk_neon_hsum4_s32(vs0, vs1, vs2, vs3)), vmulq_n_f32(vdw, da));
        if (s & 1u) vo = vaddq_f32(vo, vt);
        else ve = vaddq_f32(ve, vt);
    }
    vst1q_f32(out, vaddq_f32(ve, vo));
}

void ampk_dot_q6_k_4r_a8_256_dotprod(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                     const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                     const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) {
        for (size_t i = 0; i < m * 4u; i++) out[i] = 0.0f;
        return;
    }
    for (size_t t0 = 0u; t0 < m; t0++) {
        ampk_dp_q6k_4r_tok1(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, a_ptrs[t0], nb, out + t0 * 4u);
    }
}
#endif /* AMPK_NEON_DOTPROD */

#endif /* AMPK_NEON_IMPL_H */
