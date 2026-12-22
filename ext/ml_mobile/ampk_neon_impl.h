/* The AArch64 Advanced SIMD kernels shared by the NEON and DotProd tiers (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 4.3, 5.3, 5.4, 5.5 and 7.1). Each tier unit defines AMPK_NEON_TIER (its name suffix) and, for
 * DotProd, AMPK_NEON_DOTPROD, then includes this header once. Baseline-only kernels (A8_32, A8_256, f32)
 * are emitted once in the NEON unit and shared by DotProd and I8MM to minimize binary size.
 * Units that need only the baseline ARMv8.0-A helpers (ampk_tier_i8mm.c) define AMPK_NEON_HELPERS_ONLY. */
#ifndef AMPK_NEON_IMPL_H
#define AMPK_NEON_IMPL_H

#include <arm_neon.h>

#include "ampk_kernels.h"
#include "ampk_neon_f16.h"

#define AMPK_CAT2(a, b) a##b
#define AMPK_CAT(a, b) AMPK_CAT2(a, b)
#define AMPK_TIER_FN(name) AMPK_CAT(name, AMPK_NEON_TIER)

/* Mark cold/fallback dot paths and thin wrappers minsize to keep the shipped multi-tier binary
 * well under the 78 KB kernel budget without touching hot DotProd/I8MM paths or shared quant/f32. */
#if defined(__clang__)
#define AMPK_NEON_COLD __attribute__((minsize))
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline, minsize))
#define AMPK_NEON_NOUNROLL _Pragma("clang loop unroll(disable)")
#define AMPK_NEON_UNROLL_FULL _Pragma("clang loop unroll(full)")
#elif defined(__GNUC__)
#define AMPK_NEON_COLD
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline))
#define AMPK_NEON_NOUNROLL
#define AMPK_NEON_UNROLL_FULL _Pragma("GCC unroll 4")
#else
#define AMPK_NEON_COLD
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline))
#define AMPK_NEON_NOUNROLL
#define AMPK_NEON_UNROLL_FULL
#endif
#define AMPK_NEON_NOINLINE __attribute__((noinline))
#define AMPK_NEON_INLINE static inline __attribute__((always_inline))

/* ---- Baseline ARMv8.0-A NEON helpers shared by NEON, DotProd and I8MM ---- */

AMPK_NEON_INLINE int8x16_t ampk_neon_ld_s8(const uint8_t *p) { return vld1q_s8((const int8_t *)(p)); }

AMPK_NEON_INLINE uint16_t ampk_neon_load_u16_raw(const uint8_t *p) {
    uint16_t v;
    AMPK_MEMCPY(&v, p, 2);
    return v;
}

AMPK_NEON_INLINE uint32_t ampk_neon_load_u32_raw(const uint8_t *p) {
    uint32_t v;
    AMPK_MEMCPY(&v, p, 4);
    return v;
}

AMPK_NEON_INLINE void ampk_neon_zero_f32(float *out, size_t n) {
    for (size_t i = 0u; i < n; i++) out[i] = 0.0f;
}

/* Pack 4 binary16 values from 4 unaligned byte pointers into float32x4_t via ld1 {v.h}[i] + fcvtl. */
AMPK_NEON_INLINE float32x4_t ampk_neon_f16x4_ptrs(const uint8_t *p0, const uint8_t *p1,
                                                  const uint8_t *p2, const uint8_t *p3) {
    uint16x4_t v = vdup_n_u16(0);
    v = vset_lane_u16(ampk_neon_load_u16_raw(p0), v, 0);
    v = vset_lane_u16(ampk_neon_load_u16_raw(p1), v, 1);
    v = vset_lane_u16(ampk_neon_load_u16_raw(p2), v, 2);
    v = vset_lane_u16(ampk_neon_load_u16_raw(p3), v, 3);
    return vcvt_f32_f16(vreinterpret_f16_u16(v));
}

/* Pack 4 unaligned uint32 values from 4 byte pointers into uint32x4_t. */
AMPK_NEON_INLINE uint32x4_t ampk_neon_u32x4_ptrs(const uint8_t *p0, const uint8_t *p1,
                                                 const uint8_t *p2, const uint8_t *p3) {
    uint32x4_t v = vdupq_n_u32(0);
    v = vsetq_lane_u32(ampk_neon_load_u32_raw(p0), v, 0);
    v = vsetq_lane_u32(ampk_neon_load_u32_raw(p1), v, 1);
    v = vsetq_lane_u32(ampk_neon_load_u32_raw(p2), v, 2);
    v = vsetq_lane_u32(ampk_neon_load_u32_raw(p3), v, 3);
    return v;
}

/* Load 4 rows' Q4_K (d, dmin) f16 pairs via 4 x 32-bit loads + xtn/shrn + fcvtl (zero byte-splitting). */
AMPK_NEON_INLINE void ampk_neon_q4k_load_dm(const uint8_t *h0, const uint8_t *h1,
                                            const uint8_t *h2, const uint8_t *h3,
                                            float32x4_t *vdw, float32x4_t *vdm) {
    uint32x4_t dwdm = ampk_neon_u32x4_ptrs(h0, h1, h2, h3);
    *vdw = vcvt_f32_f16(vreinterpret_f16_u16(vmovn_u32(dwdm)));
    *vdm = vcvt_f32_f16(vreinterpret_f16_u16(vshrn_n_u32(dwdm, 16)));
}

/* Vectorized horizontal sum of four 16-lane int8 vectors -> int32x4_t (zero NEON->GPR fmov stalls). */
AMPK_NEON_INLINE int32x4_t ampk_neon_sum4_s8x16(int8x16_t x0, int8x16_t x1, int8x16_t x2, int8x16_t x3) {
    int16x8_t p01 = vpaddq_s16(vpaddlq_s8(x0), vpaddlq_s8(x1));
    int16x8_t p23 = vpaddq_s16(vpaddlq_s8(x2), vpaddlq_s8(x3));
    return vpaddq_s32(vpaddlq_s16(p01), vpaddlq_s16(p23));
}

/* Prefetch 4 consecutive strided rows (with optional second cache-line offset off2 > 0). */
AMPK_NEON_INLINE void ampk_neon_pf4(const uint8_t *p, size_t row_stride, size_t off2) {
    if (off2) {
        const uint8_t *p1 = p + row_stride, *p2 = p1 + row_stride, *p3 = p2 + row_stride;
        __builtin_prefetch(p, 0, 0);  __builtin_prefetch(p + off2, 0, 0);
        __builtin_prefetch(p1, 0, 0); __builtin_prefetch(p1 + off2, 0, 0);
        __builtin_prefetch(p2, 0, 0); __builtin_prefetch(p2 + off2, 0, 0);
        __builtin_prefetch(p3, 0, 0); __builtin_prefetch(p3 + off2, 0, 0);
    } else {
        __builtin_prefetch(p, 0, 0);
        __builtin_prefetch(p + row_stride, 0, 0);
        __builtin_prefetch(p + 2u * row_stride, 0, 0);
        __builtin_prefetch(p + 3u * row_stride, 0, 0);
    }
}

#if !defined(AMPK_NEON_HELPERS_ONLY)

