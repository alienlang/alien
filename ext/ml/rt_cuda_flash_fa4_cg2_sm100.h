#ifndef ALIEN_ML_RT_CUDA_FLASH_FA4_CG2_SM100_H
#define ALIEN_ML_RT_CUDA_FLASH_FA4_CG2_SM100_H

/* Native Blackwell (sm_100 / sm_103) 2-CTA Cluster (cta_group::2) FlashAttention-4 BF16/FP8 Forward
 * built on 2-CTA tcgen05.mma.cta_group::2 (UTCHMMA.2CTA):
 *   - 512 Q-rows/cluster, 384 threads, 208/208/80 setmaxnreg, 6-stage K / 4-stage V BF16 and
 *     8-stage K / 8-stage V FP8 half-K/V TMA, online softmax with conditional O rescaling,
 *     balanced causal pair-shift LPT, zero inner-loop mb_o_mma commits/waits,
 *     optional norm output for training, and compact non-unrolled epilogue recovery for masked nonfinite V.
 *
 * Entry kernels (all 3 verified 0 B stack / 0 B spill across ptxas 13.0 sm_100f, sm_100a & sm_103a):
 *   - fa4_fwd_cg2_bf16_bhsd_d128 : BF16 2-CTA cta_group::2 persistent fwd (BHSD 3D TMA, 231,424 B SMEM)
 *   - fa4_fwd_cg2_bf16_bshd_d128 : BF16 2-CTA cta_group::2 persistent fwd (BSHD 4D TMA, 231,424 B SMEM)
 *   - fa4_fwd_cg2_fp8_bhsd_d128  : Native E4M3 FP8 2-CTA cta_group::2.kind::f8f6f4 fwd (BHSD 3D TMA, 165,888 B SMEM)
 *
 * Pure-Alien PTX overlay (rt_cuda_flash_fa4_cg2_sm100_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flash_fa4_cg2_sm100.aln
 * (PTX 9.0, sm_100f; 0 .local, 0 spills, 0 B stack frame on sm_100f/sm_100a/sm_103a).
 *
 * Gating:
 *   - Auto-dispatches on physical Blackwell GPUs (cc >= 10, Sq >= 512, >= 8 clusters); ALIEN_ML_FA4_CG2=0/1 overrides.
 *   - Bypassed under SET_DETERMINISTIC 1.
 */

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#include <string.h>
#include <stdlib.h>

enum {
    RT_FA4_CG2_LAUNCH_ATTR_CLUSTER_DIM = 4,
    RT_FA4_CG2_TMAP_SWIZZLE_64B        = 2,
    RT_FA4_CG2_SMEM_FWD_BF16           = 231424, /* 64 KB Q0/Q1 + 96 KB 6-stg K + 64 KB 4-stg V + mbarriers + align */
    RT_FA4_CG2_SMEM_FWD_FP8            = 165888  /* 32 KB Q0/Q1 + 64 KB 8-stg K + 64 KB 8-stg V + mbarriers + align */
};

typedef struct {
    int id;
    char pad[4];
    union {
        struct { unsigned int x, y, z; } cluster_dim;
        uint64_t pad64[8]; /* CUlaunchAttributeValue is 64 bytes -> CUlaunchAttribute is 72 bytes */
    } value;
} RtFa4Cg2LaunchAttr;

_Static_assert(sizeof(RtFa4Cg2LaunchAttr) == 72, "CUlaunchAttribute must be 72 bytes");

typedef struct {
    unsigned int gx, gy, gz;
    unsigned int bx, by, bz;
    unsigned int smem;
    CUstream stream;
    RtFa4Cg2LaunchAttr *attrs;
    unsigned int nattrs;
} RtFa4Cg2LaunchConfig;

typedef CUresult (*RtFa4Cg2LaunchExFn)(
    const RtFa4Cg2LaunchConfig *, CUfunction, void **, void **
);

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_flash_fa4_cg2_sm100_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_flash_fa4_cg2_sm100.aln;
 * 3 .visible .entry kernels, PTX 9.0 sm_100f, 0 .local, 0 spills, 0 B stack on
 * sm_100f/sm_100a/sm_103a). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_fa4_cg2_sm100_ptx.h"
