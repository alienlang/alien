#ifndef ALIEN_ML_RT_INTERACT_OPS_H
#define ALIEN_ML_RT_INTERACT_OPS_H

#include "rt_common.h"

#if defined(__AVX512F__) || defined(__AVX2__)
#include <fenv.h>
#include <immintrin.h>
#endif

/* -------------------------------------------------------------------------
 * Fused Open-Source DLRM Dot-Interaction CPU Operations (INTERACT_DOT_FWD/BWD)
 *
 * Parallel to TorchRec InteractionArch / DLRM interaction_op="dot":
 *   Inputs : dense [B, D] f32, sparse [B, T, D] f32 (TBE output layout)
 *   Output : out   [B, D + P] f32 where P = T * (T + 1) / 2
 *            out[b, 0..D-1] = dense[b, 0..D-1]
 *            out[b, D..D+P-1] = strictly upper-triangular (r < c, offset=1)
 *                               pairwise dot products of [dense[b], sparse[b, 0..T-1]]
 *                               in row-major (r, c) order.
 *
 * Computes pairwise dots directly without materializing [B, T+1, T+1].
 * Uses non-contracted ascending-K mul+add so both SIMD paths, scalar, and the pure
 * evaluator agree bit for bit. The general BMM reference can use AVX-512 FMA
 * and round differently while computing the same interaction.
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_HAVE_W2B_CPU_LEAVES
#error "ALIEN_ML_HAVE_W2B_CPU_LEAVES required: link ext/ml/build/rt_cpu_{bf16,pr1}_leaves.o and rt_featprep_interact_leaves.o (make ml-runtime or rt-build-daemon)"
#endif
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
extern int64_t mlw2b_interact_compute_dims(uint64_t b, uint64_t t_cnt, uint64_t d, void *out_5);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif

/* Overflow-checked [B, T, D] dims via the freestanding Alien-S leaf (exact u64 arithmetic). */
static inline bool rt_interact_compute_dims(int64_t B, int64_t T, int64_t D,
                                            int64_t *out_P, int64_t *out_dim,
                                            int64_t *out_dense_n, int64_t *out_sparse_n,
                                            int64_t *out_fwd_n) {
    if (B < 0 || T < 0 || D < 0) return false;
    int64_t dims[5] = {0, 0, 0, 0, 0};
    if (!mlw2b_interact_compute_dims((uint64_t)B, (uint64_t)T, (uint64_t)D, dims)) return false;
    *out_P = dims[0];
    *out_dim = dims[1];
    *out_dense_n = dims[2];
    *out_sparse_n = dims[3];
    *out_fwd_n = dims[4];
    return true;
}

typedef struct {
    const float *dense;
    const float *sparse;
    float *out;
    int64_t B;
    int64_t T;
    int64_t D;
    int64_t P;
    int64_t out_dim;
} RtInteractFwdCtx;

static inline int rt_interact_choose_threads(RtState *st, int64_t B, int64_t out_dim, int64_t D) {
    if (B < 4) return 1;
    int64_t work = 0;
    bool large = __builtin_mul_overflow(B, out_dim, &work) ||
                 (D > 0 && __builtin_mul_overflow(work, D, &work)) ||
                 work >= 8192;
    if (!large) return 1;
    if (!st->pool.initialized) {
        rt_pool_init(&st->pool);
    }
    int nt = st->pool.nthreads;
    if (nt <= 1) return 1;
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;
    if ((int64_t)nt > B) nt = (int)B;
    return nt;
}

#if defined(__AVX512F__) || defined(__AVX2__)
#if defined(__GNUC__) || defined(__clang__)
#define RT_INTERACT_NOINLINE __attribute__((noinline))
#else
#define RT_INTERACT_NOINLINE
#endif
static inline bool rt_interact_fp_traps_enabled(void) {
#if defined(__linux__) && defined(__GLIBC__)
    return (fegetexcept() & (FE_INVALID | FE_OVERFLOW)) != 0;
#else
    return true;
#endif
}
#if defined(__AVX512F__)
typedef __m512 RtInteractVec;
#define RT_INTERACT_LANES 16
#define rt_interact_load _mm512_loadu_ps
#define rt_interact_store _mm512_storeu_ps
#define rt_interact_broadcast _mm512_set1_ps
#define rt_interact_add _mm512_add_ps
#define rt_interact_mul _mm512_mul_ps
#else
typedef __m256 RtInteractVec;
#define RT_INTERACT_LANES 8
#define rt_interact_load _mm256_loadu_ps
#define rt_interact_store _mm256_storeu_ps
#define rt_interact_broadcast _mm256_set1_ps
#define rt_interact_add _mm256_add_ps
#define rt_interact_mul _mm256_mul_ps
#endif
#define RT_INTERACT_K_TILE 128

/* Pack consecutive columns so each SIMD lane owns one complete dot product. */
static inline void rt_interact_pack(float *vt, const float *src, int64_t D,
                                    int64_t kb, int64_t cb) {
    const int W = RT_INTERACT_LANES;
    if (cb < W) memset(vt, 0, (size_t)kb * W * sizeof(float));
    int64_t j = 0;
    for (; j + 4 <= cb; j += 4) {
        const float *rows = src + j * D;
        int64_t k = 0;
        for (; k + 4 <= kb; k += 4) {
            __m128 a = _mm_loadu_ps(rows + k), b = _mm_loadu_ps(rows + D + k);
            __m128 c = _mm_loadu_ps(rows + 2 * D + k), d = _mm_loadu_ps(rows + 3 * D + k);
            _MM_TRANSPOSE4_PS(a, b, c, d);
            _mm_store_ps(vt + j + k * W, a);
            _mm_store_ps(vt + j + (k + 1) * W, b);
            _mm_store_ps(vt + j + (k + 2) * W, c);
            _mm_store_ps(vt + j + (k + 3) * W, d);
        }
        for (; k < kb; ++k)
            for (int u = 0; u < 4; ++u) vt[k * W + j + u] = rows[u * D + k];
    }
    for (; j < cb; ++j)
        for (int64_t k = 0; k < kb; ++k) vt[k * W + j] = src[j * D + k];
}

/* A diagonal row may start partway into the vector. Its valid dots are
 * contiguous in the output; never read or write the neighboring row's dots.
 * The caller guarantees p - lo stays in this batch's pair-output buffer. */
static inline RtInteractVec rt_interact_load_partial(const float *p, int lo, int hi) {
    if (lo == 0 && hi == RT_INTERACT_LANES) return rt_interact_load(p);
#if defined(__AVX512F__)
    return _mm512_maskz_loadu_ps((__mmask16)((1u << hi) - (1u << lo)), p - lo);
#else
    float lanes[RT_INTERACT_LANES] = {0};
    memcpy(lanes + lo, p, (size_t)(hi - lo) * sizeof(float));
    return rt_interact_load(lanes);
#endif
}

static inline void rt_interact_store_partial(float *p, int lo, int hi, RtInteractVec v) {
    if (lo == 0 && hi == RT_INTERACT_LANES) {
        rt_interact_store(p, v);
        return;
    }
#if defined(__AVX512F__)
    _mm512_mask_storeu_ps(p - lo, (__mmask16)((1u << hi) - (1u << lo)), v);
#else
    float lanes[RT_INTERACT_LANES];
    rt_interact_store(lanes, v);
    memcpy(p, lanes + lo, (size_t)(hi - lo) * sizeof(float));
#endif
}

#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
static inline void rt_interact_dot_tile(const float *vt, const float *db, const float *sb,
                                        float *out, int64_t T, int64_t D, int64_t c0,
                                        int64_t k0, int64_t kb, int cb) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t r_end = c0 + cb - 1, pair = 0;
    int64_t r = 0;
#if defined(__AVX512F__)
    /* 8-row vertical blocking for strictly-above-diagonal full blocks: hides 6-7 cycle
     * non-FMA mul+add latency, cuts vt loads 2x, and avoids partial masks on interior rows. */
    for (; r + 8 <= r_end; r += 8) {
        const float *row[8];
        float *dst[8];
        int lo[8];
        RtInteractVec acc0, acc1, acc2, acc3, acc4, acc5, acc6, acc7;
        bool all_full = (cb == RT_INTERACT_LANES) && (r + 8 <= c0);
        for (int u = 0; u < 8; ++u) {
            int64_t ru = r + u;
            lo[u] = (ru + 1 > c0) ? (int)(ru + 1 - c0) : 0;
            row[u] = (ru ? sb + (ru - 1) * D : db) + k0;
            dst[u] = out + pair + (c0 + lo[u] - ru - 1);
            pair += T - ru;
        }
        if (k0 == 0) {
            acc0 = acc1 = acc2 = acc3 = acc4 = acc5 = acc6 = acc7 = rt_interact_broadcast(0);
        } else if (all_full) {
            acc0 = rt_interact_load(dst[0]); acc1 = rt_interact_load(dst[1]);
            acc2 = rt_interact_load(dst[2]); acc3 = rt_interact_load(dst[3]);
            acc4 = rt_interact_load(dst[4]); acc5 = rt_interact_load(dst[5]);
            acc6 = rt_interact_load(dst[6]); acc7 = rt_interact_load(dst[7]);
        } else {
            acc0 = rt_interact_load_partial(dst[0], lo[0], cb);
            acc1 = rt_interact_load_partial(dst[1], lo[1], cb);
            acc2 = rt_interact_load_partial(dst[2], lo[2], cb);
            acc3 = rt_interact_load_partial(dst[3], lo[3], cb);
            acc4 = rt_interact_load_partial(dst[4], lo[4], cb);
            acc5 = rt_interact_load_partial(dst[5], lo[5], cb);
            acc6 = rt_interact_load_partial(dst[6], lo[6], cb);
            acc7 = rt_interact_load_partial(dst[7], lo[7], cb);
        }
        const float *r0 = row[0], *r1 = row[1], *r2 = row[2], *r3 = row[3];
        const float *r4 = row[4], *r5 = row[5], *r6 = row[6], *r7 = row[7];
        for (int64_t k = 0; k < kb; ++k) {
            RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
            acc0 = rt_interact_add(acc0, rt_interact_mul(rt_interact_broadcast(r0[k]), col));
            acc1 = rt_interact_add(acc1, rt_interact_mul(rt_interact_broadcast(r1[k]), col));
            acc2 = rt_interact_add(acc2, rt_interact_mul(rt_interact_broadcast(r2[k]), col));
            acc3 = rt_interact_add(acc3, rt_interact_mul(rt_interact_broadcast(r3[k]), col));
            acc4 = rt_interact_add(acc4, rt_interact_mul(rt_interact_broadcast(r4[k]), col));
            acc5 = rt_interact_add(acc5, rt_interact_mul(rt_interact_broadcast(r5[k]), col));
            acc6 = rt_interact_add(acc6, rt_interact_mul(rt_interact_broadcast(r6[k]), col));
            acc7 = rt_interact_add(acc7, rt_interact_mul(rt_interact_broadcast(r7[k]), col));
        }
        if (all_full) {
            rt_interact_store(dst[0], acc0); rt_interact_store(dst[1], acc1);
            rt_interact_store(dst[2], acc2); rt_interact_store(dst[3], acc3);
            rt_interact_store(dst[4], acc4); rt_interact_store(dst[5], acc5);
            rt_interact_store(dst[6], acc6); rt_interact_store(dst[7], acc7);
        } else {
            rt_interact_store_partial(dst[0], lo[0], cb, acc0);
            rt_interact_store_partial(dst[1], lo[1], cb, acc1);
            rt_interact_store_partial(dst[2], lo[2], cb, acc2);
            rt_interact_store_partial(dst[3], lo[3], cb, acc3);
            rt_interact_store_partial(dst[4], lo[4], cb, acc4);
            rt_interact_store_partial(dst[5], lo[5], cb, acc5);
            rt_interact_store_partial(dst[6], lo[6], cb, acc6);
            rt_interact_store_partial(dst[7], lo[7], cb, acc7);
        }
    }
