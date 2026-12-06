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
        if (!c->trans_a && c->trans_b && c->M >= 2 && c->M <= 8 && mb1 - mb >= 2 && mb1 - mb <= 8)
            rt_gemm_f32_transb_small_m_avx512(c->A, c->B, c->C, c->N, c->K, mb, mb1, n0, n1);
        else if (rt_gemm2_f32_covers(c->M, c->N, c->K, c->trans_a, c->trans_b))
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

/* Epilogue operands handed to a packed product's per-column-block hook. */
typedef struct {
    const float *bias;
    const float *res;
    float *c;
    int64_t n;
    RtGemmEpiAct act;
} RtGemmEpiWpHook;

/* RtWpEpiFn for GEMM_EPI: the same lane-wise tile pass the unpacked engine runs, on rows [0, m)
 * and columns [c0, c1) just after the packed kernel stored them. */
static void rt_gemm_epi_wp_hook(const void *ctx, int64_t m, int64_t c0, int64_t c1) {
    const RtGemmEpiWpHook *h = (const RtGemmEpiWpHook *)ctx;
    rt_gemm_epi_apply_tile(h->c, h->bias, h->res, h->n, 0, m, c0, c1, h->act);
}

/* Runs GEMM_EPI on b's CPU_WPACK pack when one is registered for this [N, K] weight and the
 * product has the packed layout (A row-major, B^T): bf16 packs at every M (decode GEMV and
 * prefill), f32 packs from 2 rows up (one f32 row keeps the column-sharded GEMV, as plain GEMM
 * does in rt_wpack_gemm_try). The output then carries exactly the bits of the packed GEMM followed
 * by the unfused add / act ops. Returns false with C untouched when no pack applies. */
static bool rt_gemm_epi_wpack_try(RtState *st, const RtSlot *b, const float *ap,
                                  const float *biasp, const float *resp, float *cp,
                                  int64_t M, int64_t N, int64_t K,
                                  bool trans_a, bool trans_b, RtGemmEpiAct act) {
    if (trans_a || !trans_b || M <= 0 || N <= 0 || K <= 0) return false;
    int fmt = 0;
    const uint8_t *wp = rt_wpack_lookup(st, b, 0, N, K, NULL, &fmt);
    if (!wp) return false;
    RtGemmEpiWpHook h = { biasp, resp, cp, N, act };
    if (fmt == RT_WPACK_BF16)
        return rt_wp_bf16_gemm_epi(st, ap, wp, cp, M, N, K, rt_gemm_epi_wp_hook, &h);
#if defined(__AVX512F__)
    if (fmt == RT_WPACK_F32 && M > 1) {
        rt_wp_f32_gemm_epi(st, ap, (const float *)(const void *)wp, cp, M, N, K, rt_gemm_epi_wp_hook, &h);
        return true;
    }
#endif
    return false;
}

/* Executes f32 GEMM + fused cache-hot epilogue:
 *   act != RT_EPI_RELU_BWD: C = act(A @ B (+ bias[j]) (+ res[i,j]))
 *   act == RT_EPI_RELU_BWD: C = where(res[i,j] <= 0.0f, 0.0f, A @ B)
 * Reuses rt_gemm_f32_tile / rt_gemv_f32_nrange and matches unfused GEMM -> add -> act
 * bit-for-bit across all shapes (M, N, K) and thread counts. A B weight registered with
 * CPU_WPACK runs on its pack (rt_gemm_epi_wpack_try), matching the packed GEMM the same way. */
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

    if (b->numel == kn && rt_gemm_epi_wpack_try(st, b, ap, biasp, resp, cp, M, N, K, trans_a, trans_b, act))
        return true;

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
    bool small_tb = !trans_a && trans_b && M >= 2 && M <= 8;
    double min_work = small_tb ? 524288.0 : RT_GEMM_POOL_MIN_WORK;
    if (work >= min_work) {
#if defined(__AVX512F__)
        if (!small_tb && rt_gemm2_f32_covers(M, N, K, trans_a, trans_b)) {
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


/* -------------------------------------------------------------------------
 * Packed multi-row AVX-512 VNNI QGEMM over CPU_WPACK q8_vnni / q4_g32 weights.
 *
 * Both packs put 16 output columns in the 16 dword lanes of one zmm so a broadcast 4-byte
 * activation group feeds vpdpbusd directly: no horizontal reductions, and each weight vector
 * is loaded once for an 8-row (q8) or 4-row (q4) strip of A.
 *
 * q8_vnni (exact): layout [ceil(N/16)][ceil(K/4)][16][4] bytes of w ^ 0x80 (unsigned w + 128,
 *   zero K padding). Activations quantize per row exactly like rt_op_qgemm's q8_vnni path
 *   (rt_quant_compute_scale_f32 + rt_quant_round16_avx512), every dot is an exact int32 sum
 *   (K <= 65536), and the epilogue is the same ((double)(dot - 128 * asum) * as) * sw rounded
 *   once, so outputs are bit-identical to the unpacked kernel for every M and thread count.
 *   K is blocked in 2048-byte chunks for M > 8 so the A block and the 48-column weight panel
 *   stay in L2; the int32 partial dots live in the output buffer between chunks.
 * q4_g32 (prefill): layout [ceil(N/16)][K/8][16][4] bytes where byte b of lane j holds the
 *   unsigned codes (q + 8) of k = 8s + b (low nibble) and k = 8s + 4 + b (high nibble), then
 *   [ceil(N/16)][K/32][16] f32 group scales. vpandd / vpsrlw expand 64 nibbles per load and
 *   vpdpbusd multiplies them by int8 activations quantized per row (as q8_vnni); each group's
 *   exact int dot minus 8 * sum_group(a) is scaled by its f32 group scale in an fp32 lane
 *   accumulator and the row scale is applied once. This trades the f32-activation canonical
 *   q4 reduction (kept for M < RT_WPACK_Q4_MIN_M, i.e. decode) for int8 activation rounding,
 *   the standard Q4 x Q8 prefill contract.
 * ------------------------------------------------------------------------- */

#define RT_WPACK_Q4_MIN_M 4
#define RT_WPACK_Q8_MIN_M 2
#define RT_WPACK_Q8_KC 2048

/* Bytes of a q8_vnni pack. */
static bool rt_wpack_q8_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t g = rt_wp_ceil(n, 16), t = 0;
    return n > 0 && k > 0 && !__builtin_mul_overflow(g * 16, rt_wp_ceil(k, 4), &t) &&
           !__builtin_mul_overflow(t, (int64_t)4, out);
}

/* Bytes of a q4_g32 pack (codes then scales); K must be a multiple of 32. */
static bool rt_wpack_q4_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t g = rt_wp_ceil(n, 16), q = 0, s = 0;
    if (n <= 0 || k <= 0 || (k % 32) != 0) return false;
    return !__builtin_mul_overflow(g * 16, k / 2, &q) && !__builtin_mul_overflow(g * 16, (k / 32) * 4, &s) &&
           !__builtin_add_overflow(q, s, out);
}

typedef struct {
    const uint8_t *qw;
    const float *sc;
    uint8_t *dst;
    int64_t n, k;
    bool q4;
} RtWpqPackJob;

