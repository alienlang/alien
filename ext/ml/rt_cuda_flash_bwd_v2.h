#ifndef ALIEN_ML_RT_CUDA_FLASH_BWD_V2_H
#define ALIEN_ML_RT_CUDA_FLASH_BWD_V2_H

/* High-throughput sm_80+ BF16 FlashAttention-2 Backward D=128 (BN=128, BM=64, 256 threads, 150,016 B SMEM).
 * Overlaps next Q/dO/stats cp.async with current dQ MMA and circularly staggers Q-tile order across blockIdx.y
 * when non-causal to eliminate global dQ red.add contention on long sequences (e.g. Ring FA2 128K & FSDP8).
 *
 * Pure-Alien PTX overlay (rt_cuda_flash_bwd_v2_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flash_bwd_v2.aln
 * (2 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack on sm_80..sm_103a).
 */

#define RT_FLASH_BWD_V2_SMEM 150016

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_bwd_v2_ptx.h"
#endif

#endif /* ALIEN_ML_RT_CUDA_FLASH_BWD_V2_H */
