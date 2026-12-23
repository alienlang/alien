#ifndef ALIEN_ML_RT_HSTU_OPS_H
#define ALIEN_ML_RT_HSTU_OPS_H

/* -------------------------------------------------------------------------
 * Fused Tiled Jagged Flash-HSTU Attention (ICML 2024 HSTU + FlashAttention-2)
 *
 * O(S)-memory tiled CPU implementation with AVX-512F outer-product FMA
 * microkernels and portable C11 scalar fallback. Zero [B, H, S, S] allocation.
 *
 * Forward (HSTU_ATTN_FWD):
 *   Q, K, V : [total_L, H, D] f32
 *   offsets : [B + 1] i64 or i32 (CSR sequence boundaries, 0 = off[0] <= ... <= off[B] = total_L)
 *   rel_bias: optional [bias_H, 2 * max_S - 1] f32 (bias_H in {1, H}) or NULL
 *   O       : [total_L, H, D] f32
 *
 * Backward (HSTU_ATTN_BWD):
 *   dO, Q, K, V, offsets, rel_bias -> packed f32 buffer:
 *     [dQ (n_qkv) | dK (n_qkv) | dV (n_qkv) | d_rel_bias (bias_numel)]
 * ------------------------------------------------------------------------- */

#define HSTU_BR 32
#define HSTU_BC 32
#define HSTU_DC 64
/* Fixed number of d_rel_bias partial buffers in the parallel backward (never the live thread count),
 * so the reduction order and thus every output bit is independent of scheduling and ALIEN_ML_THREADS. */
#define HSTU_BWD_BIAS_CHUNKS 16
#define HSTU_DENSE_SCRATCH_FLOATS ((int64_t)16 * 1024 * 1024)

#include <float.h>

/* Shared flat C-ABI structs matching ext/ml/kernels/rt_hstu_ops_leaves.aln. */
typedef struct {
    int64_t b, h, q0, work;
} RtHstuFwdTask;

typedef struct {
    int64_t bh, work;
} RtHstuBwdOrder;

typedef struct {
    int64_t flags, q_dt, k_dt, v_dt, do_dt, offs_dt, bias_dt;
    int64_t q_numel, k_numel, v_numel, do_numel, offs_numel, bias_numel;
    int64_t n_batch, total_l, n_heads, head_dim, max_s, bias_h, norm_mode, causal;
    uint64_t scale_bits;
    int64_t pad0, pad1;
} RtHstuValReq;

typedef struct {
    int64_t err, is_dense, is_bf16, bb, hb, n_qkv, bias_numel, three_qkv, total_out, b_plus_1;
    uint64_t offs_heap_bytes;
    int64_t n_live, n_pairs, n_fwd_tasks, use_bh, fwd_par, bwd_par, max_t, n_bwd_chunks;
    uint64_t chunk_dbias_elems, total_pairs_x2;
    int64_t flags_out;
} RtHstuPlan;

typedef struct {
    int64_t w0, n_pairs, n_live, n_heads, causal, need_scratch, budget, ord_cap, par, max_s;
    int64_t out_w1, out_max_t, out_max_r, out_has_order;
} RtHstuWaveReq;

_Static_assert(sizeof(RtHstuFwdTask) == 32 && offsetof(RtHstuFwdTask, b) == 0 && offsetof(RtHstuFwdTask, h) == 8 &&
                   offsetof(RtHstuFwdTask, q0) == 16 && offsetof(RtHstuFwdTask, work) == 24 &&
                   sizeof(RtHstuBwdOrder) == 16 && offsetof(RtHstuBwdOrder, bh) == 0 &&
                   offsetof(RtHstuBwdOrder, work) == 8,
               "RtHstuFwdTask/RtHstuBwdOrder ABI layouts must match rt_hstu_ops_leaves.aln");
_Static_assert(sizeof(RtHstuValReq) == 192 && offsetof(RtHstuValReq, flags) == 0 && offsetof(RtHstuValReq, q_dt) == 8 &&
                   offsetof(RtHstuValReq, k_dt) == 16 && offsetof(RtHstuValReq, v_dt) == 24 &&
                   offsetof(RtHstuValReq, do_dt) == 32 && offsetof(RtHstuValReq, offs_dt) == 40 &&
                   offsetof(RtHstuValReq, bias_dt) == 48 && offsetof(RtHstuValReq, q_numel) == 56 &&
                   offsetof(RtHstuValReq, k_numel) == 64 && offsetof(RtHstuValReq, v_numel) == 72 &&
                   offsetof(RtHstuValReq, do_numel) == 80 && offsetof(RtHstuValReq, offs_numel) == 88 &&
                   offsetof(RtHstuValReq, bias_numel) == 96 && offsetof(RtHstuValReq, n_batch) == 104 &&
                   offsetof(RtHstuValReq, total_l) == 112 && offsetof(RtHstuValReq, n_heads) == 120 &&
                   offsetof(RtHstuValReq, head_dim) == 128 && offsetof(RtHstuValReq, max_s) == 136 &&
                   offsetof(RtHstuValReq, bias_h) == 144 && offsetof(RtHstuValReq, norm_mode) == 152 &&
                   offsetof(RtHstuValReq, causal) == 160 && offsetof(RtHstuValReq, scale_bits) == 168 &&
                   offsetof(RtHstuValReq, pad0) == 176 && offsetof(RtHstuValReq, pad1) == 184,
               "RtHstuValReq ABI layout must match rt_hstu_ops_leaves.aln");
_Static_assert(sizeof(RtHstuPlan) == 176 && offsetof(RtHstuPlan, err) == 0 && offsetof(RtHstuPlan, is_dense) == 8 &&
                   offsetof(RtHstuPlan, is_bf16) == 16 && offsetof(RtHstuPlan, bb) == 24 &&
                   offsetof(RtHstuPlan, hb) == 32 && offsetof(RtHstuPlan, n_qkv) == 40 &&
                   offsetof(RtHstuPlan, bias_numel) == 48 && offsetof(RtHstuPlan, three_qkv) == 56 &&
                   offsetof(RtHstuPlan, total_out) == 64 && offsetof(RtHstuPlan, b_plus_1) == 72 &&
                   offsetof(RtHstuPlan, offs_heap_bytes) == 80 && offsetof(RtHstuPlan, n_live) == 88 &&
                   offsetof(RtHstuPlan, n_pairs) == 96 && offsetof(RtHstuPlan, n_fwd_tasks) == 104 &&
                   offsetof(RtHstuPlan, use_bh) == 112 && offsetof(RtHstuPlan, fwd_par) == 120 &&
                   offsetof(RtHstuPlan, bwd_par) == 128 && offsetof(RtHstuPlan, max_t) == 136 &&
                   offsetof(RtHstuPlan, n_bwd_chunks) == 144 && offsetof(RtHstuPlan, chunk_dbias_elems) == 152 &&
                   offsetof(RtHstuPlan, total_pairs_x2) == 160 && offsetof(RtHstuPlan, flags_out) == 168,
               "RtHstuPlan ABI layout must match rt_hstu_ops_leaves.aln");
_Static_assert(sizeof(RtHstuWaveReq) == 112 && offsetof(RtHstuWaveReq, w0) == 0 &&
                   offsetof(RtHstuWaveReq, n_pairs) == 8 && offsetof(RtHstuWaveReq, n_live) == 16 &&
                   offsetof(RtHstuWaveReq, n_heads) == 24 && offsetof(RtHstuWaveReq, causal) == 32 &&
                   offsetof(RtHstuWaveReq, need_scratch) == 40 && offsetof(RtHstuWaveReq, budget) == 48 &&
                   offsetof(RtHstuWaveReq, ord_cap) == 56 && offsetof(RtHstuWaveReq, par) == 64 &&
                   offsetof(RtHstuWaveReq, max_s) == 72 && offsetof(RtHstuWaveReq, out_w1) == 80 &&
                   offsetof(RtHstuWaveReq, out_max_t) == 88 && offsetof(RtHstuWaveReq, out_max_r) == 96 &&
                   offsetof(RtHstuWaveReq, out_has_order) == 104,
               "RtHstuWaveReq ABI layout must match rt_hstu_ops_leaves.aln");
_Static_assert(HSTU_BR == 32 && HSTU_BC == 32 && HSTU_DC == 64 && HSTU_BWD_BIAS_CHUNKS == 16 &&
                   HSTU_DENSE_SCRATCH_FLOATS == 16777216 && RT_POOL_MAX_THREADS == 16 && DT_F32 == 0 && DT_I32 == 2 &&
                   DT_I64 == 4 && DT_BF16 == 8,
               "RtHstu constants/enums must match rt_hstu_ops_leaves.aln");

#ifdef ALIEN_ML_HAVE_W7B_LEAVES
extern int64_t hstu_as_validate_meta(const uint8_t *req, int64_t rlen, uint8_t *plan, int64_t plen);
extern int64_t hstu_as_scan_offsets(const uint8_t *raw_offs, int64_t rolen, uint8_t *out_offs, int64_t oolen,
                                    const uint8_t *req, int64_t rlen, uint8_t *plan, int64_t plen);
extern int64_t hstu_as_build_fwd_tasks(const uint8_t *offs, int64_t olen, int64_t n_batch, int64_t n_heads,
                                       int64_t causal, int64_t use_bh, uint8_t *tasks_out, int64_t tlen,
                                       int64_t n_tasks);
extern int64_t hstu_as_parse_scratch_budget(const uint8_t *env, int64_t elen);
extern int64_t hstu_as_dense_bwd_plan(const uint8_t *offs, int64_t olen, int64_t n_batch, int64_t n_heads, int64_t bb,
                                      int64_t hb, int64_t causal, int64_t budget, uint8_t *live_b_out, int64_t lblen,
                                      uint8_t *seq_off_out, int64_t solen, uint8_t *out, int64_t outlen);
extern int64_t hstu_as_dense_pair_off(const uint8_t *seq_off, int64_t solen, const uint8_t *live_b, int64_t lblen,
                                      const uint8_t *offs, int64_t olen, int64_t n_live, int64_t n_heads,
                                      int64_t causal, int64_t p);
extern int64_t hstu_as_dense_wave_step(const uint8_t *seq_off, int64_t solen, const uint8_t *live_b, int64_t lblen,
                                       const uint8_t *offs, int64_t olen, uint8_t *ord_out, int64_t ordlen,
                                       uint8_t *wreq, int64_t wlen);
extern int64_t hstu_as_geom(int64_t op, int64_t a, int64_t b, int64_t c, int64_t d);
extern int64_t hstu_as_transpose_u32_tile32(const uint8_t *src, int64_t slen, uint8_t *dst, int64_t dlen, int64_t rows,
                                            int64_t cols);
#else
#error "ext/ml/rt_hstu_ops.h requires -DALIEN_ML_HAVE_W7B_LEAVES + rt_hstu_ops_leaves.o"
#endif

/* Per-worker 64-byte-aligned scratch workspace for HSTU tiled kernels.
 * Kept off the thread stack and cached on RtState across HSTU calls so worker
 * and calling threads stay well within <= 32 KiB stack frames under ulimit -s 256. */
typedef union {
    struct {
        _Alignas(64) float O_tile[HSTU_BR * 128];
        _Alignas(64) float Q_tile[HSTU_BR * 128];
        _Alignas(64) float B_T[128 * HSTU_BC];
    } fwd_qtile;
    struct {
        _Alignas(64) float V_tile[HSTU_BC * 128];
        _Alignas(64) float K_T[128 * HSTU_BC];
        _Alignas(64) float Q_bh[16384];
        _Alignas(64) float O_bh[16384];
    } fwd_bh;
    struct {
        _Alignas(64) float dK_tile[HSTU_BC * 128];
        _Alignas(64) float dV_tile[HSTU_BC * 128];
        _Alignas(64) float K_tile[HSTU_BC * 128];
        _Alignas(64) float K_T[128 * HSTU_BC];
        _Alignas(64) float V_T[128 * HSTU_BC];
        _Alignas(64) float Q_bh[16384];
        _Alignas(64) float dO_bh[16384];
        _Alignas(64) float dQ_bh[16384];
    } bwd_bh;
    struct {
        _Alignas(64) float O_tile[HSTU_BR * 256];
    } fwd_bf16;
} RtHstuWorkScratch;

static int rt_hstu_pool_nt(RtPool *pool, int max_t) {
    if (max_t > 1 && pool && !pool->initialized) rt_pool_init(pool);
    return (int)hstu_as_geom(5, max_t, pool ? pool->nworkers : 0, pool ? pool->nthreads : 0, 0);
}

static void rt_hstu_scratch_free(RtState *st) {
    if (!st || !st->hstu_scratch) return;
    free(st->hstu_scratch);
    st->hstu_scratch = NULL;
    st->hstu_scratch_cap = 0;
}

/* Returns a 64-byte-aligned array of at least nt RtHstuWorkScratch workspaces,
 * cached on RtState across HSTU calls. Returns NULL on OOM so kernels fall back
 * cleanly to the non-tiled path. */
static RtHstuWorkScratch *rt_hstu_scratch_acquire(RtState *st, int nt) {
    if (!st || nt <= 0) return NULL;
    if (st->hstu_scratch && st->hstu_scratch_cap >= nt) return (RtHstuWorkScratch *)st->hstu_scratch;
    int64_t bytes = hstu_as_geom(6, nt, (int64_t)sizeof(RtHstuWorkScratch), 0, 0);
    if (bytes < 0) return NULL;
    void *ptr = NULL;
    if (posix_memalign(&ptr, 64, (size_t)bytes) != 0 || !ptr) return NULL;
    free(st->hstu_scratch);
    st->hstu_scratch = ptr;
    st->hstu_scratch_cap = nt;
    return (RtHstuWorkScratch *)ptr;
}

static inline float hstu_norm_scale(int64_t L_b, int64_t max_S, int norm_mode) {
    if (norm_mode == 0) return (max_S > 0) ? (1.0f / (float)max_S) : 0.0f;
    if (norm_mode == 1) return (L_b > 0) ? (1.0f / (float)L_b) : 0.0f;
    return 1.0f;
}

static inline bool hstu_dense_bias_decode(int64_t bias_H, int64_t B, int64_t H, int64_t *out_Bb, int64_t *out_Hb) {
    int64_t code = hstu_as_geom(7, bias_H, 0, 0, 0);
    if (code < 0) return false;
    *out_Bb = (code & 2) ? B : 1;
    *out_Hb = (code & 1) ? H : 1;
    return true;
}

static inline void hstu_silu_and_grad_scalar(float s, float *out_silu, float *out_dsilu) {
    uint32_t u = rt_f32_bits(s), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) {
        *out_silu = s;
        *out_dsilu = s;
        return;
    }
    if (ax > rt_f32_abs_bits(87.0f)) {
        if (u >> 31) {
            *out_silu = 0.0f;
            *out_dsilu = 0.0f;
        } else {
            *out_silu = s;
            *out_dsilu = 1.0f;
        }
        return;
    }
    float sig, one_m_sig;
    if (!(u >> 31)) {
        float e = expf(-s);
        float inv = 1.0f / (1.0f + e);
        sig = inv;
        one_m_sig = e * inv;
    } else {
        float e = expf(s);
        float inv = 1.0f / (1.0f + e);
        sig = e * inv;
        one_m_sig = inv;
    }
    *out_silu = s * sig;
    *out_dsilu = sig * (1.0f + s * one_m_sig);
}

static inline float hstu_silu_scalar(float s) {
    uint32_t u = rt_f32_bits(s), ax = u & 0x7fffffffu;
    if (ax > 0x7f800000u) return s;
    if (ax > rt_f32_abs_bits(87.0f)) return (u >> 31) ? 0.0f : s;
    if (!(u >> 31)) {
        float e = expf(-s);
        return s / (1.0f + e);
    }
    float e = expf(s);
    return s * (e / (1.0f + e));
}

#if defined(__AVX512F__)
static inline __mmask16 hstu_mask16(int count) {
    if (count >= 16) return (__mmask16)0xFFFFu;
    if (count <= 0) return (__mmask16)0u;
    return (__mmask16)((1u << (unsigned)count) - 1u);
}

/* Fast FMA Estrin-scheme exp(x) for x in [-87, 0]: <= 3.6 ULP max error vs double
 * (measured 3.52 ULP exhaustively over [-87, 0]), half the latency and instructions
 * of non-FMA Horner under -ffp-contract=off. */
static inline __m512 hstu_exp_fma_avx512(__m512 x) {
    const __m512 inv_ln2 = _mm512_set1_ps(1.44269504088896341f);
    const __m512 ln2_hi = _mm512_set1_ps(0.693359375f);
    const __m512 ln2_lo = _mm512_set1_ps(-2.12194440e-4f);
    const __m512 vone = _mm512_set1_ps(1.0f);
    __m512 fx = _mm512_roundscale_ps(_mm512_mul_ps(x, inv_ln2), _MM_FROUND_TO_NEAREST_INT | _MM_FROUND_NO_EXC);
    __m512 r = _mm512_fnmadd_ps(fx, ln2_hi, x);
    r = _mm512_fnmadd_ps(fx, ln2_lo, r);
    __m512 r2 = _mm512_mul_ps(r, r);
    __m512 r4 = _mm512_mul_ps(r2, r2);
    __m512 p01 = _mm512_add_ps(vone, r);
    __m512 p23 = _mm512_fmadd_ps(_mm512_set1_ps(1.6666667e-1f), r, _mm512_set1_ps(5.0000000e-1f));
    __m512 p45 = _mm512_fmadd_ps(_mm512_set1_ps(8.3333338e-3f), r, _mm512_set1_ps(4.1666668e-2f));
    __m512 p03 = _mm512_fmadd_ps(p23, r2, p01);
    __m512 p46 = _mm512_fmadd_ps(_mm512_set1_ps(1.3888889e-3f), r2, p45);
    __m512 p = _mm512_fmadd_ps(p46, r4, p03);
    __m512i ki = _mm512_cvtps_epi32(fx);
    __m512i pow2i = _mm512_slli_epi32(_mm512_add_epi32(ki, _mm512_set1_epi32(127)), 23);
    return _mm512_mul_ps(p, _mm512_castsi512_ps(pow2i));
}

/* SiLU lane classes from the bit patterns of s: NaN, s < 0, s < -87, s > 87, and min(|s|, 87). A quiet NaN
 * score made MINPS (the old clamp) raise FE_INVALID, and clang lowers _CMP_LT_OQ / _CMP_GT_OQ to the signaling
 * VCMPLTPS / VCMPGTPS, so an FP-trapping daemon died with SIGFPE where the scalar SiLU returns NaN. Integer
 * compares give the same masks and clamp on every non-NaN lane (|s| bits order as unsigned integers); NaN
 * lanes clamp to 87 as before and are overwritten with s by the callers' last blend. */
typedef struct {
    __mmask16 nan, neg, bad, lt_m87, gt_87;
    __m512 ax_c;
} HstuSiluLanes;

static inline HstuSiluLanes hstu_silu_lanes_avx512(__m512 s) {
    const __m512i bits = _mm512_castps_si512(s);
    const __m512i b87 = _mm512_castps_si512(_mm512_set1_ps(87.0f));
    const __m512i ax = _mm512_and_si512(bits, _mm512_set1_epi32(0x7fffffff));
    __mmask16 sign = _mm512_cmplt_epi32_mask(bits, _mm512_setzero_si512());
    __mmask16 big = _mm512_cmpgt_epu32_mask(ax, b87);
    HstuSiluLanes r;
    r.nan = _mm512_cmpgt_epu32_mask(ax, _mm512_set1_epi32(0x7f800000));
    r.neg = (__mmask16)(sign & _mm512_cmpneq_epi32_mask(ax, _mm512_setzero_si512()));
    r.bad = big;
    r.lt_m87 = (__mmask16)(sign & big & ~r.nan);
    r.gt_87 = (__mmask16)(~sign & big & ~r.nan);
    r.ax_c = _mm512_castsi512_ps(_mm512_min_epu32(ax, b87));
    return r;
}

