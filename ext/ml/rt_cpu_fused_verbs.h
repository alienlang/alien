#ifndef ALIEN_ML_RT_CPU_FUSED_VERBS_H
#define ALIEN_ML_RT_CPU_FUSED_VERBS_H

/* -------------------------------------------------------------------------
 * Fused CPU Transformer & optimizer verbs (CPU_*).
 *
 * Every verb returns exactly one fresh output handle, runs on host slots only
 * (CUDA sessions or CUDA slots fail with ERR_INVALID_ARG), and supports f32
 * (AVX-512F fast path with a portable scalar fallback) and f64 (scalar). All float
 * tensor operands of one verb share a dtype; the output takes that dtype except
 * CPU_SUM_SQ_F64 (always an f64 scalar). Shapes are checked by exact numel equality.
 *
 * Wire forms (tokens after the verb; refs are h:<id>/r:<reg> in batches, plain ids
 * standalone; optional refs accept the literal `0` or `none`; float scalars accept
 * decimal or 0x + 16 hex digits of raw f64 bits):
 *   CPU_RMSNORM_FWD      x w rows cols eps
 *   CPU_RMSNORM_BWD_DX   dy x w rows cols eps
 *   CPU_RMSNORM_BWD_DW   dy x w rows cols eps
 *   CPU_LAYERNORM_FWD    x w|0 b|0 rows cols eps
 *   CPU_LAYERNORM_BWD_DX dy x w|0 rows cols eps
 *   CPU_SOFTMAX_FWD      x rows cols
 *   CPU_SOFTMAX_BWD      dy y rows cols
 *   CPU_GELU_TANH_FWD    x
 *   CPU_SWIGLU_FWD       gate up
 *   CPU_SWIGLU_BWD_GATE  dout gate up
 *   CPU_SWIGLU_BWD_UP    dout gate
 *   CPU_ROPE_NEOX_FWD    x B H S D pos_off base
 *   CPU_ROPE_NEOX_BWD    dy B H S D pos_off base
 *   CPU_SDPA_FWD         q k v BH Sq Sk D is_causal scale
 *   CPU_SDPA_BWD_Q       dout q k v out BH Sq Sk D is_causal scale
 *   CPU_SDPA_BWD_KV      dout q k v out BH Sq Sk D is_causal scale want_v
 *   CPU_CE_FWD           logits targets N V ignore_idx
 *   CPU_CE_BWD           dloss logits targets N V ignore_idx
 *   CPU_LINEAR_BIAS      x w b|0 M N K
 *   CPU_SUM_SQ_F64       x
 *   CPU_ADAMW_M          m g norm|0 max_norm beta1
 *   CPU_ADAMW_V          v g norm|0 max_norm beta2
 *   CPU_ADAMW_PARAM      p m_new v_new lr bc1 bc2 eps decay
 *
 * Handles: every required tensor operand must be a live ref (`0`/`none` are accepted only
 * in the optional slots listed above; w is required for all three RMSNorm verbs). Inputs
 * are read-only and each verb writes a fresh output slot, so passing the same handle for
 * several inputs (self-attention q == k == v, swiglu(x, x), softmax_bwd(y, y)) is valid.
 *
 * Numerics follow lib/exp/ml/ops.aln and optim.aln: normalization statistics are
 * accumulated in f64 and, like norm-accum-dtype, the f32 normalization arithmetic
 * ((x - mean) * rstd * w + b, and both dx formulas) stays in f64 until one final cast.
 * RoPE tables reproduce rope-tables (phase dtype selection, base^(-2k/D)); clipping
 * uses min(1, max_norm / (norm + 1e-6)) in f64 before rounding g * coef to the gradient
 * dtype; AdamW applies the f32-rounded constants in adamw-step's operation order.
 * Cross-entropy evaluates (max - logit[t]) + log(sum exp(x - max)), so a large common
 * logit offset cannot cancel the loss; f64 row losses and their mean use long double.
 * SDPA normalizes probabilities before touching V; a finite-V output column that still
 * overflows (sum p_j = 1 + 1 ulp times values near the max) takes a rare f64 midpoint
 * recompute clamped into [vmin, vmax]. The f32 dK/dV recomputation uses the same
 * exponential (and flush of exp(d) for d < -87) as forward and dQ, so all four agree on
 * every P; ds is exactly 0 when P == 0 or a valid row sees one key (NaN rows still
 * propagate), and dp, D_i, ds and the dQ/dK accumulators are f64 for f32 inputs and
 * long double for f64 inputs (on AArch64, where long double is binary128 in software,
 * f64 SDPA backward is correspondingly slower).
 *
 * Accumulation contract: CPU_LINEAR_BIAS delegates to rt_gemm2_f32_batched on covered
 * AVX-512 f32 shapes and rt_gemm_dispatch elsewhere, so f32 products accumulate in f32
 * exactly like the GEMM verb, PyTorch/MKL and cuBLAS (the pure tensor.aln evaluator
 * accumulates f32 matmuls in f64; expect ~K * 2^-24 relative differences there). f32 SDPA
 * scores and P @ V also accumulate in f32 lanes; all row statistics (norms, softmax/CE
 * sums, sum of squares, RMSNorm dW) accumulate in f64.
 *
 * Nonfinite edge semantics (chosen to match the portable primitive compositions):
 *   - softmax rows (and SDPA score rows, CE log-softmax rows) containing NaN, or
 *     whose max is +Inf or -Inf (all -Inf), produce NaN, like t-softmax.
 *   - CPU_GELU_TANH_FWD(-Inf) is NaN and (+Inf) is +Inf, like the primitive
 *     0.5 * x * (1 + tanh(...)); the f32 path evaluates the cancellation-free
 *     identity x * sigmoid(2z), so very negative finite inputs return a tiny value
 *     (or -0) where the primitives return exactly -0 (difference < 1e-30).
 *   - silu(+-Inf) takes the EW_UNARY silu limits (+Inf, 0); dsilu(+-Inf) is 1 / 0.
 *     Finite gates below -87, where the AVX-512 sigmoid saturates, keep their tiny
 *     nonzero silu and dsilu (as EW_UNARY silu does) in every build.
 *   - Intentional difference: causal SDPA with Sk < Sq gives query rows that see
 *     no key an all-zero output (and zero gradient); the portable t-causal-sdpa
 *     only accepts Sq == Sk, where every row sees at least one key.
 *   - CE targets outside [0, V) that are not ignore_idx fail with ERR_INVALID_ARG.
 *
 * Reductions that span rows (RMSNorm dW, CE loss, sum of squares) use fixed chunking
 * independent of the worker count, so results are bit-identical for any thread count.
 *
 * Include after resolve_ref() in alien_ml_rt.c (uses rt_common.h, rt_ops.h helpers).
 * ------------------------------------------------------------------------- */

#include <math.h>

/* Pool wake-up costs more than small AVX-512 rows; only large ops leave thread 0. */
#define RT_CFO_ELEM_PAR_MIN 131072
#define RT_CFO_SDPA_PAR_WORK 524288.0
#define RT_CFO_ROWS_PAR_MIN_ROWS 16
#define RT_CFO_ROWS_PAR_MIN_ELEMS 131072.0
#define RT_CFO_STACK_SK 512
#define RT_CFO_STACK_D 256

/* Shared operand bundle handed to every range kernel; field roles are per verb. */
typedef struct {
    RtDtype dt;
    const void *x, *y, *w, *b, *z;
    void *out;
    int64_t rows, cols;
    double eps;
    double f0, f1, f2, f3, f4;
    int64_t B, H, S, D, half, Sq, Sk, chunk;
    int causal, want_v, phase64, bwd;
    const void *ct, *stab;
    void *scratch;
    int64_t spt;
    double *part;
    long double *stats;  /* SDPA KV f64 rows: max, 1/sum, dout . out */
    float *f32_m;        /* SDPA KV f32 rows: max (padded to 16) */
    float *f32_inv;      /* SDPA KV f32 rows: 1/sum (padded to 16) */
    double *f32_di;      /* SDPA KV f32 rows: dout . out */
    long double *lpart;  /* CE per-row losses */
    int64_t acc_off;     /* SDPA per-thread scratch: byte offset of the D-wide accumulator */
    const void *tgt;
    RtDtype tdt;
    int64_t ignore;
} RtCfoArgs;

typedef void (*RtCfoRangeFn)(const RtCfoArgs *a, int tid, int64_t i0, int64_t i1);

typedef struct {
    RtCfoRangeFn fn;
    const RtCfoArgs *a;
    int64_t n, align;
} RtCfoPar;

/* Splits [0, n) into balanced align-sized units, one contiguous span per worker. */
static void rt_cfo_par_task(void *ctx, int tid, int nt) {
    const RtCfoPar *p = (const RtCfoPar *)ctx;
    int64_t units = (p->n + p->align - 1) / p->align;
    int64_t base = units / nt, rem = units % nt;
    int64_t u0 = (int64_t)tid * base + (tid < rem ? tid : rem);
    int64_t u1 = u0 + base + (tid < rem ? 1 : 0);
    int64_t i0 = u0 * p->align, i1 = u1 * p->align;
    if (i1 > p->n) i1 = p->n;
    if (i0 < i1) p->fn(p->a, tid, i0, i1);
}

/* Dispatches an explicit thread limit, which SDPA also uses to size scratch. */
static void rt_cfo_par_run(RtPool *pool, RtCfoRangeFn fn, const RtCfoArgs *a, int64_t n,
                           int64_t align, int nt) {
    if (nt <= 1) {
        fn(a, 0, 0, n);
        return;
    }
    RtCfoPar p = { fn, a, n, align };
    rt_pool_run(pool, nt, rt_cfo_par_task, &p);
}

/* Runs fn over [0, n) inline or on the host pool; tid always stays < RT_POOL_MAX_THREADS. */
static void rt_cfo_par(RtState *st, RtCfoRangeFn fn, const RtCfoArgs *a, int64_t n,
                       int64_t align, bool parallel) {
    if (n <= 0) return;
    if (align < 1) align = 1;
    int64_t units = (n + align - 1) / align;
    int nt = !parallel ? 1 : units < RT_POOL_MAX_THREADS ? (int)units : RT_POOL_MAX_THREADS;
    rt_cfo_par_run(&st->pool, fn, a, n, align, nt);
}

/* -------------------------------------------------------------------------
 * Vector helpers
 * ------------------------------------------------------------------------- */

#if defined(__AVX512F__)
static inline __mmask16 rt_cfo_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}

static inline __m512d rt_cfo_lo_pd(__m512 v) {
    return _mm512_cvtps_pd(_mm512_castps512_ps256(v));
}

static inline __m512d rt_cfo_hi_pd(__m512 v) {
    return _mm512_cvtps_pd(_mm256_castpd_ps(_mm512_extractf64x4_pd(_mm512_castps_pd(v), 1)));
}

static inline __m512 rt_cfo_join_ps(__m512d lo, __m512d hi) {
    __m256 l = _mm512_cvtpd_ps(lo), h = _mm512_cvtpd_ps(hi);
    return _mm512_castpd_ps(_mm512_insertf64x4(_mm512_castps_pd(_mm512_castps256_ps512(l)),
                                               _mm256_castps_pd(h), 1));
}

/* exp(d) for non-NaN d <= 0 (d < -87 flushed to 0) when caller already ruled out NaN/d > 87. */
static inline __m512 rt_cfo_exp_neg_nonnan_ps(__m512 d) {
    const __m512 lim = _mm512_set1_ps(-87.0f);
    __mmask16 small = _mm512_cmp_ps_mask(d, lim, _CMP_LT_OQ);
    __m512 e = rt_avx512_exp_ps(_mm512_max_ps(lim, d));
    return _mm512_mask_mov_ps(e, small, _mm512_setzero_ps());
}

/* exp(d) for d <= 0 (NaN preserved, d < -87 flushed to 0) via rt_avx512_exp_ps, trap-free on NaN. */
static inline __m512 rt_cfo_exp_neg_ps(__m512 d) {
    const __m512 vzero = _mm512_setzero_ps();
    const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i vinf_i = _mm512_set1_epi32(0x7f800000);
    const __m512i v87_i = _mm512_set1_epi32(0x42ae0000);
    const __m512i vm87_i = _mm512_set1_epi32((int)0xc2ae0000u);
    __m512i di = _mm512_castps_si512(d);
    __m512i abits = _mm512_and_si512(di, vabs_mask);
    __mmask16 over = _mm512_cmpgt_epi32_mask(abits, v87_i);
    __m512 e = rt_avx512_exp_ps(_mm512_mask_mov_ps(d, over, vzero));
    __mmask16 nan_m = _mm512_cmpgt_epi32_mask(abits, vinf_i);
    __mmask16 small = _mm512_cmpgt_epu32_mask(di, vm87_i);
    e = _mm512_maskz_mov_ps((__mmask16)~small, e);
    return _mm512_mask_mov_ps(e, nan_m, d);
}

/* Stable logistic sigmoid; lanes with |g| > 87 saturate to exactly 0 or 1. */
static inline __m512 rt_cfo_sigmoid_ps(__m512 g) {
    const __m512 one = _mm512_set1_ps(1.0f);
    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(_mm512_castps_si512(g), _mm512_set1_epi32(0x7fffffff)));
    __m512 e = rt_cfo_exp_neg_ps(_mm512_sub_ps(_mm512_setzero_ps(), ax));
    __m512 inv = _mm512_div_ps(one, _mm512_add_ps(one, e));
    __mmask16 neg = _mm512_cmp_ps_mask(g, _mm512_setzero_ps(), _CMP_LT_OQ);
    return _mm512_mask_mov_ps(inv, neg, _mm512_mul_ps(e, inv));
}
#endif

/* Sum of x in f64. */
static inline double rt_cfo_sum_f32(const float *x, int64_t n) {
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    int64_t j = 0;
    for (; j < n; j += 16) {
        __m512 v = _mm512_maskz_loadu_ps(rt_cfo_m16(n - j), x + j);
        a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(v));
        a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(v));
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) s += (double)x[j];
    return s;
#endif
}

/* Sum of x^2 in f64 with exact widened products. */
static inline double rt_cfo_sumsq_f32(const float *x, int64_t n) {
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    int64_t j = 0;
    for (; j < n; j += 16) {
        __m512 v = _mm512_maskz_loadu_ps(rt_cfo_m16(n - j), x + j);
        __m512d lo = rt_cfo_lo_pd(v), hi = rt_cfo_hi_pd(v);
        a0 = _mm512_fmadd_pd(lo, lo, a0);
        a1 = _mm512_fmadd_pd(hi, hi, a1);
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) s += (double)x[j] * (double)x[j];
    return s;
#endif
}

/* Sum of (x - mean)^2 in f64. */
static inline double rt_cfo_csumsq_f32(const float *x, int64_t n, double mean) {
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    __m512d vm = _mm512_set1_pd(mean);
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        __m512 v = _mm512_maskz_loadu_ps(m, x + j);
        __m512d dlo = _mm512_maskz_sub_pd((__mmask8)(m & 0xFF), rt_cfo_lo_pd(v), vm);
        __m512d dhi = _mm512_maskz_sub_pd((__mmask8)(m >> 8), rt_cfo_hi_pd(v), vm);
        a0 = _mm512_fmadd_pd(dlo, dlo, a0);
        a1 = _mm512_fmadd_pd(dhi, dhi, a1);
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) {
        double d = (double)x[j] - mean;
        s += d * d;
    }
    return s;
#endif
}

/* Dot product of a and b accumulated in f64 with exact widened products. */
static inline double rt_cfo_ddot_f32(const float *a, const float *b, int64_t n) {
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        __m512 va = _mm512_maskz_loadu_ps(m, a + j), vb = _mm512_maskz_loadu_ps(m, b + j);
        a0 = _mm512_fmadd_pd(rt_cfo_lo_pd(va), rt_cfo_lo_pd(vb), a0);
        a1 = _mm512_fmadd_pd(rt_cfo_hi_pd(va), rt_cfo_hi_pd(vb), a1);
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) s += (double)a[j] * (double)b[j];
    return s;
#endif
}

/* Sum of a*b*c in f64 (a*b exact in f64). */
static inline double rt_cfo_ddot3_f32(const float *a, const float *b, const float *c, int64_t n) {
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        __m512 va = _mm512_maskz_loadu_ps(m, a + j), vb = _mm512_maskz_loadu_ps(m, b + j);
        __m512 vc = _mm512_maskz_loadu_ps(m, c + j);
        a0 = _mm512_fmadd_pd(_mm512_mul_pd(rt_cfo_lo_pd(va), rt_cfo_lo_pd(vb)), rt_cfo_lo_pd(vc), a0);
        a1 = _mm512_fmadd_pd(_mm512_mul_pd(rt_cfo_hi_pd(va), rt_cfo_hi_pd(vb)), rt_cfo_hi_pd(vc), a1);
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) s += ((double)a[j] * (double)b[j]) * (double)c[j];
    return s;
#endif
}

#if defined(__AVX512F__)
/* Lanes of the f32 attention dot before its horizontal sum: two FMA chains over 32-wide
 * steps, a masked 16-wide tail on the first chain, then a0 + a1. */
static inline __m512 rt_cfo_fdot_lanes_f32(const float *a, const float *b, int64_t n) {
    __m512 a0 = _mm512_setzero_ps(), a1 = _mm512_setzero_ps();
    int64_t j = 0;
    for (; j + 32 <= n; j += 32) {
        a0 = _mm512_fmadd_ps(_mm512_loadu_ps(a + j), _mm512_loadu_ps(b + j), a0);
        a1 = _mm512_fmadd_ps(_mm512_loadu_ps(a + j + 16), _mm512_loadu_ps(b + j + 16), a1);
    }
    for (; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        a0 = _mm512_fmadd_ps(_mm512_maskz_loadu_ps(m, a + j), _mm512_maskz_loadu_ps(m, b + j), a0);
    }
    return _mm512_add_ps(a0, a1);
}

/* Horizontal sum with a fixed pairing: lane i + lane i+8, then i + i+4, then i + i+2, then
 * lane 0 + lane 1 (the _mm512_reduce_add_ps tree), so every caller rounds identically. */
static inline float rt_cfo_hsum_ps(__m512 v) {
    __m256 h = _mm256_add_ps(_mm256_castpd_ps(_mm512_extractf64x4_pd(_mm512_castps_pd(v), 1)),
                             _mm512_castps512_ps256(v));
    __m128 q = _mm_add_ps(_mm256_extractf128_ps(h, 1), _mm256_castps256_ps128(h));
    __m128 e = _mm_add_ps(q, _mm_shuffle_ps(q, q, _MM_SHUFFLE(1, 0, 3, 2)));
    return _mm_cvtss_f32(e) + _mm_cvtss_f32(_mm_shuffle_ps(e, e, _MM_SHUFFLE(1, 1, 1, 1)));
}

/* Sixteen rt_cfo_hsum_ps reductions at once with the same pairing at every level. Lane j of
 * the result reduces v[4 * (j & 3) + (j >> 2)], so callers store item j in that slot. */
static inline __m512 rt_cfo_hsum16_ps(const __m512 v[16]) {
    __m512 s1[8], s2[4], s3[2];
    for (int t = 0; t < 8; ++t) {
        __m512 x = v[2 * t], y = v[2 * t + 1];
        s1[t] = _mm512_add_ps(_mm512_shuffle_f32x4(x, y, 0xEE), _mm512_shuffle_f32x4(x, y, 0x44));
    }
    for (int t = 0; t < 4; ++t) {
        __m512 x = s1[2 * t], y = s1[2 * t + 1];
        s2[t] = _mm512_add_ps(_mm512_shuffle_f32x4(x, y, 0xDD), _mm512_shuffle_f32x4(x, y, 0x88));
    }
    for (int t = 0; t < 2; ++t) {
        __m512 x = s2[2 * t], y = s2[2 * t + 1];
        s3[t] = _mm512_add_ps(_mm512_shuffle_ps(x, y, _MM_SHUFFLE(1, 0, 1, 0)),
                              _mm512_shuffle_ps(x, y, _MM_SHUFFLE(3, 2, 3, 2)));
    }
    return _mm512_add_ps(_mm512_shuffle_ps(s3[0], s3[1], _MM_SHUFFLE(2, 0, 2, 0)),
                         _mm512_shuffle_ps(s3[0], s3[1], _MM_SHUFFLE(3, 1, 3, 1)));
}
#endif

/* Fast f32-accumulated dot product (attention scores). */
static inline float rt_cfo_fdot_f32(const float *a, const float *b, int64_t n) {
#if defined(__AVX512F__)
    return rt_cfo_hsum_ps(rt_cfo_fdot_lanes_f32(a, b, n));
#else
    float s = 0.0f;
    for (int64_t j = 0; j < n; ++j) s += a[j] * b[j];
    return s;
#endif
}

/* y += alpha * x over n floats. */
static inline void rt_cfo_axpy_f32(float *y, float alpha, const float *x, int64_t n) {
#if defined(__AVX512F__)
    __m512i vai = _mm512_set1_epi32((int)rt_f32_bits(alpha));
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        __m512 vy = _mm512_maskz_loadu_ps(m, y + j);
        __m512 va = _mm512_castsi512_ps(_mm512_maskz_mov_epi32(m, vai));
        _mm512_mask_storeu_ps(y + j, m, _mm512_fmadd_ps(va, _mm512_maskz_loadu_ps(m, x + j), vy));
    }
