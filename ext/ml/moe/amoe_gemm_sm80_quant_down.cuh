/* AlienMoE -- Ampere (sm_80) Compile-Time Specialized Quantized Down Tensor Core
 * kernel (2-stage cp.async.cg for BOTH A and compressed weights + register-direct
 * W4T hsub2 / E4M3 smem-LUT decode -> mma.m16n8k16, 1 barrier per K=32 step).
 */
#ifndef AMOE_GEMM_SM80_QUANT_DOWN_CUH
#define AMOE_GEMM_SM80_QUANT_DOWN_CUH

#include "amoe_gemm_sm80_quant_gu.cuh"

template <int TM, int DECODE_PRED, int DTYPE>
__global__ void __launch_bounds__(128, (TM == 64) ? 2 : 4)
amoe_sm80_quant_down_kernel(
    const void *__restrict__ inter_in, const float *__restrict__ s_inter,
    const void *__restrict__ w_down, const float *__restrict__ s_down,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ y_perm, float *__restrict__ split_k_scratch,
    int32_t E, int32_t D, int32_t I, int32_t split_k, int32_t M_slots,
    int32_t fp8_scale_mode) {

    constexpr int M_ITERS = (TM == 64) ? 2 : 1;
    constexpr int N_PAIRS = (TM == 64) ? 2 : 1;
    constexpr int IS_W8A8 = (DTYPE == AMOE_DTYPE_FP8_E4M3);
    constexpr int IS_W4   = (DTYPE == AMOE_DTYPE_W4A16);

    __shared__ uint16_t s_lut[IS_W4 ? 1 : 256];
    __shared__ uint16_t sA[2][TM][32];
    __shared__ uint8_t  sB_raw[2][64][32];

    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t wm = (TM == 64) ? (warp >> 1) : 0;
    int32_t wn = (TM == 64) ? (warp & 1) : warp;
    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = D >> 6;
    int32_t total_tasks = total_tiles * n_tiles * split_k;
    int32_t num_g = I >> 7;
    int is_blk128 = (!IS_W4) && (fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);
    int is_pc     = (!IS_W4) && (fp8_scale_mode == AMOE_FP8_SCALE_PER_CHANNEL);

    if constexpr (!IS_W4) { amoe_init_lut_128(s_lut, tid); __syncthreads(); }

    for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
        int32_t k_slice = task % split_k;
        int32_t rem = task / split_k;
        int32_t m_tile = rem % total_tiles;
        int32_t n_tile = rem / total_tiles;

        uint64_t entry = tile_map[m_tile];
        int32_t e = (int32_t)(entry >> 32);
        int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * TM;
        int32_t cnt = counts[e];
        int32_t p0 = padded_offsets[e] + r0;
        int32_t n0 = n_tile << 6;
        int32_t g0 = (k_slice * num_g) / split_k;
        int32_t g1 = ((k_slice + 1) * num_g) / split_k;
        size_t row_bytes_w = IS_W4 ? (size_t)(I >> 1) : (size_t)I;
        const uint8_t *wd_e = static_cast<const uint8_t *>(w_down) + ((size_t)e * D + n0) * row_bytes_w;

        auto load_stage = [&](int st, int32_t gr, int32_t sub) {
            int32_t k_base = (gr << 7) + (sub << 5);
            for (int idx = tid; idx < TM * 4; idx += 128) {
                int row = idx >> 2, c8 = idx & 3;
                uint16_t *dst = &sA[st][row][amoe_swz4(row, c8)];
                if (DECODE_PRED && (r0 + row >= cnt)) {
                    *reinterpret_cast<uint4 *>(dst) = make_uint4(0u, 0u, 0u, 0u);
                } else if constexpr (IS_W8A8) {
                    const uint8_t *src = static_cast<const uint8_t *>(inter_in) + (size_t)(p0 + row) * I + k_base + (c8 << 3);
                    amoe_decode_u2_lut(*reinterpret_cast<const uint2 *>(src), s_lut, dst);
                } else {
                    amoe_cp_async_16(dst, static_cast<const uint16_t *>(inter_in) + (size_t)(p0 + row) * I + k_base + (c8 << 3));
                }
            }
            amoe_prefetch_w_raw_t<DTYPE>(sB_raw[st], wd_e, I, gr, sub, tid);
            amoe_cp_async_commit();
        };

        float out[M_ITERS][N_PAIRS * 2][4];
        #pragma unroll
        for (int mi = 0; mi < M_ITERS; ++mi)
            #pragma unroll
            for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                #pragma unroll
                for (int q = 0; q < 4; ++q) out[mi][ni][q] = 0.0f;

        load_stage(0, g0, 0);
        int32_t grp_l = lane >> 2, tg = lane & 3;
        int32_t total_steps = (g1 - g0) << 2;
        for (int32_t gr = g0; gr < g1; ++gr) {
            float inn[M_ITERS][N_PAIRS * 2][4];
            #pragma unroll
            for (int mi = 0; mi < M_ITERS; ++mi)
                #pragma unroll
                for (int ni = 0; ni < N_PAIRS * 2; ++ni)
                    #pragma unroll
                    for (int q = 0; q < 4; ++q) inn[mi][ni][q] = 0.0f;

            for (int sub = 0; sub < 4; ++sub) {
                int32_t step = ((gr - g0) << 2) + sub;
                int cur = step & 1;
                if (step + 1 < total_steps) {
                    int32_t ng = g0 + ((step + 1) >> 2), ns = (step + 1) & 3;
                    load_stage(cur ^ 1, ng, ns);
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
                        uint32_t b0, b1;
                        amoe_load_b_frag_reg_t<DTYPE>(b0, b1, sB_raw[cur], s_lut, nr, kk, tg);
                        #pragma unroll
                        for (int mi = 0; mi < M_ITERS; ++mi) {
                            amoe_mma_bf16_16x8x16(inn[mi][ni][0], inn[mi][ni][1], inn[mi][ni][2], inn[mi][ni][3], a_reg[mi][0], a_reg[mi][1], a_reg[mi][2], a_reg[mi][3], b0, b1);
                        }
                    }
                }
                __syncthreads();
            }

            float sw_blk = is_blk128 ? s_down[((size_t)e * (D >> 7) + (n0 >> 7)) * num_g + gr] : 1.0f;
            #pragma unroll
            for (int mi = 0; mi < M_ITERS; ++mi) {
                int32_t rows[2] = {wm * 32 + mi * 16 + grp_l, wm * 32 + mi * 16 + grp_l + 8};
                #pragma unroll
                for (int ni = 0; ni < N_PAIRS * 2; ++ni) {
                    int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                    float sw0 = IS_W4 ? s_down[((size_t)e * num_g + gr) * D + col0] : sw_blk;
                    float sw1 = IS_W4 ? s_down[((size_t)e * num_g + gr) * D + col0 + 1] : sw_blk;
                    for (int ri = 0; ri < 2; ++ri) {
                        int32_t lr = rows[ri];
                        float sa = 1.0f;
                        if (IS_W8A8 && is_blk128 && (!DECODE_PRED || (r0 + lr < cnt))) {
                            sa = s_inter[(size_t)(p0 + lr) * num_g + gr];
                        }
                        out[mi][ni][ri*2]   += inn[mi][ni][ri*2]   * (sa * sw0);
                        out[mi][ni][ri*2+1] += inn[mi][ni][ri*2+1] * (sa * sw1);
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
                int32_t col0 = n0 + wn * (N_PAIRS * 16) + ni * 8 + tg * 2;
                for (int ri = 0; ri < 2; ++ri) {
                    int32_t lr = rows[ri], gr_row = r0 + lr;
                    if (gr_row < cnt) {
                        float v0 = out[mi][ni][ri*2], v1 = out[mi][ni][ri*2+1];
                        size_t slot = (size_t)(o_e + gr_row);
                        if (split_k == 1) {
                            if (is_pc) {
                                float sa = IS_W8A8 ? s_inter[p0 + lr] : 1.0f;
                                v0 *= (sa * s_down[(size_t)e * D + col0]);
                                v1 *= (sa * s_down[(size_t)e * D + col0 + 1]);
                            }
                            uint16_t *dst = y_perm + slot * D + col0;
                            dst[0] = amoe_f32_to_bf16_bits(v0);
                            dst[1] = amoe_f32_to_bf16_bits(v1);
                        } else {
                            float *sk = split_k_scratch + (((size_t)k_slice * (size_t)M_slots + slot) * (size_t)D);
                            sk[col0] = v0; sk[col0 + 1] = v1;
                        }
                    }
                }
            }
        }
    }
}