static inline __m512 hstu_silu_scaled_avx512(__m512 s, __m512 norm_scale) {
    const __m512 vzero = _mm512_setzero_ps();
    const __m512 vone = _mm512_set1_ps(1.0f);

    HstuSiluLanes ln = hstu_silu_lanes_avx512(s);
    __mmask16 nan_m = ln.nan;
    __m512 sc = _mm512_mask_mov_ps(s, ln.bad, vzero);
    __m512 e = hstu_exp_fma_avx512(_mm512_sub_ps(vzero, ln.ax_c));
    /* denom = 1 + e is in [1, 2]; rcp14 + 1 NR step gives <= 2.0 ULP max error on the
     * full sigmoid factor 1/(1+e) (measured 1.97 ULP over [-87, 0]) at 6x div throughput. */
    __m512 denom = _mm512_add_ps(vone, e);
    __m512 r0 = _mm512_rcp14_ps(denom);
    __m512 inv = _mm512_fmadd_ps(_mm512_fnmadd_ps(denom, r0, vone), r0, r0);

    __mmask16 neg_m = ln.neg;
    __m512 sig = _mm512_mask_blend_ps(neg_m, inv, _mm512_mul_ps(e, inv));

    __mmask16 lt_m87 = ln.lt_m87;
    __mmask16 gt_87 = ln.gt_87;
    __m512 silu = _mm512_mul_ps(sc, sig);
    silu = _mm512_mask_blend_ps(gt_87, silu, s);
    silu = _mm512_mask_blend_ps(lt_m87, silu, vzero);
    __m512 scaled = _mm512_mul_ps(silu, norm_scale);
    return _mm512_mask_blend_ps(nan_m, scaled, s);
}

static inline void hstu_silu_and_grad_avx512(__m512 s, __m512 *out_silu, __m512 *out_dsilu) {
    const __m512 vzero = _mm512_setzero_ps();
    const __m512 vone = _mm512_set1_ps(1.0f);

    HstuSiluLanes ln = hstu_silu_lanes_avx512(s);
    __mmask16 nan_m = ln.nan;
    __m512 sc = _mm512_mask_mov_ps(s, ln.bad, vzero);
    __m512 e = hstu_exp_fma_avx512(_mm512_sub_ps(vzero, ln.ax_c));
    __m512 denom = _mm512_add_ps(vone, e);
    __m512 r0 = _mm512_rcp14_ps(denom);
    __m512 inv = _mm512_fmadd_ps(_mm512_fnmadd_ps(denom, r0, vone), r0, r0);
    __m512 e_inv = _mm512_mul_ps(e, inv);

    __mmask16 neg_m = ln.neg;
    __m512 sig = _mm512_mask_blend_ps(neg_m, inv, e_inv);
    __m512 one_m_sig = _mm512_mask_blend_ps(neg_m, e_inv, inv);

    __mmask16 lt_m87 = ln.lt_m87;
    __mmask16 gt_87 = ln.gt_87;

    __m512 silu = _mm512_mul_ps(sc, sig);
    silu = _mm512_mask_blend_ps(gt_87, silu, s);
    silu = _mm512_mask_blend_ps(lt_m87, silu, vzero);
    silu = _mm512_mask_blend_ps(nan_m, silu, s);

    __m512 dsilu = _mm512_mul_ps(sig, _mm512_fmadd_ps(sc, one_m_sig, vone));
    dsilu = _mm512_mask_blend_ps(gt_87, dsilu, vone);
    dsilu = _mm512_mask_blend_ps(lt_m87, dsilu, vzero);
    dsilu = _mm512_mask_blend_ps(nan_m, dsilu, s);

    *out_silu = silu;
    *out_dsilu = dsilu;
}

/* Pack B[0..n, 0..dc] transposed into B_T[dc][32] using 4x4 SSE transposes (row-major reads). */
static inline void hstu_pack_bt_avx512(const float *B_base, int64_t row_st, int n, int dc, float *B_T) {
    if (n < HSTU_BC) memset(B_T, 0, (size_t)dc * HSTU_BC * sizeof(float));
    int j = 0;
    for (; j + 4 <= n; j += 4) {
        const float *b0 = B_base + (int64_t)(j + 0) * row_st;
        const float *b1 = B_base + (int64_t)(j + 1) * row_st;
        const float *b2 = B_base + (int64_t)(j + 2) * row_st;
        const float *b3 = B_base + (int64_t)(j + 3) * row_st;
        int dd = 0;
        for (; dd + 4 <= dc; dd += 4) {
            __m128 r0 = _mm_loadu_ps(b0 + dd);
            __m128 r1 = _mm_loadu_ps(b1 + dd);
            __m128 r2 = _mm_loadu_ps(b2 + dd);
            __m128 r3 = _mm_loadu_ps(b3 + dd);
            _MM_TRANSPOSE4_PS(r0, r1, r2, r3);
            _mm_store_ps(B_T + (dd + 0) * HSTU_BC + j, r0);
            _mm_store_ps(B_T + (dd + 1) * HSTU_BC + j, r1);
            _mm_store_ps(B_T + (dd + 2) * HSTU_BC + j, r2);
            _mm_store_ps(B_T + (dd + 3) * HSTU_BC + j, r3);
        }
        for (; dd < dc; ++dd) {
            float *dst = B_T + dd * HSTU_BC + j;
            dst[0] = b0[dd];
            dst[1] = b1[dd];
            dst[2] = b2[dd];
            dst[3] = b3[dd];
        }
    }
    for (; j < n; ++j) {
        const float *bj = B_base + (int64_t)j * row_st;
        for (int dd = 0; dd < dc; ++dd) B_T[dd * HSTU_BC + j] = bj[dd];
    }
}

/* Compute C_tile[m][32] (+)= A[0..m, 0..dc] @ B_T[0..dc, 0..32] with 12x32 / 16x16 register blocking. */
static void hstu_qk_tile_packed_avx512(const float *A_base, const float *B_T, int64_t row_st, int m, int n, int dc,
                                       float *C_tile, bool zero_init) {
    if (n <= 16) {
        int r = 0;
        for (; r + 16 <= m; r += 16) {
            __m512 c[16];
            if (zero_init) {
                for (int u = 0; u < 16; ++u) c[u] = _mm512_setzero_ps();
            } else {
                for (int u = 0; u < 16; ++u) c[u] = _mm512_load_ps(C_tile + (r + u) * HSTU_BC);
            }
            const float *ap[16];
            for (int u = 0; u < 16; ++u) ap[u] = A_base + (int64_t)(r + u) * row_st;
            for (int dd = 0; dd < dc; ++dd) {
                __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
                for (int u = 0; u < 16; ++u) {
                    c[u] = _mm512_fmadd_ps(_mm512_set1_ps(ap[u][dd]), b0, c[u]);
                }
            }
            for (int u = 0; u < 16; ++u) {
                _mm512_store_ps(C_tile + (r + u) * HSTU_BC, c[u]);
                if (zero_init) _mm512_store_ps(C_tile + (r + u) * HSTU_BC + 16, _mm512_setzero_ps());
            }
        }
        for (; r + 4 <= m; r += 4) {
            __m512 c0 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 0) * HSTU_BC);
            __m512 c1 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 1) * HSTU_BC);
            __m512 c2 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 2) * HSTU_BC);
            __m512 c3 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 3) * HSTU_BC);
            const float *a0 = A_base + (int64_t)(r + 0) * row_st;
            const float *a1 = A_base + (int64_t)(r + 1) * row_st;
            const float *a2 = A_base + (int64_t)(r + 2) * row_st;
            const float *a3 = A_base + (int64_t)(r + 3) * row_st;
            for (int dd = 0; dd < dc; ++dd) {
                __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
                c0 = _mm512_fmadd_ps(_mm512_set1_ps(a0[dd]), b0, c0);
                c1 = _mm512_fmadd_ps(_mm512_set1_ps(a1[dd]), b0, c1);
                c2 = _mm512_fmadd_ps(_mm512_set1_ps(a2[dd]), b0, c2);
                c3 = _mm512_fmadd_ps(_mm512_set1_ps(a3[dd]), b0, c3);
            }
            _mm512_store_ps(C_tile + (r + 0) * HSTU_BC, c0);
            _mm512_store_ps(C_tile + (r + 1) * HSTU_BC, c1);
            _mm512_store_ps(C_tile + (r + 2) * HSTU_BC, c2);
            _mm512_store_ps(C_tile + (r + 3) * HSTU_BC, c3);
            if (zero_init) {
                __m512 vz = _mm512_setzero_ps();
                _mm512_store_ps(C_tile + (r + 0) * HSTU_BC + 16, vz);
                _mm512_store_ps(C_tile + (r + 1) * HSTU_BC + 16, vz);
                _mm512_store_ps(C_tile + (r + 2) * HSTU_BC + 16, vz);
                _mm512_store_ps(C_tile + (r + 3) * HSTU_BC + 16, vz);
            }
        }
        for (; r < m; ++r) {
            __m512 c0 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + r * HSTU_BC);
            const float *ar = A_base + (int64_t)r * row_st;
            for (int dd = 0; dd < dc; ++dd) {
                c0 = _mm512_fmadd_ps(_mm512_set1_ps(ar[dd]), _mm512_load_ps(B_T + dd * HSTU_BC), c0);
            }
            _mm512_store_ps(C_tile + r * HSTU_BC, c0);
            if (zero_init) _mm512_store_ps(C_tile + r * HSTU_BC + 16, _mm512_setzero_ps());
        }
        return;
    }

    int r = 0;
    for (; r + 12 <= m; r += 12) {
        __m512 c00, c01, c10, c11, c20, c21, c30, c31;
        __m512 c40, c41, c50, c51, c60, c61, c70, c71;
        __m512 c80, c81, c90, c91, ca0, ca1, cb0, cb1;
        if (zero_init) {
            c00 = c01 = c10 = c11 = c20 = c21 = c30 = c31 = _mm512_setzero_ps();
            c40 = c41 = c50 = c51 = c60 = c61 = c70 = c71 = _mm512_setzero_ps();
            c80 = c81 = c90 = c91 = ca0 = ca1 = cb0 = cb1 = _mm512_setzero_ps();
        } else {
            c00 = _mm512_load_ps(C_tile + (r + 0) * HSTU_BC);
            c01 = _mm512_load_ps(C_tile + (r + 0) * HSTU_BC + 16);
            c10 = _mm512_load_ps(C_tile + (r + 1) * HSTU_BC);
            c11 = _mm512_load_ps(C_tile + (r + 1) * HSTU_BC + 16);
            c20 = _mm512_load_ps(C_tile + (r + 2) * HSTU_BC);
            c21 = _mm512_load_ps(C_tile + (r + 2) * HSTU_BC + 16);
            c30 = _mm512_load_ps(C_tile + (r + 3) * HSTU_BC);
            c31 = _mm512_load_ps(C_tile + (r + 3) * HSTU_BC + 16);
            c40 = _mm512_load_ps(C_tile + (r + 4) * HSTU_BC);
            c41 = _mm512_load_ps(C_tile + (r + 4) * HSTU_BC + 16);
            c50 = _mm512_load_ps(C_tile + (r + 5) * HSTU_BC);
            c51 = _mm512_load_ps(C_tile + (r + 5) * HSTU_BC + 16);
            c60 = _mm512_load_ps(C_tile + (r + 6) * HSTU_BC);
            c61 = _mm512_load_ps(C_tile + (r + 6) * HSTU_BC + 16);
            c70 = _mm512_load_ps(C_tile + (r + 7) * HSTU_BC);
            c71 = _mm512_load_ps(C_tile + (r + 7) * HSTU_BC + 16);
            c80 = _mm512_load_ps(C_tile + (r + 8) * HSTU_BC);
            c81 = _mm512_load_ps(C_tile + (r + 8) * HSTU_BC + 16);
            c90 = _mm512_load_ps(C_tile + (r + 9) * HSTU_BC);
            c91 = _mm512_load_ps(C_tile + (r + 9) * HSTU_BC + 16);
            ca0 = _mm512_load_ps(C_tile + (r + 10) * HSTU_BC);
            ca1 = _mm512_load_ps(C_tile + (r + 10) * HSTU_BC + 16);
            cb0 = _mm512_load_ps(C_tile + (r + 11) * HSTU_BC);
            cb1 = _mm512_load_ps(C_tile + (r + 11) * HSTU_BC + 16);
        }
        const float *a0 = A_base + (int64_t)(r + 0) * row_st;
        const float *a1 = A_base + (int64_t)(r + 1) * row_st;
        const float *a2 = A_base + (int64_t)(r + 2) * row_st;
        const float *a3 = A_base + (int64_t)(r + 3) * row_st;
        const float *a4 = A_base + (int64_t)(r + 4) * row_st;
        const float *a5 = A_base + (int64_t)(r + 5) * row_st;
        const float *a6 = A_base + (int64_t)(r + 6) * row_st;
        const float *a7 = A_base + (int64_t)(r + 7) * row_st;
        const float *a8 = A_base + (int64_t)(r + 8) * row_st;
        const float *a9 = A_base + (int64_t)(r + 9) * row_st;
        const float *aa = A_base + (int64_t)(r + 10) * row_st;
        const float *ab = A_base + (int64_t)(r + 11) * row_st;
        for (int dd = 0; dd < dc; ++dd) {
            __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
            __m512 b1 = _mm512_load_ps(B_T + dd * HSTU_BC + 16);
            __m512 q;
            q = _mm512_set1_ps(a0[dd]);
            c00 = _mm512_fmadd_ps(q, b0, c00);
            c01 = _mm512_fmadd_ps(q, b1, c01);
            q = _mm512_set1_ps(a1[dd]);
            c10 = _mm512_fmadd_ps(q, b0, c10);
            c11 = _mm512_fmadd_ps(q, b1, c11);
            q = _mm512_set1_ps(a2[dd]);
            c20 = _mm512_fmadd_ps(q, b0, c20);
            c21 = _mm512_fmadd_ps(q, b1, c21);
            q = _mm512_set1_ps(a3[dd]);
            c30 = _mm512_fmadd_ps(q, b0, c30);
            c31 = _mm512_fmadd_ps(q, b1, c31);
            q = _mm512_set1_ps(a4[dd]);
            c40 = _mm512_fmadd_ps(q, b0, c40);
            c41 = _mm512_fmadd_ps(q, b1, c41);
            q = _mm512_set1_ps(a5[dd]);
            c50 = _mm512_fmadd_ps(q, b0, c50);
            c51 = _mm512_fmadd_ps(q, b1, c51);
            q = _mm512_set1_ps(a6[dd]);
            c60 = _mm512_fmadd_ps(q, b0, c60);
            c61 = _mm512_fmadd_ps(q, b1, c61);
            q = _mm512_set1_ps(a7[dd]);
            c70 = _mm512_fmadd_ps(q, b0, c70);
            c71 = _mm512_fmadd_ps(q, b1, c71);
            q = _mm512_set1_ps(a8[dd]);
            c80 = _mm512_fmadd_ps(q, b0, c80);
            c81 = _mm512_fmadd_ps(q, b1, c81);
            q = _mm512_set1_ps(a9[dd]);
            c90 = _mm512_fmadd_ps(q, b0, c90);
            c91 = _mm512_fmadd_ps(q, b1, c91);
            q = _mm512_set1_ps(aa[dd]);
            ca0 = _mm512_fmadd_ps(q, b0, ca0);
            ca1 = _mm512_fmadd_ps(q, b1, ca1);
            q = _mm512_set1_ps(ab[dd]);
            cb0 = _mm512_fmadd_ps(q, b0, cb0);
            cb1 = _mm512_fmadd_ps(q, b1, cb1);
        }
        _mm512_store_ps(C_tile + (r + 0) * HSTU_BC, c00);
        _mm512_store_ps(C_tile + (r + 0) * HSTU_BC + 16, c01);
        _mm512_store_ps(C_tile + (r + 1) * HSTU_BC, c10);
        _mm512_store_ps(C_tile + (r + 1) * HSTU_BC + 16, c11);
        _mm512_store_ps(C_tile + (r + 2) * HSTU_BC, c20);
        _mm512_store_ps(C_tile + (r + 2) * HSTU_BC + 16, c21);
        _mm512_store_ps(C_tile + (r + 3) * HSTU_BC, c30);
        _mm512_store_ps(C_tile + (r + 3) * HSTU_BC + 16, c31);
        _mm512_store_ps(C_tile + (r + 4) * HSTU_BC, c40);
        _mm512_store_ps(C_tile + (r + 4) * HSTU_BC + 16, c41);
        _mm512_store_ps(C_tile + (r + 5) * HSTU_BC, c50);
        _mm512_store_ps(C_tile + (r + 5) * HSTU_BC + 16, c51);
        _mm512_store_ps(C_tile + (r + 6) * HSTU_BC, c60);
        _mm512_store_ps(C_tile + (r + 6) * HSTU_BC + 16, c61);
        _mm512_store_ps(C_tile + (r + 7) * HSTU_BC, c70);
        _mm512_store_ps(C_tile + (r + 7) * HSTU_BC + 16, c71);
        _mm512_store_ps(C_tile + (r + 8) * HSTU_BC, c80);
        _mm512_store_ps(C_tile + (r + 8) * HSTU_BC + 16, c81);
        _mm512_store_ps(C_tile + (r + 9) * HSTU_BC, c90);
        _mm512_store_ps(C_tile + (r + 9) * HSTU_BC + 16, c91);
        _mm512_store_ps(C_tile + (r + 10) * HSTU_BC, ca0);
        _mm512_store_ps(C_tile + (r + 10) * HSTU_BC + 16, ca1);
        _mm512_store_ps(C_tile + (r + 11) * HSTU_BC, cb0);
        _mm512_store_ps(C_tile + (r + 11) * HSTU_BC + 16, cb1);
    }
    for (; r + 8 <= m; r += 8) {
        __m512 c00, c01, c10, c11, c20, c21, c30, c31;
        __m512 c40, c41, c50, c51, c60, c61, c70, c71;
        if (zero_init) {
            c00 = c01 = c10 = c11 = c20 = c21 = c30 = c31 = _mm512_setzero_ps();
            c40 = c41 = c50 = c51 = c60 = c61 = c70 = c71 = _mm512_setzero_ps();
        } else {
            c00 = _mm512_load_ps(C_tile + (r + 0) * HSTU_BC);
            c01 = _mm512_load_ps(C_tile + (r + 0) * HSTU_BC + 16);
            c10 = _mm512_load_ps(C_tile + (r + 1) * HSTU_BC);
            c11 = _mm512_load_ps(C_tile + (r + 1) * HSTU_BC + 16);
            c20 = _mm512_load_ps(C_tile + (r + 2) * HSTU_BC);
            c21 = _mm512_load_ps(C_tile + (r + 2) * HSTU_BC + 16);
            c30 = _mm512_load_ps(C_tile + (r + 3) * HSTU_BC);
            c31 = _mm512_load_ps(C_tile + (r + 3) * HSTU_BC + 16);
            c40 = _mm512_load_ps(C_tile + (r + 4) * HSTU_BC);
            c41 = _mm512_load_ps(C_tile + (r + 4) * HSTU_BC + 16);
            c50 = _mm512_load_ps(C_tile + (r + 5) * HSTU_BC);
            c51 = _mm512_load_ps(C_tile + (r + 5) * HSTU_BC + 16);
            c60 = _mm512_load_ps(C_tile + (r + 6) * HSTU_BC);
            c61 = _mm512_load_ps(C_tile + (r + 6) * HSTU_BC + 16);
            c70 = _mm512_load_ps(C_tile + (r + 7) * HSTU_BC);
            c71 = _mm512_load_ps(C_tile + (r + 7) * HSTU_BC + 16);
        }
        const float *a0 = A_base + (int64_t)(r + 0) * row_st;
        const float *a1 = A_base + (int64_t)(r + 1) * row_st;
        const float *a2 = A_base + (int64_t)(r + 2) * row_st;
        const float *a3 = A_base + (int64_t)(r + 3) * row_st;
        const float *a4 = A_base + (int64_t)(r + 4) * row_st;
        const float *a5 = A_base + (int64_t)(r + 5) * row_st;
        const float *a6 = A_base + (int64_t)(r + 6) * row_st;
        const float *a7 = A_base + (int64_t)(r + 7) * row_st;
        for (int dd = 0; dd < dc; ++dd) {
            __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
            __m512 b1 = _mm512_load_ps(B_T + dd * HSTU_BC + 16);
            __m512 q;
            q = _mm512_set1_ps(a0[dd]);
            c00 = _mm512_fmadd_ps(q, b0, c00);
            c01 = _mm512_fmadd_ps(q, b1, c01);
            q = _mm512_set1_ps(a1[dd]);
            c10 = _mm512_fmadd_ps(q, b0, c10);
            c11 = _mm512_fmadd_ps(q, b1, c11);
            q = _mm512_set1_ps(a2[dd]);
            c20 = _mm512_fmadd_ps(q, b0, c20);
            c21 = _mm512_fmadd_ps(q, b1, c21);
            q = _mm512_set1_ps(a3[dd]);
            c30 = _mm512_fmadd_ps(q, b0, c30);
            c31 = _mm512_fmadd_ps(q, b1, c31);
            q = _mm512_set1_ps(a4[dd]);
            c40 = _mm512_fmadd_ps(q, b0, c40);
            c41 = _mm512_fmadd_ps(q, b1, c41);
            q = _mm512_set1_ps(a5[dd]);
            c50 = _mm512_fmadd_ps(q, b0, c50);
            c51 = _mm512_fmadd_ps(q, b1, c51);
            q = _mm512_set1_ps(a6[dd]);
            c60 = _mm512_fmadd_ps(q, b0, c60);
            c61 = _mm512_fmadd_ps(q, b1, c61);
            q = _mm512_set1_ps(a7[dd]);
            c70 = _mm512_fmadd_ps(q, b0, c70);
            c71 = _mm512_fmadd_ps(q, b1, c71);
        }
        _mm512_store_ps(C_tile + (r + 0) * HSTU_BC, c00);
        _mm512_store_ps(C_tile + (r + 0) * HSTU_BC + 16, c01);
        _mm512_store_ps(C_tile + (r + 1) * HSTU_BC, c10);
        _mm512_store_ps(C_tile + (r + 1) * HSTU_BC + 16, c11);
        _mm512_store_ps(C_tile + (r + 2) * HSTU_BC, c20);
        _mm512_store_ps(C_tile + (r + 2) * HSTU_BC + 16, c21);
        _mm512_store_ps(C_tile + (r + 3) * HSTU_BC, c30);
        _mm512_store_ps(C_tile + (r + 3) * HSTU_BC + 16, c31);
        _mm512_store_ps(C_tile + (r + 4) * HSTU_BC, c40);
        _mm512_store_ps(C_tile + (r + 4) * HSTU_BC + 16, c41);
        _mm512_store_ps(C_tile + (r + 5) * HSTU_BC, c50);
        _mm512_store_ps(C_tile + (r + 5) * HSTU_BC + 16, c51);
        _mm512_store_ps(C_tile + (r + 6) * HSTU_BC, c60);
        _mm512_store_ps(C_tile + (r + 6) * HSTU_BC + 16, c61);
        _mm512_store_ps(C_tile + (r + 7) * HSTU_BC, c70);
        _mm512_store_ps(C_tile + (r + 7) * HSTU_BC + 16, c71);
    }
    for (; r + 4 <= m; r += 4) {
        __m512 c00 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 0) * HSTU_BC);
        __m512 c01 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 0) * HSTU_BC + 16);
        __m512 c10 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 1) * HSTU_BC);
        __m512 c11 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 1) * HSTU_BC + 16);
        __m512 c20 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 2) * HSTU_BC);
        __m512 c21 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 2) * HSTU_BC + 16);
        __m512 c30 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 3) * HSTU_BC);
        __m512 c31 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + (r + 3) * HSTU_BC + 16);
        const float *a0 = A_base + (int64_t)(r + 0) * row_st;
        const float *a1 = A_base + (int64_t)(r + 1) * row_st;
        const float *a2 = A_base + (int64_t)(r + 2) * row_st;
        const float *a3 = A_base + (int64_t)(r + 3) * row_st;
        for (int dd = 0; dd < dc; ++dd) {
            __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
            __m512 b1 = _mm512_load_ps(B_T + dd * HSTU_BC + 16);
            __m512 q;
            q = _mm512_set1_ps(a0[dd]);
            c00 = _mm512_fmadd_ps(q, b0, c00);
            c01 = _mm512_fmadd_ps(q, b1, c01);
            q = _mm512_set1_ps(a1[dd]);
            c10 = _mm512_fmadd_ps(q, b0, c10);
            c11 = _mm512_fmadd_ps(q, b1, c11);
            q = _mm512_set1_ps(a2[dd]);
            c20 = _mm512_fmadd_ps(q, b0, c20);
            c21 = _mm512_fmadd_ps(q, b1, c21);
            q = _mm512_set1_ps(a3[dd]);
            c30 = _mm512_fmadd_ps(q, b0, c30);
            c31 = _mm512_fmadd_ps(q, b1, c31);
        }
        _mm512_store_ps(C_tile + (r + 0) * HSTU_BC, c00);
        _mm512_store_ps(C_tile + (r + 0) * HSTU_BC + 16, c01);
        _mm512_store_ps(C_tile + (r + 1) * HSTU_BC, c10);
        _mm512_store_ps(C_tile + (r + 1) * HSTU_BC + 16, c11);
        _mm512_store_ps(C_tile + (r + 2) * HSTU_BC, c20);
        _mm512_store_ps(C_tile + (r + 2) * HSTU_BC + 16, c21);
        _mm512_store_ps(C_tile + (r + 3) * HSTU_BC, c30);
        _mm512_store_ps(C_tile + (r + 3) * HSTU_BC + 16, c31);
    }
    for (; r < m; ++r) {
        __m512 c0 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + r * HSTU_BC);
        __m512 c1 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + r * HSTU_BC + 16);
        const float *ar = A_base + (int64_t)r * row_st;
        for (int dd = 0; dd < dc; ++dd) {
            __m512 b0 = _mm512_load_ps(B_T + dd * HSTU_BC);
            __m512 b1 = _mm512_load_ps(B_T + dd * HSTU_BC + 16);
            __m512 qr = _mm512_set1_ps(ar[dd]);
            c0 = _mm512_fmadd_ps(qr, b0, c0);
            c1 = _mm512_fmadd_ps(qr, b1, c1);
        }
        _mm512_store_ps(C_tile + r * HSTU_BC, c0);
        _mm512_store_ps(C_tile + r * HSTU_BC + 16, c1);
    }
}

