#ifndef AD_KERNELS_CUH
#define AD_KERNELS_CUH

#include "alien_diffusion_cuda.h"

#include <cmath>
#include <cstdint>
#include <cuda_bf16.h>
#include <cuda_runtime.h>

namespace ad {

/* ==========================================================================
 * Device Helpers (Zero FP Atomics, 64-bit Indexing, Exact BF16/FP32 Math)
 * ========================================================================== */

static __device__ __forceinline__ float bf16_to_f32(__nv_bfloat16 x) {
    return __bfloat162float(x);
}

static __device__ __forceinline__ __nv_bfloat16 f32_to_bf16(float x) {
    return __float2bfloat16_rn(x);
}

static __device__ __forceinline__ float warp_reduce_sum(float v) {
    #pragma unroll
    for (int offset = 16; offset > 0; offset >>= 1) {
        v += __shfl_xor_sync(0xffffffffu, v, offset);
    }
    return v;
}

static __device__ __forceinline__ float block_reduce_sum(float v, float* smem_warp) {
    int lane = threadIdx.x & 31;
    int wid  = threadIdx.x >> 5;
    int nw   = blockDim.x >> 5;
    v = warp_reduce_sum(v);
    if (lane == 0) smem_warp[wid] = v;
    __syncthreads();
    float sum = (threadIdx.x < nw) ? smem_warp[threadIdx.x] : 0.0f;
    if (wid == 0) sum = warp_reduce_sum(sum);
    if (threadIdx.x == 0) smem_warp[0] = sum;
    __syncthreads();
    float out = smem_warp[0];
    __syncthreads();
    return out;
}

static __device__ __forceinline__ float gelu_tanh_f32(float x) {
    const float k0 = 0.7978845608028654f; /* sqrt(2 / pi) */
    const float k1 = 0.044715f;
    float x3 = x * x * x;
    return 0.5f * x * (1.0f + tanhf(k0 * (x + k1 * x3)));
}

static __device__ __forceinline__ float silu_f32(float x) {
    return x / (1.0f + expf(-x));
}

/* ==========================================================================
 * 1. Two-Pass Centered AdaLN-Zero LayerNorm (Elementwise Affine = False)
 *    x: [B, S, D], scale/shift: [B, D] (or strided by mod_stride)
 *    y[b, s, d] = (1 + scale[b, d]) * ((x - mean) * inv_std) + shift[b, d]
 * ========================================================================== */

__global__ void ad_adaln_layernorm_bf16_kernel(
    const __nv_bfloat16* __restrict__ x,
    const __nv_bfloat16* __restrict__ shift,
    const __nv_bfloat16* __restrict__ scale,
    __nv_bfloat16* __restrict__ y,
    int64_t total_rows,
    int32_t S,
    int32_t D,
    int64_t mod_stride,
    float eps) {
    __shared__ float smem[32];
    for (int64_t row = blockIdx.x; row < total_rows; row += gridDim.x) {
        int64_t b = row / S;
        const __nv_bfloat16* xr = x + row * D;
        __nv_bfloat16* yr = y + row * D;
        const __nv_bfloat16* sh = shift + b * mod_stride;
        const __nv_bfloat16* sc = scale + b * mod_stride;

        /* Fast register-cached single-pass path for D <= 4096 (vec_d <= 512, <= 2 uint4/thread for blockDim=256):
         * Reads x ONCE from HBM instead of 3 times! */
        int32_t vec_d = D >> 3;
        const uint4* xv = reinterpret_cast<const uint4*>(xr);
        if (vec_d <= 2 * static_cast<int32_t>(blockDim.x)) {
            uint4 rx[2];
            int32_t i0 = threadIdx.x;
            int32_t i1 = threadIdx.x + static_cast<int32_t>(blockDim.x);
            float sum = 0.0f;
            if (i0 < vec_d) {
                uint4 v = xv[i0]; rx[0] = v;
                const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&v);
                #pragma unroll
                for (int k = 0; k < 8; ++k) sum += bf16_to_f32(p[k]);
            }
            if (i1 < vec_d) {
                uint4 v = xv[i1]; rx[1] = v;
                const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&v);
                #pragma unroll
                for (int k = 0; k < 8; ++k) sum += bf16_to_f32(p[k]);
            }
            float mean = block_reduce_sum(sum, smem) / static_cast<float>(D);

            float vsum = 0.0f;
            if (i0 < vec_d) {
                const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&rx[0]);
                #pragma unroll
                for (int k = 0; k < 8; ++k) { float d = bf16_to_f32(p[k]) - mean; vsum = fmaf(d, d, vsum); }
            }
            if (i1 < vec_d) {
                const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&rx[1]);
                #pragma unroll
                for (int k = 0; k < 8; ++k) { float d = bf16_to_f32(p[k]) - mean; vsum = fmaf(d, d, vsum); }
            }
            float inv_std = rsqrtf(block_reduce_sum(vsum, smem) / static_cast<float>(D) + eps);

            uint4* yv = reinterpret_cast<uint4*>(yr);
            const uint4* shv = reinterpret_cast<const uint4*>(sh);
            const uint4* scv = reinterpret_cast<const uint4*>(sc);
            if (i0 < vec_d) {
                uint4 vsh = shv[i0], vsc = scv[i0], vo;
                const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&rx[0]);
                const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
                const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
                __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                    po[k] = f32_to_bf16(fmaf(xn, 1.0f + bf16_to_f32(psc[k]), bf16_to_f32(psh[k])));
                }
                yv[i0] = vo;
            }
            if (i1 < vec_d) {
                uint4 vsh = shv[i1], vsc = scv[i1], vo;
                const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&rx[1]);
                const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
                const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
                __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                    po[k] = f32_to_bf16(fmaf(xn, 1.0f + bf16_to_f32(psc[k]), bf16_to_f32(psh[k])));
                }
                yv[i1] = vo;
            }
            continue;
        }

        /* Generic fallback for D > 4096 */
        float sum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 v = xv[i];
            const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&v);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum += bf16_to_f32(p[k]);
        }
        float mean = block_reduce_sum(sum, smem) / static_cast<float>(D);

        /* Pass 2: centered variance */
        float vsum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 v = xv[i];
            const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&v);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float d = bf16_to_f32(p[k]) - mean;
                vsum += d * d;
            }
        }
        float inv_std = rsqrtf(block_reduce_sum(vsum, smem) / static_cast<float>(D) + eps);

        /* Pass 3: modulate & store */
        uint4* yv = reinterpret_cast<uint4*>(yr);
        const uint4* shv = reinterpret_cast<const uint4*>(sh);
        const uint4* scv = reinterpret_cast<const uint4*>(sc);
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            uint4 vsh = shv[i];
            uint4 vsc = scv[i];
            const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&vx);
            const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
            const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
            uint4 vo;
            __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                float out = xn * (1.0f + bf16_to_f32(psc[k])) + bf16_to_f32(psh[k]);
                po[k] = f32_to_bf16(out);
            }
            yv[i] = vo;
        }
    }
}

/* Fused gated residual + next AdaLN-Zero LayerNorm in ONE HBM pass:
 *   x[row, d] = x[row, d] + gate[b, d] * sub[row, d]
 *   y[row, d] = AdaLN(x[row, d], shift2[b, d], scale2[b, d])
 * next_mod_stride (< 0 defaults to mod_stride) allows fusing DiT block 27 (6*D) with final norm_out (2*D).
 */
