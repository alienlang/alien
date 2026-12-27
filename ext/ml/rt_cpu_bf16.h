#ifndef ALIEN_ML_RT_CPU_BF16_H
#define ALIEN_ML_RT_CPU_BF16_H

/* -------------------------------------------------------------------------
 * Native AVX-512_BF16 (vdpbf16ps) CPU GEMM, GEMV, BMM, and Flash-HSTU tiles
 *
 * Semantics & determinism:
 *   - Uses hardware AVX-512_BF16 vdpbf16ps (_mm512_dpbf16_ps) when compiled
 *     with __AVX512BF16__ && __AVX512F__.
 *   - Hardware vdpbf16ps flushes bf16 inputs and FP32 results that are
 *     subnormal to zero and uses round-to-nearest-even (RNE). The final BF16
 *     conversion matches rt_f32_to_bf16 (including quieting NaNs). Hardware
 *     can avoid intermediate product overflow that separate FP32 multiply
 *     and add would incur, changing finite/Inf/NaN results at extreme scales.
 *   - Each output accumulates over the full K dimension on one worker, with
 *     no intermediate BF16 rounding. K-pair order is fixed; transposed GEMV
 *     (M == 1) reduces 16 lanes in a fixed tree. Results are independent of
 *     scheduling and thread count, but need not match the scalar path or,
 *     for transposed GEMV, the same row computed in an M > 1 GEMM.
 *     On the m11 fixtures: exact on small integer inputs with exact FP32
 *     sums; at most 2^-7 relative error for |reference| >= 1e-2 and at most
 *     1e-4 absolute error on smaller typical outputs.
 *     This is not a bound for arbitrary ill-conditioned dot products.
 *   - When __AVX512BF16__ is absent, all callers cleanly fall back to the
 *     portable FP32-widened path in rt_ops.h / Typed Alien-S HSTU leaves.
 * ------------------------------------------------------------------------- */

#if !defined(__x86_64__) && !defined(__SSE__)
#include <fenv.h>
#endif
#include <float.h>

#ifndef ALIEN_ML_HAVE_CPU_BF16_FFI_LEAVES
#error "ext/ml/rt_cpu_bf16.h requires -DALIEN_ML_HAVE_CPU_BF16_FFI_LEAVES + rt_cpu_bf16_ffi_leaves.o + rt_cpu_bf16_leaves.o"
#endif

typedef struct { int64_t r0, r1; } RtBf16Range;
typedef struct { int64_t m0, m1, n0, n1; } RtBf16Shard;
typedef struct {
    int64_t mode, kc, kcp, npcb, npan, ngrp, a_bytes, b_bytes, acc_bytes, total_bytes, nt;
} RtBf16PpSetup;
typedef struct {
    int64_t tc, tr, m0, m1, p0, p1, pack_p0, pack_p1, need_barrier, np_blk, live;
} RtBf16DirectaPlan;
/* Packed-weight GEMM schedule, filled by bf16ffi_as_wpb_gemm_plan or gemm_as_wp_plan. */
typedef struct {
    int64_t kp, abytes, kc, np, gt, chunk, fuse_cvt, strips64, strips32;
} RtWpPlan;

#define BF16_F(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtBf16Range) == 16 && BF16_F(RtBf16Range, r0, 0) && BF16_F(RtBf16Range, r1, 8), "Bf16Range ABI");
_Static_assert(sizeof(RtBf16Shard) == 32 && BF16_F(RtBf16Shard, m0, 0) && BF16_F(RtBf16Shard, m1, 8) &&
                   BF16_F(RtBf16Shard, n0, 16) && BF16_F(RtBf16Shard, n1, 24), "Bf16Shard ABI");
_Static_assert(sizeof(RtBf16PpSetup) == 88 && BF16_F(RtBf16PpSetup, mode, 0) && BF16_F(RtBf16PpSetup, kc, 8) &&
                   BF16_F(RtBf16PpSetup, kcp, 16) && BF16_F(RtBf16PpSetup, npcb, 24) &&
                   BF16_F(RtBf16PpSetup, npan, 32) && BF16_F(RtBf16PpSetup, ngrp, 40) &&
                   BF16_F(RtBf16PpSetup, a_bytes, 48) && BF16_F(RtBf16PpSetup, b_bytes, 56) &&
                   BF16_F(RtBf16PpSetup, acc_bytes, 64) && BF16_F(RtBf16PpSetup, total_bytes, 72) &&
                   BF16_F(RtBf16PpSetup, nt, 80), "Bf16PpSetup ABI");
_Static_assert(sizeof(RtBf16DirectaPlan) == 88 && BF16_F(RtBf16DirectaPlan, tc, 0) &&
                   BF16_F(RtBf16DirectaPlan, tr, 8) && BF16_F(RtBf16DirectaPlan, m0, 16) &&
                   BF16_F(RtBf16DirectaPlan, m1, 24) && BF16_F(RtBf16DirectaPlan, p0, 32) &&
                   BF16_F(RtBf16DirectaPlan, p1, 40) && BF16_F(RtBf16DirectaPlan, pack_p0, 48) &&
                   BF16_F(RtBf16DirectaPlan, pack_p1, 56) && BF16_F(RtBf16DirectaPlan, need_barrier, 64) &&
                   BF16_F(RtBf16DirectaPlan, np_blk, 72) && BF16_F(RtBf16DirectaPlan, live, 80), "Bf16DirectaPlan ABI");
_Static_assert(sizeof(RtWpPlan) == 72 && BF16_F(RtWpPlan, kp, 0) && BF16_F(RtWpPlan, abytes, 8) &&
                   BF16_F(RtWpPlan, kc, 16) && BF16_F(RtWpPlan, np, 24) && BF16_F(RtWpPlan, gt, 32) &&
                   BF16_F(RtWpPlan, chunk, 40) && BF16_F(RtWpPlan, fuse_cvt, 48) &&
                   BF16_F(RtWpPlan, strips64, 56) && BF16_F(RtWpPlan, strips32, 64), "WpPlan ABI");
#undef BF16_F

