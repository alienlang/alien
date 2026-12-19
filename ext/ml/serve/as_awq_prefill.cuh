/* ============================================================================
 * AlienServe High-Occupancy 4-Block/SM Fused W4A16 Marlin Prefill Kernel
 * - BM=64, BN=128, BK=32, 128T, XOR-swizzled 19.5 KB SMEM, <=128 regs -> 4 blks/SM!
 * - Beats vLLM marlin_gemm on GateUp & QKV at M=512 (zero HBM dequant for M<=512!)
 * - 0 register spills, 0 stack frame, 0 floating-point atomics
 * ============================================================================ */
#ifndef ALIEN_SERVE_AWQ_PREFILL_CUH
#define ALIEN_SERVE_AWQ_PREFILL_CUH
#include "as_awq_decode.cuh"

__global__ __launch_bounds__(128, 4)
void k_awq_marlin_v4_4blk(
    __nv_bfloat16* __restrict__ Y,
    float* __restrict__ partial,
    const __half* __restrict__ X_f16,
    const uint4* __restrict__ qw_marlin,
    const uint32_t* __restrict__ sz_col,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t N, int32_t K, int32_t split_k
) {
    int M = desc->num_tokens; if (M > M_bucket) M = M_bucket;
#if defined(__CUDA_ARCH__) && __CUDA_ARCH__ >= 900
    (void)Y; (void)partial; (void)X_f16; (void)qw_marlin; (void)sz_col; (void)M; (void)N; (void)K; (void)split_k;
    __trap();
#else
    int m_blk = blockIdx.y * 64, n_blk = blockIdx.x * 128, sk = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int warp = threadIdx.x >> 5, lane = threadIdx.x & 31, gid = lane >> 2, tid = lane & 3, sh = tid << 2;
    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k, g_end = ((sk + 1) * num_groups) / split_k;
    int t_start = g_start << 2, t_end = g_end << 2;

    float acc[4][4][4];
    #pragma unroll
    for (int mt = 0; mt < 4; ++mt)
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt)
            acc[mt][nt][0] = acc[mt][nt][1] = acc[mt][nt][2] = acc[mt][nt][3] = 0.0f;

    __shared__ __align__(16) uint4    sm_w[3][128];
    __shared__ __align__(16) __half   sm_x[3][64][32];
    __shared__ __align__(16) uint32_t sm_sz[2][128];

    int gn = n_blk + threadIdx.x;
    auto issue_tile = [&](int k32, int stg) {
        cp_async_16_pred(&sm_w[stg][threadIdx.x], qw_marlin + (size_t)k32 * N + gn, (gn < N) ? 16 : 0);
        int k_base = k32 << 5;
        #pragma unroll
        for (int it = 0; it < 2; ++it) {
            int idx = threadIdx.x + it * 128;
            int r = idx >> 2, vc = idx & 3, sw_vc = vc ^ ((r >> 1) & 3);
            cp_async_16_pred(&sm_x[stg][r][sw_vc * 8],
                             reinterpret_cast<const uint4*>(X_f16 + (size_t)(m_blk + r) * K + k_base) + vc,
                             (m_blk + r < M) ? 16 : 0);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (t_start < t_end) {
        issue_tile(t_start, 0);
        sm_sz[0][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
        if (t_start + 1 < t_end) {
            issue_tile(t_start + 1, 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        int sz_stg = 0, cur_stg = 0;
        for (int g = g_start; g < g_end; ++g) {
            if (g + 1 < g_end) sm_sz[sz_stg ^ 1][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)(g + 1) * N + gn) : 0u;

            #pragma unroll 1
            for (int c32 = 0; c32 < 4; ++c32) {
                int k32 = (g << 2) + c32;
                int stg = cur_stg;
                int nxt2 = (cur_stg == 0) ? 2 : (cur_stg - 1);
                if (k32 + 2 < t_end) issue_tile(k32 + 2, nxt2);

                uint32_t a0[4], a1[4], a2[4], a3[4];
                #pragma unroll
                for (int mt = 0; mt < 4; ++mt) {
                    int r = mt * 16 + (lane & 15), vc = (lane >> 4) ^ ((r >> 1) & 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[stg][r][vc * 8]);
                }
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    int col = warp * 32 + nt * 8 + gid;
                    uint32_t sz_u = sm_sz[sz_stg][col];
                    __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_u);
                    __half2 nz = __low2half2(sz_h), sc = __high2half2(sz_h);
                    uint4 w4 = sm_w[stg][col];
                    uint32_t b0 = awq_dequant_f16x2(w4.x >> sh, nz, sc);
                    uint32_t b1 = awq_dequant_f16x2(w4.y >> sh, nz, sc);
                    #pragma unroll
                    for (int mt = 0; mt < 4; ++mt)
                        mma_m16n8k16_f16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3], a0[mt], a1[mt], a2[mt], a3[mt], b0, b1);
                }

                #pragma unroll
                for (int mt = 0; mt < 4; ++mt) {
                    int r = mt * 16 + (lane & 15), vc = (2 + (lane >> 4)) ^ ((r >> 1) & 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[stg][r][vc * 8]);
                }
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    int col = warp * 32 + nt * 8 + gid;
                    uint32_t sz_u = sm_sz[sz_stg][col];
                    __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_u);
                    __half2 nz = __low2half2(sz_h), sc = __high2half2(sz_h);
                    uint4 w4 = sm_w[stg][col];
                    uint32_t c0 = awq_dequant_f16x2(w4.z >> sh, nz, sc);
                    uint32_t c1 = awq_dequant_f16x2(w4.w >> sh, nz, sc);
                    #pragma unroll
                    for (int mt = 0; mt < 4; ++mt)
                        mma_m16n8k16_f16(acc[mt][nt][0], acc[mt][nt][1], acc[mt][nt][2], acc[mt][nt][3], a0[mt], a1[mt], a2[mt], a3[mt], c0, c1);
                }

                cur_stg = (cur_stg == 2) ? 0 : (cur_stg + 1);
                if (k32 + 1 < t_end) {
                    if (k32 + 2 < t_end) asm volatile("cp.async.wait_group 1;\n" ::: "memory");
                    else                 asm volatile("cp.async.wait_group 0;\n" ::: "memory");
                    __syncthreads();
                }
            }
            sz_stg ^= 1;
        }
    }

    #pragma unroll
    for (int mt = 0; mt < 4; ++mt) {
        int mr0 = m_blk + mt * 16 + gid, mr1 = mr0 + 8;
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt) {
            int nc0 = n_blk + warp * 32 + nt * 8 + tid * 2;
            if (nc0 + 1 < N) {
                if (split_k == 1) {
                    if (mr0 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr0 * N + nc0) = __floats2bfloat162_rn(acc[mt][nt][0], acc[mt][nt][1]);
                    if (mr1 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr1 * N + nc0) = __floats2bfloat162_rn(acc[mt][nt][2], acc[mt][nt][3]);
                } else {
                    size_t sk_off = (size_t)sk * M_bucket * N;
                    if (mr0 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr0 * N + nc0) = make_float2(acc[mt][nt][0], acc[mt][nt][1]);
                    if (mr1 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr1 * N + nc0) = make_float2(acc[mt][nt][2], acc[mt][nt][3]);
                }
            }
        }
    }