__global__ void ad_gated_residual_adaln_bf16_kernel(
    __nv_bfloat16* __restrict__ x,
    const __nv_bfloat16* sub,
    const __nv_bfloat16* __restrict__ gate,
    const __nv_bfloat16* __restrict__ shift2,
    const __nv_bfloat16* __restrict__ scale2,
    __nv_bfloat16* y,
    int64_t total_rows,
    int32_t S,
    int32_t D,
    int64_t mod_stride,
    float eps,
    int64_t next_mod_stride = -1) {
    __shared__ float smem[32];
    const int64_t n_stride = (next_mod_stride >= 0) ? next_mod_stride : mod_stride;
    for (int64_t row = blockIdx.x; row < total_rows; row += gridDim.x) {
        int64_t b = row / S;
        __nv_bfloat16* xr = x + row * D;
        const __nv_bfloat16* sr = sub + row * D;
        __nv_bfloat16* yr = y + row * D;
        const __nv_bfloat16* gt  = gate + b * mod_stride;
        const __nv_bfloat16* sh2 = shift2 + b * n_stride;
        const __nv_bfloat16* sc2 = scale2 + b * n_stride;

        int32_t vec_d = D >> 3;
        uint4* xv = reinterpret_cast<uint4*>(xr);
        const uint4* sv = reinterpret_cast<const uint4*>(sr);
        const uint4* gv = reinterpret_cast<const uint4*>(gt);

        /* Fast register-cached path for D <= 4096 (vec_d <= 512, <= 2 uint4/thread for blockDim=256):
         * Reads x ONCE from HBM instead of 3 times -> 2.5x lower HBM traffic! */
        if (vec_d <= 2 * static_cast<int32_t>(blockDim.x)) {
            uint4 rx[2];
            int32_t i0 = threadIdx.x;
            int32_t i1 = threadIdx.x + static_cast<int32_t>(blockDim.x);
            float sum = 0.0f;
            if (i0 < vec_d) {
                uint4 vx = xv[i0], vs = sv[i0], vg = gv[i0];
                __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
                const __nv_bfloat16* ps = reinterpret_cast<const __nv_bfloat16*>(&vs);
                const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    __nv_bfloat16 ub = f32_to_bf16(bf16_to_f32(px[k]) + bf16_to_f32(pg[k]) * bf16_to_f32(ps[k]));
                    px[k] = ub;
                    sum += bf16_to_f32(ub);
                }
                xv[i0] = vx;
                rx[0] = vx;
            }
            if (i1 < vec_d) {
                uint4 vx = xv[i1], vs = sv[i1], vg = gv[i1];
                __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
                const __nv_bfloat16* ps = reinterpret_cast<const __nv_bfloat16*>(&vs);
                const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    __nv_bfloat16 ub = f32_to_bf16(bf16_to_f32(px[k]) + bf16_to_f32(pg[k]) * bf16_to_f32(ps[k]));
                    px[k] = ub;
                    sum += bf16_to_f32(ub);
                }
                xv[i1] = vx;
                rx[1] = vx;
            }
            float mean = block_reduce_sum(sum, smem) / static_cast<float>(D);

            float vsum = 0.0f;
            if (i0 < vec_d) {
                const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&rx[0]);
                #pragma unroll
                for (int k = 0; k < 8; ++k) { float d = bf16_to_f32(px[k]) - mean; vsum = fmaf(d, d, vsum); }
            }
            if (i1 < vec_d) {
                const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&rx[1]);
                #pragma unroll
                for (int k = 0; k < 8; ++k) { float d = bf16_to_f32(px[k]) - mean; vsum = fmaf(d, d, vsum); }
            }
            float inv_std = rsqrtf(block_reduce_sum(vsum, smem) / static_cast<float>(D) + eps);

            uint4* yv = reinterpret_cast<uint4*>(yr);
            const uint4* shv = reinterpret_cast<const uint4*>(sh2);
            const uint4* scv = reinterpret_cast<const uint4*>(sc2);
            if (i0 < vec_d) {
                uint4 vsh = shv[i0], vsc = scv[i0], vo;
                const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&rx[0]);
                const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
                const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
                __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                    po[k] = f32_to_bf16(fmaf(xn, 1.0f + bf16_to_f32(psc[k]), bf16_to_f32(psh[k])));
                }
                yv[i0] = vo;
            }
            if (i1 < vec_d) {
                uint4 vsh = shv[i1], vsc = scv[i1], vo;
                const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&rx[1]);
                const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
                const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
                __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                    po[k] = f32_to_bf16(fmaf(xn, 1.0f + bf16_to_f32(psc[k]), bf16_to_f32(psh[k])));
                }
                yv[i1] = vo;
            }
            continue;
        }

        /* Generic fallback for D > 4096 */
        /* Pass 1: update residual x in-place and accumulate sum */
        float sum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            uint4 vs = sv[i];
            uint4 vg = gv[i];
            __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
            const __nv_bfloat16* ps = reinterpret_cast<const __nv_bfloat16*>(&vs);
            const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float u = bf16_to_f32(px[k]) + bf16_to_f32(pg[k]) * bf16_to_f32(ps[k]);
                __nv_bfloat16 ub = f32_to_bf16(u);
                px[k] = ub;
                sum += bf16_to_f32(ub);
            }
            xv[i] = vx;
        }
        float mean = block_reduce_sum(sum, smem) / static_cast<float>(D);

        /* Pass 2: centered variance of updated x */
        float vsum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&vx);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float d = bf16_to_f32(px[k]) - mean;
                vsum += d * d;
            }
        }
        float inv_std = rsqrtf(block_reduce_sum(vsum, smem) / static_cast<float>(D) + eps);

        /* Pass 3: modulate & store y */
        uint4* yv = reinterpret_cast<uint4*>(yr);
        const uint4* shv = reinterpret_cast<const uint4*>(sh2);
        const uint4* scv = reinterpret_cast<const uint4*>(sc2);
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            uint4 vsh = shv[i];
            uint4 vsc = scv[i];
            const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&vx);
            const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
            const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
            uint4 vo;
            __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                po[k] = f32_to_bf16(xn * (1.0f + bf16_to_f32(psc[k])) + bf16_to_f32(psh[k]));
            }
            yv[i] = vo;
        }
    }
}

/* Fused gated residual only: x[row, d] += gate[b, d] * sub[row, d] (128-bit uint4 vectorized!) */
__global__ void ad_gated_residual_bf16_kernel(
    __nv_bfloat16* __restrict__ x,
    const __nv_bfloat16* __restrict__ sub,
    const __nv_bfloat16* __restrict__ gate,
    int64_t total_elems,
    int32_t S,
    int32_t D,
    int64_t mod_stride) {
    if ((D & 7) == 0 && (mod_stride & 7) == 0) {
        const int32_t D_vec = D >> 3;
        const int64_t mod_vec = mod_stride >> 3;
        const int64_t total_vec = total_elems >> 3;
        const int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
        uint4* x_v = reinterpret_cast<uint4*>(x);
        const uint4* sub_v = reinterpret_cast<const uint4*>(sub);
        const uint4* g_v = reinterpret_cast<const uint4*>(gate);
        for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x;
             idx < total_vec; idx += stride) {
            int64_t row = idx / D_vec;
            int32_t dv  = static_cast<int32_t>(idx - row * D_vec);
            int64_t b   = row / S;
            uint4 vx = x_v[idx];
            uint4 vs = sub_v[idx];
            uint4 vg = g_v[b * mod_vec + dv];
            __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
            const __nv_bfloat16* ps = reinterpret_cast<const __nv_bfloat16*>(&vs);
            const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
            #pragma unroll
            for (int i = 0; i < 8; ++i) {
                px[i] = f32_to_bf16(bf16_to_f32(px[i]) + bf16_to_f32(pg[i]) * bf16_to_f32(ps[i]));
            }
            x_v[idx] = vx;
        }
        return;
    }
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x;
         idx < total_elems; idx += stride) {
        int32_t d = static_cast<int32_t>(idx % D);
        int64_t b = (idx / D) / S;
        float v = bf16_to_f32(x[idx]) + bf16_to_f32(gate[b * mod_stride + d]) * bf16_to_f32(sub[idx]);
        x[idx] = f32_to_bf16(v);
    }
}

/* Exact-FP32 split-proj_out epilogue fused with gated residual + next-block AdaLN:
 *   sub_bf16 = bf16(sub_f32 + f32(bias))  (exact single BF16 round of proj_out_attn + proj_out_mlp + bias!)
 *   x += gate * sub_bf16;  y = LayerNorm(x) * (1 + scale2) + shift2 */
