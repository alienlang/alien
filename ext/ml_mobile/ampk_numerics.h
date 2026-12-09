/* AMPK numerics: binary16 conversions, round-to-nearest-even and the comparison helpers of the
 * numerics contract (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 5). Every helper is a fixed sequence
 * of integer and binary32 operations with no libm call, so every tier and every optimization
 * level produces the same bits. */
#ifndef AMPK_NUMERICS_H
#define AMPK_NUMERICS_H

#include <float.h>
#include <stddef.h>
#include <stdint.h>

/* The rounding helpers assume binary32 expressions evaluate in binary32, and the contract forbids
 * value-changing optimizations. */
#if FLT_EVAL_METHOD != 0
#error "AMPK needs FLT_EVAL_METHOD == 0"
#endif
#if defined(__FAST_MATH__)
#error "AMPK must not be compiled with -ffast-math"
#endif
#if defined(__FINITE_MATH_ONLY__) && __FINITE_MATH_ONLY__
#error "AMPK must not be compiled with -ffinite-math-only"
#endif
/* GCC reports any value-changing float option (-funsafe-math-optimizations, -freciprocal-math,
 * -fno-signed-zeros and the like) by clearing __GCC_IEC_559. */
#if defined(__GNUC__) && !defined(__clang__) && defined(__GCC_IEC_559) && __GCC_IEC_559 == 0
#error "AMPK needs IEC 60559 semantics: remove the value-changing floating-point options"
#endif

/* Byte copies use the compiler builtins, which GCC and Clang usually expand inline for these small
 * fixed sizes; at -O0 they may emit calls to memcpy and memset instead, so a freestanding build (the
 * WebAssembly module links no libc) must provide those two functions. */
#define AMPK_MEMCPY(d, s, n) __builtin_memcpy((d), (s), (n))
#define AMPK_MEMSET(d, v, n) __builtin_memset((d), (v), (n))

/* The contract forbids fused multiply-add. These pragmas pin contraction off under GCC and under
 * Clang's default -ffp-contract=on, but Clang's -ffp-contract=fast overrides them (as
 * ext/ml/rt_ann_ops.h notes), so -ffp-contract=off on the command line stays mandatory and
 * tests/ml_mobile/test_kernel_builds.aln audits every kernel object for fused instructions. Each
 * compiler sees only the pragmas it knows, which keeps the -Werror gate. */
#if defined(__clang__)
/* Clang defines no macro for those options, so precise semantics are restored here instead; this pragma
 * must come before the contraction pragmas, which it would otherwise turn back on. Clang rejects it for
 * WebAssembly, whose builds rely on the production flags alone. */
#if !defined(__wasm__)
#pragma float_control(precise, on)
#endif
#pragma STDC FP_CONTRACT OFF
#pragma clang fp contract(off)
#elif defined(__GNUC__)
#pragma GCC optimize("fp-contract=off")
#endif

/* Error codes shared by the executor units; the public API (ampk.h) uses the same values. */
#ifndef AMPK_ERR_CODES_DEFINED
#define AMPK_ERR_CODES_DEFINED 1
enum {
    AMPK_OK = 0,
    AMPK_ERR_ARG = 1,
    AMPK_ERR_FORMAT = 2,
    AMPK_ERR_MEMORY = 3,
    AMPK_ERR_UNSUPPORTED = 4,
    AMPK_ERR_NONFINITE = 5,
    AMPK_ERR_RANGE = 6,
    AMPK_ERR_MAP = 7,
    AMPK_ERR_BACKEND = 8,
    AMPK_ERR_MASKED = 9
};
#endif

/* Bytes of one A8_32 activation block: f16 d, i16 s (the exact quant sum), i8 q[32]. */
#define AMPK_A8_32_BYTES 36u
/* Bytes of one A8_256 activation block: f32 d, i16 bsum[8], i8 q[256] (Appendix A.9). */
#define AMPK_A8_256_BYTES 276u
/* Bytes of one Q8_0 weight block: f16 d, i8 q[32]. */
#define AMPK_Q8_0_BYTES 34u
/* Bytes of one Q4_0 weight block: f16 d, u8 qs[16]. */
#define AMPK_Q4_0_BYTES 18u
/* Bytes of one Q4_K super-block (144 = 16-byte header + 128-byte quants, Appendix A.4). */
#define AMPK_Q4_K_BYTES 144u
#define AMPK_Q4_K_HDR_BYTES 16u
#define AMPK_Q4_K_Q_BYTES 128u
/* Bytes of one Q6_K super-block (210 = 192-byte quants + 18-byte header, Appendix A.4). */
#define AMPK_Q6_K_BYTES 210u
#define AMPK_Q6_K_HDR_BYTES 18u
#define AMPK_Q6_K_Q_BYTES 192u

/* A8_256 domain bit thresholds (Section 5.4): 2^64 (0x5F800000) and 2^-80 (0x17800000). */
#define AMPK_A8_256_MAX_BITS 0x5F800000u
#define AMPK_A8_256_MIN_BITS 0x17800000u

static inline uint32_t ampk_f32_bits(float f) {
    uint32_t u;
    AMPK_MEMCPY(&u, &f, 4);
    return u;
}

static inline float ampk_bits_f32(uint32_t u) {
    float f;
    AMPK_MEMCPY(&f, &u, 4);
    return f;
}

