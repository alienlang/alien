/* C11 CUDA Driver runtime wrapper for Hopper sm_90a WGMMA+TMA & sm_80/sm_89 fallbacks.
 * Build-time PTX overlay (rt_cuda_sm90a_wgmma_ptx.h) is emitted by ext/ml/kernels/emit_ml_ptx.aln
 * from Pure-Alien emitter ext/ml/kernels/emit_sm90a_wgmma.aln.
 *
 * Self-contained zero-Python C11 CUDA Driver runtime for:
 *   - P1: Hopper sm_90a WGMMA + 3D-TMA Fused Jagged Attention (D in {64, 128, 192, 256},
 *         BF16 & FP8 E4M3, Softmax & HSTU SiLU, GQA, Cross-Attn)
 *   - P1.5: Hopper sm_90a Persistent Grouped FP8/BF16 WGMMA + 2D/3D-TMA GEMM
 *           (MoE Routed Experts & Jagged-Dense BMM, dynamic offsets, fused bias & relu/silu/gelu)
 *   - Strict architecture gating:
 *       * cc == 9.0 (Hopper): loads sm_90a WGMMA+TMA (falls back cleanly if pointer misaligned)
 *       * cc == 8.9 or cc >= 10.0 (Ada / Blackwell): loads sm_89 native FP8 m16n8k32 fallback
 *       * cc == 8.0 (Ampere): loads sm_80 BF16 / bit-exact SW OFP8 fallback
 *   - 0 spills / 0 stack across sm_80, sm_89, and sm_90a; 100% CUDA-Graph-capturable.
 */
#ifndef ALIEN_ML_RT_CUDA_SM90A_WGMMA_H
#define ALIEN_ML_RT_CUDA_SM90A_WGMMA_H

#ifndef ALIEN_ML_RT_COMMON_H
#include "rt_common.h"
#endif

#include <dlfcn.h>
#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef RT_SM90_CUDA_EINVAL
#define RT_SM90_CUDA_EINVAL ((CUresult)1)
#endif
#ifndef RT_SM90_CUDA_INELIGIBLE
#define RT_SM90_CUDA_INELIGIBLE ((CUresult)-1)
#endif

/* Exact CUDA 12.x CUtensorMap ABI (128 bytes, 64B-aligned) verified against cuda.h. */
typedef struct __attribute__((aligned(64))) {
    uint64_t opaque[16];
} RtCuTensorMap;

enum {
    RT_TMAP_DT_UINT8    = 0,
    RT_TMAP_DT_BFLOAT16 = 9,
    RT_TMAP_INTERLEAVE_NONE = 0,
    RT_TMAP_SWIZZLE_NONE = 0,
    RT_TMAP_SWIZZLE_64B  = 2,
    RT_TMAP_SWIZZLE_128B = 3,
    RT_TMAP_L2_128B      = 2,
    RT_TMAP_OOB_NONE     = 0,
    RT_CU_FUNC_ATTR_MAX_DYN_SMEM = 8,
    RT_CU_DEV_ATTR_MULTIPROC_COUNT = 16
};

typedef CUresult (*RtCuTensorMapEncodeTiledFn)(
    void *tensorMap, int tensorDataType, uint32_t tensorRank, void *globalAddress,
    const uint64_t *globalDim, const uint64_t *globalStrides, const uint32_t *boxDim,
    const uint32_t *elementStrides, int interleave, int swizzle, int l2Promotion, int oobFill
);
typedef CUresult (*RtCuFuncSetAttributeFn)(CUfunction hfunc, int attrib, int value);

#include "rt_cuda_hopper_soc.h"

typedef enum {
    RT_SM90_DT_BF16 = 0,
    RT_SM90_DT_E4M3 = 1,
    RT_SM90_DT_F32  = 2
} RtSm90Dtype;

typedef enum {
    RT_SM90_ATTN_SOFTMAX_FULL   = 0,
    RT_SM90_ATTN_SOFTMAX_CAUSAL = 1,
    RT_SM90_ATTN_HSTU_FULL      = 2,
    RT_SM90_ATTN_HSTU_CAUSAL    = 3
} RtSm90AttnMode;

typedef enum {
    RT_SM90_EP_NONE = 0,
    RT_SM90_EP_RELU = 1,
    RT_SM90_EP_SILU = 2,
    RT_SM90_EP_GELU = 3
} RtSm90Epilogue;

