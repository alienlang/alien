#ifndef ALIEN_ML_RT_NEON_OPS_H
#define ALIEN_ML_RT_NEON_OPS_H

/* -------------------------------------------------------------------------
 * AArch64 NEON + optional ARMv8.2-A DotProd (SDOT) ML kernels (thin C + NEON shell).
 *
 * All portable scalar fallbacks, bit-level IEEE-754 RNE i32, arbitrary-K int64 SDOT,
 * Q8/Q4 overflow recovery, and PagedAttention wide FP64 recovery live in freestanding
 * Typed Alien-S (ext/ml/kernels/rt_neon_leaves.aln). Irreducible #if defined(__aarch64__)
 * arm_neon.h SIMD microkernels and native C11 FMA loops stay here for zero perf regression.
 * ------------------------------------------------------------------------- */

#include <float.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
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

_Static_assert(sizeof(float) == 4 && _Alignof(float) == 4 &&
               sizeof(double) == 8 && _Alignof(double) == 8 &&
               sizeof(int32_t) == 4 && sizeof(int8_t) == 1,
               "IEEE-754 binary32/binary64 and element widths must match rt_neon_leaves.aln");

#ifdef ALIEN_ML_HAVE_NEON_GEMM_LEAVES
extern int64_t neon_as_rne_i32(int64_t u);
extern int64_t neon_as_act_scalar_f32(int64_t u, int64_t kind);
extern int64_t neon_as_sdot_i8_i64(const uint8_t *a, const uint8_t *b, int64_t k);
extern int64_t neon_as_q8_sdot_gemv_f32(const uint8_t *aq, const uint8_t *wq, const uint32_t *w_scales, uint32_t *out, const int64_t *args);
extern int64_t neon_as_sum_f64_from_f32(const uint32_t *x, int64_t n);
extern int64_t neon_as_sumsq_f64_from_f32(const uint32_t *x, int64_t n);
extern int64_t neon_as_csumsq_f64_from_f32(const uint32_t *x, int64_t n, int64_t mean_bits);
extern int64_t neon_as_fdot_f32(const uint32_t *a, const uint32_t *b, int64_t n);
extern int64_t neon_as_gemv_f32_range(const uint32_t *a, const uint32_t *b, uint32_t *c, const int64_t *args);
extern int64_t neon_as_dot_q8_f32_row(const uint32_t *a, const uint8_t *w, int64_t k);
extern int64_t neon_as_scale_q8_dot(int64_t dot_u32, int64_t scale_u32, const uint32_t *a, const uint8_t *w, int64_t k);
extern int64_t neon_as_q8_0_gemv_f32(const uint32_t *a, const uint8_t *w, const uint32_t *scales, uint32_t *out, int64_t n, int64_t k);
extern int64_t neon_as_dot_q4_group_f32(const uint32_t *ag, const uint8_t *wg, int64_t gsz);
extern int64_t neon_as_q4_finish_f32(int64_t y_u32, const uint32_t *a, const uint8_t *w, const uint32_t *s, int64_t ng, int64_t gsz);
extern int64_t neon_as_q4_g32_gemv_f32(const uint32_t *a, const uint8_t *w, const uint32_t *scales, uint32_t *out, const int64_t *args);
extern int64_t neon_as_rmsnorm_f32(const uint32_t *x, const uint32_t *w, uint32_t *y, int64_t rows, int64_t d, int64_t eps_u32);
extern int64_t neon_as_layernorm_f32(const uint32_t *x, const uint32_t *w, const uint32_t *b, uint32_t *y, const int64_t *args);
extern int64_t neon_as_softmax_f32(const uint32_t *x, uint32_t *y, int64_t rows, int64_t d);
extern int64_t neon_as_act_unary_f32(const uint32_t *x, uint32_t *y, int64_t n, int64_t kind);
extern int64_t neon_as_silu_mul_f32(const uint32_t *gate, const uint32_t *up, uint32_t *y, int64_t n);
extern int64_t neon_as_rope_f32(const uint32_t *x, const uint32_t *cos_t, const uint32_t *sin_t, uint32_t *y, const int64_t *args);
extern int64_t neon_as_paged_attn_dot_f32(const uint32_t *q, const uint32_t *k, int64_t d);
extern int64_t neon_as_paged_attn_scale_f32(uint32_t *acc, int64_t alpha_u32, int64_t d);
extern int64_t neon_as_paged_attn_accum_f32(uint32_t *acc, const uint32_t *v, int64_t w_u32, int64_t d);
extern int64_t neon_as_paged_attn_head_f32(const uint32_t *q, const uint32_t *kp, const uint32_t *vp, const uint32_t *bt, uint32_t *out, const int64_t *args);
extern int64_t neon_as_paged_attn_f64_chunk(const uint32_t *q, const uint32_t *kp, const uint32_t *vp, const uint32_t *bt, uint64_t *acc, const int64_t *args);
#else
#error "ext/ml/rt_neon_ops.h requires -DALIEN_ML_HAVE_NEON_GEMM_LEAVES + rt_neon_leaves.o"
#endif

/* -------------------------------------------------------------------------
 * 0. Capability probe & bit-level helpers (scalar logic delegates to Alien-S)
 * ------------------------------------------------------------------------- */

static inline bool rt_neon_has_dotprod(void) {
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
    return true;
#elif defined(__aarch64__) && defined(__linux__)
    return (getauxval(AT_HWCAP) & HWCAP_ASIMDDP) != 0;
#elif defined(__aarch64__) && defined(__APPLE__)
    int val = 0; size_t sz = sizeof(val);
    return sysctlbyname("hw.optional.arm.FEAT_DotProd", &val, &sz, NULL, 0) == 0 && val != 0;
#else
    return false;
#endif
}

static inline uint32_t rt_neon_f32_bits(float x) { uint32_t u = 0; memcpy(&u, &x, 4); return u; }
static inline float rt_neon_bits_f32(uint32_t u) { float x = 0.0f; memcpy(&x, &u, 4); return x; }
static inline uint64_t rt_neon_f64_bits(double x) { uint64_t u = 0; memcpy(&u, &x, 8); return u; }
static inline double rt_neon_bits_f64(uint64_t u) { double x = 0.0; memcpy(&x, &u, 8); return x; }

static inline int32_t rt_neon_rne_i32(float x) {
    return (int32_t)neon_as_rne_i32((int64_t)rt_neon_f32_bits(x));
}
static inline float rt_neon_sigmoid_scalar_f32(float x) {
    return rt_neon_bits_f32((uint32_t)neon_as_act_scalar_f32((int64_t)rt_neon_f32_bits(x), 0));
}
static inline float rt_neon_silu_scalar_f32(float x) {
    return rt_neon_bits_f32((uint32_t)neon_as_act_scalar_f32((int64_t)rt_neon_f32_bits(x), 1));
}
static inline float rt_neon_gelu_scalar_f32(float x) {
    return rt_neon_bits_f32((uint32_t)neon_as_act_scalar_f32((int64_t)rt_neon_f32_bits(x), 2));
}
static inline float rt_neon_gelu_tanh_scalar_f32(float x) {
    return rt_neon_bits_f32((uint32_t)neon_as_act_scalar_f32((int64_t)rt_neon_f32_bits(x), 3));
}

/* -------------------------------------------------------------------------
 * 1. NEON vector math primitives (AArch64 SIMD only)
 * ------------------------------------------------------------------------- */

