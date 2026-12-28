/* AMPK text-kernel SIMD and Typed Alien-S math declarations.
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.1, 5.2, 7.7). Zero libm, zero inline asm, 0-ULP across tiers. */
#ifndef AMPK_MATH_H
#define AMPK_MATH_H

#include <stdint.h>
#include "ampk_numerics.h"

#if defined(__GNUC__) || defined(__clang__)
#define AMPK_INTERNAL __attribute__((visibility("hidden")))
#else
#define AMPK_INTERNAL
#endif
/* One Typed Alien-S slice parameter: a read-only or mutable (pointer, byte length) pair. */
#define AMPK_RO const void *, int64_t
#define AMPK_RW void *, int64_t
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

/* The text kernels use the same four-lane accumulation order on every SIMD target. */
#define AMPK_DEF_V4_OPS(LD, ST, SF, ADD, MUL) \
    AMPK_FINLINE ampk_v4f ampk_v4f_ld(const float *p) { LD; } \
    AMPK_FINLINE void ampk_v4f_st(float *p, ampk_v4f v) { ST; } \
    AMPK_FINLINE ampk_v4f ampk_v4f_splat(float x) { return (SF); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_add(ampk_v4f a, ampk_v4f b) { return (ADD); } \
    AMPK_FINLINE ampk_v4f ampk_v4f_mul(ampk_v4f a, ampk_v4f b) { return (MUL); }

#if defined(__aarch64__)
#include <arm_neon.h>
#define AMPK_HAVE_V4 1
typedef float32x4_t ampk_v4f;
AMPK_DEF_V4_OPS(return vld1q_f32(p), vst1q_f32(p, v), vdupq_n_f32(x), vaddq_f32(a, b), vmulq_f32(a, b))
#elif defined(__wasm_simd128__)
#include <wasm_simd128.h>
#include "ampk_wasm_f16.h"
#define AMPK_HAVE_V4 1
typedef v128_t ampk_v4f;
AMPK_DEF_V4_OPS(return wasm_v128_load(p), wasm_v128_store(p, v), wasm_f32x4_splat(x), wasm_f32x4_add(a, b), wasm_f32x4_mul(a, b))
static inline void ampk_v4f_f16x8_arith(const uint8_t *p, ampk_v4f *w0, ampk_v4f *w1) { ampk_wasm_f16x8_to_f32x4x2(p, w0, w1); }
#elif defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#define AMPK_HAVE_V4 1
typedef float ampk_v4f __attribute__((vector_size(16)));
typedef uint32_t ampk_v4u __attribute__((vector_size(16)));
AMPK_DEF_V4_OPS(ampk_v4f v; AMPK_MEMCPY(&v, p, 16); return v, AMPK_MEMCPY(p, &v, 16),
                ((ampk_v4f){x, x, x, x}), a + b, a * b)
AMPK_FINLINE ampk_v4u ampk_v4u_splat(uint32_t x) { return (ampk_v4u){x, x, x, x}; }
AMPK_FINLINE ampk_v4f ampk_v4u_f32(ampk_v4u u) { ampk_v4f v; AMPK_MEMCPY(&v, &u, 16); return v; }
AMPK_FINLINE int ampk_v4u_any(ampk_v4u m) { return (m[0] | m[1] | m[2] | m[3]) != 0u; }
#endif
#undef AMPK_DEF_V4_OPS

#if defined(AMPK_HAVE_V4)
#define AMPK_REDUCE8_LOOP(n, V4_INIT, V4_BODY, SC_BODY) do { float p[8] = {0}; size_t e = 0u; \
    ampk_v4f p03 = ampk_v4f_splat(0.0f), p47 = p03; V4_INIT; \
    for (; e + 8u <= (n); e += 8u) { V4_BODY; } ampk_v4f_st(p, p03); ampk_v4f_st(p + 4, p47); \
    for (; e < (n); e++) { SC_BODY; } return ampk_reduce8_f32(p); } while (0)
#else
#define AMPK_REDUCE8_LOOP(n, V4_INIT, V4_BODY, SC_BODY) do { float p[8] = {0}; for (size_t e = 0u; e < (n); e++) { SC_BODY; } return ampk_reduce8_f32(p); } while (0)
#endif

