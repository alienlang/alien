#ifndef ALIEN_ML_RT_QDECODE_H
#define ALIEN_ML_RT_QDECODE_H
/* GGML-compatible block-quantized weights (Q8_0, Q4_0) for CPU LLM inference.
 *
 * All pure-CPU IEEE-754 f16/f32 bit-exact conversions & RNE math, scalar activation block quantization,
 * llama.cpp reference Q8_0/Q4_0 weight quantization, interleaved weight/scale packing, packed-row
 * dequantization, and overflow-checked sizing/path/mmap/gather validation live in freestanding Typed
 * Alien-S (ext/ml/kernels/rt_qdecode_leaves.aln). This header keeps only irreducible AVX2 / AVX-512
 * VNNI SIMD microkernels, native scalar row/panel hot loops, and thin POSIX/pthread/RtState dispatch shells. */

#if defined(__AVX512F__) || defined(__AVX2__)
#include <immintrin.h>
#endif
#include <float.h>
#include <math.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The bit-identity contract above forbids FMA contraction whatever -ffp-contract the includer passes
 * (Clang defaults to "on", GCC's GNU modes to "fast"), so it is pinned off for this header and restored at
 * its end, as in rt_ann_ops.h: Clang needs strict exception semantics to keep a module-level
 * -ffp-contract=fast from fusing the f32 block accumulation. */
#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

#define RT_QD_QK 32
#define RT_QD_NR 16

#if defined(__AVX512F__) && defined(__AVX512VNNI__)
#define RT_QD_HAVE_VNNI512 1
#else
#define RT_QD_HAVE_VNNI512 0
#endif
#if defined(__AVX2__)
#define RT_QD_HAVE_AVX2 1
#else
#define RT_QD_HAVE_AVX2 0
#endif

#ifndef RT_QD_NOINLINE
#if defined(__GNUC__) || defined(__clang__)
#define RT_QD_NOINLINE __attribute__((noinline))
#else
#define RT_QD_NOINLINE
#endif
#endif

typedef enum { RT_QD_NONE = 0, RT_QD_Q8_0 = 1, RT_QD_Q4_0 = 2 } RtQdFmt;
typedef enum { RT_QD_TIER_SCALAR = 0, RT_QD_TIER_AVX2 = 1, RT_QD_TIER_VNNI512 = 2 } RtQdTier;

/* Pinned flat layouts matching struct-layout definitions in ext/ml/kernels/rt_qdecode_leaves.aln. */
typedef struct {
    int64_t fmt, n, nb, heads, p0, p1, raw_len, dw_len, ds_len;
    int64_t row_offs[RT_QD_NR];
} RtQdPackCtx;

typedef struct {
    int64_t bias, d_u32, corr;
} RtQdQuantOut;

typedef struct {
    int64_t fmt, m, n, k, heads, extra, max_slot_bytes;
    int64_t nb, np, raw_n, w_n, sc_n, out_n;
    int64_t qa_bytes, nb_bytes, scratch_bytes, pairs, rtiles, nt, chunk, err_code;
} RtQdDimsPlan;

typedef struct {
    int64_t offset, nbytes, file_size, page_size, map_off, delta, map_len;
} RtQdMmapPlan;

_Static_assert(RT_QD_Q8_0 == 1 && RT_QD_Q4_0 == 2, "RtQdFmt enum values must match rt_qdecode_leaves.aln");
_Static_assert(sizeof(RtQdPackCtx) == 200 && offsetof(RtQdPackCtx, row_offs) == 72, "RtQdPackCtx layout mismatch");
_Static_assert(sizeof(RtQdQuantOut) == 24 && offsetof(RtQdQuantOut, d_u32) == 8 && offsetof(RtQdQuantOut, corr) == 16,
               "RtQdQuantOut layout mismatch");
_Static_assert(sizeof(RtQdDimsPlan) == 168 && offsetof(RtQdDimsPlan, nb) == 56 &&
               offsetof(RtQdDimsPlan, qa_bytes) == 104 && offsetof(RtQdDimsPlan, err_code) == 160,
               "RtQdDimsPlan layout mismatch");
_Static_assert(sizeof(RtQdMmapPlan) == 56 && offsetof(RtQdMmapPlan, map_off) == 32 &&
               offsetof(RtQdMmapPlan, map_len) == 48, "RtQdMmapPlan layout mismatch");

#ifdef ALIEN_ML_HAVE_QDECODE_LEAVES
extern int64_t qd_as_f16_to_f32(int64_t h);
extern int64_t qd_as_rne(int64_t u32);
extern int64_t qd_as_f32_to_f16(int64_t u32);
extern int64_t qd_as_quant_block(const uint8_t *xb, int64_t xb_len, uint8_t *qb, int64_t qb_len, uint8_t *out, int64_t out_len);
extern int64_t qd_as_quantize_row_ref(const uint8_t *x, int64_t x_len, uint8_t *raw, int64_t raw_len, int64_t fmt, int64_t nb);
extern int64_t qd_as_pack_w_range(uint8_t *ctx, int64_t ctx_len, const uint8_t *raw, int64_t raw_len, uint8_t *dst, int64_t dst_len);
extern int64_t qd_as_pack_s_range(uint8_t *ctx, int64_t ctx_len, const uint8_t *raw, int64_t raw_len, uint8_t *dst, int64_t dst_len);
extern int64_t qd_as_pack_ws_range(uint8_t *ctx, int64_t ctx_len, const uint8_t *raw, uint8_t *dw, uint16_t *ds);
extern int64_t qd_as_dequant_row(const uint8_t *qw, const uint16_t *sc, uint32_t *out, int64_t fmt, int64_t nb, int64_t row);
extern int64_t qd_as_alloc_panels(int64_t n);
extern int64_t qd_as_plan_dims(uint8_t *pl, int64_t pl_len, int64_t op_kind);
extern int64_t qd_as_validate_path(const uint8_t *path, int64_t path_len);
extern int64_t qd_as_plan_mmap_range(uint8_t *pl, int64_t pl_len);
extern int64_t qd_as_validate_gather_ids(const uint8_t *ids, int64_t ids_len, int64_t numel, int64_t rows, int64_t is_i64);
#else
#error "ext/ml/rt_qdecode.h requires -DALIEN_ML_HAVE_QDECODE_LEAVES + rt_qdecode_leaves.o"
#endif

static inline RtQdFmt rt_qd_parse_fmt(const char *s) {
    if (!s || s[0] != 'g') return RT_QD_NONE;
    if (strcmp(s, "ggml_q8_0") == 0) return RT_QD_Q8_0;
    if (strcmp(s, "ggml_q4_0") == 0) return RT_QD_Q4_0;
    return RT_QD_NONE;
}
static inline int64_t rt_qd_raw_block_bytes(RtQdFmt f) { return f == RT_QD_Q8_0 ? 34 : 18; }
static inline int64_t rt_qd_panel_block_bytes(RtQdFmt f) { return f == RT_QD_Q8_0 ? 512 : 256; }
static inline int32_t rt_qd_weight_bias(RtQdFmt f) { return f == RT_QD_Q8_0 ? 128 : 8; }
static inline int64_t rt_qd_alloc_panels(int64_t n) { return qd_as_alloc_panels(n); }

static inline float rt_qd_f16_to_f32(uint16_t h) {
    uint32_t bits = (uint32_t)qd_as_f16_to_f32((int64_t)h);
    float out;
    memcpy(&out, &bits, 4);
    return out;
}
static inline int32_t rt_qd_rne(float x) {
    uint32_t u;
    memcpy(&u, &x, 4);
    return (int32_t)qd_as_rne((int64_t)u);
}
static inline uint16_t rt_qd_f32_to_f16(float f) {
    uint32_t u;
    memcpy(&u, &f, 4);
    return (uint16_t)qd_as_f32_to_f16((int64_t)u);
}
static inline int32_t rt_qd_ld32(const int8_t *p) { int32_t v; memcpy(&v, p, 4); return v; }
static inline bool rt_qd_nonfinite(float f) { uint32_t u; memcpy(&u, &f, 4); return (u & 0x7F800000u) == 0x7F800000u; }

/* ---- Activation quantization ------------------------------------------------------------------ */

static inline bool rt_qd_quant_block(const float *xb, int32_t bias, int8_t *qb, float *db, int32_t *corrb,
                                     RtQdTier tier) {
#if defined(__AVX512F__)
    if (tier == RT_QD_TIER_VNNI512) {
        const __m512i expm = _mm512_set1_epi32(0x7F800000), absm = _mm512_set1_epi32(0x7FFFFFFF);
        __m512i i0 = _mm512_castps_si512(_mm512_loadu_ps(xb)), i1 = _mm512_castps_si512(_mm512_loadu_ps(xb + 16));
        if (_mm512_cmpeq_epi32_mask(_mm512_and_si512(i0, expm), expm) |
            _mm512_cmpeq_epi32_mask(_mm512_and_si512(i1, expm), expm))
            return false;
        float amax = _mm512_reduce_max_ps(_mm512_max_ps(_mm512_castsi512_ps(_mm512_and_si512(i0, absm)),
                                                        _mm512_castsi512_ps(_mm512_and_si512(i1, absm))));
        uint16_t h = rt_qd_f32_to_f16(amax / 127.0f);
        if ((h & 0x7C00u) == 0x7C00u) return false;
        *db = rt_qd_f16_to_f32(h);
        int32_t sum = 0;
        if ((h & 0x7FFFu) == 0) {
            memset(qb, 0, RT_QD_QK);
        } else {
            __m512 vid = _mm512_set1_ps(127.0f / amax);
            __m512i q0 = _mm512_cvt_roundps_epi32(_mm512_mul_ps(_mm512_loadu_ps(xb), vid),
                                                  _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
            __m512i q1 = _mm512_cvt_roundps_epi32(_mm512_mul_ps(_mm512_loadu_ps(xb + 16), vid),
                                                  _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
            const __m512i lo = _mm512_set1_epi32(-127), hi = _mm512_set1_epi32(127);
            q0 = _mm512_min_epi32(_mm512_max_epi32(q0, lo), hi);
            q1 = _mm512_min_epi32(_mm512_max_epi32(q1, lo), hi);
            _mm_storeu_si128((__m128i *)(void *)qb, _mm512_cvtsepi32_epi8(q0));
            _mm_storeu_si128((__m128i *)(void *)(qb + 16), _mm512_cvtsepi32_epi8(q1));
            sum = _mm512_reduce_add_epi32(_mm512_add_epi32(q0, q1));
        }
        *corrb = -bias * sum;
        return true;
    }
#endif
    (void)tier;
    RtQdQuantOut out = { (int64_t)bias, 0, 0 };
    if (!qd_as_quant_block((const uint8_t *)(const void *)xb, 128, (uint8_t *)qb, 32,
                           (uint8_t *)&out, (int64_t)sizeof(out)))
        return false;
    uint32_t du = (uint32_t)out.d_u32;
    memcpy(db, &du, 4);
    *corrb = (int32_t)out.corr;
    return true;
}

/* Quantizes an activation row of k = 32 * nb values: q (k int8), d (nb f32 holding fp16 values) and
 * corr (nb int32 = -bias * sum(q)). Uses hardware AVX-512 / native FPU per block (0% slowdown). */
static bool rt_qd_quant_row(const float *x, int64_t nb, int32_t bias, int8_t *q, float *d, int32_t *corr,
                            RtQdTier tier) {
    for (int64_t b = 0; b < nb; ++b) {
        if (!rt_qd_quant_block(x + b * RT_QD_QK, bias, q + b * RT_QD_QK, &d[b], &corr[b], tier))
            return false;
    }
    return true;
}

/* ---- Scalar tier (native hardware integer/f32 inner loop; kept noinline for verify_hw_leaves symbol check) ---- */

static RT_QD_NOINLINE void rt_qd_panel_scalar(RtQdFmt f, const int8_t *qa, const float *da, const int32_t *corr,
                                              const uint8_t *wp, const uint16_t *sp, int64_t nb, float *out16) {
    float acc[RT_QD_NR];
    for (int r = 0; r < RT_QD_NR; ++r) acc[r] = 0.0f;
    const int64_t pb = rt_qd_panel_block_bytes(f);
    for (int64_t b = 0; b < nb; ++b) {
        const uint8_t *wb = wp + b * 2 * pb;
        const int8_t *ab = qa + b * RT_QD_QK;
        for (int r = 0; r < RT_QD_NR; ++r) {
            int32_t isum = corr[b];
            if (f == RT_QD_Q8_0) {
                for (int g = 0; g < 8; ++g)
                    for (int j = 0; j < 4; ++j)
                        isum += (int32_t)wb[g * 64 + r * 4 + j] * (int32_t)ab[4 * g + j];
            } else {
                for (int g = 0; g < 4; ++g) {
                    for (int j = 0; j < 4; ++j) {
                        uint8_t byte = wb[g * 64 + r * 4 + j];
                        isum += (int32_t)(byte & 0x0Fu) * (int32_t)ab[4 * g + j]
                              + (int32_t)(byte >> 4) * (int32_t)ab[16 + 4 * g + j];
                    }
                }
            }
            float dw = rt_qd_f16_to_f32(sp[b * 2 * RT_QD_NR + r]);
            acc[r] = acc[r] + (float)isum * (dw * da[b]);
        }
    }
    for (int r = 0; r < RT_QD_NR; ++r) out16[r] = acc[r];
}

/* ---- AVX2 tier -------------------------------------------------------------------------------- */
#if RT_QD_HAVE_AVX2
static inline __m256 rt_qd_cvt8_f16(const uint16_t *s) {
#if defined(__F16C__)
    return _mm256_cvtph_ps(_mm_loadu_si128((const __m128i *)(const void *)s));
#else
    float t[8];
    for (int i = 0; i < 8; ++i) t[i] = rt_qd_f16_to_f32(s[i]);
    return _mm256_loadu_ps(t);
#endif
}

static inline void rt_qd_avx2_madd8(__m256i w8x4, __m256i a16, __m256i *lo, __m256i *hi) {
    __m256i wl = _mm256_cvtepu8_epi16(_mm256_castsi256_si128(w8x4));
    __m256i wh = _mm256_cvtepu8_epi16(_mm256_extracti128_si256(w8x4, 1));
    *lo = _mm256_add_epi32(*lo, _mm256_madd_epi16(wl, a16));
    *hi = _mm256_add_epi32(*hi, _mm256_madd_epi16(wh, a16));
}

static inline __m256i rt_qd_avx2_rows8(__m256i lo, __m256i hi, int32_t seed) {
    __m256i h = _mm256_hadd_epi32(lo, hi);
    h = _mm256_permutevar8x32_epi32(h, _mm256_setr_epi32(0, 1, 4, 5, 2, 3, 6, 7));
    return _mm256_add_epi32(h, _mm256_set1_epi32(seed));
}

static void rt_qd_panel_avx2(RtQdFmt f, const int8_t *qa, const float *da, const int32_t *corr,
                             const uint8_t *wp, const uint16_t *sp, int64_t nb, float *out16) {
    __m256 acc0 = _mm256_setzero_ps(), acc1 = _mm256_setzero_ps();
    const int64_t pb = rt_qd_panel_block_bytes(f);
    const __m256i m4 = _mm256_set1_epi8(0x0F);
    for (int64_t b = 0; b < nb; ++b) {
        const uint8_t *wb = wp + b * 2 * pb;
        const int8_t *ab = qa + b * RT_QD_QK;
        __m256i l0 = _mm256_setzero_si256(), h0 = l0, l1 = l0, h1 = l0;
        if (f == RT_QD_Q8_0) {
            for (int g = 0; g < 8; ++g) {
                __m256i a16 = _mm256_cvtepi8_epi16(_mm_set1_epi32(rt_qd_ld32(ab + 4 * g)));
                rt_qd_avx2_madd8(_mm256_loadu_si256((const __m256i *)(const void *)(wb + g * 64)), a16, &l0, &h0);
                rt_qd_avx2_madd8(_mm256_loadu_si256((const __m256i *)(const void *)(wb + g * 64 + 32)), a16, &l1, &h1);
            }
        } else {
            for (int g = 0; g < 4; ++g) {
                __m256i al = _mm256_cvtepi8_epi16(_mm_set1_epi32(rt_qd_ld32(ab + 4 * g)));
                __m256i ah = _mm256_cvtepi8_epi16(_mm_set1_epi32(rt_qd_ld32(ab + 16 + 4 * g)));
                __m256i v0 = _mm256_loadu_si256((const __m256i *)(const void *)(wb + g * 64));
                __m256i v1 = _mm256_loadu_si256((const __m256i *)(const void *)(wb + g * 64 + 32));
                rt_qd_avx2_madd8(_mm256_and_si256(v0, m4), al, &l0, &h0);
                rt_qd_avx2_madd8(_mm256_and_si256(_mm256_srli_epi16(v0, 4), m4), ah, &l0, &h0);
                rt_qd_avx2_madd8(_mm256_and_si256(v1, m4), al, &l1, &h1);
                rt_qd_avx2_madd8(_mm256_and_si256(_mm256_srli_epi16(v1, 4), m4), ah, &l1, &h1);
            }
        }
        __m256 d = _mm256_set1_ps(da[b]);
        __m256 s0 = _mm256_mul_ps(rt_qd_cvt8_f16(sp + b * 2 * RT_QD_NR), d);
        __m256 s1 = _mm256_mul_ps(rt_qd_cvt8_f16(sp + b * 2 * RT_QD_NR + 8), d);
        acc0 = _mm256_add_ps(acc0, _mm256_mul_ps(_mm256_cvtepi32_ps(rt_qd_avx2_rows8(l0, h0, corr[b])), s0));
        acc1 = _mm256_add_ps(acc1, _mm256_mul_ps(_mm256_cvtepi32_ps(rt_qd_avx2_rows8(l1, h1, corr[b])), s1));
    }
    _mm256_storeu_ps(out16, acc0);
    _mm256_storeu_ps(out16 + 8, acc1);
}
#endif

/* ---- AVX-512 VNNI tier ------------------------------------------------------------------------ */
#if RT_QD_HAVE_VNNI512
#define RT_QD_VNNI_Q8_GROUP(g)                                                                        \
    do {                                                                                             \
        __m512i a_ = _mm512_set1_epi32(rt_qd_ld32(ab + 4 * (g)));                                    \
        x0 = _mm512_dpbusd_epi32(x0, _mm512_loadu_si512((const void *)(wb0 + 64 * (g))), a_);        \
        x1 = _mm512_dpbusd_epi32(x1, _mm512_loadu_si512((const void *)(wb1 + 64 * (g))), a_);        \
        __m512i b_ = _mm512_set1_epi32(rt_qd_ld32(ab + 4 * (g) + 4));                                \
        y0 = _mm512_dpbusd_epi32(y0, _mm512_loadu_si512((const void *)(wb0 + 64 * (g) + 64)), b_);   \
        y1 = _mm512_dpbusd_epi32(y1, _mm512_loadu_si512((const void *)(wb1 + 64 * (g) + 64)), b_);   \
    } while (0)

#define RT_QD_VNNI_Q4_GROUP(g)                                                                        \
    do {                                                                                             \
        __m512i al_ = _mm512_set1_epi32(rt_qd_ld32(ab + 4 * (g)));                                   \
        __m512i ah_ = _mm512_set1_epi32(rt_qd_ld32(ab + 16 + 4 * (g)));                              \
        __m512i v0_ = _mm512_loadu_si512((const void *)(wb0 + 64 * (g)));                            \
        __m512i v1_ = _mm512_loadu_si512((const void *)(wb1 + 64 * (g)));                            \
        x0 = _mm512_dpbusd_epi32(x0, _mm512_and_si512(v0_, m4), al_);                                \
        y0 = _mm512_dpbusd_epi32(y0, _mm512_and_si512(_mm512_srli_epi32(v0_, 4), m4), ah_);          \
        x1 = _mm512_dpbusd_epi32(x1, _mm512_and_si512(v1_, m4), al_);                                \
        y1 = _mm512_dpbusd_epi32(y1, _mm512_and_si512(_mm512_srli_epi32(v1_, 4), m4), ah_);          \
    } while (0)

#define RT_QD_Q8_PF_BYTES 2048
#define RT_QD_Q8_PF_FAR_BYTES 8192

static void rt_qd_gemv2_vnni_ex(RtQdFmt f, const int8_t *qa, const float *da, const int32_t *corr,
                                const uint8_t *w0, const uint16_t *s0, int64_t nb, float *out32, bool pf_next) {
    const int64_t pb = rt_qd_panel_block_bytes(f);
    const int64_t total_b = pf_next ? (2 * nb) : nb;
    const uint8_t *w1 = w0 + pb;
    const uint16_t *s1 = s0 + RT_QD_NR;
    const __m512i m4 = _mm512_set1_epi32(0x0F0F0F0F);
    __m512 acc0 = _mm512_setzero_ps(), acc1 = _mm512_setzero_ps();
    for (int64_t b = 0; b < nb; ++b) {
        const int8_t *ab = qa + b * RT_QD_QK;
        const uint8_t *wb0 = w0 + b * 2 * pb, *wb1 = w1 + b * 2 * pb;
        __m512i x0 = _mm512_set1_epi32(corr[b]), x1 = x0;
        __m512i y0 = _mm512_setzero_si512(), y1 = y0;
        if (f == RT_QD_Q8_0) {
            if (b + 3 <= total_b) {
                const uintptr_t pf = (uintptr_t)wb0 + RT_QD_Q8_PF_BYTES;
                _Pragma("GCC unroll 16") for (int i = 0; i < 16; ++i)
                    _mm_prefetch((const char *)(pf + 64u * (unsigned)i), _MM_HINT_T0);
            }
            if (b + 9 <= total_b) {
                const uintptr_t pf2 = (uintptr_t)wb0 + RT_QD_Q8_PF_FAR_BYTES;
                _Pragma("GCC unroll 16") for (int i = 0; i < 16; ++i)
                    _mm_prefetch((const char *)(pf2 + 64u * (unsigned)i), _MM_HINT_T1);
            }
            if (b + 5 <= total_b) _mm_prefetch((const char *)((uintptr_t)(s0 + b * 2 * RT_QD_NR) + 256u), _MM_HINT_T0);
            RT_QD_VNNI_Q8_GROUP(0); RT_QD_VNNI_Q8_GROUP(2); RT_QD_VNNI_Q8_GROUP(4); RT_QD_VNNI_Q8_GROUP(6);
        } else {
            if (b + 5 <= total_b) {
                const uintptr_t pf = (uintptr_t)wb0 + 2048u;
                _Pragma("GCC unroll 8") for (int i = 0; i < 8; ++i)
                    _mm_prefetch((const char *)(pf + 64u * (unsigned)i), _MM_HINT_T0);
            }
            if (b + 17 <= total_b) {
                const uintptr_t pf2 = (uintptr_t)wb0 + 8192u;
                _Pragma("GCC unroll 8") for (int i = 0; i < 8; ++i)
                    _mm_prefetch((const char *)(pf2 + 64u * (unsigned)i), _MM_HINT_T1);
            }
            if (b + 5 <= total_b) _mm_prefetch((const char *)((uintptr_t)(s0 + b * 2 * RT_QD_NR) + 256u), _MM_HINT_T0);
            RT_QD_VNNI_Q4_GROUP(0); RT_QD_VNNI_Q4_GROUP(1); RT_QD_VNNI_Q4_GROUP(2); RT_QD_VNNI_Q4_GROUP(3);
        }
        __m512 d = _mm512_set1_ps(da[b]);
        __m512 sc0 = _mm512_mul_ps(_mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s0 + b * 2 * RT_QD_NR))), d);
        __m512 sc1 = _mm512_mul_ps(_mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s1 + b * 2 * RT_QD_NR))), d);
        acc0 = _mm512_add_ps(acc0, _mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_add_epi32(x0, y0)), sc0));
        acc1 = _mm512_add_ps(acc1, _mm512_mul_ps(_mm512_cvtepi32_ps(_mm512_add_epi32(x1, y1)), sc1));
    }
    _mm512_storeu_ps(out32, acc0);
    _mm512_storeu_ps(out32 + 16, acc1);
}