#endif

static inline bool rt_fa4_cg2_enabled(int sq, int64_t nwork_clusters) {
    const char *env = getenv("ALIEN_ML_FA4_CG2");
    if (env && strcmp(env, "0") == 0) return false;
    if (sq < 256 || nwork_clusters <= 0) return false;
    if (env && strcmp(env, "1") == 0) return true;
    return sq >= 512 && nwork_clusters >= 8;
}

static inline bool rt_fa4_cg2_encode_half_tmap(
    RtFa4TensorMapEncodeTiledFn fn_enc, RtFa4TensorMap *out, CUdeviceptr ptr,
    int b, int h, int seq, int bshd, uint32_t box_s, int l2_promo
) {
    if (!fn_enc || !out || !ptr || b <= 0 || h <= 0 || seq <= 0 || box_s == 0u) return false;
    if (((uint64_t)ptr & 15ULL) != 0ULL) return false;
    if (!bshd) {
        uint64_t bh = (uint64_t)b * (uint64_t)h;
        if (bh > (uint64_t)INT32_MAX) return false;
        uint64_t s_stride = (uint64_t)seq * 256ULL;
        if (s_stride >= (1ULL << 40)) return false;
        uint64_t gdim[3] = { 128ULL, (uint64_t)seq, bh };
        uint64_t gstr[2] = { 256ULL, s_stride };
        uint32_t box[3]  = { 64u, box_s, 1u };
        uint32_t estr[3] = { 1u, 1u, 1u };
        return fn_enc(out, RT_FA4_TMAP_DT_BFLOAT16, 3u, (void *)(uintptr_t)ptr,
                      gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                      RT_FA4_TMAP_SWIZZLE_128B, l2_promo,
                      RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
    } else {
        uint64_t h_stride = (uint64_t)h * 256ULL;
        uint64_t b_stride = 0;
        if (__builtin_mul_overflow((uint64_t)seq, h_stride, &b_stride) || b_stride >= (1ULL << 40))
            return false;
        uint64_t gdim[4] = { 128ULL, (uint64_t)h, (uint64_t)seq, (uint64_t)b };
        uint64_t gstr[3] = { 256ULL, h_stride, b_stride };
        uint32_t box[4]  = { 64u, 1u, box_s, 1u };
        uint32_t estr[4] = { 1u, 1u, 1u, 1u };
        return fn_enc(out, RT_FA4_TMAP_DT_BFLOAT16, 4u, (void *)(uintptr_t)ptr,
                      gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                      RT_FA4_TMAP_SWIZZLE_128B, l2_promo,
                      RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
    }
}

static inline bool rt_fa4_cg2_encode_fp8_tmap(
    RtFa4TensorMapEncodeTiledFn fn_enc, RtFa4TensorMap *out, CUdeviceptr ptr,
    int b, int h, int seq, uint32_t box_d, uint32_t box_s, int swizzle, int l2_promo
) {
    if (!fn_enc || !out || !ptr || b <= 0 || h <= 0 || seq <= 0 || box_d == 0u || box_s == 0u) return false;
    if (((uint64_t)ptr & 15ULL) != 0ULL) return false;
    uint64_t bh = (uint64_t)b * (uint64_t)h;
    if (bh > (uint64_t)INT32_MAX) return false;
    uint64_t s_stride = (uint64_t)seq * 128ULL;
    if (s_stride >= (1ULL << 40)) return false;
    uint64_t gdim[3] = { 128ULL, (uint64_t)seq, bh };
    uint64_t gstr[2] = { 128ULL, s_stride };
    uint32_t box[3]  = { box_d, box_s, 1u };
    uint32_t estr[3] = { 1u, 1u, 1u };
    return fn_enc(out, RT_FA4_TMAP_DT_UINT8, 3u, (void *)(uintptr_t)ptr,
                  gdim, gstr, box, estr, RT_FA4_TMAP_INTERLEAVE_NONE,
                  swizzle, l2_promo, RT_FA4_TMAP_OOB_NONE) == CUDA_SUCCESS;
}

#endif /* ALIEN_ML_RT_CUDA_FLASH_FA4_CG2_SM100_H */
