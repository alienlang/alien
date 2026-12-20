#ifndef ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H
#define ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H

/* -------------------------------------------------------------------------
 * Zero-Python Native CUDA Driver PTX Runtime:
 *   - Fused BF16 (sm_80/sm_90) & FP8 e4m3/e5m2 (sm_89/sm_90 native MMA +
 *     sm_80 bit-exact OFP8->BF16 Tensor Core fallback) Jagged Multi-Head
 *     Attention Forward & Deterministic Zero-Atomic Backward (FlashAttention-2
 *     Softmax Full/Causal + HSTU SiLU Full/Causal + GQA + Cross-Attn, D=32/64/128).
 *   - Fused jagged_dense_bmm (X_jag @ Y_dense -> O_jag, optional trans_y & silu)
 *     and jagged_jagged_bmm (X_jag^T @ Y_jag -> O_dense, exact dY backward).
 *   - Vectorized 128-bit FP8 (e4m3fn / e5m2) <-> BF16 quantize / dequantize.
 *
 * Build-time PTX overlay (rt_cuda_jagged_bmm_attn_ptx.h) is emitted by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_jagged_bmm_attn.aln.
 * All kernels verified 0-spill / 0-stack on sm_80, sm_89, and sm_90.
 * Static 2D grids (gx, gy, 1) are 100% CUDA-Graph-capturable (zero host sync).
 * ------------------------------------------------------------------------- */

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#if defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER) && !defined(ALIEN_ML_HAVE_GENERATED_PTX)
#error "Standalone jagged BMM/Attn tests require -DALIEN_ML_HAVE_GENERATED_PTX and -I<ptx-overlay-dir> (run ext/ml/kernels/emit_ml_ptx.aln --only jagged-bmm-attn)"
#endif

#define RT_JAG_CUDA_EINVAL ((CUresult)1)

typedef enum {
    RT_JAG_DT_BF16 = 0,
    RT_JAG_DT_E4M3 = 1,
    RT_JAG_DT_E5M2 = 2,
    RT_JAG_DT_F32  = 3
} RtJagDtype;

typedef enum {
    RT_JAG_ATTN_SOFTMAX_FULL   = 0,
    RT_JAG_ATTN_SOFTMAX_CAUSAL = 1,
    RT_JAG_ATTN_HSTU_FULL      = 2,
    RT_JAG_ATTN_HSTU_CAUSAL    = 3
} RtJagAttnMode;

typedef struct {
    CUmodule mod_sm80;
    CUmodule mod_sm89;
    int cc_major;
    int cc_minor;
    bool has_sm89;
    bool initialized;
    /* Quant / Dequant [0=e4m3, 1=e5m2] */
    CUfunction fn_quant[2];
    CUfunction fn_dequant[2];
    /* jagged_dense_bmm */
    CUfunction fn_jdbmm_bf16_ty0;
    CUfunction fn_jdbmm_bf16_ty1;
    CUfunction fn_jdbmm_bf16_silu;
    CUfunction fn_jdbmm_e4m3_bf16_ty0;
    CUfunction fn_jdbmm_e4m3_bf16_ty1;
    CUfunction fn_jdbmm_e4m3_e4m3_ty0;
    CUfunction fn_jdbmm_e5m2_bf16_ty0;
    /* jagged_jagged_bmm */
    CUfunction fn_jjbmm_bf16_bf16;
    CUfunction fn_jjbmm_bf16_f32;
    CUfunction fn_jjbmm_e4m3_e4m3_bf16;
    CUfunction fn_jjbmm_e4m3_e5m2_f32;
    /* Jagged Attention [di: 0=D32, 1=D64, 2=D128] */
    CUfunction fn_attn_fwd_bf16[3];
    CUfunction fn_attn_fwd_e4m3_bf16[3];
    CUfunction fn_attn_fwd_e4m3_e4m3[3];
    CUfunction fn_attn_bwd_delta_bf16[3];
    CUfunction fn_attn_bwd_delta_e5m2[3];
    CUfunction fn_attn_bwd_dq_bf16[3];
    CUfunction fn_attn_bwd_dq_fp8[3];
    CUfunction fn_attn_bwd_dkv_bf16[3];
    CUfunction fn_attn_bwd_dkv_fp8[3];
} RtJagBmmAttnState;

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_jagged_bmm_attn_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_jagged_bmm_attn*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_jagged_bmm_attn_ptx.h"
#endif

static inline int rt_cuda_jag_dim_idx(int head_dim) {
    if (head_dim == 32) return 0;
    if (head_dim == 64) return 1;
    if (head_dim == 128) return 2;
    return -1;
}

