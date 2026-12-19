/* AlienMoE -- Deterministic device/host math primitives, bit-exact FP8 E4M3FN
 * software codec (matching Hopper hardware cvt.rn.satfinite.e4m3x2.f32),
 * NaN-propagating amax reduction, contractual SwiGLU, and quantization kernels.
 */
#ifndef AMOE_COMMON_CUH
#define AMOE_COMMON_CUH

#include <cuda_bf16.h>
#include <cuda_runtime.h>
#include <math.h>
#include <stdint.h>

#define AMOE_FP8_S_MIN 0x1p-126f
#define AMOE_QNAN_BITS 0x7fc00000u

__host__ __device__ __forceinline__ uint32_t amoe_f32_to_bits(float x) {
#ifdef __CUDA_ARCH__
    return __float_as_uint(x);
#else
    uint32_t u;
    __builtin_memcpy(&u, &x, 4);
    return u;
#endif
}

__host__ __device__ __forceinline__ float amoe_bits_to_f32(uint32_t u) {
#ifdef __CUDA_ARCH__
    return __uint_as_float(u);
#else
    float x;
    __builtin_memcpy(&x, &u, 4);
    return x;
#endif
}

__host__ __device__ __forceinline__ float amoe_fadd_rn(float a, float b) {
#ifdef __CUDA_ARCH__
    return __fadd_rn(a, b);
#else
    return a + b;
#endif
}

__host__ __device__ __forceinline__ float amoe_fmul_rn(float a, float b) {
#ifdef __CUDA_ARCH__
    return __fmul_rn(a, b);
#else
    return a * b;
#endif
}

__host__ __device__ __forceinline__ float amoe_fdiv_rn(float a, float b) {
#ifdef __CUDA_ARCH__
    return __fdiv_rn(a, b);
#else
    return a / b;
#endif
}

__host__ __device__ __forceinline__ float amoe_fma_rn(float a, float b, float c) {
#ifdef __CUDA_ARCH__
    return __fmaf_rn(a, b, c);
#else
    return fmaf(a, b, c);
#endif
}

/* Shared host/device deterministic expf: <= 0.52 ULP over normal binary32 range
 * (including range-reduction boundaries), bit-identical across host (-ffp-contract=off)
 * and device (__fadd_rn / __fmul_rn).
 */
__host__ __device__ __forceinline__ float amoe_expf_det(float x) {
    uint32_t ux = amoe_f32_to_bits(x);
    if ((ux & 0x7fffffffu) > 0x7f800000u) return amoe_bits_to_f32(AMOE_QNAN_BITS);
    if (x >= 88.72283935546875f) return amoe_bits_to_f32(0x7f800000u);
    if (x <= -88.72283935546875f) return 0.0f;
    const float inv_ln2 = 1.44269504088896340736f;
    const float ln2_1   = 0x1.62e400p-1f;
    const float ln2_2   = 0x1.7f7d00p-20f;
    const float ln2_3   = 0x1.cf79acp-41f;
    float kf = amoe_fmul_rn(x, inv_ln2);
    int32_t k = (int32_t)floorf(amoe_fadd_rn(kf, 0.5f));
    float fk = (float)k;
    float t1 = amoe_fadd_rn(x, amoe_fmul_rn(-fk, ln2_1));
    float t2 = amoe_fmul_rn(-fk, ln2_2);
    float t3 = amoe_fmul_rn(-fk, ln2_3);
    float r  = amoe_fadd_rn(amoe_fadd_rn(t1, t2), t3);
    float r_lo = amoe_fadd_rn(amoe_fadd_rn(amoe_fadd_rn(t1, -r), t2), t3);
    float r2 = amoe_fmul_rn(r, r);
    float r2_lo = amoe_fma_rn(r, r, -r2);
    float q = 2.4801587301587302e-5f;
    q = amoe_fadd_rn(amoe_fmul_rn(q, r), 1.9841269841269841e-4f);
    q = amoe_fadd_rn(amoe_fmul_rn(q, r), 1.3888888888888889e-3f);
    q = amoe_fadd_rn(amoe_fmul_rn(q, r), 8.3333333333333333e-3f);
    q = amoe_fadd_rn(amoe_fmul_rn(q, r), 4.1666666666666667e-2f);
    q = amoe_fadd_rn(amoe_fmul_rn(q, r), 1.6666666666666667e-1f);
    float s  = amoe_fadd_rn(1.0f, r);
    float e1 = amoe_fadd_rn(amoe_fadd_rn(1.0f, -s), r);
    float h  = amoe_fmul_rn(0.5f, r2);
    float s2 = amoe_fadd_rn(s, h);
    float e2 = amoe_fadd_rn(amoe_fadd_rn(s, -s2), h);
    float t3q = amoe_fmul_rn(amoe_fmul_rn(r2, r), q);
    float s3 = amoe_fadd_rn(s2, t3q);
    float e3 = amoe_fadd_rn(amoe_fadd_rn(s2, -s3), t3q);
    float corr = amoe_fadd_rn(amoe_fadd_rn(amoe_fadd_rn(e1, e2), e3),
                              amoe_fadd_rn(amoe_fmul_rn(0.5f, r2_lo), amoe_fmul_rn(r_lo, s3)));
    float p = amoe_fadd_rn(s3, corr);
    if (k >= -126 && k <= 127) {
        float scale = amoe_bits_to_f32((uint32_t)(k + 127) << 23);
        return amoe_fmul_rn(p, scale);
    }
    int32_t k1 = k >> 1, k2 = k - k1;
    float s1 = amoe_bits_to_f32((uint32_t)(k1 + 127) << 23);
    float s2k = amoe_bits_to_f32((uint32_t)(k2 + 127) << 23);
    return amoe_fmul_rn(amoe_fmul_rn(p, s1), s2k);
}

