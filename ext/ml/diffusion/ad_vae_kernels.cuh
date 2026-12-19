#ifndef AD_VAE_KERNELS_CUH
#define AD_VAE_KERNELS_CUH

#include "ad_kernels.cuh"

#include <cmath>
#include <cstdint>
#include <cuda_bf16.h>
#include <cuda_runtime.h>

namespace ad {

/* ==========================================================================
 * 1. Inverse Latent Transform + NCHW -> NHWC Transpose
 *    src: [B, C, H_lat, W_lat] BF16 (or FP32)
 *    dst: [B, H_lat, W_lat, C] BF16
 *    dst[b, y, x, c] = bf16((src[b, c, y, x] / scaling_factor) + shift_factor)
 * ========================================================================== */

__global__ void ad_vae_inv_latent_f32_nchw_to_nhwc_kernel(
    const float* __restrict__ lat_f32,
    __nv_bfloat16* __restrict__ dst_nhwc,
    int32_t B,
    int32_t C,
    int32_t H,
    int32_t W,
    float inv_scaling_factor,
    float shift_factor) {
    int64_t total = static_cast<int64_t>(B) * H * W * C;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t c = static_cast<int32_t>(idx % C);
        int64_t rem = idx / C;
        int32_t x = static_cast<int32_t>(rem % W);
        rem /= W;
        int32_t y = static_cast<int32_t>(rem % H);
        int32_t b = static_cast<int32_t>(rem / H);
        int64_t src_idx = (((static_cast<int64_t>(b) * C + c) * H + y) * W) + x;
        float v = lat_f32[src_idx] * inv_scaling_factor + shift_factor;
        dst_nhwc[idx] = f32_to_bf16(v);
    }
}

__global__ void ad_vae_inv_latent_nchw_to_nhwc_kernel(
    const __nv_bfloat16* __restrict__ lat_bf16,
    __nv_bfloat16* __restrict__ dst_nhwc,
    int32_t B,
    int32_t C,
    int32_t H,
    int32_t W,
    float inv_scaling_factor,
    float shift_factor) {
    int64_t total = static_cast<int64_t>(B) * H * W * C;
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t c = static_cast<int32_t>(idx % C);
        int64_t rem = idx / C;
        int32_t x = static_cast<int32_t>(rem % W);
        rem /= W;
        int32_t y = static_cast<int32_t>(rem % H);
        int32_t b = static_cast<int32_t>(rem / H);
        int64_t src_idx = (((static_cast<int64_t>(b) * C + c) * H + y) * W) + x;
        float v = bf16_to_f32(lat_bf16[src_idx]) * inv_scaling_factor + shift_factor;
        dst_nhwc[idx] = f32_to_bf16(v);
    }
}

/* ==========================================================================
 * 2. Three-Step Bounded-Partial Deterministic GroupNorm(32) + Optional SiLU
 *    Zero float atomics; P <= 32 partials per (b, g) merged via Chan's algorithm.
 * ========================================================================== */

struct GnPartial {
    float count;
    float mean;
    float m2;
};

struct GnFinal {
    float mean;
    float inv_std;
};

static constexpr int32_t AD_GN_MAX_PARTIALS = 32;

/* 100% Coalesced GroupNorm(32) Partials for C in {128, 256, 512}:
 *   Grid = B * P blocks of 1024 threads (32 warps); lane g (0..31) owns group g!
 *   Every warp reads 1 contiguous pixel (256B/512B/1024B) -> full HBM bandwidth! */