#endif
    for (; r < r_end; r += 4) {
        const float *row[4] = {0};
        float *dst[4] = {0};
        int lo[4] = {0};
        RtInteractVec acc[4];
        int nr = (r_end - r < 4) ? (int)(r_end - r) : 4;
        if (nr <= 0) break;
        for (int u = 0; u < nr; ++u) {
            int64_t ru = r + u;
            lo[u] = (ru + 1 > c0) ? (int)(ru + 1 - c0) : 0;
            row[u] = (ru ? sb + (ru - 1) * D : db) + k0;
            /* pair is zero only for ru=0, when c0>=1 and lo=0. Otherwise
             * pair>=T and ru<=T-1, so the shifted base index is nonnegative. */
            dst[u] = out + pair + (c0 + lo[u] - ru - 1);
            acc[u] = k0 ? rt_interact_load_partial(dst[u], lo[u], cb) : rt_interact_broadcast(0);
            pair += T - ru;
        }
        for (int u = nr; u < 4; ++u) {
            row[u] = row[0];
            acc[u] = rt_interact_broadcast(0);
        }
        /* Four independent chains hide add latency and share the column load.
         * No horizontal reduction or FMA: each dot still adds in K order. */
        for (int64_t k = 0; k < kb; ++k) {
            RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
            acc[0] = rt_interact_add(acc[0], rt_interact_mul(rt_interact_broadcast(row[0][k]), col));
            acc[1] = rt_interact_add(acc[1], rt_interact_mul(rt_interact_broadcast(row[1][k]), col));
            acc[2] = rt_interact_add(acc[2], rt_interact_mul(rt_interact_broadcast(row[2][k]), col));
            acc[3] = rt_interact_add(acc[3], rt_interact_mul(rt_interact_broadcast(row[3][k]), col));
        }
        for (int u = 0; u < nr; ++u) rt_interact_store_partial(dst[u], lo[u], cb, acc[u]);
    }
}

/* Cold FP-trap-safe variant invoked only when FE_INVALID/FE_OVERFLOW traps are armed.
 * GCC AVX-512 uses hardware-masked _mm512_maskz_mul_ps; Clang AVX-512 (where _mm512_maskz_mul_ps
 * lowers to unmasked mul + select) and AVX2 zero-mask both operands on inactive lanes. */
static RT_INTERACT_NOINLINE void rt_interact_dot_tile_trapsafe(
    const float *vt, const float *db, const float *sb,
    float *out, int64_t T, int64_t D, int64_t c0,
    int64_t k0, int64_t kb, int cb) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#pragma clang fp exceptions(strict)
#endif
    int64_t r_end = c0 + cb - 1, pair = 0;
    int64_t r = 0;
#if defined(__AVX512F__)
#if !defined(__clang__)
#define RT_INTERACT_MASKED_MUL(KM, A, B) _mm512_maskz_mul_ps((KM), (A), (B))
#else
#define RT_INTERACT_MASKED_MUL(KM, A, B) _mm512_mul_ps(_mm512_maskz_mov_ps((KM), (A)), _mm512_maskz_mov_ps((KM), (B)))
#endif
    for (; r + 8 <= r_end; r += 8) {
        const float *row[8];
        float *dst[8];
        int lo[8];
        RtInteractVec acc0, acc1, acc2, acc3, acc4, acc5, acc6, acc7;
        bool all_full = (cb == RT_INTERACT_LANES) && (r + 8 <= c0);
        for (int u = 0; u < 8; ++u) {
            int64_t ru = r + u;
            lo[u] = (ru + 1 > c0) ? (int)(ru + 1 - c0) : 0;
            row[u] = (ru ? sb + (ru - 1) * D : db) + k0;
            dst[u] = out + pair + (c0 + lo[u] - ru - 1);
            pair += T - ru;
        }
        if (k0 == 0) {
            acc0 = acc1 = acc2 = acc3 = acc4 = acc5 = acc6 = acc7 = rt_interact_broadcast(0);
        } else if (all_full) {
            acc0 = rt_interact_load(dst[0]); acc1 = rt_interact_load(dst[1]);
            acc2 = rt_interact_load(dst[2]); acc3 = rt_interact_load(dst[3]);
            acc4 = rt_interact_load(dst[4]); acc5 = rt_interact_load(dst[5]);
            acc6 = rt_interact_load(dst[6]); acc7 = rt_interact_load(dst[7]);
        } else {
            acc0 = rt_interact_load_partial(dst[0], lo[0], cb);
            acc1 = rt_interact_load_partial(dst[1], lo[1], cb);
            acc2 = rt_interact_load_partial(dst[2], lo[2], cb);
            acc3 = rt_interact_load_partial(dst[3], lo[3], cb);
            acc4 = rt_interact_load_partial(dst[4], lo[4], cb);
            acc5 = rt_interact_load_partial(dst[5], lo[5], cb);
            acc6 = rt_interact_load_partial(dst[6], lo[6], cb);
            acc7 = rt_interact_load_partial(dst[7], lo[7], cb);
        }
        const float *r0 = row[0], *r1 = row[1], *r2 = row[2], *r3 = row[3];
        const float *r4 = row[4], *r5 = row[5], *r6 = row[6], *r7 = row[7];
        if (all_full) {
            for (int64_t k = 0; k < kb; ++k) {
                RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
                acc0 = rt_interact_add(acc0, rt_interact_mul(rt_interact_broadcast(r0[k]), col));
                acc1 = rt_interact_add(acc1, rt_interact_mul(rt_interact_broadcast(r1[k]), col));
                acc2 = rt_interact_add(acc2, rt_interact_mul(rt_interact_broadcast(r2[k]), col));
                acc3 = rt_interact_add(acc3, rt_interact_mul(rt_interact_broadcast(r3[k]), col));
                acc4 = rt_interact_add(acc4, rt_interact_mul(rt_interact_broadcast(r4[k]), col));
                acc5 = rt_interact_add(acc5, rt_interact_mul(rt_interact_broadcast(r5[k]), col));
                acc6 = rt_interact_add(acc6, rt_interact_mul(rt_interact_broadcast(r6[k]), col));
                acc7 = rt_interact_add(acc7, rt_interact_mul(rt_interact_broadcast(r7[k]), col));
            }
            rt_interact_store(dst[0], acc0); rt_interact_store(dst[1], acc1);
            rt_interact_store(dst[2], acc2); rt_interact_store(dst[3], acc3);
            rt_interact_store(dst[4], acc4); rt_interact_store(dst[5], acc5);
            rt_interact_store(dst[6], acc6); rt_interact_store(dst[7], acc7);
        } else {
            __mmask16 km0 = (__mmask16)((1u << cb) - (1u << lo[0]));
            __mmask16 km1 = (__mmask16)((1u << cb) - (1u << lo[1]));
            __mmask16 km2 = (__mmask16)((1u << cb) - (1u << lo[2]));
            __mmask16 km3 = (__mmask16)((1u << cb) - (1u << lo[3]));
            __mmask16 km4 = (__mmask16)((1u << cb) - (1u << lo[4]));
            __mmask16 km5 = (__mmask16)((1u << cb) - (1u << lo[5]));
            __mmask16 km6 = (__mmask16)((1u << cb) - (1u << lo[6]));
            __mmask16 km7 = (__mmask16)((1u << cb) - (1u << lo[7]));
            for (int64_t k = 0; k < kb; ++k) {
                RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
                acc0 = rt_interact_add(acc0, RT_INTERACT_MASKED_MUL(km0, rt_interact_broadcast(r0[k]), col));
                acc1 = rt_interact_add(acc1, RT_INTERACT_MASKED_MUL(km1, rt_interact_broadcast(r1[k]), col));
                acc2 = rt_interact_add(acc2, RT_INTERACT_MASKED_MUL(km2, rt_interact_broadcast(r2[k]), col));
                acc3 = rt_interact_add(acc3, RT_INTERACT_MASKED_MUL(km3, rt_interact_broadcast(r3[k]), col));
                acc4 = rt_interact_add(acc4, RT_INTERACT_MASKED_MUL(km4, rt_interact_broadcast(r4[k]), col));
                acc5 = rt_interact_add(acc5, RT_INTERACT_MASKED_MUL(km5, rt_interact_broadcast(r5[k]), col));
                acc6 = rt_interact_add(acc6, RT_INTERACT_MASKED_MUL(km6, rt_interact_broadcast(r6[k]), col));
                acc7 = rt_interact_add(acc7, RT_INTERACT_MASKED_MUL(km7, rt_interact_broadcast(r7[k]), col));
            }
            rt_interact_store_partial(dst[0], lo[0], cb, acc0);
            rt_interact_store_partial(dst[1], lo[1], cb, acc1);
            rt_interact_store_partial(dst[2], lo[2], cb, acc2);
            rt_interact_store_partial(dst[3], lo[3], cb, acc3);
            rt_interact_store_partial(dst[4], lo[4], cb, acc4);
            rt_interact_store_partial(dst[5], lo[5], cb, acc5);
            rt_interact_store_partial(dst[6], lo[6], cb, acc6);
            rt_interact_store_partial(dst[7], lo[7], cb, acc7);
        }
    }