__host__ __device__ __forceinline__ float amoe_silu(float g) {
    return amoe_fdiv_rn(g, amoe_fadd_rn(1.0f, amoe_expf_det(-g)));
}

__host__ __device__ __forceinline__ float amoe_swiglu(float g, float u) {
    return amoe_fmul_rn(amoe_silu(g), u);
}

/* Order-preserving binary32 key (NaN -> 0 < -Inf -> 0x007fffff; -0/+0 -> 0x80000000). */
__host__ __device__ __forceinline__ uint32_t amoe_ord32(float x) {
    uint32_t b = amoe_f32_to_bits(x);
    if ((b & 0x7fffffffu) > 0x7f800000u) return 0u;
    if ((b & 0x7fffffffu) == 0u) return 0x80000000u;
    return (b & 0x80000000u) ? ~b : (b ^ 0x80000000u);
}

__host__ __device__ __forceinline__ uint64_t amoe_rank_key_u64(float x, uint32_t idx) {
    return ((uint64_t)amoe_ord32(x) << 32) | (uint64_t)(0xFFFFFFFFu - idx);
}

/* NaN-propagating maximum (never fmaxf). */
__host__ __device__ __forceinline__ float amoe_amax_reduce(float a, float b) {
    uint32_t ua = amoe_f32_to_bits(a), ub = amoe_f32_to_bits(b);
    if ((ua & 0x7fffffffu) > 0x7f800000u || (ub & 0x7fffffffu) > 0x7f800000u)
        return amoe_bits_to_f32(AMOE_QNAN_BITS);
    return (a > b) ? a : b;
}

/* Bit-exact software FP32 -> E4M3FN matching sm_90a cvt.rn.satfinite.e4m3x2.f32. */
__host__ __device__ __forceinline__ uint8_t amoe_f32_to_e4m3_sw(float x) {
    uint32_t u = amoe_f32_to_bits(x);
    uint32_t sign = (u >> 24) & 0x80u;
    uint32_t mag = u & 0x7fffffffu;
    if (mag > 0x7f800000u) return 0x7Fu;
    if (mag >= 0x43E00000u) return (uint8_t)(sign | 0x7Eu);
    if (mag == 0u) return (uint8_t)sign;
    int32_t exp = (int32_t)(mag >> 23) - 127;
    uint32_t frac = mag & 0x7fffffu;
    if (exp < -6) {
        int32_t shift = (-6) - exp;
        if (shift > 24) return (uint8_t)sign;
        uint32_t mant = 0x800000u | frac;
        uint32_t total_shift = (uint32_t)(shift + 20);
        uint32_t q = (total_shift >= 32u) ? 0u : (mant >> total_shift);
        uint32_t rem_mask = (total_shift >= 32u) ? 0xffffffffu : ((1u << total_shift) - 1u);
        uint32_t rem = mant & rem_mask;
        uint32_t half = (total_shift == 0u || total_shift > 32u) ? 0u : (1u << (total_shift - 1u));
        if (total_shift <= 32u && (rem > half || (rem == half && (q & 1u)))) q += 1u;
        return (uint8_t)(sign | q);
    }
    uint32_t q_exp = (uint32_t)(exp + 7);
    uint32_t q_mant = frac >> 20;
    uint32_t rem = frac & 0xfffffu;
    if (rem > 0x80000u || (rem == 0x80000u && (q_mant & 1u))) {
        q_mant += 1u;
        if (q_mant == 8u) {
            q_mant = 0u;
            q_exp += 1u;
        }
    }
    uint32_t code = (q_exp << 3) | q_mant;
    if (code >= 0x7Fu) code = 0x7Eu;
    return (uint8_t)(sign | code);
}

