/* AlienMoE -- Prefill/m40 permute, deterministic gather Combine, and shared
 * ascending-k_slice Split-K Reduce (+SwiGLU/FP8-block128) epilogue kernels.
 */
#ifndef AMOE_PERMUTE_COMBINE_CUH
#define AMOE_PERMUTE_COMBINE_CUH

#include "amoe_common.cuh"
#include "alien_moe_cuda.h"

/* Prefill permute: padded X_perm (BF16 or FP8 + s_x), zeroing padding rows. */
__global__ void amoe_permute_prefill_kernel(
    const uint16_t *__restrict__ x_bf16,
    const int32_t *__restrict__ inv_padded_tok,
    const int32_t *__restrict__ padded_offsets,
    void *__restrict__ x_perm,
    float *__restrict__ s_x,
    int32_t E, int32_t D, int32_t is_w8a8, int32_t block_128) {
    int32_t total_p = padded_offsets[E];
    int32_t warp_id = (int32_t)((blockIdx.x * blockDim.x + threadIdx.x) >> 5);
    int32_t lane = (int32_t)(threadIdx.x & 31);
    int32_t stride = (int32_t)((gridDim.x * blockDim.x) >> 5);
    int32_t s_cols = block_128 ? (D >> 7) : 1;

    for (int32_t p = warp_id; p < total_p; p += stride) {
        int32_t tok = inv_padded_tok[p];
        if (!is_w8a8) {
            if (tok >= 0) {
                uint4 *dst4 = reinterpret_cast<uint4 *>(static_cast<uint16_t *>(x_perm) + (size_t)p * D);
                const uint4 *src4 = reinterpret_cast<const uint4 *>(x_bf16 + (size_t)tok * D);
                int32_t n4 = D >> 3;
                for (int32_t i = lane; i < n4; i += 32) dst4[i] = src4[i];
            }
        } else {
            uint8_t *dst = static_cast<uint8_t *>(x_perm) + (size_t)p * D;
            float *ds = s_x + (size_t)p * s_cols;
            if (tok >= 0) {
                amoe_quant_row_fp8(x_bf16 + (size_t)tok * D, D, dst, ds, block_128);
            } else {
                for (int32_t i = lane; i < D; i += 32) dst[i] = 0u;
                for (int32_t i = lane; i < s_cols; i += 32) ds[i] = 1.0f;
            }
        }
    }
}

/* m40 unpadded BF16 permute: 1 CTA (128 th) per token (1-read-K-write v4.u32). */
__global__ void amoe_permute_m40_kernel(
    const uint16_t *__restrict__ x_bf16,
    const float *__restrict__ topk_w,
    const int32_t *__restrict__ slot_map,
    uint16_t *__restrict__ out_x_perm,
    float *__restrict__ out_w_perm,
    int32_t B, int32_t K, int32_t D) {
    __shared__ int32_t s_slots[16];
    int32_t t = (int32_t)blockIdx.x;
    int32_t tid = (int32_t)threadIdx.x;
    if (t >= B) return;
    if (tid < K) {
        int32_t sl = slot_map[t * K + tid];
        s_slots[tid] = sl;
        if (sl >= 0) out_w_perm[sl] = topk_w[t * K + tid];
    }
    __syncthreads();
    int32_t n4 = D >> 3;
    const uint4 *src4 = reinterpret_cast<const uint4 *>(x_bf16 + (size_t)t * D);
    for (int32_t i = tid; i < n4; i += 128) {
        uint4 v = src4[i];
        for (int32_t k = 0; k < K; ++k) {
            int32_t sl = s_slots[k];
            if (sl >= 0) reinterpret_cast<uint4 *>(out_x_perm + (size_t)sl * D)[i] = v;
        }
    }
}

