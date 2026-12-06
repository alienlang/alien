#ifndef ALIEN_ML_RT_CPU_FUSED_OPS_H
#define ALIEN_ML_RT_CPU_FUSED_OPS_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * CPU Fused Operators (CR1-W3):
 *   1. GEMM_EPI       : C = act(A @ B (+ bias broadcast) (+ residual))
 *                       with tile-hot epilogue reusing rt_gemm_f32_tile and
 *                       rt_gemv_f32_nrange (bit-identical to unfused f32 ops).
 *   2. LAYERNORM_FWD  : two-pass f32 LayerNorm with an f64 fallback.
 *   3. LAYERNORM_BWD  : fused LayerNorm backward packing [dx, dw(, db)] with
 *                       deterministic fixed-block reduction for dw/db.
 *   4. EW_CHAIN       : single-pass L1-blocked f32 unary/binary-with-scalar
 *                       elementwise chain fusion (up to 16 ops).
 * ------------------------------------------------------------------------- */

typedef enum {
    RT_EPI_NONE = 0,
    RT_EPI_RELU = 1,
    RT_EPI_SILU = 2,
    RT_EPI_GELU_ERF = 3,
    RT_EPI_GELU_TANH = 4,
    RT_EPI_SIGMOID = 5,
    RT_EPI_RELU_BWD = 6
} RtGemmEpiAct;

static inline bool rt_parse_gemm_epi_act(const char *s, RtGemmEpiAct *out) {
    if (!s || !out) return false;
    if (strcmp(s, "none") == 0) { *out = RT_EPI_NONE; return true; }
    if (strcmp(s, "relu") == 0) { *out = RT_EPI_RELU; return true; }
    if (strcmp(s, "silu") == 0) { *out = RT_EPI_SILU; return true; }
    if (strcmp(s, "gelu") == 0 || strcmp(s, "gelu_erf") == 0) { *out = RT_EPI_GELU_ERF; return true; }
    if (strcmp(s, "gelu_tanh") == 0) { *out = RT_EPI_GELU_TANH; return true; }
    if (strcmp(s, "sigmoid") == 0) { *out = RT_EPI_SIGMOID; return true; }
    if (strcmp(s, "relu_bwd") == 0) { *out = RT_EPI_RELU_BWD; return true; }
    return false;
}

/* gelu_tanh(x) = 0.5 * x * (1 + tanh(sqrt(2 / pi) * (x + 0.044715 * x^3))) with the lane-wise tanh, so
 * it equals that composition of eager f32 ops bit for bit for every finite x (gelu_tanh(-inf) is the
 * limit 0). Beyond |x| = 10 the tanh argument exceeds 43, where tanhf is exactly +-1 and the result is
 * exactly x or -0.0: this returns those (and NaN unchanged, the limit 0 at -Inf) from the bits alone,
 * with no FP compare and no x^3 (which overflows past 6.9e12), so +-Inf, +-FLT_MAX and NaN raise no
 * FE_INVALID / FE_OVERFLOW. Meaningful only for |x| > 10 or NaN. */
static inline float rt_gelu_tanh_edge_f32(float x) {
    uint32_t u = rt_f32_bits(x), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u || !(u >> 31)) return x;
    return ax == 0x7f800000u ? 0.0f : -0.0f;
}

#if defined(__AVX512F__)
/* gelu_tanh of 16 lanes; a lane's result is meaningful only for |x| <= 10. */
static inline __m512 rt_avx512_gelu_tanh_poly_ps(__m512 vx) {
    __m512 x3 = _mm512_mul_ps(_mm512_mul_ps(vx, vx), vx);
    __m512 inner = _mm512_mul_ps(_mm512_set1_ps(0.7978845608028654f),
                                 _mm512_add_ps(vx, _mm512_mul_ps(_mm512_set1_ps(0.044715f), x3)));
    return _mm512_mul_ps(_mm512_mul_ps(_mm512_set1_ps(0.5f), vx),
                         _mm512_add_ps(_mm512_set1_ps(1.0f), rt_avx512_tanh_ps(inner)));
}

/* Lane-wise gelu_tanh (see rt_avx512_silu_ps): |x| > 10 and NaN lanes take rt_gelu_tanh_edge_f32. */
static inline __m512 rt_avx512_gelu_tanh_ps(__m512 vx) {
    __mmask16 bad = rt_avx512_out_of_range(vx, 10.0f);
    if (__builtin_expect(bad == 0, 1)) return rt_avx512_gelu_tanh_poly_ps(vx);
    return rt_avx512_bad_lanes_ps(vx, bad, rt_avx512_gelu_tanh_poly_ps, rt_gelu_tanh_edge_f32);
}
#endif

/* Scalar gelu_tanh equal to one lane of rt_avx512_gelu_tanh_ps; without AVX-512 the formula with the
 * libm tanh for |x| <= 10. */
static inline float rt_gelu_tanh_f32(float x) {
    if (rt_f32_abs_bits(x) > rt_f32_abs_bits(10.0f)) return rt_gelu_tanh_edge_f32(x);
#if defined(__AVX512F__)
    return _mm_cvtss_f32(_mm512_castps512_ps128(rt_avx512_gelu_tanh_poly_ps(_mm512_set1_ps(x))));
#else
    float x3 = x * x * x;
    float inner = 0.7978845608028654f * (x + 0.044715f * x3);
    return 0.5f * x * (1.0f + rt_tanh_f32(inner));
#endif
}

/* Applies activation in-place to contiguous flat f32 slice [0, n) through the lane-wise kernels of
 * rt_op_ew_unary, so the result never depends on where the slice starts or how a caller tiles it. */
static void rt_gemm_epi_act_flat_f32(float * __restrict__ p, int64_t n, RtGemmEpiAct act) {
    switch (act) {
        case RT_EPI_NONE:
        case RT_EPI_RELU_BWD:
            return;
        case RT_EPI_RELU:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_relu_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_relu_f32(p[i]);
#endif
            return;
        case RT_EPI_SIGMOID:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_sigmoid_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_sigmoid_f32(p[i]);
#endif
            return;
        case RT_EPI_SILU:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_silu_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_silu_f32(p[i]);
#endif
            return;
        case RT_EPI_GELU_ERF:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_gelu_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_gelu_f32(p[i]);
#endif
            return;
        case RT_EPI_GELU_TANH:
#if defined(__AVX512F__)
            rt_avx512_map_ps(p, p, n, rt_avx512_gelu_tanh_ps);
#else
            for (int64_t i = 0; i < n; ++i) p[i] = rt_gelu_tanh_f32(p[i]);
#endif
            return;
    }
}

/* Applies tile-hot epilogue to C[m0..m1, n0..n1):
 *   1. If act == RT_EPI_RELU_BWD: C[r,c] = (res[r,c] <= 0.0f) ? 0.0f : C[r,c]
 *   2. Else: optional + bias[c], then optional + res[r,c], then optional act. The activation
 *      kernels are lane-wise, so applying them per tile row equals one flat pass over C. */
