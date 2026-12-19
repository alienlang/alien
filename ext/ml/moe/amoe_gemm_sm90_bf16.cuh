/* AlienMoE -- Hopper (sm_90a) Warp-Specialized Persistent BF16 WGMMA + 3D/2D-TMA
 * kernels (4-stage monotonic-step paired full/empty mbarrier ring, 2-Consumer-WG
 * BN=128 Gate+Up + 1-Consumer-WG BN=128 Down, wgmma_wait<1>() async overlap, 0 spills).
 */
#ifndef AMOE_GEMM_SM90_BF16_CUH
#define AMOE_GEMM_SM90_BF16_CUH

#include "amoe_sm90_tma.cuh"

#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
__device__ __forceinline__ void amoe_sm90_decode_task(
    int32_t task, int32_t grp_sz, int32_t n_tiles, int32_t total_tiles,
    int32_t &m_tile, int32_t &n_tile) {
    int32_t num_in_grp = grp_sz * n_tiles;
    int32_t grp_id = task / num_in_grp, first_m = grp_id * grp_sz;
    int32_t grp_m = (total_tiles - first_m < grp_sz) ? (total_tiles - first_m) : grp_sz;
    int32_t in_g = task - grp_id * num_in_grp;
    m_tile = first_m + (in_g % grp_m);
    n_tile = in_g / grp_m;
}
#endif

/* Hopper BF16 Prefill Gate+Up+SwiGLU (TM=64, BN_cta=128, BK=64, STAGES=4, 384 th):
 * WG0 (0..127) owns [n0..n0+63], WG1 (128..255) owns [n0+64..n0+127],
 * WG2 (256..383) = Producer TMA (setmaxnreg.dec 40).
 * Smem = 1024B align + 4 * (8KB A + 16KB Bg + 16KB Bu) = 161 KB <= 227 KB!
 */