typedef struct {
    CUmodule mod_sm90a;
    CUmodule mod_fb; /* sm_89 on cc>=8.9, sm_80 on cc==8.0 */
    void *cu_lib;    /* owned dlopen handle released on free */
    RtCuTensorMapEncodeTiledFn fn_tmap_encode;
    RtCuFuncSetAttributeFn fn_set_attr;
    int cc_major;
    int cc_minor;
    int num_sms;
    bool has_sm90a;
    bool has_sm89;
    bool initialized;
    /* Attn fwd: [0=bf16->bf16, 1=e4m3->bf16, 2=e4m3->e4m3][0=64, 1=128, 2=192, 3=256] */
    CUfunction fn_attn_90a[3][4];
    CUfunction fn_attn_fb[3][4];
    /* Grouped GEMM: [0=bf16->bf16, 1=bf16->f32, 2=e4m3->bf16, 3=e4m3->f32, 4=e4m3->e4m3] */
    CUfunction fn_ggemm_90a[5];
    CUfunction fn_ggemm_fb[5];
    RtHopperSoc90a hsoc;
} RtSm90WgmmaState;

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_sm90a_wgmma_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_sm90a_wgmma*.aln). */
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error "rt_cuda_sm90a_wgmma.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_sm90a_wgmma_ptx.h"
#endif

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
typedef struct {
    uint64_t kind;
    uint64_t flags;
    uint64_t in_dt;
    uint64_t out_dt;
    uint64_t p[7];
    int64_t d[7];
} RtSm90W4eReq;

typedef struct {
    uint64_t mode;
    uint64_t ti;
    uint64_t di;
    uint64_t tdt;
    uint64_t swz0;
    uint64_t swz1;
    uint64_t gx;
    uint64_t gy;
    uint64_t bx;
    uint64_t smem;
    uint64_t fb_gx;
    uint64_t fb_gy;
    uint64_t fb_bx;
    uint64_t fb_smem;
    uint64_t aux[4];
} RtSm90W4ePlan;

_Static_assert(sizeof(RtSm90W4eReq) == 144u && offsetof(RtSm90W4eReq, p) == 32u &&
               offsetof(RtSm90W4eReq, d) == 88u, "Sm90Req ABI pin");
_Static_assert(sizeof(RtSm90W4ePlan) == 144u && offsetof(RtSm90W4ePlan, gx) == 48u &&
               offsetof(RtSm90W4ePlan, fb_gx) == 80u && offsetof(RtSm90W4ePlan, aux) == 112u,
               "Sm90Plan ABI pin");

