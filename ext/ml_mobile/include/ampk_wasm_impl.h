/* WebAssembly SIMD128 and Relaxed-SIMD shared kernels (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3,
 * 5.3-5.5, 7.9 and 8.1). Each tier defines AMPK_WASM_TIER (and AMPK_WASM_RELAXED for relaxed SIMD),
 * then includes this header once. Baseline A8/Q8_0/f32 kernels are emitted once in ampk_tier_wasm.c. */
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

#define W_LD(p) wasm_v128_load(p)
#define W_ST(p, v) wasm_v128_store((p), (v))
#define W_I32(x) wasm_i32x4_splat(x)
#define W_F32(x) wasm_f32x4_splat(x)
#define W_U8(x) wasm_u8x16_splat(x)
#define W_IA wasm_i32x4_add
#define W_IM wasm_i32x4_mul
#define W_FA wasm_f32x4_add
#define W_AN wasm_v128_and

#if defined(AMPK_WASM_RELAXED)
typedef struct { v128_t v; } ampk_wasm_v16;
static inline ampk_wasm_v16 w_v16_s8(v128_t a) { return (ampk_wasm_v16){a}; }
static inline ampk_wasm_v16 w_v16_u7(v128_t q) { return (ampk_wasm_v16){q}; }
static inline v128_t w_dot16(v128_t acc, ampk_wasm_v16 a, ampk_wasm_v16 b) { return wasm_i32x4_relaxed_dot_i8x16_i7x16_add(a.v, b.v, acc); }
static inline v128_t w_dot32(ampk_wasm_v16 a0, ampk_wasm_v16 a1, ampk_wasm_v16 b0, ampk_wasm_v16 b1) { return w_dot16(w_dot16(W_I32(0), a0, b0), a1, b1); }
AMPK_WASM_INLINE void w_q4_unpack(v128_t p, ampk_wasm_v16 *lo, ampk_wasm_v16 *hi) {
    v128_t r = wasm_v128_xor(p, W_U8(0x88u)); *lo = w_v16_u7(W_AN(r, W_U8(0x0Fu))); *hi = w_v16_u7(wasm_u8x16_shr(r, 4));
}
#else
typedef struct { v128_t lo, hi; } ampk_wasm_v16;
static inline ampk_wasm_v16 w_v16_s8(v128_t a) { return (ampk_wasm_v16){wasm_i16x8_extend_low_i8x16(a), wasm_i16x8_extend_high_i8x16(a)}; }
static inline ampk_wasm_v16 w_v16_u7(v128_t q) { return (ampk_wasm_v16){wasm_u16x8_extend_low_u8x16(q), wasm_u16x8_extend_high_u8x16(q)}; }
static inline v128_t w_dot16_i16(v128_t al, v128_t ah, v128_t wl, v128_t wh) { return W_IA(wasm_i32x4_dot_i16x8(al, wl), wasm_i32x4_dot_i16x8(ah, wh)); }
static inline v128_t w_dot32_i16(v128_t a0l, v128_t a0h, v128_t a1l, v128_t a1h, v128_t w0l, v128_t w0h, v128_t w1l, v128_t w1h) {
    return W_IA(w_dot16_i16(a0l, a0h, w0l, w0h), w_dot16_i16(a1l, a1h, w1l, w1h));
}
static inline v128_t w_dot16(v128_t acc, ampk_wasm_v16 a, ampk_wasm_v16 b) { return W_IA(acc, w_dot16_i16(a.lo, a.hi, b.lo, b.hi)); }
static inline v128_t w_dot32(ampk_wasm_v16 a0, ampk_wasm_v16 a1, ampk_wasm_v16 b0, ampk_wasm_v16 b1) { return w_dot32_i16(a0.lo, a0.hi, a1.lo, a1.hi, b0.lo, b0.hi, b1.lo, b1.hi); }
AMPK_WASM_INLINE void w_q4_unpack(v128_t p, ampk_wasm_v16 *lo, ampk_wasm_v16 *hi) { *lo = w_v16_s8(wasm_i8x16_shl(p, 4)); *hi = w_v16_s8(W_AN(p, W_U8(0xF0u))); }
#endif

