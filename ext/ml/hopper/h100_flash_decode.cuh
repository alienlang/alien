/* Alien-ML Hopper sm_90a Flash-Decode (m41): 2-Warp Direct-LDG.128 + Swizzled ldmatrix.x4.trans + TC m16n8k16 (<= 350 lines).
 * Hopper sm_90a optimizations & numerical guarantees:
 *   - 2-warp CTA (64 threads, cooperative D-split 64+64, 6 KB SMEM -> high occupancy across 132 H100 SMs).
 *   - Zero K SMEM: direct 128-bit coalesced LDG.128 K loads -> permuted mma.m16n8k16 straight from registers.
 *   - Unscaled native Q*K^T Tensor Core MMA on the hot path (0-ULP Q preservation) + exact FP64 dot fallback on any nonfinite/extreme-scale tile.
 *   - FP16 P scaled by 32768.0f keeps exp(-20) normal in FP16; BF16 preserves full 8-bit FP32 exponent.
 *   - Online-normalized running mean o_acc prevents unnormalized large-V overflow; separate (m, l) avoids LSE cancellation.
 *   - Out-of-range physical page IDs (<0 or >=num_pages) masked to -INFINITY (zero phantom tokens).
 */
#ifndef ALIEN_ML_H100_FLASH_DECODE_CUH
#define ALIEN_ML_H100_FLASH_DECODE_CUH

#include "h100_flash_decode_reduce.cuh"

__device__ __forceinline__ void h100_ldmatrix_x4_trans(
    uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *smem_ptr) {
#if !defined(ALIEN_H100_MOCK_CUDA_RUNTIME_H)
    uint32_t saddr = (uint32_t)__cvta_generic_to_shared(smem_ptr);
    asm volatile("ldmatrix.sync.aligned.x4.trans.m8n8.shared.b16 {%0,%1,%2,%3}, [%4];\n"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(saddr) : "memory");
#else
    h100_host_emu_ldmatrix_x4_trans(r0, r1, r2, r3, smem_ptr);
#endif
}

