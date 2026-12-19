#ifndef ALIEN_TRAIN_KERNELS_CUH
#define ALIEN_TRAIN_KERNELS_CUH

#include "alien_train_cuda.h"

#include <cuda_runtime.h>
#include <cuda_bf16.h>
#include <stdint.h>
#include <math.h>

namespace at_kern {

static constexpr float AT_BF16_MAX = 3.38953139e38f;

struct __align__(64) AtInputScalars {
    float    lr;
    float    inv_window_valid;
    uint64_t window_id;
    uint64_t valid_tokens_total;
    uint32_t reset_window;
    uint32_t _pad;
};
static_assert(alignof(AtInputScalars) <= 64, "AtInputScalars alignment must be <= 64");

struct __align__(64) AtOptimScalars {
    float    lr;
    float    _pad0;
    uint64_t window_id;
    uint64_t valid_tokens_total;
};

struct __align__(64) AtOptimStepState {
    uint64_t step;
    double   b1_pow;
    double   b2_pow;
    uint64_t cand_step;
    double   cand_b1_pow;
    double   cand_b2_pow;
    float    clip_coef;
    float    cand_bc1_f32;
    float    cand_inv_sqrt_bc2_f32;
    uint32_t found_nonfinite;
    uint32_t bounds_valid;
    uint32_t next_bounds_ready;
    uint32_t cert_fast_pass;
    uint32_t bound_w_bits;
    uint32_t bound_m_bits;
    uint32_t bound_v_bits;
    uint32_t next_w_bits;
    uint32_t next_m_bits;
    uint32_t next_v_bits;
    uint32_t _pad;
};

struct __align__(64) AtDeviceOutputSlot {
    double   loss;
    double   z_loss;
    double   kl_mean;
    double   clip_frac;
    double   grad_norm;
    uint64_t window_id;
    uint64_t optim_step;
    uint64_t valid_tokens;
    uint32_t found_nonfinite;
    uint32_t step_skipped;
    uint32_t metrics_valid;
    uint32_t _pad;
};

/* ============================================================================
 * 1. Window Reset Helper (runs at start of microbatch 0)
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(32)
k_reset_window_state(double *d_window_accum, AtOptimStepState *state) {
    int tid = (int)threadIdx.x;
    if (tid < 8) d_window_accum[tid] = 0.0;
    if (tid == 0) state->found_nonfinite = 0u;
}

extern "C" __global__ void __launch_bounds__(32)
k_init_optim_state(AtOptimStepState *state) {
    if (threadIdx.x == 0) {
        state->step = 0ULL;
        state->b1_pow = 1.0;
        state->b2_pow = 1.0;
        state->cand_step = 0ULL;
        state->cand_b1_pow = 1.0;
        state->cand_b2_pow = 1.0;
        state->clip_coef = 1.0f;
        state->cand_bc1_f32 = 1.0f;
        state->cand_inv_sqrt_bc2_f32 = 1.0f;
        state->found_nonfinite = 0u;
        state->bounds_valid = 0u;
        state->next_bounds_ready = 0u;
        state->cert_fast_pass = 0u;
        state->bound_w_bits = 0u;
        state->bound_m_bits = 0u;
        state->bound_v_bits = 0u;
        state->next_w_bits = 0u;
        state->next_m_bits = 0u;
        state->next_v_bits = 0u;
        state->_pad = 0u;
    }
}

extern "C" __global__ void __launch_bounds__(32)
k_invalidate_optim_bounds(AtOptimStepState *state) {
    if (threadIdx.x == 0) {
        state->bounds_valid = 0u;
        state->next_bounds_ready = 0u;
        state->cert_fast_pass = 0u;
    }
}

/* ============================================================================
 * 2. Embedding Forward & Backward (Fast Atomic + Deterministic Sorted)
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(256)
k_embed_fwd(
    const int32_t *__restrict__ input_ids,
    const __nv_bfloat16 *__restrict__ w_emb,
    __nv_bfloat16 *__restrict__ out_h0,
    int M, int H
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const int tok = input_ids[row];
    const uint4 *src = reinterpret_cast<const uint4 *>(w_emb + (uint64_t)tok * (uint64_t)H);
    uint4 *dst = reinterpret_cast<uint4 *>(out_h0 + (uint64_t)row * (uint64_t)H);
    const int vec_h = H >> 3; /* 8 bf16 per uint4; H % 8 == 0 guaranteed */
    for (int i = (int)threadIdx.x; i < vec_h; i += (int)blockDim.x) {
        dst[i] = src[i];
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_embed_bwd_atomic(
    const int32_t *__restrict__ input_ids,
    const __nv_bfloat16 *__restrict__ dh0,
    float *__restrict__ dw_emb,
    int M, int H
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const int tok = input_ids[row];
    const __nv_bfloat16 *src = dh0 + (uint64_t)row * (uint64_t)H;
    float *dst = dw_emb + (uint64_t)tok * (uint64_t)H;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        atomicAdd(dst + i, __bfloat162float(src[i]));
    }
}

/* Deterministic persistent fixed-grid (AT_EMBED_BWD_CTAS=256) sorted token runs */
extern "C" __global__ void __launch_bounds__(256)
k_embed_bwd_sorted(
    const int32_t *__restrict__ embed_runs,
    const __nv_bfloat16 *__restrict__ dh0,
    float *__restrict__ dw_emb,
    int H
) {
    const int n_unique = embed_runs[0];
    const int32_t *unique_tok = embed_runs + 1;
    const int32_t *run_offs = embed_runs + 1 + n_unique;
    const int32_t *sorted_pos = embed_runs + 2 + 2 * n_unique;

    for (int u = (int)blockIdx.x; u < n_unique; u += (int)gridDim.x) {
        const int tok = unique_tok[u];
        const int r0 = run_offs[u];
        const int r1 = run_offs[u + 1];
        float *dst = dw_emb + (uint64_t)tok * (uint64_t)H;
        for (int d = (int)threadIdx.x; d < H; d += (int)blockDim.x) {
            float acc = 0.0f;
            for (int r = r0; r < r1; ++r) {
                const int pos = sorted_pos[r];
                acc += __bfloat162float(dh0[(uint64_t)pos * (uint64_t)H + d]);
            }
            dst[d] += acc;
        }
    }
}

/* ============================================================================
 * 3. RMSNorm Forward, Reconstruct, Fused Add+RMSNorm, Residual Add, and Backward
 * ============================================================================ */
static __device__ __forceinline__ float block_reduce_sum_f32(float val) {
    __shared__ float warp_sums[16];
    __shared__ float block_total;
    const int lane = (int)threadIdx.x & 31;
    const int warp = (int)threadIdx.x >> 5;
    const int nwarps = (int)blockDim.x >> 5;
    val += __shfl_xor_sync(0xffffffffu, val, 16);
    val += __shfl_xor_sync(0xffffffffu, val, 8);
    val += __shfl_xor_sync(0xffffffffu, val, 4);
    val += __shfl_xor_sync(0xffffffffu, val, 2);
    val += __shfl_xor_sync(0xffffffffu, val, 1);
    __syncthreads();
    if (lane == 0) warp_sums[warp] = val;
    __syncthreads();
    if (warp == 0) {
        float total = (lane < nwarps) ? warp_sums[lane] : 0.0f;
        total += __shfl_xor_sync(0xffffffffu, total, 8);
        total += __shfl_xor_sync(0xffffffffu, total, 4);
        total += __shfl_xor_sync(0xffffffffu, total, 2);
        total += __shfl_xor_sync(0xffffffffu, total, 1);
        if (lane == 0) block_total = total;
    }
    __syncthreads();
    return block_total;
}

static __device__ __forceinline__ void bf16_u4_to_f8(uint4 u, float f[8]) {
    __nv_bfloat162 b0, b1, b2, b3;
    b0 = *reinterpret_cast<__nv_bfloat162 *>(&u.x);
    b1 = *reinterpret_cast<__nv_bfloat162 *>(&u.y);
    b2 = *reinterpret_cast<__nv_bfloat162 *>(&u.z);
    b3 = *reinterpret_cast<__nv_bfloat162 *>(&u.w);
    float2 p0 = __bfloat1622float2(b0);
    float2 p1 = __bfloat1622float2(b1);
    float2 p2 = __bfloat1622float2(b2);
    float2 p3 = __bfloat1622float2(b3);
    f[0] = p0.x; f[1] = p0.y; f[2] = p1.x; f[3] = p1.y;
    f[4] = p2.x; f[5] = p2.y; f[6] = p3.x; f[7] = p3.y;
}

static __device__ __forceinline__ uint4 f8_to_bf16_u4(const float f[8]) {
    __nv_bfloat162 b0 = __floats2bfloat162_rn(f[0], f[1]);
    __nv_bfloat162 b1 = __floats2bfloat162_rn(f[2], f[3]);
    __nv_bfloat162 b2 = __floats2bfloat162_rn(f[4], f[5]);
    __nv_bfloat162 b3 = __floats2bfloat162_rn(f[6], f[7]);
    uint4 u;
    u.x = *reinterpret_cast<unsigned int *>(&b0);
    u.y = *reinterpret_cast<unsigned int *>(&b1);
    u.z = *reinterpret_cast<unsigned int *>(&b2);
    u.w = *reinterpret_cast<unsigned int *>(&b3);
    return u;
}

extern "C" __global__ void __launch_bounds__(256)
k_rmsnorm_fwd(
    const __nv_bfloat16 *__restrict__ x,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ y,
    float *__restrict__ inv_rms,
    AtOptimStepState *state_or_null,
    int M, int H, float eps, int check_nonfinite
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const __nv_bfloat16 *xr = x + (uint64_t)row * (uint64_t)H;
    __nv_bfloat16 *yr = y + (uint64_t)row * (uint64_t)H;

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
            bf16_u4_to_f8(xv0, f);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += f[k] * f[k];
        }
        if (tid + 256 < H8) {
            xv1 = xr4[tid + 256];
            float f[8];
            bf16_u4_to_f8(xv1, f);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += f[k] * f[k];
        }
        sum_sq = block_reduce_sum_f32(sum_sq);
        if (check_nonfinite && tid == 0 && !isfinite(sum_sq)) {
            atomicExch(&state_or_null->found_nonfinite, 1u);
        }
        const float inv = rsqrtf(sum_sq / (float)H + eps);
        if (tid == 0) inv_rms[row] = inv;
        if (tid < H8) {
            float fx[8], fg[8], fy[8];
            bf16_u4_to_f8(xv0, fx);
            bf16_u4_to_f8(gr4[tid], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fx[k] * inv * fg[k];
            yr4[tid] = f8_to_bf16_u4(fy);
        }
        if (tid + 256 < H8) {
            float fx[8], fg[8], fy[8];
            bf16_u4_to_f8(xv1, fx);
            bf16_u4_to_f8(gr4[tid + 256], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fx[k] * inv * fg[k];
            yr4[tid + 256] = f8_to_bf16_u4(fy);
        }
        return;
    }

    float sum_sq = 0.0f;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        float v = __bfloat162float(xr[i]);
        sum_sq += v * v;
    }
    sum_sq = block_reduce_sum_f32(sum_sq);
    if (check_nonfinite && threadIdx.x == 0 && !isfinite(sum_sq)) {
        atomicExch(&state_or_null->found_nonfinite, 1u);
    }
    const float inv = rsqrtf(sum_sq / (float)H + eps);
    if (threadIdx.x == 0) inv_rms[row] = inv;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        float v = __bfloat162float(xr[i]) * inv * __bfloat162float(gamma[i]);
        yr[i] = __float2bfloat16(v);
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_rmsnorm_reconstruct(
    const __nv_bfloat16 *__restrict__ x,
    const float *__restrict__ inv_rms,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ y,
    int M, int H
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const float inv = inv_rms[row];
    const __nv_bfloat16 *xr = x + (uint64_t)row * (uint64_t)H;
    __nv_bfloat16 *yr = y + (uint64_t)row * (uint64_t)H;
    if ((H & 7) == 0) {
        const int H8 = H >> 3;
        const uint4 *xr4 = reinterpret_cast<const uint4 *>(xr);
        const uint4 *gr4 = reinterpret_cast<const uint4 *>(gamma);
        uint4 *yr4 = reinterpret_cast<uint4 *>(yr);
        for (int i = (int)threadIdx.x; i < H8; i += (int)blockDim.x) {
            float fx[8], fg[8], fy[8];
            bf16_u4_to_f8(xr4[i], fx);
            bf16_u4_to_f8(gr4[i], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fx[k] * inv * fg[k];
            yr4[i] = f8_to_bf16_u4(fy);
        }
        return;
    }
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        yr[i] = __float2bfloat16(__bfloat162float(xr[i]) * inv * __bfloat162float(gamma[i]));
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_add_rmsnorm_fwd(
    const __nv_bfloat16 *__restrict__ x_in,
    const __nv_bfloat16 *__restrict__ proj,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ x_mid,
    __nv_bfloat16 *__restrict__ x_norm,
    float *__restrict__ inv_rms,
    int M, int H, float eps
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const uint64_t off = (uint64_t)row * (uint64_t)H;
    const __nv_bfloat16 *a = x_in + off;
    const __nv_bfloat16 *b = proj + off;
    __nv_bfloat16 *m = x_mid + off;
    __nv_bfloat16 *yn = x_norm + off;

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
            bf16_u4_to_f8(a4[tid], fa);
            bf16_u4_to_f8(b4[tid], fb);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fm[k] = fa[k] + fb[k];
            mv0 = f8_to_bf16_u4(fm);
            m4[tid] = mv0;
            bf16_u4_to_f8(mv0, fm);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += fm[k] * fm[k];
        }
        if (tid + 256 < H8) {
            float fa[8], fb[8], fm[8];
            bf16_u4_to_f8(a4[tid + 256], fa);
            bf16_u4_to_f8(b4[tid + 256], fb);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fm[k] = fa[k] + fb[k];
            mv1 = f8_to_bf16_u4(fm);
            m4[tid + 256] = mv1;
            bf16_u4_to_f8(mv1, fm);
            #pragma unroll
            for (int k = 0; k < 8; ++k) sum_sq += fm[k] * fm[k];
        }
        sum_sq = block_reduce_sum_f32(sum_sq);
        const float inv = rsqrtf(sum_sq / (float)H + eps);
        if (tid == 0) inv_rms[row] = inv;
        if (tid < H8) {
            float fm[8], fg[8], fy[8];
            bf16_u4_to_f8(mv0, fm);
            bf16_u4_to_f8(g4[tid], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fm[k] * inv * fg[k];
            yn4[tid] = f8_to_bf16_u4(fy);
        }
        if (tid + 256 < H8) {
            float fm[8], fg[8], fy[8];
            bf16_u4_to_f8(mv1, fm);
            bf16_u4_to_f8(g4[tid + 256], fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) fy[k] = fm[k] * inv * fg[k];
            yn4[tid + 256] = f8_to_bf16_u4(fy);
        }
        return;
    }

    float sum_sq = 0.0f;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        __nv_bfloat16 mv = __float2bfloat16(__bfloat162float(a[i]) + __bfloat162float(b[i]));
        m[i] = mv;
        float vf = __bfloat162float(mv);
        sum_sq += vf * vf;
    }
    sum_sq = block_reduce_sum_f32(sum_sq);
    const float inv = rsqrtf(sum_sq / (float)H + eps);
    if (threadIdx.x == 0) inv_rms[row] = inv;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        float vf = __bfloat162float(m[i]) * inv * __bfloat162float(gamma[i]);
        yn[i] = __float2bfloat16(vf);
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_add_bf16(
    const __nv_bfloat16 *__restrict__ a,
    const __nv_bfloat16 *__restrict__ b,
    __nv_bfloat16 *__restrict__ out,
    uint64_t N
) {
    const uint64_t idx8 = ((uint64_t)blockIdx.x * blockDim.x + threadIdx.x) * 8ULL;
    if (idx8 + 7ULL < N) {
        uint4 ua = *reinterpret_cast<const uint4 *>(a + idx8);
        uint4 ub = *reinterpret_cast<const uint4 *>(b + idx8);
        float fa[8], fb[8], fo[8];
        bf16_u4_to_f8(ua, fa);
        bf16_u4_to_f8(ub, fb);
        #pragma unroll
        for (int k = 0; k < 8; ++k) fo[k] = fa[k] + fb[k];
        *reinterpret_cast<uint4 *>(out + idx8) = f8_to_bf16_u4(fo);
    } else {
        for (uint64_t i = idx8; i < N && i < idx8 + 8ULL; ++i) {
            out[i] = __float2bfloat16(__bfloat162float(a[i]) + __bfloat162float(b[i]));
        }
    }
}

/* Deterministic fixed-CTA (AT_RMS_BWD_CTAS=108) x 512-thread dual-row RMSNorm backward + optional residual add */
extern "C" __global__ void __launch_bounds__(512)
k_rmsnorm_bwd_add(
    const __nv_bfloat16 *__restrict__ dy,
    const __nv_bfloat16 *__restrict__ dres_or_null,
    const __nv_bfloat16 *__restrict__ x,
    const float *__restrict__ inv_rms,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ dx_out,
    float *__restrict__ rms_part_or_null,
    __nv_bfloat16 *__restrict__ x_norm_out_or_null,
    int M, int H
) {
    const int cta = (int)blockIdx.x;
    const int n_ctas = (int)gridDim.x;
    const int rows_per = (M + n_ctas - 1) / n_ctas;
    const int r0 = cta * rows_per;
    const int r1 = (r0 + rows_per < M) ? (r0 + rows_per) : M;

    float *part = rms_part_or_null ? (rms_part_or_null + (uint64_t)cta * (uint64_t)H) : nullptr;
    const float inv_H = 1.0f / (float)H;

    if ((H & 7) == 0 && H <= 4096) {
        /* Two 256-thread half-blocks process even/odd rows in parallel (2x HBM warps/SM, zero arena change) */
        __shared__ float sm_wsum[2][8];
        __shared__ float sm_tot[2];
        __shared__ float sm_dg[4096];

        const int H8 = H >> 3;
        const int half = (int)threadIdx.x >> 8;     /* 0 or 1 */
        const int ltid = (int)threadIdx.x & 255;    /* 0..255 */
        const int lwarp = ltid >> 5;                /* 0..7 */
        const int lane = ltid & 31;                 /* 0..31 */
        const uint4 *g4 = reinterpret_cast<const uint4 *>(gamma);
        const bool has0 = (ltid < H8);
        const bool has1 = (ltid + 256 < H8);
        const uint4 gv0 = has0 ? g4[ltid] : make_uint4(0, 0, 0, 0);
        const uint4 gv1 = has1 ? g4[ltid + 256] : make_uint4(0, 0, 0, 0);

        float dg0[8] = {0, 0, 0, 0, 0, 0, 0, 0};
        float dg1[8] = {0, 0, 0, 0, 0, 0, 0, 0};

        /* Synchronize both halves in lockstep for every pair of rows so __syncthreads() is always uniform */
        const int n_pairs = (r1 - r0 + 1) >> 1;
        for (int p = 0; p < n_pairs; ++p) {
            const int row = r0 + (p << 1) + half;
            const bool active = (row < r1);
            uint4 x_u0 = make_uint4(0, 0, 0, 0), dy_u0 = make_uint4(0, 0, 0, 0);
            uint4 x_u1 = make_uint4(0, 0, 0, 0), dy_u1 = make_uint4(0, 0, 0, 0);
            float inv = 0.0f;
            float dot = 0.0f;

            if (active) {
                const uint64_t off8 = (uint64_t)row * (uint64_t)H8;
                const uint4 *dy4 = reinterpret_cast<const uint4 *>(dy) + off8;
                const uint4 *x4 = reinterpret_cast<const uint4 *>(x) + off8;
                inv = inv_rms[row];
                if (has0) {
                    x_u0 = x4[ltid];
                    dy_u0 = dy4[ltid];
                    float fx[8], fdy[8], fg[8], fxn[8];
                    bf16_u4_to_f8(x_u0, fx);
                    bf16_u4_to_f8(dy_u0, fdy);
                    bf16_u4_to_f8(gv0, fg);
                    #pragma unroll
                    for (int k = 0; k < 8; ++k) {
                        dot += fdy[k] * fg[k] * fx[k];
                        if (part) dg0[k] += fdy[k] * fx[k] * inv;
                        if (x_norm_out_or_null) fxn[k] = fx[k] * inv * fg[k];
                    }
                    if (x_norm_out_or_null) {
                        reinterpret_cast<uint4 *>(x_norm_out_or_null)[off8 + ltid] = f8_to_bf16_u4(fxn);
                    }
                }
                if (has1) {
                    x_u1 = x4[ltid + 256];
                    dy_u1 = dy4[ltid + 256];
                    float fx[8], fdy[8], fg[8], fxn[8];
                    bf16_u4_to_f8(x_u1, fx);
                    bf16_u4_to_f8(dy_u1, fdy);
                    bf16_u4_to_f8(gv1, fg);
                    #pragma unroll
                    for (int k = 0; k < 8; ++k) {
                        dot += fdy[k] * fg[k] * fx[k];
                        if (part) dg1[k] += fdy[k] * fx[k] * inv;
                        if (x_norm_out_or_null) fxn[k] = fx[k] * inv * fg[k];
                    }
                    if (x_norm_out_or_null) {
                        reinterpret_cast<uint4 *>(x_norm_out_or_null)[off8 + ltid + 256] = f8_to_bf16_u4(fxn);
                    }
                }
            }

            /* Independent 256-thread reduction per half-block */
            dot += __shfl_xor_sync(0xffffffffu, dot, 16);
            dot += __shfl_xor_sync(0xffffffffu, dot, 8);
            dot += __shfl_xor_sync(0xffffffffu, dot, 4);
            dot += __shfl_xor_sync(0xffffffffu, dot, 2);
            dot += __shfl_xor_sync(0xffffffffu, dot, 1);
            __syncthreads();
            if (lane == 0) sm_wsum[half][lwarp] = dot;
            __syncthreads();
            if (lwarp == 0) {
                float tot = (lane < 8) ? sm_wsum[half][lane] : 0.0f;
                tot += __shfl_xor_sync(0xffffffffu, tot, 4);
                tot += __shfl_xor_sync(0xffffffffu, tot, 2);
                tot += __shfl_xor_sync(0xffffffffu, tot, 1);
                if (lane == 0) sm_tot[half] = tot;
            }
            __syncthreads();

            if (active) {
                const uint64_t off8 = (uint64_t)row * (uint64_t)H8;
                const uint4 *dr4 = dres_or_null ? (reinterpret_cast<const uint4 *>(dres_or_null) + off8) : nullptr;
                uint4 *dx4 = reinterpret_cast<uint4 *>(dx_out) + off8;
                const float c = sm_tot[half] * inv * inv * inv_H;
                if (has0) {
                    float fx[8], fdy[8], fg[8], fdx[8];
                    bf16_u4_to_f8(x_u0, fx);
                    bf16_u4_to_f8(dy_u0, fdy);
                    bf16_u4_to_f8(gv0, fg);
                    if (dr4) {
                        float fdr[8];
                        bf16_u4_to_f8(dr4[ltid], fdr);
                        #pragma unroll
                        for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv + fdr[k];
                    } else {
                        #pragma unroll
                        for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv;
                    }
                    dx4[ltid] = f8_to_bf16_u4(fdx);
                }
                if (has1) {
                    float fx[8], fdy[8], fg[8], fdx[8];
                    bf16_u4_to_f8(x_u1, fx);
                    bf16_u4_to_f8(dy_u1, fdy);
                    bf16_u4_to_f8(gv1, fg);
                    if (dr4) {
                        float fdr[8];
                        bf16_u4_to_f8(dr4[ltid + 256], fdr);
                        #pragma unroll
                        for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv + fdr[k];
                    } else {
                        #pragma unroll
                        for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv;
                    }
                    dx4[ltid + 256] = f8_to_bf16_u4(fdx);
                }
            }
        }

        if (part) {
            if (half == 1) {
                if (has0) {
                    const int base = ltid * 8;
                    #pragma unroll
                    for (int k = 0; k < 8; ++k) sm_dg[base + k] = dg0[k];
                }
                if (has1) {
                    const int base = (ltid + 256) * 8;
                    #pragma unroll
                    for (int k = 0; k < 8; ++k) sm_dg[base + k] = dg1[k];
                }
            }
            __syncthreads();
            if (half == 0) {
                if (has0) {
                    const int base = ltid * 8;
                    *reinterpret_cast<float4 *>(part + base) = make_float4(
                        dg0[0] + sm_dg[base + 0], dg0[1] + sm_dg[base + 1],
                        dg0[2] + sm_dg[base + 2], dg0[3] + sm_dg[base + 3]);
                    *reinterpret_cast<float4 *>(part + base + 4) = make_float4(
                        dg0[4] + sm_dg[base + 4], dg0[5] + sm_dg[base + 5],
                        dg0[6] + sm_dg[base + 6], dg0[7] + sm_dg[base + 7]);
                }
                if (has1) {
                    const int base = (ltid + 256) * 8;
                    *reinterpret_cast<float4 *>(part + base) = make_float4(
                        dg1[0] + sm_dg[base + 0], dg1[1] + sm_dg[base + 1],
                        dg1[2] + sm_dg[base + 2], dg1[3] + sm_dg[base + 3]);
                    *reinterpret_cast<float4 *>(part + base + 4) = make_float4(
                        dg1[4] + sm_dg[base + 4], dg1[5] + sm_dg[base + 5],
                        dg1[6] + sm_dg[base + 6], dg1[7] + sm_dg[base + 7]);
                }
            }
        }
        return;
    }

    if (part) {
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) part[i] = 0.0f;
        __syncthreads();
    }

    for (int row = r0; row < r1; ++row) {
        const uint64_t off = (uint64_t)row * (uint64_t)H;
        const __nv_bfloat16 *dyr = dy + off;
        const __nv_bfloat16 *xr = x + off;
        const __nv_bfloat16 *dr = dres_or_null ? (dres_or_null + off) : nullptr;
        __nv_bfloat16 *dxr = dx_out + off;
        const float inv = inv_rms[row];

        float dot = 0.0f;
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
            float dy_v = __bfloat162float(dyr[i]);
            float x_v = __bfloat162float(xr[i]);
            float g_v = __bfloat162float(gamma[i]);
            dot += dy_v * g_v * x_v;
            if (part) part[i] += dy_v * x_v * inv;
            if (x_norm_out_or_null) x_norm_out_or_null[off + i] = __float2bfloat16(x_v * inv * g_v);
        }
        dot = block_reduce_sum_f32(dot);
        const float c = dot * inv * inv * inv_H;
        for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
            float dy_v = __bfloat162float(dyr[i]);
            float x_v = __bfloat162float(xr[i]);
            float g_v = __bfloat162float(gamma[i]);
            float dx_v = (dy_v * g_v - x_v * c) * inv;
            if (dr) dx_v += __bfloat162float(dr[i]);
            dxr[i] = __float2bfloat16(dx_v);
        }
    }
}

