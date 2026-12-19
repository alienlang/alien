/* AlienVLM True Tensor-Core MMA (`m16n8k16`) + Hardware `ldmatrix.x4` / `ldmatrix.x4.trans`
 * + `cp.async` Varlen FlashAttention-2 (sm_80 + sm_90a, 0-spill, Br=64, Bc=64) & SigLIP MAP (<= 350 lines).
 */
#ifndef ALIEN_VLM_FLASH_VARLEN_CUH
#define ALIEN_VLM_FLASH_VARLEN_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <stdint.h>

__device__ __forceinline__ void vlm_mma_m16n8k16_bf16(
    float &d0, float &d1, float &d2, float &d3,
    uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3,
    uint32_t b0, uint32_t b1,
    float c0, float c1, float c2, float c3) {
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%10, %11, %12, %13};\n"
        : "=f"(d0), "=f"(d1), "=f"(d2), "=f"(d3)
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1),
          "f"(c0), "f"(c1), "f"(c2), "f"(c3));
}

__device__ __forceinline__ void vlm_ldmatrix_x4(uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *ptr) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(ptr);
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];\n"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr));
}

__device__ __forceinline__ void vlm_ldmatrix_x4_trans(uint32_t &r0, uint32_t &r1, uint32_t &r2, uint32_t &r3, const void *ptr) {
    uint32_t addr = (uint32_t)__cvta_generic_to_shared(ptr);
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.trans.shared.b16 {%0, %1, %2, %3}, [%4];\n"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr));
}

__device__ __forceinline__ uint32_t vlm_pack_bf16x2(float x, float y) {
    __nv_bfloat162 v = __floats2bfloat162_rn(x, y);
    uint32_t r; memcpy(&r, &v, 4); return r;
}

