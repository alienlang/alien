#ifndef AE_VIT_KERNELS_CUH
#define AE_VIT_KERNELS_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <float.h>
#include <math.h>
#include <stdint.h>

#include "ae_kernels.cuh"

/* -------------------------------------------------------------------------
 * 1. GPU RGB u8 -> Normalized BF16 Patchify
 *    - Qwen3-VL mode: patch=16, tpatch=2, merge=2, [C, 2, 16, 16] in 2x2 merge order
 *    - SigLIP2 mode:  patch=14, tpatch=1, merge=1, [3, 14, 14] in raster 27x27 order
 *                     (top-left 378x378 of 384x384, matching Conv2d(k=14,s=14,p=0))
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_vit_patchify_qwen3vl_bf16(
    const uint8_t *__restrict__ rgb_u8,   /* [B_img, H, W, 3] */
    uint16_t *__restrict__ patches_out,   /* [B_img * gh * gw, 1536] */
    uint32_t B_img,
    uint32_t H,
    uint32_t W,
    float mean0, float mean1, float mean2,
    float inv_std0, float inv_std1, float inv_std2)
{
    uint32_t gh = H / 16u;
    uint32_t gw = W / 16u;
    uint32_t n_patches = gh * gw;
    uint32_t p_global = blockIdx.x;
    if (p_global >= B_img * n_patches) return;

    uint32_t b = p_global / n_patches;
    uint32_t p_idx = p_global % n_patches;

    /* 2x2 spatial merge block order: (mr, mc, sub_r, sub_c) */
    uint32_t mgw = gw / 2u;
    uint32_t m_idx = p_idx >> 2;
    uint32_t sub = p_idx & 3u;
    uint32_t mr = m_idx / mgw;
    uint32_t mc = m_idx % mgw;
    uint32_t pr = mr * 2u + (sub >> 1);
    uint32_t pc = mc * 2u + (sub & 1u);

    uint32_t y0 = pr * 16u;
    uint32_t x0 = pc * 16u;
    const uint8_t *img = rgb_u8 + (uint64_t)b * H * W * 3u;
    uint16_t *dst = patches_out + (uint64_t)p_global * 1536u;

    /* 256 threads = exact 16x16 spatial pixels per patch! */
    uint32_t tid = threadIdx.x;
    uint32_t py = tid >> 4;
    uint32_t px = tid & 15u;
    uint64_t pix_off = ((uint64_t)(y0 + py) * W + (x0 + px)) * 3u;

    float r = ((float)img[pix_off + 0u] * (1.0f / 255.0f) - mean0) * inv_std0;
    float g = ((float)img[pix_off + 1u] * (1.0f / 255.0f) - mean1) * inv_std1;
    float bl = ((float)img[pix_off + 2u] * (1.0f / 255.0f) - mean2) * inv_std2;

    uint16_t br = ae_f32_to_bf16(r);
    uint16_t bg = ae_f32_to_bf16(g);
    uint16_t bb = ae_f32_to_bf16(bl);

    dst[0u * 512u + 0u * 256u + tid] = br;
    dst[0u * 512u + 1u * 256u + tid] = br;
    dst[1u * 512u + 0u * 256u + tid] = bg;
    dst[1u * 512u + 1u * 256u + tid] = bg;
    dst[2u * 512u + 0u * 256u + tid] = bb;
    dst[2u * 512u + 1u * 256u + tid] = bb;
}

/* Fill uniform per-image cu_seqlens[0..B_img] + d_num_imgs on GPU (zero host stack copy!) */
extern "C" __global__ void __launch_bounds__(256)
ae_vit_fill_uniform_cu(
    int32_t *__restrict__ cu_out,
    uint32_t *__restrict__ num_out,
    uint32_t B_img,
    uint32_t N_per)
{
    uint32_t tid = threadIdx.x;
    for (uint32_t i = tid; i <= B_img; i += 256u) {
        cu_out[i] = (int32_t)(i * N_per);
    }
    if (tid == 0u) *num_out = B_img;
}

