#ifndef ALIEN_ML_RT_QDECODE_H
#define ALIEN_ML_RT_QDECODE_H
/* GGML-compatible block-quantized weights (Q8_0, Q4_0) for CPU LLM inference.
 *
 * Weight formats (bit-compatible with GGUF / llama.cpp blocks of 32 weights along K):
 *   Q8_0: 34-byte block {fp16 d, int8 qs[32]};   w[j] = d * qs[j]
 *   Q4_0: 18-byte block {fp16 d, uint8 qs[16]};  w[j] = d * ((qs[j] & 15) - 8),
 *                                                w[j + 16] = d * ((qs[j] >> 4) - 8)   (j < 16)
 * Activations are quantized per row to Q8_0 blocks the way llama.cpp's x86 quantize_row_q8_0 does:
 * amax over the block, d = fp16(amax / 127), q = round-half-even(x * (127 / amax)). An output is
 *   y = sum_b (float)isum_b * (d_w,b * d_a,b)
 * accumulated in block order with separate f32 multiplies and adds (never FMA), where isum_b is the
 * exact int32 dot product of the block. Every ISA tier (AVX-512 VNNI, AVX2, scalar), thread count and
 * batch size M computes exactly that sequence, so outputs are bit-identical across all of them, and a
 * prefill row equals the decode step of the same activation row.
 *
 * Packed layout (QD_PACK_W / QD_PACK_S): rows are grouped into panels of 16 and panels into pairs (the
 * row count is zero-padded to a whole pair). Weights are [pair][block][panel 0, panel 1][group][row][4]:
 * one 64-byte load gives 16 rows x 4 consecutive K values, the vpdpbusd operand for one broadcast
 * activation dword, and a thread streams each pair's blocks from one sequential run. Q8_0 bytes are
 * stored XOR 0x80 (unsigned w + 128); Q4_0 bytes are the raw GGUF nibble bytes (unsigned w + 8, low
 * nibble K = 4g + j, high nibble K = 16 + 4g + j). The unsigned bias is removed exactly by seeding each
 * block accumulator with -128 * sum(q_a) or -8 * sum(q_a). Scales are the raw fp16 d values laid out
 * [pair][block][32 rows]. Byte counts equal the GGUF tensor's (34 or 18 bytes per 32 weights) up to the
 * pair padding.
 *
 * Tiers need only AVX-512F + AVX-512 VNNI (no BW or DQ), else AVX2 (+F16C when present), else scalar.
 * Define RT_QD_STANDALONE to compile just the kernels (no daemon state) for unit harnesses. */

#if defined(__AVX512F__) || defined(__AVX2__)
#include <immintrin.h>
#endif
#include <math.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <float.h>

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

typedef enum { RT_QD_NONE = 0, RT_QD_Q8_0 = 1, RT_QD_Q4_0 = 2 } RtQdFmt;
typedef enum { RT_QD_TIER_SCALAR = 0, RT_QD_TIER_AVX2 = 1, RT_QD_TIER_VNNI512 = 2 } RtQdTier;

/* Maps a QGEMM / QD_PACK mode name to its block format; RT_QD_NONE for every other mode. */
static inline RtQdFmt rt_qd_parse_fmt(const char *s) {
    if (!s) return RT_QD_NONE;
    if (strcmp(s, "ggml_q8_0") == 0) return RT_QD_Q8_0;
    if (strcmp(s, "ggml_q4_0") == 0) return RT_QD_Q4_0;
    return RT_QD_NONE;
}

/* GGUF bytes of one 32-weight block. */
static inline int64_t rt_qd_raw_block_bytes(RtQdFmt f) { return f == RT_QD_Q8_0 ? 34 : 18; }
/* Packed weight bytes of one 16-row panel block. */
static inline int64_t rt_qd_panel_block_bytes(RtQdFmt f) { return f == RT_QD_Q8_0 ? 512 : 256; }
/* Unsigned weight bias removed by the block accumulator seed. */
static inline int32_t rt_qd_weight_bias(RtQdFmt f) { return f == RT_QD_Q8_0 ? 128 : 8; }
/* Panels allocated for n rows: ceil(n / 16) rounded up to even so kernels always run panel pairs (0 for
 * n < 1); written so that no n up to INT64_MAX overflows. */
static inline int64_t rt_qd_alloc_panels(int64_t n) {
    if (n < 1) return 0;
    int64_t np = (n - 1) / RT_QD_NR + 1;
    return np + (np & 1);
}

/* Exact fp16 -> f32 (subnormals, infinities and NaN included). */
static inline float rt_qd_f16_to_f32(uint16_t h) {
    uint32_t sign = (uint32_t)(h & 0x8000u) << 16;
    uint32_t e = (h >> 10) & 0x1Fu, m = h & 0x3FFu, bits;
    if (e == 0) {
        if (m == 0) {
            bits = sign;
        } else {
            float v = (float)m * (1.0f / 16777216.0f); /* m * 2^-24, exact */
            memcpy(&bits, &v, 4);
            bits |= sign;
        }
    } else if (e == 31) {
        bits = sign | 0x7F800000u | (m << 13);
    } else {
        bits = sign | ((e + 112u) << 23) | (m << 13);
    }
    float out;
    memcpy(&out, &bits, 4);
    return out;
}

/* Round-half-even f32 -> int32 on the IEEE bits (independent of MXCSR and fesetround). Callers pass
 * finite |x| < 2^24; |x| >= 2^31, infinities and NaN saturate by sign, so no shift or negation overflows. */
static inline int32_t rt_qd_rne(float x) {
    uint32_t u;
    memcpy(&u, &x, 4);
    uint32_t sign = u >> 31, e = (u >> 23) & 0xFFu, sig = (u & 0x7FFFFFu) | 0x800000u;
    if (e < 126u) return 0;                    /* |x| < 0.5 */
    if (e >= 158u) return sign ? INT32_MIN : INT32_MAX;
    if (e >= 150u) {                           /* integral already, |x| < 2^31 */
        int32_t mag = (int32_t)(sig << (e - 150u));
        return sign ? -mag : mag;
    }
    uint32_t shift = 150u - e;                 /* 1..24 fractional bits */
    uint32_t ip = sig >> shift, rem = sig & ((1u << shift) - 1u), half = 1u << (shift - 1u);
    if (rem > half || (rem == half && (ip & 1u))) ip++;
    return sign ? -(int32_t)ip : (int32_t)ip;
}

/* Round-half-even f32 -> fp16 bits; +-inf for |x| >= 65520, NaN stays NaN. */
static inline uint16_t rt_qd_f32_to_f16(float f) {
    uint32_t x;
    memcpy(&x, &f, 4);
    uint32_t sign = (x >> 16) & 0x8000u, ax = x & 0x7FFFFFFFu;
    if (ax >= 0x7F800000u) return (uint16_t)(sign | (ax > 0x7F800000u ? 0x7E00u : 0x7C00u));
    if (ax >= 0x477FF000u) return (uint16_t)(sign | 0x7C00u);
    if (ax < 0x38800000u) { /* below 2^-14: fp16 subnormal m * 2^-24 */
        float v;
        memcpy(&v, &ax, 4);
        return (uint16_t)(sign | (uint32_t)rt_qd_rne(v * 16777216.0f));
    }
    uint32_t mant = ax & 0x7FFFFFu, e = (ax >> 23) - 112u;
    uint32_t h = (e << 10) | (mant >> 13), rem = mant & 0x1FFFu;
    if (rem > 0x1000u || (rem == 0x1000u && (h & 1u))) h += 1u;
    return (uint16_t)(sign | h);
}

/* Unaligned little-endian dword load (one activation K group). */
static inline int32_t rt_qd_ld32(const int8_t *p) {
    int32_t v;
    memcpy(&v, p, 4);
    return v;
}

/* ---- Activation quantization ------------------------------------------------------------------ */

/* t iff f is an infinity or NaN, tested on the exponent bits so a signaling or quiet NaN never raises
 * FE_INVALID (an ordered compare against INFINITY would). */
static inline bool rt_qd_nonfinite(float f) {
    uint32_t u;
    memcpy(&u, &f, 4);
    return (u & 0x7F800000u) == 0x7F800000u;
}