#if defined(__aarch64__)
static inline float32x4_t rt_neon_exp_poly_f32x4(float32x4_t x) {
    float32x4_t fx = vrndnq_f32(vmulq_f32(x, vdupq_n_f32(1.44269504088896341f)));
    float32x4_t r = vsubq_f32(vsubq_f32(x, vmulq_f32(fx, vdupq_n_f32(0.693359375f))),
                              vmulq_f32(fx, vdupq_n_f32(-2.12194440e-4f)));
    float32x4_t p = vaddq_f32(vmulq_f32(vdupq_n_f32(1.3888889e-3f), r), vdupq_n_f32(8.3333338e-3f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(4.1666668e-2f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(1.6666667e-1f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(5.0000000e-1f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(1.0f));
    p = vaddq_f32(vmulq_f32(p, r), vdupq_n_f32(1.0f));
    int32x4_t pow2i = vshlq_n_s32(vaddq_s32(vcvtq_s32_f32(fx), vdupq_n_s32(127)), 23);
    return vmulq_f32(p, vreinterpretq_f32_s32(pow2i));
}

/* True if any lane has |x| > lim or is NaN (bitwise compare avoids FE_INVALID). */
static inline bool rt_neon_any_out_of_range_f32x4(float32x4_t vx, float lim) {
    uint32x4_t abits = vandq_u32(vreinterpretq_u32_f32(vx), vdupq_n_u32(0x7fffffffu));
    return vmaxvq_u32(vcgtq_u32(abits, vdupq_n_u32(rt_neon_f32_bits(lim)))) != 0u;
}

static inline float32x4_t rt_neon_exp_safe_f32x4(float32x4_t vx) {
    if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vx, 87.0f), 1)) return rt_neon_exp_poly_f32x4(vx);
    float tmp[4]; vst1q_f32(tmp, vx);
    for (int i = 0; i < 4; ++i) tmp[i] = expf(tmp[i]);
    return vld1q_f32(tmp);
}

static inline float32x4_t rt_neon_sigmoid_poly_f32x4(float32x4_t vx) {
    const float32x4_t vone = vdupq_n_f32(1.0f);
    float32x4_t e = rt_neon_exp_poly_f32x4(vnegq_f32(vabsq_f32(vx)));
    float32x4_t inv = vdivq_f32(vone, vaddq_f32(vone, e));
    return vbslq_f32(vcltq_f32(vx, vdupq_n_f32(0.0f)), vmulq_f32(e, inv), inv);
}
#endif

/* -------------------------------------------------------------------------
 * 2. Wide FP64 reductions over FP32 arrays & basic FP32 dot product
 * ------------------------------------------------------------------------- */

static inline double rt_neon_sum_f64_from_f32(const float *x, int64_t n) {
#if defined(__aarch64__)
    int64_t i = 0;
    float64x2_t v0 = vdupq_n_f64(0.0), v1 = vdupq_n_f64(0.0);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        v0 = vaddq_f64(v0, vcvt_f64_f32(vget_low_f32(vx)));
        v1 = vaddq_f64(v1, vcvt_f64_f32(vget_high_f32(vx)));
    }
    double acc = vaddvq_f64(vaddq_f64(v0, v1));
    for (; i < n; ++i) acc += (double)x[i];
    return acc;
#else
    return rt_neon_bits_f64((uint64_t)neon_as_sum_f64_from_f32((const uint32_t *)(const void *)x, n));
#endif
}

static inline double rt_neon_sumsq_f64_from_f32(const float *x, int64_t n) {
#if defined(__aarch64__)
    int64_t i = 0;
    float64x2_t v0 = vdupq_n_f64(0.0), v1 = vdupq_n_f64(0.0);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        float64x2_t d0 = vcvt_f64_f32(vget_low_f32(vx)), d1 = vcvt_f64_f32(vget_high_f32(vx));
        v0 = vfmaq_f64(v0, d0, d0); v1 = vfmaq_f64(v1, d1, d1);
    }
    double acc = vaddvq_f64(vaddq_f64(v0, v1));
    for (; i < n; ++i) { double d = (double)x[i]; acc += d * d; }
    return acc;
#else
    return rt_neon_bits_f64((uint64_t)neon_as_sumsq_f64_from_f32((const uint32_t *)(const void *)x, n));
#endif
}

static inline double rt_neon_csumsq_f64_from_f32(const float *x, int64_t n, double mean) {
#if defined(__aarch64__)
    int64_t i = 0;
    float64x2_t vmean = vdupq_n_f64(mean), v0 = vdupq_n_f64(0.0), v1 = vdupq_n_f64(0.0);
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        float64x2_t d0 = vsubq_f64(vcvt_f64_f32(vget_low_f32(vx)), vmean);
        float64x2_t d1 = vsubq_f64(vcvt_f64_f32(vget_high_f32(vx)), vmean);
        v0 = vfmaq_f64(v0, d0, d0); v1 = vfmaq_f64(v1, d1, d1);
    }
    double acc = vaddvq_f64(vaddq_f64(v0, v1));
    for (; i < n; ++i) { double d = (double)x[i] - mean; acc += d * d; }
    return acc;
#else
    return rt_neon_bits_f64((uint64_t)neon_as_csumsq_f64_from_f32((const uint32_t *)(const void *)x, n,
                                                                  (int64_t)rt_neon_f64_bits(mean)));
#endif
}

static inline float rt_neon_fdot_f32(const float *a, const float *b, int64_t n) {
#if defined(__aarch64__)
    int64_t i = 0;
    float32x4_t s0 = vdupq_n_f32(0.0f), s1 = vdupq_n_f32(0.0f), s2 = vdupq_n_f32(0.0f), s3 = vdupq_n_f32(0.0f);
    for (; i + 16 <= n; i += 16) {
        s0 = vfmaq_f32(s0, vld1q_f32(a + i), vld1q_f32(b + i));
        s1 = vfmaq_f32(s1, vld1q_f32(a + i + 4), vld1q_f32(b + i + 4));
        s2 = vfmaq_f32(s2, vld1q_f32(a + i + 8), vld1q_f32(b + i + 8));
        s3 = vfmaq_f32(s3, vld1q_f32(a + i + 12), vld1q_f32(b + i + 12));
    }
    s0 = vaddq_f32(vaddq_f32(s0, s1), vaddq_f32(s2, s3));
    for (; i + 4 <= n; i += 4) s0 = vfmaq_f32(s0, vld1q_f32(a + i), vld1q_f32(b + i));
    float acc = vaddvq_f32(s0);
    for (; i < n; ++i) acc = fmaf(a[i], b[i], acc);
    return acc;
#else
    return rt_neon_bits_f32((uint32_t)neon_as_fdot_f32((const uint32_t *)(const void *)a,
                                                       (const uint32_t *)(const void *)b, n));
#endif
}

/* -------------------------------------------------------------------------
 * 3. FP32 GEMV and GEMM (8x4/4x4 NEON on AArch64; Typed Alien-S portable)
 * ------------------------------------------------------------------------- */

static inline void rt_neon_gemv_f32_range(const float *A, const float *B, float *C,
                                          int64_t N, int64_t K, bool trans_b,
                                          int64_t n0, int64_t n1) {
#if defined(__aarch64__)
    if (n0 >= n1) return;
    if (K <= 0) { for (int64_t j = n0; j < n1; ++j) C[j] = 0.0f; return; }
    int64_t jc = n0;
    if (!trans_b) {
        for (; jc + 16 <= n1; jc += 16) {
            float32x4_t r0 = vdupq_n_f32(0.0f), r1 = vdupq_n_f32(0.0f), r2 = vdupq_n_f32(0.0f), r3 = vdupq_n_f32(0.0f);
            for (int64_t k = 0; k < K; ++k) {
                const float *bk = B + k * N + jc; float ak = A[k];
                r0 = vfmaq_n_f32(r0, vld1q_f32(bk), ak); r1 = vfmaq_n_f32(r1, vld1q_f32(bk + 4), ak);
                r2 = vfmaq_n_f32(r2, vld1q_f32(bk + 8), ak); r3 = vfmaq_n_f32(r3, vld1q_f32(bk + 12), ak);
            }
            vst1q_f32(C + jc, r0); vst1q_f32(C + jc + 4, r1); vst1q_f32(C + jc + 8, r2); vst1q_f32(C + jc + 12, r3);
        }
        for (; jc + 4 <= n1; jc += 4) {
            float32x4_t r0 = vdupq_n_f32(0.0f);
            for (int64_t k = 0; k < K; ++k) r0 = vfmaq_n_f32(r0, vld1q_f32(B + k * N + jc), A[k]);
            vst1q_f32(C + jc, r0);
        }
        for (; jc < n1; ++jc) {
            float acc = 0.0f; for (int64_t k = 0; k < K; ++k) acc = fmaf(A[k], B[k * N + jc], acc);
            C[jc] = acc;
        }
    } else {
        for (; jc + 4 <= n1; jc += 4) {
            const float *b0 = B + jc * K, *b1 = B + (jc + 1) * K, *b2 = B + (jc + 2) * K, *b3 = B + (jc + 3) * K;
            float32x4_t s0 = vdupq_n_f32(0.0f), s1 = vdupq_n_f32(0.0f), s2 = vdupq_n_f32(0.0f), s3 = vdupq_n_f32(0.0f);
            int64_t k = 0;
            for (; k + 4 <= K; k += 4) {
                float32x4_t va = vld1q_f32(A + k);
                s0 = vfmaq_f32(s0, va, vld1q_f32(b0 + k)); s1 = vfmaq_f32(s1, va, vld1q_f32(b1 + k));
                s2 = vfmaq_f32(s2, va, vld1q_f32(b2 + k)); s3 = vfmaq_f32(s3, va, vld1q_f32(b3 + k));
            }
            float a0 = vaddvq_f32(s0), a1 = vaddvq_f32(s1), a2 = vaddvq_f32(s2), a3 = vaddvq_f32(s3);
            for (; k < K; ++k) {
                float ak = A[k];
                a0 = fmaf(ak, b0[k], a0); a1 = fmaf(ak, b1[k], a1); a2 = fmaf(ak, b2[k], a2); a3 = fmaf(ak, b3[k], a3);
            }
            C[jc] = a0; C[jc + 1] = a1; C[jc + 2] = a2; C[jc + 3] = a3;
        }
        for (; jc < n1; ++jc) C[jc] = rt_neon_fdot_f32(A, B + jc * K, K);
    }
#else
    int64_t args[5] = { N, K, trans_b ? 1 : 0, n0, n1 };
    (void)neon_as_gemv_f32_range((const uint32_t *)(const void *)A, (const uint32_t *)(const void *)B,
                                 (uint32_t *)(void *)C, args);
#endif
}

