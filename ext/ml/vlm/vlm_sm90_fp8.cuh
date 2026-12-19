/* AlienVLM Native Hopper sm_90a FP8 E4M3 Quantization & Decode GEMV (<= 350 lines).
 * - Dynamic per-token BF16 -> FP8 E4M3 quantization with 1e-12f zero-row scale floor
 *   and atomicMax fault latching on NaN/Inf.
 * - On-the-fly FP8-weight-dequant 128-bit vectorized decode GEMV (2x HBM3 BW efficiency!).
 */
#ifndef ALIEN_VLM_SM90_FP8_CUH
#define ALIEN_VLM_SM90_FP8_CUH

#include <cuda_bf16.h>
#include <cuda_fp8.h>
#include <cuda_runtime.h>
#include <stdint.h>

__global__ void __launch_bounds__(256)
k_vlm_bf16_to_fp8_rowwise(const __nv_bfloat16 *__restrict__ x,
                          __nv_fp8_e4m3 *__restrict__ out_fp8,
                          float *__restrict__ out_scale,
                          uint32_t *__restrict__ fault_flag,
                          int M, int K) {
    int row = blockIdx.x;
    if (row >= M) return;
    const __nv_bfloat16 *xr = x + (size_t)row * K;
    __nv_fp8_e4m3 *orow = out_fp8 + (size_t)row * K;
    float amax = 0.0f; int bad = 0;
    for (int k = threadIdx.x; k < K; k += blockDim.x) {
        float v = __bfloat162float(xr[k]);
        if (!isfinite(v)) bad = 1;
        else amax = fmaxf(amax, fabsf(v));
    }
    if (__syncthreads_or(bad)) {
        if (threadIdx.x == 0 && fault_flag) atomicMax(fault_flag, 1u);
        return;
    }
    __shared__ float sm[8];
    for (int o = 16; o > 0; o >>= 1) amax = fmaxf(amax, __shfl_down_sync(0xFFFFFFFFu, amax, o));
    if ((threadIdx.x & 31) == 0) sm[threadIdx.x >> 5] = amax;
    __syncthreads();
    if (threadIdx.x == 0) {
        float g = 0.0f;
        for (int w = 0; w < 8; ++w) g = fmaxf(g, sm[w]);
        sm[0] = fmaxf(g / 448.0f, 1e-12f);
        out_scale[row] = sm[0];
    }
    __syncthreads();
    float inv_s = 1.0f / sm[0];
    for (int k = threadIdx.x; k < K; k += blockDim.x) {
        float q = __bfloat162float(xr[k]) * inv_s;
        orow[k] = __nv_fp8_e4m3(q);
    }
}

/* Hopper HBM3-tuned on-the-fly FP8-weight-dequant decode GEMV (2x less HBM3 weight bytes than BF16!).
 * Loads 8 FP8 weights per lane via uint2 (64-bit) & 8 BF16 activations via uint4 (128-bit). */
__global__ void __launch_bounds__(256)
k_vlm_decode_gemv_fp8(const __nv_bfloat16 *__restrict__ X,
                      const __nv_fp8_e4m3 *__restrict__ W_fp8,
                      const float *__restrict__ s_w,
                      __nv_bfloat16 *__restrict__ Y,
                      int B_bucket, int N, int K, int add_res) {
    int wid = threadIdx.x >> 5, lane = threadIdx.x & 31;
    int n = blockIdx.x * 8 + wid, b = blockIdx.y;
    if (n >= N || b >= B_bucket) return;
    const uint4 *x4 = (const uint4 *)(X + (size_t)b * K);
    const uint2 *w2 = (const uint2 *)(W_fp8 + (size_t)n * K);
    float acc = 0.0f;
    int K8 = K >> 3;
    for (int i = lane; i < K8; i += 32) {
        uint4 xv = __ldg(&x4[i]);
        uint2 wv = __ldg(&w2[i]);
        const __nv_bfloat16 *xb = (const __nv_bfloat16 *)&xv;
        const __nv_fp8_e4m3 *wb = (const __nv_fp8_e4m3 *)&wv;
        #pragma unroll
        for (int j = 0; j < 8; ++j) acc = fmaf(__bfloat162float(xb[j]), (float)wb[j], acc);
    }
    for (int o = 16; o > 0; o >>= 1) acc += __shfl_down_sync(0xFFFFFFFFu, acc, o);
    if (lane == 0) {
        float y = acc * s_w[n];
        if (add_res) y += __bfloat162float(Y[(size_t)b * N + n]);
        Y[(size_t)b * N + n] = __float2bfloat16_rn(y);
    }
}

#endif /* ALIEN_VLM_SM90_FP8_CUH */
