/* AlienMoE -- Internal typed arena accessors, dispatch metadata launcher,
 * shared-expert stream launcher, and eager pre-join drain / poison helper.
 */
#ifndef AMOE_LAUNCH_AUX_CUH
#define AMOE_LAUNCH_AUX_CUH

#include "amoe_host_checks.cuh"
#include "amoe_router.cuh"
#include "amoe_dispatch.cuh"
#include "amoe_permute_combine.cuh"
#include "amoe_shared_expert.cuh"

template <typename T>
static inline T *amoe_ptr(const AlienMoeEngine *eng, size_t off) {
    return reinterpret_cast<T *>(eng->arena + off);
}

static inline cudaError_t amoe_launch_dispatch_meta(
    AlienMoeEngine *eng, const int32_t *topk_idx, int32_t B, int32_t TM, cudaStream_t stream,
    int32_t *ext_counts = nullptr, int32_t *ext_offsets = nullptr, int32_t *ext_slot_map = nullptr,
    int skip_tilemap = 0) {
    const AlienMoeConfig &c = eng->cfg;
    const AmoeWorkspacePlan &p = eng->plan;
    int32_t M = B * c.top_k;
    int32_t CT = 512 / c.top_k;
    int32_t CS = CT * c.top_k;
    int32_t C = (M + CS - 1) / CS;

    int32_t *counts = ext_counts ? ext_counts : amoe_ptr<int32_t>(eng, p.off_counts);
    int32_t *offsets = ext_offsets ? ext_offsets : amoe_ptr<int32_t>(eng, p.off_offsets);
    int32_t *poff = amoe_ptr<int32_t>(eng, p.off_padded_offsets);
    int32_t *toff = amoe_ptr<int32_t>(eng, p.off_tile_offsets);
    uint64_t *tmap = amoe_ptr<uint64_t>(eng, p.off_tile_map);
    int32_t *smap = ext_slot_map ? ext_slot_map : amoe_ptr<int32_t>(eng, p.off_slot_map);
    int32_t *psmap = amoe_ptr<int32_t>(eng, p.off_padded_slot_map);
    int32_t *inv = amoe_ptr<int32_t>(eng, p.off_inv_padded_tok);
    int32_t *sexp = amoe_ptr<int32_t>(eng, p.off_slot_exp);
    uint32_t *ff = amoe_ptr<uint32_t>(eng, p.off_fault_flag);

    if (C == 1) {
        amoe_dispatch_c1_kernel<<<1, 128, 0, stream>>>(
            topk_idx, counts, offsets, poff, toff, tmap, smap, psmap, inv, sexp, ff,
            M, c.num_experts, c.top_k, TM);
        return cudaGetLastError();
    }

    uint16_t *ch = amoe_ptr<uint16_t>(eng, p.off_chunk_hist);
    uint32_t *cb = amoe_ptr<uint32_t>(eng, p.off_chunk_base);
    uint32_t *sb = amoe_ptr<uint32_t>(eng, p.off_scan_blk_sums);
    uint32_t *cf = amoe_ptr<uint32_t>(eng, p.off_chunk_fault);
    int32_t C_blk = (C + 63) / 64;

    amoe_dispatch_s1_hist_kernel<<<(uint32_t)C, 32, 0, stream>>>(
        topk_idx, ch, cf, M, c.num_experts, CS, C);
    cudaError_t err = cudaGetLastError();
    if (err != cudaSuccess) return err;

    dim3 g2a((uint32_t)c.num_experts, (uint32_t)C_blk);
    amoe_dispatch_s2a_scan_kernel<<<g2a, 64, 0, stream>>>(ch, cb, sb, counts, c.num_experts, C, C_blk);
    if ((err = cudaGetLastError()) != cudaSuccess) return err;

    if (C_blk > 1) {
        amoe_dispatch_s2b_merge_kernel<<<(uint32_t)c.num_experts, 64, 0, stream>>>(
            cb, sb, counts, c.num_experts, C, C_blk);
        if ((err = cudaGetLastError()) != cudaSuccess) return err;
    }

    amoe_dispatch_s2c_offsets_kernel<<<1, 128, 0, stream>>>(
        counts, cf, offsets, poff, toff, ff, c.num_experts, C, TM);
    if ((err = cudaGetLastError()) != cudaSuccess) return err;

    if (!skip_tilemap) {
        amoe_dispatch_s2d_tilemap_kernel<<<(uint32_t)c.num_experts, 64, 0, stream>>>(
            counts, poff, toff, tmap, inv, c.num_experts);
        if ((err = cudaGetLastError()) != cudaSuccess) return err;
    }

    amoe_dispatch_s3_rank_kernel<<<(uint32_t)C, 32, 0, stream>>>(
        topk_idx, cb, offsets, poff, smap, psmap, inv, sexp, M, c.num_experts, c.top_k, CS, C);
    return cudaGetLastError();
}