/* Bit-exact E4M3FN -> FP32 (and exact BF16). */
__host__ __device__ __forceinline__ float amoe_e4m3_to_f32(uint8_t b) {
    uint32_t sign = (uint32_t)(b & 0x80u) << 24;
    uint32_t exp  = (uint32_t)(b >> 3) & 0xFu;
    uint32_t mant = (uint32_t)(b & 0x7u);
    if (exp == 0xFu && mant == 0x7u) return amoe_bits_to_f32(AMOE_QNAN_BITS);
    if (exp == 0u) {
        if (mant == 0u) return amoe_bits_to_f32(sign);
        int32_t e = -9;
        while ((mant & 0x8u) == 0u) { mant <<= 1; e -= 1; }
        uint32_t fexp = (uint32_t)(e + 3 + 127) << 23;
        uint32_t fmant = (mant & 0x7u) << 20;
        return amoe_bits_to_f32(sign | fexp | fmant);
    }
    uint32_t fexp = (exp - 7u + 127u) << 23;
    return amoe_bits_to_f32(sign | fexp | (mant << 20));
}

__device__ __forceinline__ uint16_t amoe_f32_to_bf16_bits(float x) {
    __nv_bfloat16 h = __float2bfloat16_rn(x);
    return *reinterpret_cast<const uint16_t *>(&h);
}

__device__ __forceinline__ float amoe_bf16_bits_to_f32(uint16_t b) {
    return __uint_as_float((uint32_t)b << 16);
}

__device__ __forceinline__ uint16_t amoe_e4m3_to_bf16_bits(uint8_t b) {
    return amoe_f32_to_bf16_bits(amoe_e4m3_to_f32(b));
}

__device__ __forceinline__ uint8_t amoe_f32_to_e4m3_dev(float x) {
#if defined(__CUDA_ARCH__) && (__CUDA_ARCH__ >= 900)
    uint16_t packed;
    asm("cvt.rn.satfinite.e4m3x2.f32 %0, %1, %2;" : "=h"(packed) : "f"(0.0f), "f"(x));
    return (uint8_t)(packed & 0xFFu);
#else
    return amoe_f32_to_e4m3_sw(x);
#endif
}

__device__ __forceinline__ float amoe_compute_fp8_scale(float amax) {
    uint32_t ua = amoe_f32_to_bits(amax);
    if ((ua & 0x7fffffffu) >= 0x7f800000u) return amoe_bits_to_f32(AMOE_QNAN_BITS);
    if (amax == 0.0f) return 1.0f;
    float s = amoe_fdiv_rn(amax, 448.0f);
    return (s > AMOE_FP8_S_MIN) ? s : AMOE_FP8_S_MIN;
}

__device__ __forceinline__ float amoe_warp_sum_det(float v) {
    #pragma unroll
    for (int off = 16; off >= 1; off >>= 1) {
        float o = __shfl_xor_sync(0xffffffffu, v, off);
        v = amoe_fadd_rn(v, o);
    }
    return v;
}

__device__ __forceinline__ float amoe_warp_amax_nan(float v) {
    #pragma unroll
    for (int off = 16; off >= 1; off >>= 1) {
        float o = __shfl_xor_sync(0xffffffffu, v, off);
        v = amoe_amax_reduce(v, o);
    }
    return v;
}

