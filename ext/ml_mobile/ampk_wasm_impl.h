/* WebAssembly SIMD128 and Relaxed-SIMD shared kernels (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3,
 * 5.3, 5.4, 5.5, 7.9 and 8.1). Each tier unit defines AMPK_WASM_TIER (wasm or wasm_relaxed) and, for
 * relaxed SIMD, AMPK_WASM_RELAXED, then includes this header once. Baseline SIMD128-only kernels
 * (A8_32, A8_256, Q8_0, Q6_K, f32) are emitted once in ampk_tier_wasm.c (built with -msimd128 only)
 * and shared by ampk_tier_wasm_relaxed.c (which emits only the Q4_0 and Q4_K kernels that use
 * i32x4.relaxed_dot_i8x16_i7x16_add_s; compiled with -ffp-contract=off so no relaxed floating-point
 * opcodes are emitted, as audited by test_kernel_builds.aln). */
#ifndef AMPK_WASM_IMPL_H
#define AMPK_WASM_IMPL_H

#include <wasm_simd128.h>

#include "ampk_kernels.h"

#define AMPK_WCAT2(a, b) a##b
#define AMPK_WCAT(a, b) AMPK_WCAT2(a, b)
#define AMPK_WTIER_FN(name) AMPK_WCAT(name, AMPK_WASM_TIER)

/* Horizontal sum of four signed 32-bit lanes. */
static inline int32_t ampk_wasm_hsum_i32(v128_t v) {
    v128_t s1 = wasm_i32x4_add(v, wasm_i32x4_shuffle(v, v, 2, 3, 0, 1));
    return wasm_i32x4_extract_lane(s1, 0) + wasm_i32x4_extract_lane(s1, 1);
}

/* Horizontal sum of four int32x4 vectors into one int32x4 [sum(s0), sum(s1), sum(s2), sum(s3)]. */
static inline v128_t ampk_wasm_hsum4_i32(v128_t s0, v128_t s1, v128_t s2, v128_t s3) {
    v128_t p01 = wasm_i32x4_add(wasm_i32x4_shuffle(s0, s1, 0, 1, 4, 5),
                                wasm_i32x4_shuffle(s0, s1, 2, 3, 6, 7));
    v128_t p23 = wasm_i32x4_add(wasm_i32x4_shuffle(s2, s3, 0, 1, 4, 5),
                                wasm_i32x4_shuffle(s2, s3, 2, 3, 6, 7));
    return wasm_i32x4_add(wasm_i32x4_shuffle(p01, p23, 0, 2, 4, 6),
                          wasm_i32x4_shuffle(p01, p23, 1, 3, 5, 7));
}

/* Cold fallback for zero/subnormal/inf/NaN f16 lanes in ampk_wasm_f16x4_to_f32x4. */
__attribute__((noinline))
static v128_t AMPK_WTIER_FN(ampk_wasm_f16x4_slow_)(const uint8_t *p) {
    return wasm_f32x4_make(
        ampk_f16_to_f32(ampk_load_u16(p)),
        ampk_f16_to_f32(ampk_load_u16(p + 2u)),
        ampk_f16_to_f32(ampk_load_u16(p + 4u)),
        ampk_f16_to_f32(ampk_load_u16(p + 6u)));
}

/* Fast SIMD128 f16x4 -> f32x4 when all 4 lanes are normal (exact fallback for zero/subnormal/inf/NaN). */
static inline v128_t ampk_wasm_f16x4_to_f32x4(const uint8_t *p) {
    v128_t h4 = wasm_u32x4_extend_low_u16x8(wasm_v128_load64_zero(p));
    v128_t ax = wasm_v128_and(h4, wasm_i32x4_splat(0x7FFF));
    v128_t non_norm = wasm_u32x4_ge(wasm_i32x4_sub(ax, wasm_i32x4_splat(0x0400)),
                                    wasm_i32x4_splat(0x7800));
    if (__builtin_expect(wasm_v128_any_true(non_norm), 0)) {
        return AMPK_WTIER_FN(ampk_wasm_f16x4_slow_)(p);
    }
    v128_t mag = wasm_i32x4_shl(wasm_i32x4_add(ax, wasm_i32x4_splat(0x1C000)), 13);
    v128_t sign = wasm_i32x4_shl(wasm_v128_and(h4, wasm_i32x4_splat(0x8000)), 16);
    return wasm_v128_or(sign, mag);
}