static inline void rt_qd_gemv2_vnni(RtQdFmt f, const int8_t *qa, const float *da, const int32_t *corr,
                                    const uint8_t *w0, const uint16_t *s0, int64_t nb, float *out32) {
    rt_qd_gemv2_vnni_ex(f, qa, da, corr, w0, s0, nb, out32, false);
}

#define RT_QD_DEF_TILE(MR)                                                                                    \
    static void rt_qd_tile_vnni_##MR(RtQdFmt f, const int8_t *qa, int64_t k, const float *da,                 \
                                     const int32_t *corr, const uint8_t *w0, const uint16_t *s0, int64_t nb,  \
                                     float *out) {                                                            \
        const int64_t pb = rt_qd_panel_block_bytes(f);                                                        \
        const uint8_t *w1 = w0 + pb;                                                                          \
        const uint16_t *s1 = s0 + RT_QD_NR;                                                                   \
        const __m512i m4 = _mm512_set1_epi32(0x0F0F0F0F);                                                     \
        __m512 acc0[MR], acc1[MR];                                                                            \
        _Pragma("GCC unroll 8") for (int i = 0; i < MR; ++i) {                                                \
            acc0[i] = _mm512_setzero_ps(); acc1[i] = _mm512_setzero_ps();                                     \
        }                                                                                                     \
        for (int64_t b = 0; b < nb; ++b) {                                                                    \
            const uint8_t *wb0 = w0 + b * 2 * pb, *wb1 = w1 + b * 2 * pb;                                     \
            __m512i x0[MR], x1[MR];                                                                           \
            _Pragma("GCC unroll 8") for (int i = 0; i < MR; ++i) {                                            \
                x0[i] = _mm512_set1_epi32(corr[i * nb + b]); x1[i] = x0[i];                                   \
            }                                                                                                 \
            if (f == RT_QD_Q8_0) {                                                                            \
                _Pragma("GCC unroll 8") for (int g = 0; g < 8; ++g) {                                         \
                    __m512i v0 = _mm512_loadu_si512((const void *)(wb0 + 64 * g));                            \
                    __m512i v1 = _mm512_loadu_si512((const void *)(wb1 + 64 * g));                            \
                    _Pragma("GCC unroll 8") for (int i = 0; i < MR; ++i) {                                    \
                        __m512i a = _mm512_set1_epi32(rt_qd_ld32(qa + i * k + b * RT_QD_QK + 4 * g));         \
                        x0[i] = _mm512_dpbusd_epi32(x0[i], v0, a);                                            \
                        x1[i] = _mm512_dpbusd_epi32(x1[i], v1, a);                                            \
                    }                                                                                         \
                }                                                                                             \
            } else {                                                                                          \
                _Pragma("GCC unroll 4") for (int g = 0; g < 4; ++g) {                                         \
                    __m512i v0 = _mm512_loadu_si512((const void *)(wb0 + 64 * g));                            \
                    __m512i v1 = _mm512_loadu_si512((const void *)(wb1 + 64 * g));                            \
                    __m512i l0 = _mm512_and_si512(v0, m4), l1 = _mm512_and_si512(v1, m4);                     \
                    __m512i h0 = _mm512_and_si512(_mm512_srli_epi32(v0, 4), m4);                              \
                    __m512i h1 = _mm512_and_si512(_mm512_srli_epi32(v1, 4), m4);                              \
                    _Pragma("GCC unroll 8") for (int i = 0; i < MR; ++i) {                                    \
                        const int8_t *ai = qa + i * k + b * RT_QD_QK;                                         \
                        __m512i al = _mm512_set1_epi32(rt_qd_ld32(ai + 4 * g));                               \
                        __m512i ah = _mm512_set1_epi32(rt_qd_ld32(ai + 16 + 4 * g));                          \
                        x0[i] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(x0[i], l0, al), h0, ah);              \
                        x1[i] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(x1[i], l1, al), h1, ah);              \
                    }                                                                                         \
                }                                                                                             \
            }                                                                                                 \
            __m512 dw0 = _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s0 + b * 2 * RT_QD_NR))); \
            __m512 dw1 = _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s1 + b * 2 * RT_QD_NR))); \
            _Pragma("GCC unroll 8") for (int i = 0; i < MR; ++i) {                                            \
                __m512 d = _mm512_set1_ps(da[i * nb + b]);                                                    \
                acc0[i] = _mm512_add_ps(acc0[i], _mm512_mul_ps(_mm512_cvtepi32_ps(x0[i]), _mm512_mul_ps(dw0, d))); \
                acc1[i] = _mm512_add_ps(acc1[i], _mm512_mul_ps(_mm512_cvtepi32_ps(x1[i]), _mm512_mul_ps(dw1, d))); \
            }                                                                                                 \
        }                                                                                                     \
        _Pragma("GCC unroll 8") for (int i = 0; i < MR; ++i) {                                                \
            _mm512_storeu_ps(out + i * 32, acc0[i]); _mm512_storeu_ps(out + i * 32 + 16, acc1[i]);            \
        }                                                                                                     \
    }