__global__ void ad_gn_partials_coalesced32_kernel(
    const __nv_bfloat16* __restrict__ x, /* [B, HW, C] */
    GnPartial* __restrict__ partials,    /* [B * 32 * P] */
    int32_t B,
    int32_t HW,
    int32_t C,
    int32_t P) {
    __shared__ float s_sum[32][32];
    __shared__ float s_sq[32][32];
    __shared__ float s_cnt[32];

    const int32_t b = blockIdx.x / P;
    const int32_t p = blockIdx.x % P;
    if (b >= B) return;

    const int wid  = threadIdx.x >> 5; /* 0..31 */
    const int g    = threadIdx.x & 31; /* 0..31 = group index! */
    const int32_t cpg = C >> 5;        /* 4, 8, or 16 */

    const int32_t chunk = (HW + P - 1) / P;
    const int32_t h0 = p * chunk;
    const int32_t h1 = min(HW, h0 + chunk);
    const __nv_bfloat16* xb = x + static_cast<int64_t>(b) * HW * C;

    /* Exact FP64 (double) shift-centered per-thread accumulation:
     *   - Zero inner-loop divisions (100% HBM-bandwidth bound on sm_80/sm_90a!)
     *   - 53-bit mantissa (~15.9 decimal digits) is completely immune to catastrophic cancellation
     *     even on adversarial 2048x2048 (16384 elems/thread) BF16 distributions, followed by Chan warp merge. */
    double sum = 0.0, sq = 0.0, cnt = 0.0, x0 = 0.0;
    bool has_x0 = false;
    if (cpg == 4) {
        const uint2* xv = reinterpret_cast<const uint2*>(xb);
        for (int32_t hw = h0 + wid; hw < h1; hw += 32) {
            uint2 v = xv[static_cast<int64_t>(hw) * 32 + g];
            const __nv_bfloat16* vp = reinterpret_cast<const __nv_bfloat16*>(&v);
            if (!has_x0) { x0 = static_cast<double>(bf16_to_f32(vp[0])); has_x0 = true; }
            #pragma unroll
            for (int i = 0; i < 4; ++i) {
                double d = static_cast<double>(bf16_to_f32(vp[i])) - x0;
                sum += d;
                sq = fma(d, d, sq);
            }
            cnt += 4.0;
        }
    } else if (cpg == 8) {
        const uint4* xv = reinterpret_cast<const uint4*>(xb);
        for (int32_t hw = h0 + wid; hw < h1; hw += 32) {
            uint4 v = xv[static_cast<int64_t>(hw) * 32 + g];
            const __nv_bfloat16* vp = reinterpret_cast<const __nv_bfloat16*>(&v);
            if (!has_x0) { x0 = static_cast<double>(bf16_to_f32(vp[0])); has_x0 = true; }
            #pragma unroll
            for (int i = 0; i < 8; ++i) {
                double d = static_cast<double>(bf16_to_f32(vp[i])) - x0;
                sum += d;
                sq = fma(d, d, sq);
            }
            cnt += 8.0;
        }
    } else { /* cpg == 16 */
        const uint4* xv = reinterpret_cast<const uint4*>(xb);
        for (int32_t hw = h0 + wid; hw < h1; hw += 32) {
            int64_t base = static_cast<int64_t>(hw) * 64 + g * 2;
            uint4 v0 = xv[base], v1 = xv[base + 1];
            const __nv_bfloat16* vp0 = reinterpret_cast<const __nv_bfloat16*>(&v0);
            const __nv_bfloat16* vp1 = reinterpret_cast<const __nv_bfloat16*>(&v1);
            if (!has_x0) { x0 = static_cast<double>(bf16_to_f32(vp0[0])); has_x0 = true; }
            #pragma unroll
            for (int i = 0; i < 8; ++i) {
                double d0 = static_cast<double>(bf16_to_f32(vp0[i])) - x0;
                double d1 = static_cast<double>(bf16_to_f32(vp1[i])) - x0;
                sum += d0 + d1;
                sq = fma(d0, d0, fma(d1, d1, sq));
            }
            cnt += 16.0;
        }
    }

    float t_mean = (cnt > 0.0) ? static_cast<float>(x0 + sum / cnt) : 0.0f;
    float t_m2   = (cnt > 0.0) ? static_cast<float>(fmax(0.0, sq - sum * (sum / cnt))) : 0.0f;
    s_sum[wid][g] = t_mean;
    s_sq[wid][g]  = t_m2;
    if (g == 0) s_cnt[wid] = static_cast<float>(cnt);
    __syncthreads();

    /* Warp wid Chan-merges group wid across all 32 warps via warp shuffle! */
    float wm = s_sum[g][wid];
    float w2 = s_sq[g][wid];
    float wc = s_cnt[g];
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        float om = __shfl_down_sync(0xffffffffu, wm, off);
        float o2 = __shfl_down_sync(0xffffffffu, w2, off);
        float oc = __shfl_down_sync(0xffffffffu, wc, off);
        float nc = wc + oc;
        if (nc > 0.0f) {
            float d = om - wm;
            wm = wm + d * (oc / nc);
            w2 = w2 + o2 + d * d * (wc * oc / nc);
            wc = nc;
        }
    }
    if (g == 0) {
        partials[(static_cast<int64_t>(b) * 32 + wid) * P + p] = {wc, wm, w2};
    }
}