/* Force-inline Layout-2 step4 on DotProd (8 sdot insns, smaller & faster inline); outline on baseline NEON. */
#if defined(AMPK_NEON_DOTPROD)
#define AMPK_NEON_L2_INLINE AMPK_NEON_INLINE
#else
#define AMPK_NEON_L2_INLINE AMPK_NEON_COLD_NOINLINE static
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
/* Quantize 32 finite floats with multiplier id into 32 int8 quants, returning their exact sum. */
AMPK_NEON_NOINLINE
static int32_t ampk_neon_quant32(const float *x, float id, uint8_t *dst) {
    const int32x4_t lo = vdupq_n_s32(-127), hi = vdupq_n_s32(127);
    int32x4_t sum = vdupq_n_s32(0);
    int8_t q[32];
    for (int i = 0; i < 8; i += 2) {
        int32x4_t q0 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + 4 * i), id)), lo), hi);
        int32x4_t q1 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + 4 * i + 4), id)), lo), hi);
        sum = vaddq_s32(sum, vaddq_s32(q0, q1));
        vst1_s8(q + 4 * i, vmovn_s16(vcombine_s16(vmovn_s32(q0), vmovn_s32(q1))));
    }
    AMPK_MEMCPY(dst, q, 32);
    return vaddvq_s32(sum);
}

/* Scan n_vec4 * 4 floats for non-finite bits and max magnitude bits; returns 0 on non-finite. */
AMPK_NEON_NOINLINE
static int ampk_neon_scan_amax(const float *x, int n_vec4, uint32_t *out_amax_bits) {
    uint32x4_t bad = vdupq_n_u32(0), mag = vdupq_n_u32(0);
    const uint32x4_t expo = vdupq_n_u32(0x7F800000u), abs_mask = vdupq_n_u32(0x7FFFFFFFu);
    for (int i = 0; i < n_vec4; i++) {
        uint32x4_t u = vreinterpretq_u32_f32(vld1q_f32(x + 4 * i));
        bad = vorrq_u32(bad, vceqq_u32(vandq_u32(u, expo), expo));
        mag = vmaxq_u32(mag, vandq_u32(u, abs_mask));
    }
    if (vmaxvq_u32(bad) != 0u) return 0;
    *out_amax_bits = vmaxvq_u32(mag);
    return 1;
}

/* Shared A8_32 (is_256=0) / A8_256 (is_256=1) NEON quantization core. */
static inline int ampk_neon_quant_a8_core(int is_256, const float *x, size_t k, uint8_t *out) {
    size_t blk_elems = is_256 ? 256u : 32u, blk_bytes = is_256 ? AMPK_A8_256_BYTES : AMPK_A8_32_BYTES;
    if (k % blk_elems != 0u) return AMPK_ERR_ARG;
    for (size_t b = 0u; b < k / blk_elems; b++) {
        const float *xb = x + b * blk_elems;
        uint8_t *blk = out + b * blk_bytes;
        uint32_t amax_bits = 0u;
        if (!ampk_neon_scan_amax(xb, is_256 ? 64 : 8, &amax_bits)) return AMPK_ERR_NONFINITE;
        float amax = ampk_bits_f32(amax_bits);
        if (is_256) {
            if (amax_bits > AMPK_A8_256_MAX_BITS) return AMPK_ERR_RANGE;
            if (amax_bits < AMPK_A8_256_MIN_BITS) { AMPK_MEMSET(blk, 0, AMPK_A8_256_BYTES); continue; }
            float id = 127.0f / amax;
            ampk_store_u32(blk, ampk_f32_bits(amax / 127.0f));
            AMPK_NEON_NOUNROLL
            for (int g = 0; g < 8; g++) {
                int32_t bs = ampk_neon_quant32(xb + g * 32, id, blk + 20 + g * 32);
                ampk_store_u16(blk + 4 + g * 2, (uint16_t)(int16_t)bs);
            }
        } else {
            uint16_t h = vget_lane_u16(vreinterpret_u16_f16(vcvt_f16_f32(vdupq_n_f32(amax / 127.0f))), 0);
            if (h == 0x7C00u) return AMPK_ERR_RANGE;
            if (h == 0u) { AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES); continue; }
            ampk_store_u16(blk, h);
            ampk_store_u16(blk + 2, (uint16_t)(int16_t)ampk_neon_quant32(xb, 127.0f / amax, blk + 4));
        }
    }
    return AMPK_OK;
}

int ampk_quant_a8_32_neon(const float *x, size_t k, uint8_t *out) { return ampk_neon_quant_a8_core(0, x, k, out); }
int ampk_quant_a8_256_neon(const float *x, size_t k, uint8_t *out) { return ampk_neon_quant_a8_core(1, x, k, out); }

float ampk_dot_f32_neon(const float *x, const float *y, size_t n) {
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = p03;
    size_t e = 0u;
    for (; e + 8u <= n; e += 8u) {
        p03 = vaddq_f32(p03, vmulq_f32(vld1q_f32(x + e), vld1q_f32(y + e)));
        p47 = vaddq_f32(p47, vmulq_f32(vld1q_f32(x + e + 4u), vld1q_f32(y + e + 4u)));
    }
    float p[8];
    vst1q_f32(p, p03);
    vst1q_f32(p + 4, p47);
    for (size_t j = 0u; e < n; e++, j++) p[j] += x[e] * y[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}
#endif /* !AMPK_NEON_DOTPROD */

/* Shared cold Layout-0 single-row Q8_0 (is_q4=0) / Q4_0 (is_q4=1) core. */
AMPK_NEON_COLD_NOINLINE
static float ampk_neon_q_l0_core(int is_q4, const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc0 = 0.0f, acc1 = 0.0f;
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu);
    const int8x16_t eight = vdupq_n_s8(8);
    size_t w_stride = is_q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES;
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * w_stride, *ab = a + b * AMPK_A8_32_BYTES;
        int8x16_t w_lo, w_hi;
        if (is_q4) {
            uint8x16_t packed = vld1q_u8(wb + 2u);
            w_lo = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(packed, low_mask)), eight);
            w_hi = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(packed, 4)), eight);
        } else {
            w_lo = ampk_neon_ld_s8(wb + 2u);
            w_hi = ampk_neon_ld_s8(wb + 18u);
        }
        int32x4_t s = ampk_neon_dot16(ampk_neon_dot16(vdupq_n_s32(0), w_lo, ampk_neon_ld_s8(ab + 4u)),
                                      w_hi, ampk_neon_ld_s8(ab + 20u));
        float dw = ampk_neon_f16_to_f32(ampk_load_u16(wb)), da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
        float prod = (float)vaddvq_s32(s) * (dw * da);
        if (b & 1u) acc1 += prod; else acc0 += prod;
    }
    return acc0 + acc1;
}

