/* Alien-ML Hopper sm_90a Native Hardware FP8 Quant/Dequant/Transpose/Dual + FP8 WGMMA GEMM (<= 350 lines).
 * Hopper sm_90a optimizations:
 *   - Hardware cvt.rn.satfinite.e4m3x2.f32 (quantize) & cvt.rn.f16x2.e4m3x2 (dequantize)
 *   - Single-pass register-resident rowwise quant (K <= 4096, K % 8 == 0) + general 2-pass fallback for any K
 *   - L2-warmed 132-SM vectorized block-amax (NaN-propagating) + true XOR-swizzled 64x64 SMEM transpose/dual
 *   - Native Hopper sm_90a TMA 2D + wgmma.mma_async.sync.aligned.m64n128k32.f32.e4m3.e4m3 FP8 GEMM
 */
#ifndef ALIEN_ML_H100_FP8_QUANT_WGMMA_CUH
#define ALIEN_ML_H100_FP8_QUANT_WGMMA_CUH

#include "h100_tma_common.cuh"

/* Pass 1: 132-SM 2x128-bit vectorized block-amax with NaN propagation and exact tail handling. */
__global__ void __launch_bounds__(256)
k_h100_fp8_amax_bf16(const __nv_bfloat16 *__restrict__ x, uint32_t *__restrict__ d_amax_bits, int64_t n) {
    int64_t n16 = n >> 4;
    int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    int64_t stride = (int64_t)gridDim.x * blockDim.x;
    const uint4 *x4 = reinterpret_cast<const uint4 *>(x);
    float loc = 0.0f;
    for (; idx < n16; idx += stride) {
        uint4 v0 = h100_ld_ca_v4(&x4[2 * idx + 0]);
        uint4 v1 = h100_ld_ca_v4(&x4[2 * idx + 1]);
        const __nv_bfloat162 *p0 = reinterpret_cast<const __nv_bfloat162 *>(&v0);
        const __nv_bfloat162 *p1 = reinterpret_cast<const __nv_bfloat162 *>(&v1);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f0 = __bfloat1622float2(p0[j]);
            float2 f1 = __bfloat1622float2(p1[j]);
            float m0 = h100_fmax_nan(fabsf(f0.x), fabsf(f0.y));
            float m1 = h100_fmax_nan(fabsf(f1.x), fabsf(f1.y));
            loc = h100_fmax_nan(loc, h100_fmax_nan(m0, m1));
        }
    }
    if (blockIdx.x == 0 && threadIdx.x < (unsigned)(n & 15)) {
        float fv = __bfloat162float(x[(n16 << 4) + threadIdx.x]);
        loc = h100_fmax_nan(loc, fabsf(fv));
    }
    #pragma unroll
    for (int o = 16; o > 0; o >>= 1) loc = h100_fmax_nan(loc, __shfl_down_sync(0xFFFFFFFFu, loc, o));
    __shared__ float sm[8];
    if ((threadIdx.x & 31) == 0) sm[threadIdx.x >> 5] = loc;
    __syncthreads();
    if (threadIdx.x == 0) {
        float bm = 0.0f;
        #pragma unroll
        for (int w = 0; w < 8; ++w) bm = h100_fmax_nan(bm, sm[w]);
        /* Canonical positive qNaN (0x7FC00000u) exceeds +Inf and all finite positive floats in unsigned order. */
        uint32_t bits = isnan(bm) ? 0x7FC00000u : __float_as_uint(bm);
        atomicMax(d_amax_bits, bits);
    }
}

