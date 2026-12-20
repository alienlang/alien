/* C11 CUDA Driver runtime wrapper for Fused SwishLN / RMSNorm + FP8.
 * Build-time PTX overlay (rt_cuda_swish_ln_ptx.h) is emitted by ext/ml/kernels/emit_ml_ptx.aln
 * from Pure-Alien emitter ext/ml/kernels/emit_swish_ln.aln.
 *
 * Self-contained zero-Python C11 CUDA Driver runtime for:
 *   - Fused SwishLN / SiLU-LayerNorm / SwishRMSNorm Forward & Deterministic Backward
 *   - Optional residual add, optional BF16/F32 outputs, optional fused FP8 E4M3/E5M2 quantization
 *     (static/delayed scaling with CTA-reduced global amax, or single-pass dynamic per-row scaling)
 *   - Register-resident single-pass BF16 fast paths for D in {256, 384, 512, 1024, 2048, 4096}
 *     + arbitrary-D / unaligned-pointer generic paths for BF16 & F32
 *   - Auto-dispatches native HW FP8 cvt (sm_89/sm_90/sm_100) vs bit-exact SW OFP8 (sm_80)
 *   - 100% static CUDA-Graph-capturable launches, 0 spills / 0 stack across sm_80/sm_89/sm_90.
 */
#ifndef ALIEN_ML_RT_CUDA_SWISH_LN_H
#define ALIEN_ML_RT_CUDA_SWISH_LN_H

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#ifndef RT_SWISHLN_CUDA_EINVAL
#define RT_SWISHLN_CUDA_EINVAL ((CUresult)1)
#endif

typedef enum {
    RT_SWISHLN_SILU_LN   = 0, /* y = SiLU(LayerNorm(x + res))            */
    RT_SWISHLN_GATED_LN  = 1, /* y = (x + res) * sigmoid(LayerNorm(x+r)) */
    RT_SWISHLN_SILU_RMS  = 2, /* y = SiLU(RMSNorm(x + res))              */
    RT_SWISHLN_GATED_RMS = 3  /* y = (x + res) * sigmoid(RMSNorm(x+r))   */
} RtSwishLnMode;

typedef struct {
    CUmodule mod_sm80;
    CUmodule mod_sm89;
    int cc_major;
    int cc_minor;
    bool has_sm89;
    bool initialized;
    /* Fast BF16 single-pass [0=256, 1=384, 2=512, 3=1024, 4=2048, 5=4096] */
    CUfunction fn_fwd_bf16_fast[6];
    CUfunction fn_bwd_dx_bf16_fast[6];
    /* Generic arbitrary-D [0=bf16, 1=f32] */
    CUfunction fn_fwd_gen[2];
    CUfunction fn_bwd_dx_gen[2];
    /* Deterministic 2-stage dwdb [0=bf16, 1=f32] */
    CUfunction fn_bwd_dwdb_s1[2];
    CUfunction fn_bwd_dwdb_s2[2]; /* [0=f32 out, 1=bf16 out] */
} RtSwishLnState;

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_swish_ln_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_swish_ln*.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_swish_ln_ptx.h"
#endif

static inline int rt_cuda_swish_ln_fast_idx(int64_t D) {
    switch (D) {
        case 256:  return 0;
        case 384:  return 1;
        case 512:  return 2;
        case 1024: return 3;
        case 2048: return 4;
        case 4096: return 5;
        default:   return -1;
    }
}

static inline void rt_cuda_swish_ln_free(RtState *st, RtSwishLnState *ss) {
    if (!ss) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        if (ss->mod_sm89) (void)st->cu.cuModuleUnload(ss->mod_sm89);
        if (ss->mod_sm80) (void)st->cu.cuModuleUnload(ss->mod_sm80);
    } else if (cap_blocked) {
        if (ss->mod_sm89) (void)rt_cublas_defer_stuck_handle((void *)ss->mod_sm89);
        if (ss->mod_sm80) (void)rt_cublas_defer_stuck_handle((void *)ss->mod_sm80);
    }
    memset(ss, 0, sizeof(*ss));
}

