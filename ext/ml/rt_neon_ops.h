#ifndef ALIEN_ML_RT_NEON_OPS_H
#define ALIEN_ML_RT_NEON_OPS_H

/* -------------------------------------------------------------------------
 * AArch64 NEON + optional ARMv8.2-A DotProd (SDOT) ML inference and training
 * kernels for Alien-ML, with exact C11 scalar fallbacks on non-AArch64 hosts.
 *
 * Kernels provided:
 *   - FP32 GEMM (packed B panel + 8x4 / 4x4 / 2x4 / 1x4 NEON microkernels)
 *   - FP32 GEMV (both row-major B[K, N] and transposed W[N, K] decode layouts)
 *   - Q8_0 dequant-GEMV and GEMM (int8_t W[N, K] + float scales[N], FP64
 *     overflow recovery matching rt_ops.h)
 *   - Q8_0 SDOT (int8 x int8 -> int32 via vdotq_s32 on __ARM_FEATURE_DOTPROD,
 *     exact vmull_s8+vpadalq_s16 on baseline ARMv8-A, bit-identical scalar
 *     fallback on non-AArch64)
 *   - Q4_G32 (and general group_size % 32 == 0) dequant-GEMV, GEMM, and SDOT
 *     (packed nibble layout: low nibble = even index, high nibble = odd index,
 *     bias -8, matching rt_ops.h bit-for-bit)
 *   - RMSNorm and LayerNorm (FP64-widened reductions matching rt_cpu_fused_verbs.h)
 *   - Softmax (NaN-propagating max, Cody-Waite exp, FP64 denominator sum)
 *   - SiLU, SwiGLU (silu(gate) * up), GELU (erf-form), GELU-tanh
 *   - RoPE (NeoX half-split forward/backward and interleaved pair layout)
 *   - PagedAttention primitives (dot, dot4, scale, weighted-sum, full head
 *     with online softmax and FP64 non-finite recovery)
 *
 * All kernels handle arbitrary M, N, K, D >= 0 (including odd tails 0..65),
 * perform zero out-of-bounds reads or writes, and compile cleanly under
 * -std=c11 -Wall -Wextra -Werror -ffp-contract=off -fno-fast-math.
 * ------------------------------------------------------------------------- */

#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#if defined(__aarch64__)
#include <arm_neon.h>
#if defined(__linux__)
#include <sys/auxv.h>
#ifndef HWCAP_ASIMDDP
#define HWCAP_ASIMDDP (1UL << 20)
#endif
#elif defined(__APPLE__)
#include <sys/sysctl.h>
#endif
#endif

/* -------------------------------------------------------------------------
 * 0. Capability probe & portable IEEE-754 bit helpers
 * ------------------------------------------------------------------------- */

static inline bool rt_neon_has_dotprod(void) {
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
    return true;
#elif defined(__aarch64__) && defined(__linux__)
    return (getauxval(AT_HWCAP) & HWCAP_ASIMDDP) != 0;
#elif defined(__aarch64__) && defined(__APPLE__)
    int val = 0;
    size_t sz = sizeof(val);
    if (sysctlbyname("hw.optional.arm.FEAT_DotProd", &val, &sz, NULL, 0) == 0) {
        return val != 0;
    }
    return false;
#else
    return false;
#endif
}

static inline uint32_t rt_neon_f32_bits(float x) {
    uint32_t u = 0;
    memcpy(&u, &x, sizeof(u));
    return u;
}

static inline float rt_neon_bits_f32(uint32_t u) {
    float x = 0.0f;
    memcpy(&x, &u, sizeof(x));
    return x;
}

static inline int32_t rt_neon_rne_i32(float x) {
    /* Round half to even from the IEEE-754 bits, exactly like rt_rne_i32 in rt_ops.h: NaN and +-Inf
     * give 0, finite values saturate, and fesetround never changes the result (rintf would honor the
     * current mode, and converting a NaN or out-of-range float to int32 is undefined behavior). */
    uint32_t u = rt_neon_f32_bits(x);
    uint32_t sign = u >> 31;
    uint32_t exp = (u >> 23) & 0xFFu;
    uint32_t frac = u & 0x7FFFFFu;
    if (exp == 0xFFu) return 0;
    int32_t e = (int32_t)exp - 127;
    if (e < -1) return 0;
    if (e == -1) {
        if (frac == 0u) return 0;
        return sign ? -1 : 1;
    }
    if (e >= 31) return sign ? INT32_MIN : INT32_MAX;
    if (e >= 23) {
        uint32_t mag = (0x800000u | frac) << (uint32_t)(e - 23);
        return sign ? -(int32_t)mag : (int32_t)mag;
    }
    uint32_t sig = 0x800000u | frac;
    uint32_t shift = (uint32_t)(23 - e);
    uint32_t ipart = sig >> shift;
    uint32_t rem = sig & ((1u << shift) - 1u);
    uint32_t half = 1u << (shift - 1u);
    if (rem > half || (rem == half && (ipart & 1u) != 0u)) ipart++;
    return sign ? -(int32_t)ipart : (int32_t)ipart;
}

static inline float rt_neon_sigmoid_scalar_f32(float x) {
    if (isnan(x)) return x;
    if (x >= 0.0f) {
        float e = expf(-x);
        return 1.0f / (1.0f + e);
    } else {
        float e = expf(x);
        return e / (1.0f + e);
    }
}

static inline float rt_neon_silu_scalar_f32(float x) {
    uint32_t u = rt_neon_f32_bits(x);
    uint32_t ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) return x;
    if (ax == 0x7f800000u) return (u >> 31) ? 0.0f : x;
    return x * rt_neon_sigmoid_scalar_f32(x);
}

static inline float rt_neon_gelu_scalar_f32(float x) {
    static const float INV_SQRT2_F = 0.7071067811865475f;
    uint32_t u = rt_neon_f32_bits(x);
    uint32_t ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) return x;
    if (ax == 0x7f800000u) return (u >> 31) ? 0.0f : x;
    return ((u >> 31) && ax > 0x40000000u)
               ? (0.5f * x * erfcf(-x * INV_SQRT2_F))
               : (0.5f * x * (1.0f + erff(x * INV_SQRT2_F)));
}

static inline float rt_neon_gelu_tanh_scalar_f32(float x) {
    static const float SQRT_2_OVER_PI = 0.7978845608028654f;
    static const float COEFF = 0.044715f;
    uint32_t u = rt_neon_f32_bits(x);
    uint32_t ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) return x;
    if (ax == 0x7f800000u) return (u >> 31) ? 0.0f : x;
    double xd = (double)x;
    double inner = (double)SQRT_2_OVER_PI * (xd + (double)COEFF * xd * xd * xd);
    return (float)(0.5 * xd * (1.0 + tanh(inner)));
}

/* -------------------------------------------------------------------------
 * 1. NEON vector math primitives (AArch64)
 * ------------------------------------------------------------------------- */

#if defined(__aarch64__)

/* Fast 4-lane NEON expf (~2.7 ULP max error) for finite |x| <= 87.0f.
 * Callers guard out-of-range / NaN / Inf lanes with scalar expf. */