/* One token's 4-row block term for Q8_0 (shift4==0) or XOR-0x88 Q4_0 (shift4==1), zero FMA. */
AMPK_NEON_L2_INLINE
float32x4_t ampk_neon_q_tok_term(const uint8_t *ab, const uint8_t *ws, int shift4,
                                 int8x16_t w00, int8x16_t w10, int8x16_t w01, int8x16_t w11,
                                 int8x16_t w02, int8x16_t w12, int8x16_t w03, int8x16_t w13) {
    int8x16_t a0 = ampk_neon_ld_s8(ab + 4u), a1 = ampk_neon_ld_s8(ab + 20u);
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    float32x4_t dw = ampk_neon_f16x4_to_f32x4(ws);
    int32x4_t z = vdupq_n_s32(0);
    int32x4_t s0 = ampk_neon_dot16(ampk_neon_dot16(z, w00, a0), w10, a1);
    int32x4_t s1 = ampk_neon_dot16(ampk_neon_dot16(z, w01, a0), w11, a1);
    int32x4_t s2 = ampk_neon_dot16(ampk_neon_dot16(z, w02, a0), w12, a1);
    int32x4_t s3 = ampk_neon_dot16(ampk_neon_dot16(z, w03, a0), w13, a1);
    int32x4_t sums = ampk_neon_hsum4_s32(s0, s1, s2, s3);
    if (shift4) sums = vshrq_n_s32(sums, 4);
    return vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(dw, da));
}

/* Load one row's 16-byte XOR-0x88 Q4_0 vector from Layout-2 (two 8-byte chunks at 0 and +64). */
AMPK_NEON_INLINE uint8x16_t ampk_neon_l2_q4(const uint8_t *wb, size_t r) {
    return vcombine_u8(vld1_u8(wb + r * 8u), vld1_u8(wb + 64u + r * 8u));
}

/* Load one half (16 bytes) of a Layout-2 Q8_0 row from two 8-byte chunks at base and base+64. */
AMPK_NEON_INLINE int8x16_t ampk_neon_l2_q8(const uint8_t *wb, size_t r) {
    return vcombine_s8(vld1_s8((const int8_t *)(wb + r * 8u)), vld1_s8((const int8_t *)(wb + 64u + r * 8u)));
}

/* Unpack 4 packed XOR-0x88 Q4_0 row vectors into 4 low/high int8x16 pairs (scaled by 16). */
AMPK_NEON_INLINE void ampk_neon_q4_unpack4(uint8x16_t p0, uint8x16_t p1, uint8x16_t p2, uint8x16_t p3,
                                           int8x16_t w0[4], int8x16_t w1[4]) {
    const uint8x16_t hi = vdupq_n_u8(0xF0u);
    w0[0] = vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)); w1[0] = vreinterpretq_s8_u8(vandq_u8(p0, hi));
    w0[1] = vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)); w1[1] = vreinterpretq_s8_u8(vandq_u8(p1, hi));
    w0[2] = vreinterpretq_s8_u8(vshlq_n_u8(p2, 4)); w1[2] = vreinterpretq_s8_u8(vandq_u8(p2, hi));
    w0[3] = vreinterpretq_s8_u8(vshlq_n_u8(p3, 4)); w1[3] = vreinterpretq_s8_u8(vandq_u8(p3, hi));
}

/* Shared cold Layout-1 multi-token Q8_0 (is_q4=0) / XOR-0x88 Q4_0 (is_q4=1) core. */
AMPK_NEON_COLD_NOINLINE
static void ampk_neon_q_l1_mt_core(int is_q4, const uint8_t *wq, const uint8_t *ws,
                                   const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_neon_zero_f32(out, m * 4u); return; }
    size_t w_stride = is_q4 ? 64u : 128u;
    for (size_t t0 = 0u; t0 < m; t0++) {
        float32x4_t e0 = vdupq_n_f32(0.0f), o0 = e0;
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *qb = wq + b * w_stride;
            int8x16_t w0[4], w1[4];
            if (is_q4) {
                ampk_neon_q4_unpack4(vld1q_u8(qb), vld1q_u8(qb + 16u), vld1q_u8(qb + 32u), vld1q_u8(qb + 48u), w0, w1);
            } else {
                w0[0] = ampk_neon_ld_s8(qb + 0u);  w1[0] = ampk_neon_ld_s8(qb + 16u);
                w0[1] = ampk_neon_ld_s8(qb + 32u); w1[1] = ampk_neon_ld_s8(qb + 48u);
                w0[2] = ampk_neon_ld_s8(qb + 64u); w1[2] = ampk_neon_ld_s8(qb + 80u);
                w0[3] = ampk_neon_ld_s8(qb + 96u); w1[3] = ampk_neon_ld_s8(qb + 112u);
            }
            float32x4_t term = ampk_neon_q_tok_term(a_ptrs[t0] + b * AMPK_A8_32_BYTES, ws + b * 8u, is_q4,
                                                    w0[0], w1[0], w0[1], w1[1], w0[2], w1[2], w0[3], w1[3]);
            if (b & 1u) o0 = vaddq_f32(o0, term); else e0 = vaddq_f32(e0, term);
        }
        vst1q_f32(out + t0 * 4u, vaddq_f32(e0, o0));
    }
}

#if defined(AMPK_NEON_DOTPROD)
/* One 8-row x 1-token Layout-2 Q8_0 block: zero weight transpose via 2-row-paired sdot + vpaddq_s32. */
AMPK_NEON_INLINE void ampk_dp_q8_l2_blk(const uint8_t *wb, const uint8_t *ws_b, const uint8_t *ab,
                                        float32x4_t *acc0, float32x4_t *acc1) {
    int64x2_t a01 = vreinterpretq_s64_s8(ampk_neon_ld_s8(ab + 4u));
    int64x2_t a23 = vreinterpretq_s64_s8(ampk_neon_ld_s8(ab + 20u));
    int8x16_t ac[4] = {
        vreinterpretq_s8_s64(vdupq_laneq_s64(a01, 0)), vreinterpretq_s8_s64(vdupq_laneq_s64(a01, 1)),
        vreinterpretq_s8_s64(vdupq_laneq_s64(a23, 0)), vreinterpretq_s8_s64(vdupq_laneq_s64(a23, 1)),
    };
    int32x4_t z = vdupq_n_s32(0), s01 = z, s23 = z, s45 = z, s67 = z;
    for (unsigned c = 0u; c < 4u; c++) {
        const uint8_t *wc = wb + c * 64u;
        s01 = vdotq_s32(s01, ampk_neon_ld_s8(wc + 0u),  ac[c]);
        s23 = vdotq_s32(s23, ampk_neon_ld_s8(wc + 16u), ac[c]);
        s45 = vdotq_s32(s45, ampk_neon_ld_s8(wc + 32u), ac[c]);
        s67 = vdotq_s32(s67, ampk_neon_ld_s8(wc + 48u), ac[c]);
    }
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    *acc0 = vaddq_f32(*acc0, vmulq_f32(vcvtq_f32_s32(vpaddq_s32(s01, s23)),
                                       vmulq_n_f32(ampk_neon_f16x4_to_f32x4(ws_b), da)));
    *acc1 = vaddq_f32(*acc1, vmulq_f32(vcvtq_f32_s32(vpaddq_s32(s45, s67)),
                                       vmulq_n_f32(ampk_neon_f16x4_to_f32x4(ws_b + 8u), da)));
}

