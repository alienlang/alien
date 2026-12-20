/* Alien-ML Hopper sm_90a FP8 XOR-Swizzled Transpose/Dual & HW FP8->BF16 Dequant (<= 350 lines).
 * Included by h100_fp8_quant_wgmma.cuh.
 *   - 64x64 true XOR-swizzled SMEM transpose (0-way bank conflicts, exact M/K tail handling)
 *   - Hardware cvt.rn.f16x2.e4m3x2 FP8 -> BF16 dequant with exact tail handling
 */
#ifndef ALIEN_ML_H100_FP8_TRANSPOSE_DEQUANT_CUH
#define ALIEN_ML_H100_FP8_TRANSPOSE_DEQUANT_CUH

#include "h100_tma_common.cuh"

/* Pass 2 (transpose / dual): 64x64 true XOR-swizzled SMEM (0 bank conflicts) + exact M/K tail handling. */
template <bool WRITE_Q>
__global__ void __launch_bounds__(256)
k_h100_fp8_quant_transpose_bf16(const __nv_bfloat16 *__restrict__ x,
                                const uint32_t *__restrict__ d_amax_bits,
                                __nv_fp8_e4m3 *__restrict__ q,
                                __nv_fp8_e4m3 *__restrict__ qt,
                                float *__restrict__ out_amax,
                                float *__restrict__ out_scale,
                                float *__restrict__ out_inv_scale,
                                int M, int K) {
    float raw = __uint_as_float(*d_amax_bits);
    float amax = isnan(raw) ? NAN : fmaxf(raw, 1.0e-12f);
    float scale = 448.0f / amax;
    if (blockIdx.x == 0 && blockIdx.y == 0 && threadIdx.x == 0) {
        *out_amax = amax;
        *out_scale = scale;
        *out_inv_scale = amax / 448.0f;
    }
    /* 64x64 bytes, 8-byte chunks XOR-swizzled by ((r & 7) ^ ((r >> 4) & 3)) for 0-way bank conflicts. */
    __shared__ __align__(16) uint8_t sm[64][64];
    int tile_k = blockIdx.x * 64;
    int tile_m = blockIdx.y * 64;
    int r_sub = threadIdx.x >> 3;
    int c_grp = threadIdx.x & 7;
    bool k_vec_ok = ((K & 7) == 0);

    #pragma unroll
    for (int pass = 0; pass < 2; ++pass) {
        int r = r_sub + pass * 32;
        int gm = tile_m + r;
        int gk = tile_k + c_grp * 8;
        int sw_c = c_grp ^ ((r & 7) ^ ((r >> 4) & 3));
        if (gm < M && gk + 7 < K && k_vec_ok) {
            uint4 v = h100_ld_ca_v4(x + (int64_t)gm * K + gk);
            const __nv_bfloat162 *p = reinterpret_cast<const __nv_bfloat162 *>(&v);
            uint16_t e[4];
            #pragma unroll
            for (int j = 0; j < 4; ++j) {
                float2 f = __bfloat1622float2(p[j]);
                e[j] = h100_cvt_f32x2_to_e4m3x2(f.x * scale, f.y * scale);
            }
            uint2 ov = make_uint2((uint32_t)e[0] | ((uint32_t)e[1] << 16),
                                  (uint32_t)e[2] | ((uint32_t)e[3] << 16));
            if constexpr (WRITE_Q) h100_st_cs_v2(q + (int64_t)gm * K + gk, ov);
            *reinterpret_cast<uint2 *>(&sm[r][sw_c * 8]) = ov;
        } else {
            uint8_t *dst_sm = &sm[r][sw_c * 8];
            for (int j = 0; j < 8; ++j) {
                uint8_t b = 0u;
                if (gm < M && gk + j < K) {
                    float fv = __bfloat162float(x[(int64_t)gm * K + gk + j]) * scale;
                    b = (uint8_t)(h100_cvt_f32x2_to_e4m3x2(fv, 0.0f) & 0xFFu);
                    if constexpr (WRITE_Q) reinterpret_cast<uint8_t *>(q)[(int64_t)gm * K + gk + j] = b;
                }
                dst_sm[j] = b;
            }
        }
    }
    __syncthreads();

    int out_k_local = threadIdx.x >> 2;
    int out_m_chunk = threadIdx.x & 3;
    int gk = tile_k + out_k_local;
    int gm = tile_m + out_m_chunk * 16;
    if (gk < K && gm < M) {
        int kc = out_k_local >> 3;
        int kb = out_k_local & 7;
        alignas(16) uint8_t buf[16];
        #pragma unroll
        for (int i = 0; i < 16; ++i) {
            int mr = out_m_chunk * 16 + i;
            int sw_c = kc ^ ((mr & 7) ^ ((mr >> 4) & 3));
            buf[i] = sm[mr][sw_c * 8 + kb];
        }
        if (gm + 15 < M && ((M & 15) == 0)) {
            h100_st_cs_v4(qt + (int64_t)gk * M + gm, *reinterpret_cast<const uint4 *>(buf));
        } else {
            int rem = min(16, M - gm);
            uint8_t *dst = reinterpret_cast<uint8_t *>(qt) + (int64_t)gk * M + gm;
            for (int i = 0; i < rem; ++i) dst[i] = buf[i];
        }
    }
}

