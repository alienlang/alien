/*
 * Alien-ML Hopper (sm_90a) W8A16 GEMV / 4-Way K-Split TC GEMM / Dequant & Single-Pass FP64 RMSNorm
 *
 *   - Unified W8A16 dequantization contract: w_bf16 = BF16((float)q_i8 * scale) applied BEFORE
 *     multiplying by X (identical BF16 weight dequantization across GEMV/GEMM/dequant; GEMV and
 *     4-way K-split TC GEMM use distinct FP32 reduction trees).
 *   - 2D-grid BN=16 4-way intra-CTA K-split TC GEMM with alignment-safe & odd-N-safe output stores.
 *   - FP64-reduction RMSNorm & Fused Add+RMSNorm (coherent loads for in-place Y == X safety,
 *     matches PyTorch on +/-Inf and NaN, outputs 0.0f on all-zero rows with eps == 0.0f).
 */
#ifndef ALIEN_H100_W8A16_RMSNORM_CUH
#define ALIEN_H100_W8A16_RMSNORM_CUH

#include "h100_tma_common.cuh"
#include "h100_w4a16_gemv.cuh"

__device__ __forceinline__ uint32_t h100_w8_unpack2_bf16(uint32_t w, int sh, float sc) {
    float w0 = (float)(int8_t)((w >> sh) & 0xFFu) * sc;
    float w1 = (float)(int8_t)((w >> (sh + 8)) & 0xFFu) * sc;
    return h100_pack2_from_f32<false>(w0, w1);
}

__device__ __forceinline__ float h100_w8_dot4_bf16(uint32_t w4, uint32_t xa, uint32_t xb, float sc) {
    float2 x0 = h100_u32_bf16x2_to_f2(xa), x1 = h100_u32_bf16x2_to_f2(xb);
    float2 w0 = h100_u32_bf16x2_to_f2(h100_w8_unpack2_bf16(w4, 0,  sc));
    float2 w1 = h100_u32_bf16x2_to_f2(h100_w8_unpack2_bf16(w4, 16, sc));
    return (x0.x * w0.x + x0.y * w0.y) + (x1.x * w1.x + x1.y * w1.y);
}