/* Repacks column groups [g0, g1) of a q8 or q4 weight. */
static void rt_wpq_pack_task(void *ctx, int tid, int nt) {
    const RtWpqPackJob *j = (const RtWpqPackJob *)ctx;
    int64_t ng16 = rt_wp_ceil(j->n, 16);
    int64_t g0 = ng16 * tid / nt, g1 = ng16 * (tid + 1) / nt;
    for (int64_t cg = g0; cg < g1; ++cg) {
        if (!j->q4) {
            int64_t kq = (j->k + 3) / 4;
            uint8_t *d = j->dst + (size_t)cg * (size_t)kq * 64u;
            for (int64_t s = 0; s < kq; ++s)
                for (int64_t l = 0; l < 16; ++l) {
                    int64_t col = cg * 16 + l;
                    for (int64_t b = 0; b < 4; ++b) {
                        int64_t kk = 4 * s + b;
                        uint8_t v = 0x80u;
                        if (col < j->n && kk < j->k) v = (uint8_t)(j->qw[col * j->k + kk] ^ 0x80u);
                        d[s * 64 + l * 4 + b] = v;
                    }
                }
            continue;
        }
        int64_t k8 = j->k / 8, ngrp = j->k / 32, hk = j->k / 2;
        uint8_t *d = j->dst + (size_t)cg * (size_t)k8 * 64u;
        float *ds = (float *)(void *)(j->dst + (size_t)ng16 * (size_t)k8 * 64u) + (size_t)cg * (size_t)ngrp * 16u;
        for (int64_t s = 0; s < k8; ++s)
            for (int64_t l = 0; l < 16; ++l) {
                int64_t col = cg * 16 + l;
                for (int64_t b = 0; b < 4; ++b) {
                    uint8_t lo = 8u, hi = 8u;
                    if (col < j->n) {
                        int64_t ka = 8 * s + b, kb = 8 * s + 4 + b;
                        uint8_t ba = j->qw[col * hk + ka / 2], bb = j->qw[col * hk + kb / 2];
                        lo = (uint8_t)((ka & 1) ? (ba >> 4) : (ba & 15u));
                        hi = (uint8_t)((kb & 1) ? (bb >> 4) : (bb & 15u));
                    }
                    d[s * 64 + l * 4 + b] = (uint8_t)(lo | (hi << 4));
                }
            }
        for (int64_t g = 0; g < ngrp; ++g)
            for (int64_t l = 0; l < 16; ++l) {
                int64_t col = cg * 16 + l;
                ds[g * 16 + l] = col < j->n ? j->sc[col * ngrp + g] : 0.0f;
            }
    }
}

/* True when this build and CPU run the packed VNNI kernels. */
static bool rt_wpack_vnni_supported(void) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__) && (defined(__GNUC__) || defined(__clang__))
    static int cached = -1;
    int v = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (v < 0) {
        __builtin_cpu_init();
        v = __builtin_cpu_supports("avx512vnni") && __builtin_cpu_supports("avx512bw") ? 1 : 0;
        __atomic_store_n(&cached, v, __ATOMIC_RELAXED);
    }
    return v == 1;
#else
    return false;
#endif
}

/* Builds a q8_vnni (q4 = false) or q4_g32 pack; false without VNNI. */
static bool rt_wpack_build_q(RtState *st, const uint8_t *qw, const float *sc, uint8_t *dst,
                             int64_t n, int64_t k, bool q4) {
    if (!rt_wpack_vnni_supported()) return false;
    RtWpqPackJob j = { qw, sc, dst, n, k, q4 };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wpq_pack_task, &j);
    else rt_wpq_pack_task(&j, 0, 1);
    return true;
}

#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
typedef struct {
    const float *a;
    int8_t *as8;      /* m x k quantized rows (row stride ka) */
    int32_t *gsum;    /* q4: m x k/32 group sums */
    float *ascale;
    int64_t *asum;
    uint8_t *azero;
    const uint8_t *wp;
    const float *sw;  /* q8: per-column scales */
    float *c;
    int64_t m, n, k, ka;
    bool q4;
    bool bad;         /* set by any worker that meets a nonfinite activation */
} RtWpqGemm;

/* Quantizes rows [r0, r1) exactly like rt_op_qgemm's q8_vnni activation path. */
static void rt_wpq_quant_rows(RtWpqGemm *g, int64_t r0, int64_t r1) {
    const __m512 vmin = _mm512_set1_ps(-127.0f), vmax = _mm512_set1_ps(127.0f);
    for (int64_t r = r0; r < r1; ++r) {
        const float *arow = g->a + r * g->k;
        int8_t *q = g->as8 + r * g->ka;
        float asc = 1.0f;
        bool all_zero = false;
        if (!rt_quant_compute_scale_f32(arow, g->k, 127.0f, &asc, &all_zero)) {
            __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED);
            all_zero = true;
        }
        g->azero[r] = all_zero ? 1 : 0;
        g->ascale[r] = all_zero ? 0.0f : asc;
        int64_t rsum = 0;
        if (all_zero) {
            memset(q, 0, (size_t)g->ka);
        } else {
            const __m512 vasc = _mm512_set1_ps(asc);
            int64_t j = 0;
            for (; j + 16 <= g->k; j += 16) {
                __m512i qi = rt_quant_round16_avx512(_mm512_loadu_ps(arow + j), vasc, vmin, vmax);
                rsum += (int64_t)_mm512_reduce_add_epi32(qi);
                _mm_storeu_si128((__m128i *)(void *)(q + j), _mm512_cvtsepi32_epi8(qi));
            }
            for (; j < g->k; ++j) {
                float x = arow[j];
                if (x == 0.0f) x = 0.0f;
                int32_t v = rt_rne_i32(x / asc);
                if (v < -127) v = -127;
                if (v > 127) v = 127;
                q[j] = (int8_t)v;
                rsum += v;
            }
            for (; j < g->ka; ++j) q[j] = 0;
        }
        g->asum[r] = rsum;
        if (g->q4) {
            int64_t ngrp = g->k / 32;
            for (int64_t gi = 0; gi < ngrp; ++gi) {
                int32_t s = 0;
                for (int64_t j = 0; j < 32; ++j) s += q[gi * 32 + j];
                g->gsum[r * ngrp + gi] = 8 * s;
            }
        }
    }
}

static void rt_wpq_quant_task(void *ctx, int tid, int nt) {
    RtWpqGemm *g = (RtWpqGemm *)ctx;
    rt_wpq_quant_rows(g, g->m * tid / nt, g->m * (tid + 1) / nt);
}

/* q8 MR x (16 * NV) int32 block over kq 4-byte steps, resuming partial dots kept in C. */
#define RT_WPQ8_UKR(MR, NV)                                                                      \
    static void rt_wpq8_ukr_##MR##_##NV(const int8_t *a, int64_t lda, const uint8_t *w,        \
                                        int64_t wstride, int32_t *c, int64_t ldc, int64_t kq,  \
                                        bool first) {                                          \
        __m512i acc[MR][NV];                                                                   \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r)                                   \
            _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v)                               \
                acc[r][v] = first ? _mm512_setzero_si512()                                     \
                                  : _mm512_loadu_si512((const void *)(c + r * ldc + 16 * v));  \
        for (int64_t s = 0; s < kq; ++s) {                                                     \
            __m512i wv[NV];                                                                    \
            _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v)                               \
                wv[v] = _mm512_loadu_si512((const void *)(w + v * wstride + s * 64));          \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                             \
                int32_t pr;                                                                    \
                memcpy(&pr, a + r * lda + 4 * s, sizeof(pr));                                  \
                __m512i av = _mm512_set1_epi32(pr);                                            \
                _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v)                           \
                    acc[r][v] = _mm512_dpbusd_epi32(acc[r][v], wv[v], av);                     \
            }                                                                                  \
        }                                                                                      \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r)                                   \
            _Pragma("GCC unroll 3") for (int v = 0; v < NV; ++v)                               \
                _mm512_storeu_si512((void *)(c + r * ldc + 16 * v), acc[r][v]);                \
    }
