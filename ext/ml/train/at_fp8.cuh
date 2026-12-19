#ifndef ALIEN_TRAIN_FP8_CUH
#define ALIEN_TRAIN_FP8_CUH

#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <cuda_fp8.h>
#include <stdint.h>
#include <math.h>

#include "at_kernels.cuh"

namespace at_fp8 {

static constexpr float AT_FP8_E4M3_MAX = 448.0f;
static constexpr float AT_FP8_E5M2_MAX = 57344.0f;
static constexpr float AT_FP8_AMAX_EPS = 1e-12f;

/* Scalar amax/inv_scale slot indices inside the per-step scratch tail of off_fp8_scales */
static constexpr int AT_FP8_SLOT_XNORM1_0 = 0;
static constexpr int AT_FP8_SLOT_XNORM1_1 = 1;
static constexpr int AT_FP8_SLOT_ATTN_O   = 2;
static constexpr int AT_FP8_SLOT_XNORM2   = 3;
static constexpr int AT_FP8_SLOT_ACT      = 4;
static constexpr int AT_FP8_SLOT_DY_DOWN  = 5;
static constexpr int AT_FP8_SLOT_DY_GU    = 6;
static constexpr int AT_FP8_SLOT_DY_O     = 7;
static constexpr int AT_FP8_SLOT_DY_QKV   = 8;
static constexpr int AT_FP8_NUM_SCRATCH_SLOTS = 16;

/* Non-negative finite float -> IEEE-754 unsigned bit-order atomicMax.
 * Any NaN or Inf forces +Inf (0x7f800000u) so downstream quantizers both set
 * state->found_nonfinite directly AND emit qNaN inv_scale (zero silent NaN masking). */
static __device__ __forceinline__ float at_abs_prop_nonfinite(float v) {
    return isfinite(v) ? fabsf(v) : INFINITY;
}

static __device__ __forceinline__ float warp_reduce_max_nonneg(float v) {
    #pragma unroll
    for (int off = 16; off >= 1; off >>= 1) {
        float o = __shfl_xor_sync(0xffffffffu, v, off);
        v = (v >= o) ? v : o;
    }
    return v;
}

static __device__ __forceinline__ void atomic_max_nonneg_f32(float *addr, float v) {
    if (v <= 0.0f) return;
    const uint32_t bits = isfinite(v) ? __float_as_uint(v) : 0x7f800000u;
    atomicMax(reinterpret_cast<uint32_t *>(addr), bits);
}

/* Intra-CTA reduction to at most 1 race-free global atomicMax per CTA.
 * Trailing __syncthreads() prevents WAR hazards when called back-to-back in one kernel. */
static __device__ __forceinline__ void block_reduce_atomic_max_f32(float *d_amax, float local_max) {
    local_max = warp_reduce_max_nonneg(local_max);
    __shared__ float smem_max[8];
    const int lane = (int)threadIdx.x & 31;
    const int warp = (int)threadIdx.x >> 5;
    if (lane == 0) smem_max[warp] = local_max;
    __syncthreads();
    if (warp == 0) {
        float bmax = (lane < 8) ? smem_max[lane] : 0.0f;
        bmax = warp_reduce_max_nonneg(bmax);
        if (lane == 0) atomic_max_nonneg_f32(d_amax, bmax);
    }
    __syncthreads();
}

/* Dynamic per-tensor scale pair matching torchao Float8LinearConfig(TENSORWISE):
 * - non-finite amax -> scale=0, inv_scale=qNaN (caller also flags state->found_nonfinite)
 * - exact zero tensor -> scale=1, inv_scale=1
 * - nonzero finite -> denom = fmaxf(amax, AT_FP8_AMAX_EPS), scale = fp8_max / denom, inv_scale = denom / fp8_max */
static __device__ __forceinline__ void compute_scale_pair(
    float amax, float fp8_max, float *out_scale, float *out_inv_scale
) {
    if (!isfinite(amax)) {
        *out_scale = 0.0f;
        *out_inv_scale = __int_as_float(0x7fc00000); /* qNaN */
    } else if (amax == 0.0f) {
        *out_scale = 1.0f;
        *out_inv_scale = 1.0f;
    } else {
        const float denom = fmaxf(amax, AT_FP8_AMAX_EPS);
        *out_scale = fp8_max / denom;
        *out_inv_scale = denom / fp8_max;
    }
}

template <int IS_E5M2>
static __device__ __forceinline__ uint16_t cvt_f32x2_to_fp8x2(float a, float b) {
    constexpr float mx = IS_E5M2 ? AT_FP8_E5M2_MAX : AT_FP8_E4M3_MAX;
    const float ca = fminf(fmaxf(a, -mx), mx);
    const float cb = fminf(fmaxf(b, -mx), mx);
    return (uint16_t)__nv_cvt_float2_to_fp8x2(
        make_float2(ca, cb), __NV_SATFINITE, IS_E5M2 ? __NV_E5M2 : __NV_E4M3);
}

template <int IS_E5M2>
static __device__ __forceinline__ uint8_t cvt_f32_to_fp8(float a) {
    constexpr float mx = IS_E5M2 ? AT_FP8_E5M2_MAX : AT_FP8_E4M3_MAX;
    const float ca = fminf(fmaxf(a, -mx), mx);
    return (uint8_t)__nv_cvt_float_to_fp8(ca, __NV_SATFINITE, IS_E5M2 ? __NV_E5M2 : __NV_E4M3);
}

template <int IS_E5M2>
static __device__ __forceinline__ uint2 f8_scale_to_fp8_u2(const float f[8], float scale) {
    uint16_t p0 = cvt_f32x2_to_fp8x2<IS_E5M2>(f[0] * scale, f[1] * scale);
    uint16_t p1 = cvt_f32x2_to_fp8x2<IS_E5M2>(f[2] * scale, f[3] * scale);
    uint16_t p2 = cvt_f32x2_to_fp8x2<IS_E5M2>(f[4] * scale, f[5] * scale);
    uint16_t p3 = cvt_f32x2_to_fp8x2<IS_E5M2>(f[6] * scale, f[7] * scale);
    uint2 out;
    out.x = (uint32_t)p0 | ((uint32_t)p1 << 16);
    out.y = (uint32_t)p2 | ((uint32_t)p3 << 16);
    return out;
}

/* Zero a contiguous range of float amax slots (1 warp, < 1 us, CUDA-Graph safe). */
extern "C" __global__ void __launch_bounds__(32)
k_fp8_zero_f32(float *__restrict__ dst, int count) {
    for (int i = (int)threadIdx.x; i < count; i += 32) {
        dst[i] = 0.0f;
    }
}

/* Vectorized 16-byte BF16 absmax reduction (d_amax must be zeroed beforehand). */
extern "C" __global__ void __launch_bounds__(256)
k_fp8_reduce_amax_bf16(
    const __nv_bfloat16 *__restrict__ src,
    float *__restrict__ d_amax,
    uint64_t numel
) {
    const uint64_t n8 = numel >> 3;
    const uint4 *src4 = reinterpret_cast<const uint4 *>(src);
    const uint64_t stride = (uint64_t)gridDim.x * (uint64_t)blockDim.x;
    uint64_t idx = (uint64_t)blockIdx.x * (uint64_t)blockDim.x + (uint64_t)threadIdx.x;

    float local_max = 0.0f;
    for (; idx < n8; idx += stride) {
        float f[8];
        at_kern::bf16_u4_to_f8(src4[idx], f);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            float av = at_abs_prop_nonfinite(f[k]);
            local_max = (local_max >= av) ? local_max : av;
        }
    }
    const uint64_t tail_base = n8 << 3;
    for (uint64_t t = tail_base + (uint64_t)blockIdx.x * (uint64_t)blockDim.x + (uint64_t)threadIdx.x;
         t < numel; t += stride) {
        float av = at_abs_prop_nonfinite(__bfloat162float(src[t]));
        local_max = (local_max >= av) ? local_max : av;
    }