#else
    for (int64_t j = 0; j < n; ++j) y[j] += alpha * x[j];
#endif
}

#if defined(__AVX512F__)
static inline __mmask16 rt_cfo_nan_mask_ps(__m512 v, __m512i vabs, __m512i vinf) {
#if defined(__AVX512DQ__)
    (void)vabs;
    (void)vinf;
    return _mm512_fpclass_ps_mask(v, 0x81);
#else
    return _mm512_cmpgt_epi32_mask(_mm512_and_si512(_mm512_castps_si512(v), vabs), vinf);
#endif
}
#endif

/* Row max that also reports whether any element is NaN (trap-free on qNaN/sNaN across
 * every compiler/ISA; early-exits on NaN before unmasked AVX-512 vmaxps, using vfpclassps
 * on AVX-512DQ and pure AVX-512F integer bit-screen otherwise). */
static inline float rt_cfo_rowmax_f32(const float *x, int64_t n, bool *has_nan) {
    if (n <= 0) {
        *has_nan = false;
        return -INFINITY;
    }
#if defined(__AVX512F__)
    const __m512 ninf = _mm512_set1_ps(-INFINITY);
    const __m512i vabs = _mm512_set1_epi32(0x7fffffff);
    const __m512i vinf = _mm512_set1_epi32(0x7f800000);
    __m512 vm0 = ninf, vm1 = ninf;
    int64_t j = 0;
    if (n > 64) {
        for (; j + 64 <= n; j += 64) {
            __m512 v0 = _mm512_loadu_ps(x + j);
            __m512 v1 = _mm512_loadu_ps(x + j + 16);
            __m512 v2 = _mm512_loadu_ps(x + j + 32);
            __m512 v3 = _mm512_loadu_ps(x + j + 48);
#if defined(__AVX512DQ__)
            __mmask16 nm = (__mmask16)(_mm512_fpclass_ps_mask(v0, 0x81) |
                                       _mm512_fpclass_ps_mask(v1, 0x81) |
                                       _mm512_fpclass_ps_mask(v2, 0x81) |
                                       _mm512_fpclass_ps_mask(v3, 0x81));
            if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
#else
            __m512i a0 = _mm512_and_si512(_mm512_castps_si512(v0), vabs);
            __m512i a1 = _mm512_and_si512(_mm512_castps_si512(v1), vabs);
            __m512i a2 = _mm512_and_si512(_mm512_castps_si512(v2), vabs);
            __m512i a3 = _mm512_and_si512(_mm512_castps_si512(v3), vabs);
            __m512i am = _mm512_max_epi32(_mm512_max_epi32(a0, a1), _mm512_max_epi32(a2, a3));
            if (__builtin_expect(_mm512_cmpgt_epi32_mask(am, vinf) != 0, 0)) { *has_nan = true; return (float)NAN; }
#endif
            vm0 = _mm512_max_ps(vm0, _mm512_max_ps(v0, v1));
            vm1 = _mm512_max_ps(vm1, _mm512_max_ps(v2, v3));
        }
    }
    int64_t rem = n - j;
    if (rem > 0) {
        const float *p = x + j;
        if (rem <= 16) {
            __m512 v0 = (rem == 16) ? _mm512_loadu_ps(p) : _mm512_mask_loadu_ps(ninf, rt_cfo_m16(rem), p);
            if (__builtin_expect(rt_cfo_nan_mask_ps(v0, vabs, vinf) != 0, 0)) { *has_nan = true; return (float)NAN; }
            vm0 = (j == 0) ? v0 : _mm512_max_ps(vm0, v0);
        } else if (rem <= 32) {
            __m512 v0 = _mm512_loadu_ps(p);
            __m512 v1 = (rem == 32) ? _mm512_loadu_ps(p + 16)
                                    : _mm512_mask_loadu_ps(ninf, rt_cfo_m16(rem - 16), p + 16);
            __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) |
                                       rt_cfo_nan_mask_ps(v1, vabs, vinf));
            if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
            vm0 = _mm512_max_ps(vm0, v0);
            vm1 = _mm512_max_ps(vm1, v1);
        } else if (rem <= 48) {
            __m512 v0 = _mm512_loadu_ps(p);
            __m512 v1 = _mm512_loadu_ps(p + 16);
            __m512 v2 = (rem == 48) ? _mm512_loadu_ps(p + 32)
                                    : _mm512_mask_loadu_ps(ninf, rt_cfo_m16(rem - 32), p + 32);
            __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) |
                                       rt_cfo_nan_mask_ps(v1, vabs, vinf) |
                                       rt_cfo_nan_mask_ps(v2, vabs, vinf));
            if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
            vm0 = _mm512_max_ps(vm0, _mm512_max_ps(v0, v1));
            vm1 = _mm512_max_ps(vm1, v2);
        } else {
            __m512 v0 = _mm512_loadu_ps(p);
            __m512 v1 = _mm512_loadu_ps(p + 16);
            __m512 v2 = _mm512_loadu_ps(p + 32);
            __m512 v3 = (rem == 64) ? _mm512_loadu_ps(p + 48)
                                    : _mm512_mask_loadu_ps(ninf, rt_cfo_m16(rem - 48), p + 48);
            __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) |
                                       rt_cfo_nan_mask_ps(v1, vabs, vinf) |
                                       rt_cfo_nan_mask_ps(v2, vabs, vinf) |
                                       rt_cfo_nan_mask_ps(v3, vabs, vinf));
            if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
            vm0 = _mm512_max_ps(vm0, _mm512_max_ps(v0, v1));
            vm1 = _mm512_max_ps(vm1, _mm512_max_ps(v2, v3));
        }
    }
    *has_nan = false;
    return _mm512_reduce_max_ps((j == 0 && rem <= 16) ? vm0 : _mm512_max_ps(vm0, vm1));
#else
    int32_t kmax = (int32_t)0x807fffffu, kmin = 0x7f800000;
    for (int64_t j = 0; j < n; ++j) {
        int32_t k = rt_f32_ord_key(rt_f32_bits(x[j]));
        if (k > kmax) kmax = k;
        if (k < kmin) kmin = k;
    }
    if (__builtin_expect(kmax > 0x7f800000 || kmin < (int32_t)0x807fffffu, 0)) {
        *has_nan = true;
        return (float)NAN;
    }
    *has_nan = false;
    return rt_f32_from_bits(rt_f32_unkey(kmax));
#endif
}

static inline double rt_cfo_rowmax_f64(const double *x, int64_t n, bool *has_nan) {
    double m = -INFINITY;
    for (int64_t j = 0; j < n; ++j) {
        if (rt_f64_abs_bits(x[j]) > UINT64_C(0x7ff0000000000000)) {
            *has_nan = true;
            return (double)NAN;
        }
        if (x[j] > m) m = x[j];
    }
    *has_nan = false;
    return m;
}

/* Stores e[j] = exp(x[j] - m) (e may alias x) and returns the f64 sum. */
static inline double rt_cfo_exp_sub_f32(const float *x, float *e, int64_t n, float m) {
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    __m512 vm = _mm512_set1_ps(m);
    int64_t j = 0;
    for (; j + 16 <= n; j += 16) {
        __m512 ev = rt_cfo_exp_neg_nonnan_ps(_mm512_sub_ps(_mm512_loadu_ps(x + j), vm));
        if (e) _mm512_storeu_ps(e + j, ev);
        a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(ev));
        a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(ev));
    }
    if (j < n) {
        /* Masked-off tail lanes take m, so they evaluate exp(0) instead of exp(0 - m), which
         * raises FE_OVERFLOW / FE_INVALID when m is very negative; they are zeroed after. */
        __mmask16 k = rt_cfo_m16(n - j);
        __m512 ev = _mm512_maskz_mov_ps(k, rt_cfo_exp_neg_nonnan_ps(_mm512_sub_ps(_mm512_mask_loadu_ps(vm, k, x + j), vm)));
        if (e) _mm512_mask_storeu_ps(e + j, k, ev);
        a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(ev));
        a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(ev));
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) {
        float d = x[j] - m;
        float v = d < -87.0f ? 0.0f : expf(d);
        if (e) e[j] = v;
        s += (double)v;
    }
    return s;
#endif
}

/* Scalar twin of the exp_sub lanes (same flush and, under AVX-512, the same polynomial), so
 * attention probabilities recomputed one at a time match the row-vector ones bit for bit. */
static inline float rt_cfo_expn_f32(float d) {
#if defined(__AVX512F__)
    return _mm512_cvtss_f32(rt_cfo_exp_neg_ps(_mm512_set1_ps(d)));
#else
    if (rt_f32_abs_bits(d) > 0x7f800000u) return d;
    return d < -87.0f ? 0.0f : expf(d);
#endif
}

static inline double rt_cfo_exp_sub_f64(const double *x, double *e, int64_t n, double m) {
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) {
        double v = exp(x[j] - m);
        if (e) e[j] = v;
        s += v;
    }
    return s;
}

static inline void rt_cfo_fill_f32(float *y, int64_t n, float v) {
    for (int64_t j = 0; j < n; ++j) y[j] = v;
}

static inline void rt_cfo_fill_f64(double *y, int64_t n, double v) {
    for (int64_t j = 0; j < n; ++j) y[j] = v;
}

static inline void rt_cfo_scale_f32(float *y, float s, int64_t n) {
#if defined(__AVX512F__)
    __m512 vs = _mm512_set1_ps(s);
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 k = rt_cfo_m16(n - j);
        _mm512_mask_storeu_ps(y + j, k, _mm512_mul_ps(_mm512_maskz_loadu_ps(k, y + j), vs));
    }
#else
    for (int64_t j = 0; j < n; ++j) y[j] *= s;
#endif
}

/* Scalar activation references (f64 and portable f32 fallbacks, bit-guarded against FP traps). */
static inline double rt_cfo_sigmoid_d(double g) {
    uint64_t u = rt_f64_bits(g);
    if ((u & UINT64_C(0x7fffffffffffffff)) > UINT64_C(0x7ff0000000000000)) return g;
    if (u >> 63) {
        double e = exp(g);
        return e / (1.0 + e);
    }
    return 1.0 / (1.0 + exp(-g));
}

static inline double rt_cfo_silu_d(double g) {
    uint64_t u = rt_f64_bits(g), ax = u & UINT64_C(0x7fffffffffffffff);
    if (ax > UINT64_C(0x7ff0000000000000)) return g;
    if (ax == UINT64_C(0x7ff0000000000000)) return (u >> 63) ? 0.0 : g;
    return g * rt_cfo_sigmoid_d(g);
}

static inline double rt_cfo_dsilu_d(double g) {
    uint64_t u = rt_f64_bits(g), ax = u & UINT64_C(0x7fffffffffffffff);
    if (ax > UINT64_C(0x7ff0000000000000)) return g;
    if (ax == UINT64_C(0x7ff0000000000000)) return (u >> 63) ? 0.0 : 1.0;
    double s = rt_cfo_sigmoid_d(g);
    return s * (1.0 + g * (1.0 - s));
}

/* Portable f32 SwiGLU element i for rt_cfo_swiglu_k's mode: silu or dsilu in f64, one rounding to
 * f32, then the f32 products. The AVX-512 path reuses it for |g| > 87 / NaN so both builds agree. */
static inline float rt_cfo_swiglu1_f32(int mode, const float *g, const float *u, const float *d, int64_t i) {
    if (rt_f32_abs_bits(g[i]) > 0x7f800000u) return g[i];
    if (mode == 0) return (float)rt_cfo_silu_d((double)g[i]) * u[i];
    if (mode == 1) return (d[i] * u[i]) * (float)rt_cfo_dsilu_d((double)g[i]);
    return d[i] * (float)rt_cfo_silu_d((double)g[i]);
}

static inline float rt_cfo_gelu_edge_f32(float x) {
    uint32_t u = rt_f32_bits(x), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u || !(u >> 31)) return x;
    return ax == 0x7f800000u ? (float)NAN : -0.0f;
}

static inline double rt_cfo_gelu_tanh_d(double x) {
    uint64_t u = rt_f64_bits(x), ax = u & UINT64_C(0x7fffffffffffffff);
    if (ax > UINT64_C(0x7ff0000000000000)) return x;
    if (ax == UINT64_C(0x7ff0000000000000)) return (u >> 63) ? (double)NAN : x;
    /* Beyond |x| = 100, tanh(z) is exactly +-1; avoid x^3 overflow on huge finite doubles. */
    if (ax > UINT64_C(0x4059000000000000)) return (u >> 63) ? -0.0 : x;
    double z = 0.7978845608028654 * (x + 0.044715 * (x * x * x));
    return 0.5 * x * (1.0 + tanh(z));
}

/* y = (float)(((x - shift) * scale) [* w] [+ b]) evaluated in f64, matching the widened
 * ops.aln normalization graph that rounds only once at the final cast. */
static inline void rt_cfo_affine_f32(float *y, const float *x, int64_t n, double shift, double scale,
                                     const float *w, const float *b) {
#if defined(__AVX512F__)
    __m512d vs = _mm512_set1_pd(shift), vk = _mm512_set1_pd(scale);
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 k = rt_cfo_m16(n - j);
        __m512 v = _mm512_maskz_loadu_ps(k, x + j);
        __m512d lo = _mm512_mul_pd(_mm512_sub_pd(rt_cfo_lo_pd(v), vs), vk);
        __m512d hi = _mm512_mul_pd(_mm512_sub_pd(rt_cfo_hi_pd(v), vs), vk);
        if (w) {
            __m512 vw = _mm512_maskz_loadu_ps(k, w + j);
            lo = _mm512_mul_pd(lo, rt_cfo_lo_pd(vw));
            hi = _mm512_mul_pd(hi, rt_cfo_hi_pd(vw));
        }
        if (b) {
            __m512 vb = _mm512_maskz_loadu_ps(k, b + j);
            lo = _mm512_add_pd(lo, rt_cfo_lo_pd(vb));
            hi = _mm512_add_pd(hi, rt_cfo_hi_pd(vb));
        }
        _mm512_mask_storeu_ps(y + j, k, rt_cfo_join_ps(lo, hi));
    }
#else
    for (int64_t j = 0; j < n; ++j) {
        double v = ((double)x[j] - shift) * scale;
        if (w) v = v * (double)w[j];
        if (b) v = v + (double)b[j];
        y[j] = (float)v;
    }
#endif
}

/* RMSNorm dx row in f64: dx = inv * (dy * w - x * c), rounded once. */
static inline void rt_cfo_rms_dx_row_f32(float *dx, const float *dy, const float *x, const float *w,
                                         int64_t n, double inv, double c) {
#if defined(__AVX512F__)
    __m512d vi = _mm512_set1_pd(inv), vc = _mm512_set1_pd(c);
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 k = rt_cfo_m16(n - j);
        __m512 vd = _mm512_maskz_loadu_ps(k, dy + j), vw = _mm512_maskz_loadu_ps(k, w + j);
        __m512 vx = _mm512_maskz_loadu_ps(k, x + j);
        __m512d lo = _mm512_mul_pd(vi, _mm512_sub_pd(_mm512_mul_pd(rt_cfo_lo_pd(vd), rt_cfo_lo_pd(vw)),
                                                     _mm512_mul_pd(rt_cfo_lo_pd(vx), vc)));
        __m512d hi = _mm512_mul_pd(vi, _mm512_sub_pd(_mm512_mul_pd(rt_cfo_hi_pd(vd), rt_cfo_hi_pd(vw)),
                                                     _mm512_mul_pd(rt_cfo_hi_pd(vx), vc)));
        _mm512_mask_storeu_ps(dx + j, k, rt_cfo_join_ps(lo, hi));
    }
#else
    for (int64_t j = 0; j < n; ++j)
        dx[j] = (float)(inv * ((double)dy[j] * (double)w[j] - (double)x[j] * c));
#endif
}

/* LayerNorm dx row in f64: dx = rstd * ((g - a1) - ((x - mean) * rstd) * a2), g = dy * w (or dy). */
static inline void rt_cfo_ln_dx_row_f32(float *dx, const float *dy, const float *x, const float *w,
                                        int64_t n, double mean, double rstd, double a1, double a2) {
#if defined(__AVX512F__)
    __m512d vm = _mm512_set1_pd(mean), vr = _mm512_set1_pd(rstd);
    __m512d va1 = _mm512_set1_pd(a1), va2 = _mm512_set1_pd(a2);
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 k = rt_cfo_m16(n - j);
        __m512 vd = _mm512_maskz_loadu_ps(k, dy + j), vx = _mm512_maskz_loadu_ps(k, x + j);
        __m512d glo = rt_cfo_lo_pd(vd), ghi = rt_cfo_hi_pd(vd);
        if (w) {
            __m512 vw = _mm512_maskz_loadu_ps(k, w + j);
            glo = _mm512_mul_pd(glo, rt_cfo_lo_pd(vw));
            ghi = _mm512_mul_pd(ghi, rt_cfo_hi_pd(vw));
        }
        __m512d xlo = _mm512_mul_pd(_mm512_sub_pd(rt_cfo_lo_pd(vx), vm), vr);
        __m512d xhi = _mm512_mul_pd(_mm512_sub_pd(rt_cfo_hi_pd(vx), vm), vr);
        __m512d lo = _mm512_mul_pd(vr, _mm512_sub_pd(_mm512_sub_pd(glo, va1), _mm512_mul_pd(xlo, va2)));
        __m512d hi = _mm512_mul_pd(vr, _mm512_sub_pd(_mm512_sub_pd(ghi, va1), _mm512_mul_pd(xhi, va2)));
        _mm512_mask_storeu_ps(dx + j, k, rt_cfo_join_ps(lo, hi));
    }
#else
    for (int64_t j = 0; j < n; ++j) {
        double g = w ? (double)dy[j] * (double)w[j] : (double)dy[j];
        dx[j] = (float)(rstd * ((g - a1) - (((double)x[j] - mean) * rstd) * a2));
    }
#endif
}

/* -------------------------------------------------------------------------
 * Row kernels: RMSNorm / LayerNorm / softmax
 * ------------------------------------------------------------------------- */

static void rt_cfo_rms_fwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        if (a->dt == DT_F32) {
            const float *x = (const float *)a->x + r * C, *w = (const float *)a->w;
            float *y = (float *)a->out + r * C;
            double inv = 1.0 / sqrt(rt_cfo_sumsq_f32(x, C) / (double)C + a->eps);
            rt_cfo_affine_f32(y, x, C, 0.0, inv, w, NULL);
        } else {
            const double *x = (const double *)a->x + r * C, *w = (const double *)a->w;
            double *y = (double *)a->out + r * C;
            double ss = 0.0;
            for (int64_t j = 0; j < C; ++j) ss += x[j] * x[j];
            double inv = 1.0 / sqrt(ss / (double)C + a->eps);
            for (int64_t j = 0; j < C; ++j) y[j] = (x[j] * inv) * w[j];
        }
    }
}

/* Fused sum(x^2) and sum((dy * w) * x) in f64 (bit-identical to sumsq + ddot3). */
static inline void rt_cfo_rms_bwd_stats_f32(const float *x, const float *dy, const float *w,
                                            int64_t n, double *ss_out, double *dot_out) {
#if defined(__AVX512F__)
    __m512d s0 = _mm512_setzero_pd(), s1 = _mm512_setzero_pd();
    __m512d d0 = _mm512_setzero_pd(), d1 = _mm512_setzero_pd();
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        __m512 vx = _mm512_maskz_loadu_ps(m, x + j);
        __m512 vd = _mm512_maskz_loadu_ps(m, dy + j);
        __m512 vw = _mm512_maskz_loadu_ps(m, w + j);
        __m512d xlo = rt_cfo_lo_pd(vx), xhi = rt_cfo_hi_pd(vx);
        s0 = _mm512_fmadd_pd(xlo, xlo, s0);
        s1 = _mm512_fmadd_pd(xhi, xhi, s1);
        d0 = _mm512_fmadd_pd(_mm512_mul_pd(rt_cfo_lo_pd(vd), rt_cfo_lo_pd(vw)), xlo, d0);
        d1 = _mm512_fmadd_pd(_mm512_mul_pd(rt_cfo_hi_pd(vd), rt_cfo_hi_pd(vw)), xhi, d1);
    }
    *ss_out = _mm512_reduce_add_pd(_mm512_add_pd(s0, s1));
    *dot_out = _mm512_reduce_add_pd(_mm512_add_pd(d0, d1));
#else
    double ss = 0.0, dot = 0.0;
    for (int64_t j = 0; j < n; ++j) {
        double xv = (double)x[j];
        ss += xv * xv;
        dot += ((double)dy[j] * (double)w[j]) * xv;
    }
    *ss_out = ss;
    *dot_out = dot;
#endif
}