/* Pass 2 (tensor): 16 BF16 -> 2x 128-bit loads -> 8x HW cvt.rn.satfinite.e4m3x2 -> 1x 128-bit store + tail. */
__global__ void __launch_bounds__(256)
k_h100_fp8_quant_tensor_bf16(const __nv_bfloat16 *__restrict__ x,
                             const uint32_t *__restrict__ d_amax_bits,
                             __nv_fp8_e4m3 *__restrict__ q,
                             float *__restrict__ out_amax,
                             float *__restrict__ out_scale,
                             float *__restrict__ out_inv_scale,
                             int64_t n) {
    float raw = __uint_as_float(*d_amax_bits);
    float amax = isnan(raw) ? NAN : fmaxf(raw, 1.0e-12f);
    float scale = 448.0f / amax;
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        *out_amax = amax;
        *out_scale = scale;
        *out_inv_scale = amax / 448.0f;
    }
    int64_t n16 = n >> 4;
    int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    int64_t stride = (int64_t)gridDim.x * blockDim.x;
    const uint4 *x4 = reinterpret_cast<const uint4 *>(x);
    uint4 *q4 = reinterpret_cast<uint4 *>(q);
    for (; idx < n16; idx += stride) {
        uint4 v0 = h100_ld_ca_v4(&x4[2 * idx + 0]);
        uint4 v1 = h100_ld_ca_v4(&x4[2 * idx + 1]);
        const __nv_bfloat162 *p0 = reinterpret_cast<const __nv_bfloat162 *>(&v0);
        const __nv_bfloat162 *p1 = reinterpret_cast<const __nv_bfloat162 *>(&v1);
        uint16_t e0[4], e1[4];
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            float2 f0 = __bfloat1622float2(p0[j]);
            float2 f1 = __bfloat1622float2(p1[j]);
            e0[j] = h100_cvt_f32x2_to_e4m3x2(f0.x * scale, f0.y * scale);
            e1[j] = h100_cvt_f32x2_to_e4m3x2(f1.x * scale, f1.y * scale);
        }
        uint4 ov = make_uint4((uint32_t)e0[0] | ((uint32_t)e0[1] << 16),
                              (uint32_t)e0[2] | ((uint32_t)e0[3] << 16),
                              (uint32_t)e1[0] | ((uint32_t)e1[1] << 16),
                              (uint32_t)e1[2] | ((uint32_t)e1[3] << 16));
        h100_st_cs_v4(&q4[idx], ov);
    }
    if (blockIdx.x == 0 && threadIdx.x < (unsigned)(n & 15)) {
        int64_t pos = (n16 << 4) + threadIdx.x;
        float fv = __bfloat162float(x[pos]) * scale;
        uint16_t e = h100_cvt_f32x2_to_e4m3x2(fv, 0.0f);
        reinterpret_cast<uint8_t *>(q)[pos] = (uint8_t)(e & 0xFFu);
    }
}

/* Single-pass register-resident rowwise quant (K <= 4096, K % 8 == 0 -> ZERO second HBM read). */
template <int BLOCK_ROWS, int THREADS_PER_ROW, int VECS_PER_THREAD>
__global__ void __launch_bounds__(256)
k_h100_fp8_quant_rowwise_reg_bf16(const __nv_bfloat16 *__restrict__ x,
                                  __nv_fp8_e4m3 *__restrict__ q,
                                  float *__restrict__ inv_scale,
                                  int M, int K) {
    static_assert(THREADS_PER_ROW >= 32, "THREADS_PER_ROW must be >= warp size");
    int local_r = threadIdx.x / THREADS_PER_ROW;
    int lane_r  = threadIdx.x % THREADS_PER_ROW;
    int row = blockIdx.x * BLOCK_ROWS + local_r;
    if (row >= M) return;
    int K8 = K >> 3;
    const uint4 *xr = reinterpret_cast<const uint4 *>(x + (int64_t)row * K);
    uint2 *qr = reinterpret_cast<uint2 *>(q + (int64_t)row * K);

    uint4 reg_v[VECS_PER_THREAD];
    float amax = 0.0f;
    #pragma unroll
    for (int t = 0; t < VECS_PER_THREAD; ++t) {
        int c8 = lane_r + t * THREADS_PER_ROW;
        uint4 v = (c8 < K8) ? h100_ld_nc_v4(&xr[c8]) : make_uint4(0,0,0,0);
        reg_v[t] = v;
        if (c8 < K8) {
            const __nv_bfloat162 *p = reinterpret_cast<const __nv_bfloat162 *>(&v);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 f = __bfloat1622float2(p[j]);
                amax = h100_fmax_nan(amax, h100_fmax_nan(fabsf(f.x), fabsf(f.y)));
            }
        }
    }
    if constexpr (THREADS_PER_ROW == 32) {
        #pragma unroll
        for (int o = 16; o > 0; o >>= 1)
            amax = h100_fmax_nan(amax, __shfl_xor_sync(0xFFFFFFFFu, amax, o, 32));
    } else {
        #pragma unroll
        for (int o = 16; o > 0; o >>= 1) amax = h100_fmax_nan(amax, __shfl_down_sync(0xFFFFFFFFu, amax, o));
        __shared__ float sm[8];
        if ((threadIdx.x & 31) == 0) sm[threadIdx.x >> 5] = amax;
        __syncthreads();
        if (threadIdx.x == 0) {
            float gm = 0.0f;
            #pragma unroll
            for (int w = 0; w < 8; ++w) gm = h100_fmax_nan(gm, sm[w]);
            sm[0] = isnan(gm) ? NAN : fmaxf(gm, 1.0e-12f);
        }
        __syncthreads();
        amax = sm[0];
    }
    amax = isnan(amax) ? NAN : fmaxf(amax, 1.0e-12f);
    float scale = 448.0f / amax;
    if (lane_r == 0) inv_scale[row] = amax / 448.0f;

    #pragma unroll
    for (int t = 0; t < VECS_PER_THREAD; ++t) {
        int c8 = lane_r + t * THREADS_PER_ROW;
        if (c8 < K8) {
            const __nv_bfloat162 *p = reinterpret_cast<const __nv_bfloat162 *>(&reg_v[t]);
            uint16_t e[4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 f = __bfloat1622float2(p[j]);
                e[j] = h100_cvt_f32x2_to_e4m3x2(f.x * scale, f.y * scale);
            }
            uint2 ov = make_uint2((uint32_t)e[0] | ((uint32_t)e[1] << 16),
                                  (uint32_t)e[2] | ((uint32_t)e[3] << 16));
            h100_st_cs_v2(&qr[c8], ov);
        }
    }
}