#endif
    for (; r < r_end; r += 4) {
        const float *row[4] = {0};
        float *dst[4] = {0};
        int lo[4] = {0};
        RtInteractVec acc[4];
        int nr = (r_end - r < 4) ? (int)(r_end - r) : 4;
        if (nr <= 0) break;
        bool all_full = (nr == 4) && (cb == RT_INTERACT_LANES) && (r + 4 <= c0);
        for (int u = 0; u < nr; ++u) {
            int64_t ru = r + u;
            lo[u] = (ru + 1 > c0) ? (int)(ru + 1 - c0) : 0;
            row[u] = (ru ? sb + (ru - 1) * D : db) + k0;
            dst[u] = out + pair + (c0 + lo[u] - ru - 1);
            acc[u] = k0 ? rt_interact_load_partial(dst[u], lo[u], cb) : rt_interact_broadcast(0);
            pair += T - ru;
        }
        for (int u = nr; u < 4; ++u) {
            row[u] = row[0];
            acc[u] = rt_interact_broadcast(0);
        }
        if (all_full) {
            for (int64_t k = 0; k < kb; ++k) {
                RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
                acc[0] = rt_interact_add(acc[0], rt_interact_mul(rt_interact_broadcast(row[0][k]), col));
                acc[1] = rt_interact_add(acc[1], rt_interact_mul(rt_interact_broadcast(row[1][k]), col));
                acc[2] = rt_interact_add(acc[2], rt_interact_mul(rt_interact_broadcast(row[2][k]), col));
                acc[3] = rt_interact_add(acc[3], rt_interact_mul(rt_interact_broadcast(row[3][k]), col));
            }
        } else {
#if defined(__AVX512F__)
            __mmask16 km[4];
            for (int u = 0; u < 4; ++u) {
                km[u] = (u < nr) ? (__mmask16)((1u << cb) - (1u << lo[u])) : (__mmask16)0;
            }
            for (int64_t k = 0; k < kb; ++k) {
                RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
                acc[0] = rt_interact_add(acc[0], RT_INTERACT_MASKED_MUL(km[0], rt_interact_broadcast(row[0][k]), col));
                acc[1] = rt_interact_add(acc[1], RT_INTERACT_MASKED_MUL(km[1], rt_interact_broadcast(row[1][k]), col));
                acc[2] = rt_interact_add(acc[2], RT_INTERACT_MASKED_MUL(km[2], rt_interact_broadcast(row[2][k]), col));
                acc[3] = rt_interact_add(acc[3], RT_INTERACT_MASKED_MUL(km[3], rt_interact_broadcast(row[3][k]), col));
            }
#else
            const __m256i vidx = _mm256_setr_epi32(0, 1, 2, 3, 4, 5, 6, 7);
            const __m256i vcb = _mm256_set1_epi32(cb);
            __m256 vm[4];
            for (int u = 0; u < nr; ++u) {
                __m256i ge_lo = _mm256_cmpgt_epi32(vidx, _mm256_set1_epi32(lo[u] - 1));
                __m256i lt_cb = _mm256_cmpgt_epi32(vcb, vidx);
                vm[u] = _mm256_castsi256_ps(_mm256_and_si256(ge_lo, lt_cb));
            }
            for (int64_t k = 0; k < kb; ++k) {
                RtInteractVec col = rt_interact_load(vt + k * RT_INTERACT_LANES);
                for (int u = 0; u < nr; ++u) {
                    RtInteractVec vr = _mm256_and_ps(rt_interact_broadcast(row[u][k]), vm[u]);
                    RtInteractVec vc = _mm256_and_ps(col, vm[u]);
                    acc[u] = rt_interact_add(acc[u], rt_interact_mul(vr, vc));
                }
            }
#endif
        }
        for (int u = 0; u < nr; ++u) rt_interact_store_partial(dst[u], lo[u], cb, acc[u]);
    }
#if defined(__AVX512F__)
#undef RT_INTERACT_MASKED_MUL
#endif
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif
#undef rt_interact_load
#undef rt_interact_store
#undef rt_interact_broadcast
#undef rt_interact_add
#undef rt_interact_mul
#endif

#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
#if defined(__AVX512F__) || defined(__AVX2__)
static RT_INTERACT_NOINLINE void rt_interact_dot_fwd_worker_trapsafe(void *vctx, int tid, int nthreads) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const RtInteractFwdCtx *c = (const RtInteractFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D, P = c->P, out_dim = c->out_dim;
    int64_t M = T + 1;
    if (!B || !out_dim) return;
    int64_t chunk = (B + nthreads - 1) / nthreads;
    int64_t b_start = (int64_t)tid * chunk;
    int64_t b_end = b_start + chunk;
    if (b_end > B) b_end = B;

    _Alignas(64) float vt[RT_INTERACT_K_TILE * RT_INTERACT_LANES];
    for (int64_t b = b_start; b < b_end; ++b) {
        float *ob = c->out + b * out_dim;
        if (D == 0) {
            memset(ob, 0, (size_t)P * sizeof(float));
            continue;
        }
        const float *db = c->dense + b * D;
        memcpy(ob, db, (size_t)D * sizeof(float));
        if (P == 0) continue;
        const float *sb = c->sparse + b * T * D;

        if (T >= 4) {
            for (int64_t c0 = 1; c0 < M; c0 += RT_INTERACT_LANES) {
                int cb = (M - c0 < RT_INTERACT_LANES) ? (int)(M - c0) : RT_INTERACT_LANES;
                for (int64_t k0 = 0; k0 < D; k0 += RT_INTERACT_K_TILE) {
                    int64_t kb = (D - k0 < RT_INTERACT_K_TILE) ? (D - k0) : RT_INTERACT_K_TILE;
                    rt_interact_pack(vt, sb + (c0 - 1) * D + k0, D, kb, cb);
                    rt_interact_dot_tile_trapsafe(vt, db, sb, ob + D, T, D, c0, k0, kb, cb);
                }
            }
            continue;
        }
        int64_t p = 0;
        for (int64_t r = 0; r < T; ++r) {
            const float *vr = (r == 0) ? db : (sb + (r - 1) * D);
            for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                const float *vc = sb + (c_idx - 1) * D;
                float acc = 0.0f;
                for (int64_t k = 0; k < D; ++k) acc = acc + vr[k] * vc[k];
                ob[D + p++] = acc;
            }
        }
    }
}
#endif

static void rt_interact_dot_fwd_worker(void *vctx, int tid, int nthreads) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
#if defined(__AVX512F__) || defined(__AVX2__)
    if (__builtin_expect(rt_interact_fp_traps_enabled(), 0)) {
        rt_interact_dot_fwd_worker_trapsafe(vctx, tid, nthreads);
        return;
    }
#endif
    const RtInteractFwdCtx *c = (const RtInteractFwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D, P = c->P, out_dim = c->out_dim;
    int64_t M = T + 1;
    if (!B || !out_dim) return;
    int64_t chunk = (B + nthreads - 1) / nthreads;
    int64_t b_start = (int64_t)tid * chunk;
    int64_t b_end = b_start + chunk;
    if (b_end > B) b_end = B;

#if defined(__AVX512F__) || defined(__AVX2__)
    _Alignas(64) float vt[RT_INTERACT_K_TILE * RT_INTERACT_LANES];
#endif
    for (int64_t b = b_start; b < b_end; ++b) {
        float *ob = c->out + b * out_dim;
        if (D == 0) {
            memset(ob, 0, (size_t)P * sizeof(float));
            continue;
        }
        const float *db = c->dense + b * D;
        memcpy(ob, db, (size_t)D * sizeof(float));
        if (P == 0) continue;
        const float *sb = c->sparse + b * T * D;

#if defined(__AVX512F__) || defined(__AVX2__)
        if (T >= 4) {
            for (int64_t c0 = 1; c0 < M; c0 += RT_INTERACT_LANES) {
                int cb = (M - c0 < RT_INTERACT_LANES) ? (int)(M - c0) : RT_INTERACT_LANES;
                for (int64_t k0 = 0; k0 < D; k0 += RT_INTERACT_K_TILE) {
                    int64_t kb = (D - k0 < RT_INTERACT_K_TILE) ? (D - k0) : RT_INTERACT_K_TILE;
                    rt_interact_pack(vt, sb + (c0 - 1) * D + k0, D, kb, cb);
                    rt_interact_dot_tile(vt, db, sb, ob + D, T, D, c0, k0, kb, cb);
                }
            }
            continue;
        }
#endif
        int64_t p = 0;
        for (int64_t r = 0; r < T; ++r) {
            const float *vr = (r == 0) ? db : (sb + (r - 1) * D);
            for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                const float *vc = sb + (c_idx - 1) * D;
                float acc = 0.0f;
                for (int64_t k = 0; k < D; ++k) acc = acc + vr[k] * vc[k];
                ob[D + p++] = acc;
            }
        }
    }
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif
#if defined(__AVX512F__) || defined(__AVX2__)
#undef RT_INTERACT_K_TILE
#undef RT_INTERACT_LANES
#endif

