/* WebAssembly SIMD128 and Relaxed-SIMD shared kernels (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3,
 * 5.3, 5.4, 5.5, 7.9 and 8.1). Each tier unit defines AMPK_WASM_TIER (wasm or wasm_relaxed) and, for
 * relaxed SIMD, AMPK_WASM_RELAXED, then includes this header once. Baseline SIMD128-only kernels
 * (A8_32, A8_256, Q8_0 L1/L2/L2_rg, f32) are emitted once in ampk_tier_wasm.c (built with -msimd128
 * only) and shared by ampk_tier_wasm_relaxed.c (which emits Q4_0, Q4_K, and Q6_K kernels using
 * i32x4.relaxed_dot_i8x16_i7x16_add_s strictly on unsigned 4-bit [0, 15] and 6-bit [0, 63] weights
 * <= 127; compiled with -ffp-contract=off so no relaxed floating-point opcodes are emitted). */
#ifndef AMPK_WASM_IMPL_H
#define AMPK_WASM_IMPL_H

#include <wasm_simd128.h>

#include "ampk_kernels.h"
#include "ampk_wasm_f16.h"

#define AMPK_WCAT2(a, b) a##b
#define AMPK_WCAT(a, b) AMPK_WCAT2(a, b)
#define AMPK_WTIER_FN(name) AMPK_WCAT(name, AMPK_WASM_TIER)

#if defined(__clang__)
#define AMPK_WASM_MINSIZE __attribute__((minsize))
#define AMPK_WASM_NOINLINE __attribute__((noinline))
#define AMPK_WASM_INLINE static inline __attribute__((always_inline))
#define AMPK_WASM_NOUNROLL _Pragma("clang loop unroll(disable)")
#else
#define AMPK_WASM_MINSIZE
#define AMPK_WASM_NOINLINE
#define AMPK_WASM_INLINE static inline
#define AMPK_WASM_NOUNROLL
#endif

/* Zero-cost 16-lane vector wrapper unifying Relaxed-SIMD (raw i8x16/u7x16) and SIMD128 (i16x8 halves). */
typedef struct {
#if defined(AMPK_WASM_RELAXED)
    v128_t v;
#else
    v128_t lo, hi;
#endif
} ampk_wasm_v16;

static inline ampk_wasm_v16 ampk_wasm_v16_s8(v128_t a) {
    ampk_wasm_v16 r;
#if defined(AMPK_WASM_RELAXED)
    r.v = a;
#else
    r.lo = wasm_i16x8_extend_low_i8x16(a);
    r.hi = wasm_i16x8_extend_high_i8x16(a);
#endif
    return r;
}

static inline ampk_wasm_v16 ampk_wasm_v16_u7(v128_t q) {
    ampk_wasm_v16 r;
#if defined(AMPK_WASM_RELAXED)
    r.v = q;
#else
    r.lo = wasm_u16x8_extend_low_u8x16(q);
    r.hi = wasm_u16x8_extend_high_u8x16(q);
#endif
    return r;
}

static inline void ampk_wasm_zero_f32(float *out, size_t n) {
    for (size_t i = 0u; i < n; i++) out[i] = 0.0f;
}

/* Pack Q4_K 8 scales and 8 mins into two 64-bit register words (zero shadow-stack arrays). */
static inline void ampk_wasm_q4k_unpack_u64(const uint8_t *sc12, uint64_t *osc, uint64_t *omn) {
    uint32_t u0 = ampk_load_u32(sc12), u1 = ampk_load_u32(sc12 + 4u), u2 = ampk_load_u32(sc12 + 8u);
    *osc = (uint64_t)(u0 & 0x3F3F3F3Fu) | ((uint64_t)((u2 & 0x0F0F0F0Fu) | ((u0 >> 2) & 0x30303030u)) << 32);
    *omn = (uint64_t)(u1 & 0x3F3F3F3Fu) | ((uint64_t)(((u2 >> 4) & 0x0F0F0F0Fu) | ((u1 >> 2) & 0x30303030u)) << 32);
}

/* Horizontal sum of four signed 32-bit lanes. */
static inline int32_t ampk_wasm_hsum_i32(v128_t v) {
    v128_t s1 = wasm_i32x4_add(v, wasm_i32x4_shuffle(v, v, 2, 3, 0, 1));
    return wasm_i32x4_extract_lane(s1, 0) + wasm_i32x4_extract_lane(s1, 1);
}

/* Two-stage horizontal sum of four int32x4 vectors into [sum(s0), sum(s1), sum(s2), sum(s3)]. */
static inline v128_t ampk_wasm_hsum2_i32(v128_t s0, v128_t s1) {
    return wasm_i32x4_add(wasm_i32x4_shuffle(s0, s1, 0, 1, 4, 5), wasm_i32x4_shuffle(s0, s1, 2, 3, 6, 7));
}

static inline v128_t ampk_wasm_hsum2_finish(v128_t p01, v128_t p23) {
    return wasm_i32x4_add(wasm_i32x4_shuffle(p01, p23, 0, 2, 4, 6), wasm_i32x4_shuffle(p01, p23, 1, 3, 5, 7));
}

static inline v128_t ampk_wasm_hsum4_i32(v128_t s0, v128_t s1, v128_t s2, v128_t s3) {
    return ampk_wasm_hsum2_finish(ampk_wasm_hsum2_i32(s0, s1), ampk_wasm_hsum2_i32(s2, s3));
}

/* Out-of-line by-value hsum4_i32 for superblock epilogues (zero shadow stack, saves ~400 B .wasm). */
AMPK_WASM_NOINLINE
static v128_t ampk_wasm_hsum4_i32_sb(v128_t s0, v128_t s1, v128_t s2, v128_t s3) {
    return ampk_wasm_hsum4_i32(s0, s1, s2, s3);
}

/* In-register 4x4 transpose of four int32x4 vectors: out[c][r] = in[r][c]. */
static inline void ampk_wasm_transpose4_i32(const v128_t in[4], v128_t out[4]) {
    v128_t t0 = wasm_i32x4_shuffle(in[0], in[1], 0, 4, 1, 5), t1 = wasm_i32x4_shuffle(in[2], in[3], 0, 4, 1, 5);
    v128_t t2 = wasm_i32x4_shuffle(in[0], in[1], 2, 6, 3, 7), t3 = wasm_i32x4_shuffle(in[2], in[3], 2, 6, 3, 7);
    out[0] = wasm_i64x2_shuffle(t0, t1, 0, 2); out[1] = wasm_i64x2_shuffle(t0, t1, 1, 3);
    out[2] = wasm_i64x2_shuffle(t2, t3, 0, 2); out[3] = wasm_i64x2_shuffle(t2, t3, 1, 3);
}

/* Exact int32 sum of 16 signed int8 products via extmul + extadd_pairwise (used by 1-row Q8_0). */
static inline v128_t ampk_wasm_dot16_s8(v128_t acc, v128_t a, v128_t b) {
    v128_t p = wasm_i32x4_add(wasm_i32x4_extadd_pairwise_i16x8(wasm_i16x8_extmul_low_i8x16(a, b)),
                              wasm_i32x4_extadd_pairwise_i16x8(wasm_i16x8_extmul_high_i8x16(a, b)));
    return wasm_i32x4_add(acc, p);
}

/* Exact int32x4 pairwise dot of 16 or 32 int8 products from pre-extended int16x8 halves. */
static inline v128_t ampk_wasm_dot16_i16(v128_t al, v128_t ah, v128_t wl, v128_t wh) {
    return wasm_i32x4_add(wasm_i32x4_dot_i16x8(al, wl), wasm_i32x4_dot_i16x8(ah, wh));
}

static inline v128_t ampk_wasm_dot32_i16(v128_t a0l, v128_t a0h, v128_t a1l, v128_t a1h,
                                         v128_t w0l, v128_t w0h, v128_t w1l, v128_t w1h) {
    return wasm_i32x4_add(ampk_wasm_dot16_i16(a0l, a0h, w0l, w0h), ampk_wasm_dot16_i16(a1l, a1h, w1l, w1h));
}

/* Exact int32x4 dot of 16 or 32 products using ampk_wasm_v16 (relaxed dot on u7 in [0,127], else dot_i16x8). */
static inline v128_t ampk_wasm_dot16_v16(v128_t acc, ampk_wasm_v16 a, ampk_wasm_v16 b) {
#if defined(AMPK_WASM_RELAXED)
    return wasm_i32x4_relaxed_dot_i8x16_i7x16_add(a.v, b.v, acc);
#else
    return wasm_i32x4_add(acc, ampk_wasm_dot16_i16(a.lo, a.hi, b.lo, b.hi));
#endif
}

