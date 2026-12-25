#ifndef ALIEN_ML_RT_CPU_PR1_OPS_H
#define ALIEN_ML_RT_CPU_PR1_OPS_H

#include <stddef.h>

/* Fused multi-threaded AVX-512/scalar CPU PR #1 ops: thin C + SIMD shell;
 * validation/planning/NF/iSTFT leaves live in ext/ml/kernels/rt_cpu_pr1{_istft}_leaves.aln. */

enum {
    PR1_OK = 0,
    PR1_ERR_PARSE = -1,
    PR1_ERR_DTYPE = -2,
    PR1_ERR_INVALID_ARG = -3,
    PR1_ERR_OOM = -4,
    PR1_CONV1D_DW = 0,
    PR1_CONV1D_SPARSE = 1,
    PR1_CONV1D_DENSE = 2,
    PR1_CONV2D_SPARSE = 0,
    PR1_CONV2D_GEMM_CO = 1,
    PR1_CONV2D_TILED = 2
};

/* Pinned C-ABI layouts matching struct-layout definitions in rt_cpu_pr1{_istft}_leaves.aln. */
typedef struct {
    int64_t r0, r1;
} Pr1Range;
typedef struct {
    int64_t es, out_n, out_el, nt_use, in_bytes;
} Pr1Pad1dPlan;
typedef struct {
    int64_t es, oh, ow, out_el, tot_rows, nt_use, in_bytes;
} Pr1Pad2dPlan;
typedef struct {
    int64_t tot, x_el, nt_use, is_f64;
} Pr1RopePlan;
typedef struct {
    int64_t qel, tot_rows, nt_use, is_f64, spt, total_scratch;
} Pr1SdpaPlan;
typedef struct {
    int64_t lo, hi;
} RtPr1Nf1d;
typedef struct {
    int64_t kh_lo, kh_hi, kw_lo, kw_hi;
} RtPr1Nf2d;
typedef struct {
    int64_t mode, lout, yel, nt_use, o_lo, o_hi, ntiles, need_col, col_stride, scratch_bytes, need_nf, tot_jobs;
} Pr1Conv1dPlan;
typedef struct {
    int64_t mode, hout, wout, sout, KK, yel, nt_use, ntile_s, co_tile, col_stride, total_scratch, need_nf, is_1x1;
} Pr1Conv2dPlan;
typedef struct {
    int64_t b, co0, mc, s0, nc;
} Pr1Conv2dJob;
typedef struct {
    int64_t k2, kk, wel, ph2, pw2, hout, wout, sout, yel, use_col2im, nt_col2im, nt_wflip, wf_bytes, total_scratch;
} Pr1ConvT2dPlan;
typedef struct {
    int64_t n_bins, n_frames, raw_len, trim, eff_len, nt, nt_eff, nt2, k_ov, M;
    int64_t int_lo, int_hi, left_n, right_n, wpad_l, n_seam_frames;
    int64_t hdr_d, fft_per_t, tot_ola_d, seam_d, seam_slot_bytes, total_scratch;
} Pr1IstftPlan;
typedef struct {
    int64_t f0_t[64], f1_t[64], base_t[64], end_t[64];
} Pr1IstftTabs;
typedef struct {
    uint64_t wmax_bits, wmin_pos_bits;
} Pr1IstftWinScan;
typedef struct {
    int64_t fl, fh, tap_lo, tap_hi, mode;
} Pr1IstftNolaSel;
typedef struct {
    int64_t next_chg, ncov, cover0, is_int;
} Pr1IstftSeg;
typedef struct {
    int64_t M, wpad_l, d_n, total_bytes;
} Pr1IstftExtPlan;
typedef struct {
    int64_t ew, band, bc;
} Pr1IstftExtBand;
typedef struct {
    uint64_t fmax_bits, fmin_nz_bits;
    int64_t multi_band;
} Pr1IstftFrameScan;
typedef struct {
    int64_t fe;
    uint64_t lo_cut_bits, s_in_bits;
} Pr1IstftMaskOut;

#define PR1_F(T, f, o) (offsetof(T, f) == (o))
_Static_assert(DT_F32 == 0 && DT_F64 == 1 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 && DT_BOOL == 6 &&
                   DT_F16 == 7 && DT_BF16 == 8 && DT_U8 == 9 && PR1_OK == 0 && PR1_ERR_PARSE == -1 &&
                   PR1_ERR_DTYPE == -2 && PR1_ERR_INVALID_ARG == -3 && PR1_ERR_OOM == -4 && PR1_CONV1D_DW == 0 &&
                   PR1_CONV1D_SPARSE == 1 && PR1_CONV1D_DENSE == 2 && PR1_CONV2D_SPARSE == 0 &&
                   PR1_CONV2D_GEMM_CO == 1 && PR1_CONV2D_TILED == 2,
               "W7C PR1 enum/dtype pin");
_Static_assert(sizeof(Pr1Range) == 16 && PR1_F(Pr1Range, r0, 0) && PR1_F(Pr1Range, r1, 8) &&
                   sizeof(Pr1Pad1dPlan) == 40 && PR1_F(Pr1Pad1dPlan, es, 0) && PR1_F(Pr1Pad1dPlan, out_n, 8) &&
                   PR1_F(Pr1Pad1dPlan, out_el, 16) && PR1_F(Pr1Pad1dPlan, nt_use, 24) &&
                   PR1_F(Pr1Pad1dPlan, in_bytes, 32) && sizeof(Pr1Pad2dPlan) == 56 && PR1_F(Pr1Pad2dPlan, es, 0) &&
                   PR1_F(Pr1Pad2dPlan, oh, 8) && PR1_F(Pr1Pad2dPlan, ow, 16) && PR1_F(Pr1Pad2dPlan, out_el, 24) &&
                   PR1_F(Pr1Pad2dPlan, tot_rows, 32) && PR1_F(Pr1Pad2dPlan, nt_use, 40) &&
                   PR1_F(Pr1Pad2dPlan, in_bytes, 48),
               "W7C Range/Pad ABI pin");
_Static_assert(sizeof(Pr1RopePlan) == 32 && PR1_F(Pr1RopePlan, tot, 0) && PR1_F(Pr1RopePlan, x_el, 8) &&
                   PR1_F(Pr1RopePlan, nt_use, 16) && PR1_F(Pr1RopePlan, is_f64, 24) && sizeof(Pr1SdpaPlan) == 48 &&
                   PR1_F(Pr1SdpaPlan, qel, 0) && PR1_F(Pr1SdpaPlan, tot_rows, 8) && PR1_F(Pr1SdpaPlan, nt_use, 16) &&
                   PR1_F(Pr1SdpaPlan, is_f64, 24) && PR1_F(Pr1SdpaPlan, spt, 32) &&
                   PR1_F(Pr1SdpaPlan, total_scratch, 40) && sizeof(RtPr1Nf1d) == 16 && PR1_F(RtPr1Nf1d, lo, 0) &&
                   PR1_F(RtPr1Nf1d, hi, 8) && sizeof(RtPr1Nf2d) == 32 && PR1_F(RtPr1Nf2d, kh_lo, 0) &&
                   PR1_F(RtPr1Nf2d, kh_hi, 8) && PR1_F(RtPr1Nf2d, kw_lo, 16) && PR1_F(RtPr1Nf2d, kw_hi, 24),
               "W7C Rope/SDPA/NF ABI pin");
_Static_assert(sizeof(Pr1Conv1dPlan) == 96 && PR1_F(Pr1Conv1dPlan, mode, 0) && PR1_F(Pr1Conv1dPlan, lout, 8) &&
                   PR1_F(Pr1Conv1dPlan, yel, 16) && PR1_F(Pr1Conv1dPlan, nt_use, 24) &&
                   PR1_F(Pr1Conv1dPlan, o_lo, 32) && PR1_F(Pr1Conv1dPlan, o_hi, 40) &&
                   PR1_F(Pr1Conv1dPlan, ntiles, 48) && PR1_F(Pr1Conv1dPlan, need_col, 56) &&
                   PR1_F(Pr1Conv1dPlan, col_stride, 64) && PR1_F(Pr1Conv1dPlan, scratch_bytes, 72) &&
                   PR1_F(Pr1Conv1dPlan, need_nf, 80) && PR1_F(Pr1Conv1dPlan, tot_jobs, 88) &&
                   sizeof(Pr1Conv2dPlan) == 104 && PR1_F(Pr1Conv2dPlan, mode, 0) && PR1_F(Pr1Conv2dPlan, hout, 8) &&
                   PR1_F(Pr1Conv2dPlan, wout, 16) && PR1_F(Pr1Conv2dPlan, sout, 24) && PR1_F(Pr1Conv2dPlan, KK, 32) &&
                   PR1_F(Pr1Conv2dPlan, yel, 40) && PR1_F(Pr1Conv2dPlan, nt_use, 48) &&
                   PR1_F(Pr1Conv2dPlan, ntile_s, 56) && PR1_F(Pr1Conv2dPlan, co_tile, 64) &&
                   PR1_F(Pr1Conv2dPlan, col_stride, 72) && PR1_F(Pr1Conv2dPlan, total_scratch, 80) &&
                   PR1_F(Pr1Conv2dPlan, need_nf, 88) && PR1_F(Pr1Conv2dPlan, is_1x1, 96),
               "W7C Conv1d/Conv2d ABI pin");
_Static_assert(sizeof(Pr1Conv2dJob) == 40 && PR1_F(Pr1Conv2dJob, b, 0) && PR1_F(Pr1Conv2dJob, co0, 8) &&
                   PR1_F(Pr1Conv2dJob, mc, 16) && PR1_F(Pr1Conv2dJob, s0, 24) && PR1_F(Pr1Conv2dJob, nc, 32) &&
                   sizeof(Pr1ConvT2dPlan) == 112 && PR1_F(Pr1ConvT2dPlan, k2, 0) && PR1_F(Pr1ConvT2dPlan, kk, 8) &&
                   PR1_F(Pr1ConvT2dPlan, wel, 16) && PR1_F(Pr1ConvT2dPlan, ph2, 24) && PR1_F(Pr1ConvT2dPlan, pw2, 32) &&
                   PR1_F(Pr1ConvT2dPlan, hout, 40) && PR1_F(Pr1ConvT2dPlan, wout, 48) &&
                   PR1_F(Pr1ConvT2dPlan, sout, 56) && PR1_F(Pr1ConvT2dPlan, yel, 64) &&
                   PR1_F(Pr1ConvT2dPlan, use_col2im, 72) && PR1_F(Pr1ConvT2dPlan, nt_col2im, 80) &&
                   PR1_F(Pr1ConvT2dPlan, nt_wflip, 88) && PR1_F(Pr1ConvT2dPlan, wf_bytes, 96) &&
                   PR1_F(Pr1ConvT2dPlan, total_scratch, 104),
               "W7C Conv2dJob/ConvT2d ABI pin");
_Static_assert(sizeof(Pr1IstftPlan) == 176 && PR1_F(Pr1IstftPlan, n_bins, 0) && PR1_F(Pr1IstftPlan, n_frames, 8) &&
                   PR1_F(Pr1IstftPlan, raw_len, 16) && PR1_F(Pr1IstftPlan, trim, 24) &&
                   PR1_F(Pr1IstftPlan, eff_len, 32) && PR1_F(Pr1IstftPlan, nt, 40) && PR1_F(Pr1IstftPlan, nt_eff, 48) &&
                   PR1_F(Pr1IstftPlan, nt2, 56) && PR1_F(Pr1IstftPlan, k_ov, 64) && PR1_F(Pr1IstftPlan, M, 72) &&
                   PR1_F(Pr1IstftPlan, int_lo, 80) && PR1_F(Pr1IstftPlan, int_hi, 88) &&
                   PR1_F(Pr1IstftPlan, left_n, 96) && PR1_F(Pr1IstftPlan, right_n, 104) &&
                   PR1_F(Pr1IstftPlan, wpad_l, 112) && PR1_F(Pr1IstftPlan, n_seam_frames, 120) &&
                   PR1_F(Pr1IstftPlan, hdr_d, 128) && PR1_F(Pr1IstftPlan, fft_per_t, 136) &&
                   PR1_F(Pr1IstftPlan, tot_ola_d, 144) && PR1_F(Pr1IstftPlan, seam_d, 152) &&
                   PR1_F(Pr1IstftPlan, seam_slot_bytes, 160) && PR1_F(Pr1IstftPlan, total_scratch, 168) &&
                   sizeof(Pr1IstftTabs) == 2048 && PR1_F(Pr1IstftTabs, f0_t, 0) && PR1_F(Pr1IstftTabs, f1_t, 512) &&
                   PR1_F(Pr1IstftTabs, base_t, 1024) && PR1_F(Pr1IstftTabs, end_t, 1536),
               "W7C iSTFT Plan/Tabs ABI pin");
_Static_assert(sizeof(Pr1IstftWinScan) == 16 && PR1_F(Pr1IstftWinScan, wmax_bits, 0) &&
                   PR1_F(Pr1IstftWinScan, wmin_pos_bits, 8) && sizeof(Pr1IstftNolaSel) == 40 &&
                   PR1_F(Pr1IstftNolaSel, fl, 0) && PR1_F(Pr1IstftNolaSel, fh, 8) &&
                   PR1_F(Pr1IstftNolaSel, tap_lo, 16) && PR1_F(Pr1IstftNolaSel, tap_hi, 24) &&
                   PR1_F(Pr1IstftNolaSel, mode, 32) && sizeof(Pr1IstftSeg) == 32 && PR1_F(Pr1IstftSeg, next_chg, 0) &&
                   PR1_F(Pr1IstftSeg, ncov, 8) && PR1_F(Pr1IstftSeg, cover0, 16) && PR1_F(Pr1IstftSeg, is_int, 24) &&
                   sizeof(Pr1IstftExtPlan) == 32 && PR1_F(Pr1IstftExtPlan, M, 0) && PR1_F(Pr1IstftExtPlan, wpad_l, 8) &&
                   PR1_F(Pr1IstftExtPlan, d_n, 16) && PR1_F(Pr1IstftExtPlan, total_bytes, 24) &&
                   sizeof(Pr1IstftExtBand) == 24 && PR1_F(Pr1IstftExtBand, ew, 0) && PR1_F(Pr1IstftExtBand, band, 8) &&
                   PR1_F(Pr1IstftExtBand, bc, 16) && sizeof(Pr1IstftFrameScan) == 24 &&
                   PR1_F(Pr1IstftFrameScan, fmax_bits, 0) && PR1_F(Pr1IstftFrameScan, fmin_nz_bits, 8) &&
                   PR1_F(Pr1IstftFrameScan, multi_band, 16) && sizeof(Pr1IstftMaskOut) == 24 &&
                   PR1_F(Pr1IstftMaskOut, fe, 0) && PR1_F(Pr1IstftMaskOut, lo_cut_bits, 8) &&
                   PR1_F(Pr1IstftMaskOut, s_in_bits, 16),
               "W7C iSTFT Aux ABI pin");
#undef PR1_F

#ifdef ALIEN_ML_HAVE_W7C_LEAVES
extern int64_t pr1_as_worker_range(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_pad1d_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_pad2d_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_rope_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                uint8_t *, int64_t);
extern int64_t pr1_as_sdpa_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t,
                                int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_sdpa_causal_nkeys(int64_t, int64_t, int64_t, int64_t);