static inline void rt_neon_gemv_f32(const float *A, const float *B, float *C,
                                    int64_t N, int64_t K, bool trans_b) {
    rt_neon_gemv_f32_range(A, B, C, N, K, trans_b, 0, N);
}

#if defined(__aarch64__)
static inline void rt_neon_gemm_mr8_nr4(const float *a, int64_t lda, const float *bp,
                                        float *c, int64_t ldc, int64_t kc, bool first_k) {
    const float32x4_t z = vdupq_n_f32(0.0f);
    float *c0 = c, *c1 = c + ldc, *c2 = c + 2 * ldc, *c3 = c + 3 * ldc;
    float *c4 = c + 4 * ldc, *c5 = c + 5 * ldc, *c6 = c + 6 * ldc, *c7 = c + 7 * ldc;
    const float *a0 = a, *a1 = a + lda, *a2 = a + 2 * lda, *a3 = a + 3 * lda;
    const float *a4 = a + 4 * lda, *a5 = a + 5 * lda, *a6 = a + 6 * lda, *a7 = a + 7 * lda;
    float32x4_t r0 = first_k ? z : vld1q_f32(c0), r1 = first_k ? z : vld1q_f32(c1);
    float32x4_t r2 = first_k ? z : vld1q_f32(c2), r3 = first_k ? z : vld1q_f32(c3);
    float32x4_t r4 = first_k ? z : vld1q_f32(c4), r5 = first_k ? z : vld1q_f32(c5);
    float32x4_t r6 = first_k ? z : vld1q_f32(c6), r7 = first_k ? z : vld1q_f32(c7);
    for (int64_t j = 0; j < kc; ++j) {
        float32x4_t bv = vld1q_f32(bp + j * 4);
        r0 = vfmaq_n_f32(r0, bv, a0[j]); r1 = vfmaq_n_f32(r1, bv, a1[j]);
        r2 = vfmaq_n_f32(r2, bv, a2[j]); r3 = vfmaq_n_f32(r3, bv, a3[j]);
        r4 = vfmaq_n_f32(r4, bv, a4[j]); r5 = vfmaq_n_f32(r5, bv, a5[j]);
        r6 = vfmaq_n_f32(r6, bv, a6[j]); r7 = vfmaq_n_f32(r7, bv, a7[j]);
    }
    vst1q_f32(c0, r0); vst1q_f32(c1, r1); vst1q_f32(c2, r2); vst1q_f32(c3, r3);
    vst1q_f32(c4, r4); vst1q_f32(c5, r5); vst1q_f32(c6, r6); vst1q_f32(c7, r7);
}

static inline void rt_neon_gemm_mr4_nr4(const float *a, int64_t lda, const float *bp,
                                        float *c, int64_t ldc, int64_t kc, bool first_k) {
    const float32x4_t z = vdupq_n_f32(0.0f);
    float *c0 = c, *c1 = c + ldc, *c2 = c + 2 * ldc, *c3 = c + 3 * ldc;
    const float *a0 = a, *a1 = a + lda, *a2 = a + 2 * lda, *a3 = a + 3 * lda;
    float32x4_t r0 = first_k ? z : vld1q_f32(c0), r1 = first_k ? z : vld1q_f32(c1);
    float32x4_t r2 = first_k ? z : vld1q_f32(c2), r3 = first_k ? z : vld1q_f32(c3);
    for (int64_t j = 0; j < kc; ++j) {
        float32x4_t bv = vld1q_f32(bp + j * 4);
        r0 = vfmaq_n_f32(r0, bv, a0[j]); r1 = vfmaq_n_f32(r1, bv, a1[j]);
        r2 = vfmaq_n_f32(r2, bv, a2[j]); r3 = vfmaq_n_f32(r3, bv, a3[j]);
    }
    vst1q_f32(c0, r0); vst1q_f32(c1, r1); vst1q_f32(c2, r2); vst1q_f32(c3, r3);
}
#endif

static inline void rt_neon_gemm_f32_tile(const float *A, const float *B, float *C,
                                         int64_t M, int64_t N, int64_t K,
                                         bool trans_a, bool trans_b,
                                         int64_t m0, int64_t m1, int64_t n0, int64_t n1) {
    if (m0 >= m1 || n0 >= n1) return;
    if (K <= 0) {
        for (int64_t m = m0; m < m1; ++m) for (int64_t n = n0; n < n1; ++n) C[m * N + n] = 0.0f;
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
                for (int64_t j = 0; j < kc; ++j) vst1q_f32(packB + j * 4, vld1q_f32(B + (pc + j) * N + jc));
                int64_t ic = m0;
                for (; ic + 8 <= m1; ic += 8) rt_neon_gemm_mr8_nr4(A + ic * K + pc, K, packB, C + ic * N + jc, N, kc, first_k);
                for (; ic + 4 <= m1; ic += 4) rt_neon_gemm_mr4_nr4(A + ic * K + pc, K, packB, C + ic * N + jc, N, kc, first_k);
                for (; ic < m1; ++ic) {
                    float *cr = C + ic * N + jc; const float *ar = A + ic * K + pc;
                    float32x4_t r0 = first_k ? vdupq_n_f32(0.0f) : vld1q_f32(cr);
                    for (int64_t j = 0; j < kc; ++j) r0 = vfmaq_n_f32(r0, vld1q_f32(packB + j * 4), ar[j]);
                    vst1q_f32(cr, r0);
                }
            }
            for (; jc < n1; ++jc)
                for (int64_t ic = m0; ic < m1; ++ic) {
                    float acc = first_k ? 0.0f : C[ic * N + jc];
                    const float *ar = A + ic * K + pc;
                    for (int64_t j = 0; j < kc; ++j) acc = fmaf(ar[j], B[(pc + j) * N + jc], acc);
                    C[ic * N + jc] = acc;
                }
        }
        return;
    }
    if (!trans_a && trans_b) {
        for (int64_t ic = m0; ic < m1; ++ic) rt_neon_gemv_f32_range(A + ic * K, B, C + ic * N, N, K, true, n0, n1);
        return;
    }
#endif
    /* General portable / transposed fallback (exact m-k-n row-contiguous B walk for !trans_b). */
    if (!trans_b) {
        for (int64_t m = m0; m < m1; ++m)
            for (int64_t n = n0; n < n1; ++n) C[m * N + n] = 0.0f;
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
                                    int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b) {
    rt_neon_gemm_f32_tile(A, B, C, M, N, K, trans_a, trans_b, 0, M, 0, N);
}

/* -------------------------------------------------------------------------
 * 4. Q8_0 Dequant-GEMV / GEMM and SDOT Int8xInt8 GEMV / GEMM
 * ------------------------------------------------------------------------- */

static inline float rt_neon_scale_q8_dot(float dot, float scale, const float *a, const int8_t *w, int64_t k) {
    float y = dot * scale;
    if (isfinite(y)) return y;
    return rt_neon_bits_f32((uint32_t)neon_as_scale_q8_dot((int64_t)rt_neon_f32_bits(dot),
                                                           (int64_t)rt_neon_f32_bits(scale),
                                                           (const uint32_t *)(const void *)a,
                                                           (const uint8_t *)w, k));
}

static inline float rt_neon_dot_q8_f32_row(const float *a, const int8_t *w, int64_t k) {
#if defined(__aarch64__)
    int64_t j = 0;
    float32x4_t s0 = vdupq_n_f32(0.0f), s1 = vdupq_n_f32(0.0f), s2 = vdupq_n_f32(0.0f), s3 = vdupq_n_f32(0.0f);
    for (; j + 16 <= k; j += 16) {
        int8x16_t w8 = vld1q_s8(w + j);
        int16x8_t wlo = vmovl_s8(vget_low_s8(w8)), whi = vmovl_s8(vget_high_s8(w8));
        s0 = vfmaq_f32(s0, vld1q_f32(a + j),      vcvtq_f32_s32(vmovl_s16(vget_low_s16(wlo))));
        s1 = vfmaq_f32(s1, vld1q_f32(a + j + 4),  vcvtq_f32_s32(vmovl_s16(vget_high_s16(wlo))));
        s2 = vfmaq_f32(s2, vld1q_f32(a + j + 8),  vcvtq_f32_s32(vmovl_s16(vget_low_s16(whi))));
        s3 = vfmaq_f32(s3, vld1q_f32(a + j + 12), vcvtq_f32_s32(vmovl_s16(vget_high_s16(whi))));
    }
    float acc = vaddvq_f32(vaddq_f32(vaddq_f32(s0, s1), vaddq_f32(s2, s3)));
    for (; j < k; ++j) acc = fmaf(a[j], (float)w[j], acc);
    return acc;
#else
    return rt_neon_bits_f32((uint32_t)neon_as_dot_q8_f32_row((const uint32_t *)(const void *)a,
                                                             (const uint8_t *)w, k));
#endif
}