/* Fused sum((x - mean)^2), sum(g), and sum(g * (x - mean)) in f64 for LayerNorm dx. */
static inline void rt_cfo_ln_bwd_stats_f32(const float *x, const float *dy, const float *w,
                                           int64_t n, double mean,
                                           double *var_sum_out, double *sg_out, double *sgdx_out) {
#if defined(__AVX512F__)
    __m512d v0 = _mm512_setzero_pd(), v1 = _mm512_setzero_pd();
    __m512d g0 = _mm512_setzero_pd(), g1 = _mm512_setzero_pd();
    __m512d gx0 = _mm512_setzero_pd(), gx1 = _mm512_setzero_pd();
    __m512d vm = _mm512_set1_pd(mean);
    for (int64_t j = 0; j < n; j += 16) {
        __mmask16 m = rt_cfo_m16(n - j);
        __mmask8 mlo = (__mmask8)(m & 0xFF), mhi = (__mmask8)(m >> 8);
        __m512 vx = _mm512_maskz_loadu_ps(m, x + j);
        __m512 vd = _mm512_maskz_loadu_ps(m, dy + j);
        __m512d dlo = _mm512_maskz_sub_pd(mlo, rt_cfo_lo_pd(vx), vm);
        __m512d dhi = _mm512_maskz_sub_pd(mhi, rt_cfo_hi_pd(vx), vm);
        __m512d glo = rt_cfo_lo_pd(vd), ghi = rt_cfo_hi_pd(vd);
        if (w) {
            __m512 vw = _mm512_maskz_loadu_ps(m, w + j);
            glo = _mm512_mul_pd(glo, rt_cfo_lo_pd(vw));
            ghi = _mm512_mul_pd(ghi, rt_cfo_hi_pd(vw));
        }
        v0 = _mm512_fmadd_pd(dlo, dlo, v0);
        v1 = _mm512_fmadd_pd(dhi, dhi, v1);
        g0 = _mm512_add_pd(g0, glo);
        g1 = _mm512_add_pd(g1, ghi);
        gx0 = _mm512_fmadd_pd(glo, dlo, gx0);
        gx1 = _mm512_fmadd_pd(ghi, dhi, gx1);
    }
    *var_sum_out = _mm512_reduce_add_pd(_mm512_add_pd(v0, v1));
    *sg_out = _mm512_reduce_add_pd(_mm512_add_pd(g0, g1));
    *sgdx_out = _mm512_reduce_add_pd(_mm512_add_pd(gx0, gx1));
#else
    double vs = 0.0, sg = 0.0, sgdx = 0.0;
    for (int64_t j = 0; j < n; ++j) {
        double d = (double)x[j] - mean;
        double g = w ? (double)dy[j] * (double)w[j] : (double)dy[j];
        vs += d * d;
        sg += g;
        sgdx += g * d;
    }
    *var_sum_out = vs;
    *sg_out = sg;
    *sgdx_out = sgdx;
#endif
}

static void rt_cfo_rms_bwd_dx_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        if (a->dt == DT_F32) {
            const float *dy = (const float *)a->y + r * C, *x = (const float *)a->x + r * C;
            const float *w = (const float *)a->w;
            float *dx = (float *)a->out + r * C;
            double ss = 0.0, dot = 0.0;
            rt_cfo_rms_bwd_stats_f32(x, dy, w, C, &ss, &dot);
            double inv = 1.0 / sqrt(ss / (double)C + a->eps);
            rt_cfo_rms_dx_row_f32(dx, dy, x, w, C, inv, inv * inv * (dot / (double)C));
        } else {
            const double *dy = (const double *)a->y + r * C, *x = (const double *)a->x + r * C;
            const double *w = (const double *)a->w;
            double *dx = (double *)a->out + r * C;
            double ss = 0.0, dot = 0.0;
            for (int64_t j = 0; j < C; ++j) {
                ss += x[j] * x[j];
                dot += (dy[j] * w[j]) * x[j];
            }
            double inv = 1.0 / sqrt(ss / (double)C + a->eps);
            double c = inv * inv * (dot / (double)C);
            for (int64_t j = 0; j < C; ++j) dx[j] = inv * (dy[j] * w[j] - x[j] * c);
        }
    }
}

/* One fixed row block of dW partial sums: part[blk * C + j] = sum_r dy * x * inv_r. */
static void rt_cfo_rms_bwd_dw_k(const RtCfoArgs *a, int tid, int64_t b0, int64_t b1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t blk = b0; blk < b1; ++blk) {
        double *acc = a->part + blk * C;
        for (int64_t j = 0; j < C; ++j) acc[j] = 0.0;
        int64_t r0 = blk * a->chunk, r1 = r0 + a->chunk;
        if (r1 > a->rows) r1 = a->rows;
        for (int64_t r = r0; r < r1; ++r) {
            if (a->dt == DT_F32) {
                const float *dy = (const float *)a->y + r * C, *x = (const float *)a->x + r * C;
                double inv = 1.0 / sqrt(rt_cfo_sumsq_f32(x, C) / (double)C + a->eps);
#if defined(__AVX512F__)
                __m512d vi = _mm512_set1_pd(inv);
                for (int64_t j = 0; j < C; j += 16) {
                    __mmask16 k = rt_cfo_m16(C - j);
                    __m512 vd = _mm512_maskz_loadu_ps(k, dy + j), vx = _mm512_maskz_loadu_ps(k, x + j);
                    __mmask8 klo = (__mmask8)(k & 0xFF), khi = (__mmask8)(k >> 8);
                    __m512d plo = _mm512_mul_pd(_mm512_mul_pd(rt_cfo_lo_pd(vd), rt_cfo_lo_pd(vx)), vi);
                    __m512d phi = _mm512_mul_pd(_mm512_mul_pd(rt_cfo_hi_pd(vd), rt_cfo_hi_pd(vx)), vi);
                    _mm512_mask_storeu_pd(acc + j, klo, _mm512_add_pd(_mm512_maskz_loadu_pd(klo, acc + j), plo));
                    /* Form acc + j + 8 only when it stays inside the C-element row. */
                    if (C - j > 8)
                        _mm512_mask_storeu_pd(acc + j + 8, khi,
                                              _mm512_add_pd(_mm512_maskz_loadu_pd(khi, acc + j + 8), phi));
                }
#else
                for (int64_t j = 0; j < C; ++j) acc[j] += ((double)dy[j] * (double)x[j]) * inv;
#endif
            } else {
                const double *dy = (const double *)a->y + r * C, *x = (const double *)a->x + r * C;
                double ss = 0.0;
                for (int64_t j = 0; j < C; ++j) ss += x[j] * x[j];
                double inv = 1.0 / sqrt(ss / (double)C + a->eps);
                for (int64_t j = 0; j < C; ++j) acc[j] += (dy[j] * x[j]) * inv;
            }
        }
    }
}

static void rt_cfo_ln_fwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        if (a->dt == DT_F32) {
            const float *x = (const float *)a->x + r * C;
            const float *w = (const float *)a->w, *b = (const float *)a->b;
            float *y = (float *)a->out + r * C;
            double mean = rt_cfo_sum_f32(x, C) / (double)C;
            double var = rt_cfo_csumsq_f32(x, C, mean) / (double)C;
            rt_cfo_affine_f32(y, x, C, mean, 1.0 / sqrt(var + a->eps), w, b);
        } else {
            const double *x = (const double *)a->x + r * C;
            const double *w = (const double *)a->w, *b = (const double *)a->b;
            double *y = (double *)a->out + r * C;
            double s = 0.0, v2 = 0.0;
            for (int64_t j = 0; j < C; ++j) s += x[j];
            double mean = s / (double)C;
            for (int64_t j = 0; j < C; ++j) v2 += (x[j] - mean) * (x[j] - mean);
            double rs = 1.0 / sqrt(v2 / (double)C + a->eps);
            for (int64_t j = 0; j < C; ++j) {
                double v = (x[j] - mean) * rs;
                if (w) v = v * w[j];
                if (b) v = v + b[j];
                y[j] = v;
            }
        }
    }
}

/* dx = rstd * (g - mean(g) - xhat * mean(g * xhat)) with g = dy * w (or dy). */
static void rt_cfo_ln_bwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        if (a->dt == DT_F32) {
            const float *dy = (const float *)a->y + r * C, *x = (const float *)a->x + r * C;
            const float *w = (const float *)a->w;
            float *dx = (float *)a->out + r * C;
            double mean = rt_cfo_sum_f32(x, C) / (double)C;
            double var_sum = 0.0, sg = 0.0, sgdx = 0.0;
            rt_cfo_ln_bwd_stats_f32(x, dy, w, C, mean, &var_sum, &sg, &sgdx);
            double rstd = 1.0 / sqrt(var_sum / (double)C + a->eps);
            rt_cfo_ln_dx_row_f32(dx, dy, x, w, C, mean, rstd, sg / (double)C, (sgdx * rstd) / (double)C);
        } else {
            const double *dy = (const double *)a->y + r * C, *x = (const double *)a->x + r * C;
            const double *w = (const double *)a->w;
            double *dx = (double *)a->out + r * C;
            double s = 0.0, v2 = 0.0;
            for (int64_t j = 0; j < C; ++j) s += x[j];
            double mean = s / (double)C;
            for (int64_t j = 0; j < C; ++j) v2 += (x[j] - mean) * (x[j] - mean);
            double rstd = 1.0 / sqrt(v2 / (double)C + a->eps);
            double sg = 0.0, sgx = 0.0;
            for (int64_t j = 0; j < C; ++j) {
                double g = w ? dy[j] * w[j] : dy[j];
                sg += g;
                sgx += g * ((x[j] - mean) * rstd);
            }
            double a1 = sg / (double)C, a2 = sgx / (double)C;
            for (int64_t j = 0; j < C; ++j) {
                double g = w ? dy[j] * w[j] : dy[j];
                dx[j] = rstd * ((g - a1) - ((x[j] - mean) * rstd) * a2);
            }
        }
    }
}

static void rt_cfo_softmax_fwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        bool nn = false;
        if (a->dt == DT_F32) {
            const float *x = (const float *)a->x + r * C;
            float *y = (float *)a->out + r * C;
            float m = rt_cfo_rowmax_f32(x, C, &nn);
            if (nn || isinf(m)) { rt_cfo_fill_f32(y, C, (float)NAN); continue; }
            double s = rt_cfo_exp_sub_f32(x, y, C, m);
            rt_cfo_scale_f32(y, (float)(1.0 / s), C);
        } else {
            const double *x = (const double *)a->x + r * C;
            double *y = (double *)a->out + r * C;
            double m = rt_cfo_rowmax_f64(x, C, &nn);
            if (nn || isinf(m)) { rt_cfo_fill_f64(y, C, (double)NAN); continue; }
            double s = rt_cfo_exp_sub_f64(x, y, C, m);
            for (int64_t j = 0; j < C; ++j) y[j] = y[j] / s;
        }
    }
}

static void rt_cfo_softmax_bwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t C = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        if (a->dt == DT_F32) {
            const float *dy = (const float *)a->y + r * C, *yv = (const float *)a->x + r * C;
            float *dx = (float *)a->out + r * C;
            float dot = (float)rt_cfo_ddot_f32(dy, yv, C);
#if defined(__AVX512F__)
            __m512 vd = _mm512_set1_ps(dot);
            for (int64_t j = 0; j < C; j += 16) {
                __mmask16 k = rt_cfo_m16(C - j);
                __m512 t = _mm512_sub_ps(_mm512_maskz_loadu_ps(k, dy + j), vd);
                _mm512_mask_storeu_ps(dx + j, k, _mm512_mul_ps(_mm512_maskz_loadu_ps(k, yv + j), t));
            }
#else
            for (int64_t j = 0; j < C; ++j) dx[j] = yv[j] * (dy[j] - dot);
#endif
        } else {
            const double *dy = (const double *)a->y + r * C, *yv = (const double *)a->x + r * C;
            double *dx = (double *)a->out + r * C;
            double dot = 0.0;
            for (int64_t j = 0; j < C; ++j) dot += dy[j] * yv[j];
            for (int64_t j = 0; j < C; ++j) dx[j] = yv[j] * (dy[j] - dot);
        }
    }
}

/* -------------------------------------------------------------------------
 * Elementwise kernels: GELU-tanh, SwiGLU, AdamW
 * ------------------------------------------------------------------------- */

static void rt_cfo_gelu_k(const RtCfoArgs *a, int tid, int64_t i0, int64_t i1) {
    (void)tid;
    if (a->dt == DT_F32) {
        const float *x = (const float *)a->x;
        float *y = (float *)a->out;
#if defined(__AVX512F__)
        const __m512 c0 = _mm512_set1_ps(0.7978845608028654f), c1 = _mm512_set1_ps(0.044715f);
        const __m512 m2 = _mm512_set1_ps(-2.0f), one = _mm512_set1_ps(1.0f), zero = _mm512_setzero_ps();
        const __m512 hi = _mm512_set1_ps(87.0f), lo = _mm512_set1_ps(-87.0f);
        for (int64_t i = i0; i < i1; i += 16) {
            bool full = (i + 16 <= i1);
            __mmask16 k = full ? (__mmask16)0xFFFF : rt_cfo_m16(i1 - i);
            __m512 v = full ? _mm512_loadu_ps(x + i) : _mm512_maskz_loadu_ps(k, x + i);
            __mmask16 bad = rt_avx512_out_of_range(v, 10.0f);
            __m512 vc = __builtin_expect(bad == 0, 1) ? v : _mm512_mask_mov_ps(v, bad, zero);
            __m512 x3 = _mm512_mul_ps(_mm512_mul_ps(vc, vc), vc);
            __m512 z = _mm512_mul_ps(c0, _mm512_add_ps(vc, _mm512_mul_ps(c1, x3)));
            __m512 t = _mm512_mul_ps(m2, z);
            __mmask16 big = _mm512_cmp_ps_mask(t, hi, _CMP_GT_OQ);
            __mmask16 small = _mm512_cmp_ps_mask(t, lo, _CMP_LT_OQ);
            __m512 tc = _mm512_min_ps(hi, _mm512_max_ps(lo, t));
            /* x * sigmoid(2z) == 0.5 * x * (1 + tanh(z)) without the 1 + tanh cancellation. */
            __m512 r = _mm512_div_ps(vc, _mm512_add_ps(one, rt_avx512_exp_ps(tc)));
            r = _mm512_mask_mov_ps(r, big, _mm512_mul_ps(vc, zero));
            r = _mm512_mask_mov_ps(r, small, vc);
            if (__builtin_expect(bad != 0, 0)) r = rt_avx512_fix_lanes_ps(r, v, bad, rt_cfo_gelu_edge_f32);
            if (full) _mm512_storeu_ps(y + i, r);
            else _mm512_mask_storeu_ps(y + i, k, r);
        }
#else
        for (int64_t i = i0; i < i1; ++i) {
            if (rt_f32_abs_bits(x[i]) > 0x7f800000u) y[i] = x[i];
            else y[i] = (float)rt_cfo_gelu_tanh_d((double)x[i]);
        }
#endif
    } else {
        const double *x = (const double *)a->x;
        double *y = (double *)a->out;
        for (int64_t i = i0; i < i1; ++i) y[i] = rt_cfo_gelu_tanh_d(x[i]);
    }
}

/* mode 0: silu(gate) * up; 1: dout * up * dsilu(gate); 2: dout * silu(gate). */
static void rt_cfo_swiglu_k(const RtCfoArgs *a, int tid, int64_t i0, int64_t i1) {
    (void)tid;
    int mode = (int)a->B;
    if (a->dt == DT_F32) {
        const float *g = (const float *)a->x, *u = (const float *)a->w, *d = (const float *)a->y;
        float *o = (float *)a->out;
#if defined(__AVX512F__)
        const __m512 one = _mm512_set1_ps(1.0f), zero = _mm512_setzero_ps();
        const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
        const __m512i v87_i = _mm512_set1_epi32(0x42ae0000);
        const __m512i vzero_i = _mm512_setzero_si512();
        for (int64_t i = i0; i < i1; i += 16) {
            bool full = (i + 16 <= i1);
            __mmask16 k = full ? (__mmask16)0xFFFF : rt_cfo_m16(i1 - i);
            __m512 vg = full ? _mm512_loadu_ps(g + i) : _mm512_maskz_loadu_ps(k, g + i);
            __m512i abits = _mm512_and_si512(_mm512_castps_si512(vg), vabs_mask);
            __mmask16 bad = _mm512_cmpgt_epi32_mask(abits, v87_i);
            __m512 vgc, ax;
            if (__builtin_expect(bad == 0, 1)) {
                vgc = vg;
                ax = _mm512_castsi512_ps(abits);
            } else {
                vgc = _mm512_mask_mov_ps(vg, bad, zero);
                ax = _mm512_castsi512_ps(_mm512_maskz_mov_epi32((__mmask16)~bad, abits));
            }
            /* Every lane of ax is in [0, 87], so -ax is in [-87, 0]: exp cannot overflow or trap. */
            __m512 e = rt_avx512_exp_ps(_mm512_sub_ps(zero, ax));
            __m512 inv = _mm512_div_ps(one, _mm512_add_ps(one, e));
            __mmask16 neg = _mm512_cmplt_epi32_mask(_mm512_castps_si512(vgc), vzero_i);
            __m512 s = _mm512_mask_mov_ps(inv, neg, _mm512_mul_ps(e, inv));
            __mmask16 in_m = k & (__mmask16)~bad;
            __m512 r;
            if (mode == 1) {
                __m512 ds = _mm512_mul_ps(s, _mm512_add_ps(one, _mm512_mul_ps(vgc, _mm512_sub_ps(one, s))));
                __m512 du = (full && bad == 0)
                    ? _mm512_mul_ps(_mm512_loadu_ps(d + i), _mm512_loadu_ps(u + i))
                    : _mm512_mul_ps(_mm512_maskz_loadu_ps(in_m, d + i), _mm512_maskz_loadu_ps(in_m, u + i));
                r = _mm512_mul_ps(du, ds);
            } else {
                __m512 si = _mm512_mul_ps(vgc, s);
                const float *optr = mode == 0 ? u + i : d + i;
                __m512 other = (full && bad == 0) ? _mm512_loadu_ps(optr) : _mm512_maskz_loadu_ps(in_m, optr);
                r = mode == 0 ? _mm512_mul_ps(si, other) : _mm512_mul_ps(other, si);
            }
            /* Lanes outside |g| <= 87 (including +-Inf and NaN) take the bit-guarded portable formula
             * so huge/nonfinite gates never trigger Inf*0 / NaN traps and AVX-512 matches scalar. */
            if (__builtin_expect(bad != 0, 0)) {
                float lane[16];
                _mm512_storeu_ps(lane, r);
                for (int j = 0; j < 16; ++j)
                    if ((bad >> j) & 1u) lane[j] = rt_cfo_swiglu1_f32(mode, g, u, d, i + j);
                r = _mm512_loadu_ps(lane);
            }
            if (full) _mm512_storeu_ps(o + i, r);
            else _mm512_mask_storeu_ps(o + i, k, r);
        }
#else
        for (int64_t i = i0; i < i1; ++i) o[i] = rt_cfo_swiglu1_f32(mode, g, u, d, i);
#endif
    } else {
        const double *g = (const double *)a->x, *u = (const double *)a->w, *d = (const double *)a->y;
        double *o = (double *)a->out;
        for (int64_t i = i0; i < i1; ++i) {
            if (rt_f64_abs_bits(g[i]) > UINT64_C(0x7ff0000000000000)) o[i] = g[i];
            else if (mode == 0) o[i] = rt_cfo_silu_d(g[i]) * u[i];
            else if (mode == 1) o[i] = (d[i] * u[i]) * rt_cfo_dsilu_d(g[i]);
            else o[i] = d[i] * rt_cfo_silu_d(g[i]);
        }
    }
}

/* AdamW moments. B == 0: m (beta f0); B == 1: v (beta f0). f1 = clip coef, f2 = has_clip. */
static void rt_cfo_adam_mv_k(const RtCfoArgs *a, int tid, int64_t i0, int64_t i1) {
    (void)tid;
    bool second = a->B != 0, clip = a->f2 != 0.0;
    double beta = a->f0, coef = a->f1;
    if (a->dt == DT_F32) {
        const float *mv = (const float *)a->x, *g = (const float *)a->y;
        float *o = (float *)a->out;
        float bf = (float)beta, obf = (float)(1.0 - beta);
#if defined(__AVX512F__)
        __m512 vb = _mm512_set1_ps(bf), vob = _mm512_set1_ps(obf);
        __m512d vc = _mm512_set1_pd(coef);
        for (int64_t i = i0; i < i1; i += 16) {
            __mmask16 k = rt_cfo_m16(i1 - i);
            __m512 ge = _mm512_maskz_loadu_ps(k, g + i);
            if (clip) ge = rt_cfo_join_ps(_mm512_mul_pd(rt_cfo_lo_pd(ge), vc), _mm512_mul_pd(rt_cfo_hi_pd(ge), vc));
            __m512 t = second ? _mm512_mul_ps(_mm512_mul_ps(vob, ge), ge) : _mm512_mul_ps(vob, ge);
            __m512 r = _mm512_add_ps(_mm512_mul_ps(vb, _mm512_maskz_loadu_ps(k, mv + i)), t);
            _mm512_mask_storeu_ps(o + i, k, r);
        }
#else
        for (int64_t i = i0; i < i1; ++i) {
            float ge = clip ? (float)((double)g[i] * coef) : g[i];
            float t = second ? (obf * ge) * ge : obf * ge;
            o[i] = bf * mv[i] + t;
        }
#endif
    } else {
        const double *mv = (const double *)a->x, *g = (const double *)a->y;
        double *o = (double *)a->out;
        double ob = 1.0 - beta;
        for (int64_t i = i0; i < i1; ++i) {
            double ge = clip ? g[i] * coef : g[i];
            double t = second ? (ob * ge) * ge : ob * ge;
            o[i] = beta * mv[i] + t;
        }
    }
}