__global__ void ad_gn_partials_kernel(
    const __nv_bfloat16* __restrict__ x, /* [B, H, W, C] NHWC */
    GnPartial* __restrict__ partials,    /* [B * G * P] */
    int32_t B,
    int32_t HW,
    int32_t C,
    int32_t G,
    int32_t P) {
    __shared__ float s_cnt[32];
    __shared__ float s_mean[32];
    __shared__ float s_m2[32];

    const int32_t cpg = C / G;
    const int32_t total_bg = B * G;
    const int32_t bg = blockIdx.x / P;
    const int32_t p  = blockIdx.x % P;
    if (bg >= total_bg) return;

    const int32_t b = bg / G;
    const int32_t g = bg % G;
    const int32_t c0 = g * cpg;

    const int64_t total_elems = static_cast<int64_t>(HW) * cpg;
    const int64_t chunk = (total_elems + P - 1) / P;
    const int64_t start = static_cast<int64_t>(p) * chunk;
    const int64_t end   = min(total_elems, start + chunk);

    const __nv_bfloat16* x_b = x + static_cast<int64_t>(b) * HW * C;

    /* Per-thread Welford (cnt, mean, m2) accumulation (catastrophic-cancellation-proof!) */
    float cnt = 0.0f, mean = 0.0f, m2 = 0.0f;
    if ((cpg & 7) == 0 && (C & 7) == 0 && ((cpg >> 3) & ((cpg >> 3) - 1)) == 0) {
        const int32_t C_v = C >> 3;
        const int32_t cpg_v = cpg >> 3;
        const int32_t cpg_sh = __ffs(cpg_v) - 1;
        const int32_t cpg_mk = cpg_v - 1;
        const int32_t c0_v = c0 >> 3;
        const int64_t tot_v = static_cast<int64_t>(HW) * cpg_v;
        const int64_t ch_v = (tot_v + P - 1) / P;
        const int64_t st_v = static_cast<int64_t>(p) * ch_v;
        const int64_t en_v = min(tot_v, st_v + ch_v);
        const uint4* xv = reinterpret_cast<const uint4*>(x_b);
        for (int64_t iv = st_v + threadIdx.x; iv < en_v; iv += blockDim.x) {
            int64_t hw = iv >> cpg_sh;
            int32_t cc = static_cast<int32_t>(iv) & cpg_mk;
            uint4 v4 = xv[hw * C_v + c0_v + cc];
            const __nv_bfloat16* vp = reinterpret_cast<const __nv_bfloat16*>(&v4);
            #pragma unroll
            for (int i = 0; i < 8; ++i) {
                float f = bf16_to_f32(vp[i]);
                cnt += 1.0f;
                float d = f - mean;
                mean += d / cnt;
                m2 = fmaf(d, f - mean, m2);
            }
        }
    } else if ((cpg & 3) == 0 && (C & 3) == 0 && ((cpg >> 2) & ((cpg >> 2) - 1)) == 0) {
        const int32_t C_v = C >> 2;
        const int32_t cpg_v = cpg >> 2;
        const int32_t cpg_sh = __ffs(cpg_v) - 1;
        const int32_t cpg_mk = cpg_v - 1;
        const int32_t c0_v = c0 >> 2;
        const int64_t tot_v = static_cast<int64_t>(HW) * cpg_v;
        const int64_t ch_v = (tot_v + P - 1) / P;
        const int64_t st_v = static_cast<int64_t>(p) * ch_v;
        const int64_t en_v = min(tot_v, st_v + ch_v);
        const uint2* xv = reinterpret_cast<const uint2*>(x_b);
        for (int64_t iv = st_v + threadIdx.x; iv < en_v; iv += blockDim.x) {
            int64_t hw = iv >> cpg_sh;
            int32_t cc = static_cast<int32_t>(iv) & cpg_mk;
            uint2 v2 = xv[hw * C_v + c0_v + cc];
            const __nv_bfloat16* vp = reinterpret_cast<const __nv_bfloat16*>(&v2);
            #pragma unroll
            for (int i = 0; i < 4; ++i) {
                float f = bf16_to_f32(vp[i]);
                cnt += 1.0f;
                float d = f - mean;
                mean += d / cnt;
                m2 = fmaf(d, f - mean, m2);
            }
        }
    } else {
        for (int64_t idx = start + threadIdx.x; idx < end; idx += blockDim.x) {
            int64_t hw = idx / cpg;
            int32_t cc = static_cast<int32_t>(idx - hw * cpg);
            float f = bf16_to_f32(x_b[hw * C + c0 + cc]);
            cnt += 1.0f;
            float d = f - mean;
            mean += d / cnt;
            m2 = fmaf(d, f - mean, m2);
        }
    }

    /* Warp-level Chan merge */
    int lane = threadIdx.x & 31;
    int wid  = threadIdx.x >> 5;
    int nw   = blockDim.x >> 5;
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        float oc = __shfl_down_sync(0xffffffffu, cnt, off);
        float om = __shfl_down_sync(0xffffffffu, mean, off);
        float o2 = __shfl_down_sync(0xffffffffu, m2, off);
        float nc = cnt + oc;
        if (nc > 0.0f) {
            float d = om - mean;
            mean = mean + d * (oc / nc);
            m2 = m2 + o2 + d * d * (cnt * oc / nc);
            cnt = nc;
        }
    }
    if (lane == 0) {
        s_cnt[wid] = cnt; s_mean[wid] = mean; s_m2[wid] = m2;
    }
    __syncthreads();

    if (wid == 0) {
        cnt  = (lane < nw) ? s_cnt[lane]  : 0.0f;
        mean = (lane < nw) ? s_mean[lane] : 0.0f;
        m2   = (lane < nw) ? s_m2[lane]   : 0.0f;
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            float oc = __shfl_down_sync(0xffffffffu, cnt, off);
            float om = __shfl_down_sync(0xffffffffu, mean, off);
            float o2 = __shfl_down_sync(0xffffffffu, m2, off);
            float nc = cnt + oc;
            if (nc > 0.0f) {
                float d = om - mean;
                mean = mean + d * (oc / nc);
                m2 = m2 + o2 + d * d * (cnt * oc / nc);
                cnt = nc;
            }
        }
        if (lane == 0) {
            partials[static_cast<int64_t>(bg) * P + p] = {cnt, mean, m2};
        }
    }
}

