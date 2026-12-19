/* AlienMoE -- Ampere (sm_80) High-Throughput Prefill BF16 Tensor Core kernels
 * (TM=64, BK=64, 128B 3-bit XOR bank-conflict-free swizzle, 3-stage cp.async.cg,
 * 1 __syncthreads() per K=64 step, double-buffered register fragments).
 */
#ifndef AMOE_GEMM_SM80_BF16_PREFILL_CUH
#define AMOE_GEMM_SM80_BF16_PREFILL_CUH

#include "amoe_sm80_ptx.cuh"

/* Prefill BF16 Down: TM=64, BN=128, BK=64, STAGES=3 (72 KB smem -> 2 CTAs/SM), 8 warps (256 th). */
__global__ void __launch_bounds__(256, 2)
amoe_sm80_bf16_down_prefill64_kernel(
    const uint16_t *__restrict__ inter_in, const uint16_t *__restrict__ w_down,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map, uint16_t *__restrict__ y_perm,
    int32_t E, int32_t D, int32_t I) {

    constexpr int STAGES = 3;
    extern __shared__ uint16_t smem[];
    uint16_t (*sA)[64][64]  = reinterpret_cast<uint16_t (*)[64][64]>(smem);
    uint16_t (*sB)[128][64] = reinterpret_cast<uint16_t (*)[128][64]>(smem + STAGES * 64 * 64);

    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t wm = warp >> 2, wn = warp & 3;
    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = D >> 7;
    int32_t total_tasks = total_tiles * n_tiles;
    int32_t k_steps = I >> 6;

    constexpr int GROUP_M = 4;
    int32_t task = (int32_t)blockIdx.x;
    if (task >= total_tasks) return;
    {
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
        int32_t n0 = n_tile << 7;
        const uint16_t *a_base = inter_in + (size_t)p0 * I;
        const uint16_t *b_base = w_down + ((size_t)e * D + n0) * I;

        float acc[2][4][4];
        #pragma unroll
        for (int mi = 0; mi < 2; ++mi)
            #pragma unroll
            for (int ni = 0; ni < 4; ++ni)
                #pragma unroll
                for (int q = 0; q < 4; ++q) acc[mi][ni][q] = 0.0f;

        auto load_stage = [&](int st, int ks) {
            int32_t k0 = ks << 6;
            /* A: 64 * 8 = 512 chunks of 16B -> 2 iters/thread across 256 threads (HW cp.async zero-fill). */
            #pragma unroll
            for (int it = 0; it < 2; ++it) {
                int idx = tid + it * 256;
                int row = idx >> 3, c8 = idx & 7;
                uint32_t dst_a = (uint32_t)__cvta_generic_to_shared(&sA[st][row][amoe_swz8(row, c8)]);
                int src_sz = (r0 + row < cnt) ? 16 : 0;
                asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;\n"
                             :: "r"(dst_a), "l"(a_base + (size_t)row * I + k0 + (c8 << 3)), "r"(src_sz));
            }
            /* B: 128 * 8 = 1024 chunks of 16B -> 4 iters/thread across 256 threads. */
            #pragma unroll
            for (int it = 0; it < 4; ++it) {
                int idx = tid + it * 256;
                int row = idx >> 3, c8 = idx & 7;
                amoe_cp_async_16(&sB[st][row][amoe_swz8(row, c8)], b_base + (size_t)row * I + k0 + (c8 << 3));
            }
            amoe_cp_async_commit();
        };

        int prime = (k_steps < 2) ? k_steps : 2;
        for (int s = 0; s < prime; ++s) load_stage(s, s);

        for (int ks = 0; ks < k_steps; ++ks) {
            int cur = ks % STAGES;
            if (ks + 1 < k_steps) amoe_cp_async_wait<1>();
            else amoe_cp_async_wait<0>();
            __syncthreads();
            if (ks + prime < k_steps) load_stage((ks + prime) % STAGES, ks + prime);

            uint32_t a0[2][4], b0[2][4];
            auto ld_k = [&](int kk, uint32_t ar[2][4], uint32_t br[2][4]) {
                #pragma unroll
                for (int mi = 0; mi < 2; ++mi) {
                    int r = wm * 32 + mi * 16 + (lane & 15);
                    amoe_ldmatrix_x4(ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3],
                                     &sA[cur][r][amoe_swz8(r, (kk << 1) + (lane >> 4))]);
                }
                #pragma unroll
                for (int np = 0; np < 2; ++np) {
                    int r = wn * 32 + np * 16 + ((lane >> 4) << 3) + (lane & 7);
                    amoe_ldmatrix_x4(br[np][0], br[np][1], br[np][2], br[np][3],
                                     &sB[cur][r][amoe_swz8(r, (kk << 1) + ((lane >> 3) & 1))]);
                }
            };

            ld_k(0, a0, b0);
            #pragma unroll
            for (int kk = 0; kk < 4; ++kk) {
                uint32_t a1[2][4], b1[2][4];
                if (kk < 3) ld_k(kk + 1, a1, b1);
                #pragma unroll
                for (int np = 0; np < 2; ++np) {
                    #pragma unroll
                    for (int mi = 0; mi < 2; ++mi) {
                        amoe_mma_bf16_16x8x16(acc[mi][np*2][0], acc[mi][np*2][1], acc[mi][np*2][2], acc[mi][np*2][3], a0[mi][0], a0[mi][1], a0[mi][2], a0[mi][3], b0[np][0], b0[np][1]);
                        amoe_mma_bf16_16x8x16(acc[mi][np*2+1][0], acc[mi][np*2+1][1], acc[mi][np*2+1][2], acc[mi][np*2+1][3], a0[mi][0], a0[mi][1], a0[mi][2], a0[mi][3], b0[np][2], b0[np][3]);
                    }
                }
                if (kk < 3) {
                    #pragma unroll
                    for (int i = 0; i < 2; ++i)
                        #pragma unroll
                        for (int j = 0; j < 4; ++j) { a0[i][j] = a1[i][j]; b0[i][j] = b1[i][j]; }
                }
            }
        }
        __syncthreads();

        int32_t grp = lane >> 2, tg = lane & 3, o_e = offsets[e];
        #pragma unroll
        for (int mi = 0; mi < 2; ++mi) {
            int32_t rows[2] = {wm * 32 + mi * 16 + grp, wm * 32 + mi * 16 + grp + 8};
            #pragma unroll
            for (int ni = 0; ni < 4; ++ni) {
                int32_t col0 = n0 + wn * 32 + ni * 8 + tg * 2;
                for (int ri = 0; ri < 2; ++ri) {
                    int32_t gr = r0 + rows[ri];
                    if (gr < cnt) {
                        uint16_t *dst = y_perm + (size_t)(o_e + gr) * D + col0;
                        uint32_t b0 = amoe_f32_to_bf16_bits(acc[mi][ni][ri*2]);
                        uint32_t b1 = amoe_f32_to_bf16_bits(acc[mi][ni][ri*2+1]);
                        *reinterpret_cast<uint32_t *>(dst) = b0 | (b1 << 16);
                    }
                }
            }
        }
    }
}