/* Native Hopper hardware FP8 -> BF16 dequant: 16 FP8 -> 8x HW cvt.rn.f16x2.e4m3x2 -> 2x 128-bit stores + tail. */
__global__ void __launch_bounds__(256)
k_h100_fp8_dequant_bf16(const __nv_fp8_e4m3 *__restrict__ q,
                        const float *__restrict__ inv_scale,
                        __nv_bfloat16 *__restrict__ out,
                        int64_t n) {
    float sc = *inv_scale;
    int64_t n16 = n >> 4;
    int64_t idx = (int64_t)blockIdx.x * blockDim.x + threadIdx.x;
    int64_t stride = (int64_t)gridDim.x * blockDim.x;
    const uint4 *q4 = reinterpret_cast<const uint4 *>(q);
    uint4 *o4 = reinterpret_cast<uint4 *>(out);
    for (; idx < n16; idx += stride) {
        uint4 qv = h100_ld_nc_v4(&q4[idx]);
        const uint16_t *ep = reinterpret_cast<const uint16_t *>(&qv);
        uint4 o0, o1;
        __nv_bfloat162 *b0 = reinterpret_cast<__nv_bfloat162 *>(&o0);
        __nv_bfloat162 *b1 = reinterpret_cast<__nv_bfloat162 *>(&o1);
        #pragma unroll
        for (int j = 0; j < 4; ++j) {
            uint32_t h0 = h100_cvt_e4m3x2_to_f16x2(ep[j]);
            uint32_t h1 = h100_cvt_e4m3x2_to_f16x2(ep[4 + j]);
            float2 f0 = __half22float2(*reinterpret_cast<const __half2 *>(&h0));
            float2 f1 = __half22float2(*reinterpret_cast<const __half2 *>(&h1));
            b0[j] = __floats2bfloat162_rn(f0.x * sc, f0.y * sc);
            b1[j] = __floats2bfloat162_rn(f1.x * sc, f1.y * sc);
        }
        h100_st_cs_v4(&o4[2 * idx + 0], o0);
        h100_st_cs_v4(&o4[2 * idx + 1], o1);
    }
    if (blockIdx.x == 0 && threadIdx.x < (unsigned)(n & 15)) {
        int64_t pos = (n16 << 4) + threadIdx.x;
        uint16_t ep = (uint16_t)reinterpret_cast<const uint8_t *>(q)[pos];
        uint32_t h0 = h100_cvt_e4m3x2_to_f16x2(ep);
        float2 f0 = __half22float2(*reinterpret_cast<const __half2 *>(&h0));
        out[pos] = __float2bfloat16_rn(f0.x * sc);
    }
}

#endif /* ALIEN_ML_H100_FP8_TRANSPOSE_DEQUANT_CUH */