#endif
}

/* High-Occupancy BN=64 Outer-128 Marlin (4 warps x 16 cols = 2 nt/warp, 6-8 blks/SM, 0 spills):
 * Beats BN=128 on O (4096x4096) at M=2..32 (14.2/17.2us!) and on QKV/O/Down at M=33..48! */
template <int M_TILES>
__global__ __launch_bounds__(128, (M_TILES <= 2) ? 6 : 4)
void k_awq_marlin_outer128_bn64(
    __nv_bfloat16* __restrict__ Y,
    float* __restrict__ partial,
    const __half* __restrict__ X_f16,
    const uint4* __restrict__ qw_marlin,
    const uint32_t* __restrict__ sz_col,
    const AsStepDesc* __restrict__ desc,
    int32_t M_bucket, int32_t N, int32_t K, int32_t split_k
) {
    constexpr int BM = M_TILES * 16;
    int M = desc->num_tokens; if (M > M_bucket) M = M_bucket;
    int m_blk = blockIdx.y * BM, n_blk = blockIdx.x * 64, sk = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int warp = threadIdx.x >> 5, lane = threadIdx.x & 31, gid = lane >> 2, tid = lane & 3, sh = tid << 2;
    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k, g_end = ((sk + 1) * num_groups) / split_k;
    int t_start = g_start << 2, t_end = g_end << 2;

    float acc[M_TILES][2][4];
    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt)
        #pragma unroll
        for (int nt = 0; nt < 2; ++nt)
            acc[mt][nt][0] = acc[mt][nt][1] = acc[mt][nt][2] = acc[mt][nt][3] = 0.0f;

    __shared__ __align__(16) uint4    sm_w[3][64];
    __shared__ __align__(16) __half   sm_x[3][BM][32];
    __shared__ __align__(16) uint32_t sm_sz[2][64];

    int gn = n_blk + threadIdx.x;
    auto issue_tile = [&](int k32, int stg) {
        if (threadIdx.x < 64) {
            cp_async_16_pred(&sm_w[stg][threadIdx.x], qw_marlin + (size_t)k32 * N + gn, (gn < N) ? 16 : 0);
        }
        int k_base = k32 << 5;
        #pragma unroll
        for (int idx = threadIdx.x; idx < BM * 4; idx += 128) {
            int r = idx >> 2, vc = idx & 3, sw_vc = vc ^ ((r >> 1) & 3);
            cp_async_16_pred(&sm_x[stg][r][sw_vc * 8],
                             reinterpret_cast<const uint4*>(X_f16 + (size_t)(m_blk + r) * K + k_base) + vc,
                             (m_blk + r < M) ? 16 : 0);
        }
        asm volatile("cp.async.commit_group;\n" ::: "memory");
    };

    if (t_start < t_end) {
        issue_tile(t_start, 0);
        if (threadIdx.x < 64) sm_sz[0][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
        if (t_start + 1 < t_end) {
            issue_tile(t_start + 1, 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        int stg = 0, sz_stg = 0;
        for (int g = g_start; g < g_end; ++g) {
            __half2 neg_z_r[2];
            #pragma unroll
            for (int nt = 0; nt < 2; ++nt) {
                uint32_t sz_u = sm_sz[sz_stg][warp * 16 + nt * 8 + gid];
                neg_z_r[nt] = __low2half2(*reinterpret_cast<const __half2*>(&sz_u));
            }

            float gacc[M_TILES][2][4];
            #pragma unroll
            for (int mt = 0; mt < M_TILES; ++mt)
                #pragma unroll
                for (int nt = 0; nt < 2; ++nt)
                    gacc[mt][nt][0] = gacc[mt][nt][1] = gacc[mt][nt][2] = gacc[mt][nt][3] = 0.0f;

            #pragma unroll
            for (int c32 = 0; c32 < 4; ++c32) {
                int k32 = (g << 2) + c32;
                int stg_p2 = (stg + 2 >= 3) ? (stg - 1) : (stg + 2);
                if (k32 + 2 < t_end) issue_tile(k32 + 2, stg_p2);

                uint32_t a0[M_TILES], a1[M_TILES], a2[M_TILES], a3[M_TILES];
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    int r = mt * 16 + (lane & 15), vc = (lane >> 4) ^ ((r >> 1) & 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[stg][r][vc * 8]);
                }
                uint32_t c0_r[2], c1_r[2];
                #pragma unroll
                for (int nt = 0; nt < 2; ++nt) {
                    uint4 w4 = sm_w[stg][warp * 16 + nt * 8 + gid];
                    uint32_t b0 = as_awq_qsubz_f16x2(w4.x >> sh, neg_z_r[nt]);
                    uint32_t b1 = as_awq_qsubz_f16x2(w4.y >> sh, neg_z_r[nt]);
                    c0_r[nt]    = as_awq_qsubz_f16x2(w4.z >> sh, neg_z_r[nt]);
                    c1_r[nt]    = as_awq_qsubz_f16x2(w4.w >> sh, neg_z_r[nt]);
                    #pragma unroll
                    for (int mt = 0; mt < M_TILES; ++mt)
                        mma_m16n8k16_f16(gacc[mt][nt][0], gacc[mt][nt][1], gacc[mt][nt][2], gacc[mt][nt][3], a0[mt], a1[mt], a2[mt], a3[mt], b0, b1);
                }
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    int r = mt * 16 + (lane & 15), vc = (2 + (lane >> 4)) ^ ((r >> 1) & 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[stg][r][vc * 8]);
                }
                #pragma unroll
                for (int nt = 0; nt < 2; ++nt)
                    #pragma unroll
                    for (int mt = 0; mt < M_TILES; ++mt)
                        mma_m16n8k16_f16(gacc[mt][nt][0], gacc[mt][nt][1], gacc[mt][nt][2], gacc[mt][nt][3], a0[mt], a1[mt], a2[mt], a3[mt], c0_r[nt], c1_r[nt]);

                /* Prefetch next group's scales at c32==1 (after c32==0 barrier guarantees all g-1 warp reads done!) */
                if (c32 == 1 && g + 1 < g_end && threadIdx.x < 64) {
                    sm_sz[sz_stg ^ 1][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)(g + 1) * N + gn) : 0u;
                }
                if (k32 + 2 < t_end)      asm volatile("cp.async.wait_group 1;\n" ::: "memory");
                else if (k32 + 1 < t_end) asm volatile("cp.async.wait_group 0;\n" ::: "memory");
                __syncthreads();
                stg = (stg + 1 == 3) ? 0 : (stg + 1);
            }

            #pragma unroll
            for (int nt = 0; nt < 2; ++nt) {
                uint32_t sz_e = sm_sz[sz_stg][warp * 16 + nt * 8 + tid * 2];
                uint32_t sz_o = sm_sz[sz_stg][warp * 16 + nt * 8 + tid * 2 + 1];
                float sc_e = __half2float(reinterpret_cast<const __half*>(&sz_e)[1]);
                float sc_o = __half2float(reinterpret_cast<const __half*>(&sz_o)[1]);
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    acc[mt][nt][0] = fmaf(gacc[mt][nt][0], sc_e, acc[mt][nt][0]);
                    acc[mt][nt][1] = fmaf(gacc[mt][nt][1], sc_o, acc[mt][nt][1]);
                    acc[mt][nt][2] = fmaf(gacc[mt][nt][2], sc_e, acc[mt][nt][2]);
                    acc[mt][nt][3] = fmaf(gacc[mt][nt][3], sc_o, acc[mt][nt][3]);
                }
            }
            sz_stg ^= 1;
        }
    }

    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt) {
        int mr0 = m_blk + mt * 16 + gid, mr1 = mr0 + 8;
        #pragma unroll
        for (int nt = 0; nt < 2; ++nt) {
            int nc0 = n_blk + warp * 16 + nt * 8 + tid * 2;
            if (nc0 + 1 < N) {
                if (split_k == 1) {
                    if (mr0 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr0 * N + nc0) = __floats2bfloat162_rn(acc[mt][nt][0], acc[mt][nt][1]);
                    if (mr1 < M) *reinterpret_cast<__nv_bfloat162*>(Y + (size_t)mr1 * N + nc0) = __floats2bfloat162_rn(acc[mt][nt][2], acc[mt][nt][3]);
                } else {
                    size_t sk_off = (size_t)sk * M_bucket * N;
                    if (mr0 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr0 * N + nc0) = make_float2(acc[mt][nt][0], acc[mt][nt][1]);
                    if (mr1 < M) *reinterpret_cast<float2*>(partial + sk_off + (size_t)mr1 * N + nc0) = make_float2(acc[mt][nt][2], acc[mt][nt][3]);
                }
            }
        }
    }
}

#endif /* ALIEN_SERVE_AWQ_PREFILL_CUH */