/* Exact int32 sum of 16 signed int8 products (SIMD128, Section 8.1): extmul_low/high + extadd_pairwise. */
static inline v128_t ampk_wasm_dot16_s8(v128_t acc, v128_t a, v128_t b) {
    v128_t lo = wasm_i16x8_extmul_low_i8x16(a, b);
    v128_t hi = wasm_i16x8_extmul_high_i8x16(a, b);
    v128_t p = wasm_i32x4_add(wasm_i32x4_extadd_pairwise_i16x8(lo),
                              wasm_i32x4_extadd_pairwise_i16x8(hi));
    return wasm_i32x4_add(acc, p);
}

/* Exact int32 sum of 16 products: signed int8 a with unsigned 7-bit b in [0, 15] (Theorem B11). */
static inline v128_t ampk_wasm_dot16_s8_u4(v128_t acc, v128_t a_s8, v128_t b_u4) {
#if defined(AMPK_WASM_RELAXED)
    return wasm_i32x4_relaxed_dot_i8x16_i7x16_add(a_s8, b_u4, acc);
#else
    return ampk_wasm_dot16_s8(acc, a_s8, b_u4);
#endif
}

/* Scalar block accumulation step: p = f32(isum) * (dw * da), folded into acc[b & 1]. */
static inline void ampk_wasm_block_step(float acc[2], size_t b, int32_t isum,
                                        const uint8_t *wb, const uint8_t *ab) {
    float dw = ampk_f16_to_f32(ampk_load_u16(wb));
    float da = ampk_f16_to_f32(ampk_load_u16(ab));
    float p = (float)isum * (dw * da);
    acc[b & 1u] += p;
}

/* Load two 8-byte chunks into one 16-byte v128 vector. */
static inline v128_t ampk_wasm_load2x8(const uint8_t *p0, const uint8_t *p1) {
    v128_t v = wasm_v128_load64_zero(p0);
    return wasm_v128_load64_lane(p1, v, 1);
}

#if !defined(AMPK_WASM_RELAXED)

/* Scan n_vec4 * 4 floats for non-finite bits and max magnitude bits; returns 0 on non-finite. */
static inline int ampk_wasm_scan_amax(const float *x, int n_vec4, uint32_t *out_amax_bits) {
    v128_t bad = wasm_i32x4_splat(0);
    v128_t mag = wasm_i32x4_splat(0);
    const v128_t expo = wasm_i32x4_splat(0x7F800000);
    const v128_t abs_mask = wasm_i32x4_splat(0x7FFFFFFF);
    for (int i = 0; i < n_vec4; i++) {
        v128_t u = wasm_v128_load(x + 4 * i);
        bad = wasm_v128_or(bad, wasm_i32x4_eq(wasm_v128_and(u, expo), expo));
        mag = wasm_u32x4_max(mag, wasm_v128_and(u, abs_mask));
    }
    if (wasm_v128_any_true(bad)) return 0;
    v128_t m1 = wasm_u32x4_max(mag, wasm_i32x4_shuffle(mag, mag, 2, 3, 0, 1));
    v128_t m2 = wasm_u32x4_max(m1, wasm_i32x4_shuffle(m1, m1, 1, 0, 3, 2));
    *out_amax_bits = (uint32_t)wasm_u32x4_extract_lane(m2, 0);
    return 1;
}

/* Quantize 32 finite floats with multiplier id using IEEE-754 RNE (f32x4.nearest), returning exact sum. */
static inline int32_t ampk_wasm_quant32(const float *x, float id, uint8_t *dst) {
    const v128_t vid = wasm_f32x4_splat(id);
    const v128_t lo = wasm_i32x4_splat(-127);
    const v128_t hi = wasm_i32x4_splat(127);
    v128_t sum = wasm_i32x4_splat(0);
    for (int i = 0; i < 8; i += 4) {
        v128_t q0 = wasm_i32x4_min(wasm_i32x4_max(wasm_i32x4_trunc_sat_f32x4(
                        wasm_f32x4_nearest(wasm_f32x4_mul(wasm_v128_load(x + 4 * i), vid))), lo), hi);
        v128_t q1 = wasm_i32x4_min(wasm_i32x4_max(wasm_i32x4_trunc_sat_f32x4(
                        wasm_f32x4_nearest(wasm_f32x4_mul(wasm_v128_load(x + 4 * i + 4), vid))), lo), hi);
        v128_t q2 = wasm_i32x4_min(wasm_i32x4_max(wasm_i32x4_trunc_sat_f32x4(
                        wasm_f32x4_nearest(wasm_f32x4_mul(wasm_v128_load(x + 4 * i + 8), vid))), lo), hi);
        v128_t q3 = wasm_i32x4_min(wasm_i32x4_max(wasm_i32x4_trunc_sat_f32x4(
                        wasm_f32x4_nearest(wasm_f32x4_mul(wasm_v128_load(x + 4 * i + 12), vid))), lo), hi);
        sum = wasm_i32x4_add(sum, wasm_i32x4_add(wasm_i32x4_add(q0, q1), wasm_i32x4_add(q2, q3)));
        v128_t p01 = wasm_i16x8_narrow_i32x4(q0, q1);
        v128_t p23 = wasm_i16x8_narrow_i32x4(q2, q3);
        wasm_v128_store(dst + 4 * i, wasm_i8x16_narrow_i16x8(p01, p23));
    }
    return ampk_wasm_hsum_i32(sum);
}