__global__ void ad_gated_residual_adaln_f32_bias_bf16_kernel(
    __nv_bfloat16* __restrict__ x,
    const float* __restrict__ sub_f32,
    const __nv_bfloat16* __restrict__ bias,
    const __nv_bfloat16* __restrict__ gate,
    const __nv_bfloat16* __restrict__ shift2,
    const __nv_bfloat16* __restrict__ scale2,
    __nv_bfloat16* __restrict__ y,
    int64_t rows,
    int32_t S,
    int32_t D,
    int64_t mod_stride,
    float eps) {
    __shared__ float smem[32];
    const int32_t vec_d = D >> 3;
    for (int64_t r = blockIdx.x; r < rows; r += gridDim.x) {
        int64_t b = r / S;
        __nv_bfloat16* xr = x + r * D;
        const float* sr = sub_f32 + r * D;
        __nv_bfloat16* yr = y + r * D;
        const __nv_bfloat16* gr  = gate   + b * mod_stride;
        const __nv_bfloat16* sh2 = shift2 + b * mod_stride;
        const __nv_bfloat16* sc2 = scale2 + b * mod_stride;

        uint4* xv = reinterpret_cast<uint4*>(xr);
        const float4* sv = reinterpret_cast<const float4*>(sr);
        const uint4* bv = reinterpret_cast<const uint4*>(bias);
        const uint4* gv = reinterpret_cast<const uint4*>(gr);
        float sum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            float4 s0 = sv[i * 2];
            float4 s1 = sv[i * 2 + 1];
            uint4 vb = bv[i];
            uint4 vg = gv[i];
            __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
            const __nv_bfloat16* pb = reinterpret_cast<const __nv_bfloat16*>(&vb);
            const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
            float sf[8] = {s0.x, s0.y, s0.z, s0.w, s1.x, s1.y, s1.z, s1.w};
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                __nv_bfloat16 sb = f32_to_bf16(sf[k] + bf16_to_f32(pb[k]));
                float u = bf16_to_f32(px[k]) + bf16_to_f32(pg[k]) * bf16_to_f32(sb);
                __nv_bfloat16 ub = f32_to_bf16(u);
                px[k] = ub;
                sum += bf16_to_f32(ub);
            }
            xv[i] = vx;
        }
        float mean = block_reduce_sum(sum, smem) / static_cast<float>(D);

        float vsum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&vx);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float d = bf16_to_f32(px[k]) - mean;
                vsum += d * d;
            }
        }
        float inv_std = rsqrtf(block_reduce_sum(vsum, smem) / static_cast<float>(D) + eps);

        uint4* yv = reinterpret_cast<uint4*>(yr);
        const uint4* shv = reinterpret_cast<const uint4*>(sh2);
        const uint4* scv = reinterpret_cast<const uint4*>(sc2);
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i];
            uint4 vsh = shv[i];
            uint4 vsc = scv[i];
            const __nv_bfloat16* px  = reinterpret_cast<const __nv_bfloat16*>(&vx);
            const __nv_bfloat16* psh = reinterpret_cast<const __nv_bfloat16*>(&vsh);
            const __nv_bfloat16* psc = reinterpret_cast<const __nv_bfloat16*>(&vsc);
            uint4 vo;
            __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                po[k] = f32_to_bf16(xn * (1.0f + bf16_to_f32(psc[k])) + bf16_to_f32(psh[k]));
            }
            yv[i] = vo;
        }
    }
}

__global__ void ad_gated_residual_f32_bias_bf16_kernel(
    __nv_bfloat16* __restrict__ x,
    const float* __restrict__ sub_f32,
    const __nv_bfloat16* __restrict__ bias,
    const __nv_bfloat16* __restrict__ gate,
    int64_t total_elems,
    int32_t S,
    int32_t D,
    int64_t mod_stride) {
    const int32_t D_vec = D >> 3;
    const int64_t mod_vec = mod_stride >> 3;
    const int64_t total_vec = total_elems >> 3;
    const int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    uint4* x_v = reinterpret_cast<uint4*>(x);
    const float4* s_v = reinterpret_cast<const float4*>(sub_f32);
    const uint4* b_v = reinterpret_cast<const uint4*>(bias);
    const uint4* g_v = reinterpret_cast<const uint4*>(gate);
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x;
         idx < total_vec; idx += stride) {
        int64_t row = idx / D_vec;
        int32_t dv  = static_cast<int32_t>(idx - row * D_vec);
        int64_t b   = row / S;
        uint4 vx = x_v[idx];
        float4 s0 = s_v[idx * 2];
        float4 s1 = s_v[idx * 2 + 1];
        uint4 vb = b_v[dv];
        uint4 vg = g_v[b * mod_vec + dv];
        __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
        const __nv_bfloat16* pb = reinterpret_cast<const __nv_bfloat16*>(&vb);
        const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
        float sf[8] = {s0.x, s0.y, s0.z, s0.w, s1.x, s1.y, s1.z, s1.w};
        #pragma unroll
        for (int i = 0; i < 8; ++i) {
            __nv_bfloat16 sb = f32_to_bf16(sf[i] + bf16_to_f32(pb[i]));
            px[i] = f32_to_bf16(bf16_to_f32(px[i]) + bf16_to_f32(pg[i]) * bf16_to_f32(sb));
        }
        x_v[idx] = vx;
    }
}

/* High-bandwidth M=1 BF16 GEMV + Bias: y[n] = bf16(dot_f32(W[n, 0..K), x[0..K)) + b[n]).
 * 8 warps (256 threads) per CTA, 1 warp per output row, x cached in smem, 128-bit uint4 coalesced W loads.
 * Eliminates cuBLASLt M=1->16 Tensor Core padding overhead across 76 FLUX AdaLN modulation projections/step! */
__global__ void ad_gemv_bf16_bias_kernel(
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
        y[row] = f32_to_bf16(acc + (b ? bf16_to_f32(b[row]) : 0.0f));
    }
}

/* ==========================================================================
 * 2. Elementwise Activations & Lossless FP32 cuBLASLt Fallback Epilogues
 * ========================================================================== */

__global__ void ad_silu_inplace_bf16_kernel(__nv_bfloat16* __restrict__ x, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        x[i] = f32_to_bf16(silu_f32(bf16_to_f32(x[i])));
    }
}

__global__ void ad_silu_copy_bf16_kernel(const __nv_bfloat16* __restrict__ x, __nv_bfloat16* __restrict__ y, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        y[i] = f32_to_bf16(silu_f32(bf16_to_f32(x[i])));
    }
}

__global__ void ad_gelu_tanh_inplace_bf16_kernel(__nv_bfloat16* __restrict__ x, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        x[i] = f32_to_bf16(gelu_tanh_f32(bf16_to_f32(x[i])));
    }
}

__global__ void ad_add_inplace_bf16_kernel(__nv_bfloat16* __restrict__ dst, const __nv_bfloat16* __restrict__ src, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        dst[i] = f32_to_bf16(bf16_to_f32(dst[i]) + bf16_to_f32(src[i]));
    }
}

/* Lossless FP32 cuBLASLt fallback epilogues (from AD_REG_GEMM_F32_STRIP):
 *   mode 0: BIAS (beta=0):      bf16(gemm_f32 + f32(bias))
 *   mode 1: GELU_BIAS (beta=0): bf16(gelu_tanh_f32(gemm_f32 + f32(bias)))
 *   mode 2: BIAS (beta=1):      bf16(gemm_f32 + f32(residual) + f32(bias))
 */
__global__ void ad_gemm_f32_epilogue_bf16_kernel(
    const float* __restrict__ gemm_f32,
    const __nv_bfloat16* __restrict__ bias,
    __nv_bfloat16* __restrict__ out_bf16,
    int64_t rows,
    int32_t N,
    int64_t out_ld,
    int32_t mode) {
    int64_t total = rows * N;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int64_t r = idx / N;
        int32_t c = static_cast<int32_t>(idx % N);
        float v = gemm_f32[idx];
        float b = bias ? bf16_to_f32(bias[c]) : 0.0f;
        int64_t oidx = r * out_ld + c;
        if (mode == 1) {
            v = gelu_tanh_f32(v + b);
        } else if (mode == 2) {
            v = v + bf16_to_f32(out_bf16[oidx]) + b;
        } else {
            v = v + b;
        }
        out_bf16[oidx] = f32_to_bf16(v);
    }
}

