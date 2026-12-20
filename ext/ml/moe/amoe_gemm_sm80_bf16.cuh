/* AlienMoE -- Ampere (sm_80) BF16 TM=16 Grouped-GEMM Tensor Core kernels
 * (3-stage single-barrier BK=64 cp.async.cg + 8-way XOR swizzle + ldmatrix.x4
 *  + mma.sync.aligned.m16n8k16) covering Decode (B <= 32, direct gather + Split-K)
 * and sparse Prefill (TM=16).
 */
#ifndef AMOE_GEMM_SM80_BF16_CUH
#define AMOE_GEMM_SM80_BF16_CUH

#include "amoe_sm80_ptx.cuh"

/* BF16 Fused Gate+Up+SwiGLU Grouped-GEMM (TM=16, 4 warps = 128 th, BN=64, BK=64, 3-stage):
 * Dynamic smem = 3 * (16 + 64 + 64) * 64 * 2 = 55,296 B -> 2 CTAs/SM on A100 (+1KB/CTA reserve), 4 on H100.
 * Each warp owns 16 output cols (ldmatrix.x4 on sA, sBg, sBu); L2::256B prefetch on weights.
 */
template <int TM, int DECODE_GATHER>
__global__ void __launch_bounds__(128, 3) /* reg cap supports 4 CTAs/SM on H100; 2 CTAs/SM on A100 */
amoe_sm80_bf16_gate_up_kernel(
    const uint16_t *__restrict__ x_src, const uint16_t *__restrict__ w_gu,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map, const int32_t *__restrict__ inv_padded_tok,
    uint16_t *__restrict__ inter_out, float *__restrict__ split_k_scratch,
    int32_t E, int32_t D, int32_t I, int32_t split_k, int32_t M_slots) {

    constexpr int BN      = 64;
    constexpr int BK      = 64;
    constexpr int STAGES  = 3;

    extern __shared__ uint16_t smem_raw[];
    uint16_t (*sA)[TM][BK]  = reinterpret_cast<uint16_t (*)[TM][BK]>(smem_raw);
    uint16_t (*sBg)[BN][BK] = reinterpret_cast<uint16_t (*)[BN][BK]>(smem_raw + STAGES * TM * BK);
    uint16_t (*sBu)[BN][BK] = reinterpret_cast<uint16_t (*)[BN][BK]>(smem_raw + STAGES * (TM + BN) * BK);

    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = I / BN;
    int32_t total_tasks = total_tiles * n_tiles * split_k;
    int32_t num_g = D >> 7;

    int32_t task = (int32_t)blockIdx.x;
    if (task >= total_tasks) return;
    {
        int32_t k_slice = task % split_k;
        int32_t rem = task / split_k;
        int32_t m_tile, n_tile;
        if (total_tiles >= 2 * E) { m_tile = rem % total_tiles; n_tile = rem / total_tiles; }
        else                      { n_tile = rem % n_tiles;     m_tile = rem / n_tiles; }

        uint64_t entry = tile_map[m_tile];
        int32_t e = (int32_t)(entry >> 32);
        int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * TM;
        int32_t cnt = counts[e];
        int32_t p0 = padded_offsets[e] + r0;
        int32_t n0 = n_tile * BN;

        int32_t g0 = (k_slice * num_g) / split_k;
        int32_t g1 = ((k_slice + 1) * num_g) / split_k;
        int32_t k_start = g0 << 7;
        int32_t k_steps = (g1 - g0) << 1; /* BK=64 -> 2 steps per 128-group */

        const uint16_t *wg_e = w_gu + ((size_t)e * (2 * I) + n0) * D;
        const uint16_t *wu_e = w_gu + ((size_t)e * (2 * I) + I + n0) * D;

        float ag[2][4] = {{0.0f, 0.0f, 0.0f, 0.0f}, {0.0f, 0.0f, 0.0f, 0.0f}};
        float au[2][4] = {{0.0f, 0.0f, 0.0f, 0.0f}, {0.0f, 0.0f, 0.0f, 0.0f}};

        int a_row = tid >> 3, a_c8 = tid & 7;
        int a_sw = amoe_swz8(a_row, a_c8);
        int32_t a_tok = 0;
        if constexpr (DECODE_GATHER) {
            a_tok = (r0 + a_row < cnt) ? inv_padded_tok[p0 + a_row] : -1;
        }

        auto load_stage = [&](int st, int k_off) {
            int32_t k_base = k_start + (k_off << 6);
            uint16_t *dstA = &sA[st][a_row][a_sw];
            if constexpr (DECODE_GATHER) {
                const uint16_t *src = x_src + (size_t)((a_tok >= 0) ? a_tok : 0) * D + k_base + (a_c8 << 3);
                amoe_cp_async_16_ca_zfill(dstA, src, (a_tok >= 0) ? 16 : 0);
            } else {
                amoe_cp_async_16_ca(dstA, x_src + (size_t)(p0 + a_row) * D + k_base + (a_c8 << 3));
            }
            #pragma unroll
            for (int it = 0; it < 4; ++it) {
                int idx = tid + it * 128;
                int row = idx >> 3, c8 = idx & 7;
                int sw = amoe_swz8(row, c8);
                amoe_cp_async_16_l2_256(&sBg[st][row][sw], wg_e + (size_t)row * D + k_base + (c8 << 3));
                amoe_cp_async_16_l2_256(&sBu[st][row][sw], wu_e + (size_t)row * D + k_base + (c8 << 3));
            }
            amoe_cp_async_commit();
        };

        int prime = (k_steps < (STAGES - 1)) ? k_steps : (STAGES - 1);
        for (int s = 0; s < prime; ++s) load_stage(s, s);

        int ar = lane & 15;
        int br = warp * 16 + ((lane >> 4) << 3) + (lane & 7);

        for (int ks = 0; ks < k_steps; ++ks) {
            int cur = ks % STAGES;
            int nxt = ks + prime;
            if (ks + 1 < k_steps) amoe_cp_async_wait<1>();
            else                  amoe_cp_async_wait<0>();
            __syncthreads();
            if (nxt < k_steps) load_stage(nxt % STAGES, nxt);

            #pragma unroll
            for (int kk = 0; kk < 4; ++kk) {
                uint32_t a0, a1, a2, a3, bg0, bg1, bg2, bg3, bu0, bu1, bu2, bu3;
                amoe_ldmatrix_x4(a0, a1, a2, a3, &sA[cur][ar][amoe_swz8(ar, (kk << 1) + (lane >> 4))]);
                int bc8 = (kk << 1) + ((lane >> 3) & 1);
                amoe_ldmatrix_x4(bg0, bg1, bg2, bg3, &sBg[cur][br][amoe_swz8(br, bc8)]);
                amoe_ldmatrix_x4(bu0, bu1, bu2, bu3, &sBu[cur][br][amoe_swz8(br, bc8)]);
                amoe_mma_bf16_16x8x16(ag[0][0], ag[0][1], ag[0][2], ag[0][3], a0, a1, a2, a3, bg0, bg1);
                amoe_mma_bf16_16x8x16(ag[1][0], ag[1][1], ag[1][2], ag[1][3], a0, a1, a2, a3, bg2, bg3);
                amoe_mma_bf16_16x8x16(au[0][0], au[0][1], au[0][2], au[0][3], a0, a1, a2, a3, bu0, bu1);
                amoe_mma_bf16_16x8x16(au[1][0], au[1][1], au[1][2], au[1][3], a0, a1, a2, a3, bu2, bu3);
            }
        }

        int32_t grp = lane >> 2, tg = lane & 3, o_e = offsets[e];
        int32_t rows[2] = {grp, grp + 8};
        #pragma unroll
        for (int ni = 0; ni < 2; ++ni) {
            int32_t col0 = n0 + warp * 16 + ni * 8 + tg * 2;
            #pragma unroll
            for (int ri = 0; ri < 2; ++ri) {
                int32_t lr = rows[ri], gr = r0 + lr;
                if (gr < cnt) {
                    float g0v = ag[ni][ri * 2], g1v = ag[ni][ri * 2 + 1];
                    float u0v = au[ni][ri * 2], u1v = au[ni][ri * 2 + 1];
                    if (split_k == 1) {
                        uint32_t b0 = amoe_f32_to_bf16_bits(amoe_swiglu(g0v, u0v));
                        uint32_t b1 = amoe_f32_to_bf16_bits(amoe_swiglu(g1v, u1v));
                        *reinterpret_cast<uint32_t *>(inter_out + (size_t)(p0 + lr) * I + col0) = b0 | (b1 << 16);
                    } else {
                        size_t slot = (size_t)(o_e + gr);
                        float *sk_row = split_k_scratch + (((size_t)k_slice * (size_t)M_slots + slot) * (size_t)(2 * I));
                        sk_row[col0] = g0v; sk_row[col0 + 1] = g1v;
                        sk_row[I + col0] = u0v; sk_row[I + col0 + 1] = u1v;
                    }
                } else if (!DECODE_GATHER && split_k == 1) {
                    *reinterpret_cast<uint32_t *>(inter_out + (size_t)(p0 + lr) * I + col0) = 0u;
                }
            }
        }
    }
}