static inline void rt_cuda_jag_bmm_attn_free(RtState *st, RtJagBmmAttnState *js) {
    if (!js) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        if (js->mod_sm89) (void)st->cu.cuModuleUnload(js->mod_sm89);
        if (js->mod_sm80) (void)st->cu.cuModuleUnload(js->mod_sm80);
    } else if (cap_blocked) {
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
        if (js->mod_sm89) (void)rt_cublas_defer_stuck_handle((void *)js->mod_sm89);
        if (js->mod_sm80) (void)rt_cublas_defer_stuck_handle((void *)js->mod_sm80);
#elif !defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER)
#error "rt_cublas.h must be included before rt_cuda_jagged_bmm_attn.h"
#endif
    }
    memset(js, 0, sizeof(*js));
}

static inline bool rt_cuda_jag_bmm_attn_init(RtState *st, RtJagBmmAttnState *js, char *errbuf, size_t errsz) {
    if (!st || !js || !st->is_cuda || !st->cu.loaded) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: CUDA runtime not initialized");
        return false;
    }
    if (js->initialized) return true;
    if (st->cu.is_capturing) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: call init before CGRAPH_BEGIN");
        return false;
    }
    memset(js, 0, sizeof(*js));
    int maj = 8, min_cc = 0;
    if (st->cu.cuDeviceGetAttribute) {
        (void)st->cu.cuDeviceGetAttribute(&maj, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76 /* COMPUTE_CAPABILITY_MINOR */, st->cu.dev);
    }
    js->cc_major = maj;
    js->cc_minor = min_cc;
    js->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);

#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: built without generated PTX overlay");
    rt_cuda_jag_bmm_attn_free(st, js);
    return false;
#else
    CUresult r = st->cu.cuModuleLoadDataEx(&js->mod_sm80, RT_CUDA_JAG_BMM_ATTN_SM80_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: sm_80 module load failed (%d)", (int)r);
        rt_cuda_jag_bmm_attn_free(st, js);
        return false;
    }
    if (js->has_sm89) {
        r = st->cu.cuModuleLoadDataEx(&js->mod_sm89, RT_CUDA_JAG_BMM_ATTN_SM89_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {
            js->mod_sm89 = NULL;
            js->has_sm89 = false;
        }
    }

    CUmodule m80 = js->mod_sm80;
    CUmodule mfp = js->has_sm89 ? js->mod_sm89 : js->mod_sm80;
    const char *fp_s = js->has_sm89 ? "sm_89" : "sm_80";
    bool ok = true;
    char kname[128];

    snprintf(kname, sizeof(kname), "alien_fp8_quant_e4m3_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_quant[0], mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_fp8_quant_e5m2_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_quant[1], mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_fp8_dequant_e4m3_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_dequant[0], mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_fp8_dequant_e5m2_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_dequant[1], mfp, kname) == CUDA_SUCCESS);

    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_bf16_ty0, m80, "alien_jag_dense_bmm_bf16_bf16_ty0_b0_none_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_bf16_ty1, m80, "alien_jag_dense_bmm_bf16_bf16_ty1_b0_none_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_bf16_silu, m80, "alien_jag_dense_bmm_bf16_bf16_ty0_b0_silu_sm_80") == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_dense_bmm_e4m3_bf16_ty0_b0_none_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e4m3_bf16_ty0, mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_dense_bmm_e4m3_bf16_ty1_b0_none_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e4m3_bf16_ty1, mfp, kname) == CUDA_SUCCESS);
    if (js->has_sm89) {
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e4m3_e4m3_ty0, mfp, "alien_jag_dense_bmm_e4m3_e4m3_ty0_b0_none_sm_89") == CUDA_SUCCESS);
    }
    snprintf(kname, sizeof(kname), "alien_jag_dense_bmm_e5m2_bf16_ty0_b0_none_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jdbmm_e5m2_bf16_ty0, mfp, kname) == CUDA_SUCCESS);

    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_bf16_bf16, m80, "alien_jag_jagged_bmm_bf16_bf16_bf16_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_bf16_f32, m80, "alien_jag_jagged_bmm_bf16_bf16_f32_sm_80") == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_jagged_bmm_e4m3_e4m3_bf16_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_e4m3_e4m3_bf16, mfp, kname) == CUDA_SUCCESS);
    snprintf(kname, sizeof(kname), "alien_jag_jagged_bmm_e4m3_e5m2_f32_%s", fp_s);
    ok = ok && (st->cu.cuModuleGetFunction(&js->fn_jjbmm_e4m3_e5m2_f32, mfp, kname) == CUDA_SUCCESS);

    static const int dims[3] = {32, 64, 128};
    for (int di = 0; di < 3; ++di) {
        int d = dims[di];
        snprintf(kname, sizeof(kname), "alien_jag_attn_fwd_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_fwd_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_fwd_e4m3_bf16_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_fwd_e4m3_bf16[di], mfp, kname) == CUDA_SUCCESS);
        if (js->has_sm89) {
            snprintf(kname, sizeof(kname), "alien_jag_attn_fwd_e4m3_e4m3_d%d_sm_89", d);
            ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_fwd_e4m3_e4m3[di], mfp, kname) == CUDA_SUCCESS);
        }
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_delta_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_delta_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_delta_bf16_e5m2_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_delta_e5m2[di], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dq_bf16_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dq_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dq_e4m3_e5m2_bf16_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dq_fp8[di], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dkv_bf16_bf16_bf16_d%d_sm_80", d);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dkv_bf16[di], m80, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_jag_attn_bwd_dkv_e4m3_e5m2_bf16_d%d_%s", d, fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&js->fn_attn_bwd_dkv_fp8[di], mfp, kname) == CUDA_SUCCESS);
    }
    if (!ok) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "jag_bmm_attn: cuModuleGetFunction failed");
        rt_cuda_jag_bmm_attn_free(st, js);
        return false;
    }
    js->initialized = true;
    return true;
