/* AlienVLM Direct Zero-Bounce SigLIP FA2 & Dedicated MAP Kernel (<= 350 lines). */
#ifndef ALIEN_VLM_FLASH_SIGLIP_CUH
#define ALIEN_VLM_FLASH_SIGLIP_CUH

/* Direct zero-bounce SigLIP Varlen FlashAttention-2 with 2-stage cp.async double buffering! */
__device__ __forceinline__ void vlm_cp_async_16(void *smem_ptr, const void *gmem_ptr) {
    uint32_t saddr = (uint32_t)__cvta_generic_to_shared(smem_ptr);
    asm volatile("cp.async.cg.shared.global [%0], [%1], 16;\n" :: "r"(saddr), "l"(gmem_ptr));
}
__device__ __forceinline__ void vlm_cp_async_commit() { asm volatile("cp.async.commit_group;\n" ::); }
template <int N>
__device__ __forceinline__ void vlm_cp_async_wait() { asm volatile("cp.async.wait_group %0;\n" :: "n"(N)); }

__global__ void __launch_bounds__(256, 2)
k_vlm_flash_siglip_direct_bf16(const __nv_bfloat16 *__restrict__ QKV,
                               __nv_bfloat16 *__restrict__ O,
                               int B, float scale) {
    constexpr int BR = 128, BC = 64, SMEM_STRIDE = 88, K_TILES = 5, O_N8 = 10;
    int seq_id = blockIdx.z, head = blockIdx.y;
    if (seq_id >= B || head >= 16) return;
    int seq_start = seq_id * 729, seq_end = seq_start + 729;
    int q_tile_start = seq_start + (int)blockIdx.x * BR;
    if (q_tile_start >= seq_end) return;

    __shared__ __align__(16) __nv_bfloat16 sK[2][BC][SMEM_STRIDE];
    __shared__ __align__(16) __nv_bfloat16 sV[2][BC][SMEM_STRIDE];

    int tid = threadIdx.x, wid = tid >> 5, lane = tid & 31;
    int g_row = lane >> 2, g_col = (lane & 3) * 2;
    int q0_pos = q_tile_start + wid * 16 + g_row, q1_pos = q0_pos + 8;

    /* Load Q [128, 72->80] via sK[0]/sV[0] -> ldmatrix.x4 into registers */
    for (int idx = tid; idx < 64 * 10; idx += 256) {
        int qr = idx / 10, qc8 = idx % 10;
        int q0 = q_tile_start + qr, q1 = q_tile_start + 64 + qr;
        uint4 v0 = make_uint4(0u,0u,0u,0u), v1 = make_uint4(0u,0u,0u,0u);
        if (qc8 < 9) {
            if (q0 < seq_end) v0 = __ldg((const uint4 *)(QKV + (size_t)q0 * 3456u + head * 72 + qc8 * 8));
            if (q1 < seq_end) v1 = __ldg((const uint4 *)(QKV + (size_t)q1 * 3456u + head * 72 + qc8 * 8));
        }
        *(uint4 *)(&sK[0][qr][qc8 * 8]) = v0;
        *(uint4 *)(&sV[0][qr][qc8 * 8]) = v1;
    }
    __syncthreads();
    uint32_t q_reg[K_TILES][4];
    #pragma unroll
    for (int kt = 0; kt < K_TILES; ++kt) {
        int r_ld = (wid & 3) * 16 + (lane & 15), c_ld = kt * 16 + ((lane >> 4) * 8);
        const void *sp = (wid < 4) ? (const void *)&sK[0][r_ld][c_ld] : (const void *)&sV[0][r_ld][c_ld];
        vlm_ldmatrix_x4(q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], sp);
    }
    __syncthreads();

    auto issue_kv_stage = [&](int stage, int k_tile) {
        for (int idx = tid; idx < BC * 10; idx += 256) {
            int kr = idx / 10, kc8 = idx % 10;
            int k_pos = k_tile + kr;
            if (kc8 < 9 && k_pos < seq_end) {
                size_t base = (size_t)k_pos * 3456u + head * 72 + kc8 * 8;
                vlm_cp_async_16(&sK[stage][kr][kc8 * 8], QKV + base + 1152u);
                vlm_cp_async_16(&sV[stage][kr][kc8 * 8], QKV + base + 2304u);
            } else {
                uint4 z = make_uint4(0u,0u,0u,0u);
                *(uint4 *)(&sK[stage][kr][kc8 * 8]) = z;
                *(uint4 *)(&sV[stage][kr][kc8 * 8]) = z;
            }
        }
        vlm_cp_async_commit();
    };

    float o_acc[O_N8][4];
    #pragma unroll
    for (int n = 0; n < O_N8; ++n) { o_acc[n][0] = 0.0f; o_acc[n][1] = 0.0f; o_acc[n][2] = 0.0f; o_acc[n][3] = 0.0f; }
    float m_row0 = -INFINITY, m_row1 = -INFINITY, l_row0 = 0.0f, l_row1 = 0.0f;
    const float scale_log2e = scale * 1.4426950408889634f;

    /* Prime stage 0 */
    issue_kv_stage(0, seq_start);
    int stage = 0;
    for (int k_tile = seq_start; k_tile < seq_end; k_tile += BC) {
        int next_tile = k_tile + BC;
        if (next_tile < seq_end) issue_kv_stage(stage ^ 1, next_tile);
        if (next_tile < seq_end) vlm_cp_async_wait<1>(); else vlm_cp_async_wait<0>();
        __syncthreads();
        #pragma unroll
        for (int sub = 0; sub < 2; ++sub) {
            int k_sub_off = sub * 32;
            if (k_tile + k_sub_off >= seq_end) break;
            float s_acc[4][4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) { s_acc[j][0] = 0.0f; s_acc[j][1] = 0.0f; s_acc[j][2] = 0.0f; s_acc[j][3] = 0.0f; }
            #pragma unroll
            for (int kt = 0; kt < K_TILES; ++kt) {
                int k0 = kt * 16;
                #pragma unroll
                for (int j2 = 0; j2 < 2; ++j2) {
                    int kr_ld = k_sub_off + j2 * 16 + ((lane >> 4) * 8) + (lane & 7);
                    int kc_ld = k0 + (((lane >> 3) & 1) * 8);
                    uint32_t b0, b1, b2, b3;
                    vlm_ldmatrix_x4(b0, b1, b2, b3, &sK[stage][kr_ld][kc_ld]);
                    int j = j2 * 2;
                    vlm_mma_m16n8k16_bf16(s_acc[j][0], s_acc[j][1], s_acc[j][2], s_acc[j][3],
                        q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], b0, b1,
                        s_acc[j][0], s_acc[j][1], s_acc[j][2], s_acc[j][3]);
                    vlm_mma_m16n8k16_bf16(s_acc[j+1][0], s_acc[j+1][1], s_acc[j+1][2], s_acc[j+1][3],
                        q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], b2, b3,
                        s_acc[j+1][0], s_acc[j+1][1], s_acc[j+1][2], s_acc[j+1][3]);
                }
            }
            float m0_t = -INFINITY, m1_t = -INFINITY;
            auto nan_max = [](float a, float b) -> float { return (isnan(a) || isnan(b)) ? NAN : fmaxf(a, b); };
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                int k_c0 = k_tile + k_sub_off + j * 8 + g_col, k_c1 = k_c0 + 1;
                s_acc[j][0] = (q0_pos < seq_end && k_c0 < seq_end) ? (s_acc[j][0] * scale_log2e) : -INFINITY;
                s_acc[j][1] = (q0_pos < seq_end && k_c1 < seq_end) ? (s_acc[j][1] * scale_log2e) : -INFINITY;
                s_acc[j][2] = (q1_pos < seq_end && k_c0 < seq_end) ? (s_acc[j][2] * scale_log2e) : -INFINITY;
                s_acc[j][3] = (q1_pos < seq_end && k_c1 < seq_end) ? (s_acc[j][3] * scale_log2e) : -INFINITY;
                m0_t = nan_max(m0_t, nan_max(s_acc[j][0], s_acc[j][1]));
                m1_t = nan_max(m1_t, nan_max(s_acc[j][2], s_acc[j][3]));
            }
            m0_t = nan_max(m0_t, __shfl_xor_sync(0xFFFFFFFFu, m0_t, 1)); m0_t = nan_max(m0_t, __shfl_xor_sync(0xFFFFFFFFu, m0_t, 2));
            m1_t = nan_max(m1_t, __shfl_xor_sync(0xFFFFFFFFu, m1_t, 1)); m1_t = nan_max(m1_t, __shfl_xor_sync(0xFFFFFFFFu, m1_t, 2));
            float m0_new = nan_max(m_row0, m0_t), m1_new = nan_max(m_row1, m1_t);
            float a0_sc = (m_row0 == -INFINITY) ? (isnan(m0_new) ? NAN : 0.0f) : exp2f(m_row0 - m0_new);
            float a1_sc = (m_row1 == -INFINITY) ? (isnan(m1_new) ? NAN : 0.0f) : exp2f(m_row1 - m1_new);
            #pragma unroll
            for (int n = 0; n < O_N8; ++n) { o_acc[n][0] *= a0_sc; o_acc[n][1] *= a0_sc; o_acc[n][2] *= a1_sc; o_acc[n][3] *= a1_sc; }
            float l0_t = 0.0f, l1_t = 0.0f; uint32_t p_reg[2][4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                int k_c0 = k_tile + k_sub_off + j * 8 + g_col, k_c1 = k_c0 + 1;
                float p00 = (q0_pos < seq_end && k_c0 < seq_end) ? exp2f(s_acc[j][0] - m0_new) : 0.0f;
                float p01 = (q0_pos < seq_end && k_c1 < seq_end) ? exp2f(s_acc[j][1] - m0_new) : 0.0f;
                float p10 = (q1_pos < seq_end && k_c0 < seq_end) ? exp2f(s_acc[j][2] - m1_new) : 0.0f;
                float p11 = (q1_pos < seq_end && k_c1 < seq_end) ? exp2f(s_acc[j][3] - m1_new) : 0.0f;
                l0_t += p00 + p01; l1_t += p10 + p11;
                int kb = j >> 1, kh = (j & 1) * 2;
                p_reg[kb][kh + 0] = vlm_pack_bf16x2(p00, p01); p_reg[kb][kh + 1] = vlm_pack_bf16x2(p10, p11);
            }
            l0_t += __shfl_xor_sync(0xFFFFFFFFu, l0_t, 1); l0_t += __shfl_xor_sync(0xFFFFFFFFu, l0_t, 2);
            l1_t += __shfl_xor_sync(0xFFFFFFFFu, l1_t, 1); l1_t += __shfl_xor_sync(0xFFFFFFFFu, l1_t, 2);
            l_row0 = l_row0 * a0_sc + l0_t; l_row1 = l_row1 * a1_sc + l1_t;
            m_row0 = m0_new; m_row1 = m1_new;
            #pragma unroll
            for (int n2 = 0; n2 < K_TILES; ++n2) {
                int d0 = n2 * 16, n = n2 * 2;
                #pragma unroll
                for (int kb = 0; kb < 2; ++kb) {
                    int vr_ld = k_sub_off + kb * 16 + (lane & 15), vc_ld = d0 + ((lane >> 4) * 8);
                    uint32_t v0, v1, v2, v3;
                    vlm_ldmatrix_x4_trans(v0, v1, v2, v3, &sV[stage][vr_ld][vc_ld]);
                    vlm_mma_m16n8k16_bf16(o_acc[n][0], o_acc[n][1], o_acc[n][2], o_acc[n][3],
                        p_reg[kb][0], p_reg[kb][1], p_reg[kb][2], p_reg[kb][3], v0, v1,
                        o_acc[n][0], o_acc[n][1], o_acc[n][2], o_acc[n][3]);
                    if (n + 1 < 9) {
                        vlm_mma_m16n8k16_bf16(o_acc[n+1][0], o_acc[n+1][1], o_acc[n+1][2], o_acc[n+1][3],
                            p_reg[kb][0], p_reg[kb][1], p_reg[kb][2], p_reg[kb][3], v2, v3,
                            o_acc[n+1][0], o_acc[n+1][1], o_acc[n+1][2], o_acc[n+1][3]);
                    }
                }
            }
        }
        __syncthreads();
        stage ^= 1;
    }
    float inv0 = (l_row0 > 0.0f && isfinite(l_row0)) ? (1.0f / l_row0) : NAN;
    float inv1 = (l_row1 > 0.0f && isfinite(l_row1)) ? (1.0f / l_row1) : NAN;
    #pragma unroll
    for (int n = 0; n < 9; ++n) { /* strictly 9 x 8 = 72 dims directly into d_attn_o [N, 1152]! */
        int d0 = n * 8 + g_col;
        if (q0_pos < seq_end) {
            __nv_bfloat162 v0 = __floats2bfloat162_rn(o_acc[n][0] * inv0, o_acc[n][1] * inv0);
            *(uint32_t *)(O + (size_t)q0_pos * 1152u + head * 72 + d0) = *(const uint32_t *)&v0;
        }
        if (q1_pos < seq_end) {
            __nv_bfloat162 v1 = __floats2bfloat162_rn(o_acc[n][2] * inv1, o_acc[n][3] * inv1);
            *(uint32_t *)(O + (size_t)q1_pos * 1152u + head * 72 + d0) = *(const uint32_t *)&v1;
        }
    }
}