/* BF16 Down Grouped-GEMM (TM=16, 4 warps = 128 th, BN=64, BK=64, 3-stage):
 * Dynamic smem = 3 * (16 + 64) * 64 * 2 = 30,720 B -> 5 CTAs/SM on A100, 7 CTAs/SM on H100.
 * 2x finer N-tiling (D/64) eliminates small-batch wave quantization tails; L2::256B weight prefetch.
 */
template <int TM, int DECODE_PRED>
__global__ void __launch_bounds__(128, 5)
amoe_sm80_bf16_down_kernel(
    const uint16_t *__restrict__ inter_in, const uint16_t *__restrict__ w_down,
    const int32_t *__restrict__ counts, const int32_t *__restrict__ offsets,
    const int32_t *__restrict__ padded_offsets, const int32_t *__restrict__ tile_offsets,
    const uint64_t *__restrict__ tile_map, uint16_t *__restrict__ y_perm,
    float *__restrict__ split_k_scratch,
    int32_t E, int32_t D, int32_t I, int32_t split_k, int32_t M_slots) {

    constexpr int BN      = 64;
    constexpr int BK      = 64;
    constexpr int STAGES  = 3;

    extern __shared__ uint16_t smem_raw[];
    uint16_t (*sA)[TM][BK] = reinterpret_cast<uint16_t (*)[TM][BK]>(smem_raw);
    uint16_t (*sB)[BN][BK] = reinterpret_cast<uint16_t (*)[BN][BK]>(smem_raw + STAGES * TM * BK);

    int32_t tid = (int32_t)threadIdx.x;
    int32_t warp = tid >> 5, lane = tid & 31;
    int32_t total_tiles = tile_offsets[E];
    int32_t n_tiles = D / BN;
    int32_t total_tasks = total_tiles * n_tiles * split_k;
    int32_t num_g = I >> 7;

    int32_t task = (int32_t)blockIdx.x;
    if (task >= total_tasks) return;
    {
        int32_t k_slice = task % split_k;
        int32_t rem = task / split_k;
        int32_t m_tile, n_tile;
        if (total_tiles >= 2 * E) { m_tile = rem % total_tiles; n_tile = rem / total_tiles; }
        else                      { n_tile = rem % n_tiles;     m_tile = rem / n_tiles; }

        uint64_t entry = tile_map[m_tile];
        int32_t e = (int32_t)(entry >> 32);
        int32_t r0 = (int32_t)(entry & 0xFFFFFFFFu) * TM;
        int32_t cnt = counts[e];
        int32_t p0 = padded_offsets[e] + r0;
        int32_t n0 = n_tile * BN;

        int32_t g0 = (k_slice * num_g) / split_k;
        int32_t g1 = ((k_slice + 1) * num_g) / split_k;
        int32_t k_start = g0 << 7;
        int32_t k_steps = (g1 - g0) << 1;

        const uint16_t *wd_e = w_down + ((size_t)e * D + n0) * I;
        float acc[2][4] = {{0.0f, 0.0f, 0.0f, 0.0f}, {0.0f, 0.0f, 0.0f, 0.0f}};

        int a_row = tid >> 3, a_c8 = tid & 7;
        int a_sw = amoe_swz8(a_row, a_c8);
        int a_valid = (!DECODE_PRED || (r0 + a_row < cnt));

        auto load_stage = [&](int st, int k_off) {
            int32_t k_base = k_start + (k_off << 6);
            amoe_cp_async_16_ca_zfill(&sA[st][a_row][a_sw],
                inter_in + (size_t)(p0 + a_row) * I + k_base + (a_c8 << 3), a_valid ? 16 : 0);
            #pragma unroll
            for (int it = 0; it < 4; ++it) {
                int idx = tid + it * 128;
                int row = idx >> 3, c8 = idx & 7;
                amoe_cp_async_16_l2_256(&sB[st][row][amoe_swz8(row, c8)], wd_e + (size_t)row * I + k_base + (c8 << 3));
            }
            amoe_cp_async_commit();
        };

        int prime = (k_steps < (STAGES - 1)) ? k_steps : (STAGES - 1);
        for (int s = 0; s < prime; ++s) load_stage(s, s);

        int ar = lane & 15;
        int br = warp * 16 + ((lane >> 4) << 3) + (lane & 7);

        for (int ks = 0; ks < k_steps; ++ks) {
            int cur = ks % STAGES;
            int nxt = ks + prime;
            if (ks + 1 < k_steps) amoe_cp_async_wait<1>();
            else                  amoe_cp_async_wait<0>();
            __syncthreads();
            if (nxt < k_steps) load_stage(nxt % STAGES, nxt);

            #pragma unroll
            for (int kk = 0; kk < 4; ++kk) {
                uint32_t a0, a1, a2, a3, b0, b1, b2, b3;
                amoe_ldmatrix_x4(a0, a1, a2, a3, &sA[cur][ar][amoe_swz8(ar, (kk << 1) + (lane >> 4))]);
                int bc8 = (kk << 1) + ((lane >> 3) & 1);
                amoe_ldmatrix_x4(b0, b1, b2, b3, &sB[cur][br][amoe_swz8(br, bc8)]);
                amoe_mma_bf16_16x8x16(acc[0][0], acc[0][1], acc[0][2], acc[0][3], a0, a1, a2, a3, b0, b1);
                amoe_mma_bf16_16x8x16(acc[1][0], acc[1][1], acc[1][2], acc[1][3], a0, a1, a2, a3, b2, b3);
            }
        }

        int32_t grp = lane >> 2, tg = lane & 3, o_e = offsets[e];
        int32_t rows[2] = {grp, grp + 8};
        #pragma unroll
        for (int ni = 0; ni < 2; ++ni) {
            int32_t col0 = n0 + warp * 16 + ni * 8 + tg * 2;
            #pragma unroll
            for (int ri = 0; ri < 2; ++ri) {
                int32_t gr = r0 + rows[ri];
                if (gr < cnt) {
                    size_t slot = (size_t)(o_e + gr);
                    float v0 = acc[ni][ri * 2], v1 = acc[ni][ri * 2 + 1];
                    if (split_k == 1) {
                        uint32_t b0 = amoe_f32_to_bf16_bits(v0);
                        uint32_t b1 = amoe_f32_to_bf16_bits(v1);
                        *reinterpret_cast<uint32_t *>(y_perm + slot * D + col0) = b0 | (b1 << 16);
                    } else {
                        float *sk = split_k_scratch + (((size_t)k_slice * (size_t)M_slots + slot) * (size_t)D);
                        sk[col0] = v0; sk[col0 + 1] = v1;
                    }
                }
            }
        }
    }
}

#endif /* AMOE_GEMM_SM80_BF16_CUH */
