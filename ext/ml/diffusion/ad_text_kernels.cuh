#ifndef AD_TEXT_KERNELS_CUH
#define AD_TEXT_KERNELS_CUH

#include "ad_kernels.cuh"

#include <cmath>
#include <cstdint>
#include <cuda_bf16.h>
#include <cuda_runtime.h>

namespace ad {

/* ==========================================================================
 * 1. CLIP-L Text Encoder Kernels (12 layers, D=768, H=12, d_h=64, max_len=77)
 * ========================================================================== */

__global__ void ad_clip_embed_bf16_kernel(
    const int32_t* __restrict__ token_ids,    /* [B, S] */
    const __nv_bfloat16* __restrict__ tok_w,  /* [vocab, 768] */
    const __nv_bfloat16* __restrict__ pos_w,  /* [77, 768] */
    __nv_bfloat16* __restrict__ out,          /* [B, S, 768] */
    int32_t B,
    int32_t S,
    int32_t D) {
    int64_t total = static_cast<int64_t>(B) * S * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t d = static_cast<int32_t>(idx % D);
        int64_t bs = idx / D;
        int32_t s = static_cast<int32_t>(bs % S);
        int32_t tid = token_ids[bs];
        float v = bf16_to_f32(tok_w[static_cast<int64_t>(tid) * D + d]) +
                  bf16_to_f32(pos_w[static_cast<int64_t>(s) * D + d]);
        out[idx] = f32_to_bf16(v);
    }
}

/* Affine two-pass centered LayerNorm for CLIP-L (eps = 1e-5) */
__global__ void ad_layernorm_affine_bf16_kernel(
    const __nv_bfloat16* __restrict__ x,
    const __nv_bfloat16* __restrict__ gamma,
    const __nv_bfloat16* __restrict__ beta,
    __nv_bfloat16* __restrict__ y,
    int64_t total_rows,
    int32_t D,
    float eps) {
    __shared__ float smem[32];
    int32_t vec_d = D >> 3;
    for (int64_t row = blockIdx.x; row < total_rows; row += gridDim.x) {
        const uint4* xv = reinterpret_cast<const uint4*>(x + row * D);
        uint4* yv = reinterpret_cast<uint4*>(y + row * D);
        const uint4* gv = reinterpret_cast<const uint4*>(gamma);
        const uint4* bv = reinterpret_cast<const uint4*>(beta);

        float sum = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 v = xv[i];
            const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&v);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum += bf16_to_f32(p[k]);
        }
        float mean = block_reduce_sum(sum, smem) / static_cast<float>(D);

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

        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i], vg = gv[i], vb = bv[i];
            const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&vx);
            const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
            const __nv_bfloat16* pb = reinterpret_cast<const __nv_bfloat16*>(&vb);
            uint4 vo;
            __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float xn = (bf16_to_f32(px[k]) - mean) * inv_std;
                po[k] = f32_to_bf16(xn * bf16_to_f32(pg[k]) + bf16_to_f32(pb[k]));
            }
            yv[i] = vo;
        }
    }
}

__global__ void ad_quick_gelu_inplace_bf16_kernel(__nv_bfloat16* __restrict__ x, int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        float v = bf16_to_f32(x[i]);
        x[i] = f32_to_bf16(v / (1.0f + expf(-1.702f * v)));
    }
}

/* Exact transformers.CLIPTextModel pooling (NO extra text_projection):
 *   when eos_token_id == 2: select argmax(input_ids[b, 0..S-1]) (first max on ties)
 *   else: select first index where input_ids[b, s] == eos_token_id (fallback S-1) */
__global__ void ad_clip_pool_eos_bf16_kernel(
    const __nv_bfloat16* __restrict__ hidden, /* [B, S, 768] */
    const int32_t* __restrict__ token_ids,    /* [B, S] */
    __nv_bfloat16* __restrict__ pooled_out,   /* [B, 768] */
    int32_t B,
    int32_t S,
    int32_t D,
    int32_t eos_token_id) {
    int32_t b = blockIdx.x;
    if (b >= B) return;
    __shared__ int32_t s_pos;
    if (threadIdx.x == 0) {
        const int32_t* ids = token_ids + static_cast<int64_t>(b) * S;
        int32_t chosen = S - 1;
        if (eos_token_id == 2) {
            int32_t best = ids[0];
            chosen = 0;
            for (int32_t s = 1; s < S; ++s) {
                if (ids[s] > best) { best = ids[s]; chosen = s; }
            }
        } else {
            for (int32_t s = 0; s < S; ++s) {
                if (ids[s] == eos_token_id) { chosen = s; break; }
            }
        }
        s_pos = chosen;
    }
    __syncthreads();
    int32_t pos = s_pos;
    for (int32_t d = threadIdx.x; d < D; d += blockDim.x) {
        pooled_out[static_cast<int64_t>(b) * D + d] = hidden[(static_cast<int64_t>(b) * S + pos) * D + d];
    }
}

/* ==========================================================================
 * 2. T5-XXL Text Encoder Kernels (24 layers, D=4096, FF=10240, H=64, d_h=64)
 * ========================================================================== */

