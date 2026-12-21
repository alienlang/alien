#ifndef ALIEN_ML_RT_CUDA_FLASH_DET_H
#define ALIEN_ML_RT_CUDA_FLASH_DET_H

/* Included by rt_cuda_flash_attn.h (host build only): deterministic FlashAttention training
 * backward module (SET_DETERMINISTIC 1), providing Q-outer strict FP32 dQ, Q-outer BF16 dQ,
 * and atomic-free BF16 dK/dV kernels in BHSD and BSHD layouts.
 *
 * Pure-Alien PTX overlay (rt_cuda_flash_det_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_flash_det.aln
 * (PTX 7.0, sm_80+; 0 .local, 0 spills, 0 bytes stack frame on sm_80/sm_90a/sm_100a/sm_103a).
 */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_flash_det_ptx.h"
#endif

#endif /* ALIEN_ML_RT_CUDA_FLASH_DET_H */