static void rt_gemm_epi_apply_tile(float * __restrict__ C,
                                   const float * __restrict__ bias,
                                   const float * __restrict__ res,
                                   int64_t N, int64_t m0, int64_t m1,
                                   int64_t n0, int64_t n1,
                                   RtGemmEpiAct act) {
    if (act == RT_EPI_RELU_BWD) {
        for (int64_t r = m0; r < m1; ++r) {
            float * __restrict__ cr = C + r * N + n0;
            const float * __restrict__ zr = res + r * N + n0;
            int64_t nc = n1 - n0;
            int64_t j = 0;
#if defined(__AVX512F__)
            __m512 vzero = _mm512_setzero_ps();
            for (; j + 16 <= nc; j += 16) {
                __m512 vc = _mm512_loadu_ps(cr + j);
                __m512 vz = _mm512_loadu_ps(zr + j);
                __mmask16 m = rt_avx512_le_zero_mask_ps(vz);
                _mm512_storeu_ps(cr + j, _mm512_mask_mov_ps(vc, m, vzero));
            }
#endif
            for (; j < nc; ++j) {
                if (rt_f32_le_zero(zr[j])) cr[j] = 0.0f;
            }
        }
        return;
    }

    int64_t nc = n1 - n0;
    for (int64_t r = m0; r < m1; ++r) {
        float * __restrict__ cr = C + r * N + n0;
        const float * __restrict__ br = bias ? (bias + n0) : NULL;
        const float * __restrict__ rr = res ? (res + r * N + n0) : NULL;
        int64_t j = 0;
#if defined(__AVX512F__)
        if (act == RT_EPI_RELU) {
            for (; j + 16 <= nc; j += 16) {
                __m512 v = _mm512_loadu_ps(cr + j);
                if (br) v = _mm512_add_ps(v, _mm512_loadu_ps(br + j));
                if (rr) v = _mm512_add_ps(v, _mm512_loadu_ps(rr + j));
                _mm512_storeu_ps(cr + j, rt_avx512_relu_ps(v));
            }
            for (; j < nc; ++j) {
                float v = cr[j];
                if (br) v += br[j];
                if (rr) v += rr[j];
                cr[j] = rt_relu_f32(v);
            }
            continue;
        }
        if (act != RT_EPI_NONE) {
            __m512 (*kern)(__m512) =
                act == RT_EPI_SIGMOID ? rt_avx512_sigmoid_ps :
                act == RT_EPI_SILU ? rt_avx512_silu_ps :
                act == RT_EPI_GELU_ERF ? rt_avx512_gelu_ps :
                rt_avx512_gelu_tanh_ps;
            for (; j + 16 <= nc; j += 16) {
                __m512 v = _mm512_loadu_ps(cr + j);
                if (br) v = _mm512_add_ps(v, _mm512_loadu_ps(br + j));
                if (rr) v = _mm512_add_ps(v, _mm512_loadu_ps(rr + j));
                _mm512_storeu_ps(cr + j, kern(v));
            }
            if (j < nc) {
                int64_t t = j;
                if (br && rr) {
                    for (; t < nc; ++t) cr[t] = (cr[t] + br[t]) + rr[t];
                } else if (br) {
                    for (; t < nc; ++t) cr[t] += br[t];
                } else if (rr) {
                    for (; t < nc; ++t) cr[t] += rr[t];
                }
                rt_avx512_map_ps(cr + j, cr + j, nc - j, kern);
            }
            continue;
        }
        if (br && rr) {
            for (; j + 16 <= nc; j += 16) {
                __m512 v = _mm512_add_ps(_mm512_loadu_ps(cr + j), _mm512_loadu_ps(br + j));
                v = _mm512_add_ps(v, _mm512_loadu_ps(rr + j));
                _mm512_storeu_ps(cr + j, v);
            }
        } else if (br) {
            for (; j + 16 <= nc; j += 16) {
                _mm512_storeu_ps(cr + j, _mm512_add_ps(_mm512_loadu_ps(cr + j), _mm512_loadu_ps(br + j)));
            }
        } else if (rr) {
            for (; j + 16 <= nc; j += 16) {
                _mm512_storeu_ps(cr + j, _mm512_add_ps(_mm512_loadu_ps(cr + j), _mm512_loadu_ps(rr + j)));
            }
        }
#endif
        if (br && rr) {
            for (; j < nc; ++j) cr[j] = (cr[j] + br[j]) + rr[j];
        } else if (br) {
            for (; j < nc; ++j) cr[j] += br[j];
        } else if (rr) {
            for (; j < nc; ++j) cr[j] += rr[j];
        }
        if (act != RT_EPI_NONE) rt_gemm_epi_act_flat_f32(cr, nc, act);
    }
}

typedef struct {
    const float *A;
    const float *B;
    const float *bias;
    const float *res;
    float *C;
    int64_t M, N, K;
    bool trans_a, trans_b;
    int64_t n_unit;
    RtGemmEpiAct act;
} RtGemmEpiPoolCtx;

static void rt_gemm_epi_gemv_pool_task(void *ctx, int tid, int nthreads) {
    RtGemmEpiPoolCtx *c = (RtGemmEpiPoolCtx *)ctx;
    const int64_t unit = 16;
    int64_t units = (c->N + unit - 1) / unit;
    int64_t base = units / nthreads, rem = units % nthreads;
    int64_t u0 = (int64_t)tid * base + (tid < rem ? tid : rem);
    int64_t n0 = u0 * unit;
    int64_t n1 = (u0 + base + (tid < rem ? 1 : 0)) * unit;
    if (n1 > c->N) n1 = c->N;
    if (n0 >= n1) return;
    rt_gemv_f32_nrange(c->A, c->B, c->C, c->N, c->K, c->trans_b, n0, n1);
    rt_gemm_epi_apply_tile(c->C, c->bias, c->res, c->N, 0, 1, n0, n1, c->act);
}

static void rt_gemm_epi_run_block_tiled(const RtGemmEpiPoolCtx *c,
                                        int64_t m0, int64_t m1,
                                        int64_t n0, int64_t n1) {
    int64_t nc = n1 - n0;
    /* Keep C strip <= 512 KiB (L2-hot) in multiples of MC=64 rows while amortizing packB. */
    int64_t mb_step = 256;
    if (nc > 512) {
        int64_t rows = (512 * 1024) / (4 * nc);
        rows = (rows / 64) * 64;
        mb_step = rows >= 64 ? rows : 64;
    }
    for (int64_t mb = m0; mb < m1; mb += mb_step) {
        int64_t mb1 = mb + mb_step;
        if (mb1 > m1) mb1 = m1;
#if defined(__AVX512F__)
        if (rt_gemm2_f32_covers(c->M, c->N, c->K, c->trans_a, c->trans_b))
            rt_gemm2_f32_tile(c->A, c->B, NULL, c->C, c->M, c->N, c->K,
                              c->trans_a, c->trans_b, mb, mb1, n0, n1);
        else
#endif
            rt_gemm_f32_tile(c->A, c->B, c->C, c->M, c->N, c->K,
                             c->trans_a, c->trans_b, mb, mb1, n0, n1);
        rt_gemm_epi_apply_tile(c->C, c->bias, c->res, c->N, mb, mb1, n0, n1, c->act);
    }
}

#if defined(__AVX512F__)
typedef struct {
    const RtGemmEpiPoolCtx *epi;
    RtGemm2Ctx g;
} RtGemmEpi2Ctx;

/* 2-D grid worker for GEMM_EPI on covered AVX-512 shapes: each tile runs rt_gemm2_f32_tile
 * followed immediately by its lane-wise epilogue while the tile stays cache-hot. */
static void rt_gemm_epi2_pool_task(void *ctx, int tid, int nthreads) {
    const RtGemmEpi2Ctx *ec = (const RtGemmEpi2Ctx *)ctx;
    const RtGemm2Ctx *g = &ec->g;
    int64_t per = (int64_t)g->gm * g->gn;
    for (int64_t t = tid; t < per; t += nthreads) {
        int64_t m0 = (t / g->gn) * g->rows, n0 = (t % g->gn) * g->cols;
        int64_t m1 = m0 + g->rows < g->M ? m0 + g->rows : g->M;
        int64_t n1 = n0 + g->cols < g->N ? n0 + g->cols : g->N;
        if (m0 < m1 && n0 < n1) rt_gemm_epi_run_block_tiled(ec->epi, m0, m1, n0, n1);
    }
}
#endif

