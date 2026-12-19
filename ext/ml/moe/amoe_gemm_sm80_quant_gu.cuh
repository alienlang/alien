/* AlienMoE -- Ampere (sm_80) Compile-Time Specialized Quantized Gate+Up Tensor Core
 * kernel (2-stage cp.async.cg for BOTH A and compressed weights + register-direct
 * W4T hsub2 / E4M3 smem-LUT decode -> mma.m16n8k16, 1 barrier per K=32 step) + W4T packer.
 */
#ifndef AMOE_GEMM_SM80_QUANT_GU_CUH
#define AMOE_GEMM_SM80_QUANT_GU_CUH

#include "amoe_gemm_sm80_bf16.cuh"
#include "alien_moe_cuda.h"

__global__ void amoe_pack_w4_kernel(
    const uint8_t *__restrict__ raw_int4, const float *__restrict__ raw_scales,
    uint8_t *__restrict__ out_w4t, float *__restrict__ out_scales,
    int32_t E, int32_t N, int32_t K) {
    int32_t num_g = K >> 7;
    size_t total_groups = (size_t)E * (size_t)N * (size_t)num_g;
    size_t idx = (size_t)blockIdx.x * blockDim.x + threadIdx.x;
    if (idx >= total_groups) return;
    int32_t g = (int32_t)(idx % (size_t)num_g);
    size_t en = idx / (size_t)num_g;
    int32_t n = (int32_t)(en % (size_t)N);
    int32_t e = (int32_t)(en / (size_t)N);

    out_scales[((size_t)e * (size_t)num_g + (size_t)g) * (size_t)N + (size_t)n] =
        raw_scales[en * (size_t)num_g + (size_t)g];

    const uint8_t *src = raw_int4 + en * (size_t)(K >> 1) + (size_t)g * 64u;
    uint32_t *dst32 = reinterpret_cast<uint32_t *>(out_w4t + en * (size_t)(K >> 1) + (size_t)g * 64u);
    #pragma unroll
    for (int w = 0; w < 16; ++w) {
        uint8_t b0 = src[w * 4 + 0], b1 = src[w * 4 + 1], b2 = src[w * 4 + 2], b3 = src[w * 4 + 3];
        uint32_t even16 = ((uint32_t)(b0 & 0xFu)) | ((uint32_t)(b1 & 0xFu) << 4) |
                          ((uint32_t)(b2 & 0xFu) << 8) | ((uint32_t)(b3 & 0xFu) << 12);
        uint32_t odd16  = ((uint32_t)(b0 >> 4)) | ((uint32_t)(b1 >> 4) << 4) |
                          ((uint32_t)(b2 >> 4) << 8) | ((uint32_t)(b3 >> 4) << 12);
        dst32[w] = even16 | (odd16 << 16);
    }
}

/* Compile-time specialized Quantized Fused Gate+Up+SwiGLU Grouped-GEMM (sm_80).
 * For W4A16 & W8A16 & FP8-PC: BN_TASK=64 (1 pass, 2x CTAs, 0 dynamic smem).
 * For FP8-W8A8 block-128:     BN_TASK=128 (2 halves -> exact 1x128 dynamic s_sw).
 */