__global__ void ad_gn_finalize_kernel(
    const GnPartial* __restrict__ partials, /* [B * G * P] */
    GnFinal* __restrict__ finals,           /* [B * G] */
    int32_t total_bg,
    int32_t P,
    float eps) {
    /* 1 warp (32 threads) per (b, g) */
    int32_t bg = blockIdx.x;
    if (bg >= total_bg) return;
    int lane = threadIdx.x & 31;

    float cnt = 0.0f, mean = 0.0f, m2 = 0.0f;
    if (lane < P) {
        GnPartial pt = partials[static_cast<int64_t>(bg) * P + lane];
        cnt = pt.count; mean = pt.mean; m2 = pt.m2;
    }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        float oc = __shfl_down_sync(0xffffffffu, cnt, off);
        float om = __shfl_down_sync(0xffffffffu, mean, off);
        float o2 = __shfl_down_sync(0xffffffffu, m2, off);
        float nc = cnt + oc;
        if (nc > 0.0f) {
            float d = om - mean;
            mean = mean + d * (oc / nc);
            m2 = m2 + o2 + d * d * (cnt * oc / nc);
            cnt = nc;
        }
    }
    if (lane == 0) {
        float var = (cnt > 0.0f) ? (m2 / cnt) : 0.0f;
        finals[bg] = {mean, rsqrtf(var + eps)};
    }
}

template <bool APPLY_SILU>
__global__ void ad_gn_apply_kernel(
    const __nv_bfloat16* x,                  /* [B, H, W, C] */
    __nv_bfloat16* y,                        /* [B, H, W, C] (may alias x) */
    const GnFinal* __restrict__ finals,      /* [B * G] */
    const __nv_bfloat16* __restrict__ gamma, /* [C] */
    const __nv_bfloat16* __restrict__ beta,  /* [C] */
    int32_t B,
    int32_t HW,
    int32_t C,
    int32_t G) {
    const int32_t cpg = C / G;
    if ((cpg & 7) == 0 && (C & 7) == 0 && ((C >> 3) & ((C >> 3) - 1)) == 0 && ((cpg >> 3) & ((cpg >> 3) - 1)) == 0) {
        const int32_t C_v = C >> 3;
        const int32_t c_sh = __ffs(C_v) - 1, c_mk = C_v - 1;
        const int32_t g_sh = __ffs(cpg >> 3) - 1;
        const int64_t total_v = static_cast<int64_t>(B) * HW * C_v;
        const int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
        const uint4* xv = reinterpret_cast<const uint4*>(x);
        uint4* yv = reinterpret_cast<uint4*>(y);
        const uint4* gv = reinterpret_cast<const uint4*>(gamma);
        const uint4* bv = reinterpret_cast<const uint4*>(beta);
        for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total_v; idx += stride) {
            int32_t cv  = static_cast<int32_t>(idx) & c_mk;
            int32_t b   = (B == 1) ? 0 : static_cast<int32_t>((idx >> c_sh) / HW);
            int32_t g   = cv >> g_sh;
            GnFinal fn  = finals[b * G + g];
            uint4 vx = xv[idx];
            uint4 vg = gv[cv];
            uint4 vb = bv[cv];
            __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
            const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
            const __nv_bfloat16* pb = reinterpret_cast<const __nv_bfloat16*>(&vb);
            #pragma unroll
            for (int i = 0; i < 8; ++i) {
                float v = (bf16_to_f32(px[i]) - fn.mean) * fn.inv_std;
                v = v * bf16_to_f32(pg[i]) + bf16_to_f32(pb[i]);
                if (APPLY_SILU) v = silu_f32(v);
                px[i] = f32_to_bf16(v);
            }
            yv[idx] = vx;
        }
        return;
    }
    if ((cpg & 3) == 0 && (C & 3) == 0 && ((C >> 2) & ((C >> 2) - 1)) == 0 && ((cpg >> 2) & ((cpg >> 2) - 1)) == 0) {
        const int32_t C_v = C >> 2;
        const int32_t c_sh = __ffs(C_v) - 1, c_mk = C_v - 1;
        const int32_t g_sh = __ffs(cpg >> 2) - 1;
        const int64_t total_v = static_cast<int64_t>(B) * HW * C_v;
        const int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
        const uint2* xv = reinterpret_cast<const uint2*>(x);
        uint2* yv = reinterpret_cast<uint2*>(y);
        const uint2* gv = reinterpret_cast<const uint2*>(gamma);
        const uint2* bv = reinterpret_cast<const uint2*>(beta);
        for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total_v; idx += stride) {
            int32_t cv  = static_cast<int32_t>(idx) & c_mk;
            int32_t b   = (B == 1) ? 0 : static_cast<int32_t>((idx >> c_sh) / HW);
            int32_t g   = cv >> g_sh;
            GnFinal fn  = finals[b * G + g];
            uint2 vx = xv[idx];
            uint2 vg = gv[cv];
            uint2 vb = bv[cv];
            __nv_bfloat16* px = reinterpret_cast<__nv_bfloat16*>(&vx);
            const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
            const __nv_bfloat16* pb = reinterpret_cast<const __nv_bfloat16*>(&vb);
            #pragma unroll
            for (int i = 0; i < 4; ++i) {
                float v = (bf16_to_f32(px[i]) - fn.mean) * fn.inv_std;
                v = v * bf16_to_f32(pg[i]) + bf16_to_f32(pb[i]);
                if (APPLY_SILU) v = silu_f32(v);
                px[i] = f32_to_bf16(v);
            }
            yv[idx] = vx;
        }
        return;
    }
    const int64_t total = static_cast<int64_t>(B) * HW * C;
    const int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t c  = static_cast<int32_t>(idx % C);
        int32_t b  = static_cast<int32_t>((idx / C) / HW);
        int32_t g  = c / cpg;
        GnFinal fn = finals[b * G + g];
        float v = (bf16_to_f32(x[idx]) - fn.mean) * fn.inv_std;
        v = v * bf16_to_f32(gamma[c]) + bf16_to_f32(beta[c]);
        if (APPLY_SILU) v = silu_f32(v);
        y[idx] = f32_to_bf16(v);
    }
}