static inline v128_t ampk_wasm_dot32_v16(ampk_wasm_v16 a0, ampk_wasm_v16 a1, ampk_wasm_v16 b0, ampk_wasm_v16 b1) {
#if defined(AMPK_WASM_RELAXED)
    v128_t z = wasm_i32x4_splat(0);
    return wasm_i32x4_relaxed_dot_i8x16_i7x16_add(a1.v, b1.v,
                                                  wasm_i32x4_relaxed_dot_i8x16_i7x16_add(a0.v, b0.v, z));
#else
    return ampk_wasm_dot32_i16(a0.lo, a0.hi, a1.lo, a1.hi, b0.lo, b0.hi, b1.lo, b1.hi);
#endif
}

/* Exact int32 sum of 16 signed int8 lanes in one vector ([-2048, 2032]). */
static inline int32_t ampk_wasm_bsum16(v128_t a_s8) {
    return ampk_wasm_hsum_i32(wasm_i32x4_extadd_pairwise_i16x8(wasm_i16x8_extadd_pairwise_i8x16(a_s8)));
}

/* Unpack four Q6_K unsigned 6-bit [0, 63] weight vectors into register outputs (zero array spills). */
AMPK_WASM_INLINE void ampk_wasm_q6k_unpack4(v128_t ql0, v128_t ql1, v128_t qh0,
                                            v128_t *q0, v128_t *q1, v128_t *q2, v128_t *q3) {
    const v128_t m0f = wasm_u8x16_splat(0x0Fu), m30 = wasm_u8x16_splat(0x30u);
    *q0 = wasm_v128_or(wasm_v128_and(ql0, m0f), wasm_v128_and(wasm_i16x8_shl(qh0, 4), m30));
    *q1 = wasm_v128_or(wasm_v128_and(ql1, m0f), wasm_v128_and(wasm_i16x8_shl(qh0, 2), m30));
    *q2 = wasm_v128_or(wasm_u8x16_shr(ql0, 4), wasm_v128_and(qh0, m30));
    *q3 = wasm_v128_or(wasm_u8x16_shr(ql1, 4), wasm_v128_and(wasm_u16x8_shr(qh0, 2), m30));
}

/* Scalar block accumulation step: p = f32(isum) * (dw * da), folded into acc[b & 1]. */
static inline void ampk_wasm_block_step(float acc[2], size_t b, int32_t isum,
                                        const uint8_t *wb, const uint8_t *ab) {
    acc[b & 1u] += (float)isum * (ampk_f16_to_f32(ampk_load_u16(wb)) * ampk_f16_to_f32(ampk_load_u16(ab)));
}

/* Load two adjacent Layout-2 rows (each 2x8 bytes across chunks c0, c1) with two 128-bit loads. */
static inline void ampk_wasm_load_pair_2x8(const uint8_t *c0, const uint8_t *c1, v128_t *r0, v128_t *r1) {
    v128_t p0 = wasm_v128_load(c0), p1 = wasm_v128_load(c1);
    *r0 = wasm_i64x2_shuffle(p0, p1, 0, 2);
    *r1 = wasm_i64x2_shuffle(p0, p1, 1, 3);
}

/* Load four f16 scales from four strided header pointers (fast normal path if fast!=0, else compact cold). */
static inline v128_t ampk_wasm_f16x4_ptrs(int fast, const uint8_t *p0, const uint8_t *p1,
                                          const uint8_t *p2, const uint8_t *p3) {
    v128_t h4 = wasm_u32x4_make(ampk_load_u16(p0), ampk_load_u16(p1), ampk_load_u16(p2), ampk_load_u16(p3));
    return fast ? ampk_wasm_f16x4_from_u32x4(h4) : ampk_wasm_f16x4_slow_u32(h4);
}

static inline v128_t ampk_wasm_f16x4_cold(const uint8_t *p) {
    return ampk_wasm_f16x4_slow_u32(wasm_u32x4_extend_low_u16x8(wasm_v128_load64_zero(p)));
}

/* Load four contiguous (f16, f16) pairs (Q4_K d, dmin) from four header pointers (4-op normal + cold fallback). */
static inline void ampk_wasm_f16x4_pairs_ptrs(const uint8_t *h0, const uint8_t *h1,
                                              const uint8_t *h2, const uint8_t *h3,
                                              v128_t *out_a, v128_t *out_b) {
    v128_t h8 = wasm_u32x4_make(ampk_load_u32(h0), ampk_load_u32(h1), ampk_load_u32(h2), ampk_load_u32(h3));
    v128_t p01, p23;
    ampk_wasm_f16x8_from_v128_compact(h8, &p01, &p23);
    *out_a = wasm_i32x4_shuffle(p01, p23, 0, 2, 4, 6);
    *out_b = wasm_i32x4_shuffle(p01, p23, 1, 3, 5, 7);
}

#if !defined(AMPK_WASM_RELAXED)

/* Scan n_vec4 * 4 floats for non-finite bits and max magnitude bits; returns 0 on non-finite. */
static inline int ampk_wasm_scan_amax(const float *x, int n_vec4, uint32_t *out_amax_bits) {
    v128_t bad = wasm_i32x4_splat(0), mag = wasm_i32x4_splat(0);
    const v128_t expo = wasm_i32x4_splat(0x7F800000), abs_mask = wasm_i32x4_splat(0x7FFFFFFF);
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
    const v128_t vid = wasm_f32x4_splat(id), lo = wasm_i32x4_splat(-127), hi = wasm_i32x4_splat(127);
    v128_t sum = wasm_i32x4_splat(0);
    for (int i = 0; i < 8; i += 4) {
        v128_t q[4];
        for (int k = 0; k < 4; k++) {
            q[k] = wasm_i32x4_min(wasm_i32x4_max(
                wasm_i32x4_trunc_sat_f32x4(wasm_f32x4_nearest(wasm_f32x4_mul(wasm_v128_load(x + 4 * (i + k)), vid))),
                lo), hi);
        }
        sum = wasm_i32x4_add(sum, wasm_i32x4_add(wasm_i32x4_add(q[0], q[1]), wasm_i32x4_add(q[2], q[3])));
        wasm_v128_store(dst + 4 * i, wasm_i8x16_narrow_i16x8(wasm_i16x8_narrow_i32x4(q[0], q[1]),
                                                             wasm_i16x8_narrow_i32x4(q[2], q[3])));
    }
    return ampk_wasm_hsum_i32(sum);
}

/* Shared A8_32 (is_256=0) / A8_256 (is_256=1) SIMD128 quantization core. */
AMPK_WASM_MINSIZE
static int ampk_wasm_quant_a8_core(int is_256, const float *x, size_t k, uint8_t *out) {
    size_t blk_elems = is_256 ? 256u : 32u, blk_bytes = is_256 ? AMPK_A8_256_BYTES : AMPK_A8_32_BYTES;
    if (k % blk_elems != 0u) return AMPK_ERR_ARG;
    for (size_t b = 0u; b < k / blk_elems; b++) {
        const float *xb = x + b * blk_elems;
        uint8_t *blk = out + b * blk_bytes;
        uint32_t amax_bits = 0u;
        if (!ampk_wasm_scan_amax(xb, is_256 ? 64 : 8, &amax_bits)) return AMPK_ERR_NONFINITE;
        float amax = ampk_bits_f32(amax_bits);
        if (is_256) {
            if (amax_bits > AMPK_A8_256_MAX_BITS) return AMPK_ERR_RANGE;
            if (amax_bits < AMPK_A8_256_MIN_BITS) { AMPK_MEMSET(blk, 0, AMPK_A8_256_BYTES); continue; }
            float id = 127.0f / amax;
            ampk_store_u32(blk, ampk_f32_bits(amax / 127.0f));
            for (int g = 0; g < 8; g++) {
                int32_t bs = ampk_wasm_quant32(xb + g * 32, id, blk + 20 + g * 32);
                ampk_store_u16(blk + 4 + g * 2, (uint16_t)(int16_t)bs);
            }
        } else {
            uint16_t h = ampk_f32_to_f16(amax / 127.0f);
            if (h == 0x7C00u) return AMPK_ERR_RANGE;
            if (h == 0u) { AMPK_MEMSET(blk, 0, AMPK_A8_32_BYTES); continue; }
            ampk_store_u16(blk, h);
            ampk_store_u16(blk + 2, (uint16_t)(int16_t)ampk_wasm_quant32(xb, 127.0f / amax, blk + 4));
        }
    }
    return AMPK_OK;
}

AMPK_WASM_MINSIZE
int ampk_quant_a8_32_wasm(const float *x, size_t k, uint8_t *out) { return ampk_wasm_quant_a8_core(0, x, k, out); }
AMPK_WASM_MINSIZE
int ampk_quant_a8_256_wasm(const float *x, size_t k, uint8_t *out) { return ampk_wasm_quant_a8_core(1, x, k, out); }

