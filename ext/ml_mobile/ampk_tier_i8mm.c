/* AMPK I8MM tier: ARMv8.2-A smmla 8x4 prefill & 8x1 decode kernels over Layout 2 (R=8, C=8) for Q8_0
 * and XOR-0x88 Q4_0, plus 4x4 smmla prefill kernels for Q4_K and Q6_K (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 4.3, 7.1, 8.1 and 8.2). Built with -march=armv8.2-a+dotprod+i8mm; dispatch selects it only
 * when the CPU reports BOTH DotProd and I8MM. */
#include "ampk_kernels.h"

#if defined(__aarch64__)
#if !defined(__ARM_FEATURE_DOTPROD) || !defined(__ARM_FEATURE_MATMUL_INT8)
#error "ampk_tier_i8mm.c needs -march=armv8.2-a+dotprod+i8mm"
#endif

#include <arm_neon.h>

#include "ampk_neon_f16.h"

/* Add 4 rows of one token's smmla int32 sums into float32x4 accumulator (zero FMA, exact >> 4 for Q4_0). */
static inline __attribute__((always_inline))
float32x4_t i8mm_add_vec4(float32x4_t acc, int32x4_t sums, float32x4_t dw, float da, int shift4) {
    if (shift4) sums = vshrq_n_s32(sums, 4);
    return vaddq_f32(acc, vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(dw, da)));
}

/* Zip two 16-byte signed vectors into two 2x8 I8MM matrices: lo=[a[0..7],b[0..7]], hi=[a[8..15],b[8..15]]. */
static inline __attribute__((always_inline))
void i8mm_zip_2x8(int8x16_t a, int8x16_t b, int8x16_t *lo, int8x16_t *hi) {
    int64x2_t a64 = vreinterpretq_s64_s8(a), b64 = vreinterpretq_s64_s8(b);
    *lo = vreinterpretq_s8_s64(vzip1q_s64(a64, b64));
    *hi = vreinterpretq_s8_s64(vzip2q_s64(a64, b64));
}

/* Pack 4 uint16 f16 values into float32x4_t purely in registers (zero stack store-to-load stall). */
static inline __attribute__((always_inline))
float32x4_t i8mm_f16x4_regs(uint16_t h0, uint16_t h1, uint16_t h2, uint16_t h3) {
    uint64_t pk = (uint64_t)h0 | ((uint64_t)h1 << 16) | ((uint64_t)h2 << 32) | ((uint64_t)h3 << 48);
    return vcvt_f32_f16(vreinterpret_f16_u64(vcreate_u64(pk)));
}

/* Pack 4 int32 lanes into int32x4_t purely in registers (zero stack store-to-load stall). */
static inline __attribute__((always_inline))
int32x4_t i8mm_s32x4_regs(int32_t a, int32_t b, int32_t c, int32_t d) {
    uint64_t lo = (uint64_t)(uint32_t)a | ((uint64_t)(uint32_t)b << 32);
    uint64_t hi = (uint64_t)(uint32_t)c | ((uint64_t)(uint32_t)d << 32);
    return vreinterpretq_s32_u64(vcombine_u64(vcreate_u64(lo), vcreate_u64(hi)));
}

/* One 64-byte Layout-2 Q8_0 chunk across 8 rows x 4 tokens (8 smmla). */
static inline __attribute__((always_inline))
void i8mm_q8_chunk4(const uint8_t *wc, int8x16_t av0, int8x16_t av1,
                    int32x4_t *a00, int32x4_t *a10, int32x4_t *a20, int32x4_t *a30,
                    int32x4_t *a01, int32x4_t *a11, int32x4_t *a21, int32x4_t *a31) {
    int8x16_t w0 = vld1q_s8((const int8_t *)(wc + 0u));
    int8x16_t w1 = vld1q_s8((const int8_t *)(wc + 16u));
    int8x16_t w2 = vld1q_s8((const int8_t *)(wc + 32u));
    int8x16_t w3 = vld1q_s8((const int8_t *)(wc + 48u));
    *a00 = vmmlaq_s32(*a00, w0, av0); *a10 = vmmlaq_s32(*a10, w1, av0);
    *a20 = vmmlaq_s32(*a20, w2, av0); *a30 = vmmlaq_s32(*a30, w3, av0);
    *a01 = vmmlaq_s32(*a01, w0, av1); *a11 = vmmlaq_s32(*a11, w1, av1);
    *a21 = vmmlaq_s32(*a21, w2, av1); *a31 = vmmlaq_s32(*a31, w3, av1);
}