/* Quantizes one 32-value block with finite inverse scale id (127 / amax): writes q, returns sum(q). */
static inline int32_t rt_qd_quant_block_scalar(const float *x, float id, int8_t *q) {
    int32_t sum = 0;
    for (int j = 0; j < RT_QD_QK; ++j) {
        int32_t v = rt_qd_rne(x[j] * id);
        v = v < -127 ? -127 : (v > 127 ? 127 : v);
        q[j] = (int8_t)v;
        sum += v;
    }
    return sum;
}

/* Largest |x| of one finite 32-value block, or -1 when the block holds an infinity or NaN. */
static inline float rt_qd_block_amax(const float *xb, RtQdTier tier) {
    float amax = 0.0f;
    (void)tier;
#if defined(__AVX512F__)
    if (tier == RT_QD_TIER_VNNI512) {
        const __m512i expm = _mm512_set1_epi32(0x7F800000), absm = _mm512_set1_epi32(0x7FFFFFFF);
        __m512i i0 = _mm512_castps_si512(_mm512_loadu_ps(xb)), i1 = _mm512_castps_si512(_mm512_loadu_ps(xb + 16));
        if (_mm512_cmpeq_epi32_mask(_mm512_and_si512(i0, expm), expm) |
            _mm512_cmpeq_epi32_mask(_mm512_and_si512(i1, expm), expm))
            return -1.0f;
        return _mm512_reduce_max_ps(_mm512_max_ps(_mm512_castsi512_ps(_mm512_and_si512(i0, absm)),
                                                  _mm512_castsi512_ps(_mm512_and_si512(i1, absm))));
    }
#endif
    for (int j = 0; j < RT_QD_QK; ++j) {
        if (rt_qd_nonfinite(xb[j])) return -1.0f;
        float ax = fabsf(xb[j]);
        if (ax > amax) amax = ax;
    }
    return amax;
}

/* Quantizes one 32-value block into qb, *db, *corrb; returns false on NaN/Inf or fp16 scale overflow. */
static inline bool rt_qd_quant_block(const float *xb, int32_t bias, int8_t *qb, float *db, int32_t *corrb,
                                     RtQdTier tier) {
    float amax = rt_qd_block_amax(xb, tier);
    if (amax < 0.0f) return false;
    uint16_t h = rt_qd_f32_to_f16(amax / 127.0f);
    if ((h & 0x7C00u) == 0x7C00u) return false;
    *db = rt_qd_f16_to_f32(h);
    int32_t sum = 0;
    if ((h & 0x7FFFu) == 0) {
        memset(qb, 0, RT_QD_QK);
    } else {
        float id = 127.0f / amax; /* amax >= 127 * 2^-25 here, so id is finite */
#if defined(__AVX512F__)
        if (tier == RT_QD_TIER_VNNI512) {
            __m512 vid = _mm512_set1_ps(id);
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
        } else
#endif
        {
            sum = rt_qd_quant_block_scalar(xb, id, qb);
        }
    }
    *corrb = -bias * sum;
    return true;
}

/* Quantizes an activation row of k = 32 * nb values: q (k int8), d (nb f32 holding fp16 values) and
 * corr (nb int32 = -bias * sum(q)). The fp16 scale d = fp16(amax / 127) is computed first: a block whose
 * scale rounds to zero contributes exactly 0 to every output, so all tiers store q = 0 for it (127 / amax
 * may not even be finite there). Returns false on any NaN/Inf input or a scale that overflows fp16. */
static bool rt_qd_quant_row(const float *x, int64_t nb, int32_t bias, int8_t *q, float *d, int32_t *corr,
                            RtQdTier tier) {
    for (int64_t b = 0; b < nb; ++b) {
        if (!rt_qd_quant_block(x + b * RT_QD_QK, bias, q + b * RT_QD_QK, &d[b], &corr[b], tier))
            return false;
    }
    return true;
}

/* ---- Scalar tier ------------------------------------------------------------------------------ */

/* Reference panel dot: 16 outputs of one activation row against panel wp/sp over nb blocks. */
static void rt_qd_panel_scalar(RtQdFmt f, const int8_t *qa, const float *da, const int32_t *corr,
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
                for (int g = 0; g < 4; ++g)
                    for (int j = 0; j < 4; ++j) {
                        uint8_t byte = wb[g * 64 + r * 4 + j];
                        isum += (int32_t)(byte & 15u) * (int32_t)ab[4 * g + j] +
                                (int32_t)(byte >> 4) * (int32_t)ab[16 + 4 * g + j];
                    }
            }
            float s = rt_qd_f16_to_f32(sp[b * 2 * RT_QD_NR + r]) * da[b];
            acc[r] = acc[r] + (float)isum * s;
        }
    }
    for (int r = 0; r < RT_QD_NR; ++r) out16[r] = acc[r];
}

/* ---- AVX2 tier -------------------------------------------------------------------------------- */
#if RT_QD_HAVE_AVX2
/* Converts 8 fp16 scales to f32 exactly (F16C when available). */
static inline __m256 rt_qd_cvt8_f16(const uint16_t *s) {
#if defined(__F16C__)
    return _mm256_cvtph_ps(_mm_loadu_si128((const __m128i *)(const void *)s));
#else
    float t[8];
    for (int i = 0; i < 8; ++i) t[i] = rt_qd_f16_to_f32(s[i]);
    return _mm256_loadu_ps(t);
#endif
}

/* Exact s32 lane pairs of 8 rows x 4 K: madd of zero-extended weight bytes and the broadcast group. */
static inline void rt_qd_avx2_madd8(__m256i w8x4, __m256i a16, __m256i *lo, __m256i *hi) {
    __m256i wl = _mm256_cvtepu8_epi16(_mm256_castsi256_si128(w8x4));
    __m256i wh = _mm256_cvtepu8_epi16(_mm256_extracti128_si256(w8x4, 1));
    *lo = _mm256_add_epi32(*lo, _mm256_madd_epi16(wl, a16));
    *hi = _mm256_add_epi32(*hi, _mm256_madd_epi16(wh, a16));
}

/* Folds the four lane-pair accumulators of 8 rows into per-row int32 sums plus the block seed. */
static inline __m256i rt_qd_avx2_rows8(__m256i lo, __m256i hi, int32_t seed) {
    __m256i h = _mm256_hadd_epi32(lo, hi); /* [r0 r1 r4 r5 | r2 r3 r6 r7] */
    h = _mm256_permutevar8x32_epi32(h, _mm256_setr_epi32(0, 1, 4, 5, 2, 3, 6, 7));
    return _mm256_add_epi32(h, _mm256_set1_epi32(seed));
}

/* AVX2 panel dot with the scalar tier's exact block sums and f32 operation order. */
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
/* One block's exact int32 sums for a panel pair (16 rows each), split over two chains per panel. */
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

/* Software prefetch of the M = 1 Q8_0 matvec: each 1 KiB panel-pair block (16 cache lines per 8 VNNI ops)
 * prefetches the block two ahead into L1 and the block eight ahead into L2. The far stream runs past 4 KiB
 * page boundaries, where the hardware streamer stops, so page walks start early; measured on contended
 * Genoa it lifted Q8_0 decode from 75 to 103 GB/s on 4 KiB pages and kept the edge on huge pages. Q4_0
 * (8 lines per block) already streams at bandwidth without it. */
#define RT_QD_Q8_PF_BYTES 2048
#define RT_QD_Q8_PF_FAR_BYTES 8192

/* M = 1 matvec of a panel pair: outputs rows [16p, 16p + 32) of one activation row.
 * When pf_next is true, caller guarantees a contiguous adjacent pair follows [w0, w0 + 2*nb*2*pb)
 * and [s0, s0 + 2*nb*2*RT_QD_NR); every prefetch offset is strictly bounded by total_b. */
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
            RT_QD_VNNI_Q8_GROUP(0);
            RT_QD_VNNI_Q8_GROUP(2);
            RT_QD_VNNI_Q8_GROUP(4);
            RT_QD_VNNI_Q8_GROUP(6);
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
            RT_QD_VNNI_Q4_GROUP(0);
            RT_QD_VNNI_Q4_GROUP(1);
            RT_QD_VNNI_Q4_GROUP(2);
            RT_QD_VNNI_Q4_GROUP(3);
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