extern "C" __global__ void __launch_bounds__(256)
ae_vit_patchify_siglip2_bf16(
    const uint8_t *__restrict__ rgb_u8,   /* [B_real, 384, 384, 3] */
    const uint32_t *__restrict__ d_num_seqs,
    uint16_t *__restrict__ patches_out,   /* [B_bucket * 729, 588] */
    uint32_t B_bucket,
    uint32_t H,                           /* 384 */
    uint32_t W)                           /* 384 */
{
    uint32_t p_global = blockIdx.x;
    uint32_t gh = H / 14u; /* 27 */
    uint32_t gw = W / 14u; /* 27 */
    uint32_t per_img = gh * gw; /* 729 */
    if (p_global >= B_bucket * per_img) return;

    uint32_t b = p_global / per_img;
    uint32_t B_real = *d_num_seqs;
    uint16_t *dst = patches_out + (uint64_t)p_global * 588u;
    uint32_t tid = threadIdx.x;
    if (b >= B_real) {
        /* Dummy bucket image: zero patches safely without reading past B_real RGB bytes! */
        if (tid < 196u) {
            dst[0u * 196u + tid] = 0u;
            dst[1u * 196u + tid] = 0u;
            dst[2u * 196u + tid] = 0u;
        }
        return;
    }

    uint32_t p = p_global % per_img;
    uint32_t pr = p / gw;
    uint32_t pc = p % gw;
    uint32_t y0 = pr * 14u;
    uint32_t x0 = pc * 14u;
    const uint8_t *img = rgb_u8 + (uint64_t)b * H * W * 3u;

    if (tid < 196u) {
        uint32_t py = tid / 14u;
        uint32_t px = tid % 14u;
        uint64_t off = ((uint64_t)(y0 + py) * W + (x0 + px)) * 3u;
        float r = (float)img[off + 0u] * (2.0f / 255.0f) - 1.0f;
        float g = (float)img[off + 1u] * (2.0f / 255.0f) - 1.0f;
        float bl = (float)img[off + 2u] * (2.0f / 255.0f) - 1.0f;
        dst[0u * 196u + tid] = ae_f32_to_bf16(r);
        dst[1u * 196u + tid] = ae_f32_to_bf16(g);
        dst[2u * 196u + tid] = ae_f32_to_bf16(bl);
    }
}