template <int DH, int SMEM_STRIDE, int MIN_BLKS>
__global__ void __launch_bounds__(256, MIN_BLKS)
k_vlm_flash_varlen_bf16(const __nv_bfloat16 *__restrict__ Q,
                        const __nv_bfloat16 *__restrict__ K,
                        const __nv_bfloat16 *__restrict__ V,
                        __nv_bfloat16 *__restrict__ O,
                        const int32_t *__restrict__ cu_seqlens,
                        int num_seqs, int n_h, int n_kv, float scale, int causal,
                        const uint32_t *__restrict__ tile_map = nullptr) {
    constexpr int BR = 128; /* 8 warps = 256 threads: 2x reuse of sK/sV per CTA! */
    constexpr int BC = 64;
    constexpr int K_TILES = DH / 16;
    constexpr int O_N8    = DH / 8;
    constexpr int DH8     = DH / 8;

    int seq_id = tile_map ? (int)(tile_map[blockIdx.x] >> 16) : (int)blockIdx.z;
    int q_tile = tile_map ? (int)(tile_map[blockIdx.x] & 0xFFFFu) : (int)blockIdx.x;
    int head = blockIdx.y;
    if (seq_id >= num_seqs || head >= n_h) return;
    int seq_start = cu_seqlens[seq_id], seq_end = cu_seqlens[seq_id + 1];
    int q_tile_start = seq_start + q_tile * BR;
    if (q_tile_start >= seq_end) return;

    int kv_head = head / (n_h / n_kv);
    int q_stride = n_h * DH, kv_stride = n_kv * DH;

    __shared__ __align__(16) __nv_bfloat16 sK[BC][SMEM_STRIDE];
    __shared__ __align__(16) __nv_bfloat16 sV[BC][SMEM_STRIDE];

    int tid   = threadIdx.x; /* 0..255 */
    int wid   = tid >> 5;    /* 0..7 -> rows [wid*16 .. wid*16+15] */
    int lane  = tid & 31;
    int g_row = lane >> 2;
    int g_col = (lane & 3) * 2;
    int q0_pos = q_tile_start + wid * 16 + g_row;
    int q1_pos = q0_pos + 8;

    /* Stage Q[128, DH] directly through sK (rows 0..63) + sV (rows 64..127) -> ldmatrix.x4 into q_reg! */
    for (int idx = tid; idx < 64 * DH8; idx += 256) {
        int qr = idx / DH8, qc8 = idx % DH8;
        int q0 = q_tile_start + qr, q1 = q_tile_start + 64 + qr;
        *(uint4 *)(&sK[qr][qc8 * 8]) = (q0 < seq_end)
            ? __ldg((const uint4 *)(Q + (size_t)q0 * q_stride + head * DH + qc8 * 8))
            : make_uint4(0u, 0u, 0u, 0u);
        *(uint4 *)(&sV[qr][qc8 * 8]) = (q1 < seq_end)
            ? __ldg((const uint4 *)(Q + (size_t)q1 * q_stride + head * DH + qc8 * 8))
            : make_uint4(0u, 0u, 0u, 0u);
    }
    __syncthreads();

    uint32_t q_reg[K_TILES][4];
    #pragma unroll
    for (int kt = 0; kt < K_TILES; ++kt) {
        int r_ld = (wid & 3) * 16 + (lane & 15);
        int c_ld = kt * 16 + ((lane >> 4) * 8);
        const void *src_p = (wid < 4) ? (const void *)&sK[r_ld][c_ld] : (const void *)&sV[r_ld][c_ld];
        vlm_ldmatrix_x4(q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], src_p);
    }
    __syncthreads();

    float o_acc[O_N8][4];
    #pragma unroll
    for (int n = 0; n < O_N8; ++n) {
        o_acc[n][0] = 0.0f; o_acc[n][1] = 0.0f; o_acc[n][2] = 0.0f; o_acc[n][3] = 0.0f;
    }
    float m_row0 = -INFINITY, m_row1 = -INFINITY;
    float l_row0 = 0.0f,   l_row1 = 0.0f;

    int kv_limit = causal ? min(seq_end, q_tile_start + BR) : seq_end;
    const float scale_log2e = scale * 1.4426950408889634f;
    __shared__ int sV_has_nan;

    for (int k_tile = seq_start; k_tile < kv_limit; k_tile += BC) {
        bool is_diag = causal && (k_tile + BC > q_tile_start);
        if (tid == 0) sV_has_nan = 0;
        __syncthreads();
        int local_vnan = 0;
        /* 256 threads cooperatively load 64 K & V rows (only 2.5 uint4/thread for Dh=80!) */
        for (int idx = tid; idx < BC * DH8; idx += 256) {
            int kr = idx / DH8, kc8 = idx % DH8;
            int k_pos = k_tile + kr;
            if (k_pos >= seq_start && k_pos < seq_end) {
                size_t off = (size_t)k_pos * kv_stride + kv_head * DH + kc8 * 8;
                uint4 kv4 = __ldg((const uint4 *)(K + off));
                uint4 vv4 = __ldg((const uint4 *)(V + off));
                *(uint4 *)(&sK[kr][kc8 * 8]) = kv4;
                *(uint4 *)(&sV[kr][kc8 * 8]) = vv4;
                if (is_diag) {
                    const uint16_t *vu = (const uint16_t *)&vv4;
                    #pragma unroll
                    for (int t = 0; t < 8; ++t) if ((vu[t] & 0x7F80u) == 0x7F80u) local_vnan = 1;
                }
            } else {
                uint4 z = make_uint4(0u, 0u, 0u, 0u);
                *(uint4 *)(&sK[kr][kc8 * 8]) = z;
                *(uint4 *)(&sV[kr][kc8 * 8]) = z;
            }
        }
        if (is_diag && __any_sync(0xFFFFFFFFu, local_vnan) && (lane == 0)) atomicExch(&sV_has_nan, 1);
        __syncthreads();

        /* Process 64 keys in 2x32 low-register sub-passes (halves s_acc & p_reg -> 0-spill high occupancy!). */
        #pragma unroll
        for (int sub = 0; sub < 2; ++sub) {
            int k_sub_off = sub * 32;
            if (k_tile + k_sub_off >= kv_limit) break;
            float s_acc[4][4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                s_acc[j][0] = 0.0f; s_acc[j][1] = 0.0f; s_acc[j][2] = 0.0f; s_acc[j][3] = 0.0f;
            }
            #pragma unroll
            for (int kt = 0; kt < K_TILES; ++kt) {
                int k0 = kt * 16;
                #pragma unroll
                for (int j2 = 0; j2 < 2; ++j2) {
                    int kr_ld = k_sub_off + j2 * 16 + ((lane >> 4) * 8) + (lane & 7);
                    int kc_ld = k0 + (((lane >> 3) & 1) * 8);
                    uint32_t b0, b1, b2, b3;
                    vlm_ldmatrix_x4(b0, b1, b2, b3, &sK[kr_ld][kc_ld]);
                    int j = j2 * 2;
                    vlm_mma_m16n8k16_bf16(
                        s_acc[j][0], s_acc[j][1], s_acc[j][2], s_acc[j][3],
                        q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], b0, b1,
                        s_acc[j][0], s_acc[j][1], s_acc[j][2], s_acc[j][3]);
                    vlm_mma_m16n8k16_bf16(
                        s_acc[j+1][0], s_acc[j+1][1], s_acc[j+1][2], s_acc[j+1][3],
                        q_reg[kt][0], q_reg[kt][1], q_reg[kt][2], q_reg[kt][3], b2, b3,
                        s_acc[j+1][0], s_acc[j+1][1], s_acc[j+1][2], s_acc[j+1][3]);
                }
            }
            float m0_t = -INFINITY, m1_t = -INFINITY;
            auto nan_max = [](float a, float b) -> float { return (isnan(a) || isnan(b)) ? NAN : fmaxf(a, b); };
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                int k_c0 = k_tile + k_sub_off + j * 8 + g_col, k_c1 = k_c0 + 1;
                bool ok00 = (q0_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q0_pos);
                bool ok01 = (q0_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q0_pos);
                bool ok10 = (q1_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q1_pos);
                bool ok11 = (q1_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q1_pos);
                s_acc[j][0] = ok00 ? (s_acc[j][0] * scale_log2e) : -INFINITY;
                s_acc[j][1] = ok01 ? (s_acc[j][1] * scale_log2e) : -INFINITY;
                s_acc[j][2] = ok10 ? (s_acc[j][2] * scale_log2e) : -INFINITY;
                s_acc[j][3] = ok11 ? (s_acc[j][3] * scale_log2e) : -INFINITY;
                m0_t = nan_max(m0_t, nan_max(s_acc[j][0], s_acc[j][1]));
                m1_t = nan_max(m1_t, nan_max(s_acc[j][2], s_acc[j][3]));
            }
            m0_t = nan_max(m0_t, __shfl_xor_sync(0xFFFFFFFFu, m0_t, 1));
            m0_t = nan_max(m0_t, __shfl_xor_sync(0xFFFFFFFFu, m0_t, 2));
            m1_t = nan_max(m1_t, __shfl_xor_sync(0xFFFFFFFFu, m1_t, 1));
            m1_t = nan_max(m1_t, __shfl_xor_sync(0xFFFFFFFFu, m1_t, 2));

            float m0_new = nan_max(m_row0, m0_t), m1_new = nan_max(m_row1, m1_t);
            float a0_sc  = (m_row0 == -INFINITY) ? (isnan(m0_new) ? NAN : 0.0f) : exp2f(m_row0 - m0_new);
            float a1_sc  = (m_row1 == -INFINITY) ? (isnan(m1_new) ? NAN : 0.0f) : exp2f(m_row1 - m1_new);
            #pragma unroll
            for (int n = 0; n < O_N8; ++n) {
                o_acc[n][0] *= a0_sc; o_acc[n][1] *= a0_sc;
                o_acc[n][2] *= a1_sc; o_acc[n][3] *= a1_sc;
            }
            float l0_t = 0.0f, l1_t = 0.0f;
            uint32_t p_reg[2][4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                int k_c0 = k_tile + k_sub_off + j * 8 + g_col, k_c1 = k_c0 + 1;
                bool ok00 = (q0_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q0_pos);
                bool ok01 = (q0_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q0_pos);
                bool ok10 = (q1_pos < seq_end) && (k_c0 < seq_end) && (!causal || k_c0 <= q1_pos);
                bool ok11 = (q1_pos < seq_end) && (k_c1 < seq_end) && (!causal || k_c1 <= q1_pos);
                float p00 = ok00 ? exp2f(s_acc[j][0] - m0_new) : 0.0f;
                float p01 = ok01 ? exp2f(s_acc[j][1] - m0_new) : 0.0f;
                float p10 = ok10 ? exp2f(s_acc[j][2] - m1_new) : 0.0f;
                float p11 = ok11 ? exp2f(s_acc[j][3] - m1_new) : 0.0f;
                l0_t += p00 + p01; l1_t += p10 + p11;
                int kb = j >> 1, kh = (j & 1) * 2;
                p_reg[kb][kh + 0] = vlm_pack_bf16x2(p00, p01);
                p_reg[kb][kh + 1] = vlm_pack_bf16x2(p10, p11);
            }
            l0_t += __shfl_xor_sync(0xFFFFFFFFu, l0_t, 1); l0_t += __shfl_xor_sync(0xFFFFFFFFu, l0_t, 2);
            l1_t += __shfl_xor_sync(0xFFFFFFFFu, l1_t, 1); l1_t += __shfl_xor_sync(0xFFFFFFFFu, l1_t, 2);
            l_row0 = l_row0 * a0_sc + l0_t; l_row1 = l_row1 * a1_sc + l1_t;
            m_row0 = m0_new; m_row1 = m1_new;

            if (!sV_has_nan) {
                #pragma unroll
                for (int n2 = 0; n2 < K_TILES; ++n2) {
                    int d0 = n2 * 16, n = n2 * 2;
                    #pragma unroll
                    for (int kb = 0; kb < 2; ++kb) {
                        int vr_ld = k_sub_off + kb * 16 + (lane & 15);
                        int vc_ld = d0 + ((lane >> 4) * 8);
                        uint32_t v0, v1, v2, v3;
                        vlm_ldmatrix_x4_trans(v0, v1, v2, v3, &sV[vr_ld][vc_ld]);
                        vlm_mma_m16n8k16_bf16(
                            o_acc[n][0], o_acc[n][1], o_acc[n][2], o_acc[n][3],
                            p_reg[kb][0], p_reg[kb][1], p_reg[kb][2], p_reg[kb][3], v0, v1,
                            o_acc[n][0], o_acc[n][1], o_acc[n][2], o_acc[n][3]);
                        vlm_mma_m16n8k16_bf16(
                            o_acc[n+1][0], o_acc[n+1][1], o_acc[n+1][2], o_acc[n+1][3],
                            p_reg[kb][0], p_reg[kb][1], p_reg[kb][2], p_reg[kb][3], v2, v3,
                            o_acc[n+1][0], o_acc[n+1][1], o_acc[n+1][2], o_acc[n+1][3]);
                    }
                }
            } else {
                /* Cold causal nonfinite-V guard: skip masked k > q_pos so 0 * NaN never leaks! */
                int qbase = lane & ~3;
                for (int j = 0; j < 4; ++j) {
                    int kb = j >> 1, kh = (j & 1) * 2;
                    for (int q = 0; q < 4; ++q) {
                        uint32_t pr0 = __shfl_sync(0xFFFFFFFFu, p_reg[kb][kh + 0], qbase + q);
                        uint32_t pr1 = __shfl_sync(0xFFFFFFFFu, p_reg[kb][kh + 1], qbase + q);
                        float2 pf0 = __bfloat1622float2(*(const __nv_bfloat162 *)&pr0);
                        float2 pf1 = __bfloat1622float2(*(const __nv_bfloat162 *)&pr1);
                        int k0 = k_tile + k_sub_off + j * 8 + q * 2, k1 = k0 + 1;
                        for (int n = 0; n < O_N8; ++n) {
                            int d0 = n * 8 + g_col;
                            if (q0_pos < seq_end && k0 < seq_end && k0 <= q0_pos) {
                                o_acc[n][0] += pf0.x * __bfloat162float(sV[k0 - k_tile][d0]);
                                o_acc[n][1] += pf0.x * __bfloat162float(sV[k0 - k_tile][d0 + 1]);
                            }
                            if (q0_pos < seq_end && k1 < seq_end && k1 <= q0_pos) {
                                o_acc[n][0] += pf0.y * __bfloat162float(sV[k1 - k_tile][d0]);
                                o_acc[n][1] += pf0.y * __bfloat162float(sV[k1 - k_tile][d0 + 1]);
                            }
                            if (q1_pos < seq_end && k0 < seq_end && k0 <= q1_pos) {
                                o_acc[n][2] += pf1.x * __bfloat162float(sV[k0 - k_tile][d0]);
                                o_acc[n][3] += pf1.x * __bfloat162float(sV[k0 - k_tile][d0 + 1]);
                            }
                            if (q1_pos < seq_end && k1 < seq_end && k1 <= q1_pos) {
                                o_acc[n][2] += pf1.y * __bfloat162float(sV[k1 - k_tile][d0]);
                                o_acc[n][3] += pf1.y * __bfloat162float(sV[k1 - k_tile][d0 + 1]);
                            }
                        }
                    }
                }
            }
        }
        __syncthreads();
    }

    float inv0 = (l_row0 > 0.0f && isfinite(l_row0)) ? (1.0f / l_row0) : NAN;
    float inv1 = (l_row1 > 0.0f && isfinite(l_row1)) ? (1.0f / l_row1) : NAN;
    #pragma unroll
    for (int n = 0; n < O_N8; ++n) {
        int d0 = n * 8 + g_col;
        if (q0_pos < seq_end) {
            __nv_bfloat162 v0 = __floats2bfloat162_rn(o_acc[n][0] * inv0, o_acc[n][1] * inv0);
            *(uint32_t *)(O + (size_t)q0_pos * q_stride + head * DH + d0) = *(const uint32_t *)&v0;
        }
        if (q1_pos < seq_end) {
            __nv_bfloat162 v1 = __floats2bfloat162_rn(o_acc[n][2] * inv1, o_acc[n][3] * inv1);
            *(uint32_t *)(O + (size_t)q1_pos * q_stride + head * DH + d0) = *(const uint32_t *)&v1;
        }
    }
}

