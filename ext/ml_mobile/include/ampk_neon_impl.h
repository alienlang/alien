/* AArch64 Advanced SIMD kernels shared by NEON and DotProd tiers (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 4.3, 5.3, 5.4, 5.5 and 7.1). Each tier defines AMPK_NEON_TIER (and AMPK_NEON_DOTPROD for
 * DotProd), then includes this header once. ampk_tier_i8mm.c defines AMPK_NEON_HELPERS_ONLY. */
#ifndef AMPK_NEON_IMPL_H
#define AMPK_NEON_IMPL_H

#include <arm_neon.h>
#include "ampk_kernels.h"
#include "ampk_neon_f16.h"

#define AMPK_CAT2(a, b) a##b
#define AMPK_CAT(a, b) AMPK_CAT2(a, b)
#define AMPK_TIER_FN(name) AMPK_CAT(name, AMPK_NEON_TIER)
#define AMPK_NEON_NOINLINE __attribute__((noinline))
#define AMPK_NEON_INLINE static inline __attribute__((always_inline))
#if defined(__clang__)
#define AMPK_NEON_COLD __attribute__((minsize))
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline, minsize))
#define AMPK_NEON_NOUNROLL _Pragma("clang loop unroll(disable)")
#define AMPK_NEON_UNROLL_FULL _Pragma("clang loop unroll(full)")
#else
#define AMPK_NEON_COLD
#define AMPK_NEON_COLD_NOINLINE __attribute__((noinline))
#define AMPK_NEON_NOUNROLL
#define AMPK_NEON_UNROLL_FULL
#endif

/* ---- Baseline ARMv8.0-A NEON helpers shared by NEON, DotProd and I8MM ---- */
AMPK_NEON_INLINE int8x16_t ampk_neon_ld_s8(const uint8_t *p) { return vld1q_s8((const int8_t *)(p)); }
AMPK_NEON_INLINE uint16_t n_ld_u16(const uint8_t *p) { uint16_t v; AMPK_MEMCPY(&v, p, 2); return v; }
AMPK_NEON_INLINE uint32_t n_ld_u32(const uint8_t *p) { uint32_t v; AMPK_MEMCPY(&v, p, 4); return v; }
AMPK_NEON_INLINE float32x4_t ampk_neon_f16x4_ptrs(const uint8_t *p0, const uint8_t *p1, const uint8_t *p2, const uint8_t *p3) {
    uint16x4_t v = vset_lane_u16(n_ld_u16(p0), vdup_n_u16(0), 0);
    v = vset_lane_u16(n_ld_u16(p1), v, 1); v = vset_lane_u16(n_ld_u16(p2), v, 2);
    return vcvt_f32_f16(vreinterpret_f16_u16(vset_lane_u16(n_ld_u16(p3), v, 3)));
}
AMPK_NEON_INLINE uint32x4_t n_u32x4_ptrs(const uint8_t *p0, const uint8_t *p1, const uint8_t *p2, const uint8_t *p3) {
    uint32x4_t v = vsetq_lane_u32(n_ld_u32(p0), vdupq_n_u32(0), 0);
    v = vsetq_lane_u32(n_ld_u32(p1), v, 1); v = vsetq_lane_u32(n_ld_u32(p2), v, 2);
    return vsetq_lane_u32(n_ld_u32(p3), v, 3);
}
AMPK_NEON_INLINE void ampk_neon_q4k_load_dm(const uint8_t *h0, const uint8_t *h1, const uint8_t *h2, const uint8_t *h3, float32x4_t *vdw, float32x4_t *vdm) {
    uint32x4_t d = n_u32x4_ptrs(h0, h1, h2, h3);
    *vdw = vcvt_f32_f16(vreinterpret_f16_u16(vmovn_u32(d))); *vdm = vcvt_f32_f16(vreinterpret_f16_u16(vshrn_n_u32(d, 16)));
}
AMPK_NEON_INLINE int32x4_t ampk_neon_sum4_s8x16(int8x16_t x0, int8x16_t x1, int8x16_t x2, int8x16_t x3) {
    return vpaddq_s32(vpaddlq_s16(vpaddq_s16(vpaddlq_s8(x0), vpaddlq_s8(x1))), vpaddlq_s16(vpaddq_s16(vpaddlq_s8(x2), vpaddlq_s8(x3))));
}
AMPK_NEON_INLINE void ampk_neon_pf4(const uint8_t *p, size_t rs, size_t off2) {
    if (off2) {
        const uint8_t *p1 = p + rs, *p2 = p1 + rs, *p3 = p2 + rs;
        __builtin_prefetch(p, 0, 0); __builtin_prefetch(p + off2, 0, 0); __builtin_prefetch(p1, 0, 0); __builtin_prefetch(p1 + off2, 0, 0);
        __builtin_prefetch(p2, 0, 0); __builtin_prefetch(p2 + off2, 0, 0); __builtin_prefetch(p3, 0, 0); __builtin_prefetch(p3 + off2, 0, 0);
    } else { __builtin_prefetch(p, 0, 0); __builtin_prefetch(p + rs, 0, 0); __builtin_prefetch(p + 2u * rs, 0, 0); __builtin_prefetch(p + 3u * rs, 0, 0); }
}

