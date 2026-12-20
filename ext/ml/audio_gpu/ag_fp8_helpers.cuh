/*
 * ag_fp8_helpers.cuh -- Hopper FP8 Dynamic Row-Wise Quantization &
 * Exact Post-Bias Converted-FP16 Checked Fallback Bias Kernel.
 */
#ifndef AG_FP8_HELPERS_CUH
#define AG_FP8_HELPERS_CUH

#include "ag_internal.cuh"
#include <cuda_fp8.h>

__device__ __forceinline__ bool ag_h_nonfin(half h) {
  return __hisnan(h) || __hisinf(h);
}

/*
 * FP8 Fallback Bias + Exact Post-Bias FP16 Fault Check (R5-05):
 * Converts val_f16 = __float2half_rn(val_f32) into a register temporary FIRST,
 * checks __hisnan(val_f16) || __hisinf(val_f16) identically to the fused
 * EPILOGUE_BIAS downstream consumer, latches d_item_fault[b] = 1 on failure,
 * and stores 0.0 instead of publishing Inf/NaN.
 */
__global__ void ag_fp32_bias_to_fp16_checked_kernel(
    const float* __restrict__ in_f32,
    const half* __restrict__ bias_f16,
    half* __restrict__ out_f16,
    int32_t* __restrict__ item_fault,
    int32_t M, int32_t N, int32_t rows_per_item) {
  const int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
  const int64_t tot = (int64_t)M * (int64_t)N;
  if (idx >= tot) return;
  const int n = (int)(idx % N);
  const int r = (int)(idx / N);
  const int b = r / rows_per_item;
  float vf = in_f32[idx] + (bias_f16 != nullptr ? __half2float(bias_f16[n]) : 0.0f);
  half vh = __float2half_rn(vf);
  if (ag_h_nonfin(vh)) {
    atomicExch(&item_fault[b], 1);
    vh = __float2half_rn(0.0f);
  }
  out_f16[idx] = vh;
}

/* Dynamic per-row FP8 E4M3 quantization (1 CTA = 256 threads per row) */
__global__ void ag_quant_fp8_rowwise_kernel(const half* __restrict__ in_f16,
                                            __nv_fp8_e4m3* __restrict__ out_fp8,
                                            float* __restrict__ out_scales,
                                            int32_t* __restrict__ item_fault,
                                            int32_t M, int32_t K, int32_t rows_per_item) {
  const int r = blockIdx.x;
  const int tid = threadIdx.x;
  if (r >= M) return;
  const int b = (rows_per_item > 0) ? (r / rows_per_item) : 0;
  const half* row_in = in_f16 + (int64_t)r * K;
  float amax = 0.0f;
  int nonfin = 0;
  for (int k = tid; k < K; k += blockDim.x) {
    half h = row_in[k];
    if (ag_h_nonfin(h)) {
      nonfin = 1;
    } else {
      amax = fmaxf(amax, fabsf(__half2float(h)));
    }
  }
  for (int off = 16; off > 0; off >>= 1) amax = fmaxf(amax, __shfl_down_sync(0xffffffffu, amax, off));
  __shared__ float sm[8];
  __shared__ int s_nf;
  if (tid == 0) s_nf = 0;
  if ((tid & 31) == 0) sm[tid >> 5] = amax;
  __syncthreads();
  if (nonfin) atomicExch(&s_nf, 1);
  if (tid < 8) {
    float v = sm[tid];
    for (int off = 4; off > 0; off >>= 1) v = fmaxf(v, __shfl_down_sync(0xffu, v, off));
    if (tid == 0) sm[0] = fmaxf(v / 448.0f, 1.0e-12f);
  }
  __syncthreads();
  float sc = sm[0];
  float inv = 1.0f / sc;
  if (tid == 0) {
    out_scales[r] = sc;
    if (s_nf && item_fault != nullptr) atomicExch(&item_fault[b], 1);
  }
  __nv_fp8_e4m3* row_out = out_fp8 + (int64_t)r * K;
  for (int k = tid; k < K; k += blockDim.x) {
    half h = row_in[k];
    float v = ag_h_nonfin(h) ? 0.0f : (__half2float(h) * inv);
    v = fminf(fmaxf(v, -448.0f), 448.0f);
    row_out[k] = __nv_fp8_e4m3(v);
  }
}

#endif /* AG_FP8_HELPERS_CUH */
