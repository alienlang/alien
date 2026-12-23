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

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4E_LEAVES)
#error "rt_cuda_sm90a_wgmma.h: ALIEN_ML_HAVE_GENERATED_PTX requires -DALIEN_ML_HAVE_W4E_LEAVES and W4E freestanding leaf objects"
#endif

#ifndef ALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES
#error "rt_cuda_sm90a_wgmma.h requires -DALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES and rt_w10_wgmma_leaves.o"
#endif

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

typedef struct {
    uint64_t gdim_q[3], gstr_q[2], gdim_k[3], gstr_k[2];
    uint32_t box_q[3], box_kv[3], estr[3], tdt, swz_qk, swz_v;
} RtW10TmaQkv3d;

typedef struct {
    uint64_t gdim_x[2], gstr_x[1], gdim_w[3], gstr_w[2], gdim_o[2], gstr_o[1];
    uint32_t box_x[2], box_w[3], box_o[2], estr[3];
} RtW10TmaGgemm;

#define W10_O(T, f, o) (offsetof(T, f) == (o))
_Static_assert(sizeof(RtW10TmaQkv3d) == 128u && W10_O(RtW10TmaQkv3d, gdim_q, 0u) && W10_O(RtW10TmaQkv3d, gstr_q, 24u) &&
               W10_O(RtW10TmaQkv3d, gdim_k, 40u) && W10_O(RtW10TmaQkv3d, gstr_k, 64u) && W10_O(RtW10TmaQkv3d, box_q, 80u) &&
               W10_O(RtW10TmaQkv3d, box_kv, 92u) && W10_O(RtW10TmaQkv3d, estr, 104u) && W10_O(RtW10TmaQkv3d, tdt, 116u) &&
               W10_O(RtW10TmaQkv3d, swz_qk, 120u) && W10_O(RtW10TmaQkv3d, swz_v, 124u), "RtW10TmaQkv3d");
_Static_assert(sizeof(RtW10TmaGgemm) == 128u && W10_O(RtW10TmaGgemm, gdim_x, 0u) && W10_O(RtW10TmaGgemm, gstr_x, 16u) &&
               W10_O(RtW10TmaGgemm, gdim_w, 24u) && W10_O(RtW10TmaGgemm, gstr_w, 48u) && W10_O(RtW10TmaGgemm, gdim_o, 64u) &&
               W10_O(RtW10TmaGgemm, gstr_o, 80u) && W10_O(RtW10TmaGgemm, box_x, 88u) && W10_O(RtW10TmaGgemm, box_w, 96u) &&
               W10_O(RtW10TmaGgemm, box_o, 108u) && W10_O(RtW10TmaGgemm, estr, 116u), "RtW10TmaGgemm");
#undef W10_O
_Static_assert(RT_TMAP_DT_UINT8 == 0 && RT_TMAP_DT_BFLOAT16 == 9 &&
               RT_TMAP_SWIZZLE_NONE == 0 && RT_TMAP_SWIZZLE_64B == 2 && RT_TMAP_SWIZZLE_128B == 3,
               "RtW10 TMA enum ABI pin");

extern int64_t w10_wg_init_gate(int64_t flags, int64_t maj, int64_t min_cc, int64_t sms,
                                const uint8_t *en90, int64_t en90_len);
extern int64_t w10_wg_kernel_sym(int64_t kind, int64_t is_90a, int64_t has_sm89, int64_t ti, int64_t di,
                                 uint8_t *out, int64_t olen);
extern int64_t w10_wg_pack_tma_qkv3d(int64_t is_fp8, int64_t hd, int64_t h, int64_t h_kv,
                                     int64_t tq, int64_t tk, uint8_t *out, int64_t olen);
extern int64_t w10_wg_pack_tma_ggemm(int64_t eb, int64_t box_k, int64_t g, int64_t total_m,
                                     int64_t k, int64_t n, uint8_t *out, int64_t olen);