extern int64_t w4e_as_sm90_smem(int64_t kind, int64_t flag, int64_t hd);
extern int64_t w4e_as_sm90_plan_jagged(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4e_as_sm90_plan_dense(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4e_as_sm90_plan_ggemm(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);

static inline int rt_sm90_attn_smem(bool is_fp8, int head_dim) {
    return (int)w4e_as_sm90_smem(1, is_fp8 ? 1 : 0, head_dim);
}

static inline int rt_sm90_ggemm_smem(void) {
    return (int)w4e_as_sm90_smem(3, 0, 0);
}

static inline int rt_fb_attn_smem(bool native_fp8, int head_dim) {
    return (int)w4e_as_sm90_smem(2, native_fp8 ? 1 : 0, head_dim);
}
#endif

static inline int rt_sm90_dim_idx(int head_dim) {
#ifdef ALIEN_ML_HAVE_W4E_LEAVES
    return (int)w4e_as_sm90_smem(0, 0, head_dim);
#else
    switch (head_dim) {
        case 64:  return 0;
        case 128: return 1;
        case 192: return 2;
        case 256: return 3;
        default:  return -1;
    }
#endif
}

static inline void rt_cuda_sm90a_wgmma_free(RtState *st, RtSm90WgmmaState *ws) {
    if (!ws) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    {
        CUmodule defer_mod = NULL;
        rt_hopper_soc_90a_free_ex(st, &ws->hsoc, &defer_mod);
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
        if (defer_mod) (void)rt_cublas_defer_stuck_handle((void *)defer_mod);
#elif !defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER)
#error "rt_cublas.h must be included before rt_cuda_sm90a_wgmma.h"
#else
        (void)defer_mod;
#endif
    }
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        if (ws->mod_sm90a) (void)st->cu.cuModuleUnload(ws->mod_sm90a);
        if (ws->mod_fb) (void)st->cu.cuModuleUnload(ws->mod_fb);
    } else if (cap_blocked) {
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
        if (ws->mod_sm90a) (void)rt_cublas_defer_stuck_handle((void *)ws->mod_sm90a);
        if (ws->mod_fb) (void)rt_cublas_defer_stuck_handle((void *)ws->mod_fb);
#elif !defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER)
#error "rt_cublas.h must be included before rt_cuda_sm90a_wgmma.h"
#endif
    }
    if (ws->cu_lib) {
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
        if (cap_blocked) (void)rt_cublas_defer_stuck_handle(ws->cu_lib);
        else dlclose(ws->cu_lib);
#else
        if (!cap_blocked) dlclose(ws->cu_lib);
#endif
    }
    memset(ws, 0, sizeof(*ws));
}

/* Initialize once BEFORE CGRAPH_BEGIN. */
static inline bool rt_cuda_sm90a_wgmma_init(RtState *st, RtSm90WgmmaState *ws, char *errbuf, size_t errsz) {
    if (!st || !ws || !st->cu.loaded || st->poisoned || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: CUDA driver not initialized");
        return false;
    }
    if (st->cu.is_capturing || st->cu.capture_stuck) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: call init before CGRAPH_BEGIN");
        return false;
    }
    memset(ws, 0, sizeof(*ws));
    int maj = 8, min_cc = 0, sms = 108;
    if (st->cu.cuDeviceGetAttribute) {
        (void)st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev);
        (void)st->cu.cuDeviceGetAttribute(&sms, RT_CU_DEV_ATTR_MULTIPROC_COUNT, st->cu.dev);
    }
    ws->cc_major = maj;
    ws->cc_minor = min_cc;
    ws->num_sms = (sms > 0) ? sms : 108;
    ws->has_sm89 = (maj > 8) || (maj == 8 && min_cc >= 9);
    /* Strictly gate Hopper sm_90a WGMMA+TMA to cc == 9.0 (NOT Blackwell sm_100!).
     * Enabled by default on certified cc == 9.0 Hopper silicon; set ALIEN_ML_ENABLE_SM90A_WGMMA=0
     * to force the verified sm_89 fallback. */
    const char *en90 = getenv("ALIEN_ML_ENABLE_SM90A_WGMMA");
    bool dis90 = (en90 && en90[0] == '0' && en90[1] == '\0');
    ws->has_sm90a = (maj == 9 && min_cc == 0 && !dis90);

    void *dl_h = st->cu.dl_handle;
    if (!dl_h) {
        ws->cu_lib = dlopen("libcuda.so.1", RTLD_LAZY);
        dl_h = ws->cu_lib;
    }
    if (dl_h) {
        void *s_tmap = dlsym(dl_h, "cuTensorMapEncodeTiled");
        if (s_tmap) memcpy(&ws->fn_tmap_encode, &s_tmap, sizeof(ws->fn_tmap_encode));
        void *s_attr = dlsym(dl_h, "cuFuncSetAttribute");
        if (s_attr) memcpy(&ws->fn_set_attr, &s_attr, sizeof(ws->fn_set_attr));
    }
    if (!ws->fn_set_attr && st->cu.cuFuncSetAttribute) {
        ws->fn_set_attr = st->cu.cuFuncSetAttribute;
    }
    if (!ws->fn_tmap_encode) ws->has_sm90a = false;

#if !defined(ALIEN_ML_HAVE_GENERATED_PTX) || !defined(ALIEN_ML_HAVE_W4E_LEAVES)
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: built without generated PTX overlay");
    rt_cuda_sm90a_wgmma_free(st, ws);
    return false;