/* Dedicated m==1 8-row Q8_0 Layout-2 sdot decode fast path (unroll-by-2, leaf, zero spills, prefetch). */
AMPK_NEON_NOINLINE
static void ampk_dp_q8_l2_tok1(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[8]) {
    float32x4_t zf = vdupq_n_f32(0.0f), e0 = zf, e1 = zf, o0 = zf, o1 = zf;
    size_t b = 0u;
    AMPK_NEON_NOUNROLL
    for (; b + 2u <= nb; b += 2u) {
        if (b + 3u < nb) {
            ampk_neon_pf4(wq + (b + 2u) * 256u, 128u, 0u);
            __builtin_prefetch(ws + (b + 2u) * 16u, 0, 0);
        }
        ampk_dp_q8_l2_blk(wq + b * 256u, ws + b * 16u, a + b * AMPK_A8_32_BYTES, &e0, &e1);
        ampk_dp_q8_l2_blk(wq + (b + 1u) * 256u, ws + (b + 1u) * 16u, a + (b + 1u) * AMPK_A8_32_BYTES, &o0, &o1);
    }
    if (b < nb) ampk_dp_q8_l2_blk(wq + b * 256u, ws + b * 16u, a + b * AMPK_A8_32_BYTES, &e0, &e1);
    vst1q_f32(out, vaddq_f32(e0, o0));
    vst1q_f32(out + 4u, vaddq_f32(e1, o1));
}
#endif /* AMPK_NEON_DOTPROD */

#if defined(AMPK_NEON_DOTPROD)
/* Cold Layout-2 XOR-0x88 Q4_0 core for DotProd (Q8_0 Layout-2 uses ampk_dp_q8_l2_tok1). */
AMPK_NEON_COLD static inline
void ampk_neon_q4_l2_core(const uint8_t *wq, const uint8_t *ws,
                          const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_neon_zero_f32(out, m * 8u); return; }
    for (size_t tk = 0u; tk < m; tk++) {
        float32x4_t zf = vdupq_n_f32(0.0f), e0 = zf, e1 = zf, o0 = zf, o1 = zf;
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * 128u, *ab = a_ptrs[tk] + b * AMPK_A8_32_BYTES;
            for (size_t h = 0u; h < 2u; h++) {
                size_t r0 = h * 4u;
                int8x16_t w0[4], w1[4];
                ampk_neon_q4_unpack4(ampk_neon_l2_q4(wb, r0 + 0u), ampk_neon_l2_q4(wb, r0 + 1u),
                                     ampk_neon_l2_q4(wb, r0 + 2u), ampk_neon_l2_q4(wb, r0 + 3u), w0, w1);
                float32x4_t term = ampk_neon_q_tok_term(ab, ws + (b * 8u + r0) * 2u, 1,
                                                        w0[0], w1[0], w0[1], w1[1], w0[2], w1[2], w0[3], w1[3]);
                if (h == 0u) { if (b & 1u) o0 = vaddq_f32(o0, term); else e0 = vaddq_f32(e0, term); }
                else         { if (b & 1u) o1 = vaddq_f32(o1, term); else e1 = vaddq_f32(e1, term); }
            }
        }
        vst1q_f32(out + tk * 8u, vaddq_f32(e0, o0));
        vst1q_f32(out + tk * 8u + 4u, vaddq_f32(e1, o1));
    }
}
#else
/* Shared cold Layout-2 Q8_0 (is_q4=0) / XOR-0x88 Q4_0 (is_q4=1) core for baseline NEON. */
AMPK_NEON_COLD_NOINLINE
static void ampk_neon_q_l2_core(int is_q4, const uint8_t *wq, const uint8_t *ws,
                                const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_neon_zero_f32(out, m * 8u); return; }
    size_t w_stride = is_q4 ? 128u : 256u;
    for (size_t tk = 0u; tk < m; tk++) {
        float32x4_t zf = vdupq_n_f32(0.0f), e[2] = {zf, zf}, o[2] = {zf, zf};
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * w_stride, *ab = a_ptrs[tk] + b * AMPK_A8_32_BYTES;
            for (size_t h = 0u; h < 2u; h++) {
                size_t r0 = h * 4u;
                int8x16_t w0[4], w1[4];
                if (is_q4) {
                    ampk_neon_q4_unpack4(ampk_neon_l2_q4(wb, r0 + 0u), ampk_neon_l2_q4(wb, r0 + 1u),
                                         ampk_neon_l2_q4(wb, r0 + 2u), ampk_neon_l2_q4(wb, r0 + 3u), w0, w1);
                } else {
                    w0[0] = ampk_neon_l2_q8(wb, r0 + 0u); w1[0] = ampk_neon_l2_q8(wb + 128u, r0 + 0u);
                    w0[1] = ampk_neon_l2_q8(wb, r0 + 1u); w1[1] = ampk_neon_l2_q8(wb + 128u, r0 + 1u);
                    w0[2] = ampk_neon_l2_q8(wb, r0 + 2u); w1[2] = ampk_neon_l2_q8(wb + 128u, r0 + 2u);
                    w0[3] = ampk_neon_l2_q8(wb, r0 + 3u); w1[3] = ampk_neon_l2_q8(wb + 128u, r0 + 3u);
                }
                float32x4_t term = ampk_neon_q_tok_term(ab, ws + (b * 8u + r0) * 2u, is_q4,
                                                        w0[0], w1[0], w0[1], w1[1], w0[2], w1[2], w0[3], w1[3]);
                if (b & 1u) o[h] = vaddq_f32(o[h], term); else e[h] = vaddq_f32(e[h], term);
            }
        }
        vst1q_f32(out + tk * 8u, vaddq_f32(e[0], o[0]));
        vst1q_f32(out + tk * 8u + 4u, vaddq_f32(e[1], o[1]));
    }
}
#endif

/* Public L0 / L1 / L2 Q8_0 and Q4_0 entry points for NEON / DotProd. */
AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_q8_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    return ampk_neon_q_l0_core(0, w, a, nb);
}
AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_q4_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    return ampk_neon_q_l0_core(1, w, a, nb);
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q8_0_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_neon_q_l1_mt_core(0, wq, ws, a_ptrs, m, nb, out);
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_neon_q_l1_mt_core(1, wq, ws, a_ptrs, m, nb, out);
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q8_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *a, size_t nb, float out[4]) {
    AMPK_TIER_FN(ampk_dot_q8_0_l1_mt_a8_32_)(wq, ws, &a, 1u, nb, out);
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q4_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *a, size_t nb, float out[4]) {
    AMPK_TIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(wq, ws, &a, 1u, nb, out);
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q8_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
#if defined(AMPK_NEON_DOTPROD)
    if (nb == 0u) { ampk_neon_zero_f32(out, m * 8u); return; }
    for (size_t tk = 0u; tk < m; tk++) ampk_dp_q8_l2_tok1(wq, ws, a_ptrs[tk], nb, out + tk * 8u);
#else
    ampk_neon_q_l2_core(0, wq, ws, a_ptrs, m, nb, out);
#endif
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q4_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
#if defined(AMPK_NEON_DOTPROD)
    ampk_neon_q4_l2_core(wq, ws, a_ptrs, m, nb, out);
#else
    ampk_neon_q_l2_core(1, wq, ws, a_ptrs, m, nb, out);
#endif
}

