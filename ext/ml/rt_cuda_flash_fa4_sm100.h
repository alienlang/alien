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

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4D_LEAVES)
#error "rt_cuda_flash_fa4_sm100.h requires -DALIEN_ML_HAVE_W4D_LEAVES + W4D leaf .o on PTX builds"
#endif
#ifndef ALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES
#error "rt_cuda_flash_fa4_sm100.h requires -DALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES and rt_w10_flash_leaves.o"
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
    /* 231,616 B used; .align 1024 guarantees 0 B align pad (832 B headroom <= 227 KiB opt-in). */
    RT_FA4_SMEM_BWD_BF16       = 232448
};

#include "rt_cuda_flash_fa4_cg2_sm100.h"

typedef struct {
    CUmodule mod;
    CUmodule cg2_mod;
    CUfunction fns[11];     /* 0..7 base sm_100 kernels, 8..10 CG2 kernels */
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
    uint64_t launches[6];   /* 0=fwd_bf16, 1=fwd_fp8, 2=bwd_bf16, 3=fwd_b256, 4=fwd_cg2, 5=fwd_fp8_cg2 */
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

typedef struct {
    uint32_t flags, num_sms, smem[11], pad;
} W10Fa4PrepPlan;

typedef struct {
    uint64_t mode, p[9];
    int32_t b, hq, hkv, sq, sk, d, causal, bshd;
    uint32_t scale_bits, vscale_bits, state_bits;
    int32_t num_sms;
} W10Fa4TryIn;

typedef struct {
    uint32_t fn_idx, is_cg2, tag_idx, cnt_mask, n_tm, n_args;
    uint64_t args[13];
} W10Fa4ExecPlan;

#define W10_O(T, f, o) (offsetof(T, f) == (o))
#define FA4_TM(f, o) W10_O(W4dFa4TmapReq, f, o)
#define FA4_TP(f, o) W10_O(W4dFa4TmapPlan, f, o)
#define FA4_LR(f, o) W10_O(W4dFa4LaunchReq, f, o)
#define FA4_LP(f, o) W10_O(W4dFa4LaunchPlan, f, o)
#define FA4_TI(f, o) W10_O(W10Fa4TryIn, f, o)
#define FA4_EP(f, o) W10_O(W10Fa4ExecPlan, f, o)
#define FA4_CA(f, o) W10_O(RtFa4Cg2LaunchAttr, f, o)
#define FA4_CC(f, o) W10_O(RtFa4Cg2LaunchConfig, f, o)
_Static_assert(sizeof(W4dFa4TmapReq) == 80 && FA4_TM(kind, 0) && FA4_TM(ptr, 8) && FA4_TM(b, 16) && FA4_TM(h, 24) &&
               FA4_TM(seq, 32) && FA4_TM(bshd, 40) && FA4_TM(box_d, 48) && FA4_TM(box_s, 56) && FA4_TM(swizzle, 64) &&
               FA4_TM(l2_promo, 72) && sizeof(W4dFa4TmapPlan) == 88 && FA4_TP(tmap_dt, 0) && FA4_TP(rank, 4) &&
               FA4_TP(swizzle, 8) && FA4_TP(l2_promo, 12) && FA4_TP(gdim, 16) && FA4_TP(gstr, 48) && FA4_TP(box, 72), "Tmap");
_Static_assert(sizeof(W4dFa4LaunchReq) == 128 && FA4_LR(mode, 0) && FA4_LR(b, 8) && FA4_LR(hq, 16) && FA4_LR(hkv, 24) &&
               FA4_LR(sq, 32) && FA4_LR(sk, 40) && FA4_LR(d, 48) && FA4_LR(scale_bits, 56) && FA4_LR(vscale_bits, 64) &&
               FA4_LR(causal, 72) && FA4_LR(bshd, 80) && FA4_LR(ptr_or16, 88) && FA4_LR(ptr_or4, 96) &&
               FA4_LR(ptr_req_nz, 104) && FA4_LR(flags, 112) && FA4_LR(num_sms, 120), "LaunchReq");
_Static_assert(sizeof(W4dFa4LaunchPlan) == 24 && FA4_LP(variant, 0) && FA4_LP(gx, 4) && FA4_LP(gy, 8) && FA4_LP(bx, 12) &&
               FA4_LP(smem, 16) && FA4_LP(l2p, 20) && sizeof(W10Fa4PrepPlan) == 56 && W10_O(W10Fa4PrepPlan, flags, 0) &&
               W10_O(W10Fa4PrepPlan, num_sms, 4) && W10_O(W10Fa4PrepPlan, smem, 8), "LaunchPlan");
_Static_assert(sizeof(W10Fa4TryIn) == 128 && FA4_TI(mode, 0) && FA4_TI(p, 8) && FA4_TI(b, 80) && FA4_TI(hq, 84) &&
               FA4_TI(hkv, 88) && FA4_TI(sq, 92) && FA4_TI(sk, 96) && FA4_TI(d, 100) && FA4_TI(causal, 104) &&
               FA4_TI(bshd, 108) && FA4_TI(scale_bits, 112) && FA4_TI(vscale_bits, 116) && FA4_TI(state_bits, 120) &&
               FA4_TI(num_sms, 124) && sizeof(W10Fa4ExecPlan) == 128 && FA4_EP(fn_idx, 0) && FA4_EP(is_cg2, 4) &&
               FA4_EP(tag_idx, 8) && FA4_EP(cnt_mask, 12) && FA4_EP(n_tm, 16) && FA4_EP(n_args, 20) && FA4_EP(args, 24),
               "TryIn/ExecPlan");
_Static_assert(sizeof(RtFa4Cg2LaunchAttr) == 72 && FA4_CA(id, 0) && FA4_CA(value.cluster_dim.x, 8) &&
               FA4_CA(value.cluster_dim.y, 12) && FA4_CA(value.cluster_dim.z, 16) && sizeof(RtFa4Cg2LaunchConfig) == 56 &&
               FA4_CC(gx, 0) && FA4_CC(gy, 4) && FA4_CC(gz, 8) && FA4_CC(bx, 12) && FA4_CC(by, 16) && FA4_CC(bz, 20) &&
               FA4_CC(smem, 24) && FA4_CC(stream, 32) && FA4_CC(attrs, 40) && FA4_CC(nattrs, 48), "Cg2");
#undef W10_O
#undef FA4_TM
#undef FA4_TP
#undef FA4_LR
#undef FA4_LP
#undef FA4_TI
#undef FA4_EP
#undef FA4_CA
#undef FA4_CC
_Static_assert(RT_FA4_SMEM_FWD_BF16 == 165888 && RT_FA4_SMEM_FWD_BF16_B256 == 199680 && RT_FA4_SMEM_FWD_FP8 == 149504 &&
               RT_FA4_SMEM_FWD_FP8_B256 == 166912 && RT_FA4_SMEM_BWD_BF16 == 232448 && RT_FA4_CG2_SMEM_FWD_BF16 == 231424 &&
               RT_FA4_CG2_SMEM_FWD_FP8 == 165888 && RT_FA4_CG2_LAUNCH_ATTR_CLUSTER_DIM == 4 &&
               RT_FA4_TMAP_SWIZZLE_128B == 3 && RT_FA4_TMAP_L2_128B == 2 && RT_FA4_CG2_TMAP_SWIZZLE_64B == 2, "FA4 constants");

extern int64_t w10_fl_fa4_prepare_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fa4_pack_launch_req(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fa4_tmap_batch(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fa4_cg2_pack_cfg(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fa4_prepare_gate(int64_t, const uint8_t *, int64_t);
extern int64_t w10_fl_fa4_kernel_name(int64_t, uint8_t *, int64_t);
extern int64_t w10_fl_fa4_finalize_prepare(int64_t, int64_t, int64_t);
extern int64_t w10_fl_fa4_precheck(const uint8_t *, int64_t, int64_t);
extern int64_t w10_fl_fa4_pack_state_bits(int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t,
                                          const uint8_t *, int64_t);
extern int64_t w10_fl_fa4_pack_exec(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
extern int64_t w4d_fa4_checked_nwork(int64_t b, int64_t hq, int64_t seq, int64_t tile);
extern int64_t w4d_fa4_plan_tmap(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4d_fa4_plan_launch(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
#endif

static inline const RtFlashFa4State *rt_fa4_sm100_peek(const RtState *st) {
    const RtFlashB128State *bs = st ? (const RtFlashB128State *)st->flash_b128_state : NULL;
    return bs ? (const RtFlashFa4State *)bs->fa4_state : NULL;
}

static inline uint64_t rt_fa4_sm100_cg2_launches(const RtState *st) {
    const RtFlashFa4State *fs = rt_fa4_sm100_peek(st);
    return fs ? fs->launches[4] : 0ULL;
}

static inline uint64_t rt_fa4_sm100_fp8_cg2_launches(const RtState *st) {
    const RtFlashFa4State *fs = rt_fa4_sm100_peek(st);
    return fs ? fs->launches[5] : 0ULL;
}

static inline void rt_fa4_sm100_info(const RtState *st, int *ready, uint64_t *fwd_bf16,
                                     uint64_t *fwd_fp8, uint64_t *bwd_bf16, uint64_t *fwd_b256) {
    const RtFlashFa4State *fs = rt_fa4_sm100_peek(st);
    if (ready) *ready = (fs && fs->ready) ? 1 : 0;
    if (fwd_bf16) *fwd_bf16 = fs ? fs->launches[0] : 0ULL;
    if (fwd_fp8)  *fwd_fp8  = fs ? fs->launches[1] : 0ULL;
    if (bwd_bf16) *bwd_bf16 = fs ? fs->launches[2] : 0ULL;
    if (fwd_b256) *fwd_b256 = fs ? fs->launches[3] : 0ULL;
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
    if (!bs->fa4_state && create) bs->fa4_state = calloc(1, sizeof(RtFlashFa4State));
    return (RtFlashFa4State *)bs->fa4_state;
}

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
static inline bool rt_fa4_load_fns(RtState *st, const RtFlashFa4State *fs, CUmodule mod, int lo, int hi,
                                   uint32_t pp_fl, const uint32_t *smem, CUfunction *fns,
                                   int64_t *fn_mask, int64_t *attr_mask) {
    char kname[32];
    for (int i = lo; i < hi; ++i) {
        if (i == 10 && ((*fn_mask & 768LL) != 768LL || (*attr_mask & 768LL) != 768LL)) break;
        if (w10_fl_fa4_kernel_name(i, (uint8_t *)kname, (int64_t)sizeof(kname)) <= 0 ||
            st->cu.cuModuleGetFunction(&fns[i], mod, kname) != CUDA_SUCCESS) {
            if (lo == 0) return false;
            continue;
        }
        *fn_mask |= (1LL << i);
        if ((i < 6 || i >= 8 || (pp_fl & 2u) != 0u) &&
            fs->fn_set_attr(fns[i], RT_FA4_ATTR_MAX_DYN_SMEM, (int)smem[i]) == CUDA_SUCCESS) {
            *attr_mask |= (1LL << i);
        }
    }
    return true;
}
#endif

static inline bool rt_fa4_sm100_prepare(RtState *st) {
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    int64_t gfl = ((st && st->is_cuda && st->cu.loaded && !st->cu.is_mock) ? 1 : 0) |
                  ((fs && fs->tried) ? 2 : 0) | ((fs && fs->ready) ? 4 : 0) |
                  ((st && st->cu.is_capturing) ? 8 : 0);
    const char *env = ((gfl & 11) == 1) ? getenv("ALIEN_ML_FA4_SM100") : NULL;
    int64_t elen = env ? (int64_t)strnlen(env, 2u) : 0;
    int64_t gate = w10_fl_fa4_prepare_gate(gfl, (const uint8_t *)env, elen);
    if (gate <= 1) return gate == 1;
    fs = rt_fa4_sm100_get_state(st, true);
    if (!fs) return false;
    fs->tried = true;
    if (gate == 3) return false;

    int maj = 0, min_cc = 0, sms = 152;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS) return false;
    (void)st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev);
    (void)st->cu.cuDeviceGetAttribute(&sms, RT_FA4_DEV_MULTIPROC_COUNT, st->cu.dev);
    fs->cc_major = maj;
    fs->cc_minor = min_cc;
    fs->max_smem_optin = st->cu.max_smem_per_block_optin;

    W10Fa4PrepPlan pp;
    memset(&pp, 0, sizeof(pp));
    if (w10_fl_fa4_prepare_plan((const uint8_t *)env, elen, maj, sms,
                                st->cu.max_smem_per_block_optin, 1, (uint8_t *)&pp, (int64_t)sizeof(pp)) <= 0) {
        return false;
    }
    fs->num_sms = (int)pp.num_sms;

    void *dl_h = st->cu.dl_handle;
    if (!dl_h) { fs->cu_lib = dlopen("libcuda.so.1", RTLD_LAZY); dl_h = fs->cu_lib; }
    if (dl_h) {
        static const char *const kSyms[3] = { "cuTensorMapEncodeTiled", "cuFuncSetAttribute", "cuLaunchKernelEx" };
        void *dsts[3] = { &fs->fn_tmap_encode, &fs->fn_set_attr, &fs->fn_launch_ex };
        for (int i = 0; i < 3; ++i) {
            void *sym = dlsym(dl_h, kSyms[i]);
            if (sym) memcpy(dsts[i], &sym, sizeof(sym));
        }
    }
    if (!fs->fn_set_attr && st->cu.cuFuncSetAttribute) fs->fn_set_attr = st->cu.cuFuncSetAttribute;
    if (!fs->fn_tmap_encode || !fs->fn_set_attr) return false;

#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return false;
#else
    uint32_t pp_fl = pp.flags & (fs->fn_launch_ex ? 7u : 3u);
    CUmodule mod = NULL, cg2_mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_FLASH_FA4_SM100_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod)
        return false;
    CUfunction fns[11] = {0};
    int64_t fn_mask = 0, attr_mask = 0;
    if (!rt_fa4_load_fns(st, fs, mod, 0, 8, pp_fl, pp.smem, fns, &fn_mask, &attr_mask)) {
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    if ((attr_mask & 63LL) == 63LL && (pp_fl & 4u) != 0u &&
        st->cu.cuModuleLoadDataEx(&cg2_mod, RT_FLASH_FA4_CG2_SM100_PTX, 0, NULL, NULL) == CUDA_SUCCESS && cg2_mod) {
        /* Resolve optional FP8 CG2 symbol independently so a missing FP8 symbol never disables BF16 CG2. */
        (void)rt_fa4_load_fns(st, fs, cg2_mod, 8, 11, pp_fl, pp.smem, fns, &fn_mask, &attr_mask);
    }
    int64_t res = w10_fl_fa4_finalize_prepare(pp_fl, fn_mask, attr_mask);
    if (res == 0) {
        if (cg2_mod) (void)st->cu.cuModuleUnload(cg2_mod);
        (void)st->cu.cuModuleUnload(mod);
        return false;
    }
    if ((res & 4LL) == 0 && cg2_mod) {
        (void)st->cu.cuModuleUnload(cg2_mod);
        cg2_mod = NULL;
        fns[8] = fns[9] = fns[10] = NULL;
    } else if ((res & 8LL) == 0) {
        fns[10] = NULL;
    }
    fs->mod = mod;
    fs->cg2_mod = cg2_mod;
    memcpy(fs->fns, fns, sizeof(fs->fns));
    fs->bwd_ready = (res & 2LL) != 0;
    fs->cg2_ready = (res & 4LL) != 0;
    fs->ready = true;
    return true;
#endif
}

static inline bool rt_fa4_checked_nwork(int b, int hq, int seq, int tile, int64_t *out) {
#ifdef ALIEN_ML_HAVE_W4D_LEAVES
    int64_t nw = w4d_fa4_checked_nwork(b, hq, seq, tile);
    if (nw <= 0) return false;
    if (out) *out = nw;
    return true;
#else
    if (b <= 0 || hq <= 0 || seq <= 0 || tile <= 0) return false;
    uint64_t bh = 0ULL, nw = 0ULL;
    if (__builtin_mul_overflow((uint64_t)b, (uint64_t)hq, &bh) || bh > (uint64_t)INT32_MAX) return false;
    uint64_t nt = ((uint64_t)seq + (uint64_t)(tile - 1)) / (uint64_t)tile;
    if (nt == 0ULL || __builtin_mul_overflow(bh, nt, &nw) || nw > 0x3fffffffULL) return false;
    if (out) *out = (int64_t)nw;
    return true;
#endif
}

#ifdef ALIEN_ML_HAVE_W4D_LEAVES
static inline bool rt_fa4_encode_tmaps(const RtFlashFa4State *fs, const W10Fa4TryIn *in,
                                       uint32_t variant, uint32_t l2p, RtFa4TensorMap *tms) {
    if (!fs || !fs->fn_tmap_encode || !tms) return false;
    W4dFa4TmapReq reqs[5];
    int64_t cnt = w10_fl_fa4_tmap_batch((const uint8_t *)in, (int64_t)sizeof(*in),
                                        (int64_t)variant, (int64_t)l2p,
                                        (uint8_t *)reqs, (int64_t)sizeof(reqs));
    if (cnt <= 0) return false;
    static const uint32_t estr[4] = { 1u, 1u, 1u, 1u };
    for (int64_t i = 0; i < cnt; ++i) {
        W4dFa4TmapPlan p;
        memset(&p, 0, sizeof(p));
        if (!w4d_fa4_plan_tmap((const uint8_t *)&reqs[i], (int64_t)sizeof(reqs[i]),
                               (uint8_t *)&p, (int64_t)sizeof(p)) ||
            fs->fn_tmap_encode(&tms[i], (int)p.tmap_dt, p.rank, (void *)(uintptr_t)reqs[i].ptr,
                               p.gdim, p.gstr, p.box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                               (int)p.swizzle, (int)p.l2_promo, RT_FA4_TMAP_OOB_NONE) != CUDA_SUCCESS) {
            return false;
        }
    }
    return true;
}

static inline int rt_fa4_launch_exec(RtState *st, const RtFlashFa4State *fs, const W10Fa4ExecPlan *ep,
                                     const W4dFa4LaunchPlan *lp, void **params,
                                     char *errcode, char *errbuf, size_t errsz) {
    static const char *const kTags[5] = { "CG2 BF16 fwd", "BF16 fwd", "CG2 FP8 fwd", "FP8 fwd", "BF16 bwd" };
    CUfunction fn = fs->fns[ep->fn_idx];
    CUresult cr;
    if (ep->is_cg2) {
        RtFa4Cg2LaunchAttr attr;
        RtFa4Cg2LaunchConfig cfg;
        if (!w10_fl_fa4_cg2_pack_cfg((const uint8_t *)lp, (int64_t)sizeof(*lp),
                                     (int64_t)(uintptr_t)st->cu.stream, (int64_t)(uintptr_t)&attr,
                                     (uint8_t *)&attr, (int64_t)sizeof(attr),
                                     (uint8_t *)&cfg, (int64_t)sizeof(cfg))) return 0;
        cr = fs->fn_launch_ex(&cfg, fn, params, NULL);
    } else {
        cr = st->cu.cuLaunchKernel(fn, lp->gx, lp->gy, 1u, lp->bx, 1u, 1u, lp->smem, st->cu.stream, params, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz) snprintf(errbuf, errsz, "FA4 sm_100 %s launch failed: %d", kTags[ep->tag_idx], (int)cr);
        return -1;
    }
    return 1;
}
#endif

/* Unified Blackwell FA4 dispatch across BF16 fwd (mode=0), FP8 fwd (mode=1), and BF16 bwd (mode=2).
 * Require scale >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes scale*log2(e) to 0.0f (-Inf * 0.0f = NaN).
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_dispatch(RtState *st, W10Fa4TryIn *in,
                                            char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4D_LEAVES
    (void)st; (void)in; (void)errcode; (void)errbuf; (void)errsz;
    return 0;
#else
    if (!st || !w10_fl_fa4_precheck((const uint8_t *)in, (int64_t)sizeof(*in), st->deterministic ? 1 : 0) ||
        !rt_fa4_sm100_prepare(st)) return 0;
    RtFlashFa4State *fs = rt_fa4_sm100_get_state(st, false);
    if (!fs) return 0;
    const char *e0 = getenv("ALIEN_ML_FA4_CG2"), *e1 = getenv("ALIEN_ML_FA4_B256"), *e2 = getenv("ALIEN_ML_FA4_BWD");
    int64_t sfl = (st->deterministic ? 1 : 0) | (fs->ready ? 2 : 0) | (fs->cg2_ready ? 4 : 0) |
                  (fs->fns[10] ? 8 : 0) | (fs->bwd_ready ? 16 : 0);
    in->state_bits = (uint32_t)w10_fl_fa4_pack_state_bits(
        sfl, (const uint8_t *)e0, e0 ? (int64_t)strnlen(e0, 2u) : 0,
        (const uint8_t *)e1, e1 ? (int64_t)strnlen(e1, 2u) : 0,
        (const uint8_t *)e2, e2 ? (int64_t)strnlen(e2, 2u) : 0);
    in->num_sms = fs->num_sms;
    W4dFa4LaunchReq lr = {0};
    W4dFa4LaunchPlan lp = {0};
    if (!w10_fl_fa4_pack_launch_req((const uint8_t *)in, (int64_t)sizeof(*in), (uint8_t *)&lr, (int64_t)sizeof(lr)) ||
        !w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp))) return 0;
    RtFa4TensorMap tm[5];
    if (!rt_fa4_encode_tmaps(fs, in, lp.variant, lp.l2p, tm)) {
        if (lp.variant != 1u) return 0;
        lr.flags &= ~2ULL;
        if (!w4d_fa4_plan_launch((const uint8_t *)&lr, (int64_t)sizeof(lr), (uint8_t *)&lp, (int64_t)sizeof(lp)) ||
            !rt_fa4_encode_tmaps(fs, in, lp.variant, lp.l2p, tm)) return 0;
    }
    W10Fa4ExecPlan ep;
    if (!w10_fl_fa4_pack_exec((const uint8_t *)in, (int64_t)sizeof(*in), (const uint8_t *)&lp, (int64_t)sizeof(lp),
                              (uint8_t *)&ep, (int64_t)sizeof(ep)) ||
        ep.fn_idx >= 11u || ep.tag_idx >= 5u || ep.n_tm > 5u || ep.n_args > 13u || ep.n_tm + ep.n_args > 16u) return 0;
    void *params[16];
    for (uint32_t i = 0; i < ep.n_tm; ++i) params[i] = &tm[i];
    for (uint32_t i = 0; i < ep.n_args; ++i) params[ep.n_tm + i] = &ep.args[i];
    int rc = rt_fa4_launch_exec(st, fs, &ep, &lp, params, errcode, errbuf, errsz);
    if (rc > 0) {
        for (uint32_t i = 0; i < 6u; ++i) if ((ep.cnt_mask >> i) & 1u) fs->launches[i]++;
        st->cuda_launches++;
    }
    return rc;
#endif
}

/* Native Blackwell FA4 BF16 Persistent Forward (BHSD or BSHD, D=128, Sq>=128). */
static inline int rt_fa4_sm100_try_bf16_fwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr o, CUdeviceptr lse, CUdeviceptr norm,
    int b, int hq, int hkv, int sq, int sk, int d, float scale, int causal, int bshd,
    char *errcode, char *errbuf, size_t errsz) {
    uint32_t sb = 0u;
    memcpy(&sb, &scale, 4u);
    W10Fa4TryIn in = { 0u, { q, k, v, o, lse, norm, 0u, 0u, 0u },
                       b, hq, hkv, sq, sk, d, causal, bshd, sb, 0u, 0u, 0 };
    return rt_fa4_sm100_try_dispatch(st, &in, errcode, errbuf, errsz);
}

/* Native Blackwell FA4 FP8 E4M3 Persistent Forward (BHSD, D=128, zero V-transpose scratch!). */
static inline int rt_fa4_sm100_try_fp8_fwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr o, CUdeviceptr lse,
    int b, int hq, int hkv, int sq, int sk, int d, float qk_scale, float v_scale, int causal,
    char *errcode, char *errbuf, size_t errsz) {
    uint32_t sb = 0u, vb = 0u;
    memcpy(&sb, &qk_scale, 4u);
    memcpy(&vb, &v_scale, 4u);
    W10Fa4TryIn in = { 1u, { q, k, v, o, lse, 0u, 0u, 0u, 0u },
                       b, hq, hkv, sq, sk, d, causal, 0, sb, vb, 0u, 0 };
    return rt_fa4_sm100_try_dispatch(st, &in, errcode, errbuf, errsz);
}

/* Native Blackwell FA4 BF16 3-WG Zero-Stall SS-dK L2-Resident Backward (BHSD or BSHD, D=128).
 * Caller has already run flash_train_prep_bf16 (or accum mode: delta reused, dK/dV zeroed if groups > 1).
 * Require >= 1e-37f (> FLT_MIN) so FTZ PTX never flushes scale*log2(e) to 0.0f (-Inf * 0.0f = NaN).
 * Returns: 1 = launched, 0 = declined (fallback), -1 = CUDA launch error. */
static inline int rt_fa4_sm100_try_bf16_bwd(
    RtState *st, CUdeviceptr q, CUdeviceptr k, CUdeviceptr v, CUdeviceptr dout, CUdeviceptr norm, CUdeviceptr delta,
    CUdeviceptr dq, CUdeviceptr dk, CUdeviceptr dv, int b, int hq, int hkv, int sq, int sk, int d,
    float scale, int causal, int bshd, char *errcode, char *errbuf, size_t errsz) {
    uint32_t sb = 0u;
    memcpy(&sb, &scale, 4u);
    W10Fa4TryIn in = { 2u, { q, k, v, dout, norm, delta, dq, dk, dv },
                       b, hq, hkv, sq, sk, d, causal, bshd, sb, 0u, 0u, 0 };
    return rt_fa4_sm100_try_dispatch(st, &in, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_FLASH_FA4_SM100_H */