template <int TM, int DECODE_GATHER, int DTYPE, int IS_BLK128_W8A8>
__global__ void __launch_bounds__(128, (TM == 64) ? 2 : 4)
amoe_sm80_quant_gate_up_kernel(
    const void *__restrict__ x_src, const float *__restrict__ s_x,
    const void *__restrict__ w_gu, const float *__restrict__ s_gu,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map, const int32_t *__restrict__ inv_padded_tok,
    uint16_t *__restrict__ inter_bf16, uint8_t *__restrict__ inter_fp8,
    float *__restrict__ s_inter, float *__restrict__ split_k_scratch,
    int32_t E, int32_t D, int32_t I, int32_t split_k, int32_t M_slots,
    int32_t fp8_scale_mode) {

    constexpr int M_ITERS = (TM == 64) ? 2 : 1;
    constexpr int N_PAIRS = (TM == 64) ? 2 : 1;
    constexpr int HALVES  = IS_BLK128_W8A8 ? 2 : 1;
    constexpr int IS_W8A8 = (DTYPE == AMOE_DTYPE_FP8_E4M3);
    constexpr int IS_W4   = (DTYPE == AMOE_DTYPE_W4A16);

    __shared__ uint16_t s_lut[IS_W4 ? 1 : 256];
    __shared__ int32_t  s_tok[TM];
    __shared__ uint16_t sA[2][TM][32];
    __shared__ uint8_t  sBg_raw[2][64][32];
    __shared__ uint8_t  sBu_raw[2][64][32];
    extern __shared__ float s_sw_flat[];
    auto s_sw_at = [&](int r, int c) -> float & { return s_sw_flat[(r << 7) + c]; };

    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t wm = (TM == 64) ? (warp >> 1) : 0;
    int32_t wn = (TM == 64) ? (warp & 1) : warp;
    int32_t total_tiles = tile_offsets[E];
    int32_t n_tasks = IS_BLK128_W8A8 ? (I >> 7) : (I >> 6);
    int32_t total_tasks = total_tiles * n_tasks * split_k;
    int32_t num_g = D >> 7;
    int is_blk128 = (!IS_W4) && (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int is_pc     = (!IS_W4) && (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);

    if constexpr (!IS_W4) { amoe_init_lut_128(s_lut, tid); __syncthreads(); }

    for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
        int32_t k_slice = task % split_k;
        int32_t rem = task / split_k;
        int32_t m_tile = rem % total_tiles;
        int32_t nt = rem / total_tiles;

        uint64_t entry = tile_map[m_tile];
        int32_t e = (int32_t)(entry >> 32);
        int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * TM;
        int32_t cnt = counts[e];
        int32_t p0 = padded_offsets[e] + r0;
        int32_t g0 = (k_slice * num_g) / split_k;
        int32_t g1 = ((k_slice + 1) * num_g) / split_k;

        if constexpr (DECODE_GATHER) {
            if (tid < TM) {
                int32_t r = r0 + tid;
                s_tok[tid] = (r < cnt) ? inv_padded_tok[p0 + tid] : -1;
            }
            __syncthreads();
        }

        auto load_stage = [&](int st, const uint8_t *wg_e, const uint8_t *wu_e, int32_t gr, int32_t sub) {
            int32_t k_base = (gr << 7) + (sub << 5);
            for (int idx = tid; idx < TM * 4; idx += 128) {
                int row = idx >> 2, c8 = idx & 3;
                uint16_t *dst = &sA[st][row][amoe_swz4(row, c8)];
                int32_t sr = DECODE_GATHER ? s_tok[row] : (p0 + row);
                if (DECODE_GATHER && sr < 0) {
                    *reinterpret_cast<uint4 *>(dst) = make_uint4(0u, 0u, 0u, 0u);
                } else if constexpr (IS_W8A8) {
                    const uint8_t *src = static_cast<const uint8_t *>(x_src) + (size_t)sr * D + k_base + (c8 << 3);
                    amoe_decode_u2_lut(*reinterpret_cast<const uint2 *>(src), s_lut, dst);
                } else {
                    amoe_cp_async_16(dst, static_cast<const uint16_t *>(x_src) + (size_t)sr * D + k_base + (c8 << 3));
                }
            }
            amoe_prefetch_w_raw_t<DTYPE>(sBg_raw[st], wg_e, D, gr, sub, tid);
            amoe_prefetch_w_raw_t<DTYPE>(sBu_raw[st], wu_e, D, gr, sub, tid);
            amoe_cp_async_commit();
        };

        int32_t grp_l = lane >> 2, tg = lane & 3;
        int32_t total_steps = (g1 - g0) << 2;
        size_t row_bytes_w = IS_W4 ? (size_t)(D >> 1) : (size_t)D;

        #pragma unroll
        for (int half = 0; half < HALVES; ++half) {
            int32_t n0 = IS_BLK128_W8A8 ? ((nt << 7) + (half << 6)) : (nt << 6);
            int32_t nb128 = n0 >> 7;
            const uint8_t *wg_e = static_cast<const uint8_t *>(w_gu) + ((size_t)e * (2 * I) + n0) * row_bytes_w;
            const uint8_t *wu_e = static_cast<const uint8_t *>(w_gu) + ((size_t)e * (2 * I) + I + n0) * row_bytes_w;

            float out_g[M_ITERS][N_PAIRS * 2][4], out_u[M_ITERS][N_PAIRS * 2][4];
            #pragma unroll
            for (int mi = 0; mi < M_ITERS; ++mi)
                #pragma unroll
                for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                    #pragma unroll
                    for (int q = 0; q < 4; ++q) { out_g[mi][ni][q] = 0.0f; out_u[mi][ni][q] = 0.0f; }

            load_stage(0, wg_e, wu_e, g0, 0);
            for (int32_t gr = g0; gr < g1; ++gr) {
                float in_g[M_ITERS][N_PAIRS * 2][4], in_u[M_ITERS][N_PAIRS * 2][4];
                #pragma unroll
                for (int mi = 0; mi < M_ITERS; ++mi)
                    #pragma unroll
                    for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                        #pragma unroll
                        for (int q = 0; q < 4; ++q) { in_g[mi][ni][q] = 0.0f; in_u[mi][ni][q] = 0.0f; }

                for (int sub = 0; sub < 4; ++sub) {
                    int32_t step = ((gr - g0) << 2) + sub;
                    int cur = step & 1;
                    if (step + 1 < total_steps) {
                        int32_t ng = g0 + ((step + 1) >> 2), ns = (step + 1) & 3;
                        load_stage(cur ^ 1, wg_e, wu_e, ng, ns);
                        amoe_cp_async_wait<1>();
                    } else {
                        amoe_cp_async_wait<0>();
                    }
                    __syncthreads();

                    #pragma unroll
                    for (int kk = 0; kk < 2; ++kk) {
                        uint32_t a_reg[M_ITERS][4];
                        #pragma unroll
                        for (int mi = 0; mi < M_ITERS; ++mi) {
                            int ar = wm * 32 + mi * 16 + (lane & 15);
                            amoe_ldmatrix_x4(a_reg[mi][0], a_reg[mi][1], a_reg[mi][2], a_reg[mi][3],
                                             &sA[cur][ar][amoe_swz4(ar, (kk << 1) + (lane >> 4))]);
                        }
                        #pragma unroll
                        for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                            int32_t nr = wn * (N_PAIRS * 16) + ni * 8 + grp_l;
                            uint32_t bg0, bg1, bu0, bu1;
                            amoe_load_b_frag_reg_t<DTYPE>(bg0, bg1, sBg_raw[cur], s_lut, nr, kk, tg);
                            amoe_load_b_frag_reg_t<DTYPE>(bu0, bu1, sBu_raw[cur], s_lut, nr, kk, tg);
                            #pragma unroll
                            for (int mi = 0; mi < M_ITERS; ++mi) {
                                amoe_mma_bf16_16x8x16(in_g[mi][ni][0], in_g[mi][ni][1], in_g[mi][ni][2], in_g[mi][ni][3], a_reg[mi][0], a_reg[mi][1], a_reg[mi][2], a_reg[mi][3], bg0, bg1);
                                amoe_mma_bf16_16x8x16(in_u[mi][ni][0], in_u[mi][ni][1], in_u[mi][ni][2], in_u[mi][ni][3], a_reg[mi][0], a_reg[mi][1], a_reg[mi][2], a_reg[mi][3], bu0, bu1);
                            }
                        }
                    }
                    __syncthreads();
                }

                float sg_blk = is_blk128 ? s_gu[((size_t)e * (2 * I >> 7) + nb128) * num_g + gr] : 1.0f;
                float su_blk = is_blk128 ? s_gu[((size_t)e * (2 * I >> 7) + (I >> 7) + nb128) * num_g + gr] : 1.0f;
                #pragma unroll
                for (int mi = 0; mi < M_ITERS; ++mi) {
                    int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
                    #pragma unroll
                    for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                        int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                        float sg0 = IS_W4 ? s_gu[((size_t)e * num_g + gr) * (2 * I) + col0] : sg_blk;
                        float sg1 = IS_W4 ? s_gu[((size_t)e * num_g + gr) * (2 * I) + col0 + 1] : sg_blk;
                        float su0 = IS_W4 ? s_gu[((size_t)e * num_g + gr) * (2 * I) + I + col0] : su_blk;
                        float su1 = IS_W4 ? s_gu[((size_t)e * num_g + gr) * (2 * I) + I + col0 + 1] : su_blk;
                        for (int ri = 0; ri < 2; ++ri) {
                            float sa = 1.0f;
                            if constexpr (IS_BLK128_W8A8) {
                                int32_t sr = DECODE_GATHER ? s_tok[rows[ri]] : (p0 + rows[ri]);
                                sa = (DECODE_GATHER && sr < 0) ? 1.0f : s_x[(size_t)sr * num_g + gr];
                            }
                            out_g[mi][ni][ri*2]   += in_g[mi][ni][ri*2]   * (sa * sg0);
                            out_g[mi][ni][ri*2+1] += in_g[mi][ni][ri*2+1] * (sa * sg1);
                            out_u[mi][ni][ri*2]   += in_u[mi][ni][ri*2]   * (sa * su0);
                            out_u[mi][ni][ri*2+1] += in_u[mi][ni][ri*2+1] * (sa * su1);
                        }
                    }
                }
            }

            int32_t o_e = offsets[e];
            #pragma unroll
            for (int mi = 0; mi < M_ITERS; ++mi) {
                int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
                #pragma unroll
                for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                    int32_t col_in128 = (half << 6) + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                    int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                    for (int ri = 0; ri < 2; ++ri) {
                        int32_t lr = rows[ri], gr_row = r0 + lr;
                        float gv0 = out_g[mi][ni][ri*2], gv1 = out_g[mi][ni][ri*2+1];
                        float uv0 = out_u[mi][ni][ri*2], uv1 = out_u[mi][ni][ri*2+1];
                        if (split_k == 1) {
                            if (is_pc && gr_row < cnt) {
                                int32_t sr = DECODE_GATHER ? s_tok[lr] : (p0 + lr);
                                float sa = IS_W8A8 ? s_x[sr] : 1.0f;
                                gv0 *= (sa * s_gu[(size_t)e * (2 * I) + col0]);
                                gv1 *= (sa * s_gu[(size_t)e * (2 * I) + col0 + 1]);
                                uv0 *= (sa * s_gu[(size_t)e * (2 * I) + I + col0]);
                                uv1 *= (sa * s_gu[(size_t)e * (2 * I) + I + col0 + 1]);
                            }
                            if constexpr (IS_BLK128_W8A8) {
                                s_sw_at(lr, col_in128)     = (gr_row < cnt) ? amoe_swiglu(gv0, uv0) : 0.0f;
                                s_sw_at(lr, col_in128 + 1) = (gr_row < cnt) ? amoe_swiglu(gv1, uv1) : 0.0f;
                            } else {
                                uint16_t *dst = inter_bf16 + (size_t)(p0 + lr) * I + col0;
                                if (gr_row < cnt) {
                                    dst[0] = amoe_f32_to_bf16_bits(amoe_swiglu(gv0, uv0));
                                    dst[1] = amoe_f32_to_bf16_bits(amoe_swiglu(gv1, uv1));
                                } else { dst[0] = 0u; dst[1] = 0u; }
                            }
                        } else if (gr_row < cnt) {
                            size_t slot = (size_t)(o_e + gr_row);
                            float *sk = split_k_scratch + (((size_t)k_slice * (size_t)M_slots + slot) * (size_t)(2 * I));
                            sk[col0] = gv0; sk[col0 + 1] = gv1; sk[I + col0] = uv0; sk[I + col0 + 1] = uv1;
                        }
                    }
                }
            }
        }

        if constexpr (IS_BLK128_W8A8) {
            if (split_k == 1) {
                __syncthreads();
                __shared__ float s_wmax[4];
                for (int r = 0; r < TM; ++r) {
                    int32_t gr_row = r0 + r;
                    uint8_t *dst = inter_fp8 + (size_t)(p0 + r) * I + (nt << 7);
                    if (gr_row < cnt) {
                        float v = s_sw_at(r, tid);
                        float wm_v = amoe_warp_amax_nan(fabsf(v));
                        if (lane == 0) s_wmax[warp] = wm_v;
                        __syncthreads();
                        float bmax = amoe_amax_reduce(amoe_amax_reduce(s_wmax[0], s_wmax[1]),
                                                      amoe_amax_reduce(s_wmax[2], s_wmax[3]));
                        float sc = amoe_compute_fp8_scale(bmax);
                        int bad = ((amoe_f32_to_bits(sc) & 0x7fffffffu) > 0x7f800000u);
                        if (tid == 0) s_inter[(size_t)(p0 + r) * (I >> 7) + nt] = sc;
                        dst[tid] = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(v, sc));
                        __syncthreads();
                    } else {
                        if (tid == 0) s_inter[(size_t)(p0 + r) * (I >> 7) + nt] = 1.0f;
                        dst[tid] = 0u;
                    }
                }
            }
        }
        /* Prevent WAR race on s_tok[TM] before next persistent task iteration. */
        if constexpr (DECODE_GATHER) __syncthreads();
    }
}

#endif /* AMOE_GEMM_SM80_QUANT_GU_CUH */
