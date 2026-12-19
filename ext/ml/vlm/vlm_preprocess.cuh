/* AlienVLM Fused CUDA Per-Frame Bicubic Antialias Resize, Normalization, & Patchify (<= 350 lines).
 * Matches Pillow 13.0.0 PIL.Image.Resampling.BICUBIC (still images) and TorchvisionBackend
 * BICUBIC antialias=True (video) to <= 1 LSB, plus direct window-ordered strided half-patchify.
 */
#ifndef ALIEN_VLM_PREPROCESS_CUH
#define ALIEN_VLM_PREPROCESS_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <stdint.h>

__device__ __forceinline__ float vlm_cubic_pil(float x) {
    /* Catmull-Rom cubic filter (a = -0.5), matching Pillow & torchvision BICUBIC. */
    x = fabsf(x);
    if (x < 1.0f) return ((1.5f * x - 2.5f) * x) * x + 1.0f;
    if (x < 2.0f) return ((-0.5f * x + 2.5f) * x - 4.0f) * x + 2.0f;
    return 0.0f;
}

/* Horizontal bicubic antialias pass: [H_in, W_in, 3] u8 -> [H_in, W_out, 3] u8. */
__global__ void k_vlm_bicubic_horiz_u8(const uint8_t *__restrict__ src, uint8_t *__restrict__ dst,
                                       int H_in, int W_in, int W_out) {
    int ox = blockIdx.x * blockDim.x + threadIdx.x;
    int y  = blockIdx.y * blockDim.y + threadIdx.y;
    if (ox >= W_out || y >= H_in) return;
    float scale = (float)W_in / (float)W_out;
    float support = (scale > 1.0f) ? (2.0f * scale) : 2.0f;
    float inv_scale = (scale > 1.0f) ? (1.0f / scale) : 1.0f;
    float center = ((float)ox + 0.5f) * scale;
    int xmin = (int)floorf(center - support); if (xmin < 0) xmin = 0;
    int xmax = (int)ceilf(center + support);  if (xmax > W_in) xmax = W_in;
    float wsum = 0.0f, acc0 = 0.0f, acc1 = 0.0f, acc2 = 0.0f;
    const uint8_t *row = src + ((size_t)y * (size_t)W_in) * 3u;
    for (int ix = xmin; ix < xmax; ++ix) {
        float w = vlm_cubic_pil(((float)ix + 0.5f - center) * inv_scale);
        wsum += w;
        const uint8_t *px = row + ix * 3;
        acc0 += w * (float)px[0];
        acc1 += w * (float)px[1];
        acc2 += w * (float)px[2];
    }
    float inv = (wsum > 0.0f) ? (1.0f / wsum) : 0.0f;
    uint8_t *out = dst + ((size_t)y * (size_t)W_out + (size_t)ox) * 3u;
    int v0 = (int)floorf(acc0 * inv + 0.5f); out[0] = (uint8_t)(v0 < 0 ? 0 : (v0 > 255 ? 255 : v0));
    int v1 = (int)floorf(acc1 * inv + 0.5f); out[1] = (uint8_t)(v1 < 0 ? 0 : (v1 > 255 ? 255 : v1));
    int v2 = (int)floorf(acc2 * inv + 0.5f); out[2] = (uint8_t)(v2 < 0 ? 0 : (v2 > 255 ? 255 : v2));
}

/* Vertical bicubic antialias pass: [H_in, W_out, 3] u8 -> [H_out, W_out, 3] u8. */
__global__ void k_vlm_bicubic_vert_u8(const uint8_t *__restrict__ src, uint8_t *__restrict__ dst,
                                      int H_in, int H_out, int W_out) {
    int x  = blockIdx.x * blockDim.x + threadIdx.x;
    int oy = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= W_out || oy >= H_out) return;
    float scale = (float)H_in / (float)H_out;
    float support = (scale > 1.0f) ? (2.0f * scale) : 2.0f;
    float inv_scale = (scale > 1.0f) ? (1.0f / scale) : 1.0f;
    float center = ((float)oy + 0.5f) * scale;
    int ymin = (int)floorf(center - support); if (ymin < 0) ymin = 0;
    int ymax = (int)ceilf(center + support);  if (ymax > H_in) ymax = H_in;
    float wsum = 0.0f, acc0 = 0.0f, acc1 = 0.0f, acc2 = 0.0f;
    for (int iy = ymin; iy < ymax; ++iy) {
        float w = vlm_cubic_pil(((float)iy + 0.5f - center) * inv_scale);
        wsum += w;
        const uint8_t *px = src + ((size_t)iy * (size_t)W_out + (size_t)x) * 3u;
        acc0 += w * (float)px[0];
        acc1 += w * (float)px[1];
        acc2 += w * (float)px[2];
    }
    float inv = (wsum > 0.0f) ? (1.0f / wsum) : 0.0f;
    uint8_t *out = dst + ((size_t)oy * (size_t)W_out + (size_t)x) * 3u;
    int v0 = (int)floorf(acc0 * inv + 0.5f); out[0] = (uint8_t)(v0 < 0 ? 0 : (v0 > 255 ? 255 : v0));
    int v1 = (int)floorf(acc1 * inv + 0.5f); out[1] = (uint8_t)(v1 < 0 ? 0 : (v1 > 255 ? 255 : v1));
    int v2 = (int)floorf(acc2 * inv + 0.5f); out[2] = (uint8_t)(v2 < 0 ? 0 : (v2 > 255 ? 255 : v2));
}