/* Compute C_tile[m][32] = A[0..m, 0..D] @ B[0..n, 0..D]^T (m <= 32, n <= 32).
 * Marked noinline so its 8 KiB fallback B_T buffer does not inflate caller stack frames. */
#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
static void hstu_qk_tile_avx512(const float *A_base, int64_t a_st, const float *B_base, int64_t b_st, int m, int n,
                                int64_t D, float *C_tile) {
    _Alignas(64) float B_T[HSTU_DC * HSTU_BC];
    if (D <= 0) {
        memset(C_tile, 0, (size_t)m * HSTU_BC * sizeof(float));
        return;
    }
    for (int64_t d0 = 0; d0 < D; d0 += HSTU_DC) {
        int dc = (D - d0 < HSTU_DC) ? (int)(D - d0) : HSTU_DC;
        hstu_pack_bt_avx512(B_base + d0, b_st, n, dc, B_T);
        hstu_qk_tile_packed_avx512(A_base + d0, B_T, a_st, m, n, dc, C_tile, d0 == 0);
    }
}

/* Accumulate O[0..m, 0..D] (+)= W_tile[m][32] @ V[0..n, 0..D] with separate V/O row strides. */
static void hstu_wv_tile_accum_avx512(const float *W_tile, const float *V_base, float *O_base, int64_t v_row_st,
                                      int64_t o_row_st, int m, int n, int64_t D, bool zero_init) {
    int64_t d0 = 0;
    for (; d0 + 32 <= D; d0 += 32) {
        int r = 0;
        for (; r + 12 <= m; r += 12) {
            __m512 o00, o01, o10, o11, o20, o21, o30, o31;
            __m512 o40, o41, o50, o51, o60, o61, o70, o71;
            __m512 o80, o81, o90, o91, oa0, oa1, ob0, ob1;
            if (zero_init) {
                o00 = o01 = o10 = o11 = o20 = o21 = o30 = o31 = _mm512_setzero_ps();
                o40 = o41 = o50 = o51 = o60 = o61 = o70 = o71 = _mm512_setzero_ps();
                o80 = o81 = o90 = o91 = oa0 = oa1 = ob0 = ob1 = _mm512_setzero_ps();
            } else {
                o00 = _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0);
                o01 = _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0 + 16);
                o10 = _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0);
                o11 = _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0 + 16);
                o20 = _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0);
                o21 = _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0 + 16);
                o30 = _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0);
                o31 = _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0 + 16);
                o40 = _mm512_loadu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0);
                o41 = _mm512_loadu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0 + 16);
                o50 = _mm512_loadu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0);
                o51 = _mm512_loadu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0 + 16);
                o60 = _mm512_loadu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0);
                o61 = _mm512_loadu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0 + 16);
                o70 = _mm512_loadu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0);
                o71 = _mm512_loadu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0 + 16);
                o80 = _mm512_loadu_ps(O_base + (int64_t)(r + 8) * o_row_st + d0);
                o81 = _mm512_loadu_ps(O_base + (int64_t)(r + 8) * o_row_st + d0 + 16);
                o90 = _mm512_loadu_ps(O_base + (int64_t)(r + 9) * o_row_st + d0);
                o91 = _mm512_loadu_ps(O_base + (int64_t)(r + 9) * o_row_st + d0 + 16);
                oa0 = _mm512_loadu_ps(O_base + (int64_t)(r + 10) * o_row_st + d0);
                oa1 = _mm512_loadu_ps(O_base + (int64_t)(r + 10) * o_row_st + d0 + 16);
                ob0 = _mm512_loadu_ps(O_base + (int64_t)(r + 11) * o_row_st + d0);
                ob1 = _mm512_loadu_ps(O_base + (int64_t)(r + 11) * o_row_st + d0 + 16);
            }
            const float *w0 = W_tile + (r + 0) * HSTU_BC;
            const float *w1 = W_tile + (r + 1) * HSTU_BC;
            const float *w2 = W_tile + (r + 2) * HSTU_BC;
            const float *w3 = W_tile + (r + 3) * HSTU_BC;
            const float *w4 = W_tile + (r + 4) * HSTU_BC;
            const float *w5 = W_tile + (r + 5) * HSTU_BC;
            const float *w6 = W_tile + (r + 6) * HSTU_BC;
            const float *w7 = W_tile + (r + 7) * HSTU_BC;
            const float *w8 = W_tile + (r + 8) * HSTU_BC;
            const float *w9 = W_tile + (r + 9) * HSTU_BC;
            const float *wa = W_tile + (r + 10) * HSTU_BC;
            const float *wb = W_tile + (r + 11) * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                const float *vj = V_base + (int64_t)j * v_row_st + d0;
                __m512 v0 = _mm512_loadu_ps(vj);
                __m512 v1 = _mm512_loadu_ps(vj + 16);
                __m512 p;
                p = _mm512_set1_ps(w0[j]);
                o00 = _mm512_fmadd_ps(p, v0, o00);
                o01 = _mm512_fmadd_ps(p, v1, o01);
                p = _mm512_set1_ps(w1[j]);
                o10 = _mm512_fmadd_ps(p, v0, o10);
                o11 = _mm512_fmadd_ps(p, v1, o11);
                p = _mm512_set1_ps(w2[j]);
                o20 = _mm512_fmadd_ps(p, v0, o20);
                o21 = _mm512_fmadd_ps(p, v1, o21);
                p = _mm512_set1_ps(w3[j]);
                o30 = _mm512_fmadd_ps(p, v0, o30);
                o31 = _mm512_fmadd_ps(p, v1, o31);
                p = _mm512_set1_ps(w4[j]);
                o40 = _mm512_fmadd_ps(p, v0, o40);
                o41 = _mm512_fmadd_ps(p, v1, o41);
                p = _mm512_set1_ps(w5[j]);
                o50 = _mm512_fmadd_ps(p, v0, o50);
                o51 = _mm512_fmadd_ps(p, v1, o51);
                p = _mm512_set1_ps(w6[j]);
                o60 = _mm512_fmadd_ps(p, v0, o60);
                o61 = _mm512_fmadd_ps(p, v1, o61);
                p = _mm512_set1_ps(w7[j]);
                o70 = _mm512_fmadd_ps(p, v0, o70);
                o71 = _mm512_fmadd_ps(p, v1, o71);
                p = _mm512_set1_ps(w8[j]);
                o80 = _mm512_fmadd_ps(p, v0, o80);
                o81 = _mm512_fmadd_ps(p, v1, o81);
                p = _mm512_set1_ps(w9[j]);
                o90 = _mm512_fmadd_ps(p, v0, o90);
                o91 = _mm512_fmadd_ps(p, v1, o91);
                p = _mm512_set1_ps(wa[j]);
                oa0 = _mm512_fmadd_ps(p, v0, oa0);
                oa1 = _mm512_fmadd_ps(p, v1, oa1);
                p = _mm512_set1_ps(wb[j]);
                ob0 = _mm512_fmadd_ps(p, v0, ob0);
                ob1 = _mm512_fmadd_ps(p, v1, ob1);
            }
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0, o00);
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0 + 16, o01);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0, o10);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0 + 16, o11);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0, o20);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0 + 16, o21);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0, o30);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0 + 16, o31);
            _mm512_storeu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0, o40);
            _mm512_storeu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0 + 16, o41);
            _mm512_storeu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0, o50);
            _mm512_storeu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0 + 16, o51);
            _mm512_storeu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0, o60);
            _mm512_storeu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0 + 16, o61);
            _mm512_storeu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0, o70);
            _mm512_storeu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0 + 16, o71);
            _mm512_storeu_ps(O_base + (int64_t)(r + 8) * o_row_st + d0, o80);
            _mm512_storeu_ps(O_base + (int64_t)(r + 8) * o_row_st + d0 + 16, o81);
            _mm512_storeu_ps(O_base + (int64_t)(r + 9) * o_row_st + d0, o90);
            _mm512_storeu_ps(O_base + (int64_t)(r + 9) * o_row_st + d0 + 16, o91);
            _mm512_storeu_ps(O_base + (int64_t)(r + 10) * o_row_st + d0, oa0);
            _mm512_storeu_ps(O_base + (int64_t)(r + 10) * o_row_st + d0 + 16, oa1);
            _mm512_storeu_ps(O_base + (int64_t)(r + 11) * o_row_st + d0, ob0);
            _mm512_storeu_ps(O_base + (int64_t)(r + 11) * o_row_st + d0 + 16, ob1);
        }
        for (; r + 8 <= m; r += 8) {
            __m512 o00, o01, o10, o11, o20, o21, o30, o31;
            __m512 o40, o41, o50, o51, o60, o61, o70, o71;
            if (zero_init) {
                o00 = o01 = o10 = o11 = o20 = o21 = o30 = o31 = _mm512_setzero_ps();
                o40 = o41 = o50 = o51 = o60 = o61 = o70 = o71 = _mm512_setzero_ps();
            } else {
                o00 = _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0);
                o01 = _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0 + 16);
                o10 = _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0);
                o11 = _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0 + 16);
                o20 = _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0);
                o21 = _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0 + 16);
                o30 = _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0);
                o31 = _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0 + 16);
                o40 = _mm512_loadu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0);
                o41 = _mm512_loadu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0 + 16);
                o50 = _mm512_loadu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0);
                o51 = _mm512_loadu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0 + 16);
                o60 = _mm512_loadu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0);
                o61 = _mm512_loadu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0 + 16);
                o70 = _mm512_loadu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0);
                o71 = _mm512_loadu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0 + 16);
            }
            const float *w0 = W_tile + (r + 0) * HSTU_BC;
            const float *w1 = W_tile + (r + 1) * HSTU_BC;
            const float *w2 = W_tile + (r + 2) * HSTU_BC;
            const float *w3 = W_tile + (r + 3) * HSTU_BC;
            const float *w4 = W_tile + (r + 4) * HSTU_BC;
            const float *w5 = W_tile + (r + 5) * HSTU_BC;
            const float *w6 = W_tile + (r + 6) * HSTU_BC;
            const float *w7 = W_tile + (r + 7) * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                const float *vj = V_base + (int64_t)j * v_row_st + d0;
                __m512 v0 = _mm512_loadu_ps(vj);
                __m512 v1 = _mm512_loadu_ps(vj + 16);
                __m512 p;
                p = _mm512_set1_ps(w0[j]);
                o00 = _mm512_fmadd_ps(p, v0, o00);
                o01 = _mm512_fmadd_ps(p, v1, o01);
                p = _mm512_set1_ps(w1[j]);
                o10 = _mm512_fmadd_ps(p, v0, o10);
                o11 = _mm512_fmadd_ps(p, v1, o11);
                p = _mm512_set1_ps(w2[j]);
                o20 = _mm512_fmadd_ps(p, v0, o20);
                o21 = _mm512_fmadd_ps(p, v1, o21);
                p = _mm512_set1_ps(w3[j]);
                o30 = _mm512_fmadd_ps(p, v0, o30);
                o31 = _mm512_fmadd_ps(p, v1, o31);
                p = _mm512_set1_ps(w4[j]);
                o40 = _mm512_fmadd_ps(p, v0, o40);
                o41 = _mm512_fmadd_ps(p, v1, o41);
                p = _mm512_set1_ps(w5[j]);
                o50 = _mm512_fmadd_ps(p, v0, o50);
                o51 = _mm512_fmadd_ps(p, v1, o51);
                p = _mm512_set1_ps(w6[j]);
                o60 = _mm512_fmadd_ps(p, v0, o60);
                o61 = _mm512_fmadd_ps(p, v1, o61);
                p = _mm512_set1_ps(w7[j]);
                o70 = _mm512_fmadd_ps(p, v0, o70);
                o71 = _mm512_fmadd_ps(p, v1, o71);
            }
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0, o00);
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0 + 16, o01);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0, o10);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0 + 16, o11);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0, o20);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0 + 16, o21);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0, o30);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0 + 16, o31);
            _mm512_storeu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0, o40);
            _mm512_storeu_ps(O_base + (int64_t)(r + 4) * o_row_st + d0 + 16, o41);
            _mm512_storeu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0, o50);
            _mm512_storeu_ps(O_base + (int64_t)(r + 5) * o_row_st + d0 + 16, o51);
            _mm512_storeu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0, o60);
            _mm512_storeu_ps(O_base + (int64_t)(r + 6) * o_row_st + d0 + 16, o61);
            _mm512_storeu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0, o70);
            _mm512_storeu_ps(O_base + (int64_t)(r + 7) * o_row_st + d0 + 16, o71);
        }
        for (; r + 4 <= m; r += 4) {
            __m512 o00 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0);
            __m512 o01 =
                zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0 + 16);
            __m512 o10 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0);
            __m512 o11 =
                zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0 + 16);
            __m512 o20 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0);
            __m512 o21 =
                zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0 + 16);
            __m512 o30 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0);
            __m512 o31 =
                zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0 + 16);
            const float *w0 = W_tile + (r + 0) * HSTU_BC;
            const float *w1 = W_tile + (r + 1) * HSTU_BC;
            const float *w2 = W_tile + (r + 2) * HSTU_BC;
            const float *w3 = W_tile + (r + 3) * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                const float *vj = V_base + (int64_t)j * v_row_st + d0;
                __m512 v0 = _mm512_loadu_ps(vj);
                __m512 v1 = _mm512_loadu_ps(vj + 16);
                __m512 p;
                p = _mm512_set1_ps(w0[j]);
                o00 = _mm512_fmadd_ps(p, v0, o00);
                o01 = _mm512_fmadd_ps(p, v1, o01);
                p = _mm512_set1_ps(w1[j]);
                o10 = _mm512_fmadd_ps(p, v0, o10);
                o11 = _mm512_fmadd_ps(p, v1, o11);
                p = _mm512_set1_ps(w2[j]);
                o20 = _mm512_fmadd_ps(p, v0, o20);
                o21 = _mm512_fmadd_ps(p, v1, o21);
                p = _mm512_set1_ps(w3[j]);
                o30 = _mm512_fmadd_ps(p, v0, o30);
                o31 = _mm512_fmadd_ps(p, v1, o31);
            }
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0, o00);
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0 + 16, o01);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0, o10);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0 + 16, o11);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0, o20);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0 + 16, o21);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0, o30);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0 + 16, o31);
        }
        for (; r < m; ++r) {
            float *orow = O_base + (int64_t)r * o_row_st + d0;
            __m512 o0 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(orow);
            __m512 o1 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(orow + 16);
            const float *wr = W_tile + r * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                const float *vj = V_base + (int64_t)j * v_row_st + d0;
                __m512 p = _mm512_set1_ps(wr[j]);
                o0 = _mm512_fmadd_ps(p, _mm512_loadu_ps(vj), o0);
                o1 = _mm512_fmadd_ps(p, _mm512_loadu_ps(vj + 16), o1);
            }
            _mm512_storeu_ps(orow, o0);
            _mm512_storeu_ps(orow + 16, o1);
        }
    }
    /* Full 16-column strip (unmasked: critical for D = 16, 17, 48, 80, etc.). */
    if (d0 + 16 <= D) {
        int r = 0;
        for (; r + 16 <= m; r += 16) {
            __m512 o[16];
            if (zero_init) {
                for (int u = 0; u < 16; ++u) o[u] = _mm512_setzero_ps();
            } else {
                for (int u = 0; u < 16; ++u) o[u] = _mm512_loadu_ps(O_base + (int64_t)(r + u) * o_row_st + d0);
            }
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_loadu_ps(V_base + (int64_t)j * v_row_st + d0);
                for (int u = 0; u < 16; ++u) {
                    o[u] = _mm512_fmadd_ps(_mm512_set1_ps(W_tile[(r + u) * HSTU_BC + j]), vj, o[u]);
                }
            }
            for (int u = 0; u < 16; ++u) {
                _mm512_storeu_ps(O_base + (int64_t)(r + u) * o_row_st + d0, o[u]);
            }
        }
        for (; r + 8 <= m; r += 8) {
            __m512 o[8];
            if (zero_init) {
                for (int u = 0; u < 8; ++u) o[u] = _mm512_setzero_ps();
            } else {
                for (int u = 0; u < 8; ++u) o[u] = _mm512_loadu_ps(O_base + (int64_t)(r + u) * o_row_st + d0);
            }
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_loadu_ps(V_base + (int64_t)j * v_row_st + d0);
                for (int u = 0; u < 8; ++u) {
                    o[u] = _mm512_fmadd_ps(_mm512_set1_ps(W_tile[(r + u) * HSTU_BC + j]), vj, o[u]);
                }
            }
            for (int u = 0; u < 8; ++u) {
                _mm512_storeu_ps(O_base + (int64_t)(r + u) * o_row_st + d0, o[u]);
            }
        }
        for (; r + 4 <= m; r += 4) {
            __m512 o0 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0);
            __m512 o1 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0);
            __m512 o2 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0);
            __m512 o3 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0);
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_loadu_ps(V_base + (int64_t)j * v_row_st + d0);
                o0 = _mm512_fmadd_ps(_mm512_set1_ps(W_tile[(r + 0) * HSTU_BC + j]), vj, o0);
                o1 = _mm512_fmadd_ps(_mm512_set1_ps(W_tile[(r + 1) * HSTU_BC + j]), vj, o1);
                o2 = _mm512_fmadd_ps(_mm512_set1_ps(W_tile[(r + 2) * HSTU_BC + j]), vj, o2);
                o3 = _mm512_fmadd_ps(_mm512_set1_ps(W_tile[(r + 3) * HSTU_BC + j]), vj, o3);
            }
            _mm512_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0, o0);
            _mm512_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0, o1);
            _mm512_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0, o2);
            _mm512_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0, o3);
        }
        for (; r < m; ++r) {
            float *orow = O_base + (int64_t)r * o_row_st + d0;
            __m512 o0 = zero_init ? _mm512_setzero_ps() : _mm512_loadu_ps(orow);
            const float *wr = W_tile + r * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_loadu_ps(V_base + (int64_t)j * v_row_st + d0);
                o0 = _mm512_fmadd_ps(_mm512_set1_ps(wr[j]), vj, o0);
            }
            _mm512_storeu_ps(orow, o0);
        }
        d0 += 16;
    }
    /* Partial tail (rem in [1, 15]): mask broadcast weights so inactive lanes compute 0 * 0, never Inf * 0. */
    if (d0 < D) {
        int rem = (int)(D - d0);
        __mmask16 dm = hstu_mask16(rem);
        int r = 0;
        for (; r + 16 <= m; r += 16) {
            __m512 o[16];
            if (zero_init) {
                for (int u = 0; u < 16; ++u) o[u] = _mm512_setzero_ps();
            } else {
                for (int u = 0; u < 16; ++u)
                    o[u] = _mm512_maskz_loadu_ps(dm, O_base + (int64_t)(r + u) * o_row_st + d0);
            }
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_maskz_loadu_ps(dm, V_base + (int64_t)j * v_row_st + d0);
                for (int u = 0; u < 16; ++u) {
                    __m512 pw = _mm512_maskz_mov_ps(dm, _mm512_set1_ps(W_tile[(r + u) * HSTU_BC + j]));
                    o[u] = _mm512_fmadd_ps(pw, vj, o[u]);
                }
            }
            for (int u = 0; u < 16; ++u) {
                _mm512_mask_storeu_ps(O_base + (int64_t)(r + u) * o_row_st + d0, dm, o[u]);
            }
        }
        for (; r + 8 <= m; r += 8) {
            __m512 o[8];
            if (zero_init) {
                for (int u = 0; u < 8; ++u) o[u] = _mm512_setzero_ps();
            } else {
                for (int u = 0; u < 8; ++u) o[u] = _mm512_maskz_loadu_ps(dm, O_base + (int64_t)(r + u) * o_row_st + d0);
            }
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_maskz_loadu_ps(dm, V_base + (int64_t)j * v_row_st + d0);
                for (int u = 0; u < 8; ++u) {
                    __m512 pw = _mm512_maskz_mov_ps(dm, _mm512_set1_ps(W_tile[(r + u) * HSTU_BC + j]));
                    o[u] = _mm512_fmadd_ps(pw, vj, o[u]);
                }
            }
            for (int u = 0; u < 8; ++u) {
                _mm512_mask_storeu_ps(O_base + (int64_t)(r + u) * o_row_st + d0, dm, o[u]);
            }
        }
        for (; r + 4 <= m; r += 4) {
            __m512 o0 =
                zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(dm, O_base + (int64_t)(r + 0) * o_row_st + d0);
            __m512 o1 =
                zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(dm, O_base + (int64_t)(r + 1) * o_row_st + d0);
            __m512 o2 =
                zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(dm, O_base + (int64_t)(r + 2) * o_row_st + d0);
            __m512 o3 =
                zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(dm, O_base + (int64_t)(r + 3) * o_row_st + d0);
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_maskz_loadu_ps(dm, V_base + (int64_t)j * v_row_st + d0);
                o0 = _mm512_fmadd_ps(_mm512_maskz_mov_ps(dm, _mm512_set1_ps(W_tile[(r + 0) * HSTU_BC + j])), vj, o0);
                o1 = _mm512_fmadd_ps(_mm512_maskz_mov_ps(dm, _mm512_set1_ps(W_tile[(r + 1) * HSTU_BC + j])), vj, o1);
                o2 = _mm512_fmadd_ps(_mm512_maskz_mov_ps(dm, _mm512_set1_ps(W_tile[(r + 2) * HSTU_BC + j])), vj, o2);
                o3 = _mm512_fmadd_ps(_mm512_maskz_mov_ps(dm, _mm512_set1_ps(W_tile[(r + 3) * HSTU_BC + j])), vj, o3);
            }
            _mm512_mask_storeu_ps(O_base + (int64_t)(r + 0) * o_row_st + d0, dm, o0);
            _mm512_mask_storeu_ps(O_base + (int64_t)(r + 1) * o_row_st + d0, dm, o1);
            _mm512_mask_storeu_ps(O_base + (int64_t)(r + 2) * o_row_st + d0, dm, o2);
            _mm512_mask_storeu_ps(O_base + (int64_t)(r + 3) * o_row_st + d0, dm, o3);
        }
        for (; r < m; ++r) {
            float *orow = O_base + (int64_t)r * o_row_st + d0;
            __m512 o0 = zero_init ? _mm512_setzero_ps() : _mm512_maskz_loadu_ps(dm, orow);
            const float *wr = W_tile + r * HSTU_BC;
            for (int j = 0; j < n; ++j) {
                __m512 vj = _mm512_maskz_loadu_ps(dm, V_base + (int64_t)j * v_row_st + d0);
                __m512 pw = _mm512_maskz_mov_ps(dm, _mm512_set1_ps(wr[j]));
                o0 = _mm512_fmadd_ps(pw, vj, o0);
            }
            _mm512_mask_storeu_ps(orow, dm, o0);
        }
    }
}
#else
static void hstu_qk_tile_scalar(const float *A_base, int64_t a_st, const float *B_base, int64_t b_st, int m, int n,
                                int64_t D, float *C_tile) {
    for (int r = 0; r < m; ++r) {
        const float *ar = A_base + (int64_t)r * a_st;
        float *cr = C_tile + r * HSTU_BC;
        for (int j = 0; j < n; ++j) {
            const float *bj = B_base + (int64_t)j * b_st;
            float acc = 0.0f;
            for (int64_t d = 0; d < D; ++d) acc += ar[d] * bj[d];
            cr[j] = acc;
        }
        for (int j = n; j < HSTU_BC; ++j) cr[j] = 0.0f;
    }
}

