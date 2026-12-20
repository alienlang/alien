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
#define RT_WPACK_Q8_VNNI_MIN_M 1
#define RT_WPACK_Q8_KC 2048

/* Bytes of a q8_vnni pack. */
static bool rt_wpack_q8_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t g = rt_wp_ceil(n, 16), t = 0;
    return n > 0 && k > 0 && !__builtin_mul_overflow(g * 16, rt_wp_ceil(k, 4), &t) &&
           !__builtin_mul_overflow(t, (int64_t)4, out);
}

/* Bytes of a q4_g32 pack (codes, group scales, and per-column max |scale|); K must be a multiple of 32. */
static bool rt_wpack_q4_bytes(int64_t n, int64_t k, int64_t *out) {
    int64_t g = rt_wp_ceil(n, 16), q = 0, s = 0, m = 0, qs = 0;
    if (n <= 0 || k <= 0 || (k % 32) != 0) return false;
    return !__builtin_mul_overflow(g * 16, k / 2, &q) && !__builtin_mul_overflow(g * 16, (k / 32) * 4, &s) &&
           !__builtin_mul_overflow(g * 16, (int64_t)4, &m) && !__builtin_add_overflow(q, s, &qs) &&
           !__builtin_add_overflow(qs, m, out);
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
        float *dm = (float *)(void *)(j->dst + (size_t)ng16 * (size_t)k8 * 64u) +
                    (size_t)ng16 * (size_t)ngrp * 16u + (size_t)cg * 16u;
        uint32_t smax_u[16] = { 0 };
        for (int64_t g = 0; g < ngrp; ++g)
            for (int64_t l = 0; l < 16; ++l) {
                int64_t col = cg * 16 + l;
                float sv = col < j->n ? j->sc[col * ngrp + g] : 0.0f;
                ds[g * 16 + l] = sv;
                uint32_t su;
                memcpy(&su, &sv, sizeof(su));
                su &= 0x7FFFFFFFu;
                if (su > smax_u[l]) smax_u[l] = su;
            }
        for (int64_t l = 0; l < 16; ++l) memcpy(dm + l, &smax_u[l], sizeof(float));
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
    int64_t bytes = 0;
    if (q4 ? rt_wpack_q4_bytes(n, k, &bytes) : rt_wpack_q8_bytes(n, k, &bytes))
        rt_wp_hugepage_hint(dst, (size_t)bytes);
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
    double *al1;      /* q4: per-row strict-upper L1 norm for exact Higham cancellation guard */
    int64_t *asum;
    uint8_t *azero;
    const uint8_t *wp;
    const float *sw;  /* q8: per-column scales */
    float *c;
    int64_t m, n, k, ka;
    int64_t chunk;    /* dynamic work-stealing unit count (> 0 enables atomic claiming) */
    _Atomic int64_t next;
    bool q4;
    bool bad;         /* set by any worker that meets a nonfinite activation */
} RtWpqGemm;

/* Quantizes rows [r0, r1) exactly like rt_op_qgemm's q8_vnni activation path; for q4, handles
 * DAZ/FTZ subnormals and strict-upper row L1 privately without modifying rt_quant_compute_scale_f32. */
static void rt_wpq_quant_rows(RtWpqGemm *g, int64_t r0, int64_t r1) {
    const __m512 vmin = _mm512_set1_ps(-127.0f), vmax = _mm512_set1_ps(127.0f);
    for (int64_t r = r0; r < r1; ++r) {
        const float *arow = g->a + r * g->k;
        int8_t *q = g->as8 + r * g->ka;
        float asc = 1.0f;
        bool all_zero = false;
        if (g->q4) {
            uint32_t amax_u = 0u;
            int64_t j = 0;
            const __m512i vabs = _mm512_set1_epi32(0x7FFFFFFF);
            __m512i vm0 = _mm512_setzero_si512(), vm1 = _mm512_setzero_si512();
            for (; j + 32 <= g->k; j += 32) {
                vm0 = _mm512_max_epu32(vm0, _mm512_and_si512(_mm512_loadu_si512((const void *)(arow + j)), vabs));
                vm1 = _mm512_max_epu32(vm1, _mm512_and_si512(_mm512_loadu_si512((const void *)(arow + j + 16)), vabs));
            }
            for (; j + 16 <= g->k; j += 16)
                vm0 = _mm512_max_epu32(vm0, _mm512_and_si512(_mm512_loadu_si512((const void *)(arow + j)), vabs));
            amax_u = _mm512_reduce_max_epu32(_mm512_max_epu32(vm0, vm1));
            for (; j < g->k; ++j) {
                uint32_t u = rt_f32_load_u32(arow + j) & 0x7FFFFFFFu;
                if (u > amax_u) amax_u = u;
            }
            if (__builtin_expect(amax_u >= 0x7F800000u, 0)) {
                __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED);
                all_zero = true;
                asc = 0.0f;
            } else if (amax_u == 0u) {
                all_zero = true;
                asc = 0.0f;
            } else if (__builtin_expect(amax_u < 0x2B000000u, 0)) {
                /* Any nonzero row with max |a| < 2^-41 (including all subnormals and FLT_MIN under FTZ)
                 * has amax/127 < 2^-48: force asc = FLT_MIN without dividing so asc never flushes to 0.0f
                 * under FTZ and packed q4 routes cleanly to the DAZ-immune Shewchuk fallback. */
                all_zero = false;
                asc = FLT_MIN;
            } else {
                float amax;
                memcpy(&amax, &amax_u, sizeof(amax));
                asc = amax / 127.0f;
                all_zero = false;
            }
        } else {
            if (!rt_quant_compute_scale_f32(arow, g->k, 127.0f, &asc, &all_zero)) {
                __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED);
                all_zero = true;
            }
        }
        g->azero[r] = all_zero ? 1 : 0;
        g->ascale[r] = all_zero ? 0.0f : asc;
        int64_t rsum = 0;
        if (all_zero || (g->q4 && !rt_wpq4_scale_f32_safe(asc))) {
            memset(q, 0, (size_t)g->ka);
            if (g->al1) g->al1[r] = 0.0;
        } else {
            const __m512 vasc = _mm512_set1_ps(asc);
            const __m512i vabs = _mm512_set1_epi32(0x7FFFFFFF);
            __m512d s0 = _mm512_setzero_pd(), s1 = _mm512_setzero_pd();
            double l1 = 0.0;
            int64_t j = 0;
            for (; j + 16 <= g->k; j += 16) {
                __m512 va = _mm512_loadu_ps(arow + j);
                __m512i qi = rt_quant_round16_avx512(va, vasc, vmin, vmax);
                rsum += (int64_t)_mm512_reduce_add_epi32(qi);
                _mm_storeu_si128((__m128i *)(void *)(q + j), _mm512_cvtsepi32_epi8(qi));
                if (g->al1) {
                    __m512 af = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(va), vabs));
                    s0 = _mm512_add_pd(s0, _mm512_cvtps_pd(_mm512_castps512_ps256(af)));
                    s1 = _mm512_add_pd(s1, _mm512_cvtps_pd(_mm512_extractf32x8_ps(af, 1)));
                }
            }
            if (g->al1) l1 = _mm512_reduce_add_pd(_mm512_add_pd(s0, s1));
            for (; j < g->k; ++j) {
                float x = arow[j];
                if (x == 0.0f) x = 0.0f;
                if (g->al1) l1 += fabs((double)x);
                int32_t v = rt_rne_i32(x / asc);
                if (v < -127) v = -127;
                if (v > 127) v = 127;
                q[j] = (int8_t)v;
                rsum += v;
            }
            for (; j < g->ka; ++j) q[j] = 0;
            if (g->al1) g->al1[r] = l1 * (1.0 + 1e-6);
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

/* Vectorized bit-exact IEEE-754 f64 epilogue for up to 16 columns of q8_vnni (k <= 65536).
 * Since |dot| <= 2.12e9, |128*asum| <= 1.07e9, and |dot - 128*asum| <= 1.07e9 < INT32_MAX,
 * hardware 32-bit subtraction gives the exact int64 difference before widening to f64. */
static inline void rt_wpq8_store_f32_16(float *dst, const float *sw, __m512i dot,
                                        __m512i vcorr, __m512d vas, double as, int64_t nc) {
    __m512i diff = _mm512_sub_epi32(dot, vcorr);
    if (__builtin_expect(nc >= 16, 1)) {
        __m512d p0 = _mm512_mul_pd(_mm512_cvtepi32_pd(_mm512_castsi512_si256(diff)), vas);
        __m512d p1 = _mm512_mul_pd(_mm512_cvtepi32_pd(_mm512_extracti64x4_epi64(diff, 1)), vas);
        __m512d s0 = _mm512_cvtps_pd(_mm256_loadu_ps(sw));
        __m512d s1 = _mm512_cvtps_pd(_mm256_loadu_ps(sw + 8));
        _mm256_storeu_ps(dst, _mm512_cvtpd_ps(_mm512_mul_pd(p0, s0)));
        _mm256_storeu_ps(dst + 8, _mm512_cvtpd_ps(_mm512_mul_pd(p1, s1)));
    } else {
        _Alignas(64) int32_t dtmp[16];
        _mm512_store_si512((void *)dtmp, diff);
        for (int64_t j = 0; j < nc; ++j)
            dst[j] = (float)((double)dtmp[j] * as * (double)sw[j]);
    }
}

/* Fused M == 1 packed q8_vnni microkernel: streams NV contiguous 16-column groups (4x K-unrolled,
 * bounded L1/L2 prefetching, zero XOR) and writes bit-exact f32 outputs directly without staging. */
#define RT_WPQ8_M1(NV)                                                                           \
    static void rt_wpq8_m1_##NV(const RtWpqGemm *g, int64_t cg, int64_t nc_last) {               \
        const int64_t kq = g->ka / 4;                                                            \
        const int64_t wstride = kq * 64;                                                         \
        const int8_t *a = g->as8;                                                                \
        const uint8_t *wp[NV];                                                                   \
        __m512i acc[NV];                                                                         \
        _Pragma("GCC unroll 4") for (int v = 0; v < NV; ++v) {                                   \
            wp[v] = g->wp + (size_t)(cg + v) * (size_t)wstride;                                  \
            acc[v] = _mm512_setzero_si512();                                                     \
        }                                                                                        \
        int64_t s = 0;                                                                           \
        for (; s + 4 <= kq; s += 4) {                                                            \
            if (s + 16 <= kq) {                                                                  \
                _Pragma("GCC unroll 4") for (int v = 0; v < NV; ++v) {                           \
                    const char *pf = (const char *)(wp[v] + (s + 12) * 64);                      \
                    _mm_prefetch(pf, _MM_HINT_T0);                                               \
                    _mm_prefetch(pf + 128, _MM_HINT_T0);                                         \
                }                                                                                \
            }                                                                                    \
            int32_t p0, p1, p2, p3;                                                              \
            memcpy(&p0, a + 4 * s, 4);                                                           \
            memcpy(&p1, a + 4 * s + 4, 4);                                                       \
            memcpy(&p2, a + 4 * s + 8, 4);                                                       \
            memcpy(&p3, a + 4 * s + 12, 4);                                                      \
            __m512i a0 = _mm512_set1_epi32(p0), a1 = _mm512_set1_epi32(p1);                      \
            __m512i a2 = _mm512_set1_epi32(p2), a3 = _mm512_set1_epi32(p3);                      \
            _Pragma("GCC unroll 4") for (int v = 0; v < NV; ++v) {                               \
                const uint8_t *wv = wp[v] + s * 64;                                              \
                acc[v] = _mm512_dpbusd_epi32(acc[v], _mm512_loadu_si512((const void *)(wv)), a0);       \
                acc[v] = _mm512_dpbusd_epi32(acc[v], _mm512_loadu_si512((const void *)(wv + 64)), a1);  \
                acc[v] = _mm512_dpbusd_epi32(acc[v], _mm512_loadu_si512((const void *)(wv + 128)), a2); \
                acc[v] = _mm512_dpbusd_epi32(acc[v], _mm512_loadu_si512((const void *)(wv + 192)), a3); \
            }                                                                                    \
        }                                                                                        \
        for (; s < kq; ++s) {                                                                    \
            int32_t pr;                                                                          \
            memcpy(&pr, a + 4 * s, 4);                                                           \
            __m512i av = _mm512_set1_epi32(pr);                                                  \
            _Pragma("GCC unroll 4") for (int v = 0; v < NV; ++v)                                 \
                acc[v] = _mm512_dpbusd_epi32(acc[v], _mm512_loadu_si512((const void *)(wp[v] + s * 64)), av); \
        }                                                                                        \
        const int32_t corr32 = (int32_t)(uint32_t)(128ULL * (uint64_t)g->asum[0]);               \
        const __m512i vcorr = _mm512_set1_epi32(corr32);                                         \
        const double as = (double)g->ascale[0];                                                  \
        const __m512d vas = _mm512_set1_pd(as);                                                  \
        _Pragma("GCC unroll 4") for (int v = 0; v < NV; ++v) {                                   \
            int64_t c0 = (cg + v) * 16;                                                          \
            int64_t nc = (v == NV - 1) ? nc_last : 16;                                           \
            rt_wpq8_store_f32_16(g->c + c0, g->sw + c0, acc[v], vcorr, vas, as, nc);             \
        }                                                                                        \
    }
RT_WPQ8_M1(1)
RT_WPQ8_M1(2)
RT_WPQ8_M1(3)
RT_WPQ8_M1(4)
#undef RT_WPQ8_M1

/* Converts the finished int32 dots of columns [c0, c0 + nc) to f32 in place (vectorized f64). */
static void rt_wpq8_epilogue(const RtWpqGemm *g, int64_t c0, int64_t nc) {
    for (int64_t r = 0; r < g->m; ++r) {
        float *crow = g->c + r * g->n + c0;
        if (g->azero[r]) {
            memset(crow, 0, (size_t)nc * sizeof(float));
            continue;
        }
        const int32_t *irow = (const int32_t *)(const void *)crow;
        const double as = (double)g->ascale[r];
        const __m512d vas = _mm512_set1_pd(as);
        const int32_t corr32 = (int32_t)(uint32_t)(128ULL * (uint64_t)g->asum[r]);
        const __m512i vcorr = _mm512_set1_epi32(corr32);
        int64_t j = 0;
        for (; j + 16 <= nc; j += 16) {
            __m512i dot = _mm512_loadu_si512((const void *)(irow + j));
            rt_wpq8_store_f32_16(crow + j, g->sw + c0 + j, dot, vcorr, vas, as, 16);
        }
        if (j < nc) {
            int64_t b128 = 128LL * g->asum[r];
            for (; j < nc; ++j) {
                int32_t dot;
                memcpy(&dot, irow + j, sizeof(dot));
                crow[j] = (float)((double)((int64_t)dot - b128) * as * (double)g->sw[c0 + j]);
            }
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

/* Runs M == 1 packed q8_vnni over column groups [g0, g1) using 64-column quads. */
static void rt_wpq8_m1_range(const RtWpqGemm *g, int64_t g0, int64_t g1) {
    if (g->azero[0]) {
        int64_t c0 = g0 * 16, c1 = g1 * 16;
        if (c1 > g->n) c1 = g->n;
        if (c0 < c1) memset(g->c + c0, 0, (size_t)(c1 - c0) * sizeof(float));
        return;
    }
    for (int64_t cg = g0; cg < g1; cg += 4) {
        int64_t nv = g1 - cg < 4 ? g1 - cg : 4;
        int64_t last_c0 = (cg + nv - 1) * 16;
        int64_t nc_last = g->n - last_c0 < 16 ? g->n - last_c0 : 16;
        if (nv == 4) rt_wpq8_m1_4(g, cg, nc_last);
        else if (nv == 3) rt_wpq8_m1_3(g, cg, nc_last);
        else if (nv == 2) rt_wpq8_m1_2(g, cg, nc_last);
        else rt_wpq8_m1_1(g, cg, nc_last);
    }
}

/* Runs M >= 2 packed q8_vnni over column groups [g0, g1) in 48-column panels. */
static void rt_wpq8_range(const RtWpqGemm *g, int64_t g0, int64_t g1, int64_t kcb,
                          bool direct, int32_t *tile) {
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
}

/* Worker entry for packed q8_vnni: atomic work-stealing for M <= 12, static contiguous ranges for M > 12. */
static void rt_wpq8_task(void *ctx, int tid, int nt) {
    RtWpqGemm *g = (RtWpqGemm *)ctx;
    int64_t ng16 = rt_wp_ceil(g->n, 16);
    if (g->m == 1) {
        if (g->chunk > 0) {
            for (;;) {
                int64_t g0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
                if (g0 >= ng16) return;
                int64_t g1 = ng16 - g0 < g->chunk ? ng16 : g0 + g->chunk;
                rt_wpq8_m1_range(g, g0, g1);
            }
        }
        rt_wpq8_m1_range(g, ng16 * tid / nt, ng16 * (tid + 1) / nt);
        return;
    }
    int64_t kcb = g->m <= 8 ? g->ka : RT_WPACK_Q8_KC;
    bool direct = (g->n % 16) == 0;
    int32_t *tile = NULL;
    if (!direct) {
        tile = (int32_t *)malloc((size_t)g->m * 48u * sizeof(int32_t));
        if (!tile) { __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED); return; }
    }
    if (g->chunk > 0) {
        for (;;) {
            int64_t g0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
            if (g0 >= ng16) break;
            int64_t g1 = ng16 - g0 < g->chunk ? ng16 : g0 + g->chunk;
            rt_wpq8_range(g, g0, g1, kcb, direct, tile);
        }
    } else {
        rt_wpq8_range(g, ng16 * tid / nt, ng16 * (tid + 1) / nt, kcb, direct, tile);
    }
    free(tile);
}

/* Lane mask of sc entries that are nonzero and outside [2^-48, 2^48] (pure AVX-512F integer/mask ops, zero FPE). */
static inline __mmask16 rt_wpq4_scale_vec_unsafe_mask(__m512 sc) {
    const __m512i u = _mm512_and_si512(_mm512_castps_si512(sc), _mm512_set1_epi32(0x7FFFFFFF));
    const __mmask16 nz = _mm512_test_epi32_mask(u, u);
    return _mm512_mask_cmpgt_epu32_mask(nz, _mm512_sub_epi32(u, _mm512_set1_epi32(0x27800000)),
                                        _mm512_set1_epi32(0x57800000 - 0x27800000));
}

/* Lane mask of non-finite (+-Inf or NaN) FP32 entries (pure AVX-512F integer/mask ops, zero FPE). */
static inline __mmask16 rt_wpq4_vec_nonfinite_mask(__m512 v) {
    const __m512i u = _mm512_and_si512(_mm512_castps_si512(v), _mm512_set1_epi32(0x7FFFFFFF));
    return _mm512_cmpge_epu32_mask(u, _mm512_set1_epi32(0x7F800000));
}

/* Cold cancellation-exact recompute for flagged lanes of one 16-column packed q4_g32 half.
 * Uses the original FP32 activation row (not quantized int8 as8) with pure-integer f32->f64 bit
 * decode (DAZ/FTZ immune), Shewchuk adaptive FP64 expansion, and Boldo-Melquiond single rounding,
 * matching unpacked rt_q4_dot_exact_f32 bit-for-bit across extreme scales, subnormals, 0*Inf/NaN,
 * and arbitrary multi-term cancellation while keeping every safe (row, lane) bit-independent. */
static __attribute__((noinline, cold)) void rt_wpq4_recompute_half_f64(
    const uint8_t *w, const float *s, const float *a_row,
    int64_t ngrp, __mmask16 mask, float *dst) {
    const bool a_fin = rt_f32_all_finite(a_row, ngrp * 32);
    uint32_t m = (uint32_t)mask;
    while (m) {
        int l = __builtin_ctz(m);
        m &= m - 1u;
        bool s_fin = true;
        for (int64_t gi = 0; gi < ngrp; ++gi) {
            uint32_t su;
            memcpy(&su, s + gi * 16 + l, sizeof(su));
            if (__builtin_expect((su & 0x7F800000u) == 0x7F800000u, 0)) {
                s_fin = false;
                break;
            }
        }
        if (__builtin_expect(!a_fin || !s_fin, 0)) {
            double acc = 0.0;
            for (int64_t gi = 0; gi < ngrp; ++gi) {
                double gdot = 0.0;
                for (int st = 0; st < 4; ++st) {
                    const int64_t step = gi * 4 + st;
                    const float *ar = a_row + 8 * step;
                    const uint8_t *wb = w + step * 64 + l * 4;
                    for (int b = 0; b < 4; ++b)
                        gdot += rt_f32_bits_to_f64_exact(rt_f32_load_u32(ar + b)) * (double)((int)(wb[b] & 0x0Fu) - 8);
                    for (int b = 0; b < 4; ++b)
                        gdot += rt_f32_bits_to_f64_exact(rt_f32_load_u32(ar + 4 + b)) * (double)((int)(wb[b] >> 4) - 8);
                }
                acc += rt_f64_mul_nc(gdot, rt_f32_bits_to_f64_exact(rt_f32_load_u32(s + gi * 16 + l)));
            }
            dst[l] = (float)acc;
            continue;
        }
        double exp[64];
        int elen = 0;
        for (int64_t gi = 0; gi < ngrp; ++gi) {
            uint32_t su = rt_f32_load_u32(s + gi * 16 + l);
            if ((su & 0x7FFFFFFFu) == 0u) continue;
            double sd = rt_f32_bits_to_f64_exact(su);
#if defined(__FMA__)
            {
                const float *ag = a_row + gi * 32;
                uint32_t min_e = 255u, max_e = 0u;
                bool has_sub = false;
                for (int64_t j = 0; j < 32; ++j) {
                    uint32_t au = rt_f32_load_u32(ag + j) & 0x7FFFFFFFu;
                    if (au == 0u) continue;
                    uint32_t ae = au >> 23;
                    if (__builtin_expect(ae == 0u, 0)) { has_sub = true; break; }
                    if (ae < min_e) min_e = ae;
                    if (ae > max_e) max_e = ae;
                }
                if (__builtin_expect(!has_sub && (max_e == 0u || max_e - min_e <= 18u), 1)) {
                    if (max_e == 0u) continue;
                    double gdot = 0.0;
                    for (int st = 0; st < 4; ++st) {
                        const int64_t step = gi * 4 + st;
                        const float *ar = a_row + 8 * step;
                        const uint8_t *wb = w + step * 64 + l * 4;
                        for (int b = 0; b < 4; ++b)
                            gdot += (double)ar[b] * (double)((int)(wb[b] & 0x0Fu) - 8);
                        for (int b = 0; b < 4; ++b)
                            gdot += (double)ar[4 + b] * (double)((int)(wb[b] >> 4) - 8);
                    }
                    if (gdot != 0.0) {
                        double p = rt_f64_mul_nc(gdot, sd);
                        double err = __builtin_fma(gdot, sd, -p);
                        elen = rt_f64_exp_grow(exp, elen, p);
                        if (err != 0.0) elen = rt_f64_exp_grow(exp, elen, err);
                        if (__builtin_expect(elen >= 12, 0)) elen = rt_f64_exp_compress(exp, elen);
                        if (__builtin_expect(elen >= 60, 0)) elen = rt_f64_exp_compress(exp, elen);
                    }
                    continue;
                }
            }
#endif
            for (int st = 0; st < 4; ++st) {
                const int64_t step = gi * 4 + st;
                const float *ar = a_row + 8 * step;
                const uint8_t *wb = w + step * 64 + l * 4;
                for (int b = 0; b < 4; ++b) {
                    int q0 = (int)(wb[b] & 0x0Fu) - 8;
                    if (q0 != 0) {
                        uint32_t au = rt_f32_load_u32(ar + b);
                        if ((au & 0x7FFFFFFFu) != 0u) {
                            double t0 = rt_f64_mul_nc(rt_f32_bits_to_f64_exact(au) * (double)q0, sd);
                            elen = rt_f64_exp_grow(exp, elen, t0);
                            if (__builtin_expect(elen >= 12, 0)) elen = rt_f64_exp_compress(exp, elen);
                            if (__builtin_expect(elen >= 60, 0)) elen = rt_f64_exp_compress(exp, elen);
                        }
                    }
                }
                for (int b = 0; b < 4; ++b) {
                    int q1 = (int)(wb[b] >> 4) - 8;
                    if (q1 != 0) {
                        uint32_t au = rt_f32_load_u32(ar + 4 + b);
                        if ((au & 0x7FFFFFFFu) != 0u) {
                            double t1 = rt_f64_mul_nc(rt_f32_bits_to_f64_exact(au) * (double)q1, sd);
                            elen = rt_f64_exp_grow(exp, elen, t1);
                            if (__builtin_expect(elen >= 12, 0)) elen = rt_f64_exp_compress(exp, elen);
                            if (__builtin_expect(elen >= 60, 0)) elen = rt_f64_exp_compress(exp, elen);
                        }
                    }
                }
            }
        }
        dst[l] = rt_f64_exp_to_f32(exp, elen);
    }
}

/* Explicit-register q4 MR x 32 microkernel core over all K/32 groups of one 32-column panel.
 * Uses scalar ZMM accumulators (zero indexed vector arrays, zero hot-loop spills), factors
 * per-row activation scale to the store epilogue for exact opposite-group cancellation, and
 * branchlessly zero-masks unsafe scales so hot loops never trap under FP exceptions. */
#define RT_WPQ4_FOR_1(OP) OP(0)
#define RT_WPQ4_FOR_2(OP) OP(0); OP(1)
#define RT_WPQ4_FOR_3(OP) OP(0); OP(1); OP(2)
#define RT_WPQ4_FOR_4(OP) OP(0); OP(1); OP(2); OP(3)

#define RT_WPQ4_DECL_ROW(R)                                                                      \
    const float asr_##R = azero[r0 + (R)] ? 0.0f : ascale[r0 + (R)];                             \
    const bool rbad_##R = !rt_wpq4_scale_f32_safe(asr_##R) || (ngrp > 65536);                    \
    __m512 f0_##R = _mm512_setzero_ps(), f1_##R = _mm512_setzero_ps()

#define RT_WPQ4_INIT_I(R)                                                                        \
    __m512i i0_##R = _mm512_set1_epi32(-gsum[(r0 + (R)) * ngrp + gi]);                           \
    __m512i i1_##R = i0_##R

#define RT_WPQ4_DP_ROW(R)                                                                        \
    do {                                                                                         \
        const int8_t *ar = as8 + (r0 + (R)) * ka + 8 * s;                                        \
        int32_t plo, phi;                                                                        \
        memcpy(&plo, ar, 4);                                                                     \
        memcpy(&phi, ar + 4, 4);                                                                 \
        __m512i alo = _mm512_set1_epi32(plo), ahi = _mm512_set1_epi32(phi);                      \
        i0_##R = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(i0_##R, l0, alo), h0, ahi);             \
        i1_##R = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(i1_##R, l1, alo), h1, ahi);             \
    } while (0)

#define RT_WPQ4_FMA_ROW(R)                                                                       \
    do {                                                                                         \
        f0_##R = _mm512_add_ps(f0_##R, rt_wpq4_mul_nc(_mm512_cvtepi32_ps(i0_##R), sc0));         \
        f1_##R = _mm512_add_ps(f1_##R, rt_wpq4_mul_nc(_mm512_cvtepi32_ps(i1_##R), sc1));         \
    } while (0)

/* Vectorized Stage-1 upward-rounded per-lane Higham cancellation check (runs after the K-loop
 * on valid finite lanes only: zero K-loop overhead, zero sibling coupling, zero FPE traps). */
static inline __mmask16 rt_wpq4_cancel_mask(__m512 vr, __m512 vsm, __mmask16 valid_m,
                                            double al1, double gamma) {
    if (!valid_m || al1 == 0.0) return 0;
    if (!isfinite(gamma)) return valid_m;
    double c = (8.0 * gamma) * al1;
    /* All valid lanes have |vsm| <= 2^48, so c < 2^78 guarantees cf * vsm < 2^126 (never overflows). */
    if (!isfinite(c) || c >= 0x1p78) return valid_m;
    float cf;
    if (c <= 0x1p-126) {
        cf = 0x1p-126f;
    } else {
        cf = (float)c;
        uint32_t cu;
        memcpy(&cu, &cf, sizeof(cu));
        if (cu < 0x7F7FFFFFu) { ++cu; memcpy(&cf, &cu, sizeof(cf)); }
    }
    const __m512i smu = _mm512_maskz_mov_epi32(
        valid_m, _mm512_and_si512(_mm512_castps_si512(vsm), _mm512_set1_epi32(0x7FFFFFFF)));
    const __mmask16 sm_nz = _mm512_test_epi32_mask(smu, smu);
    if (!sm_nz) return 0;
    const __m512 vt = _mm512_mul_ps(_mm512_set1_ps(cf), _mm512_castsi512_ps(smu));
    const __m512i tu = _mm512_castps_si512(vt);
    const __mmask16 ovf = _mm512_cmpge_epu32_mask(tu, _mm512_set1_epi32(0x7F7FFFFD));
    __m512i thu = _mm512_mask_blend_epi32(ovf, _mm512_add_epi32(tu, _mm512_set1_epi32(2)),
                                          _mm512_set1_epi32(0x7F7FFFFF));
    thu = _mm512_max_epu32(thu, _mm512_set1_epi32(0x00800000));
    const __m512i ab = _mm512_and_si512(_mm512_castps_si512(vr), _mm512_set1_epi32(0x7FFFFFFF));
    return _mm512_mask_cmple_epu32_mask(sm_nz, ab, thu);
}

/* Interval-certified FP64 dot for one packed q4_g32 lane: returns true iff [y_d-e, y_d+e] lies
 * strictly on one side of 0 in normal binary32 range and rounds to one single float bit pattern. */
static inline bool rt_wpq4_col_f64_certified(const uint8_t *w, const float *s, const float *a_row,
                                             int64_t ngrp, int lane, double S1, float *out_f32) {
    double y_d = 0.0;
    for (int64_t g = 0; g < ngrp; ++g) {
        uint32_t su = rt_f32_load_u32(s + g * 16 + lane);
        if ((su & 0x7FFFFFFFu) == 0u) continue;
        double gdot = 0.0;
        for (int st = 0; st < 4; ++st) {
            const uint8_t *wb = w + (g * 4 + st) * 64 + lane * 4;
            const float *ag = a_row + g * 32 + st * 8;
            for (int b = 0; b < 4; ++b) {
                uint8_t byte = wb[b];
                gdot += (double)ag[b] * (double)((int)(byte & 0x0Fu) - 8);
                gdot += (double)ag[b + 4] * (double)((int)(byte >> 4) - 8);
            }
        }
        y_d += gdot * rt_f32_bits_to_f64_exact(su);
    }
    double err_d = 1.05 * ((double)(ngrp + 40) * 0x1p-52) * (8.0 * S1);
    if (isfinite(y_d) && isfinite(err_d) && fabs(y_d) > 0x1p-120 && fabs(y_d) < 0x1p126 && err_d < 0x1p120) {
        double e2 = err_d + fabs(y_d) * 0x1p-50;
        double lo = y_d - e2, hi = y_d + e2;
        if ((lo > 0.0 && hi > 0.0) || (lo < 0.0 && hi < 0.0)) {
            float flo = (float)lo, fhi = (float)hi;
            uint32_t ulo, uhi;
            memcpy(&ulo, &flo, sizeof(ulo));
            memcpy(&uhi, &fhi, sizeof(uhi));
            if (ulo == uhi) {
                *out_f32 = flo;
                return true;
            }
        }
    }
    return false;
}

/* Cold Stage-2 exact per-lane Higham L1 verifier for packed q4_g32: filters false positives
 * via hoisted AVX-512 FP64 reduction, uses interval-certified FP64 on ordinary nonzero lanes,
 * and invokes Shewchuk exact expansion strictly on true cancellation or binary32 midpoints. */
static __attribute__((noinline, cold)) void rt_wpq4_check_cancel_half(
    const uint8_t *w, const float *s, const float *a_row,
    int64_t ngrp, __mmask16 cand_mask, double gamma, float *dst) {
    if (!isfinite(gamma)) {
        rt_wpq4_recompute_half_f64(w, s, a_row, ngrp, cand_mask, dst);
        return;
    }
    const __m512i amask = _mm512_set1_epi32(0x7FFFFFFF);
    double s1_lane[16] = { 0 };
    if (__builtin_popcount((unsigned)cand_mask) == 1) {
        int l = __builtin_ctz((unsigned)cand_mask);
        __m512d vtot = _mm512_setzero_pd();
        for (int64_t g = 0; g < ngrp; ++g) {
            uint32_t su = rt_f32_load_u32(s + g * 16 + l) & 0x7FFFFFFFu;
            if (su == 0u) continue;
            __m512d vs = _mm512_set1_pd(rt_f32_bits_to_f64_exact(su));
            const float *ag = a_row + g * 32;
            __m512 f0 = _mm512_castsi512_ps(_mm512_and_si512(_mm512_loadu_si512((const void *)ag), amask));
            __m512 f1 = _mm512_castsi512_ps(_mm512_and_si512(_mm512_loadu_si512((const void *)(ag + 16)), amask));
            __m512d gl = _mm512_add_pd(
                _mm512_add_pd(_mm512_cvtps_pd(_mm512_castps512_ps256(f0)), _mm512_cvtps_pd(_mm512_extractf32x8_ps(f0, 1))),
                _mm512_add_pd(_mm512_cvtps_pd(_mm512_castps512_ps256(f1)), _mm512_cvtps_pd(_mm512_extractf32x8_ps(f1, 1))));
            vtot = _mm512_fmadd_pd(gl, vs, vtot);
        }
        s1_lane[l] = _mm512_reduce_add_pd(vtot);
    } else {
        for (int64_t g = 0; g < ngrp; ++g) {
            const float *ag = a_row + g * 32;
            __m512 f0 = _mm512_castsi512_ps(_mm512_and_si512(_mm512_loadu_si512((const void *)ag), amask));
            __m512 f1 = _mm512_castsi512_ps(_mm512_and_si512(_mm512_loadu_si512((const void *)(ag + 16)), amask));
            __m512d s0 = _mm512_add_pd(_mm512_cvtps_pd(_mm512_castps512_ps256(f0)),
                                       _mm512_cvtps_pd(_mm512_extractf32x8_ps(f0, 1)));
            __m512d s1 = _mm512_add_pd(_mm512_cvtps_pd(_mm512_castps512_ps256(f1)),
                                       _mm512_cvtps_pd(_mm512_extractf32x8_ps(f1, 1)));
            double g_l1 = _mm512_reduce_add_pd(_mm512_add_pd(s0, s1));
            uint32_t m = (uint32_t)cand_mask;
            while (m) {
                int l = __builtin_ctz(m);
                m &= m - 1u;
                uint32_t su = rt_f32_load_u32(s + g * 16 + l) & 0x7FFFFFFFu;
                if (su != 0u) s1_lane[l] += g_l1 * rt_f32_bits_to_f64_exact(su);
            }
        }
    }
    __mmask16 recomp = 0;
    uint32_t m = (uint32_t)cand_mask;
    while (m) {
        int l = __builtin_ctz(m);
        m &= m - 1u;
        if (s1_lane[l] > 0.0 && fabs(rt_f32_to_f64_exact(dst[l])) <= (8.0 * gamma) * s1_lane[l]) {
            float cert = 0.0f;
            if (rt_wpq4_col_f64_certified(w, s, a_row, ngrp, l, s1_lane[l], &cert))
                dst[l] = cert;
            else
                recomp |= (__mmask16)(1u << (unsigned)l);
        }
    }
    if (recomp) rt_wpq4_recompute_half_f64(w, s, a_row, ngrp, recomp, dst);
}

#define RT_WPQ4_STORE_ROW(R)                                                                     \
    float *crow_##R = dst + (int64_t)(R) * dst_ld;                                               \
    const __m512 as_##R = rbad_##R ? _mm512_setzero_ps() : _mm512_set1_ps(asr_##R);              \
    const __m512 r0_##R = _mm512_mul_ps(f0_##R, as_##R);                                         \
    const __m512 r1_##R = _mm512_mul_ps(f1_##R, as_##R);                                         \
    _mm512_mask_storeu_ps(crow_##R, mk0, r0_##R);                                                \
    if (mk1) _mm512_mask_storeu_ps(crow_##R + 16, mk1, r1_##R);                                  \
    const __mmask16 fix0_##R = (__mmask16)(mk0 & ((rbad_##R ? (__mmask16)0xFFFFu : sc_bad0) |    \
                                                  rt_wpq4_vec_nonfinite_mask(r0_##R)));          \
    const __mmask16 fix1_##R = (__mmask16)(mk1 & ((rbad_##R ? (__mmask16)0xFFFFu : sc_bad1) |    \
                                                  rt_wpq4_vec_nonfinite_mask(r1_##R)));          \
    const double al1_##R = al1 ? al1[r0 + (R)] : 0.0;                                            \
    const __mmask16 canc0_##R = rt_wpq4_cancel_mask(r0_##R, vsm0, (__mmask16)(mk0 & ~fix0_##R),  \
                                                    al1_##R, wp_gamma);                          \
    const __mmask16 canc1_##R = mk1                                                              \
        ? rt_wpq4_cancel_mask(r1_##R, vsm1, (__mmask16)(mk1 & ~fix1_##R), al1_##R, wp_gamma) : 0;\
    any_fix |= (uint32_t)(fix0_##R | fix1_##R | canc0_##R | canc1_##R)

#define RT_WPQ4_FIX_ROW(R)                                                                       \
    do {                                                                                         \
        if ((uint32_t)(fix0_##R | fix1_##R | canc0_##R | canc1_##R) != 0u) {                     \
            const float *af = a_f32 + (r0 + (R)) * K;                                            \
            if (fix0_##R)                                                                        \
                rt_wpq4_recompute_half_f64(w0, s0, af, ngrp, fix0_##R, crow_##R);                \
            if (fix1_##R)                                                                        \
                rt_wpq4_recompute_half_f64(w1, s1, af, ngrp, fix1_##R, crow_##R + 16);           \
            if (canc0_##R)                                                                       \
                rt_wpq4_check_cancel_half(w0, s0, af, ngrp, canc0_##R, wp_gamma, crow_##R);      \
            if (canc1_##R)                                                                       \
                rt_wpq4_check_cancel_half(w1, s1, af, ngrp, canc1_##R, wp_gamma, crow_##R + 16); \
        }                                                                                        \
    } while (0)

#define RT_WPQ4_CORE(MR)                                                                         \
    static __attribute__((noinline)) void rt_wpq4_core_##MR(                                     \
        const uint8_t *wp, const int8_t *as8, const int32_t *gsum, const float *ascale,          \
        const uint8_t *azero, const double *al1, int64_t r0, int64_t cg, int nv, int64_t N,      \
        int64_t K, int64_t ka, float *dst, int64_t dst_ld, const float *a_f32) {                 \
        const int64_t k8 = K / 8, ngrp = K / 32;                                                 \
        const int64_t ng16 = rt_wp_ceil(N, 16);                                                  \
        const uint8_t *w0 = wp + (size_t)cg * (size_t)k8 * 64u;                                  \
        const uint8_t *w1 = nv > 1 ? w0 + (size_t)k8 * 64u : w0;                                 \
        const float *s0 = (const float *)(const void *)(wp + (size_t)ng16 * (size_t)k8 * 64u) +  \
                          (size_t)cg * (size_t)ngrp * 16u;                                       \
        const float *s1 = nv > 1 ? s0 + ngrp * 16 : s0;                                          \
        const float *sm0 = (const float *)(const void *)(wp + (size_t)ng16 * (size_t)k8 * 64u) + \
                           (size_t)ng16 * (size_t)ngrp * 16u + (size_t)cg * 16u;                 \
        const float *sm1 = nv > 1 ? sm0 + 16 : sm0;                                              \
        const __m512i m4 = _mm512_set1_epi8(0x0F);                                               \
        RT_WPQ4_FOR_##MR(RT_WPQ4_DECL_ROW);                                                      \
        __mmask16 sc_bad0 = 0, sc_bad1 = 0;                                                      \
        for (int64_t gi = 0; gi < ngrp; ++gi) {                                                  \
            if (gi + 2 < ngrp) {                                                                 \
                _mm_prefetch((const char *)(w0 + (gi + 2) * 256), _MM_HINT_T0);                  \
                _mm_prefetch((const char *)(w1 + (gi + 2) * 256), _MM_HINT_T0);                  \
            }                                                                                    \
            RT_WPQ4_FOR_##MR(RT_WPQ4_INIT_I);                                                    \
            _Pragma("GCC unroll 4") for (int st = 0; st < 4; ++st) {                             \
                int64_t s = gi * 4 + st;                                                         \
                __m512i v0 = _mm512_loadu_si512((const void *)(w0 + s * 64));                    \
                __m512i v1 = _mm512_loadu_si512((const void *)(w1 + s * 64));                    \
                __m512i l0 = _mm512_and_si512(v0, m4);                                           \
                __m512i h0 = _mm512_and_si512(_mm512_srli_epi16(v0, 4), m4);                     \
                __m512i l1 = _mm512_and_si512(v1, m4);                                           \
                __m512i h1 = _mm512_and_si512(_mm512_srli_epi16(v1, 4), m4);                     \
                RT_WPQ4_FOR_##MR(RT_WPQ4_DP_ROW);                                                \
            }                                                                                    \
            __m512 sc0 = _mm512_loadu_ps(s0 + gi * 16), sc1 = _mm512_loadu_ps(s1 + gi * 16);     \
            const __mmask16 bm0 = rt_wpq4_scale_vec_unsafe_mask(sc0);                            \
            const __mmask16 bm1 = rt_wpq4_scale_vec_unsafe_mask(sc1);                            \
            sc_bad0 |= bm0;                                                                      \
            sc_bad1 |= bm1;                                                                      \
            sc0 = _mm512_maskz_mov_ps((__mmask16)~bm0, sc0);                                     \
            sc1 = _mm512_maskz_mov_ps((__mmask16)~bm1, sc1);                                     \
            RT_WPQ4_FOR_##MR(RT_WPQ4_FMA_ROW);                                                   \
        }                                                                                        \
        int64_t c0 = cg * 16;                                                                    \
        int64_t nc = N - c0 < 16 * nv ? N - c0 : 16 * nv;                                        \
        __mmask16 mk0 = nc >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << nc) - 1u);             \
        __mmask16 mk1 = nc >= 32 ? (__mmask16)0xFFFF : nc <= 16 ? (__mmask16)0                   \
                                                     : (__mmask16)((1u << (nc - 16)) - 1u);      \
        const double wp_gamma = rt_q4_cancel_gamma(ngrp, 4);                                     \
        const __m512 vsm0 = _mm512_loadu_ps(sm0);                                                \
        const __m512 vsm1 = mk1 ? _mm512_loadu_ps(sm1) : _mm512_setzero_ps();                    \
        uint32_t any_fix = 0u;                                                                   \
        RT_WPQ4_FOR_##MR(RT_WPQ4_STORE_ROW);                                                     \
        if (__builtin_expect(any_fix != 0u, 0)) {                                                \
            RT_WPQ4_FOR_##MR(RT_WPQ4_FIX_ROW);                                                   \
        }                                                                                        \
    }

RT_WPQ4_CORE(1)
RT_WPQ4_CORE(2)
RT_WPQ4_CORE(3)
RT_WPQ4_CORE(4)

/* q4 MR x 32 block over all K/32 groups of one 32-column panel (two 16-column groups). */
#define RT_WPQ4_UKR(MR)                                                                          \
    static void rt_wpq4_ukr_##MR(const RtWpqGemm *g, int64_t r0, int64_t cg, int nv) {           \
        rt_wpq4_core_##MR(g->wp, g->as8, g->gsum, g->ascale, g->azero, g->al1, r0, cg, nv, g->n, \
                          g->k, g->ka, g->c + r0 * g->n + cg * 16, g->n, g->a);                  \
    }
RT_WPQ4_UKR(1)
RT_WPQ4_UKR(2)
RT_WPQ4_UKR(3)
RT_WPQ4_UKR(4)
#undef RT_WPQ4_UKR
#undef RT_WPQ4_CORE
#undef RT_WPQ4_FIX_ROW
#undef RT_WPQ4_STORE_ROW
#undef RT_WPQ4_FMA_ROW
#undef RT_WPQ4_DP_ROW
#undef RT_WPQ4_INIT_I
#undef RT_WPQ4_DECL_ROW
#undef RT_WPQ4_FOR_4
#undef RT_WPQ4_FOR_3
#undef RT_WPQ4_FOR_2
#undef RT_WPQ4_FOR_1

typedef void (*RtWpq4Ukr)(const RtWpqGemm *, int64_t, int64_t, int);
static const RtWpq4Ukr rt_wpq4_ukrs[5] = { NULL, rt_wpq4_ukr_1, rt_wpq4_ukr_2, rt_wpq4_ukr_3, rt_wpq4_ukr_4 };

/* One worker's 32-column q4 panels, every 4-row strip of A per panel (dynamic for M <= 12). */
static void rt_wpq4_task(void *ctx, int tid, int nt) {
    RtWpqGemm *g = (RtWpqGemm *)ctx;
    int64_t ng16 = rt_wp_ceil(g->n, 16);
    int64_t np = (ng16 + 1) / 2;
    int64_t strips = (g->m + 3) / 4;
    if (g->chunk > 0) {
        for (;;) {
            int64_t p0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
            if (p0 >= np) return;
            int64_t p1 = np - p0 < g->chunk ? np : p0 + g->chunk;
            for (int64_t p = p0; p < p1; ++p) {
                int64_t cg = 2 * p;
                int nv = cg + 1 < ng16 ? 2 : 1;
                for (int64_t s = 0; s < strips; ++s) {
                    int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
                    rt_wpq4_ukrs[r1 - r0](g, r0, cg, nv);
                }
            }
        }
    }
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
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
    size_t bytes = (size_t)m * (size_t)ka + (size_t)m * (size_t)ngrp * 4u + (size_t)m * 29u + 64u;
    uint8_t *buf = (uint8_t *)rt_wp_scratch(bytes);
    if (!buf) return false;
    RtWpqGemm g;
    memset(&g, 0, sizeof(g));
    g.ascale = (float *)(void *)buf;
    g.asum = (int64_t *)(void *)(buf + (size_t)m * 4u + ((8u - ((size_t)m * 4u) % 8u) % 8u));
    g.al1 = (double *)(void *)((uint8_t *)g.asum + (size_t)m * 8u);
    g.gsum = (int32_t *)(void *)((uint8_t *)g.al1 + (size_t)m * 8u);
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
        if (gt > 1 && m <= 12) {
            int64_t ch = units / ((int64_t)gt * 4);
            if (!q4 && m == 1) {
                ch = ((ch + 3) / 4) * 4;
                g.chunk = ch < 4 ? 4 : ch > 16 ? 16 : ch;
            } else if (!q4) {
                ch = ((ch + 2) / 3) * 3;
                g.chunk = ch < 3 ? 3 : ch > 12 ? 12 : ch;
            } else {
                g.chunk = ch < 2 ? 2 : ch > 8 ? 8 : ch;
            }
            atomic_store_explicit(&g.next, 0, memory_order_relaxed);
        }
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
    int64_t bytes = 0;
    if (rt_wpack_q80_bytes(n, k, &bytes)) rt_wp_hugepage_hint(dst, (size_t)bytes);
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
/* Software prefetch distance (bytes) along the packed weight stream: one 64-byte line covers two
 * k steps, so the 2x-unrolled loop issues one unconditional prefetch per 64-byte line. Double-buffered
 * 16-byte loads feed vpmovsxbd directly (avoiding 32-byte loads + cross-lane vextracti64x2) and hide
 * conversion latency across the 2x unrolled FMA body. MR <= 8 keeps all 8 row pointers and 16
 * accumulators in registers with zero GPR/ZMM spills. On full 32-column panels (nc == 32), the final
 * KC pass applies the per-column scale vector in AVX-512 directly into C, with a pure AVX-512F
 * finite-mask check falling back to rt_scale_q8_dot only on non-finite products. */
#define RT_WPQ0_PFD 1024u
#define RT_WPQ0_UKR(MR)                                                                          \
    static bool rt_wpq0_ukr_##MR(const float * __restrict__ a, int64_t lda,                      \
                                 const int8_t * __restrict__ w, const float * __restrict__ sw,   \
                                 float * __restrict__ c, int64_t ldc, int64_t kc,                \
                                 bool first, bool scale_out) {                                   \
        __m512 acc0[MR], acc1[MR];                                                               \
        const float *ap[MR];                                                                     \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            ap[r] = a + r * lda;                                                                 \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc);                \
            acc1[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 16);           \
        }                                                                                        \
        int64_t kk = 0;                                                                          \
        for (; kk + 2 <= kc; kk += 2) {                                                          \
            const int8_t *wu0 = w + kk * 32;                                                     \
            const int8_t *wu1 = wu0 + 32;                                                        \
            _mm_prefetch((const char *)(uintptr_t)((uintptr_t)wu0 + RT_WPQ0_PFD), _MM_HINT_T0);  \
            __m512 w0a = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu0))); \
            __m512 w1a = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu0 + 16)))); \
            __m512 w0b = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu1))); \
            __m512 w1b = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu1 + 16)))); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 av = _mm512_set1_ps(ap[r][kk]);                                           \
                acc0[r] = _mm512_fmadd_ps(av, w0a, acc0[r]);                                     \
                acc1[r] = _mm512_fmadd_ps(av, w1a, acc1[r]);                                     \
            }                                                                                    \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 av = _mm512_set1_ps(ap[r][kk + 1]);                                       \
                acc0[r] = _mm512_fmadd_ps(av, w0b, acc0[r]);                                     \
                acc1[r] = _mm512_fmadd_ps(av, w1b, acc1[r]);                                     \
            }                                                                                    \
        }                                                                                        \
        for (; kk < kc; ++kk) {                                                                  \
            const int8_t *wu = w + kk * 32;                                                      \
            __m512 w0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu))); \
            __m512 w1 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu + 16)))); \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 av = _mm512_set1_ps(ap[r][kk]);                                           \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                      \
                acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                      \
            }                                                                                    \
        }                                                                                        \
        if (scale_out) {                                                                         \
            __m512 s0 = _mm512_loadu_ps(sw), s1 = _mm512_loadu_ps(sw + 16);                      \
            const __m512i abs_mask = _mm512_set1_epi32(0x7FFFFFFF);                              \
            const __m512i inf_bits = _mm512_set1_epi32(0x7F800000);                              \
            __mmask16 bad_m = 0;                                                                 \
            _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                               \
                __m512 y0 = _mm512_mul_ps(acc0[r], s0);                                          \
                __m512 y1 = _mm512_mul_ps(acc1[r], s1);                                          \
                _mm512_storeu_ps(c + r * ldc, y0);                                               \
                _mm512_storeu_ps(c + r * ldc + 16, y1);                                          \
                bad_m |= _mm512_cmpge_epi32_mask(_mm512_and_si512(_mm512_castps_si512(y0), abs_mask), inf_bits); \
                bad_m |= _mm512_cmpge_epi32_mask(_mm512_and_si512(_mm512_castps_si512(y1), abs_mask), inf_bits); \
            }                                                                                    \
            return bad_m != 0;                                                                   \
        }                                                                                        \
        _Pragma("GCC unroll 8") for (int r = 0; r < MR; ++r) {                                   \
            _mm512_storeu_ps(c + r * ldc, acc0[r]);                                              \
            _mm512_storeu_ps(c + r * ldc + 16, acc1[r]);                                         \
        }                                                                                        \
        return false;                                                                            \
    }