/* Full-grid 1-CTA-per-row RMSNorm backward for frozen gamma (LoRA / GRPO: saturates 1.7 TB/s HBM) */
extern "C" __global__ void __launch_bounds__(256)
k_rmsnorm_bwd_add_nogamma(
    const __nv_bfloat16 *__restrict__ dy,
    const __nv_bfloat16 *__restrict__ dres_or_null,
    const __nv_bfloat16 *__restrict__ x,
    const float *__restrict__ inv_rms,
    const __nv_bfloat16 *__restrict__ gamma,
    __nv_bfloat16 *__restrict__ dx_out,
    __nv_bfloat16 *__restrict__ x_norm_out_or_null,
    int M, int H
) {
    const int row = (int)blockIdx.x;
    if (row >= M) return;
    const float inv = inv_rms[row];
    const float inv_H = 1.0f / (float)H;

    if ((H & 7) == 0 && H <= 4096) {
        const int H8 = H >> 3;
        const int tid = (int)threadIdx.x;
        const uint64_t off8 = (uint64_t)row * (uint64_t)H8;
        const uint4 *dy4 = reinterpret_cast<const uint4 *>(dy) + off8;
        const uint4 *x4 = reinterpret_cast<const uint4 *>(x) + off8;
        const uint4 *g4 = reinterpret_cast<const uint4 *>(gamma);
        const uint4 *dr4 = dres_or_null ? (reinterpret_cast<const uint4 *>(dres_or_null) + off8) : nullptr;
        uint4 *dx4 = reinterpret_cast<uint4 *>(dx_out) + off8;

        const bool has0 = (tid < H8);
        const bool has1 = (tid + 256 < H8);
        uint4 xu0 = make_uint4(0, 0, 0, 0), dyu0 = make_uint4(0, 0, 0, 0), gu0 = make_uint4(0, 0, 0, 0);
        uint4 xu1 = make_uint4(0, 0, 0, 0), dyu1 = make_uint4(0, 0, 0, 0), gu1 = make_uint4(0, 0, 0, 0);
        float dot = 0.0f;
        if (has0) {
            xu0 = x4[tid]; dyu0 = dy4[tid]; gu0 = g4[tid];
            float fx[8], fdy[8], fg[8], fxn[8];
            bf16_u4_to_f8(xu0, fx); bf16_u4_to_f8(dyu0, fdy); bf16_u4_to_f8(gu0, fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                dot += fdy[k] * fg[k] * fx[k];
                if (x_norm_out_or_null) fxn[k] = fx[k] * inv * fg[k];
            }
            if (x_norm_out_or_null) {
                reinterpret_cast<uint4 *>(x_norm_out_or_null)[off8 + tid] = f8_to_bf16_u4(fxn);
            }
        }
        if (has1) {
            xu1 = x4[tid + 256]; dyu1 = dy4[tid + 256]; gu1 = g4[tid + 256];
            float fx[8], fdy[8], fg[8], fxn[8];
            bf16_u4_to_f8(xu1, fx); bf16_u4_to_f8(dyu1, fdy); bf16_u4_to_f8(gu1, fg);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                dot += fdy[k] * fg[k] * fx[k];
                if (x_norm_out_or_null) fxn[k] = fx[k] * inv * fg[k];
            }
            if (x_norm_out_or_null) {
                reinterpret_cast<uint4 *>(x_norm_out_or_null)[off8 + tid + 256] = f8_to_bf16_u4(fxn);
            }
        }
        dot = block_reduce_sum_f32(dot);
        const float c = dot * inv * inv * inv_H;
        if (has0) {
            float fx[8], fdy[8], fg[8], fdx[8];
            bf16_u4_to_f8(xu0, fx); bf16_u4_to_f8(dyu0, fdy); bf16_u4_to_f8(gu0, fg);
            if (dr4) {
                float fdr[8];
                bf16_u4_to_f8(dr4[tid], fdr);
                #pragma unroll
                for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv + fdr[k];
            } else {
                #pragma unroll
                for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv;
            }
            dx4[tid] = f8_to_bf16_u4(fdx);
        }
        if (has1) {
            float fx[8], fdy[8], fg[8], fdx[8];
            bf16_u4_to_f8(xu1, fx); bf16_u4_to_f8(dyu1, fdy); bf16_u4_to_f8(gu1, fg);
            if (dr4) {
                float fdr[8];
                bf16_u4_to_f8(dr4[tid + 256], fdr);
                #pragma unroll
                for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv + fdr[k];
            } else {
                #pragma unroll
                for (int k = 0; k < 8; ++k) fdx[k] = (fdy[k] * fg[k] - fx[k] * c) * inv;
            }
            dx4[tid + 256] = f8_to_bf16_u4(fdx);
        }
        return;
    }

    const uint64_t off = (uint64_t)row * (uint64_t)H;
    const __nv_bfloat16 *dyr = dy + off;
    const __nv_bfloat16 *xr = x + off;
    const __nv_bfloat16 *dr = dres_or_null ? (dres_or_null + off) : nullptr;
    __nv_bfloat16 *dxr = dx_out + off;
    float dot = 0.0f;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        const float x_v = __bfloat162float(xr[i]);
        const float g_v = __bfloat162float(gamma[i]);
        dot += __bfloat162float(dyr[i]) * g_v * x_v;
        if (x_norm_out_or_null) x_norm_out_or_null[off + i] = __float2bfloat16(x_v * inv * g_v);
    }
    dot = block_reduce_sum_f32(dot);
    const float c = dot * inv * inv * inv_H;
    for (int i = (int)threadIdx.x; i < H; i += (int)blockDim.x) {
        float dx_v = (__bfloat162float(dyr[i]) * __bfloat162float(gamma[i]) - __bfloat162float(xr[i]) * c) * inv;
        if (dr) dx_v += __bfloat162float(dr[i]);
        dxr[i] = __float2bfloat16(dx_v);
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_rmsnorm_bwd_reduce_gamma(
    const float *__restrict__ rms_part,
    float *__restrict__ dgamma,
    int n_ctas, int dim, int overwrite
) {
    const int i = (int)blockIdx.x * (int)blockDim.x + (int)threadIdx.x;
    if (i >= dim) return;
    float acc = 0.0f;
    for (int c = 0; c < n_ctas; ++c) {
        acc += rms_part[(uint64_t)c * (uint64_t)dim + i];
    }
    if (overwrite) dgamma[i] = acc;
    else           dgamma[i] += acc;
}

/* ============================================================================
 * 4. QK-Norm Forward, In-Place NeoX RoPE, and Fused RoPE-Bwd + QK-Norm-Bwd + dQKV Pack
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(128)
k_qknorm_fwd(
    __nv_bfloat16 *__restrict__ qkv,
    const __nv_bfloat16 *__restrict__ q_gamma,
    const __nv_bfloat16 *__restrict__ k_gamma,
    __nv_bfloat16 *__restrict__ q_raw,
    __nv_bfloat16 *__restrict__ k_raw,
    float *__restrict__ inv_q,
    float *__restrict__ inv_k,
    int M, int n_h, int n_kv, int Dh, float eps
) {
    const int total_heads = n_h + n_kv;
    const int idx = (int)blockIdx.x;
    const int row = idx / total_heads;
    const int h_all = idx % total_heads;
    if (row >= M) return;

    const int q_dim = n_h * Dh;
    const int kv_dim = n_kv * Dh;
    const int qkv_dim = q_dim + 2 * kv_dim;
    const bool is_q = (h_all < n_h);
    const int h = is_q ? h_all : (h_all - n_h);

    __nv_bfloat16 *ptr = qkv + (uint64_t)row * qkv_dim + (is_q ? (uint64_t)h * Dh : (uint64_t)(q_dim + h * Dh));
    __nv_bfloat16 *raw = is_q
        ? (q_raw + (uint64_t)row * q_dim + (uint64_t)h * Dh)
        : (k_raw + (uint64_t)row * kv_dim + (uint64_t)h * Dh);
    const __nv_bfloat16 *gam = is_q ? q_gamma : k_gamma;

    const int d = (int)threadIdx.x;
    float v = (d < Dh) ? __bfloat162float(ptr[d]) : 0.0f;
    if (d < Dh) raw[d] = ptr[d];
    float sq = v * v;
    /* Reduce over 128 threads (4 warps) */
    __shared__ float wsum[4];
    __shared__ float btot;
    const int lane = d & 31, warp = d >> 5;
    sq += __shfl_xor_sync(0xffffffffu, sq, 16);
    sq += __shfl_xor_sync(0xffffffffu, sq, 8);
    sq += __shfl_xor_sync(0xffffffffu, sq, 4);
    sq += __shfl_xor_sync(0xffffffffu, sq, 2);
    sq += __shfl_xor_sync(0xffffffffu, sq, 1);
    __syncthreads();
    if (lane == 0) wsum[warp] = sq;
    __syncthreads();
    if (warp == 0) {
        float tot = (lane < 4) ? wsum[lane] : 0.0f;
        tot += __shfl_xor_sync(0xffffffffu, tot, 2);
        tot += __shfl_xor_sync(0xffffffffu, tot, 1);
        if (lane == 0) btot = tot;
    }
    __syncthreads();
    const float inv = rsqrtf(btot / (float)Dh + eps);
    if (d == 0) {
        if (is_q) inv_q[(uint64_t)row * n_h + h] = inv;
        else      inv_k[(uint64_t)row * n_kv + h] = inv;
    }
    if (d < Dh) {
        ptr[d] = __float2bfloat16(v * inv * __bfloat162float(gam[d]));
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_rope_inplace(
    __nv_bfloat16 *__restrict__ qkv,
    const float *__restrict__ cos_tbl,
    const float *__restrict__ sin_tbl,
    int B, int T, int n_h, int n_kv, int Dh
) {
    /* Grid: 1D dim3(M, 1) so B/T > 65535 never hits gridDim.y hardware limit */
    const int row = (int)blockIdx.x;
    const int M = B * T;
    if (row >= M) return;
    const int t = ((T & (T - 1)) == 0) ? (row & (T - 1)) : (row % T);
    const int half = Dh >> 1;
    const int total_heads = n_h + n_kv;
    const int qkv_dim = (n_h + 2 * n_kv) * Dh;
    __nv_bfloat16 *row_ptr = qkv + (uint64_t)row * qkv_dim;
    const float *ct = cos_tbl + (uint64_t)t * half;
    const float *st = sin_tbl + (uint64_t)t * half;

    /* Vectorized 2-pair (bf162 + float2) RoPE: half is 32 or 64 (always even) */
    const int half2 = half >> 1;
    const int n_pairs2 = total_heads * half2;
    const float2 *ct2 = reinterpret_cast<const float2 *>(ct);
    const float2 *st2 = reinterpret_cast<const float2 *>(st);
    const int shift_half2 = (Dh == 128) ? 5 : 4; /* half2 == 32 (Dh=128) or 16 (Dh=64) */
    const int mask_half2 = half2 - 1;
    for (int idx = (int)threadIdx.x; idx < n_pairs2; idx += (int)blockDim.x) {
        const int h_all = idx >> shift_half2;
        const int j2 = idx & mask_half2;
        const int col0 = h_all * Dh + (j2 << 1);
        const int col1 = col0 + half;
        __nv_bfloat162 b0 = *reinterpret_cast<const __nv_bfloat162 *>(row_ptr + col0);
        __nv_bfloat162 b1 = *reinterpret_cast<const __nv_bfloat162 *>(row_ptr + col1);
        float2 x0 = __bfloat1622float2(b0);
        float2 x1 = __bfloat1622float2(b1);
        float2 c = ct2[j2];
        float2 s = st2[j2];
        *reinterpret_cast<__nv_bfloat162 *>(row_ptr + col0) = __floats2bfloat162_rn(x0.x * c.x - x1.x * s.x, x0.y * c.y - x1.y * s.y);
        *reinterpret_cast<__nv_bfloat162 *>(row_ptr + col1) = __floats2bfloat162_rn(x0.x * s.x + x1.x * c.x, x0.y * s.y + x1.y * c.y);
    }
}

/* Fast fully-parallel FP32 RoPE-transpose + BF16 dQKV pack for !has_qk_norm (Grid: 1D dim3(M, 1), Block: 256) */
extern "C" __global__ void __launch_bounds__(256)
k_rope_bwd_pack_fast(
    const float *__restrict__ dq_acc,
    const float *__restrict__ dk_acc,
    const float *__restrict__ dv_acc,
    const float *__restrict__ cos_tbl,
    const float *__restrict__ sin_tbl,
    __nv_bfloat16 *__restrict__ dqkv_out,
    int B, int T, int n_h, int n_kv, int Dh
) {
    const int row = (int)blockIdx.x;
    const int M = B * T;
    if (row >= M) return;
    const int t = ((T & (T - 1)) == 0) ? (row & (T - 1)) : (row % T);
    const int half = Dh >> 1;
    const int half4 = half >> 2; /* 8 (Dh=64) or 16 (Dh=128) */
    const int shift_half4 = (Dh == 128) ? 4 : 3;
    const int mask_half4 = half4 - 1;
    const int q_dim = n_h * Dh;
    const int kv_dim = n_kv * Dh;
    const int qkv_dim = q_dim + 2 * kv_dim;

    const float4 *ct4 = reinterpret_cast<const float4 *>(cos_tbl + (uint64_t)t * half);
    const float4 *st4 = reinterpret_cast<const float4 *>(sin_tbl + (uint64_t)t * half);
    __nv_bfloat16 *out_row = dqkv_out + (uint64_t)row * qkv_dim;

    /* Q heads (4-float vectorized) */
    const float *dq_row = dq_acc + (uint64_t)row * q_dim;
    const int nq4 = n_h * half4;
    for (int idx = (int)threadIdx.x; idx < nq4; idx += (int)blockDim.x) {
        const int h = idx >> shift_half4;
        const int j4 = idx & mask_half4;
        const int j = j4 << 2;
        const float4 g0 = *reinterpret_cast<const float4 *>(dq_row + h * Dh + j);
        const float4 g1 = *reinterpret_cast<const float4 *>(dq_row + h * Dh + j + half);
        const float4 c = ct4[j4];
        const float4 s = st4[j4];
        __nv_bfloat162 o00 = __floats2bfloat162_rn(g0.x * c.x + g1.x * s.x, g0.y * c.y + g1.y * s.y);
        __nv_bfloat162 o01 = __floats2bfloat162_rn(g0.z * c.z + g1.z * s.z, g0.w * c.w + g1.w * s.w);
        __nv_bfloat162 o10 = __floats2bfloat162_rn(-g0.x * s.x + g1.x * c.x, -g0.y * s.y + g1.y * c.y);
        __nv_bfloat162 o11 = __floats2bfloat162_rn(-g0.z * s.z + g1.z * c.z, -g0.w * s.w + g1.w * c.w);
        uint2 u0 = make_uint2(*reinterpret_cast<unsigned int *>(&o00), *reinterpret_cast<unsigned int *>(&o01));
        uint2 u1 = make_uint2(*reinterpret_cast<unsigned int *>(&o10), *reinterpret_cast<unsigned int *>(&o11));
        *reinterpret_cast<uint2 *>(out_row + h * Dh + j) = u0;
        *reinterpret_cast<uint2 *>(out_row + h * Dh + j + half) = u1;
    }

    /* K heads (4-float vectorized) */
    const float *dk_row = dk_acc + (uint64_t)row * kv_dim;
    const int nk4 = n_kv * half4;
    for (int idx = (int)threadIdx.x; idx < nk4; idx += (int)blockDim.x) {
        const int h = idx >> shift_half4;
        const int j4 = idx & mask_half4;
        const int j = j4 << 2;
        const float4 g0 = *reinterpret_cast<const float4 *>(dk_row + h * Dh + j);
        const float4 g1 = *reinterpret_cast<const float4 *>(dk_row + h * Dh + j + half);
        const float4 c = ct4[j4];
        const float4 s = st4[j4];
        __nv_bfloat162 o00 = __floats2bfloat162_rn(g0.x * c.x + g1.x * s.x, g0.y * c.y + g1.y * s.y);
        __nv_bfloat162 o01 = __floats2bfloat162_rn(g0.z * c.z + g1.z * s.z, g0.w * c.w + g1.w * s.w);
        __nv_bfloat162 o10 = __floats2bfloat162_rn(-g0.x * s.x + g1.x * c.x, -g0.y * s.y + g1.y * c.y);
        __nv_bfloat162 o11 = __floats2bfloat162_rn(-g0.z * s.z + g1.z * c.z, -g0.w * s.w + g1.w * c.w);
        uint2 u0 = make_uint2(*reinterpret_cast<unsigned int *>(&o00), *reinterpret_cast<unsigned int *>(&o01));
        uint2 u1 = make_uint2(*reinterpret_cast<unsigned int *>(&o10), *reinterpret_cast<unsigned int *>(&o11));
        *reinterpret_cast<uint2 *>(out_row + q_dim + h * Dh + j) = u0;
        *reinterpret_cast<uint2 *>(out_row + q_dim + h * Dh + j + half) = u1;
    }

    /* V heads direct pack (4-float -> uint2) */
    const float4 *dv4 = reinterpret_cast<const float4 *>(dv_acc + (uint64_t)row * kv_dim);
    uint2 *ov2 = reinterpret_cast<uint2 *>(out_row + q_dim + kv_dim);
    const int kv4 = kv_dim >> 2;
    for (int i = (int)threadIdx.x; i < kv4; i += (int)blockDim.x) {
        const float4 v = dv4[i];
        __nv_bfloat162 b0 = __floats2bfloat162_rn(v.x, v.y);
        __nv_bfloat162 b1 = __floats2bfloat162_rn(v.z, v.w);
        ov2[i] = make_uint2(*reinterpret_cast<unsigned int *>(&b0), *reinterpret_cast<unsigned int *>(&b1));
    }
}

struct AtQkNormBwdArgs {
    const __nv_bfloat16 *q_raw;
    const __nv_bfloat16 *k_raw;
    const float *inv_q;
    const float *inv_k;
    const __nv_bfloat16 *q_gamma;
    const __nv_bfloat16 *k_gamma;
    float *qn_part;
    float *kn_part;
    int has_qk_norm;
};

/* Fused FP32 RoPE transpose + optional FP32 QK-Norm backward + BF16 dQKV pack */
extern "C" __global__ void __launch_bounds__(128)
k_rope_bwd_qknorm_pack(
    const float *__restrict__ dq_acc,
    const float *__restrict__ dk_acc,
    const float *__restrict__ dv_acc,
    const float *__restrict__ cos_tbl,
    const float *__restrict__ sin_tbl,
    AtQkNormBwdArgs qk,
    __nv_bfloat16 *__restrict__ dqkv_out,
    int B, int T, int n_h, int n_kv, int Dh
) {
    const int cta = (int)blockIdx.x;
    const int n_ctas = (int)gridDim.x;
    const int M = B * T;
    const int rows_per = (M + n_ctas - 1) / n_ctas;
    const int r0 = cta * rows_per;
    const int r1 = (r0 + rows_per < M) ? (r0 + rows_per) : M;

    const int half = Dh >> 1;
    const int q_dim = n_h * Dh;
    const int kv_dim = n_kv * Dh;
    const int qkv_dim = q_dim + 2 * kv_dim;
    const int d = (int)threadIdx.x;

    float *qp = qk.qn_part ? (qk.qn_part + (uint64_t)cta * Dh) : nullptr;
    float *kp = qk.kn_part ? (qk.kn_part + (uint64_t)cta * Dh) : nullptr;
    if (d < Dh) {
        if (qp) qp[d] = 0.0f;
        if (kp) kp[d] = 0.0f;
    }
    __syncthreads();

    __shared__ float wsum[4];
    __shared__ float btot;
    const int lane = d & 31, warp = d >> 5;
    const float inv_Dh = 1.0f / (float)Dh;

    for (int row = r0; row < r1; ++row) {
        const int t = row % T;
        const float *ct = cos_tbl + (uint64_t)t * half;
        const float *st = sin_tbl + (uint64_t)t * half;
        __nv_bfloat16 *out_row = dqkv_out + (uint64_t)row * qkv_dim;

        /* Process Q heads */
        for (int h = 0; h < n_h; ++h) {
            const float *dqp = dq_acc + (uint64_t)row * q_dim + (uint64_t)h * Dh;
            float dy_v = 0.0f;
            if (d < Dh) {
                const int j = (d < half) ? d : (d - half);
                const float c = ct[j], s = st[j];
                const float g0 = dqp[j], g1 = dqp[j + half];
                dy_v = (d < half) ? (g0 * c + g1 * s) : (-g0 * s + g1 * c);
            }
            if (qk.has_qk_norm) {
                const __nv_bfloat16 *qr = qk.q_raw + (uint64_t)row * q_dim + (uint64_t)h * Dh;
                const float inv = qk.inv_q[(uint64_t)row * n_h + h];
                const float xv = (d < Dh) ? __bfloat162float(qr[d]) : 0.0f;
                const float gv = (d < Dh) ? __bfloat162float(qk.q_gamma[d]) : 0.0f;
                if (qp && d < Dh) qp[d] += dy_v * xv * inv;
                float dot = (d < Dh) ? (dy_v * gv * xv) : 0.0f;
                dot += __shfl_xor_sync(0xffffffffu, dot, 16);
                dot += __shfl_xor_sync(0xffffffffu, dot, 8);
                dot += __shfl_xor_sync(0xffffffffu, dot, 4);
                dot += __shfl_xor_sync(0xffffffffu, dot, 2);
                dot += __shfl_xor_sync(0xffffffffu, dot, 1);
                __syncthreads();
                if (lane == 0) wsum[warp] = dot;
                __syncthreads();
                if (warp == 0) {
                    float tot = (lane < 4) ? wsum[lane] : 0.0f;
                    tot += __shfl_xor_sync(0xffffffffu, tot, 2);
                    tot += __shfl_xor_sync(0xffffffffu, tot, 1);
                    if (lane == 0) btot = tot;
                }
                __syncthreads();
                if (d < Dh) {
                    const float c_term = btot * inv * inv * inv_Dh;
                    dy_v = (dy_v * gv - xv * c_term) * inv;
                }
            }
            if (d < Dh) out_row[h * Dh + d] = __float2bfloat16(dy_v);
        }

        /* Process K heads */
        for (int h = 0; h < n_kv; ++h) {
            const float *dkp = dk_acc + (uint64_t)row * kv_dim + (uint64_t)h * Dh;
            float dy_v = 0.0f;
            if (d < Dh) {
                const int j = (d < half) ? d : (d - half);
                const float c = ct[j], s = st[j];
                const float g0 = dkp[j], g1 = dkp[j + half];
                dy_v = (d < half) ? (g0 * c + g1 * s) : (-g0 * s + g1 * c);
            }
            if (qk.has_qk_norm) {
                const __nv_bfloat16 *kr = qk.k_raw + (uint64_t)row * kv_dim + (uint64_t)h * Dh;
                const float inv = qk.inv_k[(uint64_t)row * n_kv + h];
                const float xv = (d < Dh) ? __bfloat162float(kr[d]) : 0.0f;
                const float gv = (d < Dh) ? __bfloat162float(qk.k_gamma[d]) : 0.0f;
                if (kp && d < Dh) kp[d] += dy_v * xv * inv;
                float dot = (d < Dh) ? (dy_v * gv * xv) : 0.0f;
                dot += __shfl_xor_sync(0xffffffffu, dot, 16);
                dot += __shfl_xor_sync(0xffffffffu, dot, 8);
                dot += __shfl_xor_sync(0xffffffffu, dot, 4);
                dot += __shfl_xor_sync(0xffffffffu, dot, 2);
                dot += __shfl_xor_sync(0xffffffffu, dot, 1);
                __syncthreads();
                if (lane == 0) wsum[warp] = dot;
                __syncthreads();
                if (warp == 0) {
                    float tot = (lane < 4) ? wsum[lane] : 0.0f;
                    tot += __shfl_xor_sync(0xffffffffu, tot, 2);
                    tot += __shfl_xor_sync(0xffffffffu, tot, 1);
                    if (lane == 0) btot = tot;
                }
                __syncthreads();
                if (d < Dh) {
                    const float c_term = btot * inv * inv * inv_Dh;
                    dy_v = (dy_v * gv - xv * c_term) * inv;
                }
            }
            if (d < Dh) out_row[q_dim + h * Dh + d] = __float2bfloat16(dy_v);
        }

        /* Pack V heads directly */
        const float *dvp = dv_acc + (uint64_t)row * kv_dim;
        for (int i = d; i < kv_dim; i += (int)blockDim.x) {
            out_row[q_dim + kv_dim + i] = __float2bfloat16(dvp[i]);
        }
    }
}

/* ============================================================================
 * 5. SwiGLU Forward and Backward (Vectorized uint4 + 2D Grid, zero integer div)
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(256)
k_swiglu_fwd(
    const __nv_bfloat16 *__restrict__ gu,
    __nv_bfloat16 *__restrict__ act,
    int M, int I
) {
    /* Grid: dim3(M, (I/8 + 255) / 256), Block: 256 (blockIdx.x=row so M > 65535 never hits gridDim.y limit) */
    const int row = (int)blockIdx.x;
    const int col8 = (int)blockIdx.y * (int)blockDim.x + (int)threadIdx.x;
    const int I8 = I >> 3;
    if (row >= M || col8 >= I8) return;
    const uint64_t gu_off8 = (uint64_t)row * (uint64_t)(2 * I8);
    const uint4 *gu4 = reinterpret_cast<const uint4 *>(gu);
    uint4 *act4 = reinterpret_cast<uint4 *>(act);
    float fg[8], fu[8], fo[8];
    bf16_u4_to_f8(gu4[gu_off8 + col8], fg);
    bf16_u4_to_f8(gu4[gu_off8 + I8 + col8], fu);
    #pragma unroll
    for (int k = 0; k < 8; ++k) {
        const float sig = __fdividef(1.0f, 1.0f + __expf(-fg[k]));
        fo[k] = fg[k] * sig * fu[k];
    }
    act4[(uint64_t)row * (uint64_t)I8 + col8] = f8_to_bf16_u4(fo);
}

extern "C" __global__ void __launch_bounds__(256)
k_swiglu_bwd(
    const __nv_bfloat16 *__restrict__ gu,
    const __nv_bfloat16 *__restrict__ d_act,
    __nv_bfloat16 *__restrict__ dgu,
    __nv_bfloat16 *__restrict__ act_out,
    int M, int I
) {
    /* Grid: dim3(M, (I/8 + 255) / 256), Block: 256 */
    const int row = (int)blockIdx.x;
    const int col8 = (int)blockIdx.y * (int)blockDim.x + (int)threadIdx.x;
    const int I8 = I >> 3;
    if (row >= M || col8 >= I8) return;
    const uint64_t gu_off8 = (uint64_t)row * (uint64_t)(2 * I8);
    const uint4 *gu4 = reinterpret_cast<const uint4 *>(gu);
    const uint4 *da4 = reinterpret_cast<const uint4 *>(d_act);
    uint4 *dgu4 = reinterpret_cast<uint4 *>(dgu);
    float fg[8], fu[8], fda[8], fdg[8], fdu[8], fact[8];
    bf16_u4_to_f8(gu4[gu_off8 + col8], fg);
    bf16_u4_to_f8(gu4[gu_off8 + I8 + col8], fu);
    bf16_u4_to_f8(da4[(uint64_t)row * (uint64_t)I8 + col8], fda);
    #pragma unroll
    for (int k = 0; k < 8; ++k) {
        const float sig = __fdividef(1.0f, 1.0f + __expf(-fg[k]));
        const float silu_g = fg[k] * sig;
        const float d_silu = sig * (1.0f + fg[k] * (1.0f - sig));
        fdg[k] = fda[k] * fu[k] * d_silu;
        fdu[k] = fda[k] * silu_g;
        if (act_out) fact[k] = silu_g * fu[k];
    }
    dgu4[gu_off8 + col8] = f8_to_bf16_u4(fdg);
    dgu4[gu_off8 + I8 + col8] = f8_to_bf16_u4(fdu);
    if (act_out) {
        reinterpret_cast<uint4 *>(act_out)[(uint64_t)row * (uint64_t)I8 + col8] = f8_to_bf16_u4(fact);
    }
}

/* ============================================================================
 * 6. Shifted Chunked Cross-Entropy + Z-Loss (Single-Pass Online Softmax + uint4)
 * ============================================================================ */
static __device__ __forceinline__ float at_safe_exp_shifted(float x, float nm) {
    /* Exact zero mass for -Inf logits (even when nm == -Inf) while preserving NaN and +Inf -> NaN. */
    return (x == -INFINITY) ? 0.0f : __expf(x - nm);
}

static __device__ __forceinline__ void block_reduce_online_softmax(float lm, float ls, float *out_m, float *out_s) {
    __shared__ float wm[16];
    __shared__ float ws[16];
    __shared__ float bm;
    __shared__ float bs;
    const int lane = (int)threadIdx.x & 31;
    const int warp = (int)threadIdx.x >> 5;
    const int nwarps = (int)blockDim.x >> 5;
    #pragma unroll
    for (int off = 16; off >= 1; off >>= 1) {
        const float om = __shfl_xor_sync(0xffffffffu, lm, off);
        const float os = __shfl_xor_sync(0xffffffffu, ls, off);
        const float nm = fmaxf(lm, om);
        const float s1 = (ls != 0.0f) ? (ls * __expf(lm - nm)) : 0.0f;
        const float s2 = (os != 0.0f) ? (os * __expf(om - nm)) : 0.0f;
        lm = nm;
        ls = s1 + s2;
    }
    __syncthreads();
    if (lane == 0) {
        wm[warp] = lm;
        ws[warp] = ls;
    }
    __syncthreads();
    if (warp == 0) {
        float tm = (lane < nwarps) ? wm[lane] : -INFINITY;
        float ts = (lane < nwarps) ? ws[lane] : 0.0f;
        #pragma unroll
        for (int off = 8; off >= 1; off >>= 1) {
            const float om = __shfl_xor_sync(0xffffffffu, tm, off);
            const float os = __shfl_xor_sync(0xffffffffu, ts, off);
            const float nm = fmaxf(tm, om);
            const float s1 = (ts != 0.0f) ? (ts * __expf(tm - nm)) : 0.0f;
            const float s2 = (os != 0.0f) ? (os * __expf(om - nm)) : 0.0f;
            tm = nm;
            ts = s1 + s2;
        }
        if (lane == 0) {
            bm = tm;
            bs = ts;
        }
    }
    __syncthreads();
    *out_m = bm;
    *out_s = bs;
}

extern "C" __global__ void __launch_bounds__(512)
k_chunked_xent_zloss_fwd_bwd(
    __nv_bfloat16 *__restrict__ logits_c,
    const int32_t *__restrict__ targets,
    const AtInputScalars *__restrict__ in_sc,
    float *__restrict__ row_metrics,
    AtOptimStepState *__restrict__ state,
    int row_off, int C_cur, int V, int V_pad,
    int ignore_index, float z_coef
) {
    const int r = (int)blockIdx.x;
    if (r >= C_cur) return;
    const int g_row = row_off + r;
    const int tgt = targets[g_row];
    __nv_bfloat16 *z = logits_c + (uint64_t)r * (uint64_t)V_pad;
    uint4 *z4 = reinterpret_cast<uint4 *>(z);
    const int V_pad8 = V_pad >> 3;

    if (tgt == ignore_index) {
        const uint4 z0 = make_uint4(0, 0, 0, 0);
        for (int v8 = (int)threadIdx.x; v8 < V_pad8; v8 += (int)blockDim.x) z4[v8] = z0;
        if (threadIdx.x == 0) {
            row_metrics[g_row * 4 + 0] = 0.0f;
            row_metrics[g_row * 4 + 1] = 0.0f;
            row_metrics[g_row * 4 + 2] = 0.0f;
            row_metrics[g_row * 4 + 3] = 0.0f;
        }
        return;
    }

    const float inv_valid = in_sc->inv_window_valid;
    const int V8 = V >> 3;
    const int V_aligned = V8 << 3;

    /* Pass 1: Single-pass online softmax (m, s) with 128-bit uint4 loads */
    float lm = -INFINITY;
    float ls = 0.0f;
    for (int v8 = (int)threadIdx.x; v8 < V8; v8 += (int)blockDim.x) {
        float f[8];
        bf16_u4_to_f8(z4[v8], f);
        float m8 = fmaxf(fmaxf(fmaxf(f[0], f[1]), fmaxf(f[2], f[3])),
                         fmaxf(fmaxf(f[4], f[5]), fmaxf(f[6], f[7])));
        float nm = fmaxf(lm, m8);
        float s8 = at_safe_exp_shifted(f[0], nm) + at_safe_exp_shifted(f[1], nm)
                 + at_safe_exp_shifted(f[2], nm) + at_safe_exp_shifted(f[3], nm)
                 + at_safe_exp_shifted(f[4], nm) + at_safe_exp_shifted(f[5], nm)
                 + at_safe_exp_shifted(f[6], nm) + at_safe_exp_shifted(f[7], nm);
        ls = (ls != 0.0f ? ls * __expf(lm - nm) : 0.0f) + s8;
        lm = nm;
    }
    for (int v = V_aligned + (int)threadIdx.x; v < V; v += (int)blockDim.x) {
        const float val = __bfloat162float(z[v]);
        const float nm = fmaxf(lm, val);
        ls = (ls != 0.0f ? ls * __expf(lm - nm) : 0.0f) + at_safe_exp_shifted(val, nm);
        lm = nm;
    }
    float m = 0.0f, s = 0.0f;
    block_reduce_online_softmax(lm, ls, &m, &s);

    const float log_s = logf(s);
    const float inv_s = 1.0f / s;
    const float lse = m + log_s;
    const float z_term = (z_coef > 0.0f) ? (2.0f * z_coef * lse) : 0.0f;
    const float p_scale = inv_valid * (1.0f + z_term) * inv_s;

    int local_bad = 0;
    if (threadIdx.x == 0) {
        const float z_tgt = __bfloat162float(z[tgt]);
        const float ce = -((z_tgt - m) - log_s);
        const float zl = (z_coef > 0.0f) ? (z_coef * lse * lse) : 0.0f;
        /* Sound per-row nonfinite & BF16-range certificate:
         * - Any NaN/+Inf logit drives s -> NaN (!isfinite(s)); all -Inf drives m -> -Inf (!isfinite(m)).
         * - For all finite f[k] <= m, 0 <= exp(f[k] - m) <= 1, so |dv| <= |p_scale| + inv_valid. */
        if (!isfinite(m) || !isfinite(s) || !(s > 0.0f) || !isfinite(p_scale) ||
            !isfinite(ce) || !isfinite(zl) || (fabsf(p_scale) + inv_valid > AT_BF16_MAX)) {
            local_bad = 1;
        }
        row_metrics[g_row * 4 + 0] = ce;
        row_metrics[g_row * 4 + 1] = zl;
        row_metrics[g_row * 4 + 2] = 0.0f;
        row_metrics[g_row * 4 + 3] = 0.0f;
    }
    __syncthreads();

    /* Pass 2: Vectorized in-place gradient writeback (branch-free per element) */
    const int tgt8 = tgt >> 3;
    const int tgt_lane = tgt & 7;
    for (int v8 = (int)threadIdx.x; v8 < V8; v8 += (int)blockDim.x) {
        float f[8], d[8];
        bf16_u4_to_f8(z4[v8], f);
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            float dv = __expf(f[k] - m) * p_scale;
            if (v8 == tgt8 && k == tgt_lane) dv -= inv_valid;
            d[k] = dv;
        }
        z4[v8] = f8_to_bf16_u4(d);
    }
    for (int v = V_aligned + (int)threadIdx.x; v < V_pad; v += (int)blockDim.x) {
        if (v < V) {
            float dv = __expf(__bfloat162float(z[v]) - m) * p_scale;
            if (v == tgt) dv -= inv_valid;
            if (!isfinite(dv) || fabsf(dv) > AT_BF16_MAX) local_bad = 1;
            z[v] = __float2bfloat16(dv);
        } else {
            z[v] = __float2bfloat16(0.0f);
        }
    }
    if (local_bad) atomicExch(&state->found_nonfinite, 1u);
}