extern int64_t pr1_as_has_any_nf_f32(const uint8_t *, int64_t, int64_t);
extern int64_t pr1_as_scan_nf_1d(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t pr1_as_scan_nf_2d(const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t pr1_as_conv1d_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                  int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_conv2d_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                  uint8_t *, int64_t);
extern int64_t pr1_as_conv2d_co_bounds(int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_conv2d_job_coords(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                        uint8_t *, int64_t);
extern int64_t pr1_as_conv_t2d_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                                    int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *,
                                 int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_fill_seam_slots(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_scan_win(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_nola_sel(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_pass2_seg(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *,
                                      int64_t);
extern int64_t pr1_as_istft_ext_plan(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_ext_build_max_tabs(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *,
                                               int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_ext_nola_band(int64_t, uint8_t *, int64_t);
extern int64_t pr1_as_istft_ext_scan_frame(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t,
                                           uint8_t *, int64_t);
extern int64_t pr1_as_istft_ext_band_mask(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t,
                                          int64_t, int64_t, uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
#else
#error "ext/ml/rt_cpu_pr1_ops.h requires -DALIEN_ML_HAVE_W7C_LEAVES + rt_cpu_pr1_leaves.o + rt_cpu_pr1_istft_leaves.o"
#endif

static inline bool rt_pr1_parse_i64s(RtCfoCtx *c, int off, int n, int64_t *out, const char *msg) {
    for (int i = 0; i < n; ++i)
        if (!rt_parse_i64(c->toks[off + i], &out[i])) return rt_cfo_fail(c, "ERR_PARSE", msg);
    return true;
}

static inline bool rt_pr1_plan_fail(RtCfoCtx *c, int64_t rc, const char *dt_msg, const char *inv_msg,
                                    const char *oom_msg) {
    if (rc == PR1_ERR_DTYPE) return rt_cfo_fail(c, "ERR_DTYPE", dt_msg);
    if (rc == PR1_ERR_OOM) return rt_cfo_fail(c, "ERR_OOM", oom_msg);
    return rt_cfo_fail(c, "ERR_INVALID_ARG", inv_msg);
}

static inline int rt_pr1_pool_nt_hint(RtPool *p) {
    return p->initialized ? p->nthreads : rt_pool_default_threads(p);
}

static inline void rt_pr1_dispatch(RtPool *p, int nt, RtPoolTaskFn fn, void *arg) {
    if (nt > 1) {
        rt_pool_init(p);
        if (p->nthreads < nt) nt = p->nthreads;
    }
    if (nt > 1) rt_pool_run(p, nt, fn, arg);
    else fn(arg, 0, 1);
}

static inline Pr1Range rt_pr1_range(int64_t tot, int tid, int nt) {
    Pr1Range rg = {0, 0};
    (void)pr1_as_worker_range(tot, tid, nt, (uint8_t *)&rg, (int64_t)sizeof(rg));
    return rg;
}

#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#define RT_PR1_CAN_AVX512 1
#define RT_PR1_AVX512_FN __attribute__((target("avx512f,avx512dq,avx512vl,fma")))
static inline bool rt_pr1_has_avx512(void) {
    return rt_cfo_has_avx512();
}
static inline RT_PR1_AVX512_FN __mmask16 rt_pr1_m16(int64_t rem) {
    return rem >= 16 ? (__mmask16)0xFFFF : (__mmask16)((1u << rem) - 1u);
}
#else
#define RT_PR1_CAN_AVX512 0
static inline bool rt_pr1_has_avx512(void) {
    return false;
}
#endif

static inline RtSlot *rt_cfo_alloc_out(RtCfoCtx *c, RtDtype dt, int64_t n) {
    RtSlot *out = NULL;
    return rt_cfo_alloc(c, dt, n, false, &out) ? out : NULL;
}

/* All convolution planners cap a panel at 64 columns. The portable leaf owns the
 * complete K reduction, including continuation tiles and the final bias. AVX-512
 * still needs masked loads, 24 live accumulators and fused multiply-add. */
extern __attribute__((visibility("hidden"))) int64_t pr1_as_gemm(
    const float *, int64_t, const float *, int64_t, float *, int64_t, const float *, int64_t,
    int64_t, int64_t, int64_t, int64_t);

#if RT_PR1_CAN_AVX512
/* Expand a row operation at compile time. Named accumulators avoid address-taken
 * ZMM arrays and preserve the 6/4/2/1 row tails of the packed kernel. */
#define PR1_ROWS1(F) F(0)
#define PR1_ROWS2(F) PR1_ROWS1(F) F(1)
#define PR1_ROWS4(F) PR1_ROWS2(F) F(2) F(3)
#define PR1_ROWS6(F) PR1_ROWS4(F) F(4) F(5)
/* Only form a vector address if its first lane is in range. The last mask
 * applies to both the first-panel reload and the final write. */
#define PR1_INIT(R) \
    const float *a##R = A + (i + R) * lda; \
    float *c##R = C + (i + R) * ldc; \
    __m512 r##R##0 = first ? zero : _mm512_maskz_loadu_ps(m0, c##R); \
    __m512 r##R##1 = first || nc <= 16 ? zero : _mm512_maskz_loadu_ps(m1, c##R + 16); \
    __m512 r##R##2 = first || nc <= 32 ? zero : _mm512_maskz_loadu_ps(m2, c##R + 32); \
    __m512 r##R##3 = first || nc <= 48 ? zero : _mm512_maskz_loadu_ps(m3, c##R + 48);
#define PR1_FMA(R) \
    __m512 v##R = _mm512_set1_ps(a##R[kk]); \
    r##R##0 = _mm512_fmadd_ps(v##R, b0, r##R##0); \
    if (nc > 16) r##R##1 = _mm512_fmadd_ps(v##R, b1, r##R##1); \
    if (nc > 32) r##R##2 = _mm512_fmadd_ps(v##R, b2, r##R##2); \
    if (nc > 48) r##R##3 = _mm512_fmadd_ps(v##R, b3, r##R##3);
#define PR1_STORE(R) do { \
    if (bias) { \
        __m512 vb = _mm512_set1_ps(bias[i + R]); \
        r##R##0 = _mm512_add_ps(r##R##0, vb); \
        if (nc > 16) r##R##1 = _mm512_add_ps(r##R##1, vb); \
        if (nc > 32) r##R##2 = _mm512_add_ps(r##R##2, vb); \
        if (nc > 48) r##R##3 = _mm512_add_ps(r##R##3, vb); \
    } \
    _mm512_mask_storeu_ps(c##R, m0, r##R##0); \
    if (nc > 16) _mm512_mask_storeu_ps(c##R + 16, m1, r##R##1); \
    if (nc > 32) _mm512_mask_storeu_ps(c##R + 32, m2, r##R##2); \
    if (nc > 48) _mm512_mask_storeu_ps(c##R + 48, m3, r##R##3); \
} while (0);
#define PR1_STEP(ROWS, K) do { \
    const int64_t kk = (K); \
    const float *bp = B + kk * ldb; \
    __m512 b0 = _mm512_loadu_ps(bp), b1 = _mm512_loadu_ps(bp + 16); \
    __m512 b2 = _mm512_loadu_ps(bp + 32), b3 = _mm512_loadu_ps(bp + 48); \
    ROWS(PR1_FMA) \
} while (0)
#define PR1_MASK_PANEL(ROWS, N) \
    for (; i + N <= mc; i += N) { \
        ROWS(PR1_INIT) \
        for (int64_t kk = 0; kk < kc; ++kk) { \
            const float *bp = B + kk * ldb; \
            __m512 b0 = _mm512_maskz_loadu_ps(m0, bp); \
            __m512 b1 = nc > 16 ? _mm512_maskz_loadu_ps(m1, bp + 16) : zero; \
            __m512 b2 = nc > 32 ? _mm512_maskz_loadu_ps(m2, bp + 32) : zero; \
            __m512 b3 = nc > 48 ? _mm512_maskz_loadu_ps(m3, bp + 48) : zero; \
            ROWS(PR1_FMA) \
        } \
        ROWS(PR1_STORE) \
    }

/* Specialize the packed one-pass call with constant stride and no reload. */
static inline __attribute__((always_inline)) RT_PR1_AVX512_FN void
rt_pr1_full_panel(const float *restrict A, int64_t lda, const float *restrict B, int64_t ldb,
                  float *restrict C, int64_t ldc, const float *bias, int64_t mc, int64_t kc, bool first, bool packed) {
    const int nc = 64;
    const __mmask16 m0 = 0xffff, m1 = 0xffff, m2 = 0xffff, m3 = 0xffff;
    const __m512 zero = _mm512_setzero_ps();
    int64_t i = 0;
    for (; i + 6 <= mc; i += 6) {
        PR1_ROWS6(PR1_INIT)
        int64_t k = 0;
        for (; k + 2 <= kc; k += 2) {
            PR1_STEP(PR1_ROWS6, k);
            PR1_STEP(PR1_ROWS6, k + 1);
        }
        for (; k < kc; ++k) PR1_STEP(PR1_ROWS6, k);
        PR1_ROWS6(PR1_STORE)
    }
    if (packed) { PR1_MASK_PANEL(PR1_ROWS4, 4) }
    PR1_MASK_PANEL(PR1_ROWS2, 2)
    PR1_MASK_PANEL(PR1_ROWS1, 1)
}
#undef PR1_STEP

static inline __attribute__((always_inline)) RT_PR1_AVX512_FN void
rt_pr1_masked(const float *restrict A, int64_t lda, const float *restrict B, int64_t ldb, float *restrict C,
              int64_t ldc, const float *bias, int64_t mc, int nc, int64_t kc, bool first, __mmask16 last) {
    const __m512 zero = _mm512_setzero_ps();
    const __mmask16 m0 = nc == 16 ? last : 0xffff, m1 = nc == 32 ? last : 0xffff;
    const __mmask16 m2 = nc == 48 ? last : 0xffff, m3 = last;
    int64_t i = 0;
    PR1_MASK_PANEL(PR1_ROWS6, 6)
    PR1_MASK_PANEL(PR1_ROWS1, 1)
}
#undef PR1_MASK_PANEL
#undef PR1_INIT
#undef PR1_STORE
#undef PR1_FMA
#undef PR1_ROWS6
#undef PR1_ROWS4
#undef PR1_ROWS2
#undef PR1_ROWS1

/* Resolve the vector count outside the inner loop, not once per K step. */
static __attribute__((noinline)) RT_PR1_AVX512_FN void
rt_pr1_panel_avx512(const float *restrict A, int64_t lda, const float *restrict B, int64_t ldb, float *restrict C,
                    int64_t ldc, const float *bias, int64_t mc, int64_t nc, int64_t kc, bool first) {
    if (nc == 64) {
        if (first && ldb == 64 && !((uintptr_t)B & 63u))
            rt_pr1_full_panel(A, lda, __builtin_assume_aligned(B, 64), 64, C, ldc, bias, mc, kc, true, true);
        else rt_pr1_full_panel(A, lda, B, ldb, C, ldc, bias, mc, kc, first, false);
        return;
    }
    __mmask16 last = rt_pr1_m16(1 + ((nc - 1) & 15));
    if (nc <= 16) rt_pr1_masked(A, lda, B, ldb, C, ldc, bias, mc, 16, kc, first, last);
    else if (nc <= 32) rt_pr1_masked(A, lda, B, ldb, C, ldc, bias, mc, 32, kc, first, last);
    else if (nc <= 48) rt_pr1_masked(A, lda, B, ldb, C, ldc, bias, mc, 48, kc, first, last);
    else rt_pr1_masked(A, lda, B, ldb, C, ldc, bias, mc, 64, kc, first, last);
}
#endif

static inline void rt_pr1_gemm_kc_step_f32(const float *A, int64_t lda, const float *B, int64_t ldb, float *C,
                                           int64_t ldc, const float *bias, int64_t co0, int64_t mc, int64_t nc,
                                           int64_t kc, bool first, bool last) {
    const float *bv = last && bias ? bias + co0 : NULL;
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512()) {
        rt_pr1_panel_avx512(A, lda, B, ldb, C, ldc, bv, mc, nc, kc, first);
        return;
    }
#endif
    (void)pr1_as_gemm(A, lda, B, ldb, C, ldc, bv, bv != NULL, mc, nc, kc, first);
}

/* ---- 1. CPU_PAD_1D ------------------------------------------------------- */
typedef struct {
    const uint8_t *src;
    uint8_t *dst;
    const int64_t *v;
    Pr1Pad1dPlan pl;
} RtPr1Pad1dArgs;

static inline void rt_pr1_pad1d_row(const uint8_t *sr, uint8_t *dr, int64_t n, int64_t pad_l, int64_t pad_r, size_t es,
                                    bool reflect) {
    if (!reflect) {
        if (pad_l > 0) memset(dr, 0, (size_t)pad_l * es);
        if (n > 0) memcpy(dr + (size_t)pad_l * es, sr, (size_t)n * es);
        if (pad_r > 0) memset(dr + (size_t)(pad_l + n) * es, 0, (size_t)pad_r * es);
    } else if (es == 4u) {
        const float *sf = (const float *)(const void *)sr;
        float *df = (float *)(void *)dr;
        for (int64_t i = 0; i < pad_l; ++i) df[i] = sf[pad_l - i];
        if (n > 0) memcpy(df + pad_l, sf, (size_t)n * sizeof(float));
        for (int64_t i = 0; i < pad_r; ++i) df[pad_l + n + i] = sf[n - 2 - i];
    } else if (es == 8u) {
        const double *sd = (const double *)(const void *)sr;
        double *dd = (double *)(void *)dr;
        for (int64_t i = 0; i < pad_l; ++i) dd[i] = sd[pad_l - i];
        if (n > 0) memcpy(dd + pad_l, sd, (size_t)n * sizeof(double));
        for (int64_t i = 0; i < pad_r; ++i) dd[pad_l + n + i] = sd[n - 2 - i];
    } else {
        for (int64_t i = 0; i < pad_l; ++i) memcpy(dr + (size_t)i * es, sr + (size_t)(pad_l - i) * es, es);
        if (n > 0) memcpy(dr + (size_t)pad_l * es, sr, (size_t)n * es);
        for (int64_t i = 0; i < pad_r; ++i)
            memcpy(dr + (size_t)(pad_l + n + i) * es, sr + (size_t)(n - 2 - i) * es, es);
    }
}

static void rt_pr1_pad1d_worker(void *arg, int tid, int nt) {
    const RtPr1Pad1dArgs *a = (const RtPr1Pad1dArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->v[0], tid, nt);
    size_t es = (size_t)a->pl.es, in_rb = (size_t)a->v[1] * es, out_rb = (size_t)a->pl.out_n * es;
    for (int64_t r = rg.r0; r < rg.r1; ++r)
        rt_pr1_pad1d_row(a->src ? a->src + (size_t)r * in_rb : NULL, a->dst + (size_t)r * out_rb, a->v[1], a->v[2],
                         a->v[3], es, a->v[4] != 0);
}

static bool rt_cfo_pad_1d(RtCfoCtx *c) {
    if (c->ntoks != 7) return rt_cfo_fail(c, "ERR_PARSE", "CPU_PAD_1D expects x outer n pad_l pad_r is_reflect");
    RtSlot *x = NULL;
    int64_t v[5];
    if (!rt_cfo_ref(c, 1, &x) || !rt_pr1_parse_i64s(c, 2, 5, v, "bad CPU_PAD_1D args")) return false;
    Pr1Pad1dPlan pl = {0};
    if (pr1_as_pad1d_plan((const uint8_t *)v, 40, (int64_t)x->dtype, x->numel, rt_pr1_pool_nt_hint(&c->st->pool),
                          (uint8_t *)&pl, (int64_t)sizeof(pl)) != PR1_OK)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_PAD_1D geometry");
    RtSlot *out = rt_cfo_alloc_out(c, x->dtype, pl.out_el);
    if (!out) return false;
    if (pl.out_el == 0) return true;
    RtPr1Pad1dArgs a = {(const uint8_t *)x->host_ptr, (uint8_t *)out->host_ptr, v, pl};
    rt_pr1_dispatch(&c->st->pool, (int)pl.nt_use, rt_pr1_pad1d_worker, &a);
    return true;
}

/* ---- 2. CPU_PAD_2D ------------------------------------------------------- */
typedef struct {
    const uint8_t *src;
    uint8_t *dst;
    const int64_t *v;
    Pr1Pad2dPlan pl;
} RtPr1Pad2dArgs;

static void rt_pr1_pad2d_worker(void *arg, int tid, int nt) {
    const RtPr1Pad2dArgs *a = (const RtPr1Pad2dArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->pl.tot_rows, tid, nt);
    int64_t h = a->v[1], w = a->v[2], ph = a->v[3], pw = a->v[4], oh = a->pl.oh;
    bool refl = a->v[5] != 0;
    size_t es = (size_t)a->pl.es, in_rb = (size_t)w * es, out_rb = (size_t)a->pl.ow * es;
    size_t in_plane = (size_t)h * in_rb;
    int64_t o = rg.r0 / oh, ohi = rg.r0 - o * oh;
    for (int64_t row = rg.r0; row < rg.r1; ++row) {
        uint8_t *dr = a->dst + (size_t)row * out_rb;
        int64_t sh = ohi - ph;
        if (!refl && (sh < 0 || sh >= h)) {
            memset(dr, 0, out_rb);
        } else {
            if (refl) {
                if (sh < 0) sh = -sh;
                else if (sh >= h) sh = 2 * h - 2 - sh;
            }
            const uint8_t *sr = a->src ? a->src + (size_t)o * in_plane + (size_t)sh * in_rb : NULL;
            rt_pr1_pad1d_row(sr, dr, w, pw, pw, es, refl);
        }
        if (++ohi == oh) {
            ohi = 0;
            ++o;
        }
    }
}

static bool rt_cfo_pad_2d(RtCfoCtx *c) {
    if (c->ntoks != 8) return rt_cfo_fail(c, "ERR_PARSE", "CPU_PAD_2D expects x outer h w pad_h pad_w is_reflect");
    RtSlot *x = NULL;
    int64_t v[6];
    if (!rt_cfo_ref(c, 1, &x) || !rt_pr1_parse_i64s(c, 2, 6, v, "bad CPU_PAD_2D args")) return false;
    Pr1Pad2dPlan pl = {0};
    if (pr1_as_pad2d_plan((const uint8_t *)v, 48, (int64_t)x->dtype, x->numel, rt_pr1_pool_nt_hint(&c->st->pool),
                          (uint8_t *)&pl, (int64_t)sizeof(pl)) != PR1_OK)
        return rt_cfo_fail(c, "ERR_INVALID_ARG", "invalid CPU_PAD_2D geometry");
    RtSlot *out = rt_cfo_alloc_out(c, x->dtype, pl.out_el);
    if (!out) return false;
    if (pl.out_el == 0) return true;
    RtPr1Pad2dArgs a = {(const uint8_t *)x->host_ptr, (uint8_t *)out->host_ptr, v, pl};
    rt_pr1_dispatch(&c->st->pool, (int)pl.nt_use, rt_pr1_pad2d_worker, &a);
    return true;
}

/* ---- 3. CPU_ROPE_INTERLEAVED --------------------------------------------- */
typedef struct {
    const void *x, *cs, *sn;
    void *out;
    int64_t outer, seq, half_d, cos_outer_stride;
    bool is_f64;
} RtPr1RopeArgs;

#if RT_PR1_CAN_AVX512
static RT_PR1_AVX512_FN void rt_pr1_rope_f32_avx512(const RtPr1RopeArgs *a, int64_t r0, int64_t r1) {
    int64_t hd = a->half_d, d = 2 * hd;
    const float *xp = (const float *)a->x;
    const float *cp = (const float *)a->cs;
    const float *sp = (const float *)a->sn;
    float *op = (float *)a->out;
    const __m512i idx_ev = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
    const __m512i idx_od = _mm512_setr_epi32(1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31);
    const __m512i idx_lo = _mm512_setr_epi32(0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23);
    const __m512i idx_hi = _mm512_setr_epi32(8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31);
    for (int64_t r = r0; r < r1; ++r) {
        int64_t o = r / a->seq, s = r - o * a->seq;
        const float *xr = xp + r * d;
        float *orow = op + r * d;
        const float *cr = cp + o * a->cos_outer_stride + s * hd;
        const float *sr = sp + o * a->cos_outer_stride + s * hd;
        int64_t j = 0;
        for (; j + 16 <= hd; j += 16) {
            __m512 v0 = _mm512_loadu_ps(xr + 2 * j);
            __m512 v1 = _mm512_loadu_ps(xr + 2 * j + 16);
            __m512 ev = _mm512_permutex2var_ps(v0, idx_ev, v1);
            __m512 od = _mm512_permutex2var_ps(v0, idx_od, v1);
            __m512 vc = _mm512_loadu_ps(cr + j);
            __m512 vs = _mm512_loadu_ps(sr + j);
            __m512 oe = _mm512_sub_ps(_mm512_mul_ps(ev, vc), _mm512_mul_ps(od, vs));
            __m512 oo = _mm512_add_ps(_mm512_mul_ps(ev, vs), _mm512_mul_ps(od, vc));
            _mm512_storeu_ps(orow + 2 * j, _mm512_permutex2var_ps(oe, idx_lo, oo));
            _mm512_storeu_ps(orow + 2 * j + 16, _mm512_permutex2var_ps(oe, idx_hi, oo));
        }
        for (; j < hd; ++j) {
            float ev = xr[2 * j], od = xr[2 * j + 1], cv = cr[j], sv = sr[j];
            orow[2 * j] = ev * cv - od * sv;
            orow[2 * j + 1] = ev * sv + od * cv;
        }
    }
}
#endif

static void rt_pr1_rope_worker(void *arg, int tid, int nt) {
    const RtPr1RopeArgs *a = (const RtPr1RopeArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->outer * a->seq, tid, nt);
    int64_t r0 = rg.r0, r1 = rg.r1;
    int64_t hd = a->half_d, d = 2 * hd;
    if (!a->is_f64) {
#if RT_PR1_CAN_AVX512
        if (rt_pr1_has_avx512() && hd >= 16) {
            rt_pr1_rope_f32_avx512(a, r0, r1);
            return;
        }
#endif
        const float *xp = (const float *)a->x;
        const float *cp = (const float *)a->cs;
        const float *sp = (const float *)a->sn;
        float *op = (float *)a->out;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t o = r / a->seq, s = r - o * a->seq;
            const float *xr = xp + r * d;
            float *orow = op + r * d;
            const float *cr = cp + o * a->cos_outer_stride + s * hd;
            const float *sr = sp + o * a->cos_outer_stride + s * hd;
            for (int64_t j = 0; j < hd; ++j) {
                float ev = xr[2 * j], od = xr[2 * j + 1], cv = cr[j], sv = sr[j];
                orow[2 * j] = ev * cv - od * sv;
                orow[2 * j + 1] = ev * sv + od * cv;
            }
        }
    } else {
        const double *xp = (const double *)a->x;
        const double *cp = (const double *)a->cs;
        const double *sp = (const double *)a->sn;
        double *op = (double *)a->out;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t o = r / a->seq, s = r - o * a->seq;
            const double *xr = xp + r * d;
            double *orow = op + r * d;
            const double *cr = cp + o * a->cos_outer_stride + s * hd;
            const double *sr = sp + o * a->cos_outer_stride + s * hd;
            for (int64_t j = 0; j < hd; ++j) {
                double ev = xr[2 * j], od = xr[2 * j + 1], cv = cr[j], sv = sr[j];
                orow[2 * j] = ev * cv - od * sv;
                orow[2 * j + 1] = ev * sv + od * cv;
            }
        }
    }
}

static bool rt_cfo_rope_interleaved(RtCfoCtx *c) {
    if (c->ntoks != 8)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_ROPE_INTERLEAVED expects x cos sin outer seq half_d cos_outer_stride");
    RtSlot *x = NULL, *cs = NULL, *sn = NULL;
    int64_t v[4];
    if (!rt_cfo_ref(c, 1, &x) || !rt_cfo_ref(c, 2, &cs) || !rt_cfo_ref(c, 3, &sn) ||
        !rt_pr1_parse_i64s(c, 4, 4, v, "bad CPU_ROPE_INTERLEAVED args"))
        return false;
    Pr1RopePlan pl = {0};
    int64_t rc =
        pr1_as_rope_plan((const uint8_t *)v, 32, (int64_t)x->dtype, (int64_t)cs->dtype, (int64_t)sn->dtype, x->numel,
                         cs->numel, sn->numel, rt_pr1_pool_nt_hint(&c->st->pool), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != PR1_OK)
        return rt_pr1_plan_fail(c, rc, "CPU_ROPE_INTERLEAVED requires matching f32/f64 slots",
                                "invalid CPU_ROPE_INTERLEAVED geometry", "CPU_ROPE_INTERLEAVED OOM");
    RtSlot *out = rt_cfo_alloc_out(c, x->dtype, pl.x_el);
    if (!out) return false;
    if (pl.x_el == 0) return true;
    RtPr1RopeArgs a = {x->host_ptr, cs->host_ptr, sn->host_ptr, out->host_ptr, v[0], v[1], v[2], v[3], pl.is_f64 != 0};
    rt_pr1_dispatch(&c->st->pool, (int)pl.nt_use, rt_pr1_rope_worker, &a);
    return true;
}

/* ---- 4. CPU_SDPA_BIAS_FWD ------------------------------------------------ */
typedef struct {
    const void *Q, *K, *V, *B;
    void *O;
    int64_t BH, Sq, Sk, D;
    int64_t b_bh_st, b_sq_st, b_sk_st;
    bool causal, is_f64;
    double scale;
    void *scratch;
    size_t spt;
} RtPr1SdpaBiasArgs;

static inline double rt_pr1_sdpa_bias_probs_f32(const RtPr1SdpaBiasArgs *a, const float *q, const float *K,
                                                const float *brow, int64_t jn, float *p, bool *all_ninf) {
    int64_t D = a->D, bsk = a->b_sk_st;
    float sc = (float)a->scale;
    *all_ninf = false;
    for (int64_t j = 0; j < jn; ++j) p[j] = rt_cfo_fdot_f32(q, K + j * D, D) * sc + brow[j * bsk];
    bool nn = false;
    float m = rt_cfo_rowmax_f32(p, jn, &nn);
    if (nn) return (double)NAN;
    if (m == -INFINITY) {
        *all_ninf = true;
        return 0.0;
    }
    if (isinf(m)) return (double)NAN;
    double inv = 1.0 / rt_cfo_exp_sub_f32(p, p, jn, m);
    rt_cfo_scale_f32(p, (float)inv, jn);
    return inv;
}

static void rt_pr1_sdpa_bias_worker(void *arg, int tid, int nt) {
    const RtPr1SdpaBiasArgs *a = (const RtPr1SdpaBiasArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->BH * a->Sq, tid, nt);
    int64_t r0 = rg.r0, r1 = rg.r1;
    int64_t Sq = a->Sq, Sk = a->Sk, D = a->D;
    char *tb = (char *)a->scratch + (size_t)tid * a->spt;
    if (!a->is_f64) {
        const float *Qp = (const float *)a->Q, *Kp = (const float *)a->K;
        const float *Vp = (const float *)a->V, *Bp = (const float *)a->B;
        float *Op = (float *)a->O;
#if RT_PR1_CAN_AVX512
        if (rt_pr1_has_avx512() && Sk >= 64 && D <= 128 && Sk <= 4096) {
            int64_t npan = (Sk + 63) >> 6;
            size_t pb_floats = (size_t)(6 * npan * 64);
            float *pb = (float *)(void *)tb;
            float *kp_buf = pb + pb_floats;
            int64_t r = r0;
            while (r < r1) {
                int64_t bh = r / Sq, i0 = r - bh * Sq;
                int64_t i1 = Sq;
                if (bh * Sq + i1 > r1) i1 = r1 - bh * Sq;
                const float *Q = Qp + bh * Sq * D, *K = Kp + bh * Sk * D;
                const float *V = Vp + bh * Sk * D, *Bh = Bp + bh * a->b_bh_st;
                float *O = Op + bh * Sq * D;
                int64_t nkeys = pr1_as_sdpa_causal_nkeys(a->causal ? 1 : 0, i1, Sq, Sk);
                if (nkeys == 0) {
                    memset(O + i0 * D, 0, (size_t)((i1 - i0) * D) * sizeof(float));
                } else {
                    rt_cfo_pack_k64_f32(K, nkeys, D, kp_buf);
                    rt_cfo_sdpa_6x64_rows_f32(Q, kp_buf, V, Bh, a->b_sq_st, a->b_sk_st, O, Sq, Sk, D, a->causal,
                                              (float)a->scale, i0, i1, pb);
                }
                r = bh * Sq + i1;
            }
            return;
        }
#endif
        float *p = (float *)tb;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r - bh * Sq;
            int64_t jn = pr1_as_sdpa_causal_nkeys(a->causal ? 1 : 0, i + 1, Sq, Sk);
            float *o = Op + r * D;
            if (jn == 0) {
                memset(o, 0, (size_t)D * sizeof(float));
                continue;
            }
            const float *K = Kp + bh * Sk * D, *V = Vp + bh * Sk * D;
            const float *brow = Bp + bh * a->b_bh_st + i * a->b_sq_st;
            bool all_ninf = false;
            double inv = rt_pr1_sdpa_bias_probs_f32(a, Qp + r * D, K, brow, jn, p, &all_ninf);
            if (all_ninf) {
                memset(o, 0, (size_t)D * sizeof(float));
                continue;
            }
            if (isnan(inv)) {
                for (int64_t d = 0; d < D; ++d) o[d] = (float)NAN;
                continue;
            }
            memset(o, 0, (size_t)D * sizeof(float));
            for (int64_t j = 0; j < jn; ++j) rt_cfo_axpy_f32(o, p[j], V + j * D, D);
            for (int64_t d = 0; d < D; ++d)
                if (!isfinite(o[d])) o[d] = (float)rt_cfo_sdpa_fix_col(V, true, p, jn, D, d, (double)o[d]);
        }
    } else {
        const double *Qp = (const double *)a->Q, *Kp = (const double *)a->K;
        const double *Vp = (const double *)a->V, *Bp = (const double *)a->B;
        double *Op = (double *)a->O;
        double *p = (double *)tb;
        for (int64_t r = r0; r < r1; ++r) {
            int64_t bh = r / Sq, i = r - bh * Sq;
            int64_t jn = pr1_as_sdpa_causal_nkeys(a->causal ? 1 : 0, i + 1, Sq, Sk);
            if (jn == 0) {
                memset(Op + r * D, 0, (size_t)D * sizeof(double));
                continue;
            }
            const double *q = Qp + r * D, *K = Kp + bh * Sk * D, *V = Vp + bh * Sk * D;
            const double *brow = Bp + bh * a->b_bh_st + i * a->b_sq_st;
            double m = -INFINITY;
            bool nn = false;
            for (int64_t j = 0; j < jn; ++j) {
                double s = 0.0;
                const double *kr = K + j * D;
                for (int64_t d = 0; d < D; ++d) s += q[d] * kr[d];
                double v = s * a->scale + brow[j * a->b_sk_st];
                p[j] = v;
                if (isnan(v)) nn = true;
                else if (v > m) m = v;
            }
            double *o = Op + r * D;
            if (nn || (isinf(m) && m > 0.0)) {
                for (int64_t d = 0; d < D; ++d) o[d] = NAN;
                continue;
            }
            if (m == -INFINITY) {
                memset(o, 0, (size_t)D * sizeof(double));
                continue;
            }
            double sum = 0.0;
            for (int64_t j = 0; j < jn; ++j) {
                p[j] = exp(p[j] - m);
                sum += p[j];
            }
            double inv = 1.0 / sum;
            for (int64_t j = 0; j < jn; ++j) p[j] *= inv;
            memset(o, 0, (size_t)D * sizeof(double));
            for (int64_t j = 0; j < jn; ++j) {
                double pj = p[j];
                const double *vr = V + j * D;
                for (int64_t d = 0; d < D; ++d) o[d] += pj * vr[d];
            }
            for (int64_t d = 0; d < D; ++d)
                if (!isfinite(o[d])) o[d] = rt_cfo_sdpa_fix_col(V, false, p, jn, D, d, o[d]);
        }
    }
}

static inline int rt_pr1_fp_daz_active(void) {
#if (defined(__x86_64__) || defined(__i386__)) && (defined(__GNUC__) || defined(__clang__))
    unsigned int mxcsr = 0;
    __asm__ volatile("stmxcsr %0" : "=m"(mxcsr));
    return (int)((mxcsr >> 6) & 1u);
#elif defined(__aarch64__) && (defined(__GNUC__) || defined(__clang__))
    uint64_t fpcr = 0;
    __asm__ volatile("mrs %0, fpcr" : "=r"(fpcr));
    return (int)((fpcr & 1ull) || (!(fpcr & 2ull) && (fpcr & (1ull << 24))));
#else
    return 0;
#endif
}

static bool rt_cfo_sdpa_bias_fwd(RtCfoCtx *c) {
    if (c->ntoks != 14)
        return rt_cfo_fail(c, "ERR_PARSE",
                           "CPU_SDPA_BIAS_FWD expects q k v bias BH Sq Sk D causal scale b_bh_st b_sq_st b_sk_st");
    RtSlot *qs = NULL, *ks = NULL, *vs = NULL, *bs = NULL;
    int64_t v0[5], v1[3];
    double sc = 0.0;
    if (!rt_cfo_ref(c, 1, &qs) || !rt_cfo_ref(c, 2, &ks) || !rt_cfo_ref(c, 3, &vs) || !rt_cfo_ref(c, 4, &bs) ||
        !rt_pr1_parse_i64s(c, 5, 5, v0, "bad CPU_SDPA_BIAS_FWD args") ||
        !rt_pr1_parse_i64s(c, 11, 3, v1, "bad CPU_SDPA_BIAS_FWD args") || !rt_cfo_f64(c, 10, &sc))
        return false;
    uint64_t sc_bits = 0;
    memcpy(&sc_bits, &sc, sizeof(sc_bits));
    int64_t dts =
        (int64_t)qs->dtype | ((int64_t)ks->dtype << 8) | ((int64_t)vs->dtype << 16) | ((int64_t)bs->dtype << 24);
    int64_t avx = ((RT_PR1_CAN_AVX512 && rt_pr1_has_avx512()) ? 1 : 0) | ((int64_t)rt_pr1_fp_daz_active() << 1);
    int64_t avx_nt = (avx << 32) | ((uint64_t)(uint32_t)rt_pr1_pool_nt_hint(&c->st->pool));
    Pr1SdpaPlan pl = {0};
    int64_t rc = pr1_as_sdpa_plan((const uint8_t *)v0, 40, (const uint8_t *)v1, 24, dts, qs->numel, ks->numel,
                                  vs->numel, bs->numel, (int64_t)sc_bits, avx_nt, (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != PR1_OK)
        return rt_pr1_plan_fail(c, rc, "CPU_SDPA_BIAS_FWD requires matching f32/f64 slots",
                                "invalid CPU_SDPA_BIAS_FWD geometry", "CPU_SDPA_BIAS_FWD scratch OOM");
    RtSlot *out = rt_cfo_alloc_out(c, qs->dtype, pl.qel);
    if (!out) return false;
    int nt = (int)pl.nt_use;
    if (nt > 1) {
        rt_pool_init(&c->st->pool);
        if (c->st->pool.nthreads < nt) {
            avx_nt = (avx << 32) | ((uint64_t)(uint32_t)c->st->pool.nthreads);
            (void)pr1_as_sdpa_plan((const uint8_t *)v0, 40, (const uint8_t *)v1, 24, dts, qs->numel, ks->numel,
                                   vs->numel, bs->numel, (int64_t)sc_bits, avx_nt, (uint8_t *)&pl, (int64_t)sizeof(pl));
            nt = (int)pl.nt_use;
        }
    }
    void *scr = rt_qd_scratch(c->st, (size_t)pl.total_scratch);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_SDPA_BIAS_FWD scratch OOM");
    RtPr1SdpaBiasArgs a = {qs->host_ptr, ks->host_ptr,   vs->host_ptr, bs->host_ptr, out->host_ptr, v0[0],
                           v0[1],        v0[2],          v0[3],        v1[0],        v1[1],         v1[2],
                           v0[4] != 0,   pl.is_f64 != 0, sc,           scr,          (size_t)pl.spt};
    if (nt > 1) rt_pool_run(&c->st->pool, nt, rt_pr1_sdpa_bias_worker, &a);
    else rt_pr1_sdpa_bias_worker(&a, 0, 1);
    rt_qd_scratch_trim(c->st);
    return true;
}

/* ---- 5. CPU_CONV1D_FWD (Depthwise AVX-512 + Dense Tiled im2col+SGEMM) ---- */
/* Fast IEEE-754 exponent check for non-finite f32 values (Inf/NaN), trap-free on sNaN. */
#if RT_PR1_CAN_AVX512
static RT_PR1_AVX512_FN bool rt_pr1_has_any_nf_f32_avx512(const float *w, int64_t n) {
    const __m512i vexp = _mm512_set1_epi32(0x7f800000);
    int64_t i = 0;
    for (; i + 64 <= n; i += 64) {
        __m512i v0 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i)), vexp);
        __m512i v1 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i + 16)), vexp);
        __m512i v2 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i + 32)), vexp);
        __m512i v3 = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i + 48)), vexp);
        __mmask16 m = (__mmask16)(_mm512_cmpeq_epi32_mask(v0, vexp) | _mm512_cmpeq_epi32_mask(v1, vexp) |
                                  _mm512_cmpeq_epi32_mask(v2, vexp) | _mm512_cmpeq_epi32_mask(v3, vexp));
        if (__builtin_expect(m != 0, 0)) return true;
    }
    for (; i + 16 <= n; i += 16) {
        __m512i v = _mm512_and_si512(_mm512_loadu_si512((const void *)(w + i)), vexp);
        if (__builtin_expect(_mm512_cmpeq_epi32_mask(v, vexp) != 0, 0)) return true;
    }
    return i < n && pr1_as_has_any_nf_f32((const uint8_t *)(w + i), (n - i) * 4, n - i) != 0;
}
#endif