RT_WPQ0_UKR(1)
RT_WPQ0_UKR(2)
RT_WPQ0_UKR(3)
RT_WPQ0_UKR(4)
RT_WPQ0_UKR(5)
RT_WPQ0_UKR(6)
RT_WPQ0_UKR(7)
RT_WPQ0_UKR(8)
#undef RT_WPQ0_UKR

/* MR = 9..12 microkernels: 24 ZMM accumulators + 2 single-buffered weight regs + 1 av = 27 ZMMs
 * (zero spills), reducing weight widening passes on M=32 prefill from 4 strips to 3 strips. */
#define RT_WPQ0_UKR_HI(MR)                                                                       \
    static bool rt_wpq0_ukr_##MR(const float * __restrict__ a, int64_t lda,                      \
                                 const int8_t * __restrict__ w, const float * __restrict__ sw,   \
                                 float * __restrict__ c, int64_t ldc, int64_t kc,                \
                                 bool first, bool scale_out) {                                   \
        __m512 acc0[MR], acc1[MR];                                                               \
        _Pragma("GCC unroll 12") for (int r = 0; r < MR; ++r) {                                  \
            acc0[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc);                \
            acc1[r] = first ? _mm512_setzero_ps() : _mm512_loadu_ps(c + r * ldc + 16);           \
        }                                                                                        \
        for (int64_t kk = 0; kk < kc; ++kk) {                                                    \
            const int8_t *wu = w + kk * 32;                                                      \
            if ((kk & 1) == 0 && kk + 32 < kc)                                                   \
                _mm_prefetch((const char *)(uintptr_t)((uintptr_t)wu + RT_WPQ0_PFD), _MM_HINT_T0); \
            __m512 w0 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)wu))); \
            __m512 w1 = _mm512_cvtepi32_ps(_mm512_cvtepi8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(wu + 16)))); \
            _Pragma("GCC unroll 12") for (int r = 0; r < MR; ++r) {                              \
                __m512 av = _mm512_set1_ps(a[r * lda + kk]);                                     \
                acc0[r] = _mm512_fmadd_ps(av, w0, acc0[r]);                                      \
                acc1[r] = _mm512_fmadd_ps(av, w1, acc1[r]);                                      \
            }                                                                                    \
        }                                                                                        \
        if (scale_out) {                                                                         \
            __m512 s0 = _mm512_loadu_ps(sw), s1 = _mm512_loadu_ps(sw + 16);                      \
            const __m512i abs_mask = _mm512_set1_epi32(0x7FFFFFFF);                              \
            const __m512i inf_bits = _mm512_set1_epi32(0x7F800000);                              \
            __mmask16 bad_m = 0;                                                                 \
            _Pragma("GCC unroll 12") for (int r = 0; r < MR; ++r) {                              \
                __m512 y0 = _mm512_mul_ps(acc0[r], s0);                                          \
                __m512 y1 = _mm512_mul_ps(acc1[r], s1);                                          \
                _mm512_storeu_ps(c + r * ldc, y0);                                               \
                _mm512_storeu_ps(c + r * ldc + 16, y1);                                          \
                bad_m |= _mm512_cmpge_epi32_mask(_mm512_and_si512(_mm512_castps_si512(y0), abs_mask), inf_bits); \
                bad_m |= _mm512_cmpge_epi32_mask(_mm512_and_si512(_mm512_castps_si512(y1), abs_mask), inf_bits); \
            }                                                                                    \
            return bad_m != 0;                                                                   \
        }                                                                                        \
        _Pragma("GCC unroll 12") for (int r = 0; r < MR; ++r) {                                  \
            _mm512_storeu_ps(c + r * ldc, acc0[r]);                                              \
            _mm512_storeu_ps(c + r * ldc + 16, acc1[r]);                                         \
        }                                                                                        \
        return false;                                                                            \
    }
RT_WPQ0_UKR_HI(9)
RT_WPQ0_UKR_HI(10)
RT_WPQ0_UKR_HI(11)
RT_WPQ0_UKR_HI(12)
#undef RT_WPQ0_UKR_HI

typedef bool (*RtWpq0Ukr)(const float *, int64_t, const int8_t *, const float *, float *, int64_t, int64_t, bool, bool);
static const RtWpq0Ukr rt_wpq0_ukrs[13] = {
    NULL, rt_wpq0_ukr_1, rt_wpq0_ukr_2, rt_wpq0_ukr_3, rt_wpq0_ukr_4, rt_wpq0_ukr_5, rt_wpq0_ukr_6,
    rt_wpq0_ukr_7, rt_wpq0_ukr_8, rt_wpq0_ukr_9, rt_wpq0_ukr_10, rt_wpq0_ukr_11, rt_wpq0_ukr_12
};

typedef struct {
    const float *a;
    const int8_t *wp, *qw;
    const float *sw;
    float *c;
    int64_t m, n, k, chunk;
    _Atomic int64_t next;
    bool bad;
} RtWpq0Gemm;

static void rt_wpq0_range(RtWpq0Gemm *g, int64_t p0, int64_t p1, int64_t strips, float **tile_p) {
    enum { KC = 1024 };
    for (int64_t p = p0; p < p1; ++p) {
        int64_t c0 = p * 32, nc = g->n - c0 < 32 ? g->n - c0 : 32;
        if (nc == 32) {
            for (int64_t k0 = 0; k0 < g->k; k0 += KC) {
                int64_t kc = g->k - k0 < KC ? g->k - k0 : KC;
                bool last = (k0 + kc >= g->k);
                const int8_t *wp = g->wp + ((size_t)p * (size_t)g->k + (size_t)k0) * 32u;
                for (int64_t s = 0; s < strips; ++s) {
                    int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
                    bool nf = rt_wpq0_ukrs[r1 - r0](g->a + r0 * g->k + k0, g->k, wp, g->sw + c0,
                                                    g->c + r0 * g->n + c0, g->n, kc, k0 == 0, last);
                    if (__builtin_expect(nf, 0)) {
                        for (int64_t r = r0; r < r1; ++r) {
                            float *cr = g->c + r * g->n + c0;
                            for (int64_t j = 0; j < 32; ++j)
                                if (!isfinite(cr[j]))
                                    cr[j] = rt_scale_q8_dot((float)NAN, g->sw[c0 + j], g->a + r * g->k,
                                                            g->qw + (c0 + j) * g->k, g->k);
                        }
                    }
                }
            }
            continue;
        }
        if (!*tile_p) {
            *tile_p = (float *)rt_wp_scratch((size_t)g->m * 32u * sizeof(float));
            if (!*tile_p) {
                __atomic_store_n(&g->bad, true, __ATOMIC_RELAXED);
                return;
            }
        }
        float *tile = *tile_p;
        for (int64_t k0 = 0; k0 < g->k; k0 += KC) {
            int64_t kc = g->k - k0 < KC ? g->k - k0 : KC;
            const int8_t *wp = g->wp + ((size_t)p * (size_t)g->k + (size_t)k0) * 32u;
            for (int64_t s = 0; s < strips; ++s) {
                int64_t r0 = g->m * s / strips, r1 = g->m * (s + 1) / strips;
                rt_wpq0_ukrs[r1 - r0](g->a + r0 * g->k + k0, g->k, wp, NULL,
                                      tile + r0 * 32, 32, kc, k0 == 0, false);
            }
        }
        for (int64_t r = 0; r < g->m; ++r)
            for (int64_t j = 0; j < nc; ++j)
                g->c[r * g->n + c0 + j] = rt_scale_q8_dot(tile[r * 32 + j], g->sw[c0 + j], g->a + r * g->k,
                                                          g->qw + (c0 + j) * g->k, g->k);
    }
}

/* One worker's panels: full 32-column panels accumulate directly in C with KC=1024 (32 KiB L1d fit)
 * and apply the vectorized AVX-512 scale epilogue on the final K chunk; ragged tail panels (< 32
 * cols) stage through per-thread scratch and run the exact scalar epilogue. */
static void rt_wpq0_task(void *ctx, int tid, int nt) {
    RtWpq0Gemm *g = (RtWpq0Gemm *)ctx;
    int64_t np = rt_wp_ceil(g->n, 32);
    int64_t strips = (g->m + 11) / 12;
    float *tile = NULL;
    if (g->chunk > 0) {
        for (;;) {
            int64_t p0 = atomic_fetch_add_explicit(&g->next, g->chunk, memory_order_relaxed);
            if (p0 >= np) return;
            int64_t p1 = np - p0 < g->chunk ? np : p0 + g->chunk;
            rt_wpq0_range(g, p0, p1, strips, &tile);
            if (__atomic_load_n(&g->bad, __ATOMIC_RELAXED)) return;
        }
    }
    int64_t p0 = np * tid / nt, p1 = np * (tid + 1) / nt;
    if (p0 < p1) rt_wpq0_range(g, p0, p1, strips, &tile);
}
#endif

/* Runs a packed q8_0 product into c; false when unavailable (the caller frees c's slot). */
static bool rt_wpq0_gemm(RtState *st, const float *a, const uint8_t *wp, const uint8_t *qw, const float *sw,
                         float *c, int64_t m, int64_t n, int64_t k) {
#if defined(__AVX512F__)
    RtWpq0Gemm g;
    memset(&g, 0, sizeof(g));
    g.a = a; g.wp = (const int8_t *)wp; g.qw = (const int8_t *)qw; g.sw = sw; g.c = c;
    g.m = m; g.n = n; g.k = k; g.bad = false;
    rt_pool_init(&st->pool);
    int nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    int64_t np = rt_wp_ceil(n, 32);
    int gt = (double)m * (double)n * (double)k < 524288.0 ? 1 : rt_wp_decode_cap(np < nt ? (int)np : nt, m, (double)n * (double)k);
    if (gt > 1) {
        int64_t ch = np / ((int64_t)gt * 4);
        g.chunk = ch < 2 ? 2 : ch > 8 ? 8 : ch;
        atomic_store_explicit(&g.next, 0, memory_order_relaxed);
    }
    if (gt > 1) rt_pool_run(&st->pool, gt, rt_wpq0_task, &g);
    else rt_wpq0_task(&g, 0, 1);
    return !g.bad;
#else
    (void)st; (void)a; (void)wp; (void)qw; (void)sw; (void)c; (void)m; (void)n; (void)k;
    return false;
#endif
}

/* QGEMM interposer: q8_vnni (M >= 1), q8_0 (M >= RT_WPACK_Q8_MIN_M), and q4_g32 (M >= RT_WPACK_Q4_MIN_M)
 * on a weight with a live CPU_WPACK pack run the packed kernels; everything else, and every validation
 * failure, runs rt_op_qgemm unchanged (the parenthesized name bypasses the macro below). */
static bool rt_wpack_qgemm(RtState *st, const char *mode_str, const RtSlot *a, const RtSlot *qw,
                           const RtSlot *sc, int64_t m, int64_t n, int64_t k,
                           uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    bool q8 = mode_str && strcmp(mode_str, "q8_vnni") == 0 && m >= RT_WPACK_Q8_VNNI_MIN_M;
    bool q4 = mode_str && strcmp(mode_str, "q4_g32") == 0 && m >= RT_WPACK_Q4_MIN_M;
    bool q0 = mode_str && strcmp(mode_str, "q8_0") == 0 && m >= RT_WPACK_Q8_MIN_M;
    int64_t mk = 0, nk = 0, mn = 0;
    if ((q8 || q4 || q0) && !st->is_cuda && a && qw && sc && !a->is_cuda && !qw->is_cuda && !sc->is_cuda &&
        a->dtype == DT_F32 && qw->dtype == DT_U8 && sc->dtype == DT_F32 && m >= 1 && n >= 1 && k >= 1 &&
        k <= 65536 && !__builtin_mul_overflow(m, k, &mk) && !__builtin_mul_overflow(n, k, &nk) &&
        !__builtin_mul_overflow(m, n, &mn) && a->numel == mk &&
        (!q4 ? (qw->numel == nk && sc->numel == n) : ((k % 32) == 0 && qw->numel == nk / 2 && sc->numel == nk / 32))) {
        const uint8_t *wp = rt_wpack_lookup(st, qw, q8 ? RT_WPACK_Q8 : q4 ? RT_WPACK_Q4 : RT_WPACK_Q80, n, k,
                                            sc, NULL);
        bool scales_ok = wp != NULL;
        if (scales_ok && q8) {
            const float *swp = (const float *)sc->host_ptr;
            int64_t i = 0;
#if defined(__AVX512F__)
            const __m512i abs_mask = _mm512_set1_epi32(0x7FFFFFFF);
            const __m512i inf_bits = _mm512_set1_epi32(0x7F800000);
            for (; i + 16 <= n; i += 16) {
                __m512i b = _mm512_and_si512(_mm512_loadu_si512((const void *)(swp + i)), abs_mask);
                if (_mm512_cmplt_epi32_mask(b, inf_bits) != (__mmask16)0xFFFFu) {
                    scales_ok = false;
                    break;
                }
            }
#endif
            for (; scales_ok && i < n; ++i) scales_ok = isfinite(swp[i]);
        }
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

/* ---- Fused persistent-pool multi-token FP32 Llama speculative verification -------------------- */

#define RT_LV_MAX_LAYERS 512
#define RT_LV_MAX_M 16

#if defined(__clang__)
#pragma float_control(push)
#pragma clang fp contract(off)
#pragma clang fp exceptions(strict)
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif

typedef struct {
    _Alignas(64) _Atomic int arrived;
    _Alignas(64) _Atomic uint32_t gen;
    _Alignas(64) _Atomic uint32_t waiters;
} RtLvBar;

static inline void rt_lv_bar_wait(RtLvBar *b, int nt, uint32_t *local_gen) {
    if (nt <= 1) return;
    uint32_t next = *local_gen + 1u;
    *local_gen = next;
    if (atomic_fetch_add_explicit(&b->arrived, 1, memory_order_acq_rel) == nt - 1) {
        atomic_store_explicit(&b->arrived, 0, memory_order_relaxed);
        atomic_store_explicit(&b->gen, next, memory_order_seq_cst);
        if (__builtin_expect(atomic_load_explicit(&b->waiters, memory_order_seq_cst) != 0u, 0))
            rt_pool_futex_wake(&b->gen, INT_MAX);
    } else {
        for (int spin = 0; spin < 8192; ++spin) {
            if (atomic_load_explicit(&b->gen, memory_order_acquire) == next) return;
            rt_cpu_relax();
        }
        atomic_fetch_add_explicit(&b->waiters, 1u, memory_order_seq_cst);
        uint32_t cur;
        while ((cur = atomic_load_explicit(&b->gen, memory_order_seq_cst)) != next)
            rt_pool_futex_wait(&b->gen, cur);
        atomic_fetch_sub_explicit(&b->waiters, 1u, memory_order_relaxed);
    }
}

typedef struct {
    const float *norm1_w, *norm2_w;
    const float *wq, *wk, *wv, *wo, *wg, *wu, *wd;
    float *k_pool, *v_pool;
    int64_t num_blocks;
} RtLvLayer;

typedef struct {
    int n_layers;
    int64_t M, d, ff, nh, nk, hd, kw, v, n_pos, width, bs;
    float invd, eps, attn_scale;
    const float *emb, *final_norm_w, *lm_w;
    const double *cos_tab, *sin_tab;
    const int32_t *toks, *poss, *slots, *bt;
    RtLvLayer layers[RT_LV_MAX_LAYERS];
} RtLvSpec;

/* Deterministic FP32 logit-row probe reduction bit-identical to rt_op_reduce_axis (sum + max + lowest-index tie). */
static inline void rt_qd_exact_f32_probe(const float *logits, int64_t v,
                                         float *out_best_val, int64_t *out_best_idx,
                                         float *out_sum, bool *out_nonfinite) {
    float bv = -FLT_MAX;
    int64_t bi = -1;
    bool bad = false;
    for (int64_t i = 0; i < v; ++i) {
        float val = logits[i];
        if (rt_qd_nonfinite(val)) {
            bad = true;
        } else if (bi < 0 || val > bv || (val == bv && i < bi)) {
            bv = val;
            bi = i;
        }
    }
    int64_t a = 0;
    float acc = 0.0f;
#if defined(__AVX512F__)
    if (v >= 16) {
        __m512 vacc = _mm512_setzero_ps();
        for (; a + 16 <= v; a += 16) vacc = _mm512_add_ps(vacc, _mm512_loadu_ps(logits + a));
        acc = _mm512_reduce_add_ps(vacc);
    }
#endif
    for (; a < v; ++a) acc += logits[a];
    *out_best_val = bv;
    *out_best_idx = bi;
    *out_sum = acc;
    *out_nonfinite = bad;
}

typedef struct {
    const RtLvSpec *sp;
    float *x, *h, *r, *q, *k, *v, *att, *mlp, *logits;
    float *attn_scratch;
    double *attn_scratch_f64;
    RtLvBar bar;
    _Alignas(64) _Atomic int64_t dyn_qkv;
    _Alignas(64) _Atomic int64_t dyn_o;
    _Alignas(64) _Atomic int64_t dyn_mlp;
    _Alignas(64) _Atomic int64_t dyn_down;
    _Alignas(64) _Atomic int64_t dyn_lm;
} RtLvCtx;

/* Overflow-checked arithmetic helpers for CPU_LLAMA_VERIFY_F32 and CPU_LLAMA_SPEC_RUN. */
static inline bool rt_lv_mul_i64(int64_t a, int64_t b, int64_t *out) {
    return a >= 0 && b >= 0 && !__builtin_mul_overflow(a, b, out);
}
static inline bool rt_lv_mul_sz(size_t a, size_t b, size_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}
static inline bool rt_lv_add_sz(size_t a, size_t b, size_t *out) {
    return !__builtin_add_overflow(a, b, out);
}
static inline bool rt_lv_align64_sz(size_t n, size_t *out) {
    size_t t = 0;
    if (__builtin_add_overflow(n, (size_t)63u, &t)) return false;
    *out = t & ~(size_t)63u;
    return true;
}

/* Validates every reachable page in bt[0..max_bi] is in [0, num_blocks) and rejects any writable
 * physical page [w0..max_bi] that aliases another writable page or an earlier prefix page [0..w0-1].
 * Runs in strictly O(B) time and O(W) space (zero dependence on total pool capacity P). */
static bool rt_lv_check_writable_bt(const int32_t *bt, int64_t bs, int64_t start_pos,
                                    int64_t end_pos_excl, int64_t num_blocks) {
    if (bs < 1 || num_blocks < 1 || start_pos < 0 || end_pos_excl < start_pos) return false;
    if (end_pos_excl == 0) return true;
    int64_t max_bi = (end_pos_excl - 1) / bs;
    for (int64_t bi = 0; bi <= max_bi; ++bi)
        if (bt[bi] < 0 || bt[bi] >= num_blocks) return false;
    if (end_pos_excl == start_pos) return true;
    int64_t w0 = start_pos / bs;
    int64_t nw = max_bi - w0 + 1;
    size_t cap = 16u;
    while (cap < (size_t)nw * 2u) {
        if (cap > (SIZE_MAX >> 1)) return false;
        cap <<= 1;
    }
    uint64_t stack_ht[256];
    uint64_t *ht = cap <= 256u ? stack_ht : (uint64_t *)calloc(cap, sizeof(uint64_t));
    if (!ht) return false;
    if (ht == stack_ht) memset(ht, 0, cap * sizeof(uint64_t));
    size_t mask = cap - 1u;
    bool ok = true;
    for (int64_t bi = w0; bi <= max_bi; ++bi) {
        uint64_t key = (uint64_t)(uint32_t)bt[bi] + 1u;
        size_t idx = (size_t)(((key ^ (key >> 16)) * 0x45d9f3bu) & mask);
        for (size_t step = 0; step < cap; ++step) {
            size_t pos = (idx + step) & mask;
            uint64_t cur = ht[pos];
            if (cur == 0u) { ht[pos] = key; break; }
            if (cur == key) { ok = false; break; }
        }
        if (!ok) break;
    }
    for (int64_t bi = 0; ok && bi < w0; ++bi) {
        uint64_t key = (uint64_t)(uint32_t)bt[bi] + 1u;
        size_t idx = (size_t)(((key ^ (key >> 16)) * 0x45d9f3bu) & mask);
        for (size_t step = 0; step < cap; ++step) {
            uint64_t cur = ht[(idx + step) & mask];
            if (cur == 0u) break;
            if (cur == key) { ok = false; break; }
        }
    }
    if (ht != stack_ht) free(ht);
    return ok;
}

/* Bit-exact single-row f32 RMSNorm matching static_plan.aln norm-op + rt_op_reduce_axis. */
static inline void rt_lv_rmsnorm_row(const float *x, const float *w, float *out,
                                     int64_t d, float invd, float eps) {
    int64_t i = 0;
    float sum = 0.0f;
#if defined(__AVX512F__)
    if (d >= 16) {
        __m512 vacc = _mm512_setzero_ps();
        for (; i + 16 <= d; i += 16) {
            __m512 vx = _mm512_loadu_ps(x + i);
            vacc = _mm512_add_ps(vacc, _mm512_mul_ps(vx, vx));
        }
        sum = _mm512_reduce_add_ps(vacc);
    }
#endif
    for (; i < d; ++i) sum = sum + x[i] * x[i];
    float sc = 1.0f / sqrtf(sum * invd + eps);
    int64_t j = 0;
#if defined(__AVX512F__)
    __m512 vsc = _mm512_set1_ps(sc);
    for (; j + 16 <= d; j += 16) {
        __m512 vx = _mm512_loadu_ps(x + j);
        _mm512_storeu_ps(out + j, _mm512_mul_ps(_mm512_mul_ps(vx, vsc), _mm512_loadu_ps(w + j)));
    }
#endif
    for (; j < d; ++j) out[j] = (x[j] * sc) * w[j];
}

/* Exact f64 RoPE rotation for one head [hd] in place (bit-identical to rope-op). */
static inline void rt_lv_rope_head(float *h, const double *cos_row, const double *sin_row, int64_t hd) {
    int64_t half = hd / 2;
    for (int64_t i = 0; i < half; ++i) {
        double x0 = (double)h[i], x1 = (double)h[half + i];
        double y0 = x0 * cos_row[i] + x1 * sin_row[i];
        double y1 = x1 * cos_row[half + i] + x0 * sin_row[half + i];
        h[i] = (float)y0;
        h[half + i] = (float)y1;
    }
}

/* Bit-exact multi-row FP32 A[M,K] @ B[N,K]^T over [n0, n1) for CPU_LLAMA_VERIFY_F32 & SPEC_RUN.
 * Preserves the exact 32-wide non-FMA (vmulps + vaddps) and _mm512_reduce_add_ps reduction tree of
 * rt_gemv_f32_nrange (including the n4 = n0 + ((n1 - n0) & ~3) tail split) while adding software
 * prefetching on B (large K >= 512) and 4-column unrolling for M = 2..3. */
#if defined(__clang__)
#pragma STDC FP_CONTRACT OFF
#elif defined(__GNUC__)
#pragma GCC push_options
#pragma GCC optimize("fp-contract=off")
#endif
#if defined(__AVX512F__)
/* Dedicated noinline M=2..5 bit-exact FP32 verify kernels: splitting by M eliminates GCC's
 * cross-case ZMM/GPR spilling, inner-K prefetch hides DRAM latency across 4 KiB page boundaries,
 * M=2..3 unroll j by 4 while M=4..5 unroll j by 2 with register-pinned activation loads
 * (empty asm "+v" barriers preventing redundant memory-folded vmulps reloads), preserving the
 * exact ascending-K non-FMA (vmulps + vaddps) reduction order. */
#if defined(__GNUC__) || defined(__clang__)
#define RT_LV_NOINLINE __attribute__((noinline))
#else
#define RT_LV_NOINLINE
#endif

static RT_LV_NOINLINE void rt_lv_gemv_m2(const float * __restrict__ A, const float * __restrict__ B,
                                         float * __restrict__ C, int64_t N, int64_t K,
                                         int64_t n0, int64_t n1) {
    const float *a0 = A, *a1 = A + K;
    float *c0 = C, *c1 = C + N;
    int64_t j = n0;
    for (; j + 4 <= n1; j += 4) {
        const float *b0 = B + j * K, *b1 = b0 + K, *b2 = b1 + K, *b3 = b2 + K;
        if (K >= 512 && j + 8 <= n1) {
            _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 4u), _MM_HINT_T1);
            _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 8u), _MM_HINT_T1);
        }
        __m512 p0a = _mm512_setzero_ps(), p0b = p0a, p1a = p0a, p1b = p0a;
        __m512 p2a = p0a, p2b = p0a, p3a = p0a, p3b = p0a;
        __m512 q0a = p0a, q0b = p0a, q1a = p0a, q1b = p0a;
        __m512 q2a = p0a, q2b = p0a, q3a = p0a, q3b = p0a;
        int64_t k = 0;
        for (; k + 32 <= K; k += 32) {
            if ((k & 63) == 0 && k + 192 <= K) {
                _mm_prefetch((const char *)(b0 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b1 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b2 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b3 + k + 128), _MM_HINT_T0);
            }
            __m512 x00 = _mm512_loadu_ps(a0 + k), x01 = _mm512_loadu_ps(a0 + k + 16);
            __m512 x10 = _mm512_loadu_ps(a1 + k), x11 = _mm512_loadu_ps(a1 + k + 16);
            __m512 v0 = _mm512_loadu_ps(b0 + k), v1 = _mm512_loadu_ps(b0 + k + 16);
            p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(x01, v1));
            q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(x11, v1));
            v0 = _mm512_loadu_ps(b1 + k); v1 = _mm512_loadu_ps(b1 + k + 16);
            p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(x01, v1));
            q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(x11, v1));
            v0 = _mm512_loadu_ps(b2 + k); v1 = _mm512_loadu_ps(b2 + k + 16);
            p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(x01, v1));
            q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(x11, v1));
            v0 = _mm512_loadu_ps(b3 + k); v1 = _mm512_loadu_ps(b3 + k + 16);
            p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(x01, v1));
            q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(x11, v1));
        }
        for (; k + 16 <= K; k += 16) {
            __m512 x00 = _mm512_loadu_ps(a0 + k), x10 = _mm512_loadu_ps(a1 + k);
            __m512 v0 = _mm512_loadu_ps(b0 + k);
            p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0));
            v0 = _mm512_loadu_ps(b1 + k);
            p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0));
            v0 = _mm512_loadu_ps(b2 + k);
            p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0));
            v0 = _mm512_loadu_ps(b3 + k);
            p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0));
        }
        float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
        float s01 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
        float s02 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
        float s03 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
        float s10 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
        float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
        float s12 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
        float s13 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
        if (__builtin_expect(k < K, 0)) {
            for (int64_t kt = k; kt < K; ++kt) {
                float f0 = a0[kt], f1 = a1[kt];
                s00 += rt_mul_f32_nc(f0, b0[kt]); s01 += rt_mul_f32_nc(f0, b1[kt]);
                s02 += rt_mul_f32_nc(f0, b2[kt]); s03 += rt_mul_f32_nc(f0, b3[kt]);
                s10 += rt_mul_f32_nc(f1, b0[kt]); s11 += rt_mul_f32_nc(f1, b1[kt]);
                s12 += rt_mul_f32_nc(f1, b2[kt]); s13 += rt_mul_f32_nc(f1, b3[kt]);
            }
        }
        c0[j+0] = s00; c0[j+1] = s01; c0[j+2] = s02; c0[j+3] = s03;
        c1[j+0] = s10; c1[j+1] = s11; c1[j+2] = s12; c1[j+3] = s13;
    }
    if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 2, N, K, j, n1);
}