/* -------------------------------------------------------------------------
 * 2. 2D Positional Embedding Addition
 *    - Bilinear interpolation on 48x48 grid (Qwen3-VL, 2x2 merge order)
 *    - Fixed 27x27 table + patch bias (SigLIP2)
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_vit_add_pos_qwen3vl_bf16(
    uint16_t *__restrict__ x,              /* [B_img * gh * gw, D] */
    const uint16_t *__restrict__ bias,     /* optional [D] */
    const uint16_t *__restrict__ pos_tab,  /* [grid_side * grid_side, D] */
    uint32_t B_img,
    uint32_t gh,
    uint32_t gw,
    uint32_t grid_side,                    /* 48 */
    uint32_t D)
{
    uint32_t per_img = gh * gw;
    uint32_t p_global = blockIdx.x;
    if (p_global >= B_img * per_img) return;
    uint32_t p_idx = p_global % per_img;

    uint32_t mgw = gw / 2u;
    uint32_t m_idx = p_idx >> 2;
    uint32_t sub = p_idx & 3u;
    uint32_t pr = (m_idx / mgw) * 2u + (sub >> 1);
    uint32_t pc = (m_idx % mgw) * 2u + (sub & 1u);

    float fy = (gh > 1u) ? ((float)pr * (float)(grid_side - 1u) / (float)(gh - 1u)) : 0.0f;
    float fx = (gw > 1u) ? ((float)pc * (float)(grid_side - 1u) / (float)(gw - 1u)) : 0.0f;
    uint32_t y0 = (uint32_t)fy;
    uint32_t x0 = (uint32_t)fx;
    uint32_t y1 = (y0 + 1u < grid_side) ? (y0 + 1u) : (grid_side - 1u);
    uint32_t x1 = (x0 + 1u < grid_side) ? (x0 + 1u) : (grid_side - 1u);
    float dy = fy - (float)y0;
    float dx = fx - (float)x0;
    float w00 = (1.0f - dy) * (1.0f - dx);
    float w01 = (1.0f - dy) * dx;
    float w10 = dy * (1.0f - dx);
    float w11 = dy * dx;

    const uint16_t *p00 = pos_tab + (uint64_t)(y0 * grid_side + x0) * D;
    const uint16_t *p01 = pos_tab + (uint64_t)(y0 * grid_side + x1) * D;
    const uint16_t *p10 = pos_tab + (uint64_t)(y1 * grid_side + x0) * D;
    const uint16_t *p11 = pos_tab + (uint64_t)(y1 * grid_side + x1) * D;
    uint16_t *xr = x + (uint64_t)p_global * D;

    for (uint32_t d = threadIdx.x; d < D; d += 256u) {
        float pe = w00 * ae_bf16_to_f32(p00[d])
                 + w01 * ae_bf16_to_f32(p01[d])
                 + w10 * ae_bf16_to_f32(p10[d])
                 + w11 * ae_bf16_to_f32(p11[d]);
        float v = ae_bf16_to_f32(xr[d]) + pe;
        if (bias != nullptr) v += ae_bf16_to_f32(bias[d]);
        xr[d] = ae_f32_to_bf16(v);
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_vit_add_pos_fixed_bf16(
    uint16_t *__restrict__ x,              /* [B * N_p, D] */
    const uint16_t *__restrict__ bias,     /* optional [D] */
    const uint16_t *__restrict__ pos_tab,  /* [N_p, D] */
    uint32_t B,
    uint32_t N_p,
    uint32_t D)
{
    uint32_t row = blockIdx.x;
    if (row >= B * N_p) return;
    uint32_t p = row % N_p;
    uint16_t *xr = x + (uint64_t)row * D;
    const uint16_t *pe = pos_tab + (uint64_t)p * D;
    for (uint32_t d = threadIdx.x; d < D; d += 256u) {
        float v = ae_bf16_to_f32(xr[d]) + ae_bf16_to_f32(pe[d]);
        if (bias != nullptr) v += ae_bf16_to_f32(bias[d]);
        xr[d] = ae_f32_to_bf16(v);
    }
}

/* -------------------------------------------------------------------------
 * 3. ViT QKV Split + Optional 2D Vision RoPE + Zero-Pad (Dh=72 -> Dh_pad=80)
 *    & Unpad (Dh_pad=80 -> Dh=72)
 *    Note: Explicitly zeros physical pad lanes [Dh..Dh_pad) before attention!
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_vit_qkv_rope_pad_bf16(
    const uint16_t *__restrict__ qkv,      /* [N, 3 * H * Dh] */
    const uint16_t *__restrict__ qkv_bias, /* optional [3 * H * Dh] */
    const float *__restrict__ cos_2d,      /* optional [rope_mod, Dh/2] (Qwen3-VL) */
    const float *__restrict__ sin_2d,      /* optional [rope_mod, Dh/2] */
    uint16_t *__restrict__ q_pad,          /* [N, H, Dh_pad] */
    uint16_t *__restrict__ k_pad,          /* [N, H, Dh_pad] */
    uint16_t *__restrict__ v_pad,          /* [N, H, Dh_pad] */
    uint32_t N,
    uint32_t rope_mod,                     /* N_per_img (for batched uniform-res ViT) */
    uint32_t H,
    uint32_t Dh,                           /* 72 */
    uint32_t Dh_pad)                       /* 80 or 128 */
{
    uint32_t n = blockIdx.x;
    if (n >= N) return;

    uint32_t warp_id = threadIdx.x >> 5;
    uint32_t lane = threadIdx.x & 31u;
    uint32_t h = blockIdx.y * 8u + warp_id;
    if (h >= H) return;

    uint32_t hd = H * Dh;
    const uint16_t *base = qkv + (uint64_t)n * (3u * hd);
    const uint16_t *sq = base + (uint64_t)h * Dh;
    const uint16_t *sk = base + hd + (uint64_t)h * Dh;
    const uint16_t *sv = base + 2u * hd + (uint64_t)h * Dh;

    const uint16_t *bq = qkv_bias ? (qkv_bias + (uint64_t)h * Dh) : nullptr;
    const uint16_t *bk = qkv_bias ? (qkv_bias + hd + (uint64_t)h * Dh) : nullptr;
    const uint16_t *bv = qkv_bias ? (qkv_bias + 2u * hd + (uint64_t)h * Dh) : nullptr;

    uint64_t dst_off = ((uint64_t)n * H + h) * Dh_pad;
    uint16_t *dq = q_pad + dst_off;
    uint16_t *dk = k_pad + dst_off;
    uint16_t *dv = v_pad + dst_off;

    uint32_t half = Dh >> 1;

    for (uint32_t d = lane; d < Dh_pad; d += 32u) {
        if (d < Dh) {
            float v = ae_bf16_to_f32(sv[d]) + (bv ? ae_bf16_to_f32(bv[d]) : 0.0f);
            dv[d] = ae_f32_to_bf16(v);
        } else {
            dq[d] = 0u;
            dk[d] = 0u;
            dv[d] = 0u;
        }
    }

    if (cos_2d != nullptr && sin_2d != nullptr) {
        uint32_t r_idx = (rope_mod > 0u) ? (n % rope_mod) : n;
        const float *cr = cos_2d + (uint64_t)r_idx * half;
        const float *sr = sin_2d + (uint64_t)r_idx * half;
        for (uint32_t d = lane; d < half; d += 32u) {
            float c = cr[d], s = sr[d];
            float q0 = ae_bf16_to_f32(sq[d]) + (bq ? ae_bf16_to_f32(bq[d]) : 0.0f);
            float q1 = ae_bf16_to_f32(sq[d + half]) + (bq ? ae_bf16_to_f32(bq[d + half]) : 0.0f);
            dq[d]        = ae_f32_to_bf16(fmaf(q0, c, -q1 * s));
            dq[d + half] = ae_f32_to_bf16(fmaf(q0, s,  q1 * c));

            float k0 = ae_bf16_to_f32(sk[d]) + (bk ? ae_bf16_to_f32(bk[d]) : 0.0f);
            float k1 = ae_bf16_to_f32(sk[d + half]) + (bk ? ae_bf16_to_f32(bk[d + half]) : 0.0f);
            dk[d]        = ae_f32_to_bf16(fmaf(k0, c, -k1 * s));
            dk[d + half] = ae_f32_to_bf16(fmaf(k0, s,  k1 * c));
        }
    } else {
        for (uint32_t d = lane; d < Dh; d += 32u) {
            float qv = ae_bf16_to_f32(sq[d]) + (bq ? ae_bf16_to_f32(bq[d]) : 0.0f);
            float kv = ae_bf16_to_f32(sk[d]) + (bk ? ae_bf16_to_f32(bk[d]) : 0.0f);
            dq[d] = ae_f32_to_bf16(qv);
            dk[d] = ae_f32_to_bf16(kv);
        }
    }
}

extern "C" __global__ void __launch_bounds__(256)
ae_vit_attn_unpad_bf16(
    const uint16_t *__restrict__ o_pad, /* [N, H, Dh_pad] */
    uint16_t *__restrict__ out,         /* [N, H * Dh] */
    uint32_t N,
    uint32_t H,
    uint32_t Dh,
    uint32_t Dh_pad)
{
    uint32_t n = blockIdx.x;
    if (n >= N) return;
    uint32_t hd = H * Dh;
    uint16_t *dst = out + (uint64_t)n * hd;
    const uint16_t *src = o_pad + (uint64_t)n * H * Dh_pad;
    for (uint32_t idx = threadIdx.x; idx < hd; idx += 256u) {
        uint32_t h = idx / Dh;
        uint32_t d = idx % Dh;
        dst[idx] = src[(uint64_t)h * Dh_pad + d];
    }
}

/* -------------------------------------------------------------------------
 * 4. Exact SigLIP2 Multihead Attention Pooling (MAP) Head Cross-Attention
 *    NO probe residual! Computes exact HF SiglipMultiheadAttentionPoolingHead:
 *      a = MHA(Q = probe_proj, K = kv_k, V = kv_v, scale = 1/sqrt(Dh))
 *    Followed by O-proj + bias -> LayerNorm(a) -> a + MLP_gelu_tanh -> L2 norm.
 * ------------------------------------------------------------------------- */
extern "C" __global__ void __launch_bounds__(256)
ae_vit_map_cross_attn_bf16(
    const uint16_t *__restrict__ q_probe, /* [1, H, Dh] (projected probe + b_q) */
    const uint16_t *__restrict__ k_all,   /* [B * N_p, H, Dh] (projected K + b_k) */
    const uint16_t *__restrict__ v_all,   /* [B * N_p, H, Dh] (projected V + b_v) */
    uint16_t *__restrict__ attn_out,      /* [B, H * Dh] */
    uint32_t B,
    uint32_t N_p,                         /* 729 */
    uint32_t H,                           /* 16 */
    uint32_t Dh,                          /* 72 */
    float scale)                          /* 1 / sqrt(72) */
{
    /* Grid: x = B, y = H; 1 CTA (256 threads) per (image, head) */
    uint32_t b = blockIdx.x;
    uint32_t h = blockIdx.y;
    if (b >= B || h >= H) return;

    __shared__ float s_q[128];
    __shared__ float s_scores[1024]; /* N_p = 729 <= 1024 */
    __shared__ float s_red[8];
    __shared__ float s_gmax;
    __shared__ float s_inv_sum;

    uint32_t tid = threadIdx.x;
    if (tid < Dh) {
        s_q[tid] = ae_bf16_to_f32(q_probe[(uint64_t)h * Dh + tid]);
    }
    __syncthreads();

    const uint16_t *K_img = k_all + (uint64_t)b * N_p * H * Dh + (uint64_t)h * Dh;
    const uint16_t *V_img = v_all + (uint64_t)b * N_p * H * Dh + (uint64_t)h * Dh;
    uint64_t step = (uint64_t)H * Dh;

    float local_max = -FLT_MAX;
    for (uint32_t p = tid; p < N_p; p += 256u) {
        const uint16_t *kp = K_img + (uint64_t)p * step;
        float dot = 0.0f;
        for (uint32_t d = 0u; d < Dh; ++d) {
            dot = fmaf(s_q[d], ae_bf16_to_f32(kp[d]), dot);
        }
        float sc = dot * scale;
        s_scores[p] = sc;
        local_max = fmaxf(local_max, sc);
    }
    local_max = ae_warp_max(local_max);
    if ((tid & 31u) == 0u) s_red[tid >> 5] = local_max;
    __syncthreads();
    float gmax = (tid < 8u) ? s_red[tid] : -FLT_MAX;
    if (tid < 32u) {
        gmax = ae_warp_max(gmax);
        if (tid == 0u) s_gmax = gmax;
    }
    __syncthreads();
    gmax = s_gmax;

    float local_sum = 0.0f;
    for (uint32_t p = tid; p < N_p; p += 256u) {
        float w = expf(s_scores[p] - gmax);
        s_scores[p] = w;
        local_sum += w;
    }
    local_sum = ae_warp_sum(local_sum);
    if ((tid & 31u) == 0u) s_red[tid >> 5] = local_sum;
    __syncthreads();
    float gsum = (tid < 8u) ? s_red[tid] : 0.0f;
    if (tid < 32u) {
        gsum = ae_warp_sum(gsum);
        if (tid == 0u) s_inv_sum = (gsum > 0.0f) ? (1.0f / gsum) : 0.0f;
    }
    __syncthreads();
    float inv_sum = s_inv_sum;

    /* Weighted sum over V for each d in [0, Dh) */
    if (tid < Dh) {
        float acc = 0.0f;
        for (uint32_t p = 0u; p < N_p; ++p) {
            acc = fmaf(s_scores[p], ae_bf16_to_f32(V_img[(uint64_t)p * step + tid]), acc);
        }
        attn_out[(uint64_t)b * H * Dh + (uint64_t)h * Dh + tid] = ae_f32_to_bf16(acc * inv_sum);
    }
}

/* Final L2 normalize for [B_real, D] BF16 -> FP32 (overflow-safe scaled norm, bounds-guarded by d_num_seqs!) */
extern "C" __global__ void __launch_bounds__(256)
ae_l2norm_bf16_to_f32(
    const uint16_t *__restrict__ in,     /* [B_bucket, D] */
    const uint32_t *__restrict__ d_num_seqs,
    float *__restrict__ out,             /* [B_real, out_dim_stride] */
    uint8_t *__restrict__ item_status,   /* [B_real] */
    uint32_t D,
    uint32_t out_dim_stride,
    uint32_t l2_normalize)
{
    uint32_t b = blockIdx.x;
    if (b >= *d_num_seqs) return;
    __shared__ float s_norm[8];
    __shared__ float s_max_a;
    __shared__ float s_inv;
    __shared__ uint32_t s_bad;
    uint32_t tid = threadIdx.x;
    if (tid == 0u) s_bad = 0u;
    __syncthreads();

    const uint16_t *src = in + (uint64_t)b * D;
    float *dst = out + (uint64_t)b * out_dim_stride;
    float amax = 0.0f;
    uint32_t bad = 0u;
    for (uint32_t d = tid; d < D; d += 256u) {
        float v = ae_bf16_to_f32(src[d]);
        if (!isfinite(v)) bad = 1u;
        dst[d] = v;
        amax = fmaxf(amax, fabsf(v));
    }
    for (uint32_t d = D + tid; d < out_dim_stride; d += 256u) dst[d] = 0.0f;

    if (bad) atomicOr(&s_bad, 1u);
    amax = ae_warp_max(amax);
    if ((tid & 31u) == 0u) s_norm[tid >> 5] = amax;
    __syncthreads();
    float gm = (tid < 8u) ? s_norm[tid] : 0.0f;
    if (tid < 32u) {
        gm = ae_warp_max(gm);
        if (tid == 0u) s_max_a = gm;
    }
    __syncthreads();
    if (s_bad) {
        for (uint32_t d = tid; d < D; d += 256u) dst[d] = 0.0f;
        if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_ERR_NONFINITE;
        return;
    }
    if (!l2_normalize) {
        if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_OK;
        return;
    }
    float ma = s_max_a;
    if (ma <= 0.0f) {
        for (uint32_t d = tid; d < D; d += 256u) dst[d] = 0.0f;
        if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_WARN_ZERO_NORM;
        return;
    }
    /* Subnormal-safe & overflow-safe scaled L2 norm (no 1.0f / ma reciprocal!) */
    float ssq = 0.0f;
    for (uint32_t d = tid; d < D; d += 256u) {
        float sv = dst[d] / ma;
        ssq = fmaf(sv, sv, ssq);
    }
    ssq = ae_warp_sum(ssq);
    if ((tid & 31u) == 0u) s_norm[tid >> 5] = ssq;
    __syncthreads();
    float tot = (tid < 8u) ? s_norm[tid] : 0.0f;
    if (tid < 32u) {
        tot = ae_warp_sum(tot);
        if (tid == 0u) s_inv = rsqrtf(tot);
    }
    __syncthreads();
    float inv_scaled = s_inv;
    for (uint32_t d = tid; d < D; d += 256u) dst[d] = (dst[d] / ma) * inv_scaled;
    if (tid == 0u) item_status[b] = (uint8_t)AE_ITEM_OK;
}

#endif /* AE_VIT_KERNELS_CUH */