static void rt_gemm_epi_pool_task(void *ctx, int tid, int nthreads) {
    RtGemmEpiPoolCtx *c = (RtGemmEpiPoolCtx *)ctx;
    int64_t m0 = 0, m1 = c->M, n0 = 0, n1 = c->N;
    if (c->n_unit > 0) {
        int64_t units = (c->N + c->n_unit - 1) / c->n_unit;
        int64_t base = units / nthreads, rem = units % nthreads;
        int64_t u0 = (int64_t)tid * base + (tid < rem ? tid : rem);
        int64_t u1 = u0 + base + (tid < rem ? 1 : 0);
        n0 = u0 * c->n_unit;
        n1 = u1 * c->n_unit;
        if (n1 > c->N) n1 = c->N;
        if (n0 >= n1) return;
    } else {
        int64_t chunk = (c->M + nthreads - 1) / nthreads;
        if (c->M >= 8 * (int64_t)nthreads) chunk = (chunk + 7) & ~7LL;
        else if (c->M >= 4 * (int64_t)nthreads) chunk = (chunk + 3) & ~3LL;
        m0 = (int64_t)tid * chunk;
        m1 = m0 + chunk;
        if (m0 >= c->M) return;
        if (m1 > c->M) m1 = c->M;
    }
    rt_gemm_epi_run_block_tiled(c, m0, m1, n0, n1);
}

/* Executes f32 GEMM + fused cache-hot epilogue:
 *   act != RT_EPI_RELU_BWD: C = act(A @ B (+ bias[j]) (+ res[i,j]))
 *   act == RT_EPI_RELU_BWD: C = where(res[i,j] <= 0.0f, 0.0f, A @ B)
 * Reuses rt_gemm_f32_tile / rt_gemv_f32_nrange and matches unfused GEMM -> add -> act
 * bit-for-bit across all shapes (M, N, K) and thread counts. */
static bool rt_op_gemm_epi(RtState *st, const char *act_str,
                           const RtSlot *a, const RtSlot *b,
                           const RtSlot *bias, const RtSlot *res,
                           int64_t M, int64_t N, int64_t K,
                           bool trans_a, bool trans_b,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (a && a->is_cuda) || (b && b->is_cuda) ||
        (bias && bias->is_cuda) || (res && res->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "GEMM_EPI is CPU-only");
    RtGemmEpiAct act = RT_EPI_NONE;
    if (!rt_parse_gemm_epi_act(act_str, &act))
        return rt_op_err(errcode, errbuf, errsz, "BAD_OP", "unknown GEMM_EPI activation");
    if (!a || !b || a->dtype != DT_F32 || b->dtype != DT_F32 ||
        (bias && bias->dtype != DT_F32) || (res && res->dtype != DT_F32))
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "GEMM_EPI requires f32 tensors");
    if (act == RT_EPI_RELU_BWD && (!res || bias != NULL))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "GEMM_EPI relu_bwd requires res and no bias");

    int64_t mk = 0, kn = 0, mn = 0;
    if (M < 0 || N < 0 || K < 0 ||
        __builtin_mul_overflow(M, K, &mk) ||
        __builtin_mul_overflow(K, N, &kn) ||
        __builtin_mul_overflow(M, N, &mn) ||
        a->numel < mk || b->numel < kn ||
        (bias && bias->numel < N) || (res && res->numel < mn))
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "GEMM_EPI shape mismatch");

    bool need_zero = (mn == 0 || K == 0);
    int slot = rt_alloc_slot_ex(st, DT_F32, mn, need_zero, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    RtSlot *out = &st->slots[slot];
    if (mn == 0) return true;

    const float *ap = (const float *)a->host_ptr;
    const float *bp = (const float *)b->host_ptr;
    const float *biasp = bias ? (const float *)bias->host_ptr : NULL;
    const float *resp = res ? (const float *)res->host_ptr : NULL;
    float *cp = (float *)out->host_ptr;

    /* The epilogue always runs in-tile: rt_op_ew_unary's activations are lane-wise, so a tile row
     * segment gets exactly the bits a flat pass over the unfused GEMM -> add result would. */
    if (K == 0) {
        rt_gemm_epi_apply_tile(cp, biasp, resp, N, 0, M, 0, N, act);
        return true;
    }

    RtGemmEpiPoolCtx gctx = {
        ap, bp, biasp, resp, cp, M, N, K, trans_a, trans_b, 0, act
    };

    if (M == 1) {
        int max_t = rt_f32_gemv_workers(&st->pool, N, K);
        if (max_t > 1) {
            rt_pool_run(&st->pool, max_t, rt_gemm_epi_gemv_pool_task, &gctx);
        } else {
            rt_gemv_f32_nrange(ap, bp, cp, N, K, trans_b, 0, N);
            rt_gemm_epi_apply_tile(cp, biasp, resp, N, 0, 1, 0, N, act);
        }
        return true;
    }

    double work = (double)M * (double)N * (double)K;
    if (work >= RT_GEMM_POOL_MIN_WORK) {
#if defined(__AVX512F__)
        if (rt_gemm2_f32_covers(M, N, K, trans_a, trans_b)) {
            int nt = rt_gemm2_threads(st);
            RtGemmEpi2Ctx e2;
            e2.epi = &gctx;
            e2.g = (RtGemm2Ctx){ ap, bp, NULL, cp, M, N, K, trans_a, trans_b, 1, 1, M, N, 1, mk, kn, mn };
            if (nt > 1) rt_gemm2_grid(M, N, nt, &e2.g);
            int64_t tasks = (int64_t)e2.g.gm * e2.g.gn;
            if (tasks > 1) {
                rt_pool_run(&st->pool, tasks < nt ? (int)tasks : nt, rt_gemm_epi2_pool_task, &e2);
                return true;
            }
            rt_gemm_epi_run_block_tiled(&gctx, 0, M, 0, N);
            return true;
        }
#endif
        bool skinny = M < RT_GEMM_NSPLIT_MAX_M ||
                      (double)M * (double)RT_GEMM_NSPLIT_ASPECT <= (double)N;
        if (skinny) {
            int64_t unit = rt_gemm_n_unit(DT_F32);
            int64_t units = (N + unit - 1) / unit;
            int64_t nt = units < RT_POOL_MAX_THREADS ? units : RT_POOL_MAX_THREADS;
            if (nt >= 2) {
                gctx.n_unit = unit;
                rt_pool_run(&st->pool, (int)nt, rt_gemm_epi_pool_task, &gctx);
                return true;
            }
        }
        if (M >= 2) {
            int max_t = M < RT_POOL_MAX_THREADS ? (int)M : RT_POOL_MAX_THREADS;
            rt_pool_run(&st->pool, max_t, rt_gemm_epi_pool_task, &gctx);
            return true;
        }
    }

    rt_gemm_epi_run_block_tiled(&gctx, 0, M, 0, N);
    return true;
}

/* -------------------------------------------------------------------------
 * Fused LayerNorm Forward & Backward (f32 fast path, centered f64 fallback)
 *
 * Rows use pairwise f32 mean and centered variance, with an f64 retry when
 * the f32 statistics are too large. Rows are independent; backward dw/db
 * uses fixed-size 64-row blocks reduced in ascending block order.
 * ------------------------------------------------------------------------- */

typedef struct {
    const float *x;
    const float *w;
    const float *b;
    float *y;
    int64_t M, D;
    float eps;
} RtLnFwdCtx;

/* f64-free iterative binary pairwise summation in f32 (O(log2(D/64)) error
 * even for D >= 1M on both AVX-512 and portable scalar builds). */
typedef struct {
    float stk[32];
    uint32_t mask;
} RtF32PairSum;

static inline void rt_f32_pair_init(RtF32PairSum *ps) {
    ps->mask = 0u;
}

static inline void rt_f32_pair_add(RtF32PairSum *ps, float v) {
    int k = 0;
    while (k < 31 && (ps->mask & (1u << k))) {
        v += ps->stk[k];
        ps->mask &= ~(1u << k);
        k++;
    }
    if (k == 31 && (ps->mask & (1u << 31))) {
        ps->stk[31] += v;
    } else {
        ps->stk[k] = v;
        ps->mask |= (1u << k);
    }
}

