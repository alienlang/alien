/* AlienVLM Native Hopper sm_90a TMA & Mbarrier Helpers (<= 350 lines).
 * All Hopper-only PTX gated on __CUDA_ARCH_FEAT_SM90_ALL; compiles cleanly for both sm_80 & sm_90a.
 */
#ifndef ALIEN_VLM_SM90_TMA_CUH
#define ALIEN_VLM_SM90_TMA_CUH

#include <cuda.h>
#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <stdint.h>

static inline int vlm_sm90_make_tma_2d(CUtensorMap *tmap, void *base_ptr,
                                       uint64_t rows_live, uint64_t cols_inner,
                                       uint32_t box_rows, uint32_t box_cols,
                                       CUtensorMapSwizzle swizzle) {
    /* Encodes EXACT live packed length `rows_live` with CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE
     * so hardware TMA deterministically zero-fills any out-of-bounds tile rows >= rows_live! */
    uint64_t globalDim[2]     = { cols_inner, rows_live };
    uint64_t globalStrides[1] = { cols_inner * sizeof(__nv_bfloat16) };
    uint32_t boxDim[2]        = { box_cols, box_rows };
    uint32_t elemStrides[2]   = { 1u, 1u };
    CUresult r = cuTensorMapEncodeTiled(
        tmap, CU_TENSOR_MAP_DATA_TYPE_BFLOAT16, 2u, base_ptr,
        globalDim, globalStrides, boxDim, elemStrides,
        CU_TENSOR_MAP_INTERLEAVE_NONE, swizzle,
        CU_TENSOR_MAP_L2_PROMOTION_NONE, CU_TENSOR_MAP_FLOAT_OOB_FILL_NONE);
    return (r == CUDA_SUCCESS) ? 1 : 0;
}

#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
__device__ __forceinline__ void vlm_mbar_init(uint64_t *mbar, uint32_t arrive_cnt) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile("mbarrier.init.shared::cta.b64 [%0], %1;\n" :: "r"(addr), "r"(arrive_cnt));
}
__device__ __forceinline__ void vlm_mbar_arrive_expect_tx(uint64_t *mbar, uint32_t bytes) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile("mbarrier.arrive.expect_tx.shared::cta.b64 _, [%0], %1;\n" :: "r"(addr), "r"(bytes));
}
__device__ __forceinline__ void vlm_mbar_arrive(uint64_t *mbar) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile("mbarrier.arrive.shared::cta.b64 _, [%0];\n" :: "r"(addr));
}
__device__ __forceinline__ void vlm_mbar_wait(uint64_t *mbar, uint32_t parity) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile(
        "{\n"
        ".reg .pred P1;\n"
        "LAB_WAIT:\n"
        "mbarrier.try_wait.parity.shared::cta.b64 P1, [%0], %1;\n"
        "@!P1 bra LAB_WAIT;\n"
        "}\n" :: "r"(addr), "r"(parity));
}
__device__ __forceinline__ void vlm_fence_proxy_async_shared() {
    asm volatile("fence.proxy.async.shared::cta;\n" ::: "memory");
}
__device__ __forceinline__ void vlm_wgmma_fence() {
    asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
}
__device__ __forceinline__ void vlm_wgmma_commit() {
    asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory");
}
__device__ __forceinline__ void vlm_wgmma_wait0() {
    asm volatile("wgmma.wait_group.sync.aligned 0;\n" ::: "memory");
}
__device__ __forceinline__ void vlm_tma_load_2d(const CUtensorMap *tmap, void *smem_dst,
                                                uint64_t *mbar, int32_t c0, int32_t c1) {
    uint32_t saddr = (uint32_t)__cvta_generic_to_shared(smem_dst);
    uint32_t maddr = (uint32_t)__cvta_generic_to_shared(mbar);
    asm volatile(
        "cp.async.bulk.tensor.2d.shared::cluster.global.mbarrier::complete_tx::bytes"
        " [%0], [%1, {%2, %3}], [%4];\n"
        :: "r"(saddr), "l"(tmap), "r"(c0), "r"(c1), "r"(maddr) : "memory");
}
#endif

#endif /* ALIEN_VLM_SM90_TMA_CUH */