/* p * decay - lr * ((m / bc1) / (sqrt(v) / sqrt(bc2) + eps)); f0..f4 = lr bc1 bc2 eps decay. */
static void rt_cfo_adam_p_k(const RtCfoArgs *a, int tid, int64_t i0, int64_t i1) {
    (void)tid;
    if (a->dt == DT_F32) {
        const float *p = (const float *)a->x, *m = (const float *)a->y, *v = (const float *)a->z;
        float *o = (float *)a->out;
        float lr = (float)a->f0, bc1 = (float)a->f1, sb2 = sqrtf((float)a->f2);
        float eps = (float)a->f3, dec = (float)a->f4;
#if defined(__AVX512F__)
        __m512 vlr = _mm512_set1_ps(lr), vb1 = _mm512_set1_ps(bc1), vsb2 = _mm512_set1_ps(sb2);
        __m512 veps = _mm512_set1_ps(eps), vdec = _mm512_set1_ps(dec);
        for (int64_t i = i0; i < i1; i += 16) {
            __mmask16 k = rt_cfo_m16(i1 - i);
            __m512 mh = _mm512_div_ps(_mm512_maskz_loadu_ps(k, m + i), vb1);
            __m512 den = _mm512_add_ps(_mm512_div_ps(_mm512_sqrt_ps(_mm512_maskz_loadu_ps(k, v + i)), vsb2), veps);
            __m512 delta = _mm512_mul_ps(vlr, _mm512_div_ps(mh, den));
            __m512 r = _mm512_sub_ps(_mm512_mul_ps(_mm512_maskz_loadu_ps(k, p + i), vdec), delta);
            _mm512_mask_storeu_ps(o + i, k, r);
        }
#else
        for (int64_t i = i0; i < i1; ++i) {
            float mh = m[i] / bc1;
            float den = sqrtf(v[i]) / sb2 + eps;
            o[i] = p[i] * dec - lr * (mh / den);
        }
#endif
    } else {
        const double *p = (const double *)a->x, *m = (const double *)a->y, *v = (const double *)a->z;
        double *o = (double *)a->out;
        double sb2 = sqrt(a->f2);
        for (int64_t i = i0; i < i1; ++i) {
            double mh = m[i] / a->f1;
            double den = sqrt(v[i]) / sb2 + a->f3;
            o[i] = p[i] * a->f4 - a->f0 * (mh / den);
        }
    }
}

/* Chunked sum of squares: part[c] = sum over chunk c in f64. */
static void rt_cfo_sumsq_k(const RtCfoArgs *a, int tid, int64_t c0, int64_t c1) {
    (void)tid;
    for (int64_t c = c0; c < c1; ++c) {
        int64_t i0 = c * a->chunk, i1 = i0 + a->chunk;
        if (i1 > a->rows) i1 = a->rows;
        if (a->dt == DT_F32) {
            a->part[c] = rt_cfo_sumsq_f32((const float *)a->x + i0, i1 - i0);
        } else {
            const double *x = (const double *)a->x;
            double s = 0.0;
#if defined(__AVX512F__)
            __m512d acc = _mm512_setzero_pd();
            for (int64_t i = i0; i < i1; i += 8) {
                int64_t rem = i1 - i;
                __mmask8 k = rem >= 8 ? (__mmask8)0xFF : (__mmask8)((1u << rem) - 1u);
                __m512d v = _mm512_maskz_loadu_pd(k, x + i);
                acc = _mm512_fmadd_pd(v, v, acc);
            }
            s = _mm512_reduce_add_pd(acc);
#else
            for (int64_t i = i0; i < i1; ++i) s += x[i] * x[i];
#endif
            a->part[c] = s;
        }
    }
}

/* Adds bias b (N,) to every row of out (M, N). */
static void rt_cfo_bias_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t N = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        if (a->dt == DT_F32) {
            float *o = (float *)a->out + r * N;
            const float *b = (const float *)a->b;
#if defined(__AVX512F__)
            for (int64_t j = 0; j < N; j += 16) {
                __mmask16 k = rt_cfo_m16(N - j);
                _mm512_mask_storeu_ps(o + j, k, _mm512_add_ps(_mm512_maskz_loadu_ps(k, o + j),
                                                              _mm512_maskz_loadu_ps(k, b + j)));
            }
#else
            for (int64_t j = 0; j < N; ++j) o[j] += b[j];
#endif
        } else {
            double *o = (double *)a->out + r * N;
            const double *b = (const double *)a->b;
            for (int64_t j = 0; j < N; ++j) o[j] += b[j];
        }
    }
}

/* -------------------------------------------------------------------------
 * RoPE (NeoX half split)
 * ------------------------------------------------------------------------- */

/* Rotates rows r in [r0, r1) of (B*H*S, D); bwd applies the inverse rotation. */
static void rt_cfo_rope_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t D = a->D, half = a->half, S = a->S;
    bool bwd = a->bwd != 0;
    for (int64_t r = r0; r < r1; ++r) {
        int64_t s = r % S;
        if (a->dt == DT_F32 && !a->phase64) {
            const float *x = (const float *)a->x + r * D;
            float *y = (float *)a->out + r * D;
            const float *c = (const float *)a->ct + s * half, *sn = (const float *)a->stab + s * half;
#if defined(__AVX512F__)
            for (int64_t k = 0; k < half; k += 16) {
                __mmask16 m = rt_cfo_m16(half - k);
                __m512 x1 = _mm512_maskz_loadu_ps(m, x + k), x2 = _mm512_maskz_loadu_ps(m, x + half + k);
                __m512 vc = _mm512_maskz_loadu_ps(m, c + k), vs = _mm512_maskz_loadu_ps(m, sn + k);
                __m512 y1, y2;
                if (!bwd) {
                    y1 = _mm512_sub_ps(_mm512_mul_ps(x1, vc), _mm512_mul_ps(x2, vs));
                    y2 = _mm512_add_ps(_mm512_mul_ps(x1, vs), _mm512_mul_ps(x2, vc));
                } else {
                    y1 = _mm512_add_ps(_mm512_mul_ps(x1, vc), _mm512_mul_ps(x2, vs));
                    y2 = _mm512_sub_ps(_mm512_mul_ps(x2, vc), _mm512_mul_ps(x1, vs));
                }
                _mm512_mask_storeu_ps(y + k, m, y1);
                _mm512_mask_storeu_ps(y + half + k, m, y2);
            }
#else
            for (int64_t k = 0; k < half; ++k) {
                float x1 = x[k], x2 = x[half + k];
                if (!bwd) {
                    y[k] = x1 * c[k] - x2 * sn[k];
                    y[half + k] = x1 * sn[k] + x2 * c[k];
                } else {
                    y[k] = x1 * c[k] + x2 * sn[k];
                    y[half + k] = x2 * c[k] - x1 * sn[k];
                }
            }
#endif
        } else {
            const double *c = (const double *)a->ct + s * half, *sn = (const double *)a->stab + s * half;
            for (int64_t k = 0; k < half; ++k) {
                double x1, x2, y1, y2;
                if (a->dt == DT_F32) {
                    x1 = ((const float *)a->x)[r * D + k];
                    x2 = ((const float *)a->x)[r * D + half + k];
                } else {
                    x1 = ((const double *)a->x)[r * D + k];
                    x2 = ((const double *)a->x)[r * D + half + k];
                }
                if (!bwd) {
                    y1 = x1 * c[k] - x2 * sn[k];
                    y2 = x1 * sn[k] + x2 * c[k];
                } else {
                    y1 = x1 * c[k] + x2 * sn[k];
                    y2 = x2 * c[k] - x1 * sn[k];
                }
                if (a->dt == DT_F32) {
                    ((float *)a->out)[r * D + k] = (float)y1;
                    ((float *)a->out)[r * D + half + k] = (float)y2;
                } else {
                    ((double *)a->out)[r * D + k] = y1;
                    ((double *)a->out)[r * D + half + k] = y2;
                }
            }
        }
    }
}

/* -------------------------------------------------------------------------
 * Scaled dot-product attention (exact row softmax, causal offset Sk - Sq)
 * ------------------------------------------------------------------------- */

/* Number of visible keys for query row i. */
static inline int64_t rt_cfo_sdpa_jn(const RtCfoArgs *a, int64_t i) {
    if (!a->causal) return a->Sk;
    int64_t jn = i + (a->Sk - a->Sq) + 1;
    if (jn < 0) jn = 0;
    if (jn > a->Sk) jn = a->Sk;
    return jn;
}

/* First query row that sees key j. */
static inline int64_t rt_cfo_sdpa_imin(const RtCfoArgs *a, int64_t j) {
    if (!a->causal) return 0;
    int64_t i = j - (a->Sk - a->Sq);
    return i < 0 ? 0 : i;
}

#if defined(__AVX512F__)
/* Scaled scores of keys K[0..nk) (nk <= 16, rows of D floats) in lanes 0..nk-1, +0 beyond:
 * each key's dot lanes are exactly rt_cfo_fdot_lanes_f32's, reduced by rt_cfo_hsum16_ps. The
 * scale multiply is masked to the nk keys, so the empty lanes never evaluate 0 * scale (an
 * infinite scale would raise FE_INVALID there, which no per-key score computes). */
static inline __m512 rt_cfo_sdpa_score16_f32(const float *q, const float *K, int64_t D, int64_t nk,
                                             __m512 vsc) {
    __m512 v[16];
    const __m512 z = _mm512_setzero_ps();
    if (D <= 16) {
        /* One masked FMA chain: the same lanes rt_cfo_fdot_lanes_f32 forms for n <= 16. */
        __mmask16 m = rt_cfo_m16(D);
        __m512 qv = _mm512_maskz_loadu_ps(m, q);
        for (int u = 0; u < 16; ++u) {
            int64_t t = 4 * (u & 3) + (u >> 2);
            v[u] = t < nk ? _mm512_add_ps(_mm512_fmadd_ps(qv, _mm512_maskz_loadu_ps(m, K + t * D), z), z) : z;
        }
    } else {
        for (int u = 0; u < 16; ++u) {
            int64_t t = 4 * (u & 3) + (u >> 2);
            v[u] = t < nk ? rt_cfo_fdot_lanes_f32(q, K + t * D, D) : z;
        }
    }
    return _mm512_maskz_mul_ps(rt_cfo_m16(nk), rt_cfo_hsum16_ps(v), vsc);
}
#endif

/* Fills p[0..jn) with the normalized probabilities exp(score - m) * (1/sum) and returns 1/sum,
 * or NaN when the row is nonfinite. Normalizing before touching V keeps sum_j p_j v_j finite
 * whenever the values are (e.g. two equal 3e38 values average to 3e38, not Inf). p must have
 * room for jn rounded up to 16 floats: AVX-512 scores 16 keys per block (each score equals
 * rt_cfo_fdot_f32 * scale bit for bit) and keeps rows of up to 64 keys in registers through
 * the max, exp and normalization, with the same per-chunk operations as the helpers below. */
static inline double rt_cfo_sdpa_probs_f32(const RtCfoArgs *a, const float *q, const float *K,
                                           int64_t jn, float *p, float *m_out) {
    int64_t D = a->D;
    float sc = (float)a->f0;
#if defined(__AVX512F__)
    const __m512 vsc = _mm512_set1_ps(sc), ninf = _mm512_set1_ps(-INFINITY);
    if (jn <= 64) {
        __m512 s[4];
        int nb = (int)((jn + 15) / 16);
        __m512 vm = ninf;
        const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
        const __m512i vinf_i = _mm512_set1_epi32(0x7f800000);
        for (int b = 0; b < nb; ++b) {
            int64_t nk = jn - 16 * b < 16 ? jn - 16 * b : 16;
            s[b] = rt_cfo_sdpa_score16_f32(q, K + 16 * b * D, D, nk, vsc);
            __m512 v = _mm512_mask_mov_ps(ninf, rt_cfo_m16(nk), s[b]);
            __m512i abits = _mm512_and_si512(_mm512_castps_si512(v), vabs_mask);
            if (__builtin_expect(_mm512_cmpgt_epi32_mask(abits, vinf_i) != 0, 0)) {
                *m_out = (float)NAN;
                return (double)NAN;
            }
            vm = _mm512_max_ps(vm, v);
        }
        float m = _mm512_reduce_max_ps(vm);
        *m_out = m;
        if (isinf(m)) return (double)NAN;
        __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
        __m512 vmb = _mm512_set1_ps(m);
        for (int b = 0; b < nb; ++b) {
            __mmask16 k = rt_cfo_m16(jn - 16 * b);
            /* Masked-off lanes take m (exp(0), zeroed after): exp(0 - m) can raise FP exceptions. */
            __m512 ev = _mm512_maskz_mov_ps(k, rt_cfo_exp_neg_nonnan_ps(_mm512_sub_ps(_mm512_mask_mov_ps(vmb, k, s[b]), vmb)));
            s[b] = ev;
            a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(ev));
            a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(ev));
        }
        double inv = 1.0 / _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
        __m512 vinv = _mm512_set1_ps((float)inv);
        for (int b = 0; b < nb; ++b) _mm512_storeu_ps(p + 16 * b, _mm512_mul_ps(s[b], vinv));
        return inv;
    }
    /* Unmasked block stores (p is padded) let the passes below forward from them. */
    for (int64_t j0 = 0; j0 < jn; j0 += 16)
        _mm512_storeu_ps(p + j0, rt_cfo_sdpa_score16_f32(q, K + j0 * D, D, jn - j0 < 16 ? jn - j0 : 16, vsc));
#else
    for (int64_t j = 0; j < jn; ++j) p[j] = rt_cfo_fdot_f32(q, K + j * D, D) * sc;
#endif
    bool nn = false;
    float m = rt_cfo_rowmax_f32(p, jn, &nn);
    *m_out = m;
    if (nn || isinf(m)) return (double)NAN;
    double inv = 1.0 / rt_cfo_exp_sub_f32(p, p, jn, m);
    rt_cfo_scale_f32(p, (float)inv, jn);
    return inv;
}

/* Computes (m, 1/sum) for one f32 query row without storing/scaling the discarded P vector
 * when jn <= 64; matches rt_cfo_sdpa_probs_f32 bit for bit. */
static inline double rt_cfo_sdpa_minv_f32(const RtCfoArgs *a, const float *q, const float *K,
                                          int64_t jn, float *p, float *m_out) {
#if defined(__AVX512F__)
    if (jn <= 64) {
        int64_t D = a->D;
        const __m512 vsc = _mm512_set1_ps((float)a->f0), ninf = _mm512_set1_ps(-INFINITY);
        __m512 s[4];
        int nb = (int)((jn + 15) / 16);
        __m512 vm = ninf;
        const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
        const __m512i vinf_i = _mm512_set1_epi32(0x7f800000);
        for (int b = 0; b < nb; ++b) {
            int64_t nk = jn - 16 * b < 16 ? jn - 16 * b : 16;
            s[b] = rt_cfo_sdpa_score16_f32(q, K + 16 * b * D, D, nk, vsc);
            __m512 v = _mm512_mask_mov_ps(ninf, rt_cfo_m16(nk), s[b]);
            __m512i abits = _mm512_and_si512(_mm512_castps_si512(v), vabs_mask);
            if (__builtin_expect(_mm512_cmpgt_epi32_mask(abits, vinf_i) != 0, 0)) {
                *m_out = (float)NAN;
                return (double)NAN;
            }
            vm = _mm512_max_ps(vm, v);
        }
        float m = _mm512_reduce_max_ps(vm);
        *m_out = m;
        if (isinf(m)) return (double)NAN;
        __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
        __m512 vmb = _mm512_set1_ps(m);
        for (int b = 0; b < nb; ++b) {
            __mmask16 k = rt_cfo_m16(jn - 16 * b);
            __m512 ev = _mm512_maskz_mov_ps(k, rt_cfo_exp_neg_nonnan_ps(_mm512_sub_ps(_mm512_mask_mov_ps(vmb, k, s[b]), vmb)));
            a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(ev));
            a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(ev));
        }
        return 1.0 / _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
    }
#endif
    return rt_cfo_sdpa_probs_f32(a, q, K, jn, p, m_out);
}

static inline double rt_cfo_sdpa_probs_f64(const RtCfoArgs *a, const double *q, const double *K,
                                           int64_t jn, double *p, double *m_out) {
    int64_t D = a->D;
    for (int64_t j = 0; j < jn; ++j) {
        double s = 0.0;
        const double *k = K + j * D;
        for (int64_t d = 0; d < D; ++d) s += q[d] * k[d];
        p[j] = s * a->f0;
    }
    bool nn = false;
    double m = rt_cfo_rowmax_f64(p, jn, &nn);
    *m_out = m;
    if (nn || isinf(m)) return (double)NAN;
    double inv = 1.0 / rt_cfo_exp_sub_f64(p, p, jn, m);
    for (int64_t j = 0; j < jn; ++j) p[j] = p[j] * inv;
    return inv;
}

/* Rare slow path for one output column whose fast sum left the finite range even though
 * every visible V value is finite (rounded p_j can sum to 1 + 1 ulp, so ten FLT_MAX values
 * overflow). Recomputes sum_j p_j (v_j - ref) + ref in f64 around ref = (vmin + vmax) / 2,
 * so no difference overflows, then clamps into [vmin, vmax] (a convex combination never
 * leaves it). Columns holding a genuine NaN/Inf keep the fast result. */
static double rt_cfo_sdpa_fix_col(const void *V, bool f32, const void *p, int64_t jn, int64_t D,
                                  int64_t d, double fast) {
    double vmin = INFINITY, vmax = -INFINITY;
    for (int64_t j = 0; j < jn; ++j) {
        double v = f32 ? (double)((const float *)V)[j * D + d] : ((const double *)V)[j * D + d];
        if (!isfinite(v)) return fast;
        if (v < vmin) vmin = v;
        if (v > vmax) vmax = v;
    }
    double ref = 0.5 * vmin + 0.5 * vmax, acc = 0.0;
    for (int64_t j = 0; j < jn; ++j) {
        double pj = f32 ? (double)((const float *)p)[j] : ((const double *)p)[j];
        double v = f32 ? (double)((const float *)V)[j * D + d] : ((const double *)V)[j * D + d];
        acc += pj * (v - ref);
    }
    double r = ref + acc;
    if (isnan(r)) r = ref;
    if (r < vmin) r = vmin;
    if (r > vmax) r = vmax;
    return r;
}

/* Per-thread SDPA scratch region (heap path): [0, acc_off) holds Sk probabilities (four f32
 * rows of Sk in the forward), then D accumulator slots of up to sizeof(long double) bytes each. */
static inline void *rt_cfo_tbuf(const RtCfoArgs *a, int tid, int64_t off) {
    return (void *)((char *)a->scratch + (size_t)tid * (size_t)a->spt + (size_t)off);
}

/* acc[d] += alpha * x[d] in f64 over f32 x (backward gradient rows). */
static inline void rt_cfo_daxpy_f32(double *acc, double alpha, const float *x, int64_t n) {
#if defined(__AVX512F__)
    __m512d va = _mm512_set1_pd(alpha);
    int64_t j = 0;
    for (; j + 16 <= n; j += 16) {
        __m512 v = _mm512_loadu_ps(x + j);
        _mm512_storeu_pd(acc + j, _mm512_fmadd_pd(va, rt_cfo_lo_pd(v), _mm512_loadu_pd(acc + j)));
        _mm512_storeu_pd(acc + j + 8, _mm512_fmadd_pd(va, rt_cfo_hi_pd(v), _mm512_loadu_pd(acc + j + 8)));
    }
    for (; j < n; ++j) acc[j] += alpha * (double)x[j];
#else
    for (int64_t j = 0; j < n; ++j) acc[j] += alpha * (double)x[j];
#endif
}

#if defined(__AVX512F__)
/* Stores one 16-wide output chunk (columns d0..) and repairs any nonfinite column, found by
 * its all-ones exponent bits (an integer test, so an Inf column raises no FP exception). */
static inline void rt_cfo_sdpa_pv_store(float *o, __m512 acc, __mmask16 m, const float *V,
                                        const float *p, int64_t jn, int64_t D, int64_t d0) {
    _mm512_mask_storeu_ps(o, m, acc);
    const __m512i ex = _mm512_set1_epi32(0x7f800000);
    __mmask16 bad = _mm512_mask_cmpeq_epi32_mask(m, _mm512_and_si512(_mm512_castps_si512(acc), ex), ex);
    while (__builtin_expect(bad != 0, 0)) {
        int l = __builtin_ctz((unsigned)bad);
        bad = (__mmask16)(bad & (bad - 1u));
        o[l] = (float)rt_cfo_sdpa_fix_col(V, true, p, jn, D, d0 + l, (double)o[l]);
    }
}

/* One key of a single-row pass into the first NW accumulators (vector c covers columns
 * d0 + 16c ..): pointers are formed only for vectors that hold at least one column. */
