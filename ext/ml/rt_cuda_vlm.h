#ifndef ALIEN_ML_RT_CUDA_VLM_H
#define ALIEN_ML_RT_CUDA_VLM_H

/* -------------------------------------------------------------------------
 * Qwen3-VL Multimodal Vision-Language kernels (Wave 5):
 *   - RGB u8 -> BF16 3D-patchified vision tokens in 2x2 spatial-merge order
 *   - Bilinearly interpolated 2D vision positional embedding addition (48x48 grid)
 *   - Exact FP64 host-built 2D Vision Rotary Positional Embedding table
 *   - Fused ViT QKV split + 2D-RoPE (FP32) + head-major transpose + zero-pad to D_pad (128)
 *   - Head-major ViT attention output unpad + transpose back to [N, H*D]
 *   - Interleaved 3D MRoPE cos/sin gather from exact FP64 RoPE tables
 *   - Multimodal visual token scatter (replace) & DeepStack residual add
 *   - Decode-time CUDA-Graph-capturable MRoPE delta cos/sin gather
 *   - Elementwise BF16 residual add (for DeepStack pre-norm injection)
 *
 * RPC verbs (rt_cuda_vlm_try_dispatch):
 *   VLM_PREPARE
 *   VLM_PATCHIFY_RGB_BF16 rgb_u8 patches H W patch_size temporal_patch merge
 *   VLM_ADD_POS_EMBED_BF16 x pos_embed grid_t grid_h grid_w merge num_grid_side D
 *   VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta
 *   VLM_VIT_QKV_ROPE_PAD_BF16 qkv cos sin q_pad k_pad v_pad N H D D_pad
 *   VLM_VIT_ATTN_UNPAD_BF16 o_pad out N H D D_pad
 *   VLM_MROPE_GATHER pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w
 *   VLM_SCATTER_BF16 dst src indices K S D mode
 *   VLM_ROPE_GATHER_DELTA pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx
 *   VLM_ADD_BF16 a b dst N
 *
 * All GPU launch verbs are stream-ordered and CUDA-Graph capturable once VLM_PREPARE has run.
 *
 * RT_VLM_PTX is generated from the CUDA C reference source kept in the `#if 0` block below
 * (nvcc 12.8 -std=c++17 -arch=sm_80 -ptx -O3; ptxas -arch=sm_80/sm_90 -v:
 * 0 bytes stack frame, 0 spill stores, 0 spill loads for every entry).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- vlm_kernels.cu (CUDA C reference source of RT_VLM_PTX) ----
// Alien-ML Qwen3-VL multimodal Vision + MRoPE + DeepStack kernels (CUDA C reference source for RT_VLM_PTX).
// Device-only build: nvcc -std=c++17 -arch=sm_80 -ptx -O3 vlm_kernels.cu.

typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long long u64;
typedef int i32;

static __device__ __forceinline__ u32 vlm_tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 vlm_ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 vlm_ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ float vlm_bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u16 vlm_f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float vlm_bf2f(u16 h) { return vlm_bits_f(((u32)h) << 16); }
static __device__ __forceinline__ float vlm_fma(float a, float b, float c) {
    float r;
    asm("fma.rn.f32 %0, %1, %2, %3;" : "=f"(r) : "f"(a), "f"(b), "f"(c));
    return r;
}
static __device__ __forceinline__ u32 vlm_f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float vlm_rsqrt(float x) { float r; asm("rsqrt.approx.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float vlm_div_rn(float a, float b) {
    float r;
    asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b));
    return r;
}
static __device__ __forceinline__ u32 vlm_shfl_xor_u32(u32 v, int m) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m));
    return r;
}
static __device__ __forceinline__ float vlm_warp_sum(float x) {
    x += vlm_bits_f(vlm_shfl_xor_u32(vlm_f_bits(x), 16));
    x += vlm_bits_f(vlm_shfl_xor_u32(vlm_f_bits(x), 8));
    x += vlm_bits_f(vlm_shfl_xor_u32(vlm_f_bits(x), 4));
    x += vlm_bits_f(vlm_shfl_xor_u32(vlm_f_bits(x), 2));
    x += vlm_bits_f(vlm_shfl_xor_u32(vlm_f_bits(x), 1));
    return x;
}

// -------------------------------------------------------------------------
// 1. RGB u8 [H, W, 3] -> BF16 patches [N, 3 * T_patch * P * P] in 2x2 merged order
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
vlm_patchify_rgb_bf16(
    const u8 *__restrict__ rgb,
    u16 *__restrict__ out,
    u32 H, u32 W, u32 P, u32 T_patch, u32 merge) {
    const u32 tok = vlm_ctaid_x();
    const u32 tid = vlm_tid_x();
    const u32 gw = W / P;
    const u32 mw = gw / merge;
    const u32 ms2 = merge * merge;
    const u32 blk = tok / ms2;
    const u32 intra = tok - blk * ms2;
    const u32 br = blk / mw;
    const u32 bc = blk - br * mw;
    const u32 ir = intra / merge;
    const u32 ic = intra - ir * merge;
    const u32 pr = br * merge + ir;
    const u32 pc = bc * merge + ic;

    const u32 pp = P * P;
    const u32 tpp = T_patch * pp;
    const u32 pdim = 3u * tpp;
    u16 *dst = out + (u64)tok * (u64)pdim;
    const u32 y0 = pr * P;
    const u32 x0 = pc * P;

    for (u32 k = tid; k < pdim; k += 256u) {
        const u32 c = k / tpp;
        const u32 rem1 = k - c * tpp;
        const u32 rem2 = rem1 % pp;
        const u32 dy = rem2 / P;
        const u32 dx = rem2 - dy * P;
        const u32 y = y0 + dy;
        const u32 x = x0 + dx;
        const u32 val = (u32)rgb[((u64)y * (u64)W + (u64)x) * 3u + (u64)c];
        // (val / 255.0 - 0.5) / 0.5 = val * (2.0 / 255.0) - 1.0
        const float f = vlm_fma((float)val, 0.00784313725490196f, -1.0f);
        dst[k] = vlm_f2bf(f);
    }
}

// -------------------------------------------------------------------------
// 2. Bilinearly interpolated 2D positional embedding addition in merged order
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
vlm_add_pos_embed_bf16(
    u16 *__restrict__ x,
    const u16 *__restrict__ pos_embed,
    u32 grid_t, u32 grid_h, u32 grid_w, u32 merge, u32 num_grid_side, u32 D) {
    const u32 tok = vlm_ctaid_x();
    const u32 tid = vlm_tid_x();
    const u32 hw = grid_h * grid_w;
    if (tok >= grid_t * hw) return;
    const u32 rem = tok % hw;
    const u32 mw = grid_w / merge;
    const u32 ms2 = merge * merge;
    const u32 blk = rem / ms2;
    const u32 intra = rem - blk * ms2;
    const u32 br = blk / mw;
    const u32 bc = blk - br * mw;
    const u32 ir = intra / merge;
    const u32 ic = intra - ir * merge;
    const u32 r = br * merge + ir;
    const u32 c = bc * merge + ic;

    const float side_m1 = (float)(num_grid_side - 1u);
    const float h_idx = (grid_h > 1u) ? ((float)r * side_m1 / (float)(grid_h - 1u)) : 0.0f;
    const float w_idx = (grid_w > 1u) ? ((float)c * side_m1 / (float)(grid_w - 1u)) : 0.0f;
    u32 h0 = (u32)h_idx;
    u32 w0 = (u32)w_idx;
    if (h0 >= num_grid_side) h0 = num_grid_side - 1u;
    if (w0 >= num_grid_side) w0 = num_grid_side - 1u;
    const u32 h1 = (h0 + 1u < num_grid_side) ? (h0 + 1u) : (num_grid_side - 1u);
    const u32 w1 = (w0 + 1u < num_grid_side) ? (w0 + 1u) : (num_grid_side - 1u);
    const float dh = h_idx - (float)h0;
    const float dw = w_idx - (float)w0;

    // Match BF16 weight rounding from reference fast_pos_embed_interpolate
    const float w00 = vlm_bf2f(vlm_f2bf((1.0f - dh) * (1.0f - dw)));
    const float w01 = vlm_bf2f(vlm_f2bf((1.0f - dh) * dw));
    const float w10 = vlm_bf2f(vlm_f2bf(dh * (1.0f - dw)));
    const float w11 = vlm_bf2f(vlm_f2bf(dh * dw));

    const u16 *p00 = pos_embed + (u64)(h0 * num_grid_side + w0) * (u64)D;
    const u16 *p01 = pos_embed + (u64)(h0 * num_grid_side + w1) * (u64)D;
    const u16 *p10 = pos_embed + (u64)(h1 * num_grid_side + w0) * (u64)D;
    const u16 *p11 = pos_embed + (u64)(h1 * num_grid_side + w1) * (u64)D;
    u16 *row = x + (u64)tok * (u64)D;

    for (u32 d = tid; d < D; d += 256u) {
        float pe = vlm_fma(vlm_bf2f(p00[d]), w00,
                   vlm_fma(vlm_bf2f(p01[d]), w01,
                   vlm_fma(vlm_bf2f(p10[d]), w10, vlm_bf2f(p11[d]) * w11)));
        row[d] = vlm_f2bf(vlm_bf2f(row[d]) + vlm_bf2f(vlm_f2bf(pe)));
    }
}

// -------------------------------------------------------------------------
// 3. Fused ViT QKV split + 2D-RoPE (FP32) + transpose [N,3,H,D] -> [H,N,D_pad]
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
vlm_vit_qkv_rope_pad_bf16(
    const u16 *__restrict__ qkv,
    const float *__restrict__ cos_tab,
    const float *__restrict__ sin_tab,
    u16 *__restrict__ q_pad,
    u16 *__restrict__ k_pad,
    u16 *__restrict__ v_pad,
    u32 N, u32 H, u32 D, u32 D_pad) {
    const u32 tok = vlm_ctaid_x();
    const u32 h = vlm_ctaid_y();
    const u32 c = vlm_tid_x();
    if (tok >= N || h >= H || c >= D_pad) return;

    const u64 dst_idx = ((u64)h * (u64)N + (u64)tok) * (u64)D_pad + (u64)c;
    if (c >= D) {
        q_pad[dst_idx] = 0u;
        k_pad[dst_idx] = 0u;
        v_pad[dst_idx] = 0u;
        return;
    }

    const u32 hd_all = H * D;
    const u16 *base = qkv + (u64)tok * (u64)(3u * hd_all);
    const u16 *qs = base + (u64)h * (u64)D;
    const u16 *ks = base + (u64)(hd_all + h * D);
    const u16 *vs = base + (u64)(2u * hd_all + h * D);

    v_pad[dst_idx] = vs[c];

    const u32 half = D >> 1;
    if (c < half) {
        const float co = cos_tab[(u64)tok * (u64)half + (u64)c];
        const float si = sin_tab[(u64)tok * (u64)half + (u64)c];
        const float q0 = vlm_bf2f(qs[c]);
        const float q1 = vlm_bf2f(qs[c + half]);
        const float k0 = vlm_bf2f(ks[c]);
        const float k1 = vlm_bf2f(ks[c + half]);
        q_pad[dst_idx] = vlm_f2bf(vlm_fma(q0, co, -q1 * si));
        k_pad[dst_idx] = vlm_f2bf(vlm_fma(k0, co, -k1 * si));
    } else {
        const u32 j = c - half;
        const float co = cos_tab[(u64)tok * (u64)half + (u64)j];
        const float si = sin_tab[(u64)tok * (u64)half + (u64)j];
        const float q0 = vlm_bf2f(qs[j]);
        const float q1 = vlm_bf2f(qs[c]);
        const float k0 = vlm_bf2f(ks[j]);
        const float k1 = vlm_bf2f(ks[c]);
        q_pad[dst_idx] = vlm_f2bf(vlm_fma(q1, co, q0 * si));
        k_pad[dst_idx] = vlm_f2bf(vlm_fma(k1, co, k0 * si));
    }
}

// -------------------------------------------------------------------------
// 4. ViT attention output unpad & transpose [H, N, D_pad] -> [N, H*D]
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
vlm_vit_attn_unpad_bf16(
    const u16 *__restrict__ o_pad,
    u16 *__restrict__ out,
    u32 N, u32 H, u32 D, u32 D_pad) {
    const u32 tok = vlm_ctaid_x();
    const u32 h = vlm_ctaid_y();
    const u32 c = vlm_tid_x();
    if (tok >= N || h >= H || c >= D) return;
    out[(u64)tok * (u64)(H * D) + (u64)h * (u64)D + (u64)c] =
        o_pad[((u64)h * (u64)N + (u64)tok) * (u64)D_pad + (u64)c];
}

// -------------------------------------------------------------------------
// 5. Interleaved 3D MRoPE cos/sin gather from precomputed FP64 RoPE tables
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
vlm_mrope_gather(
    const i32 *__restrict__ pos_3d,
    const float *__restrict__ cos_tab,
    const float *__restrict__ sin_tab,
    float *__restrict__ cos_out,
    float *__restrict__ sin_out,
    u32 S, u32 half, u32 max_ctx, u32 sec_h, u32 sec_w) {
    const u32 s = vlm_ctaid_x();
    const u32 tid = vlm_tid_x();
    if (s >= S) return;
    const u32 h_lim = sec_h * 3u;
    const u32 w_lim = sec_w * 3u;
    for (u32 i = tid; i < half; i += 128u) {
        const u32 mod3 = i % 3u;
        u32 ax = 0u;
        if (i < h_lim && mod3 == 1u) ax = 1u;
        else if (i < w_lim && mod3 == 2u) ax = 2u;
        i32 p = pos_3d[(u64)ax * (u64)S + (u64)s];
        if (p < 0) p = 0;
        if ((u32)p >= max_ctx) p = (i32)(max_ctx - 1u);
        cos_out[(u64)s * (u64)half + (u64)i] = cos_tab[(u64)(u32)p * (u64)half + (u64)i];
        sin_out[(u64)s * (u64)half + (u64)i] = sin_tab[(u64)(u32)p * (u64)half + (u64)i];
    }
}

// -------------------------------------------------------------------------
// 6. Visual token scatter (mode=0: replace) or DeepStack residual add (mode=1)
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
vlm_scatter_bf16(
    u16 *__restrict__ dst,
    const u16 *__restrict__ src,
    const i32 *__restrict__ indices,
    u32 K, u32 S, u32 D, u32 mode) {
    const u32 k = vlm_ctaid_x();
    const u32 tid = vlm_tid_x();
    if (k >= K) return;
    const i32 row = indices[k];
    if (row < 0 || (u32)row >= S) return;
    u16 *drow = dst + (u64)(u32)row * (u64)D;
    const u16 *srow = src + (u64)k * (u64)D;
    if (mode == 0u) {
        for (u32 d = tid; d < D; d += 256u) drow[d] = srow[d];
    } else {
        for (u32 d = tid; d < D; d += 256u) {
            drow[d] = vlm_f2bf(vlm_bf2f(drow[d]) + vlm_bf2f(srow[d]));
        }
    }
}

// -------------------------------------------------------------------------
// 7. Decode-time MRoPE delta gather: cos_rows[b] = cos_tab[pos[b] + deltas[b]]
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
vlm_rope_gather_delta(
    const i32 *__restrict__ pos,
    const i32 *__restrict__ deltas,
    const float *__restrict__ cos_tab,
    const float *__restrict__ sin_tab,
    float *__restrict__ cos_rows,
    float *__restrict__ sin_rows,
    u32 B, u32 half, u32 max_ctx) {
    const u32 b = vlm_ctaid_x();
    const u32 tid = vlm_tid_x();
    if (b >= B) return;
    i32 p = pos[b] + deltas[b];
    if (p < 0) p = 0;
    if ((u32)p >= max_ctx) p = (i32)(max_ctx - 1u);
    for (u32 i = tid; i < half; i += 128u) {
        cos_rows[(u64)b * (u64)half + (u64)i] = cos_tab[(u64)(u32)p * (u64)half + (u64)i];
        sin_rows[(u64)b * (u64)half + (u64)i] = sin_tab[(u64)(u32)p * (u64)half + (u64)i];
    }
}

// -------------------------------------------------------------------------
// 8. Elementwise BF16 add: dst[i] = bf16(a[i] + b[i])
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256)
vlm_add_bf16(
    const u16 *__restrict__ a,
    const u16 *__restrict__ b,
    u16 *__restrict__ dst,
    u32 N) {
    const u32 i = vlm_ctaid_x() * 256u + vlm_tid_x();
    if (i >= N) return;
    dst[i] = vlm_f2bf(vlm_bf2f(a[i]) + vlm_bf2f(b[i]));
}

// -------------------------------------------------------------------------
// 9. Fused Prefill QK-Norm + 3D MRoPE + Head-Major Layout + Paged KV Write
//    Collapses Q3_QKNORM_QKV + 3x XFORM_ROPE_FWD + PAGED_KV_WRITE into 1 launch!
// -------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128)
vlm_prefill_qknorm_mrope_kv_bf16(
    const u16 *__restrict__ qkv,
    const u16 *__restrict__ q_norm_w,
    const u16 *__restrict__ k_norm_w,
    const float *__restrict__ cos_mm,
    const float *__restrict__ sin_mm,
    const i32 *__restrict__ slots,
    u16 *__restrict__ q_out,
    u16 *__restrict__ k_out,
    u16 *__restrict__ v_out,
    u16 *__restrict__ k_cache,
    u16 *__restrict__ v_cache,
    u32 S, u32 Hq, u32 Hkv, u32 D, u32 bs, u32 nslots, float eps) {
    const u32 tid = vlm_tid_x(), lane = tid & 31u;
    const u64 warp = (u64)vlm_ctaid_x() * 4u + (u64)(tid >> 5);
    const u32 nheads = Hq + 2u * Hkv;
    if (warp >= (u64)S * (u64)nheads) return;
    const u32 s = (u32)(warp / (u64)nheads);
    const u32 h = (u32)(warp - (u64)s * (u64)nheads);
    const u32 half = D >> 1;
    const u16 *src = qkv + ((u64)s * (u64)nheads + (u64)h) * (u64)D;

    if (h >= Hq + Hkv) {
        const u32 hv = h - Hq - Hkv;
        u16 *vdst = v_out + ((u64)hv * (u64)S + (u64)s) * (u64)D;
        const i32 sl = slots[s];
        u16 *vcdst = 0;
        if (sl >= 0 && (u32)sl < nslots) {
            const u32 blk = (u32)sl / bs;
            const u32 off = (u32)sl - blk * bs;
            vcdst = v_cache + ((((u64)blk * (u64)Hkv + (u64)hv) * (u64)bs + (u64)off) * (u64)D);
        }
        for (u32 i = lane; i < D; i += 32u) {
            u16 val = src[i];
            vdst[i] = val;
            if (vcdst) vcdst[i] = val;
        }
        return;
    }

    const u16 *nw = (h < Hq) ? q_norm_w : k_norm_w;
    u16 *dst = 0;
    u16 *kcdst = 0;
    if (h < Hq) {
        dst = q_out + ((u64)h * (u64)S + (u64)s) * (u64)D;
    } else {
        const u32 hk = h - Hq;
        dst = k_out + ((u64)hk * (u64)S + (u64)s) * (u64)D;
        const i32 sl = slots[s];
        if (sl >= 0 && (u32)sl < nslots) {
            const u32 blk = (u32)sl / bs;
            const u32 off = (u32)sl - blk * bs;
            kcdst = k_cache + ((((u64)blk * (u64)Hkv + (u64)hk) * (u64)bs + (u64)off) * (u64)D);
        }
    }

    const float *cr = cos_mm + (u64)s * (u64)half;
    const float *sr = sin_mm + (u64)s * (u64)half;

    if (D == 128u) {
        const u32 i0 = lane, i1 = lane + 32u;
        float a0 = vlm_bf2f(src[i0]), b0 = vlm_bf2f(src[i0 + 64u]);
        float a1 = vlm_bf2f(src[i1]), b1 = vlm_bf2f(src[i1 + 64u]);
        if (nw) {
            float sq = vlm_fma(a0, a0, vlm_fma(b0, b0, vlm_fma(a1, a1, b1 * b1)));
            float inv = vlm_rsqrt(vlm_warp_sum(sq) * (1.0f / 128.0f) + eps);
            a0 = vlm_bf2f(vlm_f2bf(vlm_bf2f(vlm_f2bf(a0 * inv)) * vlm_bf2f(nw[i0])));
            b0 = vlm_bf2f(vlm_f2bf(vlm_bf2f(vlm_f2bf(b0 * inv)) * vlm_bf2f(nw[i0 + 64u])));
            a1 = vlm_bf2f(vlm_f2bf(vlm_bf2f(vlm_f2bf(a1 * inv)) * vlm_bf2f(nw[i1])));
            b1 = vlm_bf2f(vlm_f2bf(vlm_bf2f(vlm_f2bf(b1 * inv)) * vlm_bf2f(nw[i1 + 64u])));
        }
        float c0 = cr[i0], s0 = sr[i0], c1 = cr[i1], s1 = sr[i1];
        u16 y0 = vlm_f2bf(vlm_fma(a0, c0, -b0 * s0));
        u16 y1 = vlm_f2bf(vlm_fma(b0, c0,  a0 * s0));
        u16 y2 = vlm_f2bf(vlm_fma(a1, c1, -b1 * s1));
        u16 y3 = vlm_f2bf(vlm_fma(b1, c1,  a1 * s1));
        dst[i0] = y0; dst[i0 + 64u] = y1; dst[i1] = y2; dst[i1 + 64u] = y3;
        if (kcdst) {
            kcdst[i0] = y0; kcdst[i0 + 64u] = y1; kcdst[i1] = y2; kcdst[i1 + 64u] = y3;
        }
        return;
    }

    float inv = 1.0f;
    if (nw) {
        float sq = 0.0f;
        for (u32 i = lane; i < D; i += 32u) {
            float v = vlm_bf2f(src[i]);
            sq = vlm_fma(v, v, sq);
        }
        inv = vlm_rsqrt(vlm_div_rn(vlm_warp_sum(sq), (float)D) + eps);
    }
    for (u32 i = lane; i < half; i += 32u) {
        float x0 = vlm_bf2f(src[i]), x1 = vlm_bf2f(src[i + half]);
        if (nw) {
            x0 = vlm_bf2f(vlm_f2bf(vlm_bf2f(vlm_f2bf(x0 * inv)) * vlm_bf2f(nw[i])));
            x1 = vlm_bf2f(vlm_f2bf(vlm_bf2f(vlm_f2bf(x1 * inv)) * vlm_bf2f(nw[i + half])));
        }
        float c = cr[i], sv = sr[i];
        u16 y0 = vlm_f2bf(vlm_fma(x0, c, -x1 * sv));
        u16 y1 = vlm_f2bf(vlm_fma(x1, c,  x0 * sv));
        dst[i] = y0; dst[i + half] = y1;
        if (kcdst) { kcdst[i] = y0; kcdst[i + half] = y1; }
    }
}
#endif

static const char RT_VLM_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry vlm_patchify_rgb_bf16(\n"
    "  .param .u64 vlm_patchify_rgb_bf16_param_0,\n"
    "  .param .u64 vlm_patchify_rgb_bf16_param_1,\n"
    "  .param .u32 vlm_patchify_rgb_bf16_param_2,\n"
    "  .param .u32 vlm_patchify_rgb_bf16_param_3,\n"
    "  .param .u32 vlm_patchify_rgb_bf16_param_4,\n"
    "  .param .u32 vlm_patchify_rgb_bf16_param_5,\n"
    "  .param .u32 vlm_patchify_rgb_bf16_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<6>;\n"
    "  .reg .b32   %r<36>;\n"
    "  .reg .b64   %rd<19>;\n"
    "  ld.param.u64   %rd5, [vlm_patchify_rgb_bf16_param_0];\n"
    "  ld.param.u64   %rd6, [vlm_patchify_rgb_bf16_param_1];\n"
    "  ld.param.u32   %r10, [vlm_patchify_rgb_bf16_param_3];\n"
    "  ld.param.u32   %r11, [vlm_patchify_rgb_bf16_param_4];\n"
    "  ld.param.u32   %r15, [vlm_patchify_rgb_bf16_param_5];\n"
    "  ld.param.u32   %r12, [vlm_patchify_rgb_bf16_param_6];\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  mov.u32 %r35, %tid.x;\n"
    "  mul.lo.s32   %r3, %r11, %r11;\n"
    "  mul.lo.s32   %r4, %r3, %r15;\n"
    "  mul.lo.s32   %r5, %r4, 3;\n"
    "  setp.ge.u32   %p1, %r35, %r5;\n"
    "  @%p1 bra   $L__BB0_3;\n"
    "  div.u32   %r16, %r10, %r11;\n"
    "  div.u32   %r17, %r16, %r12;\n"
    "  mul.lo.s32   %r18, %r12, %r12;\n"
    "  div.u32   %r19, %r13, %r18;\n"
    "  mul.lo.s32   %r20, %r19, %r18;\n"
    "  sub.s32   %r21, %r13, %r20;\n"
    "  div.u32   %r22, %r19, %r17;\n"
    "  div.u32   %r23, %r21, %r12;\n"
    "  cvt.u64.u32   %rd1, %r10;\n"
    "  mad.lo.s32   %r24, %r22, %r12, %r23;\n"
    "  mul.lo.s32   %r6, %r24, %r11;\n"
    "  mul.wide.u32   %rd2, %r13, %r5;\n"
    "  mad.lo.s32   %r25, %r22, %r17, %r23;\n"
    "  sub.s32   %r26, %r19, %r25;\n"
    "  mad.lo.s32   %r7, %r26, %r12, %r21;\n"
    "  cvta.to.global.u64   %rd3, %rd5;\n"
    "  cvta.to.global.u64   %rd4, %rd6;\n"
    "$L__BB0_2:\n"
    "  div.u32   %r27, %r35, %r4;\n"
    "  mul.lo.s32   %r28, %r27, %r4;\n"
    "  sub.s32   %r29, %r35, %r28;\n"
    "  rem.u32   %r30, %r29, %r3;\n"
    "  div.u32   %r31, %r30, %r11;\n"
    "  add.s32   %r32, %r31, %r6;\n"
    "  sub.s32   %r33, %r7, %r31;\n"
    "  mad.lo.s32   %r34, %r33, %r11, %r30;\n"
    "  cvt.u64.u32   %rd7, %r32;\n"
    "  mul.lo.s64   %rd8, %rd7, %rd1;\n"
    "  cvt.u64.u32   %rd9, %r34;\n"
    "  add.s64   %rd10, %rd8, %rd9;\n"
    "  mul.lo.s64   %rd11, %rd10, 3;\n"
    "  cvt.u64.u32   %rd12, %r27;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  add.s64   %rd14, %rd3, %rd13;\n"
    "  ld.global.nc.u8   %rs2, [%rd14];\n"
    "  cvt.rn.f32.u16   %f2, %rs2;\n"
    "  mov.f32   %f3, 0f3C008081;\n"
    "  mov.f32   %f4, 0fBF800000;\n"
    "  fma.rn.f32 %f1, %f2, %f3, %f4;\n"
    "  cvt.rn.bf16.f32 %rs1, %f1;\n"
    "  cvt.u64.u32   %rd15, %r35;\n"
    "  add.s64   %rd16, %rd2, %rd15;\n"
    "  shl.b64   %rd17, %rd16, 1;\n"
    "  add.s64   %rd18, %rd4, %rd17;\n"
    "  st.global.u16   [%rd18], %rs1;\n"
    "  add.s32   %r35, %r35, 256;\n"
    "  setp.lt.u32   %p2, %r35, %r5;\n"
    "  @%p2 bra   $L__BB0_2;\n"
    "$L__BB0_3:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_add_pos_embed_bf16(\n"
    "  .param .u64 vlm_add_pos_embed_bf16_param_0,\n"
    "  .param .u64 vlm_add_pos_embed_bf16_param_1,\n"
    "  .param .u32 vlm_add_pos_embed_bf16_param_2,\n"
    "  .param .u32 vlm_add_pos_embed_bf16_param_3,\n"
    "  .param .u32 vlm_add_pos_embed_bf16_param_4,\n"
    "  .param .u32 vlm_add_pos_embed_bf16_param_5,\n"
    "  .param .u32 vlm_add_pos_embed_bf16_param_6,\n"
    "  .param .u32 vlm_add_pos_embed_bf16_param_7\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<11>;\n"
    "  .reg .f32   %f<55>;\n"
    "  .reg .b32   %r<65>;\n"
    "  .reg .b64   %rd<26>;\n"
    "  ld.param.u64   %rd6, [vlm_add_pos_embed_bf16_param_0];\n"
    "  ld.param.u64   %rd7, [vlm_add_pos_embed_bf16_param_1];\n"
    "  ld.param.u32   %r18, [vlm_add_pos_embed_bf16_param_2];\n"
    "  ld.param.u32   %r11, [vlm_add_pos_embed_bf16_param_3];\n"
    "  ld.param.u32   %r12, [vlm_add_pos_embed_bf16_param_4];\n"
    "  ld.param.u32   %r13, [vlm_add_pos_embed_bf16_param_5];\n"
    "  ld.param.u32   %r14, [vlm_add_pos_embed_bf16_param_6];\n"
    "  ld.param.u32   %r15, [vlm_add_pos_embed_bf16_param_7];\n"
    "  mov.u32 %r16, %ctaid.x;\n"
    "  mov.u32 %r64, %tid.x;\n"
    "  mul.lo.s32   %r3, %r12, %r11;\n"
    "  mul.lo.s32   %r19, %r3, %r18;\n"
    "  setp.ge.u32   %p1, %r16, %r19;\n"
    "  @%p1 bra   $L__BB1_8;\n"
    "  rem.u32   %r20, %r16, %r3;\n"
    "  mul.lo.s32   %r21, %r13, %r13;\n"
    "  div.u32   %r22, %r20, %r21;\n"
    "  mul.lo.s32   %r23, %r22, %r21;\n"
    "  sub.s32   %r24, %r20, %r23;\n"
    "  div.u32   %r25, %r12, %r13;\n"
    "  div.u32   %r26, %r22, %r25;\n"
    "  div.u32   %r27, %r24, %r13;\n"
    "  mad.lo.s32   %r4, %r26, %r13, %r27;\n"
    "  mad.lo.s32   %r28, %r26, %r25, %r27;\n"
    "  sub.s32   %r29, %r22, %r28;\n"
    "  mad.lo.s32   %r5, %r29, %r13, %r24;\n"
    "  add.s32   %r6, %r14, -1;\n"
    "  cvt.rn.f32.u32   %f1, %r6;\n"
    "  setp.lt.u32   %p2, %r11, 2;\n"
    "  mov.f32   %f54, 0f00000000;\n"
    "  mov.f32   %f53, %f54;\n"
    "  @%p2 bra   $L__BB1_3;\n"
    "  cvt.rn.f32.u32   %f11, %r4;\n"
    "  mul.f32   %f12, %f1, %f11;\n"
    "  add.s32   %r30, %r11, -1;\n"
    "  cvt.rn.f32.u32   %f13, %r30;\n"
    "  div.rn.f32   %f53, %f12, %f13;\n"
    "$L__BB1_3:\n"
    "  setp.lt.u32   %p3, %r12, 2;\n"
    "  @%p3 bra   $L__BB1_5;\n"
    "  cvt.rn.f32.u32   %f15, %r5;\n"
    "  mul.f32   %f16, %f1, %f15;\n"
    "  add.s32   %r31, %r12, -1;\n"
    "  cvt.rn.f32.u32   %f17, %r31;\n"
    "  div.rn.f32   %f54, %f16, %f17;\n"
    "$L__BB1_5:\n"
    "  cvt.rzi.u32.f32   %r36, %f53;\n"
    "  setp.lt.u32   %p4, %r36, %r14;\n"
    "  selp.b32   %r7, %r36, %r6, %p4;\n"
    "  cvt.rzi.u32.f32   %r37, %f54;\n"
    "  setp.lt.u32   %p5, %r37, %r14;\n"
    "  selp.b32   %r8, %r37, %r6, %p5;\n"
    "  cvt.rn.f32.u32   %f26, %r7;\n"
    "  sub.f32   %f27, %f53, %f26;\n"
    "  cvt.rn.f32.u32   %f28, %r8;\n"
    "  sub.f32   %f29, %f54, %f28;\n"
    "  mov.f32   %f30, 0f3F800000;\n"
    "  sub.f32   %f31, %f30, %f27;\n"
    "  sub.f32   %f32, %f30, %f29;\n"
    "  mul.f32   %f18, %f31, %f32;\n"
    "  cvt.rn.bf16.f32 %rs1, %f18;\n"
    "  cvt.u32.u16   %r38, %rs1;\n"
    "  shl.b32   %r32, %r38, 16;\n"
    "  mov.b32 %f19, %r32;\n"
    "  mul.f32   %f20, %f31, %f29;\n"
    "  cvt.rn.bf16.f32 %rs2, %f20;\n"
    "  cvt.u32.u16   %r39, %rs2;\n"
    "  shl.b32   %r33, %r39, 16;\n"
    "  mov.b32 %f21, %r33;\n"
    "  mul.f32   %f22, %f27, %f32;\n"
    "  cvt.rn.bf16.f32 %rs3, %f22;\n"
    "  cvt.u32.u16   %r40, %rs3;\n"
    "  shl.b32   %r34, %r40, 16;\n"
    "  mov.b32 %f23, %r34;\n"
    "  mul.f32   %f24, %f27, %f29;\n"
    "  cvt.rn.bf16.f32 %rs4, %f24;\n"
    "  cvt.u32.u16   %r41, %rs4;\n"
    "  shl.b32   %r35, %r41, 16;\n"
    "  mov.b32 %f25, %r35;\n"
    "  setp.ge.u32   %p6, %r64, %r15;\n"
    "  @%p6 bra   $L__BB1_8;\n"
    "  add.s32   %r42, %r7, 1;\n"
    "  add.s32   %r43, %r8, 1;\n"
    "  setp.lt.u32   %p7, %r43, %r14;\n"
    "  selp.b32   %r44, %r43, %r6, %p7;\n"
    "  mul.lo.s32   %r45, %r7, %r14;\n"
    "  setp.lt.u32   %p8, %r42, %r14;\n"
    "  selp.b32   %r46, %r42, %r6, %p8;\n"
    "  mul.lo.s32   %r47, %r46, %r14;\n"
    "  mul.wide.u32   %rd1, %r16, %r15;\n"
    "  add.s32   %r48, %r47, %r44;\n"
    "  mul.wide.u32   %rd2, %r48, %r15;\n"
    "  add.s32   %r49, %r47, %r8;\n"
    "  mul.wide.u32   %rd3, %r49, %r15;\n"
    "  add.s32   %r50, %r44, %r45;\n"
    "  mul.wide.u32   %rd4, %r50, %r15;\n"
    "  add.s32   %r51, %r45, %r8;\n"
    "  mul.wide.u32   %rd5, %r51, %r15;\n"
    "  cvta.to.global.u64   %rd10, %rd7;\n"
    "  cvta.to.global.u64   %rd23, %rd6;\n"
    "$L__BB1_7:\n"
    "  cvt.u64.u32   %rd8, %r64;\n"
    "  add.s64   %rd9, %rd5, %rd8;\n"
    "  shl.b64   %rd11, %rd9, 1;\n"
    "  add.s64   %rd12, %rd10, %rd11;\n"
    "  ld.global.nc.u16   %rs7, [%rd12];\n"
    "  cvt.u32.u16   %r58, %rs7;\n"
    "  shl.b32   %r52, %r58, 16;\n"
    "  mov.b32 %f33, %r52;\n"
    "  add.s64   %rd13, %rd4, %rd8;\n"
    "  shl.b64   %rd14, %rd13, 1;\n"
    "  add.s64   %rd15, %rd10, %rd14;\n"
    "  ld.global.nc.u16   %rs8, [%rd15];\n"
    "  cvt.u32.u16   %r59, %rs8;\n"
    "  shl.b32   %r53, %r59, 16;\n"
    "  mov.b32 %f34, %r53;\n"
    "  add.s64   %rd16, %rd3, %rd8;\n"
    "  shl.b64   %rd17, %rd16, 1;\n"
    "  add.s64   %rd18, %rd10, %rd17;\n"
    "  ld.global.nc.u16   %rs9, [%rd18];\n"
    "  cvt.u32.u16   %r60, %rs9;\n"
    "  shl.b32   %r54, %r60, 16;\n"
    "  mov.b32 %f35, %r54;\n"
    "  add.s64   %rd19, %rd2, %rd8;\n"
    "  shl.b64   %rd20, %rd19, 1;\n"
    "  add.s64   %rd21, %rd10, %rd20;\n"
    "  ld.global.nc.u16   %rs10, [%rd21];\n"
    "  cvt.u32.u16   %r61, %rs10;\n"
    "  shl.b32   %r55, %r61, 16;\n"
    "  mov.b32 %f36, %r55;\n"
    "  mul.f32   %f40, %f25, %f36;\n"
    "  fma.rn.f32 %f37, %f35, %f23, %f40;\n"
    "  fma.rn.f32 %f41, %f34, %f21, %f37;\n"
    "  fma.rn.f32 %f45, %f33, %f19, %f41;\n"
    "  add.s64   %rd22, %rd1, %rd8;\n"
    "  shl.b64   %rd24, %rd22, 1;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  ld.global.u16   %r62, [%rd25];\n"
    "  shl.b32   %r56, %r62, 16;\n"
    "  mov.b32 %f49, %r56;\n"
    "  cvt.rn.bf16.f32 %rs5, %f45;\n"
    "  cvt.u32.u16   %r63, %rs5;\n"
    "  shl.b32   %r57, %r63, 16;\n"
    "  mov.b32 %f51, %r57;\n"
    "  add.f32   %f52, %f49, %f51;\n"
    "  cvt.rn.bf16.f32 %rs6, %f52;\n"
    "  st.global.u16   [%rd25], %rs6;\n"
    "  add.s32   %r64, %r64, 256;\n"
    "  setp.lt.u32   %p9, %r64, %r15;\n"
    "  @%p9 bra   $L__BB1_7;\n"
    "$L__BB1_8:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_vit_qkv_rope_pad_bf16(\n"
    "  .param .u64 vlm_vit_qkv_rope_pad_bf16_param_0,\n"
    "  .param .u64 vlm_vit_qkv_rope_pad_bf16_param_1,\n"
    "  .param .u64 vlm_vit_qkv_rope_pad_bf16_param_2,\n"
    "  .param .u64 vlm_vit_qkv_rope_pad_bf16_param_3,\n"
    "  .param .u64 vlm_vit_qkv_rope_pad_bf16_param_4,\n"
    "  .param .u64 vlm_vit_qkv_rope_pad_bf16_param_5,\n"
    "  .param .u32 vlm_vit_qkv_rope_pad_bf16_param_6,\n"
    "  .param .u32 vlm_vit_qkv_rope_pad_bf16_param_7,\n"
    "  .param .u32 vlm_vit_qkv_rope_pad_bf16_param_8,\n"
    "  .param .u32 vlm_vit_qkv_rope_pad_bf16_param_9\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b16   %rs<15>;\n"
    "  .reg .f32   %f<33>;\n"
    "  .reg .b32   %r<35>;\n"
    "  .reg .b64   %rd<78>;\n"
    "  ld.param.u64   %rd13, [vlm_vit_qkv_rope_pad_bf16_param_0];\n"
    "  ld.param.u64   %rd18, [vlm_vit_qkv_rope_pad_bf16_param_1];\n"
    "  ld.param.u64   %rd14, [vlm_vit_qkv_rope_pad_bf16_param_2];\n"
    "  ld.param.u64   %rd15, [vlm_vit_qkv_rope_pad_bf16_param_3];\n"
    "  ld.param.u64   %rd16, [vlm_vit_qkv_rope_pad_bf16_param_4];\n"
    "  ld.param.u64   %rd17, [vlm_vit_qkv_rope_pad_bf16_param_5];\n"
    "  ld.param.u32   %r5, [vlm_vit_qkv_rope_pad_bf16_param_6];\n"
    "  ld.param.u32   %r6, [vlm_vit_qkv_rope_pad_bf16_param_7];\n"
    "  ld.param.u32   %r7, [vlm_vit_qkv_rope_pad_bf16_param_8];\n"
    "  ld.param.u32   %r8, [vlm_vit_qkv_rope_pad_bf16_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd18;\n"
    "  mov.u32 %r9, %ctaid.x;\n"
    "  mov.u32 %r10, %ctaid.y;\n"
    "  mov.u32 %r11, %tid.x;\n"
    "  setp.ge.u32   %p1, %r9, %r5;\n"
    "  setp.ge.u32   %p2, %r10, %r6;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.ge.u32   %p4, %r11, %r8;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB2_6;\n"
    "  cvt.u64.u32   %rd2, %r10;\n"
    "  mul.wide.u32   %rd19, %r10, %r5;\n"
    "  cvt.u64.u32   %rd3, %r9;\n"
    "  add.s64   %rd20, %rd19, %rd3;\n"
    "  cvt.u64.u32   %rd21, %r8;\n"
    "  mul.lo.s64   %rd22, %rd20, %rd21;\n"
    "  cvt.u64.u32   %rd4, %r11;\n"
    "  add.s64   %rd5, %rd22, %rd4;\n"
    "  cvta.to.global.u64   %rd23, %rd15;\n"
    "  shl.b64   %rd24, %rd5, 1;\n"
    "  add.s64   %rd6, %rd23, %rd24;\n"
    "  cvta.to.global.u64   %rd25, %rd16;\n"
    "  add.s64   %rd7, %rd25, %rd24;\n"
    "  cvta.to.global.u64   %rd26, %rd17;\n"
    "  add.s64   %rd8, %rd26, %rd24;\n"
    "  setp.lt.u32   %p6, %r11, %r7;\n"
    "  @%p6 bra   $L__BB2_3;\n"
    "  bra.uni   $L__BB2_2;\n"
    "$L__BB2_3:\n"
    "  cvta.to.global.u64   %rd27, %rd13;\n"
    "  mul.lo.s32   %r12, %r7, %r6;\n"
    "  mul.lo.s32   %r13, %r12, 3;\n"
    "  cvt.u64.u32   %rd28, %r13;\n"
    "  mul.lo.s64   %rd29, %rd3, %rd28;\n"
    "  cvt.u64.u32   %rd30, %r7;\n"
    "  mul.lo.s64   %rd31, %rd2, %rd30;\n"
    "  add.s64   %rd9, %rd31, %rd29;\n"
    "  mad.lo.s32   %r14, %r10, %r7, %r12;\n"
    "  cvt.u64.u32   %rd32, %r14;\n"
    "  add.s64   %rd10, %rd29, %rd32;\n"
    "  add.s32   %r15, %r14, %r12;\n"
    "  cvt.u64.u32   %rd33, %r15;\n"
    "  add.s64   %rd34, %rd29, %rd4;\n"
    "  add.s64   %rd35, %rd34, %rd33;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd27, %rd36;\n"
    "  ld.global.nc.u16   %rs2, [%rd37];\n"
    "  st.global.u16   [%rd8], %rs2;\n"
    "  shr.u32   %r4, %r7, 1;\n"
    "  setp.lt.u32   %p7, %r11, %r4;\n"
    "  add.s64   %rd38, %rd9, %rd4;\n"
    "  shl.b64   %rd39, %rd38, 1;\n"
    "  add.s64   %rd11, %rd27, %rd39;\n"
    "  add.s64   %rd40, %rd10, %rd4;\n"
    "  shl.b64   %rd41, %rd40, 1;\n"
    "  add.s64   %rd12, %rd27, %rd41;\n"
    "  @%p7 bra   $L__BB2_5;\n"
    "  bra.uni   $L__BB2_4;\n"
    "$L__BB2_5:\n"
    "  cvt.u64.u32   %rd60, %r4;\n"
    "  mul.lo.s64   %rd61, %rd3, %rd60;\n"
    "  add.s64   %rd62, %rd61, %rd4;\n"
    "  shl.b64   %rd63, %rd62, 2;\n"
    "  add.s64   %rd64, %rd1, %rd63;\n"
    "  ld.global.nc.f32   %f22, [%rd64];\n"
    "  cvta.to.global.u64   %rd65, %rd14;\n"
    "  add.s64   %rd66, %rd65, %rd63;\n"
    "  ld.global.nc.f32   %f30, [%rd66];\n"
    "  ld.global.nc.u16   %rs11, [%rd11];\n"
    "  cvt.u32.u16   %r30, %rs11;\n"
    "  shl.b32   %r25, %r30, 16;\n"
    "  mov.b32 %f16, %r25;\n"
    "  add.s32   %r31, %r11, %r4;\n"
    "  cvt.u64.u32   %rd67, %r31;\n"
    "  add.s64   %rd68, %rd9, %rd67;\n"
    "  shl.b64   %rd70, %rd68, 1;\n"
    "  add.s64   %rd71, %rd27, %rd70;\n"
    "  ld.global.nc.u16   %rs12, [%rd71];\n"
    "  cvt.u32.u16   %r32, %rs12;\n"
    "  shl.b32   %r26, %r32, 16;\n"
    "  mov.b32 %f17, %r26;\n"
    "  ld.global.nc.u16   %rs13, [%rd12];\n"
    "  cvt.u32.u16   %r33, %rs13;\n"
    "  shl.b32   %r27, %r33, 16;\n"
    "  mov.b32 %f18, %r27;\n"
    "  add.s64   %rd72, %rd10, %rd67;\n"
    "  shl.b64   %rd73, %rd72, 1;\n"
    "  add.s64   %rd74, %rd27, %rd73;\n"
    "  ld.global.nc.u16   %rs14, [%rd74];\n"
    "  cvt.u32.u16   %r34, %rs14;\n"
    "  shl.b32   %r28, %r34, 16;\n"
    "  mov.b32 %f19, %r28;\n"
    "  mul.f32   %f31, %f30, %f17;\n"
    "  neg.f32   %f23, %f31;\n"
    "  fma.rn.f32 %f20, %f16, %f22, %f23;\n"
    "  cvt.rn.bf16.f32 %rs9, %f20;\n"
    "  st.global.u16   [%rd6], %rs9;\n"
    "  mul.f32   %f32, %f30, %f19;\n"
    "  neg.f32   %f28, %f32;\n"
    "  fma.rn.f32 %f25, %f18, %f22, %f28;\n"
    "  cvt.rn.bf16.f32 %rs10, %f25;\n"
    "  st.global.u16   [%rd7], %rs10;\n"
    "  bra.uni   $L__BB2_6;\n"
    "$L__BB2_2:\n"
    "  mov.u16   %rs1, 0;\n"
    "  st.global.u16   [%rd6], %rs1;\n"
    "  st.global.u16   [%rd7], %rs1;\n"
    "  st.global.u16   [%rd8], %rs1;\n"
    "  bra.uni   $L__BB2_6;\n"
    "$L__BB2_4:\n"
    "  sub.s32   %r20, %r11, %r4;\n"
    "  cvt.u64.u32   %rd42, %r4;\n"
    "  mul.lo.s64   %rd43, %rd3, %rd42;\n"
    "  cvt.u64.u32   %rd44, %r20;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  shl.b64   %rd46, %rd45, 2;\n"
    "  add.s64   %rd47, %rd1, %rd46;\n"
    "  ld.global.nc.f32   %f7, [%rd47];\n"
    "  cvta.to.global.u64   %rd48, %rd14;\n"
    "  add.s64   %rd49, %rd48, %rd46;\n"
    "  ld.global.nc.f32   %f15, [%rd49];\n"
    "  add.s64   %rd50, %rd9, %rd44;\n"
    "  shl.b64   %rd52, %rd50, 1;\n"
    "  add.s64   %rd53, %rd27, %rd52;\n"
    "  ld.global.nc.u16   %rs5, [%rd53];\n"
    "  cvt.u32.u16   %r21, %rs5;\n"
    "  shl.b32   %r16, %r21, 16;\n"
    "  mov.b32 %f1, %r16;\n"
    "  ld.global.nc.u16   %rs6, [%rd11];\n"
    "  cvt.u32.u16   %r22, %rs6;\n"
    "  shl.b32   %r17, %r22, 16;\n"
    "  mov.b32 %f2, %r17;\n"
    "  add.s64   %rd54, %rd10, %rd44;\n"
    "  shl.b64   %rd55, %rd54, 1;\n"
    "  add.s64   %rd56, %rd27, %rd55;\n"
    "  ld.global.nc.u16   %rs7, [%rd56];\n"
    "  cvt.u32.u16   %r23, %rs7;\n"
    "  shl.b32   %r18, %r23, 16;\n"
    "  mov.b32 %f3, %r18;\n"
    "  ld.global.nc.u16   %rs8, [%rd12];\n"
    "  cvt.u32.u16   %r24, %rs8;\n"
    "  shl.b32   %r19, %r24, 16;\n"
    "  mov.b32 %f4, %r19;\n"
    "  mul.f32   %f8, %f15, %f1;\n"
    "  fma.rn.f32 %f5, %f2, %f7, %f8;\n"
    "  cvt.rn.bf16.f32 %rs3, %f5;\n"
    "  st.global.u16   [%rd6], %rs3;\n"
    "  mul.f32   %f13, %f15, %f3;\n"
    "  fma.rn.f32 %f10, %f4, %f7, %f13;\n"
    "  cvt.rn.bf16.f32 %rs4, %f10;\n"
    "  st.global.u16   [%rd7], %rs4;\n"
    "$L__BB2_6:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_vit_attn_unpad_bf16(\n"
    "  .param .u64 vlm_vit_attn_unpad_bf16_param_0,\n"
    "  .param .u64 vlm_vit_attn_unpad_bf16_param_1,\n"
    "  .param .u32 vlm_vit_attn_unpad_bf16_param_2,\n"
    "  .param .u32 vlm_vit_attn_unpad_bf16_param_3,\n"
    "  .param .u32 vlm_vit_attn_unpad_bf16_param_4,\n"
    "  .param .u32 vlm_vit_attn_unpad_bf16_param_5\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .b32   %r<12>;\n"
    "  .reg .b64   %rd<20>;\n"
    "  ld.param.u64   %rd1, [vlm_vit_attn_unpad_bf16_param_0];\n"
    "  ld.param.u64   %rd2, [vlm_vit_attn_unpad_bf16_param_1];\n"
    "  ld.param.u32   %r4, [vlm_vit_attn_unpad_bf16_param_2];\n"
    "  ld.param.u32   %r5, [vlm_vit_attn_unpad_bf16_param_3];\n"
    "  ld.param.u32   %r6, [vlm_vit_attn_unpad_bf16_param_4];\n"
    "  ld.param.u32   %r7, [vlm_vit_attn_unpad_bf16_param_5];\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  mov.u32 %r9, %ctaid.y;\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  setp.ge.u32   %p1, %r8, %r4;\n"
    "  setp.ge.u32   %p2, %r9, %r5;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  setp.ge.u32   %p4, %r10, %r6;\n"
    "  or.pred    %p5, %p3, %p4;\n"
    "  @%p5 bra   $L__BB3_2;\n"
    "  cvta.to.global.u64   %rd3, %rd1;\n"
    "  mul.wide.u32   %rd4, %r9, %r4;\n"
    "  cvt.u64.u32   %rd5, %r8;\n"
    "  add.s64   %rd6, %rd4, %rd5;\n"
    "  cvt.u64.u32   %rd7, %r7;\n"
    "  mul.lo.s64   %rd8, %rd6, %rd7;\n"
    "  cvt.u64.u32   %rd9, %r10;\n"
    "  add.s64   %rd10, %rd8, %rd9;\n"
    "  shl.b64   %rd11, %rd10, 1;\n"
    "  add.s64   %rd12, %rd3, %rd11;\n"
    "  ld.global.nc.u16   %rs1, [%rd12];\n"
    "  mul.lo.s32   %r11, %r6, %r5;\n"
    "  mul.wide.u32   %rd13, %r8, %r11;\n"
    "  mul.wide.u32   %rd14, %r9, %r6;\n"
    "  add.s64   %rd15, %rd14, %rd13;\n"
    "  add.s64   %rd16, %rd15, %rd9;\n"
    "  cvta.to.global.u64   %rd17, %rd2;\n"
    "  shl.b64   %rd18, %rd16, 1;\n"
    "  add.s64   %rd19, %rd17, %rd18;\n"
    "  st.global.u16   [%rd19], %rs1;\n"
    "$L__BB3_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_mrope_gather(\n"
    "  .param .u64 vlm_mrope_gather_param_0,\n"
    "  .param .u64 vlm_mrope_gather_param_1,\n"
    "  .param .u64 vlm_mrope_gather_param_2,\n"
    "  .param .u64 vlm_mrope_gather_param_3,\n"
    "  .param .u64 vlm_mrope_gather_param_4,\n"
    "  .param .u32 vlm_mrope_gather_param_5,\n"
    "  .param .u32 vlm_mrope_gather_param_6,\n"
    "  .param .u32 vlm_mrope_gather_param_7,\n"
    "  .param .u32 vlm_mrope_gather_param_8,\n"
    "  .param .u32 vlm_mrope_gather_param_9\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<11>;\n"
    "  .reg .f32   %f<3>;\n"
    "  .reg .b32   %r<21>;\n"
    "  .reg .b64   %rd<34>;\n"
    "  ld.param.u64   %rd9, [vlm_mrope_gather_param_0];\n"
    "  ld.param.u64   %rd10, [vlm_mrope_gather_param_1];\n"
    "  ld.param.u64   %rd11, [vlm_mrope_gather_param_2];\n"
    "  ld.param.u64   %rd12, [vlm_mrope_gather_param_3];\n"
    "  ld.param.u64   %rd13, [vlm_mrope_gather_param_4];\n"
    "  ld.param.u32   %r8, [vlm_mrope_gather_param_5];\n"
    "  ld.param.u32   %r9, [vlm_mrope_gather_param_6];\n"
    "  ld.param.u32   %r10, [vlm_mrope_gather_param_7];\n"
    "  ld.param.u32   %r11, [vlm_mrope_gather_param_8];\n"
    "  ld.param.u32   %r12, [vlm_mrope_gather_param_9];\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  mov.u32 %r20, %tid.x;\n"
    "  setp.ge.u32   %p1, %r13, %r8;\n"
    "  @%p1 bra   $L__BB4_4;\n"
    "  setp.ge.u32   %p2, %r20, %r9;\n"
    "  @%p2 bra   $L__BB4_4;\n"
    "  cvt.u64.u32   %rd1, %r8;\n"
    "  add.s32   %r3, %r10, -1;\n"
    "  cvt.u64.u32   %rd2, %r9;\n"
    "  cvt.u64.u32   %rd3, %r13;\n"
    "  mul.wide.u32   %rd4, %r13, %r9;\n"
    "  cvta.to.global.u64   %rd5, %rd13;\n"
    "  cvta.to.global.u64   %rd6, %rd11;\n"
    "  cvta.to.global.u64   %rd7, %rd10;\n"
    "  cvta.to.global.u64   %rd8, %rd9;\n"
    "  mul.lo.s32   %r4, %r12, 3;\n"
    "  mul.lo.s32   %r5, %r11, 3;\n"
    "  cvta.to.global.u64   %rd29, %rd12;\n"
    "$L__BB4_3:\n"
    "  mul.wide.u32   %rd14, %r20, -1431655765;\n"
    "  shr.u64   %rd15, %rd14, 33;\n"
    "  cvt.u32.u64   %r15, %rd15;\n"
    "  mad.lo.s32   %r16, %r15, -3, %r20;\n"
    "  setp.eq.s32   %p3, %r16, 1;\n"
    "  setp.lt.u32   %p4, %r20, %r5;\n"
    "  and.pred    %p5, %p4, %p3;\n"
    "  setp.eq.s32   %p6, %r16, 2;\n"
    "  setp.lt.u32   %p7, %r20, %r4;\n"
    "  and.pred    %p8, %p7, %p6;\n"
    "  selp.b64   %rd16, 2, 0, %p8;\n"
    "  selp.b64   %rd17, 1, %rd16, %p5;\n"
    "  mul.lo.s64   %rd18, %rd17, %rd1;\n"
    "  add.s64   %rd19, %rd18, %rd3;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd8, %rd20;\n"
    "  ld.global.nc.u32   %r17, [%rd21];\n"
    "  max.s32   %r18, %r17, 0;\n"
    "  setp.lt.u32   %p9, %r18, %r10;\n"
    "  selp.b32   %r19, %r18, %r3, %p9;\n"
    "  cvt.u64.u32   %rd22, %r19;\n"
    "  mul.lo.s64   %rd23, %rd22, %rd2;\n"
    "  cvt.u64.u32   %rd24, %r20;\n"
    "  add.s64   %rd25, %rd23, %rd24;\n"
    "  shl.b64   %rd26, %rd25, 2;\n"
    "  add.s64   %rd27, %rd7, %rd26;\n"
    "  ld.global.nc.f32   %f1, [%rd27];\n"
    "  add.s64   %rd28, %rd4, %rd24;\n"
    "  shl.b64   %rd30, %rd28, 2;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  st.global.f32   [%rd31], %f1;\n"
    "  add.s64   %rd32, %rd6, %rd26;\n"
    "  ld.global.nc.f32   %f2, [%rd32];\n"
    "  add.s64   %rd33, %rd5, %rd30;\n"
    "  st.global.f32   [%rd33], %f2;\n"
    "  add.s32   %r20, %r20, 128;\n"
    "  setp.lt.u32   %p10, %r20, %r9;\n"
    "  @%p10 bra   $L__BB4_3;\n"
    "$L__BB4_4:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_scatter_bf16(\n"
    "  .param .u64 vlm_scatter_bf16_param_0,\n"
    "  .param .u64 vlm_scatter_bf16_param_1,\n"
    "  .param .u64 vlm_scatter_bf16_param_2,\n"
    "  .param .u32 vlm_scatter_bf16_param_3,\n"
    "  .param .u32 vlm_scatter_bf16_param_4,\n"
    "  .param .u32 vlm_scatter_bf16_param_5,\n"
    "  .param .u32 vlm_scatter_bf16_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<20>;\n"
    "  .reg .b64   %rd<29>;\n"
    "  ld.param.u64   %rd8, [vlm_scatter_bf16_param_0];\n"
    "  ld.param.u64   %rd9, [vlm_scatter_bf16_param_1];\n"
    "  ld.param.u64   %rd10, [vlm_scatter_bf16_param_2];\n"
    "  ld.param.u32   %r13, [vlm_scatter_bf16_param_3];\n"
    "  ld.param.u32   %r8, [vlm_scatter_bf16_param_4];\n"
    "  ld.param.u32   %r9, [vlm_scatter_bf16_param_5];\n"
    "  ld.param.u32   %r10, [vlm_scatter_bf16_param_6];\n"
    "  mov.u32 %r11, %ctaid.x;\n"
    "  mov.u32 %r18, %tid.x;\n"
    "  setp.ge.u32   %p1, %r11, %r13;\n"
    "  @%p1 bra   $L__BB5_9;\n"
    "  cvta.to.global.u64   %rd11, %rd10;\n"
    "  cvt.u64.u32   %rd1, %r11;\n"
    "  mul.wide.u32   %rd12, %r11, 4;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  ld.global.nc.u32   %r3, [%rd13];\n"
    "  setp.lt.s32   %p2, %r3, 0;\n"
    "  setp.ge.u32   %p3, %r3, %r8;\n"
    "  or.pred    %p4, %p2, %p3;\n"
    "  @%p4 bra   $L__BB5_9;\n"
    "  cvt.u64.u32   %rd14, %r9;\n"
    "  mul.wide.u32   %rd2, %r3, %r9;\n"
    "  mul.lo.s64   %rd3, %rd1, %rd14;\n"
    "  setp.eq.s32   %p5, %r10, 0;\n"
    "  @%p5 bra   $L__BB5_6;\n"
    "  setp.ge.u32   %p6, %r18, %r9;\n"
    "  @%p6 bra   $L__BB5_9;\n"
    "  cvta.to.global.u64   %rd4, %rd9;\n"
    "  cvta.to.global.u64   %rd5, %rd8;\n"
    "$L__BB5_5:\n"
    "  cvt.u64.u32   %rd15, %r18;\n"
    "  add.s64   %rd16, %rd2, %rd15;\n"
    "  shl.b64   %rd17, %rd16, 1;\n"
    "  add.s64   %rd18, %rd5, %rd17;\n"
    "  ld.global.u16   %r16, [%rd18];\n"
    "  shl.b32   %r14, %r16, 16;\n"
    "  mov.b32 %f1, %r14;\n"
    "  add.s64   %rd19, %rd3, %rd15;\n"
    "  shl.b64   %rd20, %rd19, 1;\n"
    "  add.s64   %rd21, %rd4, %rd20;\n"
    "  ld.global.nc.u16   %rs2, [%rd21];\n"
    "  cvt.u32.u16   %r17, %rs2;\n"
    "  shl.b32   %r15, %r17, 16;\n"
    "  mov.b32 %f2, %r15;\n"
    "  add.f32   %f3, %f1, %f2;\n"
    "  cvt.rn.bf16.f32 %rs1, %f3;\n"
    "  st.global.u16   [%rd18], %rs1;\n"
    "  add.s32   %r18, %r18, 256;\n"
    "  setp.lt.u32   %p7, %r18, %r9;\n"
    "  @%p7 bra   $L__BB5_5;\n"
    "  bra.uni   $L__BB5_9;\n"
    "$L__BB5_6:\n"
    "  setp.ge.u32   %p8, %r18, %r9;\n"
    "  @%p8 bra   $L__BB5_9;\n"
    "  cvta.to.global.u64   %rd6, %rd9;\n"
    "  cvta.to.global.u64   %rd7, %rd8;\n"
    "$L__BB5_8:\n"
    "  cvt.u64.u32   %rd22, %r18;\n"
    "  add.s64   %rd23, %rd3, %rd22;\n"
    "  shl.b64   %rd24, %rd23, 1;\n"
    "  add.s64   %rd25, %rd6, %rd24;\n"
    "  ld.global.nc.u16   %rs3, [%rd25];\n"
    "  add.s64   %rd26, %rd2, %rd22;\n"
    "  shl.b64   %rd27, %rd26, 1;\n"
    "  add.s64   %rd28, %rd7, %rd27;\n"
    "  st.global.u16   [%rd28], %rs3;\n"
    "  add.s32   %r18, %r18, 256;\n"
    "  setp.lt.u32   %p9, %r18, %r9;\n"
    "  @%p9 bra   $L__BB5_8;\n"
    "$L__BB5_9:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_rope_gather_delta(\n"
    "  .param .u64 vlm_rope_gather_delta_param_0,\n"
    "  .param .u64 vlm_rope_gather_delta_param_1,\n"
    "  .param .u64 vlm_rope_gather_delta_param_2,\n"
    "  .param .u64 vlm_rope_gather_delta_param_3,\n"
    "  .param .u64 vlm_rope_gather_delta_param_4,\n"
    "  .param .u64 vlm_rope_gather_delta_param_5,\n"
    "  .param .u32 vlm_rope_gather_delta_param_6,\n"
    "  .param .u32 vlm_rope_gather_delta_param_7,\n"
    "  .param .u32 vlm_rope_gather_delta_param_8\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<5>;\n"
    "  .reg .f32   %f<3>;\n"
    "  .reg .b32   %r<17>;\n"
    "  .reg .b64   %rd<27>;\n"
    "  ld.param.u64   %rd6, [vlm_rope_gather_delta_param_0];\n"
    "  ld.param.u64   %rd7, [vlm_rope_gather_delta_param_1];\n"
    "  ld.param.u64   %rd8, [vlm_rope_gather_delta_param_2];\n"
    "  ld.param.u64   %rd9, [vlm_rope_gather_delta_param_3];\n"
    "  ld.param.u64   %rd10, [vlm_rope_gather_delta_param_4];\n"
    "  ld.param.u64   %rd11, [vlm_rope_gather_delta_param_5];\n"
    "  ld.param.u32   %r9, [vlm_rope_gather_delta_param_6];\n"
    "  ld.param.u32   %r5, [vlm_rope_gather_delta_param_7];\n"
    "  ld.param.u32   %r6, [vlm_rope_gather_delta_param_8];\n"
    "  mov.u32 %r7, %ctaid.x;\n"
    "  mov.u32 %r16, %tid.x;\n"
    "  setp.ge.u32   %p1, %r7, %r9;\n"
    "  @%p1 bra   $L__BB6_4;\n"
    "  setp.ge.u32   %p2, %r16, %r5;\n"
    "  @%p2 bra   $L__BB6_4;\n"
    "  cvta.to.global.u64   %rd12, %rd7;\n"
    "  mul.wide.u32   %rd13, %r7, 4;\n"
    "  add.s64   %rd14, %rd12, %rd13;\n"
    "  ld.global.nc.u32   %r10, [%rd14];\n"
    "  cvta.to.global.u64   %rd15, %rd6;\n"
    "  add.s64   %rd16, %rd15, %rd13;\n"
    "  ld.global.nc.u32   %r11, [%rd16];\n"
    "  add.s32   %r12, %r10, %r11;\n"
    "  max.s32   %r13, %r12, 0;\n"
    "  add.s32   %r14, %r6, -1;\n"
    "  setp.lt.u32   %p3, %r13, %r6;\n"
    "  selp.b32   %r15, %r13, %r14, %p3;\n"
    "  mul.wide.u32   %rd1, %r15, %r5;\n"
    "  mul.wide.u32   %rd2, %r7, %r5;\n"
    "  cvta.to.global.u64   %rd3, %rd9;\n"
    "  cvta.to.global.u64   %rd4, %rd11;\n"
    "  cvta.to.global.u64   %rd5, %rd8;\n"
    "  cvta.to.global.u64   %rd22, %rd10;\n"
    "$L__BB6_3:\n"
    "  cvt.u64.u32   %rd17, %r16;\n"
    "  add.s64   %rd18, %rd1, %rd17;\n"
    "  shl.b64   %rd19, %rd18, 2;\n"
    "  add.s64   %rd20, %rd5, %rd19;\n"
    "  ld.global.nc.f32   %f1, [%rd20];\n"
    "  add.s64   %rd21, %rd2, %rd17;\n"
    "  shl.b64   %rd23, %rd21, 2;\n"
    "  add.s64   %rd24, %rd22, %rd23;\n"
    "  st.global.f32   [%rd24], %f1;\n"
    "  add.s64   %rd25, %rd3, %rd19;\n"
    "  ld.global.nc.f32   %f2, [%rd25];\n"
    "  add.s64   %rd26, %rd4, %rd23;\n"
    "  st.global.f32   [%rd26], %f2;\n"
    "  add.s32   %r16, %r16, 128;\n"
    "  setp.lt.u32   %p4, %r16, %r5;\n"
    "  @%p4 bra   $L__BB6_3;\n"
    "$L__BB6_4:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_add_bf16(\n"
    "  .param .u64 vlm_add_bf16_param_0,\n"
    "  .param .u64 vlm_add_bf16_param_1,\n"
    "  .param .u64 vlm_add_bf16_param_2,\n"
    "  .param .u32 vlm_add_bf16_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<10>;\n"
    "  .reg .b64   %rd<11>;\n"
    "  ld.param.u64   %rd1, [vlm_add_bf16_param_0];\n"
    "  ld.param.u64   %rd2, [vlm_add_bf16_param_1];\n"
    "  ld.param.u64   %rd3, [vlm_add_bf16_param_2];\n"
    "  ld.param.u32   %r4, [vlm_add_bf16_param_3];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  shl.b32   %r5, %r2, 8;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  add.s32   %r1, %r5, %r3;\n"
    "  setp.ge.u32   %p1, %r1, %r4;\n"
    "  @%p1 bra   $L__BB7_2;\n"
    "  cvta.to.global.u64   %rd4, %rd1;\n"
    "  mul.wide.u32   %rd5, %r1, 2;\n"
    "  add.s64   %rd6, %rd4, %rd5;\n"
    "  ld.global.nc.u16   %rs2, [%rd6];\n"
    "  cvt.u32.u16   %r8, %rs2;\n"
    "  shl.b32   %r6, %r8, 16;\n"
    "  mov.b32 %f1, %r6;\n"
    "  cvta.to.global.u64   %rd7, %rd2;\n"
    "  add.s64   %rd8, %rd7, %rd5;\n"
    "  ld.global.nc.u16   %rs3, [%rd8];\n"
    "  cvt.u32.u16   %r9, %rs3;\n"
    "  shl.b32   %r7, %r9, 16;\n"
    "  mov.b32 %f2, %r7;\n"
    "  add.f32   %f3, %f1, %f2;\n"
    "  cvt.rn.bf16.f32 %rs1, %f3;\n"
    "  cvta.to.global.u64   %rd9, %rd3;\n"
    "  add.s64   %rd10, %rd9, %rd5;\n"
    "  st.global.u16   [%rd10], %rs1;\n"
    "$L__BB7_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry vlm_prefill_qknorm_mrope_kv_bf16(\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_0,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_1,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_2,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_3,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_4,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_5,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_6,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_7,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_8,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_9,\n"
    "  .param .u64 vlm_prefill_qknorm_mrope_kv_bf16_param_10,\n"
    "  .param .u32 vlm_prefill_qknorm_mrope_kv_bf16_param_11,\n"
    "  .param .u32 vlm_prefill_qknorm_mrope_kv_bf16_param_12,\n"
    "  .param .u32 vlm_prefill_qknorm_mrope_kv_bf16_param_13,\n"
    "  .param .u32 vlm_prefill_qknorm_mrope_kv_bf16_param_14,\n"
    "  .param .u32 vlm_prefill_qknorm_mrope_kv_bf16_param_15,\n"
    "  .param .u32 vlm_prefill_qknorm_mrope_kv_bf16_param_16,\n"
    "  .param .f32 vlm_prefill_qknorm_mrope_kv_bf16_param_17\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<40>;\n"
    "  .reg .b16   %rs<94>;\n"
    "  .reg .f32   %f<264>;\n"
    "  .reg .b32   %r<238>;\n"
    "  .reg .b64   %rd<299>;\n"
    "  ld.param.u64   %rd82, [vlm_prefill_qknorm_mrope_kv_bf16_param_0];\n"
    "  ld.param.u64   %rd83, [vlm_prefill_qknorm_mrope_kv_bf16_param_1];\n"
    "  ld.param.u64   %rd84, [vlm_prefill_qknorm_mrope_kv_bf16_param_2];\n"
    "  ld.param.u64   %rd85, [vlm_prefill_qknorm_mrope_kv_bf16_param_3];\n"
    "  ld.param.u64   %rd86, [vlm_prefill_qknorm_mrope_kv_bf16_param_4];\n"
    "  ld.param.u64   %rd87, [vlm_prefill_qknorm_mrope_kv_bf16_param_5];\n"
    "  ld.param.u64   %rd88, [vlm_prefill_qknorm_mrope_kv_bf16_param_6];\n"
    "  ld.param.u64   %rd89, [vlm_prefill_qknorm_mrope_kv_bf16_param_7];\n"
    "  ld.param.u64   %rd92, [vlm_prefill_qknorm_mrope_kv_bf16_param_8];\n"
    "  ld.param.u64   %rd90, [vlm_prefill_qknorm_mrope_kv_bf16_param_9];\n"
    "  ld.param.u64   %rd91, [vlm_prefill_qknorm_mrope_kv_bf16_param_10];\n"
    "  ld.param.u32   %r41, [vlm_prefill_qknorm_mrope_kv_bf16_param_11];\n"
    "  ld.param.u32   %r34, [vlm_prefill_qknorm_mrope_kv_bf16_param_12];\n"
    "  ld.param.u32   %r35, [vlm_prefill_qknorm_mrope_kv_bf16_param_13];\n"
    "  ld.param.u32   %r36, [vlm_prefill_qknorm_mrope_kv_bf16_param_14];\n"
    "  ld.param.u32   %r37, [vlm_prefill_qknorm_mrope_kv_bf16_param_15];\n"
    "  ld.param.u32   %r38, [vlm_prefill_qknorm_mrope_kv_bf16_param_16];\n"
    "  ld.param.f32   %f18, [vlm_prefill_qknorm_mrope_kv_bf16_param_17];\n"
    "  cvta.to.global.u64   %rd1, %rd86;\n"
    "  cvta.to.global.u64   %rd2, %rd85;\n"
    "  cvta.to.global.u64   %rd3, %rd92;\n"
    "  cvta.to.global.u64   %rd4, %rd82;\n"
    "  mov.u32 %r39, %tid.x;\n"
    "  and.b32    %r2, %r39, 31;\n"
    "  mov.u32 %r40, %ctaid.x;\n"
    "  mul.wide.u32   %rd93, %r40, 4;\n"
    "  shr.u32   %r42, %r39, 5;\n"
    "  cvt.u64.u32   %rd94, %r42;\n"
    "  add.s64   %rd5, %rd93, %rd94;\n"
    "  shl.b32   %r43, %r35, 1;\n"
    "  add.s32   %r44, %r43, %r34;\n"
    "  cvt.u64.u32   %rd6, %r44;\n"
    "  cvt.u64.u32   %rd7, %r41;\n"
    "  mul.wide.u32   %rd95, %r44, %r41;\n"
    "  setp.ge.u64   %p1, %rd5, %rd95;\n"
    "  @%p1 bra   $L__BB8_54;\n"
    "  and.b64    %rd96, %rd5, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd96, 0;\n"
    "  @%p2 bra   $L__BB8_3;\n"
    "  div.u64   %rd282, %rd5, %rd6;\n"
    "  bra.uni   $L__BB8_4;\n"
    "$L__BB8_3:\n"
    "  cvt.u32.u64   %r45, %rd6;\n"
    "  cvt.u32.u64   %r46, %rd5;\n"
    "  div.u32   %r47, %r46, %r45;\n"
    "  cvt.u64.u32   %rd282, %r47;\n"
    "$L__BB8_4:\n"
    "  and.b64    %rd11, %rd282, 4294967295;\n"
    "  mul.lo.s64   %rd97, %rd11, %rd6;\n"
    "  sub.s64   %rd12, %rd5, %rd97;\n"
    "  cvt.u32.u64   %r3, %rd12;\n"
    "  shr.u32   %r4, %r36, 1;\n"
    "  and.b64    %rd13, %rd12, 4294967295;\n"
    "  add.s64   %rd98, %rd13, %rd97;\n"
    "  cvt.u64.u32   %rd14, %r36;\n"
    "  mul.lo.s64   %rd15, %rd98, %rd14;\n"
    "  add.s32   %r5, %r35, %r34;\n"
    "  setp.gt.u32   %p3, %r5, %r3;\n"
    "  cvta.to.global.u64   %rd99, %rd87;\n"
    "  shl.b64   %rd100, %rd282, 2;\n"
    "  and.b64    %rd101, %rd100, 17179869180;\n"
    "  add.s64   %rd16, %rd99, %rd101;\n"
    "  @%p3 bra   $L__BB8_11;\n"
    "  bra.uni   $L__BB8_5;\n"
    "$L__BB8_11:\n"
    "  setp.lt.u32   %p11, %r3, %r34;\n"
    "  selp.b64   %rd23, %rd83, %rd84, %p11;\n"
    "  cvta.to.global.u64   %rd24, %rd23;\n"
    "  @%p11 bra   $L__BB8_14;\n"
    "  bra.uni   $L__BB8_12;\n"
    "$L__BB8_14:\n"
    "  mul.lo.s64   %rd149, %rd13, %rd7;\n"
    "  add.s64   %rd150, %rd149, %rd11;\n"
    "  mul.lo.s64   %rd151, %rd150, %rd14;\n"
    "  cvta.to.global.u64   %rd152, %rd88;\n"
    "  shl.b64   %rd153, %rd151, 1;\n"
    "  add.s64   %rd285, %rd152, %rd153;\n"
    "  mov.u64   %rd286, 0;\n"
    "  mov.u64   %rd287, %rd286;\n"
    "  bra.uni   $L__BB8_15;\n"
    "$L__BB8_5:\n"
    "  sub.s32   %r48, %r3, %r5;\n"
    "  cvt.u64.u32   %rd17, %r48;\n"
    "  mul.lo.s64   %rd104, %rd17, %rd7;\n"
    "  add.s64   %rd105, %rd104, %rd11;\n"
    "  mul.lo.s64   %rd18, %rd105, %rd14;\n"
    "  ld.global.nc.u32   %r6, [%rd16];\n"
    "  setp.lt.s32   %p4, %r6, 0;\n"
    "  setp.ge.u32   %p5, %r6, %r38;\n"
    "  mov.u64   %rd283, 0;\n"
    "  or.pred    %p6, %p4, %p5;\n"
    "  mov.u64   %rd284, %rd283;\n"
    "  @%p6 bra   $L__BB8_7;\n"
    "  div.u32   %r49, %r6, %r37;\n"
    "  mul.lo.s32   %r50, %r49, %r37;\n"
    "  sub.s32   %r51, %r6, %r50;\n"
    "  mul.wide.u32   %rd106, %r49, %r35;\n"
    "  add.s64   %rd107, %rd106, %rd17;\n"
    "  cvt.u64.u32   %rd108, %r37;\n"
    "  mul.lo.s64   %rd109, %rd107, %rd108;\n"
    "  cvt.u64.u32   %rd110, %r51;\n"
    "  add.s64   %rd111, %rd109, %rd110;\n"
    "  mul.lo.s64   %rd112, %rd111, %rd14;\n"
    "  cvta.to.global.u64   %rd113, %rd91;\n"
    "  shl.b64   %rd114, %rd112, 1;\n"
    "  add.s64   %rd283, %rd113, %rd114;\n"
    "  add.s64   %rd284, %rd91, %rd114;\n"
    "$L__BB8_7:\n"
    "  setp.ge.u32   %p7, %r2, %r36;\n"
    "  @%p7 bra   $L__BB8_54;\n"
    "  setp.eq.s64   %p8, %rd284, 0;\n"
    "  @%p8 bra   $L__BB8_10;\n"
    "$L__BB8_9:\n"
    "  cvt.u64.u32   %rd115, %r2;\n"
    "  add.s64   %rd116, %rd15, %rd115;\n"
    "  shl.b64   %rd117, %rd116, 1;\n"
    "  add.s64   %rd118, %rd4, %rd117;\n"
    "  ld.global.nc.u16   %rs21, [%rd118];\n"
    "  add.s64   %rd119, %rd18, %rd115;\n"
    "  shl.b64   %rd120, %rd119, 1;\n"
    "  add.s64   %rd121, %rd3, %rd120;\n"
    "  st.global.u16   [%rd121], %rs21;\n"
    "  mul.wide.u32   %rd122, %r2, 2;\n"
    "  add.s64   %rd123, %rd283, %rd122;\n"
    "  st.global.u16   [%rd123], %rs21;\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  setp.lt.u32   %p9, %r2, %r36;\n"
    "  @%p9 bra   $L__BB8_9;\n"
    "  bra.uni   $L__BB8_54;\n"
    "$L__BB8_10:\n"
    "  cvt.u64.u32   %rd124, %r2;\n"
    "  add.s64   %rd125, %rd15, %rd124;\n"
    "  shl.b64   %rd126, %rd125, 1;\n"
    "  add.s64   %rd127, %rd4, %rd126;\n"
    "  ld.global.nc.u16   %rs22, [%rd127];\n"
    "  add.s64   %rd128, %rd18, %rd124;\n"
    "  shl.b64   %rd129, %rd128, 1;\n"
    "  add.s64   %rd130, %rd3, %rd129;\n"
    "  st.global.u16   [%rd130], %rs22;\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  setp.lt.u32   %p10, %r2, %r36;\n"
    "  @%p10 bra   $L__BB8_10;\n"
    "  bra.uni   $L__BB8_54;\n"
    "$L__BB8_12:\n"
    "  sub.s32   %r52, %r3, %r34;\n"
    "  cvt.u64.u32   %rd25, %r52;\n"
    "  mul.lo.s64   %rd133, %rd25, %rd7;\n"
    "  add.s64   %rd134, %rd133, %rd11;\n"
    "  mul.lo.s64   %rd135, %rd134, %rd14;\n"
    "  cvta.to.global.u64   %rd136, %rd89;\n"
    "  shl.b64   %rd137, %rd135, 1;\n"
    "  add.s64   %rd285, %rd136, %rd137;\n"
    "  ld.global.nc.u32   %r11, [%rd16];\n"
    "  setp.lt.s32   %p12, %r11, 0;\n"
    "  setp.ge.u32   %p13, %r11, %r38;\n"
    "  mov.u64   %rd286, 0;\n"
    "  or.pred    %p14, %p12, %p13;\n"
    "  mov.u64   %rd287, %rd286;\n"
    "  @%p14 bra   $L__BB8_15;\n"
    "  div.u32   %r53, %r11, %r37;\n"
    "  mul.lo.s32   %r54, %r53, %r37;\n"
    "  sub.s32   %r55, %r11, %r54;\n"
    "  mul.wide.u32   %rd138, %r53, %r35;\n"
    "  add.s64   %rd139, %rd138, %rd25;\n"
    "  cvt.u64.u32   %rd140, %r37;\n"
    "  mul.lo.s64   %rd141, %rd139, %rd140;\n"
    "  cvt.u64.u32   %rd142, %r55;\n"
    "  add.s64   %rd143, %rd141, %rd142;\n"
    "  mul.lo.s64   %rd144, %rd143, %rd14;\n"
    "  cvta.to.global.u64   %rd145, %rd90;\n"
    "  shl.b64   %rd146, %rd144, 1;\n"
    "  add.s64   %rd286, %rd145, %rd146;\n"
    "  add.s64   %rd287, %rd90, %rd146;\n"
    "$L__BB8_15:\n"
    "  cvt.u64.u32   %rd154, %r4;\n"
    "  mul.lo.s64   %rd33, %rd11, %rd154;\n"
    "  setp.eq.s32   %p15, %r36, 128;\n"
    "  @%p15 bra   $L__BB8_50;\n"
    "  bra.uni   $L__BB8_16;\n"
    "$L__BB8_50:\n"
    "  cvt.u64.u32   %rd81, %r2;\n"
    "  add.s64   %rd269, %rd15, %rd81;\n"
    "  shl.b64   %rd270, %rd269, 1;\n"
    "  add.s64   %rd271, %rd4, %rd270;\n"
    "  ld.global.nc.u16   %rs74, [%rd271];\n"
    "  cvt.u32.u16   %r174, %rs74;\n"
    "  shl.b32   %r170, %r174, 16;\n"
    "  mov.b32 %f260, %r170;\n"
    "  ld.global.nc.u16   %rs75, [%rd271+128];\n"
    "  cvt.u32.u16   %r175, %rs75;\n"
    "  shl.b32   %r171, %r175, 16;\n"
    "  mov.b32 %f261, %r171;\n"
    "  ld.global.nc.u16   %rs76, [%rd271+64];\n"
    "  cvt.u32.u16   %r176, %rs76;\n"
    "  shl.b32   %r172, %r176, 16;\n"
    "  mov.b32 %f262, %r172;\n"
    "  ld.global.nc.u16   %rs77, [%rd271+192];\n"
    "  cvt.u32.u16   %r177, %rs77;\n"
    "  shl.b32   %r173, %r177, 16;\n"
    "  mov.b32 %f263, %r173;\n"
    "  setp.eq.s64   %p38, %rd23, 0;\n"
    "  @%p38 bra   $L__BB8_52;\n"
    "  mul.f32   %f191, %f263, %f263;\n"
    "  fma.rn.f32 %f188, %f262, %f262, %f191;\n"
    "  fma.rn.f32 %f192, %f261, %f261, %f188;\n"
    "  fma.rn.f32 %f196, %f260, %f260, %f192;\n"
    "  mov.b32 %r178, %f196;\n"
    "  mov.u32   %r181, 16;\n"
    "  shfl.sync.bfly.b32 %r179, %r178, %r181, 31, -1;\n"
    "  mov.b32 %f201, %r179;\n"
    "  add.f32   %f202, %f196, %f201;\n"
    "  mov.b32 %r183, %f202;\n"
    "  mov.u32   %r186, 8;\n"
    "  shfl.sync.bfly.b32 %r184, %r183, %r186, 31, -1;\n"
    "  mov.b32 %f203, %r184;\n"
    "  add.f32   %f204, %f202, %f203;\n"
    "  mov.b32 %r188, %f204;\n"
    "  mov.u32   %r191, 4;\n"
    "  shfl.sync.bfly.b32 %r189, %r188, %r191, 31, -1;\n"
    "  mov.b32 %f205, %r189;\n"
    "  add.f32   %f206, %f204, %f205;\n"
    "  mov.b32 %r193, %f206;\n"
    "  mov.u32   %r196, 2;\n"
    "  shfl.sync.bfly.b32 %r194, %r193, %r196, 31, -1;\n"
    "  mov.b32 %f207, %r194;\n"
    "  add.f32   %f208, %f206, %f207;\n"
    "  mov.b32 %r198, %f208;\n"
    "  mov.u32   %r201, 1;\n"
    "  shfl.sync.bfly.b32 %r199, %r198, %r201, 31, -1;\n"
    "  mov.b32 %f209, %r199;\n"
    "  add.f32   %f232, %f208, %f209;\n"
    "  fma.rn.f32   %f211, %f232, 0f3C000000, %f18;\n"
    "  rsqrt.approx.f32 %f210, %f211;\n"
    "  mul.f32   %f212, %f260, %f210;\n"
    "  cvt.rn.bf16.f32 %rs78, %f212;\n"
    "  cvt.u32.u16   %r215, %rs78;\n"
    "  shl.b32   %r203, %r215, 16;\n"
    "  mov.b32 %f213, %r203;\n"
    "  shl.b64   %rd272, %rd81, 1;\n"
    "  add.s64   %rd273, %rd24, %rd272;\n"
    "  ld.global.nc.u16   %rs86, [%rd273];\n"
    "  cvt.u32.u16   %r216, %rs86;\n"
    "  shl.b32   %r204, %r216, 16;\n"
    "  mov.b32 %f214, %r204;\n"
    "  mul.f32   %f215, %f213, %f214;\n"
    "  cvt.rn.bf16.f32 %rs79, %f215;\n"
    "  cvt.u32.u16   %r217, %rs79;\n"
    "  shl.b32   %r205, %r217, 16;\n"
    "  mov.b32 %f260, %r205;\n"
    "  mul.f32   %f217, %f261, %f210;\n"
    "  cvt.rn.bf16.f32 %rs80, %f217;\n"
    "  cvt.u32.u16   %r218, %rs80;\n"
    "  shl.b32   %r206, %r218, 16;\n"
    "  mov.b32 %f218, %r206;\n"
    "  ld.global.nc.u16   %rs87, [%rd273+128];\n"
    "  cvt.u32.u16   %r219, %rs87;\n"
    "  shl.b32   %r207, %r219, 16;\n"
    "  mov.b32 %f219, %r207;\n"
    "  mul.f32   %f220, %f218, %f219;\n"
    "  cvt.rn.bf16.f32 %rs81, %f220;\n"
    "  cvt.u32.u16   %r220, %rs81;\n"
    "  shl.b32   %r208, %r220, 16;\n"
    "  mov.b32 %f261, %r208;\n"
    "  mul.f32   %f222, %f262, %f210;\n"
    "  cvt.rn.bf16.f32 %rs82, %f222;\n"
    "  cvt.u32.u16   %r221, %rs82;\n"
    "  shl.b32   %r209, %r221, 16;\n"
    "  mov.b32 %f223, %r209;\n"
    "  ld.global.nc.u16   %rs88, [%rd273+64];\n"
    "  cvt.u32.u16   %r222, %rs88;\n"
    "  shl.b32   %r210, %r222, 16;\n"
    "  mov.b32 %f224, %r210;\n"
    "  mul.f32   %f225, %f223, %f224;\n"
    "  cvt.rn.bf16.f32 %rs83, %f225;\n"
    "  cvt.u32.u16   %r223, %rs83;\n"
    "  shl.b32   %r211, %r223, 16;\n"
    "  mov.b32 %f262, %r211;\n"
    "  mul.f32   %f227, %f263, %f210;\n"
    "  cvt.rn.bf16.f32 %rs84, %f227;\n"
    "  cvt.u32.u16   %r224, %rs84;\n"
    "  shl.b32   %r212, %r224, 16;\n"
    "  mov.b32 %f228, %r212;\n"
    "  ld.global.nc.u16   %rs89, [%rd273+192];\n"
    "  cvt.u32.u16   %r225, %rs89;\n"
    "  shl.b32   %r213, %r225, 16;\n"
    "  mov.b32 %f229, %r213;\n"
    "  mul.f32   %f230, %f228, %f229;\n"
    "  cvt.rn.bf16.f32 %rs85, %f230;\n"
    "  cvt.u32.u16   %r226, %rs85;\n"
    "  shl.b32   %r214, %r226, 16;\n"
    "  mov.b32 %f263, %r214;\n"
    "$L__BB8_52:\n"
    "  add.s64   %rd274, %rd33, %rd81;\n"
    "  shl.b64   %rd275, %rd274, 2;\n"
    "  add.s64   %rd276, %rd2, %rd275;\n"
    "  ld.global.nc.f32   %f235, [%rd276];\n"
    "  add.s64   %rd277, %rd1, %rd275;\n"
    "  ld.global.nc.f32   %f245, [%rd276+128];\n"
    "  ld.global.nc.f32   %f253, [%rd277+128];\n"
    "  ld.global.nc.f32   %f254, [%rd277];\n"
    "  mul.f32   %f255, %f261, %f254;\n"
    "  neg.f32   %f236, %f255;\n"
    "  fma.rn.f32 %f233, %f260, %f235, %f236;\n"
    "  cvt.rn.bf16.f32 %rs90, %f233;\n"
    "  mul.f32   %f241, %f260, %f254;\n"
    "  fma.rn.f32 %f238, %f261, %f235, %f241;\n"
    "  cvt.rn.bf16.f32 %rs91, %f238;\n"
    "  mul.f32   %f256, %f263, %f253;\n"
    "  neg.f32   %f246, %f256;\n"
    "  fma.rn.f32 %f243, %f262, %f245, %f246;\n"
    "  cvt.rn.bf16.f32 %rs92, %f243;\n"
    "  mul.f32   %f251, %f262, %f253;\n"
    "  fma.rn.f32 %f248, %f263, %f245, %f251;\n"
    "  cvt.rn.bf16.f32 %rs93, %f248;\n"
    "  shl.b64   %rd278, %rd81, 1;\n"
    "  add.s64   %rd279, %rd285, %rd278;\n"
    "  st.global.u16   [%rd279], %rs90;\n"
    "  st.global.u16   [%rd279+128], %rs91;\n"
    "  st.global.u16   [%rd279+64], %rs92;\n"
    "  st.global.u16   [%rd279+192], %rs93;\n"
    "  setp.eq.s64   %p39, %rd287, 0;\n"
    "  @%p39 bra   $L__BB8_54;\n"
    "  add.s64   %rd281, %rd286, %rd278;\n"
    "  st.global.u16   [%rd281], %rs90;\n"
    "  st.global.u16   [%rd281+128], %rs91;\n"
    "  st.global.u16   [%rd281+64], %rs92;\n"
    "  st.global.u16   [%rd281+192], %rs93;\n"
    "  bra.uni   $L__BB8_54;\n"
    "$L__BB8_16:\n"
    "  setp.eq.s64   %p16, %rd23, 0;\n"
    "  mov.f32   %f259, 0f3F800000;\n"
    "  @%p16 bra   $L__BB8_21;\n"
    "  setp.ge.u32   %p17, %r2, %r36;\n"
    "  mov.f32   %f258, 0f00000000;\n"
    "  @%p17 bra   $L__BB8_20;\n"
    "  mov.f32   %f258, 0f00000000;\n"
    "  mov.u32   %r229, %r2;\n"
    "$L__BB8_19:\n"
    "  cvt.u64.u32   %rd155, %r229;\n"
    "  add.s64   %rd156, %rd15, %rd155;\n"
    "  shl.b64   %rd157, %rd156, 1;\n"
    "  add.s64   %rd158, %rd4, %rd157;\n"
    "  ld.global.nc.u16   %rs23, [%rd158];\n"
    "  cvt.u32.u16   %r57, %rs23;\n"
    "  shl.b32   %r56, %r57, 16;\n"
    "  mov.b32 %f22, %r56;\n"
    "  fma.rn.f32 %f258, %f22, %f22, %f258;\n"
    "  add.s32   %r229, %r229, 32;\n"
    "  setp.lt.u32   %p18, %r229, %r36;\n"
    "  @%p18 bra   $L__BB8_19;\n"
    "$L__BB8_20:\n"
    "  mov.b32 %r58, %f258;\n"
    "  mov.u32   %r61, 16;\n"
    "  shfl.sync.bfly.b32 %r59, %r58, %r61, 31, -1;\n"
    "  mov.b32 %f28, %r59;\n"
    "  add.f32   %f29, %f258, %f28;\n"
    "  mov.b32 %r63, %f29;\n"
    "  mov.u32   %r66, 8;\n"
    "  shfl.sync.bfly.b32 %r64, %r63, %r66, 31, -1;\n"
    "  mov.b32 %f30, %r64;\n"
    "  add.f32   %f31, %f29, %f30;\n"
    "  mov.b32 %r68, %f31;\n"
    "  mov.u32   %r71, 4;\n"
    "  shfl.sync.bfly.b32 %r69, %r68, %r71, 31, -1;\n"
    "  mov.b32 %f32, %r69;\n"
    "  add.f32   %f33, %f31, %f32;\n"
    "  mov.b32 %r73, %f33;\n"
    "  mov.u32   %r76, 2;\n"
    "  shfl.sync.bfly.b32 %r74, %r73, %r76, 31, -1;\n"
    "  mov.b32 %f34, %r74;\n"
    "  add.f32   %f35, %f33, %f34;\n"
    "  mov.b32 %r78, %f35;\n"
    "  mov.u32   %r81, 1;\n"
    "  shfl.sync.bfly.b32 %r79, %r78, %r81, 31, -1;\n"
    "  mov.b32 %f36, %r79;\n"
    "  add.f32   %f38, %f35, %f36;\n"
    "  cvt.rn.f32.u32   %f39, %r36;\n"
    "  div.rn.f32 %f37, %f38, %f39;\n"
    "  add.f32   %f41, %f37, %f18;\n"
    "  rsqrt.approx.f32 %f259, %f41;\n"
    "$L__BB8_21:\n"
    "  setp.ge.u32   %p19, %r2, %r4;\n"
    "  @%p19 bra   $L__BB8_54;\n"
    "  not.b32   %r83, %r2;\n"
    "  add.s32   %r14, %r4, %r83;\n"
    "  @%p16 bra   $L__BB8_34;\n"
    "  and.b32    %r84, %r14, 32;\n"
    "  setp.ne.s32   %p21, %r84, 0;\n"
    "  @%p21 bra   $L__BB8_27;\n"
    "  setp.eq.s64   %p22, %rd287, 0;\n"
    "  cvt.u64.u32   %rd34, %r2;\n"
    "  add.s64   %rd159, %rd15, %rd34;\n"
    "  shl.b64   %rd160, %rd159, 1;\n"
    "  add.s64   %rd161, %rd4, %rd160;\n"
    "  ld.global.nc.u16   %rs30, [%rd161];\n"
    "  cvt.u32.u16   %r93, %rs30;\n"
    "  shl.b32   %r85, %r93, 16;\n"
    "  mov.b32 %f42, %r85;\n"
    "  add.s32   %r94, %r2, %r4;\n"
    "  cvt.u64.u32   %rd35, %r94;\n"
    "  add.s64   %rd162, %rd15, %rd35;\n"
    "  shl.b64   %rd163, %rd162, 1;\n"
    "  add.s64   %rd164, %rd4, %rd163;\n"
    "  ld.global.nc.u16   %rs31, [%rd164];\n"
    "  cvt.u32.u16   %r95, %rs31;\n"
    "  shl.b32   %r86, %r95, 16;\n"
    "  mov.b32 %f43, %r86;\n"
    "  mul.f32   %f44, %f259, %f42;\n"
    "  cvt.rn.bf16.f32 %rs24, %f44;\n"
    "  cvt.u32.u16   %r96, %rs24;\n"
    "  shl.b32   %r87, %r96, 16;\n"
    "  mov.b32 %f45, %r87;\n"
    "  mul.wide.u32   %rd165, %r2, 2;\n"
    "  add.s64   %rd166, %rd24, %rd165;\n"
    "  ld.global.nc.u16   %rs32, [%rd166];\n"
    "  cvt.u32.u16   %r97, %rs32;\n"
    "  shl.b32   %r88, %r97, 16;\n"
    "  mov.b32 %f46, %r88;\n"
    "  mul.f32   %f47, %f45, %f46;\n"
    "  cvt.rn.bf16.f32 %rs25, %f47;\n"
    "  cvt.u32.u16   %r98, %rs25;\n"
    "  shl.b32   %r89, %r98, 16;\n"
    "  mov.b32 %f48, %r89;\n"
    "  mul.f32   %f49, %f259, %f43;\n"
    "  cvt.rn.bf16.f32 %rs26, %f49;\n"
    "  cvt.u32.u16   %r99, %rs26;\n"
    "  shl.b32   %r90, %r99, 16;\n"
    "  mov.b32 %f50, %r90;\n"
    "  mul.wide.u32   %rd167, %r94, 2;\n"
    "  add.s64   %rd168, %rd24, %rd167;\n"
    "  ld.global.nc.u16   %rs33, [%rd168];\n"
    "  cvt.u32.u16   %r100, %rs33;\n"
    "  shl.b32   %r91, %r100, 16;\n"
    "  mov.b32 %f51, %r91;\n"
    "  mul.f32   %f52, %f50, %f51;\n"
    "  cvt.rn.bf16.f32 %rs27, %f52;\n"
    "  cvt.u32.u16   %r101, %rs27;\n"
    "  shl.b32   %r92, %r101, 16;\n"
    "  mov.b32 %f53, %r92;\n"
    "  add.s64   %rd169, %rd33, %rd34;\n"
    "  shl.b64   %rd170, %rd169, 2;\n"
    "  add.s64   %rd171, %rd2, %rd170;\n"
    "  ld.global.nc.f32   %f56, [%rd171];\n"
    "  add.s64   %rd172, %rd1, %rd170;\n"
    "  ld.global.nc.f32   %f64, [%rd172];\n"
    "  mul.f32   %f65, %f53, %f64;\n"
    "  neg.f32   %f57, %f65;\n"
    "  fma.rn.f32 %f54, %f48, %f56, %f57;\n"
    "  cvt.rn.bf16.f32 %rs28, %f54;\n"
    "  mul.f32   %f62, %f48, %f64;\n"
    "  fma.rn.f32 %f59, %f53, %f56, %f62;\n"
    "  cvt.rn.bf16.f32 %rs29, %f59;\n"
    "  add.s64   %rd173, %rd285, %rd165;\n"
    "  st.global.u16   [%rd173], %rs28;\n"
    "  add.s64   %rd174, %rd285, %rd167;\n"
    "  st.global.u16   [%rd174], %rs29;\n"
    "  @%p22 bra   $L__BB8_26;\n"
    "  shl.b64   %rd175, %rd34, 1;\n"
    "  add.s64   %rd176, %rd286, %rd175;\n"
    "  st.global.u16   [%rd176], %rs28;\n"
    "  shl.b64   %rd177, %rd35, 1;\n"
    "  add.s64   %rd178, %rd286, %rd177;\n"
    "  st.global.u16   [%rd178], %rs29;\n"
    "$L__BB8_26:\n"
    "  or.b32    %r2, %r2, 32;\n"
    "$L__BB8_27:\n"
    "  and.b32    %r102, %r14, -32;\n"
    "  setp.eq.s32   %p23, %r102, 0;\n"
    "  @%p23 bra   $L__BB8_54;\n"
    "  add.s32   %r103, %r2, %r4;\n"
    "  add.s32   %r231, %r103, 32;\n"
    "  mul.wide.u32   %rd179, %r2, 2;\n"
    "  add.s64   %rd180, %rd179, 64;\n"
    "  add.s64   %rd290, %rd24, %rd180;\n"
    "  add.s64   %rd289, %rd286, %rd180;\n"
    "  add.s64   %rd288, %rd285, %rd180;\n"
    "$L__BB8_29:\n"
    "  cvt.u64.u32   %rd181, %r2;\n"
    "  add.s64   %rd182, %rd15, %rd181;\n"
    "  shl.b64   %rd184, %rd182, 1;\n"
    "  add.s64   %rd42, %rd4, %rd184;\n"
    "  ld.global.nc.u16   %rs40, [%rd42];\n"
    "  cvt.u32.u16   %r112, %rs40;\n"
    "  shl.b32   %r104, %r112, 16;\n"
    "  mov.b32 %f66, %r104;\n"
    "  add.s32   %r113, %r231, -32;\n"
    "  cvt.u64.u32   %rd43, %r113;\n"
    "  add.s64   %rd185, %rd15, %rd43;\n"
    "  shl.b64   %rd186, %rd185, 1;\n"
    "  add.s64   %rd187, %rd4, %rd186;\n"
    "  ld.global.nc.u16   %rs41, [%rd187];\n"
    "  cvt.u32.u16   %r114, %rs41;\n"
    "  shl.b32   %r105, %r114, 16;\n"
    "  mov.b32 %f67, %r105;\n"
    "  mul.f32   %f68, %f259, %f66;\n"
    "  cvt.rn.bf16.f32 %rs34, %f68;\n"
    "  cvt.u32.u16   %r115, %rs34;\n"
    "  shl.b32   %r106, %r115, 16;\n"
    "  mov.b32 %f69, %r106;\n"
    "  ld.global.nc.u16   %rs42, [%rd290+-64];\n"
    "  cvt.u32.u16   %r116, %rs42;\n"
    "  shl.b32   %r107, %r116, 16;\n"
    "  mov.b32 %f70, %r107;\n"
    "  mul.f32   %f71, %f69, %f70;\n"
    "  cvt.rn.bf16.f32 %rs35, %f71;\n"
    "  cvt.u32.u16   %r117, %rs35;\n"
    "  shl.b32   %r108, %r117, 16;\n"
    "  mov.b32 %f72, %r108;\n"
    "  mul.f32   %f73, %f259, %f67;\n"
    "  cvt.rn.bf16.f32 %rs36, %f73;\n"
    "  cvt.u32.u16   %r118, %rs36;\n"
    "  shl.b32   %r109, %r118, 16;\n"
    "  mov.b32 %f74, %r109;\n"
    "  mul.wide.u32   %rd190, %r113, 2;\n"
    "  add.s64   %rd191, %rd24, %rd190;\n"
    "  ld.global.nc.u16   %rs43, [%rd191];\n"
    "  cvt.u32.u16   %r120, %rs43;\n"
    "  shl.b32   %r110, %r120, 16;\n"
    "  mov.b32 %f75, %r110;\n"
    "  mul.f32   %f76, %f74, %f75;\n"
    "  cvt.rn.bf16.f32 %rs37, %f76;\n"
    "  cvt.u32.u16   %r121, %rs37;\n"
    "  shl.b32   %r111, %r121, 16;\n"
    "  mov.b32 %f77, %r111;\n"
    "  add.s64   %rd192, %rd33, %rd181;\n"
    "  shl.b64   %rd194, %rd192, 2;\n"
    "  add.s64   %rd44, %rd2, %rd194;\n"
    "  ld.global.nc.f32   %f80, [%rd44];\n"
    "  add.s64   %rd45, %rd1, %rd194;\n"
    "  ld.global.nc.f32   %f88, [%rd45];\n"
    "  mul.f32   %f89, %f77, %f88;\n"
    "  neg.f32   %f81, %f89;\n"
    "  fma.rn.f32 %f78, %f72, %f80, %f81;\n"
    "  cvt.rn.bf16.f32 %rs38, %f78;\n"
    "  mul.f32   %f86, %f72, %f88;\n"
    "  fma.rn.f32 %f83, %f77, %f80, %f86;\n"
    "  cvt.rn.bf16.f32 %rs39, %f83;\n"
    "  st.global.u16   [%rd288+-64], %rs38;\n"
    "  add.s64   %rd196, %rd285, %rd190;\n"
    "  st.global.u16   [%rd196], %rs39;\n"
    "  setp.eq.s64   %p25, %rd287, 0;\n"
    "  @%p25 bra   $L__BB8_31;\n"
    "  st.global.u16   [%rd289+-64], %rs38;\n"
    "  shl.b64   %rd197, %rd43, 1;\n"
    "  add.s64   %rd198, %rd286, %rd197;\n"
    "  st.global.u16   [%rd198], %rs39;\n"
    "$L__BB8_31:\n"
    "  ld.global.nc.u16   %rs50, [%rd42+64];\n"
    "  cvt.u32.u16   %r130, %rs50;\n"
    "  shl.b32   %r122, %r130, 16;\n"
    "  mov.b32 %f90, %r122;\n"
    "  cvt.u64.u32   %rd46, %r231;\n"
    "  add.s64   %rd199, %rd15, %rd46;\n"
    "  shl.b64   %rd201, %rd199, 1;\n"
    "  add.s64   %rd202, %rd4, %rd201;\n"
    "  ld.global.nc.u16   %rs51, [%rd202];\n"
    "  cvt.u32.u16   %r131, %rs51;\n"
    "  shl.b32   %r123, %r131, 16;\n"
    "  mov.b32 %f91, %r123;\n"
    "  mul.f32   %f92, %f259, %f90;\n"
    "  cvt.rn.bf16.f32 %rs44, %f92;\n"
    "  cvt.u32.u16   %r132, %rs44;\n"
    "  shl.b32   %r124, %r132, 16;\n"
    "  mov.b32 %f93, %r124;\n"
    "  ld.global.nc.u16   %rs52, [%rd290];\n"
    "  cvt.u32.u16   %r133, %rs52;\n"
    "  shl.b32   %r125, %r133, 16;\n"
    "  mov.b32 %f94, %r125;\n"
    "  mul.f32   %f95, %f93, %f94;\n"
    "  cvt.rn.bf16.f32 %rs45, %f95;\n"
    "  cvt.u32.u16   %r134, %rs45;\n"
    "  shl.b32   %r126, %r134, 16;\n"
    "  mov.b32 %f96, %r126;\n"
    "  mul.f32   %f97, %f259, %f91;\n"
    "  cvt.rn.bf16.f32 %rs46, %f97;\n"
    "  cvt.u32.u16   %r135, %rs46;\n"
    "  shl.b32   %r127, %r135, 16;\n"
    "  mov.b32 %f98, %r127;\n"
    "  mul.wide.u32   %rd205, %r231, 2;\n"
    "  add.s64   %rd206, %rd24, %rd205;\n"
    "  ld.global.nc.u16   %rs53, [%rd206];\n"
    "  cvt.u32.u16   %r137, %rs53;\n"
    "  shl.b32   %r128, %r137, 16;\n"
    "  mov.b32 %f99, %r128;\n"
    "  mul.f32   %f100, %f98, %f99;\n"
    "  cvt.rn.bf16.f32 %rs47, %f100;\n"
    "  cvt.u32.u16   %r138, %rs47;\n"
    "  shl.b32   %r129, %r138, 16;\n"
    "  mov.b32 %f101, %r129;\n"
    "  ld.global.nc.f32   %f104, [%rd44+128];\n"
    "  ld.global.nc.f32   %f112, [%rd45+128];\n"
    "  mul.f32   %f113, %f101, %f112;\n"
    "  neg.f32   %f105, %f113;\n"
    "  fma.rn.f32 %f102, %f96, %f104, %f105;\n"
    "  cvt.rn.bf16.f32 %rs48, %f102;\n"
    "  mul.f32   %f110, %f96, %f112;\n"
    "  fma.rn.f32 %f107, %f101, %f104, %f110;\n"
    "  cvt.rn.bf16.f32 %rs49, %f107;\n"
    "  st.global.u16   [%rd288], %rs48;\n"
    "  add.s64   %rd207, %rd285, %rd205;\n"
    "  st.global.u16   [%rd207], %rs49;\n"
    "  @%p25 bra   $L__BB8_33;\n"
    "  st.global.u16   [%rd289], %rs48;\n"
    "  shl.b64   %rd208, %rd46, 1;\n"
    "  add.s64   %rd209, %rd286, %rd208;\n"
    "  st.global.u16   [%rd209], %rs49;\n"
    "$L__BB8_33:\n"
    "  add.s32   %r2, %r2, 64;\n"
    "  add.s32   %r231, %r231, 64;\n"
    "  add.s64   %rd290, %rd290, 128;\n"
    "  add.s64   %rd289, %rd289, 128;\n"
    "  add.s64   %rd288, %rd288, 128;\n"
    "  setp.lt.u32   %p28, %r2, %r4;\n"
    "  @%p28 bra   $L__BB8_29;\n"
    "  bra.uni   $L__BB8_54;\n"
    "$L__BB8_34:\n"
    "  shr.u32   %r140, %r14, 5;\n"
    "  add.s32   %r141, %r140, 1;\n"
    "  and.b32    %r234, %r141, 3;\n"
    "  setp.eq.s32   %p29, %r234, 0;\n"
    "  @%p29 bra   $L__BB8_39;\n"
    "  add.s32   %r142, %r4, %r2;\n"
    "  mul.wide.u32   %rd210, %r142, 2;\n"
    "  add.s64   %rd294, %rd286, %rd210;\n"
    "  add.s64   %rd293, %rd285, %rd210;\n"
    "  mul.wide.u32   %rd211, %r2, 2;\n"
    "  add.s64   %rd292, %rd286, %rd211;\n"
    "  add.s64   %rd291, %rd285, %rd211;\n"
    "$L__BB8_36:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd212, %r2;\n"
    "  add.s64   %rd213, %rd15, %rd212;\n"
    "  shl.b64   %rd215, %rd213, 1;\n"
    "  add.s64   %rd216, %rd4, %rd215;\n"
    "  ld.global.nc.u16   %rs56, [%rd216];\n"
    "  cvt.u32.u16   %r146, %rs56;\n"
    "  shl.b32   %r144, %r146, 16;\n"
    "  mov.b32 %f114, %r144;\n"
    "  add.s32   %r148, %r2, %r4;\n"
    "  cvt.u64.u32   %rd217, %r148;\n"
    "  add.s64   %rd218, %rd15, %rd217;\n"
    "  shl.b64   %rd219, %rd218, 1;\n"
    "  add.s64   %rd220, %rd4, %rd219;\n"
    "  ld.global.nc.u16   %rs57, [%rd220];\n"
    "  cvt.u32.u16   %r149, %rs57;\n"
    "  shl.b32   %r145, %r149, 16;\n"
    "  mov.b32 %f115, %r145;\n"
    "  add.s64   %rd223, %rd33, %rd212;\n"
    "  shl.b64   %rd225, %rd223, 2;\n"
    "  add.s64   %rd226, %rd2, %rd225;\n"
    "  ld.global.nc.f32   %f118, [%rd226];\n"
    "  add.s64   %rd228, %rd1, %rd225;\n"
    "  ld.global.nc.f32   %f126, [%rd228];\n"
    "  mul.f32   %f127, %f115, %f126;\n"
    "  neg.f32   %f119, %f127;\n"
    "  fma.rn.f32 %f116, %f114, %f118, %f119;\n"
    "  cvt.rn.bf16.f32 %rs54, %f116;\n"
    "  mul.f32   %f124, %f114, %f126;\n"
    "  fma.rn.f32 %f121, %f115, %f118, %f124;\n"
    "  cvt.rn.bf16.f32 %rs55, %f121;\n"
    "  st.global.u16   [%rd291], %rs54;\n"
    "  st.global.u16   [%rd293], %rs55;\n"
    "  setp.eq.s64   %p30, %rd287, 0;\n"
    "  @%p30 bra   $L__BB8_38;\n"
    "  st.global.u16   [%rd292], %rs54;\n"
    "  st.global.u16   [%rd294], %rs55;\n"
    "$L__BB8_38:\n"
    "  add.s32   %r2, %r2, 32;\n"
    "  add.s64   %rd294, %rd294, 64;\n"
    "  add.s64   %rd293, %rd293, 64;\n"
    "  add.s64   %rd292, %rd292, 64;\n"
    "  add.s64   %rd291, %rd291, 64;\n"
    "  add.s32   %r234, %r234, -1;\n"
    "  setp.ne.s32   %p31, %r234, 0;\n"
    "  @%p31 bra   $L__BB8_36;\n"
    "$L__BB8_39:\n"
    "  setp.lt.u32   %p32, %r14, 96;\n"
    "  @%p32 bra   $L__BB8_54;\n"
    "  add.s32   %r150, %r2, %r4;\n"
    "  add.s32   %r236, %r150, 96;\n"
    "  cvt.u64.u32   %rd229, %r2;\n"
    "  mul.wide.u32   %rd230, %r2, 2;\n"
    "  add.s64   %rd231, %rd286, %rd230;\n"
    "  add.s64   %rd295, %rd231, 128;\n"
    "  add.s64   %rd296, %rd285, %rd230;\n"
    "  mul.lo.s64   %rd233, %rd154, %rd11;\n"
    "  add.s64   %rd234, %rd233, %rd229;\n"
    "  shl.b64   %rd236, %rd234, 2;\n"
    "  add.s64   %rd297, %rd2, %rd236;\n"
    "  add.s64   %rd298, %rd1, %rd236;\n"
    "$L__BB8_41:\n"
    "  cvt.u64.u32   %rd238, %r2;\n"
    "  add.s64   %rd239, %rd15, %rd238;\n"
    "  shl.b64   %rd240, %rd239, 1;\n"
    "  add.s64   %rd71, %rd4, %rd240;\n"
    "  ld.global.nc.u16   %rs60, [%rd71];\n"
    "  cvt.u32.u16   %r153, %rs60;\n"
    "  shl.b32   %r151, %r153, 16;\n"
    "  mov.b32 %f128, %r151;\n"
    "  add.s32   %r154, %r4, %r2;\n"
    "  cvt.u64.u32   %rd72, %r154;\n"
    "  add.s64   %rd241, %rd15, %rd72;\n"
    "  shl.b64   %rd242, %rd241, 1;\n"
    "  add.s64   %rd243, %rd4, %rd242;\n"
    "  ld.global.nc.u16   %rs61, [%rd243];\n"
    "  cvt.u32.u16   %r155, %rs61;\n"
    "  shl.b32   %r152, %r155, 16;\n"
    "  mov.b32 %f129, %r152;\n"
    "  ld.global.nc.f32   %f132, [%rd297];\n"
    "  ld.global.nc.f32   %f140, [%rd298];\n"
    "  mul.f32   %f141, %f129, %f140;\n"
    "  neg.f32   %f133, %f141;\n"
    "  fma.rn.f32 %f130, %f128, %f132, %f133;\n"
    "  cvt.rn.bf16.f32 %rs58, %f130;\n"
    "  mul.f32   %f138, %f128, %f140;\n"
    "  fma.rn.f32 %f135, %f129, %f132, %f138;\n"
    "  cvt.rn.bf16.f32 %rs59, %f135;\n"
    "  st.global.u16   [%rd296], %rs58;\n"
    "  mul.wide.u32   %rd244, %r154, 2;\n"
    "  add.s64   %rd245, %rd285, %rd244;\n"
    "  st.global.u16   [%rd245], %rs59;\n"
    "  add.s64   %rd73, %rd295, -128;\n"
    "  setp.eq.s64   %p33, %rd287, 0;\n"
    "  @%p33 bra   $L__BB8_43;\n"
    "  st.global.u16   [%rd73], %rs58;\n"
    "  shl.b64   %rd246, %rd72, 1;\n"
    "  add.s64   %rd247, %rd286, %rd246;\n"
    "  st.global.u16   [%rd247], %rs59;\n"
    "$L__BB8_43:\n"
    "  ld.global.nc.u16   %rs64, [%rd71+64];\n"
    "  cvt.u32.u16   %r158, %rs64;\n"
    "  shl.b32   %r156, %r158, 16;\n"
    "  mov.b32 %f142, %r156;\n"
    "  add.s32   %r159, %r236, -64;\n"
    "  cvt.u64.u32   %rd74, %r159;\n"
    "  add.s64   %rd248, %rd15, %rd74;\n"
    "  shl.b64   %rd249, %rd248, 1;\n"
    "  add.s64   %rd250, %rd4, %rd249;\n"
    "  ld.global.nc.u16   %rs65, [%rd250];\n"
    "  cvt.u32.u16   %r160, %rs65;\n"
    "  shl.b32   %r157, %r160, 16;\n"
    "  mov.b32 %f143, %r157;\n"
    "  ld.global.nc.f32   %f146, [%rd297+128];\n"
    "  ld.global.nc.f32   %f154, [%rd298+128];\n"
    "  mul.f32   %f155, %f143, %f154;\n"
    "  neg.f32   %f147, %f155;\n"
    "  fma.rn.f32 %f144, %f142, %f146, %f147;\n"
    "  cvt.rn.bf16.f32 %rs62, %f144;\n"
    "  mul.f32   %f152, %f142, %f154;\n"
    "  fma.rn.f32 %f149, %f143, %f146, %f152;\n"
    "  cvt.rn.bf16.f32 %rs63, %f149;\n"
    "  st.global.u16   [%rd296+64], %rs62;\n"
    "  mul.wide.u32   %rd251, %r159, 2;\n"
    "  add.s64   %rd252, %rd285, %rd251;\n"
    "  st.global.u16   [%rd252], %rs63;\n"
    "  @%p33 bra   $L__BB8_45;\n"
    "  st.global.u16   [%rd73+64], %rs62;\n"
    "  shl.b64   %rd253, %rd74, 1;\n"
    "  add.s64   %rd254, %rd286, %rd253;\n"
    "  st.global.u16   [%rd254], %rs63;\n"
    "$L__BB8_45:\n"
    "  ld.global.nc.u16   %rs68, [%rd71+128];\n"
    "  cvt.u32.u16   %r163, %rs68;\n"
    "  shl.b32   %r161, %r163, 16;\n"
    "  mov.b32 %f156, %r161;\n"
    "  add.s32   %r164, %r236, -32;\n"
    "  cvt.u64.u32   %rd75, %r164;\n"
    "  add.s64   %rd255, %rd15, %rd75;\n"
    "  shl.b64   %rd256, %rd255, 1;\n"
    "  add.s64   %rd257, %rd4, %rd256;\n"
    "  ld.global.nc.u16   %rs69, [%rd257];\n"
    "  cvt.u32.u16   %r165, %rs69;\n"
    "  shl.b32   %r162, %r165, 16;\n"
    "  mov.b32 %f157, %r162;\n"
    "  ld.global.nc.f32   %f160, [%rd297+256];\n"
    "  ld.global.nc.f32   %f168, [%rd298+256];\n"
    "  mul.f32   %f169, %f157, %f168;\n"
    "  neg.f32   %f161, %f169;\n"
    "  fma.rn.f32 %f158, %f156, %f160, %f161;\n"
    "  cvt.rn.bf16.f32 %rs66, %f158;\n"
    "  mul.f32   %f166, %f156, %f168;\n"
    "  fma.rn.f32 %f163, %f157, %f160, %f166;\n"
    "  cvt.rn.bf16.f32 %rs67, %f163;\n"
    "  st.global.u16   [%rd296+128], %rs66;\n"
    "  mul.wide.u32   %rd258, %r164, 2;\n"
    "  add.s64   %rd259, %rd285, %rd258;\n"
    "  st.global.u16   [%rd259], %rs67;\n"
    "  @%p33 bra   $L__BB8_47;\n"
    "  st.global.u16   [%rd73+128], %rs66;\n"
    "  shl.b64   %rd260, %rd75, 1;\n"
    "  add.s64   %rd261, %rd286, %rd260;\n"
    "  st.global.u16   [%rd261], %rs67;\n"
    "$L__BB8_47:\n"
    "  ld.global.nc.u16   %rs72, [%rd71+192];\n"
    "  cvt.u32.u16   %r168, %rs72;\n"
    "  shl.b32   %r166, %r168, 16;\n"
    "  mov.b32 %f170, %r166;\n"
    "  cvt.u64.u32   %rd76, %r236;\n"
    "  add.s64   %rd262, %rd15, %rd76;\n"
    "  shl.b64   %rd263, %rd262, 1;\n"
    "  add.s64   %rd264, %rd4, %rd263;\n"
    "  ld.global.nc.u16   %rs73, [%rd264];\n"
    "  cvt.u32.u16   %r169, %rs73;\n"
    "  shl.b32   %r167, %r169, 16;\n"
    "  mov.b32 %f171, %r167;\n"
    "  ld.global.nc.f32   %f174, [%rd297+384];\n"
    "  ld.global.nc.f32   %f182, [%rd298+384];\n"
    "  mul.f32   %f183, %f171, %f182;\n"
    "  neg.f32   %f175, %f183;\n"
    "  fma.rn.f32 %f172, %f170, %f174, %f175;\n"
    "  cvt.rn.bf16.f32 %rs70, %f172;\n"
    "  mul.f32   %f180, %f170, %f182;\n"
    "  fma.rn.f32 %f177, %f171, %f174, %f180;\n"
    "  cvt.rn.bf16.f32 %rs71, %f177;\n"
    "  st.global.u16   [%rd296+192], %rs70;\n"
    "  mul.wide.u32   %rd265, %r236, 2;\n"
    "  add.s64   %rd266, %rd285, %rd265;\n"
    "  st.global.u16   [%rd266], %rs71;\n"
    "  @%p33 bra   $L__BB8_49;\n"
    "  st.global.u16   [%rd73+192], %rs70;\n"
    "  shl.b64   %rd267, %rd76, 1;\n"
    "  add.s64   %rd268, %rd286, %rd267;\n"
    "  st.global.u16   [%rd268], %rs71;\n"
    "$L__BB8_49:\n"
    "  add.s64   %rd298, %rd298, 512;\n"
    "  add.s64   %rd297, %rd297, 512;\n"
    "  add.s64   %rd296, %rd296, 256;\n"
    "  add.s32   %r236, %r236, 128;\n"
    "  add.s64   %rd295, %rd295, 256;\n"
    "  add.s32   %r2, %r2, 128;\n"
    "  setp.lt.u32   %p37, %r2, %r4;\n"
    "  @%p37 bra   $L__BB8_41;\n"
    "$L__BB8_54:\n"
    "  ret;\n"
    "}\n";

/* ----------- D=80 BF16 non-causal flash attention forward (ViT D_h=72) ----------- */
/* Compiled from the alien flash attention template: nvcc -ptx -arch=compute_80 -O3  */
/* Tensor-Core D=80 FlashAttention-2 kernels (BM=64 45,056 B SMEM; BM=128 67,584 B SMEM).
 * 0 B stack / 0 B spill across sm_80/sm_89/sm_90/sm_90a/sm_100a. */