/* Dedicated SigLIP MAP Cross-Attention Kernel. */
__global__ void __launch_bounds__(128)
k_vlm_siglip_map_attn(const __nv_bfloat16 *__restrict__ Q_probe,
                      const __nv_bfloat16 *__restrict__ K_all,
                      const __nv_bfloat16 *__restrict__ V_all,
                      __nv_bfloat16 *__restrict__ O_map,
                      int B, float scale) {
    int b = blockIdx.x, head = blockIdx.y;
    if (b >= B || head >= 16) return;
    constexpr int DH = 72;
    __shared__ float sQ[DH], sScores[729], sm_max[4], sm_sum[4];
    for (int d = threadIdx.x; d < DH; d += blockDim.x)
        sQ[d] = __bfloat162float(Q_probe[head * DH + d]) * scale;
    __syncthreads();
    int kv_base = b * 729;
    float local_max = -INFINITY;
    auto nan_max = [](float a, float b) -> float { return (isnan(a) || isnan(b)) ? NAN : fmaxf(a, b); };
    for (int k = threadIdx.x; k < 729; k += blockDim.x) {
        const __nv_bfloat16 *kr = K_all + (size_t)(kv_base + k) * 1152u + head * DH;
        float dot = 0.0f;
        for (int d = 0; d < DH; ++d) dot += sQ[d] * __bfloat162float(kr[d]);
        sScores[k] = dot; local_max = nan_max(local_max, dot);
    }
    float wmax = local_max;
    for (int o = 16; o > 0; o >>= 1) wmax = nan_max(wmax, __shfl_down_sync(0xFFFFFFFFu, wmax, o));
    if ((threadIdx.x & 31) == 0) sm_max[threadIdx.x >> 5] = wmax;
    __syncthreads();
    if (threadIdx.x == 0) sm_max[0] = nan_max(nan_max(sm_max[0], sm_max[1]), nan_max(sm_max[2], sm_max[3]));
    __syncthreads();
    float gmax = sm_max[0], local_sum = 0.0f;
    for (int k = threadIdx.x; k < 729; k += blockDim.x) {
        float w = expf(sScores[k] - gmax); sScores[k] = w; local_sum += w;
    }
    for (int o = 16; o > 0; o >>= 1) local_sum += __shfl_down_sync(0xFFFFFFFFu, local_sum, o);
    if ((threadIdx.x & 31) == 0) sm_sum[threadIdx.x >> 5] = local_sum;
    __syncthreads();
    if (threadIdx.x == 0) sm_sum[0] = sm_sum[0] + sm_sum[1] + sm_sum[2] + sm_sum[3];
    __syncthreads();
    float inv_sum = (sm_sum[0] > 0.0f && isfinite(sm_sum[0])) ? (1.0f / sm_sum[0]) : NAN;
    if (threadIdx.x < DH) {
        int d = threadIdx.x; float acc = 0.0f;
        for (int k = 0; k < 729; ++k) acc += sScores[k] * __bfloat162float(V_all[(size_t)(kv_base + k) * 1152u + head * DH + d]);
        O_map[(size_t)b * 1152u + head * DH + d] = __float2bfloat16_rn(acc * inv_sum);
    }
}

__global__ void k_vlm_siglip_map_proj_q(const __nv_bfloat16 *__restrict__ probe,
                                        const __nv_bfloat16 *__restrict__ in_proj_w,
                                        const __nv_bfloat16 *__restrict__ in_proj_b,
                                        __nv_bfloat16 *__restrict__ Q_probe) {
    int out_d = blockIdx.x * blockDim.x + threadIdx.x;
    if (out_d >= 1152) return;
    const __nv_bfloat16 *wr = in_proj_w + (size_t)out_d * 1152u;
    float acc = __bfloat162float(in_proj_b[out_d]);
    for (int k = 0; k < 1152; ++k) acc += __bfloat162float(probe[k]) * __bfloat162float(wr[k]);
    Q_probe[out_d] = __float2bfloat16_rn(acc);
}

__global__ void k_vlm_check_finite_bf16(const __nv_bfloat16 *__restrict__ x, int N,
                                        uint32_t *__restrict__ fault_flag) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < N && !isfinite(__bfloat162float(x[i]))) atomicMax(fault_flag, 1u);
}


#endif /* ALIEN_VLM_FLASH_SIGLIP_CUH */