#define RT_WPQ8_UKR_ROWS(NV) \
    RT_WPQ8_UKR(1, NV) RT_WPQ8_UKR(2, NV) RT_WPQ8_UKR(3, NV) RT_WPQ8_UKR(4, NV) \
    RT_WPQ8_UKR(5, NV) RT_WPQ8_UKR(6, NV) RT_WPQ8_UKR(7, NV) RT_WPQ8_UKR(8, NV)
RT_WPQ8_UKR_ROWS(1)
RT_WPQ8_UKR_ROWS(2)
RT_WPQ8_UKR_ROWS(3)
#undef RT_WPQ8_UKR_ROWS
#undef RT_WPQ8_UKR

typedef void (*RtWpq8Ukr)(const int8_t *, int64_t, const uint8_t *, int64_t, int32_t *, int64_t, int64_t, bool);
static const RtWpq8Ukr rt_wpq8_ukrs[9][4] = {
    { NULL, NULL, NULL, NULL },
    { NULL, rt_wpq8_ukr_1_1, rt_wpq8_ukr_1_2, rt_wpq8_ukr_1_3 },
    { NULL, rt_wpq8_ukr_2_1, rt_wpq8_ukr_2_2, rt_wpq8_ukr_2_3 },
    { NULL, rt_wpq8_ukr_3_1, rt_wpq8_ukr_3_2, rt_wpq8_ukr_3_3 },
    { NULL, rt_wpq8_ukr_4_1, rt_wpq8_ukr_4_2, rt_wpq8_ukr_4_3 },
    { NULL, rt_wpq8_ukr_5_1, rt_wpq8_ukr_5_2, rt_wpq8_ukr_5_3 },
    { NULL, rt_wpq8_ukr_6_1, rt_wpq8_ukr_6_2, rt_wpq8_ukr_6_3 },
    { NULL, rt_wpq8_ukr_7_1, rt_wpq8_ukr_7_2, rt_wpq8_ukr_7_3 },
    { NULL, rt_wpq8_ukr_8_1, rt_wpq8_ukr_8_2, rt_wpq8_ukr_8_3 },
};

/* Converts the finished int32 dots of columns [c0, c0 + nc) to f32 in place. */
static void rt_wpq8_epilogue(const RtWpqGemm *g, int64_t c0, int64_t nc) {
    for (int64_t r = 0; r < g->m; ++r) {
        float *crow = g->c + r * g->n + c0;
        if (g->azero[r]) {
            for (int64_t j = 0; j < nc; ++j) crow[j] = 0.0f;
            continue;
        }
        const int32_t *irow = (const int32_t *)(const void *)crow;
        double as = (double)g->ascale[r];
        int64_t b128 = 128LL * g->asum[r];
        for (int64_t j = 0; j < nc; ++j) {
            int32_t dot;
            memcpy(&dot, irow + j, sizeof(dot));
            crow[j] = (float)((double)((int64_t)dot - b128) * as * (double)g->sw[c0 + j]);
        }
    }
}

/* Int32 tile staging for a column panel narrower than 48 (or a ragged N): the microkernels
 * always write whole 16-lane vectors, so ragged panels go through this stack tile. */
static void rt_wpq8_panel(const RtWpqGemm *g, int64_t cg, int64_t nv, int64_t k0, int64_t kq,
                          int32_t *tile, int64_t ldt) {
    int64_t strips = (g->m + 7) / 8;
    const uint8_t *w = g->wp + (size_t)cg * (size_t)(g->ka / 4) * 64u + (size_t)(k0 / 4) * 64u;
    int64_t wstride = (g->ka / 4) * 64;
    for (int64_t s = 0; s < strips; ++s) {
        int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
        rt_wpq8_ukrs[r1 - r0][nv](g->as8 + r0 * g->ka + k0, g->ka, w, wstride, tile + r0 * ldt, ldt, kq, k0 == 0);
    }
}

/* One worker's column groups: 48-column panels, K blocked for M > 8. */
static void rt_wpq8_task(void *ctx, int tid, int nt) {
    const RtWpqGemm *g = (const RtWpqGemm *)ctx;
    int64_t ng16 = rt_wp_ceil(g->n, 16);
    int64_t g0 = ng16 * tid / nt, g1 = ng16 * (tid + 1) / nt;
    int64_t kcb = g->m <= 8 ? g->ka : RT_WPACK_Q8_KC;
    bool direct = (g->n % 16) == 0;
    int32_t *tile = NULL;
    if (!direct) {
        tile = (int32_t *)malloc((size_t)g->m * 48u * sizeof(int32_t));
        if (!tile) { __atomic_store_n((bool *)&g->bad, true, __ATOMIC_RELAXED); return; }
    }
    for (int64_t cg = g0; cg < g1; cg += 3) {
        int64_t nv = g1 - cg < 3 ? g1 - cg : 3;
        int64_t c0 = cg * 16;
        int64_t nc = g->n - c0 < nv * 16 ? g->n - c0 : nv * 16;
        for (int64_t k0 = 0; k0 < g->ka; k0 += kcb) {
            int64_t kc = g->ka - k0 < kcb ? g->ka - k0 : kcb;
            if (direct) rt_wpq8_panel(g, cg, nv, k0, kc / 4, (int32_t *)(void *)(g->c + c0), g->n);
            else rt_wpq8_panel(g, cg, nv, k0, kc / 4, tile, 48);
        }
        if (!direct)
            for (int64_t r = 0; r < g->m; ++r) memcpy(g->c + r * g->n + c0, tile + r * 48, (size_t)nc * 4u);
        rt_wpq8_epilogue(g, c0, nc);
    }
    free(tile);
}