#if !defined(AMPK_NEON_HELPERS_ONLY)
#if defined(AMPK_NEON_DOTPROD)
#define AMPK_NEON_L2_INLINE AMPK_NEON_INLINE
static inline int32x4_t n_dot16(int32x4_t acc, int8x16_t a, int8x16_t b) { return vdotq_s32(acc, a, b); }
#else
#define AMPK_NEON_L2_INLINE AMPK_NEON_COLD_NOINLINE static
static inline int32x4_t n_dot16(int32x4_t acc, int8x16_t a, int8x16_t b) {
    return vpadalq_s16(vpadalq_s16(acc, vmull_s8(vget_low_s8(a), vget_low_s8(b))), vmull_s8(vget_high_s8(a), vget_high_s8(b)));
}
#endif
static inline int32x4_t n_hsum4(int32x4_t s0, int32x4_t s1, int32x4_t s2, int32x4_t s3) { return vpaddq_s32(vpaddq_s32(s0, s1), vpaddq_s32(s2, s3)); }
AMPK_NEON_INLINE uint8x16_t n_l2_q4(const uint8_t *wb, size_t r) { return vcombine_u8(vld1_u8(wb + r * 8u), vld1_u8(wb + 64u + r * 8u)); }
AMPK_NEON_INLINE int8x16_t n_l2_q8(const uint8_t *wb, size_t r) { return vcombine_s8(vld1_s8((const int8_t *)(wb + r * 8u)), vld1_s8((const int8_t *)(wb + 64u + r * 8u))); }
AMPK_NEON_INLINE void n_q4_unpack4(uint8x16_t p0, uint8x16_t p1, uint8x16_t p2, uint8x16_t p3, int8x16_t w0[4], int8x16_t w1[4]) {
    const uint8x16_t hi = vdupq_n_u8(0xF0u);
    w0[0] = vreinterpretq_s8_u8(vshlq_n_u8(p0, 4)); w1[0] = vreinterpretq_s8_u8(vandq_u8(p0, hi)); w0[1] = vreinterpretq_s8_u8(vshlq_n_u8(p1, 4)); w1[1] = vreinterpretq_s8_u8(vandq_u8(p1, hi));
    w0[2] = vreinterpretq_s8_u8(vshlq_n_u8(p2, 4)); w1[2] = vreinterpretq_s8_u8(vandq_u8(p2, hi)); w0[3] = vreinterpretq_s8_u8(vshlq_n_u8(p3, 4)); w1[3] = vreinterpretq_s8_u8(vandq_u8(p3, hi));
}

#if !defined(AMPK_NEON_DOTPROD)
AMPK_NEON_NOINLINE static int32_t n_quant32(const float *x, float id, uint8_t *dst) {
    const int32x4_t lo = vdupq_n_s32(-127), hi = vdupq_n_s32(127); int32x4_t sum = vdupq_n_s32(0); int8_t q[32];
    for (int i = 0; i < 8; i += 2) {
        int32x4_t q0 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + 4 * i), id)), lo), hi);
        int32x4_t q1 = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + 4 * i + 4), id)), lo), hi);
        sum = vaddq_s32(sum, vaddq_s32(q0, q1)); vst1_s8(q + 4 * i, vmovn_s16(vcombine_s16(vmovn_s32(q0), vmovn_s32(q1))));
    }
    AMPK_MEMCPY(dst, q, 32); return vaddvq_s32(sum);
}
AMPK_NEON_NOINLINE static int n_scan_amax(const float *x, size_t n_elems, uint32_t *out_bits) {
    uint32x4_t bad = vdupq_n_u32(0), mag = bad; const uint32x4_t expo = vdupq_n_u32(0x7F800000u), abs_m = vdupq_n_u32(0x7FFFFFFFu);
    for (int i = 0; i < (int)(n_elems >> 2); i++) {
        uint32x4_t u = vreinterpretq_u32_f32(vld1q_f32(x + 4 * i));
        bad = vorrq_u32(bad, vceqq_u32(vandq_u32(u, expo), expo)); mag = vmaxq_u32(mag, vandq_u32(u, abs_m));
    }
    if (vmaxvq_u32(bad) != 0u) return 0;
    *out_bits = vmaxvq_u32(mag); return 1;
}
static inline uint16_t n_f32_to_f16_1(float v) { return vget_lane_u16(vreinterpret_u16_f16(vcvt_f16_f32(vdupq_n_f32(v))), 0); }
AMPK_DEF_QUANT_A8(static inline, n_quant_a8_core, n_scan_amax, n_quant32, n_f32_to_f16_1, AMPK_NEON_NOUNROLL)
size_t ampk_quant_a8_32_neon(const float *x, size_t k, uint8_t *out) { return n_quant_a8_core(0, x, k, out); }
size_t ampk_quant_a8_256_neon(const float *x, size_t k, uint8_t *out) { return n_quant_a8_core(1, x, k, out); }

float ampk_dot_f32_neon(const float *x, const float *y, size_t n) {
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = p03; size_t e = 0u;
    for (; e + 8u <= n; e += 8u) {
        p03 = vaddq_f32(p03, vmulq_f32(vld1q_f32(x + e), vld1q_f32(y + e)));
        p47 = vaddq_f32(p47, vmulq_f32(vld1q_f32(x + e + 4u), vld1q_f32(y + e + 4u)));
    }
    float p[8]; vst1q_f32(p, p03); vst1q_f32(p + 4, p47);
    for (size_t j = 0u; e < n; e++, j++) p[j] += x[e] * y[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}
#endif

AMPK_NEON_COLD_NOINLINE static float n_q_l0_core(int is_q4, const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc0 = 0.0f, acc1 = 0.0f; const uint8x16_t low_m = vdupq_n_u8(0x0Fu); const int8x16_t eight = vdupq_n_s8(8);
    size_t ws = is_q4 ? AMPK_Q4_0_BYTES : AMPK_Q8_0_BYTES;
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * ws, *ab = a + b * AMPK_A8_32_BYTES; int8x16_t w_lo, w_hi;
        if (is_q4) {
            uint8x16_t pk = vld1q_u8(wb + 2u);
            w_lo = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(pk, low_m)), eight); w_hi = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(pk, 4)), eight);
        } else { w_lo = ampk_neon_ld_s8(wb + 2u); w_hi = ampk_neon_ld_s8(wb + 18u); }
        int32x4_t s = n_dot16(n_dot16(vdupq_n_s32(0), w_lo, ampk_neon_ld_s8(ab + 4u)), w_hi, ampk_neon_ld_s8(ab + 20u));
        float prod = (float)vaddvq_s32(s) * (ampk_neon_f16_to_f32(ampk_load_u16(wb)) * ampk_neon_f16_to_f32(ampk_load_u16(ab)));
        if (b & 1u) acc1 += prod; else acc0 += prod;
    }
    return acc0 + acc1;
}