float ampk_dot_f32_wasm(const float *x, const float *y, size_t n) {
    v128_t p03 = wasm_f32x4_splat(0.0f), p47 = p03;
    size_t e = 0u;
    for (; e + 8u <= n; e += 8u) {
        p03 = wasm_f32x4_add(p03, wasm_f32x4_mul(wasm_v128_load(x + e), wasm_v128_load(y + e)));
        p47 = wasm_f32x4_add(p47, wasm_f32x4_mul(wasm_v128_load(x + e + 4u), wasm_v128_load(y + e + 4u)));
    }
    float p[8];
    wasm_v128_store(p, p03);
    wasm_v128_store(p + 4, p47);
    for (size_t j = 0u; e < n; e++, j++) p[j] += x[e] * y[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

AMPK_WASM_MINSIZE
float ampk_dot_q8_0_a8_32_wasm(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q8_0_BYTES, *ab = a + b * AMPK_A8_32_BYTES;
        v128_t s = ampk_wasm_dot16_s8(wasm_i32x4_splat(0), wasm_v128_load(wb + 2u), wasm_v128_load(ab + 4u));
        s = ampk_wasm_dot16_s8(s, wasm_v128_load(wb + 18u), wasm_v128_load(ab + 20u));
        ampk_wasm_block_step(acc, b, ampk_wasm_hsum_i32(s), wb, ab);
    }
    return acc[0] + acc[1];
}

/* 4-row Layout-0 GGUF Q8_0 x 1-token A8_32 SIMD128 decode kernel (pre-extends a0, a1 once per block). */
void ampk_dot_q8_0_4r_a8_32_wasm(const uint8_t *w, size_t w_row_stride, const uint8_t *a, size_t nb, float out[4]) {
    v128_t acc0 = wasm_f32x4_splat(0.0f), acc1 = acc0;
    if (nb == 0u) { wasm_v128_store(out, acc0); return; }
    AMPK_WASM_NOUNROLL
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES;
        const uint8_t *wb = w + b * AMPK_Q8_0_BYTES;
        ampk_wasm_v16 a0 = ampk_wasm_v16_s8(wasm_v128_load(ab + 4u));
        ampk_wasm_v16 a1 = ampk_wasm_v16_s8(wasm_v128_load(ab + 20u));
        v128_t s[4];
        for (unsigned r = 0u; r < 4u; r++) {
            const uint8_t *wr = wb + r * w_row_stride;
            s[r] = ampk_wasm_dot32_v16(a0, a1, ampk_wasm_v16_s8(wasm_v128_load(wr + 2u)),
                                       ampk_wasm_v16_s8(wasm_v128_load(wr + 18u)));
        }
        v128_t dw = ampk_wasm_f16x4_ptrs(1, wb, wb + w_row_stride, wb + 2u * w_row_stride, wb + 3u * w_row_stride);
        v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
        v128_t vt = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(ampk_wasm_hsum4_i32_sb(s[0], s[1], s[2], s[3])),
                                   wasm_f32x4_mul(dw, vda));
        if (b & 1u) acc1 = wasm_f32x4_add(acc1, vt); else acc0 = wasm_f32x4_add(acc0, vt);
    }
    wasm_v128_store(out, wasm_f32x4_add(acc0, acc1));
}

AMPK_WASM_MINSIZE
void ampk_dot_q8_0_l1_mt_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                    size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_wasm_zero_f32(out, m * 4u); return; }
    for (size_t t0 = 0u; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        v128_t acc[2][4];
        AMPK_WASM_NOUNROLL
        for (size_t tk = 0u; tk < 4u; tk++) { acc[0][tk] = wasm_f32x4_splat(0.0f); acc[1][tk] = acc[0][tk]; }
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * 128u;
            ampk_wasm_v16 w0[4], w1[4];
            for (unsigned r = 0u; r < 4u; r++) {
                w0[r] = ampk_wasm_v16_s8(wasm_v128_load(wb + r * 32u));
                w1[r] = ampk_wasm_v16_s8(wasm_v128_load(wb + r * 32u + 16u));
            }
            v128_t dw = ampk_wasm_f16x4_cold(ws + b * 8u), *ac = acc[b & 1u];
            AMPK_WASM_NOUNROLL
            for (size_t tk = 0u; tk < mt; tk++) {
                const uint8_t *ab = a_ptrs[t0 + tk] + b * AMPK_A8_32_BYTES;
                ampk_wasm_v16 a0 = ampk_wasm_v16_s8(wasm_v128_load(ab + 4u));
                ampk_wasm_v16 a1 = ampk_wasm_v16_s8(wasm_v128_load(ab + 20u));
                v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab))), s[4];
                AMPK_WASM_NOUNROLL
                for (unsigned r = 0u; r < 4u; r++) s[r] = ampk_wasm_dot32_v16(a0, a1, w0[r], w1[r]);
                v128_t sums = ampk_wasm_hsum4_i32_sb(s[0], s[1], s[2], s[3]);
                ac[tk] = wasm_f32x4_add(ac[tk], wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums),
                                                               wasm_f32x4_mul(dw, vda)));
            }
        }
        AMPK_WASM_NOUNROLL
        for (size_t tk = 0u; tk < mt; tk++) {
            wasm_v128_store(out + (t0 + tk) * 4u, wasm_f32x4_add(acc[0][tk], acc[1][tk]));
        }
    }
}

AMPK_WASM_MINSIZE
void ampk_dot_q8_0_l1_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[4]) {
    ampk_dot_q8_0_l1_mt_a8_32_wasm(wq, ws, &a, 1u, nb, out);
}

/* Load and sign-extend 2 adjacent Q8_0 Layout-2 rows across 4 chunks (c = 0..3) at offset o. */
static inline void ampk_wasm_q8_l2_load_pair(const uint8_t *wb, unsigned o, v128_t wl[4], v128_t wh[4]) {
    for (unsigned c = 0u; c < 4u; c++) {
        v128_t cv = wasm_v128_load(wb + c * 64u + o);
        wl[c] = wasm_i16x8_extend_low_i8x16(cv);
        wh[c] = wasm_i16x8_extend_high_i8x16(cv);
    }
}

/* Single-token 8-row Q8_0 Layout-2 fast path: zero-shuffle 16 128-bit chunk loads/block. */
static inline void ampk_wasm_q8_l2_tok1(const uint8_t *wq, const uint8_t *ws, const uint8_t *a,
                                        size_t nb, float out[8]) {
    v128_t a00 = wasm_f32x4_splat(0.0f), a01 = a00, a10 = a00, a11 = a00;
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = wq + b * 256u, *ab = a + b * AMPK_A8_32_BYTES;
        ampk_wasm_v16 a0 = ampk_wasm_v16_s8(wasm_v128_load(ab + 4u));
        ampk_wasm_v16 a1 = ampk_wasm_v16_s8(wasm_v128_load(ab + 20u));
        v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab))), sr[8];
        AMPK_WASM_NOUNROLL
        for (unsigned pr = 0u; pr < 4u; pr++) {
            v128_t wl[4], wh[4];
            ampk_wasm_q8_l2_load_pair(wb, pr * 16u, wl, wh);
            sr[2u * pr] = ampk_wasm_dot32_i16(a0.lo, a0.hi, a1.lo, a1.hi, wl[0], wl[1], wl[2], wl[3]);
            sr[2u * pr + 1u] = ampk_wasm_dot32_i16(a0.lo, a0.hi, a1.lo, a1.hi, wh[0], wh[1], wh[2], wh[3]);
        }
        v128_t dw0, dw1;
        ampk_wasm_f16x8_to_f32x4x2_compact(ws + b * 16u, &dw0, &dw1);
        v128_t t0 = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(ampk_wasm_hsum4_i32(sr[0], sr[1], sr[2], sr[3])),
                                   wasm_f32x4_mul(dw0, vda));
        v128_t t1 = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(ampk_wasm_hsum4_i32(sr[4], sr[5], sr[6], sr[7])),
                                   wasm_f32x4_mul(dw1, vda));
        if (b & 1u) { a01 = wasm_f32x4_add(a01, t0); a11 = wasm_f32x4_add(a11, t1); }
        else        { a00 = wasm_f32x4_add(a00, t0); a10 = wasm_f32x4_add(a10, t1); }
    }
    wasm_v128_store(out + 0u, wasm_f32x4_add(a00, a01));
    wasm_v128_store(out + 4u, wasm_f32x4_add(a10, a11));
}