/* Single-token Q8_0 Layout-2 block (2x 128-bit act loads, unrolled 16 smmla, zero spills). */
static inline __attribute__((always_inline))
void i8mm_q8_block1(float32x4_t *alo, float32x4_t *ahi,
                    const uint8_t *wb, const uint8_t *ws_b, const uint8_t *ab) {
    int32x4_t z = vdupq_n_s32(0);
    int64x2_t x01 = vld1q_s64((const int64_t *)(const void *)(ab + 4u));
    int64x2_t x23 = vld1q_s64((const int64_t *)(const void *)(ab + 20u));
    int8x16_t av0 = vreinterpretq_s8_s64(vdupq_laneq_s64(x01, 0));
    int8x16_t av1 = vreinterpretq_s8_s64(vdupq_laneq_s64(x01, 1));
    int8x16_t av2 = vreinterpretq_s8_s64(vdupq_laneq_s64(x23, 0));
    int8x16_t av3 = vreinterpretq_s8_s64(vdupq_laneq_s64(x23, 1));
    int32x4_t a0 = vmmlaq_s32(z,  vld1q_s8((const int8_t *)(wb + 0u)),   av0);
    int32x4_t a1 = vmmlaq_s32(z,  vld1q_s8((const int8_t *)(wb + 16u)),  av0);
    int32x4_t a2 = vmmlaq_s32(z,  vld1q_s8((const int8_t *)(wb + 32u)),  av0);
    int32x4_t a3 = vmmlaq_s32(z,  vld1q_s8((const int8_t *)(wb + 48u)),  av0);
    a0 = vmmlaq_s32(a0, vld1q_s8((const int8_t *)(wb + 64u)),  av1);
    a1 = vmmlaq_s32(a1, vld1q_s8((const int8_t *)(wb + 80u)),  av1);
    a2 = vmmlaq_s32(a2, vld1q_s8((const int8_t *)(wb + 96u)),  av1);
    a3 = vmmlaq_s32(a3, vld1q_s8((const int8_t *)(wb + 112u)), av1);
    a0 = vmmlaq_s32(a0, vld1q_s8((const int8_t *)(wb + 128u)), av2);
    a1 = vmmlaq_s32(a1, vld1q_s8((const int8_t *)(wb + 144u)), av2);
    a2 = vmmlaq_s32(a2, vld1q_s8((const int8_t *)(wb + 160u)), av2);
    a3 = vmmlaq_s32(a3, vld1q_s8((const int8_t *)(wb + 176u)), av2);
    a0 = vmmlaq_s32(a0, vld1q_s8((const int8_t *)(wb + 192u)), av3);
    a1 = vmmlaq_s32(a1, vld1q_s8((const int8_t *)(wb + 208u)), av3);
    a2 = vmmlaq_s32(a2, vld1q_s8((const int8_t *)(wb + 224u)), av3);
    a3 = vmmlaq_s32(a3, vld1q_s8((const int8_t *)(wb + 240u)), av3);
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    *alo = i8mm_add_vec4(*alo, vuzp1q_s32(a0, a1), ampk_neon_f16x4_to_f32x4(ws_b), da, 0);
    *ahi = i8mm_add_vec4(*ahi, vuzp1q_s32(a2, a3), ampk_neon_f16x4_to_f32x4(ws_b + 8u), da, 0);
}