int ampk_quant_a8_32_wasm(const float *x, size_t k, uint8_t *out) {
    if (k % 32 != 0) return AMPK_ERR_ARG;
    for (size_t b = 0; b < k / 32; b++) {
        uint32_t amax_bits = 0u;
        uint8_t *blk = out + b * AMPK_A8_32_BYTES;
        if (!ampk_wasm_scan_amax(x + b * 32, 8, &amax_bits)) return AMPK_ERR_NONFINITE;
        float amax = ampk_bits_f32(amax_bits);
        uint16_t h = ampk_f32_to_f16(amax / 127.0f);
        if (h == 0x7C00u) return AMPK_ERR_RANGE;
        if (h == 0) {
            AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES);
        } else {
            int32_t s = ampk_wasm_quant32(x + b * 32, 127.0f / amax, blk + 4);
            ampk_store_u16(blk, h);
            ampk_store_u16(blk + 2, (uint16_t)(int16_t)s);
        }
    }
    return AMPK_OK;
}

int ampk_quant_a8_256_wasm(const float *x, size_t k, uint8_t *out) {
    if (k % 256 != 0) return AMPK_ERR_ARG;
    for (size_t b = 0; b < k / 256; b++) {
        uint32_t amax_bits = 0u;
        uint8_t *blk = out + b * AMPK_A8_256_BYTES;
        if (!ampk_wasm_scan_amax(x + b * 256, 64, &amax_bits)) return AMPK_ERR_NONFINITE;
        if (amax_bits > AMPK_A8_256_MAX_BITS) return AMPK_ERR_RANGE;
        if (amax_bits < AMPK_A8_256_MIN_BITS) {
            AMPK_MEMSET(blk, 0, AMPK_A8_256_BYTES);
        } else {
            float amax = ampk_bits_f32(amax_bits);
            float d = amax / 127.0f;
            float id = 127.0f / amax;
            ampk_store_u32(blk, ampk_f32_bits(d));
            for (int g = 0; g < 8; g++) {
                int32_t bs = ampk_wasm_quant32(x + b * 256 + g * 32, id, blk + 20 + g * 32);
                ampk_store_u16(blk + 4 + g * 2, (uint16_t)(int16_t)bs);
            }
        }
    }
    return AMPK_OK;
}

float ampk_dot_f32_wasm(const float *x, const float *y, size_t n) {
    v128_t p03 = wasm_f32x4_splat(0.0f), p47 = wasm_f32x4_splat(0.0f);
    size_t e = 0;
    for (; e + 8 <= n; e += 8) {
        p03 = wasm_f32x4_add(p03, wasm_f32x4_mul(wasm_v128_load(x + e), wasm_v128_load(y + e)));
        p47 = wasm_f32x4_add(p47, wasm_f32x4_mul(wasm_v128_load(x + e + 4), wasm_v128_load(y + e + 4)));
    }
    float p[8];
    wasm_v128_store(p, p03);
    wasm_v128_store(p + 4, p47);
    for (size_t j = 0; e < n; e++, j++) {
        float prod = x[e] * y[e];
        p[j] += prod;
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

float ampk_dot_q8_0_a8_32_wasm(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q8_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        v128_t s = wasm_i32x4_splat(0);
        s = ampk_wasm_dot16_s8(s, wasm_v128_load(wb + 2), wasm_v128_load(ab + 4));
        s = ampk_wasm_dot16_s8(s, wasm_v128_load(wb + 18), wasm_v128_load(ab + 20));
        ampk_wasm_block_step(acc, b, ampk_wasm_hsum_i32(s), wb, ab);
    }
    return acc[0] + acc[1];
}

/* One 4-row Layout-1 Q8_0 block term: f32x4(isum) * (dw * da), zero FMA. */
static inline v128_t ampk_wasm_q8_l1_block(const uint8_t *wq_b, const uint8_t *ws_b, const uint8_t *ab) {
    v128_t a0 = wasm_v128_load(ab + 4);
    v128_t a1 = wasm_v128_load(ab + 20);
    v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
    v128_t z = wasm_i32x4_splat(0);
    v128_t s0 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_v128_load(wq_b + 0u), a0), wasm_v128_load(wq_b + 16u), a1);
    v128_t s1 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_v128_load(wq_b + 32u), a0), wasm_v128_load(wq_b + 48u), a1);
    v128_t s2 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_v128_load(wq_b + 64u), a0), wasm_v128_load(wq_b + 80u), a1);
    v128_t s3 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_v128_load(wq_b + 96u), a0), wasm_v128_load(wq_b + 112u), a1);
    v128_t sums = ampk_wasm_hsum4_i32(s0, s1, s2, s3);
    v128_t dw = ampk_wasm_f16x4_to_f32x4(ws_b);
    return wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums), wasm_f32x4_mul(dw, vda));
}