/* Range-reduced FP32 sincos with 0-byte stack frame (avoids libdevice Payne-Hanek stack frame) */
static __device__ __forceinline__ void fast_exact_sincosf(float x, float* s_out, float* c_out) {
    /* Cody-Waite reduction modulo 2*pi -> r in [-pi, pi], then degree-7/8 minimax polynomial (< 2 ULP) */
    const float inv_2pi = 0.15915494309189533577f;
    const float two_pi_hi = 6.28318500518798828125f;
    const float two_pi_lo = 3.01991605456336401403e-7f;
    float k = rintf(x * inv_2pi);
    float r = (x - k * two_pi_hi) - k * two_pi_lo;
    /* Reduce to [-pi/2, pi/2] via symmetry */
    const float pi_hi = 3.141592502593994140625f;
    const float pi_lo = 1.50995802728168200701e-7f;
    float sign_c = 1.0f;
    if (r > 1.5707963267948966f) {
        r = (pi_hi - r) + pi_lo;
        sign_c = -1.0f;
    } else if (r < -1.5707963267948966f) {
        r = (-pi_hi - r) - pi_lo;
        sign_c = -1.0f;
    }
    float r2 = r * r;
    /* Minimax sin(r) on [-pi/2, pi/2] */
    float sp = fmaf(r2, -2.39e-8f, 2.7526e-6f);
    sp = fmaf(r2, sp, -1.98409e-4f);
    sp = fmaf(r2, sp,  8.3333315e-3f);
    sp = fmaf(r2, sp, -1.666666664e-1f);
    *s_out = fmaf(r * r2, sp, r);
    /* Minimax cos(r) on [-pi/2, pi/2] */
    float cp = fmaf(r2, -2.605e-7f, 2.47609e-5f);
    cp = fmaf(r2, cp, -1.3888397e-3f);
    cp = fmaf(r2, cp,  4.16666418e-2f);
    cp = fmaf(r2, cp, -0.5f);
    *c_out = sign_c * fmaf(r2, cp, 1.0f);
}

/* ==========================================================================
 * 3. Sinusoidal Timestep Embedding (flip_sin_to_cos=True, downscale_freq_shift=0)
 * ========================================================================== */

__global__ void ad_sinusoidal_embed_bf16_kernel(
    const float* __restrict__ timesteps_table,
    const int32_t* __restrict__ step_idx_ptr,
    int32_t fixed_step,
    int32_t use_guidance_scalar,
    float fixed_scalar,
    __nv_bfloat16* __restrict__ out_bf16,
    int32_t B_eff,
    int32_t dim,
    float downscale_freq_shift) {
    int32_t half = dim >> 1;
    int32_t step = step_idx_ptr ? *step_idx_ptr : fixed_step;
    float tval = use_guidance_scalar ? fixed_scalar : timesteps_table[step];
    int32_t idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= half) return;
    float denom = static_cast<float>(half) - downscale_freq_shift;
    float exponent = -9.210340371976184f * static_cast<float>(idx) / denom;
    float arg = tval * __expf(exponent);
    float sv = 0.0f, cv = 0.0f;
    fast_exact_sincosf(arg, &sv, &cv);
    __nv_bfloat16 cb = f32_to_bf16(cv);
    __nv_bfloat16 sb = f32_to_bf16(sv);
    for (int32_t b = 0; b < B_eff; ++b) {
        out_bf16[static_cast<int64_t>(b) * dim + idx]        = cb;
        out_bf16[static_cast<int64_t>(b) * dim + half + idx] = sb;
    }
}

/* Vectorized 128-bit uint4 in-place tanh-GELU over [rows, cols] with row stride ld (both multiples of 8) */
__global__ void ad_gelu_inplace_strided_bf16_kernel(
    __nv_bfloat16* __restrict__ data,
    int32_t rows,
    int32_t cols,
    int32_t ld) {
    const int32_t cols_v = cols >> 3;
    const int32_t ld_v   = ld >> 3;
    const int64_t total  = static_cast<int64_t>(rows) * cols_v;
    uint4* dv = reinterpret_cast<uint4*>(data);
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    if (cols_v == ld_v) {
        for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < total; i += stride) {
            uint4 v = dv[i];
            __nv_bfloat16* p = reinterpret_cast<__nv_bfloat16*>(&v);
            #pragma unroll
            for (int k = 0; k < 8; ++k) p[k] = f32_to_bf16(gelu_tanh_f32(bf16_to_f32(p[k])));
            dv[i] = v;
        }
    } else {
        for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < total; i += stride) {
            int64_t r = i / cols_v;
            int32_t c = static_cast<int32_t>(i - r * cols_v);
            int64_t idx = r * ld_v + c;
            uint4 v = dv[idx];
            __nv_bfloat16* p = reinterpret_cast<__nv_bfloat16*>(&v);
            #pragma unroll
            for (int k = 0; k < 8; ++k) p[k] = f32_to_bf16(gelu_tanh_f32(bf16_to_f32(p[k])));
            dv[idx] = v;
        }
    }
}

/* ==========================================================================
 * 4. FLUX 3-Axis (16, 56, 56) RoPE Table + Fused QKV / QK-Norm / RoPE / Pack
 * ========================================================================== */

__global__ void ad_flux_build_rope_kernel(
    float* __restrict__ cos_out, /* [S_tot, 64] */
    float* __restrict__ sin_out, /* [S_tot, 64] */
    int32_t S_txt,
    int32_t Hp,
    int32_t Wp) {
    int32_t S_tot = S_txt + Hp * Wp;
    int32_t tid = blockIdx.x * blockDim.x + threadIdx.x;
    int32_t tok = tid >> 6;
    int32_t j   = tid & 63;
    if (tok >= S_tot) return;

    float pos = 0.0f;
    float freq = 0.0f;
    if (tok >= S_txt) {
        int32_t img_idx = tok - S_txt;
        int32_t py = img_idx / Wp;
        int32_t px = img_idx % Wp;
        if (j < 8) {
            pos = 0.0f;
            freq = __expf(-9.210340371976184f * static_cast<float>(2 * j) * (1.0f / 16.0f));
        } else if (j < 36) {
            pos = static_cast<float>(py);
            freq = __expf(-9.210340371976184f * static_cast<float>(2 * (j - 8)) * (1.0f / 56.0f));
        } else {
            pos = static_cast<float>(px);
            freq = __expf(-9.210340371976184f * static_cast<float>(2 * (j - 36)) * (1.0f / 56.0f));
        }
    }
    float ang = pos * freq;
    float sv = 0.0f, cv = 1.0f;
    fast_exact_sincosf(ang, &sv, &cv);
    cos_out[static_cast<int64_t>(tok) * 64 + j] = cv;
    sin_out[static_cast<int64_t>(tok) * 64 + j] = sv;
}

/* Fused QKV split + per-head RMSNorm (Q, K) + interleaved (2j, 2j+1) RoPE -> [B, S_out, H, 128].
 * Works for BOTH double-stream (writing txt at [0..S_txt) and img at [S_txt..S_tot))
 * AND single-stream (qkv_stride = 21504, writing full [0..S_tot)). */
