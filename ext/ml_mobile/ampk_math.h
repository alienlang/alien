/* AMPK elementary math, bit-exact integer IEEE-754 binary32 sqrt, binary64 sampler exp and
 * Philox-4x32-10 PRNG (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.1, 5.2 and 7.7).
 * Every routine is a fixed sequence of integer, binary32 or binary64 operations with NO libm call
 * and NO inline assembly, so every CPU tier, optimization level and target produces identical bits. */
#ifndef AMPK_MATH_H
#define AMPK_MATH_H

#include <stdint.h>

#include "ampk_numerics.h"
#include "ampk_speech_abi.h"
#if defined(__aarch64__)
#include <arm_neon.h>
#include "ampk_neon_f16.h"
#elif defined(__wasm_simd128__)
#include <wasm_simd128.h>
#include "ampk_wasm_f16.h"
#endif

static inline uint64_t ampk_f64_bits(double d) {
    uint64_t u;
    AMPK_MEMCPY(&u, &d, 8);
    return u;
}

static inline double ampk_bits_f64(uint64_t u) {
    double d;
    AMPK_MEMCPY(&d, &u, 8);
    return d;
}

static inline int ampk_f64_is_finite(double d) {
    return (ampk_f64_bits(d) & 0x7FF0000000000000ull) != 0x7FF0000000000000ull;
}

/* Exact IEEE-754 binary32 square root (round-to-nearest-even, 0 ULP error across all 2^32 inputs,
 * zero libm calls, zero inline assembly). Preserves -0.0f and returns canonical qNaN for negative
 * or NaN inputs. */