template <bool IS_FP16, bool IS_PAGED>
__global__ void __launch_bounds__(64, 8)
k_h100_flash_decode_tc2w_splitk(
    const uint16_t *__restrict__ Q,
    const uint16_t *__restrict__ K,
    const uint16_t *__restrict__ V,
    const int32_t *__restrict__ block_table,
    float *__restrict__ part_o,
    float *__restrict__ part_lse,
    int B, int Hq, int Hkv, int Tkv, int S, int page_size, int max_pages, int num_pages, float scale) {

    constexpr int D = 128;
    constexpr int TILE_N = 16;

    int s_id = blockIdx.x;
    int hkv  = blockIdx.y;
    int b_id = blockIdx.z;
    if (b_id >= B || hkv >= Hkv || s_id >= S) return;

    int gqa = Hq / Hkv;
    int hq_base = hkv * gqa;
    int64_t align_n = IS_PAGED ? (int64_t)page_size : (int64_t)TILE_N;
    int64_t raw_tps = ((int64_t)Tkv + S - 1) / S;
    int64_t tok_per_split = ((raw_tps + align_n - 1) / align_n) * align_n;
    int64_t t_start = (int64_t)s_id * tok_per_split;
    int64_t t_end   = (t_start + tok_per_split < (int64_t)Tkv) ? (t_start + tok_per_split) : (int64_t)Tkv;

    int tid  = threadIdx.x;
    int warp = tid >> 5;   /* 0: d=0..63, 1: d=64..127 */
    int lane = tid & 31;
    int grp  = lane >> 2;  /* 0..7 -> head (for Q/O) or token (for K/V) */
    int tig  = lane & 3;   /* 0..3 -> 16-elem D-chunk (2x uint4) */
    int d_base = warp * 64;
    int d_load = d_base + tig * 16;

    if (t_start >= t_end) {
        if (grp < gqa && warp == 0 && tig == 0) {
            int64_t lidx = (((int64_t)b_id * Hq + (hq_base + grp)) * S + s_id) * 2;
            part_lse[lidx + 0] = -INFINITY;
            part_lse[lidx + 1] = 0.0f;
        }
        return;
    }

    /* Total SMEM = 2 KB (double-buffered sm_qk) + 4 KB (warp-private XOR-swizzled sm_v) = 6 KB/CTA. */
    __shared__ __align__(128) float sm_qk[2][2][8][16];
    __shared__ __align__(128) uint8_t sm_v[2][16][128];

    /* Load Q ONCE unmodified (0-ULP mantissa preservation; exact FP64 fallback handles any extreme Q*K^T tile). */
    const uint16_t *q_head = (grp < gqa) ? (Q + ((int64_t)b_id * Hq + (hq_base + grp)) * D) : nullptr;
    uint4 qa = {0,0,0,0}, qb = {0,0,0,0};
    if (q_head != nullptr) {
        qa = h100_ld_nc_v4(q_head + d_load);
        qb = h100_ld_nc_v4(q_head + d_load + 8);
    }

    const uint16_t *K_seq = IS_PAGED ? nullptr : (K + ((int64_t)b_id * Hkv + hkv) * (int64_t)Tkv * D);
    const uint16_t *V_seq = IS_PAGED ? nullptr : (V + ((int64_t)b_id * Hkv + hkv) * (int64_t)Tkv * D);
    const int32_t *bt_row = block_table ? (block_table + (int64_t)b_id * max_pages) : nullptr;

    int sw_c0 = (tig * 2) ^ grp;
    int sw_c1 = (tig * 2 + 1) ^ grp;
    int lm_sub = lane >> 3;
    int lm_r   = ((lm_sub & 1) << 3) | (lane & 7);
    int lm_r7  = lm_r & 7;
    int lm_hi  = lm_sub >> 1;

    float m_st = -INFINITY;
    float l_st = 0.0f;
    float o_acc[8][2] = {{0,0},{0,0},{0,0},{0,0},{0,0},{0,0},{0,0},{0,0}};
    int buf = 0;

    for (int64_t t_base = t_start; t_base < t_end; t_base += TILE_N) {
        int64_t t0 = t_base + grp;
        int64_t t1 = t_base + 8 + grp;

        /* 1) Coalesced 128-bit LDG.128 for K and V; mask invalid paged entries to -INFINITY. */
        uint4 k0a = {0,0,0,0}, k0b = {0,0,0,0}, k1a = {0,0,0,0}, k1b = {0,0,0,0};
        uint4 v0a = {0,0,0,0}, v0b = {0,0,0,0}, v1a = {0,0,0,0}, v1b = {0,0,0,0};
        bool page_valid = true;
        const uint16_t *k_tile_base = nullptr;
        if constexpr (!IS_PAGED) {
            k_tile_base = K_seq + t_base * D;
            if (t0 < t_end) {
                int64_t o0 = t0 * D + d_load;
                k0a = h100_ld_nc_v4(K_seq + o0);     k0b = h100_ld_nc_v4(K_seq + o0 + 8);
                v0a = h100_ld_nc_v4(V_seq + o0);     v0b = h100_ld_nc_v4(V_seq + o0 + 8);
            }
            if (t1 < t_end) {
                int64_t o1 = t1 * D + d_load;
                k1a = h100_ld_nc_v4(K_seq + o1);     k1b = h100_ld_nc_v4(K_seq + o1 + 8);
                v1a = h100_ld_nc_v4(V_seq + o1);     v1b = h100_ld_nc_v4(V_seq + o1 + 8);
            }
        } else {
            int64_t p_idx = t_base / page_size;
            int phys  = (p_idx >= 0 && p_idx < max_pages) ? bt_row[p_idx] : -1;
            page_valid = ((unsigned)phys < (unsigned)num_pages);
            if (page_valid) {
                int64_t p_off_tile = t_base - p_idx * page_size;
                int64_t p_off0 = p_off_tile + grp;
                int64_t pb = ((int64_t)phys * Hkv + hkv) * page_size;
                k_tile_base = K + (pb + p_off_tile) * D;
                if (t0 < t_end) {
                    int64_t o0 = (pb + p_off0) * D + d_load;
                    k0a = h100_ld_nc_v4(K + o0);         k0b = h100_ld_nc_v4(K + o0 + 8);
                    v0a = h100_ld_nc_v4(V + o0);         v0b = h100_ld_nc_v4(V + o0 + 8);
                }
                if (t1 < t_end) {
                    int64_t o1 = (pb + p_off0 + 8) * D + d_load;
                    k1a = h100_ld_nc_v4(K + o1);         k1b = h100_ld_nc_v4(K + o1 + 8);
                    v1a = h100_ld_nc_v4(V + o1);         v1b = h100_ld_nc_v4(V + o1 + 8);
                }
            }
        }

        /* 2) Direct register-permuted Tensor Core QK^T (ZERO K SMEM!). */
        float c0 = 0.0f, c1 = 0.0f, d2 = 0.0f, d3 = 0.0f;
        h100_mma_m16n8k16_f32<IS_FP16>(c0, c1, d2, d3, qa.x, 0u, qa.y, 0u, k0a.x, k0a.y);
        h100_mma_m16n8k16_f32<IS_FP16>(c0, c1, d2, d3, qa.z, 0u, qa.w, 0u, k0a.z, k0a.w);
        h100_mma_m16n8k16_f32<IS_FP16>(c0, c1, d2, d3, qb.x, 0u, qb.y, 0u, k0b.x, k0b.y);
        h100_mma_m16n8k16_f32<IS_FP16>(c0, c1, d2, d3, qb.z, 0u, qb.w, 0u, k0b.z, k0b.w);

        float e0 = 0.0f, e1 = 0.0f;
        d2 = 0.0f; d3 = 0.0f;
        h100_mma_m16n8k16_f32<IS_FP16>(e0, e1, d2, d3, qa.x, 0u, qa.y, 0u, k1a.x, k1a.y);
        h100_mma_m16n8k16_f32<IS_FP16>(e0, e1, d2, d3, qa.z, 0u, qa.w, 0u, k1a.z, k1a.w);
        h100_mma_m16n8k16_f32<IS_FP16>(e0, e1, d2, d3, qb.x, 0u, qb.y, 0u, k1b.x, k1b.y);
        h100_mma_m16n8k16_f32<IS_FP16>(e0, e1, d2, d3, qb.z, 0u, qb.w, 0u, k1b.z, k1b.w);

        sm_qk[buf][warp][grp][tig * 2 + 0]     = c0;
        sm_qk[buf][warp][grp][tig * 2 + 1]     = c1;
        sm_qk[buf][warp][grp][8 + tig * 2 + 0] = e0;
        sm_qk[buf][warp][grp][8 + tig * 2 + 1] = e1;

        *reinterpret_cast<uint4 *>(&sm_v[warp][grp][sw_c0 * 16])     = v0a;
        *reinterpret_cast<uint4 *>(&sm_v[warp][grp][sw_c1 * 16])     = v0b;
        *reinterpret_cast<uint4 *>(&sm_v[warp][grp + 8][sw_c0 * 16]) = v1a;
        *reinterpret_cast<uint4 *>(&sm_v[warp][grp + 8][sw_c1 * 16]) = v1b;

        __syncthreads();

        /* 3) Online softmax: (a) hot FP32 path; (b) widened FP64 combine when MMA partials a,b are finite & |scale|<=1e20;
         *    (c) exact cancellation-safe banded FP64 recomputation from Q,K when a or b is nonfinite or |scale|>1e20. */
        auto scale_dot = [&](float a, float b, int idx) -> float {
            float ab = a + b;
            float r = ab * scale;
            if (isfinite(ab) && isfinite(r) && fabsf(scale) <= 1.0e20f) return r;
            if (isfinite(a) && isfinite(b) && fabsf(scale) <= 1.0e20f) return (float)(((double)a + (double)b) * (double)scale);
            return (q_head != nullptr) ? h100_exact_qk_dot_dense_f64<IS_FP16>(q_head, k_tile_base + (int64_t)idx * D, scale) : 0.0f;
        };
        int i0 = tig * 2, i1 = i0 + 1, i2 = 8 + i0, i3 = 8 + i1;
        float s0 = (page_valid && t_base + i0 < t_end) ? scale_dot(sm_qk[buf][0][grp][i0], sm_qk[buf][1][grp][i0], i0) : -INFINITY;
        float s1 = (page_valid && t_base + i1 < t_end) ? scale_dot(sm_qk[buf][0][grp][i1], sm_qk[buf][1][grp][i1], i1) : -INFINITY;
        float s2 = (page_valid && t_base + i2 < t_end) ? scale_dot(sm_qk[buf][0][grp][i2], sm_qk[buf][1][grp][i2], i2) : -INFINITY;
        float s3 = (page_valid && t_base + i3 < t_end) ? scale_dot(sm_qk[buf][0][grp][i3], sm_qk[buf][1][grp][i3], i3) : -INFINITY;

        float mt = h100_fmax_nan(h100_fmax_nan(s0, s1), h100_fmax_nan(s2, s3));
        mt = h100_fmax_nan(mt, __shfl_xor_sync(0xFFFFFFFFu, mt, 1, 4));
        mt = h100_fmax_nan(mt, __shfl_xor_sync(0xFFFFFFFFu, mt, 2, 4));

        float m_new = h100_fmax_nan(m_st, mt);
        float alpha = (m_st == -INFINITY) ? 0.0f : expf(m_st - m_new);
        float p0 = (s0 == -INFINITY) ? 0.0f : expf(s0 - m_new);
        float p1 = (s1 == -INFINITY) ? 0.0f : expf(s1 - m_new);
        float p2 = (s2 == -INFINITY) ? 0.0f : expf(s2 - m_new);
        float p3 = (s3 == -INFINITY) ? 0.0f : expf(s3 - m_new);
        float lt = (p0 + p1) + (p2 + p3);
        lt += __shfl_xor_sync(0xFFFFFFFFu, lt, 1, 4);
        lt += __shfl_xor_sync(0xFFFFFFFFu, lt, 2, 4);

        /* Online-normalized running mean: |o_acc| <= max|V| prevents large-V overflow! */
        float l_scaled = l_st * alpha;
        float l_new = l_scaled + lt;
        float inv_l = (l_new > 0.0f) ? (1.0f / l_new) : 0.0f;
        float keep = l_scaled * inv_l;
        #pragma unroll
        for (int nc = 0; nc < 8; ++nc) { o_acc[nc][0] *= keep; o_acc[nc][1] *= keep; }
        m_st = m_new;
        l_st = l_new;

        /* 4) Bank-conflict-free 4x ldmatrix.x4.trans + 8x Tensor Core P @ V!
         * FP16 scales P by 32768.0f so exp(-20)*32768 stays normal; BF16 halves P*inv_l and renormalizes. */
        if constexpr (IS_FP16) {
            constexpr float PS = 32768.0f;
            uint32_t pa0 = h100_pack2_from_f32<true>(p0 * PS, p1 * PS);
            uint32_t pa2 = h100_pack2_from_f32<true>(p2 * PS, p3 * PS);
            float2 h0 = __half22float2(*reinterpret_cast<const __half2 *>(&pa0));
            float2 h2 = __half22float2(*reinterpret_cast<const __half2 *>(&pa2));
            float wt = ((h0.x + h0.y) + (h2.x + h2.y)) * (inv_l * (1.0f / PS));
            wt += __shfl_xor_sync(0xFFFFFFFFu, wt, 1, 4);
            wt += __shfl_xor_sync(0xFFFFFFFFu, wt, 2, 4);
            float tw = keep + wt;
            float fix = (tw > 1.0f) ? (1.0f / tw) : 1.0f;
            float pv_w = (inv_l * (1.0f / PS)) * fix;
            #pragma unroll
            for (int pair = 0; pair < 4; ++pair) {
                int cc = ((pair << 1) | lm_hi) ^ lm_r7;
                uint32_t vb0, vb1, vb2, vb3;
                h100_ldmatrix_x4_trans(vb0, vb1, vb2, vb3, &sm_v[warp][lm_r][cc * 16]);
                float t0 = 0.0f, t1 = 0.0f, t2 = 0.0f, t3 = 0.0f, z2 = 0.0f, z3 = 0.0f;
                h100_mma_m16n8k16_f32<true>(t0, t1, z2, z3, pa0, 0u, pa2, 0u, vb0, vb1);
                h100_mma_m16n8k16_f32<true>(t2, t3, z2, z3, pa0, 0u, pa2, 0u, vb2, vb3);
                o_acc[2 * pair][0]     = o_acc[2 * pair][0]     * fix + t0 * pv_w;
                o_acc[2 * pair][1]     = o_acc[2 * pair][1]     * fix + t1 * pv_w;
                o_acc[2 * pair + 1][0] = o_acc[2 * pair + 1][0] * fix + t2 * pv_w;
                o_acc[2 * pair + 1][1] = o_acc[2 * pair + 1][1] * fix + t3 * pv_w;
            }
        } else {
            /* BF16: halve weights & normalize against exact BF16-rounded weight sum so uniform max-BF16 tiles never overflow. */
            float h_inv_l = 0.5f * inv_l;
            uint32_t pa0 = h100_pack2_from_f32<false>(p0 * h_inv_l, p1 * h_inv_l);
            uint32_t pa2 = h100_pack2_from_f32<false>(p2 * h_inv_l, p3 * h_inv_l);
            float2 b0 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&pa0));
            float2 b2 = __bfloat1622float2(*reinterpret_cast<const __nv_bfloat162 *>(&pa2));
            float wt = (b0.x + b0.y) + (b2.x + b2.y);
            wt += __shfl_xor_sync(0xFFFFFFFFu, wt, 1, 4);
            wt += __shfl_xor_sync(0xFFFFFFFFu, wt, 2, 4);
            float tw = keep + 2.0f * wt;
            float fix = (tw > 1.0f) ? (1.0f / tw) : 1.0f;
            float pv_w = 2.0f * fix;
            #pragma unroll
            for (int pair = 0; pair < 4; ++pair) {
                int cc = ((pair << 1) | lm_hi) ^ lm_r7;
                uint32_t vb0, vb1, vb2, vb3;
                h100_ldmatrix_x4_trans(vb0, vb1, vb2, vb3, &sm_v[warp][lm_r][cc * 16]);
                float t0 = 0.0f, t1 = 0.0f, t2 = 0.0f, t3 = 0.0f, z2 = 0.0f, z3 = 0.0f;
                h100_mma_m16n8k16_f32<false>(t0, t1, z2, z3, pa0, 0u, pa2, 0u, vb0, vb1);
                h100_mma_m16n8k16_f32<false>(t2, t3, z2, z3, pa0, 0u, pa2, 0u, vb2, vb3);
                o_acc[2 * pair][0]     = o_acc[2 * pair][0]     * fix + t0 * pv_w;
                o_acc[2 * pair][1]     = o_acc[2 * pair][1]     * fix + t1 * pv_w;
                o_acc[2 * pair + 1][0] = o_acc[2 * pair + 1][0] * fix + t2 * pv_w;
                o_acc[2 * pair + 1][1] = o_acc[2 * pair + 1][1] * fix + t3 * pv_w;
            }
        }
        __syncwarp();
        buf ^= 1;
    }

    /* Direct FP32 global epilogue with separate (m, l) and NaN/+Inf preservation. */
    if (grp < gqa) {
        int hq = hq_base + grp;
        bool bad = isnan(m_st) || isnan(l_st) || (isinf(m_st) && m_st > 0.0f);
        if (warp == 0 && tig == 0) {
            int64_t lidx = (((int64_t)b_id * Hq + hq) * S + s_id) * 2;
            part_lse[lidx + 0] = bad ? NAN : ((l_st > 0.0f) ? m_st : -INFINITY);
            part_lse[lidx + 1] = bad ? NAN : l_st;
        }
        int64_t po = (((int64_t)b_id * Hq + hq) * S + s_id) * D + d_base;
        #pragma unroll
        for (int nc = 0; nc < 8; ++nc) {
            *reinterpret_cast<float2 *>(part_o + po + nc * 8 + tig * 2) =
                bad ? make_float2(NAN, NAN) : make_float2(o_acc[nc][0], o_acc[nc][1]);
        }
    }
}

