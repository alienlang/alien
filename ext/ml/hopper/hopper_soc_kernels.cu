/* Translation unit for compiling Alien-ML Hopper (sm_90a) modular kernel
 * headers into zero-spill PTX embedded in ext/ml/rt_cuda_hopper_soc_ptx.c.
 * Define HSOC_RMS_ONLY to emit only the lightweight sm_90a RMSNorm module.
 */
#ifdef HSOC_RMS_ONLY
#include "hopper_rmsnorm.cuh"
#else
#if defined(__CUDA_ARCH__) && defined(__CUDA_ARCH_FEAT_SM90_ALL)
#include "hopper_grouped_gemm.cuh"
#include "hopper_fa3_bf16.cuh"
#include "hopper_fa3_fp8.cuh"
static_assert(alien_hopper::GG_SMEM_BYTES == 230400, "GG_SMEM_BYTES must match RT_HSOC_GG_SMEM_B");
static_assert(alien_hopper::Fa3Bf16Layout<2, 2>::SMEM_B == 230400, "Fa3Bf16Layout SMEM_B must match RT_HSOC_FA3_SMEM_B");
static_assert(alien_hopper::Fa3Fp8Layout::SMEM_B == 230400, "Fa3Fp8Layout SMEM_B must match RT_HSOC_FA3_SMEM_B");
#endif
#endif