/* Prefill BF16 Fused Gate+Up+SwiGLU: TM=64, BN=64, BK=64, STAGES=3 (72 KB smem -> 2 CTAs/SM),
 * 8 warps (256 th -> 2x4 warp layout, 32x16 Gate + 32x16 Up per warp -> 16 warps/SM, zero spills).
 */
__global__ void __launch_bounds__(256, 2)
amoe_sm80_bf16_gate_up_prefill64_kernel(
    const uint16_t *__restrict__ x_perm, const uint16_t *__restrict__ w_gu,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ padded_offsets,
    const int32_t *__restrict__ tile_offsets, const uint64_t *__restrict__ tile_map,
    uint16_t *__restrict__ inter_out, int32_t E, int32_t D, int32_t I) {

    constexpr int STAGES = 3;
    extern __shared__ uint16_t smem[];
    uint16_t (*sA)[64][64]  = reinterpret_cast<uint16_t (*)[64][64]>(smem);
    uint16_t (*sBg)[64][64] = reinterpret_cast<uint16_t (*)[64][64]>(smem + STAGES * 64 * 64);
    uint16_t (*sBu)[64][64] = reinterpret_cast<uint16_t (*)[64][64]>(smem + STAGES * 128 * 64);

    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t wm = warp >> 2, wn = warp & 3;
    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = I >> 6;
    int32_t total_tasks = total_tiles * n_tiles;
    int32_t k_steps = D >> 6;

    constexpr int GROUP_M = 4;
    int32_t task = (int32_t)blockIdx.x;
    if (task >= total_tasks) return;
    {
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
        int32_t n0 = n_tile << 6;
        const uint16_t *a_base  = x_perm + (size_t)p0 * D;
        const uint16_t *wg_base = w_gu + ((size_t)e * (2 * I) + n0) * D;
        const uint16_t *wu_base = w_gu + ((size_t)e * (2 * I) + I + n0) * D;

        float acc_g[2][2][4], acc_u[2][2][4];
        #pragma unroll
        for (int mi = 0; mi < 2; ++mi)
            #pragma unroll
            for (int ni = 0; ni < 2; ++ni)
                #pragma unroll
                for (int q = 0; q < 4; ++q) { acc_g[mi][ni][q] = 0.0f; acc_u[mi][ni][q] = 0.0f; }

        auto load_stage = [&](int st, int ks) {
            int32_t k0 = ks << 6;
            #pragma unroll
            for (int it = 0; it < 2; ++it) {
                int idx = tid + it * 256;
                int row = idx >> 3, c8 = idx & 7;
                int sw = amoe_swz8(row, c8);
                uint32_t dst_a = (uint32_t)__cvta_generic_to_shared(&sA[st][row][sw]);
                int src_sz = (r0 + row < cnt) ? 16 : 0;
                asm volatile("cp.async.cg.shared.global [%0], [%1], 16, %2;\n"
                             :: "r"(dst_a), "l"(a_base + (size_t)row * D + k0 + (c8 << 3)), "r"(src_sz));
                amoe_cp_async_16(&sBg[st][row][sw], wg_base + (size_t)row * D + k0 + (c8 << 3));
                amoe_cp_async_16(&sBu[st][row][sw], wu_base + (size_t)row * D + k0 + (c8 << 3));
            }
            amoe_cp_async_commit();
        };

        int prime = (k_steps < 2) ? k_steps : 2;
        for (int s = 0; s < prime; ++s) load_stage(s, s);

        for (int ks = 0; ks < k_steps; ++ks) {
            int cur = ks % STAGES;
            if (ks + 1 < k_steps) amoe_cp_async_wait<1>();
            else amoe_cp_async_wait<0>();
            __syncthreads();
            if (ks + prime < k_steps) load_stage((ks + prime) % STAGES, ks + prime);

            uint32_t ar[2][4], bg[4], bu[4];
            auto ld_ab = [&](int kk, uint32_t a[2][4], uint32_t g[4], uint32_t u[4]) {
                #pragma unroll
                for (int mi = 0; mi < 2; ++mi) {
                    int r = wm * 32 + mi * 16 + (lane & 15);
                    amoe_ldmatrix_x4(a[mi][0], a[mi][1], a[mi][2], a[mi][3],
                                     &sA[cur][r][amoe_swz8(r, (kk << 1) + (lane >> 4))]);
                }
                int r = wn * 16 + ((lane >> 4) << 3) + (lane & 7);
                int sw = amoe_swz8(r, (kk << 1) + ((lane >> 3) & 1));
                amoe_ldmatrix_x4(g[0], g[1], g[2], g[3], &sBg[cur][r][sw]);
                amoe_ldmatrix_x4(u[0], u[1], u[2], u[3], &sBu[cur][r][sw]);
            };
            ld_ab(0, ar, bg, bu);
            #pragma unroll
            for (int kk = 0; kk < 4; ++kk) {
                uint32_t ar1[2][4], bg1[4], bu1[4];
                if (kk < 3) ld_ab(kk + 1, ar1, bg1, bu1);
                #pragma unroll
                for (int mi = 0; mi < 2; ++mi) {
                    amoe_mma_bf16_16x8x16(acc_g[mi][0][0], acc_g[mi][0][1], acc_g[mi][0][2], acc_g[mi][0][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bg[0], bg[1]);
                    amoe_mma_bf16_16x8x16(acc_g[mi][1][0], acc_g[mi][1][1], acc_g[mi][1][2], acc_g[mi][1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bg[2], bg[3]);
                    amoe_mma_bf16_16x8x16(acc_u[mi][0][0], acc_u[mi][0][1], acc_u[mi][0][2], acc_u[mi][0][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bu[0], bu[1]);
                    amoe_mma_bf16_16x8x16(acc_u[mi][1][0], acc_u[mi][1][1], acc_u[mi][1][2], acc_u[mi][1][3], ar[mi][0], ar[mi][1], ar[mi][2], ar[mi][3], bu[2], bu[3]);
                }
                if (kk < 3) {
                    #pragma unroll
                    for (int j = 0; j < 4; ++j) {
                        ar[0][j] = ar1[0][j]; ar[1][j] = ar1[1][j];
                        bg[j] = bg1[j]; bu[j] = bu1[j];
                    }
                }
            }
        }
        __syncthreads();

        int32_t grp = lane >> 2, tg = lane & 3;
        #pragma unroll
        for (int mi = 0; mi < 2; ++mi) {
            int32_t rows[2] = {wm * 32 + mi * 16 + grp, wm * 32 + mi * 16 + grp + 8};
            #pragma unroll
            for (int ni = 0; ni < 2; ++ni) {
                int32_t col0 = n0 + wn * 16 + ni * 8 + tg * 2;
                for (int ri = 0; ri < 2; ++ri) {
                    int32_t lr = rows[ri], gr = r0 + lr;
                    uint16_t *dst = inter_out + (size_t)(p0 + lr) * I + col0;
                    uint32_t pack = 0u;
                    if (gr < cnt) {
                        uint32_t b0 = amoe_f32_to_bf16_bits(amoe_swiglu(acc_g[mi][ni][ri*2], acc_u[mi][ni][ri*2]));
                        uint32_t b1 = amoe_f32_to_bf16_bits(amoe_swiglu(acc_g[mi][ni][ri*2+1], acc_u[mi][ni][ri*2+1]));
                        pack = b0 | (b1 << 16);
                    }
                    *reinterpret_cast<uint32_t *>(dst) = pack;
                }
            }
        }
    }
}

#endif /* AMOE_GEMM_SM80_BF16_PREFILL_CUH */
