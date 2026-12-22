#ifndef ALIEN_ML_RT_CUDA_FLASH_FA4_SM100_H
#define ALIEN_ML_RT_CUDA_FLASH_FA4_SM100_H

/* Native Blackwell (sm_100 / sm_103) Persistent FlashAttention-4 Forward & Backward
 * built on 5th-gen Tensor Core tcgen05.mma (UMMA SS + TS), Tensor Memory (TMEM),
 * and 3D/4D TMA async bulk tensor loads.
 *
 * Entry kernels (all 8 verified 0 B stack / 0 B spill under ptxas 13.0 sm_100a and sm_103a;
 * zero __noinline__ helpers; 512 TMEM columns):
 *   - fa4_fwd_bf16_bhsd_d128     : BF16 Br=128 persistent fwd (192 threads, BHSD 3D TMA, 2-stage KV, 165,888 B SMEM)
 *   - fa4_fwd_bf16_bshd_d128     : BF16 Br=128 persistent fwd (192 threads, BSHD 4D TMA, 2-stage KV, 165,888 B SMEM)
 *   - fa4_fwd_bf16_bhsd_b256_d128: BF16 Br=256 2-WG ping-pong fwd (320 threads, BHSD 3D TMA, 2-stage KV, 199,680 B SMEM)
 *   - fa4_fwd_bf16_bshd_b256_d128: BF16 Br=256 2-WG ping-pong fwd (320 threads, BSHD 4D TMA, 2-stage KV, 199,680 B SMEM)
 *   - fa4_fwd_fp8_bhsd_d128      : Native E4M3 FP8 Br=128 fwd (192 threads, BHSD 3D TMA, 4-stage KV, 149,504 B SMEM)
 *   - fa4_fwd_fp8_bhsd_b256_d128 : Native E4M3 FP8 Br=256 2-WG ping-pong fwd (320 threads, hardware ex2, 166,912 B SMEM)
 *   - fa4_bwd_bf16_bhsd_d128     : BF16 3-WG zero-stall SS-dK bwd (320 threads, BHSD 3D TMA, grid=[nkt,B*Hq], 128x32 DB TMA-reduce dQ, .align 1024, 231,616 B / 232,448 B SMEM, 832 B headroom)
 *   - fa4_bwd_bf16_bshd_d128     : BF16 3-WG zero-stall SS-dK bwd (320 threads, BSHD 4D TMA, grid=[nkt,B*Hq], 128x32 DB TMA-reduce dQ, .align 1024, 231,616 B / 232,448 B SMEM, 832 B headroom)
 *
 * Pure-Alien PTX overlay (rt_cuda_flash_fa4_sm100_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flash_fa4_sm100.aln
 * (PTX 9.0, sm_100f; 0 .local, 0 spills, 0 B stack frame on sm_100f/sm_100a/sm_103a).
 *
 * Gating:
 *   - Auto-dispatches strictly on physical Blackwell GPUs (cc_major >= 10) with
 *     cuTensorMapEncodeTiled and sufficient opt-in dynamic SMEM.
 *   - Set ALIEN_ML_FA4_SM100=0 to force legacy sm_80/sm_89 fallback paths.
 */

#include <dlfcn.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_flash_fa4_sm100_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_flash_fa4_sm100.aln;
 * 8 .visible .entry kernels, PTX 9.0 sm_100f, 0 .local, 0 spills, 0 B stack on
 * sm_100f/sm_100a/sm_103a). */
#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_flash_fa4_sm100.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_fa4_sm100_ptx.h"
#endif


typedef struct __attribute__((aligned(64))) {
    uint64_t opaque[16];
} RtFa4TensorMap;

typedef CUresult (*RtFa4TensorMapEncodeTiledFn)(
    void *tensorMap, int tensorDataType, uint32_t tensorRank, void *globalAddress,
    const uint64_t *globalDim, const uint64_t *globalStrides, const uint32_t *boxDim,
    const uint32_t *elementStrides, int interleave, int swizzle, int l2Promotion, int oobFill
);
typedef CUresult (*RtFa4FuncSetAttrFn)(CUfunction hfunc, int attrib, int value);

enum {
    RT_FA4_TMAP_DT_UINT8       = 0,
    RT_FA4_TMAP_DT_FLOAT32     = 7,
    RT_FA4_TMAP_DT_BFLOAT16    = 9,
    RT_FA4_TMAP_INTERLEAVE_NONE = 0,
    RT_FA4_TMAP_SWIZZLE_NONE   = 0,
    RT_FA4_TMAP_SWIZZLE_128B   = 3,
    RT_FA4_TMAP_L2_128B        = 2,
    RT_FA4_TMAP_OOB_NONE       = 0,
    RT_FA4_ATTR_MAX_DYN_SMEM   = 8,
    RT_FA4_DEV_MULTIPROC_COUNT = 16,
    RT_FA4_SMEM_FWD_BF16       = 165888,
    RT_FA4_SMEM_FWD_BF16_B256  = 199680,
    RT_FA4_SMEM_FWD_FP8        = 149504,
    RT_FA4_SMEM_FWD_FP8_B256   = 166912,
    RT_FA4_SMEM_BWD_BF16       = 232448 /* 231,616 B used; .align 1024 guarantees 0 B align pad (832 B headroom <= 227 KiB opt-in) */
};