/* ============================================================================
 * 7. GRPO Chunked Kernels: Single-Pass Online Softmax + float4/uint4 Vectorized
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(512)
k_chunked_logprob_only(
    const float *__restrict__ logits_c_fp32,
    const int32_t *__restrict__ targets,
    float *__restrict__ lp_ref,
    AtOptimStepState *__restrict__ state,
    int row_off, int C_cur, int V, int V_pad, int ignore_index
) {
    const int r = (int)blockIdx.x;
    if (r >= C_cur) return;
    const int g_row = row_off + r;
    const int tgt = targets[g_row];
    if (tgt == ignore_index) {
        if (threadIdx.x == 0) lp_ref[g_row] = 0.0f;
        return;
    }

    const float *z = logits_c_fp32 + (uint64_t)r * (uint64_t)V_pad;
    const float4 *z4 = reinterpret_cast<const float4 *>(z);
    const int V4 = V >> 2;
    const int V_aligned = V4 << 2;

    float lm = -INFINITY;
    float ls = 0.0f;
    for (int v4 = (int)threadIdx.x; v4 < V4; v4 += (int)blockDim.x) {
        const float4 v = z4[v4];
        const float m4 = fmaxf(fmaxf(v.x, v.y), fmaxf(v.z, v.w));
        const float nm = fmaxf(lm, m4);
        const float s4 = at_safe_exp_shifted(v.x, nm) + at_safe_exp_shifted(v.y, nm)
                       + at_safe_exp_shifted(v.z, nm) + at_safe_exp_shifted(v.w, nm);
        ls = (ls != 0.0f ? ls * __expf(lm - nm) : 0.0f) + s4;
        lm = nm;
    }
    for (int v = V_aligned + (int)threadIdx.x; v < V; v += (int)blockDim.x) {
        const float val = z[v];
        const float nm = fmaxf(lm, val);
        ls = (ls != 0.0f ? ls * __expf(lm - nm) : 0.0f) + at_safe_exp_shifted(val, nm);
        lm = nm;
    }
    float m = 0.0f, s = 0.0f;
    block_reduce_online_softmax(lm, ls, &m, &s);
    if (threadIdx.x == 0) {
        const float lp = (z[tgt] - m) - logf(s);
        if (!isfinite(lp)) atomicExch(&state->found_nonfinite, 1u);
        lp_ref[g_row] = lp;
    }
}

extern "C" __global__ void __launch_bounds__(512)
k_chunked_grpo_fwd_bwd(
    const float *__restrict__ logits_c_fp32,
    __nv_bfloat16 *__restrict__ dlogits_c_bf16,
    const int32_t *__restrict__ targets,
    const float *__restrict__ lp_old,
    const float *__restrict__ adv,
    const float *__restrict__ lp_ref_or_null,
    const AtInputScalars *__restrict__ in_sc,
    float *__restrict__ row_metrics,
    AtOptimStepState *__restrict__ state,
    int row_off, int C_cur, int V, int V_pad,
    int ignore_index, float clip_eps, float beta_kl
) {
    const int r = (int)blockIdx.x;
    if (r >= C_cur) return;
    const int g_row = row_off + r;
    const int tgt = targets[g_row];
    __nv_bfloat16 *dz = dlogits_c_bf16 + (uint64_t)r * (uint64_t)V_pad;
    uint4 *dz4 = reinterpret_cast<uint4 *>(dz);
    const int V_pad8 = V_pad >> 3;

    if (tgt == ignore_index) {
        const uint4 z0 = make_uint4(0, 0, 0, 0);
        for (int v8 = (int)threadIdx.x; v8 < V_pad8; v8 += (int)blockDim.x) dz4[v8] = z0;
        if (threadIdx.x == 0) {
            row_metrics[g_row * 4 + 0] = 0.0f;
            row_metrics[g_row * 4 + 1] = 0.0f;
            row_metrics[g_row * 4 + 2] = 0.0f;
            row_metrics[g_row * 4 + 3] = 0.0f;
        }
        return;
    }

    const float *z = logits_c_fp32 + (uint64_t)r * (uint64_t)V_pad;
    const float4 *z4 = reinterpret_cast<const float4 *>(z);
    const int V4 = V >> 2;
    const int V_aligned4 = V4 << 2;

    float lm = -INFINITY;
    float ls = 0.0f;
    for (int v4 = (int)threadIdx.x; v4 < V4; v4 += (int)blockDim.x) {
        const float4 v = z4[v4];
        const float m4 = fmaxf(fmaxf(v.x, v.y), fmaxf(v.z, v.w));
        const float nm = fmaxf(lm, m4);
        const float s4 = at_safe_exp_shifted(v.x, nm) + at_safe_exp_shifted(v.y, nm)
                       + at_safe_exp_shifted(v.z, nm) + at_safe_exp_shifted(v.w, nm);
        ls = (ls != 0.0f ? ls * __expf(lm - nm) : 0.0f) + s4;
        lm = nm;
    }
    for (int v = V_aligned4 + (int)threadIdx.x; v < V; v += (int)blockDim.x) {
        const float val = z[v];
        const float nm = fmaxf(lm, val);
        ls = (ls != 0.0f ? ls * __expf(lm - nm) : 0.0f) + at_safe_exp_shifted(val, nm);
        lm = nm;
    }
    float m = 0.0f, s = 0.0f;
    block_reduce_online_softmax(lm, ls, &m, &s);
    const float inv_s = 1.0f / s;
    const float lp_theta = (z[tgt] - m) - logf(s);

    const float A = adv[g_row];
    const float delta = lp_theta - lp_old[g_row];
    float L_pg = 0.0f, dL_pg = 0.0f, clipped = 0.0f;
    if (A == 0.0f) {
        L_pg = 0.0f; dL_pg = 0.0f; clipped = 0.0f;
    } else if (A > 0.0f && delta > logf(1.0f + clip_eps)) {
        L_pg = -(1.0f + clip_eps) * A; dL_pg = 0.0f; clipped = 1.0f;
    } else if (A < 0.0f && delta < logf(1.0f - clip_eps)) {
        L_pg = -(1.0f - clip_eps) * A; dL_pg = 0.0f; clipped = 1.0f;
    } else {
        const float ratio = expf(delta);
        L_pg = -ratio * A;
        dL_pg = -ratio * A;
        clipped = 0.0f;
    }

    float kl_tok = 0.0f, dKL = 0.0f;
    if (beta_kl > 0.0f && lp_ref_or_null) {
        const float diff = lp_ref_or_null[g_row] - lp_theta;
        if (fabsf(diff) < 1e-3f) {
            kl_tok = diff * diff * (0.5f + diff * ((1.0f / 6.0f) + diff * (1.0f / 24.0f)));
        } else {
            kl_tok = expm1f(diff) - diff;
        }
        dKL = -beta_kl * expm1f(diff);
    }

    const float L_tok = L_pg + beta_kl * kl_tok;
    const float w_t = in_sc->inv_window_valid * (dL_pg + dKL);
    const float neg_wt_invs = -w_t * inv_s;

    int local_bad = 0;
    if (threadIdx.x == 0) {
        if (!isfinite(L_tok) || !isfinite(kl_tok) || !isfinite(w_t)) local_bad = 1;
        row_metrics[g_row * 4 + 0] = L_tok;
        row_metrics[g_row * 4 + 1] = kl_tok;
        row_metrics[g_row * 4 + 2] = clipped;
        row_metrics[g_row * 4 + 3] = 0.0f;
    }

    const int V8 = V >> 3;
    const int V_aligned8 = V8 << 3;
    const int tgt8 = tgt >> 3;
    const int tgt_lane = tgt & 7;
    for (int v8 = (int)threadIdx.x; v8 < V8; v8 += (int)blockDim.x) {
        const float4 a = z4[v8 * 2];
        const float4 b = z4[v8 * 2 + 1];
        float d[8];
        d[0] = __expf(a.x - m) * neg_wt_invs;
        d[1] = __expf(a.y - m) * neg_wt_invs;
        d[2] = __expf(a.z - m) * neg_wt_invs;
        d[3] = __expf(a.w - m) * neg_wt_invs;
        d[4] = __expf(b.x - m) * neg_wt_invs;
        d[5] = __expf(b.y - m) * neg_wt_invs;
        d[6] = __expf(b.z - m) * neg_wt_invs;
        d[7] = __expf(b.w - m) * neg_wt_invs;
        if (v8 == tgt8) d[tgt_lane] += w_t;
        #pragma unroll
        for (int k = 0; k < 8; ++k) {
            if (!isfinite(d[k]) || fabsf(d[k]) > AT_BF16_MAX) local_bad = 1;
        }
        dz4[v8] = f8_to_bf16_u4(d);
    }
    for (int v = V_aligned8 + (int)threadIdx.x; v < V_pad; v += (int)blockDim.x) {
        if (v < V) {
            float dv = __expf(z[v] - m) * neg_wt_invs;
            if (v == tgt) dv += w_t;
            if (!isfinite(dv) || fabsf(dv) > AT_BF16_MAX) local_bad = 1;
            dz[v] = __float2bfloat16(dv);
        } else {
            dz[v] = __float2bfloat16(0.0f);
        }
    }
    if (local_bad) atomicExch(&state->found_nonfinite, 1u);
}

/* ============================================================================
 * 8. Fixed-Order 1-CTA FP64 Window Metrics Reduction
 * ============================================================================ */