__global__ void __launch_bounds__(384, 1)
amoe_sm90_bf16_gate_up_prefill64_kernel(
    const __grid_constant__ CUtensorMap tmap_x,
    const __grid_constant__ CUtensorMap tmap_wgu,
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ inter_out,
    int32_t E, int32_t D, int32_t I) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    constexpr int STAGES = 4;
    constexpr uint32_t A_BYTES = 64u * 64u * 2u;  /* 8192 B */
    constexpr uint32_t B_HALF  = 64u * 64u * 2u;  /* 8192 B */
    constexpr uint32_t STAGE_BYTES = A_BYTES + 4u * B_HALF; /* 40960 B */

    extern __shared__ uint8_t smem_dyn[];
    __shared__ uint64_t full_mbar[STAGES];
    __shared__ uint64_t empty_mbar[STAGES];

    uintptr_t base_ptr = (reinterpret_cast<uintptr_t>(smem_dyn) + 1023u) & ~uintptr_t(1023u);
    uint8_t *ring_base = reinterpret_cast<uint8_t *>(base_ptr);

    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = I >> 7; /* 128 cols/CTA */
    int32_t total_tasks = total_tiles * n_tiles;
    if ((int32_t)blockIdx.x >= total_tasks) return;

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

    int32_t k_steps = D >> 6;
    int32_t grp_sz = (E >= 64 && total_tiles <= E * 4) ? 1 : 16;

    if (wg == 2) {
        amoe_setmaxnreg_dec<40>();
        if (tid == 256) {
            int s = 0; uint32_t p = 0u; uint64_t step = 0;
            for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
                int32_t m_tile, n_tile;
                amoe_sm90_decode_task(task, grp_sz, n_tiles, total_tiles, m_tile, n_tile);
                uint64_t entry = tile_map[m_tile];
                int32_t e = (int32_t)(entry >> 32);
                int32_t p0 = padded_offsets[e] + (int32_t)(entry & 0xFFFFFFFFu) * 64;
                int32_t n0 = n_tile << 7;

                for (int32_t ks = 0; ks < k_steps; ++ks) {
                    if (step >= (uint64_t)STAGES) amoe_mbarrier_wait_parity(&empty_mbar[s], p ^ 1u);
                    uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                    amoe_mbarrier_expect_tx(&full_mbar[s], STAGE_BYTES);
                    amoe_tma_load_2d(stg, &tmap_x, &full_mbar[s], ks << 6, p0);
                    amoe_tma_load_3d(stg + A_BYTES,               &tmap_wgu, &full_mbar[s], ks << 6, n0,     e);
                    amoe_tma_load_3d(stg + A_BYTES + 2u * B_HALF, &tmap_wgu, &full_mbar[s], ks << 6, I + n0, e);
                    ++step;
                    if (++s == STAGES) { s = 0; p ^= 1u; }
                }
            }
        }
    } else {
        amoe_setmaxnreg_inc<232>();
        int32_t local_tid = tid & 127;
        int32_t warp = local_tid >> 5, lane = local_tid & 31;
        int32_t grp = lane >> 2, tg = lane & 3;
        int s = 0, prev_s = 0; uint32_t p = 0u;

        for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
            int32_t m_tile, n_tile;
            amoe_sm90_decode_task(task, grp_sz, n_tiles, total_tiles, m_tile, n_tile);
            uint64_t entry = tile_map[m_tile];
            int32_t e = (int32_t)(entry >> 32);
            int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * 64;
            int32_t cnt = counts[e];
            int32_t p0 = padded_offsets[e] + r0;
            int32_t n0 = (n_tile << 7) + (wg << 6);

            float acc_g[32], acc_u[32];
            #pragma unroll
            for (int i = 0; i < 32; ++i) { acc_g[i] = 0.0f; acc_u[i] = 0.0f; }

            /* Pipelined WGMMA: keep 1 previous WGMMA group in flight while issuing next stage! */
            for (int32_t ks = 0; ks < k_steps; ++ks) {
                amoe_mbarrier_wait_parity(&full_mbar[s], p);

                uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                uint64_t da  = amoe_wgmma_desc_128b(amoe_sm90_u32(stg));
                uint64_t dbg = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES + (size_t)wg * B_HALF));
                uint64_t dbu = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES + (size_t)(2 + wg) * B_HALF));

                amoe_wgmma_fence();
                if (ks == 0) {
                    amoe_wgmma_bf16_m64n64k16<0>(acc_g, da, dbg);
                    amoe_wgmma_bf16_m64n64k16<0>(acc_u, da, dbu);
                } else {
                    amoe_wgmma_bf16_m64n64k16<1>(acc_g, da, dbg);
                    amoe_wgmma_bf16_m64n64k16<1>(acc_u, da, dbu);
                }
                #pragma unroll
                for (int kk = 1; kk < 4; ++kk) {
                    amoe_wgmma_bf16_m64n64k16<1>(acc_g, da + (uint64_t)(kk * 2), dbg + (uint64_t)(kk * 2));
                    amoe_wgmma_bf16_m64n64k16<1>(acc_u, da + (uint64_t)(kk * 2), dbu + (uint64_t)(kk * 2));
                }
                amoe_wgmma_commit();
                if (ks > 0) {
                    amoe_wgmma_wait<1>();
                    if (wg == 0) amoe_bar_sync<2, 128>();
                    else         amoe_bar_sync<3, 128>();
                    if (local_tid == 0) amoe_mbarrier_arrive(&empty_mbar[prev_s]);
                }
                prev_s = s;
                if (++s == STAGES) { s = 0; p ^= 1u; }
            }
            amoe_wgmma_wait<0>();
            if (wg == 0) amoe_bar_sync<2, 128>(); else amoe_bar_sync<3, 128>();
            if (local_tid == 0) amoe_mbarrier_arrive(&empty_mbar[prev_s]);

            int32_t row0 = warp * 16 + grp, row1 = row0 + 8;
            int32_t gr0 = r0 + row0, gr1 = r0 + row1;
            #pragma unroll
            for (int j = 0; j < 8; ++j) {
                int32_t col = n0 + j * 8 + tg * 2;
                uint32_t *dst0 = reinterpret_cast<uint32_t *>(inter_out + (size_t)(p0 + row0) * I + col);
                uint32_t *dst1 = reinterpret_cast<uint32_t *>(inter_out + (size_t)(p0 + row1) * I + col);
                if (gr0 < cnt) {
                    uint32_t v0 = amoe_f32_to_bf16_bits(amoe_swiglu(acc_g[j*4+0], acc_u[j*4+0]));
                    uint32_t v1 = amoe_f32_to_bf16_bits(amoe_swiglu(acc_g[j*4+1], acc_u[j*4+1]));
                    *dst0 = v0 | (v1 << 16);
                }
                if (gr1 < cnt) {
                    uint32_t v2 = amoe_f32_to_bf16_bits(amoe_swiglu(acc_g[j*4+2], acc_u[j*4+2]));
                    uint32_t v3 = amoe_f32_to_bf16_bits(amoe_swiglu(acc_g[j*4+3], acc_u[j*4+3]));
                    *dst1 = v2 | (v3 << 16);
                }
            }
        }
    }