/* Multi-row-group x multi-token Q8_0 Layout-2 kernel: extends A once per block across up to 8 row-groups (64 rows). */
void ampk_dot_q8_0_l2_rg_a8_32_wasm(const uint8_t *wq, const uint8_t *ws,
                                    size_t q_rg_bytes, size_t s_rg_bytes, size_t n_rg,
                                    const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_wasm_zero_f32(out, n_rg * m * 8u); return; }
    if (m == 1u) {
        for (size_t rg = 0u; rg < n_rg; rg++) {
            ampk_wasm_q8_l2_tok1(wq + rg * q_rg_bytes, ws + rg * s_rg_bytes, a_ptrs[0], nb, out + rg * 8u);
        }
        return;
    }
    for (size_t rg0 = 0u; rg0 < n_rg; rg0 += 8u) {
        size_t ng = (n_rg - rg0 < 8u) ? (n_rg - rg0) : 8u;
        for (size_t t0 = 0u; t0 < m; t0 += 4u) {
            size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
            v128_t acc[8][2][4][2];
            for (size_t rg = 0u; rg < ng; rg++) {
                for (size_t tk = 0u; tk < mt; tk++) {
                    v128_t zf = wasm_f32x4_splat(0.0f);
                    acc[rg][0][tk][0] = zf; acc[rg][0][tk][1] = zf;
                    acc[rg][1][tk][0] = zf; acc[rg][1][tk][1] = zf;
                }
            }
            for (size_t b = 0u; b < nb; b++) {
                ampk_wasm_v16 a0[4], a1[4];
                v128_t vda[4];
                for (size_t tk = 0u; tk < 4u; tk++) {
                    const uint8_t *ab = a_ptrs[t0 + (tk < mt ? tk : 0u)] + b * AMPK_A8_32_BYTES;
                    a0[tk] = ampk_wasm_v16_s8(wasm_v128_load(ab + 4u));
                    a1[tk] = ampk_wasm_v16_s8(wasm_v128_load(ab + 20u));
                    vda[tk] = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
                }
                size_t par = b & 1u;
                for (size_t rg = 0u; rg < ng; rg++) {
                    const uint8_t *wb = wq + (rg0 + rg) * q_rg_bytes + b * 256u;
                    v128_t dw[2];
                    ampk_wasm_f16x8_to_f32x4x2_compact(ws + (rg0 + rg) * s_rg_bytes + b * 16u, &dw[0], &dw[1]);
                    AMPK_WASM_NOUNROLL
                    for (unsigned h = 0u; h < 2u; h++) {
                        v128_t p_r[4][2];
                        AMPK_WASM_NOUNROLL
                        for (unsigned ri = 0u; ri < 2u; ri++) {
                            v128_t wl[4], wh[4];
                            ampk_wasm_q8_l2_load_pair(wb, (h * 4u + ri * 2u) * 8u, wl, wh);
                            for (unsigned tk = 0u; tk < 4u; tk++) {
                                v128_t dl = ampk_wasm_dot32_i16(a0[tk].lo, a0[tk].hi, a1[tk].lo, a1[tk].hi,
                                                                wl[0], wl[1], wl[2], wl[3]);
                                v128_t dh = ampk_wasm_dot32_i16(a0[tk].lo, a0[tk].hi, a1[tk].lo, a1[tk].hi,
                                                                wh[0], wh[1], wh[2], wh[3]);
                                p_r[tk][ri] = ampk_wasm_hsum2_i32(dl, dh);
                            }
                        }
                        for (size_t tk = 0u; tk < mt; tk++) {
                            v128_t sums = ampk_wasm_hsum2_finish(p_r[tk][0], p_r[tk][1]);
                            acc[rg][par][tk][h] = wasm_f32x4_add(acc[rg][par][tk][h],
                                wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums), wasm_f32x4_mul(dw[h], vda[tk])));
                        }
                    }
                }
            }
            AMPK_WASM_NOUNROLL
            for (size_t rg = 0u; rg < ng; rg++) {
                float *dst = out + (rg0 + rg) * m * 8u + t0 * 8u;
                AMPK_WASM_NOUNROLL
                for (size_t tk = 0u; tk < mt; tk++) {
                    wasm_v128_store(dst + tk * 8u + 0u, wasm_f32x4_add(acc[rg][0][tk][0], acc[rg][1][tk][0]));
                    wasm_v128_store(dst + tk * 8u + 4u, wasm_f32x4_add(acc[rg][0][tk][1], acc[rg][1][tk][1]));
                }
            }
        }
    }
}

AMPK_WASM_MINSIZE
void ampk_dot_q8_0_l2_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                 size_t m, size_t nb, float *out) {
    ampk_dot_q8_0_l2_rg_a8_32_wasm(wq, ws, 0u, 0u, 1u, a_ptrs, m, nb, out);
}

#endif /* !AMPK_WASM_RELAXED */

/* ---- Q4_0, Q4_K and Q6_K kernels (SIMD128 dot_i16x8 vs Relaxed-SIMD i32x4.relaxed_dot_i8x16_i7x16_add_s) ---- */

AMPK_WASM_MINSIZE
float AMPK_WTIER_FN(ampk_dot_q4_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    const v128_t low_mask = wasm_u8x16_splat(0x0Fu);
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q4_0_BYTES, *ab = a + b * AMPK_A8_32_BYTES;
        v128_t packed = wasm_v128_load(wb + 2u);
        ampk_wasm_v16 a0 = ampk_wasm_v16_s8(wasm_v128_load(ab + 4u));
        ampk_wasm_v16 a1 = ampk_wasm_v16_s8(wasm_v128_load(ab + 20u));
        v128_t n_lo = wasm_v128_and(packed, low_mask), n_hi = wasm_u8x16_shr(packed, 4);
        int32_t isum = ampk_wasm_hsum_i32(ampk_wasm_dot32_v16(a0, a1, ampk_wasm_v16_u7(n_lo), ampk_wasm_v16_u7(n_hi)))
                       - 8 * (int32_t)(int16_t)ampk_load_u16(ab + 2u);
        ampk_wasm_block_step(acc, b, isum, wb, ab);
    }
    return acc[0] + acc[1];
}

/* Unpack one XOR-0x88 Q4_0 row into low/high ampk_wasm_v16 halves (u7 on Relaxed; signed*16 on SIMD128). */
AMPK_WASM_INLINE void ampk_wasm_q4_unpack_row(v128_t p, ampk_wasm_v16 *wlo, ampk_wasm_v16 *whi) {
#if defined(AMPK_WASM_RELAXED)
    v128_t rv = wasm_v128_xor(p, wasm_u8x16_splat(0x88u));
    *wlo = ampk_wasm_v16_u7(wasm_v128_and(rv, wasm_u8x16_splat(0x0Fu)));
    *whi = ampk_wasm_v16_u7(wasm_u8x16_shr(rv, 4));
#else
    *wlo = ampk_wasm_v16_s8(wasm_i8x16_shl(p, 4));
    *whi = ampk_wasm_v16_s8(wasm_v128_and(p, wasm_u8x16_splat(0xF0u)));
#endif
}

/* Compute one token's 4-row f32x4 term from pre-extended A and unpacked 4-row Q4_0 weights (inline hsum4). */
AMPK_WASM_INLINE v128_t ampk_wasm_q4_4r_eval(
    ampk_wasm_v16 a0, ampk_wasm_v16 a1, v128_t vda, v128_t vbias, v128_t dw,
    ampk_wasm_v16 wl0, ampk_wasm_v16 wh0, ampk_wasm_v16 wl1, ampk_wasm_v16 wh1,
    ampk_wasm_v16 wl2, ampk_wasm_v16 wh2, ampk_wasm_v16 wl3, ampk_wasm_v16 wh3) {
    v128_t s0 = ampk_wasm_dot32_v16(a0, a1, wl0, wh0);
    v128_t s1 = ampk_wasm_dot32_v16(a0, a1, wl1, wh1);
    v128_t s2 = ampk_wasm_dot32_v16(a0, a1, wl2, wh2);
    v128_t s3 = ampk_wasm_dot32_v16(a0, a1, wl3, wh3);
    v128_t h4 = ampk_wasm_hsum4_i32(s0, s1, s2, s3);
#if defined(AMPK_WASM_RELAXED)
    v128_t sums = wasm_i32x4_sub(h4, vbias);
#else
    (void)vbias;
    v128_t sums = wasm_i32x4_shr(h4, 4);
#endif
    return wasm_f32x4_mul(wasm_f32x4_convert_i32x4(sums), wasm_f32x4_mul(dw, vda));
}

/* Shared always-inline 4-row x mt-token XOR-0x88 Q4_0 block step (register locals, inline hsum4, zero spills). */
AMPK_WASM_INLINE void ampk_wasm_q4_4r_step(v128_t *acc, v128_t p0, v128_t p1, v128_t p2, v128_t p3,
                                           const uint8_t *ws4, const uint8_t *const *a_tile, size_t mt, size_t b) {
    ampk_wasm_v16 wl0, wh0, wl1, wh1, wl2, wh2, wl3, wh3;
    ampk_wasm_q4_unpack_row(p0, &wl0, &wh0); ampk_wasm_q4_unpack_row(p1, &wl1, &wh1);
    ampk_wasm_q4_unpack_row(p2, &wl2, &wh2); ampk_wasm_q4_unpack_row(p3, &wl3, &wh3);
    v128_t dw = ampk_wasm_f16x4_cold(ws4);
    AMPK_WASM_NOUNROLL
    for (size_t tk = 0u; tk < mt; tk++) {
        const uint8_t *ab = a_tile[tk] + b * AMPK_A8_32_BYTES;
        ampk_wasm_v16 a0 = ampk_wasm_v16_s8(wasm_v128_load(ab + 4u));
        ampk_wasm_v16 a1 = ampk_wasm_v16_s8(wasm_v128_load(ab + 20u));
        v128_t vda = wasm_f32x4_splat(ampk_f16_to_f32(ampk_load_u16(ab)));
        v128_t vbias = wasm_i32x4_splat(8 * (int32_t)(int16_t)ampk_load_u16(ab + 2u));
        acc[tk] = wasm_f32x4_add(acc[tk], ampk_wasm_q4_4r_eval(a0, a1, vda, vbias, dw,
                                                               wl0, wh0, wl1, wh1, wl2, wh2, wl3, wh3));
    }
}