static inline float32x4_t rt_neon_exp_poly_f32x4(float32x4_t x) {
    const float32x4_t inv_ln2 = vdupq_n_f32(1.44269504088896341f);
    const float32x4_t ln2_hi  = vdupq_n_f32(0.693359375f);
    const float32x4_t ln2_lo  = vdupq_n_f32(-2.12194440e-4f);
    float32x4_t fx = vrndnq_f32(vmulq_f32(x, inv_ln2));
    float32x4_t r = vsubq_f32(x, vmulq_f32(fx, ln2_hi));
    r = vsubq_f32(r, vmulq_f32(fx, ln2_lo));
    float32x4_t p = vdupq_n_f32(1.3888889e-3f);
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(8.3333338e-3f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(4.1666668e-2f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(1.6666667e-1f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(5.0000000e-1f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(1.0f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(1.0f));
    int32x4_t ki = vcvtq_s32_f32(fx);
    int32x4_t pow2i = vshlq_n_s32(vaddq_s32(ki, vdupq_n_s32(127)), 23);
    return vmulq_f32(p, vreinterpretq_f32_s32(pow2i));
}

/* True if any lane has |x| > lim or is NaN (bitwise compare avoids FE_INVALID). */
static inline bool rt_neon_any_out_of_range_f32x4(float32x4_t vx, float lim) {
    uint32x4_t abits = vandq_u32(vreinterpretq_u32_f32(vx), vdupq_n_u32(0x7fffffffu));
    uint32x4_t lbits = vdupq_n_u32(rt_neon_f32_bits(lim));
    uint32x4_t oor = vcgtq_u32(abits, lbits);
    return vmaxvq_u32(oor) != 0u;
}

static inline float32x4_t rt_neon_exp_safe_f32x4(float32x4_t vx) {
    if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vx, 87.0f), 1)) {
        return rt_neon_exp_poly_f32x4(vx);
    }
    float tmp[4];
    vst1q_f32(tmp, vx);
    for (int i = 0; i < 4; ++i) tmp[i] = expf(tmp[i]);
    return vld1q_f32(tmp);
}

static inline float32x4_t rt_neon_sigmoid_poly_f32x4(float32x4_t vx) {
    const float32x4_t vone = vdupq_n_f32(1.0f);
    const float32x4_t vzero = vdupq_n_f32(0.0f);
    float32x4_t ax = vabsq_f32(vx);
    float32x4_t e = rt_neon_exp_poly_f32x4(vnegq_f32(ax));
    float32x4_t inv = vdivq_f32(vone, vaddq_f32(vone, e));
    uint32x4_t neg = vcltq_f32(vx, vzero);
    return vbslq_f32(neg, vmulq_f32(e, inv), inv);
}

static inline float32x4_t rt_neon_gelu_poly_f32x4(float32x4_t vx) {
    const float32x4_t vone = vdupq_n_f32(1.0f);
    const float32x4_t vtwo = vdupq_n_f32(2.0f);
    const float32x4_t vzero = vdupq_n_f32(0.0f);
    float32x4_t ax = vabsq_f32(vx);
    float32x4_t y = vmulq_f32(ax, vdupq_n_f32(0.7071067811865475f));
    float32x4_t t = vdivq_f32(vone, vaddq_f32(vone, vmulq_f32(vdupq_n_f32(0.3275911f), y)));
    float32x4_t poly = vaddq_f32(vmulq_f32(vdupq_n_f32(1.061405429f), t), vdupq_n_f32(-1.453152027f));
    poly = vaddq_f32(vmulq_f32(poly, t), vdupq_n_f32(1.421413741f));
    poly = vaddq_f32(vmulq_f32(poly, t), vdupq_n_f32(-0.284496736f));
    poly = vaddq_f32(vmulq_f32(poly, t), vdupq_n_f32(0.254829592f));
    poly = vmulq_f32(poly, t);
    float32x4_t erfc_y = vmulq_f32(poly, rt_neon_exp_poly_f32x4(vnegq_f32(vmulq_f32(y, y))));
    uint32x4_t neg = vcltq_f32(vx, vzero);
    float32x4_t factor = vbslq_f32(neg, erfc_y, vsubq_f32(vtwo, erfc_y));
    return vmulq_f32(vmulq_f32(vdupq_n_f32(0.5f), vx), factor);
}

static inline float32x4_t rt_neon_tanh_poly_f32x4(float32x4_t vx) {
    const float32x4_t vone = vdupq_n_f32(1.0f);
    uint32x4_t vxi = vreinterpretq_u32_f32(vx);
    float32x4_t ax = vabsq_f32(vx);
    float32x4_t e = rt_neon_exp_poly_f32x4(vmulq_f32(vdupq_n_f32(-2.0f), ax));
    float32x4_t t = vdivq_f32(vsubq_f32(vone, e), vaddq_f32(vone, e));
    uint32x4_t sign = vandq_u32(vxi, vdupq_n_u32(0x80000000u));
    float32x4_t res = vreinterpretq_f32_u32(vorrq_u32(vreinterpretq_u32_f32(t), sign));
    uint32x4_t sm = vcltq_f32(ax, vdupq_n_f32(0.0625f));
    if (__builtin_expect(vmaxvq_u32(sm) != 0u, 0)) {
        float32x4_t x2 = vmulq_f32(vx, vx);
        float32x4_t q = vsubq_f32(vdupq_n_f32(2.0f / 15.0f),
                                  vmulq_f32(x2, vdupq_n_f32(17.0f / 315.0f)));
        q = vaddq_f32(vdupq_n_f32(-1.0f / 3.0f), vmulq_f32(x2, q));
        q = vaddq_f32(vone, vmulq_f32(x2, q));
        res = vbslq_f32(sm, vmulq_f32(vx, q), res);
    }
    return res;
}

#endif /* defined(__aarch64__) */

/* -------------------------------------------------------------------------
 * 2. Wide FP64 reductions over FP32 arrays & basic FP32 dot product
 * ------------------------------------------------------------------------- */

static inline double rt_neon_sum_f64_from_f32(const float *x, int64_t n) {
    double acc = 0.0;
    int64_t i = 0;
#if defined(__aarch64__)
    float64x2_t v0 = vdupq_n_f64(0.0);
    float64x2_t v1 = vdupq_n_f64(0.0);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        v0 = vaddq_f64(v0, vcvt_f64_f32(vget_low_f32(vx)));
        v1 = vaddq_f64(v1, vcvt_f64_f32(vget_high_f32(vx)));
    }
    acc = vaddvq_f64(vaddq_f64(v0, v1));
#endif
    for (; i < n; ++i) acc += (double)x[i];
    return acc;
}

static inline double rt_neon_sumsq_f64_from_f32(const float *x, int64_t n) {
    double acc = 0.0;
    int64_t i = 0;
#if defined(__aarch64__)
    float64x2_t v0 = vdupq_n_f64(0.0);
    float64x2_t v1 = vdupq_n_f64(0.0);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        float64x2_t d0 = vcvt_f64_f32(vget_low_f32(vx));
        float64x2_t d1 = vcvt_f64_f32(vget_high_f32(vx));
        v0 = vfmaq_f64(v0, d0, d0);
        v1 = vfmaq_f64(v1, d1, d1);
    }
    acc = vaddvq_f64(vaddq_f64(v0, v1));
#endif
    for (; i < n; ++i) {
        double d = (double)x[i];
        acc += d * d;
    }
    return acc;
}

static inline double rt_neon_csumsq_f64_from_f32(const float *x, int64_t n, double mean) {
    double acc = 0.0;
    int64_t i = 0;
#if defined(__aarch64__)
    float64x2_t vmean = vdupq_n_f64(mean);
    float64x2_t v0 = vdupq_n_f64(0.0);
    float64x2_t v1 = vdupq_n_f64(0.0);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        float64x2_t d0 = vsubq_f64(vcvt_f64_f32(vget_low_f32(vx)), vmean);
        float64x2_t d1 = vsubq_f64(vcvt_f64_f32(vget_high_f32(vx)), vmean);
        v0 = vfmaq_f64(v0, d0, d0);
        v1 = vfmaq_f64(v1, d1, d1);
    }
    acc = vaddvq_f64(vaddq_f64(v0, v1));
#endif
    for (; i < n; ++i) {
        double d = (double)x[i] - mean;
        acc += d * d;
    }
    return acc;
}

static inline float rt_neon_fdot_f32(const float *a, const float *b, int64_t n) {
    int64_t i = 0;
    float acc = 0.0f;
#if defined(__aarch64__)
    float32x4_t s0 = vdupq_n_f32(0.0f);
    float32x4_t s1 = vdupq_n_f32(0.0f);
    float32x4_t s2 = vdupq_n_f32(0.0f);
    float32x4_t s3 = vdupq_n_f32(0.0f);
    for (; i + 16 <= n; i += 16) {
        s0 = vfmaq_f32(s0, vld1q_f32(a + i + 0),  vld1q_f32(b + i + 0));
        s1 = vfmaq_f32(s1, vld1q_f32(a + i + 4),  vld1q_f32(b + i + 4));
        s2 = vfmaq_f32(s2, vld1q_f32(a + i + 8),  vld1q_f32(b + i + 8));
        s3 = vfmaq_f32(s3, vld1q_f32(a + i + 12), vld1q_f32(b + i + 12));
    }
    s0 = vaddq_f32(vaddq_f32(s0, s1), vaddq_f32(s2, s3));
    for (; i + 4 <= n; i += 4) {
        s0 = vfmaq_f32(s0, vld1q_f32(a + i), vld1q_f32(b + i));
    }
    acc = vaddvq_f32(s0);
#endif
    for (; i < n; ++i) acc = fmaf(a[i], b[i], acc);
    return acc;
}

/* -------------------------------------------------------------------------
 * 3. FP32 GEMV and GEMM (8x4 and 4x4 NEON microkernels + packed B panels)
 * ------------------------------------------------------------------------- */

/* Row-major FP32 GEMV over column slice [n0, n1):
 *   trans_b == false: C[n] = sum_k A[k] * B[k * N + n]
 *   trans_b == true:  C[n] = sum_k A[k] * B[n * K + k]  (LLM decode layout)
 * Safe for K == 0 (writes 0.0f) and n0 >= n1 (no-op). */
static inline void rt_neon_gemv_f32_range(const float *A, const float *B, float *C,
                                          int64_t N, int64_t K, bool trans_b,
                                          int64_t n0, int64_t n1) {
    if (n0 >= n1) return;
    if (K <= 0) {
        for (int64_t j = n0; j < n1; ++j) C[j] = 0.0f;
        return;
    }
    if (!trans_b) {
        int64_t jc = n0;
#if defined(__aarch64__)
        for (; jc + 16 <= n1; jc += 16) {
            float32x4_t r0 = vdupq_n_f32(0.0f);
            float32x4_t r1 = vdupq_n_f32(0.0f);
            float32x4_t r2 = vdupq_n_f32(0.0f);
            float32x4_t r3 = vdupq_n_f32(0.0f);
            for (int64_t k = 0; k < K; ++k) {
                const float *bk = B + k * N + jc;
                float ak = A[k];
                r0 = vfmaq_n_f32(r0, vld1q_f32(bk + 0),  ak);
                r1 = vfmaq_n_f32(r1, vld1q_f32(bk + 4),  ak);
                r2 = vfmaq_n_f32(r2, vld1q_f32(bk + 8),  ak);
                r3 = vfmaq_n_f32(r3, vld1q_f32(bk + 12), ak);
            }
            vst1q_f32(C + jc + 0,  r0);
            vst1q_f32(C + jc + 4,  r1);
            vst1q_f32(C + jc + 8,  r2);
            vst1q_f32(C + jc + 12, r3);
        }
        for (; jc + 4 <= n1; jc += 4) {
            float32x4_t r0 = vdupq_n_f32(0.0f);
            for (int64_t k = 0; k < K; ++k) {
                r0 = vfmaq_n_f32(r0, vld1q_f32(B + k * N + jc), A[k]);
            }
            vst1q_f32(C + jc, r0);
        }
#endif
        for (; jc < n1; ++jc) {
            float acc = 0.0f;
            for (int64_t k = 0; k < K; ++k) acc = fmaf(A[k], B[k * N + jc], acc);
            C[jc] = acc;
        }
    } else {
        int64_t jc = n0;
#if defined(__aarch64__)
        for (; jc + 4 <= n1; jc += 4) {
            const float *b0 = B + (jc + 0) * K;
            const float *b1 = B + (jc + 1) * K;
            const float *b2 = B + (jc + 2) * K;
            const float *b3 = B + (jc + 3) * K;
            float32x4_t s0 = vdupq_n_f32(0.0f);
            float32x4_t s1 = vdupq_n_f32(0.0f);
            float32x4_t s2 = vdupq_n_f32(0.0f);
            float32x4_t s3 = vdupq_n_f32(0.0f);
            int64_t k = 0;
            for (; k + 4 <= K; k += 4) {
                float32x4_t va = vld1q_f32(A + k);
                s0 = vfmaq_f32(s0, va, vld1q_f32(b0 + k));
                s1 = vfmaq_f32(s1, va, vld1q_f32(b1 + k));
                s2 = vfmaq_f32(s2, va, vld1q_f32(b2 + k));
                s3 = vfmaq_f32(s3, va, vld1q_f32(b3 + k));
            }
            float a0 = vaddvq_f32(s0);
            float a1 = vaddvq_f32(s1);
            float a2 = vaddvq_f32(s2);
            float a3 = vaddvq_f32(s3);
            for (; k < K; ++k) {
                float ak = A[k];
                a0 = fmaf(ak, b0[k], a0);
                a1 = fmaf(ak, b1[k], a1);
                a2 = fmaf(ak, b2[k], a2);
                a3 = fmaf(ak, b3[k], a3);
            }
            C[jc + 0] = a0;
            C[jc + 1] = a1;
            C[jc + 2] = a2;
            C[jc + 3] = a3;
        }
#endif
        for (; jc < n1; ++jc) {
            C[jc] = rt_neon_fdot_f32(A, B + jc * K, K);
        }
    }
}