__device__ __forceinline__ uint4 h100_ld_u4_i8(const int8_t *p) {
    uint4 v;
    asm volatile("ld.global.nc.v4.u32 {%0,%1,%2,%3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p));
    return v;
}

/* M = 1..2: Vectorized 128-bit W8A16 GEMV (pre-scaled BF16 weights, zero overflow!). */
template <int M_TILE>
__global__ void __launch_bounds__(128, 4)
k_h100_w8a16_gemv_smallm_bf16(
    const uint16_t *__restrict__ X,
    const int8_t *__restrict__ W_q,
    const uint16_t *__restrict__ scales,
    uint16_t *__restrict__ Y,
    int M, int N, int K) {

    const int warp = (int)threadIdx.x >> 5;
    const int lane = (int)threadIdx.x & 31;
    const int n_row = (int)blockIdx.x * 4 + warp;
    if (n_row >= N) return;

    const int64_t K16 = (int64_t)(K >> 4);
    const int8_t *wq_row = W_q + (int64_t)n_row * K;
    __nv_bfloat16 sb;
    uint16_t sraw = __ldg(scales + n_row);
    memcpy(&sb, &sraw, 2);
    const float sc = __bfloat162float(sb);
    const bool x_vec = ((((uintptr_t)X) & 15u) == 0u);

    float acc[M_TILE];
    #pragma unroll
    for (int m = 0; m < M_TILE; ++m) acc[m] = 0.0f;

    for (int64_t g = lane; g < K16; g += 32) {
        uint4 wv = h100_ld_u4_i8(wq_row + g * 16);
        int64_t kb = g * 16;
        #pragma unroll
        for (int m = 0; m < M_TILE; ++m) {
            if (m < M) {
                uint4 xa, xb;
                const uint16_t *xp = X + (int64_t)m * K + kb;
                if (x_vec) {
                    xa = h100_ld_u4_bf16(xp);
                    xb = h100_ld_u4_bf16(xp + 8);
                } else {
                    uint16_t buf[16];
                    for (int j = 0; j < 16; ++j) buf[j] = __ldg(xp + j);
                    memcpy(&xa, buf, 16); memcpy(&xb, buf + 8, 16);
                }
                acc[m] += (h100_w8_dot4_bf16(wv.x, xa.x, xa.y, sc) + h100_w8_dot4_bf16(wv.y, xa.z, xa.w, sc))
                        + (h100_w8_dot4_bf16(wv.z, xb.x, xb.y, sc) + h100_w8_dot4_bf16(wv.w, xb.z, xb.w, sc));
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

/* M >= 3: 2D-Grid BN=16 4-Way Intra-CTA K-Split Hopper TC W8A16 GEMM (pre-scaled BF16 weights!). */
template <int BM_TILES>
__global__ void __launch_bounds__(128, 4)
k_h100_w8a16_tc_gemm_bf16(
    const uint16_t *__restrict__ X,
    const int8_t *__restrict__ W_q,
    const uint16_t *__restrict__ scales,
    uint16_t *__restrict__ Y,
    int M, int N, int K) {

    constexpr int BM = BM_TILES * 16;
    const int tid    = (int)threadIdx.x;
    const int warp   = tid >> 5;
    const int lane   = tid & 31;
    const int gr     = lane >> 2;
    const int th     = lane & 3;

    const int n_cta  = (int)blockIdx.x * 16;
    const int m_base = (int)blockIdx.y * BM;
    const int m_act  = min(BM, M - m_base);
    if (m_act <= 0) return;

    const int64_t K16 = (int64_t)(K >> 4);
    const bool x_vec  = ((((uintptr_t)X) & 15u) == 0u);

    __shared__ __align__(128) uint16_t sm_x[4][BM][72];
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

    const int nr0 = n_cta + gr, nr1 = n_cta + 8 + gr;
    float s0 = 0.0f, s1 = 0.0f;
    if (nr0 < N) { __nv_bfloat16 b; uint16_t r = __ldg(scales + nr0); memcpy(&b, &r, 2); s0 = __bfloat162float(b); }
    if (nr1 < N) { __nv_bfloat16 b; uint16_t r = __ldg(scales + nr1); memcpy(&b, &r, 2); s1 = __bfloat162float(b); }

    for (int64_t k_quad = 0; k_quad < K; k_quad += 256) {
        int64_t k_base = k_quad + (int64_t)warp * 64;
        if (k_base < K) {
            int k_rem = (int)min((int64_t)64, (int64_t)K - k_base);
            int n_v4  = m_act * 8;
            for (int idx = lane; idx < n_v4; idx += 32) {
                int mr = idx >> 3, c8 = idx & 7;
                if (c8 * 8 < k_rem) {
                    const uint16_t *src = X + (int64_t)(m_base + mr) * K + k_base + c8 * 8;
                    if (x_vec) {
                        uint4 xv = h100_ld_u4_bf16(src);
                        memcpy(&sm_x[warp][mr][c8 * 8], &xv, 16);
                    } else {
                        for (int j = 0; j < 8; ++j) sm_x[warp][mr][c8 * 8 + j] = __ldg(src + j);
                    }
                } else {
                    uint4 z = make_uint4(0, 0, 0, 0);
                    memcpy(&sm_x[warp][mr][c8 * 8], &z, 16);
                }
            }
            for (int idx = lane + n_v4; idx < BM * 8; idx += 32) {
                int mr = idx >> 3, c8 = idx & 7;
                uint4 z = make_uint4(0, 0, 0, 0);
                memcpy(&sm_x[warp][mr][c8 * 8], &z, 16);
            }
        }
        __syncwarp();

        if (k_base < K) {
            int64_t k16 = (k_base >> 4) + th;
            uint4 w0 = (nr0 < N && k16 < K16) ? h100_ld_u4_i8(W_q + (int64_t)nr0 * K + k16 * 16) : make_uint4(0, 0, 0, 0);
            uint4 w1 = (nr1 < N && k16 < K16) ? h100_ld_u4_i8(W_q + (int64_t)nr1 * K + k16 * 16) : make_uint4(0, 0, 0, 0);

            #pragma unroll
            for (int s = 0; s < 4; ++s) {
                bool k_in = ((k_base >> 4) + s) < K16;
                uint32_t u0x = __shfl_sync(0xFFFFFFFFu, w0.x, s, 4), u0y = __shfl_sync(0xFFFFFFFFu, w0.y, s, 4);
                uint32_t u0z = __shfl_sync(0xFFFFFFFFu, w0.z, s, 4), u0w = __shfl_sync(0xFFFFFFFFu, w0.w, s, 4);
                uint32_t u1x = __shfl_sync(0xFFFFFFFFu, w1.x, s, 4), u1y = __shfl_sync(0xFFFFFFFFu, w1.y, s, 4);
                uint32_t u1z = __shfl_sync(0xFFFFFFFFu, w1.z, s, 4), u1w = __shfl_sync(0xFFFFFFFFu, w1.w, s, 4);
                uint32_t q0_lo = (th < 2) ? u0x : u0y, q0_hi = (th < 2) ? u0z : u0w;
                uint32_t q1_lo = (th < 2) ? u1x : u1y, q1_hi = (th < 2) ? u1z : u1w;
                int sh = (th & 1) * 16;
                uint32_t b00 = (k_in && nr0 < N) ? h100_w8_unpack2_bf16(q0_lo, sh, s0) : 0u;
                uint32_t b01 = (k_in && nr0 < N) ? h100_w8_unpack2_bf16(q0_hi, sh, s0) : 0u;
                uint32_t b10 = (k_in && nr1 < N) ? h100_w8_unpack2_bf16(q1_lo, sh, s1) : 0u;
                uint32_t b11 = (k_in && nr1 < N) ? h100_w8_unpack2_bf16(q1_hi, sh, s1) : 0u;
                int kd = s * 16;
                #pragma unroll
                for (int mt = 0; mt < BM_TILES; ++mt) {
                    int r0 = mt * 16 + gr, r1 = r0 + 8;
                    uint32_t a0, a1, a2, a3;
                    memcpy(&a0, &sm_x[warp][r0][kd + th * 2], 4);     memcpy(&a1, &sm_x[warp][r1][kd + th * 2], 4);
                    memcpy(&a2, &sm_x[warp][r0][kd + 8 + th * 2], 4); memcpy(&a3, &sm_x[warp][r1][kd + 8 + th * 2], 4);
                    h100_mma_m16n8k16_f32<false>(acc[mt][0][0], acc[mt][0][1], acc[mt][0][2], acc[mt][0][3], a0, a1, a2, a3, b00, b01);
                    h100_mma_m16n8k16_f32<false>(acc[mt][1][0], acc[mt][1][1], acc[mt][1][2], acc[mt][1][3], a0, a1, a2, a3, b10, b11);
                }
            }
        }
        __syncwarp();
    }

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

/* Vectorized W8A16 -> BF16 dequant for cuBLAS prefill. */
__global__ void __launch_bounds__(256, 4)
k_h100_w8a16_dequant_bf16(
    const int8_t *__restrict__ W_q,
    const uint16_t *__restrict__ scales,
    uint16_t *__restrict__ W_out,
    int N, int K) {

    const int64_t K8  = (int64_t)(K >> 3);
    const int64_t tot = (int64_t)N * K8;
    const int64_t idx = (int64_t)blockIdx.x * 256 + threadIdx.x;
    if (idx >= tot) return;

    int64_t n = idx / K8;
    uint32_t w0, w1;
    const int8_t *src = W_q + idx * 8;
    asm volatile("ld.global.nc.v2.u32 {%0,%1}, [%2];" : "=r"(w0), "=r"(w1) : "l"(src));
    __nv_bfloat16 sb;
    uint16_t sraw = __ldg(scales + n);
    memcpy(&sb, &sraw, 2);
    float sc = __bfloat162float(sb);
    uint4 out;
    out.x = h100_w8_unpack2_bf16(w0, 0,  sc); out.y = h100_w8_unpack2_bf16(w0, 16, sc);
    out.z = h100_w8_unpack2_bf16(w1, 0,  sc); out.w = h100_w8_unpack2_bf16(w1, 16, sc);
    h100_st_u4_bf16(W_out + idx * 8, out);
}

/* FP64-reduction + vectorized BF16 RMSNorm & Fused Add+RMSNorm (in-place Y == X safe).
 * Exact PyTorch +/-Inf & NaN parity; zero rows with eps == 0 output 0.0f even if W is +/-Inf. */
template <bool FUSE_ADD>
__global__ void __launch_bounds__(256, 4)
k_h100_rmsnorm_bf16(
    uint16_t *X,
    const uint16_t *__restrict__ R,
    const uint16_t *__restrict__ W,
    uint16_t *Y,
    int M, int D, float eps) {

    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const int tid  = (int)threadIdx.x;
    const int lane = tid & 31;
    const int warp = tid >> 5;
    const int D8   = D >> 3;

    uint16_t *x_row = X + (int64_t)row * D;
    const uint16_t *r_row = FUSE_ADD ? (R + (int64_t)row * D) : nullptr;
    uint16_t *y_row = Y + (int64_t)row * D;

    /* BF16_MAX^2 = 1.15e77 << DBL_MAX and BF16_MIN_SUBNORM^2 = 2^-266 >> DBL_MIN:
     * FP64 reduction never overflows or underflows for any finite BF16 input. */
    double lsq = 0.0;
    for (int d = tid; d < D8; d += 256) {
        uint4 xv = h100_ld_u4_bf16_coherent(x_row + (int64_t)d * 8);
        float2 a0 = h100_u32_bf16x2_to_f2(xv.x), a1 = h100_u32_bf16x2_to_f2(xv.y);
        float2 a2 = h100_u32_bf16x2_to_f2(xv.z), a3 = h100_u32_bf16x2_to_f2(xv.w);
        if constexpr (FUSE_ADD) {
            uint4 rv = h100_ld_u4_bf16(r_row + (int64_t)d * 8);
            float2 b0 = h100_u32_bf16x2_to_f2(rv.x), b1 = h100_u32_bf16x2_to_f2(rv.y);
            float2 b2 = h100_u32_bf16x2_to_f2(rv.z), b3 = h100_u32_bf16x2_to_f2(rv.w);
            xv.x = h100_pack2_from_f32<false>(a0.x + b0.x, a0.y + b0.y);
            xv.y = h100_pack2_from_f32<false>(a1.x + b1.x, a1.y + b1.y);
            xv.z = h100_pack2_from_f32<false>(a2.x + b2.x, a2.y + b2.y);
            xv.w = h100_pack2_from_f32<false>(a3.x + b3.x, a3.y + b3.y);
            h100_st_u4_bf16(x_row + (int64_t)d * 8, xv);
            a0 = h100_u32_bf16x2_to_f2(xv.x); a1 = h100_u32_bf16x2_to_f2(xv.y);
            a2 = h100_u32_bf16x2_to_f2(xv.z); a3 = h100_u32_bf16x2_to_f2(xv.w);
        }
        double v0 = (double)a0.x, v1 = (double)a0.y, v2 = (double)a1.x, v3 = (double)a1.y;
        double v4 = (double)a2.x, v5 = (double)a2.y, v6 = (double)a3.x, v7 = (double)a3.y;
        lsq += ((v0*v0 + v1*v1) + (v2*v2 + v3*v3)) + ((v4*v4 + v5*v5) + (v6*v6 + v7*v7));
    }

    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        unsigned int lo = __double2loint(lsq), hi = __double2hiint(lsq);
        lsq += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
    }
    __shared__ double sm_sq[8];
    __shared__ int sm_zero;
    if (lane == 0) sm_sq[warp] = lsq;
    __syncthreads();
    if (tid == 0) {
        double tot = 0.0;
        for (int w = 0; w < 8; ++w) tot += sm_sq[w];
        sm_zero = (tot == 0.0 && eps == 0.0f) ? 1 : 0;
        sm_sq[0] = sm_zero ? 0.0 : (1.0 / sqrt(tot / (double)D + (double)eps));
    }
    __syncthreads();
    if (sm_zero != 0) { for (int d = tid; d < D8; d += 256) h100_st_u4_bf16(y_row + (int64_t)d * 8, make_uint4(0, 0, 0, 0)); return; }
    double rstd = sm_sq[0];
    for (int d = tid; d < D8; d += 256) {
        uint4 xv = h100_ld_u4_bf16_coherent(x_row + (int64_t)d * 8);
        uint4 wv = h100_ld_u4_bf16(W + (int64_t)d * 8);
        float2 a0 = h100_u32_bf16x2_to_f2(xv.x), a1 = h100_u32_bf16x2_to_f2(xv.y);
        float2 a2 = h100_u32_bf16x2_to_f2(xv.z), a3 = h100_u32_bf16x2_to_f2(xv.w);
        float2 w0 = h100_u32_bf16x2_to_f2(wv.x), w1 = h100_u32_bf16x2_to_f2(wv.y);
        float2 w2 = h100_u32_bf16x2_to_f2(wv.z), w3 = h100_u32_bf16x2_to_f2(wv.w);
        uint4 out = {
            h100_pack2_from_f32<false>((float)((double)a0.x * rstd * (double)w0.x), (float)((double)a0.y * rstd * (double)w0.y)),
            h100_pack2_from_f32<false>((float)((double)a1.x * rstd * (double)w1.x), (float)((double)a1.y * rstd * (double)w1.y)),
            h100_pack2_from_f32<false>((float)((double)a2.x * rstd * (double)w2.x), (float)((double)a2.y * rstd * (double)w2.y)),
            h100_pack2_from_f32<false>((float)((double)a3.x * rstd * (double)w3.x), (float)((double)a3.y * rstd * (double)w3.y))};
        h100_st_u4_bf16(y_row + (int64_t)d * 8, out);
    }
}

#endif /* ALIEN_H100_W8A16_RMSNORM_CUH */
