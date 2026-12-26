/* AMPK elementary math and SIMD row operations. Sampling math lives in ml_mobile_sample_native.aln.
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.1, 5.2, 7.7). Zero libm, zero inline asm, 0-ULP across tiers. */
#ifndef AMPK_MATH_H
#define AMPK_MATH_H

#include <stdint.h>
#include "ampk_numerics.h"
#include "ampk_speech_abi.h"

#define AMPK_EXP_INV_LN2 1.4426950216293335f   /* 0x3FB8AA3B */
#define AMPK_EXP_LN2_HI  0.693145751953125f    /* 0x3F317200 */
#define AMPK_EXP_LN2_LO  1.428606765330187e-6f /* 0x35BFBE8E */
#include "ampk_internal.h"
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_FINLINE static inline __attribute__((always_inline))
#else
#define AMPK_FINLINE static inline
#endif
#ifndef AMPK_COLD_OP
#if defined(__clang__)
#define AMPK_COLD_OP __attribute__((noinline, minsize))
#define AMPK_NO_UNROLL _Pragma("clang loop unroll(disable)")
#define AMPK_NO_UNROLL_VEC _Pragma("clang loop unroll(disable) vectorize(disable)")
#else
#if defined(__GNUC__)
#define AMPK_COLD_OP __attribute__((noinline, optimize("Os", "fp-contract=off")))
#else
#define AMPK_COLD_OP
#endif
#define AMPK_NO_UNROLL
#define AMPK_NO_UNROLL_VEC
#endif
#endif

