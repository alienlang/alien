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

static inline bool rt_fa4_checked_nwork(int b, int hq, int seq, int tile, int64_t *out) {
    if (!out || b <= 0 || hq <= 0 || seq <= 0 || tile <= 0) return false;
    uint64_t bh = (uint64_t)b * (uint64_t)hq;
    if (bh > (uint64_t)INT32_MAX) return false;
    uint64_t nt = ((uint64_t)seq + (uint64_t)tile - 1ULL) / (uint64_t)tile;
    uint64_t nw = 0;
    if (__builtin_mul_overflow(bh, nt, &nw) || nw == 0ULL || nw > 0x3FFFFFFFULL) return false;
    *out = (int64_t)nw;
    return true;
}

static inline bool rt_fa4_encode_bf16_tmap(
    const RtFlashFa4State *fs, RtFa4TensorMap *out, CUdeviceptr ptr,
    int b, int h, int seq, int bshd
) {
    if (!fs || !fs->fn_tmap_encode || !out || !ptr || b <= 0 || h <= 0 || seq <= 0) return false;
    if (((uint64_t)ptr & 15ULL) != 0ULL) return false;
    if (!bshd) {
        uint64_t bh = (uint64_t)b * (uint64_t)h;
        if (bh > (uint64_t)INT32_MAX) return false;
        uint64_t s_stride = (uint64_t)seq * 256ULL;
        if (s_stride >= (1ULL << 40)) return false;
        uint64_t gdim[3] = { 128ULL, (uint64_t)seq, bh };
        uint64_t gstr[2] = { 256ULL, s_stride };
        uint32_t box[3]  = { 64u, 128u, 1u };
        uint32_t estr[3] = { 1u, 1u, 1u };
        return fs->fn_tmap_encode(out, RT_FA4_TMAP_DT_BFLOAT16, 3u, (void *)(uintptr_t)ptr,
                                  gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                                  RT_FA4_TMAP_SWIZZLE_128B, RT_FA4_TMAP_L2_128B,
                                  RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
    } else {
        uint64_t h_stride = (uint64_t)h * 256ULL;
        uint64_t b_stride = 0;
        if (__builtin_mul_overflow((uint64_t)seq, h_stride, &b_stride) || b_stride >= (1ULL << 40))
            return false;
        uint64_t gdim[4] = { 128ULL, (uint64_t)h, (uint64_t)seq, (uint64_t)b };
        uint64_t gstr[3] = { 256ULL, h_stride, b_stride };
        uint32_t box[4]  = { 64u, 1u, 128u, 1u };
        uint32_t estr[4] = { 1u, 1u, 1u, 1u };
        return fs->fn_tmap_encode(out, RT_FA4_TMAP_DT_BFLOAT16, 4u, (void *)(uintptr_t)ptr,
                                  gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                                  RT_FA4_TMAP_SWIZZLE_128B, RT_FA4_TMAP_L2_128B,
                                  RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
    }
}

static inline bool rt_fa4_encode_fp8_tmap(
    const RtFlashFa4State *fs, RtFa4TensorMap *out, CUdeviceptr ptr,
    int b, int h, int seq
) {
    if (!fs || !fs->fn_tmap_encode || !out || !ptr || b <= 0 || h <= 0 || seq <= 0) return false;
    if (((uint64_t)ptr & 15ULL) != 0ULL) return false;
    uint64_t bh = (uint64_t)b * (uint64_t)h;
    if (bh > (uint64_t)INT32_MAX) return false;
    uint64_t s_stride = (uint64_t)seq * 128ULL;
    if (s_stride >= (1ULL << 40)) return false;
    uint64_t gdim[3] = { 128ULL, (uint64_t)seq, bh };
    uint64_t gstr[2] = { 128ULL, s_stride };
    uint32_t box[3]  = { 128u, 128u, 1u };
    uint32_t estr[3] = { 1u, 1u, 1u };
    return fs->fn_tmap_encode(out, RT_FA4_TMAP_DT_UINT8, 3u, (void *)(uintptr_t)ptr,
                              gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                              RT_FA4_TMAP_SWIZZLE_128B, RT_FA4_TMAP_L2_128B,
                              RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
}

static inline bool rt_fa4_encode_f32_dq_tmap(
    const RtFlashFa4State *fs, RtFa4TensorMap *out, CUdeviceptr ptr,
    int b, int h, int seq, int bshd
) {
    if (!fs || !fs->fn_tmap_encode || !out || !ptr || b <= 0 || h <= 0 || seq <= 0) return false;
    if (((uint64_t)ptr & 15ULL) != 0ULL) return false;
    if (!bshd) {
        uint64_t bh = (uint64_t)b * (uint64_t)h;
        if (bh > (uint64_t)INT32_MAX) return false;
        uint64_t s_stride = (uint64_t)seq * 512ULL;
        if (s_stride >= (1ULL << 40)) return false;
        uint64_t gdim[3] = { 128ULL, (uint64_t)seq, bh };
        uint64_t gstr[2] = { 512ULL, s_stride };
        uint32_t box[3]  = { 32u, 128u, 1u };
        uint32_t estr[3] = { 1u, 1u, 1u };
        return fs->fn_tmap_encode(out, RT_FA4_TMAP_DT_FLOAT32, 3u, (void *)(uintptr_t)ptr,
                                  gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                                  RT_FA4_TMAP_SWIZZLE_128B, 0,
                                  RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
    } else {
        uint64_t h_stride = (uint64_t)h * 512ULL;
        uint64_t b_stride = 0;
        if (__builtin_mul_overflow((uint64_t)seq, h_stride, &b_stride) || b_stride >= (1ULL << 40))
            return false;
        uint64_t gdim[4] = { 128ULL, (uint64_t)h, (uint64_t)seq, (uint64_t)b };
        uint64_t gstr[3] = { 512ULL, h_stride, b_stride };
        uint32_t box[4]  = { 32u, 1u, 128u, 1u };
        uint32_t estr[4] = { 1u, 1u, 1u, 1u };
        return fs->fn_tmap_encode(out, RT_FA4_TMAP_DT_FLOAT32, 4u, (void *)(uintptr_t)ptr,
                                  gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                                  RT_FA4_TMAP_SWIZZLE_128B, 0,
                                  RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
    }
}

static inline bool rt_fa4_b256_enabled(int64_t sq, int64_t nwork_pairs, int num_sms) {
    const char *env = getenv("ALIEN_ML_FA4_B256");
    if (env && strcmp(env, "0") == 0) return false;
    if (sq < 256) return false;
    if (env && strcmp(env, "1") == 0) return true;
    return nwork_pairs >= (int64_t)num_sms;
}

/* Native Blackwell FA4 BF16 Persistent Forward (BHSD or BSHD, D=128, Sq>=128).
 * Auto-selects Br=256 2-WG ping-pong (320 threads) when Sq>=256 and >= num_sms Q-pairs.
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_bf16_fwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
    CUdeviceptr o, CUdeviceptr lse, CUdeviceptr norm,
    int b, int hq, int hkv, int sq, int sk, int d,
    float scale, int causal, int bshd,
    char *errcode, char *errbuf, size_t errsz
) {
    if (d != 128 || sq < 128 || sk < 1 || b < 1 || hq < 1 || hkv < 1 || (hq % hkv) != 0) return 0;
    /* Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes scale*log2(e) to 0.0f (-Inf * 0.0f = NaN). */
    if (!(scale >= 1e-37f) || !isfinite(scale) || !isfinite(scale * 1.4426950408889634f)) return 0;
    if (!q || !k || !v || !o) return 0;
    if ((((uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)o) & 15ULL) != 0ULL) return 0;
    if ((((uint64_t)lse | (uint64_t)norm) & 3ULL) != 0ULL) return 0;
    if (!rt_fa4_sm100_prepare(st)) return 0;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs || !fs->ready) return 0;

    int64_t nwork_cg2 = 0;
    if (!st->deterministic && fs->cg2_ready && sk >= 128 &&
        rt_fa4_checked_nwork(b, hq, sq, 512, &nwork_cg2) &&
        rt_fa4_cg2_enabled(sq, nwork_cg2)) {
        int l2p = (sk >= 16384) ? RT_FA4_TMAP_L2_128B : 0;
        RtFa4TensorMap tmq_c, tmk_c, tmv_c;
        if (rt_fa4_cg2_encode_half_tmap(fs->fn_tmap_encode, &tmq_c, q, b, hq,  sq, bshd, 128u, l2p) &&
            rt_fa4_cg2_encode_half_tmap(fs->fn_tmap_encode, &tmk_c, k, b, hkv, sk, bshd,  64u, l2p) &&
            rt_fa4_cg2_encode_half_tmap(fs->fn_tmap_encode, &tmv_c, v, b, hkv, sk, bshd, 128u, l2p)) {
            int64_t max_cl = (int64_t)(fs->num_sms / 2);
            if (max_cl < 1) max_cl = 1;
            unsigned int gcl = (unsigned int)((nwork_cg2 < max_cl) ? nwork_cg2 : max_cl);
            RtFa4Cg2LaunchAttr attr;
            memset(&attr, 0, sizeof(attr));
            attr.id = RT_FA4_CG2_LAUNCH_ATTR_CLUSTER_DIM;
            attr.value.cluster_dim.x = 2u;
            attr.value.cluster_dim.y = 1u;
            attr.value.cluster_dim.z = 1u;
            RtFa4Cg2LaunchConfig cfg;
            memset(&cfg, 0, sizeof(cfg));
            cfg.gx = gcl * 2u; cfg.gy = 1u; cfg.gz = 1u;
            cfg.bx = 384u;     cfg.by = 1u; cfg.bz = 1u;
            cfg.smem = (unsigned int)RT_FA4_CG2_SMEM_FWD_BF16;
            cfg.stream = st->cu.stream;
            cfg.attrs = &attr;
            cfg.nattrs = 1u;
            void *cg2_params[] = {
                &tmq_c, &tmk_c, &tmv_c, &q, &k, &v, &o, &lse, &norm,
                &b, &hq, &hkv, &sq, &sk, &scale, &causal
            };
            CUfunction fn_cg2 = bshd ? fs->fn_fwd_cg2_bshd : fs->fn_fwd_cg2_bhsd;
            CUresult cr = fs->fn_launch_ex(&cfg, fn_cg2, cg2_params, NULL);
            if (cr != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                if (errcode) strcpy(errcode, "ERR_CUDA");
                if (errbuf && errsz) snprintf(errbuf, errsz, "FA4 sm_100 CG2 BF16 fwd launch failed: %d", (int)cr);
                return -1;
            }
            fs->launches_fwd_bf16++;
            fs->launches_fwd_cg2++;
            st->cuda_launches++;
            return 1;
        }
    }

    int64_t nwork_pairs = 0, nwork_b128 = 0;
    bool pairs_ok = rt_fa4_checked_nwork(b, hq, sq, 256, &nwork_pairs);
    bool use_b256 = pairs_ok && rt_fa4_b256_enabled(sq, nwork_pairs, fs->num_sms);
    int64_t nwork = 0;
    if (use_b256) {
        nwork = nwork_pairs;
    } else if (rt_fa4_checked_nwork(b, hq, sq, 128, &nwork_b128)) {
        nwork = nwork_b128;
    } else {
        return 0;
    }

    RtFa4TensorMap tmq, tmk, tmv;
    if (!rt_fa4_encode_bf16_tmap(fs, &tmq, q, b, hq,  sq, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmk, k, b, hkv, sk, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmv, v, b, hkv, sk, bshd))
        return 0;

    unsigned int gx = (unsigned int)((nwork < (int64_t)fs->num_sms) ? nwork : (int64_t)fs->num_sms);
    CUfunction fn = use_b256
        ? (bshd ? fs->fn_fwd_bf16_bshd_b256 : fs->fn_fwd_bf16_bhsd_b256)
        : (bshd ? fs->fn_fwd_bf16_bshd      : fs->fn_fwd_bf16_bhsd);
    unsigned int nthr = use_b256 ? 320u : 192u;
    unsigned int smem = use_b256 ? (unsigned int)RT_FA4_SMEM_FWD_BF16_B256
                                 : (unsigned int)RT_FA4_SMEM_FWD_BF16;
    void *params[] = {
        &tmq, &tmk, &tmv, &o, &lse, &norm,
        &b, &hq, &hkv, &sq, &sk, &scale, &causal
    };
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, nthr, 1u, 1u, smem,
                                        st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FA4 sm_100 BF16 fwd launch failed: %d", (int)cr);
        return -1;
    }
    fs->launches_fwd_bf16++;
    if (use_b256) fs->launches_fwd_b256++;
    st->cuda_launches++;
    return 1;
}

/* Native Blackwell FA4 FP8 E4M3 Persistent Forward (BHSD, D=128, zero V-transpose scratch!).
 * Auto-selects Br=256 2-WG ping-pong (320 threads, hardware ex2) when Sq>=256 and >= num_sms Q-pairs.
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_fp8_fwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v,
    CUdeviceptr o, CUdeviceptr lse,
    int b, int hq, int hkv, int sq, int sk, int d,
    float qk_scale, float v_scale, int causal,
    char *errcode, char *errbuf, size_t errsz
) {
    if (d != 128 || sq < 1 || sk < 16 || b < 1 || hq < 1 || hkv < 1 || (hq % hkv) != 0) return 0;
    /* Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes qk_scale*log2(e) to 0.0f (-Inf * 0.0f = NaN). */
    if (!(qk_scale >= 1e-37f) || !isfinite(qk_scale) || !isfinite(qk_scale * 1.4426950408889634f) || !isfinite(v_scale)) return 0;
    if (!q || !k || !v || !o) return 0;
    if ((((uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)o) & 15ULL) != 0ULL) return 0;
    if (((uint64_t)lse & 3ULL) != 0ULL) return 0;
    if (!rt_fa4_sm100_prepare(st)) return 0;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs || !fs->ready) return 0;

    int64_t nwork_cg2 = 0;
    if (!st->deterministic && fs->cg2_ready && fs->fn_fwd_cg2_fp8_bhsd && sk >= 128 &&
        rt_fa4_checked_nwork(b, hq, sq, 512, &nwork_cg2) &&
        rt_fa4_cg2_enabled(sq, nwork_cg2)) {
        int l2p = (sk >= 16384) ? RT_FA4_TMAP_L2_128B : 0;
        RtFa4TensorMap tmq_c, tmk_c, tmv_c;
        if (rt_fa4_cg2_encode_fp8_tmap(fs->fn_tmap_encode, &tmq_c, q, b, hq,  sq, 128u, 128u, RT_FA4_TMAP_SWIZZLE_128B, l2p) &&
            rt_fa4_cg2_encode_fp8_tmap(fs->fn_tmap_encode, &tmk_c, k, b, hkv, sk, 128u,  64u, RT_FA4_TMAP_SWIZZLE_128B, l2p) &&
            rt_fa4_cg2_encode_fp8_tmap(fs->fn_tmap_encode, &tmv_c, v, b, hkv, sk,  64u, 128u, RT_FA4_CG2_TMAP_SWIZZLE_64B, l2p)) {
            int64_t max_cl = (int64_t)(fs->num_sms / 2);
            if (max_cl < 1) max_cl = 1;
            unsigned int gcl = (unsigned int)((nwork_cg2 < max_cl) ? nwork_cg2 : max_cl);
            RtFa4Cg2LaunchAttr attr;
            memset(&attr, 0, sizeof(attr));
            attr.id = RT_FA4_CG2_LAUNCH_ATTR_CLUSTER_DIM;
            attr.value.cluster_dim.x = 2u;
            attr.value.cluster_dim.y = 1u;
            attr.value.cluster_dim.z = 1u;
            RtFa4Cg2LaunchConfig cfg;
            memset(&cfg, 0, sizeof(cfg));
            cfg.gx = gcl * 2u; cfg.gy = 1u; cfg.gz = 1u;
            cfg.bx = 384u;     cfg.by = 1u; cfg.bz = 1u;
            cfg.smem = (unsigned int)RT_FA4_CG2_SMEM_FWD_FP8;
            cfg.stream = st->cu.stream;
            cfg.attrs = &attr;
            cfg.nattrs = 1u;
            void *cg2_params[] = {
                &tmq_c, &tmk_c, &tmv_c, &q, &k, &v, &o, &lse,
                &b, &hq, &hkv, &sq, &sk, &qk_scale, &v_scale, &causal
            };
            CUresult cr = fs->fn_launch_ex(&cfg, fs->fn_fwd_cg2_fp8_bhsd, cg2_params, NULL);
            if (cr != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                if (errcode) strcpy(errcode, "ERR_CUDA");
                if (errbuf && errsz) snprintf(errbuf, errsz, "FA4 sm_100 CG2 FP8 fwd launch failed: %d", (int)cr);
                return -1;
            }
            fs->launches_fwd_fp8++;
            fs->launches_fwd_fp8_cg2++;
            st->cuda_launches++;
            return 1;
        }
    }

    int64_t nwork_pairs = 0, nwork_b128 = 0;
    bool pairs_ok = rt_fa4_checked_nwork(b, hq, sq, 256, &nwork_pairs);
    bool use_b256 = pairs_ok && rt_fa4_b256_enabled(sq, nwork_pairs, fs->num_sms);
    int64_t nwork = 0;
    if (use_b256) {
        nwork = nwork_pairs;
    } else if (rt_fa4_checked_nwork(b, hq, sq, 128, &nwork_b128)) {
        nwork = nwork_b128;
    } else {
        return 0;
    }

    RtFa4TensorMap tmq, tmk, tmv;
    if (!rt_fa4_encode_fp8_tmap(fs, &tmq, q, b, hq,  sq) ||
        !rt_fa4_encode_fp8_tmap(fs, &tmk, k, b, hkv, sk) ||
        !rt_fa4_encode_fp8_tmap(fs, &tmv, v, b, hkv, sk))
        return 0;

    unsigned int gx = (unsigned int)((nwork < (int64_t)fs->num_sms) ? nwork : (int64_t)fs->num_sms);
    CUfunction fn = use_b256 ? fs->fn_fwd_fp8_bhsd_b256 : fs->fn_fwd_fp8_bhsd;
    unsigned int nthr = use_b256 ? 320u : 192u;
    unsigned int smem = use_b256 ? (unsigned int)RT_FA4_SMEM_FWD_FP8_B256
                                 : (unsigned int)RT_FA4_SMEM_FWD_FP8;
    void *params[] = {
        &tmq, &tmk, &tmv, &o, &lse,
        &b, &hq, &hkv, &sq, &sk, &qk_scale, &v_scale, &causal
    };
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, nthr, 1u, 1u, smem,
                                        st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FA4 sm_100 FP8 fwd launch failed: %d", (int)cr);
        return -1;
    }
    fs->launches_fwd_fp8++;
    if (use_b256) fs->launches_fwd_b256++;
    st->cuda_launches++;
    return 1;
}