static inline v128_t w_scale_i32(v128_t v, v128_t dw, v128_t vda) { return wasm_f32x4_mul(wasm_f32x4_convert_i32x4(v), wasm_f32x4_mul(dw, vda)); }
static inline int32_t w_hsum_i32(v128_t v) { v128_t s1 = W_IA(v, wasm_i32x4_shuffle(v, v, 2, 3, 0, 1)); return wasm_i32x4_extract_lane(s1, 0) + wasm_i32x4_extract_lane(s1, 1); }
static inline v128_t w_hsum2(v128_t s0, v128_t s1) { return W_IA(wasm_i32x4_shuffle(s0, s1, 0, 1, 4, 5), wasm_i32x4_shuffle(s0, s1, 2, 3, 6, 7)); }
static inline v128_t w_hsum2_fin(v128_t p01, v128_t p23) { return W_IA(wasm_i32x4_shuffle(p01, p23, 0, 2, 4, 6), wasm_i32x4_shuffle(p01, p23, 1, 3, 5, 7)); }
static inline v128_t w_hsum4(v128_t s0, v128_t s1, v128_t s2, v128_t s3) { return w_hsum2_fin(w_hsum2(s0, s1), w_hsum2(s2, s3)); }
AMPK_WASM_NOINLINE static v128_t w_hsum4_sb(v128_t s0, v128_t s1, v128_t s2, v128_t s3) { return w_hsum4(s0, s1, s2, s3); }
static inline int32_t w_bsum16(v128_t a_s8) { return w_hsum_i32(wasm_i32x4_extadd_pairwise_i16x8(wasm_i16x8_extadd_pairwise_i8x16(a_s8))); }
static inline void w_block_step(float acc[2], size_t b, int32_t isum, const uint8_t *wb, const uint8_t *ab) { acc[b & 1u] += (float)isum * (ampk_f16_to_f32(ampk_load_u16(wb)) * ampk_f16_to_f32(ampk_load_u16(ab))); }
static inline v128_t w_f16x4_cold(const uint8_t *p) { return ampk_wasm_f16x4_slow_u32(wasm_u32x4_extend_low_u16x8(wasm_v128_load64_zero(p))); }
static inline v128_t w_f16x4_ptrs(int fast, const uint8_t *p0, const uint8_t *p1, const uint8_t *p2, const uint8_t *p3) {
    v128_t h4 = wasm_u32x4_make(ampk_load_u16(p0), ampk_load_u16(p1), ampk_load_u16(p2), ampk_load_u16(p3));
    return fast ? ampk_wasm_f16x4_from_u32x4(h4) : ampk_wasm_f16x4_slow_u32(h4);
}
static inline void w_f16x4_pairs_ptrs(const uint8_t *h0, const uint8_t *h1, const uint8_t *h2, const uint8_t *h3, v128_t *oa, v128_t *ob) {
    v128_t p01, p23; ampk_wasm_f16x8_from_v128_compact(wasm_u32x4_make(ampk_load_u32(h0), ampk_load_u32(h1), ampk_load_u32(h2), ampk_load_u32(h3)), &p01, &p23);
    *oa = wasm_i32x4_shuffle(p01, p23, 0, 2, 4, 6); *ob = wasm_i32x4_shuffle(p01, p23, 1, 3, 5, 7);
}
static inline void w_q4k_unpack_u64(const uint8_t *sc12, uint64_t *osc, uint64_t *omn) { *osc = ampk_q4k_unpack1_u64(0, sc12); *omn = ampk_q4k_unpack1_u64(1, sc12); }
static inline void w_transpose4_i32(const v128_t in[4], v128_t out[4]) {
    v128_t t0 = wasm_i32x4_shuffle(in[0], in[1], 0, 4, 1, 5), t1 = wasm_i32x4_shuffle(in[2], in[3], 0, 4, 1, 5);
    v128_t t2 = wasm_i32x4_shuffle(in[0], in[1], 2, 6, 3, 7), t3 = wasm_i32x4_shuffle(in[2], in[3], 2, 6, 3, 7);
    out[0] = wasm_i64x2_shuffle(t0, t1, 0, 2); out[1] = wasm_i64x2_shuffle(t0, t1, 1, 3); out[2] = wasm_i64x2_shuffle(t2, t3, 0, 2); out[3] = wasm_i64x2_shuffle(t2, t3, 1, 3);
}
static inline void w_load_pair_2x8(const uint8_t *c0, const uint8_t *c1, v128_t *r0, v128_t *r1) {
    v128_t p0 = W_LD(c0), p1 = W_LD(c1); *r0 = wasm_i64x2_shuffle(p0, p1, 0, 2); *r1 = wasm_i64x2_shuffle(p0, p1, 1, 3);
}
AMPK_WASM_INLINE void w_q6k_unpack4(v128_t ql0, v128_t ql1, v128_t qh0, v128_t *q0, v128_t *q1, v128_t *q2, v128_t *q3) {
    const v128_t m0f = W_U8(0x0Fu), m30 = W_U8(0x30u);
    *q0 = wasm_v128_or(W_AN(ql0, m0f), W_AN(wasm_i16x8_shl(qh0, 4), m30)); *q1 = wasm_v128_or(W_AN(ql1, m0f), W_AN(wasm_i16x8_shl(qh0, 2), m30));
    *q2 = wasm_v128_or(wasm_u8x16_shr(ql0, 4), W_AN(qh0, m30)); *q3 = wasm_v128_or(wasm_u8x16_shr(ql1, 4), W_AN(wasm_u16x8_shr(qh0, 2), m30));
}

#if !defined(AMPK_WASM_RELAXED)
static inline v128_t w_dot16_s8(v128_t acc, v128_t a, v128_t b) {
    return W_IA(acc, W_IA(wasm_i32x4_extadd_pairwise_i16x8(wasm_i16x8_extmul_low_i8x16(a, b)), wasm_i32x4_extadd_pairwise_i16x8(wasm_i16x8_extmul_high_i8x16(a, b))));
}
static inline int w_scan_amax(const float *x, size_t n_elems, uint32_t *out_bits) {
    v128_t bad = W_I32(0), mag = bad; const v128_t expo = W_I32(0x7F800000), abs_m = W_I32(0x7FFFFFFF);
    for (int i = 0; i < (int)(n_elems >> 2); i++) {
        v128_t u = W_LD(x + 4 * i); bad = wasm_v128_or(bad, wasm_i32x4_eq(W_AN(u, expo), expo)); mag = wasm_u32x4_max(mag, W_AN(u, abs_m));
    }
    if (wasm_v128_any_true(bad)) return 0;
    v128_t m1 = wasm_u32x4_max(mag, wasm_i32x4_shuffle(mag, mag, 2, 3, 0, 1));
    *out_bits = (uint32_t)wasm_u32x4_extract_lane(wasm_u32x4_max(m1, wasm_i32x4_shuffle(m1, m1, 1, 0, 3, 2)), 0); return 1;
}
static inline int32_t w_quant32(const float *x, float id, uint8_t *dst) {
    const v128_t vid = W_F32(id), lo = W_I32(-127), hi = W_I32(127); v128_t sum = W_I32(0);
    for (int i = 0; i < 8; i += 4) {
        v128_t q[4];
        for (int k = 0; k < 4; k++) q[k] = wasm_i32x4_min(wasm_i32x4_max(wasm_i32x4_trunc_sat_f32x4(wasm_f32x4_nearest(wasm_f32x4_mul(W_LD(x + 4 * (i + k)), vid))), lo), hi);
        sum = W_IA(sum, W_IA(W_IA(q[0], q[1]), W_IA(q[2], q[3])));
        W_ST(dst + 4 * i, wasm_i8x16_narrow_i16x8(wasm_i16x8_narrow_i32x4(q[0], q[1]), wasm_i16x8_narrow_i32x4(q[2], q[3])));
    }
    return w_hsum_i32(sum);
}
AMPK_DEF_QUANT_A8(AMPK_WASM_MINSIZE static, w_quant_a8_core, w_scan_amax, w_quant32, ampk_f32_to_f16, )
AMPK_WASM_MINSIZE size_t ampk_quant_a8_32_wasm(const float *x, size_t k, uint8_t *out) { return w_quant_a8_core(0, x, k, out); }
AMPK_WASM_MINSIZE size_t ampk_quant_a8_256_wasm(const float *x, size_t k, uint8_t *out) { return w_quant_a8_core(1, x, k, out); }

