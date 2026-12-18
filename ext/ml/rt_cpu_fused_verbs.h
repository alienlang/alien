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
 *   CPU_WPACK            fmt w s|0 n k   (resident inference weight repack; see rt_gemm.h and
 *                        rt_cpu_fused_ops.h; fmt is f32, bf16, q8_vnni, q8_0 or q4_g32; returns a u8 pack)
 *   CPU_POOL_PIN         idle            (pins the pool to the most idle CPUs; returns i64 CPU ids)
 *
 * Handles: every required tensor operand must be a live ref (`0`/`none` are accepted only
 * in the optional slots listed above; w is required for all three RMSNorm verbs). Inputs
 * are read-only and each verb writes a fresh output slot, so passing the same handle for
 * several inputs (self-attention q == k == v, swiglu(x, x), softmax_bwd(y, y)) is valid.
 *
 * Numerics follow lib/ml/ops.aln and optim.aln: normalization statistics are
 * accumulated in f64 and, like norm-accum-dtype, the f32 normalization arithmetic
 * ((x - mean) * rstd * w + b, and both dx formulas) stays in f64 until one final cast.
 * RoPE tables reproduce rope-tables (phase dtype selection, base^(-2k/D)); clipping
 * uses min(1, max_norm / (norm + 1e-6)) in f64 before rounding g * coef to the gradient
 * dtype; AdamW applies the f32-rounded constants in adamw-step's operation order.
 * Cross-entropy evaluates (max - logit[t]) + log(sum exp(x - max)), so a large common
 * logit offset cannot cancel the loss; f64 row losses and their mean use long double.
 * SDPA normalizes probabilities before touching V; a finite-V output column that still
 * overflows (sum p_j = 1 + 1 ulp times values near the max) takes a rare f64 midpoint
 * recompute clamped into [vmin, vmax]. The f32 dK/dV recomputation uses the same subnormal
 * band threshold (flushing exp(d) for d < -104 and preserving exact expf in (-104, -87)) as
 * forward and dQ, so all paths agree bit for bit in the subnormal band (while the runtime
 * 6x64 forward polynomial and BWD_KV polynomial can differ by up to 1 ULP in [-87, 0]); ds is
 * exactly 0 when P == 0 or a valid row sees one key (NaN rows still
 * propagate), and dp, D_i, ds and the dQ/dK accumulators are f64 for f32 inputs and
 * long double for f64 inputs (on AArch64, where long double is binary128 in software,
 * f64 SDPA backward is correspondingly slower).
 *
 * Accumulation contract: CPU_LINEAR_BIAS delegates to rt_gemm2_f32_batched on covered
 * AVX-512 f32 shapes and rt_gemm_dispatch elsewhere, so f32 products accumulate in f32
 * exactly like the GEMM verb, PyTorch/MKL and cuBLAS (the pure tensor.aln evaluator
 * accumulates f32 matmuls in f64; expect ~K * 2^-24 relative differences there). f32 SDPA
 * scores and P @ V also accumulate in f32 lanes; the SDPA backward and all row statistics
 * (norms, softmax/CE sums, sum of squares, RMSNorm dW) accumulate in f64.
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
/* The backward verbs spend several times the forward's work per (query, key) pair, so they
 * leave thread 0 at a quarter of its BH * Sq * Sk * D. */
#define RT_CFO_SDPA_BWD_PAR_WORK 131072.0
#define RT_CFO_ROWS_PAR_MIN_ROWS 16
#define RT_CFO_ROWS_PAR_MIN_ELEMS 131072.0
#define RT_CFO_STACK_SK 512
#define RT_CFO_STACK_D 256
/* RoPE cos/sin entries (f64 slots) kept on the stack: 60 KiB, so the verb's frame stays < 64 KiB. */
#define RT_CFO_ROPE_STACK_TAB 7680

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

/* NaN lanes of v (trap-free on qNaN and sNaN; uses vfpclassps on AVX-512DQ and pure
 * AVX-512F integer bit-screen otherwise). */
static inline __mmask16 rt_cfo_nan_mask_ps(__m512 v, __m512i vabs, __m512i vinf) {
#if defined(__AVX512DQ__)
    (void)vabs;
    (void)vinf;
    return _mm512_fpclass_ps_mask(v, 0x81);
#else
    return _mm512_cmpgt_epi32_mask(_mm512_and_si512(_mm512_castps_si512(v), vabs), vinf);
#endif
}

/* rt_cfo_exp_neg_ps for d without NaN lanes (callers that already returned NaN for a row with
 * a NaN or an infinite max): the plain clamp, since MAXPS raises only on NaN operands. Bit for
 * bit rt_cfo_exp_neg_ps on such d (preserving subnormal f32 exp(d) for -104 < d < -87). */
static inline __m512 rt_cfo_exp_neg_ord_ps(__m512 d) {
    const __m512 lim = _mm512_set1_ps(-87.0f);
    const __m512 lim_sub = _mm512_set1_ps(-104.0f);
    __mmask16 small = _mm512_cmp_ps_mask(d, lim, _CMP_LT_OQ);
    __m512 e = _mm512_mask_mov_ps(rt_avx512_exp_ps(_mm512_max_ps(lim, d)), small, _mm512_setzero_ps());
    __mmask16 sub = (__mmask16)(small & _mm512_cmp_ps_mask(d, lim_sub, _CMP_GT_OQ));
    if (__builtin_expect(sub != 0, 0)) {
        float dt[16], et[16];
        _mm512_storeu_ps(dt, d);
        _mm512_storeu_ps(et, e);
        for (int u = 0; u < 16; ++u) if (sub & (1u << u)) et[u] = expf(dt[u]);
        e = _mm512_loadu_ps(et);
    }
    return e;
}

/* exp(d) for d <= 0 (NaN preserved, d < -104 flushed to 0, -104 < d < -87 exact expf) via rt_avx512_exp_ps, trap-free on qNaN/sNaN. */
static inline __m512 rt_cfo_exp_neg_ps(__m512 d) {
    const __m512 vzero = _mm512_setzero_ps();
    const __m512i vabs_mask = _mm512_set1_epi32(0x7fffffff);
    const __m512i vinf_i = _mm512_set1_epi32(0x7f800000);
    const __m512i v87_i = _mm512_set1_epi32(0x42ae0000);
    const __m512i vm87_i = _mm512_set1_epi32((int)0xc2ae0000u);
    const __m512i vm104_i = _mm512_set1_epi32((int)0xc2d00000u);
    __m512i di = _mm512_castps_si512(d);
    __m512i abits = _mm512_and_si512(di, vabs_mask);
    __mmask16 over = _mm512_cmpgt_epi32_mask(abits, v87_i);
    __m512 e = rt_avx512_exp_ps(_mm512_mask_mov_ps(d, over, vzero));
    __mmask16 nan_m = _mm512_cmpgt_epi32_mask(abits, vinf_i);
    __mmask16 small = _mm512_cmpgt_epu32_mask(di, vm87_i);
    __mmask16 sub = (__mmask16)(small & ~nan_m & _mm512_cmplt_epu32_mask(di, vm104_i));
    e = _mm512_maskz_mov_ps((__mmask16)~small, e);
    if (__builtin_expect(sub != 0, 0)) {
        float dt[16], et[16];
        _mm512_storeu_ps(dt, d);
        _mm512_storeu_ps(et, e);
        for (int u = 0; u < 16; ++u) if (sub & (1u << u)) et[u] = expf(dt[u]);
        e = _mm512_loadu_ps(et);
    }
    return _mm512_mask_mov_ps(e, nan_m, d);
}

/* Stable logistic sigmoid; lanes with g > 87 saturate to 1, g <= -104 saturate to 0,
 * and -104 < g < -87 preserve subnormal expf(g). */
