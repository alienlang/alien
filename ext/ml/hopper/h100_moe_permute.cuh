/*
 * Alien-ML Hopper (sm_90a) MoE Vectorized Permute & Weighted Combine (m40_moe_gate_dispatch)
 *
 * Strict-aliasing-safe 128-bit vectorized BF16 scatter/gather with 64-bit indexing.
 * Every CTA copies one token x K slots (permute) or combines K expert outputs (combine).
 */
#ifndef ALIEN_H100_MOE_PERMUTE_CUH
#define ALIEN_H100_MOE_PERMUTE_CUH

#include "h100_tma_common.cuh"
#include "h100_flash_decode_reduce.cuh"

/* Strict-aliasing-safe 16B load/store + BF16x2 conversion helpers (zero UB!). */
__device__ __forceinline__ float2 h100_u32_bf16x2_to_f2(uint32_t u) {
    __nv_bfloat162 b2;
    memcpy(&b2, &u, 4);
    return __bfloat1622float2(b2);
}

__device__ __forceinline__ uint4 h100_ld_u4_bf16(const uint16_t *p) {
    uint4 v;
    asm volatile("ld.global.nc.v4.u32 {%0,%1,%2,%3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p) : "memory");
    return v;
}

/* Coherent 16B load (no .nc read-only cache) for buffers written earlier in the same kernel. */
__device__ __forceinline__ uint4 h100_ld_u4_bf16_coherent(const uint16_t *p) {
    uint4 v;
    asm volatile("ld.global.v4.u32 {%0,%1,%2,%3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w)
                 : "l"(p) : "memory");
    return v;
}

__device__ __forceinline__ void h100_st_u4_bf16(uint16_t *p, uint4 v) {
    asm volatile("st.global.v4.u32 [%0], {%1,%2,%3,%4};"
                 :: "l"(p), "r"(v.x), "r"(v.y), "r"(v.z), "r"(v.w) : "memory");
}

__global__ void __launch_bounds__(256, 4)
k_h100_moe_permute_bf16(
    const uint16_t *__restrict__ X,
    const int32_t *__restrict__ slot_map,
    const float *__restrict__ topk_w,
    uint16_t *__restrict__ X_perm,
    float *__restrict__ W_perm,
    int N, int D, int K) {

    const int tok = (int)blockIdx.x;
    if (tok >= N) return;
    const int tid = (int)threadIdx.x;

    int slots[8];
    float ws[8];
    #pragma unroll
    for (int k = 0; k < 8; ++k) {
        if (k < K) {
            slots[k] = __ldg(slot_map + (int64_t)tok * K + k);
            ws[k]    = __ldg(topk_w + (int64_t)tok * K + k);
        }
    }
    if (tid < K && W_perm != nullptr) {
        int dst = slots[tid];
        if ((int64_t)dst >= 0 && (int64_t)dst < (int64_t)N * K) W_perm[dst] = ws[tid];
    }

    const uint16_t *src = X + (int64_t)tok * D;
    bool vec_ok = ((D & 7) == 0) && ((((uintptr_t)X | (uintptr_t)X_perm) & 15u) == 0u);
    if (vec_ok) {
        int D8 = D >> 3;
        for (int d = tid; d < D8; d += 256) {
            uint4 v = h100_ld_u4_bf16(src + (int64_t)d * 8);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                if (k >= K) break;
                int dst = slots[k];
                if ((int64_t)dst >= 0 && (int64_t)dst < (int64_t)N * K) {
                    h100_st_u4_bf16(X_perm + (int64_t)dst * D + (int64_t)d * 8, v);
                }
            }
        }
    } else {
        for (int64_t d = tid; d < (int64_t)D; d += 256) {
            uint16_t v = __ldg(src + d);
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                if (k >= K) break;
                int dst = slots[k];
                if ((int64_t)dst >= 0 && (int64_t)dst < (int64_t)N * K) {
                    X_perm[(int64_t)dst * D + d] = v;
                }
            }
        }
    }
}

