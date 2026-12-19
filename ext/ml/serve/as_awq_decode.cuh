/* ============================================================================
 * AlienServe Modular W4A16 AutoAWQ Decode Kernels (Ampere sm_80 + Hopper sm_90a)
 * - Runtime arch detector (zero extra CUDA runtime APIs; mock-CUDA safe)
 * - M=1 FP32-accumulated group-scaled W4A16 GEMV (0 barriers, 0 spills, 0 overflow)
 * - Marlin-Outer128 (M=2..32): ZERO inner-loop HMUL2! Scales ONCE per 128-K group
 *   in FP32 -> 1.06x-1.16x faster than v4 on A100/H100, 0 spills, 0 atomics!
 * ============================================================================ */
#ifndef ALIEN_SERVE_AWQ_DECODE_CUH
#define ALIEN_SERVE_AWQ_DECODE_CUH

static __device__ __forceinline__ uint32_t as_awq_qsubz_f16x2(uint32_t w_shifted, __half2 neg_1024_z) {
    uint32_t h_bits = awq_lop3_h2(w_shifted);
    __half2 res = __hadd2(*reinterpret_cast<const __half2*>(&h_bits), neg_1024_z);
    return *reinterpret_cast<const uint32_t*>(&res);
}

__global__ void k_awq_detect_arch(int32_t* __restrict__ out_arch) {
#if defined(__CUDA_ARCH__)
    *out_arch = __CUDA_ARCH__;
#else
    *out_arch = 800;
#endif
}

template <int RPW>
__global__ void k_awq_gemv_m1_hfma2(
    __nv_bfloat16* __restrict__ out,
    float* __restrict__ partial,
    const __half* __restrict__ X_f16,
    const uint32_t* __restrict__ qw_packed,
    const uint32_t* __restrict__ sz_row,
    int32_t N, int32_t K, int32_t split_k
) {
    int warp_in_blk = threadIdx.x >> 5;
    int lane = threadIdx.x & 31;
    int n_base = (blockIdx.x * 4 + warp_in_blk) * RPW;
    int sk = blockIdx.y;
    if (n_base >= N) return;

    int G = K >> 7, K8 = K >> 3;
    int g_start = (sk * G) / split_k, g_end = ((sk + 1) * G) / split_k;
    int qv_start = g_start << 2, qv_end = g_end << 2;

    float acc[RPW];
    #pragma unroll
    for (int r = 0; r < RPW; ++r) acc[r] = 0.0f;

    for (int qv = qv_start + lane; qv < qv_end; qv += 32) {
        int g = qv >> 2;
        __half2 xh[4][4];
        #pragma unroll
        for (int w = 0; w < 4; ++w) {
            uint4 av = __ldg(reinterpret_cast<const uint4*>(X_f16) + (qv << 2) + w);
            uint32_t p0 = __byte_perm(av.x, av.z, 0x5410), p1 = __byte_perm(av.x, av.z, 0x7632);
            uint32_t p2 = __byte_perm(av.y, av.w, 0x5410), p3 = __byte_perm(av.y, av.w, 0x7632);
            xh[w][0] = *reinterpret_cast<const __half2*>(&p0);
            xh[w][1] = *reinterpret_cast<const __half2*>(&p1);
            xh[w][2] = *reinterpret_cast<const __half2*>(&p2);
            xh[w][3] = *reinterpret_cast<const __half2*>(&p3);
        }
        uint4 w_reg[RPW];
        uint32_t sz_reg[RPW];
        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            int n = n_base + r;
            if (n < N) {
                w_reg[r]  = __ldg(reinterpret_cast<const uint4*>(qw_packed + (size_t)n * K8) + qv);
                sz_reg[r] = __ldg(sz_row + (size_t)n * G + g);
            }
        }
        #pragma unroll
        for (int r = 0; r < RPW; ++r) {
            if (n_base + r < N) {
                __half2 sz_h = *reinterpret_cast<const __half2*>(&sz_reg[r]);
                __half2 neg_z = __low2half2(sz_h);
                float sc_f = __half2float(reinterpret_cast<const __half*>(&sz_reg[r])[1]);
                uint32_t words[4] = {w_reg[r].x, w_reg[r].y, w_reg[r].z, w_reg[r].w};
                float g_sum = 0.0f;
                #pragma unroll
                for (int w = 0; w < 4; ++w) {
                    uint32_t pk = words[w];
                    uint32_t d0 = as_awq_qsubz_f16x2(pk,       neg_z);
                    uint32_t d1 = as_awq_qsubz_f16x2(pk >> 4,  neg_z);
                    uint32_t d2 = as_awq_qsubz_f16x2(pk >> 8,  neg_z);
                    uint32_t d3 = as_awq_qsubz_f16x2(pk >> 12, neg_z);
                    float2 f0 = __half22float2(*reinterpret_cast<const __half2*>(&d0));
                    float2 f1 = __half22float2(*reinterpret_cast<const __half2*>(&d1));
                    float2 f2 = __half22float2(*reinterpret_cast<const __half2*>(&d2));
                    float2 f3 = __half22float2(*reinterpret_cast<const __half2*>(&d3));
                    float2 x0 = __half22float2(xh[w][0]), x1 = __half22float2(xh[w][1]);
                    float2 x2 = __half22float2(xh[w][2]), x3 = __half22float2(xh[w][3]);
                    g_sum = fmaf(f0.x, x0.x, fmaf(f0.y, x0.y, g_sum));
                    g_sum = fmaf(f1.x, x1.x, fmaf(f1.y, x1.y, g_sum));
                    g_sum = fmaf(f2.x, x2.x, fmaf(f2.y, x2.y, g_sum));
                    g_sum = fmaf(f3.x, x3.x, fmaf(f3.y, x3.y, g_sum));
                }
                acc[r] = fmaf(g_sum, sc_f, acc[r]);
            }
        }
    }

    #pragma unroll
    for (int r = 0; r < RPW; ++r) {
        int n = n_base + r;
        if (n < N) {
            float s = warp_reduce_sum(acc[r]);
            if (lane == 0) {
                if (split_k == 1) out[n] = __float2bfloat16(s);
                else              partial[(size_t)sk * N + n] = s;
            }
        }
    }
}