static bool rt_pr1_has_any_nf_f32(const float *w, int64_t n) {
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512() && n >= 16) return rt_pr1_has_any_nf_f32_avx512(w, n);
#endif
    return pr1_as_has_any_nf_f32((const uint8_t *)w, n * 4, n) != 0;
}

static bool rt_pr1_scan_nf_1d(const float *w, int64_t Cout, int64_t inner_cin, int64_t K, RtPr1Nf1d **out_bounds) {
    *out_bounds = NULL;
    int64_t total = Cout * inner_cin * K;
    if (__builtin_expect(!rt_pr1_has_any_nf_f32(w, total), 1)) return true;
    if ((size_t)Cout > SIZE_MAX / sizeof(RtPr1Nf1d)) return false;
    RtPr1Nf1d *b = (RtPr1Nf1d *)malloc((size_t)Cout * sizeof(RtPr1Nf1d));
    if (!b) return false;
    (void)pr1_as_scan_nf_1d((const uint8_t *)w, total * 4, (uint8_t *)b, Cout * (int64_t)sizeof(RtPr1Nf1d), Cout,
                            inner_cin, K);
    *out_bounds = b;
    return true;
}

static bool rt_pr1_scan_nf_2d(const float *w, int64_t Cout, int64_t Cin, int64_t Kh, int64_t Kw,
                              RtPr1Nf2d **out_bounds) {
    *out_bounds = NULL;
    int64_t total = Cout * Cin * Kh * Kw;
    if (__builtin_expect(!rt_pr1_has_any_nf_f32(w, total), 1)) return true;
    if ((size_t)Cout > SIZE_MAX / sizeof(RtPr1Nf2d)) return false;
    RtPr1Nf2d *b = (RtPr1Nf2d *)malloc((size_t)Cout * sizeof(RtPr1Nf2d));
    if (!b) return false;
    (void)pr1_as_scan_nf_2d((const uint8_t *)w, total * 4, (uint8_t *)b, Cout * (int64_t)sizeof(RtPr1Nf2d), Cout, Cin,
                            Kh, Kw);
    *out_bounds = b;
    return true;
}

typedef struct {
    const float *x, *w, *bias;
    float *y;
    int64_t B, Cin, Lin, K, Lout, stride, pad, o_lo, o_hi;
    const RtPr1Nf1d *nf_bounds;
} RtPr1Conv1dArgs;

#if RT_PR1_CAN_AVX512
static RT_PR1_AVX512_FN int64_t rt_pr1_conv1d_dw_interior_avx512(const float *xr, const float *wr, float *yr, int64_t K,
                                                                 int64_t pad, float bv, int64_t o_lo, int64_t o_hi) {
    __m512 vb = _mm512_set1_ps(bv);
    int64_t o = o_lo;
    for (; o + 16 <= o_hi; o += 16) {
        const float *xb = xr + (o - pad);
        __m512 acc = _mm512_mul_ps(_mm512_loadu_ps(xb), _mm512_set1_ps(wr[0]));
        for (int64_t k = 1; k < K; ++k) acc = _mm512_fmadd_ps(_mm512_loadu_ps(xb + k), _mm512_set1_ps(wr[k]), acc);
        _mm512_storeu_ps(yr + o, _mm512_add_ps(acc, vb));
    }
    return o;
}