/* Unified 4-wide SIMD primitive generator across AArch64 NEON, Wasm32 SIMD128, and x86-64 vectors. */
#define AMPK_DEF_V4_OPS(LD, ST, SF, SU, ADD, SUB, MUL, DIV, NEG, F2U, U2F, AND, OR, XOR, BIC, EQ, UGE, ANY, BSL, FLT, FGE, MAX) \
    AMPK_FINLINE ampk_v4f ampk_v4f_ld(const float *p) { LD; } AMPK_FINLINE void ampk_v4f_st(float *p, ampk_v4f v) { ST; } \
    AMPK_FINLINE ampk_v4f ampk_v4f_splat(float x) { return (SF); } AMPK_FINLINE ampk_v4u ampk_v4u_splat(uint32_t x) { return (SU); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_add(ampk_v4f a, ampk_v4f b) { return (ADD); } AMPK_FINLINE ampk_v4f ampk_v4f_sub(ampk_v4f a, ampk_v4f b) { return (SUB); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_mul(ampk_v4f a, ampk_v4f b) { return (MUL); } AMPK_FINLINE ampk_v4f ampk_v4f_div(ampk_v4f a, ampk_v4f b) { return (DIV); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_neg(ampk_v4f a) { return (NEG); } AMPK_FINLINE int ampk_v4u_any(ampk_v4u m) { return (ANY); } \
    AMPK_FINLINE ampk_v4u ampk_v4f_bits(ampk_v4f v) { F2U; } AMPK_FINLINE ampk_v4f ampk_v4u_f32(ampk_v4u u) { U2F; } \
    AMPK_FINLINE ampk_v4u ampk_v4u_and(ampk_v4u a, ampk_v4u b) { return (AND); } AMPK_FINLINE ampk_v4u ampk_v4u_or(ampk_v4u a, ampk_v4u b) { return (OR); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_xor(ampk_v4u a, ampk_v4u b) { return (XOR); } AMPK_FINLINE ampk_v4u ampk_v4u_andnot(ampk_v4u a, ampk_v4u b) { return (BIC); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_eq(ampk_v4u a, ampk_v4u b) { return (EQ); } AMPK_FINLINE ampk_v4u ampk_v4u_ge(ampk_v4u a, ampk_v4u b) { return (UGE); } \
    AMPK_FINLINE ampk_v4u ampk_v4f_lt(ampk_v4f a, ampk_v4f b) { return (FLT); } AMPK_FINLINE ampk_v4u ampk_v4f_ge(ampk_v4f a, ampk_v4f b) { return (FGE); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_bsl(ampk_v4u m, ampk_v4f a, ampk_v4f b) { return (BSL); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_max_raw(ampk_v4f a, ampk_v4f b) { return (MAX); }

#if defined(__aarch64__)
#include <arm_neon.h>
#include "ampk_neon_f16.h"
#define AMPK_HAVE_V4 1
#define AMPK_F16_SC(h) ampk_neon_f16_to_f32(h)
typedef float32x4_t ampk_v4f; typedef uint32x4_t ampk_v4u;
AMPK_DEF_V4_OPS(return vld1q_f32(p), vst1q_f32(p, v), vdupq_n_f32(x), vdupq_n_u32(x),
                vaddq_f32(a, b), vsubq_f32(a, b), vmulq_f32(a, b), vdivq_f32(a, b), vnegq_f32(a),
                return vreinterpretq_u32_f32(v), return vreinterpretq_f32_u32(u), vandq_u32(a, b), vorrq_u32(a, b),
                veorq_u32(a, b), vbicq_u32(a, b), vceqq_u32(a, b), vcgeq_u32(a, b), vmaxvq_u32(m) != 0u,
                vbslq_f32(m, a, b), vcltq_f32(a, b), vcgeq_f32(a, b), vmaxq_f32(a, b))
AMPK_FINLINE ampk_v4f ampk_v4f_padd(ampk_v4f a, ampk_v4f b) { return vpaddq_f32(a, b); }
AMPK_FINLINE void ampk_v4f_ld2(const float *p, ampk_v4f *a, ampk_v4f *b) { float32x4x2_t xy = vld2q_f32(p); *a = xy.val[0]; *b = xy.val[1]; }
AMPK_FINLINE void ampk_v4f_st2(float *p, ampk_v4f a, ampk_v4f b) { float32x4x2_t xy = {{a, b}}; vst2q_f32(p, xy); }
static inline ampk_v4f ampk_v4f_exp_kf_sc(ampk_v4f x, ampk_v4f *kf_out) {
    float32x4_t kf = vrndnq_f32(vmulq_n_f32(x, AMPK_EXP_INV_LN2)); *kf_out = kf;
    return vreinterpretq_f32_s32(vshlq_n_s32(vaddq_s32(vcvtq_s32_f32(kf), vdupq_n_s32(127)), 23));
}
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) {
    float16x8_t h = vreinterpretq_f16_u8(vld1q_u8(p)); *w0 = vcvt_f32_f16(vget_low_f16(h)); *w1 = vcvt_high_f32_f16(h);
}
#elif defined(__wasm_simd128__)
#include <wasm_simd128.h>
#include "ampk_wasm_f16.h"
#define AMPK_HAVE_V4 1
#define AMPK_F16_SC(h) ampk_f16_to_f32(h)
typedef v128_t ampk_v4f; typedef v128_t ampk_v4u;
AMPK_DEF_V4_OPS(return wasm_v128_load(p), wasm_v128_store(p, v), wasm_f32x4_splat(x), wasm_i32x4_splat((int32_t)x),
                wasm_f32x4_add(a, b), wasm_f32x4_sub(a, b), wasm_f32x4_mul(a, b), wasm_f32x4_div(a, b),
                wasm_f32x4_neg(a), return v, return u, wasm_v128_and(a, b), wasm_v128_or(a, b), wasm_v128_xor(a, b),
                wasm_v128_andnot(a, b), wasm_i32x4_eq(a, b), wasm_u32x4_ge(a, b), wasm_v128_any_true(m),
                wasm_v128_bitselect(a, b, m), wasm_f32x4_lt(a, b), wasm_f32x4_ge(a, b), wasm_f32x4_max(a, b))
AMPK_FINLINE ampk_v4f ampk_v4f_padd(ampk_v4f a, ampk_v4f b) { return wasm_f32x4_add(wasm_i32x4_shuffle(a, b, 0, 2, 4, 6), wasm_i32x4_shuffle(a, b, 1, 3, 5, 7)); }
AMPK_FINLINE void ampk_v4f_ld2(const float *p, ampk_v4f *a, ampk_v4f *b) {
    v128_t p0 = wasm_v128_load(p), p1 = wasm_v128_load(p + 4u);
    *a = wasm_i32x4_shuffle(p0, p1, 0, 2, 4, 6); *b = wasm_i32x4_shuffle(p0, p1, 1, 3, 5, 7);
}
AMPK_FINLINE void ampk_v4f_st2(float *p, ampk_v4f a, ampk_v4f b) {
    wasm_v128_store(p, wasm_i32x4_shuffle(a, b, 0, 4, 1, 5)); wasm_v128_store(p + 4u, wasm_i32x4_shuffle(a, b, 2, 6, 3, 7));
}
static inline ampk_v4f ampk_v4f_exp_kf_sc(ampk_v4f x, ampk_v4f *kf_out) {
    v128_t kf = wasm_f32x4_nearest(wasm_f32x4_mul(x, wasm_f32x4_splat(AMPK_EXP_INV_LN2))); *kf_out = kf;
    return wasm_i32x4_shl(wasm_i32x4_add(wasm_i32x4_trunc_sat_f32x4(kf), wasm_i32x4_splat(127)), 23);
}
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) { ampk_wasm_f16x8_to_f32x4x2(p, w0, w1); }
#elif defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#define AMPK_X64_SIMD 1
#define AMPK_HAVE_V4 1
#define AMPK_F16_SC(h) ampk_f16_to_f32(h)
typedef float ampk_v4f __attribute__((vector_size(16)));
typedef int32_t ampk_vi32x4 __attribute__((vector_size(16)));
typedef uint32_t ampk_v4u __attribute__((vector_size(16)));
AMPK_DEF_V4_OPS(ampk_v4f v; AMPK_MEMCPY(&v, p, 16); return v, AMPK_MEMCPY(p, &v, 16),
                ((ampk_v4f){x, x, x, x}), ((ampk_v4u){x, x, x, x}), a + b, a - b, a * b, a / b, -a,
                ampk_v4u u; AMPK_MEMCPY(&u, &v, 16); return u, ampk_v4f v; AMPK_MEMCPY(&v, &u, 16); return v,
                a & b, a | b, a ^ b, a & ~b, (ampk_v4u)(a == b), (ampk_v4u)(a >= b), (m[0] | m[1] | m[2] | m[3]) != 0u,
                ampk_v4u_f32((ampk_v4f_bits(a) & m) | (ampk_v4f_bits(b) & ~m)), (ampk_v4u)(a < b), (ampk_v4u)(a >= b),
                ampk_v4f_bsl((ampk_v4u)(a < b), b, a))
static inline ampk_v4f ampk_v4f_exp_kf_sc(ampk_v4f x, ampk_v4f *kf_out) {
    ampk_v4f magic = ampk_v4f_splat(12582912.0f), kf = (x * ampk_v4f_splat(AMPK_EXP_INV_LN2) + magic) - magic; *kf_out = kf;
    return ampk_v4u_f32((ampk_v4u)((__builtin_convertvector(kf, ampk_vi32x4) + (ampk_vi32x4){127, 127, 127, 127}) << 23));
}
__attribute__((noinline, unused)) static ampk_v4f ampk_x64_f16x4_slow(const uint8_t *p) {
    float a[4]; for (int i = 0; i < 4; i++) a[i] = ampk_f16_to_f32(ampk_load_u16(p + 2u * (unsigned)i)); return ampk_v4f_ld(a);
}
static inline ampk_v4f ampk_x64_f16x4_to_f32x4(const uint8_t *p) {
#if defined(__F16C__) && defined(__clang__) && defined(__FLT16_MANT_DIG__)
    typedef _Float16 ampk_vf16x4 __attribute__((vector_size(8))); ampk_vf16x4 hv; AMPK_MEMCPY(&hv, p, 8); return __builtin_convertvector(hv, ampk_v4f);
#elif defined(__F16C__) && !defined(__clang__)
    typedef short ampk_vh16x8 __attribute__((vector_size(16))); uint16_t h[8] = {0}; AMPK_MEMCPY(h, p, 8); ampk_vh16x8 hv; AMPK_MEMCPY(&hv, h, 16); return __builtin_ia32_vcvtph2ps(hv);
#else
    uint16_t h[4]; AMPK_MEMCPY(h, p, 8);
    ampk_v4u h4 = {h[0], h[1], h[2], h[3]}, ax = h4 & ampk_v4u_splat(0x7FFFu), is_z = (ampk_v4u)(ax == ampk_v4u_splat(0u));
    if (__builtin_expect(ampk_v4u_any((ampk_v4u)((ax - ampk_v4u_splat(0x0400u)) >= ampk_v4u_splat(0x7800u)) & ~is_z), 0)) return ampk_x64_f16x4_slow(p);
    return ampk_v4u_f32(((h4 & ampk_v4u_splat(0x8000u)) << 16) | (((ax + ampk_v4u_splat(0x1C000u)) << 13) & ~is_z));
#endif
}
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) { *w0 = ampk_x64_f16x4_to_f32x4(p); *w1 = ampk_x64_f16x4_to_f32x4(p + 8u); }
#else
#define AMPK_F16_SC(h) ampk_f16_to_f32(h)
#endif
#undef AMPK_DEF_V4_OPS

#if defined(AMPK_HAVE_V4)
/* 4-wide bitwise match to ampk_fmax(a, b) for finite operands, non-finite mask, pairwise reduce & rescale store. */
static inline ampk_v4f ampk_v4f_fmax_finite(ampk_v4f a, ampk_v4f b, ampk_v4u sgn) {
    return ampk_v4u_f32(ampk_v4u_andnot(ampk_v4f_bits(ampk_v4f_max_raw(a, b)), ampk_v4u_eq(ampk_v4u_or(ampk_v4f_bits(a), ampk_v4f_bits(b)), sgn)));
}
AMPK_FINLINE ampk_v4u ampk_v4f_nonfinite(ampk_v4f v) { ampk_v4u em = ampk_v4u_splat(0x7F800000u); return ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(v), em), em); }
#if defined(__aarch64__) || defined(__wasm_simd128__)
AMPK_FINLINE ampk_v4f ampk_v4f_reduce4x4(ampk_v4f c0, ampk_v4f c1, ampk_v4f c2, ampk_v4f c3) { return ampk_v4f_padd(ampk_v4f_padd(c0, c1), ampk_v4f_padd(c2, c3)); }
#endif
static inline void ampk_v4f_store8_rescale(float *dst, ampk_v4f c0, ampk_v4f c1, float a, float b, int is_first) {
    if (!is_first) { ampk_v4f va = ampk_v4f_splat(a), vb = ampk_v4f_splat(b);
        c0 = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(dst), va), ampk_v4f_mul(c0, vb));
        c1 = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(dst + 4u), va), ampk_v4f_mul(c1, vb)); }
    ampk_v4f_st(dst, c0); ampk_v4f_st(dst + 4u, c1);
}
#define AMPK_V4_ROW_LOOP(n, V4_INIT, V4_BODY, SC_BODY) do { uint32_t j = 0u; V4_INIT; \
    for (; j + 4u <= (n); j += 4u) { V4_BODY; } for (; j < (n); j++) { SC_BODY; } } while (0)