static inline void rt_neon_gemv_f32(const float *A, const float *B, float *C,
                                    int64_t N, int64_t K, bool trans_b) {
    rt_neon_gemv_f32_range(A, B, C, N, K, trans_b, 0, N);
}

#if defined(__aarch64__)
/* 8x4 NEON FP32 microkernel over a packed 4-column B panel (b[j*4 + 0..3]).
 * Accumulates directly into C[0..7, 0..3] with zero register spills on AArch64. */
static inline void rt_neon_gemm_mr8_nr4(const float *a, int64_t lda,
                                        const float *bp,
                                        float *c, int64_t ldc,
                                        int64_t kc, bool first_k) {
    const float32x4_t z = vdupq_n_f32(0.0f);
    float *c0 = c + 0 * ldc, *c1 = c + 1 * ldc, *c2 = c + 2 * ldc, *c3 = c + 3 * ldc;
    float *c4 = c + 4 * ldc, *c5 = c + 5 * ldc, *c6 = c + 6 * ldc, *c7 = c + 7 * ldc;
    const float *a0 = a + 0 * lda, *a1 = a + 1 * lda, *a2 = a + 2 * lda, *a3 = a + 3 * lda;
    const float *a4 = a + 4 * lda, *a5 = a + 5 * lda, *a6 = a + 6 * lda, *a7 = a + 7 * lda;
    float32x4_t r0 = first_k ? z : vld1q_f32(c0);
    float32x4_t r1 = first_k ? z : vld1q_f32(c1);
    float32x4_t r2 = first_k ? z : vld1q_f32(c2);
    float32x4_t r3 = first_k ? z : vld1q_f32(c3);
    float32x4_t r4 = first_k ? z : vld1q_f32(c4);
    float32x4_t r5 = first_k ? z : vld1q_f32(c5);
    float32x4_t r6 = first_k ? z : vld1q_f32(c6);
    float32x4_t r7 = first_k ? z : vld1q_f32(c7);
    for (int64_t j = 0; j < kc; ++j) {
        float32x4_t bv = vld1q_f32(bp + j * 4);
        r0 = vfmaq_n_f32(r0, bv, a0[j]);
        r1 = vfmaq_n_f32(r1, bv, a1[j]);
        r2 = vfmaq_n_f32(r2, bv, a2[j]);
        r3 = vfmaq_n_f32(r3, bv, a3[j]);
        r4 = vfmaq_n_f32(r4, bv, a4[j]);
        r5 = vfmaq_n_f32(r5, bv, a5[j]);
        r6 = vfmaq_n_f32(r6, bv, a6[j]);
        r7 = vfmaq_n_f32(r7, bv, a7[j]);
    }
    vst1q_f32(c0, r0); vst1q_f32(c1, r1); vst1q_f32(c2, r2); vst1q_f32(c3, r3);
    vst1q_f32(c4, r4); vst1q_f32(c5, r5); vst1q_f32(c6, r6); vst1q_f32(c7, r7);
}

/* 4x4 NEON FP32 microkernel over a packed 4-column B panel. */
static inline void rt_neon_gemm_mr4_nr4(const float *a, int64_t lda,
                                        const float *bp,
                                        float *c, int64_t ldc,
                                        int64_t kc, bool first_k) {
    const float32x4_t z = vdupq_n_f32(0.0f);
    float *c0 = c + 0 * ldc, *c1 = c + 1 * ldc, *c2 = c + 2 * ldc, *c3 = c + 3 * ldc;
    const float *a0 = a + 0 * lda, *a1 = a + 1 * lda, *a2 = a + 2 * lda, *a3 = a + 3 * lda;
    float32x4_t r0 = first_k ? z : vld1q_f32(c0);
    float32x4_t r1 = first_k ? z : vld1q_f32(c1);
    float32x4_t r2 = first_k ? z : vld1q_f32(c2);
    float32x4_t r3 = first_k ? z : vld1q_f32(c3);
    for (int64_t j = 0; j < kc; ++j) {
        float32x4_t bv = vld1q_f32(bp + j * 4);
        r0 = vfmaq_n_f32(r0, bv, a0[j]);
        r1 = vfmaq_n_f32(r1, bv, a1[j]);
        r2 = vfmaq_n_f32(r2, bv, a2[j]);
        r3 = vfmaq_n_f32(r3, bv, a3[j]);
    }
    vst1q_f32(c0, r0); vst1q_f32(c1, r1); vst1q_f32(c2, r2); vst1q_f32(c3, r3);
}
#endif

/* Row-major FP32 GEMM tile: computes C[m0..m1, n0..n1] = op(A) @ op(B).
 * Handles all trans_a / trans_b combinations, arbitrary odd shapes, and K == 0. */
static inline void rt_neon_gemm_f32_tile(const float *A, const float *B, float *C,
                                         int64_t M, int64_t N, int64_t K,
                                         bool trans_a, bool trans_b,
                                         int64_t m0, int64_t m1,
                                         int64_t n0, int64_t n1) {
    if (m0 >= m1 || n0 >= n1) return;
    if (K <= 0) {
        for (int64_t m = m0; m < m1; ++m) {
            for (int64_t n = n0; n < n1; ++n) C[m * N + n] = 0.0f;
        }
        return;
    }
#if defined(__aarch64__)
    if (!trans_a && !trans_b) {
        enum { KC = 128 };
        float packB[KC * 4];
        for (int64_t pc = 0; pc < K; pc += KC) {
            int64_t kc = (K - pc < KC) ? (K - pc) : KC;
            bool first_k = (pc == 0);
            int64_t jc = n0;
            for (; jc + 4 <= n1; jc += 4) {
                for (int64_t j = 0; j < kc; ++j) {
                    vst1q_f32(packB + j * 4, vld1q_f32(B + (pc + j) * N + jc));
                }
                int64_t ic = m0;
                for (; ic + 8 <= m1; ic += 8) {
                    rt_neon_gemm_mr8_nr4(A + ic * K + pc, K, packB,
                                         C + ic * N + jc, N, kc, first_k);
                }
                for (; ic + 4 <= m1; ic += 4) {
                    rt_neon_gemm_mr4_nr4(A + ic * K + pc, K, packB,
                                         C + ic * N + jc, N, kc, first_k);
                }
                for (; ic < m1; ++ic) {
                    float *cr = C + ic * N + jc;
                    const float *ar = A + ic * K + pc;
                    float32x4_t r0 = first_k ? vdupq_n_f32(0.0f) : vld1q_f32(cr);
                    for (int64_t j = 0; j < kc; ++j) {
                        r0 = vfmaq_n_f32(r0, vld1q_f32(packB + j * 4), ar[j]);
                    }
                    vst1q_f32(cr, r0);
                }
            }
            /* Scalar column tail 1..3: zero OOB reads/writes. */
            for (; jc < n1; ++jc) {
                for (int64_t ic = m0; ic < m1; ++ic) {
                    float acc = first_k ? 0.0f : C[ic * N + jc];
                    const float *ar = A + ic * K + pc;
                    for (int64_t j = 0; j < kc; ++j) {
                        acc = fmaf(ar[j], B[(pc + j) * N + jc], acc);
                    }
                    C[ic * N + jc] = acc;
                }
            }
        }
        return;
    }
    if (!trans_a && trans_b) {
        for (int64_t ic = m0; ic < m1; ++ic) {
            rt_neon_gemv_f32_range(A + ic * K, B, C + ic * N, N, K, true, n0, n1);
        }
        return;
    }
#endif
    /* General portable / transposed fallback. */
    if (!trans_b) {
        for (int64_t m = m0; m < m1; ++m) {
            for (int64_t n = n0; n < n1; ++n) C[m * N + n] = 0.0f;
        }
        for (int64_t m = m0; m < m1; ++m) {
            float *cm = C + m * N;
            for (int64_t k = 0; k < K; ++k) {
                float av = trans_a ? A[k * M + m] : A[m * K + k];
                const float *bk = B + k * N;
                for (int64_t n = n0; n < n1; ++n) cm[n] = fmaf(av, bk[n], cm[n]);
            }
        }
    } else {
        for (int64_t m = m0; m < m1; ++m) {
            for (int64_t n = n0; n < n1; ++n) {
                const float *bn = B + n * K;
                float acc = 0.0f;
                if (!trans_a) {
                    const float *am = A + m * K;
                    for (int64_t k = 0; k < K; ++k) acc = fmaf(am[k], bn[k], acc);
                } else {
                    for (int64_t k = 0; k < K; ++k) acc = fmaf(A[k * M + m], bn[k], acc);
                }
                C[m * N + n] = acc;
            }
        }
    }
}

static inline void rt_neon_gemm_f32(const float *A, const float *B, float *C,
                                    int64_t M, int64_t N, int64_t K,
                                    bool trans_a, bool trans_b) {
    rt_neon_gemm_f32_tile(A, B, C, M, N, K, trans_a, trans_b, 0, M, 0, N);
}