/* Compact 1-token Q4_K tail helper (hot 4-row path runs via dot_q4_k_4r on DotProd/I8MM). */
static inline void ampk_neon_q4k_tok1(const uint8_t *hb, const uint8_t *qb, const uint8_t *ab,
                                      uint8x16_t low_mask, int32x4_t z, float *acc) {
    int32_t sum_s = 0, sum_m = 0;
    AMPK_NEON_NOUNROLL
    for (unsigned p = 0u; p < 4u; p++) {
        uint8x16_t q0 = vld1q_u8(qb + p * 32u), q1 = vld1q_u8(qb + p * 32u + 16u);
        AMPK_NEON_NOUNROLL
        for (unsigned hi = 0u; hi < 2u; hi++) {
            int32_t sc, mn;
            ampk_q4_k_decode_sc_m(hb + 4, 2u * p + hi, &sc, &mn);
            const uint8_t *ap = ab + 20u + p * 64u + hi * 32u;
            int8x16_t w0 = vreinterpretq_s8_u8(hi ? vshrq_n_u8(q0, 4) : vandq_u8(q0, low_mask));
            int8x16_t w1 = vreinterpretq_s8_u8(hi ? vshrq_n_u8(q1, 4) : vandq_u8(q1, low_mask));
            int32x4_t dv = ampk_neon_dot16(ampk_neon_dot16(z, w0, ampk_neon_ld_s8(ap)), w1, ampk_neon_ld_s8(ap + 16u));
            sum_s += sc * vaddvq_s32(dv);
            sum_m += mn * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + hi) * 2u);
        }
    }
    float dw = ampk_neon_f16_to_f32(ampk_load_u16(hb)), dmin = ampk_neon_f16_to_f32(ampk_load_u16(hb + 2));
    float da = ampk_bits_f32(ampk_load_u32(ab));
    *acc += ((float)sum_s * (dw * da) - (float)sum_m * (dmin * da));
}

/* Compact 1-token Q6_K tail helper (hot 4-row path runs via dot_q6_k_4r on DotProd/I8MM). */
static inline void ampk_neon_q6k_tok1(const uint8_t *hb, const uint8_t *qb, const uint8_t *ab,
                                      uint8x16_t m0f, uint8x16_t m03, int8x16_t c32, int32x4_t z, float *acc) {
    int32x4_t v_sum = z;
    AMPK_NEON_NOUNROLL
    for (unsigned idx = 0u; idx < 16u; idx++) {
        unsigned half = idx >> 3, is = (idx >> 2) & 1u, g = idx & 3u, o = is * 16u;
        uint8x16_t qh0 = vld1q_u8(qb + 128u + half * 32u + o);
        uint8x16_t lv = vld1q_u8(qb + half * 64u + o + ((g & 1u) << 5));
        uint8x16_t lo = (g >= 2u) ? vshrq_n_u8(lv, 4) : vandq_u8(lv, m0f);
        uint8x16_t hi = vandq_u8(vshlq_u8(qh0, vdupq_n_s8(-(int8_t)(g * 2u))), m03);
        int8x16_t qv = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(lo, vshlq_n_u8(hi, 4))), c32);
        int32x4_t dv = ampk_neon_dot16(z, qv, ampk_neon_ld_s8(ab + 20u + half * 128u + o + g * 32u));
        v_sum = vmlaq_n_s32(v_sum, dv, (int32_t)(int8_t)hb[half * 8u + is + g * 2u]);
    }
    float dw = ampk_neon_f16_to_f32(ampk_load_u16(hb + 16));
    *acc += (float)vaddvq_s32(v_sum) * (dw * ampk_bits_f32(ampk_load_u32(ab)));
}

/* Internal static strided 0-ULP Q4_K/Q6_K 1-row tail core (4-row hot path runs via dot_q{4,6}_k_4r). */
AMPK_NEON_COLD_NOINLINE
static void ampk_neon_qk_mt_core(int is_q6, const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                 const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_neon_zero_f32(out, m); return; }
    const uint8x16_t m0f = vdupq_n_u8(0x0Fu), m03 = vdupq_n_u8(0x03u);
    const int8x16_t c32 = vdupq_n_s8(32);
    const int32x4_t z = vdupq_n_s32(0);
    for (size_t t0 = 0u; t0 < m; t0++) {
        float acc[2] = {0.0f, 0.0f};
        for (size_t s = 0u; s < nb; s++) {
            const uint8_t *hb = hdr + s * h_stride, *qb = qs + s * q_stride;
            const uint8_t *ab = a_ptrs[t0] + s * AMPK_A8_256_BYTES;
            if (is_q6) ampk_neon_q6k_tok1(hb, qb, ab, m0f, m03, c32, z, &acc[s & 1u]);
            else       ampk_neon_q4k_tok1(hb, qb, ab, m0f, z, &acc[s & 1u]);
        }
        out[t0] = acc[0] + acc[1];
    }
}

AMPK_NEON_COLD_NOINLINE
static float ampk_neon_qk_1tok(int is_q6, const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                               const uint8_t *a, size_t nb) {
    float r = 0.0f;
    ampk_neon_qk_mt_core(is_q6, hdr, h_stride, qs, q_stride, &a, 1u, nb, &r);
    return r;
}

AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q4_k_mt_a8_256_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
    size_t q_stride, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_neon_qk_mt_core(0, hdr, h_stride, qs, q_stride, a_ptrs, m, nb, out);
}
AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_q4_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    return nb ? ampk_neon_qk_1tok(0, w, AMPK_Q4_K_BYTES, w + 16, AMPK_Q4_K_BYTES, a, nb) : 0.0f;
}
AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_q4_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh,
    const uint8_t *a, size_t nb) {
    return ampk_neon_qk_1tok(0, wh, AMPK_Q4_K_HDR_BYTES, wq, AMPK_Q4_K_Q_BYTES, a, nb);
}
AMPK_NEON_COLD void AMPK_TIER_FN(ampk_dot_q6_k_mt_a8_256_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
    size_t q_stride, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_neon_qk_mt_core(1, hdr, h_stride, qs, q_stride, a_ptrs, m, nb, out);
}
AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_q6_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    return nb ? ampk_neon_qk_1tok(1, w + 192, AMPK_Q6_K_BYTES, w, AMPK_Q6_K_BYTES, a, nb) : 0.0f;
}
AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_q6_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh,
    const uint8_t *a, size_t nb) {
    return ampk_neon_qk_1tok(1, wh, AMPK_Q6_K_HDR_BYTES, wq, AMPK_Q6_K_Q_BYTES, a, nb);
}

#if defined(AMPK_NEON_DOTPROD)