/* MR activation rows x one panel pair over all blocks (prefill microkernel). Separate Q8 and Q4
 * functions keep Q8 at MR <= 6 (zero ZMM spills on both GCC and Clang) and Q4 at MR <= 4 (zero
 * ZMM spills) with bounded L1 software prefetching along the packed weight stream. */
#define RT_QD_DEF_TILE_Q8(MR, GU)                                                                             \
    static void rt_qd_tile_q8_vnni_##MR(const int8_t *qa, int64_t k, const float *da,                         \
                                        const int32_t *corr, const uint8_t *w0, const uint16_t *s0,           \
                                        int64_t nb, float *out) {                                             \
        const int64_t pb = RT_QD_NR * RT_QD_QK;                                                               \
        const uint8_t *w1 = w0 + pb;                                                                          \
        const uint16_t *s1 = s0 + RT_QD_NR;                                                                   \
        __m512 acc0[MR], acc1[MR];                                                                            \
        _Pragma("GCC unroll 6") for (int i = 0; i < MR; ++i) {                                                \
            acc0[i] = _mm512_setzero_ps();                                                                    \
            acc1[i] = _mm512_setzero_ps();                                                                    \
        }                                                                                                     \
        for (int64_t b = 0; b < nb; ++b) {                                                                    \
            const uint8_t *wb0 = w0 + b * 2 * pb, *wb1 = w1 + b * 2 * pb;                                     \
            if (b + 3 <= nb) {                                                                                \
                const uintptr_t pf = (uintptr_t)wb0 + 2048u;                                                  \
                _mm_prefetch((const char *)pf, _MM_HINT_T0);                                                  \
                _mm_prefetch((const char *)(pf + 256u), _MM_HINT_T0);                                         \
                _mm_prefetch((const char *)(pf + 512u), _MM_HINT_T0);                                         \
                _mm_prefetch((const char *)(pf + 768u), _MM_HINT_T0);                                         \
            }                                                                                                 \
            __m512i x0[MR], x1[MR];                                                                           \
            _Pragma("GCC unroll 6") for (int i = 0; i < MR; ++i) {                                            \
                x0[i] = _mm512_set1_epi32(corr[i * nb + b]);                                                  \
                x1[i] = x0[i];                                                                                \
            }                                                                                                 \
            GU for (int g = 0; g < 8; ++g) {                                                                  \
                __m512i v0 = _mm512_loadu_si512((const void *)(wb0 + 64 * g));                                \
                __m512i v1 = _mm512_loadu_si512((const void *)(wb1 + 64 * g));                                \
                _Pragma("GCC unroll 6") for (int i = 0; i < MR; ++i) {                                        \
                    __m512i a = _mm512_set1_epi32(rt_qd_ld32(qa + i * k + b * RT_QD_QK + 4 * g));             \
                    x0[i] = _mm512_dpbusd_epi32(x0[i], v0, a);                                                \
                    x1[i] = _mm512_dpbusd_epi32(x1[i], v1, a);                                                \
                }                                                                                             \
            }                                                                                                 \
            __m512 dw0 = _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s0 + b * 2 * RT_QD_NR))); \
            __m512 dw1 = _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s1 + b * 2 * RT_QD_NR))); \
            _Pragma("GCC unroll 6") for (int i = 0; i < MR; ++i) {                                            \
                __m512 d = _mm512_set1_ps(da[i * nb + b]);                                                    \
                acc0[i] = _mm512_add_ps(acc0[i], _mm512_mul_ps(_mm512_cvtepi32_ps(x0[i]), _mm512_mul_ps(dw0, d))); \
                acc1[i] = _mm512_add_ps(acc1[i], _mm512_mul_ps(_mm512_cvtepi32_ps(x1[i]), _mm512_mul_ps(dw1, d))); \
            }                                                                                                 \
        }                                                                                                     \
        _Pragma("GCC unroll 6") for (int i = 0; i < MR; ++i) {                                                \
            _mm512_storeu_ps(out + i * 32, acc0[i]);                                                          \
            _mm512_storeu_ps(out + i * 32 + 16, acc1[i]);                                                     \
        }                                                                                                     \
    }
RT_QD_DEF_TILE_Q8(1, _Pragma("GCC unroll 8"))
RT_QD_DEF_TILE_Q8(2, _Pragma("GCC unroll 8"))
RT_QD_DEF_TILE_Q8(3, _Pragma("GCC unroll 8"))
RT_QD_DEF_TILE_Q8(4, _Pragma("GCC unroll 8"))
#if defined(__clang__)
RT_QD_DEF_TILE_Q8(5, _Pragma("GCC unroll 4"))
RT_QD_DEF_TILE_Q8(6, _Pragma("GCC unroll 4"))
#else
RT_QD_DEF_TILE_Q8(5, _Pragma("GCC unroll 8"))
RT_QD_DEF_TILE_Q8(6, _Pragma("GCC unroll 8"))
#endif
#undef RT_QD_DEF_TILE_Q8

#define RT_QD_DEF_TILE_Q4(MR)                                                                                 \
    static void rt_qd_tile_q4_vnni_##MR(const int8_t *qa, int64_t k, const float *da,                         \
                                        const int32_t *corr, const uint8_t *w0, const uint16_t *s0,           \
                                        int64_t nb, float *out) {                                             \
        const int64_t pb = RT_QD_NR * (RT_QD_QK / 2);                                                         \
        const uint8_t *w1 = w0 + pb;                                                                          \
        const uint16_t *s1 = s0 + RT_QD_NR;                                                                   \
        const __m512i m4 = _mm512_set1_epi32(0x0F0F0F0F);                                                     \
        __m512 acc0[MR], acc1[MR];                                                                            \
        _Pragma("GCC unroll 4") for (int i = 0; i < MR; ++i) {                                                \
            acc0[i] = _mm512_setzero_ps();                                                                    \
            acc1[i] = _mm512_setzero_ps();                                                                    \
        }                                                                                                     \
        for (int64_t b = 0; b < nb; ++b) {                                                                    \
            const uint8_t *wb0 = w0 + b * 2 * pb, *wb1 = w1 + b * 2 * pb;                                     \
            if (b + 5 <= nb) {                                                                                \
                const uintptr_t pf = (uintptr_t)wb0 + 2048u;                                                  \
                _mm_prefetch((const char *)pf, _MM_HINT_T0);                                                  \
                _mm_prefetch((const char *)(pf + 256u), _MM_HINT_T0);                                         \
            }                                                                                                 \
            __m512i x0[MR], x1[MR];                                                                           \
            _Pragma("GCC unroll 4") for (int i = 0; i < MR; ++i) {                                            \
                x0[i] = _mm512_set1_epi32(corr[i * nb + b]);                                                  \
                x1[i] = x0[i];                                                                                \
            }                                                                                                 \
            _Pragma("GCC unroll 4") for (int g = 0; g < 4; ++g) {                                             \
                __m512i v0 = _mm512_loadu_si512((const void *)(wb0 + 64 * g));                                \
                __m512i v1 = _mm512_loadu_si512((const void *)(wb1 + 64 * g));                                \
                __m512i l0 = _mm512_and_si512(v0, m4), l1 = _mm512_and_si512(v1, m4);                         \
                __m512i h0 = _mm512_and_si512(_mm512_srli_epi32(v0, 4), m4);                                  \
                __m512i h1 = _mm512_and_si512(_mm512_srli_epi32(v1, 4), m4);                                  \
                _Pragma("GCC unroll 4") for (int i = 0; i < MR; ++i) {                                        \
                    const int8_t *ai = qa + i * k + b * RT_QD_QK;                                             \
                    __m512i al = _mm512_set1_epi32(rt_qd_ld32(ai + 4 * g));                                   \
                    __m512i ah = _mm512_set1_epi32(rt_qd_ld32(ai + 16 + 4 * g));                              \
                    x0[i] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(x0[i], l0, al), h0, ah);                  \
                    x1[i] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(x1[i], l1, al), h1, ah);                  \
                }                                                                                             \
            }                                                                                                 \
            __m512 dw0 = _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s0 + b * 2 * RT_QD_NR))); \
            __m512 dw1 = _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(s1 + b * 2 * RT_QD_NR))); \
            _Pragma("GCC unroll 4") for (int i = 0; i < MR; ++i) {                                            \
                __m512 d = _mm512_set1_ps(da[i * nb + b]);                                                    \
                acc0[i] = _mm512_add_ps(acc0[i], _mm512_mul_ps(_mm512_cvtepi32_ps(x0[i]), _mm512_mul_ps(dw0, d))); \
                acc1[i] = _mm512_add_ps(acc1[i], _mm512_mul_ps(_mm512_cvtepi32_ps(x1[i]), _mm512_mul_ps(dw1, d))); \
            }                                                                                                 \
        }                                                                                                     \
        _Pragma("GCC unroll 4") for (int i = 0; i < MR; ++i) {                                                \
            _mm512_storeu_ps(out + i * 32, acc0[i]);                                                          \
            _mm512_storeu_ps(out + i * 32 + 16, acc1[i]);                                                     \
        }                                                                                                     \
    }