template <int DTYPE, int B128>
static inline void amoe_dispatch_q_gu(
    int is_decode, int32_t TM, int32_t grid, size_t dyn, cudaStream_t st,
    const void *x, const float *sx, const void *w, const float *sw,
    const int32_t *cnt, const int32_t *off, const int32_t *poff, const int32_t *toff,
    const uint64_t *tmap, const int32_t *inv, uint16_t *ibf, uint8_t *ifp8,
    float *si, float *sk, int32_t E, int32_t D, int32_t I, int32_t sk_v, int32_t M, int32_t fmode) {
    if (is_decode)
        amoe_sm80_quant_gate_up_kernel<16, 1, DTYPE, B128><<<grid, 128, dyn, st>>>(
            x, sx, w, sw, cnt, off, poff, toff, tmap, inv, ibf, ifp8, si, sk, E, D, I, sk_v, M, fmode);
    else if (TM == 16)
        amoe_sm80_quant_gate_up_kernel<16, 0, DTYPE, B128><<<grid, 128, dyn, st>>>(
            x, sx, w, sw, cnt, off, poff, toff, tmap, inv, ibf, ifp8, si, sk, E, D, I, 1, M, fmode);
    else
        amoe_sm80_quant_gate_up_kernel<64, 0, DTYPE, B128><<<grid, 128, dyn, st>>>(
            x, sx, w, sw, cnt, off, poff, toff, tmap, inv, ibf, ifp8, si, sk, E, D, I, 1, M, fmode);
}

template <int DTYPE>
static inline void amoe_dispatch_q_dn(
    int is_decode, int32_t TM, int32_t grid, cudaStream_t st,
    const void *in, const float *si, const void *w, const float *sw,
    const int32_t *cnt, const int32_t *off, const int32_t *poff, const int32_t *toff,
    const uint64_t *tmap, uint16_t *yp, float *sk,
    int32_t E, int32_t D, int32_t I, int32_t sk_v, int32_t M, int32_t fmode) {
    if (is_decode)
        amoe_sm80_quant_down_kernel<16, 1, DTYPE><<<grid, 128, 0, st>>>(
            in, si, w, sw, cnt, off, poff, toff, tmap, yp, sk, E, D, I, sk_v, M, fmode);
    else if (TM == 16)
        amoe_sm80_quant_down_kernel<16, 0, DTYPE><<<grid, 128, 0, st>>>(
            in, si, w, sw, cnt, off, poff, toff, tmap, yp, sk, E, D, I, 1, M, fmode);
    else
        amoe_sm80_quant_down_kernel<64, 0, DTYPE><<<grid, 128, 0, st>>>(
            in, si, w, sw, cnt, off, poff, toff, tmap, yp, sk, E, D, I, 1, M, fmode);
}

#endif /* AMOE_GEMM_SM80_QUANT_DOWN_CUH */