#define AMPK_REDUCE8_LOOP(n, V4_INIT, V4_BODY, SC_BODY) do { float p[8] = {0}; size_t e = 0u; \
    ampk_v4f p03 = ampk_v4f_splat(0.0f), p47 = p03; V4_INIT; \
    for (; e + 8u <= (n); e += 8u) { V4_BODY; } ampk_v4f_st(p, p03); ampk_v4f_st(p + 4, p47); \
    for (; e < (n); e++) { SC_BODY; } return ampk_reduce8_f32(p); } while (0)
#else
#define AMPK_V4_ROW_LOOP(n, V4_INIT, V4_BODY, SC_BODY) do { for (uint32_t j = 0u; j < (n); j++) { SC_BODY; } } while (0)
#define AMPK_REDUCE8_LOOP(n, V4_INIT, V4_BODY, SC_BODY) do { float p[8] = {0}; for (size_t e = 0u; e < (n); e++) { SC_BODY; } return ampk_reduce8_f32(p); } while (0)
#endif

static inline uint64_t ampk_f64_bits(double d) { uint64_t u; AMPK_MEMCPY(&u, &d, 8); return u; }
static inline int ampk_f64_is_finite(double d) { return (ampk_f64_bits(d) & 0x7FF0000000000000ull) != 0x7FF0000000000000ull; }
/* Parameterized scalar tails for the text and speech SIMD kernels. */
#define AMPK_SIGMOID_WITH(x, EXP_FN) do { uint32_t _ux = ampk_f32_bits(x); \
    if ((_ux & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u); \
    float _e = EXP_FN(ampk_bits_f32(_ux | 0x80000000u)); return ((x) >= 0.0f ? 1.0f : _e) / (1.0f + _e); } while (0)