__global__ void ad_qkv_qknorm_rope_pack_bf16_kernel(
    const __nv_bfloat16* __restrict__ qkv_in,   /* [B, S_in, qkv_stride] */
    const __nv_bfloat16* __restrict__ norm_q_w, /* [128] */
    const __nv_bfloat16* __restrict__ norm_k_w, /* [128] */
    const float* __restrict__ rope_cos,         /* [S_tot, 64] */
    const float* __restrict__ rope_sin,         /* [S_tot, 64] */
    __nv_bfloat16* __restrict__ q_out,          /* [B, S_tot, H, 128] */
    __nv_bfloat16* __restrict__ k_out,          /* [B, S_tot, H, 128] */
    __nv_bfloat16* __restrict__ v_out,          /* [B, S_tot, H, 128] */
    int32_t B,
    int32_t S_in,
    int32_t S_tot,
    int32_t s_dst_offset,
    int32_t H,
    int32_t qkv_stride,
    float eps) {
    /* One warp (32 threads) per (b, s, h): 128 dims = 4 elements (2 pairs) per lane */
    int64_t total_heads = static_cast<int64_t>(B) * S_in * H;
    int32_t lane = threadIdx.x & 31;
    int32_t warp_in_blk = threadIdx.x >> 5;
    int32_t warps_per_blk = blockDim.x >> 5;
    int64_t total_warps = static_cast<int64_t>(gridDim.x) * warps_per_blk;

    for (int64_t w = static_cast<int64_t>(blockIdx.x) * warps_per_blk + warp_in_blk;
         w < total_heads; w += total_warps) {
        int32_t h = static_cast<int32_t>(w % H);
        int64_t bs = w / H;
        int32_t s_in = static_cast<int32_t>(bs % S_in);
        int32_t b = static_cast<int32_t>(bs / S_in);
        int32_t s_dst = s_dst_offset + s_in;

        int32_t D = H * 128;
        const __nv_bfloat16* base = qkv_in + (static_cast<int64_t>(b) * S_in + s_in) * qkv_stride;
        const __nv_bfloat16* q_src = base + h * 128;
        const __nv_bfloat16* k_src = base + D + h * 128;
        const __nv_bfloat16* v_src = base + 2 * D + h * 128;

        /* Output in contiguous [B, H, S_tot, 128] (BHSD) layout for L2/DRAM-coalesced FA2! */
        int64_t out_off = ((static_cast<int64_t>(b) * H + h) * S_tot + s_dst) * 128;
        __nv_bfloat16* q_dst = q_out + out_off;
        __nv_bfloat16* k_dst = k_out + out_off;
        __nv_bfloat16* v_dst = v_out + out_off;

        /* Vectorized 64-bit uint2 loads/stores: 4 contiguous BF16 (2 RoPE pairs) per lane!
         * 32 lanes * 8 bytes = 256 contiguous bytes (2 full 128B cache lines per head!) */
        uint2 qv = reinterpret_cast<const uint2*>(q_src)[lane];
        uint2 kv = reinterpret_cast<const uint2*>(k_src)[lane];
        uint2 vv = reinterpret_cast<const uint2*>(v_src)[lane];
        uint2 nqv = reinterpret_cast<const uint2*>(norm_q_w)[lane];
        uint2 nkv = reinterpret_cast<const uint2*>(norm_k_w)[lane];
        float2 cv = reinterpret_cast<const float2*>(rope_cos + static_cast<int64_t>(s_dst) * 64)[lane];
        float2 sv = reinterpret_cast<const float2*>(rope_sin + static_cast<int64_t>(s_dst) * 64)[lane];

        const __nv_bfloat16* qp = reinterpret_cast<const __nv_bfloat16*>(&qv);
        const __nv_bfloat16* kp = reinterpret_cast<const __nv_bfloat16*>(&kv);
        const __nv_bfloat16* nqp = reinterpret_cast<const __nv_bfloat16*>(&nqv);
        const __nv_bfloat16* nkp = reinterpret_cast<const __nv_bfloat16*>(&nkv);

        float q0e = bf16_to_f32(qp[0]), q0o = bf16_to_f32(qp[1]);
        float q1e = bf16_to_f32(qp[2]), q1o = bf16_to_f32(qp[3]);
        float k0e = bf16_to_f32(kp[0]), k0o = bf16_to_f32(kp[1]);
        float k1e = bf16_to_f32(kp[2]), k1o = bf16_to_f32(kp[3]);

        float q_ss = warp_reduce_sum(q0e * q0e + q0o * q0o + q1e * q1e + q1o * q1o);
        float k_ss = warp_reduce_sum(k0e * k0e + k0o * k0o + k1e * k1e + k1o * k1o);
        float q_inv = rsqrtf(q_ss * (1.0f / 128.0f) + eps);
        float k_inv = rsqrtf(k_ss * (1.0f / 128.0f) + eps);

        q0e *= q_inv * bf16_to_f32(nqp[0]);
        q0o *= q_inv * bf16_to_f32(nqp[1]);
        q1e *= q_inv * bf16_to_f32(nqp[2]);
        q1o *= q_inv * bf16_to_f32(nqp[3]);

        k0e *= k_inv * bf16_to_f32(nkp[0]);
        k0o *= k_inv * bf16_to_f32(nkp[1]);
        k1e *= k_inv * bf16_to_f32(nkp[2]);
        k1o *= k_inv * bf16_to_f32(nkp[3]);

        uint2 qo, ko;
        __nv_bfloat16* qop = reinterpret_cast<__nv_bfloat16*>(&qo);
        __nv_bfloat16* kop = reinterpret_cast<__nv_bfloat16*>(&ko);
        qop[0] = f32_to_bf16(q0e * cv.x - q0o * sv.x);
        qop[1] = f32_to_bf16(q0o * cv.x + q0e * sv.x);
        qop[2] = f32_to_bf16(q1e * cv.y - q1o * sv.y);
        qop[3] = f32_to_bf16(q1o * cv.y + q1e * sv.y);

        kop[0] = f32_to_bf16(k0e * cv.x - k0o * sv.x);
        kop[1] = f32_to_bf16(k0o * cv.x + k0e * sv.x);
        kop[2] = f32_to_bf16(k1e * cv.y - k1o * sv.y);
        kop[3] = f32_to_bf16(k1o * cv.y + k1e * sv.y);

        reinterpret_cast<uint2*>(q_dst)[lane] = qo;
        reinterpret_cast<uint2*>(k_dst)[lane] = ko;
        reinterpret_cast<uint2*>(v_dst)[lane] = vv;
    }
}

/* Split joint attention output [B, S_tot, D] -> txt_out [B, S_txt, D] and img_out [B, S_img, D] (uint4 vectorized!) */
__global__ void ad_split_joint_stream_bf16_kernel(
    const __nv_bfloat16* __restrict__ joint,
    __nv_bfloat16* __restrict__ txt_out,
    __nv_bfloat16* __restrict__ img_out,
    int32_t B,
    int32_t S_txt,
    int32_t S_img,
    int32_t D) {
    int32_t S_tot = S_txt + S_img;
    if ((D & 7) == 0) {
        int32_t D_v = D >> 3;
        int64_t total_v = static_cast<int64_t>(B) * S_tot * D_v;
        int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
        const uint4* jv = reinterpret_cast<const uint4*>(joint);
        uint4* tv = reinterpret_cast<uint4*>(txt_out);
        uint4* iv = reinterpret_cast<uint4*>(img_out);
        for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total_v; idx += stride) {
            int64_t bs = idx / D_v;
            int32_t dv = static_cast<int32_t>(idx - bs * D_v);
            int32_t s  = static_cast<int32_t>(bs % S_tot);
            int32_t b  = static_cast<int32_t>(bs / S_tot);
            if (s < S_txt) {
                tv[(static_cast<int64_t>(b) * S_txt + s) * D_v + dv] = jv[idx];
            } else {
                iv[(static_cast<int64_t>(b) * S_img + (s - S_txt)) * D_v + dv] = jv[idx];
            }
        }
        return;
    }
    int64_t total = static_cast<int64_t>(B) * S_tot * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t d = static_cast<int32_t>(idx % D);
        int64_t bs = idx / D;
        int32_t s = static_cast<int32_t>(bs % S_tot);
        int32_t b = static_cast<int32_t>(bs / S_tot);
        if (s < S_txt) {
            txt_out[(static_cast<int64_t>(b) * S_txt + s) * D + d] = joint[idx];
        } else {
            img_out[(static_cast<int64_t>(b) * S_img + (s - S_txt)) * D + d] = joint[idx];
        }
    }
}

/* Pack txt [B, S_txt, D] + img [B, S_img, D] -> joint [B, S_tot, D] */
__global__ void ad_pack_joint_stream_bf16_kernel(
    const __nv_bfloat16* __restrict__ txt_in,
    const __nv_bfloat16* __restrict__ img_in,
    __nv_bfloat16* __restrict__ joint_out,
    int32_t B,
    int32_t S_txt,
    int32_t S_img,
    int32_t D) {
    int32_t S_tot = S_txt + S_img;
    int64_t total = static_cast<int64_t>(B) * S_tot * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t d = static_cast<int32_t>(idx % D);
        int64_t bs = idx / D;
        int32_t s = static_cast<int32_t>(bs % S_tot);
        int32_t b = static_cast<int32_t>(bs / S_tot);
        joint_out[idx] = (s < S_txt)
            ? txt_in[(static_cast<int64_t>(b) * S_txt + s) * D + d]
            : img_in[(static_cast<int64_t>(b) * S_img + (s - S_txt)) * D + d];
    }
}