void ampk_dot_q8_0_l1_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
    v128_t acc0 = wasm_f32x4_splat(0.0f), acc1 = wasm_f32x4_splat(0.0f);
    for (size_t b = 0; b < nb; b++) {
        v128_t term = ampk_wasm_q8_l1_block(wq + b * 128u, ws + b * 8u, a + b * AMPK_A8_32_BYTES);
        if (b & 1u) acc1 = wasm_f32x4_add(acc1, term);
        else acc0 = wasm_f32x4_add(acc0, term);
    }
    wasm_v128_store(out, wasm_f32x4_add(acc0, acc1));
}

/* One 4-row x mt-token Layout-2 Q8_0 block step into parity accumulator acc[0..mt-1]. */
static inline void ampk_wasm_q8_l2_step(v128_t acc[8], const uint8_t *wb, const uint8_t *ws_r0,
                                        const uint8_t *const *a_tile, size_t mt, size_t b, size_t r0) {
    v128_t w00 = ampk_wasm_load2x8(wb + (r0 + 0u) * 8u, wb + 64u + (r0 + 0u) * 8u);
    v128_t w10 = ampk_wasm_load2x8(wb + 128u + (r0 + 0u) * 8u, wb + 192u + (r0 + 0u) * 8u);
    v128_t w01 = ampk_wasm_load2x8(wb + (r0 + 1u) * 8u, wb + 64u + (r0 + 1u) * 8u);
    v128_t w11 = ampk_wasm_load2x8(wb + 128u + (r0 + 1u) * 8u, wb + 192u + (r0 + 1u) * 8u);
    v128_t w02 = ampk_wasm_load2x8(wb + (r0 + 2u) * 8u, wb + 64u + (r0 + 2u) * 8u);
    v128_t w12 = ampk_wasm_load2x8(wb + 128u + (r0 + 2u) * 8u, wb + 192u + (r0 + 2u) * 8u);
    v128_t w03 = ampk_wasm_load2x8(wb + (r0 + 3u) * 8u, wb + 64u + (r0 + 3u) * 8u);
    v128_t w13 = ampk_wasm_load2x8(wb + 128u + (r0 + 3u) * 8u, wb + 192u + (r0 + 3u) * 8u);
    v128_t dw = ampk_wasm_f16x4_to_f32x4(ws_r0);
    v128_t z = wasm_i32x4_splat(0);
    for (size_t tk = 0; tk < mt; tk++) {
        const uint8_t *ab = a_tile[tk] + b * AMPK_A8_32_BYTES;
        v128_t a0 = wasm_v128_load(ab + 4);
        v128_t a1 = wasm_v128_load(ab + 20);
        v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
        v128_t s0 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, w00, a0), w10, a1);
        v128_t s1 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, w01, a0), w11, a1);
        v128_t s2 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, w02, a0), w12, a1);
        v128_t s3 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, w03, a0), w13, a1);
        v128_t sums = ampk_wasm_hsum4_i32(s0, s1, s2, s3);
        acc[tk] = wasm_f32x4_add(acc[tk], wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums), wasm_f32x4_mul(dw, vda)));
    }
}

void ampk_dot_q8_0_l2_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    for (size_t t0 = 0; t0 < m; t0 += 8u) {
        size_t mt = (m - t0 < 8u) ? (m - t0) : 8u;
        for (size_t r0 = 0; r0 < 8u; r0 += 4u) {
            v128_t acc[2][8];
            for (size_t tk = 0; tk < 8u; tk++) {
                acc[0][tk] = wasm_f32x4_splat(0.0f);
                acc[1][tk] = wasm_f32x4_splat(0.0f);
            }
            for (size_t b = 0; b < nb; b++) {
                ampk_wasm_q8_l2_step(acc[b & 1u], wq + b * 256u, ws + (b * 8u + r0) * 2u, a_ptrs + t0, mt, b, r0);
            }
            for (size_t tk = 0; tk < mt; tk++) {
                wasm_v128_store(out + (t0 + tk) * 8u + r0, wasm_f32x4_add(acc[0][tk], acc[1][tk]));
            }
        }
    }
}