extern "C" __global__ void __launch_bounds__(256)
k_reduce_row_metrics(
    const float *__restrict__ row_metrics,
    double *__restrict__ d_window_accum,
    int M
) {
    /* Deterministic fixed-order reduction: each thread sums a fixed contiguous block */
    __shared__ double s0[256], s1[256], s2[256];
    const int tid = (int)threadIdx.x;
    const int per = (M + 255) / 256;
    const int r0 = tid * per;
    const int r1 = (r0 + per < M) ? (r0 + per) : M;

    double a0 = 0.0, a1 = 0.0, a2 = 0.0;
    for (int r = r0; r < r1; ++r) {
        a0 += (double)row_metrics[r * 4 + 0];
        a1 += (double)row_metrics[r * 4 + 1];
        a2 += (double)row_metrics[r * 4 + 2];
    }
    s0[tid] = a0; s1[tid] = a1; s2[tid] = a2;
    __syncthreads();
    if (tid == 0) {
        double t0 = 0.0, t1 = 0.0, t2 = 0.0;
        for (int i = 0; i < 256; ++i) {
            t0 += s0[i]; t1 += s1[i]; t2 += s2[i];
        }
        d_window_accum[0] += t0;
        d_window_accum[1] += t1;
        d_window_accum[2] += t2;
    }
}

