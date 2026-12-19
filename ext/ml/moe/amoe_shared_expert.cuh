/* AlienMoE -- Tensor Core (mma.m16n8k16) Shared-Expert dense SwiGLU MLP path
 * (I_shared > 0) executing on non-blocking shared_stream over strictly disjoint
 * shared_* arena buffers across BF16, FP8 W8A8/W8A16, and W4A16.
 */
#ifndef AMOE_SHARED_EXPERT_CUH
#define AMOE_SHARED_EXPERT_CUH

#include "amoe_gemm_sm80_quant_gu.cuh"

__device__ __forceinline__ void amoe_stage_dense_a(
    uint16_t *sA_row, const void *x_in, int32_t row, int32_t B, int32_t K_dim,
    int32_t k_base, int32_t c8, int is_w8a8) {
    if (row >= B) {
        *reinterpret_cast<uint4 *>(sA_row) = make_uint4(0u, 0u, 0u, 0u);
    } else if (is_w8a8) {
        const uint8_t *src = static_cast<const uint8_t *>(x_in) + (size_t)row * K_dim + k_base + (c8 << 3);
        amoe_decode_e4m3_u2_to_bf16x8(*reinterpret_cast<const uint2 *>(src), sA_row);
    } else {
        const uint16_t *src = static_cast<const uint16_t *>(x_in) + (size_t)row * K_dim + k_base + (c8 << 3);
        *reinterpret_cast<uint4 *>(sA_row) = *reinterpret_cast<const uint4 *>(src);
    }
}

__device__ __forceinline__ void amoe_stage_dense_w64x32(
    uint16_t smem[64][32], const void *w_e, int32_t K_dim, int32_t g, int32_t sub_k,
    int32_t dtype, int32_t tid) {
    if (dtype == AMOE_DTYPE_BF16) {
        int32_t k_base = (g << 7) + (sub_k << 5);
        #pragma unroll
        for (int it = 0; it < 2; ++it) {
            int idx = tid + it * 128;
            int row = idx >> 2, c8 = idx & 3;
            const uint16_t *src = static_cast<const uint16_t *>(w_e) + (size_t)row * K_dim + k_base + (c8 << 3);
            *reinterpret_cast<uint4 *>(&smem[row][amoe_swz4(row, c8)]) = *reinterpret_cast<const uint4 *>(src);
        }
    } else {
        amoe_stage_w_quant_64x32(smem, w_e, K_dim, g, sub_k, dtype, tid);
    }
}