#if defined(__aarch64__)
static inline float32x4_t rt_neon_q8_acc16(float32x4_t c, float32x4_t a0, float32x4_t a1,
                                           float32x4_t a2, float32x4_t a3, const int8_t *w) {
    int8x16_t b = vld1q_s8(w);
    int16x8_t lo = vmovl_s8(vget_low_s8(b)), hi = vmovl_s8(vget_high_s8(b));
    c = vfmaq_f32(c, a0, vcvtq_f32_s32(vmovl_s16(vget_low_s16(lo))));
    c = vfmaq_f32(c, a1, vcvtq_f32_s32(vmovl_s16(vget_high_s16(lo))));
    c = vfmaq_f32(c, a2, vcvtq_f32_s32(vmovl_s16(vget_low_s16(hi))));
    return vfmaq_f32(c, a3, vcvtq_f32_s32(vmovl_s16(vget_high_s16(hi))));
}
#endif

static inline void rt_neon_q8_0_gemv_f32(const float *a, const int8_t *w, const float *scales,
                                         float *out, int64_t N, int64_t K) {
#if defined(__aarch64__)
    if (N <= 0) return;
    if (K <= 0) { for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f * scales[ni]; return; }
    int64_t ni = 0;
    for (; ni + 4 <= N; ni += 4) {
        const int8_t *w0 = w + ni * K, *w1 = w + (ni + 1) * K, *w2 = w + (ni + 2) * K, *w3 = w + (ni + 3) * K;
        float32x4_t c0 = vdupq_n_f32(0.0f), c1 = vdupq_n_f32(0.0f), c2 = vdupq_n_f32(0.0f), c3 = vdupq_n_f32(0.0f);
        int64_t j = 0;
        for (; j + 16 <= K; j += 16) {
            float32x4_t a0 = vld1q_f32(a + j), a1 = vld1q_f32(a + j + 4), a2 = vld1q_f32(a + j + 8), a3 = vld1q_f32(a + j + 12);
            c0 = rt_neon_q8_acc16(c0, a0, a1, a2, a3, w0 + j);
            c1 = rt_neon_q8_acc16(c1, a0, a1, a2, a3, w1 + j);
            c2 = rt_neon_q8_acc16(c2, a0, a1, a2, a3, w2 + j);
            c3 = rt_neon_q8_acc16(c3, a0, a1, a2, a3, w3 + j);
        }
        float r0 = vaddvq_f32(c0), r1 = vaddvq_f32(c1), r2 = vaddvq_f32(c2), r3 = vaddvq_f32(c3);
        for (; j < K; ++j) {
            float aj = a[j];
            r0 = fmaf(aj, (float)w0[j], r0); r1 = fmaf(aj, (float)w1[j], r1);
            r2 = fmaf(aj, (float)w2[j], r2); r3 = fmaf(aj, (float)w3[j], r3);
        }
        out[ni] = rt_neon_scale_q8_dot(r0, scales[ni], a, w0, K);
        out[ni + 1] = rt_neon_scale_q8_dot(r1, scales[ni + 1], a, w1, K);
        out[ni + 2] = rt_neon_scale_q8_dot(r2, scales[ni + 2], a, w2, K);
        out[ni + 3] = rt_neon_scale_q8_dot(r3, scales[ni + 3], a, w3, K);
    }
    for (; ni < N; ++ni) out[ni] = rt_neon_scale_q8_dot(rt_neon_dot_q8_f32_row(a, w + ni * K, K), scales[ni], a, w + ni * K, K);
#else
    (void)neon_as_q8_0_gemv_f32((const uint32_t *)(const void *)a, (const uint8_t *)w,
                                (const uint32_t *)(const void *)scales, (uint32_t *)(void *)out, N, K);
#endif
}

static inline void rt_neon_q8_0_gemm_f32(const float *a, const int8_t *w, const float *scales,
                                         float *out, int64_t M, int64_t N, int64_t K) {
    for (int64_t mi = 0; mi < M; ++mi) rt_neon_q8_0_gemv_f32(a + mi * K, w, scales, out + mi * N, N, K);
}

/* Quantizes an FP32 row to symmetric signed int8 using exact IEEE-754 division (vdivq_f32 / src[i] / scale).
 * Preserves the FLT_TRUE_MIN subnormal scale contract and NaN/Inf rejection bit-identically across x86/AArch64. */
