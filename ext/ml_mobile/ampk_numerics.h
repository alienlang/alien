/* AMPK numerics: binary16 conversions, RNE and comparison helpers (Section 5; zero libm calls). */
#ifndef AMPK_NUMERICS_H
#define AMPK_NUMERICS_H

#include <float.h>
#include <stddef.h>
#include <stdint.h>

#if FLT_EVAL_METHOD != 0
#error "AMPK needs FLT_EVAL_METHOD == 0"
#endif
#if defined(__FAST_MATH__)
#error "AMPK must not be compiled with -ffast-math"
#endif
#if defined(__FINITE_MATH_ONLY__) && __FINITE_MATH_ONLY__
#error "AMPK must not be compiled with -ffinite-math-only"
#endif
#if defined(__GNUC__) && !defined(__clang__) && defined(__GCC_IEC_559) && __GCC_IEC_559 == 0
#error "AMPK needs IEC 60559 semantics: remove the value-changing floating-point options"
#endif

#define AMPK_MEMCPY(d, s, n) __builtin_memcpy((d), (s), (n))
#define AMPK_MEMSET(d, v, n) __builtin_memset((d), (v), (n))

#if defined(__clang__)
#if !defined(__wasm__)
#pragma float_control(precise, on)
#endif
#pragma STDC FP_CONTRACT OFF
#pragma clang fp contract(off)
#elif defined(__GNUC__)
#pragma GCC optimize("fp-contract=off")
#endif

#ifndef AMPK_ERR_CODES_DEFINED
#define AMPK_ERR_CODES_DEFINED 1
enum {
    AMPK_OK = 0, AMPK_ERR_ARG = 1, AMPK_ERR_FORMAT = 2, AMPK_ERR_MEMORY = 3, AMPK_ERR_UNSUPPORTED = 4,
    AMPK_ERR_NONFINITE = 5, AMPK_ERR_RANGE = 6, AMPK_ERR_MAP = 7, AMPK_ERR_BACKEND = 8, AMPK_ERR_MASKED = 9
};
#endif

/* Block byte sizes and A8_256 domain bit thresholds (Section 5.4, Appendix A.4/A.9). */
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
#define AMPK_A8_256_MAX_BITS 0x5F800000u
#define AMPK_A8_256_MIN_BITS 0x17800000u

static inline uint32_t ampk_f32_bits(float f) { uint32_t u; AMPK_MEMCPY(&u, &f, 4); return u; }
static inline float ampk_bits_f32(uint32_t u) { float f; AMPK_MEMCPY(&f, &u, 4); return f; }
static inline uint16_t ampk_load_u16(const uint8_t *p) { return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8)); }
static inline void ampk_store_u16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)(v >> 8); }
static inline uint32_t ampk_load_u32(const uint8_t *p) { return (uint32_t)ampk_load_u16(p) | ((uint32_t)ampk_load_u16(p + 2) << 16); }
static inline void ampk_store_u32(uint8_t *p, uint32_t v) {
    ampk_store_u16(p, (uint16_t)(v & 0xFFFFu)); ampk_store_u16(p + 2, (uint16_t)(v >> 16));
}

/* Decode Q4_K 6-bit scale and min for sub-block i in 0..7 from the 12-byte scales array (Section 5.3). */
static inline void ampk_q4_k_decode_sc_m(const uint8_t *scales, unsigned i, int32_t *sc, int32_t *m) {
    if (i < 4u) { *sc = (int32_t)(scales[i] & 63u); *m = (int32_t)(scales[i + 4u] & 63u); }
    else {
        *sc = (int32_t)((scales[i + 4u] & 15u) | ((scales[i - 4u] >> 6) << 4));
        *m = (int32_t)((scales[i + 4u] >> 4) | ((scales[i] >> 6) << 4));
    }
}

static inline int ampk_is_finite(float f) { return (ampk_f32_bits(f) & 0x7F800000u) != 0x7F800000u; }

/* Exact binary16 to binary32 conversion (subnormals, infinities and NaN payloads included). */
static inline float ampk_f16_to_f32(uint16_t h) {
    uint32_t sign = (uint32_t)(h & 0x8000u) << 16, ax = (uint32_t)(h & 0x7FFFu);
    if (__builtin_expect((ax - 0x0400u) < 0x7800u, 1)) return ampk_bits_f32(sign | ((ax + 0x1C000u) << 13));
    if (ax == 0u) return ampk_bits_f32(sign);
    if (ax >= 0x7C00u) return ampk_bits_f32(sign | 0x7F800000u | ((ax & 0x3FFu) << 13));
    uint32_t s = (uint32_t)__builtin_clz(ax) - 21u, m = ax << s;
    return ampk_bits_f32(sign | ((113u - s) << 23) | ((m & 0x3FFu) << 13));
}

/* Integer round-to-nearest-even binary32 to binary16 (Section 5.2; NaN -> 0x7E00). */
static inline uint16_t ampk_f32_to_f16(float f) {
    uint32_t x = ampk_f32_bits(f), ax = x & 0x7FFFFFFFu;
    uint16_t sign = (uint16_t)((x >> 16) & 0x8000u);
    if (ax > 0x7F800000u) return 0x7E00u;
    if (ax == 0x7F800000u || ax >= 0x477FF000u) return (uint16_t)(sign | 0x7C00u);
    if (ax >= 0x38800000u) {
        uint32_t mant = ax & 0x7FFFFFu, h = (((ax >> 23) - 127u + 15u) << 10) | (mant >> 13), rem = mant & 0x1FFFu;
        if (rem > 0x1000u || (rem == 0x1000u && (h & 1u))) h += 1u;
        return (uint16_t)(sign | h);
    }
    if (ax < 0x33000000u) return sign;
    uint32_t shift = 126u - (ax >> 23), mant = (ax & 0x7FFFFFu) | 0x800000u, h = mant >> shift;
    uint32_t rem = mant & ((1u << shift) - 1u), half = 1u << (shift - 1u);
    if (rem > half || (rem == half && (h & 1u))) h += 1u;
    return (uint16_t)(sign | h);
}

/* RNE for |v| < 2^22 via 1.5*2^23 add/sub; signed-zero contract fmax/fmin/relu. */
static inline float ampk_rne_small(float v) { const float magic = 12582912.0f; float t = v + magic; return t - magic; }
static inline float ampk_fmax(float a, float b) { if (a > b) return a; if (b > a) return b; return a == 0.0f ? 0.0f : a; }
static inline float ampk_fmin(float a, float b) { if (a < b) return a; if (b < a) return b; return a == 0.0f ? -0.0f : a; }
static inline float ampk_relu(float x) { return x > 0.0f ? x : 0.0f; }

#endif /* AMPK_NUMERICS_H */