/* Initialize once BEFORE CGRAPH_BEGIN (cuModuleLoadDataEx is disallowed during capture). */
static inline bool rt_cuda_swish_ln_init(RtState *st, RtSwishLnState *ss, char *errbuf, size_t errsz) {
    if (!st || !ss || !st->cu.loaded || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: CUDA driver not initialized");
        return false;
    }
    if (st->cu.is_capturing) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: call init before CGRAPH_BEGIN");
        return false;
    }
    memset(ss, 0, sizeof(*ss));
    int maj = 8, min_cc = 0;
    if (st->cu.cuDeviceGetAttribute) {
        (void)st->cu.cuDeviceGetAttribute(&maj, 75 /* COMPUTE_CAPABILITY_MAJOR */, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76 /* COMPUTE_CAPABILITY_MINOR */, st->cu.dev);
    }
    ss->cc_major = maj;
    ss->cc_minor = min_cc;
    ss->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);

#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: built without generated PTX overlay");
    rt_cuda_swish_ln_free(st, ss);
    return false;
#else
    CUresult r = st->cu.cuModuleLoadDataEx(&ss->mod_sm80, RT_CUDA_SWISH_LN_SM80_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: sm_80 module load failed (%d)", (int)r);
        rt_cuda_swish_ln_free(st, ss);
        return false;
    }
    if (ss->has_sm89) {
        r = st->cu.cuModuleLoadDataEx(&ss->mod_sm89, RT_CUDA_SWISH_LN_SM89_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {
            ss->mod_sm89 = NULL;
            ss->has_sm89 = false;
        }
    }

    CUmodule m80 = ss->mod_sm80;
    CUmodule mfp = ss->has_sm89 ? ss->mod_sm89 : ss->mod_sm80;
    const char *fp_s = ss->has_sm89 ? "sm_89" : "sm_80";
    bool ok = true;
    char kname[128];

    static const int widths[6] = {256, 384, 512, 1024, 2048, 4096};
    for (int i = 0; i < 6; ++i) {
        snprintf(kname, sizeof(kname), "alien_swishln_fwd_bf16_d%d_%s", widths[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_fwd_bf16_fast[i], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_swishln_bwd_dx_bf16_d%d_%s", widths[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dx_bf16_fast[i], mfp, kname) == CUDA_SUCCESS);
    }
    static const char *dts[2] = {"bf16", "f32"};
    for (int i = 0; i < 2; ++i) {
        snprintf(kname, sizeof(kname), "alien_swishln_fwd_%s_generic_%s", dts[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_fwd_gen[i], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_swishln_bwd_dx_%s_generic_%s", dts[i], fp_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dx_gen[i], mfp, kname) == CUDA_SUCCESS);
        snprintf(kname, sizeof(kname), "alien_swishln_bwd_dwdb_s1_%s_sm_80", dts[i]);
        ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dwdb_s1[i], m80, kname) == CUDA_SUCCESS);
    }
    ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dwdb_s2[0], m80, "alien_swishln_bwd_dwdb_s2_f32_sm_80") == CUDA_SUCCESS);
    ok = ok && (st->cu.cuModuleGetFunction(&ss->fn_bwd_dwdb_s2[1], m80, "alien_swishln_bwd_dwdb_s2_bf16_sm_80") == CUDA_SUCCESS);

    if (!ok) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "swish_ln: missing kernel symbol");
        rt_cuda_swish_ln_free(st, ss);
        return false;
    }
    ss->initialized = true;
    return true;
#endif
}

/* Fused SwishLN / RMSNorm Forward (+ optional residual, BF16/F32 out, FP8 E4M3 quant + amax).
 * - If fp8_inv_scale > 0.0f: static/delayed scaling using fp8_inv_scale.
 * - If fp8_inv_scale <= 0.0f: dynamic per-row scaling (writes scale_r to row_scale_f32 if non-zero).
 * - Caller must zero global_amax_u32 (uint32_t) before launch if non-zero.
 */