static inline bool rt_neon_quantize_row_q8_s8(const float *src, int8_t *dst, int64_t n, float *out_scale) {
    if (n <= 0) {
        *out_scale = 0.0f;
        return true;
    }
    float amax = 0.0f;
    for (int64_t i = 0; i < n; ++i) {
        uint32_t ab = rt_neon_f32_bits(src[i]) & 0x7FFFFFFFu;
        if (ab >= 0x7F800000u) return false;
        float ax = rt_neon_bits_f32(ab);
        if (ax > amax) amax = ax;
    }
    if (amax == 0.0f) {
        memset(dst, 0, (size_t)n);
        *out_scale = 0.0f;
        return true;
    }
    float scale = amax / 127.0f;
    if (!(scale > 0.0f)) scale = FLT_TRUE_MIN;
    *out_scale = scale;
    int64_t i = 0;
#if defined(__aarch64__)
    float32x4_t vscale = vdupq_n_f32(scale);
    int32x4_t vlo = vdupq_n_s32(-127), vhi = vdupq_n_s32(127);
    for (; i + 4 <= n; i += 4) {
        int32x4_t q = vminq_s32(vmaxq_s32(vcvtnq_s32_f32(vdivq_f32(vld1q_f32(src + i), vscale)), vlo), vhi);
        int32_t tmp[4];
        vst1q_s32(tmp, q);
        for (int k = 0; k < 4; ++k) dst[i + k] = (int8_t)tmp[k];
    }
#endif
    for (; i < n; ++i) {
        int32_t q = rt_neon_rne_i32(src[i] / scale);
        if (q > 127) q = 127;
        else if (q < -127) q = -127;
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
#if defined(__aarch64__)
    enum { SDOT_CHUNK = 16384 };
    int64_t total = 0;
    for (int64_t base = 0; base < k; base += SDOT_CHUNK) {
        int64_t len = (k - base < SDOT_CHUNK) ? (k - base) : SDOT_CHUNK;
        const int8_t *ap = a + base, *bp = b + base;
        int64_t j = 0;
        int32x4_t v0 = vdupq_n_s32(0), v1 = vdupq_n_s32(0);
#if defined(__ARM_FEATURE_DOTPROD)
        for (; j + 32 <= len; j += 32) {
            v0 = vdotq_s32(v0, vld1q_s8(ap + j), vld1q_s8(bp + j));
            v1 = vdotq_s32(v1, vld1q_s8(ap + j + 16), vld1q_s8(bp + j + 16));
        }
        v0 = vaddq_s32(v0, v1);
        for (; j + 16 <= len; j += 16) v0 = vdotq_s32(v0, vld1q_s8(ap + j), vld1q_s8(bp + j));
        int64_t chunk_sum = (int64_t)vaddvq_s32(v0);
#else
        for (; j + 16 <= len; j += 16) {
            int8x16_t va = vld1q_s8(ap + j), vb = vld1q_s8(bp + j);
            v0 = vpadalq_s16(v0, vmull_s8(vget_low_s8(va), vget_low_s8(vb)));
            v1 = vpadalq_s16(v1, vmull_s8(vget_high_s8(va), vget_high_s8(vb)));
        }
        int64_t chunk_sum = (int64_t)vaddvq_s32(vaddq_s32(v0, v1));
#endif
        for (; j < len; ++j) chunk_sum += (int64_t)ap[j] * (int64_t)bp[j];
        total += chunk_sum;
    }
    return total;
#else
    return neon_as_sdot_i8_i64((const uint8_t *)a, (const uint8_t *)b, k);
#endif
}

static inline int32_t rt_neon_sdot_i8_row(const int8_t *a, const int8_t *b, int64_t k) {
    return (int32_t)rt_neon_sdot_i8_row_i64(a, b, k);
}

static inline void rt_neon_q8_sdot_gemv_f32(const int8_t *aq, float a_scale, const int8_t *wq,
                                            const float *w_scales, float *out, int64_t N, int64_t K) {
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
    if (N <= 0) return;
    if (K <= 0) { for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f; return; }
    enum { SDOT_CHUNK = 16384 };
    int64_t ni = 0;
    for (; ni + 4 <= N; ni += 4) {
        const int8_t *w0 = wq + ni * K, *w1 = wq + (ni + 1) * K, *w2 = wq + (ni + 2) * K, *w3 = wq + (ni + 3) * K;
        int64_t d0 = 0, d1 = 0, d2 = 0, d3 = 0;
        for (int64_t base = 0; base < K; base += SDOT_CHUNK) {
            int64_t len = (K - base < SDOT_CHUNK) ? (K - base) : SDOT_CHUNK;
            const int8_t *ap = aq + base, *p0 = w0 + base, *p1 = w1 + base, *p2 = w2 + base, *p3 = w3 + base;
            int32x4_t c0 = vdupq_n_s32(0), c1 = vdupq_n_s32(0), c2 = vdupq_n_s32(0), c3 = vdupq_n_s32(0);
            int64_t j = 0;
            for (; j + 16 <= len; j += 16) {
                int8x16_t va = vld1q_s8(ap + j);
                c0 = vdotq_s32(c0, va, vld1q_s8(p0 + j)); c1 = vdotq_s32(c1, va, vld1q_s8(p1 + j));
                c2 = vdotq_s32(c2, va, vld1q_s8(p2 + j)); c3 = vdotq_s32(c3, va, vld1q_s8(p3 + j));
            }
            d0 += (int64_t)vaddvq_s32(c0); d1 += (int64_t)vaddvq_s32(c1);
            d2 += (int64_t)vaddvq_s32(c2); d3 += (int64_t)vaddvq_s32(c3);
            for (; j < len; ++j) {
                int64_t aj = (int64_t)ap[j];
                d0 += aj * (int64_t)p0[j]; d1 += aj * (int64_t)p1[j]; d2 += aj * (int64_t)p2[j]; d3 += aj * (int64_t)p3[j];
            }
        }
        out[ni] = (float)((double)d0 * (double)a_scale * (double)w_scales[ni]);
        out[ni + 1] = (float)((double)d1 * (double)a_scale * (double)w_scales[ni + 1]);
        out[ni + 2] = (float)((double)d2 * (double)a_scale * (double)w_scales[ni + 2]);
        out[ni + 3] = (float)((double)d3 * (double)a_scale * (double)w_scales[ni + 3]);
    }
    for (; ni < N; ++ni) out[ni] = (float)((double)rt_neon_sdot_i8_row_i64(aq, wq + ni * K, K) * (double)a_scale * (double)w_scales[ni]);
#elif defined(__aarch64__)
    for (int64_t ni = 0; ni < N; ++ni)
        out[ni] = K <= 0 ? 0.0f : (float)((double)rt_neon_sdot_i8_row_i64(aq, wq + ni * K, K) * (double)a_scale * (double)w_scales[ni]);
#else
    int64_t args[3] = { N, K, (int64_t)rt_neon_f32_bits(a_scale) };
    (void)neon_as_q8_sdot_gemv_f32((const uint8_t *)aq, (const uint8_t *)wq,
                                   (const uint32_t *)(const void *)w_scales, (uint32_t *)(void *)out, args);
#endif
}

static inline void rt_neon_q8_sdot_gemm_f32(const int8_t *aq, const float *a_scales, const int8_t *wq,
                                            const float *w_scales, float *out, int64_t M, int64_t N, int64_t K) {
    for (int64_t mi = 0; mi < M; ++mi)
        rt_neon_q8_sdot_gemv_f32(aq + mi * K, a_scales[mi], wq, w_scales, out + mi * N, N, K);
}

/* -------------------------------------------------------------------------
 * 5. Q4_G32 Dequant-GEMV / GEMM / SDOT
 * ------------------------------------------------------------------------- */

static inline float rt_neon_q4_finish_f32(float y, const float *a, const uint8_t *w,
                                          const float *s, int64_t ng, int64_t gsz) {
    if (isfinite(y)) return y;
    return rt_neon_bits_f32((uint32_t)neon_as_q4_finish_f32((int64_t)rt_neon_f32_bits(y),
                                                            (const uint32_t *)(const void *)a, w,
                                                            (const uint32_t *)(const void *)s, ng, gsz));
}

static inline float rt_neon_dot_q4_group_f32(const float *ag, const uint8_t *wg, int64_t gsz) {
#if defined(__aarch64__)
    const uint8x16_t mask0f = vdupq_n_u8(0x0Fu);
    const int8x16_t bias8 = vdupq_n_s8(8);
    float32x4_t se0 = vdupq_n_f32(0.0f), se1 = vdupq_n_f32(0.0f), so0 = vdupq_n_f32(0.0f), so1 = vdupq_n_f32(0.0f);
    int64_t j = 0;
    for (; j + 32 <= gsz; j += 32) {
        uint8x16_t pk = vld1q_u8(wg + (j >> 1));
        int8x16_t qe = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(pk, mask0f)), bias8);
        int8x16_t qo = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(pk, 4)), bias8);
        int16x8_t qel = vmovl_s8(vget_low_s8(qe)), qeh = vmovl_s8(vget_high_s8(qe));
        int16x8_t qol = vmovl_s8(vget_low_s8(qo)), qoh = vmovl_s8(vget_high_s8(qo));
        float32x4x2_t a0 = vld2q_f32(ag + j);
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
    float acc = vaddvq_f32(vaddq_f32(vaddq_f32(se0, se1), vaddq_f32(so0, so1)));
    for (; j + 2 <= gsz; j += 2) {
        uint8_t b = wg[j >> 1];
        acc = fmaf(ag[j], (float)((int)(b & 0x0Fu) - 8), acc);
        acc = fmaf(ag[j + 1], (float)((int)((b >> 4) & 0x0Fu) - 8), acc);
    }
    return acc;
#else
    return rt_neon_bits_f32((uint32_t)neon_as_dot_q4_group_f32((const uint32_t *)(const void *)ag, wg, gsz));
#endif
}

static inline void rt_neon_q4_g32_gemv_f32(const float *a, const uint8_t *w, const float *scales,
                                           float *out, int64_t N, int64_t K, int64_t group_size) {
#if defined(__aarch64__)
    if (N <= 0) return;
    if (K <= 0 || group_size <= 0 || (K % group_size) != 0) {
        for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f;
        return;
    }
    int64_t ng = K / group_size, rw = K / 2, hg = group_size / 2;
    for (int64_t ni = 0; ni < N; ++ni) {
        const uint8_t *wrow = w + ni * rw; const float *srow = scales + ni * ng;
        float acc = 0.0f;
        for (int64_t g = 0; g < ng; ++g)
            acc = fmaf(rt_neon_dot_q4_group_f32(a + g * group_size, wrow + g * hg, group_size), srow[g], acc);
        out[ni] = rt_neon_q4_finish_f32(acc, a, wrow, srow, ng, group_size);
    }
#else
    int64_t args[3] = { N, K, group_size };
    (void)neon_as_q4_g32_gemv_f32((const uint32_t *)(const void *)a, w,
                                  (const uint32_t *)(const void *)scales, (uint32_t *)(void *)out, args);
#endif
}

static inline void rt_neon_q4_g32_gemm_f32(const float *a, const uint8_t *w, const float *scales,
                                           float *out, int64_t M, int64_t N, int64_t K, int64_t group_size) {
    for (int64_t mi = 0; mi < M; ++mi)
        rt_neon_q4_g32_gemv_f32(a + mi * K, w, scales, out + mi * N, N, K, group_size);
}