/* q4 MR x 32 block over all K/32 groups of one 32-column panel (two 16-column groups). */
#define RT_WPQ4_UKR(MR)                                                                          \
    static void rt_wpq4_ukr_##MR(const RtWpqGemm *g, int64_t r0, int64_t cg, int nv) {         \
        const int64_t k8 = g->k / 8, ngrp = g->k / 32;                                         \
        const int64_t ng16 = rt_wp_ceil(g->n, 16);                                                 \
        const uint8_t *w0 = g->wp + (size_t)cg * (size_t)k8 * 64u;                             \
        const uint8_t *w1 = nv > 1 ? w0 + (size_t)k8 * 64u : w0;                               \
        const float *s0 = (const float *)(const void *)(g->wp + (size_t)ng16 * (size_t)k8 * 64u) + \
                          (size_t)cg * (size_t)ngrp * 16u;                                     \
        const float *s1 = nv > 1 ? s0 + ngrp * 16 : s0;                                        \
        const __m512i m4 = _mm512_set1_epi8(0x0F);                                             \
        __m512 f0[MR], f1[MR];                                                                 \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                 \
            f0[r] = _mm512_setzero_ps();                                                       \
            f1[r] = _mm512_setzero_ps();                                                       \
        }                                                                                      \
        for (int64_t gi = 0; gi < ngrp; ++gi) {                                                \
            __m512i i0[MR], i1[MR];                                                            \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                             \
                i0[r] = _mm512_set1_epi32(-g->gsum[(r0 + r) * ngrp + gi]);                     \
                i1[r] = i0[r];                                                                 \
            }                                                                                  \
            _Pragma("GCC unroll 4") for (int st = 0; st < 4; ++st) {                           \
                int64_t s = gi * 4 + st;                                                       \
                __m512i v0 = _mm512_loadu_si512((const void *)(w0 + s * 64));                  \
                __m512i v1 = _mm512_loadu_si512((const void *)(w1 + s * 64));                  \
                __m512i l0 = _mm512_and_si512(v0, m4);                                         \
                __m512i h0 = _mm512_and_si512(_mm512_srli_epi16(v0, 4), m4);                   \
                __m512i l1 = _mm512_and_si512(v1, m4);                                         \
                __m512i h1 = _mm512_and_si512(_mm512_srli_epi16(v1, 4), m4);                   \
                _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                         \
                    const int8_t *ar = g->as8 + (r0 + r) * g->ka + 8 * s;                      \
                    int32_t plo, phi;                                                          \
                    memcpy(&plo, ar, 4);                                                       \
                    memcpy(&phi, ar + 4, 4);                                                   \
                    __m512i alo = _mm512_set1_epi32(plo), ahi = _mm512_set1_epi32(phi);        \
                    i0[r] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(i0[r], l0, alo), h0, ahi); \
                    i1[r] = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(i1[r], l1, alo), h1, ahi); \
                }                                                                              \
            }                                                                                  \
            __m512 sc0 = _mm512_loadu_ps(s0 + gi * 16), sc1 = _mm512_loadu_ps(s1 + gi * 16);   \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                             \
                f0[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(i0[r]), sc0, f0[r]);                \
                f1[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(i1[r]), sc1, f1[r]);                \
            }                                                                                  \
        }                                                                                      \
        int64_t c0 = cg * 16;                                                                  \
        int64_t nc = g->n - c0 < 16 * nv ? g->n - c0 : 16 * nv;                                \
        __mmask16 mk0 = nc >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << nc) - 1u);           \
        __mmask16 mk1 = nc >= 32 ? (__mmask16)0xFFFF : nc <= 16 ? (__mmask16)0                 \
                                                     : (__mmask16)((1u << (nc - 16)) - 1u);    \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                 \
            float *crow = g->c + (r0 + r) * g->n + c0;                                         \
            __m512 as = _mm512_set1_ps(g->azero[r0 + r] ? 0.0f : g->ascale[r0 + r]);           \
            _mm512_mask_storeu_ps(crow, mk0, _mm512_mul_ps(f0[r], as));                        \
            if (mk1) _mm512_mask_storeu_ps(crow + 16, mk1, _mm512_mul_ps(f1[r], as));          \
        }                                                                                      \
    }
RT_WPQ4_UKR(1)
RT_WPQ4_UKR(2)
RT_WPQ4_UKR(3)
RT_WPQ4_UKR(4)
#undef RT_WPQ4_UKR

typedef void (*RtWpq4Ukr)(const RtWpqGemm *, int64_t, int64_t, int);
static const RtWpq4Ukr rt_wpq4_ukrs[5] = { NULL, rt_wpq4_ukr_1, rt_wpq4_ukr_2, rt_wpq4_ukr_3, rt_wpq4_ukr_4 };

/* One worker's 32-column q4 panels, every 4-row strip of A per panel. */
static void rt_wpq4_task(void *ctx, int tid, int nt) {
    const RtWpqGemm *g = (const RtWpqGemm *)ctx;
    int64_t ng16 = rt_wp_ceil(g->n, 16);
    int64_t np = (ng16 + 1) / 2;
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
    int64_t strips = (g->m + 3) / 4;
    for (int64_t p = p0; p < p1; ++p) {
        int64_t cg = 2 * p;
        int nv = cg + 1 < ng16 ? 2 : 1;
        for (int64_t s = 0; s < strips; ++s) {
            int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
            rt_wpq4_ukrs[r1 - r0](g, r0, cg, nv);
        }
    }
}
#endif

/* Runs a packed q8_vnni / q4_g32 product into the fresh f32 slot c; false on a nonfinite
 * activation (no partial output escapes: the caller frees the slot). */
static bool rt_wpq_gemm(RtState *st, const float *a, const uint8_t *wp, const float *sw, float *c,
                        int64_t m, int64_t n, int64_t k, bool q4) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
    int64_t ka = q4 ? k : rt_wp_ceil(k, 4) * 4;
    int64_t ngrp = q4 ? k / 32 : 0;
    size_t bytes = (size_t)m * (size_t)ka + (size_t)m * (size_t)ngrp * 4u + (size_t)m * 21u + 64u;
    uint8_t *buf = (uint8_t *)rt_wp_scratch(bytes);
    if (!buf) return false;
    RtWpqGemm g;
    memset(&g, 0, sizeof(g));
    g.ascale = (float *)(void *)buf;
    g.asum = (int64_t *)(void *)(buf + (size_t)m * 4u + ((8u - ((size_t)m * 4u) % 8u) % 8u));
    g.gsum = (int32_t *)(void *)((uint8_t *)g.asum + (size_t)m * 8u);
    g.azero = (uint8_t *)(g.gsum + m * ngrp);
    g.as8 = (int8_t *)(g.azero + m);
    g.a = a; g.wp = wp; g.sw = sw; g.c = c;
    g.m = m; g.n = n; g.k = k; g.ka = ka; g.q4 = q4; g.bad = false;
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    int qt = (double)m * (double)k < 65536.0 ? 1 : (m < nt ? (int)m : nt);
    if (qt > 1) rt_pool_run(&st->pool, qt, rt_wpq_quant_task, &g);
    else rt_wpq_quant_rows(&g, 0, m);
    if (!g.bad) {
        int64_t units = q4 ? rt_wp_ceil(rt_wp_ceil(n, 16), 2) : rt_wp_ceil(n, 16);
        double work = (double)m * (double)n * (double)k;
        double wbytes = q4 ? 0.5 * (double)n * (double)k : (double)n * (double)k;
        int gt = work < 524288.0 ? 1 : rt_wp_decode_cap(units < nt ? (int)units : nt, m, wbytes);
        RtPoolTaskFn fn = q4 ? rt_wpq4_task : rt_wpq8_task;
        if (gt > 1) rt_pool_run(&st->pool, gt, fn, &g);
        else fn(&g, 0, 1);
    }
    return !g.bad;
#else
    (void)st; (void)a; (void)wp; (void)sw; (void)c; (void)m; (void)n; (void)k; (void)q4;
    return false;
#endif
}

/* -------------------------------------------------------------------------
 * Packed q8_0 (f32 activations x int8 weights) prefill GEMM over CPU_WPACK q8_0 packs.
 *
 * Layout: ceil(N / 32) panels of [k][32] int8 weights (zero-padded columns). The MR x 32
 * microkernel widens each 32-byte weight row to two f32 vectors once (vpmovsxbd + vcvtdq2ps,
 * exact) and reuses them across up to 12 rows of A, so every output is one fp32 FMA chain over
 * ascending k followed by rt_ops.h's q8_0 epilogue (dot * scale, with the same f64 recompute
 * when that product is not finite). The dot runs in a different (sequential) order from the
 * unpacked 16-lane kernel, so packed prefill rows agree with it to f32 rounding rather than bit
 * for bit; M < RT_WPACK_Q8_MIN_M (decode) keeps the unpacked kernel.
 * ------------------------------------------------------------------------- */

/* Bytes of a q8_0 prefill pack: panels x K x 32. */
static bool rt_wpack_q80_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t p = rt_wp_ceil(n, 32), t = 0;
    return n > 0 && k > 0 && !__builtin_mul_overflow(p * 32, k, &t) && (*out = t, true);
}

#if defined(__AVX512F__)
typedef struct {
    const int8_t *qw;
    int8_t *dst;
    int64_t n, k;
} RtWpq0PackJob;