#define AMPK_TANH_WITH(x, EXP_FN) do { uint32_t _ux = ampk_f32_bits(x), _au = _ux & 0x7FFFFFFFu; \
    if (_au > 0x7F800000u) return ampk_bits_f32(0x7FC00000u); \
    float _ax = ampk_bits_f32(_au); if (_ax >= 9.0109138f) return (_ux & 0x80000000u) ? -1.0f : 1.0f; \
    if (_ax == 0.0f) return (x); \
    float _e2 = EXP_FN(-2.0f * _ax), _r = (1.0f - _e2) / (1.0f + _e2); return (_ux & 0x80000000u) ? -_r : _r; } while (0)
#define AMPK_ERF_POLY_SC(t) ((((1.061405429f * (t) - 1.453152027f) * (t) + 1.421413741f) * (t) - 0.284496736f) * (t) + 0.254829592f)
static inline float ampk_reduce8_f32(const float p[8]) {
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}
static inline float ampk_relu_f32(float x) { return ampk_relu(x); }

/* External freestanding Typed Alien-S FP/SIMD math leaves (lib/ml_mobile_math_native.aln -> math_e10_native.o). */
AMPK_INTERNAL float ampk_math_e10_sqrt_f32(float f);
AMPK_INTERNAL float ampk_math_e10_exp_f32(float x);
AMPK_INTERNAL float ampk_math_e10_expdiff_f32(float a, float b);
AMPK_INTERNAL float ampk_math_e10_log_f32(float x);
AMPK_INTERNAL float ampk_math_e10_log10_f32(float x);
AMPK_INTERNAL float ampk_math_e10_silu_f32(float x);
AMPK_INTERNAL float ampk_math_e10_gelu_f32(float x, int64_t variant);
AMPK_INTERNAL int64_t ampk_math_e10_silu_swiglu_row_f32(AMPK_RO, AMPK_RO, AMPK_RW, int64_t has_up);