#else
    const char *fb_ptx = ws->has_sm89 ? RT_CUDA_SM89_WGMMA_FB_PTX : RT_CUDA_SM80_WGMMA_FB_PTX;
    const char *fb_s = ws->has_sm89 ? "sm_89" : "sm_80";
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod_fb, fb_ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: fallback module load failed (%d)", (int)r);
        rt_cuda_sm90a_wgmma_free(st, ws);
        return false;
    }
    if (ws->has_sm90a) {
        r = st->cu.cuModuleLoadDataEx(&ws->mod_sm90a, RT_CUDA_SM90A_WGMMA_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {
            ws->mod_sm90a = NULL;
            ws->has_sm90a = false;
        }
    }

    static const char *adts[3] = {"bf16_bf16", "e4m3_bf16", "e4m3_e4m3"};
    static const int dims[4] = {64, 128, 192, 256};
    static const char *gdts[5] = {"bf16_bf16", "bf16_f32", "e4m3_bf16", "e4m3_f32", "e4m3_e4m3"};
    bool ok = true;
    char kname[128];

    for (int t = 0; t < 3; ++t) {
        for (int di = 0; di < 4; ++di) {
            snprintf(kname, sizeof(kname), "alien_fb_jag_attn_fwd_%s_d%d_%s", adts[t], dims[di], fb_s);
            ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_attn_fb[t][di], ws->mod_fb, kname) == CUDA_SUCCESS);
            int fb_sm = rt_fb_attn_smem(ws->has_sm89 && t > 0, dims[di]);
            if (ok && fb_sm > 49152) {
                ok = (ws->fn_set_attr != NULL) &&
                     (ws->fn_set_attr(ws->fn_attn_fb[t][di], RT_CU_FUNC_ATTR_MAX_DYN_SMEM, fb_sm) == CUDA_SUCCESS);
            }
            if (ws->has_sm90a) {
                snprintf(kname, sizeof(kname), "alien_sm90a_jag_attn_fwd_%s_d%d", adts[t], dims[di]);
                ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_attn_90a[t][di], ws->mod_sm90a, kname) == CUDA_SUCCESS);
                int s90 = rt_sm90_attn_smem(t > 0, dims[di]);
                if (ok && s90 > 49152) {
                    ok = (ws->fn_set_attr != NULL) &&
                         (ws->fn_set_attr(ws->fn_attn_90a[t][di], RT_CU_FUNC_ATTR_MAX_DYN_SMEM, s90) == CUDA_SUCCESS);
                }
            }
        }
    }
    for (int t = 0; t < 5; ++t) {
        snprintf(kname, sizeof(kname), "alien_fb_grouped_gemm_%s_%s", gdts[t], fb_s);
        ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_ggemm_fb[t], ws->mod_fb, kname) == CUDA_SUCCESS);
        if (ws->has_sm90a) {
            snprintf(kname, sizeof(kname), "alien_sm90a_grouped_gemm_%s", gdts[t]);
            ok = ok && (st->cu.cuModuleGetFunction(&ws->fn_ggemm_90a[t], ws->mod_sm90a, kname) == CUDA_SUCCESS);
            int g90_sm = rt_sm90_ggemm_smem();
            if (ok && g90_sm > 49152) {
                ok = (ws->fn_set_attr != NULL) &&
                     (ws->fn_set_attr(ws->fn_ggemm_90a[t], RT_CU_FUNC_ATTR_MAX_DYN_SMEM, g90_sm) == CUDA_SUCCESS);
            }
        }
    }
    if (!ok) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: missing kernel symbol");
        rt_cuda_sm90a_wgmma_free(st, ws);
        return false;
    }
    if (ws->has_sm90a) rt_hopper_soc_90a_init(st, &ws->hsoc, ws->fn_set_attr);
    ws->initialized = true;
    return true;
#endif
}

/* P1: Fused Jagged Attention Forward (D in {64, 128, 192, 256}).
 * Automatically runs Hopper sm_90a WGMMA+3D-TMA on cc==9.0 (when 16B-aligned),
 * sm_89 native FP8 on Ada/Blackwell, and sm_80 fallback on Ampere. */