static void rt_wpq0_pack_task(void *ctx, int tid, int nt) {
    const RtWpq0PackJob *j = (const RtWpq0PackJob *)ctx;
    int64_t np = rt_wp_ceil(j->n, 32);
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
    for (int64_t p = p0; p < p1; ++p) {
        int8_t *d = j->dst + (size_t)p * (size_t)j->k * 32u;
        for (int64_t r = 0; r < 32; ++r) {
            int64_t col = p * 32 + r;
            const int8_t *src = col < j->n ? j->qw + col * j->k : NULL;
            for (int64_t c = 0; c < j->k; ++c) d[c * 32 + r] = src ? src[c] : 0;
        }
    }
}

#endif

/* Builds a q8_0 prefill pack; false without AVX-512F. */
static bool rt_wpack_build_q80(RtState *st, const uint8_t *qw, uint8_t *dst, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    RtWpq0PackJob j = { (const int8_t *)qw, (int8_t *)dst, n, k };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_wpq0_pack_task, &j);
    else rt_wpq0_pack_task(&j, 0, 1);
    return true;
#else
    (void)st; (void)qw; (void)dst; (void)n; (void)k;
    return false;
#endif
}

#if defined(__AVX512F__)
#define RT_WPQ0_UKR(MR)                                                                          \
    static void rt_wpq0_ukr_##MR(const float *a, int64_t lda, const int8_t *w, float *c,       \
                                 int64_t ldc, int64_t kc, bool first) {                        \
        __m512 acc0[MR], acc1[MR];                                                             \
        _Pragma("GCC unroll 16") for (int r = 0; r < MR; ++r) {                                \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc);              \
            acc1[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 16);         \
        }                                                                                      \
        for (int64_t kk = 0; kk < kc; ++kk) {                                                  \
            __m256i wb = _mm256_loadu_si256((const __m256i *)(const void *)(w + kk * 32));     \
            __m512 w0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm256_castsi256_si128(wb)));  \
            __m512 w1 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm256_extracti128_si256(wb, 1))); \
            _Pragma("GCC unroll 16") for (int r = 0; r < MR; ++r) {                            \
                __m512 av = _mm512_set1_ps(a[r * lda + kk]);                                   \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                    \
                acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                    \
            }                                                                                  \
        }                                                                                      \
        _Pragma("GCC unroll 16") for (int r = 0; r < MR; ++r) {                                \
            _mm512_storeu_ps(c + r * ldc, acc0[r]);                                            \
            _mm512_storeu_ps(c + r * ldc + 16, acc1[r]);                                       \
        }                                                                                      \
    }
RT_WPQ0_UKR(1)
RT_WPQ0_UKR(2)
RT_WPQ0_UKR(3)
RT_WPQ0_UKR(4)
RT_WPQ0_UKR(5)
RT_WPQ0_UKR(6)
RT_WPQ0_UKR(7)
RT_WPQ0_UKR(8)
RT_WPQ0_UKR(9)
RT_WPQ0_UKR(10)
RT_WPQ0_UKR(11)
RT_WPQ0_UKR(12)
#undef RT_WPQ0_UKR

typedef void (*RtWpq0Ukr)(const float *, int64_t, const int8_t *, float *, int64_t, int64_t, bool);
static const RtWpq0Ukr rt_wpq0_ukrs[13] = {
    NULL, rt_wpq0_ukr_1, rt_wpq0_ukr_2, rt_wpq0_ukr_3, rt_wpq0_ukr_4, rt_wpq0_ukr_5, rt_wpq0_ukr_6,
    rt_wpq0_ukr_7, rt_wpq0_ukr_8, rt_wpq0_ukr_9, rt_wpq0_ukr_10, rt_wpq0_ukr_11, rt_wpq0_ukr_12
};

typedef struct {
    const float *a;
    const int8_t *wp, *qw;
    const float *sw;
    float *c;
    int64_t m, n, k;
    bool bad;
} RtWpq0Gemm;

/* One worker's panels: a 32-column tile of C accumulates in a per-thread stack tile, then the
 * q8_0 epilogue scales each finished dot into C. */
static void rt_wpq0_task(void *ctx, int tid, int nt) {
    const RtWpq0Gemm *g = (const RtWpq0Gemm *)ctx;
    int64_t np = rt_wp_ceil(g->n, 32);
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
    int64_t strips = (g->m + 11) / 12;
    enum { KC = 2048 };
    if (p0 >= p1) return;
    float *tile = (float *)rt_wp_scratch((size_t)g->m * 32u * sizeof(float));
    if (!tile) {
        __atomic_store_n((bool *)&g->bad, true, __ATOMIC_RELAXED);
        return;
    }
    for (int64_t p = p0; p < p1; ++p) {
        int64_t c0 = p * 32, nc = g->n - c0 < 32 ? g->n - c0 : 32;
        for (int64_t k0 = 0; k0 < g->k; k0 += KC) {
            int64_t kc = g->k - k0 < KC ? g->k - k0 : KC;
            const int8_t *wp = g->wp + ((size_t)p * (size_t)g->k + (size_t)k0) * 32u;
            for (int64_t s = 0; s < strips; ++s) {
                int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
                rt_wpq0_ukrs[r1 - r0](g->a + r0 * g->k + k0, g->k, wp, tile + r0 * 32, 32, kc, k0 == 0);
            }
        }
        for (int64_t r = 0; r < g->m; ++r)
            for (int64_t j = 0; j < nc; ++j)
                g->c[r * g->n + c0 + j] = rt_scale_q8_dot(tile[r * 32 + j], g->sw[c0 + j], g->a + r * g->k,
                                                          g->qw + (c0 + j) * g->k, g->k);
    }
}
#endif

/* Runs a packed q8_0 product into c; false when unavailable (the caller frees c's slot). */
static bool rt_wpq0_gemm(RtState *st, const float *a, const uint8_t *wp, const uint8_t *qw, const float *sw,
                         float *c, int64_t m, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    RtWpq0Gemm g = { a, (const int8_t *)wp, (const int8_t *)qw, sw, c, m, n, k, false };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    int64_t np = rt_wp_ceil(n, 32);
    int gt = (double)m * (double)n * (double)k < 524288.0 ? 1 : rt_wp_decode_cap(np < nt ? (int)np : nt, m, (double)n * (double)k);
    if (gt > 1) rt_pool_run(&st->pool, gt, rt_wpq0_task, &g);
    else rt_wpq0_task(&g, 0, 1);
    return !g.bad;
#else
    (void)st; (void)a; (void)wp; (void)qw; (void)sw; (void)c; (void)m; (void)n; (void)k;
    return false;
#endif
}

/* QGEMM interposer: q8_vnni / q8_0 (M >= RT_WPACK_Q8_MIN_M) and q4_g32 (M >= RT_WPACK_Q4_MIN_M) on a weight with
 * a live CPU_WPACK pack run the packed kernels; everything else, and every validation failure,
 * runs rt_op_qgemm unchanged (the parenthesized name bypasses the macro below). */