/* Thin target-uniform static inline wrappers forwarding to Typed Alien-S math leaves. */
static inline float ampk_sqrt_f32(float f) { return ampk_math_e10_sqrt_f32(f); }
#if defined(AMPK_X64_SIMD)
/* Share the SIMD polynomial on the normal interval; preserve the leaf's exceptional cases. */
static inline ampk_v4f ampk_exp_f32x4_fast(ampk_v4f x);
static inline float ampk_exp_f32(float x) {
    if ((ampk_f32_bits(x) & 0x7fffffffu) < 0x42ae0000u) return ampk_exp_f32x4_fast(ampk_v4f_splat(x))[0];
    return ampk_math_e10_exp_f32(x);
}
#else
static inline float ampk_exp_f32(float x) { return ampk_math_e10_exp_f32(x); }
#endif
#if defined(AMPK_X64_SIMD) || defined(__wasm_simd128__)
static inline float ampk_silu_f32(float x) {
    float e = ampk_exp_f32(ampk_bits_f32(ampk_f32_bits(x) | 0x80000000u));
    return x * ((x < 0.0f ? e : 1.0f) / (1.0f + e));
}
#else
static inline float ampk_silu_f32(float x) { return ampk_math_e10_silu_f32(x); }
#endif
static inline float ampk_expdiff_f32(float a, float b) { return ampk_math_e10_expdiff_f32(a, b); }
static inline float ampk_log_f32(float x) { return ampk_math_e10_log_f32(x); }
static inline float ampk_log10_f32(float x) { return ampk_math_e10_log10_f32(x); }
static inline float ampk_gelu_f32(float x, uint32_t variant) { return ampk_math_e10_gelu_f32(x, variant); }
/* Keep lane conversion, division and interleave intrinsics until v128 supports them. */
static inline float ampk_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) {
    AMPK_REDUCE8_LOOP(n, (void)0, { ampk_v4f w0; ampk_v4f w1; ampk_v4f_f16x8_arith(w_f16 + 2u * e, &w0, &w1);
        p03 = ampk_v4f_add(p03, ampk_v4f_mul(w0, ampk_v4f_ld(x + e))); p47 = ampk_v4f_add(p47, ampk_v4f_mul(w1, ampk_v4f_ld(x + e + 4u)));
    }, p[e & 7u] += AMPK_F16_SC(ampk_load_u16(w_f16 + 2u * e)) * x[e]);
}
AMPK_FINLINE float ampk_sum_mode_f32(const float *x, float mean, size_t n, int mode) {
    AMPK_REDUCE8_LOOP(n, ampk_v4f vm = ampk_v4f_splat(mean), { ampk_v4f v0 = ampk_v4f_ld(x + e); ampk_v4f v1 = ampk_v4f_ld(x + e + 4u);
        if (mode == 2) { v0 = ampk_v4f_sub(v0, vm); v1 = ampk_v4f_sub(v1, vm); }
        if (mode != 0) { v0 = ampk_v4f_mul(v0, v0); v1 = ampk_v4f_mul(v1, v1); }
        p03 = ampk_v4f_add(p03, v0); p47 = ampk_v4f_add(p47, v1);
    }, { float v = (mode == 2) ? (x[e] - mean) : x[e]; p[e & 7u] += (mode != 0) ? (v * v) : v; });
}
static inline float ampk_sum_f32(const float *x, size_t n) { return ampk_sum_mode_f32(x, 0.0f, n, 0); }
static inline float ampk_sum_sq_f32(const float *x, size_t n) { return ampk_sum_mode_f32(x, 0.0f, n, 1); }
static inline float ampk_sum_sq_diff_f32(const float *x, float mean, size_t n) { return ampk_sum_mode_f32(x, mean, n, 2); }