/* ==========================================================================
 * 3. NHWC 3x3 Horizontal-Strip im2col (Standard AND Zero-Alias Fused 2x Upsample)
 *
 * Weight layout packed at load time as [C_out, 9 * C_in] with tap order:
 *   k_col = (ky * 3 + kx) * C_in + c
 * (Wait: note PyTorch Conv2d weight is [C_out, C_in, 3, 3], transposed at load to
 *  [C_out, 3, 3, C_in] == [C_out, 9 * C_in] so inner dimension C_in is contiguous!)
 *
 * Standard 3x3 strip (FUSED_UPSAMPLE == false):
 *   Reads x[b, H, W, C_in] for output rows [y0, y0 + strip_h), zero-padding outside [0, H)x[0, W).
 *
 * Zero-Alias Fused 2x Nearest + Zero-Padded 3x3 strip (FUSED_UPSAMPLE == true):
 *   Reads x[b, H_in, W_in, C_in] and produces im2col for output size (2*H_in, 2*W_in)
 *   for output rows [y0, y0 + strip_h):
 *     uy = out_y + ky - 1; ux = out_x + kx - 1;
 *     if (uy < 0 || uy >= 2 * H_in || ux < 0 || ux >= 2 * W_in) -> bf16(0.0f)
 *     else -> x[b, uy >> 1, ux >> 1, c]
 *   (Zero intermediate 512 MiB buffer, zero halo aliasing, exact zero-padded borders/corners!)
 * ========================================================================== */