/* Single deterministic gather Combine (+ optional shared_out + NaN poison on fault). */
__global__ void amoe_combine_bf16_kernel(
    const uint16_t *__restrict__ y_perm,
    const int32_t *__restrict__ slot_map,
    const float *__restrict__ topk_w,
    const uint16_t *__restrict__ shared_out,
    uint16_t *__restrict__ y_out,
    int32_t B, int32_t K, int32_t D) {
    int32_t t = (int32_t)blockIdx.x;
    if (t >= B) return;
    __shared__ int32_t s_loc[16];
    __shared__ float w_loc[16];
    __shared__ int32_t s_fault;
    if (threadIdx.x == 0) {
        int32_t fault = 0;
        for (int32_t k = 0; k < K; ++k) {
            int32_t sl = slot_map[t * K + k];
            s_loc[k] = sl;
            w_loc[k] = topk_w[t * K + k];
            if (sl < 0) fault = 1;
        }
        s_fault = fault;
    }
    __syncthreads();
    int32_t fault = s_fault;
    uint16_t *dst = y_out + (size_t)t * D;
    const uint16_t *sh = shared_out ? (shared_out + (size_t)t * D) : nullptr;
    int32_t n4 = D >> 3;
    uint4 *dst4 = reinterpret_cast<uint4 *>(dst);
    const uint4 *sh4 = sh ? reinterpret_cast<const uint4 *>(sh) : nullptr;
    for (int32_t i = (int32_t)threadIdx.x; i < n4; i += (int32_t)blockDim.x) {
        if (fault) {
            dst4[i] = make_uint4(0x7FC07FC0u, 0x7FC07FC0u, 0x7FC07FC0u, 0x7FC07FC0u);
        } else {
            /* Contractual order: sum routed terms k=0..K-1 ascending, then add shared last. */
            float acc[8] = {0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f};
            for (int32_t k = 0; k < K; ++k) {
                uint4 v = reinterpret_cast<const uint4 *>(y_perm + (size_t)s_loc[k] * D)[i];
                float wk = w_loc[k];
                uint32_t wv[4] = {v.x, v.y, v.z, v.w};
                #pragma unroll
                for (int j = 0; j < 4; ++j) {
                    acc[2 * j]     = amoe_fadd_rn(acc[2 * j],     amoe_fmul_rn(wk, amoe_bf16_bits_to_f32((uint16_t)(wv[j] & 0xFFFFu))));
                    acc[2 * j + 1] = amoe_fadd_rn(acc[2 * j + 1], amoe_fmul_rn(wk, amoe_bf16_bits_to_f32((uint16_t)(wv[j] >> 16))));
                }
            }
            if (sh4) {
                uint4 sv = sh4[i];
                uint32_t sw[4] = {sv.x, sv.y, sv.z, sv.w};
                #pragma unroll
                for (int j = 0; j < 4; ++j) {
                    acc[2 * j]     = amoe_fadd_rn(acc[2 * j],     amoe_bf16_bits_to_f32((uint16_t)(sw[j] & 0xFFFFu)));
                    acc[2 * j + 1] = amoe_fadd_rn(acc[2 * j + 1], amoe_bf16_bits_to_f32((uint16_t)(sw[j] >> 16)));
                }
            }
            uint32_t o0 = amoe_f32_to_bf16_bits(acc[0]) | (uint32_t(amoe_f32_to_bf16_bits(acc[1])) << 16);
            uint32_t o1 = amoe_f32_to_bf16_bits(acc[2]) | (uint32_t(amoe_f32_to_bf16_bits(acc[3])) << 16);
            uint32_t o2 = amoe_f32_to_bf16_bits(acc[4]) | (uint32_t(amoe_f32_to_bf16_bits(acc[5])) << 16);
            uint32_t o3 = amoe_f32_to_bf16_bits(acc[6]) | (uint32_t(amoe_f32_to_bf16_bits(acc[7])) << 16);
            dst4[i] = make_uint4(o0, o1, o2, o3);
        }
    }
}