/* Vectorized 0-ULP row primitives: rescale, add/mul, norm_scale, div_scalar, RoPE, F16 narrow. */
static inline void ampk_attn_rescale_f32(float *o, const float *ot, float a, float b, uint32_t hd) {
    AMPK_V4_ROW_LOOP(hd, ampk_v4f va = ampk_v4f_splat(a); ampk_v4f vb = ampk_v4f_splat(b),
        ampk_v4f_st(o + j, ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(o + j), va), ampk_v4f_mul(ampk_v4f_ld(ot + j), vb))), o[j] = o[j] * a + ot[j] * b);
}
AMPK_FINLINE void ampk_binop_row_f32(const float *a, const float *b, float *d, uint32_t n, int is_mul) {
    AMPK_V4_ROW_LOOP(n, (void)0, { ampk_v4f va = ampk_v4f_ld(a + j); ampk_v4f vb = ampk_v4f_ld(b + j);
        ampk_v4f_st(d + j, is_mul ? ampk_v4f_mul(va, vb) : ampk_v4f_add(va, vb)); }, d[j] = is_mul ? (a[j] * b[j]) : (a[j] + b[j]));
}
static inline void ampk_add_row_f32(const float *a, const float *b, float *d, uint32_t n) { ampk_binop_row_f32(a, b, d, n, 0); }
static inline void ampk_mul_row_f32(const float *a, const float *b, float *d, uint32_t n) { ampk_binop_row_f32(a, b, d, n, 1); }
static inline void ampk_norm_scale_row_f32(const float *x, const float *w, const float *b, float *dst, uint32_t n, float mean, float denom, int sub_mean) {
    AMPK_V4_ROW_LOOP(n, ampk_v4f vm = ampk_v4f_splat(mean); ampk_v4f vd = ampk_v4f_splat(denom), {
        ampk_v4f vx = ampk_v4f_ld(x + j); if (sub_mean) vx = ampk_v4f_sub(vx, vm);
        ampk_v4f r = ampk_v4f_mul(ampk_v4f_div(vx, vd), ampk_v4f_ld(w + j)); ampk_v4f_st(dst + j, b ? ampk_v4f_add(r, ampk_v4f_ld(b + j)) : r);
    }, { float v = ((sub_mean ? (x[j] - mean) : x[j]) / denom) * w[j]; dst[j] = b ? (v + b[j]) : v; });
}
static inline void ampk_div_scalar_row_f32(const float *src, float denom, float *dst, uint32_t n) {
    AMPK_V4_ROW_LOOP(n, ampk_v4f vd = ampk_v4f_splat(denom), ampk_v4f_st(dst + j, ampk_v4f_div(ampk_v4f_ld(src + j), vd)), dst[j] = src[j] / denom);
}
static inline void ampk_rope_head_f32(const float *src, float *dst, const float *cos_r, const float *sin_r, uint32_t hd, uint32_t mode) {
    uint32_t half = hd / 2u, j = 0u, st = (mode == 1u) ? 2u : 1u, dl = (mode == 1u) ? 1u : half;
#if defined(__aarch64__) || defined(__wasm_simd128__)
    for (; j + 4u <= half; j += 4u) {
        ampk_v4f vx0, vx1, vc = ampk_v4f_ld(cos_r + j), vs = ampk_v4f_ld(sin_r + j);
        if (mode == 1u) ampk_v4f_ld2(src + 2u * j, &vx0, &vx1); else { vx0 = ampk_v4f_ld(src + j); vx1 = ampk_v4f_ld(src + j + half); }
        ampk_v4f r0 = ampk_v4f_sub(ampk_v4f_mul(vx0, vc), ampk_v4f_mul(vx1, vs)), r1 = ampk_v4f_add(ampk_v4f_mul(vx0, vs), ampk_v4f_mul(vx1, vc));
        if (mode == 1u) ampk_v4f_st2(dst + 2u * j, r0, r1); else { ampk_v4f_st(dst + j, r0); ampk_v4f_st(dst + j + half, r1); }
    }
#endif
    for (; j < half; j++) { uint32_t i0 = st * j, i1 = i0 + dl; float x0 = src[i0], x1 = src[i1], c = cos_r[j], s = sin_r[j]; dst[i0] = x0 * c - x1 * s; dst[i1] = x0 * s + x1 * c; }
}
static inline int ampk_store_f16_row(const float *src, uint8_t *dst, uint32_t n) {
#if defined(__aarch64__)
    return ampk_neon_store_f16_row(src, dst, n);
#elif defined(__wasm_simd128__)
    return ampk_wasm_store_f16_row(src, dst, n);
#else
    for (uint32_t j = 0u; j < n; j++) { uint16_t h = ampk_f32_to_f16(src[j]); if ((h & 0x7C00u) == 0x7C00u) return AMPK_ERR_NONFINITE; ampk_store_u16(dst + 2u * j, h); }
    return AMPK_OK;
#endif
}