/* Qwen2.5-VL direct window-ordered strided half-patchify:
 * Patch layout is [C=3, T=2, P=14, P=14] = 1176 BF16 elements per patch.
 * Writes one frame [H_out, W_out, 3] u8 into temporal half-slot `t_slot` (0, 1, or 2 = BOTH halves
 * for still images and odd-frame repeat!) directly at its window-permuted patch row! */
__global__ void k_vlm_qwen_patchify_frame(const uint8_t *__restrict__ rgb,
                                          __nv_bfloat16 *__restrict__ patches_win,
                                          const int32_t *__restrict__ reverse_index,
                                          int H_out, int W_out,
                                          int base_macro, int t_idx, int t_slot) {
    int grid_h = H_out / 14;
    int grid_w = W_out / 14;
    int llm_h = grid_h / 2;
    int llm_w = grid_w / 2;
    int total_patches_slice = grid_h * grid_w;
    int p_local = blockIdx.x;
    if (p_local >= total_patches_slice) return;

    /* 2x2 merge block ordering matching HF Qwen2VLImageProcessor:
     * (llm_h, llm_w, 2, 2) -> macro_local = (mh * llm_w + mw), sub = (sh * 2 + sw). */
    int macro_in_slice = p_local >> 2;
    int sub = p_local & 3;
    int mh = macro_in_slice / llm_w;
    int mw = macro_in_slice % llm_w;
    int sh = sub >> 1;
    int sw = sub & 1;
    int ph = mh * 2 + sh;
    int pw = mw * 2 + sw;

    int raster_macro = base_macro + t_idx * (llm_h * llm_w) + macro_in_slice;
    int win_macro = reverse_index[raster_macro]; /* win_pos where this raster macro lives */
    int win_patch_row = win_macro * 4 + sub;

    const float mean[3] = { 0.48145466f, 0.4578275f, 0.40821073f };
    const float inv_std[3] = { 1.0f / 0.26862954f, 1.0f / 0.26130258f, 1.0f / 0.27577711f };
    __nv_bfloat16 *dst = patches_win + (size_t)win_patch_row * 1176u;

    for (int idx = threadIdx.x; idx < 3 * 196; idx += blockDim.x) {
        int c  = idx / 196;
        int rem = idx % 196;
        int py = rem / 14;
        int px = rem % 14;
        int y  = ph * 14 + py;
        int x  = pw * 14 + px;
        float val = ((float)rgb[((size_t)y * (size_t)W_out + (size_t)x) * 3u + c] * (1.0f / 255.0f) - mean[c]) * inv_std[c];
        __nv_bfloat16 bval = __float2bfloat16_rn(val);
        /* Layout [C=3, T=2, 14, 14] -> stride C = 392, stride T = 196 */
        if (t_slot == 0 || t_slot == 2) dst[c * 392 + 0 * 196 + rem] = bval;
        if (t_slot == 1 || t_slot == 2) dst[c * 392 + 1 * 196 + rem] = bval;
    }
}

/* SigLIP-SO400M-Patch14-384 2D patchify: [384, 384, 3] u8 -> [729, 592] BF16 (588->592 zero-padded). */
__global__ void k_vlm_siglip_patchify_img(const uint8_t *__restrict__ rgb,
                                          __nv_bfloat16 *__restrict__ patches_out,
                                          int img_idx) {
    int p = blockIdx.x;
    if (p >= 729) return;
    int ph = p / 27;
    int pw = p % 27;
    __nv_bfloat16 *dst = patches_out + ((size_t)img_idx * 729u + (size_t)p) * 592u;
    for (int idx = threadIdx.x; idx < 592; idx += blockDim.x) {
        if (idx >= 588) {
            dst[idx] = __float2bfloat16_rn(0.0f);
        } else {
            int c = idx / 196;
            int rem = idx % 196;
            int y = ph * 14 + (rem / 14);
            int x = pw * 14 + (rem % 14);
            float v = (float)rgb[((size_t)y * 384u + (size_t)x) * 3u + c] * (2.0f / 255.0f) - 1.0f;
            dst[idx] = __float2bfloat16_rn(v);
        }
    }
}

/* Add bias + learned position embedding [729, 1152] modulo 729 per image for SigLIP. */
__global__ void k_vlm_siglip_add_bias_pos(__nv_bfloat16 *__restrict__ x,
                                          const __nv_bfloat16 *__restrict__ bias,
                                          const __nv_bfloat16 *__restrict__ pos_emb,
                                          int N_total, int H) {
    int row = blockIdx.x;
    if (row >= N_total) return;
    int p = row % 729;
    __nv_bfloat16 *xr = x + (size_t)row * H;
    const __nv_bfloat16 *pr = pos_emb + (size_t)p * H;
    for (int d = threadIdx.x; d < H; d += blockDim.x) {
        float v = __bfloat162float(xr[d]) + __bfloat162float(bias[d]) + __bfloat162float(pr[d]);
        xr[d] = __float2bfloat16_rn(v);
    }
}

static inline void vlm_launch_bicubic_resize(const uint8_t *src, uint8_t *tmp_horiz, uint8_t *dst,
                                             int H_in, int W_in, int H_out, int W_out, cudaStream_t stream) {
    dim3 b(16, 16);
    dim3 g1((W_out + 15) / 16, (H_in + 15) / 16);
    k_vlm_bicubic_horiz_u8<<<g1, b, 0, stream>>>(src, tmp_horiz, H_in, W_in, W_out);
    dim3 g2((W_out + 15) / 16, (H_out + 15) / 16);
    k_vlm_bicubic_vert_u8<<<g2, b, 0, stream>>>(tmp_horiz, dst, H_in, H_out, W_out);
}

#endif /* ALIEN_VLM_PREPROCESS_CUH */