/* Slice image tokens [S_txt..S_tot) out of joint [B, S_tot, D] -> img_out [B, S_img, D] */
__global__ void ad_slice_img_stream_bf16_kernel(
    const __nv_bfloat16* __restrict__ joint_in,
    __nv_bfloat16* __restrict__ img_out,
    int32_t B,
    int32_t S_txt,
    int32_t S_img,
    int32_t D) {
    int32_t S_tot = S_txt + S_img;
    int64_t total = static_cast<int64_t>(B) * S_img * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t d = static_cast<int32_t>(idx % D);
        int64_t bs = idx / D;
        int32_t s = static_cast<int32_t>(bs % S_img);
        int32_t b = static_cast<int32_t>(bs / S_img);
        img_out[idx] = joint_in[(static_cast<int64_t>(b) * S_tot + (S_txt + s)) * D + d];
    }
}

/* Single-stream MLP slice: read cols [9216..21504) of qkv_mlp_buf, apply tanh-GELU,
 * write to cols [3072..15360) of attn_mlp_cat (128-bit uint4 row-per-block, zero modulo!) */
__global__ void ad_single_gelu_pack_bf16_kernel(
    const __nv_bfloat16* __restrict__ qkv_mlp,   /* [B*S_tot, 21504] */
    __nv_bfloat16* __restrict__ attn_mlp_cat,    /* [B*S_tot, 15360] */
    int64_t rows,
    int32_t D,                                   /* 3072 */
    int32_t FF_D) {                              /* 12288 */
    const int32_t qkv_stride = 3 * D + FF_D;
    const int32_t cat_stride = D + FF_D;
    if (((D | FF_D) & 7) == 0) {
        const int32_t FF_vec = FF_D >> 3;
        for (int64_t r = blockIdx.x; r < rows; r += gridDim.x) {
            const uint4* src_v = reinterpret_cast<const uint4*>(qkv_mlp + r * qkv_stride + 3 * D);
            uint4* dst_v       = reinterpret_cast<uint4*>(attn_mlp_cat + r * cat_stride + D);
            for (int32_t cv = threadIdx.x; cv < FF_vec; cv += blockDim.x) {
                uint4 v = src_v[cv];
                __nv_bfloat16* p = reinterpret_cast<__nv_bfloat16*>(&v);
                #pragma unroll
                for (int i = 0; i < 8; ++i) p[i] = f32_to_bf16(gelu_tanh_f32(bf16_to_f32(p[i])));
                dst_v[cv] = v;
            }
        }
        return;
    }
    int64_t total = rows * FF_D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int64_t r = idx / FF_D;
        int32_t c = static_cast<int32_t>(idx % FF_D);
        float v = bf16_to_f32(qkv_mlp[r * qkv_stride + 3 * D + c]);
        attn_mlp_cat[r * cat_stride + D + c] = f32_to_bf16(gelu_tanh_f32(v));
    }
}

/* DiT QKV split [B_eff, S, 3*D] -> Q, K, V [B_eff, S, H, 72] */
__global__ void ad_dit_qkv_split_bf16_kernel(
    const __nv_bfloat16* __restrict__ qkv,
    __nv_bfloat16* __restrict__ q_out,
    __nv_bfloat16* __restrict__ k_out,
    __nv_bfloat16* __restrict__ v_out,
    int64_t rows,
    int32_t D) {
    int64_t total = rows * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int64_t r = idx / D;
        int32_t c = static_cast<int32_t>(idx % D);
        const __nv_bfloat16* src = qkv + r * (3 * D);
        q_out[idx] = src[c];
        k_out[idx] = src[D + c];
        v_out[idx] = src[2 * D + c];
    }
}

/* ==========================================================================
 * 5. FLUX Pack / Unpack & DiT Patchify / Unpatchify / Conditioning
 * ========================================================================== */

/* FLUX pack: unpacked [B, 16, H_lat, W_lat] -> packed [B, S_img, 64] BF16 */
__global__ void ad_flux_pack_latents_bf16_kernel(
    const __nv_bfloat16* __restrict__ x_unpacked,
    __nv_bfloat16* __restrict__ x_packed,
    int32_t B,
    int32_t H_lat,
    int32_t W_lat) {
    int32_t Hp = H_lat >> 1;
    int32_t Wp = W_lat >> 1;
    int32_t S_img = Hp * Wp;
    int64_t total = static_cast<int64_t>(B) * S_img * 64;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t ch = static_cast<int32_t>(idx & 63);
        int64_t bs = idx >> 6;
        int32_t tok = static_cast<int32_t>(bs % S_img);
        int32_t b   = static_cast<int32_t>(bs / S_img);
        int32_t py = tok / Wp, px = tok % Wp;
        int32_t c  = ch >> 2;
        int32_t dy = (ch >> 1) & 1, dx = ch & 1;
        int32_t y  = (py << 1) + dy, x = (px << 1) + dx;
        int64_t src_idx = (((static_cast<int64_t>(b) * 16 + c) * H_lat + y) * W_lat) + x;
        x_packed[idx] = x_unpacked[src_idx];
    }
}

/* FLUX unpack: packed [B, S_img, 64] BF16 -> unpacked [B, 16, H_lat, W_lat] FP32 */
__global__ void ad_flux_unpack_to_f32_kernel(
    const __nv_bfloat16* __restrict__ x_packed,
    float* __restrict__ x_unpacked_f32,
    int32_t B,
    int32_t H_lat,
    int32_t W_lat) {
    int32_t Hp = H_lat >> 1;
    int32_t Wp = W_lat >> 1;
    int32_t S_img = Hp * Wp;
    int64_t total = static_cast<int64_t>(B) * S_img * 64;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t ch = static_cast<int32_t>(idx & 63);
        int64_t bs = idx >> 6;
        int32_t tok = static_cast<int32_t>(bs % S_img);
        int32_t b   = static_cast<int32_t>(bs / S_img);
        int32_t py = tok / Wp, px = tok % Wp;
        int32_t c  = ch >> 2;
        int32_t dy = (ch >> 1) & 1, dx = ch & 1;
        int32_t y  = (py << 1) + dy, x = (px << 1) + dx;
        int64_t dst_idx = (((static_cast<int64_t>(b) * 16 + c) * H_lat + y) * W_lat) + x;
        x_unpacked_f32[dst_idx] = bf16_to_f32(x_packed[idx]);
    }
}

/* DiT 2x2 patchify + duplicate B -> 2*B (cond first, uncond second) into [2*B, 256, 16] BF16 */
__global__ void ad_dit_patchify_cfg_bf16_kernel(
    const __nv_bfloat16* __restrict__ lat_bf16, /* [B, 4, 32, 32] */
    __nv_bfloat16* __restrict__ patches_bf16,   /* [2*B, 256, 16] */
    int32_t B) {
    int64_t total = static_cast<int64_t>(B) * 256 * 16;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t ch = static_cast<int32_t>(idx & 15);
        int64_t bs = idx >> 4;
        int32_t tok = static_cast<int32_t>(bs & 255);
        int32_t b   = static_cast<int32_t>(bs >> 8);
        int32_t py = tok >> 4, px = tok & 15;
        /* Conv2d(4->1152, k=2, s=2) expects [c, dy, dx] order: ch = c*4 + dy*2 + dx */
        int32_t c  = ch >> 2;
        int32_t dy = (ch >> 1) & 1, dx = ch & 1;
        int32_t y  = (py << 1) + dy, x = (px << 1) + dx;
        __nv_bfloat16 v = lat_bf16[(((static_cast<int64_t>(b) * 4 + c) * 32 + y) * 32) + x];
        patches_bf16[idx] = v;
        patches_bf16[(static_cast<int64_t>(b + B) * 256 + tok) * 16 + ch] = v;
    }
}

/* Add static 2D sin-cos pos_embed [S, D] to [B_eff, S, D] in place */
__global__ void ad_add_pos_emb_bf16_kernel(
    __nv_bfloat16* __restrict__ hidden,
    const __nv_bfloat16* __restrict__ pos_emb,
    int32_t B_eff,
    int32_t S,
    int32_t D) {
    int64_t total = static_cast<int64_t>(B_eff) * S * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int64_t sd = idx % (static_cast<int64_t>(S) * D);
        hidden[idx] = f32_to_bf16(bf16_to_f32(hidden[idx]) + bf16_to_f32(pos_emb[sd]));
    }
}