/* 4-row Layout-0 GGUF Q8_0 x 1-token A8_32 DotProd decode kernel (loads a0, a1 once per block). */
void ampk_dot_q8_0_4r_a8_32_dotprod(const uint8_t *w, size_t w_row_stride,
                                    const uint8_t *a, size_t nb, float out[4]) {
    if (nb == 0u) { vst1q_f32(out, vdupq_n_f32(0.0f)); return; }
    const int32x4_t z = vdupq_n_s32(0);
    float32x4_t ve = vdupq_n_f32(0.0f), vo = ve;
    const uint8_t *w0 = w, *w1 = w0 + w_row_stride, *w2 = w1 + w_row_stride, *w3 = w2 + w_row_stride;
    const uint8_t *wr[4] = { w0, w1, w2, w3 };
    const uint8_t *ab = a;
    AMPK_NEON_NOUNROLL
    for (size_t b = 0u; b < nb; b++) {
        if (b + 2u < nb) {
            AMPK_NEON_UNROLL_FULL
            for (unsigned r = 0u; r < 4u; r++) __builtin_prefetch(wr[r] + 2u * AMPK_Q8_0_BYTES, 0, 0);
        }
        int8x16_t a0 = ampk_neon_ld_s8(ab + 4u), a1 = ampk_neon_ld_s8(ab + 20u);
        int32x4_t s[4];
        AMPK_NEON_UNROLL_FULL
        for (unsigned r = 0u; r < 4u; r++) {
            s[r] = vdotq_s32(vdotq_s32(z, ampk_neon_ld_s8(wr[r] + 2u), a0), ampk_neon_ld_s8(wr[r] + 18u), a1);
        }
        float32x4_t dw = ampk_neon_f16x4_ptrs(wr[0], wr[1], wr[2], wr[3]);
        float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
        float32x4_t vt = vmulq_f32(vcvtq_f32_s32(ampk_neon_hsum4_s32(s[0], s[1], s[2], s[3])), vmulq_n_f32(dw, da));
        if (b & 1u) vo = vaddq_f32(vo, vt); else ve = vaddq_f32(ve, vt);
        if (b + 1u < nb) {
            AMPK_NEON_UNROLL_FULL
            for (unsigned r = 0u; r < 4u; r++) wr[r] += AMPK_Q8_0_BYTES;
            ab += AMPK_A8_32_BYTES;
        }
    }
    vst1q_f32(out, vaddq_f32(ve, vo));
}

/* Prefetch next 4-row group's quants and headers (stride-2 header prefetch). */
AMPK_NEON_INLINE void ampk_dp_pf_rg(const uint8_t *qs, size_t q_row_stride, size_t q_off2,
                                    const uint8_t *hdr, size_t h_row_stride) {
    ampk_neon_pf4(qs, q_row_stride, q_off2);
    __builtin_prefetch(hdr, 0, 0);
    __builtin_prefetch(hdr + 2u * h_row_stride, 0, 0);
}

/* Batched 4-row x 1-token Q4_K DotProd decode kernel (0 inner s-loop spills, sequential rg-outer DRAM streaming). */
AMPK_NEON_NOINLINE
static void ampk_dp_q4k_4r_tok1(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                const uint8_t *a, size_t nb, float *out) {
    const uint8x16_t low_mask = vdupq_n_u8(0x0Fu), m3f = vdupq_n_u8(0x3Fu);
    const uint32x4_t mff = vdupq_n_u32(0xFFu);
    const int32x4_t z = vdupq_n_s32(0);
    for (size_t rg = 0u; rg < n_rg; rg++) {
        float32x4_t ve = vdupq_n_f32(0.0f), vo = ve;
        const uint8_t *hb = hdr, *qb = qs, *ab = a;
        if (rg + 1u < n_rg) {
            ampk_dp_pf_rg(qs + 4u * q_row_stride, q_row_stride, 0u, hdr + 4u * h_row_stride, h_row_stride);
        }
        for (size_t s = 0u; s < nb; s++) {
            if (s + 4u < nb) ampk_dp_pf_rg(qb + 4u * q_stride, q_row_stride, 0u, hb + 4u * h_stride, h_row_stride);
            uint32x4_t sc_a, sc_b;
            uint8x16_t u2;
            {
                const uint8_t *h0 = hb, *h1 = h0 + h_row_stride, *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
                uint8x16_t u0 = vreinterpretq_u8_u32(ampk_neon_u32x4_ptrs(h0 + 4u, h1 + 4u, h2 + 4u, h3 + 4u));
                u2 = vreinterpretq_u8_u32(ampk_neon_u32x4_ptrs(h0 + 12u, h1 + 12u, h2 + 12u, h3 + 12u));
                sc_a = vreinterpretq_u32_u8(vandq_u8(u0, m3f));
                sc_b = vreinterpretq_u32_u8(vsliq_n_u8(u2, vshrq_n_u8(u0, 6), 4));
            }
            int32x4_t vss0 = z, vss1 = z, vss2 = z, vss3 = z;
            const uint8_t *q0 = qb, *q1 = q0 + q_row_stride, *q2 = q1 + q_row_stride, *q3 = q2 + q_row_stride;
            const uint8_t *ap = ab + 20u;
#define AMPK_DP_Q4K_2R(QA_, QB_, VA_, VB_, LA_, LB_) do { \
    uint8x16_t ba0_ = vld1q_u8(QA_), ba1_ = vld1q_u8((QA_) + 16u); \
    uint8x16_t bb0_ = vld1q_u8(QB_), bb1_ = vld1q_u8((QB_) + 16u); \
    int32x4_t da_ = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vandq_u8(ba0_, low_mask)), al0), \
                              vreinterpretq_s8_u8(vandq_u8(ba1_, low_mask)), al1); \
    int32x4_t db_ = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vandq_u8(bb0_, low_mask)), al0), \
                              vreinterpretq_s8_u8(vandq_u8(bb1_, low_mask)), al1); \
    (VA_) = vmlaq_laneq_s32((VA_), da_, vsc0, LA_); (VB_) = vmlaq_laneq_s32((VB_), db_, vsc0, LB_); \
    da_ = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vshrq_n_u8(ba0_, 4)), ah0), \
                    vreinterpretq_s8_u8(vshrq_n_u8(ba1_, 4)), ah1); \
    db_ = vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(vshrq_n_u8(bb0_, 4)), ah0), \
                    vreinterpretq_s8_u8(vshrq_n_u8(bb1_, 4)), ah1); \
    (VA_) = vmlaq_laneq_s32((VA_), da_, vsc1, LA_); (VB_) = vmlaq_laneq_s32((VB_), db_, vsc1, LB_); \
} while (0)
            AMPK_NEON_NOUNROLL
            for (unsigned p = 0u; p < 4u; p++) {
                int32x4_t vsc0 = vreinterpretq_s32_u32(vandq_u32(sc_a, mff));
                int32x4_t vsc1 = vreinterpretq_s32_u32(vandq_u32(vshrq_n_u32(sc_a, 8), mff));
                sc_a = vsliq_n_u32(vshrq_n_u32(sc_a, 16), sc_b, 16);
                sc_b = vshrq_n_u32(sc_b, 16);
                int8x16_t al0 = ampk_neon_ld_s8(ap), al1 = ampk_neon_ld_s8(ap + 16u);
                int8x16_t ah0 = ampk_neon_ld_s8(ap + 32u), ah1 = ampk_neon_ld_s8(ap + 48u);
                AMPK_DP_Q4K_2R(q0, q1, vss0, vss1, 0, 1);
                AMPK_DP_Q4K_2R(q2, q3, vss2, vss3, 2, 3);
                if (p + 1u < 4u) { q0 += 32u; q1 += 32u; q2 += 32u; q3 += 32u; ap += 64u; }
            }
