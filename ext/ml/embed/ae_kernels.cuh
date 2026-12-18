#ifndef AE_KERNELS_CUH
#define AE_KERNELS_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <float.h>
#include <math.h>
#include <stdint.h>

#include "alien_embed_cuda.h"

static __device__ __forceinline__ float ae_bf16_to_f32(uint16_t b) {
    uint32_t u = ((uint32_t)b) << 16;
    return __uint_as_float(u);
}

static __device__ __forceinline__ uint16_t ae_f32_to_bf16(float f) {
    uint16_t r;
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(f));
    return r;
}

static __device__ __forceinline__ float ae_warp_sum(float v) {
    v += __shfl_xor_sync(0xffffffffu, v, 16);
    v += __shfl_xor_sync(0xffffffffu, v, 8);
    v += __shfl_xor_sync(0xffffffffu, v, 4);
    v += __shfl_xor_sync(0xffffffffu, v, 2);
    v += __shfl_xor_sync(0xffffffffu, v, 1);
    return v;
}

static __device__ __forceinline__ float ae_warp_max(float v) {
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 16));
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 8));
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 4));
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 2));
    v = fmaxf(v, __shfl_xor_sync(0xffffffffu, v, 1));
    return v;
}

/* -------------------------------------------------------------------------
 * 1. Token Embedding Gather + Optional Visual Scatter + Optional 1D Pos/Type
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_embed_gather_scatter_bf16(
    const int32_t *__restrict__ token_ids,   /* [T] */
    const uint16_t *__restrict__ tok_emb,    /* [V, D] */
    const uint16_t *__restrict__ pos_emb,    /* optional [max_pos, D] (RoBERTa) */
    const uint16_t *__restrict__ type_emb,   /* optional [1, D] (RoBERTa) */
    const int32_t *__restrict__ pos_ids,     /* optional [T] */
    const int32_t *__restrict__ vis_slot,    /* optional [T], -1 or [0, n_vis) */
    const uint16_t *__restrict__ vis_embeds, /* optional [n_vis, D] */
    uint16_t *__restrict__ out,              /* [T, D] */
    uint32_t T,
    uint32_t D,
    uint32_t pos_offset,                     /* pad_id + 1 for RoBERTa, else 0 */
    uint32_t n_vis)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;

    int32_t vs = (vis_slot != nullptr && vis_embeds != nullptr) ? vis_slot[t] : -1;
    uint32_t tid = threadIdx.x;
    uint16_t *dst = out + (uint64_t)t * D;

    if (vs >= 0 && (uint32_t)vs < n_vis) {
        const uint16_t *src = vis_embeds + (uint64_t)(uint32_t)vs * D;
        if ((D & 7u) == 0u) {
            const uint4 *s4 = (const uint4 *)src;
            uint4 *d4 = (uint4 *)dst;
            uint32_t D4 = D >> 3;
            for (uint32_t i = tid; i < D4; i += blockDim.x) d4[i] = s4[i];
        } else {
            for (uint32_t i = tid; i < D; i += blockDim.x) dst[i] = src[i];
        }
        return;
    }

    uint32_t tok = (uint32_t)token_ids[t];
    const uint16_t *te = tok_emb + (uint64_t)tok * D;

    if (pos_emb == nullptr) {
        if ((D & 7u) == 0u) {
            const uint4 *s4 = (const uint4 *)te;
            uint4 *d4 = (uint4 *)dst;
            uint32_t D4 = D >> 3;
            for (uint32_t i = tid; i < D4; i += blockDim.x) d4[i] = s4[i];
        } else {
            for (uint32_t i = tid; i < D; i += blockDim.x) dst[i] = te[i];
        }
    } else {
        uint32_t pid = (uint32_t)pos_ids[t] + pos_offset;
        const uint16_t *pe = pos_emb + (uint64_t)pid * D;
        for (uint32_t i = tid; i < D; i += blockDim.x) {
            float v = ae_bf16_to_f32(te[i]) + ae_bf16_to_f32(pe[i]);
            if (type_emb != nullptr) v += ae_bf16_to_f32(type_emb[i]);
            dst[i] = ae_f32_to_bf16(v);
        }
    }
}

/* -------------------------------------------------------------------------
 * 2. Vectorized 128-bit (uint4 = 8x BF16) Single-HBM-Read RMSNorm & Residual+RMSNorm
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_rmsnorm_bf16(
    const uint16_t *__restrict__ x,
    const uint16_t *__restrict__ gamma,
    uint16_t *__restrict__ y,
    uint32_t T,
    uint32_t D,
    float eps)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float smem[8];

    const uint16_t *xr = x + (uint64_t)t * D;
    uint16_t *yr = y + (uint64_t)t * D;
    uint32_t tid = threadIdx.x;

    float sum_sq = 0.0f;
    if ((D & 7u) == 0u && D <= 4096u) {
        /* Single-pass HBM read: keep up to 2 uint4 chunks (16 BF16) in registers! */
        uint32_t D8 = D >> 3;
        const uint4 *x4 = (const uint4 *)xr;
        const uint4 *g4 = (const uint4 *)gamma;
        uint4 *y4 = (uint4 *)yr;
        uint4 v0{0,0,0,0}, v1{0,0,0,0};
        if (tid < D8) {
            v0 = x4[tid];
            uint16_t h[8]; memcpy(h, &v0, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) { float f = ae_bf16_to_f32(h[k]); sum_sq = fmaf(f, f, sum_sq); }
        }
        if (tid + 256u < D8) {
            v1 = x4[tid + 256u];
            uint16_t h[8]; memcpy(h, &v1, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) { float f = ae_bf16_to_f32(h[k]); sum_sq = fmaf(f, f, sum_sq); }
        }
        sum_sq = ae_warp_sum(sum_sq);
        if ((tid & 31u) == 0u) smem[tid >> 5] = sum_sq;
        __syncthreads();
        float tot = (tid < 8u) ? smem[tid] : 0.0f;
        if (tid < 32u) {
            tot = ae_warp_sum(tot);
            if (tid == 0u) smem[0] = rsqrtf(tot / (float)D + eps);
        }
        __syncthreads();
        float inv = smem[0];

        if (tid < D8) {
            uint4 gw = g4[tid];
            uint16_t hx[8], hg[8], ho[8];
            memcpy(hx, &v0, 16); memcpy(hg, &gw, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) ho[k] = ae_f32_to_bf16(ae_bf16_to_f32(hx[k]) * inv * ae_bf16_to_f32(hg[k]));
            uint4 o4; memcpy(&o4, ho, 16); y4[tid] = o4;
        }
        if (tid + 256u < D8) {
            uint4 gw = g4[tid + 256u];
            uint16_t hx[8], hg[8], ho[8];
            memcpy(hx, &v1, 16); memcpy(hg, &gw, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) ho[k] = ae_f32_to_bf16(ae_bf16_to_f32(hx[k]) * inv * ae_bf16_to_f32(hg[k]));
            uint4 o4; memcpy(&o4, ho, 16); y4[tid + 256u] = o4;
        }
        return;
    }

    for (uint32_t i = tid; i < D; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]);
        sum_sq = fmaf(v, v, sum_sq);
    }
    sum_sq = ae_warp_sum(sum_sq);
    if ((tid & 31u) == 0u) smem[tid >> 5] = sum_sq;
    __syncthreads();
    float tot = (tid < 8u) ? smem[tid] : 0.0f;
    if (tid < 32u) {
        tot = ae_warp_sum(tot);
        if (tid == 0u) smem[0] = rsqrtf(tot / (float)D + eps);
    }
    __syncthreads();
    float inv = smem[0];

    for (uint32_t i = tid; i < D; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]) * inv * ae_bf16_to_f32(gamma[i]);
        yr[i] = ae_f32_to_bf16(v);
    }
}