#define RT_CFO_PV1_LOOP(NW)                                                  \
    for (int64_t j = 0; j < jn; ++j) {                                       \
        const float *vr = vb + j * D;                                        \
        __m512 b = _mm512_set1_ps(p[j]);                                     \
        c0 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[0], vr), c0);       \
        if ((NW) >= 2) c1 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[1], vr + 16), c1); \
        if ((NW) >= 3) c2 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[2], vr + 32), c2); \
        if ((NW) >= 4) c3 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[3], vr + 48), c3); \
        if ((NW) >= 5) c4 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[4], vr + 64), c4); \
        if ((NW) >= 6) c5 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[5], vr + 80), c5); \
        if ((NW) >= 7) c6 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[6], vr + 96), c6); \
        if ((NW) >= 8) c7 = _mm512_fmadd_ps(b, _mm512_maskz_loadu_ps(mk[7], vr + 112), c7); \
    }

/* Single-row P @ V in 128-column passes of exactly ceil(w / 16) accumulators (up to eight
 * independent FMA chains), each output element the same ascending-j FMA chain from +0 as
 * rt_cfo_axpy_f32. */
static void rt_cfo_sdpa_pv1_f32(const float *p, int64_t jn, const float *V, int64_t D, float *o) {
    for (int64_t d0 = 0; d0 < D; d0 += 128) {
        int64_t w = D - d0;
        int nw = w >= 128 ? 8 : (int)((w + 15) / 16);
        __mmask16 mk[8];
        for (int c = 0; c < 8; ++c) mk[c] = c < nw ? rt_cfo_m16(w - 16 * c) : (__mmask16)0;
        const float *vb = V + d0;
        __m512 c0 = _mm512_setzero_ps(), c1 = c0, c2 = c0, c3 = c0, c4 = c0, c5 = c0, c6 = c0, c7 = c0;
        switch (nw) {
            case 1: RT_CFO_PV1_LOOP(1) break;
            case 2: RT_CFO_PV1_LOOP(2) break;
            case 3: RT_CFO_PV1_LOOP(3) break;
            case 4: RT_CFO_PV1_LOOP(4) break;
            case 5: RT_CFO_PV1_LOOP(5) break;
            case 6: RT_CFO_PV1_LOOP(6) break;
            case 7: RT_CFO_PV1_LOOP(7) break;
            default: RT_CFO_PV1_LOOP(8) break;
        }
        __m512 cs[8] = { c0, c1, c2, c3, c4, c5, c6, c7 };
        for (int c = 0; c < nw; ++c) rt_cfo_sdpa_pv_store(o + d0 + 16 * c, cs[c], mk[c], V, p, jn, D, d0 + 16 * c);
    }
}
#undef RT_CFO_PV1_LOOP

/* Row T's accumulators for vector slots 0..W-1 of the current key. */
#define RT_CFO_PV_ACC(T, W)                                                  \
    {                                                                        \
        __m512 b_ = _mm512_set1_ps(p[T][j]);                                 \
        c##T##0 = _mm512_fmadd_ps(b_, v0, c##T##0);                          \
        if ((W) >= 2) c##T##1 = _mm512_fmadd_ps(b_, v1, c##T##1);            \
        if ((W) >= 3) c##T##2 = _mm512_fmadd_ps(b_, v2, c##T##2);            \
        if ((W) >= 4) c##T##3 = _mm512_fmadd_ps(b_, v3, c##T##3);            \
    }
/* Keys [0, jmin) shared by all NV rows: each V vector is loaded once for every query row. */
#define RT_CFO_PV_JOINT(NV, W)                                               \
    for (int64_t j = 0; j < jmin; ++j) {                                     \
        const float *vr = vb + j * D;                                        \
        __m512 v0 = _mm512_maskz_loadu_ps(mk[0], vr);                        \
        __m512 v1 = (W) >= 2 ? _mm512_maskz_loadu_ps(mk[1], vr + 16) : v0;   \
        __m512 v2 = (W) >= 3 ? _mm512_maskz_loadu_ps(mk[2], vr + 32) : v0;   \
        __m512 v3 = (W) >= 4 ? _mm512_maskz_loadu_ps(mk[3], vr + 48) : v0;   \
        (void)v1; (void)v2; (void)v3;                                        \
        RT_CFO_PV_ACC(0, W)                                                  \
        RT_CFO_PV_ACC(1, W)                                                  \
        if ((NV) >= 3) RT_CFO_PV_ACC(2, W)                                   \
        if ((NV) >= 4) RT_CFO_PV_ACC(3, W)                                   \
    }
/* Row T's own keys [jmin, jn[T]), then its stores and the rare nonfinite-column repair. */
#define RT_CFO_PV_FINISH(T)                                                  \
    if ((T) < nv) {                                                          \
        for (int64_t j = jmin; j < jn[T]; ++j) {                             \
            const float *vr = vb + j * D;                                    \
            __m512 b_ = _mm512_set1_ps(p[T][j]);                             \
            c##T##0 = _mm512_fmadd_ps(b_, _mm512_maskz_loadu_ps(mk[0], vr), c##T##0); \
            if (mk[1]) c##T##1 = _mm512_fmadd_ps(b_, _mm512_maskz_loadu_ps(mk[1], vr + 16), c##T##1); \
            if (mk[2]) c##T##2 = _mm512_fmadd_ps(b_, _mm512_maskz_loadu_ps(mk[2], vr + 32), c##T##2); \
            if (mk[3]) c##T##3 = _mm512_fmadd_ps(b_, _mm512_maskz_loadu_ps(mk[3], vr + 48), c##T##3); \
        }                                                                    \
        rt_cfo_sdpa_pv_store(o[T] + d0, c##T##0, mk[0], V, p[T], jn[T], D, d0); \
        if (mk[1]) rt_cfo_sdpa_pv_store(o[T] + d0 + 16, c##T##1, mk[1], V, p[T], jn[T], D, d0 + 16); \
        if (mk[2]) rt_cfo_sdpa_pv_store(o[T] + d0 + 32, c##T##2, mk[2], V, p[T], jn[T], D, d0 + 32); \
        if (mk[3]) rt_cfo_sdpa_pv_store(o[T] + d0 + 48, c##T##3, mk[3], V, p[T], jn[T], D, d0 + 48); \
    }

/* P @ V for 2 <= nv <= 4 rows of one head in 64-column passes. Every output element is the
 * same ascending-j FMA chain from +0 as rt_cfo_axpy_f32; the rows share each V load, and a
 * row whose causal window is longer finishes its own keys afterwards. */
static void rt_cfo_sdpa_pvn_f32(int nv, float *const *p, const int64_t *jn, const float *V,
                                int64_t D, float *const *o) {
    int64_t jmin = jn[0];
    for (int t = 1; t < nv; ++t)
        if (jn[t] < jmin) jmin = jn[t];
    for (int64_t d0 = 0; d0 < D; d0 += 64) {
        int64_t w = D - d0;
        int nw = w >= 64 ? 4 : (int)((w + 15) / 16);
        __mmask16 mk[4];
        for (int c = 0; c < 4; ++c) mk[c] = w > 16 * c ? rt_cfo_m16(w - 16 * c) : (__mmask16)0;
        const float *vb = V + d0;
        __m512 c00 = _mm512_setzero_ps(), c01 = c00, c02 = c00, c03 = c00;
        __m512 c10 = c00, c11 = c00, c12 = c00, c13 = c00;
        __m512 c20 = c00, c21 = c00, c22 = c00, c23 = c00;
        __m512 c30 = c00, c31 = c00, c32 = c00, c33 = c00;
        switch ((nv - 2) * 4 + (nw - 1)) {
            case 0: RT_CFO_PV_JOINT(2, 1) break;
            case 1: RT_CFO_PV_JOINT(2, 2) break;
            case 2: RT_CFO_PV_JOINT(2, 3) break;
            case 3: RT_CFO_PV_JOINT(2, 4) break;
            case 4: RT_CFO_PV_JOINT(3, 1) break;
            case 5: RT_CFO_PV_JOINT(3, 2) break;
            case 6: RT_CFO_PV_JOINT(3, 3) break;
            case 7: RT_CFO_PV_JOINT(3, 4) break;
            case 8: RT_CFO_PV_JOINT(4, 1) break;
            case 9: RT_CFO_PV_JOINT(4, 2) break;
            case 10: RT_CFO_PV_JOINT(4, 3) break;
            default: RT_CFO_PV_JOINT(4, 4) break;
        }
        RT_CFO_PV_FINISH(0)
        RT_CFO_PV_FINISH(1)
        RT_CFO_PV_FINISH(2)
        RT_CFO_PV_FINISH(3)
    }
}
#undef RT_CFO_PV_ACC
#undef RT_CFO_PV_JOINT
#undef RT_CFO_PV_FINISH
#endif

/* Forward over rows (bh, i) in [r0, r1). The AVX-512 f32 path scores and normalizes up to
 * four consecutive rows of one head, then forms their P @ V together. */
static void rt_cfo_sdpa_fwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    if (a->dt == DT_F32) {
#if defined(__AVX512F__)
        /* Four rows of probabilities, each padded to a multiple of 16 floats. */
        float sp[4 * RT_CFO_STACK_SK];
        float *pb = a->scratch ? (float *)rt_cfo_tbuf(a, tid, 0) : sp;
        int64_t pst = (Sk + 15) & ~(int64_t)15;
        for (int64_t r = r0; r < r1;) {
            int64_t bh = r / Sq, i = r % Sq, nb = r1 - r;
            if (nb > 4) nb = 4;
            if (nb > Sq - i) nb = Sq - i;
            const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
            float *pr[4], *orow[4];
            int64_t jr[4];
            int nv = 0;
            for (int64_t t = 0; t < nb; ++t) {
                int64_t jn = rt_cfo_sdpa_jn(a, i + t);
                float *o = (float *)a->out + (r + t) * D;
                if (jn == 0) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
                float *p = pb + t * pst, m = 0.0f;
                double inv = rt_cfo_sdpa_probs_f32(a, (const float *)a->x + (r + t) * D, K, jn, p, &m);
                if (isnan(inv)) { rt_cfo_fill_f32(o, D, (float)NAN); continue; }
                pr[nv] = p;
                jr[nv] = jn;
                orow[nv] = o;
                ++nv;
            }
            if (nv == 1) rt_cfo_sdpa_pv1_f32(pr[0], jr[0], V, D, orow[0]);
            else if (nv > 1) rt_cfo_sdpa_pvn_f32(nv, pr, jr, V, D, orow);
            r += nb;
        }
#else
        float sp[RT_CFO_STACK_SK], sacc[RT_CFO_STACK_D];
        float *p = a->scratch ? (float *)rt_cfo_tbuf(a, tid, 0) : sp;
        float *acc = a->scratch ? (float *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            const float *q = (const float *)a->x + r * D;
            const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
            float *o = (float *)a->out + r * D;
            if (jn == 0) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
            float m = 0.0f;
            double inv = rt_cfo_sdpa_probs_f32(a, q, K, jn, p, &m);
            if (isnan(inv)) { rt_cfo_fill_f32(o, D, (float)NAN); continue; }
            rt_cfo_fill_f32(acc, D, 0.0f);
            for (int64_t j = 0; j < jn; ++j) rt_cfo_axpy_f32(acc, p[j], V + j * D, D);
            for (int64_t d = 0; d < D; ++d) {
                o[d] = acc[d];
                if (__builtin_expect(!isfinite(acc[d]), 0))
                    o[d] = (float)rt_cfo_sdpa_fix_col(V, true, p, jn, D, d, (double)acc[d]);
            }
        }
#endif
    } else {
        double sp[RT_CFO_STACK_SK], sacc[RT_CFO_STACK_D];
        double *p = a->scratch ? (double *)rt_cfo_tbuf(a, tid, 0) : sp;
        double *acc = a->scratch ? (double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            const double *q = (const double *)a->x + r * D;
            const double *K = (const double *)a->y + bh * Sk * D, *V = (const double *)a->z + bh * Sk * D;
            double *o = (double *)a->out + r * D;
            if (jn == 0) { rt_cfo_fill_f64(o, D, 0.0); continue; }
            double m = 0.0;
            double inv = rt_cfo_sdpa_probs_f64(a, q, K, jn, p, &m);
            if (isnan(inv)) { rt_cfo_fill_f64(o, D, (double)NAN); continue; }
            rt_cfo_fill_f64(acc, D, 0.0);
            for (int64_t j = 0; j < jn; ++j) {
                const double *v = V + j * D;
                for (int64_t d = 0; d < D; ++d) acc[d] += p[j] * v[d];
            }
            for (int64_t d = 0; d < D; ++d) {
                o[d] = acc[d];
                if (__builtin_expect(!isfinite(acc[d]), 0)) o[d] = rt_cfo_sdpa_fix_col(V, false, p, jn, D, d, acc[d]);
            }
        }
    }
}

#if defined(__AVX512F__)
/* Scalar-register f64 dot and axpy bodies for D <= 64 (NW = 1..4 16-float chunks). Using
 * explicit scalar __m512d locals instead of indexed arrays guarantees zero stack spills. */
#define RT_CFO_PRELOAD64(NW, SRC)                                              \
    __m512d r0l = zd, r0h = zd, r1l = zd, r1h = zd, r2l = zd, r2h = zd, r3l = zd, r3h = zd; \
    { __m512 vx_ = _mm512_maskz_loadu_ps(mk0, (SRC)); r0l = rt_cfo_lo_pd(vx_); r0h = rt_cfo_hi_pd(vx_); } \
    if ((NW) >= 2) { __m512 vx_ = _mm512_maskz_loadu_ps(mk1, (SRC) + 16); r1l = rt_cfo_lo_pd(vx_); r1h = rt_cfo_hi_pd(vx_); } \
    if ((NW) >= 3) { __m512 vx_ = _mm512_maskz_loadu_ps(mk2, (SRC) + 32); r2l = rt_cfo_lo_pd(vx_); r2h = rt_cfo_hi_pd(vx_); } \
    if ((NW) >= 4) { __m512 vx_ = _mm512_maskz_loadu_ps(mk3, (SRC) + 48); r3l = rt_cfo_lo_pd(vx_); r3h = rt_cfo_hi_pd(vx_); } \
    (void)r1l; (void)r1h; (void)r2l; (void)r2h; (void)r3l; (void)r3h

#define RT_CFO_DDOT64(NW, XP, OUT_DP)                                          \
    do {                                                                       \
        const float *xp_ = (XP);                                               \
        __m512 vx_ = _mm512_maskz_loadu_ps(mk0, xp_);                          \
        __m512d s0_ = _mm512_mul_pd(r0l, rt_cfo_lo_pd(vx_));                   \
        __m512d s1_ = _mm512_mul_pd(r0h, rt_cfo_hi_pd(vx_));                   \
        if ((NW) >= 2) {                                                       \
            vx_ = _mm512_maskz_loadu_ps(mk1, xp_ + 16);                        \
            s0_ = _mm512_fmadd_pd(r1l, rt_cfo_lo_pd(vx_), s0_);                \
            s1_ = _mm512_fmadd_pd(r1h, rt_cfo_hi_pd(vx_), s1_);                \
        }                                                                      \
        if ((NW) >= 3) {                                                       \
            vx_ = _mm512_maskz_loadu_ps(mk2, xp_ + 32);                        \
            s0_ = _mm512_fmadd_pd(r2l, rt_cfo_lo_pd(vx_), s0_);                \
            s1_ = _mm512_fmadd_pd(r2h, rt_cfo_hi_pd(vx_), s1_);                \
        }                                                                      \
        if ((NW) >= 4) {                                                       \
            vx_ = _mm512_maskz_loadu_ps(mk3, xp_ + 48);                        \
            s0_ = _mm512_fmadd_pd(r3l, rt_cfo_lo_pd(vx_), s0_);                \
            s1_ = _mm512_fmadd_pd(r3h, rt_cfo_hi_pd(vx_), s1_);                \
        }                                                                      \
        (OUT_DP) = _mm512_reduce_add_pd(_mm512_add_pd(s0_, s1_));              \
    } while (0)

/* Updates f64 accumulator pair (al, ah) with vw * widened(xp). Full 16-lane chunks use
 * _mm512_fmadd_pd (matching rt_cfo_daxpy_f32's vector body); partial tail chunks use masked
 * mul then masked add so inactive padding lanes never compute +-Inf * 0 (FE_INVALID) and
 * active tail lanes match rt_cfo_daxpy_f32's unfused scalar tail bit-for-bit. */
static inline void rt_cfo_daxpy_tail_f32(__m512d *al, __m512d *ah, __m512d vw,
                                         const float *xp, __mmask16 mk) {
    __m512 vx = _mm512_maskz_loadu_ps(mk, xp);
    if (__builtin_expect(mk == (__mmask16)0xffffu, 1)) {
        *al = _mm512_fmadd_pd(vw, rt_cfo_lo_pd(vx), *al);
        *ah = _mm512_fmadd_pd(vw, rt_cfo_hi_pd(vx), *ah);
    } else {
        __mmask8 ml = (__mmask8)(mk & 0xffu);
        __mmask8 mh = (__mmask8)(mk >> 8);
        *al = _mm512_mask_add_pd(*al, ml, *al, _mm512_maskz_mul_pd(ml, vw, rt_cfo_lo_pd(vx)));
        if (mh) *ah = _mm512_mask_add_pd(*ah, mh, *ah, _mm512_maskz_mul_pd(mh, vw, rt_cfo_hi_pd(vx)));
    }
}

#define RT_CFO_DAXPY64(NW, WT, XP)                                             \
    do {                                                                       \
        const float *xp_ = (XP);                                               \
        __m512d vw_ = _mm512_set1_pd((WT));                                    \
        if ((NW) == 1) {                                                       \
            rt_cfo_daxpy_tail_f32(&a0l, &a0h, vw_, xp_, mk0);                  \
        } else {                                                               \
            __m512 vx_ = _mm512_loadu_ps(xp_);                                 \
            a0l = _mm512_fmadd_pd(vw_, rt_cfo_lo_pd(vx_), a0l);                \
            a0h = _mm512_fmadd_pd(vw_, rt_cfo_hi_pd(vx_), a0h);                \
        }                                                                      \
        if ((NW) == 2) {                                                       \
            rt_cfo_daxpy_tail_f32(&a1l, &a1h, vw_, xp_ + 16, mk1);             \
        } else if ((NW) > 2) {                                                 \
            __m512 vx_ = _mm512_loadu_ps(xp_ + 16);                            \
            a1l = _mm512_fmadd_pd(vw_, rt_cfo_lo_pd(vx_), a1l);                \
            a1h = _mm512_fmadd_pd(vw_, rt_cfo_hi_pd(vx_), a1h);                \
        }                                                                      \
        if ((NW) == 3) {                                                       \
            rt_cfo_daxpy_tail_f32(&a2l, &a2h, vw_, xp_ + 32, mk2);             \
        } else if ((NW) > 3) {                                                 \
            __m512 vx_ = _mm512_loadu_ps(xp_ + 32);                            \
            a2l = _mm512_fmadd_pd(vw_, rt_cfo_lo_pd(vx_), a2l);                \
            a2h = _mm512_fmadd_pd(vw_, rt_cfo_hi_pd(vx_), a2h);                \
        }                                                                      \
        if ((NW) == 4) {                                                       \
            rt_cfo_daxpy_tail_f32(&a3l, &a3h, vw_, xp_ + 48, mk3);             \
        }                                                                      \
    } while (0)

#define RT_CFO_STORE64(NW, DST)                                                \
    do {                                                                       \
        float *dst_ = (DST);                                                   \
        _mm512_mask_storeu_ps(dst_, mk0, rt_cfo_join_ps(a0l, a0h));            \
        if ((NW) >= 2) _mm512_mask_storeu_ps(dst_ + 16, mk1, rt_cfo_join_ps(a1l, a1h)); \
        if ((NW) >= 3) _mm512_mask_storeu_ps(dst_ + 32, mk2, rt_cfo_join_ps(a2l, a2h)); \
        if ((NW) >= 4) _mm512_mask_storeu_ps(dst_ + 48, mk3, rt_cfo_join_ps(a3l, a3h)); \
    } while (0)

#define RT_CFO_SDPA_BWD_Q64_BODY(NW)                                           \
    do {                                                                       \
        const __m512d zd = _mm512_setzero_pd();                                \
        __m512d a0l = zd, a0h = zd, a1l = zd, a1h = zd;                        \
        __m512d a2l = zd, a2h = zd, a3l = zd, a3h = zd;                        \
        (void)a1l; (void)a1h; (void)a2l; (void)a2h; (void)a3l; (void)a3h;      \
        RT_CFO_PRELOAD64(NW, dout);                                            \
        for (int64_t j = 0; j < jn; ++j) {                                     \
            if (p[j] == 0.0f) continue;                                        \
            double dp;                                                         \
            RT_CFO_DDOT64(NW, V + j * D, dp);                                  \
            double ds = (double)p[j] * (dp - Di) * scf;                        \
            RT_CFO_DAXPY64(NW, ds, K + j * D);                                 \
        }                                                                      \
        RT_CFO_STORE64(NW, dq);                                                \
    } while (0)

#define RT_CFO_SDPA_BWD_KV64_BODY(NW)                                          \
    do {                                                                       \
        __m512d a0l = zd, a0h = zd, a1l = zd, a1h = zd;                        \
        __m512d a2l = zd, a2h = zd, a3l = zd, a3h = zd;                        \
        (void)a1l; (void)a1h; (void)a2l; (void)a2h; (void)a3l; (void)a3h;      \
        __m512d r0l = zd, r0h = zd, r1l = zd, r1h = zd;                        \
        __m512d r2l = zd, r2h = zd, r3l = zd, r3h = zd;                        \
        (void)r0l; (void)r0h; (void)r1l; (void)r1h;                            \
        (void)r2l; (void)r2h; (void)r3l; (void)r3h;                            \
        if (!want_v) {                                                         \
            __m512 vx_ = _mm512_maskz_loadu_ps(mk0, v); r0l = rt_cfo_lo_pd(vx_); r0h = rt_cfo_hi_pd(vx_); \
            if ((NW) >= 2) { vx_ = _mm512_maskz_loadu_ps(mk1, v + 16); r1l = rt_cfo_lo_pd(vx_); r1h = rt_cfo_hi_pd(vx_); } \
            if ((NW) >= 3) { vx_ = _mm512_maskz_loadu_ps(mk2, v + 32); r2l = rt_cfo_lo_pd(vx_); r2h = rt_cfo_hi_pd(vx_); } \
            if ((NW) >= 4) { vx_ = _mm512_maskz_loadu_ps(mk3, v + 48); r3l = rt_cfo_lo_pd(vx_); r3h = rt_cfo_hi_pd(vx_); } \
        }                                                                      \
        for (int64_t i = i0; i < Sq; i += 16) {                                \
            int64_t nq = Sq - i < 16 ? Sq - i : 16;                            \
            __mmask16 qm = rt_cfo_m16(nq);                                     \
            __m512 sv = rt_cfo_sdpa_score16_f32(k, Q + i * D, D, nq, vsc);     \
            __m512 vm = _mm512_maskz_loadu_ps(qm, mb + i);                     \
            __m512 vi = _mm512_maskz_loadu_ps(qm, ib + i);                     \
            __m512 pv = _mm512_maskz_mul_ps(qm, rt_cfo_exp_neg_ps(_mm512_maskz_sub_ps(qm, sv, vm)), vi); \
            __mmask16 nz = _mm512_mask_cmp_ps_mask(qm, pv, zf, _CMP_NEQ_UQ);   \
            if (!nz) continue;                                                 \
            _Alignas(64) float p16[16];                                        \
            _mm512_store_ps(p16, pv);                                          \
            while (nz) {                                                       \
                int t = __builtin_ctz((unsigned)nz);                           \
                nz = (__mmask16)(nz & (nz - 1u));                              \
                int64_t ii = i + t;                                            \
                if (want_v) {                                                  \
                    RT_CFO_DAXPY64(NW, (double)p16[t], DO + ii * D);           \
                } else {                                                       \
                    if (!isnan(ib[ii]) && rt_cfo_sdpa_jn(a, ii) <= 1) continue; \
                    double dp;                                                 \
                    RT_CFO_DDOT64(NW, DO + ii * D, dp);                        \
                    double ds = (double)p16[t] * (dp - dib[ii]) * scd;         \
                    RT_CFO_DAXPY64(NW, ds, Q + ii * D);                        \
                }                                                              \
            }                                                                  \
        }                                                                      \
        RT_CFO_STORE64(NW, o);                                                 \
    } while (0)

/* Register-resident f64 axpy for 64 < D <= 128 (nw = 5..8). */
static inline void rt_cfo_daxpy_reg128_f32(__m512d alo[8], __m512d ahi[8], double wt,
                                           const float *x, int nw, const __mmask16 mk[8]) {
    __m512d vw = _mm512_set1_pd(wt);
    for (int c = 0; c < nw - 1; ++c) {
        __m512 vx = _mm512_loadu_ps(x + 16 * c);
        alo[c] = _mm512_fmadd_pd(vw, rt_cfo_lo_pd(vx), alo[c]);
        ahi[c] = _mm512_fmadd_pd(vw, rt_cfo_hi_pd(vx), ahi[c]);
    }
    rt_cfo_daxpy_tail_f32(&alo[nw - 1], &ahi[nw - 1], vw, x + 16 * (nw - 1), mk[nw - 1]);
}
#endif

/* dq rows: ds_j = P_j * (dout_i . v_j - dout_i . out_i) * scale; dq_i = sum_j ds_j k_j.
 * ds_j is exactly 0 when P_j == 0 (flushed or underflowed key) and for valid rows that see a
 * single key (out_i == v_0 does not depend on q or k), so 0 * Inf and the cancelling
 * dp - D_i never produce NaN there. Wide arithmetic keeps finite inputs finite: f32 rows
 * compute dp, D_i, ds and the dq accumulator in f64; f64 rows use long double, with one
 * final rounding per output. Operands: x=q y=k z=v w=dout b=out. */
static void rt_cfo_sdpa_bwd_q_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    if (a->dt == DT_F32) {
        float sp[RT_CFO_STACK_SK];
        double sacc[RT_CFO_STACK_D];
        float *p = a->scratch ? (float *)rt_cfo_tbuf(a, tid, 0) : sp;
        double *acc = a->scratch ? (double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
        double scf = (double)(float)a->f0; /* the f32 scale the forward scores used */
#if defined(__AVX512F__)
        int nw = D <= 128 ? (int)((D + 15) / 16) : 0;
        __mmask16 mk[8];
        for (int c = 0; c < 8; ++c) mk[c] = D > 16 * c ? rt_cfo_m16(D - 16 * c) : (__mmask16)0;
        __mmask16 mk0 = mk[0], mk1 = mk[1], mk2 = mk[2], mk3 = mk[3];
#endif
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            const float *q = (const float *)a->x + r * D;
            const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
            const float *dout = (const float *)a->w + r * D, *ov = (const float *)a->b + r * D;
            float *dq = (float *)a->out + r * D;
            if (jn == 0) { rt_cfo_fill_f32(dq, D, 0.0f); continue; }
            float m = 0.0f;
            double inv = rt_cfo_sdpa_probs_f32(a, q, K, jn, p, &m);
            if (isnan(inv)) { rt_cfo_fill_f32(dq, D, (float)NAN); continue; }
            if (jn <= 1) { rt_cfo_fill_f32(dq, D, 0.0f); continue; }
            double Di = rt_cfo_ddot_f32(dout, ov, D);
#if defined(__AVX512F__)
            if (D <= 64) {
                switch (nw) {
                    case 1: RT_CFO_SDPA_BWD_Q64_BODY(1); break;
                    case 2: RT_CFO_SDPA_BWD_Q64_BODY(2); break;
                    case 3: RT_CFO_SDPA_BWD_Q64_BODY(3); break;
                    default: RT_CFO_SDPA_BWD_Q64_BODY(4); break;
                }
                continue;
            }
            if (D <= 128) {
                __m512d alo[8], ahi[8];
                const __m512d zd = _mm512_setzero_pd();
                for (int c = 0; c < nw; ++c) { alo[c] = zd; ahi[c] = zd; }
                for (int64_t j = 0; j < jn; ++j) {
                    if (p[j] == 0.0f) continue;
                    double ds = (double)p[j] * (rt_cfo_ddot_f32(dout, V + j * D, D) - Di) * scf;
                    rt_cfo_daxpy_reg128_f32(alo, ahi, ds, K + j * D, nw, mk);
                }
                for (int c = 0; c < nw; ++c)
                    _mm512_mask_storeu_ps(dq + 16 * c, mk[c], rt_cfo_join_ps(alo[c], ahi[c]));
                continue;
            }
#endif
            rt_cfo_fill_f64(acc, D, 0.0);
            for (int64_t j = 0; j < jn; ++j) {
                if (p[j] == 0.0f) continue;
                double ds = (double)p[j] * (rt_cfo_ddot_f32(dout, V + j * D, D) - Di) * scf;
                rt_cfo_daxpy_f32(acc, ds, K + j * D, D);
            }
            for (int64_t d = 0; d < D; ++d) dq[d] = (float)acc[d];
        }
    } else {
        double sp[RT_CFO_STACK_SK];
        long double sacc[RT_CFO_STACK_D];
        double *p = a->scratch ? (double *)rt_cfo_tbuf(a, tid, 0) : sp;
        long double *acc = a->scratch ? (long double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            const double *q = (const double *)a->x + r * D;
            const double *K = (const double *)a->y + bh * Sk * D, *V = (const double *)a->z + bh * Sk * D;
            const double *dout = (const double *)a->w + r * D, *ov = (const double *)a->b + r * D;
            double *dq = (double *)a->out + r * D;
            rt_cfo_fill_f64(dq, D, 0.0);
            if (jn == 0) continue;
            double m = 0.0;
            double inv = rt_cfo_sdpa_probs_f64(a, q, K, jn, p, &m);
            if (isnan(inv)) { rt_cfo_fill_f64(dq, D, (double)NAN); continue; }
            if (jn <= 1) continue;
            long double Di = 0.0L;
            for (int64_t d = 0; d < D; ++d) Di += (long double)dout[d] * (long double)ov[d];
            for (int64_t d = 0; d < D; ++d) acc[d] = 0.0L;
            for (int64_t j = 0; j < jn; ++j) {
                if (p[j] == 0.0) continue;
                const double *v = V + j * D, *k = K + j * D;
                long double dp = 0.0L;
                for (int64_t d = 0; d < D; ++d) dp += (long double)dout[d] * (long double)v[d];
                long double ds = (long double)p[j] * (dp - Di) * (long double)a->f0;
                for (int64_t d = 0; d < D; ++d) acc[d] += ds * (long double)k[d];
            }
            for (int64_t d = 0; d < D; ++d) dq[d] = (double)acc[d];
        }
    }
}

/* Row statistics for the KV backward: f32 stores (max, 1/sum, dout . out) in native float/double
 * arrays (avoiding x87 long double loads and enabling 16-wide AVX-512 loads); f64 keeps long double. */
static void rt_cfo_sdpa_stats_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    if (a->dt == DT_F32) {
        float sp[RT_CFO_STACK_SK];
        float *p = a->scratch ? (float *)rt_cfo_tbuf(a, tid, 0) : sp;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            if (jn == 0) {
                a->f32_m[r] = 0.0f;
                a->f32_inv[r] = 0.0f;
                a->f32_di[r] = 0.0;
                continue;
            }
            float m = 0.0f;
            double inv = rt_cfo_sdpa_minv_f32(a, (const float *)a->x + r * D,
                                              (const float *)a->y + bh * Sk * D, jn, p, &m);
            a->f32_m[r] = m;
            a->f32_inv[r] = (float)inv;
            a->f32_di[r] = rt_cfo_ddot_f32((const float *)a->w + r * D, (const float *)a->b + r * D, D);
        }
    } else {
        double sp[RT_CFO_STACK_SK];
        double *p = a->scratch ? (double *)rt_cfo_tbuf(a, tid, 0) : sp;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            long double *st = a->stats + 3 * r;
            st[0] = 0.0L; st[1] = 0.0L; st[2] = 0.0L;
            if (jn == 0) continue;
            double m = 0.0;
            st[1] = (long double)rt_cfo_sdpa_probs_f64(a, (const double *)a->x + r * D,
                                                       (const double *)a->y + bh * Sk * D, jn, p, &m);
            st[0] = (long double)m;
            const double *dout = (const double *)a->w + r * D, *ov = (const double *)a->b + r * D;
            long double Di = 0.0L;
            for (int64_t d = 0; d < D; ++d) Di += (long double)dout[d] * (long double)ov[d];
            st[2] = Di;
        }
    }
}