static inline uint16_t ampk_load_u16(const uint8_t *p) {
    return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
}

static inline void ampk_store_u16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)(v >> 8);
}

static inline uint32_t ampk_load_u32(const uint8_t *p) {
    return (uint32_t)ampk_load_u16(p) | ((uint32_t)ampk_load_u16(p + 2) << 16);
}

static inline void ampk_store_u32(uint8_t *p, uint32_t v) {
    ampk_store_u16(p, (uint16_t)(v & 0xFFFFu));
    ampk_store_u16(p + 2, (uint16_t)(v >> 16));
}

/* Decode Q4_K 6-bit scale and min for sub-block i in 0..7 from the 12-byte scales array (Section 5.3). */
static inline void ampk_q4_k_decode_sc_m(const uint8_t *scales, unsigned i, int32_t *sc, int32_t *m) {
    if (i < 4u) {
        *sc = (int32_t)(scales[i] & 63u);
        *m = (int32_t)(scales[i + 4u] & 63u);
    } else {
        *sc = (int32_t)((scales[i + 4u] & 15u) | ((scales[i - 4u] >> 6) << 4));
        *m = (int32_t)((scales[i + 4u] >> 4) | ((scales[i] >> 6) << 4));
    }
}

/* True for every finite binary32 value: an exponent-field test, valid in any FP environment. */
static inline int ampk_is_finite(float f) {
    return (ampk_f32_bits(f) & 0x7F800000u) != 0x7F800000u;
}

/* Exact binary16 to binary32 conversion (subnormals, infinities and NaN payloads included). */
static inline float ampk_f16_to_f32(uint16_t h) {
    uint32_t sign = (uint32_t)(h & 0x8000u) << 16;
    uint32_t e = (h >> 10) & 0x1Fu;
    uint32_t m = h & 0x3FFu;
    uint32_t bits;
    if (e == 0) {
        if (m == 0) {
            bits = sign;
        } else {
            /* Normalize the subnormal: shift until the hidden bit (bit 10) is set. */
            uint32_t s = 0;
            while ((m & 0x400u) == 0) {
                m <<= 1;
                s++;
            }
            bits = sign | ((113u - s) << 23) | ((m & 0x3FFu) << 13);
        }
    } else if (e == 31) {
        bits = sign | 0x7F800000u | (m << 13);
    } else {
        bits = sign | ((e + 112u) << 23) | (m << 13);
    }
    return ampk_bits_f32(bits);
}

/* The one integer round-to-nearest-even binary32 to binary16 routine of the contract (Section 5.2).
 * Values at or above 65520 in magnitude become infinity, and every NaN becomes the canonical quiet
 * NaN 0x7E00 (a NaN never reaches a successful result, Section 5.7). */
static inline uint16_t ampk_f32_to_f16(float f) {
    uint32_t x = ampk_f32_bits(f);
    uint16_t sign = (uint16_t)((x >> 16) & 0x8000u);
    uint32_t ax = x & 0x7FFFFFFFu;
    if (ax > 0x7F800000u) return 0x7E00u;
    if (ax == 0x7F800000u) return (uint16_t)(sign | 0x7C00u);
    if (ax >= 0x477FF000u) return (uint16_t)(sign | 0x7C00u);
    if (ax >= 0x38800000u) {
        uint32_t mant = ax & 0x7FFFFFu;
        uint32_t h = ((((ax >> 23) - 127u + 15u)) << 10) | (mant >> 13);
        uint32_t rem = mant & 0x1FFFu;
        if (rem > 0x1000u || (rem == 0x1000u && (h & 1u))) h += 1u;
        return (uint16_t)(sign | h);
    }
    if (ax < 0x33000000u) return sign;
    {
        uint32_t e = ax >> 23;
        uint32_t mant = (ax & 0x7FFFFFu) | 0x800000u;
        uint32_t shift = 126u - e;
        uint32_t h = mant >> shift;
        uint32_t rem = mant & ((1u << shift) - 1u);
        uint32_t half = 1u << (shift - 1u);
        if (rem > half || (rem == half && (h & 1u))) h += 1u;
        return (uint16_t)(sign | h);
    }
}

/* Round a finite binary32 value of magnitude below 2^22 to the nearest integer, ties to even,
 * with one add and one subtract of 1.5 * 2^23 (exact under round-to-nearest-even; without fast
 * math no compiler may reassociate the pair, and FLT_EVAL_METHOD is 0 on every AMPK target). */
static inline float ampk_rne_small(float v) {
    const float magic = 12582912.0f;
    float t = v + magic;
    return t - magic;
}

/* max with the contract's zero rule: the larger value, and +0 for any pair of zeros. */
static inline float ampk_fmax(float a, float b) {
    if (a > b) return a;
    if (b > a) return b;
    if (a == 0.0f) return 0.0f;
    return a;
}

/* min with the contract's zero rule: the smaller value, and -0 for any pair of zeros. */
static inline float ampk_fmin(float a, float b) {
    if (a < b) return a;
    if (b < a) return b;
    if (a == 0.0f) return -0.0f;
    return a;
}

/* relu: x when x > 0, and +0 otherwise. */
static inline float ampk_relu(float x) {
    return x > 0.0f ? x : 0.0f;
}

#endif /* AMPK_NUMERICS_H */
