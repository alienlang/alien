/* AlienMoE -- Hopper (sm_90a) TMA CUtensorMap builders, mbarrier ring helpers,
 * and inline PTX wrappers for WGMMA (BF16 m64n64k16/m64n128k16 & FP8 m64n64k32/m64n128k32).
 */
#ifndef AMOE_SM90_TMA_CUH
#define AMOE_SM90_TMA_CUH

#include "amoe_plan.cuh"
#include "amoe_common.cuh"
#include <cuda.h>

static inline int32_t amoe_build_tma_3d_w(
    CUtensorMap *out_map, const void *global_ptr,
    uint64_t E, uint64_t N, uint64_t K,
    uint32_t box_k, uint32_t box_n,
    CUtensorMapDataType cu_dt, uint32_t elem_bytes,
    CUtensorMapSwizzle swizzle) {
    uint64_t gdim[3]    = {K, N, E};
    uint64_t gstride[2] = {K * (uint64_t)elem_bytes, N * K * (uint64_t)elem_bytes};
    uint32_t bdim[3]    = {box_k, box_n, 1u};
    uint32_t estride[3] = {1u, 1u, 1u};
    int sw128 = (swizzle == CU_TENSOR_MAP_SWIZZLE_128B) ? 1 : 0;
    if (!amoe_tma_desc_legal((uintptr_t)global_ptr, 3, gdim, gstride, bdim, elem_bytes, sw128))
        return AMOE_ERR_INVALID_ARG;
    CUresult r = cuTensorMapEncodeTiled(
        out_map, cu_dt, 3u, const_cast<void *>(global_ptr),
        gdim, gstride, bdim, estride,
        CU_TENSOR_MAP_INTERLEAVE_NONE, swizzle,
        CU_TENSOR_MAP_L2_PROMOTION_L2_256B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE);
    return (r == CUDA_SUCCESS) ? AMOE_OK : AMOE_ERR_CUDA;
}

static inline int32_t amoe_build_tma_2d_act(
    CUtensorMap *out_map, const void *global_ptr,
    uint64_t rows, uint64_t K,
    uint32_t box_k, uint32_t box_m,
    CUtensorMapDataType cu_dt, uint32_t elem_bytes,
    CUtensorMapSwizzle swizzle) {
    uint64_t gdim[2]    = {K, rows};
    uint64_t gstride[1] = {K * (uint64_t)elem_bytes};
    uint32_t bdim[2]    = {box_k, box_m};
    uint32_t estride[2] = {1u, 1u};
    int sw128 = (swizzle == CU_TENSOR_MAP_SWIZZLE_128B) ? 1 : 0;
    if (!amoe_tma_desc_legal((uintptr_t)global_ptr, 2, gdim, gstride, bdim, elem_bytes, sw128))
        return AMOE_ERR_INVALID_ARG;
    CUresult r = cuTensorMapEncodeTiled(
        out_map, cu_dt, 2u, const_cast<void *>(global_ptr),
        gdim, gstride, bdim, estride,
        CU_TENSOR_MAP_INTERLEAVE_NONE, swizzle,
        CU_TENSOR_MAP_L2_PROMOTION_L2_256B, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE);
    return (r == CUDA_SUCCESS) ? AMOE_OK : AMOE_ERR_CUDA;
}

#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)

__device__ __forceinline__ uint32_t amoe_sm90_u32(const void *p) {
    return static_cast<uint32_t>(__cvta_generic_to_shared(p));
}

__device__ __forceinline__ uint64_t amoe_wgmma_desc_128b(uint32_t smem_u32) {
    return ((uint64_t)(smem_u32 >> 4)) | 0x4000004000010000ull;
}

__device__ __forceinline__ void amoe_mbarrier_init(uint64_t *mbar, uint32_t arrive_cnt) {
    uint32_t sm = amoe_sm90_u32(mbar);
    asm volatile("mbarrier.init.shared::cta.b64 [%0], %1;\n" :: "r"(sm), "r"(arrive_cnt));
}