static RT_LV_NOINLINE void rt_lv_gemv_m3(const float * __restrict__ A, const float * __restrict__ B,
                                         float * __restrict__ C, int64_t N, int64_t K,
                                         int64_t n0, int64_t n1) {
    const float *a0 = A, *a1 = A + K, *a2 = A + 2 * K;
    float *c0 = C, *c1 = C + N, *c2 = C + 2 * N;
    int64_t j = n0;
    for (; j + 4 <= n1; j += 4) {
        const float *b0 = B + j * K, *b1 = b0 + K, *b2 = b1 + K, *b3 = b2 + K;
        if (K >= 512 && j + 8 <= n1) {
            _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 4u), _MM_HINT_T1);
            _mm_prefetch((const char *)((uintptr_t)b3 + (uint64_t)K * 8u), _MM_HINT_T1);
        }
        __m512 p0a = _mm512_setzero_ps(), p0b = p0a, p1a = p0a, p1b = p0a, p2a = p0a, p2b = p0a, p3a = p0a, p3b = p0a;
        __m512 q0a = p0a, q0b = p0a, q1a = p0a, q1b = p0a, q2a = p0a, q2b = p0a, q3a = p0a, q3b = p0a;
        __m512 r0a = p0a, r0b = p0a, r1a = p0a, r1b = p0a, r2a = p0a, r2b = p0a, r3a = p0a, r3b = p0a;
        int64_t k = 0;
        for (; k + 32 <= K; k += 32) {
            if ((k & 63) == 0 && k + 192 <= K) {
                _mm_prefetch((const char *)(b0 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b1 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b2 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b3 + k + 128), _MM_HINT_T0);
            }
            __m512 x00 = _mm512_loadu_ps(a0 + k), x01 = _mm512_loadu_ps(a0 + k + 16);
            __m512 x10 = _mm512_loadu_ps(a1 + k), x11 = _mm512_loadu_ps(a1 + k + 16);
            __m512 x20 = _mm512_loadu_ps(a2 + k), x21 = _mm512_loadu_ps(a2 + k + 16);
            __m512 v0 = _mm512_loadu_ps(b0 + k), v1 = _mm512_loadu_ps(b0 + k + 16);
            p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(x01, v1));
            q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(x11, v1));
            r0a = _mm512_add_ps(r0a, rt_mul512_nc(x20, v0)); r0b = _mm512_add_ps(r0b, rt_mul512_nc(x21, v1));
            v0 = _mm512_loadu_ps(b1 + k); v1 = _mm512_loadu_ps(b1 + k + 16);
            p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(x01, v1));
            q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(x11, v1));
            r1a = _mm512_add_ps(r1a, rt_mul512_nc(x20, v0)); r1b = _mm512_add_ps(r1b, rt_mul512_nc(x21, v1));
            v0 = _mm512_loadu_ps(b2 + k); v1 = _mm512_loadu_ps(b2 + k + 16);
            p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(x01, v1));
            q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(x11, v1));
            r2a = _mm512_add_ps(r2a, rt_mul512_nc(x20, v0)); r2b = _mm512_add_ps(r2b, rt_mul512_nc(x21, v1));
            v0 = _mm512_loadu_ps(b3 + k); v1 = _mm512_loadu_ps(b3 + k + 16);
            p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(x01, v1));
            q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(x11, v1));
            r3a = _mm512_add_ps(r3a, rt_mul512_nc(x20, v0)); r3b = _mm512_add_ps(r3b, rt_mul512_nc(x21, v1));
        }
        for (; k + 16 <= K; k += 16) {
            __m512 x00 = _mm512_loadu_ps(a0 + k), x10 = _mm512_loadu_ps(a1 + k), x20 = _mm512_loadu_ps(a2 + k);
            __m512 v0 = _mm512_loadu_ps(b0 + k);
            p0a = _mm512_add_ps(p0a, rt_mul512_nc(x00, v0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(x10, v0)); r0a = _mm512_add_ps(r0a, rt_mul512_nc(x20, v0));
            v0 = _mm512_loadu_ps(b1 + k);
            p1a = _mm512_add_ps(p1a, rt_mul512_nc(x00, v0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(x10, v0)); r1a = _mm512_add_ps(r1a, rt_mul512_nc(x20, v0));
            v0 = _mm512_loadu_ps(b2 + k);
            p2a = _mm512_add_ps(p2a, rt_mul512_nc(x00, v0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(x10, v0)); r2a = _mm512_add_ps(r2a, rt_mul512_nc(x20, v0));
            v0 = _mm512_loadu_ps(b3 + k);
            p3a = _mm512_add_ps(p3a, rt_mul512_nc(x00, v0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(x10, v0)); r3a = _mm512_add_ps(r3a, rt_mul512_nc(x20, v0));
        }
        float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
        float s01 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
        float s02 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
        float s03 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
        float s10 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
        float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
        float s12 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
        float s13 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
        float s20 = _mm512_reduce_add_ps(_mm512_add_ps(r0a, r0b));
        float s21 = _mm512_reduce_add_ps(_mm512_add_ps(r1a, r1b));
        float s22 = _mm512_reduce_add_ps(_mm512_add_ps(r2a, r2b));
        float s23 = _mm512_reduce_add_ps(_mm512_add_ps(r3a, r3b));
        if (__builtin_expect(k < K, 0)) {
            for (int64_t kt = k; kt < K; ++kt) {
                float f0 = a0[kt], f1 = a1[kt], f2 = a2[kt];
                s00 += rt_mul_f32_nc(f0, b0[kt]); s01 += rt_mul_f32_nc(f0, b1[kt]);
                s02 += rt_mul_f32_nc(f0, b2[kt]); s03 += rt_mul_f32_nc(f0, b3[kt]);
                s10 += rt_mul_f32_nc(f1, b0[kt]); s11 += rt_mul_f32_nc(f1, b1[kt]);
                s12 += rt_mul_f32_nc(f1, b2[kt]); s13 += rt_mul_f32_nc(f1, b3[kt]);
                s20 += rt_mul_f32_nc(f2, b0[kt]); s21 += rt_mul_f32_nc(f2, b1[kt]);
                s22 += rt_mul_f32_nc(f2, b2[kt]); s23 += rt_mul_f32_nc(f2, b3[kt]);
            }
        }
        c0[j+0] = s00; c0[j+1] = s01; c0[j+2] = s02; c0[j+3] = s03;
        c1[j+0] = s10; c1[j+1] = s11; c1[j+2] = s12; c1[j+3] = s13;
        c2[j+0] = s20; c2[j+1] = s21; c2[j+2] = s22; c2[j+3] = s23;
    }
    if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 3, N, K, j, n1);
}

static RT_LV_NOINLINE void rt_lv_gemv_m4(const float * __restrict__ A, const float * __restrict__ B,
                                         float * __restrict__ C, int64_t N, int64_t K,
                                         int64_t n0, int64_t n1) {
    const int64_t n4 = n0 + ((n1 - n0) & ~(int64_t)3);
    const float *a0 = A, *a1 = A + K, *a2 = A + 2 * K, *a3 = A + 3 * K;
    float *c0 = C, *c1 = C + N, *c2 = C + 2 * N, *c3 = C + 3 * N;
    int64_t j = n0;
    for (; j + 2 <= n4; j += 2) {
        const float *b0 = B + j * K, *b1 = b0 + K;
        if (K >= 512 && j + 6 <= n4) {
            _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 4u), _MM_HINT_T1);
            _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 8u), _MM_HINT_T1);
        }
        __m512 p0a = _mm512_setzero_ps(), p0b = p0a, q0a = p0a, q0b = p0a;
        __m512 p1a = p0a, p1b = p0a, q1a = p0a, q1b = p0a;
        __m512 p2a = p0a, p2b = p0a, q2a = p0a, q2b = p0a;
        __m512 p3a = p0a, p3b = p0a, q3a = p0a, q3b = p0a;
        int64_t k = 0;
        for (; k + 32 <= K; k += 32) {
            if ((k & 63) == 0 && k + 192 <= K) {
                _mm_prefetch((const char *)(b0 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b1 + k + 128), _MM_HINT_T0);
            }
            __m512 vb00 = _mm512_loadu_ps(b0 + k), vb01 = _mm512_loadu_ps(b0 + k + 16);
            __m512 vb10 = _mm512_loadu_ps(b1 + k), vb11 = _mm512_loadu_ps(b1 + k + 16);
            __m512 va0, va1;
            va0 = _mm512_loadu_ps(a0 + k); va1 = _mm512_loadu_ps(a0 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p0a = _mm512_add_ps(p0a, rt_mul512_nc(va0, vb00)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(va1, vb01));
            q0a = _mm512_add_ps(q0a, rt_mul512_nc(va0, vb10)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a1 + k); va1 = _mm512_loadu_ps(a1 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p1a = _mm512_add_ps(p1a, rt_mul512_nc(va0, vb00)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(va1, vb01));
            q1a = _mm512_add_ps(q1a, rt_mul512_nc(va0, vb10)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a2 + k); va1 = _mm512_loadu_ps(a2 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p2a = _mm512_add_ps(p2a, rt_mul512_nc(va0, vb00)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(va1, vb01));
            q2a = _mm512_add_ps(q2a, rt_mul512_nc(va0, vb10)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a3 + k); va1 = _mm512_loadu_ps(a3 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p3a = _mm512_add_ps(p3a, rt_mul512_nc(va0, vb00)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(va1, vb01));
            q3a = _mm512_add_ps(q3a, rt_mul512_nc(va0, vb10)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(va1, vb11));
        }
        for (; k + 16 <= K; k += 16) {
            __m512 vb0 = _mm512_loadu_ps(b0 + k), vb1 = _mm512_loadu_ps(b1 + k);
            __m512 va;
            va = _mm512_loadu_ps(a0 + k); p0a = _mm512_add_ps(p0a, rt_mul512_nc(va, vb0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a1 + k); p1a = _mm512_add_ps(p1a, rt_mul512_nc(va, vb0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a2 + k); p2a = _mm512_add_ps(p2a, rt_mul512_nc(va, vb0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a3 + k); p3a = _mm512_add_ps(p3a, rt_mul512_nc(va, vb0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(va, vb1));
        }
        float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
        float s01 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
        float s10 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
        float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
        float s20 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
        float s21 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
        float s30 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
        float s31 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
        if (__builtin_expect(k < K, 0)) {
            for (int64_t kt = k; kt < K; ++kt) {
                s00 += rt_mul_f32_nc(a0[kt], b0[kt]); s01 += rt_mul_f32_nc(a0[kt], b1[kt]);
                s10 += rt_mul_f32_nc(a1[kt], b0[kt]); s11 += rt_mul_f32_nc(a1[kt], b1[kt]);
                s20 += rt_mul_f32_nc(a2[kt], b0[kt]); s21 += rt_mul_f32_nc(a2[kt], b1[kt]);
                s30 += rt_mul_f32_nc(a3[kt], b0[kt]); s31 += rt_mul_f32_nc(a3[kt], b1[kt]);
            }
        }
        c0[j] = s00; c0[j+1] = s01; c1[j] = s10; c1[j+1] = s11;
        c2[j] = s20; c2[j+1] = s21; c3[j] = s30; c3[j+1] = s31;
    }
    if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 4, N, K, j, n1);
}

static RT_LV_NOINLINE void rt_lv_gemv_m5(const float * __restrict__ A, const float * __restrict__ B,
                                         float * __restrict__ C, int64_t N, int64_t K,
                                         int64_t n0, int64_t n1) {
    const int64_t n4 = n0 + ((n1 - n0) & ~(int64_t)3);
    const float *a0 = A, *a1 = A + K, *a2 = A + 2 * K, *a3 = A + 3 * K, *a4 = A + 4 * K;
    float *c0 = C, *c1 = C + N, *c2 = C + 2 * N, *c3 = C + 3 * N, *c4 = C + 4 * N;
    int64_t j = n0;
    for (; j + 2 <= n4; j += 2) {
        const float *b0 = B + j * K, *b1 = b0 + K;
        if (K >= 512 && j + 6 <= n4) {
            _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 4u), _MM_HINT_T1);
            _mm_prefetch((const char *)((uintptr_t)b1 + (uint64_t)K * 8u), _MM_HINT_T1);
        }
        __m512 p0a = _mm512_setzero_ps(), p0b = p0a, q0a = p0a, q0b = p0a;
        __m512 p1a = p0a, p1b = p0a, q1a = p0a, q1b = p0a;
        __m512 p2a = p0a, p2b = p0a, q2a = p0a, q2b = p0a;
        __m512 p3a = p0a, p3b = p0a, q3a = p0a, q3b = p0a;
        __m512 p4a = p0a, p4b = p0a, q4a = p0a, q4b = p0a;
        int64_t k = 0;
        for (; k + 32 <= K; k += 32) {
            if ((k & 63) == 0 && k + 192 <= K) {
                _mm_prefetch((const char *)(b0 + k + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(b1 + k + 128), _MM_HINT_T0);
            }
            __m512 vb00 = _mm512_loadu_ps(b0 + k), vb01 = _mm512_loadu_ps(b0 + k + 16);
            __m512 vb10 = _mm512_loadu_ps(b1 + k), vb11 = _mm512_loadu_ps(b1 + k + 16);
            __m512 va0, va1;
            va0 = _mm512_loadu_ps(a0 + k); va1 = _mm512_loadu_ps(a0 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p0a = _mm512_add_ps(p0a, rt_mul512_nc(va0, vb00)); p0b = _mm512_add_ps(p0b, rt_mul512_nc(va1, vb01));
            q0a = _mm512_add_ps(q0a, rt_mul512_nc(va0, vb10)); q0b = _mm512_add_ps(q0b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a1 + k); va1 = _mm512_loadu_ps(a1 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p1a = _mm512_add_ps(p1a, rt_mul512_nc(va0, vb00)); p1b = _mm512_add_ps(p1b, rt_mul512_nc(va1, vb01));
            q1a = _mm512_add_ps(q1a, rt_mul512_nc(va0, vb10)); q1b = _mm512_add_ps(q1b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a2 + k); va1 = _mm512_loadu_ps(a2 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p2a = _mm512_add_ps(p2a, rt_mul512_nc(va0, vb00)); p2b = _mm512_add_ps(p2b, rt_mul512_nc(va1, vb01));
            q2a = _mm512_add_ps(q2a, rt_mul512_nc(va0, vb10)); q2b = _mm512_add_ps(q2b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a3 + k); va1 = _mm512_loadu_ps(a3 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p3a = _mm512_add_ps(p3a, rt_mul512_nc(va0, vb00)); p3b = _mm512_add_ps(p3b, rt_mul512_nc(va1, vb01));
            q3a = _mm512_add_ps(q3a, rt_mul512_nc(va0, vb10)); q3b = _mm512_add_ps(q3b, rt_mul512_nc(va1, vb11));
            va0 = _mm512_loadu_ps(a4 + k); va1 = _mm512_loadu_ps(a4 + k + 16);
#if defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+v"(va0), "+v"(va1));
#endif
            p4a = _mm512_add_ps(p4a, rt_mul512_nc(va0, vb00)); p4b = _mm512_add_ps(p4b, rt_mul512_nc(va1, vb01));
            q4a = _mm512_add_ps(q4a, rt_mul512_nc(va0, vb10)); q4b = _mm512_add_ps(q4b, rt_mul512_nc(va1, vb11));
        }
        for (; k + 16 <= K; k += 16) {
            __m512 vb0 = _mm512_loadu_ps(b0 + k), vb1 = _mm512_loadu_ps(b1 + k);
            __m512 va;
            va = _mm512_loadu_ps(a0 + k); p0a = _mm512_add_ps(p0a, rt_mul512_nc(va, vb0)); q0a = _mm512_add_ps(q0a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a1 + k); p1a = _mm512_add_ps(p1a, rt_mul512_nc(va, vb0)); q1a = _mm512_add_ps(q1a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a2 + k); p2a = _mm512_add_ps(p2a, rt_mul512_nc(va, vb0)); q2a = _mm512_add_ps(q2a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a3 + k); p3a = _mm512_add_ps(p3a, rt_mul512_nc(va, vb0)); q3a = _mm512_add_ps(q3a, rt_mul512_nc(va, vb1));
            va = _mm512_loadu_ps(a4 + k); p4a = _mm512_add_ps(p4a, rt_mul512_nc(va, vb0)); q4a = _mm512_add_ps(q4a, rt_mul512_nc(va, vb1));
        }
        float s00 = _mm512_reduce_add_ps(_mm512_add_ps(p0a, p0b));
        float s01 = _mm512_reduce_add_ps(_mm512_add_ps(q0a, q0b));
        float s10 = _mm512_reduce_add_ps(_mm512_add_ps(p1a, p1b));
        float s11 = _mm512_reduce_add_ps(_mm512_add_ps(q1a, q1b));
        float s20 = _mm512_reduce_add_ps(_mm512_add_ps(p2a, p2b));
        float s21 = _mm512_reduce_add_ps(_mm512_add_ps(q2a, q2b));
        float s30 = _mm512_reduce_add_ps(_mm512_add_ps(p3a, p3b));
        float s31 = _mm512_reduce_add_ps(_mm512_add_ps(q3a, q3b));
        float s40 = _mm512_reduce_add_ps(_mm512_add_ps(p4a, p4b));
        float s41 = _mm512_reduce_add_ps(_mm512_add_ps(q4a, q4b));
        if (__builtin_expect(k < K, 0)) {
            for (int64_t kt = k; kt < K; ++kt) {
                s00 += rt_mul_f32_nc(a0[kt], b0[kt]); s01 += rt_mul_f32_nc(a0[kt], b1[kt]);
                s10 += rt_mul_f32_nc(a1[kt], b0[kt]); s11 += rt_mul_f32_nc(a1[kt], b1[kt]);
                s20 += rt_mul_f32_nc(a2[kt], b0[kt]); s21 += rt_mul_f32_nc(a2[kt], b1[kt]);
                s30 += rt_mul_f32_nc(a3[kt], b0[kt]); s31 += rt_mul_f32_nc(a3[kt], b1[kt]);
                s40 += rt_mul_f32_nc(a4[kt], b0[kt]); s41 += rt_mul_f32_nc(a4[kt], b1[kt]);
            }
        }
        c0[j] = s00; c0[j+1] = s01; c1[j] = s10; c1[j+1] = s11;
        c2[j] = s20; c2[j+1] = s21; c3[j] = s30; c3[j+1] = s31;
        c4[j] = s40; c4[j+1] = s41;
    }
    if (j < n1) rt_gemv_rows_f32_nrange(A, B, C, 5, N, K, j, n1);
}

static void rt_lv_gemv_rows_f32(const float * __restrict__ A, const float * __restrict__ B,
                                float * __restrict__ C, int64_t M, int64_t N, int64_t K,
                                int64_t n0, int64_t n1) {
    if (n0 >= n1 || M <= 0 || K <= 0) return;
    if (M == 1) { rt_gemv_f32_nrange(A, B, C, N, K, true, n0, n1); return; }
    if (M == 2) { rt_lv_gemv_m2(A, B, C, N, K, n0, n1); return; }
    if (M == 3) { rt_lv_gemv_m3(A, B, C, N, K, n0, n1); return; }
    if (M == 4) { rt_lv_gemv_m4(A, B, C, N, K, n0, n1); return; }
    if (M == 5) { rt_lv_gemv_m5(A, B, C, N, K, n0, n1); return; }
    rt_gemv_rows_f32_nrange(A, B, C, M, N, K, n0, n1);
}
#undef RT_LV_NOINLINE
#else
#define rt_lv_gemv_rows_f32 rt_gemv_rows_f32_nrange
#endif
#if defined(__clang__)
#pragma STDC FP_CONTRACT DEFAULT
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

/* Executes [u0, u1) 16-column strips of fused Q+K+V via bit-exact rt_lv_gemv_rows_f32. */
static void rt_lv_qkv_range(RtLvCtx *c, const RtLvLayer *L, int64_t uq, int64_t uk, int64_t u0, int64_t u1) {
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, d = sp->d, kw = sp->kw;
    if (u0 < uq) {
        int64_t e = u1 < uq ? u1 : uq;
        int64_t c0 = u0 * 16, c1 = e * 16;
        if (c1 > d) c1 = d;
        if (c0 < c1) rt_lv_gemv_rows_f32(c->h, L->wq, c->q, M, d, d, c0, c1);
    }
    if (u1 > uq && u0 < uq + uk) {
        int64_t s = u0 > uq ? u0 - uq : 0, e = (u1 < uq + uk ? u1 : uq + uk) - uq;
        int64_t c0 = s * 16, c1 = e * 16;
        if (c1 > kw) c1 = kw;
        if (c0 < c1) rt_lv_gemv_rows_f32(c->h, L->wk, c->k, M, kw, d, c0, c1);
    }
    if (u1 > uq + uk) {
        int64_t s = u0 > uq + uk ? u0 - uq - uk : 0, e = u1 - uq - uk;
        int64_t c0 = s * 16, c1 = e * 16;
        if (c1 > kw) c1 = kw;
        if (c0 < c1) rt_lv_gemv_rows_f32(c->h, L->wv, c->v, M, kw, d, c0, c1);
    }
}

/* Executes [u0, u1) 16-column strips of proj + residual add (dst = res + in @ W^T). */
static void rt_lv_proj_add_range(const float *in, const float *W, const float *res, float *dst,
                                 int64_t M, int64_t N, int64_t K, int64_t u0, int64_t u1) {
    if (u0 >= u1) return;
    int64_t c0 = u0 * 16, c1 = u1 * 16;
    if (c1 > N) c1 = N;
    int64_t nc = c1 - c0;
    rt_lv_gemv_rows_f32(in, W, dst, M, N, K, c0, c1);
    for (int64_t r = 0; r < M; ++r) {
        const float *rr = res + r * N + c0;
        float *dr = dst + r * N + c0;
        int64_t j = 0;
#if defined(__AVX512F__)
        for (; j + 16 <= nc; j += 16)
            _mm512_storeu_ps(dr + j, _mm512_add_ps(_mm512_loadu_ps(rr + j), _mm512_loadu_ps(dr + j)));
#endif
        for (; j < nc; ++j) dr[j] = rr[j] + dr[j];
    }
}

/* Executes [u0, u1) 16-column strips of fused Gate + Up + SwiGLU into mlp[M, ff] in 64-col chunks. */
static void rt_lv_swiglu_range(RtLvCtx *c, const RtLvLayer *L, int64_t u0, int64_t u1) {
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, ff = sp->ff, d = sp->d;
    float gtmp[RT_LV_MAX_M * 64], utmp[RT_LV_MAX_M * 64];
    int64_t c_end = u1 * 16;
    if (c_end > ff) c_end = ff;
    for (int64_t c0 = u0 * 16; c0 < c_end; c0 += 64) {
        int64_t nc = c_end - c0 < 64 ? c_end - c0 : 64;
        rt_lv_gemv_rows_f32(c->h, L->wg + c0 * d, gtmp, M, nc, d, 0, nc);
        rt_lv_gemv_rows_f32(c->h, L->wu + c0 * d, utmp, M, nc, d, 0, nc);
        for (int64_t r = 0; r < M; ++r) {
            float *mr = c->mlp + r * ff + c0;
            const float *gr = gtmp + r * nc, *ur = utmp + r * nc;
            int64_t j = 0;
#if defined(__AVX512F__)
            for (; j + 16 <= nc; j += 16)
                _mm512_storeu_ps(mr + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gr + j)), _mm512_loadu_ps(ur + j)));
#endif
            for (; j < nc; ++j) mr[j] = rt_silu_f32(gr[j]) * ur[j];
        }
    }
}

/* Executes [u0, u1) 32-column strips of lm_head and writes exact logits directly into c->logits. */
static void rt_lv_lm_range(RtLvCtx *c, int64_t u0, int64_t u1) {
    if (u0 >= u1) return;
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, V = sp->v, d = sp->d;
    int64_t c0 = u0 * 32, c1 = u1 * 32;
    if (c1 > V) c1 = V;
    rt_lv_gemv_rows_f32(c->h, sp->lm_w, c->logits, M, V, d, c0, c1);
}

/* Persistent body of M-token FP32 Llama verification sharing caller's barrier & generation counter. */
static void rt_lv_worker_body(RtLvCtx *c, int tid, int nt, uint32_t *gen) {
    const RtLvSpec *sp = c->sp;
    const int64_t M = sp->M, d = sp->d, ff = sp->ff, nh = sp->nh, nk = sp->nk, hd = sp->hd, bs = sp->bs;
    const int64_t gqa_ratio = nh / nk;
    const int64_t uq = (d + 15) / 16, uk = (sp->kw + 15) / 16, qkv_tot = uq + 2 * uk;
    const int64_t uff = (ff + 15) / 16, ulm = (sp->v + 31) / 32;
    const bool use_dyn = (nt >= 8 && qkv_tot >= (int64_t)nt * 8);
    const int64_t ch_qkv = qkv_tot / ((int64_t)nt * 8) > 1 ? qkv_tot / ((int64_t)nt * 8) : 1;
    const int64_t ch_o = uq / ((int64_t)nt * 8) > 1 ? uq / ((int64_t)nt * 8) : 1;
    const int64_t ch_mlp = uff / ((int64_t)nt * 8) > 1 ? uff / ((int64_t)nt * 8) : 1;
    const int64_t ch_lm = ulm / ((int64_t)nt * 8) > 4 ? ulm / ((int64_t)nt * 8) : 4;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    float stack_acc[256];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    for (int64_t r = tid; r < M; r += nt) {
        memcpy(c->x + r * d, sp->emb + (int64_t)sp->toks[r] * d, (size_t)d * sizeof(float));
        rt_lv_rmsnorm_row(c->x + r * d, sp->layers[0].norm1_w, c->h + r * d, d, sp->invd, sp->eps);
    }
    if (use_dyn && tid == 0) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
    rt_lv_bar_wait(&c->bar, nt, gen);

    for (int li = 0; li < sp->n_layers; ++li) {
        const RtLvLayer *L = &sp->layers[li];

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch_qkv, memory_order_relaxed);
                if (u0 >= qkv_tot) break;
                rt_lv_qkv_range(c, L, uq, uk, u0, u0 + ch_qkv < qkv_tot ? u0 + ch_qkv : qkv_tot);
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
        } else {
            int64_t q0 = (uq * tid / nt) * 16, q1 = (uq * (tid + 1) / nt) * 16;
            if (q1 > d) q1 = d;
            if (q0 < q1) rt_lv_gemv_rows_f32(c->h, L->wq, c->q, M, d, d, q0, q1);
            int64_t k0 = (uk * tid / nt) * 16, k1 = (uk * (tid + 1) / nt) * 16;
            if (k1 > sp->kw) k1 = sp->kw;
            if (k0 < k1) {
                rt_lv_gemv_rows_f32(c->h, L->wk, c->k, M, sp->kw, d, k0, k1);
                rt_lv_gemv_rows_f32(c->h, L->wv, c->v, M, sp->kw, d, k0, k1);
            }
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            for (int64_t r = 0; r < M; ++r) {
                int64_t pos = (int64_t)sp->poss[r];
                float *kh = c->k + r * sp->kw + kv_h * hd;
                rt_lv_rope_head(kh, sp->cos_tab + pos * hd, sp->sin_tab + pos * hd, hd);
                size_t soff = (size_t)sp->slots[2 * r] * (size_t)nk * kv_stride +
                              (size_t)sp->slots[2 * r + 1] * (size_t)hd;
                memcpy(L->k_pool + soff + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
                memcpy(L->v_pool + soff + (size_t)kv_h * kv_stride,
                       c->v + r * sp->kw + kv_h * hd, (size_t)hd * sizeof(float));
            }
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        int64_t attn_tot = M * nk;
        for (int64_t w = tid; w < attn_tot; w += nt) {
            int64_t r = w / nk, kv_h = w % nk;
            int64_t pos = (int64_t)sp->poss[r], k_limit = pos + 1;
            int64_t qh0 = kv_h * gqa_ratio;
            const double *cr = sp->cos_tab + pos * hd, *sr = sp->sin_tab + pos * hd;
            for (int64_t g = 0; g < gqa_ratio; ++g)
                rt_lv_rope_head(c->q + r * d + (qh0 + g) * hd, cr, sr, hd);
            int64_t g = 0;
#if defined(__AVX512F__)
            if (hd == 32) {
                for (; g + 2 <= gqa_ratio; g += 2)
                    rt_paged_attn_gqa2_d32_avx512(c->q + r * d + (qh0 + g) * 32, L->k_pool, L->v_pool, sp->bt,
                                                  nk, kv_h, bs, k_limit, sp->attn_scale, c->att + r * d + (qh0 + g) * 32);
            } else if (hd == 64) {
                for (; g + 4 <= gqa_ratio; g += 4)
                    rt_paged_attn_gqa4_d64_avx512(c->q + r * d + (qh0 + g) * 64, L->k_pool, L->v_pool, sp->bt,
                                                  nk, kv_h, bs, k_limit, sp->attn_scale, c->att + r * d + (qh0 + g) * 64);
            } else if (hd == 128) {
                for (; g + 4 <= gqa_ratio; g += 4)
                    rt_paged_attn_gqa4_d128_avx512(c->q + r * d + (qh0 + g) * 128, L->k_pool, L->v_pool, sp->bt,
                                                   nk, kv_h, bs, k_limit, sp->attn_scale, c->att + r * d + (qh0 + g) * 128);
            }
#endif
            for (; g < gqa_ratio; ++g)
                rt_paged_attn_head(c->q + r * d + (qh0 + g) * hd, L->k_pool, L->v_pool, sp->bt, nk, kv_h, bs, hd,
                                   k_limit, sp->attn_scale, att_acc, att_f64, c->att + r * d + (qh0 + g) * hd);
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_o, ch_o, memory_order_relaxed);
                if (u0 >= uq) break;
                rt_lv_proj_add_range(c->att, L->wo, c->x, c->r, M, d, d, u0, u0 + ch_o < uq ? u0 + ch_o : uq);
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
        } else {
            rt_lv_proj_add_range(c->att, L->wo, c->x, c->r, M, d, d,
                                 uq * tid / nt, uq * (tid + 1) / nt);
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        for (int64_t r = tid; r < M; r += nt)
            rt_lv_rmsnorm_row(c->r + r * d, L->norm2_w, c->h + r * d, d, sp->invd, sp->eps);
        rt_lv_bar_wait(&c->bar, nt, gen);

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_mlp, ch_mlp, memory_order_relaxed);
                if (u0 >= uff) break;
                rt_lv_swiglu_range(c, L, u0, u0 + ch_mlp < uff ? u0 + ch_mlp : uff);
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        } else {
            rt_lv_swiglu_range(c, L, uff * tid / nt, uff * (tid + 1) / nt);
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_o, memory_order_relaxed);
                if (u0 >= uq) break;
                rt_lv_proj_add_range(c->mlp, L->wd, c->r, c->x, M, d, ff, u0, u0 + ch_o < uq ? u0 + ch_o : uq);
            }
            if (tid == 0) {
                if (li + 1 < sp->n_layers) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
                else atomic_store_explicit(&c->dyn_lm, 0, memory_order_relaxed);
            }
        } else {
            rt_lv_proj_add_range(c->mlp, L->wd, c->r, c->x, M, d, ff,
                                 uq * tid / nt, uq * (tid + 1) / nt);
        }
        rt_lv_bar_wait(&c->bar, nt, gen);

        const float *nw = li + 1 < sp->n_layers ? sp->layers[li + 1].norm1_w : sp->final_norm_w;
        for (int64_t r = tid; r < M; r += nt)
            rt_lv_rmsnorm_row(c->x + r * d, nw, c->h + r * d, d, sp->invd, sp->eps);
        rt_lv_bar_wait(&c->bar, nt, gen);
    }

    if (use_dyn) {
        for (;;) {
            int64_t u0 = atomic_fetch_add_explicit(&c->dyn_lm, ch_lm, memory_order_relaxed);
            if (u0 >= ulm) break;
            rt_lv_lm_range(c, u0, u0 + ch_lm < ulm ? u0 + ch_lm : ulm);
        }
    } else {
        rt_lv_lm_range(c, ulm * tid / nt, ulm * (tid + 1) / nt);
    }
}

/* Standalone pool entry for CPU_LLAMA_VERIFY_F32. */
static void rt_lv_worker(void *arg, int tid, int nt) {
    uint32_t gen = 0u;
    rt_lv_worker_body((RtLvCtx *)arg, tid, nt, &gen);
}

/* Validates a host f32/f64 weight slot referenced by handle in desc_i64. */
static const RtSlot *rt_lv_slot(RtState *st, int64_t h_i64, RtDtype dt, int64_t numel) {
    if (h_i64 <= 0) return NULL;
    const RtSlot *s = rt_lookup_handle(st, (uint64_t)h_i64);
    if (!s || s->is_cuda || s->is_mmap || s->is_kv_pool || s->dtype != dt || s->numel != numel || !s->host_ptr)
        return NULL;
    return s;
}

/* Open-addressed stack hash set for O(L) KV-handle duplicate and overlap checks (<= 2048 keys, <= 50% load). */
#define RT_LV_HSET_CAP 4096u
#define RT_LV_HSET_MASK (RT_LV_HSET_CAP - 1u)
typedef struct { uint64_t keys[RT_LV_HSET_CAP]; } RtLvHSet;

static inline uint32_t rt_lv_hset_hash(uint64_t k) {
    k ^= k >> 33; k *= 0xff51afd7ed558ccdULL; k ^= k >> 33;
    return (uint32_t)(k & RT_LV_HSET_MASK);
}

static inline bool rt_lv_hset_contains(const RtLvHSet *hs, uint64_t k) {
    uint32_t idx = rt_lv_hset_hash(k);
    for (uint32_t step = 0; step < RT_LV_HSET_CAP; ++step) {
        uint64_t cur = hs->keys[(idx + step) & RT_LV_HSET_MASK];
        if (cur == 0u) return false;
        if (cur == k) return true;
    }
    return false;
}

static inline bool rt_lv_hset_insert(RtLvHSet *hs, uint64_t k) {
    uint32_t idx = rt_lv_hset_hash(k);
    for (uint32_t step = 0; step < RT_LV_HSET_CAP; ++step) {
        uint32_t pos = (idx + step) & RT_LV_HSET_MASK;
        uint64_t cur = hs->keys[pos];
        if (cur == 0u) { hs->keys[pos] = k; return true; }
        if (cur == k) return false;
    }
    return false;
}

/* CPU_LLAMA_VERIFY_F32 desc_i64 meta_i32 kv_i64 M: runs M-token causal FP32 Llama verification in one
 * persistent pool launch and returns f32 [2*M] probes [-argmax_r, sum_r] with exact lowest-index argmax
 * and finite-check logit sum parity against M x M=1 sequential steps. */
/* True when w carries a resident CPU_WPACK other than f32. Plain GEMM then runs that pack (bf16 at every
 * M), while CPU_LLAMA_VERIFY_F32 always reads the raw f32 rows; f32 packs leave M = 1 GEMV untouched. */
static bool rt_lv_nonf32_pack(RtState *st, const RtSlot *w, int64_t n, int64_t k) {
    int fmt = 0;
    return rt_wpack_lookup(st, w, 0, n, k, NULL, &fmt) != NULL && fmt != RT_WPACK_F32;
}

static bool rt_op_llama_verify_f32(RtState *st, const RtSlot *desc_s, const RtSlot *meta_s,
                                   const RtSlot *kv_s, int64_t M, bool strict, uint64_t *out_h,
                                   char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "CPU_LLAMA_VERIFY_F32 is CPU-only");
    if (!desc_s || !meta_s || !kv_s || desc_s->is_cuda || meta_s->is_cuda || kv_s->is_cuda ||
        desc_s->dtype != DT_I64 || meta_s->dtype != DT_I32 || kv_s->dtype != DT_I64 ||
        !desc_s->host_ptr || !meta_s->host_ptr || !kv_s->host_ptr || M < 1 || M > RT_LV_MAX_M)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid CPU_LLAMA_VERIFY_F32 inputs");
    if (desc_s->numel < 17)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_LLAMA_VERIFY_F32 descriptor too short");
    const int64_t *D = (const int64_t *)desc_s->host_ptr;
    int64_t nl = D[0], d = D[1], ff = D[2], nh = D[3], nk = D[4], hd = D[5];
    int64_t v = D[6], n_pos = D[7], width = D[8], bs = D[9];
    int64_t nh_hd = 0, kw = 0, vd = 0, dd = 0, kwd = 0, ffd = 0, np_hd = 0;
    if (nl < 1 || nl > RT_LV_MAX_LAYERS || desc_s->numel != 17 + 9 * nl || kv_s->numel != 2 * nl ||
        d < 1 || d > INT32_MAX || ff < 1 || ff > INT32_MAX || nh < 1 || nk < 1 || hd < 2 || hd > INT32_MAX ||
        (hd & 1) != 0 || (nh % nk) != 0 || !rt_lv_mul_i64(nh, hd, &nh_hd) || d != nh_hd ||
        !rt_lv_mul_i64(nk, hd, &kw) || !rt_lv_mul_i64(v, d, &vd) || !rt_lv_mul_i64(d, d, &dd) ||
        !rt_lv_mul_i64(kw, d, &kwd) || !rt_lv_mul_i64(ff, d, &ffd) || !rt_lv_mul_i64(n_pos, hd, &np_hd) ||
        v < 1 || v > 16777216 || n_pos < 1 || n_pos > INT32_MAX || width < 1 || width > INT32_MAX || bs < 1 || bs > 64)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "invalid CPU_LLAMA_VERIFY_F32 geometry");
    if (meta_s->numel != 4 * M + width)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_LLAMA_VERIFY_F32 metadata numel mismatch");
    uint32_t eps_u = (uint32_t)(uint64_t)D[10], sc_u = (uint32_t)(uint64_t)D[11];
    float eps_f = 0.0f, sc_f = 0.0f;
    memcpy(&eps_f, &eps_u, 4);
    memcpy(&sc_f, &sc_u, 4);
    if (!isfinite(eps_f) || eps_f < 0.0f || !isfinite(sc_f) || !(sc_f > 0.0f))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid eps/scale in CPU_LLAMA_VERIFY_F32");

    RtLvSpec *sp = (RtLvSpec *)malloc(sizeof(*sp));
    if (!sp) return rt_op_err(errcode, errbuf, errsz, "OOM", "CPU_LLAMA_VERIFY_F32 spec");
    sp->n_layers = (int)nl; sp->M = M; sp->d = d; sp->ff = ff; sp->nh = nh; sp->nk = nk;
    sp->hd = hd; sp->kw = kw; sp->v = v; sp->n_pos = n_pos; sp->width = width; sp->bs = bs;
    sp->invd = 1.0f / (float)d; sp->eps = eps_f; sp->attn_scale = sc_f;

    const RtSlot *semb = rt_lv_slot(st, D[12], DT_F32, vd);
    const RtSlot *sfn = rt_lv_slot(st, D[13], DT_F32, d);
    const RtSlot *slm = rt_lv_slot(st, D[14], DT_F32, vd);
    const RtSlot *scos = rt_lv_slot(st, D[15], DT_F64, np_hd);
    const RtSlot *ssin = rt_lv_slot(st, D[16], DT_F64, np_hd);
    if (!semb || !sfn || !slm || !scos || !ssin) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid model handle in CPU_LLAMA_VERIFY_F32");
    }
    if (strict && rt_lv_nonf32_pack(st, slm, v, d)) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "WPACK_ACTIVE", "CPU_LLAMA_VERIFY_F32 strict: non-f32 lm_head pack");
    }
    sp->emb = (const float *)semb->host_ptr;
    sp->final_norm_w = (const float *)sfn->host_ptr;
    sp->lm_w = (const float *)slm->host_ptr;
    sp->cos_tab = (const double *)scos->host_ptr;
    sp->sin_tab = (const double *)ssin->host_ptr;

    const int64_t *kv_hs = (const int64_t *)kv_s->host_ptr;
    RtLvHSet kv_seen;
    memset(&kv_seen, 0, sizeof(kv_seen));
    for (int i = 0; i < 2 * nl; ++i) {
        if (kv_hs[i] <= 0) { free(sp); return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "bad KV handle"); }
        if (!rt_lv_hset_insert(&kv_seen, (uint64_t)kv_hs[i])) {
            free(sp);
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "duplicate KV pool");
        }
    }
    int64_t min_blocks = INT64_MAX;
    for (int li = 0; li < nl; ++li) {
        const int64_t *ld = D + 17 + 9 * li;
        const RtSlot *n1 = rt_lv_slot(st, ld[0], DT_F32, d);
        const RtSlot *wq = rt_lv_slot(st, ld[1], DT_F32, dd);
        const RtSlot *wk = rt_lv_slot(st, ld[2], DT_F32, kwd);
        const RtSlot *wv = rt_lv_slot(st, ld[3], DT_F32, kwd);
        const RtSlot *wo = rt_lv_slot(st, ld[4], DT_F32, dd);
        const RtSlot *n2 = rt_lv_slot(st, ld[5], DT_F32, d);
        const RtSlot *wg = rt_lv_slot(st, ld[6], DT_F32, ffd);
        const RtSlot *wu = rt_lv_slot(st, ld[7], DT_F32, ffd);
        const RtSlot *wd = rt_lv_slot(st, ld[8], DT_F32, ffd);
        const RtSlot *kp = rt_lookup_handle(st, (uint64_t)kv_hs[2 * li]);
        const RtSlot *vp = rt_lookup_handle(st, (uint64_t)kv_hs[2 * li + 1]);
        if (!n1 || !wq || !wk || !wv || !wo || !n2 || !wg || !wu || !wd ||
            !kp || !vp || kp->is_cuda || vp->is_cuda || !kp->is_kv_pool || !vp->is_kv_pool ||
            kp->dtype != DT_F32 || vp->dtype != DT_F32 || !kp->host_ptr || !vp->host_ptr ||
            kp->kv_meta.n_kv_heads != nk || vp->kv_meta.n_kv_heads != nk ||
            kp->kv_meta.block_size != bs || vp->kv_meta.block_size != bs ||
            kp->kv_meta.head_dim != hd || vp->kv_meta.head_dim != hd ||
            kp->kv_meta.num_blocks != vp->kv_meta.num_blocks || kp->kv_meta.num_blocks < 1) {
            free(sp);
            return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid layer/KV handle in CPU_LLAMA_VERIFY_F32");
        }
        if (strict && (rt_lv_nonf32_pack(st, wq, d, d) || rt_lv_nonf32_pack(st, wk, kw, d) ||
                       rt_lv_nonf32_pack(st, wv, kw, d) || rt_lv_nonf32_pack(st, wo, d, d) ||
                       rt_lv_nonf32_pack(st, wg, ff, d) || rt_lv_nonf32_pack(st, wu, ff, d) ||
                       rt_lv_nonf32_pack(st, wd, d, ff))) {
            free(sp);
            return rt_op_err(errcode, errbuf, errsz, "WPACK_ACTIVE", "CPU_LLAMA_VERIFY_F32 strict: non-f32 weight pack");
        }
        RtLvLayer *L = &sp->layers[li];
        L->norm1_w = (const float *)n1->host_ptr; L->norm2_w = (const float *)n2->host_ptr;
        L->wq = (const float *)wq->host_ptr; L->wk = (const float *)wk->host_ptr;
        L->wv = (const float *)wv->host_ptr; L->wo = (const float *)wo->host_ptr;
        L->wg = (const float *)wg->host_ptr; L->wu = (const float *)wu->host_ptr; L->wd = (const float *)wd->host_ptr;
        L->k_pool = (float *)kp->host_ptr; L->v_pool = (float *)vp->host_ptr;
        L->num_blocks = kp->kv_meta.num_blocks;
        if (L->num_blocks < min_blocks) min_blocks = L->num_blocks;
    }

    const int32_t *m = (const int32_t *)meta_s->host_ptr;
    sp->toks = m; sp->poss = m + M; sp->slots = m + 2 * M; sp->bt = m + 4 * M;
    int64_t pos0 = (int64_t)sp->poss[0];
    if (pos0 < 0 || pos0 > n_pos - M || pos0 + M > INT32_MAX || (pos0 + M - 1) / bs >= width) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_LLAMA_VERIFY_F32 position out of range");
    }
    for (int64_t r = 0; r < M; ++r) {
        int64_t pos = (int64_t)sp->poss[r];
        if (sp->toks[r] < 0 || sp->toks[r] >= v || pos != pos0 + r ||
            sp->slots[2 * r] != sp->bt[pos / bs] || sp->slots[2 * r + 1] != (int32_t)(pos % bs)) {
            free(sp);
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_LLAMA_VERIFY_F32 token/slot mismatch");
        }
    }
    if (!rt_lv_check_writable_bt(sp->bt, bs, pos0, pos0 + M, min_blocks)) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_LLAMA_VERIFY_F32 block out of bounds or aliased");
    }

    rt_pool_init(&st->pool);
    double proj_work = (double)M * (double)d * (double)ff;
    int nt = proj_work < 524288.0 ? 1 : (st->pool.nthreads > 1 ? st->pool.nthreads : 1);
    if (nt > RT_POOL_MAX_THREADS) nt = RT_POOL_MAX_THREADS;

    size_t t1 = 0, t2 = 0, sz_md = 0, sz_mk = 0, sz_mf = 0, sz_lg = 0, sz_as = 0, sz_af = 0, tot = 0;
    bool ws_ok = rt_lv_mul_sz((size_t)M, (size_t)d, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_md) &&
                 rt_lv_mul_sz((size_t)M, (size_t)kw, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_mk) &&
                 rt_lv_mul_sz((size_t)M, (size_t)ff, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_mf) &&
                 rt_lv_mul_sz((size_t)M, (size_t)v, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_lg) &&
                 (hd <= 256 || (rt_lv_mul_sz((size_t)nt, (size_t)hd, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_as))) &&
                 (hd <= 128 || (rt_lv_mul_sz((size_t)nt, (size_t)hd, &t1) && rt_lv_mul_sz(t1, 8u, &t2) && rt_lv_align64_sz(t2, &sz_af))) &&
                 rt_lv_mul_sz(5u, sz_md, &tot) && rt_lv_mul_sz(2u, sz_mk, &t1) && rt_lv_add_sz(tot, t1, &tot) &&
                 rt_lv_add_sz(tot, sz_mf, &tot) && rt_lv_add_sz(tot, sz_lg, &tot) &&
                 rt_lv_add_sz(tot, sz_as, &tot) && rt_lv_add_sz(tot, sz_af, &tot) &&
                 tot > 0 && tot <= RT_MAX_SLOT_BYTES;
    if (!ws_ok) {
        free(sp);
        return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "CPU_LLAMA_VERIFY_F32 workspace overflow");
    }

    int out_slot = rt_alloc_slot_ex(st, DT_F32, 2 * M, false, out_h, errbuf, errsz);
    if (out_slot < 0) { free(sp); return rt_op_err(errcode, NULL, 0, "OOM", ""); }

    void *ws = NULL;
    if (posix_memalign(&ws, 64, tot) != 0 || !ws) {
        rt_free_slot_idx(st, out_slot); *out_h = 0; free(sp);
        return rt_op_err(errcode, errbuf, errsz, "OOM", "CPU_LLAMA_VERIFY_F32 workspace");
    }
    uint8_t *p = (uint8_t *)ws;
    RtLvCtx ctx;
    memset(&ctx, 0, sizeof(ctx));
    ctx.sp = sp;
    ctx.x = (float *)(void *)p; p += sz_md;
    ctx.h = (float *)(void *)p; p += sz_md;
    ctx.r = (float *)(void *)p; p += sz_md;
    ctx.q = (float *)(void *)p; p += sz_md;
    ctx.att = (float *)(void *)p; p += sz_md;
    ctx.k = (float *)(void *)p; p += sz_mk;
    ctx.v = (float *)(void *)p; p += sz_mk;
    ctx.mlp = (float *)(void *)p; p += sz_mf;
    ctx.logits = (float *)(void *)p; p += sz_lg;
    if (sz_as) { ctx.attn_scratch = (float *)(void *)p; p += sz_as; }
    if (sz_af) { ctx.attn_scratch_f64 = (double *)(void *)p; p += sz_af; }
    atomic_init(&ctx.bar.arrived, 0);
    atomic_init(&ctx.bar.gen, 0u);
    atomic_init(&ctx.bar.waiters, 0u);

    rt_pool_run(&st->pool, nt, rt_lv_worker, &ctx);

    float *out = (float *)st->slots[out_slot].host_ptr;
    for (int64_t r = 0; r < M; ++r) {
        float bv = -FLT_MAX, lsum = 0.0f;
        int64_t bi = -1;
        bool bad = false;
        rt_qd_exact_f32_probe(ctx.logits + r * v, v, &bv, &bi, &lsum, &bad);
        if (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) {
            out[2 * r] = NAN;
            out[2 * r + 1] = NAN;
        } else {
            out[2 * r] = -(float)bi;
            out[2 * r + 1] = lsum;
        }
    }
    free(ws);
    free(sp);
    return true;
}