    block_reduce_atomic_max_f32(d_amax, local_max);
}

/* Vectorized 1-pass dynamic quantization: reads BF16[numel] + *d_amax -> writes FP8[numel] & *d_inv_scale.
 * Directly flags state->found_nonfinite on non-finite amax so rollback never relies on downstream NaN survival. */
template <int IS_E5M2>
__global__ void __launch_bounds__(256)
k_fp8_quant_1d(
    const __nv_bfloat16 *__restrict__ src,
    uint8_t *__restrict__ dst,
    const float *__restrict__ d_amax,
    float *__restrict__ d_inv_scale,
    at_kern::AtOptimStepState *state_or_null,
    uint64_t numel
) {
    constexpr float fp8_max = IS_E5M2 ? AT_FP8_E5M2_MAX : AT_FP8_E4M3_MAX;
    const float amax = *d_amax;
    float scale = 1.0f, inv_scale = 1.0f;
    compute_scale_pair(amax, fp8_max, &scale, &inv_scale);
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        *d_inv_scale = inv_scale;
        if (state_or_null && !isfinite(amax)) {
            atomicExch(&state_or_null->found_nonfinite, 1u);
        }
    }

    const uint64_t n8 = numel >> 3;
    const uint4 *src4 = reinterpret_cast<const uint4 *>(src);
    uint2 *dst2 = reinterpret_cast<uint2 *>(dst);
    const uint64_t stride = (uint64_t)gridDim.x * (uint64_t)blockDim.x;
    for (uint64_t i = (uint64_t)blockIdx.x * (uint64_t)blockDim.x + (uint64_t)threadIdx.x;
         i < n8; i += stride) {
        float f[8];
        at_kern::bf16_u4_to_f8(src4[i], f);
        dst2[i] = f8_scale_to_fp8_u2<IS_E5M2>(f, scale);
    }
    const uint64_t tail_base = n8 << 3;
    for (uint64_t t = tail_base + (uint64_t)blockIdx.x * (uint64_t)blockDim.x + (uint64_t)threadIdx.x;
         t < numel; t += stride) {
        dst[t] = cvt_f32_to_fp8<IS_E5M2>(__bfloat162float(src[t]) * scale);
    }
}