static bool rt_op_interact_dot_fwd(RtState *st, const RtSlot *dense, const RtSlot *sparse,
                                   int64_t B, int64_t T, int64_t D,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (dense && dense->is_cuda) || (sparse && sparse->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU INTERACT_DOT_FWD not supported on CUDA backend");
    }
    if (!dense || !sparse) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale INTERACT_DOT_FWD handle");
    }
    if (dense->dtype != DT_F32 || sparse->dtype != DT_F32) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_FWD requires f32 inputs");
    }
    int64_t P = 0, out_dim = 0, dense_n = 0, sparse_n = 0, out_numel = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &out_dim, &dense_n, &sparse_n, &out_numel)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_FWD invalid or overflowing dims");
    }
    if (dense->numel < dense_n || sparse->numel < sparse_n) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "INTERACT_DOT_FWD input tensor too small");
    }

    int slot = rt_alloc_slot_ex(st, DT_F32, out_numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (out_numel == 0) return true;

    RtInteractFwdCtx ctx;
    ctx.dense = (const float *)dense->host_ptr;
    ctx.sparse = (const float *)sparse->host_ptr;
    ctx.out = (float *)st->slots[slot].host_ptr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.P = P;
    ctx.out_dim = out_dim;

    int nt = rt_interact_choose_threads(st, B, out_dim, D);
    rt_pool_run(&st->pool, nt, rt_interact_dot_fwd_worker, &ctx);
    return true;
}

/* -------------------------------------------------------------------------
 * Fused DLRM Dot-Interaction Backward (INTERACT_DOT_BWD)
 *
 * Returns a single packed 1D f32 tensor [d_dense (B*D) | d_sparse (B*T*D)]
 * so both d_dense [B, D] and d_sparse [B, T, D] are contiguous slices.
 * ------------------------------------------------------------------------- */

typedef struct {
    const float *dout;
    const float *dense;
    const float *sparse;
    float *out_packed;
    int64_t B;
    int64_t T;
    int64_t D;
    int64_t P;
    int64_t out_dim;
    int64_t dense_n;
} RtInteractBwdCtx;

#if defined(__AVX512F__)
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif

/* 4-row upper-triangular BWD on a 32-float (2 ZMM) slice: keeps 4 rows of V
 * and dV in 16 ZMM registers (0 spills), cutting vc/dvc memory traffic 4x while
 * preserving exact ascending-r non-contracted mul+add order (bit-identical to scalar). */
static RT_INTERACT_NOINLINE void rt_interact_bwd_tri4_d32(
    const float * __restrict__ gp, const float * __restrict__ db,
    const float * __restrict__ sb, float * __restrict__ d_dense_b,
    float * __restrict__ d_sparse_b, int64_t M, int64_t D, int64_t d0) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    int64_t r = 0, p0 = 0;
    for (; r + 4 <= M - 1; r += 4) {
        int64_t p1 = p0 + (M - 1 - r);
        int64_t p2 = p1 + (M - 2 - r);
        int64_t p3 = p2 + (M - 3 - r);
        const float *vr0 = (r == 0 ? db : sb + (r - 1) * D) + d0;
        const float *vr1 = sb + r * D + d0;
        const float *vr2 = sb + (r + 1) * D + d0;
        const float *vr3 = sb + (r + 2) * D + d0;
        float *dvr0 = (r == 0 ? d_dense_b : d_sparse_b + (r - 1) * D) + d0;
        float *dvr1 = d_sparse_b + r * D + d0;
        float *dvr2 = d_sparse_b + (r + 1) * D + d0;
        float *dvr3 = d_sparse_b + (r + 2) * D + d0;
        __m512 v00 = _mm512_loadu_ps(vr0), v01 = _mm512_loadu_ps(vr0 + 16);
        __m512 v10 = _mm512_loadu_ps(vr1), v11 = _mm512_loadu_ps(vr1 + 16);
        __m512 v20 = _mm512_loadu_ps(vr2), v21 = _mm512_loadu_ps(vr2 + 16);
        __m512 v30 = _mm512_loadu_ps(vr3), v31 = _mm512_loadu_ps(vr3 + 16);
        __m512 d00 = _mm512_loadu_ps(dvr0), d01 = _mm512_loadu_ps(dvr0 + 16);
        __m512 d10 = _mm512_loadu_ps(dvr1), d11 = _mm512_loadu_ps(dvr1 + 16);
        __m512 d20 = _mm512_loadu_ps(dvr2), d21 = _mm512_loadu_ps(dvr2 + 16);
        __m512 d30 = _mm512_loadu_ps(dvr3), d31 = _mm512_loadu_ps(dvr3 + 16);
#define RT_IBWD_PAIR32(G, VA0, VA1, VB0, VB1, DA0, DA1, DB0, DB1) do { \
    __m512 g_ = _mm512_set1_ps((G)); \
    DA0 = _mm512_add_ps(DA0, _mm512_mul_ps(g_, VB0)); \
    DB0 = _mm512_add_ps(DB0, _mm512_mul_ps(g_, VA0)); \
    DA1 = _mm512_add_ps(DA1, _mm512_mul_ps(g_, VB1)); \
    DB1 = _mm512_add_ps(DB1, _mm512_mul_ps(g_, VA1)); \
} while (0)
        RT_IBWD_PAIR32(gp[p0],     v00, v01, v10, v11, d00, d01, d10, d11);
        RT_IBWD_PAIR32(gp[p0 + 1], v00, v01, v20, v21, d00, d01, d20, d21);
        RT_IBWD_PAIR32(gp[p0 + 2], v00, v01, v30, v31, d00, d01, d30, d31);
        RT_IBWD_PAIR32(gp[p1],     v10, v11, v20, v21, d10, d11, d20, d21);
        RT_IBWD_PAIR32(gp[p1 + 1], v10, v11, v30, v31, d10, d11, d30, d31);
        RT_IBWD_PAIR32(gp[p2],     v20, v21, v30, v31, d20, d21, d30, d31);
#undef RT_IBWD_PAIR32
        for (int64_t ci = r + 4, off = 0; ci < M; ++ci, ++off) {
            __m512 g0 = _mm512_set1_ps(gp[p0 + 3 + off]);
            __m512 g1 = _mm512_set1_ps(gp[p1 + 2 + off]);
            __m512 g2 = _mm512_set1_ps(gp[p2 + 1 + off]);
            __m512 g3 = _mm512_set1_ps(gp[p3 + off]);
            const float *vc = sb + (ci - 1) * D + d0;
            float *dvc = d_sparse_b + (ci - 1) * D + d0;
#define RT_IBWD_STEP32(OFF, V0, V1, V2, V3, D0, D1, D2, D3) do { \
    __m512 vc_ = _mm512_loadu_ps(vc + (OFF)); \
    __m512 dvc_ = _mm512_loadu_ps(dvc + (OFF)); \
    D0 = _mm512_add_ps(D0, _mm512_mul_ps(g0, vc_)); \
    D1 = _mm512_add_ps(D1, _mm512_mul_ps(g1, vc_)); \
    D2 = _mm512_add_ps(D2, _mm512_mul_ps(g2, vc_)); \
    D3 = _mm512_add_ps(D3, _mm512_mul_ps(g3, vc_)); \
    dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g0, V0)); \
    dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g1, V1)); \
    dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g2, V2)); \
    dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g3, V3)); \
    _mm512_storeu_ps(dvc + (OFF), dvc_); \
} while (0)
            RT_IBWD_STEP32(0,  v00, v10, v20, v30, d00, d10, d20, d30);
            RT_IBWD_STEP32(16, v01, v11, v21, v31, d01, d11, d21, d31);
#undef RT_IBWD_STEP32
        }
        _mm512_storeu_ps(dvr0, d00); _mm512_storeu_ps(dvr0 + 16, d01);
        _mm512_storeu_ps(dvr1, d10); _mm512_storeu_ps(dvr1 + 16, d11);
        _mm512_storeu_ps(dvr2, d20); _mm512_storeu_ps(dvr2 + 16, d21);
        _mm512_storeu_ps(dvr3, d30); _mm512_storeu_ps(dvr3 + 16, d31);
        p0 = p3 + (M - 4 - r);
    }
    for (; r < M - 1; ++r) {
        const float *vr = (r == 0 ? db : sb + (r - 1) * D) + d0;
        float *dvr = (r == 0 ? d_dense_b : d_sparse_b + (r - 1) * D) + d0;
        __m512 v0 = _mm512_loadu_ps(vr), v1 = _mm512_loadu_ps(vr + 16);
        __m512 d0v = _mm512_loadu_ps(dvr), d1v = _mm512_loadu_ps(dvr + 16);
        for (int64_t ci = r + 1; ci < M; ++ci) {
            __m512 g = _mm512_set1_ps(gp[p0++]);
            const float *vc = sb + (ci - 1) * D + d0;
            float *dvc = d_sparse_b + (ci - 1) * D + d0;
            d0v = _mm512_add_ps(d0v, _mm512_mul_ps(g, _mm512_loadu_ps(vc)));
            _mm512_storeu_ps(dvc, _mm512_add_ps(_mm512_loadu_ps(dvc), _mm512_mul_ps(g, v0)));
            d1v = _mm512_add_ps(d1v, _mm512_mul_ps(g, _mm512_loadu_ps(vc + 16)));
            _mm512_storeu_ps(dvc + 16, _mm512_add_ps(_mm512_loadu_ps(dvc + 16), _mm512_mul_ps(g, v1)));
        }
        _mm512_storeu_ps(dvr, d0v); _mm512_storeu_ps(dvr + 16, d1v);
    }
}