AMPK_NEON_L2_INLINE float32x4_t n_q_tok_term(const uint8_t *ab, const uint8_t *ws, int shift4,
    int8x16_t w00, int8x16_t w10, int8x16_t w01, int8x16_t w11, int8x16_t w02, int8x16_t w12, int8x16_t w03, int8x16_t w13) {
    int8x16_t a0 = ampk_neon_ld_s8(ab + 4u), a1 = ampk_neon_ld_s8(ab + 20u); int32x4_t z = vdupq_n_s32(0);
    int32x4_t sums = n_hsum4(n_dot16(n_dot16(z, w00, a0), w10, a1), n_dot16(n_dot16(z, w01, a0), w11, a1),
                             n_dot16(n_dot16(z, w02, a0), w12, a1), n_dot16(n_dot16(z, w03, a0), w13, a1));
    if (shift4) sums = vshrq_n_s32(sums, 4);
    return vmulq_f32(vcvtq_f32_s32(sums), vmulq_n_f32(ampk_neon_f16x4_to_f32x4(ws), ampk_neon_f16_to_f32(ampk_load_u16(ab))));
}

AMPK_NEON_COLD_NOINLINE static void n_q_l1_mt_core(int is_q4, const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_zero_f32(out, m * 4u); return; }
    size_t w_stride = is_q4 ? 64u : 128u;
    for (size_t t0 = 0u; t0 < m; t0++) {
        float32x4_t e0 = vdupq_n_f32(0.0f), o0 = e0;
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *qb = wq + b * w_stride; int8x16_t w0[4], w1[4];
            if (is_q4) n_q4_unpack4(vld1q_u8(qb), vld1q_u8(qb + 16u), vld1q_u8(qb + 32u), vld1q_u8(qb + 48u), w0, w1);
            else {
                w0[0] = ampk_neon_ld_s8(qb);       w1[0] = ampk_neon_ld_s8(qb + 16u); w0[1] = ampk_neon_ld_s8(qb + 32u); w1[1] = ampk_neon_ld_s8(qb + 48u);
                w0[2] = ampk_neon_ld_s8(qb + 64u); w1[2] = ampk_neon_ld_s8(qb + 80u); w0[3] = ampk_neon_ld_s8(qb + 96u); w1[3] = ampk_neon_ld_s8(qb + 112u);
            }
            float32x4_t term = n_q_tok_term(a_ptrs[t0] + b * AMPK_A8_32_BYTES, ws + b * 8u, is_q4, w0[0], w1[0], w0[1], w1[1], w0[2], w1[2], w0[3], w1[3]);
            if (b & 1u) o0 = vaddq_f32(o0, term); else e0 = vaddq_f32(e0, term);
        }
        vst1q_f32(out + t0 * 4u, vaddq_f32(e0, o0));
    }
}

#if defined(AMPK_NEON_DOTPROD)
AMPK_NEON_INLINE void dp_q8_l2_blk(const uint8_t *wb, const uint8_t *ws_b, const uint8_t *ab, float32x4_t *acc0, float32x4_t *acc1) {
    int64x2_t a01 = vreinterpretq_s64_s8(ampk_neon_ld_s8(ab + 4u)), a23 = vreinterpretq_s64_s8(ampk_neon_ld_s8(ab + 20u));
    int8x16_t ac[4] = { vreinterpretq_s8_s64(vdupq_laneq_s64(a01, 0)), vreinterpretq_s8_s64(vdupq_laneq_s64(a01, 1)),
                        vreinterpretq_s8_s64(vdupq_laneq_s64(a23, 0)), vreinterpretq_s8_s64(vdupq_laneq_s64(a23, 1)) };
    int32x4_t z = vdupq_n_s32(0), s01 = z, s23 = z, s45 = z, s67 = z;
    for (unsigned c = 0u; c < 4u; c++) {
        const uint8_t *wc = wb + c * 64u;
        s01 = vdotq_s32(s01, ampk_neon_ld_s8(wc), ac[c]);       s23 = vdotq_s32(s23, ampk_neon_ld_s8(wc + 16u), ac[c]);
        s45 = vdotq_s32(s45, ampk_neon_ld_s8(wc + 32u), ac[c]); s67 = vdotq_s32(s67, ampk_neon_ld_s8(wc + 48u), ac[c]);
    }
    float da = ampk_neon_f16_to_f32(ampk_load_u16(ab));
    *acc0 = vaddq_f32(*acc0, vmulq_f32(vcvtq_f32_s32(vpaddq_s32(s01, s23)), vmulq_n_f32(ampk_neon_f16x4_to_f32x4(ws_b), da)));
    *acc1 = vaddq_f32(*acc1, vmulq_f32(vcvtq_f32_s32(vpaddq_s32(s45, s67)), vmulq_n_f32(ampk_neon_f16x4_to_f32x4(ws_b + 8u), da)));
}
AMPK_NEON_NOINLINE static void dp_q8_l2_tok1(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[8]) {
    float32x4_t zf = vdupq_n_f32(0.0f), e0 = zf, e1 = zf, o0 = zf, o1 = zf; size_t b = 0u;
    AMPK_NEON_NOUNROLL for (; b + 2u <= nb; b += 2u) {
        if (b + 3u < nb) { ampk_neon_pf4(wq + (b + 2u) * 256u, 128u, 0u); __builtin_prefetch(ws + (b + 2u) * 16u, 0, 0); }
        dp_q8_l2_blk(wq + b * 256u, ws + b * 16u, a + b * AMPK_A8_32_BYTES, &e0, &e1);
        dp_q8_l2_blk(wq + (b + 1u) * 256u, ws + (b + 1u) * 16u, a + (b + 1u) * AMPK_A8_32_BYTES, &o0, &o1);
    }
    if (b < nb) dp_q8_l2_blk(wq + b * 256u, ws + b * 16u, a + b * AMPK_A8_32_BYTES, &e0, &e1);
    vst1q_f32(out, vaddq_f32(e0, o0)); vst1q_f32(out + 4u, vaddq_f32(e1, o1));
}
#endif