/* 64x64 tiled BF16[rows, cols] -> FP8_T[cols, rows] (+ optional FP8[rows, cols]).
 * Uses bounded 1D grid-stride over 64x64 tiles (uint64_t tile indexing -> never hits 65535 gridDim.y cap),
 * explicitly word-aligned shared storage uint32_t sm_w[64][17] (XOR-swizzled column word index for conflict-free
 * 32-bit word loads/stores). Requires rows % 16 == 0 and cols % 16 == 0 (enforced by at_validate_config). */
template <int IS_E5M2, int WRITE_ROWMAJOR>
__global__ void __launch_bounds__(256)
k_fp8_transpose_quant(
    const __nv_bfloat16 *__restrict__ src,
    uint8_t *__restrict__ dst_rowmajor,
    uint8_t *__restrict__ dst_transposed,
    const float *__restrict__ d_amax,
    float *__restrict__ d_inv_scale,
    at_kern::AtOptimStepState *state_or_null,
    int rows, int cols
) {
    constexpr float fp8_max = IS_E5M2 ? AT_FP8_E5M2_MAX : AT_FP8_E4M3_MAX;
    const float amax = *d_amax;
    float scale = 1.0f, inv_scale = 1.0f;
    compute_scale_pair(amax, fp8_max, &scale, &inv_scale);
    if (blockIdx.x == 0 && threadIdx.x == 0) {
        *d_inv_scale = inv_scale;
        if (state_or_null && !isfinite(amax)) {
            atomicExch(&state_or_null->found_nonfinite, 1u);
        }
    }

    __shared__ uint32_t sm_w[64][17]; /* 64 rows x 16 uint32 words (= 64 bytes/row), +1 word padding */
    const int tid = (int)threadIdx.x;
    const int lc8 = tid & 7;      /* 0..7 -> 8-byte chunks along cols (2 uint32 words each) */
    const int lr0 = tid >> 3;     /* 0..31 */
    const int tc4 = tid & 15;     /* 0..15 -> 4-row chunks along output cols (original rows) */
    const int tr0 = tid >> 4;     /* 0..15 */

    const uint64_t tiles_x = ((uint64_t)cols + 63ULL) / 64ULL;
    const uint64_t tiles_y = ((uint64_t)rows + 63ULL) / 64ULL;
    const uint64_t total_tiles = tiles_x * tiles_y;

    for (uint64_t tile_idx = (uint64_t)blockIdx.x; tile_idx < total_tiles; tile_idx += (uint64_t)gridDim.x) {
        const uint64_t ty = tile_idx / tiles_x;
        const uint64_t tx = tile_idx - ty * tiles_x;
        const int tile_r = (int)(ty * 64ULL);
        const int tile_c = (int)(tx * 64ULL);
        const int g_col = tile_c + (lc8 << 3);

        #pragma unroll
        for (int pass = 0; pass < 2; ++pass) {
            const int lr = lr0 + pass * 32;
            const int g_row = tile_r + lr;
            if (g_row < rows && g_col < cols) {
                const uint64_t off = (uint64_t)g_row * (uint64_t)cols + (uint64_t)g_col;
                uint4 xv = *reinterpret_cast<const uint4 *>(src + off);
                float f[8];
                at_kern::bf16_u4_to_f8(xv, f);
                uint2 q = f8_scale_to_fp8_u2<IS_E5M2>(f, scale);
                if (WRITE_ROWMAJOR) {
                    *reinterpret_cast<uint2 *>(dst_rowmajor + off) = q;
                }
                const int wcol = (lc8 << 1) ^ ((lr & 7) << 1);
                sm_w[lr][wcol]     = q.x;
                sm_w[lr][wcol + 1] = q.y;
            }
        }
        __syncthreads();

        const int out_col = tile_r + (tc4 << 2);
        const int sr = tc4 << 2;
        #pragma unroll
        for (int pass = 0; pass < 4; ++pass) {
            const int tr = tr0 + pass * 16;
            const int out_row = tile_c + tr;
            if (out_row < cols && out_col < rows) {
                const int widx = tr >> 2;
                const int shift = (tr & 3) << 3;
                const uint32_t b0 = (sm_w[sr + 0][widx ^ (((sr + 0) & 7) << 1)] >> shift) & 0xffu;
                const uint32_t b1 = (sm_w[sr + 1][widx ^ (((sr + 1) & 7) << 1)] >> shift) & 0xffu;
                const uint32_t b2 = (sm_w[sr + 2][widx ^ (((sr + 2) & 7) << 1)] >> shift) & 0xffu;
                const uint32_t b3 = (sm_w[sr + 3][widx ^ (((sr + 3) & 7) << 1)] >> shift) & 0xffu;
                const uint32_t packed = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24);
                *reinterpret_cast<uint32_t *>(
                    dst_transposed + (uint64_t)out_row * (uint64_t)rows + (uint64_t)out_col) = packed;
            }
        }
        __syncthreads();
    }
}