RT_QD_DEF_TILE(1) RT_QD_DEF_TILE(2) RT_QD_DEF_TILE(3) RT_QD_DEF_TILE(4)
RT_QD_DEF_TILE(5) RT_QD_DEF_TILE(6) RT_QD_DEF_TILE(7) RT_QD_DEF_TILE(8)
#undef RT_QD_DEF_TILE
#define RT_QD_MR 8
typedef void (*RtQdTileFn)(RtQdFmt, const int8_t *, int64_t, const float *, const int32_t *, const uint8_t *,
                           const uint16_t *, int64_t, float *);
static const RtQdTileFn rt_qd_tiles_vnni[RT_QD_MR + 1] = {
    NULL, rt_qd_tile_vnni_1, rt_qd_tile_vnni_2, rt_qd_tile_vnni_3, rt_qd_tile_vnni_4,
    rt_qd_tile_vnni_5, rt_qd_tile_vnni_6, rt_qd_tile_vnni_7, rt_qd_tile_vnni_8
};
#endif

/* ---- Tier dispatch ---------------------------------------------------------------------------- */

static void rt_qd_tile(RtQdTier tier, RtQdFmt f, const int8_t *qa, int64_t k, const float *da, const int32_t *corr,
                       const uint8_t *qw, const uint16_t *sc, int64_t nb, int64_t p, int64_t mr, float *out) {
    const int64_t pb = rt_qd_panel_block_bytes(f);
    (void)tier;
    const uint8_t *w0 = qw + (p / 2) * nb * 2 * pb;
    const uint16_t *s0 = sc + (p / 2) * nb * 2 * RT_QD_NR;
#if RT_QD_HAVE_VNNI512
    if (tier == RT_QD_TIER_VNNI512) {
        if (mr == 1) {
            rt_qd_gemv2_vnni(f, qa, da, corr, w0, s0, nb, out);
        } else {
            for (int64_t i = 0; i < mr; i += RT_QD_MR) {
                int64_t c = mr - i < RT_QD_MR ? mr - i : RT_QD_MR;
                rt_qd_tiles_vnni[c](f, qa + i * k, k, da + i * nb, corr + i * nb, w0, s0, nb, out + i * 32);
            }
        }
        return;
    }
#endif
    for (int64_t i = 0; i < mr; ++i) {
        for (int64_t q = 0; q < 2; ++q) {
            const uint8_t *wp = w0 + q * pb;
            const uint16_t *sp = s0 + q * RT_QD_NR;
            float *o = out + i * 32 + q * 16;
#if RT_QD_HAVE_AVX2
            if (tier == RT_QD_TIER_AVX2) {
                rt_qd_panel_avx2(f, qa + i * k, da + i * nb, corr + i * nb, wp, sp, nb, o);
                continue;
            }
#endif
            rt_qd_panel_scalar(f, qa + i * k, da + i * nb, corr + i * nb, wp, sp, nb, o);
        }
    }
}