static inline void rt_neon_q4_g32_sdot_gemv_f32(const int8_t *aq, const float *a_scales, const uint8_t *w,
                                                const float *w_scales, float *out, int64_t N, int64_t K) {
#if defined(__aarch64__) && defined(__ARM_FEATURE_DOTPROD)
    if (N <= 0) return;
    if (K <= 0 || (K % 32) != 0) { for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f; return; }
    int64_t ng = K / 32, rw = K / 2;
    const uint8x16_t mask0f = vdupq_n_u8(0x0Fu);
    const int8x16_t bias8 = vdupq_n_s8(8);
    for (int64_t ni = 0; ni < N; ++ni) {
        const uint8_t *wrow = w + ni * rw; const float *srow = w_scales + ni * ng;
        double acc = 0.0;
        for (int64_t g = 0; g < ng; ++g) {
            uint8x16_t pk = vld1q_u8(wrow + g * 16);
            int8x16_t qe = vsubq_s8(vreinterpretq_s8_u8(vandq_u8(pk, mask0f)), bias8);
            int8x16_t qo = vsubq_s8(vreinterpretq_s8_u8(vshrq_n_u8(pk, 4)), bias8);
            int8x16_t alo = vld1q_s8(aq + g * 32), ahi = vld1q_s8(aq + g * 32 + 16);
            int32x4_t vs = vdotq_s32(vdotq_s32(vdupq_n_s32(0), vuzp1q_s8(alo, ahi), qe), vuzp2q_s8(alo, ahi), qo);
            acc += (double)vaddvq_s32(vs) * (double)a_scales[g] * (double)srow[g];
        }
        out[ni] = (float)acc;
    }
#else
    if (N <= 0) return;
    if (K <= 0 || (K % 32) != 0) {
        for (int64_t ni = 0; ni < N; ++ni) out[ni] = 0.0f;
        return;
    }
    int64_t ng = K / 32, rw = K / 2;
    for (int64_t ni = 0; ni < N; ++ni) {
        const uint8_t *wrow = w + ni * rw;
        const float *srow = w_scales + ni * ng;
        double acc = 0.0;
        for (int64_t g = 0; g < ng; ++g) {
            const uint8_t *wg = wrow + g * 16;
            const int8_t *ag = aq + g * 32;
            int32_t idot = 0;
            for (int j = 0; j < 16; ++j) {
                uint8_t pk = wg[j];
                idot += (int32_t)ag[2 * j] * ((int32_t)(pk & 0x0Fu) - 8)
                      + (int32_t)ag[2 * j + 1] * ((int32_t)(pk >> 4) - 8);
            }
            acc += (double)idot * (double)a_scales[g] * (double)srow[g];
        }
        out[ni] = (float)acc;
    }
#endif
}

/* -------------------------------------------------------------------------
 * 6. RMSNorm, LayerNorm & Softmax (NEON on AArch64; Typed Alien-S portable)
 * ------------------------------------------------------------------------- */

static inline void rt_neon_rmsnorm_f32(const float *x, const float *w, float *y,
                                       int64_t rows, int64_t D, float eps) {
#if defined(__aarch64__)
    if (rows <= 0 || D <= 0) return;
    double deps = (double)eps;
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D; float *yr = y + r * D;
        double inv = 1.0 / sqrt(rt_neon_sumsq_f64_from_f32(xr, D) / (double)D + deps);
        float64x2_t vinv = vdupq_n_f64(inv);
        int64_t j = 0;
        for (; j + 4 <= D; j += 4) {
            float32x4_t vx = vld1q_f32(xr + j);
            float64x2_t d0 = vmulq_f64(vcvt_f64_f32(vget_low_f32(vx)), vinv);
            float64x2_t d1 = vmulq_f64(vcvt_f64_f32(vget_high_f32(vx)), vinv);
            if (w) {
                float32x4_t vw = vld1q_f32(w + j);
                d0 = vmulq_f64(d0, vcvt_f64_f32(vget_low_f32(vw)));
                d1 = vmulq_f64(d1, vcvt_f64_f32(vget_high_f32(vw)));
            }
            vst1q_f32(yr + j, vcombine_f32(vcvt_f32_f64(d0), vcvt_f32_f64(d1)));
        }
        for (; j < D; ++j) { double v = (double)xr[j] * inv; if (w) v *= (double)w[j]; yr[j] = (float)v; }
    }
#else
    (void)neon_as_rmsnorm_f32((const uint32_t *)(const void *)x, (const uint32_t *)(const void *)w,
                              (uint32_t *)(void *)y, rows, D, (int64_t)rt_neon_f32_bits(eps));
#endif
}

static inline void rt_neon_layernorm_f32(const float *x, const float *w, const float *b,
                                         float *y, int64_t rows, int64_t D, float eps) {
#if defined(__aarch64__)
    if (rows <= 0 || D <= 0) return;
    double deps = (double)eps;
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D; float *yr = y + r * D;
        double mean = rt_neon_sum_f64_from_f32(xr, D) / (double)D;
        double inv = 1.0 / sqrt(rt_neon_csumsq_f64_from_f32(xr, D, mean) / (double)D + deps);
        float64x2_t vmean = vdupq_n_f64(mean), vinv = vdupq_n_f64(inv);
        int64_t j = 0;
        for (; j + 4 <= D; j += 4) {
            float32x4_t vx = vld1q_f32(xr + j);
            float64x2_t d0 = vmulq_f64(vsubq_f64(vcvt_f64_f32(vget_low_f32(vx)), vmean), vinv);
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
        for (; j < D; ++j) {
            double v = ((double)xr[j] - mean) * inv;
            if (w) v *= (double)w[j];
            if (b) v += (double)b[j];
            yr[j] = (float)v;
        }
    }
#else
    int64_t args[3] = { rows, D, (int64_t)rt_neon_f32_bits(eps) };
    (void)neon_as_layernorm_f32((const uint32_t *)(const void *)x, (const uint32_t *)(const void *)w,
                                (const uint32_t *)(const void *)b, (uint32_t *)(void *)y, args);
#endif
}

static inline void rt_neon_softmax_f32(const float *x, float *y, int64_t rows, int64_t D) {
#if defined(__aarch64__)
    if (rows <= 0 || D <= 0) return;
    for (int64_t r = 0; r < rows; ++r) {
        const float *xr = x + r * D; float *yr = y + r * D;
        float m = -INFINITY; bool has_nan = false; int64_t j = 0;
        if (D >= 4) {
            float32x4_t vmax = vdupq_n_f32(-INFINITY); uint32x4_t vnan = vdupq_n_u32(0u);
            for (; j + 4 <= D; j += 4) {
                float32x4_t vx = vld1q_f32(xr + j);
                vnan = vorrq_u32(vnan, vmvnq_u32(vceqq_f32(vx, vx)));
                vmax = vmaxq_f32(vmax, vx);
            }
            if (vmaxvq_u32(vnan) != 0u) has_nan = true;
            m = vmaxvq_f32(vmax);
        }
        for (; j < D; ++j) { float v = xr[j]; if (isnan(v)) has_nan = true; else if (v > m) m = v; }
        if (has_nan || isnan(m) || !isfinite(m)) {
            for (int64_t i = 0; i < D; ++i) yr[i] = (float)NAN;
            continue;
        }
        float32x4_t vm = vdupq_n_f32(m);
        float64x2_t vs0 = vdupq_n_f64(0.0), vs1 = vdupq_n_f64(0.0);
        j = 0;
        for (; j + 4 <= D; j += 4) {
            float32x4_t e = rt_neon_exp_safe_f32x4(vsubq_f32(vld1q_f32(xr + j), vm));
            vst1q_f32(yr + j, e);
            vs0 = vaddq_f64(vs0, vcvt_f64_f32(vget_low_f32(e)));
            vs1 = vaddq_f64(vs1, vcvt_f64_f32(vget_high_f32(e)));
        }
        double sum = vaddvq_f64(vaddq_f64(vs0, vs1));
        for (; j < D; ++j) { float e = expf(xr[j] - m); yr[j] = e; sum += (double)e; }
        double inv = 1.0 / sum; float64x2_t vinv = vdupq_n_f64(inv);
        j = 0;
        for (; j + 4 <= D; j += 4) {
            float32x4_t ve = vld1q_f32(yr + j);
            vst1q_f32(yr + j, vcombine_f32(vcvt_f32_f64(vmulq_f64(vcvt_f64_f32(vget_low_f32(ve)), vinv)),
                                           vcvt_f32_f64(vmulq_f64(vcvt_f64_f32(vget_high_f32(ve)), vinv))));
        }
        for (; j < D; ++j) yr[j] = (float)((double)yr[j] * inv);
    }
#else
    (void)neon_as_softmax_f32((const uint32_t *)(const void *)x, (uint32_t *)(void *)y, rows, D);
#endif
}

/* -------------------------------------------------------------------------
 * 7. Activations (SiLU, SwiGLU, GELU, GELU-tanh) & RoPE
 * ------------------------------------------------------------------------- */

static inline void rt_neon_silu_f32(const float *x, float *y, int64_t n) {
#if defined(__aarch64__)
    int64_t i = 0;
    for (; i + 4 <= n; i += 4) {
        float32x4_t vx = vld1q_f32(x + i);
        if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vx, 87.0f), 1))
            vst1q_f32(y + i, vmulq_f32(vx, rt_neon_sigmoid_poly_f32x4(vx)));
        else for (int k = 0; k < 4; ++k) y[i + k] = rt_neon_silu_scalar_f32(x[i + k]);
    }
    for (; i < n; ++i) y[i] = rt_neon_silu_scalar_f32(x[i]);
#else
    (void)neon_as_act_unary_f32((const uint32_t *)(const void *)x, (uint32_t *)(void *)y, n, 1);
#endif
}