static void hstu_wv_tile_accum_scalar(const float *W_tile, const float *V_base, float *O_base, int64_t v_row_st,
                                      int64_t o_row_st, int m, int n, int64_t D, bool zero_init) {
    for (int r = 0; r < m; ++r) {
        float *orow = O_base + (int64_t)r * o_row_st;
        const float *wr = W_tile + r * HSTU_BC;
        if (zero_init) {
            for (int64_t d = 0; d < D; ++d) orow[d] = 0.0f;
        }
        for (int j = 0; j < n; ++j) {
            float w = wr[j];
            const float *vj = V_base + (int64_t)j * v_row_st;
            for (int64_t d = 0; d < D; ++d) orow[d] += w * vj[d];
        }
    }
}
#endif

static inline void hstu_transpose_tile32(const float *src, float *dst, int rows, int cols) {
#if defined(__AVX512F__)
    int c = 0;
    for (; c + 4 <= cols; c += 4) {
        int r = 0;
        for (; r + 4 <= rows; r += 4) {
            __m128 a0 = _mm_loadu_ps(src + (r + 0) * HSTU_BC + c);
            __m128 a1 = _mm_loadu_ps(src + (r + 1) * HSTU_BC + c);
            __m128 a2 = _mm_loadu_ps(src + (r + 2) * HSTU_BC + c);
            __m128 a3 = _mm_loadu_ps(src + (r + 3) * HSTU_BC + c);
            _MM_TRANSPOSE4_PS(a0, a1, a2, a3);
            _mm_storeu_ps(dst + (c + 0) * HSTU_BC + r, a0);
            _mm_storeu_ps(dst + (c + 1) * HSTU_BC + r, a1);
            _mm_storeu_ps(dst + (c + 2) * HSTU_BC + r, a2);
            _mm_storeu_ps(dst + (c + 3) * HSTU_BC + r, a3);
        }
        for (; r < rows; ++r) {
            dst[(c + 0) * HSTU_BC + r] = src[r * HSTU_BC + c + 0];
            dst[(c + 1) * HSTU_BC + r] = src[r * HSTU_BC + c + 1];
            dst[(c + 2) * HSTU_BC + r] = src[r * HSTU_BC + c + 2];
            dst[(c + 3) * HSTU_BC + r] = src[r * HSTU_BC + c + 3];
        }
        if (rows < HSTU_BC) {
            for (int u = 0; u < 4; ++u) {
                memset(dst + (c + u) * HSTU_BC + rows, 0, (size_t)(HSTU_BC - rows) * sizeof(float));
            }
        }
    }
    for (; c < cols; ++c) {
        float *drow = dst + c * HSTU_BC;
        for (int r = 0; r < rows; ++r) drow[r] = src[r * HSTU_BC + c];
        if (rows < HSTU_BC) memset(drow + rows, 0, (size_t)(HSTU_BC - rows) * sizeof(float));
    }
#else
    if (hstu_as_transpose_u32_tile32((const uint8_t *)src, 4096, (uint8_t *)dst, 4096, rows, cols) != 0)
        memset(dst, 0, 4096);
#endif
}

#if defined(__AVX512F__)
#define HSTU_WV_ACCUM hstu_wv_tile_accum_avx512
#else
#define HSTU_WV_ACCUM hstu_wv_tile_accum_scalar
#endif

static inline int hstu_clamp_cols(int64_t v, int n) { return (v <= 0) ? 0 : ((v >= (int64_t)n) ? n : (int)v); }

#if defined(__AVX512F__)
/* Bit-scan an f32 tile block for max |x| bit pattern without touching the FPU. */
static uint32_t hstu_f32_block_max_abits(const float *base, int64_t stride, int rows, int64_t d) {
    const __m512i vabs = _mm512_set1_epi32(0x7fffffff);
    __m512i vmax = _mm512_setzero_si512();
    uint32_t smax = 0;
    for (int r = 0; r < rows; ++r) {
        const float *row = base + (int64_t)r * stride;
        int64_t j = 0;
        for (; j + 16 <= d; j += 16) {
            __m512i a = _mm512_and_si512(_mm512_loadu_si512((const void *)(row + j)), vabs);
            vmax = _mm512_max_epu32(vmax, a);
        }
        for (; j < d; ++j) {
            uint32_t a = rt_f32_abs_bits(row[j]);
            if (a > smax) smax = a;
        }
    }
    uint32_t rmax = _mm512_reduce_max_epu32(vmax);
    return (rmax > smax) ? rmax : smax;
}

/* True iff every entry of A and B is finite and no D-term dot product can overflow f32,
 * so evaluating masked future columns or zero-padded tail lanes cannot raise FP traps. */
static inline bool hstu_f32_qk_unmasked_safe(const float *A_base, int64_t a_st, int m, const float *B_base,
                                             int64_t b_st, int n, int64_t D) {
    uint32_t ma = hstu_f32_block_max_abits(A_base, a_st, m, D);
    if (ma >= 0x7f800000u) return false;
    uint32_t mb = hstu_f32_block_max_abits(B_base, b_st, n, D);
    return hstu_as_geom(3, (int64_t)ma, (int64_t)mb, D, 0) != 0;
}

/* Masked causal QK^T / dO*V^T tile using an already-packed B_T[dc][32]:
 * masks out columns j >= clamp(diag + r, 0, n) (including zero-padded tail lanes j >= n)
 * so 0 * future(+Inf), past(+Inf) * future(0), padding * Inf, or huge finite hidden-column
 * products never form or trap. */
static void hstu_qk_tile_packed_masked_avx512(const float *A_base, const float *B_T, int64_t a_st, int m, int n,
                                              int64_t diag, int dc, float *C_tile, bool zero_init) {
    for (int r = 0; r < m; ++r) {
        int j_valid = hstu_clamp_cols(diag + r, n);
        if (j_valid <= 0) {
            if (zero_init) {
                _mm512_store_ps(C_tile + r * HSTU_BC, _mm512_setzero_ps());
                _mm512_store_ps(C_tile + r * HSTU_BC + 16, _mm512_setzero_ps());
            }
            continue;
        }
        __mmask16 m0 = hstu_mask16(j_valid);
        __mmask16 m1 = (j_valid > 16) ? hstu_mask16(j_valid - 16) : (__mmask16)0;
        __m512 c0 = zero_init ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + r * HSTU_BC);
        __m512 c1 = (zero_init || !m1) ? _mm512_setzero_ps() : _mm512_load_ps(C_tile + r * HSTU_BC + 16);
        const float *ar = A_base + (int64_t)r * a_st;
        for (int dd = 0; dd < dc; ++dd) {
            __m512 qr = _mm512_set1_ps(ar[dd]);
            __m512 qr0 = _mm512_maskz_mov_ps(m0, qr);
            __m512 b0 = _mm512_maskz_load_ps(m0, B_T + dd * HSTU_BC);
            c0 = _mm512_fmadd_ps(qr0, b0, c0);
            if (m1) {
                __m512 qr1 = _mm512_maskz_mov_ps(m1, qr);
                __m512 b1 = _mm512_maskz_load_ps(m1, B_T + dd * HSTU_BC + 16);
                c1 = _mm512_fmadd_ps(qr1, b1, c1);
            }
        }
        _mm512_store_ps(C_tile + r * HSTU_BC, c0);
        _mm512_store_ps(C_tile + r * HSTU_BC + 16, c1);
    }
}

/* Causal QK^T / dO*V^T tile using an already-packed B_T[D][32] (for D <= 128). */
static inline void hstu_qk_tile_packed_causal_avx512(const float *A_base, int64_t a_st, const float *B_base,
                                                     int64_t b_st, const float *B_T, int m, int n, int64_t diag,
                                                     int64_t D, float *C_tile) {
    if ((n == HSTU_BC && diag >= (int64_t)n) || hstu_f32_qk_unmasked_safe(A_base, a_st, m, B_base, b_st, n, D)) {
        hstu_qk_tile_packed_avx512(A_base, B_T, a_st, m, n, (int)D, C_tile, true);
        return;
    }
    hstu_qk_tile_packed_masked_avx512(A_base, B_T, a_st, m, n, diag, (int)D, C_tile, true);
}

/* Causal QK^T / dO*V^T tile without pre-packed B_T (for D > 128 or NULL scratch).
 * Marked noinline so its 8 KiB fallback B_T buffer does not inflate caller stack frames. */
#if defined(__GNUC__) || defined(__clang__)
__attribute__((noinline))
#endif
static void hstu_qk_tile_causal_avx512(const float *A_base, int64_t a_st, const float *B_base, int64_t b_st, int m,
                                       int n, int64_t diag, int64_t D, float *C_tile) {
    if ((n == HSTU_BC && diag >= (int64_t)n) || hstu_f32_qk_unmasked_safe(A_base, a_st, m, B_base, b_st, n, D)) {
        hstu_qk_tile_avx512(A_base, a_st, B_base, b_st, m, n, D, C_tile);
        return;
    }
    _Alignas(64) float B_T[HSTU_DC * HSTU_BC];
    if (D <= 0) {
        memset(C_tile, 0, (size_t)m * HSTU_BC * sizeof(float));
        return;
    }
    for (int64_t d0 = 0; d0 < D; d0 += HSTU_DC) {
        int dc = (D - d0 < HSTU_DC) ? (int)(D - d0) : HSTU_DC;
        hstu_pack_bt_avx512(B_base + d0, b_st, n, dc, B_T);
        hstu_qk_tile_packed_masked_avx512(A_base + d0, B_T, a_st, m, n, diag, dc, C_tile, d0 == 0);
    }
}
#else
static void hstu_qk_tile_causal_scalar(const float *A_base, int64_t a_st, const float *B_base, int64_t b_st, int m,
                                       int n, int64_t diag, int64_t D, float *C_tile) {
    if (diag >= (int64_t)n) {
        hstu_qk_tile_scalar(A_base, a_st, B_base, b_st, m, n, D, C_tile);
        return;
    }
    for (int r = 0; r < m; ++r) {
        const float *ar = A_base + (int64_t)r * a_st;
        float *cr = C_tile + r * HSTU_BC;
        int j_valid = hstu_clamp_cols(diag + r, n);
        for (int j = 0; j < j_valid; ++j) {
            const float *bj = B_base + (int64_t)j * b_st;
            float acc = 0.0f;
            for (int64_t d = 0; d < D; ++d) acc += ar[d] * bj[d];
            cr[j] = acc;
        }
        for (int j = j_valid; j < HSTU_BC; ++j) cr[j] = 0.0f;
    }
}
#endif