/* -------------------------------------------------------------------------
 * 4. Q8_0 Dequant-GEMV / GEMM and SDOT Int8xInt8 GEMV / GEMM
 * ------------------------------------------------------------------------- */

/* Overflow-safe Q8_0 dot scaling matching rt_scale_q8_dot in rt_ops.h. */
static inline float rt_neon_scale_q8_dot(float dot, float scale,
                                         const float *a, const int8_t *w, int64_t k) {
    float y = dot * scale;
    if (isfinite(y)) return y;
    double wide = 0.0;
    for (int64_t j = 0; j < k; ++j) wide += (double)a[j] * (double)w[j];
    return (float)(wide * (double)scale);
}

static inline float rt_neon_dot_q8_f32_row(const float *a, const int8_t *w, int64_t k) {
    int64_t j = 0;
    float acc = 0.0f;
#if defined(__aarch64__)
    float32x4_t s0 = vdupq_n_f32(0.0f);
    float32x4_t s1 = vdupq_n_f32(0.0f);
    float32x4_t s2 = vdupq_n_f32(0.0f);
    float32x4_t s3 = vdupq_n_f32(0.0f);
    for (; j + 16 <= k; j += 16) {
        int8x16_t w8 = vld1q_s8(w + j);
        int16x8_t wlo = vmovl_s8(vget_low_s8(w8));
        int16x8_t whi = vmovl_s8(vget_high_s8(w8));
        s0 = vfmaq_f32(s0, vld1q_f32(a + j + 0),  vcvtq_f32_s32(vmovl_s16(vget_low_s16(wlo))));
        s1 = vfmaq_f32(s1, vld1q_f32(a + j + 4),  vcvtq_f32_s32(vmovl_s16(vget_high_s16(wlo))));
        s2 = vfmaq_f32(s2, vld1q_f32(a + j + 8),  vcvtq_f32_s32(vmovl_s16(vget_low_s16(whi))));
        s3 = vfmaq_f32(s3, vld1q_f32(a + j + 12), vcvtq_f32_s32(vmovl_s16(vget_high_s16(whi))));
    }
    acc = vaddvq_f32(vaddq_f32(vaddq_f32(s0, s1), vaddq_f32(s2, s3)));
#endif
    for (; j < k; ++j) acc = fmaf(a[j], (float)w[j], acc);
    return acc;
}

/* FP32-activation Q8_0 GEMV: out[n] = (dot(a[0..K], w[n, 0..K])) * scales[n]. */
static inline void rt_neon_q8_0_gemv_f32(const float *a, const int8_t *w, const float *scales,
                                         float *out, int64_t N, int64_t K) {
    if (N <= 0) return;
    if (K <= 0) {
        for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f * scales[ni];
        return;
    }
    int64_t ni = 0;
#if defined(__aarch64__)
    for (; ni + 4 <= N; ni += 4) {
        const int8_t *w0 = w + (ni + 0) * K;
        const int8_t *w1 = w + (ni + 1) * K;
        const int8_t *w2 = w + (ni + 2) * K;
        const int8_t *w3 = w + (ni + 3) * K;
        float32x4_t c0 = vdupq_n_f32(0.0f), c1 = vdupq_n_f32(0.0f);
        float32x4_t c2 = vdupq_n_f32(0.0f), c3 = vdupq_n_f32(0.0f);
        int64_t j = 0;
        for (; j + 16 <= K; j += 16) {
            float32x4_t a0 = vld1q_f32(a + j + 0);
            float32x4_t a1 = vld1q_f32(a + j + 4);
            float32x4_t a2 = vld1q_f32(a + j + 8);
            float32x4_t a3 = vld1q_f32(a + j + 12);

            int8x16_t b0 = vld1q_s8(w0 + j);
            int16x8_t b0l = vmovl_s8(vget_low_s8(b0)), b0h = vmovl_s8(vget_high_s8(b0));
            c0 = vfmaq_f32(c0, a0, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b0l))));
            c0 = vfmaq_f32(c0, a1, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b0l))));
            c0 = vfmaq_f32(c0, a2, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b0h))));
            c0 = vfmaq_f32(c0, a3, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b0h))));

            int8x16_t b1 = vld1q_s8(w1 + j);
            int16x8_t b1l = vmovl_s8(vget_low_s8(b1)), b1h = vmovl_s8(vget_high_s8(b1));
            c1 = vfmaq_f32(c1, a0, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b1l))));
            c1 = vfmaq_f32(c1, a1, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b1l))));
            c1 = vfmaq_f32(c1, a2, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b1h))));
            c1 = vfmaq_f32(c1, a3, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b1h))));

            int8x16_t b2 = vld1q_s8(w2 + j);
            int16x8_t b2l = vmovl_s8(vget_low_s8(b2)), b2h = vmovl_s8(vget_high_s8(b2));
            c2 = vfmaq_f32(c2, a0, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b2l))));
            c2 = vfmaq_f32(c2, a1, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b2l))));
            c2 = vfmaq_f32(c2, a2, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b2h))));
            c2 = vfmaq_f32(c2, a3, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b2h))));

            int8x16_t b3 = vld1q_s8(w3 + j);
            int16x8_t b3l = vmovl_s8(vget_low_s8(b3)), b3h = vmovl_s8(vget_high_s8(b3));
            c3 = vfmaq_f32(c3, a0, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b3l))));
            c3 = vfmaq_f32(c3, a1, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b3l))));
            c3 = vfmaq_f32(c3, a2, vcvtq_f32_s32(vmovl_s16(vget_low_s16(b3h))));
            c3 = vfmaq_f32(c3, a3, vcvtq_f32_s32(vmovl_s16(vget_high_s16(b3h))));
        }
        float r0 = vaddvq_f32(c0), r1 = vaddvq_f32(c1), r2 = vaddvq_f32(c2), r3 = vaddvq_f32(c3);
        for (; j < K; ++j) {
            float aj = a[j];
            r0 = fmaf(aj, (float)w0[j], r0);
            r1 = fmaf(aj, (float)w1[j], r1);
            r2 = fmaf(aj, (float)w2[j], r2);
            r3 = fmaf(aj, (float)w3[j], r3);
        }
        out[ni + 0] = rt_neon_scale_q8_dot(r0, scales[ni + 0], a, w0, K);
        out[ni + 1] = rt_neon_scale_q8_dot(r1, scales[ni + 1], a, w1, K);
        out[ni + 2] = rt_neon_scale_q8_dot(r2, scales[ni + 2], a, w2, K);
        out[ni + 3] = rt_neon_scale_q8_dot(r3, scales[ni + 3], a, w3, K);
    }
#endif
    for (; ni < N; ++ni) {
        const int8_t *wn = w + ni * K;
        float dot = rt_neon_dot_q8_f32_row(a, wn, K);
        out[ni] = rt_neon_scale_q8_dot(dot, scales[ni], a, wn, K);
    }
}

static inline void rt_neon_q8_0_gemm_f32(const float *a, const int8_t *w, const float *scales,
                                         float *out, int64_t M, int64_t N, int64_t K) {
    if (M <= 0 || N <= 0) return;
    for (int64_t mi = 0; mi < M; ++mi) {
        rt_neon_q8_0_gemv_f32(a + mi * K, w, scales, out + mi * N, N, K);
    }
}

/* Dynamically quantize an f32 row to symmetric int8 [-127, 127].
 * Returns false if any element is NaN or Inf. An all-zero row gets scale 0 and zero codes. */
static inline bool rt_neon_quantize_row_q8_s8(const float *src, int8_t *dst,
                                              int64_t n, float *out_scale) {
    float max_abs = 0.0f;
    for (int64_t i = 0; i < n; ++i) {
        float x = src[i];
        if (!isfinite(x)) return false;
        float ax = fabsf(x);
        if (ax > max_abs) max_abs = ax;
    }
    if (max_abs == 0.0f) {
        *out_scale = 0.0f;
        if (n > 0) memset(dst, 0, (size_t)n);
        return true;
    }
    float scale = max_abs / 127.0f;
    /* A nonzero row whose max |x| is below 64 * FLT_TRUE_MIN underflows to scale 0, which would turn
     * every code into +-127 or a NaN quotient; keep FLT_TRUE_MIN as rt_quant_compute_scale_f32 does. */
    if (!(scale > 0.0f)) scale = FLT_TRUE_MIN;
    *out_scale = scale;
    for (int64_t i = 0; i < n; ++i) {
        int32_t q = rt_neon_rne_i32(src[i] / scale);
        if (q < -127) q = -127;
        if (q > 127) q = 127;
        dst[i] = (int8_t)q;
    }
    return true;
}

/* Exact int64 dot product of two int8 rows, chunked at 16384 elements so
 * int32 lane accumulators never overflow even for K > 131072 with all -128
 * inputs (16384 * 128 * 128 = 268,435,456 << INT32_MAX). Uses vdotq_s32
 * (SDOT) on ARMv8.2-A+dotprod, vmull_s8+vpadalq_s16 on ARMv8-A, and exact
 * int64 scalar fallback on non-AArch64. Bit-identical across all tiers. */
static inline int64_t rt_neon_sdot_i8_row_i64(const int8_t *a, const int8_t *b, int64_t k) {
    enum { SDOT_CHUNK = 16384 };
    int64_t total = 0;
    for (int64_t base = 0; base < k; base += SDOT_CHUNK) {
        int64_t len = (k - base < SDOT_CHUNK) ? (k - base) : SDOT_CHUNK;
        const int8_t *ap = a + base;
        const int8_t *bp = b + base;
        int64_t j = 0;
        int32_t acc = 0;
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
        int32x4_t v0 = vdupq_n_s32(0);
        int32x4_t v1 = vdupq_n_s32(0);
        for (; j + 32 <= len; j += 32) {
            v0 = vdotq_s32(v0, vld1q_s8(ap + j),      vld1q_s8(bp + j));
            v1 = vdotq_s32(v1, vld1q_s8(ap + j + 16), vld1q_s8(bp + j + 16));
        }
        v0 = vaddq_s32(v0, v1);
        for (; j + 16 <= len; j += 16) {
            v0 = vdotq_s32(v0, vld1q_s8(ap + j), vld1q_s8(bp + j));
        }
        acc = vaddvq_s32(v0);
#elif defined(__aarch64__)
        int32x4_t v0 = vdupq_n_s32(0);
        int32x4_t v1 = vdupq_n_s32(0);
        for (; j + 16 <= len; j += 16) {
            int8x16_t va = vld1q_s8(ap + j);
            int8x16_t vb = vld1q_s8(bp + j);
            int16x8_t plo = vmull_s8(vget_low_s8(va),  vget_low_s8(vb));
            int16x8_t phi = vmull_s8(vget_high_s8(va), vget_high_s8(vb));
            v0 = vpadalq_s16(v0, plo);
            v1 = vpadalq_s16(v1, phi);
        }
        acc = vaddvq_s32(vaddq_s32(v0, v1));
#endif
        int64_t chunk_sum = (int64_t)acc;
        for (; j < len; ++j) chunk_sum += (int64_t)ap[j] * (int64_t)bp[j];
        total += chunk_sum;
    }
    return total;
}