float ampk_dot_f32_wasm(const float *x, const float *y, size_t n) {
    v128_t p03 = W_F32(0.0f), p47 = p03; size_t e = 0u;
    for (; e + 8u <= n; e += 8u) { p03 = W_FA(p03, wasm_f32x4_mul(W_LD(x + e), W_LD(y + e))); p47 = W_FA(p47, wasm_f32x4_mul(W_LD(x + e + 4u), W_LD(y + e + 4u))); }
    float p[8]; W_ST(p, p03); W_ST(p + 4, p47);
    for (size_t j = 0u; e < n; e++, j++) p[j] += x[e] * y[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}
AMPK_WASM_MINSIZE float ampk_dot_q8_0_a8_32_wasm(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f};
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q8_0_BYTES, *ab = a + b * AMPK_A8_32_BYTES;
        w_block_step(acc, b, w_hsum_i32(w_dot16_s8(w_dot16_s8(W_I32(0), W_LD(wb + 2u), W_LD(ab + 4u)), W_LD(wb + 18u), W_LD(ab + 20u))), wb, ab);
    }
    return acc[0] + acc[1];
}
void ampk_dot_q8_0_4r_a8_32_wasm(const uint8_t *w, size_t wrs, const uint8_t *a, size_t nb, float out[4]) {
    v128_t acc0 = W_F32(0.0f), acc1 = acc0;
    if (nb == 0u) { W_ST(out, acc0); return; }
    AMPK_WASM_NOUNROLL for (size_t b = 0u; b < nb; b++) {
        const uint8_t *ab = a + b * AMPK_A8_32_BYTES, *wb = w + b * AMPK_Q8_0_BYTES;
        ampk_wasm_v16 a0 = w_v16_s8(W_LD(ab + 4u)), a1 = w_v16_s8(W_LD(ab + 20u)); v128_t s[4];
        for (unsigned r = 0u; r < 4u; r++) { const uint8_t *wr = wb + r * wrs; s[r] = w_dot32(a0, a1, w_v16_s8(W_LD(wr + 2u)), w_v16_s8(W_LD(wr + 18u))); }
        v128_t vt = w_scale_i32(w_hsum4_sb(s[0], s[1], s[2], s[3]), w_f16x4_ptrs(1, wb, wb + wrs, wb + 2u * wrs, wb + 3u * wrs), W_F32(ampk_f16_to_f32(ampk_load_u16(ab))));
        if (b & 1u) acc1 = W_FA(acc1, vt); else acc0 = W_FA(acc0, vt);
    }
    W_ST(out, W_FA(acc0, acc1));
}
AMPK_WASM_MINSIZE size_t ampk_dot_q8_0_l1_mt_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_zero_f32(out, m * 4u); return 0; }
    for (size_t t0 = 0u; t0 < m; t0 += 4u) {
        size_t mt = (m - t0 < 4u) ? (m - t0) : 4u; v128_t acc[2][4];
        AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < 4u; tk++) acc[0][tk] = acc[1][tk] = W_F32(0.0f);
        for (size_t b = 0u; b < nb; b++) {
            const uint8_t *wb = wq + b * 128u; ampk_wasm_v16 w0[4], w1[4];
            for (unsigned r = 0u; r < 4u; r++) { w0[r] = w_v16_s8(W_LD(wb + r * 32u)); w1[r] = w_v16_s8(W_LD(wb + r * 32u + 16u)); }
            v128_t dw = w_f16x4_cold(ws + b * 8u), *ac = acc[b & 1u];
            AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) {
                const uint8_t *ab = a_ptrs[t0 + tk] + b * AMPK_A8_32_BYTES;
                ampk_wasm_v16 a0 = w_v16_s8(W_LD(ab + 4u)), a1 = w_v16_s8(W_LD(ab + 20u)); v128_t s[4];
                AMPK_WASM_NOUNROLL for (unsigned r = 0u; r < 4u; r++) s[r] = w_dot32(a0, a1, w0[r], w1[r]);
                ac[tk] = W_FA(ac[tk], w_scale_i32(w_hsum4_sb(s[0], s[1], s[2], s[3]), dw, W_F32(ampk_f16_to_f32(ampk_load_u16(ab)))));
            }
        }
        AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) W_ST(out + (t0 + tk) * 4u, W_FA(acc[0][tk], acc[1][tk]));
    }
    return 0;
}
AMPK_WASM_MINSIZE size_t ampk_dot_q8_0_l1_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float o[4]) { ampk_dot_q8_0_l1_mt_a8_32_wasm(wq, ws, &a, 1u, nb, o); return 0; }