extern "C" __global__ void __launch_bounds__(256, 2)
ae_fused_residual_rmsnorm_bf16(
    uint16_t *__restrict__ x,             /* in/out residual [T, D] */
    const uint16_t *__restrict__ delta,   /* [T, D] */
    const uint16_t *__restrict__ gamma,   /* [D] */
    uint16_t *__restrict__ y,             /* normalized out [T, D] */
    uint32_t T,
    uint32_t D,
    float eps)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float smem[8];

    uint16_t *xr = x + (uint64_t)t * D;
    const uint16_t *dr = delta + (uint64_t)t * D;
    uint16_t *yr = y + (uint64_t)t * D;
    uint32_t tid = threadIdx.x;

    float sum_sq = 0.0f;
    if ((D & 7u) == 0u && D <= 4096u) {
        uint32_t D8 = D >> 3;
        uint4 *x4 = (uint4 *)xr;
        const uint4 *d4 = (const uint4 *)dr;
        const uint4 *g4 = (const uint4 *)gamma;
        uint4 *y4 = (uint4 *)yr;
        uint4 r0{0,0,0,0}, r1{0,0,0,0};
        if (tid < D8) {
            uint4 vx = x4[tid], vd = d4[tid];
            uint16_t hx[8], hd[8], hr[8];
            memcpy(hx, &vx, 16); memcpy(hd, &vd, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                uint16_t bf = ae_f32_to_bf16(ae_bf16_to_f32(hx[k]) + ae_bf16_to_f32(hd[k]));
                float r = ae_bf16_to_f32(bf);
                sum_sq = fmaf(r, r, sum_sq);
                hr[k] = bf;
            }
            memcpy(&r0, hr, 16);
            x4[tid] = r0;
        }
        if (tid + 256u < D8) {
            uint4 vx = x4[tid + 256u], vd = d4[tid + 256u];
            uint16_t hx[8], hd[8], hr[8];
            memcpy(hx, &vx, 16); memcpy(hd, &vd, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                uint16_t bf = ae_f32_to_bf16(ae_bf16_to_f32(hx[k]) + ae_bf16_to_f32(hd[k]));
                float r = ae_bf16_to_f32(bf);
                sum_sq = fmaf(r, r, sum_sq);
                hr[k] = bf;
            }
            memcpy(&r1, hr, 16);
            x4[tid + 256u] = r1;
        }
        sum_sq = ae_warp_sum(sum_sq);
        if ((tid & 31u) == 0u) smem[tid >> 5] = sum_sq;
        __syncthreads();
        float tot = (tid < 8u) ? smem[tid] : 0.0f;
        if (tid < 32u) {
            tot = ae_warp_sum(tot);
            if (tid == 0u) smem[0] = rsqrtf(tot / (float)D + eps);
        }
        __syncthreads();
        float inv = smem[0];

        if (tid < D8) {
            uint4 gw = g4[tid];
            uint16_t hr[8], hg[8], ho[8];
            memcpy(hr, &r0, 16); memcpy(hg, &gw, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) ho[k] = ae_f32_to_bf16(ae_bf16_to_f32(hr[k]) * inv * ae_bf16_to_f32(hg[k]));
            uint4 o4; memcpy(&o4, ho, 16); y4[tid] = o4;
        }
        if (tid + 256u < D8) {
            uint4 gw = g4[tid + 256u];
            uint16_t hr[8], hg[8], ho[8];
            memcpy(hr, &r1, 16); memcpy(hg, &gw, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) ho[k] = ae_f32_to_bf16(ae_bf16_to_f32(hr[k]) * inv * ae_bf16_to_f32(hg[k]));
            uint4 o4; memcpy(&o4, ho, 16); y4[tid + 256u] = o4;
        }
        return;
    }

    for (uint32_t i = tid; i < D; i += 256u) {
        float r = ae_bf16_to_f32(xr[i]) + ae_bf16_to_f32(dr[i]);
        xr[i] = ae_f32_to_bf16(r);
        sum_sq = fmaf(r, r, sum_sq);
    }
    sum_sq = ae_warp_sum(sum_sq);
    if ((tid & 31u) == 0u) smem[tid >> 5] = sum_sq;
    __syncthreads();
    float tot = (tid < 8u) ? smem[tid] : 0.0f;
    if (tid < 32u) {
        tot = ae_warp_sum(tot);
        if (tid == 0u) smem[0] = rsqrtf(tot / (float)D + eps);
    }
    __syncthreads();
    float inv = smem[0];

    for (uint32_t i = tid; i < D; i += 256u) {
        float r = ae_bf16_to_f32(xr[i]);
        yr[i] = ae_f32_to_bf16(r * inv * ae_bf16_to_f32(gamma[i]));
    }
}