__attribute__((noinline))
static float ampk_wasm_dot_q6_k_strided(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
                                        size_t q_stride, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    const v128_t m0f = wasm_u8x16_splat(0x0Fu);
    const v128_t m03 = wasm_u8x16_splat(0x03u);
    const v128_t c32 = wasm_i8x16_splat(32);
    for (size_t s = 0; s < nb; s++) {
        const uint8_t *hb = hdr + s * h_stride;
        const uint8_t *qb = qs + s * q_stride;
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES;
        int32_t sum_s = 0;
        for (unsigned half = 0; half < 2u; half++) {
            const uint8_t *ql = qb + half * 64u;
            const uint8_t *qh = qb + 128u + half * 32u;
            const uint8_t *sc = hb + half * 8u;
            const uint8_t *aq = ab + 20u + half * 128u;
            for (unsigned is = 0; is < 2u; is++) {
                unsigned o = is * 16u;
                v128_t ql0 = wasm_v128_load(ql + o);
                v128_t ql1 = wasm_v128_load(ql + o + 32u);
                v128_t qh0 = wasm_v128_load(qh + o);
                v128_t z = wasm_i32x4_splat(0);
                v128_t q1 = wasm_i8x16_sub(wasm_v128_or(wasm_v128_and(ql0, m0f),
                                                        wasm_i8x16_shl(wasm_v128_and(qh0, m03), 4)), c32);
                int32_t d0 = ampk_wasm_hsum_i32(ampk_wasm_dot16_s8(z, q1, wasm_v128_load(aq + o)));
                v128_t q2 = wasm_i8x16_sub(wasm_v128_or(wasm_v128_and(ql1, m0f),
                                                        wasm_i8x16_shl(wasm_v128_and(wasm_u8x16_shr(qh0, 2), m03), 4)), c32);
                int32_t d2 = ampk_wasm_hsum_i32(ampk_wasm_dot16_s8(z, q2, wasm_v128_load(aq + o + 32u)));
                v128_t q3 = wasm_i8x16_sub(wasm_v128_or(wasm_u8x16_shr(ql0, 4),
                                                        wasm_i8x16_shl(wasm_v128_and(wasm_u8x16_shr(qh0, 4), m03), 4)), c32);
                int32_t d4 = ampk_wasm_hsum_i32(ampk_wasm_dot16_s8(z, q3, wasm_v128_load(aq + o + 64u)));
                v128_t q4 = wasm_i8x16_sub(wasm_v128_or(wasm_u8x16_shr(ql1, 4),
                                                        wasm_i8x16_shl(wasm_u8x16_shr(qh0, 6), 4)), c32);
                int32_t d6 = ampk_wasm_hsum_i32(ampk_wasm_dot16_s8(z, q4, wasm_v128_load(aq + o + 96u)));
                sum_s += (int32_t)(int8_t)sc[is] * d0 + (int32_t)(int8_t)sc[is + 2u] * d2 +
                         (int32_t)(int8_t)sc[is + 4u] * d4 + (int32_t)(int8_t)sc[is + 6u] * d6;
            }
        }
        float dw = ampk_f16_to_f32(ampk_load_u16(hb + 16));
        float da = ampk_bits_f32(ampk_load_u32(ab));
        acc[s & 1u] += (float)sum_s * (dw * da);
    }
    return acc[0] + acc[1];
}

float ampk_dot_q6_k_a8_256_wasm(const uint8_t *w, const uint8_t *a, size_t nb) {
    if (nb == 0u) return 0.0f;
    return ampk_wasm_dot_q6_k_strided(w + 192, AMPK_Q6_K_BYTES, w, AMPK_Q6_K_BYTES, a, nb);
}

float ampk_dot_q6_k_l3_a8_256_wasm(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) {
    return ampk_wasm_dot_q6_k_strided(wh, AMPK_Q6_K_HDR_BYTES, wq, AMPK_Q6_K_Q_BYTES, a, nb);
}

#endif /* !AMPK_WASM_RELAXED */

/* ---- Q4_0 and Q4_K kernels (SIMD128 vs Relaxed-SIMD i32x4.relaxed_dot_i8x16_i7x16_add_s) ---- */