/* Full 4-token Q8_0 Layout-2 block (8x 128-bit act loads + zip, 32 straight-line smmla, 0 spills). */
static inline __attribute__((always_inline))
void i8mm_q8_block4_full(float32x4_t *e_lo0, float32x4_t *e_lo1, float32x4_t *e_lo2, float32x4_t *e_lo3,
                         float32x4_t *e_hi0, float32x4_t *e_hi1, float32x4_t *e_hi2, float32x4_t *e_hi3,
                         float32x4_t *o_lo0, float32x4_t *o_lo1, float32x4_t *o_lo2, float32x4_t *o_lo3,
                         float32x4_t *o_hi0, float32x4_t *o_hi1, float32x4_t *o_hi2, float32x4_t *o_hi3,
                         const uint8_t *wb, const uint8_t *ws_b,
                         const uint8_t *ab0, const uint8_t *ab1, const uint8_t *ab2, const uint8_t *ab3,
                         size_t odd) {
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t a00 = z, a10 = z, a20 = z, a30 = z;
    int32x4_t a01 = z, a11 = z, a21 = z, a31 = z;
    int8x16_t av0a, av0b, av1a, av1b;
    i8mm_zip_2x8(vld1q_s8((const int8_t *)(ab0 + 4u)),  vld1q_s8((const int8_t *)(ab1 + 4u)),  &av0a, &av0b);
    i8mm_zip_2x8(vld1q_s8((const int8_t *)(ab2 + 4u)),  vld1q_s8((const int8_t *)(ab3 + 4u)),  &av1a, &av1b);
    i8mm_q8_chunk4(wb + 0u,   av0a, av1a, &a00, &a10, &a20, &a30, &a01, &a11, &a21, &a31);
    i8mm_q8_chunk4(wb + 64u,  av0b, av1b, &a00, &a10, &a20, &a30, &a01, &a11, &a21, &a31);
    i8mm_zip_2x8(vld1q_s8((const int8_t *)(ab0 + 20u)), vld1q_s8((const int8_t *)(ab1 + 20u)), &av0a, &av0b);
    i8mm_zip_2x8(vld1q_s8((const int8_t *)(ab2 + 20u)), vld1q_s8((const int8_t *)(ab3 + 20u)), &av1a, &av1b);
    i8mm_q8_chunk4(wb + 128u, av0a, av1a, &a00, &a10, &a20, &a30, &a01, &a11, &a21, &a31);
    i8mm_q8_chunk4(wb + 192u, av0b, av1b, &a00, &a10, &a20, &a30, &a01, &a11, &a21, &a31);
    float32x4_t dw_lo = ampk_neon_f16x4_to_f32x4(ws_b);
    float32x4_t dw_hi = ampk_neon_f16x4_to_f32x4(ws_b + 8u);
    float da0 = ampk_neon_f16_to_f32(ampk_load_u16(ab0)), da1 = ampk_neon_f16_to_f32(ampk_load_u16(ab1));
    float da2 = ampk_neon_f16_to_f32(ampk_load_u16(ab2)), da3 = ampk_neon_f16_to_f32(ampk_load_u16(ab3));
    if (odd) {
        *o_lo0 = i8mm_add_vec4(*o_lo0, vuzp1q_s32(a00, a10), dw_lo, da0, 0);
        *o_hi0 = i8mm_add_vec4(*o_hi0, vuzp1q_s32(a20, a30), dw_hi, da0, 0);
        *o_lo1 = i8mm_add_vec4(*o_lo1, vuzp2q_s32(a00, a10), dw_lo, da1, 0);
        *o_hi1 = i8mm_add_vec4(*o_hi1, vuzp2q_s32(a20, a30), dw_hi, da1, 0);
        *o_lo2 = i8mm_add_vec4(*o_lo2, vuzp1q_s32(a01, a11), dw_lo, da2, 0);
        *o_hi2 = i8mm_add_vec4(*o_hi2, vuzp1q_s32(a21, a31), dw_hi, da2, 0);
        *o_lo3 = i8mm_add_vec4(*o_lo3, vuzp2q_s32(a01, a11), dw_lo, da3, 0);
        *o_hi3 = i8mm_add_vec4(*o_hi3, vuzp2q_s32(a21, a31), dw_hi, da3, 0);
    } else {
        *e_lo0 = i8mm_add_vec4(*e_lo0, vuzp1q_s32(a00, a10), dw_lo, da0, 0);
        *e_hi0 = i8mm_add_vec4(*e_hi0, vuzp1q_s32(a20, a30), dw_hi, da0, 0);
        *e_lo1 = i8mm_add_vec4(*e_lo1, vuzp2q_s32(a00, a10), dw_lo, da1, 0);
        *e_hi1 = i8mm_add_vec4(*e_hi1, vuzp2q_s32(a20, a30), dw_hi, da1, 0);
        *e_lo2 = i8mm_add_vec4(*e_lo2, vuzp1q_s32(a01, a11), dw_lo, da2, 0);
        *e_hi2 = i8mm_add_vec4(*e_hi2, vuzp1q_s32(a21, a31), dw_hi, da2, 0);
        *e_lo3 = i8mm_add_vec4(*e_lo3, vuzp2q_s32(a01, a11), dw_lo, da3, 0);
        *e_hi3 = i8mm_add_vec4(*e_hi3, vuzp2q_s32(a21, a31), dw_hi, da3, 0);
    }
}