/* 4-row upper-triangular BWD on a 1..16-float masked tail slice. */
static RT_INTERACT_NOINLINE void rt_interact_bwd_tri4_d16(
    const float * __restrict__ gp, const float * __restrict__ db,
    const float * __restrict__ sb, float * __restrict__ d_dense_b,
    float * __restrict__ d_sparse_b, int64_t M, int64_t D, int64_t d0, int rem) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    __mmask16 km = (rem == 16) ? (__mmask16)0xFFFFu : (__mmask16)((1u << (unsigned)rem) - 1u);
    int64_t r = 0, p0 = 0;
#if !defined(__clang__)
#define RT_IBWD_MUL16(G, V) _mm512_maskz_mul_ps(km, (G), (V))
#else
#define RT_IBWD_MUL16(G, V) _mm512_mul_ps((G), (V))
#endif
    for (; r + 4 <= M - 1; r += 4) {
        int64_t p1 = p0 + (M - 1 - r);
        int64_t p2 = p1 + (M - 2 - r);
        int64_t p3 = p2 + (M - 3 - r);
        const float *vr0 = (r == 0 ? db : sb + (r - 1) * D) + d0;
        const float *vr1 = sb + r * D + d0;
        const float *vr2 = sb + (r + 1) * D + d0;
        const float *vr3 = sb + (r + 2) * D + d0;
        float *dvr0 = (r == 0 ? d_dense_b : d_sparse_b + (r - 1) * D) + d0;
        float *dvr1 = d_sparse_b + r * D + d0;
        float *dvr2 = d_sparse_b + (r + 1) * D + d0;
        float *dvr3 = d_sparse_b + (r + 2) * D + d0;
        __m512 v0 = _mm512_maskz_loadu_ps(km, vr0), v1 = _mm512_maskz_loadu_ps(km, vr1);
        __m512 v2 = _mm512_maskz_loadu_ps(km, vr2), v3 = _mm512_maskz_loadu_ps(km, vr3);
        __m512 d0v = _mm512_maskz_loadu_ps(km, dvr0), d1v = _mm512_maskz_loadu_ps(km, dvr1);
        __m512 d2v = _mm512_maskz_loadu_ps(km, dvr2), d3v = _mm512_maskz_loadu_ps(km, dvr3);
#define RT_IBWD_PAIR16(G, VA, VB, DA, DB) do { \
    __m512 g_ = _mm512_set1_ps((G)); \
    DA = _mm512_add_ps(DA, RT_IBWD_MUL16(g_, VB)); \
    DB = _mm512_add_ps(DB, RT_IBWD_MUL16(g_, VA)); \
} while (0)
        RT_IBWD_PAIR16(gp[p0],     v0, v1, d0v, d1v);
        RT_IBWD_PAIR16(gp[p0 + 1], v0, v2, d0v, d2v);
        RT_IBWD_PAIR16(gp[p0 + 2], v0, v3, d0v, d3v);
        RT_IBWD_PAIR16(gp[p1],     v1, v2, d1v, d2v);
        RT_IBWD_PAIR16(gp[p1 + 1], v1, v3, d1v, d3v);
        RT_IBWD_PAIR16(gp[p2],     v2, v3, d2v, d3v);
#undef RT_IBWD_PAIR16
        for (int64_t ci = r + 4, off = 0; ci < M; ++ci, ++off) {
            __m512 g0 = _mm512_set1_ps(gp[p0 + 3 + off]);
            __m512 g1 = _mm512_set1_ps(gp[p1 + 2 + off]);
            __m512 g2 = _mm512_set1_ps(gp[p2 + 1 + off]);
            __m512 g3 = _mm512_set1_ps(gp[p3 + off]);
            const float *vc = sb + (ci - 1) * D + d0;
            float *dvc = d_sparse_b + (ci - 1) * D + d0;
            __m512 vc_ = _mm512_maskz_loadu_ps(km, vc);
            __m512 dvc_ = _mm512_maskz_loadu_ps(km, dvc);
            d0v = _mm512_add_ps(d0v, RT_IBWD_MUL16(g0, vc_));
            d1v = _mm512_add_ps(d1v, RT_IBWD_MUL16(g1, vc_));
            d2v = _mm512_add_ps(d2v, RT_IBWD_MUL16(g2, vc_));
            d3v = _mm512_add_ps(d3v, RT_IBWD_MUL16(g3, vc_));
            dvc_ = _mm512_add_ps(dvc_, RT_IBWD_MUL16(g0, v0));
            dvc_ = _mm512_add_ps(dvc_, RT_IBWD_MUL16(g1, v1));
            dvc_ = _mm512_add_ps(dvc_, RT_IBWD_MUL16(g2, v2));
            dvc_ = _mm512_add_ps(dvc_, RT_IBWD_MUL16(g3, v3));
            _mm512_mask_storeu_ps(dvc, km, dvc_);
        }
        _mm512_mask_storeu_ps(dvr0, km, d0v);
        _mm512_mask_storeu_ps(dvr1, km, d1v);
        _mm512_mask_storeu_ps(dvr2, km, d2v);
        _mm512_mask_storeu_ps(dvr3, km, d3v);
        p0 = p3 + (M - 4 - r);
    }
    for (; r < M - 1; ++r) {
        const float *vr = (r == 0 ? db : sb + (r - 1) * D) + d0;
        float *dvr = (r == 0 ? d_dense_b : d_sparse_b + (r - 1) * D) + d0;
        __m512 v0 = _mm512_maskz_loadu_ps(km, vr), d0v = _mm512_maskz_loadu_ps(km, dvr);
        for (int64_t ci = r + 1; ci < M; ++ci) {
            __m512 g = _mm512_set1_ps(gp[p0++]);
            const float *vc = sb + (ci - 1) * D + d0;
            float *dvc = d_sparse_b + (ci - 1) * D + d0;
            __m512 dvc_ = _mm512_maskz_loadu_ps(km, dvc);
            d0v = _mm512_add_ps(d0v, RT_IBWD_MUL16(g, _mm512_maskz_loadu_ps(km, vc)));
            dvc_ = _mm512_add_ps(dvc_, RT_IBWD_MUL16(g, v0));
            _mm512_mask_storeu_ps(dvc, km, dvc_);
        }
        _mm512_mask_storeu_ps(dvr, km, d0v);
    }
#undef RT_IBWD_MUL16
}

#if defined(__clang__)
/* Cold Clang FP-trap-safe tail helper for M > 64 when FE_INVALID/FE_OVERFLOW are armed. */
static RT_INTERACT_NOINLINE void rt_interact_bwd_tri4_d16_trapsafe(
    const float * __restrict__ gp, const float * __restrict__ db,
    const float * __restrict__ sb, float * __restrict__ d_dense_b,
    float * __restrict__ d_sparse_b, int64_t M, int64_t D, int64_t d0, int rem) {
#pragma STDC FP_CONTRACT OFF
#pragma clang fp exceptions(strict)
    __mmask16 km = (rem == 16) ? (__mmask16)0xFFFFu : (__mmask16)((1u << (unsigned)rem) - 1u);
    int64_t r = 0, p0 = 0;
    for (; r + 4 <= M - 1; r += 4) {
        int64_t p1 = p0 + (M - 1 - r);
        int64_t p2 = p1 + (M - 2 - r);
        int64_t p3 = p2 + (M - 3 - r);
        const float *vr0 = (r == 0 ? db : sb + (r - 1) * D) + d0;
        const float *vr1 = sb + r * D + d0;
        const float *vr2 = sb + (r + 1) * D + d0;
        const float *vr3 = sb + (r + 2) * D + d0;
        float *dvr0 = (r == 0 ? d_dense_b : d_sparse_b + (r - 1) * D) + d0;
        float *dvr1 = d_sparse_b + r * D + d0;
        float *dvr2 = d_sparse_b + (r + 1) * D + d0;
        float *dvr3 = d_sparse_b + (r + 2) * D + d0;
        __m512 v0 = _mm512_maskz_loadu_ps(km, vr0), v1 = _mm512_maskz_loadu_ps(km, vr1);
        __m512 v2 = _mm512_maskz_loadu_ps(km, vr2), v3 = _mm512_maskz_loadu_ps(km, vr3);
        __m512 d0v = _mm512_maskz_loadu_ps(km, dvr0), d1v = _mm512_maskz_loadu_ps(km, dvr1);
        __m512 d2v = _mm512_maskz_loadu_ps(km, dvr2), d3v = _mm512_maskz_loadu_ps(km, dvr3);
#define RT_IBWD_PAIR16_TS(G, VA, VB, DA, DB) do { \
    __m512 g_ = _mm512_maskz_mov_ps(km, _mm512_set1_ps((G))); \
    DA = _mm512_add_ps(DA, _mm512_mul_ps(g_, VB)); \
    DB = _mm512_add_ps(DB, _mm512_mul_ps(g_, VA)); \
} while (0)
        RT_IBWD_PAIR16_TS(gp[p0],     v0, v1, d0v, d1v);
        RT_IBWD_PAIR16_TS(gp[p0 + 1], v0, v2, d0v, d2v);
        RT_IBWD_PAIR16_TS(gp[p0 + 2], v0, v3, d0v, d3v);
        RT_IBWD_PAIR16_TS(gp[p1],     v1, v2, d1v, d2v);
        RT_IBWD_PAIR16_TS(gp[p1 + 1], v1, v3, d1v, d3v);
        RT_IBWD_PAIR16_TS(gp[p2],     v2, v3, d2v, d3v);
#undef RT_IBWD_PAIR16_TS
        for (int64_t ci = r + 4, off = 0; ci < M; ++ci, ++off) {
            __m512 g0 = _mm512_maskz_mov_ps(km, _mm512_set1_ps(gp[p0 + 3 + off]));
            __m512 g1 = _mm512_maskz_mov_ps(km, _mm512_set1_ps(gp[p1 + 2 + off]));
            __m512 g2 = _mm512_maskz_mov_ps(km, _mm512_set1_ps(gp[p2 + 1 + off]));
            __m512 g3 = _mm512_maskz_mov_ps(km, _mm512_set1_ps(gp[p3 + off]));
            const float *vc = sb + (ci - 1) * D + d0;
            float *dvc = d_sparse_b + (ci - 1) * D + d0;
            __m512 vc_ = _mm512_maskz_loadu_ps(km, vc);
            __m512 dvc_ = _mm512_maskz_loadu_ps(km, dvc);
            d0v = _mm512_add_ps(d0v, _mm512_mul_ps(g0, vc_));
            d1v = _mm512_add_ps(d1v, _mm512_mul_ps(g1, vc_));
            d2v = _mm512_add_ps(d2v, _mm512_mul_ps(g2, vc_));
            d3v = _mm512_add_ps(d3v, _mm512_mul_ps(g3, vc_));
            dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g0, v0));
            dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g1, v1));
            dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g2, v2));
            dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g3, v3));
            _mm512_mask_storeu_ps(dvc, km, dvc_);
        }
        _mm512_mask_storeu_ps(dvr0, km, d0v);
        _mm512_mask_storeu_ps(dvr1, km, d1v);
        _mm512_mask_storeu_ps(dvr2, km, d2v);
        _mm512_mask_storeu_ps(dvr3, km, d3v);
        p0 = p3 + (M - 4 - r);
    }
    for (; r < M - 1; ++r) {
        const float *vr = (r == 0 ? db : sb + (r - 1) * D) + d0;
        float *dvr = (r == 0 ? d_dense_b : d_sparse_b + (r - 1) * D) + d0;
        __m512 v0 = _mm512_maskz_loadu_ps(km, vr), d0v = _mm512_maskz_loadu_ps(km, dvr);
        for (int64_t ci = r + 1; ci < M; ++ci) {
            __m512 g = _mm512_maskz_mov_ps(km, _mm512_set1_ps(gp[p0++]));
            const float *vc = sb + (ci - 1) * D + d0;
            float *dvc = d_sparse_b + (ci - 1) * D + d0;
            __m512 dvc_ = _mm512_maskz_loadu_ps(km, dvc);
            d0v = _mm512_add_ps(d0v, _mm512_mul_ps(g, _mm512_maskz_loadu_ps(km, vc)));
            dvc_ = _mm512_add_ps(dvc_, _mm512_mul_ps(g, v0));
            _mm512_mask_storeu_ps(dvc, km, dvc_);
        }
        _mm512_mask_storeu_ps(dvr, km, d0v);
    }
}