template <bool FUSED_UPSAMPLE>
__global__ void ad_nhwc_im2col_3x3_strip_kernel(
    const __nv_bfloat16* __restrict__ src_b, /* [b_count, H_in, W_in, C_in] */
    __nv_bfloat16* __restrict__ col_out,     /* [b_count * strip_h * W_out, 9 * C_in] */
    int32_t H_in,
    int32_t W_in,
    int32_t C_in,
    int32_t y0,
    int32_t strip_h,
    int32_t b_count = 1) {
    const int32_t H_out = FUSED_UPSAMPLE ? (H_in << 1) : H_in;
    const int32_t W_out = FUSED_UPSAMPLE ? (W_in << 1) : W_in;
    const int32_t C_vec = C_in >> 3;

    if ((C_in & 7) == 0 && C_vec > 0 && (C_vec & (C_vec - 1)) == 0 && C_vec <= blockDim.x) {
        /* Pixel-centric unrolled 9-tap uint4 path: ZERO inner-loop modulo/division! */
        const int32_t c_mask = C_vec - 1;
        const int32_t c_shift = __ffs(C_vec) - 1;
        const int32_t cv = static_cast<int32_t>(threadIdx.x) & c_mask;
        const int32_t p_in_blk = static_cast<int32_t>(threadIdx.x) >> c_shift;
        const int32_t p_per_blk = static_cast<int32_t>(blockDim.x) >> c_shift;
        const int64_t img_pix = static_cast<int64_t>(strip_h) * W_out;
        const int64_t total_pix = static_cast<int64_t>(b_count) * img_pix;
        const int64_t pix_stride = static_cast<int64_t>(gridDim.x) * p_per_blk;
        const int64_t src_img_v = static_cast<int64_t>(H_in) * W_in * C_vec;
        const int32_t K_vec = 9 * C_vec;
        const uint4* src_v = reinterpret_cast<const uint4*>(src_b);
        uint4* dst_v = reinterpret_cast<uint4*>(col_out);
        const uint4 z4 = make_uint4(0u, 0u, 0u, 0u);

        for (int64_t pix = static_cast<int64_t>(blockIdx.x) * p_per_blk + p_in_blk;
             pix < total_pix; pix += pix_stride) {
            int32_t bi = (b_count == 1) ? 0 : static_cast<int32_t>(pix / img_pix);
            int64_t lp = (b_count == 1) ? pix : (pix - static_cast<int64_t>(bi) * img_pix);
            int32_t dy = static_cast<int32_t>(lp / W_out);
            int32_t ox = static_cast<int32_t>(lp - static_cast<int64_t>(dy) * W_out);
            int32_t oy = y0 + dy;
            const uint4* src_bi = src_v + static_cast<int64_t>(bi) * src_img_v;
            uint4* out_row = dst_v + pix * K_vec + cv;

            #pragma unroll
            for (int ky = 0; ky < 3; ++ky) {
                int32_t uy = oy + ky - 1;
                bool y_ok = (uy >= 0 && uy < H_out);
                int32_t sy = FUSED_UPSAMPLE ? (uy >> 1) : uy;
                int64_t row_off = static_cast<int64_t>(sy) * W_in;
                #pragma unroll
                for (int kx = 0; kx < 3; ++kx) {
                    int32_t ux = ox + kx - 1;
                    uint4 val = z4;
                    if (y_ok && ux >= 0 && ux < W_out) {
                        int32_t sx = FUSED_UPSAMPLE ? (ux >> 1) : ux;
                        val = src_bi[(row_off + sx) * C_vec + cv];
                    }
                    out_row[(ky * 3 + kx) * C_vec] = val;
                }
            }
        }
        return;
    }

    const int32_t K = 9 * C_in;
    const int64_t img_pix = static_cast<int64_t>(strip_h) * W_out;
    const int64_t total = static_cast<int64_t>(b_count) * img_pix * K;
    const int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    const int64_t src_img_el = static_cast<int64_t>(H_in) * W_in * C_in;
    for (int64_t idx = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; idx < total; idx += stride) {
        int32_t kcol = static_cast<int32_t>(idx % K);
        int64_t pix  = idx / K;
        int32_t bi   = (b_count == 1) ? 0 : static_cast<int32_t>(pix / img_pix);
        int64_t lp   = (b_count == 1) ? pix : (pix - static_cast<int64_t>(bi) * img_pix);
        int32_t ox   = static_cast<int32_t>(lp % W_out);
        int32_t oy   = y0 + static_cast<int32_t>(lp / W_out);
        int32_t tap  = kcol / C_in;
        int32_t c    = kcol - tap * C_in;
        int32_t ky   = tap / 3;
        int32_t kx   = tap - ky * 3;

        int32_t uy = oy + ky - 1;
        int32_t ux = ox + kx - 1;
        __nv_bfloat16 val = __float2bfloat16_rn(0.0f);
        if (uy >= 0 && uy < H_out && ux >= 0 && ux < W_out) {
            int32_t sy = FUSED_UPSAMPLE ? (uy >> 1) : uy;
            int32_t sx = FUSED_UPSAMPLE ? (ux >> 1) : ux;
            val = src_b[static_cast<int64_t>(bi) * src_img_el + (static_cast<int64_t>(sy) * W_in + sx) * C_in + c];
        }
        col_out[idx] = val;
    }
}