#undef AMPK_DP_Q4K_2R
            int32x4_t vss = ampk_neon_hsum4_s32(vss0, vss1, vss2, vss3);
            const uint8_t *h0 = hb, *h1 = h0 + h_row_stride, *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
            uint8x16_t u1 = vreinterpretq_u8_u32(ampk_neon_u32x4_ptrs(h0 + 8u, h1 + 8u, h2 + 8u, h3 + 8u));
            uint8x16_t mn_lo = vandq_u8(u1, m3f), mn_hi = vsliq_n_u8(vshrq_n_u8(u2, 4), vshrq_n_u8(u1, 6), 4);
            int16x8_t vbs = vreinterpretq_s16_u8(vld1q_u8(ab + 4u));
            int16x4_t bsl = vget_low_s16(vbs), bsh = vget_high_s16(vbs);
            int16x8_t m01l = vreinterpretq_s16_u16(vmovl_u8(vget_low_u8(mn_lo)));
            int16x8_t m23l = vreinterpretq_s16_u16(vmovl_u8(vget_high_u8(mn_lo)));
            int16x8_t m01h = vreinterpretq_s16_u16(vmovl_u8(vget_low_u8(mn_hi)));
            int16x8_t m23h = vreinterpretq_s16_u16(vmovl_u8(vget_high_u8(mn_hi)));
            int32x4_t vsm = ampk_neon_hsum4_s32(
                vmlal_s16(vmull_s16(vget_low_s16(m01l), bsl), vget_low_s16(m01h), bsh),
                vmlal_s16(vmull_s16(vget_high_s16(m01l), bsl), vget_high_s16(m01h), bsh),
                vmlal_s16(vmull_s16(vget_low_s16(m23l), bsl), vget_low_s16(m23h), bsh),
                vmlal_s16(vmull_s16(vget_high_s16(m23l), bsl), vget_high_s16(m23h), bsh));
            float32x4_t vdw, vdm;
            ampk_neon_q4k_load_dm(h0, h1, h2, h3, &vdw, &vdm);
            float da = ampk_bits_f32(ampk_neon_load_u32_raw(ab));
            float32x4_t vt = vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss), vmulq_n_f32(vdw, da)),
                                       vmulq_f32(vcvtq_f32_s32(vsm), vmulq_n_f32(vdm, da)));
            if (s & 1u) vo = vaddq_f32(vo, vt); else ve = vaddq_f32(ve, vt);
            if (s + 1u < nb) { hb += h_stride; qb += q_stride; ab += AMPK_A8_256_BYTES; }
        }
        vst1q_f32(out, vaddq_f32(ve, vo));
        if (rg + 1u < n_rg) { hdr += 4u * h_row_stride; qs += 4u * q_row_stride; out += 4u; }
    }
}

/* Two Q6_K quarter-row steps in parallel (rows A & B) using preloaded aq0..aq3 and vb32.
 * Uses 9-insn zero-mov sli/usra bit-unpack and interleaves sdot/mla across va & vb to hide mla latency. */
AMPK_NEON_INLINE void ampk_dp_q6k_qtr_2rows(int32x4_t *vs_a, int32x4_t *vs_b,
                                            const uint8_t *ql_a, const uint8_t *qh_a, const uint8_t *hr_a,
                                            size_t q_row_stride, size_t h_row_stride,
                                            int8x16_t aq0, int8x16_t aq1, int8x16_t aq2, int8x16_t aq3,
                                            int32x4_t vb32, uint8x16_t m30, uint8x16_t m3f, int32x4_t z) {
    const uint8_t *ql_b = ql_a + q_row_stride, *qh_b = qh_a + q_row_stride, *hr_b = hr_a + h_row_stride;
    /* sc_off <= 9 so 8-byte load reads hb[sc_off..sc_off+7] <= hb[16] < AMPK_Q6_K_HDR_BYTES (18). */
    int32x4_t sc_a = vshrq_n_s32(vshlq_n_s32(vreinterpretq_s32_u32(
        vmovl_u16(vreinterpret_u16_s8(vld1_s8((const int8_t *)hr_a)))), 24), 24);
    int32x4_t sc_b = vshrq_n_s32(vshlq_n_s32(vreinterpretq_s32_u32(
        vmovl_u16(vreinterpret_u16_s8(vld1_s8((const int8_t *)hr_b)))), 24), 24);
    int32x4_t va = vmlsq_s32(*vs_a, sc_a, vb32), vb = vmlsq_s32(*vs_b, sc_b, vb32);
#define AMPK_DP_Q6K_PHASE(QLA_, QHA_, QLB_, QHB_, AQH_, AQL_, LH_, LL_) do { \
    int8x16_t rh_a_ = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(QHA_, m30), QLA_, 4)); \
    int8x16_t rh_b_ = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(QHB_, m30), QLB_, 4)); \
    va = vmlaq_laneq_s32(va, vdotq_s32(z, rh_a_, AQH_), sc_a, LH_); \
    vb = vmlaq_laneq_s32(vb, vdotq_s32(z, rh_b_, AQH_), sc_b, LH_); \
    int8x16_t rl_a_ = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(QLA_, QHA_, 4), m3f)); \
    int8x16_t rl_b_ = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(QLB_, QHB_, 4), m3f)); \
    va = vmlaq_laneq_s32(va, vdotq_s32(z, rl_a_, AQL_), sc_a, LL_); \
    vb = vmlaq_laneq_s32(vb, vdotq_s32(z, rl_b_, AQL_), sc_b, LL_); \
} while (0)
    /* Phase 1 (Groups 2 & 0): load only ql0, qh0; ql1 waits until ql0 is dead to halve register pressure. */
    uint8x16_t ql0_a = vld1q_u8(ql_a), qh0_a = vld1q_u8(qh_a);
    uint8x16_t ql0_b = vld1q_u8(ql_b), qh0_b = vld1q_u8(qh_b);
    AMPK_DP_Q6K_PHASE(ql0_a, qh0_a, ql0_b, qh0_b, aq2, aq0, 2, 0);
    /* Phase 2 (Groups 3 & 1): shift qh0 -> qh2 and load ql1 now that ql0/qh0 are dead. */
    uint8x16_t qh2_a = vshrq_n_u8(qh0_a, 2), ql1_a = vld1q_u8(ql_a + 32u);
    uint8x16_t qh2_b = vshrq_n_u8(qh0_b, 2), ql1_b = vld1q_u8(ql_b + 32u);
    AMPK_DP_Q6K_PHASE(ql1_a, qh2_a, ql1_b, qh2_b, aq3, aq1, 3, 1);
#undef AMPK_DP_Q6K_PHASE
    *vs_a = va;
    *vs_b = vb;
}