#ifdef ALIEN_ML_HAVE_W4E_LEAVES
static inline bool rt_sm90_enc_qkv_3d(const RtSm90WgmmaState *ws, int tdt, int swz_qk, int swz_v, uint64_t eb,
                                      uint64_t hd, uint64_t H, uint64_t H_kv, uint64_t tq, uint64_t tk, uint32_t bkv,
                                      CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
                                      RtCuTensorMap *tmq, RtCuTensorMap *tmk, RtCuTensorMap *tmv) {
    uint64_t gdim_q[3] = { hd, H, tq };
    uint64_t gstr_q[2] = { hd * eb, hd * H * eb };
    uint64_t gdim_k[3] = { hd, H_kv, tk };
    uint64_t gstr_k[2] = { hd * eb, hd * H_kv * eb };
    uint32_t box_q[3] = { 64u, 1u, 64u };
    uint32_t box_kv[3] = { 64u, 1u, bkv };
    uint32_t estr[3] = { 1u, 1u, 1u };
    return ws->fn_tmap_encode(tmq, tdt, 3u, (void *)(uintptr_t)q, gdim_q, gstr_q, box_q, estr,
                              RT_TMAP_INTERLEAVE_NONE, swz_qk, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS &&
           ws->fn_tmap_encode(tmk, tdt, 3u, (void *)(uintptr_t)k, gdim_k, gstr_k, box_kv, estr,
                              RT_TMAP_INTERLEAVE_NONE, swz_qk, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS &&
           ws->fn_tmap_encode(tmv, tdt, 3u, (void *)(uintptr_t)v, gdim_k, gstr_k, box_kv, estr,
                              RT_TMAP_INTERLEAVE_NONE, swz_v, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS;
}
#endif

static inline CUresult rt_cuda_sm90a_jagged_attn_fwd(
    RtState *st, const RtSm90WgmmaState *ws, RtSm90Dtype in_dt, RtSm90Dtype out_dt, int head_dim,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr cu_q, CUdeviceptr cu_k,
    CUdeviceptr out, CUdeviceptr lse_f32_or_zero,
    int64_t B, int64_t total_q, int64_t total_k, int64_t max_q, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, RtSm90AttnMode mode
) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)ws;
    (void)in_dt;
    (void)out_dt;
    (void)head_dim;
    (void)q;
    (void)k;
    (void)v;
    (void)cu_q;
    (void)cu_k;
    (void)out;
    (void)lse_f32_or_zero;
    (void)B;
    (void)total_q;
    (void)total_k;
    (void)max_q;
    (void)H;
    (void)H_kv;
    (void)eff_scale;
    (void)out_scale;
    (void)mode;
    return RT_SM90_CUDA_EINVAL;
#else
    if (!st || !ws || !ws->initialized || !isfinite(eff_scale) || !isfinite(out_scale)) {
        return RT_SM90_CUDA_EINVAL;
    }
    RtSm90W4eReq req = {
        0,
        (ws->has_sm90a ? 1u : 0u) | (ws->has_sm89 ? 2u : 0u),
        (uint64_t)in_dt,
        (uint64_t)out_dt,
        { (uint64_t)q, (uint64_t)k, (uint64_t)v, (uint64_t)cu_q, (uint64_t)cu_k, (uint64_t)out, (uint64_t)lse_f32_or_zero },
        { B, total_q, total_k, max_q, H, H_kv,
          (int64_t)((uint64_t)(uint32_t)head_dim | ((uint64_t)(uint32_t)mode << 32)) }
    };
    RtSm90W4ePlan po = { 0 };
    int64_t rc = w4e_as_sm90_plan_jagged((const uint8_t *)&req, (int64_t)sizeof(req),
                                         (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc < 0) return RT_SM90_CUDA_EINVAL;
    if (rc == 0) return CUDA_SUCCESS;
    int32_t m_i32 = (int32_t)mode;

    /* Try Hopper sm_90a WGMMA + 3D-TMA fast path when cc==9.0 and Q/K/V are 16B-aligned. */
    RtCuTensorMap tmq, tmk, tmv;
    if (po.mode && rt_sm90_enc_qkv_3d(ws, (int)po.tdt, (int)po.swz0, (int)po.swz1, po.aux[0],
                                      (uint64_t)head_dim, (uint64_t)H, (uint64_t)H_kv,
                                      (uint64_t)total_q, (uint64_t)total_k, (uint32_t)po.aux[1],
                                      q, k, v, &tmq, &tmk, &tmv)) {
        void *args[] = {
            &tmq, &tmk, &tmv, &cu_q, &cu_k, &out, &lse_f32_or_zero,
            &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
        };
        return st->cu.cuLaunchKernel(ws->fn_attn_90a[po.ti][po.di], (unsigned int)po.gx, (unsigned int)po.gy, 1u,
                                     (unsigned int)po.bx, 1u, 1u, (unsigned int)po.smem, st->cu.stream, args, NULL);
    }

    /* Fallback: sm_89 (Ada/Blackwell) or sm_80 (Ampere). */
    void *args[] = {
        &q, &k, &v, &cu_q, &cu_k, &out, &lse_f32_or_zero,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    };
    return st->cu.cuLaunchKernel(ws->fn_attn_fb[po.ti][po.di], (unsigned int)po.fb_gx, (unsigned int)po.fb_gy, 1u,
                                 (unsigned int)po.fb_bx, 1u, 1u, (unsigned int)po.fb_smem, st->cu.stream, args, NULL);
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
static inline CUresult rt_sm90_dense_bshd_impl(
    RtState *st, const RtSm90WgmmaState *ws, bool is_fp8,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out, CUdeviceptr lse, CUdeviceptr norm,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, int causal
) {
    if (!st || !ws || !ws->initialized || !ws->has_sm90a || !ws->fn_tmap_encode ||
        !isfinite(eff_scale) || !isfinite(eff_scale * 1.44269504089f) || (is_fp8 && !isfinite(out_scale))) {
        return RT_SM90_CUDA_INELIGIBLE;
    }
    bool hsoc_fn = is_fp8 ? (ws->hsoc.fn_fa3_fp8_bc128 != NULL) : (ws->hsoc.fn_fa3_bf16_s2q2 != NULL);
    uint64_t fl = ((ws->hsoc.ready && hsoc_fn && rt_hopper_soc_fa3_enabled()) ? 1u : 0u) |
                  ((ws->fn_attn_90a[is_fp8 ? 1 : 0][1] != NULL) ? 2u : 0u) |
                  ((eff_scale > 0.0f) ? 4u : 0u);
    RtSm90W4eReq req = {
        is_fp8 ? 1u : 0u,
        fl,
        0,
        0,
        { (uint64_t)q, (uint64_t)k, (uint64_t)v, (uint64_t)out, (uint64_t)lse, (uint64_t)norm, 0 },
        { B, Sq, Sk, H, H_kv, (int64_t)ws->num_sms, causal ? 1 : 0 }
    };
    RtSm90W4ePlan po = { 0 };
    int64_t rc = w4e_as_sm90_plan_dense((const uint8_t *)&req, (int64_t)sizeof(req),
                                        (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc < 0) return RT_SM90_CUDA_INELIGIBLE;
    int32_t c32 = causal ? 1 : 0;
    if (rc == 2) {
        return rt_hopper_soc_fa3_4d_dispatch(st, &ws->hsoc, ws->fn_tmap_encode, is_fp8,
                                             q, k, v, out, lse, is_fp8 ? 0 : norm,
                                             B, Sq, Sk, H, H_kv, eff_scale, out_scale, c32, (unsigned int)po.aux[2]);
    }
    RtCuTensorMap tmq, tmk, tmv;
    if (!rt_sm90_enc_qkv_3d(ws, is_fp8 ? RT_TMAP_DT_UINT8 : RT_TMAP_DT_BFLOAT16,
                            is_fp8 ? RT_TMAP_SWIZZLE_64B : RT_TMAP_SWIZZLE_128B,
                            is_fp8 ? RT_TMAP_SWIZZLE_NONE : RT_TMAP_SWIZZLE_128B,
                            is_fp8 ? 1ULL : 2ULL, 128ULL, (uint64_t)H, (uint64_t)H_kv,
                            po.aux[0], po.aux[1], 128u, q, k, v, &tmq, &tmk, &tmv)) {
        return RT_SM90_CUDA_INELIGIBLE;
    }
    CUdeviceptr zero_cuq = 0;
    CUdeviceptr a4 = is_fp8 ? 0 : norm;
    int64_t total_q = (int64_t)po.aux[0];
    int64_t total_k = (int64_t)po.aux[1];
    void *args[] = {
        &tmq, &tmk, &tmv, &zero_cuq, &a4, &out, &lse,
        &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &c32
    };
    CUresult lcr = st->cu.cuLaunchKernel(ws->fn_attn_90a[is_fp8 ? 1 : 0][1], (unsigned int)po.gx, (unsigned int)po.gy, 1u,
                                         (unsigned int)po.bx, 1u, 1u, (unsigned int)po.smem, st->cu.stream, args, NULL);
    if (lcr == CUDA_SUCCESS) {
        if (is_fp8) st->cu.legacy_fa3_fp8_launches++;
        else st->cu.legacy_fa3_bf16_launches++;
    }
    return lcr;
}
#endif

/* Uniform dense BSHD Hopper sm_90a FA3 fast path (D=128 BF16, zero cu_q/cu_k buffer needed;
 * writes lse[(b*H+h)*Sq+ql] and optional training norm[2*row] = [m_natural, inv_l]). */
static inline CUresult rt_cuda_sm90a_dense_bshd_attn_fwd(
    RtState *st, const RtSm90WgmmaState *ws,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
    CUdeviceptr out, CUdeviceptr lse_or_zero, CUdeviceptr norm_or_zero,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv,
    float eff_scale, int causal
) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)ws;
    (void)q;
    (void)k;
    (void)v;
    (void)out;
    (void)lse_or_zero;
    (void)norm_or_zero;
    (void)B;
    (void)Sq;
    (void)Sk;
    (void)H;
    (void)H_kv;
    (void)eff_scale;
    (void)causal;
    return RT_SM90_CUDA_INELIGIBLE;
#else
    return rt_sm90_dense_bshd_impl(st, ws, false, q, k, v, out, lse_or_zero, norm_or_zero,
                                   B, Sq, Sk, H, H_kv, eff_scale, 1.0f, causal);
#endif
}

/* Uniform dense BSHD Hopper sm_90a Persistent FA3 FP8 E4M3 fast path (D=128, u8 e4m3 Q/K/V -> bf16 O). */
static inline CUresult rt_cuda_sm90a_dense_bshd_attn_fp8_fwd(
    RtState *st, const RtSm90WgmmaState *ws,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out, CUdeviceptr lse_or_zero,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, bool causal
) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)ws;
    (void)q;
    (void)k;
    (void)v;
    (void)out;
    (void)lse_or_zero;
    (void)B;
    (void)Sq;
    (void)Sk;
    (void)H;
    (void)H_kv;
    (void)eff_scale;
    (void)out_scale;
    (void)causal;
    return RT_SM90_CUDA_INELIGIBLE;
#else
    return rt_sm90_dense_bshd_impl(st, ws, true, q, k, v, out, lse_or_zero, 0,
                                   B, Sq, Sk, H, H_kv, eff_scale, out_scale, causal ? 1 : 0);
#endif
}