/* ---- Packing, dequantization, and reference quantization (Typed Alien-S leaf wrappers) -------- */

static void rt_qd_pack_w_range(RtQdFmt f, const uint8_t *raw, int64_t n, int64_t nb, int64_t heads,
                               uint8_t *dst, int64_t p0, int64_t p1) {
    RtQdPackCtx ctx = { (int64_t)f, n, nb, heads, p0, p1, 0, 0, 0, {0} };
    int64_t raw_len = n * nb * rt_qd_raw_block_bytes(f);
    int64_t dst_len = rt_qd_alloc_panels(n) * nb * rt_qd_panel_block_bytes(f);
    (void)qd_as_pack_w_range((uint8_t *)&ctx, (int64_t)sizeof(ctx), raw, raw_len, dst, dst_len);
}

static bool rt_qd_pack_s_range(RtQdFmt f, const uint8_t *raw, int64_t n, int64_t nb, int64_t heads,
                               uint16_t *dst, int64_t p0, int64_t p1) {
    RtQdPackCtx ctx = { (int64_t)f, n, nb, heads, p0, p1, 0, 0, 0, {0} };
    int64_t raw_len = n * nb * rt_qd_raw_block_bytes(f);
    int64_t dst_len = rt_qd_alloc_panels(n) * nb * RT_QD_NR * 2;
    return qd_as_pack_s_range((uint8_t *)&ctx, (int64_t)sizeof(ctx), raw, raw_len, (uint8_t *)(void *)dst, dst_len) != 0;
}