/* Reuse spatial indices across every non-overlapping patch row and channel. */
static RT_PR1_AVX512_FN void rt_pr1_patch(const int64_t *v, const float *x, float *col, int64_t wo,
                                          int64_t s0, int64_t nc, int64_t k0, int64_t kc) {
    int32_t offsets[64] = {0};
    for (int j = 0; j < nc; ++j)
        offsets[j] = (int32_t)(((s0 + j) / wo) * v[7] * v[3] + ((s0 + j) % wo) * v[8]);
    int64_t area = v[5] * v[6], ci = k0 / area, r = k0 % area / v[6], c = k0 % v[6];
    /* Each butterfly swaps the low row/column bits into the other high bit.
     * Four rounds transpose a 16x16 patch. Mask only the final stores. */
    if (v[6] == 16 && !c && kc % 16 == 0) {
        const __m512i even = _mm512_setr_epi32(0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30);
        for (int64_t i = 0; i < kc; i += 16, col += 16 * nc) {
            const float *row = x + (ci * v[2] + r) * v[3];
            for (int j = 0; j < nc; j += 16) {
                __m512 t[2][16];
                for (int q = 0; q < 16; ++q) t[0][q] = _mm512_loadu_ps(row + offsets[j + q]);
#pragma GCC unroll 4
                for (int p = 0; p < 4; ++p)
#pragma GCC unroll 8
                    for (int q = 0; q < 8; ++q) {
                        __m512 a = t[p & 1][2 * q], b = t[p & 1][2 * q + 1];
                        t[!(p & 1)][q] = _mm512_permutex2var_ps(a, even, b);
                        t[!(p & 1)][q + 8] = _mm512_permutex2var_ps(a, _mm512_add_epi32(even, _mm512_set1_epi32(1)), b);
                    }
                for (int q = 0; q < 16; ++q) _mm512_mask_storeu_ps(col + q * nc + j, rt_pr1_m16(nc - j), t[0][q]);
            }
            if (++r == v[5]) { r = 0; ++ci; }
        }
        return;
    }
    for (int64_t i = 0; i < kc; ++i, col += nc) {
        const float *row = x + (ci * v[2] + r) * v[3] + c;
        for (int j = 0; j < nc; j += 16) {
            __m512 z = _mm512_i32gather_ps(_mm512_loadu_si512(offsets + j), row, 4);
            _mm512_mask_storeu_ps(col + j, rt_pr1_m16(nc - j), z);
        }
        if (++c == v[6]) { c = 0; if (++r == v[5]) { r = 0; ++ci; } }
    }
}
#endif

static inline void rt_pr1_conv1d_dw_edge(const float *xr, const float *wr, float *yr, int64_t Lin, int64_t K,
                                         int64_t st, int64_t pad, float bv, int64_t nf_lo, int64_t nf_hi, int64_t o_beg,
                                         int64_t o_end) {
    bool has_nf = nf_hi >= 0;
    for (int64_t o = o_beg; o < o_end; ++o) {
        int64_t base = o * st - pad;
        int64_t k0 = base < 0 ? -base : 0;
        int64_t k1 = Lin - base < K ? Lin - base : K;
        if (__builtin_expect(has_nf && (k0 >= k1 || nf_lo < k0 || nf_hi >= k1), 0)) {
            yr[o] = (float)NAN;
            continue;
        }
        float acc = 0.0f;
        for (int64_t k = k0; k < k1; ++k) acc += xr[base + k] * wr[k];
        yr[o] = acc + bv;
    }
}

static void rt_pr1_conv1d_dw_worker(void *arg, int tid, int nt) {
    const RtPr1Conv1dArgs *a = (const RtPr1Conv1dArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->B * a->Cin, tid, nt);
    int64_t Lin = a->Lin, Lout = a->Lout, K = a->K, st = a->stride, pad = a->pad;
    bool use_avx512 = rt_pr1_has_avx512();
    for (int64_t bc = rg.r0; bc < rg.r1; ++bc) {
        int64_t ch = bc % a->Cin;
        const float *xr = a->x + bc * Lin, *wr = a->w + ch * K;
        float *yr = a->y + bc * Lout;
        float bv = a->bias ? a->bias[ch] : 0.0f;
        int64_t nf_lo = a->nf_bounds ? a->nf_bounds[ch].lo : K;
        int64_t nf_hi = a->nf_bounds ? a->nf_bounds[ch].hi : -1;
        rt_pr1_conv1d_dw_edge(xr, wr, yr, Lin, K, st, pad, bv, nf_lo, nf_hi, 0, a->o_lo);
        int64_t o = a->o_lo;
#if RT_PR1_CAN_AVX512
        if (st == 1 && use_avx512 && a->o_hi - a->o_lo >= 16)
            o = rt_pr1_conv1d_dw_interior_avx512(xr, wr, yr, K, pad, bv, a->o_lo, a->o_hi);
#else
        (void)use_avx512;
#endif
        for (; o < a->o_hi; ++o) {
            const float *xb = xr + (o * st - pad);
            float acc = xb[0] * wr[0];
            for (int64_t k = 1; k < K; ++k) acc += xb[k] * wr[k];
            yr[o] = acc + bv;
        }
        rt_pr1_conv1d_dw_edge(xr, wr, yr, Lin, K, st, pad, bv, nf_lo, nf_hi, a->o_hi, Lout);
    }
}

#if RT_PR1_CAN_AVX512
/* Small inputs and large, partly padded filters: gather weights for 16 output
 * columns at a time. For each lane the input order is the original tap order.
 * Masked arithmetic must skip, not zero-multiply, omitted non-finite inputs. */
static RT_PR1_AVX512_FN void rt_pr1_sparse_vec(const int64_t *v, const float *x, const float *w, float *y,
                                              int64_t ho, int64_t wo, float bias) {
    const __m512i lane = _mm512_setr_epi32(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15);
    const __m512i step = _mm512_mullo_epi32(lane, _mm512_set1_epi32((int)v[8]));
    for (int64_t r = 0; r < ho; ++r) {
        for (int64_t j = 0; j < wo; j += 16) {
            __mmask16 mask = rt_pr1_m16(wo - j);
            __m512i col = _mm512_sub_epi32(_mm512_set1_epi32((int)(v[10] - j * v[8])), step);
            __m512 sum = _mm512_setzero_ps();
            for (int64_t ci = 0; ci < v[1]; ++ci) {
                for (int64_t iy = 0; iy < v[2]; ++iy) {
                    int64_t k = iy + v[9] - r * v[7];
                    if ((uint64_t)k >= (uint64_t)v[5]) continue;
                    const float *wr = w + (ci * v[5] + k) * v[6];
                    for (int64_t ix = 0; ix < v[3]; ++ix) {
                        __m512i idx = _mm512_add_epi32(col, _mm512_set1_epi32((int)ix));
                        __mmask16 m = mask & _mm512_cmplt_epu32_mask(idx, _mm512_set1_epi32((int)v[6]));
                        __m512 b = _mm512_mask_i32gather_ps(_mm512_setzero_ps(), m, idx, wr, 4);
                        __m512 a = _mm512_set1_ps(x[(ci * v[2] + iy) * v[3] + ix]);
                        sum = _mm512_mask_add_ps(sum, m, sum, _mm512_maskz_mul_ps(m, a, b));
                    }
                }
            }
            _mm512_mask_storeu_ps(y + r * wo + j, mask, _mm512_add_ps(sum, _mm512_set1_ps(bias)));
        }
    }
}
#endif

/* Shared validated geometry: Conv1d is a one-row Conv2d. Workers borrow v and
 * the optional NF tables only for the duration of synchronous dispatch. */
typedef struct {
    const float *x, *w, *bias;
    float *y, *col;
    const int64_t *v;
    int64_t hout, wout, col_stride, co_tile;
    const RtPr1Nf1d *nf1;
    const RtPr1Nf2d *nf2;
    bool one_d, by_co;
} RtPr1ConvArgs;

extern __attribute__((visibility("hidden"))) int64_t pr1_as_sparse(
    const float *, const float *, float *, const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, float);
extern __attribute__((visibility("hidden"))) int64_t pr1_as_pack(
    const float *, float *, const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);

static void rt_pr1_sparse_worker(void *arg, int tid, int nt) {
    const RtPr1ConvArgs *a = arg;
    const int64_t *v = a->v;
    Pr1Range rg = rt_pr1_range(v[0] * v[4], tid, nt);
    for (int64_t job = rg.r0; job < rg.r1; ++job) {
        int64_t b = job / v[4], co = job % v[4];
        RtPr1Nf2d box = {0, -1, 0, -1};
        if (a->nf2) box = a->nf2[co];
        if (a->nf1 && a->nf1[co].hi >= 0) box = (RtPr1Nf2d){0, 0, a->nf1[co].lo, a->nf1[co].hi};
        const float *x = a->x + b * v[1] * v[2] * v[3], *w = a->w + co * v[1] * v[5] * v[6];
        float *y = a->y + job * a->hout * a->wout, bv = a->bias ? a->bias[co] : 0.0f;
#if RT_PR1_CAN_AVX512
        if (box.kh_hi < 0 && a->wout >= 8 && v[2] * v[3] <= 64 && v[6] <= INT32_MAX - 64 &&
            v[9] < v[5] && v[10] < v[6] &&
            (v[7] != 1 || v[8] != 1 || v[9] != v[5] - 1 || v[10] != v[6] - 1) && rt_pr1_has_avx512()) {
            rt_pr1_sparse_vec(v, x, w, y, a->hout, a->wout, bv);
            continue;
        }
#endif
        (void)pr1_as_sparse(x, w, y, (const uint8_t *)v, 88, (const uint8_t *)&box, sizeof(box),
                            a->hout, a->wout, bv);
    }
}

#if RT_PR1_CAN_AVX512
/* Gather a strided 1D strip without ever forming a pointer before the row.
 * The caller checks that all live offsets fit a signed gather index. */
static RT_PR1_AVX512_FN void rt_pr1_pack_line(const int64_t *v, const float *x, float *col, int64_t s0,
                                             int64_t nc, int64_t k0, int64_t kc) {
    const int64_t kw = v[6], w = v[3], sw = v[8], x0 = s0 * sw - v[10];
    const __m512i lane = _mm512_setr_epi32(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15);
    const __m512i step = _mm512_mullo_epi32(lane, _mm512_set1_epi32((int)sw));
    int64_t k = k0 % kw;
    const float *row = x + (k0 / kw) * w;
    for (int64_t r = 0; r < kc; ++r, col += nc) {
        int64_t start = x0 + k;
        if (sw == 2 && start >= 0 && w - start >= 2 * nc && !(nc % 16) && k + 1 < kw && r + 1 < kc) {
            /* Extract two adjacent filter taps from the same pair of cache lines. */
            for (int64_t j = 0; j < nc; j += 16) {
                const float *p = row + start + 2 * j;
                __m512 a = _mm512_loadu_ps(p), b = _mm512_loadu_ps(p + 16);
                _mm512_storeu_ps(col + j, _mm512_permutex2var_ps(a, step, b));
                __m512i odd = _mm512_add_epi32(step, _mm512_set1_epi32(1));
                _mm512_storeu_ps(col + nc + j, _mm512_permutex2var_ps(a, odd, b));
            }
            ++k; ++r; col += nc;
        } else if ((sw == 2 || sw == 3) && start >= 0 && w - start >= sw * nc) {
            int64_t j = 0;
            for (; j + 16 <= nc; j += 16) {
                const float *p = row + start + j * sw;
                __m512 z = _mm512_permutex2var_ps(_mm512_loadu_ps(p), step, _mm512_loadu_ps(p + 16));
                if (sw == 3) z = _mm512_mask_permutexvar_ps(z, 0xf800, step, _mm512_loadu_ps(p + 32));
                _mm512_storeu_ps(col + j, z);
            }
            for (; j < nc; ++j) col[j] = row[start + j * sw];
        } else {
            for (int64_t j = 0; j < nc; j += 16) {
                __mmask16 mask = rt_pr1_m16(nc - j);
                __m512i ix = _mm512_add_epi32(step, _mm512_set1_epi32((int)(start + j * sw)));
                __mmask16 live = mask & _mm512_cmplt_epu32_mask(ix, _mm512_set1_epi32((int)w));
                _mm512_mask_storeu_ps(col + j, mask, _mm512_mask_i32gather_ps(_mm512_setzero_ps(), live, ix, row, 4));
            }
        }
        if (++k == kw) { k = 0; row += w; }
    }
}

/* A unit-stride segment has at most one left and one right edge. Expand only
 * the live lanes; no masked-off address before the start of the allocation. */
static RT_PR1_AVX512_FN void rt_pr1_pack_unit(const int64_t *v, const float *x, float *col, int64_t wout,
                                             int64_t s0, int64_t nc, int64_t k0, int64_t kc) {
    int64_t h = v[2], w = v[3], kh = v[5], kw = v[6], area = kh * kw;
    int64_t y0 = s0 / wout * v[7] - v[9], x0 = s0 % wout;
    /* The same mask applies to every input channel with this tap. */
    for (int64_t i = 0; i < area && i < kc; ++i) {
        int64_t ci = (k0 + i) / area, tap = (k0 + i) % area, c = tap % kw;
        int64_t y = y0 + tap / kw, off = x0, left = nc;
        while (left) {
            int64_t n = wout - off < left ? wout - off : left, ix = off - v[10] + c;
            /* Keep full rows together, including partial first and last vectors. */
            if (n == 64 && ix > -16 && w - ix > 48 && (uint64_t)y < (uint64_t)h) {
                for (int64_t k = i, ch = ci; k < kc; k += area, ++ch) {
                    const float *row = x + (ch * h + y) * w;
                    float *out = col + k * 64;
                    _mm512_storeu_ps(out, ix < 0 ? _mm512_maskz_expandloadu_ps(0xffffu << -ix, row)
                                                 : _mm512_loadu_ps(row + ix));
                    _mm512_storeu_ps(out + 16, _mm512_loadu_ps(row + (ix + 16)));
                    _mm512_storeu_ps(out + 32, _mm512_loadu_ps(row + (ix + 32)));
                    _mm512_storeu_ps(out + 48, _mm512_maskz_loadu_ps(rt_pr1_m16(w - ix - 48), row + (ix + 48)));
                }
                break;
            }
            for (int64_t j = 0; j < n; j += 16, ix += 16) {
                __mmask16 mask = rt_pr1_m16(n - j), live = 0;
                if ((uint64_t)y < (uint64_t)h && ix < w && ix > -16)
                    live = mask & rt_pr1_m16(w - ix) & (0xffffu << (ix < 0 ? -ix : 0));
                for (int64_t k = i, ch = ci; k < kc; k += area, ++ch) {
                    __m512 z = _mm512_setzero_ps();
                    if (live) {
                        const float *row = x + (ch * h + y) * w;
                        z = ix < 0 ? _mm512_maskz_expandloadu_ps(live, row) : _mm512_maskz_loadu_ps(live, row + ix);
                    }
                    _mm512_mask_storeu_ps(col + k * nc + (nc - left) + j, mask, z);
                }
            }
            left -= n; off = 0;
            if (left) y += v[7];
        }
    }
}
#endif

/* Keep only the native vector specializations outside the portable packer. */
static inline void rt_pr1_pack(const RtPr1ConvArgs *a, const float *xb, float *col, int64_t s0, int64_t nc,
                               int64_t k0, int64_t kc) {
    const int64_t *v = a->v;
#if RT_PR1_CAN_AVX512
    if (a->one_d && v[8] != 1 && v[3] <= INT32_MAX && v[10] <= (INT32_MAX - v[3]) / 2 && rt_pr1_has_avx512()) {
        rt_pr1_pack_line(v, xb, col, s0, nc, k0, kc);
        return;
    }
    if (v[8] == 1 && rt_pr1_has_avx512()) {
        /* Limit each mask reuse block to eight channels, even for page-strided images. */
        int64_t area = v[5] * v[6], block = area > 256 ? kc : 8 * area;
        for (int64_t k = 0; k < kc; k += block)
            rt_pr1_pack_unit(v, xb, col + k * nc, a->wout, s0, nc, k0 + k, kc - k < block ? kc - k : block);
        return;
    }
    if (!v[9] && !v[10] && v[6] == v[8] && v[7] == v[5] && v[2] * v[3] <= INT32_MAX && rt_pr1_has_avx512()) {
        rt_pr1_patch(v, xb, col, a->wout, s0, nc, k0, kc);
        return;
    }
#endif
    (void)pr1_as_pack(xb, col, (const uint8_t *)v, 88, a->wout, s0, nc, k0, kc);
}

/* Channel-balanced workers own a fixed channel range. Otherwise the planner
 * orders jobs so an adjacent channel tile can reuse the previous packed panel. */
static void rt_pr1_dense_worker(void *arg, int tid, int nt) {
    const RtPr1ConvArgs *a = arg;
    const int64_t *v = a->v;
    const int64_t sout = a->hout * a->wout, kk = v[1] * v[5] * v[6], ns = (sout - 1) / 64 + 1;
    const int64_t nco = (v[4] - 1) / a->co_tile + 1;
    Pr1Range rg, co = {0, v[4]};
    if (a->by_co) {
        (void)pr1_as_conv2d_co_bounds(v[4], tid, nt, (uint8_t *)&co, sizeof(co));
        if (co.r0 >= co.r1) return;
        rg = (Pr1Range){0, v[0] * ns};
    } else rg = rt_pr1_range(v[0] * ns * nco, tid, nt);
    float *col = a->col ? a->col + tid * a->col_stride : NULL;
    int64_t last_b = -1, last_s = -1;
    for (int64_t job = rg.r0; job < rg.r1; ++job) {
        Pr1Conv2dJob j = {0};
        if (nco == 1) {
            int64_t s = (job % ns) * 64;
            j = (Pr1Conv2dJob){job / ns, co.r0, co.r1 - co.r0, s, sout - s < 64 ? sout - s : 64};
        } else {
            (void)pr1_as_conv2d_job_coords(job, !col, nco, ns, v[4], a->co_tile, sout, 64, (uint8_t *)&j, sizeof(j));
        }
        float *yb = a->y + (j.b * v[4] + j.co0) * sout + j.s0;
        const float *xb = a->x + j.b * v[1] * v[2] * v[3], *w = a->w + j.co0 * kk;
        /* Large reductions use L2-sized panels. Pointwise jobs read X directly. */
        const int64_t step = kk <= 2048 ? kk : (col ? 2048 : 512);
        for (int64_t k = 0; k < kk; k += step) {
            int64_t kc = kk - k < step ? kk - k : step;
            if (col && (kk > step || last_b != j.b || last_s != j.s0)) rt_pr1_pack(a, xb, col, j.s0, j.nc, k, kc);
            rt_pr1_gemm_kc_step_f32(w + k, kk, col ? col : xb + k * sout + j.s0, col ? j.nc : sout, yb, sout,
                                    a->bias, j.co0, j.mc, j.nc, kc, k == 0, k + kc == kk);
        }
        last_b = j.b;
        last_s = j.s0;
    }
}