/* ============================================================================
 * Fused Producer Epilogue Amax Kernels (Eliminate Separate Amax HBM Read Pass)
 * Compute exact BF16 outputs bit-identical to at_kernels.cuh while recording
 * exact post-rounding BF16 absmax via 1 CTA-reduced atomicMax into *d_amax.
 * ============================================================================ */

extern "C" __global__ void __launch_bounds__(256)
k_fp8_rmsnorm_fwd_amax(
    const __nv_bfloat16 *__restrict__ x,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ y,
    float *__restrict__ inv_rms,
    float *__restrict__ d_amax,
    int M, int H, float eps
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const __nv_bfloat16 *xr = x + (uint64_t)row * (uint64_t)H;
    __nv_bfloat16 *yr = y + (uint64_t)row * (uint64_t)H;
    float local_max = 0.0f;

    if ((H & 7) == 0 && H <= 4096) {
        const int H8 = H >> 3;
        const uint4 *xr4 = reinterpret_cast<const uint4 *>(xr);
        const uint4 *gr4 = reinterpret_cast<const uint4 *>(gamma);
        uint4 *yr4 = reinterpret_cast<uint4 *>(yr);
        const int tid = (int)threadIdx.x;
        uint4 xv0 = make_uint4(0, 0, 0, 0), xv1 = make_uint4(0, 0, 0, 0);
        float sum_sq = 0.0f;
        if (tid < H8) {
            xv0 = xr4[tid];
            float f[8];
            at_kern::bf16_u4_to_f8(xv0, f);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += f[k] * f[k];
        }
        if (tid + 256 < H8) {
            xv1 = xr4[tid + 256];
            float f[8];
            at_kern::bf16_u4_to_f8(xv1, f);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += f[k] * f[k];
        }
        sum_sq = at_kern::block_reduce_sum_f32(sum_sq);
        const float inv = rsqrtf(sum_sq / (float)H + eps);
        if (tid == 0) inv_rms[row] = inv;
        if (tid < H8) {
            float fx[8], fg[8], fy[8];
            at_kern::bf16_u4_to_f8(xv0, fx);
            at_kern::bf16_u4_to_f8(gr4[tid], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fx[k] * inv * fg[k];
            uint4 yv = at_kern::f8_to_bf16_u4(fy);
            yr4[tid] = yv;
            at_kern::bf16_u4_to_f8(yv, fy);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float av = at_abs_prop_nonfinite(fy[k]);
                local_max = (local_max >= av) ? local_max : av;
            }
        }
        if (tid + 256 < H8) {
            float fx[8], fg[8], fy[8];
            at_kern::bf16_u4_to_f8(xv1, fx);
            at_kern::bf16_u4_to_f8(gr4[tid + 256], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fx[k] * inv * fg[k];
            uint4 yv = at_kern::f8_to_bf16_u4(fy);
            yr4[tid + 256] = yv;
            at_kern::bf16_u4_to_f8(yv, fy);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float av = at_abs_prop_nonfinite(fy[k]);
                local_max = (local_max >= av) ? local_max : av;
            }
        }
    } else {
        float sum_sq = 0.0f;
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
            float v = __bfloat162float(xr[i]);
            sum_sq += v * v;
        }
        sum_sq = at_kern::block_reduce_sum_f32(sum_sq);
        const float inv = rsqrtf(sum_sq / (float)H + eps);
        if (threadIdx.x == 0) inv_rms[row] = inv;
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
            __nv_bfloat16 yv = __float2bfloat16(__bfloat162float(xr[i]) * inv * __bfloat162float(gamma[i]));
            yr[i] = yv;
            float av = at_abs_prop_nonfinite(__bfloat162float(yv));
            local_max = (local_max >= av) ? local_max : av;
        }
    }
    block_reduce_atomic_max_f32(d_amax, local_max);
}