#include "rt_cuda_flash_fa4_cg2_sm100.h"

typedef struct {
    CUmodule mod;
    CUmodule cg2_mod;
    CUfunction fn_fwd_bf16_bhsd;
    CUfunction fn_fwd_bf16_bshd;
    CUfunction fn_fwd_bf16_bhsd_b256;
    CUfunction fn_fwd_bf16_bshd_b256;
    CUfunction fn_fwd_cg2_bhsd;
    CUfunction fn_fwd_cg2_bshd;
    CUfunction fn_fwd_cg2_fp8_bhsd;
    CUfunction fn_fwd_fp8_bhsd;
    CUfunction fn_fwd_fp8_bhsd_b256;
    CUfunction fn_bwd_bf16_bhsd;
    CUfunction fn_bwd_bf16_bshd;
    RtFa4TensorMapEncodeTiledFn fn_tmap_encode;
    RtFa4FuncSetAttrFn fn_set_attr;
    RtFa4Cg2LaunchExFn fn_launch_ex;
    void *cu_lib;
    int cc_major;
    int cc_minor;
    int num_sms;
    int max_smem_optin;
    bool tried;
    bool ready;
    bool bwd_ready;
    bool cg2_ready;
    uint64_t launches_fwd_bf16;
    uint64_t launches_fwd_fp8;
    uint64_t launches_bwd_bf16;
    uint64_t launches_fwd_b256;
    uint64_t launches_fwd_cg2;
    uint64_t launches_fwd_fp8_cg2;
} RtFlashFa4State;

typedef struct {
    uint64_t kind;
    uint64_t ptr;
    int64_t b;
    int64_t h;
    int64_t seq;
    uint64_t bshd;
    uint64_t box_d;
    uint64_t box_s;
    uint64_t swizzle;
    uint64_t l2_promo;
} W4dFa4TmapReq;

typedef struct {
    uint32_t tmap_dt;
    uint32_t rank;
    uint32_t swizzle;
    uint32_t l2_promo;
    uint64_t gdim[4];
    uint64_t gstr[3];
    uint32_t box[4];
} W4dFa4TmapPlan;

typedef struct {
    uint64_t mode;
    int64_t b;
    int64_t hq;
    int64_t hkv;
    int64_t sq;
    int64_t sk;
    int64_t d;
    uint64_t scale_bits;
    uint64_t vscale_bits;
    uint64_t causal;
    uint64_t bshd;
    uint64_t ptr_or16;
    uint64_t ptr_or4;
    uint64_t ptr_req_nz;
    uint64_t flags;
    int64_t num_sms;
} W4dFa4LaunchReq;

typedef struct {
    uint32_t variant;
    uint32_t gx;
    uint32_t gy;
    uint32_t bx;
    uint32_t smem;
    uint32_t l2p;
} W4dFa4LaunchPlan;

_Static_assert(sizeof(W4dFa4TmapReq) == 80 && offsetof(W4dFa4TmapReq, kind) == 0 && offsetof(W4dFa4TmapReq, ptr) == 8 &&
               offsetof(W4dFa4TmapReq, b) == 16 && offsetof(W4dFa4TmapReq, bshd) == 40 &&
               offsetof(W4dFa4TmapReq, l2_promo) == 72, "W4dFa4TmapReq layout");
_Static_assert(sizeof(W4dFa4TmapPlan) == 88 && offsetof(W4dFa4TmapPlan, tmap_dt) == 0 && offsetof(W4dFa4TmapPlan, gdim) == 16 &&
               offsetof(W4dFa4TmapPlan, gstr) == 48 && offsetof(W4dFa4TmapPlan, box) == 72, "W4dFa4TmapPlan layout");
_Static_assert(sizeof(W4dFa4LaunchReq) == 128 && offsetof(W4dFa4LaunchReq, mode) == 0 && offsetof(W4dFa4LaunchReq, d) == 48 &&
               offsetof(W4dFa4LaunchReq, scale_bits) == 56 && offsetof(W4dFa4LaunchReq, flags) == 112 &&
               offsetof(W4dFa4LaunchReq, num_sms) == 120, "W4dFa4LaunchReq layout");