static inline float rt_f32_pair_finish(const RtF32PairSum *ps) {
    float sum = 0.0f;
    uint32_t m = ps->mask;
    for (int k = 0; k < 32 && m; ++k) {
        if (m & (1u << k)) {
            sum += ps->stk[k];
            m &= ~(1u << k);
        }
    }
    return sum;
}

/* Computes f64-free compensated two-pass (mu, inv_std) for one f32 row of length D.
 * Pass 1 computes an initial pairwise mean mu0; pass 2 accumulates both the
 * residual sum (x - mu0) and sum((x - mu0)^2), applying Chan's shift correction
 * mu = mu0 + delta and var = max(0, sum_sq/D - delta^2). Constant rows (including
 * non-dyadic values like 1000.1 or 0.1) yield exact mu = c and var = 0.
 * Return false when wide centering is needed, including when a sum overflowed. */
static inline bool rt_ln_row_stats(const float *xr, int64_t D, float eps,
                                   float *out_mu, float *out_inv_std) {
    const float d_f = (float)D;
    /* Guard element magnitudes in integer bits before any f32 sum or square so finite wide rows
     * (e.g. +-1e20f with zero mean) and NaN/Inf fall through to rt_ln_row_stats_wide without
     * raising FE_OVERFLOW or FE_INVALID under FP traps. */
    const uint32_t lim_bits = rt_f32_abs_bits(D <= 16384 ? 1.0e15f : 1.0e13f);
    RtF32PairSum ps_sum;
    rt_f32_pair_init(&ps_sum);
    int64_t j = 0;
#if defined(__AVX512F__)
    const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i vlim_bits = _mm512_set1_epi32((int)lim_bits);
    for (; j + 64 <= D; j += 64) {
        __m512 a0 = _mm512_loadu_ps(xr + j);
        __m512 a1 = _mm512_loadu_ps(xr + j + 16);
        __m512 a2 = _mm512_loadu_ps(xr + j + 32);
        __m512 a3 = _mm512_loadu_ps(xr + j + 48);
        __m512i m0 = _mm512_and_si512(_mm512_castps_si512(a0), vabs_mask);
        __m512i m1 = _mm512_and_si512(_mm512_castps_si512(a1), vabs_mask);
        __m512i m2 = _mm512_and_si512(_mm512_castps_si512(a2), vabs_mask);
        __m512i m3 = _mm512_and_si512(_mm512_castps_si512(a3), vabs_mask);
        __m512i mx = _mm512_max_epu32(_mm512_max_epu32(m0, m1), _mm512_max_epu32(m2, m3));
        if (__builtin_expect(_mm512_cmpgt_epu32_mask(mx, vlim_bits) != 0, 0)) return false;
        __m512 v0 = _mm512_add_ps(a0, a1);
        __m512 v1 = _mm512_add_ps(a2, a3);
        rt_f32_pair_add(&ps_sum, _mm512_reduce_add_ps(_mm512_add_ps(v0, v1)));
    }
    if (j + 16 <= D) {
        __m512 vt = _mm512_setzero_ps();
        for (; j + 16 <= D; j += 16) {
            __m512 a0 = _mm512_loadu_ps(xr + j);
            __m512i m0 = _mm512_and_si512(_mm512_castps_si512(a0), vabs_mask);
            if (__builtin_expect(_mm512_cmpgt_epu32_mask(m0, vlim_bits) != 0, 0)) return false;
            vt = _mm512_add_ps(vt, a0);
        }
        rt_f32_pair_add(&ps_sum, _mm512_reduce_add_ps(vt));
    }
#else
    for (; j + 64 <= D; j += 64) {
        for (int64_t t = 0; t < 64; ++t) {
            if (__builtin_expect(rt_f32_abs_bits(xr[j + t]) > lim_bits, 0)) return false;
        }
        float s0 = 0.0f, s1 = 0.0f, s2 = 0.0f, s3 = 0.0f;
        for (int64_t t = 0; t < 64; t += 4) {
            s0 += xr[j + t];
            s1 += xr[j + t + 1];
            s2 += xr[j + t + 2];
            s3 += xr[j + t + 3];
        }
        rt_f32_pair_add(&ps_sum, (s0 + s1) + (s2 + s3));
    }
#endif
    if (j < D) {
        float tail = 0.0f;
        for (; j < D; ++j) {
            if (__builtin_expect(rt_f32_abs_bits(xr[j]) > lim_bits, 0)) return false;
            tail += xr[j];
        }
        rt_f32_pair_add(&ps_sum, tail);
    }
    float mu0 = rt_f32_pair_finish(&ps_sum) / d_f;
    if (!isfinite(mu0) || fabsf(mu0) > 1.0e15f) return false;

    RtF32PairSum ps_corr, ps_sq;
    rt_f32_pair_init(&ps_corr);
    rt_f32_pair_init(&ps_sq);
    j = 0;
#if defined(__AVX512F__)
    __m512 vmu0 = _mm512_set1_ps(mu0);
    for (; j + 64 <= D; j += 64) {
        __m512 d0 = _mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu0);
        __m512 d1 = _mm512_sub_ps(_mm512_loadu_ps(xr + j + 16), vmu0);
        __m512 d2 = _mm512_sub_ps(_mm512_loadu_ps(xr + j + 32), vmu0);
        __m512 d3 = _mm512_sub_ps(_mm512_loadu_ps(xr + j + 48), vmu0);
        __m512 c0 = _mm512_add_ps(d0, d1);
        __m512 c1 = _mm512_add_ps(d2, d3);
        rt_f32_pair_add(&ps_corr, _mm512_reduce_add_ps(_mm512_add_ps(c0, c1)));
        __m512 q0 = _mm512_add_ps(_mm512_mul_ps(d0, d0), _mm512_mul_ps(d1, d1));
        __m512 q1 = _mm512_add_ps(_mm512_mul_ps(d2, d2), _mm512_mul_ps(d3, d3));
        rt_f32_pair_add(&ps_sq, _mm512_reduce_add_ps(_mm512_add_ps(q0, q1)));
    }
    if (j + 16 <= D) {
        __m512 vc = _mm512_setzero_ps();
        __m512 vsq = _mm512_setzero_ps();
        for (; j + 16 <= D; j += 16) {
            __m512 d = _mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu0);
            vc = _mm512_add_ps(vc, d);
            vsq = _mm512_add_ps(vsq, _mm512_mul_ps(d, d));
        }
        rt_f32_pair_add(&ps_corr, _mm512_reduce_add_ps(vc));
        rt_f32_pair_add(&ps_sq, _mm512_reduce_add_ps(vsq));
    }
#else
    for (; j + 64 <= D; j += 64) {
        float c0 = 0.0f, c1 = 0.0f, c2 = 0.0f, c3 = 0.0f;
        float q0 = 0.0f, q1 = 0.0f, q2 = 0.0f, q3 = 0.0f;
        for (int64_t t = 0; t < 64; t += 4) {
            float d0 = xr[j + t] - mu0;
            float d1 = xr[j + t + 1] - mu0;
            float d2 = xr[j + t + 2] - mu0;
            float d3 = xr[j + t + 3] - mu0;
            c0 += d0; c1 += d1; c2 += d2; c3 += d3;
            q0 += d0 * d0;
            q1 += d1 * d1;
            q2 += d2 * d2;
            q3 += d3 * d3;
        }
        rt_f32_pair_add(&ps_corr, (c0 + c1) + (c2 + c3));
        rt_f32_pair_add(&ps_sq, (q0 + q1) + (q2 + q3));
    }