extern "C" __global__ void __launch_bounds__(256)
k_fp8_add_rmsnorm_fwd_amax(
    const __nv_bfloat16 *__restrict__ x_in,
    const __nv_bfloat16 *__restrict__ proj,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ x_mid,
    __nv_bfloat16 *__restrict__ x_norm,
    float *__restrict__ inv_rms,
    float *__restrict__ d_amax,
    int M, int H, float eps
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const uint64_t off = (uint64_t)row * (uint64_t)H;
    const __nv_bfloat16 *a = x_in + off;
    const __nv_bfloat16 *b = proj + off;
    __nv_bfloat16 *m = x_mid + off;
    __nv_bfloat16 *yn = x_norm + off;
    float local_max = 0.0f;

    if ((H & 7) == 0 && H <= 4096) {
        const int H8 = H >> 3;
        const uint4 *a4 = reinterpret_cast<const uint4 *>(a);
        const uint4 *b4 = reinterpret_cast<const uint4 *>(b);
        const uint4 *g4 = reinterpret_cast<const uint4 *>(gamma);
        uint4 *m4 = reinterpret_cast<uint4 *>(m);
        uint4 *yn4 = reinterpret_cast<uint4 *>(yn);
        const int tid = (int)threadIdx.x;
        uint4 mv0 = make_uint4(0, 0, 0, 0), mv1 = make_uint4(0, 0, 0, 0);
        float sum_sq = 0.0f;
        if (tid < H8) {
            float fa[8], fb[8], fm[8];
            at_kern::bf16_u4_to_f8(a4[tid], fa);
            at_kern::bf16_u4_to_f8(b4[tid], fb);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fm[k] = fa[k] + fb[k];
            mv0 = at_kern::f8_to_bf16_u4(fm);
            m4[tid] = mv0;
            at_kern::bf16_u4_to_f8(mv0, fm);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += fm[k] * fm[k];
        }
        if (tid + 256 < H8) {
            float fa[8], fb[8], fm[8];
            at_kern::bf16_u4_to_f8(a4[tid + 256], fa);
            at_kern::bf16_u4_to_f8(b4[tid + 256], fb);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fm[k] = fa[k] + fb[k];
            mv1 = at_kern::f8_to_bf16_u4(fm);
            m4[tid + 256] = mv1;
            at_kern::bf16_u4_to_f8(mv1, fm);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += fm[k] * fm[k];
        }
        sum_sq = at_kern::block_reduce_sum_f32(sum_sq);
        const float inv = rsqrtf(sum_sq / (float)H + eps);
        if (tid == 0) inv_rms[row] = inv;
        if (tid < H8) {
            float fm[8], fg[8], fy[8];
            at_kern::bf16_u4_to_f8(mv0, fm);
            at_kern::bf16_u4_to_f8(g4[tid], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fm[k] * inv * fg[k];
            uint4 yv = at_kern::f8_to_bf16_u4(fy);
            yn4[tid] = yv;
            at_kern::bf16_u4_to_f8(yv, fy);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float av = at_abs_prop_nonfinite(fy[k]);
                local_max = (local_max >= av) ? local_max : av;
            }
        }
        if (tid + 256 < H8) {
            float fm[8], fg[8], fy[8];
            at_kern::bf16_u4_to_f8(mv1, fm);
            at_kern::bf16_u4_to_f8(g4[tid + 256], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fm[k] * inv * fg[k];
            uint4 yv = at_kern::f8_to_bf16_u4(fy);
            yn4[tid + 256] = yv;
            at_kern::bf16_u4_to_f8(yv, fy);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                float av = at_abs_prop_nonfinite(fy[k]);
                local_max = (local_max >= av) ? local_max : av;
            }
        }
    } else {
        float sum_sq = 0.0f;
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
            __nv_bfloat16 mv = __float2bfloat16(__bfloat162float(a[i]) + __bfloat162float(b[i]));
            m[i] = mv;
            float vf = __bfloat162float(mv);
            sum_sq += vf * vf;
        }
        sum_sq = at_kern::block_reduce_sum_f32(sum_sq);
        const float inv = rsqrtf(sum_sq / (float)H + eps);
        if (threadIdx.x == 0) inv_rms[row] = inv;
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
            __nv_bfloat16 yv = __float2bfloat16(__bfloat162float(m[i]) * inv * __bfloat162float(gamma[i]));
            yn[i] = yv;
            float av = at_abs_prop_nonfinite(__bfloat162float(yv));
            local_max = (local_max >= av) ? local_max : av;
        }
    }
    block_reduce_atomic_max_f32(d_amax, local_max);
}