#if defined(AMPK_HAVE_V4)
/* Fast 4-wide 0-ULP exp, sigmoid, and SiLU for |x| < 87.0f + total wrappers (zero FMA). */
static inline ampk_v4f ampk_exp_f32x4_fast(ampk_v4f x) {
    ampk_v4f kf, sc = ampk_v4f_exp_kf_sc(x, &kf);
    ampk_v4f r = ampk_v4f_sub(ampk_v4f_sub(x, ampk_v4f_mul(kf, ampk_v4f_splat(AMPK_EXP_LN2_HI))), ampk_v4f_mul(kf, ampk_v4f_splat(AMPK_EXP_LN2_LO)));
    ampk_v4f p = ampk_v4f_add(ampk_v4f_mul(ampk_v4f_splat(0.001388888922520f), r), ampk_v4f_splat(0.008333333767951f));
    p = ampk_v4f_add(ampk_v4f_mul(p, r), ampk_v4f_splat(0.041666667908430f)); p = ampk_v4f_add(ampk_v4f_mul(p, r), ampk_v4f_splat(0.166666671633720f));
    p = ampk_v4f_add(ampk_v4f_mul(p, r), ampk_v4f_splat(0.5f)); p = ampk_v4f_add(ampk_v4f_mul(p, r), ampk_v4f_splat(1.0f));
    return ampk_v4f_mul(ampk_v4f_add(ampk_v4f_mul(p, r), ampk_v4f_splat(1.0f)), sc);
}
#define AMPK_SIGMOID_V4_WITH(x, EXP4) do { \
    ampk_v4f _e = EXP4(ampk_v4u_f32(ampk_v4u_or(ampk_v4f_bits(x), ampk_v4u_splat(0x80000000u)))), _o = ampk_v4f_splat(1.0f); \
    return ampk_v4f_div(ampk_v4f_bsl(ampk_v4f_lt((x), ampk_v4f_splat(0.0f)), _e, _o), ampk_v4f_add(_o, _e)); } while (0)