static bool rt_cfo_conv1d_fwd(RtCfoCtx *c) {
    if (c->ntoks != 12)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_CONV1D_FWD expects x w bias_opt B Cin Lin Cout K stride pad groups");
    RtSlot *xs = NULL, *ws = NULL, *bs = NULL;
    int64_t v[8];
    if (!rt_cfo_ref(c, 1, &xs) || !rt_cfo_ref(c, 2, &ws) || !rt_cfo_opt_ref(c, 3, &bs) ||
        !rt_pr1_parse_i64s(c, 4, 8, v, "bad CPU_CONV1D_FWD args"))
        return false;
    int64_t bdt = bs ? (int64_t)bs->dtype : -1, bnum = bs ? bs->numel : 0;
    Pr1Conv1dPlan pl = {0};
    int64_t rc =
        pr1_as_conv1d_plan((const uint8_t *)v, 64, (int64_t)xs->dtype, (int64_t)ws->dtype, bdt, xs->numel, ws->numel,
                           bnum, rt_pr1_pool_nt_hint(&c->st->pool), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != PR1_OK)
        return rt_pr1_plan_fail(c, rc, "CPU_CONV1D_FWD requires f32 slots", "invalid CPU_CONV1D_FWD geometry",
                                "CPU_CONV1D_FWD scratch OOM");
    RtSlot *out = rt_cfo_alloc_out(c, DT_F32, pl.yel);
    if (!out) return false;
    int nt = (int)pl.nt_use;
    if (nt > 1) {
        rt_pool_init(&c->st->pool);
        if (c->st->pool.nthreads < nt) {
            (void)pr1_as_conv1d_plan((const uint8_t *)v, 64, (int64_t)xs->dtype, (int64_t)ws->dtype, bdt, xs->numel,
                                     ws->numel, bnum, c->st->pool.nthreads, (uint8_t *)&pl, (int64_t)sizeof(pl));
            nt = (int)pl.nt_use;
        }
    }
    RtPr1Nf1d *nf_bounds = NULL;
    if (pl.need_nf &&
        !rt_pr1_scan_nf_1d((const float *)ws->host_ptr, v[3], pl.mode == PR1_CONV1D_DW ? 1 : v[1], v[4], &nf_bounds))
        return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV1D_FWD nf_bounds OOM");
    float *col_buf = NULL;
    if (pl.mode == PR1_CONV1D_DENSE && pl.need_col) {
        void *raw_col = rt_qd_scratch(c->st, (size_t)pl.scratch_bytes);
        if (!raw_col) {
            free(nf_bounds);
            return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV1D_FWD scratch OOM");
        }
        col_buf = (float *)(void *)(((uintptr_t)raw_col + 63u) & ~(uintptr_t)63u);
    }
    if (pl.mode == PR1_CONV1D_DW) {
        RtPr1Conv1dArgs a = {xs->host_ptr, ws->host_ptr, bs ? bs->host_ptr : NULL, out->host_ptr,
                             v[0], v[1], v[2], v[4], pl.lout, v[5], v[6], pl.o_lo, pl.o_hi, nf_bounds};
        rt_pr1_dispatch(&c->st->pool, nt, rt_pr1_conv1d_dw_worker, &a);
    } else {
        int64_t cv[] = {v[0], v[1], 1, v[2], v[3], 1, v[4], 1, v[5], 0, v[6]};
        RtPr1ConvArgs a = {xs->host_ptr, ws->host_ptr, bs ? bs->host_ptr : NULL, out->host_ptr, col_buf,
                           cv, 1, pl.lout, pl.col_stride, v[3], nf_bounds, NULL, true, false};
        rt_pr1_dispatch(&c->st->pool, nt,
                        pl.mode == PR1_CONV1D_SPARSE ? rt_pr1_sparse_worker : rt_pr1_dense_worker, &a);
    }
    free(nf_bounds);
    return true;
}

/* ---- 6 & 7. CPU_CONV2D_FWD + CPU_CONV_TRANSPOSE2D_FWD -------------------- */
static bool rt_pr1_run_conv2d_f32_ex(RtCfoCtx *c, const float *xp, const float *wp, const float *bp, const int64_t *v,
                                     int64_t chk_dts, int64_t xnum, int64_t wnum, int64_t bnum,
                                     size_t scratch_prefix_bytes) {
    Pr1Conv2dPlan pl = {0};
    int64_t rc = pr1_as_conv2d_plan((const uint8_t *)v, 88, chk_dts, xnum, wnum, bnum, (int64_t)scratch_prefix_bytes,
                                    rt_pr1_pool_nt_hint(&c->st->pool), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != PR1_OK)
        return rt_pr1_plan_fail(c, rc, "CPU_CONV2D_FWD requires f32 slots", "invalid conv2d spatial dimensions",
                                "CPU_CONV2D_FWD scratch OOM");
    RtSlot *out = rt_cfo_alloc_out(c, DT_F32, pl.yel);
    if (!out) return false;
    int nt = (int)pl.nt_use;
    if (nt > 1) {
        rt_pool_init(&c->st->pool);
        if (c->st->pool.nthreads < nt) {
            (void)pr1_as_conv2d_plan((const uint8_t *)v, 88, chk_dts, xnum, wnum, bnum, (int64_t)scratch_prefix_bytes,
                                     c->st->pool.nthreads, (uint8_t *)&pl, (int64_t)sizeof(pl));
            nt = (int)pl.nt_use;
        }
    }
    RtPr1Nf2d *nf_bounds = NULL;
    if (pl.mode == PR1_CONV2D_SPARSE && pl.need_nf && !rt_pr1_scan_nf_2d(wp, v[4], v[1], v[5], v[6], &nf_bounds)) {
        rt_qd_scratch_trim(c->st);
        return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV2D_FWD nf_bounds OOM");
    }
    float *col_buf = NULL;
    if (pl.mode != PR1_CONV2D_SPARSE && pl.total_scratch > 0) {
        uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, (size_t)pl.total_scratch);
        if (!scr) {
            free(nf_bounds);
            return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV2D_FWD scratch OOM");
        }
        col_buf = (float *)(void *)(((uintptr_t)(scr + scratch_prefix_bytes) + 63u) & ~(uintptr_t)63u);
    }
    RtPr1ConvArgs a = {xp, wp, bp, out->host_ptr, col_buf, v, pl.hout, pl.wout, pl.col_stride, pl.co_tile,
                       NULL, nf_bounds, false, pl.mode == PR1_CONV2D_GEMM_CO};
    rt_pr1_dispatch(&c->st->pool, nt, pl.mode == PR1_CONV2D_SPARSE ? rt_pr1_sparse_worker : rt_pr1_dense_worker, &a);
    free(nf_bounds);
    rt_qd_scratch_trim(c->st);
    return true;
}

static bool rt_cfo_conv2d_fwd(RtCfoCtx *c) {
    if (c->ntoks != 15)
        return rt_cfo_fail(c, "ERR_PARSE", "CPU_CONV2D_FWD expects x w bias_opt B Cin Hin Win Cout Kh Kw sh sw ph pw");
    RtSlot *xs = NULL, *ws = NULL, *bs = NULL;
    int64_t v[11];
    if (!rt_cfo_ref(c, 1, &xs) || !rt_cfo_ref(c, 2, &ws) || !rt_cfo_opt_ref(c, 3, &bs) ||
        !rt_pr1_parse_i64s(c, 4, 11, v, "bad CPU_CONV2D_FWD args"))
        return false;
    int64_t chk_dts = (int64_t)xs->dtype | ((int64_t)ws->dtype << 8) | ((bs ? (int64_t)bs->dtype + 1 : 0) << 16);
    return rt_pr1_run_conv2d_f32_ex(c, (const float *)xs->host_ptr, (const float *)ws->host_ptr,
                                    bs ? (const float *)bs->host_ptr : NULL, v, chk_dts, xs->numel, ws->numel,
                                    bs ? bs->numel : 0, 0u);
}

typedef struct {
    const float *wsrc;
    float *wf;
    int64_t Cin, Cout, k2;
    int nonfinite[64];
} RtPr1WFlipArgs;

static void rt_pr1_wflip_worker(void *arg, int tid, int nt) {
    RtPr1WFlipArgs *a = (RtPr1WFlipArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->Cout, tid, nt);
    int64_t Cin = a->Cin, Cout = a->Cout, k2 = a->k2;
    int nf = 0;
    for (int64_t co = rg.r0; co < rg.r1; ++co) {
        for (int64_t ci = 0; ci < Cin; ++ci) {
            const float *ws = a->wsrc + (ci * Cout + co) * k2;
            float *wd = a->wf + (co * Cin + ci) * k2;
            for (int64_t k = 0; k < k2; ++k) {
                float v = ws[k2 - 1 - k];
                if (__builtin_expect(!isfinite(v), 0)) nf = 1;
                wd[k] = v;
            }
        }
    }
    a->nonfinite[tid] = nf;
}

typedef struct {
    const float *x, *w, *bias;
    float *y;
    int64_t B, Cin, Hin, Win, Cout, Kh, Kw, ph, pw, Hout, Wout;
} RtPr1ConvT2dCol2imArgs;

static void rt_pr1_conv_t2d_col2im_worker(void *arg, int tid, int nt) {
    const RtPr1ConvT2dCol2imArgs *a = (const RtPr1ConvT2dCol2imArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->B * a->Cout, tid, nt);
    int64_t sin_hw = a->Hin * a->Win, sout_hw = a->Hout * a->Wout, k2 = a->Kh * a->Kw;
    for (int64_t job = rg.r0; job < rg.r1; ++job) {
        int64_t b = job / a->Cout, co = job - b * a->Cout;
        float *yb = a->y + (b * a->Cout + co) * sout_hw;
        memset(yb, 0, (size_t)sout_hw * sizeof(float));
        const float *xb = a->x + b * a->Cin * sin_hw;
        for (int64_t ci = 0; ci < a->Cin; ++ci) {
            const float *xc = xb + ci * sin_hw, *wc = a->w + (ci * a->Cout + co) * k2;
            for (int64_t ih = 0; ih < a->Hin; ++ih) {
                int64_t kh_lo = a->ph - ih < 0 ? 0 : a->ph - ih;
                int64_t kh_hi = a->Hout + a->ph - ih > a->Kh ? a->Kh : a->Hout + a->ph - ih;
                for (int64_t iw = 0; iw < a->Win; ++iw) {
                    float xv = xc[ih * a->Win + iw];
                    int64_t kw_lo = a->pw - iw < 0 ? 0 : a->pw - iw;
                    int64_t kw_hi = a->Wout + a->pw - iw > a->Kw ? a->Kw : a->Wout + a->pw - iw;
                    int64_t ox_off = iw - a->pw;
                    for (int64_t kh = kh_lo; kh < kh_hi; ++kh) {
                        float *yr = yb + (ih + kh - a->ph) * a->Wout;
                        const float *wr = wc + kh * a->Kw;
                        for (int64_t kw = kw_lo; kw < kw_hi; ++kw) yr[ox_off + kw] += xv * wr[kw];
                    }
                }
            }
        }
        if (a->bias) {
            float bv = a->bias[co];
            for (int64_t s = 0; s < sout_hw; ++s) yb[s] += bv;
        }
    }
}

static bool rt_pr1_run_conv_t2d_col2im(RtCfoCtx *c, const float *xp, const float *wp, const float *bp, const int64_t *v,
                                       const Pr1ConvT2dPlan *pl, bool trim_scratch) {
    RtSlot *out = rt_cfo_alloc_out(c, DT_F32, pl->yel);
    if (!out) {
        if (trim_scratch) rt_qd_scratch_trim(c->st);
        return false;
    }
    RtPr1ConvT2dCol2imArgs a = {
        xp, wp, bp, (float *)out->host_ptr, v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], pl->hout, pl->wout};
    rt_pr1_dispatch(&c->st->pool, (int)pl->nt_col2im, rt_pr1_conv_t2d_col2im_worker, &a);
    if (trim_scratch) rt_qd_scratch_trim(c->st);
    return true;
}

static bool rt_cfo_conv_transpose2d_fwd(RtCfoCtx *c) {
    if (c->ntoks != 13)
        return rt_cfo_fail(c, "ERR_PARSE",
                           "CPU_CONV_TRANSPOSE2D_FWD expects x w bias_opt B Cin Hin Win Cout Kh Kw ph pw");
    RtSlot *xs = NULL, *ws = NULL, *bs = NULL;
    int64_t v[9];
    if (!rt_cfo_ref(c, 1, &xs) || !rt_cfo_ref(c, 2, &ws) || !rt_cfo_opt_ref(c, 3, &bs) ||
        !rt_pr1_parse_i64s(c, 4, 9, v, "bad CPU_CONV_TRANSPOSE2D_FWD args"))
        return false;
    Pr1ConvT2dPlan pl = {0};
    int64_t rc = pr1_as_conv_t2d_plan((const uint8_t *)v, 72, (int64_t)xs->dtype, (int64_t)ws->dtype,
                                      bs ? (int64_t)bs->dtype : -1, xs->numel, ws->numel, bs ? bs->numel : 0,
                                      rt_pr1_pool_nt_hint(&c->st->pool), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != PR1_OK)
        return rt_pr1_plan_fail(c, rc, "CPU_CONV_TRANSPOSE2D_FWD requires f32 slots",
                                "CPU_CONV_TRANSPOSE2D_FWD shape mismatch", "CPU_CONV_TRANSPOSE2D_FWD scratch OOM");
    const float *xp = (const float *)xs->host_ptr, *wp = (const float *)ws->host_ptr;
    const float *bp = bs ? (const float *)bs->host_ptr : NULL;
    if (pl.use_col2im) return rt_pr1_run_conv_t2d_col2im(c, xp, wp, bp, v, &pl, false);
    uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, (size_t)pl.total_scratch);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_CONV_TRANSPOSE2D_FWD scratch OOM");
    float *wf = (float *)(void *)scr;
    RtPr1WFlipArgs fa = {wp, wf, v[1], v[4], pl.k2, {0}};
    int nt_f = (int)pl.nt_wflip;
    if (nt_f > 1) {
        rt_pool_init(&c->st->pool);
        if (c->st->pool.nthreads < nt_f) nt_f = c->st->pool.nthreads;
    }
    if (nt_f > 1) rt_pool_run(&c->st->pool, nt_f, rt_pr1_wflip_worker, &fa);
    else rt_pr1_wflip_worker(&fa, 0, 1);
    if (pl.ph2 > 0 || pl.pw2 > 0) {
        int has_nf = 0;
        for (int t = 0; t < nt_f; ++t) has_nf |= fa.nonfinite[t];
        if (has_nf) return rt_pr1_run_conv_t2d_col2im(c, xp, wp, bp, v, &pl, true);
    }
    int64_t cv[11] = {v[0], v[1], v[2], v[3], v[4], v[5], v[6], 1, 1, pl.ph2, pl.pw2};
    return rt_pr1_run_conv2d_f32_ex(c, xp, wf, bp, cv, -1, 0, 0, 0, (size_t)pl.wf_bytes);
}

/* ---- 8. CPU_ISTFT_F64 (8-frame AVX-512 Radix-4/2 Stockham IRFFT + OLA) --- */
static bool rt_pr1_istft_ensure_tw(RtState *st, int64_t n_fft) {
    if (st->istft_tw_nfft == n_fft && st->istft_tw_buf) return true;
    int64_t M = n_fft >> 1;
    size_t ndoubles = (size_t)(4 * M + 16);
    double *tw = (double *)malloc(ndoubles * sizeof(double));
    if (!tw) return false;
    const double two_pi = 6.283185307179586476925286766559;
    double inv_n = two_pi / (double)n_fft;
    for (int64_t k = 0; k < M; ++k) {
        if (k == 0) {
            tw[k] = 1.0;
            tw[M + k] = 0.0;
        } else {
            double ang = inv_n * (double)k;
            tw[k] = cos(ang);
            tw[M + k] = sin(ang);
        }
    }
    double *st_tw = tw + 2 * M;
    for (int64_t m = M; m >= 4; m >>= 2) {
        int64_t q = m >> 2;
        double inv_m = two_pi / (double)m;
        for (int64_t j = 0; j < q; ++j) {
            double a1 = inv_m * (double)j;
            double a2 = a1 * 2.0;
            double a3 = a1 * 3.0;
            *st_tw++ = (j == 0) ? 1.0 : cos(a1);
            *st_tw++ = (j == 0) ? 0.0 : sin(a1);
            *st_tw++ = (j == 0) ? 1.0 : ((2 * j == q) ? 0.0 : cos(a2));
            *st_tw++ = (j == 0) ? 0.0 : ((2 * j == q) ? 1.0 : sin(a2));
            *st_tw++ = (j == 0) ? 1.0 : cos(a3);
            *st_tw++ = (j == 0) ? 0.0 : sin(a3);
        }
    }
    free(st->istft_tw_buf);
    st->istft_tw_buf = tw;
    st->istft_tw_nfft = n_fft;
    return true;
}

typedef struct {
    const double *re, *im, *win_scaled, *tw, *inv_per, *inv_left, *inv_right;
    double *out, *ola_bufs[64], *fft_bufs[64], *seam_buf;
    int32_t *seam_slot;
    int bad_flags[64], extreme_flags[64], out_bad_flags[64];
    int64_t n_fft, hop;
    Pr1IstftPlan pl;
    Pr1IstftTabs tabs;
} RtPr1IstftArgs;

/* Portable scalar half-size Real-IFFT (Radix-4/2 DIF Stockham) on optional pre-scaled inputs (s_in = 2^-fe).
 * Writes un-windowed (ar, ai) or windowed OLA depending on ola_dst != NULL; flags extreme bins (|v|>1e150 or
 * 0<|v|<1e-150). */
