/* AlienVLM Fused Norms, 2D/3D RoPE, Activations, Token Validation, & Scatter (<= 350 lines). */
#ifndef ALIEN_VLM_ROPE_NORM_CUH
#define ALIEN_VLM_ROPE_NORM_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <stdint.h>
#include "vlm_internal.cuh"

__device__ __forceinline__ float vlm_warp_sum(float v) {
    for (int o = 16; o > 0; o >>= 1) v += __shfl_down_sync(0xFFFFFFFFu, v, o);
    return v;
}

__device__ __forceinline__ float vlm_block_sum(float v) {
    __shared__ float sm[32];
    int lane = threadIdx.x & 31, wid = threadIdx.x >> 5;
    v = vlm_warp_sum(v);
    if (lane == 0) sm[wid] = v;
    __syncthreads();
    int nw = (blockDim.x + 31) >> 5;
    v = ((int)threadIdx.x < nw) ? sm[threadIdx.x] : 0.0f;
    if (wid == 0) v = vlm_warp_sum(v);
    __shared__ float total;
    if (threadIdx.x == 0) total = v;
    __syncthreads();
    return total;
}

/* Vectorized 128-bit (uint4 = 8 BF16) RMSNorm, LayerNorm, AddBiasRes, SwiGLU, GELU! */
__global__ void k_vlm_rmsnorm(const __nv_bfloat16 *__restrict__ x, const __nv_bfloat16 *__restrict__ w,
                              __nv_bfloat16 *__restrict__ out, int N, int H, float eps) {
    int row = blockIdx.x;
    if (row >= N) return;
    int H8 = H >> 3;
    const uint4 *x4 = (const uint4 *)(x + (size_t)row * H);
    const uint4 *w4 = (const uint4 *)w;
    uint4 *o4 = (uint4 *)(out + (size_t)row * H);
    float s = 0.0f;
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 v = x4[d];
        const __nv_bfloat162 *b = (const __nv_bfloat162 *)&v;
        #pragma unroll
        for (int j = 0; j < 4; ++j) { float2 f = __bfloat1622float2(b[j]); s += f.x * f.x + f.y * f.y; }
    }
    float inv = rsqrtf(vlm_block_sum(s) / (float)H + eps);
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 xv = x4[d], wv = w4[d], ov;
        const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xv, *wb = (const __nv_bfloat162 *)&wv;
        __nv_bfloat162 *ob = (__nv_bfloat162 *)&ov;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb[j]), wf = __bfloat1622float2(wb[j]);
            ob[j] = __floats2bfloat162_rn(xf.x * inv * wf.x, xf.y * inv * wf.y);
        }
        o4[d] = ov;
    }
}

__global__ void k_vlm_layernorm(const __nv_bfloat16 *__restrict__ x, const __nv_bfloat16 *__restrict__ w,
                                const __nv_bfloat16 *__restrict__ b, __nv_bfloat16 *__restrict__ out,
                                int N, int H, float eps) {
    int row = blockIdx.x;
    if (row >= N) return;
    int H8 = H >> 3;
    const uint4 *x4 = (const uint4 *)(x + (size_t)row * H);
    const uint4 *w4 = (const uint4 *)w, *b4 = (const uint4 *)b;
    uint4 *o4 = (uint4 *)(out + (size_t)row * H);
    float s = 0.0f;
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 v = x4[d]; const __nv_bfloat162 *p = (const __nv_bfloat162 *)&v;
        #pragma unroll
        for (int j = 0; j < 4; ++j) { float2 f = __bfloat1622float2(p[j]); s += f.x + f.y; }
    }
    float mean = vlm_block_sum(s) / (float)H;
    float vs = 0.0f;
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 v = x4[d]; const __nv_bfloat162 *p = (const __nv_bfloat162 *)&v;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f = __bfloat1622float2(p[j]);
            float d0 = f.x - mean, d1 = f.y - mean;
            vs += d0 * d0 + d1 * d1;
        }
    }
    float inv = rsqrtf(vlm_block_sum(vs) / (float)H + eps);
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 xv = x4[d], wv = w4[d], bv = b4[d], ov;
        const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xv, *wb = (const __nv_bfloat162 *)&wv, *bb = (const __nv_bfloat162 *)&bv;
        __nv_bfloat162 *ob = (__nv_bfloat162 *)&ov;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb[j]), wf = __bfloat1622float2(wb[j]), bf = __bfloat1622float2(bb[j]);
            ob[j] = __floats2bfloat162_rn((xf.x - mean) * inv * wf.x + bf.x, (xf.y - mean) * inv * wf.y + bf.y);
        }
        o4[d] = ov;
    }
}

__global__ void k_vlm_add_bias_res(__nv_bfloat16 *__restrict__ dst, const __nv_bfloat16 *__restrict__ in,
                                   const __nv_bfloat16 *__restrict__ bias, int N, int H) {
    int row = blockIdx.x;
    if (row >= N) return;
    int H8 = H >> 3;
    uint4 *d4 = (uint4 *)(dst + (size_t)row * H);
    const uint4 *i4 = (const uint4 *)(in + (size_t)row * H);
    const uint4 *b4 = (const uint4 *)bias;
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 dv = d4[d], iv = i4[d], bv = b4 ? b4[d] : make_uint4(0u, 0u, 0u, 0u), ov;
        const __nv_bfloat162 *db = (const __nv_bfloat162 *)&dv, *ib = (const __nv_bfloat162 *)&iv, *bb = (const __nv_bfloat162 *)&bv;
        __nv_bfloat162 *ob = (__nv_bfloat162 *)&ov;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 df = __bfloat1622float2(db[j]), inf = __bfloat1622float2(ib[j]);
            float2 bf = b4 ? __bfloat1622float2(bb[j]) : make_float2(0.0f, 0.0f);
            ob[j] = __floats2bfloat162_rn(df.x + inf.x + bf.x, df.y + inf.y + bf.y);
        }
        d4[d] = ov;
    }
}