static inline __m512 rt_cfo_sigmoid_ps(__m512 g) {
    const __m512 one = _mm512_set1_ps(1.0f);
    const __m512i vabs = _mm512_set1_epi32(0x7fffffff);
    const __m512i vinf = _mm512_set1_epi32(0x7f800000);
    __m512i gi = _mm512_castps_si512(g);
    __m512 ax = _mm512_castsi512_ps(_mm512_and_si512(gi, vabs));
    __m512 e = rt_cfo_exp_neg_ps(_mm512_sub_ps(_mm512_setzero_ps(), ax));
    __m512 inv = _mm512_div_ps(one, _mm512_add_ps(one, e));
    /* Sign bit from integer bits: Clang lowers _CMP_LT_OQ to signaling vcmpltps on NaN. */
    __mmask16 neg = (__mmask16)(_mm512_cmplt_epi32_mask(gi, _mm512_setzero_si512())
                                & ~rt_cfo_nan_mask_ps(g, vabs, vinf));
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
/* Out-of-line AVX-512F row max for n > 32 so the inline n <= 32 fast path stays compact in callers. */
static __attribute__((noinline)) float rt_cfo_rowmax_f32_avx512_long(const float *x, int64_t n, bool *has_nan) {
    const __m512 ninf = _mm512_set1_ps(-INFINITY);
    const __m512i vabs = _mm512_set1_epi32(0x7fffffff);
    const __m512i vinf = _mm512_set1_epi32(0x7f800000);
    if (n <= 48) {
        __m512 v0 = _mm512_loadu_ps(x);
        __m512 v1 = _mm512_loadu_ps(x + 16);
        __m512 v2 = _mm512_loadu_ps(x + n - 16);
        __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) |
                                   rt_cfo_nan_mask_ps(v1, vabs, vinf) |
                                   rt_cfo_nan_mask_ps(v2, vabs, vinf));
        if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
        *has_nan = false;
        return _mm512_reduce_max_ps(_mm512_max_ps(_mm512_max_ps(v0, v1), v2));
    }
    if (n <= 64) {
        __m512 v0 = _mm512_loadu_ps(x);
        __m512 v1 = _mm512_loadu_ps(x + 16);
        __m512 v2 = _mm512_loadu_ps(x + 32);
        __m512 v3 = _mm512_loadu_ps(x + n - 16);
        __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) |
                                   rt_cfo_nan_mask_ps(v1, vabs, vinf) |
                                   rt_cfo_nan_mask_ps(v2, vabs, vinf) |
                                   rt_cfo_nan_mask_ps(v3, vabs, vinf));
        if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
        *has_nan = false;
        return _mm512_reduce_max_ps(_mm512_max_ps(_mm512_max_ps(v0, v1), _mm512_max_ps(v2, v3)));
    }
    __m512 vm0 = ninf, vm1 = ninf;
    int64_t j = 0;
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
    int64_t rem = n - j;
    if (rem > 0) {
        const float *p = x + j;
        if (rem <= 16) {
            __m512 v0 = _mm512_loadu_ps(x + n - 16);
            if (__builtin_expect(rt_cfo_nan_mask_ps(v0, vabs, vinf) != 0, 0)) { *has_nan = true; return (float)NAN; }
            vm0 = _mm512_max_ps(vm0, v0);
        } else if (rem <= 32) {
            __m512 v0 = _mm512_loadu_ps(p);
            __m512 v1 = _mm512_loadu_ps(x + n - 16);
            __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) | rt_cfo_nan_mask_ps(v1, vabs, vinf));
            if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
            vm0 = _mm512_max_ps(vm0, v0);
            vm1 = _mm512_max_ps(vm1, v1);
        } else if (rem <= 48) {
            __m512 v0 = _mm512_loadu_ps(p);
            __m512 v1 = _mm512_loadu_ps(p + 16);
            __m512 v2 = _mm512_loadu_ps(x + n - 16);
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
            __m512 v3 = _mm512_loadu_ps(x + n - 16);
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
    return _mm512_reduce_max_ps(_mm512_max_ps(vm0, vm1));
}
#elif defined(__AVX2__) && defined(__clang__)
/* Out-of-line AVX2 row max for n > 8 on Clang (kept noinline so short rows stay compact). */
static __attribute__((noinline)) float rt_cfo_rowmax_f32_avx2(const float *x, int64_t n, bool *has_nan) {
    const __m256i v7fff = _mm256_set1_epi32(0x7fffffff);
    const __m256i vinf = _mm256_set1_epi32(0x7f800000);
    __m256 vm0 = _mm256_set1_ps(-INFINITY), vm1 = vm0;
    int64_t j = 0;
    if (n <= 16) {
        __m256 v0 = _mm256_loadu_ps(x);
        __m256 v1 = _mm256_loadu_ps(x + n - 8);
        __m256i am = _mm256_max_epi32(_mm256_and_si256(_mm256_castps_si256(v0), v7fff),
                                      _mm256_and_si256(_mm256_castps_si256(v1), v7fff));
        if (__builtin_expect(_mm256_movemask_epi8(_mm256_cmpgt_epi32(am, vinf)) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __asm__("" : "+x"(v0), "+x"(v1));
        vm0 = _mm256_max_ps(v0, v1);
    } else {
        for (; j + 16 <= n; j += 16) {
            __m256 v0 = _mm256_loadu_ps(x + j);
            __m256 v1 = _mm256_loadu_ps(x + j + 8);
            __m256i am = _mm256_max_epi32(_mm256_and_si256(_mm256_castps_si256(v0), v7fff),
                                          _mm256_and_si256(_mm256_castps_si256(v1), v7fff));
            if (__builtin_expect(_mm256_movemask_epi8(_mm256_cmpgt_epi32(am, vinf)) != 0, 0)) {
                *has_nan = true;
                return (float)NAN;
            }
            __asm__("" : "+x"(v0), "+x"(v1));
            vm0 = _mm256_max_ps(vm0, v0);
            vm1 = _mm256_max_ps(vm1, v1);
        }
        if (j < n) {
            __m256 v0 = _mm256_loadu_ps(x + n - 8);
            __m256 v1 = (n - j > 8) ? _mm256_loadu_ps(x + j) : v0;
            __m256i am = _mm256_max_epi32(_mm256_and_si256(_mm256_castps_si256(v0), v7fff),
                                          _mm256_and_si256(_mm256_castps_si256(v1), v7fff));
            if (__builtin_expect(_mm256_movemask_epi8(_mm256_cmpgt_epi32(am, vinf)) != 0, 0)) {
                *has_nan = true;
                return (float)NAN;
            }
            __asm__("" : "+x"(v0), "+x"(v1));
            vm0 = _mm256_max_ps(vm0, v0);
            vm1 = _mm256_max_ps(vm1, v1);
        }
        vm0 = _mm256_max_ps(vm0, vm1);
    }
    __m128 m4 = _mm_max_ps(_mm256_castps256_ps128(vm0), _mm256_extractf128_ps(vm0, 1));
    m4 = _mm_max_ps(m4, _mm_movehl_ps(m4, m4));
    m4 = _mm_max_ss(m4, _mm_shuffle_ps(m4, m4, 1));
    *has_nan = false;
    return _mm_cvtss_f32(m4);
}
#elif defined(__SSE2__)
/* Out-of-line 4x-unrolled 128-bit row max for n >= 16 (no vzeroupper, so GCC IPA-RA never spills callers). */
static __attribute__((noinline)) float rt_cfo_rowmax_f32_sse2(const float *x, int64_t n, bool *has_nan) {
    const __m128i v7fff = _mm_set1_epi32(0x7fffffff);
    const __m128i vinf = _mm_set1_epi32(0x7f800000);
    __m128 vm0 = _mm_set1_ps(-INFINITY), vm1 = vm0, vm2 = vm0, vm3 = vm0;
    int64_t j = 0;
    for (; j + 16 <= n; j += 16) {
        __m128 v0 = _mm_loadu_ps(x + j);
        __m128 v1 = _mm_loadu_ps(x + j + 4);
        __m128 v2 = _mm_loadu_ps(x + j + 8);
        __m128 v3 = _mm_loadu_ps(x + j + 12);
        __m128i a0 = _mm_and_si128(_mm_castps_si128(v0), v7fff);
        __m128i a1 = _mm_and_si128(_mm_castps_si128(v1), v7fff);
        __m128i a2 = _mm_and_si128(_mm_castps_si128(v2), v7fff);
        __m128i a3 = _mm_and_si128(_mm_castps_si128(v3), v7fff);
#if defined(__SSE4_1__)
        __m128i nm = _mm_cmpgt_epi32(_mm_max_epi32(_mm_max_epi32(a0, a1), _mm_max_epi32(a2, a3)), vinf);
#else
        __m128i nm = _mm_or_si128(_mm_or_si128(_mm_cmpgt_epi32(a0, vinf), _mm_cmpgt_epi32(a1, vinf)),
                                  _mm_or_si128(_mm_cmpgt_epi32(a2, vinf), _mm_cmpgt_epi32(a3, vinf)));
#endif
        if (__builtin_expect(_mm_movemask_epi8(nm) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __asm__("" : "+x"(v0), "+x"(v1), "+x"(v2), "+x"(v3));
        vm0 = _mm_max_ps(vm0, v0);
        vm1 = _mm_max_ps(vm1, v1);
        vm2 = _mm_max_ps(vm2, v2);
        vm3 = _mm_max_ps(vm3, v3);
    }
    if (j < n) {
        int64_t rem = n - j;
        __m128 v0 = _mm_loadu_ps(x + n - 4);
        __m128 v1 = (rem > 4) ? _mm_loadu_ps(x + j) : v0;
        __m128 v2 = (rem > 8) ? _mm_loadu_ps(x + j + 4) : v0;
        __m128 v3 = (rem > 12) ? _mm_loadu_ps(x + j + 8) : v0;
        __m128i a0 = _mm_and_si128(_mm_castps_si128(v0), v7fff);
        __m128i a1 = _mm_and_si128(_mm_castps_si128(v1), v7fff);
        __m128i a2 = _mm_and_si128(_mm_castps_si128(v2), v7fff);
        __m128i a3 = _mm_and_si128(_mm_castps_si128(v3), v7fff);
#if defined(__SSE4_1__)
        __m128i nm = _mm_cmpgt_epi32(_mm_max_epi32(_mm_max_epi32(a0, a1), _mm_max_epi32(a2, a3)), vinf);
#else
        __m128i nm = _mm_or_si128(_mm_or_si128(_mm_cmpgt_epi32(a0, vinf), _mm_cmpgt_epi32(a1, vinf)),
                                  _mm_or_si128(_mm_cmpgt_epi32(a2, vinf), _mm_cmpgt_epi32(a3, vinf)));
#endif
        if (__builtin_expect(_mm_movemask_epi8(nm) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __asm__("" : "+x"(v0), "+x"(v1), "+x"(v2), "+x"(v3));
        vm0 = _mm_max_ps(vm0, v0);
        vm1 = _mm_max_ps(vm1, v1);
        vm2 = _mm_max_ps(vm2, v2);
        vm3 = _mm_max_ps(vm3, v3);
    }
    vm0 = _mm_max_ps(_mm_max_ps(vm0, vm1), _mm_max_ps(vm2, vm3));
    vm0 = _mm_max_ps(vm0, _mm_movehl_ps(vm0, vm0));
    vm0 = _mm_max_ss(vm0, _mm_shuffle_ps(vm0, vm0, 1));
    *has_nan = false;
    return _mm_cvtss_f32(vm0);
}
#else
/* Out-of-line portable row max for long rows so short rows stay compact and inline cleanly in callers. */
static __attribute__((noinline)) float rt_cfo_rowmax_f32_port_long(const float *x, int64_t n, bool *has_nan) {
#if defined(__GNUC__) || defined(__clang__)
    if (n <= 256) {
        uint32_t nan_acc = 0;
        const float * __restrict__ px = x;
        for (int64_t k = 0; k < n; ++k) {
            uint32_t u;
            memcpy(&u, px + k, sizeof u);
            nan_acc |= (u & 0x7fffffffu) + 0x007fffffu;
        }
        if (__builtin_expect((nan_acc >> 31) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __asm__("" : "+r"(px));
        float m0 = px[0], m1 = px[1], m2 = px[2], m3 = px[3];
        int64_t k = 4;
        for (; k + 4 <= n; k += 4) {
            float v0 = px[k], v1 = px[k + 1], v2 = px[k + 2], v3 = px[k + 3];
            m0 = v0 > m0 ? v0 : m0;
            m1 = v1 > m1 ? v1 : m1;
            m2 = v2 > m2 ? v2 : m2;
            m3 = v3 > m3 ? v3 : m3;
        }
        m0 = m1 > m0 ? m1 : m0;
        m2 = m3 > m2 ? m3 : m2;
        m0 = m2 > m0 ? m2 : m0;
        for (; k < n; ++k) {
            float v = px[k];
            m0 = v > m0 ? v : m0;
        }
        *has_nan = false;
        return m0;
    }
    float m = -INFINITY;
    for (int64_t j0 = 0; j0 < n; ) {
        int64_t chunk = (n - j0 > 256) ? 256 : (n - j0);
        uint32_t nan_acc = 0;
        const float * __restrict__ px = x + j0;
        for (int64_t k = 0; k < chunk; ++k) {
            uint32_t u;
            memcpy(&u, px + k, sizeof u);
            nan_acc |= (u & 0x7fffffffu) + 0x007fffffu;
        }
        if (__builtin_expect((nan_acc >> 31) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __asm__("" : "+r"(px));
        float m0 = -INFINITY, m1 = -INFINITY, m2 = -INFINITY, m3 = -INFINITY;
        int64_t k = 0;
        for (; k + 4 <= chunk; k += 4) {
            float v0 = px[k], v1 = px[k + 1], v2 = px[k + 2], v3 = px[k + 3];
            m0 = v0 > m0 ? v0 : m0;
            m1 = v1 > m1 ? v1 : m1;
            m2 = v2 > m2 ? v2 : m2;
            m3 = v3 > m3 ? v3 : m3;
        }
        m0 = m1 > m0 ? m1 : m0;
        m2 = m3 > m2 ? m3 : m2;
        m0 = m2 > m0 ? m2 : m0;
        for (; k < chunk; ++k) {
            float v = px[k];
            m0 = v > m0 ? v : m0;
        }
        if (j0 == 0 || m0 > m) m = m0;
        j0 += chunk;
    }
    *has_nan = false;
    return m;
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
#endif

/* Row max that also reports whether any element is NaN (trap-free on qNaN/sNaN across
 * every compiler/ISA; early-exits on NaN before unmasked SIMD vmaxps, using vfpclassps
 * on AVX-512DQ and pure integer bit-screen otherwise). */
static inline float rt_cfo_rowmax_f32(const float *x, int64_t n, bool *has_nan) {
    if (n <= 0) {
        *has_nan = false;
        return -INFINITY;
    }
#if defined(__AVX512F__)
    const __m512 ninf = _mm512_set1_ps(-INFINITY);
    const __m512i vabs = _mm512_set1_epi32(0x7fffffff);
    const __m512i vinf = _mm512_set1_epi32(0x7f800000);
    if (n <= 16) {
        __m512 v0 = (n == 16) ? _mm512_loadu_ps(x) : _mm512_mask_loadu_ps(ninf, rt_cfo_m16(n), x);
        if (__builtin_expect(rt_cfo_nan_mask_ps(v0, vabs, vinf) != 0, 0)) { *has_nan = true; return (float)NAN; }
        *has_nan = false;
        return _mm512_reduce_max_ps(v0);
    }
    if (n <= 32) {
        __m512 v0 = _mm512_loadu_ps(x);
        __m512 v1 = (n == 32) ? _mm512_loadu_ps(x + 16) : _mm512_loadu_ps(x + n - 16);
        __mmask16 nm = (__mmask16)(rt_cfo_nan_mask_ps(v0, vabs, vinf) | rt_cfo_nan_mask_ps(v1, vabs, vinf));
        if (__builtin_expect(nm != 0, 0)) { *has_nan = true; return (float)NAN; }
        *has_nan = false;
        return _mm512_reduce_max_ps(_mm512_max_ps(v0, v1));
    }
    return rt_cfo_rowmax_f32_avx512_long(x, n, has_nan);
#else
    if (n == 1) {
        uint32_t u;
        memcpy(&u, x, sizeof u);
        if (__builtin_expect((u & 0x7fffffffu) > 0x7f800000u, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        *has_nan = false;
        return x[0];
    }
#if defined(__SSE2__)
    if (n < 4) {
        const __m128i v7fff = _mm_set1_epi32(0x7fffffff);
        const __m128i vinf = _mm_set1_epi32(0x7f800000);
        __m128i v0 = _mm_loadl_epi64((const __m128i *)(const void *)x);
        if (n == 2) {
            if (__builtin_expect(_mm_movemask_epi8(_mm_cmpgt_epi32(_mm_and_si128(v0, v7fff), vinf)) != 0, 0)) {
                *has_nan = true;
                return (float)NAN;
            }
            __m128 f0 = _mm_castsi128_ps(v0);
            __asm__("" : "+x"(f0));
            *has_nan = false;
            return _mm_cvtss_f32(_mm_max_ss(f0, _mm_shuffle_ps(f0, f0, 1)));
        }
        __m128i v2 = _mm_castps_si128(_mm_load_ss(x + 2));
#if defined(__SSE4_1__)
        __m128i nm = _mm_cmpgt_epi32(_mm_max_epi32(_mm_and_si128(v0, v7fff), _mm_and_si128(v2, v7fff)), vinf);
#else
        __m128i nm = _mm_or_si128(_mm_cmpgt_epi32(_mm_and_si128(v0, v7fff), vinf),
                                  _mm_cmpgt_epi32(_mm_and_si128(v2, v7fff), vinf));
#endif
        if (__builtin_expect(_mm_movemask_epi8(nm) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __m128 f0 = _mm_castsi128_ps(v0), f2 = _mm_castsi128_ps(v2);
        __asm__("" : "+x"(f0), "+x"(f2));
        *has_nan = false;
        return _mm_cvtss_f32(_mm_max_ss(_mm_max_ss(f0, _mm_shuffle_ps(f0, f0, 1)), f2));
    }
    if (n < 16) {
        const __m128i v7fff = _mm_set1_epi32(0x7fffffff);
        const __m128i vinf = _mm_set1_epi32(0x7f800000);
        __m128 vm;
        if (n <= 8) {
            __m128 v0 = _mm_loadu_ps(x);
            __m128 v1 = _mm_loadu_ps(x + n - 4);
#if defined(__SSE4_1__)
            __m128i nm = _mm_cmpgt_epi32(_mm_max_epi32(_mm_and_si128(_mm_castps_si128(v0), v7fff),
                                                       _mm_and_si128(_mm_castps_si128(v1), v7fff)), vinf);
#else
            __m128i nm = _mm_or_si128(_mm_cmpgt_epi32(_mm_and_si128(_mm_castps_si128(v0), v7fff), vinf),
                                      _mm_cmpgt_epi32(_mm_and_si128(_mm_castps_si128(v1), v7fff), vinf));
#endif
            if (__builtin_expect(_mm_movemask_epi8(nm) != 0, 0)) { *has_nan = true; return (float)NAN; }
            __asm__("" : "+x"(v0), "+x"(v1));
            vm = _mm_max_ps(v0, v1);
        } else {
            __m128 v0 = _mm_loadu_ps(x);
            __m128 v1 = _mm_loadu_ps(x + 4);
            __m128 v2 = (n > 12) ? _mm_loadu_ps(x + 8) : v0;
            __m128 v3 = _mm_loadu_ps(x + n - 4);
#if defined(__SSE4_1__)
            __m128i m01 = _mm_max_epi32(_mm_and_si128(_mm_castps_si128(v0), v7fff),
                                        _mm_and_si128(_mm_castps_si128(v1), v7fff));
            __m128i m23 = _mm_max_epi32(_mm_and_si128(_mm_castps_si128(v2), v7fff),
                                        _mm_and_si128(_mm_castps_si128(v3), v7fff));
            __m128i nm = _mm_cmpgt_epi32(_mm_max_epi32(m01, m23), vinf);
#else
            __m128i nm = _mm_or_si128(
                _mm_or_si128(_mm_cmpgt_epi32(_mm_and_si128(_mm_castps_si128(v0), v7fff), vinf),
                             _mm_cmpgt_epi32(_mm_and_si128(_mm_castps_si128(v1), v7fff), vinf)),
                _mm_or_si128(_mm_cmpgt_epi32(_mm_and_si128(_mm_castps_si128(v2), v7fff), vinf),
                             _mm_cmpgt_epi32(_mm_and_si128(_mm_castps_si128(v3), v7fff), vinf)));
#endif
            if (__builtin_expect(_mm_movemask_epi8(nm) != 0, 0)) { *has_nan = true; return (float)NAN; }
            __asm__("" : "+x"(v0), "+x"(v1), "+x"(v2), "+x"(v3));
            vm = _mm_max_ps(_mm_max_ps(v0, v1), _mm_max_ps(v2, v3));
        }
        vm = _mm_max_ps(vm, _mm_movehl_ps(vm, vm));
        vm = _mm_max_ss(vm, _mm_shuffle_ps(vm, vm, 1));
        *has_nan = false;
        return _mm_cvtss_f32(vm);
    }
#if defined(__AVX2__) && defined(__clang__)
    return rt_cfo_rowmax_f32_avx2(x, n, has_nan);
#else
    return rt_cfo_rowmax_f32_sse2(x, n, has_nan);
#endif
#else
#if defined(__GNUC__) && !defined(__clang__)
    if (n <= 16) {
        uint32_t nan_acc = 0;
        const float * __restrict__ px = x;
        for (int64_t k = 0; k < n; ++k) {
            uint32_t u;
            memcpy(&u, px + k, sizeof u);
            nan_acc |= (u & 0x7fffffffu) + 0x007fffffu;
        }
        if (__builtin_expect((nan_acc >> 31) != 0, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        __asm__("" : "+r"(px));
        if (n < 8) {
            float m = px[0];
            for (int64_t k = 1; k < n; ++k) {
                float v = px[k];
                m = v > m ? v : m;
            }
            *has_nan = false;
            return m;
        }
        float m0 = px[0], m1 = px[1], m2 = px[2], m3 = px[3];
        int64_t k = 4;
        for (; k + 4 <= n; k += 4) {
            float v0 = px[k], v1 = px[k + 1], v2 = px[k + 2], v3 = px[k + 3];
            m0 = v0 > m0 ? v0 : m0;
            m1 = v1 > m1 ? v1 : m1;
            m2 = v2 > m2 ? v2 : m2;
            m3 = v3 > m3 ? v3 : m3;
        }
        m0 = m1 > m0 ? m1 : m0;
        m2 = m3 > m2 ? m3 : m2;
        m0 = m2 > m0 ? m2 : m0;
        for (; k < n; ++k) {
            float v = px[k];
            m0 = v > m0 ? v : m0;
        }
        *has_nan = false;
        return m0;
    }
    return rt_cfo_rowmax_f32_port_long(x, n, has_nan);
#else
    if (n < 8) {
        uint32_t u0;
        memcpy(&u0, x, sizeof u0);
        if (__builtin_expect((u0 & 0x7fffffffu) > 0x7f800000u, 0)) {
            *has_nan = true;
            return (float)NAN;
        }
        float m = x[0];
        for (int64_t j = 1; j < n; ++j) {
            uint32_t u;
            memcpy(&u, x + j, sizeof u);
            if (__builtin_expect((u & 0x7fffffffu) > 0x7f800000u, 0)) {
                *has_nan = true;
                return (float)NAN;
            }
            float v = x[j];
#if defined(__aarch64__)
            __asm__("" : "+w"(v));
#elif defined(__x86_64__) || defined(__SSE__)
            __asm__("" : "+x"(v));
#elif defined(__GNUC__) || defined(__clang__)
            __asm__("" : "+g"(v));
#endif
            if (v > m) m = v;
        }
        *has_nan = false;
        return m;
    }
    return rt_cfo_rowmax_f32_port_long(x, n, has_nan);
#endif
#endif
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
    /* Every caller has returned NaN for a row with a NaN or an infinite max (x - m has no NaN). */
#if defined(__AVX512F__)
    __m512d a0 = _mm512_setzero_pd(), a1 = _mm512_setzero_pd();
    __m512 vm = _mm512_set1_ps(m);
    int64_t j = 0;
    for (; j + 16 <= n; j += 16) {
        __m512 ev = rt_cfo_exp_neg_ord_ps(_mm512_sub_ps(_mm512_loadu_ps(x + j), vm));
        if (e) _mm512_storeu_ps(e + j, ev);
        a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(ev));
        a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(ev));
    }
    if (j < n) {
        /* Masked-off tail lanes take m, so they evaluate exp(0) instead of exp(0 - m), which
         * raises FE_OVERFLOW / FE_INVALID when m is very negative; they are zeroed after. */
        __mmask16 k = rt_cfo_m16(n - j);
        __m512 ev = _mm512_maskz_mov_ps(k, rt_cfo_exp_neg_ord_ps(_mm512_sub_ps(_mm512_mask_loadu_ps(vm, k, x + j), vm)));
        if (e) _mm512_mask_storeu_ps(e + j, k, ev);
        a0 = _mm512_add_pd(a0, rt_cfo_lo_pd(ev));
        a1 = _mm512_add_pd(a1, rt_cfo_hi_pd(ev));
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(a0, a1));
#else
    double s = 0.0;
    for (int64_t j = 0; j < n; ++j) {
        float d = x[j] - m;
        float v = d < -104.0f ? 0.0f : expf(d);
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
    return d < -104.0f ? 0.0f : expf(d);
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
    if (a->dt == DT_F32) {
        for (int64_t r = r0; r < r1; ++r) {
            bool nn = false;
            const float *x = (const float *)a->x + r * C;
            float *y = (float *)a->out + r * C;
            float m = rt_cfo_rowmax_f32(x, C, &nn);
            if (nn || isinf(m)) { rt_cfo_fill_f32(y, C, (float)NAN); continue; }
            double s = rt_cfo_exp_sub_f32(x, y, C, m);
            rt_cfo_scale_f32(y, (float)(1.0 / s), C);
        }
    } else {
        for (int64_t r = r0; r < r1; ++r) {
            bool nn = false;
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
/* Scaled scores of keys K[0..nv) (1 <= nv <= 16, rows of D floats) in lanes 0..nv-1: each key's
 * dot lanes are exactly rt_cfo_fdot_lanes_f32's, reduced by rt_cfo_hsum16_ps, so every score
 * equals rt_cfo_fdot_f32 * scale. Lanes nv..15 repeat key 0's dot lanes (and so its score). Every
 * lane is then a real key's dot times the scale, so this multiply and the caller's unmasked
 * probability arithmetic only repeat operations the per-key loop performs for key 0 (a trapping
 * daemon sees nothing new even where a compiler computes lanes the caller later discards). */
static inline __m512 rt_cfo_sdpa_score16dup_f32(const float *q, const float *K, int64_t D, int64_t nv,
                                                __m512 vsc) {
    __m512 v[16];
    const __m512 z = _mm512_setzero_ps();
    /* Slot u holds key 4 * (u & 3) + (u >> 2): key 0 is slot 0, computed first. */
    if (D <= 16) {
        __mmask16 m = rt_cfo_m16(D);
        __m512 qv = _mm512_maskz_loadu_ps(m, q);
        v[0] = _mm512_add_ps(_mm512_fmadd_ps(qv, _mm512_maskz_loadu_ps(m, K), z), z);
        for (int u = 1; u < 16; ++u) {
            int64_t t = 4 * (u & 3) + (u >> 2);
            v[u] = t < nv ? _mm512_add_ps(_mm512_fmadd_ps(qv, _mm512_maskz_loadu_ps(m, K + t * D), z), z) : v[0];
        }
    } else {
        v[0] = rt_cfo_fdot_lanes_f32(q, K, D);
        for (int u = 1; u < 16; ++u) {
            int64_t t = 4 * (u & 3) + (u >> 2);
            v[u] = t < nv ? rt_cfo_fdot_lanes_f32(q, K + t * D, D) : v[0];
        }
    }
    return _mm512_mul_ps(rt_cfo_hsum16_ps(v), vsc);
}

/* rt_cfo_sdpa_score16dup_f32's scores with lanes nk..15 set to +0 (1 <= nk <= 16). The zeros are
 * blended in after the scale multiply, which runs on the duplicated lanes: a masked multiply can
 * run on every lane once compiled (Clang -O1 emits it unmasked), and 0 * an infinite scale would
 * raise FE_INVALID where no per-key score does. */
static inline __m512 rt_cfo_sdpa_score16_f32(const float *q, const float *K, int64_t D, int64_t nk,
                                             __m512 vsc) {
    return _mm512_maskz_mov_ps(rt_cfo_m16(nk), rt_cfo_sdpa_score16dup_f32(q, K, D, nk, vsc));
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
            if (__builtin_expect(rt_cfo_nan_mask_ps(v, vabs_mask, vinf_i) != 0, 0)) {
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
            __m512 ev = _mm512_maskz_mov_ps(k, rt_cfo_exp_neg_ord_ps(_mm512_sub_ps(_mm512_mask_mov_ps(vmb, k, s[b]), vmb)));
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
            if (__builtin_expect(rt_cfo_nan_mask_ps(v, vabs_mask, vinf_i) != 0, 0)) {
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
            __m512 ev = _mm512_maskz_mov_ps(k, rt_cfo_exp_neg_ord_ps(_mm512_sub_ps(_mm512_mask_mov_ps(vmb, k, s[b]), vmb)));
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
    /* Finiteness first: a compiler may hoist the min / max (MINSD / MAXSD raise FE_INVALID on a
     * quiet NaN) above a check in the same loop. */
    for (int64_t j = 0; j < jn; ++j) {
        double v = f32 ? (double)((const float *)V)[j * D + d] : ((const double *)V)[j * D + d];
        if (!isfinite(v)) return fast;
    }
    double vmin = INFINITY, vmax = -INFINITY;
    for (int64_t j = 0; j < jn; ++j) {
        double v = f32 ? (double)((const float *)V)[j * D + d] : ((const double *)V)[j * D + d];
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

/* Keeps a short scalar loop scalar. Clang otherwise folds its tail into masked vectors whose
 * arithmetic still runs on every lane (an FP-trapping daemon would see the masked-off lanes);
 * GCC keeps trapping arithmetic out of masked lanes under its default -ftrapping-math. */
#if defined(__clang__)
#define RT_CFO_NO_VECTORIZE _Pragma("clang loop vectorize(disable) interleave(disable)")
#else
#define RT_CFO_NO_VECTORIZE
#endif

/* Eight _mm512_reduce_add_pd reductions at once with that intrinsic's pairing at every level
 * (lane l + lane l + 4, then l + l + 2, then lane 0 + lane 1, upper half plus lower half like
 * GCC's expansion): lane t of the result reduces v[(t >> 1) + 4 * (t & 1)]. */
static inline __m512d rt_cfo_hsum8_pd(const __m512d v[8]) {
    __m512d s1[4], s2[2];
    for (int p = 0; p < 4; ++p) {
        __m512d x = v[2 * p], y = v[2 * p + 1];
        s1[p] = _mm512_add_pd(_mm512_shuffle_f64x2(x, y, 0xEE), _mm512_shuffle_f64x2(x, y, 0x44));
    }
    for (int q = 0; q < 2; ++q) {
        __m512d x = s1[2 * q], y = s1[2 * q + 1];
        s2[q] = _mm512_add_pd(_mm512_shuffle_f64x2(x, y, 0xDD), _mm512_shuffle_f64x2(x, y, 0x88));
    }
    return _mm512_add_pd(_mm512_unpacklo_pd(s2[0], s2[1]), _mm512_unpackhi_pd(s2[0], s2[1]));
}

/* rt_cfo_ddot_f32(a, b[t], n) for the eight rows b[t] in lanes 0..7, bit for bit: every row keeps
 * that helper's two f64 FMA chains over 16-float chunks (masked loads only on the n % 16 tail)
 * and rt_cfo_hsum8_pd reduces each a0 + a1 with _mm512_reduce_add_pd's pairing. No lane is
 * masked: a caller with fewer than eight rows repeats one of them in the spare slots and ignores
 * those lanes, so every operation here is one the per-row helper performs on the same data (an
 * FP-trapping daemon sees no new exception, whatever the compiler does with masks). */
static inline __m512d rt_cfo_ddot8_f32(const float *a, const float *const b[8], int64_t n) {
    __m512d lo[8], hi[8], v[8];
    for (int t = 0; t < 8; ++t) {
        lo[t] = _mm512_setzero_pd();
        hi[t] = _mm512_setzero_pd();
    }
    int64_t n16 = n & ~(int64_t)15, j = 0;
    for (; j < n16; j += 16) {
        __m512d al = _mm512_cvtps_pd(_mm256_loadu_ps(a + j));
        __m512d ah = _mm512_cvtps_pd(_mm256_loadu_ps(a + j + 8));
        for (int t = 0; t < 8; ++t) {
            lo[t] = _mm512_fmadd_pd(al, _mm512_cvtps_pd(_mm256_loadu_ps(b[t] + j)), lo[t]);
            hi[t] = _mm512_fmadd_pd(ah, _mm512_cvtps_pd(_mm256_loadu_ps(b[t] + j + 8)), hi[t]);
        }
    }
    if (j < n) {
        __mmask16 m = rt_cfo_m16(n - j);
        __m512 va = _mm512_maskz_loadu_ps(m, a + j);
        __m512d al = rt_cfo_lo_pd(va), ah = rt_cfo_hi_pd(va);
        for (int t = 0; t < 8; ++t) {
            __m512 vb = _mm512_maskz_loadu_ps(m, b[t] + j);
            lo[t] = _mm512_fmadd_pd(al, rt_cfo_lo_pd(vb), lo[t]);
            hi[t] = _mm512_fmadd_pd(ah, rt_cfo_hi_pd(vb), hi[t]);
        }
    }
    for (int t = 0; t < 8; ++t) v[(t >> 1) + 4 * (t & 1)] = _mm512_add_pd(lo[t], hi[t]);
    return rt_cfo_hsum8_pd(v);
}

/* Stores the f64 accumulator pair (lo, hi) of 16 columns as f32 through mask m. */
static inline void rt_cfo_store_pd2(float *o, __m512d lo, __m512d hi, __mmask16 m) {
    _mm512_mask_storeu_ps(o, m, rt_cfo_join_ps(lo, hi));
}

/* One accumulation pass of the SDPA backward over nr rows of coefficients: for the NU <= 4
 * consecutive outputs u (coefficients coef[r * cst + u], active when bit u of act[r] >> ab is
 * set) the 16 * NC columns d0.. of X row xr(r) are folded in ascending r as acc_u += coef * x,
 * one f64 FMA per element (rt_cfo_daxpy_f32's whole 16-column chunks), and stored rounded to
 * f32 at o + u * D. A row with no active output is not read; outputs past NU are not compiled
 * in, so a short block pays only for its own rows. */
#define RT_CFO_BWD_FMA4(U, C)                                                   \
    a##U##C##l = _mm512_mask3_fmadd_pd(c##U, x##C##l, a##U##C##l, k##U);        \
    a##U##C##h = _mm512_mask3_fmadd_pd(c##U, x##C##h, a##U##C##h, k##U)
#define RT_CFO_BWD_PASS(NC, NU)                                                 \
    do {                                                                        \
        __m512d a00l = z, a00h = z, a01l = z, a01h = z, a10l = z, a10h = z, a11l = z, a11h = z; \
        __m512d a20l = z, a20h = z, a21l = z, a21h = z, a30l = z, a30h = z, a31l = z, a31h = z; \
        for (int64_t r = 0; r < nr; ++r) {                                      \
            unsigned bits = ((unsigned)act[r] >> ab) & ((1u << (NU)) - 1u);     \
            if (!bits) continue;                                                \
            const float *xp = xr + r * xst + d0;                                \
            const double *cr = coef + r * cst;                                  \
            __mmask8 k0 = (bits & 1u) ? 0xFF : 0, k1 = (bits & 2u) ? 0xFF : 0;  \
            __mmask8 k2 = (bits & 4u) ? 0xFF : 0, k3 = (bits & 8u) ? 0xFF : 0;  \
            __m512d c0 = _mm512_set1_pd(cr[0]);                                 \
            __m512d c1 = (NU) > 1 ? _mm512_set1_pd(cr[1]) : z;                  \
            __m512d c2 = (NU) > 2 ? _mm512_set1_pd(cr[2]) : z;                  \
            __m512d c3 = (NU) > 3 ? _mm512_set1_pd(cr[3]) : z;                  \
            __m512d x0l = _mm512_cvtps_pd(_mm256_loadu_ps(xp));                 \
            __m512d x0h = _mm512_cvtps_pd(_mm256_loadu_ps(xp + 8));             \
            RT_CFO_BWD_FMA4(0, 0);                                              \
            if ((NU) > 1) { RT_CFO_BWD_FMA4(1, 0); }                            \
            if ((NU) > 2) { RT_CFO_BWD_FMA4(2, 0); }                            \
            if ((NU) > 3) { RT_CFO_BWD_FMA4(3, 0); }                            \
            if ((NC) == 2) {                                                    \
                __m512d x1l = _mm512_cvtps_pd(_mm256_loadu_ps(xp + 16));        \
                __m512d x1h = _mm512_cvtps_pd(_mm256_loadu_ps(xp + 24));        \
                RT_CFO_BWD_FMA4(0, 1);                                          \
                if ((NU) > 1) { RT_CFO_BWD_FMA4(1, 1); }                        \
                if ((NU) > 2) { RT_CFO_BWD_FMA4(2, 1); }                        \
                if ((NU) > 3) { RT_CFO_BWD_FMA4(3, 1); }                        \
            }                                                                   \
        }                                                                       \
        __m512d al_[4][2] = { { a00l, a01l }, { a10l, a11l }, { a20l, a21l }, { a30l, a31l } }; \
        __m512d ah_[4][2] = { { a00h, a01h }, { a10h, a11h }, { a20h, a21h }, { a30h, a31h } }; \
        for (int u = 0; u < (NU); ++u)                                          \
            for (int c = 0; c < (NC); ++c)                                      \
                rt_cfo_store_pd2(o + u * D + d0 + 16 * c, al_[u][c], ah_[u][c], (__mmask16)0xFFFF); \
    } while (0)
/* Every whole 16-column chunk of the NU outputs: two chunks per pass, then a single one. */
#define RT_CFO_BWD_CHUNKS(NU)                                                   \
    do {                                                                        \
        for (; d0 + 32 <= d16; d0 += 32) RT_CFO_BWD_PASS(2, NU);                \
        if (d0 < d16) {                                                         \
            RT_CFO_BWD_PASS(1, NU);                                             \
            d0 += 16;                                                           \
        }                                                                       \
    } while (0)

/* Folds coefficient rows into nu <= 4 outputs of D columns (see RT_CFO_BWD_PASS): whole
 * 16-column chunks two at a time with one f64 FMA per element, then the D % 16 tail columns
 * with one multiply and one add per element (rt_cfo_daxpy_f32's scalar tail), each output
 * element in ascending row order. A tail of three or more columns runs as one 16-lane vector
 * whose lanes past D repeat the tail's first column, so they replay that column's multiplies and
 * adds instead of meeting a zero (no mask has to hold for an infinite coefficient to stay out of
 * them); shorter tails stay scalar (RT_CFO_NO_VECTORIZE). coef rows are cst doubles apart and X
 * rows xst floats apart. */
static void rt_cfo_sdpa_bwd_fold4(const double *coef, int64_t cst, const uint16_t *act, int ab,
                                  int64_t nr, const float *xr, int64_t xst, int64_t D, int nu, float *o) {
    const __m512d z = _mm512_setzero_pd();
    int64_t d16 = D & ~(int64_t)15, d0 = 0;
    switch (nu) {
        case 1: RT_CFO_BWD_CHUNKS(1); break;
        case 2: RT_CFO_BWD_CHUNKS(2); break;
        case 3: RT_CFO_BWD_CHUNKS(3); break;
        default: RT_CFO_BWD_CHUNKS(4); break;
    }
    if (D - d0 >= 3) {
        int64_t rem = D - d0;
        __mmask16 tm = rt_cfo_m16(rem);
        for (int u = 0; u < nu; ++u) {
            __m512d al = z, ah = z;
            for (int64_t r = 0; r < nr; ++r) {
                if (!(((unsigned)act[r] >> (ab + u)) & 1u)) continue;
                const __m512d c = _mm512_set1_pd(coef[r * cst + u]);
                const float *xp = xr + r * xst + d0;
                __m512 xv = _mm512_mask_loadu_ps(_mm512_set1_ps(xp[0]), tm, xp);
                al = _mm512_add_pd(al, _mm512_mul_pd(c, rt_cfo_lo_pd(xv)));
                if (rem > 8) ah = _mm512_add_pd(ah, _mm512_mul_pd(c, rt_cfo_hi_pd(xv)));
            }
            rt_cfo_store_pd2(o + u * D + d0, al, ah, tm);
        }
    } else if (d0 < D) {
        int64_t rem = D - d0;
        for (int u = 0; u < nu; ++u) {
            double acc[16];
            rt_cfo_fill_f64(acc, 16, 0.0);
            for (int64_t r = 0; r < nr; ++r) {
                if (!(((unsigned)act[r] >> (ab + u)) & 1u)) continue;
                double c = coef[r * cst + u];
                const float *xp = xr + r * xst + d0;
                RT_CFO_NO_VECTORIZE
                for (int64_t l = 0; l < rem; ++l) acc[l] += c * (double)xp[l];
            }
            RT_CFO_NO_VECTORIZE
            for (int64_t l = 0; l < rem; ++l) o[u * D + d0 + l] = (float)acc[l];
        }
    }
}
#undef RT_CFO_BWD_FMA4
#undef RT_CFO_BWD_PASS
#undef RT_CFO_BWD_CHUNKS
#undef RT_CFO_NO_VECTORIZE

/* Column u of a block of four dq rows from one query row's probabilities p[0..jn) and Di: the
 * active keys (p[j] != 0) take ds_j = (double)p_j * (dout . v_j - Di) * scf, the dots eight at a
 * time through rt_cfo_ddot8_f32 (a short group repeats its first key) and ds one scalar key at a
 * time like the per-key loop, and land in coef[j * 4 + u] with bit u of act[j] set, so
 * rt_cfo_sdpa_bwd_fold4 over the K rows then folds acc += ds_j * k_j in ascending j exactly
 * as rt_cfo_sdpa_bwd_q_k's per-key rt_cfo_daxpy_f32 loop does. idx holds jn entries. */
static void rt_cfo_sdpa_dq_ds_f32(const float *p, int64_t jn, const float *V, const float *dout,
                                  double Di, double scf, int64_t D, int u, int32_t *idx,
                                  double *coef, uint16_t *act) {
    int64_t na = 0;
    for (int64_t j = 0; j < jn; ++j)
        if (p[j] != 0.0f) idx[na++] = (int32_t)j;
    const __m512d vdi = _mm512_set1_pd(Di), vscf = _mm512_set1_pd(scf);
    for (int64_t g = 0; g < na; g += 8) {
        int nt = na - g < 8 ? (int)(na - g) : 8;
        const float *rows[8];
        double pdv[8], dsv[8];
        for (int t = 0; t < 8; ++t) {
            int64_t j = idx[g + (t < nt ? t : 0)];
            rows[t] = V + j * D;
            pdv[t] = (double)p[j];
        }
        /* All eight lanes hold a real active key (a short group repeats its first), so each lane
         * of this unmasked arithmetic is the per-key loop's ds of some active key. */
        __m512d dp = rt_cfo_ddot8_f32(dout, rows, D);
        _mm512_storeu_pd(dsv, _mm512_mul_pd(_mm512_mul_pd(_mm512_loadu_pd(pdv), _mm512_sub_pd(dp, vdi)), vscf));
        for (int t = 0; t < nt; ++t) {
            int64_t j = idx[g + t];
            coef[j * 4 + u] = dsv[t];
            act[j] = (uint16_t)(act[j] | (1u << u));
        }
    }
}

/* dK (want_v == 0) or dV rows of the nk <= 16 consecutive keys j0.. of head bh. Pass one walks
 * the query rows that see key j0 or later once: it scores the visible block keys 16 at a time
 * (rt_cfo_sdpa_score16_f32's lanes, so each score is rt_cfo_fdot_f32 * scale), recomputes
 * P = expn(s - max) * (1/sum) lane by lane, and records per row which keys are active (P != 0,
 * and for dK not a valid one-key row) with their coefficient: (double)P for dV, or
 * (double)P * (dout . v - Di) * scale (rt_cfo_ddot8_f32 dots, scalar ds) for dK. Pass two folds
 * the rows into four keys at a time (rt_cfo_sdpa_bwd_fold4 over dout or q rows). Every output
 * element sees the same operations in the same ascending-row order as rt_cfo_sdpa_bwd_kv_k's
 * per-key loop. Lanes of keys a row does not see repeat key j0 (which every processed row sees)
 * instead of relying on masks, so an FP-trapping daemon meets only exceptions that loop raises
 * too. coef holds 16 doubles and act one mask per query row from rt_cfo_sdpa_imin(j0) on. */
static void rt_cfo_sdpa_kv_blk_f32(const RtCfoArgs *a, int64_t bh, int64_t j0, int nk,
                                   double *coef, uint16_t *act) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    bool want_v = a->want_v != 0;
    const float *Q = (const float *)a->x + bh * Sq * D, *Kb = (const float *)a->y + (bh * Sk + j0) * D;
    const float *Vb = (const float *)a->z + (bh * Sk + j0) * D, *DO = (const float *)a->w + bh * Sq * D;
    float *ob = (float *)a->out + (bh * Sk + j0) * D;
    float sc = (float)a->f0;
    const __m512 vsc = _mm512_set1_ps(sc);
    int64_t i0 = rt_cfo_sdpa_imin(a, j0), nr = Sq - i0;
    for (int64_t r = 0; r < nr; ++r) {
        int64_t i = i0 + r, nv = rt_cfo_sdpa_jn(a, i) - j0;
        if (nv > nk) nv = nk;
        int64_t si = bh * Sq + i;
        float mx = a->f32_m[si], inv = a->f32_inv[si];
        act[r] = 0;
        if (nv <= 0 || (!want_v && !isnan(inv) && rt_cfo_sdpa_jn(a, i) <= 1)) continue;
        __mmask16 kv = rt_cfo_m16(nv);
        __m512 s = rt_cfo_sdpa_score16dup_f32(Q + i * D, Kb, D, nv, vsc);
        /* A row whose 1/sum is not NaN has no NaN score and a finite max: s - max is NaN-free
         * and the plain clamp serves (same bits). */
        bool nan_row = isnan(inv);
        __m512 d = _mm512_sub_ps(s, _mm512_set1_ps(mx));
        __m512 e = nan_row ? rt_cfo_exp_neg_ps(d) : rt_cfo_exp_neg_ord_ps(d);
        __m512 Pd = _mm512_mul_ps(e, _mm512_set1_ps(inv));
        /* The per-key loop's scalar e * inv returns e's NaN when both are NaN (a nonfinite row's
         * inv is NaN too); keep that propagation whichever operand order the compiler emits. */
        if (nan_row) Pd = _mm512_mask_mov_ps(Pd, _mm512_cmp_ps_mask(e, e, _CMP_UNORD_Q), e);
        __mmask16 on = _mm512_mask_cmp_ps_mask(kv, Pd, _mm512_setzero_ps(), _CMP_NEQ_UQ);
        __m512 P = _mm512_maskz_mov_ps(kv, Pd);
        act[r] = (uint16_t)on;
        double *cr = coef + r * 16;
        __m512d pl = rt_cfo_lo_pd(P), ph = rt_cfo_hi_pd(P);
        if (want_v) {
            _mm512_storeu_pd(cr, pl);
            _mm512_storeu_pd(cr + 8, ph);
            continue;
        }
        /* dK: dp for the active keys only, compacted eight at a time; inactive keys keep 0. */
        double pd[16];
        _mm512_storeu_pd(pd, pl);
        _mm512_storeu_pd(pd + 8, ph);
        _mm512_storeu_pd(cr, _mm512_setzero_pd());
        _mm512_storeu_pd(cr + 8, _mm512_setzero_pd());
        const float *dout = DO + i * D;
        const __m512d vdi = _mm512_set1_pd(a->f32_di[si]), vscd = _mm512_set1_pd((double)sc);
        unsigned rest = (unsigned)on;
        while (rest) {
            int tk[8] = { 0 }, nt = 0;
            while (rest && nt < 8) {
                tk[nt++] = __builtin_ctz(rest);
                rest &= rest - 1u;
            }
            const float *rows[8];
            double pdv[8], dsv[8];
            for (int u = 0; u < 8; ++u) {
                int t = tk[u < nt ? u : 0];
                rows[u] = Vb + (int64_t)t * D;
                pdv[u] = pd[t];
            }
            /* Every lane is a real active key (a short group repeats its first), so each lane of
             * this unmasked arithmetic is the per-key loop's ds of some active key. */
            __m512d dp = rt_cfo_ddot8_f32(dout, rows, D);
            _mm512_storeu_pd(dsv, _mm512_mul_pd(_mm512_mul_pd(_mm512_loadu_pd(pdv), _mm512_sub_pd(dp, vdi)), vscd));
            for (int u = 0; u < nt; ++u) cr[tk[u]] = dsv[u];
        }
    }
    const float *xr = want_v ? DO + i0 * D : Q + i0 * D;
    for (int t0 = 0; t0 < nk; t0 += 4)
        rt_cfo_sdpa_bwd_fold4(coef + t0, 16, act, t0, nr, xr, D, D, nk - t0 < 4 ? nk - t0 : 4, ob + t0 * D);
}
#endif

#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#define RT_CFO_CAN_AVX512 1
#define RT_CFO_AVX512_FN __attribute__((target("avx512f,avx512dq,avx512vl,fma")))
static inline bool rt_cfo_has_avx512(void) {
    static int cached = -1;
    int v = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (__builtin_expect(v < 0, 0)) {
        __builtin_cpu_init();
        v = (__builtin_cpu_supports("avx512f") &&
             __builtin_cpu_supports("avx512dq") &&
             __builtin_cpu_supports("avx512vl") &&
             __builtin_cpu_supports("fma")) ? 1 : 0;
        __atomic_store_n(&cached, v, __ATOMIC_RELAXED);
    }
    return v == 1;
}

static inline RT_CFO_AVX512_FN __mmask16 rt_cfo_t_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}

static inline RT_CFO_AVX512_FN __m512 rt_cfo_t_exp_ps(__m512 x) {
    const __m512 inv_ln2 = _mm512_set1_ps(1.44269504088896341f);
    const __m512 ln2_hi  = _mm512_set1_ps(0.693359375f);
    const __m512 ln2_lo  = _mm512_set1_ps(-2.12194440e-4f);
    __m512 fx = _mm512_roundscale_ps(_mm512_mul_ps(x, inv_ln2),
                                     _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
    __m512 r = _mm512_sub_ps(x, _mm512_mul_ps(fx, ln2_hi));
    r = _mm512_sub_ps(r, _mm512_mul_ps(fx, ln2_lo));
    __m512 p = _mm512_set1_ps(1.98412698e-4f);
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(1.3888889e-3f));
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(8.3333338e-3f));
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(4.1666668e-2f));
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(1.6666667e-1f));
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(5.0000000e-1f));
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(1.0f));
    p = _mm512_fmadd_ps(p, r, _mm512_set1_ps(1.0f));
    __m512i ki = _mm512_cvtps_epi32(fx);
    __m512i pow2i = _mm512_slli_epi32(_mm512_add_epi32(ki, _mm512_set1_epi32(127)), 23);
    return _mm512_mul_ps(p, _mm512_castsi512_ps(pow2i));
}

static inline RT_CFO_AVX512_FN float rt_cfo_t_rowmax_f32(const float *x, int64_t n, bool *has_nan) {
    *has_nan = false;
    __m512 vmax = _mm512_set1_ps(-INFINITY);
    __mmask16 nan_any = 0;
    int64_t i = 0;
    for (; i + 16 <= n; i += 16) {
        __m512 v = _mm512_loadu_ps(x + i);
        nan_any |= _mm512_fpclass_ps_mask(v, 0x81);
        vmax = _mm512_max_ps(vmax, v);
    }
    if (i < n) {
        __mmask16 km = rt_cfo_t_m16(n - i);
        __m512 v = _mm512_mask_loadu_ps(_mm512_set1_ps(-INFINITY), km, x + i);
        nan_any |= _mm512_mask_fpclass_ps_mask(km, v, 0x81);
        vmax = _mm512_max_ps(vmax, v);
    }
    if (__builtin_expect(nan_any != 0, 0)) { *has_nan = true; return (float)NAN; }
    return _mm512_reduce_max_ps(vmax);
}

static inline RT_CFO_AVX512_FN double rt_cfo_t_exp_sub_f32(float *dst, const float *src, int64_t n, float m) {
    const __m512 vm = _mm512_set1_ps(m);
    const __m512 lim = _mm512_set1_ps(-87.0f);
    const __m512 lim_sub = _mm512_set1_ps(-104.0f);
    const __m512 vz = _mm512_setzero_ps();
    __m512d s_lo = _mm512_setzero_pd(), s_hi = _mm512_setzero_pd();
    int64_t i = 0;
    for (; i + 16 <= n; i += 16) {
        __m512 d = _mm512_sub_ps(_mm512_loadu_ps(src + i), vm);
        __mmask16 small = _mm512_cmp_ps_mask(d, lim, _CMP_LT_OQ);
        __m512 e = _mm512_mask_mov_ps(rt_cfo_t_exp_ps(_mm512_max_ps(lim, d)), small, vz);
        __mmask16 sub = small & _mm512_cmp_ps_mask(d, lim_sub, _CMP_GT_OQ);
        if (__builtin_expect(sub != 0, 0)) {
            float dt[16], et[16];
            _mm512_storeu_ps(dt, d);
            _mm512_storeu_ps(et, e);
            for (int u = 0; u < 16; ++u) if (sub & (1u << u)) et[u] = expf(dt[u]);
            e = _mm512_loadu_ps(et);
        }
        _mm512_storeu_ps(dst + i, e);
        s_lo = _mm512_add_pd(s_lo, _mm512_cvtps_pd(_mm512_castps512_ps256(e)));
        s_hi = _mm512_add_pd(s_hi, _mm512_cvtps_pd(_mm256_castpd_ps(_mm512_extractf64x4_pd(_mm512_castps_pd(e), 1))));
    }
    if (i < n) {
        /* Masked-off tail lanes take vm so d == 0 (never 0 - m -> +Inf/NaN), then are zeroed by km. */
        __mmask16 km = rt_cfo_t_m16(n - i);
        __m512 d = _mm512_sub_ps(_mm512_mask_loadu_ps(vm, km, src + i), vm);
        __mmask16 small = _mm512_cmp_ps_mask(d, lim, _CMP_LT_OQ) & km;
        __m512 e = _mm512_maskz_mov_ps(km, _mm512_mask_mov_ps(rt_cfo_t_exp_ps(_mm512_max_ps(lim, d)), small, vz));
        __mmask16 sub = small & _mm512_cmp_ps_mask(d, lim_sub, _CMP_GT_OQ);
        if (__builtin_expect(sub != 0, 0)) {
            float dt[16], et[16];
            _mm512_storeu_ps(dt, d);
            _mm512_storeu_ps(et, e);
            for (int u = 0; u < 16; ++u) if (sub & (1u << u)) et[u] = expf(dt[u]);
            e = _mm512_maskz_mov_ps(km, _mm512_loadu_ps(et));
        }
        _mm512_mask_storeu_ps(dst + i, km, e);
        s_lo = _mm512_add_pd(s_lo, _mm512_cvtps_pd(_mm512_castps512_ps256(e)));
        s_hi = _mm512_add_pd(s_hi, _mm512_cvtps_pd(_mm256_castpd_ps(_mm512_extractf64x4_pd(_mm512_castps_pd(e), 1))));
    }
    return _mm512_reduce_add_pd(_mm512_add_pd(s_lo, s_hi));
}

static inline RT_CFO_AVX512_FN void rt_cfo_t_scale_f32(float *p, float inv, int64_t n) {
    __m512 vi = _mm512_set1_ps(inv);
    int64_t i = 0;
    for (; i + 16 <= n; i += 16)
        _mm512_storeu_ps(p + i, _mm512_mul_ps(_mm512_loadu_ps(p + i), vi));
    if (i < n) {
        __mmask16 km = rt_cfo_t_m16(n - i);
        _mm512_mask_storeu_ps(p + i, km, _mm512_mul_ps(_mm512_maskz_loadu_ps(km, p + i), vi));
    }
}

static inline RT_CFO_AVX512_FN void rt_cfo_t_pv1_f32(const float *p, int64_t jn, const float *V, int64_t D, float *o) {
    const __m512 vz = _mm512_setzero_ps();
    int64_t d = 0;
    for (; d + 64 <= D; d += 64) {
        __m512 a0 = vz, a1 = vz, a2 = vz, a3 = vz;
        for (int64_t j = 0; j < jn; ++j) {
            const float *vr = V + j * D + d;
            __m512 w = _mm512_set1_ps(p[j]);
            a0 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr), a0);
            a1 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr + 16), a1);
            a2 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr + 32), a2);
            a3 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr + 48), a3);
        }
        _mm512_storeu_ps(o + d, a0); _mm512_storeu_ps(o + d + 16, a1);
        _mm512_storeu_ps(o + d + 32, a2); _mm512_storeu_ps(o + d + 48, a3);
    }
    for (; d + 16 <= D; d += 16) {
        __m512 a0 = vz;
        for (int64_t j = 0; j < jn; ++j)
            a0 = _mm512_fmadd_ps(_mm512_set1_ps(p[j]), _mm512_loadu_ps(V + j * D + d), a0);
        _mm512_storeu_ps(o + d, a0);
    }
    if (d < D) {
        __mmask16 km = rt_cfo_t_m16(D - d);
        __m512 a0 = vz;
        for (int64_t j = 0; j < jn; ++j)
            a0 = _mm512_fmadd_ps(_mm512_set1_ps(p[j]), _mm512_maskz_loadu_ps(km, V + j * D + d), a0);
        _mm512_mask_storeu_ps(o + d, km, a0);
    }
    for (int64_t k = 0; k < D; ++k)
        if (__builtin_expect(!isfinite(o[k]), 0))
            o[k] = (float)rt_cfo_sdpa_fix_col(V, true, p, jn, D, k, (double)o[k]);
}

/* Packs K[0..nkeys, 0..D) into 64-key transposed panels Kp[panel][d][64] (each panel = D*64 floats).
 * Enables 24-ZMM 6x64 AVX-512 FMA for Q @ K^T with zero horizontal reductions and 6x K reuse. */
static RT_CFO_AVX512_FN void rt_cfo_pack_k64_f32(const float * __restrict__ K, int64_t nkeys, int64_t D,
                                                 float * __restrict__ Kp) {
    int64_t npan = (nkeys + 63) >> 6;
    for (int64_t p = 0; p < npan; ++p) {
        int64_t j0 = p << 6;
        int64_t nc = nkeys - j0 < 64 ? nkeys - j0 : 64;
        float *dst = Kp + p * D * 64;
        /* Transpose 4x4 / 8x8 blocks when full, clean scalar fallback for tails. */
        int64_t j = 0;
        for (; j + 8 <= nc; j += 8) {
            const float *k0 = K + (j0 + j + 0) * D, *k1 = K + (j0 + j + 1) * D;
            const float *k2 = K + (j0 + j + 2) * D, *k3 = K + (j0 + j + 3) * D;
            const float *k4 = K + (j0 + j + 4) * D, *k5 = K + (j0 + j + 5) * D;
            const float *k6 = K + (j0 + j + 6) * D, *k7 = K + (j0 + j + 7) * D;
            int64_t d = 0;
            for (; d + 8 <= D; d += 8) {
                __m256 r0 = _mm256_loadu_ps(k0 + d), r1 = _mm256_loadu_ps(k1 + d);
                __m256 r2 = _mm256_loadu_ps(k2 + d), r3 = _mm256_loadu_ps(k3 + d);
                __m256 r4 = _mm256_loadu_ps(k4 + d), r5 = _mm256_loadu_ps(k5 + d);
                __m256 r6 = _mm256_loadu_ps(k6 + d), r7 = _mm256_loadu_ps(k7 + d);
                __m256 t0 = _mm256_unpacklo_ps(r0, r1), t1 = _mm256_unpackhi_ps(r0, r1);
                __m256 t2 = _mm256_unpacklo_ps(r2, r3), t3 = _mm256_unpackhi_ps(r2, r3);
                __m256 t4 = _mm256_unpacklo_ps(r4, r5), t5 = _mm256_unpackhi_ps(r4, r5);
                __m256 t6 = _mm256_unpacklo_ps(r6, r7), t7 = _mm256_unpackhi_ps(r6, r7);
                __m256 s0 = _mm256_shuffle_ps(t0, t2, 0x44), s1 = _mm256_shuffle_ps(t0, t2, 0xEE);
                __m256 s2 = _mm256_shuffle_ps(t1, t3, 0x44), s3 = _mm256_shuffle_ps(t1, t3, 0xEE);
                __m256 s4 = _mm256_shuffle_ps(t4, t6, 0x44), s5 = _mm256_shuffle_ps(t4, t6, 0xEE);
                __m256 s6 = _mm256_shuffle_ps(t5, t7, 0x44), s7 = _mm256_shuffle_ps(t5, t7, 0xEE);
                _mm256_storeu_ps(dst + (d + 0) * 64 + j, _mm256_permute2f128_ps(s0, s4, 0x20));
                _mm256_storeu_ps(dst + (d + 1) * 64 + j, _mm256_permute2f128_ps(s1, s5, 0x20));
                _mm256_storeu_ps(dst + (d + 2) * 64 + j, _mm256_permute2f128_ps(s2, s6, 0x20));
                _mm256_storeu_ps(dst + (d + 3) * 64 + j, _mm256_permute2f128_ps(s3, s7, 0x20));
                _mm256_storeu_ps(dst + (d + 4) * 64 + j, _mm256_permute2f128_ps(s0, s4, 0x31));
                _mm256_storeu_ps(dst + (d + 5) * 64 + j, _mm256_permute2f128_ps(s1, s5, 0x31));
                _mm256_storeu_ps(dst + (d + 6) * 64 + j, _mm256_permute2f128_ps(s2, s6, 0x31));
                _mm256_storeu_ps(dst + (d + 7) * 64 + j, _mm256_permute2f128_ps(s3, s7, 0x31));
            }
            for (; d < D; ++d) {
                float *dr = dst + d * 64 + j;
                dr[0] = k0[d]; dr[1] = k1[d]; dr[2] = k2[d]; dr[3] = k3[d];
                dr[4] = k4[d]; dr[5] = k5[d]; dr[6] = k6[d]; dr[7] = k7[d];
            }
        }
        for (; j < nc; ++j) {
            const float *kj = K + (j0 + j) * D;
            for (int64_t d = 0; d < D; ++d) dst[d * 64 + j] = kj[d];
        }
        if (nc < 64) {
            for (int64_t d = 0; d < D; ++d) memset(dst + d * 64 + nc, 0, (size_t)(64 - nc) * sizeof(float));
        }
    }
}

/* 6x64 packed-K + 6xD shared-V AVX-512 SDPA forward for query rows [i0, i1) of one head.
 * Supports optional additive bias (Bp != NULL) and causal masking with zero horizontal reductions. */
static __attribute__((noinline)) RT_CFO_AVX512_FN void rt_cfo_sdpa_6x64_rows_f32(
                                      const float * __restrict__ Q, const float * __restrict__ Kp,
                                      const float * __restrict__ V, const float * __restrict__ Bp,
                                      int64_t b_sq_st, int64_t b_sk_st,
                                      float * __restrict__ O, int64_t Sq, int64_t Sk, int64_t D,
                                      bool causal, float sc_f, int64_t i0, int64_t i1,
                                      float * __restrict__ pb) {
    int64_t off = Sk - Sq;
    int64_t pst = (Sk + 63) & ~(int64_t)63;
    const __m512 vsc = _mm512_set1_ps(sc_f);
    const __m512 vz = _mm512_setzero_ps();
    for (int64_t i = i0; i < i1; ) {
        int64_t nb = i1 - i;
        if (nb > 6) nb = 6;
        int64_t jmax = Sk;
        if (causal) {
            jmax = i + nb + off;
            if (jmax < 0) jmax = 0;
            if (jmax > Sk) jmax = Sk;
        }
        if (jmax == 0) {
            for (int64_t t = 0; t < nb; ++t) rt_cfo_fill_f32(O + (i + t) * D, D, 0.0f);
            i += nb;
            continue;
        }
        int64_t npan = (jmax + 63) >> 6;
        const float *qr[6];
        float *pr[6];
        for (int64_t t = 0; t < nb; ++t) { qr[t] = Q + (i + t) * D; pr[t] = pb + t * pst; }
        /* 1. Scores S[0..nb, 0..jmax) = (Q @ Kp) * scale (+ bias) using 6x64 24-ZMM FMA! */
        if (nb == 6) {
            const float *q0 = qr[0], *q1 = qr[1], *q2 = qr[2], *q3 = qr[3], *q4 = qr[4], *q5 = qr[5];
            for (int64_t pan = 0; pan < npan; ++pan) {
                const float *kp = Kp + pan * D * 64;
                int64_t j0 = pan << 6;
                __m512 r00 = vz, r01 = vz, r02 = vz, r03 = vz;
                __m512 r10 = vz, r11 = vz, r12 = vz, r13 = vz;
                __m512 r20 = vz, r21 = vz, r22 = vz, r23 = vz;
                __m512 r30 = vz, r31 = vz, r32 = vz, r33 = vz;
                __m512 r40 = vz, r41 = vz, r42 = vz, r43 = vz;
                __m512 r50 = vz, r51 = vz, r52 = vz, r53 = vz;
                for (int64_t d = 0; d < D; ++d) {
                    const float *kd = kp + d * 64;
                    __m512 k0 = _mm512_loadu_ps(kd), k1 = _mm512_loadu_ps(kd + 16);
                    __m512 k2 = _mm512_loadu_ps(kd + 32), k3 = _mm512_loadu_ps(kd + 48);
                    __m512 v0 = _mm512_set1_ps(q0[d]);
                    r00 = _mm512_fmadd_ps(v0, k0, r00); r01 = _mm512_fmadd_ps(v0, k1, r01);
                    r02 = _mm512_fmadd_ps(v0, k2, r02); r03 = _mm512_fmadd_ps(v0, k3, r03);
                    __m512 v1 = _mm512_set1_ps(q1[d]);
                    r10 = _mm512_fmadd_ps(v1, k0, r10); r11 = _mm512_fmadd_ps(v1, k1, r11);
                    r12 = _mm512_fmadd_ps(v1, k2, r12); r13 = _mm512_fmadd_ps(v1, k3, r13);
                    __m512 v2 = _mm512_set1_ps(q2[d]);
                    r20 = _mm512_fmadd_ps(v2, k0, r20); r21 = _mm512_fmadd_ps(v2, k1, r21);
                    r22 = _mm512_fmadd_ps(v2, k2, r22); r23 = _mm512_fmadd_ps(v2, k3, r23);
                    __m512 v3 = _mm512_set1_ps(q3[d]);
                    r30 = _mm512_fmadd_ps(v3, k0, r30); r31 = _mm512_fmadd_ps(v3, k1, r31);
                    r32 = _mm512_fmadd_ps(v3, k2, r32); r33 = _mm512_fmadd_ps(v3, k3, r33);
                    __m512 v4 = _mm512_set1_ps(q4[d]);
                    r40 = _mm512_fmadd_ps(v4, k0, r40); r41 = _mm512_fmadd_ps(v4, k1, r41);
                    r42 = _mm512_fmadd_ps(v4, k2, r42); r43 = _mm512_fmadd_ps(v4, k3, r43);
                    __m512 v5 = _mm512_set1_ps(q5[d]);
                    r50 = _mm512_fmadd_ps(v5, k0, r50); r51 = _mm512_fmadd_ps(v5, k1, r51);
                    r52 = _mm512_fmadd_ps(v5, k2, r52); r53 = _mm512_fmadd_ps(v5, k3, r53);
                }
#define RT_SDPA_ST_S(R) do { \
                    float *pd = pr[(R)] + j0; \
                    r##R##0 = _mm512_mul_ps(r##R##0, vsc); r##R##1 = _mm512_mul_ps(r##R##1, vsc); \
                    r##R##2 = _mm512_mul_ps(r##R##2, vsc); r##R##3 = _mm512_mul_ps(r##R##3, vsc); \
                    if (Bp && b_sk_st == 1) { \
                        int64_t remb = Sk - j0; \
                        const float *br = Bp + (i + (R)) * b_sq_st + j0; \
                        if (remb >= 64) { \
                            r##R##0 = _mm512_add_ps(r##R##0, _mm512_loadu_ps(br)); \
                            r##R##1 = _mm512_add_ps(r##R##1, _mm512_loadu_ps(br + 16)); \
                            r##R##2 = _mm512_add_ps(r##R##2, _mm512_loadu_ps(br + 32)); \
                            r##R##3 = _mm512_add_ps(r##R##3, _mm512_loadu_ps(br + 48)); \
                        } else { \
                            r##R##0 = _mm512_add_ps(r##R##0, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb), br)); \
                            if (remb > 16) r##R##1 = _mm512_add_ps(r##R##1, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb - 16), br + 16)); \
                            if (remb > 32) r##R##2 = _mm512_add_ps(r##R##2, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb - 32), br + 32)); \
                            if (remb > 48) r##R##3 = _mm512_add_ps(r##R##3, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb - 48), br + 48)); \
                        } \
                    } else if (Bp) { \
                        __m512 vb = _mm512_set1_ps(Bp[(i + (R)) * b_sq_st]); \
                        r##R##0 = _mm512_add_ps(r##R##0, vb); r##R##1 = _mm512_add_ps(r##R##1, vb); \
                        r##R##2 = _mm512_add_ps(r##R##2, vb); r##R##3 = _mm512_add_ps(r##R##3, vb); \
                    } \
                    _mm512_storeu_ps(pd, r##R##0); _mm512_storeu_ps(pd + 16, r##R##1); \
                    _mm512_storeu_ps(pd + 32, r##R##2); _mm512_storeu_ps(pd + 48, r##R##3); \
                } while (0)
                RT_SDPA_ST_S(0); RT_SDPA_ST_S(1); RT_SDPA_ST_S(2);
                RT_SDPA_ST_S(3); RT_SDPA_ST_S(4); RT_SDPA_ST_S(5);
#undef RT_SDPA_ST_S
            }
        } else {
            for (int64_t t = 0; t < nb; ++t) {
                const float *qt = qr[t];
                for (int64_t pan = 0; pan < npan; ++pan) {
                    const float *kp = Kp + pan * D * 64;
                    int64_t j0 = pan << 6;
                    __m512 r0 = vz, r1 = vz, r2 = vz, r3 = vz;
                    for (int64_t d = 0; d < D; ++d) {
                        const float *kd = kp + d * 64;
                        __m512 vq = _mm512_set1_ps(qt[d]);
                        r0 = _mm512_fmadd_ps(vq, _mm512_loadu_ps(kd), r0);
                        r1 = _mm512_fmadd_ps(vq, _mm512_loadu_ps(kd + 16), r1);
                        r2 = _mm512_fmadd_ps(vq, _mm512_loadu_ps(kd + 32), r2);
                        r3 = _mm512_fmadd_ps(vq, _mm512_loadu_ps(kd + 48), r3);
                    }
                    r0 = _mm512_mul_ps(r0, vsc); r1 = _mm512_mul_ps(r1, vsc);
                    r2 = _mm512_mul_ps(r2, vsc); r3 = _mm512_mul_ps(r3, vsc);
                    if (Bp && b_sk_st == 1) {
                        int64_t remb = Sk - j0;
                        const float *br = Bp + (i + t) * b_sq_st + j0;
                        r0 = _mm512_add_ps(r0, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb), br));
                        if (remb > 16) r1 = _mm512_add_ps(r1, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb - 16), br + 16));
                        if (remb > 32) r2 = _mm512_add_ps(r2, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb - 32), br + 32));
                        if (remb > 48) r3 = _mm512_add_ps(r3, _mm512_maskz_loadu_ps(rt_cfo_t_m16(remb - 48), br + 48));
                    } else if (Bp) {
                        __m512 vb = _mm512_set1_ps(Bp[(i + t) * b_sq_st]);
                        r0 = _mm512_add_ps(r0, vb); r1 = _mm512_add_ps(r1, vb);
                        r2 = _mm512_add_ps(r2, vb); r3 = _mm512_add_ps(r3, vb);
                    }
                    float *pd = pr[t] + j0;
                    _mm512_storeu_ps(pd, r0); _mm512_storeu_ps(pd + 16, r1);
                    _mm512_storeu_ps(pd + 32, r2); _mm512_storeu_ps(pd + 48, r3);
                }
            }
        }
        /* 2. Softmax over each row in L1D-hot pb[t][0..jn). */
        float *vp[6], *vo[6];
        int64_t vj[6];
        int nv = 0;
        for (int64_t t = 0; t < nb; ++t) {
            int64_t jn = Sk;
            if (causal) {
                jn = i + t + off + 1;
                if (jn < 0) jn = 0;
                if (jn > Sk) jn = Sk;
            }
            float *o = O + (i + t) * D;
            if (jn == 0) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
            float *p = pr[t];
            bool nn = false;
            float m = rt_cfo_t_rowmax_f32(p, jn, &nn);
            if (nn || (isinf(m) && m > 0.0f)) {
                rt_cfo_fill_f32(o, D, (float)NAN);
                continue;
            }
            if (m == -INFINITY) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
            double inv = 1.0 / rt_cfo_t_exp_sub_f32(p, p, jn, m);
            rt_cfo_t_scale_f32(p, (float)inv, jn);
            vp[nv] = p; vo[nv] = o; vj[nv] = jn; ++nv;
        }
        /* 3. P @ V with 6x64 24-ZMM shared-V kernel (6x V reuse, zero spills!). */
        if (nv == 6 && D == 64) {
            int64_t jmin = vj[0];
            for (int t = 1; t < 6; ++t) if (vj[t] < jmin) jmin = vj[t];
            const float *p0 = vp[0], *p1 = vp[1], *p2 = vp[2], *p3 = vp[3], *p4 = vp[4], *p5 = vp[5];
            __m512 o00 = vz, o01 = vz, o02 = vz, o03 = vz;
            __m512 o10 = vz, o11 = vz, o12 = vz, o13 = vz;
            __m512 o20 = vz, o21 = vz, o22 = vz, o23 = vz;
            __m512 o30 = vz, o31 = vz, o32 = vz, o33 = vz;
            __m512 o40 = vz, o41 = vz, o42 = vz, o43 = vz;
            __m512 o50 = vz, o51 = vz, o52 = vz, o53 = vz;
            for (int64_t j = 0; j < jmin; ++j) {
                const float *vr = V + j * 64;
                __m512 v0 = _mm512_loadu_ps(vr), v1 = _mm512_loadu_ps(vr + 16);
                __m512 v2 = _mm512_loadu_ps(vr + 32), v3 = _mm512_loadu_ps(vr + 48);
                __m512 w0 = _mm512_set1_ps(p0[j]);
                o00 = _mm512_fmadd_ps(w0, v0, o00); o01 = _mm512_fmadd_ps(w0, v1, o01);
                o02 = _mm512_fmadd_ps(w0, v2, o02); o03 = _mm512_fmadd_ps(w0, v3, o03);
                __m512 w1 = _mm512_set1_ps(p1[j]);
                o10 = _mm512_fmadd_ps(w1, v0, o10); o11 = _mm512_fmadd_ps(w1, v1, o11);
                o12 = _mm512_fmadd_ps(w1, v2, o12); o13 = _mm512_fmadd_ps(w1, v3, o13);
                __m512 w2 = _mm512_set1_ps(p2[j]);
                o20 = _mm512_fmadd_ps(w2, v0, o20); o21 = _mm512_fmadd_ps(w2, v1, o21);
                o22 = _mm512_fmadd_ps(w2, v2, o22); o23 = _mm512_fmadd_ps(w2, v3, o23);
                __m512 w3 = _mm512_set1_ps(p3[j]);
                o30 = _mm512_fmadd_ps(w3, v0, o30); o31 = _mm512_fmadd_ps(w3, v1, o31);
                o32 = _mm512_fmadd_ps(w3, v2, o32); o33 = _mm512_fmadd_ps(w3, v3, o33);
                __m512 w4 = _mm512_set1_ps(p4[j]);
                o40 = _mm512_fmadd_ps(w4, v0, o40); o41 = _mm512_fmadd_ps(w4, v1, o41);
                o42 = _mm512_fmadd_ps(w4, v2, o42); o43 = _mm512_fmadd_ps(w4, v3, o43);
                __m512 w5 = _mm512_set1_ps(p5[j]);
                o50 = _mm512_fmadd_ps(w5, v0, o50); o51 = _mm512_fmadd_ps(w5, v1, o51);
                o52 = _mm512_fmadd_ps(w5, v2, o52); o53 = _mm512_fmadd_ps(w5, v3, o53);
            }
#define RT_SDPA_ST_O(R) do { \
                for (int64_t j = jmin; j < vj[(R)]; ++j) { \
                    const float *vr = V + j * 64; \
                    __m512 w = _mm512_set1_ps(vp[(R)][j]); \
                    o##R##0 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr), o##R##0); \
                    o##R##1 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr + 16), o##R##1); \
                    o##R##2 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr + 32), o##R##2); \
                    o##R##3 = _mm512_fmadd_ps(w, _mm512_loadu_ps(vr + 48), o##R##3); \
                } \
                float *od = vo[(R)]; \
                _mm512_storeu_ps(od, o##R##0); _mm512_storeu_ps(od + 16, o##R##1); \
                _mm512_storeu_ps(od + 32, o##R##2); _mm512_storeu_ps(od + 48, o##R##3); \
                __mmask16 bad = _mm512_fpclass_ps_mask(o##R##0, 0x99) | _mm512_fpclass_ps_mask(o##R##1, 0x99) | \
                                _mm512_fpclass_ps_mask(o##R##2, 0x99) | _mm512_fpclass_ps_mask(o##R##3, 0x99); \
                if (__builtin_expect(bad != 0, 0)) { \
                    for (int64_t d = 0; d < 64; ++d) \
                        if (!isfinite(od[d])) od[d] = (float)rt_cfo_sdpa_fix_col(V, true, vp[(R)], vj[(R)], 64, d, (double)od[d]); \
                } \
            } while (0)
            RT_SDPA_ST_O(0); RT_SDPA_ST_O(1); RT_SDPA_ST_O(2);
            RT_SDPA_ST_O(3); RT_SDPA_ST_O(4); RT_SDPA_ST_O(5);
#undef RT_SDPA_ST_O
        } else {
            for (int t = 0; t < nv; ++t) rt_cfo_t_pv1_f32(vp[t], vj[t], V, D, vo[t]);
        }
        i += nb;
    }
}
#else
#define RT_CFO_CAN_AVX512 0
static inline bool rt_cfo_has_avx512(void) { return false; }
#endif

/* Forward over rows (bh, i) in [r0, r1). The runtime-dispatched AVX-512 f32 path packs K into
 * 64-key panels per head and uses the 6x64 24-ZMM FMA kernel when Sk >= 64 and D <= 128. */
static void rt_cfo_sdpa_fwd_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    if (a->dt == DT_F32) {
#if RT_CFO_CAN_AVX512
        if (rt_cfo_has_avx512() && Sk >= 64 && D <= 128 && Sk <= 4096) {
            /* Packed-K 6x64 AVX-512 path: pack each head's K once per worker segment! */
            int64_t npan = (Sk + 63) >> 6;
            size_t kp_floats = (size_t)(npan * D * 64);
            size_t pb_floats = (size_t)(6 * npan * 64);
            float *buf = (float *)rt_cfo_tbuf(a, tid, 0);
            float *stack_kp = NULL;
            float *kp = NULL, *pb = NULL;
            bool need_free = false;
            if (a->scratch && (size_t)a->spt >= (kp_floats + pb_floats) * sizeof(float)) {
                pb = buf;
                kp = buf + pb_floats;
            } else {
                stack_kp = (float *)malloc((kp_floats + pb_floats) * sizeof(float));
                if (stack_kp) { pb = stack_kp; kp = stack_kp + pb_floats; need_free = true; }
            }
            if (kp) {
                const float sc_f = (float)a->f0;
                int64_t r = r0;
                while (r < r1) {
                    int64_t bh = r / Sq, i0 = r - bh * Sq;
                    int64_t i1 = Sq;
                    if (bh * Sq + i1 > r1) i1 = r1 - bh * Sq;
                    const float *Q = (const float *)a->x + bh * Sq * D;
                    const float *K = (const float *)a->y + bh * Sk * D;
                    const float *V = (const float *)a->z + bh * Sk * D;
                    float *O = (float *)a->out + bh * Sq * D;
                    int64_t nkeys = Sk;
                    if (a->causal) {
                        nkeys = i1 + (Sk - Sq);
                        if (nkeys < 0) nkeys = 0;
                        if (nkeys > Sk) nkeys = Sk;
                    }
                    if (nkeys == 0) {
                        memset(O + i0 * D, 0, (size_t)((i1 - i0) * D) * sizeof(float));
                    } else {
                        rt_cfo_pack_k64_f32(K, nkeys, D, kp);
                        rt_cfo_sdpa_6x64_rows_f32(Q, kp, V, NULL, 0, 0, O, Sq, Sk, D,
                                                  a->causal != 0, sc_f, i0, i1, pb);
                    }
                    r = bh * Sq + i1;
                }
                if (need_free) free(stack_kp);
                return;
            }
        }
#endif
#if defined(__AVX512F__)
        /* Fallback for Sk < 64 or D > 128 or Sk > 4096. */
        /* Four rows of probabilities, each padded to a multiple of 16 floats. */
        float sp[4 * RT_CFO_STACK_SK];
        float *pb = a->scratch ? (float *)rt_cfo_tbuf(a, tid, 0) : sp;
        int64_t pst = (Sk + 15) & ~(int64_t)15;
        const float sc_f = (float)a->f0;
        for (int64_t r = r0; r < r1;) {
            int64_t bh = r / Sq, i = r % Sq, nb = r1 - r;
            if (nb > 4) nb = 4;
            if (nb > Sq - i) nb = Sq - i;
            const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
            float *pr[4], *orow[4];
            int64_t jr[4];
            int nv = 0;
            int64_t jmin = Sk;
            for (int64_t t = 0; t < nb; ++t) {
                int64_t jn = rt_cfo_sdpa_jn(a, i + t);
                if (jn < jmin) jmin = jn;
            }
            if (nb == 4 && jmin >= 64) {
                /* 4-query x 4-key shared-K AVX-512 score pass (4x less K bandwidth, bit-identical FMA lanes). */
                const float *q0 = (const float *)a->x + (r + 0) * D;
                const float *q1 = q0 + D, *q2 = q0 + 2 * D, *q3 = q0 + 3 * D;
                float *p0 = pb, *p1 = pb + pst, *p2 = pb + 2 * pst, *p3 = pb + 3 * pst;
                int64_t j = 0;
                const __m512 vsc = _mm512_set1_ps(sc_f);
                for (; j + 4 <= jmin; j += 4) {
                    const float *k0 = K + (j + 0) * D, *k1 = K + (j + 1) * D;
                    const float *k2 = K + (j + 2) * D, *k3 = K + (j + 3) * D;
                    __m512 a00 = _mm512_setzero_ps(), a01 = a00, a02 = a00, a03 = a00;
                    __m512 a10 = a00, a11 = a00, a12 = a00, a13 = a00;
                    __m512 a20 = a00, a21 = a00, a22 = a00, a23 = a00;
                    __m512 a30 = a00, a31 = a00, a32 = a00, a33 = a00;
                    int64_t d = 0;
                    for (; d + 16 <= D; d += 16) {
                        __m512 vk0 = _mm512_loadu_ps(k0 + d), vk1 = _mm512_loadu_ps(k1 + d);
                        __m512 vk2 = _mm512_loadu_ps(k2 + d), vk3 = _mm512_loadu_ps(k3 + d);
                        __m512 vq0 = _mm512_loadu_ps(q0 + d), vq1 = _mm512_loadu_ps(q1 + d);
                        __m512 vq2 = _mm512_loadu_ps(q2 + d), vq3 = _mm512_loadu_ps(q3 + d);
                        a00 = _mm512_fmadd_ps(vq0, vk0, a00); a01 = _mm512_fmadd_ps(vq0, vk1, a01);
                        a02 = _mm512_fmadd_ps(vq0, vk2, a02); a03 = _mm512_fmadd_ps(vq0, vk3, a03);
                        a10 = _mm512_fmadd_ps(vq1, vk0, a10); a11 = _mm512_fmadd_ps(vq1, vk1, a11);
                        a12 = _mm512_fmadd_ps(vq1, vk2, a12); a13 = _mm512_fmadd_ps(vq1, vk3, a13);
                        a20 = _mm512_fmadd_ps(vq2, vk0, a20); a21 = _mm512_fmadd_ps(vq2, vk1, a21);
                        a22 = _mm512_fmadd_ps(vq2, vk2, a22); a23 = _mm512_fmadd_ps(vq2, vk3, a23);
                        a30 = _mm512_fmadd_ps(vq3, vk0, a30); a31 = _mm512_fmadd_ps(vq3, vk1, a31);
                        a32 = _mm512_fmadd_ps(vq3, vk2, a32); a33 = _mm512_fmadd_ps(vq3, vk3, a33);
                    }
                    if (d < D) {
                        __mmask16 mk = rt_cfo_m16(D - d);
                        __m512 vk0 = _mm512_maskz_loadu_ps(mk, k0 + d), vk1 = _mm512_maskz_loadu_ps(mk, k1 + d);
                        __m512 vk2 = _mm512_maskz_loadu_ps(mk, k2 + d), vk3 = _mm512_maskz_loadu_ps(mk, k3 + d);
                        __m512 vq0 = _mm512_maskz_loadu_ps(mk, q0 + d), vq1 = _mm512_maskz_loadu_ps(mk, q1 + d);
                        __m512 vq2 = _mm512_maskz_loadu_ps(mk, q2 + d), vq3 = _mm512_maskz_loadu_ps(mk, q3 + d);
                        a00 = _mm512_fmadd_ps(vq0, vk0, a00); a01 = _mm512_fmadd_ps(vq0, vk1, a01);
                        a02 = _mm512_fmadd_ps(vq0, vk2, a02); a03 = _mm512_fmadd_ps(vq0, vk3, a03);
                        a10 = _mm512_fmadd_ps(vq1, vk0, a10); a11 = _mm512_fmadd_ps(vq1, vk1, a11);
                        a12 = _mm512_fmadd_ps(vq1, vk2, a12); a13 = _mm512_fmadd_ps(vq1, vk3, a13);
                        a20 = _mm512_fmadd_ps(vq2, vk0, a20); a21 = _mm512_fmadd_ps(vq2, vk1, a21);
                        a22 = _mm512_fmadd_ps(vq2, vk2, a22); a23 = _mm512_fmadd_ps(vq2, vk3, a23);
                        a30 = _mm512_fmadd_ps(vq3, vk0, a30); a31 = _mm512_fmadd_ps(vq3, vk1, a31);
                        a32 = _mm512_fmadd_ps(vq3, vk2, a32); a33 = _mm512_fmadd_ps(vq3, vk3, a33);
                    }
                    __m512 hv[16] = { a00, a10, a20, a30, a01, a11, a21, a31, a02, a12, a22, a32, a03, a13, a23, a33 };
                    float sums[16];
                    _mm512_storeu_ps(sums, _mm512_mul_ps(rt_cfo_hsum16_ps(hv), vsc));
                    p0[j + 0] = sums[0];  p0[j + 1] = sums[1];  p0[j + 2] = sums[2];  p0[j + 3] = sums[3];
                    p1[j + 0] = sums[4];  p1[j + 1] = sums[5];  p1[j + 2] = sums[6];  p1[j + 3] = sums[7];
                    p2[j + 0] = sums[8];  p2[j + 1] = sums[9];  p2[j + 2] = sums[10]; p2[j + 3] = sums[11];
                    p3[j + 0] = sums[12]; p3[j + 1] = sums[13]; p3[j + 2] = sums[14]; p3[j + 3] = sums[15];
                }
                for (int64_t t = 0; t < 4; ++t) {
                    int64_t jn = rt_cfo_sdpa_jn(a, i + t);
                    float *p = pb + t * pst;
                    const float *qt = q0 + t * D;
                    for (int64_t jt = j; jt < jn; ++jt) p[jt] = rt_cfo_fdot_f32(qt, K + jt * D, D) * sc_f;
                    float *o = (float *)a->out + (r + t) * D;
                    bool nn = false;
                    float m = rt_cfo_rowmax_f32(p, jn, &nn);
                    if (nn || (isinf(m) && m > 0.0f)) { rt_cfo_fill_f32(o, D, (float)NAN); continue; }
                    if (m == -INFINITY) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
                    double inv = 1.0 / rt_cfo_exp_sub_f32(p, p, jn, m);
                    rt_cfo_scale_f32(p, (float)inv, jn);
                    pr[nv] = p; jr[nv] = jn; orow[nv] = o; ++nv;
                }
            } else {
                for (int64_t t = 0; t < nb; ++t) {
                    int64_t jn = rt_cfo_sdpa_jn(a, i + t);
                    float *o = (float *)a->out + (r + t) * D;
                    if (jn == 0) { rt_cfo_fill_f32(o, D, 0.0f); continue; }
                    float *p = pb + t * pst, m = 0.0f;
                    double inv = rt_cfo_sdpa_probs_f32(a, (const float *)a->x + (r + t) * D, K, jn, p, &m);
                    if (isnan(inv)) { rt_cfo_fill_f32(o, D, m == -INFINITY ? 0.0f : (float)NAN); continue; }
                    pr[nv] = p; jr[nv] = jn; orow[nv] = o; ++nv;
                }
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
            if (isnan(inv)) { rt_cfo_fill_f32(o, D, m == -INFINITY ? 0.0f : (float)NAN); continue; }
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
            if (isnan(inv)) { rt_cfo_fill_f64(o, D, m == -INFINITY ? 0.0 : (double)NAN); continue; }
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
/* main's (59f040bf) register-resident SDPA backward rows, used for D <= 32 where the four-row and
 * 16-key blocks gain nothing from sharing rows: the dot and axpy bodies below keep every
 * per-key operation of rt_cfo_sdpa_bwd_q_k / rt_cfo_sdpa_bwd_kv_k's loops. Two changes make them
 * FP-trap safe: partial axpy tails replay a real element in their padding lanes
 * (rt_cfo_daxpy_tail_f32), and the KV probabilities run unmasked, their lanes past the head
 * holding s = m = 0 and 1/sum = 0 (score16 and the zero-filled loads), so they compute
 * exp(0) * 0; e's NaN is kept first as in rt_cfo_sdpa_kv_blk_f32. */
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
 * _mm512_fmadd_pd (matching rt_cfo_daxpy_f32's vector body); a partial tail chunk runs
 * rt_cfo_daxpy_f32's unfused scalar tail as one multiply and one add per lane, its lanes past
 * the row repeating the chunk's first element: they replay that element's operations, so no mask
 * has to keep an infinite vw away from padding (Clang computes masked-off lanes of a masked
 * multiply whose result it does not need). */
static inline void rt_cfo_daxpy_tail_f32(__m512d *al, __m512d *ah, __m512d vw,
                                         const float *xp, __mmask16 mk) {
    if (__builtin_expect(mk == (__mmask16)0xffffu, 1)) {
        __m512 vx = _mm512_loadu_ps(xp);
        *al = _mm512_fmadd_pd(vw, rt_cfo_lo_pd(vx), *al);
        *ah = _mm512_fmadd_pd(vw, rt_cfo_hi_pd(vx), *ah);
    } else {
        __m512 vx = _mm512_mask_loadu_ps(_mm512_set1_ps(xp[0]), mk, xp);
        *al = _mm512_add_pd(*al, _mm512_mul_pd(vw, rt_cfo_lo_pd(vx)));
        if (mk >> 8) *ah = _mm512_add_pd(*ah, _mm512_mul_pd(vw, rt_cfo_hi_pd(vx)));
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
            /* A query whose 1/sum is not NaN has no NaN score and a finite max, so     \
             * s - m is NaN-free there and the plain clamp serves (same bits). */   \
            __mmask16 nanr_ = _mm512_mask_cmp_ps_mask(qm, vi, vi, _CMP_UNORD_Q);  \
            __m512 d_ = _mm512_sub_ps(sv, vm);                                  \
            __m512 e_ = nanr_ ? rt_cfo_exp_neg_ps(d_) : rt_cfo_exp_neg_ord_ps(d_); \
            __m512 pv = _mm512_mul_ps(e_, vi);                                 \
            if (nanr_) pv = _mm512_mask_mov_ps(pv, _mm512_cmp_ps_mask(e_, e_, _CMP_UNORD_Q), e_); \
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
#endif

/* dq rows: ds_j = P_j * (dout_i . v_j - dout_i . out_i) * scale; dq_i = sum_j ds_j k_j.
 * ds_j is exactly 0 when P_j == 0 (flushed or underflowed key) and for valid rows that see a
 * single key (out_i == v_0 does not depend on q or k), so 0 * Inf and the cancelling
 * dp - D_i never produce NaN there. Wide arithmetic keeps finite inputs finite: f32 rows
 * compute dp, D_i, ds and the dq accumulator in f64; f64 rows use long double, with one
 * final rounding per output. AVX-512 f32 rows go four at a time (rt_cfo_sdpa_dq_ds_f32 and
 * rt_cfo_sdpa_bwd_fold4), bit-identical to the per-key loop that remains their fallback.
 * Operands: x=q y=k z=v w=dout b=out. */
static void rt_cfo_sdpa_bwd_q_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    if (a->dt == DT_F32) {
        float sp[RT_CFO_STACK_SK];
        double sacc[RT_CFO_STACK_D];
        float *p = a->scratch ? (float *)rt_cfo_tbuf(a, tid, 0) : sp;
        double *acc = a->scratch ? (double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
        double scf = (double)(float)a->f0; /* the f32 scale the forward scores used */
#if defined(__AVX512F__)
        if (D <= 32) {
            int nw = (int)((D + 15) / 16);
            __mmask16 mk0 = rt_cfo_m16(D), mk1 = D > 16 ? rt_cfo_m16(D - 16) : (__mmask16)0;
            __mmask16 mk2 = 0, mk3 = 0;
            (void)mk2;
            (void)mk3;
            for (int64_t r = r0; r < r1; ++r) {
                int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
                const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
                const float *dout = (const float *)a->w + r * D;
                float *dq = (float *)a->out + r * D;
                if (jn == 0) { rt_cfo_fill_f32(dq, D, 0.0f); continue; }
                float m = 0.0f;
                double inv = rt_cfo_sdpa_probs_f32(a, (const float *)a->x + r * D, K, jn, p, &m);
                if (isnan(inv)) { rt_cfo_fill_f32(dq, D, (float)NAN); continue; }
                if (jn <= 1) { rt_cfo_fill_f32(dq, D, 0.0f); continue; }
                double Di = rt_cfo_ddot_f32(dout, (const float *)a->b + r * D, D);
                if (nw == 1) RT_CFO_SDPA_BWD_Q64_BODY(1);
                else RT_CFO_SDPA_BWD_Q64_BODY(2);
            }
            return;
        }
        /* Up to four rows of one head share every K row through rt_cfo_sdpa_bwd_fold4 (four ds
         * coefficients and an active mask per key, int32 key lists); without that memory the
         * per-row loop below gives the same bits. */
        int32_t sidx[RT_CFO_STACK_SK];
        double scoef[4 * RT_CFO_STACK_SK];
        uint16_t sact[RT_CFO_STACK_SK];
        int32_t *idx = sidx;
        double *coef = scoef;
        uint16_t *act = sact;
        void *heap = NULL;
        if (Sk > RT_CFO_STACK_SK && Sk <= INT32_MAX) {
            heap = malloc((size_t)Sk * (4 * sizeof(double) + sizeof(int32_t) + sizeof(uint16_t)));
            if (heap) {
                coef = (double *)heap;
                idx = (int32_t *)(coef + 4 * Sk);
                act = (uint16_t *)(idx + Sk);
            }
        }
        if (Sk <= RT_CFO_STACK_SK || heap) {
            for (int64_t r = r0; r < r1;) {
                int64_t bh = r / Sq, i = r % Sq, nb = r1 - r, jmax = 0;
                if (nb > 4) nb = 4;
                if (nb > Sq - i) nb = Sq - i;
                const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
                for (int64_t u = 0; u < nb; ++u) {
                    int64_t jn = rt_cfo_sdpa_jn(a, i + u);
                    if (jn > jmax) jmax = jn;
                }
                for (int64_t j = 0; j < jmax; ++j) act[j] = 0;
                rt_cfo_fill_f64(coef, 4 * jmax, 0.0);
                unsigned nan_rows = 0;
                for (int u = 0; u < (int)nb; ++u) {
                    int64_t ru = r + u, jn = rt_cfo_sdpa_jn(a, i + u);
                    if (jn == 0) continue;
                    float m = 0.0f;
                    double inv = rt_cfo_sdpa_probs_f32(a, (const float *)a->x + ru * D, K, jn, p, &m);
                    if (isnan(inv)) { nan_rows |= 1u << u; continue; }
                    if (jn <= 1) continue;
                    const float *dout = (const float *)a->w + ru * D;
                    double Di = rt_cfo_ddot_f32(dout, (const float *)a->b + ru * D, D);
                    rt_cfo_sdpa_dq_ds_f32(p, jn, V, dout, Di, scf, D, u, idx, coef, act);
                }
                float *dq = (float *)a->out + r * D;
                rt_cfo_sdpa_bwd_fold4(coef, 4, act, 0, jmax, K, D, D, (int)nb, dq);
                for (int u = 0; u < (int)nb; ++u)
                    if ((nan_rows >> u) & 1u) rt_cfo_fill_f32(dq + u * D, D, (float)NAN);
                r += nb;
            }
            free(heap);
            return;
        }
#endif
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r % Sq, jn = rt_cfo_sdpa_jn(a, i);
            const float *q = (const float *)a->x + r * D;
            const float *K = (const float *)a->y + bh * Sk * D, *V = (const float *)a->z + bh * Sk * D;
            const float *dout = (const float *)a->w + r * D, *ov = (const float *)a->b + r * D;
            float *dq = (float *)a->out + r * D;
            rt_cfo_fill_f32(dq, D, 0.0f);
            if (jn == 0) continue;
            float m = 0.0f;
            double inv = rt_cfo_sdpa_probs_f32(a, q, K, jn, p, &m);
            if (isnan(inv)) { rt_cfo_fill_f32(dq, D, (float)NAN); continue; }
            if (jn <= 1) continue;
            double Di = rt_cfo_ddot_f32(dout, ov, D);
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
 * the wide accumulator and round once. f32 rows use the f32-rounded scale like the forward
 * and the f32 row statistics (max, 1/sum, dout . out). AVX-512 f32 keys go in blocks of up to
 * 16 through rt_cfo_sdpa_kv_blk_f32, bit-identical to the per-key loop that remains their
 * fallback. */
static void rt_cfo_sdpa_bwd_kv_k(const RtCfoArgs *a, int tid, int64_t r0, int64_t r1) {
    int64_t D = a->D, Sq = a->Sq, Sk = a->Sk;
    bool want_v = a->want_v != 0;
    if (a->dt == DT_F32) {
#if defined(__AVX512F__)
        if (D <= 32) {
            float sc = (float)a->f0;
            double scd = (double)sc;
            const __m512 vsc = _mm512_set1_ps(sc), zf = _mm512_setzero_ps();
            const __m512d zd = _mm512_setzero_pd();
            int nw = (int)((D + 15) / 16);
            __mmask16 mk0 = rt_cfo_m16(D), mk1 = D > 16 ? rt_cfo_m16(D - 16) : (__mmask16)0;
            __mmask16 mk2 = 0, mk3 = 0;
            (void)mk2;
            (void)mk3;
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
                if (nw == 1) RT_CFO_SDPA_BWD_KV64_BODY(1);
                else RT_CFO_SDPA_BWD_KV64_BODY(2);
            }
            return;
        }
        /* Blocks of up to 16 keys of one head through rt_cfo_sdpa_kv_blk_f32 (16 coefficients
         * and one active mask per query row); without that memory the per-key loop below runs. */
        double scoef[128 * 16];
        uint16_t sact[128];
        double *coef = scoef;
        uint16_t *act = sact;
        void *heap = NULL;
        if (Sq > 128) {
            heap = malloc((size_t)Sq * (16 * sizeof(double) + sizeof(uint16_t)));
            if (heap) {
                coef = (double *)heap;
                act = (uint16_t *)(coef + Sq * 16);
            }
        }
        if (Sq <= 128 || heap) {
            for (int64_t r = r0; r < r1;) {
                int64_t bh = r / Sk, j0 = r % Sk, nk = r1 - r;
                if (nk > 16) nk = 16;
                if (nk > Sk - j0) nk = Sk - j0;
                rt_cfo_sdpa_kv_blk_f32(a, bh, j0, (int)nk, coef, act);
                r += nk;
            }
            free(heap);
            return;
        }
#endif
        float sc = (float)a->f0;
        double scd = (double)sc;
        double sacc[RT_CFO_STACK_D];
        double *acc = a->scratch ? (double *)rt_cfo_tbuf(a, tid, a->acc_off) : sacc;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sk, j = r % Sk;
            int64_t i0 = rt_cfo_sdpa_imin(a, j);
            const float *Q = (const float *)a->x + bh * Sq * D, *k = (const float *)a->y + r * D;
            const float *v = (const float *)a->z + r * D, *DO = (const float *)a->w + bh * Sq * D;
            float *o = (float *)a->out + r * D;
            const float *mb = a->f32_m + bh * Sq;
            const float *ib = a->f32_inv + bh * Sq;
            const double *dib = a->f32_di + bh * Sq;
            rt_cfo_fill_f64(acc, D, 0.0);
            for (int64_t i = i0; i < Sq; ++i) {
                const float *q = Q + i * D, *dout = DO + i * D;
                float s = rt_cfo_fdot_f32(q, k, D) * sc;
                float e = rt_cfo_expn_f32(s - mb[i]);
                float P = isnan(e) ? e : e * ib[i]; /* e's NaN first, as in rt_cfo_sdpa_kv_blk_f32 */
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
    if (a->dt == DT_F32) {
        for (int64_t r = r0; r < r1; ++r) {
            int64_t t = rt_cfo_target(a, r);
            if (t == a->ignore) { a->lpart[r] = 0.0L; continue; }
            bool nn = false;
            const float *x = (const float *)a->x + r * V;
            float m = rt_cfo_rowmax_f32(x, V, &nn);
            if (nn || isinf(m)) { a->lpart[r] = (long double)NAN; continue; }
            double s = rt_cfo_exp_sub_f32(x, NULL, V, m);
            a->lpart[r] = (long double)(((double)m - (double)x[t]) + log(s));
        }
    } else {
        for (int64_t r = r0; r < r1; ++r) {
            int64_t t = rt_cfo_target(a, r);
            if (t == a->ignore) { a->lpart[r] = 0.0L; continue; }
            bool nn = false;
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
    if (a->dt == DT_F32) {
        for (int64_t r = r0; r < r1; ++r) {
            int64_t t = rt_cfo_target(a, r);
            bool nn = false;
            const float *x = (const float *)a->x + r * V;
            float *o = (float *)a->out + r * V;
            if (t == a->ignore) { rt_cfo_fill_f32(o, V, 0.0f); continue; }
            float m = rt_cfo_rowmax_f32(x, V, &nn);
            if (nn || isinf(m)) { rt_cfo_fill_f32(o, V, (float)NAN); continue; }
            double s = rt_cfo_exp_sub_f32(x, o, V, m);
            double et = (double)o[t];
            rt_cfo_scale_f32(o, (float)(g / s), V);
            o[t] = (float)((et / s - 1.0) * g);
        }
    } else {
        for (int64_t r = r0; r < r1; ++r) {
            int64_t t = rt_cfo_target(a, r);
            bool nn = false;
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
    RtSlot *const *direct_slots;
} RtCfoCtx;

static bool rt_cfo_fail(RtCfoCtx *c, const char *code, const char *msg) {
    snprintf(c->errcode, 64, "%s", code);
    snprintf(c->errbuf, c->errsz, "%s: %s", c->toks[0], msg);
    return false;
}

/* Resolves a required host tensor reference at token i. */
static bool rt_cfo_ref(RtCfoCtx *c, int i, RtSlot **out) {
    RtSlot *s = NULL;
    if (c->direct_slots && i >= 0 && i < c->ntoks && c->direct_slots[i]) {
        s = c->direct_slots[i];
        if (s->is_mmap) return rt_cfo_fail(c, "ERR_INVALID_ARG", RT_MMAP_OP_ERR);
    } else {
        uint64_t h = 0;
        if (!resolve_ref(c->st, c->toks[i], c->in_batch, c->reg_h, c->cur_op, &h,
                         c->errcode, c->errbuf, c->errsz)) return false;
        s = rt_lookup_handle(c->st, h);
        if (!s) return rt_cfo_fail(c, "ERR_STALE_HANDLE", "stale handle");
    }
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
    /* Typed table storage: [cos | sin] of (S, half) each, f32 or f64 by phase dtype; the stack
     * table keeps this frame under 64 KiB, larger tables take the heap. */
    union { float f[RT_CFO_ROPE_STACK_TAB]; double d[RT_CFO_ROPE_STACK_TAB]; } stack_tab;
    void *tb = NULL;
    float *tf = NULL;
    double *td = NULL;
    if (rows > 0) {
        int64_t cnt = 0, bytes = 0;
        if (!rt_cfo_mul(c, tab, 2, &cnt) ||
            !rt_cfo_mul(c, cnt, phase64 ? (int64_t)sizeof(double) : (int64_t)sizeof(float), &bytes)) return false;
        tb = cnt <= RT_CFO_ROPE_STACK_TAB ? (void *)&stack_tab : malloc((size_t)bytes);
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
    bool par = work >= (kind == 0 ? RT_CFO_SDPA_PAR_WORK : RT_CFO_SDPA_BWD_PAR_WORK);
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
#if RT_CFO_CAN_AVX512
    if (rt_cfo_has_avx512() && kind == 0 && dt == DT_F32 && Sk >= 64 && D <= 128 && Sk <= 4096) {
        int64_t npan = (Sk + 63) >> 6;
        size_t spt = ((size_t)(npan * 64) * (size_t)(D + 6) * sizeof(float) + 63u) & ~(size_t)63u;
        void *scr = rt_qd_scratch(c->st, (size_t)q_threads * spt);
        if (!scr) return rt_cfo_fail(c, "ERR_OOM", "OOM allocating SDPA scratch");
        a.scratch = scr;
        a.spt = (int64_t)spt;
    } else
#endif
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
        rt_qd_scratch_trim(c->st);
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
    rt_qd_scratch_trim(c->st);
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
        /* optim.aln scale-grad-tree: +Inf max_norm means no clipping (coef=1.0), else min(1, max/(norm+1e-6)). */
        if (isfinite(max_norm)) {
            double r = max_norm / (norm + 1e-6);
            a.f1 = isnan(r) ? r : (r < 1.0 ? r : 1.0);
        } else {
            a.f1 = 1.0;
        }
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

/* CPU_WPACK fmt w s|0 n k: builds a resident inference repack of weight w ([n, k] f32 for fmt
 * f32 / bf16; q8_0-packed u8 + f32 scales s for q8_vnni / q8_0; q4_g32-packed u8 + scales for q4_g32),
 * registers it against w (rt_gemm.h), and returns it as a fresh u8 handle owned by the caller:
 * freeing that handle unregisters the pack. Fails with ERR_UNSUPPORTED when this build or CPU
 * lacks the format's kernels, so callers never silently get a different precision. */
static bool rt_cfo_wpack(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 6)) return false;
    const char *f = c->toks[1];
    int fmt = strcmp(f, "f32") == 0 ? RT_WPACK_F32 : strcmp(f, "bf16") == 0 ? RT_WPACK_BF16
            : strcmp(f, "q8_vnni") == 0 ? RT_WPACK_Q8 : strcmp(f, "q4_g32") == 0 ? RT_WPACK_Q4
            : strcmp(f, "q8_0") == 0 ? RT_WPACK_Q80 : 0;
    if (fmt == 0) return rt_cfo_fail(c, "ERR_PARSE", "format must be f32, bf16, q8_vnni, q8_0 or q4_g32");
    RtSlot *w = NULL, *s = NULL;
    int64_t n = 0, k = 0, nk = 0, bytes = 0;
    if (!rt_cfo_ref(c, 2, &w) || !rt_cfo_opt_ref(c, 3, &s) || !rt_cfo_i64(c, 4, 1, &n) ||
        !rt_cfo_i64(c, 5, 1, &k) || !rt_cfo_mul(c, n, k, &nk)) return false;
    bool quant = fmt == RT_WPACK_Q8 || fmt == RT_WPACK_Q4 || fmt == RT_WPACK_Q80;
    if (quant != (s != NULL)) return rt_cfo_fail(c, "ERR_INVALID_ARG", "scales are required exactly for quantized formats");
    if (!quant && (w->dtype != DT_F32 || w->numel != nk))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "f32/bf16 packs need an [n, k] f32 weight");
    if ((fmt == RT_WPACK_Q8 || fmt == RT_WPACK_Q80) && (w->dtype != DT_U8 || w->numel != nk || s->dtype != DT_F32 || s->numel != n))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "q8_vnni / q8_0 packs need q8_0 weights [n, k] and scales [n]");
    if (fmt == RT_WPACK_Q4 && ((k % 32) != 0 || w->dtype != DT_U8 || w->numel != nk / 2 ||
                               s->dtype != DT_F32 || s->numel != nk / 32))
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "q4_g32 packs need q4_g32 weights [n, k/2] and scales [n, k/32]");
    if (quant && k > 65536) return rt_cfo_fail(c, "ERR_INVALID_ARG", "quantized packs need k <= 65536");
    bool sized = fmt == RT_WPACK_F32 ? rt_wpack_f32_bytes(n, k, &bytes)
               : fmt == RT_WPACK_BF16 ? rt_wpack_bf16_bytes(n, k, &bytes)
               : fmt == RT_WPACK_Q8 ? rt_wpack_q8_bytes(n, k, &bytes)
               : fmt == RT_WPACK_Q80 ? rt_wpack_q80_bytes(n, k, &bytes) : rt_wpack_q4_bytes(n, k, &bytes);
    if (!sized) return rt_cfo_fail(c, "ERR_INVALID_ARG", "pack size overflow");
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, DT_U8, bytes, false, &o)) return false;
    uint8_t *dst = (uint8_t *)o->host_ptr;
    bool built = fmt == RT_WPACK_F32 ? rt_wpack_build_f32(c->st, (const float *)w->host_ptr, dst, n, k)
               : fmt == RT_WPACK_BF16 ? rt_wpack_build_bf16(c->st, (const float *)w->host_ptr, dst, n, k)
               : fmt == RT_WPACK_Q80 ? rt_wpack_build_q80(c->st, (const uint8_t *)w->host_ptr, dst, n, k)
               : rt_wpack_build_q(c->st, (const uint8_t *)w->host_ptr, (const float *)s->host_ptr, dst, n, k,
                                  fmt == RT_WPACK_Q4);
    if (!built) return rt_cfo_fail(c, "ERR_UNSUPPORTED", "this build or CPU lacks the packed kernels for this format");
    if (!rt_wpack_register(c->st, rt_wpack_slot_handle(c->st, w), w->host_ptr, s,
                           *c->out_h, fmt, n, k))
        return rt_cfo_fail(c, "ERR_OOM", "weight pack registry is full");
    return true;
}

/* CPU_POOL_PIN idle: pins the session pool to its most idle CPUs (rt_cpu_fused_ops.h) and returns
 * an i64 tensor of the CPU each pool tid runs on (-1 where pinning failed; empty when unavailable). */
static bool rt_cfo_pool_pin(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 2)) return false;
    if (strcmp(c->toks[1], "idle") != 0) return rt_cfo_fail(c, "ERR_PARSE", "mode must be idle");
    int64_t cpus[RT_POOL_MAX_THREADS];
    int nt = rt_pool_pin_idle(c->st, cpus, RT_POOL_MAX_THREADS);
    RtSlot *o = NULL;
    if (!rt_cfo_alloc(c, DT_I64, nt, false, &o)) return false;
    if (nt > 0) memcpy(o->host_ptr, cpus, (size_t)nt * sizeof(int64_t));
    return true;
}

/* CPU_QD_PACK_FILE fmt path offset n k heads sc_slot: single-pass mmap-backed GGUF tensor pack. */
static bool rt_cfo_qd_pack_file(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 8)) return false;
    int64_t offset = 0, n = 0, k = 0, heads = 0;
    RtSlot *sc = NULL;
    if (!rt_cfo_i64(c, 3, 0, &offset) || !rt_cfo_i64(c, 4, 1, &n) ||
        !rt_cfo_i64(c, 5, 1, &k) || !rt_cfo_i64(c, 6, 0, &heads) ||
        !rt_cfo_ref(c, 7, &sc))
        return false;
    return rt_qd_op_pack_file(c->st, c->toks[1], c->toks[2], offset, n, k, heads, sc,
                              c->out_h, c->errcode, c->errbuf, c->errsz);
}

/* CPU_LLAMA_VERIFY_F32 desc_i64 meta_i32 kv_i64 M [strict]: fused persistent-pool M-token FP32
 * verification. strict = 1 fails with WPACK_ACTIVE when a projection or lm_head weight has a non-f32
 * CPU_WPACK, so a caller standing in for the plan decode never reads raw rows the plan would not. */
static bool rt_cfo_llama_verify_f32(RtCfoCtx *c) {
    if (c->ntoks != 6 && !rt_cfo_argc(c, 5)) return false;
    RtSlot *desc = NULL, *meta = NULL, *kv = NULL;
    int64_t m = 0, strict = 0;
    if (!rt_cfo_ref(c, 1, &desc) || !rt_cfo_ref(c, 2, &meta) || !rt_cfo_ref(c, 3, &kv) ||
        !rt_cfo_i64(c, 4, 1, &m))
        return false;
    if (c->ntoks == 6 && !rt_cfo_i64(c, 5, 0, &strict)) return false;
    if (strict > 1) return rt_op_err(c->errcode, c->errbuf, c->errsz, "BAD_ARGS", "CPU_LLAMA_VERIFY_F32 strict must be 0 or 1");
    return rt_op_llama_verify_f32(c->st, desc, meta, kv, m, strict == 1, c->out_h, c->errcode, c->errbuf, c->errsz);
}

/* CPU_LLAMA_SPEC_RUN packed_desc meta k_draft max_new: single-RPC speculative decode loop. */
static bool rt_cfo_llama_spec_run(RtCfoCtx *c) {
    if (!rt_cfo_argc(c, 5)) return false;
    RtSlot *pack = NULL, *meta = NULL;
    int64_t kd = 0, mn = 0;
    if (!rt_cfo_ref(c, 1, &pack) || !rt_cfo_ref(c, 2, &meta) ||
        !rt_cfo_i64(c, 3, 0, &kd) || !rt_cfo_i64(c, 4, 1, &mn))
        return false;
    return rt_op_llama_spec_run(c->st, pack, meta, kd, mn,
                                c->out_h, c->errcode, c->errbuf, c->errsz);
}

#include "rt_cpu_pr1_ops.h"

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
    "CPU_ADAMW_M", "CPU_ADAMW_V", "CPU_ADAMW_PARAM",
    "CPU_WPACK", "CPU_POOL_PIN", "CPU_QD_PACK_FILE", "CPU_LLAMA_VERIFY_F32", "CPU_LLAMA_SPEC_RUN",
    "CPU_PAD_1D", "CPU_PAD_2D", "CPU_ROPE_INTERLEAVED", "CPU_SDPA_BIAS_FWD",
    "CPU_CONV1D_FWD", "CPU_CONV2D_FWD", "CPU_CONV_TRANSPOSE2D_FWD", "CPU_ISTFT_F64"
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

/* Allowlist of pure/stateless CPU_* verbs safe inside compiled plans (POP_CPU_VERB & dlpack plan_run_ptrs).
 * Excludes stateful/side-effecting verbs (CPU_WPACK, CPU_POOL_PIN, CPU_QD_PACK_FILE, CPU_LLAMA_*). */
static bool rt_cpu_fused_is_plan_verb(const char *v) {
    int idx = rt_cpu_fused_verb_index(v);
    if (idx < 0) return false;
    return !(idx >= 23 && idx <= 27);
}

/* Executes a CPU_* fused verb with optional pre-resolved direct_slots[i] (safe for dlpack plan_run_ptrs). */
static int rt_cpu_fused_exec_slots(RtState *st, char **toks, int ntoks, bool in_batch,
                                   const uint64_t *reg_h, int cur_op, RtSlot *const *direct_slots,
                                   uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    int idx = rt_cpu_fused_verb_index(ntoks > 0 ? toks[0] : NULL);
    if (idx < 0) return 0;
    RtCfoCtx c = { st, toks, ntoks, in_batch, reg_h, cur_op, out_h, errcode, errbuf, errsz, -1, direct_slots };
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
        case 23: ok = rt_cfo_wpack(&c); break;
        case 24: ok = rt_cfo_pool_pin(&c); break;
        case 25: ok = rt_cfo_qd_pack_file(&c); break;
        case 26: ok = rt_cfo_llama_verify_f32(&c); break;
        case 27: ok = rt_cfo_llama_spec_run(&c); break;
        case 28: ok = rt_cfo_pad_1d(&c); break;
        case 29: ok = rt_cfo_pad_2d(&c); break;
        case 30: ok = rt_cfo_rope_interleaved(&c); break;
        case 31: ok = rt_cfo_sdpa_bias_fwd(&c); break;
        case 32: ok = rt_cfo_conv1d_fwd(&c); break;
        case 33: ok = rt_cfo_conv2d_fwd(&c); break;
        case 34: ok = rt_cfo_conv_transpose2d_fwd(&c); break;
        case 35: ok = rt_cfo_istft_f64(&c); break;
        default: ok = rt_cfo_adam_param(&c); break;
    }
    if (!ok) {
        if (c.out_slot > 0) rt_free_slot_idx(st, c.out_slot);
        *out_h = 0;
        return -1;
    }
    return 1;
}

/* Executes a CPU_* fused verb: returns 0 when toks[0] is not one, 1 on success, -1 on error
 * (errcode/errbuf set, *out_h == 0, no slot leaked). */
static int rt_cpu_fused_exec(RtState *st, char **toks, int ntoks, bool in_batch,
                             const uint64_t *reg_h, int cur_op, uint64_t *out_h,
                             char *errcode, char *errbuf, size_t errsz) {
    return rt_cpu_fused_exec_slots(st, toks, ntoks, in_batch, reg_h, cur_op, NULL,
                                   out_h, errcode, errbuf, errsz);
}

#endif