/* Exact Qwen3-VL LM block 0..2 DeepStack injection + pre-RMSNorm for block k+1 */
extern "C" __global__ void __launch_bounds__(256)
ae_fused_residual_deepstack_rmsnorm_bf16(
    uint16_t *__restrict__ x,              /* in/out residual [T, D] */
    const uint16_t *__restrict__ delta,    /* MLP out [T, D] */
    const uint16_t *__restrict__ ds_feat,  /* [n_vis, D] */
    const int32_t *__restrict__ vis_slot,  /* [T], -1 or [0, n_vis) */
    const uint16_t *__restrict__ gamma,    /* next block attn norm gamma [D] */
    uint16_t *__restrict__ y,              /* normalized out [T, D] */
    uint32_t T,
    uint32_t D,
    uint32_t n_vis,
    float eps)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float smem[8];

    uint16_t *xr = x + (uint64_t)t * D;
    const uint16_t *dr = delta + (uint64_t)t * D;
    uint16_t *yr = y + (uint64_t)t * D;
    int32_t vs = (vis_slot != nullptr && ds_feat != nullptr) ? vis_slot[t] : -1;
    const uint16_t *dsr = (vs >= 0 && (uint32_t)vs < n_vis) ? (ds_feat + (uint64_t)(uint32_t)vs * D) : nullptr;
    uint32_t tid = threadIdx.x;

    float sum_sq = 0.0f;
    for (uint32_t i = tid; i < D; i += 256u) {
        /* Exact HF two-step BF16 materialization: r1 = rn_bf16(x + mlp), r2 = rn_bf16(r1 + ds) */
        uint16_t r1_bf = ae_f32_to_bf16(ae_bf16_to_f32(xr[i]) + ae_bf16_to_f32(dr[i]));
        uint16_t r2_bf = (dsr != nullptr)
            ? ae_f32_to_bf16(ae_bf16_to_f32(r1_bf) + ae_bf16_to_f32(dsr[i]))
            : r1_bf;
        xr[i] = r2_bf;
        float r2 = ae_bf16_to_f32(r2_bf);
        sum_sq = fmaf(r2, r2, sum_sq);
    }
    sum_sq = ae_warp_sum(sum_sq);
    if ((tid & 31u) == 0u) smem[tid >> 5] = sum_sq;
    __syncthreads();
    float tot = (tid < 8u) ? smem[tid] : 0.0f;
    if (tid < 32u) {
        tot = ae_warp_sum(tot);
        if (tid == 0u) smem[0] = rsqrtf(tot / (float)D + eps);
    }
    __syncthreads();
    float inv = smem[0];

    for (uint32_t i = tid; i < D; i += 256u) {
        float r2 = ae_bf16_to_f32(xr[i]);
        yr[i] = ae_f32_to_bf16(r2 * inv * ae_bf16_to_f32(gamma[i]));
    }
}

/* -------------------------------------------------------------------------
 * 3. Vectorized 128-bit Single-HBM-Read Exact Centered LayerNorm (+ Optional Residual Add)
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_layernorm_bf16(
    const uint16_t *x,
    const uint16_t *delta, /* optional residual add */
    uint16_t *x_res_out,   /* optional residual writeback (may alias x) */
    const uint16_t *__restrict__ gamma,
    const uint16_t *__restrict__ beta,
    uint16_t *y,           /* may alias delta */
    uint32_t T,
    uint32_t D,
    float eps)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float s_sum[8];
    __shared__ float s_var[8];

    const uint16_t *xr = x + (uint64_t)t * D;
    const uint16_t *dr = (delta != nullptr) ? (delta + (uint64_t)t * D) : nullptr;
    uint16_t *xout = (x_res_out != nullptr) ? (x_res_out + (uint64_t)t * D) : nullptr;
    uint16_t *yr = y + (uint64_t)t * D;
    uint32_t tid = threadIdx.x;

    if ((D & 7u) == 0u && D <= 2048u) {
        /* Single-pass register-cached LayerNorm for D <= 2048 (covers D=1024, 1152, 1536, 2048!):
         * 1 uint4 (8 BF16) per thread => ZERO second HBM read! */
        uint32_t D8 = D >> 3;
        const uint4 *x4 = (const uint4 *)xr;
        const uint4 *d4 = (const uint4 *)dr;
        uint4 *xo4 = (uint4 *)xout;
        const uint4 *g4 = (const uint4 *)gamma;
        const uint4 *b4 = (const uint4 *)beta;
        uint4 *y4 = (uint4 *)yr;

        float vals[8];
        float sum = 0.0f;
        if (tid < D8) {
            uint4 vx = x4[tid];
            uint16_t hx[8], hd[8], hr[8];
            memcpy(hx, &vx, 16);
            if (d4 != nullptr) { uint4 vd = d4[tid]; memcpy(hd, &vd, 16); }
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float v = ae_bf16_to_f32(hx[k]) + (d4 != nullptr ? ae_bf16_to_f32(hd[k]) : 0.0f);
                if (xo4 != nullptr) {
                    uint16_t bf = ae_f32_to_bf16(v);
                    hr[k] = bf;
                    v = ae_bf16_to_f32(bf);
                }
                vals[k] = v;
                sum += v;
            }
            if (xo4 != nullptr) { uint4 vo; memcpy(&vo, hr, 16); xo4[tid] = vo; }
        }
        sum = ae_warp_sum(sum);
        if ((tid & 31u) == 0u) s_sum[tid >> 5] = sum;
        __syncthreads();
        float ts = (tid < 8u) ? s_sum[tid] : 0.0f;
        if (tid < 32u) {
            ts = ae_warp_sum(ts);
            if (tid == 0u) s_sum[0] = ts / (float)D;
        }
        __syncthreads();
        float mean = s_sum[0];

        /* Exact two-pass centered variance from register-cached vals[8] (zero extra HBM reads!) */
        float var = 0.0f;
        if (tid < D8) {
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float diff = vals[k] - mean;
                var = fmaf(diff, diff, var);
            }
        }
        var = ae_warp_sum(var);
        if ((tid & 31u) == 0u) s_var[tid >> 5] = var;
        __syncthreads();
        float tv = (tid < 8u) ? s_var[tid] : 0.0f;
        if (tid < 32u) {
            tv = ae_warp_sum(tv);
            if (tid == 0u) s_var[0] = rsqrtf(tv / (float)D + eps);
        }
        __syncthreads();
        float inv = s_var[0];

        if (tid < D8) {
            uint4 vg = g4[tid];
            uint16_t hg[8], hb[8], ho[8];
            memcpy(hg, &vg, 16);
            if (b4 != nullptr) { uint4 vb = b4[tid]; memcpy(hb, &vb, 16); }
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float n = (vals[k] - mean) * inv * ae_bf16_to_f32(hg[k])
                        + (b4 != nullptr ? ae_bf16_to_f32(hb[k]) : 0.0f);
                ho[k] = ae_f32_to_bf16(n);
            }
            uint4 vo; memcpy(&vo, ho, 16); y4[tid] = vo;
        }
        return;
    }

    float sum = 0.0f;
    for (uint32_t i = tid; i < D; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]);
        if (dr != nullptr) v += ae_bf16_to_f32(dr[i]);
        if (xout != nullptr) xout[i] = ae_f32_to_bf16(v);
        sum += v;
    }
    sum = ae_warp_sum(sum);
    if ((tid & 31u) == 0u) s_sum[tid >> 5] = sum;
    __syncthreads();
    float tot_sum = (tid < 8u) ? s_sum[tid] : 0.0f;
    if (tid < 32u) {
        tot_sum = ae_warp_sum(tot_sum);
        if (tid == 0u) s_sum[0] = tot_sum / (float)D;
    }
    __syncthreads();
    float mean = s_sum[0];

    float var = 0.0f;
    for (uint32_t i = tid; i < D; i += 256u) {
        float v = (xout != nullptr)
            ? ae_bf16_to_f32(xout[i])
            : (ae_bf16_to_f32(xr[i]) + (dr != nullptr ? ae_bf16_to_f32(dr[i]) : 0.0f));
        float diff = v - mean;
        var = fmaf(diff, diff, var);
    }
    var = ae_warp_sum(var);
    if ((tid & 31u) == 0u) s_var[tid >> 5] = var;
    __syncthreads();
    float tot_var = (tid < 8u) ? s_var[tid] : 0.0f;
    if (tid < 32u) {
        tot_var = ae_warp_sum(tot_var);
        if (tid == 0u) s_var[0] = rsqrtf(tot_var / (float)D + eps);
    }
    __syncthreads();
    float inv = s_var[0];

    for (uint32_t i = tid; i < D; i += 256u) {
        float v = (xout != nullptr)
            ? ae_bf16_to_f32(xout[i])
            : (ae_bf16_to_f32(xr[i]) + (dr != nullptr ? ae_bf16_to_f32(dr[i]) : 0.0f));
        float n = (v - mean) * inv * ae_bf16_to_f32(gamma[i]);
        if (beta != nullptr) n += ae_bf16_to_f32(beta[i]);
        yr[i] = ae_f32_to_bf16(n);
    }
}

