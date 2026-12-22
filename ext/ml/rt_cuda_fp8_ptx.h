#ifndef ALIEN_ML_RT_CUDA_FP8_PTX_H
#define ALIEN_ML_RT_CUDA_FP8_PTX_H

#include "rt_fp8.h"

/* Pure-Alien PTX overlays (RT_CUDA_FP8_PTX[] for sm_80 and RT_CUDA_FP8_NATIVE_PTX[]
 * for sm_89) are emitted at build time into rt_cuda_fp8_qgemm_ptx.h by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_fp8_qgemm.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_fp8_qgemm_ptx.h"
#else
static const char RT_CUDA_FP8_PTX[] = "";
static const char RT_CUDA_FP8_NATIVE_PTX[] = "";
#endif

#endif