static inline CUresult rt_cuda_swish_ln_fwd(
    RtState *st, const RtSwishLnState *ss, bool is_f32, bool wb_is_f32,
    CUdeviceptr x, CUdeviceptr res_or_zero, CUdeviceptr gamma_or_zero, CUdeviceptr beta_or_zero,
    CUdeviceptr res_out_or_zero, CUdeviceptr y_out_or_zero, CUdeviceptr y_fp8_or_zero,
    CUdeviceptr mean_f32_or_zero, CUdeviceptr rstd_f32_or_zero,
    CUdeviceptr row_scale_f32_or_zero, CUdeviceptr global_amax_u32_or_zero,
    int64_t M, int64_t D, float eps, float fp8_inv_scale, RtSwishLnMode mode
) {
    if (!st || !ss || !ss->initialized || !x || D < 0 || M < 0 || !(eps > 0.0f) || !isfinite(eps) ||
        !isfinite(fp8_inv_scale) || fp8_inv_scale < 0.0f || (unsigned)mode > 3u)
        return RT_SWISHLN_CUDA_EINVAL;
    /* Natural element alignment validation to prevent sticky CUDA_ERROR_MISALIGNED_ADDRESS. */
    uint64_t data_al = is_f32 ? 3ULL : 1ULL;
    uint64_t wb_al = wb_is_f32 ? 3ULL : 1ULL;
    if ((((uint64_t)x | (uint64_t)res_or_zero | (uint64_t)res_out_or_zero | (uint64_t)y_out_or_zero) & data_al) != 0ULL ||
        (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_al) != 0ULL ||
        (((uint64_t)mean_f32_or_zero | (uint64_t)rstd_f32_or_zero | (uint64_t)row_scale_f32_or_zero | (uint64_t)global_amax_u32_or_zero) & 3ULL) != 0ULL)
        return RT_SWISHLN_CUDA_EINVAL;
    if (M == 0 || D == 0) return CUDA_SUCCESS;

    int32_t m_i32 = (int32_t)mode;
    int32_t wb_i32 = wb_is_f32 ? 1 : 0;
    int fi = is_f32 ? -1 : rt_cuda_swish_ln_fast_idx(D);
    if (fi >= 0) {
        uint64_t align_mask = (D == 384) ? 7ULL : 15ULL;
        uint64_t wb_mask = wb_is_f32 ? 15ULL : 7ULL;
        uint64_t fp8_mask = (D == 384) ? 3ULL : 7ULL;
        bool aligned =
            (((uint64_t)x | (uint64_t)res_or_zero | (uint64_t)res_out_or_zero | (uint64_t)y_out_or_zero) & align_mask) == 0ULL &&
            (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_mask) == 0ULL &&
            (((uint64_t)y_fp8_or_zero) & fp8_mask) == 0ULL;
        if (aligned) {
            int64_t g64 = (D <= 1024) ? ((M / 8) + ((M % 8) != 0)) : M;
            unsigned int gx = (g64 > 65535LL) ? 65535u : (g64 < 1LL ? 1u : (unsigned int)g64);
            void *args[] = {
                &x, &res_or_zero, &gamma_or_zero, &beta_or_zero, &res_out_or_zero,
                &y_out_or_zero, &y_fp8_or_zero, &mean_f32_or_zero, &rstd_f32_or_zero,
                &row_scale_f32_or_zero, &global_amax_u32_or_zero,
                &M, &eps, &fp8_inv_scale, &m_i32, &wb_i32
            };
            return st->cu.cuLaunchKernel(ss->fn_fwd_bf16_fast[fi], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
        }
    }
    unsigned int gx = (M > 65535LL) ? 65535u : (unsigned int)M;
    void *args[] = {
        &x, &res_or_zero, &gamma_or_zero, &beta_or_zero, &res_out_or_zero,
        &y_out_or_zero, &y_fp8_or_zero, &mean_f32_or_zero, &rstd_f32_or_zero,
        &row_scale_f32_or_zero, &global_amax_u32_or_zero,
        &M, &D, &eps, &fp8_inv_scale, &m_i32, &wb_i32
    };
    return st->cu.cuLaunchKernel(ss->fn_fwd_gen[is_f32 ? 1 : 0], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

/* Fused SwishLN / RMSNorm Backward dX (+ optional fused E5M2 grad quant & amax). */
static inline CUresult rt_cuda_swish_ln_bwd_dx(
    RtState *st, const RtSwishLnState *ss, bool is_f32, bool wb_is_f32,
    CUdeviceptr dy, CUdeviceptr x_in, CUdeviceptr gamma_or_zero, CUdeviceptr beta_or_zero,
    CUdeviceptr mean_f32_or_zero, CUdeviceptr rstd_f32,
    CUdeviceptr dx_out_or_zero, CUdeviceptr dx_e5m2_or_zero,
    CUdeviceptr row_scale_f32_or_zero, CUdeviceptr global_amax_u32_or_zero,
    int64_t M, int64_t D, float fp8_inv_scale, RtSwishLnMode mode
) {
    if (!st || !ss || !ss->initialized || !dy || !x_in || !rstd_f32 || D < 0 || M < 0 ||
        !isfinite(fp8_inv_scale) || fp8_inv_scale < 0.0f || (unsigned)mode > 3u || (((int)mode & 2) == 0 && !mean_f32_or_zero))
        return RT_SWISHLN_CUDA_EINVAL;
    uint64_t data_al = is_f32 ? 3ULL : 1ULL;
    uint64_t wb_al = wb_is_f32 ? 3ULL : 1ULL;
    if ((((uint64_t)dy | (uint64_t)x_in | (uint64_t)dx_out_or_zero) & data_al) != 0ULL ||
        (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_al) != 0ULL ||
        (((uint64_t)mean_f32_or_zero | (uint64_t)rstd_f32 | (uint64_t)row_scale_f32_or_zero | (uint64_t)global_amax_u32_or_zero) & 3ULL) != 0ULL)
        return RT_SWISHLN_CUDA_EINVAL;
    if (M == 0 || D == 0) return CUDA_SUCCESS;

    int32_t m_i32 = (int32_t)mode;
    int32_t wb_i32 = wb_is_f32 ? 1 : 0;
    int fi = is_f32 ? -1 : rt_cuda_swish_ln_fast_idx(D);
    if (fi >= 0) {
        uint64_t align_mask = (D == 384) ? 7ULL : 15ULL;
        uint64_t wb_mask = wb_is_f32 ? 15ULL : 7ULL;
        uint64_t fp8_mask = (D == 384) ? 3ULL : 7ULL;
        bool aligned =
            (((uint64_t)dy | (uint64_t)x_in | (uint64_t)dx_out_or_zero) & align_mask) == 0ULL &&
            (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_mask) == 0ULL &&
            (((uint64_t)dx_e5m2_or_zero) & fp8_mask) == 0ULL;
        if (aligned) {
            int64_t g64 = (D <= 1024) ? ((M / 8) + ((M % 8) != 0)) : M;
            unsigned int gx = (g64 > 65535LL) ? 65535u : (g64 < 1LL ? 1u : (unsigned int)g64);
            void *args[] = {
                &dy, &x_in, &gamma_or_zero, &beta_or_zero, &mean_f32_or_zero, &rstd_f32,
                &dx_out_or_zero, &dx_e5m2_or_zero, &row_scale_f32_or_zero, &global_amax_u32_or_zero,
                &M, &fp8_inv_scale, &m_i32, &wb_i32
            };
            return st->cu.cuLaunchKernel(ss->fn_bwd_dx_bf16_fast[fi], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
        }
    }
    unsigned int gx = (M > 65535LL) ? 65535u : (unsigned int)M;
    void *args[] = {
        &dy, &x_in, &gamma_or_zero, &beta_or_zero, &mean_f32_or_zero, &rstd_f32,
        &dx_out_or_zero, &dx_e5m2_or_zero, &row_scale_f32_or_zero, &global_amax_u32_or_zero,
        &M, &D, &fp8_inv_scale, &m_i32, &wb_i32
    };
    return st->cu.cuLaunchKernel(ss->fn_bwd_dx_gen[is_f32 ? 1 : 0], gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, args, NULL);
}

/* Deterministic 2-stage backward dGamma / dBeta.
 * Caller must supply scratch buffers part_dg_f32 / part_db_f32 with at least (tiles * D) float elements
 * (each 4B-aligned) when dgamma_or_zero / dbeta_or_zero are non-zero. */
static inline CUresult rt_cuda_swish_ln_bwd_dwdb(
    RtState *st, const RtSwishLnState *ss, bool is_f32, bool wb_is_f32, bool out_is_bf16,
    CUdeviceptr dy, CUdeviceptr x_in, CUdeviceptr gamma_or_zero, CUdeviceptr beta_or_zero,
    CUdeviceptr mean_f32_or_zero, CUdeviceptr rstd_f32,
    CUdeviceptr part_dg_f32, CUdeviceptr part_db_f32,
    CUdeviceptr dgamma_or_zero, CUdeviceptr dbeta_or_zero,
    int64_t M, int64_t D, int64_t tiles, RtSwishLnMode mode
) {
    if (!st || !ss || !ss->initialized || !dy || !x_in || !rstd_f32 || D < 0 || M < 0 ||
        tiles <= 0 || tiles > 65535LL || (unsigned)mode > 3u || (((int)mode & 2) == 0 && !mean_f32_or_zero) ||
        (dgamma_or_zero && !part_dg_f32) || (dbeta_or_zero && !part_db_f32))
        return RT_SWISHLN_CUDA_EINVAL;
    uint64_t data_al = is_f32 ? 3ULL : 1ULL;
    uint64_t wb_al = wb_is_f32 ? 3ULL : 1ULL;
    uint64_t out_al = out_is_bf16 ? 1ULL : 3ULL;
    if ((((uint64_t)dy | (uint64_t)x_in) & data_al) != 0ULL ||
        (((uint64_t)gamma_or_zero | (uint64_t)beta_or_zero) & wb_al) != 0ULL ||
        (((uint64_t)dgamma_or_zero | (uint64_t)dbeta_or_zero) & out_al) != 0ULL ||
        (((uint64_t)mean_f32_or_zero | (uint64_t)rstd_f32 | (uint64_t)part_dg_f32 | (uint64_t)part_db_f32) & 3ULL) != 0ULL)
        return RT_SWISHLN_CUDA_EINVAL;
    if (D == 0 || (!dgamma_or_zero && !dbeta_or_zero)) return CUDA_SUCCESS;
    int64_t gx1 = (D / 32) + ((D % 32) != 0);
    int64_t gx2 = (D / 256) + ((D % 256) != 0);
    if (gx1 > 0x7FFFFFFFLL || gx2 > 0x7FFFFFFFLL) return RT_SWISHLN_CUDA_EINVAL;
    int32_t m_i32 = (int32_t)mode;
    int32_t wb_i32 = wb_is_f32 ? 1 : 0;
    void *a1[] = { &dy, &x_in, &gamma_or_zero, &beta_or_zero, &mean_f32_or_zero, &rstd_f32, &part_dg_f32, &part_db_f32, &M, &D, &m_i32, &wb_i32 };
    CUresult r = st->cu.cuLaunchKernel(ss->fn_bwd_dwdb_s1[is_f32 ? 1 : 0], (unsigned int)gx1, (unsigned int)tiles, 1u, 128u, 1u, 1u, 0u, st->cu.stream, a1, NULL);
    if (r != CUDA_SUCCESS) return r;
    void *a2[] = { &part_dg_f32, &part_db_f32, &dgamma_or_zero, &dbeta_or_zero, &D, &tiles };
    return st->cu.cuLaunchKernel(ss->fn_bwd_dwdb_s2[out_is_bf16 ? 1 : 0], (unsigned int)gx2, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, a2, NULL);
}

#endif /* ALIEN_ML_RT_CUDA_SWISH_LN_H */