/* -------------------------------------------------------------------------
 * 4. Fused QKV Split + Optional QK-RMSNorm + 1D RoPE or 3D Interleaved MRoPE
 *    Writes contiguous unpacked Q[T, Hq, Dh], K[T, Hkv, Dh], V[T, Hkv, Dh]
 *    ZERO KV-CACHE ALLOCATION OR WRITE!
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_fused_qkv_qknorm_rope_bf16(
    const uint16_t *__restrict__ qkv,      /* [T, (Hq + 2*Hkv) * Dh] */
    const uint16_t *__restrict__ q_norm_w, /* optional [Dh] */
    const uint16_t *__restrict__ k_norm_w, /* optional [Dh] */
    const int32_t *__restrict__ pos_ids,   /* [T] when use_mrope == 0 */
    const int32_t *__restrict__ pos_3d,    /* [T, 3] when use_mrope == 1 */
    const float *__restrict__ cos_tab,     /* [max_ctx, Dh/2] */
    const float *__restrict__ sin_tab,     /* [max_ctx, Dh/2] */
    uint16_t *__restrict__ q_out,          /* [T, Hq, Dh] */
    uint16_t *__restrict__ k_out,          /* [T, Hkv, Dh] */
    uint16_t *__restrict__ v_out,          /* [T, Hkv, Dh] */
    uint32_t T,
    uint32_t Hq,
    uint32_t Hkv,
    uint32_t Dh,
    uint32_t use_rope,
    uint32_t use_mrope,
    uint32_t mrope_h,                      /* 20 */
    uint32_t mrope_w,                      /* 20 */
    float eps)
{
    /* One warp per head per token! Grid: x = T, y = (Hq + 2*Hkv + 7) / 8 (8 warps = 256 threads) */
    uint32_t t = blockIdx.x;
    if (t >= T) return;

    uint32_t warp_id = threadIdx.x >> 5;
    uint32_t lane = threadIdx.x & 31u;
    uint32_t total_heads = Hq + 2u * Hkv;
    uint32_t h_global = blockIdx.y * 8u + warp_id;
    if (h_global >= total_heads) return;

    uint32_t qkv_stride = total_heads * Dh;
    const uint16_t *src = qkv + (uint64_t)t * qkv_stride + (uint64_t)h_global * Dh;

    /* V heads: pure vectorized copy */
    if (h_global >= Hq + Hkv) {
        uint32_t hv = h_global - (Hq + Hkv);
        uint16_t *dst = v_out + ((uint64_t)t * Hkv + hv) * Dh;
        for (uint32_t d = lane; d < Dh; d += 32u) dst[d] = src[d];
        return;
    }

    bool is_q = (h_global < Hq);
    uint32_t h_local = is_q ? h_global : (h_global - Hq);
    const uint16_t *nw = is_q ? q_norm_w : k_norm_w;
    uint16_t *dst = is_q
        ? (q_out + ((uint64_t)t * Hq + h_local) * Dh)
        : (k_out + ((uint64_t)t * Hkv + h_local) * Dh);

    uint32_t half = Dh >> 1;

    /* Compute per-head RMSNorm inverse factor if nw != nullptr */
    float inv_rms = 1.0f;
    if (nw != nullptr) {
        float ssq = 0.0f;
        for (uint32_t d = lane; d < Dh; d += 32u) {
            float v = ae_bf16_to_f32(src[d]);
            ssq = fmaf(v, v, ssq);
        }
        ssq = ae_warp_sum(ssq);
        inv_rms = rsqrtf(ssq / (float)Dh + eps);
    }

    if (!use_rope) {
        for (uint32_t d = lane; d < Dh; d += 32u) {
            float v = ae_bf16_to_f32(src[d]);
            if (nw != nullptr) v = v * inv_rms * ae_bf16_to_f32(nw[d]);
            dst[d] = ae_f32_to_bf16(v);
        }
        return;
    }

    int32_t p_t = 0, p_h = 0, p_w = 0;
    if (use_mrope) {
        p_t = pos_3d[t * 3u + 0u];
        p_h = pos_3d[t * 3u + 1u];
        p_w = pos_3d[t * 3u + 2u];
    } else {
        p_t = pos_ids[t];
    }

    uint32_t interleave_lim = 3u * (mrope_h < mrope_w ? mrope_h : mrope_w);
    for (uint32_t d = lane; d < half; d += 32u) {
        float x0 = ae_bf16_to_f32(src[d]);
        float x1 = ae_bf16_to_f32(src[d + half]);
        if (nw != nullptr) {
            x0 = x0 * inv_rms * ae_bf16_to_f32(nw[d]);
            x1 = x1 * inv_rms * ae_bf16_to_f32(nw[d + half]);
        }
        int32_t pos = p_t;
        if (use_mrope && d < interleave_lim) {
            uint32_t rem = d % 3u;
            pos = (rem == 0u) ? p_t : ((rem == 1u) ? p_h : p_w);
        }
        float c = cos_tab[(uint64_t)(uint32_t)pos * half + d];
        float s = sin_tab[(uint64_t)(uint32_t)pos * half + d];
        float y0 = fmaf(x0, c, -x1 * s);
        float y1 = fmaf(x0, s,  x1 * c);
        dst[d] = ae_f32_to_bf16(y0);
        dst[d + half] = ae_f32_to_bf16(y1);
    }
}