static inline void w_q8_l2_load_pair(const uint8_t *wb, unsigned o, v128_t wl[4], v128_t wh[4]) {
    for (unsigned c = 0u; c < 4u; c++) { v128_t cv = W_LD(wb + c * 64u + o); wl[c] = wasm_i16x8_extend_low_i8x16(cv); wh[c] = wasm_i16x8_extend_high_i8x16(cv); }
}
static inline void w_q8_l2_tok1(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float out[8]) {
    v128_t a00 = W_F32(0.0f), a01 = a00, a10 = a00, a11 = a00;
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = wq + b * 256u, *ab = a + b * AMPK_A8_32_BYTES;
        ampk_wasm_v16 a0 = w_v16_s8(W_LD(ab + 4u)), a1 = w_v16_s8(W_LD(ab + 20u));
        v128_t vda = W_F32(ampk_f16_to_f32(ampk_load_u16(ab))), sr[8], dw0, dw1;
        AMPK_WASM_NOUNROLL for (unsigned pr = 0u; pr < 4u; pr++) {
            v128_t wl[4], wh[4]; w_q8_l2_load_pair(wb, pr * 16u, wl, wh);
            sr[2u * pr] = w_dot32_i16(a0.lo, a0.hi, a1.lo, a1.hi, wl[0], wl[1], wl[2], wl[3]);
            sr[2u * pr + 1u] = w_dot32_i16(a0.lo, a0.hi, a1.lo, a1.hi, wh[0], wh[1], wh[2], wh[3]);
        }
        ampk_wasm_f16x8_to_f32x4x2_compact(ws + b * 16u, &dw0, &dw1);
        v128_t t0 = w_scale_i32(w_hsum4(sr[0], sr[1], sr[2], sr[3]), dw0, vda), t1 = w_scale_i32(w_hsum4(sr[4], sr[5], sr[6], sr[7]), dw1, vda);
        if (b & 1u) { a01 = W_FA(a01, t0); a11 = W_FA(a11, t1); } else { a00 = W_FA(a00, t0); a10 = W_FA(a10, t1); }
    }
    W_ST(out, W_FA(a00, a01)); W_ST(out + 4u, W_FA(a10, a11));
}
void ampk_dot_q8_0_l2_rg_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, size_t qrg, size_t srg, size_t n_rg, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_zero_f32(out, n_rg * m * 8u); return; }
    if (m == 1u) { for (size_t rg = 0u; rg < n_rg; rg++) { w_q8_l2_tok1(wq + rg * qrg, ws + rg * srg, a_ptrs[0], nb, out + rg * 8u); } return; }
    for (size_t rg0 = 0u; rg0 < n_rg; rg0 += 8u) {
        size_t ng = (n_rg - rg0 < 8u) ? (n_rg - rg0) : 8u;
        for (size_t t0 = 0u; t0 < m; t0 += 4u) {
            size_t mt = (m - t0 < 4u) ? (m - t0) : 4u; v128_t acc[8][2][4][2], zf = W_F32(0.0f);
            for (size_t rg = 0u; rg < ng; rg++) for (size_t tk = 0u; tk < mt; tk++) acc[rg][0][tk][0] = acc[rg][0][tk][1] = acc[rg][1][tk][0] = acc[rg][1][tk][1] = zf;
            for (size_t b = 0u; b < nb; b++) {
                ampk_wasm_v16 a0[4], a1[4]; v128_t vda[4];
                for (size_t tk = 0u; tk < 4u; tk++) {
                    const uint8_t *ab = a_ptrs[t0 + (tk < mt ? tk : 0u)] + b * AMPK_A8_32_BYTES;
                    a0[tk] = w_v16_s8(W_LD(ab + 4u)); a1[tk] = w_v16_s8(W_LD(ab + 20u)); vda[tk] = W_F32(ampk_f16_to_f32(ampk_load_u16(ab)));
                }
                for (size_t rg = 0u; rg < ng; rg++) {
                    const uint8_t *wb = wq + (rg0 + rg) * qrg + b * 256u; v128_t dw[2];
                    ampk_wasm_f16x8_to_f32x4x2_compact(ws + (rg0 + rg) * srg + b * 16u, &dw[0], &dw[1]);
                    AMPK_WASM_NOUNROLL for (unsigned h = 0u; h < 2u; h++) {
                        v128_t p_r[4][2];
                        AMPK_WASM_NOUNROLL for (unsigned ri = 0u; ri < 2u; ri++) {
                            v128_t wl[4], wh[4]; w_q8_l2_load_pair(wb, (h * 4u + ri * 2u) * 8u, wl, wh);
                            for (unsigned tk = 0u; tk < 4u; tk++)
                                p_r[tk][ri] = w_hsum2(w_dot32_i16(a0[tk].lo, a0[tk].hi, a1[tk].lo, a1[tk].hi, wl[0], wl[1], wl[2], wl[3]),
                                                      w_dot32_i16(a0[tk].lo, a0[tk].hi, a1[tk].lo, a1[tk].hi, wh[0], wh[1], wh[2], wh[3]));
                        }
                        for (size_t tk = 0u; tk < mt; tk++) acc[rg][b & 1u][tk][h] = W_FA(acc[rg][b & 1u][tk][h], w_scale_i32(w_hsum2_fin(p_r[tk][0], p_r[tk][1]), dw[h], vda[tk]));
                    }
                }
            }
            AMPK_WASM_NOUNROLL for (size_t rg = 0u; rg < ng; rg++) {
                float *dst = out + (rg0 + rg) * m * 8u + t0 * 8u;
                AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) { W_ST(dst + tk * 8u, W_FA(acc[rg][0][tk][0], acc[rg][1][tk][0])); W_ST(dst + tk * 8u + 4u, W_FA(acc[rg][0][tk][1], acc[rg][1][tk][1])); }
            }
        }
    }
}
AMPK_WASM_MINSIZE size_t ampk_dot_q8_0_l2_a8_32_wasm(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { ampk_dot_q8_0_l2_rg_a8_32_wasm(wq, ws, 0u, 0u, 1u, a, m, nb, o); return 0; }
#endif

/* ---- Q4_0, Q4_K and Q6_K kernels ---- */
AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_q4_0_a8_32_)(const uint8_t *w, const uint8_t *a, size_t nb) {
    float acc[2] = {0.0f, 0.0f}; const v128_t lm = W_U8(0x0Fu);
    for (size_t b = 0u; b < nb; b++) {
        const uint8_t *wb = w + b * AMPK_Q4_0_BYTES, *ab = a + b * AMPK_A8_32_BYTES; v128_t pk = W_LD(wb + 2u);
        int32_t isum = w_hsum_i32(w_dot32(w_v16_s8(W_LD(ab + 4u)), w_v16_s8(W_LD(ab + 20u)), w_v16_u7(W_AN(pk, lm)), w_v16_u7(wasm_u8x16_shr(pk, 4)))) - 8 * (int32_t)(int16_t)ampk_load_u16(ab + 2u);
        w_block_step(acc, b, isum, wb, ab);
    }
    return acc[0] + acc[1];
}
AMPK_WASM_INLINE void w_q4_4r_step(v128_t *acc, v128_t p0, v128_t p1, v128_t p2, v128_t p3, const uint8_t *ws4, const uint8_t *const *a_tile, size_t mt, size_t b) {
    ampk_wasm_v16 wl0, wh0, wl1, wh1, wl2, wh2, wl3, wh3;
    w_q4_unpack(p0, &wl0, &wh0); w_q4_unpack(p1, &wl1, &wh1); w_q4_unpack(p2, &wl2, &wh2); w_q4_unpack(p3, &wl3, &wh3);
    v128_t dw = w_f16x4_cold(ws4);
    AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) {
        const uint8_t *ab = a_tile[tk] + b * AMPK_A8_32_BYTES; ampk_wasm_v16 a0 = w_v16_s8(W_LD(ab + 4u)), a1 = w_v16_s8(W_LD(ab + 20u));
        v128_t h4 = w_hsum4(w_dot32(a0, a1, wl0, wh0), w_dot32(a0, a1, wl1, wh1), w_dot32(a0, a1, wl2, wh2), w_dot32(a0, a1, wl3, wh3));
#if defined(AMPK_WASM_RELAXED)
        v128_t sums = wasm_i32x4_sub(h4, W_I32(8 * (int32_t)(int16_t)ampk_load_u16(ab + 2u)));
#else
        v128_t sums = wasm_i32x4_shr(h4, 4);
#endif
        acc[tk] = W_FA(acc[tk], w_scale_i32(sums, dw, W_F32(ampk_f16_to_f32(ampk_load_u16(ab)))));
    }
}
AMPK_WASM_MINSIZE static void w_q4_l12_core(int is_l2, const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    size_t nrow = is_l2 ? 8u : 4u;
    if (nb == 0u) { ampk_zero_f32(out, m * nrow); return; }
    for (size_t t0 = 0u; t0 < m; t0 += nrow) {
        size_t mt = (m - t0 < nrow) ? (m - t0) : nrow;
        for (size_t r0 = 0u; r0 < nrow; r0 += 4u) {
            v128_t acc[2][8]; AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) acc[0][tk] = acc[1][tk] = W_F32(0.0f);
            AMPK_WASM_NOUNROLL for (size_t b = 0u; b < nb; b++) {
                v128_t p0, p1, p2, p3;
                if (is_l2) { const uint8_t *wb = wq + b * 128u; w_load_pair_2x8(wb + r0 * 8u, wb + 64u + r0 * 8u, &p0, &p1); w_load_pair_2x8(wb + (r0 + 2u) * 8u, wb + 64u + (r0 + 2u) * 8u, &p2, &p3); }
                else { const uint8_t *wb = wq + b * 64u; p0 = W_LD(wb); p1 = W_LD(wb + 16u); p2 = W_LD(wb + 32u); p3 = W_LD(wb + 48u); }
                w_q4_4r_step(acc[b & 1u], p0, p1, p2, p3, ws + (b * nrow + r0) * 2u, a_ptrs + t0, mt, b);
            }
            AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) W_ST(out + (t0 + tk) * nrow + r0, W_FA(acc[0][tk], acc[1][tk]));
        }
    }
}
AMPK_WASM_MINSIZE size_t AMPK_WTIER_FN(ampk_dot_q4_0_l1_mt_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { w_q4_l12_core(0, wq, ws, a, m, nb, o); return 0; }
AMPK_WASM_MINSIZE size_t AMPK_WTIER_FN(ampk_dot_q4_0_l1_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *a, size_t nb, float o[4]) { w_q4_l12_core(0, wq, ws, &a, 1u, nb, o); return 0; }
AMPK_WASM_MINSIZE size_t AMPK_WTIER_FN(ampk_dot_q4_0_l2_a8_32_)(const uint8_t *wq, const uint8_t *ws, const uint8_t *const *a, size_t m, size_t nb, float *o) { w_q4_l12_core(1, wq, ws, a, m, nb, o); return 0; }

AMPK_WASM_NOINLINE static v128_t w_q6k_4r_tok1(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs, const uint8_t *a, size_t nb) {
    const v128_t z = W_I32(0); v128_t acc0 = W_F32(0.0f), acc1 = acc0;
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES, *hb = hdr + s * hs, *qb = qs + s * qst;
        v128_t vda = W_F32(ampk_bits_f32(ampk_load_u32(ab))), vss0 = z, vss1 = z, vss2 = z, vss3 = z; int32_t sb0 = 0, sb1 = 0, sb2 = 0, sb3 = 0;
        AMPK_WASM_NOUNROLL for (unsigned half = 0u; half < 2u; half++) {
            AMPK_WASM_NOUNROLL for (unsigned is = 0u; is < 2u; is++) {
                unsigned o = is * 16u; const uint8_t *aq = ab + 20u + half * 128u + o, *qr = qb + half * 64u, *qhr = qb + 128u + half * 32u, *hr = hb + half * 8u;
                v128_t av0 = W_LD(aq), av2 = W_LD(aq + 32u), av4 = W_LD(aq + 64u), av6 = W_LD(aq + 96u);
                int32_t b0 = 32 * w_bsum16(av0), b2 = 32 * w_bsum16(av2), b4 = 32 * w_bsum16(av4), b6 = 32 * w_bsum16(av6);
                ampk_wasm_v16 a0 = w_v16_s8(av0), a2 = w_v16_s8(av2), a4 = w_v16_s8(av4), a6 = w_v16_s8(av6);
                AMPK_WASM_NOUNROLL for (unsigned r = 0u; r < 4u; r++) {
                    v128_t q0, q1, q2, q3; w_q6k_unpack4(W_LD(qr + o), W_LD(qr + o + 32u), W_LD(qhr + o), &q0, &q1, &q2, &q3);
                    int32_t s0 = (int8_t)hr[is], s2 = (int8_t)hr[is + 2u], s4 = (int8_t)hr[is + 4u], s6 = (int8_t)hr[is + 6u];
                    v128_t p02 = W_IA(W_IM(w_dot16(z, a0, w_v16_u7(q0)), W_I32(s0)), W_IM(w_dot16(z, a2, w_v16_u7(q1)), W_I32(s2)));
                    v128_t p46 = W_IA(W_IM(w_dot16(z, a4, w_v16_u7(q2)), W_I32(s4)), W_IM(w_dot16(z, a6, w_v16_u7(q3)), W_I32(s6)));
                    v128_t tv = W_IA(vss0, W_IA(p02, p46)); int32_t tb = sb0 + s0 * b0 + s2 * b2 + s4 * b4 + s6 * b6;
                    vss0 = vss1; vss1 = vss2; vss2 = vss3; vss3 = tv; sb0 = sb1; sb1 = sb2; sb2 = sb3; sb3 = tb;
                    if (r + 1u < 4u) { qr += qrs; qhr += qrs; hr += hrs; }
                }
            }
        }
        v128_t vt = w_scale_i32(wasm_i32x4_sub(w_hsum4(vss0, vss1, vss2, vss3), wasm_i32x4_make(sb0, sb1, sb2, sb3)), w_f16x4_ptrs(0, hb + 16u, hb + hrs + 16u, hb + 2u * hrs + 16u, hb + 3u * hrs + 16u), vda);
        if (s & 1u) acc1 = W_FA(acc1, vt); else acc0 = W_FA(acc0, vt);
    }
    return W_FA(acc0, acc1);
}
AMPK_WASM_NOINLINE static v128_t w_q4k_4r_tok1(const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs, const uint8_t *a, size_t nb) {
    const v128_t m0f = W_U8(0x0Fu), z = W_I32(0); v128_t acc0 = W_F32(0.0f), acc1 = acc0;
    for (size_t s = 0u; s < nb; s++) {
        const uint8_t *ab = a + s * AMPK_A8_256_BYTES, *qb = qs + s * qst, *h0 = hdr + s * hs, *h1 = h0 + hrs, *h2 = h1 + hrs, *h3 = h2 + hrs;
        v128_t vda = W_F32(ampk_bits_f32(ampk_load_u32(ab))), vbs = W_LD(ab + 4u);
        uint64_t sc0, sc1, sc2, sc3, mn0, mn1, mn2, mn3;
        w_q4k_unpack_u64(h0 + 4u, &sc0, &mn0); w_q4k_unpack_u64(h1 + 4u, &sc1, &mn1); w_q4k_unpack_u64(h2 + 4u, &sc2, &mn2); w_q4k_unpack_u64(h3 + 4u, &sc3, &mn3);
        v128_t vsm4 = w_hsum4(wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn0, 0)), vbs), wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn1, 0)), vbs),
                              wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn2, 0)), vbs), wasm_i32x4_dot_i16x8(wasm_u16x8_extend_low_u8x16(wasm_u64x2_make(mn3, 0)), vbs));
        v128_t vss0 = z, vss1 = z, vss2 = z, vss3 = z, vdw, vdm;
        AMPK_WASM_NOUNROLL for (unsigned p = 0u; p < 4u; p++) {
            const uint8_t *ap = ab + 20u + p * 64u, *qr = qb + p * 32u; unsigned sh = p * 16u;
            ampk_wasm_v16 a0 = w_v16_s8(W_LD(ap)), a1 = w_v16_s8(W_LD(ap + 16u)), a2 = w_v16_s8(W_LD(ap + 32u)), a3 = w_v16_s8(W_LD(ap + 48u));
            AMPK_WASM_NOUNROLL for (unsigned r = 0u; r < 4u; r++) {
                v128_t w0 = W_LD(qr), w1 = W_LD(qr + 16u);
                v128_t d0 = w_dot32(a0, a1, w_v16_u7(W_AN(w0, m0f)), w_v16_u7(W_AN(w1, m0f))), d1 = w_dot32(a2, a3, w_v16_u7(wasm_u8x16_shr(w0, 4)), w_v16_u7(wasm_u8x16_shr(w1, 4)));
                v128_t tv = W_IA(vss0, W_IA(W_IM(d0, W_I32((int32_t)((sc0 >> sh) & 0xFFu))), W_IM(d1, W_I32((int32_t)((sc0 >> (sh + 8u)) & 0xFFu)))));
                vss0 = vss1; vss1 = vss2; vss2 = vss3; vss3 = tv; uint64_t ts = sc0; sc0 = sc1; sc1 = sc2; sc2 = sc3; sc3 = ts;
                if (r + 1u < 4u) qr += qrs;
            }
        }
        w_f16x4_pairs_ptrs(h0, h1, h2, h3, &vdw, &vdm);
        v128_t vt = wasm_f32x4_sub(w_scale_i32(w_hsum4(vss0, vss1, vss2, vss3), vdw, vda), w_scale_i32(vsm4, vdm, vda));
        if (s & 1u) acc1 = W_FA(acc1, vt); else acc0 = W_FA(acc0, vt);
    }
    return W_FA(acc0, acc1);
}