/* Cold Clang FP-trap-safe tail helper for M <= 64 when FE_INVALID/FE_OVERFLOW are armed. */
static RT_INTERACT_NOINLINE void rt_interact_bwd_sym_d16_trapsafe(
    const float * __restrict__ G_sym, const float * __restrict__ dout_b,
    const float *const * __restrict__ x_ptrs, float *const * __restrict__ dx_ptrs,
    int64_t M, int64_t d0, int rem) {
#pragma STDC FP_CONTRACT OFF
#pragma clang fp exceptions(strict)
    __mmask16 dm = (__mmask16)((1u << (unsigned)rem) - 1u);
#define RT_IBWD_ACC16_TS(A, G, X) ((A) = _mm512_add_ps((A), _mm512_mul_ps(_mm512_maskz_mov_ps(dm, _mm512_set1_ps((G))), (X))))
    int64_t i0 = 0;
    for (; i0 + 8 <= M; i0 += 8) {
        __m512 a0 = (i0 == 0) ? _mm512_maskz_loadu_ps(dm, dout_b + d0) : _mm512_setzero_ps();
        __m512 a1 = _mm512_setzero_ps(), a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
        __m512 a4 = _mm512_setzero_ps(), a5 = _mm512_setzero_ps(), a6 = _mm512_setzero_ps(), a7 = _mm512_setzero_ps();
        const float *g0 = G_sym + (i0 + 0) * M, *g1 = G_sym + (i0 + 1) * M;
        const float *g2 = G_sym + (i0 + 2) * M, *g3 = G_sym + (i0 + 3) * M;
        const float *g4 = G_sym + (i0 + 4) * M, *g5 = G_sym + (i0 + 5) * M;
        const float *g6 = G_sym + (i0 + 6) * M, *g7 = G_sym + (i0 + 7) * M;
        for (int64_t j = 0; j < i0; ++j) {
            __m512 x0 = _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0);
            RT_IBWD_ACC16_TS(a0, g0[j], x0); RT_IBWD_ACC16_TS(a1, g1[j], x0);
            RT_IBWD_ACC16_TS(a2, g2[j], x0); RT_IBWD_ACC16_TS(a3, g3[j], x0);
            RT_IBWD_ACC16_TS(a4, g4[j], x0); RT_IBWD_ACC16_TS(a5, g5[j], x0);
            RT_IBWD_ACC16_TS(a6, g6[j], x0); RT_IBWD_ACC16_TS(a7, g7[j], x0);
        }
        for (int64_t j = i0; j < i0 + 8; ++j) {
            __m512 x0 = _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0);
            int diag = (int)(j - i0);
            if (diag != 0) RT_IBWD_ACC16_TS(a0, g0[j], x0);
            if (diag != 1) RT_IBWD_ACC16_TS(a1, g1[j], x0);
            if (diag != 2) RT_IBWD_ACC16_TS(a2, g2[j], x0);
            if (diag != 3) RT_IBWD_ACC16_TS(a3, g3[j], x0);
            if (diag != 4) RT_IBWD_ACC16_TS(a4, g4[j], x0);
            if (diag != 5) RT_IBWD_ACC16_TS(a5, g5[j], x0);
            if (diag != 6) RT_IBWD_ACC16_TS(a6, g6[j], x0);
            if (diag != 7) RT_IBWD_ACC16_TS(a7, g7[j], x0);
        }
        for (int64_t j = i0 + 8; j < M; ++j) {
            __m512 x0 = _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0);
            RT_IBWD_ACC16_TS(a0, g0[j], x0); RT_IBWD_ACC16_TS(a1, g1[j], x0);
            RT_IBWD_ACC16_TS(a2, g2[j], x0); RT_IBWD_ACC16_TS(a3, g3[j], x0);
            RT_IBWD_ACC16_TS(a4, g4[j], x0); RT_IBWD_ACC16_TS(a5, g5[j], x0);
            RT_IBWD_ACC16_TS(a6, g6[j], x0); RT_IBWD_ACC16_TS(a7, g7[j], x0);
        }
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 0] + d0, dm, a0);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 1] + d0, dm, a1);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 2] + d0, dm, a2);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 3] + d0, dm, a3);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 4] + d0, dm, a4);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 5] + d0, dm, a5);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 6] + d0, dm, a6);
        _mm512_mask_storeu_ps(dx_ptrs[i0 + 7] + d0, dm, a7);
    }
    for (; i0 < M; ++i0) {
        __m512 a0 = (i0 == 0) ? _mm512_maskz_loadu_ps(dm, dout_b + d0) : _mm512_setzero_ps();
        const float *gi = G_sym + i0 * M;
        for (int64_t j = 0; j < M; ++j) {
            if (j == i0) continue;
            RT_IBWD_ACC16_TS(a0, gi[j], _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0));
        }
        _mm512_mask_storeu_ps(dx_ptrs[i0] + d0, dm, a0);
    }
#undef RT_IBWD_ACC16_TS
}
#endif
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif
#endif
#ifdef RT_INTERACT_NOINLINE
#undef RT_INTERACT_NOINLINE
#endif