static inline float ampk_sqrt_f32(float f) {
    uint32_t x = ampk_f32_bits(f);
    if (x == 0x00000000u || x == 0x80000000u) return f;
    if ((x & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if ((x & 0x80000000u) != 0u) return ampk_bits_f32(0x7FC00000u);
    if (x == 0x7F800000u) return f;
    int32_t e = (int32_t)((x >> 23) & 0xFFu) - 127;
    uint32_t m = x & 0x7FFFFFu;
    if (e == -127) {
        e = -126;
        while ((m & 0x800000u) == 0u) {
            m <<= 1;
            e--;
        }
    } else {
        m |= 0x800000u;
    }
    if ((e & 1) != 0) {
        m <<= 1;
        e--;
    }
    int32_t out_e = (e / 2) + 127;
    /* Compute exact 25-bit root q = floor(sqrt(m * 2^25)) plus sticky remainder bit.
     * Since m in [2^23, 2^25), m * 2^25 in [2^48, 2^50), so q in [2^24, 2^25):
     * top 24 bits are the rounded mantissa (with hidden bit at bit 24) and bit 0 is the half bit. */
    uint64_t rem = (uint64_t)m << 25;
    uint64_t q = 0u;
    for (int bit = 24; bit >= 0; bit--) {
        uint64_t step = (q << 1) | (1ull << bit);
        uint64_t trial = step << bit;
        if (rem >= trial) {
            rem -= trial;
            q |= (1ull << bit);
        }
    }
    uint32_t sig = (uint32_t)(q >> 1);
    uint32_t half = (uint32_t)(q & 1u);
    if (half != 0u && (rem != 0u || (sig & 1u) != 0u)) {
        sig++;
        if (sig == 0x1000000u) {
            sig >>= 1;
            out_e++;
        }
    }
    return ampk_bits_f32(((uint32_t)out_e << 23) | (sig & 0x7FFFFFu));
}

/* Scale a positive finite binary32 value p in [0.5, 2.0] by 2^k via exact IEEE-754 exponent
 * multiplication (handles full normal and subnormal range k in [-150, 128]). */
static inline float ampk_scale_pow2_f32(float p, int32_t k) {
    if (k > 127) {
        float s1 = ampk_bits_f32((uint32_t)(127 + 64) << 23);
        float s2 = ampk_bits_f32((uint32_t)(127 + (k - 64)) << 23);
        return (p * s1) * s2;
    }
    if (k < -126) {
        float s1 = ampk_bits_f32((uint32_t)(127 - 64) << 23);
        int32_t rem = k + 64;
        if (rem < -126) {
            float s2 = ampk_bits_f32((uint32_t)(127 - 64) << 23);
            int32_t rem2 = rem + 64;
            float s3 = ampk_bits_f32((uint32_t)(127 + rem2) << 23);
            return ((p * s1) * s2) * s3;
        }
        float s2 = ampk_bits_f32((uint32_t)(127 + rem) << 23);
        return (p * s1) * s2;
    }
    return p * ampk_bits_f32((uint32_t)(127 + k) << 23);
}

/* Binary32 exponential (Section 5.2): Cody-Waite range reduction and degree-6 minimax polynomial,
 * separate multiplies and adds, total over all binary32 inputs, exp(0.0f) == 1.0f exact. */
static inline float ampk_exp_f32(float x) {
    if ((ampk_f32_bits(x) & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (x == 0.0f) return 1.0f;
    if (x <= -103.972076f) return 0.0f;
    if (x >= 88.722839f) return ampk_bits_f32(0x7F800000u);
    const float inv_ln2 = 1.4426950216293335f;   /* 0x3FB8AA3B */
    const float ln2_hi = 0.693145751953125f;     /* 0x3F317200 (16 exact bits) */
    const float ln2_lo = 1.428606765330187e-6f;  /* 0x35BFBE8E */
    float kf = ampk_rne_small(x * inv_ln2);
    int32_t k = (int32_t)kf;
    float r = (x - kf * ln2_hi) - kf * ln2_lo;
    /* Degree-6 Horner polynomial for exp(r) on [-ln(2)/2, ln(2)/2]. */
    float p = 0.001388888922520f;           /* 1/720 */
    p = p * r + 0.008333333767951f;         /* 1/120 */
    p = p * r + 0.041666667908430f;         /* 1/24 */
    p = p * r + 0.166666671633720f;         /* 1/6 */
    p = p * r + 0.5f;                       /* 1/2 */
    p = p * r + 1.0f;
    p = p * r + 1.0f;
    return ampk_scale_pow2_f32(p, k);
}

/* Shifted exponential expdiff(a, b) for finite a <= b (Section 5.2). Returns exact +1.0f when
 * a == b and exact +0.0f when a - b overflows to -inf or lies below the exp underflow threshold. */
static inline float ampk_expdiff_f32(float a, float b) {
    if (a == b) return 1.0f;
    float d = a - b;
    if (!ampk_is_finite(d) || d <= -103.972076f) return 0.0f;
    return ampk_exp_f32(d);
}

/* Binary32 ReLU matching Section 5.2 (+0.0f for x <= 0 including -0.0f). */
static inline float ampk_relu_f32(float x) {
    return ampk_relu(x);
}

/* Exact binary32 natural logarithm matching ext/ml_mobile/ampk_speech_abi.h and
 * lib/ml_mobile/ref_speech.aln bit-for-bit (zero libm, zero FMA, handles subnormals).
 * Returns -inf for +0/-0, +inf for +inf, canonical 0x7FC00000u qNaN for < 0 or NaN. */
static inline float ampk_log_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) == 0u) return ampk_bits_f32(0xFF800000u);
    if ((ux & 0x80000000u) != 0u || ux > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (ux == 0x7F800000u) return ampk_bits_f32(0x7F800000u);
    int32_t e = (int32_t)((ux >> 23) & 0xFFu) - 127;
    uint32_t m = ux & 0x7FFFFFu;
    if (e == -127) {
        e = -126;
        while ((m & 0x800000u) == 0u) {
            m <<= 1;
            e--;
        }
    } else {
        m |= 0x800000u;
    }
    float f;
    if (m >= AMPK_LOG_SQRT2_MANT) {
        e++;
        f = ampk_bits_f32((126u << 23) | (m & 0x7FFFFFu));
    } else {
        f = ampk_bits_f32((127u << 23) | (m & 0x7FFFFFu));
    }
    float t = (f - 1.0f) / (f + 1.0f);
    float t2 = t * t;
    float c9 = ampk_bits_f32(AMPK_LOG_C9_BITS);
    float c7 = ampk_bits_f32(AMPK_LOG_C7_BITS);
    float c5 = ampk_bits_f32(AMPK_LOG_C5_BITS);
    float c3 = ampk_bits_f32(AMPK_LOG_C3_BITS);
    float poly = 1.0f + t2 * (c3 + t2 * (c5 + t2 * (c7 + t2 * c9)));
    float ln_f = (2.0f * t) * poly;
    float ef = (float)e;
    float ln2_hi = ampk_bits_f32(AMPK_LOG_LN2_HI_BITS);
    float ln2_lo = ampk_bits_f32(AMPK_LOG_LN2_LO_BITS);
    return ((ef * ln2_hi) + ln_f) + (ef * ln2_lo);
}

/* Exact binary32 base-10 logarithm: ln(x) * log10(e), canonical special-value handling. */
static inline float ampk_log10_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) == 0u) return ampk_bits_f32(0xFF800000u);
    if ((ux & 0x80000000u) != 0u || ux > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (ux == 0x7F800000u) return ampk_bits_f32(0x7F800000u);
    return ampk_log_f32(x) * ampk_bits_f32(AMPK_LOG10_E_BITS);
}