static inline int32_t rt_neon_sdot_i8_row(const int8_t *a, const int8_t *b, int64_t k) {
    return (int32_t)rt_neon_sdot_i8_row_i64(a, b, k);
}

/* SDOT int8 x int8 Q8_0 GEMV: out[n] = (float)((double)dot_i64 * a_scale * w_scales[n]).
 * Chunks int32 SDOT accumulators at 16384 elements to prevent overflow for arbitrary K. */
static inline void rt_neon_q8_sdot_gemv_f32(const int8_t *aq, float a_scale,
                                            const int8_t *wq, const float *w_scales,
                                            float *out, int64_t N, int64_t K) {
    if (N <= 0) return;
    if (K <= 0) {
        for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f;
        return;
    }
    int64_t ni = 0;
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
    enum { SDOT_CHUNK = 16384 };
    for (; ni + 4 <= N; ni += 4) {
        const int8_t *w0 = wq + (ni + 0) * K;
        const int8_t *w1 = wq + (ni + 1) * K;
        const int8_t *w2 = wq + (ni + 2) * K;
        const int8_t *w3 = wq + (ni + 3) * K;
        int64_t d0 = 0, d1 = 0, d2 = 0, d3 = 0;
        for (int64_t base = 0; base < K; base += SDOT_CHUNK) {
            int64_t len = (K - base < SDOT_CHUNK) ? (K - base) : SDOT_CHUNK;
            const int8_t *ap = aq + base;
            const int8_t *p0 = w0 + base, *p1 = w1 + base;
            const int8_t *p2 = w2 + base, *p3 = w3 + base;
            int32x4_t c0 = vdupq_n_s32(0), c1 = vdupq_n_s32(0);
            int32x4_t c2 = vdupq_n_s32(0), c3 = vdupq_n_s32(0);
            int64_t j = 0;
            for (; j + 16 <= len; j += 16) {
                int8x16_t va = vld1q_s8(ap + j);
                c0 = vdotq_s32(c0, va, vld1q_s8(p0 + j));
                c1 = vdotq_s32(c1, va, vld1q_s8(p1 + j));
                c2 = vdotq_s32(c2, va, vld1q_s8(p2 + j));
                c3 = vdotq_s32(c3, va, vld1q_s8(p3 + j));
            }
            d0 += (int64_t)vaddvq_s32(c0);
            d1 += (int64_t)vaddvq_s32(c1);
            d2 += (int64_t)vaddvq_s32(c2);
            d3 += (int64_t)vaddvq_s32(c3);
            for (; j < len; ++j) {
                int64_t aj = (int64_t)ap[j];
                d0 += aj * (int64_t)p0[j];
                d1 += aj * (int64_t)p1[j];
                d2 += aj * (int64_t)p2[j];
                d3 += aj * (int64_t)p3[j];
            }
        }
        out[ni + 0] = (float)((double)d0 * (double)a_scale * (double)w_scales[ni + 0]);
        out[ni + 1] = (float)((double)d1 * (double)a_scale * (double)w_scales[ni + 1]);
        out[ni + 2] = (float)((double)d2 * (double)a_scale * (double)w_scales[ni + 2]);
        out[ni + 3] = (float)((double)d3 * (double)a_scale * (double)w_scales[ni + 3]);
    }
#endif
    for (; ni < N; ++ni) {
        int64_t d = rt_neon_sdot_i8_row_i64(aq, wq + ni * K, K);
        out[ni] = (float)((double)d * (double)a_scale * (double)w_scales[ni]);
    }
}

static inline void rt_neon_q8_sdot_gemm_f32(const int8_t *aq, const float *a_scales,
                                            const int8_t *wq, const float *w_scales,
                                            float *out, int64_t M, int64_t N, int64_t K) {
    if (M <= 0 || N <= 0) return;
    for (int64_t mi = 0; mi < M; ++mi) {
        rt_neon_q8_sdot_gemv_f32(aq + mi * K, a_scales[mi], wq, w_scales,
                                 out + mi * N, N, K);
    }
}

/* -------------------------------------------------------------------------
 * 5. Q4_G32 (and general group_size multiple of 32) Dequant-GEMV / GEMM / SDOT
 * ------------------------------------------------------------------------- */

/* Overflow-safe Q4 retry matching rt_q4_finish_f32 in rt_ops.h. */
static inline float rt_neon_q4_finish_f32(float y, const float *a, const uint8_t *w,
                                          const float *s, int64_t ng, int64_t gsz) {
    if (isfinite(y)) return y;
    double acc = 0.0;
    int64_t half_g = gsz / 2;
    for (int64_t g = 0; g < ng; ++g) {
        const float *ag = a + g * gsz;
        const uint8_t *wg = w + g * half_g;
        double wide = 0.0;
        for (int64_t j = 0; j < gsz; j += 2) {
            uint8_t b = wg[j >> 1];
            wide += (double)ag[j]     * (double)((int)(b & 0x0Fu) - 8);
            wide += (double)ag[j + 1] * (double)((int)((b >> 4) & 0x0Fu) - 8);
        }
        acc += wide * (double)s[g];
    }
    return (float)acc;
}

static inline float rt_neon_dot_q4_group_f32(const float *ag, const uint8_t *wg, int64_t gsz) {
    int64_t j = 0;
    float acc = 0.0f;
#if defined(__aarch64__)
    const uint8x16_t mask0f = vdupq_n_u8(0x0Fu);
    const int8x16_t bias8   = vdupq_n_s8(8);
    float32x4_t se0 = vdupq_n_f32(0.0f), se1 = vdupq_n_f32(0.0f);
    float32x4_t so0 = vdupq_n_f32(0.0f), so1 = vdupq_n_f32(0.0f);
    for (; j + 32 <= gsz; j += 32) {
        uint8x16_t packed = vld1q_u8(wg + (j >> 1));
        int8x16_t qe = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(packed, mask0f)), bias8);
        int8x16_t qo = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(packed, 4)), bias8);

        /* vld2q_f32 deinterleaves 8 floats into 4 even (val[0]) + 4 odd (val[1]). */
        int16x8_t qel = vmovl_s8(vget_low_s8(qe));
        int16x8_t qeh = vmovl_s8(vget_high_s8(qe));
        int16x8_t qol = vmovl_s8(vget_low_s8(qo));
        int16x8_t qoh = vmovl_s8(vget_high_s8(qo));

        float32x4x2_t a0 = vld2q_f32(ag + j + 0);
        se0 = vfmaq_f32(se0, a0.val[0], vcvtq_f32_s32(vmovl_s16(vget_low_s16(qel))));
        so0 = vfmaq_f32(so0, a0.val[1], vcvtq_f32_s32(vmovl_s16(vget_low_s16(qol))));

        float32x4x2_t a1 = vld2q_f32(ag + j + 8);
        se1 = vfmaq_f32(se1, a1.val[0], vcvtq_f32_s32(vmovl_s16(vget_high_s16(qel))));
        so1 = vfmaq_f32(so1, a1.val[1], vcvtq_f32_s32(vmovl_s16(vget_high_s16(qol))));

        float32x4x2_t a2 = vld2q_f32(ag + j + 16);
        se0 = vfmaq_f32(se0, a2.val[0], vcvtq_f32_s32(vmovl_s16(vget_low_s16(qeh))));
        so0 = vfmaq_f32(so0, a2.val[1], vcvtq_f32_s32(vmovl_s16(vget_low_s16(qoh))));

        float32x4x2_t a3 = vld2q_f32(ag + j + 24);
        se1 = vfmaq_f32(se1, a3.val[0], vcvtq_f32_s32(vmovl_s16(vget_high_s16(qeh))));
        so1 = vfmaq_f32(so1, a3.val[1], vcvtq_f32_s32(vmovl_s16(vget_high_s16(qoh))));
    }
    acc = vaddvq_f32(vaddq_f32(vaddq_f32(se0, se1), vaddq_f32(so0, so1)));
#endif
    for (; j + 2 <= gsz; j += 2) {
        uint8_t b = wg[j >> 1];
        acc = fmaf(ag[j],     (float)((int)(b & 0x0Fu) - 8), acc);
        acc = fmaf(ag[j + 1], (float)((int)((b >> 4) & 0x0Fu) - 8), acc);
    }
    return acc;
}

/* FP32-activation Q4_G32 (or general group_size) GEMV:
 * W[N, K/2] packed u8 (low nibble even, high nibble odd, bias -8), scales[N, K/gsz]. */
static inline void rt_neon_q4_g32_gemv_f32(const float *a, const uint8_t *w, const float *scales,
                                           float *out, int64_t N, int64_t K, int64_t group_size) {
    if (N <= 0) return;
    if (K <= 0 || group_size <= 0 || (K % group_size) != 0) {
        for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f;
        return;
    }
    int64_t ng = K / group_size;
    int64_t row_w_bytes = K / 2;
    int64_t half_g = group_size / 2;
    for (int64_t ni = 0; ni < N; ++ni) {
        const uint8_t *wrow = w + ni * row_w_bytes;
        const float *srow = scales + ni * ng;
        float acc = 0.0f;
        for (int64_t g = 0; g < ng; ++g) {
            float gd = rt_neon_dot_q4_group_f32(a + g * group_size, wrow + g * half_g, group_size);
            acc = fmaf(gd, srow[g], acc);
        }
        out[ni] = rt_neon_q4_finish_f32(acc, a, wrow, srow, ng, group_size);
    }
}