/* ============================================================================
 * 9. Atomic All-or-Nothing 4-Launch AdamW Optimizer
 * ============================================================================ */
struct AtAdamCand {
    float m_c;
    float v_c;
    float p_c;
};

static __device__ __forceinline__ AtAdamCand at_adamw_cand(
    uint64_t i,
    uint64_t n_decay,
    float g_raw,
    float master_i,
    float m_i,
    float v_i,
    float lr,
    float weight_decay,
    float beta1,
    float beta2,
    float eps,
    float clip_coef,
    float bc1_f32,
    float inv_sqrt_bc2_f32
) {
    const float wd = (i < n_decay) ? weight_decay : 0.0f;
    const float g = g_raw * clip_coef;
    const float p_dec = master_i * (1.0f - lr * wd);
    const float m_c = beta1 * m_i + (1.0f - beta1) * g;
    const float v_c = beta2 * v_i + (1.0f - beta2) * g * g;
    const float p_c = p_dec - (lr / bc1_f32) * (m_c / (sqrtf(v_c) * inv_sqrt_bc2_f32 + eps));
    return AtAdamCand{m_c, v_c, p_c};
}

/* Launch 1: 256-CTA x 512-thread vectorized float4 FP64 grad-norm partials */
extern "C" __global__ void __launch_bounds__(512)
k_flat_grad_norm_part(
    const float *__restrict__ grad_slab,
    double *__restrict__ norm_partials,
    AtOptimStepState *__restrict__ state,
    uint64_t n_train
) {
    __shared__ double sm[512];
    const uint64_t cta = (uint64_t)blockIdx.x;
    const uint64_t n_ctas = (uint64_t)gridDim.x;
    const uint64_t n4 = n_train >> 2; /* n_train % 128 == 0 guaranteed */
    const uint64_t chunk4 = (n4 + n_ctas - 1ULL) / n_ctas;
    const uint64_t c0 = cta * chunk4;
    const uint64_t c1 = (c0 + chunk4 < n4) ? (c0 + chunk4) : n4;

    const float4 *g4 = reinterpret_cast<const float4 *>(grad_slab);
    double sum = 0.0;
    int bad = 0;
    for (uint64_t i = c0 + (uint64_t)threadIdx.x; i < c1; i += (uint64_t)blockDim.x) {
        const float4 v = __ldg(&g4[i]);
        if (!isfinite(v.x) || !isfinite(v.y) || !isfinite(v.z) || !isfinite(v.w)) bad = 1;
        sum += (double)v.x * (double)v.x + (double)v.y * (double)v.y
             + (double)v.z * (double)v.z + (double)v.w * (double)v.w;
    }
    if (bad) atomicExch(&state->found_nonfinite, 1u);
    sm[threadIdx.x] = sum;
    __syncthreads();
    if (threadIdx.x == 0) {
        double tot = 0.0;
        for (int t = 0; t < 512; ++t) tot += sm[t];
        norm_partials[cta] = tot;
    }
}