static void rt_pr1_istft_irfft_core(const double *re_f, const double *im_f, double s_in, const double *tw,
                                    int64_t n_fft, double *bufA, double *bufB, double **out_ar, double **out_ai,
                                    int *bad_out, int *extreme_out) {
    int64_t M = n_fft >> 1;
    const double *ucos = tw, *usin = tw + M;
    double *ar = bufA, *ai = bufA + M;
    double *br = bufB, *bi = bufB + M;
    int bad = 0, ext = 0;
    double fmax = 0.0, fmin_nz = DBL_MAX;
#define RT_PR1_CHK_BIN(V)                                                                                              \
    do {                                                                                                               \
        double _av = fabs((V));                                                                                        \
        if (!isfinite((V))) bad = 1;                                                                                   \
        else if (extreme_out) {                                                                                        \
            if (_av > 1.0e150 || (_av > 0.0 && _av < 1.0e-150)) ext = 1;                                               \
            if (_av > fmax) fmax = _av;                                                                                \
            if (_av > 0.0 && _av < fmin_nz) fmin_nz = _av;                                                             \
        }                                                                                                              \
    } while (0)
    double x0 = re_f[0], y0 = im_f[0], xm = re_f[M], ym = im_f[M];
    RT_PR1_CHK_BIN(x0);
    RT_PR1_CHK_BIN(y0);
    RT_PR1_CHK_BIN(xm);
    RT_PR1_CHK_BIN(ym);
    x0 *= s_in;
    xm *= s_in;
    ar[0] = 0.5 * x0 + 0.5 * xm;
    ai[0] = 0.5 * x0 - 0.5 * xm;
    if (M >= 2) {
        int64_t hm = M >> 1;
        for (int64_t k = 1; k < hm; ++k) {
            int64_t mk = M - k;
            double xr1 = re_f[k], xi1 = im_f[k], xr2 = re_f[mk], xi2 = im_f[mk];
            RT_PR1_CHK_BIN(xr1);
            RT_PR1_CHK_BIN(xi1);
            RT_PR1_CHK_BIN(xr2);
            RT_PR1_CHK_BIN(xi2);
            xr1 *= s_in;
            xi1 *= s_in;
            xr2 *= s_in;
            xi2 *= s_in;
            double er = 0.5 * xr1 + 0.5 * xr2, ei = 0.5 * xi1 - 0.5 * xi2;
            double dr = 0.5 * xr1 - 0.5 * xr2, di = 0.5 * xi1 + 0.5 * xi2;
            double c = ucos[k], s = usin[k];
            double tr = s * dr + c * di, ti = c * dr - s * di;
            ar[k] = er - tr;
            ai[k] = ei + ti;
            ar[mk] = er + tr;
            ai[mk] = -ei + ti;
        }
        double xh = re_f[hm], yh = im_f[hm];
        RT_PR1_CHK_BIN(xh);
        RT_PR1_CHK_BIN(yh);
        ar[hm] = xh * s_in;
        ai[hm] = -(yh * s_in);
    }
#undef RT_PR1_CHK_BIN
    if (bad) {
        *bad_out = 1;
        return;
    }
    if (extreme_out && (ext || (fmin_nz < DBL_MAX && fmax > fmin_nz * 0x1p447))) {
        *extreme_out = 1;
        return;
    }
    const double *st_tw = tw + 2 * M;
    int64_t s = 1, m = M;
    while (m >= 4) {
        int64_t q = m >> 2;
        for (int64_t j = 0; j < q; ++j) {
            double w1r = st_tw[0], w1i = st_tw[1];
            double w2r = st_tw[2], w2i = st_tw[3];
            double w3r = st_tw[4], w3i = st_tw[5];
            st_tw += 6;
            int64_t i0b = j * s, i1b = (j + q) * s, i2b = (j + 2 * q) * s, i3b = (j + 3 * q) * s;
            int64_t o0b = (4 * j + 0) * s, o1b = (4 * j + 1) * s;
            int64_t o2b = (4 * j + 2) * s, o3b = (4 * j + 3) * s;
            if (j == 0) {
                for (int64_t k = 0; k < s; ++k) {
                    double a0r = ar[i0b + k], a0i = ai[i0b + k];
                    double a1r = ar[i1b + k], a1i = ai[i1b + k];
                    double a2r = ar[i2b + k], a2i = ai[i2b + k];
                    double a3r = ar[i3b + k], a3i = ai[i3b + k];
                    double t0r = a0r + a2r, t0i = a0i + a2i;
                    double t1r = a0r - a2r, t1i = a0i - a2i;
                    double t2r = a1r + a3r, t2i = a1i + a3i;
                    double t3r = a1r - a3r, t3i = a1i - a3i;
                    br[o0b + k] = t0r + t2r;
                    bi[o0b + k] = t0i + t2i;
                    br[o1b + k] = t1r - t3i;
                    bi[o1b + k] = t1i + t3r;
                    br[o2b + k] = t0r - t2r;
                    bi[o2b + k] = t0i - t2i;
                    br[o3b + k] = t1r + t3i;
                    bi[o3b + k] = t1i - t3r;
                }
            } else {
                for (int64_t k = 0; k < s; ++k) {
                    double a0r = ar[i0b + k], a0i = ai[i0b + k];
                    double a1r = ar[i1b + k], a1i = ai[i1b + k];
                    double a2r = ar[i2b + k], a2i = ai[i2b + k];
                    double a3r = ar[i3b + k], a3i = ai[i3b + k];
                    double t0r = a0r + a2r, t0i = a0i + a2i;
                    double t1r = a0r - a2r, t1i = a0i - a2i;
                    double t2r = a1r + a3r, t2i = a1i + a3i;
                    double t3r = a1r - a3r, t3i = a1i - a3i;
                    double b1r = t1r - t3i, b1i = t1i + t3r;
                    double b2r = t0r - t2r, b2i = t0i - t2i;
                    double b3r = t1r + t3i, b3i = t1i - t3r;
                    br[o0b + k] = t0r + t2r;
                    bi[o0b + k] = t0i + t2i;
                    br[o1b + k] = b1r * w1r - b1i * w1i;
                    bi[o1b + k] = b1r * w1i + b1i * w1r;
                    br[o2b + k] = b2r * w2r - b2i * w2i;
                    bi[o2b + k] = b2r * w2i + b2i * w2r;
                    br[o3b + k] = b3r * w3r - b3i * w3i;
                    bi[o3b + k] = b3r * w3i + b3i * w3r;
                }
            }
        }
        double *tr = ar, *ti = ai;
        ar = br;
        ai = bi;
        br = tr;
        bi = ti;
        s <<= 2;
        m >>= 2;
    }
    if (m == 2) {
        for (int64_t k = 0; k < s; ++k) {
            double a0r = ar[k], a0i = ai[k], a1r = ar[s + k], a1i = ai[s + k];
            br[k] = a0r + a1r;
            bi[k] = a0i + a1i;
            br[s + k] = a0r - a1r;
            bi[s + k] = a0i - a1i;
        }
        ar = br;
        ai = bi;
    }
    *out_ar = ar;
    *out_ai = ai;
}

static void rt_pr1_istft_frame_scalar(const double *re_f, const double *im_f, const double *win_sc, const double *tw,
                                      int64_t n_fft, double *bufA, double *bufB, double *ola_dst, double *seam_dst,
                                      int *bad_out, int *extreme_out) {
    double *ar = NULL, *ai = NULL;
    rt_pr1_istft_irfft_core(re_f, im_f, 1.0, tw, n_fft, bufA, bufB, &ar, &ai, bad_out, extreme_out);
    if (*bad_out || (extreme_out && *extreme_out)) return;
    int64_t M = n_fft >> 1;
    for (int64_t n = 0; n < M; ++n) {
        double v0 = ar[n] * win_sc[2 * n];
        double v1 = ai[n] * win_sc[2 * n + 1];
        ola_dst[2 * n] += v0;
        ola_dst[2 * n + 1] += v1;
        if (seam_dst) {
            seam_dst[2 * n] = v0;
            seam_dst[2 * n + 1] = v1;
        }
    }
}

#if RT_PR1_CAN_AVX512
/* In-register 8x8 f64 AVX-512 transpose (24 shuffle/unpack instructions, zero spills). */
#define RT_PR1_T8X8_PD(r0, r1, r2, r3, r4, r5, r6, r7)                                                                 \
    do {                                                                                                               \
        __m512d _t0 = _mm512_unpacklo_pd((r0), (r1)), _t1 = _mm512_unpackhi_pd((r0), (r1));                            \
        __m512d _t2 = _mm512_unpacklo_pd((r2), (r3)), _t3 = _mm512_unpackhi_pd((r2), (r3));                            \
        __m512d _t4 = _mm512_unpacklo_pd((r4), (r5)), _t5 = _mm512_unpackhi_pd((r4), (r5));                            \
        __m512d _t6 = _mm512_unpacklo_pd((r6), (r7)), _t7 = _mm512_unpackhi_pd((r6), (r7));                            \
        __m512d _u0 = _mm512_shuffle_f64x2(_t0, _t2, 0x44), _u1 = _mm512_shuffle_f64x2(_t0, _t2, 0xEE);                \
        __m512d _u2 = _mm512_shuffle_f64x2(_t1, _t3, 0x44), _u3 = _mm512_shuffle_f64x2(_t1, _t3, 0xEE);                \
        __m512d _u4 = _mm512_shuffle_f64x2(_t4, _t6, 0x44), _u5 = _mm512_shuffle_f64x2(_t4, _t6, 0xEE);                \
        __m512d _u6 = _mm512_shuffle_f64x2(_t5, _t7, 0x44), _u7 = _mm512_shuffle_f64x2(_t5, _t7, 0xEE);                \
        (r0) = _mm512_shuffle_f64x2(_u0, _u4, 0x88);                                                                   \
        (r1) = _mm512_shuffle_f64x2(_u2, _u6, 0x88);                                                                   \
        (r2) = _mm512_shuffle_f64x2(_u0, _u4, 0xDD);                                                                   \
        (r3) = _mm512_shuffle_f64x2(_u2, _u6, 0xDD);                                                                   \
        (r4) = _mm512_shuffle_f64x2(_u1, _u5, 0x88);                                                                   \
        (r5) = _mm512_shuffle_f64x2(_u3, _u7, 0x88);                                                                   \
        (r6) = _mm512_shuffle_f64x2(_u1, _u5, 0xDD);                                                                   \
        (r7) = _mm512_shuffle_f64x2(_u3, _u7, 0xDD);                                                                   \
    } while (0)

/* 8-frame batched SoA AVX-512 Radix-4/2 Stockham Real-IFFT + window + overlap-add (zero cross-lane shuffles in FFT!).
 */
static __attribute__((noinline)) RT_PR1_AVX512_FN void
rt_pr1_istft_batch8_avx512(const double *__restrict__ re, const double *__restrict__ im, int64_t n_bins, int64_t n_fft,
                           int64_t hop, int64_t f_start, const double *__restrict__ win_sc,
                           const double *__restrict__ tw, double *__restrict__ bufA, double *__restrict__ bufB,
                           double *__restrict__ ola_base, int64_t base_pos, double *const *__restrict__ seam_ptrs,
                           int *bad_out, int *extreme_out) {
    int64_t M = n_fft >> 1;
    int64_t hm = M >> 1;
    const double *ucos = tw, *usin = tw + M;
    double *ar = bufA, *ai = bufA + M * 8;
    double *br = bufB, *bi = bufB + M * 8;
    const double *rf[8], *imf[8];
    for (int f = 0; f < 8; ++f) {
        rf[f] = re + (f_start + f) * n_bins;
        imf[f] = im + (f_start + f) * n_bins;
    }
    const __m512d vhalf = _mm512_set1_pd(0.5);
    const __m512d vzero = _mm512_setzero_pd();
    const __m512d vhi = _mm512_set1_pd(1.0e150);
    const __m512d vlo = _mm512_set1_pd(1.0e-150);
    const __m512d vabsm = _mm512_castsi512_pd(_mm512_set1_epi64((long long)0x7FFFFFFFFFFFFFFFULL));
    __m512d vfmax = vzero, vfmin_nz = _mm512_set1_pd(DBL_MAX);
    __mmask8 bad_m = 0, ext_m = 0;
#define RT_PR1_VCHK(V)                                                                                                 \
    do {                                                                                                               \
        bad_m |= _mm512_fpclass_pd_mask((V), 0x99);                                                                    \
        __m512d _va = _mm512_and_pd((V), vabsm);                                                                       \
        __mmask8 _nz = _mm512_cmp_pd_mask(_va, vzero, _CMP_GT_OQ);                                                     \
        vfmax = _mm512_max_pd(vfmax, _va);                                                                             \
        vfmin_nz = _mm512_mask_min_pd(vfmin_nz, _nz, vfmin_nz, _va);                                                   \
        ext_m |= _mm512_cmp_pd_mask(_va, vhi, _CMP_GT_OQ) | (_nz & _mm512_cmp_pd_mask(_va, vlo, _CMP_LT_OQ));          \
    } while (0)
    /* 1. Pack DC (k=0), Nyquist (M), and half-Nyquist (k=hm) across 8 frames. */
    {
        double tx0[8], ty0[8], txm[8], tym[8], txh[8], tyh[8];
        for (int f = 0; f < 8; ++f) {
            tx0[f] = rf[f][0];
            ty0[f] = imf[f][0];
            txm[f] = rf[f][M];
            tym[f] = imf[f][M];
            txh[f] = rf[f][hm];
            tyh[f] = imf[f][hm];
        }
        __m512d vx0 = _mm512_loadu_pd(tx0), vy0 = _mm512_loadu_pd(ty0);
        __m512d vxm = _mm512_loadu_pd(txm), vym = _mm512_loadu_pd(tym);
        __m512d vxh = _mm512_loadu_pd(txh), vyh = _mm512_loadu_pd(tyh);
        RT_PR1_VCHK(vx0);
        RT_PR1_VCHK(vy0);
        RT_PR1_VCHK(vxm);
        RT_PR1_VCHK(vym);
        RT_PR1_VCHK(vxh);
        RT_PR1_VCHK(vyh);
        _mm512_store_pd(ar, _mm512_add_pd(_mm512_mul_pd(vhalf, vx0), _mm512_mul_pd(vhalf, vxm)));
        _mm512_store_pd(ai, _mm512_sub_pd(_mm512_mul_pd(vhalf, vx0), _mm512_mul_pd(vhalf, vxm)));
        _mm512_store_pd(ar + hm * 8, vxh);
        _mm512_store_pd(ai + hm * 8, _mm512_sub_pd(vzero, vyh));
    }
    /* 2. Vectorized 8x8-transposed Real-IFFT unpack for k in [1 .. hm-1] paired with M - k! */
    int64_t k = 1;
    for (; k + 8 <= hm; k += 8) {
        int64_t mk_lo = M - k - 7;
        __m512d r0 = _mm512_loadu_pd(rf[0] + k), r1 = _mm512_loadu_pd(rf[1] + k);
        __m512d r2 = _mm512_loadu_pd(rf[2] + k), r3 = _mm512_loadu_pd(rf[3] + k);
        __m512d r4 = _mm512_loadu_pd(rf[4] + k), r5 = _mm512_loadu_pd(rf[5] + k);
        __m512d r6 = _mm512_loadu_pd(rf[6] + k), r7 = _mm512_loadu_pd(rf[7] + k);
        RT_PR1_T8X8_PD(r0, r1, r2, r3, r4, r5, r6, r7);
        __m512d i0 = _mm512_loadu_pd(imf[0] + k), i1 = _mm512_loadu_pd(imf[1] + k);
        __m512d i2 = _mm512_loadu_pd(imf[2] + k), i3 = _mm512_loadu_pd(imf[3] + k);
        __m512d i4 = _mm512_loadu_pd(imf[4] + k), i5 = _mm512_loadu_pd(imf[5] + k);
        __m512d i6 = _mm512_loadu_pd(imf[6] + k), i7 = _mm512_loadu_pd(imf[7] + k);
        RT_PR1_T8X8_PD(i0, i1, i2, i3, i4, i5, i6, i7);
        __m512d mr0 = _mm512_loadu_pd(rf[0] + mk_lo), mr1 = _mm512_loadu_pd(rf[1] + mk_lo);
        __m512d mr2 = _mm512_loadu_pd(rf[2] + mk_lo), mr3 = _mm512_loadu_pd(rf[3] + mk_lo);
        __m512d mr4 = _mm512_loadu_pd(rf[4] + mk_lo), mr5 = _mm512_loadu_pd(rf[5] + mk_lo);
        __m512d mr6 = _mm512_loadu_pd(rf[6] + mk_lo), mr7 = _mm512_loadu_pd(rf[7] + mk_lo);
        RT_PR1_T8X8_PD(mr0, mr1, mr2, mr3, mr4, mr5, mr6, mr7);
        __m512d mi0 = _mm512_loadu_pd(imf[0] + mk_lo), mi1 = _mm512_loadu_pd(imf[1] + mk_lo);
        __m512d mi2 = _mm512_loadu_pd(imf[2] + mk_lo), mi3 = _mm512_loadu_pd(imf[3] + mk_lo);
        __m512d mi4 = _mm512_loadu_pd(imf[4] + mk_lo), mi5 = _mm512_loadu_pd(imf[5] + mk_lo);
        __m512d mi6 = _mm512_loadu_pd(imf[6] + mk_lo), mi7 = _mm512_loadu_pd(imf[7] + mk_lo);
        RT_PR1_T8X8_PD(mi0, mi1, mi2, mi3, mi4, mi5, mi6, mi7);
        __m512d xr[8] = {r0, r1, r2, r3, r4, r5, r6, r7};
        __m512d xi[8] = {i0, i1, i2, i3, i4, i5, i6, i7};
        __m512d yr[8] = {mr7, mr6, mr5, mr4, mr3, mr2, mr1, mr0};
        __m512d yi[8] = {mi7, mi6, mi5, mi4, mi3, mi2, mi1, mi0};
        for (int t = 0; t < 8; ++t) {
            int64_t kk = k + t, mk = M - kk;
            RT_PR1_VCHK(xr[t]);
            RT_PR1_VCHK(xi[t]);
            RT_PR1_VCHK(yr[t]);
            RT_PR1_VCHK(yi[t]);
            __m512d er = _mm512_add_pd(_mm512_mul_pd(vhalf, xr[t]), _mm512_mul_pd(vhalf, yr[t]));
            __m512d ei = _mm512_sub_pd(_mm512_mul_pd(vhalf, xi[t]), _mm512_mul_pd(vhalf, yi[t]));
            __m512d dr = _mm512_sub_pd(_mm512_mul_pd(vhalf, xr[t]), _mm512_mul_pd(vhalf, yr[t]));
            __m512d di = _mm512_add_pd(_mm512_mul_pd(vhalf, xi[t]), _mm512_mul_pd(vhalf, yi[t]));
            __m512d vc = _mm512_set1_pd(ucos[kk]), vs = _mm512_set1_pd(usin[kk]);
            __m512d tr = _mm512_add_pd(_mm512_mul_pd(vs, dr), _mm512_mul_pd(vc, di));
            __m512d ti = _mm512_sub_pd(_mm512_mul_pd(vc, dr), _mm512_mul_pd(vs, di));
            _mm512_store_pd(ar + kk * 8, _mm512_sub_pd(er, tr));
            _mm512_store_pd(ai + kk * 8, _mm512_add_pd(ei, ti));
            _mm512_store_pd(ar + mk * 8, _mm512_add_pd(er, tr));
            _mm512_store_pd(ai + mk * 8, _mm512_sub_pd(ti, ei));
        }
    }
    for (; k < hm; ++k) {
        int64_t mk = M - k;
        double tr1[8], ti1[8], tr2[8], ti2[8];
        for (int f = 0; f < 8; ++f) {
            tr1[f] = rf[f][k];
            ti1[f] = imf[f][k];
            tr2[f] = rf[f][mk];
            ti2[f] = imf[f][mk];
        }
        __m512d xr1 = _mm512_loadu_pd(tr1), xi1 = _mm512_loadu_pd(ti1);
        __m512d xr2 = _mm512_loadu_pd(tr2), xi2 = _mm512_loadu_pd(ti2);
        RT_PR1_VCHK(xr1);
        RT_PR1_VCHK(xi1);
        RT_PR1_VCHK(xr2);
        RT_PR1_VCHK(xi2);
        __m512d er = _mm512_add_pd(_mm512_mul_pd(vhalf, xr1), _mm512_mul_pd(vhalf, xr2));
        __m512d ei = _mm512_sub_pd(_mm512_mul_pd(vhalf, xi1), _mm512_mul_pd(vhalf, xi2));
        __m512d dr = _mm512_sub_pd(_mm512_mul_pd(vhalf, xr1), _mm512_mul_pd(vhalf, xr2));
        __m512d di = _mm512_add_pd(_mm512_mul_pd(vhalf, xi1), _mm512_mul_pd(vhalf, xi2));
        __m512d vc = _mm512_set1_pd(ucos[k]), vs = _mm512_set1_pd(usin[k]);
        __m512d tr = _mm512_add_pd(_mm512_mul_pd(vs, dr), _mm512_mul_pd(vc, di));
        __m512d ti = _mm512_sub_pd(_mm512_mul_pd(vc, dr), _mm512_mul_pd(vs, di));
        _mm512_store_pd(ar + k * 8, _mm512_sub_pd(er, tr));
        _mm512_store_pd(ai + k * 8, _mm512_add_pd(ei, ti));
        _mm512_store_pd(ar + mk * 8, _mm512_add_pd(er, tr));
        _mm512_store_pd(ai + mk * 8, _mm512_sub_pd(ti, ei));
    }
#undef RT_PR1_VCHK
    ext_m |= _mm512_cmp_pd_mask(vfmax, _mm512_mul_pd(vfmin_nz, _mm512_set1_pd(0x1p447)), _CMP_GT_OQ);
    if (__builtin_expect(bad_m != 0, 0)) {
        *bad_out = 1;
        return;
    }
    if (__builtin_expect(ext_m != 0, 0)) {
        *extreme_out = 1;
        return;
    }
    /* 3. Pure vertical 8-frame Radix-4 / Radix-2 DIF Stockham IFFT (zero cross-lane shuffles!). */
    const double *st_tw = tw + 2 * M;
    int64_t s = 1, m = M;
    while (m >= 4) {
        int64_t q = m >> 2;
        for (int64_t j = 0; j < q; ++j) {
            __m512d w1r = _mm512_set1_pd(st_tw[0]), w1i = _mm512_set1_pd(st_tw[1]);
            __m512d w2r = _mm512_set1_pd(st_tw[2]), w2i = _mm512_set1_pd(st_tw[3]);
            __m512d w3r = _mm512_set1_pd(st_tw[4]), w3i = _mm512_set1_pd(st_tw[5]);
            st_tw += 6;
            int64_t i0b = j * s * 8, i1b = (j + q) * s * 8;
            int64_t i2b = (j + 2 * q) * s * 8, i3b = (j + 3 * q) * s * 8;
            int64_t o0b = (4 * j + 0) * s * 8, o1b = (4 * j + 1) * s * 8;
            int64_t o2b = (4 * j + 2) * s * 8, o3b = (4 * j + 3) * s * 8;
            if (j == 0) {
                for (int64_t kk = 0; kk < s * 8; kk += 8) {
                    __m512d a0r = _mm512_load_pd(ar + i0b + kk), a0i = _mm512_load_pd(ai + i0b + kk);
                    __m512d a1r = _mm512_load_pd(ar + i1b + kk), a1i = _mm512_load_pd(ai + i1b + kk);
                    __m512d a2r = _mm512_load_pd(ar + i2b + kk), a2i = _mm512_load_pd(ai + i2b + kk);
                    __m512d a3r = _mm512_load_pd(ar + i3b + kk), a3i = _mm512_load_pd(ai + i3b + kk);
                    __m512d t0r = _mm512_add_pd(a0r, a2r), t0i = _mm512_add_pd(a0i, a2i);
                    __m512d t1r = _mm512_sub_pd(a0r, a2r), t1i = _mm512_sub_pd(a0i, a2i);
                    __m512d t2r = _mm512_add_pd(a1r, a3r), t2i = _mm512_add_pd(a1i, a3i);
                    __m512d t3r = _mm512_sub_pd(a1r, a3r), t3i = _mm512_sub_pd(a1i, a3i);
                    _mm512_store_pd(br + o0b + kk, _mm512_add_pd(t0r, t2r));
                    _mm512_store_pd(bi + o0b + kk, _mm512_add_pd(t0i, t2i));
                    _mm512_store_pd(br + o1b + kk, _mm512_sub_pd(t1r, t3i));
                    _mm512_store_pd(bi + o1b + kk, _mm512_add_pd(t1i, t3r));
                    _mm512_store_pd(br + o2b + kk, _mm512_sub_pd(t0r, t2r));
                    _mm512_store_pd(bi + o2b + kk, _mm512_sub_pd(t0i, t2i));
                    _mm512_store_pd(br + o3b + kk, _mm512_add_pd(t1r, t3i));
                    _mm512_store_pd(bi + o3b + kk, _mm512_sub_pd(t1i, t3r));
                }
            } else {
                for (int64_t kk = 0; kk < s * 8; kk += 8) {
                    __m512d a0r = _mm512_load_pd(ar + i0b + kk), a0i = _mm512_load_pd(ai + i0b + kk);
                    __m512d a1r = _mm512_load_pd(ar + i1b + kk), a1i = _mm512_load_pd(ai + i1b + kk);
                    __m512d a2r = _mm512_load_pd(ar + i2b + kk), a2i = _mm512_load_pd(ai + i2b + kk);
                    __m512d a3r = _mm512_load_pd(ar + i3b + kk), a3i = _mm512_load_pd(ai + i3b + kk);
                    __m512d t0r = _mm512_add_pd(a0r, a2r), t0i = _mm512_add_pd(a0i, a2i);
                    __m512d t1r = _mm512_sub_pd(a0r, a2r), t1i = _mm512_sub_pd(a0i, a2i);
                    __m512d t2r = _mm512_add_pd(a1r, a3r), t2i = _mm512_add_pd(a1i, a3i);
                    __m512d t3r = _mm512_sub_pd(a1r, a3r), t3i = _mm512_sub_pd(a1i, a3i);
                    __m512d b1r = _mm512_sub_pd(t1r, t3i), b1i = _mm512_add_pd(t1i, t3r);
                    __m512d b2r = _mm512_sub_pd(t0r, t2r), b2i = _mm512_sub_pd(t0i, t2i);
                    __m512d b3r = _mm512_add_pd(t1r, t3i), b3i = _mm512_sub_pd(t1i, t3r);
                    _mm512_store_pd(br + o0b + kk, _mm512_add_pd(t0r, t2r));
                    _mm512_store_pd(bi + o0b + kk, _mm512_add_pd(t0i, t2i));
                    _mm512_store_pd(br + o1b + kk, _mm512_sub_pd(_mm512_mul_pd(b1r, w1r), _mm512_mul_pd(b1i, w1i)));
                    _mm512_store_pd(bi + o1b + kk, _mm512_add_pd(_mm512_mul_pd(b1r, w1i), _mm512_mul_pd(b1i, w1r)));
                    _mm512_store_pd(br + o2b + kk, _mm512_sub_pd(_mm512_mul_pd(b2r, w2r), _mm512_mul_pd(b2i, w2i)));
                    _mm512_store_pd(bi + o2b + kk, _mm512_add_pd(_mm512_mul_pd(b2r, w2i), _mm512_mul_pd(b2i, w2r)));
                    _mm512_store_pd(br + o3b + kk, _mm512_sub_pd(_mm512_mul_pd(b3r, w3r), _mm512_mul_pd(b3i, w3i)));
                    _mm512_store_pd(bi + o3b + kk, _mm512_add_pd(_mm512_mul_pd(b3r, w3i), _mm512_mul_pd(b3i, w3r)));
                }
            }
        }
        double *tr = ar, *ti = ai;
        ar = br;
        ai = bi;
        br = tr;
        bi = ti;
        s <<= 2;
        m >>= 2;
    }
    if (m == 2) {
        int64_t sh = s * 8;
        for (int64_t kk = 0; kk < sh; kk += 8) {
            __m512d a0r = _mm512_load_pd(ar + kk), a0i = _mm512_load_pd(ai + kk);
            __m512d a1r = _mm512_load_pd(ar + sh + kk), a1i = _mm512_load_pd(ai + sh + kk);
            _mm512_store_pd(br + kk, _mm512_add_pd(a0r, a1r));
            _mm512_store_pd(bi + kk, _mm512_add_pd(a0i, a1i));
            _mm512_store_pd(br + sh + kk, _mm512_sub_pd(a0r, a1r));
            _mm512_store_pd(bi + sh + kk, _mm512_sub_pd(a0i, a1i));
        }
        ar = br;
        ai = bi;
    }
    /* 4. Window + 8x8 transpose + interleave into the free ping-pong buffer, then OLA in strict
     * ascending frame order f = 0..7 (contiguous L1/L2 streams + bitwise thread-count determinism!). */
    double *tmp_f = (ar == bufA) ? bufB : bufA;
    const __m512i idx_lo = _mm512_setr_epi64(0, 1, 8, 9, 2, 3, 10, 11);
    const __m512i idx_hi = _mm512_setr_epi64(4, 5, 12, 13, 6, 7, 14, 15);
    for (int64_t n = 0; n < M; n += 8) {
        __m512d e0 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 0) * 8), _mm512_set1_pd(win_sc[2 * (n + 0)]));
        __m512d e1 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 1) * 8), _mm512_set1_pd(win_sc[2 * (n + 1)]));
        __m512d e2 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 2) * 8), _mm512_set1_pd(win_sc[2 * (n + 2)]));
        __m512d e3 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 3) * 8), _mm512_set1_pd(win_sc[2 * (n + 3)]));
        __m512d e4 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 4) * 8), _mm512_set1_pd(win_sc[2 * (n + 4)]));
        __m512d e5 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 5) * 8), _mm512_set1_pd(win_sc[2 * (n + 5)]));
        __m512d e6 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 6) * 8), _mm512_set1_pd(win_sc[2 * (n + 6)]));
        __m512d e7 = _mm512_mul_pd(_mm512_load_pd(ar + (n + 7) * 8), _mm512_set1_pd(win_sc[2 * (n + 7)]));
        RT_PR1_T8X8_PD(e0, e1, e2, e3, e4, e5, e6, e7);
        __m512d o0 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 0) * 8), _mm512_set1_pd(win_sc[2 * (n + 0) + 1]));
        __m512d o1 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 1) * 8), _mm512_set1_pd(win_sc[2 * (n + 1) + 1]));
        __m512d o2 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 2) * 8), _mm512_set1_pd(win_sc[2 * (n + 2) + 1]));
        __m512d o3 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 3) * 8), _mm512_set1_pd(win_sc[2 * (n + 3) + 1]));
        __m512d o4 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 4) * 8), _mm512_set1_pd(win_sc[2 * (n + 4) + 1]));
        __m512d o5 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 5) * 8), _mm512_set1_pd(win_sc[2 * (n + 5) + 1]));
        __m512d o6 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 6) * 8), _mm512_set1_pd(win_sc[2 * (n + 6) + 1]));
        __m512d o7 = _mm512_mul_pd(_mm512_load_pd(ai + (n + 7) * 8), _mm512_set1_pd(win_sc[2 * (n + 7) + 1]));
        RT_PR1_T8X8_PD(o0, o1, o2, o3, o4, o5, o6, o7);
        __m512d ev[8] = {e0, e1, e2, e3, e4, e5, e6, e7};
        __m512d od[8] = {o0, o1, o2, o3, o4, o5, o6, o7};
        int64_t off = 2 * n;
        for (int f = 0; f < 8; ++f) {
            __m512d lp = _mm512_unpacklo_pd(ev[f], od[f]);
            __m512d hp = _mm512_unpackhi_pd(ev[f], od[f]);
            double *td = tmp_f + (size_t)f * (size_t)n_fft + off;
            _mm512_store_pd(td, _mm512_permutex2var_pd(lp, idx_lo, hp));
            _mm512_store_pd(td + 8, _mm512_permutex2var_pd(lp, idx_hi, hp));
        }
    }
    for (int f = 0; f < 8; ++f) {
        const double *src = tmp_f + (size_t)f * (size_t)n_fft;
        double *dst = ola_base + ((f_start + f) * hop - base_pos);
        for (int64_t off = 0; off < n_fft; off += 8)
            _mm512_storeu_pd(dst + off, _mm512_add_pd(_mm512_loadu_pd(dst + off), _mm512_load_pd(src + off)));
        if (seam_ptrs && seam_ptrs[f]) memcpy(seam_ptrs[f], src, (size_t)n_fft * sizeof(double));
    }
}
#undef RT_PR1_T8X8_PD

