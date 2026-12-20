/*
 * Alien-ML Hopper (sm_90a) W4A16 (INT4, group_size=128) GEMV, 4-Way K-Split TC GEMM & Dequant
 *
 * Unified dequantization contract across all 3 kernels:
 *   - Signed q in [-8, +7], group_size = 128, little-endian nibbles (lo=even, hi=odd).
 *   - Dequantized weight w_bf16 = BF16((float)q * scale) BEFORE multiplying by X (overflow-safe
 *     on extreme X/scale; identical BF16 weight dequantization across GEMV/GEMM/dequant, with
 *     different FP32 reduction trees between warp-butterfly GEMV and 4-way K-split TC GEMM).
 *   - M <= 2: 128-bit LDG.128 GEMV (k_h100_w4a16_gemv_128b_bf16).
 *   - M >= 3: 2D-grid BN=16 4-way intra-CTA K-split Hopper TC GEMM (256+ CTAs on N=4096,
 *     fills all 132 H100 SMs at >=2 CTAs/SM, alignment-safe & odd-N-safe output stores).
 */
#ifndef ALIEN_H100_W4A16_GEMV_CUH
#define ALIEN_H100_W4A16_GEMV_CUH

#include "h100_tma_common.cuh"
#include "h100_moe_permute.cuh"

/* Unpack 2 nibbles at bit offset sh (0, 8, 16, 24) -> BF16((float)q * scale) packed as uint32. */
__device__ __forceinline__ uint32_t h100_w4_unpack2_bf16(uint32_t w, int sh, float sc) {
    int q0 = (int)((w >> sh) & 0xFu) - 8;
    int q1 = (int)((w >> (sh + 4)) & 0xFu) - 8;
    return h100_pack2_from_f32<false>((float)q0 * sc, (float)q1 * sc);
}

/* Alignment-safe & odd-N-safe store of 2 BF16 outputs at Y[row_off + nc .. nc + 1]. */
__device__ __forceinline__ void h100_st2_bf16_safe(
    uint16_t *Y, int64_t row_off, int nc, int N, float v0, float v1) {
    if (nc >= N) return;
    uint16_t *dst = Y + row_off + nc;
    if (nc + 1 < N && ((((uintptr_t)dst) & 3u) == 0u)) {
        uint32_t pk = h100_pack2_from_f32<false>(v0, v1);
        asm volatile("st.global.u32 [%0], %1;" :: "l"(dst), "r"(pk) : "memory");
    } else {
        __nv_bfloat16 b0 = __float2bfloat16_rn(v0);
        uint16_t r0 = 0; memcpy(&r0, &b0, 2);
        dst[0] = r0;
        if (nc + 1 < N) {
            __nv_bfloat16 b1 = __float2bfloat16_rn(v1);
            uint16_t r1 = 0; memcpy(&r1, &b1, 2);
            dst[1] = r1;
        }
    }
}

__device__ __forceinline__ float h100_w4_dot8_bf16(uint32_t w, uint4 xv, __nv_bfloat162 sc2) {
    float2 x0 = h100_u32_bf16x2_to_f2(xv.x), x1 = h100_u32_bf16x2_to_f2(xv.y);
    float2 x2 = h100_u32_bf16x2_to_f2(xv.z), x3 = h100_u32_bf16x2_to_f2(xv.w);
    auto u2 = [&](int sh) -> float2 {
        __nv_bfloat162 q2 = __floats2bfloat162_rn((float)((int)((w >> sh) & 0xFu) - 8),
                                                  (float)((int)((w >> (sh + 4)) & 0xFu) - 8));
        return __bfloat1622float2(__hmul2(q2, sc2));
    };
    float2 w0 = u2(0), w1 = u2(8), w2 = u2(16), w3 = u2(24);
    return ((x0.x * w0.x + x0.y * w0.y) + (x1.x * w1.x + x1.y * w1.y))
         + ((x2.x * w2.x + x2.y * w2.y) + (x3.x * w3.x + x3.y * w3.y));
}