/* Causal (q-side) accumulation O[r] (+)= sum_{j < n_r} W[r][j] V[j] with n_r = clamp(diag + r, 0, n):
 * a masked key never enters the product, so 0 * Inf/NaN in a future V/K row cannot leak NaN into a
 * row that cannot see it. Rows go in groups of 8: the common prefix [0, n_first) uses the blocked
 * kernel, then each row adds its own tail in ascending j order (same summation order as full tiles). */
static void hstu_wv_accum_causal_rows(const float *W_tile, const float *V_base, float *O_base, int64_t v_row_st,
                                      int64_t o_row_st, int m, int n, int64_t diag, int64_t D, bool zero_init) {
    if (diag >= (int64_t)n) {
        HSTU_WV_ACCUM(W_tile, V_base, O_base, v_row_st, o_row_st, m, n, D, zero_init);
        return;
    }
    for (int r0 = 0; r0 < m; r0 += 8) {
        int g = (m - r0 < 8) ? (m - r0) : 8;
        int jmin = hstu_clamp_cols(diag + r0, n);
        HSTU_WV_ACCUM(W_tile + r0 * HSTU_BC, V_base, O_base + (int64_t)r0 * o_row_st, v_row_st, o_row_st, g, jmin, D,
                      zero_init);
        for (int i = 0; i < g; ++i) {
            int jr = hstu_clamp_cols(diag + r0 + i, n);
            if (jr > jmin) {
                HSTU_WV_ACCUM(W_tile + (r0 + i) * HSTU_BC + jmin, V_base + (int64_t)jmin * v_row_st,
                              O_base + (int64_t)(r0 + i) * o_row_st, v_row_st, o_row_st, 1, jr - jmin, D, false);
            }
        }
    }
}

/* Causal (key-side) accumulation for the transposed dK/dV tiles: key row c takes only query columns
 * j in [lo_c, n) with lo_c = clamp(off + c, 0, n) (queries at or after the key), again in ascending j
 * order: per-row heads first, then the blocked kernel over the group's common suffix. */
static void hstu_wv_accum_causal_keys(const float *W_tile, const float *V_base, float *O_base, int64_t v_row_st,
                                      int64_t o_row_st, int m, int n, int64_t off, int64_t D) {
    if (off + (int64_t)m - 1 <= 0) {
        HSTU_WV_ACCUM(W_tile, V_base, O_base, v_row_st, o_row_st, m, n, D, false);
        return;
    }
    for (int c0 = 0; c0 < m; c0 += 8) {
        int g = (m - c0 < 8) ? (m - c0) : 8;
        int jmax = hstu_clamp_cols(off + c0 + g - 1, n);
        for (int i = 0; i < g; ++i) {
            int lo = hstu_clamp_cols(off + c0 + i, n);
            if (jmax > lo) {
                HSTU_WV_ACCUM(W_tile + (c0 + i) * HSTU_BC + lo, V_base + (int64_t)lo * v_row_st,
                              O_base + (int64_t)(c0 + i) * o_row_st, v_row_st, o_row_st, 1, jmax - lo, D, false);
            }
        }
        if (n > jmax) {
            HSTU_WV_ACCUM(W_tile + c0 * HSTU_BC + jmax, V_base + (int64_t)jmax * v_row_st,
                          O_base + (int64_t)c0 * o_row_st, v_row_st, o_row_st, g, n - jmax, D, false);
        }
    }
}

/* Apply scale + optional Toeplitz rel_bias + SiLU * norm_scale to SW_tile[br][32]. */
static inline void hstu_fwd_score_rel_tile(float *SW_tile, const float *bias_row, int br, int bc, int64_t q0,
                                           int64_t k0, int64_t max_S, float scale, float norm_scale, bool causal,
                                           bool bf16_scalar_silu) {
    if (!bias_row) max_S = 1;
#if defined(__AVX512F__)
    (void)bf16_scalar_silu;
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm = _mm512_set1_ps(norm_scale);
    const __m512i vrev16 = _mm512_setr_epi32(15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0);
    if (bc == HSTU_BC && (!causal || q0 >= k0 + bc - 1)) {
        for (int r = 0; r < br; ++r) {
            float *sw_row = SW_tile + r * HSTU_BC;
            __m512 s0 = _mm512_mul_ps(_mm512_load_ps(sw_row), vscale);
            __m512 s1 = _mm512_mul_ps(_mm512_load_ps(sw_row + 16), vscale);
            if (bias_row) {
                int64_t bias_base = (q0 + r) - k0 + (max_S - 1);
                s0 = _mm512_add_ps(s0, _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 15)));
                s1 = _mm512_add_ps(s1, _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - 31)));
            }
            _mm512_store_ps(sw_row, hstu_silu_scaled_avx512(s0, vnorm));
            _mm512_store_ps(sw_row + 16, hstu_silu_scaled_avx512(s1, vnorm));
        }
        return;
    }
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        float *sw_row = SW_tile + r * HSTU_BC;
        if (j_valid <= 0) {
            _mm512_store_ps(sw_row, _mm512_setzero_ps());
            _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
            continue;
        }
        int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
        for (int c = 0; c < 2; ++c) {
            int cnt = j_valid - 16 * c;
            if (cnt <= 0) {
                _mm512_store_ps(sw_row + 16 * c, _mm512_setzero_ps());
                continue;
            }
            __mmask16 jm = hstu_mask16(cnt);
            __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, sw_row + 16 * c), vscale);
            if (bias_row) {
                if (cnt >= 16) {
                    __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - (15 + 16 * c)));
                    s = _mm512_add_ps(s, b);
                } else {
                    _Alignas(64) float btmp[16];
                    memset(btmp, 0, sizeof(btmp));
                    for (int j = 0; j < cnt; ++j) btmp[j] = bias_row[bias_base - (16 * c + j)];
                    s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                }
            }
            _mm512_store_ps(sw_row + 16 * c, _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm)));
        }
    }
#else
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        float *sw_row = SW_tile + r * HSTU_BC;
        int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
        for (int j = 0; j < j_valid; ++j) {
            float s = sw_row[j] * scale;
            if (bias_row) s += bias_row[bias_base - j];
            if (bf16_scalar_silu) {
                float silu, dsilu;
                hstu_silu_and_grad_scalar(s, &silu, &dsilu);
                sw_row[j] = silu * norm_scale;
            } else {
                sw_row[j] = hstu_silu_scalar(s) * norm_scale;
            }
        }
        for (int j = j_valid; j < bc; ++j) sw_row[j] = 0.0f;
    }
#endif
}

/* Apply scale + dense [max_S, max_S] bias + SiLU * norm_scale to SW_tile[br][32]. */
static inline void hstu_fwd_score_dense_tile(float *SW_tile, const float *bias_bh, int br, int bc, int64_t q0,
                                             int64_t k0, int64_t max_S, float scale, float norm_scale, bool causal) {
#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm = _mm512_set1_ps(norm_scale);
    if (bc == HSTU_BC && (!causal || q0 >= k0 + bc - 1)) {
        for (int r = 0; r < br; ++r) {
            float *sw_row = SW_tile + r * HSTU_BC;
            const float *brow = bias_bh + (q0 + r) * max_S + k0;
            __m512 s0 = _mm512_fmadd_ps(_mm512_load_ps(sw_row), vscale, _mm512_loadu_ps(brow));
            __m512 s1 = _mm512_fmadd_ps(_mm512_load_ps(sw_row + 16), vscale, _mm512_loadu_ps(brow + 16));
            _mm512_store_ps(sw_row, hstu_silu_scaled_avx512(s0, vnorm));
            _mm512_store_ps(sw_row + 16, hstu_silu_scaled_avx512(s1, vnorm));
        }
        return;
    }
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        float *sw_row = SW_tile + r * HSTU_BC;
        if (j_valid <= 0) {
            _mm512_store_ps(sw_row, _mm512_setzero_ps());
            _mm512_store_ps(sw_row + 16, _mm512_setzero_ps());
            continue;
        }
        const float *brow = bias_bh + qi * max_S + k0;
        for (int c = 0; c < 2; ++c) {
            int cnt = j_valid - 16 * c;
            if (cnt <= 0) {
                _mm512_store_ps(sw_row + 16 * c, _mm512_setzero_ps());
                continue;
            }
            __mmask16 jm = hstu_mask16(cnt);
            __m512 s = _mm512_fmadd_ps(_mm512_maskz_load_ps(jm, sw_row + 16 * c), vscale,
                                       _mm512_maskz_loadu_ps(jm, brow + 16 * c));
            _mm512_store_ps(sw_row + 16 * c, _mm512_maskz_mov_ps(jm, hstu_silu_scaled_avx512(s, vnorm)));
        }
    }
#else
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        float *sw_row = SW_tile + r * HSTU_BC;
        const float *brow = bias_bh + qi * max_S + k0;
        for (int j = 0; j < j_valid; ++j) sw_row[j] = hstu_silu_scalar(sw_row[j] * scale + brow[j]) * norm_scale;
        for (int j = j_valid; j < bc; ++j) sw_row[j] = 0.0f;
    }
#endif
}

/* Compute backward W_tile, dS_tile, and optional Toeplitz dbias_row accumulation for one [br][32] tile. */
static inline void hstu_bwd_score_rel_tile(const float *S_tile, const float *dW_tile, float *W_tile, float *dS_tile,
                                           const float *bias_row, float *dbias_row, int br, int bc, int64_t q0,
                                           int64_t k0, int64_t max_S, float scale, float norm_scale, bool causal) {
    if (!bias_row) max_S = 1;
#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm = _mm512_set1_ps(norm_scale);
    const __m512i vrev16 = _mm512_setr_epi32(15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0);
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        const float *s_row = S_tile + r * HSTU_BC;
        const float *dw_row = dW_tile + r * HSTU_BC;
        float *w_row = W_tile + r * HSTU_BC;
        float *ds_row = dS_tile + r * HSTU_BC;
        if (j_valid <= 0) {
            _mm512_store_ps(w_row, _mm512_setzero_ps());
            _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
            _mm512_store_ps(ds_row, _mm512_setzero_ps());
            _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
            continue;
        }
        int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
        for (int c = 0; c < 2; ++c) {
            int cnt = j_valid - 16 * c;
            if (cnt <= 0) {
                _mm512_store_ps(w_row + 16 * c, _mm512_setzero_ps());
                _mm512_store_ps(ds_row + 16 * c, _mm512_setzero_ps());
                continue;
            }
            __mmask16 jm = hstu_mask16(cnt);
            __m512 s = _mm512_mul_ps(_mm512_maskz_load_ps(jm, s_row + 16 * c), vscale);
            if (bias_row) {
                if (cnt >= 16) {
                    __m512 b = _mm512_permutexvar_ps(vrev16, _mm512_loadu_ps(bias_row + bias_base - (15 + 16 * c)));
                    s = _mm512_add_ps(s, b);
                } else {
                    _Alignas(64) float btmp[16];
                    memset(btmp, 0, sizeof(btmp));
                    for (int j = 0; j < cnt; ++j) btmp[j] = bias_row[bias_base - (16 * c + j)];
                    s = _mm512_add_ps(s, _mm512_load_ps(btmp));
                }
            }
            __m512 silu, dsilu;
            hstu_silu_and_grad_avx512(s, &silu, &dsilu);
            __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
            __m512 dw = _mm512_maskz_load_ps(jm, dw_row + 16 * c);
            __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
            _mm512_store_ps(w_row + 16 * c, w);
            _mm512_store_ps(ds_row + 16 * c, _mm512_mul_ps(ds_raw, vscale));
            if (dbias_row) {
                if (cnt >= 16) {
                    float *dst_b = dbias_row + bias_base - (15 + 16 * c);
                    __m512 cur = _mm512_loadu_ps(dst_b);
                    _mm512_storeu_ps(dst_b, _mm512_add_ps(cur, _mm512_permutexvar_ps(vrev16, ds_raw)));
                } else {
                    _Alignas(64) float dstmp[16];
                    _mm512_store_ps(dstmp, ds_raw);
                    for (int j = 0; j < cnt; ++j) dbias_row[bias_base - (16 * c + j)] += dstmp[j];
                }
            }
        }
    }
#else
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        const float *s_row = S_tile + r * HSTU_BC;
        const float *dw_row = dW_tile + r * HSTU_BC;
        float *w_row = W_tile + r * HSTU_BC;
        float *ds_row = dS_tile + r * HSTU_BC;
        int64_t bias_base = bias_row ? (qi - k0 + (max_S - 1)) : 0;
        for (int j = 0; j < j_valid; ++j) {
            float s = s_row[j] * scale;
            if (bias_row) s += bias_row[bias_base - j];
            float silu = 0.0f, dsilu = 0.0f;
            hstu_silu_and_grad_scalar(s, &silu, &dsilu);
            w_row[j] = silu * norm_scale;
            float ds_raw = dw_row[j] * norm_scale * dsilu;
            ds_row[j] = ds_raw * scale;
            if (dbias_row) dbias_row[bias_base - j] += ds_raw;
        }
        for (int j = j_valid; j < bc; ++j) {
            w_row[j] = 0.0f;
            ds_row[j] = 0.0f;
        }
    }
#endif
}

/* Compute backward W_tile, dS_tile, and dense dbias_bh stores for one [br][32] tile. */
static inline void hstu_bwd_score_dense_tile(const float *S_tile, const float *dW_tile, float *W_tile, float *dS_tile,
                                             const float *bias_bh, float *dbias_bh, int row_mode, int br, int bc,
                                             int64_t q0, int64_t k0, int64_t L_b, int64_t max_S, float scale,
                                             float norm_scale, bool causal) {
#if defined(__AVX512F__)
    const __m512 vscale = _mm512_set1_ps(scale);
    const __m512 vnorm = _mm512_set1_ps(norm_scale);
    if (bc == HSTU_BC && (!causal || q0 >= k0 + bc - 1)) {
        for (int r = 0; r < br; ++r) {
            int64_t qi = q0 + r;
            const float *s_row = S_tile + r * HSTU_BC;
            const float *dw_row = dW_tile + r * HSTU_BC;
            float *w_row = W_tile + r * HSTU_BC;
            float *ds_row = dS_tile + r * HSTU_BC;
            const float *brow = bias_bh + qi * max_S + k0;
            float *dbrow = dbias_bh + hstu_as_geom(0, row_mode, qi, L_b, max_S) + k0;
            __m512 s0 = _mm512_fmadd_ps(_mm512_load_ps(s_row), vscale, _mm512_loadu_ps(brow));
            __m512 s1 = _mm512_fmadd_ps(_mm512_load_ps(s_row + 16), vscale, _mm512_loadu_ps(brow + 16));
            __m512 silu0, dsilu0, silu1, dsilu1;
            hstu_silu_and_grad_avx512(s0, &silu0, &dsilu0);
            hstu_silu_and_grad_avx512(s1, &silu1, &dsilu1);
            __m512 ds_raw0 = _mm512_mul_ps(_mm512_mul_ps(_mm512_load_ps(dw_row), vnorm), dsilu0);
            __m512 ds_raw1 = _mm512_mul_ps(_mm512_mul_ps(_mm512_load_ps(dw_row + 16), vnorm), dsilu1);
            _mm512_store_ps(w_row, _mm512_mul_ps(silu0, vnorm));
            _mm512_store_ps(w_row + 16, _mm512_mul_ps(silu1, vnorm));
            _mm512_store_ps(ds_row, _mm512_mul_ps(ds_raw0, vscale));
            _mm512_store_ps(ds_row + 16, _mm512_mul_ps(ds_raw1, vscale));
            _mm512_storeu_ps(dbrow, ds_raw0);
            _mm512_storeu_ps(dbrow + 16, ds_raw1);
        }
        return;
    }
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        const float *s_row = S_tile + r * HSTU_BC;
        const float *dw_row = dW_tile + r * HSTU_BC;
        float *w_row = W_tile + r * HSTU_BC;
        float *ds_row = dS_tile + r * HSTU_BC;
        if (j_valid <= 0) {
            _mm512_store_ps(w_row, _mm512_setzero_ps());
            _mm512_store_ps(w_row + 16, _mm512_setzero_ps());
            _mm512_store_ps(ds_row, _mm512_setzero_ps());
            _mm512_store_ps(ds_row + 16, _mm512_setzero_ps());
            continue;
        }
        const float *brow = bias_bh + qi * max_S + k0;
        float *dbrow = dbias_bh + hstu_as_geom(0, row_mode, qi, L_b, max_S) + k0;
        for (int c = 0; c < 2; ++c) {
            int cnt = j_valid - 16 * c;
            if (cnt <= 0) {
                _mm512_store_ps(w_row + 16 * c, _mm512_setzero_ps());
                _mm512_store_ps(ds_row + 16 * c, _mm512_setzero_ps());
                continue;
            }
            __mmask16 jm = hstu_mask16(cnt);
            __m512 s = _mm512_fmadd_ps(_mm512_maskz_load_ps(jm, s_row + 16 * c), vscale,
                                       _mm512_maskz_loadu_ps(jm, brow + 16 * c));
            __m512 silu, dsilu;
            hstu_silu_and_grad_avx512(s, &silu, &dsilu);
            __m512 w = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(silu, vnorm));
            __m512 dw = _mm512_maskz_load_ps(jm, dw_row + 16 * c);
            __m512 ds_raw = _mm512_maskz_mov_ps(jm, _mm512_mul_ps(_mm512_mul_ps(dw, vnorm), dsilu));
            _mm512_store_ps(w_row + 16 * c, w);
            _mm512_store_ps(ds_row + 16 * c, _mm512_mul_ps(ds_raw, vscale));
            _mm512_mask_storeu_ps(dbrow + 16 * c, jm, ds_raw);
        }
    }
#else
    for (int r = 0; r < br; ++r) {
        int64_t qi = q0 + r;
        int j_valid = causal ? hstu_clamp_cols(qi - k0 + 1, bc) : bc;
        const float *s_row = S_tile + r * HSTU_BC;
        const float *dw_row = dW_tile + r * HSTU_BC;
        float *w_row = W_tile + r * HSTU_BC;
        float *ds_row = dS_tile + r * HSTU_BC;
        const float *brow = bias_bh + qi * max_S + k0;
        float *dbrow = dbias_bh + hstu_as_geom(0, row_mode, qi, L_b, max_S) + k0;
        for (int j = 0; j < j_valid; ++j) {
            float silu = 0.0f, dsilu = 0.0f;
            hstu_silu_and_grad_scalar(s_row[j] * scale + brow[j], &silu, &dsilu);
            w_row[j] = silu * norm_scale;
            float ds_raw = dw_row[j] * norm_scale * dsilu;
            ds_row[j] = ds_raw * scale;
            dbrow[j] = ds_raw;
        }
        for (int j = j_valid; j < bc; ++j) {
            w_row[j] = 0.0f;
            ds_row[j] = 0.0f;
        }
    }
#endif
}