/* ---- In-daemon single-RPC speculative decoding loop (CPU_LLAMA_SPEC_RUN) ---------------------- */

typedef struct {
    const float *norm1_w, *norm2_w;
    const uint8_t *qw_q, *qw_k, *qw_v, *qw_o, *qw_g, *qw_u, *qw_d;
    const void *sc_q, *sc_k, *sc_v, *sc_o, *sc_g, *sc_u, *sc_d;
    const uint8_t *wp_q, *wp_k, *wp_v, *wp_o, *wp_g, *wp_u, *wp_d; /* optional CPU_WPACK q4_g32 packs */
    float *k_pool, *v_pool;
    int64_t num_blocks;
} RtLsDraftLayer;

typedef struct {
    int n_layers, mode; /* 1 = ggml_q8_0, 2 = ggml_q4_0, 3 = q4_g32 */
    bool has_wpq4;      /* true when mode == 3 and every layer has resident CPU_WPACK q4_g32 packs */
    int64_t d, ff, nh, nk, hd, kw, v, n_pos, width, bs;
    float invd, eps, attn_scale;
    const float *emb, *final_norm_w;
    int lm_kind; /* 0 = fp32, 1 = q8_0, 2 = f16 */
    const float *lm_fp, *lm_sc;
    const uint8_t *lm_qw;
    const uint16_t *lm_f16;
    const double *cos_tab, *sin_tab;
    const int32_t *bt;
    RtLsDraftLayer layers[RT_LV_MAX_LAYERS];
} RtLsDraftSpec;

typedef struct {
    const RtLsDraftSpec *ds;
    RtQdTier tier;
    int64_t tok, pos;
    float *x, *h, *r, *q, *k, *v, *att, *mlp, *u_buf;
    int8_t *qa_d, *qa_ff;
    float *da_d, *da_ff;
    int32_t *corr_d, *corr_ff;
    float *attn_scratch;
    double *attn_scratch_f64;
    float best_val[RT_POOL_MAX_THREADS];
    int64_t best_idx[RT_POOL_MAX_THREADS];
    double sum[RT_POOL_MAX_THREADS];
    bool nonfinite[RT_POOL_MAX_THREADS];
    bool bad;
    bool skip_lm;
    bool q4_vnni_d;
    bool q4_vnni_ff;
    uint8_t az_d[64], az_ff[64];
    uint8_t q4_row_ok_d[64], q4_row_ok_ff_v[64];
    uint8_t a_safe_d[64], a_safe_ff[64];
    float sc_d[64], sc_ff[64];
    double al1_d[64], al1_ff[64];
    int64_t asum_d[64], asum_ff[64];
    RtLvBar bar;
    _Alignas(64) _Atomic int64_t dyn_qkv, dyn_o, dyn_mlp, dyn_down, dyn_lm;
    _Alignas(64) _Atomic bool q_bad, q_bad_attn, q_bad_norm2, q_bad_mlp;
    _Alignas(64) _Atomic uint8_t q4_row_ok_ff[64];
} RtLsDraftCtx;

#if defined(__AVX512F__)
/* Cold cancellation-exact Shewchuk FP64-expansion recompute for one unpacked q4_g32 column. */
static __attribute__((noinline, cold)) float rt_ls_q4g32_dot_f64(
    const float *a, const uint8_t *w, const float *s, int64_t ng) {
    return rt_q4_dot_exact_f32(a, w, s, ng, 32);
}

/* Computes dst[0..nc-1] = silu(g[j]) * u[j] for q4_g32. Fast path checks |g|,|u| <= 2^60 in one
 * integer compare per 16 neurons (guaranteeing |silu(g)*u| <= 2^120 < FLT_MAX); any > 2^60 neuron
 * is recomputed via exact Shewchuk expansion before SwiGLU so arbitrary cancellation residuals cannot trap. */
static inline void rt_ls_swiglu_q4_row(const float *a_f32, const uint8_t *qw_g, const float *sc_g,
                                       const uint8_t *qw_u, const float *sc_u,
                                       const float *gbuf, const float *ubuf, float *dst,
                                       int64_t d, int64_t nc) {
    const int64_t ng = d / 32, hk = d / 2;
    const __m512i vabs = _mm512_set1_epi32(0x7FFFFFFF);
    const __m512i vmax = _mm512_set1_epi32(0x5D800000); /* 2^60 */
    int64_t j = 0;
    for (; j + 16 <= nc; j += 16) {
        __m512 vg = _mm512_loadu_ps(gbuf + j), vu = _mm512_loadu_ps(ubuf + j);
        __m512i mg = _mm512_and_si512(_mm512_castps_si512(vg), vabs);
        __m512i mu = _mm512_and_si512(_mm512_castps_si512(vu), vabs);
        __mmask16 big = _mm512_cmpgt_epu32_mask(mg, vmax) | _mm512_cmpgt_epu32_mask(mu, vmax);
        if (__builtin_expect(big == 0, 1)) {
            _mm512_storeu_ps(dst + j, _mm512_mul_ps(rt_avx512_silu_ps(vg), vu));
        } else {
            for (int64_t l = 0; l < 16; ++l) {
                float gv = gbuf[j + l], uv = ubuf[j + l];
                if ((big & (1u << (unsigned)l)) != 0u) {
                    gv = rt_ls_q4g32_dot_f64(a_f32, qw_g + (j + l) * hk, sc_g + (j + l) * ng, ng);
                    uv = rt_ls_q4g32_dot_f64(a_f32, qw_u + (j + l) * hk, sc_u + (j + l) * ng, ng);
                }
                dst[j + l] = rt_silu_f32(gv) * uv;
            }
        }
    }
    for (; j < nc; ++j) {
        float gv = gbuf[j], uv = ubuf[j];
        uint32_t ug, uu;
        memcpy(&ug, &gv, 4); memcpy(&uu, &uv, 4);
        if (__builtin_expect((ug & 0x7FFFFFFFu) > 0x5D800000u || (uu & 0x7FFFFFFFu) > 0x5D800000u, 0)) {
            gv = rt_ls_q4g32_dot_f64(a_f32, qw_g + j * hk, sc_g + j * ng, ng);
            uv = rt_ls_q4g32_dot_f64(a_f32, qw_u + j * hk, sc_u + j * ng, ng);
        }
        dst[j] = rt_silu_f32(gv) * uv;
    }
}
#endif

/* Quantized M=1 projection slice helper for CPU_LLAMA_SPEC_RUN draft worker (q4_g32 / ggml_q8_0 / ggml_q4_0). */
static inline void rt_ls_proj_pair(RtQdTier tier, int mode, const float *in_f32, const int8_t *qa,
                                   const float *da, const int32_t *corr, const uint8_t *qw, const void *sc,
                                   int64_t n, int64_t k, int64_t u, float *out32, bool pf_next) {
    int64_t c0 = u * 32, nc = n - c0 < 32 ? n - c0 : 32;
    if (mode == 3) {
#if defined(__AVX512F__)
        const int64_t ng = k / 32, hk = k / 2;
        const uint8_t *qw_c0 = qw + c0 * hk;
        const float *sc_c0 = (const float *)sc + c0 * ng;
        double a_l1 = 0.0;
        if (__builtin_expect(!rt_q4_a_row_safe_l1(in_f32, k, &a_l1), 0)) {
            for (int64_t j = 0; j < nc; ++j)
                out32[j] = rt_ls_q4g32_dot_f64(in_f32, qw_c0 + j * hk, sc_c0 + j * ng, ng);
            return;
        }
        float tile_smax = 0.0f;
        const double gamma = rt_q4_cancel_gamma(ng, 32);
        if (__builtin_expect(!rt_q4_scales_safe_max(sc_c0, nc * ng, &tile_smax), 0)) {
            for (int64_t j = 0; j < nc; ++j) {
                float col_smax = 0.0f;
                out32[j] = rt_q4_scales_safe_max(sc_c0 + j * ng, ng, &col_smax)
                    ? rt_q4_finish_cancel_f32(rt_q4_dot_canon_avx512(in_f32, qw_c0 + j * hk, sc_c0 + j * ng, ng, 32),
                                              rt_q4_cancel_thresh_bits_up(a_l1, col_smax, gamma), a_l1,
                                              in_f32, qw_c0 + j * hk, sc_c0 + j * ng, ng, 32, gamma)
                    : rt_ls_q4g32_dot_f64(in_f32, qw_c0 + j * hk, sc_c0 + j * ng, ng);
            }
            return;
        }
        RtQgemmTask qt;
        memset(&qt, 0, sizeof(qt));
        qt.a = in_f32; qt.qw = qw_c0; qt.sw = sc_c0;
        qt.out = out32; qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
        qt.m = 1; qt.n = nc; qt.k = k; qt.a_k_stride = k; qt.group_size = 32;
        qt.q4_a_row_al1 = &a_l1;
        rt_qgemm_q4_g32_m1_avx512_ex(&qt, 0, nc, tile_smax);
#else
        (void)in_f32; (void)qw; (void)sc; (void)out32; (void)nc; (void)k;
#endif
        return;
    }
    RtQdFmt f = mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
    int64_t nb = k / RT_QD_QK;
#if RT_QD_HAVE_VNNI512
    if (tier == RT_QD_TIER_VNNI512) {
        const int64_t pb = rt_qd_panel_block_bytes(f);
        rt_qd_gemv2_vnni_ex(f, qa, da, corr, qw + u * nb * 2 * pb, (const uint16_t *)sc + u * nb * 2 * RT_QD_NR,
                            nb, out32, pf_next);
        return;
    }
#endif
    (void)pf_next;
    rt_qd_tile(tier, f, qa, k, da, corr, qw, (const uint16_t *)sc, nb, 2 * u, 1, out32);
}

/* Quantizes a 32-element f32 block for ggml draft mode (no-op for q4_g32). */
static inline bool rt_ls_rmsnorm_prep(int mode, const float *x, const float *w, float *h, int64_t d,
                                      float invd, float eps, int8_t *qa, float *da, int32_t *corr, RtQdTier tier) {
    rt_lv_rmsnorm_row(x, w, h, d, invd, eps);
    if (mode == 3) return true;
    return rt_qd_quant_row(h, d / RT_QD_QK, mode == 1 ? 128 : 8, qa, da, corr, tier);
}

#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
/* Quantizes f32 activation a[0..k-1] (k % 32 == 0) into pre-split even/odd int8 groups for
 * AVX-512 VNNI Q4_G32 draft projections (4 groups = 128 MACs per single vpdpbusd pair).
 * Returns false on non-finite activations so the caller falls back to the FP32 presplit path. */
static inline bool rt_ls_q4g32_quant_a_vnni(const float *a, int64_t k,
                                            int8_t *qa_e, int8_t *qa_o, float *da, int32_t *gsum8) {
    const int64_t ng = k / 32;
    if (__builtin_expect(ng > 65536, 0)) return false;
    const __m512i pe = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    const __m512i po = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31);
    const __m512i vabs_i = _mm512_set1_epi32(0x7FFFFFFF);
    const __m512i vneg127 = _mm512_set1_epi32(-127), vpos127 = _mm512_set1_epi32(127);
    for (int64_t g = 0; g < ng; ++g) {
        __m512 a0 = _mm512_loadu_ps(a + g * 32), a1 = _mm512_loadu_ps(a + g * 32 + 16);
        __m512i mi0 = _mm512_and_si512(_mm512_castps_si512(a0), vabs_i);
        __m512i mi1 = _mm512_and_si512(_mm512_castps_si512(a1), vabs_i);
        /* Pure-integer unsigned max: catches NaN/Inf (>= 0x7F800000) and subnormals (< 0x00800000)
         * identically under MXCSR DAZ/FTZ without ever flushing subnormal groups to zero. */
        uint32_t amax_u = _mm512_reduce_max_epu32(_mm512_max_epu32(mi0, mi1));
        if (__builtin_expect(amax_u >= 0x7F800000u, 0))
            return false;
        if (amax_u == 0u) {
            da[g] = 0.0f;
            gsum8[g] = 0;
            _mm_storeu_si128((__m128i *)(void *)(qa_e + g * 16), _mm_setzero_si128());
            _mm_storeu_si128((__m128i *)(void *)(qa_o + g * 16), _mm_setzero_si128());
            continue;
        }
        /* Reject out-of-window amax so da[g] stays in [2^-48, 2^48] and VNNI scale products cannot trap. */
        if (__builtin_expect(amax_u < 0x2B000000u || amax_u > 0x5A800000u, 0))
            return false;
        float amax;
        memcpy(&amax, &amax_u, sizeof(amax));
        const __m128 v127 = _mm_set_ss(127.0f), vamax = _mm_set_ss(amax);
        float inv = _mm_cvtss_f32(_mm_div_round_ss(v127, vamax, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
        da[g] = _mm_cvtss_f32(_mm_mul_round_ss(vamax, _mm_set_ss(0x1.020408p-7f),
                                               _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC));
        if (__builtin_expect(!rt_wpq4_scale_f32_safe(da[g]), 0))
            return false;
        __m512 vinv = _mm512_set1_ps(inv);
        __m512 ae = _mm512_permutex2var_ps(a0, pe, a1);
        __m512 ao = _mm512_permutex2var_ps(a0, po, a1);
        __m512 se = _mm512_mul_round_ps(ae, vinv, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        __m512 so = _mm512_mul_round_ps(ao, vinv, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        __m512i qe = _mm512_cvt_roundps_epi32(se, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        __m512i qo = _mm512_cvt_roundps_epi32(so, _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
        qe = _mm512_min_epi32(_mm512_max_epi32(qe, vneg127), vpos127);
        qo = _mm512_min_epi32(_mm512_max_epi32(qo, vneg127), vpos127);
        gsum8[g] = 8 * _mm512_reduce_add_epi32(_mm512_add_epi32(qe, qo));
        _mm_storeu_si128((__m128i *)(void *)(qa_e + g * 16), _mm512_cvtsepi32_epi8(qe));
        _mm_storeu_si128((__m128i *)(void *)(qa_o + g * 16), _mm512_cvtsepi32_epi8(qo));
    }
    return true;
}

/* Branchlessly loads 4 weight scales, zeroing any out-of-window lane (!= 0 and outside [2^-48, 2^48])
 * via pure integer ops (zero FP exceptions) and ORing bad-lane bits into *b_any.
 * Masks in integer domain before casting back to float so LLVM cannot speculate a downstream fmul. */
static inline __m128 rt_ls_scale4_load_safe(const float *sp, __mmask8 *b_any) {
    __m128i vi_raw = _mm_loadu_si128((const __m128i *)(const void *)sp);
#if defined(__AVX512VL__)
    __m128i vi = _mm_and_si128(vi_raw, _mm_set1_epi32(0x7FFFFFFF));
    __mmask8 nz = _mm_cmpneq_epi32_mask(vi, _mm_setzero_si128());
    __mmask8 bad = _mm_mask_cmpgt_epu32_mask(nz, _mm_sub_epi32(vi, _mm_set1_epi32(0x27800000)),
                                             _mm_set1_epi32(0x30000000));
    *b_any = (__mmask8)(*b_any | bad);
    return _mm_castsi128_ps(_mm_maskz_mov_epi32((__mmask8)(~bad), vi_raw));
#else
    __m512i v5 = _mm512_castsi128_si512(vi_raw);
    __m512i vi = _mm512_and_si512(v5, _mm512_set1_epi32(0x7FFFFFFF));
    __mmask16 nz = (__mmask16)(_mm512_cmpneq_epi32_mask(vi, _mm512_setzero_si512()) & 0xFu);
    __mmask16 bad = _mm512_mask_cmpgt_epu32_mask(nz, _mm512_sub_epi32(vi, _mm512_set1_epi32(0x27800000)),
                                                 _mm512_set1_epi32(0x30000000));
    *b_any = (__mmask8)(*b_any | (bad & 0xFu));
    return _mm_castsi128_ps(_mm512_castsi512_si128(_mm512_maskz_mov_epi32((__mmask16)((~bad) & 0xFu), v5)));
#endif
}

/* AVX-512 VNNI Q4_G32 x Q8 M=1 draft projection over [c0, c1) for k % 128 == 0.
 * Processes 4 groups (128 weights = 64 bytes) per single 512-bit load and 2x vpdpbusd,
 * hoisting activations/biases into registers across all output rows for k == 128.
 * Packs all 4 columns' weight scales into one 512-bit vector per iteration for a single
 * branchless integer range check + integer-domain zeroing (_mm512_maskz_mov_epi32) before
 * _mm512_mul_ps (zero pre-scan pass, prevents compiler speculation of unmasked FP multiply). */
static inline void rt_ls_q4g32_vnni(const float *a_f32, const int8_t *qa_e, const int8_t *qa_o,
                                    const float *da, const int32_t *gsum8, const uint8_t *qw,
                                    const float *sw, float *out, int64_t k, int64_t c0, int64_t c1) {
    const int64_t ng = k / 32, hk = k / 2;
    if (__builtin_expect(ng > 65536 || !rt_q4_scales_safe(da, ng), 0)) {
        for (int64_t n = c0; n < c1; ++n)
            out[n] = rt_ls_q4g32_dot_f64(a_f32, qw + n * hk, sw + n * ng, ng);
        return;
    }
    const __m512i m0f = _mm512_set1_epi8(0x0F);
    const __m512i p4_0 = _mm512_setr_epi32(0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3);
    const __m512i p4_1 = _mm512_setr_epi32(4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7);
    const __m512i p4_2 = _mm512_setr_epi32(8, 8, 8, 8, 9, 9, 9, 9, 10, 10, 10, 10, 11, 11, 11, 11);
    const __m512i p4_3 = _mm512_setr_epi32(12, 12, 12, 12, 13, 13, 13, 13, 14, 14, 14, 14, 15, 15, 15, 15);
    const __m512i vabs = _mm512_set1_epi32(0x7FFFFFFF);
    const __m512i vlo = _mm512_set1_epi32(0x27800000);
    const __m512i vspan = _mm512_set1_epi32(0x30000000);
    const __m512i iz = _mm512_setzero_si512();
    int64_t n = c0;
    if (ng == 4) {
        /* k == 128 fast path: keep all quantized activations & biases hot in 4 ZMMs across all N rows! */
        const __m512i ae = _mm512_loadu_si512((const void *)qa_e);
        const __m512i ao = _mm512_loadu_si512((const void *)qa_o);
        const __m512i vb = _mm512_setr_epi32(-gsum8[0], 0, 0, 0, -gsum8[1], 0, 0, 0,
                                             -gsum8[2], 0, 0, 0, -gsum8[3], 0, 0, 0);
        const __m128 vda = _mm_loadu_ps(da);
        const __m512 vda4 = _mm512_broadcast_f32x4(vda);
        for (; n + 4 <= c1; n += 4) {
            const uint8_t *w0 = qw + n * 64;
            const float *s0 = sw + n * 4;
            __m512i vs4_i = _mm512_loadu_si512((const void *)s0);
            __m512i vi = _mm512_and_si512(vs4_i, vabs);
            __mmask16 bad = _mm512_mask_cmpgt_epu32_mask(_mm512_cmpneq_epi32_mask(vi, iz),
                                                         _mm512_sub_epi32(vi, vlo), vspan);
            __m512 sd4 = _mm512_mul_ps(_mm512_castsi512_ps(_mm512_maskz_mov_epi32((__mmask16)(~bad), vs4_i)), vda4);
            __m512i b0 = _mm512_loadu_si512((const void *)(w0));
            __m512i b1 = _mm512_loadu_si512((const void *)(w0 + 64));
            __m512i b2 = _mm512_loadu_si512((const void *)(w0 + 128));
            __m512i b3 = _mm512_loadu_si512((const void *)(w0 + 192));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512i d1 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b1, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b1, 4), m0f), ao);
            __m512i d2 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b2, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b2, 4), m0f), ao);
            __m512i d3 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b3, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b3, 4), m0f), ao);
            __m512 acc0 = _mm512_mul_ps(_mm512_cvtepi32_ps(d0), _mm512_permutexvar_ps(p4_0, sd4));
            __m512 acc1 = _mm512_mul_ps(_mm512_cvtepi32_ps(d1), _mm512_permutexvar_ps(p4_1, sd4));
            __m512 acc2 = _mm512_mul_ps(_mm512_cvtepi32_ps(d2), _mm512_permutexvar_ps(p4_2, sd4));
            __m512 acc3 = _mm512_mul_ps(_mm512_cvtepi32_ps(d3), _mm512_permutexvar_ps(p4_3, sd4));
            rt_avx512_hsum4_store_ps(acc0, acc1, acc2, acc3, out + n);
            uint32_t ob[4];
            memcpy(ob, out + n, sizeof(ob));
            uint32_t big = ((ob[0] & 0x7FFFFFFFu) >= 0x5D800000u ? 1u : 0u)
                         | ((ob[1] & 0x7FFFFFFFu) >= 0x5D800000u ? 2u : 0u)
                         | ((ob[2] & 0x7FFFFFFFu) >= 0x5D800000u ? 4u : 0u)
                         | ((ob[3] & 0x7FFFFFFFu) >= 0x5D800000u ? 8u : 0u);
            if (__builtin_expect(bad != 0 || big != 0u, 0)) {
                if ((bad & 0x000Fu) || (big & 1u)) out[n + 0] = rt_ls_q4g32_dot_f64(a_f32, w0 + 0, s0 + 0, 4);
                if ((bad & 0x00F0u) || (big & 2u)) out[n + 1] = rt_ls_q4g32_dot_f64(a_f32, w0 + 64, s0 + 4, 4);
                if ((bad & 0x0F00u) || (big & 4u)) out[n + 2] = rt_ls_q4g32_dot_f64(a_f32, w0 + 128, s0 + 8, 4);
                if ((bad & 0xF000u) || (big & 8u)) out[n + 3] = rt_ls_q4g32_dot_f64(a_f32, w0 + 192, s0 + 12, 4);
            }
        }
        for (; n < c1; ++n) {
            __mmask8 b0_bad = 0;
            __m128 vs0 = rt_ls_scale4_load_safe(sw + n * 4, &b0_bad);
            if (__builtin_expect(b0_bad != 0, 0)) {
                out[n] = rt_ls_q4g32_dot_f64(a_f32, qw + n * 64, sw + n * 4, 4);
                continue;
            }
            __m512i b0 = _mm512_loadu_si512((const void *)(qw + n * 64));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512 sc0 = _mm512_permutexvar_ps(p4_0, _mm512_castps128_ps512(_mm_mul_ps(vs0, vda)));
            float v = rt_avx512_hsum_ps(_mm512_mul_ps(_mm512_cvtepi32_ps(d0), sc0));
            uint32_t vu;
            memcpy(&vu, &v, sizeof(vu));
            out[n] = __builtin_expect((vu & 0x7FFFFFFFu) >= 0x5D800000u, 0)
                ? rt_ls_q4g32_dot_f64(a_f32, qw + n * 64, sw + n * 4, 4) : v;
        }
        return;
    }
    const __m512 vz = _mm512_setzero_ps();
    for (; n + 4 <= c1; n += 4) {
        const uint8_t *w0 = qw + n * hk, *w1 = w0 + hk, *w2 = w1 + hk, *w3 = w2 + hk;
        const float *s0 = sw + n * ng, *s1 = s0 + ng, *s2 = s1 + ng, *s3 = s2 + ng;
        __m512 acc0 = vz, acc1 = vz, acc2 = vz, acc3 = vz;
        __mmask16 bad_any = 0;
        for (int64_t g = 0; g + 4 <= ng; g += 4) {
            if ((g & 15) == 0 && g + 20 <= ng) {
                int64_t pf = (g + 16) * 16;
                _mm_prefetch((const char *)(w0 + pf), _MM_HINT_T0);
                _mm_prefetch((const char *)(w1 + pf), _MM_HINT_T0);
                _mm_prefetch((const char *)(w2 + pf), _MM_HINT_T0);
                _mm_prefetch((const char *)(w3 + pf), _MM_HINT_T0);
            }
            __m512i ae = _mm512_loadu_si512((const void *)(qa_e + g * 16));
            __m512i ao = _mm512_loadu_si512((const void *)(qa_o + g * 16));
            __m512i vb = _mm512_setr_epi32(-gsum8[g], 0, 0, 0, -gsum8[g + 1], 0, 0, 0,
                                           -gsum8[g + 2], 0, 0, 0, -gsum8[g + 3], 0, 0, 0);
            __m512 vda4 = _mm512_broadcast_f32x4(_mm_loadu_ps(da + g));
            __m512i vs4_i = _mm512_inserti32x4(
                _mm512_inserti32x4(
                    _mm512_inserti32x4(_mm512_castsi128_si512(_mm_loadu_si128((const __m128i *)(const void *)(s0 + g))),
                                       _mm_loadu_si128((const __m128i *)(const void *)(s1 + g)), 1),
                    _mm_loadu_si128((const __m128i *)(const void *)(s2 + g)), 2),
                _mm_loadu_si128((const __m128i *)(const void *)(s3 + g)), 3);
            __m512i vi = _mm512_and_si512(vs4_i, vabs);
            __mmask16 bad = _mm512_mask_cmpgt_epu32_mask(_mm512_cmpneq_epi32_mask(vi, iz),
                                                         _mm512_sub_epi32(vi, vlo), vspan);
            bad_any = (__mmask16)(bad_any | bad);
            __m512 sd4 = _mm512_mul_ps(_mm512_castsi512_ps(_mm512_maskz_mov_epi32((__mmask16)(~bad), vs4_i)), vda4);

            __m512i b0 = _mm512_loadu_si512((const void *)(w0 + g * 16));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            acc0 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d0), _mm512_permutexvar_ps(p4_0, sd4), acc0);

            __m512i b1 = _mm512_loadu_si512((const void *)(w1 + g * 16));
            __m512i d1 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b1, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b1, 4), m0f), ao);
            acc1 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d1), _mm512_permutexvar_ps(p4_1, sd4), acc1);

            __m512i b2 = _mm512_loadu_si512((const void *)(w2 + g * 16));
            __m512i d2 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b2, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b2, 4), m0f), ao);
            acc2 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d2), _mm512_permutexvar_ps(p4_2, sd4), acc2);

            __m512i b3 = _mm512_loadu_si512((const void *)(w3 + g * 16));
            __m512i d3 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b3, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b3, 4), m0f), ao);
            acc3 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d3), _mm512_permutexvar_ps(p4_3, sd4), acc3);
        }
        rt_avx512_hsum4_store_ps(acc0, acc1, acc2, acc3, out + n);
        uint32_t ob[4];
        memcpy(ob, out + n, sizeof(ob));
        uint32_t big = ((ob[0] & 0x7FFFFFFFu) >= 0x5D800000u ? 1u : 0u)
                     | ((ob[1] & 0x7FFFFFFFu) >= 0x5D800000u ? 2u : 0u)
                     | ((ob[2] & 0x7FFFFFFFu) >= 0x5D800000u ? 4u : 0u)
                     | ((ob[3] & 0x7FFFFFFFu) >= 0x5D800000u ? 8u : 0u);
        if (__builtin_expect(bad_any != 0 || big != 0u, 0)) {
            if ((bad_any & 0x000Fu) || (big & 1u)) out[n + 0] = rt_ls_q4g32_dot_f64(a_f32, w0, s0, ng);
            if ((bad_any & 0x00F0u) || (big & 2u)) out[n + 1] = rt_ls_q4g32_dot_f64(a_f32, w1, s1, ng);
            if ((bad_any & 0x0F00u) || (big & 4u)) out[n + 2] = rt_ls_q4g32_dot_f64(a_f32, w2, s2, ng);
            if ((bad_any & 0xF000u) || (big & 8u)) out[n + 3] = rt_ls_q4g32_dot_f64(a_f32, w3, s3, ng);
        }
    }
    for (; n < c1; ++n) {
        const uint8_t *w0 = qw + n * hk;
        const float *s0 = sw + n * ng;
        __m512 acc0 = vz;
        __mmask8 b0_any = 0;
        for (int64_t g = 0; g + 4 <= ng; g += 4) {
            __m512i ae = _mm512_loadu_si512((const void *)(qa_e + g * 16));
            __m512i ao = _mm512_loadu_si512((const void *)(qa_o + g * 16));
            __m512i vb = _mm512_setr_epi32(-gsum8[g], 0, 0, 0, -gsum8[g + 1], 0, 0, 0,
                                           -gsum8[g + 2], 0, 0, 0, -gsum8[g + 3], 0, 0, 0);
            __m128 vs0 = rt_ls_scale4_load_safe(s0 + g, &b0_any);
            __m512i b0 = _mm512_loadu_si512((const void *)(w0 + g * 16));
            __m512i d0 = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, _mm512_and_si512(b0, m0f), ae),
                                             _mm512_and_si512(_mm512_srli_epi16(b0, 4), m0f), ao);
            __m512 sc0 = _mm512_permutexvar_ps(p4_0, _mm512_castps128_ps512(_mm_mul_ps(vs0, _mm_loadu_ps(da + g))));
            acc0 = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d0), sc0, acc0);
        }
        float v = rt_avx512_hsum_ps(acc0);
        uint32_t vu;
        memcpy(&vu, &v, sizeof(vu));
        out[n] = __builtin_expect(b0_any != 0 || (vu & 0x7FFFFFFFu) >= 0x5D800000u, 0)
            ? rt_ls_q4g32_dot_f64(a_f32, w0, s0, ng) : v;
    }
}