/* Deterministic ascending-k_slice Split-K Reduce+SwiGLU (shared across all dtypes). */
__global__ void amoe_splitk_reduce_swiglu_kernel(
    const float *__restrict__ split_k_scratch,
    const float *__restrict__ s_x_tok,
    const float *__restrict__ s_gu,
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    const int32_t *__restrict__ inv_padded_tok,
    uint16_t *__restrict__ inter_bf16,
    uint8_t *__restrict__ inter_fp8,
    float *__restrict__ s_inter,
    int32_t E, int32_t I, int32_t TM, int32_t split_k, int32_t M_slots,
    int32_t dtype, int32_t fp8_scale_mode) {

    int32_t total_tiles = tile_offsets[E];
    int32_t n_blk = (int32_t)blockIdx.x;
    int32_t g_row = (int32_t)blockIdx.y;
    int32_t tid = (int32_t)threadIdx.x;
    if (g_row >= total_tiles * TM) return;

    int32_t m_tile = g_row / TM, local_r = g_row % TM;
    uint64_t entry = tile_map[m_tile];
    int32_t e = (int32_t)(entry >> 32);
    int32_t r = (int32_t)(entry & 0xFFFFFFFFu) * TM + local_r;
    int32_t p_row = padded_offsets[e] + r;
    int32_t n = (n_blk << 7) + tid;
    int is_w8a8 = (dtype == AMOE_DTYPE_FP8_E4M3);
    int is_pc = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);
    int is_blk128_w8a8 = is_w8a8 && (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);

    if (r >= counts[e]) {
        if (is_blk128_w8a8) {
            inter_fp8[(size_t)p_row * I + n] = 0u;
            if (tid == 0) s_inter[(size_t)p_row * (I >> 7) + n_blk] = 1.0f;
        }
        return;
    }

    size_t slot = (size_t)(offsets[e] + r);
    float g = 0.0f, u = 0.0f;
    for (int32_t s = 0; s < split_k; ++s) {
        const float *row = split_k_scratch + (((size_t)s * (size_t)M_slots + slot) * (size_t)(2 * I));
        g += row[n];
        u += row[I + n];
    }
    if (is_pc) {
        float sa = is_w8a8 ? s_x_tok[inv_padded_tok[p_row]] : 1.0f;
        g *= (sa * s_gu[(size_t)e * (2 * I) + n]);
        u *= (sa * s_gu[(size_t)e * (2 * I) + I + n]);
    }
    float sw = amoe_swiglu(g, u);
    if (is_blk128_w8a8) {
        __shared__ float s_max[4];
        float wmax = amoe_warp_amax_nan(fabsf(sw));
        if ((tid & 31) == 0) s_max[tid >> 5] = wmax;
        __syncthreads();
        float bmax = amoe_amax_reduce(amoe_amax_reduce(s_max[0], s_max[1]),
                                      amoe_amax_reduce(s_max[2], s_max[3]));
        float sc = amoe_compute_fp8_scale(bmax);
        int bad = ((amoe_f32_to_bits(sc) & 0x7fffffffu) > 0x7f800000u);
        if (tid == 0) s_inter[(size_t)p_row * (I >> 7) + n_blk] = sc;
        inter_fp8[(size_t)p_row * I + n] = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(sw, sc));
    } else {
        inter_bf16[(size_t)p_row * I + n] = amoe_f32_to_bf16_bits(sw);
    }
}

__global__ void amoe_splitk_reduce_down_kernel(
    const float *__restrict__ split_k_scratch,
    const float *__restrict__ s_inter,
    const float *__restrict__ s_down,
    const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ slot_exp,
    uint16_t *__restrict__ y_perm,
    int32_t E, int32_t D, int32_t split_k, int32_t M_slots,
    int32_t dtype, int32_t fp8_scale_mode) {
    int32_t slot = (int32_t)blockIdx.y;
    int32_t d = (int32_t)blockIdx.x * 128 + (int32_t)threadIdx.x;
    if (slot >= offsets[E] || d >= D) return;
    int is_w8a8 = (dtype == AMOE_DTYPE_FP8_E4M3);
    int is_pc = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);
    float acc = 0.0f;
    for (int32_t s = 0; s < split_k; ++s) {
        acc += split_k_scratch[(((size_t)s * (size_t)M_slots + (size_t)slot) * (size_t)D) + d];
    }
    if (is_pc) {
        int32_t e = slot_exp[slot];
        int32_t r = slot - offsets[e];
        int32_t p_row = padded_offsets[e] + r;
        float sa = is_w8a8 ? s_inter[p_row] : 1.0f;
        acc *= (sa * s_down[(size_t)e * D + d]);
    }
    y_perm[(size_t)slot * D + d] = amoe_f32_to_bf16_bits(acc);
}

#endif /* AMOE_PERMUTE_COMBINE_CUH */