void ampk_dot_q8_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) {
        for (size_t i = 0; i < m * 8u; i++) out[i] = 0.0f;
        return;
    }
    size_t t0 = 0u;
    for (; t0 + 4u <= m; t0 += 4u) {
        const uint8_t *ap0 = a_ptrs[t0], *ap1 = a_ptrs[t0 + 1u], *ap2 = a_ptrs[t0 + 2u], *ap3 = a_ptrs[t0 + 3u];
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e_lo0 = zf, e_lo1 = zf, e_lo2 = zf, e_lo3 = zf;
        float32x4_t e_hi0 = zf, e_hi1 = zf, e_hi2 = zf, e_hi3 = zf;
        float32x4_t o_lo0 = zf, o_lo1 = zf, o_lo2 = zf, o_lo3 = zf;
        float32x4_t o_hi0 = zf, o_hi1 = zf, o_hi2 = zf, o_hi3 = zf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t b = 0u; b < nb; b++) {
            size_t ao = b * AMPK_A8_32_BYTES;
            i8mm_q8_block4_full(&e_lo0, &e_lo1, &e_lo2, &e_lo3, &e_hi0, &e_hi1, &e_hi2, &e_hi3,
                                &o_lo0, &o_lo1, &o_lo2, &o_lo3, &o_hi0, &o_hi1, &o_hi2, &o_hi3,
                                wq + b * 256u, ws + b * 16u, ap0 + ao, ap1 + ao, ap2 + ao, ap3 + ao, b & 1u);
        }
        float *dst = out + t0 * 8u;
        vst1q_f32(dst + 0u, vaddq_f32(e_lo0, o_lo0)); vst1q_f32(dst + 4u, vaddq_f32(e_hi0, o_hi0));
        vst1q_f32(dst + 8u, vaddq_f32(e_lo1, o_lo1)); vst1q_f32(dst + 12u, vaddq_f32(e_hi1, o_hi1));
        vst1q_f32(dst + 16u, vaddq_f32(e_lo2, o_lo2)); vst1q_f32(dst + 20u, vaddq_f32(e_hi2, o_hi2));
        vst1q_f32(dst + 24u, vaddq_f32(e_lo3, o_lo3)); vst1q_f32(dst + 28u, vaddq_f32(e_hi3, o_hi3));
    }
    for (; t0 < m; t0++) {
        const uint8_t *ap = a_ptrs[t0];
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t e_lo = zf, e_hi = zf, o_lo = zf, o_hi = zf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
        for (size_t b = 0u; b < nb; b++) {
            if (b + 2u < nb) __builtin_prefetch(wq + (b + 2u) * 256u, 0, 0);
            float32x4_t tlo = zf, thi = zf;
            i8mm_q8_block1(&tlo, &thi, wq + b * 256u, ws + b * 16u, ap + b * AMPK_A8_32_BYTES);
            if (b & 1u) { o_lo = vaddq_f32(o_lo, tlo); o_hi = vaddq_f32(o_hi, thi); }
            else { e_lo = vaddq_f32(e_lo, tlo); e_hi = vaddq_f32(e_hi, thi); }
        }
        vst1q_f32(out + t0 * 8u, vaddq_f32(e_lo, o_lo));
        vst1q_f32(out + t0 * 8u + 4u, vaddq_f32(e_hi, o_hi));
    }
}

#if defined(__clang__)
__attribute__((minsize))
#endif
void ampk_dot_q4_0_l2_a8_32_i8mm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) { for (size_t i = 0; i < m * 8u; i++) out[i] = 0.0f; return; }
    const uint8x16_t hi_mask = vdupq_n_u8(0xF0u);
    for (size_t t0 = 0u; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        const uint8_t *aps[4] = {a_ptrs[t0], (mt > 1u) ? a_ptrs[t0 + 1u] : a_ptrs[t0],
                                 (mt > 2u) ? a_ptrs[t0 + 2u] : a_ptrs[t0], (mt > 3u) ? a_ptrs[t0 + 3u] : a_ptrs[t0]};
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t elo[4] = {zf, zf, zf, zf}, ehi[4] = {zf, zf, zf, zf};
        float32x4_t olo[4] = {zf, zf, zf, zf}, ohi[4] = {zf, zf, zf, zf};
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * 128u, *ws_b = ws + b * 16u;
            size_t ao = b * AMPK_A8_32_BYTES;
            int32x4_t z = vdupq_n_s32(0), a[2][4] = {{z, z, z, z}, {z, z, z, z}};
            int8x16_t al[2][2], ah[2][2];
            for (size_t p = 0u; p < (mt > 2u ? 2u : 1u); p++) {
                i8mm_zip_2x8(vld1q_s8((const int8_t *)(aps[2u * p] + ao + 4u)),
                             vld1q_s8((const int8_t *)(aps[2u * p + 1u] + ao + 4u)), &al[p][0], &al[p][1]);
                i8mm_zip_2x8(vld1q_s8((const int8_t *)(aps[2u * p] + ao + 20u)),
                             vld1q_s8((const int8_t *)(aps[2u * p + 1u] + ao + 20u)), &ah[p][0], &ah[p][1]);
            }
            for (size_t c = 0u; c < 2u; c++) {
                for (size_t r = 0u; r < 4u; r++) {
                    uint8x16_t pv = vld1q_u8(wb + c * 64u + r * 16u);
                    int8x16_t wl = vreinterpretq_s8_u8(vshlq_n_u8(pv, 4)), wh = vreinterpretq_s8_u8(vandq_u8(pv, hi_mask));
                    a[0][r] = vmmlaq_s32(vmmlaq_s32(a[0][r], wl, al[0][c]), wh, ah[0][c]);
                    if (mt > 2u) a[1][r] = vmmlaq_s32(vmmlaq_s32(a[1][r], wl, al[1][c]), wh, ah[1][c]);
                }
            }
            float32x4_t dw_lo = ampk_neon_f16x4_to_f32x4(ws_b), dw_hi = ampk_neon_f16x4_to_f32x4(ws_b + 8u);
            float32x4_t *dlo = (b & 1u) ? olo : elo, *dhi = (b & 1u) ? ohi : ehi;
            for (size_t tk = 0u; tk < mt; tk++) {
                size_t p = tk >> 1;
                float da = ampk_neon_f16_to_f32(ampk_load_u16(aps[tk] + ao));
                int32x4_t slo = (tk & 1u) ? vuzp2q_s32(a[p][0], a[p][1]) : vuzp1q_s32(a[p][0], a[p][1]);
                int32x4_t shi = (tk & 1u) ? vuzp2q_s32(a[p][2], a[p][3]) : vuzp1q_s32(a[p][2], a[p][3]);
                dlo[tk] = i8mm_add_vec4(dlo[tk], slo, dw_lo, da, 1);
                dhi[tk] = i8mm_add_vec4(dhi[tk], shi, dw_hi, da, 1);
            }
        }
        for (size_t tk = 0u; tk < mt; tk++) {
            vst1q_f32(out + (t0 + tk) * 8u, vaddq_f32(elo[tk], olo[tk]));
            vst1q_f32(out + (t0 + tk) * 8u + 4u, vaddq_f32(ehi[tk], ohi[tk]));
        }
    }
}