RT_QD_DEF_TILE_Q4(1)
RT_QD_DEF_TILE_Q4(2)
RT_QD_DEF_TILE_Q4(3)
RT_QD_DEF_TILE_Q4(4)
#undef RT_QD_DEF_TILE_Q4

#define RT_QD_MR_Q8 6
#define RT_QD_MR_Q4 4
typedef void (*RtQdTileFn)(const int8_t *, int64_t, const float *, const int32_t *, const uint8_t *,
                           const uint16_t *, int64_t, float *);
static const RtQdTileFn rt_qd_tiles_q8_vnni[RT_QD_MR_Q8 + 1] = {
    NULL, rt_qd_tile_q8_vnni_1, rt_qd_tile_q8_vnni_2, rt_qd_tile_q8_vnni_3,
    rt_qd_tile_q8_vnni_4, rt_qd_tile_q8_vnni_5, rt_qd_tile_q8_vnni_6
};
static const RtQdTileFn rt_qd_tiles_q4_vnni[RT_QD_MR_Q4 + 1] = {
    NULL, rt_qd_tile_q4_vnni_1, rt_qd_tile_q4_vnni_2, rt_qd_tile_q4_vnni_3, rt_qd_tile_q4_vnni_4
};
#endif

/* ---- Tier dispatch ---------------------------------------------------------------------------- */