_Static_assert(sizeof(W4dFa4LaunchPlan) == 24 && offsetof(W4dFa4LaunchPlan, variant) == 0 &&
               offsetof(W4dFa4LaunchPlan, gx) == 4 && offsetof(W4dFa4LaunchPlan, gy) == 8 &&
               offsetof(W4dFa4LaunchPlan, bx) == 12 && offsetof(W4dFa4LaunchPlan, smem) == 16 &&
               offsetof(W4dFa4LaunchPlan, l2p) == 20, "W4dFa4LaunchPlan layout");

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_fa4_checked_nwork(int64_t b, int64_t hq, int64_t seq, int64_t tile);
extern int64_t w4d_fa4_plan_tmap(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4d_fa4_plan_launch(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
#endif

static inline uint64_t rt_fa4_sm100_cg2_launches(const RtState *st) {
    const RtFlashB128State *bs = st ? (const RtFlashB128State *)st->flash_b128_state : NULL;
    const RtFlashFa4State *fs = bs ? (const RtFlashFa4State *)bs->fa4_state : NULL;
    return fs ? fs->launches_fwd_cg2 : (uint64_t)0;
}

static inline uint64_t rt_fa4_sm100_fp8_cg2_launches(const RtState *st) {
    const RtFlashB128State *bs = st ? (const RtFlashB128State *)st->flash_b128_state : NULL;
    const RtFlashFa4State *fs = bs ? (const RtFlashFa4State *)bs->fa4_state : NULL;
    return fs ? fs->launches_fwd_fp8_cg2 : (uint64_t)0;
}

static inline void rt_fa4_sm100_info(
    const RtState *st, int *ready, uint64_t *fwd_bf16, uint64_t *fwd_fp8,
    uint64_t *bwd_bf16, uint64_t *fwd_b256
) {
    const RtFlashB128State *bs = st ? (const RtFlashB128State *)st->flash_b128_state : NULL;
    const RtFlashFa4State *fs = bs ? (const RtFlashFa4State *)bs->fa4_state : NULL;
    if (ready) *ready = (fs && fs->ready) ? 1 : 0;
    if (fwd_bf16) *fwd_bf16 = fs ? fs->launches_fwd_bf16 : (uint64_t)0;
    if (fwd_fp8)  *fwd_fp8  = fs ? fs->launches_fwd_fp8  : (uint64_t)0;
    if (bwd_bf16) *bwd_bf16 = fs ? fs->launches_bwd_bf16 : (uint64_t)0;
    if (fwd_b256) *fwd_b256 = fs ? fs->launches_fwd_b256 : (uint64_t)0;
}

static inline void rt_fa4_sm100_shutdown(RtState *st, void *vfa4) {
    RtFlashFa4State *fs = (RtFlashFa4State *)vfa4;
    if (!fs) return;
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    if (st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuModuleUnload) {
        if (fs->cg2_mod) (void)st->cu.cuModuleUnload(fs->cg2_mod);
        if (fs->mod)     (void)st->cu.cuModuleUnload(fs->mod);
    } else if (cap_blocked) {
        if (fs->cg2_mod) (void)rt_cublas_defer_stuck_handle((void *)fs->cg2_mod);
        if (fs->mod)     (void)rt_cublas_defer_stuck_handle((void *)fs->mod);
    }
    if (fs->cu_lib) dlclose(fs->cu_lib);
    free(fs);
}

static inline RtFlashFa4State *rt_fa4_sm100_get_state(RtState *st, bool create) {
    if (!st) return NULL;
    RtFlashB128State *bs = (RtFlashB128State *)st->flash_b128_state;
    if (!bs) {
        if (!create) return NULL;
        bs = (RtFlashB128State *)calloc(1, sizeof(*bs));
        if (!bs) return NULL;
        st->flash_b128_state = bs;
        st->flash_b128_teardown = rt_flash_b128_shutdown;
    }
    if (!bs->fa4_state && create) {
        bs->fa4_state = calloc(1, sizeof(RtFlashFa4State));
    }
    return (RtFlashFa4State *)bs->fa4_state;
}

static inline bool rt_fa4_sm100_disabled(void) {
    const char *env = getenv("ALIEN_ML_FA4_SM100");
    return env != NULL && strcmp(env, "0") == 0;
}

static inline bool rt_fa4_sm100_prepare(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (fs && fs->tried) return fs->ready;
    if (st->cu.is_capturing) return false;
    fs = rt_fa4_sm100_get_state(st, true);
    if (!fs) return false;
    fs->tried = true;
    if (rt_fa4_sm100_disabled()) return false;

    int maj = 0, min_cc = 0, sms = 152;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS || maj < 10) {
        fs->cc_major = maj;
        return false;
    }
    (void)st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev);
    (void)st->cu.cuDeviceGetAttribute(&sms, RT_FA4_DEV_MULTIPROC_COUNT, st->cu.dev);
    fs->cc_major = maj;
    fs->cc_minor = min_cc;
    fs->num_sms = (sms > 0) ? sms : 152;
    fs->max_smem_optin = st->cu.max_smem_per_block_optin;
    if (st->cu.max_smem_per_block_optin < RT_FA4_SMEM_FWD_BF16_B256) return false;

    void *dl_h = st->cu.dl_handle;
    if (!dl_h) {
        fs->cu_lib = dlopen("libcuda.so.1", RTLD_LAZY);
        dl_h = fs->cu_lib;
    }
    if (dl_h) {
        void *s_tmap = dlsym(dl_h, "cuTensorMapEncodeTiled");
        if (s_tmap) memcpy(&fs->fn_tmap_encode, &s_tmap, sizeof(fs->fn_tmap_encode));
        void *s_attr = dlsym(dl_h, "cuFuncSetAttribute");
        if (s_attr) memcpy(&fs->fn_set_attr, &s_attr, sizeof(fs->fn_set_attr));
        void *s_lex = dlsym(dl_h, "cuLaunchKernelEx");
        if (s_lex) memcpy(&fs->fn_launch_ex, &s_lex, sizeof(fs->fn_launch_ex));
    }
    if (!fs->fn_set_attr && st->cu.cuFuncSetAttribute) fs->fn_set_attr = st->cu.cuFuncSetAttribute;
    if (!fs->fn_tmap_encode || !fs->fn_set_attr) return false;

#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_FLASH_FA4_SM100_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod)
        return false;

    CUfunction f0 = NULL, f1 = NULL, f0_256 = NULL, f1_256 = NULL;
    CUfunction f2 = NULL, f2_256 = NULL, f3 = NULL, f4 = NULL;
    if (st->cu.cuModuleGetFunction(&f0,     mod, "fa4_fwd_bf16_bhsd_d128")      != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f1,     mod, "fa4_fwd_bf16_bshd_d128")      != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f0_256, mod, "fa4_fwd_bf16_bhsd_b256_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f1_256, mod, "fa4_fwd_bf16_bshd_b256_d128") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f2,     mod, "fa4_fwd_fp8_bhsd_d128")       != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f2_256, mod, "fa4_fwd_fp8_bhsd_b256_d128")  != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f3,     mod, "fa4_bwd_bf16_bhsd_d128")      != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&f4,     mod, "fa4_bwd_bf16_bshd_d128")      != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }

    if (fs->fn_set_attr(f0,     RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_FWD_BF16)      != CUDA_SUCCESS ||
        fs->fn_set_attr(f1,     RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_FWD_BF16)      != CUDA_SUCCESS ||
        fs->fn_set_attr(f0_256, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_FWD_BF16_B256) != CUDA_SUCCESS ||
        fs->fn_set_attr(f1_256, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_FWD_BF16_B256) != CUDA_SUCCESS ||
        fs->fn_set_attr(f2,     RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_FWD_FP8)       != CUDA_SUCCESS ||
        fs->fn_set_attr(f2_256, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_FWD_FP8_B256)  != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }

    bool bwd_ok = false;
    if (st->cu.max_smem_per_block_optin >= RT_FA4_SMEM_BWD_BF16 &&
        fs->fn_set_attr(f3, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_BWD_BF16) == CUDA_SUCCESS &&
        fs->fn_set_attr(f4, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_SMEM_BWD_BF16) == CUDA_SUCCESS) {
        bwd_ok = true;
    }

    bool cg2_ok = false;
    CUmodule cg2_mod = NULL;
    CUfunction f_cg2_bhsd = NULL, f_cg2_bshd = NULL, f_cg2_fp8_bhsd = NULL;
    if (fs->fn_launch_ex && st->cu.max_smem_per_block_optin >= RT_FA4_CG2_SMEM_FWD_BF16 &&
        st->cu.cuModuleLoadDataEx(&cg2_mod, RT_FLASH_FA4_CG2_SM100_PTX, 0, NULL, NULL) == CUDA_SUCCESS && cg2_mod) {
        if (st->cu.cuModuleGetFunction(&f_cg2_bhsd, cg2_mod, "fa4_fwd_cg2_bf16_bhsd_d128") == CUDA_SUCCESS &&
            st->cu.cuModuleGetFunction(&f_cg2_bshd, cg2_mod, "fa4_fwd_cg2_bf16_bshd_d128") == CUDA_SUCCESS &&
            fs->fn_set_attr(f_cg2_bhsd, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_CG2_SMEM_FWD_BF16) == CUDA_SUCCESS &&
            fs->fn_set_attr(f_cg2_bshd, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_CG2_SMEM_FWD_BF16) == CUDA_SUCCESS) {
            cg2_ok = true;
            /* Resolve optional FP8 CG2 symbol independently so a missing FP8 symbol never disables BF16 CG2. */
            if (st->cu.cuModuleGetFunction(&f_cg2_fp8_bhsd, cg2_mod, "fa4_fwd_cg2_fp8_bhsd_d128") != CUDA_SUCCESS ||
                fs->fn_set_attr(f_cg2_fp8_bhsd, RT_FA4_ATTR_MAX_DYN_SMEM, RT_FA4_CG2_SMEM_FWD_FP8) != CUDA_SUCCESS) {
                f_cg2_fp8_bhsd = NULL;
            }
        } else {
            (void)st->cu.cuModuleUnload(cg2_mod);
            cg2_mod = NULL;
            f_cg2_bhsd = NULL;
            f_cg2_bshd = NULL;
            f_cg2_fp8_bhsd = NULL;
        }
    }

    fs->mod = mod;
    fs->cg2_mod = cg2_mod;
    fs->fn_fwd_bf16_bhsd      = f0;
    fs->fn_fwd_bf16_bshd      = f1;
    fs->fn_fwd_bf16_bhsd_b256 = f0_256;
    fs->fn_fwd_bf16_bshd_b256 = f1_256;
    fs->fn_fwd_cg2_bhsd       = f_cg2_bhsd;
    fs->fn_fwd_cg2_bshd       = f_cg2_bshd;
    fs->fn_fwd_cg2_fp8_bhsd   = f_cg2_fp8_bhsd;
    fs->fn_fwd_fp8_bhsd       = f2;
    fs->fn_fwd_fp8_bhsd_b256  = f2_256;
    fs->fn_bwd_bf16_bhsd      = f3;
    fs->fn_bwd_bf16_bshd      = f4;
    fs->bwd_ready = bwd_ok;
    fs->cg2_ready = cg2_ok;
    fs->ready = true;
    return true;
#endif
}