/* -------------------------------------------------------------------------
 * 4b. In-Place Zero-V-Copy Fused QK-RMSNorm + 1D RoPE / 3D Interleaved MRoPE
 *     Mutates ONLY Q and K heads directly inside packed d_qkv[T, (Hq+2*Hkv)*Dh].
 *     V heads are NEVER read or written (0 bytes V copy traffic, 0 d_q/d_k/d_v HBM!).
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_qknorm_rope_inplace_bf16(
    uint16_t *__restrict__ qkv,            /* [T, (Hq + 2*Hkv) * Dh] in/out */
    const uint16_t *__restrict__ q_norm_w, /* optional [Dh] */
    const uint16_t *__restrict__ k_norm_w, /* optional [Dh] */
    const int32_t *__restrict__ pos_ids,   /* [T] when use_mrope == 0 */
    const int32_t *__restrict__ pos_3d,    /* [T, 3] when use_mrope == 1 */
    const float *__restrict__ cos_tab,     /* [max_ctx, Dh/2] */
    const float *__restrict__ sin_tab,     /* [max_ctx, Dh/2] */
    uint32_t T,
    uint32_t Hq,
    uint32_t Hkv,
    uint32_t Dh,
    uint32_t use_mrope,
    uint32_t mrope_h,
    uint32_t mrope_w,
    float eps)
{
    /* 1 warp per Q/K head, 8 warps per CTA; Grid: x = T, y = (Hq + Hkv + 7) / 8 */
    uint32_t t = blockIdx.x;
    if (t >= T) return;

    uint32_t warp_id = threadIdx.x >> 5;
    uint32_t lane = threadIdx.x & 31u;
    uint32_t h_qk = blockIdx.y * 8u + warp_id;
    if (h_qk >= Hq + Hkv) return;

    uint32_t qkv_stride = (Hq + 2u * Hkv) * Dh;
    uint16_t *hr = qkv + (uint64_t)t * qkv_stride + (uint64_t)h_qk * Dh;
    const uint16_t *nw = (h_qk < Hq) ? q_norm_w : k_norm_w;
    uint32_t half = Dh >> 1; /* 32 or 64 */

    /* Load x0 (first half) & x1 (second half) into registers ONCE (Dh=128 => 2 pairs per lane!) */
    float x0_0 = 0.0f, x1_0 = 0.0f, x0_1 = 0.0f, x1_1 = 0.0f;
    float ssq = 0.0f;
    if (lane < half) {
        x0_0 = ae_bf16_to_f32(hr[lane]);
        x1_0 = ae_bf16_to_f32(hr[lane + half]);
        ssq = fmaf(x0_0, x0_0, fmaf(x1_0, x1_0, ssq));
    }
    if (lane + 32u < half) {
        x0_1 = ae_bf16_to_f32(hr[lane + 32u]);
        x1_1 = ae_bf16_to_f32(hr[lane + 32u + half]);
        ssq = fmaf(x0_1, x0_1, fmaf(x1_1, x1_1, ssq));
    }

    float inv_rms = 1.0f;
    if (nw != nullptr) {
        ssq = ae_warp_sum(ssq);
        inv_rms = rsqrtf(ssq / (float)Dh + eps);
    }

    int32_t p_t = use_mrope ? pos_3d[t * 3u + 0u] : pos_ids[t];
    int32_t p_h = use_mrope ? pos_3d[t * 3u + 1u] : p_t;
    int32_t p_w = use_mrope ? pos_3d[t * 3u + 2u] : p_t;
    uint32_t interleave_lim = 3u * (mrope_h < mrope_w ? mrope_h : mrope_w);

    if (lane < half) {
        if (nw != nullptr) {
            x0_0 *= inv_rms * ae_bf16_to_f32(nw[lane]);
            x1_0 *= inv_rms * ae_bf16_to_f32(nw[lane + half]);
        }
        int32_t pos = p_t;
        if (use_mrope && lane < interleave_lim) {
            uint32_t rem = lane % 3u;
            pos = (rem == 0u) ? p_t : ((rem == 1u) ? p_h : p_w);
        }
        float c = cos_tab[(uint64_t)(uint32_t)pos * half + lane];
        float s = sin_tab[(uint64_t)(uint32_t)pos * half + lane];
        hr[lane]        = ae_f32_to_bf16(fmaf(x0_0, c, -x1_0 * s));
        hr[lane + half] = ae_f32_to_bf16(fmaf(x0_0, s,  x1_0 * c));
    }
    if (lane + 32u < half) {
        uint32_t d = lane + 32u;
        if (nw != nullptr) {
            x0_1 *= inv_rms * ae_bf16_to_f32(nw[d]);
            x1_1 *= inv_rms * ae_bf16_to_f32(nw[d + half]);
        }
        int32_t pos = p_t;
        if (use_mrope && d < interleave_lim) {
            uint32_t rem = d % 3u;
            pos = (rem == 0u) ? p_t : ((rem == 1u) ? p_h : p_w);
        }
        float c = cos_tab[(uint64_t)(uint32_t)pos * half + d];
        float s = sin_tab[(uint64_t)(uint32_t)pos * half + d];
        hr[d]        = ae_f32_to_bf16(fmaf(x0_1, c, -x1_1 * s));
        hr[d + half] = ae_f32_to_bf16(fmaf(x0_1, s,  x1_1 * c));
    }
}