/* Execute one f32 forward query tile [q0, q0+br) for sequence b, head h (Toeplitz/no-bias or dense bias). */
static void hstu_fwd_qtile(const float *Q, const float *K, const float *V, const float *bias_ptr, bool is_dense,
                           float *O, int64_t start_b, int64_t L_b, int64_t H, int64_t D, int64_t h, int64_t max_S,
                           float scale, float norm_scale, bool causal, int64_t q0, RtHstuWorkScratch *ws) {
    int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
    int64_t row_st = H * D;
    const float *Qb = Q + (start_b * H + h) * D;
    const float *Kb = K + (start_b * H + h) * D;
    const float *Vb = V + (start_b * H + h) * D;
    float *Ob = O + (start_b * H + h) * D;

    _Alignas(64) float SW_tile[HSTU_BR * HSTU_BC];
    const bool use_otile = (ws != NULL && D > 0 && D <= 128);
    float *O_tile = use_otile ? ws->fwd_qtile.O_tile : NULL;
    const float *Q_q0 = Qb + q0 * row_st;
#if defined(__AVX512F__)
    const float *Q_src = Q_q0;
    int64_t q_st = row_st;
    if (use_otile) {
        float *Q_tile = ws->fwd_qtile.Q_tile;
        for (int r = 0; r < br; ++r)
            memcpy(Q_tile + (int64_t)r * D, Q_q0 + (int64_t)r * row_st, (size_t)D * sizeof(float));
        Q_src = Q_tile;
        q_st = D;
    }
#endif
    float *O_q0 = Ob + q0 * row_st;
    float *O_dst = use_otile ? O_tile : O_q0;
    int64_t o_st = use_otile ? D : row_st;
    int64_t k_limit = causal ? ((q0 + br < L_b) ? (q0 + br) : L_b) : L_b;

    for (int64_t k0 = 0; k0 < k_limit; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *K_k0 = Kb + k0 * row_st;
        const float *V_k0 = Vb + k0 * row_st;
        int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
#if defined(__AVX512F__)
        if (use_otile) {
            float *B_T = ws->fwd_qtile.B_T;
            hstu_pack_bt_avx512(K_k0, row_st, bc, (int)D, B_T);
            hstu_qk_tile_packed_causal_avx512(Q_src, q_st, K_k0, row_st, B_T, br, bc, qk_diag, D, SW_tile);
        } else {
            hstu_qk_tile_causal_avx512(Q_src, q_st, K_k0, row_st, br, bc, qk_diag, D, SW_tile);
        }
#else
        hstu_qk_tile_causal_scalar(Q_q0, row_st, K_k0, row_st, br, bc, qk_diag, D, SW_tile);
#endif
        if (is_dense) hstu_fwd_score_dense_tile(SW_tile, bias_ptr, br, bc, q0, k0, max_S, scale, norm_scale, causal);
        else hstu_fwd_score_rel_tile(SW_tile, bias_ptr, br, bc, q0, k0, max_S, scale, norm_scale, causal, false);
        hstu_wv_accum_causal_rows(SW_tile, V_k0, O_dst, row_st, o_st, br, bc, qk_diag, D, k0 == 0);
    }
    if (use_otile) {
        for (int r = 0; r < br; ++r)
            memcpy(O_q0 + (int64_t)r * row_st, O_tile + (int64_t)r * D, (size_t)D * sizeof(float));
    }
}

/* Full (b, h) f32 forward with k0 outer / q0 inner (packs K/V once per k0 tile; bit-identical to hstu_fwd_qtile). */
static void hstu_fwd_bh(const float *Q, const float *K, const float *V, const float *bias_ptr, bool is_dense, float *O,
                        int64_t start_b, int64_t L_b, int64_t H, int64_t D, int64_t h, int64_t max_S, float scale,
                        float norm_scale, bool causal, RtHstuWorkScratch *ws) {
    if (L_b <= 0) return;
    int64_t row_st = H * D;
    const float *Qb = Q + (start_b * H + h) * D;
    const float *Kb = K + (start_b * H + h) * D;
    const float *Vb = V + (start_b * H + h) * D;
    float *Ob = O + (start_b * H + h) * D;

    _Alignas(64) float SW_tile[HSTU_BR * HSTU_BC];
    const bool use_ktile = (ws != NULL && D > 0 && D <= 128);
    const bool use_qbh = (use_ktile && L_b * D <= 16384);
    float *V_tile = use_ktile ? ws->fwd_bh.V_tile : NULL;
    const float *Q_src = Qb;
    float *O_dst = Ob;
    int64_t qo_st = row_st;
    if (use_qbh) {
        float *Q_bh = ws->fwd_bh.Q_bh;
        for (int64_t i = 0; i < L_b; ++i) memcpy(Q_bh + i * D, Qb + i * row_st, (size_t)D * sizeof(float));
        Q_src = Q_bh;
        O_dst = ws->fwd_bh.O_bh;
        qo_st = D;
    }
#if defined(__AVX512F__)
    float *K_T = use_ktile ? ws->fwd_bh.K_T : NULL;
#endif

    for (int64_t k0 = 0; k0 < L_b; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *K_k0 = Kb + k0 * row_st;
        const float *V_k0 = Vb + k0 * row_st;
        const float *V_src = V_k0;
        int64_t v_st = row_st;
        if (use_ktile) {
            for (int c = 0; c < bc; ++c)
                memcpy(V_tile + (int64_t)c * D, V_k0 + (int64_t)c * row_st, (size_t)D * sizeof(float));
            V_src = V_tile;
            v_st = D;
        }
#if defined(__AVX512F__)
        if (use_ktile) hstu_pack_bt_avx512(K_k0, row_st, bc, (int)D, K_T);
#endif
        int64_t q_start = causal ? k0 : 0;
        for (int64_t q0 = q_start; q0 < L_b; q0 += HSTU_BR) {
            int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
            const float *Q_q0 = Q_src + q0 * qo_st;
            float *O_q0 = O_dst + q0 * qo_st;
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
#if defined(__AVX512F__)
            if (use_ktile)
                hstu_qk_tile_packed_causal_avx512(Q_q0, qo_st, K_k0, row_st, K_T, br, bc, qk_diag, D, SW_tile);
            else hstu_qk_tile_causal_avx512(Q_q0, qo_st, K_k0, row_st, br, bc, qk_diag, D, SW_tile);
#else
            hstu_qk_tile_causal_scalar(Q_q0, qo_st, K_k0, row_st, br, bc, qk_diag, D, SW_tile);
#endif
            if (is_dense)
                hstu_fwd_score_dense_tile(SW_tile, bias_ptr, br, bc, q0, k0, max_S, scale, norm_scale, causal);
            else hstu_fwd_score_rel_tile(SW_tile, bias_ptr, br, bc, q0, k0, max_S, scale, norm_scale, causal, false);
            hstu_wv_accum_causal_rows(SW_tile, V_src, O_q0, v_st, qo_st, br, bc, qk_diag, D, k0 == 0);
        }
    }
    if (use_qbh) {
        for (int64_t i = 0; i < L_b; ++i) memcpy(Ob + i * row_st, O_dst + i * D, (size_t)D * sizeof(float));
    }
}

/* Execute full f32 backward for one (b, h) sequence-head pair (Toeplitz/no-bias or dense bias). */
static void hstu_bwd_bh(const float *dO, const float *Q, const float *K, const float *V, const float *bias_ptr,
                        float *dQ, float *dK, float *dV, float *dbias_ptr, bool is_dense, int row_mode, int64_t start_b,
                        int64_t L_b, int64_t H, int64_t D, int64_t h, int64_t max_S, float scale, float norm_scale,
                        bool causal, RtHstuWorkScratch *ws) {
    if (L_b <= 0) return;
    int64_t row_st = H * D;
    const float *dOb = dO + (start_b * H + h) * D;
    const float *Qb = Q + (start_b * H + h) * D;
    const float *Kb = K + (start_b * H + h) * D;
    const float *Vb = V + (start_b * H + h) * D;
    float *dQb = dQ + (start_b * H + h) * D;
    float *dKb = dK + (start_b * H + h) * D;
    float *dVb = dV + (start_b * H + h) * D;

    _Alignas(64) float S_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float dS_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_T[HSTU_BC * HSTU_BR];
    _Alignas(64) float dS_T[HSTU_BC * HSTU_BR];
    const bool use_kvtile = (ws != NULL && D > 0 && D <= 128);
    const bool use_qbh = (use_kvtile && L_b * D <= 16384);
    float *dK_tile = use_kvtile ? ws->bwd_bh.dK_tile : NULL;
    float *dV_tile = use_kvtile ? ws->bwd_bh.dV_tile : NULL;
    float *K_tile = use_kvtile ? ws->bwd_bh.K_tile : NULL;
    const float *Q_src = Qb, *dO_src = dOb;
    float *dQ_dst = dQb;
    int64_t q_st = row_st;
    if (use_qbh) {
        float *Q_bh = ws->bwd_bh.Q_bh, *dO_bh = ws->bwd_bh.dO_bh, *dQ_bh = ws->bwd_bh.dQ_bh;
        for (int64_t i = 0; i < L_b; ++i) {
            memcpy(Q_bh + i * D, Qb + i * row_st, (size_t)D * sizeof(float));
            memcpy(dO_bh + i * D, dOb + i * row_st, (size_t)D * sizeof(float));
        }
        memset(dQ_bh, 0, (size_t)(L_b * D) * sizeof(float));
        Q_src = Q_bh;
        dO_src = dO_bh;
        dQ_dst = dQ_bh;
        q_st = D;
    } else {
        for (int64_t i = 0; i < L_b; ++i) memset(dQb + i * row_st, 0, (size_t)D * sizeof(float));
    }
    if (!use_kvtile) {
        for (int64_t i = 0; i < L_b; ++i) {
            memset(dKb + i * row_st, 0, (size_t)D * sizeof(float));
            memset(dVb + i * row_st, 0, (size_t)D * sizeof(float));
        }
    }
#if defined(__AVX512F__)
    float *K_T = use_kvtile ? ws->bwd_bh.K_T : NULL;
    float *V_T = use_kvtile ? ws->bwd_bh.V_T : NULL;
#endif

    for (int64_t k0 = 0; k0 < L_b; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const float *K_k0 = Kb + k0 * row_st, *V_k0 = Vb + k0 * row_st;
        const float *K_src = K_k0;
        int64_t k_st = row_st;
        float *dK_k0 = dKb + k0 * row_st, *dV_k0 = dVb + k0 * row_st;
        float *dK_dst = use_kvtile ? dK_tile : dK_k0;
        float *dV_dst = use_kvtile ? dV_tile : dV_k0;
        int64_t kv_st = use_kvtile ? D : row_st;
        if (use_kvtile) {
            for (int c = 0; c < bc; ++c)
                memcpy(K_tile + (int64_t)c * D, K_k0 + (int64_t)c * row_st, (size_t)D * sizeof(float));
            K_src = K_tile;
            k_st = D;
            memset(dK_tile, 0, (size_t)bc * (size_t)D * sizeof(float));
            memset(dV_tile, 0, (size_t)bc * (size_t)D * sizeof(float));
        }
#if defined(__AVX512F__)
        if (use_kvtile) {
            hstu_pack_bt_avx512(K_src, k_st, bc, (int)D, K_T);
            hstu_pack_bt_avx512(V_k0, row_st, bc, (int)D, V_T);
        }
#endif
        int64_t q_start = causal ? k0 : 0;
        for (int64_t q0 = q_start; q0 < L_b; q0 += HSTU_BR) {
            int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
            const float *Q_q0 = Q_src + q0 * q_st, *dO_q0 = dO_src + q0 * q_st;
            float *dQ_q0 = dQ_dst + q0 * q_st;
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
#if defined(__AVX512F__)
            if (use_kvtile) {
                hstu_qk_tile_packed_causal_avx512(Q_q0, q_st, K_src, k_st, K_T, br, bc, qk_diag, D, S_tile);
                hstu_qk_tile_packed_causal_avx512(dO_q0, q_st, V_k0, row_st, V_T, br, bc, qk_diag, D, dW_tile);
            } else {
                hstu_qk_tile_causal_avx512(Q_q0, q_st, K_k0, row_st, br, bc, qk_diag, D, S_tile);
                hstu_qk_tile_causal_avx512(dO_q0, q_st, V_k0, row_st, br, bc, qk_diag, D, dW_tile);
            }
#else
            hstu_qk_tile_causal_scalar(Q_q0, q_st, K_src, k_st, br, bc, qk_diag, D, S_tile);
            hstu_qk_tile_causal_scalar(dO_q0, q_st, V_k0, row_st, br, bc, qk_diag, D, dW_tile);
#endif
            if (is_dense)
                hstu_bwd_score_dense_tile(S_tile, dW_tile, W_tile, dS_tile, bias_ptr, dbias_ptr, row_mode, br, bc, q0,
                                          k0, L_b, max_S, scale, norm_scale, causal);
            else
                hstu_bwd_score_rel_tile(S_tile, dW_tile, W_tile, dS_tile, bias_ptr, dbias_ptr, br, bc, q0, k0, max_S,
                                        scale, norm_scale, causal);

            hstu_wv_accum_causal_rows(dS_tile, K_src, dQ_q0, k_st, q_st, br, bc, qk_diag, D, false);
            hstu_transpose_tile32(dS_tile, dS_T, br, bc);
            hstu_transpose_tile32(W_tile, W_T, br, bc);
            int64_t k_off = causal ? (k0 - q0) : -(int64_t)bc;
            hstu_wv_accum_causal_keys(dS_T, Q_q0, dK_dst, q_st, kv_st, bc, br, k_off, D);
            hstu_wv_accum_causal_keys(W_T, dO_q0, dV_dst, q_st, kv_st, bc, br, k_off, D);
        }
        if (use_kvtile) {
            for (int c = 0; c < bc; ++c) {
                memcpy(dK_k0 + (int64_t)c * row_st, dK_tile + (int64_t)c * D, (size_t)D * sizeof(float));
                memcpy(dV_k0 + (int64_t)c * row_st, dV_tile + (int64_t)c * D, (size_t)D * sizeof(float));
            }
        }
    }
    if (use_qbh) {
        for (int64_t i = 0; i < L_b; ++i) memcpy(dQb + i * row_st, dQ_dst + i * D, (size_t)D * sizeof(float));
    }
}

/* -------------------------------------------------------------------------
 * BF16 Flash-HSTU forward & backward (bf16 Q/K/V/dO, f32 SiLU/bias/accum,
 * bf16 forward O, f32 packed [dQ | dK | dV | d_rel_bias] backward grads).
 * Uses AVX-512_BF16 vdpbf16ps tiles when available, else portable C11 fallback.
 * ------------------------------------------------------------------------- */
_Static_assert(HSTU_BR == 32 && HSTU_BC == 32, "BF16 HSTU requires 32x32 attention tiles");

static void hstu_wv_accum_causal_rows_bf16(const uint16_t *w, const uint16_t *rhs, float *out, int64_t rhs_st,
                                           int64_t out_st, int m, int n, int64_t diag, int64_t d, bool zero_init) {
    if (diag >= n || !rt_hstu_bf16_rhs_nonfinite(rhs, rhs_st, n, d)) {
        rt_hstu_wv_tile_accum_bf16(w, rhs, out, rhs_st, out_st, m, n, d, zero_init);
        return;
    }
    for (int r0 = 0; r0 < m; r0 += 8) {
        int g = (m - r0 < 8) ? m - r0 : 8;
        int jmin = hstu_clamp_cols(diag + r0, n);
        rt_hstu_wv_range_bf16(w + r0 * HSTU_BC, rhs, out + r0 * out_st, rhs_st, out_st, g, jmin, d, zero_init);
        for (int i = 0; i < g; ++i) {
            int jr = hstu_clamp_cols(diag + r0 + i, n);
            if (jr > jmin)
                rt_hstu_wv_range_bf16(w + (r0 + i) * HSTU_BC + jmin, rhs + jmin * rhs_st, out + (r0 + i) * out_st,
                                      rhs_st, out_st, 1, jr - jmin, d, false);
        }
    }
}

static void hstu_wv_accum_causal_keys_bf16(const uint16_t *w, const uint16_t *rhs, float *out, int64_t row_st, int m,
                                           int n, int64_t off, int64_t d) {
    if (off + m - 1 <= 0 || !rt_hstu_bf16_rhs_nonfinite(rhs, row_st, n, d)) {
        rt_hstu_wv_tile_accum_bf16(w, rhs, out, row_st, row_st, m, n, d, false);
        return;
    }
    for (int c0 = 0; c0 < m; c0 += 8) {
        int g = (m - c0 < 8) ? m - c0 : 8;
        int jmax = hstu_clamp_cols(off + c0 + g - 1, n);
        for (int i = 0; i < g; ++i) {
            int lo = hstu_clamp_cols(off + c0 + i, n);
            if (jmax > lo)
                rt_hstu_wv_range_bf16(w + (c0 + i) * HSTU_BC + lo, rhs + lo * row_st, out + (c0 + i) * row_st, row_st,
                                      row_st, 1, jmax - lo, d, false);
        }
        if (n > jmax)
            rt_hstu_wv_range_bf16(w + c0 * HSTU_BC + jmax, rhs + jmax * row_st, out + c0 * row_st, row_st, row_st, g,
                                  n - jmax, d, false);
    }
}

static bool hstu_fwd_qtile_bf16(const uint16_t *Q, const uint16_t *K, const uint16_t *V, const float *bias_row,
                                uint16_t *O, int64_t start_b, int64_t L_b, int64_t H, int64_t D, int64_t h,
                                int64_t max_S, float scale, float norm_scale, bool causal, int64_t q0,
                                RtHstuWorkScratch *ws) {
    int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
    int64_t row_st = H * D;
    const uint16_t *Qb = Q + (start_b * H + h) * D;
    const uint16_t *Kb = K + (start_b * H + h) * D;
    const uint16_t *Vb = V + (start_b * H + h) * D;
    uint16_t *Ob = O + (start_b * H + h) * D;

    _Alignas(64) float SW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t W_bf16[HSTU_BR * HSTU_BC];
    _Alignas(64) float O_stack[HSTU_BR * 128];
    float *O_tile = O_stack, *O_heap = NULL;
    if (ws && D <= 256) {
        O_tile = ws->fwd_bf16.O_tile;
    } else if (D > 128) {
        int64_t bytes = hstu_as_geom(6, D, (int64_t)br * (int64_t)sizeof(float), 0, 0);
        if (bytes < 0) return false;
        O_heap = (float *)malloc((size_t)bytes);
        if (!O_heap) return false;
        O_tile = O_heap;
    }
    int64_t k_limit = causal ? q0 + br : L_b;
    const uint16_t *Q_q0 = Qb + q0 * row_st;
    uint16_t *O_q0 = Ob + q0 * row_st;
    if (k_limit <= 0) {
        for (int r = 0; r < br; ++r) memset(O_q0 + (int64_t)r * row_st, 0, (size_t)D * sizeof(uint16_t));
        free(O_heap);
        return true;
    }
    for (int64_t k0 = 0; k0 < k_limit; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const uint16_t *K_k0 = Kb + k0 * row_st, *V_k0 = Vb + k0 * row_st;
        int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
        rt_hstu_qk_tile_causal_bf16(Q_q0, K_k0, row_st, br, bc, qk_diag, D, SW_tile);
        hstu_fwd_score_rel_tile(SW_tile, bias_row, br, bc, q0, k0, max_S, scale, norm_scale, causal, true);
        rt_hstu_f32_to_bf16_tile32(SW_tile, W_bf16, br, bc);
        hstu_wv_accum_causal_rows_bf16(W_bf16, V_k0, O_tile, row_st, D, br, bc, qk_diag, D, k0 == 0);
    }
    for (int r = 0; r < br; ++r) rt_hstu_store_f32_to_bf16_row(O_tile + (int64_t)r * D, O_q0 + (int64_t)r * row_st, D);
    free(O_heap);
    return true;
}