/* DiT class embedding lookup + add timestep embedding: out[b, d] = t_emb[b, d] + class_w[class_ids[b], d] */
__global__ void ad_dit_add_class_emb_bf16_kernel(
    const __nv_bfloat16* __restrict__ t_emb,
    const __nv_bfloat16* __restrict__ class_w,
    const int32_t* __restrict__ class_ids,
    __nv_bfloat16* __restrict__ out_emb,
    int32_t B_eff,
    int32_t D) {
    int64_t total = static_cast<int64_t>(B_eff) * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t b = static_cast<int32_t>(idx / D);
        int32_t d = static_cast<int32_t>(idx % D);
        int32_t cid = class_ids[b];
        out_emb[idx] = f32_to_bf16(bf16_to_f32(t_emb[idx]) + bf16_to_f32(class_w[static_cast<int64_t>(cid) * D + d]));
    }
}

/* DiT unpatchify: [2*B, 256, 32] BF16 -> raw_out_f32 [2*B, 8, 32, 32] FP32
 * Matches diffusers DiTTransformer2DModel: ch = (dy * 2 + dx) * 8 + c */
__global__ void ad_dit_unpatchify_to_f32_kernel(
    const __nv_bfloat16* __restrict__ proj_out, /* [2*B, 256, 32] */
    float* __restrict__ raw_out_f32,            /* [2*B, 8, 32, 32] */
    int32_t B_eff) {
    int64_t total = static_cast<int64_t>(B_eff) * 256 * 32;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t ch  = static_cast<int32_t>(idx & 31);
        int64_t bs  = idx >> 5;
        int32_t tok = static_cast<int32_t>(bs & 255);
        int32_t b   = static_cast<int32_t>(bs >> 8);
        int32_t py  = tok >> 4, px = tok & 15;
        int32_t sp  = ch >> 3;
        int32_t c   = ch & 7;
        int32_t dy  = sp >> 1, dx = sp & 1;
        int32_t y   = (py << 1) + dy, x = (px << 1) + dx;
        raw_out_f32[(((static_cast<int64_t>(b) * 8 + c) * 32 + y) * 32) + x] = bf16_to_f32(proj_out[idx]);
    }
}

/* ==========================================================================
 * 6. Step-0 E2E Init, Step Counter Increment, and Exact Bitwise Schedulers
 * ========================================================================== */

/* Step-0 unconditional init node (inside graph_e2e and before looped graph_step):
 *   d_lat_bf16 = bf16(d_z0)
 *   d_lat_f32  = (state_dtype == BF16) ? f32(d_lat_bf16) : d_z0
 *   zeroes *d_step_idx and d_dpm_prev_x0 (when non-null).
 */
__global__ void ad_step_init_e2e_kernel(
    const float* __restrict__ d_z0,
    __nv_bfloat16* __restrict__ d_lat_bf16,
    float* __restrict__ d_lat_f32,
    float* __restrict__ d_dpm_prev_x0,
    int32_t* __restrict__ d_step_idx,
    int64_t lat_elems,
    int32_t state_dtype) {
    if (blockIdx.x == 0 && threadIdx.x == 0 && d_step_idx) {
        *d_step_idx = 0;
    }
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < lat_elems; i += stride) {
        float z = d_z0[i];
        __nv_bfloat16 zb = f32_to_bf16(z);
        d_lat_bf16[i] = zb;
        d_lat_f32[i]  = (state_dtype == AD_STATE_BF16) ? bf16_to_f32(zb) : z;
        if (d_dpm_prev_x0) d_dpm_prev_x0[i] = 0.0f;
    }
}

__global__ void ad_inc_step_idx_kernel(int32_t* __restrict__ d_step_idx) {
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        *d_step_idx += 1;
    }
}

/* FLUX Rectified-Flow Euler Step (exact diffusers v0.43.0 BF16 & FP32 modes) */
__global__ void ad_step_flow_euler_kernel(
    const float* __restrict__ v_f32,          /* unpacked [B, 16, H_lat, W_lat] */
    const float* __restrict__ sigmas,         /* [num_steps + 1] */
    const int32_t* __restrict__ step_idx_ptr,
    int32_t fixed_step,
    __nv_bfloat16* __restrict__ lat_bf16,
    float* __restrict__ lat_f32,
    int64_t lat_elems,
    int32_t state_dtype) {
    int32_t step = step_idx_ptr ? *step_idx_ptr : fixed_step;
    float dt_f32 = sigmas[step + 1] - sigmas[step];
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    if (state_dtype == AD_STATE_BF16) {
        /* Exact diffusers FlowMatchEulerDiscreteScheduler.step BF16 promotion (no FMA contraction):
         * dt is 0-dim f32, model_output is bf16 -> PyTorch promotes dt*v in bf16, then adds to f32(sample). */
        float dt_b = bf16_to_f32(f32_to_bf16(dt_f32));
        for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < lat_elems; i += stride) {
            float x_f = bf16_to_f32(lat_bf16[i]);
            float v_b = bf16_to_f32(f32_to_bf16(v_f32[i]));
            float delta_f = bf16_to_f32(f32_to_bf16(__fmul_rn(dt_b, v_b)));
            float x_next = __fadd_rn(x_f, delta_f);
            __nv_bfloat16 xb = f32_to_bf16(x_next);
            lat_f32[i]  = bf16_to_f32(xb);
            lat_bf16[i] = xb;
        }
    } else {
        for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < lat_elems; i += stride) {
            float x_next = __fadd_rn(lat_f32[i], __fmul_rn(dt_f32, v_f32[i]));
            lat_f32[i]  = x_next;
            lat_bf16[i] = f32_to_bf16(x_next);
        }
    }
}

/* DiT CFG + DDIM Step (exact diffusers v0.43.0 reciprocal inv_alpha multiply) */
template <bool WRITE_DEBUG_EPS>
__global__ void ad_step_cfg_ddim_kernel(
    const float* __restrict__ raw_out_f32, /* [2*B, 8, 32, 32] */
    const AdScheduleTables* __restrict__ sched,
    const int32_t* __restrict__ step_idx_ptr,
    int32_t fixed_step,
    float cfg_scale,
    __nv_bfloat16* __restrict__ lat_bf16,  /* [B, 4, 32, 32] */
    float* __restrict__ lat_f32,           /* [B, 4, 32, 32] */
    float* __restrict__ cfg_eps_out,       /* [B, 4, 32, 32] if WRITE_DEBUG_EPS */
    int32_t B,
    int32_t state_dtype) {
    int32_t step = step_idx_ptr ? *step_idx_ptr : fixed_step;
    float sigma_t   = sched->sigma_t[step];
    float inv_alpha = sched->inv_alpha[step];
    float a_prev    = sched->ddim_a_prev[step];
    float b_prev    = sched->ddim_b_prev[step];

    int64_t spatial = 32 * 32;
    int64_t lat_elems = static_cast<int64_t>(B) * 4 * spatial;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;

    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < lat_elems; idx += stride) {
        int32_t b  = static_cast<int32_t>(idx / (4 * spatial));
        int32_t rem = static_cast<int32_t>(idx % (4 * spatial));
        int32_t c  = rem / 1024;
        int32_t sp = rem & 1023;
        int64_t cond_idx   = (static_cast<int64_t>(b) * 8 + c) * 1024 + sp;
        int64_t uncond_idx = (static_cast<int64_t>(b + B) * 8 + c) * 1024 + sp;

        if (state_dtype == AD_STATE_BF16) {
            float ec = bf16_to_f32(f32_to_bf16(raw_out_f32[cond_idx]));
            float eu = bf16_to_f32(f32_to_bf16(raw_out_f32[uncond_idx]));
            float diff = bf16_to_f32(f32_to_bf16(ec - eu));
            float scaled = bf16_to_f32(f32_to_bf16(cfg_scale * diff));
            float eps = bf16_to_f32(f32_to_bf16(eu + scaled));
            if (WRITE_DEBUG_EPS && cfg_eps_out) cfg_eps_out[idx] = eps;

            float x = bf16_to_f32(lat_bf16[idx]);
            float s_eps = bf16_to_f32(f32_to_bf16(sigma_t * eps));
            float num = bf16_to_f32(f32_to_bf16(x - s_eps));
            float x0  = bf16_to_f32(f32_to_bf16(num * inv_alpha));
            float t0  = bf16_to_f32(f32_to_bf16(a_prev * x0));
            float t1  = bf16_to_f32(f32_to_bf16(b_prev * eps));
            __nv_bfloat16 xn_b = f32_to_bf16(t0 + t1);
            lat_bf16[idx] = xn_b;
            lat_f32[idx]  = bf16_to_f32(xn_b);
        } else {
            float ec = raw_out_f32[cond_idx];
            float eu = raw_out_f32[uncond_idx];
            float eps = eu + cfg_scale * (ec - eu);
            if (WRITE_DEBUG_EPS && cfg_eps_out) cfg_eps_out[idx] = eps;

            float x = lat_f32[idx];
            float x0 = (x - sigma_t * eps) * inv_alpha;
            float xn = a_prev * x0 + b_prev * eps;
            lat_f32[idx]  = xn;
            lat_bf16[idx] = f32_to_bf16(xn);
        }
    }
}

