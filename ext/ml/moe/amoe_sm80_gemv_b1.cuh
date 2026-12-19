/* AlienMoE -- Dedicated B == 1 full-32-lane coalesced streaming warp-GEMV
 * kernels (sm_80) for BF16, FP8 W8A8/W8A16, and W4A16 (W4T): zero idle lanes,
 * 512B coalesced cache-line bursts per warp, whole-group-128 Split-K.
 */
#ifndef AMOE_SM80_GEMV_B1_CUH
#define AMOE_SM80_GEMV_B1_CUH

#include "amoe_sm80_ptx.cuh"
#include "alien_moe_cuda.h"

__device__ __forceinline__ float amoe_dot_bf16x8(uint4 a, uint4 b) {
    uint32_t ax[4] = {a.x, a.y, a.z, a.w};
    uint32_t bx[4] = {b.x, b.y, b.z, b.w};
    float acc = 0.0f;
    #pragma unroll
    for (int i = 0; i < 4; ++i) {
        float2 fa = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&ax[i]));
        float2 fb = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&bx[i]));
        acc += fa.x * fb.x + fa.y * fb.y;
    }
    return acc;
}

__device__ __forceinline__ float amoe_dot_e4m3x16_lut(
    const uint16_t *x_bf16, uint4 w16, const uint16_t *lut) {
    uint32_t ws[4] = {w16.x, w16.y, w16.z, w16.w};
    float acc = 0.0f;
    #pragma unroll
    for (int i = 0; i < 4; ++i) {
        uint32_t u = ws[i];
        uint32_t b01 = (uint32_t)lut[u & 0xFFu] | ((uint32_t)lut[(u >> 8) & 0xFFu] << 16);
        uint32_t b23 = (uint32_t)lut[(u >> 16) & 0xFFu] | ((uint32_t)lut[u >> 24] << 16);
        uint32_t x01 = *reinterpret_cast<const uint32_t *>(x_bf16 + i * 4);
        uint32_t x23 = *reinterpret_cast<const uint32_t *>(x_bf16 + i * 4 + 2);
        float2 fx0 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&x01));
        float2 fw0 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&b01));
        float2 fx1 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&x23));
        float2 fw1 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&b23));
        acc += fx0.x * fw0.x + fx0.y * fw0.y + fx1.x * fw1.x + fx1.y * fw1.y;
    }
    return acc;
}

__device__ __forceinline__ float amoe_dot_w4tx32(const uint16_t *x_bf16, uint4 w4) {
    uint32_t ws[4] = {w4.x, w4.y, w4.z, w4.w};
    float acc = 0.0f;
    #pragma unroll
    for (int i = 0; i < 4; ++i) {
        uint16_t dec[8];
        amoe_decode_w4t_u32_to_bf16x8(ws[i], dec);
        uint4 xv = *reinterpret_cast<const uint4 *>(x_bf16 + i * 8);
        acc += amoe_dot_bf16x8(xv, *reinterpret_cast<const uint4 *>(dec));
    }
    return acc;
}

__device__ __forceinline__ float amoe_warp_sum_fast(float v) {
    #pragma unroll
    for (int off = 16; off >= 1; off >>= 1) v += __shfl_xor_sync(0xffffffffu, v, off);
    return v;
}

/* Sub-warp sum over WIDTH lanes (WIDTH = 16 for BF16, 8 for FP8, 4 for W4A16). */
template <int WIDTH>
__device__ __forceinline__ float amoe_subwarp_sum(float v) {
    #pragma unroll
    for (int off = WIDTH >> 1; off >= 1; off >>= 1) v += __shfl_xor_sync(0xffffffffu, v, off);
    return v;
}

__device__ __forceinline__ void amoe_init_e4m3_lut(uint16_t *lut, int32_t tid) {
    for (int32_t i = tid; i < 256; i += 128) lut[i] = amoe_e4m3_to_bf16_fast((uint8_t)i);
}