static RT_PR1_AVX512_FN void rt_pr1_istft_norm_chunk_avx512(double *__restrict__ out, const double *__restrict__ src,
                                                            const double *__restrict__ inv_per, int64_t hop,
                                                            int64_t pos0, int64_t len, int *out_bad) {
    int64_t r = pos0 % hop;
    int64_t i = 0;
    __mmask8 bm = 0;
    while (i < len) {
        int64_t seg = hop - r;
        if (seg > len - i) seg = len - i;
        int64_t j = 0;
        for (; j + 8 <= seg; j += 8) {
            __m512d vs = _mm512_loadu_pd(src + i + j);
            __m512d vi = _mm512_loadu_pd(inv_per + r + j);
            __m512d vp = _mm512_mul_pd(vs, vi);
            bm |= _mm512_fpclass_pd_mask(vp, 0x99);
            _mm512_storeu_pd(out + i + j, vp);
        }
        for (; j < seg; ++j) {
            double v = src[i + j] * inv_per[r + j];
            if (!isfinite(v)) *out_bad = 1;
            out[i + j] = v;
        }
        i += seg;
        r = 0;
    }
    if (bm != 0) *out_bad = 1;
}
#endif

/* Pass 1: each worker zeroes its private OLA span and runs batched IRFFT + OLA on frames [f0, f1). */
static void rt_pr1_istft_pass1_worker(void *arg, int tid, int nt) {
    (void)nt;
    RtPr1IstftArgs *a = (RtPr1IstftArgs *)arg;
    if (tid >= a->pl.nt_eff) return;
    int64_t f0 = a->tabs.f0_t[tid], f1 = a->tabs.f1_t[tid];
    int64_t base = a->tabs.base_t[tid], end = a->tabs.end_t[tid];
    double *ola = a->ola_bufs[tid];
    memset(ola, 0, (size_t)(end - base) * sizeof(double));
    int64_t M = a->pl.M;
    double *bufA = a->fft_bufs[tid], *bufB = bufA + 16 * M;
    int bad = 0, ext = 0;
    int64_t f = f0;
#if RT_PR1_CAN_AVX512
    if (rt_pr1_has_avx512() && M >= 16) {
        for (; f + 8 <= f1; f += 8) {
            double *sp[8];
            bool any_s = false;
            if (a->seam_slot) {
                for (int u = 0; u < 8; ++u) {
                    int32_t sl = a->seam_slot[f + u];
                    sp[u] = sl >= 0 ? (a->seam_buf + (size_t)sl * (size_t)a->n_fft) : NULL;
                    if (sl >= 0) any_s = true;
                }
            }
            rt_pr1_istft_batch8_avx512(a->re, a->im, a->pl.n_bins, a->n_fft, a->hop, f, a->win_scaled, a->tw, bufA,
                                       bufB, ola, base, any_s ? sp : NULL, &bad, &ext);
            if (__builtin_expect(bad != 0, 0)) {
                a->bad_flags[tid] = 1;
                return;
            }
            if (__builtin_expect(ext != 0, 0)) {
                a->extreme_flags[tid] = 1;
                return;
            }
        }
    }
#endif
    for (; f < f1; ++f) {
        double *sd =
            (a->seam_slot && a->seam_slot[f] >= 0) ? (a->seam_buf + (size_t)a->seam_slot[f] * (size_t)a->n_fft) : NULL;
        rt_pr1_istft_frame_scalar(a->re + f * a->pl.n_bins, a->im + f * a->pl.n_bins, a->win_scaled, a->tw, a->n_fft,
                                  bufA, bufB, ola + (f * a->hop - base), sd, &bad, &ext);
        if (__builtin_expect(bad != 0, 0)) {
            a->bad_flags[tid] = 1;
            return;
        }
        if (__builtin_expect(ext != 0, 0)) {
            a->extreme_flags[tid] = 1;
            return;
        }
    }
    a->bad_flags[tid] = bad;
    a->extreme_flags[tid] = ext;
}

static inline void rt_pr1_istft_build_ps_tabs(const double *w, int64_t n_fft, int64_t hop, int64_t n_frames, int bc,
                                              double hi_cut, double *pref, double *suff, double *kpref, double *ksuff) {
    for (int64_t i = 0; i < n_fft; ++i) {
        double av = fabs(w[i]);
        double ws = (av > 0.0 && av <= hi_cut) ? (bc == 0 ? w[i] : ldexp(w[i], -bc)) : 0.0;
        double sq = ws * ws;
        pref[i] = (i >= hop) ? (pref[i - hop] + sq) : sq;
        kpref[i] = (i >= hop && ((i / hop) % n_frames) != 0) ? (kpref[i - hop] + sq) : sq;
    }
    for (int64_t i = n_fft - 1; i >= 0; --i) {
        double av = fabs(w[i]);
        double ws = (av > 0.0 && av <= hi_cut) ? (bc == 0 ? w[i] : ldexp(w[i], -bc)) : 0.0;
        double sq = ws * ws;
        suff[i] = (i + hop < n_fft) ? (suff[i + hop] + sq) : sq;
        ksuff[i] = (i + hop < n_fft && (((i / hop) + 1) % n_frames) != 0) ? (ksuff[i + hop] + sq) : sq;
    }
}

static inline double rt_pr1_istft_eval_nola(const Pr1IstftNolaSel *ns, const double *pref, const double *suff,
                                            const double *kpref, const double *ksuff, bool is_max) {
    if (ns->mode == 0) return pref[ns->tap_hi];
    if (ns->mode == 1) return suff[ns->tap_lo];
    if (ns->mode == 2) return kpref[ns->tap_hi];
    if (is_max) return ksuff[ns->tap_lo] > kpref[ns->tap_hi] ? ksuff[ns->tap_lo] : kpref[ns->tap_hi];
    return ksuff[ns->tap_lo] + kpref[ns->tap_hi];
}

static bool rt_pr1_istft_fill_edge_inv(RtCfoCtx *c, int64_t n_frames, int64_t n_fft, int64_t hop, int64_t raw_len,
                                       bool center, double wmax, const double *pref, const double *suff,
                                       const double *kpref, const double *ksuff, int64_t pos0, int64_t cnt,
                                       double *dst) {
    const double nola_sqrt = 3.1622776601683795e-6;
    for (int64_t i = 0; i < cnt; ++i) {
        int64_t pos = pos0 + i;
        int64_t fl = pos < n_fft ? 0 : (pos - n_fft + hop) / hop;
        int64_t fh = pos / hop;
        if (fh >= n_frames) fh = n_frames - 1;
        int64_t tap_lo = pos - fh * hop, tap_hi = pos - fl * hop;
        double e_norm = (tap_lo < hop) ? pref[tap_hi]
                        : (tap_hi >= n_fft - hop)
                            ? suff[tap_lo]
                            : (((tap_lo / hop) % n_frames) == 0 ? kpref[tap_hi] : (ksuff[tap_lo] + kpref[tap_hi]));
        if (e_norm > 0.0 && sqrt(e_norm) * wmax > nola_sqrt) {
            double iv = (1.0 / e_norm) / wmax;
            if (!isfinite(iv)) {
                rt_qd_scratch_trim(c->st);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 window energy overflow");
            }
            dst[i] = iv;
        } else if (!center && (pos == 0 || pos == raw_len - 1) && e_norm == 0.0) {
            dst[i] = 0.0;
        } else {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated");
        }
    }
    return true;
}

static void rt_pr1_istft_pass2_worker(void *arg, int tid, int nt) {
    RtPr1IstftArgs *a = (RtPr1IstftArgs *)arg;
    Pr1Range rg = rt_pr1_range(a->pl.eff_len, tid, nt);
    if (rg.r0 >= rg.r1) return;
    bool use_avx512 = rt_pr1_has_avx512();
    int obad = 0;
    int64_t pos = a->pl.trim + rg.r0, pos_end = a->pl.trim + rg.r1;
    while (pos < pos_end) {
        Pr1IstftSeg sg = {0};
        (void)pr1_as_istft_pass2_seg((const uint8_t *)&a->tabs, (int64_t)sizeof(a->tabs), a->pl.nt_eff, pos, pos_end,
                                     a->pl.int_lo, a->pl.int_hi, (uint8_t *)&sg, (int64_t)sizeof(sg));
        int64_t seg = sg.next_chg - pos;
        double *dst = a->out + (pos - a->pl.trim);
        if (sg.ncov == 1 && sg.is_int) {
            const double *src = a->ola_bufs[sg.cover0] + (pos - a->tabs.base_t[sg.cover0]);
#if RT_PR1_CAN_AVX512
            if (use_avx512 && seg >= 8) {
                rt_pr1_istft_norm_chunk_avx512(dst, src, a->inv_per, a->hop, pos, seg, &obad);
            } else
#else
            (void)use_avx512;
#endif
            {
                int64_t r = pos % a->hop;
                for (int64_t i = 0; i < seg; ++i) {
                    double v = src[i] * a->inv_per[r];
                    if (!isfinite(v)) obad = 1;
                    dst[i] = v;
                    if (++r == a->hop) r = 0;
                }
            }
        } else if (sg.ncov == 1) {
            const double *src = a->ola_bufs[sg.cover0] + (pos - a->tabs.base_t[sg.cover0]);
            for (int64_t i = 0; i < seg; ++i) {
                int64_t p = pos + i;
                double inv = (p < a->pl.int_lo) ? a->inv_left[p - a->pl.trim] : a->inv_right[p - a->pl.int_hi];
                double v = src[i] * inv;
                if (!isfinite(v)) obad = 1;
                dst[i] = v;
            }
        } else {
            for (int64_t i = 0; i < seg; ++i) {
                int64_t p = pos + i;
                int64_t fl = p < a->n_fft ? 0 : (p - a->n_fft + a->hop) / a->hop;
                int64_t fh = p / a->hop;
                if (fh >= a->pl.n_frames) fh = a->pl.n_frames - 1;
                double acc = 0.0;
                for (int64_t ff = fl; ff <= fh; ++ff) {
                    int32_t sl = a->seam_slot[ff];
                    acc += a->seam_buf[(size_t)sl * (size_t)a->n_fft + (size_t)(p - ff * a->hop)];
                }
                double inv = (p >= a->pl.int_lo && p < a->pl.int_hi)
                                 ? a->inv_per[p % a->hop]
                                 : (p < a->pl.int_lo ? a->inv_left[p - a->pl.trim] : a->inv_right[p - a->pl.int_hi]);
                double v = acc * inv;
                if (!isfinite(v)) obad = 1;
                dst[i] = v;
            }
        }
        pos = sg.next_chg;
    }
    a->out_bad_flags[tid] = obad;
}