/* Register-only 64-bit unpack of Q4_K 8 scales and 8 mins (zero stack arrays). */
static inline void i8mm_q4k_unpack_u64(const uint8_t *sc12, uint64_t *osc, uint64_t *omn) {
    uint32_t u0 = ampk_load_u32(sc12), u1 = ampk_load_u32(sc12 + 4u), u2 = ampk_load_u32(sc12 + 8u);
    *osc = (uint64_t)(u0 & 0x3F3F3F3Fu) | ((uint64_t)((u2 & 0x0F0F0F0Fu) | ((u0 >> 2) & 0x30303030u)) << 32);
    *omn = (uint64_t)(u1 & 0x3F3F3F3Fu) | ((uint64_t)(((u2 >> 4) & 0x0F0F0F0Fu) | ((u1 >> 2) & 0x30303030u)) << 32);
}

static inline int32x4_t i8mm_hsum4(int32x4_t s0, int32x4_t s1, int32x4_t s2, int32x4_t s3) {
    return vpaddq_s32(vpaddq_s32(s0, s1), vpaddq_s32(s2, s3));
}

/* Shared 16-byte 4-row x 4-token smmla kernel (reuses w pair regs across r01/r23 -> 0 spills). */
static inline __attribute__((always_inline))
void i8mm_4x4_16b_acc(int8x16_t w0, int8x16_t w1, int8x16_t w2, int8x16_t w3,
                      const uint8_t *ab0, const uint8_t *ab1, const uint8_t *ab2, const uint8_t *ab3,
                      unsigned qoff, int32x4_t *m01_0, int32x4_t *m23_0,
                      int32x4_t *m01_1, int32x4_t *m23_1) {
    int8x16_t a01_0, a01_1, a23_0, a23_1, w_0, w_1;
    i8mm_zip_2x8(vld1q_s8((const int8_t *)(ab0 + qoff)), vld1q_s8((const int8_t *)(ab1 + qoff)), &a01_0, &a01_1);
    i8mm_zip_2x8(vld1q_s8((const int8_t *)(ab2 + qoff)), vld1q_s8((const int8_t *)(ab3 + qoff)), &a23_0, &a23_1);
    i8mm_zip_2x8(w0, w1, &w_0, &w_1);
    *m01_0 = vmmlaq_s32(vmmlaq_s32(*m01_0, w_0, a01_0), w_1, a01_1);
    *m01_1 = vmmlaq_s32(vmmlaq_s32(*m01_1, w_0, a23_0), w_1, a23_1);
    i8mm_zip_2x8(w2, w3, &w_0, &w_1);
    *m23_0 = vmmlaq_s32(vmmlaq_s32(*m23_0, w_0, a01_0), w_1, a01_1);
    *m23_1 = vmmlaq_s32(vmmlaq_s32(*m23_1, w_0, a23_0), w_1, a23_1);
}