static inline void rt_neon_q4_g32_gemm_f32(const float *a, const uint8_t *w, const float *scales,
                                           float *out, int64_t M, int64_t N, int64_t K,
                                           int64_t group_size) {
    if (M <= 0 || N <= 0) return;
    for (int64_t mi = 0; mi < M; ++mi) {
        rt_neon_q4_g32_gemv_f32(a + mi * K, w, scales, out + mi * N, N, K, group_size);
    }
}

/* SDOT Q4_G32 GEMV with pre-quantized int8 activation groups (gsz == 32):
 * aq[K] int8, a_scales[K/32] f32, w[N, K/2] packed u8, w_scales[N, K/32] f32.
 * Uses vuzp1q_s8/vuzp2q_s8 + vdotq_s32 on ARMv8.2-A+dotprod for 32 weights in 2 SDOTs. */
static inline void rt_neon_q4_g32_sdot_gemv_f32(const int8_t *aq, const float *a_scales,
                                                const uint8_t *w, const float *w_scales,
                                                float *out, int64_t N, int64_t K) {
    if (N <= 0) return;
    if (K <= 0 || (K % 32) != 0) {
        for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f;
        return;
    }
    int64_t ng = K / 32;
    int64_t row_w_bytes = K / 2;
    for (int64_t ni = 0; ni < N; ++ni) {
        const uint8_t *wrow = w + ni * row_w_bytes;
        const float *srow = w_scales + ni * ng;
        double acc = 0.0;
        for (int64_t g = 0; g < ng; ++g) {
            const int8_t *ag = aq + g * 32;
            const uint8_t *wg = wrow + g * 16;
            int32_t dot = 0;
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
            const uint8x16_t mask0f = vdupq_n_u8(0x0Fu);
            const int8x16_t bias8   = vdupq_n_s8(8);
            uint8x16_t packed = vld1q_u8(wg);
            int8x16_t qe = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(packed, mask0f)), bias8);
            int8x16_t qo = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(packed, 4)), bias8);
            int8x16_t a_lo = vld1q_s8(ag);
            int8x16_t a_hi = vld1q_s8(ag + 16);
            int8x16_t ae = vuzp1q_s8(a_lo, a_hi);
            int8x16_t ao = vuzp2q_s8(a_lo, a_hi);
            int32x4_t vsum = vdotq_s32(vdupq_n_s32(0), ae, qe);
            vsum = vdotq_s32(vsum, ao, qo);
            dot = vaddvq_s32(vsum);
#else
            for (int64_t j = 0; j < 32; j += 2) {
                uint8_t b = wg[j >> 1];
                int32_t q0 = (int32_t)(b & 0x0Fu) - 8;
                int32_t q1 = (int32_t)((b >> 4) & 0x0Fu) - 8;
                dot += (int32_t)ag[j] * q0 + (int32_t)ag[j + 1] * q1;
            }
#endif
            acc += (double)dot * (double)a_scales[g] * (double)srow[g];
        }
        out[ni] = (float)acc;
    }
}

/* -------------------------------------------------------------------------
 * 6. RMSNorm & LayerNorm (FP64-widened reductions matching rt_cpu_fused_verbs.h)
 * ------------------------------------------------------------------------- */

static inline void rt_neon_rmsnorm_f32(const float *x, const float *w, float *y,
                                       int64_t rows, int64_t D, float eps) {
    if (rows <= 0 || D <= 0) return;
    double deps = (double)eps;
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D;
        float *yr = y + r * D;
        double ss = rt_neon_sumsq_f64_from_f32(xr, D);
        double inv = 1.0 / sqrt(ss / (double)D + deps);
        int64_t j = 0;
#if defined(__aarch64__)
        float64x2_t vinv = vdupq_n_f64(inv);
        for (; j + 4 <= D; j += 4) {
            float32x4_t vx = vld1q_f32(xr + j);
            float64x2_t d0 = vmulq_f64(vcvt_f64_f32(vget_low_f32(vx)),  vinv);
            float64x2_t d1 = vmulq_f64(vcvt_f64_f32(vget_high_f32(vx)), vinv);
            if (w) {
                float32x4_t vw = vld1q_f32(w + j);
                d0 = vmulq_f64(d0, vcvt_f64_f32(vget_low_f32(vw)));
                d1 = vmulq_f64(d1, vcvt_f64_f32(vget_high_f32(vw)));
            }
            float32x2_t f0 = vcvt_f32_f64(d0);
            float32x2_t f1 = vcvt_f32_f64(d1);
            vst1q_f32(yr + j, vcombine_f32(f0, f1));
        }
#endif
        for (; j < D; ++j) {
            double v = (double)xr[j] * inv;
            if (w) v *= (double)w[j];
            yr[j] = (float)v;
        }
    }
}

static inline void rt_neon_layernorm_f32(const float *x, const float *w, const float *b,
                                         float *y, int64_t rows, int64_t D, float eps) {
    if (rows <= 0 || D <= 0) return;
    double deps = (double)eps;
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D;
        float *yr = y + r * D;
        double mean = rt_neon_sum_f64_from_f32(xr, D) / (double)D;
        double var = rt_neon_csumsq_f64_from_f32(xr, D, mean) / (double)D;
        double inv = 1.0 / sqrt(var + deps);
        int64_t j = 0;
#if defined(__aarch64__)
        float64x2_t vmean = vdupq_n_f64(mean);
        float64x2_t vinv  = vdupq_n_f64(inv);
        for (; j + 4 <= D; j += 4) {
            float32x4_t vx = vld1q_f32(xr + j);
            float64x2_t d0 = vmulq_f64(vsubq_f64(vcvt_f64_f32(vget_low_f32(vx)),  vmean), vinv);
            float64x2_t d1 = vmulq_f64(vsubq_f64(vcvt_f64_f32(vget_high_f32(vx)), vmean), vinv);
            if (w) {
                float32x4_t vw = vld1q_f32(w + j);
                d0 = vmulq_f64(d0, vcvt_f64_f32(vget_low_f32(vw)));
                d1 = vmulq_f64(d1, vcvt_f64_f32(vget_high_f32(vw)));
            }
            if (b) {
                float32x4_t vb = vld1q_f32(b + j);
                d0 = vaddq_f64(d0, vcvt_f64_f32(vget_low_f32(vb)));
                d1 = vaddq_f64(d1, vcvt_f64_f32(vget_high_f32(vb)));
            }
            vst1q_f32(yr + j, vcombine_f32(vcvt_f32_f64(d0), vcvt_f32_f64(d1)));
        }
#endif
        for (; j < D; ++j) {
            double v = ((double)xr[j] - mean) * inv;
            if (w) v *= (double)w[j];
            if (b) v += (double)b[j];
            yr[j] = (float)v;
        }
    }
}

/* -------------------------------------------------------------------------
 * 7. Softmax (NaN-propagating max, shifted exp, FP64 sum normalization)
 * ------------------------------------------------------------------------- */

static inline void rt_neon_softmax_f32(const float *x, float *y, int64_t rows, int64_t D) {
    if (rows <= 0 || D <= 0) return;
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D;
        float *yr = y + r * D;

        /* Step 1: NaN-propagating row max. */
        float m = -INFINITY;
        bool has_nan = false;
        int64_t j = 0;
#if defined(__aarch64__)
        if (D >= 4) {
            float32x4_t vmax = vdupq_n_f32(-INFINITY);
            uint32x4_t vnan = vdupq_n_u32(0u);
            for (; j + 4 <= D; j += 4) {
                float32x4_t vx = vld1q_f32(xr + j);
                uint32x4_t eq = vceqq_f32(vx, vx);
                vnan = vorrq_u32(vnan, vmvnq_u32(eq));
                vmax = vmaxq_f32(vmax, vx);
            }
            if (vmaxvq_u32(vnan) != 0u) has_nan = true;
            m = vmaxvq_f32(vmax);
        }
#endif
        for (; j < D; ++j) {
            float v = xr[j];
            if (isnan(v)) {
                has_nan = true;
            } else if (v > m) {
                m = v;
            }
        }
        if (has_nan || isnan(m) || !isfinite(m)) {
            /* Match standard softmax IEEE semantics:
             * - NaN anywhere -> all NaN
             * - all -Inf -> exp(-Inf - (-Inf)) = exp(NaN) -> all NaN
             * - +Inf present -> Inf - Inf = NaN -> all NaN */
            for (int64_t i = 0; i < D; ++i) yr[i] = (float)NAN;
            continue;
        }

        /* Step 2: shifted exp and FP64 sum. */
        double sum = 0.0;
        j = 0;
#if defined(__aarch64__)
        float32x4_t vm = vdupq_n_f32(m);
        float64x2_t vs0 = vdupq_n_f64(0.0);
        float64x2_t vs1 = vdupq_n_f64(0.0);
        for (; j + 4 <= D; j += 4) {
            float32x4_t d = vsubq_f32(vld1q_f32(xr + j), vm);
            float32x4_t e = rt_neon_exp_safe_f32x4(d);
            vst1q_f32(yr + j, e);
            vs0 = vaddq_f64(vs0, vcvt_f64_f32(vget_low_f32(e)));
            vs1 = vaddq_f64(vs1, vcvt_f64_f32(vget_high_f32(e)));
        }
        sum = vaddvq_f64(vaddq_f64(vs0, vs1));
#endif
        for (; j < D; ++j) {
            float e = expf(xr[j] - m);
            yr[j] = e;
            sum += (double)e;
        }

        /* Step 3: normalize by 1/sum in FP64 -> FP32. */
        double inv = 1.0 / sum;
        j = 0;
#if defined(__aarch64__)
        float64x2_t vinv = vdupq_n_f64(inv);
        for (; j + 4 <= D; j += 4) {
            float32x4_t ve = vld1q_f32(yr + j);
            float64x2_t d0 = vmulq_f64(vcvt_f64_f32(vget_low_f32(ve)),  vinv);
            float64x2_t d1 = vmulq_f64(vcvt_f64_f32(vget_high_f32(ve)), vinv);
            vst1q_f32(yr + j, vcombine_f32(vcvt_f32_f64(d0), vcvt_f32_f64(d1)));
        }
#endif
        for (; j < D; ++j) yr[j] = (float)((double)yr[j] * inv);
    }
}