/* Computes rows [row0, row0 + mr) x panels [p, p + 2) into out (row stride 32). */
static void rt_qd_tile(RtQdTier tier, RtQdFmt f, const int8_t *qa, int64_t k, const float *da, const int32_t *corr,
                       const uint8_t *qw, const uint16_t *sc, int64_t nb, int64_t p, int64_t mr, float *out) {
    const int64_t pb = rt_qd_panel_block_bytes(f);
    (void)tier; /* unused when no SIMD tier is compiled */
    const uint8_t *w0 = qw + (p / 2) * nb * 2 * pb;
    const uint16_t *s0 = sc + (p / 2) * nb * 2 * RT_QD_NR;
#if RT_QD_HAVE_VNNI512
    if (tier == RT_QD_TIER_VNNI512) {
        if (mr == 1) {
            rt_qd_gemv2_vnni(f, qa, da, corr, w0, s0, nb, out);
        } else if (f == RT_QD_Q8_0) {
            for (int64_t i = 0; i < mr; i += RT_QD_MR_Q8) {
                int64_t c = mr - i < RT_QD_MR_Q8 ? mr - i : RT_QD_MR_Q8;
                rt_qd_tiles_q8_vnni[c](qa + i * k, k, da + i * nb, corr + i * nb, w0, s0, nb, out + i * 32);
            }
        } else {
            for (int64_t i = 0; i < mr; i += RT_QD_MR_Q4) {
                int64_t c = mr - i < RT_QD_MR_Q4 ? mr - i : RT_QD_MR_Q4;
                rt_qd_tiles_q4_vnni[c](qa + i * k, k, da + i * nb, corr + i * nb, w0, s0, nb, out + i * 32);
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

/* ---- Packing and dequantization --------------------------------------------------------------- */

/* GGUF source row of output row r: identity, or the inverse of llama.cpp's Q/K RoPE row permutation
 * (HF row h*hd + s*hd/2 + i is GGUF row h*hd + 2*i + s) when heads > 0. */
static inline int64_t rt_qd_src_row(int64_t r, int64_t n, int64_t heads) {
    if (heads <= 0) return r;
    int64_t hd = n / heads, half = hd / 2;
    int64_t h = r / hd, rem = r % hd, s = rem / half, i = rem % half;
    return h * hd + 2 * i + s;
}

/* Packs panels [p0, p1) of a GGUF tensor (n rows of nb raw blocks) into the interleaved weight layout.
 * Precomputes the 16 row pointers per panel and moves 4-byte K groups via uint32_t loads/stores. */
static void rt_qd_pack_w_range(RtQdFmt f, const uint8_t *raw, int64_t n, int64_t nb, int64_t heads,
                               uint8_t *dst, int64_t p0, int64_t p1) {
    const int64_t bs = rt_qd_raw_block_bytes(f), pb = rt_qd_panel_block_bytes(f);
    const int64_t row_bytes = nb * bs;
    const uint32_t xorm = f == RT_QD_Q8_0 ? 0x80808080u : 0u;
    const uint32_t padv = f == RT_QD_Q8_0 ? 0x80808080u : 0x88888888u;
    const int groups = f == RT_QD_Q8_0 ? 8 : 4;
    for (int64_t p = p0; p < p1; ++p) {
        const uint8_t *rptr[RT_QD_NR];
        for (int r = 0; r < RT_QD_NR; ++r) {
            int64_t row = p * RT_QD_NR + r;
            rptr[r] = row < n ? raw + rt_qd_src_row(row, n, heads) * row_bytes + 2 : NULL;
        }
        uint8_t *dp_base = dst + (p / 2) * nb * 2 * pb + (p & 1) * pb;
        for (int64_t b = 0; b < nb; ++b) {
            uint8_t *db = dp_base + b * 2 * pb;
            int64_t boff = b * bs;
            for (int r = 0; r < RT_QD_NR; ++r) {
                const uint8_t *qs = rptr[r] ? rptr[r] + boff : NULL;
                if (qs) {
                    for (int g = 0; g < groups; ++g) {
                        uint32_t v;
                        memcpy(&v, qs + 4 * g, 4);
                        v ^= xorm;
                        memcpy(db + g * 64 + r * 4, &v, 4);
                    }
                } else {
                    for (int g = 0; g < groups; ++g) memcpy(db + g * 64 + r * 4, &padv, 4);
                }
            }
        }
    }
}

/* Gathers the fp16 scales of panels [p0, p1) into [pair][b][32]; returns false on an Inf/NaN scale. */
static bool rt_qd_pack_s_range(RtQdFmt f, const uint8_t *raw, int64_t n, int64_t nb, int64_t heads,
                               uint16_t *dst, int64_t p0, int64_t p1) {
    const int64_t bs = rt_qd_raw_block_bytes(f), row_bytes = nb * bs;
    bool ok = true;
    for (int64_t p = p0; p < p1; ++p) {
        const uint8_t *rptr[RT_QD_NR];
        for (int r = 0; r < RT_QD_NR; ++r) {
            int64_t row = p * RT_QD_NR + r;
            rptr[r] = row < n ? raw + rt_qd_src_row(row, n, heads) * row_bytes : NULL;
        }
        uint16_t *sp_base = dst + (p / 2) * nb * 2 * RT_QD_NR + (p & 1) * RT_QD_NR;
        for (int64_t b = 0; b < nb; ++b) {
            uint16_t *sb = sp_base + b * 2 * RT_QD_NR;
            int64_t boff = b * bs;
            for (int r = 0; r < RT_QD_NR; ++r) {
                uint16_t h = 0;
                if (rptr[r]) {
                    const uint8_t *blk = rptr[r] + boff;
                    h = (uint16_t)(blk[0] | (blk[1] << 8));
                    if ((h & 0x7C00u) == 0x7C00u) ok = false;
                }
                sb[r] = h;
            }
        }
    }
    return ok;
}

/* Single-pass combined pack of weights and fp16 scales for panels [p0, p1); returns false on Inf/NaN scale. */
static bool rt_qd_pack_ws_range(RtQdFmt f, const uint8_t *raw, int64_t n, int64_t nb, int64_t heads,
                                uint8_t *dw, uint16_t *ds, int64_t p0, int64_t p1) {
    const int64_t bs = rt_qd_raw_block_bytes(f), pb = rt_qd_panel_block_bytes(f);
    const int64_t row_bytes = nb * bs;
    const uint32_t xorm = f == RT_QD_Q8_0 ? 0x80808080u : 0u;
    const uint32_t padv = f == RT_QD_Q8_0 ? 0x80808080u : 0x88888888u;
    const int groups = f == RT_QD_Q8_0 ? 8 : 4;
    bool ok = true;
    for (int64_t p = p0; p < p1; ++p) {
        const uint8_t *rptr[RT_QD_NR];
        for (int r = 0; r < RT_QD_NR; ++r) {
            int64_t row = p * RT_QD_NR + r;
            rptr[r] = row < n ? raw + rt_qd_src_row(row, n, heads) * row_bytes : NULL;
        }
        uint8_t *dp_base = dw + (p / 2) * nb * 2 * pb + (p & 1) * pb;
        uint16_t *sp_base = ds + (p / 2) * nb * 2 * RT_QD_NR + (p & 1) * RT_QD_NR;
        for (int64_t b = 0; b < nb; ++b) {
            uint8_t *db = dp_base + b * 2 * pb;
            uint16_t *sb = sp_base + b * 2 * RT_QD_NR;
            int64_t boff = b * bs;
            for (int r = 0; r < RT_QD_NR; ++r) {
                const uint8_t *blk = rptr[r] ? rptr[r] + boff : NULL;
                if (blk) {
                    uint16_t h = (uint16_t)(blk[0] | (blk[1] << 8));
                    if ((h & 0x7C00u) == 0x7C00u) ok = false;
                    sb[r] = h;
                    const uint8_t *qs = blk + 2;
                    for (int g = 0; g < groups; ++g) {
                        uint32_t v;
                        memcpy(&v, qs + 4 * g, 4);
                        v ^= xorm;
                        memcpy(db + g * 64 + r * 4, &v, 4);
                    }
                } else {
                    sb[r] = 0;
                    for (int g = 0; g < groups; ++g) memcpy(db + g * 64 + r * 4, &padv, 4);
                }
            }
        }
    }
    return ok;
}

/* Dequantizes packed row `row` (k = 32 * nb values) exactly like ggml's dequantize_row_q8_0 / q4_0. */
static void rt_qd_dequant_row(RtQdFmt f, const uint8_t *qw, const uint16_t *sc, int64_t nb, int64_t row, float *out) {
    const int64_t pb = rt_qd_panel_block_bytes(f);
    int64_t p = row / RT_QD_NR;
    int r = (int)(row % RT_QD_NR);
    for (int64_t b = 0; b < nb; ++b) {
        const uint8_t *wb = qw + (((p / 2) * nb + b) * 2 + (p & 1)) * pb;
        float d = rt_qd_f16_to_f32(sc[((p / 2) * nb + b) * 2 * RT_QD_NR + (p & 1) * RT_QD_NR + r]);
        float *ob = out + b * RT_QD_QK;
        if (f == RT_QD_Q8_0) {
            for (int g = 0; g < 8; ++g)
                for (int j = 0; j < 4; ++j)
                    ob[4 * g + j] = (float)(int8_t)(wb[g * 64 + r * 4 + j] ^ 0x80u) * d;
        } else {
            for (int g = 0; g < 4; ++g)
                for (int j = 0; j < 4; ++j) {
                    uint8_t byte = wb[g * 64 + r * 4 + j];
                    ob[4 * g + j] = (float)((int)(byte & 15u) - 8) * d;
                    ob[16 + 4 * g + j] = (float)((int)(byte >> 4) - 8) * d;
                }
        }
    }
}

/* Quantizes one row of k = 32 * nb f32 weights into GGUF blocks exactly like ggml's quantize_row_q8_0_ref
 * (d = amax / 127, q = roundf(x / d)) or quantize_row_q4_0_ref (d = max / -8 for the signed value of
 * largest magnitude, q = min(15, trunc(x / d + 8.5))), so the bytes equal llama-quantize's output for
 * the same f32 values. 1 / d is formed in double (the same correctly rounded f32 as 1.0f / d) so it
 * never overflows: when 0 < |d| < 1 / FLT_MAX, where ggml's int8 conversions would be undefined, every
 * quant byte is 0 (what x86 llama.cpp produces there) under a zero fp16 scale. Returns false on NaN or
 * Inf input and when the fp16 scale would be infinite (|d| >= 65520). */
static bool rt_qd_quantize_row_ref(RtQdFmt f, const float *x, int64_t nb, uint8_t *raw) {
    const int64_t bs = rt_qd_raw_block_bytes(f);
    for (int64_t b = 0; b < nb; ++b) {
        const float *xb = x + b * RT_QD_QK;
        uint8_t *blk = raw + b * bs;
        float amax = 0.0f, mx = 0.0f;
        for (int j = 0; j < RT_QD_QK; ++j) {
            if (rt_qd_nonfinite(xb[j])) return false;
            float ax = fabsf(xb[j]);
            if (amax < ax) {
                amax = ax;
                mx = xb[j];
            }
        }
        float d = f == RT_QD_Q8_0 ? amax / 127.0f : mx / -8.0f;
        uint16_t h = rt_qd_f32_to_f16(d);
        if ((h & 0x7C00u) == 0x7C00u) return false;
        double idd = d != 0.0f ? 1.0 / (double)d : 0.0;
        bool zero = !(fabs(idd) <= (double)FLT_MAX);
        float id = zero ? 0.0f : (float)idd;
        blk[0] = (uint8_t)(h & 0xFFu);
        blk[1] = (uint8_t)(h >> 8);
        if (zero) {
            memset(blk + 2, 0, (size_t)(bs - 2));
        } else if (f == RT_QD_Q8_0) {
            for (int j = 0; j < RT_QD_QK; ++j) blk[2 + j] = (uint8_t)(int8_t)roundf(xb[j] * id);
        } else {
            for (int j = 0; j < RT_QD_QK / 2; ++j) {
                int x0 = (int)(xb[j] * id + 8.5f), x1 = (int)(xb[j + 16] * id + 8.5f);
                x0 = x0 < 0 ? 0 : (x0 > 15 ? 15 : x0);
                x1 = x1 < 0 ? 0 : (x1 > 15 ? 15 : x1);
                blk[2 + j] = (uint8_t)(x0 | (x1 << 4));
            }
        }
    }
    return true;
}

/* Activation rows per M > 1 work unit: one unit is a panel pair times up to this many rows. */
#define RT_QD_ROWS_PER_UNIT 16

/* Shared state of one quantized product: Q8_0 activation rows and the packed weights. */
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

/* Runs work units [u0, u1) (panel-pair major, row tiles minor) and stores the valid output columns. */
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

/* Pool entry: 100% dynamic work-stealing with fine chunks so any delayed or preempted vCPU never stalls
 * the other threads at the join barrier. Every output element is computed by exactly one kernel call. */
static void rt_qd_gemm_worker(void *arg, int tid, int nt) {
    RtQdGemmTask *t = (RtQdGemmTask *)arg;
    int64_t units = t->pairs * t->rtiles;
    (void)tid;
    (void)nt;
    int64_t ch = t->chunk;
    for (;;) {
        int64_t u0 = atomic_fetch_add_explicit(&t->next, ch, memory_order_relaxed);
        if (u0 >= units) break;
        rt_qd_gemm_units(t, u0, u0 + ch < units ? u0 + ch : units);
    }
}

/* Shared state of a parallel activation quantization. */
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

/* Pool entry: quantizes an even split of the activation rows, flagging non-finite input. */
static void rt_qd_quant_worker(void *arg, int tid, int nt) {
    RtQdQuantTask *t = (RtQdQuantTask *)arg;
    for (int64_t i = t->m * tid / nt; i < t->m * (tid + 1) / nt; ++i)
        if (!rt_qd_quant_row(t->x + i * t->k, t->nb, t->bias, t->qa + i * t->k, t->da + i * t->nb,
                             t->corr + i * t->nb, t->tier))
            atomic_store_explicit(&t->bad, true, memory_order_relaxed);
}

#ifndef RT_QD_STANDALONE
/* ---- Daemon ops (FILE_READ, QD_QUANTIZE, QD_PACK_W/S, QGEMM ggml_q8_0 / ggml_q4_0, QGATHER) ---- */

/* Records an op error code and message; always returns false. */
static inline bool rt_qd_err(char *errcode, char *errbuf, size_t errsz, const char *code, const char *msg) {
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
    return false;
}

/* Grows the session's 64-byte-aligned activation scratch (RtState-owned like rt_qgemm_scratch, so the
 * daemon and every FFI session free it in rt_cleanup_all; it never shrinks). NULL on OOM. */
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

/* Trims oversized one-shot scratch allocations (> 32 MiB) so idle sessions do not retain peak bursts. */
static inline void rt_qd_scratch_trim(RtState *st) {
    if (st && st->qd_scratch_cap > ((size_t)32u << 20)) {
        free(st->qd_scratch);
        st->qd_scratch = NULL;
        st->qd_scratch_cap = 0;
    }
}

/* Releases the session's activation scratch and cached iSTFT twiddle table. */
static void rt_qd_scratch_free(RtState *st) {
    if (!st) return;
    free(st->qd_scratch);
    st->qd_scratch = NULL;
    st->qd_scratch_cap = 0;
    free(st->istft_tw_buf);
    st->istft_tw_buf = NULL;
    st->istft_tw_nfft = 0;
}

/* Kernel tier of this process: the best compiled tier, capped by ALIEN_ML_QGEMM_IMPL=scalar|avx2 (cached). */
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

/* Validates a packed (qw, sc) pair for n x k and returns its block count, or -1 with the error set. */
static int64_t rt_qd_check_packed(RtQdFmt f, const RtSlot *qw, const RtSlot *sc, int64_t n, int64_t k,
                                  char *errcode, char *errbuf, size_t errsz) {
    int64_t np = 0, nbp = 0, wbytes = 0, scn = 0;
    if (!qw || !sc) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid packed weight handle"), -1;
    if (qw->dtype != DT_U8 || sc->dtype != DT_F16)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "ggml packed weights need u8 data and f16 scales"), -1;
    if (n < 1 || k < RT_QD_QK || k % RT_QD_QK != 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "ggml formats need n >= 1 and k a multiple of 32"), -1;
    np = rt_qd_alloc_panels(n);
    if (__builtin_mul_overflow(np, k / RT_QD_QK, &nbp) ||
        __builtin_mul_overflow(nbp, rt_qd_panel_block_bytes(f), &wbytes) ||
        __builtin_mul_overflow(nbp, (int64_t)RT_QD_NR, &scn))
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "ggml packed size overflow"), -1;
    if (qw->numel != wbytes || sc->numel != scn)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "ggml packed weight/scale size mismatch"), -1;
    return k / RT_QD_QK;
}

/* Shared state of a parallel pack. */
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

/* Pool entry: packs an even split of the panels (with SIGBUS guard when reading an mmap'd file). */
static void rt_qd_pack_worker(void *arg, int tid, int nt) {
    RtQdPackTask *t = (RtQdPackTask *)arg;
    int64_t p0 = t->np * tid / nt, p1 = t->np * (tid + 1) / nt;
    if (t->use_sigbus) {
        RT_SIGBUS_TRY_BEGIN()
            if (t->w && t->s) {
                if (!rt_qd_pack_ws_range(t->f, t->raw, t->n, t->nb, t->heads, t->w, t->s, p0, p1))
                    atomic_store_explicit(&t->bad, true, memory_order_relaxed);
            } else if (t->w) {
                rt_qd_pack_w_range(t->f, t->raw, t->n, t->nb, t->heads, t->w, p0, p1);
            } else if (!rt_qd_pack_s_range(t->f, t->raw, t->n, t->nb, t->heads, t->s, p0, p1)) {
                atomic_store_explicit(&t->bad, true, memory_order_relaxed);
            }
        RT_SIGBUS_CATCH()
            atomic_store_explicit(&t->sigbus, true, memory_order_relaxed);
        RT_SIGBUS_TRY_END()
        return;
    }
    if (t->w && t->s) {
        if (!rt_qd_pack_ws_range(t->f, t->raw, t->n, t->nb, t->heads, t->w, t->s, p0, p1))
            atomic_store_explicit(&t->bad, true, memory_order_relaxed);
    } else if (t->w) {
        rt_qd_pack_w_range(t->f, t->raw, t->n, t->nb, t->heads, t->w, p0, p1);
    } else if (!rt_qd_pack_s_range(t->f, t->raw, t->n, t->nb, t->heads, t->s, p0, p1)) {
        atomic_store_explicit(&t->bad, true, memory_order_relaxed);
    }
}

/* QD_PACK_W / QD_PACK_S <fmt> <raw> <n> <k> <heads>: converts a GGUF tensor (n rows of k/32 raw blocks, u8)
 * into packed u8 weights or fp16 scales. heads > 0 undoes llama.cpp's Q/K RoPE row permutation. */
static bool rt_qd_op_pack(RtState *st, bool weights, const char *fmt_s, const RtSlot *raw, int64_t n, int64_t k,
                          int64_t heads, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (raw && raw->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QD_PACK is CPU-only");
    if (!raw) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QD_PACK source handle");
    if (f == RT_QD_NONE) return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "QD_PACK format must be ggml_q8_0 or ggml_q4_0");
    if (raw->dtype != DT_U8) return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QD_PACK source must be u8");
    if (n < 1 || k < RT_QD_QK || k % RT_QD_QK != 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QD_PACK needs n >= 1 and k a multiple of 32");
    if (heads < 0 || (heads > 0 && (n % heads != 0 || (n / heads) % 2 != 0)))
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "QD_PACK heads must split n into even head rows");
    int64_t nb = k / RT_QD_QK, np = rt_qd_alloc_panels(n), raw_n = 0, nbp = 0, out_n = 0;
    if (__builtin_mul_overflow(n, nb, &raw_n) || __builtin_mul_overflow(raw_n, rt_qd_raw_block_bytes(f), &raw_n) ||
        __builtin_mul_overflow(np, nb, &nbp) ||
        __builtin_mul_overflow(nbp, weights ? rt_qd_panel_block_bytes(f) : (int64_t)RT_QD_NR, &out_n))
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "QD_PACK size overflow");
    if (raw->numel != raw_n) return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QD_PACK source size != n * k/32 blocks");
    int slot = rt_alloc_slot_ex(st, weights ? DT_U8 : DT_F16, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    RtQdPackTask task;
    task.f = f;
    task.raw = (const uint8_t *)raw->host_ptr;
    task.n = n;
    task.nb = nb;
    task.heads = heads;
    task.np = np;
    rt_wp_hugepage_hint(st->slots[slot].host_ptr, (size_t)out_n * (weights ? 1u : 2u));
    task.w = weights ? (uint8_t *)st->slots[slot].host_ptr : NULL;
    task.s = weights ? NULL : (uint16_t *)st->slots[slot].host_ptr;
    task.use_sigbus = false;
    atomic_init(&task.bad, false);
    atomic_init(&task.sigbus, false);
    int nt = nbp >= 256 ? (np < RT_POOL_MAX_THREADS ? (int)np : RT_POOL_MAX_THREADS) : 1;
    rt_pool_run(&st->pool, nt, rt_qd_pack_worker, &task);
    if (atomic_load_explicit(&task.bad, memory_order_relaxed)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "Inf or NaN fp16 scale in QD_PACK source");
    }
    return true;
}