AMPK_WASM_INLINE void w_load_a256_4t(const uint8_t *const *a_ptrs, size_t t0, size_t mt, size_t s, v128_t vda[4], ampk_wasm_v16 act[16][4], int32_t (*b32)[4], int32_t (*bsum)[4]) {
    AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < 4u; tk++) {
        const uint8_t *ab = a_ptrs[t0 + (tk < mt ? tk : 0u)] + s * AMPK_A8_256_BYTES; vda[tk] = W_F32(ampk_bits_f32(ampk_load_u32(ab)));
        if (bsum) { AMPK_WASM_NOUNROLL for (unsigned j = 0u; j < 8u; j++) bsum[j][tk] = (int32_t)(int16_t)ampk_load_u16(ab + 4u + j * 2u); }
        AMPK_WASM_NOUNROLL for (unsigned j = 0u; j < 16u; j++) { v128_t a = W_LD(ab + 20u + j * 16u); if (b32) { b32[j][tk] = 32 * w_bsum16(a); } act[j][tk] = w_v16_s8(a); }
    }
}
AMPK_WASM_INLINE void w_q6k_4r_rg(const uint8_t *const hp[4], const uint8_t *const qp[4], const ampk_wasm_v16 act[16][4], const int32_t b32[16][4], const v128_t vda[4], size_t mt, v128_t acc_rg[4]) {
    const v128_t z = W_I32(0); v128_t vss_r[4][4], vsb_row[4], vsb_t[4];
    AMPK_WASM_NOUNROLL for (unsigned r = 0u; r < 4u; r++) {
        v128_t sv0 = z, sv1 = z, sv2 = z, sv3 = z, vsb = z;
        AMPK_WASM_NOUNROLL for (unsigned half = 0u; half < 2u; half++) {
            const uint8_t *ql = qp[r] + half * 64u, *qh = qp[r] + 128u + half * 32u, *sc = hp[r] + half * 8u;
            AMPK_WASM_NOUNROLL for (unsigned is = 0u; is < 2u; is++) {
                unsigned o = is * 16u, jb = half * 8u + is; v128_t q1, q2, q3, q4;
                w_q6k_unpack4(W_LD(ql + o), W_LD(ql + o + 32u), W_LD(qh + o), &q1, &q2, &q3, &q4);
                AMPK_WASM_NOUNROLL for (unsigned sub = 0u; sub < 4u; sub++) {
                    v128_t qr = q1; q1 = q2; q2 = q3; q3 = q4;
                    unsigned jj = jb + sub * 2u; v128_t vsk = W_I32((int8_t)sc[is + sub * 2u]); ampk_wasm_v16 qv = w_v16_u7(qr);
                    sv0 = W_IA(sv0, W_IM(w_dot16(z, act[jj][0], qv), vsk)); sv1 = W_IA(sv1, W_IM(w_dot16(z, act[jj][1], qv), vsk));
                    sv2 = W_IA(sv2, W_IM(w_dot16(z, act[jj][2], qv), vsk)); sv3 = W_IA(sv3, W_IM(w_dot16(z, act[jj][3], qv), vsk));
                    vsb = W_IA(vsb, W_IM(W_LD(b32[jj]), vsk));
                }
            }
        }
        vss_r[0][r] = sv0; vss_r[1][r] = sv1; vss_r[2][r] = sv2; vss_r[3][r] = sv3; vsb_row[r] = vsb;
    }
    w_transpose4_i32(vsb_row, vsb_t); v128_t vdw = w_f16x4_ptrs(0, hp[0] + 16u, hp[1] + 16u, hp[2] + 16u, hp[3] + 16u);
    AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) acc_rg[tk] = W_FA(acc_rg[tk], w_scale_i32(wasm_i32x4_sub(w_hsum4_sb(vss_r[tk][0], vss_r[tk][1], vss_r[tk][2], vss_r[tk][3]), vsb_t[tk]), vdw, vda[tk]));
}
AMPK_WASM_INLINE void w_q4k_4r_rg(const uint8_t *const hp[4], const uint8_t *const qp[4], const ampk_wasm_v16 act[16][4], const int32_t bsum[8][4], const v128_t vda[4], size_t mt, v128_t acc_rg[4]) {
    const v128_t m0f = W_U8(0x0Fu), z = W_I32(0); v128_t vss_r[4][4], vsm_row[4], vsm_t[4];
    AMPK_WASM_NOUNROLL for (unsigned r = 0u; r < 4u; r++) {
        uint64_t sc64, mn64; w_q4k_unpack_u64(hp[r] + 4u, &sc64, &mn64); v128_t sr0 = z, sr1 = z, sr2 = z, sr3 = z, vmr = z;
        AMPK_WASM_NOUNROLL for (unsigned p = 0u; p < 4u; p++) {
            v128_t w0 = W_LD(qp[r] + p * 32u), w1 = W_LD(qp[r] + p * 32u + 16u);
            v128_t lo0 = W_AN(w0, m0f), lo1 = W_AN(w1, m0f), hi0 = wasm_u8x16_shr(w0, 4), hi1 = wasm_u8x16_shr(w1, 4);
            unsigned j0 = p * 4u, sh = p * 16u;
            int32_t s_lo = (int32_t)((sc64 >> sh) & 0xFFu), s_hi = (int32_t)((sc64 >> (sh + 8u)) & 0xFFu), m_lo = (int32_t)((mn64 >> sh) & 0xFFu), m_hi = (int32_t)((mn64 >> (sh + 8u)) & 0xFFu);
            AMPK_WASM_NOUNROLL for (unsigned sub = 0u; sub < 2u; sub++) {
                ampk_wasm_v16 u0 = w_v16_u7(sub ? hi0 : lo0), u1 = w_v16_u7(sub ? hi1 : lo1);
                const ampk_wasm_v16 *a0 = act[j0 + sub * 2u], *a1 = act[j0 + sub * 2u + 1u]; v128_t vsc = W_I32(sub ? s_hi : s_lo);
                sr0 = W_IA(sr0, W_IM(w_dot32(a0[0], a1[0], u0, u1), vsc)); sr1 = W_IA(sr1, W_IM(w_dot32(a0[1], a1[1], u0, u1), vsc));
                sr2 = W_IA(sr2, W_IM(w_dot32(a0[2], a1[2], u0, u1), vsc)); sr3 = W_IA(sr3, W_IM(w_dot32(a0[3], a1[3], u0, u1), vsc));
                vmr = W_IA(vmr, W_IM(W_LD(bsum[2u * p + sub]), W_I32(sub ? m_hi : m_lo)));
            }
        }
        vss_r[0][r] = sr0; vss_r[1][r] = sr1; vss_r[2][r] = sr2; vss_r[3][r] = sr3; vsm_row[r] = vmr;
    }
    w_transpose4_i32(vsm_row, vsm_t); v128_t vdw = w_f16x4_ptrs(0, hp[0], hp[1], hp[2], hp[3]), vdm = w_f16x4_ptrs(0, hp[0] + 2u, hp[1] + 2u, hp[2] + 2u, hp[3] + 2u);
    AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) acc_rg[tk] = W_FA(acc_rg[tk], wasm_f32x4_sub(w_scale_i32(w_hsum4_sb(vss_r[tk][0], vss_r[tk][1], vss_r[tk][2], vss_r[tk][3]), vdw, vda[tk]), w_scale_i32(vsm_t[tk], vdm, vda[tk])));
}
AMPK_WASM_INLINE void w_qk_4r_core(int is_q6, const uint8_t *hdr, size_t hs, size_t hrs, const uint8_t *qs, size_t qst, size_t qrs, size_t n_rg, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (n_rg == 0u || m == 0u) return;
    if (nb == 0u) { ampk_zero_f32(out, n_rg * m * 4u); return; }
    if (m == 1u) {
        for (size_t rg = 0u; rg < n_rg; rg++) {
            const uint8_t *hr = hdr + rg * 4u * hrs, *qr = qs + rg * 4u * qrs;
            W_ST(out + rg * 4u, is_q6 ? w_q6k_4r_tok1(hr, hs, hrs, qr, qst, qrs, a_ptrs[0], nb) : w_q4k_4r_tok1(hr, hs, hrs, qr, qst, qrs, a_ptrs[0], nb));
        }
        return;
    }
    for (size_t rg0 = 0u; rg0 < n_rg; rg0 += 8u) {
        size_t ng = (n_rg - rg0 < 8u) ? (n_rg - rg0) : 8u;
        for (size_t t0 = 0u; t0 < m; t0 += 4u) {
            size_t mt = (m - t0 < 4u) ? (m - t0) : 4u; v128_t acc[8][2][4];
            AMPK_WASM_NOUNROLL for (size_t rg = 0u; rg < ng; rg++) AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) acc[rg][0][tk] = acc[rg][1][tk] = W_F32(0.0f);
            for (size_t s = 0u; s < nb; s++) {
                v128_t vda[4]; ampk_wasm_v16 act[16][4]; union { int32_t b32[16][4]; int32_t bsum[8][4]; } bias;
                w_load_a256_4t(a_ptrs, t0, mt, s, vda, act, is_q6 ? bias.b32 : NULL, is_q6 ? NULL : bias.bsum);
                for (size_t rg = 0u; rg < ng; rg++) {
                    size_t rb = (rg0 + rg) * 4u; const uint8_t *hb = hdr + rb * hrs + s * hs, *qb = qs + rb * qrs + s * qst;
                    const uint8_t *hp[4] = { hb, hb + hrs, hb + 2u * hrs, hb + 3u * hrs }, *qp[4] = { qb, qb + qrs, qb + 2u * qrs, qb + 3u * qrs };
                    if (is_q6) w_q6k_4r_rg(hp, qp, act, bias.b32, vda, mt, acc[rg][s & 1u]); else w_q4k_4r_rg(hp, qp, act, bias.bsum, vda, mt, acc[rg][s & 1u]);
                }
            }
            AMPK_WASM_NOUNROLL for (size_t rg = 0u; rg < ng; rg++) {
                float *dst = out + (rg0 + rg) * m * 4u + t0 * 4u;
                AMPK_WASM_NOUNROLL for (size_t tk = 0u; tk < mt; tk++) W_ST(dst + tk * 4u, W_FA(acc[rg][0][tk], acc[rg][1][tk]));
            }
        }
    }
}
void AMPK_WTIER_FN(ampk_dot_q6_k_4r_a8_256_)(const uint8_t *h, size_t hs, size_t hrs, const uint8_t *q, size_t qs, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *o) { w_qk_4r_core(1, h, hs, hrs, q, qs, qrs, n_rg, a, m, nb, o); }
void AMPK_WTIER_FN(ampk_dot_q4_k_4r_a8_256_)(const uint8_t *h, size_t hs, size_t hrs, const uint8_t *q, size_t qs, size_t qrs, size_t n_rg, const uint8_t *const *a, size_t m, size_t nb, float *o) { w_qk_4r_core(0, h, hs, hrs, q, qs, qrs, n_rg, a, m, nb, o); }