__global__ void ad_nhwc_im2col_3x3_gn_silu_strip_kernel(
    const __nv_bfloat16* __restrict__ src_b,
    const GnFinal* __restrict__ finals_b,
    const __nv_bfloat16* __restrict__ gamma,
    const __nv_bfloat16* __restrict__ beta,
    __nv_bfloat16* __restrict__ col_out,
    int32_t H,
    int32_t W,
    int32_t C,
    int32_t G,
    int32_t y0,
    int32_t strip_h) {
    /* Pixel-centric unrolled 9-tap uint4 path: C=256, G=32 -> cpg=8 -> 1 uint4 == 1 GN group!
     * Loads gamma, beta, and finals_b[g] ONCE per thread outside the 9-tap loop! */
    const int32_t C_vec = C >> 3;
    const int32_t c_mask = C_vec - 1;
    const int32_t c_shift = __ffs(C_vec) - 1;
    const int32_t cv = static_cast<int32_t>(threadIdx.x) & c_mask;
    const int32_t p_in_blk = static_cast<int32_t>(threadIdx.x) >> c_shift;
    const int32_t p_per_blk = static_cast<int32_t>(blockDim.x) >> c_shift;
    const int32_t cpg_vec = (C / G) >> 3;
    const int32_t g = (cpg_vec > 0) ? (cv / cpg_vec) : ((cv << 3) / (C / G));

    const GnFinal fn = finals_b[g];
    const uint4 vg = reinterpret_cast<const uint4*>(gamma)[cv];
    const uint4 vb = reinterpret_cast<const uint4*>(beta)[cv];
    const __nv_bfloat16* pg = reinterpret_cast<const __nv_bfloat16*>(&vg);
    const __nv_bfloat16* pb = reinterpret_cast<const __nv_bfloat16*>(&vb);
    float fg[8], fb[8];
    #pragma unroll
    for (int i = 0; i < 8; ++i) {
        fg[i] = bf16_to_f32(pg[i]) * fn.inv_std;
        fb[i] = bf16_to_f32(pb[i]) - fn.mean * fg[i];
    }

    const int64_t total_pix = static_cast<int64_t>(strip_h) * W;
    const int64_t pix_stride = static_cast<int64_t>(gridDim.x) * p_per_blk;
    const int32_t K_vec = 9 * C_vec;
    const uint4* src_v = reinterpret_cast<const uint4*>(src_b);
    uint4* dst_v = reinterpret_cast<uint4*>(col_out);
    const uint4 z4 = make_uint4(0u, 0u, 0u, 0u);

    for (int64_t pix = static_cast<int64_t>(blockIdx.x) * p_per_blk + p_in_blk;
         pix < total_pix; pix += pix_stride) {
        int32_t dy = static_cast<int32_t>(pix / W);
        int32_t ox = static_cast<int32_t>(pix - static_cast<int64_t>(dy) * W);
        int32_t oy = y0 + dy;
        uint4* out_row = dst_v + pix * K_vec + cv;

        #pragma unroll
        for (int ky = 0; ky < 3; ++ky) {
            int32_t sy = oy + ky - 1;
            bool y_ok = (sy >= 0 && sy < H);
            int64_t row_off = static_cast<int64_t>(sy) * W;
            #pragma unroll
            for (int kx = 0; kx < 3; ++kx) {
                int32_t sx = ox + kx - 1;
                uint4 vo = z4;
                if (y_ok && sx >= 0 && sx < W) {
                    uint4 vx = src_v[(row_off + sx) * C_vec + cv];
                    const __nv_bfloat16* px = reinterpret_cast<const __nv_bfloat16*>(&vx);
                    __nv_bfloat16* po = reinterpret_cast<__nv_bfloat16*>(&vo);
                    #pragma unroll
                    for (int i = 0; i < 8; ++i) {
                        po[i] = f32_to_bf16(silu_f32(bf16_to_f32(px[i]) * fg[i] + fb[i]));
                    }
                }
                out_row[(ky * 3 + kx) * C_vec] = vo;
            }
        }
    }
}

/* ==========================================================================
 * 4. Stock-Matched NaN-Safe BF16 -> RGB8 Postprocessing (diffusers v0.43.0)
 *    x_bf16: [B, H, W, 3] NHWC BF16 (raw unclamped conv_out kept in AD_REG_VAE_OUT)
 *    rgb8:   [B, H, W, 3] NHWC uint8_t
 * ========================================================================== */

__global__ void ad_nhwc_to_rgb8_kernel(
    const __nv_bfloat16* __restrict__ x_bf16,
    uint8_t* __restrict__ rgb8_out,
    int64_t total_elems) {
    int64_t stride = static_cast<int64_t>(gridDim.x) * blockDim.x;
    for (int64_t i = static_cast<int64_t>(blockIdx.x) * blockDim.x + threadIdx.x; i < total_elems; i += stride) {
        float x = bf16_to_f32(x_bf16[i]);
        __nv_bfloat16 h0 = f32_to_bf16(x * 0.5f);
        __nv_bfloat16 h1 = f32_to_bf16(bf16_to_f32(h0) + 0.5f);
        float h = bf16_to_f32(h1);
        /* Explicit non-finite guard before integer cast (R12-S2): NaN -> 0, +/-Inf clamped */
        float f = isnan(h) ? 0.0f : fminf(fmaxf(h, 0.0f), 1.0f);
        int32_t v = static_cast<int32_t>(rintf(f * 255.0f));
        rgb8_out[i] = static_cast<uint8_t>(v < 0 ? 0 : (v > 255 ? 255 : v));
    }
}

/* ==========================================================================
 * 5. Direct Zero-im2col Fused VAE conv_out (128 -> 3, 3x3 NHWC) + RGB8 Output
 *    Eliminates 4.8 GB of im2col HBM traffic + low-util N=3 GEMM at 1024x1024!
 * ========================================================================== */