/* -------------------------------------------------------------------------
 * 8. Activations: SiLU, SwiGLU (silu(gate) * up), GELU (erf), GELU-tanh
 * ------------------------------------------------------------------------- */

static inline void rt_neon_silu_f32(const float *x, float *y, int64_t n) {
    int64_t i = 0;
#if defined(__aarch64__)
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vx, 87.0f), 1)) {
            vst1q_f32(y + i, vmulq_f32(vx, rt_neon_sigmoid_poly_f32x4(vx)));
        } else {
            for (int k = 0; k < 4; ++k) y[i + k] = rt_neon_silu_scalar_f32(x[i + k]);
        }
    }
#endif
    for (; i < n; ++i) y[i] = rt_neon_silu_scalar_f32(x[i]);
}

/* SwiGLU elementwise: y[i] = silu(gate[i]) * up[i]. */
static inline void rt_neon_silu_mul_f32(const float *gate, const float *up,
                                        float *y, int64_t n) {
    int64_t i = 0;
#if defined(__aarch64__)
    for (; i + 4 <= n; i += 4) {
        float32x4_t vg = vld1q_f32(gate + i);
        float32x4_t vu = vld1q_f32(up + i);
        if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vg, 87.0f), 1)) {
            float32x4_t sg = vmulq_f32(vg, rt_neon_sigmoid_poly_f32x4(vg));
            vst1q_f32(y + i, vmulq_f32(sg, vu));
        } else {
            for (int k = 0; k < 4; ++k) {
                y[i + k] = rt_neon_silu_scalar_f32(gate[i + k]) * up[i + k];
            }
        }
    }
#endif
    for (; i < n; ++i) y[i] = rt_neon_silu_scalar_f32(gate[i]) * up[i];
}

/* Erf-form GELU: uses fast A&S 7.1.26 polynomial erf approximation on NEON
 * for |x| <= 12 (matching rt_avx512_gelu_poly_ps) with libm erff/erfcf
 * fallback outside that range and on non-AArch64 hosts. */
static inline void rt_neon_gelu_f32(const float *x, float *y, int64_t n) {
    int64_t i = 0;
#if defined(__aarch64__)
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vx, 12.0f), 1)) {
            vst1q_f32(y + i, rt_neon_gelu_poly_f32x4(vx));
        } else {
            for (int k = 0; k < 4; ++k) y[i + k] = rt_neon_gelu_scalar_f32(x[i + k]);
        }
    }
#endif
    for (; i < n; ++i) y[i] = rt_neon_gelu_scalar_f32(x[i]);
}

/* Tanh-approximation GELU matching rt_gelu_tanh_f32 in rt_cpu_fused_ops.h. */
static inline void rt_neon_gelu_tanh_f32(const float *x, float *y, int64_t n) {
    int64_t i = 0;
#if defined(__aarch64__)
    const float32x4_t vhalf = vdupq_n_f32(0.5f);
    const float32x4_t vone  = vdupq_n_f32(1.0f);
    const float32x4_t vc0   = vdupq_n_f32(0.7978845608028654f);
    const float32x4_t vc1   = vdupq_n_f32(0.044715f);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vx, 6.0f), 1)) {
            float32x4_t x3 = vmulq_f32(vmulq_f32(vx, vx), vx);
            float32x4_t inner = vmulq_f32(vc0, vaddq_f32(vx, vmulq_f32(vc1, x3)));
            float32x4_t th = rt_neon_tanh_poly_f32x4(inner);
            vst1q_f32(y + i, vmulq_f32(vmulq_f32(vhalf, vx), vaddq_f32(vone, th)));
        } else {
            for (int k = 0; k < 4; ++k) y[i + k] = rt_neon_gelu_tanh_scalar_f32(x[i + k]);
        }
    }
#endif
    for (; i < n; ++i) y[i] = rt_neon_gelu_tanh_scalar_f32(x[i]);
}

/* -------------------------------------------------------------------------
 * 9. RoPE (NeoX half-split forward/backward & interleaved pairs)
 * ------------------------------------------------------------------------- */

/* NeoX half-split RoPE over rows [0, rows) of (rows, D), where seq_pos = r % S
 * and cos_tab / sin_tab have shape [S, half] with half = D / 2.
 * Supports in-place (y == x) and out-of-place. */
static inline void rt_neon_rope_f32(const float *x, const float *cos_tab,
                                    const float *sin_tab, float *y,
                                    int64_t rows, int64_t S, int64_t D, bool bwd) {
    if (rows <= 0 || S <= 0 || D <= 1) return;
    int64_t half = D / 2;
    for (int64_t r = 0; r < rows; ++r) {
        int64_t s = r % S;
        const float *xr = x + r * D;
        float *yr = y + r * D;
        const float *c = cos_tab + s * half;
        const float *sn = sin_tab + s * half;
        int64_t k = 0;
#if defined(__aarch64__)
        for (; k + 4 <= half; k += 4) {
            float32x4_t x1 = vld1q_f32(xr + k);
            float32x4_t x2 = vld1q_f32(xr + half + k);
            float32x4_t vc = vld1q_f32(c + k);
            float32x4_t vs = vld1q_f32(sn + k);
            float32x4_t y1, y2;
            if (!bwd) {
                y1 = vsubq_f32(vmulq_f32(x1, vc), vmulq_f32(x2, vs));
                y2 = vaddq_f32(vmulq_f32(x1, vs), vmulq_f32(x2, vc));
            } else {
                y1 = vaddq_f32(vmulq_f32(x1, vc), vmulq_f32(x2, vs));
                y2 = vsubq_f32(vmulq_f32(x2, vc), vmulq_f32(x1, vs));
            }
            vst1q_f32(yr + k, y1);
            vst1q_f32(yr + half + k, y2);
        }
#endif
        for (; k < half; ++k) {
            float x1 = xr[k];
            float x2 = xr[half + k];
            if (!bwd) {
                yr[k]        = x1 * c[k] - x2 * sn[k];
                yr[half + k] = x1 * sn[k] + x2 * c[k];
            } else {
                yr[k]        = x1 * c[k] + x2 * sn[k];
                yr[half + k] = x2 * c[k] - x1 * sn[k];
            }
        }
        /* Preserve trailing odd lane if D is odd (should not happen for valid RoPE). */
        if ((D & 1) != 0) yr[D - 1] = xr[D - 1];
    }
}

/* Interleaved-pair RoPE: pairs (x[2k], x[2k+1]) rotated by (cos[k], sin[k]). */
static inline void rt_neon_rope_interleaved_f32(const float *x, const float *cos_tab,
                                                const float *sin_tab, float *y,
                                                int64_t rows, int64_t S, int64_t D, bool bwd) {
    if (rows <= 0 || S <= 0 || D <= 1) return;
    int64_t half = D / 2;
    for (int64_t r = 0; r < rows; ++r) {
        int64_t s = r % S;
        const float *xr = x + r * D;
        float *yr = y + r * D;
        const float *c = cos_tab + s * half;
        const float *sn = sin_tab + s * half;
        int64_t k = 0;
#if defined(__aarch64__)
        for (; k + 4 <= half; k += 4) {
            float32x4x2_t xp = vld2q_f32(xr + 2 * k);
            float32x4_t vc = vld1q_f32(c + k);
            float32x4_t vs = vld1q_f32(sn + k);
            float32x4x2_t yp;
            if (!bwd) {
                yp.val[0] = vsubq_f32(vmulq_f32(xp.val[0], vc), vmulq_f32(xp.val[1], vs));
                yp.val[1] = vaddq_f32(vmulq_f32(xp.val[0], vs), vmulq_f32(xp.val[1], vc));
            } else {
                yp.val[0] = vaddq_f32(vmulq_f32(xp.val[0], vc), vmulq_f32(xp.val[1], vs));
                yp.val[1] = vsubq_f32(vmulq_f32(xp.val[1], vc), vmulq_f32(xp.val[0], vs));
            }
            vst2q_f32(yr + 2 * k, yp);
        }
#endif
        for (; k < half; ++k) {
            float x0 = xr[2 * k];
            float x1 = xr[2 * k + 1];
            if (!bwd) {
                yr[2 * k]     = x0 * c[k] - x1 * sn[k];
                yr[2 * k + 1] = x0 * sn[k] + x1 * c[k];
            } else {
                yr[2 * k]     = x0 * c[k] + x1 * sn[k];
                yr[2 * k + 1] = x1 * c[k] - x0 * sn[k];
            }
        }
        if ((D & 1) != 0) yr[D - 1] = xr[D - 1];
    }
}

/* -------------------------------------------------------------------------
 * 10. PagedAttention primitives & single-head online-softmax kernel
 * ------------------------------------------------------------------------- */

/* Single-key paged attention dot: uses the exact same single float32x4_t
 * accumulation tree as rt_neon_paged_attn_dot4_f32 so a key's score is
 * bit-identical whether it lands in a 4-key group or the scalar tail. */
static inline float rt_neon_paged_attn_dot_f32(const float *q, const float *k, int64_t d) {
    int64_t i = 0;
    float acc = 0.0f;
#if defined(__aarch64__)
    float32x4_t v0 = vdupq_n_f32(0.0f);
    for (; i + 4 <= d; i += 4) {
        v0 = vfmaq_f32(v0, vld1q_f32(q + i), vld1q_f32(k + i));
    }
    acc = vaddvq_f32(v0);
#endif
    for (; i < d; ++i) acc = fmaf(q[i], k[i], acc);
    return acc;
}