#ifndef ALIEN_H100_CPU_EMUL_TU
static inline cudaError_t h100_launch_flash_decode(
    const void *Q, const void *K, const void *V, const int32_t *block_table,
    void *O, float *part_o, float *part_lse,
    int B, int Hq, int Hkv, int Tkv, int S, int page_size, int max_pages, int num_pages,
    float scale, bool is_fp16, bool is_paged, cudaStream_t stream) {
    dim3 grid(S, Hkv, B);
    if (is_fp16) {
        if (is_paged) k_h100_flash_decode_tc2w_splitk<true, true><<<grid, 64, 0, stream>>>((const uint16_t*)Q, (const uint16_t*)K, (const uint16_t*)V, block_table, part_o, part_lse, B, Hq, Hkv, Tkv, S, page_size, max_pages, num_pages, scale);
        else          k_h100_flash_decode_tc2w_splitk<true, false><<<grid, 64, 0, stream>>>((const uint16_t*)Q, (const uint16_t*)K, (const uint16_t*)V, nullptr, part_o, part_lse, B, Hq, Hkv, Tkv, S, page_size, max_pages, num_pages, scale);
        cudaError_t err = cudaGetLastError();
        if (err != cudaSuccess) return err;
        k_h100_flash_decode_reduce<true><<<dim3(Hq, B), 128, 0, stream>>>(part_o, part_lse, (uint16_t*)O, B, Hq, S);
    } else {
        if (is_paged) k_h100_flash_decode_tc2w_splitk<false, true><<<grid, 64, 0, stream>>>((const uint16_t*)Q, (const uint16_t*)K, (const uint16_t*)V, block_table, part_o, part_lse, B, Hq, Hkv, Tkv, S, page_size, max_pages, num_pages, scale);
        else          k_h100_flash_decode_tc2w_splitk<false, false><<<grid, 64, 0, stream>>>((const uint16_t*)Q, (const uint16_t*)K, (const uint16_t*)V, nullptr, part_o, part_lse, B, Hq, Hkv, Tkv, S, page_size, max_pages, num_pages, scale);
        cudaError_t err = cudaGetLastError();
        if (err != cudaSuccess) return err;
        k_h100_flash_decode_reduce<false><<<dim3(Hq, B), 128, 0, stream>>>(part_o, part_lse, (uint16_t*)O, B, Hq, S);
    }
    return cudaGetLastError();
}
#endif

#endif /* ALIEN_ML_H100_FLASH_DECODE_CUH */