/* dk / dv rows (bh, j) in [r0, r1): dv_j = sum_i P_ij dout_i; dk_j = sum_i ds_ij q_i, with the
 * same exact-zero ds rules as dq (P == 0, or a valid row with one visible key; a NaN row
 * still propagates) and the same wide dp / D_i / ds accumulation; dK and dV both sum in
 * the wide accumulator and round once. On AVX-512, f32 scores and exponentials run 16 query
 * rows at a time (bit-identical to per-row fdot + expn) with register-resident f64 accumulators. */
static void rt_cfo_sdpa_bwd_kv_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    bool want_v = a->want_v != 0;
    if (a->dt == DT_F32) {
        float sc = (float)a->f0;
        double scd = (double)sc;
        double sacc[RT_CFO_STACK_D];
        double *acc = a->scratch ? (double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
#if defined(__AVX512F__)
        const __m512 vsc = _mm512_set1_ps(sc), zf = _mm512_setzero_ps();
        const __m512d zd = _mm512_setzero_pd();
        int nw = D <= 128 ? (int)((D + 15) / 16) : 0;
        __mmask16 mk[8];
        for (int c = 0; c < 8; ++c) mk[c] = D > 16 * c ? rt_cfo_m16(D - 16 * c) : (__mmask16)0;
        __mmask16 mk0 = mk[0], mk1 = mk[1], mk2 = mk[2], mk3 = mk[3];
#endif
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sk, j = r % Sk;
            int64_t i0 = rt_cfo_sdpa_imin(a, j);
            const float *Q = (const float *)a->x + bh * Sq * D, *k = (const float *)a->y + r * D;
            const float *v = (const float *)a->z + r * D, *DO = (const float *)a->w + bh * Sq * D;
            float *o = (float *)a->out + r * D;
            const float *mb = a->f32_m + bh * Sq;
            const float *ib = a->f32_inv + bh * Sq;
            const double *dib = a->f32_di + bh * Sq;
            if (i0 >= Sq) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
#if defined(__AVX512F__)
            if (D <= 64) {
                switch (nw) {
                    case 1: RT_CFO_SDPA_BWD_KV64_BODY(1); break;
                    case 2: RT_CFO_SDPA_BWD_KV64_BODY(2); break;
                    case 3: RT_CFO_SDPA_BWD_KV64_BODY(3); break;
                    default: RT_CFO_SDPA_BWD_KV64_BODY(4); break;
                }
                continue;
            }
            if (D <= 128) {
                __m512d alo[8], ahi[8];
                for (int c = 0; c < nw; ++c) { alo[c] = zd; ahi[c] = zd; }
                for (int64_t i = i0; i < Sq; i += 16) {
                    int64_t nq = Sq - i < 16 ? Sq - i : 16;
                    __mmask16 qm = rt_cfo_m16(nq);
                    __m512 sv = rt_cfo_sdpa_score16_f32(k, Q + i * D, D, nq, vsc);
                    __m512 vm = _mm512_maskz_loadu_ps(qm, mb + i);
                    __m512 vi = _mm512_maskz_loadu_ps(qm, ib + i);
                    __m512 pv = _mm512_maskz_mul_ps(qm, rt_cfo_exp_neg_ps(_mm512_maskz_sub_ps(qm, sv, vm)), vi);
                    __mmask16 nz = _mm512_mask_cmp_ps_mask(qm, pv, zf, _CMP_NEQ_UQ);
                    if (!nz) continue;
                    _Alignas(64) float p16[16];
                    _mm512_store_ps(p16, pv);
                    while (nz) {
                        int t = __builtin_ctz((unsigned)nz);
                        nz = (__mmask16)(nz & (nz - 1u));
                        int64_t ii = i + t;
                        if (want_v) {
                            rt_cfo_daxpy_reg128_f32(alo, ahi, (double)p16[t], DO + ii * D, nw, mk);
                        } else {
                            if (!isnan(ib[ii]) && rt_cfo_sdpa_jn(a, ii) <= 1) continue;
                            double ds = (double)p16[t] * (rt_cfo_ddot_f32(DO + ii * D, v, D) - dib[ii]) * scd;
                            rt_cfo_daxpy_reg128_f32(alo, ahi, ds, Q + ii * D, nw, mk);
                        }
                    }
                }
                for (int c = 0; c < nw; ++c)
                    _mm512_mask_storeu_ps(o + 16 * c, mk[c], rt_cfo_join_ps(alo[c], ahi[c]));
                continue;
            }
            rt_cfo_fill_f64(acc, D, 0.0);
            for (int64_t i = i0; i < Sq; i += 16) {
                int64_t nq = Sq - i < 16 ? Sq - i : 16;
                __mmask16 qm = rt_cfo_m16(nq);
                __m512 sv = rt_cfo_sdpa_score16_f32(k, Q + i * D, D, nq, vsc);
                __m512 vm = _mm512_maskz_loadu_ps(qm, mb + i);
                __m512 vi = _mm512_maskz_loadu_ps(qm, ib + i);
                __m512 pv = _mm512_maskz_mul_ps(qm, rt_cfo_exp_neg_ps(_mm512_maskz_sub_ps(qm, sv, vm)), vi);
                __mmask16 nz = _mm512_mask_cmp_ps_mask(qm, pv, zf, _CMP_NEQ_UQ);
                if (!nz) continue;
                _Alignas(64) float p16[16];
                _mm512_store_ps(p16, pv);
                while (nz) {
                    int t = __builtin_ctz((unsigned)nz);
                    nz = (__mmask16)(nz & (nz - 1u));
                    int64_t ii = i + t;
                    if (want_v) {
                        rt_cfo_daxpy_f32(acc, (double)p16[t], DO + ii * D, D);
                    } else {
                        if (!isnan(ib[ii]) && rt_cfo_sdpa_jn(a, ii) <= 1) continue;
                        double ds = (double)p16[t] * (rt_cfo_ddot_f32(DO + ii * D, v, D) - dib[ii]) * scd;
                        rt_cfo_daxpy_f32(acc, ds, Q + ii * D, D);
                    }
                }
            }
            for (int64_t d = 0; d < D; ++d) o[d] = (float)acc[d];
#else
            rt_cfo_fill_f64(acc, D, 0.0);
            for (int64_t i = i0; i < Sq; ++i) {
                const float *q = Q + i * D, *dout = DO + i * D;
                float s = rt_cfo_fdot_f32(q, k, D) * sc;
                float P = rt_cfo_expn_f32(s - mb[i]) * ib[i];
                if (P == 0.0f) continue;
                if (want_v) {
                    rt_cfo_daxpy_f32(acc, (double)P, dout, D);
                } else {
                    if (!isnan(ib[i]) && rt_cfo_sdpa_jn(a, i) <= 1) continue;
                    double ds = (double)P * (rt_cfo_ddot_f32(dout, v, D) - dib[i]) * scd;
                    rt_cfo_daxpy_f32(acc, ds, q, D);
                }
            }
            for (int64_t d = 0; d < D; ++d) o[d] = (float)acc[d];
#endif
        }
    } else {
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sk, j = r % Sk;
            int64_t i0 = rt_cfo_sdpa_imin(a, j);
            const double *Q = (const double *)a->x + bh * Sq * D, *k = (const double *)a->y + r * D;
            const double *v = (const double *)a->z + r * D, *DO = (const double *)a->w + bh * Sq * D;
            double *o = (double *)a->out + r * D;
            long double sacc[RT_CFO_STACK_D];
            long double *acc = a->scratch ? (long double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
            rt_cfo_fill_f64(o, D, 0.0);
            for (int64_t d = 0; d < D; ++d) acc[d] = 0.0L;
            for (int64_t i = i0; i < Sq; ++i) {
                const long double *st = a->stats + 3 * (bh * Sq + i);
                const double *q = Q + i * D, *dout = DO + i * D;
                double s = 0.0;
                for (int64_t d = 0; d < D; ++d) s += q[d] * k[d];
                double P = exp(s * a->f0 - (double)st[0]) * (double)st[1];
                if (P == 0.0) continue;
                if (want_v) {
                    for (int64_t d = 0; d < D; ++d) acc[d] += (long double)P * (long double)dout[d];
                } else {
                    if (!isnan(st[1]) && rt_cfo_sdpa_jn(a, i) <= 1) continue;
                    long double dp = 0.0L;
                    for (int64_t d = 0; d < D; ++d) dp += (long double)dout[d] * (long double)v[d];
                    long double ds = (long double)P * (dp - st[2]) * (long double)a->f0;
                    for (int64_t d = 0; d < D; ++d) acc[d] += ds * (long double)q[d];
                }
            }
            for (int64_t d = 0; d < D; ++d) o[d] = (double)acc[d];
        }
    }
}
#if defined(__AVX512F__)
#undef RT_CFO_PRELOAD64
#undef RT_CFO_DDOT64
#undef RT_CFO_DAXPY64
#undef RT_CFO_STORE64
#undef RT_CFO_SDPA_BWD_Q64_BODY
#undef RT_CFO_SDPA_BWD_KV64_BODY
#endif

/* -------------------------------------------------------------------------
 * Cross-entropy
 * ------------------------------------------------------------------------- */

static inline int64_t rt_cfo_target(const RtCfoArgs *a, int64_t i) {
    return a->tdt == DT_I32 ? (int64_t)((const int32_t *)a->tgt)[i] : ((const int64_t *)a->tgt)[i];
}

/* lpart[i] = logsumexp(row) - row[t] for valid rows, 0 for ignored rows. */
static void rt_cfo_ce_fwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t V = a->cols;
    for (int64_t r = r0; r < r1; ++r) {
        int64_t t = rt_cfo_target(a, r);
        if (t == a->ignore) { a->lpart[r] = 0.0L; continue; }
        bool nn = false;
        if (a->dt == DT_F32) {
            const float *x = (const float *)a->x + r * V;
            float m = rt_cfo_rowmax_f32(x, V, &nn);
            if (nn || isinf(m)) { a->lpart[r] = (long double)NAN; continue; }
            double s = rt_cfo_exp_sub_f32(x, NULL, V, m);
            a->lpart[r] = (long double)(((double)m - (double)x[t]) + log(s));
        } else {
            const double *x = (const double *)a->x + r * V;
            double m = rt_cfo_rowmax_f64(x, V, &nn);
            if (nn || isinf(m)) { a->lpart[r] = (long double)NAN; continue; }
            double s = rt_cfo_exp_sub_f64(x, NULL, V, m);
            /* long double keeps max - logit[t] finite even for [-DBL_MAX, DBL_MAX] rows. */
            a->lpart[r] = ((long double)m - (long double)x[t]) + (long double)log(s);
        }
    }
}