__global__ void ad_vae_conv_out_128_to_3_rgb8_kernel(
    const __nv_bfloat16* __restrict__ x,      /* [B, H, W, 128] post-GN+SiLU */
    const __nv_bfloat16* __restrict__ w,      /* [3, 9 * 128] row-major */
    const __nv_bfloat16* __restrict__ bias,   /* [3] */
    __nv_bfloat16* __restrict__ vae_out,      /* [B, H, W, 3] */
    uint8_t* __restrict__ rgb8_out,           /* [B, H, W, 3] */
    int32_t B,
    int32_t H,
    int32_t W) {
    __shared__ uint2 s_w[3][9][32]; /* 3 * 9 * 32 * 8 = 6912 B */
    __shared__ float s_b[3];

    const uint2* wv = reinterpret_cast<const uint2*>(w);
    for (int i = threadIdx.x; i < 3 * 9 * 32; i += blockDim.x) {
        int oc = i / (9 * 32);
        int rem = i - oc * (9 * 32);
        int k = rem >> 5;
        int l = rem & 31;
        s_w[oc][k][l] = wv[i];
    }
    if (threadIdx.x < 3) s_b[threadIdx.x] = bf16_to_f32(bias[threadIdx.x]);
    __syncthreads();

    const int32_t wid  = threadIdx.x >> 5;
    const int32_t lane = threadIdx.x & 31;
    const int32_t nwarps = blockDim.x >> 5;
    const int64_t total_px = static_cast<int64_t>(B) * H * W;
    const int64_t HW = static_cast<int64_t>(H) * W;

    for (int64_t px = static_cast<int64_t>(blockIdx.x) * nwarps + wid;
         px < total_px;
         px += static_cast<int64_t>(gridDim.x) * nwarps) {
        const int32_t b = static_cast<int32_t>(px / HW);
        const int32_t hw = static_cast<int32_t>(px - static_cast<int64_t>(b) * HW);
        const int32_t oy = hw / W;
        const int32_t ox = hw - oy * W;
        const uint2* xb = reinterpret_cast<const uint2*>(x + static_cast<int64_t>(b) * HW * 128);

        float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f;
        #pragma unroll
        for (int ky = 0; ky < 3; ++ky) {
            int32_t iy = oy + ky - 1;
            if (iy < 0 || iy >= H) continue;
            #pragma unroll
            for (int kx = 0; kx < 3; ++kx) {
                int32_t ix = ox + kx - 1;
                if (ix < 0 || ix >= W) continue;
                int k = ky * 3 + kx;
                uint2 xv = xb[(static_cast<int64_t>(iy) * W + ix) * 32 + lane];
                const __nv_bfloat16* xp = reinterpret_cast<const __nv_bfloat16*>(&xv);
                uint2 w0v = s_w[0][k][lane], w1v = s_w[1][k][lane], w2v = s_w[2][k][lane];
                const __nv_bfloat16* w0 = reinterpret_cast<const __nv_bfloat16*>(&w0v);
                const __nv_bfloat16* w1 = reinterpret_cast<const __nv_bfloat16*>(&w1v);
                const __nv_bfloat16* w2 = reinterpret_cast<const __nv_bfloat16*>(&w2v);
                #pragma unroll
                for (int j = 0; j < 4; ++j) {
                    float xf = bf16_to_f32(xp[j]);
                    a0 = fmaf(xf, bf16_to_f32(w0[j]), a0);
                    a1 = fmaf(xf, bf16_to_f32(w1[j]), a1);
                    a2 = fmaf(xf, bf16_to_f32(w2[j]), a2);
                }
            }
        }
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) {
            a0 += __shfl_down_sync(0xffffffffu, a0, off);
            a1 += __shfl_down_sync(0xffffffffu, a1, off);
            a2 += __shfl_down_sync(0xffffffffu, a2, off);
        }
        if (lane == 0) {
            float o[3] = { a0 + s_b[0], a1 + s_b[1], a2 + s_b[2] };
            int64_t ob = px * 3;
            #pragma unroll
            for (int c = 0; c < 3; ++c) {
                __nv_bfloat16 bf = f32_to_bf16(o[c]);
                vae_out[ob + c] = bf;
                float xf = bf16_to_f32(bf);
                __nv_bfloat16 h0 = f32_to_bf16(xf * 0.5f);
                __nv_bfloat16 h1 = f32_to_bf16(bf16_to_f32(h0) + 0.5f);
                float h = bf16_to_f32(h1);
                float f = isnan(h) ? 0.0f : fminf(fmaxf(h, 0.0f), 1.0f);
                int32_t v = static_cast<int32_t>(rintf(f * 255.0f));
                rgb8_out[ob + c] = static_cast<uint8_t>(v < 0 ? 0 : (v > 255 ? 255 : v));
            }
        }
    }
}

} /* namespace ad */

#endif /* AD_VAE_KERNELS_CUH */