#endif
    if (j < D) {
        float tail_c = 0.0f, tail_sq = 0.0f;
        for (; j < D; ++j) {
            float d = xr[j] - mu0;
            tail_c += d;
            tail_sq += d * d;
        }
        rt_f32_pair_add(&ps_corr, tail_c);
        rt_f32_pair_add(&ps_sq, tail_sq);
    }
    float sum_sq = rt_f32_pair_finish(&ps_sq);
    if (!(sum_sq <= 1.0e30f)) return false;
    float delta = rt_f32_pair_finish(&ps_corr) / d_f;
    float mu = mu0 + delta;
    float var = sum_sq / d_f - delta * delta;
    if (var < 0.0f) var = 0.0f;
    float std = sqrtf(var + eps);
    /* A rounded f32 mean can lose meaningful low bits when the row is nearly
     * constant relative to its offset. Recenter in f64 in that case. */
    if (fabsf(mu0) > 4096.0f * std) return false;
    *out_mu = mu;
    *out_inv_std = 1.0f / std;
    return true;
}

typedef struct {
    double mean, inv_std;
} RtLnWideStats;

/* Retry with centered f64 statistics: even differences of opposite FLT_MAX
 * values and their squares fit, and centering does not round the mean to f32. */
static RtLnWideStats rt_ln_row_stats_wide(const float *xr, int64_t D, float eps) {
    double origin = xr[0], sum = 0.0, sum_sq = 0.0;
    /* Sum deviations from the first value so even very wide constant rows are exact. */
    for (int64_t j = 0; j < D; ++j) sum += (double)xr[j] - origin;
    double mean = origin + sum / (double)D;
    for (int64_t j = 0; j < D; ++j) {
        double d = (double)xr[j] - mean;
        sum_sq += d * d;
    }
    return (RtLnWideStats){mean, 1.0 / sqrt(sum_sq / (double)D + (double)eps)};
}

static void rt_ln_fwd_rows(const RtLnFwdCtx *c, int64_t r0, int64_t r1) {
    const int64_t D = c->D;
    const float *w = c->w;
    const float *b = c->b;
    const float eps = c->eps;
    for (int64_t r = r0; r < r1; ++r) {
        const float *xr = c->x + r * D;
        float *yr = c->y + r * D;
        float mu, inv_std;
        if (!rt_ln_row_stats(xr, D, eps, &mu, &inv_std)) {
            RtLnWideStats s = rt_ln_row_stats_wide(xr, D, eps);
            for (int64_t j = 0; j < D; ++j) {
                double y = ((double)xr[j] - s.mean) * s.inv_std * w[j];
                yr[j] = (float)(b ? y + b[j] : y);
            }
            continue;
        }

        int64_t j = 0;
#if defined(__AVX512F__)
        __m512 vmu = _mm512_set1_ps(mu);
        __m512 vinv = _mm512_set1_ps(inv_std);
        if (b) {
            for (; j + 16 <= D; j += 16) {
                __m512 xh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
                __m512 out = _mm512_add_ps(_mm512_mul_ps(xh, _mm512_loadu_ps(w + j)), _mm512_loadu_ps(b + j));
                _mm512_storeu_ps(yr + j, out);
            }
        } else {
            for (; j + 16 <= D; j += 16) {
                __m512 xh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
                _mm512_storeu_ps(yr + j, _mm512_mul_ps(xh, _mm512_loadu_ps(w + j)));
            }
        }
#endif
        if (b) {
            for (; j < D; ++j) yr[j] = ((xr[j] - mu) * inv_std) * w[j] + b[j];
        } else {
            for (; j < D; ++j) yr[j] = ((xr[j] - mu) * inv_std) * w[j];
        }
    }
}

static void rt_ln_fwd_pool_task(void *ctx, int tid, int nthreads) {
    RtLnFwdCtx *c = (RtLnFwdCtx *)ctx;
    int64_t base = c->M / nthreads, rem = c->M % nthreads;
    int64_t r0 = (int64_t)tid * base + (tid < rem ? tid : rem);
    int64_t r1 = r0 + base + (tid < rem ? 1 : 0);
    if (r0 < r1) rt_ln_fwd_rows(c, r0, r1);
}

static bool rt_op_layernorm_fwd(RtState *st, const RtSlot *x, const RtSlot *w,
                                const RtSlot *b, int64_t M, int64_t D, float eps,
                                uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (x && x->is_cuda) || (w && w->is_cuda) || (b && b->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "LAYERNORM_FWD is CPU-only");
    if (!x || !w || x->dtype != DT_F32 || w->dtype != DT_F32 || (b && b->dtype != DT_F32))
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "LAYERNORM_FWD requires f32 tensors");
    if (M < 0 || D < 1 || !isfinite(eps) || eps < 0.0f)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad LAYERNORM_FWD dims or eps");
    int64_t md = 0;
    if (__builtin_mul_overflow(M, D, &md) || x->numel != md || w->numel != D || (b && b->numel != D))
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "LAYERNORM_FWD shape mismatch");

    int slot = rt_alloc_slot_ex(st, DT_F32, md, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (md == 0) return true;

    RtLnFwdCtx ctx = {
        (const float *)x->host_ptr,
        (const float *)w->host_ptr,
        b ? (const float *)b->host_ptr : NULL,
        (float *)st->slots[slot].host_ptr,
        M, D, eps
    };
    if (md >= 65536 && M >= 4) {
        int max_t = M < RT_POOL_MAX_THREADS ? (int)M : RT_POOL_MAX_THREADS;
        rt_pool_run(&st->pool, max_t, rt_ln_fwd_pool_task, &ctx);
    } else {
        rt_ln_fwd_rows(&ctx, 0, M);
    }
    return true;
}

/* Fused LayerNorm backward: computes dx [M, D], dw [D], and optional db [D] in one
 * packed f32 buffer [M*D + D (+ D)]. Uses fixed 64-row blocks for dw/db partial sums
 * reduced in ascending block order so results are bit-identical for any thread count. */
#define RT_LN_BWD_BLK_ROWS 64

typedef struct {
    const float *dy;
    const float *x;
    const float *w;
    float *dx;
    float *blk_dw; /* [n_blks * D] */
    float *blk_db; /* [n_blks * D] or NULL */
    int64_t M, D, n_blks;
    float eps;
    bool has_bias;
} RtLnBwdCtx;

/* Keep the wide row's normalized values and gradient reductions in f64. */
static void rt_ln_bwd_row_wide(const float *x, const float *dy, const float *w,
                               float *dx, float *dw, float *db, int64_t D, float eps) {
    RtLnWideStats s = rt_ln_row_stats_wide(x, D, eps);
    double g_sum = 0.0, gx_sum = 0.0;
    for (int64_t j = 0; j < D; ++j) {
        double xh = ((double)x[j] - s.mean) * s.inv_std;
        double g = (double)dy[j] * w[j];
        g_sum += g;
        gx_sum += g * xh;
        dw[j] += (float)(dy[j] * xh);
        if (db) db[j] += dy[j];
    }
    double c1 = g_sum / (double)D, c2 = gx_sum / (double)D;
    for (int64_t j = 0; j < D; ++j) {
        double xh = ((double)x[j] - s.mean) * s.inv_std;
        double g = (double)dy[j] * w[j];
        dx[j] = (float)(s.inv_std * ((g - c1) - xh * c2));
    }
}

