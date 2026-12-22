/* AMPK elementary math, bit-exact integer IEEE-754 binary32 sqrt, binary64 sampler exp and
 * Philox-4x32-10 PRNG (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.1, 5.2 and 7.7).
 * Every routine is a fixed sequence of integer, binary32 or binary64 operations with NO libm call
 * and NO inline assembly, so every CPU tier, optimization level and target produces identical bits. */
#ifndef AMPK_MATH_H
#define AMPK_MATH_H

#include <stdint.h>
#include "ampk_numerics.h"
#include "ampk_speech_abi.h"

#define AMPK_EXP_INV_LN2 1.4426950216293335f   /* 0x3FB8AA3B */
#define AMPK_EXP_LN2_HI  0.693145751953125f    /* 0x3F317200 (16 exact bits) */
#define AMPK_EXP_LN2_LO  1.428606765330187e-6f /* 0x35BFBE8E */

#if defined(__GNUC__) || defined(__clang__)
#define AMPK_FINLINE static inline __attribute__((always_inline))
#else
#define AMPK_FINLINE static inline
#endif

/* Unified 4-wide SIMD primitive generator: binds exact typed always_inline wrappers across
 * AArch64 NEON, Wasm32 SIMD128, and x86-64 GCC/Clang vector extensions with zero call overhead. */