__global__ void __launch_bounds__(256, 4)
k_h100_moe_combine_bf16(
    const uint16_t *__restrict__ Y_perm,
    const int32_t *__restrict__ slot_map,
    const float *__restrict__ topk_w,
    uint16_t *__restrict__ Y_out,
    int N, int D, int K) {

    const int tok = (int)blockIdx.x;
    if (tok >= N) return;
    const int tid = (int)threadIdx.x;

    int slots[8];
    float ws[8];
    #pragma unroll
    for (int k = 0; k < 8; ++k) {
        if (k < K) {
            slots[k] = __ldg(slot_map + (int64_t)tok * K + k);
            ws[k]    = __ldg(topk_w + (int64_t)tok * K + k);
        }
    }

    uint16_t *dst = Y_out + (int64_t)tok * D;
    bool vec_ok = ((D & 7) == 0) && ((((uintptr_t)Y_perm | (uintptr_t)Y_out) & 15u) == 0u);
    if (vec_ok) {
        int D8 = D >> 3;
        for (int d = tid; d < D8; d += 256) {
            float a0 = 0.f, a1 = 0.f, a2 = 0.f, a3 = 0.f;
            float a4 = 0.f, a5 = 0.f, a6 = 0.f, a7 = 0.f;
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                if (k >= K) break;
                int s = slots[k];
                if ((int64_t)s >= 0 && (int64_t)s < (int64_t)N * K) {
                    float w = ws[k];
                    uint4 v = h100_ld_u4_bf16(Y_perm + (int64_t)s * D + (int64_t)d * 8);
                    float2 f0 = h100_u32_bf16x2_to_f2(v.x), f1 = h100_u32_bf16x2_to_f2(v.y);
                    float2 f2 = h100_u32_bf16x2_to_f2(v.z), f3 = h100_u32_bf16x2_to_f2(v.w);
                    a0 += w * f0.x; a1 += w * f0.y; a2 += w * f1.x; a3 += w * f1.y;
                    a4 += w * f2.x; a5 += w * f2.y; a6 += w * f3.x; a7 += w * f3.y;
                }
            }
            uint4 out;
            out.x = h100_pack2_from_f32<false>(a0, a1); out.y = h100_pack2_from_f32<false>(a2, a3);
            out.z = h100_pack2_from_f32<false>(a4, a5); out.w = h100_pack2_from_f32<false>(a6, a7);
            h100_st_u4_bf16(dst + (int64_t)d * 8, out);
        }
    } else {
        for (int64_t d = tid; d < (int64_t)D; d += 256) {
            float acc = 0.0f;
            #pragma unroll
            for (int k = 0; k < 8; ++k) {
                if (k >= K) break;
                int s = slots[k];
                if ((int64_t)s >= 0 && (int64_t)s < (int64_t)N * K) {
                    __nv_bfloat16 bv;
                    uint16_t raw = __ldg(Y_perm + (int64_t)s * D + d);
                    memcpy(&bv, &raw, 2);
                    acc += ws[k] * __bfloat162float(bv);
                }
            }
            __nv_bfloat16 ob = __float2bfloat16_rn(acc);
            uint16_t raw = 0;
            memcpy(&raw, &ob, 2);
            dst[d] = raw;
        }
    }
}

/* Parallel E-CTA 256-Thread Reduction of block_p_sum[G_tok, E] -> expert_p_sum[E]. */
__global__ void __launch_bounds__(256, 4)
k_h100_moe_aux_loss_reduce(
    const double *__restrict__ block_p_sum,
    double *__restrict__ expert_p_sum,
    int G_tok, int E) {

    const int e    = (int)blockIdx.x;
    const int tid  = (int)threadIdx.x;
    const int lane = tid & 31;
    const int warp = tid >> 5;
    if (e >= E) return;

    double s = 0.0;
    for (int g = tid; g < G_tok; g += 256) s += block_p_sum[(int64_t)g * E + e];
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        unsigned int lo = __double2loint(s), hi = __double2hiint(s);
        s += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
    }
    __shared__ double sm_w[8];
    if (lane == 0) sm_w[warp] = s;
    __syncthreads();
    if (warp == 0) {
        double v = (lane < 8) ? sm_w[lane] : 0.0;
        #pragma unroll
        for (int off = 4; off > 0; off >>= 1) {
            unsigned int lo = __double2loint(v), hi = __double2hiint(v);
            v += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
        }
        if (lane == 0) expert_p_sum[e] = v;
    }
}

/* Parallel 256-Thread O(log 256) Switch Aux-Loss Finalize. */
__global__ void __launch_bounds__(256, 1)
k_h100_moe_aux_loss_finalize(
    const double *__restrict__ expert_p_sum,
    const int32_t *__restrict__ counts,
    float *__restrict__ aux_loss_out,
    int N, int E, int K) {

    const int tid  = (int)threadIdx.x;
    const int lane = tid & 31;
    const int warp = tid >> 5;
    double term = 0.0;
    if (tid < E) {
        double f_e = (double)counts[tid] / ((double)N * (double)K);
        double P_e = expert_p_sum[tid] / (double)N;
        term = f_e * P_e;
    }
    #pragma unroll
    for (int off = 16; off > 0; off >>= 1) {
        unsigned int lo = __double2loint(term), hi = __double2hiint(term);
        term += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
    }
    __shared__ double sm_w[8];
    if (lane == 0) sm_w[warp] = term;
    __syncthreads();
    if (warp == 0) {
        double v = (lane < 8) ? sm_w[lane] : 0.0;
        #pragma unroll
        for (int off = 4; off > 0; off >>= 1) {
            unsigned int lo = __double2loint(v), hi = __double2hiint(v);
            v += __hiloint2double(__shfl_xor_sync(0xFFFFFFFFu, hi, off), __shfl_xor_sync(0xFFFFFFFFu, lo, off));
        }
        if (lane == 0) *aux_loss_out = (float)((double)E * v);
    }
}

#endif /* ALIEN_H100_MOE_PERMUTE_CUH */