/* Packs an already-mapped file region and verifies post-read fstat so same-page truncation cannot zero-fill. */
static bool rt_qd_pack_mapped_fd(RtState *st, int fd, void *mm, size_t map_len, uint64_t delta,
                                 RtQdFmt f, int64_t offset, int64_t raw_n, int64_t n, int64_t nb,
                                 int64_t heads, int64_t np, int64_t nbp, int64_t w_n, int64_t sc_n,
                                 RtSlot *sc_slot, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    size_t sc_bytes = (size_t)sc_n * sizeof(uint16_t);
    uint16_t *sc_tmp = (uint16_t *)malloc(sc_bytes);
    if (!sc_tmp) {
        munmap(mm, map_len);
        close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "OOM", "CPU_QD_PACK_FILE scale staging buffer");
    }
    int slot = rt_alloc_slot_ex(st, DT_U8, w_n, false, out_h, errbuf, errsz);
    if (slot < 0) {
        free(sc_tmp);
        munmap(mm, map_len);
        close(fd);
        return rt_qd_err(errcode, NULL, 0, "OOM", "");
    }
    rt_wp_hugepage_hint(st->slots[slot].host_ptr, (size_t)w_n);
    rt_wp_hugepage_hint(sc_slot->host_ptr, sc_bytes);
    if (!rt_sigbus_init()) {
        free(sc_tmp);
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        munmap(mm, map_len);
        close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "SIGBUS guard install failed");
    }
    RtQdPackTask task;
    task.f = f;
    task.raw = (const uint8_t *)mm + delta;
    task.n = n;
    task.nb = nb;
    task.heads = heads;
    task.np = np;
    task.w = (uint8_t *)st->slots[slot].host_ptr;
    task.s = sc_tmp;
    task.use_sigbus = true;
    atomic_init(&task.bad, false);
    atomic_init(&task.sigbus, false);
    int nt = nbp >= 256 ? (np < RT_POOL_MAX_THREADS ? (int)np : RT_POOL_MAX_THREADS) : 1;
    rt_pool_run(&st->pool, nt, rt_qd_pack_worker, &task);
    munmap(mm, map_len);
    /* Re-verify file size after reading so same-page ftruncate cannot silently zero-fill packed data. */
    struct stat sb_after;
    bool trunc_after = (fstat(fd, &sb_after) != 0 || !S_ISREG(sb_after.st_mode) || sb_after.st_size < 0 ||
                        (uint64_t)offset > (uint64_t)sb_after.st_size ||
                        (uint64_t)raw_n > (uint64_t)sb_after.st_size - (uint64_t)offset);
    close(fd);
    if (atomic_load_explicit(&task.sigbus, memory_order_relaxed) || trunc_after) {
        free(sc_tmp);
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "CPU_QD_PACK_FILE source truncated during read");
    }
    if (atomic_load_explicit(&task.bad, memory_order_relaxed)) {
        free(sc_tmp);
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "Inf or NaN fp16 scale in CPU_QD_PACK_FILE source");
    }
    memcpy(sc_slot->host_ptr, sc_tmp, sc_bytes);
    free(sc_tmp);
    return true;
}