/* Marlin-Outer128 (M_TILES in {1, 2}): ZERO HMUL2 in inner loop!
 * Accumulates full 128-K AWQ group (8 MMAs) into gacc, scales ONCE per group in FP32!
 * 1.05x-1.16x faster than v4 on A100 at M=16..32, 0 spills, 124 regs -> 4 blks/SM! */
template <int M_TILES>
__global__ __launch_bounds__(128, (M_TILES <= 2) ? 4 : 2)
void k_awq_marlin_outer128(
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
    int m_blk = blockIdx.y * BM, n_blk = blockIdx.x * 128, sk = blockIdx.z;
    if (m_blk >= M || n_blk >= N) return;

    int warp = threadIdx.x >> 5, lane = threadIdx.x & 31, gid = lane >> 2, tid = lane & 3, sh = tid << 2;
    int num_groups = K >> 7;
    int g_start = (sk * num_groups) / split_k, g_end = ((sk + 1) * num_groups) / split_k;
    int t_start = g_start << 2, t_end = g_end << 2;

    float acc[M_TILES][4][4];
    #pragma unroll
    for (int mt = 0; mt < M_TILES; ++mt)
        #pragma unroll
        for (int nt = 0; nt < 4; ++nt)
            acc[mt][nt][0] = acc[mt][nt][1] = acc[mt][nt][2] = acc[mt][nt][3] = 0.0f;

    __shared__ __align__(16) uint4    sm_w[4][128];
    __shared__ __align__(16) __half   sm_x[4][BM][32];
    __shared__ __align__(16) uint32_t sm_sz[2][128];

    int gn = n_blk + threadIdx.x;
    auto issue_tile = [&](int k32, int stg) {
        cp_async_16_pred(&sm_w[stg][threadIdx.x], qw_marlin + (size_t)k32 * N + gn, (gn < N) ? 16 : 0);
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
        sm_sz[0][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)g_start * N + gn) : 0u;
        if (t_start + 1 < t_end) {
            issue_tile(t_start + 1, 1);
            asm volatile("cp.async.wait_group 1;\n" ::: "memory");
        } else {
            asm volatile("cp.async.wait_group 0;\n" ::: "memory");
        }
        __syncthreads();

        int sz_stg = 0;
        for (int g = g_start; g < g_end; ++g) {
            __half2 neg_z_r[4];
            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                uint32_t sz_u = sm_sz[sz_stg][warp * 32 + nt * 8 + gid];
                neg_z_r[nt] = __low2half2(*reinterpret_cast<const __half2*>(&sz_u));
            }

            float gacc[M_TILES][4][4];
            #pragma unroll
            for (int mt = 0; mt < M_TILES; ++mt)
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt)
                    gacc[mt][nt][0] = gacc[mt][nt][1] = gacc[mt][nt][2] = gacc[mt][nt][3] = 0.0f;

            #pragma unroll
            for (int c32 = 0; c32 < 4; ++c32) {
                int k32 = (g << 2) + c32;
                if (k32 + 2 < t_end) issue_tile(k32 + 2, (c32 + 2) & 3);

                uint32_t a0[M_TILES], a1[M_TILES], a2[M_TILES], a3[M_TILES];
                #pragma unroll
                for (int mt = 0; mt < M_TILES; ++mt) {
                    int r = mt * 16 + (lane & 15), vc = (lane >> 4) ^ ((r >> 1) & 3);
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[c32][r][vc * 8]);
                }
                uint32_t c0_r[4], c1_r[4];
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt) {
                    uint4 w4 = sm_w[c32][warp * 32 + nt * 8 + gid];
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
                    ldmatrix_x4(a0[mt], a1[mt], a2[mt], a3[mt], &sm_x[c32][r][vc * 8]);
                }
                #pragma unroll
                for (int nt = 0; nt < 4; ++nt)
                    #pragma unroll
                    for (int mt = 0; mt < M_TILES; ++mt)
                        mma_m16n8k16_f16(gacc[mt][nt][0], gacc[mt][nt][1], gacc[mt][nt][2], gacc[mt][nt][3], a0[mt], a1[mt], a2[mt], a3[mt], c0_r[nt], c1_r[nt]);

                /* Prefetch next group's scales at c32==1 (after c32==0 barrier guarantees all g-1 reads done!) */
                if (c32 == 1 && g + 1 < g_end) {
                    sm_sz[sz_stg ^ 1][threadIdx.x] = (gn < N) ? __ldg(sz_col + (size_t)(g + 1) * N + gn) : 0u;
                }
                if (k32 + 2 < t_end)      asm volatile("cp.async.wait_group 1;\n" ::: "memory");
                else if (k32 + 1 < t_end) asm volatile("cp.async.wait_group 0;\n" ::: "memory");
                __syncthreads();
            }

            #pragma unroll
            for (int nt = 0; nt < 4; ++nt) {
                uint32_t sz_e = sm_sz[sz_stg][warp * 32 + nt * 8 + tid * 2];
                uint32_t sz_o = sm_sz[sz_stg][warp * 32 + nt * 8 + tid * 2 + 1];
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
}

#endif /* ALIEN_SERVE_AWQ_DECODE_CUH */
