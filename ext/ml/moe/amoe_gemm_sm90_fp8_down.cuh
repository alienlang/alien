/* AlienMoE -- Hopper (sm_90a) Native FP8 E4M3 W8A8 Down WGMMA + 3D/2D-TMA
 * (2-Consumer-WG BN=256 when D >= 256 for 2x Tensor Core throughput, 1-WG BN=128
 * when D == 128; mandatory K=128 IEEE FP32 CUDA-core promotion in BOTH modes).
 */
#ifndef AMOE_GEMM_SM90_FP8_DOWN_CUH
#define AMOE_GEMM_SM90_FP8_DOWN_CUH

#include "amoe_gemm_sm90_fp8_gu.cuh"

/* 2-Consumer-WG FP8 Down (TM=64, BN_cta=256, BK=128, STAGES=4, 384 threads, 161 KB smem). */
template <int IS_BLK128>
__global__ void __launch_bounds__(384, 1)
amoe_sm90_fp8_down_prefill64_2wg_kernel(
    const __grid_constant__ CUtensorMap tmap_inter_fp8,
    const __grid_constant__ CUtensorMap tmap_wd,
    const float *__restrict__ s_inter,
    const float *__restrict__ s_down,
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ y_perm,
    int32_t E, int32_t D, int32_t I) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    constexpr int STAGES = 4;
    constexpr uint32_t A_BYTES = 64u * 128u;   /* 8192 B */
    constexpr uint32_t B_BYTES = 128u * 128u;  /* 16384 B per WG */
    constexpr uint32_t STAGE_BYTES = A_BYTES + 2u * B_BYTES; /* 40960 B */

    extern __shared__ uint8_t smem_dyn[];
    __shared__ uint64_t full_mbar[STAGES];
    __shared__ uint64_t empty_mbar[STAGES];

    uintptr_t base_ptr = (reinterpret_cast<uintptr_t>(smem_dyn) + 1023u) & ~uintptr_t(1023u);
    uint8_t *ring_base = reinterpret_cast<uint8_t *>(base_ptr);

    int32_t tid = (int32_t)threadIdx.x;
    int32_t wg = tid >> 7;
    if (tid == 0) {
        #pragma unroll
        for (int s = 0; s < STAGES; ++s) {
            amoe_mbarrier_init(&full_mbar[s], 1u);
            amoe_mbarrier_init(&empty_mbar[s], 2u);
        }
        amoe_fence_mbarrier_init();
    }
    __syncthreads();

    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = D >> 8; /* 256 cols per CTA */
    int32_t n_blk128_total = D >> 7;
    int32_t total_tasks = total_tiles * n_tiles;
    int32_t num_g = I >> 7;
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
                int32_t n0 = n_tile << 8;

                for (int32_t gr = 0; gr < num_g; ++gr) {
                    int s = (int)(step & 3ull);
                    uint32_t p = (uint32_t)((step >> 2) & 1ull);
                    if (step >= (uint64_t)STAGES) amoe_mbarrier_wait_parity(&empty_mbar[s], p ^ 1u);
                    uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                    amoe_mbarrier_expect_tx(&full_mbar[s], STAGE_BYTES);
                    amoe_tma_load_2d(stg, &tmap_inter_fp8, &full_mbar[s], gr << 7, p0);
                    amoe_tma_load_3d(stg + A_BYTES,           &tmap_wd, &full_mbar[s], gr << 7, n0,       e);
                    amoe_tma_load_3d(stg + A_BYTES + B_BYTES, &tmap_wd, &full_mbar[s], gr << 7, n0 + 128, e);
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
            int32_t cnt = counts[e], o_e = offsets[e], p0 = padded_offsets[e] + r0;
            int32_t n_blk128 = (n_tile << 1) + wg;
            int32_t n0 = n_blk128 << 7;

            float out[64];
            #pragma unroll
            for (int i = 0; i < 64; ++i) out[i] = 0.0f;

            for (int32_t gr = 0; gr < num_g; ++gr) {
                int s = (int)(step & 3ull);
                uint32_t p = (uint32_t)((step >> 2) & 1ull);
                amoe_mbarrier_wait_parity(&full_mbar[s], p);

                uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                uint64_t da = amoe_wgmma_desc_128b(amoe_sm90_u32(stg));
                uint64_t db = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES + (size_t)wg * B_BYTES));

                float inn[64];
                amoe_wgmma_fence();
                amoe_wgmma_fp8_m64n128k32<0>(inn, da, db);
                #pragma unroll
                for (int kk = 1; kk < 4; ++kk) {
                    amoe_wgmma_fp8_m64n128k32<1>(inn, da + (uint64_t)(kk * 2), db + (uint64_t)(kk * 2));
                }
                amoe_wgmma_commit();
                amoe_wgmma_wait<0>();
                if (wg == 0) amoe_bar_sync<2, 128>();
                else         amoe_bar_sync<3, 128>();
                if (local_tid == 0) amoe_mbarrier_arrive(&empty_mbar[s]);

                if constexpr (IS_BLK128) {
                    float sa0 = s_inter[(size_t)(p0 + row0) * num_g + gr];
                    float sa1 = s_inter[(size_t)(p0 + row1) * num_g + gr];
                    float sw  = s_down[((size_t)e * n_blk128_total + n_blk128) * num_g + gr];
                    float f0 = sa0 * sw, f1 = sa1 * sw;
                    #pragma unroll
                    for (int j = 0; j < 16; ++j) {
                        out[j*4+0] = __fadd_rn(out[j*4+0], inn[j*4+0] * f0);
                        out[j*4+1] = __fadd_rn(out[j*4+1], inn[j*4+1] * f0);
                        out[j*4+2] = __fadd_rn(out[j*4+2], inn[j*4+2] * f1);
                        out[j*4+3] = __fadd_rn(out[j*4+3], inn[j*4+3] * f1);
                    }
                } else {
                    #pragma unroll
                    for (int i = 0; i < 64; ++i) out[i] = __fadd_rn(out[i], inn[i]);
                }
                ++step;
            }

            int32_t gr0 = r0 + row0, gr1 = r0 + row1;
            float sa0 = IS_BLK128 ? 1.0f : s_inter[p0 + row0];
            float sa1 = IS_BLK128 ? 1.0f : s_inter[p0 + row1];
            #pragma unroll
            for (int j = 0; j < 16; ++j) {
                int32_t col = n0 + j * 8 + tg * 2;
                float sw0 = IS_BLK128 ? 1.0f : s_down[(size_t)e * D + col];
                float sw1 = IS_BLK128 ? 1.0f : s_down[(size_t)e * D + col + 1];
                if (gr0 < cnt) {
                    uint16_t *dst0 = y_perm + (size_t)(o_e + gr0) * D + col;
                    dst0[0] = amoe_f32_to_bf16_bits(out[j*4+0] * (sa0 * sw0));
                    dst0[1] = amoe_f32_to_bf16_bits(out[j*4+1] * (sa0 * sw1));
                }
                if (gr1 < cnt) {
                    uint16_t *dst1 = y_perm + (size_t)(o_e + gr1) * D + col;
                    dst1[0] = amoe_f32_to_bf16_bits(out[j*4+2] * (sa1 * sw0));
                    dst1[1] = amoe_f32_to_bf16_bits(out[j*4+3] * (sa1 * sw1));
                }
            }
        }
    }
