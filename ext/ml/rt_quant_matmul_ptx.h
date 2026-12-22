#ifndef ALIEN_ML_RT_QUANT_MATMUL_PTX_H
#define ALIEN_ML_RT_QUANT_MATMUL_PTX_H

/* Generic sm_80+ PTX kernels for INT8 quantized inference:
 *   - qm_w8a16_matmul:      F32/F16/BF16 A[M,K] x INT8 W[N,K]^T * w_scale[N] + bias[N] -> F32/F16/BF16
 *   - qm_w8a8_dp4a_matmul:  INT8 A[M,K] x INT8 W[N,K]^T * a_scale * w_scale[N] + bias[N] -> F32/BF16 (dp4a.s32.s32)
 *   - qm_dequant_i32_bias:  INT32 acc[M,N] * a_scale * w_scale[N] + bias[N] -> F32/BF16 (cuBLASLt INT8 epilogue)
 *   - qm_dyn_quant_row:     Per-row dynamic absmax symmetric INT8 quantization of F32/F16/BF16 A[M,K]
 *
 * Pure-Alien PTX overlay (rt_cuda_quant_matmul_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_quant_matmul.aln;
 * 4 entry kernels, PTX 7.0 sm_80, 0 .local). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_quant_matmul_ptx.h"
#else
static const char rt_quant_matmul_ptx[] = "";
#endif

#endif /* ALIEN_ML_RT_QUANT_MATMUL_PTX_H */