/* Pre-quantized M-row VNNI Q4_G32 projection over output columns [c0, c1) with output row stride ldc. */
static inline void rt_ls_q4g32_vnni_m_preq_range(const float *a_f32, const int8_t *qe, const int8_t *qo,
                                                 const float *da, const int32_t *gs, const uint8_t *qw,
                                                 const float *sw, float *out, int64_t ldc, int64_t M,
                                                 int64_t K, int64_t c0, int64_t c1) {
    const int64_t ng = K / 32, hk = K / 2;
    if (__builtin_expect(ng > 65536, 0)) {
        for (int64_t r = 0; r < M; ++r)
            for (int64_t n = c0; n < c1; ++n)
                out[r * ldc + n] = rt_ls_q4g32_dot_f64(a_f32 + r * K, qw + n * hk, sw + n * ng, ng);
        return;
    }
    uint32_t da_bad_mask = 0u;
    for (int64_t r = 0; r < M; ++r)
        if (__builtin_expect(!rt_q4_scales_safe(da + r * ng, ng), 0)) da_bad_mask |= (1u << (unsigned)r);
    if (__builtin_expect(da_bad_mask == ((1u << (unsigned)M) - 1u), 0)) {
        for (int64_t r = 0; r < M; ++r)
            for (int64_t n = c0; n < c1; ++n)
                out[r * ldc + n] = rt_ls_q4g32_dot_f64(a_f32 + r * K, qw + n * hk, sw + n * ng, ng);
        return;
    }
    const __m512 vz = _mm512_setzero_ps();
    const __m512i m0f = _mm512_set1_epi8(0x0F);
    const __m512i p4 = _mm512_setr_epi32(0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3);
    for (int64_t n = c0; n < c1; ++n) {
        const uint8_t *w0 = qw + n * hk;
        const float *s0 = sw + n * ng;
        __m512 acc[16];
        for (int64_t r = 0; r < M; ++r) acc[r] = vz;
        __mmask8 col_bad = 0;
        for (int64_t g = 0; g + 4 <= ng; g += 4) {
            if ((g & 15) == 0 && g + 20 <= ng)
                _mm_prefetch((const char *)(w0 + (g + 16) * 16), _MM_HINT_T0);
            __m512i wb = _mm512_loadu_si512((const void *)(w0 + g * 16));
            __m512i lo = _mm512_and_si512(wb, m0f);
            __m512i hi = _mm512_and_si512(_mm512_srli_epi16(wb, 4), m0f);
            __m128 vs = rt_ls_scale4_load_safe(s0 + g, &col_bad);
            if (__builtin_expect(da_bad_mask == 0u, 1)) {
                for (int64_t r = 0; r < M; ++r) {
                    const int32_t *gr = gs + r * ng + g;
                    __m512i vb = _mm512_setr_epi32(-gr[0], 0, 0, 0, -gr[1], 0, 0, 0,
                                                   -gr[2], 0, 0, 0, -gr[3], 0, 0, 0);
                    __m512i ae = _mm512_loadu_si512((const void *)(qe + r * hk + g * 16));
                    __m512i ao = _mm512_loadu_si512((const void *)(qo + r * hk + g * 16));
                    __m512i d = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, lo, ae), hi, ao);
                    __m512 sc = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(vs, _mm_loadu_ps(da + r * ng + g))));
                    acc[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d), sc, acc[r]);
                }
            } else {
                for (int64_t r = 0; r < M; ++r) {
                    if ((da_bad_mask & (1u << (unsigned)r)) != 0u) continue;
                    const int32_t *gr = gs + r * ng + g;
                    __m512i vb = _mm512_setr_epi32(-gr[0], 0, 0, 0, -gr[1], 0, 0, 0,
                                                   -gr[2], 0, 0, 0, -gr[3], 0, 0, 0);
                    __m512i ae = _mm512_loadu_si512((const void *)(qe + r * hk + g * 16));
                    __m512i ao = _mm512_loadu_si512((const void *)(qo + r * hk + g * 16));
                    __m512i d = _mm512_dpbusd_epi32(_mm512_dpbusd_epi32(vb, lo, ae), hi, ao);
                    __m512 sc = _mm512_permutexvar_ps(p4, _mm512_castps128_ps512(_mm_mul_ps(vs, _mm_loadu_ps(da + r * ng + g))));
                    acc[r] = _mm512_fmadd_ps(_mm512_cvtepi32_ps(d), sc, acc[r]);
                }
            }
        }
        int64_t r = 0;
        for (; r + 4 <= M; r += 4) {
            float tmp4[4];
            rt_avx512_hsum4_store_ps(acc[r], acc[r + 1], acc[r + 2], acc[r + 3], tmp4);
            out[(r + 0) * ldc + n] = tmp4[0]; out[(r + 1) * ldc + n] = tmp4[1];
            out[(r + 2) * ldc + n] = tmp4[2]; out[(r + 3) * ldc + n] = tmp4[3];
        }
        for (; r < M; ++r) out[r * ldc + n] = rt_avx512_hsum_ps(acc[r]);
        if (__builtin_expect(col_bad != 0, 0)) {
            for (int64_t ri = 0; ri < M; ++ri)
                out[ri * ldc + n] = rt_ls_q4g32_dot_f64(a_f32 + ri * K, w0, s0, ng);
        } else {
            for (int64_t ri = 0; ri < M; ++ri) {
                uint32_t ou;
                memcpy(&ou, &out[ri * ldc + n], sizeof(ou));
                if (__builtin_expect((da_bad_mask & (1u << (unsigned)ri)) != 0u ||
                                     (ou & 0x7FFFFFFFu) >= 0x5D800000u, 0))
                    out[ri * ldc + n] = rt_ls_q4g32_dot_f64(a_f32 + ri * K, w0, s0, ng);
            }
        }
    }
}

#endif

/* Pre-splits f32 activation a[0..k-1] into 16-even / 16-odd per 32-element group for q4_g32 reuse. */
static inline void rt_ls_q4g32_split_a(const float *a, float *as, int64_t k) {
#if defined(__AVX512F__)
    const __m512i pe = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    const __m512i po = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31);
    for (int64_t g = 0; g < k / 32; ++g) {
        __m512 a0 = _mm512_loadu_ps(a + g * 32), a1 = _mm512_loadu_ps(a + g * 32 + 16);
        _mm512_storeu_ps(as + g * 32, _mm512_permutex2var_ps(a0, pe, a1));
        _mm512_storeu_ps(as + g * 32 + 16, _mm512_permutex2var_ps(a0, po, a1));
    }
#else
    (void)a; (void)as; (void)k;
#endif
}

/* Fast q4_g32 M=1 over [c0, c1) using pre-split activation `as`. Uses vpsubd + vcvtdq2ps instead of
 * port-5-bottlenecked vpermps(lut) on Zen 4, keeping exact (float)(nib - 8) values, canonical
 * rt_q4_fma2_avx512 / rt_q4_fold_avx512 reduction order, and rt_q4_finish_f32 non-finite parity. */
static inline void rt_ls_q4g32_presplit(const float *a, const float *as, const uint8_t *qw, const float *sw,
                                        float *out, int64_t k, int64_t c0, int64_t c1) {
#if defined(__AVX512F__)
    const int64_t ng = k / 32, hk = k / 2;
    double a_l1 = 0.0;
    if (__builtin_expect(!rt_q4_a_row_safe_l1(a, k, &a_l1), 0)) {
        for (int64_t n = c0; n < c1; ++n)
            out[n] = rt_ls_q4g32_dot_f64(a, qw + n * hk, sw + n * ng, ng);
        return;
    }
    const double gamma = rt_q4_cancel_gamma(ng, 32);
    const __m512 vz = _mm512_setzero_ps();
    const __m512i m4 = _mm512_set1_epi32(0x0F), v8 = _mm512_set1_epi32(8);
    int64_t n = c0;
    for (; n + 4 <= c1; n += 4) {
        const uint8_t *w0 = qw + n * hk, *w1 = w0 + hk, *w2 = w1 + hk, *w3 = w2 + hk;
        const float *s0 = sw + n * ng, *s1 = s0 + ng, *s2 = s1 + ng, *s3 = s2 + ng;
        float blk_smax = 0.0f;
        if (__builtin_expect(!rt_q4_scales_safe_max(s0, ng * 4, &blk_smax), 0)) {
            for (int c = 0; c < 4; ++c) {
                const uint8_t *wc = w0 + c * hk;
                const float *sc = s0 + c * ng;
                float col_smax = 0.0f;
                out[n + c] = rt_q4_scales_safe_max(sc, ng, &col_smax)
                    ? rt_q4_finish_cancel_f32(rt_q4_dot_canon_avx512(a, wc, sc, ng, 32),
                                              rt_q4_cancel_thresh_bits_up(a_l1, col_smax, gamma), a_l1, a, wc, sc, ng, 32, gamma)
                    : rt_ls_q4g32_dot_f64(a, wc, sc, ng);
            }
            continue;
        }
        __m512 acc0 = vz, acc1 = vz, acc2 = vz, acc3 = vz;
        for (int64_t g = 0; g < ng; ++g) {
            __m512 ae = _mm512_loadu_ps(as + g * 32), ao = _mm512_loadu_ps(as + g * 32 + 16);
            __m512i b0 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w0 + g * 16)));
            __m512i b1 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w1 + g * 16)));
            __m512i b2 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w2 + g * 16)));
            __m512i b3 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w3 + g * 16)));
            __m512 d0 = rt_q4_fma2_avx512(vz, ae, ao,
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b0, m4), v8)),
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b0, 4), v8)));
            __m512 d1 = rt_q4_fma2_avx512(vz, ae, ao,
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b1, m4), v8)),
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b1, 4), v8)));
            __m512 d2 = rt_q4_fma2_avx512(vz, ae, ao,
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b2, m4), v8)),
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b2, 4), v8)));
            __m512 d3 = rt_q4_fma2_avx512(vz, ae, ao,
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b3, m4), v8)),
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b3, 4), v8)));
            acc0 = rt_q4_fold_avx512(acc0, d0, s0[g]);
            acc1 = rt_q4_fold_avx512(acc1, d1, s1[g]);
            acc2 = rt_q4_fold_avx512(acc2, d2, s2[g]);
            acc3 = rt_q4_fold_avx512(acc3, d3, s3[g]);
        }
        float h[4];
        rt_avx512_hsum4_store_ps(acc0, acc1, acc2, acc3, h);
        uint32_t th = rt_q4_cancel_thresh_bits_up(a_l1, blk_smax, gamma);
        for (int c = 0; c < 4; ++c)
            out[n + c] = rt_q4_finish_cancel_f32(h[c], th, a_l1, a, w0 + c * hk, s0 + c * ng, ng, 32, gamma);
    }
    for (; n < c1; ++n) {
        const uint8_t *w0 = qw + n * hk;
        const float *s0 = sw + n * ng;
        float col_smax = 0.0f;
        if (__builtin_expect(!rt_q4_scales_safe_max(s0, ng, &col_smax), 0)) {
            out[n] = rt_ls_q4g32_dot_f64(a, w0, s0, ng);
            continue;
        }
        __m512 acc0 = vz;
        for (int64_t g = 0; g < ng; ++g) {
            __m512 ae = _mm512_loadu_ps(as + g * 32), ao = _mm512_loadu_ps(as + g * 32 + 16);
            __m512i b0 = _mm512_cvtepu8_epi32(_mm_loadu_si128((const __m128i *)(const void *)(w0 + g * 16)));
            __m512 d0 = rt_q4_fma2_avx512(vz, ae, ao,
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_and_si512(b0, m4), v8)),
                                          _mm512_cvtepi32_ps(_mm512_sub_epi32(_mm512_srli_epi32(b0, 4), v8)));
            acc0 = rt_q4_fold_avx512(acc0, d0, s0[g]);
        }
        out[n] = rt_q4_finish_cancel_f32(rt_avx512_hsum_ps(acc0), rt_q4_cancel_thresh_bits_up(a_l1, col_smax, gamma),
                                         a_l1, a, w0, s0, ng, 32, gamma);
    }
#else
    (void)a; (void)as; (void)qw; (void)sw; (void)out; (void)k; (void)c0; (void)c1;
#endif
}

/* Full-range q4_g32 M=1 helper: uses AVX-512 VNNI Q4xQ8 for k % 128 == 0 && k <= 512 when available,
 * else runs [c0, c1) in ONE call so A is split once per range, not per 32 cols. */
static inline void rt_ls_q4g32_range(const float *a, const uint8_t *qw, const void *sc,
                                     float *out, int64_t n, int64_t k, int64_t c0, int64_t c1) {
#if defined(__AVX512F__)
    if (c0 >= c1) return;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__)
    if (k <= 512 && (k % 128) == 0 && rt_wpack_vnni_supported()) {
        _Alignas(64) int8_t qe[256], qo[256];
        _Alignas(64) float da[16];
        _Alignas(64) int32_t gs[16];
        if (rt_ls_q4g32_quant_a_vnni(a, k, qe, qo, da, gs)) {
            rt_ls_q4g32_vnni(a, qe, qo, da, gs, qw, (const float *)sc, out, k, c0, c1);
            return;
        }
    }
#endif
    if (k <= 512) {
        _Alignas(64) float as[512];
        rt_ls_q4g32_split_a(a, as, k);
        rt_ls_q4g32_presplit(a, as, qw, (const float *)sc, out, k, c0, c1);
        return;
    }
    const int64_t ng = k / 32, hk = k / 2;
    const float *sw = (const float *)sc;
    double a_l1 = 0.0;
    if (__builtin_expect(!rt_q4_a_row_safe_l1(a, k, &a_l1), 0)) {
        for (int64_t j = c0; j < c1; ++j)
            out[j] = rt_ls_q4g32_dot_f64(a, qw + j * hk, sw + j * ng, ng);
        return;
    }
    float tile_smax = 0.0f;
    const double gamma = rt_q4_cancel_gamma(ng, 32);
    if (__builtin_expect(!rt_q4_scales_safe_max(sw + c0 * ng, (c1 - c0) * ng, &tile_smax), 0)) {
        for (int64_t j = c0; j < c1; ++j) {
            float col_smax = 0.0f;
            out[j] = rt_q4_scales_safe_max(sw + j * ng, ng, &col_smax)
                ? rt_q4_finish_cancel_f32(rt_q4_dot_canon_avx512(a, qw + j * hk, sw + j * ng, ng, 32),
                                          rt_q4_cancel_thresh_bits_up(a_l1, col_smax, gamma), a_l1,
                                          a, qw + j * hk, sw + j * ng, ng, 32, gamma)
                : rt_ls_q4g32_dot_f64(a, qw + j * hk, sw + j * ng, ng);
        }
        return;
    }
    RtQgemmTask qt;
    memset(&qt, 0, sizeof(qt));
    qt.a = a; qt.qw = qw; qt.sw = (const float *)sc; qt.out = out;
    qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
    qt.m = 1; qt.n = n; qt.k = k; qt.a_k_stride = k; qt.group_size = 32;
    qt.q4_a_row_al1 = &a_l1;
    rt_qgemm_q4_g32_m1_avx512_ex(&qt, c0, c1, tile_smax);
#else
    (void)a; (void)qw; (void)sc; (void)out; (void)n; (void)k; (void)c0; (void)c1;
#endif
}

#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
/* Quantizes activation row r into RtWpqGemm format for resident CPU_WPACK q4_g32 kernels. */
static inline bool rt_ls_wpq4_quant_row(const float *a_base, int64_t r, int64_t K,
                                        int8_t *as8, int32_t *gsum, float *ascale, double *al1,
                                        int64_t *asum, uint8_t *azero) {
    RtWpqGemm g;
    memset(&g, 0, sizeof(g));
    g.a = a_base; g.as8 = as8; g.gsum = gsum; g.ascale = ascale; g.al1 = al1; g.asum = asum; g.azero = azero;
    g.m = r + 1; g.k = K; g.ka = K; g.q4 = true; g.bad = false;
    rt_wpq_quant_rows(&g, r, r + 1);
    return !g.bad;
}

/* Computes 32-col panel u (cg = 2*u) for M rows using resident CPU_WPACK q4_g32 microkernels.
 * When res != NULL, adds res[(r0+r)*N + c0..c0+nc) into dst in place. */
static inline void rt_ls_wpq4_panel(const uint8_t *wp, const float *a_f32, const int8_t *as8,
                                    const int32_t *gsum, const float *ascale, const double *al1,
                                    const uint8_t *azero, int64_t r_start, int64_t mr, int64_t N,
                                    int64_t K, int64_t u, float *dst, const float *res) {
    int64_t ng16 = rt_wp_ceil(N, 16), cg = 2 * u;
    int nv = cg + 1 < ng16 ? 2 : 1;
    RtWpqGemm g;
    memset(&g, 0, sizeof(g));
    g.a = a_f32; g.as8 = (int8_t *)as8; g.gsum = (int32_t *)gsum; g.ascale = (float *)ascale;
    g.al1 = (double *)al1; g.azero = (uint8_t *)azero; g.wp = wp; g.c = dst;
    g.m = r_start + mr; g.n = N; g.k = K; g.ka = K; g.q4 = true;
    for (int64_t r0 = r_start; r0 < r_start + mr; r0 += 4) {
        int64_t c = r_start + mr - r0 < 4 ? r_start + mr - r0 : 4;
        rt_wpq4_ukrs[c](&g, r0, cg, nv);
    }
    if (res) {
        int64_t c0 = cg * 16, nc = N - c0 < 32 ? N - c0 : 32;
        for (int64_t r = r_start; r < r_start + mr; ++r) {
            float *dr = dst + r * N + c0;
            const float *rr = res + r * N + c0;
            for (int64_t j = 0; j < nc; ++j) dr[j] = rr[j] + dr[j];
        }
    }
}

/* Computes 32-col panel u of packed q4_g32 into a compact [mr, 32] staging buffer out32.
 * Dispatches 4/3/2/1-row strips to specialized register-resident rt_wpq4_core_1..4 kernels. */
static inline void rt_ls_wpq4_panel_compact(const uint8_t *wp, const float *a_f32, const int8_t *as8,
                                            const int32_t *gsum, const float *ascale, const double *al1,
                                            const uint8_t *azero, int64_t r_start, int64_t mr, int64_t N,
                                            int64_t K, int64_t u, float *out32) {
    int64_t ng16 = rt_wp_ceil(N, 16), cg = 2 * u;
    int nv = cg + 1 < ng16 ? 2 : 1;
    for (int64_t ri = 0; ri < mr; ri += 4) {
        int64_t rc = mr - ri < 4 ? mr - ri : 4;
        float *dst = out32 + ri * 32;
        switch (rc) {
            case 4: rt_wpq4_core_4(wp, as8, gsum, ascale, azero, al1, r_start + ri, cg, nv, N, K, K, dst, 32, a_f32); break;
            case 3: rt_wpq4_core_3(wp, as8, gsum, ascale, azero, al1, r_start + ri, cg, nv, N, K, K, dst, 32, a_f32); break;
            case 2: rt_wpq4_core_2(wp, as8, gsum, ascale, azero, al1, r_start + ri, cg, nv, N, K, K, dst, 32, a_f32); break;
            default: rt_wpq4_core_1(wp, as8, gsum, ascale, azero, al1, r_start + ri, cg, nv, N, K, K, dst, 32, a_f32); break;
        }
    }
}
#endif

/* Shared f16 lm_head tile helper for draft workers (4-row unrolled with inner-K prefetch). */
static inline void rt_ls_lm_f16_tile(const float *h, const uint16_t *wb, int64_t d, int64_t nc, float *tmp) {
    int64_t r = 0;
#if defined(__AVX512F__)
    for (; r + 4 <= nc; r += 4) {
        const uint16_t *r0 = wb + r * d, *r1 = r0 + d, *r2 = r1 + d, *r3 = r2 + d;
        if (d >= 512 && r + 8 <= nc) {
            _mm_prefetch((const char *)((uintptr_t)r3 + (uint64_t)d * 2u), _MM_HINT_T1);
            _mm_prefetch((const char *)((uintptr_t)r3 + (uint64_t)d * 4u), _MM_HINT_T1);
        }
        __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
        __m512 b0 = _mm512_setzero_ps(), b1 = _mm512_setzero_ps();
        __m512 e0 = _mm512_setzero_ps(), e1 = _mm512_setzero_ps();
        __m512 f0 = _mm512_setzero_ps(), f1 = _mm512_setzero_ps();
        int64_t j = 0;
        for (; j + 32 <= d; j += 32) {
            if ((j & 63) == 0 && j + 192 <= d) {
                _mm_prefetch((const char *)(r0 + j + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(r1 + j + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(r2 + j + 128), _MM_HINT_T0);
                _mm_prefetch((const char *)(r3 + j + 128), _MM_HINT_T0);
            }
            __m512 x0 = _mm512_loadu_ps(h + j), x1 = _mm512_loadu_ps(h + j + 16);
            a0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r0 + j))), a0);
            a1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r0 + j + 16))), a1);
            b0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r1 + j))), b0);
            b1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r1 + j + 16))), b1);
            e0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r2 + j))), e0);
            e1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r2 + j + 16))), e1);
            f0 = _mm512_fmadd_ps(x0, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r3 + j))), f0);
            f1 = _mm512_fmadd_ps(x1, _mm512_cvtph_ps(_mm256_loadu_si256((const __m256i *)(const void *)(r3 + j + 16))), f1);
        }
        rt_avx512_hsum4_store_ps(_mm512_add_ps(a0, a1), _mm512_add_ps(b0, b1),
                                 _mm512_add_ps(e0, e1), _mm512_add_ps(f0, f1), tmp + r);
        for (; j < d; ++j) {
            float xj = h[j];
            tmp[r] += xj * rt_qd_f16_to_f32(r0[j]);
            tmp[r + 1] += xj * rt_qd_f16_to_f32(r1[j]);
            tmp[r + 2] += xj * rt_qd_f16_to_f32(r2[j]);
            tmp[r + 3] += xj * rt_qd_f16_to_f32(r3[j]);
        }
    }
#endif
    for (; r < nc; ++r) {
        const uint16_t *rr = wb + r * d;
        float s0 = 0.0f;
        for (int64_t j = 0; j < d; ++j) s0 += h[j] * rt_qd_f16_to_f32(rr[j]);
        tmp[r] = s0;
    }
}

/* Persistent body of a single draft token step sharing caller's barrier & generation counter. */
static void rt_ls_draft_body(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d, ff = ds->ff, nh = ds->nh, nk = ds->nk, hd = ds->hd, bs = ds->bs;
    const int64_t gqa_ratio = nh / nk, nb_d = d / RT_QD_QK;
    const int64_t pq = (d + 31) / 32, pk = (ds->kw + 31) / 32, qkv_tot = pq + 2 * pk;
    const int64_t pff = (ff + 31) / 32, plm = (ds->v + 31) / 32;
    const bool use_dyn = (nt >= 8 && qkv_tot >= (int64_t)nt * 4);
    const int64_t ch_qkv = qkv_tot / ((int64_t)nt * 8) > 1 ? qkv_tot / ((int64_t)nt * 8) : 1;
    const int64_t ch_o = pq / ((int64_t)nt * 8) > 1 ? pq / ((int64_t)nt * 8) : 1;
    const int64_t ch_mlp = pff / ((int64_t)nt * 8) > 2 ? pff / ((int64_t)nt * 8) : 2;
    const int64_t ch_lm = plm / ((int64_t)nt * 8) > 4 ? plm / ((int64_t)nt * 8) : 4;
    const int32_t bias = ds->mode == 1 ? 128 : 8;
    const bool q4_use_wp = ds->mode == 3 && ds->has_wpq4;
    const bool q4_can_vnni_d = ds->mode == 3 && (q4_use_wp || ((d % 128) == 0 && (d / 32) <= 65536 && rt_wpack_vnni_supported()));
    const bool q4_can_vnni_ff = ds->mode == 3 && (q4_use_wp || ((ff % 128) == 0 && (ff / 32) <= 65536 && rt_wpack_vnni_supported()));
    (void)q4_use_wp; (void)q4_can_vnni_d; (void)q4_can_vnni_ff;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    const size_t kv_soff = (size_t)ds->bt[c->pos / bs] * (size_t)nk * kv_stride + (size_t)(c->pos % bs) * (size_t)hd;
    const double *cr = ds->cos_tab + c->pos * hd, *sr = ds->sin_tab + c->pos * hd;
    float stack_acc[256], tmp[32], gbuf[32], ubuf[32];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    if (tid == 0) {
        c->bad = false;
        c->q4_vnni_d = false;
        c->q4_vnni_ff = false;
        memcpy(c->x, ds->emb + c->tok * d, (size_t)d * sizeof(float));
        if (!rt_ls_rmsnorm_prep(ds->mode, c->x, ds->layers[0].norm1_w, c->h, d, ds->invd, ds->eps,
                                c->qa_d, c->da_d, c->corr_d, c->tier))
            c->bad = true;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        else if (q4_use_wp)
            c->q4_vnni_d = rt_ls_wpq4_quant_row(c->h, 0, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d);
        else if (q4_can_vnni_d)
            c->q4_vnni_d = rt_ls_q4g32_quant_a_vnni(c->h, d, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d);
#endif
        atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
    }
    rt_lv_bar_wait(bar, nt, gen);
    if (c->bad) return;

    for (int li = 0; li < ds->n_layers; ++li) {
        const RtLsDraftLayer *L = &ds->layers[li];
        if (ds->mode == 3) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (q4_use_wp && c->q4_vnni_d) {
                bool st_done = false;
                int64_t st_u0 = qkv_tot * tid / nt, st_u1 = qkv_tot * (tid + 1) / nt;
                for (;;) {
                    int64_t u0, u1;
                    if (use_dyn) {
                        u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch_qkv, memory_order_relaxed);
                        if (u0 >= qkv_tot) break;
                        u1 = u0 + ch_qkv < qkv_tot ? u0 + ch_qkv : qkv_tot;
                    } else {
                        if (st_done) break;
                        st_done = true; u0 = st_u0; u1 = st_u1;
                    }
                    for (int64_t u = u0; u < u1; ++u) {
                        if (u < pq)
                            rt_ls_wpq4_panel(L->wp_q, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, 0, 1, d, d, u, c->q, NULL);
                        else if (u < pq + pk)
                            rt_ls_wpq4_panel(L->wp_k, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, 0, 1, ds->kw, d, u - pq, c->k, NULL);
                        else
                            rt_ls_wpq4_panel(L->wp_v, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, 0, 1, ds->kw, d, u - pq - pk, c->v, NULL);
                    }
                }
            } else if (c->q4_vnni_d && use_dyn) {
                for (;;) {
                    int64_t u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch_qkv, memory_order_relaxed);
                    if (u0 >= qkv_tot) break;
                    int64_t u1 = u0 + ch_qkv < qkv_tot ? u0 + ch_qkv : qkv_tot;
                    if (u0 < pq) {
                        int64_t e = u1 < pq ? u1 : pq;
                        int64_t c0 = u0 * 32, c1 = e * 32 < d ? e * 32 : d;
                        if (c0 < c1) rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_q, (const float *)L->sc_q, c->q, d, c0, c1);
                    }
                    if (u1 > pq && u0 < pq + pk) {
                        int64_t s = u0 > pq ? u0 - pq : 0, e = (u1 < pq + pk ? u1 : pq + pk) - pq;
                        int64_t c0 = s * 32, c1 = e * 32 < ds->kw ? e * 32 : ds->kw;
                        if (c0 < c1) rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_k, (const float *)L->sc_k, c->k, d, c0, c1);
                    }
                    if (u1 > pq + pk) {
                        int64_t s = u0 > pq + pk ? u0 - pq - pk : 0, e = u1 - pq - pk;
                        int64_t c0 = s * 32, c1 = e * 32 < ds->kw ? e * 32 : ds->kw;
                        if (c0 < c1) rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_v, (const float *)L->sc_v, c->v, d, c0, c1);
                    }
                }
            } else if (c->q4_vnni_d) {
                rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_q, (const float *)L->sc_q, c->q, d, d * tid / nt, d * (tid + 1) / nt);
                rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_k, (const float *)L->sc_k, c->k, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
                rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_v, (const float *)L->sc_v, c->v, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
            } else
#endif
            if (d <= 512) {
                _Alignas(64) float as[512];
                rt_ls_q4g32_split_a(c->h, as, d);
                rt_ls_q4g32_presplit(c->h, as, L->qw_q, (const float *)L->sc_q, c->q, d, d * tid / nt, d * (tid + 1) / nt);
                rt_ls_q4g32_presplit(c->h, as, L->qw_k, (const float *)L->sc_k, c->k, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
                rt_ls_q4g32_presplit(c->h, as, L->qw_v, (const float *)L->sc_v, c->v, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
            } else {
                rt_ls_q4g32_range(c->h, L->qw_q, L->sc_q, c->q, d, d, d * tid / nt, d * (tid + 1) / nt);
                rt_ls_q4g32_range(c->h, L->qw_k, L->sc_k, c->k, ds->kw, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
                rt_ls_q4g32_range(c->h, L->qw_v, L->sc_v, c->v, ds->kw, d, ds->kw * tid / nt, ds->kw * (tid + 1) / nt);
            }
        } else if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch_qkv, memory_order_relaxed);
                if (u0 >= qkv_tot) break;
                int64_t u1 = u0 + ch_qkv < qkv_tot ? u0 + ch_qkv : qkv_tot;
                for (int64_t u = u0; u < u1; ++u) {
                    if (u < pq) {
                        int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                        rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_q, L->sc_q, d, d, u, tmp, u + 1 < u1 && u + 1 < pq);
                        memcpy(c->q + c0, tmp, (size_t)nc * sizeof(float));
                    } else if (u < pq + pk) {
                        int64_t p = u - pq, c0 = p * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                        rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_k, L->sc_k, ds->kw, d, p, tmp, u + 1 < u1 && u + 1 < pq + pk);
                        memcpy(c->k + c0, tmp, (size_t)nc * sizeof(float));
                    } else {
                        int64_t p = u - pq - pk, c0 = p * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                        rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_v, L->sc_v, ds->kw, d, p, tmp, u + 1 < u1);
                        memcpy(c->v + c0, tmp, (size_t)nc * sizeof(float));
                    }
                }
            }
        } else {
            /* Static contiguous slab partitioning per thread eliminates atomic bouncing and unlocks pf_next. */
            int64_t q0 = pq * tid / nt, q1 = pq * (tid + 1) / nt;
            for (int64_t u = q0; u < q1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_q, L->sc_q, d, d, u, tmp, u + 1 < q1);
                memcpy(c->q + c0, tmp, (size_t)nc * sizeof(float));
            }
            int64_t k0 = pk * tid / nt, k1 = pk * (tid + 1) / nt;
            for (int64_t u = k0; u < k1; ++u) {
                int64_t c0 = u * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_k, L->sc_k, ds->kw, d, u, tmp, u + 1 < k1);
                memcpy(c->k + c0, tmp, (size_t)nc * sizeof(float));
            }
            for (int64_t u = k0; u < k1; ++u) {
                int64_t c0 = u * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_v, L->sc_v, ds->kw, d, u, tmp, u + 1 < k1);
                memcpy(c->v + c0, tmp, (size_t)nc * sizeof(float));
            }
        }
        if (tid == 0) {
            atomic_store_explicit(&c->q_bad, false, memory_order_relaxed);
            if (use_dyn) atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);

        bool inline_aq = ds->mode != 3 && (((gqa_ratio * hd) % RT_QD_QK) == 0);
        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            float *kh = c->k + kv_h * hd;
            rt_lv_rope_head(kh, cr, sr, hd);
            memcpy(L->k_pool + kv_soff + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
            memcpy(L->v_pool + kv_soff + (size_t)kv_h * kv_stride, c->v + kv_h * hd, (size_t)hd * sizeof(float));
            if (c->skip_lm && li + 1 == ds->n_layers) continue;
            int64_t qh0 = kv_h * gqa_ratio;
            for (int64_t g = 0; g < gqa_ratio; ++g) rt_lv_rope_head(c->q + (qh0 + g) * hd, cr, sr, hd);
            int64_t g = 0;
#if defined(__AVX512F__)
            if (hd == 32) {
                for (; g + 2 <= gqa_ratio; g += 2)
                    rt_paged_attn_gqa2_d32_avx512(c->q + (qh0 + g) * 32, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, c->pos + 1, ds->attn_scale, c->att + (qh0 + g) * 32);
            } else if (hd == 64) {
                for (; g + 4 <= gqa_ratio; g += 4)
                    rt_paged_attn_gqa4_d64_avx512(c->q + (qh0 + g) * 64, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, c->pos + 1, ds->attn_scale, c->att + (qh0 + g) * 64);
            } else if (hd == 128) {
                for (; g + 4 <= gqa_ratio; g += 4)
                    rt_paged_attn_gqa4_d128_avx512(c->q + (qh0 + g) * 128, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, c->pos + 1, ds->attn_scale, c->att + (qh0 + g) * 128);
            }
#endif
            for (; g < gqa_ratio; ++g)
                rt_paged_attn_head(c->q + (qh0 + g) * hd, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, hd, c->pos + 1, ds->attn_scale, att_acc, att_f64, c->att + (qh0 + g) * hd);
            if (inline_aq) {
                int64_t b0 = (qh0 * hd) / RT_QD_QK, bn = (gqa_ratio * hd) / RT_QD_QK;
                for (int64_t bi = 0; bi < bn; ++bi)
                    if (!rt_qd_quant_block(c->att + (b0 + bi) * RT_QD_QK, bias, c->qa_d + (b0 + bi) * RT_QD_QK, &c->da_d[b0 + bi], &c->corr_d[b0 + bi], c->tier))
                        atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (c->skip_lm && li + 1 == ds->n_layers) return;
        if (inline_aq) {
            if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else if (ds->mode != 3) {
            if (tid == 0 && !rt_qd_quant_row(c->att, nb_d, bias, c->qa_d, c->da_d, c->corr_d, c->tier)) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            if (c->bad) return;
        } else if (q4_can_vnni_d) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (tid == 0) {
                c->q4_vnni_d = q4_use_wp
                    ? rt_ls_wpq4_quant_row(c->att, 0, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d)
                    : rt_ls_q4g32_quant_a_vnni(c->att, d, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d);
            }
            rt_lv_bar_wait(bar, nt, gen);
#endif
        }

        if (ds->mode == 3) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (q4_use_wp && c->q4_vnni_d) {
                bool st_done = false;
                int64_t st_u0 = pq * tid / nt, st_u1 = pq * (tid + 1) / nt;
                for (;;) {
                    int64_t u0, u1;
                    if (use_dyn) {
                        u0 = atomic_fetch_add_explicit(&c->dyn_o, ch_o, memory_order_relaxed);
                        if (u0 >= pq) break;
                        u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                    } else {
                        if (st_done) break;
                        st_done = true; u0 = st_u0; u1 = st_u1;
                    }
                    for (int64_t u = u0; u < u1; ++u)
                        rt_ls_wpq4_panel(L->wp_o, c->att, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, 0, 1, d, d, u, c->r, c->x);
                }
            } else if (c->q4_vnni_d && use_dyn) {
                for (;;) {
                    int64_t u0 = atomic_fetch_add_explicit(&c->dyn_o, ch_o, memory_order_relaxed);
                    if (u0 >= pq) break;
                    int64_t u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                    int64_t c0 = u0 * 32, c1 = u1 * 32 < d ? u1 * 32 : d;
                    rt_ls_q4g32_vnni(c->att, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_o, (const float *)L->sc_o, c->r, d, c0, c1);
                    for (int64_t j = c0; j < c1; ++j) c->r[j] = c->x[j] + c->r[j];
                }
            } else if (c->q4_vnni_d) {
                int64_t c0 = d * tid / nt, c1 = d * (tid + 1) / nt;
                rt_ls_q4g32_vnni(c->att, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_o, (const float *)L->sc_o, c->r, d, c0, c1);
                for (int64_t j = c0; j < c1; ++j) c->r[j] = c->x[j] + c->r[j];
            } else
#endif
            {
                int64_t c0 = d * tid / nt, c1 = d * (tid + 1) / nt;
                rt_ls_q4g32_range(c->att, L->qw_o, L->sc_o, c->r, d, d, c0, c1);
                for (int64_t j = c0; j < c1; ++j) c->r[j] = c->x[j] + c->r[j];
            }
        } else if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_o, ch_o, memory_order_relaxed);
                if (u0 >= pq) break;
                int64_t u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                for (int64_t u = u0; u < u1; ++u) {
                    int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                    rt_ls_proj_pair(c->tier, ds->mode, c->att, c->qa_d, c->da_d, c->corr_d, L->qw_o, L->sc_o, d, d, u, tmp, u + 1 < u1);
                    for (int64_t j = 0; j < nc; ++j) c->r[c0 + j] = c->x[c0 + j] + tmp[j];
                }
            }
        } else {
            int64_t o0 = pq * tid / nt, o1 = pq * (tid + 1) / nt;
            for (int64_t u = o0; u < o1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_ls_proj_pair(c->tier, ds->mode, c->att, c->qa_d, c->da_d, c->corr_d, L->qw_o, L->sc_o, d, d, u, tmp, u + 1 < o1);
                for (int64_t j = 0; j < nc; ++j) c->r[c0 + j] = c->x[c0 + j] + tmp[j];
            }
        }
        if (tid == 0) {
            atomic_store_explicit(&c->q_bad, false, memory_order_relaxed);
            if (use_dyn) atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);

        if (tid == 0) {
            if (!rt_ls_rmsnorm_prep(ds->mode, c->r, L->norm2_w, c->h, d, ds->invd, ds->eps,
                                    c->qa_d, c->da_d, c->corr_d, c->tier))
                c->bad = true;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            else if (q4_use_wp)
                c->q4_vnni_d = rt_ls_wpq4_quant_row(c->h, 0, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d);
            else if (q4_can_vnni_d)
                c->q4_vnni_d = rt_ls_q4g32_quant_a_vnni(c->h, d, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d);
#endif
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (c->bad) return;

        if (ds->mode == 3) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (q4_use_wp && c->q4_vnni_d) {
                bool st_done = false;
                int64_t st_u0 = pff * tid / nt, st_u1 = pff * (tid + 1) / nt;
                for (;;) {
                    int64_t u0, u1;
                    if (use_dyn) {
                        u0 = atomic_fetch_add_explicit(&c->dyn_mlp, ch_mlp, memory_order_relaxed);
                        if (u0 >= pff) break;
                        u1 = u0 + ch_mlp < pff ? u0 + ch_mlp : pff;
                    } else {
                        if (st_done) break;
                        st_done = true; u0 = st_u0; u1 = st_u1;
                    }
                    for (int64_t u = u0; u < u1; ++u) {
                        int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                        rt_ls_wpq4_panel_compact(L->wp_g, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, 0, 1, ff, d, u, gbuf);
                        rt_ls_wpq4_panel_compact(L->wp_u, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, 0, 1, ff, d, u, ubuf);
                        rt_ls_swiglu_q4_row(c->h, L->qw_g + c0 * (d / 2), (const float *)L->sc_g + c0 * (d / 32),
                                            L->qw_u + c0 * (d / 2), (const float *)L->sc_u + c0 * (d / 32),
                                            gbuf, ubuf, c->mlp + c0, d, nc);
                    }
                }
            } else if (c->q4_vnni_d && use_dyn) {
                float g_loc[512], u_loc[512];
                for (;;) {
                    int64_t u0 = atomic_fetch_add_explicit(&c->dyn_mlp, ch_mlp, memory_order_relaxed);
                    if (u0 >= pff) break;
                    int64_t u1 = u0 + ch_mlp < pff ? u0 + ch_mlp : pff;
                    int64_t c0 = u0 * 32, c1 = u1 * 32 < ff ? u1 * 32 : ff;
                    for (int64_t b0 = c0; b0 < c1; b0 += 512) {
                        int64_t b1 = b0 + 512 < c1 ? b0 + 512 : c1, nb_l = b1 - b0;
                        rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, d, 0, nb_l);
                        rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, d, 0, nb_l);
                        rt_ls_swiglu_q4_row(c->h, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32),
                                            L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32),
                                            g_loc, u_loc, c->mlp + b0, d, nb_l);
                    }
                }
            } else