extern int64_t bf16ffi_as_ws_round_page(int64_t);
extern int64_t bf16ffi_as_scratch_grow_cap(int64_t);
extern int64_t bf16ffi_as_hugepage_span(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t bf16ffi_as_wpack_bf16_bytes(int64_t, int64_t, uint8_t *, int64_t);
/* Dimensions and strides count elements. Slice lengths count bytes. */
extern int64_t bf16ffi_as_span(int64_t, int64_t, int64_t);
extern int64_t bf16ffi_as_convert(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t bf16ffi_as_pack(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t bf16ffi_as_transpose(const uint16_t *, uint16_t *, int64_t, int64_t);
extern int64_t bf16ffi_as_qk(const uint16_t *, const uint16_t *, float *, int64_t, int64_t, int64_t, int64_t, int64_t,
                              uint8_t *, int64_t);
extern int64_t bf16ffi_as_wv(const uint16_t *, const uint16_t *, float *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                              float *, int64_t);
extern int64_t bf16ffi_as_work_range(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t bf16ffi_as_hstu_rhs_nonfinite(const uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t bf16ffi_as_pool_workers(int64_t, int64_t, int64_t);
extern int64_t bf16ffi_as_pp_setup(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t bf16ffi_as_pp_shard(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t bf16ffi_as_pp_directa_plan(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                          uint8_t *, int64_t);
extern int64_t bf16ffi_as_gemv_slice(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t bf16ffi_as_gemv_dispatch_cap(int64_t, int64_t, int64_t);
extern int64_t bf16ffi_as_wpb_gemm_plan(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t bf16ffi_as_wpb_worker_range(int64_t, int64_t, int64_t, uint8_t *, int64_t);

#if defined(__AVX512F__) || defined(__AVX2__) || defined(__SSE2__)
#include <immintrin.h>
#endif

#if defined(__AVX512BF16__) && defined(__AVX512F__)
#define RT_CPU_HAS_AVX512_BF16 1
#else
#define RT_CPU_HAS_AVX512_BF16 0
#endif

typedef union RtBf16GemmScratch RtBf16GemmScratch;

#ifdef ALIEN_ML_RT_FFI_SELFTEST
/* Selftest-only OOM injection: when nonzero, rt_bf16_ws_acquire fails any request above this size. */
static _Atomic size_t g_rt_bf16_ws_fail_above = 0;
#endif

/* Session BF16 GEMM workspace: grow-only and reused across calls, so steady-state GEMMs pay no
 * aligned_alloc/free and no first-touch page faults. One caller at a time owns it; a nested or
 * concurrent caller gets a private allocation instead (owned = true). Returns NULL on OOM and for
 * an empty request (which never takes the busy flag, so a NULL result needs no release). */
RT_MAYBE_UNUSED static void *rt_bf16_ws_acquire(RtState *st, size_t bytes, bool *owned) {
    *owned = false;
    if (bytes == 0) return NULL;
#ifdef ALIEN_ML_RT_FFI_SELFTEST
    {
        const size_t fail_above = atomic_load_explicit(&g_rt_bf16_ws_fail_above, memory_order_relaxed);
        if (fail_above != 0 && bytes > fail_above) return NULL;
    }
#endif
    size_t c = (size_t)bf16ffi_as_ws_round_page((int64_t)bytes);
    if (c == 0) return NULL;
    if (st && atomic_exchange_explicit(&st->bf16_ws_busy, 1, memory_order_acquire) == 0) {
        if (c <= st->bf16_ws_cap) return st->bf16_ws;
        void *p = aligned_alloc(64, c);
        if (p) {
            free(st->bf16_ws);
            st->bf16_ws = p;
            st->bf16_ws_cap = c;
            return p;
        }
        atomic_store_explicit(&st->bf16_ws_busy, 0, memory_order_release);
        return NULL;
    }
    *owned = true;
    return aligned_alloc(64, c);
}

/* Returns a workspace from rt_bf16_ws_acquire. */
RT_MAYBE_UNUSED static void rt_bf16_ws_release(RtState *st, void *p, bool owned) {
    if (owned) {
        free(p);
    } else if (p) {
        atomic_store_explicit(&st->bf16_ws_busy, 0, memory_order_release);
    }
}

/* Frees the session workspace (rt_cleanup_all and the forked-child teardown). */
static void rt_bf16_ws_free(RtState *st) {
    if (!st) return;
    free(st->bf16_ws);
    st->bf16_ws = NULL;
    st->bf16_ws_cap = 0;
}

#if RT_CPU_HAS_AVX512_BF16

#if defined(__GNUC__) || defined(__clang__)
#define RT_BF16_NOINLINE __attribute__((noinline))
#else
#define RT_BF16_NOINLINE
#endif

/* Exact IEEE-754 RNE f32 -> bf16 conversion for 16 lanes, bit-identical to rt_f32_to_bf16
 * (including subnormal preservation and NaN quieting; hardware vcvtneps2bf16 flushes subnormals). */
static inline __m256i rt_bf16_cvt16_rne(__m512 v) {
    const __m512i ones     = _mm512_set1_epi32(1);
    const __m512i bias     = _mm512_set1_epi32(0x7fff);
    const __m512i abs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i inf      = _mm512_set1_epi32(0x7f800000);
    const __m512i quiet    = _mm512_set1_epi32(0x0040);
    __m512i bits    = _mm512_castps_si512(v);
    __m512i top     = _mm512_srli_epi32(bits, 16);
    __m512i lsb     = _mm512_and_si512(top, ones);
    __m512i rounded = _mm512_srli_epi32(_mm512_add_epi32(bits, _mm512_add_epi32(bias, lsb)), 16);
    __mmask16 nan_m = _mm512_cmpgt_epi32_mask(_mm512_and_si512(bits, abs_mask), inf);
    __m512i half    = _mm512_mask_mov_epi32(rounded, nan_m, _mm512_or_si512(top, quiet));
    return _mm512_cvtepi32_epi16(half);
}

static inline void rt_bf16_store_partial16_ftz(uint16_t *dst, __m512 v, int rem) {
    if (rem <= 0) return;
    /* Hardware vdpbf16ps flushes FP32 subnormals to zero; on all non-subnormal FP32 values
     * (including +-0, +-Inf, qNaN/sNaN payloads, RNE ties), vcvtneps2bf16 matches rt_f32_to_bf16
     * bit for bit. */
    __m256i h = (__m256i)_mm512_cvtneps_pbh(v);
    if (rem >= 16) {
        _mm256_storeu_si256((__m256i *)(void *)dst, h);
    } else {
#if defined(__AVX512BW__) && defined(__AVX512VL__)
        __mmask16 m = (__mmask16)((1u << (unsigned)rem) - 1u);
        _mm256_mask_storeu_epi16(dst, m, h);
#else
        _Alignas(32) uint16_t tmp[16];
        _mm256_store_si256((__m256i *)(void *)tmp, h);
        memcpy(dst, tmp, (size_t)rem * sizeof(uint16_t));
#endif
    }
}

static inline void rt_bf16_store_row32(uint16_t *dst, __m512 v0, __m512 v1, int nc_valid) {
    if (nc_valid >= 32) {
        _mm512_storeu_si512((void *)dst, (__m512i)_mm512_cvtne2ps_pbh(v1, v0));
    } else {
        rt_bf16_store_partial16_ftz(dst, v0, nc_valid);
        if (nc_valid > 16) {
            rt_bf16_store_partial16_ftz(dst + 16, v1, nc_valid - 16);
        }
    }
}

#if defined(__AVX512BW__)
static const uint16_t RT_BF16_PERM_LO[32] = {
     0, 32,  1, 33,  2, 34,  3, 35,  4, 36,  5, 37,  6, 38,  7, 39,
     8, 40,  9, 41, 10, 42, 11, 43, 12, 44, 13, 45, 14, 46, 15, 47};
static const uint16_t RT_BF16_PERM_HI[32] = {
    16, 48, 17, 49, 18, 50, 19, 51, 20, 52, 21, 53, 22, 54, 23, 55,
    24, 56, 25, 57, 26, 58, 27, 59, 28, 60, 29, 61, 30, 62, 31, 63};
#endif

static inline int64_t rt_bf16_pp_mr(int64_t rem) {
    return (rem >= 12) ? 12 : (rem >= 8) ? 8 : (rem >= 4) ? 4 : rem;
}

/* 8x8 u32 (bf16-pair) AVX2 transpose from row-major B_src[8][ldb] into dst[8][dst_stride]. */
static inline void rt_bf16_transpose8x8_u32(const uint16_t * __restrict__ src, int64_t ldb,
                                            uint32_t * __restrict__ dst, int64_t dst_stride) {
#define RT_BT_ROW(i) _mm256_loadu_si256((const __m256i *)(const void *)(src + (i) * ldb))
    __m256i r0 = RT_BT_ROW(0), r1 = RT_BT_ROW(1), r2 = RT_BT_ROW(2), r3 = RT_BT_ROW(3);
    __m256i r4 = RT_BT_ROW(4), r5 = RT_BT_ROW(5), r6 = RT_BT_ROW(6), r7 = RT_BT_ROW(7);
#undef RT_BT_ROW
    __m256i t0 = _mm256_unpacklo_epi32(r0, r1), t1 = _mm256_unpackhi_epi32(r0, r1);
    __m256i t2 = _mm256_unpacklo_epi32(r2, r3), t3 = _mm256_unpackhi_epi32(r2, r3);
    __m256i t4 = _mm256_unpacklo_epi32(r4, r5), t5 = _mm256_unpackhi_epi32(r4, r5);
    __m256i t6 = _mm256_unpacklo_epi32(r6, r7), t7 = _mm256_unpackhi_epi32(r6, r7);
    __m256i u0 = _mm256_unpacklo_epi64(t0, t2), u1 = _mm256_unpackhi_epi64(t0, t2);
    __m256i u2 = _mm256_unpacklo_epi64(t1, t3), u3 = _mm256_unpackhi_epi64(t1, t3);
    __m256i u4 = _mm256_unpacklo_epi64(t4, t6), u5 = _mm256_unpackhi_epi64(t4, t6);
    __m256i u6 = _mm256_unpacklo_epi64(t5, t7), u7 = _mm256_unpackhi_epi64(t5, t7);
#define RT_BT_STORE(i, x, y) \
    _mm256_storeu_si256((__m256i *)(dst + (i) * dst_stride), _mm256_permute2x128_si256(x, y, 0x20)); \
    _mm256_storeu_si256((__m256i *)(dst + ((i) + 4) * dst_stride), _mm256_permute2x128_si256(x, y, 0x31))
    RT_BT_STORE(0, u0, u4); RT_BT_STORE(1, u1, u5); RT_BT_STORE(2, u2, u6); RT_BT_STORE(3, u3, u7);
#undef RT_BT_STORE
}

static inline uint32_t rt_bf16_load_pair_u32(const uint16_t *p) {
    uint32_t v;
    memcpy(&v, p, sizeof(v));
    return v;
}

/* Both register blocks transpose contiguous K-pairs; only NR=32 admits odd K. */
static inline void rt_bf16_pack_bt(const uint16_t *restrict src, int64_t ld, uint32_t *restrict dst,
                                   int64_t k, int64_t n, int64_t nr) {
    const int64_t pairs = k / 2;
    int64_t j = 0;
    for (; j + 8 <= n; j += 8) {
        int64_t p = 0;
        for (; p + 8 <= pairs; p += 8)
            rt_bf16_transpose8x8_u32(src + j * ld + 2 * p, ld, dst + p * nr + j, nr);
        for (; p < pairs; ++p)
            for (int r = 0; r < 8; ++r)
                dst[p * nr + j + r] = rt_bf16_load_pair_u32(src + (j + r) * ld + 2 * p);
        if (k & 1)
            for (int r = 0; r < 8; ++r) dst[pairs * nr + j + r] = src[(j + r) * ld + 2 * pairs];
    }
    for (; j < n; ++j) {
        for (int64_t p = 0; p < pairs; ++p) dst[p * nr + j] = rt_bf16_load_pair_u32(src + j * ld + 2 * p);
        if (k & 1) dst[pairs * nr + j] = src[j * ld + 2 * pairs];
    }
    if (n < nr)
        for (int64_t p = 0; p < (k + 1) / 2; ++p)
            memset(dst + p * nr + n, 0, (size_t)(nr - n) * sizeof(*dst));
}

/* Interleave two B rows into aligned K-pairs. NR is constant at both call sites. */
static inline __attribute__((always_inline)) void rt_bf16_pack_b(const uint16_t *restrict b, int64_t ld,
        uint32_t *restrict dst, int64_t k, int64_t n, bool trans, int nr) {
    if (trans) { rt_bf16_pack_bt(b, ld, dst, k, n, nr); return; }
    int64_t p = 0;
#if defined(__AVX512BW__)
    const __m512i lo = _mm512_loadu_si512(RT_BF16_PERM_LO), hi = _mm512_loadu_si512(RT_BF16_PERM_HI);
    if (n == nr) {
        for (; p < k / 2; ++p) {
            for (int j = 0; j < nr; j += 32) {
                const uint16_t *row = b + 2 * p * ld + j;
                __m512i a = _mm512_loadu_si512(row), c = _mm512_loadu_si512(row + ld);
                _mm512_store_si512(dst + p * nr + j, _mm512_permutex2var_epi16(a, lo, c));
                _mm512_store_si512(dst + p * nr + j + 16, _mm512_permutex2var_epi16(a, hi, c));
            }
        }
    } else if (nr == 32) {
        const __mmask32 mask = (1u << n) - 1u;
        for (; p < k / 2; ++p) {
            const uint16_t *row = b + 2 * p * ld;
            __m512i a = _mm512_maskz_loadu_epi16(mask, row), c = _mm512_maskz_loadu_epi16(mask, row + ld);
            _mm512_store_si512(dst + p * 32, _mm512_permutex2var_epi16(a, lo, c));
            _mm512_store_si512(dst + p * 32 + 16, _mm512_permutex2var_epi16(a, hi, c));
        }
    }
#endif
    for (; p < k / 2; ++p) {
        const uint16_t *row = b + 2 * p * ld;
        uint32_t *d = dst + p * nr;
        int j = 0;
        for (; j + 16 <= n; j += 16) {
            __m256i x = _mm256_loadu_si256((const __m256i *)(row + j));
            __m256i y = _mm256_loadu_si256((const __m256i *)(row + ld + j));
            _mm512_store_si512(d + j, _mm512_or_si512(_mm512_cvtepu16_epi32(x),
                                                      _mm512_slli_epi32(_mm512_cvtepu16_epi32(y), 16)));
        }
        for (; j < n; ++j) d[j] = row[j] | ((uint32_t)row[ld + j] << 16);
        for (; j < nr; ++j) d[j] = 0;
    }
    if (k & 1) {
        const uint16_t *row = b + 2 * p * ld;
        int j = 0;
        for (; j + 16 <= n; j += 16)
            _mm512_store_si512(dst + p * nr + j, _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)(row + j))));
        for (; j < nr; ++j) dst[p * nr + j] = j < n ? row[j] : 0;
    }
}

static void rt_bf16_pack_b_nr32(const uint16_t *b, int64_t ld, uint32_t *dst, int64_t k, int64_t n, bool trans) {
    rt_bf16_pack_b(b, ld, dst, k, n, trans, 32);
}

/* Pack A micro-panel [0..mr) x [0..kc) into [kc_pairs][mr] of uint32_t (K-pairs contiguous per row). */
static void rt_bf16_pack_a_strip(const uint16_t * __restrict__ A_src, int64_t lda,
                                 uint32_t * __restrict__ dst,
                                 int64_t mr, int64_t kc, bool trans_a) {
    const int64_t full_pairs = kc / 2;
    if (!trans_a) {
        if (mr == 12 || mr == 8 || mr == 4) {
            int64_t kp = 0;
            for (; kp + 4 <= full_pairs; kp += 4) {
                for (int64_t b = 0; b < mr; b += 4) {
                    __m128 a = _mm_loadu_ps((const float *)(const void *)(A_src + (b + 0) * lda + 2 * kp));
                    __m128 c = _mm_loadu_ps((const float *)(const void *)(A_src + (b + 1) * lda + 2 * kp));
                    __m128 e = _mm_loadu_ps((const float *)(const void *)(A_src + (b + 2) * lda + 2 * kp));
                    __m128 g = _mm_loadu_ps((const float *)(const void *)(A_src + (b + 3) * lda + 2 * kp));
                    _MM_TRANSPOSE4_PS(a, c, e, g);
                    _mm_storeu_ps((float *)(void *)(dst + (kp + 0) * mr + b), a);
                    _mm_storeu_ps((float *)(void *)(dst + (kp + 1) * mr + b), c);
                    _mm_storeu_ps((float *)(void *)(dst + (kp + 2) * mr + b), e);
                    _mm_storeu_ps((float *)(void *)(dst + (kp + 3) * mr + b), g);
                }
            }
            for (; kp < full_pairs; ++kp)
                for (int64_t i = 0; i < mr; ++i) dst[kp * mr + i] = rt_bf16_load_pair_u32(A_src + i * lda + 2 * kp);
        } else {
            for (int64_t i = 0; i < mr; ++i)
                for (int64_t kp = 0; kp < full_pairs; ++kp)
                    dst[kp * mr + i] = rt_bf16_load_pair_u32(A_src + i * lda + 2 * kp);
        }
    } else {
        for (int64_t kp = 0; kp < full_pairs; ++kp) {
            const uint16_t *row = A_src + 2 * kp * lda;
            for (int64_t i = 0; i < mr; ++i) dst[kp * mr + i] = row[i] | ((uint32_t)row[lda + i] << 16);
        }
    }
    if (kc & 1)
        for (int64_t i = 0; i < mr; ++i)
            dst[full_pairs * mr + i] = A_src[trans_a ? 2 * full_pairs * lda + i : i * lda + 2 * full_pairs];
}

/* Expand rows at compile time so fixed tiles retain two named ZMM registers
 * per row. The 1..3 row tail uses the same operations on indexed registers. */
#define RT_BF16_ROWS4(OP) \
    OP(0, c00, c01) OP(1, c10, c11) OP(2, c20, c21) OP(3, c30, c31)
#define RT_BF16_ROWS8(OP) RT_BF16_ROWS4(OP) \
    OP(4, c40, c41) OP(5, c50, c51) OP(6, c60, c61) OP(7, c70, c71)
#define RT_BF16_ROWS12(OP) RT_BF16_ROWS8(OP) \
    OP(8, c80, c81) OP(9, c90, c91) OP(10, cA0, cA1) OP(11, cB0, cB1)
#define RT_BF16_DECL32(R, LO, HI) __m512 LO, HI;
#define RT_BF16_ZERO32(R, LO, HI) LO = HI = _mm512_setzero_ps();
#define RT_BF16_LOAD32(R, LO, HI) \
    LO = _mm512_load_ps(acc + R * ld_acc); \
    HI = _mm512_load_ps(acc + R * ld_acc + 16);
#define RT_BF16_SAVE32(R, LO, HI) \
    _mm512_store_ps(acc + R * ld_acc, LO); \
    _mm512_store_ps(acc + R * ld_acc + 16, HI);
#define RT_BF16_STORE32(R, LO, HI) rt_bf16_store_row32(C + R * ldc, LO, HI, nc_valid);
#define RT_BF16_B32(BP) \
    __m512bh b0 = (__m512bh)_mm512_load_si512((const void *)(BP)); \
    __m512bh b1 = (__m512bh)_mm512_load_si512((const void *)((BP) + 16));
#define RT_BF16_DOT32(R, LO, HI) \
    __m512bh a##R = (__m512bh)_mm512_set1_epi32((int)a[R]); \
    LO = _mm512_dpbf16_ps(LO, a##R, b0); \
    HI = _mm512_dpbf16_ps(HI, a##R, b1);
#define RT_BF16_INIT32(ROWS) \
    ROWS(RT_BF16_DECL32) \
    if (first_k) { ROWS(RT_BF16_ZERO32) } else { ROWS(RT_BF16_LOAD32) }
#define RT_BF16_FINISH32(ROWS) \
    if (last_k) { ROWS(RT_BF16_STORE32) } else { ROWS(RT_BF16_SAVE32) }
#define RT_BF16_STEP32(ROWS, AP, BP) do { \
    RT_BF16_B32(BP) \
    const uint32_t *a = (AP); \
    ROWS(RT_BF16_DOT32) \
} while (0)

static RT_BF16_NOINLINE void rt_bf16_ukernel_12x32(const uint32_t * __restrict__ ap,
                                  const uint32_t * __restrict__ bp,
                                  float * __restrict__ acc, int64_t ld_acc,
                                  uint16_t * __restrict__ C, int64_t ldc,
                                  int64_t kc_pairs, int nc_valid,
                                  bool first_k, bool last_k) {
    RT_BF16_INIT32(RT_BF16_ROWS12)
    int64_t kp = 0;
    for (; kp + 4 <= kc_pairs; kp += 4) {
        RT_BF16_STEP32(RT_BF16_ROWS12, ap, bp);
        RT_BF16_STEP32(RT_BF16_ROWS12, ap + 12, bp + 32);
        RT_BF16_STEP32(RT_BF16_ROWS12, ap + 24, bp + 64);
        RT_BF16_STEP32(RT_BF16_ROWS12, ap + 36, bp + 96);
        ap += 48;
        bp += 128;
    }
    for (; kp < kc_pairs; ++kp) {
        RT_BF16_STEP32(RT_BF16_ROWS12, ap, bp);
        ap += 12;
        bp += 32;
    }
    RT_BF16_FINISH32(RT_BF16_ROWS12)
}

/* 8 x 32 AVX-512_BF16 microkernel (used for M=8 shapes and M-tail remainders). */
static RT_BF16_NOINLINE void rt_bf16_ukernel_8x32(const uint32_t * __restrict__ ap,
                                 const uint32_t * __restrict__ bp,
                                 float * __restrict__ acc, int64_t ld_acc,
                                 uint16_t * __restrict__ C, int64_t ldc,
                                 int64_t kc_pairs, int nc_valid,
                                 bool first_k, bool last_k) {
    RT_BF16_INIT32(RT_BF16_ROWS8)
    for (int64_t kp = 0; kp < kc_pairs; ++kp) {
        RT_BF16_STEP32(RT_BF16_ROWS8, ap + kp * 8, bp + kp * 32);
    }
    RT_BF16_FINISH32(RT_BF16_ROWS8)
}

/* 4 x 32 AVX-512_BF16 microkernel. */
static void rt_bf16_ukernel_4x32(const uint32_t * __restrict__ ap,
                                 const uint32_t * __restrict__ bp,
                                 float * __restrict__ acc, int64_t ld_acc,
                                 uint16_t * __restrict__ C, int64_t ldc,
                                 int64_t kc_pairs, int nc_valid,
                                 bool first_k, bool last_k) {
    RT_BF16_INIT32(RT_BF16_ROWS4)
    for (int64_t kp = 0; kp < kc_pairs; ++kp) {
        RT_BF16_STEP32(RT_BF16_ROWS4, ap + kp * 4, bp + kp * 32);
    }
    RT_BF16_FINISH32(RT_BF16_ROWS4)
}

/* Generic 1..3 x 32 AVX-512_BF16 microkernel for small M tails. */
static void rt_bf16_ukernel_mx32(const uint32_t * __restrict__ ap,
                                 const uint32_t * __restrict__ bp,
                                 float * __restrict__ acc, int64_t ld_acc,
                                 uint16_t * __restrict__ C, int64_t ldc,
                                 int mr, int64_t kc_pairs, int nc_valid,
                                 bool first_k, bool last_k) {
    __m512 c0[3], c1[3];
    for (int r = 0; r < mr; ++r) {
        if (first_k) {
            c0[r] = _mm512_setzero_ps();
            c1[r] = _mm512_setzero_ps();
        } else {
            RT_BF16_LOAD32(r, c0[r], c1[r])
        }
    }
    for (int64_t kp = 0; kp < kc_pairs; ++kp) {
        RT_BF16_B32(bp + kp * 32)
        const uint32_t *a = ap + kp * mr;
        for (int r = 0; r < mr; ++r) {
            RT_BF16_DOT32(r, c0[r], c1[r])
        }
    }
    if (last_k) {
        for (int r = 0; r < mr; ++r) { RT_BF16_STORE32(r, c0[r], c1[r]) }
    } else {
        for (int r = 0; r < mr; ++r) { RT_BF16_SAVE32(r, c0[r], c1[r]) }
    }
}
#undef RT_BF16_STEP32
#undef RT_BF16_FINISH32
#undef RT_BF16_INIT32
#undef RT_BF16_DOT32
#undef RT_BF16_B32
#undef RT_BF16_STORE32
#undef RT_BF16_SAVE32
#undef RT_BF16_LOAD32
#undef RT_BF16_ZERO32
#undef RT_BF16_DECL32
#undef RT_BF16_ROWS12
#undef RT_BF16_ROWS8
#undef RT_BF16_ROWS4

enum {
    SK_MC = 96,   /* 8 * 12 */
    SK_NC = 256,  /* 8 * 32 */
    SK_KC = 512,  /* 256 pairs */
    SK_NR = 32,
    BF16_MC = 264, /* 22 * 12: covers full 256-row 8T shards of M=2048 with 0 B repacking */
    BF16_NC = 256, /* 8 * 32: evenly divides 256/512/1024/4096 */
    BF16_KC = 512, /* 256 pairs: halves accC reload/store traffic vs KC=256 */
    BF16_NR = 32
};
_Static_assert(SK_MC == 96 && SK_NC == 256 && SK_KC == 512 && SK_NR == 32 &&
                   BF16_MC == 264 && BF16_NC == 256 && BF16_KC == 512 && BF16_NR == 32 &&
                   BF16_MC * BF16_NC == 67584, "BF16 blocking constants pinned to W9A leaves");

static inline void rt_bf16_ukernel_dispatch(const uint32_t *ap, const uint32_t *bp, float *acc,
                                            int64_t ld_acc, uint16_t *C, int64_t ldc, int64_t mr,
                                            int64_t kc_pairs, int nc_valid, bool first_k, bool last_k) {
    if (mr == 12) rt_bf16_ukernel_12x32(ap, bp, acc, ld_acc, C, ldc, kc_pairs, nc_valid, first_k, last_k);
    else if (mr == 8) rt_bf16_ukernel_8x32(ap, bp, acc, ld_acc, C, ldc, kc_pairs, nc_valid, first_k, last_k);
    else if (mr == 4) rt_bf16_ukernel_4x32(ap, bp, acc, ld_acc, C, ldc, kc_pairs, nc_valid, first_k, last_k);
    else rt_bf16_ukernel_mx32(ap, bp, acc, ld_acc, C, ldc, (int)mr, kc_pairs, nc_valid, first_k, last_k);
}

/* One aligned workspace per participating worker, owned by the operation.
 * Keeping the panels off stack also keeps small pthread stacks usable. */
union RtBf16GemmScratch {
    struct {
        _Alignas(64) uint32_t packA[SK_MC * (SK_KC / 2)];
        _Alignas(64) uint32_t packB[SK_NC * (SK_KC / 2)];
    } singlek;
    struct {
        _Alignas(64) uint32_t packA[BF16_MC * (BF16_KC / 2)];
        _Alignas(64) uint32_t packB[BF16_NC * (BF16_KC / 2)];
        _Alignas(64) float accC[BF16_MC * BF16_NC];
    } multik;
};

/* Number of workers rt_pool_run(pool, max_t, ...) will use (it initializes the pool first). */
static int rt_bf16_pool_workers(RtPool *pool, int max_t) {
    if (max_t <= 1) return 1;
    if (!pool->initialized) rt_pool_init(pool);
    return (int)bf16ffi_as_pool_workers(max_t, pool->nthreads, RT_POOL_MAX_THREADS);
}

/* Reserves per-worker scratch from the session workspace for the threads rt_pool_run can use.
 * Release with rt_bf16_ws_release(st, ptr, *owned). */
static RtBf16GemmScratch *rt_bf16_acquire_gemm_scratch(RtState *st, int max_t, bool *owned) {
    int nt = rt_bf16_pool_workers(&st->pool, max_t);
    return (RtBf16GemmScratch *)rt_bf16_ws_acquire(st, (size_t)nt * sizeof(RtBf16GemmScratch), owned);
}

/* Single-K-pass BF16 GEMM (K <= 512): packs each B macro-panel once across all
 * rows [m_start, m_end) and accumulates purely in ZMM registers (zero accC traffic). */
static void rt_cpu_bf16_gemm_tile_singlek(const uint16_t *A, const uint16_t *B, uint16_t *C,
                                          int64_t M, int64_t N, int64_t K,
                                          bool trans_a, bool trans_b,
                                          int64_t m_start, int64_t m_end,
                                          int64_t n_start, int64_t n_end,
                                          RtBf16GemmScratch *scratch) {
    const int64_t kc_pairs = (K + 1) / 2;
    uint32_t *packA = scratch->singlek.packA;
    uint32_t *packB = scratch->singlek.packB;

    for (int64_t jc = n_start; jc < n_end; jc += SK_NC) {
        const int64_t nc = (n_end - jc < SK_NC) ? (n_end - jc) : SK_NC;
        const int64_t n_panels = (nc + SK_NR - 1) / SK_NR;

        /* Pack B macro-panel once for all row blocks in [m_start, m_end). */
        for (int64_t np = 0; np < n_panels; ++np) {
            const int64_t j0 = jc + np * SK_NR;
            const int64_t jlen = (jc + nc - j0 < SK_NR) ? (jc + nc - j0) : SK_NR;
            const uint16_t *bsrc = trans_b ? (B + j0 * K) : (B + j0);
            const int64_t ldb = trans_b ? K : N;
            rt_bf16_pack_b_nr32(bsrc, ldb,
                                packB + np * (kc_pairs * SK_NR),
                                K, jlen, trans_b);
        }

        for (int64_t ic = m_start; ic < m_end; ic += SK_MC) {
            const int64_t mc = (m_end - ic < SK_MC) ? (m_end - ic) : SK_MC;
            int64_t a_off = 0;
            for (int64_t ir = 0; ir < mc; ) {
                int64_t mr = rt_bf16_pp_mr(mc - ir);
                const uint16_t *asrc = trans_a ? (A + (ic + ir)) : (A + (ic + ir) * K);
                const int64_t lda = trans_a ? M : K;
                rt_bf16_pack_a_strip(asrc, lda, packA + a_off, mr, K, trans_a);
                a_off += kc_pairs * mr;
                ir += mr;
            }
            for (int64_t np = 0; np < n_panels; ++np) {
                const int64_t j_rel = np * SK_NR;
                const int jlen = (int)((nc - j_rel < SK_NR) ? (nc - j_rel) : SK_NR);
                const uint32_t *bp = packB + np * (kc_pairs * SK_NR);
                int64_t ap_off = 0;
                for (int64_t ir = 0; ir < mc; ) {
                    int64_t mr = rt_bf16_pp_mr(mc - ir);
                    const uint32_t *ap = packA + ap_off;
                    uint16_t *c_ptr = C + (ic + ir) * N + (jc + j_rel);
                    rt_bf16_ukernel_dispatch(ap, bp, NULL, 0, c_ptr, N, mr, kc_pairs, jlen, true, true);
                    ap_off += kc_pairs * mr;
                    ir += mr;
                }
            }
        }
    }
}

/* Multi-K-block BF16 GEMM (K > 512): keeps FP32 accC hot in Genoa's 1 MiB L2
 * (MC=264, NC=256, KC=512 -> packA 264 KiB + packB 256 KiB + accC 264 KiB = 784 KiB). */
static void rt_cpu_bf16_gemm_tile_multik(const uint16_t *A, const uint16_t *B, uint16_t *C,
                                         int64_t M, int64_t N, int64_t K,
                                         bool trans_a, bool trans_b,
                                         int64_t m_start, int64_t m_end,
                                         int64_t n_start, int64_t n_end,
                                         RtBf16GemmScratch *scratch) {
    uint32_t *packA = scratch->multik.packA;
    uint32_t *packB = scratch->multik.packB;
    float *accC = scratch->multik.accC;

    for (int64_t jc = n_start; jc < n_end; jc += BF16_NC) {
        const int64_t nc = (n_end - jc < BF16_NC) ? (n_end - jc) : BF16_NC;
        const int64_t n_panels = (nc + BF16_NR - 1) / BF16_NR;
        for (int64_t ic = m_start; ic < m_end; ic += BF16_MC) {
            const int64_t mc = (m_end - ic < BF16_MC) ? (m_end - ic) : BF16_MC;
            for (int64_t pc = 0; pc < K; pc += BF16_KC) {
                const int64_t kc = (K - pc < BF16_KC) ? (K - pc) : BF16_KC;
                const int64_t kc_pairs = (kc + 1) / 2;
                const bool first_k = (pc == 0);
                const bool last_k  = (pc + kc >= K);

                for (int64_t np = 0; np < n_panels; ++np) {
                    const int64_t j0 = jc + np * BF16_NR;
                    const int64_t jlen = (jc + nc - j0 < BF16_NR) ? (jc + nc - j0) : BF16_NR;
                    const uint16_t *bsrc = trans_b ? (B + j0 * K + pc) : (B + pc * N + j0);
                    const int64_t ldb = trans_b ? K : N;
                    rt_bf16_pack_b_nr32(bsrc, ldb,
                                        packB + np * (kc_pairs * BF16_NR),
                                        kc, jlen, trans_b);
                }

                int64_t a_off = 0;
                for (int64_t ir = 0; ir < mc; ) {
                    int64_t mr = rt_bf16_pp_mr(mc - ir);
                    const uint16_t *asrc = trans_a ? (A + pc * M + (ic + ir)) : (A + (ic + ir) * K + pc);
                    const int64_t lda = trans_a ? M : K;
                    rt_bf16_pack_a_strip(asrc, lda, packA + a_off, mr, kc, trans_a);
                    a_off += kc_pairs * mr;
                    ir += mr;
                }

                for (int64_t np = 0; np < n_panels; ++np) {
                    const int64_t j_rel = np * BF16_NR;
                    const int jlen = (int)((nc - j_rel < BF16_NR) ? (nc - j_rel) : BF16_NR);
                    const uint32_t *bp = packB + np * (kc_pairs * BF16_NR);
                    int64_t ap_off = 0;
                    for (int64_t ir = 0; ir < mc; ) {
                        int64_t mr = rt_bf16_pp_mr(mc - ir);
                        const uint32_t *ap = packA + ap_off;
                        float *acc_ptr = accC + ir * BF16_NC + j_rel;
                        uint16_t *c_ptr = C + (ic + ir) * N + (jc + j_rel);
                        rt_bf16_ukernel_dispatch(ap, bp, acc_ptr, BF16_NC, c_ptr, N, mr, kc_pairs, jlen,
                                                 first_k, last_k);
                        ap_off += kc_pairs * mr;
                        ir += mr;
                    }
                }
            }
        }
    }
}

/* Cache-blocked AVX-512_BF16 GEMM over rows [m_start, m_end) and cols [n_start, n_end). */
static void rt_cpu_bf16_gemm_tile(const uint16_t *A, const uint16_t *B, uint16_t *C,
                                  int64_t M, int64_t N, int64_t K,
                                  bool trans_a, bool trans_b,
                                  int64_t m_start, int64_t m_end,
                                  int64_t n_start, int64_t n_end,
                                  RtBf16GemmScratch *scratch) {
    if (m_start >= m_end || n_start >= n_end) return;
    if (K <= 0) {
        for (int64_t i = m_start; i < m_end; ++i) {
            memset(C + i * N + n_start, 0, (size_t)(n_end - n_start) * sizeof(uint16_t));
        }
        return;
    }
    if (K <= SK_KC) {
        rt_cpu_bf16_gemm_tile_singlek(A, B, C, M, N, K, trans_a, trans_b,
                                      m_start, m_end, n_start, n_end, scratch);
    } else {
        rt_cpu_bf16_gemm_tile_multik(A, B, C, M, N, K, trans_a, trans_b,
                                     m_start, m_end, n_start, n_end, scratch);
    }
}

/* ---- Whole-matrix prepacked BF16 GEMM -------------------------------------------------------
 * rt_cpu_bf16_gemm_tile packs panels inside each worker's block loops: a row shard repacks its A
 * rows once per NC column block and every row shard packs all of B (every column shard packs all
 * of A). Here one pool run packs each panel exactly once into the session workspace (a worker's
 * own shard privately, the shared operand cooperatively), waits on one barrier, and then runs the
 * same microkernels over the packed panels. Shards, MC/NC/KC blocks, strip splits and FP32 accC
 * round trips match rt_gemm_pool_task + rt_cpu_bf16_gemm_tile, so every output accumulates the
 * same K-pair sequence and results are bit-identical to the tile path for any thread count.
 * Layout: the A strip starting at row r of K block p sits at pA + p*M*kcp + r*kcp_p (any strip
 * split tiles that range exactly); B panel (p, np) sits at pB + (p*npan + np)*kcp*32. */
#ifndef RT_BF16_PREPACK_MAX_BYTES
#define RT_BF16_PREPACK_MAX_BYTES ((size_t)64u << 20)
#endif
/* rt_gemm_run keeps smaller products on the single-pass tile path: there the extra barrier costs
 * more than the redundant packing saves. */
#ifndef RT_BF16_PREPACK_MIN_MACS
#define RT_BF16_PREPACK_MIN_MACS 268435456.0
#endif

/* Shared one-shot spin+futex barrier used by prepacked GEMM and fused A-convert WPack GEMM. */
typedef struct {
    _Alignas(64) _Atomic uint32_t arrived;
    _Alignas(64) _Atomic uint32_t gen;
    _Atomic uint32_t waiters;
} RtBf16Barrier;

static void rt_bf16_barrier_wait(RtBf16Barrier *b, int nt) {
    if (nt <= 1) return;
    if (atomic_fetch_add_explicit(&b->arrived, 1u, memory_order_acq_rel) == (uint32_t)nt - 1u) {
        atomic_store_explicit(&b->gen, 1u, memory_order_seq_cst);
        if (atomic_load_explicit(&b->waiters, memory_order_seq_cst) != 0u)
            rt_pool_futex_wake(&b->gen, INT_MAX);
        return;
    }
    for (int spin = 0; spin < 8192; ++spin) {
        if (atomic_load_explicit(&b->gen, memory_order_acquire) != 0u) return;
        rt_cpu_relax();
    }
    atomic_fetch_add_explicit(&b->waiters, 1u, memory_order_seq_cst);
    while (atomic_load_explicit(&b->gen, memory_order_seq_cst) == 0u)
        rt_pool_futex_wait(&b->gen, 0u);
    atomic_fetch_sub_explicit(&b->waiters, 1u, memory_order_relaxed);
}

typedef struct {
    const uint16_t *A, *B;
    uint16_t *C;
    int64_t M, N, K;
    bool trans_a, trans_b;
    bool col;                    /* shard 32-column units (all rows); otherwise shard rows */
    int64_t kc, kcp;             /* K block (BF16_KC, or all of K when K <= SK_KC) and its pairs */
    int64_t npcb, npan, ngrp;    /* K blocks, 32-column panels, 12-row A strip groups */
    uint32_t *pA, *pB;
    float *acc;                  /* per-worker BF16_MC x BF16_NC accumulators (multi-K only) */
    RtBf16Barrier bar;
} RtBf16PpCtx;

/* Packs the A strips of rows [r0, r1) (split into MC blocks, then 12/8/4/<4-row strips) of K block p. */
static void rt_bf16_pp_pack_a(const RtBf16PpCtx *c, int64_t r0, int64_t r1, int64_t p) {
    const int64_t pc = p * c->kc, kcb = (c->K - pc < c->kc) ? (c->K - pc) : c->kc, kcp = (kcb + 1) / 2;
    uint32_t *base = c->pA + p * c->M * c->kcp;
    for (int64_t ic = r0; ic < r1; ic += BF16_MC) {
        const int64_t ie = (r1 - ic < BF16_MC) ? r1 : ic + BF16_MC;
        for (int64_t r = ic; r < ie; ) {
            const int64_t mr = rt_bf16_pp_mr(ie - r);
            const uint16_t *src = c->trans_a ? (c->A + pc * c->M + r) : (c->A + r * c->K + pc);
            rt_bf16_pack_a_strip(src, c->trans_a ? c->M : c->K, base + r * kcp, mr, kcb, c->trans_a);
            r += mr;
        }
    }
}

/* Packs 32-column B panel np of K block p. */
static void rt_bf16_pp_pack_b(const RtBf16PpCtx *c, int64_t np, int64_t p) {
    const int64_t pc = p * c->kc, kcb = (c->K - pc < c->kc) ? (c->K - pc) : c->kc;
    const int64_t j0 = np * BF16_NR, jlen = (c->N - j0 < BF16_NR) ? (c->N - j0) : BF16_NR;
    const uint16_t *src = c->trans_b ? (c->B + j0 * c->K + pc) : (c->B + pc * c->N + j0);
    rt_bf16_pack_b_nr32(src, c->trans_b ? c->K : c->N, c->pB + (p * c->npan + np) * c->kcp * BF16_NR,
                        kcb, jlen, c->trans_b);
}

/* Runs the microkernels over one MC x NC block for every K block, reading only packed panels. */
static void rt_bf16_pp_block(const RtBf16PpCtx *c, float *acc, int64_t ic, int64_t mc,
                             int64_t jc, int64_t nc) {
    const int64_t np_n = (nc + BF16_NR - 1) / BF16_NR, pan0 = jc / BF16_NR;
    for (int64_t p = 0; p < c->npcb; ++p) {
        const int64_t pc = p * c->kc, kcb = (c->K - pc < c->kc) ? (c->K - pc) : c->kc;
        const int64_t kcp = (kcb + 1) / 2;
        const bool first_k = (p == 0), last_k = (p + 1 == c->npcb);
        const uint32_t *abase = c->pA + p * c->M * c->kcp;
        for (int64_t np = 0; np < np_n; ++np) {
            const int64_t j_rel = np * BF16_NR;
            const int jlen = (int)((nc - j_rel < BF16_NR) ? (nc - j_rel) : BF16_NR);
            const uint32_t *bp = c->pB + (p * c->npan + pan0 + np) * c->kcp * BF16_NR;
            for (int64_t ir = 0; ir < mc; ) {
                const int64_t mr = rt_bf16_pp_mr(mc - ir);
                const uint32_t *ap = abase + (ic + ir) * kcp;
                float *acc_ptr = acc ? acc + ir * BF16_NC + j_rel : NULL;
                uint16_t *c_ptr = c->C + (ic + ir) * c->N + (jc + j_rel);
                rt_bf16_ukernel_dispatch(ap, bp, acc_ptr, BF16_NC, c_ptr, c->N, mr, kcp, jlen, first_k, last_k);
                ir += mr;
            }
        }
    }
}

/* Worker: pack the own shard's operand privately plus a 1/nt share of the shared operand, wait for
 * every panel, then compute the shard. A row shard owns its A rows and shares B; a column shard
 * owns its B panels and shares A (packed in 12-row groups, which every MC block split preserves). */
static void rt_bf16_pp_task(void *ctx, int tid, int nt) {
    RtBf16PpCtx *c = (RtBf16PpCtx *)ctx;
    /* Rows [m0, m1) x columns [n0, n1), split exactly as rt_gemm_pool_task. */
    RtBf16Shard sh = {0, 0, 0, 0};
    const bool live = bf16ffi_as_pp_shard(c->M, c->N, c->npan, c->col ? 1 : 0, tid, nt,
                                          (uint8_t *)&sh, (int64_t)sizeof(sh)) == 1;
    if (c->col) {
        for (int64_t np = live ? sh.n0 / BF16_NR : 0, e = live ? (sh.n1 + BF16_NR - 1) / BF16_NR : 0; np < e; ++np)
            for (int64_t p = 0; p < c->npcb; ++p) rt_bf16_pp_pack_b(c, np, p);
        RtBf16Range wr = {0, 0};
        if (bf16ffi_as_work_range(c->ngrp * c->npcb, tid, nt, (uint8_t *)&wr, (int64_t)sizeof(wr)) == 0) {
            for (int64_t i = wr.r0; i < wr.r1; ++i) {
                const int64_t g = i / c->npcb, r0 = g * 12;
                rt_bf16_pp_pack_a(c, r0, (r0 + 12 < c->M) ? r0 + 12 : c->M, i % c->npcb);
            }
        }
    } else {
        if (live)
            for (int64_t p = 0; p < c->npcb; ++p) rt_bf16_pp_pack_a(c, sh.m0, sh.m1, p);
        RtBf16Range wr = {0, 0};
        if (bf16ffi_as_work_range(c->npan * c->npcb, tid, nt, (uint8_t *)&wr, (int64_t)sizeof(wr)) == 0) {
            for (int64_t i = wr.r0; i < wr.r1; ++i)
                rt_bf16_pp_pack_b(c, i / c->npcb, i % c->npcb);
        }
    }
    rt_bf16_barrier_wait(&c->bar, nt);
    if (!live) return;
    float *acc = (c->npcb > 1) ? c->acc + (size_t)tid * (BF16_MC * BF16_NC) : NULL;
    for (int64_t jc = sh.n0; jc < sh.n1; jc += BF16_NC) {
        const int64_t nc = (sh.n1 - jc < BF16_NC) ? (sh.n1 - jc) : BF16_NC;
        for (int64_t ic = sh.m0; ic < sh.m1; ic += BF16_MC)
            rt_bf16_pp_block(c, acc, ic, (sh.m1 - ic < BF16_MC) ? (sh.m1 - ic) : BF16_MC, jc, nc);
    }
}

/* Direct-A: even K, 256 aligned bytes per pair. */
static void rt_bf16_pack_b_nr64(const uint16_t *b, int64_t ld, uint32_t *dst, int64_t k, int64_t n, bool trans) {
    rt_bf16_pack_b(b, ld, dst, k, n, trans, 64);
}

/* 6 x 64 direct-A AVX-512_BF16 microkernel over one contiguous 64-column packed B panel
 * ([kcp][64] uint32_t). Reads A rows directly (no packA) and accumulates the full K dimension
 * in 24 ZMM registers (no accC), producing bit-identical results to rt_cpu_bf16_gemm_tile. */
#define RT_BF16_DA_ZERO(R) \
    __m512 c##R##0 = _mm512_setzero_ps(), c##R##1 = _mm512_setzero_ps(); \
    __m512 c##R##2 = _mm512_setzero_ps(), c##R##3 = _mm512_setzero_ps();
#define RT_BF16_DA_LOAD(BP) \
    __m512bh b00 = (__m512bh)_mm512_load_si512((const void *)((BP) +  0)); \
    __m512bh b01 = (__m512bh)_mm512_load_si512((const void *)((BP) + 16)); \
    __m512bh b10 = (__m512bh)_mm512_load_si512((const void *)((BP) + 32)); \
    __m512bh b11 = (__m512bh)_mm512_load_si512((const void *)((BP) + 48));
#define RT_BF16_DA_DOT(V, SRC, C0, C1, C2, C3) \
    __m512bh V = (__m512bh)_mm512_set1_epi32((int)rt_bf16_load_pair_u32(SRC)); \
    C0 = _mm512_dpbf16_ps(C0, V, b00); \
    C1 = _mm512_dpbf16_ps(C1, V, b01); \
    C2 = _mm512_dpbf16_ps(C2, V, b10); \
    C3 = _mm512_dpbf16_ps(C3, V, b11);
#define RT_BF16_DA_ROW(R, KOFF) \
    RT_BF16_DA_DOT(v##R, a##R + (KOFF), c##R##0, c##R##1, c##R##2, c##R##3)
#define RT_BF16_STEP_6x64_DA(KOFF, BP) do { \
    RT_BF16_DA_LOAD(BP) \
    RT_BF16_DA_ROW(0, KOFF) RT_BF16_DA_ROW(1, KOFF) RT_BF16_DA_ROW(2, KOFF) \
    RT_BF16_DA_ROW(3, KOFF) RT_BF16_DA_ROW(4, KOFF) RT_BF16_DA_ROW(5, KOFF) \
} while (0)
#define RT_BF16_DA_STORE(R) \
    rt_bf16_store_row32(C + R * ldc, c##R##0, c##R##1, nc0); \
    if (nc1) rt_bf16_store_row32(C + R * ldc + 32, c##R##2, c##R##3, nc1);

static RT_BF16_NOINLINE void rt_bf16_ukernel_6x64_directa(const uint16_t * __restrict__ A, int64_t lda,
                                                          const uint32_t * __restrict__ bp,
                                                          uint16_t * __restrict__ C, int64_t ldc,
                                                          int64_t kcp, int nc_valid) {
    RT_BF16_DA_ZERO(0) RT_BF16_DA_ZERO(1) RT_BF16_DA_ZERO(2)
    RT_BF16_DA_ZERO(3) RT_BF16_DA_ZERO(4) RT_BF16_DA_ZERO(5)
    const uint16_t *a0 = A, *a1 = a0 + lda, *a2 = a1 + lda, *a3 = a2 + lda, *a4 = a3 + lda, *a5 = a4 + lda;
    int64_t kp = 0;
    const int64_t kmain = kcp > 8 ? kcp - 8 : 0;
    for (; kp + 4 <= kmain; kp += 4) {
        _mm_prefetch((const char *)(bp + 384), _MM_HINT_T0);
        _mm_prefetch((const char *)(bp + 400), _MM_HINT_T0);
        _mm_prefetch((const char *)(bp + 416), _MM_HINT_T0);
        _mm_prefetch((const char *)(bp + 432), _MM_HINT_T0);
        RT_BF16_STEP_6x64_DA(2 * kp + 0, bp);
        RT_BF16_STEP_6x64_DA(2 * kp + 2, bp + 64);
        RT_BF16_STEP_6x64_DA(2 * kp + 4, bp + 128);
        RT_BF16_STEP_6x64_DA(2 * kp + 6, bp + 192);
        bp += 256;
    }
    for (; kp < kcp; ++kp) {
        RT_BF16_STEP_6x64_DA(2 * kp, bp);
        bp += 64;
    }
    const int nc0 = nc_valid >= 32 ? 32 : nc_valid;
    const int nc1 = nc_valid > 32 ? nc_valid - 32 : 0;
    RT_BF16_DA_STORE(0) RT_BF16_DA_STORE(1) RT_BF16_DA_STORE(2)
    RT_BF16_DA_STORE(3) RT_BF16_DA_STORE(4) RT_BF16_DA_STORE(5)
}
#undef RT_BF16_DA_STORE
#undef RT_BF16_STEP_6x64_DA
#undef RT_BF16_DA_ROW
#undef RT_BF16_DA_ZERO

/* M-tail (1..5 x 64) direct-A microkernel over one contiguous 64-column packed B panel. */
static RT_BF16_NOINLINE void rt_bf16_ukernel_mx64_directa(const uint16_t * __restrict__ A, int64_t lda,
                                                          const uint32_t * __restrict__ bp,
                                                          uint16_t * __restrict__ C, int64_t ldc,
                                                          int mr, int64_t kcp, int nc_valid) {
    __m512 c0[5], c1[5], c2[5], c3[5];
    for (int r = 0; r < mr; ++r)
        c0[r] = c1[r] = c2[r] = c3[r] = _mm512_setzero_ps();
    for (int64_t kp = 0; kp < kcp; ++kp) {
        const uint32_t *b = bp + kp * 64;
        RT_BF16_DA_LOAD(b)
        for (int r = 0; r < mr; ++r) {
            RT_BF16_DA_DOT(vr, A + r * lda + 2 * kp, c0[r], c1[r], c2[r], c3[r])
        }
    }
    const int nc0 = nc_valid >= 32 ? 32 : nc_valid;
    const int nc1 = nc_valid > 32 ? nc_valid - 32 : 0;
    for (int r = 0; r < mr; ++r) {
        rt_bf16_store_row32(C + r * ldc, c0[r], c1[r], nc0);
        if (nc1) rt_bf16_store_row32(C + r * ldc + 32, c2[r], c3[r], nc1);
    }
}
#undef RT_BF16_DA_DOT
#undef RT_BF16_DA_LOAD

/* Maps active IEEE-754 rounding mode for Direct-A positive-cost planning (0=RNE, 1=UP, 2=DOWN/TZ).
 * Reads SSE MXCSR directly on x86-64/SSE so SSE double arithmetic stays exact even when x87 FCW differs. */
static inline int64_t rt_bf16_fenv_rm(void) {
#if defined(__x86_64__) || defined(__SSE__)
    unsigned int mxcsr = 0;
    __asm__ volatile("stmxcsr %0" : "=m"(mxcsr));
    unsigned int rc = (mxcsr >> 13) & 3u; /* 0=RN, 1=RD, 2=RU, 3=RZ */
    return rc == 0u ? 0 : (rc == 2u ? 1 : 2);
#else
    int r = fegetround();
    if (r == FE_TONEAREST) return 0;
    if (r == FE_UPWARD) return 1;
    return 2;
#endif
}

/* Direct-A prepacked worker: cooperatively packs contiguous 64-col B panels (zero-barrier when tr == 1),
 * then computes a 2D (tr x tc) shard in L2-sized panel blocks in exact ascending-K vdpbf16ps order. */
static void rt_bf16_pp_directa_task(void *ctx, int tid, int nt) {
    RtBf16PpCtx *c = (RtBf16PpCtx *)ctx;
    const int64_t pstride = c->kcp * 64;
    RtBf16DirectaPlan pl = {0};
    int64_t live = bf16ffi_as_pp_directa_plan(c->M, c->N, c->K, c->npan, c->col ? 1 : 0, tid, nt,
                                              rt_bf16_fenv_rm(), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (live < 0) return;
    for (int64_t np = pl.pack_p0; np < pl.pack_p1; ++np) {
        const int64_t j0 = np * 64;
        const int64_t jlen = (c->N - j0 < 64) ? (c->N - j0) : 64;
        const uint16_t *bsrc = c->trans_b ? (c->B + j0 * c->K) : (c->B + j0);
        rt_bf16_pack_b_nr64(bsrc, c->trans_b ? c->K : c->N, c->pB + np * pstride, c->K, jlen, c->trans_b);
    }
    if (pl.need_barrier) rt_bf16_barrier_wait(&c->bar, nt);
    if (!live) return;
    for (int64_t pb = pl.p0; pb < pl.p1; pb += pl.np_blk) {
        const int64_t pe = (pl.p1 - pb < pl.np_blk) ? pl.p1 : (pb + pl.np_blk);
        for (int64_t r = pl.m0; r < pl.m1; r += 6) {
            const uint16_t *ar = c->A + r * c->K;
            uint16_t *cr = c->C + r * c->N;
            const int mr = (int)((pl.m1 - r < 6) ? (pl.m1 - r) : 6);
            for (int64_t np = pb; np < pe; ++np) {
                const int64_t j0 = np * 64;
                const int nc = (int)((c->N - j0 < 64) ? (c->N - j0) : 64);
                const uint32_t *bp = c->pB + np * pstride;
                if (mr == 6) rt_bf16_ukernel_6x64_directa(ar, c->K, bp, cr + j0, c->N, c->kcp, nc);
                else rt_bf16_ukernel_mx64_directa(ar, c->K, bp, cr + j0, c->N, mr, c->kcp, nc);
            }
        }
    }
}

/* Prepacked GEMM over all of C with up to max_t workers (col: column shards). Returns 1 when done and
 * 0 when the shape is not eligible or the panel workspace cannot be allocated: the caller then keeps
 * the per-worker tile path, whose scratch is far smaller, so an OOM here is never a GEMM error. */
static int rt_cpu_bf16_gemm_prepacked(RtState *st, const uint16_t *A, const uint16_t *B, uint16_t *C,
                                      int64_t M, int64_t N, int64_t K, bool trans_a, bool trans_b,
                                      bool col, int max_t) {
    if (M < 2 || N < 1 || K < 1) return 0;
    const int nt = rt_bf16_pool_workers(&st->pool, max_t);
    RtBf16PpSetup s = {0};
    int64_t mode = bf16ffi_as_pp_setup(M, N, K, trans_a ? 1 : 0, nt, (int64_t)RT_BF16_PREPACK_MAX_BYTES,
                                       (uint8_t *)&s, (int64_t)sizeof(s));
    if (mode <= 0) return 0;
    bool owned = false;
    uint8_t *ws = (uint8_t *)rt_bf16_ws_acquire(st, (size_t)s.total_bytes, &owned);
    if (!ws) return 0;
    RtBf16PpCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.A = A; ctx.B = B; ctx.C = C; ctx.M = M; ctx.N = N; ctx.K = K;
    ctx.trans_a = trans_a; ctx.trans_b = trans_b; ctx.col = col;
    ctx.kc = s.kc; ctx.kcp = s.kcp; ctx.npcb = s.npcb; ctx.npan = s.npan; ctx.ngrp = s.ngrp;
    if (mode == 1) {
        ctx.pB = (uint32_t *)ws;
        rt_pool_run(&st->pool, nt, rt_bf16_pp_directa_task, &ctx);
    } else {
        ctx.pA = (uint32_t *)ws;
        ctx.pB = (uint32_t *)(ws + (size_t)s.a_bytes);
        ctx.acc = s.acc_bytes > 0 ? (float *)(ws + (size_t)s.a_bytes + (size_t)s.b_bytes) : NULL;
        rt_pool_run(&st->pool, nt, rt_bf16_pp_task, &ctx);
    }
    rt_bf16_ws_release(st, ws, owned);
    return 1;
}

/* Dedicated M == 1 AVX-512_BF16 GEMV over column slice [n0, n1).
 * For !trans_b: streams B row pairs without packing, bit-exact with rt_cpu_bf16_gemm_tile.
 * For trans_b: streams contiguous B[j, 0..K-1] 32 bf16 elements per vdpbf16ps, 8 rows at a time. */
#define RT_BF_ROWS1(F) F(0)
#define RT_BF_ROWS4(F) F(0) F(1) F(2) F(3)
#define RT_BF_ROWS_HI(F) F(4) F(5) F(6) F(7)
#define RT_BF_ROWS8(F) RT_BF_ROWS4(F) RT_BF_ROWS_HI(F)
#define RT_BF_PAIR(p) ((__m512bh)_mm512_set1_epi32((int)rt_bf16_load_pair_u32(p)))
#define RT_BF_SINGLE(p) ((__m512bh)_mm512_set1_epi32((int)*(p)))
static inline __m512i rt_gemv_widen16(const uint16_t *p) {
    return _mm512_cvtepu16_epi32(_mm256_loadu_si256((const __m256i *)(const void *)p));
}

#if defined(__AVX512BW__)
/* Stream up to 4096 columns through L1. Keep both K pairs inside one acc load/store. */
static inline __attribute__((always_inline)) void rt_gemv_stream(const uint16_t *A, const uint16_t *B,
                                  uint16_t *C, int64_t N, int64_t K, int64_t n) {
    _Alignas(64) float acc[4096];
    const __m512i lo = _mm512_loadu_si512(RT_BF16_PERM_LO), hi = _mm512_loadu_si512(RT_BF16_PERM_HI);
    memset(acc, 0, (size_t)n * sizeof(float));
#define RT_GEMV_UPDATE(body) for (int64_t j = 0; j < n; j += 32) { \
        __m512 l = _mm512_load_ps(acc + j), h = _mm512_load_ps(acc + j + 16); \
        body \
        _mm512_store_ps(acc + j, l); _mm512_store_ps(acc + j + 16, h); \
    }
#define RT_GEMV_STEP(a, row) { \
        __m512i x = _mm512_loadu_si512((row) + j), y = _mm512_loadu_si512((row) + N + j); \
        l = _mm512_dpbf16_ps(l, a, (__m512bh)_mm512_permutex2var_epi16(x, lo, y)); \
        h = _mm512_dpbf16_ps(h, a, (__m512bh)_mm512_permutex2var_epi16(x, hi, y)); \
    }
    int64_t k = 0;
    for (; k + 4 <= K; k += 4) {
        __m512bh a0 = RT_BF_PAIR(A + k), a1 = RT_BF_PAIR(A + k + 2);
        const uint16_t *b = B + k * N;
        RT_GEMV_UPDATE(RT_GEMV_STEP(a0, b) RT_GEMV_STEP(a1, b + 2 * N))
    }
    if (k + 2 <= K) {
        __m512bh a = RT_BF_PAIR(A + k);
        RT_GEMV_UPDATE(RT_GEMV_STEP(a, B + k * N))
    }
    if (K & 1) {
        __m512bh a = RT_BF_SINGLE(A + K - 1);
        const uint16_t *b = B + (K - 1) * N;
        RT_GEMV_UPDATE(l = _mm512_dpbf16_ps(l, a, (__m512bh)rt_gemv_widen16(b + j));
                       h = _mm512_dpbf16_ps(h, a, (__m512bh)rt_gemv_widen16(b + j + 16));)
    }
#undef RT_GEMV_STEP
#undef RT_GEMV_UPDATE
    for (int64_t j = 0; j < n; j += 32)
        rt_bf16_store_row32(C + j, _mm512_load_ps(acc + j), _mm512_load_ps(acc + j + 16), 32);
}
#endif

/* Both direct and streaming GEMV finish with the same 16-column and padded tails. */
static inline void rt_gemv_direct(const uint16_t *A, const uint16_t *B, uint16_t *C,
                                  int64_t N, int64_t K, int64_t j, int64_t end) {
#define RT_GEMV_ZERO(i) __m512 s##i = _mm512_setzero_ps();
#define RT_GEMV_PACK(i) __m512bh v##i = (__m512bh)_mm512_or_si512(rt_gemv_widen16(b + 16*i), \
                                         _mm512_slli_epi32(rt_gemv_widen16(b + N + 16*i), 16));
#define RT_GEMV_DOT(i) s##i = _mm512_dpbf16_ps(s##i, a, v##i);
#define RT_GEMV_ODD(i) s##i = _mm512_dpbf16_ps(s##i, a, (__m512bh)rt_gemv_widen16(b + 16*i));
#define RT_GEMV_COLS(rows) \
    rows(RT_GEMV_ZERO) \
    for (int64_t k = 0; k < K / 2; ++k) { \
        __m512bh a = RT_BF_PAIR(A + 2*k); \
        const uint16_t *b = B + 2*k*N + j; \
        rows(RT_GEMV_PACK) rows(RT_GEMV_DOT) \
    } \
    if (K & 1) { \
        __m512bh a = RT_BF_SINGLE(A + K - 1); \
        const uint16_t *b = B + (K - 1)*N + j; \
        rows(RT_GEMV_ODD) \
    }
    for (; j + 64 <= end; j += 64) {
        RT_GEMV_COLS(RT_BF_ROWS4)
        rt_bf16_store_row32(C + j, s0, s1, 32); rt_bf16_store_row32(C + j + 32, s2, s3, 32);
    }
    for (; j + 16 <= end; j += 16) {
        RT_GEMV_COLS(RT_BF_ROWS1)
        rt_bf16_store_partial16_ftz(C + j, s0, 16);
    }
#undef RT_GEMV_COLS
#undef RT_GEMV_ODD
#undef RT_GEMV_DOT
#undef RT_GEMV_PACK
    if (j == end) return;
    int rem = (int)(end - j);
    __m512 s = _mm512_setzero_ps();
    _Alignas(64) uint32_t tail[16] = {0};
    for (int64_t k = 0; k < K / 2; ++k) {
        __m512bh a = RT_BF_PAIR(A + 2*k);
        const uint16_t *b = B + 2*k*N + j;
        for (int i = 0; i < rem; ++i) tail[i] = b[i] | ((uint32_t)b[N + i] << 16);
        s = _mm512_dpbf16_ps(s, a, (__m512bh)_mm512_load_si512(tail));
    }
    if (K & 1) {
        __m512bh a = RT_BF_SINGLE(A + K - 1);
        for (int i = 0; i < rem; ++i) tail[i] = B[(K - 1)*N + j + i];
        s = _mm512_dpbf16_ps(s, a, (__m512bh)_mm512_load_si512(tail));
    }
    rt_bf16_store_partial16_ftz(C + j, s, rem);
}

static void rt_cpu_bf16_gemv_nrange(const uint16_t * __restrict__ A, const uint16_t * __restrict__ B,
                                    uint16_t * __restrict__ C, int64_t N, int64_t K, bool trans_b,
                                    int64_t j, int64_t end) {
    if (j >= end) return;
    if (K <= 0) { memset(C + j, 0, (size_t)(end - j) * sizeof(uint16_t)); return; }
    if (!trans_b) {
#if defined(__AVX512BW__)
        if (end - j >= 128 && K >= 128) {
            while (end - j >= 32) {
                int64_t n = end - j < 4096 ? (end - j) & ~31LL : 4096;
                rt_gemv_stream(A, B + j, C + j, N, K, n);
                j += n;
            }
        }
#endif
        if (j < end) rt_gemv_direct(A, B, C, N, K, j, end);
        return;
    }
    /* B is [N,K]. Only the eight-row path masks its last load on BW. */
#define RT_GEMV_FULL(i) s##i = _mm512_dpbf16_ps(s##i, a, (__m512bh)_mm512_loadu_si512(B + (j + i)*K + k));
#define RT_GEMV_COPY(i) memcpy(tb[i], B + (j + i)*K + k, bytes);
#define RT_GEMV_PAD(i) s##i = _mm512_dpbf16_ps(s##i, a, (__m512bh)_mm512_load_si512(tb[i]));
#define RT_GEMV_STORE(i) C[j + i] = rt_f32_to_bf16(_mm512_reduce_add_ps(s##i));
#define RT_GEMV_PADDED(count, rows) \
    _Alignas(64) uint16_t ta[32] = {0}, tb[count][32] = {{0}}; \
    size_t bytes = (size_t)(K - k) * sizeof(uint16_t); \
    memcpy(ta, A + k, bytes); rows(RT_GEMV_COPY) \
    __m512bh a = (__m512bh)_mm512_load_si512(ta); rows(RT_GEMV_PAD)
#if defined(__AVX512BW__)
#define RT_GEMV_MASK(i) s##i = _mm512_dpbf16_ps(s##i, a, (__m512bh)_mm512_maskz_loadu_epi16(mask, B + (j + i)*K + k));
#define RT_GEMV_TAIL8(count, rows) \
    __mmask32 mask = (1u << (K - k)) - 1u; \
    __m512bh a = (__m512bh)_mm512_maskz_loadu_epi16(mask, A + k); rows(RT_GEMV_MASK)
#else
#define RT_GEMV_TAIL8 RT_GEMV_PADDED
#endif
#define RT_GEMV_TRANS(count, rows, tail) for (; j + count <= end; j += count) { \
        rows(RT_GEMV_ZERO) \
        int64_t k = 0; \
        for (; k + 32 <= K; k += 32) { \
            __m512bh a = (__m512bh)_mm512_loadu_si512(A + k); rows(RT_GEMV_FULL) \
        } \
        if (k < K) { tail(count, rows) } \
        rows(RT_GEMV_STORE) \
    }
    RT_GEMV_TRANS(8, RT_BF_ROWS8, RT_GEMV_TAIL8)
    RT_GEMV_TRANS(4, RT_BF_ROWS4, RT_GEMV_PADDED)
    RT_GEMV_TRANS(1, RT_BF_ROWS1, RT_GEMV_PADDED)
#undef RT_GEMV_TRANS
#undef RT_GEMV_TAIL8
#undef RT_GEMV_MASK
#undef RT_GEMV_PADDED
#undef RT_GEMV_STORE
#undef RT_GEMV_PAD
#undef RT_GEMV_COPY
#undef RT_GEMV_FULL
#undef RT_GEMV_ZERO
}

typedef struct {
    const uint16_t *A, *B; uint16_t *C;
    int64_t N, K; bool trans_b;
} RtGemvBf16PoolCtx;

/* Splits only at 16-col boundaries for thread-count-invariant reductions. */
static void rt_cpu_bf16_gemv_pool_task(void *ctx, int tid, int nthreads) {
    RtGemvBf16PoolCtx *c = (RtGemvBf16PoolCtx *)ctx;
    RtBf16Range nr = {0, 0};
    if (bf16ffi_as_gemv_slice(c->N, tid, nthreads, (uint8_t *)&nr, (int64_t)sizeof(nr)) != 1) return;
    rt_cpu_bf16_gemv_nrange(c->A, c->B, c->C, c->N, c->K, c->trans_b, nr.r0, nr.r1);
}

static void rt_cpu_bf16_gemv_dispatch(RtState *st, const uint16_t *A, const uint16_t *B,
                                      uint16_t *C, int64_t N, int64_t K, bool trans_b) {
    int cap = (int)bf16ffi_as_gemv_dispatch_cap(N, K, RT_POOL_MAX_THREADS);
    int nt = cap > 1 ? rt_pool_gemv_workers(&st->pool, cap, (double)N * (double)K, 262144.0) : 1;
    if (nt > 1) {
        RtGemvBf16PoolCtx vctx = { A, B, C, N, K, trans_b };
        rt_pool_run(&st->pool, nt, rt_cpu_bf16_gemv_pool_task, &vctx);
    } else rt_cpu_bf16_gemv_nrange(A, B, C, N, K, trans_b, 0, N);
}

/* Flash-HSTU BF16 tiles (m,n <= 32). QK uses aligned output and may have an unpaired
 * last input. WV uses unaligned output and a zero-padded W row. Specialize at the call site. */
static inline __attribute__((always_inline)) void rt_hstu_rows32(
        const uint16_t *A, int64_t lda, const uint32_t *pack, float *C, int64_t ldc,
        int m, int pairs, bool odd, bool zero, bool aligned) {
#define RT_HSTU_LOAD(p) (aligned ? _mm512_load_ps(p) : _mm512_loadu_ps(p))
#define RT_HSTU_INIT(i) float *c##i = C + (r + i)*ldc; \
    __m512 l##i = zero ? _mm512_setzero_ps() : RT_HSTU_LOAD(c##i); \
    __m512 h##i = zero ? _mm512_setzero_ps() : RT_HSTU_LOAD(c##i + 16);
#define RT_HSTU_SAVE(i) if (aligned) { _mm512_store_ps(c##i, l##i); _mm512_store_ps(c##i + 16, h##i); } \
    else { _mm512_storeu_ps(c##i, l##i); _mm512_storeu_ps(c##i + 16, h##i); }
#define RT_HSTU_PAIR(i) __m512bh a##i = RT_BF_PAIR(A + (r + i)*lda + 2*p);
#define RT_HSTU_ODD(i) __m512bh a##i = RT_BF_SINGLE(A + (r + i)*lda + 2*p);
#define RT_HSTU_DOT(i) l##i = _mm512_dpbf16_ps(l##i, a##i, b0); h##i = _mm512_dpbf16_ps(h##i, a##i, b1);
/* Broadcast four inputs, issue their eight dots, then repeat for rows 4..7. */
#define RT_HSTU_STEP(first, last, load) \
    __m512bh b0 = (__m512bh)_mm512_load_si512(pack + p*32); \
    __m512bh b1 = (__m512bh)_mm512_load_si512(pack + p*32 + 16); \
    first(load) first(RT_HSTU_DOT) last(load) last(RT_HSTU_DOT)
#define RT_HSTU_BLOCK(rows, first, last) { \
    rows(RT_HSTU_INIT) \
    for (int p = 0; p < pairs; ++p) { RT_HSTU_STEP(first, last, RT_HSTU_PAIR) } \
    if (odd) { int p = pairs; RT_HSTU_STEP(first, last, RT_HSTU_ODD) } \
    rows(RT_HSTU_SAVE) \
}
#define RT_HSTU_NONE(F)
    int r = 0;
    for (; r + 8 <= m; r += 8) RT_HSTU_BLOCK(RT_BF_ROWS8, RT_BF_ROWS4, RT_BF_ROWS_HI)
    for (; r + 4 <= m; r += 4) RT_HSTU_BLOCK(RT_BF_ROWS4, RT_BF_ROWS4, RT_HSTU_NONE)
    for (; r < m; ++r) RT_HSTU_BLOCK(RT_BF_ROWS1, RT_BF_ROWS1, RT_HSTU_NONE)
#undef RT_HSTU_NONE
#undef RT_HSTU_BLOCK
#undef RT_HSTU_STEP
#undef RT_HSTU_DOT
#undef RT_HSTU_ODD
#undef RT_HSTU_PAIR
#undef RT_HSTU_SAVE
#undef RT_HSTU_INIT
#undef RT_HSTU_LOAD
}
#undef RT_BF_ROWS8
#undef RT_BF_ROWS_HI
#undef RT_BF_ROWS4
#undef RT_BF_ROWS1
#undef RT_BF_SINGLE

/* Compute C_tile[m][32] (f32) = A_bf16[0..m, 0..D] @ B_bf16[0..n, 0..D]^T. */
static void rt_hstu_qk_tile_bf16(const uint16_t *A_base, const uint16_t *B_base,
                                 int64_t row_st, int m, int n, int64_t D, float *C_tile) {
    _Alignas(64) uint32_t Bpack[32 * 32];
    if (D <= 0) memset(C_tile, 0, (size_t)m * 32 * sizeof(float));
    for (int64_t d0 = 0; d0 < D; d0 += 64) {
        int dc = D - d0 < 64 ? (int)(D - d0) : 64;
        rt_bf16_pack_b_nr32(B_base + d0, row_st, Bpack, dc, n, true);
        rt_hstu_rows32(A_base + d0, row_st, Bpack, C_tile, 32, m, dc / 2, dc & 1, d0 == 0, true);
    }
}

/* WV accumulates into strided output. W is zero-padded from n through column 31. */
static void rt_hstu_wv_tile_accum_bf16(const uint16_t *W, const uint16_t *V, float *O,
        int64_t v_row_st, int64_t o_row_st, int m, int n, int64_t D, bool zero_init) {
    const int pairs = (n + 1) / 2;
    _Alignas(64) uint32_t pack[16 * 32];
    for (int64_t d = 0; d < D; d += 32) {
        int dc = D - d < 32 ? (int)(D - d) : 32;
        rt_bf16_pack_b_nr32(V + d, v_row_st, pack, n, dc, false);
        if (dc == 32) {
            rt_hstu_rows32(W, 32, pack, O + d, o_row_st, m, pairs, false, zero_init, false);
            continue;
        }
        __mmask16 m0 = dc >= 16 ? 0xffffu : (1u << dc) - 1u;
        __mmask16 m1 = dc > 16 ? (1u << (dc - 16)) - 1u : 0;
        for (int r = 0; r < m; ++r) {
            float *out = O + r * o_row_st + d;
            __m512 lo = zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m0, out);
            __m512 hi = zero_init || !m1 ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m1, out + 16);
            for (int p = 0; p < pairs; ++p) {
                __m512bh v = (__m512bh)_mm512_load_si512(pack + 32*p);
                __m512bh w = RT_BF_PAIR(W + r*32 + 2*p);
                lo = _mm512_dpbf16_ps(lo, w, v);
                if (dc > 16) hi = _mm512_dpbf16_ps(hi, w, (__m512bh)_mm512_load_si512(pack + 32*p + 16));
            }
            _mm512_mask_storeu_ps(out, m0, lo);
            if (dc > 16) _mm512_mask_storeu_ps(out + 16, m1, hi);
        }
    }
}
#undef RT_BF_PAIR

/* Convert f32 tile [rows][32] to bf16 [rows][32], zeroing columns >= cols. */
static inline void rt_hstu_f32_to_bf16_tile32(const float *src, uint16_t *dst, int rows, int cols) {
    for (int r = 0; r < rows; ++r) {
        const float *sr = src + r * 32;
        uint16_t *dr = dst + r * 32;
        __m256i h0 = rt_bf16_cvt16_rne(_mm512_load_ps(sr));
        __m256i h1 = rt_bf16_cvt16_rne(_mm512_load_ps(sr + 16));
        _mm256_storeu_si256((__m256i *)(void *)dr, h0);
        _mm256_storeu_si256((__m256i *)(void *)(dr + 16), h1);
        for (int c = cols; c < 32; ++c) dr[c] = 0u;
    }
}

/* Narrow one f32 row [0..D) into bf16 dst [0..D) using exact RNE. */
static inline void rt_hstu_store_f32_to_bf16_row(const float *src, uint16_t *dst, int64_t D) {
    int64_t d = 0;
    for (; d + 16 <= D; d += 16) {
        _mm256_storeu_si256((__m256i *)(void *)(dst + d), rt_bf16_cvt16_rne(_mm512_loadu_ps(src + d)));
    }
    for (; d < D; ++d) dst[d] = rt_f32_to_bf16(src[d]);
}

#else /* Portable BF16 HSTU tiles. */

#if defined(__SSE2__)
/* Alien-S v128 has no widening unpack. Avoid a scratch expansion for short
 * products and for contiguous x86 WV, where unpack and multiply can fuse in-loop. */
static inline __m128 rt_bf16_widen4(const uint16_t *p) {
    return _mm_castsi128_ps(_mm_unpacklo_epi16(_mm_setzero_si128(), _mm_loadl_epi64((const __m128i *)p)));
}

#endif
#if defined(__SSE2__) || defined(__aarch64__)
/* Let the AArch64 backend form SHLL/SHLL2 directly from contiguous BF16 lanes. */
static inline void rt_bf16_wv_simd(const uint16_t *w, const uint16_t *v, float *out, int64_t vs,
                                   int64_t os, int m, int n, int64_t d, bool zero) {
    for (int r = 0; r < m; ++r) {
        float *y = out + r * os;
        if (zero) memset(y, 0, (size_t)d * sizeof(float));
        for (int j = 0; j < n; ++j) {
            const uint16_t *x = v + j * vs;
#if defined(__SSE2__)
            __m128 scale = _mm_set1_ps(rt_bf16_to_f32(w[r * 32 + j]));
            float *o = y;
            for (; o != y + (d & ~7LL); o += 8, x += 8) {
                __m128i pair = _mm_loadu_si128((const __m128i *)x);
                __m128 lo = _mm_castsi128_ps(_mm_unpacklo_epi16(_mm_setzero_si128(), pair));
                __m128 hi = _mm_castsi128_ps(_mm_unpackhi_epi16(_mm_setzero_si128(), pair));
                _mm_storeu_ps(o, _mm_add_ps(_mm_loadu_ps(o), _mm_mul_ps(scale, lo)));
                _mm_storeu_ps(o + 4, _mm_add_ps(_mm_loadu_ps(o + 4), _mm_mul_ps(scale, hi)));
            }
            if (d & 4) {
                _mm_storeu_ps(o, _mm_add_ps(_mm_loadu_ps(o), _mm_mul_ps(scale, rt_bf16_widen4(x))));
                o += 4; x += 4;
            }
            for (; o != y + d; ++o, ++x) *o += _mm_cvtss_f32(scale) * rt_bf16_to_f32(*x);
#else
            float scale = rt_bf16_to_f32(w[r * 32 + j]);
            for (int64_t i = 0; i < d; ++i) y[i] += scale * rt_bf16_to_f32(x[i]);
#endif
        }
    }
}
#endif

static void rt_hstu_wv_tile_accum_bf16(const uint16_t *W_bf16, const uint16_t *V_base,
                                       float *O_base, int64_t v_row_st, int64_t o_row_st,
                                       int m, int n, int64_t D, bool zero_init) {
#if defined(__SSE2__) || defined(__aarch64__)
    if (D >= 4) { rt_bf16_wv_simd(W_bf16, V_base, O_base, v_row_st, o_row_st, m, n, D, zero_init); return; }
#endif
    _Alignas(16) float vals[32 * 16];
    bf16ffi_as_wv(W_bf16, V_base, O_base, v_row_st, o_row_st, m, n, D, zero_init, vals, sizeof vals);
}

static inline void rt_hstu_f32_to_bf16_tile32(const float *src, uint16_t *dst, int rows, int cols) {
#if defined(__aarch64__)
    for (int r = 0; r < rows; ++r) {
        for (int j = 0; j < cols; ++j) dst[32*r+j] = rt_f32_to_bf16(src[32*r+j]);
        memset(dst + 32*r + cols, 0, (32 - cols) * sizeof(*dst));
    }
#else
    bf16ffi_as_convert((const uint8_t *)src, rows * 128, (uint8_t *)dst, rows * 64, rows, cols, 32);
#endif
}

static inline void rt_hstu_store_f32_to_bf16_row(const float *src, uint16_t *dst, int64_t D) {
#if defined(__aarch64__)
    for (int64_t i = 0; i < D; ++i) dst[i] = rt_f32_to_bf16(src[i]);
#else
    bf16ffi_as_convert((const uint8_t *)src, D * 4, (uint8_t *)dst, D * 2, 1, D, D);
#endif
}

#endif /* RT_CPU_HAS_AVX512_BF16 */

static void rt_hstu_qk_tile_causal_bf16(const uint16_t *A_base, const uint16_t *B_base,
                                        int64_t row_st, int m, int n, int64_t diag, int64_t D,
                                        float *C_tile) {
#if RT_CPU_HAS_AVX512_BF16
    /* vdpbf16ps does not raise FP exceptions, and callers mask out j >= diag + r. */
    (void)diag;
    rt_hstu_qk_tile_bf16(A_base, B_base, row_st, m, n, D, C_tile);
#else
#if defined(__SSE2__) || defined(__aarch64__)
#if defined(__SSE2__)
    if (m < 8 || n < 8)
#endif
    {
        for (int r = 0; r < m; ++r) {
            int j = 0;
            for (; j < n && j - r < diag; ++j) {
                const uint16_t *a = A_base + r * row_st, *b = B_base + j * row_st;
                float sum = 0;
                int64_t i = 0;
#if defined(__SSE2__)
                for (; i + 4 <= D; i += 4) {
                    float lanes[4];
                    _mm_storeu_ps(lanes, _mm_mul_ps(rt_bf16_widen4(a + i), rt_bf16_widen4(b + i)));
                    for (int s = 0; s < 4; ++s) sum += lanes[s];
                }
#endif
                for (; i < D; ++i) sum += rt_bf16_to_f32(a[i]) * rt_bf16_to_f32(b[i]);
                C_tile[r * 32 + j] = sum;
            }
            memset(C_tile + r * 32 + j, 0, (32 - j) * sizeof(float));
        }
        return;
    }
#endif
    _Alignas(16) uint8_t keys[2048];
    bf16ffi_as_qk(A_base, B_base, C_tile, row_st, m, n, D, diag, keys, sizeof keys);
#endif
}

/* Validates row-strided byte bounds and invokes the SWAR freestanding BF16 non-finite scanner. */
static bool rt_hstu_bf16_rhs_nonfinite_leaf(const uint16_t *rhs, int64_t stride, int rows, int64_t d_rem) {
    int64_t bytes = bf16ffi_as_span(stride, rows, d_rem);
    if (!rhs || bytes < 0) return true;
    return bf16ffi_as_hstu_rhs_nonfinite((const uint8_t *)rhs, bytes, stride, rows, d_rem) != 0;
}

/* Only diagonal causal tiles need an explicit mask for non-finite RHS values.
 * Scans full 32-element vectors with AVX-512BW when available, delegating any <32 tail
 * (and non-AVX-512BW builds) to the SWAR freestanding Alien-S leaf. */
static inline bool rt_hstu_bf16_rhs_nonfinite(const uint16_t *rhs, int64_t stride, int rows, int64_t d) {
    if (rows <= 0 || d <= 0) return false;
#if defined(__AVX512F__) && defined(__AVX512BW__)
    if (!rhs) return true;
    const __m512i exponent = _mm512_set1_epi16(0x7f80);
    const int64_t d32 = d & ~31LL;
    if (d32 > 0) {
        for (int r = 0; r < rows; ++r) {
            const uint16_t *row = rhs + (int64_t)r * stride;
            for (int64_t j = 0; j < d32; j += 32) {
                __m512i bits = _mm512_loadu_si512((const void *)(row + j));
                if (_mm512_cmpeq_epi16_mask(_mm512_and_si512(bits, exponent), exponent)) return true;
            }
        }
    }
    if (d32 >= d) return false;
    return rt_hstu_bf16_rhs_nonfinite_leaf(rhs + d32, stride, rows, d - d32);
#else
    return rt_hstu_bf16_rhs_nonfinite_leaf(rhs, stride, rows, d);
#endif
}

/* Accumulate a clipped causal range. An odd K must supply a zero high
 * partner, not the next weight outside the clipped range. */
static void rt_hstu_wv_range_bf16(const uint16_t *w, const uint16_t *rhs, float *out,
                                  int64_t rhs_stride, int64_t out_stride, int m, int n, int64_t d,
                                  bool zero_init) {
    if (m <= 0) return;
    if ((n & 1) == 0) {
        rt_hstu_wv_tile_accum_bf16(w, rhs, out, rhs_stride, out_stride, m, n, d, zero_init);
        return;
    }
    uint16_t allowed[32 * 32];
    for (int r = 0; r < m; ++r) {
        memcpy(allowed + (int64_t)r * 32, w + (int64_t)r * 32, (size_t)n * sizeof(*allowed));
        allowed[(int64_t)r * 32 + n] = 0;
    }
    rt_hstu_wv_tile_accum_bf16(allowed, rhs, out, rhs_stride, out_stride, m, n, d, zero_init);
}

/* Transpose bf16 tile [rows][32] into [cols][32], zero-padding r in [rows, 32). */
static inline __attribute__((always_inline)) void rt_hstu_transpose_blocks(const uint16_t *src, uint16_t *dst, int rows, int cols) {
#if defined(__SSE2__)
    const int full = cols & ~7;
    if (full > 0) {
        for (int r0 = 0; r0 < 32; r0 += 8) {
            for (int c0 = 0; c0 < full; c0 += 8) {
#define RT_BF_ROW(i) ((r0 + (i) < rows) ? _mm_loadu_si128((const __m128i *)(const void *) \
                    (src + (r0 + (i)) * 32 + c0)) : _mm_setzero_si128())
                __m128i a0 = RT_BF_ROW(0), a1 = RT_BF_ROW(1), a2 = RT_BF_ROW(2), a3 = RT_BF_ROW(3);
                __m128i a4 = RT_BF_ROW(4), a5 = RT_BF_ROW(5), a6 = RT_BF_ROW(6), a7 = RT_BF_ROW(7);
#undef RT_BF_ROW
                __m128i t0 = _mm_unpacklo_epi16(a0, a1), t1 = _mm_unpackhi_epi16(a0, a1);
                __m128i t2 = _mm_unpacklo_epi16(a2, a3), t3 = _mm_unpackhi_epi16(a2, a3);
                __m128i t4 = _mm_unpacklo_epi16(a4, a5), t5 = _mm_unpackhi_epi16(a4, a5);
                __m128i t6 = _mm_unpacklo_epi16(a6, a7), t7 = _mm_unpackhi_epi16(a6, a7);
                __m128i u0 = _mm_unpacklo_epi32(t0, t2), u1 = _mm_unpackhi_epi32(t0, t2);
                __m128i u2 = _mm_unpacklo_epi32(t1, t3), u3 = _mm_unpackhi_epi32(t1, t3);
                __m128i u4 = _mm_unpacklo_epi32(t4, t6), u5 = _mm_unpackhi_epi32(t4, t6);
                __m128i u6 = _mm_unpacklo_epi32(t5, t7), u7 = _mm_unpackhi_epi32(t5, t7);
#define RT_BF_OUT(i, x, y) \
    _mm_storeu_si128((__m128i *)(dst + (c0 + (i)) * 32 + r0), _mm_unpacklo_epi64(x, y)); \
    _mm_storeu_si128((__m128i *)(dst + (c0 + (i) + 1) * 32 + r0), _mm_unpackhi_epi64(x, y))
                RT_BF_OUT(0, u0, u4); RT_BF_OUT(2, u1, u5); RT_BF_OUT(4, u2, u6); RT_BF_OUT(6, u3, u7);
#undef RT_BF_OUT
            }
        }
        if (cols == full) return;
        src += full;
        dst += full * 32;
        cols -= full;
    }
#endif
    bf16ffi_as_transpose(src, dst, rows, cols);
}

static inline void rt_hstu_transpose_bf16_tile32(const uint16_t *src, uint16_t *dst, int rows, int cols) {
#if defined(__SSE2__) || defined(__aarch64__)
#if defined(__SSE2__)
    if (cols < 8)
#endif
    {
        for (int c = 0; c < cols; ++c) {
            uint16_t *drow = dst + c * 32;
            if (rows == 32) {
                for (int r = 0; r < 32; ++r) drow[r] = src[r * 32 + c];
            } else {
                for (int r = 0; r < rows; ++r) drow[r] = src[r * 32 + c];
                for (int r = rows; r < 32; ++r) drow[r] = 0;
            }
        }
        return;
    }
#endif
    if (rows == 32 && cols == 32) rt_hstu_transpose_blocks(src, dst, 32, 32);
    else rt_hstu_transpose_blocks(src, dst, rows, cols);
}

/* -------------------------------------------------------------------------
 * Packed BF16 inference GEMM/GEMV over CPU_WPACK bf16 weights (see rt_gemm.h).
 *
 * Layout: ceil(N / 32) panels; panel p holds, for every k pair kk in [0, ceil(K / 2)), 32
 * columns of (w[n][2kk], w[n][2kk + 1]) bf16 pairs (128 bytes), so one vdpbf16ps lane j
 * accumulates column 32p + j from a broadcast activation pair. Weights round once to bf16
 * with rt_f32_to_bf16 (RNE, NaN quieted); odd K and missing columns are zero-padded.
 * Activations round to bf16 per call with hardware RNE (vcvtneps2bf16), and every output
 * accumulates in fp32 over ascending k pairs on one worker, so results are independent of
 * the thread count. Decode (M <= 12) streams each panel once; prefill blocks K in 1024-pair
 * chunks (K = 2048) so the panel chunk stays L2-resident across all 12-row strips of A.
 * ------------------------------------------------------------------------- */

#define RT_WPB_NR 32
_Static_assert(RT_WPB_NR == 32, "RT_WPB_NR pinned to W9A leaves");

/* Optional fused epilogue of a packed product: runs on the worker owning [c0, c1) after its
 * last K chunk while cache-hot; GEMM_EPI (rt_cpu_fused_ops.h) keeps exact unfused add/act bits. */
typedef void (*RtWpEpiFn)(const void *ctx, int64_t m, int64_t c0, int64_t c1);

/* Advises page-aligned interior (>= 4 MiB) for MADV_HUGEPAGE (placement-only THP hint on Genoa). */
#define RT_WP_HUGE_MIN_BYTES ((size_t)4 << 20)
_Static_assert(RT_WP_HUGE_MIN_BYTES == 4194304u, "RT_WP_HUGE_MIN_BYTES pinned to W9A leaves");
static void rt_wp_hugepage_hint(void *p, size_t bytes) {
    size_t pg = 4096u;
#if defined(__linux__) && defined(MADV_HUGEPAGE)
    static _Atomic size_t cached_pg = 0;
    pg = atomic_load_explicit(&cached_pg, memory_order_relaxed);
    if (pg == 0) {
        long r = sysconf(_SC_PAGESIZE);
        pg = (r > 0 && (size_t)r <= RT_WP_HUGE_MIN_BYTES) ? (size_t)r : 4096u;
        atomic_store_explicit(&cached_pg, pg, memory_order_relaxed);
    }
#endif
    RtBf16Range sp = {0, 0};
    if (bf16ffi_as_hugepage_span((int64_t)(uintptr_t)p, (int64_t)bytes, (int64_t)pg,
                                 (uint8_t *)&sp, (int64_t)sizeof(sp)) == 1) {
#if defined(__linux__) && defined(MADV_HUGEPAGE)
        (void)madvise((void *)(uintptr_t)sp.r0, (size_t)sp.r1, MADV_HUGEPAGE);
#endif
    }
}

/* Per-thread grow-only scratch for packed-kernel activation staging (bf16 rows, int8 rows and
 * their scales): inference steps reuse one buffer per calling thread instead of mapping and
 * faulting fresh pages on every GEMM. A thread-exit destructor frees it. */
typedef struct { void *ptr; size_t cap; } RtWpScratch;
static pthread_key_t rt_wp_scratch_key;
static pthread_once_t rt_wp_scratch_once = PTHREAD_ONCE_INIT;

static void rt_wp_scratch_free(void *p) {
    RtWpScratch *s = (RtWpScratch *)p;
    if (s) free(s->ptr);
    free(s);
}

static void rt_wp_scratch_init(void) {
    (void)pthread_key_create(&rt_wp_scratch_key, rt_wp_scratch_free);
}

/* Returns at least bytes of 64-byte aligned scratch owned by the calling thread, or NULL. */
static inline void *rt_wp_scratch(size_t bytes) {
    pthread_once(&rt_wp_scratch_once, rt_wp_scratch_init);
    RtWpScratch *s = (RtWpScratch *)pthread_getspecific(rt_wp_scratch_key);
    if (!s) {
        s = (RtWpScratch *)calloc(1, sizeof(*s));
        if (!s) return NULL;
        if (pthread_setspecific(rt_wp_scratch_key, s) != 0) { free(s); return NULL; }
    }
    if (bytes == 0) bytes = 1;
    if (bytes <= s->cap) return s->ptr;
    size_t cap = (size_t)bf16ffi_as_scratch_grow_cap((int64_t)bytes);
    if (cap == 0) return NULL;
    void *p = NULL;
    if (posix_memalign(&p, 64, cap) != 0 || !p) return NULL;
    free(s->ptr);
    s->ptr = p;
    s->cap = cap;
    return p;
}

/* ceil(n / d) for n >= 0 without the n + d - 1 overflow. */
static inline int64_t rt_wp_ceil(int64_t n, int64_t d) { return n <= 0 ? 0 : (n - 1) / d + 1; }

static inline int64_t rt_wpb_panels(int64_t n) { return rt_wp_ceil(n, RT_WPB_NR); }

/* Both packed plans cap bandwidth-bound decode (M <= 4) at 1 worker per 256 KiB of weights. */
#define RT_WP_DECODE_BYTES 262144.0

/* Bytes of a bf16 pack: panels x ceil(K / 2) pairs x 32 columns x 4 bytes. */
static bool rt_wpack_bf16_bytes(int64_t n, int64_t k, int64_t *out) {
    return out && bf16ffi_as_wpack_bf16_bytes(n, k, (uint8_t *)out, (int64_t)sizeof(*out)) == 1;
}

/* True when this build and this CPU can run the packed bf16 kernels. */
static bool rt_wpack_bf16_supported(void) {
#if RT_CPU_HAS_AVX512_BF16 && (defined(__GNUC__) || defined(__clang__))
    static int cached = -1;
    int v = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (v < 0) {
        __builtin_cpu_init();
        v = __builtin_cpu_supports("avx512f") && __builtin_cpu_supports("avx512bf16") ? 1 : 0;
        __atomic_store_n(&cached, v, __ATOMIC_RELAXED);
    }
    return v == 1;
#else
    return false;
#endif
}

typedef struct {
    const float *src;
    uint16_t *dst;
    int64_t n, k, bytes;
} RtWpbPackJob;

/* Packs panels [p0, p1) of the [N, K] f32 weight into pair-interleaved bf16. */
static void rt_wpb_pack_task(void *ctx, int tid, int nt) {
    const RtWpbPackJob *j = (const RtWpbPackJob *)ctx;
    int64_t np = rt_wpb_panels(j->n);
    RtBf16Range pr = {0, 0};
    if (bf16ffi_as_work_range(np, tid, nt, (uint8_t *)&pr, (int64_t)sizeof(pr)) != 0) return;
    bf16ffi_as_pack((const uint8_t *)j->src, j->n * j->k * 4, (uint8_t *)j->dst, j->bytes,
                     j->n, j->k, pr.r0, pr.r1);
}

/* Builds a bf16 pack of src into dst; false when the CPU lacks AVX-512_BF16. */
static bool rt_wpack_build_bf16(RtState *st, const float *src, uint8_t *dst, int64_t n, int64_t k) {
    if (!rt_wpack_bf16_supported()) return false;
    int64_t bytes = 0;
    if (!rt_wpack_bf16_bytes(n, k, &bytes) || k <= 0 || n > INT64_MAX / 4 / k) return false;
    rt_wp_hugepage_hint(dst, (size_t)bytes);
    RtWpbPackJob j = { src, (uint16_t *)(void *)dst, n, k, bytes };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wpb_pack_task, &j);
    else rt_wpb_pack_task(&j, 0, 1);
    return true;
}

#if defined(__AVX512F__)

/* Packed-weight GEMM for f32 packs (FMA) and bf16 packs (vdpbf16ps). Both read A in 4-byte K steps (one float
 * or one bf16 pair) and weight panels of 32 columns (128 bytes) per K step, so they share the register blocks
 * and the driver below. RT_WPF_* and RT_WPB_* give each format its element type T, panel elements per K step
 * (ROW) and per vector (HALF), prefetch distance (AHEAD), K steps left without prefetch (TAIL), prefetch mask
 * of the 32-column block (PF32), and vector operations. SET1 takes K unparenthesized: the sum order of the A
 * index keeps the f32 kernels' previous instruction stream. */
#define RT_WPF_T float
#define RT_WPF_ROW 32
#define RT_WPF_HALF 16
#define RT_WPF_AHEAD 8
#define RT_WPF_TAIL 16
#define RT_WPF_PF32 3
#define RT_WPF_VEC __m512
#define RT_WPF_LOAD(W, LO, HI) \
    const float *p##LO = W; \
    __m512 w##LO = _mm512_loadu_ps(p##LO), w##HI = _mm512_loadu_ps(p##LO + 16);
#define RT_WPF_SET1(K) _mm512_set1_ps(a[r * lda + K])
#define RT_WPF_MADD(ACC, A, W) _mm512_fmadd_ps(A, W, ACC)

#define RT_WPB_T uint16_t
#define RT_WPB_ROW 64
#define RT_WPB_HALF 32
#define RT_WPB_AHEAD 6
#define RT_WPB_TAIL 8
#define RT_WPB_PF32 1
#define RT_WPB_VEC __m512bh
#define RT_WPB_LOAD(W, LO, HI) \
    __m512bh w##LO = (__m512bh)_mm512_loadu_si512((const void *)(W)); \
    __m512bh w##HI = (__m512bh)_mm512_loadu_si512((const void *)((W) + 32));
#define RT_WPB_SET1(K) (__m512bh)_mm512_set1_epi32((int)rt_bf16_load_pair_u32(a + r * lda + 2 * (K)))
#define RT_WPB_MADD(ACC, A, W) _mm512_dpbf16_ps(ACC, A, W)

/* Each packed panel supplies two 16-lane vectors per K step. Load all panels
 * before broadcasting A once per row, including in the non-prefetched tail. */
#define RT_WP_PREFETCH(X, W) \
    _mm_prefetch((const char *)(W + (kk + X##_AHEAD) * X##_ROW), _MM_HINT_T0); \
    _mm_prefetch((const char *)(W + (kk + X##_AHEAD) * X##_ROW + X##_HALF), _MM_HINT_T0);
#define RT_WP_DOT(X, LO, HI) \
    acc##LO[r] = X##_MADD(acc##LO[r], av, w##LO); \
    acc##HI[r] = X##_MADD(acc##HI[r], av, w##HI);
#define RT_WP_BROADCAST(X, K) \
    X##_VEC av = X##_SET1(K);
/* Clang hoists the 12 broadcasts of the largest block above its updates and then spills most accumulators. The empty
 * asm keeps the updates of each row together, so that everything stays in registers. */
#if defined(__clang__)
#define RT_WP_KEEP_ROW(MR) if (MR == 12) __asm__ volatile("" : "+v"(acc0[r]), "+v"(acc1[r]));
#else
#define RT_WP_KEEP_ROW(MR)
#endif
#define RT_WP_STEP32(X, MR, K) \
    X##_LOAD(wa + (K) * X##_ROW, 0, 1) \
    _Pragma("GCC unroll 16") for (int r = 0; r < MR; ++r) { \
        RT_WP_BROADCAST(X, K) \
        RT_WP_DOT(X, 0, 1) \
        RT_WP_KEEP_ROW(MR) \
    }
#define RT_WP_STEP64(X, MR, K) \
    const X##_T *wau = wa + (K) * X##_ROW; \
    const X##_T *wbu = wb + (K) * X##_ROW; \
    X##_LOAD(wau, 0, 1) X##_LOAD(wbu, 2, 3) \
    _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { \
        RT_WP_BROADCAST(X, K) \
        RT_WP_DOT(X, 0, 1) RT_WP_DOT(X, 2, 3) \
    }
#define RT_WP_STEP96(X, MR, K) \
    const X##_T *wau = wa + (K) * X##_ROW; \
    const X##_T *wbu = wb + (K) * X##_ROW; \
    const X##_T *wcu = wc + (K) * X##_ROW; \
    X##_LOAD(wau, 0, 1) X##_LOAD(wbu, 2, 3) X##_LOAD(wcu, 4, 5) \
    _Pragma("GCC unroll 4") for (int r = 0; r < MR; ++r) { \
        RT_WP_BROADCAST(X, K) \
        RT_WP_DOT(X, 0, 1) RT_WP_DOT(X, 2, 3) RT_WP_DOT(X, 4, 5) \
    }
#define RT_WP_K_LOOP(X, MR, STEP, PREFETCH) \
    int64_t kk = 0; \
    int64_t kmain = kc > X##_TAIL ? kc - X##_TAIL : 0; \
    for (; kk + 2 <= kmain; kk += 2) { \
        PREFETCH \
        _Pragma("GCC unroll 2") for (int u = 0; u < 2; ++u) { STEP(X, MR, kk + u) } \
    } \
    for (; kk < kc; ++kk) { STEP(X, MR, kk) }

/* MR x 32 is also the masked N tail. Do not form a high-half pointer when m1 is empty. */
#define RT_WP_UKR(X, F, MR) \
    static void F##_ukr_##MR(const X##_T * restrict a, int64_t lda, \
                             const X##_T * restrict wa, float * restrict c, \
                             int64_t ldc, int64_t kc, bool first, __mmask16 m0, __mmask16 m1) { \
        __m512 acc0[MR], acc1[MR]; \
        _Pragma("GCC unroll 16") for (int r = 0; r < MR; ++r) { \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m0, c + r * ldc); \
            acc1[r] = (first || !m1) ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(m1, c + r * ldc + 16); \
        } \
        RT_WP_K_LOOP(X, MR, RT_WP_STEP32, if ((kk & X##_PF32) == 0) { RT_WP_PREFETCH(X, wa) }) \
        _Pragma("GCC unroll 16") for (int r = 0; r < MR; ++r) { \
            _mm512_mask_storeu_ps(c + r * ldc, m0, acc0[r]); \
            if (m1) _mm512_mask_storeu_ps(c + r * ldc + 16, m1, acc1[r]); \
        } \
    }

/* Full panels only: each accumulator holds 16 consecutive columns. */
#define RT_WP_INIT(I) acc##I[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + I * 16);
#define RT_WP_STORE(I) _mm512_storeu_ps(c + r * ldc + I * 16, acc##I[r]);
#define RT_WP_COLS64(OP) OP(0) OP(1) OP(2) OP(3)
#define RT_WP_COLS96(OP) RT_WP_COLS64(OP) OP(4) OP(5)

/* MR x 64 microkernel pairing two adjacent full 32-column panels (wa, wb): keeps 24 ZMM
 * accumulators at MR = 6 (<= 8-way L1d associativity), halves activation broadcasts vs 12x32,
 * and preserves the exact ascending-K sequence per output element. */
#define RT_WP_UKR64(X, F, MR) \
    static void F##_ukr64_##MR(const X##_T * restrict a, int64_t lda, \
                               const X##_T * restrict wa, const X##_T * restrict wb, \
                               float * restrict c, int64_t ldc, int64_t kc, bool first) { \
        __m512 acc0[MR], acc1[MR], acc2[MR], acc3[MR]; \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { RT_WP_COLS64(RT_WP_INIT) } \
        RT_WP_K_LOOP(X, MR, RT_WP_STEP64, RT_WP_PREFETCH(X, wa) RT_WP_PREFETCH(X, wb)) \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) { RT_WP_COLS64(RT_WP_STORE) } \
    }

/* Kernel tables by row count. */
#define RT_WP_TABLES(X, F, MR32) \
    typedef void (*F##_ukr_fn)(const X##_T *, int64_t, const X##_T *, float *, int64_t, int64_t, bool, \
                               __mmask16, __mmask16); \
    typedef void (*F##_ukr64_fn)(const X##_T *, int64_t, const X##_T *, const X##_T *, float *, int64_t, \
                                 int64_t, bool); \
    static const F##_ukr_fn F##_ukrs[MR32 + 1] = {NULL, RT_WP_NAMES##MR32(F)}; \
    static const F##_ukr64_fn F##_ukrs64[7] = {NULL, F##_ukr64_1, F##_ukr64_2, F##_ukr64_3, F##_ukr64_4, \
                                               F##_ukr64_5, F##_ukr64_6}
#define RT_WP_NAMES8(F) F##_ukr_1, F##_ukr_2, F##_ukr_3, F##_ukr_4, F##_ukr_5, F##_ukr_6, F##_ukr_7, F##_ukr_8
#define RT_WP_NAMES12(F) RT_WP_NAMES8(F), F##_ukr_9, F##_ukr_10, F##_ukr_11, F##_ukr_12

RT_WP_UKR(RT_WPF, rt_wp_f32, 1) RT_WP_UKR(RT_WPF, rt_wp_f32, 2)
RT_WP_UKR(RT_WPF, rt_wp_f32, 3) RT_WP_UKR(RT_WPF, rt_wp_f32, 4)
RT_WP_UKR(RT_WPF, rt_wp_f32, 5) RT_WP_UKR(RT_WPF, rt_wp_f32, 6)
RT_WP_UKR(RT_WPF, rt_wp_f32, 7) RT_WP_UKR(RT_WPF, rt_wp_f32, 8)
RT_WP_UKR64(RT_WPF, rt_wp_f32, 1) RT_WP_UKR64(RT_WPF, rt_wp_f32, 2) RT_WP_UKR64(RT_WPF, rt_wp_f32, 3)
RT_WP_UKR64(RT_WPF, rt_wp_f32, 4) RT_WP_UKR64(RT_WPF, rt_wp_f32, 5) RT_WP_UKR64(RT_WPF, rt_wp_f32, 6)
RT_WP_TABLES(RT_WPF, rt_wp_f32, 8);

#if RT_CPU_HAS_AVX512_BF16
RT_WP_UKR(RT_WPB, rt_wpb, 1) RT_WP_UKR(RT_WPB, rt_wpb, 2) RT_WP_UKR(RT_WPB, rt_wpb, 3)
RT_WP_UKR(RT_WPB, rt_wpb, 4) RT_WP_UKR(RT_WPB, rt_wpb, 5) RT_WP_UKR(RT_WPB, rt_wpb, 6)
RT_WP_UKR(RT_WPB, rt_wpb, 7) RT_WP_UKR(RT_WPB, rt_wpb, 8) RT_WP_UKR(RT_WPB, rt_wpb, 9)
RT_WP_UKR(RT_WPB, rt_wpb, 10) RT_WP_UKR(RT_WPB, rt_wpb, 11) RT_WP_UKR(RT_WPB, rt_wpb, 12)
RT_WP_UKR64(RT_WPB, rt_wpb, 1) RT_WP_UKR64(RT_WPB, rt_wpb, 2) RT_WP_UKR64(RT_WPB, rt_wpb, 3)
RT_WP_UKR64(RT_WPB, rt_wpb, 4) RT_WP_UKR64(RT_WPB, rt_wpb, 5) RT_WP_UKR64(RT_WPB, rt_wpb, 6)
RT_WP_TABLES(RT_WPB, rt_wpb, 12);

/* 4 x 96 bf16 microkernel pairing three adjacent full 32-column panels (wa, wb, wc) for B=4
 * continuous-batch decode: fills 24 ZMM accumulators (6 weight loads + 4 A broadcasts = 10 loads
 * per 24 vdpbf16ps, matching 6x64 arithmetic intensity at M=4). */
static void rt_wpb_ukr96_4(const uint16_t * restrict a, int64_t lda,
                           const uint16_t * restrict wa, const uint16_t * restrict wb,
                           const uint16_t * restrict wc, float * restrict c, int64_t ldc,
                           int64_t kc, bool first) {
    __m512 acc0[4], acc1[4], acc2[4], acc3[4], acc4[4], acc5[4];
    _Pragma("GCC unroll 4") for (int r = 0; r < 4; ++r) { RT_WP_COLS96(RT_WP_INIT) }
    RT_WP_K_LOOP(RT_WPB, 4, RT_WP_STEP96,
                 RT_WP_PREFETCH(RT_WPB, wa) RT_WP_PREFETCH(RT_WPB, wb) RT_WP_PREFETCH(RT_WPB, wc))
    _Pragma("GCC unroll 4") for (int r = 0; r < 4; ++r) { RT_WP_COLS96(RT_WP_STORE) }
}
#endif
#undef RT_WP_NAMES12
#undef RT_WP_NAMES8
#undef RT_WP_TABLES
#undef RT_WP_COLS96
#undef RT_WP_COLS64
#undef RT_WP_STORE
#undef RT_WP_INIT
#undef RT_WP_UKR64
#undef RT_WP_UKR
#undef RT_WP_K_LOOP
#undef RT_WP_STEP96
#undef RT_WP_STEP64
#undef RT_WP_STEP32
#undef RT_WP_KEEP_ROW
#undef RT_WP_BROADCAST
#undef RT_WP_DOT
#undef RT_WP_PREFETCH

typedef struct {
    const uint8_t *a, *wp; /* A rows of plan.kp 4-byte K steps, and the pack */
    float *c;
    int64_t m, n;
    RtWpPlan plan;
    RtWpEpiFn epi;
    const void *epi_ctx;
    _Atomic int64_t next; /* first unclaimed panel when plan.chunk > 0 */
} RtWpGemm;

/* One kernel call: rows of A over kc K steps against 1, 2 or 3 panels pstride bytes apart. m0 and m1 mask the
 * columns of a single panel. */
typedef void (*RtWpBlockFn)(int64_t rows, int panels, const uint8_t *a, int64_t kp, const uint8_t *w, size_t pstride,
                            float *c, int64_t n, int64_t kc, bool first, __mmask16 m0, __mmask16 m1);

/* Computes 1, 2 or 3 panels from panel p over K steps [k0, k0 + kc) for every row strip, then runs the epilogue hook
 * on their columns once the last K chunk is stored. Rereads g instead of keeping copies in the worker's frame. */
static inline __attribute__((always_inline)) void rt_wp_strips(const RtWpGemm *g, int64_t p, int panels, int64_t k0,
                                                               int64_t kc, RtWpBlockFn block) {
    const int64_t c0 = p * RT_WPB_NR;
    for (int64_t s = 1, r0 = 0, r1; r0 < g->m; ++s, r0 = r1) {
        const int64_t strips = panels == 3 ? 1 : panels == 2 ? g->plan.strips64 : g->plan.strips32, left = g->n - c0;
        const uint32_t mask = left < RT_WPB_NR ? (1u << left) - 1u : 0xFFFFFFFFu;
        r1 = s == strips ? g->m : g->m * s / strips;
        block(r1 - r0, panels, g->a + (r0 * g->plan.kp + k0) * 4, g->plan.kp,
              g->wp + (size_t)(p * g->plan.kp + k0) * 128u, (size_t)g->plan.kp * 128u, g->c + r0 * g->n + c0, g->n, kc,
              k0 == 0, (__mmask16)mask, (__mmask16)(mask >> 16));
    }
    if (g->epi && k0 + kc >= g->plan.kp)
        g->epi(g->epi_ctx, g->m, c0, g->n - c0 < panels * RT_WPB_NR ? g->n : c0 + panels * RT_WPB_NR);
}

/* Covers panels [p0, p1) with blocks of three (M = 4 bf16) or two full panels, then single ones. */
static inline __attribute__((always_inline)) void rt_wp_range_kc(const RtWpGemm *g, int64_t p0, int64_t p1, int64_t k0,
        int64_t kc, void (*strips)(const RtWpGemm *, int64_t, int, int64_t, int64_t), bool has96) {
    for (int64_t p = p0, full = g->n / RT_WPB_NR < p1 ? g->n / RT_WPB_NR : p1; p < p1;) {
        const int panels = has96 && g->m == 4 && p + 2 < full ? 3 : p + 1 < full ? 2 : 1;
        strips(g, p, panels, k0, kc);
        p += panels;
    }
}

/* Decode-sized products (M <= 12, one K chunk, chunk > 0) claim panel chunks from a shared counter.
 * Larger products keep one contiguous panel range per worker, K blocked in kc-step chunks. */
static inline __attribute__((always_inline)) void rt_wp_gemm_worker(RtWpGemm *g, int tid, int nt,
        void (*range)(const RtWpGemm *, int64_t, int64_t, int64_t, int64_t)) {
    const RtWpPlan *pl = &g->plan;
    if (pl->chunk > 0) {
        for (;;) {
            int64_t p0 = atomic_fetch_add_explicit(&g->next, pl->chunk, memory_order_relaxed);
            if (p0 >= pl->np) return;
            range(g, p0, pl->np - p0 < pl->chunk ? pl->np : p0 + pl->chunk, 0, pl->kp);
        }
    }
    RtBf16Range pr = {0, pl->np};
    if (nt > 1 && bf16ffi_as_wpb_worker_range(pl->np, tid, nt, (uint8_t *)&pr, (int64_t)sizeof(pr)) != 0) return;
    for (int64_t k0 = 0; k0 < pl->kp; k0 += pl->kc)
        range(g, pr.r0, pr.r1, k0, pl->kp - k0 < pl->kc ? pl->kp - k0 : pl->kc);
}

static inline void rt_wp_f32_block(int64_t rows, int panels, const uint8_t *a, int64_t kp, const uint8_t *w,
                                   size_t pstride, float *c, int64_t n, int64_t kc, bool first,
                                   __mmask16 m0, __mmask16 m1) {
    const float *at = (const float *)(const void *)a, *wt = (const float *)(const void *)w;
    if (panels == 2) rt_wp_f32_ukrs64[rows](at, kp, wt, wt + pstride / sizeof(*wt), c, n, kc, first);
    else rt_wp_f32_ukrs[rows](at, kp, wt, c, n, kc, first, m0, m1);
}

static RT_NOINLINE void rt_wp_f32_strips(const RtWpGemm *g, int64_t p, int panels, int64_t k0, int64_t kc) {
    rt_wp_strips(g, p, panels, k0, kc, rt_wp_f32_block);
}

static inline void rt_wp_f32_range(const RtWpGemm *g, int64_t p0, int64_t p1, int64_t k0, int64_t kc) {
    rt_wp_range_kc(g, p0, p1, k0, kc, rt_wp_f32_strips, false);
}

RT_MAYBE_UNUSED static void rt_wp_f32_task(void *ctx, int tid, int nt) {
    rt_wp_gemm_worker((RtWpGemm *)ctx, tid, nt, rt_wp_f32_range);
}
#endif

#if RT_CPU_HAS_AVX512_BF16
typedef struct {
    RtWpGemm g;
    const float *a32;
    uint16_t *abf;
    int64_t k;
    RtBf16Barrier bar; /* one-shot: every row of abf is converted */
} RtWpbGemm;

static inline void rt_wpb_block(int64_t rows, int panels, const uint8_t *a, int64_t kp, const uint8_t *w,
                                size_t pstride, float *c, int64_t n, int64_t kc, bool first,
                                __mmask16 m0, __mmask16 m1) {
    const uint16_t *at = (const uint16_t *)(const void *)a, *wt = (const uint16_t *)(const void *)w;
    const size_t ps = pstride / sizeof(*wt);
    if (panels == 3) rt_wpb_ukr96_4(at, 2 * kp, wt, wt + ps, wt + 2 * ps, c, n, kc, first);
    else if (panels == 2) rt_wpb_ukrs64[rows](at, 2 * kp, wt, wt + ps, c, n, kc, first);
    else rt_wpb_ukrs[rows](at, 2 * kp, wt, c, n, kc, first, m0, m1);
}

static RT_NOINLINE void rt_wpb_strips(const RtWpGemm *g, int64_t p, int panels, int64_t k0, int64_t kc) {
    rt_wp_strips(g, p, panels, k0, kc, rt_wpb_block);
}

static inline void rt_wpb_range(const RtWpGemm *g, int64_t p0, int64_t p1, int64_t k0, int64_t kc) {
    rt_wp_range_kc(g, p0, p1, k0, kc, rt_wpb_strips, true);
}

static void rt_wpb_gemm_task(void *ctx, int tid, int nt) { rt_wp_gemm_worker((RtWpGemm *)ctx, tid, nt, rt_wpb_range); }

/* Rounds rows [r0, r1) of A to bf16 pairs (zero pad at odd K). */
static void rt_wpb_cvt_rows(const RtWpbGemm *g, int64_t r0, int64_t r1) {
    const int64_t k2 = 2 * g->g.plan.kp;
    for (int64_t r = r0; r < r1; ++r) {
        const float *src = g->a32 + r * g->k;
        uint16_t *dst = g->abf + r * k2;
        int64_t j = 0;
        for (; j + 16 <= g->k; j += 16)
            _mm256_storeu_si256((__m256i *)(void *)(dst + j), (__m256i)_mm512_cvtneps_pbh(_mm512_loadu_ps(src + j)));
        if (j < g->k) {
            /* Whole pairs, so the masked store needs only AVX-512F. Lanes past K convert to the zero pad. */
            const __mmask16 mk = (__mmask16)((1u << (g->k - j)) - 1u);
            const __mmask16 pairs = (__mmask16)((1u << ((k2 - j) >> 1)) - 1u);
            _mm512_mask_storeu_epi32(dst + j, pairs, _mm512_castsi256_si512(
                (__m256i)_mm512_cvtneps_pbh(_mm512_maskz_loadu_ps(mk, src + j))));
        }
    }
}

/* Converts this worker's rows of A, waits for the others, then joins the packed product. */
static void rt_wpb_cvt_gemm_task(void *ctx, int tid, int nt) {
    RtWpbGemm *g = (RtWpbGemm *)ctx;
    RtBf16Range rr = {0, 0};
    if (bf16ffi_as_work_range(g->g.m, tid, nt, (uint8_t *)&rr, (int64_t)sizeof(rr)) == 0)
        rt_wpb_cvt_rows(g, rr.r0, rr.r1);
    rt_bf16_barrier_wait(&g->bar, nt);
    rt_wpb_gemm_task(&g->g, tid, nt);
}
#endif

/* C[M, N] = bf16(A)[M, K] @ W^T over a bf16 pack, then epi (when set) on each finished column
 * block; false (C untouched) when the kernels or the activation scratch are unavailable. */
static bool rt_wp_bf16_gemm_epi(RtState *st, const float *a, const uint8_t *wp, float *c,
                                int64_t m, int64_t n, int64_t k, RtWpEpiFn epi, const void *epi_ctx) {
#if RT_CPU_HAS_AVX512_BF16
    if (!rt_wpack_bf16_supported()) return false;
    RtWpbGemm g;
    RtWpPlan *pl = &g.g.plan;
    /* Tiny single-worker decode (m*n*k < 262144, one K chunk) skips the pool and the planner call. */
    if (m > 0 && n > 0 && k > 0 && n <= 4096 && k <= 4096 &&
        (m <= 12 || (m <= 256 && k <= 256)) && m * n * k < 262144) {
        const int64_t kp = (k + 1) >> 1;
        *pl = (RtWpPlan){.kp = kp, .abytes = m * kp * 4, .kc = kp, .np = (n + 31) >> 5, .gt = 1,
                         .strips64 = (m + 5) / 6, .strips32 = (m + 11) / 12};
    } else {
        rt_pool_init(&st->pool);
        if (bf16ffi_as_wpb_gemm_plan(m, n, k, st->pool.nthreads, (uint8_t *)pl, (int64_t)sizeof(*pl)) != 0) return false;
    }
    g.abf = (uint16_t *)rt_wp_scratch((size_t)pl->abytes);
    if (!g.abf) return false;
    g.g.a = (const uint8_t *)g.abf; g.g.wp = wp; g.g.c = c; g.g.m = m; g.g.n = n;
    g.g.epi = epi; g.g.epi_ctx = epi_ctx; g.a32 = a; g.k = k;
    atomic_init(&g.g.next, 0);
    if (pl->fuse_cvt) {
        memset(&g.bar, 0, sizeof(g.bar));
        rt_pool_run(&st->pool, (int)pl->gt, rt_wpb_cvt_gemm_task, &g);
        return true;
    }
    rt_wpb_cvt_rows(&g, 0, m);
    if (pl->gt > 1) rt_pool_run(&st->pool, (int)pl->gt, rt_wpb_gemm_task, &g.g);
    else for (int64_t k0 = 0; k0 < pl->kp; k0 += pl->kc)
        rt_wpb_range(&g.g, 0, pl->np, k0, pl->kp - k0 < pl->kc ? pl->kp - k0 : pl->kc);
    return true;
#else
    (void)st; (void)a; (void)wp; (void)c; (void)m; (void)n; (void)k; (void)epi; (void)epi_ctx;
    return false;
#endif
}

/* C[M, N] = bf16(A)[M, K] @ W^T over a bf16 pack; false when the kernels are unavailable. */
static bool rt_wp_bf16_gemm(RtState *st, const float *a, const uint8_t *wp, float *c,
                            int64_t m, int64_t n, int64_t k) {
    return rt_wp_bf16_gemm_epi(st, a, wp, c, m, n, k, NULL, NULL);
}

#endif /* ALIEN_ML_RT_CPU_BF16_H */