#define AMPK_DEF_V4_OPS(LD, ST, SF, SU, ADD, SUB, MUL, DIV, NEG, F2U, U2F, \
                        AND, OR, XOR, BIC, EQ, UGE, ANY, BSL, FLT, FGE) \
    AMPK_FINLINE ampk_v4f ampk_v4f_ld(const float *p) { return (LD); } \
    AMPK_FINLINE void ampk_v4f_st(float *p, ampk_v4f v) { (ST); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_splat(float x) { return (SF); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_splat(uint32_t x) { return (SU); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_add(ampk_v4f a, ampk_v4f b) { return (ADD); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_sub(ampk_v4f a, ampk_v4f b) { return (SUB); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_mul(ampk_v4f a, ampk_v4f b) { return (MUL); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_div(ampk_v4f a, ampk_v4f b) { return (DIV); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_neg(ampk_v4f a) { return (NEG); } \
    AMPK_FINLINE ampk_v4u ampk_v4f_bits(ampk_v4f v) { return (F2U); } \
    AMPK_FINLINE ampk_v4f ampk_v4u_f32(ampk_v4u u) { return (U2F); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_and(ampk_v4u a, ampk_v4u b) { return (AND); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_or(ampk_v4u a, ampk_v4u b) { return (OR); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_xor(ampk_v4u a, ampk_v4u b) { return (XOR); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_andnot(ampk_v4u a, ampk_v4u b) { return (BIC); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_eq(ampk_v4u a, ampk_v4u b) { return (EQ); } \
    AMPK_FINLINE ampk_v4u ampk_v4u_ge(ampk_v4u a, ampk_v4u b) { return (UGE); } \
    AMPK_FINLINE int ampk_v4u_any(ampk_v4u m) { return (ANY); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_bsl(ampk_v4u m, ampk_v4f a, ampk_v4f b) { return (BSL); } \
    AMPK_FINLINE ampk_v4u ampk_v4f_lt(ampk_v4f a, ampk_v4f b) { return (FLT); } \
    AMPK_FINLINE ampk_v4u ampk_v4f_ge(ampk_v4f a, ampk_v4f b) { return (FGE); }

#if defined(__aarch64__)
#include <arm_neon.h>
#include "ampk_neon_f16.h"
#define AMPK_HAVE_V4 1
typedef float32x4_t ampk_v4f;
typedef uint32x4_t ampk_v4u;
AMPK_DEF_V4_OPS(vld1q_f32(p), vst1q_f32(p, v), vdupq_n_f32(x), vdupq_n_u32(x),
                vaddq_f32(a, b), vsubq_f32(a, b), vmulq_f32(a, b), vdivq_f32(a, b), vnegq_f32(a),
                vreinterpretq_u32_f32(v), vreinterpretq_f32_u32(u),
                vandq_u32(a, b), vorrq_u32(a, b), veorq_u32(a, b), vbicq_u32(a, b),
                vceqq_u32(a, b), vcgeq_u32(a, b), vmaxvq_u32(m) != 0u,
                vbslq_f32(m, a, b), vcltq_f32(a, b), vcgeq_f32(a, b))
static inline ampk_v4f ampk_v4f_exp_kf_sc(ampk_v4f x, ampk_v4f *kf_out) {
    float32x4_t kf = vrndnq_f32(vmulq_n_f32(x, AMPK_EXP_INV_LN2));
    *kf_out = kf;
    return vreinterpretq_f32_s32(vshlq_n_s32(vaddq_s32(vcvtq_s32_f32(kf), vdupq_n_s32(127)), 23));
}
/* Widen 8 little-endian binary16 weights for IEEE-754 dot-product arithmetic (bit-exact with
 * ampk_f16_to_f32 on all 64,514 finite/Inf/qNaN encodings; baseline fcvtl quiets sNaNs identically
 * to the subsequent IEEE-754 multiply under FPCR == 0). */
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) {
    uint16_t tmp[8]; AMPK_MEMCPY(tmp, p, 16);
    uint16x8_t h8 = vld1q_u16(tmp);
    *w0 = vcvt_f32_f16(vreinterpret_f16_u16(vget_low_u16(h8)));
    *w1 = vcvt_high_f32_f16(vreinterpretq_f16_u16(h8));
}
#elif defined(__wasm_simd128__)
#include <wasm_simd128.h>
#include "ampk_wasm_f16.h"
#define AMPK_HAVE_V4 1
typedef v128_t ampk_v4f;
typedef v128_t ampk_v4u;
AMPK_DEF_V4_OPS(wasm_v128_load(p), wasm_v128_store(p, v), wasm_f32x4_splat(x), wasm_i32x4_splat((int32_t)x),
                wasm_f32x4_add(a, b), wasm_f32x4_sub(a, b), wasm_f32x4_mul(a, b), wasm_f32x4_div(a, b),
                wasm_f32x4_neg(a), v, u,
                wasm_v128_and(a, b), wasm_v128_or(a, b), wasm_v128_xor(a, b), wasm_v128_andnot(a, b),
                wasm_i32x4_eq(a, b), wasm_u32x4_ge(a, b), wasm_v128_any_true(m),
                wasm_v128_bitselect(a, b, m), wasm_f32x4_lt(a, b), wasm_f32x4_ge(a, b))
static inline ampk_v4f ampk_v4f_exp_kf_sc(ampk_v4f x, ampk_v4f *kf_out) {
    v128_t kf = wasm_f32x4_nearest(wasm_f32x4_mul(x, wasm_f32x4_splat(AMPK_EXP_INV_LN2)));
    *kf_out = kf;
    return wasm_i32x4_shl(wasm_i32x4_add(wasm_i32x4_trunc_sat_f32x4(kf), wasm_i32x4_splat(127)), 23);
}
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) {
    ampk_wasm_f16x8_to_f32x4x2(p, w0, w1);
}
#elif defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#define AMPK_X64_SIMD 1
#define AMPK_HAVE_V4 1
typedef float ampk_vf32x4 __attribute__((vector_size(16)));
typedef int32_t ampk_vi32x4 __attribute__((vector_size(16)));
typedef uint32_t ampk_vu32x4 __attribute__((vector_size(16)));
typedef ampk_vf32x4 ampk_v4f;
typedef ampk_vu32x4 ampk_v4u;
static inline ampk_vf32x4 ampk_x64_ld4(const float *p) { ampk_vf32x4 v; AMPK_MEMCPY(&v, p, 16); return v; }
static inline void ampk_x64_st4(float *p, ampk_vf32x4 v) { AMPK_MEMCPY(p, &v, 16); }
static inline ampk_vf32x4 ampk_x64_splat(float x) { ampk_vf32x4 v = {x, x, x, x}; return v; }
static inline ampk_vu32x4 ampk_x64_splat_u32(uint32_t x) { ampk_vu32x4 v = {x, x, x, x}; return v; }
static inline ampk_vu32x4 ampk_x64_f2u(ampk_vf32x4 v) { ampk_vu32x4 u; AMPK_MEMCPY(&u, &v, 16); return u; }
static inline ampk_vf32x4 ampk_x64_u2f(ampk_vu32x4 u) { ampk_vf32x4 v; AMPK_MEMCPY(&v, &u, 16); return v; }
AMPK_DEF_V4_OPS(ampk_x64_ld4(p), ampk_x64_st4(p, v), ampk_x64_splat(x), ampk_x64_splat_u32(x),
                a + b, a - b, a * b, a / b, -a, ampk_x64_f2u(v), ampk_x64_u2f(u),
                a & b, a | b, a ^ b, a & ~b, (ampk_vu32x4)(a == b), (ampk_vu32x4)(a >= b),
                (m[0] | m[1] | m[2] | m[3]) != 0u,
                ampk_x64_u2f((ampk_x64_f2u(a) & m) | (ampk_x64_f2u(b) & ~m)),
                (ampk_vu32x4)(a < b), (ampk_vu32x4)(a >= b))
static inline ampk_v4f ampk_v4f_exp_kf_sc(ampk_v4f x, ampk_v4f *kf_out) {
    ampk_vf32x4 magic = ampk_x64_splat(12582912.0f), kf = (x * ampk_x64_splat(AMPK_EXP_INV_LN2) + magic) - magic;
    ampk_vi32x4 k127 = {127, 127, 127, 127};
    *kf_out = kf;
    return ampk_x64_u2f((ampk_vu32x4)((__builtin_convertvector(kf, ampk_vi32x4) + k127) << 23));
}
__attribute__((noinline, unused))
static ampk_vf32x4 ampk_x64_f16x4_slow(const uint8_t *p) {
    float a[4];
    for (int i = 0; i < 4; i++) a[i] = ampk_f16_to_f32(ampk_load_u16(p + 2u * (unsigned)i));
    return ampk_x64_ld4(a);
}
/* Widen 4 little-endian binary16 weights for IEEE-754 dot-product arithmetic (bit-exact with
 * ampk_f16_to_f32 on all 64,514 finite/Inf/qNaN encodings; hardware F16C vcvtph2ps quiets sNaNs
 * identically to the subsequent IEEE-754 multiply). */
static inline ampk_vf32x4 ampk_x64_f16x4_to_f32x4(const uint8_t *p) {
#if defined(__F16C__) && defined(__clang__) && defined(__FLT16_MANT_DIG__)
    typedef _Float16 ampk_vf16x4 __attribute__((vector_size(8)));
    ampk_vf16x4 hv; AMPK_MEMCPY(&hv, p, 8);
    return __builtin_convertvector(hv, ampk_vf32x4);
#elif defined(__F16C__) && !defined(__clang__)
    typedef short ampk_vh16x8 __attribute__((vector_size(16)));
    uint16_t h[8] = {0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u}; AMPK_MEMCPY(h, p, 8);
    ampk_vh16x8 hv; AMPK_MEMCPY(&hv, h, 16);
    return __builtin_ia32_vcvtph2ps(hv);
#else
    uint16_t h[4]; AMPK_MEMCPY(h, p, 8);
    ampk_vu32x4 h4 = {h[0], h[1], h[2], h[3]}, ax = h4 & ampk_x64_splat_u32(0x7FFFu);
    ampk_vu32x4 is_z = (ampk_vu32x4)(ax == ampk_x64_splat_u32(0u));
    ampk_vu32x4 bad = (ampk_vu32x4)((ax - ampk_x64_splat_u32(0x0400u)) >= ampk_x64_splat_u32(0x7800u));
    if (__builtin_expect(ampk_v4u_any(bad & ~is_z), 0)) return ampk_x64_f16x4_slow(p);
    ampk_vu32x4 mag = ((ax + ampk_x64_splat_u32(0x1C000u)) << 13) & ~is_z;
    return ampk_x64_u2f(((h4 & ampk_x64_splat_u32(0x8000u)) << 16) | mag);
#endif
}
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) {
    *w0 = ampk_x64_f16x4_to_f32x4(p); *w1 = ampk_x64_f16x4_to_f32x4(p + 8u);
}
#endif
#undef AMPK_DEF_V4_OPS

#if defined(AMPK_HAVE_V4)
/* Exact 4-wide bitwise match to scalar ampk_fmax(a, b) for finite operands (maps (-0.0f, -0.0f)
 * and (+0.0f, -0.0f) to +0.0f using one native max + signed-zero mask; use ampk_v4f_fmax if NaNs may occur). */
static inline ampk_v4f ampk_v4f_fmax_finite(ampk_v4f a, ampk_v4f b, ampk_v4u sgn) {
    ampk_v4u zmask = ampk_v4u_eq(ampk_v4u_or(ampk_v4f_bits(a), ampk_v4f_bits(b)), sgn);
#if defined(__aarch64__)
    ampk_v4f m = vmaxq_f32(a, b);
#elif defined(__wasm_simd128__)
    ampk_v4f m = wasm_f32x4_max(a, b);
#else
    ampk_v4f m = ampk_v4f_bsl(ampk_v4f_lt(a, b), b, a);
#endif
    return ampk_v4u_f32(ampk_v4u_andnot(ampk_v4f_bits(m), zmask));
}
/* Exact 4-wide bitwise match to scalar ampk_fmax(a, b) across all IEEE-754 pairs (including
 * signed zeros (-0.0f, -0.0f) -> +0.0f and unordered NaN operands in either argument position). */
static inline ampk_v4f ampk_v4f_fmax(ampk_v4f a, ampk_v4f b, ampk_v4u sgn) {
    ampk_v4u b_gt = ampk_v4f_lt(a, b), a_gt = ampk_v4f_lt(b, a);
    ampk_v4u norm_z = ampk_v4u_andnot(ampk_v4u_eq(ampk_v4f_bits(a), sgn), ampk_v4u_or(a_gt, b_gt));
    return ampk_v4u_f32(ampk_v4u_andnot(ampk_v4f_bits(ampk_v4f_bsl(b_gt, b, a)), norm_z));
}
#endif

static inline uint64_t ampk_f64_bits(double d) { uint64_t u; AMPK_MEMCPY(&u, &d, 8); return u; }
static inline double ampk_bits_f64(uint64_t u) { double d; AMPK_MEMCPY(&d, &u, 8); return d; }
static inline int ampk_f64_is_finite(double d) {
    return (ampk_f64_bits(d) & 0x7FF0000000000000ull) != 0x7FF0000000000000ull;
}

/* Normalize a positive finite binary32 bit pattern into 24-bit significand m in [2^23, 2^24) and
 * unbiased exponent *out_e (shared by ampk_sqrt_f32 and ampk_log_f32). */
static inline uint32_t ampk_f32_frexp_norm(uint32_t ux, int32_t *out_e) {
    int32_t e = (int32_t)((ux >> 23) & 0xFFu) - 127;
    uint32_t m = ux & 0x7FFFFFu;
    if (e == -127) { uint32_t s = (uint32_t)__builtin_clz(m) - 8u; m <<= s; e = -126 - (int32_t)s; }
    else m |= 0x800000u;
    *out_e = e;
    return m;
}

/* Exact IEEE-754 binary32 square root (round-to-nearest-even, 0 ULP error across all 2^32 inputs,
 * zero libm calls, zero inline assembly). Preserves -0.0f and returns canonical qNaN for negative/NaN. */
static inline float ampk_sqrt_f32(float f) {
    uint32_t x = ampk_f32_bits(f);
    if ((x & 0x7FFFFFFFu) == 0u || x == 0x7F800000u) return f;
    if ((x & 0x80000000u) != 0u || x > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    int32_t e;
    uint32_t m = ampk_f32_frexp_norm(x, &e);
    if ((e & 1) != 0) { m <<= 1; e--; }
    int32_t out_e = (e / 2) + 127;
    /* Exact 25-bit root q = floor(sqrt(m * 2^25)) plus sticky remainder bit: top 24 bits hold the
     * mantissa (hidden bit at bit 24) and bit 0 is the half bit. */
    uint64_t rem = (uint64_t)m << 25, q = 0u;
    for (int bit = 24; bit >= 0; bit--) {
        uint64_t trial = ((q << 1) | (1ull << bit)) << bit;
        if (rem >= trial) { rem -= trial; q |= (1ull << bit); }
    }
    uint32_t sig = (uint32_t)(q >> 1);
    if ((q & 1u) != 0u && (rem != 0u || (sig & 1u) != 0u) && ++sig == 0x1000000u) { sig >>= 1; out_e++; }
    return ampk_bits_f32(((uint32_t)out_e << 23) | (sig & 0x7FFFFFu));
}

/* Scale positive finite binary32/binary64 p in [0.5, 2.0] by 2^k via exact IEEE-754 exponent multiplication. */
#define AMPK_DEF_SCALE_POW2(fn, T, U, FROM_BITS, BIAS, MIN_E, STEP, SH) \
    static inline T fn(T p, int32_t k) { \
        if (k > (BIAS)) \
            return (p * FROM_BITS((U)((BIAS) + (STEP)) << (SH))) * FROM_BITS((U)((BIAS) + (k - (STEP))) << (SH)); \
        if (k < (MIN_E)) { \
            T s1 = FROM_BITS((U)((BIAS) - (STEP)) << (SH)); \
            k += (STEP); p *= s1; \
            if (k < (MIN_E)) { k += (STEP); p *= s1; } \
        } \
        return p * FROM_BITS((U)((BIAS) + k) << (SH)); \
    }
AMPK_DEF_SCALE_POW2(ampk_scale_pow2_f32, float, uint32_t, ampk_bits_f32, 127, -126, 64, 23)
AMPK_DEF_SCALE_POW2(ampk_scale_pow2_f64, double, uint64_t, ampk_bits_f64, 1023, -1022, 512, 52)
#undef AMPK_DEF_SCALE_POW2

/* Shared degree-6 Horner polynomial for exp(r) on [-ln(2)/2, ln(2)/2] (separate mul/add, zero FMA). */
#define AMPK_EXP_HORNER6(p, r, S, A, M) do { \
    (p) = A(M(S(0.001388888922520f), (r)), S(0.008333333767951f)); \
    (p) = A(M((p), (r)), S(0.041666667908430f)); (p) = A(M((p), (r)), S(0.166666671633720f)); \
    (p) = A(M((p), (r)), S(0.5f)); (p) = A(M((p), (r)), S(1.0f)); (p) = A(M((p), (r)), S(1.0f)); \
} while (0)
#define AMPK_SC_S(x) (x)
#define AMPK_SC_A(a, b) ((a) + (b))
#define AMPK_SC_M(a, b) ((a) * (b))

/* Binary32 exp (Section 5.2, Cody-Waite + degree-6 minimax), expdiff(a, b), and ReLU (+0.0f for x <= 0). */
static inline float ampk_exp_f32(float x) {
    if ((ampk_f32_bits(x) & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (x == 0.0f) return 1.0f;
    if (x <= -103.972076f) return 0.0f;
    if (x >= 88.722839f) return ampk_bits_f32(0x7F800000u);
    float kf = ampk_rne_small(x * AMPK_EXP_INV_LN2), p;
    float r = (x - kf * AMPK_EXP_LN2_HI) - kf * AMPK_EXP_LN2_LO;
    AMPK_EXP_HORNER6(p, r, AMPK_SC_S, AMPK_SC_A, AMPK_SC_M);
    return ampk_scale_pow2_f32(p, (int32_t)kf);
}
static inline float ampk_expdiff_f32(float a, float b) {
    if (a == b) return 1.0f;
    float d = a - b;
    return (!ampk_is_finite(d) || d <= -103.972076f) ? 0.0f : ampk_exp_f32(d);
}
static inline float ampk_relu_f32(float x) { return ampk_relu(x); }

/* Exact binary32 ln/log10 matching ampk_speech_abi.h and ref_speech.aln bit-for-bit (zero libm/FMA). */
static inline float ampk_log_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) == 0u) return ampk_bits_f32(0xFF800000u);
    if ((ux & 0x80000000u) != 0u || ux > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (ux == 0x7F800000u) return x;
    int32_t e;
    uint32_t m = ampk_f32_frexp_norm(ux, &e), fexp = 127u;
    if (m >= AMPK_LOG_SQRT2_MANT) { e++; fexp = 126u; }
    float f = ampk_bits_f32((fexp << 23) | (m & 0x7FFFFFu)), t = (f - 1.0f) / (f + 1.0f), t2 = t * t;
    float poly = 1.0f + t2 * (ampk_bits_f32(AMPK_LOG_C3_BITS) + t2 * (ampk_bits_f32(AMPK_LOG_C5_BITS) +
                 t2 * (ampk_bits_f32(AMPK_LOG_C7_BITS) + t2 * ampk_bits_f32(AMPK_LOG_C9_BITS))));
    float ef = (float)e;
    return ((ef * ampk_bits_f32(AMPK_LOG_LN2_HI_BITS)) + (2.0f * t) * poly) +
           (ef * ampk_bits_f32(AMPK_LOG_LN2_LO_BITS));
}
/* Exact binary32 base-10 logarithm: ln(x) * log10(e), canonical special-value handling (deterministic Wasm NaN). */
static inline float ampk_log10_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) == 0u) return ampk_bits_f32(0xFF800000u);
    if ((ux & 0x80000000u) != 0u || ux > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (ux == 0x7F800000u) return ampk_bits_f32(0x7F800000u);
    return ampk_log_f32(x) * ampk_bits_f32(AMPK_LOG10_E_BITS);
}

/* Binary32 sigmoid (total, overflow-free for x < 0), SiLU, tanh, erf (A&S 7.1.26), and GELU (0/1/2). */
static inline float ampk_sigmoid_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float e = ampk_exp_f32(ampk_bits_f32(ux | 0x80000000u));
    return (x >= 0.0f ? 1.0f : e) / (1.0f + e);
}
static inline float ampk_silu_f32(float x) { return x * ampk_sigmoid_f32(x); }
static inline float ampk_tanh_f32(float x) {
    uint32_t ux = ampk_f32_bits(x), au = ux & 0x7FFFFFFFu;
    if (au > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float ax = ampk_bits_f32(au);
    if (ax >= 9.0109138f) return (ux & 0x80000000u) ? -1.0f : 1.0f;
    if (ax == 0.0f) return x;
    float e2 = ampk_exp_f32(-2.0f * ax), r = (1.0f - e2) / (1.0f + e2);
    return (ux & 0x80000000u) ? -r : r;
}
static inline float ampk_erf_f32(float x) {
    uint32_t ux = ampk_f32_bits(x), au = ux & 0x7FFFFFFFu;
    if (au > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float ax = ampk_bits_f32(au);
    if (ax >= 4.0f) return (ux & 0x80000000u) ? -1.0f : 1.0f;
    float t = 1.0f / (1.0f + 0.3275911f * ax);
    float p = (((1.061405429f * t - 1.453152027f) * t + 1.421413741f) * t - 0.284496736f) * t + 0.254829592f;
    float y = 1.0f - (p * t) * ampk_exp_f32(-(ax * ax));
    return (ux & 0x80000000u) ? -y : y;
}
static inline float ampk_gelu_f32(float x, uint32_t variant) {
    if (variant == 1u)
        return 0.5f * x * (1.0f + ampk_tanh_f32(0.7978845608f * (x + 0.044715f * ((x * x) * x))));
    if (variant == 2u) return x * ampk_sigmoid_f32(1.702f * x);
    return 0.5f * x * (1.0f + ampk_erf_f32(x * 0.7071067811865475f));
}

/* Round finite binary64 |v| < 2^51 to nearest integer (ties to even) and sampler binary64 exp (Section 7.7,
 * mirrored bit-for-bit in lib/ml_mobile/ref_sample.aln). */
static inline double ampk_rne_f64(double v) { const double magic = 6755399441055744.0; return (v + magic) - magic; }
static inline double ampk_exp_f64(double x) {
    if ((ampk_f64_bits(x) & 0x7FFFFFFFFFFFFFFFull) > 0x7FF0000000000000ull)
        return ampk_bits_f64(0x7FF8000000000000ull);
    if (x == 0.0) return 1.0;
    if (x <= -745.1332191019412) return 0.0;
    if (x >= 709.782712893384) return ampk_bits_f64(0x7FF0000000000000ull);
    static const double c[14] = {
        1.6059043836821614599e-10, 2.0876756987868098979e-9, 2.5052108385441718775e-8,
        2.7557319223985890653e-7, 2.7557319223985890653e-6, 2.4801587301587301587e-5,
        1.9841269841269841270e-4, 1.3888888888888888889e-3, 8.3333333333333333333e-3,
        4.1666666666666666667e-2, 1.6666666666666666667e-1, 0.5, 1.0, 1.0
    };
    double kf = ampk_rne_f64(x * 1.44269504088896340736);
    double r = (x - kf * 0.69314718036912381649) - kf * 1.90821492927058770002e-10, p = c[0];
    for (int i = 1; i < 14; i++) p = p * r + c[i];
    return ampk_scale_pow2_f64(p, (int32_t)kf);
}

/* Salmon et al. SC11 Philox-4x32-10 matching lib/ml/philox.aln (mirrored bit-for-bit in ref_sample.aln, Sec. 7.7). */
static inline void ampk_philox4x32_10(uint32_t c0, uint32_t c1, uint32_t c2, uint32_t c3,
                                      uint32_t k0, uint32_t k1, uint32_t out[4]) {
    for (int r = 0; r < 10; r++) {
        uint64_t p0 = (uint64_t)0xD2511F53u * (uint64_t)c0, p1 = (uint64_t)0xCD9E8D57u * (uint64_t)c2;
        c0 = ((uint32_t)(p1 >> 32) ^ c1) ^ k0; c1 = (uint32_t)p1;
        c2 = ((uint32_t)(p0 >> 32) ^ c3) ^ k1; c3 = (uint32_t)p0;
        k0 += 0x9E3779B9u; k1 += 0xBB67AE85u;
    }
    out[0] = c0; out[1] = c1; out[2] = c2; out[3] = c3;
}

/* Pairwise reduction tree for 8-partial accumulators (Section 5.5). */
static inline float ampk_reduce8_f32(const float p[8]) {
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

/* Eight-partial dot product of binary16 weights widened exactly to binary32 with binary32 activations
 * (Section 5.5). Precondition on AArch64: caller runs inside ampk_fenv_call (FPCR == 0) for fcvtl. */
static inline float ampk_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) {
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    size_t e = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f p03 = ampk_v4f_splat(0.0f), p47 = p03;
    for (; e + 8u <= n; e += 8u) {
        ampk_v4f w0, w1; ampk_v4f_f16x8_arith(w_f16 + 2u * e, &w0, &w1);
        p03 = ampk_v4f_add(p03, ampk_v4f_mul(w0, ampk_v4f_ld(x + e)));
        p47 = ampk_v4f_add(p47, ampk_v4f_mul(w1, ampk_v4f_ld(x + e + 4u)));
    }
    ampk_v4f_st(p, p03); ampk_v4f_st(p + 4, p47);
#endif
    for (; e < n; e++) {
        uint16_t h = ampk_load_u16(w_f16 + 2u * e);
#if defined(__aarch64__)
        p[e & 7u] += ampk_neon_f16_to_f32(h) * x[e];
#else
        p[e & 7u] += ampk_f16_to_f32(h) * x[e];
#endif
    }
    return ampk_reduce8_f32(p);
}

/* Shared 8-partial reduction kernel (Section 5.5): mode 0 = sum, 1 = sum_sq, 2 = sum_sq_diff. */
AMPK_FINLINE float ampk_sum_mode_f32(const float *x, float mean, size_t n, int mode) {
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    size_t e = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f p03 = ampk_v4f_splat(0.0f), p47 = p03, vm = ampk_v4f_splat(mean);
    for (; e + 8u <= n; e += 8u) {
        ampk_v4f v0 = ampk_v4f_ld(x + e), v1 = ampk_v4f_ld(x + e + 4u);
        if (mode == 2) { v0 = ampk_v4f_sub(v0, vm); v1 = ampk_v4f_sub(v1, vm); }
        if (mode != 0) { v0 = ampk_v4f_mul(v0, v0); v1 = ampk_v4f_mul(v1, v1); }
        p03 = ampk_v4f_add(p03, v0); p47 = ampk_v4f_add(p47, v1);
    }
    ampk_v4f_st(p, p03); ampk_v4f_st(p + 4, p47);
#endif
    for (; e < n; e++) { float v = (mode == 2) ? (x[e] - mean) : x[e]; p[e & 7u] += (mode != 0) ? (v * v) : v; }
    return ampk_reduce8_f32(p);
}
static inline float ampk_sum_f32(const float *x, size_t n) { return ampk_sum_mode_f32(x, 0.0f, n, 0); }
static inline float ampk_sum_sq_f32(const float *x, size_t n) { return ampk_sum_mode_f32(x, 0.0f, n, 1); }
static inline float ampk_sum_sq_diff_f32(const float *x, float mean, size_t n) {
    return ampk_sum_mode_f32(x, mean, n, 2);
}

/* Online-softmax tile rescale O[d] = O[d] * a + ot[d] * b (separate multiplies + add, zero FMA). */
static inline void ampk_attn_rescale_f32(float *o, const float *ot, float a, float b, uint32_t hd) {
    uint32_t d = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f va = ampk_v4f_splat(a), vb = ampk_v4f_splat(b);
    for (; d + 4u <= hd; d += 4u)
        ampk_v4f_st(o + d, ampk_v4f_add(ampk_v4f_mul(ampk_v4f_ld(o + d), va), ampk_v4f_mul(ampk_v4f_ld(ot + d), vb)));
#endif
    for (; d < hd; d++) o[d] = o[d] * a + ot[d] * b;
}

/* Vectorized 0-ULP row elementwise add (is_mul == 0) or mul (is_mul != 0). */
AMPK_FINLINE void ampk_binop_row_f32(const float *a, const float *b, float *d, uint32_t n, int is_mul) {
    uint32_t j = 0u;
#if defined(__clang__)
#pragma clang loop unroll(disable)
#endif
#if defined(AMPK_HAVE_V4)
    for (; j + 4u <= n; j += 4u) {
        ampk_v4f va = ampk_v4f_ld(a + j), vb = ampk_v4f_ld(b + j);
        ampk_v4f_st(d + j, is_mul ? ampk_v4f_mul(va, vb) : ampk_v4f_add(va, vb));
    }
#endif
    for (; j < n; j++) d[j] = is_mul ? (a[j] * b[j]) : (a[j] + b[j]);
}
static inline void ampk_add_row_f32(const float *a, const float *b, float *d, uint32_t n) {
    ampk_binop_row_f32(a, b, d, n, 0);
}
static inline void ampk_mul_row_f32(const float *a, const float *b, float *d, uint32_t n) {
    ampk_binop_row_f32(a, b, d, n, 1);
}

/* Compile-time specialized 4-wide normalize + scale + optional bias loop (zero inner-loop branches). */
AMPK_FINLINE void ampk_norm_scale_loop_f32(const float *x, const float *w, const float *b, float *dst,
                                           uint32_t n, float mean, float denom, int has_b, int sub_mean) {
    uint32_t j = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vm = ampk_v4f_splat(mean), vd = ampk_v4f_splat(denom);
    for (; j + 4u <= n; j += 4u) {
        ampk_v4f vx = ampk_v4f_ld(x + j);
        if (sub_mean) vx = ampk_v4f_sub(vx, vm);
        ampk_v4f r = ampk_v4f_mul(ampk_v4f_div(vx, vd), ampk_v4f_ld(w + j));
        ampk_v4f_st(dst + j, has_b ? ampk_v4f_add(r, ampk_v4f_ld(b + j)) : r);
    }
#endif
    for (; j < n; j++) {
        float val = ((sub_mean ? (x[j] - mean) : x[j]) / denom) * w[j];
        dst[j] = has_b ? (val + b[j]) : val;
    }
}

/* Vectorized 0-ULP row normalize + scale + optional bias: dst[j] = ((x[j] - mean) / denom) * w[j] (+ b[j]).
 * Uses exact IEEE-754 binary32 vector division (zero reciprocal approximation, zero FMA). */
static inline void ampk_norm_scale_row_f32(const float *x, const float *w, const float *b, float *dst,
                                           uint32_t n, float mean, float denom, int sub_mean) {
    if (b) {
        if (sub_mean) ampk_norm_scale_loop_f32(x, w, b, dst, n, mean, denom, 1, 1);
        else ampk_norm_scale_loop_f32(x, w, b, dst, n, mean, denom, 1, 0);
    } else if (sub_mean) {
        ampk_norm_scale_loop_f32(x, w, NULL, dst, n, mean, denom, 0, 1);
    } else {
        ampk_norm_scale_loop_f32(x, w, NULL, dst, n, mean, denom, 0, 0);
    }
}

/* Vectorized 0-ULP row division by scalar L: dst[d] = src[d] / L. */
static inline void ampk_div_scalar_row_f32(const float *src, float denom, float *dst, uint32_t n) {
    uint32_t d = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vd = ampk_v4f_splat(denom);
    for (; d + 4u <= n; d += 4u) ampk_v4f_st(dst + d, ampk_v4f_div(ampk_v4f_ld(src + d), vd));
#endif
    for (; d < n; d++) dst[d] = src[d] / denom;
}

/* Rotate one head vector `src` of length `hd` into `dst` (may alias `src`) using RoPE mode
 * 1 (NORMAL: interleaved pairs) or 2 (NEOX: half-split). Separate multiplies and add/sub (0-ULP, zero FMA). */
static inline void ampk_rope_head_f32(const float *src, float *dst, const float *cos_r, const float *sin_r,
                                      uint32_t hd, uint32_t mode) {
    uint32_t half = hd / 2u, j = 0u;
    if (mode == 1u) {
#if defined(__aarch64__)
        for (; j + 4u <= half; j += 4u) {
            float32x4x2_t xy = vld2q_f32(src + 2u * j), out;
            float32x4_t vc = vld1q_f32(cos_r + j), vs = vld1q_f32(sin_r + j);
            out.val[0] = vsubq_f32(vmulq_f32(xy.val[0], vc), vmulq_f32(xy.val[1], vs));
            out.val[1] = vaddq_f32(vmulq_f32(xy.val[0], vs), vmulq_f32(xy.val[1], vc));
            vst2q_f32(dst + 2u * j, out);
        }
#elif defined(__wasm_simd128__)
        for (; j + 4u <= half; j += 4u) {
            v128_t p0 = wasm_v128_load(src + 2u * j), p1 = wasm_v128_load(src + 2u * j + 4u);
            v128_t vx0 = wasm_i32x4_shuffle(p0, p1, 0, 2, 4, 6), vx1 = wasm_i32x4_shuffle(p0, p1, 1, 3, 5, 7);
            v128_t vc = wasm_v128_load(cos_r + j), vs = wasm_v128_load(sin_r + j);
            v128_t r0 = wasm_f32x4_sub(wasm_f32x4_mul(vx0, vc), wasm_f32x4_mul(vx1, vs));
            v128_t r1 = wasm_f32x4_add(wasm_f32x4_mul(vx0, vs), wasm_f32x4_mul(vx1, vc));
            wasm_v128_store(dst + 2u * j, wasm_i32x4_shuffle(r0, r1, 0, 4, 1, 5));
            wasm_v128_store(dst + 2u * j + 4u, wasm_i32x4_shuffle(r0, r1, 2, 6, 3, 7));
        }
#endif
    } else {
#if defined(__aarch64__) || defined(__wasm_simd128__)
        for (; j + 4u <= half; j += 4u) {
            ampk_v4f vx0 = ampk_v4f_ld(src + j), vx1 = ampk_v4f_ld(src + j + half);
            ampk_v4f vc = ampk_v4f_ld(cos_r + j), vs = ampk_v4f_ld(sin_r + j);
            ampk_v4f_st(dst + j, ampk_v4f_sub(ampk_v4f_mul(vx0, vc), ampk_v4f_mul(vx1, vs)));
            ampk_v4f_st(dst + j + half, ampk_v4f_add(ampk_v4f_mul(vx0, vs), ampk_v4f_mul(vx1, vc)));
        }
#endif
    }
    uint32_t st = (mode == 1u) ? 2u : 1u, dl = (mode == 1u) ? 1u : half;
    for (; j < half; j++) {
        uint32_t i0 = st * j, i1 = i0 + dl;
        float x0 = src[i0], x1 = src[i1], c = cos_r[j], s = sin_r[j];
        dst[i0] = x0 * c - x1 * s; dst[i1] = x0 * s + x1 * c;
    }
}

/* Narrow n binary32 values to little-endian binary16 (0-ULP RNE bit-exact with ampk_f32_to_f16).
 * Rejects NaN, +-Inf, and binary16 overflow (|x| >= 65520) with AMPK_ERR_NONFINITE.
 * Precondition on AArch64: caller runs inside ampk_fenv_call (FPCR == 0). */
static inline int ampk_store_f16_row(const float *src, uint8_t *dst, uint32_t n) {
#if defined(__aarch64__)
    return ampk_neon_store_f16_row(src, dst, n);
#elif defined(__wasm_simd128__)
    return ampk_wasm_store_f16_row(src, dst, n);
#else
    for (uint32_t j = 0u; j < n; j++) {
        uint16_t h = ampk_f32_to_f16(src[j]);
        if ((h & 0x7C00u) == 0x7C00u) return AMPK_ERR_NONFINITE;
        ampk_store_u16(dst + 2u * j, h);
    }
    return AMPK_OK;
#endif
}

#if defined(AMPK_HAVE_V4)
/* Fast 4-wide 0-ULP binary32 exp, sigmoid, and SiLU for lanes strictly inside (-87.0f, +87.0f) (zero FMA). */
static inline ampk_v4f ampk_exp_f32x4_fast(ampk_v4f x) {
    ampk_v4f kf, sc = ampk_v4f_exp_kf_sc(x, &kf), p;
    ampk_v4f r = ampk_v4f_sub(ampk_v4f_sub(x, ampk_v4f_mul(kf, ampk_v4f_splat(AMPK_EXP_LN2_HI))),
                              ampk_v4f_mul(kf, ampk_v4f_splat(AMPK_EXP_LN2_LO)));
    AMPK_EXP_HORNER6(p, r, ampk_v4f_splat, ampk_v4f_add, ampk_v4f_mul);
    return ampk_v4f_mul(p, sc);
}
static inline ampk_v4f ampk_sigmoid_f32x4_fast(ampk_v4f x) {
    ampk_v4f e = ampk_exp_f32x4_fast(ampk_v4u_f32(ampk_v4u_or(ampk_v4f_bits(x), ampk_v4u_splat(0x80000000u))));
    ampk_v4f one = ampk_v4f_splat(1.0f);
    return ampk_v4f_div(ampk_v4f_bsl(ampk_v4f_lt(x, ampk_v4f_splat(0.0f)), e, one), ampk_v4f_add(one, e));
}
static inline ampk_v4f ampk_silu_f32x4_fast(ampk_v4f x) { return ampk_v4f_mul(x, ampk_sigmoid_f32x4_fast(x)); }

/* Total 4-wide 0-ULP exp/SiLU wrappers (exact scalar fallback when any lane has |x| >= 87.0f). */
#define AMPK_DEF_V4_TOTAL(fn, fast_fn, sc_fn) \
    static inline ampk_v4f fn(ampk_v4f x) { \
        ampk_v4u ax = ampk_v4u_and(ampk_v4f_bits(x), ampk_v4u_splat(0x7FFFFFFFu)); \
        if (__builtin_expect(ampk_v4u_any(ampk_v4u_ge(ax, ampk_v4u_splat(0x42AE0000u))), 0)) { \
            float tmp[4]; ampk_v4f_st(tmp, x); \
            for (int i = 0; i < 4; i++) tmp[i] = sc_fn(tmp[i]); \
            return ampk_v4f_ld(tmp); \
        } \
        return fast_fn(x); \
    }
AMPK_DEF_V4_TOTAL(ampk_exp_f32x4, ampk_exp_f32x4_fast, ampk_exp_f32)
AMPK_DEF_V4_TOTAL(ampk_silu_f32x4, ampk_silu_f32x4_fast, ampk_silu_f32)
#undef AMPK_DEF_V4_TOTAL
#endif
#undef AMPK_EXP_HORNER6
#undef AMPK_SC_S
#undef AMPK_SC_A
#undef AMPK_SC_M

/* Cold scalar fallback for out-of-range (|gate| >= 87), non-finite, or tail lanes of SiLU/SwiGLU. */
__attribute__((noinline, unused))
static int ampk_silu_swiglu_scalar_n(const float *gate, const float *up, float *dst, uint32_t count) {
    for (uint32_t k = 0u; k < count; k++) {
        float gv = gate[k];
        if (!ampk_is_finite(gv) || (up && !ampk_is_finite(up[k]))) return AMPK_ERR_NONFINITE;
        dst[k] = up ? (ampk_silu_f32(gv) * up[k]) : ampk_silu_f32(gv);
    }
    return AMPK_OK;
}

/* Vectorized 0-ULP row SiLU (up == NULL) or SwiGLU (up != NULL: silu(gate) * up), rejecting any
 * non-finite input lane with AMPK_ERR_NONFINITE. Bit-exact with scalar ampk_silu_f32. */
static inline int ampk_silu_swiglu_row_f32(const float *gate, const float *up, float *dst, uint32_t n) {
    uint32_t j = 0u;
#if defined(AMPK_HAVE_V4)
    const ampk_v4u abs_m = ampk_v4u_splat(0x7FFFFFFFu);
    const ampk_v4u lim_g = ampk_v4u_splat(0x42AE0000u), lim_u = ampk_v4u_splat(0x7F800000u);
    for (; j + 4u <= n; j += 4u) {
        ampk_v4f vg = ampk_v4f_ld(gate + j), vu = up ? ampk_v4f_ld(up + j) : ampk_v4f_splat(1.0f);
        ampk_v4u bad = ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(vg), abs_m), lim_g);
        if (up) bad = ampk_v4u_or(bad, ampk_v4u_ge(ampk_v4u_and(ampk_v4f_bits(vu), abs_m), lim_u));
        if (__builtin_expect(ampk_v4u_any(bad), 0)) {
            int rc = ampk_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, 4u);
            if (rc != AMPK_OK) return rc;
            continue;
        }
        ampk_v4f ys = ampk_silu_f32x4_fast(vg);
        ampk_v4f_st(dst + j, up ? ampk_v4f_mul(ys, vu) : ys);
    }
#endif
    return (j < n) ? ampk_silu_swiglu_scalar_n(gate + j, up ? (up + j) : NULL, dst + j, n - j) : AMPK_OK;
}

#undef AMPK_FINLINE
#endif /* AMPK_MATH_H */