static inline void rt_neon_silu_mul_f32(const float *gate, const float *up, float *y, int64_t n) {
#if defined(__aarch64__)
    int64_t i = 0;
    for (; i + 4 <= n; i += 4) {
        float32x4_t vg = vld1q_f32(gate + i), vu = vld1q_f32(up + i);
        if (__builtin_expect(!rt_neon_any_out_of_range_f32x4(vg, 87.0f), 1))
            vst1q_f32(y + i, vmulq_f32(vmulq_f32(vg, rt_neon_sigmoid_poly_f32x4(vg)), vu));
        else for (int k = 0; k < 4; ++k) y[i + k] = rt_neon_silu_scalar_f32(gate[i + k]) * up[i + k];
    }
    for (; i < n; ++i) y[i] = rt_neon_silu_scalar_f32(gate[i]) * up[i];
#else
    (void)neon_as_silu_mul_f32((const uint32_t *)(const void *)gate, (const uint32_t *)(const void *)up,
                               (uint32_t *)(void *)y, n);
#endif
}

static inline void rt_neon_gelu_f32(const float *x, float *y, int64_t n) {
#if defined(__aarch64__)
    for (int64_t i = 0; i < n; ++i) {
        uint32_t u = rt_neon_f32_bits(x[i]), ax = u & 0x7fffffffu;
        if (ax >= 0x7f800000u) y[i] = (ax > 0x7f800000u) ? x[i] : ((u >> 31) ? 0.0f : x[i]);
        else { double xd = (double)x[i]; y[i] = (float)(0.5 * xd * erfc(-xd * 0.70710678118654752440)); }
    }
#else
    (void)neon_as_act_unary_f32((const uint32_t *)(const void *)x, (uint32_t *)(void *)y, n, 2);
#endif
}

static inline void rt_neon_gelu_tanh_f32(const float *x, float *y, int64_t n) {
#if defined(__aarch64__)
    for (int64_t i = 0; i < n; ++i) {
        uint32_t u = rt_neon_f32_bits(x[i]), ax = u & 0x7fffffffu;
        if (ax >= 0x7f800000u) { y[i] = (ax > 0x7f800000u) ? x[i] : ((u >> 31) ? 0.0f : x[i]); continue; }
        double xd = (double)x[i], z = 0.79788456080286535588 * (xd + 0.044715 * xd * xd * xd);
        double e = exp(-2.0 * fabs(z));
        y[i] = (float)(xd * (z < 0.0 ? (e / (1.0 + e)) : (1.0 / (1.0 + e))));
    }
#else
    (void)neon_as_act_unary_f32((const uint32_t *)(const void *)x, (uint32_t *)(void *)y, n, 3);
#endif
}

static inline void rt_neon_rope_f32(const float *x, const float *cos_tab, const float *sin_tab,
                                    float *y, int64_t rows, int64_t S, int64_t D, bool bwd) {
#if defined(__aarch64__)
    if (rows <= 0 || S <= 0 || D <= 1) return;
    int64_t half = D / 2;
    for (int64_t r = 0; r < rows; ++r) {
        int64_t s = r % S;
        const float *xr = x + r * D, *c = cos_tab + s * half, *sn = sin_tab + s * half;
        float *yr = y + r * D;
        int64_t k = 0;
        for (; k + 4 <= half; k += 4) {
            float32x4_t x1 = vld1q_f32(xr + k), x2 = vld1q_f32(xr + half + k);
            float32x4_t vc = vld1q_f32(c + k), vs = vld1q_f32(sn + k);
            vst1q_f32(yr + k, !bwd ? vsubq_f32(vmulq_f32(x1, vc), vmulq_f32(x2, vs))
                                   : vaddq_f32(vmulq_f32(x1, vc), vmulq_f32(x2, vs)));
            vst1q_f32(yr + half + k, !bwd ? vaddq_f32(vmulq_f32(x1, vs), vmulq_f32(x2, vc))
                                          : vsubq_f32(vmulq_f32(x2, vc), vmulq_f32(x1, vs)));
        }
        for (; k < half; ++k) {
            float x1 = xr[k], x2 = xr[half + k];
            yr[k] = !bwd ? x1 * c[k] - x2 * sn[k] : x1 * c[k] + x2 * sn[k];
            yr[half + k] = !bwd ? x1 * sn[k] + x2 * c[k] : x2 * c[k] - x1 * sn[k];
        }
        if ((D & 1) != 0) yr[D - 1] = xr[D - 1];
    }
#else
    int64_t args[5] = { rows, S, D, bwd ? 1 : 0, 0 };
    (void)neon_as_rope_f32((const uint32_t *)(const void *)x, (const uint32_t *)(const void *)cos_tab,
                           (const uint32_t *)(const void *)sin_tab, (uint32_t *)(void *)y, args);
#endif
}

static inline void rt_neon_rope_interleaved_f32(const float *x, const float *cos_tab, const float *sin_tab,
                                                float *y, int64_t rows, int64_t S, int64_t D, bool bwd) {
#if defined(__aarch64__)
    if (rows <= 0 || S <= 0 || D <= 1) return;
    int64_t half = D / 2;
    for (int64_t r = 0; r < rows; ++r) {
        int64_t s = r % S;
        const float *xr = x + r * D, *c = cos_tab + s * half, *sn = sin_tab + s * half;
        float *yr = y + r * D;
        int64_t k = 0;
        for (; k + 4 <= half; k += 4) {
            float32x4x2_t xp = vld2q_f32(xr + 2 * k), yp;
            float32x4_t vc = vld1q_f32(c + k), vs = vld1q_f32(sn + k);
            yp.val[0] = !bwd ? vsubq_f32(vmulq_f32(xp.val[0], vc), vmulq_f32(xp.val[1], vs))
                             : vaddq_f32(vmulq_f32(xp.val[0], vc), vmulq_f32(xp.val[1], vs));
            yp.val[1] = !bwd ? vaddq_f32(vmulq_f32(xp.val[0], vs), vmulq_f32(xp.val[1], vc))
                             : vsubq_f32(vmulq_f32(xp.val[1], vc), vmulq_f32(xp.val[0], vs));
            vst2q_f32(yr + 2 * k, yp);
        }
        for (; k < half; ++k) {
            float x0 = xr[2 * k], x1 = xr[2 * k + 1];
            yr[2 * k] = !bwd ? x0 * c[k] - x1 * sn[k] : x0 * c[k] + x1 * sn[k];
            yr[2 * k + 1] = !bwd ? x0 * sn[k] + x1 * c[k] : x1 * c[k] - x0 * sn[k];
        }
        if ((D & 1) != 0) yr[D - 1] = xr[D - 1];
    }
#else
    int64_t args[5] = { rows, S, D, bwd ? 1 : 0, 1 };
    (void)neon_as_rope_f32((const uint32_t *)(const void *)x, (const uint32_t *)(const void *)cos_tab,
                           (const uint32_t *)(const void *)sin_tab, (uint32_t *)(void *)y, args);
#endif
}

/* -------------------------------------------------------------------------
 * 8. PagedAttention primitives & single-head online-softmax + FP64 recovery
 * ------------------------------------------------------------------------- */

static inline float rt_neon_paged_attn_dot_f32(const float *q, const float *k, int64_t d) {
#if defined(__aarch64__)
    int64_t i = 0; float32x4_t v0 = vdupq_n_f32(0.0f);
    for (; i + 4 <= d; i += 4) v0 = vfmaq_f32(v0, vld1q_f32(q + i), vld1q_f32(k + i));
    float acc = vaddvq_f32(v0);
    for (; i < d; ++i) acc = fmaf(q[i], k[i], acc);
    return acc;
#else
    return rt_neon_bits_f32((uint32_t)neon_as_paged_attn_dot_f32((const uint32_t *)(const void *)q,
                                                                 (const uint32_t *)(const void *)k, d));
#endif
}

static inline void rt_neon_paged_attn_dot4_f32(const float *q, const float *k0, const float *k1,
                                               const float *k2, const float *k3, int64_t d,
                                               float *s0, float *s1, float *s2, float *s3) {
#if defined(__aarch64__)
    int64_t i = 0;
    float32x4_t v0 = vdupq_n_f32(0.0f), v1 = vdupq_n_f32(0.0f), v2 = vdupq_n_f32(0.0f), v3 = vdupq_n_f32(0.0f);
    for (; i + 4 <= d; i += 4) {
        float32x4_t vq = vld1q_f32(q + i);
        v0 = vfmaq_f32(v0, vq, vld1q_f32(k0 + i)); v1 = vfmaq_f32(v1, vq, vld1q_f32(k1 + i));
        v2 = vfmaq_f32(v2, vq, vld1q_f32(k2 + i)); v3 = vfmaq_f32(v3, vq, vld1q_f32(k3 + i));
    }
    float a0 = vaddvq_f32(v0), a1 = vaddvq_f32(v1), a2 = vaddvq_f32(v2), a3 = vaddvq_f32(v3);
    for (; i < d; ++i) {
        float qv = q[i];
        a0 = fmaf(qv, k0[i], a0); a1 = fmaf(qv, k1[i], a1); a2 = fmaf(qv, k2[i], a2); a3 = fmaf(qv, k3[i], a3);
    }
    *s0 = a0; *s1 = a1; *s2 = a2; *s3 = a3;
#else
    *s0 = rt_neon_paged_attn_dot_f32(q, k0, d); *s1 = rt_neon_paged_attn_dot_f32(q, k1, d);
    *s2 = rt_neon_paged_attn_dot_f32(q, k2, d); *s3 = rt_neon_paged_attn_dot_f32(q, k3, d);
#endif
}