__device__ __forceinline__ void amoe_quant_row_fp8(
    const uint16_t *src_row, int32_t cols, uint8_t *dst_row, float *dst_scale, int block_128) {
    int lane = threadIdx.x & 31;
    if (!block_128) {
        float amax = 0.0f;
        for (int c = lane; c < cols; c += 32) {
            float v = fabsf(amoe_bf16_bits_to_f32(src_row[c]));
            amax = amoe_amax_reduce(amax, v);
        }
        amax = amoe_warp_amax_nan(amax);
        float scale = amoe_compute_fp8_scale(amax);
        int bad = ((amoe_f32_to_bits(scale) & 0x7fffffffu) > 0x7f800000u);
        if (lane == 0) *dst_scale = scale;
        for (int c = lane; c < cols; c += 32) {
            dst_row[c] = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(amoe_bf16_bits_to_f32(src_row[c]), scale));
        }
    } else {
        int nblk = cols >> 7;
        for (int b = 0; b < nblk; ++b) {
            int base = b << 7;
            float v0 = amoe_bf16_bits_to_f32(src_row[base + lane]);
            float v1 = amoe_bf16_bits_to_f32(src_row[base + lane + 32]);
            float v2 = amoe_bf16_bits_to_f32(src_row[base + lane + 64]);
            float v3 = amoe_bf16_bits_to_f32(src_row[base + lane + 96]);
            float amax = amoe_amax_reduce(amoe_amax_reduce(fabsf(v0), fabsf(v1)),
                                          amoe_amax_reduce(fabsf(v2), fabsf(v3)));
            amax = amoe_warp_amax_nan(amax);
            float scale = amoe_compute_fp8_scale(amax);
            int bad = ((amoe_f32_to_bits(scale) & 0x7fffffffu) > 0x7f800000u);
            if (lane == 0) dst_scale[b] = scale;
            dst_row[base + lane]      = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(v0, scale));
            dst_row[base + lane + 32] = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(v1, scale));
            dst_row[base + lane + 64] = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(v2, scale));
            dst_row[base + lane + 96] = bad ? 0x7Fu : amoe_f32_to_e4m3_dev(amoe_fdiv_rn(v3, scale));
        }
    }
}

/* Quantize dense [rows, cols] BF16 -> FP8 (used for decode X_fp8_tok & shared X). */
static __global__ void amoe_quant_dense_bf16_to_fp8_kernel(
    const uint16_t *__restrict__ x, uint8_t *__restrict__ out_fp8, float *__restrict__ out_scale,
    int32_t rows, int32_t cols, int32_t block_128) {
    int32_t r = (int32_t)((blockIdx.x * blockDim.x + threadIdx.x) >> 5);
    if (r >= rows) return;
    int32_t s_stride = block_128 ? (cols >> 7) : 1;
    amoe_quant_row_fp8(x + (size_t)r * cols, cols, out_fp8 + (size_t)r * cols,
                       out_scale + (size_t)r * s_stride, block_128);
}

/* Real-row-predicated per-token quantization of padded inter[P, I] -> inter_fp8 + s_inter. */
static __global__ void amoe_quant_fp8_per_token_kernel(
    const uint16_t *__restrict__ inter, const int32_t *__restrict__ counts,
    const int32_t *__restrict__ padded_offsets, const uint64_t *__restrict__ tile_map,
    const int32_t *__restrict__ tile_offsets, uint8_t *__restrict__ inter_fp8,
    float *__restrict__ s_inter, int32_t E, int32_t I, int32_t TM) {
    int32_t total_tiles = tile_offsets[E];
    int32_t warp_id = (int32_t)((blockIdx.x * blockDim.x + threadIdx.x) >> 5);
    int32_t lane = threadIdx.x & 31;
    int32_t total_rows = total_tiles * TM;
    for (int32_t g_row = warp_id; g_row < total_rows; g_row += (int32_t)((gridDim.x * blockDim.x) >> 5)) {
        int32_t tid = g_row / TM;
        int32_t local_r = g_row % TM;
        uint64_t entry = tile_map[tid];
        int32_t e = (int32_t)(entry >> 32);
        int32_t r = (int32_t)(entry & 0xFFFFFFFFu) * TM + local_r;
        int32_t p_row = padded_offsets[e] + r;
        if (r < counts[e]) {
            amoe_quant_row_fp8(inter + (size_t)p_row * I, I,
                               inter_fp8 + (size_t)p_row * I, s_inter + p_row, 0);
        } else {
            if (lane == 0) s_inter[p_row] = 1.0f;
            uint8_t *dst = inter_fp8 + (size_t)p_row * I;
            for (int c = lane; c < I; c += 32) dst[c] = 0u;
        }
    }
}

#endif /* AMOE_COMMON_CUH */