/* Compute one token's 4-row Q4_K float32x4 term (pure ISO C11 inline, 0 spills). */
static inline __attribute__((always_inline))
float32x4_t i8mm_q4k_term(int16x8_t vm0, int16x8_t vm1, int16x8_t vm2, int16x8_t vm3,
                          float32x4_t vdw, float32x4_t vdm, int32x4_t vss, const uint8_t *ab) {
    int16x8_t bs = vld1q_s16((const int16_t *)(ab + 4u));
    int32x4_t vsm = i8mm_hsum4(vmlal_s16(vmull_s16(vget_low_s16(vm0), vget_low_s16(bs)), vget_high_s16(vm0), vget_high_s16(bs)),
                               vmlal_s16(vmull_s16(vget_low_s16(vm1), vget_low_s16(bs)), vget_high_s16(vm1), vget_high_s16(bs)),
                               vmlal_s16(vmull_s16(vget_low_s16(vm2), vget_low_s16(bs)), vget_high_s16(vm2), vget_high_s16(bs)),
                               vmlal_s16(vmull_s16(vget_low_s16(vm3), vget_low_s16(bs)), vget_high_s16(vm3), vget_high_s16(bs)));
    float da = ampk_bits_f32(ampk_load_u32(ab));
    return vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss), vmulq_n_f32(vdw, da)),
                     vmulq_f32(vcvtq_f32_s32(vsm), vmulq_n_f32(vdm, da)));
}

/* 4-row x 4-token Q4_K I8MM smmla GEMM: L1-hot e_buf/o_buf frees 8 NEON regs so the 128-smmla inner p loop
 * has 0 spills and loads each weight byte once for both lo and hi nibbles (0-ULP; tail/decode -> 4x1 DotProd). */