/* P1.5: Persistent Grouped FP8/BF16 GEMM (MoE Routed Experts & Jagged-Dense BMM).
 *   X[total_M, K] @ W[G, N, K]^T -> O[total_M, N] grouped by dynamic GPU offsets[0..G]. */
static inline CUresult rt_cuda_sm90a_grouped_gemm(
    RtState *st, const RtSm90WgmmaState *ws, RtSm90Dtype in_dt, RtSm90Dtype out_dt, bool bias_is_f32,
    CUdeviceptr x, CUdeviceptr w_gnk, CUdeviceptr offsets_i32,
    CUdeviceptr bias_or_zero, CUdeviceptr alpha_f32_or_zero, CUdeviceptr out,
    int64_t G, int64_t total_M, int64_t K, int64_t N,
    float ab_scale, float out_inv_scale, RtSm90Epilogue epilogue
) {
#ifndef ALIEN_ML_HAVE_W4E_LEAVES
    (void)st;
    (void)ws;
    (void)in_dt;
    (void)out_dt;
    (void)bias_is_f32;
    (void)x;
    (void)w_gnk;
    (void)offsets_i32;
    (void)bias_or_zero;
    (void)alpha_f32_or_zero;
    (void)out;
    (void)G;
    (void)total_M;
    (void)K;
    (void)N;
    (void)ab_scale;
    (void)out_inv_scale;
    (void)epilogue;
    return RT_SM90_CUDA_EINVAL;
#else
    if (!st || !ws || !ws->initialized || !isfinite(ab_scale) || !isfinite(out_inv_scale)) {
        return RT_SM90_CUDA_EINVAL;
    }
    bool is_fp8 = (in_dt == RT_SM90_DT_E4M3);
    const char *dis_gg = getenv("ALIEN_ML_DISABLE_HSOC_GG");
    bool hsoc_ok = ws->hsoc.ready && (is_fp8 ? ws->hsoc.fn_gg_fp8_c1 : ws->hsoc.fn_gg_bf16_c1) &&
                   (!dis_gg || strcmp(dis_gg, "1") != 0);
    RtSm90W4eReq req = {
        0,
        (ws->has_sm90a ? 1u : 0u) | (bias_is_f32 ? 2u : 0u) | (hsoc_ok ? 4u : 0u),
        (uint64_t)in_dt,
        (uint64_t)out_dt,
        { (uint64_t)x, (uint64_t)w_gnk, (uint64_t)offsets_i32, (uint64_t)bias_or_zero,
          (uint64_t)alpha_f32_or_zero, (uint64_t)out, 0 },
        { G, total_M, K, N, (int64_t)epilogue, (int64_t)ws->num_sms, 0 }
    };
    RtSm90W4ePlan po = { 0 };
    int64_t rc = w4e_as_sm90_plan_ggemm((const uint8_t *)&req, (int64_t)sizeof(req),
                                        (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc < 0) return RT_SM90_CUDA_EINVAL;
    if (rc == 0) return CUDA_SUCCESS;

    int32_t ep_i32 = (int32_t)epilogue;
    int32_t bf_i32 = bias_is_f32 ? 1 : 0;

    /* Try Hopper sm_90a 3-WG Warp-Specialized WGMMA m64n256 + 2D/3D-TMA fast path when cc==9.0 and 16B-aligned. */
    if (rc == 1 || rc == 2) {
        uint64_t eb = po.aux[0];
        uint64_t gdim_x[2] = { (uint64_t)K, (uint64_t)total_M };
        uint64_t gstr_x[1] = { (uint64_t)K * eb };
        uint32_t box_x[2] = { (uint32_t)po.aux[1], 128u };
        uint32_t est_x[2] = { 1u, 1u };
        uint64_t gdim_w[3] = { (uint64_t)K, (uint64_t)N, (uint64_t)G };
        uint64_t gstr_w[2] = { (uint64_t)K * eb, (uint64_t)K * (uint64_t)N * eb };
        uint32_t box_w[3] = { (uint32_t)po.aux[1], 128u, 1u };
        uint32_t est_w[3] = { 1u, 1u, 1u };
        RtCuTensorMap tmx, tmw;
        if (ws->fn_tmap_encode(&tmx, (int)po.tdt, 2u, (void *)(uintptr_t)x, gdim_x, gstr_x, box_x, est_x,
                               RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS &&
            ws->fn_tmap_encode(&tmw, (int)po.tdt, 3u, (void *)(uintptr_t)w_gnk, gdim_w, gstr_w, box_w, est_w,
                               RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS) {
            if (rc == 2) {
                RtCuTensorMap tmo;
                memset(&tmo, 0, sizeof(tmo));
                int32_t flags = (int32_t)po.aux[2];
                if (po.aux[3]) {
                    uint64_t gdim_o[2] = { (uint64_t)N, (uint64_t)total_M };
                    uint64_t gstr_o[1] = { (uint64_t)N * 2ULL };
                    uint32_t box_o[2] = { 64u, 64u };
                    if (ws->fn_tmap_encode(&tmo, RT_TMAP_DT_BFLOAT16, 2u, (void *)(uintptr_t)out, gdim_o, gstr_o, box_o, est_x,
                                           RT_TMAP_INTERLEAVE_NONE, RT_TMAP_SWIZZLE_128B, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS) {
                        flags |= 1;
                    }
                }
                return rt_hopper_soc_ggemm_launch(
                    st, &ws->hsoc, is_fp8, &tmx, &tmw, &tmo,
                    offsets_i32, bias_or_zero, alpha_f32_or_zero, out,
                    (int32_t)G, (int32_t)total_M, (int32_t)K, (int32_t)N,
                    ab_scale, out_inv_scale, ep_i32, bf_i32, flags, (unsigned int)po.gx);
            }
            void *args[] = {
                &tmx, &tmw, &offsets_i32, &bias_or_zero, &alpha_f32_or_zero, &out,
                &G, &total_M, &K, &N, &ab_scale, &out_inv_scale, &ep_i32, &bf_i32
            };
            CUresult lcr = st->cu.cuLaunchKernel(ws->fn_ggemm_90a[po.ti], (unsigned int)po.gx, 1u, 1u,
                                                 (unsigned int)po.bx, 1u, 1u, (unsigned int)po.smem, st->cu.stream, args, NULL);
            if (lcr == CUDA_SUCCESS) st->cu.legacy_gg_tma_launches++;
            return lcr;
        }
    }

    void *args[] = {
        &x, &w_gnk, &offsets_i32, &bias_or_zero, &alpha_f32_or_zero, &out,
        &G, &total_M, &K, &N, &ab_scale, &out_inv_scale, &ep_i32, &bf_i32
    };
    CUresult fcr = st->cu.cuLaunchKernel(ws->fn_ggemm_fb[po.ti], (unsigned int)po.fb_gx, 1u, 1u,
                                         (unsigned int)po.fb_bx, 1u, 1u, 0u, st->cu.stream, args, NULL);
    if (fcr == CUDA_SUCCESS) st->cu.legacy_gg_fb_launches++;
    return fcr;
#endif
}


/* Dense Hopper sm_90a FP8 E4M3 x E4M3 -> BF16 WGMMA + TMA fast path (G==1, device scale_a/scale_b, 0 workspace). */
static inline CUresult rt_cuda_sm90a_dense_fp8_gemm(
    RtState *st, CUdeviceptr a_ptr, CUdeviceptr b_ptr, CUdeviceptr d_ptr,
    CUdeviceptr sc_a_ptr, CUdeviceptr sc_b_ptr, int64_t M, int64_t N, int64_t K, float alpha
) {
    if (!st || !st->cu.sm90a_wgmma) return RT_SM90_CUDA_INELIGIBLE;
    const RtSm90WgmmaState *ws = (const RtSm90WgmmaState *)st->cu.sm90a_wgmma;
    if (!ws->initialized || !ws->has_sm90a) return RT_SM90_CUDA_INELIGIBLE;
    unsigned int sms = (unsigned int)((ws->num_sms > 0) ? ws->num_sms : 132);
    return rt_hopper_soc_dense_fp8_dispatch(st, &ws->hsoc, ws->fn_tmap_encode, sms,
                                            a_ptr, b_ptr, d_ptr, sc_a_ptr, sc_b_ptr, M, N, K, alpha);
}

#endif /* ALIEN_ML_RT_CUDA_SM90A_WGMMA_H */