__device__ __forceinline__ void amoe_fence_mbarrier_init() {
    asm volatile("fence.mbarrier_init.release.cluster;\n" ::: "memory");
}

__device__ __forceinline__ void amoe_mbarrier_expect_tx(uint64_t *mbar, uint32_t tx_bytes) {
    uint32_t sm = amoe_sm90_u32(mbar);
    asm volatile("mbarrier.arrive.expect_tx.shared::cta.b64 _, [%0], %1;\n"
                 :: "r"(sm), "r"(tx_bytes) : "memory");
}

__device__ __forceinline__ void amoe_mbarrier_arrive(uint64_t *mbar) {
    uint32_t sm = amoe_sm90_u32(mbar);
    asm volatile("mbarrier.arrive.shared::cta.b64 _, [%0];\n" :: "r"(sm) : "memory");
}

__device__ __forceinline__ void amoe_mbarrier_wait_parity(uint64_t *mbar, uint32_t parity) {
    uint32_t sm = amoe_sm90_u32(mbar);
    asm volatile(
        "{\n"
        ".reg .pred p;\n"
        "L_MB_WAIT_%=:\n"
        "mbarrier.try_wait.parity.shared::cta.b64 p, [%0], %1;\n"
        "@!p bra L_MB_WAIT_%=;\n"
        "}\n" :: "r"(sm), "r"(parity) : "memory");
}

__device__ __forceinline__ void amoe_tma_load_2d(
    void *smem_dst, const CUtensorMap *tmap, uint64_t *mbar, int32_t c0, int32_t c1) {
    uint32_t dst = amoe_sm90_u32(smem_dst);
    uint32_t mb  = amoe_sm90_u32(mbar);
    asm volatile(
        "cp.async.bulk.tensor.2d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
        "[%0], [%1, {%2, %3}], [%4];\n"
        :: "r"(dst), "l"(tmap), "r"(c0), "r"(c1), "r"(mb) : "memory");
}

__device__ __forceinline__ void amoe_tma_load_3d(
    void *smem_dst, const CUtensorMap *tmap, uint64_t *mbar, int32_t c0, int32_t c1, int32_t c2) {
    uint32_t dst = amoe_sm90_u32(smem_dst);
    uint32_t mb  = amoe_sm90_u32(mbar);
    asm volatile(
        "cp.async.bulk.tensor.3d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
        "[%0], [%1, {%2, %3, %4}], [%5];\n"
        :: "r"(dst), "l"(tmap), "r"(c0), "r"(c1), "r"(c2), "r"(mb) : "memory");
}

__device__ __forceinline__ void amoe_fence_proxy_async_cta() {
    asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
}

template <int BAR_ID, int NTHREADS>
__device__ __forceinline__ void amoe_bar_sync() {
    asm volatile("bar.sync %0, %1;\n" :: "n"(BAR_ID), "n"(NTHREADS) : "memory");
}

template <int NREGS>
__device__ __forceinline__ void amoe_setmaxnreg_inc() {
    asm volatile("setmaxnreg.inc.sync.aligned.u32 %0;\n" :: "n"(NREGS));
}

template <int NREGS>
__device__ __forceinline__ void amoe_setmaxnreg_dec() {
    asm volatile("setmaxnreg.dec.sync.aligned.u32 %0;\n" :: "n"(NREGS));
}

__device__ __forceinline__ void amoe_wgmma_fence() {
    asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
}

__device__ __forceinline__ void amoe_wgmma_commit() {
    asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory");
}

template <int N>
__device__ __forceinline__ void amoe_wgmma_wait() {
    asm volatile("wgmma.wait_group.sync.aligned %0;\n" :: "n"(N) : "memory");
}

template <int SCALE_D>
__device__ __forceinline__ void amoe_wgmma_bf16_m64n64k16(float d[32], uint64_t da, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n64k16.f32.bf16.bf16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
        "%32, %33, %34, 1, 1, 0, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
        : "l"(da), "l"(db), "n"(SCALE_D));
}