/* Binary32 sigmoid: total over all binary32 inputs, overflow-free for negative inputs. */
static inline float ampk_sigmoid_f32(float x) {
    if ((ampk_f32_bits(x) & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    if (x >= 0.0f) {
        float e = ampk_exp_f32(-x);
        return 1.0f / (1.0f + e);
    } else {
        float e = ampk_exp_f32(x);
        return e / (1.0f + e);
    }
}

/* Binary32 SiLU: x * sigmoid(x). */
static inline float ampk_silu_f32(float x) {
    return x * ampk_sigmoid_f32(x);
}

/* Binary32 tanh: total over all binary32 inputs via 1 - 2 / (exp(2|x|) + 1). */
static inline float ampk_tanh_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float ax = ampk_bits_f32(ux & 0x7FFFFFFFu);
    if (ax >= 9.0109138f) return (ux & 0x80000000u) ? -1.0f : 1.0f;
    if (ax == 0.0f) return x;
    float e2 = ampk_exp_f32(-2.0f * ax);
    float r = (1.0f - e2) / (1.0f + e2);
    return (ux & 0x80000000u) ? -r : r;
}

/* Binary32 erf (Abramowitz & Stegun 7.1.26 rational polynomial, max error 1.5e-7, total over f32). */
static inline float ampk_erf_f32(float x) {
    uint32_t ux = ampk_f32_bits(x);
    if ((ux & 0x7FFFFFFFu) > 0x7F800000u) return ampk_bits_f32(0x7FC00000u);
    float ax = ampk_bits_f32(ux & 0x7FFFFFFFu);
    if (ax >= 4.0f) return (ux & 0x80000000u) ? -1.0f : 1.0f;
    float t = 1.0f / (1.0f + 0.3275911f * ax);
    float p = 1.061405429f;
    p = p * t - 1.453152027f;
    p = p * t + 1.421413741f;
    p = p * t - 0.284496736f;
    p = p * t + 0.254829592f;
    float y = 1.0f - (p * t) * ampk_exp_f32(-(ax * ax));
    return (ux & 0x80000000u) ? -y : y;
}

/* Binary32 GELU variants (Section 6.1): 0 = erf, 1 = tanh, 2 = quick. */
static inline float ampk_gelu_f32(float x, uint32_t variant) {
    if (variant == 1u) {
        const float k = 0.7978845608f; /* sqrt(2/pi) */
        float x3 = (x * x) * x;
        return 0.5f * x * (1.0f + ampk_tanh_f32(k * (x + 0.044715f * x3)));
    }
    if (variant == 2u) {
        return x * ampk_sigmoid_f32(1.702f * x);
    }
    const float inv_sqrt2 = 0.7071067811865475f;
    return 0.5f * x * (1.0f + ampk_erf_f32(x * inv_sqrt2));
}

/* Scale a positive binary64 value p in [0.5, 2.0] by 2^k (handles normal and subnormal k in [-1074, 1024]). */
static inline double ampk_scale_pow2_f64(double p, int32_t k) {
    if (k > 1023) {
        double s1 = ampk_bits_f64((uint64_t)(1023 + 512) << 52);
        double s2 = ampk_bits_f64((uint64_t)(1023 + (k - 512)) << 52);
        return (p * s1) * s2;
    }
    if (k < -1022) {
        double s1 = ampk_bits_f64((uint64_t)(1023 - 512) << 52);
        int32_t rem = k + 512;
        if (rem < -1022) {
            double s2 = ampk_bits_f64((uint64_t)(1023 - 512) << 52);
            int32_t rem2 = rem + 512;
            double s3 = ampk_bits_f64((uint64_t)(1023 + rem2) << 52);
            return ((p * s1) * s2) * s3;
        }
        double s2 = ampk_bits_f64((uint64_t)(1023 + rem) << 52);
        return (p * s1) * s2;
    }
    return p * ampk_bits_f64((uint64_t)(1023 + k) << 52);
}

/* Round finite binary64 value of magnitude < 2^51 to nearest integer, ties to even. */
static inline double ampk_rne_f64(double v) {
    const double magic = 6755399441055744.0; /* 1.5 * 2^52 */
    double t = v + magic;
    return t - magic;
}

/* Binary64 exponential for the sampler (Section 7.7), mirrored bit-for-bit in lib/ml_mobile/ref_sample.aln:
 * Cody-Waite range reduction + degree-11 Horner Taylor/minimax polynomial on [-ln(2)/2, ln(2)/2].
 * Maps -inf and x <= -745.1332191019412 to exact +0.0, x == 0.0 to exact 1.0, and x >= 709.782712893384 to +inf. */
static inline double ampk_exp_f64(double x) {
    if ((ampk_f64_bits(x) & 0x7FFFFFFFFFFFFFFFull) > 0x7FF0000000000000ull)
        return ampk_bits_f64(0x7FF8000000000000ull);
    if (x == 0.0) return 1.0;
    if (x <= -745.1332191019412) return 0.0;
    if (x >= 709.782712893384) return ampk_bits_f64(0x7FF0000000000000ull);
    const double inv_ln2 = 1.44269504088896340736;
    const double ln2_hi = 0.69314718036912381649;  /* exact 32 bits (0x3FE62E42FEE00000) */
    const double ln2_lo = 1.90821492927058770002e-10;
    double kf = ampk_rne_f64(x * inv_ln2);
    int32_t k = (int32_t)kf;
    double r = (x - kf * ln2_hi) - kf * ln2_lo;
    double p = 1.6059043836821614599e-10;          /* 1/13! */
    p = p * r + 2.0876756987868098979e-9;          /* 1/12! */
    p = p * r + 2.5052108385441718775e-8;          /* 1/11! */
    p = p * r + 2.7557319223985890653e-7;          /* 1/10! */
    p = p * r + 2.7557319223985890653e-6;          /* 1/9! */
    p = p * r + 2.4801587301587301587e-5;          /* 1/8! */
    p = p * r + 1.9841269841269841270e-4;          /* 1/7! */
    p = p * r + 1.3888888888888888889e-3;          /* 1/6! */
    p = p * r + 8.3333333333333333333e-3;          /* 1/5! */
    p = p * r + 4.1666666666666666667e-2;          /* 1/4! */
    p = p * r + 1.6666666666666666667e-1;          /* 1/3! */
    p = p * r + 0.5;                               /* 1/2! */
    p = p * r + 1.0;
    p = p * r + 1.0;
    return ampk_scale_pow2_f64(p, k);
}

/* Salmon et al. SC11 Philox-4x32-10 matching lib/ml/philox.aln bit for bit (Section 7.7). */
static inline void ampk_philox4x32_10(uint32_t c0, uint32_t c1, uint32_t c2, uint32_t c3,
                                      uint32_t k0, uint32_t k1, uint32_t out[4]) {
    for (int r = 0; r < 10; r++) {
        uint64_t p0 = (uint64_t)0xD2511F53u * (uint64_t)c0;
        uint64_t p1 = (uint64_t)0xCD9E8D57u * (uint64_t)c2;
        uint32_t lo0 = (uint32_t)p0;
        uint32_t hi0 = (uint32_t)(p0 >> 32);
        uint32_t lo1 = (uint32_t)p1;
        uint32_t hi1 = (uint32_t)(p1 >> 32);
        c0 = (hi1 ^ c1) ^ k0;
        c1 = lo1;
        c2 = (hi0 ^ c3) ^ k1;
        c3 = lo0;
        k0 += 0x9E3779B9u;
        k1 += 0xBB67AE85u;
    }
    out[0] = c0;
    out[1] = c1;
    out[2] = c2;
    out[3] = c3;
}

/* Eight-partial dot product of binary16 weights widened exactly to binary32 with binary32 activations
 * (Section 5.5). Precondition on AArch64: caller runs inside ampk_fenv_call (FPCR == 0) for fcvtl. */
static inline float ampk_dot_f16_f32(const uint8_t *w_f16, const float *x, size_t n) {
#if defined(__aarch64__)
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = vdupq_n_f32(0.0f);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        uint16_t tmp[8];
        AMPK_MEMCPY(tmp, w_f16 + 2u * e, 16);
        uint16x8_t h8 = vld1q_u16(tmp);
        float32x4_t w0 = vcvt_f32_f16(vreinterpret_f16_u16(vget_low_u16(h8)));
        float32x4_t w1 = vcvt_high_f32_f16(vreinterpretq_f16_u16(h8));
        p03 = vaddq_f32(p03, vmulq_f32(w0, vld1q_f32(x + e)));
        p47 = vaddq_f32(p47, vmulq_f32(w1, vld1q_f32(x + e + 4u)));
    }
    float p[8];
    vst1q_f32(p, p03);
    vst1q_f32(p + 4, p47);
    for (; e < n; e++) {
        float wv = ampk_neon_f16_to_f32(ampk_load_u16(w_f16 + 2u * e));
        p[e & 7u] += wv * x[e];
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#elif defined(__wasm_simd128__)
    v128_t p03 = wasm_f32x4_splat(0.0f), p47 = wasm_f32x4_splat(0.0f);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        v128_t w0, w1;
        ampk_wasm_f16x8_to_f32x4x2(w_f16 + 2u * e, &w0, &w1);
        p03 = wasm_f32x4_add(p03, wasm_f32x4_mul(w0, wasm_v128_load(x + e)));
        p47 = wasm_f32x4_add(p47, wasm_f32x4_mul(w1, wasm_v128_load(x + e + 4u)));
    }
    float p[8];
    wasm_v128_store(p, p03);
    wasm_v128_store(p + 4, p47);
    for (; e < n; e++) {
        float wv = ampk_f16_to_f32(ampk_load_u16(w_f16 + 2u * e));
        p[e & 7u] += wv * x[e];
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#else
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    for (size_t e = 0; e < n; e++) {
        float wv = ampk_f16_to_f32(ampk_load_u16(w_f16 + 2u * e));
        p[e & 7u] += wv * x[e];
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#endif
}

/* Eight-partial sum of squares of binary32 elements (Section 5.5). */
static inline float ampk_sum_sq_f32(const float *x, size_t n) {
#if defined(__aarch64__)
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = vdupq_n_f32(0.0f);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        float32x4_t v0 = vld1q_f32(x + e);
        float32x4_t v1 = vld1q_f32(x + e + 4u);
        p03 = vaddq_f32(p03, vmulq_f32(v0, v0));
        p47 = vaddq_f32(p47, vmulq_f32(v1, v1));
    }
    float p[8];
    vst1q_f32(p, p03);
    vst1q_f32(p + 4, p47);
    for (; e < n; e++) p[e & 7u] += x[e] * x[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#elif defined(__wasm_simd128__)
    v128_t p03 = wasm_f32x4_splat(0.0f), p47 = wasm_f32x4_splat(0.0f);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        v128_t v0 = wasm_v128_load(x + e);
        v128_t v1 = wasm_v128_load(x + e + 4u);
        p03 = wasm_f32x4_add(p03, wasm_f32x4_mul(v0, v0));
        p47 = wasm_f32x4_add(p47, wasm_f32x4_mul(v1, v1));
    }
    float p[8];
    wasm_v128_store(p, p03);
    wasm_v128_store(p + 4, p47);
    for (; e < n; e++) p[e & 7u] += x[e] * x[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#else
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    for (size_t e = 0; e < n; e++) {
        p[e & 7u] += x[e] * x[e];
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#endif
}

/* Eight-partial sum of binary32 elements (Section 5.5). */
static inline float ampk_sum_f32(const float *x, size_t n) {
#if defined(__aarch64__)
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = vdupq_n_f32(0.0f);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        p03 = vaddq_f32(p03, vld1q_f32(x + e));
        p47 = vaddq_f32(p47, vld1q_f32(x + e + 4u));
    }
    float p[8];
    vst1q_f32(p, p03);
    vst1q_f32(p + 4, p47);
    for (; e < n; e++) p[e & 7u] += x[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#elif defined(__wasm_simd128__)
    v128_t p03 = wasm_f32x4_splat(0.0f), p47 = wasm_f32x4_splat(0.0f);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        p03 = wasm_f32x4_add(p03, wasm_v128_load(x + e));
        p47 = wasm_f32x4_add(p47, wasm_v128_load(x + e + 4u));
    }
    float p[8];
    wasm_v128_store(p, p03);
    wasm_v128_store(p + 4, p47);
    for (; e < n; e++) p[e & 7u] += x[e];
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#else
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    for (size_t e = 0; e < n; e++) {
        p[e & 7u] += x[e];
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#endif
}

/* Eight-partial sum of squared differences sum((x[e] - mean)^2) (Section 5.5, LayerNorm). */
static inline float ampk_sum_sq_diff_f32(const float *x, float mean, size_t n) {
#if defined(__aarch64__)
    float32x4_t p03 = vdupq_n_f32(0.0f), p47 = vdupq_n_f32(0.0f);
    float32x4_t vm = vdupq_n_f32(mean);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        float32x4_t d0 = vsubq_f32(vld1q_f32(x + e), vm);
        float32x4_t d1 = vsubq_f32(vld1q_f32(x + e + 4u), vm);
        p03 = vaddq_f32(p03, vmulq_f32(d0, d0));
        p47 = vaddq_f32(p47, vmulq_f32(d1, d1));
    }
    float p[8];
    vst1q_f32(p, p03);
    vst1q_f32(p + 4, p47);
    for (; e < n; e++) {
        float d = x[e] - mean;
        p[e & 7u] += d * d;
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#elif defined(__wasm_simd128__)
    v128_t p03 = wasm_f32x4_splat(0.0f), p47 = wasm_f32x4_splat(0.0f);
    v128_t vm = wasm_f32x4_splat(mean);
    size_t e = 0;
    for (; e + 8u <= n; e += 8u) {
        v128_t d0 = wasm_f32x4_sub(wasm_v128_load(x + e), vm);
        v128_t d1 = wasm_f32x4_sub(wasm_v128_load(x + e + 4u), vm);
        p03 = wasm_f32x4_add(p03, wasm_f32x4_mul(d0, d0));
        p47 = wasm_f32x4_add(p47, wasm_f32x4_mul(d1, d1));
    }
    float p[8];
    wasm_v128_store(p, p03);
    wasm_v128_store(p + 4, p47);
    for (; e < n; e++) {
        float d = x[e] - mean;
        p[e & 7u] += d * d;
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#else
    float p[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
    for (size_t e = 0; e < n; e++) {
        float d = x[e] - mean;
        p[e & 7u] += d * d;
    }
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
#endif
}

/* Online-softmax tile rescale O[d] = O[d] * a + ot[d] * b (separate multiplies + add, zero FMA). */
static inline void ampk_attn_rescale_f32(float *o, const float *ot, float a, float b, uint32_t hd) {
#if defined(__aarch64__)
    uint32_t d = 0u;
    for (; d + 4u <= hd; d += 4u) {
        float32x4_t t0 = vmulq_n_f32(vld1q_f32(o + d), a);
        float32x4_t t1 = vmulq_n_f32(vld1q_f32(ot + d), b);
        vst1q_f32(o + d, vaddq_f32(t0, t1));
    }
    for (; d < hd; d++) o[d] = o[d] * a + ot[d] * b;
#elif defined(__wasm_simd128__)
    v128_t va = wasm_f32x4_splat(a), vb = wasm_f32x4_splat(b);
    uint32_t d = 0u;
    for (; d + 4u <= hd; d += 4u) {
        v128_t t0 = wasm_f32x4_mul(wasm_v128_load(o + d), va);
        v128_t t1 = wasm_f32x4_mul(wasm_v128_load(ot + d), vb);
        wasm_v128_store(o + d, wasm_f32x4_add(t0, t1));
    }
    for (; d < hd; d++) o[d] = o[d] * a + ot[d] * b;
#else
    for (uint32_t d = 0u; d < hd; d++) o[d] = o[d] * a + ot[d] * b;
#endif
}

#endif /* AMPK_MATH_H */
