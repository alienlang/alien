/* AlienMoE -- Hopper (sm_90a) Native FP8 E4M3 W8A8 WGMMA + 3D/2D-TMA kernels
 * with mandatory K=128 IEEE FP32 CUDA-core promotion in BOTH per-channel AND
 * block-128 modes, 2-WG BN=128 Gate+Up two-barrier s_amax exchange (block-128 only),
 * and Down m64n128k32 bound strictly to inter_fp8.
 */
#ifndef AMOE_GEMM_SM90_FP8_GU_CUH
#define AMOE_GEMM_SM90_FP8_GU_CUH

#include "amoe_sm90_tma.cuh"

/* Hopper FP8 W8A8 Prefill Gate+Up (TM=64, BN_cta=128, BK=128, STAGES=4, 384 th = 2 consumer WGs + 1 producer WG):
 * WG0 owns cols [n0..n0+63], WG1 owns cols [n0+64..n0+127], WG2 = Producer TMA (setmaxnreg.dec 40).
 * Smem: 1024B align + 4 * (8KB A + 16KB Bg + 16KB Bu) = 161 KB + 512B s_amax <= 227 KB!
 */
template <int IS_BLK128>
__global__ void __launch_bounds__(384, 1)
amoe_sm90_fp8_gate_up_prefill64_kernel(
    const __grid_constant__ CUtensorMap tmap_x,
    const __grid_constant__ CUtensorMap tmap_wgu,
    const float *__restrict__ s_x,
    const float *__restrict__ s_gu,
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ inter_bf16,
    uint8_t *__restrict__ inter_fp8,
    float *__restrict__ s_inter,
    int32_t E, int32_t D, int32_t I) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    constexpr int STAGES = 4;
    constexpr uint32_t A_BYTES = 64u * 128u;   /* 8192 B */
    constexpr uint32_t B_HALF  = 64u * 128u;   /* 8192 B */
    constexpr uint32_t STAGE_BYTES = A_BYTES + 4u * B_HALF; /* 40960 B */

    extern __shared__ uint8_t smem_dyn[];
    __shared__ uint64_t full_mbar[STAGES];
    __shared__ uint64_t empty_mbar[STAGES];
    __shared__ float s_amax[2][64];

    uintptr_t base_ptr = (reinterpret_cast<uintptr_t>(smem_dyn) + 1023u) & ~uintptr_t(1023u);
    uint8_t *ring_base = reinterpret_cast<uint8_t *>(base_ptr);

    int32_t tid = (int32_t)threadIdx.x;
    int32_t wg = tid >> 7;
    if (tid == 0) {
        #pragma unroll
        for (int s = 0; s < STAGES; ++s) {
            amoe_mbarrier_init(&full_mbar[s], 1u);
            amoe_mbarrier_init(&empty_mbar[s], 2u); /* 2 consumer WGs */
        }
        amoe_fence_mbarrier_init();
    }
    __syncthreads();

    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = I >> 7; /* 128 cols per CTA */
    int32_t total_tasks = total_tiles * n_tiles;
    int32_t num_g = D >> 7;
    constexpr int GROUP_M = 8;

    if (wg == 2) {
        amoe_setmaxnreg_dec<40>();
        if (tid == 256) {
            uint64_t step = 0;
            for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
                int32_t num_in_grp = GROUP_M * n_tiles;
                int32_t grp_id = task / num_in_grp;
                int32_t first_m = grp_id * GROUP_M;
                int32_t grp_m = (total_tiles - first_m < GROUP_M) ? (total_tiles - first_m) : GROUP_M;
                int32_t in_g = task - grp_id * num_in_grp;
                int32_t m_tile = first_m + (in_g % grp_m);
                int32_t n_tile = in_g / grp_m;

                uint64_t entry = tile_map[m_tile];
                int32_t e = (int32_t)(entry >> 32);
                int32_t p0 = padded_offsets[e] + (int32_t)(entry & 0xFFFFFFFFu) * 64;
                int32_t n0 = n_tile << 7;

                for (int32_t gr = 0; gr < num_g; ++gr) {
                    int s = (int)(step & 3ull);
                    uint32_t p = (uint32_t)((step >> 2) & 1ull);
                    if (step >= (uint64_t)STAGES) amoe_mbarrier_wait_parity(&empty_mbar[s], p ^ 1u);
                    uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                    amoe_mbarrier_expect_tx(&full_mbar[s], STAGE_BYTES);
                    amoe_tma_load_2d(stg, &tmap_x, &full_mbar[s], gr << 7, p0);
                    amoe_tma_load_3d(stg + A_BYTES,              &tmap_wgu, &full_mbar[s], gr << 7, n0,          e);
                    amoe_tma_load_3d(stg + A_BYTES + B_HALF,     &tmap_wgu, &full_mbar[s], gr << 7, n0 + 64,     e);
                    amoe_tma_load_3d(stg + A_BYTES + 2u*B_HALF,  &tmap_wgu, &full_mbar[s], gr << 7, I + n0,      e);
                    amoe_tma_load_3d(stg + A_BYTES + 3u*B_HALF,  &tmap_wgu, &full_mbar[s], gr << 7, I + n0 + 64, e);
                    ++step;
                }
            }
        }
    } else {
        amoe_setmaxnreg_inc<232>();
        int32_t local_tid = tid & 127;
        int32_t warp = local_tid >> 5, lane = local_tid & 31;
        int32_t grp = lane >> 2, tg = lane & 3;
        int32_t row0 = warp * 16 + grp, row1 = row0 + 8;
        uint64_t step = 0;

        for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
            int32_t num_in_grp = GROUP_M * n_tiles;
            int32_t grp_id = task / num_in_grp;
            int32_t first_m = grp_id * GROUP_M;
            int32_t grp_m = (total_tiles - first_m < GROUP_M) ? (total_tiles - first_m) : GROUP_M;
            int32_t in_g = task - grp_id * num_in_grp;
            int32_t m_tile = first_m + (in_g % grp_m);
            int32_t n_tile = in_g / grp_m;

            uint64_t entry = tile_map[m_tile];
            int32_t e = (int32_t)(entry >> 32);
            int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * 64;
            int32_t cnt = counts[e];
            int32_t p0 = padded_offsets[e] + r0;
            int32_t n0 = (n_tile << 7) + (wg << 6);

            float out_g[32], out_u[32];
            #pragma unroll
            for (int i = 0; i < 32; ++i) { out_g[i] = 0.0f; out_u[i] = 0.0f; }

            for (int32_t gr = 0; gr < num_g; ++gr) {
                int s = (int)(step & 3ull);
                uint32_t p = (uint32_t)((step >> 2) & 1ull);
                amoe_mbarrier_wait_parity(&full_mbar[s], p);

                uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                uint64_t da  = amoe_wgmma_desc_128b(amoe_sm90_u32(stg));
                uint64_t dbg = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES + (size_t)wg * B_HALF));
                uint64_t dbu = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES + (size_t)(2 + wg) * B_HALF));

                float in_g[32], in_u[32];
                amoe_wgmma_fence();
                amoe_wgmma_fp8_m64n64k32<0>(in_g, da, dbg);
                amoe_wgmma_fp8_m64n64k32<0>(in_u, da, dbu);
                #pragma unroll
                for (int kk = 1; kk < 4; ++kk) {
                    amoe_wgmma_fp8_m64n64k32<1>(in_g, da + (uint64_t)(kk * 2), dbg + (uint64_t)(kk * 2));
                    amoe_wgmma_fp8_m64n64k32<1>(in_u, da + (uint64_t)(kk * 2), dbu + (uint64_t)(kk * 2));
                }
                amoe_wgmma_commit();
                amoe_wgmma_wait<0>();
                if (wg == 0) amoe_bar_sync<2, 128>();
                else         amoe_bar_sync<3, 128>();
                if (local_tid == 0) amoe_mbarrier_arrive(&empty_mbar[s]);

                /* Mandatory K=128 IEEE FP32 CUDA-core promotion in BOTH modes! */
                if constexpr (IS_BLK128) {
                    float sa0 = s_x[(size_t)(p0 + row0) * num_g + gr];
                    float sa1 = s_x[(size_t)(p0 + row1) * num_g + gr];
                    float sg  = s_gu[((size_t)e * (2 * I >> 7) + n_tile) * num_g + gr];
                    float su  = s_gu[((size_t)e * (2 * I >> 7) + (I >> 7) + n_tile) * num_g + gr];
                    float fg0 = sa0 * sg, fg1 = sa1 * sg, fu0 = sa0 * su, fu1 = sa1 * su;
                    #pragma unroll
                    for (int j = 0; j < 8; ++j) {
                        out_g[j*4+0] = __fadd_rn(out_g[j*4+0], in_g[j*4+0] * fg0);
                        out_g[j*4+1] = __fadd_rn(out_g[j*4+1], in_g[j*4+1] * fg0);
                        out_g[j*4+2] = __fadd_rn(out_g[j*4+2], in_g[j*4+2] * fg1);
                        out_g[j*4+3] = __fadd_rn(out_g[j*4+3], in_g[j*4+3] * fg1);
                        out_u[j*4+0] = __fadd_rn(out_u[j*4+0], in_u[j*4+0] * fu0);
                        out_u[j*4+1] = __fadd_rn(out_u[j*4+1], in_u[j*4+1] * fu0);
                        out_u[j*4+2] = __fadd_rn(out_u[j*4+2], in_u[j*4+2] * fu1);
                        out_u[j*4+3] = __fadd_rn(out_u[j*4+3], in_u[j*4+3] * fu1);
                    }
                } else {
                    #pragma unroll
                    for (int i = 0; i < 32; ++i) {
                        out_g[i] = __fadd_rn(out_g[i], in_g[i]);
                        out_u[i] = __fadd_rn(out_u[i], in_u[i]);
                    }
                }
                ++step;
            }

            int32_t gr0 = r0 + row0, gr1 = r0 + row1;
            if constexpr (IS_BLK128) {
                /* Compute SwiGLU + 64-col NaN-propagating row max across 4 lanes (tg=0..3). */
                float sw[32];
                float m0 = 0.0f, m1 = 0.0f;
                #pragma unroll
                for (int j = 0; j < 8; ++j) {
                    sw[j*4+0] = (gr0 < cnt) ? amoe_swiglu(out_g[j*4+0], out_u[j*4+0]) : 0.0f;
                    sw[j*4+1] = (gr0 < cnt) ? amoe_swiglu(out_g[j*4+1], out_u[j*4+1]) : 0.0f;
                    sw[j*4+2] = (gr1 < cnt) ? amoe_swiglu(out_g[j*4+2], out_u[j*4+2]) : 0.0f;
                    sw[j*4+3] = (gr1 < cnt) ? amoe_swiglu(out_g[j*4+3], out_u[j*4+3]) : 0.0f;
                    m0 = amoe_amax_reduce(m0, amoe_amax_reduce(fabsf(sw[j*4+0]), fabsf(sw[j*4+1])));
                    m1 = amoe_amax_reduce(m1, amoe_amax_reduce(fabsf(sw[j*4+2]), fabsf(sw[j*4+3])));
                }
                m0 = amoe_amax_reduce(m0, __shfl_xor_sync(0xffffffffu, m0, 1));
                m0 = amoe_amax_reduce(m0, __shfl_xor_sync(0xffffffffu, m0, 2));
                m1 = amoe_amax_reduce(m1, __shfl_xor_sync(0xffffffffu, m1, 1));
                m1 = amoe_amax_reduce(m1, __shfl_xor_sync(0xffffffffu, m1, 2));
                if (tg == 0) { s_amax[wg][row0] = m0; s_amax[wg][row1] = m1; }
#ifdef AMOE_TEST_FAULT_INJECT
                if (wg == 1) __nanosleep(400);
#endif
                amoe_bar_sync<1, 256>(); /* publish */
#ifdef AMOE_TEST_FAULT_INJECT
                if (wg == 0) { for (int z = 0; z < 8; ++z) __nanosleep(1000); }
#endif
                float gm0 = amoe_amax_reduce(s_amax[0][row0], s_amax[1][row0]);
                float gm1 = amoe_amax_reduce(s_amax[0][row1], s_amax[1][row1]);
                amoe_bar_sync<1, 256>(); /* read-complete barrier before next tile reuse */

                float sc0 = (gr0 < cnt) ? amoe_compute_fp8_scale(gm0) : 1.0f;
                float sc1 = (gr1 < cnt) ? amoe_compute_fp8_scale(gm1) : 1.0f;
                int b0 = ((amoe_f32_to_bits(sc0) & 0x7fffffffu) > 0x7f800000u);
                int b1 = ((amoe_f32_to_bits(sc1) & 0x7fffffffu) > 0x7f800000u);
                if (wg == 0 && tg == 0) {
                    s_inter[(size_t)(p0 + row0) * n_tiles + n_tile] = sc0;
                    s_inter[(size_t)(p0 + row1) * n_tiles + n_tile] = sc1;
                }
                #pragma unroll
                for (int j = 0; j < 8; ++j) {
                    int32_t col = n0 + j * 8 + tg * 2;
                    uint8_t *d0 = inter_fp8 + (size_t)(p0 + row0) * I + col;
                    uint8_t *d1 = inter_fp8 + (size_t)(p0 + row1) * I + col;
                    if (gr0 < cnt) {
                        d0[0] = b0 ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(sw[j*4+0], sc0));
                        d0[1] = b0 ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(sw[j*4+1], sc0));
                    } else { d0[0] = 0u; d0[1] = 0u; }
                    if (gr1 < cnt) {
                        d1[0] = b1 ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(sw[j*4+2], sc1));
                        d1[1] = b1 ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(sw[j*4+3], sc1));
                    } else { d1[0] = 0u; d1[1] = 0u; }
                }
            } else {
                /* Per-channel: skip s_amax completely, write BF16 inter (zeroing padding). */
                float sa0 = s_x[p0 + row0], sa1 = s_x[p0 + row1];
                #pragma unroll
                for (int j = 0; j < 8; ++j) {
                    int32_t col = n0 + j * 8 + tg * 2;
                    float sg0 = s_gu[(size_t)e * (2 * I) + col], sg1 = s_gu[(size_t)e * (2 * I) + col + 1];
                    float su0 = s_gu[(size_t)e * (2 * I) + I + col], su1 = s_gu[(size_t)e * (2 * I) + I + col + 1];
                    uint16_t *d0 = inter_bf16 + (size_t)(p0 + row0) * I + col;
                    uint16_t *d1 = inter_bf16 + (size_t)(p0 + row1) * I + col;
                    if (gr0 < cnt) {
                        d0[0] = amoe_f32_to_bf16_bits(amoe_swiglu(out_g[j*4+0] * (sa0 * sg0), out_u[j*4+0] * (sa0 * su0)));
                        d0[1] = amoe_f32_to_bf16_bits(amoe_swiglu(out_g[j*4+1] * (sa0 * sg1), out_u[j*4+1] * (sa0 * su1)));
                    } else { d0[0] = 0u; d0[1] = 0u; }
                    if (gr1 < cnt) {
                        d1[0] = amoe_f32_to_bf16_bits(amoe_swiglu(out_g[j*4+2] * (sa1 * sg0), out_u[j*4+2] * (sa1 * su0)));
                        d1[1] = amoe_f32_to_bf16_bits(amoe_swiglu(out_g[j*4+3] * (sa1 * sg1), out_u[j*4+3] * (sa1 * su1)));
                    } else { d1[0] = 0u; d1[1] = 0u; }
                }
            }
        }
    }
#else
    (void)tmap_x; (void)tmap_wgu; (void)s_x; (void)s_gu; (void)counts; (void)padded_offsets;
    (void)tile_offsets; (void)tile_map; (void)inter_bf16; (void)inter_fp8; (void)s_inter;
    (void)E; (void)D; (void)I;
    __trap();
#endif
}

#endif /* AMOE_GEMM_SM90_FP8_GU_CUH */