static bool rt_wpack_qgemm(RtState *st, const char *mode_str, const RtSlot *a, const RtSlot *qw,
                           const RtSlot *sc, int64_t m, int64_t n, int64_t k,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    bool q8 = mode_str && strcmp(mode_str, "q8_vnni") == 0 && m >= RT_WPACK_Q8_MIN_M;
    bool q4 = mode_str && strcmp(mode_str, "q4_g32") == 0 && m >= RT_WPACK_Q4_MIN_M;
    bool q0 = mode_str && strcmp(mode_str, "q8_0") == 0 && m >= RT_WPACK_Q8_MIN_M;
    int64_t mk = 0, nk = 0, mn = 0;
    if ((q8 || q4 || q0) && !st->is_cuda && a && qw && sc && !a->is_cuda && !qw->is_cuda && !sc->is_cuda &&
        a->dtype == DT_F32 && qw->dtype == DT_U8 && sc->dtype == DT_F32 && m >= 1 && n >= 1 && k >= 1 &&
        k <= 65536 && !__builtin_mul_overflow(m, k, &mk) && !__builtin_mul_overflow(n, k, &nk) &&
        !__builtin_mul_overflow(m, n, &mn) && a->numel == mk &&
        (!q4 ? (qw->numel == nk && sc->numel == n) : ((k % 32) == 0 && qw->numel == nk / 2 && sc->numel == nk / 32))) {
        const uint8_t *wp = rt_wpack_lookup(st, qw, q8 ? RT_WPACK_Q8 : q4 ? RT_WPACK_Q4 : RT_WPACK_Q80, n, k,
                                            sc->host_ptr, NULL);
        bool scales_ok = wp != NULL;
        for (int64_t i = 0; scales_ok && q8 && i < n; ++i) scales_ok = isfinite(((const float *)sc->host_ptr)[i]);
        if (scales_ok) {
            int slot = rt_alloc_slot_ex(st, DT_F32, mn, false, out_h, errbuf, errsz);
            if (slot < 0) return rt_op_err(errcode, NULL, 0, "OOM", "");
            bool done = q0 ? rt_wpq0_gemm(st, (const float *)a->host_ptr, wp, (const uint8_t *)qw->host_ptr,
                                          (const float *)sc->host_ptr, (float *)st->slots[slot].host_ptr, m, n, k)
                           : rt_wpq_gemm(st, (const float *)a->host_ptr, wp, (const float *)sc->host_ptr,
                                         (float *)st->slots[slot].host_ptr, m, n, k, q4);
            if (done) return true;
            rt_free_slot_idx(st, slot);
            *out_h = 0;
        }
    }
    return (rt_op_qgemm)(st, mode_str, a, qw, sc, m, n, k, out_h, errcode, errbuf, errsz);
}
#define rt_op_qgemm(...) rt_wpack_qgemm(__VA_ARGS__)


/* -------------------------------------------------------------------------
 * Pool-parallel large elementwise, cast, concat and strided-copy ops for inference steps.
 *
 * A prefill or batched-decode step applies SwiGLU (silu, mul), residual adds, RMSNorm
 * broadcasts and f64 RoPE rotations to [tokens, d_ff] / [tokens, d] activations; rt_ops.h
 * runs these on the calling thread while the pool idles. For operands of at least
 * RT_EWP_MIN elements this layer splits the work across the pool:
 *   - EW_UNARY silu (f32) and same-shape EW_BINARY add / sub / mul (f32, f64): 16-aligned
 *     chunks of the same lane-wise kernel (rt_avx512_silu_ps, or one IEEE add/sub/mul);
 *   - CAST f32 <-> f64: chunks of the same exact widening / round-to-nearest narrowing;
 *   - CONCAT2 and rank-2 / rank-3 COPY_STRIDED gathers of 4- or 8-byte elements into a
 *     fresh contiguous output: row blocks of plain copies, after the same bounds checks.
 * Every result is therefore bit-identical to the serial op for any thread count; every other
 * op, dtype, layout, broadcast or size defers to rt_ops.h unchanged.
 * ------------------------------------------------------------------------- */

#define RT_EWP_MIN 32768

/* Worker count for a pooled elementwise job (1 = run serially in rt_ops.h). */
static inline int rt_ewp_threads(RtState *st, int64_t n) {
    if (st->is_cuda || n < RT_EWP_MIN) return 1;
    rt_pool_init(&st->pool);
    return st->pool.nthreads > 1 ? st->pool.nthreads : 1;
}

#if defined(__AVX512F__)
typedef struct {
    const void *a, *b;
    void *o;
    int64_t n;
    int op;   /* 0 add, 1 sub, 2 mul, 3 silu, 4 cast f32->f64, 5 cast f64->f32 */
    bool f64; /* binary ops on doubles */
} RtEwpJob;

/* Binary ops over [i0, i1) in f32 or f64. */
static void rt_ewp_binary_range(const RtEwpJob *j, int64_t i0, int64_t i1) {
    int64_t i = i0;
    if (j->f64) {
        const double *a = (const double *)j->a, *b = (const double *)j->b;
        double *o = (double *)j->o;
        for (; i + 8 <= i1; i += 8) {
            __m512d x = _mm512_loadu_pd(a + i), y = _mm512_loadu_pd(b + i);
            _mm512_storeu_pd(o + i, j->op == 0 ? _mm512_add_pd(x, y) : j->op == 1 ? _mm512_sub_pd(x, y) : _mm512_mul_pd(x, y));
        }
        for (; i < i1; ++i) o[i] = j->op == 0 ? a[i] + b[i] : j->op == 1 ? a[i] - b[i] : a[i] * b[i];
        return;
    }
    const float *a = (const float *)j->a, *b = (const float *)j->b;
    float *o = (float *)j->o;
    for (; i + 16 <= i1; i += 16) {
        __m512 x = _mm512_loadu_ps(a + i), y = _mm512_loadu_ps(b + i);
        _mm512_storeu_ps(o + i, j->op == 0 ? _mm512_add_ps(x, y) : j->op == 1 ? _mm512_sub_ps(x, y) : _mm512_mul_ps(x, y));
    }
    for (; i < i1; ++i) o[i] = j->op == 0 ? a[i] + b[i] : j->op == 1 ? a[i] - b[i] : a[i] * b[i];
}

static void rt_ewp_task(void *ctx, int tid, int nt) {
    const RtEwpJob *j = (const RtEwpJob *)ctx;
    int64_t units = rt_wp_ceil(j->n, 16);
    int64_t i0 = (units * tid / nt) * 16, i1 = (units * (tid + 1) / nt) * 16;
    if (i1 > j->n) i1 = j->n;
    if (i0 >= i1) return;
    if (j->op == 3) {
        rt_avx512_map_ps((float *)j->o + i0, (const float *)j->a + i0, i1 - i0, rt_avx512_silu_ps);
    } else if (j->op == 4) {
        const float *a = (const float *)j->a;
        double *o = (double *)j->o;
        int64_t i = i0;
        for (; i + 8 <= i1; i += 8) _mm512_storeu_pd(o + i, _mm512_cvtps_pd(_mm256_loadu_ps(a + i)));
        for (; i < i1; ++i) o[i] = (double)a[i];
    } else if (j->op == 5) {
        const double *a = (const double *)j->a;
        float *o = (float *)j->o;
        int64_t i = i0;
        for (; i + 8 <= i1; i += 8) _mm256_storeu_ps(o + i, _mm512_cvtpd_ps(_mm512_loadu_pd(a + i)));
        for (; i < i1; ++i) o[i] = (float)a[i];
    } else {
        rt_ewp_binary_range(j, i0, i1);
    }
}

/* Runs a covered op into a fresh slot of out_dt; false (nothing allocated) when not covered. */
static bool rt_ewp_run(RtState *st, int op, bool f64, const RtSlot *a, const RtSlot *b, RtDtype out_dt,
                       uint64_t *out_h, bool *ok, char *errcode, char *errbuf, size_t errsz) {
    int nt = rt_ewp_threads(st, a->numel);
    if (nt <= 1) return false;
    int slot = rt_alloc_slot_ex(st, out_dt, a->numel, false, out_h, errbuf, errsz);
    if (slot < 0) {
        *ok = rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
        return true;
    }
    RtEwpJob j = { a->host_ptr, b ? b->host_ptr : NULL, st->slots[slot].host_ptr, a->numel, op, f64 };
    rt_pool_run(&st->pool, nt, rt_ewp_task, &j);
    *ok = true;
    return true;
}