static bool rt_qd_pack_ws_range(RtQdFmt f, const uint8_t *raw, int64_t n, int64_t nb, int64_t heads,
                                uint8_t *dw, uint16_t *ds, int64_t p0, int64_t p1) {
    int64_t np = rt_qd_alloc_panels(n);
    RtQdPackCtx ctx = { (int64_t)f, n, nb, heads, p0, p1,
                        n * nb * rt_qd_raw_block_bytes(f),
                        np * nb * rt_qd_panel_block_bytes(f),
                        np * nb * RT_QD_NR * 2, {0} };
    return qd_as_pack_ws_range((uint8_t *)&ctx, (int64_t)sizeof(ctx), raw, dw, ds) != 0;
}

static void rt_qd_dequant_row(RtQdFmt f, const uint8_t *qw, const uint16_t *sc, int64_t nb, int64_t row, float *out) {
    (void)qd_as_dequant_row(qw, sc, (uint32_t *)(void *)out, (int64_t)f, nb, row);
}

static bool rt_qd_quantize_row_ref(RtQdFmt f, const float *x, int64_t nb, uint8_t *raw) {
    return qd_as_quantize_row_ref((const uint8_t *)(const void *)x, nb * RT_QD_QK * 4,
                                  raw, nb * rt_qd_raw_block_bytes(f), (int64_t)f, nb) != 0;
}

/* ---- Thread-pool work units ------------------------------------------------------------------- */

#define RT_QD_ROWS_PER_UNIT 16

typedef struct {
    RtQdFmt f;
    RtQdTier tier;
    const int8_t *qa;
    const float *da;
    const int32_t *corr;
    const uint8_t *qw;
    const uint16_t *sc;
    float *out;
    int64_t m, n, k, nb, pairs, rtiles, chunk;
    _Atomic int64_t next;
} RtQdGemmTask;

static void rt_qd_gemm_units(const RtQdGemmTask *t, int64_t u0, int64_t u1) {
#if RT_QD_HAVE_VNNI512
    if (t->m == 1 && t->tier == RT_QD_TIER_VNNI512) {
        const int64_t pb = rt_qd_panel_block_bytes(t->f);
        const int64_t pair_w = t->nb * 2 * pb, pair_s = t->nb * 2 * RT_QD_NR;
        float tile32[32];
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, nc = t->n - c0 < 32 ? t->n - c0 : 32;
            if (nc == 32) {
                rt_qd_gemv2_vnni_ex(t->f, t->qa, t->da, t->corr, t->qw + u * pair_w, t->sc + u * pair_s,
                                    t->nb, t->out + c0, u + 1 < u1);
            } else {
                rt_qd_gemv2_vnni_ex(t->f, t->qa, t->da, t->corr, t->qw + u * pair_w, t->sc + u * pair_s,
                                    t->nb, tile32, u + 1 < u1);
                memcpy(t->out + c0, tile32, (size_t)nc * sizeof(float));
            }
        }
        return;
    }
#endif
    float tile[RT_QD_ROWS_PER_UNIT * 32];
    for (int64_t u = u0; u < u1; ++u) {
        int64_t pair = u / t->rtiles, row0 = (u % t->rtiles) * RT_QD_ROWS_PER_UNIT;
        int64_t mr = t->m - row0 < RT_QD_ROWS_PER_UNIT ? t->m - row0 : RT_QD_ROWS_PER_UNIT;
        int64_t c0 = pair * 32, nc = t->n - c0 < 32 ? t->n - c0 : 32;
        rt_qd_tile(t->tier, t->f, t->qa + row0 * t->k, t->k, t->da + row0 * t->nb, t->corr + row0 * t->nb,
                   t->qw, t->sc, t->nb, 2 * pair, mr, tile);
        for (int64_t i = 0; i < mr; ++i)
            memcpy(t->out + (row0 + i) * t->n + c0, tile + i * 32, (size_t)nc * sizeof(float));
    }
}