AMPK_WASM_MINSIZE
void AMPK_WTIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                              size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_wasm_zero_f32(out, m * 4u); return; }
    for (size_t t0 = 0u; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
        v128_t acc[2][4];
        AMPK_WASM_NOUNROLL
        for (size_t tk = 0u; tk < mt; tk++) { acc[0][tk] = wasm_f32x4_splat(0.0f); acc[1][tk] = acc[0][tk]; }
        AMPK_WASM_NOUNROLL
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * 64u;
            ampk_wasm_q4_4r_step(acc[b & 1u], wasm_v128_load(wb), wasm_v128_load(wb + 16u),
                                 wasm_v128_load(wb + 32u), wasm_v128_load(wb + 48u),
                                 ws + b * 8u, a_ptrs + t0, mt, b);
        }
        AMPK_WASM_NOUNROLL
        for (size_t tk = 0u; tk < mt; tk++) {
            wasm_v128_store(out + (t0 + tk) * 4u, wasm_f32x4_add(acc[0][tk], acc[1][tk]));
        }
    }
}

AMPK_WASM_MINSIZE
void AMPK_WTIER_FN(ampk_dot_q4_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a,
                                           size_t nb, float out[4]) {
    AMPK_WTIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(wq, ws, &a, 1u, nb, out);
}

AMPK_WASM_MINSIZE
void AMPK_WTIER_FN(ampk_dot_q4_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs,
                                           size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_wasm_zero_f32(out, m * 8u); return; }
    for (size_t t0 = 0u; t0 < m; t0 += 8u) {
        size_t mt = (m - t0 < 8u) ? (m - t0) : 8u;
        for (size_t r0 = 0u; r0 < 8u; r0 += 4u) {
            v128_t acc[2][8];
            AMPK_WASM_NOUNROLL
            for (size_t tk = 0u; tk < mt; tk++) { acc[0][tk] = wasm_f32x4_splat(0.0f); acc[1][tk] = acc[0][tk]; }
            AMPK_WASM_NOUNROLL
            for (size_t b = 0u; b < nb; b++) {
                const uint8_t *wb = wq + b * 128u;
                v128_t p0, p1, p2, p3;
                ampk_wasm_load_pair_2x8(wb + r0 * 8u, wb + 64u + r0 * 8u, &p0, &p1);
                ampk_wasm_load_pair_2x8(wb + (r0 + 2u) * 8u, wb + 64u + (r0 + 2u) * 8u, &p2, &p3);
                ampk_wasm_q4_4r_step(acc[b & 1u], p0, p1, p2, p3, ws + (b * 8u + r0) * 2u, a_ptrs + t0, mt, b);
            }
            AMPK_WASM_NOUNROLL
            for (size_t tk = 0u; tk < mt; tk++) {
                wasm_v128_store(out + (t0 + tk) * 8u + r0, wasm_f32x4_add(acc[0][tk], acc[1][tk]));
            }
        }
    }
}

/* Single-token 4-row Q6_K fast path (zero shadow-stack spills, register-rotated vss/sb, returns f32x4). */
AMPK_WASM_NOINLINE
static v128_t ampk_wasm_q6k_4r_tok1(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                    const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                    const uint8_t *a, size_t nb) {
    const v128_t z = wasm_i32x4_splat(0);
    v128_t acc0 = wasm_f32x4_splat(0.0f), acc1 = acc0;
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES, *hb = hdr + s * h_stride, *qb = qs + s * q_stride;
        v128_t vda = wasm_f32x4_splat(ampk_bits_f32(ampk_load_u32(ab)));
        v128_t vss0 = z, vss1 = z, vss2 = z, vss3 = z;
        int32_t sb0 = 0, sb1 = 0, sb2 = 0, sb3 = 0;
        AMPK_WASM_NOUNROLL
        for (unsigned half = 0u; half < 2u; half++) {
            AMPK_WASM_NOUNROLL
            for (unsigned is = 0u; is < 2u; is++) {
                unsigned o = is * 16u;
                const uint8_t *aq = ab + 20u + half * 128u + o;
                v128_t av0 = wasm_v128_load(aq), av2 = wasm_v128_load(aq + 32u);
                v128_t av4 = wasm_v128_load(aq + 64u), av6 = wasm_v128_load(aq + 96u);
                int32_t b0 = 32 * ampk_wasm_bsum16(av0), b2 = 32 * ampk_wasm_bsum16(av2);
                int32_t b4 = 32 * ampk_wasm_bsum16(av4), b6 = 32 * ampk_wasm_bsum16(av6);
                ampk_wasm_v16 a0 = ampk_wasm_v16_s8(av0), a2 = ampk_wasm_v16_s8(av2);
                ampk_wasm_v16 a4 = ampk_wasm_v16_s8(av4), a6 = ampk_wasm_v16_s8(av6);
                const uint8_t *qr = qb + half * 64u, *qhr = qb + 128u + half * 32u, *hr = hb + half * 8u;
                AMPK_WASM_NOUNROLL
                for (unsigned r = 0u; r < 4u; r++) {
                    v128_t q0, q1, q2, q3;
                    ampk_wasm_q6k_unpack4(wasm_v128_load(qr + o), wasm_v128_load(qr + o + 32u),
                                          wasm_v128_load(qhr + o), &q0, &q1, &q2, &q3);
                    int32_t s0 = (int8_t)hr[is], s2 = (int8_t)hr[is + 2u];
                    int32_t s4 = (int8_t)hr[is + 4u], s6 = (int8_t)hr[is + 6u];
                    v128_t d0 = ampk_wasm_dot16_v16(z, a0, ampk_wasm_v16_u7(q0));
                    v128_t d2 = ampk_wasm_dot16_v16(z, a2, ampk_wasm_v16_u7(q1));
                    v128_t d4 = ampk_wasm_dot16_v16(z, a4, ampk_wasm_v16_u7(q2));
                    v128_t d6 = ampk_wasm_dot16_v16(z, a6, ampk_wasm_v16_u7(q3));
                    v128_t tv = wasm_i32x4_add(vss0, wasm_i32x4_add(
                        wasm_i32x4_add(wasm_i32x4_mul(d0, wasm_i32x4_splat(s0)),
                                       wasm_i32x4_mul(d2, wasm_i32x4_splat(s2))),
                        wasm_i32x4_add(wasm_i32x4_mul(d4, wasm_i32x4_splat(s4)),
                                       wasm_i32x4_mul(d6, wasm_i32x4_splat(s6)))));
                    int32_t tb = sb0 + s0 * b0 + s2 * b2 + s4 * b4 + s6 * b6;
                    vss0 = vss1; vss1 = vss2; vss2 = vss3; vss3 = tv;
                    sb0 = sb1; sb1 = sb2; sb2 = sb3; sb3 = tb;
                    if (r + 1u < 4u) { qr += q_row_stride; qhr += q_row_stride; hr += h_row_stride; }
                }
            }
        }
        v128_t vdw = ampk_wasm_f16x4_ptrs(0, hb + 16u, hb + h_row_stride + 16u,
                                          hb + 2u * h_row_stride + 16u, hb + 3u * h_row_stride + 16u);
        v128_t vss4 = wasm_i32x4_sub(ampk_wasm_hsum4_i32(vss0, vss1, vss2, vss3),
                                     wasm_i32x4_make(sb0, sb1, sb2, sb3));
        v128_t vt = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(vss4), wasm_f32x4_mul(vdw, vda));
        if (s & 1u) acc1 = wasm_f32x4_add(acc1, vt); else acc0 = wasm_f32x4_add(acc0, vt);
    }
    return wasm_f32x4_add(acc0, acc1);
}