/* Precompute exact 16-element int8 activation sums (in [-2048, 2032]) once per call across all n_rg groups. */
static inline void ampk_dp_q6k_pre_b16(const uint8_t *a, size_t nb_pre, int16_t *b16) {
    AMPK_NEON_NOUNROLL
    for (size_t s = 0u; s < nb_pre; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES + 20u;
        int16_t *bp = b16 + (s << 4);
        AMPK_NEON_NOUNROLL
        for (unsigned k = 0u; k < 4u; k++) {
            const uint8_t *aq = ab + ((k >> 1) << 7) + ((k & 1u) << 4);
            int16x8_t b01 = vpaddq_s16(vpaddlq_s8(ampk_neon_ld_s8(aq)), vpaddlq_s8(ampk_neon_ld_s8(aq + 32u)));
            int16x8_t b23 = vpaddq_s16(vpaddlq_s8(ampk_neon_ld_s8(aq + 64u)), vpaddlq_s8(ampk_neon_ld_s8(aq + 96u)));
            int16x8_t b0123 = vpaddq_s16(b01, b23);
            vst1_s16(bp + (k << 2), vpadd_s16(vget_low_s16(b0123), vget_high_s16(b0123)));
        }
    }
}

/* Batched inverted 4-row x 1-token Q6_K DotProd decode kernel (0 inner s-loop spills, sequential rg-outer DRAM). */
AMPK_NEON_NOINLINE
static void ampk_dp_q6k_4r_tok1(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                const uint8_t *a, size_t nb, const int16_t *b16_pre, size_t nb_pre, float *out) {
    const uint8x16_t m30 = vdupq_n_u8(0x30u), m3f = vdupq_n_u8(0x3Fu);
    const int32x4_t z = vdupq_n_s32(0);
    for (size_t rg = 0u; rg < n_rg; rg++) {
        float32x4_t ve = vdupq_n_f32(0.0f), vo = ve;
        const uint8_t *hb = hdr, *qb = qs, *ab = a;
        if (rg + 1u < n_rg) {
            ampk_dp_pf_rg(qs + 4u * q_row_stride, q_row_stride, 0u, hdr + 4u * h_row_stride, h_row_stride);
        }
        for (size_t s = 0u; s < nb; s++) {
            if (s + 4u < nb) ampk_dp_pf_rg(qb + 4u * q_stride, q_row_stride, 128u, hb + 4u * h_stride, h_row_stride);
            int32x4_t vs0 = z, vs1 = z, vs2 = z, vs3 = z;
            const uint8_t *qb2 = qb + 2u * q_row_stride, *hb2 = hb + 2u * h_row_stride;
            const int16_t *bp = (b16_pre && s < nb_pre) ? (b16_pre + (s << 4)) : NULL;
            AMPK_NEON_NOUNROLL
            for (unsigned k = 0u; k < 4u; k++) {
                unsigned half = k >> 1, is = k & 1u;
                const uint8_t *aq = ab + 20u + (half << 7) + (is << 4);
                unsigned ql_off = (half << 6) + (is << 4), qh_off = 128u + (k << 4), sc_off = (half << 3) + is;
                int8x16_t aq0 = ampk_neon_ld_s8(aq), aq1 = ampk_neon_ld_s8(aq + 32u);
                int8x16_t aq2 = ampk_neon_ld_s8(aq + 64u), aq3 = ampk_neon_ld_s8(aq + 96u);
                int32x4_t vb32 = bp ? vshll_n_s16(vld1_s16(bp + (k << 2)), 5)
                                    : vshlq_n_s32(ampk_neon_sum4_s8x16(aq0, aq1, aq2, aq3), 5);
                ampk_dp_q6k_qtr_2rows(&vs0, &vs1, qb + ql_off, qb + qh_off, hb + sc_off,
                                      q_row_stride, h_row_stride, aq0, aq1, aq2, aq3, vb32, m30, m3f, z);
                ampk_dp_q6k_qtr_2rows(&vs2, &vs3, qb2 + ql_off, qb2 + qh_off, hb2 + sc_off,
                                      q_row_stride, h_row_stride, aq0, aq1, aq2, aq3, vb32, m30, m3f, z);
            }
            float32x4_t vdw = ampk_neon_f16x4_ptrs(hb + 16u, hb + h_row_stride + 16u,
                                                   hb2 + 16u, hb2 + h_row_stride + 16u);
            float da = ampk_bits_f32(ampk_load_u32(ab));
            float32x4_t vt = vmulq_f32(vcvtq_f32_s32(ampk_neon_hsum4_s32(vs0, vs1, vs2, vs3)),
                                       vmulq_n_f32(vdw, da));
            if (s & 1u) vo = vaddq_f32(vo, vt); else ve = vaddq_f32(ve, vt);
            if (s + 1u < nb) { hb += h_stride; qb += q_stride; ab += AMPK_A8_256_BYTES; }
        }
        vst1q_f32(out, vaddq_f32(ve, vo));
        if (rg + 1u < n_rg) { hdr += 4u * h_row_stride; qs += 4u * q_row_stride; out += 4u; }
    }
}

/* Dedicated Q6_K m=1 multi-row-group precompute trampoline so only this path holds b16[16*16] (512 B)
 * on stack, keeping all frames well below -Wframe-larger-than=768 across Linux/Android/macOS/iOS. */
AMPK_NEON_COLD_NOINLINE
static void ampk_dp_q6k_4r_tok1_pre(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                    const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                    const uint8_t *a, size_t nb, float *out) {
    int16_t b16[16u * 16u];
    size_t nb_pre = (nb < 16u) ? nb : 16u;
    ampk_dp_q6k_pre_b16(a, nb_pre, b16);
    ampk_dp_q6k_4r_tok1(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a, nb, b16, nb_pre, out);
}

AMPK_NEON_COLD_NOINLINE
static void ampk_dp_qk_4r_loop(int is_q6, const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                               const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                               const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_neon_zero_f32(out, n_rg * m * 4u); return; }
    if (is_q6 && m == 1u && n_rg > 1u) {
        ampk_dp_q6k_4r_tok1_pre(hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs[0], nb, out);
        return;
    }
    size_t outer = (m == 1u) ? 1u : n_rg, inner_rg = (m == 1u) ? n_rg : 1u;
    for (size_t rg = 0u; rg < outer; rg++) {
        const uint8_t *hr = hdr + rg * 4u * h_row_stride, *qr = qs + rg * 4u * q_row_stride;
        float *dst = out + rg * m * 4u;
        for (size_t t0 = 0u; t0 < m; t0++) {
            if (is_q6) ampk_dp_q6k_4r_tok1(hr, h_stride, h_row_stride, qr, q_stride, q_row_stride,
                                           inner_rg, a_ptrs[t0], nb, NULL, 0u, dst + t0 * 4u);
            else       ampk_dp_q4k_4r_tok1(hr, h_stride, h_row_stride, qr, q_stride, q_row_stride,
                                           inner_rg, a_ptrs[t0], nb, dst + t0 * 4u);
        }
    }
}

AMPK_NEON_COLD void ampk_dot_q4_k_4r_a8_256_dotprod(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
    const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_dp_qk_4r_loop(0, hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}

AMPK_NEON_COLD void ampk_dot_q6_k_4r_a8_256_dotprod(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
    const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_dp_qk_4r_loop(1, hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}
#endif /* AMPK_NEON_DOTPROD */

#endif /* !AMPK_NEON_HELPERS_ONLY */
#endif /* AMPK_NEON_IMPL_H */