extern "C" __global__ void __launch_bounds__(256)
k_fp8_swiglu_fwd_amax(
    const __nv_bfloat16 *__restrict__ gu,
    __nv_bfloat16 *__restrict__ act,
    float *__restrict__ d_amax_act,
    int M, int I
) {
    const int row = (int)blockIdx.x;
    const int col8 = (int)blockIdx.y * (int)blockDim.x + (int)threadIdx.x;
    const int I8 = I >> 3;
    float local_max = 0.0f;
    if (row < M && col8 < I8) {
        const uint64_t gu_off8 = (uint64_t)row * (uint64_t)(2 * I8);
        const uint4 *gu4 = reinterpret_cast<const uint4 *>(gu);
        uint4 *act4 = reinterpret_cast<uint4 *>(act);
        float fg[8], fu[8], fo[8];
        at_kern::bf16_u4_to_f8(gu4[gu_off8 + col8], fg);
        at_kern::bf16_u4_to_f8(gu4[gu_off8 + I8 + col8], fu);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            const float sig = __fdividef(1.0f, 1.0f + __expf(-fg[k]));
            fo[k] = fg[k] * sig * fu[k];
        }
        uint4 av = at_kern::f8_to_bf16_u4(fo);
        act4[(uint64_t)row * (uint64_t)I8 + col8] = av;
        at_kern::bf16_u4_to_f8(av, fo);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            float m = at_abs_prop_nonfinite(fo[k]);
            local_max = (local_max >= m) ? local_max : m;
        }
    }
    block_reduce_atomic_max_f32(d_amax_act, local_max);
}