/* B == 1 Fused Gate+Up GEMV: all 32 lanes active (2 groups/step BF16, 4 FP8, 8 W4). */
__global__ void __launch_bounds__(128)
amoe_sm80_gemv_b1_gate_up_kernel(
    const void *__restrict__ x_src, const float *__restrict__ s_x,
    const void *__restrict__ w_gu, const float *__restrict__ s_gu,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ inter_bf16, uint8_t *__restrict__ inter_fp8,
    float *__restrict__ s_inter, float *__restrict__ split_k_scratch,
    int32_t E, int32_t D, int32_t I, int32_t split_k, int32_t M_slots,
    int32_t dtype, int32_t fp8_scale_mode) {

    extern __shared__ uint16_t s_xbf[];
    __shared__ uint16_t s_lut[256];
    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t is_w8a8 = (dtype == AMOE_DTYPE_FP8_E4M3);
    int32_t is_w4 = (dtype == AMOE_DTYPE_W4A16);
    int32_t is_bf16 = (dtype == AMOE_DTYPE_BF16);
    int32_t is_blk128 = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                        (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int32_t is_pc = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                    (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);

    if (!is_bf16 && !is_w4) amoe_init_e4m3_lut(s_lut, tid);
    if (is_w8a8) {
        __syncthreads();
        const uint8_t *xb = static_cast<const uint8_t *>(x_src);
        for (int32_t k = tid * 4; k < D; k += 128 * 4) {
            uint32_t u = *reinterpret_cast<const uint32_t *>(xb + k);
            s_xbf[k + 0] = s_lut[u & 0xFFu];
            s_xbf[k + 1] = s_lut[(u >> 8) & 0xFFu];
            s_xbf[k + 2] = s_lut[(u >> 16) & 0xFFu];
            s_xbf[k + 3] = s_lut[u >> 24];
        }
    } else {
        const uint4 *x4 = reinterpret_cast<const uint4 *>(x_src);
        uint4 *s4 = reinterpret_cast<uint4 *>(s_xbf);
        for (int32_t i = tid; i < (D >> 3); i += 128) s4[i] = x4[i];
    }
    __syncthreads();

    int32_t total_tiles = tile_offsets[E];
    int32_t n_blocks = I >> 2;
    int32_t num_g = D >> 7;
    int32_t k_slice = (int32_t)blockIdx.z, m_tile = (int32_t)blockIdx.y, n_blk = (int32_t)blockIdx.x;
    if (m_tile >= total_tiles || n_blk >= n_blocks) return;

    uint64_t entry = tile_map[m_tile];
    int32_t e = (int32_t)(entry >> 32);
    if ((int32_t)(entry & 0xFFFFFFFFu) * 16 >= counts[e]) return;

    int32_t n = (n_blk << 2) + warp;
    int32_t p_row = padded_offsets[e];
    size_t slot = (size_t)offsets[e];
    int32_t g0 = (k_slice * num_g) / split_k;
    int32_t g1 = ((k_slice + 1) * num_g) / split_k;
    size_t row_bytes_w = is_bf16 ? ((size_t)D * 2u) : (is_w4 ? (size_t)(D >> 1) : (size_t)D);
    const uint8_t *wg = static_cast<const uint8_t *>(w_gu) + ((size_t)e * (2 * I) + n) * row_bytes_w;
    const uint8_t *wu = static_cast<const uint8_t *>(w_gu) + ((size_t)e * (2 * I) + I + n) * row_bytes_w;

    float g_out = 0.0f, u_out = 0.0f;
    if (is_bf16) {
        /* 32 lanes = 256 bf16/step = 2 groups of 128 at once! */
        for (int32_t k = (g0 << 7) + (lane << 3); k < (g1 << 7); k += 256) {
            uint4 xv = *reinterpret_cast<const uint4 *>(&s_xbf[k]);
            uint4 gw = *reinterpret_cast<const uint4 *>(wg + (size_t)k * 2u);
            uint4 uw = *reinterpret_cast<const uint4 *>(wu + (size_t)k * 2u);
            g_out += amoe_dot_bf16x8(xv, gw);
            u_out += amoe_dot_bf16x8(xv, uw);
        }
        g_out = amoe_warp_sum_fast(g_out);
        u_out = amoe_warp_sum_fast(u_out);
    } else if (is_w4) {
        /* 32 lanes = 8 sub-warps of 4 lanes; reduce full 128-elem group BEFORE scaling! */
        int32_t sg = lane >> 2, sl = lane & 3;
        for (int32_t gb = g0; gb < g1; gb += 8) {
            int32_t gr = gb + sg;
            float gi = 0.0f, ui = 0.0f;
            if (gr < g1) {
                uint4 gw = reinterpret_cast<const uint4 *>(wg + (size_t)gr * 64u)[sl];
                uint4 uw = reinterpret_cast<const uint4 *>(wu + (size_t)gr * 64u)[sl];
                gi = amoe_dot_w4tx32(&s_xbf[(gr << 7) + (sl << 5)], gw);
                ui = amoe_dot_w4tx32(&s_xbf[(gr << 7) + (sl << 5)], uw);
            }
            gi += __shfl_xor_sync(0xffffffffu, gi, 1);
            gi += __shfl_xor_sync(0xffffffffu, gi, 2);
            ui += __shfl_xor_sync(0xffffffffu, ui, 1);
            ui += __shfl_xor_sync(0xffffffffu, ui, 2);
            if (sl == 0 && gr < g1) {
                g_out += gi * s_gu[((size_t)e * num_g + gr) * (2 * I) + n];
                u_out += ui * s_gu[((size_t)e * num_g + gr) * (2 * I) + I + n];
            }
        }
        g_out = amoe_warp_sum_fast(g_out);
        u_out = amoe_warp_sum_fast(u_out);
    } else {
        /* FP8: 32 lanes = 4 sub-warps of 8 lanes; reduce full 128-elem group BEFORE scaling! */
        int32_t sg = lane >> 3, sl = lane & 7;
        for (int32_t gb = g0; gb < g1; gb += 4) {
            int32_t gr = gb + sg;
            float gi = 0.0f, ui = 0.0f;
            if (gr < g1) {
                uint4 gw = reinterpret_cast<const uint4 *>(wg + ((size_t)gr << 7))[sl];
                uint4 uw = reinterpret_cast<const uint4 *>(wu + ((size_t)gr << 7))[sl];
                gi = amoe_dot_e4m3x16_lut(&s_xbf[(gr << 7) + (sl << 4)], gw, s_lut);
                ui = amoe_dot_e4m3x16_lut(&s_xbf[(gr << 7) + (sl << 4)], uw, s_lut);
            }
            if (is_blk128) {
                gi += __shfl_xor_sync(0xffffffffu, gi, 1);
                gi += __shfl_xor_sync(0xffffffffu, gi, 2);
                gi += __shfl_xor_sync(0xffffffffu, gi, 4);
                ui += __shfl_xor_sync(0xffffffffu, ui, 1);
                ui += __shfl_xor_sync(0xffffffffu, ui, 2);
                ui += __shfl_xor_sync(0xffffffffu, ui, 4);
                if (sl == 0 && gr < g1) {
                    float sa = is_w8a8 ? s_x[gr] : 1.0f;
                    float sgb = s_gu[((size_t)e * (2 * I >> 7) + (n >> 7)) * num_g + gr];
                    float sub = s_gu[((size_t)e * (2 * I >> 7) + (I >> 7) + (n >> 7)) * num_g + gr];
                    g_out += gi * (sa * sgb);
                    u_out += ui * (sa * sub);
                }
            } else {
                g_out += gi;
                u_out += ui;
            }
        }
        g_out = amoe_warp_sum_fast(g_out);
        u_out = amoe_warp_sum_fast(u_out);
    }

    if (lane == 0) {
        if (split_k == 1) {
            if (is_pc) {
                float sa = is_w8a8 ? s_x[0] : 1.0f;
                g_out *= (sa * s_gu[(size_t)e * (2 * I) + n]);
                u_out *= (sa * s_gu[(size_t)e * (2 * I) + I + n]);
            }
            inter_bf16[(size_t)p_row * I + n] = amoe_f32_to_bf16_bits(amoe_swiglu(g_out, u_out));
        } else {
            float *sk = split_k_scratch + (((size_t)k_slice * (size_t)M_slots + slot) * (size_t)(2 * I));
            sk[n] = g_out;
            sk[I + n] = u_out;
        }
    }
    (void)inter_fp8; (void)s_inter;
}

/* B == 1 Down GEMV: all 32 lanes active, coalesced 512B bursts. */
__global__ void __launch_bounds__(128)
amoe_sm80_gemv_b1_down_kernel(
    const void *__restrict__ inter_in, const float *__restrict__ s_inter,
    const void *__restrict__ w_down, const float *__restrict__ s_down,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ y_perm, float *__restrict__ split_k_scratch,
    int32_t E, int32_t D, int32_t I, int32_t split_k, int32_t M_slots,
    int32_t dtype, int32_t fp8_scale_mode) {

    extern __shared__ uint16_t s_ibf[];
    __shared__ uint16_t s_lut[256];
    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t total_tiles = tile_offsets[E];
    int32_t m_tile = (int32_t)blockIdx.y, d_blk = (int32_t)blockIdx.x, k_slice = (int32_t)blockIdx.z;
    if (m_tile >= total_tiles || d_blk >= (D >> 2)) return;

    uint64_t entry = tile_map[m_tile];
    int32_t e = (int32_t)(entry >> 32);
    if ((int32_t)(entry & 0xFFFFFFFFu) * 16 >= counts[e]) return;

    int32_t p_row = padded_offsets[e];
    size_t slot = (size_t)offsets[e];
    int32_t is_w8a8 = (dtype == AMOE_DTYPE_FP8_E4M3);
    int32_t is_w4 = (dtype == AMOE_DTYPE_W4A16);
    int32_t is_bf16 = (dtype == AMOE_DTYPE_BF16);
    int32_t is_blk128 = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                        (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int32_t is_pc = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                    (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);

    if (!is_bf16 && !is_w4) amoe_init_e4m3_lut(s_lut, tid);
    if (is_w8a8) {
        __syncthreads();
        const uint8_t *ib = static_cast<const uint8_t *>(inter_in) + (size_t)p_row * I;
        for (int32_t k = tid * 4; k < I; k += 128 * 4) {
            uint32_t u = *reinterpret_cast<const uint32_t *>(ib + k);
            s_ibf[k + 0] = s_lut[u & 0xFFu];
            s_ibf[k + 1] = s_lut[(u >> 8) & 0xFFu];
            s_ibf[k + 2] = s_lut[(u >> 16) & 0xFFu];
            s_ibf[k + 3] = s_lut[u >> 24];
        }
    } else {
        const uint4 *i4 = reinterpret_cast<const uint4 *>(static_cast<const uint16_t *>(inter_in) + (size_t)p_row * I);
        uint4 *s4 = reinterpret_cast<uint4 *>(s_ibf);
        for (int32_t i = tid; i < (I >> 3); i += 128) s4[i] = i4[i];
    }
    __syncthreads();

    int32_t d = (d_blk << 2) + warp;
    int32_t num_g = I >> 7;
    int32_t g0 = (k_slice * num_g) / split_k;
    int32_t g1 = ((k_slice + 1) * num_g) / split_k;
    size_t row_bytes_w = is_bf16 ? ((size_t)I * 2u) : (is_w4 ? (size_t)(I >> 1) : (size_t)I);
    const uint8_t *wd = static_cast<const uint8_t *>(w_down) + ((size_t)e * D + d) * row_bytes_w;

    float out = 0.0f;
    if (is_bf16) {
        for (int32_t k = (g0 << 7) + (lane << 3); k < (g1 << 7); k += 256) {
            uint4 iv = *reinterpret_cast<const uint4 *>(&s_ibf[k]);
            uint4 ww = *reinterpret_cast<const uint4 *>(wd + (size_t)k * 2u);
            out += amoe_dot_bf16x8(iv, ww);
        }
        out = amoe_warp_sum_fast(out);
    } else if (is_w4) {
        int32_t sg = lane >> 2, sl = lane & 3;
        for (int32_t gb = g0; gb < g1; gb += 8) {
            int32_t gr = gb + sg;
            float inn = 0.0f;
            if (gr < g1) {
                uint4 ww = reinterpret_cast<const uint4 *>(wd + (size_t)gr * 64u)[sl];
                inn = amoe_dot_w4tx32(&s_ibf[(gr << 7) + (sl << 5)], ww);
            }
            inn += __shfl_xor_sync(0xffffffffu, inn, 1);
            inn += __shfl_xor_sync(0xffffffffu, inn, 2);
            if (sl == 0 && gr < g1)
                out += inn * s_down[((size_t)e * num_g + gr) * D + d];
        }
        out = amoe_warp_sum_fast(out);
    } else {
        int32_t sg = lane >> 3, sl = lane & 7;
        for (int32_t gb = g0; gb < g1; gb += 4) {
            int32_t gr = gb + sg;
            float inn = 0.0f;
            if (gr < g1) {
                uint4 ww = reinterpret_cast<const uint4 *>(wd + ((size_t)gr << 7))[sl];
                inn = amoe_dot_e4m3x16_lut(&s_ibf[(gr << 7) + (sl << 4)], ww, s_lut);
            }
            if (is_blk128) {
                inn += __shfl_xor_sync(0xffffffffu, inn, 1);
                inn += __shfl_xor_sync(0xffffffffu, inn, 2);
                inn += __shfl_xor_sync(0xffffffffu, inn, 4);
                if (sl == 0 && gr < g1) {
                    float sa = is_w8a8 ? s_inter[(size_t)p_row * num_g + gr] : 1.0f;
                    out += inn * (sa * s_down[((size_t)e * (D >> 7) + (d >> 7)) * num_g + gr]);
                }
            } else {
                out += inn;
            }
        }
        out = amoe_warp_sum_fast(out);
    }

    if (lane == 0) {
        if (split_k == 1) {
            if (is_pc) {
                float sa = is_w8a8 ? s_inter[p_row] : 1.0f;
                out *= (sa * s_down[(size_t)e * D + d]);
            }
            y_perm[slot * D + d] = amoe_f32_to_bf16_bits(out);
        } else {
            float *sk = split_k_scratch + (((size_t)k_slice * (size_t)M_slots + slot) * (size_t)D);
            sk[d] = out;
        }
    }
}

#endif /* AMOE_SM80_GEMV_B1_CUH */