/* General 2-pass per-row quant for arbitrary K > 4096 or K % 8 != 0 (e.g., K = 11008, odd K). */
__global__ void __launch_bounds__(256)
k_h100_fp8_quant_rowwise_general_bf16(const __nv_bfloat16 *__restrict__ x,
                                      __nv_fp8_e4m3 *__restrict__ q,
                                      float *__restrict__ inv_scale,
                                      int M, int K) {
    int row = blockIdx.x;
    if (row >= M) return;
    const __nv_bfloat16 *xr = x + (int64_t)row * K;
    uint8_t *qr = reinterpret_cast<uint8_t *>(q) + (int64_t)row * K;
    bool vec_ok = (((K & 7) == 0) && (((uintptr_t)xr & 15u) == 0u) && (((uintptr_t)qr & 7u) == 0u));

    float amax = 0.0f;
    if (vec_ok) {
        int64_t K8 = (int64_t)K >> 3;
        const uint4 *xr4 = reinterpret_cast<const uint4 *>(xr);
        for (int64_t c8 = threadIdx.x; c8 < K8; c8 += 256) {
            uint4 v = h100_ld_ca_v4(&xr4[c8]);
            const __nv_bfloat162 *p = reinterpret_cast<const __nv_bfloat162 *>(&v);
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 f = __bfloat1622float2(p[j]);
                amax = h100_fmax_nan(amax, h100_fmax_nan(fabsf(f.x), fabsf(f.y)));
            }
        }
    } else {
        for (int64_t c = threadIdx.x; c < (int64_t)K; c += 256)
            amax = h100_fmax_nan(amax, fabsf(__bfloat162float(xr[c])));
    }
    #pragma unroll
    for (int o = 16; o > 0; o >>= 1) amax = h100_fmax_nan(amax, __shfl_down_sync(0xFFFFFFFFu, amax, o));
    __shared__ float sm[8];
    if ((threadIdx.x & 31) == 0) sm[threadIdx.x >> 5] = amax;
    __syncthreads();
    if (threadIdx.x == 0) {
        float gm = 0.0f;
        #pragma unroll
        for (int w = 0; w < 8; ++w) gm = h100_fmax_nan(gm, sm[w]);
        sm[0] = isnan(gm) ? NAN : fmaxf(gm, 1.0e-12f);
    }
    __syncthreads();
    amax = sm[0];
    float scale = 448.0f / amax;
    if (threadIdx.x == 0) inv_scale[row] = amax / 448.0f;

    if (vec_ok) {
        int64_t K8 = (int64_t)K >> 3;
        const uint4 *xr4 = reinterpret_cast<const uint4 *>(xr);
        uint2 *qr2 = reinterpret_cast<uint2 *>(qr);
        for (int64_t c8 = threadIdx.x; c8 < K8; c8 += 256) {
            uint4 v = h100_ld_ca_v4(&xr4[c8]);
            const __nv_bfloat162 *p = reinterpret_cast<const __nv_bfloat162 *>(&v);
            uint16_t e[4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 f = __bfloat1622float2(p[j]);
                e[j] = h100_cvt_f32x2_to_e4m3x2(f.x * scale, f.y * scale);
            }
            h100_st_cs_v2(&qr2[c8], make_uint2((uint32_t)e[0] | ((uint32_t)e[1] << 16),
                                               (uint32_t)e[2] | ((uint32_t)e[3] << 16)));
        }
    } else {
        for (int64_t c = threadIdx.x; c < (int64_t)K; c += 256) {
            uint16_t e = h100_cvt_f32x2_to_e4m3x2(__bfloat162float(xr[c]) * scale, 0.0f);
            qr[c] = (uint8_t)(e & 0xFFu);
        }
    }
}

#include "h100_fp8_transpose_dequant.cuh"
#include "h100_fp8_wgmma.cuh"

#endif /* ALIEN_ML_H100_FP8_QUANT_WGMMA_CUH */