float AMPK_WTIER_FN(ampk_dot_q4_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    const v128_t low_mask = wasm_u8x16_splat(0x0Fu);
#if !defined(AMPK_WASM_RELAXED)
    const v128_t eight = wasm_i8x16_splat(8);
#endif
    for (size_t b = 0; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q4_0_BYTES;
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        v128_t packed = wasm_v128_load(wb + 2);
        v128_t a0 = wasm_v128_load(ab + 4);
        v128_t a1 = wasm_v128_load(ab + 20);
#if defined(AMPK_WASM_RELAXED)
        v128_t n_lo = wasm_v128_and(packed, low_mask);
        v128_t n_hi = wasm_u8x16_shr(packed, 4);
        v128_t s = ampk_wasm_dot16_s8_u4(wasm_i32x4_splat(0), a0, n_lo);
        s = ampk_wasm_dot16_s8_u4(s, a1, n_hi);
        int32_t as = (int32_t)(int16_t)ampk_load_u16(ab + 2);
        int32_t isum = ampk_wasm_hsum_i32(s) - 8 * as;
#else
        v128_t w_lo = wasm_i8x16_sub(wasm_v128_and(packed, low_mask), eight);
        v128_t w_hi = wasm_i8x16_sub(wasm_u8x16_shr(packed, 4), eight);
        v128_t s = ampk_wasm_dot16_s8(wasm_i32x4_splat(0), w_lo, a0);
        s = ampk_wasm_dot16_s8(s, w_hi, a1);
        int32_t isum = ampk_wasm_hsum_i32(s);
#endif
        ampk_wasm_block_step(acc, b, isum, wb, ab);
    }
    return acc[0] + acc[1];
}

/* One 4-row Layout-1 XOR-0x88 Q4_0 block term (SIMD128 exact >> 4; Relaxed-SIMD bias subtract). */
static inline v128_t ampk_wasm_q4_l1_block(const uint8_t *wq_b, const uint8_t *ws_b, const uint8_t *ab) {
    v128_t a0 = wasm_v128_load(ab + 4);
    v128_t a1 = wasm_v128_load(ab + 20);
    v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
    v128_t z = wasm_i32x4_splat(0);
    v128_t p0 = wasm_v128_load(wq_b + 0u), p1 = wasm_v128_load(wq_b + 16u);
    v128_t p2 = wasm_v128_load(wq_b + 32u), p3 = wasm_v128_load(wq_b + 48u);
#if defined(AMPK_WASM_RELAXED)
    const v128_t x88 = wasm_u8x16_splat(0x88u);
    const v128_t m0f = wasm_u8x16_splat(0x0Fu);
    v128_t r0 = wasm_v128_xor(p0, x88), r1 = wasm_v128_xor(p1, x88);
    v128_t r2 = wasm_v128_xor(p2, x88), r3 = wasm_v128_xor(p3, x88);
    v128_t s0 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wasm_v128_and(r0, m0f)), a1, wasm_u8x16_shr(r0, 4));
    v128_t s1 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wasm_v128_and(r1, m0f)), a1, wasm_u8x16_shr(r1, 4));
    v128_t s2 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wasm_v128_and(r2, m0f)), a1, wasm_u8x16_shr(r2, 4));
    v128_t s3 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wasm_v128_and(r3, m0f)), a1, wasm_u8x16_shr(r3, 4));
    v128_t bias = wasm_i32x4_splat(8 * (int32_t)(int16_t)ampk_load_u16(ab + 2));
    v128_t sums = wasm_i32x4_sub(ampk_wasm_hsum4_i32(s0, s1, s2, s3), bias);
#else
    const v128_t hi_mask = wasm_u8x16_splat(0xF0u);
    v128_t s0 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_i8x16_shl(p0, 4), a0), wasm_v128_and(p0, hi_mask), a1);
    v128_t s1 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_i8x16_shl(p1, 4), a0), wasm_v128_and(p1, hi_mask), a1);
    v128_t s2 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_i8x16_shl(p2, 4), a0), wasm_v128_and(p2, hi_mask), a1);
    v128_t s3 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wasm_i8x16_shl(p3, 4), a0), wasm_v128_and(p3, hi_mask), a1);
    v128_t sums = wasm_i32x4_shr(ampk_wasm_hsum4_i32(s0, s1, s2, s3), 4);
#endif
    v128_t dw = ampk_wasm_f16x4_to_f32x4(ws_b);
    return wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums), wasm_f32x4_mul(dw, vda));
}