static inline ampk_v4f ampk_sigmoid_f32x4_fast(ampk_v4f x) { AMPK_SIGMOID_V4_WITH(x, ampk_exp_f32x4_fast); }
static inline ampk_v4f ampk_silu_f32x4_fast(ampk_v4f x) { return ampk_v4f_mul(x, ampk_sigmoid_f32x4_fast(x)); }
#define AMPK_DEF_V4_TOTAL(fn, fast_fn, sc_fn) static inline ampk_v4f fn(ampk_v4f x) { \
    if (__builtin_expect(ampk_v4u_any(ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(x), ampk_v4u_splat(0x7FFFFFFFu)), ampk_v4u_splat(0x42AE0000u))), 0)) { \
        float tmp[4]; ampk_v4f_st(tmp, x); for (int i = 0; i < 4; i++) tmp[i] = sc_fn(tmp[i]); return ampk_v4f_ld(tmp); \
    } return fast_fn(x); }
AMPK_DEF_V4_TOTAL(ampk_exp_f32x4, ampk_exp_f32x4_fast, ampk_exp_f32)
AMPK_DEF_V4_TOTAL(ampk_silu_f32x4, ampk_silu_f32x4_fast, ampk_silu_f32)
#undef AMPK_DEF_V4_TOTAL
/* Shared 4-wide SiLU / SwiGLU / GELU-quick row body parameterized by sigmoid & scalar fallback. */
#define AMPK_SILU_ROW_V4(gate, up, dst, n, quick, SIG4, FALLBACK) do { \
    const ampk_v4u _am = ampk_v4u_splat(0x7FFFFFFFu), _lg = ampk_v4u_splat(0x42AE0000u), _lu = ampk_v4u_splat(0x7F800000u); \
    for (; j + 4u <= (n); j += 4u) { \
        ampk_v4f _vg = ampk_v4f_ld((gate) + j), _vu = (up) ? ampk_v4f_ld((up) + j) : ampk_v4f_splat(1.0f), _arg = (quick) ? ampk_v4f_mul(_vg, ampk_v4f_splat(1.702f)) : _vg; \
        ampk_v4u _bad = ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(_arg), _am), _lg); \
        if (up) _bad = ampk_v4u_or(_bad, ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(_vu), _am), _lu)); \
        if (__builtin_expect(ampk_v4u_any(_bad), 0)) { int _rc = FALLBACK((gate) + j, (up) ? ((up) + j) : NULL, (dst) + j, 4u); if (_rc != AMPK_OK) return _rc; continue; } \
        ampk_v4f _ys = ampk_v4f_mul(_vg, SIG4(_arg)); ampk_v4f_st((dst) + j, (up) ? ampk_v4f_mul(_ys, _vu) : _ys); \
    } } while (0)
#endif
#undef AMPK_V4_ROW_LOOP
#undef AMPK_REDUCE8_LOOP

static inline int ampk_silu_swiglu_scalar_n(const float *gate, const float *up, float *dst, uint32_t n) {
    return (int)ampk_math_e10_silu_swiglu_row_f32(gate, (int64_t)n, up ? up : gate, up ? (int64_t)n : 0,
                                                  dst, (int64_t)n, up ? 1 : 0);
}
static inline int ampk_silu_swiglu_row_f32(const float *gate, const float *up, float *dst, uint32_t n) {
    uint32_t j = 0u;
#if defined(AMPK_HAVE_V4)
    AMPK_SILU_ROW_V4(gate, up, dst, n, 0, ampk_sigmoid_f32x4_fast, ampk_silu_swiglu_scalar_n);
#endif
    return (j < n) ? ampk_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, n - j) : AMPK_OK;
}
#undef AMPK_F16_SC
#undef AMPK_FINLINE
#endif /* AMPK_MATH_H */