extern "C" __global__ void __launch_bounds__(256)
k_fp8_swiglu_bwd_amax(
    const __nv_bfloat16 *__restrict__ gu,
    const __nv_bfloat16 *__restrict__ d_act,
    __nv_bfloat16 *__restrict__ dgu,
    __nv_bfloat16 *__restrict__ act_out,
    float *__restrict__ d_amax_dgu,
    float *__restrict__ d_amax_act,
    int M, int I
) {
    const int row = (int)blockIdx.x;
    const int col8 = (int)blockIdx.y * (int)blockDim.x + (int)threadIdx.x;
    const int I8 = I >> 3;
    float max_dgu = 0.0f;
    float max_act = 0.0f;
    if (row < M && col8 < I8) {
        const uint64_t gu_off8 = (uint64_t)row * (uint64_t)(2 * I8);
        const uint4 *gu4 = reinterpret_cast<const uint4 *>(gu);
        const uint4 *da4 = reinterpret_cast<const uint4 *>(d_act);
        uint4 *dgu4 = reinterpret_cast<uint4 *>(dgu);
        float fg[8], fu[8], fda[8], fdg[8], fdu[8], fact[8];
        at_kern::bf16_u4_to_f8(gu4[gu_off8 + col8], fg);
        at_kern::bf16_u4_to_f8(gu4[gu_off8 + I8 + col8], fu);
        at_kern::bf16_u4_to_f8(da4[(uint64_t)row * (uint64_t)I8 + col8], fda);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            const float sig = __fdividef(1.0f, 1.0f + __expf(-fg[k]));
            const float silu_g = fg[k] * sig;
            const float d_silu = sig * (1.0f + fg[k] * (1.0f - sig));
            fdg[k] = fda[k] * fu[k] * d_silu;
            fdu[k] = fda[k] * silu_g;
            if (act_out) fact[k] = silu_g * fu[k];
        }
        uint4 vg = at_kern::f8_to_bf16_u4(fdg);
        uint4 vu = at_kern::f8_to_bf16_u4(fdu);
        dgu4[gu_off8 + col8] = vg;
        dgu4[gu_off8 + I8 + col8] = vu;
        at_kern::bf16_u4_to_f8(vg, fdg);
        at_kern::bf16_u4_to_f8(vu, fdu);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            float mg = at_abs_prop_nonfinite(fdg[k]);
            float mu = at_abs_prop_nonfinite(fdu[k]);
            max_dgu = (max_dgu >= mg) ? max_dgu : mg;
            max_dgu = (max_dgu >= mu) ? max_dgu : mu;
        }
        if (act_out) {
            uint4 va = at_kern::f8_to_bf16_u4(fact);
            reinterpret_cast<uint4 *>(act_out)[(uint64_t)row * (uint64_t)I8 + col8] = va;
            if (d_amax_act) {
                at_kern::bf16_u4_to_f8(va, fact);
                #pragma unroll
                for (int k = 0; k < 8; ++k) {
                    float ma = at_abs_prop_nonfinite(fact[k]);
                    max_act = (max_act >= ma) ? max_act : ma;
                }
            }
        }
    }
    block_reduce_atomic_max_f32(d_amax_dgu, max_dgu);
    if (act_out && d_amax_act) {
        block_reduce_atomic_max_f32(d_amax_act, max_act);
    }
}