#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC push_options
#pragma GCC optimize ("fp-contract=off")
#endif
static void rt_interact_dot_bwd_worker(void *vctx, int tid, int nthreads) {
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#endif
    const RtInteractBwdCtx *c = (const RtInteractBwdCtx *)vctx;
    int64_t B = c->B, T = c->T, D = c->D, out_dim = c->out_dim;
    int64_t M = T + 1;
    int64_t chunk = (B + nthreads - 1) / nthreads;
    int64_t b_start = (int64_t)tid * chunk;
    int64_t b_end = b_start + chunk;
    if (b_end > B) b_end = B;
    if (b_start >= b_end || D == 0) return;

    float *d_dense_all = c->out_packed;
    float *d_sparse_all = c->out_packed + c->dense_n;

#if defined(__AVX512F__)
    /* For M <= 64 (covers all standard RecSys feature counts, e.g. F = 26 -> M = 27),
     * materialize symmetric G_sym[M][M] on stack and compute dX = G_sym @ X in 8-row
     * register-blocked strips, skipping diagonal j == i. Accumulates every output row in
     * exact ascending j order with non-contracted mul+add (bit-identical to the pair loop)
     * while writing each dX row ONCE and sharing X[j] loads across 8 output rows. */
    _Alignas(64) float G_sym[64 * 64];
    const float *x_ptrs[64];
    float *dx_ptrs[64];
#if defined(__clang__)
    const bool fp_traps = rt_interact_fp_traps_enabled();
#endif
#endif

    for (int64_t b = b_start; b < b_end; ++b) {
        const float *dout_b = c->dout + b * out_dim;
        const float *db = c->dense + b * D;
        float *d_dense_b = d_dense_all + b * D;

        if (T == 0) {
            memcpy(d_dense_b, dout_b, (size_t)D * sizeof(float));
            continue;
        }

        const float *sb = c->sparse + b * T * D;
        float *d_sparse_b = d_sparse_all + b * T * D;
        const float *gp = dout_b + D;

#if defined(__AVX512F__)
        if (M <= 64) {
            int64_t p = 0;
                for (int64_t r = 0; r < M; ++r) {
                G_sym[r * M + r] = 0.0f;
                for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                    float g = gp[p++];
                    G_sym[r * M + c_idx] = g;
                    G_sym[c_idx * M + r] = g;
                }
            }
            x_ptrs[0] = db;
            dx_ptrs[0] = d_dense_b;
            for (int64_t i = 1; i < M; ++i) {
                x_ptrs[i] = sb + (i - 1) * D;
                dx_ptrs[i] = d_sparse_b + (i - 1) * D;
            }

            /* 32-column strips (2 ZMMs x 8 rows = 16 ZMM accumulators). */
            int64_t d0 = 0;
            for (; d0 + 32 <= D; d0 += 32) {
                int64_t i0 = 0;
                for (; i0 + 8 <= M; i0 += 8) {
                    __m512 a00 = (i0 == 0) ? _mm512_loadu_ps(dout_b + d0) : _mm512_setzero_ps();
                    __m512 a01 = (i0 == 0) ? _mm512_loadu_ps(dout_b + d0 + 16) : _mm512_setzero_ps();
                    __m512 a10 = _mm512_setzero_ps(), a11 = _mm512_setzero_ps();
                    __m512 a20 = _mm512_setzero_ps(), a21 = _mm512_setzero_ps();
                    __m512 a30 = _mm512_setzero_ps(), a31 = _mm512_setzero_ps();
                    __m512 a40 = _mm512_setzero_ps(), a41 = _mm512_setzero_ps();
                    __m512 a50 = _mm512_setzero_ps(), a51 = _mm512_setzero_ps();
                    __m512 a60 = _mm512_setzero_ps(), a61 = _mm512_setzero_ps();
                    __m512 a70 = _mm512_setzero_ps(), a71 = _mm512_setzero_ps();
                    const float *g0 = G_sym + (i0 + 0) * M, *g1 = G_sym + (i0 + 1) * M;
                    const float *g2 = G_sym + (i0 + 2) * M, *g3 = G_sym + (i0 + 3) * M;
                    const float *g4 = G_sym + (i0 + 4) * M, *g5 = G_sym + (i0 + 5) * M;
                    const float *g6 = G_sym + (i0 + 6) * M, *g7 = G_sym + (i0 + 7) * M;
                    for (int64_t j = 0; j < i0; ++j) {
                        __m512 x0 = _mm512_loadu_ps(x_ptrs[j] + d0);
                        __m512 x1 = _mm512_loadu_ps(x_ptrs[j] + d0 + 16);
                        __m512 vg;
                        vg = _mm512_set1_ps(g0[j]); a00 = _mm512_add_ps(a00, _mm512_mul_ps(vg, x0)); a01 = _mm512_add_ps(a01, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g1[j]); a10 = _mm512_add_ps(a10, _mm512_mul_ps(vg, x0)); a11 = _mm512_add_ps(a11, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g2[j]); a20 = _mm512_add_ps(a20, _mm512_mul_ps(vg, x0)); a21 = _mm512_add_ps(a21, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g3[j]); a30 = _mm512_add_ps(a30, _mm512_mul_ps(vg, x0)); a31 = _mm512_add_ps(a31, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g4[j]); a40 = _mm512_add_ps(a40, _mm512_mul_ps(vg, x0)); a41 = _mm512_add_ps(a41, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g5[j]); a50 = _mm512_add_ps(a50, _mm512_mul_ps(vg, x0)); a51 = _mm512_add_ps(a51, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g6[j]); a60 = _mm512_add_ps(a60, _mm512_mul_ps(vg, x0)); a61 = _mm512_add_ps(a61, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g7[j]); a70 = _mm512_add_ps(a70, _mm512_mul_ps(vg, x0)); a71 = _mm512_add_ps(a71, _mm512_mul_ps(vg, x1));
                    }
                    for (int64_t j = i0; j < i0 + 8; ++j) {
                        __m512 x0 = _mm512_loadu_ps(x_ptrs[j] + d0);
                        __m512 x1 = _mm512_loadu_ps(x_ptrs[j] + d0 + 16);
                        int diag = (int)(j - i0);
                        __m512 vg;
                        if (diag != 0) { vg = _mm512_set1_ps(g0[j]); a00 = _mm512_add_ps(a00, _mm512_mul_ps(vg, x0)); a01 = _mm512_add_ps(a01, _mm512_mul_ps(vg, x1)); }
                        if (diag != 1) { vg = _mm512_set1_ps(g1[j]); a10 = _mm512_add_ps(a10, _mm512_mul_ps(vg, x0)); a11 = _mm512_add_ps(a11, _mm512_mul_ps(vg, x1)); }
                        if (diag != 2) { vg = _mm512_set1_ps(g2[j]); a20 = _mm512_add_ps(a20, _mm512_mul_ps(vg, x0)); a21 = _mm512_add_ps(a21, _mm512_mul_ps(vg, x1)); }
                        if (diag != 3) { vg = _mm512_set1_ps(g3[j]); a30 = _mm512_add_ps(a30, _mm512_mul_ps(vg, x0)); a31 = _mm512_add_ps(a31, _mm512_mul_ps(vg, x1)); }
                        if (diag != 4) { vg = _mm512_set1_ps(g4[j]); a40 = _mm512_add_ps(a40, _mm512_mul_ps(vg, x0)); a41 = _mm512_add_ps(a41, _mm512_mul_ps(vg, x1)); }
                        if (diag != 5) { vg = _mm512_set1_ps(g5[j]); a50 = _mm512_add_ps(a50, _mm512_mul_ps(vg, x0)); a51 = _mm512_add_ps(a51, _mm512_mul_ps(vg, x1)); }
                        if (diag != 6) { vg = _mm512_set1_ps(g6[j]); a60 = _mm512_add_ps(a60, _mm512_mul_ps(vg, x0)); a61 = _mm512_add_ps(a61, _mm512_mul_ps(vg, x1)); }
                        if (diag != 7) { vg = _mm512_set1_ps(g7[j]); a70 = _mm512_add_ps(a70, _mm512_mul_ps(vg, x0)); a71 = _mm512_add_ps(a71, _mm512_mul_ps(vg, x1)); }
                    }
                    for (int64_t j = i0 + 8; j < M; ++j) {
                        __m512 x0 = _mm512_loadu_ps(x_ptrs[j] + d0);
                        __m512 x1 = _mm512_loadu_ps(x_ptrs[j] + d0 + 16);
                        __m512 vg;
                        vg = _mm512_set1_ps(g0[j]); a00 = _mm512_add_ps(a00, _mm512_mul_ps(vg, x0)); a01 = _mm512_add_ps(a01, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g1[j]); a10 = _mm512_add_ps(a10, _mm512_mul_ps(vg, x0)); a11 = _mm512_add_ps(a11, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g2[j]); a20 = _mm512_add_ps(a20, _mm512_mul_ps(vg, x0)); a21 = _mm512_add_ps(a21, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g3[j]); a30 = _mm512_add_ps(a30, _mm512_mul_ps(vg, x0)); a31 = _mm512_add_ps(a31, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g4[j]); a40 = _mm512_add_ps(a40, _mm512_mul_ps(vg, x0)); a41 = _mm512_add_ps(a41, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g5[j]); a50 = _mm512_add_ps(a50, _mm512_mul_ps(vg, x0)); a51 = _mm512_add_ps(a51, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g6[j]); a60 = _mm512_add_ps(a60, _mm512_mul_ps(vg, x0)); a61 = _mm512_add_ps(a61, _mm512_mul_ps(vg, x1));
                        vg = _mm512_set1_ps(g7[j]); a70 = _mm512_add_ps(a70, _mm512_mul_ps(vg, x0)); a71 = _mm512_add_ps(a71, _mm512_mul_ps(vg, x1));
                    }
                    _mm512_storeu_ps(dx_ptrs[i0 + 0] + d0, a00); _mm512_storeu_ps(dx_ptrs[i0 + 0] + d0 + 16, a01);
                    _mm512_storeu_ps(dx_ptrs[i0 + 1] + d0, a10); _mm512_storeu_ps(dx_ptrs[i0 + 1] + d0 + 16, a11);
                    _mm512_storeu_ps(dx_ptrs[i0 + 2] + d0, a20); _mm512_storeu_ps(dx_ptrs[i0 + 2] + d0 + 16, a21);
                    _mm512_storeu_ps(dx_ptrs[i0 + 3] + d0, a30); _mm512_storeu_ps(dx_ptrs[i0 + 3] + d0 + 16, a31);
                    _mm512_storeu_ps(dx_ptrs[i0 + 4] + d0, a40); _mm512_storeu_ps(dx_ptrs[i0 + 4] + d0 + 16, a41);
                    _mm512_storeu_ps(dx_ptrs[i0 + 5] + d0, a50); _mm512_storeu_ps(dx_ptrs[i0 + 5] + d0 + 16, a51);
                    _mm512_storeu_ps(dx_ptrs[i0 + 6] + d0, a60); _mm512_storeu_ps(dx_ptrs[i0 + 6] + d0 + 16, a61);
                    _mm512_storeu_ps(dx_ptrs[i0 + 7] + d0, a70); _mm512_storeu_ps(dx_ptrs[i0 + 7] + d0 + 16, a71);
                }
                for (; i0 < M; ++i0) {
                    __m512 a0 = (i0 == 0) ? _mm512_loadu_ps(dout_b + d0) : _mm512_setzero_ps();
                    __m512 a1 = (i0 == 0) ? _mm512_loadu_ps(dout_b + d0 + 16) : _mm512_setzero_ps();
                    const float *gi = G_sym + i0 * M;
                    for (int64_t j = 0; j < M; ++j) {
                        if (j == i0) continue;
                        __m512 vg = _mm512_set1_ps(gi[j]);
                        a0 = _mm512_add_ps(a0, _mm512_mul_ps(vg, _mm512_loadu_ps(x_ptrs[j] + d0)));
                        a1 = _mm512_add_ps(a1, _mm512_mul_ps(vg, _mm512_loadu_ps(x_ptrs[j] + d0 + 16)));
                    }
                    _mm512_storeu_ps(dx_ptrs[i0] + d0, a0);
                    _mm512_storeu_ps(dx_ptrs[i0] + d0 + 16, a1);
                }
            }
            /* Remaining 1..31 columns in 16-column masked strips (handles D = 16 and arbitrary D). */
#if !defined(__clang__)
#define RT_IBWD_ACC16(A, M, G, X) ((A) = _mm512_add_ps((A), _mm512_maskz_mul_ps((M), _mm512_set1_ps((G)), (X))))
#else
#define RT_IBWD_ACC16(A, M, G, X) ((A) = _mm512_add_ps((A), _mm512_mul_ps(_mm512_set1_ps((G)), (X))))
#endif
            for (; d0 < D; d0 += 16) {
                int rem = (D - d0 < 16) ? (int)(D - d0) : 16;
#if defined(__clang__)
                if (__builtin_expect(fp_traps && rem < 16, 0)) {
                    rt_interact_bwd_sym_d16_trapsafe(G_sym, dout_b, x_ptrs, dx_ptrs, M, d0, rem);
                    continue;
                }
#endif
                __mmask16 dm = (rem >= 16) ? (__mmask16)0xFFFFu : (__mmask16)((1u << (unsigned)rem) - 1u);
                int64_t i0 = 0;
                for (; i0 + 8 <= M; i0 += 8) {
                    __m512 a0 = (i0 == 0) ? _mm512_maskz_loadu_ps(dm, dout_b + d0) : _mm512_setzero_ps();
                    __m512 a1 = _mm512_setzero_ps(), a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
                    __m512 a4 = _mm512_setzero_ps(), a5 = _mm512_setzero_ps(), a6 = _mm512_setzero_ps(), a7 = _mm512_setzero_ps();
                    const float *g0 = G_sym + (i0 + 0) * M, *g1 = G_sym + (i0 + 1) * M;
                    const float *g2 = G_sym + (i0 + 2) * M, *g3 = G_sym + (i0 + 3) * M;
                    const float *g4 = G_sym + (i0 + 4) * M, *g5 = G_sym + (i0 + 5) * M;
                    const float *g6 = G_sym + (i0 + 6) * M, *g7 = G_sym + (i0 + 7) * M;
                    for (int64_t j = 0; j < i0; ++j) {
                        __m512 x0 = _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0);
                        RT_IBWD_ACC16(a0, dm, g0[j], x0);
                        RT_IBWD_ACC16(a1, dm, g1[j], x0);
                        RT_IBWD_ACC16(a2, dm, g2[j], x0);
                        RT_IBWD_ACC16(a3, dm, g3[j], x0);
                        RT_IBWD_ACC16(a4, dm, g4[j], x0);
                        RT_IBWD_ACC16(a5, dm, g5[j], x0);
                        RT_IBWD_ACC16(a6, dm, g6[j], x0);
                        RT_IBWD_ACC16(a7, dm, g7[j], x0);
                    }
                    for (int64_t j = i0; j < i0 + 8; ++j) {
                        __m512 x0 = _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0);
                        int diag = (int)(j - i0);
                        if (diag != 0) RT_IBWD_ACC16(a0, dm, g0[j], x0);
                        if (diag != 1) RT_IBWD_ACC16(a1, dm, g1[j], x0);
                        if (diag != 2) RT_IBWD_ACC16(a2, dm, g2[j], x0);
                        if (diag != 3) RT_IBWD_ACC16(a3, dm, g3[j], x0);
                        if (diag != 4) RT_IBWD_ACC16(a4, dm, g4[j], x0);
                        if (diag != 5) RT_IBWD_ACC16(a5, dm, g5[j], x0);
                        if (diag != 6) RT_IBWD_ACC16(a6, dm, g6[j], x0);
                        if (diag != 7) RT_IBWD_ACC16(a7, dm, g7[j], x0);
                    }
                    for (int64_t j = i0 + 8; j < M; ++j) {
                        __m512 x0 = _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0);
                        RT_IBWD_ACC16(a0, dm, g0[j], x0);
                        RT_IBWD_ACC16(a1, dm, g1[j], x0);
                        RT_IBWD_ACC16(a2, dm, g2[j], x0);
                        RT_IBWD_ACC16(a3, dm, g3[j], x0);
                        RT_IBWD_ACC16(a4, dm, g4[j], x0);
                        RT_IBWD_ACC16(a5, dm, g5[j], x0);
                        RT_IBWD_ACC16(a6, dm, g6[j], x0);
                        RT_IBWD_ACC16(a7, dm, g7[j], x0);
                    }
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 0] + d0, dm, a0);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 1] + d0, dm, a1);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 2] + d0, dm, a2);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 3] + d0, dm, a3);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 4] + d0, dm, a4);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 5] + d0, dm, a5);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 6] + d0, dm, a6);
                    _mm512_mask_storeu_ps(dx_ptrs[i0 + 7] + d0, dm, a7);
                }
                for (; i0 < M; ++i0) {
                    __m512 a0 = (i0 == 0) ? _mm512_maskz_loadu_ps(dm, dout_b + d0) : _mm512_setzero_ps();
                    const float *gi = G_sym + i0 * M;
                    for (int64_t j = 0; j < M; ++j) {
                        if (j == i0) continue;
                        RT_IBWD_ACC16(a0, dm, gi[j], _mm512_maskz_loadu_ps(dm, x_ptrs[j] + d0));
                    }
                    _mm512_mask_storeu_ps(dx_ptrs[i0] + d0, dm, a0);
                }
            }