static void rt_ln_bwd_block(const RtLnBwdCtx *c, int64_t blk) {
    const int64_t D = c->D;
    const float d_f = (float)D;
    const float *w = c->w;
    const float eps = c->eps;
    int64_t r0 = blk * RT_LN_BWD_BLK_ROWS;
    int64_t r1 = r0 + RT_LN_BWD_BLK_ROWS;
    if (r1 > c->M) r1 = c->M;
    float *dw_acc = c->blk_dw + blk * D;
    float *db_acc = c->has_bias ? (c->blk_db + blk * D) : NULL;
    memset(dw_acc, 0, (size_t)D * sizeof(float));
    if (db_acc) memset(db_acc, 0, (size_t)D * sizeof(float));

    for (int64_t r = r0; r < r1; ++r) {
        const float *xr = c->x + r * D;
        const float *dyr = c->dy + r * D;
        float *dxr = c->dx + r * D;

        float mu, inv_std;
        if (!rt_ln_row_stats(xr, D, eps, &mu, &inv_std)) {
            rt_ln_bwd_row_wide(xr, dyr, w, dxr, dw_acc, db_acc, D, eps);
            continue;
        }

        RtF32PairSum ps_s1, ps_s2;
        rt_f32_pair_init(&ps_s1);
        rt_f32_pair_init(&ps_s2);
        int64_t j = 0;
#if defined(__AVX512F__)
        __m512 vmu = _mm512_set1_ps(mu);
        __m512 vinv = _mm512_set1_ps(inv_std);
        for (; j + 64 <= D; j += 64) {
            __m512 vs1 = _mm512_setzero_ps();
            __m512 vs2 = _mm512_setzero_ps();
            for (int64_t t = 0; t < 64; t += 16) {
                int64_t idx = j + t;
                __m512 vdy = _mm512_loadu_ps(dyr + idx);
                __m512 vw = _mm512_loadu_ps(w + idx);
                __m512 vxh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + idx), vmu), vinv);
                __m512 vg = _mm512_mul_ps(vdy, vw);
                vs1 = _mm512_add_ps(vs1, vg);
                vs2 = _mm512_add_ps(vs2, _mm512_mul_ps(vg, vxh));
                _mm512_storeu_ps(dw_acc + idx, _mm512_add_ps(_mm512_loadu_ps(dw_acc + idx), _mm512_mul_ps(vdy, vxh)));
                if (db_acc) {
                    _mm512_storeu_ps(db_acc + idx, _mm512_add_ps(_mm512_loadu_ps(db_acc + idx), vdy));
                }
            }
            rt_f32_pair_add(&ps_s1, _mm512_reduce_add_ps(vs1));
            rt_f32_pair_add(&ps_s2, _mm512_reduce_add_ps(vs2));
        }
        if (j + 16 <= D) {
            __m512 vs1 = _mm512_setzero_ps();
            __m512 vs2 = _mm512_setzero_ps();
            for (; j + 16 <= D; j += 16) {
                __m512 vdy = _mm512_loadu_ps(dyr + j);
                __m512 vw = _mm512_loadu_ps(w + j);
                __m512 vxh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
                __m512 vg = _mm512_mul_ps(vdy, vw);
                vs1 = _mm512_add_ps(vs1, vg);
                vs2 = _mm512_add_ps(vs2, _mm512_mul_ps(vg, vxh));
                _mm512_storeu_ps(dw_acc + j, _mm512_add_ps(_mm512_loadu_ps(dw_acc + j), _mm512_mul_ps(vdy, vxh)));
                if (db_acc) {
                    _mm512_storeu_ps(db_acc + j, _mm512_add_ps(_mm512_loadu_ps(db_acc + j), vdy));
                }
            }
            rt_f32_pair_add(&ps_s1, _mm512_reduce_add_ps(vs1));
            rt_f32_pair_add(&ps_s2, _mm512_reduce_add_ps(vs2));
        }
#else
        for (; j + 64 <= D; j += 64) {
            float a0 = 0.0f, a1 = 0.0f, b0 = 0.0f, b1 = 0.0f;
            for (int64_t t = 0; t < 64; t += 2) {
                int64_t i0 = j + t, i1 = j + t + 1;
                float xh0 = (xr[i0] - mu) * inv_std;
                float xh1 = (xr[i1] - mu) * inv_std;
                float g0 = dyr[i0] * w[i0];
                float g1 = dyr[i1] * w[i1];
                a0 += g0; a1 += g1;
                b0 += g0 * xh0; b1 += g1 * xh1;
                dw_acc[i0] += dyr[i0] * xh0;
                dw_acc[i1] += dyr[i1] * xh1;
                if (db_acc) {
                    db_acc[i0] += dyr[i0];
                    db_acc[i1] += dyr[i1];
                }
            }
            rt_f32_pair_add(&ps_s1, a0 + a1);
            rt_f32_pair_add(&ps_s2, b0 + b1);
        }
#endif
        if (j < D) {
            float ts1 = 0.0f, ts2 = 0.0f;
            for (; j < D; ++j) {
                float xh = (xr[j] - mu) * inv_std;
                float g = dyr[j] * w[j];
                ts1 += g;
                ts2 += g * xh;
                dw_acc[j] += dyr[j] * xh;
                if (db_acc) db_acc[j] += dyr[j];
            }
            rt_f32_pair_add(&ps_s1, ts1);
            rt_f32_pair_add(&ps_s2, ts2);
        }

        float c1 = rt_f32_pair_finish(&ps_s1) / d_f;
        float c2 = rt_f32_pair_finish(&ps_s2) / d_f;
        j = 0;
#if defined(__AVX512F__)
        __m512 vc1 = _mm512_set1_ps(c1);
        __m512 vc2 = _mm512_set1_ps(c2);
        for (; j + 16 <= D; j += 16) {
            __m512 vdy = _mm512_loadu_ps(dyr + j);
            __m512 vw = _mm512_loadu_ps(w + j);
            __m512 vxh = _mm512_mul_ps(_mm512_sub_ps(_mm512_loadu_ps(xr + j), vmu), vinv);
            __m512 vg = _mm512_mul_ps(vdy, vw);
            __m512 vdx = _mm512_mul_ps(vinv, _mm512_sub_ps(_mm512_sub_ps(vg, vc1), _mm512_mul_ps(vxh, vc2)));
            _mm512_storeu_ps(dxr + j, vdx);
        }
#endif
        for (; j < D; ++j) {
            float xh = (xr[j] - mu) * inv_std;
            float g = dyr[j] * w[j];
            dxr[j] = inv_std * ((g - c1) - xh * c2);
        }
    }
}

static void rt_ln_bwd_pool_task(void *ctx, int tid, int nthreads) {
    RtLnBwdCtx *c = (RtLnBwdCtx *)ctx;
    int64_t base = c->n_blks / nthreads, rem = c->n_blks % nthreads;
    int64_t b0 = (int64_t)tid * base + (tid < rem ? tid : rem);
    int64_t b1 = b0 + base + (tid < rem ? 1 : 0);
    for (int64_t blk = b0; blk < b1; ++blk) rt_ln_bwd_block(c, blk);
}