__global__ void k_vlm_add_bias_inplace(__nv_bfloat16 *__restrict__ x, const __nv_bfloat16 *__restrict__ bias,
                                       int N, int H) {
    int row = blockIdx.x;
    if (row >= N) return;
    __nv_bfloat16 *xr = x + (size_t)row * H;
    for (int d = threadIdx.x; d < H; d += blockDim.x) {
        xr[d] = __float2bfloat16_rn(__bfloat162float(xr[d]) + __bfloat162float(bias[d]));
    }
}

/* Vectorized uint4 SwiGLU on packed [N, 2*I] -> [N, I] with optional bias [2*I]. */
__global__ void k_vlm_swiglu(const __nv_bfloat16 *__restrict__ gu, const __nv_bfloat16 *__restrict__ bias,
                             __nv_bfloat16 *__restrict__ out, int N, int I) {
    int row = blockIdx.x;
    if (row >= N) return;
    int I8 = I >> 3;
    const uint4 *g4 = (const uint4 *)(gu + (size_t)row * (2 * I));
    const uint4 *u4 = (const uint4 *)(gu + (size_t)row * (2 * I) + I);
    const uint4 *bg4 = bias ? (const uint4 *)bias : nullptr;
    const uint4 *bu4 = bias ? (const uint4 *)(bias + I) : nullptr;
    uint4 *o4 = (uint4 *)(out + (size_t)row * I);
    for (int d = threadIdx.x; d < I8; d += blockDim.x) {
        uint4 gv = g4[d], uv = u4[d], ov;
        uint4 bgv = bg4 ? bg4[d] : make_uint4(0u,0u,0u,0u), buv = bu4 ? bu4[d] : make_uint4(0u,0u,0u,0u);
        const __nv_bfloat162 *gb = (const __nv_bfloat162 *)&gv, *ub = (const __nv_bfloat162 *)&uv;
        const __nv_bfloat162 *bgb = (const __nv_bfloat162 *)&bgv, *bub = (const __nv_bfloat162 *)&buv;
        __nv_bfloat162 *ob = (__nv_bfloat162 *)&ov;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 gf = __bfloat1622float2(gb[j]), uf = __bfloat1622float2(ub[j]);
            if (bias) { float2 bf0 = __bfloat1622float2(bgb[j]), bf1 = __bfloat1622float2(bub[j]); gf.x += bf0.x; gf.y += bf0.y; uf.x += bf1.x; uf.y += bf1.y; }
            ob[j] = __floats2bfloat162_rn((gf.x / (1.0f + __expf(-gf.x))) * uf.x,
                                          (gf.y / (1.0f + __expf(-gf.y))) * uf.y);
        }
        o4[d] = ov;
    }
}

/* Vectorized uint4 GELU (exact erf for Qwen merger, tanh for SigLIP MLP) in-place with optional bias. */
__global__ void k_vlm_gelu_inplace(__nv_bfloat16 *__restrict__ x, const __nv_bfloat16 *__restrict__ bias,
                                   int N, int H, int use_tanh) {
    int row = blockIdx.x;
    if (row >= N) return;
    int H8 = H >> 3;
    uint4 *x4 = (uint4 *)(x + (size_t)row * H);
    const uint4 *b4 = bias ? (const uint4 *)bias : nullptr;
    for (int d = threadIdx.x; d < H8; d += blockDim.x) {
        uint4 xv = x4[d], bv = b4 ? b4[d] : make_uint4(0u,0u,0u,0u), ov;
        const __nv_bfloat162 *xb = (const __nv_bfloat162 *)&xv, *bb = (const __nv_bfloat162 *)&bv;
        __nv_bfloat162 *ob = (__nv_bfloat162 *)&ov;
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 xf = __bfloat1622float2(xb[j]);
            if (b4) { float2 bf = __bfloat1622float2(bb[j]); xf.x += bf.x; xf.y += bf.y; }
            float y0 = use_tanh ? 0.5f * xf.x * (1.0f + tanhf(0.7978845608f * (xf.x + 0.044715f * xf.x * xf.x * xf.x)))
                                : 0.5f * xf.x * (1.0f + erff(xf.x * 0.7071067811865475f));
            float y1 = use_tanh ? 0.5f * xf.y * (1.0f + tanhf(0.7978845608f * (xf.y + 0.044715f * xf.y * xf.y * xf.y)))
                                : 0.5f * xf.y * (1.0f + erff(xf.y * 0.7071067811865475f));
            ob[j] = __floats2bfloat162_rn(y0, y1);
        }
        x4[d] = ov;
    }
}

#include "vlm_scatter_rope.cuh"

#endif /* ALIEN_VLM_ROPE_NORM_CUH */
