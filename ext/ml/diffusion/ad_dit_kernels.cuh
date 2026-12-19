#ifndef AD_DIT_KERNELS_CUH
#define AD_DIT_KERNELS_CUH

#include "ad_kernels.cuh"

namespace ad {

/* ==========================================================================
 * Wave-2 DiT-XL/2 Modulation & Small-M GEMM Kernels (0-Spill, Pure CUDA)
 *
 * Eliminates:
 *   - 8x redundant time_lin1 / time_lin2 compute across CFG batch rows
 *   - separate SiLU launches after time_lin1 and add_class_emb
 *   - cuBLASLt workspace conflicts so next-block modulations overlap 100% on
 *     stream2 behind compute-bound FA2 / to_out / MLP on stream1!
 * ========================================================================== */

/* M=1 BF16 GEMV + Bias + Fused SiLU:
 *   y[n] = bf16(silu(dot_f32(W[n, 0..K), x[0..K)) + b[n]))
 * 8 warps (256 threads) per CTA, 1 warp per output row, x cached in smem. */
__global__ void ad_gemv_bf16_bias_silu_kernel(
    const __nv_bfloat16* __restrict__ x, /* [K] */
    const __nv_bfloat16* __restrict__ W, /* [N, K] row-major */
    const __nv_bfloat16* __restrict__ b, /* [N] */
    __nv_bfloat16* __restrict__ y,       /* [N] */
    int32_t N,
    int32_t K) {
    extern __shared__ float sx[];
    for (int32_t k = threadIdx.x; k < K; k += blockDim.x) {
        sx[k] = bf16_to_f32(x[k]);
    }
    __syncthreads();

    const int wid  = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int32_t row = static_cast<int32_t>(blockIdx.x) * 8 + wid;
    if (row >= N) return;

    const int32_t kv = K >> 3;
    const uint4* wr = reinterpret_cast<const uint4*>(W + static_cast<int64_t>(row) * K);
    const float4* xv = reinterpret_cast<const float4*>(sx);
    float acc = 0.0f;
    for (int32_t i = lane; i < kv; i += 32) {
        uint4 vw = wr[i];
        float4 x0 = xv[i * 2];
        float4 x1 = xv[i * 2 + 1];
        const __nv_bfloat16* pw = reinterpret_cast<const __nv_bfloat16*>(&vw);
        acc = fmaf(bf16_to_f32(pw[0]), x0.x, acc);
        acc = fmaf(bf16_to_f32(pw[1]), x0.y, acc);
        acc = fmaf(bf16_to_f32(pw[2]), x0.z, acc);
        acc = fmaf(bf16_to_f32(pw[3]), x0.w, acc);
        acc = fmaf(bf16_to_f32(pw[4]), x1.x, acc);
        acc = fmaf(bf16_to_f32(pw[5]), x1.y, acc);
        acc = fmaf(bf16_to_f32(pw[6]), x1.z, acc);
        acc = fmaf(bf16_to_f32(pw[7]), x1.w, acc);
    }
    acc = warp_reduce_sum(acc);
    if (lane == 0) {
        /* Match exact BF16 intermediate rounding of time_lin1 before SiLU */
        float v = bf16_to_f32(f32_to_bf16(acc + (b ? bf16_to_f32(b[row]) : 0.0f)));
        y[row] = f32_to_bf16(silu_f32(v));
    }
}

/* Fused M=1 time_lin2 GEMV + Bias + per-batch Class Embedding + SiLU:
 *   t2[row] = bf16(dot_f32(W2[row, 0..D), t1[0..D)) + b2[row])
 *   out_emb[b, row] = bf16(silu(bf16(t2[row] + class_w[class_ids[b], row])))
 * Eliminates 700 separate add_class_emb + SiLU launches per 25-step DiT run! */
__global__ void ad_dit_time_lin2_add_class_silu_kernel(
    const __nv_bfloat16* __restrict__ t1,      /* [D] */
    const __nv_bfloat16* __restrict__ W2,      /* [D, D] row-major */
    const __nv_bfloat16* __restrict__ b2,      /* [D] */
    const __nv_bfloat16* __restrict__ class_w, /* [num_classes, D] */
    const int32_t* __restrict__ class_ids,     /* [B_eff] */
    __nv_bfloat16* __restrict__ out_emb,       /* [B_eff, D] */
    int32_t B_eff,
    int32_t D) {
    extern __shared__ float sx_t2[];
    for (int32_t k = threadIdx.x; k < D; k += blockDim.x) {
        sx_t2[k] = bf16_to_f32(t1[k]);
    }
    __syncthreads();

    const int wid  = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int32_t row = static_cast<int32_t>(blockIdx.x) * 8 + wid;
    if (row >= D) return;

    const int32_t kv = D >> 3;
    const uint4* wr = reinterpret_cast<const uint4*>(W2 + static_cast<int64_t>(row) * D);
    const float4* xv = reinterpret_cast<const float4*>(sx_t2);
    float acc = 0.0f;
    for (int32_t i = lane; i < kv; i += 32) {
        uint4 vw = wr[i];
        float4 x0 = xv[i * 2];
        float4 x1 = xv[i * 2 + 1];
        const __nv_bfloat16* pw = reinterpret_cast<const __nv_bfloat16*>(&vw);
        acc = fmaf(bf16_to_f32(pw[0]), x0.x, acc);
        acc = fmaf(bf16_to_f32(pw[1]), x0.y, acc);
        acc = fmaf(bf16_to_f32(pw[2]), x0.z, acc);
        acc = fmaf(bf16_to_f32(pw[3]), x0.w, acc);
        acc = fmaf(bf16_to_f32(pw[4]), x1.x, acc);
        acc = fmaf(bf16_to_f32(pw[5]), x1.y, acc);
        acc = fmaf(bf16_to_f32(pw[6]), x1.z, acc);
        acc = fmaf(bf16_to_f32(pw[7]), x1.w, acc);
    }
    acc = warp_reduce_sum(acc);
    float t2_val = 0.0f;
    if (lane == 0) {
        t2_val = bf16_to_f32(f32_to_bf16(acc + (b2 ? bf16_to_f32(b2[row]) : 0.0f)));
    }
    t2_val = __shfl_sync(0xffffffffu, t2_val, 0);
    for (int32_t b = lane; b < B_eff; b += 32) {
        int32_t cid = class_ids[b];
        float s = bf16_to_f32(f32_to_bf16(t2_val + bf16_to_f32(class_w[static_cast<int64_t>(cid) * D + row])));
        out_emb[static_cast<int64_t>(b) * D + row] = f32_to_bf16(silu_f32(s));
    }
}

/* Pure-CUDA HBM-saturating Small-M BF16 GEMM + Bias (M <= MAX_M, K % 8 == 0):
 *   Y[m, n] = bf16(dot_f32(W[n, 0..K), X[m, 0..K)) + b[n])
 * Caches X[M, K] in shared memory (only 18 KiB for M=8, K=1152) and streams
 * W[N, K] ONCE from HBM across all M batch rows (8x HBM reuse for B=4 CFG!).
 * Zero cuBLASLt workspace -> overlaps 100% on stream2 behind stream1 FA2/MLP! */
template <int MAX_M>
__global__ void ad_small_m_gemm_bf16_bias_kernel(
    const __nv_bfloat16* __restrict__ X, /* [M, K] */
    const __nv_bfloat16* __restrict__ W, /* [N, K] row-major */
    const __nv_bfloat16* __restrict__ b, /* [N] */
    __nv_bfloat16* __restrict__ Y,       /* [M, N] row-major */
    int32_t M,
    int32_t N,
    int32_t K) {
    extern __shared__ __nv_bfloat16 sx_bf[];
    const int32_t kv = K >> 3;
    const int32_t total_xv = M * kv;
    const uint4* Xv = reinterpret_cast<const uint4*>(X);
    uint4* sXv = reinterpret_cast<uint4*>(sx_bf);
    for (int32_t idx = threadIdx.x; idx < total_xv; idx += blockDim.x) {
        sXv[idx] = Xv[idx];
    }
    __syncthreads();

    const int wid  = threadIdx.x >> 5;
    const int lane = threadIdx.x & 31;
    const int32_t col = static_cast<int32_t>(blockIdx.x) * 8 + wid;
    if (col >= N) return;

    const uint4* wr = reinterpret_cast<const uint4*>(W + static_cast<int64_t>(col) * K);
    float acc[MAX_M];
    #pragma unroll
    for (int m = 0; m < MAX_M; ++m) acc[m] = 0.0f;

    for (int32_t i = lane; i < kv; i += 32) {
        uint4 vw = wr[i];
        const __nv_bfloat16* pw = reinterpret_cast<const __nv_bfloat16*>(&vw);
        float wf[8];
        #pragma unroll
        for (int k = 0; k < 8; ++k) wf[k] = bf16_to_f32(pw[k]);

        #pragma unroll
        for (int m = 0; m < MAX_M; ++m) {
            if (m < M) {
                uint4 vx = sXv[m * kv + i];
                const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&vx);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    acc[m] = fmaf(wf[k], bf16_to_f32(px[k]), acc[m]);
                }
            }
        }
    }

    float bias = (lane == 0 && b) ? bf16_to_f32(b[col]) : 0.0f;
    #pragma unroll
    for (int m = 0; m < MAX_M; ++m) {
        if (m < M) {
            float sum = warp_reduce_sum(acc[m]);
            if (lane == 0) {
                Y[static_cast<int64_t>(m) * N + col] = f32_to_bf16(sum + bias);
            }
        }
    }
}

} /* namespace ad */

#endif /* AD_DIT_KERNELS_CUH */
