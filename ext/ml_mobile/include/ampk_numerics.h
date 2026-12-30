/* AMPK numerics: binary16 conversions, RNE and comparison helpers (Section 5; zero libm calls). */
#ifndef AMPK_NUMERICS_H
#define AMPK_NUMERICS_H
#include <float.h>
#include "../ampk.h"
#if FLT_EVAL_METHOD != 0 || defined(__FAST_MATH__) || (defined(__FINITE_MATH_ONLY__) && __FINITE_MATH_ONLY__) || (defined(__GNUC__) && !defined(__clang__) && defined(__GCC_IEC_559) && __GCC_IEC_559 == 0)
#error "AMPK requires FLT_EVAL_METHOD==0 and strict IEC 60559 floating-point semantics"
#endif
#define AMPK_MEMCPY(d, s, n) __builtin_memcpy((d), (s), (n))
#define AMPK_MEMSET(d, v, n) __builtin_memset((d), (v), (n))
#if defined(__GNUC__) || defined(__clang__)
#define AMPK_INTERNAL __attribute__((visibility("hidden")))
#define AMPK_FINLINE static inline __attribute__((always_inline))
#else
#define AMPK_INTERNAL
#define AMPK_FINLINE static inline
#endif
#if defined(__clang__)
#if !defined(__wasm__)
#pragma float_control(precise, on)
#endif
#pragma STDC FP_CONTRACT OFF
#pragma clang fp contract(off)
#elif defined(__GNUC__)
#pragma GCC optimize("fp-contract=off")
#endif
/* One Typed Alien-S slice parameter: a read-only or mutable (pointer, byte length) pair. */
#define AMPK_RO const void *, int64_t
#define AMPK_RW void *, int64_t
#if defined(__clang__)
#define AMPK_COLD_OP __attribute__((noinline, minsize))
#elif defined(__GNUC__)
#define AMPK_COLD_OP __attribute__((noinline, optimize("Os", "fp-contract=off")))
#else
#define AMPK_COLD_OP
#endif
#define AMPK_A8_32_BYTES 36u
#define AMPK_A8_256_BYTES 276u
#define AMPK_Q8_0_BYTES 34u
#define AMPK_Q4_0_BYTES 18u
#define AMPK_Q4_K_BYTES 144u
#define AMPK_Q4_K_HDR_BYTES 16u
#define AMPK_Q4_K_Q_BYTES 128u
#define AMPK_Q6_K_BYTES 210u
#define AMPK_Q6_K_HDR_BYTES 18u
#define AMPK_Q6_K_Q_BYTES 192u
static inline uint32_t ampk_f32_bits(float f) { uint32_t u; AMPK_MEMCPY(&u, &f, 4); return u; }
static inline float ampk_bits_f32(uint32_t u) { float f; AMPK_MEMCPY(&f, &u, 4); return f; }
static inline uint16_t ampk_load_u16(const uint8_t *p) { return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8)); }
static inline uint32_t ampk_load_u32(const uint8_t *p) { return (uint32_t)ampk_load_u16(p) | ((uint32_t)ampk_load_u16(p + 2) << 16); }
/* Leaves of ampk_scalar_s.als and ampk_ops_speech_s.als, the second of which only the speech
 * worker calls. The loads and bit casts above stay inline, being one instruction each. */
AMPK_INTERNAL float ampk_f16_to_f32(uint16_t h);
AMPK_INTERNAL float ampk_fmax(float a, float b);
#endif /* AMPK_NUMERICS_H */