extern int64_t w10_wg_prep_dispatch(int64_t op, int64_t sflags, int64_t sc0_bits, int64_t sc1_bits,
                                    const uint8_t *env_s, int64_t env_len);

static inline int64_t rt_sm90_f32_bits(float v) {
    uint32_t u = 0;
    memcpy(&u, &v, sizeof(u));
    return (int64_t)u;
}

static inline void rt_sm90_defer_handle(void *h) {
    if (!h) return;
#if defined(RT_HAVE_CUBLAS_DEFER_STUCK_HANDLE)
    (void)rt_cublas_defer_stuck_handle(h);
#elif !defined(RT_STANDALONE_TEST_NO_CUBLAS_DEFER)
#error "rt_cublas.h must be included before rt_cuda_sm90a_wgmma.h"
#else
    (void)h;
#endif
}

static inline void rt_cuda_sm90a_wgmma_free(RtState *st, RtSm90WgmmaState *ws) {
    if (!ws) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    CUmodule defer_mod = NULL;
    rt_hopper_soc_90a_free_ex(st, &ws->hsoc, &defer_mod);
    rt_sm90_defer_handle((void *)defer_mod);
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        if (ws->mod_sm90a) (void)st->cu.cuModuleUnload(ws->mod_sm90a);
        if (ws->mod_fb) (void)st->cu.cuModuleUnload(ws->mod_fb);
    } else if (cap_blocked) {
        rt_sm90_defer_handle((void *)ws->mod_sm90a);
        rt_sm90_defer_handle((void *)ws->mod_fb);
    }
    if (ws->cu_lib) {
        if (cap_blocked) rt_sm90_defer_handle(ws->cu_lib);
        else dlclose(ws->cu_lib);
    }
    memset(ws, 0, sizeof(*ws));
}

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && defined(ALIEN_ML_HAVE_W4E_LEAVES)
static inline bool rt_sm90_load_fn(RtState *st, const RtSm90WgmmaState *ws, CUmodule mod, CUfunction *dst,
                                   int kind, bool is90, int ti, int di, int smem) {
    char kname[64];
    if (w10_wg_kernel_sym(kind, is90 ? 1 : 0, ws->has_sm89 ? 1 : 0, ti, di,
                          (uint8_t *)kname, (int64_t)sizeof(kname)) < 0) {
        return false;
    }
    if (st->cu.cuModuleGetFunction(dst, mod, kname) != CUDA_SUCCESS) return false;
    if (smem > 49152) {
        return ws->fn_set_attr != NULL &&
               ws->fn_set_attr(*dst, RT_CU_FUNC_ATTR_MAX_DYN_SMEM, smem) == CUDA_SUCCESS;
    }
    return true;
}
#endif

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
    if (!ws->fn_set_attr && st->cu.cuFuncSetAttribute) ws->fn_set_attr = st->cu.cuFuncSetAttribute;

    /* Strictly gate Hopper sm_90a WGMMA+TMA to cc == 9.0 (NOT Blackwell sm_100!).
     * Enabled by default on certified cc == 9.0 Hopper silicon; set ALIEN_ML_ENABLE_SM90A_WGMMA=0
     * to force the verified sm_89 fallback. */
    const char *en90 = getenv("ALIEN_ML_ENABLE_SM90A_WGMMA");
    int64_t gate = w10_wg_init_gate(ws->fn_tmap_encode ? 1 : 0, maj, min_cc, sms,
                                    (const uint8_t *)en90, en90 ? (int64_t)strnlen(en90, 2u) : 0);
    ws->cc_major = maj;
    ws->cc_minor = min_cc;
    ws->num_sms = (int)(gate >> 2);
    ws->has_sm89 = ((gate & 2) != 0);
    ws->has_sm90a = ((gate & 1) != 0);

#if !defined(ALIEN_ML_HAVE_GENERATED_PTX) || !defined(ALIEN_ML_HAVE_W4E_LEAVES)
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: built without generated PTX overlay");
    rt_cuda_sm90a_wgmma_free(st, ws);
    return false;