/* Fast 2-stage cp.async.cg BK=64 BF16 shared-expert Gate+Up+SwiGLU (BM=64, BN=64, 48 KB smem). */
__global__ void __launch_bounds__(128, 2)
amoe_shared_bf16_gu_kernel(
    const uint16_t *__restrict__ x, const uint16_t *__restrict__ w_gu,
    uint16_t *__restrict__ inter, int32_t B, int32_t D, int32_t Is) {
    __shared__ uint16_t sA[2][64][64];
    __shared__ uint16_t sBg[2][64][64];
    __shared__ uint16_t sBu[2][64][64];
    int32_t tid = (int32_t)threadIdx.x, warp = tid >> 5, lane = tid & 31;
    int32_t wm = warp >> 1, wn = warp & 1;
    int32_t m0 = (int32_t)blockIdx.y * 64, n0 = (int32_t)blockIdx.x * 64;
    const uint16_t *wg_b = w_gu + (size_t)n0 * D;
    const uint16_t *wu_b = w_gu + (size_t)(Is + n0) * D;
    float ag[2][4][4], au[2][4][4];
    #pragma unroll
    for (int mi = 0; mi < 2; ++mi)
        #pragma unroll
        for (int ni = 0; ni < 4; ++ni)
            #pragma unroll
            for (int q = 0; q < 4; ++q) { ag[mi][ni][q] = 0.0f; au[mi][ni][q] = 0.0f; }

    auto ld = [&](int st, int ks) {
        int32_t k0 = ks << 6;
        #pragma unroll
        for (int it = 0; it < 4; ++it) {
            int idx = tid + it * 128, r = idx >> 3, c8 = idx & 7, sw = amoe_swz8(r, c8);
            if (m0 + r < B) amoe_cp_async_16(&sA[st][r][sw], x + (size_t)(m0 + r) * D + k0 + (c8 << 3));
            else *reinterpret_cast<uint4 *>(&sA[st][r][sw]) = make_uint4(0u, 0u, 0u, 0u);
            amoe_cp_async_16_l2_256(&sBg[st][r][sw], wg_b + (size_t)r * D + k0 + (c8 << 3));
            amoe_cp_async_16_l2_256(&sBu[st][r][sw], wu_b + (size_t)r * D + k0 + (c8 << 3));
        }
        amoe_cp_async_commit();
    };
    int32_t k_steps = D >> 6;
    ld(0, 0);
    for (int ks = 0; ks < k_steps; ++ks) {
        int cur = ks & 1;
        if (ks + 1 < k_steps) { ld(cur ^ 1, ks + 1); amoe_cp_async_wait<1>(); }
        else amoe_cp_async_wait<0>();
        __syncthreads();
        #pragma unroll
        for (int kk = 0; kk < 4; ++kk) {
            uint32_t ar[2][4];
            #pragma unroll
            for (int mi = 0; mi < 2; ++mi) {
                int r = wm * 32 + mi * 16 + (lane & 15);
                amoe_ldmatrix_x4(ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3],
                                 &sA[cur][r][amoe_swz8(r, (kk << 1) + (lane >> 4))]);
            }
            #pragma unroll
            for (int np = 0; np < 2; ++np) {
                int r = wn * 32 + np * 16 + ((lane >> 4) << 3) + (lane & 7);
                int sw = amoe_swz8(r, (kk << 1) + ((lane >> 3) & 1));
                uint32_t g0, g1, g2, g3, u0, u1, u2, u3;
                amoe_ldmatrix_x4(g0, g1, g2, g3, &sBg[cur][r][sw]);
                amoe_ldmatrix_x4(u0, u1, u2, u3, &sBu[cur][r][sw]);
                #pragma unroll
                for (int mi = 0; mi < 2; ++mi) {
                    amoe_mma_bf16_16x8x16(ag[mi][np*2][0], ag[mi][np*2][1], ag[mi][np*2][2], ag[mi][np*2][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], g0, g1);
                    amoe_mma_bf16_16x8x16(ag[mi][np*2+1][0], ag[mi][np*2+1][1], ag[mi][np*2+1][2], ag[mi][np*2+1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], g2, g3);
                    amoe_mma_bf16_16x8x16(au[mi][np*2][0], au[mi][np*2][1], au[mi][np*2][2], au[mi][np*2][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], u0, u1);
                    amoe_mma_bf16_16x8x16(au[mi][np*2+1][0], au[mi][np*2+1][1], au[mi][np*2+1][2], au[mi][np*2+1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], u2, u3);
                }
            }
        }
        __syncthreads();
    }
    int32_t grp = lane >> 2, tg = lane & 3;
    #pragma unroll
    for (int mi = 0; mi < 2; ++mi) {
        int32_t rows[2] = {wm * 32 + mi * 16 + grp, wm * 32 + mi * 16 + grp + 8};
        #pragma unroll
        for (int ni = 0; ni < 4; ++ni) {
            int32_t col0 = n0 + wn * 32 + ni * 8 + tg * 2;
            for (int ri = 0; ri < 2; ++ri) {
                int32_t gr = m0 + rows[ri];
                if (gr < B) {
                    uint16_t *dst = inter + (size_t)gr * Is + col0;
                    dst[0] = amoe_f32_to_bf16_bits(amoe_swiglu(ag[mi][ni][ri*2], au[mi][ni][ri*2]));
                    dst[1] = amoe_f32_to_bf16_bits(amoe_swiglu(ag[mi][ni][ri*2+1], au[mi][ni][ri*2+1]));
                }
            }
        }
    }
}