#define RT_VLM_D80_SMEM_BM64  45056u
#define RT_VLM_D80_SMEM_BM128 67584u
static const char RT_VLM_FLASH_D80_PTX[] =
#include "rt_cuda_vlm_flash_d80.ptx.h"
;



enum {
    RT_VLM_FN_PATCHIFY = 0,
    RT_VLM_FN_ADD_POS = 1,
    RT_VLM_FN_VIT_QKV_ROPE_PAD = 2,
    RT_VLM_FN_VIT_ATTN_UNPAD = 3,
    RT_VLM_FN_MROPE_GATHER = 4,
    RT_VLM_FN_SCATTER = 5,
    RT_VLM_FN_ROPE_GATHER_DELTA = 6,
    RT_VLM_FN_ADD_BF16 = 7,
    RT_VLM_FN_PREFILL_QKNORM_MROPE_KV = 8,
    RT_VLM_FN_COUNT = 9
};

#define RT_VLM_ERR(code, fmt, ...) do { \
    snprintf(errcode, 64, "%s", (code)); \
    snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); \
} while (0)

static bool rt_vlm_ensure_module(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.vlm_mod) return true;
    if (!rt_l3_supported(st)) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM kernels require an sm_80+ NVIDIA CUDA device");
        return false;
    }
    if (st->cu.is_capturing) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREPARE must be called before CUDA Graph capture");
        return false;
    }
    static const char *const names[RT_VLM_FN_COUNT] = {
        "vlm_patchify_rgb_bf16",
        "vlm_add_pos_embed_bf16",
        "vlm_vit_qkv_rope_pad_bf16",
        "vlm_vit_attn_unpad_bf16",
        "vlm_mrope_gather",
        "vlm_scatter_bf16",
        "vlm_rope_gather_delta",
        "vlm_add_bf16",
        "vlm_prefill_qknorm_mrope_kv_bf16"
    };
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_VLM_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "loading VLM PTX module failed: %d", r);
        return false;
    }
    CUfunction fn[RT_VLM_FN_COUNT];
    for (int i = 0; i < RT_VLM_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&fn[i], mod, names[i]);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "missing VLM kernel %s: %d", names[i], r);
            return false;
        }
    }
    /* Preload D=80 flash module BEFORE committing vlm_mod (atomic init). */
    if (!st->cu.vlm_flash_d80_mod) {
        CUmodule d80m = NULL;
        r = st->cu.cuModuleLoadDataEx(&d80m, RT_VLM_FLASH_D80_PTX, 0, NULL, NULL);
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "loading D80 flash PTX failed: %d", (int)r);
            return false;
        }
        CUfunction d80f = NULL;
        r = st->cu.cuModuleGetFunction(&d80f, d80m, "vlm_flash_fwd_bf16_d80");
        if (r != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(d80m);
            st->cu.cuModuleUnload(mod);
            RT_VLM_ERR("ERR_CUDA", "missing vlm_flash_fwd_bf16_d80: %d", (int)r);
            return false;
        }
        if (st->cu.cuFuncSetAttribute) {
            (void)st->cu.cuFuncSetAttribute(d80f, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                            (int)RT_VLM_D80_SMEM_BM64);
            (void)st->cu.cuFuncSetAttribute(d80f, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
        }
        CUfunction d80f128 = NULL;
        if (st->cu.cuFuncSetAttribute &&
            st->cu.cuModuleGetFunction(&d80f128, d80m, "vlm_flash_fwd_bf16_d80_bm128") == CUDA_SUCCESS) {
            if (st->cu.cuFuncSetAttribute(d80f128, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                          (int)RT_VLM_D80_SMEM_BM128) == CUDA_SUCCESS) {
                (void)st->cu.cuFuncSetAttribute(d80f128, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
            } else {
                d80f128 = NULL;
            }
        }
        st->cu.vlm_flash_d80_mod = d80m;
        st->cu.vlm_flash_d80_fn = d80f;
        st->cu.vlm_flash_d80_bm128_fn = d80f128;
    }
    memcpy(st->cu.vlm_fn, fn, sizeof(fn));
    st->cu.vlm_mod = mod;
    return true;
}