/* Native Blackwell FA4 BF16 3-WG Zero-Stall SS-dK L2-Resident Backward (BHSD or BSHD, D=128).
 * Caller has already run flash_train_prep_bf16 (or accum mode: delta reused, dK/dV zeroed if groups > 1).
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_bf16_bwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr dout,
    CUdeviceptr norm, CUdeviceptr delta, CUdeviceptr dq, CUdeviceptr dk, CUdeviceptr dv,
    int b, int hq, int hkv, int sq, int sk, int d,
    float scale, int causal, int bshd,
    char *errcode, char *errbuf, size_t errsz
) {
    if (st->deterministic) return 0;
    const char *bwd_env = getenv("ALIEN_ML_FA4_BWD");
    if (bwd_env && strcmp(bwd_env, "0") == 0) return 0;
    if (d != 128 || sq < 1 || sk < 1 || b < 1 || hq < 1 || hkv < 1 || (hq % hkv) != 0) return 0;
    /* Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes scale*log2(e) to 0.0f (-Inf * 0.0f = NaN). */
    if (!(scale >= 1e-37f) || !isfinite(scale) || !isfinite(scale * 1.4426950408889634f)) return 0;
    if (!q || !k || !v || !dout || !norm || !delta || !dq || !dk || !dv) return 0;
    if ((((uint64_t)q | (uint64_t)k | (uint64_t)v | (uint64_t)dout |
          (uint64_t)dq | (uint64_t)dk | (uint64_t)dv) & 15ULL) != 0ULL) return 0;
    if ((((uint64_t)norm | (uint64_t)delta) & 3ULL) != 0ULL) return 0;
    if (!rt_fa4_sm100_prepare(st)) return 0;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs || !fs->ready || !fs->bwd_ready) return 0;

    int64_t nwork = 0;
    if (!rt_fa4_checked_nwork(b, hq, sk, 128, &nwork)) return 0;
    int64_t nkt = ((int64_t)sk + 127LL) / 128LL;
    int64_t bh_tot = (int64_t)b * (int64_t)hq;
    if (nkt <= 0 || nkt > 0x3FFFFFFFLL || bh_tot <= 0 || bh_tot > 65535LL) return 0;

    RtFa4TensorMap tmq, tmk, tmv, tmdo, tmdq;
    if (!rt_fa4_encode_bf16_tmap(fs, &tmq,  q,    b, hq,  sq, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmk,  k,    b, hkv, sk, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmv,  v,    b, hkv, sk, bshd) ||
        !rt_fa4_encode_bf16_tmap(fs, &tmdo, dout, b, hq,  sq, bshd) ||
        !rt_fa4_encode_f32_dq_tmap(fs, &tmdq, dq,  b, hq,  sq, bshd))
        return 0;

    unsigned int gx = (unsigned int)nkt;
    unsigned int gy = (unsigned int)bh_tot;
    CUfunction fn = bshd ? fs->fn_bwd_bf16_bshd : fs->fn_bwd_bf16_bhsd;
    void *params[] = {
        &tmq, &tmk, &tmv, &tmdo, &tmdq, &norm, &delta, &dk, &dv,
        &b, &hq, &hkv, &sq, &sk, &scale, &causal
    };
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, 1u, 320u, 1u, 1u,
                                        (unsigned int)RT_FA4_SMEM_BWD_BF16,
                                        st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FA4 sm_100 BF16 bwd launch failed: %d", (int)cr);
        return -1;
    }
    fs->launches_bwd_bf16++;
    st->cuda_launches++;
    return 1;
}

#endif /* ALIEN_ML_RT_CUDA_FLASH_FA4_SM100_H */