void AMPK_WTIER_FN(ampk_dot_q4_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a,
                                           size_t nb, float out[4]) {
    v128_t acc0 = wasm_f32x4_splat(0.0f), acc1 = wasm_f32x4_splat(0.0f);
    for (size_t b = 0; b < nb; b++) {
        v128_t term = ampk_wasm_q4_l1_block(wq + b * 64u, ws + b * 8u, a + b * AMPK_A8_32_BYTES);
        if (b & 1u) acc1 = wasm_f32x4_add(acc1, term);
        else acc0 = wasm_f32x4_add(acc0, term);
    }
    wasm_v128_store(out, wasm_f32x4_add(acc0, acc1));
}

/* One 4-row x mt-token Layout-2 XOR-0x88 Q4_0 block step into parity accumulator acc[0..mt-1]. */
static inline void ampk_wasm_q4_l2_step(v128_t acc[8], const uint8_t *wb, const uint8_t *ws_r0,
                                        const uint8_t *const *a_tile, size_t mt, size_t b, size_t r0) {
    v128_t p0 = ampk_wasm_load2x8(wb + (r0 + 0u) * 8u, wb + 64u + (r0 + 0u) * 8u);
    v128_t p1 = ampk_wasm_load2x8(wb + (r0 + 1u) * 8u, wb + 64u + (r0 + 1u) * 8u);
    v128_t p2 = ampk_wasm_load2x8(wb + (r0 + 2u) * 8u, wb + 64u + (r0 + 2u) * 8u);
    v128_t p3 = ampk_wasm_load2x8(wb + (r0 + 3u) * 8u, wb + 64u + (r0 + 3u) * 8u);
#if defined(AMPK_WASM_RELAXED)
    const v128_t x88 = wasm_u8x16_splat(0x88u);
    const v128_t m0f = wasm_u8x16_splat(0x0Fu);
    v128_t r0v = wasm_v128_xor(p0, x88), r1v = wasm_v128_xor(p1, x88);
    v128_t r2v = wasm_v128_xor(p2, x88), r3v = wasm_v128_xor(p3, x88);
    v128_t wlo0 = wasm_v128_and(r0v, m0f), whi0 = wasm_u8x16_shr(r0v, 4);
    v128_t wlo1 = wasm_v128_and(r1v, m0f), whi1 = wasm_u8x16_shr(r1v, 4);
    v128_t wlo2 = wasm_v128_and(r2v, m0f), whi2 = wasm_u8x16_shr(r2v, 4);
    v128_t wlo3 = wasm_v128_and(r3v, m0f), whi3 = wasm_u8x16_shr(r3v, 4);
#else
    const v128_t hi_mask = wasm_u8x16_splat(0xF0u);
    v128_t wlo0 = wasm_i8x16_shl(p0, 4), whi0 = wasm_v128_and(p0, hi_mask);
    v128_t wlo1 = wasm_i8x16_shl(p1, 4), whi1 = wasm_v128_and(p1, hi_mask);
    v128_t wlo2 = wasm_i8x16_shl(p2, 4), whi2 = wasm_v128_and(p2, hi_mask);
    v128_t wlo3 = wasm_i8x16_shl(p3, 4), whi3 = wasm_v128_and(p3, hi_mask);
#endif
    v128_t dw = ampk_wasm_f16x4_to_f32x4(ws_r0);
    v128_t z = wasm_i32x4_splat(0);
    for (size_t tk = 0; tk < mt; tk++) {
        const uint8_t *ab = a_tile[tk] + b * AMPK_A8_32_BYTES;
        v128_t a0 = wasm_v128_load(ab + 4);
        v128_t a1 = wasm_v128_load(ab + 20);
        v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
#if defined(AMPK_WASM_RELAXED)
        v128_t s0 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wlo0), a1, whi0);
        v128_t s1 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wlo1), a1, whi1);
        v128_t s2 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wlo2), a1, whi2);
        v128_t s3 = ampk_wasm_dot16_s8_u4(ampk_wasm_dot16_s8_u4(z, a0, wlo3), a1, whi3);
        v128_t bias = wasm_i32x4_splat(8 * (int32_t)(int16_t)ampk_load_u16(ab + 2));
        v128_t sums = wasm_i32x4_sub(ampk_wasm_hsum4_i32(s0, s1, s2, s3), bias);
#else
        v128_t s0 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wlo0, a0), whi0, a1);
        v128_t s1 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wlo1, a0), whi1, a1);
        v128_t s2 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wlo2, a0), whi2, a1);
        v128_t s3 = ampk_wasm_dot16_s8(ampk_wasm_dot16_s8(z, wlo3, a0), whi3, a1);
        v128_t sums = wasm_i32x4_shr(ampk_wasm_hsum4_i32(s0, s1, s2, s3), 4);