/* Host launch helpers */
static inline void launch_reduce_amax_bf16_nozero(
    const __nv_bfloat16 *src, float *d_amax, uint64_t numel, cudaStream_t stream
) {
    const uint64_t blocks = ((numel >> 3) + 255ULL) / 256ULL;
    const unsigned int grid = (unsigned int)((blocks > 528ULL) ? 528ULL : ((blocks < 1ULL) ? 1ULL : blocks));
    k_fp8_reduce_amax_bf16<<<grid, 256, 0, stream>>>(src, d_amax, numel);
}

static inline void launch_reduce_amax_bf16(
    const __nv_bfloat16 *src, float *d_amax, uint64_t numel, cudaStream_t stream
) {
    k_fp8_zero_f32<<<1, 32, 0, stream>>>(d_amax, 1);
    launch_reduce_amax_bf16_nozero(src, d_amax, numel, stream);
}

template <int IS_E5M2>
static inline void launch_quant_1d(
    const __nv_bfloat16 *src, uint8_t *dst, const float *d_amax, float *d_inv_scale,
    at_kern::AtOptimStepState *state_or_null, uint64_t numel, cudaStream_t stream
) {
    const uint64_t blocks = ((numel >> 3) + 255ULL) / 256ULL;
    const unsigned int grid = (unsigned int)((blocks > 1056ULL) ? 1056ULL : ((blocks < 1ULL) ? 1ULL : blocks));
    k_fp8_quant_1d<IS_E5M2><<<grid, 256, 0, stream>>>(src, dst, d_amax, d_inv_scale, state_or_null, numel);
}

template <int IS_E5M2, int WRITE_ROWMAJOR>
static inline void launch_transpose_quant(
    const __nv_bfloat16 *src, uint8_t *dst_rowmajor, uint8_t *dst_transposed,
    const float *d_amax, float *d_inv_scale, at_kern::AtOptimStepState *state_or_null,
    int rows, int cols, cudaStream_t stream
) {
    const uint64_t tx = ((uint64_t)cols + 63ULL) / 64ULL;
    const uint64_t ty = ((uint64_t)rows + 63ULL) / 64ULL;
    const uint64_t total = tx * ty;
    const unsigned int grid = (unsigned int)((total > 1056ULL) ? 1056ULL : ((total < 1ULL) ? 1ULL : total));
    k_fp8_transpose_quant<IS_E5M2, WRITE_ROWMAJOR><<<grid, 256, 0, stream>>>(
        src, dst_rowmajor, dst_transposed, d_amax, d_inv_scale, state_or_null, rows, cols);
}

} /* namespace at_fp8 */

#endif /* ALIEN_TRAIN_FP8_CUH */