/* -------------------------------------------------------------------------
 * 5. Vectorized 128-bit Fused Activations: SwiGLU, GELU, Residual Add
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_fused_swiglu_bf16(
    const uint16_t *__restrict__ gate_up, /* [T, 2 * FFN] */
    uint16_t *__restrict__ out,           /* [T, FFN] */
    uint32_t T,
    uint32_t FFN)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    const uint16_t *g = gate_up + (uint64_t)t * (2u * FFN);
    const uint16_t *u = g + FFN;
    uint16_t *o = out + (uint64_t)t * FFN;
    if ((FFN & 7u) == 0u) {
        uint32_t n8 = FFN >> 3;
        const uint4 *g4 = (const uint4 *)g;
        const uint4 *u4 = (const uint4 *)u;
        uint4 *o4 = (uint4 *)o;
        for (uint32_t i = threadIdx.x; i < n8; i += 256u) {
            uint4 vg = g4[i], vu = u4[i];
            uint16_t hg[8], hu[8], ho[8];
            memcpy(hg, &vg, 16); memcpy(hu, &vu, 16);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float gv = ae_bf16_to_f32(hg[k]);
                float silu = gv / (1.0f + __expf(-gv));
                ho[k] = ae_f32_to_bf16(silu * ae_bf16_to_f32(hu[k]));
            }
            uint4 vo; memcpy(&vo, ho, 16); o4[i] = vo;
        }
        return;
    }
    for (uint32_t i = threadIdx.x; i < FFN; i += 256u) {
        float gv = ae_bf16_to_f32(g[i]);
        float uv = ae_bf16_to_f32(u[i]);
        float silu = gv / (1.0f + __expf(-gv));
        o[i] = ae_f32_to_bf16(silu * uv);
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_fused_gelu_bf16(
    const uint16_t *in,
    const uint16_t *__restrict__ bias, /* optional [N] */
    uint16_t *out,                     /* may alias in */
    uint32_t T,
    uint32_t N,
    uint32_t tanh_approx)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    const uint16_t *ir = in + (uint64_t)t * N;
    uint16_t *orow = out + (uint64_t)t * N;
    if ((N & 7u) == 0u) {
        uint32_t n8 = N >> 3;
        const uint4 *i4 = (const uint4 *)ir;
        const uint4 *b4 = (const uint4 *)bias;
        uint4 *o4 = (uint4 *)orow;
        for (uint32_t i = threadIdx.x; i < n8; i += 256u) {
            uint4 vi = i4[i];
            uint16_t hi[8], hb[8], ho[8];
            memcpy(hi, &vi, 16);
            if (b4 != nullptr) { uint4 vb = b4[i]; memcpy(hb, &vb, 16); }
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float x = ae_bf16_to_f32(hi[k]) + (b4 != nullptr ? ae_bf16_to_f32(hb[k]) : 0.0f);
                float y;
                if (tanh_approx) {
                    float c = 0.7978845608028654f * (x + 0.044715f * x * x * x);
                    y = 0.5f * x * (1.0f + tanhf(c));
                } else {
                    y = 0.5f * x * (1.0f + erff(x * 0.7071067811865475f));
                }
                ho[k] = ae_f32_to_bf16(y);
            }
            uint4 vo; memcpy(&vo, ho, 16); o4[i] = vo;
        }
        return;
    }
    for (uint32_t i = threadIdx.x; i < N; i += 256u) {
        float x = ae_bf16_to_f32(ir[i]);
        if (bias != nullptr) x += ae_bf16_to_f32(bias[i]);
        float y;
        if (tanh_approx) {
            float c = 0.7978845608028654f * (x + 0.044715f * x * x * x);
            y = 0.5f * x * (1.0f + tanhf(c));
        } else {
            y = 0.5f * x * (1.0f + erff(x * 0.7071067811865475f));
        }
        orow[i] = ae_f32_to_bf16(y);
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_residual_add_bf16(
    uint16_t *__restrict__ x,
    const uint16_t *__restrict__ delta,
    const uint16_t *__restrict__ bias, /* optional [D] */
    uint32_t T,
    uint32_t D)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    uint16_t *xr = x + (uint64_t)t * D;
    const uint16_t *dr = delta + (uint64_t)t * D;
    if ((D & 7u) == 0u) {
        uint32_t n8 = D >> 3;
        uint4 *x4 = (uint4 *)xr;
        const uint4 *d4 = (const uint4 *)dr;
        const uint4 *b4 = (const uint4 *)bias;
        for (uint32_t i = threadIdx.x; i < n8; i += 256u) {
            uint4 vx = x4[i], vd = d4[i];
            uint16_t hx[8], hd[8], hb[8], ho[8];
            memcpy(hx, &vx, 16); memcpy(hd, &vd, 16);
            if (b4 != nullptr) { uint4 vb = b4[i]; memcpy(hb, &vb, 16); }
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float v = ae_bf16_to_f32(hx[k]) + ae_bf16_to_f32(hd[k])
                        + (b4 != nullptr ? ae_bf16_to_f32(hb[k]) : 0.0f);
                ho[k] = ae_f32_to_bf16(v);
            }
            uint4 vo; memcpy(&vo, ho, 16); x4[i] = vo;
        }
        return;
    }
    for (uint32_t i = threadIdx.x; i < D; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]) + ae_bf16_to_f32(dr[i]);
        if (bias != nullptr) v += ae_bf16_to_f32(bias[i]);
        xr[i] = ae_f32_to_bf16(v);
    }
}