template <int SCALE_D>
__device__ __forceinline__ void amoe_wgmma_bf16_m64n128k16(float d[64], uint64_t da, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n128k16.f32.bf16.bf16 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
        "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
        "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63}, "
        "%64, %65, %66, 1, 1, 0, 0;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31]),
          "+f"(d[32]),"+f"(d[33]),"+f"(d[34]),"+f"(d[35]),"+f"(d[36]),"+f"(d[37]),"+f"(d[38]),"+f"(d[39]),
          "+f"(d[40]),"+f"(d[41]),"+f"(d[42]),"+f"(d[43]),"+f"(d[44]),"+f"(d[45]),"+f"(d[46]),"+f"(d[47]),
          "+f"(d[48]),"+f"(d[49]),"+f"(d[50]),"+f"(d[51]),"+f"(d[52]),"+f"(d[53]),"+f"(d[54]),"+f"(d[55]),
          "+f"(d[56]),"+f"(d[57]),"+f"(d[58]),"+f"(d[59]),"+f"(d[60]),"+f"(d[61]),"+f"(d[62]),"+f"(d[63])
        : "l"(da), "l"(db), "n"(SCALE_D));
}

template <int SCALE_D>
__device__ __forceinline__ void amoe_wgmma_fp8_m64n64k32(float d[32], uint64_t da, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n64k32.f32.e4m3.e4m3 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31}, "
        "%32, %33, %34, 1, 1;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31])
        : "l"(da), "l"(db), "n"(SCALE_D));
}

template <int SCALE_D>
__device__ __forceinline__ void amoe_wgmma_fp8_m64n128k32(float d[64], uint64_t da, uint64_t db) {
    asm volatile(
        "wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 "
        "{%0,%1,%2,%3,%4,%5,%6,%7,%8,%9,%10,%11,%12,%13,%14,%15,"
        "%16,%17,%18,%19,%20,%21,%22,%23,%24,%25,%26,%27,%28,%29,%30,%31,"
        "%32,%33,%34,%35,%36,%37,%38,%39,%40,%41,%42,%43,%44,%45,%46,%47,"
        "%48,%49,%50,%51,%52,%53,%54,%55,%56,%57,%58,%59,%60,%61,%62,%63}, "
        "%64, %65, %66, 1, 1;\n"
        : "+f"(d[0]),"+f"(d[1]),"+f"(d[2]),"+f"(d[3]),"+f"(d[4]),"+f"(d[5]),"+f"(d[6]),"+f"(d[7]),
          "+f"(d[8]),"+f"(d[9]),"+f"(d[10]),"+f"(d[11]),"+f"(d[12]),"+f"(d[13]),"+f"(d[14]),"+f"(d[15]),
          "+f"(d[16]),"+f"(d[17]),"+f"(d[18]),"+f"(d[19]),"+f"(d[20]),"+f"(d[21]),"+f"(d[22]),"+f"(d[23]),
          "+f"(d[24]),"+f"(d[25]),"+f"(d[26]),"+f"(d[27]),"+f"(d[28]),"+f"(d[29]),"+f"(d[30]),"+f"(d[31]),
          "+f"(d[32]),"+f"(d[33]),"+f"(d[34]),"+f"(d[35]),"+f"(d[36]),"+f"(d[37]),"+f"(d[38]),"+f"(d[39]),
          "+f"(d[40]),"+f"(d[41]),"+f"(d[42]),"+f"(d[43]),"+f"(d[44]),"+f"(d[45]),"+f"(d[46]),"+f"(d[47]),
          "+f"(d[48]),"+f"(d[49]),"+f"(d[50]),"+f"(d[51]),"+f"(d[52]),"+f"(d[53]),"+f"(d[54]),"+f"(d[55]),
          "+f"(d[56]),"+f"(d[57]),"+f"(d[58]),"+f"(d[59]),"+f"(d[60]),"+f"(d[61]),"+f"(d[62]),"+f"(d[63])
        : "l"(da), "l"(db), "n"(SCALE_D));
}

#endif /* __CUDA_ARCH__ >= 900 */

#endif /* AMOE_SM90_TMA_CUH */