/* Single-token 4-row Q4_K fast path (zero shadow-stack spills, register-rotated vss/sc, returns f32x4). */
AMPK_WASM_NOINLINE
static v128_t ampk_wasm_q4k_4r_tok1(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                    const uint8_t *qs, size_t q_stride, size_t q_row_stride,
                                    const uint8_t *a, size_t nb) {
    const v128_t m0f = wasm_u8x16_splat(0x0Fu), z = wasm_i32x4_splat(0);
    v128_t acc0 = wasm_f32x4_splat(0.0f), acc1 = acc0;
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES, *qb = qs + s * q_stride;
        const uint8_t *h0 = hdr + s * h_stride, *h1 = h0 + h_row_stride;
        const uint8_t *h2 = h1 + h_row_stride, *h3 = h2 + h_row_stride;
        v128_t vda = wasm_f32x4_splat(ampk_bits_f32(ampk_load_u32(ab))), vbs = wasm_v128_load(ab + 4u);
        uint64_t sc0, sc1, sc2, sc3, mn0, mn1, mn2, mn3;
        ampk_wasm_q4k_unpack_u64(h0 + 4u, &sc0, &mn0); ampk_wasm_q4k_unpack_u64(h1 + 4u, &sc1, &mn1);
        ampk_wasm_q4k_unpack_u64(h2 + 4u, &sc2, &mn2); ampk_wasm_q4k_unpack_u64(h3 + 4u, &sc3, &mn3);
        v128_t vsm4 = ampk_wasm_hsum4_i32(
            wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn0, 0)), vbs),
            wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn1, 0)), vbs),
            wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn2, 0)), vbs),
            wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn3, 0)), vbs));
        v128_t vss0 = z, vss1 = z, vss2 = z, vss3 = z;
        AMPK_WASM_NOUNROLL
        for (unsigned p = 0u; p < 4u; p++) {
            const uint8_t *ap = ab + 20u + p * 64u, *qr = qb + p * 32u;
            ampk_wasm_v16 a0 = ampk_wasm_v16_s8(wasm_v128_load(ap));
            ampk_wasm_v16 a1 = ampk_wasm_v16_s8(wasm_v128_load(ap + 16u));
            ampk_wasm_v16 a2 = ampk_wasm_v16_s8(wasm_v128_load(ap + 32u));
            ampk_wasm_v16 a3 = ampk_wasm_v16_s8(wasm_v128_load(ap + 48u));
            unsigned sh = p * 16u;
            AMPK_WASM_NOUNROLL
            for (unsigned r = 0u; r < 4u; r++) {
                v128_t w0 = wasm_v128_load(qr), w1 = wasm_v128_load(qr + 16u);
                v128_t d0 = ampk_wasm_dot32_v16(a0, a1, ampk_wasm_v16_u7(wasm_v128_and(w0, m0f)),
                                                ampk_wasm_v16_u7(wasm_v128_and(w1, m0f)));
                v128_t d1 = ampk_wasm_dot32_v16(a2, a3, ampk_wasm_v16_u7(wasm_u8x16_shr(w0, 4)),
                                                ampk_wasm_v16_u7(wasm_u8x16_shr(w1, 4)));
                v128_t s0 = wasm_i32x4_splat((int32_t)((sc0 >> sh) & 0xFFu));
                v128_t s1 = wasm_i32x4_splat((int32_t)((sc0 >> (sh + 8u)) & 0xFFu));
                v128_t tv = wasm_i32x4_add(vss0, wasm_i32x4_add(wasm_i32x4_mul(d0, s0), wasm_i32x4_mul(d1, s1)));
                vss0 = vss1; vss1 = vss2; vss2 = vss3; vss3 = tv;
                uint64_t ts = sc0; sc0 = sc1; sc1 = sc2; sc2 = sc3; sc3 = ts;
                if (r + 1u < 4u) qr += q_row_stride;
            }
        }
        v128_t vdw, vdm;
        ampk_wasm_f16x4_pairs_ptrs(h0, h1, h2, h3, &vdw, &vdm);
        v128_t vss4 = ampk_wasm_hsum4_i32(vss0, vss1, vss2, vss3);
        v128_t vt = wasm_f32x4_sub(wasm_f32x4_mul(wasm_f32x4_convert_i32x4(vss4), wasm_f32x4_mul(vdw, vda)),
                                   wasm_f32x4_mul(wasm_f32x4_convert_i32x4(vsm4), wasm_f32x4_mul(vdm, vda)));
        if (s & 1u) acc1 = wasm_f32x4_add(acc1, vt); else acc0 = wasm_f32x4_add(acc0, vt);
    }
    return wasm_f32x4_add(acc0, acc1);
}

/* Hoist 4 tokens' A8_256 superblock activations (and optional Q6_K b32 or Q4_K bsum bias) once per superblock. */
AMPK_WASM_INLINE void ampk_wasm_load_a256_4t(const uint8_t *const *a_ptrs, size_t t0, size_t mt, size_t s,
                                             v128_t vda[4], ampk_wasm_v16 act[16][4],
                                             int32_t (*b32)[4], int32_t (*bsum)[4]) {
    AMPK_WASM_NOUNROLL
    for (size_t tk = 0u; tk < 4u; tk++) {
        const uint8_t *ab = a_ptrs[t0 + (tk < mt ? tk : 0u)] + s * AMPK_A8_256_BYTES;
        vda[tk] = wasm_f32x4_splat(ampk_bits_f32(ampk_load_u32(ab)));
        if (bsum) {
            AMPK_WASM_NOUNROLL
            for (unsigned j = 0u; j < 8u; j++) bsum[j][tk] = (int32_t)(int16_t)ampk_load_u16(ab + 4u + j * 2u);
        }
        AMPK_WASM_NOUNROLL
        for (unsigned j = 0u; j < 16u; j++) {
            v128_t a = wasm_v128_load(ab + 20u + j * 16u);
            if (b32) b32[j][tk] = 32 * ampk_wasm_bsum16(a);
            act[j][tk] = ampk_wasm_v16_s8(a);
        }
    }
}

/* One 4-row group x mt-token Q6_K superblock step using pre-hoisted activations and register-rotated q0..q3. */
AMPK_WASM_INLINE void ampk_wasm_q6k_4r_rg(const uint8_t *const hp[4], const uint8_t *const qp[4],
                                          const ampk_wasm_v16 act[16][4], const int32_t b32[16][4],
                                          const v128_t vda[4], size_t mt, v128_t acc_rg[4]) {
    const v128_t z = wasm_i32x4_splat(0);
    v128_t vss_r[4][4], vsb_row[4], vsb_t[4];
    AMPK_WASM_NOUNROLL
    for (unsigned r = 0u; r < 4u; r++) {
        v128_t sv0 = z, sv1 = z, sv2 = z, sv3 = z, vsb = z;
        AMPK_WASM_NOUNROLL
        for (unsigned half = 0u; half < 2u; half++) {
            const uint8_t *ql = qp[r] + half * 64u, *qh = qp[r] + 128u + half * 32u, *sc = hp[r] + half * 8u;
            AMPK_WASM_NOUNROLL
            for (unsigned is = 0u; is < 2u; is++) {
                unsigned o = is * 16u, jb = half * 8u + is;
                v128_t q1, q2, q3, q4;
                ampk_wasm_q6k_unpack4(wasm_v128_load(ql + o), wasm_v128_load(ql + o + 32u),
                                      wasm_v128_load(qh + o), &q1, &q2, &q3, &q4);
                AMPK_WASM_NOUNROLL
                for (unsigned sub = 0u; sub < 4u; sub++) {
                    v128_t qr = q1; q1 = q2; q2 = q3; q3 = q4;
                    unsigned jj = jb + sub * 2u;
                    v128_t vsk = wasm_i32x4_splat((int8_t)sc[is + sub * 2u]);
                    ampk_wasm_v16 qv = ampk_wasm_v16_u7(qr);
                    sv0 = wasm_i32x4_add(sv0, wasm_i32x4_mul(ampk_wasm_dot16_v16(z, act[jj][0], qv), vsk));
                    sv1 = wasm_i32x4_add(sv1, wasm_i32x4_mul(ampk_wasm_dot16_v16(z, act[jj][1], qv), vsk));
                    sv2 = wasm_i32x4_add(sv2, wasm_i32x4_mul(ampk_wasm_dot16_v16(z, act[jj][2], qv), vsk));
                    sv3 = wasm_i32x4_add(sv3, wasm_i32x4_mul(ampk_wasm_dot16_v16(z, act[jj][3], qv), vsk));
                    vsb = wasm_i32x4_add(vsb, wasm_i32x4_mul(wasm_v128_load(b32[jj]), vsk));
                }
            }
        }
        vss_r[0][r] = sv0; vss_r[1][r] = sv1; vss_r[2][r] = sv2; vss_r[3][r] = sv3;
        vsb_row[r] = vsb;
    }
    ampk_wasm_transpose4_i32(vsb_row, vsb_t);
    v128_t vdw = ampk_wasm_f16x4_ptrs(0, hp[0] + 16u, hp[1] + 16u, hp[2] + 16u, hp[3] + 16u);
    AMPK_WASM_NOUNROLL
    for (size_t tk = 0u; tk < mt; tk++) {
        v128_t vss = wasm_i32x4_sub(ampk_wasm_hsum4_i32_sb(vss_r[tk][0], vss_r[tk][1], vss_r[tk][2], vss_r[tk][3]),
                                    vsb_t[tk]);
        acc_rg[tk] = wasm_f32x4_add(acc_rg[tk],
                                    wasm_f32x4_mul(wasm_f32x4_convert_i32x4(vss), wasm_f32x4_mul(vdw, vda[tk])));
    }
}