#endif
            {
                int64_t c0 = ff * tid / nt, c1 = ff * (tid + 1) / nt;
                _Alignas(64) float as[512];
                if (!c->q4_vnni_d && d <= 512) rt_ls_q4g32_split_a(c->h, as, d);
                float g_loc[512], u_loc[512];
                for (int64_t b0 = c0; b0 < c1; b0 += 512) {
                    int64_t b1 = b0 + 512 < c1 ? b0 + 512 : c1, nb_l = b1 - b0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                    if (c->q4_vnni_d) {
                        rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, d, 0, nb_l);
                        rt_ls_q4g32_vnni(c->h, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, d, 0, nb_l);
                    } else
#endif
                    if (d <= 512) {
                        rt_ls_q4g32_presplit(c->h, as, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, d, 0, nb_l);
                        rt_ls_q4g32_presplit(c->h, as, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, d, 0, nb_l);
                    } else {
                        rt_ls_q4g32_range(c->h, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32), g_loc, nb_l, d, 0, nb_l);
                        rt_ls_q4g32_range(c->h, L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32), u_loc, nb_l, d, 0, nb_l);
                    }
#if defined(__AVX512F__)
                    rt_ls_swiglu_q4_row(c->h, L->qw_g + b0 * (d / 2), (const float *)L->sc_g + b0 * (d / 32),
                                        L->qw_u + b0 * (d / 2), (const float *)L->sc_u + b0 * (d / 32),
                                        g_loc, u_loc, c->mlp + b0, d, nb_l);
#else
                    for (int64_t j = 0; j < nb_l; ++j) c->mlp[b0 + j] = rt_silu_f32(g_loc[j]) * u_loc[j];
#endif
                }
            }
        } else if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_mlp, ch_mlp, memory_order_relaxed);
                if (u0 >= pff) break;
                int64_t u1 = u0 + ch_mlp < pff ? u0 + ch_mlp : pff;
                for (int64_t u = u0; u < u1; ++u) {
                    int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                    rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_g, L->sc_g, ff, d, u, gbuf, u + 1 < u1);
                    rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_u, L->sc_u, ff, d, u, ubuf, u + 1 < u1);
                    int64_t j = 0;
#if defined(__AVX512F__)
                    for (; j + 16 <= nc; j += 16)
                        _mm512_storeu_ps(tmp + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j)), _mm512_loadu_ps(ubuf + j)));
#endif
                    for (; j < nc; ++j) tmp[j] = rt_silu_f32(gbuf[j]) * ubuf[j];
                    if (!rt_qd_quant_block(tmp, bias, c->qa_ff + c0, &c->da_ff[u], &c->corr_ff[u], c->tier))
                        atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
                }
            }
        } else {
            int64_t u0 = pff * tid / nt, u1 = pff * (tid + 1) / nt;
            for (int64_t u = u0; u < u1; ++u) {
                int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_g, L->sc_g, ff, d, u, gbuf, u + 1 < u1);
                rt_ls_proj_pair(c->tier, ds->mode, c->h, c->qa_d, c->da_d, c->corr_d, L->qw_u, L->sc_u, ff, d, u, ubuf, u + 1 < u1);
                int64_t j = 0;
#if defined(__AVX512F__)
                for (; j + 16 <= nc; j += 16)
                    _mm512_storeu_ps(tmp + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + j)), _mm512_loadu_ps(ubuf + j)));
#endif
                for (; j < nc; ++j) tmp[j] = rt_silu_f32(gbuf[j]) * ubuf[j];
                if (!rt_qd_quant_block(tmp, bias, c->qa_ff + c0, &c->da_ff[u], &c->corr_ff[u], c->tier))
                    atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
            }
        }
        if (tid == 0 && use_dyn) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        rt_lv_bar_wait(bar, nt, gen);
        if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }

        if (ds->mode == 3) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (q4_can_vnni_ff) {
                if (tid == 0) {
                    c->q4_vnni_ff = q4_use_wp
                        ? rt_ls_wpq4_quant_row(c->mlp, 0, ff, c->qa_ff, c->corr_ff, c->sc_ff, c->al1_ff, c->asum_ff, c->az_ff)
                        : rt_ls_q4g32_quant_a_vnni(c->mlp, ff, c->qa_ff, c->qa_ff + ff / 2, c->da_ff, c->corr_ff);
                }
                rt_lv_bar_wait(bar, nt, gen);
            }
            if (q4_use_wp && c->q4_vnni_ff) {
                bool st_done = false;
                int64_t st_u0 = pq * tid / nt, st_u1 = pq * (tid + 1) / nt;
                for (;;) {
                    int64_t u0, u1;
                    if (use_dyn) {
                        u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_o, memory_order_relaxed);
                        if (u0 >= pq) break;
                        u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                    } else {
                        if (st_done) break;
                        st_done = true; u0 = st_u0; u1 = st_u1;
                    }
                    for (int64_t u = u0; u < u1; ++u)
                        rt_ls_wpq4_panel(L->wp_d, c->mlp, c->qa_ff, c->corr_ff, c->sc_ff, c->al1_ff, c->az_ff, 0, 1, d, ff, u, c->x, c->r);
                }
            } else if (c->q4_vnni_ff && use_dyn) {
                for (;;) {
                    int64_t u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_o, memory_order_relaxed);
                    if (u0 >= pq) break;
                    int64_t u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                    int64_t c0 = u0 * 32, c1 = u1 * 32 < d ? u1 * 32 : d;
                    rt_ls_q4g32_vnni(c->mlp, c->qa_ff, c->qa_ff + ff / 2, c->da_ff, c->corr_ff, L->qw_d, (const float *)L->sc_d, c->x, ff, c0, c1);
                    for (int64_t j = c0; j < c1; ++j) c->x[j] = c->r[j] + c->x[j];
                }
            } else if (c->q4_vnni_ff) {
                int64_t c0 = d * tid / nt, c1 = d * (tid + 1) / nt;
                rt_ls_q4g32_vnni(c->mlp, c->qa_ff, c->qa_ff + ff / 2, c->da_ff, c->corr_ff, L->qw_d, (const float *)L->sc_d, c->x, ff, c0, c1);
                for (int64_t j = c0; j < c1; ++j) c->x[j] = c->r[j] + c->x[j];
            } else
#endif
            {
                int64_t c0 = d * tid / nt, c1 = d * (tid + 1) / nt;
                rt_ls_q4g32_range(c->mlp, L->qw_d, L->sc_d, c->x, d, ff, c0, c1);
                for (int64_t j = c0; j < c1; ++j) c->x[j] = c->r[j] + c->x[j];
            }
        } else if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_o, memory_order_relaxed);
                if (u0 >= pq) break;
                int64_t u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                for (int64_t u = u0; u < u1; ++u) {
                    int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                    rt_ls_proj_pair(c->tier, ds->mode, c->mlp, c->qa_ff, c->da_ff, c->corr_ff, L->qw_d, L->sc_d, d, ff, u, tmp, u + 1 < u1);
                    for (int64_t j = 0; j < nc; ++j) c->x[c0 + j] = c->r[c0 + j] + tmp[j];
                }
            }
        } else {
            int64_t d0 = pq * tid / nt, d1 = pq * (tid + 1) / nt;
            for (int64_t u = d0; u < d1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_ls_proj_pair(c->tier, ds->mode, c->mlp, c->qa_ff, c->da_ff, c->corr_ff, L->qw_d, L->sc_d, d, ff, u, tmp, u + 1 < d1);
                for (int64_t j = 0; j < nc; ++j) c->x[c0 + j] = c->r[c0 + j] + tmp[j];
            }
        }
        rt_lv_bar_wait(bar, nt, gen);

        if (tid == 0) {
            if (li + 1 < ds->n_layers) {
                if (use_dyn) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
                if (!rt_ls_rmsnorm_prep(ds->mode, c->x, ds->layers[li + 1].norm1_w, c->h, d, ds->invd, ds->eps,
                                        c->qa_d, c->da_d, c->corr_d, c->tier))
                    c->bad = true;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                else if (q4_use_wp)
                    c->q4_vnni_d = rt_ls_wpq4_quant_row(c->h, 0, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d);
                else if (q4_can_vnni_d)
                    c->q4_vnni_d = rt_ls_q4g32_quant_a_vnni(c->h, d, c->qa_d, c->qa_d + d / 2, c->da_d, c->corr_d);
#endif
            } else if (!c->skip_lm) {
                rt_lv_rmsnorm_row(c->x, ds->final_norm_w, c->h, d, ds->invd, ds->eps);
                if (use_dyn) atomic_store_explicit(&c->dyn_lm, 0, memory_order_relaxed);
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (c->bad) return;
    }
    if (c->skip_lm) return;

    float bv = -FLT_MAX;
    int64_t bi = -1;
    double lsum = 0.0;
    bool nf = false;
    bool lm_dyn = use_dyn;
    int64_t st_u0 = plm * tid / nt, st_u1 = plm * (tid + 1) / nt;
    bool st_done = false;
    for (;;) {
        int64_t u0, u1;
        if (lm_dyn) {
            u0 = atomic_fetch_add_explicit(&c->dyn_lm, ch_lm, memory_order_relaxed);
            if (u0 >= plm) break;
            u1 = u0 + ch_lm < plm ? u0 + ch_lm : plm;
        } else {
            if (st_done) break;
            st_done = true;
            u0 = st_u0; u1 = st_u1;
        }
        for (int64_t u = u0; u < u1; ++u) {
        int64_t c0 = u * 32, nc = ds->v - c0 < 32 ? ds->v - c0 : 32;
        if (ds->lm_kind == 1) {
#if defined(__AVX512F__)
            rt_qgemm_q8_m1_avx512(c->h, (const int8_t *)(ds->lm_qw + c0 * d), ds->lm_sc + c0,
                                  tmp, d, 0, nc, RT_QGEMM_IMPL_AVX512);
#endif
        } else if (ds->lm_kind == 2) {
            rt_ls_lm_f16_tile(c->h, ds->lm_f16 + c0 * d, d, nc, tmp);
        } else {
#if defined(__AVX512F__)
            const float *wb = ds->lm_fp + c0 * d;
            int64_t r = 0;
            for (; r + 4 <= nc; r += 4) {
                const float *r0 = wb + r * d, *r1 = r0 + d, *r2 = r1 + d, *r3 = r2 + d;
                __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
                __m512 a2 = _mm512_setzero_ps(), a3 = _mm512_setzero_ps();
                int64_t j = 0;
                for (; j + 16 <= d; j += 16) {
                    __m512 x = _mm512_loadu_ps(c->h + j);
                    a0 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r0 + j), a0);
                    a1 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r1 + j), a1);
                    a2 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r2 + j), a2);
                    a3 = _mm512_fmadd_ps(x, _mm512_loadu_ps(r3 + j), a3);
                }
                rt_avx512_hsum4_store_ps(a0, a1, a2, a3, tmp + r);
                for (; j < d; ++j) {
                    float xj = c->h[j];
                    tmp[r + 0] += xj * r0[j]; tmp[r + 1] += xj * r1[j];
                    tmp[r + 2] += xj * r2[j]; tmp[r + 3] += xj * r3[j];
                }
            }
            for (; r < nc; ++r)
                rt_gemv_f32_nrange(c->h, wb + r * d, tmp + r, 1, d, true, 0, 1);
#else
            rt_gemv_f32_nrange(c->h, ds->lm_fp + c0 * d, tmp, nc, d, true, 0, nc);
#endif
        }
            for (int64_t j = 0; j < nc; ++j) {
                float val = tmp[j];
                if (rt_qd_nonfinite(val)) nf = true;
                else {
                    lsum += (double)val;
                    if (bi < 0 || val > bv || (val == bv && (c0 + j) < bi)) { bv = val; bi = c0 + j; }
                }
            }
        }
    }
    c->best_val[tid] = bv; c->best_idx[tid] = bi; c->sum[tid] = lsum; c->nonfinite[tid] = nf;
}

/* Batched M=2 draft catch-up + first proposal for ggml_q8_0 / ggml_q4_0 when d_feed_len == 2.
 * Feeds tok0 at pos0 (KV only) and tok1 at pos0+1 (KV + lm_head) in ONE pass over the draft weights,
 * halving DRAM bandwidth on every full-accept round's catch-up. */
static void rt_ls_draft_body_m2(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar,
                                int64_t tok0, int64_t tok1, int64_t pos0) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d, ff = ds->ff, nh = ds->nh, nk = ds->nk, hd = ds->hd, bs = ds->bs;
    const int64_t gqa_ratio = nh / nk, nb_d = d / RT_QD_QK, nb_ff = ff / RT_QD_QK;
    const int64_t pq = (d + 31) / 32, pk = (ds->kw + 31) / 32, qkv_tot = pq + 2 * pk;
    const int64_t pff = (ff + 31) / 32, plm = (ds->v + 31) / 32;
    const int32_t bias = ds->mode == 1 ? 128 : 8;
    const RtQdFmt f = ds->mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
    const bool use_dyn = (nt >= 8 && qkv_tot >= (int64_t)nt * 4);
    const int64_t ch_qkv = qkv_tot / ((int64_t)nt * 8) > 1 ? qkv_tot / ((int64_t)nt * 8) : 1;
    const int64_t ch_o = pq / ((int64_t)nt * 8) > 1 ? pq / ((int64_t)nt * 8) : 1;
    const int64_t ch_mlp = pff / ((int64_t)nt * 8) > 2 ? pff / ((int64_t)nt * 8) : 2;
    const int64_t ch_lm = plm / ((int64_t)nt * 8) > 4 ? plm / ((int64_t)nt * 8) : 4;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    const size_t kv_soff0 = (size_t)ds->bt[pos0 / bs] * (size_t)nk * kv_stride + (size_t)(pos0 % bs) * (size_t)hd;
    const size_t kv_soff1 = (size_t)ds->bt[(pos0 + 1) / bs] * (size_t)nk * kv_stride + (size_t)((pos0 + 1) % bs) * (size_t)hd;
    const double *cr0 = ds->cos_tab + pos0 * hd, *sr0 = ds->sin_tab + pos0 * hd;
    const double *cr1 = ds->cos_tab + (pos0 + 1) * hd, *sr1 = ds->sin_tab + (pos0 + 1) * hd;
    float stack_acc[256], tmp[64], gbuf[64], ubuf[64];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    if (tid == 0) {
        c->bad = false;
        atomic_store_explicit(&c->q_bad, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_norm2, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_mlp, false, memory_order_relaxed);
        atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
    }
    rt_lv_bar_wait(bar, nt, gen);
    for (int r = tid; r < 2; r += nt) {
        int64_t tk = r == 0 ? tok0 : tok1;
        memcpy(c->x + r * d, ds->emb + tk * d, (size_t)d * sizeof(float));
        if (!rt_ls_rmsnorm_prep(ds->mode, c->x + r * d, ds->layers[0].norm1_w, c->h + r * d, d, ds->invd, ds->eps,
                                c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
            atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
    }
    rt_lv_bar_wait(bar, nt, gen);
    if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
        if (tid == 0) c->bad = true;
        rt_lv_bar_wait(bar, nt, gen);
        return;
    }

    for (int li = 0; li < ds->n_layers; ++li) {
        const RtLsDraftLayer *L = &ds->layers[li];
        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch_qkv, memory_order_relaxed);
                if (u0 >= qkv_tot) break;
                int64_t u1 = u0 + ch_qkv < qkv_tot ? u0 + ch_qkv : qkv_tot;
                for (int64_t u = u0; u < u1; ++u) {
                    if (u < pq) {
                        int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                        rt_qd_tile(c->tier, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_q, (const uint16_t *)L->sc_q, nb_d, 2 * u, 2, tmp);
                        memcpy(c->q + c0, tmp, (size_t)nc * sizeof(float));
                        memcpy(c->q + d + c0, tmp + 32, (size_t)nc * sizeof(float));
                    } else if (u < pq + pk) {
                        int64_t p = u - pq, c0 = p * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                        rt_qd_tile(c->tier, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_k, (const uint16_t *)L->sc_k, nb_d, 2 * p, 2, tmp);
                        memcpy(c->k + c0, tmp, (size_t)nc * sizeof(float));
                        memcpy(c->k + ds->kw + c0, tmp + 32, (size_t)nc * sizeof(float));
                    } else {
                        int64_t p = u - pq - pk, c0 = p * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                        rt_qd_tile(c->tier, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_v, (const uint16_t *)L->sc_v, nb_d, 2 * p, 2, tmp);
                        memcpy(c->v + c0, tmp, (size_t)nc * sizeof(float));
                        memcpy(c->v + ds->kw + c0, tmp + 32, (size_t)nc * sizeof(float));
                    }
                }
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
        } else {
            int64_t q0 = pq * tid / nt, q1 = pq * (tid + 1) / nt;
            for (int64_t u = q0; u < q1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_qd_tile(c->tier, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_q, (const uint16_t *)L->sc_q, nb_d, 2 * u, 2, tmp);
                memcpy(c->q + c0, tmp, (size_t)nc * sizeof(float));
                memcpy(c->q + d + c0, tmp + 32, (size_t)nc * sizeof(float));
            }
            int64_t k0 = pk * tid / nt, k1 = pk * (tid + 1) / nt;
            for (int64_t u = k0; u < k1; ++u) {
                int64_t c0 = u * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                rt_qd_tile(c->tier, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_k, (const uint16_t *)L->sc_k, nb_d, 2 * u, 2, tmp);
                memcpy(c->k + c0, tmp, (size_t)nc * sizeof(float));
                memcpy(c->k + ds->kw + c0, tmp + 32, (size_t)nc * sizeof(float));
            }
            for (int64_t u = k0; u < k1; ++u) {
                int64_t c0 = u * 32, nc = ds->kw - c0 < 32 ? ds->kw - c0 : 32;
                rt_qd_tile(c->tier, f, c->qa_d, d, c->da_d, c->corr_d, L->qw_v, (const uint16_t *)L->sc_v, nb_d, 2 * u, 2, tmp);
                memcpy(c->v + c0, tmp, (size_t)nc * sizeof(float));
                memcpy(c->v + ds->kw + c0, tmp + 32, (size_t)nc * sizeof(float));
            }
        }
        rt_lv_bar_wait(bar, nt, gen);

        bool inline_aq = ((gqa_ratio * hd) % RT_QD_QK) == 0;
        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            float *kh0 = c->k + kv_h * hd, *kh1 = c->k + ds->kw + kv_h * hd;
            rt_lv_rope_head(kh0, cr0, sr0, hd);
            rt_lv_rope_head(kh1, cr1, sr1, hd);
            memcpy(L->k_pool + kv_soff0 + (size_t)kv_h * kv_stride, kh0, (size_t)hd * sizeof(float));
            memcpy(L->v_pool + kv_soff0 + (size_t)kv_h * kv_stride, c->v + kv_h * hd, (size_t)hd * sizeof(float));
            memcpy(L->k_pool + kv_soff1 + (size_t)kv_h * kv_stride, kh1, (size_t)hd * sizeof(float));
            memcpy(L->v_pool + kv_soff1 + (size_t)kv_h * kv_stride, c->v + ds->kw + kv_h * hd, (size_t)hd * sizeof(float));
            /* On the last layer, row 0 only needs KV written (skip_lm semantics); run attn/MLP only for row 1. */
            const int r_start = (li + 1 == ds->n_layers) ? 1 : 0;
            int64_t qh0 = kv_h * gqa_ratio;
            for (int r = r_start; r < 2; ++r) {
                const double *cr = r == 0 ? cr0 : cr1, *sr = r == 0 ? sr0 : sr1;
                int64_t klim = pos0 + 1 + r;
                for (int64_t g = 0; g < gqa_ratio; ++g) rt_lv_rope_head(c->q + r * d + (qh0 + g) * hd, cr, sr, hd);
                int64_t g = 0;
#if defined(__AVX512F__)
                if (hd == 32) {
                    for (; g + 2 <= gqa_ratio; g += 2)
                        rt_paged_attn_gqa2_d32_avx512(c->q + r * d + (qh0 + g) * 32, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, klim, ds->attn_scale, c->att + r * d + (qh0 + g) * 32);
                } else if (hd == 64) {
                    for (; g + 4 <= gqa_ratio; g += 4)
                        rt_paged_attn_gqa4_d64_avx512(c->q + r * d + (qh0 + g) * 64, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, klim, ds->attn_scale, c->att + r * d + (qh0 + g) * 64);
                } else if (hd == 128) {
                    for (; g + 4 <= gqa_ratio; g += 4)
                        rt_paged_attn_gqa4_d128_avx512(c->q + r * d + (qh0 + g) * 128, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, klim, ds->attn_scale, c->att + r * d + (qh0 + g) * 128);
                }
#endif
                for (; g < gqa_ratio; ++g)
                    rt_paged_attn_head(c->q + r * d + (qh0 + g) * hd, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, hd, klim, ds->attn_scale, att_acc, att_f64, c->att + r * d + (qh0 + g) * hd);
                if (inline_aq) {
                    int64_t b0 = (qh0 * hd) / RT_QD_QK, bn = (gqa_ratio * hd) / RT_QD_QK;
                    for (int64_t bi = 0; bi < bn; ++bi)
                        if (!rt_qd_quant_block(c->att + r * d + (b0 + bi) * RT_QD_QK, bias,
                                               c->qa_d + r * d + (b0 + bi) * RT_QD_QK,
                                               &c->da_d[r * nb_d + b0 + bi], &c->corr_d[r * nb_d + b0 + bi], c->tier))
                            atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
                }
            }
        }
        const int r_start = (li + 1 == ds->n_layers) ? 1 : 0;
        const int64_t m_tail = 2 - r_start;
        rt_lv_bar_wait(bar, nt, gen);
        if (inline_aq) {
            if (atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else {
            for (int r = r_start + tid; r < 2; r += nt)
                if (!rt_qd_quant_row(c->att + r * d, nb_d, bias, c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                    atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
            rt_lv_bar_wait(bar, nt, gen);
            if (atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        }

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_o, ch_o, memory_order_relaxed);
                if (u0 >= pq) break;
                int64_t u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                for (int64_t u = u0; u < u1; ++u) {
                    int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                    rt_qd_tile(c->tier, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d, L->qw_o, (const uint16_t *)L->sc_o, nb_d, 2 * u, m_tail, tmp);
                    for (int64_t ri = 0; ri < m_tail; ++ri) {
                        int64_t ro = (r_start + ri) * d;
                        for (int64_t j = 0; j < nc; ++j) c->r[ro + c0 + j] = c->x[ro + c0 + j] + tmp[ri * 32 + j];
                    }
                }
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
        } else {
            int64_t o0 = pq * tid / nt, o1 = pq * (tid + 1) / nt;
            for (int64_t u = o0; u < o1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_qd_tile(c->tier, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d, L->qw_o, (const uint16_t *)L->sc_o, nb_d, 2 * u, m_tail, tmp);
                for (int64_t ri = 0; ri < m_tail; ++ri) {
                    int64_t ro = (r_start + ri) * d;
                    for (int64_t j = 0; j < nc; ++j) c->r[ro + c0 + j] = c->x[ro + c0 + j] + tmp[ri * 32 + j];
                }
            }
        }
        rt_lv_bar_wait(bar, nt, gen);

        for (int r = r_start + tid; r < 2; r += nt)
            if (!rt_ls_rmsnorm_prep(ds->mode, c->r + r * d, L->norm2_w, c->h + r * d, d, ds->invd, ds->eps,
                                    c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                atomic_store_explicit(&c->q_bad_norm2, true, memory_order_relaxed);
        rt_lv_bar_wait(bar, nt, gen);
        if (atomic_load_explicit(&c->q_bad_norm2, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_mlp, ch_mlp, memory_order_relaxed);
                if (u0 >= pff) break;
                int64_t u1 = u0 + ch_mlp < pff ? u0 + ch_mlp : pff;
                for (int64_t u = u0; u < u1; ++u) {
                    int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                    rt_qd_tile(c->tier, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d, L->qw_g, (const uint16_t *)L->sc_g, nb_d, 2 * u, m_tail, gbuf);
                    rt_qd_tile(c->tier, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d, L->qw_u, (const uint16_t *)L->sc_u, nb_d, 2 * u, m_tail, ubuf);
                    for (int64_t ri = 0; ri < m_tail; ++ri) {
                        int r = r_start + (int)ri;
                        int64_t j = 0;
#if defined(__AVX512F__)
                        for (; j + 16 <= nc; j += 16)
                            _mm512_storeu_ps(tmp + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + ri * 32 + j)), _mm512_loadu_ps(ubuf + ri * 32 + j)));
#endif
                        for (; j < nc; ++j) tmp[j] = rt_silu_f32(gbuf[ri * 32 + j]) * ubuf[ri * 32 + j];
                        if (!rt_qd_quant_block(tmp, bias, c->qa_ff + r * ff + c0, &c->da_ff[r * nb_ff + u], &c->corr_ff[r * nb_ff + u], c->tier))
                            atomic_store_explicit(&c->q_bad_mlp, true, memory_order_relaxed);
                    }
                }
            }
            if (tid == 0) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        } else {
            int64_t u0 = pff * tid / nt, u1 = pff * (tid + 1) / nt;
            for (int64_t u = u0; u < u1; ++u) {
                int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                rt_qd_tile(c->tier, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d, L->qw_g, (const uint16_t *)L->sc_g, nb_d, 2 * u, m_tail, gbuf);
                rt_qd_tile(c->tier, f, c->qa_d + r_start * d, d, c->da_d + r_start * nb_d, c->corr_d + r_start * nb_d, L->qw_u, (const uint16_t *)L->sc_u, nb_d, 2 * u, m_tail, ubuf);
                for (int64_t ri = 0; ri < m_tail; ++ri) {
                    int r = r_start + (int)ri;
                    int64_t j = 0;
#if defined(__AVX512F__)
                    for (; j + 16 <= nc; j += 16)
                        _mm512_storeu_ps(tmp + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + ri * 32 + j)), _mm512_loadu_ps(ubuf + ri * 32 + j)));
#endif
                    for (; j < nc; ++j) tmp[j] = rt_silu_f32(gbuf[ri * 32 + j]) * ubuf[ri * 32 + j];
                    if (!rt_qd_quant_block(tmp, bias, c->qa_ff + r * ff + c0, &c->da_ff[r * nb_ff + u], &c->corr_ff[r * nb_ff + u], c->tier))
                        atomic_store_explicit(&c->q_bad_mlp, true, memory_order_relaxed);
                }
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (atomic_load_explicit(&c->q_bad_mlp, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }

        if (use_dyn) {
            for (;;) {
                int64_t u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_o, memory_order_relaxed);
                if (u0 >= pq) break;
                int64_t u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
                for (int64_t u = u0; u < u1; ++u) {
                    int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                    rt_qd_tile(c->tier, f, c->qa_ff + r_start * ff, ff, c->da_ff + r_start * nb_ff, c->corr_ff + r_start * nb_ff, L->qw_d, (const uint16_t *)L->sc_d, nb_ff, 2 * u, m_tail, tmp);
                    for (int64_t ri = 0; ri < m_tail; ++ri) {
                        int64_t ro = (r_start + ri) * d;
                        for (int64_t j = 0; j < nc; ++j) c->x[ro + c0 + j] = c->r[ro + c0 + j] + tmp[ri * 32 + j];
                    }
                }
            }
            if (tid == 0) {
                if (li + 1 < ds->n_layers) atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
                else atomic_store_explicit(&c->dyn_lm, 0, memory_order_relaxed);
            }
        } else {
            int64_t d0 = pq * tid / nt, d1 = pq * (tid + 1) / nt;
            for (int64_t u = d0; u < d1; ++u) {
                int64_t c0 = u * 32, nc = d - c0 < 32 ? d - c0 : 32;
                rt_qd_tile(c->tier, f, c->qa_ff + r_start * ff, ff, c->da_ff + r_start * nb_ff, c->corr_ff + r_start * nb_ff, L->qw_d, (const uint16_t *)L->sc_d, nb_ff, 2 * u, m_tail, tmp);
                for (int64_t ri = 0; ri < m_tail; ++ri) {
                    int64_t ro = (r_start + ri) * d;
                    for (int64_t j = 0; j < nc; ++j) c->x[ro + c0 + j] = c->r[ro + c0 + j] + tmp[ri * 32 + j];
                }
            }
        }
        rt_lv_bar_wait(bar, nt, gen);

        if (li + 1 < ds->n_layers) {
            for (int r = tid; r < 2; r += nt)
                if (!rt_ls_rmsnorm_prep(ds->mode, c->x + r * d, ds->layers[li + 1].norm1_w, c->h + r * d, d, ds->invd, ds->eps,
                                        c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                    atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
            rt_lv_bar_wait(bar, nt, gen);
            if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else {
            /* Only row 1 (tok1) needs final_norm + lm_head to propose props[0]! */
            if (tid == 0) rt_lv_rmsnorm_row(c->x + d, ds->final_norm_w, c->h, d, ds->invd, ds->eps);
            rt_lv_bar_wait(bar, nt, gen);
        }
    }

    float bv = -FLT_MAX;
    int64_t bi = -1;
    double lsum = 0.0;
    bool nf = false;
    int64_t st_u0 = plm * tid / nt, st_u1 = plm * (tid + 1) / nt;
    bool st_done = false;
    for (;;) {
        int64_t u0, u1;
        if (use_dyn) {
            u0 = atomic_fetch_add_explicit(&c->dyn_lm, ch_lm, memory_order_relaxed);
            if (u0 >= plm) break;
            u1 = u0 + ch_lm < plm ? u0 + ch_lm : plm;
        } else {
            if (st_done) break;
            st_done = true;
            u0 = st_u0; u1 = st_u1;
        }
        for (int64_t u = u0; u < u1; ++u) {
            int64_t c0 = u * 32, nc = ds->v - c0 < 32 ? ds->v - c0 : 32;
            if (ds->lm_kind == 1) {
#if defined(__AVX512F__)
                rt_qgemm_q8_m1_avx512(c->h, (const int8_t *)(ds->lm_qw + c0 * d), ds->lm_sc + c0,
                                      tmp, d, 0, nc, RT_QGEMM_IMPL_AVX512);
#endif
            } else if (ds->lm_kind == 2) {
                rt_ls_lm_f16_tile(c->h, ds->lm_f16 + c0 * d, d, nc, tmp);
            } else {
                rt_gemv_f32_nrange(c->h, ds->lm_fp + c0 * d, tmp, nc, d, true, 0, nc);
            }
            for (int64_t j = 0; j < nc; ++j) {
                float val = tmp[j];
                if (rt_qd_nonfinite(val)) nf = true;
                else {
                    lsum += (double)val;
                    if (bi < 0 || val > bv || (val == bv && (c0 + j) < bi)) { bv = val; bi = c0 + j; }
                }
            }
        }
    }
    c->best_val[tid] = bv; c->best_idx[tid] = bi; c->sum[tid] = lsum; c->nonfinite[tid] = nf;
}

/* Single-row FP32 q4_g32 fallback matching rt_ls_draft_body bit-for-bit for rows failing VNNI quant. */
static inline void rt_ls_q4g32_f32_row(const float *a_row, const uint8_t *qw_c0,
                                       const float *sc_c0, float *out32, int64_t K, int64_t nc) {
#if defined(__AVX512F__)
    const int64_t ng = K / 32, hk = K / 2;
    double a_l1 = 0.0;
    if (__builtin_expect(!rt_q4_a_row_safe_l1(a_row, K, &a_l1), 0)) {
        for (int64_t j = 0; j < nc; ++j)
            out32[j] = rt_ls_q4g32_dot_f64(a_row, qw_c0 + j * hk, sc_c0 + j * ng, ng);
        return;
    }
    if (K <= 512) {
        _Alignas(64) float as[512];
        rt_ls_q4g32_split_a(a_row, as, K);
        rt_ls_q4g32_presplit(a_row, as, qw_c0, sc_c0, out32, K, 0, nc);
        return;
    }
    float tile_smax = 0.0f;
    const double gamma = rt_q4_cancel_gamma(ng, 32);
    if (__builtin_expect(!rt_q4_scales_safe_max(sc_c0, nc * ng, &tile_smax), 0)) {
        for (int64_t j = 0; j < nc; ++j) {
            float col_smax = 0.0f;
            out32[j] = rt_q4_scales_safe_max(sc_c0 + j * ng, ng, &col_smax)
                ? rt_q4_finish_cancel_f32(rt_q4_dot_canon_avx512(a_row, qw_c0 + j * hk, sc_c0 + j * ng, ng, 32),
                                          rt_q4_cancel_thresh_bits_up(a_l1, col_smax, gamma), a_l1,
                                          a_row, qw_c0 + j * hk, sc_c0 + j * ng, ng, 32, gamma)
                : rt_ls_q4g32_dot_f64(a_row, qw_c0 + j * hk, sc_c0 + j * ng, ng);
        }
        return;
    }
    RtQgemmTask qt;
    memset(&qt, 0, sizeof(qt));
    qt.a = a_row; qt.qw = qw_c0; qt.sw = sc_c0; qt.out = out32;
    qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
    qt.m = 1; qt.n = nc; qt.k = K; qt.a_k_stride = K; qt.group_size = 32;
    qt.q4_a_row_al1 = &a_l1;
    rt_qgemm_q4_g32_m1_avx512_ex(&qt, 0, nc, tile_smax);
#else
    (void)a_row; (void)qw_c0; (void)sc_c0; (void)out32; (void)K; (void)nc;
#endif
}

/* Helper: computes one 32-col panel pair [c0, c0+nc) for M prefill rows in 16-row strips into dst
 * (stride ldc, optional residual add from res when res != NULL). When q4_vnni is false but row_ok
 * is non-NULL, dispatches each row using its own row_ok[r] so valid rows match sequential prefill. */
static inline void rt_ls_prefill_proj_u(const RtLsDraftCtx *c, int64_t M, int64_t K, int64_t N,
                                        const float *in_f32, const int8_t *qa, const float *da,
                                        const int32_t *corr, const float *wsc, const double *wal1,
                                        const uint8_t *waz, bool q4_vnni, const uint8_t *row_ok,
                                        const uint8_t *a_safe, const uint8_t *wp, const uint8_t *qw,
                                        const void *sc, const float *res, float *dst, int64_t ldc, int64_t u) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t nb = K / RT_QD_QK, hk = K / 2;
    (void)hk;
    const int64_t c0 = u * 32, nc = N - c0 < 32 ? N - c0 : 32;
    float tmp[16 * 32];
    if (ds->mode == 3) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
        if (wp && q4_vnni) {
            rt_ls_wpq4_panel(wp, in_f32, qa, corr, wsc, wal1, waz, 0, M, N, K, u, dst, res);
            return;
        }
#else
        (void)wp; (void)wsc; (void)wal1; (void)waz; (void)q4_vnni; (void)row_ok;
#endif
        for (int64_t r0 = 0; r0 < M; r0 += 16) {
            int64_t mr = M - r0 < 16 ? M - r0 : 16;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            bool strip_ok = q4_vnni;
            if (!strip_ok && row_ok) {
                strip_ok = true;
                for (int64_t ri = 0; ri < mr; ++ri)
                    if (!row_ok[r0 + ri]) { strip_ok = false; break; }
            }
            if (strip_ok) {
                if (wp) {
                    rt_ls_wpq4_panel(wp, in_f32, qa, corr, wsc, wal1, waz, r0, mr, N, K, u, dst, res);
                    continue;
                }
                rt_ls_q4g32_vnni_m_preq_range(in_f32 + r0 * K, qa + r0 * hk, qa + (M + r0) * hk, da + r0 * nb, corr + r0 * nb,
                                              qw + c0 * hk, (const float *)sc + c0 * nb, tmp, 32, mr, K, 0, nc);
            } else if (row_ok) {
                if (wp) {
                    for (int64_t ri = 0; ri < mr; ++ri) {
                        int64_t r = r0 + ri;
                        if (row_ok[r]) {
                            rt_ls_wpq4_panel(wp, in_f32, qa, corr, wsc, wal1, waz, r, 1, N, K, u, dst, res);
                        } else {
                            rt_ls_q4g32_f32_row(in_f32 + r * K, qw + c0 * hk, (const float *)sc + c0 * nb, tmp, K, nc);
                            float *dr = dst + r * ldc + c0;
                            if (res) {
                                const float *rr = res + r * ldc + c0;
                                for (int64_t j = 0; j < nc; ++j) dr[j] = rr[j] + tmp[j];
                            } else {
                                memcpy(dr, tmp, (size_t)nc * sizeof(float));
                            }
                        }
                    }
                    continue;
                }
                for (int64_t ri = 0; ri < mr; ++ri) {
                    int64_t r = r0 + ri;
                    if (row_ok[r])
                        rt_ls_q4g32_vnni_m_preq_range(in_f32 + r * K, qa + r * hk, qa + (M + r) * hk, da + r * nb, corr + r * nb,
                                                      qw + c0 * hk, (const float *)sc + c0 * nb, tmp + ri * 32, 32, 1, K, 0, nc);
                    else
                        rt_ls_q4g32_f32_row(in_f32 + r * K, qw + c0 * hk, (const float *)sc + c0 * nb, tmp + ri * 32, K, nc);
                }
            } else
#endif
            {
#if defined(__AVX512F__)
                const float *sw_c0 = (const float *)sc + c0 * nb;
                bool safe_blk = true;
                for (int64_t ri = 0; ri < mr && safe_blk; ++ri)
                    if (__builtin_expect(!(a_safe ? (a_safe[r0 + ri] != 0) : rt_q4_a_row_safe(in_f32 + (r0 + ri) * K, K)), 0))
                        safe_blk = false;
                float blk_smax = 0.0f;
                if (safe_blk && __builtin_expect(!rt_q4_scales_safe_max(sw_c0, nc * nb, &blk_smax), 0)) safe_blk = false;
                if (__builtin_expect(!safe_blk, 0)) {
                    for (int64_t ri = 0; ri < mr; ++ri)
                        rt_ls_q4g32_f32_row(in_f32 + (r0 + ri) * K, qw + c0 * hk, sw_c0, tmp + ri * 32, K, nc);
                } else {
                    RtQgemmTask qt;
                    memset(&qt, 0, sizeof(qt));
                    qt.a = in_f32 + r0 * K; qt.qw = qw + c0 * hk; qt.sw = sw_c0;
                    qt.out = tmp; qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
                    qt.m = mr; qt.n = 32; qt.k = K; qt.a_k_stride = K; qt.group_size = 32;
                    rt_qgemm_q4_g32_mgt1_avx512_ex(&qt, 0, nc, blk_smax);
                }
#else
                (void)in_f32; (void)qa; (void)da; (void)corr; (void)qw; (void)sc; (void)a_safe;
#endif
            }
            for (int64_t ri = 0; ri < mr; ++ri) {
                float *dr = dst + (r0 + ri) * ldc + c0;
                const float *tr = tmp + ri * 32;
                if (res) {
                    const float *rr = res + (r0 + ri) * ldc + c0;
                    for (int64_t j = 0; j < nc; ++j) dr[j] = rr[j] + tr[j];
                } else {
                    memcpy(dr, tr, (size_t)nc * sizeof(float));
                }
            }
        }
        return;
    }
    const RtQdFmt f = ds->mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
    for (int64_t r0 = 0; r0 < M; r0 += 16) {
        int64_t mr = M - r0 < 16 ? M - r0 : 16;
        rt_qd_tile(c->tier, f, qa + r0 * K, K, da + r0 * nb, corr + r0 * nb,
                   qw, (const uint16_t *)sc, nb, 2 * u, mr, tmp);
        for (int64_t ri = 0; ri < mr; ++ri) {
            float *dr = dst + (r0 + ri) * ldc + c0;
            const float *tr = tmp + ri * 32;
            if (res) {
                const float *rr = res + (r0 + ri) * ldc + c0;
                for (int64_t j = 0; j < nc; ++j) dr[j] = rr[j] + tr[j];
            } else {
                memcpy(dr, tr, (size_t)nc * sizeof(float));
            }
        }
    }
}