static inline void rt_neon_paged_attn_scale_f32(float *acc, float alpha, int64_t d) {
#if defined(__aarch64__)
    int64_t i = 0; float32x4_t va = vdupq_n_f32(alpha);
    for (; i + 4 <= d; i += 4) vst1q_f32(acc + i, vmulq_f32(vld1q_f32(acc + i), va));
    for (; i < d; ++i) acc[i] *= alpha;
#else
    (void)neon_as_paged_attn_scale_f32((uint32_t *)(void *)acc, (int64_t)rt_neon_f32_bits(alpha), d);
#endif
}

static inline void rt_neon_paged_attn_accum_f32(float *acc, const float *v, float weight, int64_t d) {
#if defined(__aarch64__)
    int64_t i = 0;
    for (; i + 4 <= d; i += 4) vst1q_f32(acc + i, vfmaq_n_f32(vld1q_f32(acc + i), vld1q_f32(v + i), weight));
    for (; i < d; ++i) acc[i] = fmaf(weight, v[i], acc[i]);
#else
    (void)neon_as_paged_attn_accum_f32((uint32_t *)(void *)acc, (const uint32_t *)(const void *)v,
                                       (int64_t)rt_neon_f32_bits(weight), d);
#endif
}

static inline void rt_neon_paged_attn_accum4_f32(float *acc, const float *v0, const float *v1,
                                                 const float *v2, const float *v3,
                                                 float p0, float p1, float p2, float p3, int64_t d) {
#if defined(__aarch64__)
    int64_t i = 0;
    for (; i + 4 <= d; i += 4) {
        float32x4_t vo = vld1q_f32(acc + i);
        vo = vfmaq_n_f32(vo, vld1q_f32(v0 + i), p0); vo = vfmaq_n_f32(vo, vld1q_f32(v1 + i), p1);
        vo = vfmaq_n_f32(vo, vld1q_f32(v2 + i), p2); vo = vfmaq_n_f32(vo, vld1q_f32(v3 + i), p3);
        vst1q_f32(acc + i, vo);
    }
    for (; i < d; ++i) {
        float t = fmaf(p0, v0[i], acc[i]);
        t = fmaf(p1, v1[i], t); t = fmaf(p2, v2[i], t); acc[i] = fmaf(p3, v3[i], t);
    }
#else
    rt_neon_paged_attn_accum_f32(acc, v0, p0, d); rt_neon_paged_attn_accum_f32(acc, v1, p1, d);
    rt_neon_paged_attn_accum_f32(acc, v2, p2, d); rt_neon_paged_attn_accum_f32(acc, v3, p3, d);
#endif
}

static inline void rt_neon_paged_attn_head_f32(const float *q_row, const float *k_pool, const float *v_pool,
                                               const int32_t *bt_row, int64_t n_kv_heads, int64_t kv_h,
                                               int64_t block_size, int64_t D, int64_t k_limit,
                                               float scale, float *out_row) {
    if (D <= 0) return;
    if (k_limit <= 0) { for (int64_t d = 0; d < D; ++d) out_row[d] = 0.0f; return; }
#if defined(__aarch64__)
    float m = -INFINITY, l = 0.0f; bool need_f64 = false;
    for (int64_t d = 0; d < D; ++d) out_row[d] = 0.0f;
    for (int64_t kp = 0; kp < k_limit && !need_f64; ) {
        int64_t blk = kp / block_size, s0 = kp % block_size, phys = (int64_t)bt_row[blk];
        int64_t take = (k_limit - kp < block_size - s0) ? (k_limit - kp) : (block_size - s0);
        int64_t bo = ((phys * n_kv_heads + kv_h) * block_size + s0) * D, t = 0;
        for (; t + 4 <= take; t += 4) {
            float sc0, sc1, sc2, sc3;
            rt_neon_paged_attn_dot4_f32(q_row, k_pool + bo + t * D, k_pool + bo + (t + 1) * D,
                                        k_pool + bo + (t + 2) * D, k_pool + bo + (t + 3) * D, D, &sc0, &sc1, &sc2, &sc3);
            sc0 *= scale; sc1 *= scale; sc2 *= scale; sc3 *= scale;
            if (!isfinite(sc0) || !isfinite(sc1) || !isfinite(sc2) || !isfinite(sc3)) { need_f64 = true; break; }
            float mb = sc0; if (sc1 > mb) mb = sc1; if (sc2 > mb) mb = sc2; if (sc3 > mb) mb = sc3;
            float mn = mb > m ? mb : m, al = (l == 0.0f) ? 0.0f : expf(m - mn);
            float p0 = expf(sc0 - mn), p1 = expf(sc1 - mn), p2 = expf(sc2 - mn), p3 = expf(sc3 - mn);
            if (l > 0.0f && al != 1.0f) rt_neon_paged_attn_scale_f32(out_row, al, D);
            rt_neon_paged_attn_accum4_f32(out_row, v_pool + bo + t * D, v_pool + bo + (t + 1) * D,
                                          v_pool + bo + (t + 2) * D, v_pool + bo + (t + 3) * D, p0, p1, p2, p3, D);
            l = l * al + (p0 + p1 + p2 + p3); m = mn;
        }
        for (; !need_f64 && t < take; ++t) {
            float s = rt_neon_paged_attn_dot_f32(q_row, k_pool + bo + t * D, D) * scale;
            if (!isfinite(s)) { need_f64 = true; break; }
            float mn = s > m ? s : m, al = (l == 0.0f) ? 0.0f : expf(m - mn), p = expf(s - mn);
            if (l > 0.0f && al != 1.0f) rt_neon_paged_attn_scale_f32(out_row, al, D);
            rt_neon_paged_attn_accum_f32(out_row, v_pool + bo + t * D, p, D);
            l = l * al + p; m = mn;
        }
        kp += take;
    }
    if (!need_f64 && l > 0.0f && isfinite(l)) {
        bool fin = true;
        for (int64_t d = 0; d < D; ++d) if (!isfinite(out_row[d])) { fin = false; break; }
        if (fin) { rt_neon_paged_attn_scale_f32(out_row, 1.0f / l, D); return; }
    }
#else
    int64_t hargs[6] = { n_kv_heads, kv_h, block_size, D, k_limit, (int64_t)rt_neon_f32_bits(scale) };
    if (neon_as_paged_attn_head_f32((const uint32_t *)(const void *)q_row, (const uint32_t *)(const void *)k_pool,
                                    (const uint32_t *)(const void *)v_pool, (const uint32_t *)(const void *)bt_row,
                                    (uint32_t *)(void *)out_row, hargs))
        return;
#endif
    uint64_t stack_acc[256] = {0};
    uint64_t *acc = (D <= 256) ? stack_acc : (uint64_t *)calloc((size_t)D, sizeof(uint64_t));
    if (acc) {
        int64_t fargs[8] = { n_kv_heads, kv_h, block_size, D, k_limit, (int64_t)rt_neon_f32_bits(scale), 0, D };
        (void)neon_as_paged_attn_f64_chunk((const uint32_t *)(const void *)q_row, (const uint32_t *)(const void *)k_pool,
                                           (const uint32_t *)(const void *)v_pool, (const uint32_t *)(const void *)bt_row,
                                           acc, fargs);
        for (int64_t d = 0; d < D; ++d) out_row[d] = rt_neon_bits_f32((uint32_t)acc[d]);
        if (acc != stack_acc) free(acc);
    } else {
        for (int64_t d0 = 0; d0 < D; d0 += 256) {
            int64_t dc = (D - d0 < 256) ? (D - d0) : 256;
            int64_t fargs[8] = { n_kv_heads, kv_h, block_size, D, k_limit, (int64_t)rt_neon_f32_bits(scale), d0, dc };
            (void)neon_as_paged_attn_f64_chunk((const uint32_t *)(const void *)q_row, (const uint32_t *)(const void *)k_pool,
                                               (const uint32_t *)(const void *)v_pool, (const uint32_t *)(const void *)bt_row,
                                               stack_acc, fargs);
            for (int64_t c = 0; c < dc; ++c) out_row[d0 + c] = rt_neon_bits_f32((uint32_t)stack_acc[c]);
        }
    }
}

#endif /* ALIEN_ML_RT_NEON_OPS_H */