/* Single-pass mmap-backed GGUF tensor pack: reads raw blocks directly from a path-guarded regular file
 * via read-only mmap (zero FILE_READ heap copy) and writes both packed u8 weights (returned handle) and
 * fp16 scales (caller-allocated sc_slot) in one parallel pass across st->pool. */
static bool rt_qd_op_pack_file(RtState *st, const char *fmt_s, const char *path, int64_t offset,
                               int64_t n, int64_t k, int64_t heads, RtSlot *sc_slot,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (sc_slot && sc_slot->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "CPU_QD_PACK_FILE is CPU-only");
    if (f == RT_QD_NONE)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_QD_PACK_FILE format must be ggml_q8_0 or ggml_q4_0");
    if (!path || path[0] == '\0' || offset < 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_QD_PACK_FILE needs path and offset >= 0");
    for (const unsigned char *c = (const unsigned char *)path; *c; ++c)
        if (*c < 0x20 || *c == 0x7f)
            return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_QD_PACK_FILE path contains a control byte");
    if (n < 1 || k < RT_QD_QK || k % RT_QD_QK != 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_QD_PACK_FILE needs n >= 1 and k a multiple of 32");
    if (heads < 0 || (heads > 0 && (n % heads != 0 || (n / heads) % 2 != 0)))
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_QD_PACK_FILE heads must split n into even head rows");
    if (!sc_slot || sc_slot->dtype != DT_F16 || sc_slot->is_mmap || rt_slot_is_readonly(sc_slot) ||
        sc_slot->is_kv_pool || !sc_slot->host_ptr)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "CPU_QD_PACK_FILE scale slot must be writable f16");
    int64_t nb = k / RT_QD_QK, np = rt_qd_alloc_panels(n), raw_n = 0, nbp = 0, w_n = 0, sc_n = 0;
    if (__builtin_mul_overflow(n, nb, &raw_n) || __builtin_mul_overflow(raw_n, rt_qd_raw_block_bytes(f), &raw_n) ||
        __builtin_mul_overflow(np, nb, &nbp) || __builtin_mul_overflow(nbp, rt_qd_panel_block_bytes(f), &w_n) ||
        __builtin_mul_overflow(nbp, (int64_t)RT_QD_NR, &sc_n) ||
        (size_t)raw_n > RT_MAX_SLOT_BYTES || (size_t)w_n > RT_MAX_SLOT_BYTES)
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "CPU_QD_PACK_FILE size overflow");
    if (sc_slot->numel != sc_n)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_QD_PACK_FILE scale slot numel mismatch");
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        const char *code = (pcode && strcmp(pcode, "ERR_IO") == 0) ? "IO_ERROR" : "BAD_ARGS";
        return rt_qd_err(errcode, errbuf, errsz, code, pmsg ? pmsg : "CPU_QD_PACK_FILE path rejected");
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 0 ||
        (uint64_t)offset > (uint64_t)sb.st_size || (uint64_t)raw_n > (uint64_t)sb.st_size - (uint64_t)offset) {
        close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_QD_PACK_FILE range is not inside a regular file");
    }
    long pg_l = sysconf(_SC_PAGESIZE);
    uint64_t pg = pg_l > 0 ? (uint64_t)pg_l : 4096u;
    uint64_t map_off = ((uint64_t)offset / pg) * pg;
    uint64_t delta = (uint64_t)offset - map_off;
    size_t map_len = (size_t)(delta + (uint64_t)raw_n);
    void *mm = mmap(NULL, map_len, PROT_READ, MAP_PRIVATE, fd, (off_t)map_off);
    if (mm == MAP_FAILED) {
        close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "CPU_QD_PACK_FILE mmap failed");
    }
    return rt_qd_pack_mapped_fd(st, fd, mm, map_len, delta, f, offset, raw_n, n, nb, heads, np, nbp,
                                w_n, sc_n, sc_slot, out_h, errcode, errbuf, errsz);
}

/* Shared state of a parallel reference quantization. */
typedef struct {
    RtQdFmt f;
    const float *src;
    uint8_t *raw;
    int64_t n, nb;
    _Atomic bool bad;
} RtQdQuantizeTask;

/* Pool entry: quantizes an even split of the rows. */
static void rt_qd_quantize_worker(void *arg, int tid, int nt) {
    RtQdQuantizeTask *t = (RtQdQuantizeTask *)arg;
    const int64_t row_bytes = t->nb * rt_qd_raw_block_bytes(t->f);
    for (int64_t r = t->n * tid / nt; r < t->n * (tid + 1) / nt; ++r)
        if (!rt_qd_quantize_row_ref(t->f, t->src + r * t->nb * RT_QD_QK, t->nb, t->raw + r * row_bytes))
            atomic_store_explicit(&t->bad, true, memory_order_relaxed);
}