static void hstu_bwd_bh_bf16(const uint16_t *dO, const uint16_t *Q, const uint16_t *K, const uint16_t *V,
                             const float *bias_row, float *dQ, float *dK, float *dV, float *dbias_row, int64_t start_b,
                             int64_t L_b, int64_t H, int64_t D, int64_t h, int64_t max_S, float scale, float norm_scale,
                             bool causal) {
    if (L_b <= 0) return;
    int64_t row_st = H * D;
    const uint16_t *dOb = dO + (start_b * H + h) * D, *Qb = Q + (start_b * H + h) * D;
    const uint16_t *Kb = K + (start_b * H + h) * D, *Vb = V + (start_b * H + h) * D;
    float *dQb = dQ + (start_b * H + h) * D, *dKb = dK + (start_b * H + h) * D, *dVb = dV + (start_b * H + h) * D;
    for (int64_t i = 0; i < L_b; ++i) {
        memset(dQb + i * row_st, 0, (size_t)D * sizeof(float));
        memset(dKb + i * row_st, 0, (size_t)D * sizeof(float));
        memset(dVb + i * row_st, 0, (size_t)D * sizeof(float));
    }
    _Alignas(64) float S_tile[HSTU_BR * HSTU_BC], dW_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) float W_tile[HSTU_BR * HSTU_BC], dS_tile[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t W_bf16[HSTU_BR * HSTU_BC], dS_bf16[HSTU_BR * HSTU_BC];
    _Alignas(64) uint16_t W_T_bf16[HSTU_BC * HSTU_BR], dS_T_bf16[HSTU_BC * HSTU_BR];

    for (int64_t k0 = 0; k0 < L_b; k0 += HSTU_BC) {
        int bc = (L_b - k0 < HSTU_BC) ? (int)(L_b - k0) : HSTU_BC;
        const uint16_t *K_k0 = Kb + k0 * row_st, *V_k0 = Vb + k0 * row_st;
        float *dK_k0 = dKb + k0 * row_st, *dV_k0 = dVb + k0 * row_st;
        int64_t q_start = causal ? k0 : 0;
        for (int64_t q0 = q_start; q0 < L_b; q0 += HSTU_BR) {
            int br = (L_b - q0 < HSTU_BR) ? (int)(L_b - q0) : HSTU_BR;
            const uint16_t *Q_q0 = Qb + q0 * row_st, *dO_q0 = dOb + q0 * row_st;
            float *dQ_q0 = dQb + q0 * row_st;
            int64_t qk_diag = causal ? (q0 - k0 + 1) : (int64_t)bc;
            rt_hstu_qk_tile_causal_bf16(Q_q0, K_k0, row_st, br, bc, qk_diag, D, S_tile);
            rt_hstu_qk_tile_causal_bf16(dO_q0, V_k0, row_st, br, bc, qk_diag, D, dW_tile);
            hstu_bwd_score_rel_tile(S_tile, dW_tile, W_tile, dS_tile, bias_row, dbias_row, br, bc, q0, k0, max_S, scale,
                                    norm_scale, causal);
            rt_hstu_f32_to_bf16_tile32(dS_tile, dS_bf16, br, bc);
            rt_hstu_f32_to_bf16_tile32(W_tile, W_bf16, br, bc);
            rt_hstu_transpose_bf16_tile32(dS_bf16, dS_T_bf16, br, bc);
            rt_hstu_transpose_bf16_tile32(W_bf16, W_T_bf16, br, bc);
            int64_t off = causal ? (k0 - q0) : (1 - bc);
            hstu_wv_accum_causal_rows_bf16(dS_bf16, K_k0, dQ_q0, row_st, row_st, br, bc, qk_diag, D, false);
            hstu_wv_accum_causal_keys_bf16(dS_T_bf16, Q_q0, dK_k0, row_st, bc, br, off, D);
            hstu_wv_accum_causal_keys_bf16(W_T_bf16, dO_q0, dV_k0, row_st, bc, br, off, D);
        }
    }
}

/* Maps Alien-S validation/scan error code (1..26) to the exact C protocol error code and message. */
static bool rt_hstu_err_code(int64_t err, char *errcode, char *errbuf, size_t errsz) {
    static const char *const codes[] = {
        NULL,        "BAD_ARG", "BAD_ARG",   "ERR_INVALID_ARG", "BAD_ARG",   "BAD_DTYPE", "BAD_DTYPE",
        "BAD_DTYPE", "BAD_ARG", "BAD_ARG",   "BAD_ARG",         "BAD_SHAPE", "BAD_SHAPE", "BAD_ARG",
        "BAD_DTYPE", "BAD_ARG", "BAD_SHAPE", "BAD_ARG",         "BAD_ARG",   "BAD_SHAPE", "BAD_ARG",
        "ERR_OOM",   "BAD_ARG", "BAD_ARG",   "BAD_ARG",         "BAD_ARG",   "BAD_ARG"};
    static const char *const msgs[] = {NULL,
                                       "HSTU_ATTN dense bias code requires a bias slot",
                                       "null HSTU_ATTN_BWD dO slot",
                                       "HSTU_ATTN CPU op not supported on CUDA backend",
                                       "null HSTU_ATTN input slot",
                                       "HSTU_ATTN Q/K/V/dO must have matching f32 or bf16 dtype",
                                       "HSTU_ATTN seq_offsets must be i64 or i32",
                                       "HSTU_ATTN rel_bias must be f32",
                                       "invalid HSTU_ATTN dimensions or flags",
                                       "HSTU_ATTN norm_mode=0 requires max_S >= 1",
                                       "HSTU_ATTN shape overflow",
                                       "HSTU_ATTN Q/K/V/dO numel mismatch",
                                       "HSTU_ATTN seq_offsets length must be B+1",
                                       "HSTU_ATTN dense bias requires bias code in [-4, -1], B >= 1 and max_S >= 1",
                                       "HSTU_ATTN dense bias requires f32 Q/K/V",
                                       "HSTU_ATTN dense bias shape overflow",
                                       "HSTU_ATTN dense bias numel must be Bb * Hb * max_S * max_S",
                                       "HSTU_ATTN rel_bias requires bias_H in {1, H} and max_S >= 1",
                                       "HSTU_ATTN rel_bias shape overflow",
                                       "HSTU_ATTN rel_bias numel mismatch",
                                       "HSTU_ATTN bias_H must be 0 when rel_bias is none",
                                       "OOM allocating offsets buffer",
                                       "HSTU_ATTN seq_offsets must start at 0 and end at total_L",
                                       "HSTU_ATTN seq_offsets not monotonic",
                                       "HSTU_ATTN sequence length exceeds max_S for rel_bias",
                                       "HSTU_ATTN_BWD output size overflow",
                                       "HSTU_ATTN_BWD dense pair count overflow"};
    if (err < 1 || err > 26) err = 8;
    return rt_op_err(errcode, errbuf, errsz, codes[err], msgs[err]);
}

/* Shared validation + CSR offset scan + parallelism planner backed by rt_hstu_ops_leaves.aln. */
static bool rt_hstu_validate_plan(const RtState *st, const RtSlot *dO_opt, const RtSlot *Q, const RtSlot *K,
                                  const RtSlot *V, const RtSlot *offs, const RtSlot *rel_bias, int64_t B,
                                  int64_t total_L, int64_t H, int64_t D, int64_t max_S, int64_t bias_H, double scale,
                                  int64_t norm_mode, int64_t causal, bool is_bwd, RtHstuPlan *plan, int64_t *offs_stack,
                                  int64_t **out_offs_heap, char *errcode, char *errbuf, size_t errsz) {
    *out_offs_heap = NULL;
    uint64_t sb = 0;
    memcpy(&sb, &scale, sizeof(sb));
    int64_t any_cu = st->is_cuda || (dO_opt && dO_opt->is_cuda) || (Q && Q->is_cuda) || (K && K->is_cuda) ||
                     (V && V->is_cuda) || (offs && offs->is_cuda) || (rel_bias && rel_bias->is_cuda);
    int64_t fl =
        (is_bwd ? 1 : 0) | (any_cu ? 2 : 0) | (dO_opt ? 4 : 0) | ((Q && K && V && offs) ? 8 : 0) | (rel_bias ? 16 : 0);
    RtHstuValReq req = {fl,
                        Q ? (int64_t)Q->dtype : -1,
                        K ? (int64_t)K->dtype : -1,
                        V ? (int64_t)V->dtype : -1,
                        dO_opt ? (int64_t)dO_opt->dtype : -1,
                        offs ? (int64_t)offs->dtype : -1,
                        rel_bias ? (int64_t)rel_bias->dtype : -1,
                        Q ? Q->numel : 0,
                        K ? K->numel : 0,
                        V ? V->numel : 0,
                        dO_opt ? dO_opt->numel : 0,
                        offs ? offs->numel : 0,
                        rel_bias ? rel_bias->numel : 0,
                        B,
                        total_L,
                        H,
                        D,
                        max_S,
                        bias_H,
                        norm_mode,
                        causal,
                        sb,
                        0,
                        0};
    memset(plan, 0, sizeof(*plan));
    int64_t rc =
        hstu_as_validate_meta((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)plan, (int64_t)sizeof(*plan));
    if (rc != 0) return rt_hstu_err_code(rc, errcode, errbuf, errsz);
    int64_t *off_arr = offs_stack;
    if (plan->offs_heap_bytes > 0) {
        off_arr = (int64_t *)malloc((size_t)plan->offs_heap_bytes);
        if (!off_arr) return rt_hstu_err_code(21, errcode, errbuf, errsz);
        *out_offs_heap = off_arr;
    }
    int64_t raw_bytes = plan->b_plus_1 * (offs->dtype == DT_I64 ? 8 : 4);
    rc = hstu_as_scan_offsets((const uint8_t *)offs->host_ptr, raw_bytes, (uint8_t *)off_arr, plan->b_plus_1 * 8,
                              (const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)plan, (int64_t)sizeof(*plan));
    if (rc != 0) {
        free(*out_offs_heap);
        *out_offs_heap = NULL;
        return rt_hstu_err_code(rc, errcode, errbuf, errsz);
    }
    return true;
}

typedef struct {
    const void *Q, *K, *V;
    const float *bias;
    void *O;
    const int64_t *offs_i64;
    const RtHstuFwdTask *tasks;
    int64_t n_tasks, H, D, max_S, bias_H, Bb, Hb;
    float scale;
    int norm_mode;
    bool causal, is_dense, bf16;
    RtHstuWorkScratch *work_scratch;
    int work_scratch_n;
    _Atomic int64_t next_idx;
    _Atomic bool oom;
} RtHstuFwdPoolCtx;

static void rt_hstu_fwd_pool_worker(void *arg, int tid, int nthreads) {
    (void)nthreads;
    RtHstuFwdPoolCtx *c = (RtHstuFwdPoolCtx *)arg;
    RtHstuWorkScratch *ws = (c->work_scratch && tid >= 0 && tid < c->work_scratch_n) ? &c->work_scratch[tid] : NULL;
    int64_t ss = c->is_dense ? (c->max_S * c->max_S) : 0;
    int64_t blen = (!c->is_dense && c->bias) ? (2 * c->max_S - 1) : 0;
    for (;;) {
        int64_t idx = atomic_fetch_add_explicit(&c->next_idx, 1, memory_order_relaxed);
        if (idx >= c->n_tasks || (c->bf16 && atomic_load_explicit(&c->oom, memory_order_relaxed))) break;
        RtHstuFwdTask t = c->tasks[idx];
        int64_t s0 = c->offs_i64[t.b], L_b = c->offs_i64[t.b + 1] - s0;
        float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
        const float *bp = NULL;
        if (c->bias) {
            bp = c->is_dense ? (c->bias + hstu_as_geom(2, t.b, t.h, c->Bb, c->Hb) * ss)
                             : (c->bias + ((c->bias_H == 1) ? 0 : t.h) * blen);
        }
        if (c->bf16) {
            if (!hstu_fwd_qtile_bf16(c->Q, c->K, c->V, bp, c->O, s0, L_b, c->H, c->D, t.h, c->max_S, c->scale, nscale,
                                     c->causal, t.q0, ws)) {
                atomic_store_explicit(&c->oom, true, memory_order_relaxed);
                break;
            }
        } else if (t.q0 < 0) {
            hstu_fwd_bh(c->Q, c->K, c->V, bp, c->is_dense, c->O, s0, L_b, c->H, c->D, t.h, c->max_S, c->scale, nscale,
                        c->causal, ws);
        } else {
            hstu_fwd_qtile(c->Q, c->K, c->V, bp, c->is_dense, c->O, s0, L_b, c->H, c->D, t.h, c->max_S, c->scale,
                           nscale, c->causal, t.q0, ws);
        }
    }
}

typedef struct {
    const void *dO, *Q, *K, *V;
    const float *rel_bias;
    float *dQ, *dK, *dV, *chunk_dbias;
    const int64_t *offs_i64, *live_b;
    int64_t bias_numel, n_chunks, n_live, H, D, max_S, bias_H;
    float scale;
    int norm_mode;
    bool causal, bf16;
    RtHstuWorkScratch *work_scratch;
    int work_scratch_n;
    _Atomic int64_t next_bh;
} RtHstuBwdPoolCtx;

static void rt_hstu_bwd_one_live(const RtHstuBwdPoolCtx *c, int64_t b, int64_t h, float *db, RtHstuWorkScratch *ws) {
    int64_t s0 = c->offs_i64[b], L_b = c->offs_i64[b + 1] - s0;
    if (L_b <= 0) return;
    float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
    int64_t blen = c->rel_bias ? (2 * c->max_S - 1) : 0;
    const float *br = c->rel_bias ? (c->rel_bias + ((c->bias_H == 1) ? 0 : h) * blen) : NULL;
    float *dbr = db ? (db + ((c->bias_H == 1) ? 0 : h) * blen) : NULL;
    if (c->bf16) {
        hstu_bwd_bh_bf16(c->dO, c->Q, c->K, c->V, br, c->dQ, c->dK, c->dV, dbr, s0, L_b, c->H, c->D, h, c->max_S,
                         c->scale, nscale, c->causal);
        return;
    }
    hstu_bwd_bh(c->dO, c->Q, c->K, c->V, br, c->dQ, c->dK, c->dV, dbr, false, 0, s0, L_b, c->H, c->D, h, c->max_S,
                c->scale, nscale, c->causal, ws);
}

static void rt_hstu_bwd_pool_worker(void *arg, int tid, int nthreads) {
    (void)nthreads;
    RtHstuBwdPoolCtx *c = (RtHstuBwdPoolCtx *)arg;
    RtHstuWorkScratch *ws = (c->work_scratch && tid >= 0 && tid < c->work_scratch_n) ? &c->work_scratch[tid] : NULL;
    if (c->chunk_dbias) {
        int64_t h_mod = c->H % c->n_chunks;
        for (;;) {
            int64_t ch = atomic_fetch_add_explicit(&c->next_bh, 1, memory_order_relaxed);
            if (ch >= c->n_chunks) break;
            float *db = c->chunk_dbias + ch * c->bias_numel;
            for (int64_t li = 0; li < c->n_live; ++li) {
                int64_t b = c->live_b[li];
                int64_t rem = ((b % c->n_chunks) * h_mod) % c->n_chunks;
                int64_t h0 = ch - rem;
                if (h0 < 0) h0 += c->n_chunks;
                for (int64_t h = h0; h < c->H; h += c->n_chunks) rt_hstu_bwd_one_live(c, b, h, db, ws);
            }
        }
        return;
    }
    int64_t total_bh = c->n_live * c->H;
    for (;;) {
        int64_t bh = atomic_fetch_add_explicit(&c->next_bh, 1, memory_order_relaxed);
        if (bh >= total_bh) break;
        rt_hstu_bwd_one_live(c, c->live_b[bh / c->H], bh % c->H, NULL, ws);
    }
}

typedef struct {
    const float *dO, *Q, *K, *V, *bias;
    float *dQ, *dK, *dV, *dbias, *scratch;
    const int64_t *seq_off, *live_b, *offs_i64;
    const RtHstuBwdOrder *wave_order;
    int64_t B, n_live, H, D, max_S, Bb, Hb, bh_begin, bh_end;
    float scale;
    int norm_mode;
    bool causal;
    RtHstuWorkScratch *work_scratch;
    int work_scratch_n;
    _Atomic int64_t next;
} RtHstuDenseBwdCtx;

static inline int64_t hstu_dense_pair_off(const RtHstuDenseBwdCtx *c, int64_t p) {
    return hstu_as_dense_pair_off((const uint8_t *)c->seq_off, (c->n_live + 1) * 8, (const uint8_t *)c->live_b,
                                  c->n_live * 8, (const uint8_t *)c->offs_i64, (c->B + 1) * 8, c->n_live, c->H,
                                  c->causal ? 1 : 0, p);
}

static void rt_hstu_dense_bwd_worker(void *arg, int tid, int nthreads) {
    (void)nthreads;
    RtHstuDenseBwdCtx *c = (RtHstuDenseBwdCtx *)arg;
    RtHstuWorkScratch *ws = (c->work_scratch && tid >= 0 && tid < c->work_scratch_n) ? &c->work_scratch[tid] : NULL;
    int64_t ss = c->max_S * c->max_S, nbh = c->bh_end - c->bh_begin;
    int64_t base_off = c->scratch ? hstu_dense_pair_off(c, c->bh_begin) : 0;
    for (;;) {
        int64_t idx = atomic_fetch_add_explicit(&c->next, 1, memory_order_relaxed);
        if (idx >= nbh) break;
        int64_t bh = c->wave_order ? c->wave_order[idx].bh : (c->bh_begin + idx);
        int64_t b = c->live_b[bh / c->H], h = bh % c->H;
        int64_t s0 = c->offs_i64[b], L_b = c->offs_i64[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, c->max_S, c->norm_mode);
        int64_t si = hstu_as_geom(2, b, h, c->Bb, c->Hb);
        float *db = c->scratch ? (c->scratch + (hstu_dense_pair_off(c, bh) - base_off)) : (c->dbias + si * ss);
        int row_mode = c->scratch ? (c->causal ? 1 : 2) : 0;
        hstu_bwd_bh(c->dO, c->Q, c->K, c->V, c->bias + si * ss, c->dQ, c->dK, c->dV, db, true, row_mode, s0, L_b, c->H,
                    c->D, h, c->max_S, c->scale, nscale, c->causal, ws);
    }
}

static void hstu_dense_reduce_stripe(const RtHstuDenseBwdCtx *c, int64_t first_row, int64_t row_count,
                                     int64_t row_stride) {
    int64_t ss = c->max_S * c->max_S;
    int row_mode = c->causal ? 1 : 2;
    const float *pair_src = c->scratch;
    for (int64_t bh = c->bh_begin; bh < c->bh_end; ++bh) {
        int64_t b = c->live_b[bh / c->H];
        int64_t L_b = c->offs_i64[b + 1] - c->offs_i64[b];
        if (first_row < L_b) {
            int64_t h = bh % c->H;
            float *slice = c->dbias + hstu_as_geom(2, b, h, c->Bb, c->Hb) * ss;
            for (int64_t i0 = first_row; i0 < L_b; i0 += row_stride) {
                int64_t i1 = i0 + row_count < L_b ? i0 + row_count : L_b;
                for (int64_t i = i0; i < i1; ++i) {
                    int64_t jlim = c->causal ? (i + 1) : L_b;
                    float *dst = slice + i * c->max_S;
                    const float *src = pair_src + hstu_as_geom(0, row_mode, i, L_b, c->max_S);
                    int64_t j = 0;
#if defined(__AVX512F__)
                    for (; j + 16 <= jlim; j += 16)
                        _mm512_storeu_ps(dst + j, _mm512_add_ps(_mm512_loadu_ps(dst + j), _mm512_loadu_ps(src + j)));
                    if (j < jlim) {
                        __mmask16 jm = hstu_mask16((int)(jlim - j));
                        _mm512_mask_storeu_ps(
                            dst + j, jm,
                            _mm512_add_ps(_mm512_maskz_loadu_ps(jm, dst + j), _mm512_maskz_loadu_ps(jm, src + j)));
                    }
#else
                    for (; j < jlim; ++j) dst[j] += src[j];
#endif
                }
            }
        }
        pair_src += hstu_as_geom(1, L_b, c->causal ? 1 : 0, 0, 0);
    }
}