template <int BM>
__global__ void __launch_bounds__(128, 2)
amoe_shared_gate_up_tc_kernel(
    const void *__restrict__ x_in, const float *__restrict__ s_x,
    const void *__restrict__ w_gu, const float *__restrict__ s_gu,
    uint16_t *__restrict__ inter_bf16, uint8_t *__restrict__ inter_fp8,
    float *__restrict__ s_inter,
    int32_t B, int32_t D, int32_t Is, int32_t dtype, int32_t fp8_scale_mode) {

    constexpr int M_ITERS = (BM == 64) ? 2 : 1;
    constexpr int N_PAIRS = (BM == 64) ? 2 : 1;

    __shared__ uint16_t sA[BM][32];
    __shared__ uint16_t sBg[64][32];
    __shared__ uint16_t sBu[64][32];
    __shared__ float s_sw[BM][128];

    int32_t tid = (int32_t)threadIdx.x, warp = tid >> 5, lane = tid & 31;
    int32_t wm = (BM == 64) ? (warp >> 1) : 0;
    int32_t wn = (BM == 64) ? (warp & 1) : warp;
    int32_t m0 = (int32_t)blockIdx.y * BM;
    int32_t nb128 = (int32_t)blockIdx.x;
    int32_t num_g = D >> 7;
    int is_w8a8 = (dtype == AMOE_DTYPE_FP8_E4M3);
    int is_w4 = (dtype == AMOE_DTYPE_W4A16);
    int is_blk128 = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                    (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int is_pc = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);
    size_t row_bytes_w = (dtype == AMOE_DTYPE_BF16) ? ((size_t)D * 2u) : (is_w4 ? (size_t)(D >> 1) : (size_t)D);
    int32_t grp_l = lane >> 2, tg = lane & 3;

    for (int half = 0; half < 2; ++half) {
        int32_t n0 = (nb128 << 7) + (half << 6);
        const uint8_t *wg_e = static_cast<const uint8_t *>(w_gu) + (size_t)n0 * row_bytes_w;
        const uint8_t *wu_e = static_cast<const uint8_t *>(w_gu) + (size_t)(Is + n0) * row_bytes_w;

        float og[M_ITERS][N_PAIRS * 2][4], ou[M_ITERS][N_PAIRS * 2][4];
        #pragma unroll
        for (int mi = 0; mi < M_ITERS; ++mi)
            #pragma unroll
            for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                #pragma unroll
                for (int q = 0; q < 4; ++q) { og[mi][ni][q] = 0.0f; ou[mi][ni][q] = 0.0f; }

        for (int32_t gr = 0; gr < num_g; ++gr) {
            float ig[M_ITERS][N_PAIRS * 2][4], iu[M_ITERS][N_PAIRS * 2][4];
            #pragma unroll
            for (int mi = 0; mi < M_ITERS; ++mi)
                #pragma unroll
                for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                    #pragma unroll
                    for (int q = 0; q < 4; ++q) { ig[mi][ni][q] = 0.0f; iu[mi][ni][q] = 0.0f; }

            for (int sub = 0; sub < 4; ++sub) {
                int32_t k_base = (gr << 7) + (sub << 5);
                for (int idx = tid; idx < BM * 4; idx += 128) {
                    int r = idx >> 2, c8 = idx & 3;
                    amoe_stage_dense_a(&sA[r][amoe_swz4(r, c8)], x_in, m0 + r, B, D, k_base, c8, is_w8a8);
                }
                amoe_stage_dense_w64x32(sBg, wg_e, D, gr, sub, dtype, tid);
                amoe_stage_dense_w64x32(sBu, wu_e, D, gr, sub, dtype, tid);
                __syncthreads();

                #pragma unroll
                for (int kk = 0; kk < 2; ++kk) {
                    uint32_t ar[M_ITERS][4];
                    #pragma unroll
                    for (int mi = 0; mi < M_ITERS; ++mi) {
                        int r = wm * 32 + mi * 16 + (lane & 15);
                        amoe_ldmatrix_x4(ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3],
                                         &sA[r][amoe_swz4(r, (kk << 1) + (lane >> 4))]);
                    }
                    #pragma unroll
                    for (int np = 0; np < N_PAIRS; ++np) {
                        int br = wn * (N_PAIRS * 16) + np * 16 + ((lane >> 4) << 3) + (lane & 7);
                        int bc8 = (kk << 1) + ((lane >> 3) & 1);
                        uint32_t bg0, bg1, bg2, bg3, bu0, bu1, bu2, bu3;
                        amoe_ldmatrix_x4(bg0, bg1, bg2, bg3, &sBg[br][amoe_swz4(br, bc8)]);
                        amoe_ldmatrix_x4(bu0, bu1, bu2, bu3, &sBu[br][amoe_swz4(br, bc8)]);
                        #pragma unroll
                        for (int mi = 0; mi < M_ITERS; ++mi) {
                            amoe_mma_bf16_16x8x16(ig[mi][np*2][0], ig[mi][np*2][1], ig[mi][np*2][2], ig[mi][np*2][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bg0, bg1);
                            amoe_mma_bf16_16x8x16(ig[mi][np*2+1][0], ig[mi][np*2+1][1], ig[mi][np*2+1][2], ig[mi][np*2+1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bg2, bg3);
                            amoe_mma_bf16_16x8x16(iu[mi][np*2][0], iu[mi][np*2][1], iu[mi][np*2][2], iu[mi][np*2][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bu0, bu1);
                            amoe_mma_bf16_16x8x16(iu[mi][np*2+1][0], iu[mi][np*2+1][1], iu[mi][np*2+1][2], iu[mi][np*2+1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bu2, bu3);
                        }
                    }
                }
                __syncthreads();
            }

            float sg_b = is_blk128 ? s_gu[(size_t)nb128 * num_g + gr] : 1.0f;
            float su_b = is_blk128 ? s_gu[(size_t)((Is >> 7) + nb128) * num_g + gr] : 1.0f;
            #pragma unroll
            for (int mi = 0; mi < M_ITERS; ++mi) {
                int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
                #pragma unroll
                for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                    int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                    float sg0 = is_w4 ? s_gu[(size_t)gr * (2 * Is) + col0] : sg_b;
                    float sg1 = is_w4 ? s_gu[(size_t)gr * (2 * Is) + col0 + 1] : sg_b;
                    float su0 = is_w4 ? s_gu[(size_t)gr * (2 * Is) + Is + col0] : su_b;
                    float su1 = is_w4 ? s_gu[(size_t)gr * (2 * Is) + Is + col0 + 1] : su_b;
                    for (int ri = 0; ri < 2; ++ri) {
                        int32_t gr_r = m0 + rows[ri];
                        float sa = (is_w8a8 && is_blk128 && gr_r < B) ? s_x[(size_t)gr_r * num_g + gr] : 1.0f;
                        og[mi][ni][ri*2]   += ig[mi][ni][ri*2]   * (sa * sg0);
                        og[mi][ni][ri*2+1] += ig[mi][ni][ri*2+1] * (sa * sg1);
                        ou[mi][ni][ri*2]   += iu[mi][ni][ri*2]   * (sa * su0);
                        ou[mi][ni][ri*2+1] += iu[mi][ni][ri*2+1] * (sa * su1);
                    }
                }
            }
        }

        #pragma unroll
        for (int mi = 0; mi < M_ITERS; ++mi) {
            int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
            #pragma unroll
            for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                int32_t c128 = (half << 6) + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                int32_t col0 = (nb128 << 7) + c128;
                for (int ri = 0; ri < 2; ++ri) {
                    int32_t lr = rows[ri], gr_r = m0 + lr;
                    if (gr_r < B) {
                        float g0 = og[mi][ni][ri*2], g1 = og[mi][ni][ri*2+1];
                        float u0 = ou[mi][ni][ri*2], u1 = ou[mi][ni][ri*2+1];
                        if (is_pc) {
                            float sa = is_w8a8 ? s_x[gr_r] : 1.0f;
                            g0 *= (sa * s_gu[col0]); g1 *= (sa * s_gu[col0 + 1]);
                            u0 *= (sa * s_gu[Is + col0]); u1 *= (sa * s_gu[Is + col0 + 1]);
                        }
                        if (is_w8a8 && is_blk128) {
                            s_sw[lr][c128] = amoe_swiglu(g0, u0);
                            s_sw[lr][c128 + 1] = amoe_swiglu(g1, u1);
                        } else {
                            uint16_t *dst = inter_bf16 + (size_t)gr_r * Is + col0;
                            dst[0] = amoe_f32_to_bf16_bits(amoe_swiglu(g0, u0));
                            dst[1] = amoe_f32_to_bf16_bits(amoe_swiglu(g1, u1));
                        }
                    }
                }
            }
        }
    }

    if (is_w8a8 && is_blk128) {
        __syncthreads();
        __shared__ float s_wmax[4];
        for (int r = 0; r < BM && (m0 + r) < B; ++r) {
            float v = s_sw[r][tid];
            float wv = amoe_warp_amax_nan(fabsf(v));
            if (lane == 0) s_wmax[warp] = wv;
            __syncthreads();
            float bm = amoe_amax_reduce(amoe_amax_reduce(s_wmax[0], s_wmax[1]),
                                        amoe_amax_reduce(s_wmax[2], s_wmax[3]));
            float sc = amoe_compute_fp8_scale(bm);
            int bad = ((amoe_f32_to_bits(sc) & 0x7fffffffu) > 0x7f800000u);
            if (tid == 0) s_inter[(size_t)(m0 + r) * (Is >> 7) + nb128] = sc;
            inter_fp8[(size_t)(m0 + r) * Is + (nb128 << 7) + tid] =
                bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(v, sc));
            __syncthreads();
        }
    }
}