#else
    const char *fb_ptx = ws->has_sm89 ? RT_CUDA_SM89_WGMMA_FB_PTX : RT_CUDA_SM80_WGMMA_FB_PTX;
    CUresult r = st->cu.cuModuleLoadDataEx(&ws->mod_fb, fb_ptx, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "sm90a_wgmma: fallback module load failed (%d)", (int)r);
        rt_cuda_sm90a_wgmma_free(st, ws);
        return false;
    }
    if (ws->has_sm90a &&
        st->cu.cuModuleLoadDataEx(&ws->mod_sm90a, RT_CUDA_SM90A_WGMMA_PTX, 0, NULL, NULL) != CUDA_SUCCESS) {
        ws->mod_sm90a = NULL;
        ws->has_sm90a = false;
    }

    bool ok = true;
    for (int t = 0; t < 3 && ok; ++t) {
        for (int di = 0; di < 4 && ok; ++di) {
            int hd = (di + 1) * 64;
            ok = rt_sm90_load_fn(st, ws, ws->mod_fb, &ws->fn_attn_fb[t][di], 0, false, t, di,
                                 rt_fb_attn_smem(ws->has_sm89 && t > 0, hd));
            if (ok && ws->has_sm90a) {
                ok = rt_sm90_load_fn(st, ws, ws->mod_sm90a, &ws->fn_attn_90a[t][di], 0, true, t, di,
                                     rt_sm90_attn_smem(t > 0, hd));
            }
        }
    }
    for (int t = 0; t < 5 && ok; ++t) {
        ok = rt_sm90_load_fn(st, ws, ws->mod_fb, &ws->fn_ggemm_fb[t], 1, false, t, 0, 0);
        if (ok && ws->has_sm90a) {
            ok = rt_sm90_load_fn(st, ws, ws->mod_sm90a, &ws->fn_ggemm_90a[t], 1, true, t, 0, rt_sm90_ggemm_smem());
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
static inline bool rt_sm90_tmap_enc(const RtSm90WgmmaState *ws, RtCuTensorMap *tm, int tdt, uint32_t rk,
                                    CUdeviceptr ptr, const uint64_t *gd, const uint64_t *gs,
                                    const uint32_t *bx, const uint32_t *es, int swz) {
    return ws->fn_tmap_encode(tm, tdt, rk, (void *)(uintptr_t)ptr, gd, gs, bx, es,
                              RT_TMAP_INTERLEAVE_NONE, swz, RT_TMAP_L2_128B, RT_TMAP_OOB_NONE) == CUDA_SUCCESS;
}

static inline bool rt_sm90_enc_qkv_3d(const RtSm90WgmmaState *ws, bool is_fp8,
                                      int64_t hd, int64_t H, int64_t H_kv, int64_t tq, int64_t tk,
                                      CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
                                      RtCuTensorMap *tmq, RtCuTensorMap *tmk, RtCuTensorMap *tmv) {
    RtW10TmaQkv3d p;
    if (w10_wg_pack_tma_qkv3d(is_fp8 ? 1 : 0, hd, H, H_kv, tq, tk, (uint8_t *)&p, (int64_t)sizeof(p)) != 0) {
        return false;
    }
    return rt_sm90_tmap_enc(ws, tmq, (int)p.tdt, 3u, q, p.gdim_q, p.gstr_q, p.box_q, p.estr, (int)p.swz_qk) &&
           rt_sm90_tmap_enc(ws, tmk, (int)p.tdt, 3u, k, p.gdim_k, p.gstr_k, p.box_kv, p.estr, (int)p.swz_qk) &&
           rt_sm90_tmap_enc(ws, tmv, (int)p.tdt, 3u, v, p.gdim_k, p.gstr_k, p.box_kv, p.estr, (int)p.swz_v);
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
    (void)st; (void)ws; (void)in_dt; (void)out_dt; (void)head_dim; (void)q; (void)k; (void)v;
    (void)cu_q; (void)cu_k; (void)out; (void)lse_f32_or_zero; (void)B; (void)total_q; (void)total_k;
    (void)max_q; (void)H; (void)H_kv; (void)eff_scale; (void)out_scale; (void)mode;
    return RT_SM90_CUDA_EINVAL;
#else
    int64_t sf = (st && ws && ws->initialized ? 1 : 0) |
                 (ws && ws->has_sm90a ? 2 : 0) | (ws && ws->has_sm89 ? 4 : 0);
    int64_t fl = w10_wg_prep_dispatch(0, sf, rt_sm90_f32_bits(eff_scale), rt_sm90_f32_bits(out_scale), NULL, 0);
    if (fl < 0) return RT_SM90_CUDA_EINVAL;
    RtSm90W4eReq req = {
        0, (uint64_t)fl, (uint64_t)in_dt, (uint64_t)out_dt,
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

    /* Try Hopper sm_90a WGMMA + 3D-TMA fast path when cc==9.0 and Q/K/V are 16B-aligned; else sm_89/sm_80 fallback. */
    RtCuTensorMap tmq, tmk, tmv;
    bool use90 = po.mode && rt_sm90_enc_qkv_3d(ws, in_dt == RT_SM90_DT_E4M3, head_dim, H, H_kv,
                                               total_q, total_k, q, k, v, &tmq, &tmk, &tmv);
    void *args[] = {
        use90 ? (void *)&tmq : (void *)&q, use90 ? (void *)&tmk : (void *)&k, use90 ? (void *)&tmv : (void *)&v,
        &cu_q, &cu_k, &out, &lse_f32_or_zero, &B, &total_q, &total_k, &H, &H_kv, &eff_scale, &out_scale, &m_i32
    };
    return st->cu.cuLaunchKernel(use90 ? ws->fn_attn_90a[po.ti][po.di] : ws->fn_attn_fb[po.ti][po.di],
                                 (unsigned int)(use90 ? po.gx : po.fb_gx), (unsigned int)(use90 ? po.gy : po.fb_gy), 1u,
                                 (unsigned int)(use90 ? po.bx : po.fb_bx), 1u, 1u,
                                 (unsigned int)(use90 ? po.smem : po.fb_smem), st->cu.stream, args, NULL);
#endif
}

#ifdef ALIEN_ML_HAVE_W4E_LEAVES
static inline CUresult rt_sm90_dense_bshd_impl(
    RtState *st, const RtSm90WgmmaState *ws, bool is_fp8,
    CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr out, CUdeviceptr lse, CUdeviceptr norm,
    int64_t B, int64_t Sq, int64_t Sk, int64_t H, int64_t H_kv,
    float eff_scale, float out_scale, int causal
) {
    bool rdy = st && ws && ws->initialized && ws->has_sm90a && ws->fn_tmap_encode;
    bool hsoc_fn = rdy && (is_fp8 ? (ws->hsoc.fn_fa3_fp8_bc128 != NULL) : (ws->hsoc.fn_fa3_bf16_s2q2 != NULL));
    int64_t sf = (rdy ? 1 : 0) |
                 ((rdy && ws->hsoc.ready && hsoc_fn && rt_hopper_soc_fa3_enabled()) ? 2 : 0) |
                 ((rdy && ws->fn_attn_90a[is_fp8 ? 1 : 0][1] != NULL) ? 4 : 0);
    int64_t fl = w10_wg_prep_dispatch(is_fp8 ? 2 : 1, sf, rt_sm90_f32_bits(eff_scale),
                                      rt_sm90_f32_bits(out_scale), NULL, 0);
    if (fl < 0 || !isfinite(eff_scale * 1.44269504089f)) return RT_SM90_CUDA_INELIGIBLE;
    RtSm90W4eReq req = {
        is_fp8 ? 1u : 0u, (uint64_t)fl, 0, 0,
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
    if (!rt_sm90_enc_qkv_3d(ws, is_fp8, 128, H, H_kv, (int64_t)po.aux[0], (int64_t)po.aux[1],
                            q, k, v, &tmq, &tmk, &tmv)) {
        return RT_SM90_CUDA_INELIGIBLE;
    }
    CUdeviceptr zero_cuq = 0, a4 = is_fp8 ? 0 : norm;
    int64_t total_q = (int64_t)po.aux[0], total_k = (int64_t)po.aux[1];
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
    (void)st; (void)ws; (void)q; (void)k; (void)v; (void)out; (void)lse_or_zero; (void)norm_or_zero;
    (void)B; (void)Sq; (void)Sk; (void)H; (void)H_kv; (void)eff_scale; (void)causal;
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
    (void)st; (void)ws; (void)q; (void)k; (void)v; (void)out; (void)lse_or_zero;
    (void)B; (void)Sq; (void)Sk; (void)H; (void)H_kv; (void)eff_scale; (void)out_scale; (void)causal;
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
    (void)st; (void)ws; (void)in_dt; (void)out_dt; (void)bias_is_f32; (void)x; (void)w_gnk;
    (void)offsets_i32; (void)bias_or_zero; (void)alpha_f32_or_zero; (void)out;
    (void)G; (void)total_M; (void)K; (void)N; (void)ab_scale; (void)out_inv_scale; (void)epilogue;
    return RT_SM90_CUDA_EINVAL;
#else
    bool is_fp8 = (in_dt == RT_SM90_DT_E4M3);
    bool rdy = st && ws && ws->initialized;
    const char *dis_gg = getenv("ALIEN_ML_DISABLE_HSOC_GG");
    int64_t sf = (rdy ? 1 : 0) | (rdy && ws->has_sm90a ? 2 : 0) | (bias_is_f32 ? 4 : 0) |
                 ((rdy && ws->hsoc.ready && (is_fp8 ? ws->hsoc.fn_gg_fp8_c1 : ws->hsoc.fn_gg_bf16_c1)) ? 8 : 0);
    int64_t fl = w10_wg_prep_dispatch(3, sf, rt_sm90_f32_bits(ab_scale), rt_sm90_f32_bits(out_inv_scale),
                                      (const uint8_t *)dis_gg, dis_gg ? (int64_t)strnlen(dis_gg, 2u) : 0);
    if (fl < 0) return RT_SM90_CUDA_EINVAL;
    RtSm90W4eReq req = {
        0, (uint64_t)fl, (uint64_t)in_dt, (uint64_t)out_dt,
        { (uint64_t)x, (uint64_t)w_gnk, (uint64_t)offsets_i32, (uint64_t)bias_or_zero,
          (uint64_t)alpha_f32_or_zero, (uint64_t)out, 0 },
        { G, total_M, K, N, (int64_t)epilogue, (int64_t)ws->num_sms, 0 }
    };
    RtSm90W4ePlan po = { 0 };
    int64_t rc = w4e_as_sm90_plan_ggemm((const uint8_t *)&req, (int64_t)sizeof(req),
                                        (uint8_t *)&po, (int64_t)sizeof(po));
    if (rc < 0) return RT_SM90_CUDA_EINVAL;
    if (rc == 0) return CUDA_SUCCESS;

    int32_t ep_i32 = (int32_t)epilogue, bf_i32 = bias_is_f32 ? 1 : 0;

    /* Try Hopper sm_90a 3-WG Warp-Specialized WGMMA m64n256 + 2D/3D-TMA fast path when cc==9.0 and 16B-aligned. */
    RtW10TmaGgemm tp;
    RtCuTensorMap tmx, tmw;
    bool use90 = (rc == 1 || rc == 2) &&
                 w10_wg_pack_tma_ggemm((int64_t)po.aux[0], (int64_t)po.aux[1], G, total_M, K, N,
                                       (uint8_t *)&tp, (int64_t)sizeof(tp)) == 0 &&
                 rt_sm90_tmap_enc(ws, &tmx, (int)po.tdt, 2u, x, tp.gdim_x, tp.gstr_x, tp.box_x, tp.estr, RT_TMAP_SWIZZLE_128B) &&
                 rt_sm90_tmap_enc(ws, &tmw, (int)po.tdt, 3u, w_gnk, tp.gdim_w, tp.gstr_w, tp.box_w, tp.estr, RT_TMAP_SWIZZLE_128B);
    if (use90 && rc == 2) {
        RtCuTensorMap tmo;
        memset(&tmo, 0, sizeof(tmo));
        int32_t flags = (int32_t)po.aux[2];
        if (po.aux[3] &&
            rt_sm90_tmap_enc(ws, &tmo, RT_TMAP_DT_BFLOAT16, 2u, out, tp.gdim_o, tp.gstr_o, tp.box_o, tp.estr, RT_TMAP_SWIZZLE_128B)) {
            flags |= 1;
        }
        return rt_hopper_soc_ggemm_launch(
            st, &ws->hsoc, is_fp8, &tmx, &tmw, &tmo, offsets_i32, bias_or_zero, alpha_f32_or_zero, out,
            (int32_t)G, (int32_t)total_M, (int32_t)K, (int32_t)N,
            ab_scale, out_inv_scale, ep_i32, bf_i32, flags, (unsigned int)po.gx);
    }

    void *args[] = {
        use90 ? (void *)&tmx : (void *)&x, use90 ? (void *)&tmw : (void *)&w_gnk,
        &offsets_i32, &bias_or_zero, &alpha_f32_or_zero, &out,
        &G, &total_M, &K, &N, &ab_scale, &out_inv_scale, &ep_i32, &bf_i32
    };
    CUresult cr = st->cu.cuLaunchKernel(use90 ? ws->fn_ggemm_90a[po.ti] : ws->fn_ggemm_fb[po.ti],
                                        (unsigned int)(use90 ? po.gx : po.fb_gx), 1u, 1u,
                                        (unsigned int)(use90 ? po.bx : po.fb_bx), 1u, 1u,
                                        (unsigned int)(use90 ? po.smem : 0u), st->cu.stream, args, NULL);
    if (cr == CUDA_SUCCESS) {
        if (use90) st->cu.legacy_gg_tma_launches++;
        else st->cu.legacy_gg_fb_launches++;
    }
    return cr;
#endif
}

/* Dense Hopper sm_90a FP8 E4M3 x E4M3 -> BF16 WGMMA + TMA fast path (G==1, device scale_a/scale_b, 0 workspace). */
static inline CUresult rt_cuda_sm90a_dense_fp8_gemm(
    RtState *st, CUdeviceptr a_ptr, CUdeviceptr b_ptr, CUdeviceptr d_ptr,
    CUdeviceptr sc_a_ptr, CUdeviceptr sc_b_ptr, int64_t M, int64_t N, int64_t K, float alpha
) {
    const RtSm90WgmmaState *ws = (st && st->cu.sm90a_wgmma) ? (const RtSm90WgmmaState *)st->cu.sm90a_wgmma : NULL;
    int64_t sms = w10_wg_prep_dispatch(4, (ws && ws->initialized && ws->has_sm90a) ? 1 : 0,
                                       ws ? (int64_t)ws->num_sms : 0, 0, NULL, 0);
    if (sms < 0) return RT_SM90_CUDA_INELIGIBLE;
    return rt_hopper_soc_dense_fp8_dispatch(st, &ws->hsoc, ws->fn_tmap_encode, (unsigned int)sms,
                                            a_ptr, b_ptr, d_ptr, sc_a_ptr, sc_b_ptr, M, N, K, alpha);
}

#endif /* ALIEN_ML_RT_CUDA_SM90A_WGMMA_H */