#if defined(AMPK_NEON_DOTPROD)
AMPK_NEON_COLD static inline
#else
AMPK_NEON_COLD_NOINLINE static
#endif
void n_q_l2_core(int is_q4, const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_zero_f32(out, m * 8u); return; }
    size_t w_stride = is_q4 ? 128u : 256u;
    for (size_t tk = 0u; tk < m; tk++) {
        float32x4_t zf = vdupq_n_f32(0.0f), e[2] = {zf, zf}, o[2] = {zf, zf};
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * w_stride, *ab = a_ptrs[tk] + b * AMPK_A8_32_BYTES;
            for (size_t h = 0u; h < 2u; h++) {
                size_t r0 = h * 4u; int8x16_t w0[4], w1[4];
                if (is_q4) n_q4_unpack4(n_l2_q4(wb, r0), n_l2_q4(wb, r0 + 1u), n_l2_q4(wb, r0 + 2u), n_l2_q4(wb, r0 + 3u), w0, w1);
                else {
                    w0[0] = n_l2_q8(wb, r0);      w1[0] = n_l2_q8(wb + 128u, r0);      w0[1] = n_l2_q8(wb, r0 + 1u); w1[1] = n_l2_q8(wb + 128u, r0 + 1u);
                    w0[2] = n_l2_q8(wb, r0 + 2u); w1[2] = n_l2_q8(wb + 128u, r0 + 2u); w0[3] = n_l2_q8(wb, r0 + 3u); w1[3] = n_l2_q8(wb + 128u, r0 + 3u);
                }
                float32x4_t term = n_q_tok_term(ab, ws + (b * 8u + r0) * 2u, is_q4, w0[0], w1[0], w0[1], w1[1], w0[2], w1[2], w0[3], w1[3]);
                if (b & 1u) o[h] = vaddq_f32(o[h], term); else e[h] = vaddq_f32(e[h], term);
            }
        }
        vst1q_f32(out + tk * 8u, vaddq_f32(e[0], o[0])); vst1q_f32(out + tk * 8u + 4u, vaddq_f32(e[1], o[1]));
    }
}