/* dlogits = (softmax - onehot) * f0 for valid rows (f0 = dloss / valid_count), 0 otherwise. */
static void rt_cfo_ce_bwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    (void)tid;
    int64_t V = a->cols;
    double g = a->f0;
    for (int64_t r = r0; r < r1; ++r) {
        int64_t t = rt_cfo_target(a, r);
        bool nn = false;
        if (a->dt == DT_F32) {
            const float *x = (const float *)a->x + r * V;
            float *o = (float *)a->out + r * V;
            if (t == a->ignore) { rt_cfo_fill_f32(o, V, 0.0f); continue; }
            float m = rt_cfo_rowmax_f32(x, V, &nn);
            if (nn || isinf(m)) { rt_cfo_fill_f32(o, V, (float)NAN); continue; }
            double s = rt_cfo_exp_sub_f32(x, o, V, m);
            double et = (double)o[t];
            rt_cfo_scale_f32(o, (float)(g / s), V);
            o[t] = (float)((et / s - 1.0) * g);
        } else {
            const double *x = (const double *)a->x + r * V;
            double *o = (double *)a->out + r * V;
            if (t == a->ignore) { rt_cfo_fill_f64(o, V, 0.0); continue; }
            double m = rt_cfo_rowmax_f64(x, V, &nn);
            if (nn || isinf(m)) { rt_cfo_fill_f64(o, V, (double)NAN); continue; }
            double s = rt_cfo_exp_sub_f64(x, o, V, m);
            double et = o[t];
            for (int64_t j = 0; j < V; ++j) o[j] = (o[j] / s) * g;
            o[t] = (et / s - 1.0) * g;
        }
    }
}

/* -------------------------------------------------------------------------
 * Wire parsing and verb handlers
 * ------------------------------------------------------------------------- */

typedef struct {
    RtState *st;
    char **toks;
    int ntoks;
    bool in_batch;
    const uint64_t *reg_h;
    int cur_op;
    uint64_t *out_h;
    char *errcode;
    char *errbuf;
    size_t errsz;
    int out_slot;
} RtCfoCtx;

static bool rt_cfo_fail(RtCfoCtx *c, const char *code, const char *msg) {
    snprintf(c->errcode, 64, "%s", code);
    snprintf(c->errbuf, c->errsz, "%s: %s", c->toks[0], msg);
    return false;
}

/* Resolves a required host tensor reference at token i. */
static bool rt_cfo_ref(RtCfoCtx *c, int i, RtSlot **out) {
    uint64_t h = 0;
    if (!resolve_ref(c->st, c->toks[i], c->in_batch, c->reg_h, c->cur_op, &h,
                     c->errcode, c->errbuf, c->errsz)) return false;
    RtSlot *s = rt_lookup_handle(c->st, h);
    if (!s) return rt_cfo_fail(c, "ERR_STALE_HANDLE", "stale handle");
    if (s->is_cuda) return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU fused op requires host tensors");
    if (s->numel > 0 && !s->host_ptr) return rt_cfo_fail(c, "ERR_INVALID_ARG", "tensor has no host buffer");
    *out = s;
    return true;
}

/* Resolves an optional reference; `0` and `none` mean absent. */
static bool rt_cfo_opt_ref(RtCfoCtx *c, int i, RtSlot **out) {
    const char *t = c->toks[i];
    if (strcmp(t, "0") == 0 || strcmp(t, "none") == 0) {
        *out = NULL;
        return true;
    }
    return rt_cfo_ref(c, i, out);
}

static bool rt_cfo_i64(RtCfoCtx *c, int i, int64_t lo, int64_t *out) {
    if (!rt_parse_i64(c->toks[i], out)) return rt_cfo_fail(c, "ERR_PARSE", "bad integer argument");
    if (*out < lo) return rt_cfo_fail(c, "ERR_INVALID_ARG", "integer argument out of range");
    return true;
}

static bool rt_cfo_f64(RtCfoCtx *c, int i, double *out) {
    AlienArg v;
    if (!rt_parse_scalar_val(DT_F64, c->toks[i], &v)) return rt_cfo_fail(c, "ERR_PARSE", "bad float argument");
    *out = v.val.f64;
    return true;
}

static bool rt_cfo_float_dt(RtCfoCtx *c, const RtSlot *s, RtDtype want) {
    if (s->dtype != DT_F32 && s->dtype != DT_F64)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "requires f32 or f64 tensors");
    if (s->dtype != want) return rt_cfo_fail(c, "ERR_INVALID_ARG", "operand dtypes must match");
    return true;
}

static bool rt_cfo_numel(RtCfoCtx *c, const RtSlot *s, int64_t want) {
    if (s->numel != want) return rt_cfo_fail(c, "ERR_INVALID_ARG", "operand numel does not match shape");
    return true;
}

static bool rt_cfo_mul(RtCfoCtx *c, int64_t x, int64_t y, int64_t *out) {
    if (__builtin_mul_overflow(x, y, out)) return rt_cfo_fail(c, "ERR_INVALID_ARG", "shape overflow");
    return true;
}

static bool rt_cfo_alloc(RtCfoCtx *c, RtDtype dt, int64_t n, bool zero, RtSlot **out) {
    int slot = rt_alloc_slot_ex(c->st, dt, n, zero, c->out_h, c->errbuf, c->errsz);
    if (slot < 0) {
        snprintf(c->errcode, 64, "%s", c->st->poisoned ? "ERR_SESSION_POISONED" : "ERR_OOM");
        return false;
    }
    c->out_slot = slot;
    *out = &c->st->slots[slot];
    return true;
}

/* Reads element 0 of a numel-1 float scalar tensor. */
static bool rt_cfo_scalar(RtCfoCtx *c, const RtSlot *s, double *out) {
    if ((s->dtype != DT_F32 && s->dtype != DT_F64) || s->numel != 1)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "scalar operand must be a numel-1 f32/f64 tensor");
    *out = rt_get_f64(s, 0);
    return true;
}

static bool rt_cfo_argc(RtCfoCtx *c, int want) {
    if (c->ntoks != want) {
        snprintf(c->errcode, 64, "ERR_PARSE");
        snprintf(c->errbuf, c->errsz, "%s expects %d args", c->toks[0], want - 1);
        return false;
    }
    return true;
}

static inline bool rt_cfo_rows_par(int64_t rows, int64_t cols) {
    return rows >= RT_CFO_ROWS_PAR_MIN_ROWS && (double)rows * (double)cols >= RT_CFO_ROWS_PAR_MIN_ELEMS;
}

/* Normalization family: RMSNORM_FWD/BWD_DX/BWD_DW, LAYERNORM_FWD/BWD_DX. */
static bool rt_cfo_norm(RtCfoCtx *c, int kind) {
    /* kind: 0 rms fwd, 1 rms dx, 2 rms dw, 3 ln fwd, 4 ln dx */
    static const int argc[5] = { 6, 7, 7, 7, 7 };
    if (!rt_cfo_argc(c, argc[kind])) return false;
    RtSlot *x = NULL, *dy = NULL, *w = NULL, *b = NULL;
    int p = 1;
    if (kind == 1 || kind == 2 || kind == 4) { if (!rt_cfo_ref(c, p++, &dy)) return false; }
    if (!rt_cfo_ref(c, p++, &x)) return false;
    if (kind <= 2) { if (!rt_cfo_ref(c, p++, &w)) return false; }
    else { if (!rt_cfo_opt_ref(c, p++, &w)) return false; }
    if (kind == 3) { if (!rt_cfo_opt_ref(c, p++, &b)) return false; }
    int64_t rows = 0, cols = 0, n = 0;
    double eps = 0.0;
    if (!rt_cfo_i64(c, p++, 0, &rows) || !rt_cfo_i64(c, p++, 0, &cols) || !rt_cfo_f64(c, p++, &eps)) return false;
    RtDtype dt = x->dtype;
    if (!rt_cfo_float_dt(c, x, dt) || !rt_cfo_mul(c, rows, cols, &n) || !rt_cfo_numel(c, x, n)) return false;
    if (dy && (!rt_cfo_float_dt(c, dy, dt) || !rt_cfo_numel(c, dy, n))) return false;
    if (w && (!rt_cfo_float_dt(c, w, dt) || !rt_cfo_numel(c, w, cols))) return false;
    if (b && (!rt_cfo_float_dt(c, b, dt) || !rt_cfo_numel(c, b, cols))) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.x = x->host_ptr; a.y = dy ? dy->host_ptr : NULL;
    a.w = w ? w->host_ptr : NULL; a.b = b ? b->host_ptr : NULL;
    a.rows = rows; a.cols = cols; a.eps = eps;
    bool par = rt_cfo_rows_par(rows, cols);
    if (kind == 2 && n == 0) {
        /* Empty input: dW is cols zeros (rows == 0), or empty (cols == 0); size nothing else. */
        RtSlot *o = NULL;
        return rt_cfo_alloc(c, dt, cols, true, &o);
    }
    if (kind == 2) {
        /* Fixed row blocks (independent of the worker count) keep dW bit-deterministic.
         * Here rows, cols >= 1 and rows * cols == numel, so the block math cannot overflow. */
        int64_t nblk = (rows - 1) / 32 + 1;
        if (nblk > 64) nblk = 64;
        a.chunk = (rows - 1) / nblk + 1;
        nblk = (rows - 1) / a.chunk + 1;
        double stack_part[2048];
        int64_t need = 0, need_bytes = 0;
        if (!rt_cfo_mul(c, nblk, cols, &need) || !rt_cfo_mul(c, need, (int64_t)sizeof(double), &need_bytes))
            return false;
        double *part = need <= 2048 ? stack_part : (double *)malloc((size_t)need_bytes);
        if (!part) return rt_cfo_fail(c, "ERR_OOM", "OOM allocating dW partials");
        RtSlot *o = NULL;
        if (!rt_cfo_alloc(c, dt, cols, false, &o)) {
            if (part != stack_part) free(part);
            return false;
        }
        a.part = part;
        rt_cfo_par(c->st, rt_cfo_rms_bwd_dw_k, &a, nblk, 1, par && nblk >= 2);
        for (int64_t j = 0; j < cols; ++j) {
            double s = 0.0;
            for (int64_t bl = 0; bl < nblk; ++bl) s += part[bl * cols + j];
            if (dt == DT_F32) ((float *)o->host_ptr)[j] = (float)s;
            else ((double *)o->host_ptr)[j] = s;
        }
        if (part != stack_part) free(part);
        return true;
    }
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, n, false, &o)) return false;
    a.out = o->host_ptr;
    RtCfoRangeFn fn = kind == 0 ? rt_cfo_rms_fwd_k : kind == 1 ? rt_cfo_rms_bwd_dx_k :
                      kind == 3 ? rt_cfo_ln_fwd_k : rt_cfo_ln_bwd_k;
    if (cols > 0) rt_cfo_par(c->st, fn, &a, rows, 1, par);
    return true;
}

static bool rt_cfo_softmax(RtCfoCtx *c, bool bwd) {
    if (!rt_cfo_argc(c, bwd ? 5 : 4)) return false;
    RtSlot *x = NULL, *dy = NULL;
    int p = 1;
    if (bwd && !rt_cfo_ref(c, p++, &dy)) return false;
    if (!rt_cfo_ref(c, p++, &x)) return false;
    int64_t rows = 0, cols = 0, n = 0;
    if (!rt_cfo_i64(c, p++, 0, &rows) || !rt_cfo_i64(c, p++, 0, &cols)) return false;
    RtDtype dt = x->dtype;
    if (!rt_cfo_float_dt(c, x, dt) || !rt_cfo_mul(c, rows, cols, &n) || !rt_cfo_numel(c, x, n)) return false;
    if (dy && (!rt_cfo_float_dt(c, dy, dt) || !rt_cfo_numel(c, dy, n))) return false;
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, n, false, &o)) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.x = x->host_ptr; a.y = dy ? dy->host_ptr : NULL; a.out = o->host_ptr;
    a.rows = rows; a.cols = cols;
    if (cols > 0) rt_cfo_par(c->st, bwd ? rt_cfo_softmax_bwd_k : rt_cfo_softmax_fwd_k, &a, rows, 1,
                             rt_cfo_rows_par(rows, cols));
    return true;
}

/* Elementwise family: GELU_TANH_FWD (0), SWIGLU_FWD (1), SWIGLU_BWD_GATE (2), SWIGLU_BWD_UP (3). */
static bool rt_cfo_elem(RtCfoCtx *c, int kind) {
    static const int argc[4] = { 2, 3, 4, 3 };
    if (!rt_cfo_argc(c, argc[kind])) return false;
    RtSlot *s1 = NULL, *s2 = NULL, *s3 = NULL;
    if (!rt_cfo_ref(c, 1, &s1)) return false;
    if (kind >= 1 && !rt_cfo_ref(c, 2, &s2)) return false;
    if (kind == 2 && !rt_cfo_ref(c, 3, &s3)) return false;
    RtDtype dt = s1->dtype;
    int64_t n = s1->numel;
    if (!rt_cfo_float_dt(c, s1, dt)) return false;
    if (s2 && (!rt_cfo_float_dt(c, s2, dt) || !rt_cfo_numel(c, s2, n))) return false;
    if (s3 && (!rt_cfo_float_dt(c, s3, dt) || !rt_cfo_numel(c, s3, n))) return false;
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, n, false, &o)) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.out = o->host_ptr;
    RtCfoRangeFn fn = rt_cfo_swiglu_k;
    if (kind == 0) { a.x = s1->host_ptr; fn = rt_cfo_gelu_k; }
    else if (kind == 1) { a.B = 0; a.x = s1->host_ptr; a.w = s2->host_ptr; }
    else if (kind == 2) { a.B = 1; a.y = s1->host_ptr; a.x = s2->host_ptr; a.w = s3->host_ptr; }
    else { a.B = 2; a.y = s1->host_ptr; a.x = s2->host_ptr; }
    rt_cfo_par(c->st, fn, &a, n, 64, n >= RT_CFO_ELEM_PAR_MIN);
    return true;
}

static bool rt_cfo_rope(RtCfoCtx *c, bool bwd) {
    if (!rt_cfo_argc(c, 8)) return false;
    RtSlot *x = NULL;
    int64_t B = 0, H = 0, S = 0, D = 0, pos = 0, n = 0, bh = 0, rows = 0;
    double base = 0.0;
    if (!rt_cfo_ref(c, 1, &x) || !rt_cfo_i64(c, 2, 0, &B) || !rt_cfo_i64(c, 3, 0, &H) ||
        !rt_cfo_i64(c, 4, 0, &S) || !rt_cfo_i64(c, 5, 1, &D) || !rt_cfo_i64(c, 6, 0, &pos) ||
        !rt_cfo_f64(c, 7, &base)) return false;
    if (D % 2 != 0) return rt_cfo_fail(c, "ERR_INVALID_ARG", "head dimension D must be positive and even");
    if (!isfinite(base) || !(base > 0.0)) return rt_cfo_fail(c, "ERR_INVALID_ARG", "base must be positive and finite");
    if (pos > INT64_C(9007199254740991) || S > INT64_C(9007199254740992) - pos)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "positions must be exactly representable in f64");
    RtDtype dt = x->dtype;
    if (!rt_cfo_float_dt(c, x, dt) || !rt_cfo_mul(c, B, H, &bh) || !rt_cfo_mul(c, bh, S, &rows) ||
        !rt_cfo_mul(c, rows, D, &n) || !rt_cfo_numel(c, x, n)) return false;
    int64_t half = D / 2, tab = 0;
    bool phase64 = !(dt != DT_F64 && pos + S <= INT64_C(16777217) &&
                     base >= 1.1754943508222875e-38 && base <= 3.4028234663852886e38);
    if (rows > 0 && !rt_cfo_mul(c, S, half, &tab)) return false;
    /* Typed table storage: [cos | sin] of (S, half) each, f32 or f64 by phase dtype. */
    union { float f[2 * 4096]; double d[2 * 4096]; } stack_tab;
    void *tb = NULL;
    float *tf = NULL;
    double *td = NULL;
    if (rows > 0) {
        int64_t cnt = 0, bytes = 0;
        if (!rt_cfo_mul(c, tab, 2, &cnt) ||
            !rt_cfo_mul(c, cnt, phase64 ? (int64_t)sizeof(double) : (int64_t)sizeof(float), &bytes)) return false;
        tb = cnt <= 2 * 4096 ? (void *)&stack_tab : malloc((size_t)bytes);
        if (!tb) return rt_cfo_fail(c, "ERR_OOM", "OOM allocating RoPE tables");
        if (phase64) td = (double *)tb;
        else tf = (float *)tb;
        /* Mirrors ops.aln rope-tables: exponent idx * (-2/D) (exact for power-of-two D)
         * or (idx * -2) / D, inv_freq = base^exp, angle = pos * inv_freq. */
        bool pow2 = (D & (D - 1)) == 0;
        for (int64_t k = 0; k < half; ++k) {
            if (!phase64) {
                float idx = (float)k, bf = (float)base;
                float ea = pow2 ? idx * (float)(-2.0 / (double)D) : (idx * -2.0f) / (float)D;
                float inv = (float)pow((double)bf, (double)ea);
                for (int64_t s = 0; s < S; ++s) {
                    float ang = ((float)s + (float)pos) * inv;
                    tf[s * half + k] = (float)cos((double)ang);
                    tf[tab + s * half + k] = (float)sin((double)ang);
                }
            } else {
                double idx = (double)k;
                double ea = pow2 ? idx * (-2.0 / (double)D) : (idx * -2.0) / (double)D;
                double inv = pow(base, ea);
                for (int64_t s = 0; s < S; ++s) {
                    double ang = ((double)s + (double)pos) * inv;
                    td[s * half + k] = cos(ang);
                    td[tab + s * half + k] = sin(ang);
                }
            }
        }
    }
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, n, false, &o)) {
        if (tb && tb != (void *)&stack_tab) free(tb);
        return false;
    }
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.x = x->host_ptr; a.out = o->host_ptr;
    a.S = S; a.D = D; a.half = half; a.phase64 = phase64; a.bwd = bwd;
    if (tf) { a.ct = tf; a.stab = tf + tab; }
    if (td) { a.ct = td; a.stab = td + tab; }
    rt_cfo_par(c->st, rt_cfo_rope_k, &a, rows, 1, n >= RT_CFO_ELEM_PAR_MIN);
    if (tb && tb != (void *)&stack_tab) free(tb);
    return true;
}

/* Resolve the worker count before sizing per-worker scratch. Keep the pool lazy for serial work. */
static int rt_cfo_sdpa_threads(RtPool *pool, int64_t rows, bool parallel) {
    if (!parallel || rows < 2) return 1;
    rt_pool_init(pool);
    return rows < pool->nthreads ? (int)rows : pool->nthreads;
}