/* Launch 2: 1-CTA FP64 norm finish, candidate staging, interval certificate, and window metric division */
extern "C" __global__ void __launch_bounds__(32)
k_flat_grad_norm_finish(
    const double *__restrict__ norm_partials,
    const double *__restrict__ d_window_accum,
    const AtOptimScalars *__restrict__ opt_sc,
    AtOptimStepState *__restrict__ state,
    AtDeviceOutputSlot *__restrict__ out_slot,
    int mode,
    float max_grad_norm,
    float weight_decay,
    float beta1,
    float beta2,
    float eps
) {
    if (threadIdx.x != 0) return;

    /* Promote post-commit max bounds recorded by the previous committed step */
    if (state->next_bounds_ready != 0u) {
        state->bound_w_bits = state->next_w_bits;
        state->bound_m_bits = state->next_m_bits;
        state->bound_v_bits = state->next_v_bits;
        state->bounds_valid = 1u;
        state->next_bounds_ready = 0u;
    }
    state->next_w_bits = 0u;
    state->next_m_bits = 0u;
    state->next_v_bits = 0u;

    double sum_sq = 0.0;
    for (int i = 0; i < (int)AT_NORM_PART_CTAS; ++i) sum_sq += norm_partials[i];
    const double total_norm = sqrt(sum_sq);
    const double clip_f64 = (max_grad_norm == 0.0f)
        ? 1.0
        : fmin(1.0, (double)max_grad_norm / (total_norm + 1e-6));
    const float clip_coef = (float)clip_f64;

    const uint64_t cand_step = state->step + 1ULL;
    const double cand_b1 = state->b1_pow * (double)beta1;
    const double cand_b2 = state->b2_pow * (double)beta2;
    const float cand_bc1 = (float)(1.0 - cand_b1);
    const float cand_inv_sqrt_bc2 = (float)(1.0 / sqrt(1.0 - cand_b2));

    state->clip_coef = clip_coef;
    state->cand_step = cand_step;
    state->cand_b1_pow = cand_b1;
    state->cand_b2_pow = cand_b2;
    state->cand_bc1_f32 = cand_bc1;
    state->cand_inv_sqrt_bc2_f32 = cand_inv_sqrt_bc2;

    const double inv_vt = (opt_sc->valid_tokens_total > 0ULL) ? (1.0 / (double)opt_sc->valid_tokens_total) : 0.0;
    double loss = 0.0, z_loss = 0.0, kl_mean = 0.0, clip_frac = 0.0;
    if (mode == AT_MODE_GRPO) {
        loss = d_window_accum[0] * inv_vt;
        kl_mean = d_window_accum[1] * inv_vt;
        clip_frac = d_window_accum[2] * inv_vt;
    } else {
        loss = (d_window_accum[0] + d_window_accum[1]) * inv_vt;
        z_loss = d_window_accum[1] * inv_vt;
    }

    if (!isfinite(total_norm) || !isfinite(clip_coef) || !isfinite(loss) ||
        !isfinite(z_loss) || !isfinite(kl_mean) || !isfinite(cand_bc1) || !isfinite(cand_inv_sqrt_bc2)) {
        state->found_nonfinite = 1u;
    }

    /* Sound IEEE-754 interval certificate: proves every candidate (m_c, v_c, p_c) is finite & <= AT_BF16_MAX.
     * Uses the actual rounded FP32 clip_coef (not FP64 clip_f64) and rejects subnormal clip_coef so the
     * certificate strictly upper-bounds every FP32 clipped gradient g_i * clip_coef. */
    uint32_t cert = 0u;
    if (state->found_nonfinite == 0u && state->bounds_valid != 0u &&
        (clip_coef == 1.0f || clip_coef >= 1.0e-30f)) {
        const float lr = opt_sc->lr;
        const float M_w = __uint_as_float(state->bound_w_bits);
        const float M_m = __uint_as_float(state->bound_m_bits);
        const float M_v = __uint_as_float(state->bound_v_bits);
        const double g_max_d = total_norm * (double)clip_coef;
        const float G_max = (float)(g_max_d * (1.0 + 1e-6));
        if (isfinite(lr) && lr >= 0.0f && isfinite(G_max) && eps > 0.0f && cand_bc1 > 0.0f) {
            const float B_m = beta1 * M_m + (1.0f - beta1) * G_max;
            const float B_v = beta2 * M_v + (1.0f - beta2) * G_max * G_max;
            const float B_p = M_w * fmaxf(1.0f, fabsf(1.0f - lr * weight_decay)) + (lr / cand_bc1) * (B_m / eps);
            if (isfinite(B_m) && isfinite(B_v) && isfinite(B_p) &&
                B_m < 1e18f && B_v < 1e34f && B_p < 0.99f * AT_BF16_MAX) {
                cert = 1u;
            }
        }
    }
    state->cert_fast_pass = cert;

    out_slot->loss = loss;
    out_slot->z_loss = z_loss;
    out_slot->kl_mean = kl_mean;
    out_slot->clip_frac = clip_frac;
    out_slot->grad_norm = total_norm;
    out_slot->window_id = opt_sc->window_id;
    out_slot->valid_tokens = opt_sc->valid_tokens_total;
}