/* True for a host slot of dtype dt with a buffer. */
static inline bool rt_ewp_host(const RtSlot *s, RtDtype dt) {
    return s && !s->is_cuda && s->dtype == dt && s->host_ptr;
}
#endif

/* EW_UNARY interposer (f32 silu; see above). */
static bool rt_ewp_unary(RtState *st, const char *op, const RtSlot *in, uint64_t *out_h,
                         char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    bool ok = false;
    if (op && strcmp(op, "silu") == 0 && rt_ewp_host(in, DT_F32) &&
        rt_ewp_run(st, 3, false, in, NULL, DT_F32, out_h, &ok, errcode, errbuf, errsz))
        return ok;
#endif
    return (rt_op_ew_unary)(st, op, in, out_h, errcode, errbuf, errsz);
}

/* EW_BINARY interposer (same-shape f32 / f64 add, sub, mul; see above). */
static bool rt_ewp_binary(RtState *st, const char *op, const RtSlot *a, const RtSlot *b,
                          uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    int code = !op ? -1 : strcmp(op, "add") == 0 ? 0 : strcmp(op, "sub") == 0 ? 1 : strcmp(op, "mul") == 0 ? 2 : -1;
    RtDtype dt = a ? a->dtype : DT_F32;
    bool ok = false;
    if (code >= 0 && (dt == DT_F32 || dt == DT_F64) && rt_ewp_host(a, dt) && rt_ewp_host(b, dt) &&
        a->numel == b->numel && rt_ewp_run(st, code, dt == DT_F64, a, b, dt, out_h, &ok, errcode, errbuf, errsz))
        return ok;
#endif
    return (rt_op_ew_binary)(st, op, a, b, out_h, errcode, errbuf, errsz);
}

/* CAST interposer (f32 <-> f64; see above). */
static bool rt_ewp_cast(RtState *st, RtDtype dst_dt, const RtSlot *in, uint64_t *out_h,
                        char *errcode, char *errbuf, size_t errsz) {
#if defined(__AVX512F__)
    bool ok = false;
    if (((dst_dt == DT_F64 && rt_ewp_host(in, DT_F32)) || (dst_dt == DT_F32 && rt_ewp_host(in, DT_F64))) &&
        rt_ewp_run(st, dst_dt == DT_F64 ? 4 : 5, false, in, NULL, dst_dt, out_h, &ok, errcode, errbuf, errsz))
        return ok;
#endif
    return (rt_op_cast)(st, dst_dt, in, out_h, errcode, errbuf, errsz);
}
#define rt_op_ew_unary(...) rt_ewp_unary(__VA_ARGS__)
#define rt_op_ew_binary(...) rt_ewp_binary(__VA_ARGS__)
#define rt_op_cast(...) rt_ewp_cast(__VA_ARGS__)

/* Row-block copy job shared by CONCAT2 and COPY_STRIDED (esz-byte elements). */
typedef struct {
    const uint8_t *a, *b;
    uint8_t *o;
    size_t esz;
    int64_t rows, acols, bcols;           /* CONCAT2 */
    int64_t d1, cols, off, s0, s1, s2;    /* COPY_STRIDED: rows x d1 x cols (d1 = 1 for rank 2) */
    bool concat;
} RtCpyJob;

/* One output row of a strided gather: cols elements from src at element stride s. */
static inline void rt_cpy_row(uint8_t *dst, const uint8_t *src, int64_t cols, int64_t s, size_t esz) {
    if (s == 1) {
        memcpy(dst, src, (size_t)cols * esz);
    } else if (esz == 4) {
        for (int64_t c = 0; c < cols; ++c) memcpy(dst + (size_t)c * 4u, src + (c * s) * 4, 4);
    } else {
        for (int64_t c = 0; c < cols; ++c) memcpy(dst + (size_t)c * 8u, src + (c * s) * 8, 8);
    }
}

static void rt_cpy_task(void *ctx, int tid, int nt) {
    const RtCpyJob *j = (const RtCpyJob *)ctx;
    int64_t r0 = j->rows * tid / nt, r1 = j->rows * (tid + 1) / nt;
    for (int64_t r = r0; r < r1; ++r) {
        if (j->concat) {
            size_t ab = (size_t)j->acols * j->esz, bb = (size_t)j->bcols * j->esz;
            memcpy(j->o + (size_t)r * (ab + bb), j->a + (size_t)r * ab, ab);
            memcpy(j->o + (size_t)r * (ab + bb) + ab, j->b + (size_t)r * bb, bb);
            continue;
        }
        for (int64_t q = 0; q < j->d1; ++q) {
            int64_t e = j->off + r * j->s0 + q * j->s1;
            rt_cpy_row(j->o + (size_t)((r * j->d1 + q) * j->cols) * j->esz, j->a + e * (int64_t)j->esz,
                       j->cols, j->s2, j->esz);
        }
    }
}

/* CONCAT2 interposer: row-blocked when the output has at least RT_EWP_MIN elements and >= 2 rows. */
static bool rt_cpy_concat2(RtState *st, const RtSlot *a, const RtSlot *b, int64_t rows, int64_t a_cols,
                           int64_t b_cols, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int64_t an = 0, bn = 0, total = 0;
    if (a && b && !a->is_cuda && !b->is_cuda && a->dtype == b->dtype && a->host_ptr && b->host_ptr &&
        rows >= 2 && a_cols > 0 && b_cols > 0 && !__builtin_mul_overflow(rows, a_cols, &an) &&
        !__builtin_mul_overflow(rows, b_cols, &bn) && !__builtin_add_overflow(an, bn, &total) &&
        an == a->numel && bn == b->numel && rt_dtype_size(a->dtype) > 0) {
        int nt = rt_ewp_threads(st, total);
        if (nt > rows) nt = (int)rows;
        if (nt > 1) {
            int slot = rt_alloc_slot_ex(st, a->dtype, total, false, out_h, errbuf, errsz);
            if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
            RtCpyJob j;
            memset(&j, 0, sizeof(j));
            j.a = (const uint8_t *)a->host_ptr; j.b = (const uint8_t *)b->host_ptr;
            j.o = (uint8_t *)st->slots[slot].host_ptr; j.esz = rt_dtype_size(a->dtype);
            j.rows = rows; j.acols = a_cols; j.bcols = b_cols; j.concat = true;
            rt_pool_run(&st->pool, nt, rt_cpy_task, &j);
            return true;
        }
    }
    return (rt_op_concat2)(st, a, b, rows, a_cols, b_cols, out_h, errcode, errbuf, errsz);
}
#define rt_op_concat2(...) rt_cpy_concat2(__VA_ARGS__)

/* Adds span * stride to lo or hi (by sign); false on overflow. */
static inline bool rt_cpy_span(int64_t extent, int64_t stride, int64_t *lo, int64_t *hi) {
    int64_t d = 0;
    if (__builtin_mul_overflow(extent - 1, stride, &d)) return false;
    return d < 0 ? !__builtin_add_overflow(*lo, d, lo) : !__builtin_add_overflow(*hi, d, hi);
}

/* COPY_STRIDED interposer: rank-2 / rank-3 gathers of 4- or 8-byte elements, every extent > 1,
 * into a fresh contiguous row-major output that it fully overwrites (out_off 0, total ==
 * out_numel). Bounds are proven exactly like rt_op_copy_strided before any copy. */