/* -------------------------------------------------------------------------
 * 6. W8A8 SmoothQuant INT8 Quantization & Fused Dequant Epilogue Kernels
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_rmsnorm_quant_i8(
    uint16_t *__restrict__ x,             /* in/out residual [T, D] */
    const uint16_t *__restrict__ delta,   /* optional [T, D] */
    const uint16_t *__restrict__ gamma,   /* [D] (already folded with 1/s) */
    int8_t *__restrict__ x_q,             /* [T, D] */
    float *__restrict__ x_scale,          /* [T] */
    uint32_t T,
    uint32_t D,
    float eps)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float s_buf[8];
    __shared__ float s_inv_rms;
    __shared__ float s_inv_sc;

    uint16_t *xr = x + (uint64_t)t * D;
    const uint16_t *dr = (delta != nullptr) ? (delta + (uint64_t)t * D) : nullptr;
    int8_t *qr = x_q + (uint64_t)t * D;
    uint32_t tid = threadIdx.x;

    float sum_sq = 0.0f;
    for (uint32_t i = tid; i < D; i += 256u) {
        float r = ae_bf16_to_f32(xr[i]);
        if (dr != nullptr) {
            uint16_t bf = ae_f32_to_bf16(r + ae_bf16_to_f32(dr[i]));
            xr[i] = bf;
            r = ae_bf16_to_f32(bf);
        }
        sum_sq = fmaf(r, r, sum_sq);
    }
    sum_sq = ae_warp_sum(sum_sq);
    if ((tid & 31u) == 0u) s_buf[tid >> 5] = sum_sq;
    __syncthreads();
    float tot = (tid < 8u) ? s_buf[tid] : 0.0f;
    if (tid < 32u) {
        tot = ae_warp_sum(tot);
        if (tid == 0u) s_inv_rms = rsqrtf(tot / (float)D + eps);
    }
    __syncthreads();
    float inv_rms = s_inv_rms;

    float amax = 0.0f;
    for (uint32_t i = tid; i < D; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]) * inv_rms * ae_bf16_to_f32(gamma[i]);
        amax = fmaxf(amax, fabsf(v));
    }
    amax = ae_warp_max(amax);
    if ((tid & 31u) == 0u) s_buf[tid >> 5] = amax;
    __syncthreads();
    float gmax = (tid < 8u) ? s_buf[tid] : 0.0f;
    if (tid < 32u) {
        gmax = ae_warp_max(gmax);
        if (tid == 0u) {
            float sc = (gmax > 0.0f) ? (gmax / 127.0f) : 1.0f;
            x_scale[t] = sc;
            s_inv_sc = (gmax > 0.0f) ? (127.0f / gmax) : 0.0f;
        }
    }
    __syncthreads();
    float inv_sc = s_inv_sc;

    for (uint32_t i = tid; i < D; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]) * inv_rms * ae_bf16_to_f32(gamma[i]);
        int32_t q = __float2int_rn(v * inv_sc);
        if (q > 127) q = 127;
        if (q < -127) q = -127;
        qr[i] = (int8_t)q;
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_quant_token_i8(
    const uint16_t *__restrict__ x,      /* [T, K] */
    const float *__restrict__ inv_s,     /* optional [K] */
    int8_t *__restrict__ x_q,            /* [T, K] */
    float *__restrict__ x_scale,         /* [T] */
    uint32_t T,
    uint32_t K)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float s_max[8];
    const uint16_t *xr = x + (uint64_t)t * K;
    int8_t *qr = x_q + (uint64_t)t * K;
    uint32_t tid = threadIdx.x;

    float amax = 0.0f;
    for (uint32_t i = tid; i < K; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]);
        if (inv_s != nullptr) v *= inv_s[i];
        amax = fmaxf(amax, fabsf(v));
    }
    amax = ae_warp_max(amax);
    if ((tid & 31u) == 0u) s_max[tid >> 5] = amax;
    __syncthreads();
    float gmax = (tid < 8u) ? s_max[tid] : 0.0f;
    if (tid < 32u) {
        gmax = ae_warp_max(gmax);
        if (tid == 0u) {
            x_scale[t] = (gmax > 0.0f) ? (gmax / 127.0f) : 1.0f;
            s_max[0] = (gmax > 0.0f) ? (127.0f / gmax) : 0.0f;
        }
    }
    __syncthreads();
    float inv_sc = s_max[0];
    for (uint32_t i = tid; i < K; i += 256u) {
        float v = ae_bf16_to_f32(xr[i]);
        if (inv_s != nullptr) v *= inv_s[i];
        int32_t q = __float2int_rn(v * inv_sc);
        if (q > 127) q = 127;
        if (q < -127) q = -127;
        qr[i] = (int8_t)q;
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_fused_swiglu_quant_i8(
    const uint16_t *__restrict__ gate_up, /* [T, 2 * FFN] */
    const float *__restrict__ inv_s,      /* optional [FFN] */
    int8_t *__restrict__ x_q,             /* [T, FFN] */
    float *__restrict__ x_scale,          /* [T] */
    uint32_t T,
    uint32_t FFN)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    __shared__ float s_max[8];
    const uint16_t *g = gate_up + (uint64_t)t * (2u * FFN);
    const uint16_t *u = g + FFN;
    int8_t *qr = x_q + (uint64_t)t * FFN;
    uint32_t tid = threadIdx.x;

    float amax = 0.0f;
    for (uint32_t i = tid; i < FFN; i += 256u) {
        float gv = ae_bf16_to_f32(g[i]);
        float v = (gv / (1.0f + expf(-gv))) * ae_bf16_to_f32(u[i]);
        if (inv_s != nullptr) v *= inv_s[i];
        amax = fmaxf(amax, fabsf(v));
    }
    amax = ae_warp_max(amax);
    if ((tid & 31u) == 0u) s_max[tid >> 5] = amax;
    __syncthreads();
    float gmax = (tid < 8u) ? s_max[tid] : 0.0f;
    if (tid < 32u) {
        gmax = ae_warp_max(gmax);
        if (tid == 0u) {
            x_scale[t] = (gmax > 0.0f) ? (gmax / 127.0f) : 1.0f;
            s_max[0] = (gmax > 0.0f) ? (127.0f / gmax) : 0.0f;
        }
    }
    __syncthreads();
    float inv_sc = s_max[0];
    for (uint32_t i = tid; i < FFN; i += 256u) {
        float gv = ae_bf16_to_f32(g[i]);
        float v = (gv / (1.0f + expf(-gv))) * ae_bf16_to_f32(u[i]);
        if (inv_s != nullptr) v *= inv_s[i];
        int32_t q = __float2int_rn(v * inv_sc);
        if (q > 127) q = 127;
        if (q < -127) q = -127;
        qr[i] = (int8_t)q;
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_w8a8_dequant_i32_bf16(
    const int32_t *__restrict__ acc,      /* [T, N] */
    const float *__restrict__ x_scale,    /* [T] */
    const float *__restrict__ w_scale,    /* [N] */
    const uint16_t *__restrict__ bias,    /* optional [N] */
    const uint16_t *__restrict__ residual,/* optional [T, N] */
    uint16_t *__restrict__ out,           /* [T, N] */
    uint32_t T,
    uint32_t N)
{
    uint32_t t = blockIdx.x;
    if (t >= T) return;
    float xs = x_scale[t];
    const int32_t *ar = acc + (uint64_t)t * N;
    const uint16_t *rr = (residual != nullptr) ? (residual + (uint64_t)t * N) : nullptr;
    uint16_t *orow = out + (uint64_t)t * N;
    for (uint32_t i = threadIdx.x; i < N; i += 256u) {
        float v = (float)ar[i] * xs * w_scale[i];
        if (bias != nullptr) v += ae_bf16_to_f32(bias[i]);
        if (rr != nullptr) v += ae_bf16_to_f32(rr[i]);
        orow[i] = ae_f32_to_bf16(v);
    }
}

/* -------------------------------------------------------------------------
 * 7. Segment-Aware Split-T Ragged Pooling + Matryoshka Slice + L2 Norm
 * ------------------------------------------------------------------------- */
struct AePoolChunk {
    uint32_t seq_idx;
    uint32_t tok_start;
    uint32_t tok_end;
};

extern "C" __global__ void __launch_bounds__(256)
ae_pool_sched(
    const int32_t *__restrict__ cu_seqlens, /* [B_max + 1] */
    const uint32_t *__restrict__ d_num_seqs,
    AePoolChunk *__restrict__ chunks,       /* [max_chunks] */
    uint32_t *__restrict__ seq_chunk_off,   /* [B_max + 1] */
    uint32_t *__restrict__ d_num_chunks,
    uint32_t max_chunks)
{
    if (threadIdx.x != 0u || blockIdx.x != 0u) return;
    uint32_t B = *d_num_seqs;
    uint32_t out_n = 0u;
    for (uint32_t b = 0u; b < B; ++b) {
        seq_chunk_off[b] = out_n;
        uint32_t s0 = (uint32_t)cu_seqlens[b];
        uint32_t s1 = (uint32_t)cu_seqlens[b + 1u];
        for (uint32_t pos = s0; pos < s1 && out_n < max_chunks; pos += 512u) {
            uint32_t e = pos + 512u;
            if (e > s1) e = s1;
            chunks[out_n].seq_idx = b;
            chunks[out_n].tok_start = pos;
            chunks[out_n].tok_end = e;
            out_n++;
        }
    }
    seq_chunk_off[B] = out_n;
    *d_num_chunks = out_n;
}

extern "C" __global__ void __launch_bounds__(256)
ae_pool_part_mean_f32(
    const uint16_t *__restrict__ hidden, /* [T, D] */
    const AePoolChunk *__restrict__ chunks,
    const uint32_t *__restrict__ d_num_chunks,
    float *__restrict__ partials,        /* [max_chunks, D] */
    uint32_t D)
{
    uint32_t c = blockIdx.x;
    if (c >= *d_num_chunks) return;
    AePoolChunk ch = chunks[c];
    float *dst = partials + (uint64_t)c * D;
    for (uint32_t d = threadIdx.x; d < D; d += 256u) {
        float acc = 0.0f;
        for (uint32_t t = ch.tok_start; t < ch.tok_end; ++t) {
            acc += ae_bf16_to_f32(hidden[(uint64_t)t * D + d]);
        }
        dst[d] = acc;
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_pool_finalize_l2(
    const uint16_t *__restrict__ hidden,     /* [T, D] (for LAST/CLS) */
    const float *__restrict__ partials,      /* [max_chunks, D] (for MEAN) */
    const uint32_t *__restrict__ seq_chunk_off,
    const int32_t *__restrict__ cu_seqlens,  /* [B_max + 1] */
    const int32_t *__restrict__ out_dims,    /* [B_max] */
    const uint32_t *__restrict__ d_num_seqs,
    float *__restrict__ out_embeds,          /* [B_max, out_dim_stride] */
    uint8_t *__restrict__ item_status,       /* [B_max] */
    uint32_t D,
    uint32_t out_dim_stride,
    uint32_t pool_mode,                      /* 0=LAST, 1=MEAN, 2=CLS */
    uint32_t l2_normalize)
{
    uint32_t b = blockIdx.x;
    if (b >= *d_num_seqs) return;

    __shared__ float s_norm[8];
    __shared__ float s_max_abs;
    __shared__ float s_scale_norm;
    __shared__ uint32_t s_bad;

    uint32_t tid = threadIdx.x;
    if (tid == 0u) s_bad = 0u;
    __syncthreads();

    uint32_t s0 = (uint32_t)cu_seqlens[b];
    uint32_t s1 = (uint32_t)cu_seqlens[b + 1u];
    uint32_t seq_len = s1 - s0;
    uint32_t dim = (uint32_t)out_dims[b];
    if (dim > D) dim = D;
    if (dim > out_dim_stride) dim = out_dim_stride;
    float *dst = out_embeds + (uint64_t)b * out_dim_stride;

    float amax = 0.0f;
    uint32_t local_bad = 0u;

    if (pool_mode == AE_POOL_MEAN) {
        uint32_t c0 = seq_chunk_off[b];
        uint32_t c1 = seq_chunk_off[b + 1u];
        float inv_len = 1.0f / (float)seq_len;
        for (uint32_t d = tid; d < dim; d += 256u) {
            float acc = 0.0f;
            for (uint32_t c = c0; c < c1; ++c) {
                acc += partials[(uint64_t)c * D + d];
            }
            float v = acc * inv_len;
            if (!isfinite(v)) local_bad = 1u;
            dst[d] = v;
            amax = fmaxf(amax, fabsf(v));
        }
    } else {
        uint32_t row = (pool_mode == AE_POOL_CLS) ? s0 : (s1 - 1u);
        const uint16_t *src = hidden + (uint64_t)row * D;
        for (uint32_t d = tid; d < dim; d += 256u) {
            float v = ae_bf16_to_f32(src[d]);
            if (!isfinite(v)) local_bad = 1u;
            dst[d] = v;
            amax = fmaxf(amax, fabsf(v));
        }
    }
    /* Zero trailing suffix [dim..out_dim_stride) unconditionally so stale lease data never leaks! */
    for (uint32_t d = dim + tid; d < out_dim_stride; d += 256u) dst[d] = 0.0f;

    if (local_bad) atomicOr(&s_bad, 1u);
    amax = ae_warp_max(amax);
    if ((tid & 31u) == 0u) s_norm[tid >> 5] = amax;
    __syncthreads();
    float gmax = (tid < 8u) ? s_norm[tid] : 0.0f;
    if (tid < 32u) {
        gmax = ae_warp_max(gmax);
        if (tid == 0u) s_max_abs = gmax;
    }
    __syncthreads();

    if (s_bad != 0u) {
        for (uint32_t d = tid; d < dim; d += 256u) dst[d] = 0.0f;
        if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_ERR_NONFINITE;
        return;
    }

    if (!l2_normalize) {
        if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_OK;
        return;
    }

    float max_a = s_max_abs;
    if (max_a <= 0.0f) {
        for (uint32_t d = tid; d < dim; d += 256u) dst[d] = 0.0f;
        if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_WARN_ZERO_NORM;
        return;
    }

    /* Subnormal-safe & overflow-safe scaled L2 norm: divide by max_a directly (never 1.0f / max_a)! */
    float sum_sq = 0.0f;
    for (uint32_t d = tid; d < dim; d += 256u) {
        float sv = dst[d] / max_a;
        sum_sq = fmaf(sv, sv, sum_sq);
    }
    sum_sq = ae_warp_sum(sum_sq);
    if ((tid & 31u) == 0u) s_norm[tid >> 5] = sum_sq;
    __syncthreads();
    float tot_sq = (tid < 8u) ? s_norm[tid] : 0.0f;
    if (tid < 32u) {
        tot_sq = ae_warp_sum(tot_sq);
        if (tid == 0u) s_scale_norm = rsqrtf(tot_sq);
    }
    __syncthreads();
    float inv_scaled = s_scale_norm;
    for (uint32_t d = tid; d < dim; d += 256u) dst[d] = (dst[d] / max_a) * inv_scaled;
    if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_OK;
}

#endif /* AE_KERNELS_CUH */