#else
    (void)tmap_inter_fp8; (void)tmap_wd; (void)s_inter; (void)s_down; (void)counts;
    (void)offsets; (void)padded_offsets; (void)tile_offsets; (void)tile_map; (void)y_perm;
    (void)E; (void)D; (void)I;
    __trap();
#endif
}

/* 1-Consumer-WG fallback for D % 256 != 0 (e.g., D == 128, 384). */
template <int IS_BLK128>
__global__ void __launch_bounds__(256, 1)
amoe_sm90_fp8_down_prefill64_kernel(
    const __grid_constant__ CUtensorMap tmap_inter_fp8,
    const __grid_constant__ CUtensorMap tmap_wd,
    const float *__restrict__ s_inter,
    const float *__restrict__ s_down,
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ y_perm,
    int32_t E, int32_t D, int32_t I) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    constexpr int STAGES = 4;
    constexpr uint32_t A_BYTES = 64u * 128u, B_BYTES = 128u * 128u, STAGE_BYTES = A_BYTES + B_BYTES;
    extern __shared__ uint8_t smem_dyn[];
    __shared__ uint64_t full_mbar[STAGES], empty_mbar[STAGES];
    uint8_t *ring_base = reinterpret_cast<uint8_t *>((reinterpret_cast<uintptr_t>(smem_dyn) + 1023u) & ~uintptr_t(1023u));
    int32_t tid = (int32_t)threadIdx.x, wg = tid >> 7;
    if (tid == 0) {
        #pragma unroll
        for (int s = 0; s < STAGES; ++s) { amoe_mbarrier_init(&full_mbar[s], 1u); amoe_mbarrier_init(&empty_mbar[s], 1u); }
        amoe_fence_mbarrier_init();
    }
    __syncthreads();
    int32_t total_tiles = tile_offsets[E], n_tiles = D >> 7, total_tasks = total_tiles * n_tiles, num_g = I >> 7;
    if (wg == 1) {
        amoe_setmaxnreg_dec<40>();
        if (tid == 128) {
            uint64_t step = 0;
            for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
                int32_t m_tile = task % total_tiles, n_tile = task / total_tiles;
                uint64_t entry = tile_map[m_tile];
                int32_t e = (int32_t)(entry >> 32), p0 = padded_offsets[e] + (int32_t)(entry & 0xFFFFFFFFu) * 64;
                for (int32_t gr = 0; gr < num_g; ++gr) {
                    int s = (int)(step & 3ull); uint32_t p = (uint32_t)((step >> 2) & 1ull);
                    if (step >= (uint64_t)STAGES) amoe_mbarrier_wait_parity(&empty_mbar[s], p ^ 1u);
                    uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                    amoe_mbarrier_expect_tx(&full_mbar[s], STAGE_BYTES);
                    amoe_tma_load_2d(stg, &tmap_inter_fp8, &full_mbar[s], gr << 7, p0);
                    amoe_tma_load_3d(stg + A_BYTES, &tmap_wd, &full_mbar[s], gr << 7, n_tile << 7, e);
                    ++step;
                }
            }
        }
    } else {
        amoe_setmaxnreg_inc<232>();
        int32_t warp = tid >> 5, lane = tid & 31, grp = lane >> 2, tg = lane & 3;
        int32_t row0 = warp * 16 + grp, row1 = row0 + 8;
        uint64_t step = 0;
        for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
            int32_t m_tile = task % total_tiles, n_tile = task / total_tiles;
            uint64_t entry = tile_map[m_tile];
            int32_t e = (int32_t)(entry >> 32), r0 = (int32_t)(entry & 0xFFFFFFFFu) * 64;
            int32_t cnt = counts[e], o_e = offsets[e], p0 = padded_offsets[e] + r0, n0 = n_tile << 7;
            float out[64];
            #pragma unroll
            for (int i = 0; i < 64; ++i) out[i] = 0.0f;
            for (int32_t gr = 0; gr < num_g; ++gr) {
                int s = (int)(step & 3ull); uint32_t p = (uint32_t)((step >> 2) & 1ull);
                amoe_mbarrier_wait_parity(&full_mbar[s], p);
                uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                uint64_t da = amoe_wgmma_desc_128b(amoe_sm90_u32(stg));
                uint64_t db = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES));
                float inn[64];
                amoe_wgmma_fence();
                amoe_wgmma_fp8_m64n128k32<0>(inn, da, db);
                #pragma unroll
                for (int kk = 1; kk < 4; ++kk) amoe_wgmma_fp8_m64n128k32<1>(inn, da + (uint64_t)(kk*2), db + (uint64_t)(kk*2));
                amoe_wgmma_commit(); amoe_wgmma_wait<0>(); amoe_bar_sync<2, 128>();
                if (tid == 0) amoe_mbarrier_arrive(&empty_mbar[s]);
                if constexpr (IS_BLK128) {
                    float f0 = s_inter[(size_t)(p0 + row0)*num_g + gr] * s_down[((size_t)e*n_tiles + n_tile)*num_g + gr];
                    float f1 = s_inter[(size_t)(p0 + row1)*num_g + gr] * s_down[((size_t)e*n_tiles + n_tile)*num_g + gr];
                    #pragma unroll
                    for (int j = 0; j < 16; ++j) {
                        out[j*4+0] = __fadd_rn(out[j*4+0], inn[j*4+0]*f0); out[j*4+1] = __fadd_rn(out[j*4+1], inn[j*4+1]*f0);
                        out[j*4+2] = __fadd_rn(out[j*4+2], inn[j*4+2]*f1); out[j*4+3] = __fadd_rn(out[j*4+3], inn[j*4+3]*f1);
                    }
                } else {
                    #pragma unroll
                    for (int i = 0; i < 64; ++i) out[i] = __fadd_rn(out[i], inn[i]);
                }
                ++step;
            }
            int32_t gr0 = r0 + row0, gr1 = r0 + row1;
            float sa0 = IS_BLK128 ? 1.0f : s_inter[p0 + row0], sa1 = IS_BLK128 ? 1.0f : s_inter[p0 + row1];
            #pragma unroll
            for (int j = 0; j < 16; ++j) {
                int32_t col = n0 + j * 8 + tg * 2;
                float sw0 = IS_BLK128 ? 1.0f : s_down[(size_t)e*D + col], sw1 = IS_BLK128 ? 1.0f : s_down[(size_t)e*D + col + 1];
                if (gr0 < cnt) { uint16_t *d0 = y_perm + (size_t)(o_e + gr0)*D + col; d0[0] = amoe_f32_to_bf16_bits(out[j*4+0]*(sa0*sw0)); d0[1] = amoe_f32_to_bf16_bits(out[j*4+1]*(sa0*sw1)); }
                if (gr1 < cnt) { uint16_t *d1 = y_perm + (size_t)(o_e + gr1)*D + col; d1[0] = amoe_f32_to_bf16_bits(out[j*4+2]*(sa1*sw0)); d1[1] = amoe_f32_to_bf16_bits(out[j*4+3]*(sa1*sw1)); }
            }
        }
    }
#else
    (void)tmap_inter_fp8; (void)tmap_wd; (void)s_inter; (void)s_down; (void)counts;
    (void)offsets; (void)padded_offsets; (void)tile_offsets; (void)tile_map; (void)y_perm;
    (void)E; (void)D; (void)I;
    __trap();
#endif
}

#endif /* AMOE_GEMM_SM90_FP8_DOWN_CUH */