#define AMPK_NEON_DEF_Q(Q, IS_Q4) \
    AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_##Q##_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) { return n_q_l0_core(IS_Q4, w, a, nb); } \
    AMPK_NEON_COLD size_t AMPK_TIER_FN(ampk_dot_##Q##_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { n_q_l1_mt_core(IS_Q4, wq, ws, a, m, nb, o); return 0; } \
    AMPK_NEON_COLD size_t AMPK_TIER_FN(ampk_dot_##Q##_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float o[4]) { AMPK_TIER_FN(ampk_dot_##Q##_l1_mt_a8_32_)(wq, ws, &a, 1u, nb, o); return 0; }
AMPK_NEON_DEF_Q(q8_0, 0)
AMPK_NEON_DEF_Q(q4_0, 1)
#undef AMPK_NEON_DEF_Q
AMPK_NEON_COLD size_t AMPK_TIER_FN(ampk_dot_q8_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) {
#if defined(AMPK_NEON_DOTPROD)
    if (nb == 0u) { ampk_zero_f32(o, m * 8u); return 0; }
    for (size_t tk = 0u; tk < m; tk++) dp_q8_l2_tok1(wq, ws, a[tk], nb, o + tk * 8u);
#else
    n_q_l2_core(0, wq, ws, a, m, nb, o);
#endif
    return 0;
}
AMPK_NEON_COLD size_t AMPK_TIER_FN(ampk_dot_q4_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { n_q_l2_core(1, wq, ws, a, m, nb, o); return 0; }
static inline void n_q4k_tok1(const uint8_t *hb, const uint8_t *qb, const uint8_t *ab, uint8x16_t lm, int32x4_t z, float *acc) {
    int32_t sum_s = 0, sum_m = 0;
    AMPK_NEON_NOUNROLL for (unsigned p = 0u; p < 4u; p++) {
        uint8x16_t q0 = vld1q_u8(qb + p * 32u), q1 = vld1q_u8(qb + p * 32u + 16u);
        AMPK_NEON_NOUNROLL for (unsigned hi = 0u; hi < 2u; hi++) {
            int32_t sc, mn; ampk_q4_k_decode_sc_m(hb + 4, 2u * p + hi, &sc, &mn); const uint8_t *ap = ab + 20u + p * 64u + hi * 32u;
            int8x16_t w0 = vreinterpretq_s8_u8(hi ? vshrq_n_u8(q0, 4) : vandq_u8(q0, lm)), w1 = vreinterpretq_s8_u8(hi ? vshrq_n_u8(q1, 4) : vandq_u8(q1, lm));
            sum_s += sc * vaddvq_s32(n_dot16(n_dot16(z, w0, ampk_neon_ld_s8(ap)), w1, ampk_neon_ld_s8(ap + 16u)));
            sum_m += mn * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + hi) * 2u);
        }
    }
    float dw = ampk_neon_f16_to_f32(ampk_load_u16(hb)), dm = ampk_neon_f16_to_f32(ampk_load_u16(hb + 2)), da = ampk_bits_f32(ampk_load_u32(ab));
    *acc += ((float)sum_s * (dw * da) - (float)sum_m * (dm * da));
}
static inline void n_q6k_tok1(const uint8_t *hb, const uint8_t *qb, const uint8_t *ab, uint8x16_t m0f, uint8x16_t m03, int8x16_t c32, int32x4_t z, float *acc) {
    int32x4_t v_sum = z;
    AMPK_NEON_NOUNROLL for (unsigned idx = 0u; idx < 16u; idx++) {
        unsigned half = idx >> 3, is = (idx >> 2) & 1u, g = idx & 3u, o = is * 16u;
        uint8x16_t qh0 = vld1q_u8(qb + 128u + half * 32u + o), lv = vld1q_u8(qb + half * 64u + o + ((g & 1u) << 5));
        uint8x16_t lo = (g >= 2u) ? vshrq_n_u8(lv, 4) : vandq_u8(lv, m0f), hi = vandq_u8(vshlq_u8(qh0, vdupq_n_s8(-(int8_t)(g * 2u))), m03);
        int8x16_t qv = vsubq_s8(vreinterpretq_s8_u8(vorrq_u8(lo, vshlq_n_u8(hi, 4))), c32);
        v_sum = vmlaq_n_s32(v_sum, n_dot16(z, qv, ampk_neon_ld_s8(ab + 20u + half * 128u + o + g * 32u)), (int32_t)(int8_t)hb[half * 8u + is + g * 2u]);
    }
    *acc += (float)vaddvq_s32(v_sum) * (ampk_neon_f16_to_f32(ampk_load_u16(hb + 16)) * ampk_bits_f32(ampk_load_u32(ab)));
}
AMPK_NEON_COLD_NOINLINE static void n_qk_mt_core(int is_q6, const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qst, const uint8_t *const *a, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_zero_f32(out, m); return; }
    const uint8x16_t m0f = vdupq_n_u8(0x0Fu), m03 = vdupq_n_u8(0x03u); const int8x16_t c32 = vdupq_n_s8(32); const int32x4_t z = vdupq_n_s32(0);
    for (size_t t0 = 0u; t0 < m; t0++) {
        float acc[2] = {0.0f, 0.0f};
        for (size_t s = 0u; s < nb; s++) {
            const uint8_t *hb = hdr + s * hs, *qb = qs + s * qst, *ab = a[t0] + s * AMPK_A8_256_BYTES;
            if (is_q6) n_q6k_tok1(hb, qb, ab, m0f, m03, c32, z, &acc[s & 1u]); else n_q4k_tok1(hb, qb, ab, m0f, z, &acc[s & 1u]);
        }
        out[t0] = acc[0] + acc[1];
    }
}
AMPK_NEON_COLD_NOINLINE static float n_qk_1tok(int is_q6, const uint8_t *h, size_t hs, const uint8_t *q, size_t qs, const uint8_t *a, size_t nb) { float r = 0.0f; n_qk_mt_core(is_q6, h, hs, q, qs, &a, 1u, nb, &r); return r; }
#define AMPK_NEON_DEF_QK(NAME, IS_Q6, HO, QO, BB, HB, QB) \
    AMPK_NEON_COLD size_t AMPK_TIER_FN(ampk_dot_##NAME##_mt_a8_256_)(const uint8_t *h, size_t hs, const uint8_t *q, size_t qs, const uint8_t *const *a, size_t m, size_t nb, float *o) { n_qk_mt_core(IS_Q6, h, hs, q, qs, a, m, nb, o); return 0; } \
    AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_##NAME##_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) { return nb ? n_qk_1tok(IS_Q6, w + (HO), BB, w + (QO), BB, a, nb) : 0.0f; } \
    AMPK_NEON_COLD float AMPK_TIER_FN(ampk_dot_##NAME##_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) { return n_qk_1tok(IS_Q6, wh, HB, wq, QB, a, nb); }
AMPK_NEON_DEF_QK(q4_k, 0, 0u, 16u, AMPK_Q4_K_BYTES, AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES)
AMPK_NEON_DEF_QK(q6_k, 1, 192u, 0u, AMPK_Q6_K_BYTES, AMPK_Q6_K_HDR_BYTES, AMPK_Q6_K_Q_BYTES)
#undef AMPK_NEON_DEF_QK

#if defined(AMPK_NEON_DOTPROD)
void ampk_dot_q8_0_4r_a8_32_dotprod(const uint8_t *w, size_t wrs, const uint8_t *a, size_t nb, float out[4]) {
    if (nb == 0u) { vst1q_f32(out, vdupq_n_f32(0.0f)); return; }
    const int32x4_t z = vdupq_n_s32(0); float32x4_t ve = vdupq_n_f32(0.0f), vo = ve;
    const uint8_t *w0 = w, *w1 = w0 + wrs, *w2 = w1 + wrs, *w3 = w2 + wrs, *wr[4] = { w0, w1, w2, w3 }, *ab = a;
    AMPK_NEON_NOUNROLL for (size_t b = 0u; b < nb; b++) {
        if (b + 2u < nb) { AMPK_NEON_UNROLL_FULL for (unsigned r = 0u; r < 4u; r++) __builtin_prefetch(wr[r] + 2u * AMPK_Q8_0_BYTES, 0, 0); }
        int8x16_t a0 = ampk_neon_ld_s8(ab + 4u), a1 = ampk_neon_ld_s8(ab + 20u); int32x4_t s[4];
        AMPK_NEON_UNROLL_FULL for (unsigned r = 0u; r < 4u; r++) s[r] = vdotq_s32(vdotq_s32(z, ampk_neon_ld_s8(wr[r] + 2u), a0), ampk_neon_ld_s8(wr[r] + 18u), a1);
        float32x4_t vt = vmulq_f32(vcvtq_f32_s32(n_hsum4(s[0], s[1], s[2], s[3])), vmulq_n_f32(ampk_neon_f16x4_ptrs(wr[0], wr[1], wr[2], wr[3]), ampk_neon_f16_to_f32(ampk_load_u16(ab))));
        if (b & 1u) vo = vaddq_f32(vo, vt); else ve = vaddq_f32(ve, vt);
        if (b + 1u < nb) { AMPK_NEON_UNROLL_FULL for (unsigned r = 0u; r < 4u; r++) { wr[r] += AMPK_Q8_0_BYTES; } ab += AMPK_A8_32_BYTES; }
    }
    vst1q_f32(out, vaddq_f32(ve, vo));
}
AMPK_NEON_INLINE void dp_pf_rg(const uint8_t *qs, size_t qrs, size_t qo2, const uint8_t *hdr, size_t hrs) { ampk_neon_pf4(qs, qrs, qo2); __builtin_prefetch(hdr, 0, 0); __builtin_prefetch(hdr + 2u * hrs, 0, 0); }
AMPK_NEON_INLINE int32x4_t dp_q4k_d32(uint8x16_t b0, uint8x16_t b1, int8x16_t a0, int8x16_t a1, int hi, uint8x16_t lm, int32x4_t z) {
    uint8x16_t u0 = hi ? vshrq_n_u8(b0, 4) : vandq_u8(b0, lm), u1 = hi ? vshrq_n_u8(b1, 4) : vandq_u8(b1, lm);
    return vdotq_s32(vdotq_s32(z, vreinterpretq_s8_u8(u0), a0), vreinterpretq_s8_u8(u1), a1);
}
AMPK_NEON_NOINLINE static void dp_q4k_4r_tok1(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs, size_t n_rg, const uint8_t *a, size_t nb, float *out) {
    const uint8x16_t lm = vdupq_n_u8(0x0Fu), m3f = vdupq_n_u8(0x3Fu); const uint32x4_t mff = vdupq_n_u32(0xFFu); const int32x4_t z = vdupq_n_s32(0);
    for (size_t rg = 0u; rg < n_rg; rg++) {
        float32x4_t ve = vdupq_n_f32(0.0f), vo = ve; const uint8_t *hb = hdr, *qb = qs, *ab = a;
        if (rg + 1u < n_rg) dp_pf_rg(qs + 4u * qrs, qrs, 0u, hdr + 4u * hrs, hrs);
        for (size_t s = 0u; s < nb; s++) {
            if (s + 4u < nb) dp_pf_rg(qb + 4u * qst, qrs, 0u, hb + 4u * hs, hrs);
            const uint8_t *h0 = hb, *h1 = h0 + hrs, *h2 = h1 + hrs, *h3 = h2 + hrs, *q0 = qb, *q1 = q0 + qrs, *q2 = q1 + qrs, *q3 = q2 + qrs, *ap = ab + 20u;
            uint8x16_t u0 = vreinterpretq_u8_u32(n_u32x4_ptrs(h0 + 4u, h1 + 4u, h2 + 4u, h3 + 4u)), u2 = vreinterpretq_u8_u32(n_u32x4_ptrs(h0 + 12u, h1 + 12u, h2 + 12u, h3 + 12u));
            uint32x4_t sc_a = vreinterpretq_u32_u8(vandq_u8(u0, m3f)), sc_b = vreinterpretq_u32_u8(vsliq_n_u8(u2, vshrq_n_u8(u0, 6), 4));
            int32x4_t vss0 = z, vss1 = z, vss2 = z, vss3 = z;
#define DP_Q4K_2R(QA_, QB_, VA_, VB_, LA_, LB_) do { \
    uint8x16_t ba0_ = vld1q_u8(QA_), ba1_ = vld1q_u8((QA_) + 16u), bb0_ = vld1q_u8(QB_), bb1_ = vld1q_u8((QB_) + 16u); \
    (VA_) = vmlaq_laneq_s32((VA_), dp_q4k_d32(ba0_, ba1_, al0, al1, 0, lm, z), vsc0, LA_); (VB_) = vmlaq_laneq_s32((VB_), dp_q4k_d32(bb0_, bb1_, al0, al1, 0, lm, z), vsc0, LB_); \
    (VA_) = vmlaq_laneq_s32((VA_), dp_q4k_d32(ba0_, ba1_, ah0, ah1, 1, lm, z), vsc1, LA_); (VB_) = vmlaq_laneq_s32((VB_), dp_q4k_d32(bb0_, bb1_, ah0, ah1, 1, lm, z), vsc1, LB_); } while (0)
            AMPK_NEON_NOUNROLL for (unsigned p = 0u; p < 4u; p++) {
                int32x4_t vsc0 = vreinterpretq_s32_u32(vandq_u32(sc_a, mff)), vsc1 = vreinterpretq_s32_u32(vandq_u32(vshrq_n_u32(sc_a, 8), mff));
                sc_a = vsliq_n_u32(vshrq_n_u32(sc_a, 16), sc_b, 16); sc_b = vshrq_n_u32(sc_b, 16);
                int8x16_t al0 = ampk_neon_ld_s8(ap), al1 = ampk_neon_ld_s8(ap + 16u), ah0 = ampk_neon_ld_s8(ap + 32u), ah1 = ampk_neon_ld_s8(ap + 48u);
                DP_Q4K_2R(q0, q1, vss0, vss1, 0, 1); DP_Q4K_2R(q2, q3, vss2, vss3, 2, 3);
                if (p + 1u < 4u) { q0 += 32u; q1 += 32u; q2 += 32u; q3 += 32u; ap += 64u; }
            }
#undef DP_Q4K_2R
            int32x4_t vss = n_hsum4(vss0, vss1, vss2, vss3);
            uint8x16_t u1 = vreinterpretq_u8_u32(n_u32x4_ptrs(h0 + 8u, h1 + 8u, h2 + 8u, h3 + 8u)), mn_lo = vandq_u8(u1, m3f), mn_hi = vsliq_n_u8(vshrq_n_u8(u2, 4), vshrq_n_u8(u1, 6), 4);
            int16x8_t vbs = vreinterpretq_s16_u8(vld1q_u8(ab + 4u)); int16x4_t bsl = vget_low_s16(vbs), bsh = vget_high_s16(vbs);
            int16x8_t m01l = vreinterpretq_s16_u16(vmovl_u8(vget_low_u8(mn_lo))), m23l = vreinterpretq_s16_u16(vmovl_u8(vget_high_u8(mn_lo)));
            int16x8_t m01h = vreinterpretq_s16_u16(vmovl_u8(vget_low_u8(mn_hi))), m23h = vreinterpretq_s16_u16(vmovl_u8(vget_high_u8(mn_hi)));
            int32x4_t vsm = n_hsum4(vmlal_s16(vmull_s16(vget_low_s16(m01l), bsl), vget_low_s16(m01h), bsh), vmlal_s16(vmull_s16(vget_high_s16(m01l), bsl), vget_high_s16(m01h), bsh),
                                    vmlal_s16(vmull_s16(vget_low_s16(m23l), bsl), vget_low_s16(m23h), bsh), vmlal_s16(vmull_s16(vget_high_s16(m23l), bsl), vget_high_s16(m23h), bsh));
            float32x4_t vdw, vdm; ampk_neon_q4k_load_dm(h0, h1, h2, h3, &vdw, &vdm); float da = ampk_bits_f32(n_ld_u32(ab));
            float32x4_t vt = vsubq_f32(vmulq_f32(vcvtq_f32_s32(vss), vmulq_n_f32(vdw, da)), vmulq_f32(vcvtq_f32_s32(vsm), vmulq_n_f32(vdm, da)));
            if (s & 1u) vo = vaddq_f32(vo, vt); else ve = vaddq_f32(ve, vt);
            if (s + 1u < nb) { hb += hs; qb += qst; ab += AMPK_A8_256_BYTES; }
        }
        vst1q_f32(out, vaddq_f32(ve, vo)); if (rg + 1u < n_rg) { hdr += 4u * hrs; qs += 4u * qrs; out += 4u; }
    }
}
AMPK_NEON_INLINE int32x4_t dp_q6k_sc4(const uint8_t *hr) { return vshrq_n_s32(vshlq_n_s32(vreinterpretq_s32_u32(vmovl_u16(vreinterpret_u16_s8(vld1_s8((const int8_t *)hr)))), 24), 24); }
AMPK_NEON_INLINE void dp_q6k_qtr_2rows(int32x4_t *vs_a, int32x4_t *vs_b, const uint8_t *ql_a, const uint8_t *qh_a, const uint8_t *hr_a,
    size_t qrs, size_t hrs, int8x16_t aq0, int8x16_t aq1, int8x16_t aq2, int8x16_t aq3, int32x4_t vb32, uint8x16_t m30, uint8x16_t m3f, int32x4_t z) {
    const uint8_t *ql_b = ql_a + qrs, *qh_b = qh_a + qrs; int32x4_t sc_a = dp_q6k_sc4(hr_a), sc_b = dp_q6k_sc4(hr_a + hrs);
    int32x4_t va = vmlsq_s32(*vs_a, sc_a, vb32), vb = vmlsq_s32(*vs_b, sc_b, vb32);
#define DP_Q6K_PHASE(QLA_, QHA_, QLB_, QHB_, AQH_, AQL_, LH_, LL_) do { \
    int8x16_t rha_ = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(QHA_, m30), QLA_, 4)), rhb_ = vreinterpretq_s8_u8(vsraq_n_u8(vandq_u8(QHB_, m30), QLB_, 4)); \
    va = vmlaq_laneq_s32(va, vdotq_s32(z, rha_, AQH_), sc_a, LH_); vb = vmlaq_laneq_s32(vb, vdotq_s32(z, rhb_, AQH_), sc_b, LH_); \
    int8x16_t rla_ = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(QLA_, QHA_, 4), m3f)), rlb_ = vreinterpretq_s8_u8(vandq_u8(vsliq_n_u8(QLB_, QHB_, 4), m3f)); \
    va = vmlaq_laneq_s32(va, vdotq_s32(z, rla_, AQL_), sc_a, LL_); vb = vmlaq_laneq_s32(vb, vdotq_s32(z, rlb_, AQL_), sc_b, LL_); } while (0)
    uint8x16_t ql0_a = vld1q_u8(ql_a), qh0_a = vld1q_u8(qh_a), ql0_b = vld1q_u8(ql_b), qh0_b = vld1q_u8(qh_b);
    DP_Q6K_PHASE(ql0_a, qh0_a, ql0_b, qh0_b, aq2, aq0, 2, 0);
    uint8x16_t qh2_a = vshrq_n_u8(qh0_a, 2), ql1_a = vld1q_u8(ql_a + 32u), qh2_b = vshrq_n_u8(qh0_b, 2), ql1_b = vld1q_u8(ql_b + 32u);
    DP_Q6K_PHASE(ql1_a, qh2_a, ql1_b, qh2_b, aq3, aq1, 3, 1);