/* QD_QUANTIZE <fmt> <src f32 [n,k]> <n> <k>: u8 GGUF blocks of the rows (the QD_PACK_W/S source). */
static bool rt_qd_op_quantize(RtState *st, const char *fmt_s, const RtSlot *src, int64_t n, int64_t k,
                              uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(fmt_s);
    if (st->is_cuda || (src && src->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QD_QUANTIZE is CPU-only");
    if (!src) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QD_QUANTIZE source handle");
    if (f == RT_QD_NONE) return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "QD_QUANTIZE format must be ggml_q8_0 or ggml_q4_0");
    if (src->dtype != DT_F32) return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QD_QUANTIZE source must be f32");
    if (n < 1 || k < RT_QD_QK || k % RT_QD_QK != 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QD_QUANTIZE needs n >= 1 and k a multiple of 32");
    int64_t nk = 0, nblk = 0, out_n = 0;
    if (__builtin_mul_overflow(n, k, &nk) || __builtin_mul_overflow(n, k / RT_QD_QK, &nblk) ||
        __builtin_mul_overflow(nblk, rt_qd_raw_block_bytes(f), &out_n))
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "QD_QUANTIZE size overflow");
    if (src->numel != nk) return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QD_QUANTIZE source numel != n*k");
    int slot = rt_alloc_slot_ex(st, DT_U8, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    RtQdQuantizeTask t;
    t.f = f;
    t.src = (const float *)src->host_ptr;
    t.raw = (uint8_t *)st->slots[slot].host_ptr;
    t.n = n;
    t.nb = k / RT_QD_QK;
    atomic_init(&t.bad, false);
    rt_pool_run(&st->pool, nk >= 65536 ? (int)(n < RT_POOL_MAX_THREADS ? n : RT_POOL_MAX_THREADS) : 1,
                rt_qd_quantize_worker, &t);
    if (atomic_load_explicit(&t.bad, memory_order_relaxed)) {
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "NaN or Inf in QD_QUANTIZE source");
    }
    return true;
}

/* FILE_READ <path> <offset> <dtype> <numel>: a new slot holding numel elements read from byte offset of a
 * regular file, so model weights (GGUF / safetensors tensor data) reach the daemon without a client copy.
 * The read must lie inside the file; a short read or any I/O error fails without publishing a slot. */
static bool rt_qd_op_file_read(RtState *st, const char *path, int64_t offset, const char *dtype_s, int64_t numel,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtDtype dt;
    size_t nbytes = 0;
    if (st->is_cuda) return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "FILE_READ is CPU-only");
    if (!path || path[0] == '\0' || !dtype_s || !rt_parse_dtype(dtype_s, &dt) || numel < 1 || offset < 0)
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "FILE_READ needs a path, offset >= 0, dtype and numel >= 1");
    for (const unsigned char *c = (const unsigned char *)path; *c; ++c)
        if (*c < 0x20 || *c == 0x7f) return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "FILE_READ path contains a control byte");
    if (__builtin_mul_overflow((size_t)numel, rt_dtype_size(dt), &nbytes) || nbytes == 0 || nbytes > RT_MAX_SLOT_BYTES)
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "FILE_READ size overflow or exceeds the slot limit");
    RtPathRef ref;
    const char *pcode = NULL, *pmsg = NULL;
    if (!rt_pg_resolve(st, path, false, &ref, &pcode, &pmsg)) {
        const char *code = (pcode && strcmp(pcode, "ERR_IO") == 0) ? "IO_ERROR" : "BAD_ARGS";
        return rt_qd_err(errcode, errbuf, errsz, code, pmsg ? pmsg : "FILE_READ path rejected");
    }
    int fd = rt_pg_open_read(&ref);
    rt_pg_release(&ref);
    if (fd < 0) return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", RT_PG_MSG_OPEN);
    struct stat sb;
    if (fstat(fd, &sb) != 0 || !S_ISREG(sb.st_mode) || sb.st_size < 0 ||
        (uint64_t)offset > (uint64_t)sb.st_size || nbytes > (uint64_t)sb.st_size - (uint64_t)offset) {
        close(fd);
        return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "FILE_READ range is not inside a regular file");
    }
    int slot = rt_alloc_slot_ex(st, dt, numel, false, out_h, errbuf, errsz);
    if (slot < 0) {
        close(fd);
        return rt_qd_err(errcode, NULL, 0, "OOM", "");
    }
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
        rt_free_slot_idx(st, slot);
        *out_h = 0;
        return rt_qd_err(errcode, errbuf, errsz, "IO_ERROR", "FILE_READ short read");
    }
    return true;
}

/* QGEMM ggml_q8_0 / ggml_q4_0 <a f32 [m,k]> <qw> <sc> m n k: y = x W^T with x quantized to Q8_0 blocks. */
static bool rt_qd_qgemm(RtState *st, const char *mode_str, const RtSlot *a, const RtSlot *qw, const RtSlot *sc,
                        int64_t m, int64_t n, int64_t k, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtQdFmt f = rt_qd_parse_fmt(mode_str);
    if (st->is_cuda || (a && a->is_cuda) || (qw && qw->is_cuda) || (sc && sc->is_cuda))
        return rt_qd_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "QGEMM is CPU-only");
    if (!a) return rt_qd_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid QGEMM input handle");
    if (a->dtype != DT_F32) return rt_qd_err(errcode, errbuf, errsz, "BAD_DTYPE", "QGEMM expects f32 activations");
    if (m < 1) return rt_qd_err(errcode, errbuf, errsz, "BAD_ARGS", "QGEMM m must be >= 1");
    int64_t nb = rt_qd_check_packed(f, qw, sc, n, k, errcode, errbuf, errsz);
    if (nb < 0) return false;
    int64_t mk = 0, mn = 0, mnb = 0;
    if (__builtin_mul_overflow(m, k, &mk) || __builtin_mul_overflow(m, n, &mn) || __builtin_mul_overflow(m, nb, &mnb))
        return rt_qd_err(errcode, errbuf, errsz, "OVERFLOW", "QGEMM dimension overflow");
    if (a->numel != mk) return rt_qd_err(errcode, errbuf, errsz, "BAD_SHAPE", "QGEMM a numel != m*k");
    size_t qa_bytes = ((size_t)mk + 63u) & ~(size_t)63u, nb_bytes = ((size_t)mnb * 4u + 63u) & ~(size_t)63u;
    uint8_t *scr = (uint8_t *)rt_qd_scratch(st, qa_bytes + 2u * nb_bytes);
    if (!scr) return rt_qd_err(errcode, errbuf, errsz, "OOM", "QGEMM activation scratch");
    RtQdTier tier = rt_qd_tier();
    RtQdQuantTask qt;
    qt.x = (const float *)a->host_ptr;
    qt.m = m;
    qt.k = k;
    qt.nb = nb;
    qt.bias = rt_qd_weight_bias(f);
    qt.tier = tier;
    qt.qa = (int8_t *)scr;
    qt.da = (float *)(void *)(scr + qa_bytes);
    qt.corr = (int32_t *)(void *)(scr + qa_bytes + nb_bytes);
    atomic_init(&qt.bad, false);
    rt_pool_run(&st->pool, m >= 8 && mk >= 65536 ? (int)(m < RT_POOL_MAX_THREADS ? m : RT_POOL_MAX_THREADS) : 1,
                rt_qd_quant_worker, &qt);
    if (atomic_load_explicit(&qt.bad, memory_order_relaxed))
        return rt_qd_err(errcode, errbuf, errsz, "NON_FINITE", "NaN, Inf or fp16-overflowing block in QGEMM activation");
    int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    RtQdGemmTask t;
    t.f = f;
    t.tier = tier;
    t.qa = qt.qa;
    t.da = qt.da;
    t.corr = qt.corr;
    t.qw = (const uint8_t *)qw->host_ptr;
    t.sc = (const uint16_t *)sc->host_ptr;
    t.out = (float *)st->slots[slot].host_ptr;
    t.m = m;
    t.n = n;
    t.k = k;
    t.nb = nb;
    t.pairs = rt_qd_alloc_panels(n) / 2;
    t.rtiles = (m + RT_QD_ROWS_PER_UNIT - 1) / RT_QD_ROWS_PER_UNIT;
    int64_t units = t.pairs * t.rtiles;
    double work = (double)m * (double)n * (double)k;
    rt_pool_init(&st->pool); /* chunk sizes follow the pool's real thread count (ALIEN_ML_THREADS) */
    int64_t pool_nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    int nt = work < 1048576.0 ? 1 : (int)(units < pool_nt ? units : pool_nt);
    t.chunk = units / ((int64_t)nt * 4);
    if (t.chunk < 1) t.chunk = 1;
    atomic_init(&t.next, 0);
    rt_pool_run(&st->pool, nt, rt_qd_gemm_worker, &t);
    return true;
}

/* QGATHER <fmt> <qw> <sc> <ids> <rows> <cols>: f32 [len(ids), cols] dequantized rows of a packed table. */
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
    for (int64_t i = 0; i < idx->numel; ++i) {
        int64_t r = idx->dtype == DT_I32 ? (int64_t)((const int32_t *)idx->host_ptr)[i] : ((const int64_t *)idx->host_ptr)[i];
        if (r < 0 || r >= rows) return rt_qd_err(errcode, errbuf, errsz, "OOB", "QGATHER index out of bounds");
    }
    int slot = rt_alloc_slot_ex(st, DT_F32, out_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_qd_err(errcode, NULL, 0, "OOM", "");
    float *o = (float *)st->slots[slot].host_ptr;
    for (int64_t i = 0; i < idx->numel; ++i) {
        int64_t r = idx->dtype == DT_I32 ? (int64_t)((const int32_t *)idx->host_ptr)[i] : ((const int64_t *)idx->host_ptr)[i];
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