static void rt_hstu_dense_reduce_worker(void *arg, int tid, int nthreads) {
    (void)tid;
    RtHstuDenseBwdCtx *c = (RtHstuDenseBwdCtx *)arg;
    if (nthreads == 1) {
        hstu_dense_reduce_stripe(c, 0, c->max_S, c->max_S);
        return;
    }
    const int64_t rows_per_tile = 4;
    int64_t stripes = 2 * nthreads, stride = stripes * rows_per_tile;
    for (;;) {
        int64_t s = atomic_fetch_add_explicit(&c->next, 1, memory_order_relaxed);
        int64_t first_row = s * rows_per_tile;
        if (s >= stripes || first_row >= c->max_S) break;
        hstu_dense_reduce_stripe(c, first_row, rows_per_tile, stride);
    }
}

/* 21. Fused Tiled Jagged Flash-HSTU Forward (f32 rel/dense & bf16 rel). */
static bool rt_op_hstu_attn_fwd(RtState *st, const RtSlot *Q, const RtSlot *K, const RtSlot *V, const RtSlot *offs,
                                const RtSlot *rel_bias, int64_t B, int64_t total_L, int64_t H, int64_t D, int64_t max_S,
                                int64_t bias_H, double scale, int64_t norm_mode, int64_t causal, uint64_t *out_h,
                                char *errcode, char *errbuf, size_t errsz) {
    RtHstuPlan pl;
    int64_t offs_stack[256], *offs_heap = NULL;
    if (!rt_hstu_validate_plan(st, NULL, Q, K, V, offs, rel_bias, B, total_L, H, D, max_S, bias_H, scale, norm_mode,
                               causal, false, &pl, offs_stack, &offs_heap, errcode, errbuf, errsz))
        return false;
    const int64_t *off_arr = offs_heap ? offs_heap : offs_stack;
    bool bf16 = pl.is_bf16 != 0, is_dense = pl.is_dense != 0;
    int oslot = rt_alloc_slot_ex(st, bf16 ? DT_BF16 : DT_F32, pl.n_qkv, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        free(offs_heap);
        return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    }
    if (B == 0 || total_L == 0) {
        free(offs_heap);
        return true;
    }
    const float *bp = rel_bias ? (const float *)rel_bias->host_ptr : NULL;
    void *op = st->slots[oslot].host_ptr;
    float fscale = (float)scale;

    if (pl.fwd_par) {
        RtHstuFwdTask stack_tasks[256], *tasks = stack_tasks, *tasks_heap = NULL;
        if (pl.n_fwd_tasks > 256) {
            tasks_heap = (RtHstuFwdTask *)malloc((size_t)pl.n_fwd_tasks * sizeof(RtHstuFwdTask));
            tasks = tasks_heap;
        }
        if (tasks) {
            int64_t built = hstu_as_build_fwd_tasks((const uint8_t *)off_arr, (B + 1) * 8, B, H, causal, pl.use_bh,
                                                    (uint8_t *)tasks, pl.n_fwd_tasks * (int64_t)sizeof(RtHstuFwdTask),
                                                    pl.n_fwd_tasks);
            if (built != pl.n_fwd_tasks) {
                free(tasks_heap);
                free(offs_heap);
                rt_free_slot_idx(st, oslot);
                *out_h = 0;
                return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_FWD task build failed");
            }
            RtHstuFwdPoolCtx ctx = {
                Q->host_ptr, K->host_ptr, V->host_ptr, bp,     op,    off_arr, tasks,  pl.n_fwd_tasks,
                H,           D,           max_S,       bias_H, pl.bb, pl.hb,   fscale, (int)norm_mode,
                causal != 0, is_dense,    bf16,        NULL,   0,     0,       false};
            atomic_init(&ctx.next_idx, 0);
            atomic_init(&ctx.oom, false);
            int ws_n = rt_hstu_pool_nt(&st->pool, (int)pl.max_t);
            ctx.work_scratch = rt_hstu_scratch_acquire(st, ws_n);
            ctx.work_scratch_n = ctx.work_scratch ? ws_n : 0;
            rt_pool_run(&st->pool, (int)pl.max_t, rt_hstu_fwd_pool_worker, &ctx);
            free(tasks_heap);
            free(offs_heap);
            if (bf16 && atomic_load_explicit(&ctx.oom, memory_order_relaxed)) {
                rt_free_slot_idx(st, oslot);
                *out_h = 0;
                return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "OOM in BF16 HSTU_ATTN_FWD");
            }
            return true;
        }
    }
    RtHstuWorkScratch *ws = rt_hstu_scratch_acquire(st, 1);
    int64_t ss = is_dense ? (max_S * max_S) : 0;
    int64_t blen = (!is_dense && bp) ? (2 * max_S - 1) : 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = off_arr[b], L_b = off_arr[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, max_S, (int)norm_mode);
        for (int64_t h = 0; h < H; ++h) {
            const float *bh_p = !bp ? NULL
                                    : (is_dense ? (bp + hstu_as_geom(2, b, h, pl.bb, pl.hb) * ss)
                                                : (bp + ((bias_H == 1) ? 0 : h) * blen));
            if (bf16) {
                for (int64_t q0 = 0; q0 < L_b; q0 += HSTU_BR) {
                    if (!hstu_fwd_qtile_bf16(Q->host_ptr, K->host_ptr, V->host_ptr, bh_p, op, s0, L_b, H, D, h, max_S,
                                             fscale, nscale, causal != 0, q0, ws)) {
                        rt_free_slot_idx(st, oslot);
                        *out_h = 0;
                        free(offs_heap);
                        return rt_op_err(errcode, errbuf, errsz, "ERR_OOM", "OOM in BF16 HSTU_ATTN_FWD");
                    }
                }
            } else {
                hstu_fwd_bh(Q->host_ptr, K->host_ptr, V->host_ptr, bh_p, is_dense, op, s0, L_b, H, D, h, max_S, fscale,
                            nscale, causal != 0, ws);
            }
        }
    }
    free(offs_heap);
    return true;
}

/* Dense-bias backward wave runner (deterministic (b, h) reduction across bounded scratch waves). */
static bool rt_hstu_run_bwd_dense(RtState *st, const RtHstuPlan *pl, const int64_t *off_arr, const RtSlot *dO,
                                  const RtSlot *Q, const RtSlot *K, const RtSlot *V, const RtSlot *bias, int64_t B,
                                  int64_t H, int64_t D, int64_t max_S, double scale, int64_t norm_mode, int64_t causal,
                                  float *outp, char *errcode, char *errbuf, size_t errsz) {
    const char *env = getenv("ALIEN_ML_HSTU_SCRATCH_FLOATS");
    int64_t budget = hstu_as_parse_scratch_budget((const uint8_t *)(env ? env : ""), env ? (int64_t)strlen(env) : 0);
    bool need_scratch = (pl->bb != B || pl->hb != H);
    int64_t *live_b = NULL, *seq_off = NULL;
    float *scratch = NULL;
    const char *fail_code = NULL, *fail_msg = NULL;
    int64_t lbytes = hstu_as_geom(6, pl->n_live, (int64_t)sizeof(int64_t), 0, 0);
    int64_t obytes = hstu_as_geom(6, pl->n_live + 1, (int64_t)sizeof(int64_t), 0, 0);
    if (lbytes < 0 || obytes < 0) {
        fail_code = "BAD_ARG";
        fail_msg = "HSTU_ATTN_BWD dense scratch overflow";
    } else if (!(live_b = (int64_t *)malloc((size_t)lbytes)) ||
               (need_scratch && !(seq_off = (int64_t *)malloc((size_t)obytes)))) {
        fail_code = "ERR_OOM";
        fail_msg = "OOM allocating HSTU dense d_bias bookkeeping";
    }
    uint64_t dplan[3] = {0};
    if (!fail_code) {
        if (hstu_as_dense_bwd_plan((const uint8_t *)off_arr, (B + 1) * 8, B, H, pl->bb, pl->hb, causal, budget,
                                   (uint8_t *)live_b, lbytes, (uint8_t *)seq_off, need_scratch ? obytes : 0,
                                   (uint8_t *)dplan, (int64_t)sizeof(dplan)) != 0) {
            fail_code = "BAD_ARG";
            fail_msg = "HSTU_ATTN_BWD dense scratch overflow";
        } else {
            need_scratch = dplan[0] != 0;
            if (need_scratch && !(scratch = (float *)malloc((size_t)dplan[2]))) {
                fail_code = "ERR_OOM";
                fail_msg = "OOM allocating HSTU dense d_bias scratch";
            }
        }
    }
    if (fail_code) {
        free(scratch);
        free(seq_off);
        free(live_b);
        return rt_op_err(errcode, errbuf, errsz, fail_code, fail_msg);
    }
    RtHstuDenseBwdCtx ctx = {(const float *)dO->host_ptr,
                             (const float *)Q->host_ptr,
                             (const float *)K->host_ptr,
                             (const float *)V->host_ptr,
                             (const float *)bias->host_ptr,
                             outp,
                             outp + pl->n_qkv,
                             outp + 2 * pl->n_qkv,
                             outp + 3 * pl->n_qkv,
                             need_scratch ? scratch : NULL,
                             seq_off,
                             live_b,
                             off_arr,
                             NULL,
                             B,
                             pl->n_live,
                             H,
                             D,
                             max_S,
                             pl->bb,
                             pl->hb,
                             0,
                             0,
                             (float)scale,
                             (int)norm_mode,
                             causal != 0,
                             NULL,
                             0,
                             0};
    int ws_n = rt_hstu_pool_nt(&st->pool, (int)pl->max_t);
    ctx.work_scratch = rt_hstu_scratch_acquire(st, ws_n);
    ctx.work_scratch_n = ctx.work_scratch ? ws_n : 0;
    RtHstuBwdOrder *ord_buf = NULL;
    int64_t ord_cap = 0, w0 = 0;
    while (w0 < pl->n_pairs) {
        RtHstuWaveReq wr = {
            w0,    pl->n_pairs, pl->n_live, H, causal, need_scratch ? 1 : 0, budget, ord_cap, pl->bwd_par,
            max_S, 0,           0,          0, 0};
        int64_t wrc =
            hstu_as_dense_wave_step((const uint8_t *)seq_off, need_scratch ? obytes : 0, (const uint8_t *)live_b,
                                    lbytes, (const uint8_t *)off_arr, (B + 1) * 8, (uint8_t *)ord_buf,
                                    ord_cap * (int64_t)sizeof(RtHstuBwdOrder), (uint8_t *)&wr, (int64_t)sizeof(wr));
        if (wrc != 0 || wr.out_w1 <= w0 || wr.out_w1 > pl->n_pairs) {
            free(ord_buf);
            free(seq_off);
            free(scratch);
            free(live_b);
            return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_BWD dense wave step failed");
        }
        int64_t nbh = wr.out_w1 - w0;
        if (!wr.out_has_order && wr.out_max_t > 1 && nbh > 1 && nbh <= 32768 && nbh > ord_cap) {
            RtHstuBwdOrder *nb = (RtHstuBwdOrder *)realloc(ord_buf, (size_t)nbh * sizeof(RtHstuBwdOrder));
            if (nb) {
                ord_buf = nb;
                ord_cap = nbh;
                wr.ord_cap = ord_cap;
                wrc = hstu_as_dense_wave_step((const uint8_t *)seq_off, need_scratch ? obytes : 0,
                                              (const uint8_t *)live_b, lbytes, (const uint8_t *)off_arr, (B + 1) * 8,
                                              (uint8_t *)ord_buf, ord_cap * (int64_t)sizeof(RtHstuBwdOrder),
                                              (uint8_t *)&wr, (int64_t)sizeof(wr));
                if (wrc != 0 || wr.out_w1 <= w0 || wr.out_w1 > pl->n_pairs) {
                    free(ord_buf);
                    free(seq_off);
                    free(scratch);
                    free(live_b);
                    return rt_op_err(errcode, errbuf, errsz, "BAD_ARG", "HSTU_ATTN_BWD dense wave step failed");
                }
            }
        }
        ctx.wave_order = wr.out_has_order ? ord_buf : NULL;
        ctx.bh_begin = w0;
        ctx.bh_end = wr.out_w1;
        atomic_init(&ctx.next, 0);
        rt_pool_run(&st->pool, (int)wr.out_max_t, rt_hstu_dense_bwd_worker, &ctx);
        if (need_scratch) {
            atomic_store_explicit(&ctx.next, 0, memory_order_relaxed);
            rt_pool_run(&st->pool, (int)wr.out_max_r, rt_hstu_dense_reduce_worker, &ctx);
        }
        w0 = wr.out_w1;
    }
    free(ord_buf);
    free(seq_off);
    free(scratch);
    free(live_b);
    return true;
}

/* 22. Fused Tiled Jagged Flash-HSTU Backward (packed [dQ | dK | dV | d_bias]). */
static bool rt_op_hstu_attn_bwd(RtState *st, const RtSlot *dO, const RtSlot *Q, const RtSlot *K, const RtSlot *V,
                                const RtSlot *offs, const RtSlot *rel_bias, int64_t B, int64_t total_L, int64_t H,
                                int64_t D, int64_t max_S, int64_t bias_H, double scale, int64_t norm_mode,
                                int64_t causal, uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    RtHstuPlan pl;
    int64_t offs_stack[256], *offs_heap = NULL;
    if (!rt_hstu_validate_plan(st, dO, Q, K, V, offs, rel_bias, B, total_L, H, D, max_S, bias_H, scale, norm_mode,
                               causal, true, &pl, offs_stack, &offs_heap, errcode, errbuf, errsz))
        return false;
    const int64_t *off_arr = offs_heap ? offs_heap : offs_stack;
    int oslot = rt_alloc_slot_ex(st, DT_F32, pl.total_out, false, out_h, errbuf, errsz);
    if (oslot < 0) {
        free(offs_heap);
        return rt_op_err(errcode, NULL, 0, "ALLOC_FAIL", "");
    }
    float *outp = (float *)st->slots[oslot].host_ptr;
    if (pl.bias_numel > 0) memset(outp + pl.three_qkv, 0, (size_t)pl.bias_numel * sizeof(float));
    if (B == 0 || total_L == 0 || (pl.is_dense && pl.n_pairs == 0)) {
        if (pl.three_qkv > 0) memset(outp, 0, (size_t)pl.three_qkv * sizeof(float));
        free(offs_heap);
        return true;
    }
    if (pl.three_qkv >= (1 << 20)) {
        for (int64_t p = 0; p < pl.three_qkv; p += 1024) outp[p] = 0.0f;
        outp[pl.three_qkv - 1] = 0.0f;
    }
    if (pl.is_dense) {
        bool ok = rt_hstu_run_bwd_dense(st, &pl, off_arr, dO, Q, K, V, rel_bias, B, H, D, max_S, scale, norm_mode,
                                        causal, outp, errcode, errbuf, errsz);
        free(offs_heap);
        if (!ok) {
            rt_free_slot_idx(st, oslot);
            *out_h = 0;
        }
        return ok;
    }

    bool bf16 = pl.is_bf16 != 0;
    const float *bp = rel_bias ? (const float *)rel_bias->host_ptr : NULL;
    float *dQ = outp, *dK = outp + pl.n_qkv, *dV = outp + 2 * pl.n_qkv;
    float *d_rel_bias = rel_bias ? (outp + 3 * pl.n_qkv) : NULL;
    float fscale = (float)scale;

    if (pl.bwd_par && pl.n_live > 0) {
        int64_t live_stack[256], *live_b = live_stack, *live_heap = NULL;
        float *chunk_dbias = NULL;
        bool can_par = true;
        int64_t lbytes = hstu_as_geom(6, pl.n_live, (int64_t)sizeof(int64_t), 0, 0);
        if (lbytes < 0) can_par = false;
        else if (pl.n_live > 256) {
            live_heap = (int64_t *)malloc((size_t)lbytes);
            live_b = live_heap;
            if (!live_b) can_par = false;
        }
        uint64_t dplan[3] = {0};
        if (can_par &&
            hstu_as_dense_bwd_plan((const uint8_t *)off_arr, (B + 1) * 8, B, H, B, H, causal, 1, (uint8_t *)live_b,
                                   lbytes, (uint8_t *)live_b, 0, (uint8_t *)dplan, (int64_t)sizeof(dplan)) != 0)
            can_par = false;
        if (can_par && pl.chunk_dbias_elems > 0) {
            chunk_dbias = (float *)calloc((size_t)pl.chunk_dbias_elems, sizeof(float));
            if (!chunk_dbias) can_par = false;
        }
        if (can_par) {
            RtHstuBwdPoolCtx ctx = {dO->host_ptr,
                                    Q->host_ptr,
                                    K->host_ptr,
                                    V->host_ptr,
                                    bp,
                                    dQ,
                                    dK,
                                    dV,
                                    chunk_dbias,
                                    off_arr,
                                    live_b,
                                    pl.bias_numel,
                                    pl.n_bwd_chunks,
                                    pl.n_live,
                                    H,
                                    D,
                                    max_S,
                                    bias_H,
                                    fscale,
                                    (int)norm_mode,
                                    causal != 0,
                                    bf16,
                                    NULL,
                                    0,
                                    0};
            int ws_n = rt_hstu_pool_nt(&st->pool, (int)pl.max_t);
            ctx.work_scratch = bf16 ? NULL : rt_hstu_scratch_acquire(st, ws_n);
            ctx.work_scratch_n = ctx.work_scratch ? ws_n : 0;
            atomic_init(&ctx.next_bh, 0);
            rt_pool_run(&st->pool, (int)pl.max_t, rt_hstu_bwd_pool_worker, &ctx);
            if (chunk_dbias) {
                for (int64_t ch = 0; ch < pl.n_bwd_chunks; ++ch) {
                    const float *src = chunk_dbias + ch * pl.bias_numel;
                    for (int64_t i = 0; i < pl.bias_numel; ++i) d_rel_bias[i] += src[i];
                }
                free(chunk_dbias);
            }
            free(live_heap);
            free(offs_heap);
            return true;
        }
        free(chunk_dbias);
        free(live_heap);
    }
    RtHstuWorkScratch *ws = bf16 ? NULL : rt_hstu_scratch_acquire(st, 1);
    int64_t blen = bp ? (2 * max_S - 1) : 0;
    for (int64_t b = 0; b < B; ++b) {
        int64_t s0 = off_arr[b], L_b = off_arr[b + 1] - s0;
        if (L_b <= 0) continue;
        float nscale = hstu_norm_scale(L_b, max_S, (int)norm_mode);
        for (int64_t h = 0; h < H; ++h) {
            const float *br = bp ? (bp + ((bias_H == 1) ? 0 : h) * blen) : NULL;
            float *dbr = d_rel_bias ? (d_rel_bias + ((bias_H == 1) ? 0 : h) * blen) : NULL;
            if (bf16) {
                hstu_bwd_bh_bf16(dO->host_ptr, Q->host_ptr, K->host_ptr, V->host_ptr, br, dQ, dK, dV, dbr, s0, L_b, H,
                                 D, h, max_S, fscale, nscale, causal != 0);
            } else {
                hstu_bwd_bh(dO->host_ptr, Q->host_ptr, K->host_ptr, V->host_ptr, br, dQ, dK, dV, dbr, false, 0, s0, L_b,
                            H, D, h, max_S, fscale, nscale, causal != 0, ws);
            }
        }
    }
    free(offs_heap);
    return true;
}

#endif /* ALIEN_ML_RT_HSTU_OPS_H */