/* Launch 3: Vectorized float4 read-only candidate validation (skipped when interval certificate holds) */
extern "C" __global__ void __launch_bounds__(256)
k_flat_adamw_validate(
    const float *__restrict__ master_w,
    const float *__restrict__ grad_slab,
    const float *__restrict__ adam_m,
    const float *__restrict__ adam_v,
    const AtOptimScalars *__restrict__ opt_sc,
    AtOptimStepState *__restrict__ state,
    uint64_t n_decay, uint64_t n_train,
    float weight_decay, float beta1, float beta2, float eps
) {
    if (state->found_nonfinite != 0u || state->cert_fast_pass != 0u) return;
    const float lr = opt_sc->lr;
    const float clip_coef = state->clip_coef;
    const float bc1 = state->cand_bc1_f32;
    const float isbc2 = state->cand_inv_sqrt_bc2_f32;

    const float4 *w4 = reinterpret_cast<const float4 *>(master_w);
    const float4 *g4 = reinterpret_cast<const float4 *>(grad_slab);
    const float4 *m4 = reinterpret_cast<const float4 *>(adam_m);
    const float4 *v4 = reinterpret_cast<const float4 *>(adam_v);
    const uint64_t n4 = n_train >> 2;
    const uint64_t nd4 = n_decay >> 2;

    int bad = 0;
    const uint64_t stride = (uint64_t)gridDim.x * blockDim.x;
    for (uint64_t i4 = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; i4 < n4; i4 += stride) {
        const float4 gw = __ldg(&g4[i4]);
        const float4 ww = __ldg(&w4[i4]);
        const float4 mw = __ldg(&m4[i4]);
        const float4 vw = __ldg(&v4[i4]);
        const uint64_t base = (i4 < nd4) ? 0ULL : n_decay;
        const AtAdamCand c0 = at_adamw_cand(base, n_decay, gw.x, ww.x, mw.x, vw.x, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
        const AtAdamCand c1 = at_adamw_cand(base, n_decay, gw.y, ww.y, mw.y, vw.y, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
        const AtAdamCand c2 = at_adamw_cand(base, n_decay, gw.z, ww.z, mw.z, vw.z, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
        const AtAdamCand c3 = at_adamw_cand(base, n_decay, gw.w, ww.w, mw.w, vw.w, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
        if (!isfinite(c0.m_c) || !isfinite(c0.v_c) || !isfinite(c0.p_c) || fabsf(c0.p_c) > AT_BF16_MAX ||
            !isfinite(c1.m_c) || !isfinite(c1.v_c) || !isfinite(c1.p_c) || fabsf(c1.p_c) > AT_BF16_MAX ||
            !isfinite(c2.m_c) || !isfinite(c2.v_c) || !isfinite(c2.p_c) || fabsf(c2.p_c) > AT_BF16_MAX ||
            !isfinite(c3.m_c) || !isfinite(c3.v_c) || !isfinite(c3.p_c) || fabsf(c3.p_c) > AT_BF16_MAX) {
            bad = 1;
        }
    }
    if (bad) atomicExch(&state->found_nonfinite, 1u);
}

/* Launch 4: Vectorized float4/uint2 atomic all-or-nothing commit + post-commit bound tracking + grad zeroing */
extern "C" __global__ void __launch_bounds__(256)
k_flat_adamw_commit(
    __nv_bfloat16 *__restrict__ bf16_w,
    float *__restrict__ master_w,
    float *__restrict__ grad_slab,
    float *__restrict__ adam_m,
    float *__restrict__ adam_v,
    const AtOptimScalars *__restrict__ opt_sc,
    AtOptimStepState *__restrict__ state,
    AtDeviceOutputSlot *__restrict__ out_slot,
    uint64_t n_decay, uint64_t n_train,
    float weight_decay, float beta1, float beta2, float eps
) {
    const uint32_t nonfin = state->found_nonfinite;
    const uint64_t stride = (uint64_t)gridDim.x * blockDim.x;
    const uint64_t n4 = n_train >> 2;
    const uint64_t nd4 = n_decay >> 2;
    float4 *w4 = reinterpret_cast<float4 *>(master_w);
    float4 *g4 = reinterpret_cast<float4 *>(grad_slab);
    float4 *m4 = reinterpret_cast<float4 *>(adam_m);
    float4 *v4 = reinterpret_cast<float4 *>(adam_v);
    uint2 *bf2 = reinterpret_cast<uint2 *>(bf16_w);
    const float4 z4 = make_float4(0.0f, 0.0f, 0.0f, 0.0f);

    if (nonfin == 0u) {
        const float lr = opt_sc->lr;
        const float clip_coef = state->clip_coef;
        const float bc1 = state->cand_bc1_f32;
        const float isbc2 = state->cand_inv_sqrt_bc2_f32;
        float max_w = 0.0f, max_m = 0.0f, max_v = 0.0f;
        for (uint64_t i4 = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; i4 < n4; i4 += stride) {
            const float4 gw = g4[i4];
            const float4 ww = w4[i4];
            const float4 mw = m4[i4];
            const float4 vw = v4[i4];
            const uint64_t base = (i4 < nd4) ? 0ULL : n_decay;
            const AtAdamCand c0 = at_adamw_cand(base, n_decay, gw.x, ww.x, mw.x, vw.x, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
            const AtAdamCand c1 = at_adamw_cand(base, n_decay, gw.y, ww.y, mw.y, vw.y, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
            const AtAdamCand c2 = at_adamw_cand(base, n_decay, gw.z, ww.z, mw.z, vw.z, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
            const AtAdamCand c3 = at_adamw_cand(base, n_decay, gw.w, ww.w, mw.w, vw.w, lr, weight_decay, beta1, beta2, eps, clip_coef, bc1, isbc2);
            m4[i4] = make_float4(c0.m_c, c1.m_c, c2.m_c, c3.m_c);
            v4[i4] = make_float4(c0.v_c, c1.v_c, c2.v_c, c3.v_c);
            w4[i4] = make_float4(c0.p_c, c1.p_c, c2.p_c, c3.p_c);
            __nv_bfloat162 b0 = __floats2bfloat162_rn(c0.p_c, c1.p_c);
            __nv_bfloat162 b1 = __floats2bfloat162_rn(c2.p_c, c3.p_c);
            const unsigned int bu0 = *reinterpret_cast<unsigned int *>(&b0);
            const unsigned int bu1 = *reinterpret_cast<unsigned int *>(&b1);
            asm volatile("st.global.cs.v2.u32 [%0], {%1, %2};" :: "l"(bf2 + i4), "r"(bu0), "r"(bu1) : "memory");
            asm volatile("st.global.cs.v4.f32 [%0], {%1, %2, %3, %4};" :: "l"(g4 + i4), "f"(0.0f), "f"(0.0f), "f"(0.0f), "f"(0.0f) : "memory");
            max_w = fmaxf(max_w, fmaxf(fmaxf(fabsf(c0.p_c), fabsf(c1.p_c)), fmaxf(fabsf(c2.p_c), fabsf(c3.p_c))));
            max_m = fmaxf(max_m, fmaxf(fmaxf(fabsf(c0.m_c), fabsf(c1.m_c)), fmaxf(fabsf(c2.m_c), fabsf(c3.m_c))));
            max_v = fmaxf(max_v, fmaxf(fmaxf(c0.v_c, c1.v_c), fmaxf(c2.v_c, c3.v_c)));
        }
        /* Warp-reduce max_w/m/v and publish one atomicMax per warp (zero HBM overhead) */
        #pragma unroll
        for (int off = 16; off >= 1; off >>= 1) {
            max_w = fmaxf(max_w, __shfl_xor_sync(0xffffffffu, max_w, off));
            max_m = fmaxf(max_m, __shfl_xor_sync(0xffffffffu, max_m, off));
            max_v = fmaxf(max_v, __shfl_xor_sync(0xffffffffu, max_v, off));
        }
        if (((int)threadIdx.x & 31) == 0) {
            atomicMax(&state->next_w_bits, __float_as_uint(max_w));
            atomicMax(&state->next_m_bits, __float_as_uint(max_m));
            atomicMax(&state->next_v_bits, __float_as_uint(max_v));
        }
        if (blockIdx.x == 0 && threadIdx.x == 0) {
            state->step = state->cand_step;
            state->b1_pow = state->cand_b1_pow;
            state->b2_pow = state->cand_b2_pow;
            state->next_bounds_ready = 1u;
            out_slot->optim_step = state->cand_step;
            out_slot->found_nonfinite = 0u;
            out_slot->step_skipped = 0u;
            out_slot->metrics_valid = 1u;
            out_slot->_pad = 0u;
        }
    } else {
        for (uint64_t i4 = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; i4 < n4; i4 += stride) {
            g4[i4] = z4;
        }
        if (blockIdx.x == 0 && threadIdx.x == 0) {
            out_slot->optim_step = state->step;
            out_slot->found_nonfinite = 1u;
            out_slot->step_skipped = 1u;
            out_slot->metrics_valid = 1u;
            out_slot->_pad = 0u;
        }
    }
}

/* Utility: FP32 -> BF16 cast for weight loading */
extern "C" __global__ void __launch_bounds__(256)
k_cast_f32_to_bf16(const float *__restrict__ src, __nv_bfloat16 *__restrict__ dst, uint64_t n) {
    const uint64_t stride = (uint64_t)gridDim.x * blockDim.x;
    for (uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; i < n; i += stride) {
        dst[i] = __float2bfloat16(src[i]);
    }
}

/* Fast deterministic per-index GPU weight initializer (stateless splitmix64 + Box-Muller) */
static __device__ __forceinline__ float at_stateless_norm(uint64_t seed, uint64_t idx, float std_dev) {
    uint64_t z1 = seed + (idx * 2ULL + 1ULL) * 0x9e3779b97f4a7c15ULL;
    z1 = (z1 ^ (z1 >> 30)) * 0xbf58476d1ce4e5b9ULL;
    z1 = (z1 ^ (z1 >> 27)) * 0x94d049bb133111ebULL;
    z1 ^= (z1 >> 31);
    uint64_t z2 = seed + (idx * 2ULL + 2ULL) * 0x9e3779b97f4a7c15ULL;
    z2 = (z2 ^ (z2 >> 30)) * 0xbf58476d1ce4e5b9ULL;
    z2 = (z2 ^ (z2 >> 27)) * 0x94d049bb133111ebULL;
    z2 ^= (z2 >> 31);
    float u1 = ((float)((z1 >> 40) + 1u)) * (1.0f / 16777217.0f);
    float u2 = ((float)(z2 >> 40)) * (1.0f / 16777216.0f);
    float r = sqrtf(-2.0f * __logf(u1));
    return r * __cosf(6.2831853071795864769f * u2) * std_dev;
}

extern "C" __global__ void __launch_bounds__(256)
k_init_slice_f32(float *__restrict__ dst, uint64_t numel, uint64_t seed, float std_dev, int fill_one) {
    const uint64_t stride = (uint64_t)gridDim.x * blockDim.x;
    for (uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; i < numel; i += stride) {
        dst[i] = fill_one ? 1.0f : at_stateless_norm(seed, i, std_dev);
    }
}

extern "C" __global__ void __launch_bounds__(256)
k_init_slice_bf16(__nv_bfloat16 *__restrict__ dst, uint64_t numel, uint64_t seed, float std_dev, int fill_one) {
    const uint64_t stride = (uint64_t)gridDim.x * blockDim.x;
    for (uint64_t i = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x; i < numel; i += stride) {
        float v = fill_one ? 1.0f : at_stateless_norm(seed, i, std_dev);
        dst[i] = __float2bfloat16(v);
    }
}

} /* namespace at_kern */

#endif /* ALIEN_TRAIN_KERNELS_CUH */