__global__ void ad_t5_embed_bf16_kernel(
    const int32_t* __restrict__ token_ids,   /* [B, S] */
    const __nv_bfloat16* __restrict__ tok_w, /* [vocab, 4096] */
    __nv_bfloat16* __restrict__ out,         /* [B, S, 4096] */
    int32_t B,
    int32_t S,
    int32_t D) {
    int64_t total = static_cast<int64_t>(B) * S * D;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t d = static_cast<int32_t>(idx % D);
        int64_t bs = idx / D;
        int32_t tid = token_ids[bs];
        out[idx] = tok_w[static_cast<int64_t>(tid) * D + d];
    }
}

/* T5 RMSNorm (no mean subtraction, no bias, FP32 variance, eps = 1e-6) */
__global__ void ad_t5_rmsnorm_bf16_kernel(
    const __nv_bfloat16* __restrict__ x,
    const __nv_bfloat16* __restrict__ w,
    __nv_bfloat16* __restrict__ y,
    int64_t total_rows,
    int32_t D,
    float eps) {
    __shared__ float smem[32];
    int32_t vec_d = D >> 3;
    for (int64_t row = blockIdx.x; row < total_rows; row += gridDim.x) {
        const uint4* xv = reinterpret_cast<const uint4*>(x + row * D);
        uint4* yv = reinterpret_cast<uint4*>(y + row * D);
        const uint4* wv = reinterpret_cast<const uint4*>(w);

        float ss = 0.0f;
        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 v = xv[i];
            const __nv_bfloat16* p = reinterpret_cast<const __nv_bfloat16*>(&v);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float f = bf16_to_f32(p[k]);
                ss += f * f;
            }
        }
        float inv_rms = rsqrtf(block_reduce_sum(ss, smem) / static_cast<float>(D) + eps);

        for (int32_t i = threadIdx.x; i < vec_d; i += blockDim.x) {
            uint4 vx = xv[i], vw = wv[i];
            const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&vx);
            const __nv_bfloat16* pw = reinterpret_cast<const __nv_bfloat16*>(&vw);
            uint4 vo;
            __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float xn = bf16_to_f32(px[k]) * inv_rms;
                po[k] = f32_to_bf16(bf16_to_f32(f32_to_bf16(xn)) * bf16_to_f32(pw[k]));
            }
            yv[i] = vo;
        }
    }
}

/* T5 Gated GeGLU: out[i] = bf16(gelu_tanh(a[i]) * b[i]) */
__global__ void ad_t5_geglu_bf16_kernel(
    __nv_bfloat16* __restrict__ a_inout,
    const __nv_bfloat16* __restrict__ b,
    int64_t n) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < n; i += stride) {
        float ga = bf16_to_f32(f32_to_bf16(gelu_tanh_f32(bf16_to_f32(a_inout[i]))));
        float bv = bf16_to_f32(b[i]);
        a_inout[i] = f32_to_bf16(ga * bv);
    }
}

/* Build O(2*S - 1) T5 bidirectional relative position bucket LUT on host or device:
 * Matches transformers.T5Attention._relative_position_bucket(bidirectional=True, num_buckets=32, max_distance=128)
 * Index = (j - i) + (S - 1), valid for all i, j in [0, S). */
static inline int8_t t5_relative_position_bucket_host(int32_t relative_position, int32_t num_buckets = 32, int32_t max_distance = 128) {
    int32_t ret = 0;
    int32_t half = num_buckets / 2;
    int32_t n = relative_position;
    if (n > 0) {
        ret += half;
    } else {
        n = -n;
    }
    int32_t max_exact = half / 2;
    if (n < max_exact) {
        ret += n;
    } else {
        double ratio = std::log(static_cast<double>(n) / static_cast<double>(max_exact)) /
                       std::log(static_cast<double>(max_distance) / static_cast<double>(max_exact));
        int32_t val = max_exact + static_cast<int32_t>(ratio * static_cast<double>(half - max_exact));
        if (val > half - 1) val = half - 1;
        ret += val;
    }
    return static_cast<int8_t>(ret);
}

/* Rebuilds the O(2*S - 1) T5 relative position bucket LUT directly on GPU at the start of every
 * PHASE_TEXT invocation (since AD_REG_T5_BUCKET_LUT shares overlay space with PHASE_XFORM/VAE). */
__global__ void ad_build_t5_bucket_lut_kernel(
    int8_t* __restrict__ lut,
    int32_t S,
    int32_t num_buckets,
    int32_t max_distance) {
    int32_t total = 2 * S - 1;
    int32_t idx = static_cast<int32_t>(blockIdx.x) * blockDim.x + threadIdx.x;
    if (idx >= total) return;
    int32_t rel = idx - (S - 1);
    int32_t ret = 0;
    int32_t half = num_buckets / 2;
    int32_t n = rel;
    if (n > 0) {
        ret += half;
    } else {
        n = -n;
    }
    int32_t max_exact = half / 2;
    if (n < max_exact) {
        ret += n;
    } else {
        double ratio = log(static_cast<double>(n) / static_cast<double>(max_exact)) /
                       log(static_cast<double>(max_distance) / static_cast<double>(max_exact));
        int32_t val = max_exact + static_cast<int32_t>(ratio * static_cast<double>(half - max_exact));
        if (val > half - 1) val = half - 1;
        ret += val;
    }
    lut[idx] = static_cast<int8_t>(ret);
}

} /* namespace ad */

#endif /* AD_TEXT_KERNELS_CUH */