static bool rt_op_layernorm_bwd(RtState *st, const RtSlot *dy, const RtSlot *x,
                                const RtSlot *w, int64_t M, int64_t D, float eps,
                                bool has_bias, uint64_t *out_h,
                                char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (dy && dy->is_cuda) || (x && x->is_cuda) || (w && w->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "LAYERNORM_BWD is CPU-only");
    if (!dy || !x || !w || dy->dtype != DT_F32 || x->dtype != DT_F32 || w->dtype != DT_F32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "LAYERNORM_BWD requires f32 tensors");
    if (M < 0 || D < 1 || !isfinite(eps) || eps < 0.0f)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad LAYERNORM_BWD dims or eps");

    int64_t md = 0, extra = 0, total = 0;
    if (__builtin_mul_overflow(M, D, &md) ||
        __builtin_mul_overflow(has_bias ? 2 : 1, D, &extra) ||
        __builtin_add_overflow(md, extra, &total) ||
        dy->numel != md || x->numel != md || w->numel != D)
        return rt_op_err(errcode, errbuf, errsz, "SHAPE_MISMATCH", "LAYERNORM_BWD shape mismatch");

    int slot = rt_alloc_slot_ex(st, DT_F32, total, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    float *outp = (float *)st->slots[slot].host_ptr;
    float *dxp = outp;
    float *dwp = outp + md;
    float *dbp = has_bias ? (outp + md + D) : NULL;

    if (M == 0) {
        memset(dwp, 0, (size_t)D * sizeof(float));
        if (dbp) memset(dbp, 0, (size_t)D * sizeof(float));
        return true;
    }

    int64_t n_blks = (M + RT_LN_BWD_BLK_ROWS - 1) / RT_LN_BWD_BLK_ROWS;
    if (n_blks == 1) {
        RtLnBwdCtx ctx = {
            (const float *)dy->host_ptr, (const float *)x->host_ptr,
            (const float *)w->host_ptr, dxp, dwp, dbp, M, D, 1, eps, has_bias
        };
        rt_ln_bwd_block(&ctx, 0);
        return true;
    }

    size_t blk_elems = 0;
    size_t blk_bytes = 0;
    if (__builtin_mul_overflow((size_t)n_blks, (size_t)D, &blk_elems) ||
        __builtin_mul_overflow(blk_elems, sizeof(float), &blk_bytes)) {
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "LAYERNORM_BWD workspace overflow");
    }
    float *blk_dw = (float *)malloc(blk_bytes);
    float *blk_db = has_bias ? (float *)malloc(blk_bytes) : NULL;
    if (!blk_dw || (has_bias && !blk_db)) {
        free(blk_dw); free(blk_db);
        rt_free_slot_idx(st, slot); *out_h = 0;
        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "LAYERNORM_BWD workspace OOM");
    }

    RtLnBwdCtx ctx = {
        (const float *)dy->host_ptr, (const float *)x->host_ptr,
        (const float *)w->host_ptr, dxp, blk_dw, blk_db, M, D, n_blks, eps, has_bias
    };
    if (md >= 65536 && n_blks >= 2) {
        int max_t = n_blks < RT_POOL_MAX_THREADS ? (int)n_blks : RT_POOL_MAX_THREADS;
        rt_pool_run(&st->pool, max_t, rt_ln_bwd_pool_task, &ctx);
    } else {
        for (int64_t blk = 0; blk < n_blks; ++blk) rt_ln_bwd_block(&ctx, blk);
    }

    /* Deterministic ascending-block reduction into final dw / db. */
    memcpy(dwp, blk_dw, (size_t)D * sizeof(float));
    if (dbp) memcpy(dbp, blk_db, (size_t)D * sizeof(float));
    for (int64_t blk = 1; blk < n_blks; ++blk) {
        const float *sdw = blk_dw + blk * D;
        const float *sdb = has_bias ? (blk_db + blk * D) : NULL;
        int64_t j = 0;
#if defined(__AVX512F__)
        for (; j + 16 <= D; j += 16) {
            _mm512_storeu_ps(dwp + j, _mm512_add_ps(_mm512_loadu_ps(dwp + j), _mm512_loadu_ps(sdw + j)));
            if (dbp) _mm512_storeu_ps(dbp + j, _mm512_add_ps(_mm512_loadu_ps(dbp + j), _mm512_loadu_ps(sdb + j)));
        }
#endif
        for (; j < D; ++j) {
            dwp[j] += sdw[j];
            if (dbp) dbp[j] += sdb[j];
        }
    }
    free(blk_dw);
    free(blk_db);
    return true;
}

/* -------------------------------------------------------------------------
 * Fused Elementwise Chain (EW_CHAIN): single-pass L1-blocked f32 pipeline
 *
 * Each step is either a unary op (neg, abs, exp, log, sqrt, rsqrt, tanh,
 * sigmoid, relu, silu, gelu, sin, cos) or binary-with-scalar op
 * (adds, subs, rsubs, muls, divs, rdivs, maxs, mins, pows).
 * Processes 256-element L1-hot chunks through the same lane-wise unary kernels
 * and exact elementwise binary ops as unfused rt_op_ew_unary and rt_op_ew_binary,
 * matching them bit-for-bit.
 * ------------------------------------------------------------------------- */

#define RT_EW_CHAIN_MAX_STEPS 16

typedef enum {
    EWC_NEG = 1,
    EWC_ABS,
    EWC_EXP,
    EWC_LOG,
    EWC_SQRT,
    EWC_RSQRT,
    EWC_TANH,
    EWC_SIGMOID,
    EWC_RELU,
    EWC_SILU,
    EWC_GELU,
    EWC_SIN,
    EWC_COS,
    EWC_ADDS,
    EWC_SUBS,
    EWC_RSUBS,
    EWC_MULS,
    EWC_DIVS,
    EWC_RDIVS,
    EWC_MAXS,
    EWC_MINS,
    EWC_POWS
} RtEwChainOpKind;

typedef struct {
    RtEwChainOpKind kind;
    float scalar;
} RtEwChainStep;

typedef struct {
    int n_steps;
    RtEwChainStep steps[RT_EW_CHAIN_MAX_STEPS];
} RtEwChainSpec;

static bool rt_ew_chain_parse_step(const char *tok, RtEwChainStep *out) {
    if (!tok || !tok[0] || !out) return false;
    memset(out, 0, sizeof(*out));
    const char *colon = strchr(tok, ':');
    if (!colon) {
        if (strcmp(tok, "neg") == 0) { out->kind = EWC_NEG; return true; }
        if (strcmp(tok, "abs") == 0) { out->kind = EWC_ABS; return true; }
        if (strcmp(tok, "exp") == 0) { out->kind = EWC_EXP; return true; }
        if (strcmp(tok, "log") == 0) { out->kind = EWC_LOG; return true; }
        if (strcmp(tok, "sqrt") == 0) { out->kind = EWC_SQRT; return true; }
        if (strcmp(tok, "rsqrt") == 0) { out->kind = EWC_RSQRT; return true; }
        if (strcmp(tok, "tanh") == 0) { out->kind = EWC_TANH; return true; }
        if (strcmp(tok, "sigmoid") == 0) { out->kind = EWC_SIGMOID; return true; }
        if (strcmp(tok, "relu") == 0) { out->kind = EWC_RELU; return true; }
        if (strcmp(tok, "silu") == 0) { out->kind = EWC_SILU; return true; }
        if (strcmp(tok, "gelu") == 0) { out->kind = EWC_GELU; return true; }
        if (strcmp(tok, "sin") == 0) { out->kind = EWC_SIN; return true; }
        if (strcmp(tok, "cos") == 0) { out->kind = EWC_COS; return true; }
        return false;
    }
    size_t op_len = (size_t)(colon - tok);
    if (op_len == 0 || op_len >= 16) return false;
    char op[16];
    memcpy(op, tok, op_len);
    op[op_len] = '\0';
    AlienArg a;
    if (!rt_parse_scalar_val(DT_F32, colon + 1, &a)) return false;
    out->scalar = a.val.f32;
    if (strcmp(op, "adds") == 0) { out->kind = EWC_ADDS; return true; }
    if (strcmp(op, "subs") == 0) { out->kind = EWC_SUBS; return true; }
    if (strcmp(op, "rsubs") == 0) { out->kind = EWC_RSUBS; return true; }
    if (strcmp(op, "muls") == 0) { out->kind = EWC_MULS; return true; }
    if (strcmp(op, "divs") == 0) { out->kind = EWC_DIVS; return true; }
    if (strcmp(op, "rdivs") == 0) { out->kind = EWC_RDIVS; return true; }
    if (strcmp(op, "maxs") == 0) { out->kind = EWC_MAXS; return true; }
    if (strcmp(op, "mins") == 0) { out->kind = EWC_MINS; return true; }
    if (strcmp(op, "pows") == 0) { out->kind = EWC_POWS; return true; }
    return false;
}