template <int BM>
__global__ void __launch_bounds__(128, 2)
amoe_shared_down_tc_kernel(
    const void *__restrict__ inter_in, const float *__restrict__ s_inter,
    const void *__restrict__ w_down, const float *__restrict__ s_down,
    uint16_t *__restrict__ shared_out,
    int32_t B, int32_t D, int32_t Is, int32_t dtype, int32_t fp8_scale_mode) {

    constexpr int M_ITERS = (BM == 64) ? 2 : 1;
    constexpr int N_PAIRS = (BM == 64) ? 2 : 1;

    __shared__ uint16_t sA[BM][32];
    __shared__ uint16_t sB[64][32];

    int32_t tid = (int32_t)threadIdx.x, warp = tid >> 5, lane = tid & 31;
    int32_t wm = (BM == 64) ? (warp >> 1) : 0;
    int32_t wn = (BM == 64) ? (warp & 1) : warp;
    int32_t m0 = (int32_t)blockIdx.y * BM;
    int32_t n0 = (int32_t)blockIdx.x << 6;
    int32_t num_g = Is >> 7;
    int is_w8a8 = (dtype == AMOE_DTYPE_FP8_E4M3);
    int is_w4 = (dtype == AMOE_DTYPE_W4A16);
    int is_blk128 = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                    (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int is_pc = (dtype == AMOE_DTYPE_FP8_E4M3 || dtype == AMOE_DTYPE_FP8_W8A16) &&
                (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);
    size_t row_bytes_w = (dtype == AMOE_DTYPE_BF16) ? ((size_t)Is * 2u) : (is_w4 ? (size_t)(Is >> 1) : (size_t)Is);
    const uint8_t *wd_e = static_cast<const uint8_t *>(w_down) + (size_t)n0 * row_bytes_w;

    float out[M_ITERS][N_PAIRS * 2][4];
    #pragma unroll
    for (int mi = 0; mi < M_ITERS; ++mi)
        #pragma unroll
        for (int ni = 0; ni < N_PAIRS * 2; ++ni)
            #pragma unroll
            for (int q = 0; q < 4; ++q) out[mi][ni][q] = 0.0f;

    int32_t grp_l = lane >> 2, tg = lane & 3;
    for (int32_t gr = 0; gr < num_g; ++gr) {
        float inn[M_ITERS][N_PAIRS * 2][4];
        #pragma unroll
        for (int mi = 0; mi < M_ITERS; ++mi)
            #pragma unroll
            for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                #pragma unroll
                for (int q = 0; q < 4; ++q) inn[mi][ni][q] = 0.0f;

        for (int sub = 0; sub < 4; ++sub) {
            int32_t k_base = (gr << 7) + (sub << 5);
            for (int idx = tid; idx < BM * 4; idx += 128) {
                int r = idx >> 2, c8 = idx & 3;
                amoe_stage_dense_a(&sA[r][amoe_swz4(r, c8)], inter_in, m0 + r, B, Is, k_base, c8, is_w8a8);
            }
            amoe_stage_dense_w64x32(sB, wd_e, Is, gr, sub, dtype, tid);
            __syncthreads();

            #pragma unroll
            for (int kk = 0; kk < 2; ++kk) {
                uint32_t ar[M_ITERS][4];
                #pragma unroll
                for (int mi = 0; mi < M_ITERS; ++mi) {
                    int r = wm * 32 + mi * 16 + (lane & 15);
                    amoe_ldmatrix_x4(ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3],
                                     &sA[r][amoe_swz4(r, (kk << 1) + (lane >> 4))]);
                }
                #pragma unroll
                for (int np = 0; np < N_PAIRS; ++np) {
                    int br = wn * (N_PAIRS * 16) + np * 16 + ((lane >> 4) << 3) + (lane & 7);
                    int bc8 = (kk << 1) + ((lane >> 3) & 1);
                    uint32_t b0, b1, b2, b3;
                    amoe_ldmatrix_x4(b0, b1, b2, b3, &sB[br][amoe_swz4(br, bc8)]);
                    #pragma unroll
                    for (int mi = 0; mi < M_ITERS; ++mi) {
                        amoe_mma_bf16_16x8x16(inn[mi][np*2][0], inn[mi][np*2][1], inn[mi][np*2][2], inn[mi][np*2][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], b0, b1);
                        amoe_mma_bf16_16x8x16(inn[mi][np*2+1][0], inn[mi][np*2+1][1], inn[mi][np*2+1][2], inn[mi][np*2+1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], b2, b3);
                    }
                }
            }
            __syncthreads();
        }
        float sw_b = is_blk128 ? s_down[(size_t)(n0 >> 7) * num_g + gr] : 1.0f;
        #pragma unroll
        for (int mi = 0; mi < M_ITERS; ++mi) {
            int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
            #pragma unroll
            for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                float sw0 = is_w4 ? s_down[(size_t)gr * D + col0] : sw_b;
                float sw1 = is_w4 ? s_down[(size_t)gr * D + col0 + 1] : sw_b;
                for (int ri = 0; ri < 2; ++ri) {
                    int32_t gr_r = m0 + rows[ri];
                    float sa = (is_w8a8 && is_blk128 && gr_r < B) ? s_inter[(size_t)gr_r * num_g + gr] : 1.0f;
                    out[mi][ni][ri*2]   += inn[mi][ni][ri*2]   * (sa * sw0);
                    out[mi][ni][ri*2+1] += inn[mi][ni][ri*2+1] * (sa * sw1);
                }
            }
        }
    }

    #pragma unroll
    for (int mi = 0; mi < M_ITERS; ++mi) {
        int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
        #pragma unroll
        for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
            int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
            for (int ri = 0; ri < 2; ++ri) {
                int32_t gr_r = m0 + rows[ri];
                if (gr_r < B) {
                    float v0 = out[mi][ni][ri*2], v1 = out[mi][ni][ri*2+1];
                    if (is_pc) {
                        float sa = is_w8a8 ? s_inter[gr_r] : 1.0f;
                        v0 *= (sa * s_down[col0]); v1 *= (sa * s_down[col0 + 1]);
                    }
                    uint16_t *dst = shared_out + (size_t)gr_r * D + col0;
                    dst[0] = amoe_f32_to_bf16_bits(v0);
                    dst[1] = amoe_f32_to_bf16_bits(v1);
                }
            }
        }
    }
}

#endif /* AMOE_SHARED_EXPERT_CUH */