/* One 4-row group x mt-token Q4_K superblock step using pre-hoisted activations and register-resident sr0..sr3. */
AMPK_WASM_INLINE void ampk_wasm_q4k_4r_rg(const uint8_t *const hp[4], const uint8_t *const qp[4],
                                          const ampk_wasm_v16 act[16][4], const int32_t bsum[8][4],
                                          const v128_t vda[4], size_t mt, v128_t acc_rg[4]) {
    const v128_t m0f = wasm_u8x16_splat(0x0Fu), z = wasm_i32x4_splat(0);
    v128_t vss_r[4][4], vsm_row[4], vsm_t[4];
    AMPK_WASM_NOUNROLL
    for (unsigned r = 0u; r < 4u; r++) {
        uint64_t sc64, mn64;
        ampk_wasm_q4k_unpack_u64(hp[r] + 4u, &sc64, &mn64);
        v128_t sr0 = z, sr1 = z, sr2 = z, sr3 = z, vmr = z;
        AMPK_WASM_NOUNROLL
        for (unsigned p = 0u; p < 4u; p++) {
            v128_t w0 = wasm_v128_load(qp[r] + p * 32u), w1 = wasm_v128_load(qp[r] + p * 32u + 16u);
            unsigned j0 = p * 4u, sh = p * 16u;
            int32_t s_lo = (int32_t)((sc64 >> sh) & 0xFFu), s_hi = (int32_t)((sc64 >> (sh + 8u)) & 0xFFu);
            int32_t m_lo = (int32_t)((mn64 >> sh) & 0xFFu), m_hi = (int32_t)((mn64 >> (sh + 8u)) & 0xFFu);
#if defined(AMPK_WASM_RELAXED)
            {
                ampk_wasm_v16 u0 = ampk_wasm_v16_u7(wasm_v128_and(w0, m0f));
                ampk_wasm_v16 u1 = ampk_wasm_v16_u7(wasm_v128_and(w1, m0f));
                const ampk_wasm_v16 *a0 = act[j0], *a1 = act[j0 + 1u];
                v128_t vsc = wasm_i32x4_splat(s_lo);
                sr0 = wasm_i32x4_add(sr0, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[0], a1[0], u0, u1), vsc));
                sr1 = wasm_i32x4_add(sr1, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[1], a1[1], u0, u1), vsc));
                sr2 = wasm_i32x4_add(sr2, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[2], a1[2], u0, u1), vsc));
                sr3 = wasm_i32x4_add(sr3, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[3], a1[3], u0, u1), vsc));
            }
            {
                ampk_wasm_v16 u0 = ampk_wasm_v16_u7(wasm_u8x16_shr(w0, 4));
                ampk_wasm_v16 u1 = ampk_wasm_v16_u7(wasm_u8x16_shr(w1, 4));
                const ampk_wasm_v16 *a0 = act[j0 + 2u], *a1 = act[j0 + 3u];
                v128_t vsc = wasm_i32x4_splat(s_hi);
                sr0 = wasm_i32x4_add(sr0, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[0], a1[0], u0, u1), vsc));
                sr1 = wasm_i32x4_add(sr1, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[1], a1[1], u0, u1), vsc));
                sr2 = wasm_i32x4_add(sr2, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[2], a1[2], u0, u1), vsc));
                sr3 = wasm_i32x4_add(sr3, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[3], a1[3], u0, u1), vsc));
            }
            vmr = wasm_i32x4_add(vmr, wasm_i32x4_add(
                wasm_i32x4_mul(wasm_v128_load(bsum[2u * p]), wasm_i32x4_splat(m_lo)),
                wasm_i32x4_mul(wasm_v128_load(bsum[2u * p + 1u]), wasm_i32x4_splat(m_hi))));
#else
            v128_t lo0 = wasm_v128_and(w0, m0f), lo1 = wasm_v128_and(w1, m0f);
            v128_t hi0 = wasm_u8x16_shr(w0, 4), hi1 = wasm_u8x16_shr(w1, 4);
            AMPK_WASM_NOUNROLL
            for (unsigned sub = 0u; sub < 2u; sub++) {
                ampk_wasm_v16 u0 = ampk_wasm_v16_u7(sub == 0u ? lo0 : hi0);
                ampk_wasm_v16 u1 = ampk_wasm_v16_u7(sub == 0u ? lo1 : hi1);
                unsigned jj = j0 + sub * 2u;
                const ampk_wasm_v16 *a0 = act[jj], *a1 = act[jj + 1u];
                v128_t vsc = wasm_i32x4_splat(sub == 0u ? s_lo : s_hi);
                v128_t vmn = wasm_i32x4_splat(sub == 0u ? m_lo : m_hi);
                sr0 = wasm_i32x4_add(sr0, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[0], a1[0], u0, u1), vsc));
                sr1 = wasm_i32x4_add(sr1, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[1], a1[1], u0, u1), vsc));
                sr2 = wasm_i32x4_add(sr2, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[2], a1[2], u0, u1), vsc));
                sr3 = wasm_i32x4_add(sr3, wasm_i32x4_mul(ampk_wasm_dot32_v16(a0[3], a1[3], u0, u1), vsc));
                vmr = wasm_i32x4_add(vmr, wasm_i32x4_mul(wasm_v128_load(bsum[2u * p + sub]), vmn));
            }
#endif
        }
        vss_r[0][r] = sr0; vss_r[1][r] = sr1; vss_r[2][r] = sr2; vss_r[3][r] = sr3;
        vsm_row[r] = vmr;
    }
    ampk_wasm_transpose4_i32(vsm_row, vsm_t);
    v128_t vdw = ampk_wasm_f16x4_ptrs(0, hp[0], hp[1], hp[2], hp[3]);
    v128_t vdm = ampk_wasm_f16x4_ptrs(0, hp[0] + 2u, hp[1] + 2u, hp[2] + 2u, hp[3] + 2u);
    AMPK_WASM_NOUNROLL
    for (size_t tk = 0u; tk < mt; tk++) {
        v128_t vss = ampk_wasm_hsum4_i32_sb(vss_r[tk][0], vss_r[tk][1], vss_r[tk][2], vss_r[tk][3]);
        v128_t t1 = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(vss), wasm_f32x4_mul(vdw, vda[tk]));
        v128_t t2 = wasm_f32x4_mul(wasm_f32x4_convert_i32x4(vsm_t[tk]), wasm_f32x4_mul(vdm, vda[tk]));
        acc_rg[tk] = wasm_f32x4_add(acc_rg[tk], wasm_f32x4_sub(t1, t2));
    }
}

/* Shared 4-row-group batched Q4_K (is_q6=0) / Q6_K (is_q6=1) outer tile driver (always-inline specialized). */
AMPK_WASM_INLINE void ampk_wasm_qk_4r_core(int is_q6, const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                           const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                           const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_wasm_zero_f32(out, n_rg * m * 4u); return; }
    if (m == 1u) {
        for (size_t rg = 0u; rg < n_rg; rg++) {
            const uint8_t *hr = hdr + rg * 4u * h_row_stride, *qr = qs + rg * 4u * q_row_stride;
            v128_t vr = is_q6 ? ampk_wasm_q6k_4r_tok1(hr, h_stride, h_row_stride, qr, q_stride, q_row_stride,
                                                      a_ptrs[0], nb)
                              : ampk_wasm_q4k_4r_tok1(hr, h_stride, h_row_stride, qr, q_stride, q_row_stride,
                                                      a_ptrs[0], nb);
            wasm_v128_store(out + rg * 4u, vr);
        }
        return;
    }
    for (size_t rg0 = 0u; rg0 < n_rg; rg0 += 8u) {
        size_t ng = (n_rg - rg0 < 8u) ? (n_rg - rg0) : 8u;
        for (size_t t0 = 0u; t0 < m; t0 += 4u) {
            size_t mt = (m - t0 < 4u) ? (m - t0) : 4u;
            v128_t acc[8][2][4];
            AMPK_WASM_NOUNROLL
            for (size_t rg = 0u; rg < ng; rg++) {
                AMPK_WASM_NOUNROLL
                for (size_t tk = 0u; tk < mt; tk++) {
                    acc[rg][0][tk] = wasm_f32x4_splat(0.0f);
                    acc[rg][1][tk] = wasm_f32x4_splat(0.0f);
                }
            }
            for (size_t s = 0u; s < nb; s++) {
                v128_t vda[4];
                ampk_wasm_v16 act[16][4];
                union { int32_t b32[16][4]; int32_t bsum[8][4]; } bias;
                ampk_wasm_load_a256_4t(a_ptrs, t0, mt, s, vda, act,
                                       is_q6 ? bias.b32 : NULL, is_q6 ? NULL : bias.bsum);
                size_t par = s & 1u;
                for (size_t rg = 0u; rg < ng; rg++) {
                    size_t rb = (rg0 + rg) * 4u;
                    const uint8_t *hb = hdr + rb * h_row_stride + s * h_stride;
                    const uint8_t *qb = qs + rb * q_row_stride + s * q_stride;
                    const uint8_t *hp[4] = { hb, hb + h_row_stride, hb + 2u * h_row_stride, hb + 3u * h_row_stride };
                    const uint8_t *qp[4] = { qb, qb + q_row_stride, qb + 2u * q_row_stride, qb + 3u * q_row_stride };
                    if (is_q6) ampk_wasm_q6k_4r_rg(hp, qp, act, bias.b32, vda, mt, acc[rg][par]);
                    else       ampk_wasm_q4k_4r_rg(hp, qp, act, bias.bsum, vda, mt, acc[rg][par]);
                }
            }
            AMPK_WASM_NOUNROLL
            for (size_t rg = 0u; rg < ng; rg++) {
                float *dst = out + (rg0 + rg) * m * 4u + t0 * 4u;
                AMPK_WASM_NOUNROLL
                for (size_t tk = 0u; tk < mt; tk++) {
                    wasm_v128_store(dst + tk * 4u, wasm_f32x4_add(acc[rg][0][tk], acc[rg][1][tk]));
                }
            }
        }
    }
}