#endif
        acc[tk] = wasm_f32x4_add(acc[tk], wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums), wasm_f32x4_mul(dw, vda)));
    }
}

void AMPK_WTIER_FN(ampk_dot_q4_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                           size_t m, size_t nb, float *out) {
    for (size_t t0 = 0; t0 < m; t0 += 8u) {
        size_t mt = (m - t0 < 8u) ? (m - t0) : 8u;
        for (size_t r0 = 0; r0 < 8u; r0 += 4u) {
            v128_t acc[2][8];
            for (size_t tk = 0; tk < 8u; tk++) {
                acc[0][tk] = wasm_f32x4_splat(0.0f);
                acc[1][tk] = wasm_f32x4_splat(0.0f);
            }
            for (size_t b = 0; b < nb; b++) {
                ampk_wasm_q4_l2_step(acc[b & 1u], wq + b * 128u, ws + (b * 8u + r0) * 2u, a_ptrs + t0, mt, b, r0);
            }
            for (size_t tk = 0; tk < mt; tk++) {
                wasm_v128_store(out + (t0 + tk) * 8u + r0, wasm_f32x4_add(acc[0][tk], acc[1][tk]));
            }
        }
    }
}

__attribute__((noinline))
static float AMPK_WTIER_FN(ampk_wasm_dot_q4_k_strided_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
                                                        size_t q_stride, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    const v128_t m0f = wasm_u8x16_splat(0x0Fu);
    for (size_t s = 0; s < nb; s++) {
        const uint8_t *hb = hdr + s * h_stride;
        const uint8_t *qb = qs + s * q_stride;
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES;
        int32_t sum_s = 0, sum_m = 0;
        for (unsigned p = 0; p < 4u; p++) {
            int32_t sc0, m0, sc1, m1;
            ampk_q4_k_decode_sc_m(hb + 4, 2u * p, &sc0, &m0);
            ampk_q4_k_decode_sc_m(hb + 4, 2u * p + 1u, &sc1, &m1);
            const uint8_t *qp = qb + p * 32u;
            const uint8_t *ap0 = ab + 20u + p * 64u;
            const uint8_t *ap1 = ap0 + 32u;
            v128_t q0 = wasm_v128_load(qp);
            v128_t q1 = wasm_v128_load(qp + 16);
            v128_t d0 = ampk_wasm_dot16_s8_u4(wasm_i32x4_splat(0), wasm_v128_load(ap0), wasm_v128_and(q0, m0f));
            d0 = ampk_wasm_dot16_s8_u4(d0, wasm_v128_load(ap0 + 16), wasm_v128_and(q1, m0f));
            v128_t d1 = ampk_wasm_dot16_s8_u4(wasm_i32x4_splat(0), wasm_v128_load(ap1), wasm_u8x16_shr(q0, 4));
            d1 = ampk_wasm_dot16_s8_u4(d1, wasm_v128_load(ap1 + 16), wasm_u8x16_shr(q1, 4));
            int32_t bs0 = (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p) * 2u);
            int32_t bs1 = (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + 1u) * 2u);
            sum_s += sc0 * ampk_wasm_hsum_i32(d0) + sc1 * ampk_wasm_hsum_i32(d1);
            sum_m += m0 * bs0 + m1 * bs1;
        }
        float dw = ampk_f16_to_f32(ampk_load_u16(hb));
        float dmin = ampk_f16_to_f32(ampk_load_u16(hb + 2));
        float da = ampk_bits_f32(ampk_load_u32(ab));
        float t1 = (float)sum_s * (dw * da);
        float t2 = (float)sum_m * (dmin * da);
        acc[s & 1u] += (t1 - t2);
    }
    return acc[0] + acc[1];
}

float AMPK_WTIER_FN(ampk_dot_q4_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    if (nb == 0u) return 0.0f;
    return AMPK_WTIER_FN(ampk_wasm_dot_q4_k_strided_)(w, AMPK_Q4_K_BYTES, w + 16, AMPK_Q4_K_BYTES, a, nb);
}

float AMPK_WTIER_FN(ampk_dot_q4_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) {
    return AMPK_WTIER_FN(ampk_wasm_dot_q4_k_strided_)(wh, AMPK_Q4_K_HDR_BYTES, wq, AMPK_Q4_K_Q_BYTES, a, nb);
}

#endif /* AMPK_WASM_IMPL_H */