static bool rt_cs_copy_strided(RtState *st, const RtSlot *in, int rank, int64_t in_off,
                               const int64_t *shape, const int64_t *in_strides,
                               int64_t out_numel, int64_t out_off, const int64_t *out_strides,
                               uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    size_t esz = in ? rt_dtype_size(in->dtype) : 0;
    if (!st->is_cuda && in && !in->is_cuda && in->host_ptr && (esz == 4 || esz == 8) && (rank == 2 || rank == 3) &&
        shape && in_strides && out_strides && out_off == 0 && in_off >= 0) {
        int64_t d0 = shape[0], d1 = rank == 3 ? shape[1] : 1, d2 = shape[rank - 1], t01 = 0, total = 0;
        bool ok = d0 > 1 && d2 > 1 && (rank == 2 || d1 > 1) && !__builtin_mul_overflow(d0, d1, &t01) &&
                  !__builtin_mul_overflow(t01, d2, &total) && total == out_numel &&
                  out_strides[rank - 1] == 1 && out_strides[0] == d1 * d2 && (rank == 2 || out_strides[1] == d2);
        int64_t lo = in_off, hi = in_off;
        ok = ok && rt_cpy_span(d0, in_strides[0], &lo, &hi) && rt_cpy_span(d2, in_strides[rank - 1], &lo, &hi) &&
             (rank == 2 || rt_cpy_span(d1, in_strides[1], &lo, &hi)) && lo >= 0 && hi < in->numel;
        int nt = ok ? rt_ewp_threads(st, total) : 1;
        if (nt > d0) nt = (int)d0;
        if (nt > 1) {
            int slot = rt_alloc_slot_ex(st, in->dtype, out_numel, false, out_h, errbuf, errsz);
            if (slot < 0) return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
            RtCpyJob j;
            memset(&j, 0, sizeof(j));
            j.a = (const uint8_t *)in->host_ptr; j.o = (uint8_t *)st->slots[slot].host_ptr; j.esz = esz;
            j.rows = d0; j.d1 = d1; j.cols = d2; j.off = in_off; j.s0 = in_strides[0];
            j.s1 = rank == 3 ? in_strides[1] : 0; j.s2 = in_strides[rank - 1];
            rt_pool_run(&st->pool, nt, rt_cpy_task, &j);
            return true;
        }
    }
    return (rt_op_copy_strided)(st, in, rank, in_off, shape, in_strides, out_numel, out_off, out_strides,
                                out_h, errcode, errbuf, errsz);
}
#define rt_op_copy_strided(...) rt_cs_copy_strided(__VA_ARGS__)


/* -------------------------------------------------------------------------
 * Idle-CPU pool pinning (CPU_POOL_PIN) for latency-bound inference sessions.
 *
 * Unpinned workers migrate between CPUs that other processes are also using, so a
 * bandwidth-bound decode GEMV or a barrier-synchronized prefill GEMM runs at the speed of
 * its slowest, most-shared worker. Pinning samples per-CPU idle time from /proc/stat over
 * ~100 ms, then pins the calling thread and each pool worker (tid 0..nt-1) to the nt most
 * idle CPUs of the process affinity mask, one CPU each (the OMP_PROC_BIND=spread analogue).
 * Results are unchanged: only placement moves. Linux-only; elsewhere it reports no pins.
 * ------------------------------------------------------------------------- */

#if defined(__linux__)
/* Reads cumulative idle + iowait ticks per CPU into idle[0..cap), returning false on failure. */
static bool rt_pin_read_idle(unsigned long long *idle, int cap) {
    FILE *f = fopen("/proc/stat", "r");
    if (!f) return false;
    char line[512];
    for (int i = 0; i < cap; ++i) idle[i] = 0;
    while (fgets(line, sizeof line, f)) {
        int cpu = -1;
        unsigned long long u, n, s, id, io;
        if (strncmp(line, "cpu", 3) != 0 || line[3] < '0' || line[3] > '9') continue;
        if (sscanf(line + 3, "%d %llu %llu %llu %llu %llu", &cpu, &u, &n, &s, &id, &io) == 6 && cpu >= 0 && cpu < cap)
            idle[cpu] = id + io;
    }
    fclose(f);
    return true;
}

typedef struct {
    const int *cpus;
    int ok[RT_POOL_MAX_THREADS];
} RtPinJob;

/* The process affinity before any pinning: once tid 0 is pinned its own mask shrinks to one CPU,
 * so a later CPU_POOL_PIN must choose from this snapshot instead. */
static cpu_set_t rt_pin_initial_mask;
static bool rt_pin_initial_ok;
static pthread_once_t rt_pin_mask_once = PTHREAD_ONCE_INIT;

static void rt_pin_snapshot_mask(void) {
    CPU_ZERO(&rt_pin_initial_mask);
    rt_pin_initial_ok = sched_getaffinity(0, sizeof(rt_pin_initial_mask), &rt_pin_initial_mask) == 0;
}

static void rt_pin_task(void *ctx, int tid, int nt) {
    RtPinJob *j = (RtPinJob *)ctx;
    (void)nt;
    cpu_set_t set;
    CPU_ZERO(&set);
    CPU_SET(j->cpus[tid], &set);
    j->ok[tid] = pthread_setaffinity_np(pthread_self(), sizeof(set), &set) == 0;
}
#endif

/* Pins the session pool to its most idle CPUs; writes the CPU of each tid (or -1) to out and returns
 * the worker count (0 when pinning is unavailable). */
static int rt_pool_pin_idle(RtState *st, int64_t *out, int cap) {
#if defined(__linux__)
    enum { RT_PIN_MAXCPU = 1024 };
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    if (nt > cap || nt > RT_POOL_MAX_THREADS) return 0;
    pthread_once(&rt_pin_mask_once, rt_pin_snapshot_mask);
    if (!rt_pin_initial_ok) return 0;
    cpu_set_t allowed = rt_pin_initial_mask;
    unsigned long long *a = (unsigned long long *)calloc(2 * RT_PIN_MAXCPU, sizeof(unsigned long long));
    int *order = (int *)calloc(RT_PIN_MAXCPU, sizeof(int));
    int cpus[RT_POOL_MAX_THREADS];
    int n = 0;
    if (a && order && rt_pin_read_idle(a, RT_PIN_MAXCPU)) {
        struct timespec ts = { 0, 100000000L };
        nanosleep(&ts, NULL);
        if (rt_pin_read_idle(a + RT_PIN_MAXCPU, RT_PIN_MAXCPU)) {
            for (int c = 0; c < RT_PIN_MAXCPU && c < CPU_SETSIZE; ++c)
                if (CPU_ISSET(c, &allowed)) order[n++] = c;
            /* Stable selection of the nt CPUs with the largest idle delta (ties keep CPU order). */
            for (int i = 0; i < nt && i < n; ++i) {
                int best = i;
                for (int k = i + 1; k < n; ++k) {
                    unsigned long long k1 = a[RT_PIN_MAXCPU + order[k]], k0 = a[order[k]];
                    unsigned long long b1 = a[RT_PIN_MAXCPU + order[best]], b0 = a[order[best]];
                    unsigned long long dk = k1 >= k0 ? k1 - k0 : 0, db = b1 >= b0 ? b1 - b0 : 0;
                    if (dk > db) best = k;
                }
                int tmp = order[i]; order[i] = order[best]; order[best] = tmp;
                cpus[i] = order[i];
            }
        }
    }
    free(a);
    free(order);
    if (n < nt) return 0;
    RtPinJob j;
    memset(&j, 0, sizeof(j));
    j.cpus = cpus;
    if (nt > 1) rt_pool_run(&st->pool, nt, rt_pin_task, &j);
    else rt_pin_task(&j, 0, 1);
    for (int i = 0; i < nt; ++i) out[i] = j.ok[i] ? cpus[i] : -1;
    return nt;
#else
    (void)st; (void)out; (void)cap;
    return 0;
#endif
}

#endif /* ALIEN_ML_RT_CPU_FUSED_OPS_H */