static inline void rt_neon_paged_attn_dot4_f32(const float *q,
                                               const float *k0, const float *k1,
                                               const float *k2, const float *k3,
                                               int64_t d,
                                               float *s0, float *s1, float *s2, float *s3) {
    int64_t i = 0;
    float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
#if defined(__aarch64__)
    float32x4_t v0 = vdupq_n_f32(0.0f), v1 = vdupq_n_f32(0.0f);
    float32x4_t v2 = vdupq_n_f32(0.0f), v3 = vdupq_n_f32(0.0f);
    for (; i + 4 <= d; i += 4) {
        float32x4_t vq = vld1q_f32(q + i);
        v0 = vfmaq_f32(v0, vq, vld1q_f32(k0 + i));
        v1 = vfmaq_f32(v1, vq, vld1q_f32(k1 + i));
        v2 = vfmaq_f32(v2, vq, vld1q_f32(k2 + i));
        v3 = vfmaq_f32(v3, vq, vld1q_f32(k3 + i));
    }
    a0 = vaddvq_f32(v0);
    a1 = vaddvq_f32(v1);
    a2 = vaddvq_f32(v2);
    a3 = vaddvq_f32(v3);
#endif
    for (; i < d; ++i) {
        float qv = q[i];
        a0 = fmaf(qv, k0[i], a0);
        a1 = fmaf(qv, k1[i], a1);
        a2 = fmaf(qv, k2[i], a2);
        a3 = fmaf(qv, k3[i], a3);
    }
    *s0 = a0; *s1 = a1; *s2 = a2; *s3 = a3;
}

static inline void rt_neon_paged_attn_scale_f32(float *acc, float alpha, int64_t d) {
    int64_t i = 0;
#if defined(__aarch64__)
    float32x4_t va = vdupq_n_f32(alpha);
    for (; i + 4 <= d; i += 4) {
        vst1q_f32(acc + i, vmulq_f32(vld1q_f32(acc + i), va));
    }
#endif
    for (; i < d; ++i) acc[i] *= alpha;
}

static inline void rt_neon_paged_attn_accum_f32(float *acc, const float *v,
                                                float weight, int64_t d) {
    int64_t i = 0;
#if defined(__aarch64__)
    for (; i + 4 <= d; i += 4) {
        vst1q_f32(acc + i, vfmaq_n_f32(vld1q_f32(acc + i), vld1q_f32(v + i), weight));
    }
#endif
    for (; i < d; ++i) acc[i] = fmaf(weight, v[i], acc[i]);
}

static inline void rt_neon_paged_attn_accum4_f32(float *acc,
                                                 const float *v0, const float *v1,
                                                 const float *v2, const float *v3,
                                                 float p0, float p1, float p2, float p3,
                                                 int64_t d) {
    int64_t i = 0;
#if defined(__aarch64__)
    for (; i + 4 <= d; i += 4) {
        float32x4_t vo = vld1q_f32(acc + i);
        vo = vfmaq_n_f32(vo, vld1q_f32(v0 + i), p0);
        vo = vfmaq_n_f32(vo, vld1q_f32(v1 + i), p1);
        vo = vfmaq_n_f32(vo, vld1q_f32(v2 + i), p2);
        vo = vfmaq_n_f32(vo, vld1q_f32(v3 + i), p3);
        vst1q_f32(acc + i, vo);
    }
#endif
    for (; i < d; ++i) {
        float t = acc[i];
        t = fmaf(p0, v0[i], t);
        t = fmaf(p1, v1[i], t);
        t = fmaf(p2, v2[i], t);
        t = fmaf(p3, v3[i], t);
        acc[i] = t;
    }
}

/* Single-head PagedAttention with online softmax and FP64 fallback for non-finite
 * intermediate scores or accumulator overflow. Matches rt_paged_attn_head in rt_ops.h. */
static inline void rt_neon_paged_attn_head_f32(const float *q_row,
                                               const float *k_pool, const float *v_pool,
                                               const int32_t *bt_row,
                                               int64_t n_kv_heads, int64_t kv_h,
                                               int64_t block_size, int64_t D,
                                               int64_t k_limit, float scale,
                                               float *out_row) {
    if (D <= 0) return;
    if (k_limit <= 0) {
        for (int64_t d = 0; d < D; ++d) out_row[d] = 0.0f;
        return;
    }

    float m = -INFINITY;
    float l = 0.0f;
    bool need_f64 = false;
    for (int64_t d = 0; d < D; ++d) out_row[d] = 0.0f;

    int64_t kp = 0;
    while (kp < k_limit) {
        int64_t blk_idx = kp / block_size;
        int64_t slot0 = kp % block_size;
        int64_t phys = (int64_t)bt_row[blk_idx];
        int64_t rem_in_blk = block_size - slot0;
        int64_t take = (k_limit - kp < rem_in_blk) ? (k_limit - kp) : rem_in_blk;
        int64_t base_off = ((phys * n_kv_heads + kv_h) * block_size + slot0) * D;

        int64_t t = 0;
        for (; t + 4 <= take; t += 4) {
            const float *k0 = k_pool + base_off + (t + 0) * D;
            const float *k1 = k_pool + base_off + (t + 1) * D;
            const float *k2 = k_pool + base_off + (t + 2) * D;
            const float *k3 = k_pool + base_off + (t + 3) * D;
            float s0, s1, s2, s3;
            rt_neon_paged_attn_dot4_f32(q_row, k0, k1, k2, k3, D, &s0, &s1, &s2, &s3);
            s0 *= scale; s1 *= scale; s2 *= scale; s3 *= scale;
            if (!isfinite(s0) || !isfinite(s1) || !isfinite(s2) || !isfinite(s3)) {
                need_f64 = true;
                break;
            }
            float m_blk = s0;
            if (s1 > m_blk) m_blk = s1;
            if (s2 > m_blk) m_blk = s2;
            if (s3 > m_blk) m_blk = s3;
            float m_new = (m_blk > m) ? m_blk : m;
            float alpha = (l == 0.0f) ? 0.0f : expf(m - m_new);
            float p0 = expf(s0 - m_new), p1 = expf(s1 - m_new);
            float p2 = expf(s2 - m_new), p3 = expf(s3 - m_new);
            if (l > 0.0f && alpha != 1.0f) rt_neon_paged_attn_scale_f32(out_row, alpha, D);
            const float *v0 = v_pool + base_off + (t + 0) * D;
            const float *v1 = v_pool + base_off + (t + 1) * D;
            const float *v2 = v_pool + base_off + (t + 2) * D;
            const float *v3 = v_pool + base_off + (t + 3) * D;
            rt_neon_paged_attn_accum4_f32(out_row, v0, v1, v2, v3, p0, p1, p2, p3, D);
            l = l * alpha + (p0 + p1 + p2 + p3);
            m = m_new;
        }
        if (need_f64) break;
        for (; t < take; ++t) {
            const float *kt = k_pool + base_off + t * D;
            const float *vt = v_pool + base_off + t * D;
            float s = rt_neon_paged_attn_dot_f32(q_row, kt, D) * scale;
            if (!isfinite(s)) {
                need_f64 = true;
                break;
            }
            float m_new = (s > m) ? s : m;
            float alpha = (l == 0.0f) ? 0.0f : expf(m - m_new);
            float p = expf(s - m_new);
            if (l > 0.0f && alpha != 1.0f) rt_neon_paged_attn_scale_f32(out_row, alpha, D);
            rt_neon_paged_attn_accum_f32(out_row, vt, p, D);
            l = l * alpha + p;
            m = m_new;
        }
        if (need_f64) break;
        kp += take;
    }

    if (!need_f64 && l > 0.0f && isfinite(l)) {
        bool all_fin = true;
        for (int64_t d = 0; d < D; ++d) {
            if (!isfinite(out_row[d])) {
                all_fin = false;
                break;
            }
        }
        if (all_fin) {
            rt_neon_paged_attn_scale_f32(out_row, 1.0f / l, D);
            return;
        }
    }

    /* Wide FP64 recovery path for masked -Inf scores or f32 overflow. */
    double dm = -INFINITY;
    double dl = 0.0;
    /* Use fixed stack chunking over D so arbitrary head_dim needs zero malloc. */
    enum { CHUNK = 64 };
    double acc[CHUNK];
    for (int64_t d0 = 0; d0 < D; d0 += CHUNK) {
        int64_t dc = (D - d0 < CHUNK) ? (D - d0) : CHUNK;
        dm = -INFINITY;
        dl = 0.0;
        for (int64_t c = 0; c < dc; ++c) acc[c] = 0.0;
        for (int64_t p = 0; p < k_limit; ++p) {
            int64_t phys = (int64_t)bt_row[p / block_size];
            int64_t kv_off = ((phys * n_kv_heads + kv_h) * block_size + (p % block_size)) * D;
            double dot = 0.0;
            for (int64_t d = 0; d < D; ++d) {
                dot += (double)q_row[d] * (double)k_pool[kv_off + d];
            }
            double s = dot * (double)scale;
            if (s == -INFINITY) continue;
            if (!isfinite(s)) {
                dl = NAN;
                break;
            }
            const float *v = v_pool + kv_off + d0;
            if (dl == 0.0) {
                dm = s;
                dl = 1.0;
                for (int64_t c = 0; c < dc; ++c) acc[c] = (double)v[c];
            } else {
                double m_new = (s > dm) ? s : dm;
                double alpha = (dm == m_new) ? 1.0 : exp(dm - m_new);
                double pr = (s == m_new) ? 1.0 : exp(s - m_new);
                dl = dl * alpha + pr;
                for (int64_t c = 0; c < dc; ++c) acc[c] = acc[c] * alpha + pr * (double)v[c];
                dm = m_new;
            }
        }
        if (dl > 0.0) {
            for (int64_t c = 0; c < dc; ++c) out_row[d0 + c] = (float)(acc[c] / dl);
        } else {
            float empty = isnan(dl) ? (float)NAN : 0.0f;
            for (int64_t c = 0; c < dc; ++c) out_row[d0 + c] = empty;
        }
    }
}

#endif /* ALIEN_ML_RT_NEON_OPS_H */