/* Multi-threaded batched M-token inline draft prefill (2 <= M <= 64) for all draft modes
 * (ggml_q8_0 / ggml_q4_0 / q4_g32), populating the draft KV cache inside the single persistent
 * pool while skipping the last layer's O/MLP/down projections and lm_head completely. */
static void rt_ls_draft_prefill_batch(RtLsDraftCtx *c, int tid, int nt, uint32_t *gen, RtLvBar *bar,
                                      const int32_t *pref, int64_t base_pos, int64_t M) {
    const RtLsDraftSpec *ds = c->ds;
    const int64_t d = ds->d, ff = ds->ff, nh = ds->nh, nk = ds->nk, hd = ds->hd, bs = ds->bs;
    const int64_t gqa_ratio = nh / nk, nb_d = d / RT_QD_QK, nb_ff = ff / RT_QD_QK;
    const int64_t pq = (d + 31) / 32, pk = (ds->kw + 31) / 32, qkv_tot = pq + 2 * pk;
    const int64_t pff = (ff + 31) / 32;
    const int32_t bias = ds->mode == 1 ? 128 : 8;
    const bool q4_use_wp = ds->mode == 3 && ds->has_wpq4;
    const bool q4_can_vnni_d = ds->mode == 3 && (q4_use_wp || ((d % 128) == 0 && (d / 32) <= 65536 && rt_wpack_vnni_supported()));
    const bool q4_can_vnni_ff = ds->mode == 3 && (q4_use_wp || ((ff % 128) == 0 && (ff / 32) <= 65536 && rt_wpack_vnni_supported()));
    (void)q4_use_wp; (void)q4_can_vnni_d; (void)q4_can_vnni_ff;
    const bool use_dyn = (nt >= 4 && qkv_tot >= (int64_t)nt * 2);
    const int64_t ch_qkv = qkv_tot / ((int64_t)nt * 8) > 1 ? qkv_tot / ((int64_t)nt * 8) : 1;
    const int64_t ch_o = pq / ((int64_t)nt * 8) > 1 ? pq / ((int64_t)nt * 8) : 1;
    const int64_t ch_mlp = pff / ((int64_t)nt * 8) > 1 ? pff / ((int64_t)nt * 8) : 1;
    const size_t kv_stride = (size_t)bs * (size_t)hd;
    float stack_acc[256], gbuf[16 * 32], ubuf[16 * 32], tmp32[32];
    float *att_acc = c->attn_scratch ? (c->attn_scratch + (size_t)tid * (size_t)hd) : stack_acc;
    double *att_f64 = c->attn_scratch_f64 ? (c->attn_scratch_f64 + (size_t)tid * (size_t)hd) : NULL;

    if (tid == 0) {
        c->bad = false;
        c->q4_vnni_d = false;
        c->q4_vnni_ff = false;
        atomic_store_explicit(&c->q_bad, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_norm2, false, memory_order_relaxed);
        atomic_store_explicit(&c->q_bad_mlp, false, memory_order_relaxed);
        atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
    }
    rt_lv_bar_wait(bar, nt, gen);

    for (int64_t r = tid; r < M; r += nt) {
        memcpy(c->x + r * d, ds->emb + (int64_t)pref[r] * d, (size_t)d * sizeof(float));
        if (!rt_ls_rmsnorm_prep(ds->mode, c->x + r * d, ds->layers[0].norm1_w, c->h + r * d, d, ds->invd, ds->eps,
                                c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
            atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
        else if (ds->mode == 3) {
            c->a_safe_d[r] = rt_q4_a_row_safe(c->h + r * d, d) ? 1 : 0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
            if (q4_use_wp) {
                bool ok_q = rt_ls_wpq4_quant_row(c->h, r, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d);
                c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                if (!ok_q) atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
            } else if (q4_can_vnni_d) {
                bool ok_q = rt_ls_q4g32_quant_a_vnni(c->h + r * d, d, c->qa_d + r * (d / 2),
                                                     c->qa_d + (M + r) * (d / 2),
                                                     c->da_d + r * nb_d, c->corr_d + r * nb_d);
                c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                if (!ok_q) atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
            }
#endif
        }
    }
    rt_lv_bar_wait(bar, nt, gen);
    if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
        if (tid == 0) c->bad = true;
        rt_lv_bar_wait(bar, nt, gen);
        return;
    }
    if (ds->mode == 3) {
        if (tid == 0) {
            c->q4_vnni_d = q4_can_vnni_d && !atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed);
            atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);
    }

    for (int li = 0; li < ds->n_layers; ++li) {
        const RtLsDraftLayer *L = &ds->layers[li];
        const uint8_t *rok_d = q4_can_vnni_d ? c->q4_row_ok_d : NULL;
        const uint8_t *rok_ff = q4_can_vnni_ff ? c->q4_row_ok_ff_v : NULL;
        bool st_done = false;
        int64_t st_u0 = qkv_tot * tid / nt, st_u1 = qkv_tot * (tid + 1) / nt;
        for (;;) {
            int64_t u0, u1;
            if (use_dyn) {
                u0 = atomic_fetch_add_explicit(&c->dyn_qkv, ch_qkv, memory_order_relaxed);
                if (u0 >= qkv_tot) break;
                u1 = u0 + ch_qkv < qkv_tot ? u0 + ch_qkv : qkv_tot;
            } else {
                if (st_done) break;
                st_done = true; u0 = st_u0; u1 = st_u1;
            }
            for (int64_t u = u0; u < u1; ++u) {
                if (u < pq) {
                    if (li + 1 < ds->n_layers)
                        rt_ls_prefill_proj_u(c, M, d, d, c->h, c->qa_d, c->da_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, c->q4_vnni_d, rok_d,
                                             c->a_safe_d, q4_use_wp ? L->wp_q : NULL, L->qw_q, L->sc_q, NULL, c->q, d, u);
                } else if (u < pq + pk) {
                    rt_ls_prefill_proj_u(c, M, d, ds->kw, c->h, c->qa_d, c->da_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, c->q4_vnni_d, rok_d,
                                         c->a_safe_d, q4_use_wp ? L->wp_k : NULL, L->qw_k, L->sc_k, NULL, c->k, ds->kw, u - pq);
                } else {
                    rt_ls_prefill_proj_u(c, M, d, ds->kw, c->h, c->qa_d, c->da_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, c->q4_vnni_d, rok_d,
                                         c->a_safe_d, q4_use_wp ? L->wp_v : NULL, L->qw_v, L->sc_v, NULL, c->v, ds->kw, u - pq - pk);
                }
            }
        }
        if (tid == 0) {
            atomic_store_explicit(&c->dyn_o, 0, memory_order_relaxed);
            atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);

        for (int64_t kv_h = tid; kv_h < nk; kv_h += nt) {
            for (int64_t r = 0; r < M; ++r) {
                int64_t pos = base_pos + r;
                float *kh = c->k + r * ds->kw + kv_h * hd;
                rt_lv_rope_head(kh, ds->cos_tab + pos * hd, ds->sin_tab + pos * hd, hd);
                size_t soff = (size_t)ds->bt[pos / bs] * (size_t)nk * kv_stride + (size_t)(pos % bs) * (size_t)hd;
                memcpy(L->k_pool + soff + (size_t)kv_h * kv_stride, kh, (size_t)hd * sizeof(float));
                memcpy(L->v_pool + soff + (size_t)kv_h * kv_stride, c->v + r * ds->kw + kv_h * hd, (size_t)hd * sizeof(float));
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        /* Final layer only needs its KV cache populated; skip attention, O, MLP, down, and lm_head! */
        if (li + 1 == ds->n_layers) return;

        bool inline_aq = ds->mode != 3 && (((gqa_ratio * hd) % RT_QD_QK) == 0);
        int64_t attn_tot = M * nk;
        for (int64_t w = tid; w < attn_tot; w += nt) {
            int64_t r = w / nk, kv_h = w % nk;
            int64_t pos = base_pos + r, qh0 = kv_h * gqa_ratio;
            const double *cr = ds->cos_tab + pos * hd, *sr = ds->sin_tab + pos * hd;
            for (int64_t g = 0; g < gqa_ratio; ++g)
                rt_lv_rope_head(c->q + r * d + (qh0 + g) * hd, cr, sr, hd);
            int64_t g = 0;
#if defined(__AVX512F__)
            if (hd == 32) {
                for (; g + 2 <= gqa_ratio; g += 2)
                    rt_paged_attn_gqa2_d32_avx512(c->q + r * d + (qh0 + g) * 32, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, pos + 1, ds->attn_scale, c->att + r * d + (qh0 + g) * 32);
            } else if (hd == 64) {
                for (; g + 4 <= gqa_ratio; g += 4)
                    rt_paged_attn_gqa4_d64_avx512(c->q + r * d + (qh0 + g) * 64, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, pos + 1, ds->attn_scale, c->att + r * d + (qh0 + g) * 64);
            } else if (hd == 128) {
                for (; g + 4 <= gqa_ratio; g += 4)
                    rt_paged_attn_gqa4_d128_avx512(c->q + r * d + (qh0 + g) * 128, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, pos + 1, ds->attn_scale, c->att + r * d + (qh0 + g) * 128);
            }
#endif
            for (; g < gqa_ratio; ++g)
                rt_paged_attn_head(c->q + r * d + (qh0 + g) * hd, L->k_pool, L->v_pool, ds->bt, nk, kv_h, bs, hd, pos + 1, ds->attn_scale, att_acc, att_f64, c->att + r * d + (qh0 + g) * hd);
            if (inline_aq) {
                int64_t b0 = (qh0 * hd) / RT_QD_QK, bn = (gqa_ratio * hd) / RT_QD_QK;
                for (int64_t bi = 0; bi < bn; ++bi)
                    if (!rt_qd_quant_block(c->att + r * d + (b0 + bi) * RT_QD_QK, bias,
                                           c->qa_d + r * d + (b0 + bi) * RT_QD_QK,
                                           &c->da_d[r * nb_d + b0 + bi], &c->corr_d[r * nb_d + b0 + bi], c->tier))
                        atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (ds->mode != 3) {
            if (!inline_aq) {
                for (int64_t r = tid; r < M; r += nt)
                    if (!rt_qd_quant_row(c->att + r * d, nb_d, bias, c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                        atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
                rt_lv_bar_wait(bar, nt, gen);
            }
            if (atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else if (ds->mode == 3) {
            for (int64_t r = tid; r < M; r += nt) {
                c->a_safe_d[r] = rt_q4_a_row_safe(c->att + r * d, d) ? 1 : 0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                if (q4_can_vnni_d) {
                    bool ok_q = q4_use_wp
                        ? rt_ls_wpq4_quant_row(c->att, r, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d)
                        : rt_ls_q4g32_quant_a_vnni(c->att + r * d, d, c->qa_d + r * (d / 2),
                                                   c->qa_d + (M + r) * (d / 2),
                                                   c->da_d + r * nb_d, c->corr_d + r * nb_d);
                    c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                    if (!ok_q) atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
                }
#endif
            }
            rt_lv_bar_wait(bar, nt, gen);
            if (tid == 0) {
                c->q4_vnni_d = q4_can_vnni_d && !atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed);
                atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
            }
            rt_lv_bar_wait(bar, nt, gen);
        }

        st_done = false; st_u0 = pq * tid / nt; st_u1 = pq * (tid + 1) / nt;
        for (;;) {
            int64_t u0, u1;
            if (use_dyn) {
                u0 = atomic_fetch_add_explicit(&c->dyn_o, ch_o, memory_order_relaxed);
                if (u0 >= pq) break;
                u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
            } else {
                if (st_done) break;
                st_done = true; u0 = st_u0; u1 = st_u1;
            }
            for (int64_t u = u0; u < u1; ++u)
                rt_ls_prefill_proj_u(c, M, d, d, c->att, c->qa_d, c->da_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, c->q4_vnni_d, rok_d,
                                     c->a_safe_d, q4_use_wp ? L->wp_o : NULL, L->qw_o, L->sc_o, c->x, c->r, d, u);
        }
        if (tid == 0) {
            atomic_store_explicit(&c->dyn_mlp, 0, memory_order_relaxed);
            atomic_store_explicit(&c->q_bad_norm2, false, memory_order_relaxed);
            atomic_store_explicit(&c->q_bad_mlp, false, memory_order_relaxed);
            if (ds->mode == 3 && q4_can_vnni_ff)
                for (int64_t r = 0; r < M; ++r)
                    atomic_store_explicit(&c->q4_row_ok_ff[r], 1, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);

        for (int64_t r = tid; r < M; r += nt) {
            if (!rt_ls_rmsnorm_prep(ds->mode, c->r + r * d, L->norm2_w, c->h + r * d, d, ds->invd, ds->eps,
                                    c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                atomic_store_explicit(&c->q_bad_norm2, true, memory_order_relaxed);
            else if (ds->mode == 3) {
                c->a_safe_d[r] = rt_q4_a_row_safe(c->h + r * d, d) ? 1 : 0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                if (q4_use_wp) {
                    bool ok_q = rt_ls_wpq4_quant_row(c->h, r, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d);
                    c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                    if (!ok_q) atomic_store_explicit(&c->q_bad_norm2, true, memory_order_relaxed);
                } else if (q4_can_vnni_d) {
                    bool ok_q = rt_ls_q4g32_quant_a_vnni(c->h + r * d, d, c->qa_d + r * (d / 2),
                                                         c->qa_d + (M + r) * (d / 2),
                                                         c->da_d + r * nb_d, c->corr_d + r * nb_d);
                    c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                    if (!ok_q) atomic_store_explicit(&c->q_bad_norm2, true, memory_order_relaxed);
                }
#endif
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (ds->mode != 3) {
            if (atomic_load_explicit(&c->q_bad_norm2, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else {
            if (tid == 0) c->q4_vnni_d = q4_can_vnni_d && !atomic_load_explicit(&c->q_bad_norm2, memory_order_relaxed);
            rt_lv_bar_wait(bar, nt, gen);
        }

        st_done = false; st_u0 = pff * tid / nt; st_u1 = pff * (tid + 1) / nt;
        const RtQdFmt qdf = ds->mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
        for (;;) {
            int64_t u0, u1;
            if (use_dyn) {
                u0 = atomic_fetch_add_explicit(&c->dyn_mlp, ch_mlp, memory_order_relaxed);
                if (u0 >= pff) break;
                u1 = u0 + ch_mlp < pff ? u0 + ch_mlp : pff;
            } else {
                if (st_done) break;
                st_done = true; u0 = st_u0; u1 = st_u1;
            }
            for (int64_t u = u0; u < u1; ++u) {
                int64_t c0 = u * 32, nc = ff - c0 < 32 ? ff - c0 : 32;
                for (int64_t r0 = 0; r0 < M; r0 += 16) {
                    int64_t mr = M - r0 < 16 ? M - r0 : 16;
                    if (ds->mode == 3) {
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                        bool strip_ok = c->q4_vnni_d;
                        if (!strip_ok && rok_d) {
                            strip_ok = true;
                            for (int64_t ri = 0; ri < mr; ++ri)
                                if (!rok_d[r0 + ri]) { strip_ok = false; break; }
                        }
                        if (q4_use_wp && strip_ok) {
                            rt_ls_wpq4_panel_compact(L->wp_g, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, r0, mr, ff, d, u, gbuf);
                            rt_ls_wpq4_panel_compact(L->wp_u, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, r0, mr, ff, d, u, ubuf);
                        } else if (strip_ok) {
                            rt_ls_q4g32_vnni_m_preq_range(c->h + r0 * d, c->qa_d + r0 * (d / 2), c->qa_d + (M + r0) * (d / 2),
                                                          c->da_d + r0 * nb_d, c->corr_d + r0 * nb_d,
                                                          L->qw_g + c0 * (d / 2), (const float *)L->sc_g + c0 * nb_d,
                                                          gbuf, 32, mr, d, 0, nc);
                            rt_ls_q4g32_vnni_m_preq_range(c->h + r0 * d, c->qa_d + r0 * (d / 2), c->qa_d + (M + r0) * (d / 2),
                                                          c->da_d + r0 * nb_d, c->corr_d + r0 * nb_d,
                                                          L->qw_u + c0 * (d / 2), (const float *)L->sc_u + c0 * nb_d,
                                                          ubuf, 32, mr, d, 0, nc);
                        } else if (rok_d) {
                            for (int64_t ri = 0; ri < mr; ++ri) {
                                int64_t r = r0 + ri;
                                if (rok_d[r] && q4_use_wp) {
                                    rt_ls_wpq4_panel_compact(L->wp_g, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, r, 1, ff, d, u, gbuf + ri * 32);
                                    rt_ls_wpq4_panel_compact(L->wp_u, c->h, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->az_d, r, 1, ff, d, u, ubuf + ri * 32);
                                } else if (rok_d[r]) {
                                    rt_ls_q4g32_vnni_m_preq_range(c->h + r * d, c->qa_d + r * (d / 2), c->qa_d + (M + r) * (d / 2),
                                                                  c->da_d + r * nb_d, c->corr_d + r * nb_d,
                                                                  L->qw_g + c0 * (d / 2), (const float *)L->sc_g + c0 * nb_d,
                                                                  gbuf + ri * 32, 32, 1, d, 0, nc);
                                    rt_ls_q4g32_vnni_m_preq_range(c->h + r * d, c->qa_d + r * (d / 2), c->qa_d + (M + r) * (d / 2),
                                                                  c->da_d + r * nb_d, c->corr_d + r * nb_d,
                                                                  L->qw_u + c0 * (d / 2), (const float *)L->sc_u + c0 * nb_d,
                                                                  ubuf + ri * 32, 32, 1, d, 0, nc);
                                } else {
                                    rt_ls_q4g32_f32_row(c->h + r * d, L->qw_g + c0 * (d / 2), (const float *)L->sc_g + c0 * nb_d, gbuf + ri * 32, d, nc);
                                    rt_ls_q4g32_f32_row(c->h + r * d, L->qw_u + c0 * (d / 2), (const float *)L->sc_u + c0 * nb_d, ubuf + ri * 32, d, nc);
                                }
                            }
                        } else
#endif
                        {
#if defined(__AVX512F__)
                            const float *sg_c0 = (const float *)L->sc_g + c0 * nb_d;
                            const float *su_c0 = (const float *)L->sc_u + c0 * nb_d;
                            bool safe_a = true;
                            for (int64_t ri = 0; ri < mr && safe_a; ++ri)
                                if (__builtin_expect(!c->a_safe_d[r0 + ri], 0)) safe_a = false;
                            float smax_g = 0.0f, smax_u = 0.0f;
                            bool safe_g = safe_a && rt_q4_scales_safe_max(sg_c0, nc * nb_d, &smax_g);
                            bool safe_u = safe_a && rt_q4_scales_safe_max(su_c0, nc * nb_d, &smax_u);
                            RtQgemmTask qt;
                            memset(&qt, 0, sizeof(qt));
                            qt.a = c->h + r0 * d; qt.mode = RT_QUANT_Q4_G32; qt.impl = RT_QGEMM_IMPL_AVX512;
                            qt.m = mr; qt.n = 32; qt.k = d; qt.a_k_stride = d; qt.group_size = 32;
                            if (__builtin_expect(!safe_g, 0)) {
                                for (int64_t ri = 0; ri < mr; ++ri)
                                    rt_ls_q4g32_f32_row(c->h + (r0 + ri) * d, L->qw_g + c0 * (d / 2), sg_c0, gbuf + ri * 32, d, nc);
                            } else {
                                qt.qw = L->qw_g + c0 * (d / 2); qt.sw = sg_c0; qt.out = gbuf;
                                rt_qgemm_q4_g32_mgt1_avx512_ex(&qt, 0, nc, smax_g);
                            }
                            if (__builtin_expect(!safe_u, 0)) {
                                for (int64_t ri = 0; ri < mr; ++ri)
                                    rt_ls_q4g32_f32_row(c->h + (r0 + ri) * d, L->qw_u + c0 * (d / 2), su_c0, ubuf + ri * 32, d, nc);
                            } else {
                                qt.qw = L->qw_u + c0 * (d / 2); qt.sw = su_c0; qt.out = ubuf;
                                rt_qgemm_q4_g32_mgt1_avx512_ex(&qt, 0, nc, smax_u);
                            }
#endif
                        }
                        for (int64_t ri = 0; ri < mr; ++ri) {
                            int64_t r = r0 + ri;
                            float *mrp = c->mlp + r * ff + c0;
#if defined(__AVX512F__)
                            rt_ls_swiglu_q4_row(c->h + r * d, L->qw_g + c0 * (d / 2), (const float *)L->sc_g + c0 * nb_d,
                                                L->qw_u + c0 * (d / 2), (const float *)L->sc_u + c0 * nb_d,
                                                gbuf + ri * 32, ubuf + ri * 32, mrp, d, nc);
#else
                            for (int64_t j = 0; j < nc; ++j) mrp[j] = rt_silu_f32(gbuf[ri * 32 + j]) * ubuf[ri * 32 + j];
#endif
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                            if (!q4_use_wp && q4_can_vnni_ff && !rt_ls_q4g32_quant_a_vnni(mrp, 32,
                                                                            c->qa_ff + r * (ff / 2) + c0 / 2,
                                                                            c->qa_ff + (M + r) * (ff / 2) + c0 / 2,
                                                                            &c->da_ff[r * nb_ff + u], &c->corr_ff[r * nb_ff + u])) {
                                atomic_store_explicit(&c->q4_row_ok_ff[r], 0, memory_order_relaxed);
                                atomic_store_explicit(&c->q_bad_mlp, true, memory_order_relaxed);
                            }
#endif
                        }
                    } else {
                        rt_qd_tile(c->tier, qdf, c->qa_d + r0 * d, d, c->da_d + r0 * nb_d, c->corr_d + r0 * nb_d,
                                   L->qw_g, (const uint16_t *)L->sc_g, nb_d, 2 * u, mr, gbuf);
                        rt_qd_tile(c->tier, qdf, c->qa_d + r0 * d, d, c->da_d + r0 * nb_d, c->corr_d + r0 * nb_d,
                                   L->qw_u, (const uint16_t *)L->sc_u, nb_d, 2 * u, mr, ubuf);
                        for (int64_t ri = 0; ri < mr; ++ri) {
                            int64_t r = r0 + ri;
                            int64_t j = 0;
#if defined(__AVX512F__)
                            for (; j + 16 <= nc; j += 16)
                                _mm512_storeu_ps(tmp32 + j, _mm512_mul_ps(rt_avx512_silu_ps(_mm512_loadu_ps(gbuf + ri * 32 + j)), _mm512_loadu_ps(ubuf + ri * 32 + j)));
#endif
                            for (; j < nc; ++j) tmp32[j] = rt_silu_f32(gbuf[ri * 32 + j]) * ubuf[ri * 32 + j];
                            if (!rt_qd_quant_block(tmp32, bias, c->qa_ff + r * ff + c0,
                                                   &c->da_ff[r * nb_ff + u], &c->corr_ff[r * nb_ff + u], c->tier))
                                atomic_store_explicit(&c->q_bad_mlp, true, memory_order_relaxed);
                        }
                    }
                }
            }
        }
        if (tid == 0) atomic_store_explicit(&c->dyn_down, 0, memory_order_relaxed);
        rt_lv_bar_wait(bar, nt, gen);
        if (ds->mode != 3) {
            if (atomic_load_explicit(&c->q_bad_mlp, memory_order_relaxed)) {
                if (tid == 0) c->bad = true;
                rt_lv_bar_wait(bar, nt, gen);
                return;
            }
        } else {
            for (int64_t r = tid; r < M; r += nt) {
                c->a_safe_ff[r] = rt_q4_a_row_safe(c->mlp + r * ff, ff) ? 1 : 0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                if (q4_use_wp && !rt_ls_wpq4_quant_row(c->mlp, r, ff, c->qa_ff, c->corr_ff, c->sc_ff, c->al1_ff, c->asum_ff, c->az_ff)) {
                    atomic_store_explicit(&c->q4_row_ok_ff[r], 0, memory_order_relaxed);
                    atomic_store_explicit(&c->q_bad_mlp, true, memory_order_relaxed);
                }
#endif
            }
            rt_lv_bar_wait(bar, nt, gen);
            if (tid == 0) {
                c->q4_vnni_ff = q4_can_vnni_ff && !atomic_load_explicit(&c->q_bad_mlp, memory_order_relaxed);
                if (q4_can_vnni_ff)
                    for (int64_t r = 0; r < M; ++r)
                        c->q4_row_ok_ff_v[r] = atomic_load_explicit(&c->q4_row_ok_ff[r], memory_order_relaxed);
            }
            rt_lv_bar_wait(bar, nt, gen);
        }

        st_done = false; st_u0 = pq * tid / nt; st_u1 = pq * (tid + 1) / nt;
        for (;;) {
            int64_t u0, u1;
            if (use_dyn) {
                u0 = atomic_fetch_add_explicit(&c->dyn_down, ch_o, memory_order_relaxed);
                if (u0 >= pq) break;
                u1 = u0 + ch_o < pq ? u0 + ch_o : pq;
            } else {
                if (st_done) break;
                st_done = true; u0 = st_u0; u1 = st_u1;
            }
            for (int64_t u = u0; u < u1; ++u)
                rt_ls_prefill_proj_u(c, M, ff, d, c->mlp, c->qa_ff, c->da_ff, c->corr_ff, c->sc_ff, c->al1_ff, c->az_ff, c->q4_vnni_ff, rok_ff,
                                     c->a_safe_ff, q4_use_wp ? L->wp_d : NULL, L->qw_d, L->sc_d, c->r, c->x, d, u);
        }
        if (tid == 0) {
            atomic_store_explicit(&c->dyn_qkv, 0, memory_order_relaxed);
            atomic_store_explicit(&c->q_bad, false, memory_order_relaxed);
            atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
        }
        rt_lv_bar_wait(bar, nt, gen);

        for (int64_t r = tid; r < M; r += nt) {
            if (!rt_ls_rmsnorm_prep(ds->mode, c->x + r * d, ds->layers[li + 1].norm1_w, c->h + r * d, d, ds->invd, ds->eps,
                                    c->qa_d + r * d, c->da_d + r * nb_d, c->corr_d + r * nb_d, c->tier))
                atomic_store_explicit(&c->q_bad, true, memory_order_relaxed);
            else if (ds->mode == 3) {
                c->a_safe_d[r] = rt_q4_a_row_safe(c->h + r * d, d) ? 1 : 0;
#if defined(__AVX512VNNI__) && defined(__AVX512BW__) && defined(__AVX512F__)
                if (q4_use_wp) {
                    bool ok_q = rt_ls_wpq4_quant_row(c->h, r, d, c->qa_d, c->corr_d, c->sc_d, c->al1_d, c->asum_d, c->az_d);
                    c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                    if (!ok_q) atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
                } else if (q4_can_vnni_d) {
                    bool ok_q = rt_ls_q4g32_quant_a_vnni(c->h + r * d, d, c->qa_d + r * (d / 2),
                                                         c->qa_d + (M + r) * (d / 2),
                                                         c->da_d + r * nb_d, c->corr_d + r * nb_d);
                    c->q4_row_ok_d[r] = ok_q ? 1 : 0;
                    if (!ok_q) atomic_store_explicit(&c->q_bad_attn, true, memory_order_relaxed);
                }
#endif
            }
        }
        rt_lv_bar_wait(bar, nt, gen);
        if (atomic_load_explicit(&c->q_bad, memory_order_relaxed)) {
            if (tid == 0) c->bad = true;
            rt_lv_bar_wait(bar, nt, gen);
            return;
        }
        if (ds->mode == 3) {
            if (tid == 0) {
                c->q4_vnni_d = q4_can_vnni_d && !atomic_load_explicit(&c->q_bad_attn, memory_order_relaxed);
                atomic_store_explicit(&c->q_bad_attn, false, memory_order_relaxed);
            }
            rt_lv_bar_wait(bar, nt, gen);
        }
    }
}

/* Persistent single-pool context for the entire CPU_LLAMA_SPEC_RUN loop (1 rt_pool_run total!). */
typedef struct {
    RtLsDraftCtx *dctx;
    RtLvCtx *tctx;
    RtLvSpec *ts;
    const int32_t *d_pref, *t_pref, *eos_ids;
    int64_t pending0, base_pos, d_base, d_plen, t_base, t_plen, n_eos, k_draft, max_new, t_bs;
    int64_t *emitted;
    int64_t n_emit, accepted, drafted, rounds, status, finish_code;
    int64_t d_kv_committed, t_kv_committed;
    /* Control flags broadcast by tid 0 before each barrier */
    int phase; /* 0 = done, 1 = draft step, 2 = target verify/prefill */
    int64_t cur_pos, d_kv_len, t_kv_len, pending, kcur, z_streak, skip, d_feed_len, k_eff;
    int64_t d_feed[64], props[RT_LV_MAX_M];
    int32_t t_toks[RT_LV_MAX_M], t_poss[RT_LV_MAX_M], t_slots[2 * RT_LV_MAX_M];
    double ema_td, ema_tv; /* Online per-draft-step & per-verify-round wall-clock ns for optimal k* */
    bool stop0;
} RtLsSpecLoop;

/* Monotonic wall-clock nanoseconds helper for online cost-optimal draft horizon tuning. */
static inline double rt_ls_now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1.0e9 + (double)ts.tv_nsec;
}

/* Computes cost-optimal draft horizon k* in [2..k_max] for moderate/high acceptance (keeps verify round
 * count minimal) and [1..k_max] for low acceptance (< 35%) where marginal acceptance alpha^j < c = T_d / T_v. */
static inline int64_t rt_ls_optimal_k(int64_t accepted, int64_t drafted, int64_t k_max,
                                      double ema_td, double ema_tv) {
    if (drafted < 3 || accepted >= drafted || ema_tv <= 0.0) return k_max;
    double alpha = (double)(accepted + 1) / (double)(drafted + 2);
    double c = ema_td / ema_tv;
    if (c < 0.05) c = 0.05;
    if (c > 0.90) c = 0.90;
    int64_t k_min = (alpha >= 0.40 && k_max >= 2) ? 2 : 1;
    double p = alpha;
    int64_t k = k_min;
    for (int64_t j = 2; j <= k_max; ++j) {
        p *= alpha;
        if (p >= c) k = j;
        else break;
    }
    return k < k_min ? k_min : k;
}

/* Helper: reduces per-thread draft argmax on tid 0, returning token id or -1 on non-finite. */
static inline int64_t rt_ls_reduce_draft(const RtLsDraftCtx *dctx, int nt) {
    if (dctx->bad) return -1;
    float bv = -FLT_MAX; int64_t bi = -1; double lsum = 0.0; bool bad = false;
    for (int t = 0; t < nt; ++t) {
        if (dctx->nonfinite[t]) bad = true;
        lsum += dctx->sum[t];
        if (dctx->best_idx[t] >= 0 && (bi < 0 || dctx->best_val[t] > bv ||
            (dctx->best_val[t] == bv && dctx->best_idx[t] < bi))) {
            bv = dctx->best_val[t]; bi = dctx->best_idx[t];
        }
    }
    return (bad || bi < 0 || !isfinite((float)lsum) || !isfinite(bv)) ? -1 : bi;
}

/* Helper: reduces row r of target logits using exact rt_op_reduce_axis FP32 order, returning token id or -1. */
static inline int64_t rt_ls_reduce_target(const RtLvCtx *tctx, int nt, int64_t r) {
    (void)nt;
    float bv = -FLT_MAX, lsum = 0.0f;
    int64_t bi = -1;
    bool bad = false;
    rt_qd_exact_f32_probe(tctx->logits + r * tctx->sp->v, tctx->sp->v, &bv, &bi, &lsum, &bad);
    return (bad || bi < 0 || !isfinite(lsum) || !isfinite(bv)) ? -1 : bi;
}

/* Plain-step backoff after z consecutive zero-accept rounds. With a cumulative acceptance rate
 * below 1/4, each probe costs a draft catch-up plus a wider verify that cannot pay back, so the
 * second miss skips 16 steps and the third stops drafting for the rest of the request. Otherwise
 * the short 2/4/8 schedule keeps probing. Mirrored by spec-backoff-skip in lib/ml/infer_engine.aln. */
static inline int64_t rt_ls_backoff_skip(int64_t z, int64_t accepted, int64_t drafted, int64_t max_new) {
    if (z < 2) return 0;
    if (accepted * 4 < drafted) return z == 2 ? 16 : max_new;
    return z == 2 ? 2 : (z == 3 ? 4 : 8);
}

/* Single persistent pool worker running optional prefills + ALL speculative rounds with zero pool joins! */
static void rt_ls_spec_worker(void *arg, int tid, int nt) {
    RtLsSpecLoop *L = (RtLsSpecLoop *)arg;
    RtLvBar *bar = &L->tctx->bar;
    uint32_t gen = 0u;

    /* 1. Optional inline target prompt prefill. */
    if (L->t_plen > 0) {
        if (tid == 0) {
            L->ts->M = L->t_plen;
            for (int64_t r = 0; r < L->t_plen; ++r) {
                int64_t pos = L->t_base + r;
                L->t_toks[r] = L->t_pref[r]; L->t_poss[r] = (int32_t)pos;
                L->t_slots[2 * r] = L->ts->bt[pos / L->t_bs];
                L->t_slots[2 * r + 1] = (int32_t)(pos % L->t_bs);
            }
            L->ts->toks = L->t_toks; L->ts->poss = L->t_poss; L->ts->slots = L->t_slots;
        }
        rt_lv_bar_wait(bar, nt, &gen);
        rt_lv_worker_body(L->tctx, tid, nt, &gen);
        rt_lv_bar_wait(bar, nt, &gen);
        if (tid == 0) {
            int64_t bi = rt_ls_reduce_target(L->tctx, nt, L->t_plen - 1);
            if (bi < 0) L->status = 2;
            else L->pending0 = bi;
        }
    }
    if (tid == 0 && L->status == 0) {
        L->emitted[L->n_emit++] = L->pending0;
        for (int64_t e = 0; e < L->n_eos; ++e) if (L->eos_ids[e] == L->pending0) { L->stop0 = true; L->finish_code = 1; }
        L->cur_pos = L->base_pos; L->t_kv_len = L->base_pos; L->t_kv_committed = L->t_kv_len - L->t_base;
        L->d_kv_len = L->d_base; L->d_kv_committed = 0; L->pending = L->pending0;
        L->kcur = L->k_draft; L->z_streak = 0; L->skip = 0;
        L->d_feed_len = 1; L->d_feed[0] = L->pending0;
    }
    rt_lv_bar_wait(bar, nt, &gen);
    if (L->status != 0 || L->stop0 || L->n_emit >= L->max_new) return;

    /* 2. Optional inline draft prompt prefill (skipped when k_draft == 0 target-only mode). */
    if (L->k_draft > 0 && L->d_plen > 0) {
        if (L->d_plen >= 2) {
            rt_ls_draft_prefill_batch(L->dctx, tid, nt, &gen, bar, L->d_pref, L->d_base, L->d_plen);
            rt_lv_bar_wait(bar, nt, &gen);
            if (L->dctx->bad) { if (tid == 0) L->status = 2; rt_lv_bar_wait(bar, nt, &gen); return; }
        } else {
            if (tid == 0) { L->dctx->tok = L->d_pref[0]; L->dctx->pos = L->d_base; L->dctx->skip_lm = true; }
            rt_lv_bar_wait(bar, nt, &gen);
            rt_ls_draft_body(L->dctx, tid, nt, &gen, bar);
            rt_lv_bar_wait(bar, nt, &gen);
            if (L->dctx->bad) { if (tid == 0) L->status = 2; rt_lv_bar_wait(bar, nt, &gen); return; }
        }
        if (tid == 0) {
            L->d_kv_len = L->base_pos;
            L->d_kv_committed = L->d_kv_len - L->d_base;
        }
        rt_lv_bar_wait(bar, nt, &gen);
    }

    /* 3. Main speculative decode loop inside ONE persistent rt_pool_run! */
    for (;;) {
        if (tid == 0) {
            if (L->status != 0 || L->stop0 || L->n_emit >= L->max_new) {
                L->phase = 0;
            } else {
                int64_t budget = L->max_new - L->n_emit - 1;
                L->k_eff = L->kcur < budget ? L->kcur : budget;
                if (L->k_eff <= 0 || L->skip > 0 || L->d_feed_len >= 64) {
                    if (L->skip > 0) L->skip--;
                    L->phase = 2; /* plain 1-token target step */
                    L->ts->M = 1;
                    L->t_toks[0] = (int32_t)L->pending; L->t_poss[0] = (int32_t)L->cur_pos;
                    L->t_slots[0] = L->ts->bt[L->cur_pos / L->t_bs];
                    L->t_slots[1] = (int32_t)(L->cur_pos % L->t_bs);
                    L->ts->toks = L->t_toks; L->ts->poss = L->t_poss; L->ts->slots = L->t_slots;
                } else {
                    L->phase = 1; /* draft k_eff + verify M = k_eff + 1 */
                }
            }
        }
        rt_lv_bar_wait(bar, nt, &gen);
        if (L->phase == 0) break;

        if (L->phase == 2) {
            rt_lv_worker_body(L->tctx, tid, nt, &gen);
            rt_lv_bar_wait(bar, nt, &gen);
            if (tid == 0) {
                int64_t bi = rt_ls_reduce_target(L->tctx, nt, 0);
                if (bi < 0) L->status = 2;
                else {
                    L->cur_pos++; L->t_kv_len = L->cur_pos; L->t_kv_committed = L->t_kv_len - L->t_base;
                    L->rounds++; L->emitted[L->n_emit++] = bi; L->pending = bi;
                    if (L->d_feed_len < 64) L->d_feed[L->d_feed_len++] = bi;
                    for (int64_t e = 0; e < L->n_eos; ++e) if (L->eos_ids[e] == bi) { L->stop0 = true; L->finish_code = 1; }
                }
            }
            continue;
        }

        /* Phase 1a: feed d_feed + propose k_eff tokens. Use batched M=2 pass when fl == 2 on ggml draft! */
        int64_t fl = L->d_feed_len, ke = L->k_eff, dpos0 = L->d_kv_len;
        double ts_d0 = tid == 0 ? rt_ls_now_ns() : 0.0;
        bool d_bad = false;
        if (fl == 2 && L->dctx->ds->mode != 3) {
            rt_ls_draft_body_m2(L->dctx, tid, nt, &gen, bar, L->d_feed[0], L->d_feed[1], dpos0);
            rt_lv_bar_wait(bar, nt, &gen);
            if (tid == 0) {
                if (L->dctx->bad) L->status = 2;
                else {
                    int64_t bi = rt_ls_reduce_draft(L->dctx, nt);
                    if (bi < 0) L->status = 2; else L->props[0] = bi;
                }
            }
            rt_lv_bar_wait(bar, nt, &gen);
            if (L->status != 0) d_bad = true;
        } else {
            for (int64_t fi = 0; fi < fl; ++fi) {
                if (tid == 0) { L->dctx->tok = L->d_feed[fi]; L->dctx->pos = dpos0 + fi; L->dctx->skip_lm = (fi + 1 < fl); }
                rt_lv_bar_wait(bar, nt, &gen);
                rt_ls_draft_body(L->dctx, tid, nt, &gen, bar);
                rt_lv_bar_wait(bar, nt, &gen);
                if (tid == 0) {
                    if (L->dctx->bad) L->status = 2;
                    else if (fi + 1 == fl) {
                        int64_t bi = rt_ls_reduce_draft(L->dctx, nt);
                        if (bi < 0) L->status = 2; else L->props[0] = bi;
                    }
                }
                rt_lv_bar_wait(bar, nt, &gen);
                if (L->status != 0) { d_bad = true; break; }
            }
        }
        if (d_bad) break;
        for (int64_t pi = 1; pi < ke; ++pi) {
            if (tid == 0) { L->dctx->tok = L->props[pi - 1]; L->dctx->pos = dpos0 + fl + pi - 1; L->dctx->skip_lm = false; }
            rt_lv_bar_wait(bar, nt, &gen);
            rt_ls_draft_body(L->dctx, tid, nt, &gen, bar);
            rt_lv_bar_wait(bar, nt, &gen);
            if (tid == 0) {
                int64_t bi = rt_ls_reduce_draft(L->dctx, nt);
                if (bi < 0) L->status = 2; else L->props[pi] = bi;
            }
            rt_lv_bar_wait(bar, nt, &gen);
            if (L->status != 0) { d_bad = true; break; }
        }
        if (d_bad) break;

        /* Phase 1b: batched M = k_eff + 1 FP32 target verification! */
        double ts_v0 = 0.0;
        if (tid == 0) {
            ts_v0 = rt_ls_now_ns();
            int64_t n_dsteps = (fl == 2 && L->dctx->ds->mode != 3) ? ke : (fl + ke - 1);
            if (n_dsteps > 0) {
                double dt_d = (ts_v0 - ts_d0) / (double)n_dsteps;
                L->ema_td = L->ema_td > 0.0 ? (0.5 * L->ema_td + 0.5 * dt_d) : dt_d;
            }
            int64_t M = ke + 1;
            L->ts->M = M;
            L->t_toks[0] = (int32_t)L->pending;
            for (int64_t pi = 0; pi < ke; ++pi) L->t_toks[1 + pi] = (int32_t)L->props[pi];
            for (int64_t r = 0; r < M; ++r) {
                int64_t pos = L->cur_pos + r;
                L->t_poss[r] = (int32_t)pos;
                L->t_slots[2 * r] = L->ts->bt[pos / L->t_bs];
                L->t_slots[2 * r + 1] = (int32_t)(pos % L->t_bs);
            }
            L->ts->toks = L->t_toks; L->ts->poss = L->t_poss; L->ts->slots = L->t_slots;
        }
        rt_lv_bar_wait(bar, nt, &gen);
        rt_lv_worker_body(L->tctx, tid, nt, &gen);
        rt_lv_bar_wait(bar, nt, &gen);

        if (tid == 0) {
            double dt_v = rt_ls_now_ns() - ts_v0;
            L->ema_tv = L->ema_tv > 0.0 ? (0.5 * L->ema_tv + 0.5 * dt_v) : dt_v;
            int64_t M = ke + 1;
            int64_t a = 0, last_tok = -1, rows_used = 0;
            bool row_bad = false;
            /* Inspect only the reachable verification prefix before checking later proposal rows. */
            for (int64_t r = 0; r < M; ++r) {
                int64_t tok = rt_ls_reduce_target(L->tctx, nt, r);
                if (tok < 0) { L->status = 2; row_bad = true; break; }
                rows_used = r + 1;
                last_tok = tok;
                bool agree = (r < ke) && (tok == L->props[r]);
                L->emitted[L->n_emit++] = tok;
                for (int64_t e = 0; e < L->n_eos; ++e) if (L->eos_ids[e] == tok) { L->stop0 = true; L->finish_code = 1; }
                if (agree) a++;
                if (L->stop0 || L->n_emit >= L->max_new || !agree) break;
            }
            if (!row_bad) {
                L->drafted += ke; L->rounds++; L->accepted += a;
                /* Commit only reachable input rows actually fed into KV (never an accepted EOS/final output token). */
                L->t_kv_len = L->cur_pos + rows_used;
                L->t_kv_committed = L->t_kv_len - L->t_base;
                L->d_kv_len = L->cur_pos + (rows_used <= ke ? rows_used : ke);
                L->d_kv_committed = L->d_kv_len - L->d_base;
                if (!L->stop0 && L->n_emit < L->max_new) {
                    L->cur_pos += a + 1;
                    int64_t k_opt = rt_ls_optimal_k(L->accepted, L->drafted, L->k_draft, L->ema_td, L->ema_tv);
                    if (a == ke) {
                        L->d_feed_len = 2; L->d_feed[0] = L->props[ke - 1]; L->d_feed[1] = last_tok;
                        int64_t k_next = ke * 2 < L->k_draft ? ke * 2 : L->k_draft;
                        L->kcur = k_next < k_opt ? k_next : k_opt;
                        L->z_streak = 0; L->skip = 0;
                    } else {
                        L->d_feed_len = 1; L->d_feed[0] = last_tok;
                        int64_t k_next = a + 1 < L->k_draft ? a + 1 : L->k_draft;
                        L->kcur = k_next < k_opt ? k_next : k_opt;
                        L->z_streak = a == 0 ? L->z_streak + 1 : 0;
                        L->skip = rt_ls_backoff_skip(L->z_streak, L->accepted, L->drafted, L->max_new);
                    }
                    L->pending = last_tok;
                }
            }
        }
    }
}

/* Validates a draft quantized weight + scale slot pair for mode (1=ggml_q8_0, 2=ggml_q4_0, 3=q4_g32). */
static bool rt_ls_qslot(RtState *st, int mode, int64_t hw, int64_t hs, int64_t n, int64_t k,
                        const uint8_t **ow, const void **os) {
    if (n < 1 || k < 32 || (k % 32) != 0) return false;
    if (mode == 3) {
        int64_t w_n = 0, s_n = 0;
        if (!rt_lv_mul_i64(n, k / 2, &w_n) || !rt_lv_mul_i64(n, k / 32, &s_n)) return false;
        const RtSlot *sw = rt_lv_slot(st, hw, DT_U8, w_n);
        const RtSlot *ss = rt_lv_slot(st, hs, DT_F32, s_n);
        if (!sw || !ss) return false;
        *ow = (const uint8_t *)sw->host_ptr; *os = ss->host_ptr;
        return true;
    }
    RtQdFmt f = mode == 1 ? RT_QD_Q8_0 : RT_QD_Q4_0;
    int64_t np = rt_qd_alloc_panels(n), nb = k / RT_QD_QK, nbp = 0, w_n = 0, s_n = 0;
    if (!rt_lv_mul_i64(np, nb, &nbp) || !rt_lv_mul_i64(nbp, rt_qd_panel_block_bytes(f), &w_n) ||
        !rt_lv_mul_i64(nbp, (int64_t)RT_QD_NR, &s_n))
        return false;
    const RtSlot *sw = rt_lv_slot(st, hw, DT_U8, w_n);
    const RtSlot *ss = rt_lv_slot(st, hs, DT_F16, s_n);
    if (!sw || !ss) return false;
    *ow = (const uint8_t *)sw->host_ptr; *os = ss->host_ptr;
    return true;
}

/* CPU_LLAMA_SPEC_RUN packed_desc_i64 meta_i32 k_draft max_new: runs optional inline prompt prefill
 * plus all speculative decoding rounds in ONE single RPC with O(1) KV rollback and exact greedy parity.
 * packed_desc_i64 packs [d_desc(19+16*nl), t_desc(17+9*nl), d_kv(2*nl), t_kv(2*nl)] into one upload. */
static bool rt_op_llama_spec_run(RtState *st, const RtSlot *pack_s, const RtSlot *meta_s,
                                 int64_t k_draft, int64_t max_new, uint64_t *out_h,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (st->is_cuda) return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED_BACKEND", "CPU_LLAMA_SPEC_RUN is CPU-only");
    if (!pack_s || !meta_s || pack_s->is_cuda || meta_s->is_cuda ||
        pack_s->dtype != DT_I64 || meta_s->dtype != DT_I32 || !pack_s->host_ptr || !meta_s->host_ptr ||
        k_draft < 0 || k_draft >= RT_LV_MAX_M || max_new < 1 || max_new > 65536)
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid CPU_LLAMA_SPEC_RUN args");
    if (pack_s->numel < 40 || meta_s->numel < 9)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_LLAMA_SPEC_RUN descriptor too short");
    const int64_t *DD = (const int64_t *)pack_s->host_ptr;
    int64_t nl = DD[0];
    if (nl < 1 || nl > RT_LV_MAX_LAYERS || pack_s->numel != 36 + 29 * nl)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_LLAMA_SPEC_RUN packed descriptor size mismatch");
    const int64_t *TD = DD + 19 + 16 * nl;
    const int64_t *dkv = TD + 17 + 9 * nl;
    const int64_t *tkv = dkv + 2 * nl;
    const int32_t *M0 = (const int32_t *)meta_s->host_ptr;
    int64_t pending0 = M0[0], base_pos = M0[1], d_base = M0[2], d_plen = M0[3];
    int64_t t_base = M0[4], t_plen = M0[5], d_w = M0[6], t_w = M0[7], n_eos = M0[8];
    if (base_pos < 0 || d_base < 0 || d_plen < 0 || d_plen > 64 || d_base + d_plen != base_pos ||
        (k_draft == 0 && d_plen != 0) ||
        t_base < 0 || t_plen < 0 || t_plen > 1 || t_base + t_plen != base_pos ||
        d_w < 1 || t_w < 1 || n_eos < 0 || n_eos > 64 ||
        meta_s->numel != 9 + d_plen + t_plen + n_eos + d_w + t_w)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "CPU_LLAMA_SPEC_RUN metadata mismatch");
    int64_t d = TD[1], ff = TD[2], nh = TD[3], nk = TD[4], hd = TD[5];
    int64_t v = TD[6], t_npos = TD[7], t_bs = TD[9];
    int64_t d_mode = DD[12], d_npos = DD[7], d_bs = DD[9];
    int64_t nh_hd = 0, kw = 0, vd = 0, dd = 0, kwd = 0, ffd = 0, dn_hd = 0, tn_hd = 0;
    bool mode_ok = k_draft == 0 ? (d_mode == 0) : (d_mode == 1 || d_mode == 2 || d_mode == 3);
    if (TD[0] != nl || DD[1] != d || DD[2] != ff || DD[3] != nh || DD[4] != nk || DD[5] != hd || DD[6] != v ||
        !mode_ok ||
        d < 32 || d > INT32_MAX || (d % 32) != 0 || ff < 32 || ff > INT32_MAX || (ff % 32) != 0 ||
        nh < 1 || nk < 1 || (nh % nk) != 0 || hd < 2 || hd > INT32_MAX || (hd & 1) != 0 ||
        !rt_lv_mul_i64(nh, hd, &nh_hd) || d != nh_hd || !rt_lv_mul_i64(nk, hd, &kw) ||
        !rt_lv_mul_i64(v, d, &vd) || !rt_lv_mul_i64(d, d, &dd) || !rt_lv_mul_i64(kw, d, &kwd) ||
        !rt_lv_mul_i64(ff, d, &ffd) || !rt_lv_mul_i64(d_npos, hd, &dn_hd) || !rt_lv_mul_i64(t_npos, hd, &tn_hd) ||
        v < 1 || v > 16777216 || d_npos < 1 || d_npos > INT32_MAX || t_npos < 1 || t_npos > INT32_MAX ||
        (t_plen == 0 && (pending0 < 0 || pending0 >= v)) || t_bs < 1 || t_bs > 64 || d_bs < 1 || d_bs > 64)
        return rt_op_err(errcode, errbuf, errsz, "BAD_SHAPE", "invalid CPU_LLAMA_SPEC_RUN geometry");
#if !defined(__AVX512F__)
    if (k_draft > 0 && d_mode == 3) return rt_op_err(errcode, errbuf, errsz, "UNSUPPORTED", "q4_g32 spec fast path needs AVX-512");
#endif
    uint32_t te_u = (uint32_t)(uint64_t)TD[10], tsc_u = (uint32_t)(uint64_t)TD[11];
    uint32_t de_u = (uint32_t)(uint64_t)DD[10], dsc_u = (uint32_t)(uint64_t)DD[11];
    float te_f = 0, tsc_f = 0, de_f = 0, dsc_f = 0;
    memcpy(&te_f, &te_u, 4); memcpy(&tsc_f, &tsc_u, 4); memcpy(&de_f, &de_u, 4); memcpy(&dsc_f, &dsc_u, 4);
    if (!isfinite(te_f) || te_f < 0.0f || !isfinite(tsc_f) || !(tsc_f > 0.0f) ||
        (k_draft > 0 && (!isfinite(de_f) || de_f < 0.0f || !isfinite(dsc_f) || !(dsc_f > 0.0f))))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "invalid eps/scale in CPU_LLAMA_SPEC_RUN");
    /* Exact KV write extent: when max_new == 1 no post-prefill KV row is written; k_draft == 0 writes no draft KV. */
    int64_t t_end = max_new > 1 ? (base_pos + max_new - 1) : (t_plen > 0 ? base_pos : t_base);
    int64_t d_end = (k_draft > 0 && max_new > 1) ? (base_pos + max_new - 1) : d_base;
    if ((t_end > t_base && (t_end - 1 > INT32_MAX || t_end - 1 >= t_npos || (t_end - 1) / t_bs >= t_w)) ||
        (d_end > d_base && (d_end - 1 > INT32_MAX || d_end - 1 >= d_npos || (d_end - 1) / d_bs >= d_w)))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "CPU_LLAMA_SPEC_RUN exceeds context/block table");

    /* Validate all tokens, model/layer/KV handles, and writable block tables BEFORE scratch allocation. */
    const int32_t *d_pref = M0 + 9;
    const int32_t *t_pref = M0 + 9 + d_plen;
    const int32_t *eos_ids = M0 + 9 + d_plen + t_plen;
    const int32_t *d_bt = M0 + 9 + d_plen + t_plen + n_eos;
    const int32_t *t_bt = d_bt + d_w;
    for (int64_t i = 0; i < d_plen; ++i)
        if (d_pref[i] < 0 || d_pref[i] >= v) return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "draft prefix token OOB");
    for (int64_t i = 0; i < t_plen; ++i)
        if (t_pref[i] < 0 || t_pref[i] >= v) return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "target prefix token OOB");

    const RtSlot *t_emb = rt_lv_slot(st, TD[12], DT_F32, vd), *t_fn = rt_lv_slot(st, TD[13], DT_F32, d);
    const RtSlot *t_lm = rt_lv_slot(st, TD[14], DT_F32, vd);
    const RtSlot *t_cos = rt_lv_slot(st, TD[15], DT_F64, tn_hd), *t_sin = rt_lv_slot(st, TD[16], DT_F64, tn_hd);
    const RtSlot *d_emb = NULL, *d_fn = NULL, *d_cos = NULL, *d_sin = NULL;
    int d_lm_kind = 0;
    const float *d_lm_fp = NULL, *d_lm_sc = NULL;
    const uint8_t *d_lm_qw = NULL;
    const uint16_t *d_lm_f16 = NULL;
    bool lm_ok = (k_draft == 0);
    if (k_draft > 0) {
        d_emb = rt_lv_slot(st, DD[13], DT_F32, vd);
        d_fn = rt_lv_slot(st, DD[14], DT_F32, d);
        d_cos = rt_lv_slot(st, DD[17], DT_F64, dn_hd);
        d_sin = rt_lv_slot(st, DD[18], DT_F64, dn_hd);
        if (DD[16] == -1) {
            const RtSlot *dl16 = rt_lv_slot(st, DD[15], DT_F16, vd);
            if (dl16) { d_lm_kind = 2; d_lm_f16 = (const uint16_t *)dl16->host_ptr; lm_ok = true; }
        } else if (DD[16] > 0) {
#if defined(__AVX512F__)
            const RtSlot *dlw = rt_lv_slot(st, DD[15], DT_U8, vd), *dls = rt_lv_slot(st, DD[16], DT_F32, v);
            if (dlw && dls) { d_lm_kind = 1; d_lm_qw = (const uint8_t *)dlw->host_ptr; d_lm_sc = (const float *)dls->host_ptr; lm_ok = true; }
#endif
        } else {
            const RtSlot *dlf = rt_lv_slot(st, DD[15], DT_F32, vd);
            if (dlf) { d_lm_kind = 0; d_lm_fp = (const float *)dlf->host_ptr; lm_ok = true; }
        }
    }
    if (!t_emb || !t_fn || !t_lm || !t_cos || !t_sin || !lm_ok ||
        (k_draft > 0 && (!d_emb || !d_fn || !d_cos || !d_sin)))
        return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid model handle in CPU_LLAMA_SPEC_RUN");

    RtLvHSet tkv_seen, dkv_seen;
    memset(&tkv_seen, 0, sizeof(tkv_seen));
    for (int i = 0; i < 2 * nl; ++i) {
        if (tkv[i] <= 0)
            return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "bad KV handle");
        if (!rt_lv_hset_insert(&tkv_seen, (uint64_t)tkv[i]))
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "duplicate KV pool");
    }
    if (k_draft > 0) {
        memset(&dkv_seen, 0, sizeof(dkv_seen));
        for (int i = 0; i < 2 * nl; ++i) {
            if (dkv[i] <= 0)
                return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "bad KV handle");
            if (rt_lv_hset_contains(&tkv_seen, (uint64_t)dkv[i]))
                return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "shared draft/target KV pool");
            if (!rt_lv_hset_insert(&dkv_seen, (uint64_t)dkv[i]))
                return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "duplicate KV pool");
        }
    }
    int64_t t_min_blocks = INT64_MAX, d_min_blocks = INT64_MAX;
    for (int li = 0; li < nl; ++li) {
        const int64_t *dl = DD + 19 + 16 * li, *tl = TD + 17 + 9 * li;
        const RtSlot *tn1 = rt_lv_slot(st, tl[0], DT_F32, d), *tn2 = rt_lv_slot(st, tl[5], DT_F32, d);
        const RtSlot *twq = rt_lv_slot(st, tl[1], DT_F32, dd), *twk = rt_lv_slot(st, tl[2], DT_F32, kwd);
        const RtSlot *twv = rt_lv_slot(st, tl[3], DT_F32, kwd), *two = rt_lv_slot(st, tl[4], DT_F32, dd);
        const RtSlot *twg = rt_lv_slot(st, tl[6], DT_F32, ffd), *twu = rt_lv_slot(st, tl[7], DT_F32, ffd);
        const RtSlot *twd = rt_lv_slot(st, tl[8], DT_F32, ffd);
        const RtSlot *tkp = rt_lookup_handle(st, (uint64_t)tkv[2 * li]);
        const RtSlot *tvp = rt_lookup_handle(st, (uint64_t)tkv[2 * li + 1]);
        if (!tn1 || !tn2 || !twq || !twk || !twv || !two || !twg || !twu || !twd ||
            !tkp || !tvp || tkp->is_cuda || tvp->is_cuda || !tkp->is_kv_pool || !tvp->is_kv_pool ||
            tkp->dtype != DT_F32 || tvp->dtype != DT_F32 || !tkp->host_ptr || !tvp->host_ptr ||
            tkp->kv_meta.n_kv_heads != nk || tvp->kv_meta.n_kv_heads != nk ||
            tkp->kv_meta.block_size != t_bs || tvp->kv_meta.block_size != t_bs ||
            tkp->kv_meta.head_dim != hd || tvp->kv_meta.head_dim != hd ||
            tkp->kv_meta.num_blocks < 1 || tvp->kv_meta.num_blocks != tkp->kv_meta.num_blocks)
            return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid layer/KV in CPU_LLAMA_SPEC_RUN");
        if (tkp->kv_meta.num_blocks < t_min_blocks) t_min_blocks = tkp->kv_meta.num_blocks;
        if (k_draft > 0) {
            const uint8_t *tw_dummy = NULL;
            const void *ts_dummy = NULL;
            const RtSlot *dn1 = rt_lv_slot(st, dl[0], DT_F32, d), *dn2 = rt_lv_slot(st, dl[9], DT_F32, d);
            const RtSlot *dkp = rt_lookup_handle(st, (uint64_t)dkv[2 * li]);
            const RtSlot *dvp = rt_lookup_handle(st, (uint64_t)dkv[2 * li + 1]);
            if (!dn1 || !dn2 || !dkp || !dvp || dkp->is_cuda || dvp->is_cuda ||
                !dkp->is_kv_pool || !dvp->is_kv_pool || dkp->dtype != DT_F32 || dvp->dtype != DT_F32 ||
                !dkp->host_ptr || !dvp->host_ptr ||
                dkp->kv_meta.n_kv_heads != nk || dvp->kv_meta.n_kv_heads != nk ||
                dkp->kv_meta.block_size != d_bs || dvp->kv_meta.block_size != d_bs ||
                dkp->kv_meta.head_dim != hd || dvp->kv_meta.head_dim != hd ||
                dkp->kv_meta.num_blocks < 1 || dvp->kv_meta.num_blocks != dkp->kv_meta.num_blocks ||
                !rt_ls_qslot(st, (int)d_mode, dl[1], dl[2], d, d, &tw_dummy, &ts_dummy) ||
                !rt_ls_qslot(st, (int)d_mode, dl[3], dl[4], kw, d, &tw_dummy, &ts_dummy) ||
                !rt_ls_qslot(st, (int)d_mode, dl[5], dl[6], kw, d, &tw_dummy, &ts_dummy) ||
                !rt_ls_qslot(st, (int)d_mode, dl[7], dl[8], d, d, &tw_dummy, &ts_dummy) ||
                !rt_ls_qslot(st, (int)d_mode, dl[10], dl[11], ff, d, &tw_dummy, &ts_dummy) ||
                !rt_ls_qslot(st, (int)d_mode, dl[12], dl[13], ff, d, &tw_dummy, &ts_dummy) ||
                !rt_ls_qslot(st, (int)d_mode, dl[14], dl[15], d, ff, &tw_dummy, &ts_dummy))
                return rt_op_err(errcode, errbuf, errsz, "BAD_HANDLE", "invalid draft layer/KV in CPU_LLAMA_SPEC_RUN");
            if (dkp->kv_meta.num_blocks < d_min_blocks) d_min_blocks = dkp->kv_meta.num_blocks;
        }
    }
    if (k_draft > 0 && d_end > d_base && !rt_lv_check_writable_bt(d_bt, d_bs, d_base, d_end, d_min_blocks))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "draft block OOB or aliased");
    if (t_end > t_base && !rt_lv_check_writable_bt(t_bt, t_bs, t_base, t_end, t_min_blocks))
        return rt_op_err(errcode, errbuf, errsz, "BAD_ARGS", "target block OOB or aliased");

    rt_pool_init(&st->pool);
    int64_t max_t_m = k_draft + 1;
    if (t_plen > max_t_m) max_t_m = t_plen;
    int64_t max_m = max_t_m;
    if (d_plen > max_m) max_m = d_plen;
    int64_t d_qm = d_plen > 2 ? d_plen : 2;
    int pool_nt = st->pool.nthreads > 1 ? st->pool.nthreads : 1;
    int nt_d = ((double)d * (double)ff < 131072.0) ? 1 : pool_nt;
    if (nt_d > RT_POOL_MAX_THREADS) nt_d = RT_POOL_MAX_THREADS;
    int nt_t = nt_d;
    int nt_max = nt_d;
    bool need_ubuf = false;

    size_t t1 = 0, t2 = 0, sz_md = 0, sz_mk = 0, sz_mf = 0, sz_lg = 0, sz_ub = 0;
    size_t sz_qad = 0, sz_dad = 0, sz_qaf = 0, sz_daf = 0, sz_as = 0, sz_af = 0, tot = 0;
    size_t sz_ds = 0, sz_ts = 0, sz_em = 0, scr_tot = 0;
    bool ws_ok = rt_lv_mul_sz((size_t)max_m, (size_t)d, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_md) &&
                 rt_lv_mul_sz((size_t)max_m, (size_t)kw, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_mk) &&
                 rt_lv_mul_sz((size_t)max_m, (size_t)ff, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_mf) &&
                 rt_lv_mul_sz((size_t)max_t_m, (size_t)v, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_lg) &&
                 (!need_ubuf || (rt_lv_mul_sz((size_t)d_plen, (size_t)ff, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_ub))) &&
                 rt_lv_mul_sz((size_t)d_qm, (size_t)d, &t1) && rt_lv_align64_sz(t1, &sz_qad) &&
                 rt_lv_mul_sz((size_t)d_qm, (size_t)(d / 32), &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_dad) &&
                 rt_lv_mul_sz((size_t)d_qm, (size_t)ff, &t1) && rt_lv_align64_sz(t1, &sz_qaf) &&
                 rt_lv_mul_sz((size_t)d_qm, (size_t)(ff / 32), &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_daf) &&
                 (hd <= 256 || (rt_lv_mul_sz((size_t)nt_max, (size_t)hd, &t1) && rt_lv_mul_sz(t1, 4u, &t2) && rt_lv_align64_sz(t2, &sz_as))) &&
                 (hd <= 128 || (rt_lv_mul_sz((size_t)nt_max, (size_t)hd, &t1) && rt_lv_mul_sz(t1, 8u, &t2) && rt_lv_align64_sz(t2, &sz_af))) &&
                 rt_lv_mul_sz(5u, sz_md, &tot) && rt_lv_mul_sz(2u, sz_mk, &t1) && rt_lv_add_sz(tot, t1, &tot) &&
                 rt_lv_add_sz(tot, sz_mf, &tot) && rt_lv_add_sz(tot, sz_lg, &tot) && rt_lv_add_sz(tot, sz_ub, &tot) &&
                 rt_lv_add_sz(tot, sz_qad, &tot) && rt_lv_mul_sz(2u, sz_dad, &t1) && rt_lv_add_sz(tot, t1, &tot) &&
                 rt_lv_add_sz(tot, sz_qaf, &tot) && rt_lv_mul_sz(2u, sz_daf, &t1) && rt_lv_add_sz(tot, t1, &tot) &&
                 rt_lv_add_sz(tot, sz_as, &tot) && rt_lv_add_sz(tot, sz_af, &tot) &&
                 rt_lv_align64_sz(sizeof(RtLsDraftSpec), &sz_ds) && rt_lv_align64_sz(sizeof(RtLvSpec), &sz_ts) &&
                 rt_lv_mul_sz((size_t)max_new, sizeof(int64_t), &t1) && rt_lv_align64_sz(t1, &sz_em) &&
                 rt_lv_add_sz(sz_ds, sz_ts, &scr_tot) && rt_lv_add_sz(scr_tot, sz_em, &scr_tot) &&
                 rt_lv_add_sz(scr_tot, tot, &scr_tot) && rt_lv_add_sz(scr_tot, 64u, &scr_tot) &&
                 scr_tot <= RT_MAX_SLOT_BYTES;
    if (!ws_ok) return rt_op_err(errcode, errbuf, errsz, "OVERFLOW", "CPU_LLAMA_SPEC_RUN workspace overflow");

    uint8_t *scr_base = (uint8_t *)rt_qd_scratch(st, scr_tot);
    if (!scr_base) return rt_op_err(errcode, errbuf, errsz, "OOM", "CPU_LLAMA_SPEC_RUN scratch");
    RtLsDraftSpec *ds = (RtLsDraftSpec *)(void *)scr_base;
    RtLvSpec *ts = (RtLvSpec *)(void *)(scr_base + sz_ds);
    int64_t *emitted = (int64_t *)(void *)(scr_base + sz_ds + sz_ts);
    uint8_t *p = scr_base + sz_ds + sz_ts + sz_em;

    memset(ds, 0, offsetof(RtLsDraftSpec, layers) + (size_t)nl * sizeof(RtLsDraftLayer));
    if (k_draft > 0) {
        ds->n_layers = (int)nl; ds->mode = (int)d_mode; ds->d = d; ds->ff = ff; ds->nh = nh; ds->nk = nk;
        ds->hd = hd; ds->kw = kw; ds->v = v; ds->n_pos = d_npos; ds->width = d_w; ds->bs = d_bs;
        ds->invd = 1.0f / (float)d; ds->eps = de_f; ds->attn_scale = dsc_f;
        ds->lm_kind = d_lm_kind; ds->lm_fp = d_lm_fp; ds->lm_qw = d_lm_qw; ds->lm_sc = d_lm_sc; ds->lm_f16 = d_lm_f16;
        ds->emb = (const float *)d_emb->host_ptr; ds->final_norm_w = (const float *)d_fn->host_ptr;
        ds->cos_tab = (const double *)d_cos->host_ptr; ds->sin_tab = (const double *)d_sin->host_ptr;
        ds->bt = d_bt;
    }

    memset(ts, 0, offsetof(RtLvSpec, layers) + (size_t)nl * sizeof(RtLvLayer));
    ts->n_layers = (int)nl; ts->M = 1; ts->d = d; ts->ff = ff; ts->nh = nh; ts->nk = nk;
    ts->hd = hd; ts->kw = kw; ts->v = v; ts->n_pos = t_npos; ts->width = t_w; ts->bs = t_bs;
    ts->invd = 1.0f / (float)d; ts->eps = te_f; ts->attn_scale = tsc_f;
    ts->emb = (const float *)t_emb->host_ptr; ts->final_norm_w = (const float *)t_fn->host_ptr;
    ts->lm_w = (const float *)t_lm->host_ptr;
    ts->cos_tab = (const double *)t_cos->host_ptr; ts->sin_tab = (const double *)t_sin->host_ptr;
    ts->bt = t_bt;

    bool all_wpq4 = (k_draft > 0 && ds->mode == 3 && rt_wpack_vnni_supported() && d <= 65536 && ff <= 65536);
    for (int li = 0; li < nl; ++li) {
        const int64_t *dl = DD + 19 + 16 * li, *tl = TD + 17 + 9 * li;
        RtLvLayer *TL = &ts->layers[li];
        if (k_draft > 0) {
            RtLsDraftLayer *DL = &ds->layers[li];
            DL->norm1_w = (const float *)rt_lookup_handle(st, (uint64_t)dl[0])->host_ptr;
            DL->norm2_w = (const float *)rt_lookup_handle(st, (uint64_t)dl[9])->host_ptr;
            (void)rt_ls_qslot(st, ds->mode, dl[1], dl[2], d, d, &DL->qw_q, &DL->sc_q);
            (void)rt_ls_qslot(st, ds->mode, dl[3], dl[4], kw, d, &DL->qw_k, &DL->sc_k);
            (void)rt_ls_qslot(st, ds->mode, dl[5], dl[6], kw, d, &DL->qw_v, &DL->sc_v);
            (void)rt_ls_qslot(st, ds->mode, dl[7], dl[8], d, d, &DL->qw_o, &DL->sc_o);
            (void)rt_ls_qslot(st, ds->mode, dl[10], dl[11], ff, d, &DL->qw_g, &DL->sc_g);
            (void)rt_ls_qslot(st, ds->mode, dl[12], dl[13], ff, d, &DL->qw_u, &DL->sc_u);
            (void)rt_ls_qslot(st, ds->mode, dl[14], dl[15], d, ff, &DL->qw_d, &DL->sc_d);
            if (all_wpq4) {
                DL->wp_q = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[1]), RT_WPACK_Q4, d, d, rt_lookup_handle(st, (uint64_t)dl[2]), NULL);
                DL->wp_k = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[3]), RT_WPACK_Q4, kw, d, rt_lookup_handle(st, (uint64_t)dl[4]), NULL);
                DL->wp_v = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[5]), RT_WPACK_Q4, kw, d, rt_lookup_handle(st, (uint64_t)dl[6]), NULL);
                DL->wp_o = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[7]), RT_WPACK_Q4, d, d, rt_lookup_handle(st, (uint64_t)dl[8]), NULL);
                DL->wp_g = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[10]), RT_WPACK_Q4, ff, d, rt_lookup_handle(st, (uint64_t)dl[11]), NULL);
                DL->wp_u = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[12]), RT_WPACK_Q4, ff, d, rt_lookup_handle(st, (uint64_t)dl[13]), NULL);
                DL->wp_d = rt_wpack_lookup(st, rt_lookup_handle(st, (uint64_t)dl[14]), RT_WPACK_Q4, d, ff, rt_lookup_handle(st, (uint64_t)dl[15]), NULL);
                if (!DL->wp_q || !DL->wp_k || !DL->wp_v || !DL->wp_o || !DL->wp_g || !DL->wp_u || !DL->wp_d)
                    all_wpq4 = false;
            }
            const RtSlot *dkp = rt_lookup_handle(st, (uint64_t)dkv[2 * li]);
            const RtSlot *dvp = rt_lookup_handle(st, (uint64_t)dkv[2 * li + 1]);
            DL->k_pool = (float *)dkp->host_ptr; DL->v_pool = (float *)dvp->host_ptr; DL->num_blocks = dkp->kv_meta.num_blocks;
        }
        const RtSlot *tkp = rt_lookup_handle(st, (uint64_t)tkv[2 * li]);
        const RtSlot *tvp = rt_lookup_handle(st, (uint64_t)tkv[2 * li + 1]);
        const RtSlot *swq = rt_lookup_handle(st, (uint64_t)tl[1]);
        const RtSlot *swk = rt_lookup_handle(st, (uint64_t)tl[2]);
        const RtSlot *swv = rt_lookup_handle(st, (uint64_t)tl[3]);
        const RtSlot *swo = rt_lookup_handle(st, (uint64_t)tl[4]);
        const RtSlot *swg = rt_lookup_handle(st, (uint64_t)tl[6]);
        const RtSlot *swu = rt_lookup_handle(st, (uint64_t)tl[7]);
        const RtSlot *swd = rt_lookup_handle(st, (uint64_t)tl[8]);
        TL->norm1_w = (const float *)rt_lookup_handle(st, (uint64_t)tl[0])->host_ptr;
        TL->norm2_w = (const float *)rt_lookup_handle(st, (uint64_t)tl[5])->host_ptr;
        TL->wq = (const float *)swq->host_ptr;
        TL->wk = (const float *)swk->host_ptr;
        TL->wv = (const float *)swv->host_ptr;
        TL->wo = (const float *)swo->host_ptr;
        TL->wg = (const float *)swg->host_ptr;
        TL->wu = (const float *)swu->host_ptr;
        TL->wd = (const float *)swd->host_ptr;
        TL->k_pool = (float *)tkp->host_ptr; TL->v_pool = (float *)tvp->host_ptr; TL->num_blocks = tkp->kv_meta.num_blocks;
    }
    if (k_draft > 0) ds->has_wpq4 = all_wpq4;

    float *buf_x = (float *)(void *)p; p += sz_md;
    float *buf_h = (float *)(void *)p; p += sz_md;
    float *buf_r = (float *)(void *)p; p += sz_md;
    float *buf_q = (float *)(void *)p; p += sz_md;
    float *buf_att = (float *)(void *)p; p += sz_md;
    float *buf_k = (float *)(void *)p; p += sz_mk;
    float *buf_v = (float *)(void *)p; p += sz_mk;
    float *buf_mlp = (float *)(void *)p; p += sz_mf;
    float *buf_lg = (float *)(void *)p; p += sz_lg;
    float *buf_ub = sz_ub ? (float *)(void *)p : NULL; p += sz_ub;
    int8_t *buf_qad = (int8_t *)p; p += sz_qad;
    float *buf_dad = (float *)(void *)p; p += sz_dad;
    int32_t *buf_cod = (int32_t *)(void *)p; p += sz_dad;
    int8_t *buf_qaf = (int8_t *)p; p += sz_qaf;
    float *buf_daf = (float *)(void *)p; p += sz_daf;
    int32_t *buf_cof = (int32_t *)(void *)p; p += sz_daf;
    float *buf_as = sz_as ? (float *)(void *)p : NULL; p += sz_as;
    double *buf_af = sz_af ? (double *)(void *)p : NULL; p += sz_af;

    RtLsDraftCtx dctx;
    memset(&dctx, 0, sizeof(dctx));
    dctx.ds = ds; dctx.tier = rt_qd_tier();
    dctx.x = buf_x; dctx.h = buf_h; dctx.r = buf_r; dctx.q = buf_q; dctx.att = buf_att;
    dctx.k = buf_k; dctx.v = buf_v; dctx.mlp = buf_mlp; dctx.u_buf = buf_ub;
    dctx.qa_d = buf_qad; dctx.da_d = buf_dad; dctx.corr_d = buf_cod;
    dctx.qa_ff = buf_qaf; dctx.da_ff = buf_daf; dctx.corr_ff = buf_cof;
    dctx.attn_scratch = buf_as; dctx.attn_scratch_f64 = buf_af;

    RtLvCtx tctx;
    memset(&tctx, 0, sizeof(tctx));
    tctx.sp = ts;
    tctx.x = buf_x; tctx.h = buf_h; tctx.r = buf_r; tctx.q = buf_q; tctx.att = buf_att;
    tctx.k = buf_k; tctx.v = buf_v; tctx.mlp = buf_mlp; tctx.logits = buf_lg;
    tctx.attn_scratch = buf_as; tctx.attn_scratch_f64 = buf_af;

    RtLsSpecLoop loop;
    memset(&loop, 0, sizeof(loop));
    loop.dctx = &dctx; loop.tctx = &tctx; loop.ts = ts;
    loop.d_pref = d_pref; loop.t_pref = t_pref; loop.eos_ids = eos_ids;
    loop.pending0 = pending0; loop.base_pos = base_pos;
    loop.d_base = d_base; loop.d_plen = d_plen;
    loop.t_base = t_base; loop.t_plen = t_plen;
    loop.n_eos = n_eos; loop.k_draft = k_draft; loop.max_new = max_new; loop.t_bs = t_bs;
    loop.emitted = emitted;
    atomic_init(&tctx.bar.arrived, 0);
    atomic_init(&tctx.bar.gen, 0u);
    atomic_init(&tctx.bar.waiters, 0u);

    if (nt_t == 1) rt_ls_spec_worker(&loop, 0, 1);
    else rt_pool_run(&st->pool, nt_t, rt_ls_spec_worker, &loop);

    int64_t out_n = loop.status == 0 ? (8 + loop.n_emit) : 8;
    int out_slot = rt_alloc_slot_ex(st, DT_I64, out_n, false, out_h, errbuf, errsz);
    if (out_slot < 0) return rt_op_err(errcode, NULL, 0, "OOM", "");
    int64_t *o = (int64_t *)st->slots[out_slot].host_ptr;
    o[0] = loop.status; o[1] = loop.n_emit; o[2] = loop.accepted; o[3] = loop.drafted;
    o[4] = loop.rounds; o[5] = loop.finish_code;
    o[6] = loop.d_kv_committed; o[7] = loop.t_kv_committed;
    if (loop.status == 0) memcpy(o + 8, emitted, (size_t)loop.n_emit * sizeof(int64_t));
    return true;
}

#if defined(__clang__)
#pragma float_control(pop)
#elif defined(__GNUC__)
#pragma GCC pop_options
#endif

#endif /* ALIEN_ML_RT_CPU_FUSED_OPS_H */