/* Fast 2-stage cp.async.cg BK=64 BF16 shared-expert Down (BM=64, BN=64, 32 KB smem). */
__global__ void __launch_bounds__(128, 3)
amoe_shared_bf16_dn_kernel(
    const uint16_t *__restrict__ inter, const uint16_t *__restrict__ w_dn,
    uint16_t *__restrict__ out, int32_t B, int32_t D, int32_t Is) {
    __shared__ uint16_t sA[2][64][64];
    __shared__ uint16_t sB[2][64][64];
    int32_t tid = (int32_t)threadIdx.x, warp = tid >> 5, lane = tid & 31;
    int32_t wm = warp >> 1, wn = warp & 1;
    int32_t m0 = (int32_t)blockIdx.y * 64, n0 = (int32_t)blockIdx.x * 64;
    const uint16_t *wb = w_dn + (size_t)n0 * Is;
    float ac[2][4][4];
    #pragma unroll
    for (int mi = 0; mi < 2; ++mi)
        #pragma unroll
        for (int ni = 0; ni < 4; ++ni)
            #pragma unroll
            for (int q = 0; q < 4; ++q) ac[mi][ni][q] = 0.0f;

    auto ld = [&](int st, int ks) {
        int32_t k0 = ks << 6;
        #pragma unroll
        for (int it = 0; it < 4; ++it) {
            int idx = tid + it * 128, r = idx >> 3, c8 = idx & 7, sw = amoe_swz8(r, c8);
            if (m0 + r < B) amoe_cp_async_16(&sA[st][r][sw], inter + (size_t)(m0 + r) * Is + k0 + (c8 << 3));
            else *reinterpret_cast<uint4 *>(&sA[st][r][sw]) = make_uint4(0u, 0u, 0u, 0u);
            amoe_cp_async_16_l2_256(&sB[st][r][sw], wb + (size_t)r * Is + k0 + (c8 << 3));
        }
        amoe_cp_async_commit();
    };
    int32_t k_steps = Is >> 6;
    ld(0, 0);
    for (int ks = 0; ks < k_steps; ++ks) {
        int cur = ks & 1;
        if (ks + 1 < k_steps) { ld(cur ^ 1, ks + 1); amoe_cp_async_wait<1>(); }
        else amoe_cp_async_wait<0>();
        __syncthreads();
        #pragma unroll
        for (int kk = 0; kk < 4; ++kk) {
            uint32_t ar[2][4];
            #pragma unroll
            for (int mi = 0; mi < 2; ++mi) {
                int r = wm * 32 + mi * 16 + (lane & 15);
                amoe_ldmatrix_x4(ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3],
                                 &sA[cur][r][amoe_swz8(r, (kk << 1) + (lane >> 4))]);
            }
            #pragma unroll
            for (int np = 0; np < 2; ++np) {
                int r = wn * 32 + np * 16 + ((lane >> 4) << 3) + (lane & 7);
                uint32_t b0, b1, b2, b3;
                amoe_ldmatrix_x4(b0, b1, b2, b3, &sB[cur][r][amoe_swz8(r, (kk << 1) + ((lane >> 3) & 1))]);
                #pragma unroll
                for (int mi = 0; mi < 2; ++mi) {
                    amoe_mma_bf16_16x8x16(ac[mi][np*2][0], ac[mi][np*2][1], ac[mi][np*2][2], ac[mi][np*2][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], b0, b1);
                    amoe_mma_bf16_16x8x16(ac[mi][np*2+1][0], ac[mi][np*2+1][1], ac[mi][np*2+1][2], ac[mi][np*2+1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], b2, b3);
                }
            }
        }
        __syncthreads();
    }
    int32_t grp = lane >> 2, tg = lane & 3;
    #pragma unroll
    for (int mi = 0; mi < 2; ++mi) {
        int32_t rows[2] = {wm * 32 + mi * 16 + grp, wm * 32 + mi * 16 + grp + 8};
        #pragma unroll
        for (int ni = 0; ni < 4; ++ni) {
            int32_t col0 = n0 + wn * 32 + ni * 8 + tg * 2;
            for (int ri = 0; ri < 2; ++ri) {
                int32_t gr = m0 + rows[ri];
                if (gr < B) {
                    uint16_t *dst = out + (size_t)gr * D + col0;
                    dst[0] = amoe_f32_to_bf16_bits(ac[mi][ni][ri*2]);
                    dst[1] = amoe_f32_to_bf16_bits(ac[mi][ni][ri*2+1]);
                }
            }
        }
    }
}