#undef DP_Q6K_PHASE
    *vs_a = va; *vs_b = vb;
}
static inline void dp_q6k_pre_b16(const uint8_t *a, size_t nb_pre, int16_t *b16) {
    AMPK_NEON_NOUNROLL for (size_t s = 0u; s < nb_pre; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES + 20u; int16_t *bp = b16 + (s << 4);
        AMPK_NEON_NOUNROLL for (unsigned k = 0u; k < 4u; k++) {
            const uint8_t *aq = ab + ((k >> 1) << 7) + ((k & 1u) << 4);
            int16x8_t b01 = vpaddq_s16(vpaddlq_s8(ampk_neon_ld_s8(aq)), vpaddlq_s8(ampk_neon_ld_s8(aq + 32u)));
            int16x8_t b23 = vpaddq_s16(vpaddlq_s8(ampk_neon_ld_s8(aq + 64u)), vpaddlq_s8(ampk_neon_ld_s8(aq + 96u)));
            int16x8_t b0123 = vpaddq_s16(b01, b23); vst1_s16(bp + (k << 2), vpadd_s16(vget_low_s16(b0123), vget_high_s16(b0123)));
        }
    }
}
AMPK_NEON_NOINLINE static void dp_q6k_4r_tok1(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs,
    size_t n_rg, const uint8_t *a, size_t nb, const int16_t *b16_pre, size_t nb_pre, float *out) {
    const uint8x16_t m30 = vdupq_n_u8(0x30u), m3f = vdupq_n_u8(0x3Fu); const int32x4_t z = vdupq_n_s32(0);
    for (size_t rg = 0u; rg < n_rg; rg++) {
        float32x4_t ve = vdupq_n_f32(0.0f), vo = ve; const uint8_t *hb = hdr, *qb = qs, *ab = a;
        if (rg + 1u < n_rg) dp_pf_rg(qs + 4u * qrs, qrs, 0u, hdr + 4u * hrs, hrs);
        for (size_t s = 0u; s < nb; s++) {
            if (s + 4u < nb) dp_pf_rg(qb + 4u * qst, qrs, 128u, hb + 4u * hs, hrs);
            int32x4_t vs0 = z, vs1 = z, vs2 = z, vs3 = z; const uint8_t *qb2 = qb + 2u * qrs, *hb2 = hb + 2u * hrs;
            const int16_t *bp = (b16_pre && s < nb_pre) ? (b16_pre + (s << 4)) : NULL;
            AMPK_NEON_NOUNROLL for (unsigned k = 0u; k < 4u; k++) {
                unsigned half = k >> 1, is = k & 1u, ql_o = (half << 6) + (is << 4), qh_o = 128u + (k << 4), sc_o = (half << 3) + is;
                const uint8_t *aq = ab + 20u + (half << 7) + (is << 4);
                int8x16_t aq0 = ampk_neon_ld_s8(aq), aq1 = ampk_neon_ld_s8(aq + 32u), aq2 = ampk_neon_ld_s8(aq + 64u), aq3 = ampk_neon_ld_s8(aq + 96u);
                int32x4_t vb32 = bp ? vshll_n_s16(vld1_s16(bp + (k << 2)), 5) : vshlq_n_s32(ampk_neon_sum4_s8x16(aq0, aq1, aq2, aq3), 5);
                dp_q6k_qtr_2rows(&vs0, &vs1, qb + ql_o, qb + qh_o, hb + sc_o, qrs, hrs, aq0, aq1, aq2, aq3, vb32, m30, m3f, z);
                dp_q6k_qtr_2rows(&vs2, &vs3, qb2 + ql_o, qb2 + qh_o, hb2 + sc_o, qrs, hrs, aq0, aq1, aq2, aq3, vb32, m30, m3f, z);
            }
            float32x4_t vdw = ampk_neon_f16x4_ptrs(hb + 16u, hb + hrs + 16u, hb2 + 16u, hb2 + hrs + 16u);
            float32x4_t vt = vmulq_f32(vcvtq_f32_s32(n_hsum4(vs0, vs1, vs2, vs3)), vmulq_n_f32(vdw, ampk_bits_f32(ampk_load_u32(ab))));
            if (s & 1u) vo = vaddq_f32(vo, vt); else ve = vaddq_f32(ve, vt);
            if (s + 1u < nb) { hb += hs; qb += qst; ab += AMPK_A8_256_BYTES; }
        }
        vst1q_f32(out, vaddq_f32(ve, vo)); if (rg + 1u < n_rg) { hdr += 4u * hrs; qs += 4u * qrs; out += 4u; }
    }
}
AMPK_NEON_COLD_NOINLINE static void dp_q6k_4r_tok1_pre(const uint8_t *h, size_t hs, size_t hrs, const uint8_t *q, size_t qst, size_t qrs, size_t n_rg, const uint8_t *a, size_t nb, float *o) {
    int16_t b16[16u * 16u]; size_t nb_pre = (nb < 16u) ? nb : 16u;
    dp_q6k_pre_b16(a, nb_pre, b16); dp_q6k_4r_tok1(h, hs, hrs, q, qst, qrs, n_rg, a, nb, b16, nb_pre, o);
}
AMPK_NEON_COLD_NOINLINE static void dp_qk_4r_loop(int is_q6, const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_zero_f32(out, n_rg * m * 4u); return; }
    if (is_q6 && m == 1u && n_rg > 1u) { dp_q6k_4r_tok1_pre(hdr, hs, hrs, qs, qst, qrs, n_rg, a[0], nb, out); return; }
    size_t outer = (m == 1u) ? 1u : n_rg, inner = (m == 1u) ? n_rg : 1u;
    for (size_t rg = 0u; rg < outer; rg++) {
        const uint8_t *hr = hdr + rg * 4u * hrs, *qr = qs + rg * 4u * qrs; float *dst = out + rg * m * 4u;
        for (size_t t0 = 0u; t0 < m; t0++) {
            if (is_q6) dp_q6k_4r_tok1(hr, hs, hrs, qr, qst, qrs, inner, a[t0], nb, NULL, 0u, dst + t0 * 4u);
            else       dp_q4k_4r_tok1(hr, hs, hrs, qr, qst, qrs, inner, a[t0], nb, dst + t0 * 4u);
        }
    }
}
AMPK_NEON_COLD void ampk_dot_q4_k_4r_a8_256_dotprod(const uint8_t *h, size_t hs, size_t hrs, const uint8_t *q, size_t qs, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *o) { dp_qk_4r_loop(0, h, hs, hrs, q, qs, qrs, n_rg, a, m, nb, o); }
AMPK_NEON_COLD void ampk_dot_q6_k_4r_a8_256_dotprod(const uint8_t *h, size_t hs, size_t hrs, const uint8_t *q, size_t qs, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *o) { dp_qk_4r_loop(1, h, hs, hrs, q, qs, qrs, n_rg, a, m, nb, o); }
#endif /* AMPK_NEON_DOTPROD */
#endif /* !AMPK_NEON_HELPERS_ONLY */
#endif /* AMPK_NEON_IMPL_H */