void AMPK_WTIER_FN(ampk_dot_q6_k_4r_a8_256_)(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                             const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                             const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_wasm_qk_4r_core(1, hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}

void AMPK_WTIER_FN(ampk_dot_q4_k_4r_a8_256_)(const uint8_t *hdr, size_t h_stride, size_t h_row_stride,
                                             const uint8_t *qs, size_t q_stride, size_t q_row_stride, size_t n_rg,
                                             const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_wasm_qk_4r_core(0, hdr, h_stride, h_row_stride, qs, q_stride, q_row_stride, n_rg, a_ptrs, m, nb, out);
}

/* Compact 1-row multi-token Q4_K / Q6_K core (single-row path: zero 4x redundant work, 0-ULP bit-exact). */
AMPK_WASM_MINSIZE
static void ampk_wasm_qk_mt_core(int is_q6, const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                                 const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_wasm_zero_f32(out, m); return; }
    const v128_t m0f = wasm_u8x16_splat(0x0Fu), z = wasm_i32x4_splat(0);
    for (size_t tk = 0u; tk < m; tk++) {
        float acc[2] = {0.0f, 0.0f};
        for (size_t s = 0u; s < nb; s++) {
            const uint8_t *hb = hdr + s * h_stride, *qb = qs + s * q_stride;
            const uint8_t *ab = a_ptrs[tk] + s * AMPK_A8_256_BYTES;
            v128_t vss = z;
            float da = ampk_bits_f32(ampk_load_u32(ab));
            if (is_q6) {
                int32_t sb = 0;
                AMPK_WASM_NOUNROLL
                for (unsigned half = 0u; half < 2u; half++) {
                    const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u, *sc = hb + half * 8u;
                    AMPK_WASM_NOUNROLL
                    for (unsigned is = 0u; is < 2u; is++) {
                        unsigned o = is * 16u;
                        const uint8_t *aq = ab + 20u + half * 128u + o;
                        v128_t q1, q2, q3, q4;
                        ampk_wasm_q6k_unpack4(wasm_v128_load(ql + o), wasm_v128_load(ql + o + 32u),
                                              wasm_v128_load(qh + o), &q1, &q2, &q3, &q4);
                        AMPK_WASM_NOUNROLL
                        for (unsigned sub = 0u; sub < 4u; sub++) {
                            v128_t qv = q1; q1 = q2; q2 = q3; q3 = q4;
                            v128_t av = wasm_v128_load(aq + sub * 32u);
                            int32_t sk = (int8_t)sc[is + sub * 2u];
                            v128_t dv = ampk_wasm_dot16_v16(z, ampk_wasm_v16_s8(av), ampk_wasm_v16_u7(qv));
                            vss = wasm_i32x4_add(vss, wasm_i32x4_mul(dv, wasm_i32x4_splat(sk)));
                            sb += 32 * sk * ampk_wasm_bsum16(av);
                        }
                    }
                }
                acc[s & 1u] += (float)(ampk_wasm_hsum_i32(vss) - sb) * (ampk_f16_to_f32(ampk_load_u16(hb + 16u)) * da);
            } else {
                uint64_t sc64, mn64;
                int32_t sm = 0;
                ampk_wasm_q4k_unpack_u64(hb + 4u, &sc64, &mn64);
                AMPK_WASM_NOUNROLL
                for (unsigned p = 0u; p < 4u; p++) {
                    unsigned sh = p * 16u;
                    int32_t s_lo = (int32_t)((sc64 >> sh) & 0xFFu), s_hi = (int32_t)((sc64 >> (sh + 8u)) & 0xFFu);
                    int32_t m_lo = (int32_t)((mn64 >> sh) & 0xFFu), m_hi = (int32_t)((mn64 >> (sh + 8u)) & 0xFFu);
                    v128_t q0 = wasm_v128_load(qb + p * 32u), q1 = wasm_v128_load(qb + p * 32u + 16u);
                    const uint8_t *ap = ab + 20u + p * 64u;
                    v128_t d0 = ampk_wasm_dot32_v16(ampk_wasm_v16_s8(wasm_v128_load(ap)),
                                                    ampk_wasm_v16_s8(wasm_v128_load(ap + 16u)),
                                                    ampk_wasm_v16_u7(wasm_v128_and(q0, m0f)),
                                                    ampk_wasm_v16_u7(wasm_v128_and(q1, m0f)));
                    v128_t d1 = ampk_wasm_dot32_v16(ampk_wasm_v16_s8(wasm_v128_load(ap + 32u)),
                                                    ampk_wasm_v16_s8(wasm_v128_load(ap + 48u)),
                                                    ampk_wasm_v16_u7(wasm_u8x16_shr(q0, 4)),
                                                    ampk_wasm_v16_u7(wasm_u8x16_shr(q1, 4)));
                    vss = wasm_i32x4_add(vss, wasm_i32x4_add(wasm_i32x4_mul(d0, wasm_i32x4_splat(s_lo)),
                                                             wasm_i32x4_mul(d1, wasm_i32x4_splat(s_hi))));
                    sm += m_lo * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p) * 2u) +
                          m_hi * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + 1u) * 2u);
                }
                acc[s & 1u] += (float)ampk_wasm_hsum_i32(vss) * (ampk_f16_to_f32(ampk_load_u16(hb)) * da) -
                               (float)sm * (ampk_f16_to_f32(ampk_load_u16(hb + 2u)) * da);
            }
        }
        out[tk] = acc[0] + acc[1];
    }
}

AMPK_WASM_MINSIZE
static float ampk_wasm_qk_1tok(int is_q6, const uint8_t *hdr, size_t h_stride, const uint8_t *qs, size_t q_stride,
                               const uint8_t *a, size_t nb) {
    float r = 0.0f;
    ampk_wasm_qk_mt_core(is_q6, hdr, h_stride, qs, q_stride, &a, 1u, nb, &r);
    return r;
}

/* Public Q4_K / Q6_K entry points delegating to shared cores above. */
AMPK_WASM_MINSIZE void AMPK_WTIER_FN(ampk_dot_q6_k_mt_a8_256_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
    size_t q_stride, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_wasm_qk_mt_core(1, hdr, h_stride, qs, q_stride, a_ptrs, m, nb, out);
}
AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_q6_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    return nb ? ampk_wasm_qk_1tok(1, w + 192u, AMPK_Q6_K_BYTES, w, AMPK_Q6_K_BYTES, a, nb) : 0.0f;
}
AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_q6_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh,
    const uint8_t *a, size_t nb) {
    return ampk_wasm_qk_1tok(1, wh, AMPK_Q6_K_HDR_BYTES, wq, AMPK_Q6_K_Q_BYTES, a, nb);
}
AMPK_WASM_MINSIZE void AMPK_WTIER_FN(ampk_dot_q4_k_mt_a8_256_)(const uint8_t *hdr, size_t h_stride, const uint8_t *qs,
    size_t q_stride, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    ampk_wasm_qk_mt_core(0, hdr, h_stride, qs, q_stride, a_ptrs, m, nb, out);
}
AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_q4_k_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    return nb ? ampk_wasm_qk_1tok(0, w, AMPK_Q4_K_BYTES, w + 16u, AMPK_Q4_K_BYTES, a, nb) : 0.0f;
}
AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_q4_k_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh,
    const uint8_t *a, size_t nb) {
    return ampk_wasm_qk_1tok(0, wh, AMPK_Q4_K_HDR_BYTES, wq, AMPK_Q4_K_Q_BYTES, a, nb);
}

#endif /* AMPK_WASM_IMPL_H */