AMPK_WASM_MINSIZE static void w_qk_mt_core(int is_q6, const uint8_t *hdr, size_t hs, const uint8_t *qs, size_t qst, const uint8_t *const *a_ptrs, size_t m, size_t nb, float *out) {
    if (nb == 0u) { ampk_zero_f32(out, m); return; }
    const v128_t m0f = W_U8(0x0Fu), z = W_I32(0);
    for (size_t tk = 0u; tk < m; tk++) {
        float acc[2] = {0.0f, 0.0f};
        for (size_t s = 0u; s < nb; s++) {
            const uint8_t *hb = hdr + s * hs, *qb = qs + s * qst, *ab = a_ptrs[tk] + s * AMPK_A8_256_BYTES;
            v128_t vss = z; float da = ampk_bits_f32(ampk_load_u32(ab));
            if (is_q6) {
                int32_t sb = 0;
                AMPK_WASM_NOUNROLL for (unsigned half = 0u; half < 2u; half++) {
                    const uint8_t *ql = qb + half * 64u, *qh = qb + 128u + half * 32u, *sc = hb + half * 8u;
                    AMPK_WASM_NOUNROLL for (unsigned is = 0u; is < 2u; is++) {
                        unsigned o = is * 16u; const uint8_t *aq = ab + 20u + half * 128u + o; v128_t q1, q2, q3, q4;
                        w_q6k_unpack4(W_LD(ql + o), W_LD(ql + o + 32u), W_LD(qh + o), &q1, &q2, &q3, &q4);
                        AMPK_WASM_NOUNROLL for (unsigned sub = 0u; sub < 4u; sub++) {
                            v128_t qv = q1, av = W_LD(aq + sub * 32u); q1 = q2; q2 = q3; q3 = q4; int32_t sk = (int8_t)sc[is + sub * 2u];
                            vss = W_IA(vss, W_IM(w_dot16(z, w_v16_s8(av), w_v16_u7(qv)), W_I32(sk))); sb += 32 * sk * w_bsum16(av);
                        }
                    }
                }
                acc[s & 1u] += (float)(w_hsum_i32(vss) - sb) * (ampk_f16_to_f32(ampk_load_u16(hb + 16u)) * da);
            } else {
                uint64_t sc64, mn64; int32_t sm = 0; w_q4k_unpack_u64(hb + 4u, &sc64, &mn64);
                AMPK_WASM_NOUNROLL for (unsigned p = 0u; p < 4u; p++) {
                    v128_t q0 = W_LD(qb + p * 32u), q1 = W_LD(qb + p * 32u + 16u);
                    AMPK_WASM_NOUNROLL for (unsigned sub = 0u; sub < 2u; sub++) {
                        unsigned sh = p * 16u + sub * 8u; const uint8_t *ap = ab + 20u + p * 64u + sub * 32u;
                        v128_t u0 = sub ? wasm_u8x16_shr(q0, 4) : W_AN(q0, m0f), u1 = sub ? wasm_u8x16_shr(q1, 4) : W_AN(q1, m0f);
                        vss = W_IA(vss, W_IM(w_dot32(w_v16_s8(W_LD(ap)), w_v16_s8(W_LD(ap + 16u)), w_v16_u7(u0), w_v16_u7(u1)), W_I32((int32_t)((sc64 >> sh) & 0xFFu))));
                        sm += (int32_t)((mn64 >> sh) & 0xFFu) * (int32_t)(int16_t)ampk_load_u16(ab + 4u + (2u * p + sub) * 2u);
                    }
                }
                acc[s & 1u] += (float)w_hsum_i32(vss) * (ampk_f16_to_f32(ampk_load_u16(hb)) * da) - (float)sm * (ampk_f16_to_f32(ampk_load_u16(hb + 2u)) * da);
            }
        }
        out[tk] = acc[0] + acc[1];
    }
}
AMPK_WASM_MINSIZE static float w_qk_1tok(int is_q6, const uint8_t *h, size_t hs, const uint8_t *q, size_t qs, const uint8_t *a, size_t nb) { float r = 0.0f; w_qk_mt_core(is_q6, h, hs, q, qs, &a, 1u, nb, &r); return r; }