#endif
}

static inline CUresult rt_cuda_jag_fp8_quant_bf16(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype fp8_dt,
    CUdeviceptr x_bf16, CUdeviceptr y_fp8, int64_t n, float inv_scale
) {
    if (!st || !js || !js->initialized || (fp8_dt != RT_JAG_DT_E4M3 && fp8_dt != RT_JAG_DT_E5M2))
        return RT_JAG_CUDA_EINVAL;
    if (n <= 0) return CUDA_SUCCESS;
    CUfunction fn = js->fn_quant[fp8_dt == RT_JAG_DT_E5M2 ? 1 : 0];
    int64_t g64 = (n / 2048) + ((n % 2048) != 0);
    if (g64 < 1) g64 = 1;
    if (g64 > 16384) g64 = 16384;
    unsigned int gx = (unsigned int)g64;
    void *args[] = { &x_bf16, &y_fp8, &n, &inv_scale };
    return st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

static inline CUresult rt_cuda_jag_fp8_dequant_bf16(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype fp8_dt,
    CUdeviceptr x_fp8, CUdeviceptr y_bf16, int64_t n, float scale
) {
    if (!st || !js || !js->initialized || (fp8_dt != RT_JAG_DT_E4M3 && fp8_dt != RT_JAG_DT_E5M2))
        return RT_JAG_CUDA_EINVAL;
    if (n <= 0) return CUDA_SUCCESS;
    CUfunction fn = js->fn_dequant[fp8_dt == RT_JAG_DT_E5M2 ? 1 : 0];
    int64_t g64 = (n / 2048) + ((n % 2048) != 0);
    if (g64 < 1) g64 = 1;
    if (g64 > 16384) g64 = 16384;
    unsigned int gx = (unsigned int)g64;
    void *args[] = { &x_fp8, &y_bf16, &n, &scale };
    return st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

static inline CUresult rt_cuda_jag_dense_bmm(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype in_dt, RtJagDtype out_dt,
    bool trans_y, bool silu_epilogue,
    CUdeviceptr x_jag, CUdeviceptr y_dense, CUdeviceptr offsets_i32, CUdeviceptr out_jag,
    int64_t B, int64_t total_L, int64_t max_L, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale
) {
    if (!st || !js || !js->initialized || K < 0) return RT_JAG_CUDA_EINVAL;
    /* K == 0 still launches: an empty reduction must write zero rows, not leave out_jag stale. */
    if (B <= 0 || total_L <= 0 || max_L <= 0 || N <= 0) return CUDA_SUCCESS;
    CUfunction fn = NULL;
    if (in_dt == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16) {
        if (silu_epilogue && !trans_y) fn = js->fn_jdbmm_bf16_silu;
        else if (!silu_epilogue) fn = trans_y ? js->fn_jdbmm_bf16_ty1 : js->fn_jdbmm_bf16_ty0;
    } else if (in_dt == RT_JAG_DT_E4M3 && !silu_epilogue) {
        if (out_dt == RT_JAG_DT_BF16) fn = trans_y ? js->fn_jdbmm_e4m3_bf16_ty1 : js->fn_jdbmm_e4m3_bf16_ty0;
        else if (out_dt == RT_JAG_DT_E4M3 && !trans_y) fn = js->fn_jdbmm_e4m3_e4m3_ty0;
    } else if (in_dt == RT_JAG_DT_E5M2 && out_dt == RT_JAG_DT_BF16 && !trans_y && !silu_epilogue) {
        fn = js->fn_jdbmm_e5m2_bf16_ty0;
    }
    if (!fn) return RT_JAG_CUDA_EINVAL;
    int64_t nt = (N / 64) + ((N % 64) != 0);
    int64_t mt = (max_L / 64) + ((max_L % 64) != 0);
    if (nt > 0x7FFFFFFFLL / B || mt > 65535LL) return RT_JAG_CUDA_EINVAL;
    void *args[] = { &x_jag, &y_dense, &offsets_i32, &out_jag, &B, &total_L, &K, &N, &ab_scale, &out_inv_scale };
    return st->cu.cuLaunchKernel(fn, (unsigned int)(B * nt), (unsigned int)mt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

static inline CUresult rt_cuda_jag_jagged_bmm(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype dt_a, RtJagDtype dt_b, RtJagDtype out_dt,
    CUdeviceptr x_jag, CUdeviceptr y_jag, CUdeviceptr offsets_i32, CUdeviceptr out_dense,
    int64_t B, int64_t total_L, int64_t K, int64_t N, float ab_scale, float out_inv_scale
) {
    if (!st || !js || !js->initialized || total_L < 0) return RT_JAG_CUDA_EINVAL;
    if (B <= 0 || K <= 0 || N <= 0) return CUDA_SUCCESS;
    CUfunction fn = NULL;
    if (dt_a == RT_JAG_DT_BF16 && dt_b == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16) fn = js->fn_jjbmm_bf16_bf16;
    else if (dt_a == RT_JAG_DT_BF16 && dt_b == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_F32) fn = js->fn_jjbmm_bf16_f32;
    else if (dt_a == RT_JAG_DT_E4M3 && dt_b == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_BF16) fn = js->fn_jjbmm_e4m3_e4m3_bf16;
    else if (dt_a == RT_JAG_DT_E4M3 && dt_b == RT_JAG_DT_E5M2 && out_dt == RT_JAG_DT_F32) fn = js->fn_jjbmm_e4m3_e5m2_f32;
    if (!fn) return RT_JAG_CUDA_EINVAL;
    int64_t nt = (N / 64) + ((N % 64) != 0);
    int64_t kt = (K / 64) + ((K % 64) != 0);
    if (nt > 0x7FFFFFFFLL / B || kt > 65535LL) return RT_JAG_CUDA_EINVAL;
    void *args[] = { &x_jag, &y_jag, &offsets_i32, &out_dense, &B, &total_L, &K, &N, &ab_scale, &out_inv_scale };
    return st->cu.cuLaunchKernel(fn, (unsigned int)(B * nt), (unsigned int)kt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

/* Note: rows outside all [cu_q[b], cu_q[b+1]) / [cu_k[b], cu_k[b+1]) ranges are untouched;
 * callers with gapped offsets should zero-initialize output/grad buffers before launch. */
static inline CUresult rt_cuda_jag_attn_fwd(
    RtState *st, const RtJagBmmAttnState *js, RtJagDtype in_dt, RtJagDtype out_dt, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr out, CUdeviceptr lse_f32_or_zero,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, RtJagAttnMode mode
) {
    int di = rt_cuda_jag_dim_idx(head_dim);
    if (!st || !js || !js->initialized || di < 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 ||
        total_k < 0 || (unsigned)mode > 3u)
        return RT_JAG_CUDA_EINVAL;
    if (B <= 0 || total_q <= 0 || max_q <= 0) return CUDA_SUCCESS;
    CUfunction fn = NULL;
    if (in_dt == RT_JAG_DT_BF16 && out_dt == RT_JAG_DT_BF16) fn = js->fn_attn_fwd_bf16[di];
    else if (in_dt == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_BF16) fn = js->fn_attn_fwd_e4m3_bf16[di];
    else if (in_dt == RT_JAG_DT_E4M3 && out_dt == RT_JAG_DT_E4M3) fn = js->fn_attn_fwd_e4m3_e4m3[di];
    if (!fn) return RT_JAG_CUDA_EINVAL;
    int64_t qt = (max_q / 64) + ((max_q % 64) != 0);
    if (H > 0x7FFFFFFFLL / B || qt > 65535LL) return RT_JAG_CUDA_EINVAL;
    int32_t m_i32 = (int32_t)mode;
    void *args[] = {
        &q, &k, &v, &cu_q, &cu_k, &out, &lse_f32_or_zero,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    };
    return st->cu.cuLaunchKernel(fn, (unsigned int)(B * H), (unsigned int)qt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

static inline CUresult rt_cuda_jag_attn_bwd(
    RtState *st, const RtJagBmmAttnState *js, bool fp8_e4m3_e5m2, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out_bf16, CUdeviceptr dout,
    CUdeviceptr lse_f32, CUdeviceptr delta_f32, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr dq_bf16, CUdeviceptr dk_bf16, CUdeviceptr dv_bf16,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t max_k, int64_t H, int64_t H_kv,
    float qk_scale, float dp_scale, float dq_scale, float dk_scale, float dv_scale, float o_do_scale,
    RtJagAttnMode mode
) {
    int di = rt_cuda_jag_dim_idx(head_dim);
    if (!st || !js || !js->initialized || di < 0 || H <= 0 || H_kv <= 0 || (H % H_kv) != 0 || (unsigned)mode > 3u)
        return RT_JAG_CUDA_EINVAL;
    if (B <= 0) return CUDA_SUCCESS;
    int32_t m_i32 = (int32_t)mode;
    /* Validate all kernel grid bounds up front so an EINVAL never leaves partial work queued on the stream. */
    unsigned int gx_d = 0u;
    int64_t qt = 0, kvt = 0;
    if ((m_i32 & 2) == 0 && total_q > 0) {
        if (total_q > (INT64_MAX - 7) / H) return RT_JAG_CUDA_EINVAL;
        int64_t rows = total_q * H;
        int64_t g64 = (rows / 8) + ((rows % 8) != 0);
        gx_d = (g64 > 65535LL) ? 65535u : (g64 < 1LL ? 1u : (unsigned int)g64);
    }
    if (total_q > 0 && max_q > 0) {
        qt = (max_q / 64) + ((max_q % 64) != 0);
        if (H > 0x7FFFFFFFLL / B || qt > 65535LL) return RT_JAG_CUDA_EINVAL;
    }
    if (total_k > 0 && max_k > 0) {
        int64_t bc = (head_dim == 128) ? 32 : 64;
        kvt = (max_k / bc) + ((max_k % bc) != 0);
        if (H_kv > 0x7FFFFFFFLL / B || kvt > 65535LL) return RT_JAG_CUDA_EINVAL;
    }
    CUresult r = CUDA_SUCCESS;
    if ((m_i32 & 2) == 0 && total_q > 0) {
        CUfunction fdel = fp8_e4m3_e5m2 ? js->fn_attn_bwd_delta_e5m2[di] : js->fn_attn_bwd_delta_bf16[di];
        void *a_del[] = { &out_bf16, &dout, &delta_f32, &total_q, &H, &o_do_scale };
        r = st->cu.cuLaunchKernel(fdel, gx_d, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, a_del, NULL);
        if (r != CUDA_SUCCESS) return r;
    }
    if (total_q > 0 && max_q > 0) {
        CUfunction fdq = fp8_e4m3_e5m2 ? js->fn_attn_bwd_dq_fp8[di] : js->fn_attn_bwd_dq_bf16[di];
        void *a_dq[] = {
            &q, &k, &v, &dout, &lse_f32, &delta_f32, &cu_q, &cu_k, &dq_bf16,
            &B, &total_q, &total_k, &H, &H_kv, &qk_scale, &dp_scale, &dq_scale, &m_i32
        };
        r = st->cu.cuLaunchKernel(fdq, (unsigned int)(B * H), (unsigned int)qt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, a_dq, NULL);
        if (r != CUDA_SUCCESS) return r;
    }
    if (total_k > 0 && max_k > 0) {
        CUfunction fdkv = fp8_e4m3_e5m2 ? js->fn_attn_bwd_dkv_fp8[di] : js->fn_attn_bwd_dkv_bf16[di];
        void *a_dkv[] = {
            &q, &k, &v, &dout, &lse_f32, &delta_f32, &cu_q, &cu_k, &dk_bf16, &dv_bf16,
            &B, &total_q, &total_k, &H, &H_kv, &qk_scale, &dp_scale, &dk_scale, &dv_scale, &m_i32
        };
        r = st->cu.cuLaunchKernel(fdkv, (unsigned int)(B * H_kv), (unsigned int)kvt, 1u, 128u, 1u, 1u, 0u, st->cu.stream, a_dkv, NULL);
        if (r != CUDA_SUCCESS) return r;
    }
    return CUDA_SUCCESS;
}

#endif /* ALIEN_ML_RT_CUDA_JAGGED_BMM_ATTN_H */