static void rt_qd_gemm_worker(void *arg, int tid, int nt) {
    RtQdGemmTask *t = (RtQdGemmTask *)arg;
    int64_t units = t->pairs * t->rtiles, ch = t->chunk;
    (void)tid; (void)nt;
    for (;;) {
        int64_t u0 = atomic_fetch_add_explicit(&t->next, ch, memory_order_relaxed);
        if (u0 >= units) break;
        rt_qd_gemm_units(t, u0, u0 + ch < units ? u0 + ch : units);
    }
}

typedef struct {
    const float *x;
    int64_t m, k, nb;
    int32_t bias;
    RtQdTier tier;
    int8_t *qa;
    float *da;
    int32_t *corr;
    _Atomic bool bad;
} RtQdQuantTask;

static void rt_qd_quant_worker(void *arg, int tid, int nt) {
    RtQdQuantTask *t = (RtQdQuantTask *)arg;
    for (int64_t i = t->m * tid / nt; i < t->m * (tid + 1) / nt; ++i)
        if (!rt_qd_quant_row(t->x + i * t->k, t->nb, t->bias, t->qa + i * t->k, t->da + i * t->nb,
                             t->corr + i * t->nb, t->tier))
            atomic_store_explicit(&t->bad, true, memory_order_relaxed);
}

#ifndef RT_QD_STANDALONE
/* ---- Daemon ops (FILE_READ, QD_QUANTIZE, QD_PACK_W/S, QGEMM ggml_q8_0 / ggml_q4_0, QGATHER) ---- */

static inline bool rt_qd_err(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

static inline bool rt_qd_plan_err(int64_t rc, const char *op, char *ec, char *eb, size_t es) {
    if (rc == 1) return rt_qd_err(ec, eb, es, "BAD_ARGS", op);
    if (rc == 2) return rt_qd_err(ec, eb, es, "BAD_SHAPE", op);
    return rt_qd_err(ec, eb, es, "OVERFLOW", op);
}

static void *rt_qd_scratch(RtState *st, size_t need) {
    if (need > st->qd_scratch_cap) {
        size_t c = (need + 4095u) & ~(size_t)4095u;
        if (c < need) return NULL;
        void *p = NULL;
        if (posix_memalign(&p, 64, c) != 0 || !p) return NULL;
        free(st->qd_scratch);
        st->qd_scratch = p;
        st->qd_scratch_cap = c;
    }
    return st->qd_scratch;
}

static inline void rt_qd_scratch_trim(RtState *st) {
    if (st && st->qd_scratch_cap > ((size_t)32u << 20)) {
        free(st->qd_scratch); st->qd_scratch = NULL; st->qd_scratch_cap = 0;
    }
}

static void rt_qd_scratch_free(RtState *st) {
    if (!st) return;
    free(st->qd_scratch); st->qd_scratch = NULL; st->qd_scratch_cap = 0;
    free(st->istft_tw_buf); st->istft_tw_buf = NULL; st->istft_tw_nfft = 0;
}

static RtQdTier rt_qd_tier(void) {
    static _Atomic int cached = -1;
    int v = atomic_load_explicit(&cached, memory_order_relaxed);
    if (v < 0) {
        v = RT_QD_HAVE_VNNI512 ? RT_QD_TIER_VNNI512 : (RT_QD_HAVE_AVX2 ? RT_QD_TIER_AVX2 : RT_QD_TIER_SCALAR);
        const char *env = getenv("ALIEN_ML_QGEMM_IMPL");
        if (env && strcmp(env, "scalar") == 0) v = RT_QD_TIER_SCALAR;
        if (env && strcmp(env, "avx2") == 0 && v > RT_QD_TIER_AVX2) v = RT_QD_TIER_AVX2;
        if (v == RT_QD_TIER_AVX2 && !RT_QD_HAVE_AVX2) v = RT_QD_TIER_SCALAR;
        atomic_store_explicit(&cached, v, memory_order_relaxed);
    }
    return (RtQdTier)v;
}

static int64_t rt_qd_check_packed(RtQdFmt f, const RtSlot *qw, const RtSlot *sc, int64_t n, int64_t k,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!qw || !sc) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid packed weight handle"), -1;
    if (qw->dtype != DT_U8 || sc->dtype != DT_F16)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "ggml packed weights need u8 data and f16 scales"), -1;
    RtQdDimsPlan pl = { (int64_t)f, 1, n, k, 0, 0, (int64_t)RT_MAX_SLOT_BYTES, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    int64_t rc = qd_as_plan_dims((uint8_t *)&pl, (int64_t)sizeof(pl), 1);
    if (rc != 0) return rt_qd_plan_err(rc, "ggml packed shape/overflow error", errcode, errbuf, errsz), -1;
    if (qw->numel != pl.w_n || sc->numel != pl.sc_n)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "ggml packed weight/scale size mismatch"), -1;
    return pl.nb;
}

typedef struct {
    RtQdFmt f;
    const uint8_t *raw;
    int64_t n, nb, heads, np;
    uint8_t *w;
    uint16_t *s;
    bool use_sigbus;
    _Atomic bool bad;
    _Atomic bool sigbus;
} RtQdPackTask;

static void rt_qd_pack_exec(RtQdPackTask *t, int64_t p0, int64_t p1) {
    if (t->w && t->s) {
        if (!rt_qd_pack_ws_range(t->f, t->raw, t->n, t->nb, t->heads, t->w, t->s, p0, p1))
            atomic_store_explicit(&t->bad, true, memory_order_relaxed);
    } else if (t->w) {
        rt_qd_pack_w_range(t->f, t->raw, t->n, t->nb, t->heads, t->w, p0, p1);
    } else if (!rt_qd_pack_s_range(t->f, t->raw, t->n, t->nb, t->heads, t->s, p0, p1)) {
        atomic_store_explicit(&t->bad, true, memory_order_relaxed);
    }
}

static void rt_qd_pack_worker(void *arg, int tid, int nt) {
    RtQdPackTask *t = (RtQdPackTask *)arg;
    int64_t p0 = t->np * tid / nt, p1 = t->np * (tid + 1) / nt;
    if (t->use_sigbus) {
        RT_SIGBUS_TRY_BEGIN()
            rt_qd_pack_exec(t, p0, p1);
        RT_SIGBUS_CATCH()
            atomic_store_explicit(&t->sigbus, true, memory_order_relaxed);
        RT_SIGBUS_TRY_END()
        return;
    }
    rt_qd_pack_exec(t, p0, p1);
}