#undef RT_IBWD_ACC16
            continue;
        }
#endif

        memcpy(d_dense_b, dout_b, (size_t)D * sizeof(float));
        memset(d_sparse_b, 0, (size_t)(T * D) * sizeof(float));

#if defined(__AVX512F__)
        int64_t d0 = 0;
        for (; d0 + 32 <= D; d0 += 32) {
            rt_interact_bwd_tri4_d32(gp, db, sb, d_dense_b, d_sparse_b, M, D, d0);
        }
        for (; d0 < D; d0 += 16) {
            int rem = (D - d0 < 16) ? (int)(D - d0) : 16;
#if defined(__clang__)
            if (__builtin_expect(fp_traps && rem < 16, 0)) {
                rt_interact_bwd_tri4_d16_trapsafe(gp, db, sb, d_dense_b, d_sparse_b, M, D, d0, rem);
            } else {
                rt_interact_bwd_tri4_d16(gp, db, sb, d_dense_b, d_sparse_b, M, D, d0, rem);
            }
#else
            rt_interact_bwd_tri4_d16(gp, db, sb, d_dense_b, d_sparse_b, M, D, d0, rem);
#endif
        }
        continue;
#else
        int64_t p = 0;
        for (int64_t r = 0; r < M - 1; ++r) {
            const float *vr = (r == 0) ? db : (sb + (r - 1) * D);
            float *dvr = (r == 0) ? d_dense_b : (d_sparse_b + (r - 1) * D);
            for (int64_t c_idx = r + 1; c_idx < M; ++c_idx) {
                float g = gp[p++];
                const float *vc = sb + (c_idx - 1) * D;
                float *dvc = d_sparse_b + (c_idx - 1) * D;
                for (int64_t d = 0; d < D; ++d) {
                    dvr[d] = dvr[d] + g * vc[d];
                    dvc[d] = dvc[d] + g * vr[d];
                }
            }
        }
#endif
    }
}
#if defined(__GNUC__) && !defined(__clang__)
#pragma GCC pop_options
#endif

static bool rt_op_interact_dot_bwd(RtState *st, const RtSlot *dout,
                                   const RtSlot *dense, const RtSlot *sparse,
                                   int64_t B, int64_t T, int64_t D,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (dout && dout->is_cuda) || (dense && dense->is_cuda) || (sparse && sparse->is_cuda)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "CPU INTERACT_DOT_BWD not supported on CUDA backend");
    }
    if (!dout || !dense || !sparse) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale INTERACT_DOT_BWD handle");
    }
    if (dout->dtype != DT_F32 || dense->dtype != DT_F32 || sparse->dtype != DT_F32) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_BWD requires f32 inputs");
    }
    int64_t P = 0, out_dim = 0, dense_n = 0, sparse_n = 0, dout_n = 0, packed_n = 0;
    if (!rt_interact_compute_dims(B, T, D, &P, &out_dim, &dense_n, &sparse_n, &dout_n) ||
        __builtin_add_overflow(dense_n, sparse_n, &packed_n)) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "INTERACT_DOT_BWD invalid or overflowing dims");
    }
    if (dout->numel < dout_n || dense->numel < dense_n || sparse->numel < sparse_n) {
        return rt_op_err(errcode, errbuf, errsz, "ERR_RANGE", "INTERACT_DOT_BWD input tensor too small");
    }

    int slot = rt_alloc_slot_ex(st, DT_F32, packed_n, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ERR_OOM", "");
    if (packed_n == 0) return true;

    RtInteractBwdCtx ctx;
    ctx.dout = (const float *)dout->host_ptr;
    ctx.dense = (const float *)dense->host_ptr;
    ctx.sparse = (const float *)sparse->host_ptr;
    ctx.out_packed = (float *)st->slots[slot].host_ptr;
    ctx.B = B;
    ctx.T = T;
    ctx.D = D;
    ctx.P = P;
    ctx.out_dim = out_dim;
    ctx.dense_n = dense_n;

    int nt = rt_interact_choose_threads(st, B, out_dim, D);
    rt_pool_run(&st->pool, nt, rt_interact_dot_bwd_worker, &ctx);
    return true;
}

#endif /* ALIEN_ML_RT_INTERACT_OPS_H */