static inline uint64_t ampk_f64_bits(double d) { uint64_t u; AMPK_MEMCPY(&u, &d, 8); return u; }
static inline int ampk_f64_is_finite(double d) { return (ampk_f64_bits(d) & 0x7FF0000000000000ull) != 0x7FF0000000000000ull; }
static inline float ampk_reduce8_f32(const float p[8]) {
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

/* External freestanding Typed Alien-S FP/SIMD math leaves (ext/ml_mobile/ampk_math_e10_s.als -> math_e10_native.o). */
AMPK_INTERNAL float ampk_math_e10_sqrt_f32(float f);
AMPK_INTERNAL float ampk_math_e10_exp_f32(float x);
AMPK_INTERNAL float ampk_math_e10_expdiff_f32(float a, float b);
AMPK_INTERNAL float ampk_math_e10_log_f32(float x);
AMPK_INTERNAL float ampk_math_e10_log10_f32(float x);
AMPK_INTERNAL float ampk_math_e10_silu_f32(float x);
AMPK_INTERNAL float ampk_math_e10_gelu_f32(float x, int64_t variant);
AMPK_INTERNAL int64_t ampk_math_e10_silu_swiglu_row_f32(AMPK_RO, AMPK_RO, AMPK_RW, int64_t has_up);
/* Row leaves of ampk_ops_text_s.o that take addresses: RoPE of one head, a KV row of tensor type fmt, and one of nb quantized blocks. The
 * binary16 dot product, on native targets only, takes a pointer to its row x and 9 lanes of temporaries. */
AMPK_INTERNAL int64_t ampk_tx_rope_head(int64_t src, int64_t dst, int64_t cos_r, int64_t sin_r, int64_t hd, int64_t mode), ampk_tx_kv_row(int64_t src, int64_t dst, int64_t n, int64_t fmt), ampk_tx_q8_row(int64_t src, int64_t dst, int64_t nb);
#if defined(__wasm__)
static inline float ampk_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) {
    AMPK_REDUCE8_LOOP(n, (void)0, { ampk_v4f w0; ampk_v4f w1; ampk_v4f_f16x8_arith(w_f16 + 2u * e, &w0, &w1);
        p03 = ampk_v4f_add(p03, ampk_v4f_mul(w0, ampk_v4f_ld(x + e))); p47 = ampk_v4f_add(p47, ampk_v4f_mul(w1, ampk_v4f_ld(x + e + 4u)));
    }, p[e & 7u] += ampk_f16_to_f32(ampk_load_u16(w_f16 + 2u * e)) * x[e]);
}
#else
AMPK_INTERNAL float ampk_tx_dot_f16(const uint8_t *w, const void *x, int64_t n, float *tmp);
static inline float ampk_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) { float tmp[9]; return ampk_tx_dot_f16(w_f16, &x, (int64_t)n, tmp); }
#endif

/* Only the pinned pre-port Whisper reference arm enables these compatibility wrappers. */
#if defined(AMPK_WT_REFERENCE)
#if defined(__aarch64__)
typedef uint32x4_t ampk_v4u;
AMPK_FINLINE ampk_v4u ampk_v4u_splat(uint32_t x) { return vdupq_n_u32(x); } AMPK_FINLINE int ampk_v4u_any(ampk_v4u m) { return vmaxvq_u32(m) != 0u; }
#elif defined(__wasm_simd128__)
typedef v128_t ampk_v4u;
AMPK_FINLINE ampk_v4u ampk_v4u_splat(uint32_t x) { return wasm_i32x4_splat((int32_t)x); } AMPK_FINLINE int ampk_v4u_any(ampk_v4u m) { return wasm_v128_any_true(m); }
#endif
#if defined(AMPK_HAVE_V4)
AMPK_FINLINE ampk_v4u ampk_v4f_bits(ampk_v4f v) { ampk_v4u u; AMPK_MEMCPY(&u, &v, 16); return u; }
AMPK_FINLINE ampk_v4u ampk_v4u_or(ampk_v4u a, ampk_v4u b) { return a | b; } AMPK_FINLINE ampk_v4u ampk_v4u_and(ampk_v4u a, ampk_v4u b) { return a & b; }
AMPK_FINLINE ampk_v4u ampk_v4u_eq(ampk_v4u a, ampk_v4u b) { uint32_t x[4], y[4]; AMPK_MEMCPY(x, &a, 16); AMPK_MEMCPY(y, &b, 16); for (int i = 0; i < 4; i++) x[i] = -(uint32_t)(x[i] == y[i]); AMPK_MEMCPY(&a, x, 16); return a; }
AMPK_FINLINE ampk_v4f ampk_v4f_fmax_finite(ampk_v4f a, ampk_v4f b, ampk_v4u sgn) { float x[4], y[4]; (void)sgn; ampk_v4f_st(x, a); ampk_v4f_st(y, b); for (int i = 0; i < 4; i++) x[i] = ampk_fmax(x[i], y[i]); return ampk_v4f_ld(x); }
#endif
static inline float ampk_log_f32(float x) { return ampk_math_e10_log_f32(x); }
#endif
#endif /* AMPK_MATH_H */