void ampk_dot_q4_k_4r_a8_256_i8mm(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                  const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                  const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) {
        for (size_t i = 0; i < m * 4u; i++) out[i] = 0.0f;
        return;
    }
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu);
    const int32x4_t z = vdupq_n_s32(0);
    size_t t0 = 0u;
    for (; t0 + 4u <= m; t0 += 4u) {
        const uint8_t *a0 = a_ptrs[t0], *a1 = a_ptrs[t0 + 1u], *a2 = a_ptrs[t0 + 2u], *a3 = a_ptrs[t0 + 3u];
        float e_buf[4][4], o_buf[4][4];
        AMPK_MEMSET(e_buf, 0, sizeof(e_buf));
        AMPK_MEMSET(o_buf, 0, sizeof(o_buf));
        for (size_t s = 0u; s < nb; s++) {
            size_t ao = s * AMPK_A8_256_BYTES;
            const uint8_t *abs[4] = {a0 + ao, a1 + ao, a2 + ao, a3 + ao};
            const uint8_t *ab0 = abs[0], *ab1 = abs[1], *ab2 = abs[2], *ab3 = abs[3];
            const uint8_t *hs[4] = {hdr + s * h_stride, hdr + s * h_stride + h_row_stride,
                                    hdr + s * h_stride + 2u * h_row_stride, hdr + s * h_stride + 3u * h_row_stride};
            const uint8_t *qps[4] = {qs + s * q_stride, qs + s * q_stride + q_row_stride,
                                     qs + s * q_stride + 2u * q_row_stride, qs + s * q_stride + 3u * q_row_stride};
            uint64_t sc[4], mn[4];
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (unsigned r = 0u; r < 4u; r++) i8mm_q4k_unpack_u64(hs[r] + 4u, &sc[r], &mn[r]);
            int32x4_t vss0 = z, vss1 = z, vss2 = z, vss3 = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (unsigned p = 0u; p < 4u; p++) {
                unsigned po = 20u + p * 64u, qo = p * 32u;
                uint8x16_t r0a = vld1q_u8(qps[0] + qo), r1a = vld1q_u8(qps[1] + qo);
                uint8x16_t r2a = vld1q_u8(qps[2] + qo), r3a = vld1q_u8(qps[3] + qo);
                uint8x16_t r0b = vld1q_u8(qps[0] + qo + 16u), r1b = vld1q_u8(qps[1] + qo + 16u);
                uint8x16_t r2b = vld1q_u8(qps[2] + qo + 16u), r3b = vld1q_u8(qps[3] + qo + 16u);
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                for (unsigned hi = 0u; hi < 2u; hi++) {
                    int32x4_t m01_0 = z, m23_0 = z, m01_1 = z, m23_1 = z;
                    unsigned base = po + hi * 32u;
                    i8mm_4x4_16b_acc(vreinterpretq_s8_u8(hi ? vshrq_n_u8(r0a, 4) : vandq_u8(r0a, low_mask)),
                                     vreinterpretq_s8_u8(hi ? vshrq_n_u8(r1a, 4) : vandq_u8(r1a, low_mask)),
                                     vreinterpretq_s8_u8(hi ? vshrq_n_u8(r2a, 4) : vandq_u8(r2a, low_mask)),
                                     vreinterpretq_s8_u8(hi ? vshrq_n_u8(r3a, 4) : vandq_u8(r3a, low_mask)),
                                     ab0, ab1, ab2, ab3, base, &m01_0, &m23_0, &m01_1, &m23_1);
                    i8mm_4x4_16b_acc(vreinterpretq_s8_u8(hi ? vshrq_n_u8(r0b, 4) : vandq_u8(r0b, low_mask)),
                                     vreinterpretq_s8_u8(hi ? vshrq_n_u8(r1b, 4) : vandq_u8(r1b, low_mask)),
                                     vreinterpretq_s8_u8(hi ? vshrq_n_u8(r2b, 4) : vandq_u8(r2b, low_mask)),
                                     vreinterpretq_s8_u8(hi ? vshrq_n_u8(r3b, 4) : vandq_u8(r3b, low_mask)),
                                     ab0, ab1, ab2, ab3, base + 16u, &m01_0, &m23_0, &m01_1, &m23_1);
                    int32x4_t vsc = i8mm_s32x4_regs((int32_t)(sc[0] & 0xFFu), (int32_t)(sc[1] & 0xFFu),
                                                    (int32_t)(sc[2] & 0xFFu), (int32_t)(sc[3] & 0xFFu));
                    sc[0] >>= 8; sc[1] >>= 8; sc[2] >>= 8; sc[3] >>= 8;
                    vss0 = vmlaq_s32(vss0, vuzp1q_s32(m01_0, m23_0), vsc);
                    vss1 = vmlaq_s32(vss1, vuzp2q_s32(m01_0, m23_0), vsc);
                    vss2 = vmlaq_s32(vss2, vuzp1q_s32(m01_1, m23_1), vsc);
                    vss3 = vmlaq_s32(vss3, vuzp2q_s32(m01_1, m23_1), vsc);
                }
            }
            float32x4_t vdw = i8mm_f16x4_regs(ampk_load_u16(hs[0]), ampk_load_u16(hs[1]), ampk_load_u16(hs[2]), ampk_load_u16(hs[3]));
            float32x4_t vdm = i8mm_f16x4_regs(ampk_load_u16(hs[0] + 2u), ampk_load_u16(hs[1] + 2u), ampk_load_u16(hs[2] + 2u), ampk_load_u16(hs[3] + 2u));
            int16x8_t vm0 = vreinterpretq_s16_u16(vmovl_u8(vcreate_u8(mn[0]))), vm1 = vreinterpretq_s16_u16(vmovl_u8(vcreate_u8(mn[1])));
            int16x8_t vm2 = vreinterpretq_s16_u16(vmovl_u8(vcreate_u8(mn[2]))), vm3 = vreinterpretq_s16_u16(vmovl_u8(vcreate_u8(mn[3])));
            int32x4_t vss_a[4] = {vss0, vss1, vss2, vss3};
            float (*dst_b)[4] = (s & 1u) ? o_buf : e_buf;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (unsigned tk = 0u; tk < 4u; tk++) {
                float32x4_t vt = i8mm_q4k_term(vm0, vm1, vm2, vm3, vdw, vdm, vss_a[tk], abs[tk]);
                vst1q_f32(dst_b[tk], vaddq_f32(vld1q_f32(dst_b[tk]), vt));
            }
        }
        for (unsigned tk = 0u; tk < 4u; tk++) {
            vst1q_f32(out + (t0 + tk) * 4u, vaddq_f32(vld1q_f32(e_buf[tk]), vld1q_f32(o_buf[tk])));
        }
    }
    if (t0 < m) {
        ampk_dot_q4_k_4r_a8_256_dotprod(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride,
                                        a_ptrs + t0, m - t0, nb, out + t0 * 4u);
    }
}

/* Branchless 16-byte Q6_K group g (0..3) unpack using variable negative right-shift ushl. */
static inline __attribute__((always_inline))
int8x16_t i8mm_q6k_unpack_g(const uint8_t *qp, unsigned half, unsigned o, unsigned g,
                            uint8x16_t m0f, uint8x16_t m03, int8x16_t c32) {
    uint8x16_t lv = vld1q_u8(qp + half * 64u + o + ((g & 1u) << 5));
    uint8x16_t hv = vld1q_u8(qp + 128u + half * 32u + o);
    uint8x16_t lo = (g >= 2u) ? vshrq_n_u8(lv, 4) : vandq_u8(lv, m0f);
    uint8x16_t hi = vandq_u8(vshlq_u8(hv, vdupq_n_s8(-(int8_t)(g * 2u))), m03);
    return vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(lo, vshlq_n_u8(hi, 4))), c32);
}

