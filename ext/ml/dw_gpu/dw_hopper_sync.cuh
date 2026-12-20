#ifndef DW_HOPPER_SYNC_CUH
#define DW_HOPPER_SYNC_CUH

#include <cuda_runtime.h>
#include <stdint.h>

/* Ampere (sm_80) 2-stage cp.async.cg primitives with explicit dual-barrier protocol */
__device__ __forceinline__ void dw_cp_async_16b(void *smem_ptr,
                                                const void *gmem_ptr) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 800
  uint32_t smem_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_ptr));
  asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n"
               :: "r"(smem_addr), "l"(gmem_ptr));
#else
  *((uint4 *)smem_ptr) = *((const uint4 *)gmem_ptr);
#endif
}

__device__ __forceinline__ void dw_cp_async_commit(void) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 800
  asm volatile("cp.async.commit_group;\n" ::);
#endif
}

template <int N>
__device__ __forceinline__ void dw_cp_async_wait_group(void) {
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 800
  asm volatile("cp.async.wait_group %0;\n" :: "n"(N));
#endif
}

/* Hopper (sm_90a) mbarrier + TMA + WGMMA synchronization primitives */
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ == 900 && defined(__CUDA_ARCH_FEAT_SM90_ALL)
#define DW_HAS_HOPPER_SM90A 1
#else
#define DW_HAS_HOPPER_SM90A 0
#endif

__device__ __forceinline__ void dw_mbar_init(uint64_t *mbar, uint32_t count) {
#if DW_HAS_HOPPER_SM90A
  uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(mbar));
  asm volatile("mbarrier.init.shared.b64 [%0], %1;\n" :: "r"(addr), "r"(count));
#else
  (void)mbar;
  (void)count;
#endif
}

/* Required before the producer's first TMA transfer per CUDA 12.8 Programming Guide */
__device__ __forceinline__ void dw_mbar_fence_init_visible(void) {
#if DW_HAS_HOPPER_SM90A
  asm volatile("fence.proxy.async.shared::cta;\n" ::);
  asm volatile("fence.mbarrier_init.release.cluster;\n" ::);
#endif
}

__device__ __forceinline__ void dw_mbar_arrive_expect_tx(uint64_t *mbar,
                                                         uint32_t tx_bytes) {
#if DW_HAS_HOPPER_SM90A
  uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(mbar));
  asm volatile("mbarrier.arrive.expect_tx.shared.b64 _, [%0], %1;\n"
               :: "r"(addr), "r"(tx_bytes));
#else
  (void)mbar;
  (void)tx_bytes;
#endif
}

__device__ __forceinline__ void dw_mbar_arrive(uint64_t *mbar) {
#if DW_HAS_HOPPER_SM90A
  uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(mbar));
  asm volatile("mbarrier.arrive.shared.b64 _, [%0];\n" :: "r"(addr));
#else
  (void)mbar;
#endif
}

__device__ __forceinline__ void dw_mbar_wait(uint64_t *mbar, uint32_t phase) {
#if DW_HAS_HOPPER_SM90A
  uint32_t addr = static_cast<uint32_t>(__cvta_generic_to_shared(mbar));
  asm volatile(
      "{\n"
      ".reg .pred P1;\n"
      "LAB_WAIT:\n"
      "mbarrier.try_wait.parity.shared.b64 P1, [%0], %1;\n"
      "@!P1 bra.uni LAB_WAIT;\n"
      "}\n" :: "r"(addr), "r"(phase));
#else
  (void)mbar;
  (void)phase;
#endif
}

__device__ __forceinline__ void dw_tma_load_1d(void *smem_dst,
                                               const void *gmem_src,
                                               uint32_t tx_bytes,
                                               uint64_t *mbar) {
#if DW_HAS_HOPPER_SM90A
  uint32_t dst_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_dst));
  uint32_t mbar_addr = static_cast<uint32_t>(__cvta_generic_to_shared(mbar));
  asm volatile(
      "cp.async.bulk.shared::cluster.global.mbarrier::complete_tx::bytes "
      "[%0], [%1], %2, [%3];\n"
      :: "r"(dst_addr), "l"(gmem_src), "r"(tx_bytes), "r"(mbar_addr)
      : "memory");
#else
  (void)smem_dst;
  (void)gmem_src;
  (void)tx_bytes;
  (void)mbar;
#endif
}

__device__ __forceinline__ void dw_tma_load_2d(void *smem_dst,
                                               const void *tmap_ptr,
                                               int32_t c0, int32_t c1,
                                               uint64_t *mbar) {
#if DW_HAS_HOPPER_SM90A
  uint32_t dst_addr = static_cast<uint32_t>(__cvta_generic_to_shared(smem_dst));
  uint32_t mbar_addr = static_cast<uint32_t>(__cvta_generic_to_shared(mbar));
  asm volatile(
      "cp.async.bulk.tensor.2d.shared::cluster.global.tile.mbarrier::complete_tx::bytes "
      "[%0], [%1, {%2, %3}], [%4];\n"
      :: "r"(dst_addr), "l"(tmap_ptr), "r"(c0), "r"(c1), "r"(mbar_addr)
      : "memory");
#else
  (void)smem_dst;
  (void)tmap_ptr;
  (void)c0;
  (void)c1;
  (void)mbar;
#endif
}

__device__ __forceinline__ void dw_wgmma_fence(void) {
#if DW_HAS_HOPPER_SM90A
  asm volatile("wgmma.fence.sync.aligned;\n" ::: "memory");
#endif
}

__device__ __forceinline__ void dw_wgmma_commit(void) {
#if DW_HAS_HOPPER_SM90A
  asm volatile("wgmma.commit_group.sync.aligned;\n" ::: "memory");
#endif
}

template <int N>
__device__ __forceinline__ void dw_wgmma_wait(void) {
#if DW_HAS_HOPPER_SM90A
  asm volatile("wgmma.wait_group.sync.aligned %0;\n" :: "n"(N) : "memory");
#endif
}

#endif /* DW_HOPPER_SYNC_CUH */