__device__ __forceinline__ uint4 h100_ld_u4_u32(const uint32_t *p) {
    uint4 v;
    asm volatile("ld.global.nc.v4.u32 {%0,%1,%2,%3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p));
    return v;
}

/* M = 1..2: Zero-SMEM Zero-Barrier L1-Cached 128-bit LDG.128 W4A16 GEMV (4 N-rows/CTA, full HBM3 BW!). */
template <int M_TILE>
__global__ void __launch_bounds__(128, 8)
k_h100_w4a16_gemv_128b_bf16(
    const uint16_t *__restrict__ X,
    const uint32_t *__restrict__ W_q,
    const uint16_t *__restrict__ scales,
    uint16_t *__restrict__ Y,
    int M, int N, int K) {

    const int warp = (int)threadIdx.x >> 5;
    const int lane = (int)threadIdx.x & 31;
    const int n_row = (int)blockIdx.x * 4 + warp;
    if (n_row >= N) return;

    const int64_t K32  = (int64_t)(K >> 5);
    const int64_t K128 = (int64_t)(K >> 7);
    const uint32_t *wq_row = W_q + (int64_t)n_row * (K >> 3);
    const uint16_t *sc_row = scales + (int64_t)n_row * K128;
    const bool x_vec = ((((uintptr_t)X) & 15u) == 0u);

    float acc[M_TILE];
    #pragma unroll
    for (int m = 0; m < M_TILE; ++m) acc[m] = 0.0f;

    for (int64_t g32 = lane; g32 < K32; g32 += 32) {
        uint4 wv = h100_ld_u4_u32(wq_row + g32 * 4);
        __nv_bfloat16 sb;
        uint16_t sraw = __ldg(sc_row + (g32 >> 2));
        memcpy(&sb, &sraw, 2);
        __nv_bfloat162 sc2 = __bfloat162bfloat162(sb);
        int64_t k_off = g32 * 32;
        #pragma unroll
        for (int m = 0; m < M_TILE; ++m) {
            if (m < M) {
                const uint16_t *xp = X + (int64_t)m * K + k_off;
                uint4 x0, x1, x2, x3;
                if (x_vec) {
                    x0 = h100_ld_u4_bf16(xp);      x1 = h100_ld_u4_bf16(xp + 8);
                    x2 = h100_ld_u4_bf16(xp + 16); x3 = h100_ld_u4_bf16(xp + 24);
                } else {
                    uint16_t buf[32];
                    for (int j = 0; j < 32; ++j) buf[j] = __ldg(xp + j);
                    memcpy(&x0, buf, 16); memcpy(&x1, buf + 8, 16);
                    memcpy(&x2, buf + 16, 16); memcpy(&x3, buf + 24, 16);
                }
                acc[m] += (h100_w4_dot8_bf16(wv.x, x0, sc2) + h100_w4_dot8_bf16(wv.y, x1, sc2))
                        + (h100_w4_dot8_bf16(wv.z, x2, sc2) + h100_w4_dot8_bf16(wv.w, x3, sc2));
            }
        }
    }

    #pragma unroll
    for (int m = 0; m < M_TILE; ++m) {
        float v = acc[m];
        #pragma unroll
        for (int off = 16; off > 0; off >>= 1) v += __shfl_xor_sync(0xFFFFFFFFu, v, off);
        if (lane == 0 && m < M) {
            __nv_bfloat16 ob = __float2bfloat16_rn(v);
            uint16_t raw = 0; memcpy(&raw, &ob, 2);
            Y[(int64_t)m * N + n_row] = raw;
        }
    }
}

/* M >= 3: 2D-Grid BN=16 4-Way Intra-CTA K-Split Hopper Tensor Core W4A16 GEMM.
 *   - 4 warps/CTA = 4 K-quarters sharing the same 16 N-rows -> 256 CTAs on N=4096 (2 CTAs/SM!).
 *   - Only ceil(K128 / 4) outer loop iterations (8 iters at K=4096) + active-M SMEM loads.
 */
template <int BM_TILES>
__global__ void __launch_bounds__(128, 4)
k_h100_w4a16_tc_gemm_bf16(
    const uint16_t *__restrict__ X,
    const uint32_t *__restrict__ W_q,
    const uint16_t *__restrict__ scales,
    uint16_t *__restrict__ Y,
    int M, int N, int K) {

    constexpr int BM = BM_TILES * 16;
    const int tid    = (int)threadIdx.x;
    const int warp   = tid >> 5; /* 0..3 = 4-way intra-CTA K-split! */
    const int lane   = tid & 31;
    const int gr     = lane >> 2;
    const int th     = lane & 3;

    const int n_cta  = (int)blockIdx.x * 16;
    const int m_base = (int)blockIdx.y * BM;
    const int m_act  = min(BM, M - m_base);
    if (m_act <= 0) return;

    const int64_t K8   = (int64_t)(K >> 3);
    const int64_t K128 = (int64_t)(K >> 7);
    const bool x_vec   = ((((uintptr_t)X) & 15u) == 0u);

    __shared__ __align__(128) uint16_t sm_x[4][BM][136];
    __shared__ __align__(128) float sm_red[3][BM][16];

    float acc[BM_TILES][2][4];
    #pragma unroll
    for (int mt = 0; mt < BM_TILES; ++mt) {
        #pragma unroll
        for (int nt = 0; nt < 2; ++nt) {
            acc[mt][nt][0] = 0.f; acc[mt][nt][1] = 0.f;
            acc[mt][nt][2] = 0.f; acc[mt][nt][3] = 0.f;
        }
    }

    const int nr0 = n_cta + gr;
    const int nr1 = n_cta + 8 + gr;

    for (int64_t g_quad = 0; g_quad < K128; g_quad += 4) {
        int64_t g = g_quad + warp;
        int64_t k_base = g * 128;
        /* Each warp cooperatively loads ONLY m_act rows of X[m_act, 128] for its own group g! */
        if (g < K128) {
            int n_v4 = m_act * 16;
            for (int idx = lane; idx < n_v4; idx += 32) {
                int mr = idx >> 4;
                int c8 = idx & 15;
                const uint16_t *src = X + (int64_t)(m_base + mr) * K + k_base + c8 * 8;
                if (x_vec) {
                    uint4 xv = h100_ld_u4_bf16(src);
                    memcpy(&sm_x[warp][mr][c8 * 8], &xv, 16);
                } else {
                    for (int j = 0; j < 8; ++j) sm_x[warp][mr][c8 * 8 + j] = __ldg(src + j);
                }
            }
            for (int idx = lane + n_v4; idx < BM * 16; idx += 32) {
                int mr = idx >> 4, c8 = idx & 15;
                uint4 z = make_uint4(0, 0, 0, 0);
                memcpy(&sm_x[warp][mr][c8 * 8], &z, 16);
            }
        }
        __syncwarp();

        if (g < K128) {
            uint4 w0 = (nr0 < N) ? h100_ld_u4_u32(W_q + (int64_t)nr0 * K8 + (g * 4 + th) * 4) : make_uint4(0, 0, 0, 0);
            uint4 w1 = (nr1 < N) ? h100_ld_u4_u32(W_q + (int64_t)nr1 * K8 + (g * 4 + th) * 4) : make_uint4(0, 0, 0, 0);
            float s0 = 0.0f, s1 = 0.0f;
            if (nr0 < N) { __nv_bfloat16 b; uint16_t r = __ldg(scales + (int64_t)nr0 * K128 + g); memcpy(&b, &r, 2); s0 = __bfloat162float(b); }
            if (nr1 < N) { __nv_bfloat16 b; uint16_t r = __ldg(scales + (int64_t)nr1 * K128 + g); memcpy(&b, &r, 2); s1 = __bfloat162float(b); }

            #pragma unroll
            for (int s = 0; s < 4; ++s) {
                uint32_t u0a = __shfl_sync(0xFFFFFFFFu, w0.x, s, 4), u0b = __shfl_sync(0xFFFFFFFFu, w0.y, s, 4);
                uint32_t u1a = __shfl_sync(0xFFFFFFFFu, w1.x, s, 4), u1b = __shfl_sync(0xFFFFFFFFu, w1.y, s, 4);
                int sh = th * 8;
                uint32_t b00 = h100_w4_unpack2_bf16(u0a, sh, s0), b01 = h100_w4_unpack2_bf16(u0b, sh, s0);
                uint32_t b10 = h100_w4_unpack2_bf16(u1a, sh, s1), b11 = h100_w4_unpack2_bf16(u1b, sh, s1);
                int kd0 = s * 32;
                #pragma unroll
                for (int mt = 0; mt < BM_TILES; ++mt) {
                    int r0 = mt * 16 + gr, r1 = r0 + 8;
                    uint32_t a0, a1, a2, a3;
                    memcpy(&a0, &sm_x[warp][r0][kd0 + th * 2], 4);     memcpy(&a1, &sm_x[warp][r1][kd0 + th * 2], 4);
                    memcpy(&a2, &sm_x[warp][r0][kd0 + 8 + th * 2], 4); memcpy(&a3, &sm_x[warp][r1][kd0 + 8 + th * 2], 4);
                    h100_mma_m16n8k16_f32<false>(acc[mt][0][0], acc[mt][0][1], acc[mt][0][2], acc[mt][0][3], a0, a1, a2, a3, b00, b01);
                    h100_mma_m16n8k16_f32<false>(acc[mt][1][0], acc[mt][1][1], acc[mt][1][2], acc[mt][1][3], a0, a1, a2, a3, b10, b11);
                }
                uint32_t u0c = __shfl_sync(0xFFFFFFFFu, w0.z, s, 4), u0d = __shfl_sync(0xFFFFFFFFu, w0.w, s, 4);
                uint32_t u1c = __shfl_sync(0xFFFFFFFFu, w1.z, s, 4), u1d = __shfl_sync(0xFFFFFFFFu, w1.w, s, 4);
                b00 = h100_w4_unpack2_bf16(u0c, sh, s0); b01 = h100_w4_unpack2_bf16(u0d, sh, s0);
                b10 = h100_w4_unpack2_bf16(u1c, sh, s1); b11 = h100_w4_unpack2_bf16(u1d, sh, s1);
                int kd1 = kd0 + 16;
                #pragma unroll
                for (int mt = 0; mt < BM_TILES; ++mt) {
                    int r0 = mt * 16 + gr, r1 = r0 + 8;
                    uint32_t a0, a1, a2, a3;
                    memcpy(&a0, &sm_x[warp][r0][kd1 + th * 2], 4);     memcpy(&a1, &sm_x[warp][r1][kd1 + th * 2], 4);
                    memcpy(&a2, &sm_x[warp][r0][kd1 + 8 + th * 2], 4); memcpy(&a3, &sm_x[warp][r1][kd1 + 8 + th * 2], 4);
                    h100_mma_m16n8k16_f32<false>(acc[mt][0][0], acc[mt][0][1], acc[mt][0][2], acc[mt][0][3], a0, a1, a2, a3, b00, b01);
                    h100_mma_m16n8k16_f32<false>(acc[mt][1][0], acc[mt][1][1], acc[mt][1][2], acc[mt][1][3], a0, a1, a2, a3, b10, b11);
                }
            }
        }
        __syncwarp();
    }

    /* Reduce warps 1..3 into sm_red, then warp 0 sums and writes alignment-safe BF16 to Y[M, N]! */
    if (warp > 0) {
        int s_id = warp - 1;
        #pragma unroll
        for (int mt = 0; mt < BM_TILES; ++mt) {
            int r0 = mt * 16 + gr, r1 = r0 + 8;
            #pragma unroll
            for (int nt = 0; nt < 2; ++nt) {
                int c = nt * 8 + th * 2;
                sm_red[s_id][r0][c] = acc[mt][nt][0]; sm_red[s_id][r0][c + 1] = acc[mt][nt][1];
                sm_red[s_id][r1][c] = acc[mt][nt][2]; sm_red[s_id][r1][c + 1] = acc[mt][nt][3];
            }
        }
    }
    __syncthreads();

    if (warp == 0) {
        #pragma unroll
        for (int mt = 0; mt < BM_TILES; ++mt) {
            int r0 = mt * 16 + gr, r1 = r0 + 8;
            int mr0 = m_base + r0, mr1 = m_base + r1;
            #pragma unroll
            for (int nt = 0; nt < 2; ++nt) {
                int c  = nt * 8 + th * 2;
                int nc = n_cta + c;
                float v00 = acc[mt][nt][0] + sm_red[0][r0][c]     + sm_red[1][r0][c]     + sm_red[2][r0][c];
                float v01 = acc[mt][nt][1] + sm_red[0][r0][c + 1] + sm_red[1][r0][c + 1] + sm_red[2][r0][c + 1];
                float v10 = acc[mt][nt][2] + sm_red[0][r1][c]     + sm_red[1][r1][c]     + sm_red[2][r1][c];
                float v11 = acc[mt][nt][3] + sm_red[0][r1][c + 1] + sm_red[1][r1][c + 1] + sm_red[2][r1][c + 1];
                if (mr0 < M) h100_st2_bf16_safe(Y, (int64_t)mr0 * N, nc, N, v00, v01);
                if (mr1 < M) h100_st2_bf16_safe(Y, (int64_t)mr1 * N, nc, N, v10, v11);
            }
        }
    }
}

/* Vectorized W4A16 -> BF16 dequant for cuBLAS prefill (strict-aliasing safe!). */
__global__ void __launch_bounds__(256, 4)
k_h100_w4a16_dequant_bf16(
    const uint32_t *__restrict__ W_q,
    const uint16_t *__restrict__ scales,
    uint16_t *__restrict__ W_out,
    int N, int K) {

    const int64_t K8  = (int64_t)(K >> 3);
    const int64_t tot = (int64_t)N * K8;
    const int64_t idx = (int64_t)blockIdx.x * 256 + threadIdx.x;
    if (idx >= tot) return;

    int64_t n = idx / K8, k8 = idx - n * K8;
    uint32_t w = __ldg(W_q + idx);
    __nv_bfloat16 sb;
    uint16_t sraw = __ldg(scales + n * (K >> 7) + (k8 >> 4));
    memcpy(&sb, &sraw, 2);
    float sc = __bfloat162float(sb);
    uint4 out;
    out.x = h100_w4_unpack2_bf16(w, 0,  sc);
    out.y = h100_w4_unpack2_bf16(w, 8,  sc);
    out.z = h100_w4_unpack2_bf16(w, 16, sc);
    out.w = h100_w4_unpack2_bf16(w, 24, sc);
    h100_st_u4_bf16(W_out + idx * 8, out);
}

#endif /* ALIEN_H100_W4A16_GEMV_CUH */