static bool rt_pr1_istft_safe_extreme(RtCfoCtx *c, const double *re, const double *im, const double *wsrc,
                                      int64_t win_sz, int64_t n_frames, int64_t n_bins, int64_t n_fft, int64_t hop,
                                      int64_t raw_len, int64_t trim, int64_t eff_len, bool center, const double *tw) {
    const int OLA_NB = 64;
    Pr1IstftExtPlan ep = {0};
    if (pr1_as_istft_ext_plan(n_fft, win_sz, n_bins, eff_len, (uint8_t *)&ep, (int64_t)sizeof(ep)) != PR1_OK)
        return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 extreme scratch OOM");
    int64_t M = ep.M;
    uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, (size_t)ep.total_bytes);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 extreme scratch OOM");
    double *p = (double *)(void *)(((uintptr_t)scr + 63u) & ~(uintptr_t)63u);
    double *wpad = p, *mpref = p + n_fft, *btabs = p + 5 * n_fft;
    double *bufA = btabs + 20 * n_fft, *bufB = bufA + 2 * M, *re_b = bufB + 2 * M, *im_b = re_b + n_bins;
    double *eloc = im_b + n_bins, *ola_b = eloc + eff_len;
    int32_t *ew_arr = (int32_t *)(void *)(((uintptr_t)(ola_b + (int64_t)OLA_NB * eff_len) + 63u) & ~(uintptr_t)63u);
    memset(ola_b, 0, (size_t)((int64_t)OLA_NB * eff_len) * sizeof(double));
    (void)pr1_as_istft_ext_build_max_tabs((const uint8_t *)wsrc, win_sz * 8, win_sz, n_fft, hop, n_frames,
                                          (uint8_t *)wpad, n_fft * 8, (uint8_t *)mpref, 4 * n_fft * 8);
    for (int b = 0; b < 5; ++b) {
        int bc = -960 + 480 * b;
        double *bt = btabs + (int64_t)b * 4 * n_fft;
        rt_pr1_istft_build_ps_tabs(wpad, n_fft, hop, n_frames, bc, bc + 280 <= 1023 ? ldexp(1.0, bc + 280) : DBL_MAX,
                                   bt, bt + n_fft, bt + 2 * n_fft, bt + 3 * n_fft);
    }
    const double nola_sqrt = 3.1622776601683795e-6;
    for (int64_t i = 0; i < eff_len; ++i) {
        int64_t pos = trim + i;
        Pr1IstftNolaSel ns = {0};
        (void)pr1_as_istft_nola_sel(n_frames, n_fft, hop, pos, (uint8_t *)&ns, (int64_t)sizeof(ns));
        double sp = rt_pr1_istft_eval_nola(&ns, mpref, mpref + n_fft, mpref + 2 * n_fft, mpref + 3 * n_fft, true);
        uint64_t sp_bits = 0;
        memcpy(&sp_bits, &sp, sizeof(sp_bits));
        Pr1IstftExtBand eb_info = {0};
        double e_l = 0.0;
        if (pr1_as_istft_ext_nola_band((int64_t)sp_bits, (uint8_t *)&eb_info, (int64_t)sizeof(eb_info)) > 0) {
            const double *bt = btabs + eb_info.band * 4 * n_fft;
            double eb = rt_pr1_istft_eval_nola(&ns, bt, bt + n_fft, bt + 2 * n_fft, bt + 3 * n_fft, false);
            e_l = ldexp(eb, (int)(2 * (eb_info.bc - eb_info.ew)));
        }
        if (e_l > 0.0 && (eb_info.ew > -18 || sqrt(e_l) * ldexp(1.0, (int)eb_info.ew) > nola_sqrt)) {
            eloc[i] = e_l;
            ew_arr[i] = (int32_t)eb_info.ew;
        } else if (!center && (pos == 0 || pos == raw_len - 1) && e_l == 0.0) {
            eloc[i] = 0.0;
            ew_arr[i] = 0;
        } else {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated");
        }
    }
    double inv_m = 1.0 / (double)M;
    int64_t min_nz_bits = rt_pr1_fp_daz_active() ? INT64_C(0x0010000000000000) : INT64_C(1);
    for (int64_t f = 0; f < n_frames; ++f) {
        const double *rf = re + f * n_bins, *imf = im + f * n_bins;
        Pr1IstftFrameScan fs = {0};
        int64_t fsc = pr1_as_istft_ext_scan_frame((const uint8_t *)rf, n_bins * 8, (const uint8_t *)imf, n_bins * 8,
                                                  n_bins, min_nz_bits, (uint8_t *)&fs, (int64_t)sizeof(fs));
        if (fsc < 0) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite spectrum");
        }
        if (fsc == 0) continue;
        int64_t fbase = f * hop;
        uint64_t hi_cap_bits = UINT64_C(0x7FF0000000000000);
        for (int band = 0; band < 7; ++band) {
            Pr1IstftMaskOut mo = {0};
            if (pr1_as_istft_ext_band_mask((const uint8_t *)rf, n_bins * 8, (const uint8_t *)imf, n_bins * 8, n_bins,
                                           fs.multi_band, (int64_t)fs.fmax_bits, (int64_t)hi_cap_bits, min_nz_bits,
                                           (uint8_t *)re_b, n_bins * 8, (uint8_t *)im_b, n_bins * 8, (uint8_t *)&mo,
                                           (int64_t)sizeof(mo)) <= 0)
                break;
            double s_in = 0.0;
            memcpy(&s_in, &mo.s_in_bits, sizeof(s_in));
            int bad = 0;
            double *ar = NULL, *ai = NULL;
            rt_pr1_istft_irfft_core(fs.multi_band ? re_b : rf, fs.multi_band ? im_b : imf, s_in, tw, n_fft, bufA, bufB,
                                    &ar, &ai, &bad, NULL);
            if (bad) {
                rt_qd_scratch_trim(c->st);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite spectrum");
            }
            for (int64_t n = 0; n < M; ++n) {
                double xs[2] = {ar[n] * inv_m, ai[n] * inv_m};
                for (int u = 0; u < 2; ++u) {
                    int64_t j = 2 * n + u, pos = fbase + j;
                    if (pos < trim || pos >= trim + eff_len) continue;
                    int64_t idx = pos - trim;
                    if (eloc[idx] == 0.0 || wpad[j] == 0.0 || xs[u] == 0.0) continue;
                    int we = ilogb(wpad[j]);
                    double tm = xs[u] * ldexp(wpad[j], -we);
                    if (tm == 0.0) continue;
                    int te = ilogb(tm), true_e = ((int)mo.fe + we) - 2 * (int)ew_arr[idx] + te;
                    if (true_e < -1144) continue;
                    int bi = (true_e + 1144) / 52;
                    if (bi < 0) bi = 0;
                    if (bi >= OLA_NB) bi = OLA_NB - 1;
                    ola_b[idx * OLA_NB + bi] += ldexp(ldexp(tm, -te), true_e - (-1144 + 52 * bi));
                }
            }
            if (!fs.multi_band || mo.lo_cut_bits <= (uint64_t)min_nz_bits) break;
            hi_cap_bits = mo.lo_cut_bits;
        }
    }
    RtSlot *out = rt_cfo_alloc_out(c, DT_F64, eff_len);
    if (!out) {
        rt_qd_scratch_trim(c->st);
        return false;
    }
    double *dst = (double *)out->host_ptr;
    for (int64_t i = 0; i < eff_len; ++i) {
        if (eloc[i] == 0.0) {
            dst[i] = 0.0;
            continue;
        }
        const double *ob = ola_b + i * OLA_NB;
        double acc_m = 0.0;
        int acc_e = 0;
        for (int bi = OLA_NB - 1; bi >= 0; --bi) {
            if (ob[bi] == 0.0) continue;
            int bc = -1144 + 52 * bi;
            if (acc_m == 0.0) {
                int be = ilogb(ob[bi]);
                acc_m = ldexp(ob[bi], -be);
                acc_e = bc + be;
            } else {
                if (bc - acc_e > -1074) acc_m += ldexp(ob[bi], bc - acc_e);
                if (acc_m == 0.0) acc_e = 0;
                else {
                    int ae = ilogb(acc_m);
                    acc_m = ldexp(acc_m, -ae);
                    acc_e += ae;
                }
            }
        }
        double v = acc_m == 0.0 ? 0.0 : ldexp(acc_m / eloc[i], acc_e);
        if (!isfinite(v)) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 output overflow");
        }
        dst[i] = v;
    }
    rt_qd_scratch_trim(c->st);
    return true;
}

static bool rt_cfo_istft_f64(RtCfoCtx *c) {
    if (c->ntoks != 8) return rt_cfo_fail(c, "ERR_PARSE", "CPU_ISTFT_F64 expects re im win n_fft hop center out_len");
    RtSlot *res = NULL, *ims = NULL, *ws = NULL;
    int64_t v[4];
    if (!rt_cfo_ref(c, 1, &res) || !rt_cfo_ref(c, 2, &ims) || !rt_cfo_ref(c, 3, &ws) ||
        !rt_pr1_parse_i64s(c, 4, 4, v, "bad CPU_ISTFT_F64 args"))
        return false;
    int64_t dts = (int64_t)res->dtype | ((int64_t)ims->dtype << 8) | ((int64_t)ws->dtype << 16);
    int pnt = rt_pr1_pool_nt_hint(&c->st->pool);
    RtPr1IstftArgs a;
    memset(&a, 0, sizeof(a));
    int64_t rc =
        pr1_as_istft_plan((const uint8_t *)v, 32, dts, res->numel, ims->numel, ws->numel, pnt, (uint8_t *)&a.pl,
                          (int64_t)sizeof(a.pl), (uint8_t *)&a.tabs, (int64_t)sizeof(a.tabs));
    if (rc != PR1_OK)
        return rt_pr1_plan_fail(c, rc, "CPU_ISTFT_F64 requires f64 slots", "invalid CPU_ISTFT_F64 parameters",
                                "CPU_ISTFT_F64 scratch OOM");
    int64_t n_fft = v[0], hop = v[1], center = v[2], win_sz = ws->numel;
    if (!rt_pr1_istft_ensure_tw(c->st, n_fft)) return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 twiddle OOM");
    if (a.pl.nt_eff > 1 || a.pl.nt2 > 1) {
        rt_pool_init(&c->st->pool);
        if (c->st->pool.nthreads < pnt &&
            pr1_as_istft_plan((const uint8_t *)v, 32, dts, res->numel, ims->numel, ws->numel, c->st->pool.nthreads,
                              (uint8_t *)&a.pl, (int64_t)sizeof(a.pl), (uint8_t *)&a.tabs,
                              (int64_t)sizeof(a.tabs)) != PR1_OK)
            return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 scratch OOM");
    }
    uint8_t *scr = (uint8_t *)rt_qd_scratch(c->st, (size_t)a.pl.total_scratch);
    if (!scr) return rt_cfo_fail(c, "ERR_OOM", "CPU_ISTFT_F64 scratch OOM");
    double *p = (double *)(void *)(((uintptr_t)scr + 63u) & ~(uintptr_t)63u);
    double *win_norm = p, *win_sc = p + n_fft, *pref = p + 2 * n_fft, *suff = p + 3 * n_fft;
    double *kpref = p + 4 * n_fft, *ksuff = p + 5 * n_fft, *inv_per = p + 6 * n_fft;
    double *inv_left = inv_per + hop, *inv_right = inv_left + a.pl.left_n;
    p = inv_right + a.pl.right_n;
    const double *wsrc = (const double *)ws->host_ptr;
    Pr1IstftWinScan wsc = {0};
    int64_t wrc = pr1_as_istft_scan_win((const uint8_t *)wsrc, win_sz * 8, win_sz,
                                        rt_pr1_fp_daz_active() ? INT64_C(0x0010000000000000) : INT64_C(1),
                                        (uint8_t *)&wsc, (int64_t)sizeof(wsc));
    if (wrc < 0) {
        rt_qd_scratch_trim(c->st);
        return rt_cfo_fail(c, "ERR_INVALID_ARG",
                           wrc == -2 ? "CPU_ISTFT_F64 zero window energy" : "CPU_ISTFT_F64 non-finite window");
    }
    double wmax = 0.0, wmin_pos = DBL_MAX;
    memcpy(&wmax, &wsc.wmax_bits, sizeof(wmax));
    memcpy(&wmin_pos, &wsc.wmin_pos_bits, sizeof(wmin_pos));
    if (wrc == 1 || (wmin_pos < DBL_MAX && !(wmax / wmin_pos <= 1.0e100))) {
        return rt_pr1_istft_safe_extreme(c, (const double *)res->host_ptr, (const double *)ims->host_ptr, wsrc, win_sz,
                                         a.pl.n_frames, a.pl.n_bins, n_fft, hop, a.pl.raw_len, a.pl.trim, a.pl.eff_len,
                                         center != 0, c->st->istft_tw_buf);
    }
    memset(win_norm, 0, (size_t)n_fft * sizeof(double));
    double inv_m = 1.0 / (double)a.pl.M;
    for (int64_t i = 0; i < win_sz; ++i) win_norm[a.pl.wpad_l + i] = wsrc[i] / wmax;
    for (int64_t i = 0; i < n_fft; ++i) win_sc[i] = win_norm[i] * inv_m;
    rt_pr1_istft_build_ps_tabs(win_norm, n_fft, hop, a.pl.n_frames, 0, DBL_MAX, pref, suff, kpref, ksuff);
    const double nola_sqrt = 3.1622776601683795e-6;
    for (int64_t r = 0; r < hop; ++r) inv_per[r] = 0.0;
    if (a.pl.int_hi > a.pl.int_lo) {
        int64_t ncheck = (a.pl.int_hi - a.pl.int_lo) < hop ? (a.pl.int_hi - a.pl.int_lo) : hop;
        for (int64_t k = 0; k < ncheck; ++k) {
            int64_t r = (a.pl.int_lo + k) % hop;
            double e_norm = (r < n_fft) ? suff[r] : 0.0;
            if (!(e_norm > 0.0 && sqrt(e_norm) * wmax > nola_sqrt)) {
                rt_qd_scratch_trim(c->st);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 NOLA violated");
            }
            double iv = (1.0 / e_norm) / wmax;
            if (!isfinite(iv)) {
                rt_qd_scratch_trim(c->st);
                return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 window energy overflow");
            }
            inv_per[r] = iv;
        }
    }
    if (!rt_pr1_istft_fill_edge_inv(c, a.pl.n_frames, n_fft, hop, a.pl.raw_len, center != 0, wmax, pref, suff, kpref,
                                    ksuff, a.pl.trim, a.pl.left_n, inv_left) ||
        !rt_pr1_istft_fill_edge_inv(c, a.pl.n_frames, n_fft, hop, a.pl.raw_len, center != 0, wmax, pref, suff, kpref,
                                    ksuff, a.pl.int_hi, a.pl.right_n, inv_right))
        return false;
    a.re = (const double *)res->host_ptr;
    a.im = (const double *)ims->host_ptr;
    a.win_scaled = win_sc;
    a.tw = c->st->istft_tw_buf;
    a.inv_per = inv_per;
    a.inv_left = inv_left;
    a.inv_right = inv_right;
    a.n_fft = n_fft;
    a.hop = hop;
    for (int t = 0; t < (int)a.pl.nt_eff; ++t) {
        p = (double *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        a.fft_bufs[t] = p;
        p += a.pl.fft_per_t;
        p = (double *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        a.ola_bufs[t] = p;
        p += (size_t)(a.tabs.end_t[t] - a.tabs.base_t[t]);
    }
    if (a.pl.nt_eff > 1 && a.pl.n_seam_frames > 0) {
        p = (double *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        a.seam_buf = p;
        p += (size_t)a.pl.n_seam_frames * (size_t)n_fft;
        a.seam_slot = (int32_t *)(void *)(((uintptr_t)p + 63u) & ~(uintptr_t)63u);
        (void)pr1_as_istft_fill_seam_slots((const uint8_t *)&a.pl, (int64_t)sizeof(a.pl), (const uint8_t *)&a.tabs,
                                           (int64_t)sizeof(a.tabs), (uint8_t *)a.seam_slot, a.pl.n_frames * 4);
    }
    if (a.pl.nt_eff > 1) rt_pool_run(&c->st->pool, (int)a.pl.nt_eff, rt_pr1_istft_pass1_worker, &a);
    else rt_pr1_istft_pass1_worker(&a, 0, 1);
    bool any_extreme = false;
    for (int t = 0; t < (int)a.pl.nt_eff; ++t) {
        if (a.bad_flags[t]) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 non-finite spectrum");
        }
        if (a.extreme_flags[t]) any_extreme = true;
    }
    if (__builtin_expect(any_extreme, 0)) {
        return rt_pr1_istft_safe_extreme(c, (const double *)res->host_ptr, (const double *)ims->host_ptr, wsrc, win_sz,
                                         a.pl.n_frames, a.pl.n_bins, n_fft, hop, a.pl.raw_len, a.pl.trim, a.pl.eff_len,
                                         center != 0, c->st->istft_tw_buf);
    }
    RtSlot *out = rt_cfo_alloc_out(c, DT_F64, a.pl.eff_len);
    if (!out) {
        rt_qd_scratch_trim(c->st);
        return false;
    }
    a.out = (double *)out->host_ptr;
    int nt2 = (int)a.pl.nt2;
    if (nt2 > 1) rt_pool_run(&c->st->pool, nt2, rt_pr1_istft_pass2_worker, &a);
    else rt_pr1_istft_pass2_worker(&a, 0, 1);
    for (int t = 0; t < nt2; ++t) {
        if (a.out_bad_flags[t]) {
            rt_qd_scratch_trim(c->st);
            return rt_cfo_fail(c, "ERR_INVALID_ARG", "CPU_ISTFT_F64 output overflow");
        }
    }
    rt_qd_scratch_trim(c->st);
    return true;
}

#endif