static inline cudaError_t amoe_launch_shared_branch(
    AlienMoeEngine *eng, const uint16_t *x_bf16, int32_t B, cudaStream_t sh) {
    const AlienMoeConfig &c = eng->cfg;
    const AmoeWorkspacePlan &p = eng->plan;
    if (c.dtype == AMOE_DTYPE_BF16 && B > 0) {
        uint16_t *si = amoe_ptr<uint16_t>(eng, p.off_shared_inter);
        dim3 g1((uint32_t)(c.shared_inter_dim >> 6), (uint32_t)((B + 63) >> 6));
        amoe_shared_bf16_gu_kernel<<<g1, 128, 0, sh>>>(
            x_bf16, static_cast<const uint16_t *>(eng->w.w_shared_gu), si, B, c.hidden_dim, c.shared_inter_dim);
        cudaError_t e = cudaGetLastError();
        if (e != cudaSuccess) return e;
        dim3 g2((uint32_t)(c.hidden_dim >> 6), (uint32_t)((B + 63) >> 6));
        amoe_shared_bf16_dn_kernel<<<g2, 128, 0, sh>>>(
            si, static_cast<const uint16_t *>(eng->w.w_shared_down),
            amoe_ptr<uint16_t>(eng, p.off_shared_out), B, c.hidden_dim, c.shared_inter_dim);
        return cudaGetLastError();
    }
    int is_w8a8 = (c.dtype == AMOE_DTYPE_FP8_E4M3);
    int is_blk128 = is_w8a8 && (c.fp8_scale_mode == AMOE_FP8_SCALE_BLOCK_128);

    const void *x_in = x_bf16;
    float *s_x = nullptr;
    if (is_w8a8) {
        uint8_t *sx_fp8 = amoe_ptr<uint8_t>(eng, p.off_shared_x_fp8);
        s_x = amoe_ptr<float>(eng, p.off_shared_s_x);
        amoe_quant_dense_bf16_to_fp8_kernel<<<(B + 3) / 4, 128, 0, sh>>>(
            x_bf16, sx_fp8, s_x, B, c.hidden_dim, is_blk128);
        cudaError_t e = cudaGetLastError();
        if (e != cudaSuccess) return e;
        x_in = sx_fp8;
    }

    uint16_t *s_inter_bf16 = is_blk128 ? nullptr : amoe_ptr<uint16_t>(eng, p.off_shared_inter);
    uint8_t  *s_inter_fp8  = is_w8a8 ? amoe_ptr<uint8_t>(eng, p.off_shared_inter_fp8) : nullptr;
    float    *s_si         = is_w8a8 ? amoe_ptr<float>(eng, p.off_shared_s_inter) : nullptr;

    if (B <= 16) {
        dim3 g_gu((uint32_t)(c.shared_inter_dim / 128), 1u);
        amoe_shared_gate_up_tc_kernel<16><<<g_gu, 128, 0, sh>>>(
            x_in, s_x, eng->w.w_shared_gu, static_cast<const float *>(eng->w.s_shared_gu),
            s_inter_bf16, s_inter_fp8, s_si, B, c.hidden_dim, c.shared_inter_dim,
            c.dtype, c.fp8_scale_mode);
    } else {
        dim3 g_gu((uint32_t)(c.shared_inter_dim / 128), (uint32_t)((B + 63) / 64));
        amoe_shared_gate_up_tc_kernel<64><<<g_gu, 128, 0, sh>>>(
            x_in, s_x, eng->w.w_shared_gu, static_cast<const float *>(eng->w.s_shared_gu),
            s_inter_bf16, s_inter_fp8, s_si, B, c.hidden_dim, c.shared_inter_dim,
            c.dtype, c.fp8_scale_mode);
    }
    cudaError_t e = cudaGetLastError();
    if (e != cudaSuccess) return e;

    const void *inter_for_down = s_inter_bf16;
    if (is_w8a8) {
        if (!is_blk128) {
            amoe_quant_dense_bf16_to_fp8_kernel<<<(B + 3) / 4, 128, 0, sh>>>(
                s_inter_bf16, s_inter_fp8, s_si, B, c.shared_inter_dim, 0);
            if ((e = cudaGetLastError()) != cudaSuccess) return e;
        }
        inter_for_down = s_inter_fp8;
    }

    if (B <= 16) {
        dim3 g_dn((uint32_t)(c.hidden_dim / 64), 1u);
        amoe_shared_down_tc_kernel<16><<<g_dn, 128, 0, sh>>>(
            inter_for_down, s_si, eng->w.w_shared_down, static_cast<const float *>(eng->w.s_shared_down),
            amoe_ptr<uint16_t>(eng, p.off_shared_out), B, c.hidden_dim, c.shared_inter_dim,
            c.dtype, c.fp8_scale_mode);
    } else {
        dim3 g_dn((uint32_t)(c.hidden_dim / 64), (uint32_t)((B + 63) / 64));
        amoe_shared_down_tc_kernel<64><<<g_dn, 128, 0, sh>>>(
            inter_for_down, s_si, eng->w.w_shared_down, static_cast<const float *>(eng->w.s_shared_down),
            amoe_ptr<uint16_t>(eng, p.off_shared_out), B, c.hidden_dim, c.shared_inter_dim,
            c.dtype, c.fp8_scale_mode);
    }
    return cudaGetLastError();
}

#endif /* AMOE_LAUNCH_AUX_CUH */