static bool rt_qd_op_pack(RtState *st, bool weights, const char *fmt_s, const RtSlot *raw, int64_t n, int64_t k,
                          int64_t heads, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (raw && raw->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QD_PACK is CPU-only");
    if (!raw) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QD_PACK source handle");
    if (raw->dtype != DT_U8) return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QD_PACK source must be u8");
    RtQdDimsPlan pl = { (int64_t)f, 1, n, k, heads, weights ? 1 : 0, (int64_t)RT_MAX_SLOT_BYTES,
                        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    int64_t rc = qd_as_plan_dims((uint8_t *)&pl, (int64_t)sizeof(pl), 2);
    if (rc != 0) return rt_qd_plan_err(rc, "QD_PACK invalid args/shape/overflow", errcode, errbuf, errsz);
    if (raw->numel != pl.raw_n) return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QD_PACK source size != n * k/32 blocks");
    int slot = rt_alloc_slot_ex(st, weights ? DT_U8 : DT_F16, pl.out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    rt_wp_hugepage_hint(st->slots[slot].host_ptr, (size_t)pl.out_n * (weights ? 1u : 2u));
    RtQdPackTask task = { f, (const uint8_t *)raw->host_ptr, n, pl.nb, heads, pl.np,
                          weights ? (uint8_t *)st->slots[slot].host_ptr : NULL,
                          weights ? NULL : (uint16_t *)st->slots[slot].host_ptr, false, 0, 0 };
    atomic_init(&task.bad, false);
    atomic_init(&task.sigbus, false);
    rt_pool_run(&st->pool, (int)pl.nt, rt_qd_pack_worker, &task);
    if (atomic_load_explicit(&task.bad, memory_order_relaxed)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "Inf or NaN fp16 scale in QD_PACK source");
    }
    return true;
}

static bool rt_qd_pack_mapped_fd(RtState *st, int fd, void *mm, size_t map_len, uint64_t delta,
                                 RtQdFmt f, int64_t offset, int64_t raw_n, int64_t n, int64_t nb,
                                 int64_t heads, int64_t np, int64_t nbp, int64_t w_n, int64_t sc_n,
                                 RtSlot *sc_slot, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    size_t sc_bytes = (size_t)sc_n * sizeof(uint16_t);
    uint16_t *sc_tmp = (uint16_t *)malloc(sc_bytes);
    if (!sc_tmp) {
        munmap(mm, map_len); close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "OOM", "CPU_QD_PACK_FILE scale staging buffer");
    }
    int slot = rt_alloc_slot_ex(st, DT_U8, w_n, false, out_h, errbuf, errsz);
    if (slot < 0) {
        free(sc_tmp); munmap(mm, map_len); close(fd);
        return rt_qd_err(errcode, NULL, 0, "OOM", "");
    }
    rt_wp_hugepage_hint(st->slots[slot].host_ptr, (size_t)w_n);
    rt_wp_hugepage_hint(sc_slot->host_ptr, sc_bytes);
    if (!rt_sigbus_init()) {
        free(sc_tmp); rt_free_slot_idx(st, slot); *out_h = 0; munmap(mm, map_len); close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "SIGBUS guard install failed");
    }
    RtQdPackTask task = { f, (const uint8_t *)mm + delta, n, nb, heads, np,
                          (uint8_t *)st->slots[slot].host_ptr, sc_tmp, true, 0, 0 };
    atomic_init(&task.bad, false);
    atomic_init(&task.sigbus, false);
    int nt = nbp >= 256 ? (np < RT_POOL_MAX_THREADS ? (int)np : RT_POOL_MAX_THREADS) : 1;
    rt_pool_run(&st->pool, nt, rt_qd_pack_worker, &task);
    munmap(mm, map_len);
    struct stat sb_after;
    RtQdMmapPlan chk = { offset, raw_n, -1, 4096, 0, 0, 0 };
    bool trunc_after = (fstat(fd, &sb_after) != 0 || !S_ISREG(sb_after.st_mode));
    if (!trunc_after) {
        chk.file_size = (int64_t)sb_after.st_size;
        trunc_after = !qd_as_plan_mmap_range((uint8_t *)&chk, (int64_t)sizeof(chk));
    }
    close(fd);
    if (atomic_load_explicit(&task.sigbus, memory_order_relaxed) || trunc_after) {
        free(sc_tmp); rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "CPU_QD_PACK_FILE source truncated during read");
    }
    if (atomic_load_explicit(&task.bad, memory_order_relaxed)) {
        free(sc_tmp); rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "Inf or NaN fp16 scale in CPU_QD_PACK_FILE source");
    }
    memcpy(sc_slot->host_ptr, sc_tmp, sc_bytes);
    free(sc_tmp);
    return true;
}

static int rt_qd_open_reg_range(RtState *st, const char *path, int64_t offset, int64_t nbytes, int64_t pg,
                                RtQdMmapPlan *mp, const char *op, char *errcode, char *errbuf, size_t errsz) {
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        rt_qd_err(errcode, errbuf, errsz, (pcode && strcmp(pcode, "ERR_IO") == 0) ? "IO_ERROR" : "BAD_ARGS", pmsg ? pmsg : op);
        return -1;
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) { rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", RT_PG_MSG_OPEN); return -1; }
    struct stat sb;
    *mp = (RtQdMmapPlan){ offset, nbytes, -1, pg, 0, 0, 0 };
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) ||
        (mp->file_size = (int64_t)sb.st_size, !qd_as_plan_mmap_range((uint8_t *)mp, (int64_t)sizeof(*mp)))) {
        close(fd);
        rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", op);
        return -1;
    }
    return fd;
}

static bool rt_qd_op_pack_file(RtState *st, const char *fmt_s, const char *path, int64_t offset,
                               int64_t n, int64_t k, int64_t heads, RtSlot *sc_slot,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (sc_slot && sc_slot->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "CPU_QD_PACK_FILE is CPU-only");
    if (!path || offset < 0 || !qd_as_validate_path((const uint8_t *)path, (int64_t)strlen(path)))
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_QD_PACK_FILE needs valid path and offset >= 0");
    if (!sc_slot || sc_slot->dtype != DT_F16 || sc_slot->is_mmap || rt_slot_is_readonly(sc_slot) ||
        sc_slot->is_kv_pool || !sc_slot->host_ptr)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "CPU_QD_PACK_FILE scale slot must be writable f16");
    RtQdDimsPlan pl = { (int64_t)f, 1, n, k, heads, 1, (int64_t)RT_MAX_SLOT_BYTES,
                        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    int64_t rc = qd_as_plan_dims((uint8_t *)&pl, (int64_t)sizeof(pl), 3);
    if (rc != 0) return rt_qd_plan_err(rc, "CPU_QD_PACK_FILE invalid args/shape/overflow", errcode, errbuf, errsz);
    if (sc_slot->numel != pl.sc_n)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_QD_PACK_FILE scale slot numel mismatch");
    long pg_l = sysconf(_SC_PAGESIZE);
    RtQdMmapPlan mp;
    int fd = rt_qd_open_reg_range(st, path, offset, pl.raw_n, pg_l > 0 ? (int64_t)pg_l : 4096,
                                  &mp, "CPU_QD_PACK_FILE range/path rejected", errcode, errbuf, errsz);
    if (fd < 0) return false;
    void *mm = mmap(NULL, (size_t)mp.map_len, PROT_READ, MAP_PRIVATE, fd, (off_t)mp.map_off);
    if (mm == MAP_FAILED) {
        close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "CPU_QD_PACK_FILE mmap failed");
    }
    return rt_qd_pack_mapped_fd(st, fd, mm, (size_t)mp.map_len, (uint64_t)mp.delta, f, offset, pl.raw_n, n, pl.nb,
                                heads, pl.np, pl.np * pl.nb, pl.w_n, pl.sc_n, sc_slot, out_h, errcode, errbuf, errsz);
}

typedef struct {
    RtQdFmt f;
    const float *src;
    uint8_t *raw;
    int64_t n, nb;
    _Atomic bool bad;
} RtQdQuantizeTask;

static void rt_qd_quantize_worker(void *arg, int tid, int nt) {
    RtQdQuantizeTask *t = (RtQdQuantizeTask *)arg;
    const int64_t row_bytes = t->nb * rt_qd_raw_block_bytes(t->f);
    for (int64_t r = t->n * tid / nt; r < t->n * (tid + 1) / nt; ++r)
        if (!rt_qd_quantize_row_ref(t->f, t->src + r * t->nb * RT_QD_QK, t->nb, t->raw + r * row_bytes))
            atomic_store_explicit(&t->bad, true, memory_order_relaxed);
}