/* SDPA family: 0 fwd, 1 bwd dq, 2 bwd dk/dv. */
static bool rt_cfo_sdpa(RtCfoCtx *c, int kind) {
    static const int argc[3] = { 10, 12, 13 };
    if (!rt_cfo_argc(c, argc[kind])) return false;
    RtSlot *q = NULL, *k = NULL, *v = NULL, *dout = NULL, *ov = NULL;
    int p = 1;
    if (kind >= 1 && !rt_cfo_ref(c, p++, &dout)) return false;
    if (!rt_cfo_ref(c, p++, &q) || !rt_cfo_ref(c, p++, &k) || !rt_cfo_ref(c, p++, &v)) return false;
    if (kind >= 1 && !rt_cfo_ref(c, p++, &ov)) return false;
    int64_t BH = 0, Sq = 0, Sk = 0, D = 0, causal = 0, want_v = 0;
    double scale = 0.0;
    if (!rt_cfo_i64(c, p++, 0, &BH) || !rt_cfo_i64(c, p++, 0, &Sq) || !rt_cfo_i64(c, p++, 0, &Sk) ||
        !rt_cfo_i64(c, p++, 0, &D) || !rt_cfo_i64(c, p++, 0, &causal) || !rt_cfo_f64(c, p++, &scale)) return false;
    if (kind == 2 && !rt_cfo_i64(c, p++, 0, &want_v)) return false;
    if (causal > 1 || want_v > 1) return rt_cfo_fail(c, "ERR_INVALID_ARG", "flags must be 0 or 1");
    RtDtype dt = q->dtype;
    int64_t nq = 0, nk = 0, rq = 0, rk = 0;
    if (!rt_cfo_float_dt(c, q, dt) || !rt_cfo_float_dt(c, k, dt) || !rt_cfo_float_dt(c, v, dt) ||
        !rt_cfo_mul(c, BH, Sq, &rq) || !rt_cfo_mul(c, rq, D, &nq) ||
        !rt_cfo_mul(c, BH, Sk, &rk) || !rt_cfo_mul(c, rk, D, &nk) ||
        !rt_cfo_numel(c, q, nq) || !rt_cfo_numel(c, k, nk) || !rt_cfo_numel(c, v, nk)) return false;
    if (dout && (!rt_cfo_float_dt(c, dout, dt) || !rt_cfo_numel(c, dout, nq))) return false;
    if (ov && (!rt_cfo_float_dt(c, ov, dt) || !rt_cfo_numel(c, ov, nq))) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.x = q->host_ptr; a.y = k->host_ptr; a.z = v->host_ptr;
    a.w = dout ? dout->host_ptr : NULL; a.b = ov ? ov->host_ptr : NULL;
    a.Sq = Sq; a.Sk = Sk; a.D = D; a.causal = (int)causal; a.want_v = (int)want_v; a.f0 = scale;
    int64_t out_n = kind == 2 ? nk : nq;
    if (out_n == 0) {
        /* Empty output (BH, D, or the output's sequence length is 0): size no scratch. */
        RtSlot *o = NULL;
        return rt_cfo_alloc(c, dt, 0, true, &o);
    }
    if (rq == 0) {
        /* dK/dV with no queries: every gradient is zero. */
        RtSlot *o = NULL;
        return rt_cfo_alloc(c, dt, out_n, true, &o);
    }
    /* From here BH, Sq, D >= 1 and every extent is bounded by an existing tensor's numel. */
    double work = (double)BH * (double)Sq * (double)Sk * (double)D;
    RtPool *pool = &c->st->pool;
    bool par = work >= RT_CFO_SDPA_PAR_WORK;
    int q_threads = rt_cfo_sdpa_threads(pool, rq, par);
    int kv_threads = kind == 2 ? rt_cfo_sdpa_threads(pool, rk, par) : 1;
    /* The KV backward reuses scratch across its two passes, which can use different worker counts. */
    int n_threads = q_threads > kv_threads ? q_threads : kv_threads;
    /* Per-thread score/accumulator scratch lives on the worker stack unless Sk or D is large. */
    void *heap = NULL;
    long double stack_stats[3 * 512];
    long double *stats = NULL;
    float stack_m[528], stack_inv[528];
    double stack_di[512];
    void *f32_stats_heap = NULL;
    if (Sk > RT_CFO_STACK_SK || D > RT_CFO_STACK_D) {
        /* Per thread: Sk probabilities padded to a multiple of 16 keys (8-byte slots; the
         * forward's four padded f32 rows take 16 bytes per key), then D accumulators of up to
         * sizeof(long double), each region rounded to 64 bytes. */
        int64_t pb = 0, ab = 0;
        size_t bytes = 0;
        if (__builtin_add_overflow(Sk, 15, &pb) || __builtin_mul_overflow(pb & ~(int64_t)15, kind == 0 ? 16 : 8, &pb) ||
            __builtin_add_overflow(pb, 63, &pb) ||
            __builtin_mul_overflow(D, sizeof(long double), &ab) || __builtin_add_overflow(ab, 63, &ab))
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "SDPA scratch size overflow");
        pb &= ~(int64_t)63;
        ab &= ~(int64_t)63;
        if (__builtin_add_overflow(pb, ab, &a.spt) || __builtin_mul_overflow(a.spt, n_threads, &bytes))
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "SDPA scratch size overflow");
        a.acc_off = pb;
        heap = aligned_alloc(64, bytes);
        if (!heap) return rt_cfo_fail(c, "ERR_OOM", "OOM allocating SDPA scratch");
        a.scratch = heap;
    }
    if (kind == 2) {
        if (dt == DT_F32) {
            if (rq <= 512) {
                a.f32_m = stack_m;
                a.f32_inv = stack_inv;
                a.f32_di = stack_di;
            } else {
                int64_t rq_pad = 0, mb_bytes = 0, di_bytes = 0, total_b = 0;
                if (__builtin_add_overflow(rq, 15, &rq_pad) ||
                    __builtin_mul_overflow((rq_pad & ~(int64_t)15), (int64_t)sizeof(float), &mb_bytes) ||
                    __builtin_add_overflow(mb_bytes, 63, &mb_bytes) ||
                    __builtin_mul_overflow(rq, (int64_t)sizeof(double), &di_bytes)) {
                    free(heap);
                    return rt_cfo_fail(c, "ERR_INVALID_ARG", "SDPA stats size overflow");
                }
                mb_bytes &= ~(int64_t)63;
                if (__builtin_mul_overflow(mb_bytes, 2, &total_b) ||
                    __builtin_add_overflow(total_b, di_bytes, &total_b)) {
                    free(heap);
                    return rt_cfo_fail(c, "ERR_INVALID_ARG", "SDPA stats size overflow");
                }
                f32_stats_heap = malloc((size_t)total_b);
                if (!f32_stats_heap) { free(heap); return rt_cfo_fail(c, "ERR_OOM", "OOM allocating SDPA stats"); }
                a.f32_m = (float *)f32_stats_heap;
                a.f32_inv = (float *)((char *)f32_stats_heap + mb_bytes);
                a.f32_di = (double *)((char *)f32_stats_heap + 2 * mb_bytes);
            }
        } else {
            int64_t cnt = 0;
            size_t bytes = 0;
            if (__builtin_mul_overflow(rq, 3, &cnt) || __builtin_mul_overflow(cnt, sizeof(long double), &bytes)) {
                free(heap);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "SDPA stats size overflow");
            }
            if (rq <= 512) stats = stack_stats;
            else stats = (long double *)malloc(bytes);
            if (!stats) { free(heap); return rt_cfo_fail(c, "ERR_OOM", "OOM allocating SDPA stats"); }
            a.stats = stats;
        }
    }
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, out_n, true, &o)) {
        free(heap);
        free(f32_stats_heap);
        if (stats && stats != stack_stats) free(stats);
        return false;
    }
    a.out = o->host_ptr;
    if (kind == 0) rt_cfo_par_run(pool, rt_cfo_sdpa_fwd_k, &a, rq, 1, q_threads);
    else if (kind == 1) rt_cfo_par_run(pool, rt_cfo_sdpa_bwd_q_k, &a, rq, 1, q_threads);
    else {
        rt_cfo_par_run(pool, rt_cfo_sdpa_stats_k, &a, rq, 1, q_threads);
        rt_cfo_par_run(pool, rt_cfo_sdpa_bwd_kv_k, &a, rk, 1, kv_threads);
    }
    free(heap);
    free(f32_stats_heap);
    if (stats && stats != stack_stats) free(stats);
    return true;
}

static bool rt_cfo_ce(RtCfoCtx *c, bool bwd) {
    if (!rt_cfo_argc(c, bwd ? 7 : 6)) return false;
    RtSlot *dl = NULL, *lg = NULL, *tg = NULL;
    int p = 1;
    if (bwd && !rt_cfo_ref(c, p++, &dl)) return false;
    if (!rt_cfo_ref(c, p++, &lg) || !rt_cfo_ref(c, p++, &tg)) return false;
    int64_t N = 0, V = 0, ign = 0, n = 0;
    if (!rt_cfo_i64(c, p++, 0, &N) || !rt_cfo_i64(c, p++, 0, &V) || !rt_cfo_i64(c, p++, INT64_MIN, &ign)) return false;
    RtDtype dt = lg->dtype;
    if (!rt_cfo_float_dt(c, lg, dt) || !rt_cfo_mul(c, N, V, &n) || !rt_cfo_numel(c, lg, n)) return false;
    if (tg->dtype != DT_I32 && tg->dtype != DT_I64) return rt_cfo_fail(c, "ERR_INVALID_ARG", "targets must be i32 or i64");
    if (!rt_cfo_numel(c, tg, N)) return false;
    if (N > 0 && V == 0) return rt_cfo_fail(c, "ERR_INVALID_ARG", "class dimension must be positive");
    double dloss = 0.0;
    if (dl && !rt_cfo_scalar(c, dl, &dloss)) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.x = lg->host_ptr; a.tgt = tg->host_ptr; a.tdt = tg->dtype; a.ignore = ign;
    a.rows = N; a.cols = V;
    int64_t valid = 0;
    for (int64_t i = 0; i < N; ++i) {
        int64_t t = rt_cfo_target(&a, i);
        if (t == ign) continue;
        if (t < 0 || t >= V) return rt_cfo_fail(c, "ERR_INVALID_ARG", "target index out of range");
        ++valid;
    }
    bool par = rt_cfo_rows_par(N, V);
    if (!bwd) {
        long double stack_part[1024];
        int64_t pbytes = 0;
        if (!rt_cfo_mul(c, N, (int64_t)sizeof(long double), &pbytes)) return false;
        long double *part = N <= 1024 ? stack_part : (long double *)malloc((size_t)pbytes);
        if (!part) return rt_cfo_fail(c, "ERR_OOM", "OOM allocating CE partials");
        RtSlot *o = NULL;
        if (!rt_cfo_alloc(c, dt, 1, false, &o)) {
            if (part != stack_part) free(part);
            return false;
        }
        a.lpart = part;
        rt_cfo_par(c->st, rt_cfo_ce_fwd_k, &a, N, 1, par);
        /* Row losses and their sum stay in long double (range far beyond DBL_MAX), so finite
         * means such as 11 rows of DBL_MAX or (2 * DBL_MAX + 0) / 2 round once, at the end. */
        long double total = 0.0L, lo = INFINITY, hi = -INFINITY;
        bool all_finite = true;
        for (int64_t i = 0; i < N; ++i) {
            total += part[i];
            if (rt_cfo_target(&a, i) == ign) continue;
            if (!isfinite(part[i])) {
                all_finite = false;
            } else {
                if (part[i] < lo) lo = part[i];
                if (part[i] > hi) hi = part[i];
            }
        }
        long double loss = valid > 0 ? total / (long double)valid : 0.0L;
        /* A mean of finite rows lies in [min, max]; clamp away the division's rounding. */
        if (valid > 0 && all_finite && isfinite(loss)) {
            if (loss < lo) loss = lo;
            if (loss > hi) loss = hi;
        }
        if (dt == DT_F32) ((float *)o->host_ptr)[0] = (float)loss;
        else ((double *)o->host_ptr)[0] = (double)loss;
        if (part != stack_part) free(part);
        return true;
    }
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, n, valid == 0, &o)) return false;
    if (valid == 0) return true;
    a.out = o->host_ptr;
    a.f0 = dloss / (double)valid;
    rt_cfo_par(c->st, rt_cfo_ce_bwd_k, &a, N, 1, par);
    return true;
}

static bool rt_cfo_linear(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 7)) return false;
    RtSlot *x = NULL, *w = NULL, *b = NULL;
    int64_t M = 0, N = 0, K = 0, mk = 0, nk = 0, mn = 0;
    if (!rt_cfo_ref(c, 1, &x) || !rt_cfo_ref(c, 2, &w) || !rt_cfo_opt_ref(c, 3, &b) ||
        !rt_cfo_i64(c, 4, 0, &M) || !rt_cfo_i64(c, 5, 0, &N) || !rt_cfo_i64(c, 6, 0, &K)) return false;
    RtDtype dt = x->dtype;
    if (!rt_cfo_float_dt(c, x, dt) || !rt_cfo_float_dt(c, w, dt) ||
        !rt_cfo_mul(c, M, K, &mk) || !rt_cfo_mul(c, N, K, &nk) || !rt_cfo_mul(c, M, N, &mn) ||
        !rt_cfo_numel(c, x, mk) || !rt_cfo_numel(c, w, nk)) return false;
    if (b && (!rt_cfo_float_dt(c, b, dt) || !rt_cfo_numel(c, b, N))) return false;
    /* The f32 GEMM kernels overwrite C; the f64 kernels accumulate into zeroed C. */
    bool zero = mn == 0 || K == 0 || dt != DT_F32;
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, mn, zero, &o)) return false;
    if (mn == 0) return true;
#if defined(__AVX512F__)
    if (dt == DT_F32 && K > 0 && rt_gemm2_f32_covers(M, N, K, false, true)) {
        rt_gemm2_f32_batched(c->st, (const float *)x->host_ptr, (const float *)w->host_ptr,
                             b ? (const float *)b->host_ptr : NULL, (float *)o->host_ptr,
                             1, M, N, K, mk, nk, mn, false, true);
        return true;
    }
#endif
    if (K > 0) rt_gemm_dispatch(c->st, dt, x->host_ptr, w->host_ptr, o->host_ptr, M, N, K, false, true);
    if (b) {
        RtCfoArgs a;
        memset(&a, 0, sizeof(a));
        a.dt = dt; a.out = o->host_ptr; a.b = b->host_ptr; a.cols = N;
        rt_cfo_par(c->st, rt_cfo_bias_k, &a, M, 1, M >= 4 && mn >= RT_CFO_ELEM_PAR_MIN);
    }
    return true;
}

static bool rt_cfo_sum_sq(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 2)) return false;
    RtSlot *x = NULL;
    if (!rt_cfo_ref(c, 1, &x) || !rt_cfo_float_dt(c, x, x->dtype)) return false;
    int64_t n = x->numel;
    int64_t chunk = 8192;
    if ((n + chunk - 1) / chunk > 4096) chunk = (((n + 4095) / 4096) + 15) & ~(int64_t)15;
    int64_t nch = (n + chunk - 1) / chunk;
    double stack_part[512];
    double *part = nch <= 512 ? stack_part : (double *)malloc((size_t)nch * sizeof(double));
    if (!part) return rt_cfo_fail(c, "ERR_OOM", "OOM allocating sum partials");
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, DT_F64, 1, false, &o)) {
        if (part != stack_part) free(part);
        return false;
    }
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = x->dtype; a.x = x->host_ptr; a.rows = n; a.chunk = chunk; a.part = part;
    rt_cfo_par(c->st, rt_cfo_sumsq_k, &a, nch, 1, n >= 4 * RT_CFO_ELEM_PAR_MIN);
    double s = 0.0;
    for (int64_t i = 0; i < nch; ++i) s += part[i];
    ((double *)o->host_ptr)[0] = s;
    if (part != stack_part) free(part);
    return true;
}

/* ADAMW_M (second = false) / ADAMW_V (second = true). */
static bool rt_cfo_adam_mv(RtCfoCtx *c, bool second) {
    if (!rt_cfo_argc(c, 6)) return false;
    RtSlot *mv = NULL, *g = NULL, *nrm = NULL;
    double max_norm = 0.0, beta = 0.0, norm = 0.0;
    if (!rt_cfo_ref(c, 1, &mv) || !rt_cfo_ref(c, 2, &g) || !rt_cfo_opt_ref(c, 3, &nrm) ||
        !rt_cfo_f64(c, 4, &max_norm) || !rt_cfo_f64(c, 5, &beta)) return false;
    RtDtype dt = g->dtype;
    if (!rt_cfo_float_dt(c, g, dt) || !rt_cfo_float_dt(c, mv, dt) || !rt_cfo_numel(c, mv, g->numel)) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    if (nrm) {
        if (!rt_cfo_scalar(c, nrm, &norm)) return false;
        if (!(max_norm >= 0.0)) return rt_cfo_fail(c, "ERR_INVALID_ARG", "max_norm must be non-negative");
        /* optim.aln scale-grad-tree: t-min(1, max / (norm + 1e-6)) with NaN propagation. */
        double r = max_norm / (norm + 1e-6);
        a.f1 = isnan(r) ? r : (r < 1.0 ? r : 1.0);
        a.f2 = 1.0;
    }
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, g->numel, false, &o)) return false;
    a.dt = dt; a.x = mv->host_ptr; a.y = g->host_ptr; a.out = o->host_ptr;
    a.B = second ? 1 : 0; a.f0 = beta;
    rt_cfo_par(c->st, rt_cfo_adam_mv_k, &a, g->numel, 64, g->numel >= RT_CFO_ELEM_PAR_MIN);
    return true;
}

static bool rt_cfo_adam_param(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 9)) return false;
    RtSlot *p = NULL, *m = NULL, *v = NULL;
    double f[5];
    if (!rt_cfo_ref(c, 1, &p) || !rt_cfo_ref(c, 2, &m) || !rt_cfo_ref(c, 3, &v)) return false;
    for (int i = 0; i < 5; ++i) if (!rt_cfo_f64(c, 4 + i, &f[i])) return false;
    RtDtype dt = p->dtype;
    int64_t n = p->numel;
    if (!rt_cfo_float_dt(c, p, dt) || !rt_cfo_float_dt(c, m, dt) || !rt_cfo_float_dt(c, v, dt) ||
        !rt_cfo_numel(c, m, n) || !rt_cfo_numel(c, v, n)) return false;
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, dt, n, false, &o)) return false;
    RtCfoArgs a;
    memset(&a, 0, sizeof(a));
    a.dt = dt; a.x = p->host_ptr; a.y = m->host_ptr; a.z = v->host_ptr; a.out = o->host_ptr;
    a.f0 = f[0]; a.f1 = f[1]; a.f2 = f[2]; a.f3 = f[3]; a.f4 = f[4];
    rt_cfo_par(c->st, rt_cfo_adam_p_k, &a, n, 64, n >= RT_CFO_ELEM_PAR_MIN);
    return true;
}

/* Verb table shared by the dispatcher and is_compute_verb. */
static const char *const rt_cfo_verbs[] = {
    "CPU_RMSNORM_FWD", "CPU_RMSNORM_BWD_DX", "CPU_RMSNORM_BWD_DW",
    "CPU_LAYERNORM_FWD", "CPU_LAYERNORM_BWD_DX",
    "CPU_SOFTMAX_FWD", "CPU_SOFTMAX_BWD",
    "CPU_GELU_TANH_FWD", "CPU_SWIGLU_FWD", "CPU_SWIGLU_BWD_GATE", "CPU_SWIGLU_BWD_UP",
    "CPU_ROPE_NEOX_FWD", "CPU_ROPE_NEOX_BWD",
    "CPU_SDPA_FWD", "CPU_SDPA_BWD_Q", "CPU_SDPA_BWD_KV",
    "CPU_CE_FWD", "CPU_CE_BWD",
    "CPU_LINEAR_BIAS", "CPU_SUM_SQ_F64",
    "CPU_ADAMW_M", "CPU_ADAMW_V", "CPU_ADAMW_PARAM"
};

/* Returns the verb index, or -1 for non-fused verbs. */
static int rt_cpu_fused_verb_index(const char *v) {
    if (!v || strncmp(v, "CPU_", 4) != 0) return -1;
    for (int i = 0; i < (int)(sizeof(rt_cfo_verbs) / sizeof(rt_cfo_verbs[0])); ++i)
        if (strcmp(v, rt_cfo_verbs[i]) == 0) return i;
    return -1;
}

static bool rt_cpu_fused_is_verb(const char *v) {
    return rt_cpu_fused_verb_index(v) >= 0;
}

/* Executes a CPU_* fused verb: returns 0 when toks[0] is not one, 1 on success, -1 on error
 * (errcode/errbuf set, *out_h == 0, no slot leaked). */
static int rt_cpu_fused_exec(RtState *st, char **toks, int ntoks, bool in_batch,
                             const uint64_t *reg_h, int cur_op, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    int idx = rt_cpu_fused_verb_index(ntoks > 0 ? toks[0] : NULL);
    if (idx < 0) return 0;
    RtCfoCtx c = { st, toks, ntoks, in_batch, reg_h, cur_op, out_h, errcode, errbuf, errsz, -1 };
    *out_h = 0;
    if (st->is_cuda) {
        rt_cfo_fail(&c, "ERR_INVALID_ARG", "CPU fused ops are not supported on the CUDA backend");
        return -1;
    }
    bool ok;
    switch (idx) {
        case 0: ok = rt_cfo_norm(&c, 0); break;
        case 1: ok = rt_cfo_norm(&c, 1); break;
        case 2: ok = rt_cfo_norm(&c, 2); break;
        case 3: ok = rt_cfo_norm(&c, 3); break;
        case 4: ok = rt_cfo_norm(&c, 4); break;
        case 5: ok = rt_cfo_softmax(&c, false); break;
        case 6: ok = rt_cfo_softmax(&c, true); break;
        case 7: ok = rt_cfo_elem(&c, 0); break;
        case 8: ok = rt_cfo_elem(&c, 1); break;
        case 9: ok = rt_cfo_elem(&c, 2); break;
        case 10: ok = rt_cfo_elem(&c, 3); break;
        case 11: ok = rt_cfo_rope(&c, false); break;
        case 12: ok = rt_cfo_rope(&c, true); break;
        case 13: ok = rt_cfo_sdpa(&c, 0); break;
        case 14: ok = rt_cfo_sdpa(&c, 1); break;
        case 15: ok = rt_cfo_sdpa(&c, 2); break;
        case 16: ok = rt_cfo_ce(&c, false); break;
        case 17: ok = rt_cfo_ce(&c, true); break;
        case 18: ok = rt_cfo_linear(&c); break;
        case 19: ok = rt_cfo_sum_sq(&c); break;
        case 20: ok = rt_cfo_adam_mv(&c, false); break;
        case 21: ok = rt_cfo_adam_mv(&c, true); break;
        default: ok = rt_cfo_adam_param(&c); break;
    }
    if (!ok) {
        if (c.out_slot > 0) rt_free_slot_idx(st, c.out_slot);
        *out_h = 0;
        return -1;
    }
    return 1;
}

#endif