static inline uint64_t rt_fa4_env_code(const char *name) {
    const char *e = getenv(name);
    if (!e) return 0u;
    if (strcmp(e, "0") == 0) return 1u;
    if (strcmp(e, "1") == 0) return 2u;
    return 0u;
}

static inline bool rt_fa4_checked_nwork(int b, int hq, int seq, int tile, int64_t *out) {
#ifdef ALIEN_ML_HAVE_W4D_LEAVES
    int64_t nw = w4d_fa4_checked_nwork(b, hq, seq, tile);
    if (nw <= 0) return false;
    if (out) *out = nw;
    return true;
#else
    if (b <= 0 || hq <= 0 || seq <= 0 || tile <= 0) return false;
    uint64_t bh = 0ULL;
    uint64_t nw = 0ULL;
    if (__builtin_mul_overflow((uint64_t)b, (uint64_t)hq, &bh) || bh > (uint64_t)INT32_MAX) return false;
    uint64_t nt = ((uint64_t)seq + (uint64_t)(tile - 1)) / (uint64_t)tile;
    if (nt == 0ULL || __builtin_mul_overflow(bh, nt, &nw) || nw > 0x3fffffffULL) return false;
    if (out) *out = (int64_t)nw;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static inline bool rt_fa4_encode_tmap(const RtFlashFa4State *fs, RtFa4TensorMap *out, uint64_t kind,
                                      CUdeviceptr ptr, int b, int h, int seq, int bshd,
                                      uint32_t box_d, uint32_t box_s, uint32_t swz, uint32_t l2p) {
    if (!fs || !fs->fn_tmap_encode || !out) return false;
    W4dFa4TmapReq r = { kind, (uint64_t)ptr, b, h, seq, (uint64_t)(bshd != 0), box_d, box_s, swz, l2p };
    W4dFa4TmapPlan p;
    memset(&p, 0, sizeof(p));
    if (!w4d_fa4_plan_tmap((const uint8_t *)&r, (int64_t)sizeof(r), (uint8_t *)&p, (int64_t)sizeof(p))) return false;
    const uint32_t estr[4] = { 1u, 1u, 1u, 1u };
    return fs->fn_tmap_encode(out, (int)p.tmap_dt, p.rank, (void *)(uintptr_t)ptr,
                              p.gdim, p.gstr, p.box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                              (int)p.swizzle, (int)p.l2_promo, RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
}

static inline bool rt_fa4_encode_bf16_tmap(const RtFlashFa4State *fs, RtFa4TensorMap *out, CUdeviceptr ptr,
                                           int b, int h, int seq, int bshd) {
    return rt_fa4_encode_tmap(fs, out, 0u, ptr, b, h, seq, bshd, 64u, 128u, RT_FA4_TMAP_SWIZZLE_128B, RT_FA4_TMAP_L2_128B);
}

static inline bool rt_fa4_encode_fp8_tmap(const RtFlashFa4State *fs, RtFa4TensorMap *out, CUdeviceptr ptr,
                                          int b, int h, int seq) {
    return rt_fa4_encode_tmap(fs, out, 1u, ptr, b, h, seq, 0, 128u, 128u, RT_FA4_TMAP_SWIZZLE_128B, RT_FA4_TMAP_L2_128B);
}

static inline bool rt_fa4_encode_f32_dq_tmap(const RtFlashFa4State *fs, RtFa4TensorMap *out, CUdeviceptr ptr,
                                             int b, int h, int seq, int bshd) {
    return rt_fa4_encode_tmap(fs, out, 2u, ptr, b, h, seq, bshd, 32u, 128u, RT_FA4_TMAP_SWIZZLE_128B, 0u);
}

static inline uint64_t rt_fa4_build_flags(const RtState *st, const RtFlashFa4State *fs) {
    return (st->deterministic ? 1u : 0u) |
           (fs->cg2_ready ? 2u : 0u) |
           (fs->fn_fwd_cg2_fp8_bhsd ? 4u : 0u) |
           (fs->bwd_ready ? 8u : 0u) |
           (rt_fa4_env_code("ALIEN_ML_FA4_CG2") << 4) |
           (rt_fa4_env_code("ALIEN_ML_FA4_B256") << 6) |
           (rt_fa4_env_code("ALIEN_ML_FA4_BWD") << 8);
}

static inline int rt_fa4_launch_cg2(RtState *st, const RtFlashFa4State *fs, CUfunction fn,
                                    const W4dFa4LaunchPlan *lp, void **params,
                                    const char *tag, char *errcode, char *errbuf, size_t errsz) {
    RtFa4Cg2LaunchAttr attr;
    memset(&attr, 0, sizeof(attr));
    attr.id = RT_FA4_CG2_LAUNCH_ATTR_CLUSTER_DIM;
    attr.value.cluster_dim.x = 2u;
    attr.value.cluster_dim.y = 1u;
    attr.value.cluster_dim.z = 1u;
    RtFa4Cg2LaunchConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.gx = lp->gx;
    cfg.gy = 1u;
    cfg.gz = 1u;
    cfg.bx = lp->bx;
    cfg.by = 1u;
    cfg.bz = 1u;
    cfg.smem = lp->smem;
    cfg.stream = st->cu.stream;
    cfg.attrs = &attr;
    cfg.nattrs = 1u;
    CUresult cr = fs->fn_launch_ex(&cfg, fn, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz) snprintf(errbuf, errsz, "FA4 sm_100 %s launch failed: %d", tag, (int)cr);
        return -1;
    }
    return 1;
}
#endif

/* Native Blackwell FA4 BF16 Persistent Forward (BHSD or BSHD, D=128, Sq>=128).
 * Auto-selects Br=256 2-WG ping-pong (320 threads) when Sq>=256 and >= num_sms Q-pairs.
 * Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes scale*log2(e) to 0.0f (-Inf * 0.0f = NaN).
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_bf16_fwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
    CUdeviceptr o, CUdeviceptr lse, CUdeviceptr norm,
    int b, int hq, int hkv, int sq, int sk, int d,
    float scale, int causal, int bshd,
    char *errcode, char *errbuf, size_t errsz
) {
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st; (void)q; (void)k; (void)v; (void)o; (void)lse; (void)norm;
    (void)b; (void)hq; (void)hkv; (void)sq; (void)sk; (void)d;
    (void)scale; (void)causal; (void)bshd; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
#else
    if (d != 128 || sq < 128 || sk < 1 || !q || !k || !v || !o || !rt_fa4_sm100_prepare(st)) return 0;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs || !fs->ready) return 0;
    uint32_t sb = 0u;
    memcpy(&sb, &scale, 4u);
    W4dFa4LaunchReq lr = {
        0u, b, hq, hkv, sq, sk, d, sb, 0u, (uint64_t)causal, (uint64_t)(bshd != 0),
        (uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)o, (uint64_t)lse | (uint64_t)norm,
        1u, rt_fa4_build_flags(st, fs), fs->num_sms
    };
    W4dFa4LaunchPlan lp;
    memset(&lp, 0, sizeof(lp));
    if (!w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp))) return 0;
    RtFa4TensorMap tmq, tmk, tmv;
    if (lp.variant == 1u) {
        if (rt_fa4_encode_tmap(fs, &tmq, 0u, q, b, hq, sq, bshd, 64u, 128u, RT_FA4_TMAP_SWIZZLE_128B, lp.l2p) &&
            rt_fa4_encode_tmap(fs, &tmk, 0u, k, b, hkv, sk, bshd, 64u, 64u, RT_FA4_TMAP_SWIZZLE_128B, lp.l2p) &&
            rt_fa4_encode_tmap(fs, &tmv, 0u, v, b, hkv, sk, bshd, 64u, 128u, RT_FA4_TMAP_SWIZZLE_128B, lp.l2p)) {
            void *p[] = { &tmq, &tmk, &tmv, &q, &k, &v, &o, &lse, &norm, &b, &hq, &hkv, &sq, &sk, &scale, &causal };
            int rc = rt_fa4_launch_cg2(st, fs, bshd ? fs->fn_fwd_cg2_bshd : fs->fn_fwd_cg2_bhsd,
                                       &lp, p, "CG2 BF16 fwd", errcode, errbuf, errsz);
            if (rc > 0) {
                fs->launches_fwd_bf16++;
                fs->launches_fwd_cg2++;
                st->cuda_launches++;
            }
            return rc;
        }
        lr.flags &= ~2ULL;
        if (!w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp))) return 0;
    }
    if (!rt_fa4_encode_bf16_tmap(fs, &tmq, q, b, hq, sq, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmk, k, b, hkv, sk, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmv, v, b, hkv, sk, bshd)) {
        return 0;
    }
    CUfunction fn = (lp.variant == 2u) ? (bshd ? fs->fn_fwd_bf16_bshd_b256 : fs->fn_fwd_bf16_bhsd_b256)
                                       : (bshd ? fs->fn_fwd_bf16_bshd      : fs->fn_fwd_bf16_bhsd);
    void *params[] = { &tmq, &tmk, &tmv, &o, &lse, &norm, &b, &hq, &hkv, &sq, &sk, &scale, &causal };
    CUresult cr = st->cu.cuLaunchKernel(fn, lp.gx, 1u, 1u, lp.bx, 1u, 1u, lp.smem, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FA4 sm_100 BF16 fwd launch failed: %d", (int)cr);
        return -1;
    }
    fs->launches_fwd_bf16++;
    if (lp.variant == 2u) fs->launches_fwd_b256++;
    st->cuda_launches++;
    return 1;
#endif
}

/* Native Blackwell FA4 FP8 E4M3 Persistent Forward (BHSD, D=128, zero V-transpose scratch!).
 * Auto-selects Br=256 2-WG ping-pong (320 threads, hardware ex2) when Sq>=256 and >= num_sms Q-pairs.
 * Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes qk_scale*log2(e) to 0.0f (-Inf * 0.0f = NaN).
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_fp8_fwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
    CUdeviceptr o, CUdeviceptr lse,
    int b, int hq, int hkv, int sq, int sk, int d,
    float qk_scale, float v_scale, int causal,
    char *errcode, char *errbuf, size_t errsz
) {
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st; (void)q; (void)k; (void)v; (void)o; (void)lse;
    (void)b; (void)hq; (void)hkv; (void)sq; (void)sk; (void)d;
    (void)qk_scale; (void)v_scale; (void)causal; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
#else
    if (d != 128 || sq < 1 || sk < 16 || !q || !k || !v || !o || !rt_fa4_sm100_prepare(st)) return 0;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs || !fs->ready) return 0;
    uint32_t sb = 0u;
    uint32_t vb = 0u;
    memcpy(&sb, &qk_scale, 4u);
    memcpy(&vb, &v_scale, 4u);
    W4dFa4LaunchReq lr = {
        1u, b, hq, hkv, sq, sk, d, sb, vb, (uint64_t)causal, 0u,
        (uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)o, (uint64_t)lse,
        1u, rt_fa4_build_flags(st, fs), fs->num_sms
    };
    W4dFa4LaunchPlan lp;
    memset(&lp, 0, sizeof(lp));
    if (!w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp))) return 0;
    RtFa4TensorMap tmq, tmk, tmv;
    if (lp.variant == 1u) {
        if (rt_fa4_encode_tmap(fs, &tmq, 1u, q, b, hq, sq, 0, 128u, 128u, RT_FA4_TMAP_SWIZZLE_128B, lp.l2p) &&
            rt_fa4_encode_tmap(fs, &tmk, 1u, k, b, hkv, sk, 0, 128u, 64u, RT_FA4_TMAP_SWIZZLE_128B, lp.l2p) &&
            rt_fa4_encode_tmap(fs, &tmv, 1u, v, b, hkv, sk, 0, 64u, 128u, RT_FA4_CG2_TMAP_SWIZZLE_64B, lp.l2p)) {
            void *p[] = { &tmq, &tmk, &tmv, &q, &k, &v, &o, &lse, &b, &hq, &hkv, &sq, &sk, &qk_scale, &v_scale, &causal };
            int rc = rt_fa4_launch_cg2(st, fs, fs->fn_fwd_cg2_fp8_bhsd, &lp, p, "CG2 FP8 fwd", errcode, errbuf, errsz);
            if (rc > 0) {
                fs->launches_fwd_fp8++;
                fs->launches_fwd_fp8_cg2++;
                st->cuda_launches++;
            }
            return rc;
        }
        lr.flags &= ~2ULL;
        if (!w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp))) return 0;
    }
    if (!rt_fa4_encode_fp8_tmap(fs, &tmq, q, b, hq, sq) ||
        !rt_fa4_encode_fp8_tmap(fs, &tmk, k, b, hkv, sk) ||
        !rt_fa4_encode_fp8_tmap(fs, &tmv, v, b, hkv, sk)) {
        return 0;
    }
    CUfunction fn = (lp.variant == 2u) ? fs->fn_fwd_fp8_bhsd_b256 : fs->fn_fwd_fp8_bhsd;
    void *params[] = { &tmq, &tmk, &tmv, &o, &lse, &b, &hq, &hkv, &sq, &sk, &qk_scale, &v_scale, &causal };
    CUresult cr = st->cu.cuLaunchKernel(fn, lp.gx, 1u, 1u, lp.bx, 1u, 1u, lp.smem, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FA4 sm_100 FP8 fwd launch failed: %d", (int)cr);
        return -1;
    }
    fs->launches_fwd_fp8++;
    if (lp.variant == 2u) fs->launches_fwd_b256++;
    st->cuda_launches++;
    return 1;
#endif
}

/* Native Blackwell FA4 BF16 3-WG Zero-Stall SS-dK L2-Resident Backward (BHSD or BSHD, D=128).
 * Caller has already run flash_train_prep_bf16 (or accum mode: delta reused, dK/dV zeroed if groups > 1).
 * Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes scale*log2(e) to 0.0f (-Inf * 0.0f = NaN).
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_bf16_bwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr dout,
    CUdeviceptr norm, CUdeviceptr delta, CUdeviceptr dq, CUdeviceptr dk, CUdeviceptr dv,
    int b, int hq, int hkv, int sq, int sk, int d,
    float scale, int causal, int bshd,
    char *errcode, char *errbuf, size_t errsz
) {
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st; (void)q; (void)k; (void)v; (void)dout; (void)norm; (void)delta;
    (void)dq; (void)dk; (void)dv; (void)b; (void)hq; (void)hkv; (void)sq; (void)sk; (void)d;
    (void)scale; (void)causal; (void)bshd; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
#else
    if (st->deterministic || d != 128 || sq < 1 || sk < 1 ||
        !q || !k || !v || !dout || !norm || !delta || !dq || !dk || !dv || !rt_fa4_sm100_prepare(st)) {
        return 0;
    }
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs || !fs->ready || !fs->bwd_ready) return 0;
    uint32_t sb = 0u;
    memcpy(&sb, &scale, 4u);
    W4dFa4LaunchReq lr = {
        2u, b, hq, hkv, sq, sk, d, sb, 0u, (uint64_t)causal, (uint64_t)(bshd != 0),
        (uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)dout | (uint64_t)dq | (uint64_t)dk | (uint64_t)dv,
        (uint64_t)norm | (uint64_t)delta, 1u, rt_fa4_build_flags(st, fs), fs->num_sms
    };
    W4dFa4LaunchPlan lp;
    memset(&lp, 0, sizeof(lp));
    if (!w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp))) return 0;
    RtFa4TensorMap tmq, tmk, tmv, tmdo, tmdq;
    if (!rt_fa4_encode_bf16_tmap(fs, &tmq, q, b, hq, sq, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmk, k, b, hkv, sk, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmv, v, b, hkv, sk, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmdo, dout, b, hq, sq, bshd) ||
        !rt_fa4_encode_f32_dq_tmap(fs, &tmdq, dq, b, hq, sq, bshd)) {
        return 0;
    }
    CUfunction fn = bshd ? fs->fn_bwd_bf16_bshd : fs->fn_bwd_bf16_bhsd;
    void *params[] = { &tmq, &tmk, &tmv, &tmdo, &tmdq, &norm, &delta, &dk, &dv, &b, &hq, &hkv, &sq, &sk, &scale, &causal };
    CUresult cr = st->cu.cuLaunchKernel(fn, lp.gx, lp.gy, 1u, lp.bx, 1u, 1u, lp.smem, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FA4 sm_100 BF16 bwd launch failed: %d", (int)cr);
        return -1;
    }
    fs->launches_bwd_bf16++;
    st->cuda_launches++;
    return 1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_FLASH_FA4_SM100_H */