#define AMPK_WASM_DEF_QK(NAME, IS_Q6, HO, QO, BB, HB, QB) \
    AMPK_WASM_MINSIZE size_t AMPK_WTIER_FN(ampk_dot_##NAME##_mt_a8_256_)(const uint8_t *h, size_t hs, const uint8_t *q, size_t qs, const uint8_t *const *a, size_t m, size_t nb, float *o) { w_qk_mt_core(IS_Q6, h, hs, q, qs, a, m, nb, o); return 0; } \
    AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_##NAME##_a8_256_)(const uint8_t *w, const uint8_t *a, size_t nb) { return nb ? w_qk_1tok(IS_Q6, w + (HO), BB, w + (QO), BB, a, nb) : 0.0f; } \
    AMPK_WASM_MINSIZE float AMPK_WTIER_FN(ampk_dot_##NAME##_l3_a8_256_)(const uint8_t *wq, const uint8_t *wh, const uint8_t *a, size_t nb) { return w_qk_1tok(IS_Q6, wh, HB, wq, QB, a, nb); }
AMPK_WASM_DEF_QK(q6_k, 1, 192u, 0u, AMPK_Q6_K_BYTES, AMPK_Q6_K_HDR_BYTES, AMPK_Q6_K_Q_BYTES)
AMPK_WASM_DEF_QK(q4_k, 0, 0u, 16u, AMPK_Q4_K_BYTES, AMPK_Q4_K_HDR_BYTES, AMPK_Q4_K_Q_BYTES)
#undef AMPK_WASM_DEF_QK
#undef W_LD
#undef W_ST
#undef W_I32
#undef W_F32
#undef W_U8
#undef W_IA
#undef W_IM
#undef W_FA
#undef W_AN
#endif /* AMPK_WASM_IMPL_H */