static bool rt_qd_op_quantize(RtState *st, const char *fmt_s, const RtSlot *src, int64_t n, int64_t k,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (src && src->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QD_QUANTIZE is CPU-only");
    if (!src) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QD_QUANTIZE source handle");
    if (src->dtype != DT_F32) return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QD_QUANTIZE source must be f32");
    RtQdDimsPlan pl = { (int64_t)f, 1, n, k, 0, 0, (int64_t)RT_MAX_SLOT_BYTES,
                        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    int64_t rc = qd_as_plan_dims((uint8_t *)&pl, (int64_t)sizeof(pl), 4);
    if (rc != 0) return rt_qd_plan_err(rc, "QD_QUANTIZE invalid args/shape/overflow", errcode, errbuf, errsz);
    if (src->numel != pl.raw_n) return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QD_QUANTIZE source numel != n*k");
    int slot = rt_alloc_slot_ex(st, DT_U8, pl.out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    RtQdQuantizeTask t = { f, (const float *)src->host_ptr, (uint8_t *)st->slots[slot].host_ptr, n, pl.nb, 0 };
    atomic_init(&t.bad, false);
    rt_pool_run(&st->pool, (int)pl.nt, rt_qd_quantize_worker, &t);
    if (atomic_load_explicit(&t.bad, memory_order_relaxed)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "NaN or Inf in QD_QUANTIZE source");
    }
    return true;
}

static bool rt_qd_op_file_read(RtState *st, const char *path, int64_t offset, const char *dtype_s, int64_t numel,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtDtype dt;
    size_t nbytes = 0;
    if (st->is_cuda) return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "FILE_READ is CPU-only");
    if (!path || !qd_as_validate_path((const uint8_t *)path, (int64_t)strlen(path)) ||
        !dtype_s || !rt_parse_dtype(dtype_s, &dt) || numel < 1 || offset < 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "FILE_READ needs a valid path, offset >= 0, dtype and numel >= 1");
    if (__builtin_mul_overflow((size_t)numel, rt_dtype_size(dt), &nbytes) || nbytes == 0 || nbytes > RT_MAX_SLOT_BYTES)
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "FILE_READ size overflow or exceeds the slot limit");
    RtQdMmapPlan mp;
    int fd = rt_qd_open_reg_range(st, path, offset, (int64_t)nbytes, 4096,
                                  &mp, "FILE_READ range/path rejected", errcode, errbuf, errsz);
    if (fd < 0) return false;
    int slot = rt_alloc_slot_ex(st, dt, numel, false, out_h, errbuf, errsz);
    if (slot < 0) { close(fd); return rt_qd_err(errcode, NULL, 0, "OOM", ""); }
    uint8_t *dst = (uint8_t *)st->slots[slot].host_ptr;
    size_t done = 0;
    while (done < nbytes) {
        ssize_t rc = pread(fd, dst + done, nbytes - done, (off_t)((uint64_t)offset + done));
        if (rc < 0 && errno == EINTR) continue;
        if (rc <= 0) break;
        done += (size_t)rc;
    }
    close(fd);
    if (done != nbytes) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "FILE_READ short read");
    }
    return true;
}

static bool rt_qd_qgemm(RtState *st, const char *mode_str, const RtSlot *a, const RtSlot *qw, const RtSlot *sc,
                        int64_t m, int64_t n, int64_t k, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(mode_str);
    if (st->is_cuda || (a && a->is_cuda) || (qw && qw->is_cuda) || (sc && sc->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QGEMM is CPU-only");
    if (!a) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QGEMM input handle");
    if (a->dtype != DT_F32) return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QGEMM expects f32 activations");
    if (!qw || !sc) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid packed weight handle");
    if (qw->dtype != DT_U8 || sc->dtype != DT_F16)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "ggml packed weights need u8 data and f16 scales");
    rt_pool_init(&st->pool);
    RtQdDimsPlan pl = { (int64_t)f, m, n, k, 0, st->pool.nthreads > 1 ? st->pool.nthreads : 1,
                        (int64_t)RT_MAX_SLOT_BYTES, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 };
    int64_t rc = qd_as_plan_dims((uint8_t *)&pl, (int64_t)sizeof(pl), 5);
    if (rc != 0) return rt_qd_plan_err(rc, "QGEMM invalid args/shape/overflow", errcode, errbuf, errsz);
    if (qw->numel != pl.w_n || sc->numel != pl.sc_n)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "ggml packed weight/scale size mismatch");
    if (a->numel != pl.raw_n) return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QGEMM a numel != m*k");
    uint8_t *scr = (uint8_t *)rt_qd_scratch(st, (size_t)pl.scratch_bytes);
    if (!scr) return rt_qd_err(errcode, errbuf, errsz, "OOM", "QGEMM activation scratch");
    RtQdTier tier = rt_qd_tier();
    RtQdQuantTask qt = { (const float *)a->host_ptr, m, k, pl.nb, rt_qd_weight_bias(f), tier,
                         (int8_t *)scr, (float *)(void *)(scr + pl.qa_bytes),
                         (int32_t *)(void *)(scr + pl.qa_bytes + pl.nb_bytes), 0 };
    atomic_init(&qt.bad, false);
    rt_pool_run(&st->pool, m >= 8 && pl.raw_n >= 65536 ? (int)(m < RT_POOL_MAX_THREADS ? m : RT_POOL_MAX_THREADS) : 1,
                rt_qd_quant_worker, &qt);
    if (atomic_load_explicit(&qt.bad, memory_order_relaxed))
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "NaN, Inf or fp16-overflowing block in QGEMM activation");
    int slot = rt_alloc_slot_ex(st, DT_F32, pl.out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    RtQdGemmTask t = { f, tier, qt.qa, qt.da, qt.corr, (const uint8_t *)qw->host_ptr, (const uint16_t *)sc->host_ptr,
                       (float *)st->slots[slot].host_ptr, m, n, k, pl.nb, pl.pairs, pl.rtiles, pl.chunk, 0 };
    atomic_init(&t.next, 0);
    rt_pool_run(&st->pool, (int)pl.nt, rt_qd_gemm_worker, &t);
    return true;
}

static bool rt_qd_op_gather(RtState *st, const char *fmt_s, const RtSlot *qw, const RtSlot *sc, const RtSlot *idx,
                            int64_t rows, int64_t cols, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (qw && qw->is_cuda) || (sc && sc->is_cuda) || (idx && idx->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QGATHER is CPU-only");
    if (f == RT_QD_NONE) return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "QGATHER format must be ggml_q8_0 or ggml_q4_0");
    if (!idx || (idx->dtype != DT_I32 && idx->dtype != DT_I64))
        return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QGATHER ids must be i32 or i64");
    int64_t nb = rt_qd_check_packed(f, qw, sc, rows, cols, errcode, errbuf, errsz);
    if (nb < 0) return false;
    int64_t out_n = 0;
    if (__builtin_mul_overflow(idx->numel, cols, &out_n))
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "QGATHER size overflow");
    int64_t is_i64 = idx->dtype == DT_I64 ? 1 : 0;
    if (!qd_as_validate_gather_ids((const uint8_t *)idx->host_ptr, idx->numel * (is_i64 ? 8 : 4),
                                   idx->numel, rows, is_i64))
        return rt_qd_err(errcode, errbuf, errsz, "OOB", "QGATHER index out of bounds");
    int slot = rt_alloc_slot_ex(st, DT_F32, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    float *o = (float *)st->slots[slot].host_ptr;
    for (int64_t i = 0; i < idx->numel; ++i) {
        int64_t r = is_i64 ? ((const int64_t *)idx->host_ptr)[i] : (int64_t)((const int32_t *)idx->host_ptr)[i];
        rt_qd_dequant_row(f, (const uint8_t *)qw->host_ptr, (const uint16_t *)sc->host_ptr, nb, r, o + i * cols);
    }
    return true;
}
#endif /* RT_QD_STANDALONE */

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif /* ALIEN_ML_RT_QDECODE_H */