/* 4-row x 4-token Q6_K I8MM smmla GEMM (zero spills, zero store-to-load stalls, 0-ULP; tail/decode -> 4x1 DotProd). */
#if defined(__clang__)
__attribute__((minsize))
#endif
void ampk_dot_q6_k_4r_a8_256_i8mm(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                  const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                  const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (m == 0u) return;
    if (nb == 0u) {
        for (size_t i = 0; i < m * 4u; i++) out[i] = 0.0f;
        return;
    }
    const uint8x16_t m0f = vdupq_n_u8(0x0Fu), m03 = vdupq_n_u8(0x03u);
    const int8x16_t c32 = vdupq_n_s8(32);
    const int32x4_t z = vdupq_n_s32(0);
    size_t t0 = 0u;
    for (; t0 + 4u <= m; t0 += 4u) {
        const uint8_t *a0 = a_ptrs[t0], *a1 = a_ptrs[t0 + 1u], *a2 = a_ptrs[t0 + 2u], *a3 = a_ptrs[t0 + 3u];
        float32x4_t zf = vdupq_n_f32(0.0f);
        float32x4_t ve[4] = {zf, zf, zf, zf}, vo[4] = {zf, zf, zf, zf};
        for (size_t s = 0u; s < nb; s++) {
            size_t ao = s * AMPK_A8_256_BYTES;
            const uint8_t *abs[4] = {a0 + ao, a1 + ao, a2 + ao, a3 + ao};
            const uint8_t *ab0 = abs[0], *ab1 = abs[1], *ab2 = abs[2], *ab3 = abs[3];
            const uint8_t *hs[4] = {hdr + s * h_stride, hdr + s * h_stride + h_row_stride,
                                    hdr + s * h_stride + 2u * h_row_stride, hdr + s * h_stride + 3u * h_row_stride};
            const uint8_t *qps[4] = {qs + s * q_stride, qs + s * q_stride + q_row_stride,
                                     qs + s * q_stride + 2u * q_row_stride, qs + s * q_stride + 3u * q_row_stride};
            int32x4_t vs0 = z, vs1 = z, vs2 = z, vs3 = z;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (unsigned half = 0u; half < 2u; half++) {
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                for (unsigned is = 0u; is < 2u; is++) {
                    unsigned o = is * 16u, qoff = 20u + half * 128u + o, so = half * 8u + is;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                    for (unsigned g = 0u; g < 4u; g++) {
                        int32x4_t m01_0 = z, m23_0 = z, m01_1 = z, m23_1 = z;
                        int8x16_t w[4];
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
                        for (unsigned r = 0u; r < 4u; r++) w[r] = i8mm_q6k_unpack_g(qps[r], half, o, g, m0f, m03, c32);
                        i8mm_4x4_16b_acc(w[0], w[1], w[2], w[3], ab0, ab1, ab2, ab3, qoff + g * 32u,
                                         &m01_0, &m23_0, &m01_1, &m23_1);
                        int32x4_t vsc = i8mm_s32x4_regs((int8_t)hs[0][so + g * 2u], (int8_t)hs[1][so + g * 2u],
                                                        (int8_t)hs[2][so + g * 2u], (int8_t)hs[3][so + g * 2u]);
                        vs0 = vmlaq_s32(vs0, vuzp1q_s32(m01_0, m23_0), vsc);
                        vs1 = vmlaq_s32(vs1, vuzp2q_s32(m01_0, m23_0), vsc);
                        vs2 = vmlaq_s32(vs2, vuzp1q_s32(m01_1, m23_1), vsc);
                        vs3 = vmlaq_s32(vs3, vuzp2q_s32(m01_1, m23_1), vsc);
                    }
                }
            }
            float32x4_t vdw = i8mm_f16x4_regs(ampk_load_u16(hs[0] + 16u), ampk_load_u16(hs[1] + 16u),
                                              ampk_load_u16(hs[2] + 16u), ampk_load_u16(hs[3] + 16u));
            int32x4_t vs_a[4] = {vs0, vs1, vs2, vs3};
            float32x4_t *dst_acc = (s & 1u) ? vo : ve;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
            for (unsigned tk = 0u; tk < 4u; tk++) {
                float32x4_t vt = vmulq_f32(vcvtq_f32_s32(vs_a[tk]), vmulq_n_f32(vdw, ampk_bits_f32(ampk_load_u32(abs[tk]))));
                dst_acc[tk] = vaddq_f32(dst_acc[tk], vt);
            }
        }
        for (unsigned tk = 0u; tk < 4u; tk++) vst1q_f32(out + (t0 + tk) * 4u, vaddq_f32(ve[tk], vo[tk]));
    }
    if (t0 < m) {
        ampk_dot_q6_k_4r_a8_256_dotprod(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride,
                                        a_ptrs + t0, m - t0, nb, out + t0 * 4u);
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
    ampk_dot_q4_k_4r_a8_256_i8mm,
    ampk_dot_q6_k_4r_a8_256_i8mm,
    ampk_dot_f32_neon,
};
#else
/* Other targets compile this unit to nothing. */
typedef int ampk_tier_i8mm_absent;
#endif