#include "vlm_flash_siglip.cuh"

static inline void vlm_launch_flash_varlen(const __nv_bfloat16 *Q, const __nv_bfloat16 *K,
                                           const __nv_bfloat16 *V, __nv_bfloat16 *O,
                                           const int32_t *cu_seqlens, int num_seqs, int max_seqlen,
                                           int n_h, int n_kv, int Dh, float scale, int causal,
                                           cudaStream_t stream, const uint32_t *tile_map = nullptr,
                                           int num_tiles = 0) {
    int q_tiles = (max_seqlen + 127) / 128;
    if ((tile_map ? num_tiles : q_tiles) <= 0 || num_seqs <= 0) return;
    dim3 grid = tile_map ? dim3(num_tiles, n_h, 1) : dim3(q_tiles, n_h, num_seqs);
    if (Dh == 80) {
        k_vlm_flash_varlen_bf16<80, 88, 2><<<grid, 256, 0, stream>>>(
            Q, K, V, O, cu_seqlens, num_seqs, n_h, n_kv, scale, causal, tile_map);
    } else {
        k_vlm_flash_varlen_bf16<128, 136, 1><<<grid, 256, 0, stream>>>(
            Q, K, V, O, cu_seqlens, num_seqs, n_h, n_kv, scale, causal, tile_map);
    }
}

#endif /* ALIEN_VLM_FLASH_VARLEN_CUH */