#else
    (void)tmap_x; (void)tmap_wgu; (void)counts; (void)padded_offsets;
    (void)tile_offsets; (void)tile_map; (void)inter_out; (void)E; (void)D; (void)I;
    __trap();
#endif
}

/* Hopper BF16 Prefill Down (TM=64, BK=64, STAGES=4):
 * NUM_CWG=2 (BN=256, 384 th, 165 KB smem) when 256|D; NUM_CWG=1 (BN=128, 256 th) otherwise.
 */
template <int NUM_CWG>
__global__ void __launch_bounds__((NUM_CWG == 2) ? 384 : 256, 1)
amoe_sm90_bf16_down_prefill64_kernel(
    const __grid_constant__ CUtensorMap tmap_inter,
    const __grid_constant__ CUtensorMap tmap_wd,
    const int32_t *__restrict__ counts,
    const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ y_perm,
    int32_t E, int32_t D, int32_t I) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    constexpr int STAGES = 4;
    constexpr int BN_CTA = (NUM_CWG == 2) ? 256 : 128;
    constexpr uint32_t A_BYTES = 64u * 64u * 2u;                   /* 8192 B */
    constexpr uint32_t B_WG_BYTES = 128u * 64u * 2u;               /* 16384 B per WG */
    constexpr uint32_t STAGE_BYTES = A_BYTES + NUM_CWG * B_WG_BYTES;

    extern __shared__ uint8_t smem_dyn[];
    __shared__ uint64_t full_mbar[STAGES];
    __shared__ uint64_t empty_mbar[STAGES];

    uintptr_t base_ptr = (reinterpret_cast<uintptr_t>(smem_dyn) + 1023u) & ~uintptr_t(1023u);
    uint8_t *ring_base = reinterpret_cast<uint8_t *>(base_ptr);

    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = D / BN_CTA;
    int32_t total_tasks = total_tiles * n_tiles;
    if ((int32_t)blockIdx.x >= total_tasks) return;

    int32_t tid = (int32_t)threadIdx.x;
    int32_t wg = tid >> 7;
    if (tid == 0) {
        #pragma unroll
        for (int s = 0; s < STAGES; ++s) {
            amoe_mbarrier_init(&full_mbar[s], 1u);
            amoe_mbarrier_init(&empty_mbar[s], (uint32_t)NUM_CWG);
        }
        amoe_fence_mbarrier_init();
    }
    __syncthreads();

    int32_t k_steps = I >> 6;
    int32_t grp_sz = (E >= 64 && total_tiles <= E * 4) ? 1 : 16;

    if (wg == NUM_CWG) {
        amoe_setmaxnreg_dec<40>();
        if (tid == NUM_CWG * 128) {
            int s = 0; uint32_t p = 0u; uint64_t step = 0;
            for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
                int32_t m_tile, n_tile;
                amoe_sm90_decode_task(task, grp_sz, n_tiles, total_tiles, m_tile, n_tile);
                uint64_t entry = tile_map[m_tile];
                int32_t e = (int32_t)(entry >> 32);
                int32_t p0 = padded_offsets[e] + (int32_t)(entry & 0xFFFFFFFFu) * 64;
                int32_t n0 = n_tile * BN_CTA;

                for (int32_t ks = 0; ks < k_steps; ++ks) {
                    if (step >= (uint64_t)STAGES) amoe_mbarrier_wait_parity(&empty_mbar[s], p ^ 1u);
                    uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                    amoe_mbarrier_expect_tx(&full_mbar[s], STAGE_BYTES);
                    amoe_tma_load_2d(stg, &tmap_inter, &full_mbar[s], ks << 6, p0);
                    amoe_tma_load_3d(stg + A_BYTES, &tmap_wd, &full_mbar[s], ks << 6, n0, e);
                    if constexpr (NUM_CWG == 2)
                        amoe_tma_load_3d(stg + A_BYTES + B_WG_BYTES, &tmap_wd, &full_mbar[s], ks << 6, n0 + 128, e);
                    ++step;
                    if (++s == STAGES) { s = 0; p ^= 1u; }
                }
            }
        }
    } else {
        amoe_setmaxnreg_inc<232>();
        int32_t local_tid = tid & 127;
        int32_t warp = local_tid >> 5, lane = local_tid & 31;
        int32_t grp = lane >> 2, tg = lane & 3;
        int s = 0, prev_s = 0; uint32_t p = 0u;

        for (int32_t task = (int32_t)blockIdx.x; task < total_tasks; task += (int32_t)gridDim.x) {
            int32_t m_tile, n_tile;
            amoe_sm90_decode_task(task, grp_sz, n_tiles, total_tiles, m_tile, n_tile);
            uint64_t entry = tile_map[m_tile];
            int32_t e = (int32_t)(entry >> 32);
            int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * 64;
            int32_t cnt = counts[e], o_e = offsets[e];
            int32_t n0 = n_tile * BN_CTA + wg * 128;

            float acc[64];
            #pragma unroll
            for (int i = 0; i < 64; ++i) acc[i] = 0.0f;

            for (int32_t ks = 0; ks < k_steps; ++ks) {
                amoe_mbarrier_wait_parity(&full_mbar[s], p);

                uint8_t *stg = ring_base + (size_t)s * STAGE_BYTES;
                uint64_t da = amoe_wgmma_desc_128b(amoe_sm90_u32(stg));
                uint64_t db = amoe_wgmma_desc_128b(amoe_sm90_u32(stg + A_BYTES + (size_t)wg * B_WG_BYTES));

                amoe_wgmma_fence();
                if (ks == 0) amoe_wgmma_bf16_m64n128k16<0>(acc, da, db);
                else         amoe_wgmma_bf16_m64n128k16<1>(acc, da, db);
                #pragma unroll
                for (int kk = 1; kk < 4; ++kk) {
                    amoe_wgmma_bf16_m64n128k16<1>(acc, da + (uint64_t)(kk * 2), db + (uint64_t)(kk * 2));
                }
                amoe_wgmma_commit();
                if (ks > 0) {
                    amoe_wgmma_wait<1>();
                    if (wg == 0) amoe_bar_sync<2, 128>(); else amoe_bar_sync<3, 128>();
                    if (local_tid == 0) amoe_mbarrier_arrive(&empty_mbar[prev_s]);
                }
                prev_s = s;
                if (++s == STAGES) { s = 0; p ^= 1u; }
            }
            amoe_wgmma_wait<0>();
            if (wg == 0) amoe_bar_sync<2, 128>(); else amoe_bar_sync<3, 128>();
            if (local_tid == 0) amoe_mbarrier_arrive(&empty_mbar[prev_s]);

            int32_t row0 = warp * 16 + grp, row1 = row0 + 8;
            int32_t gr0 = r0 + row0, gr1 = r0 + row1;
            #pragma unroll
            for (int j = 0; j < 16; ++j) {
                int32_t col = n0 + j * 8 + tg * 2;
                if (gr0 < cnt) {
                    uint32_t v0 = amoe_f32_to_bf16_bits(acc[j*4+0]), v1 = amoe_f32_to_bf16_bits(acc[j*4+1]);
                    *reinterpret_cast<uint32_t *>(y_perm + (size_t)(o_e + gr0) * D + col) = v0 | (v1 << 16);
                }
                if (gr1 < cnt) {
                    uint32_t v2 = amoe_f32_to_bf16_bits(acc[j*4+2]), v3 = amoe_f32_to_bf16_bits(acc[j*4+3]);
                    *reinterpret_cast<uint32_t *>(y_perm + (size_t)(o_e + gr1) * D + col) = v2 | (v3 << 16);
                }
            }
        }
    }
#else
    (void)tmap_inter; (void)tmap_wd; (void)counts; (void)offsets; (void)padded_offsets;
    (void)tile_offsets; (void)tile_map; (void)y_perm; (void)E; (void)D; (void)I;
    __trap();
#endif
}

#endif /* AMOE_GEMM_SM90_BF16_CUH */