static int rt_vlm_launch(RtState *st, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                         char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(st->cu.vlm_fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_VLM_ERR("ERR_CUDA", "VLM kernel %d launch failed: %d", fn, r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* VLM_PATCHIFY_RGB_BF16 rgb_u8 patches H W patch_size temporal_patch merge */
static int rt_vlm_patchify_rgb_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *rgb, *out;
    int H = 0, W = 0, P = 0, Tp = 0, ms = 0;
    if (!rt_parse_int(a[2], &H) || !rt_parse_int(a[3], &W) || !rt_parse_int(a[4], &P) ||
        !rt_parse_int(a[5], &Tp) || !rt_parse_int(a[6], &ms) ||
        H < 1 || W < 1 || P < 1 || Tp < 1 || ms < 1 ||
        H > 16384 || W > 16384 || P > 64 || Tp > 8 || ms > 8 ||
        (H % (P * ms)) != 0 || (W % (P * ms)) != 0 ||
        !rt_l3_slot(st, a[0], false, &rgb) || !rt_l3_slot(st, a[1], false, &out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PATCHIFY_RGB_BF16 expects rgb_u8 patches H W P Tp merge");
        return -1;
    }
    uint64_t N = (uint64_t)(H / P) * (uint64_t)(W / P);
    uint64_t pdim = 3u * (uint64_t)Tp * (uint64_t)P * (uint64_t)P;
    if (!rt_l3_fits(rgb, DT_U8, (uint64_t)H * (uint64_t)W * 3u) ||
        !rt_l3_fits(out, DT_BF16, N * pdim) || rt_l3_overlap(rgb, out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PATCHIFY_RGB_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pr = rgb->dev_ptr, po = out->dev_ptr;
    uint32_t uH = (uint32_t)H, uW = (uint32_t)W, uP = (uint32_t)P, uTp = (uint32_t)Tp, uMs = (uint32_t)ms;
    void *params[] = {&pr, &po, &uH, &uW, &uP, &uTp, &uMs};
    return rt_vlm_launch(st, RT_VLM_FN_PATCHIFY, (unsigned)N, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_ADD_POS_EMBED_BF16 x pos_embed grid_t grid_h grid_w merge num_grid_side D */
static int rt_vlm_add_pos_embed_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x, *pe;
    int gt = 0, gh = 0, gw = 0, ms = 0, ngs = 0, D = 0;
    if (!rt_parse_int(a[2], &gt) || !rt_parse_int(a[3], &gh) || !rt_parse_int(a[4], &gw) ||
        !rt_parse_int(a[5], &ms) || !rt_parse_int(a[6], &ngs) || !rt_parse_int(a[7], &D) ||
        gt < 1 || gh < 1 || gw < 1 || ms < 1 || ngs < 1 || D < 1 ||
        gt > 64 || gh > 1024 || gw > 1024 || ms > 8 || ngs > 256 || D > 8192 ||
        (gh % ms) != 0 || (gw % ms) != 0 ||
        !rt_l3_slot(st, a[0], false, &x) || !rt_l3_slot(st, a[1], false, &pe)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_POS_EMBED_BF16 expects x pos_embed gt gh gw merge num_grid_side D");
        return -1;
    }
    uint64_t N = (uint64_t)gt * (uint64_t)gh * (uint64_t)gw;
    if (!rt_l3_fits(x, DT_BF16, N * (uint64_t)D) ||
        !rt_l3_fits(pe, DT_BF16, (uint64_t)ngs * (uint64_t)ngs * (uint64_t)D) ||
        rt_l3_overlap(x, pe)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_POS_EMBED_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, ppe = pe->dev_ptr;
    uint32_t ugt = (uint32_t)gt, ugh = (uint32_t)gh, ugw = (uint32_t)gw;
    uint32_t ums = (uint32_t)ms, ungs = (uint32_t)ngs, uD = (uint32_t)D;
    void *params[] = {&px, &ppe, &ugt, &ugh, &ugw, &ums, &ungs, &uD};
    return rt_vlm_launch(st, RT_VLM_FN_ADD_POS, (unsigned)N, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_VIT_ROPE_TABLE cos sin grid_t grid_h grid_w merge head_dim theta */
static int rt_vlm_vit_rope_table(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *c, *s;
    int gt = 0, gh = 0, gw = 0, ms = 0, hd = 0;
    char *end = NULL;
    double theta = strtod(a[7], &end);
    if (!rt_parse_int(a[2], &gt) || !rt_parse_int(a[3], &gh) || !rt_parse_int(a[4], &gw) ||
        !rt_parse_int(a[5], &ms) || !rt_parse_int(a[6], &hd) ||
        gt < 1 || gh < 1 || gw < 1 || ms < 1 || hd < 4 || (hd % 4) != 0 ||
        gt > 64 || gh > 1024 || gw > 1024 || ms > 8 || hd > 512 ||
        (gh % ms) != 0 || (gw % ms) != 0 ||
        !end || *end || !isfinite(theta) || !(theta > 1.0) ||
        !rt_l3_slot(st, a[0], false, &c) || !rt_l3_slot(st, a[1], false, &s)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ROPE_TABLE expects cos sin gt gh gw merge head_dim(%%4) theta>1");
        return -1;
    }
    uint64_t N = (uint64_t)gt * (uint64_t)gh * (uint64_t)gw;
    uint64_t half = (uint64_t)(hd / 2);
    if (!rt_l3_fits(c, DT_F32, N * half) || !rt_l3_fits(s, DT_F32, N * half) || rt_l3_overlap(c, s)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ROPE_TABLE: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_VLM_ERR("ERR_CAPTURE", "VLM_VIT_ROPE_TABLE uploads synchronously; call before capture");
        return -1;
    }
    size_t n = (size_t)(N * half);
    float *hc = (float *)malloc(n * sizeof(float));
    float *hs = (float *)malloc(n * sizeof(float));
    int qtr = hd / 4;
    double *inv = (double *)malloc((size_t)qtr * sizeof(double));
    if (!hc || !hs || !inv) {
        free(hc); free(hs); free(inv);
        RT_VLM_ERR("ERR_OOM", "VLM_VIT_ROPE_TABLE host buffers");
        return -1;
    }
    for (int k = 0; k < qtr; ++k) {
        inv[k] = 1.0 / pow(theta, (double)(2 * k) / (double)(2 * qtr));
    }
    int mh = gh / ms, mw = gw / ms;
    size_t tok = 0;
    for (int t = 0; t < gt; ++t) {
        for (int br = 0; br < mh; ++br) {
            for (int bc = 0; bc < mw; ++bc) {
                for (int ir = 0; ir < ms; ++ir) {
                    for (int ic = 0; ic < ms; ++ic) {
                        int r = br * ms + ir;
                        int col = bc * ms + ic;
                        for (int k = 0; k < qtr; ++k) {
                            double ar = (double)r * inv[k];
                            double ac = (double)col * inv[k];
                            hc[tok * (size_t)half + (size_t)k] = (float)cos(ar);
                            hs[tok * (size_t)half + (size_t)k] = (float)sin(ar);
                            hc[tok * (size_t)half + (size_t)(qtr + k)] = (float)cos(ac);
                            hs[tok * (size_t)half + (size_t)(qtr + k)] = (float)sin(ac);
                        }
                        tok++;
                    }
                }
            }
        }
    }
    bool cp1 = st->cu.cuMemcpyHtoDAsync_v2 &&
               st->cu.cuMemcpyHtoDAsync_v2(c->dev_ptr, hc, n * sizeof(float), st->cu.stream) == CUDA_SUCCESS;
    bool cp2 = cp1 &&
               st->cu.cuMemcpyHtoDAsync_v2(s->dev_ptr, hs, n * sizeof(float), st->cu.stream) == CUDA_SUCCESS;
    CUresult sr = cp1 ? rt_cuda_sync(st) : CUDA_SUCCESS;
    free(hc); free(hs); free(inv);
    if (!cp2 || sr != CUDA_SUCCESS) {
        st->poisoned = true;
        RT_VLM_ERR("ERR_SESSION_POISONED", "VLM_VIT_ROPE_TABLE upload failed");
        return -1;
    }
    return 1;
}

/* VLM_VIT_QKV_ROPE_PAD_BF16 qkv cos sin q_pad k_pad v_pad N H D D_pad */
static int rt_vlm_vit_qkv_rope_pad_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *ct, *stb, *qp, *kp, *vp;
    int N = 0, H = 0, D = 0, Dp = 0;
    if (!rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &H) ||
        !rt_parse_int(a[8], &D) || !rt_parse_int(a[9], &Dp) ||
        N < 1 || H < 1 || D < 4 || (D & 1) || Dp < D || Dp > 128 ||
        N > 65535 || H > 256 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], false, &ct) ||
        !rt_l3_slot(st, a[2], false, &stb) || !rt_l3_slot(st, a[3], false, &qp) ||
        !rt_l3_slot(st, a[4], false, &kp) || !rt_l3_slot(st, a[5], false, &vp)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16 expects qkv cos sin qp kp vp N H D D_pad(<=128)");
        return -1;
    }
    uint64_t qkv_n = (uint64_t)N * 3u * (uint64_t)H * (uint64_t)D;
    uint64_t tab_n = (uint64_t)N * (uint64_t)(D / 2);
    uint64_t pad_n = (uint64_t)H * (uint64_t)N * (uint64_t)Dp;
    if (!rt_l3_fits(qkv, DT_BF16, qkv_n) || !rt_l3_fits(ct, DT_F32, tab_n) ||
        !rt_l3_fits(stb, DT_F32, tab_n) || !rt_l3_fits(qp, DT_BF16, pad_n) ||
        !rt_l3_fits(kp, DT_BF16, pad_n) || !rt_l3_fits(vp, DT_BF16, pad_n)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16: dtype/shape mismatch");
        return -1;
    }
    const RtSlot *outs[] = {qp, kp, vp};
    const RtSlot *ins[] = {qkv, ct, stb};
    for (int i = 0; i < 3; ++i) {
        for (int j = i + 1; j < 3; ++j)
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16: outputs must be distinct");
                return -1;
            }
        for (int j = 0; j < 3; ++j)
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_QKV_ROPE_PAD_BF16: outputs must not overlap inputs");
                return -1;
            }
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pc = ct->dev_ptr, ps = stb->dev_ptr;
    CUdeviceptr pqp = qp->dev_ptr, pkp = kp->dev_ptr, pvp = vp->dev_ptr;
    uint32_t uN = (uint32_t)N, uH = (uint32_t)H, uD = (uint32_t)D, uDp = (uint32_t)Dp;
    void *params[] = {&pqkv, &pc, &ps, &pqp, &pkp, &pvp, &uN, &uH, &uD, &uDp};
    return rt_vlm_launch(st, RT_VLM_FN_VIT_QKV_ROPE_PAD, (unsigned)uN, (unsigned)uH, 128u, params,
                         errcode, errbuf, errsz);
}

/* VLM_VIT_ATTN_UNPAD_BF16 o_pad out N H D D_pad */
static int rt_vlm_vit_attn_unpad_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *op, *out;
    int N = 0, H = 0, D = 0, Dp = 0;
    if (!rt_parse_int(a[2], &N) || !rt_parse_int(a[3], &H) ||
        !rt_parse_int(a[4], &D) || !rt_parse_int(a[5], &Dp) ||
        N < 1 || H < 1 || D < 1 || Dp < D || Dp > 128 || N > 65535 || H > 256 ||
        !rt_l3_slot(st, a[0], false, &op) || !rt_l3_slot(st, a[1], false, &out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ATTN_UNPAD_BF16 expects o_pad out N H D D_pad(<=128)");
        return -1;
    }
    if (!rt_l3_fits(op, DT_BF16, (uint64_t)H * (uint64_t)N * (uint64_t)Dp) ||
        !rt_l3_fits(out, DT_BF16, (uint64_t)N * (uint64_t)H * (uint64_t)D) ||
        rt_l3_overlap(op, out)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_VIT_ATTN_UNPAD_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pop = op->dev_ptr, pout = out->dev_ptr;
    uint32_t uN = (uint32_t)N, uH = (uint32_t)H, uD = (uint32_t)D, uDp = (uint32_t)Dp;
    void *params[] = {&pop, &pout, &uN, &uH, &uD, &uDp};
    return rt_vlm_launch(st, RT_VLM_FN_VIT_ATTN_UNPAD, (unsigned)uN, (unsigned)uH, 128u, params,
                         errcode, errbuf, errsz);
}

/* VLM_MROPE_GATHER pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w */
static int rt_vlm_mrope_gather(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pos, *ct, *stb, *co, *so;
    int S = 0, half = 0, mctx = 0, sh = 0, sw = 0;
    if (!rt_parse_int(a[5], &S) || !rt_parse_int(a[6], &half) || !rt_parse_int(a[7], &mctx) ||
        !rt_parse_int(a[8], &sh) || !rt_parse_int(a[9], &sw) ||
        S < 1 || half < 1 || mctx < 1 || sh < 0 || sw < 0 || sh > half || sw > half || S > 65535 || half > 2048 ||
        !rt_l3_slot(st, a[0], false, &pos) || !rt_l3_slot(st, a[1], false, &ct) ||
        !rt_l3_slot(st, a[2], false, &stb) || !rt_l3_slot(st, a[3], false, &co) ||
        !rt_l3_slot(st, a[4], false, &so)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_MROPE_GATHER expects pos_3d cos_tab sin_tab cos_out sin_out S half max_ctx sec_h sec_w");
        return -1;
    }
    if (!rt_l3_fits(pos, DT_I32, 3u * (uint64_t)S) ||
        !rt_l3_fits(ct, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(stb, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(co, DT_F32, (uint64_t)S * (uint64_t)half) ||
        !rt_l3_fits(so, DT_F32, (uint64_t)S * (uint64_t)half) ||
        rt_l3_overlap(co, so) || rt_l3_overlap(co, ct) || rt_l3_overlap(co, stb) || rt_l3_overlap(co, pos) ||
        rt_l3_overlap(so, ct) || rt_l3_overlap(so, stb) || rt_l3_overlap(so, pos)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_MROPE_GATHER: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = pos->dev_ptr, pct = ct->dev_ptr, pst = stb->dev_ptr, pco = co->dev_ptr, pso = so->dev_ptr;
    uint32_t uS = (uint32_t)S, uh = (uint32_t)half, um = (uint32_t)mctx, ush = (uint32_t)sh, usw = (uint32_t)sw;
    void *params[] = {&pp, &pct, &pst, &pco, &pso, &uS, &uh, &um, &ush, &usw};
    return rt_vlm_launch(st, RT_VLM_FN_MROPE_GATHER, (unsigned)uS, 1u, 128u, params, errcode, errbuf, errsz);
}

/* VLM_SCATTER_BF16 dst src indices K S D mode */
static int rt_vlm_scatter_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *dst, *src, *idx;
    int K = 0, S = 0, D = 0, mode = 0;
    if (!rt_parse_int(a[3], &K) || !rt_parse_int(a[4], &S) ||
        !rt_parse_int(a[5], &D) || !rt_parse_int(a[6], &mode) ||
        K < 1 || S < 1 || D < 1 || (mode != 0 && mode != 1) || K > 65535 || D > 16384 ||
        !rt_l3_slot(st, a[0], false, &dst) || !rt_l3_slot(st, a[1], false, &src) ||
        !rt_l3_slot(st, a[2], false, &idx)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_SCATTER_BF16 expects dst src indices K S D mode(0|1)");
        return -1;
    }
    if (!rt_l3_fits(dst, DT_BF16, (uint64_t)S * (uint64_t)D) ||
        !rt_l3_fits(src, DT_BF16, (uint64_t)K * (uint64_t)D) ||
        !rt_l3_fits(idx, DT_I32, (uint64_t)K) ||
        rt_l3_overlap(dst, src) || rt_l3_overlap(dst, idx)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_SCATTER_BF16: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pd = dst->dev_ptr, ps = src->dev_ptr, pi = idx->dev_ptr;
    uint32_t uK = (uint32_t)K, uS = (uint32_t)S, uD = (uint32_t)D, um = (uint32_t)mode;
    void *params[] = {&pd, &ps, &pi, &uK, &uS, &uD, &um};
    return rt_vlm_launch(st, RT_VLM_FN_SCATTER, (unsigned)uK, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_ROPE_GATHER_DELTA pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx */
static int rt_vlm_rope_gather_delta(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *pos, *del, *ct, *stb, *cr, *sr;
    int B = 0, half = 0, mctx = 0;
    if (!rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &half) || !rt_parse_int(a[8], &mctx) ||
        B < 1 || B > 65535 || half < 1 || half > 2048 || mctx < 1 ||
        !rt_l3_slot(st, a[0], false, &pos) || !rt_l3_slot(st, a[1], false, &del) ||
        !rt_l3_slot(st, a[2], false, &ct) || !rt_l3_slot(st, a[3], false, &stb) ||
        !rt_l3_slot(st, a[4], false, &cr) || !rt_l3_slot(st, a[5], false, &sr)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ROPE_GATHER_DELTA expects pos deltas cos_tab sin_tab cos_rows sin_rows B half max_ctx");
        return -1;
    }
    if (!rt_l3_fits(pos, DT_I32, (uint64_t)B) || !rt_l3_fits(del, DT_I32, (uint64_t)B) ||
        !rt_l3_fits(ct, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(stb, DT_F32, (uint64_t)mctx * (uint64_t)half) ||
        !rt_l3_fits(cr, DT_F32, (uint64_t)B * (uint64_t)half) ||
        !rt_l3_fits(sr, DT_F32, (uint64_t)B * (uint64_t)half) ||
        rt_l3_overlap(cr, sr) || rt_l3_overlap(cr, ct) || rt_l3_overlap(cr, stb) || rt_l3_overlap(cr, pos) ||
        rt_l3_overlap(cr, del) || rt_l3_overlap(sr, ct) || rt_l3_overlap(sr, stb) || rt_l3_overlap(sr, pos) ||
        rt_l3_overlap(sr, del)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ROPE_GATHER_DELTA: dtype/shape/aliasing mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pp = pos->dev_ptr, pd = del->dev_ptr, pct = ct->dev_ptr, pst = stb->dev_ptr;
    CUdeviceptr pcr = cr->dev_ptr, psr = sr->dev_ptr;
    uint32_t uB = (uint32_t)B, uh = (uint32_t)half, um = (uint32_t)mctx;
    void *params[] = {&pp, &pd, &pct, &pst, &pcr, &psr, &uB, &uh, &um};
    return rt_vlm_launch(st, RT_VLM_FN_ROPE_GATHER_DELTA, (unsigned)uB, 1u, 128u, params, errcode, errbuf, errsz);
}

/* VLM_ADD_BF16 a b dst N */
static int rt_vlm_add_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sa, *sb, *sd;
    int N = 0;
    if (!rt_parse_int(a[3], &N) || N < 1 ||
        !rt_l3_slot(st, a[0], false, &sa) || !rt_l3_slot(st, a[1], false, &sb) ||
        !rt_l3_slot(st, a[2], false, &sd)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_BF16 expects a b dst N");
        return -1;
    }
    if (!rt_l3_fits(sa, DT_BF16, (uint64_t)N) || !rt_l3_fits(sb, DT_BF16, (uint64_t)N) ||
        !rt_l3_fits(sd, DT_BF16, (uint64_t)N)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_ADD_BF16: dtype/shape mismatch");
        return -1;
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pa = sa->dev_ptr, pb = sb->dev_ptr, pd = sd->dev_ptr;
    uint32_t uN = (uint32_t)N;
    unsigned gx = (unsigned)(((uint64_t)uN + 255u) / 256u);
    void *params[] = {&pa, &pb, &pd, &uN};
    return rt_vlm_launch(st, RT_VLM_FN_ADD_BF16, gx, 1u, 256u, params, errcode, errbuf, errsz);
}

/* VLM_PREFILL_QKNORM_MROPE_KV_BF16 qkv qnw knw cos sin slots qo ko vo kc vc S Hq Hkv D bs eps */
static int rt_vlm_prefill_qknorm_mrope_kv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *qkv, *qnw, *knw, *cm, *sm, *slots, *qo, *ko, *vo, *kc, *vc;
    int S = 0, Hq = 0, Hkv = 0, D = 0, bs = 0;
    char *end = NULL;
    double eps = strtod(a[16], &end);
    if (!rt_parse_int(a[11], &S) || !rt_parse_int(a[12], &Hq) || !rt_parse_int(a[13], &Hkv) ||
        !rt_parse_int(a[14], &D) || !rt_parse_int(a[15], &bs) ||
        S < 1 || Hq < 1 || Hkv < 1 || D < 2 || (D & 1) || bs < 1 ||
        S > 65535 || Hq > 1024 || Hkv > 1024 || D > 4096 || bs > 1024 ||
        !end || *end || !isfinite(eps) || eps < 0.0 ||
        !rt_l3_slot(st, a[0], false, &qkv) || !rt_l3_slot(st, a[1], true, &qnw) ||
        !rt_l3_slot(st, a[2], true, &knw) || !rt_l3_slot(st, a[3], false, &cm) ||
        !rt_l3_slot(st, a[4], false, &sm) || !rt_l3_slot(st, a[5], false, &slots) ||
        !rt_l3_slot(st, a[6], false, &qo) || !rt_l3_slot(st, a[7], false, &ko) ||
        !rt_l3_slot(st, a[8], false, &vo) || !rt_l3_slot(st, a[9], false, &kc) ||
        !rt_l3_slot(st, a[10], false, &vc)) {
        RT_VLM_ERR("ERR_INVALID_ARG",
                   "VLM_PREFILL_QKNORM_MROPE_KV_BF16 expects qkv qnw knw cos sin slots qo ko vo kc vc S Hq Hkv D bs eps");
        return -1;
    }
    uint64_t nheads = (uint64_t)Hq + 2u * (uint64_t)Hkv;
    uint64_t blk_elems = (uint64_t)Hkv * (uint64_t)bs * (uint64_t)D;
    if (!rt_l3_fits(qkv, DT_BF16, (uint64_t)S * nheads * (uint64_t)D) ||
        (qnw && !rt_l3_fits(qnw, DT_BF16, (uint64_t)D)) ||
        (knw && !rt_l3_fits(knw, DT_BF16, (uint64_t)D)) ||
        !rt_l3_fits(cm, DT_F32, (uint64_t)S * (uint64_t)(D / 2)) ||
        !rt_l3_fits(sm, DT_F32, (uint64_t)S * (uint64_t)(D / 2)) ||
        !rt_l3_fits(slots, DT_I32, (uint64_t)S) ||
        !rt_l3_fits(qo, DT_BF16, (uint64_t)Hq * (uint64_t)S * (uint64_t)D) ||
        !rt_l3_fits(ko, DT_BF16, (uint64_t)Hkv * (uint64_t)S * (uint64_t)D) ||
        !rt_l3_fits(vo, DT_BF16, (uint64_t)Hkv * (uint64_t)S * (uint64_t)D) ||
        kc->dtype != DT_BF16 || vc->dtype != DT_BF16 || kc->numel != vc->numel ||
        kc->numel == 0 || ((uint64_t)kc->numel % blk_elems) != 0) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: dtype or shape mismatch");
        return -1;
    }
    uint64_t nblocks = (uint64_t)kc->numel / blk_elems;
    uint64_t nslots64 = nblocks * (uint64_t)bs;
    if (nslots64 > 0x7fffffffULL) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: slot overflow");
        return -1;
    }
    const RtSlot *outs[] = {qo, ko, vo, kc, vc};
    const RtSlot *ins[] = {qkv, qnw, knw, cm, sm, slots};
    for (int i = 0; i < 5; ++i) {
        for (int j = i + 1; j < 5; ++j)
            if (rt_l3_overlap(outs[i], outs[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: outputs must be distinct");
                return -1;
            }
        for (int j = 0; j < 6; ++j)
            if (rt_l3_overlap(outs[i], ins[j])) {
                RT_VLM_ERR("ERR_INVALID_ARG", "VLM_PREFILL_QKNORM_MROPE_KV_BF16: outputs must not overlap inputs");
                return -1;
            }
    }
    if (!rt_vlm_ensure_module(st, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pqkv = qkv->dev_ptr, pqnw = qnw ? qnw->dev_ptr : 0, pknw = knw ? knw->dev_ptr : 0;
    CUdeviceptr pcm = cm->dev_ptr, psm = sm->dev_ptr, psl = slots->dev_ptr;
    CUdeviceptr pqo = qo->dev_ptr, pko = ko->dev_ptr, pvo = vo->dev_ptr, pkc = kc->dev_ptr, pvc = vc->dev_ptr;
    uint32_t uS = (uint32_t)S, uHq = (uint32_t)Hq, uHkv = (uint32_t)Hkv, uD = (uint32_t)D;
    uint32_t ubs = (uint32_t)bs, unslots = (uint32_t)nslots64;
    float feps = (float)eps;
    uint64_t warps = (uint64_t)uS * nheads;
    unsigned gx = (unsigned)((warps + 3u) / 4u);
    void *params[] = {&pqkv, &pqnw, &pknw, &pcm, &psm, &psl, &pqo, &pko, &pvo, &pkc, &pvc,
                      &uS, &uHq, &uHkv, &uD, &ubs, &unslots, &feps};
    return rt_vlm_launch(st, RT_VLM_FN_PREFILL_QKNORM_MROPE_KV, gx, 1u, 128u, params, errcode, errbuf, errsz);
}

/* VLM_FLASH_FWD_D80 q k v o lse norm B Hq Hkv Sq Sk scale causal [tok72|bshd]
 * D=80 BF16 Tensor-Core FlashAttention-2 forward for ViT (D_h=72, padded to 80).
 * bshd=0: BHSD [B*H, S, 80]; bshd=1: BSHD [B, S, H, 80]; bshd=2 (tok72): BHSD in -> [B*Sq, Hq*72] out. */
static int rt_vlm_flash_fwd_d80(RtState *st, char **a, int bshd, char *errcode, char *errbuf, size_t errsz) {
    if (!st->cu.vlm_flash_d80_fn) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM_FLASH_FWD_D80: call VLM_PREPARE first");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    RtSlot *sq = NULL, *sk = NULL, *sv = NULL, *so = NULL, *slse = NULL, *snorm = NULL;
    int B = 0, Hq = 0, Hkv = 0, Sq = 0, Sk = 0, causal = 0;
    float scale = 0.0f;
    char *scale_end = NULL;
    uint64_t h_q = 0, h_k = 0, h_v = 0, h_o = 0, h_lse = 0, h_norm = 0;
    /* Parse scalar args first (before any overflow-prone arithmetic). */
    if (!rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &Hq) || !rt_parse_int(a[8], &Hkv) ||
        !rt_parse_int(a[9], &Sq) || !rt_parse_int(a[10], &Sk) ||
        a[11][0] == '\0' || isspace((unsigned char)a[11][0]) ||
        (scale = strtof(a[11], &scale_end), scale_end == a[11] || *scale_end != '\0' ||
         !isfinite(scale) || !(scale > 0.0f) || !isfinite(scale * 1.4426950408889634f)) ||
        !rt_parse_int(a[12], &causal) ||
        B < 1 || Hq < 1 || Hkv < 1 || Sq < 1 || Sk < 1 ||
        Sq > 16777215 || Sk > 16777215 || (causal != 0 && causal != 1) ||
        Hq < Hkv || (Hq % Hkv) != 0 || (int64_t)B * Hq > 65535) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80 expects q k v o lse norm B Hq Hkv Sq Sk scale(>0) causal [tok72|bshd]");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    /* Parse and resolve slot handles (all must be CUDA device slots). */
    if (!rt_parse_u64(a[0], &h_q) || !rt_parse_u64(a[1], &h_k) ||
        !rt_parse_u64(a[2], &h_v) || !rt_parse_u64(a[3], &h_o) ||
        !rt_parse_u64(a[4], &h_lse) || !rt_parse_u64(a[5], &h_norm) ||
        !rt_l3_slot(st, a[0], false, &sq) || !rt_l3_slot(st, a[1], false, &sk) ||
        !rt_l3_slot(st, a[2], false, &sv) || !rt_l3_slot(st, a[3], false, &so) ||
        !rt_l3_slot(st, a[4], false, &slse)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: invalid or stale slot handle");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    /* [C1] Resolve norm handle (0 = no normalizer, else must be valid CUDA f32 slot). */
    if (h_norm != 0) {
        if (!rt_l3_slot(st, a[5], false, &snorm) || !snorm) {
            RT_VLM_ERR("ERR_STALE_HANDLE", "VLM_FLASH_FWD_D80: stale norm handle");
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            return -1;
        }
        if (snorm->dtype != DT_F32 || snorm->numel < (int64_t)2 * B * Hq * Sq) {
            RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: norm must be f32 with >= 2*B*Hq*Sq elements");
            if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
            return -1;
        }
    }
    /* [C2] Overflow-safe bounds, then validate dtypes, shapes, alignment, and non-overlap. */
    int64_t qn = (int64_t)B * Hq * Sq * 80, kn = (int64_t)B * Hkv * Sk * 80;
    int64_t on = (bshd == 2) ? ((int64_t)B * Hq * Sq * 72) : qn;
    int64_t lsen = (int64_t)B * Hq * Sq;
    if (sq->dtype != DT_BF16 || sk->dtype != DT_BF16 || sv->dtype != DT_BF16 || so->dtype != DT_BF16 ||
        slse->dtype != DT_F32 || sq->numel < qn || sk->numel < kn || sv->numel < kn ||
        so->numel < on || slse->numel < lsen ||
        ((sq->dev_ptr | sk->dev_ptr | sv->dev_ptr) & 15u) ||
        ((so->dev_ptr | slse->dev_ptr | (snorm ? snorm->dev_ptr : 0u)) & 3u)) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: dtype/shape/alignment mismatch (need bf16 q/k/v/o, f32 lse)");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    if (rt_l3_overlap(so, sq) || rt_l3_overlap(so, sk) || rt_l3_overlap(so, sv) || rt_l3_overlap(so, slse) ||
        rt_l3_overlap(slse, sq) || rt_l3_overlap(slse, sk) || rt_l3_overlap(slse, sv) ||
        (snorm && (rt_l3_overlap(snorm, sq) || rt_l3_overlap(snorm, sk) || rt_l3_overlap(snorm, sv) ||
                   rt_l3_overlap(snorm, so) || rt_l3_overlap(snorm, slse)))) {
        RT_VLM_ERR("ERR_INVALID_ARG", "VLM_FLASH_FWD_D80: outputs must not alias inputs or each other");
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        return -1;
    }
    int64_t grid_y = (int64_t)B * Hq;
    /* [C4] Pin handles for CUDA Graph capture. */
    if (st->cu.is_capturing) {
        uint64_t hs[6];
        int nh = 0;
        hs[nh++] = h_q; hs[nh++] = h_k; hs[nh++] = h_v;
        hs[nh++] = h_o; hs[nh++] = h_lse;
        if (snorm) hs[nh++] = h_norm;
        if (!rt_cuda_flash_capture_slots(st, hs, nh, errcode, errbuf, errsz)) {
            rt_cgraph_mark_failed(st);
            return -1;
        }
    }
    int groups = Hq / Hkv;
    CUdeviceptr pq = sq->dev_ptr, pk = sk->dev_ptr, pv = sv->dev_ptr, po = so->dev_ptr;
    CUdeviceptr plse = slse->dev_ptr;
    CUdeviceptr pnorm = snorm ? snorm->dev_ptr : (CUdeviceptr)0;
    unsigned gy = (unsigned)grid_y;
    bool use_bm128 = st->cu.vlm_flash_d80_bm128_fn != NULL && causal == 0 && groups == 1 &&
                     (bshd == 0 || bshd == 2) && Sq >= 1024;
    CUresult r;
    if (use_bm128) {
        int out_tok72 = (bshd == 2) ? 1 : 0;
        void *params[] = {&pq, &pk, &pv, &po, &plse, &Sq, &Sk, &Hq, &scale, &pnorm, &out_tok72};
        unsigned gx = (unsigned)((Sq + 127) / 128);
        r = st->cu.cuLaunchKernel(st->cu.vlm_flash_d80_bm128_fn, gx, gy, 1u, 256u, 1u, 1u,
                                  RT_VLM_D80_SMEM_BM128, st->cu.stream, params, NULL);
    } else {
        void *params[] = {&pq, &pk, &pv, &po, &plse, &Sq, &Sk, &Hq, &groups, &scale, &causal, &pnorm, &bshd};
        unsigned gx = (unsigned)((Sq + 63) / 64);
        r = st->cu.cuLaunchKernel(st->cu.vlm_flash_d80_fn, gx, gy, 1u, 128u, 1u, 1u,
                                  RT_VLM_D80_SMEM_BM64, st->cu.stream, params, NULL);
    }
    if (r != CUDA_SUCCESS) {
        if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
        RT_VLM_ERR("ERR_CUDA", "VLM_FLASH_FWD_D80 launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Returns 1 handled OK, -1 handled error, 0 not a VLM_ verb. */
static int rt_cuda_vlm_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                    char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    (void)psz;
    if (strncmp(verb, "VLM_", 4) != 0) return 0;
    payload[0] = '\0';
    static const struct { const char *name; int nargs; } verbs[] = {
        {"VLM_PREPARE", 0},
        {"VLM_PATCHIFY_RGB_BF16", 7},
        {"VLM_ADD_POS_EMBED_BF16", 8},
        {"VLM_VIT_ROPE_TABLE", 8},
        {"VLM_VIT_QKV_ROPE_PAD_BF16", 10},
        {"VLM_VIT_ATTN_UNPAD_BF16", 6},
        {"VLM_MROPE_GATHER", 10},
        {"VLM_SCATTER_BF16", 7},
        {"VLM_ROPE_GATHER_DELTA", 9},
        {"VLM_ADD_BF16", 4},
        {"VLM_PREFILL_QKNORM_MROPE_KV_BF16", 17},
        {"VLM_FLASH_FWD_D80", 13},
    };
    int vi = -1;
    for (int i = 0; i < (int)(sizeof(verbs) / sizeof(verbs[0])); ++i) {
        if (strcmp(verb, verbs[i].name) == 0) vi = i;
    }
    if (vi < 0) {
        RT_VLM_ERR("ERR_PARSE", "unknown VLM verb");
        return -1;
    }
    int d80_bshd = 0;
    bool d80_opt = false;
    if (vi == 11 && ntoks == 3 + 14) {
        if (strcmp(toks[3 + 13], "tok72") == 0) { d80_bshd = 2; d80_opt = true; }
        else if (strcmp(toks[3 + 13], "bshd") == 0) { d80_bshd = 1; d80_opt = true; }
    }
    if (ntoks != 3 + verbs[vi].nargs && !d80_opt) {
        RT_VLM_ERR("ERR_PARSE", "%s expects %d arguments", verb, verbs[vi].nargs);
        return -1;
    }
    if (!rt_l3_supported(st)) {
        RT_VLM_ERR("ERR_UNSUPPORTED", "VLM kernels require an sm_80+ NVIDIA CUDA device");
        return -1;
    }
    char **a = toks + 3;
    switch (vi) {
        case 0:
            return rt_vlm_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_q3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_l3_ensure_module(st, errcode, errbuf, errsz) &&
                   rt_w4t_ensure_module(st, errcode, errbuf, errsz) ? 1 : -1;
        case 1: return rt_vlm_patchify_rgb_bf16(st, a, errcode, errbuf, errsz);
        case 2: return rt_vlm_add_pos_embed_bf16(st, a, errcode, errbuf, errsz);
        case 3: return rt_vlm_vit_rope_table(st, a, errcode, errbuf, errsz);
        case 4: return rt_vlm_vit_qkv_rope_pad_bf16(st, a, errcode, errbuf, errsz);
        case 5: return rt_vlm_vit_attn_unpad_bf16(st, a, errcode, errbuf, errsz);
        case 6: return rt_vlm_mrope_gather(st, a, errcode, errbuf, errsz);
        case 7: return rt_vlm_scatter_bf16(st, a, errcode, errbuf, errsz);
        case 8: return rt_vlm_rope_gather_delta(st, a, errcode, errbuf, errsz);
        case 9: return rt_vlm_add_bf16(st, a, errcode, errbuf, errsz);
        case 10: return rt_vlm_prefill_qknorm_mrope_kv(st, a, errcode, errbuf, errsz);
        case 11: return rt_vlm_flash_fwd_d80(st, a, d80_bshd, errcode, errbuf, errsz);
        default: return -1;
    }
}

#endif /* ALIEN_ML_RT_CUDA_VLM_H */