/* DiT CFG + DPM-Solver++ 2M Step:
 * Separate prev_x0_in (read) and prev_x0_out (write) pointers prove by construction
 * that order-1 steps (initial step 0 and terminal step N-1) NEVER touch prev_x0_in!
 * Exact diffusers v0.43.0 non-FMA __fmul_rn / __fsub_rn and read-before-write semantics.
 */
template <bool WRITE_DEBUG_EPS>
__global__ void ad_step_cfg_dpm2m_kernel(
    const float* __restrict__ raw_out_f32, /* [2*B, 8, 32, 32] */
    const AdScheduleTables* __restrict__ sched,
    const int32_t* __restrict__ step_idx_ptr,
    int32_t fixed_step,
    float cfg_scale,
    __nv_bfloat16* __restrict__ lat_bf16,  /* [B, 4, 32, 32] */
    float* __restrict__ lat_f32,           /* [B, 4, 32, 32] */
    const float* prev_x0_in,               /* nullptr on order-1 steps; may alias prev_x0_out */
    float* prev_x0_out,                    /* nullptr on terminal step N-1; may alias prev_x0_in */
    float* __restrict__ cfg_eps_out,       /* [B, 4, 32, 32] if WRITE_DEBUG_EPS */
    int32_t B,
    int32_t state_dtype) {
    int32_t step = step_idx_ptr ? *step_idx_ptr : fixed_step;
    int32_t N = sched->num_steps;
    int32_t ord = sched->step_order[step];
    bool is_terminal = (step == N - 1);

    float sigma_t    = sched->sigma_t[step];
    float inv_alpha  = sched->inv_alpha[step];
    float soa        = sched->sigma_over_alpha[step];
    float s_ratio    = sched->dpm_sigma_ratio[step];
    float a_expm1    = sched->dpm_alpha_expm1[step];
    float inv_r      = sched->dpm_inv_r[step];
    float c0         = sched->dpm_c0[step];
    float c1         = sched->dpm_c1[step];
    float c2         = sched->dpm_c2[step];

    int64_t spatial = 32 * 32;
    int64_t lat_elems = static_cast<int64_t>(B) * 4 * spatial;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;

    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < lat_elems; idx += stride) {
        int32_t b   = static_cast<int32_t>(idx / (4 * spatial));
        int32_t rem = static_cast<int32_t>(idx % (4 * spatial));
        int32_t c   = rem / 1024;
        int32_t sp  = rem & 1023;
        int64_t cond_idx   = (static_cast<int64_t>(b) * 8 + c) * 1024 + sp;
        int64_t uncond_idx = (static_cast<int64_t>(b + B) * 8 + c) * 1024 + sp;

#ifdef AD_TEST_FORCE_DPM_ORD1_READ
        /* Deliberate negative-control mutant for Wave 2 memcheck verification */
        float illicit = *reinterpret_cast<const volatile float*>(prev_x0_in + idx);
        lat_f32[idx] += illicit;
#endif

        if (state_dtype == AD_STATE_BF16) {
            float ec = bf16_to_f32(f32_to_bf16(raw_out_f32[cond_idx]));
            float eu = bf16_to_f32(f32_to_bf16(raw_out_f32[uncond_idx]));
            float diff = bf16_to_f32(f32_to_bf16(ec - eu));
            float scaled = bf16_to_f32(f32_to_bf16(cfg_scale * diff));
            float eps = bf16_to_f32(f32_to_bf16(eu + scaled));
            if (WRITE_DEBUG_EPS && cfg_eps_out) cfg_eps_out[idx] = eps;

            float x = bf16_to_f32(lat_bf16[idx]);
            float s_eps = bf16_to_f32(f32_to_bf16(__fmul_rn(sigma_t, eps)));
            float num = bf16_to_f32(f32_to_bf16(__fsub_rn(x, s_eps)));
            float m0  = bf16_to_f32(f32_to_bf16(__fmul_rn(num, inv_alpha)));

            if (is_terminal) {
                /* Terminal order-1: x_next = m0, NO read or write of history */
                __nv_bfloat16 xb = f32_to_bf16(m0);
                lat_bf16[idx] = xb;
                lat_f32[idx]  = bf16_to_f32(xb);
            } else if (ord == 1) {
                /* Initial order-1: NO read of prev_x0_in; write m0 to prev_x0_out */
                float term0 = bf16_to_f32(f32_to_bf16(__fmul_rn(a_expm1, m0)));
                float prod  = __fmul_rn(s_ratio, x);
                float xn_f  = __fsub_rn(prod, term0);
                __nv_bfloat16 xb = f32_to_bf16(xn_f);
                lat_bf16[idx] = xb;
                lat_f32[idx]  = bf16_to_f32(xb);
                if (prev_x0_out) prev_x0_out[idx] = m0;
            } else {
                /* Interior order-2: STRICT read-before-write */
                float m1 = bf16_to_f32(f32_to_bf16(prev_x0_in[idx]));
                float dm = bf16_to_f32(f32_to_bf16(__fsub_rn(m0, m1)));
                float D1 = bf16_to_f32(f32_to_bf16(__fmul_rn(inv_r, dm)));
                float term0 = bf16_to_f32(f32_to_bf16(__fmul_rn(a_expm1, m0)));
                float term1 = bf16_to_f32(f32_to_bf16(__fmul_rn(__fmul_rn(0.5f, a_expm1), D1)));
                float prod  = __fmul_rn(s_ratio, x);
                float xn_f  = __fsub_rn(__fsub_rn(prod, term0), term1);
                __nv_bfloat16 xb = f32_to_bf16(xn_f);
                lat_bf16[idx] = xb;
                lat_f32[idx]  = bf16_to_f32(xb);
                if (prev_x0_out) prev_x0_out[idx] = m0;
            }
        } else {
            float ec = raw_out_f32[cond_idx];
            float eu = raw_out_f32[uncond_idx];
            float eps = eu + cfg_scale * (ec - eu);
            if (WRITE_DEBUG_EPS && cfg_eps_out) cfg_eps_out[idx] = eps;

            float x = lat_f32[idx];
            float x0 = x * inv_alpha - eps * soa;

            if (is_terminal) {
                lat_f32[idx]  = x0;
                lat_bf16[idx] = f32_to_bf16(x0);
            } else if (ord == 1) {
                float xn = c0 * x + c1 * x0;
                lat_f32[idx]  = xn;
                lat_bf16[idx] = f32_to_bf16(xn);
                if (prev_x0_out) prev_x0_out[idx] = x0;
            } else {
                float old_prev = prev_x0_in[idx]; /* STRICT read-before-write */
                float xn = c0 * x + c1 * x0 + c2 * old_prev;
                lat_f32[idx]  = xn;
                lat_bf16[idx] = f32_to_bf16(xn);
                if (prev_x0_out) prev_x0_out[idx] = x0;
            }
        }
    }
}

/* Conversion helpers for host readback / staging */
__global__ void ad_f32_to_bf16_kernel(const float* __restrict__ src, __nv_bfloat16* __restrict__ dst, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        dst[i] = f32_to_bf16(src[i]);
    }
}

__global__ void ad_bf16_to_f32_kernel(const __nv_bfloat16* __restrict__ src, float* __restrict__ dst, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        dst[i] = bf16_to_f32(src[i]);
    }
}

} /* namespace ad */

#endif /* AD_KERNELS_CUH */