static void rt_ew_chain_apply_step_f32(float * __restrict__ buf, int64_t len, const RtEwChainStep *s) {
    int64_t i = 0;
    float c = s->scalar;
    switch (s->kind) {
        case EWC_NEG: {
#if defined(__AVX512F__)
            __m512i vsign = _mm512_set1_epi32((int)0x80000000u);
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_si512((void *)(buf + i), _mm512_xor_si512(_mm512_loadu_si512((const void *)(buf + i)), vsign));
#endif
            for (; i < len; ++i) buf[i] = -buf[i];
            return;
        }
        case EWC_ABS: {
#if defined(__AVX512F__)
            __m512i vmask = _mm512_set1_epi32(0x7fffffff);
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_si512((void *)(buf + i), _mm512_and_si512(_mm512_loadu_si512((const void *)(buf + i)), vmask));
#endif
            for (; i < len; ++i) buf[i] = fabsf(buf[i]);
            return;
        }
        case EWC_SQRT: {
#if defined(__AVX512F__)
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_ps(buf + i, _mm512_sqrt_ps(_mm512_loadu_ps(buf + i)));
#endif
            for (; i < len; ++i) buf[i] = sqrtf(buf[i]);
            return;
        }
        case EWC_RSQRT: {
#if defined(__AVX512F__)
            __m512 vone = _mm512_set1_ps(1.0f);
            for (; i + 16 <= len; i += 16)
                _mm512_storeu_ps(buf + i, _mm512_div_ps(vone, _mm512_sqrt_ps(_mm512_loadu_ps(buf + i))));
#endif
            for (; i < len; ++i) buf[i] = 1.0f / sqrtf(buf[i]);
            return;
        }
        case EWC_EXP:
#if defined(__AVX512F__)
            rt_avx512_map_ps(buf, buf, len, rt_avx512_exp_full_ps);
#else
            for (; i < len; ++i) buf[i] = rt_exp_f32(buf[i]);
#endif
            return;
        case EWC_LOG:
            for (i = 0; i < len; ++i) buf[i] = logf(buf[i]);
            return;
        case EWC_TANH:
#if defined(__AVX512F__)
            rt_avx512_map_ps(buf, buf, len, rt_avx512_tanh_ps);
#else
            for (; i < len; ++i) buf[i] = rt_tanh_f32(buf[i]);
#endif
            return;
        case EWC_SIGMOID: rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_SIGMOID); return;
        case EWC_RELU:    rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_RELU);    return;
        case EWC_SILU:    rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_SILU);    return;
        case EWC_GELU:    rt_gemm_epi_act_flat_f32(buf, len, RT_EPI_GELU_ERF); return;
        case EWC_SIN:
            for (i = 0; i < len; ++i) buf[i] = sinf(buf[i]);
            return;
        case EWC_COS:
            for (i = 0; i < len; ++i) buf[i] = cosf(buf[i]);
            return;
        case EWC_ADDS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_add_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] += c;
            return;
        }
        case EWC_SUBS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_sub_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] -= c;
            return;
        }
        case EWC_RSUBS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_sub_ps(vc, _mm512_loadu_ps(buf + i)));
#endif
            for (; i < len; ++i) buf[i] = c - buf[i];
            return;
        }
        case EWC_MULS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_mul_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] *= c;
            return;
        }
        case EWC_DIVS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_div_ps(_mm512_loadu_ps(buf + i), vc));
#endif
            for (; i < len; ++i) buf[i] /= c;
            return;
        }
        case EWC_RDIVS: {
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c);
            for (; i + 16 <= len; i += 16) _mm512_storeu_ps(buf + i, _mm512_div_ps(vc, _mm512_loadu_ps(buf + i)));
#endif
            for (; i < len; ++i) buf[i] = c / buf[i];
            return;
        }
        case EWC_MAXS: {
            if (isnan(c)) {
                for (i = 0; i < len; ++i) buf[i] = (float)NAN;
                return;
            }
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c), vnan = _mm512_set1_ps((float)NAN);
            bool neg_zero = rt_f32_bits(c) == 0x80000000u;
            for (; i + 16 <= len; i += 16) {
                __m512 vx = _mm512_loadu_ps(buf + i);
                __mmask16 nm = _mm512_cmp_ps_mask(vx, vx, _CMP_UNORD_Q);
                __m512 vs = _mm512_mask_mov_ps(vx, nm, vc);
                __m512 vr = neg_zero ? _mm512_max_ps(vc, vs) : _mm512_max_ps(vs, vc);
                _mm512_storeu_ps(buf + i, _mm512_mask_mov_ps(vr, nm, vnan));
            }
#endif
            for (; i < len; ++i) buf[i] = rt_max_f32(buf[i], c);
            return;
        }
        case EWC_MINS: {
            if (isnan(c)) {
                for (i = 0; i < len; ++i) buf[i] = (float)NAN;
                return;
            }
#if defined(__AVX512F__)
            __m512 vc = _mm512_set1_ps(c), vnan = _mm512_set1_ps((float)NAN);
            bool pos_zero = rt_f32_bits(c) == 0u;
            for (; i + 16 <= len; i += 16) {
                __m512 vx = _mm512_loadu_ps(buf + i);
                __mmask16 nm = _mm512_cmp_ps_mask(vx, vx, _CMP_UNORD_Q);
                __m512 vs = _mm512_mask_mov_ps(vx, nm, vc);
                __m512 vr = pos_zero ? _mm512_min_ps(vc, vs) : _mm512_min_ps(vs, vc);
                _mm512_storeu_ps(buf + i, _mm512_mask_mov_ps(vr, nm, vnan));
            }
#endif
            for (; i < len; ++i) buf[i] = rt_min_f32(buf[i], c);
            return;
        }
        case EWC_POWS:
            for (i = 0; i < len; ++i) buf[i] = powf(buf[i], c);
            return;
    }
}

typedef struct {
    const float *in;
    float *out;
    int64_t n;
    const RtEwChainSpec *spec;
} RtEwChainCtx;

static void rt_ew_chain_range(const RtEwChainCtx *c, int64_t i0, int64_t i1) {
    /* 256-element blocks (1 KiB) fit in L1d and align to 16-lane AVX-512 boundaries. */
    enum { BLK = 256 };
    for (int64_t pos = i0; pos < i1; pos += BLK) {
        int64_t len = i1 - pos;
        if (len > BLK) len = BLK;
        float *dst = c->out + pos;
        memcpy(dst, c->in + pos, (size_t)len * sizeof(float));
        for (int s = 0; s < c->spec->n_steps; ++s) {
            rt_ew_chain_apply_step_f32(dst, len, &c->spec->steps[s]);
        }
    }
}

static void rt_ew_chain_pool_task(void *ctx, int tid, int nthreads) {
    RtEwChainCtx *c = (RtEwChainCtx *)ctx;
    const int64_t unit = 256;
    int64_t units = (c->n + unit - 1) / unit;
    int64_t base = units / nthreads, rem = units % nthreads;
    int64_t u0 = (int64_t)tid * base + (tid < rem ? tid : rem);
    int64_t i0 = u0 * unit;
    int64_t i1 = (u0 + base + (tid < rem ? 1 : 0)) * unit;
    if (i1 > c->n) i1 = c->n;
    if (i0 < i1) rt_ew_chain_range(c, i0, i1);
}

static bool rt_op_ew_chain(RtState *st, const RtSlot *in, const RtEwChainSpec *spec,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda || (in && in->is_cuda))
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "EW_CHAIN is CPU-only");
    if (!in || in->dtype != DT_F32)
        return rt_op_err(errcode, errbuf, errsz, "BAD_DTYPE", "EW_CHAIN requires f32 input");
    if (!spec || spec->n_steps < 1 || spec->n_steps > RT_EW_CHAIN_MAX_STEPS)
        return rt_op_err(errcode, errbuf, errsz, "ERR_INVALID_ARG", "EW_CHAIN requires 1..16 steps");

    int slot = rt_alloc_slot_ex(st, DT_F32, in->numel, false, out_h, errbuf, errsz);
    if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    if (in->numel == 0) return true;

    RtEwChainCtx ctx = {
        (const float *)in->host_ptr,
        (float *)st->slots[slot].host_ptr,
        in->numel,
        spec
    };
    if (in->numel >= 65536) {
        int64_t units = (in->numel + 255) / 256;
        int max_t = units < RT_POOL_MAX_THREADS ? (int)units : RT_POOL_MAX_THREADS;
        rt_pool_run(&st->pool, max_t, rt_ew_chain_pool_task, &ctx);
    } else {
        rt_ew_chain_range(&ctx, 0, in->numel);
    }
    return true;
}

#endif /* ALIEN_ML_RT_CPU_FUSED_OPS_H */
