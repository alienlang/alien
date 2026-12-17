#ifndef ALIEN_ML_RT_CUDA_RECSYS_QUANT_H
#define ALIEN_ML_RT_CUDA_RECSYS_QUANT_H

/* -------------------------------------------------------------------------
 * RecSys Quantized Overarch Fusion & Fail-Closed Kernels (sm_80+):
 *   1. RQ_BIAS_ACT_QUANT_S8: fused bias + residual + ReLU/SiLU + SmoothQuant
 *      inv_s + dynamic per-row INT8 quant (x_q, x_scale) with strict per-row
 *      fail-closed NaN/Inf isolation (non-finite row -> x_scale[m] = NaN).
 *   2. RQ_BIAS_ACT_BF16: fused bias + residual + ReLU/SiLU -> bf16/f32 with
 *      strict per-row fail-closed NaN/Inf propagation (even across ReLU(-inf)
 *      or pruned 2:4 columns).
 *   3. RQ_TBE_FP8_FWD_BF16: warp-per-bag OCP E4M3FN FP8 TBE forward directly
 *      into pre-allocated bf16 [B, out_F, D] slots (bit-exact to rt_fp8_decode,
 *      100% CUDA-Graph-capturable).
 *   4. RQ_RMSNORM_QUANT: fused residual + RMSNorm -> optional bf16 out +
 *      optional SmoothQuant dynamic per-row INT8 quant with per-row NaN guard.
 *   5. RQ_WUKONG_FM_BF16: Wukong Factorization Machine pairwise dot-interaction
 *      (X[B,F,Dh] x Y[B,Kr,Dh] -> Z[B,F*Kr] bf16) with per-row NaN guard.
 *   6. RQ_HSTU_ATTN_BF16: causal pointwise SiLU HSTU attention ([B,S,H,Dh]
 *      bf16, FP32 accumulation) with per-row NaN guard.
 *   7. RQ_ACT_BWD_BF16: activation backward (none/ReLU/SiLU) + optional dbias.
 *   8. RQ_BCE_KL_GRAD: fused sigmoid BCE + teacher KL distillation gradient
 *      for on-GPU ranker training & 50-step Sparse-LoRA recovery.
 *
 * RT_RQ_PTX is generated from recsys_quant_kernels.cu below (nvcc 12.8
 * -std=c++17 -arch=sm_80 -ptx -O3, ".version" pinned to 7.0; 0 stack, 0 spills
 * on sm_80 and sm_90).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

#if 0
---- recsys_quant_kernels.cu (CUDA C reference source of RT_RQ_PTX) ----
typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned long long u64;
typedef long long i64;
typedef int i32;
typedef signed char i8;
typedef unsigned char u8;

struct __align__(16) u32x4 { u32 x, y, z, w; };
struct __align__(16) f32x4 { float x, y, z, w; };
struct __align__(8) u32x2 { u32 x, y; };

static __device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ void bar_sync() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float u2f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 f2u(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float bf2f(u16 h) { return u2f(((u32)h) << 16); }
static __device__ __forceinline__ float bflo(u32 w) { return u2f(w << 16); }
static __device__ __forceinline__ float bfhi(u32 w) { return u2f(w & 0xffff0000u); }
static __device__ __forceinline__ u16 f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ u32 pack_bf2(float lo, float hi) {
    u32 r;
    asm("cvt.rn.bf16x2.f32 %0, %1, %2;" : "=r"(r) : "f"(hi), "f"(lo));
    return r;
}
static __device__ __forceinline__ float abs_f32(float x) {
    float a;
    asm("abs.f32 %0, %1;" : "=f"(a) : "f"(x));
    return a;
}
static __device__ __forceinline__ u32 is_nonfinite_f32(float x) {
    return ((f2u(x) & 0x7f800000u) == 0x7f800000u) ? 1u : 0u;
}
static __device__ __forceinline__ float fmax_clean(float a, float b) {
    return (a >= b) ? a : b;
}
static __device__ __forceinline__ float exp_f32(float x) {
    float r;
    float lx = x * 1.4426950408889634f;
    asm("ex2.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(lx));
    return r;
}
static __device__ __forceinline__ float sigmoid_f32(float x) {
    if (x >= 0.0f) {
        float e = exp_f32(-x);
        return 1.0f / (1.0f + e);
    }
    float e = exp_f32(x);
    return e / (1.0f + e);
}
static __device__ __forceinline__ float apply_act_f32(float v, u32 act) {
    if (act == 1u) return (v > 0.0f) ? v : 0.0f;
    if (act == 2u) return v * sigmoid_f32(v);
    return v;
}
static __device__ __forceinline__ float rsqrt_f32(float x) {
    float r;
    asm("rsqrt.approx.ftz.f32 %0, %1;" : "=f"(r) : "f"(x));
    r = r * (1.5f - 0.5f * x * r * r);
    return r;
}
static __device__ __forceinline__ i32 f2i8_clamp(float x) {
    float c = (x > 127.0f) ? 127.0f : ((x < -127.0f) ? -127.0f : x);
    if (!(c == c)) c = 0.0f;
    i32 q;
    asm("cvt.rni.s32.f32 %0, %1;" : "=r"(q) : "f"(c));
    return q;
}
static __device__ __forceinline__ u32 pack_i8x4(float v0, float v1, float v2, float v3) {
    u32 q0 = (u32)f2i8_clamp(v0) & 0xffu;
    u32 q1 = (u32)f2i8_clamp(v1) & 0xffu;
    u32 q2 = (u32)f2i8_clamp(v2) & 0xffu;
    u32 q3 = (u32)f2i8_clamp(v3) & 0xffu;
    return q0 | (q1 << 8) | (q2 << 16) | (q3 << 24);
}
static __device__ __forceinline__ float shfl_bfly_f32(float v, u32 m) {
    float r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=f"(r) : "f"(v), "r"(m));
    return r;
}
static __device__ __forceinline__ u32 shfl_bfly_u32(u32 v, u32 m) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 31, -1;" : "=r"(r) : "r"(v), "r"(m));
    return r;
}
static __device__ __forceinline__ float warp_max_f32(float v) {
    #pragma unroll
    for (u32 m = 16u; m > 0u; m >>= 1) v = fmax_clean(v, shfl_bfly_f32(v, m));
    return v;
}
static __device__ __forceinline__ float warp_sum_f32(float v) {
    #pragma unroll
    for (u32 m = 16u; m > 0u; m >>= 1) v += shfl_bfly_f32(v, m);
    return v;
}
static __device__ __forceinline__ u32 warp_or_u32(u32 v) {
    #pragma unroll
    for (u32 m = 16u; m > 0u; m >>= 1) v |= shfl_bfly_u32(v, m);
    return v;
}
static __device__ __forceinline__ float ld_bias_elem(const void *bias, u32 k, u32 bias_f32) {
    if (!bias) return 0.0f;
    return bias_f32 ? ((const float *)bias)[k] : bf2f(((const u16 *)bias)[k]);
}
static __device__ __forceinline__ float rq_fp8_decode(u32 code) {
    u32 sign = (code & 128u) << 24;
    u32 mag = code & 127u;
    u32 word;
    if (mag == 127u) {
        word = 0x7fc00000u;
    } else if (mag < 8u) {
        word = f2u((float)mag * (1.0f / 512.0f));
    } else {
        word = (mag + (120u << 3)) << 20;
    }
    return u2f(word | sign);
}
static __device__ __forceinline__ void atomic_add_f32(float *p, float v) {
    asm volatile("red.global.add.f32 [%0], %1;" :: "l"(p), "f"(v) : "memory");
}

// =========================================================================
// 1. Fused Bias + Residual + Act + SmoothQuant inv_s + Dynamic Per-Row INT8
//    with strict per-row fail-closed NaN/Inf isolation.
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_bias_act_quant_s8(const u16 * __restrict__ x, const void * __restrict__ bias,
                     const u16 * __restrict__ res, const float * __restrict__ inv_s,
                     u16 * __restrict__ y_bf16, i8 * __restrict__ x_q,
                     float * __restrict__ x_scale,
                     u32 M, u32 K, u32 act, u32 bias_f32) {
    __shared__ float sm_max[8];
    __shared__ u32 sm_bad[8];
    const u32 m = ctaid_x();
    if (m >= M) return;
    const u32 tid = tid_x();
    const u32 lane = tid & 31u;
    const u32 warp = tid >> 5;
    const u64 row_off = (u64)m * (u64)K;

    if ((K & 7u) == 0u && K <= 2048u) {
        const u32 n8 = K >> 3;
        float v0 = 0.0f, v1 = 0.0f, v2 = 0.0f, v3 = 0.0f;
        float v4 = 0.0f, v5 = 0.0f, v6 = 0.0f, v7 = 0.0f;
        float lmax = 0.0f;
        u32 lbad = 0u;
        if (tid < n8) {
            u32x4 px = ((const u32x4 *)(x + row_off))[tid];
            v0 = bflo(px.x); v1 = bfhi(px.x); v2 = bflo(px.y); v3 = bfhi(px.y);
            v4 = bflo(px.z); v5 = bfhi(px.z); v6 = bflo(px.w); v7 = bfhi(px.w);
            lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
            if (bias) {
                u32 k0 = tid << 3;
                float b0, b1, b2, b3, b4, b5, b6, b7;
                if (bias_f32) {
                    f32x4 bf0 = ((const f32x4 *)bias)[tid * 2u];
                    f32x4 bf1 = ((const f32x4 *)bias)[tid * 2u + 1u];
                    b0 = bf0.x; b1 = bf0.y; b2 = bf0.z; b3 = bf0.w;
                    b4 = bf1.x; b5 = bf1.y; b6 = bf1.z; b7 = bf1.w;
                } else {
                    u32x4 pb = ((const u32x4 *)bias)[tid];
                    b0 = bflo(pb.x); b1 = bfhi(pb.x); b2 = bflo(pb.y); b3 = bfhi(pb.y);
                    b4 = bflo(pb.z); b5 = bfhi(pb.z); b6 = bflo(pb.w); b7 = bfhi(pb.w);
                }
                (void)k0;
                v0 += b0; v1 += b1; v2 += b2; v3 += b3;
                v4 += b4; v5 += b5; v6 += b6; v7 += b7;
            }
            if (res) {
                u32x4 pr = ((const u32x4 *)(res + row_off))[tid];
                float r0 = bflo(pr.x), r1 = bfhi(pr.x), r2 = bflo(pr.y), r3 = bfhi(pr.y);
                float r4 = bflo(pr.z), r5 = bfhi(pr.z), r6 = bflo(pr.w), r7 = bfhi(pr.w);
                lbad |= is_nonfinite_f32(r0) | is_nonfinite_f32(r1) | is_nonfinite_f32(r2) | is_nonfinite_f32(r3);
                lbad |= is_nonfinite_f32(r4) | is_nonfinite_f32(r5) | is_nonfinite_f32(r6) | is_nonfinite_f32(r7);
                v0 += r0; v1 += r1; v2 += r2; v3 += r3;
                v4 += r4; v5 += r5; v6 += r6; v7 += r7;
            }
            v0 = apply_act_f32(v0, act); v1 = apply_act_f32(v1, act);
            v2 = apply_act_f32(v2, act); v3 = apply_act_f32(v3, act);
            v4 = apply_act_f32(v4, act); v5 = apply_act_f32(v5, act);
            v6 = apply_act_f32(v6, act); v7 = apply_act_f32(v7, act);
            lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
            if (y_bf16) {
                u32x4 yo;
                yo.x = pack_bf2(v0, v1); yo.y = pack_bf2(v2, v3);
                yo.z = pack_bf2(v4, v5); yo.w = pack_bf2(v6, v7);
                ((u32x4 *)(y_bf16 + row_off))[tid] = yo;
            }
            if (inv_s) {
                f32x4 s0 = ((const f32x4 *)inv_s)[tid * 2u];
                f32x4 s1 = ((const f32x4 *)inv_s)[tid * 2u + 1u];
                v0 *= s0.x; v1 *= s0.y; v2 *= s0.z; v3 *= s0.w;
                v4 *= s1.x; v5 *= s1.y; v6 *= s1.z; v7 *= s1.w;
                lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
                lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
            }
            if (!lbad) {
                lmax = fmax_clean(lmax, abs_f32(v0)); lmax = fmax_clean(lmax, abs_f32(v1));
                lmax = fmax_clean(lmax, abs_f32(v2)); lmax = fmax_clean(lmax, abs_f32(v3));
                lmax = fmax_clean(lmax, abs_f32(v4)); lmax = fmax_clean(lmax, abs_f32(v5));
                lmax = fmax_clean(lmax, abs_f32(v6)); lmax = fmax_clean(lmax, abs_f32(v7));
            }
        }
        lmax = warp_max_f32(lmax);
        lbad = warp_or_u32(lbad);
        if (lane == 0u) { sm_max[warp] = lmax; sm_bad[warp] = lbad; }
        bar_sync();
        float bmax = (tid < 8u) ? sm_max[tid] : 0.0f;
        u32 bbad = (tid < 8u) ? sm_bad[tid] : 0u;
        if (warp == 0u) {
            bmax = warp_max_f32(bmax);
            bbad = warp_or_u32(bbad);
            if (tid == 0u) {
                sm_bad[0] = bbad;
                if (bbad) {
                    x_scale[m] = u2f(0x7fc00000u);
                    sm_max[0] = 0.0f;
                } else {
                    x_scale[m] = (bmax > 0.0f) ? (bmax * (1.0f / 127.0f)) : 1.0f;
                    sm_max[0] = (bmax > 0.0f) ? (127.0f / bmax) : 0.0f;
                }
            }
        }
        bar_sync();
        if (tid < n8) {
            if (sm_bad[0]) {
                u32x2 zq = { 0u, 0u };
                ((u32x2 *)(x_q + row_off))[tid] = zq;
                if (y_bf16) {
                    u32x4 yn = { 0x7fc07fc0u, 0x7fc07fc0u, 0x7fc07fc0u, 0x7fc07fc0u };
                    ((u32x4 *)(y_bf16 + row_off))[tid] = yn;
                }
            } else {
                const float qmul = sm_max[0];
                u32x2 o8;
                o8.x = pack_i8x4(v0 * qmul, v1 * qmul, v2 * qmul, v3 * qmul);
                o8.y = pack_i8x4(v4 * qmul, v5 * qmul, v6 * qmul, v7 * qmul);
                ((u32x2 *)(x_q + row_off))[tid] = o8;
            }
        }
        return;
    }

    float lmax = 0.0f;
    u32 lbad = 0u;
    for (u32 k = tid; k < K; k += 256u) {
        float v = bf2f(x[row_off + k]);
        lbad |= is_nonfinite_f32(v);
        if (bias) v += ld_bias_elem(bias, k, bias_f32);
        if (res) {
            float rv = bf2f(res[row_off + k]);
            lbad |= is_nonfinite_f32(rv);
            v += rv;
        }
        v = apply_act_f32(v, act);
        lbad |= is_nonfinite_f32(v);
        if (y_bf16) y_bf16[row_off + k] = f2bf(v);
        if (inv_s) v *= inv_s[k];
        lbad |= is_nonfinite_f32(v);
        if (!lbad) lmax = fmax_clean(lmax, abs_f32(v));
    }
    lmax = warp_max_f32(lmax);
    lbad = warp_or_u32(lbad);
    if (lane == 0u) { sm_max[warp] = lmax; sm_bad[warp] = lbad; }
    bar_sync();
    float bmax = (tid < 8u) ? sm_max[tid] : 0.0f;
    u32 bbad = (tid < 8u) ? sm_bad[tid] : 0u;
    if (warp == 0u) {
        bmax = warp_max_f32(bmax);
        bbad = warp_or_u32(bbad);
        if (tid == 0u) {
            sm_bad[0] = bbad;
            if (bbad) {
                x_scale[m] = u2f(0x7fc00000u);
                sm_max[0] = 0.0f;
            } else {
                x_scale[m] = (bmax > 0.0f) ? (bmax * (1.0f / 127.0f)) : 1.0f;
                sm_max[0] = (bmax > 0.0f) ? (127.0f / bmax) : 0.0f;
            }
        }
    }
    bar_sync();
    const u32 rbad = sm_bad[0];
    const float qmul = sm_max[0];
    for (u32 k = tid; k < K; k += 256u) {
        if (rbad) {
            x_q[row_off + k] = (i8)0;
            if (y_bf16) y_bf16[row_off + k] = (u16)0x7fc0u;
        } else {
            float v = bf2f(x[row_off + k]);
            if (bias) v += ld_bias_elem(bias, k, bias_f32);
            if (res) v += bf2f(res[row_off + k]);
            v = apply_act_f32(v, act);
            if (inv_s) v *= inv_s[k];
            x_q[row_off + k] = (i8)f2i8_clamp(v * qmul);
        }
    }
}

// =========================================================================
// 2. Fused Bias + Residual + Act -> BF16 / F32 with strict per-row NaN guard
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_bias_act_bf16(const u16 * __restrict__ x, const void * __restrict__ bias,
                 const u16 * __restrict__ res, void * __restrict__ out,
                 u32 M, u32 K, u32 act, u32 bias_f32, u32 out_f32) {
    __shared__ u32 sm_bad[8];
    const u32 m = ctaid_x();
    if (m >= M) return;
    const u32 tid = tid_x();
    const u32 lane = tid & 31u;
    const u32 warp = tid >> 5;
    const u64 row_off = (u64)m * (u64)K;

    if (!out_f32 && (K & 7u) == 0u && K <= 2048u) {
        const u32 n8 = K >> 3;
        float v0 = 0.0f, v1 = 0.0f, v2 = 0.0f, v3 = 0.0f;
        float v4 = 0.0f, v5 = 0.0f, v6 = 0.0f, v7 = 0.0f;
        u32 lbad = 0u;
        if (tid < n8) {
            u32x4 px = ((const u32x4 *)(x + row_off))[tid];
            v0 = bflo(px.x); v1 = bfhi(px.x); v2 = bflo(px.y); v3 = bfhi(px.y);
            v4 = bflo(px.z); v5 = bfhi(px.z); v6 = bflo(px.w); v7 = bfhi(px.w);
            lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
            if (bias) {
                float b0, b1, b2, b3, b4, b5, b6, b7;
                if (bias_f32) {
                    f32x4 bf0 = ((const f32x4 *)bias)[tid * 2u];
                    f32x4 bf1 = ((const f32x4 *)bias)[tid * 2u + 1u];
                    b0 = bf0.x; b1 = bf0.y; b2 = bf0.z; b3 = bf0.w;
                    b4 = bf1.x; b5 = bf1.y; b6 = bf1.z; b7 = bf1.w;
                } else {
                    u32x4 pb = ((const u32x4 *)bias)[tid];
                    b0 = bflo(pb.x); b1 = bfhi(pb.x); b2 = bflo(pb.y); b3 = bfhi(pb.y);
                    b4 = bflo(pb.z); b5 = bfhi(pb.z); b6 = bflo(pb.w); b7 = bfhi(pb.w);
                }
                v0 += b0; v1 += b1; v2 += b2; v3 += b3;
                v4 += b4; v5 += b5; v6 += b6; v7 += b7;
            }
            if (res) {
                u32x4 pr = ((const u32x4 *)(res + row_off))[tid];
                float r0 = bflo(pr.x), r1 = bfhi(pr.x), r2 = bflo(pr.y), r3 = bfhi(pr.y);
                float r4 = bflo(pr.z), r5 = bfhi(pr.z), r6 = bflo(pr.w), r7 = bfhi(pr.w);
                lbad |= is_nonfinite_f32(r0) | is_nonfinite_f32(r1) | is_nonfinite_f32(r2) | is_nonfinite_f32(r3);
                lbad |= is_nonfinite_f32(r4) | is_nonfinite_f32(r5) | is_nonfinite_f32(r6) | is_nonfinite_f32(r7);
                v0 += r0; v1 += r1; v2 += r2; v3 += r3;
                v4 += r4; v5 += r5; v6 += r6; v7 += r7;
            }
            v0 = apply_act_f32(v0, act); v1 = apply_act_f32(v1, act);
            v2 = apply_act_f32(v2, act); v3 = apply_act_f32(v3, act);
            v4 = apply_act_f32(v4, act); v5 = apply_act_f32(v5, act);
            v6 = apply_act_f32(v6, act); v7 = apply_act_f32(v7, act);
            lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
        }
        lbad = warp_or_u32(lbad);
        if (lane == 0u) sm_bad[warp] = lbad;
        bar_sync();
        u32 bbad = (tid < 8u) ? sm_bad[tid] : 0u;
        if (warp == 0u) {
            bbad = warp_or_u32(bbad);
            if (tid == 0u) sm_bad[0] = bbad;
        }
        bar_sync();
        if (tid < n8) {
            u32x4 yo;
            if (sm_bad[0]) {
                yo.x = 0x7fc07fc0u; yo.y = 0x7fc07fc0u;
                yo.z = 0x7fc07fc0u; yo.w = 0x7fc07fc0u;
            } else {
                yo.x = pack_bf2(v0, v1); yo.y = pack_bf2(v2, v3);
                yo.z = pack_bf2(v4, v5); yo.w = pack_bf2(v6, v7);
            }
            ((u32x4 *)((u16 *)out + row_off))[tid] = yo;
        }
        return;
    }

    u32 lbad = 0u;
    for (u32 k = tid; k < K; k += 256u) {
        float v = bf2f(x[row_off + k]);
        lbad |= is_nonfinite_f32(v);
        if (bias) v += ld_bias_elem(bias, k, bias_f32);
        if (res) {
            float rv = bf2f(res[row_off + k]);
            lbad |= is_nonfinite_f32(rv);
            v += rv;
        }
        v = apply_act_f32(v, act);
        lbad |= is_nonfinite_f32(v);
        if (out_f32) ((float *)out)[row_off + k] = v;
        else ((u16 *)out)[row_off + k] = f2bf(v);
    }
    lbad = warp_or_u32(lbad);
    if (lane == 0u) sm_bad[warp] = lbad;
    bar_sync();
    u32 bbad = (tid < 8u) ? sm_bad[tid] : 0u;
    if (warp == 0u) {
        bbad = warp_or_u32(bbad);
        if (tid == 0u) sm_bad[0] = bbad;
    }
    bar_sync();
    if (sm_bad[0]) {
        for (u32 k = tid; k < K; k += 256u) {
            if (out_f32) ((float *)out)[row_off + k] = u2f(0x7fc00000u);
            else ((u16 *)out)[row_off + k] = (u16)0x7fc0u;
        }
    }
}

// =========================================================================
// 3. Warp-per-bag OCP E4M3FN FP8 TBE Forward -> BF16 [B, out_F, D]
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_tbe_fp8_fwd_bf16(const u8 * __restrict__ q_tab, const float * __restrict__ r_sc,
                    const i64 * __restrict__ row_offs, const void * __restrict__ indices,
                    const void * __restrict__ offsets, u16 * __restrict__ out,
                    u32 B, u32 T, u32 D, u32 out_F, u32 out_f_off,
                    u32 mode_mean, u64 total_rows, u64 nnz_cap, u32 idx_i64, u32 off_i64) {
    const u32 tid = tid_x();
    const u32 warp = tid >> 5;
    const u32 lane = tid & 31u;
    const u32 bag = ctaid_x() * 8u + warp;
    const u32 total_bags = T * B;
    if (bag >= total_bags) return;
    const u32 t = bag / B;
    const u32 b = bag - t * B;

    i64 ro0 = row_offs[t];
    i64 ro1 = row_offs[t + 1u];
    if (ro0 < 0 || ro1 < ro0 || (u64)ro1 > total_rows) { ro0 = 0; ro1 = 0; }
    const i64 t_rows = ro1 - ro0;

    i64 s_off = off_i64 ? ((const i64 *)offsets)[bag] : (i64)((const i32 *)offsets)[bag];
    i64 e_off = off_i64 ? ((const i64 *)offsets)[bag + 1u] : (i64)((const i32 *)offsets)[bag + 1u];
    if (e_off < 0) e_off = 0;
    if ((u64)e_off > nnz_cap) e_off = (i64)nnz_cap;
    if (s_off < 0) s_off = 0;
    if (s_off > e_off) s_off = e_off;

    const i64 cnt = e_off - s_off;
    const float inv_c = (mode_mean && cnt > 0) ? (1.0f / (float)cnt) : 1.0f;
    const u64 out_base = ((u64)b * (u64)out_F + (u64)(out_f_off + t)) * (u64)D;

    if ((D & 3u) == 0u) {
        const u32 d4 = D >> 2;
        #pragma unroll 1
        for (u32 c = lane; c < d4; c += 32u) {
            float a0 = 0.0f, a1 = 0.0f, a2 = 0.0f, a3 = 0.0f;
            #pragma unroll 1
            for (i64 p = s_off; p < e_off; ++p) {
                i64 id = idx_i64 ? ((const i64 *)indices)[p] : (i64)((const i32 *)indices)[p];
                if (id >= 0 && id < t_rows) {
                    u64 g_row = (u64)(ro0 + id);
                    float sc = r_sc[g_row];
                    u32 w4 = ((const u32 *)(q_tab + g_row * (u64)D))[c];
                    a0 += rq_fp8_decode(w4 & 0xffu) * sc;
                    a1 += rq_fp8_decode((w4 >> 8) & 0xffu) * sc;
                    a2 += rq_fp8_decode((w4 >> 16) & 0xffu) * sc;
                    a3 += rq_fp8_decode((w4 >> 24) & 0xffu) * sc;
                }
            }
            u32x2 ob;
            ob.x = pack_bf2(a0 * inv_c, a1 * inv_c);
            ob.y = pack_bf2(a2 * inv_c, a3 * inv_c);
            ((u32x2 *)(out + out_base))[c] = ob;
        }
        return;
    }

    #pragma unroll 1
    for (u32 d = lane; d < D; d += 32u) {
        float acc = 0.0f;
        #pragma unroll 1
        for (i64 p = s_off; p < e_off; ++p) {
            i64 id = idx_i64 ? ((const i64 *)indices)[p] : (i64)((const i32 *)indices)[p];
            if (id >= 0 && id < t_rows) {
                u64 g_row = (u64)(ro0 + id);
                acc += rq_fp8_decode((u32)q_tab[g_row * (u64)D + (u64)d]) * r_sc[g_row];
            }
        }
        out[out_base + (u64)d] = f2bf(acc * inv_c);
    }
}

// =========================================================================
// 4. Fused Residual + RMSNorm -> optional BF16 out + optional W8A8 INT8 quant
//    with strict per-row fail-closed NaN/Inf isolation (vectorized u32x4).
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_rmsnorm_quant_bf16(const u16 * __restrict__ x, const u16 * __restrict__ res,
                      const u16 * __restrict__ gamma, const float * __restrict__ inv_s,
                      u16 * __restrict__ out_bf16, i8 * __restrict__ x_q,
                      float * __restrict__ x_scale,
                      u32 M, u32 K, float eps) {
    __shared__ float sm_red[8];
    __shared__ u32 sm_bad[8];
    const u32 m = ctaid_x();
    if (m >= M) return;
    const u32 tid = tid_x();
    const u32 lane = tid & 31u;
    const u32 warp = tid >> 5;
    const u64 row_off = (u64)m * (u64)K;

    if ((K & 7u) == 0u && K <= 2048u) {
        const u32 n8 = K >> 3;
        float v0 = 0.0f, v1 = 0.0f, v2 = 0.0f, v3 = 0.0f;
        float v4 = 0.0f, v5 = 0.0f, v6 = 0.0f, v7 = 0.0f;
        float lsum = 0.0f;
        u32 lbad = 0u;
        if (tid < n8) {
            u32x4 px = ((const u32x4 *)(x + row_off))[tid];
            v0 = bflo(px.x); v1 = bfhi(px.x); v2 = bflo(px.y); v3 = bfhi(px.y);
            v4 = bflo(px.z); v5 = bfhi(px.z); v6 = bflo(px.w); v7 = bfhi(px.w);
            lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
            if (res) {
                u32x4 pr = ((const u32x4 *)(res + row_off))[tid];
                float r0 = bflo(pr.x), r1 = bfhi(pr.x), r2 = bflo(pr.y), r3 = bfhi(pr.y);
                float r4 = bflo(pr.z), r5 = bfhi(pr.z), r6 = bflo(pr.w), r7 = bfhi(pr.w);
                lbad |= is_nonfinite_f32(r0) | is_nonfinite_f32(r1) | is_nonfinite_f32(r2) | is_nonfinite_f32(r3);
                lbad |= is_nonfinite_f32(r4) | is_nonfinite_f32(r5) | is_nonfinite_f32(r6) | is_nonfinite_f32(r7);
                v0 += r0; v1 += r1; v2 += r2; v3 += r3;
                v4 += r4; v5 += r5; v6 += r6; v7 += r7;
            }
            lbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            lbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
            lsum = v0*v0 + v1*v1 + v2*v2 + v3*v3 + v4*v4 + v5*v5 + v6*v6 + v7*v7;
        }
        lsum = warp_sum_f32(lsum);
        lbad = warp_or_u32(lbad);
        if (lane == 0u) { sm_red[warp] = lsum; sm_bad[warp] = lbad; }
        bar_sync();
        float bsum = (tid < 8u) ? sm_red[tid] : 0.0f;
        u32 bbad = (tid < 8u) ? sm_bad[tid] : 0u;
        if (warp == 0u) {
            bsum = warp_sum_f32(bsum);
            bbad = warp_or_u32(bbad);
            if (tid == 0u) {
                sm_bad[0] = bbad | is_nonfinite_f32(bsum);
                sm_red[0] = rsqrt_f32(bsum / (float)K + eps);
            }
        }
        bar_sync();
        const u32 rbad = sm_bad[0];
        const float inv_rms = sm_red[0];
        float lmax = 0.0f;
        u32 qbad = rbad;
        if (tid < n8) {
            u32x4 pg = ((const u32x4 *)gamma)[tid];
            v0 *= inv_rms * bflo(pg.x); v1 *= inv_rms * bfhi(pg.x);
            v2 *= inv_rms * bflo(pg.y); v3 *= inv_rms * bfhi(pg.y);
            v4 *= inv_rms * bflo(pg.z); v5 *= inv_rms * bfhi(pg.z);
            v6 *= inv_rms * bflo(pg.w); v7 *= inv_rms * bfhi(pg.w);
            if (out_bf16) {
                u32x4 yo;
                if (rbad) {
                    yo.x = 0x7fc07fc0u; yo.y = 0x7fc07fc0u; yo.z = 0x7fc07fc0u; yo.w = 0x7fc07fc0u;
                } else {
                    yo.x = pack_bf2(v0, v1); yo.y = pack_bf2(v2, v3);
                    yo.z = pack_bf2(v4, v5); yo.w = pack_bf2(v6, v7);
                }
                ((u32x4 *)(out_bf16 + row_off))[tid] = yo;
            }
            if (x_q) {
                if (inv_s) {
                    f32x4 s0 = ((const f32x4 *)inv_s)[tid * 2u];
                    f32x4 s1 = ((const f32x4 *)inv_s)[tid * 2u + 1u];
                    v0 *= s0.x; v1 *= s0.y; v2 *= s0.z; v3 *= s0.w;
                    v4 *= s1.x; v5 *= s1.y; v6 *= s1.z; v7 *= s1.w;
                }
                qbad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
                qbad |= is_nonfinite_f32(v4) | is_nonfinite_f32(v5) | is_nonfinite_f32(v6) | is_nonfinite_f32(v7);
                if (!qbad) {
                    lmax = fmax_clean(lmax, abs_f32(v0)); lmax = fmax_clean(lmax, abs_f32(v1));
                    lmax = fmax_clean(lmax, abs_f32(v2)); lmax = fmax_clean(lmax, abs_f32(v3));
                    lmax = fmax_clean(lmax, abs_f32(v4)); lmax = fmax_clean(lmax, abs_f32(v5));
                    lmax = fmax_clean(lmax, abs_f32(v6)); lmax = fmax_clean(lmax, abs_f32(v7));
                }
            }
        }
        if (!x_q) return;
        lmax = warp_max_f32(lmax);
        qbad = warp_or_u32(qbad);
        if (lane == 0u) { sm_red[warp] = lmax; sm_bad[warp] = qbad; }
        bar_sync();
        float bmax = (tid < 8u) ? sm_red[tid] : 0.0f;
        u32 bqbad = (tid < 8u) ? sm_bad[tid] : 0u;
        if (warp == 0u) {
            bmax = warp_max_f32(bmax);
            bqbad = warp_or_u32(bqbad);
            if (tid == 0u) {
                sm_bad[0] = bqbad;
                if (bqbad) {
                    x_scale[m] = u2f(0x7fc00000u);
                    sm_red[0] = 0.0f;
                } else {
                    x_scale[m] = (bmax > 0.0f) ? (bmax * (1.0f / 127.0f)) : 1.0f;
                    sm_red[0] = (bmax > 0.0f) ? (127.0f / bmax) : 0.0f;
                }
            }
        }
        bar_sync();
        if (tid < n8) {
            if (sm_bad[0]) {
                u32x2 zq = { 0u, 0u };
                ((u32x2 *)(x_q + row_off))[tid] = zq;
            } else {
                const float qmul = sm_red[0];
                u32x2 o8;
                o8.x = pack_i8x4(v0 * qmul, v1 * qmul, v2 * qmul, v3 * qmul);
                o8.y = pack_i8x4(v4 * qmul, v5 * qmul, v6 * qmul, v7 * qmul);
                ((u32x2 *)(x_q + row_off))[tid] = o8;
            }
        }
        return;
    }

    float lsum = 0.0f;
    u32 lbad = 0u;
    for (u32 k = tid; k < K; k += 256u) {
        float v = bf2f(x[row_off + k]);
        lbad |= is_nonfinite_f32(v);
        if (res) {
            float rv = bf2f(res[row_off + k]);
            lbad |= is_nonfinite_f32(rv);
            v += rv;
        }
        lbad |= is_nonfinite_f32(v);
        lsum += v * v;
    }
    lsum = warp_sum_f32(lsum);
    lbad = warp_or_u32(lbad);
    if (lane == 0u) { sm_red[warp] = lsum; sm_bad[warp] = lbad; }
    bar_sync();
    float bsum = (tid < 8u) ? sm_red[tid] : 0.0f;
    u32 bbad = (tid < 8u) ? sm_bad[tid] : 0u;
    if (warp == 0u) {
        bsum = warp_sum_f32(bsum);
        bbad = warp_or_u32(bbad);
        if (tid == 0u) {
            sm_bad[0] = bbad | is_nonfinite_f32(bsum);
            sm_red[0] = rsqrt_f32(bsum / (float)K + eps);
        }
    }
    bar_sync();
    const u32 rbad = sm_bad[0];
    const float inv_rms = sm_red[0];

    if (!x_q) {
        for (u32 k = tid; k < K; k += 256u) {
            if (rbad) {
                if (out_bf16) out_bf16[row_off + k] = (u16)0x7fc0u;
            } else {
                float v = bf2f(x[row_off + k]);
                if (res) v += bf2f(res[row_off + k]);
                float y = v * inv_rms * bf2f(gamma[k]);
                if (out_bf16) out_bf16[row_off + k] = f2bf(y);
            }
        }
        return;
    }

    float lmax = 0.0f;
    u32 qbad = rbad;
    for (u32 k = tid; k < K; k += 256u) {
        float v = bf2f(x[row_off + k]);
        if (res) v += bf2f(res[row_off + k]);
        float y = v * inv_rms * bf2f(gamma[k]);
        if (out_bf16) out_bf16[row_off + k] = rbad ? (u16)0x7fc0u : f2bf(y);
        if (inv_s) y *= inv_s[k];
        qbad |= is_nonfinite_f32(y);
        if (!qbad) lmax = fmax_clean(lmax, abs_f32(y));
    }
    lmax = warp_max_f32(lmax);
    qbad = warp_or_u32(qbad);
    if (lane == 0u) { sm_red[warp] = lmax; sm_bad[warp] = qbad; }
    bar_sync();
    float bmax = (tid < 8u) ? sm_red[tid] : 0.0f;
    u32 bqbad = (tid < 8u) ? sm_bad[tid] : 0u;
    if (warp == 0u) {
        bmax = warp_max_f32(bmax);
        bqbad = warp_or_u32(bqbad);
        if (tid == 0u) {
            sm_bad[0] = bqbad;
            if (bqbad) {
                x_scale[m] = u2f(0x7fc00000u);
                sm_red[0] = 0.0f;
            } else {
                x_scale[m] = (bmax > 0.0f) ? (bmax * (1.0f / 127.0f)) : 1.0f;
                sm_red[0] = (bmax > 0.0f) ? (127.0f / bmax) : 0.0f;
            }
        }
    }
    bar_sync();
    const u32 fbad = sm_bad[0];
    const float qmul = sm_red[0];
    for (u32 k = tid; k < K; k += 256u) {
        if (fbad) {
            x_q[row_off + k] = (i8)0;
            if (out_bf16) out_bf16[row_off + k] = (u16)0x7fc0u;
        } else {
            float v = bf2f(x[row_off + k]);
            if (res) v += bf2f(res[row_off + k]);
            float y = v * inv_rms * bf2f(gamma[k]);
            if (inv_s) y *= inv_s[k];
            x_q[row_off + k] = (i8)f2i8_clamp(y * qmul);
        }
    }
}

// =========================================================================
// 5. Wukong Factorization Machine Interaction: X[B,F,Dh] x Y[B,Kr,Dh] -> Z[B,F*Kr]
//    Tensor Core mma.sync.m16n8k16 fast path when F%16==0, Kr%8==0, Dh%16==0
//    (1 warp per 16x8 output tile -> ~15x faster than scalar, 0 smem, 0 spills).
// =========================================================================
static __device__ __forceinline__ void mma_bf16_m16n8k16(
    float *d, u32 a0, u32 a1, u32 a2, u32 a3, u32 b0, u32 b1) {
    asm volatile(
        "mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 "
        "{%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, {%0, %1, %2, %3};"
        : "+f"(d[0]), "+f"(d[1]), "+f"(d[2]), "+f"(d[3])
        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}
static __device__ __forceinline__ u32 bf16x2_nonfinite(u32 w) {
    u32 lo = (w & 0x7f80u) == 0x7f80u;
    u32 hi = (w & 0x7f800000u) == 0x7f800000u;
    return lo | hi;
}

extern "C" __global__ void __launch_bounds__(256)
rq_wukong_fm_bf16(const u16 * __restrict__ x, const u16 * __restrict__ y,
                  u16 * __restrict__ out, u32 B, u32 F, u32 Kr, u32 Dh, float scale) {
    const u32 tid = tid_x();
    const u32 warp = tid >> 5;
    const u32 lane = tid & 31u;

    if ((F & 15u) == 0u && (Kr & 7u) == 0u && (Dh & 15u) == 0u) {
        const u32 mt = F >> 4;
        const u32 nt = Kr >> 3;
        const u32 tiles_per_b = mt * nt;
        const u64 gw = (u64)ctaid_x() * 8ULL + (u64)warp;
        const u64 total_w = (u64)B * (u64)tiles_per_b;
        if (gw >= total_w) return;
        const u32 b = (u32)(gw / (u64)tiles_per_b);
        const u32 lt = (u32)(gw - (u64)b * (u64)tiles_per_b);
        const u32 m0 = (lt / nt) << 4;
        const u32 n0 = (lt - (lt / nt) * nt) << 3;
        const u32 g = lane >> 2;
        const u32 t = lane & 3u;
        const u32 dh2 = Dh >> 1;
        const u32 *xb = (const u32 *)(x + (u64)b * (u64)F * (u64)Dh);
        const u32 *yb = (const u32 *)(y + (u64)b * (u64)Kr * (u64)Dh);

        float d[4] = { 0.0f, 0.0f, 0.0f, 0.0f };
        u32 bad = 0u;
        for (u32 k = 0u; k < Dh; k += 16u) {
            const u32 k2 = (k >> 1) + t;
            u32 a0 = xb[(u64)(m0 + g)      * (u64)dh2 + k2];
            u32 a1 = xb[(u64)(m0 + g + 8u) * (u64)dh2 + k2];
            u32 a2 = xb[(u64)(m0 + g)      * (u64)dh2 + k2 + 4u];
            u32 a3 = xb[(u64)(m0 + g + 8u) * (u64)dh2 + k2 + 4u];
            u32 b0 = yb[(u64)(n0 + g)      * (u64)dh2 + k2];
            u32 b1 = yb[(u64)(n0 + g)      * (u64)dh2 + k2 + 4u];
            bad |= bf16x2_nonfinite(a0) | bf16x2_nonfinite(a1) | bf16x2_nonfinite(a2)
                 | bf16x2_nonfinite(a3) | bf16x2_nonfinite(b0) | bf16x2_nonfinite(b1);
            mma_bf16_m16n8k16(d, a0, a1, a2, a3, b0, b1);
        }
        bad = warp_or_u32(bad);
        u32 *ob = (u32 *)(out + (u64)b * (u64)F * (u64)Kr);
        const u32 kr2 = Kr >> 1;
        const u32 c2 = (n0 >> 1) + t;
        u32 o01 = bad ? 0x7fc07fc0u : pack_bf2(d[0] * scale, d[1] * scale);
        u32 o23 = bad ? 0x7fc07fc0u : pack_bf2(d[2] * scale, d[3] * scale);
        ob[(u64)(m0 + g)      * (u64)kr2 + c2] = o01;
        ob[(u64)(m0 + g + 8u) * (u64)kr2 + c2] = o23;
        return;
    }

    const u32 b = ctaid_y();
    const u32 total_p = F * Kr;
    const u32 pair = ctaid_x() * 8u + warp;
    if (b >= B || pair >= total_p) return;
    const u32 f = pair / Kr;
    const u32 kr = pair - f * Kr;
    const u64 x_off = ((u64)b * (u64)F + (u64)f) * (u64)Dh;
    const u64 y_off = ((u64)b * (u64)Kr + (u64)kr) * (u64)Dh;

    float acc = 0.0f;
    u32 bad = 0u;
    for (u32 d = lane; d < Dh; d += 32u) {
        float vx = bf2f(x[x_off + d]);
        float vy = bf2f(y[y_off + d]);
        bad |= is_nonfinite_f32(vx) | is_nonfinite_f32(vy);
        acc += vx * vy;
    }
    acc = warp_sum_f32(acc);
    bad = warp_or_u32(bad);
    if (lane == 0u) {
        out[(u64)b * (u64)total_p + (u64)pair] = bad ? (u16)0x7fc0u : f2bf(acc * scale);
    }
}

// =========================================================================
// 6. Causal Pointwise SiLU HSTU Attention: Q,K,V,O [B, S, H, Dh] BF16
//    Single-pass Q*K^T with 4-register V accumulation for Dh <= 128 (4x faster).
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_hstu_attn_bf16(const u16 * __restrict__ q, const u16 * __restrict__ k,
                  const u16 * __restrict__ v, u16 * __restrict__ out,
                  u32 B, u32 S, u32 H, u32 Dh, float qk_scale, float inv_s) {
    const u32 tid = tid_x();
    const u32 warp = tid >> 5;
    const u32 lane = tid & 31u;
    const u32 q_idx = ctaid_x() * 8u + warp;
    const u32 b = ctaid_y();
    const u32 total_q = S * H;
    if (b >= B || q_idx >= total_q) return;
    const u32 s = q_idx / H;
    const u32 h = q_idx - s * H;
    const u64 b_stride = (u64)S * (u64)H * (u64)Dh;
    const u64 s_stride = (u64)H * (u64)Dh;
    const u64 q_off = (u64)b * b_stride + (u64)s * s_stride + (u64)h * (u64)Dh;

    if (Dh == 128u) {
        float q0 = bf2f(q[q_off + lane]);
        float q1 = bf2f(q[q_off + lane + 32u]);
        float q2 = bf2f(q[q_off + lane + 64u]);
        float q3 = bf2f(q[q_off + lane + 96u]);
        u32 bad = is_nonfinite_f32(q0) | is_nonfinite_f32(q1) | is_nonfinite_f32(q2) | is_nonfinite_f32(q3);
        float o0 = 0.0f, o1 = 0.0f, o2 = 0.0f, o3 = 0.0f;
        #pragma unroll 1
        for (u32 j = 0u; j <= s; ++j) {
            const u64 k_off = (u64)b * b_stride + (u64)j * s_stride + (u64)h * (u64)Dh;
            float k0 = bf2f(k[k_off + lane]);
            float k1 = bf2f(k[k_off + lane + 32u]);
            float k2 = bf2f(k[k_off + lane + 64u]);
            float k3 = bf2f(k[k_off + lane + 96u]);
            bad |= is_nonfinite_f32(k0) | is_nonfinite_f32(k1) | is_nonfinite_f32(k2) | is_nonfinite_f32(k3);
            float dot = warp_sum_f32(q0 * k0 + q1 * k1 + q2 * k2 + q3 * k3);
            float w = apply_act_f32(dot * qk_scale, 2u) * inv_s;
            float v0 = bf2f(v[k_off + lane]);
            float v1 = bf2f(v[k_off + lane + 32u]);
            float v2 = bf2f(v[k_off + lane + 64u]);
            float v3 = bf2f(v[k_off + lane + 96u]);
            bad |= is_nonfinite_f32(v0) | is_nonfinite_f32(v1) | is_nonfinite_f32(v2) | is_nonfinite_f32(v3);
            o0 += w * v0; o1 += w * v1; o2 += w * v2; o3 += w * v3;
        }
        bad = warp_or_u32(bad);
        out[q_off + lane]       = bad ? (u16)0x7fc0u : f2bf(o0);
        out[q_off + lane + 32u] = bad ? (u16)0x7fc0u : f2bf(o1);
        out[q_off + lane + 64u] = bad ? (u16)0x7fc0u : f2bf(o2);
        out[q_off + lane + 96u] = bad ? (u16)0x7fc0u : f2bf(o3);
        return;
    }

    for (u32 d0 = 0u; d0 < Dh; d0 += 32u) {
        float o_val = 0.0f;
        u32 bad = 0u;
        const u32 d = d0 + lane;
        for (u32 j = 0u; j <= s; ++j) {
            const u64 k_off = (u64)b * b_stride + (u64)j * s_stride + (u64)h * (u64)Dh;
            float dot = 0.0f;
            for (u32 c = lane; c < Dh; c += 32u) {
                float qv = bf2f(q[q_off + c]);
                float kv = bf2f(k[k_off + c]);
                bad |= is_nonfinite_f32(qv) | is_nonfinite_f32(kv);
                dot += qv * kv;
            }
            dot = warp_sum_f32(dot);
            float w = apply_act_f32(dot * qk_scale, 2u) * inv_s;
            if (d < Dh) {
                float vv = bf2f(v[k_off + d]);
                bad |= is_nonfinite_f32(vv);
                o_val += w * vv;
            }
        }
        bad = warp_or_u32(bad);
        if (d < Dh) {
            out[q_off + d] = bad ? (u16)0x7fc0u : f2bf(o_val);
        }
    }
}

// =========================================================================
// 7. Activation Backward (none/ReLU/SiLU) + optional dbias accumulation
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_act_bwd_bf16(const u16 * __restrict__ x_pre, const u16 * __restrict__ dy,
                u16 * __restrict__ dx, float * __restrict__ dbias,
                u32 M, u32 K, u32 act) {
    const u32 k = ctaid_x() * 256u + tid_x();
    if (k >= K) return;
    float db = 0.0f;
    for (u32 m = 0u; m < M; ++m) {
        u64 idx = (u64)m * (u64)K + (u64)k;
        float g = bf2f(dy[idx]);
        float x = bf2f(x_pre[idx]);
        float d = g;
        if (act == 1u) {
            d = (x > 0.0f) ? g : 0.0f;
        } else if (act == 2u) {
            float sig = sigmoid_f32(x);
            d = g * (sig * (1.0f + x * (1.0f - sig)));
        }
        dx[idx] = f2bf(d);
        db += d;
    }
    if (dbias) dbias[k] = db;
}

// =========================================================================
// 8. Fused Sigmoid BCE + Teacher KL Distillation Gradient
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_bce_kl_grad(const float * __restrict__ logits, const float * __restrict__ targets,
               const float * __restrict__ teacher, void * __restrict__ dlogits,
               float * __restrict__ out_loss, u32 N, float kl_alpha, u32 d_bf16) {
    __shared__ float sm[8];
    const u32 tid = tid_x();
    const u32 lane = tid & 31u;
    const u32 warp = tid >> 5;
    const u32 idx = ctaid_x() * 256u + tid;
    float inv_n = 1.0f / (float)N;
    float l = 0.0f;
    if (idx < N) {
        float z = logits[idx];
        float y = targets[idx];
        float p = sigmoid_f32(z);
        float g = (1.0f - kl_alpha) * (p - y);
        if (teacher && kl_alpha > 0.0f) {
            float pt = sigmoid_f32(teacher[idx]);
            g += kl_alpha * (p - pt);
        }
        g *= inv_n;
        if (d_bf16) ((u16 *)dlogits)[idx] = f2bf(g);
        else ((float *)dlogits)[idx] = g;
        float az = abs_f32(z);
        float ez = exp_f32(-az);
        float log1p_ez;
        asm("lg2.approx.ftz.f32 %0, %1;" : "=f"(log1p_ez) : "f"(1.0f + ez));
        log1p_ez *= 0.6931471805599453f;
        float pos_z = (z > 0.0f) ? z : 0.0f;
        l = (pos_z - z * y + log1p_ez) * inv_n;
    }
    l = warp_sum_f32(l);
    if (lane == 0u) sm[warp] = l;
    bar_sync();
    float bsum = (tid < 8u) ? sm[tid] : 0.0f;
    if (warp == 0u) {
        bsum = warp_sum_f32(bsum);
        if (tid == 0u && out_loss) atomic_add_f32(out_loss, bsum);
    }
}

// =========================================================================
// 9. Scaled BF16 Elementwise MSE Gradient: dy[i] = (pred[i] - ref[i]) * scale
// =========================================================================
extern "C" __global__ void __launch_bounds__(256)
rq_mse_grad_bf16(const u16 * __restrict__ pred, const u16 * __restrict__ ref,
                 u16 * __restrict__ dy, u64 N, float scale) {
    const u64 idx = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    if (idx >= N) return;
    dy[idx] = f2bf((bf2f(pred[idx]) - bf2f(ref[idx])) * scale);
}
#endif

static const char RT_RQ_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry rq_bias_act_quant_s8(\n"
    "  .param .u64 rq_bias_act_quant_s8_param_0,\n"
    "  .param .u64 rq_bias_act_quant_s8_param_1,\n"
    "  .param .u64 rq_bias_act_quant_s8_param_2,\n"
    "  .param .u64 rq_bias_act_quant_s8_param_3,\n"
    "  .param .u64 rq_bias_act_quant_s8_param_4,\n"
    "  .param .u64 rq_bias_act_quant_s8_param_5,\n"
    "  .param .u64 rq_bias_act_quant_s8_param_6,\n"
    "  .param .u32 rq_bias_act_quant_s8_param_7,\n"
    "  .param .u32 rq_bias_act_quant_s8_param_8,\n"
    "  .param .u32 rq_bias_act_quant_s8_param_9,\n"
    "  .param .u32 rq_bias_act_quant_s8_param_10\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<201>;\n"
    "  .reg .b16   %rs<13>;\n"
    "  .reg .f32   %f<599>;\n"
    "  .reg .b32   %r<354>;\n"
    "  .reg .b64   %rd<110>;\n"
    "  .shared .align 4 .b8 _ZZ20rq_bias_act_quant_s8E6sm_max[32];\n"
    "  .shared .align 4 .b8 _ZZ20rq_bias_act_quant_s8E6sm_bad[32];\n"
    "  ld.param.u64   %rd17, [rq_bias_act_quant_s8_param_0];\n"
    "  ld.param.u64   %rd18, [rq_bias_act_quant_s8_param_1];\n"
    "  ld.param.u64   %rd19, [rq_bias_act_quant_s8_param_2];\n"
    "  ld.param.u64   %rd20, [rq_bias_act_quant_s8_param_3];\n"
    "  ld.param.u64   %rd21, [rq_bias_act_quant_s8_param_4];\n"
    "  ld.param.u64   %rd22, [rq_bias_act_quant_s8_param_5];\n"
    "  ld.param.u64   %rd23, [rq_bias_act_quant_s8_param_6];\n"
    "  ld.param.u32   %r38, [rq_bias_act_quant_s8_param_7];\n"
    "  ld.param.u32   %r34, [rq_bias_act_quant_s8_param_8];\n"
    "  ld.param.u32   %r35, [rq_bias_act_quant_s8_param_9];\n"
    "  ld.param.u32   %r36, [rq_bias_act_quant_s8_param_10];\n"
    "  mov.u32 %r37, %ctaid.x;\n"
    "  setp.ge.u32   %p7, %r37, %r38;\n"
    "  @%p7 bra   $L__BB0_130;\n"
    "  mov.u32 %r350, %tid.x;\n"
    "  shr.u32   %r3, %r350, 5;\n"
    "  cvt.u64.u32   %rd1, %r37;\n"
    "  mul.wide.u32   %rd2, %r37, %r34;\n"
    "  and.b32    %r40, %r34, 7;\n"
    "  setp.eq.s32   %p8, %r40, 0;\n"
    "  setp.lt.u32   %p9, %r34, 2049;\n"
    "  and.pred    %p10, %p9, %p8;\n"
    "  mov.f32   %f596, 0f00000000;\n"
    "  @%p10 bra   $L__BB0_73;\n"
    "  bra.uni   $L__BB0_2;\n"
    "$L__BB0_73:\n"
    "  shr.u32   %r144, %r34, 3;\n"
    "  setp.ge.u32   %p72, %r350, %r144;\n"
    "  cvta.to.global.u64   %rd78, %rd21;\n"
    "  shl.b64   %rd79, %rd2, 1;\n"
    "  add.s64   %rd80, %rd78, %rd79;\n"
    "  mul.wide.u32   %rd81, %r350, 16;\n"
    "  add.s64   %rd15, %rd80, %rd81;\n"
    "  mov.u32   %r143, 0;\n"
    "  mov.f32   %f573, 0f00000000;\n"
    "  mov.f32   %f577, %f573;\n"
    "  mov.f32   %f574, %f573;\n"
    "  mov.f32   %f576, %f573;\n"
    "  mov.f32   %f575, %f573;\n"
    "  mov.f32   %f578, %f573;\n"
    "  mov.f32   %f572, %f573;\n"
    "  mov.f32   %f579, %f573;\n"
    "  mov.u32   %r352, %r143;\n"
    "  @%p72 bra   $L__BB0_114;\n"
    "  cvta.to.global.u64   %rd82, %rd17;\n"
    "  add.s64   %rd84, %rd82, %rd79;\n"
    "  add.s64   %rd86, %rd84, %rd81;\n"
    "  ld.global.nc.v4.u32   {%r161, %r162, %r163, %r164}, [%rd86];\n"
    "  shl.b32   %r145, %r161, 16;\n"
    "  mov.b32 %f575, %r145;\n"
    "  and.b32    %r146, %r161, -65536;\n"
    "  mov.b32 %f576, %r146;\n"
    "  shl.b32   %r147, %r162, 16;\n"
    "  mov.b32 %f574, %r147;\n"
    "  and.b32    %r148, %r162, -65536;\n"
    "  mov.b32 %f577, %r148;\n"
    "  shl.b32   %r149, %r163, 16;\n"
    "  mov.b32 %f573, %r149;\n"
    "  and.b32    %r150, %r163, -65536;\n"
    "  mov.b32 %f578, %r150;\n"
    "  shl.b32   %r151, %r164, 16;\n"
    "  mov.b32 %f572, %r151;\n"
    "  and.b32    %r152, %r164, -65536;\n"
    "  mov.b32 %f579, %r152;\n"
    "  mov.b32 %r153, %f575;\n"
    "  and.b32    %r169, %r153, 2139095040;\n"
    "  setp.eq.s32   %p73, %r169, 2139095040;\n"
    "  mov.b32 %r154, %f576;\n"
    "  and.b32    %r170, %r154, 2139095040;\n"
    "  setp.eq.s32   %p74, %r170, 2139095040;\n"
    "  or.pred    %p75, %p73, %p74;\n"
    "  mov.b32 %r155, %f574;\n"
    "  and.b32    %r171, %r155, 2139095040;\n"
    "  setp.eq.s32   %p76, %r171, 2139095040;\n"
    "  or.pred    %p77, %p75, %p76;\n"
    "  mov.b32 %r156, %f577;\n"
    "  and.b32    %r172, %r156, 2139095040;\n"
    "  setp.eq.s32   %p78, %r172, 2139095040;\n"
    "  or.pred    %p79, %p77, %p78;\n"
    "  mov.b32 %r157, %f573;\n"
    "  and.b32    %r173, %r157, 2139095040;\n"
    "  setp.eq.s32   %p80, %r173, 2139095040;\n"
    "  mov.b32 %r158, %f578;\n"
    "  and.b32    %r174, %r158, 2139095040;\n"
    "  setp.eq.s32   %p81, %r174, 2139095040;\n"
    "  or.pred    %p82, %p80, %p81;\n"
    "  mov.b32 %r159, %f572;\n"
    "  and.b32    %r175, %r159, 2139095040;\n"
    "  setp.eq.s32   %p83, %r175, 2139095040;\n"
    "  or.pred    %p84, %p82, %p83;\n"
    "  mov.b32 %r160, %f579;\n"
    "  and.b32    %r176, %r160, 2139095040;\n"
    "  setp.eq.s32   %p85, %r176, 2139095040;\n"
    "  or.pred    %p86, %p84, %p85;\n"
    "  or.pred    %p199, %p79, %p86;\n"
    "  setp.eq.s64   %p87, %rd18, 0;\n"
    "  @%p87 bra   $L__BB0_79;\n"
    "  setp.eq.s32   %p88, %r36, 0;\n"
    "  @%p88 bra   $L__BB0_77;\n"
    "  cvta.to.global.u64   %rd87, %rd18;\n"
    "  shl.b32   %r177, %r350, 1;\n"
    "  mul.wide.u32   %rd88, %r177, 16;\n"
    "  add.s64   %rd89, %rd87, %rd88;\n"
    "  ld.global.nc.v4.f32   {%f541, %f542, %f543, %f544}, [%rd89];\n"
    "  ld.global.nc.v4.f32   {%f545, %f546, %f547, %f548}, [%rd89+16];\n"
    "  bra.uni   $L__BB0_78;\n"
    "$L__BB0_2:\n"
    "  setp.ge.u32   %p11, %r350, %r34;\n"
    "  mov.f32   %f533, 0f00000000;\n"
    "  mov.u32   %r348, 0;\n"
    "  @%p11 bra   $L__BB0_39;\n"
    "  setp.eq.s64   %p12, %rd18, 0;\n"
    "  @%p12 bra   $L__BB0_23;\n"
    "  cvta.to.global.u64   %rd3, %rd17;\n"
    "  mov.u32   %r348, 0;\n"
    "  mov.f32   %f533, 0f00000000;\n"
    "  mov.u32   %r342, %r350;\n"
    "$L__BB0_5:\n"
    "  cvt.u64.u32   %rd4, %r342;\n"
    "  add.s64   %rd5, %rd2, %rd4;\n"
    "  shl.b64   %rd24, %rd5, 1;\n"
    "  add.s64   %rd25, %rd3, %rd24;\n"
    "  ld.global.nc.u16   %rs1, [%rd25];\n"
    "  cvt.u32.u16   %r45, %rs1;\n"
    "  shl.b32   %r43, %r45, 16;\n"
    "  mov.b32 %f203, %r43;\n"
    "  mov.b32 %r44, %f203;\n"
    "  and.b32    %r46, %r44, 2139095040;\n"
    "  setp.eq.s32   %p13, %r46, 2139095040;\n"
    "  selp.u32   %r47, 1, 0, %p13;\n"
    "  or.b32    %r344, %r348, %r47;\n"
    "  setp.eq.s32   %p14, %r36, 0;\n"
    "  @%p14 bra   $L__BB0_7;\n"
    "  cvta.to.global.u64   %rd26, %rd18;\n"
    "  shl.b64   %rd27, %rd4, 2;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  ld.global.nc.f32   %f523, [%rd28];\n"
    "  bra.uni   $L__BB0_8;\n"
    "$L__BB0_7:\n"
    "  cvta.to.global.u64   %rd29, %rd18;\n"
    "  shl.b64   %rd30, %rd4, 1;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  ld.global.nc.u16   %rs2, [%rd31];\n"
    "  cvt.u32.u16   %r49, %rs2;\n"
    "  shl.b32   %r48, %r49, 16;\n"
    "  mov.b32 %f523, %r48;\n"
    "$L__BB0_8:\n"
    "  add.f32   %f525, %f203, %f523;\n"
    "  setp.eq.s64   %p15, %rd19, 0;\n"
    "  @%p15 bra   $L__BB0_10;\n"
    "  cvta.to.global.u64   %rd32, %rd19;\n"
    "  add.s64   %rd34, %rd32, %rd24;\n"
    "  ld.global.nc.u16   %rs3, [%rd34];\n"
    "  cvt.u32.u16   %r52, %rs3;\n"
    "  shl.b32   %r50, %r52, 16;\n"
    "  mov.b32 %f206, %r50;\n"
    "  mov.b32 %r51, %f206;\n"
    "  and.b32    %r53, %r51, 2139095040;\n"
    "  setp.eq.s32   %p16, %r53, 2139095040;\n"
    "  selp.u32   %r54, 1, 0, %p16;\n"
    "  or.b32    %r344, %r344, %r54;\n"
    "  add.f32   %f525, %f525, %f206;\n"
    "$L__BB0_10:\n"
    "  setp.eq.s32   %p17, %r35, 1;\n"
    "  @%p17 bra   $L__BB0_15;\n"
    "  setp.ne.s32   %p18, %r35, 2;\n"
    "  @%p18 bra   $L__BB0_16;\n"
    "  setp.ltu.f32   %p19, %f525, 0f00000000;\n"
    "  @%p19 bra   $L__BB0_14;\n"
    "  bra.uni   $L__BB0_13;\n"
    "$L__BB0_14:\n"
    "  mul.f32   %f212, %f525, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f211, %f212;\n"
    "  add.f32   %f213, %f211, 0f3F800000;\n"
    "  div.rn.f32   %f10, %f211, %f213;\n"
    "  mul.f32   %f525, %f525, %f10;\n"
    "  bra.uni   $L__BB0_16;\n"
    "$L__BB0_15:\n"
    "  max.f32   %f525, %f525, 0f00000000;\n"
    "  bra.uni   $L__BB0_16;\n"
    "$L__BB0_13:\n"
    "  mul.f32   %f209, %f525, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f208, %f209;\n"
    "  add.f32   %f210, %f208, 0f3F800000;\n"
    "  rcp.rn.f32   %f9, %f210;\n"
    "  mul.f32   %f525, %f525, %f9;\n"
    "$L__BB0_16:\n"
    "  mov.b32 %r55, %f525;\n"
    "  and.b32    %r56, %r55, 2139095040;\n"
    "  setp.eq.s32   %p20, %r56, 2139095040;\n"
    "  selp.u32   %r57, 1, 0, %p20;\n"
    "  or.b32    %r9, %r344, %r57;\n"
    "  setp.eq.s64   %p21, %rd21, 0;\n"
    "  @%p21 bra   $L__BB0_18;\n"
    "  cvt.rn.bf16.f32 %rs4, %f525;\n"
    "  cvta.to.global.u64   %rd35, %rd21;\n"
    "  add.s64   %rd37, %rd35, %rd24;\n"
    "  st.global.u16   [%rd37], %rs4;\n"
    "$L__BB0_18:\n"
    "  setp.eq.s64   %p22, %rd20, 0;\n"
    "  @%p22 bra   $L__BB0_20;\n"
    "  cvta.to.global.u64   %rd38, %rd20;\n"
    "  shl.b64   %rd39, %rd4, 2;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  ld.global.nc.f32   %f216, [%rd40];\n"
    "  mul.f32   %f525, %f525, %f216;\n"
    "$L__BB0_20:\n"
    "  mov.b32 %r58, %f525;\n"
    "  and.b32    %r59, %r58, 2139095040;\n"
    "  setp.eq.s32   %p23, %r59, 2139095040;\n"
    "  selp.u32   %r60, 1, 0, %p23;\n"
    "  or.b32    %r348, %r9, %r60;\n"
    "  setp.ne.s32   %p24, %r348, 0;\n"
    "  @%p24 bra   $L__BB0_22;\n"
    "  abs.f32 %f218, %f525;\n"
    "  setp.ge.f32   %p25, %f533, %f218;\n"
    "  selp.f32   %f533, %f533, %f218, %p25;\n"
    "$L__BB0_22:\n"
    "  cvt.u32.u64   %r61, %rd4;\n"
    "  add.s32   %r342, %r61, 256;\n"
    "  setp.lt.u32   %p26, %r342, %r34;\n"
    "  @%p26 bra   $L__BB0_5;\n"
    "  bra.uni   $L__BB0_39;\n"
    "$L__BB0_23:\n"
    "  cvta.to.global.u64   %rd6, %rd17;\n"
    "  mov.u32   %r348, 0;\n"
    "  mov.f32   %f533, 0f00000000;\n"
    "  mov.u32   %r345, %r350;\n"
    "$L__BB0_24:\n"
    "  cvt.u64.u32   %rd7, %r345;\n"
    "  add.s64   %rd8, %rd2, %rd7;\n"
    "  shl.b64   %rd41, %rd8, 1;\n"
    "  add.s64   %rd42, %rd6, %rd41;\n"
    "  ld.global.nc.u16   %rs5, [%rd42];\n"
    "  cvt.u32.u16   %r65, %rs5;\n"
    "  shl.b32   %r63, %r65, 16;\n"
    "  mov.b32 %f530, %r63;\n"
    "  mov.b32 %r64, %f530;\n"
    "  and.b32    %r66, %r64, 2139095040;\n"
    "  setp.eq.s32   %p27, %r66, 2139095040;\n"
    "  selp.u32   %r67, 1, 0, %p27;\n"
    "  or.b32    %r347, %r348, %r67;\n"
    "  setp.eq.s64   %p28, %rd19, 0;\n"
    "  @%p28 bra   $L__BB0_26;\n"
    "  cvta.to.global.u64   %rd43, %rd19;\n"
    "  add.s64   %rd45, %rd43, %rd41;\n"
    "  ld.global.nc.u16   %rs6, [%rd45];\n"
    "  cvt.u32.u16   %r70, %rs6;\n"
    "  shl.b32   %r68, %r70, 16;\n"
    "  mov.b32 %f223, %r68;\n"
    "  mov.b32 %r69, %f223;\n"
    "  and.b32    %r71, %r69, 2139095040;\n"
    "  setp.eq.s32   %p29, %r71, 2139095040;\n"
    "  selp.u32   %r72, 1, 0, %p29;\n"
    "  or.b32    %r347, %r347, %r72;\n"
    "  add.f32   %f530, %f530, %f223;\n"
    "$L__BB0_26:\n"
    "  setp.eq.s32   %p30, %r35, 1;\n"
    "  @%p30 bra   $L__BB0_31;\n"
    "  setp.ne.s32   %p31, %r35, 2;\n"
    "  @%p31 bra   $L__BB0_32;\n"
    "  setp.ltu.f32   %p32, %f530, 0f00000000;\n"
    "  @%p32 bra   $L__BB0_30;\n"
    "  bra.uni   $L__BB0_29;\n"
    "$L__BB0_30:\n"
    "  mul.f32   %f229, %f530, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f228, %f229;\n"
    "  add.f32   %f230, %f228, 0f3F800000;\n"
    "  div.rn.f32   %f24, %f228, %f230;\n"
    "  mul.f32   %f530, %f530, %f24;\n"
    "  bra.uni   $L__BB0_32;\n"
    "$L__BB0_31:\n"
    "  max.f32   %f530, %f530, 0f00000000;\n"
    "  bra.uni   $L__BB0_32;\n"
    "$L__BB0_29:\n"
    "  mul.f32   %f226, %f530, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f225, %f226;\n"
    "  add.f32   %f227, %f225, 0f3F800000;\n"
    "  rcp.rn.f32   %f23, %f227;\n"
    "  mul.f32   %f530, %f530, %f23;\n"
    "$L__BB0_32:\n"
    "  mov.b32 %r73, %f530;\n"
    "  and.b32    %r74, %r73, 2139095040;\n"
    "  setp.eq.s32   %p33, %r74, 2139095040;\n"
    "  selp.u32   %r75, 1, 0, %p33;\n"
    "  or.b32    %r17, %r347, %r75;\n"
    "  setp.eq.s64   %p34, %rd21, 0;\n"
    "  @%p34 bra   $L__BB0_34;\n"
    "  cvt.rn.bf16.f32 %rs7, %f530;\n"
    "  cvta.to.global.u64   %rd46, %rd21;\n"
    "  add.s64   %rd48, %rd46, %rd41;\n"
    "  st.global.u16   [%rd48], %rs7;\n"
    "$L__BB0_34:\n"
    "  setp.eq.s64   %p35, %rd20, 0;\n"
    "  @%p35 bra   $L__BB0_36;\n"
    "  cvta.to.global.u64   %rd49, %rd20;\n"
    "  shl.b64   %rd50, %rd7, 2;\n"
    "  add.s64   %rd51, %rd49, %rd50;\n"
    "  ld.global.nc.f32   %f233, [%rd51];\n"
    "  mul.f32   %f530, %f530, %f233;\n"
    "$L__BB0_36:\n"
    "  mov.b32 %r76, %f530;\n"
    "  and.b32    %r77, %r76, 2139095040;\n"
    "  setp.eq.s32   %p36, %r77, 2139095040;\n"
    "  selp.u32   %r78, 1, 0, %p36;\n"
    "  or.b32    %r348, %r17, %r78;\n"
    "  setp.ne.s32   %p37, %r348, 0;\n"
    "  @%p37 bra   $L__BB0_38;\n"
    "  abs.f32 %f235, %f530;\n"
    "  setp.ge.f32   %p38, %f533, %f235;\n"
    "  selp.f32   %f533, %f533, %f235, %p38;\n"
    "$L__BB0_38:\n"
    "  cvt.u32.u64   %r79, %rd7;\n"
    "  add.s32   %r345, %r79, 256;\n"
    "  setp.lt.u32   %p39, %r345, %r34;\n"
    "  @%p39 bra   $L__BB0_24;\n"
    "$L__BB0_39:\n"
    "  mov.u32   %r87, 16;\n"
    "  shfl.sync.bfly.b32 %f237, %f533, %r87, 31, -1;\n"
    "  setp.ge.f32   %p40, %f533, %f237;\n"
    "  selp.f32   %f240, %f533, %f237, %p40;\n"
    "  mov.u32   %r90, 8;\n"
    "  shfl.sync.bfly.b32 %f239, %f240, %r90, 31, -1;\n"
    "  setp.ge.f32   %p41, %f240, %f239;\n"
    "  selp.f32   %f242, %f240, %f239, %p41;\n"
    "  mov.u32   %r93, 4;\n"
    "  shfl.sync.bfly.b32 %f241, %f242, %r93, 31, -1;\n"
    "  setp.ge.f32   %p42, %f242, %f241;\n"
    "  selp.f32   %f244, %f242, %f241, %p42;\n"
    "  mov.u32   %r96, 2;\n"
    "  shfl.sync.bfly.b32 %f243, %f244, %r96, 31, -1;\n"
    "  setp.ge.f32   %p43, %f244, %f243;\n"
    "  selp.f32   %f246, %f244, %f243, %p43;\n"
    "  mov.u32   %r99, 1;\n"
    "  shfl.sync.bfly.b32 %f245, %f246, %r99, 31, -1;\n"
    "  setp.ge.f32   %p44, %f246, %f245;\n"
    "  selp.f32   %f34, %f246, %f245, %p44;\n"
    "  shfl.sync.bfly.b32 %r85, %r348, %r87, 31, -1;\n"
    "  or.b32    %r89, %r85, %r348;\n"
    "  shfl.sync.bfly.b32 %r88, %r89, %r90, 31, -1;\n"
    "  or.b32    %r92, %r88, %r89;\n"
    "  shfl.sync.bfly.b32 %r91, %r92, %r93, 31, -1;\n"
    "  or.b32    %r95, %r91, %r92;\n"
    "  shfl.sync.bfly.b32 %r94, %r95, %r96, 31, -1;\n"
    "  or.b32    %r98, %r94, %r95;\n"
    "  shfl.sync.bfly.b32 %r97, %r98, %r99, 31, -1;\n"
    "  or.b32    %r21, %r97, %r98;\n"
    "  and.b32    %r100, %r350, 31;\n"
    "  setp.ne.s32   %p45, %r100, 0;\n"
    "  @%p45 bra   $L__BB0_41;\n"
    "  shl.b32   %r101, %r3, 2;\n"
    "  mov.u32   %r102, _ZZ20rq_bias_act_quant_s8E6sm_max;\n"
    "  add.s32   %r103, %r102, %r101;\n"
    "  st.shared.f32   [%r103], %f34;\n"
    "  mov.u32   %r104, _ZZ20rq_bias_act_quant_s8E6sm_bad;\n"
    "  add.s32   %r105, %r104, %r101;\n"
    "  st.shared.u32   [%r105], %r21;\n"
    "$L__BB0_41:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p46, %r350, 7;\n"
    "  mov.u32   %r349, 0;\n"
    "  mov.f32   %f534, 0f00000000;\n"
    "  @%p46 bra   $L__BB0_43;\n"
    "  shl.b32   %r107, %r350, 2;\n"
    "  mov.u32   %r108, _ZZ20rq_bias_act_quant_s8E6sm_max;\n"
    "  add.s32   %r109, %r108, %r107;\n"
    "  ld.shared.f32   %f534, [%r109];\n"
    "  mov.u32   %r110, _ZZ20rq_bias_act_quant_s8E6sm_bad;\n"
    "  add.s32   %r111, %r110, %r107;\n"
    "  ld.shared.u32   %r349, [%r111];\n"
    "$L__BB0_43:\n"
    "  setp.ne.s32   %p47, %r3, 0;\n"
    "  @%p47 bra   $L__BB0_50;\n"
    "  mov.u32   %r119, 16;\n"
    "  shfl.sync.bfly.b32 %f248, %f534, %r119, 31, -1;\n"
    "  setp.ge.f32   %p48, %f534, %f248;\n"
    "  selp.f32   %f251, %f534, %f248, %p48;\n"
    "  mov.u32   %r122, 8;\n"
    "  shfl.sync.bfly.b32 %f250, %f251, %r122, 31, -1;\n"
    "  setp.ge.f32   %p49, %f251, %f250;\n"
    "  selp.f32   %f253, %f251, %f250, %p49;\n"
    "  mov.u32   %r125, 4;\n"
    "  shfl.sync.bfly.b32 %f252, %f253, %r125, 31, -1;\n"
    "  setp.ge.f32   %p50, %f253, %f252;\n"
    "  selp.f32   %f255, %f253, %f252, %p50;\n"
    "  mov.u32   %r128, 2;\n"
    "  shfl.sync.bfly.b32 %f254, %f255, %r128, 31, -1;\n"
    "  setp.ge.f32   %p51, %f255, %f254;\n"
    "  selp.f32   %f257, %f255, %f254, %p51;\n"
    "  mov.u32   %r131, 1;\n"
    "  shfl.sync.bfly.b32 %f256, %f257, %r131, 31, -1;\n"
    "  setp.ge.f32   %p52, %f257, %f256;\n"
    "  selp.f32   %f37, %f257, %f256, %p52;\n"
    "  shfl.sync.bfly.b32 %r117, %r349, %r119, 31, -1;\n"
    "  or.b32    %r121, %r117, %r349;\n"
    "  shfl.sync.bfly.b32 %r120, %r121, %r122, 31, -1;\n"
    "  or.b32    %r124, %r120, %r121;\n"
    "  shfl.sync.bfly.b32 %r123, %r124, %r125, 31, -1;\n"
    "  or.b32    %r127, %r123, %r124;\n"
    "  shfl.sync.bfly.b32 %r126, %r127, %r128, 31, -1;\n"
    "  or.b32    %r130, %r126, %r127;\n"
    "  shfl.sync.bfly.b32 %r129, %r130, %r131, 31, -1;\n"
    "  or.b32    %r24, %r129, %r130;\n"
    "  setp.ne.s32   %p53, %r350, 0;\n"
    "  @%p53 bra   $L__BB0_50;\n"
    "  st.shared.u32   [_ZZ20rq_bias_act_quant_s8E6sm_bad], %r24;\n"
    "  setp.eq.s32   %p54, %r24, 0;\n"
    "  @%p54 bra   $L__BB0_47;\n"
    "  mov.u32   %r132, 2143289344;\n"
    "  mov.b32 %f258, %r132;\n"
    "  cvta.to.global.u64   %rd52, %rd23;\n"
    "  shl.b64   %rd53, %rd1, 2;\n"
    "  add.s64   %rd54, %rd52, %rd53;\n"
    "  st.global.f32   [%rd54], %f258;\n"
    "  mov.u32   %r133, 0;\n"
    "  st.shared.u32   [_ZZ20rq_bias_act_quant_s8E6sm_max], %r133;\n"
    "  bra.uni   $L__BB0_50;\n"
    "$L__BB0_77:\n"
    "  cvta.to.global.u64   %rd90, %rd18;\n"
    "  add.s64   %rd92, %rd90, %rd81;\n"
    "  ld.global.nc.v4.u32   {%r186, %r187, %r188, %r189}, [%rd92];\n"
    "  shl.b32   %r178, %r186, 16;\n"
    "  mov.b32 %f541, %r178;\n"
    "  and.b32    %r179, %r186, -65536;\n"
    "  mov.b32 %f542, %r179;\n"
    "  shl.b32   %r180, %r187, 16;\n"
    "  mov.b32 %f543, %r180;\n"
    "  and.b32    %r181, %r187, -65536;\n"
    "  mov.b32 %f544, %r181;\n"
    "  shl.b32   %r182, %r188, 16;\n"
    "  mov.b32 %f545, %r182;\n"
    "  and.b32    %r183, %r188, -65536;\n"
    "  mov.b32 %f546, %r183;\n"
    "  shl.b32   %r184, %r189, 16;\n"
    "  mov.b32 %f547, %r184;\n"
    "  and.b32    %r185, %r189, -65536;\n"
    "  mov.b32 %f548, %r185;\n"
    "$L__BB0_78:\n"
    "  add.f32   %f575, %f575, %f541;\n"
    "  add.f32   %f576, %f576, %f542;\n"
    "  add.f32   %f574, %f574, %f543;\n"
    "  add.f32   %f577, %f577, %f544;\n"
    "  add.f32   %f573, %f573, %f545;\n"
    "  add.f32   %f578, %f578, %f546;\n"
    "  add.f32   %f572, %f572, %f547;\n"
    "  add.f32   %f579, %f579, %f548;\n"
    "$L__BB0_79:\n"
    "  setp.eq.s64   %p89, %rd19, 0;\n"
    "  @%p89 bra   $L__BB0_81;\n"
    "  cvta.to.global.u64   %rd93, %rd19;\n"
    "  add.s64   %rd95, %rd93, %rd79;\n"
    "  add.s64   %rd97, %rd95, %rd81;\n"
    "  ld.global.nc.v4.u32   {%r210, %r211, %r212, %r213}, [%rd97];\n"
    "  shl.b32   %r194, %r210, 16;\n"
    "  mov.b32 %f318, %r194;\n"
    "  and.b32    %r195, %r210, -65536;\n"
    "  mov.b32 %f319, %r195;\n"
    "  shl.b32   %r196, %r211, 16;\n"
    "  mov.b32 %f320, %r196;\n"
    "  and.b32    %r197, %r211, -65536;\n"
    "  mov.b32 %f321, %r197;\n"
    "  shl.b32   %r198, %r212, 16;\n"
    "  mov.b32 %f322, %r198;\n"
    "  and.b32    %r199, %r212, -65536;\n"
    "  mov.b32 %f323, %r199;\n"
    "  shl.b32   %r200, %r213, 16;\n"
    "  mov.b32 %f324, %r200;\n"
    "  and.b32    %r201, %r213, -65536;\n"
    "  mov.b32 %f325, %r201;\n"
    "  mov.b32 %r202, %f318;\n"
    "  and.b32    %r218, %r202, 2139095040;\n"
    "  setp.eq.s32   %p90, %r218, 2139095040;\n"
    "  mov.b32 %r203, %f319;\n"
    "  and.b32    %r219, %r203, 2139095040;\n"
    "  setp.eq.s32   %p91, %r219, 2139095040;\n"
    "  or.pred    %p92, %p90, %p91;\n"
    "  mov.b32 %r204, %f320;\n"
    "  and.b32    %r220, %r204, 2139095040;\n"
    "  setp.eq.s32   %p93, %r220, 2139095040;\n"
    "  or.pred    %p94, %p92, %p93;\n"
    "  mov.b32 %r205, %f321;\n"
    "  and.b32    %r221, %r205, 2139095040;\n"
    "  setp.eq.s32   %p95, %r221, 2139095040;\n"
    "  or.pred    %p96, %p94, %p95;\n"
    "  or.pred    %p97, %p199, %p96;\n"
    "  mov.b32 %r206, %f322;\n"
    "  and.b32    %r222, %r206, 2139095040;\n"
    "  setp.eq.s32   %p98, %r222, 2139095040;\n"
    "  mov.b32 %r207, %f323;\n"
    "  and.b32    %r223, %r207, 2139095040;\n"
    "  setp.eq.s32   %p99, %r223, 2139095040;\n"
    "  or.pred    %p100, %p98, %p99;\n"
    "  mov.b32 %r208, %f324;\n"
    "  and.b32    %r224, %r208, 2139095040;\n"
    "  setp.eq.s32   %p101, %r224, 2139095040;\n"
    "  or.pred    %p102, %p100, %p101;\n"
    "  mov.b32 %r209, %f325;\n"
    "  and.b32    %r225, %r209, 2139095040;\n"
    "  setp.eq.s32   %p103, %r225, 2139095040;\n"
    "  or.pred    %p104, %p102, %p103;\n"
    "  or.pred    %p199, %p97, %p104;\n"
    "  add.f32   %f575, %f575, %f318;\n"
    "  add.f32   %f576, %f576, %f319;\n"
    "  add.f32   %f574, %f574, %f320;\n"
    "  add.f32   %f577, %f577, %f321;\n"
    "  add.f32   %f573, %f573, %f322;\n"
    "  add.f32   %f578, %f578, %f323;\n"
    "  add.f32   %f572, %f572, %f324;\n"
    "  add.f32   %f579, %f579, %f325;\n"
    "$L__BB0_81:\n"
    "  setp.eq.s32   %p105, %r35, 1;\n"
    "  @%p105 bra   $L__BB0_107;\n"
    "  setp.ne.s32   %p106, %r35, 2;\n"
    "  @%p106 bra   $L__BB0_108;\n"
    "  setp.ltu.f32   %p107, %f575, 0f00000000;\n"
    "  @%p107 bra   $L__BB0_85;\n"
    "  bra.uni   $L__BB0_84;\n"
    "$L__BB0_85:\n"
    "  mul.f32   %f338, %f575, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f337, %f338;\n"
    "  add.f32   %f339, %f337, 0f3F800000;\n"
    "  div.rn.f32   %f565, %f337, %f339;\n"
    "  bra.uni   $L__BB0_86;\n"
    "$L__BB0_107:\n"
    "  max.f32   %f575, %f575, 0f00000000;\n"
    "  max.f32   %f576, %f576, 0f00000000;\n"
    "  max.f32   %f574, %f574, 0f00000000;\n"
    "  max.f32   %f577, %f577, 0f00000000;\n"
    "  max.f32   %f573, %f573, 0f00000000;\n"
    "  max.f32   %f578, %f578, 0f00000000;\n"
    "  max.f32   %f572, %f572, 0f00000000;\n"
    "  max.f32   %f579, %f579, 0f00000000;\n"
    "  bra.uni   $L__BB0_108;\n"
    "$L__BB0_84:\n"
    "  mul.f32   %f335, %f575, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f334, %f335;\n"
    "  add.f32   %f336, %f334, 0f3F800000;\n"
    "  rcp.rn.f32   %f565, %f336;\n"
    "$L__BB0_86:\n"
    "  mul.f32   %f575, %f575, %f565;\n"
    "  setp.ltu.f32   %p108, %f576, 0f00000000;\n"
    "  @%p108 bra   $L__BB0_88;\n"
    "  bra.uni   $L__BB0_87;\n"
    "$L__BB0_88:\n"
    "  mul.f32   %f344, %f576, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f343, %f344;\n"
    "  add.f32   %f345, %f343, 0f3F800000;\n"
    "  div.rn.f32   %f566, %f343, %f345;\n"
    "  bra.uni   $L__BB0_89;\n"
    "$L__BB0_87:\n"
    "  mul.f32   %f341, %f576, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f340, %f341;\n"
    "  add.f32   %f342, %f340, 0f3F800000;\n"
    "  rcp.rn.f32   %f566, %f342;\n"
    "$L__BB0_89:\n"
    "  mul.f32   %f576, %f576, %f566;\n"
    "  setp.ltu.f32   %p109, %f574, 0f00000000;\n"
    "  @%p109 bra   $L__BB0_91;\n"
    "  bra.uni   $L__BB0_90;\n"
    "$L__BB0_91:\n"
    "  mul.f32   %f350, %f574, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f349, %f350;\n"
    "  add.f32   %f351, %f349, 0f3F800000;\n"
    "  div.rn.f32   %f567, %f349, %f351;\n"
    "  bra.uni   $L__BB0_92;\n"
    "$L__BB0_90:\n"
    "  mul.f32   %f347, %f574, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f346, %f347;\n"
    "  add.f32   %f348, %f346, 0f3F800000;\n"
    "  rcp.rn.f32   %f567, %f348;\n"
    "$L__BB0_92:\n"
    "  mul.f32   %f574, %f574, %f567;\n"
    "  setp.ltu.f32   %p110, %f577, 0f00000000;\n"
    "  @%p110 bra   $L__BB0_94;\n"
    "  bra.uni   $L__BB0_93;\n"
    "$L__BB0_94:\n"
    "  mul.f32   %f356, %f577, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f355, %f356;\n"
    "  add.f32   %f357, %f355, 0f3F800000;\n"
    "  div.rn.f32   %f568, %f355, %f357;\n"
    "  bra.uni   $L__BB0_95;\n"
    "$L__BB0_93:\n"
    "  mul.f32   %f353, %f577, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f352, %f353;\n"
    "  add.f32   %f354, %f352, 0f3F800000;\n"
    "  rcp.rn.f32   %f568, %f354;\n"
    "$L__BB0_95:\n"
    "  mul.f32   %f577, %f577, %f568;\n"
    "  setp.ltu.f32   %p111, %f573, 0f00000000;\n"
    "  @%p111 bra   $L__BB0_97;\n"
    "  bra.uni   $L__BB0_96;\n"
    "$L__BB0_97:\n"
    "  mul.f32   %f362, %f573, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f361, %f362;\n"
    "  add.f32   %f363, %f361, 0f3F800000;\n"
    "  div.rn.f32   %f569, %f361, %f363;\n"
    "  bra.uni   $L__BB0_98;\n"
    "$L__BB0_96:\n"
    "  mul.f32   %f359, %f573, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f358, %f359;\n"
    "  add.f32   %f360, %f358, 0f3F800000;\n"
    "  rcp.rn.f32   %f569, %f360;\n"
    "$L__BB0_98:\n"
    "  mul.f32   %f573, %f573, %f569;\n"
    "  setp.ltu.f32   %p112, %f578, 0f00000000;\n"
    "  @%p112 bra   $L__BB0_100;\n"
    "  bra.uni   $L__BB0_99;\n"
    "$L__BB0_100:\n"
    "  mul.f32   %f368, %f578, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f367, %f368;\n"
    "  add.f32   %f369, %f367, 0f3F800000;\n"
    "  div.rn.f32   %f570, %f367, %f369;\n"
    "  bra.uni   $L__BB0_101;\n"
    "$L__BB0_99:\n"
    "  mul.f32   %f365, %f578, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f364, %f365;\n"
    "  add.f32   %f366, %f364, 0f3F800000;\n"
    "  rcp.rn.f32   %f570, %f366;\n"
    "$L__BB0_101:\n"
    "  mul.f32   %f578, %f578, %f570;\n"
    "  setp.ltu.f32   %p113, %f572, 0f00000000;\n"
    "  @%p113 bra   $L__BB0_103;\n"
    "  bra.uni   $L__BB0_102;\n"
    "$L__BB0_103:\n"
    "  mul.f32   %f374, %f572, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f373, %f374;\n"
    "  add.f32   %f375, %f373, 0f3F800000;\n"
    "  div.rn.f32   %f571, %f373, %f375;\n"
    "  bra.uni   $L__BB0_104;\n"
    "$L__BB0_102:\n"
    "  mul.f32   %f371, %f572, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f370, %f371;\n"
    "  add.f32   %f372, %f370, 0f3F800000;\n"
    "  rcp.rn.f32   %f571, %f372;\n"
    "$L__BB0_104:\n"
    "  mul.f32   %f572, %f572, %f571;\n"
    "  setp.ltu.f32   %p114, %f579, 0f00000000;\n"
    "  @%p114 bra   $L__BB0_106;\n"
    "  bra.uni   $L__BB0_105;\n"
    "$L__BB0_106:\n"
    "  mul.f32   %f380, %f579, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f379, %f380;\n"
    "  add.f32   %f381, %f379, 0f3F800000;\n"
    "  div.rn.f32   %f150, %f379, %f381;\n"
    "  mul.f32   %f579, %f579, %f150;\n"
    "  bra.uni   $L__BB0_108;\n"
    "$L__BB0_105:\n"
    "  mul.f32   %f377, %f579, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f376, %f377;\n"
    "  add.f32   %f378, %f376, 0f3F800000;\n"
    "  rcp.rn.f32   %f149, %f378;\n"
    "  mul.f32   %f579, %f579, %f149;\n"
    "$L__BB0_108:\n"
    "  mov.b32 %r226, %f575;\n"
    "  and.b32    %r234, %r226, 2139095040;\n"
    "  setp.eq.s32   %p115, %r234, 2139095040;\n"
    "  mov.b32 %r227, %f576;\n"
    "  and.b32    %r235, %r227, 2139095040;\n"
    "  setp.eq.s32   %p116, %r235, 2139095040;\n"
    "  or.pred    %p117, %p115, %p116;\n"
    "  mov.b32 %r228, %f574;\n"
    "  and.b32    %r236, %r228, 2139095040;\n"
    "  setp.eq.s32   %p118, %r236, 2139095040;\n"
    "  or.pred    %p119, %p117, %p118;\n"
    "  mov.b32 %r229, %f577;\n"
    "  and.b32    %r237, %r229, 2139095040;\n"
    "  setp.eq.s32   %p120, %r237, 2139095040;\n"
    "  or.pred    %p121, %p119, %p120;\n"
    "  or.pred    %p122, %p199, %p121;\n"
    "  mov.b32 %r230, %f573;\n"
    "  and.b32    %r238, %r230, 2139095040;\n"
    "  setp.eq.s32   %p123, %r238, 2139095040;\n"
    "  mov.b32 %r231, %f578;\n"
    "  and.b32    %r239, %r231, 2139095040;\n"
    "  setp.eq.s32   %p124, %r239, 2139095040;\n"
    "  or.pred    %p125, %p123, %p124;\n"
    "  mov.b32 %r232, %f572;\n"
    "  and.b32    %r240, %r232, 2139095040;\n"
    "  setp.eq.s32   %p126, %r240, 2139095040;\n"
    "  or.pred    %p127, %p125, %p126;\n"
    "  mov.b32 %r233, %f579;\n"
    "  and.b32    %r241, %r233, 2139095040;\n"
    "  setp.eq.s32   %p128, %r241, 2139095040;\n"
    "  or.pred    %p129, %p127, %p128;\n"
    "  or.pred    %p200, %p122, %p129;\n"
    "  setp.eq.s64   %p130, %rd21, 0;\n"
    "  @%p130 bra   $L__BB0_110;\n"
    "  cvt.rn.bf16x2.f32 %r245, %f579, %f572;\n"
    "  cvt.rn.bf16x2.f32 %r244, %f578, %f573;\n"
    "  cvt.rn.bf16x2.f32 %r243, %f577, %f574;\n"
    "  cvt.rn.bf16x2.f32 %r242, %f576, %f575;\n"
    "  st.global.v4.u32   [%rd15], {%r242, %r243, %r244, %r245};\n"
    "$L__BB0_110:\n"
    "  setp.eq.s64   %p131, %rd20, 0;\n"
    "  @%p131 bra   $L__BB0_112;\n"
    "  cvta.to.global.u64   %rd98, %rd20;\n"
    "  shl.b32   %r254, %r350, 1;\n"
    "  mul.wide.u32   %rd99, %r254, 16;\n"
    "  add.s64   %rd100, %rd98, %rd99;\n"
    "  ld.global.nc.v4.f32   {%f406, %f407, %f408, %f409}, [%rd100];\n"
    "  ld.global.nc.v4.f32   {%f414, %f415, %f416, %f417}, [%rd100+16];\n"
    "  mul.f32   %f575, %f575, %f406;\n"
    "  mul.f32   %f576, %f576, %f407;\n"
    "  mul.f32   %f574, %f574, %f408;\n"
    "  mul.f32   %f577, %f577, %f409;\n"
    "  mul.f32   %f573, %f573, %f414;\n"
    "  mul.f32   %f578, %f578, %f415;\n"
    "  mul.f32   %f572, %f572, %f416;\n"
    "  mul.f32   %f579, %f579, %f417;\n"
    "  mov.b32 %r246, %f575;\n"
    "  and.b32    %r255, %r246, 2139095040;\n"
    "  setp.eq.s32   %p132, %r255, 2139095040;\n"
    "  mov.b32 %r247, %f576;\n"
    "  and.b32    %r256, %r247, 2139095040;\n"
    "  setp.eq.s32   %p133, %r256, 2139095040;\n"
    "  or.pred    %p134, %p132, %p133;\n"
    "  mov.b32 %r248, %f574;\n"
    "  and.b32    %r257, %r248, 2139095040;\n"
    "  setp.eq.s32   %p135, %r257, 2139095040;\n"
    "  or.pred    %p136, %p134, %p135;\n"
    "  mov.b32 %r249, %f577;\n"
    "  and.b32    %r258, %r249, 2139095040;\n"
    "  setp.eq.s32   %p137, %r258, 2139095040;\n"
    "  or.pred    %p138, %p136, %p137;\n"
    "  or.pred    %p139, %p200, %p138;\n"
    "  mov.b32 %r250, %f573;\n"
    "  and.b32    %r259, %r250, 2139095040;\n"
    "  setp.eq.s32   %p140, %r259, 2139095040;\n"
    "  mov.b32 %r251, %f578;\n"
    "  and.b32    %r260, %r251, 2139095040;\n"
    "  setp.eq.s32   %p141, %r260, 2139095040;\n"
    "  or.pred    %p142, %p140, %p141;\n"
    "  mov.b32 %r252, %f572;\n"
    "  and.b32    %r261, %r252, 2139095040;\n"
    "  setp.eq.s32   %p143, %r261, 2139095040;\n"
    "  or.pred    %p144, %p142, %p143;\n"
    "  mov.b32 %r253, %f579;\n"
    "  and.b32    %r262, %r253, 2139095040;\n"
    "  setp.eq.s32   %p145, %r262, 2139095040;\n"
    "  or.pred    %p146, %p144, %p145;\n"
    "  or.pred    %p200, %p139, %p146;\n"
    "$L__BB0_112:\n"
    "  mov.u32   %r352, 1;\n"
    "  @%p200 bra   $L__BB0_114;\n"
    "  abs.f32 %f423, %f575;\n"
    "  setp.le.f32   %p147, %f423, 0f00000000;\n"
    "  selp.f32   %f439, 0f00000000, %f423, %p147;\n"
    "  abs.f32 %f425, %f576;\n"
    "  setp.ge.f32   %p148, %f439, %f425;\n"
    "  selp.f32   %f440, %f439, %f425, %p148;\n"
    "  abs.f32 %f427, %f574;\n"
    "  setp.ge.f32   %p149, %f440, %f427;\n"
    "  selp.f32   %f441, %f440, %f427, %p149;\n"
    "  abs.f32 %f429, %f577;\n"
    "  setp.ge.f32   %p150, %f441, %f429;\n"
    "  selp.f32   %f442, %f441, %f429, %p150;\n"
    "  abs.f32 %f431, %f573;\n"
    "  setp.ge.f32   %p151, %f442, %f431;\n"
    "  selp.f32   %f443, %f442, %f431, %p151;\n"
    "  abs.f32 %f433, %f578;\n"
    "  setp.ge.f32   %p152, %f443, %f433;\n"
    "  selp.f32   %f444, %f443, %f433, %p152;\n"
    "  abs.f32 %f435, %f572;\n"
    "  setp.ge.f32   %p153, %f444, %f435;\n"
    "  selp.f32   %f445, %f444, %f435, %p153;\n"
    "  abs.f32 %f437, %f579;\n"
    "  setp.ge.f32   %p154, %f445, %f437;\n"
    "  selp.f32   %f596, %f445, %f437, %p154;\n"
    "  mov.u32   %r352, %r143;\n"
    "$L__BB0_114:\n"
    "  mov.u32   %r272, 16;\n"
    "  shfl.sync.bfly.b32 %f446, %f596, %r272, 31, -1;\n"
    "  setp.ge.f32   %p155, %f596, %f446;\n"
    "  selp.f32   %f449, %f596, %f446, %p155;\n"
    "  mov.u32   %r275, 8;\n"
    "  shfl.sync.bfly.b32 %f448, %f449, %r275, 31, -1;\n"
    "  setp.ge.f32   %p156, %f449, %f448;\n"
    "  selp.f32   %f451, %f449, %f448, %p156;\n"
    "  mov.u32   %r278, 4;\n"
    "  shfl.sync.bfly.b32 %f450, %f451, %r278, 31, -1;\n"
    "  setp.ge.f32   %p157, %f451, %f450;\n"
    "  selp.f32   %f453, %f451, %f450, %p157;\n"
    "  mov.u32   %r281, 2;\n"
    "  shfl.sync.bfly.b32 %f452, %f453, %r281, 31, -1;\n"
    "  setp.ge.f32   %p158, %f453, %f452;\n"
    "  selp.f32   %f455, %f453, %f452, %p158;\n"
    "  mov.u32   %r284, 1;\n"
    "  shfl.sync.bfly.b32 %f454, %f455, %r284, 31, -1;\n"
    "  setp.ge.f32   %p159, %f455, %f454;\n"
    "  selp.f32   %f195, %f455, %f454, %p159;\n"
    "  shfl.sync.bfly.b32 %r270, %r352, %r272, 31, -1;\n"
    "  or.b32    %r274, %r270, %r352;\n"
    "  shfl.sync.bfly.b32 %r273, %r274, %r275, 31, -1;\n"
    "  or.b32    %r277, %r273, %r274;\n"
    "  shfl.sync.bfly.b32 %r276, %r277, %r278, 31, -1;\n"
    "  or.b32    %r280, %r276, %r277;\n"
    "  shfl.sync.bfly.b32 %r279, %r280, %r281, 31, -1;\n"
    "  or.b32    %r283, %r279, %r280;\n"
    "  shfl.sync.bfly.b32 %r282, %r283, %r284, 31, -1;\n"
    "  or.b32    %r30, %r282, %r283;\n"
    "  and.b32    %r285, %r350, 31;\n"
    "  setp.ne.s32   %p160, %r285, 0;\n"
    "  @%p160 bra   $L__BB0_116;\n"
    "  shr.u32   %r286, %r350, 3;\n"
    "  and.b32    %r287, %r286, 536870908;\n"
    "  mov.u32   %r288, _ZZ20rq_bias_act_quant_s8E6sm_max;\n"
    "  add.s32   %r289, %r288, %r287;\n"
    "  st.shared.f32   [%r289], %f195;\n"
    "  mov.u32   %r290, _ZZ20rq_bias_act_quant_s8E6sm_bad;\n"
    "  add.s32   %r291, %r290, %r287;\n"
    "  st.shared.u32   [%r291], %r30;\n"
    "$L__BB0_116:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p161, %r350, 7;\n"
    "  mov.u32   %r353, 0;\n"
    "  mov.f32   %f597, 0f00000000;\n"
    "  @%p161 bra   $L__BB0_118;\n"
    "  shl.b32   %r293, %r350, 2;\n"
    "  mov.u32   %r294, _ZZ20rq_bias_act_quant_s8E6sm_max;\n"
    "  add.s32   %r295, %r294, %r293;\n"
    "  ld.shared.f32   %f597, [%r295];\n"
    "  mov.u32   %r296, _ZZ20rq_bias_act_quant_s8E6sm_bad;\n"
    "  add.s32   %r297, %r296, %r293;\n"
    "  ld.shared.u32   %r353, [%r297];\n"
    "$L__BB0_118:\n"
    "  setp.ne.s32   %p162, %r3, 0;\n"
    "  @%p162 bra   $L__BB0_125;\n"
    "  mov.u32   %r306, 16;\n"
    "  shfl.sync.bfly.b32 %f457, %f597, %r306, 31, -1;\n"
    "  setp.ge.f32   %p163, %f597, %f457;\n"
    "  selp.f32   %f460, %f597, %f457, %p163;\n"
    "  mov.u32   %r309, 8;\n"
    "  shfl.sync.bfly.b32 %f459, %f460, %r309, 31, -1;\n"
    "  setp.ge.f32   %p164, %f460, %f459;\n"
    "  selp.f32   %f462, %f460, %f459, %p164;\n"
    "  mov.u32   %r312, 4;\n"
    "  shfl.sync.bfly.b32 %f461, %f462, %r312, 31, -1;\n"
    "  setp.ge.f32   %p165, %f462, %f461;\n"
    "  selp.f32   %f464, %f462, %f461, %p165;\n"
    "  mov.u32   %r315, 2;\n"
    "  shfl.sync.bfly.b32 %f463, %f464, %r315, 31, -1;\n"
    "  setp.ge.f32   %p166, %f464, %f463;\n"
    "  selp.f32   %f466, %f464, %f463, %p166;\n"
    "  mov.u32   %r318, 1;\n"
    "  shfl.sync.bfly.b32 %f465, %f466, %r318, 31, -1;\n"
    "  setp.ge.f32   %p167, %f466, %f465;\n"
    "  selp.f32   %f198, %f466, %f465, %p167;\n"
    "  shfl.sync.bfly.b32 %r304, %r353, %r306, 31, -1;\n"
    "  or.b32    %r308, %r304, %r353;\n"
    "  shfl.sync.bfly.b32 %r307, %r308, %r309, 31, -1;\n"
    "  or.b32    %r311, %r307, %r308;\n"
    "  shfl.sync.bfly.b32 %r310, %r311, %r312, 31, -1;\n"
    "  or.b32    %r314, %r310, %r311;\n"
    "  shfl.sync.bfly.b32 %r313, %r314, %r315, 31, -1;\n"
    "  or.b32    %r317, %r313, %r314;\n"
    "  shfl.sync.bfly.b32 %r316, %r317, %r318, 31, -1;\n"
    "  or.b32    %r33, %r316, %r317;\n"
    "  setp.ne.s32   %p168, %r350, 0;\n"
    "  @%p168 bra   $L__BB0_125;\n"
    "  st.shared.u32   [_ZZ20rq_bias_act_quant_s8E6sm_bad], %r33;\n"
    "  setp.eq.s32   %p169, %r33, 0;\n"
    "  @%p169 bra   $L__BB0_122;\n"
    "  mov.u32   %r319, 2143289344;\n"
    "  mov.b32 %f467, %r319;\n"
    "  cvta.to.global.u64   %rd101, %rd23;\n"
    "  shl.b64   %rd102, %rd1, 2;\n"
    "  add.s64   %rd103, %rd101, %rd102;\n"
    "  st.global.f32   [%rd103], %f467;\n"
    "  mov.u32   %r320, 0;\n"
    "  st.shared.u32   [_ZZ20rq_bias_act_quant_s8E6sm_max], %r320;\n"
    "  bra.uni   $L__BB0_125;\n"
    "$L__BB0_47:\n"
    "  setp.leu.f32   %p55, %f37, 0f00000000;\n"
    "  setp.gt.f32   %p56, %f37, 0f00000000;\n"
    "  mov.f32   %f535, 0f00000000;\n"
    "  mul.f32   %f260, %f37, 0f3C010204;\n"
    "  selp.f32   %f261, %f260, 0f3F800000, %p56;\n"
    "  cvta.to.global.u64   %rd55, %rd23;\n"
    "  shl.b64   %rd56, %rd1, 2;\n"
    "  add.s64   %rd57, %rd55, %rd56;\n"
    "  st.global.f32   [%rd57], %f261;\n"
    "  @%p55 bra   $L__BB0_49;\n"
    "  mov.f32   %f262, 0f42FE0000;\n"
    "  div.rn.f32   %f535, %f262, %f37;\n"
    "$L__BB0_49:\n"
    "  st.shared.f32   [_ZZ20rq_bias_act_quant_s8E6sm_max], %f535;\n"
    "$L__BB0_50:\n"
    "  bar.sync 0;\n"
    "  @%p11 bra   $L__BB0_130;\n"
    "  ld.shared.u32   %r134, [_ZZ20rq_bias_act_quant_s8E6sm_bad];\n"
    "  setp.eq.s32   %p58, %r134, 0;\n"
    "  @%p58 bra   $L__BB0_56;\n"
    "  cvta.to.global.u64   %rd9, %rd22;\n"
    "  cvta.to.global.u64   %rd60, %rd21;\n"
    "$L__BB0_53:\n"
    "  cvt.u64.u32   %rd58, %r350;\n"
    "  add.s64   %rd10, %rd2, %rd58;\n"
    "  add.s64   %rd59, %rd9, %rd10;\n"
    "  mov.u16   %rs8, 0;\n"
    "  st.global.u8   [%rd59], %rs8;\n"
    "  setp.eq.s64   %p59, %rd21, 0;\n"
    "  @%p59 bra   $L__BB0_55;\n"
    "  shl.b64   %rd61, %rd10, 1;\n"
    "  add.s64   %rd62, %rd60, %rd61;\n"
    "  mov.u16   %rs9, 32704;\n"
    "  st.global.u16   [%rd62], %rs9;\n"
    "$L__BB0_55:\n"
    "  add.s32   %r350, %r350, 256;\n"
    "  setp.lt.u32   %p60, %r350, %r34;\n"
    "  @%p60 bra   $L__BB0_53;\n"
    "  bra.uni   $L__BB0_130;\n"
    "$L__BB0_56:\n"
    "  ld.shared.f32   %f40, [_ZZ20rq_bias_act_quant_s8E6sm_max];\n"
    "  cvta.to.global.u64   %rd11, %rd22;\n"
    "  cvta.to.global.u64   %rd12, %rd17;\n"
    "$L__BB0_57:\n"
    "  cvt.u64.u32   %rd13, %r350;\n"
    "  add.s64   %rd14, %rd2, %rd13;\n"
    "  shl.b64   %rd63, %rd14, 1;\n"
    "  add.s64   %rd64, %rd12, %rd63;\n"
    "  ld.global.nc.u16   %rs10, [%rd64];\n"
    "  cvt.u32.u16   %r136, %rs10;\n"
    "  shl.b32   %r135, %r136, 16;\n"
    "  mov.b32 %f539, %r135;\n"
    "  setp.eq.s64   %p61, %rd18, 0;\n"
    "  @%p61 bra   $L__BB0_62;\n"
    "  setp.eq.s32   %p62, %r36, 0;\n"
    "  @%p62 bra   $L__BB0_60;\n"
    "  cvta.to.global.u64   %rd65, %rd18;\n"
    "  shl.b64   %rd66, %rd13, 2;\n"
    "  add.s64   %rd67, %rd65, %rd66;\n"
    "  ld.global.nc.f32   %f536, [%rd67];\n"
    "  bra.uni   $L__BB0_61;\n"
    "$L__BB0_60:\n"
    "  cvta.to.global.u64   %rd68, %rd18;\n"
    "  shl.b64   %rd69, %rd13, 1;\n"
    "  add.s64   %rd70, %rd68, %rd69;\n"
    "  ld.global.nc.u16   %rs11, [%rd70];\n"
    "  cvt.u32.u16   %r138, %rs11;\n"
    "  shl.b32   %r137, %r138, 16;\n"
    "  mov.b32 %f536, %r137;\n"
    "$L__BB0_61:\n"
    "  add.f32   %f539, %f539, %f536;\n"
    "$L__BB0_62:\n"
    "  setp.eq.s64   %p63, %rd19, 0;\n"
    "  @%p63 bra   $L__BB0_64;\n"
    "  cvta.to.global.u64   %rd71, %rd19;\n"
    "  add.s64   %rd73, %rd71, %rd63;\n"
    "  ld.global.nc.u16   %rs12, [%rd73];\n"
    "  cvt.u32.u16   %r140, %rs12;\n"
    "  shl.b32   %r139, %r140, 16;\n"
    "  mov.b32 %f265, %r139;\n"
    "  add.f32   %f539, %f539, %f265;\n"
    "$L__BB0_64:\n"
    "  setp.eq.s32   %p64, %r35, 1;\n"
    "  @%p64 bra   $L__BB0_69;\n"
    "  setp.ne.s32   %p65, %r35, 2;\n"
    "  @%p65 bra   $L__BB0_70;\n"
    "  setp.ltu.f32   %p66, %f539, 0f00000000;\n"
    "  @%p66 bra   $L__BB0_68;\n"
    "  bra.uni   $L__BB0_67;\n"
    "$L__BB0_68:\n"
    "  mul.f32   %f270, %f539, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f269, %f270;\n"
    "  add.f32   %f271, %f269, 0f3F800000;\n"
    "  div.rn.f32   %f50, %f269, %f271;\n"
    "  mul.f32   %f539, %f539, %f50;\n"
    "  bra.uni   $L__BB0_70;\n"
    "$L__BB0_69:\n"
    "  max.f32   %f539, %f539, 0f00000000;\n"
    "  bra.uni   $L__BB0_70;\n"
    "$L__BB0_67:\n"
    "  mul.f32   %f267, %f539, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f266, %f267;\n"
    "  add.f32   %f268, %f266, 0f3F800000;\n"
    "  rcp.rn.f32   %f49, %f268;\n"
    "  mul.f32   %f539, %f539, %f49;\n"
    "$L__BB0_70:\n"
    "  setp.eq.s64   %p67, %rd20, 0;\n"
    "  @%p67 bra   $L__BB0_72;\n"
    "  cvta.to.global.u64   %rd74, %rd20;\n"
    "  shl.b64   %rd75, %rd13, 2;\n"
    "  add.s64   %rd76, %rd74, %rd75;\n"
    "  ld.global.nc.f32   %f272, [%rd76];\n"
    "  mul.f32   %f539, %f539, %f272;\n"
    "$L__BB0_72:\n"
    "  mul.f32   %f274, %f40, %f539;\n"
    "  setp.gt.f32   %p68, %f274, 0f42FE0000;\n"
    "  setp.lt.f32   %p69, %f274, 0fC2FE0000;\n"
    "  selp.f32   %f275, 0fC2FE0000, %f274, %p69;\n"
    "  selp.f32   %f276, 0f42FE0000, %f275, %p68;\n"
    "  setp.num.f32   %p70, %f276, %f276;\n"
    "  selp.f32   %f273, %f276, 0f00000000, %p70;\n"
    "  cvt.rni.s32.f32 %r141, %f273;\n"
    "  add.s64   %rd77, %rd11, %rd14;\n"
    "  st.global.u8   [%rd77], %r141;\n"
    "  cvt.u32.u64   %r142, %rd13;\n"
    "  add.s32   %r350, %r142, 256;\n"
    "  setp.lt.u32   %p71, %r350, %r34;\n"
    "  @%p71 bra   $L__BB0_57;\n"
    "  bra.uni   $L__BB0_130;\n"
    "$L__BB0_122:\n"
    "  setp.leu.f32   %p170, %f198, 0f00000000;\n"
    "  setp.gt.f32   %p171, %f198, 0f00000000;\n"
    "  mov.f32   %f598, 0f00000000;\n"
    "  mul.f32   %f469, %f198, 0f3C010204;\n"
    "  selp.f32   %f470, %f469, 0f3F800000, %p171;\n"
    "  cvta.to.global.u64   %rd104, %rd23;\n"
    "  shl.b64   %rd105, %rd1, 2;\n"
    "  add.s64   %rd106, %rd104, %rd105;\n"
    "  st.global.f32   [%rd106], %f470;\n"
    "  @%p170 bra   $L__BB0_124;\n"
    "  mov.f32   %f471, 0f42FE0000;\n"
    "  div.rn.f32   %f598, %f471, %f198;\n"
    "$L__BB0_124:\n"
    "  st.shared.f32   [_ZZ20rq_bias_act_quant_s8E6sm_max], %f598;\n"
    "$L__BB0_125:\n"
    "  bar.sync 0;\n"
    "  @%p72 bra   $L__BB0_130;\n"
    "  ld.shared.u32   %r322, [_ZZ20rq_bias_act_quant_s8E6sm_bad];\n"
    "  setp.eq.s32   %p173, %r322, 0;\n"
    "  cvta.to.global.u64   %rd107, %rd22;\n"
    "  add.s64   %rd108, %rd107, %rd2;\n"
    "  mul.wide.u32   %rd109, %r350, 8;\n"
    "  add.s64   %rd16, %rd108, %rd109;\n"
    "  @%p173 bra   $L__BB0_129;\n"
    "  mov.u32   %r323, 0;\n"
    "  st.global.v2.u32   [%rd16], {%r323, %r323};\n"
    "  setp.eq.s64   %p174, %rd21, 0;\n"
    "  @%p174 bra   $L__BB0_130;\n"
    "  mov.u32   %r324, 2143322048;\n"
    "  st.global.v4.u32   [%rd15], {%r324, %r324, %r324, %r324};\n"
    "  bra.uni   $L__BB0_130;\n"
    "$L__BB0_129:\n"
    "  ld.shared.f32   %f480, [_ZZ20rq_bias_act_quant_s8E6sm_max];\n"
    "  mul.f32   %f481, %f575, %f480;\n"
    "  mul.f32   %f482, %f576, %f480;\n"
    "  mul.f32   %f483, %f574, %f480;\n"
    "  mul.f32   %f484, %f577, %f480;\n"
    "  setp.gt.f32   %p175, %f481, 0f42FE0000;\n"
    "  setp.lt.f32   %p176, %f481, 0fC2FE0000;\n"
    "  selp.f32   %f485, 0fC2FE0000, %f481, %p176;\n"
    "  selp.f32   %f486, 0f42FE0000, %f485, %p175;\n"
    "  setp.num.f32   %p177, %f486, %f486;\n"
    "  selp.f32   %f472, %f486, 0f00000000, %p177;\n"
    "  cvt.rni.s32.f32 %r325, %f472;\n"
    "  setp.gt.f32   %p178, %f482, 0f42FE0000;\n"
    "  setp.lt.f32   %p179, %f482, 0fC2FE0000;\n"
    "  selp.f32   %f487, 0fC2FE0000, %f482, %p179;\n"
    "  selp.f32   %f488, 0f42FE0000, %f487, %p178;\n"
    "  setp.num.f32   %p180, %f488, %f488;\n"
    "  selp.f32   %f473, %f488, 0f00000000, %p180;\n"
    "  cvt.rni.s32.f32 %r326, %f473;\n"
    "  setp.gt.f32   %p181, %f483, 0f42FE0000;\n"
    "  setp.lt.f32   %p182, %f483, 0fC2FE0000;\n"
    "  selp.f32   %f489, 0fC2FE0000, %f483, %p182;\n"
    "  selp.f32   %f490, 0f42FE0000, %f489, %p181;\n"
    "  setp.num.f32   %p183, %f490, %f490;\n"
    "  selp.f32   %f474, %f490, 0f00000000, %p183;\n"
    "  cvt.rni.s32.f32 %r327, %f474;\n"
    "  setp.gt.f32   %p184, %f484, 0f42FE0000;\n"
    "  setp.lt.f32   %p185, %f484, 0fC2FE0000;\n"
    "  selp.f32   %f491, 0fC2FE0000, %f484, %p185;\n"
    "  selp.f32   %f492, 0f42FE0000, %f491, %p184;\n"
    "  setp.num.f32   %p186, %f492, %f492;\n"
    "  selp.f32   %f475, %f492, 0f00000000, %p186;\n"
    "  cvt.rni.s32.f32 %r328, %f475;\n"
    "  mov.u32   %r333, 64;\n"
    "  prmt.b32   %r334, %r325, %r326, %r333;\n"
    "  mov.u32   %r335, 1040;\n"
    "  prmt.b32   %r336, %r334, %r327, %r335;\n"
    "  mov.u32   %r337, 16912;\n"
    "  mul.f32   %f493, %f573, %f480;\n"
    "  mul.f32   %f494, %f578, %f480;\n"
    "  mul.f32   %f495, %f572, %f480;\n"
    "  mul.f32   %f496, %f579, %f480;\n"
    "  setp.gt.f32   %p187, %f493, 0f42FE0000;\n"
    "  setp.lt.f32   %p188, %f493, 0fC2FE0000;\n"
    "  selp.f32   %f497, 0fC2FE0000, %f493, %p188;\n"
    "  selp.f32   %f498, 0f42FE0000, %f497, %p187;\n"
    "  setp.num.f32   %p189, %f498, %f498;\n"
    "  selp.f32   %f476, %f498, 0f00000000, %p189;\n"
    "  cvt.rni.s32.f32 %r329, %f476;\n"
    "  setp.gt.f32   %p190, %f494, 0f42FE0000;\n"
    "  setp.lt.f32   %p191, %f494, 0fC2FE0000;\n"
    "  selp.f32   %f499, 0fC2FE0000, %f494, %p191;\n"
    "  selp.f32   %f500, 0f42FE0000, %f499, %p190;\n"
    "  setp.num.f32   %p192, %f500, %f500;\n"
    "  selp.f32   %f477, %f500, 0f00000000, %p192;\n"
    "  cvt.rni.s32.f32 %r330, %f477;\n"
    "  setp.gt.f32   %p193, %f495, 0f42FE0000;\n"
    "  setp.lt.f32   %p194, %f495, 0fC2FE0000;\n"
    "  selp.f32   %f501, 0fC2FE0000, %f495, %p194;\n"
    "  selp.f32   %f502, 0f42FE0000, %f501, %p193;\n"
    "  setp.num.f32   %p195, %f502, %f502;\n"
    "  selp.f32   %f478, %f502, 0f00000000, %p195;\n"
    "  cvt.rni.s32.f32 %r331, %f478;\n"
    "  setp.gt.f32   %p196, %f496, 0f42FE0000;\n"
    "  setp.lt.f32   %p197, %f496, 0fC2FE0000;\n"
    "  selp.f32   %f503, 0fC2FE0000, %f496, %p197;\n"
    "  selp.f32   %f504, 0f42FE0000, %f503, %p196;\n"
    "  setp.num.f32   %p198, %f504, %f504;\n"
    "  selp.f32   %f479, %f504, 0f00000000, %p198;\n"
    "  cvt.rni.s32.f32 %r332, %f479;\n"
    "  prmt.b32   %r338, %r329, %r330, %r333;\n"
    "  prmt.b32   %r339, %r338, %r331, %r335;\n"
    "  prmt.b32   %r340, %r339, %r332, %r337;\n"
    "  prmt.b32   %r341, %r336, %r328, %r337;\n"
    "  st.global.v2.u32   [%rd16], {%r341, %r340};\n"
    "$L__BB0_130:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_bias_act_bf16(\n"
    "  .param .u64 rq_bias_act_bf16_param_0,\n"
    "  .param .u64 rq_bias_act_bf16_param_1,\n"
    "  .param .u64 rq_bias_act_bf16_param_2,\n"
    "  .param .u64 rq_bias_act_bf16_param_3,\n"
    "  .param .u32 rq_bias_act_bf16_param_4,\n"
    "  .param .u32 rq_bias_act_bf16_param_5,\n"
    "  .param .u32 rq_bias_act_bf16_param_6,\n"
    "  .param .u32 rq_bias_act_bf16_param_7,\n"
    "  .param .u32 rq_bias_act_bf16_param_8\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<105>;\n"
    "  .reg .b16   %rs<9>;\n"
    "  .reg .f32   %f<353>;\n"
    "  .reg .b32   %r<286>;\n"
    "  .reg .b64   %rd<62>;\n"
    "  .shared .align 4 .b8 _ZZ16rq_bias_act_bf16E6sm_bad[32];\n"
    "  ld.param.u64   %rd12, [rq_bias_act_bf16_param_0];\n"
    "  ld.param.u64   %rd9, [rq_bias_act_bf16_param_1];\n"
    "  ld.param.u64   %rd10, [rq_bias_act_bf16_param_2];\n"
    "  ld.param.u64   %rd11, [rq_bias_act_bf16_param_3];\n"
    "  ld.param.u32   %r48, [rq_bias_act_bf16_param_4];\n"
    "  ld.param.u32   %r43, [rq_bias_act_bf16_param_5];\n"
    "  ld.param.u32   %r44, [rq_bias_act_bf16_param_6];\n"
    "  ld.param.u32   %r45, [rq_bias_act_bf16_param_7];\n"
    "  ld.param.u32   %r46, [rq_bias_act_bf16_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd10;\n"
    "  cvta.to.global.u64   %rd2, %rd9;\n"
    "  cvta.to.global.u64   %rd3, %rd12;\n"
    "  cvta.to.global.u64   %rd4, %rd11;\n"
    "  mov.u32 %r47, %ctaid.x;\n"
    "  setp.ge.u32   %p4, %r47, %r48;\n"
    "  @%p4 bra   $L__BB1_91;\n"
    "  mov.u32 %r278, %tid.x;\n"
    "  shr.u32   %r3, %r278, 5;\n"
    "  mul.wide.u32   %rd5, %r47, %r43;\n"
    "  and.b32    %r50, %r43, 7;\n"
    "  or.b32    %r51, %r50, %r46;\n"
    "  setp.eq.s32   %p5, %r51, 0;\n"
    "  setp.lt.u32   %p6, %r43, 2049;\n"
    "  and.pred    %p7, %p6, %p5;\n"
    "  shl.b32   %r52, %r3, 2;\n"
    "  mov.u32   %r53, _ZZ16rq_bias_act_bf16E6sm_bad;\n"
    "  add.s32   %r4, %r53, %r52;\n"
    "  shl.b32   %r54, %r278, 2;\n"
    "  add.s32   %r5, %r53, %r54;\n"
    "  @%p7 bra   $L__BB1_44;\n"
    "  bra.uni   $L__BB1_2;\n"
    "$L__BB1_44:\n"
    "  shr.u32   %r122, %r43, 3;\n"
    "  setp.ge.u32   %p39, %r278, %r122;\n"
    "  mov.u32   %r280, 0;\n"
    "  mov.f32   %f343, 0f00000000;\n"
    "  mov.f32   %f338, %f343;\n"
    "  mov.f32   %f342, %f343;\n"
    "  mov.f32   %f339, %f343;\n"
    "  mov.f32   %f341, %f343;\n"
    "  mov.f32   %f340, %f343;\n"
    "  mov.f32   %f337, %f343;\n"
    "  mov.f32   %f344, %f343;\n"
    "  @%p39 bra   $L__BB1_80;\n"
    "  shl.b64   %rd42, %rd5, 1;\n"
    "  add.s64   %rd43, %rd3, %rd42;\n"
    "  mul.wide.u32   %rd44, %r278, 16;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  ld.global.nc.v4.u32   {%r139, %r140, %r141, %r142}, [%rd45];\n"
    "  shl.b32   %r123, %r139, 16;\n"
    "  mov.b32 %f340, %r123;\n"
    "  and.b32    %r124, %r139, -65536;\n"
    "  mov.b32 %f341, %r124;\n"
    "  shl.b32   %r125, %r140, 16;\n"
    "  mov.b32 %f339, %r125;\n"
    "  and.b32    %r126, %r140, -65536;\n"
    "  mov.b32 %f342, %r126;\n"
    "  shl.b32   %r127, %r141, 16;\n"
    "  mov.b32 %f338, %r127;\n"
    "  and.b32    %r128, %r141, -65536;\n"
    "  mov.b32 %f343, %r128;\n"
    "  shl.b32   %r129, %r142, 16;\n"
    "  mov.b32 %f337, %r129;\n"
    "  and.b32    %r130, %r142, -65536;\n"
    "  mov.b32 %f344, %r130;\n"
    "  mov.b32 %r131, %f340;\n"
    "  and.b32    %r147, %r131, 2139095040;\n"
    "  setp.eq.s32   %p40, %r147, 2139095040;\n"
    "  mov.b32 %r132, %f341;\n"
    "  and.b32    %r148, %r132, 2139095040;\n"
    "  setp.eq.s32   %p41, %r148, 2139095040;\n"
    "  or.pred    %p42, %p40, %p41;\n"
    "  mov.b32 %r133, %f339;\n"
    "  and.b32    %r149, %r133, 2139095040;\n"
    "  setp.eq.s32   %p43, %r149, 2139095040;\n"
    "  or.pred    %p44, %p42, %p43;\n"
    "  mov.b32 %r134, %f342;\n"
    "  and.b32    %r150, %r134, 2139095040;\n"
    "  setp.eq.s32   %p45, %r150, 2139095040;\n"
    "  or.pred    %p46, %p44, %p45;\n"
    "  mov.b32 %r135, %f338;\n"
    "  and.b32    %r151, %r135, 2139095040;\n"
    "  setp.eq.s32   %p47, %r151, 2139095040;\n"
    "  mov.b32 %r136, %f343;\n"
    "  and.b32    %r152, %r136, 2139095040;\n"
    "  setp.eq.s32   %p48, %r152, 2139095040;\n"
    "  or.pred    %p49, %p47, %p48;\n"
    "  mov.b32 %r137, %f337;\n"
    "  and.b32    %r153, %r137, 2139095040;\n"
    "  setp.eq.s32   %p50, %r153, 2139095040;\n"
    "  or.pred    %p51, %p49, %p50;\n"
    "  mov.b32 %r138, %f344;\n"
    "  and.b32    %r154, %r138, 2139095040;\n"
    "  setp.eq.s32   %p52, %r154, 2139095040;\n"
    "  or.pred    %p53, %p51, %p52;\n"
    "  or.pred    %p104, %p46, %p53;\n"
    "  setp.eq.s64   %p54, %rd9, 0;\n"
    "  @%p54 bra   $L__BB1_50;\n"
    "  setp.eq.s32   %p55, %r45, 0;\n"
    "  @%p55 bra   $L__BB1_48;\n"
    "  shl.b32   %r155, %r278, 1;\n"
    "  mul.wide.u32   %rd47, %r155, 16;\n"
    "  add.s64   %rd48, %rd2, %rd47;\n"
    "  ld.global.nc.v4.f32   {%f306, %f307, %f308, %f309}, [%rd48];\n"
    "  ld.global.nc.v4.f32   {%f310, %f311, %f312, %f313}, [%rd48+16];\n"
    "  bra.uni   $L__BB1_49;\n"
    "$L__BB1_2:\n"
    "  setp.ge.u32   %p8, %r278, %r43;\n"
    "  mov.u32   %r276, 0;\n"
    "  @%p8 bra   $L__BB1_33;\n"
    "  mov.u32   %r276, 0;\n"
    "  setp.eq.s64   %p9, %rd9, 0;\n"
    "  @%p9 bra   $L__BB1_20;\n"
    "  mov.u32   %r270, %r278;\n"
    "$L__BB1_5:\n"
    "  cvt.u64.u32   %rd6, %r270;\n"
    "  add.s64   %rd7, %rd5, %rd6;\n"
    "  shl.b64   %rd13, %rd7, 1;\n"
    "  add.s64   %rd14, %rd3, %rd13;\n"
    "  ld.global.nc.u16   %rs1, [%rd14];\n"
    "  cvt.u32.u16   %r59, %rs1;\n"
    "  shl.b32   %r57, %r59, 16;\n"
    "  mov.b32 %f143, %r57;\n"
    "  mov.b32 %r58, %f143;\n"
    "  and.b32    %r60, %r58, 2139095040;\n"
    "  setp.eq.s32   %p10, %r60, 2139095040;\n"
    "  selp.u32   %r61, 1, 0, %p10;\n"
    "  or.b32    %r272, %r276, %r61;\n"
    "  setp.eq.s32   %p11, %r45, 0;\n"
    "  @%p11 bra   $L__BB1_7;\n"
    "  shl.b64   %rd15, %rd6, 2;\n"
    "  add.s64   %rd16, %rd2, %rd15;\n"
    "  ld.global.nc.f32   %f301, [%rd16];\n"
    "  bra.uni   $L__BB1_8;\n"
    "$L__BB1_7:\n"
    "  shl.b64   %rd17, %rd6, 1;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  ld.global.nc.u16   %rs2, [%rd18];\n"
    "  cvt.u32.u16   %r63, %rs2;\n"
    "  shl.b32   %r62, %r63, 16;\n"
    "  mov.b32 %f301, %r62;\n"
    "$L__BB1_8:\n"
    "  add.f32   %f303, %f143, %f301;\n"
    "  setp.eq.s64   %p12, %rd10, 0;\n"
    "  @%p12 bra   $L__BB1_10;\n"
    "  add.s64   %rd20, %rd1, %rd13;\n"
    "  ld.global.nc.u16   %rs3, [%rd20];\n"
    "  cvt.u32.u16   %r66, %rs3;\n"
    "  shl.b32   %r64, %r66, 16;\n"
    "  mov.b32 %f146, %r64;\n"
    "  mov.b32 %r65, %f146;\n"
    "  and.b32    %r67, %r65, 2139095040;\n"
    "  setp.eq.s32   %p13, %r67, 2139095040;\n"
    "  selp.u32   %r68, 1, 0, %p13;\n"
    "  or.b32    %r272, %r272, %r68;\n"
    "  add.f32   %f303, %f303, %f146;\n"
    "$L__BB1_10:\n"
    "  setp.eq.s32   %p14, %r44, 1;\n"
    "  @%p14 bra   $L__BB1_15;\n"
    "  setp.ne.s32   %p15, %r44, 2;\n"
    "  @%p15 bra   $L__BB1_16;\n"
    "  setp.ltu.f32   %p16, %f303, 0f00000000;\n"
    "  @%p16 bra   $L__BB1_14;\n"
    "  bra.uni   $L__BB1_13;\n"
    "$L__BB1_14:\n"
    "  mul.f32   %f152, %f303, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f151, %f152;\n"
    "  add.f32   %f153, %f151, 0f3F800000;\n"
    "  div.rn.f32   %f9, %f151, %f153;\n"
    "  mul.f32   %f303, %f303, %f9;\n"
    "  bra.uni   $L__BB1_16;\n"
    "$L__BB1_15:\n"
    "  max.f32   %f303, %f303, 0f00000000;\n"
    "  bra.uni   $L__BB1_16;\n"
    "$L__BB1_13:\n"
    "  mul.f32   %f149, %f303, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f148, %f149;\n"
    "  add.f32   %f150, %f148, 0f3F800000;\n"
    "  rcp.rn.f32   %f8, %f150;\n"
    "  mul.f32   %f303, %f303, %f8;\n"
    "$L__BB1_16:\n"
    "  mov.b32 %r69, %f303;\n"
    "  and.b32    %r70, %r69, 2139095040;\n"
    "  setp.eq.s32   %p17, %r70, 2139095040;\n"
    "  selp.u32   %r71, 1, 0, %p17;\n"
    "  or.b32    %r276, %r272, %r71;\n"
    "  setp.eq.s32   %p18, %r46, 0;\n"
    "  @%p18 bra   $L__BB1_18;\n"
    "  shl.b64   %rd21, %rd7, 2;\n"
    "  add.s64   %rd22, %rd4, %rd21;\n"
    "  st.global.f32   [%rd22], %f303;\n"
    "  bra.uni   $L__BB1_19;\n"
    "$L__BB1_18:\n"
    "  cvt.rn.bf16.f32 %rs4, %f303;\n"
    "  add.s64   %rd24, %rd4, %rd13;\n"
    "  st.global.u16   [%rd24], %rs4;\n"
    "$L__BB1_19:\n"
    "  cvt.u32.u64   %r72, %rd6;\n"
    "  add.s32   %r270, %r72, 256;\n"
    "  setp.lt.u32   %p19, %r270, %r43;\n"
    "  @%p19 bra   $L__BB1_5;\n"
    "  bra.uni   $L__BB1_33;\n"
    "$L__BB1_20:\n"
    "  mov.u32   %r273, %r278;\n"
    "$L__BB1_21:\n"
    "  cvt.u64.u32   %rd25, %r273;\n"
    "  add.s64   %rd8, %rd5, %rd25;\n"
    "  shl.b64   %rd26, %rd8, 1;\n"
    "  add.s64   %rd27, %rd3, %rd26;\n"
    "  ld.global.nc.u16   %rs5, [%rd27];\n"
    "  cvt.u32.u16   %r76, %rs5;\n"
    "  shl.b32   %r74, %r76, 16;\n"
    "  mov.b32 %f305, %r74;\n"
    "  mov.b32 %r75, %f305;\n"
    "  and.b32    %r77, %r75, 2139095040;\n"
    "  setp.eq.s32   %p20, %r77, 2139095040;\n"
    "  selp.u32   %r78, 1, 0, %p20;\n"
    "  or.b32    %r275, %r276, %r78;\n"
    "  setp.eq.s64   %p21, %rd10, 0;\n"
    "  @%p21 bra   $L__BB1_23;\n"
    "  add.s64   %rd29, %rd1, %rd26;\n"
    "  ld.global.nc.u16   %rs6, [%rd29];\n"
    "  cvt.u32.u16   %r81, %rs6;\n"
    "  shl.b32   %r79, %r81, 16;\n"
    "  mov.b32 %f158, %r79;\n"
    "  mov.b32 %r80, %f158;\n"
    "  and.b32    %r82, %r80, 2139095040;\n"
    "  setp.eq.s32   %p22, %r82, 2139095040;\n"
    "  selp.u32   %r83, 1, 0, %p22;\n"
    "  or.b32    %r275, %r275, %r83;\n"
    "  add.f32   %f305, %f305, %f158;\n"
    "$L__BB1_23:\n"
    "  setp.eq.s32   %p23, %r44, 1;\n"
    "  @%p23 bra   $L__BB1_28;\n"
    "  setp.ne.s32   %p24, %r44, 2;\n"
    "  @%p24 bra   $L__BB1_29;\n"
    "  setp.ltu.f32   %p25, %f305, 0f00000000;\n"
    "  @%p25 bra   $L__BB1_27;\n"
    "  bra.uni   $L__BB1_26;\n"
    "$L__BB1_27:\n"
    "  mul.f32   %f164, %f305, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f163, %f164;\n"
    "  add.f32   %f165, %f163, 0f3F800000;\n"
    "  div.rn.f32   %f18, %f163, %f165;\n"
    "  mul.f32   %f305, %f305, %f18;\n"
    "  bra.uni   $L__BB1_29;\n"
    "$L__BB1_28:\n"
    "  max.f32   %f305, %f305, 0f00000000;\n"
    "  bra.uni   $L__BB1_29;\n"
    "$L__BB1_26:\n"
    "  mul.f32   %f161, %f305, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f160, %f161;\n"
    "  add.f32   %f162, %f160, 0f3F800000;\n"
    "  rcp.rn.f32   %f17, %f162;\n"
    "  mul.f32   %f305, %f305, %f17;\n"
    "$L__BB1_29:\n"
    "  mov.b32 %r84, %f305;\n"
    "  and.b32    %r85, %r84, 2139095040;\n"
    "  setp.eq.s32   %p26, %r85, 2139095040;\n"
    "  selp.u32   %r86, 1, 0, %p26;\n"
    "  or.b32    %r276, %r275, %r86;\n"
    "  setp.eq.s32   %p27, %r46, 0;\n"
    "  @%p27 bra   $L__BB1_31;\n"
    "  shl.b64   %rd30, %rd8, 2;\n"
    "  add.s64   %rd31, %rd4, %rd30;\n"
    "  st.global.f32   [%rd31], %f305;\n"
    "  bra.uni   $L__BB1_32;\n"
    "$L__BB1_31:\n"
    "  cvt.rn.bf16.f32 %rs7, %f305;\n"
    "  add.s64   %rd33, %rd4, %rd26;\n"
    "  st.global.u16   [%rd33], %rs7;\n"
    "$L__BB1_32:\n"
    "  add.s32   %r273, %r273, 256;\n"
    "  setp.lt.u32   %p28, %r273, %r43;\n"
    "  @%p28 bra   $L__BB1_21;\n"
    "$L__BB1_33:\n"
    "  mov.u32   %r89, 16;\n"
    "  shfl.sync.bfly.b32 %r87, %r276, %r89, 31, -1;\n"
    "  or.b32    %r91, %r87, %r276;\n"
    "  mov.u32   %r92, 8;\n"
    "  shfl.sync.bfly.b32 %r90, %r91, %r92, 31, -1;\n"
    "  or.b32    %r94, %r90, %r91;\n"
    "  mov.u32   %r95, 4;\n"
    "  shfl.sync.bfly.b32 %r93, %r94, %r95, 31, -1;\n"
    "  or.b32    %r97, %r93, %r94;\n"
    "  mov.u32   %r98, 2;\n"
    "  shfl.sync.bfly.b32 %r96, %r97, %r98, 31, -1;\n"
    "  or.b32    %r100, %r96, %r97;\n"
    "  mov.u32   %r101, 1;\n"
    "  shfl.sync.bfly.b32 %r99, %r100, %r101, 31, -1;\n"
    "  or.b32    %r21, %r99, %r100;\n"
    "  and.b32    %r102, %r278, 31;\n"
    "  setp.ne.s32   %p29, %r102, 0;\n"
    "  @%p29 bra   $L__BB1_35;\n"
    "  st.shared.u32   [%r4], %r21;\n"
    "$L__BB1_35:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p30, %r278, 7;\n"
    "  mov.u32   %r277, 0;\n"
    "  @%p30 bra   $L__BB1_37;\n"
    "  ld.shared.u32   %r277, [%r5];\n"
    "$L__BB1_37:\n"
    "  setp.ne.s32   %p31, %r3, 0;\n"
    "  @%p31 bra   $L__BB1_40;\n"
    "  mov.u32   %r106, 16;\n"
    "  shfl.sync.bfly.b32 %r104, %r277, %r106, 31, -1;\n"
    "  or.b32    %r108, %r104, %r277;\n"
    "  mov.u32   %r109, 8;\n"
    "  shfl.sync.bfly.b32 %r107, %r108, %r109, 31, -1;\n"
    "  or.b32    %r111, %r107, %r108;\n"
    "  mov.u32   %r112, 4;\n"
    "  shfl.sync.bfly.b32 %r110, %r111, %r112, 31, -1;\n"
    "  or.b32    %r114, %r110, %r111;\n"
    "  mov.u32   %r115, 2;\n"
    "  shfl.sync.bfly.b32 %r113, %r114, %r115, 31, -1;\n"
    "  or.b32    %r117, %r113, %r114;\n"
    "  mov.u32   %r118, 1;\n"
    "  shfl.sync.bfly.b32 %r116, %r117, %r118, 31, -1;\n"
    "  or.b32    %r24, %r116, %r117;\n"
    "  setp.ne.s32   %p32, %r278, 0;\n"
    "  @%p32 bra   $L__BB1_40;\n"
    "  st.shared.u32   [_ZZ16rq_bias_act_bf16E6sm_bad], %r24;\n"
    "$L__BB1_40:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r119, [_ZZ16rq_bias_act_bf16E6sm_bad];\n"
    "  setp.eq.s32   %p34, %r119, 0;\n"
    "  or.pred    %p35, %p34, %p8;\n"
    "  @%p35 bra   $L__BB1_91;\n"
    "  setp.eq.s32   %p36, %r46, 0;\n"
    "  @%p36 bra   $L__BB1_43;\n"
    "$L__BB1_42:\n"
    "  mov.u32   %r120, 2143289344;\n"
    "  mov.b32 %f168, %r120;\n"
    "  cvt.u64.u32   %rd34, %r278;\n"
    "  add.s64   %rd35, %rd5, %rd34;\n"
    "  shl.b64   %rd36, %rd35, 2;\n"
    "  add.s64   %rd37, %rd4, %rd36;\n"
    "  st.global.f32   [%rd37], %f168;\n"
    "  add.s32   %r278, %r278, 256;\n"
    "  setp.lt.u32   %p37, %r278, %r43;\n"
    "  @%p37 bra   $L__BB1_42;\n"
    "  bra.uni   $L__BB1_91;\n"
    "$L__BB1_43:\n"
    "  cvt.u64.u32   %rd38, %r278;\n"
    "  add.s64   %rd39, %rd5, %rd38;\n"
    "  shl.b64   %rd40, %rd39, 1;\n"
    "  add.s64   %rd41, %rd4, %rd40;\n"
    "  mov.u16   %rs8, 32704;\n"
    "  st.global.u16   [%rd41], %rs8;\n"
    "  add.s32   %r278, %r278, 256;\n"
    "  setp.lt.u32   %p38, %r278, %r43;\n"
    "  @%p38 bra   $L__BB1_43;\n"
    "  bra.uni   $L__BB1_91;\n"
    "$L__BB1_48:\n"
    "  add.s64   %rd51, %rd2, %rd44;\n"
    "  ld.global.nc.v4.u32   {%r164, %r165, %r166, %r167}, [%rd51];\n"
    "  shl.b32   %r156, %r164, 16;\n"
    "  mov.b32 %f306, %r156;\n"
    "  and.b32    %r157, %r164, -65536;\n"
    "  mov.b32 %f307, %r157;\n"
    "  shl.b32   %r158, %r165, 16;\n"
    "  mov.b32 %f308, %r158;\n"
    "  and.b32    %r159, %r165, -65536;\n"
    "  mov.b32 %f309, %r159;\n"
    "  shl.b32   %r160, %r166, 16;\n"
    "  mov.b32 %f310, %r160;\n"
    "  and.b32    %r161, %r166, -65536;\n"
    "  mov.b32 %f311, %r161;\n"
    "  shl.b32   %r162, %r167, 16;\n"
    "  mov.b32 %f312, %r162;\n"
    "  and.b32    %r163, %r167, -65536;\n"
    "  mov.b32 %f313, %r163;\n"
    "$L__BB1_49:\n"
    "  add.f32   %f340, %f340, %f306;\n"
    "  add.f32   %f341, %f341, %f307;\n"
    "  add.f32   %f339, %f339, %f308;\n"
    "  add.f32   %f342, %f342, %f309;\n"
    "  add.f32   %f338, %f338, %f310;\n"
    "  add.f32   %f343, %f343, %f311;\n"
    "  add.f32   %f337, %f337, %f312;\n"
    "  add.f32   %f344, %f344, %f313;\n"
    "$L__BB1_50:\n"
    "  setp.eq.s64   %p56, %rd10, 0;\n"
    "  @%p56 bra   $L__BB1_52;\n"
    "  add.s64   %rd54, %rd1, %rd42;\n"
    "  add.s64   %rd56, %rd54, %rd44;\n"
    "  ld.global.nc.v4.u32   {%r188, %r189, %r190, %r191}, [%rd56];\n"
    "  shl.b32   %r172, %r188, 16;\n"
    "  mov.b32 %f209, %r172;\n"
    "  and.b32    %r173, %r188, -65536;\n"
    "  mov.b32 %f210, %r173;\n"
    "  shl.b32   %r174, %r189, 16;\n"
    "  mov.b32 %f211, %r174;\n"
    "  and.b32    %r175, %r189, -65536;\n"
    "  mov.b32 %f212, %r175;\n"
    "  shl.b32   %r176, %r190, 16;\n"
    "  mov.b32 %f213, %r176;\n"
    "  and.b32    %r177, %r190, -65536;\n"
    "  mov.b32 %f214, %r177;\n"
    "  shl.b32   %r178, %r191, 16;\n"
    "  mov.b32 %f215, %r178;\n"
    "  and.b32    %r179, %r191, -65536;\n"
    "  mov.b32 %f216, %r179;\n"
    "  mov.b32 %r180, %f209;\n"
    "  and.b32    %r196, %r180, 2139095040;\n"
    "  setp.eq.s32   %p57, %r196, 2139095040;\n"
    "  mov.b32 %r181, %f210;\n"
    "  and.b32    %r197, %r181, 2139095040;\n"
    "  setp.eq.s32   %p58, %r197, 2139095040;\n"
    "  or.pred    %p59, %p57, %p58;\n"
    "  mov.b32 %r182, %f211;\n"
    "  and.b32    %r198, %r182, 2139095040;\n"
    "  setp.eq.s32   %p60, %r198, 2139095040;\n"
    "  or.pred    %p61, %p59, %p60;\n"
    "  mov.b32 %r183, %f212;\n"
    "  and.b32    %r199, %r183, 2139095040;\n"
    "  setp.eq.s32   %p62, %r199, 2139095040;\n"
    "  or.pred    %p63, %p61, %p62;\n"
    "  or.pred    %p64, %p104, %p63;\n"
    "  mov.b32 %r184, %f213;\n"
    "  and.b32    %r200, %r184, 2139095040;\n"
    "  setp.eq.s32   %p65, %r200, 2139095040;\n"
    "  mov.b32 %r185, %f214;\n"
    "  and.b32    %r201, %r185, 2139095040;\n"
    "  setp.eq.s32   %p66, %r201, 2139095040;\n"
    "  or.pred    %p67, %p65, %p66;\n"
    "  mov.b32 %r186, %f215;\n"
    "  and.b32    %r202, %r186, 2139095040;\n"
    "  setp.eq.s32   %p68, %r202, 2139095040;\n"
    "  or.pred    %p69, %p67, %p68;\n"
    "  mov.b32 %r187, %f216;\n"
    "  and.b32    %r203, %r187, 2139095040;\n"
    "  setp.eq.s32   %p70, %r203, 2139095040;\n"
    "  or.pred    %p71, %p69, %p70;\n"
    "  or.pred    %p104, %p64, %p71;\n"
    "  add.f32   %f340, %f340, %f209;\n"
    "  add.f32   %f341, %f341, %f210;\n"
    "  add.f32   %f339, %f339, %f211;\n"
    "  add.f32   %f342, %f342, %f212;\n"
    "  add.f32   %f338, %f338, %f213;\n"
    "  add.f32   %f343, %f343, %f214;\n"
    "  add.f32   %f337, %f337, %f215;\n"
    "  add.f32   %f344, %f344, %f216;\n"
    "$L__BB1_52:\n"
    "  setp.eq.s32   %p72, %r44, 1;\n"
    "  @%p72 bra   $L__BB1_78;\n"
    "  setp.ne.s32   %p73, %r44, 2;\n"
    "  @%p73 bra   $L__BB1_79;\n"
    "  setp.ltu.f32   %p74, %f340, 0f00000000;\n"
    "  @%p74 bra   $L__BB1_56;\n"
    "  bra.uni   $L__BB1_55;\n"
    "$L__BB1_56:\n"
    "  mul.f32   %f229, %f340, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f228, %f229;\n"
    "  add.f32   %f230, %f228, 0f3F800000;\n"
    "  div.rn.f32   %f330, %f228, %f230;\n"
    "  bra.uni   $L__BB1_57;\n"
    "$L__BB1_78:\n"
    "  max.f32   %f340, %f340, 0f00000000;\n"
    "  max.f32   %f341, %f341, 0f00000000;\n"
    "  max.f32   %f339, %f339, 0f00000000;\n"
    "  max.f32   %f342, %f342, 0f00000000;\n"
    "  max.f32   %f338, %f338, 0f00000000;\n"
    "  max.f32   %f343, %f343, 0f00000000;\n"
    "  max.f32   %f337, %f337, 0f00000000;\n"
    "  max.f32   %f344, %f344, 0f00000000;\n"
    "  bra.uni   $L__BB1_79;\n"
    "$L__BB1_55:\n"
    "  mul.f32   %f226, %f340, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f225, %f226;\n"
    "  add.f32   %f227, %f225, 0f3F800000;\n"
    "  rcp.rn.f32   %f330, %f227;\n"
    "$L__BB1_57:\n"
    "  mul.f32   %f340, %f340, %f330;\n"
    "  setp.ltu.f32   %p75, %f341, 0f00000000;\n"
    "  @%p75 bra   $L__BB1_59;\n"
    "  bra.uni   $L__BB1_58;\n"
    "$L__BB1_59:\n"
    "  mul.f32   %f235, %f341, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f234, %f235;\n"
    "  add.f32   %f236, %f234, 0f3F800000;\n"
    "  div.rn.f32   %f331, %f234, %f236;\n"
    "  bra.uni   $L__BB1_60;\n"
    "$L__BB1_58:\n"
    "  mul.f32   %f232, %f341, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f231, %f232;\n"
    "  add.f32   %f233, %f231, 0f3F800000;\n"
    "  rcp.rn.f32   %f331, %f233;\n"
    "$L__BB1_60:\n"
    "  mul.f32   %f341, %f341, %f331;\n"
    "  setp.ltu.f32   %p76, %f339, 0f00000000;\n"
    "  @%p76 bra   $L__BB1_62;\n"
    "  bra.uni   $L__BB1_61;\n"
    "$L__BB1_62:\n"
    "  mul.f32   %f241, %f339, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f240, %f241;\n"
    "  add.f32   %f242, %f240, 0f3F800000;\n"
    "  div.rn.f32   %f332, %f240, %f242;\n"
    "  bra.uni   $L__BB1_63;\n"
    "$L__BB1_61:\n"
    "  mul.f32   %f238, %f339, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f237, %f238;\n"
    "  add.f32   %f239, %f237, 0f3F800000;\n"
    "  rcp.rn.f32   %f332, %f239;\n"
    "$L__BB1_63:\n"
    "  mul.f32   %f339, %f339, %f332;\n"
    "  setp.ltu.f32   %p77, %f342, 0f00000000;\n"
    "  @%p77 bra   $L__BB1_65;\n"
    "  bra.uni   $L__BB1_64;\n"
    "$L__BB1_65:\n"
    "  mul.f32   %f247, %f342, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f246, %f247;\n"
    "  add.f32   %f248, %f246, 0f3F800000;\n"
    "  div.rn.f32   %f333, %f246, %f248;\n"
    "  bra.uni   $L__BB1_66;\n"
    "$L__BB1_64:\n"
    "  mul.f32   %f244, %f342, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f243, %f244;\n"
    "  add.f32   %f245, %f243, 0f3F800000;\n"
    "  rcp.rn.f32   %f333, %f245;\n"
    "$L__BB1_66:\n"
    "  mul.f32   %f342, %f342, %f333;\n"
    "  setp.ltu.f32   %p78, %f338, 0f00000000;\n"
    "  @%p78 bra   $L__BB1_68;\n"
    "  bra.uni   $L__BB1_67;\n"
    "$L__BB1_68:\n"
    "  mul.f32   %f253, %f338, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f252, %f253;\n"
    "  add.f32   %f254, %f252, 0f3F800000;\n"
    "  div.rn.f32   %f334, %f252, %f254;\n"
    "  bra.uni   $L__BB1_69;\n"
    "$L__BB1_67:\n"
    "  mul.f32   %f250, %f338, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f249, %f250;\n"
    "  add.f32   %f251, %f249, 0f3F800000;\n"
    "  rcp.rn.f32   %f334, %f251;\n"
    "$L__BB1_69:\n"
    "  mul.f32   %f338, %f338, %f334;\n"
    "  setp.ltu.f32   %p79, %f343, 0f00000000;\n"
    "  @%p79 bra   $L__BB1_71;\n"
    "  bra.uni   $L__BB1_70;\n"
    "$L__BB1_71:\n"
    "  mul.f32   %f259, %f343, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f258, %f259;\n"
    "  add.f32   %f260, %f258, 0f3F800000;\n"
    "  div.rn.f32   %f335, %f258, %f260;\n"
    "  bra.uni   $L__BB1_72;\n"
    "$L__BB1_70:\n"
    "  mul.f32   %f256, %f343, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f255, %f256;\n"
    "  add.f32   %f257, %f255, 0f3F800000;\n"
    "  rcp.rn.f32   %f335, %f257;\n"
    "$L__BB1_72:\n"
    "  mul.f32   %f343, %f343, %f335;\n"
    "  setp.ltu.f32   %p80, %f337, 0f00000000;\n"
    "  @%p80 bra   $L__BB1_74;\n"
    "  bra.uni   $L__BB1_73;\n"
    "$L__BB1_74:\n"
    "  mul.f32   %f265, %f337, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f264, %f265;\n"
    "  add.f32   %f266, %f264, 0f3F800000;\n"
    "  div.rn.f32   %f336, %f264, %f266;\n"
    "  bra.uni   $L__BB1_75;\n"
    "$L__BB1_73:\n"
    "  mul.f32   %f262, %f337, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f261, %f262;\n"
    "  add.f32   %f263, %f261, 0f3F800000;\n"
    "  rcp.rn.f32   %f336, %f263;\n"
    "$L__BB1_75:\n"
    "  mul.f32   %f337, %f337, %f336;\n"
    "  setp.ltu.f32   %p81, %f344, 0f00000000;\n"
    "  @%p81 bra   $L__BB1_77;\n"
    "  bra.uni   $L__BB1_76;\n"
    "$L__BB1_77:\n"
    "  mul.f32   %f271, %f344, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f270, %f271;\n"
    "  add.f32   %f272, %f270, 0f3F800000;\n"
    "  div.rn.f32   %f116, %f270, %f272;\n"
    "  mul.f32   %f344, %f344, %f116;\n"
    "  bra.uni   $L__BB1_79;\n"
    "$L__BB1_76:\n"
    "  mul.f32   %f268, %f344, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f267, %f268;\n"
    "  add.f32   %f269, %f267, 0f3F800000;\n"
    "  rcp.rn.f32   %f115, %f269;\n"
    "  mul.f32   %f344, %f344, %f115;\n"
    "$L__BB1_79:\n"
    "  mov.b32 %r204, %f340;\n"
    "  and.b32    %r212, %r204, 2139095040;\n"
    "  setp.eq.s32   %p82, %r212, 2139095040;\n"
    "  mov.b32 %r205, %f341;\n"
    "  and.b32    %r213, %r205, 2139095040;\n"
    "  setp.eq.s32   %p83, %r213, 2139095040;\n"
    "  or.pred    %p84, %p82, %p83;\n"
    "  mov.b32 %r206, %f339;\n"
    "  and.b32    %r214, %r206, 2139095040;\n"
    "  setp.eq.s32   %p85, %r214, 2139095040;\n"
    "  or.pred    %p86, %p84, %p85;\n"
    "  mov.b32 %r207, %f342;\n"
    "  and.b32    %r215, %r207, 2139095040;\n"
    "  setp.eq.s32   %p87, %r215, 2139095040;\n"
    "  or.pred    %p88, %p86, %p87;\n"
    "  or.pred    %p89, %p104, %p88;\n"
    "  mov.b32 %r208, %f338;\n"
    "  and.b32    %r216, %r208, 2139095040;\n"
    "  setp.eq.s32   %p90, %r216, 2139095040;\n"
    "  mov.b32 %r209, %f343;\n"
    "  and.b32    %r217, %r209, 2139095040;\n"
    "  setp.eq.s32   %p91, %r217, 2139095040;\n"
    "  or.pred    %p92, %p90, %p91;\n"
    "  mov.b32 %r210, %f337;\n"
    "  and.b32    %r218, %r210, 2139095040;\n"
    "  setp.eq.s32   %p93, %r218, 2139095040;\n"
    "  or.pred    %p94, %p92, %p93;\n"
    "  mov.b32 %r211, %f344;\n"
    "  and.b32    %r219, %r211, 2139095040;\n"
    "  setp.eq.s32   %p95, %r219, 2139095040;\n"
    "  or.pred    %p96, %p94, %p95;\n"
    "  or.pred    %p97, %p89, %p96;\n"
    "  selp.u32   %r280, 1, 0, %p97;\n"
    "$L__BB1_80:\n"
    "  mov.u32   %r222, 16;\n"
    "  shfl.sync.bfly.b32 %r220, %r280, %r222, 31, -1;\n"
    "  or.b32    %r224, %r220, %r280;\n"
    "  mov.u32   %r225, 8;\n"
    "  shfl.sync.bfly.b32 %r223, %r224, %r225, 31, -1;\n"
    "  or.b32    %r227, %r223, %r224;\n"
    "  mov.u32   %r228, 4;\n"
    "  shfl.sync.bfly.b32 %r226, %r227, %r228, 31, -1;\n"
    "  or.b32    %r230, %r226, %r227;\n"
    "  mov.u32   %r231, 2;\n"
    "  shfl.sync.bfly.b32 %r229, %r230, %r231, 31, -1;\n"
    "  or.b32    %r233, %r229, %r230;\n"
    "  mov.u32   %r234, 1;\n"
    "  shfl.sync.bfly.b32 %r232, %r233, %r234, 31, -1;\n"
    "  or.b32    %r31, %r232, %r233;\n"
    "  and.b32    %r235, %r278, 31;\n"
    "  setp.ne.s32   %p98, %r235, 0;\n"
    "  @%p98 bra   $L__BB1_82;\n"
    "  shr.u32   %r236, %r278, 3;\n"
    "  and.b32    %r237, %r236, 536870908;\n"
    "  add.s32   %r239, %r53, %r237;\n"
    "  st.shared.u32   [%r239], %r31;\n"
    "$L__BB1_82:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p99, %r278, 7;\n"
    "  mov.u32   %r281, 0;\n"
    "  @%p99 bra   $L__BB1_84;\n"
    "  ld.shared.u32   %r281, [%r5];\n"
    "$L__BB1_84:\n"
    "  setp.ne.s32   %p100, %r3, 0;\n"
    "  @%p100 bra   $L__BB1_87;\n"
    "  mov.u32   %r247, 16;\n"
    "  shfl.sync.bfly.b32 %r245, %r281, %r247, 31, -1;\n"
    "  or.b32    %r249, %r245, %r281;\n"
    "  mov.u32   %r250, 8;\n"
    "  shfl.sync.bfly.b32 %r248, %r249, %r250, 31, -1;\n"
    "  or.b32    %r252, %r248, %r249;\n"
    "  mov.u32   %r253, 4;\n"
    "  shfl.sync.bfly.b32 %r251, %r252, %r253, 31, -1;\n"
    "  or.b32    %r255, %r251, %r252;\n"
    "  mov.u32   %r256, 2;\n"
    "  shfl.sync.bfly.b32 %r254, %r255, %r256, 31, -1;\n"
    "  or.b32    %r258, %r254, %r255;\n"
    "  mov.u32   %r259, 1;\n"
    "  shfl.sync.bfly.b32 %r257, %r258, %r259, 31, -1;\n"
    "  or.b32    %r34, %r257, %r258;\n"
    "  setp.ne.s32   %p101, %r278, 0;\n"
    "  @%p101 bra   $L__BB1_87;\n"
    "  st.shared.u32   [_ZZ16rq_bias_act_bf16E6sm_bad], %r34;\n"
    "$L__BB1_87:\n"
    "  bar.sync 0;\n"
    "  @%p39 bra   $L__BB1_91;\n"
    "  ld.shared.u32   %r265, [_ZZ16rq_bias_act_bf16E6sm_bad];\n"
    "  setp.ne.s32   %p103, %r265, 0;\n"
    "  mov.u32   %r282, 2143322048;\n"
    "  mov.u32   %r283, %r282;\n"
    "  mov.u32   %r284, %r282;\n"
    "  mov.u32   %r285, %r282;\n"
    "  @%p103 bra   $L__BB1_90;\n"
    "  cvt.rn.bf16x2.f32 %r285, %f341, %f340;\n"
    "  cvt.rn.bf16x2.f32 %r284, %f342, %f339;\n"
    "  cvt.rn.bf16x2.f32 %r283, %f343, %f338;\n"
    "  cvt.rn.bf16x2.f32 %r282, %f344, %f337;\n"
    "$L__BB1_90:\n"
    "  shl.b64   %rd58, %rd5, 1;\n"
    "  add.s64   %rd59, %rd4, %rd58;\n"
    "  mul.wide.u32   %rd60, %r278, 16;\n"
    "  add.s64   %rd61, %rd59, %rd60;\n"
    "  st.global.v4.u32   [%rd61], {%r285, %r284, %r283, %r282};\n"
    "$L__BB1_91:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_tbe_fp8_fwd_bf16(\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_0,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_1,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_2,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_3,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_4,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_5,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_6,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_7,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_8,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_9,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_10,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_11,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_12,\n"
    "  .param .u64 rq_tbe_fp8_fwd_bf16_param_13,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_14,\n"
    "  .param .u32 rq_tbe_fp8_fwd_bf16_param_15\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<57>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<121>;\n"
    "  .reg .b32   %r<164>;\n"
    "  .reg .b64   %rd<135>;\n"
    "  ld.param.u64   %rd41, [rq_tbe_fp8_fwd_bf16_param_0];\n"
    "  ld.param.u64   %rd42, [rq_tbe_fp8_fwd_bf16_param_1];\n"
    "  ld.param.u64   %rd43, [rq_tbe_fp8_fwd_bf16_param_2];\n"
    "  ld.param.u64   %rd44, [rq_tbe_fp8_fwd_bf16_param_3];\n"
    "  ld.param.u64   %rd48, [rq_tbe_fp8_fwd_bf16_param_4];\n"
    "  ld.param.u64   %rd45, [rq_tbe_fp8_fwd_bf16_param_5];\n"
    "  ld.param.u32   %r60, [rq_tbe_fp8_fwd_bf16_param_6];\n"
    "  ld.param.u32   %r69, [rq_tbe_fp8_fwd_bf16_param_7];\n"
    "  ld.param.u32   %r61, [rq_tbe_fp8_fwd_bf16_param_8];\n"
    "  ld.param.u32   %r62, [rq_tbe_fp8_fwd_bf16_param_9];\n"
    "  ld.param.u32   %r63, [rq_tbe_fp8_fwd_bf16_param_10];\n"
    "  ld.param.u32   %r64, [rq_tbe_fp8_fwd_bf16_param_11];\n"
    "  ld.param.u64   %rd46, [rq_tbe_fp8_fwd_bf16_param_12];\n"
    "  ld.param.u64   %rd47, [rq_tbe_fp8_fwd_bf16_param_13];\n"
    "  ld.param.u32   %r65, [rq_tbe_fp8_fwd_bf16_param_14];\n"
    "  ld.param.u32   %r66, [rq_tbe_fp8_fwd_bf16_param_15];\n"
    "  cvta.to.global.u64   %rd1, %rd48;\n"
    "  mov.u32 %r67, %tid.x;\n"
    "  shr.u32   %r70, %r67, 5;\n"
    "  and.b32    %r151, %r67, 31;\n"
    "  mov.u32 %r68, %ctaid.x;\n"
    "  shl.b32   %r71, %r68, 3;\n"
    "  add.s32   %r2, %r71, %r70;\n"
    "  mul.lo.s32   %r72, %r69, %r60;\n"
    "  setp.ge.u32   %p1, %r2, %r72;\n"
    "  @%p1 bra   $L__BB2_76;\n"
    "  cvta.to.global.u64   %rd49, %rd43;\n"
    "  div.u32   %r3, %r2, %r60;\n"
    "  mul.wide.u32   %rd50, %r3, 8;\n"
    "  add.s64   %rd51, %rd49, %rd50;\n"
    "  add.s32   %r73, %r3, 1;\n"
    "  mul.wide.u32   %rd52, %r73, 8;\n"
    "  add.s64   %rd53, %rd49, %rd52;\n"
    "  ld.global.nc.u64   %rd54, [%rd51];\n"
    "  setp.lt.s64   %p2, %rd54, 0;\n"
    "  ld.global.nc.u64   %rd55, [%rd53];\n"
    "  setp.lt.s64   %p3, %rd55, %rd54;\n"
    "  or.pred    %p4, %p2, %p3;\n"
    "  setp.gt.u64   %p5, %rd55, %rd46;\n"
    "  or.pred    %p6, %p5, %p4;\n"
    "  selp.b64   %rd2, 0, %rd54, %p6;\n"
    "  selp.b64   %rd56, 0, %rd55, %p6;\n"
    "  sub.s64   %rd3, %rd56, %rd2;\n"
    "  setp.eq.s32   %p7, %r66, 0;\n"
    "  @%p7 bra   $L__BB2_3;\n"
    "  mul.wide.u32   %rd57, %r2, 8;\n"
    "  add.s64   %rd58, %rd1, %rd57;\n"
    "  ld.global.nc.u64   %rd128, [%rd58];\n"
    "  add.s32   %r74, %r2, 1;\n"
    "  mul.wide.u32   %rd59, %r74, 8;\n"
    "  add.s64   %rd60, %rd1, %rd59;\n"
    "  ld.global.nc.u64   %rd129, [%rd60];\n"
    "  bra.uni   $L__BB2_4;\n"
    "$L__BB2_3:\n"
    "  mul.wide.u32   %rd61, %r2, 4;\n"
    "  add.s64   %rd62, %rd1, %rd61;\n"
    "  ld.global.nc.u32   %r75, [%rd62];\n"
    "  cvt.s64.s32   %rd128, %r75;\n"
    "  add.s32   %r76, %r2, 1;\n"
    "  mul.wide.u32   %rd63, %r76, 4;\n"
    "  add.s64   %rd64, %rd1, %rd63;\n"
    "  ld.global.nc.u32   %r77, [%rd64];\n"
    "  cvt.s64.s32   %rd129, %r77;\n"
    "$L__BB2_4:\n"
    "  max.s64   %rd10, %rd129, 0;\n"
    "  min.u64   %rd11, %rd10, %rd47;\n"
    "  max.s64   %rd12, %rd128, 0;\n"
    "  min.s64   %rd13, %rd12, %rd11;\n"
    "  sub.s64   %rd14, %rd11, %rd13;\n"
    "  setp.lt.s64   %p8, %rd14, 1;\n"
    "  setp.eq.s32   %p9, %r64, 0;\n"
    "  mov.f32   %f95, 0f3F800000;\n"
    "  or.pred    %p10, %p9, %p8;\n"
    "  @%p10 bra   $L__BB2_6;\n"
    "  cvt.rn.f32.s64   %f42, %rd14;\n"
    "  rcp.rn.f32   %f95, %f42;\n"
    "$L__BB2_6:\n"
    "  mul.lo.s32   %r78, %r3, %r60;\n"
    "  sub.s32   %r79, %r2, %r78;\n"
    "  mul.wide.u32   %rd65, %r79, %r62;\n"
    "  add.s32   %r80, %r3, %r63;\n"
    "  cvt.u64.u32   %rd66, %r80;\n"
    "  add.s64   %rd67, %rd65, %rd66;\n"
    "  cvt.u64.u32   %rd15, %r61;\n"
    "  mul.lo.s64   %rd16, %rd67, %rd15;\n"
    "  and.b32    %r81, %r61, 3;\n"
    "  setp.eq.s32   %p11, %r81, 0;\n"
    "  @%p11 bra   $L__BB2_30;\n"
    "  setp.ge.u32   %p12, %r151, %r61;\n"
    "  @%p12 bra   $L__BB2_76;\n"
    "  setp.gt.s64   %p13, %rd11, %rd12;\n"
    "  @%p13 bra   $L__BB2_11;\n"
    "  bra.uni   $L__BB2_9;\n"
    "$L__BB2_11:\n"
    "  cvta.to.global.u64   %rd18, %rd45;\n"
    "$L__BB2_12:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd19, %r151;\n"
    "  setp.eq.s32   %p15, %r65, 0;\n"
    "  @%p15 bra   $L__BB2_21;\n"
    "  cvta.to.global.u64   %rd20, %rd44;\n"
    "  mov.f32   %f97, 0f00000000;\n"
    "  mov.u64   %rd130, %rd13;\n"
    "$L__BB2_14:\n"
    "  .pragma \"nounroll\";\n"
    "  shl.b64   %rd72, %rd130, 3;\n"
    "  add.s64   %rd73, %rd20, %rd72;\n"
    "  ld.global.nc.u64   %rd22, [%rd73];\n"
    "  setp.lt.s64   %p16, %rd22, 0;\n"
    "  setp.ge.s64   %p17, %rd22, %rd3;\n"
    "  or.pred    %p18, %p16, %p17;\n"
    "  @%p18 bra   $L__BB2_20;\n"
    "  add.s64   %rd23, %rd22, %rd2;\n"
    "  mul.lo.s64   %rd74, %rd23, %rd15;\n"
    "  add.s64   %rd75, %rd74, %rd19;\n"
    "  cvta.to.global.u64   %rd76, %rd41;\n"
    "  add.s64   %rd77, %rd76, %rd75;\n"
    "  ld.global.nc.u8   %rs2, [%rd77];\n"
    "  cvt.u32.u16   %r83, %rs2;\n"
    "  and.b32    %r7, %r83, 255;\n"
    "  and.b32    %r8, %r83, 127;\n"
    "  setp.eq.s32   %p19, %r8, 127;\n"
    "  mov.u32   %r153, 2143289344;\n"
    "  @%p19 bra   $L__BB2_19;\n"
    "  setp.lt.u32   %p20, %r8, 8;\n"
    "  @%p20 bra   $L__BB2_18;\n"
    "  bra.uni   $L__BB2_17;\n"
    "$L__BB2_18:\n"
    "  cvt.rn.f32.u32   %f46, %r8;\n"
    "  mul.f32   %f45, %f46, 0f3B000000;\n"
    "  mov.b32 %r153, %f45;\n"
    "  bra.uni   $L__BB2_19;\n"
    "$L__BB2_17:\n"
    "  shl.b32   %r84, %r8, 20;\n"
    "  add.s32   %r153, %r84, 1006632960;\n"
    "$L__BB2_19:\n"
    "  shl.b32   %r87, %r7, 24;\n"
    "  and.b32    %r88, %r87, -2147483648;\n"
    "  or.b32    %r86, %r153, %r88;\n"
    "  mov.b32 %f47, %r86;\n"
    "  cvta.to.global.u64   %rd78, %rd42;\n"
    "  shl.b64   %rd79, %rd23, 2;\n"
    "  add.s64   %rd80, %rd78, %rd79;\n"
    "  ld.global.nc.f32   %f48, [%rd80];\n"
    "  fma.rn.f32   %f97, %f47, %f48, %f97;\n"
    "$L__BB2_20:\n"
    "  add.s64   %rd130, %rd130, 1;\n"
    "  setp.lt.s64   %p21, %rd130, %rd11;\n"
    "  @%p21 bra   $L__BB2_14;\n"
    "  bra.uni   $L__BB2_29;\n"
    "$L__BB2_21:\n"
    "  cvta.to.global.u64   %rd25, %rd44;\n"
    "  mov.f32   %f97, 0f00000000;\n"
    "  mov.u64   %rd131, %rd13;\n"
    "$L__BB2_22:\n"
    "  .pragma \"nounroll\";\n"
    "  shl.b64   %rd81, %rd131, 2;\n"
    "  add.s64   %rd82, %rd25, %rd81;\n"
    "  ld.global.nc.u32   %r89, [%rd82];\n"
    "  cvt.s64.s32   %rd27, %r89;\n"
    "  setp.lt.s32   %p22, %r89, 0;\n"
    "  setp.le.s64   %p23, %rd3, %rd27;\n"
    "  or.pred    %p24, %p22, %p23;\n"
    "  @%p24 bra   $L__BB2_28;\n"
    "  add.s64   %rd28, %rd2, %rd27;\n"
    "  mul.lo.s64   %rd83, %rd28, %rd15;\n"
    "  add.s64   %rd84, %rd83, %rd19;\n"
    "  cvta.to.global.u64   %rd85, %rd41;\n"
    "  add.s64   %rd86, %rd85, %rd84;\n"
    "  ld.global.nc.u8   %rs3, [%rd86];\n"
    "  cvt.u32.u16   %r91, %rs3;\n"
    "  and.b32    %r12, %r91, 255;\n"
    "  and.b32    %r13, %r91, 127;\n"
    "  setp.eq.s32   %p25, %r13, 127;\n"
    "  mov.u32   %r154, 2143289344;\n"
    "  @%p25 bra   $L__BB2_27;\n"
    "  setp.lt.u32   %p26, %r13, 8;\n"
    "  @%p26 bra   $L__BB2_26;\n"
    "  bra.uni   $L__BB2_25;\n"
    "$L__BB2_26:\n"
    "  cvt.rn.f32.u32   %f51, %r13;\n"
    "  mul.f32   %f50, %f51, 0f3B000000;\n"
    "  mov.b32 %r154, %f50;\n"
    "  bra.uni   $L__BB2_27;\n"
    "$L__BB2_25:\n"
    "  shl.b32   %r92, %r13, 20;\n"
    "  add.s32   %r154, %r92, 1006632960;\n"
    "$L__BB2_27:\n"
    "  shl.b32   %r95, %r12, 24;\n"
    "  and.b32    %r96, %r95, -2147483648;\n"
    "  or.b32    %r94, %r154, %r96;\n"
    "  mov.b32 %f52, %r94;\n"
    "  cvta.to.global.u64   %rd87, %rd42;\n"
    "  shl.b64   %rd88, %rd28, 2;\n"
    "  add.s64   %rd89, %rd87, %rd88;\n"
    "  ld.global.nc.f32   %f53, [%rd89];\n"
    "  fma.rn.f32   %f97, %f52, %f53, %f97;\n"
    "$L__BB2_28:\n"
    "  add.s64   %rd131, %rd131, 1;\n"
    "  setp.lt.s64   %p27, %rd131, %rd11;\n"
    "  @%p27 bra   $L__BB2_22;\n"
    "$L__BB2_29:\n"
    "  mul.f32   %f54, %f95, %f97;\n"
    "  cvt.rn.bf16.f32 %rs4, %f54;\n"
    "  add.s64   %rd90, %rd16, %rd19;\n"
    "  shl.b64   %rd91, %rd90, 1;\n"
    "  add.s64   %rd92, %rd18, %rd91;\n"
    "  st.global.u16   [%rd92], %rs4;\n"
    "  cvt.u32.u64   %r97, %rd19;\n"
    "  add.s32   %r151, %r97, 32;\n"
    "  setp.lt.u32   %p28, %r151, %r61;\n"
    "  @%p28 bra   $L__BB2_12;\n"
    "  bra.uni   $L__BB2_76;\n"
    "$L__BB2_30:\n"
    "  shr.u32   %r98, %r61, 2;\n"
    "  setp.ge.u32   %p29, %r151, %r98;\n"
    "  @%p29 bra   $L__BB2_76;\n"
    "  cvta.to.global.u64   %rd93, %rd45;\n"
    "  shl.b64   %rd94, %rd16, 1;\n"
    "  add.s64   %rd30, %rd93, %rd94;\n"
    "  not.b64   %rd95, %rd47;\n"
    "  not.b64   %rd96, %rd10;\n"
    "  max.u64   %rd97, %rd96, %rd95;\n"
    "  not.b64   %rd98, %rd12;\n"
    "  max.s64   %rd99, %rd97, %rd98;\n"
    "  shl.b64   %rd100, %rd99, 3;\n"
    "  mov.u64   %rd101, -8;\n"
    "  sub.s64   %rd102, %rd101, %rd100;\n"
    "  cvta.to.global.u64   %rd103, %rd44;\n"
    "  add.s64   %rd31, %rd103, %rd102;\n"
    "$L__BB2_32:\n"
    "  .pragma \"nounroll\";\n"
    "  setp.gt.s64   %p30, %rd11, %rd12;\n"
    "  @%p30 bra   $L__BB2_34;\n"
    "  bra.uni   $L__BB2_33;\n"
    "$L__BB2_34:\n"
    "  mov.f32   %f120, 0f00000000;\n"
    "  setp.eq.s32   %p31, %r65, 0;\n"
    "  @%p31 bra   $L__BB2_55;\n"
    "  mov.u64   %rd132, %rd31;\n"
    "  mov.u64   %rd133, %rd13;\n"
    "  mov.f32   %f119, %f120;\n"
    "  mov.f32   %f118, %f120;\n"
    "  mov.f32   %f117, %f120;\n"
    "$L__BB2_36:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.u64   %rd34, [%rd132];\n"
    "  setp.lt.s64   %p32, %rd34, 0;\n"
    "  setp.ge.s64   %p33, %rd34, %rd3;\n"
    "  or.pred    %p34, %p32, %p33;\n"
    "  @%p34 bra   $L__BB2_54;\n"
    "  add.s64   %rd104, %rd34, %rd2;\n"
    "  cvta.to.global.u64   %rd105, %rd42;\n"
    "  shl.b64   %rd106, %rd104, 2;\n"
    "  add.s64   %rd107, %rd105, %rd106;\n"
    "  ld.global.nc.f32   %f15, [%rd107];\n"
    "  mul.lo.s64   %rd109, %rd104, %rd15;\n"
    "  cvta.to.global.u64   %rd110, %rd41;\n"
    "  add.s64   %rd111, %rd110, %rd109;\n"
    "  mul.wide.u32   %rd112, %r151, 4;\n"
    "  add.s64   %rd113, %rd111, %rd112;\n"
    "  ld.global.nc.u32   %r19, [%rd113];\n"
    "  and.b32    %r20, %r19, 127;\n"
    "  setp.eq.s32   %p35, %r20, 127;\n"
    "  mov.u32   %r157, 2143289344;\n"
    "  mov.u32   %r156, %r157;\n"
    "  @%p35 bra   $L__BB2_41;\n"
    "  setp.lt.u32   %p36, %r20, 8;\n"
    "  @%p36 bra   $L__BB2_40;\n"
    "  bra.uni   $L__BB2_39;\n"
    "$L__BB2_40:\n"
    "  cvt.rn.f32.u32   %f64, %r20;\n"
    "  mul.f32   %f63, %f64, 0f3B000000;\n"
    "  mov.b32 %r156, %f63;\n"
    "  bra.uni   $L__BB2_41;\n"
    "$L__BB2_39:\n"
    "  shl.b32   %r100, %r20, 20;\n"
    "  add.s32   %r156, %r100, 1006632960;\n"
    "$L__BB2_41:\n"
    "  shl.b32   %r104, %r19, 24;\n"
    "  and.b32    %r105, %r104, -2147483648;\n"
    "  or.b32    %r102, %r156, %r105;\n"
    "  mov.b32 %f65, %r102;\n"
    "  fma.rn.f32   %f117, %f15, %f65, %f117;\n"
    "  shr.u32   %r24, %r19, 8;\n"
    "  and.b32    %r25, %r24, 127;\n"
    "  setp.eq.s32   %p37, %r25, 127;\n"
    "  @%p37 bra   $L__BB2_45;\n"
    "  setp.lt.u32   %p38, %r25, 8;\n"
    "  @%p38 bra   $L__BB2_44;\n"
    "  bra.uni   $L__BB2_43;\n"
    "$L__BB2_44:\n"
    "  cvt.rn.f32.u32   %f67, %r25;\n"
    "  mul.f32   %f66, %f67, 0f3B000000;\n"
    "  mov.b32 %r157, %f66;\n"
    "  bra.uni   $L__BB2_45;\n"
    "$L__BB2_43:\n"
    "  shl.b32   %r106, %r25, 20;\n"
    "  add.s32   %r157, %r106, 1006632960;\n"
    "$L__BB2_45:\n"
    "  shl.b32   %r110, %r24, 24;\n"
    "  and.b32    %r111, %r110, -2147483648;\n"
    "  or.b32    %r108, %r157, %r111;\n"
    "  mov.b32 %f68, %r108;\n"
    "  fma.rn.f32   %f118, %f15, %f68, %f118;\n"
    "  shr.u32   %r29, %r19, 16;\n"
    "  and.b32    %r30, %r29, 127;\n"
    "  setp.eq.s32   %p39, %r30, 127;\n"
    "  mov.u32   %r159, 2143289344;\n"
    "  mov.u32   %r158, %r159;\n"
    "  @%p39 bra   $L__BB2_49;\n"
    "  setp.lt.u32   %p40, %r30, 8;\n"
    "  @%p40 bra   $L__BB2_48;\n"
    "  bra.uni   $L__BB2_47;\n"
    "$L__BB2_48:\n"
    "  cvt.rn.f32.u32   %f70, %r30;\n"
    "  mul.f32   %f69, %f70, 0f3B000000;\n"
    "  mov.b32 %r158, %f69;\n"
    "  bra.uni   $L__BB2_49;\n"
    "$L__BB2_47:\n"
    "  shl.b32   %r112, %r30, 20;\n"
    "  add.s32   %r158, %r112, 1006632960;\n"
    "$L__BB2_49:\n"
    "  shl.b32   %r116, %r29, 24;\n"
    "  and.b32    %r117, %r116, -2147483648;\n"
    "  or.b32    %r114, %r158, %r117;\n"
    "  mov.b32 %f71, %r114;\n"
    "  fma.rn.f32   %f119, %f15, %f71, %f119;\n"
    "  shr.u32   %r34, %r19, 24;\n"
    "  and.b32    %r35, %r34, 127;\n"
    "  setp.eq.s32   %p41, %r35, 127;\n"
    "  @%p41 bra   $L__BB2_53;\n"
    "  setp.lt.u32   %p42, %r35, 8;\n"
    "  @%p42 bra   $L__BB2_52;\n"
    "  bra.uni   $L__BB2_51;\n"
    "$L__BB2_52:\n"
    "  cvt.rn.f32.u32   %f73, %r35;\n"
    "  mul.f32   %f72, %f73, 0f3B000000;\n"
    "  mov.b32 %r159, %f72;\n"
    "  bra.uni   $L__BB2_53;\n"
    "$L__BB2_51:\n"
    "  shl.b32   %r118, %r35, 20;\n"
    "  add.s32   %r159, %r118, 1006632960;\n"
    "$L__BB2_53:\n"
    "  shl.b32   %r121, %r34, 24;\n"
    "  and.b32    %r122, %r121, -2147483648;\n"
    "  or.b32    %r120, %r159, %r122;\n"
    "  mov.b32 %f74, %r120;\n"
    "  fma.rn.f32   %f120, %f15, %f74, %f120;\n"
    "$L__BB2_54:\n"
    "  add.s64   %rd132, %rd132, 8;\n"
    "  add.s64   %rd133, %rd133, 1;\n"
    "  setp.lt.s64   %p43, %rd133, %rd11;\n"
    "  @%p43 bra   $L__BB2_36;\n"
    "  bra.uni   $L__BB2_75;\n"
    "$L__BB2_33:\n"
    "  mov.f32   %f117, 0f00000000;\n"
    "  mov.f32   %f118, %f117;\n"
    "  mov.f32   %f119, %f117;\n"
    "  mov.f32   %f120, %f117;\n"
    "  bra.uni   $L__BB2_75;\n"
    "$L__BB2_55:\n"
    "  mov.u64   %rd134, %rd13;\n"
    "  mov.f32   %f119, %f120;\n"
    "  mov.f32   %f118, %f120;\n"
    "  mov.f32   %f117, %f120;\n"
    "$L__BB2_56:\n"
    "  .pragma \"nounroll\";\n"
    "  shl.b64   %rd114, %rd134, 2;\n"
    "  add.s64   %rd115, %rd103, %rd114;\n"
    "  ld.global.nc.u32   %r123, [%rd115];\n"
    "  cvt.s64.s32   %rd39, %r123;\n"
    "  setp.lt.s32   %p44, %r123, 0;\n"
    "  setp.le.s64   %p45, %rd3, %rd39;\n"
    "  or.pred    %p46, %p44, %p45;\n"
    "  @%p46 bra   $L__BB2_74;\n"
    "  add.s64   %rd116, %rd2, %rd39;\n"
    "  cvta.to.global.u64   %rd117, %rd42;\n"
    "  shl.b64   %rd118, %rd116, 2;\n"
    "  add.s64   %rd119, %rd117, %rd118;\n"
    "  ld.global.nc.f32   %f28, [%rd119];\n"
    "  mul.lo.s64   %rd121, %rd116, %rd15;\n"
    "  cvta.to.global.u64   %rd122, %rd41;\n"
    "  add.s64   %rd123, %rd122, %rd121;\n"
    "  mul.wide.u32   %rd124, %r151, 4;\n"
    "  add.s64   %rd125, %rd123, %rd124;\n"
    "  ld.global.nc.u32   %r39, [%rd125];\n"
    "  and.b32    %r40, %r39, 127;\n"
    "  setp.eq.s32   %p47, %r40, 127;\n"
    "  mov.u32   %r161, 2143289344;\n"
    "  mov.u32   %r160, %r161;\n"
    "  @%p47 bra   $L__BB2_61;\n"
    "  setp.lt.u32   %p48, %r40, 8;\n"
    "  @%p48 bra   $L__BB2_60;\n"
    "  bra.uni   $L__BB2_59;\n"
    "$L__BB2_60:\n"
    "  cvt.rn.f32.u32   %f80, %r40;\n"
    "  mul.f32   %f79, %f80, 0f3B000000;\n"
    "  mov.b32 %r160, %f79;\n"
    "  bra.uni   $L__BB2_61;\n"
    "$L__BB2_59:\n"
    "  shl.b32   %r125, %r40, 20;\n"
    "  add.s32   %r160, %r125, 1006632960;\n"
    "$L__BB2_61:\n"
    "  shl.b32   %r129, %r39, 24;\n"
    "  and.b32    %r130, %r129, -2147483648;\n"
    "  or.b32    %r127, %r160, %r130;\n"
    "  mov.b32 %f81, %r127;\n"
    "  fma.rn.f32   %f117, %f28, %f81, %f117;\n"
    "  shr.u32   %r44, %r39, 8;\n"
    "  and.b32    %r45, %r44, 127;\n"
    "  setp.eq.s32   %p49, %r45, 127;\n"
    "  @%p49 bra   $L__BB2_65;\n"
    "  setp.lt.u32   %p50, %r45, 8;\n"
    "  @%p50 bra   $L__BB2_64;\n"
    "  bra.uni   $L__BB2_63;\n"
    "$L__BB2_64:\n"
    "  cvt.rn.f32.u32   %f83, %r45;\n"
    "  mul.f32   %f82, %f83, 0f3B000000;\n"
    "  mov.b32 %r161, %f82;\n"
    "  bra.uni   $L__BB2_65;\n"
    "$L__BB2_63:\n"
    "  shl.b32   %r131, %r45, 20;\n"
    "  add.s32   %r161, %r131, 1006632960;\n"
    "$L__BB2_65:\n"
    "  shl.b32   %r135, %r44, 24;\n"
    "  and.b32    %r136, %r135, -2147483648;\n"
    "  or.b32    %r133, %r161, %r136;\n"
    "  mov.b32 %f84, %r133;\n"
    "  fma.rn.f32   %f118, %f28, %f84, %f118;\n"
    "  shr.u32   %r49, %r39, 16;\n"
    "  and.b32    %r50, %r49, 127;\n"
    "  setp.eq.s32   %p51, %r50, 127;\n"
    "  mov.u32   %r163, 2143289344;\n"
    "  mov.u32   %r162, %r163;\n"
    "  @%p51 bra   $L__BB2_69;\n"
    "  setp.lt.u32   %p52, %r50, 8;\n"
    "  @%p52 bra   $L__BB2_68;\n"
    "  bra.uni   $L__BB2_67;\n"
    "$L__BB2_68:\n"
    "  cvt.rn.f32.u32   %f86, %r50;\n"
    "  mul.f32   %f85, %f86, 0f3B000000;\n"
    "  mov.b32 %r162, %f85;\n"
    "  bra.uni   $L__BB2_69;\n"
    "$L__BB2_67:\n"
    "  shl.b32   %r137, %r50, 20;\n"
    "  add.s32   %r162, %r137, 1006632960;\n"
    "$L__BB2_69:\n"
    "  shl.b32   %r141, %r49, 24;\n"
    "  and.b32    %r142, %r141, -2147483648;\n"
    "  or.b32    %r139, %r162, %r142;\n"
    "  mov.b32 %f87, %r139;\n"
    "  fma.rn.f32   %f119, %f28, %f87, %f119;\n"
    "  shr.u32   %r54, %r39, 24;\n"
    "  and.b32    %r55, %r54, 127;\n"
    "  setp.eq.s32   %p53, %r55, 127;\n"
    "  @%p53 bra   $L__BB2_73;\n"
    "  setp.lt.u32   %p54, %r55, 8;\n"
    "  @%p54 bra   $L__BB2_72;\n"
    "  bra.uni   $L__BB2_71;\n"
    "$L__BB2_72:\n"
    "  cvt.rn.f32.u32   %f89, %r55;\n"
    "  mul.f32   %f88, %f89, 0f3B000000;\n"
    "  mov.b32 %r163, %f88;\n"
    "  bra.uni   $L__BB2_73;\n"
    "$L__BB2_71:\n"
    "  shl.b32   %r143, %r55, 20;\n"
    "  add.s32   %r163, %r143, 1006632960;\n"
    "$L__BB2_73:\n"
    "  shl.b32   %r146, %r54, 24;\n"
    "  and.b32    %r147, %r146, -2147483648;\n"
    "  or.b32    %r145, %r163, %r147;\n"
    "  mov.b32 %f90, %r145;\n"
    "  fma.rn.f32   %f120, %f28, %f90, %f120;\n"
    "$L__BB2_74:\n"
    "  add.s64   %rd134, %rd134, 1;\n"
    "  setp.lt.s64   %p55, %rd134, %rd11;\n"
    "  @%p55 bra   $L__BB2_56;\n"
    "$L__BB2_75:\n"
    "  mul.f32   %f91, %f95, %f118;\n"
    "  mul.f32   %f92, %f95, %f117;\n"
    "  mul.f32   %f93, %f95, %f120;\n"
    "  mul.f32   %f94, %f95, %f119;\n"
    "  mul.wide.u32   %rd126, %r151, 8;\n"
    "  add.s64   %rd127, %rd30, %rd126;\n"
    "  cvt.rn.bf16x2.f32 %r149, %f93, %f94;\n"
    "  cvt.rn.bf16x2.f32 %r148, %f91, %f92;\n"
    "  st.global.v2.u32   [%rd127], {%r148, %r149};\n"
    "  add.s32   %r151, %r151, 32;\n"
    "  setp.lt.u32   %p56, %r151, %r98;\n"
    "  @%p56 bra   $L__BB2_32;\n"
    "  bra.uni   $L__BB2_76;\n"
    "$L__BB2_9:\n"
    "  mul.f32   %f3, %f95, 0f00000000;\n"
    "  cvta.to.global.u64   %rd17, %rd45;\n"
    "  cvt.rn.bf16.f32 %rs1, %f3;\n"
    "$L__BB2_10:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd68, %r151;\n"
    "  add.s64   %rd69, %rd16, %rd68;\n"
    "  shl.b64   %rd70, %rd69, 1;\n"
    "  add.s64   %rd71, %rd17, %rd70;\n"
    "  st.global.u16   [%rd71], %rs1;\n"
    "  add.s32   %r151, %r151, 32;\n"
    "  setp.lt.u32   %p14, %r151, %r61;\n"
    "  @%p14 bra   $L__BB2_10;\n"
    "$L__BB2_76:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_rmsnorm_quant_bf16(\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_0,\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_1,\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_2,\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_3,\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_4,\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_5,\n"
    "  .param .u64 rq_rmsnorm_quant_bf16_param_6,\n"
    "  .param .u32 rq_rmsnorm_quant_bf16_param_7,\n"
    "  .param .u32 rq_rmsnorm_quant_bf16_param_8,\n"
    "  .param .f32 rq_rmsnorm_quant_bf16_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<202>;\n"
    "  .reg .b16   %rs<33>;\n"
    "  .reg .f32   %f<497>;\n"
    "  .reg .b32   %r<534>;\n"
    "  .reg .b64   %rd<123>;\n"
    "  .shared .align 4 .b8 _ZZ21rq_rmsnorm_quant_bf16E6sm_red[32];\n"
    "  .shared .align 4 .b8 _ZZ21rq_rmsnorm_quant_bf16E6sm_bad[32];\n"
    "  ld.param.u64   %rd20, [rq_rmsnorm_quant_bf16_param_0];\n"
    "  ld.param.u64   %rd21, [rq_rmsnorm_quant_bf16_param_1];\n"
    "  ld.param.u64   %rd22, [rq_rmsnorm_quant_bf16_param_2];\n"
    "  ld.param.u64   %rd23, [rq_rmsnorm_quant_bf16_param_3];\n"
    "  ld.param.u64   %rd24, [rq_rmsnorm_quant_bf16_param_4];\n"
    "  ld.param.u64   %rd25, [rq_rmsnorm_quant_bf16_param_5];\n"
    "  ld.param.u64   %rd26, [rq_rmsnorm_quant_bf16_param_6];\n"
    "  ld.param.u32   %r69, [rq_rmsnorm_quant_bf16_param_7];\n"
    "  ld.param.u32   %r67, [rq_rmsnorm_quant_bf16_param_8];\n"
    "  ld.param.f32   %f117, [rq_rmsnorm_quant_bf16_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd23;\n"
    "  cvta.to.global.u64   %rd2, %rd22;\n"
    "  cvta.to.global.u64   %rd3, %rd21;\n"
    "  cvta.to.global.u64   %rd4, %rd20;\n"
    "  cvta.to.global.u64   %rd5, %rd24;\n"
    "  cvta.to.global.u64   %rd6, %rd25;\n"
    "  cvta.to.global.u64   %rd7, %rd26;\n"
    "  mov.u32 %r68, %ctaid.x;\n"
    "  setp.ge.u32   %p4, %r68, %r69;\n"
    "  @%p4 bra   $L__BB3_109;\n"
    "  mov.u32 %r70, %tid.x;\n"
    "  and.b32    %r3, %r70, 31;\n"
    "  shr.u32   %r4, %r70, 5;\n"
    "  cvt.u64.u32   %rd8, %r68;\n"
    "  mul.wide.u32   %rd9, %r68, %r67;\n"
    "  and.b32    %r71, %r67, 7;\n"
    "  setp.eq.s32   %p5, %r71, 0;\n"
    "  setp.lt.u32   %p6, %r67, 2049;\n"
    "  and.pred    %p7, %p6, %p5;\n"
    "  @%p7 bra   $L__BB3_72;\n"
    "  bra.uni   $L__BB3_2;\n"
    "$L__BB3_72:\n"
    "  shr.u32   %r245, %r67, 3;\n"
    "  setp.ge.u32   %p77, %r70, %r245;\n"
    "  mov.u32   %r526, 0;\n"
    "  mov.f32   %f486, 0f00000000;\n"
    "  mov.f32   %f487, %f486;\n"
    "  mov.f32   %f488, %f486;\n"
    "  mov.f32   %f489, %f486;\n"
    "  mov.f32   %f490, %f486;\n"
    "  mov.f32   %f491, %f486;\n"
    "  mov.f32   %f492, %f486;\n"
    "  mov.f32   %f493, %f486;\n"
    "  mov.f32   %f476, %f486;\n"
    "  @%p77 bra   $L__BB3_76;\n"
    "  shl.b64   %rd94, %rd9, 1;\n"
    "  add.s64   %rd95, %rd4, %rd94;\n"
    "  mul.wide.u32   %rd96, %r70, 16;\n"
    "  add.s64   %rd97, %rd95, %rd96;\n"
    "  ld.global.nc.v4.u32   {%r262, %r263, %r264, %r265}, [%rd97];\n"
    "  shl.b32   %r246, %r262, 16;\n"
    "  mov.b32 %f491, %r246;\n"
    "  and.b32    %r247, %r262, -65536;\n"
    "  mov.b32 %f490, %r247;\n"
    "  shl.b32   %r248, %r263, 16;\n"
    "  mov.b32 %f489, %r248;\n"
    "  and.b32    %r249, %r263, -65536;\n"
    "  mov.b32 %f488, %r249;\n"
    "  shl.b32   %r250, %r264, 16;\n"
    "  mov.b32 %f487, %r250;\n"
    "  and.b32    %r251, %r264, -65536;\n"
    "  mov.b32 %f486, %r251;\n"
    "  shl.b32   %r252, %r265, 16;\n"
    "  mov.b32 %f492, %r252;\n"
    "  and.b32    %r253, %r265, -65536;\n"
    "  mov.b32 %f493, %r253;\n"
    "  mov.b32 %r254, %f491;\n"
    "  and.b32    %r270, %r254, 2139095040;\n"
    "  setp.eq.s32   %p78, %r270, 2139095040;\n"
    "  mov.b32 %r255, %f490;\n"
    "  and.b32    %r271, %r255, 2139095040;\n"
    "  setp.eq.s32   %p79, %r271, 2139095040;\n"
    "  or.pred    %p80, %p78, %p79;\n"
    "  mov.b32 %r256, %f489;\n"
    "  and.b32    %r272, %r256, 2139095040;\n"
    "  setp.eq.s32   %p81, %r272, 2139095040;\n"
    "  or.pred    %p82, %p80, %p81;\n"
    "  mov.b32 %r257, %f488;\n"
    "  and.b32    %r273, %r257, 2139095040;\n"
    "  setp.eq.s32   %p83, %r273, 2139095040;\n"
    "  or.pred    %p84, %p82, %p83;\n"
    "  mov.b32 %r258, %f487;\n"
    "  and.b32    %r274, %r258, 2139095040;\n"
    "  setp.eq.s32   %p85, %r274, 2139095040;\n"
    "  mov.b32 %r259, %f486;\n"
    "  and.b32    %r275, %r259, 2139095040;\n"
    "  setp.eq.s32   %p86, %r275, 2139095040;\n"
    "  or.pred    %p87, %p85, %p86;\n"
    "  mov.b32 %r260, %f492;\n"
    "  and.b32    %r276, %r260, 2139095040;\n"
    "  setp.eq.s32   %p88, %r276, 2139095040;\n"
    "  or.pred    %p89, %p87, %p88;\n"
    "  mov.b32 %r261, %f493;\n"
    "  and.b32    %r277, %r261, 2139095040;\n"
    "  setp.eq.s32   %p90, %r277, 2139095040;\n"
    "  or.pred    %p91, %p89, %p90;\n"
    "  or.pred    %p201, %p84, %p91;\n"
    "  setp.eq.s64   %p92, %rd21, 0;\n"
    "  @%p92 bra   $L__BB3_75;\n"
    "  add.s64   %rd100, %rd3, %rd94;\n"
    "  add.s64   %rd102, %rd100, %rd96;\n"
    "  ld.global.nc.v4.u32   {%r294, %r295, %r296, %r297}, [%rd102];\n"
    "  shl.b32   %r278, %r294, 16;\n"
    "  mov.b32 %f250, %r278;\n"
    "  and.b32    %r279, %r294, -65536;\n"
    "  mov.b32 %f251, %r279;\n"
    "  shl.b32   %r280, %r295, 16;\n"
    "  mov.b32 %f252, %r280;\n"
    "  and.b32    %r281, %r295, -65536;\n"
    "  mov.b32 %f253, %r281;\n"
    "  shl.b32   %r282, %r296, 16;\n"
    "  mov.b32 %f254, %r282;\n"
    "  and.b32    %r283, %r296, -65536;\n"
    "  mov.b32 %f255, %r283;\n"
    "  shl.b32   %r284, %r297, 16;\n"
    "  mov.b32 %f256, %r284;\n"
    "  and.b32    %r285, %r297, -65536;\n"
    "  mov.b32 %f257, %r285;\n"
    "  mov.b32 %r286, %f250;\n"
    "  and.b32    %r302, %r286, 2139095040;\n"
    "  setp.eq.s32   %p93, %r302, 2139095040;\n"
    "  mov.b32 %r287, %f251;\n"
    "  and.b32    %r303, %r287, 2139095040;\n"
    "  setp.eq.s32   %p94, %r303, 2139095040;\n"
    "  or.pred    %p95, %p93, %p94;\n"
    "  mov.b32 %r288, %f252;\n"
    "  and.b32    %r304, %r288, 2139095040;\n"
    "  setp.eq.s32   %p96, %r304, 2139095040;\n"
    "  or.pred    %p97, %p95, %p96;\n"
    "  mov.b32 %r289, %f253;\n"
    "  and.b32    %r305, %r289, 2139095040;\n"
    "  setp.eq.s32   %p98, %r305, 2139095040;\n"
    "  or.pred    %p99, %p97, %p98;\n"
    "  or.pred    %p100, %p201, %p99;\n"
    "  mov.b32 %r290, %f254;\n"
    "  and.b32    %r306, %r290, 2139095040;\n"
    "  setp.eq.s32   %p101, %r306, 2139095040;\n"
    "  mov.b32 %r291, %f255;\n"
    "  and.b32    %r307, %r291, 2139095040;\n"
    "  setp.eq.s32   %p102, %r307, 2139095040;\n"
    "  or.pred    %p103, %p101, %p102;\n"
    "  mov.b32 %r292, %f256;\n"
    "  and.b32    %r308, %r292, 2139095040;\n"
    "  setp.eq.s32   %p104, %r308, 2139095040;\n"
    "  or.pred    %p105, %p103, %p104;\n"
    "  mov.b32 %r293, %f257;\n"
    "  and.b32    %r309, %r293, 2139095040;\n"
    "  setp.eq.s32   %p106, %r309, 2139095040;\n"
    "  or.pred    %p107, %p105, %p106;\n"
    "  or.pred    %p201, %p100, %p107;\n"
    "  add.f32   %f491, %f491, %f250;\n"
    "  add.f32   %f490, %f490, %f251;\n"
    "  add.f32   %f489, %f489, %f252;\n"
    "  add.f32   %f488, %f488, %f253;\n"
    "  add.f32   %f487, %f487, %f254;\n"
    "  add.f32   %f486, %f486, %f255;\n"
    "  add.f32   %f492, %f492, %f256;\n"
    "  add.f32   %f493, %f493, %f257;\n"
    "$L__BB3_75:\n"
    "  mov.b32 %r310, %f491;\n"
    "  and.b32    %r318, %r310, 2139095040;\n"
    "  setp.eq.s32   %p108, %r318, 2139095040;\n"
    "  mov.b32 %r311, %f490;\n"
    "  and.b32    %r319, %r311, 2139095040;\n"
    "  setp.eq.s32   %p109, %r319, 2139095040;\n"
    "  or.pred    %p110, %p108, %p109;\n"
    "  mov.b32 %r312, %f489;\n"
    "  and.b32    %r320, %r312, 2139095040;\n"
    "  setp.eq.s32   %p111, %r320, 2139095040;\n"
    "  or.pred    %p112, %p110, %p111;\n"
    "  mov.b32 %r313, %f488;\n"
    "  and.b32    %r321, %r313, 2139095040;\n"
    "  setp.eq.s32   %p113, %r321, 2139095040;\n"
    "  or.pred    %p114, %p112, %p113;\n"
    "  or.pred    %p115, %p201, %p114;\n"
    "  mov.b32 %r314, %f487;\n"
    "  and.b32    %r322, %r314, 2139095040;\n"
    "  setp.eq.s32   %p116, %r322, 2139095040;\n"
    "  mov.b32 %r315, %f486;\n"
    "  and.b32    %r323, %r315, 2139095040;\n"
    "  setp.eq.s32   %p117, %r323, 2139095040;\n"
    "  or.pred    %p118, %p116, %p117;\n"
    "  mov.b32 %r316, %f492;\n"
    "  and.b32    %r324, %r316, 2139095040;\n"
    "  setp.eq.s32   %p119, %r324, 2139095040;\n"
    "  or.pred    %p120, %p118, %p119;\n"
    "  mov.b32 %r317, %f493;\n"
    "  and.b32    %r325, %r317, 2139095040;\n"
    "  setp.eq.s32   %p121, %r325, 2139095040;\n"
    "  or.pred    %p122, %p120, %p121;\n"
    "  or.pred    %p123, %p115, %p122;\n"
    "  selp.u32   %r526, 1, 0, %p123;\n"
    "  mul.f32   %f274, %f491, %f491;\n"
    "  fma.rn.f32   %f275, %f490, %f490, %f274;\n"
    "  fma.rn.f32   %f276, %f489, %f489, %f275;\n"
    "  fma.rn.f32   %f277, %f488, %f488, %f276;\n"
    "  fma.rn.f32   %f278, %f487, %f487, %f277;\n"
    "  fma.rn.f32   %f279, %f486, %f486, %f278;\n"
    "  fma.rn.f32   %f280, %f492, %f492, %f279;\n"
    "  fma.rn.f32   %f476, %f493, %f493, %f280;\n"
    "$L__BB3_76:\n"
    "  mov.u32   %r333, 16;\n"
    "  shfl.sync.bfly.b32 %f281, %f476, %r333, 31, -1;\n"
    "  add.f32   %f284, %f476, %f281;\n"
    "  mov.u32   %r336, 8;\n"
    "  shfl.sync.bfly.b32 %f283, %f284, %r336, 31, -1;\n"
    "  add.f32   %f286, %f284, %f283;\n"
    "  mov.u32   %r339, 4;\n"
    "  shfl.sync.bfly.b32 %f285, %f286, %r339, 31, -1;\n"
    "  add.f32   %f288, %f286, %f285;\n"
    "  mov.u32   %r342, 2;\n"
    "  shfl.sync.bfly.b32 %f287, %f288, %r342, 31, -1;\n"
    "  add.f32   %f290, %f288, %f287;\n"
    "  mov.u32   %r345, 1;\n"
    "  shfl.sync.bfly.b32 %f289, %f290, %r345, 31, -1;\n"
    "  add.f32   %f73, %f290, %f289;\n"
    "  shfl.sync.bfly.b32 %r331, %r526, %r333, 31, -1;\n"
    "  or.b32    %r335, %r331, %r526;\n"
    "  shfl.sync.bfly.b32 %r334, %r335, %r336, 31, -1;\n"
    "  or.b32    %r338, %r334, %r335;\n"
    "  shfl.sync.bfly.b32 %r337, %r338, %r339, 31, -1;\n"
    "  or.b32    %r341, %r337, %r338;\n"
    "  shfl.sync.bfly.b32 %r340, %r341, %r342, 31, -1;\n"
    "  or.b32    %r344, %r340, %r341;\n"
    "  shfl.sync.bfly.b32 %r343, %r344, %r345, 31, -1;\n"
    "  or.b32    %r48, %r343, %r344;\n"
    "  setp.ne.s32   %p124, %r3, 0;\n"
    "  @%p124 bra   $L__BB3_78;\n"
    "  shr.u32   %r347, %r70, 3;\n"
    "  and.b32    %r348, %r347, 536870908;\n"
    "  mov.u32   %r349, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r350, %r349, %r348;\n"
    "  st.shared.f32   [%r350], %f73;\n"
    "  mov.u32   %r351, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r352, %r351, %r348;\n"
    "  st.shared.u32   [%r352], %r48;\n"
    "$L__BB3_78:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p125, %r70, 7;\n"
    "  mov.u32   %r527, 0;\n"
    "  mov.f32   %f477, 0f00000000;\n"
    "  @%p125 bra   $L__BB3_80;\n"
    "  shl.b32   %r354, %r70, 2;\n"
    "  mov.u32   %r355, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r356, %r355, %r354;\n"
    "  ld.shared.f32   %f477, [%r356];\n"
    "  mov.u32   %r357, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r358, %r357, %r354;\n"
    "  ld.shared.u32   %r527, [%r358];\n"
    "$L__BB3_80:\n"
    "  setp.ne.s32   %p126, %r4, 0;\n"
    "  @%p126 bra   $L__BB3_83;\n"
    "  mov.u32   %r367, 16;\n"
    "  shfl.sync.bfly.b32 %f292, %f477, %r367, 31, -1;\n"
    "  add.f32   %f295, %f477, %f292;\n"
    "  mov.u32   %r370, 8;\n"
    "  shfl.sync.bfly.b32 %f294, %f295, %r370, 31, -1;\n"
    "  add.f32   %f297, %f295, %f294;\n"
    "  mov.u32   %r373, 4;\n"
    "  shfl.sync.bfly.b32 %f296, %f297, %r373, 31, -1;\n"
    "  add.f32   %f299, %f297, %f296;\n"
    "  mov.u32   %r376, 2;\n"
    "  shfl.sync.bfly.b32 %f298, %f299, %r376, 31, -1;\n"
    "  add.f32   %f301, %f299, %f298;\n"
    "  mov.u32   %r379, 1;\n"
    "  shfl.sync.bfly.b32 %f300, %f301, %r379, 31, -1;\n"
    "  add.f32   %f76, %f301, %f300;\n"
    "  shfl.sync.bfly.b32 %r365, %r527, %r367, 31, -1;\n"
    "  or.b32    %r369, %r365, %r527;\n"
    "  shfl.sync.bfly.b32 %r368, %r369, %r370, 31, -1;\n"
    "  or.b32    %r372, %r368, %r369;\n"
    "  shfl.sync.bfly.b32 %r371, %r372, %r373, 31, -1;\n"
    "  or.b32    %r375, %r371, %r372;\n"
    "  shfl.sync.bfly.b32 %r374, %r375, %r376, 31, -1;\n"
    "  or.b32    %r378, %r374, %r375;\n"
    "  shfl.sync.bfly.b32 %r377, %r378, %r379, 31, -1;\n"
    "  or.b32    %r51, %r377, %r378;\n"
    "  setp.ne.s32   %p127, %r70, 0;\n"
    "  @%p127 bra   $L__BB3_83;\n"
    "  ld.param.u32   %r506, [rq_rmsnorm_quant_bf16_param_8];\n"
    "  mov.b32 %r380, %f76;\n"
    "  and.b32    %r381, %r380, 2139095040;\n"
    "  setp.eq.s32   %p128, %r381, 2139095040;\n"
    "  selp.u32   %r382, 1, 0, %p128;\n"
    "  or.b32    %r383, %r51, %r382;\n"
    "  st.shared.u32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad], %r383;\n"
    "  cvt.rn.f32.u32   %f305, %r506;\n"
    "  div.rn.f32   %f306, %f76, %f305;\n"
    "  add.f32   %f304, %f306, %f117;\n"
    "  rsqrt.approx.ftz.f32 %f303, %f304;\n"
    "  mul.f32   %f307, %f304, 0fBF000000;\n"
    "  mul.f32   %f308, %f307, %f303;\n"
    "  fma.rn.f32   %f309, %f303, %f308, 0f3FC00000;\n"
    "  mul.f32   %f310, %f303, %f309;\n"
    "  st.shared.f32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_red], %f310;\n"
    "$L__BB3_83:\n"
    "  bar.sync 0;\n"
    "  mov.f32   %f494, 0f00000000;\n"
    "  ld.shared.u32   %r532, [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad];\n"
    "  @%p77 bra   $L__BB3_93;\n"
    "  ld.shared.f32   %f320, [_ZZ21rq_rmsnorm_quant_bf16E6sm_red];\n"
    "  cvt.u64.u32   %rd18, %r70;\n"
    "  mul.wide.u32   %rd104, %r70, 16;\n"
    "  add.s64   %rd105, %rd2, %rd104;\n"
    "  ld.global.nc.v4.u32   {%r393, %r394, %r395, %r396}, [%rd105];\n"
    "  shl.b32   %r385, %r393, 16;\n"
    "  mov.b32 %f312, %r385;\n"
    "  mul.f32   %f321, %f320, %f312;\n"
    "  mul.f32   %f491, %f491, %f321;\n"
    "  and.b32    %r386, %r393, -65536;\n"
    "  mov.b32 %f313, %r386;\n"
    "  mul.f32   %f322, %f320, %f313;\n"
    "  mul.f32   %f490, %f490, %f322;\n"
    "  shl.b32   %r387, %r394, 16;\n"
    "  mov.b32 %f314, %r387;\n"
    "  mul.f32   %f323, %f320, %f314;\n"
    "  mul.f32   %f489, %f489, %f323;\n"
    "  and.b32    %r388, %r394, -65536;\n"
    "  mov.b32 %f315, %r388;\n"
    "  mul.f32   %f324, %f320, %f315;\n"
    "  mul.f32   %f488, %f488, %f324;\n"
    "  shl.b32   %r389, %r395, 16;\n"
    "  mov.b32 %f316, %r389;\n"
    "  mul.f32   %f325, %f320, %f316;\n"
    "  mul.f32   %f487, %f487, %f325;\n"
    "  and.b32    %r390, %r395, -65536;\n"
    "  mov.b32 %f317, %r390;\n"
    "  mul.f32   %f326, %f320, %f317;\n"
    "  mul.f32   %f486, %f486, %f326;\n"
    "  shl.b32   %r391, %r396, 16;\n"
    "  mov.b32 %f318, %r391;\n"
    "  mul.f32   %f327, %f320, %f318;\n"
    "  mul.f32   %f492, %f492, %f327;\n"
    "  and.b32    %r392, %r396, -65536;\n"
    "  mov.b32 %f319, %r392;\n"
    "  mul.f32   %f328, %f320, %f319;\n"
    "  mul.f32   %f493, %f493, %f328;\n"
    "  setp.eq.s64   %p130, %rd24, 0;\n"
    "  @%p130 bra   $L__BB3_88;\n"
    "  setp.ne.s32   %p131, %r532, 0;\n"
    "  mov.u32   %r528, 2143322048;\n"
    "  mov.u32   %r529, %r528;\n"
    "  mov.u32   %r530, %r528;\n"
    "  mov.u32   %r531, %r528;\n"
    "  @%p131 bra   $L__BB3_87;\n"
    "  cvt.rn.bf16x2.f32 %r528, %f490, %f491;\n"
    "  cvt.rn.bf16x2.f32 %r529, %f488, %f489;\n"
    "  cvt.rn.bf16x2.f32 %r530, %f486, %f487;\n"
    "  cvt.rn.bf16x2.f32 %r531, %f493, %f492;\n"
    "$L__BB3_87:\n"
    "  shl.b64   %rd107, %rd9, 1;\n"
    "  add.s64   %rd108, %rd5, %rd107;\n"
    "  shl.b64   %rd109, %rd18, 4;\n"
    "  add.s64   %rd110, %rd108, %rd109;\n"
    "  st.global.v4.u32   [%rd110], {%r528, %r529, %r530, %r531};\n"
    "$L__BB3_88:\n"
    "  setp.eq.s64   %p132, %rd25, 0;\n"
    "  @%p132 bra   $L__BB3_93;\n"
    "  setp.eq.s64   %p133, %rd23, 0;\n"
    "  @%p133 bra   $L__BB3_91;\n"
    "  shl.b32   %r409, %r70, 1;\n"
    "  mul.wide.u32   %rd112, %r409, 16;\n"
    "  add.s64   %rd113, %rd1, %rd112;\n"
    "  ld.global.nc.v4.f32   {%f338, %f339, %f340, %f341}, [%rd113];\n"
    "  ld.global.nc.v4.f32   {%f346, %f347, %f348, %f349}, [%rd113+16];\n"
    "  mul.f32   %f491, %f491, %f338;\n"
    "  mul.f32   %f490, %f490, %f339;\n"
    "  mul.f32   %f489, %f489, %f340;\n"
    "  mul.f32   %f488, %f488, %f341;\n"
    "  mul.f32   %f487, %f487, %f346;\n"
    "  mul.f32   %f486, %f486, %f347;\n"
    "  mul.f32   %f492, %f492, %f348;\n"
    "  mul.f32   %f493, %f493, %f349;\n"
    "$L__BB3_91:\n"
    "  mov.b32 %r410, %f491;\n"
    "  and.b32    %r418, %r410, 2139095040;\n"
    "  setp.eq.s32   %p134, %r418, 2139095040;\n"
    "  mov.b32 %r411, %f490;\n"
    "  and.b32    %r419, %r411, 2139095040;\n"
    "  setp.eq.s32   %p135, %r419, 2139095040;\n"
    "  or.pred    %p136, %p134, %p135;\n"
    "  mov.b32 %r412, %f489;\n"
    "  and.b32    %r420, %r412, 2139095040;\n"
    "  setp.eq.s32   %p137, %r420, 2139095040;\n"
    "  or.pred    %p138, %p136, %p137;\n"
    "  mov.b32 %r413, %f488;\n"
    "  and.b32    %r421, %r413, 2139095040;\n"
    "  setp.eq.s32   %p139, %r421, 2139095040;\n"
    "  or.pred    %p140, %p138, %p139;\n"
    "  selp.u32   %r422, 1, 0, %p140;\n"
    "  or.b32    %r423, %r532, %r422;\n"
    "  mov.b32 %r414, %f487;\n"
    "  and.b32    %r424, %r414, 2139095040;\n"
    "  setp.eq.s32   %p141, %r424, 2139095040;\n"
    "  mov.b32 %r415, %f486;\n"
    "  and.b32    %r425, %r415, 2139095040;\n"
    "  setp.eq.s32   %p142, %r425, 2139095040;\n"
    "  or.pred    %p143, %p141, %p142;\n"
    "  mov.b32 %r416, %f492;\n"
    "  and.b32    %r426, %r416, 2139095040;\n"
    "  setp.eq.s32   %p144, %r426, 2139095040;\n"
    "  or.pred    %p145, %p143, %p144;\n"
    "  mov.b32 %r417, %f493;\n"
    "  and.b32    %r427, %r417, 2139095040;\n"
    "  setp.eq.s32   %p146, %r427, 2139095040;\n"
    "  or.pred    %p147, %p145, %p146;\n"
    "  selp.u32   %r428, 1, 0, %p147;\n"
    "  or.b32    %r532, %r423, %r428;\n"
    "  setp.ne.s32   %p148, %r532, 0;\n"
    "  @%p148 bra   $L__BB3_93;\n"
    "  abs.f32 %f363, %f491;\n"
    "  setp.le.f32   %p149, %f363, 0f00000000;\n"
    "  selp.f32   %f379, 0f00000000, %f363, %p149;\n"
    "  abs.f32 %f365, %f490;\n"
    "  setp.ge.f32   %p150, %f379, %f365;\n"
    "  selp.f32   %f380, %f379, %f365, %p150;\n"
    "  abs.f32 %f367, %f489;\n"
    "  setp.ge.f32   %p151, %f380, %f367;\n"
    "  selp.f32   %f381, %f380, %f367, %p151;\n"
    "  abs.f32 %f369, %f488;\n"
    "  setp.ge.f32   %p152, %f381, %f369;\n"
    "  selp.f32   %f382, %f381, %f369, %p152;\n"
    "  abs.f32 %f371, %f487;\n"
    "  setp.ge.f32   %p153, %f382, %f371;\n"
    "  selp.f32   %f383, %f382, %f371, %p153;\n"
    "  abs.f32 %f373, %f486;\n"
    "  setp.ge.f32   %p154, %f383, %f373;\n"
    "  selp.f32   %f384, %f383, %f373, %p154;\n"
    "  abs.f32 %f375, %f492;\n"
    "  setp.ge.f32   %p155, %f384, %f375;\n"
    "  selp.f32   %f385, %f384, %f375, %p155;\n"
    "  abs.f32 %f377, %f493;\n"
    "  setp.ge.f32   %p156, %f385, %f377;\n"
    "  selp.f32   %f494, %f385, %f377, %p156;\n"
    "  mov.u32   %r532, 0;\n"
    "$L__BB3_93:\n"
    "  setp.eq.s64   %p157, %rd25, 0;\n"
    "  @%p157 bra   $L__BB3_109;\n"
    "  mov.u32   %r437, 16;\n"
    "  shfl.sync.bfly.b32 %f386, %f494, %r437, 31, -1;\n"
    "  setp.ge.f32   %p159, %f494, %f386;\n"
    "  selp.f32   %f389, %f494, %f386, %p159;\n"
    "  mov.u32   %r440, 8;\n"
    "  shfl.sync.bfly.b32 %f388, %f389, %r440, 31, -1;\n"
    "  setp.ge.f32   %p160, %f389, %f388;\n"
    "  selp.f32   %f391, %f389, %f388, %p160;\n"
    "  mov.u32   %r443, 4;\n"
    "  shfl.sync.bfly.b32 %f390, %f391, %r443, 31, -1;\n"
    "  setp.ge.f32   %p161, %f391, %f390;\n"
    "  selp.f32   %f393, %f391, %f390, %p161;\n"
    "  mov.u32   %r446, 2;\n"
    "  shfl.sync.bfly.b32 %f392, %f393, %r446, 31, -1;\n"
    "  setp.ge.f32   %p162, %f393, %f392;\n"
    "  selp.f32   %f395, %f393, %f392, %p162;\n"
    "  mov.u32   %r449, 1;\n"
    "  shfl.sync.bfly.b32 %f394, %f395, %r449, 31, -1;\n"
    "  setp.ge.f32   %p163, %f395, %f394;\n"
    "  selp.f32   %f111, %f395, %f394, %p163;\n"
    "  shfl.sync.bfly.b32 %r435, %r532, %r437, 31, -1;\n"
    "  or.b32    %r439, %r435, %r532;\n"
    "  shfl.sync.bfly.b32 %r438, %r439, %r440, 31, -1;\n"
    "  or.b32    %r442, %r438, %r439;\n"
    "  shfl.sync.bfly.b32 %r441, %r442, %r443, 31, -1;\n"
    "  or.b32    %r445, %r441, %r442;\n"
    "  shfl.sync.bfly.b32 %r444, %r445, %r446, 31, -1;\n"
    "  or.b32    %r448, %r444, %r445;\n"
    "  shfl.sync.bfly.b32 %r447, %r448, %r449, 31, -1;\n"
    "  or.b32    %r63, %r447, %r448;\n"
    "  @%p124 bra   $L__BB3_96;\n"
    "  shr.u32   %r451, %r70, 3;\n"
    "  and.b32    %r452, %r451, 536870908;\n"
    "  mov.u32   %r453, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r454, %r453, %r452;\n"
    "  st.shared.f32   [%r454], %f111;\n"
    "  mov.u32   %r455, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r456, %r455, %r452;\n"
    "  st.shared.u32   [%r456], %r63;\n"
    "$L__BB3_96:\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r533, 0;\n"
    "  mov.f32   %f495, 0f00000000;\n"
    "  @%p125 bra   $L__BB3_98;\n"
    "  shl.b32   %r458, %r70, 2;\n"
    "  mov.u32   %r459, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r460, %r459, %r458;\n"
    "  ld.shared.f32   %f495, [%r460];\n"
    "  mov.u32   %r461, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r462, %r461, %r458;\n"
    "  ld.shared.u32   %r533, [%r462];\n"
    "$L__BB3_98:\n"
    "  @%p126 bra   $L__BB3_105;\n"
    "  mov.u32   %r471, 16;\n"
    "  shfl.sync.bfly.b32 %f397, %f495, %r471, 31, -1;\n"
    "  setp.ge.f32   %p166, %f495, %f397;\n"
    "  selp.f32   %f400, %f495, %f397, %p166;\n"
    "  mov.u32   %r474, 8;\n"
    "  shfl.sync.bfly.b32 %f399, %f400, %r474, 31, -1;\n"
    "  setp.ge.f32   %p167, %f400, %f399;\n"
    "  selp.f32   %f402, %f400, %f399, %p167;\n"
    "  mov.u32   %r477, 4;\n"
    "  shfl.sync.bfly.b32 %f401, %f402, %r477, 31, -1;\n"
    "  setp.ge.f32   %p168, %f402, %f401;\n"
    "  selp.f32   %f404, %f402, %f401, %p168;\n"
    "  mov.u32   %r480, 2;\n"
    "  shfl.sync.bfly.b32 %f403, %f404, %r480, 31, -1;\n"
    "  setp.ge.f32   %p169, %f404, %f403;\n"
    "  selp.f32   %f406, %f404, %f403, %p169;\n"
    "  mov.u32   %r483, 1;\n"
    "  shfl.sync.bfly.b32 %f405, %f406, %r483, 31, -1;\n"
    "  setp.ge.f32   %p170, %f406, %f405;\n"
    "  selp.f32   %f114, %f406, %f405, %p170;\n"
    "  shfl.sync.bfly.b32 %r469, %r533, %r471, 31, -1;\n"
    "  or.b32    %r473, %r469, %r533;\n"
    "  shfl.sync.bfly.b32 %r472, %r473, %r474, 31, -1;\n"
    "  or.b32    %r476, %r472, %r473;\n"
    "  shfl.sync.bfly.b32 %r475, %r476, %r477, 31, -1;\n"
    "  or.b32    %r479, %r475, %r476;\n"
    "  shfl.sync.bfly.b32 %r478, %r479, %r480, 31, -1;\n"
    "  or.b32    %r482, %r478, %r479;\n"
    "  shfl.sync.bfly.b32 %r481, %r482, %r483, 31, -1;\n"
    "  or.b32    %r66, %r481, %r482;\n"
    "  setp.ne.s32   %p171, %r70, 0;\n"
    "  @%p171 bra   $L__BB3_105;\n"
    "  st.shared.u32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad], %r66;\n"
    "  setp.eq.s32   %p172, %r66, 0;\n"
    "  @%p172 bra   $L__BB3_102;\n"
    "  mov.u32   %r484, 2143289344;\n"
    "  mov.b32 %f407, %r484;\n"
    "  shl.b64   %rd115, %rd8, 2;\n"
    "  add.s64   %rd116, %rd7, %rd115;\n"
    "  st.global.f32   [%rd116], %f407;\n"
    "  mov.u32   %r485, 0;\n"
    "  st.shared.u32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_red], %r485;\n"
    "  bra.uni   $L__BB3_105;\n"
    "$L__BB3_2:\n"
    "  setp.ge.u32   %p8, %r70, %r67;\n"
    "  mov.f32   %f447, 0f00000000;\n"
    "  mov.u32   %r511, 0;\n"
    "  @%p8 bra   $L__BB3_8;\n"
    "  mov.u32   %r511, 0;\n"
    "  mov.f32   %f447, 0f00000000;\n"
    "  setp.eq.s64   %p9, %rd21, 0;\n"
    "  @%p9 bra   $L__BB3_6;\n"
    "  mov.u32   %r507, %r70;\n"
    "$L__BB3_5:\n"
    "  cvt.u64.u32   %rd27, %r507;\n"
    "  add.s64   %rd28, %rd9, %rd27;\n"
    "  shl.b64   %rd29, %rd28, 1;\n"
    "  add.s64   %rd30, %rd4, %rd29;\n"
    "  ld.global.nc.u16   %rs5, [%rd30];\n"
    "  cvt.u32.u16   %r79, %rs5;\n"
    "  shl.b32   %r74, %r79, 16;\n"
    "  mov.b32 %f120, %r74;\n"
    "  mov.b32 %r75, %f120;\n"
    "  and.b32    %r80, %r75, 2139095040;\n"
    "  setp.eq.s32   %p10, %r80, 2139095040;\n"
    "  selp.u32   %r81, 1, 0, %p10;\n"
    "  or.b32    %r82, %r511, %r81;\n"
    "  add.s64   %rd31, %rd3, %rd29;\n"
    "  ld.global.nc.u16   %rs6, [%rd31];\n"
    "  cvt.u32.u16   %r83, %rs6;\n"
    "  shl.b32   %r76, %r83, 16;\n"
    "  mov.b32 %f122, %r76;\n"
    "  mov.b32 %r77, %f122;\n"
    "  and.b32    %r84, %r77, 2139095040;\n"
    "  setp.eq.s32   %p11, %r84, 2139095040;\n"
    "  selp.u32   %r85, 1, 0, %p11;\n"
    "  or.b32    %r86, %r82, %r85;\n"
    "  add.f32   %f124, %f120, %f122;\n"
    "  mov.b32 %r78, %f124;\n"
    "  and.b32    %r87, %r78, 2139095040;\n"
    "  setp.eq.s32   %p12, %r87, 2139095040;\n"
    "  selp.u32   %r88, 1, 0, %p12;\n"
    "  or.b32    %r511, %r86, %r88;\n"
    "  fma.rn.f32   %f447, %f124, %f124, %f447;\n"
    "  add.s32   %r507, %r507, 256;\n"
    "  setp.lt.u32   %p13, %r507, %r67;\n"
    "  @%p13 bra   $L__BB3_5;\n"
    "  bra.uni   $L__BB3_8;\n"
    "$L__BB3_6:\n"
    "  mov.u32   %r509, %r70;\n"
    "$L__BB3_7:\n"
    "  cvt.u64.u32   %rd32, %r509;\n"
    "  add.s64   %rd33, %rd9, %rd32;\n"
    "  shl.b64   %rd34, %rd33, 1;\n"
    "  add.s64   %rd35, %rd4, %rd34;\n"
    "  ld.global.nc.u16   %rs7, [%rd35];\n"
    "  cvt.u32.u16   %r93, %rs7;\n"
    "  shl.b32   %r90, %r93, 16;\n"
    "  mov.b32 %f126, %r90;\n"
    "  mov.b32 %r91, %f126;\n"
    "  and.b32    %r94, %r91, 2139095040;\n"
    "  setp.eq.s32   %p14, %r94, 2139095040;\n"
    "  selp.u32   %r95, 1, 0, %p14;\n"
    "  or.b32    %r96, %r511, %r95;\n"
    "  mov.b32 %r92, %f126;\n"
    "  and.b32    %r97, %r92, 2139095040;\n"
    "  setp.eq.s32   %p15, %r97, 2139095040;\n"
    "  selp.u32   %r98, 1, 0, %p15;\n"
    "  or.b32    %r511, %r96, %r98;\n"
    "  fma.rn.f32   %f447, %f126, %f126, %f447;\n"
    "  add.s32   %r509, %r509, 256;\n"
    "  setp.lt.u32   %p16, %r509, %r67;\n"
    "  @%p16 bra   $L__BB3_7;\n"
    "$L__BB3_8:\n"
    "  mov.u32   %r106, 16;\n"
    "  shfl.sync.bfly.b32 %f129, %f447, %r106, 31, -1;\n"
    "  add.f32   %f132, %f447, %f129;\n"
    "  mov.u32   %r109, 8;\n"
    "  shfl.sync.bfly.b32 %f131, %f132, %r109, 31, -1;\n"
    "  add.f32   %f134, %f132, %f131;\n"
    "  mov.u32   %r112, 4;\n"
    "  shfl.sync.bfly.b32 %f133, %f134, %r112, 31, -1;\n"
    "  add.f32   %f136, %f134, %f133;\n"
    "  mov.u32   %r115, 2;\n"
    "  shfl.sync.bfly.b32 %f135, %f136, %r115, 31, -1;\n"
    "  add.f32   %f138, %f136, %f135;\n"
    "  mov.u32   %r118, 1;\n"
    "  shfl.sync.bfly.b32 %f137, %f138, %r118, 31, -1;\n"
    "  add.f32   %f6, %f138, %f137;\n"
    "  shfl.sync.bfly.b32 %r104, %r511, %r106, 31, -1;\n"
    "  or.b32    %r108, %r104, %r511;\n"
    "  shfl.sync.bfly.b32 %r107, %r108, %r109, 31, -1;\n"
    "  or.b32    %r111, %r107, %r108;\n"
    "  shfl.sync.bfly.b32 %r110, %r111, %r112, 31, -1;\n"
    "  or.b32    %r114, %r110, %r111;\n"
    "  shfl.sync.bfly.b32 %r113, %r114, %r115, 31, -1;\n"
    "  or.b32    %r117, %r113, %r114;\n"
    "  shfl.sync.bfly.b32 %r116, %r117, %r118, 31, -1;\n"
    "  or.b32    %r14, %r116, %r117;\n"
    "  setp.ne.s32   %p17, %r3, 0;\n"
    "  @%p17 bra   $L__BB3_10;\n"
    "  shl.b32   %r119, %r4, 2;\n"
    "  mov.u32   %r120, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r121, %r120, %r119;\n"
    "  st.shared.f32   [%r121], %f6;\n"
    "  mov.u32   %r122, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r123, %r122, %r119;\n"
    "  st.shared.u32   [%r123], %r14;\n"
    "$L__BB3_10:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p18, %r70, 7;\n"
    "  mov.u32   %r512, 0;\n"
    "  mov.f32   %f448, 0f00000000;\n"
    "  @%p18 bra   $L__BB3_12;\n"
    "  shl.b32   %r125, %r70, 2;\n"
    "  mov.u32   %r126, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r127, %r126, %r125;\n"
    "  ld.shared.f32   %f448, [%r127];\n"
    "  mov.u32   %r128, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r129, %r128, %r125;\n"
    "  ld.shared.u32   %r512, [%r129];\n"
    "$L__BB3_12:\n"
    "  setp.ne.s32   %p19, %r4, 0;\n"
    "  @%p19 bra   $L__BB3_15;\n"
    "  mov.u32   %r137, 16;\n"
    "  shfl.sync.bfly.b32 %f140, %f448, %r137, 31, -1;\n"
    "  add.f32   %f143, %f448, %f140;\n"
    "  mov.u32   %r140, 8;\n"
    "  shfl.sync.bfly.b32 %f142, %f143, %r140, 31, -1;\n"
    "  add.f32   %f145, %f143, %f142;\n"
    "  mov.u32   %r143, 4;\n"
    "  shfl.sync.bfly.b32 %f144, %f145, %r143, 31, -1;\n"
    "  add.f32   %f147, %f145, %f144;\n"
    "  mov.u32   %r146, 2;\n"
    "  shfl.sync.bfly.b32 %f146, %f147, %r146, 31, -1;\n"
    "  add.f32   %f149, %f147, %f146;\n"
    "  mov.u32   %r149, 1;\n"
    "  shfl.sync.bfly.b32 %f148, %f149, %r149, 31, -1;\n"
    "  add.f32   %f9, %f149, %f148;\n"
    "  shfl.sync.bfly.b32 %r135, %r512, %r137, 31, -1;\n"
    "  or.b32    %r139, %r135, %r512;\n"
    "  shfl.sync.bfly.b32 %r138, %r139, %r140, 31, -1;\n"
    "  or.b32    %r142, %r138, %r139;\n"
    "  shfl.sync.bfly.b32 %r141, %r142, %r143, 31, -1;\n"
    "  or.b32    %r145, %r141, %r142;\n"
    "  shfl.sync.bfly.b32 %r144, %r145, %r146, 31, -1;\n"
    "  or.b32    %r148, %r144, %r145;\n"
    "  shfl.sync.bfly.b32 %r147, %r148, %r149, 31, -1;\n"
    "  or.b32    %r17, %r147, %r148;\n"
    "  setp.ne.s32   %p20, %r70, 0;\n"
    "  @%p20 bra   $L__BB3_15;\n"
    "  mov.b32 %r150, %f9;\n"
    "  and.b32    %r151, %r150, 2139095040;\n"
    "  setp.eq.s32   %p21, %r151, 2139095040;\n"
    "  selp.u32   %r152, 1, 0, %p21;\n"
    "  or.b32    %r153, %r17, %r152;\n"
    "  st.shared.u32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad], %r153;\n"
    "  cvt.rn.f32.u32   %f153, %r67;\n"
    "  div.rn.f32   %f154, %f9, %f153;\n"
    "  add.f32   %f152, %f154, %f117;\n"
    "  rsqrt.approx.ftz.f32 %f151, %f152;\n"
    "  mul.f32   %f155, %f152, 0fBF000000;\n"
    "  mul.f32   %f156, %f155, %f151;\n"
    "  fma.rn.f32   %f157, %f151, %f156, 0f3FC00000;\n"
    "  mul.f32   %f158, %f151, %f157;\n"
    "  st.shared.f32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_red], %f158;\n"
    "$L__BB3_15:\n"
    "  bar.sync 0;\n"
    "  ld.shared.u32   %r18, [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad];\n"
    "  ld.shared.f32   %f10, [_ZZ21rq_rmsnorm_quant_bf16E6sm_red];\n"
    "  setp.eq.s64   %p22, %rd25, 0;\n"
    "  @%p22 bra   $L__BB3_60;\n"
    "  mov.f32   %f455, 0f00000000;\n"
    "  mov.u32   %r517, %r18;\n"
    "  @%p8 bra   $L__BB3_38;\n"
    "  mov.f32   %f455, 0f00000000;\n"
    "  setp.eq.s64   %p24, %rd21, 0;\n"
    "  @%p24 bra   $L__BB3_28;\n"
    "  mov.u32   %r513, %r70;\n"
    "  mov.u32   %r517, %r18;\n"
    "$L__BB3_19:\n"
    "  cvt.u64.u32   %rd10, %r513;\n"
    "  add.s64   %rd11, %rd9, %rd10;\n"
    "  shl.b64   %rd36, %rd11, 1;\n"
    "  add.s64   %rd37, %rd4, %rd36;\n"
    "  ld.global.nc.u16   %rs8, [%rd37];\n"
    "  cvt.u32.u16   %r157, %rs8;\n"
    "  shl.b32   %r154, %r157, 16;\n"
    "  mov.b32 %f161, %r154;\n"
    "  add.s64   %rd38, %rd3, %rd36;\n"
    "  ld.global.nc.u16   %rs9, [%rd38];\n"
    "  cvt.u32.u16   %r158, %rs9;\n"
    "  shl.b32   %r155, %r158, 16;\n"
    "  mov.b32 %f162, %r155;\n"
    "  add.f32   %f164, %f161, %f162;\n"
    "  mul.f32   %f165, %f10, %f164;\n"
    "  mul.wide.u32   %rd39, %r513, 2;\n"
    "  add.s64   %rd40, %rd2, %rd39;\n"
    "  ld.global.nc.u16   %rs10, [%rd40];\n"
    "  cvt.u32.u16   %r159, %rs10;\n"
    "  shl.b32   %r156, %r159, 16;\n"
    "  mov.b32 %f163, %r156;\n"
    "  mul.f32   %f450, %f165, %f163;\n"
    "  setp.eq.s64   %p25, %rd24, 0;\n"
    "  @%p25 bra   $L__BB3_23;\n"
    "  setp.ne.s32   %p26, %r18, 0;\n"
    "  mov.u16   %rs31, 32704;\n"
    "  @%p26 bra   $L__BB3_22;\n"
    "  cvt.rn.bf16.f32 %rs31, %f450;\n"
    "$L__BB3_22:\n"
    "  add.s64   %rd42, %rd5, %rd36;\n"
    "  st.global.u16   [%rd42], %rs31;\n"
    "$L__BB3_23:\n"
    "  setp.eq.s64   %p27, %rd23, 0;\n"
    "  @%p27 bra   $L__BB3_25;\n"
    "  shl.b64   %rd43, %rd10, 2;\n"
    "  add.s64   %rd44, %rd1, %rd43;\n"
    "  ld.global.nc.f32   %f167, [%rd44];\n"
    "  mul.f32   %f450, %f450, %f167;\n"
    "$L__BB3_25:\n"
    "  mov.b32 %r160, %f450;\n"
    "  and.b32    %r161, %r160, 2139095040;\n"
    "  setp.eq.s32   %p28, %r161, 2139095040;\n"
    "  selp.u32   %r162, 1, 0, %p28;\n"
    "  or.b32    %r517, %r517, %r162;\n"
    "  setp.ne.s32   %p29, %r517, 0;\n"
    "  @%p29 bra   $L__BB3_27;\n"
    "  abs.f32 %f169, %f450;\n"
    "  setp.ge.f32   %p30, %f455, %f169;\n"
    "  selp.f32   %f455, %f455, %f169, %p30;\n"
    "$L__BB3_27:\n"
    "  cvt.u32.u64   %r163, %rd10;\n"
    "  add.s32   %r513, %r163, 256;\n"
    "  setp.lt.u32   %p31, %r513, %r67;\n"
    "  @%p31 bra   $L__BB3_19;\n"
    "  bra.uni   $L__BB3_38;\n"
    "$L__BB3_60:\n"
    "  @%p8 bra   $L__BB3_109;\n"
    "  setp.eq.s32   %p68, %r18, 0;\n"
    "  @%p68 bra   $L__BB3_65;\n"
    "  setp.eq.s64   %p69, %rd24, 0;\n"
    "  @%p69 bra   $L__BB3_64;\n"
    "$L__BB3_63:\n"
    "  cvt.u64.u32   %rd74, %r70;\n"
    "  add.s64   %rd75, %rd9, %rd74;\n"
    "  shl.b64   %rd76, %rd75, 1;\n"
    "  add.s64   %rd77, %rd5, %rd76;\n"
    "  mov.u16   %rs23, 32704;\n"
    "  st.global.u16   [%rd77], %rs23;\n"
    "  add.s32   %r70, %r70, 256;\n"
    "  setp.lt.u32   %p70, %r70, %r67;\n"
    "  @%p70 bra   $L__BB3_63;\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_64:\n"
    "  add.s32   %r70, %r70, 256;\n"
    "  setp.lt.u32   %p71, %r70, %r67;\n"
    "  @%p71 bra   $L__BB3_64;\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_28:\n"
    "  mov.u32   %r515, %r70;\n"
    "  mov.u32   %r517, %r18;\n"
    "$L__BB3_29:\n"
    "  cvt.u64.u32   %rd12, %r515;\n"
    "  add.s64   %rd13, %rd9, %rd12;\n"
    "  shl.b64   %rd45, %rd13, 1;\n"
    "  add.s64   %rd46, %rd4, %rd45;\n"
    "  ld.global.nc.u16   %rs13, [%rd46];\n"
    "  cvt.u32.u16   %r166, %rs13;\n"
    "  shl.b32   %r164, %r166, 16;\n"
    "  mov.b32 %f172, %r164;\n"
    "  mul.f32   %f174, %f10, %f172;\n"
    "  mul.wide.u32   %rd47, %r515, 2;\n"
    "  add.s64   %rd48, %rd2, %rd47;\n"
    "  ld.global.nc.u16   %rs14, [%rd48];\n"
    "  cvt.u32.u16   %r167, %rs14;\n"
    "  shl.b32   %r165, %r167, 16;\n"
    "  mov.b32 %f173, %r165;\n"
    "  mul.f32   %f453, %f174, %f173;\n"
    "  setp.eq.s64   %p32, %rd24, 0;\n"
    "  @%p32 bra   $L__BB3_33;\n"
    "  setp.ne.s32   %p33, %r18, 0;\n"
    "  mov.u16   %rs32, 32704;\n"
    "  @%p33 bra   $L__BB3_32;\n"
    "  cvt.rn.bf16.f32 %rs32, %f453;\n"
    "$L__BB3_32:\n"
    "  add.s64   %rd50, %rd5, %rd45;\n"
    "  st.global.u16   [%rd50], %rs32;\n"
    "$L__BB3_33:\n"
    "  setp.eq.s64   %p34, %rd23, 0;\n"
    "  @%p34 bra   $L__BB3_35;\n"
    "  shl.b64   %rd51, %rd12, 2;\n"
    "  add.s64   %rd52, %rd1, %rd51;\n"
    "  ld.global.nc.f32   %f176, [%rd52];\n"
    "  mul.f32   %f453, %f453, %f176;\n"
    "$L__BB3_35:\n"
    "  mov.b32 %r168, %f453;\n"
    "  and.b32    %r169, %r168, 2139095040;\n"
    "  setp.eq.s32   %p35, %r169, 2139095040;\n"
    "  selp.u32   %r170, 1, 0, %p35;\n"
    "  or.b32    %r517, %r517, %r170;\n"
    "  setp.ne.s32   %p36, %r517, 0;\n"
    "  @%p36 bra   $L__BB3_37;\n"
    "  abs.f32 %f178, %f453;\n"
    "  setp.ge.f32   %p37, %f455, %f178;\n"
    "  selp.f32   %f455, %f455, %f178, %p37;\n"
    "$L__BB3_37:\n"
    "  cvt.u32.u64   %r171, %rd12;\n"
    "  add.s32   %r515, %r171, 256;\n"
    "  setp.lt.u32   %p38, %r515, %r67;\n"
    "  @%p38 bra   $L__BB3_29;\n"
    "$L__BB3_38:\n"
    "  mov.u32   %r179, 16;\n"
    "  shfl.sync.bfly.b32 %f180, %f455, %r179, 31, -1;\n"
    "  setp.ge.f32   %p39, %f455, %f180;\n"
    "  selp.f32   %f183, %f455, %f180, %p39;\n"
    "  mov.u32   %r182, 8;\n"
    "  shfl.sync.bfly.b32 %f182, %f183, %r182, 31, -1;\n"
    "  setp.ge.f32   %p40, %f183, %f182;\n"
    "  selp.f32   %f185, %f183, %f182, %p40;\n"
    "  mov.u32   %r185, 4;\n"
    "  shfl.sync.bfly.b32 %f184, %f185, %r185, 31, -1;\n"
    "  setp.ge.f32   %p41, %f185, %f184;\n"
    "  selp.f32   %f187, %f185, %f184, %p41;\n"
    "  mov.u32   %r188, 2;\n"
    "  shfl.sync.bfly.b32 %f186, %f187, %r188, 31, -1;\n"
    "  setp.ge.f32   %p42, %f187, %f186;\n"
    "  selp.f32   %f189, %f187, %f186, %p42;\n"
    "  mov.u32   %r191, 1;\n"
    "  shfl.sync.bfly.b32 %f188, %f189, %r191, 31, -1;\n"
    "  setp.ge.f32   %p43, %f189, %f188;\n"
    "  selp.f32   %f24, %f189, %f188, %p43;\n"
    "  shfl.sync.bfly.b32 %r177, %r517, %r179, 31, -1;\n"
    "  or.b32    %r181, %r177, %r517;\n"
    "  shfl.sync.bfly.b32 %r180, %r181, %r182, 31, -1;\n"
    "  or.b32    %r184, %r180, %r181;\n"
    "  shfl.sync.bfly.b32 %r183, %r184, %r185, 31, -1;\n"
    "  or.b32    %r187, %r183, %r184;\n"
    "  shfl.sync.bfly.b32 %r186, %r187, %r188, 31, -1;\n"
    "  or.b32    %r190, %r186, %r187;\n"
    "  shfl.sync.bfly.b32 %r189, %r190, %r191, 31, -1;\n"
    "  or.b32    %r28, %r189, %r190;\n"
    "  @%p17 bra   $L__BB3_40;\n"
    "  shl.b32   %r192, %r4, 2;\n"
    "  mov.u32   %r193, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r194, %r193, %r192;\n"
    "  st.shared.f32   [%r194], %f24;\n"
    "  mov.u32   %r195, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r196, %r195, %r192;\n"
    "  st.shared.u32   [%r196], %r28;\n"
    "$L__BB3_40:\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r518, 0;\n"
    "  mov.f32   %f456, 0f00000000;\n"
    "  @%p18 bra   $L__BB3_42;\n"
    "  shl.b32   %r198, %r70, 2;\n"
    "  mov.u32   %r199, _ZZ21rq_rmsnorm_quant_bf16E6sm_red;\n"
    "  add.s32   %r200, %r199, %r198;\n"
    "  ld.shared.f32   %f456, [%r200];\n"
    "  mov.u32   %r201, _ZZ21rq_rmsnorm_quant_bf16E6sm_bad;\n"
    "  add.s32   %r202, %r201, %r198;\n"
    "  ld.shared.u32   %r518, [%r202];\n"
    "$L__BB3_42:\n"
    "  @%p19 bra   $L__BB3_49;\n"
    "  mov.u32   %r210, 16;\n"
    "  shfl.sync.bfly.b32 %f191, %f456, %r210, 31, -1;\n"
    "  setp.ge.f32   %p47, %f456, %f191;\n"
    "  selp.f32   %f194, %f456, %f191, %p47;\n"
    "  mov.u32   %r213, 8;\n"
    "  shfl.sync.bfly.b32 %f193, %f194, %r213, 31, -1;\n"
    "  setp.ge.f32   %p48, %f194, %f193;\n"
    "  selp.f32   %f196, %f194, %f193, %p48;\n"
    "  mov.u32   %r216, 4;\n"
    "  shfl.sync.bfly.b32 %f195, %f196, %r216, 31, -1;\n"
    "  setp.ge.f32   %p49, %f196, %f195;\n"
    "  selp.f32   %f198, %f196, %f195, %p49;\n"
    "  mov.u32   %r219, 2;\n"
    "  shfl.sync.bfly.b32 %f197, %f198, %r219, 31, -1;\n"
    "  setp.ge.f32   %p50, %f198, %f197;\n"
    "  selp.f32   %f200, %f198, %f197, %p50;\n"
    "  mov.u32   %r222, 1;\n"
    "  shfl.sync.bfly.b32 %f199, %f200, %r222, 31, -1;\n"
    "  setp.ge.f32   %p51, %f200, %f199;\n"
    "  selp.f32   %f27, %f200, %f199, %p51;\n"
    "  shfl.sync.bfly.b32 %r208, %r518, %r210, 31, -1;\n"
    "  or.b32    %r212, %r208, %r518;\n"
    "  shfl.sync.bfly.b32 %r211, %r212, %r213, 31, -1;\n"
    "  or.b32    %r215, %r211, %r212;\n"
    "  shfl.sync.bfly.b32 %r214, %r215, %r216, 31, -1;\n"
    "  or.b32    %r218, %r214, %r215;\n"
    "  shfl.sync.bfly.b32 %r217, %r218, %r219, 31, -1;\n"
    "  or.b32    %r221, %r217, %r218;\n"
    "  shfl.sync.bfly.b32 %r220, %r221, %r222, 31, -1;\n"
    "  or.b32    %r31, %r220, %r221;\n"
    "  setp.ne.s32   %p52, %r70, 0;\n"
    "  @%p52 bra   $L__BB3_49;\n"
    "  st.shared.u32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad], %r31;\n"
    "  setp.eq.s32   %p53, %r31, 0;\n"
    "  @%p53 bra   $L__BB3_46;\n"
    "  mov.u32   %r223, 2143289344;\n"
    "  mov.b32 %f201, %r223;\n"
    "  shl.b64   %rd53, %rd8, 2;\n"
    "  add.s64   %rd54, %rd7, %rd53;\n"
    "  st.global.f32   [%rd54], %f201;\n"
    "  mov.u32   %r224, 0;\n"
    "  st.shared.u32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_red], %r224;\n"
    "  bra.uni   $L__BB3_49;\n"
    "$L__BB3_65:\n"
    "  setp.eq.s64   %p72, %rd21, 0;\n"
    "  @%p72 bra   $L__BB3_69;\n"
    "$L__BB3_66:\n"
    "  cvt.u64.u32   %rd78, %r70;\n"
    "  add.s64   %rd16, %rd9, %rd78;\n"
    "  shl.b64   %rd79, %rd16, 1;\n"
    "  add.s64   %rd80, %rd4, %rd79;\n"
    "  ld.global.nc.u16   %rs24, [%rd80];\n"
    "  cvt.u32.u16   %r237, %rs24;\n"
    "  shl.b32   %r234, %r237, 16;\n"
    "  mov.b32 %f215, %r234;\n"
    "  add.s64   %rd81, %rd3, %rd79;\n"
    "  ld.global.nc.u16   %rs25, [%rd81];\n"
    "  cvt.u32.u16   %r238, %rs25;\n"
    "  shl.b32   %r235, %r238, 16;\n"
    "  mov.b32 %f216, %r235;\n"
    "  add.f32   %f218, %f215, %f216;\n"
    "  mul.f32   %f219, %f10, %f218;\n"
    "  mul.wide.u32   %rd82, %r70, 2;\n"
    "  add.s64   %rd83, %rd2, %rd82;\n"
    "  ld.global.nc.u16   %rs26, [%rd83];\n"
    "  cvt.u32.u16   %r239, %rs26;\n"
    "  shl.b32   %r236, %r239, 16;\n"
    "  mov.b32 %f217, %r236;\n"
    "  mul.f32   %f37, %f219, %f217;\n"
    "  setp.eq.s64   %p73, %rd24, 0;\n"
    "  @%p73 bra   $L__BB3_68;\n"
    "  cvt.rn.bf16.f32 %rs27, %f37;\n"
    "  add.s64   %rd85, %rd5, %rd79;\n"
    "  st.global.u16   [%rd85], %rs27;\n"
    "$L__BB3_68:\n"
    "  add.s32   %r70, %r70, 256;\n"
    "  setp.lt.u32   %p74, %r70, %r67;\n"
    "  @%p74 bra   $L__BB3_66;\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_69:\n"
    "  cvt.u64.u32   %rd86, %r70;\n"
    "  add.s64   %rd17, %rd9, %rd86;\n"
    "  shl.b64   %rd87, %rd17, 1;\n"
    "  add.s64   %rd88, %rd4, %rd87;\n"
    "  ld.global.nc.u16   %rs28, [%rd88];\n"
    "  cvt.u32.u16   %r242, %rs28;\n"
    "  shl.b32   %r240, %r242, 16;\n"
    "  mov.b32 %f221, %r240;\n"
    "  mul.f32   %f223, %f10, %f221;\n"
    "  mul.wide.u32   %rd89, %r70, 2;\n"
    "  add.s64   %rd90, %rd2, %rd89;\n"
    "  ld.global.nc.u16   %rs29, [%rd90];\n"
    "  cvt.u32.u16   %r243, %rs29;\n"
    "  shl.b32   %r241, %r243, 16;\n"
    "  mov.b32 %f222, %r241;\n"
    "  mul.f32   %f38, %f223, %f222;\n"
    "  setp.eq.s64   %p75, %rd24, 0;\n"
    "  @%p75 bra   $L__BB3_71;\n"
    "  cvt.rn.bf16.f32 %rs30, %f38;\n"
    "  add.s64   %rd92, %rd5, %rd87;\n"
    "  st.global.u16   [%rd92], %rs30;\n"
    "$L__BB3_71:\n"
    "  add.s32   %r70, %r70, 256;\n"
    "  setp.lt.u32   %p76, %r70, %r67;\n"
    "  @%p76 bra   $L__BB3_69;\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_102:\n"
    "  setp.leu.f32   %p173, %f114, 0f00000000;\n"
    "  setp.gt.f32   %p174, %f114, 0f00000000;\n"
    "  mov.f32   %f496, 0f00000000;\n"
    "  mul.f32   %f409, %f114, 0f3C010204;\n"
    "  selp.f32   %f410, %f409, 0f3F800000, %p174;\n"
    "  shl.b64   %rd118, %rd8, 2;\n"
    "  add.s64   %rd119, %rd7, %rd118;\n"
    "  st.global.f32   [%rd119], %f410;\n"
    "  @%p173 bra   $L__BB3_104;\n"
    "  mov.f32   %f411, 0f42FE0000;\n"
    "  div.rn.f32   %f496, %f411, %f114;\n"
    "$L__BB3_104:\n"
    "  st.shared.f32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_red], %f496;\n"
    "$L__BB3_105:\n"
    "  bar.sync 0;\n"
    "  @%p77 bra   $L__BB3_109;\n"
    "  ld.shared.u32   %r487, [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad];\n"
    "  setp.eq.s32   %p176, %r487, 0;\n"
    "  add.s64   %rd121, %rd6, %rd9;\n"
    "  mul.wide.u32   %rd122, %r70, 8;\n"
    "  add.s64   %rd19, %rd121, %rd122;\n"
    "  @%p176 bra   $L__BB3_108;\n"
    "  mov.u32   %r488, 0;\n"
    "  st.global.v2.u32   [%rd19], {%r488, %r488};\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_108:\n"
    "  ld.shared.f32   %f420, [_ZZ21rq_rmsnorm_quant_bf16E6sm_red];\n"
    "  mul.f32   %f421, %f491, %f420;\n"
    "  mul.f32   %f422, %f490, %f420;\n"
    "  mul.f32   %f423, %f489, %f420;\n"
    "  mul.f32   %f424, %f488, %f420;\n"
    "  setp.gt.f32   %p177, %f421, 0f42FE0000;\n"
    "  setp.lt.f32   %p178, %f421, 0fC2FE0000;\n"
    "  selp.f32   %f425, 0fC2FE0000, %f421, %p178;\n"
    "  selp.f32   %f426, 0f42FE0000, %f425, %p177;\n"
    "  setp.num.f32   %p179, %f426, %f426;\n"
    "  selp.f32   %f412, %f426, 0f00000000, %p179;\n"
    "  cvt.rni.s32.f32 %r489, %f412;\n"
    "  setp.gt.f32   %p180, %f422, 0f42FE0000;\n"
    "  setp.lt.f32   %p181, %f422, 0fC2FE0000;\n"
    "  selp.f32   %f427, 0fC2FE0000, %f422, %p181;\n"
    "  selp.f32   %f428, 0f42FE0000, %f427, %p180;\n"
    "  setp.num.f32   %p182, %f428, %f428;\n"
    "  selp.f32   %f413, %f428, 0f00000000, %p182;\n"
    "  cvt.rni.s32.f32 %r490, %f413;\n"
    "  setp.gt.f32   %p183, %f423, 0f42FE0000;\n"
    "  setp.lt.f32   %p184, %f423, 0fC2FE0000;\n"
    "  selp.f32   %f429, 0fC2FE0000, %f423, %p184;\n"
    "  selp.f32   %f430, 0f42FE0000, %f429, %p183;\n"
    "  setp.num.f32   %p185, %f430, %f430;\n"
    "  selp.f32   %f414, %f430, 0f00000000, %p185;\n"
    "  cvt.rni.s32.f32 %r491, %f414;\n"
    "  setp.gt.f32   %p186, %f424, 0f42FE0000;\n"
    "  setp.lt.f32   %p187, %f424, 0fC2FE0000;\n"
    "  selp.f32   %f431, 0fC2FE0000, %f424, %p187;\n"
    "  selp.f32   %f432, 0f42FE0000, %f431, %p186;\n"
    "  setp.num.f32   %p188, %f432, %f432;\n"
    "  selp.f32   %f415, %f432, 0f00000000, %p188;\n"
    "  cvt.rni.s32.f32 %r492, %f415;\n"
    "  mov.u32   %r497, 64;\n"
    "  prmt.b32   %r498, %r489, %r490, %r497;\n"
    "  mov.u32   %r499, 1040;\n"
    "  prmt.b32   %r500, %r498, %r491, %r499;\n"
    "  mov.u32   %r501, 16912;\n"
    "  mul.f32   %f433, %f487, %f420;\n"
    "  mul.f32   %f434, %f486, %f420;\n"
    "  mul.f32   %f435, %f492, %f420;\n"
    "  mul.f32   %f436, %f493, %f420;\n"
    "  setp.gt.f32   %p189, %f433, 0f42FE0000;\n"
    "  setp.lt.f32   %p190, %f433, 0fC2FE0000;\n"
    "  selp.f32   %f437, 0fC2FE0000, %f433, %p190;\n"
    "  selp.f32   %f438, 0f42FE0000, %f437, %p189;\n"
    "  setp.num.f32   %p191, %f438, %f438;\n"
    "  selp.f32   %f416, %f438, 0f00000000, %p191;\n"
    "  cvt.rni.s32.f32 %r493, %f416;\n"
    "  setp.gt.f32   %p192, %f434, 0f42FE0000;\n"
    "  setp.lt.f32   %p193, %f434, 0fC2FE0000;\n"
    "  selp.f32   %f439, 0fC2FE0000, %f434, %p193;\n"
    "  selp.f32   %f440, 0f42FE0000, %f439, %p192;\n"
    "  setp.num.f32   %p194, %f440, %f440;\n"
    "  selp.f32   %f417, %f440, 0f00000000, %p194;\n"
    "  cvt.rni.s32.f32 %r494, %f417;\n"
    "  setp.gt.f32   %p195, %f435, 0f42FE0000;\n"
    "  setp.lt.f32   %p196, %f435, 0fC2FE0000;\n"
    "  selp.f32   %f441, 0fC2FE0000, %f435, %p196;\n"
    "  selp.f32   %f442, 0f42FE0000, %f441, %p195;\n"
    "  setp.num.f32   %p197, %f442, %f442;\n"
    "  selp.f32   %f418, %f442, 0f00000000, %p197;\n"
    "  cvt.rni.s32.f32 %r495, %f418;\n"
    "  setp.gt.f32   %p198, %f436, 0f42FE0000;\n"
    "  setp.lt.f32   %p199, %f436, 0fC2FE0000;\n"
    "  selp.f32   %f443, 0fC2FE0000, %f436, %p199;\n"
    "  selp.f32   %f444, 0f42FE0000, %f443, %p198;\n"
    "  setp.num.f32   %p200, %f444, %f444;\n"
    "  selp.f32   %f419, %f444, 0f00000000, %p200;\n"
    "  cvt.rni.s32.f32 %r496, %f419;\n"
    "  prmt.b32   %r502, %r493, %r494, %r497;\n"
    "  prmt.b32   %r503, %r502, %r495, %r499;\n"
    "  prmt.b32   %r504, %r503, %r496, %r501;\n"
    "  prmt.b32   %r505, %r500, %r492, %r501;\n"
    "  st.global.v2.u32   [%rd19], {%r505, %r504};\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_46:\n"
    "  setp.leu.f32   %p54, %f27, 0f00000000;\n"
    "  setp.gt.f32   %p55, %f27, 0f00000000;\n"
    "  mov.f32   %f457, 0f00000000;\n"
    "  mul.f32   %f203, %f27, 0f3C010204;\n"
    "  selp.f32   %f204, %f203, 0f3F800000, %p55;\n"
    "  shl.b64   %rd55, %rd8, 2;\n"
    "  add.s64   %rd56, %rd7, %rd55;\n"
    "  st.global.f32   [%rd56], %f204;\n"
    "  @%p54 bra   $L__BB3_48;\n"
    "  mov.f32   %f205, 0f42FE0000;\n"
    "  div.rn.f32   %f457, %f205, %f27;\n"
    "$L__BB3_48:\n"
    "  st.shared.f32   [_ZZ21rq_rmsnorm_quant_bf16E6sm_red], %f457;\n"
    "$L__BB3_49:\n"
    "  bar.sync 0;\n"
    "  @%p8 bra   $L__BB3_109;\n"
    "  ld.shared.u32   %r225, [_ZZ21rq_rmsnorm_quant_bf16E6sm_bad];\n"
    "  setp.eq.s32   %p57, %r225, 0;\n"
    "  @%p57 bra   $L__BB3_54;\n"
    "  setp.eq.s64   %p58, %rd24, 0;\n"
    "  @%p58 bra   $L__BB3_53;\n"
    "$L__BB3_52:\n"
    "  cvt.u64.u32   %rd57, %r70;\n"
    "  add.s64   %rd58, %rd9, %rd57;\n"
    "  add.s64   %rd59, %rd6, %rd58;\n"
    "  mov.u16   %rs17, 0;\n"
    "  st.global.u8   [%rd59], %rs17;\n"
    "  shl.b64   %rd60, %rd58, 1;\n"
    "  add.s64   %rd61, %rd5, %rd60;\n"
    "  mov.u16   %rs18, 32704;\n"
    "  st.global.u16   [%rd61], %rs18;\n"
    "  add.s32   %r70, %r70, 256;\n"
    "  setp.lt.u32   %p59, %r70, %r67;\n"
    "  @%p59 bra   $L__BB3_52;\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_53:\n"
    "  cvt.u64.u32   %rd62, %r70;\n"
    "  add.s64   %rd63, %rd9, %rd62;\n"
    "  add.s64   %rd64, %rd6, %rd63;\n"
    "  mov.u16   %rs19, 0;\n"
    "  st.global.u8   [%rd64], %rs19;\n"
    "  add.s32   %r70, %r70, 256;\n"
    "  setp.lt.u32   %p60, %r70, %r67;\n"
    "  @%p60 bra   $L__BB3_53;\n"
    "  bra.uni   $L__BB3_109;\n"
    "$L__BB3_54:\n"
    "  ld.shared.f32   %f30, [_ZZ21rq_rmsnorm_quant_bf16E6sm_red];\n"
    "$L__BB3_55:\n"
    "  cvt.u64.u32   %rd14, %r70;\n"
    "  add.s64   %rd15, %rd9, %rd14;\n"
    "  shl.b64   %rd65, %rd15, 1;\n"
    "  add.s64   %rd66, %rd4, %rd65;\n"
    "  ld.global.nc.u16   %rs20, [%rd66];\n"
    "  cvt.u32.u16   %r227, %rs20;\n"
    "  shl.b32   %r226, %r227, 16;\n"
    "  mov.b32 %f458, %r226;\n"
    "  setp.eq.s64   %p61, %rd21, 0;\n"
    "  @%p61 bra   $L__BB3_57;\n"
    "  add.s64   %rd68, %rd3, %rd65;\n"
    "  ld.global.nc.u16   %rs21, [%rd68];\n"
    "  cvt.u32.u16   %r229, %rs21;\n"
    "  shl.b32   %r228, %r229, 16;\n"
    "  mov.b32 %f207, %r228;\n"
    "  add.f32   %f458, %f458, %f207;\n"
    "$L__BB3_57:\n"
    "  shl.b64   %rd69, %rd14, 1;\n"
    "  add.s64   %rd70, %rd2, %rd69;\n"
    "  ld.global.nc.u16   %rs22, [%rd70];\n"
    "  cvt.u32.u16   %r231, %rs22;\n"
    "  shl.b32   %r230, %r231, 16;\n"
    "  mov.b32 %f208, %r230;\n"
    "  mul.f32   %f209, %f10, %f458;\n"
    "  mul.f32   %f459, %f209, %f208;\n"
    "  setp.eq.s64   %p62, %rd23, 0;\n"
    "  @%p62 bra   $L__BB3_59;\n"
    "  shl.b64   %rd71, %rd14, 2;\n"
    "  add.s64   %rd72, %rd1, %rd71;\n"
    "  ld.global.nc.f32   %f210, [%rd72];\n"
    "  mul.f32   %f459, %f459, %f210;\n"
    "$L__BB3_59:\n"
    "  mul.f32   %f212, %f30, %f459;\n"
    "  setp.gt.f32   %p63, %f212, 0f42FE0000;\n"
    "  setp.lt.f32   %p64, %f212, 0fC2FE0000;\n"
    "  selp.f32   %f213, 0fC2FE0000, %f212, %p64;\n"
    "  selp.f32   %f214, 0f42FE0000, %f213, %p63;\n"
    "  setp.num.f32   %p65, %f214, %f214;\n"
    "  selp.f32   %f211, %f214, 0f00000000, %p65;\n"
    "  cvt.rni.s32.f32 %r232, %f211;\n"
    "  add.s64   %rd73, %rd6, %rd15;\n"
    "  st.global.u8   [%rd73], %r232;\n"
    "  cvt.u32.u64   %r233, %rd14;\n"
    "  add.s32   %r70, %r233, 256;\n"
    "  setp.lt.u32   %p66, %r70, %r67;\n"
    "  @%p66 bra   $L__BB3_55;\n"
    "$L__BB3_109:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_wukong_fm_bf16(\n"
    "  .param .u64 rq_wukong_fm_bf16_param_0,\n"
    "  .param .u64 rq_wukong_fm_bf16_param_1,\n"
    "  .param .u64 rq_wukong_fm_bf16_param_2,\n"
    "  .param .u32 rq_wukong_fm_bf16_param_3,\n"
    "  .param .u32 rq_wukong_fm_bf16_param_4,\n"
    "  .param .u32 rq_wukong_fm_bf16_param_5,\n"
    "  .param .u32 rq_wukong_fm_bf16_param_6,\n"
    "  .param .f32 rq_wukong_fm_bf16_param_7\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<40>;\n"
    "  .reg .b16   %rs<8>;\n"
    "  .reg .f32   %f<65>;\n"
    "  .reg .b32   %r<145>;\n"
    "  .reg .b64   %rd<81>;\n"
    "  ld.param.u64   %rd19, [rq_wukong_fm_bf16_param_0];\n"
    "  ld.param.u64   %rd20, [rq_wukong_fm_bf16_param_1];\n"
    "  ld.param.u64   %rd21, [rq_wukong_fm_bf16_param_2];\n"
    "  ld.param.u32   %r28, [rq_wukong_fm_bf16_param_3];\n"
    "  ld.param.u32   %r29, [rq_wukong_fm_bf16_param_4];\n"
    "  ld.param.u32   %r30, [rq_wukong_fm_bf16_param_5];\n"
    "  ld.param.u32   %r31, [rq_wukong_fm_bf16_param_6];\n"
    "  ld.param.f32   %f17, [rq_wukong_fm_bf16_param_7];\n"
    "  cvta.to.global.u64   %rd1, %rd20;\n"
    "  cvta.to.global.u64   %rd2, %rd19;\n"
    "  cvta.to.global.u64   %rd3, %rd21;\n"
    "  mov.u32 %r32, %tid.x;\n"
    "  shr.u32   %r2, %r32, 5;\n"
    "  and.b32    %r3, %r32, 31;\n"
    "  and.b32    %r33, %r30, 7;\n"
    "  and.b32    %r34, %r29, 15;\n"
    "  or.b32    %r35, %r33, %r34;\n"
    "  and.b32    %r36, %r31, 15;\n"
    "  or.b32    %r37, %r35, %r36;\n"
    "  setp.eq.s32   %p1, %r37, 0;\n"
    "  @%p1 bra   $L__BB4_9;\n"
    "  mov.u32 %r38, %ctaid.y;\n"
    "  mov.u32 %r39, %ctaid.x;\n"
    "  shl.b32   %r40, %r39, 3;\n"
    "  add.s32   %r5, %r40, %r2;\n"
    "  setp.ge.u32   %p2, %r38, %r28;\n"
    "  mul.lo.s32   %r6, %r30, %r29;\n"
    "  setp.ge.u32   %p3, %r5, %r6;\n"
    "  or.pred    %p4, %p2, %p3;\n"
    "  @%p4 bra   $L__BB4_19;\n"
    "  cvt.u64.u32   %rd4, %r38;\n"
    "  setp.ge.u32   %p5, %r3, %r31;\n"
    "  mov.u32   %r139, 0;\n"
    "  mov.f32   %f56, 0f00000000;\n"
    "  @%p5 bra   $L__BB4_5;\n"
    "  div.u32   %r43, %r5, %r30;\n"
    "  cvt.u64.u32   %rd22, %r31;\n"
    "  mul.lo.s32   %r44, %r43, %r30;\n"
    "  sub.s32   %r45, %r5, %r44;\n"
    "  cvt.u64.u32   %rd23, %r45;\n"
    "  cvt.u64.u32   %rd24, %r30;\n"
    "  mul.lo.s64   %rd25, %rd4, %rd24;\n"
    "  add.s64   %rd26, %rd25, %rd23;\n"
    "  mul.lo.s64   %rd5, %rd26, %rd22;\n"
    "  cvt.u64.u32   %rd27, %r43;\n"
    "  cvt.u64.u32   %rd28, %r29;\n"
    "  mul.lo.s64   %rd29, %rd4, %rd28;\n"
    "  add.s64   %rd30, %rd29, %rd27;\n"
    "  mul.lo.s64   %rd6, %rd30, %rd22;\n"
    "  mov.f32   %f56, 0f00000000;\n"
    "  mov.u32   %r139, 0;\n"
    "  mov.u32   %r137, %r3;\n"
    "$L__BB4_4:\n"
    "  cvt.u64.u32   %rd31, %r137;\n"
    "  add.s64   %rd32, %rd6, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 1;\n"
    "  add.s64   %rd34, %rd2, %rd33;\n"
    "  ld.global.nc.u16   %rs3, [%rd34];\n"
    "  cvt.u32.u16   %r50, %rs3;\n"
    "  shl.b32   %r46, %r50, 16;\n"
    "  mov.b32 %f20, %r46;\n"
    "  add.s64   %rd35, %rd5, %rd31;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd1, %rd36;\n"
    "  ld.global.nc.u16   %rs4, [%rd37];\n"
    "  cvt.u32.u16   %r51, %rs4;\n"
    "  shl.b32   %r47, %r51, 16;\n"
    "  mov.b32 %f21, %r47;\n"
    "  mov.b32 %r48, %f20;\n"
    "  and.b32    %r52, %r48, 2139095040;\n"
    "  setp.eq.s32   %p6, %r52, 2139095040;\n"
    "  mov.b32 %r49, %f21;\n"
    "  and.b32    %r53, %r49, 2139095040;\n"
    "  setp.eq.s32   %p7, %r53, 2139095040;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  selp.u32   %r54, 1, 0, %p8;\n"
    "  or.b32    %r139, %r139, %r54;\n"
    "  fma.rn.f32   %f56, %f20, %f21, %f56;\n"
    "  add.s32   %r137, %r137, 32;\n"
    "  setp.lt.u32   %p9, %r137, %r31;\n"
    "  @%p9 bra   $L__BB4_4;\n"
    "$L__BB4_5:\n"
    "  mov.u32   %r62, 16;\n"
    "  shfl.sync.bfly.b32 %f24, %f56, %r62, 31, -1;\n"
    "  add.f32   %f27, %f56, %f24;\n"
    "  mov.u32   %r65, 8;\n"
    "  shfl.sync.bfly.b32 %f26, %f27, %r65, 31, -1;\n"
    "  add.f32   %f29, %f27, %f26;\n"
    "  mov.u32   %r68, 4;\n"
    "  shfl.sync.bfly.b32 %f28, %f29, %r68, 31, -1;\n"
    "  add.f32   %f31, %f29, %f28;\n"
    "  mov.u32   %r71, 2;\n"
    "  shfl.sync.bfly.b32 %f30, %f31, %r71, 31, -1;\n"
    "  add.f32   %f33, %f31, %f30;\n"
    "  mov.u32   %r74, 1;\n"
    "  shfl.sync.bfly.b32 %f32, %f33, %r74, 31, -1;\n"
    "  add.f32   %f4, %f33, %f32;\n"
    "  shfl.sync.bfly.b32 %r60, %r139, %r62, 31, -1;\n"
    "  or.b32    %r64, %r60, %r139;\n"
    "  shfl.sync.bfly.b32 %r63, %r64, %r65, 31, -1;\n"
    "  or.b32    %r67, %r63, %r64;\n"
    "  shfl.sync.bfly.b32 %r66, %r67, %r68, 31, -1;\n"
    "  or.b32    %r70, %r66, %r67;\n"
    "  shfl.sync.bfly.b32 %r69, %r70, %r71, 31, -1;\n"
    "  or.b32    %r73, %r69, %r70;\n"
    "  shfl.sync.bfly.b32 %r72, %r73, %r74, 31, -1;\n"
    "  or.b32    %r12, %r72, %r73;\n"
    "  setp.ne.s32   %p10, %r3, 0;\n"
    "  @%p10 bra   $L__BB4_19;\n"
    "  setp.ne.s32   %p11, %r12, 0;\n"
    "  mov.u16   %rs7, 32704;\n"
    "  @%p11 bra   $L__BB4_8;\n"
    "  mul.f32   %f34, %f4, %f17;\n"
    "  cvt.rn.bf16.f32 %rs7, %f34;\n"
    "$L__BB4_8:\n"
    "  cvt.u64.u32   %rd38, %r6;\n"
    "  mul.lo.s64   %rd39, %rd4, %rd38;\n"
    "  cvt.u64.u32   %rd40, %r5;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  shl.b64   %rd42, %rd41, 1;\n"
    "  add.s64   %rd43, %rd3, %rd42;\n"
    "  st.global.u16   [%rd43], %rs7;\n"
    "  bra.uni   $L__BB4_19;\n"
    "$L__BB4_9:\n"
    "  shr.u32   %r76, %r29, 4;\n"
    "  shr.u32   %r13, %r30, 3;\n"
    "  mul.lo.s32   %r77, %r13, %r76;\n"
    "  mov.u32 %r75, %ctaid.x;\n"
    "  mul.wide.u32   %rd44, %r75, 8;\n"
    "  cvt.u64.u32   %rd45, %r2;\n"
    "  add.s64   %rd7, %rd44, %rd45;\n"
    "  cvt.u64.u32   %rd8, %r77;\n"
    "  mul.wide.u32   %rd46, %r77, %r28;\n"
    "  setp.ge.u64   %p12, %rd7, %rd46;\n"
    "  @%p12 bra   $L__BB4_19;\n"
    "  and.b64    %rd47, %rd7, -4294967296;\n"
    "  setp.eq.s64   %p13, %rd47, 0;\n"
    "  @%p13 bra   $L__BB4_12;\n"
    "  div.u64   %rd80, %rd7, %rd8;\n"
    "  bra.uni   $L__BB4_13;\n"
    "$L__BB4_12:\n"
    "  cvt.u32.u64   %r78, %rd8;\n"
    "  cvt.u32.u64   %r79, %rd7;\n"
    "  div.u32   %r80, %r79, %r78;\n"
    "  cvt.u64.u32   %rd80, %r80;\n"
    "$L__BB4_13:\n"
    "  and.b64    %rd48, %rd80, 4294967295;\n"
    "  mul.lo.s64   %rd49, %rd48, %rd8;\n"
    "  sub.s64   %rd50, %rd7, %rd49;\n"
    "  cvt.u32.u64   %r82, %rd50;\n"
    "  div.u32   %r83, %r82, %r13;\n"
    "  shl.b32   %r14, %r83, 4;\n"
    "  mul.lo.s32   %r84, %r83, %r13;\n"
    "  sub.s32   %r15, %r82, %r84;\n"
    "  shr.u32   %r16, %r3, 2;\n"
    "  and.b32    %r17, %r32, 3;\n"
    "  cvt.u64.u32   %rd51, %r29;\n"
    "  mul.lo.s64   %rd12, %rd48, %rd51;\n"
    "  cvt.u64.u32   %rd52, %r31;\n"
    "  mul.lo.s64   %rd53, %rd12, %rd52;\n"
    "  shl.b64   %rd54, %rd53, 1;\n"
    "  add.s64   %rd13, %rd2, %rd54;\n"
    "  mul.wide.u32   %rd55, %r31, %r30;\n"
    "  mul.lo.s64   %rd56, %rd55, %rd48;\n"
    "  shl.b64   %rd57, %rd56, 1;\n"
    "  add.s64   %rd14, %rd1, %rd57;\n"
    "  setp.eq.s32   %p14, %r31, 0;\n"
    "  mov.u32   %r142, 0;\n"
    "  mov.f32   %f61, 0f00000000;\n"
    "  mov.f32   %f62, %f61;\n"
    "  mov.f32   %f63, %f61;\n"
    "  mov.f32   %f64, %f61;\n"
    "  @%p14 bra   $L__BB4_16;\n"
    "  shr.u32   %r87, %r31, 1;\n"
    "  add.s32   %r88, %r14, %r16;\n"
    "  mul.wide.u32   %rd15, %r88, %r87;\n"
    "  add.s32   %r89, %r88, 8;\n"
    "  mul.wide.u32   %rd16, %r89, %r87;\n"
    "  shl.b32   %r90, %r15, 3;\n"
    "  or.b32    %r91, %r90, %r16;\n"
    "  mul.wide.u32   %rd17, %r91, %r87;\n"
    "  mov.f32   %f64, 0f00000000;\n"
    "  mov.u32   %r140, 0;\n"
    "  mov.u32   %r142, %r140;\n"
    "  mov.f32   %f63, %f64;\n"
    "  mov.f32   %f62, %f64;\n"
    "  mov.f32   %f61, %f64;\n"
    "$L__BB4_15:\n"
    "  shr.u32   %r98, %r140, 1;\n"
    "  add.s32   %r99, %r98, %r17;\n"
    "  cvt.u64.u32   %rd58, %r99;\n"
    "  add.s64   %rd59, %rd15, %rd58;\n"
    "  shl.b64   %rd60, %rd59, 2;\n"
    "  add.s64   %rd61, %rd13, %rd60;\n"
    "  add.s64   %rd62, %rd16, %rd58;\n"
    "  shl.b64   %rd63, %rd62, 2;\n"
    "  add.s64   %rd64, %rd13, %rd63;\n"
    "  add.s64   %rd65, %rd17, %rd58;\n"
    "  shl.b64   %rd66, %rd65, 2;\n"
    "  add.s64   %rd67, %rd14, %rd66;\n"
    "  ld.global.nc.u32   %r92, [%rd61];\n"
    "  and.b32    %r100, %r92, 32640;\n"
    "  setp.eq.s32   %p15, %r100, 32640;\n"
    "  and.b32    %r101, %r92, 2139095040;\n"
    "  setp.eq.s32   %p16, %r101, 2139095040;\n"
    "  or.pred    %p17, %p15, %p16;\n"
    "  ld.global.nc.u32   %r93, [%rd64];\n"
    "  and.b32    %r102, %r93, 32640;\n"
    "  setp.eq.s32   %p18, %r102, 32640;\n"
    "  and.b32    %r103, %r93, 2139095040;\n"
    "  setp.eq.s32   %p19, %r103, 2139095040;\n"
    "  or.pred    %p20, %p18, %p19;\n"
    "  or.pred    %p21, %p17, %p20;\n"
    "  ld.global.nc.u32   %r94, [%rd61+16];\n"
    "  and.b32    %r104, %r94, 32640;\n"
    "  setp.eq.s32   %p22, %r104, 32640;\n"
    "  and.b32    %r105, %r94, 2139095040;\n"
    "  setp.eq.s32   %p23, %r105, 2139095040;\n"
    "  or.pred    %p24, %p22, %p23;\n"
    "  or.pred    %p25, %p21, %p24;\n"
    "  ld.global.nc.u32   %r95, [%rd64+16];\n"
    "  and.b32    %r106, %r95, 32640;\n"
    "  setp.eq.s32   %p26, %r106, 32640;\n"
    "  and.b32    %r107, %r95, 2139095040;\n"
    "  setp.eq.s32   %p27, %r107, 2139095040;\n"
    "  or.pred    %p28, %p26, %p27;\n"
    "  or.pred    %p29, %p25, %p28;\n"
    "  ld.global.nc.u32   %r96, [%rd67];\n"
    "  and.b32    %r108, %r96, 32640;\n"
    "  setp.eq.s32   %p30, %r108, 32640;\n"
    "  and.b32    %r109, %r96, 2139095040;\n"
    "  setp.eq.s32   %p31, %r109, 2139095040;\n"
    "  or.pred    %p32, %p30, %p31;\n"
    "  or.pred    %p33, %p29, %p32;\n"
    "  ld.global.nc.u32   %r97, [%rd67+16];\n"
    "  and.b32    %r110, %r97, 32640;\n"
    "  setp.eq.s32   %p34, %r110, 32640;\n"
    "  and.b32    %r111, %r97, 2139095040;\n"
    "  setp.eq.s32   %p35, %r111, 2139095040;\n"
    "  or.pred    %p36, %p34, %p35;\n"
    "  or.pred    %p37, %p33, %p36;\n"
    "  selp.u32   %r112, 1, 0, %p37;\n"
    "  or.b32    %r142, %r142, %r112;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f64, %f63, %f62, %f61}, {%r92, %r93, %r94, %r95}, {%r96, %r97}, {%f64, %f63, %f62, %f61};\n"
    "  add.s32   %r140, %r140, 16;\n"
    "  setp.lt.u32   %p38, %r140, %r31;\n"
    "  @%p38 bra   $L__BB4_15;\n"
    "$L__BB4_16:\n"
    "  mov.u32   %r115, 16;\n"
    "  shfl.sync.bfly.b32 %r113, %r142, %r115, 31, -1;\n"
    "  or.b32    %r117, %r113, %r142;\n"
    "  mov.u32   %r118, 8;\n"
    "  shfl.sync.bfly.b32 %r116, %r117, %r118, 31, -1;\n"
    "  or.b32    %r120, %r116, %r117;\n"
    "  mov.u32   %r121, 4;\n"
    "  shfl.sync.bfly.b32 %r119, %r120, %r121, 31, -1;\n"
    "  or.b32    %r123, %r119, %r120;\n"
    "  mov.u32   %r124, 2;\n"
    "  shfl.sync.bfly.b32 %r122, %r123, %r124, 31, -1;\n"
    "  or.b32    %r126, %r122, %r123;\n"
    "  mov.u32   %r127, 1;\n"
    "  shfl.sync.bfly.b32 %r125, %r126, %r127, 31, -1;\n"
    "  or.b32    %r130, %r125, %r126;\n"
    "  cvt.u64.u32   %rd68, %r30;\n"
    "  mul.lo.s64   %rd69, %rd12, %rd68;\n"
    "  shl.b64   %rd70, %rd69, 1;\n"
    "  add.s64   %rd18, %rd3, %rd70;\n"
    "  shl.b32   %r131, %r15, 2;\n"
    "  or.b32    %r23, %r131, %r17;\n"
    "  setp.ne.s32   %p39, %r130, 0;\n"
    "  mov.u32   %r143, 2143322048;\n"
    "  mov.u32   %r144, %r143;\n"
    "  @%p39 bra   $L__BB4_18;\n"
    "  mul.f32   %f52, %f64, %f17;\n"
    "  mul.f32   %f51, %f63, %f17;\n"
    "  cvt.rn.bf16x2.f32 %r143, %f51, %f52;\n"
    "  mul.f32   %f53, %f61, %f17;\n"
    "  mul.f32   %f54, %f62, %f17;\n"
    "  cvt.rn.bf16x2.f32 %r144, %f53, %f54;\n"
    "$L__BB4_18:\n"
    "  add.s32   %r134, %r14, %r16;\n"
    "  shr.u32   %r135, %r30, 1;\n"
    "  mul.wide.u32   %rd71, %r134, %r135;\n"
    "  cvt.u64.u32   %rd72, %r23;\n"
    "  add.s64   %rd73, %rd71, %rd72;\n"
    "  shl.b64   %rd74, %rd73, 2;\n"
    "  add.s64   %rd75, %rd18, %rd74;\n"
    "  st.global.u32   [%rd75], %r143;\n"
    "  add.s32   %r136, %r134, 8;\n"
    "  mul.wide.u32   %rd76, %r136, %r135;\n"
    "  add.s64   %rd77, %rd76, %rd72;\n"
    "  shl.b64   %rd78, %rd77, 2;\n"
    "  add.s64   %rd79, %rd18, %rd78;\n"
    "  st.global.u32   [%rd79], %r144;\n"
    "$L__BB4_19:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_hstu_attn_bf16(\n"
    "  .param .u64 rq_hstu_attn_bf16_param_0,\n"
    "  .param .u64 rq_hstu_attn_bf16_param_1,\n"
    "  .param .u64 rq_hstu_attn_bf16_param_2,\n"
    "  .param .u64 rq_hstu_attn_bf16_param_3,\n"
    "  .param .u32 rq_hstu_attn_bf16_param_4,\n"
    "  .param .u32 rq_hstu_attn_bf16_param_5,\n"
    "  .param .u32 rq_hstu_attn_bf16_param_6,\n"
    "  .param .u32 rq_hstu_attn_bf16_param_7,\n"
    "  .param .f32 rq_hstu_attn_bf16_param_8,\n"
    "  .param .f32 rq_hstu_attn_bf16_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<45>;\n"
    "  .reg .b16   %rs<41>;\n"
    "  .reg .f32   %f<122>;\n"
    "  .reg .b32   %r<158>;\n"
    "  .reg .b64   %rd<62>;\n"
    "  ld.param.u64   %rd13, [rq_hstu_attn_bf16_param_0];\n"
    "  ld.param.u64   %rd14, [rq_hstu_attn_bf16_param_1];\n"
    "  ld.param.u64   %rd15, [rq_hstu_attn_bf16_param_2];\n"
    "  ld.param.u64   %rd16, [rq_hstu_attn_bf16_param_3];\n"
    "  ld.param.u32   %r32, [rq_hstu_attn_bf16_param_4];\n"
    "  ld.param.u32   %r26, [rq_hstu_attn_bf16_param_5];\n"
    "  ld.param.u32   %r27, [rq_hstu_attn_bf16_param_6];\n"
    "  ld.param.u32   %r28, [rq_hstu_attn_bf16_param_7];\n"
    "  ld.param.f32   %f28, [rq_hstu_attn_bf16_param_8];\n"
    "  ld.param.f32   %f29, [rq_hstu_attn_bf16_param_9];\n"
    "  mov.u32 %r29, %tid.x;\n"
    "  shr.u32   %r33, %r29, 5;\n"
    "  and.b32    %r1, %r29, 31;\n"
    "  mov.u32 %r30, %ctaid.x;\n"
    "  shl.b32   %r34, %r30, 3;\n"
    "  add.s32   %r2, %r34, %r33;\n"
    "  mov.u32 %r31, %ctaid.y;\n"
    "  setp.ge.u32   %p1, %r31, %r32;\n"
    "  mul.lo.s32   %r35, %r27, %r26;\n"
    "  setp.ge.u32   %p2, %r2, %r35;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  @%p3 bra   $L__BB5_33;\n"
    "  div.u32   %r4, %r2, %r27;\n"
    "  mul.lo.s32   %r36, %r4, %r27;\n"
    "  sub.s32   %r37, %r2, %r36;\n"
    "  mul.wide.u32   %rd17, %r27, %r26;\n"
    "  cvt.u64.u32   %rd18, %r28;\n"
    "  mul.lo.s64   %rd19, %rd17, %rd18;\n"
    "  mul.wide.u32   %rd20, %r28, %r27;\n"
    "  cvt.u64.u32   %rd21, %r31;\n"
    "  mul.lo.s64   %rd1, %rd19, %rd21;\n"
    "  cvt.u64.u32   %rd22, %r4;\n"
    "  mul.lo.s64   %rd23, %rd20, %rd22;\n"
    "  add.s64   %rd24, %rd23, %rd1;\n"
    "  cvt.u64.u32   %rd2, %r37;\n"
    "  mul.wide.u32   %rd3, %r37, %r28;\n"
    "  add.s64   %rd4, %rd24, %rd3;\n"
    "  setp.eq.s32   %p4, %r28, 0;\n"
    "  @%p4 bra   $L__BB5_33;\n"
    "  setp.ne.s32   %p5, %r28, 128;\n"
    "  @%p5 bra   $L__BB5_17;\n"
    "  cvt.u64.u32   %rd25, %r1;\n"
    "  add.s64   %rd5, %rd4, %rd25;\n"
    "  cvta.to.global.u64   %rd26, %rd13;\n"
    "  shl.b64   %rd27, %rd5, 1;\n"
    "  add.s64   %rd28, %rd26, %rd27;\n"
    "  ld.global.nc.u16   %rs11, [%rd28];\n"
    "  cvt.u32.u16   %r47, %rs11;\n"
    "  shl.b32   %r38, %r47, 16;\n"
    "  mov.b32 %f30, %r38;\n"
    "  ld.global.nc.u16   %rs12, [%rd28+64];\n"
    "  cvt.u32.u16   %r48, %rs12;\n"
    "  shl.b32   %r39, %r48, 16;\n"
    "  mov.b32 %f31, %r39;\n"
    "  ld.global.nc.u16   %rs13, [%rd28+128];\n"
    "  cvt.u32.u16   %r49, %rs13;\n"
    "  shl.b32   %r40, %r49, 16;\n"
    "  mov.b32 %f32, %r40;\n"
    "  ld.global.nc.u16   %rs14, [%rd28+192];\n"
    "  cvt.u32.u16   %r50, %rs14;\n"
    "  shl.b32   %r41, %r50, 16;\n"
    "  mov.b32 %f33, %r41;\n"
    "  mov.b32 %r42, %f30;\n"
    "  and.b32    %r51, %r42, 2139095040;\n"
    "  setp.eq.s32   %p6, %r51, 2139095040;\n"
    "  mov.b32 %r43, %f31;\n"
    "  and.b32    %r52, %r43, 2139095040;\n"
    "  setp.eq.s32   %p7, %r52, 2139095040;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  mov.b32 %r44, %f32;\n"
    "  and.b32    %r53, %r44, 2139095040;\n"
    "  setp.eq.s32   %p9, %r53, 2139095040;\n"
    "  or.pred    %p10, %p8, %p9;\n"
    "  mov.b32 %r45, %f33;\n"
    "  and.b32    %r54, %r45, 2139095040;\n"
    "  setp.eq.s32   %p11, %r54, 2139095040;\n"
    "  or.pred    %p12, %p10, %p11;\n"
    "  selp.u32   %r150, 1, 0, %p12;\n"
    "  add.s64   %rd29, %rd1, %rd25;\n"
    "  shl.b64   %rd30, %rd2, 7;\n"
    "  add.s64   %rd6, %rd29, %rd30;\n"
    "  mov.f32   %f112, 0f00000000;\n"
    "  mov.u32   %r149, 0;\n"
    "  mov.f32   %f113, %f112;\n"
    "  mov.f32   %f114, %f112;\n"
    "  mov.f32   %f115, %f112;\n"
    "$L__BB5_4:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd32, %r149;\n"
    "  mul.lo.s64   %rd33, %rd20, %rd32;\n"
    "  add.s64   %rd7, %rd6, %rd33;\n"
    "  cvta.to.global.u64   %rd34, %rd14;\n"
    "  shl.b64   %rd35, %rd7, 1;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  ld.global.nc.u16   %rs15, [%rd36];\n"
    "  mov.u32   %r66, 2;\n"
    "  cvt.u32.u16   %r68, %rs15;\n"
    "  shl.b32   %r55, %r68, 16;\n"
    "  mov.u32   %r63, 16;\n"
    "  mov.b32 %f42, %r55;\n"
    "  ld.global.nc.u16   %rs16, [%rd36+64];\n"
    "  cvt.u32.u16   %r69, %rs16;\n"
    "  shl.b32   %r56, %r69, 16;\n"
    "  mov.b32 %f43, %r56;\n"
    "  ld.global.nc.u16   %rs17, [%rd36+128];\n"
    "  cvt.u32.u16   %r70, %rs17;\n"
    "  shl.b32   %r57, %r70, 16;\n"
    "  mov.b32 %f44, %r57;\n"
    "  ld.global.nc.u16   %rs18, [%rd36+192];\n"
    "  cvt.u32.u16   %r71, %rs18;\n"
    "  shl.b32   %r58, %r71, 16;\n"
    "  mov.b32 %f45, %r58;\n"
    "  mov.b32 %r59, %f42;\n"
    "  and.b32    %r72, %r59, 2139095040;\n"
    "  setp.eq.s32   %p13, %r72, 2139095040;\n"
    "  mov.b32 %r60, %f43;\n"
    "  and.b32    %r73, %r60, 2139095040;\n"
    "  setp.eq.s32   %p14, %r73, 2139095040;\n"
    "  or.pred    %p15, %p13, %p14;\n"
    "  mov.b32 %r61, %f44;\n"
    "  and.b32    %r74, %r61, 2139095040;\n"
    "  setp.eq.s32   %p16, %r74, 2139095040;\n"
    "  or.pred    %p17, %p15, %p16;\n"
    "  mov.b32 %r62, %f45;\n"
    "  and.b32    %r75, %r62, 2139095040;\n"
    "  setp.eq.s32   %p18, %r75, 2139095040;\n"
    "  or.pred    %p19, %p17, %p18;\n"
    "  mul.f32   %f60, %f31, %f43;\n"
    "  fma.rn.f32   %f61, %f30, %f42, %f60;\n"
    "  fma.rn.f32   %f62, %f32, %f44, %f61;\n"
    "  fma.rn.f32   %f51, %f33, %f45, %f62;\n"
    "  selp.u32   %r76, 1, 0, %p19;\n"
    "  shfl.sync.bfly.b32 %f50, %f51, %r63, 31, -1;\n"
    "  add.f32   %f53, %f51, %f50;\n"
    "  mov.u32   %r64, 8;\n"
    "  shfl.sync.bfly.b32 %f52, %f53, %r64, 31, -1;\n"
    "  add.f32   %f55, %f53, %f52;\n"
    "  mov.u32   %r65, 4;\n"
    "  shfl.sync.bfly.b32 %f54, %f55, %r65, 31, -1;\n"
    "  add.f32   %f57, %f55, %f54;\n"
    "  shfl.sync.bfly.b32 %f56, %f57, %r66, 31, -1;\n"
    "  add.f32   %f59, %f57, %f56;\n"
    "  mov.u32   %r67, 1;\n"
    "  shfl.sync.bfly.b32 %f58, %f59, %r67, 31, -1;\n"
    "  add.f32   %f63, %f59, %f58;\n"
    "  or.b32    %r8, %r150, %r76;\n"
    "  mul.f32   %f9, %f63, %f28;\n"
    "  setp.ltu.f32   %p20, %f9, 0f00000000;\n"
    "  @%p20 bra   $L__BB5_6;\n"
    "  bra.uni   $L__BB5_5;\n"
    "$L__BB5_6:\n"
    "  mul.f32   %f68, %f9, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f67, %f68;\n"
    "  add.f32   %f69, %f67, 0f3F800000;\n"
    "  div.rn.f32   %f116, %f67, %f69;\n"
    "  bra.uni   $L__BB5_7;\n"
    "$L__BB5_5:\n"
    "  mul.f32   %f65, %f9, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f64, %f65;\n"
    "  add.f32   %f66, %f64, 0f3F800000;\n"
    "  rcp.rn.f32   %f116, %f66;\n"
    "$L__BB5_7:\n"
    "  mul.f32   %f78, %f9, %f116;\n"
    "  mul.f32   %f79, %f78, %f29;\n"
    "  cvta.to.global.u64   %rd37, %rd15;\n"
    "  add.s64   %rd39, %rd37, %rd35;\n"
    "  ld.global.nc.u16   %rs19, [%rd39];\n"
    "  cvt.u32.u16   %r85, %rs19;\n"
    "  shl.b32   %r77, %r85, 16;\n"
    "  mov.b32 %f70, %r77;\n"
    "  ld.global.nc.u16   %rs20, [%rd39+64];\n"
    "  cvt.u32.u16   %r86, %rs20;\n"
    "  shl.b32   %r78, %r86, 16;\n"
    "  mov.b32 %f71, %r78;\n"
    "  ld.global.nc.u16   %rs21, [%rd39+128];\n"
    "  cvt.u32.u16   %r87, %rs21;\n"
    "  shl.b32   %r79, %r87, 16;\n"
    "  mov.b32 %f72, %r79;\n"
    "  ld.global.nc.u16   %rs22, [%rd39+192];\n"
    "  cvt.u32.u16   %r88, %rs22;\n"
    "  shl.b32   %r80, %r88, 16;\n"
    "  mov.b32 %f73, %r80;\n"
    "  mov.b32 %r81, %f70;\n"
    "  and.b32    %r89, %r81, 2139095040;\n"
    "  setp.eq.s32   %p21, %r89, 2139095040;\n"
    "  mov.b32 %r82, %f71;\n"
    "  and.b32    %r90, %r82, 2139095040;\n"
    "  setp.eq.s32   %p22, %r90, 2139095040;\n"
    "  or.pred    %p23, %p21, %p22;\n"
    "  mov.b32 %r83, %f72;\n"
    "  and.b32    %r91, %r83, 2139095040;\n"
    "  setp.eq.s32   %p24, %r91, 2139095040;\n"
    "  or.pred    %p25, %p23, %p24;\n"
    "  mov.b32 %r84, %f73;\n"
    "  and.b32    %r92, %r84, 2139095040;\n"
    "  setp.eq.s32   %p26, %r92, 2139095040;\n"
    "  or.pred    %p27, %p25, %p26;\n"
    "  selp.u32   %r93, 1, 0, %p27;\n"
    "  or.b32    %r150, %r8, %r93;\n"
    "  fma.rn.f32   %f115, %f79, %f70, %f115;\n"
    "  fma.rn.f32   %f114, %f79, %f71, %f114;\n"
    "  fma.rn.f32   %f113, %f79, %f72, %f113;\n"
    "  fma.rn.f32   %f112, %f79, %f73, %f112;\n"
    "  add.s32   %r149, %r149, 1;\n"
    "  setp.le.u32   %p28, %r149, %r4;\n"
    "  @%p28 bra   $L__BB5_4;\n"
    "  mov.u32   %r96, 16;\n"
    "  shfl.sync.bfly.b32 %r94, %r150, %r96, 31, -1;\n"
    "  or.b32    %r98, %r94, %r150;\n"
    "  mov.u32   %r99, 8;\n"
    "  shfl.sync.bfly.b32 %r97, %r98, %r99, 31, -1;\n"
    "  or.b32    %r101, %r97, %r98;\n"
    "  mov.u32   %r102, 4;\n"
    "  shfl.sync.bfly.b32 %r100, %r101, %r102, 31, -1;\n"
    "  or.b32    %r104, %r100, %r101;\n"
    "  mov.u32   %r105, 2;\n"
    "  shfl.sync.bfly.b32 %r103, %r104, %r105, 31, -1;\n"
    "  or.b32    %r107, %r103, %r104;\n"
    "  mov.u32   %r108, 1;\n"
    "  shfl.sync.bfly.b32 %r106, %r107, %r108, 31, -1;\n"
    "  or.b32    %r11, %r106, %r107;\n"
    "  setp.ne.s32   %p29, %r11, 0;\n"
    "  mov.u16   %rs37, 32704;\n"
    "  mov.u16   %rs36, %rs37;\n"
    "  @%p29 bra   $L__BB5_10;\n"
    "  cvt.rn.bf16.f32 %rs36, %f115;\n"
    "$L__BB5_10:\n"
    "  cvta.to.global.u64   %rd40, %rd16;\n"
    "  add.s64   %rd8, %rd40, %rd27;\n"
    "  st.global.u16   [%rd8], %rs36;\n"
    "  @%p29 bra   $L__BB5_12;\n"
    "  cvt.rn.bf16.f32 %rs37, %f114;\n"
    "$L__BB5_12:\n"
    "  st.global.u16   [%rd8+64], %rs37;\n"
    "  mov.u16   %rs39, 32704;\n"
    "  mov.u16   %rs38, %rs39;\n"
    "  @%p29 bra   $L__BB5_14;\n"
    "  cvt.rn.bf16.f32 %rs38, %f113;\n"
    "$L__BB5_14:\n"
    "  st.global.u16   [%rd8+128], %rs38;\n"
    "  @%p29 bra   $L__BB5_16;\n"
    "  cvt.rn.bf16.f32 %rs39, %f112;\n"
    "$L__BB5_16:\n"
    "  st.global.u16   [%rd8+192], %rs39;\n"
    "  bra.uni   $L__BB5_33;\n"
    "$L__BB5_17:\n"
    "  add.s64   %rd9, %rd3, %rd1;\n"
    "  mov.u32   %r109, 0;\n"
    "  mov.u32   %r151, %r109;\n"
    "$L__BB5_18:\n"
    "  add.s32   %r13, %r151, %r1;\n"
    "  mov.f32   %f84, 0f00000000;\n"
    "  mov.u32   %r152, %r109;\n"
    "  mov.u32   %r156, %r109;\n"
    "  mov.f32   %f121, %f84;\n"
    "$L__BB5_19:\n"
    "  cvt.u64.u32   %rd43, %r152;\n"
    "  mul.lo.s64   %rd44, %rd20, %rd43;\n"
    "  add.s64   %rd10, %rd9, %rd44;\n"
    "  setp.ge.u32   %p33, %r1, %r28;\n"
    "  mov.f32   %f119, %f84;\n"
    "  @%p33 bra   $L__BB5_22;\n"
    "  cvta.to.global.u64   %rd11, %rd14;\n"
    "  cvta.to.global.u64   %rd12, %rd13;\n"
    "  mov.f32   %f119, 0f00000000;\n"
    "  mov.u32   %r154, %r1;\n"
    "$L__BB5_21:\n"
    "  cvt.u64.u32   %rd45, %r154;\n"
    "  add.s64   %rd46, %rd4, %rd45;\n"
    "  shl.b64   %rd47, %rd46, 1;\n"
    "  add.s64   %rd48, %rd12, %rd47;\n"
    "  ld.global.nc.u16   %rs31, [%rd48];\n"
    "  cvt.u32.u16   %r116, %rs31;\n"
    "  shl.b32   %r112, %r116, 16;\n"
    "  mov.b32 %f87, %r112;\n"
    "  add.s64   %rd49, %rd10, %rd45;\n"
    "  shl.b64   %rd50, %rd49, 1;\n"
    "  add.s64   %rd51, %rd11, %rd50;\n"
    "  ld.global.nc.u16   %rs32, [%rd51];\n"
    "  cvt.u32.u16   %r117, %rs32;\n"
    "  shl.b32   %r113, %r117, 16;\n"
    "  mov.b32 %f88, %r113;\n"
    "  mov.b32 %r114, %f87;\n"
    "  and.b32    %r118, %r114, 2139095040;\n"
    "  setp.eq.s32   %p34, %r118, 2139095040;\n"
    "  mov.b32 %r115, %f88;\n"
    "  and.b32    %r119, %r115, 2139095040;\n"
    "  setp.eq.s32   %p35, %r119, 2139095040;\n"
    "  or.pred    %p36, %p34, %p35;\n"
    "  selp.u32   %r120, 1, 0, %p36;\n"
    "  or.b32    %r156, %r156, %r120;\n"
    "  fma.rn.f32   %f119, %f87, %f88, %f119;\n"
    "  add.s32   %r154, %r154, 32;\n"
    "  setp.lt.u32   %p37, %r154, %r28;\n"
    "  @%p37 bra   $L__BB5_21;\n"
    "$L__BB5_22:\n"
    "  mov.u32   %r121, 16;\n"
    "  shfl.sync.bfly.b32 %f91, %f119, %r121, 31, -1;\n"
    "  add.f32   %f94, %f119, %f91;\n"
    "  mov.u32   %r122, 8;\n"
    "  shfl.sync.bfly.b32 %f93, %f94, %r122, 31, -1;\n"
    "  add.f32   %f96, %f94, %f93;\n"
    "  mov.u32   %r123, 4;\n"
    "  shfl.sync.bfly.b32 %f95, %f96, %r123, 31, -1;\n"
    "  add.f32   %f98, %f96, %f95;\n"
    "  mov.u32   %r124, 2;\n"
    "  shfl.sync.bfly.b32 %f97, %f98, %r124, 31, -1;\n"
    "  add.f32   %f100, %f98, %f97;\n"
    "  mov.u32   %r125, 1;\n"
    "  shfl.sync.bfly.b32 %f99, %f100, %r125, 31, -1;\n"
    "  add.f32   %f101, %f100, %f99;\n"
    "  mul.f32   %f21, %f101, %f28;\n"
    "  setp.ltu.f32   %p38, %f21, 0f00000000;\n"
    "  @%p38 bra   $L__BB5_24;\n"
    "  bra.uni   $L__BB5_23;\n"
    "$L__BB5_24:\n"
    "  mul.f32   %f106, %f21, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f105, %f106;\n"
    "  add.f32   %f107, %f105, 0f3F800000;\n"
    "  div.rn.f32   %f120, %f105, %f107;\n"
    "  bra.uni   $L__BB5_25;\n"
    "$L__BB5_23:\n"
    "  mul.f32   %f103, %f21, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f102, %f103;\n"
    "  add.f32   %f104, %f102, 0f3F800000;\n"
    "  rcp.rn.f32   %f120, %f104;\n"
    "$L__BB5_25:\n"
    "  setp.ge.u32   %p39, %r13, %r28;\n"
    "  mul.f32   %f25, %f21, %f120;\n"
    "  @%p39 bra   $L__BB5_27;\n"
    "  cvt.u64.u32   %rd52, %r13;\n"
    "  add.s64   %rd53, %rd10, %rd52;\n"
    "  cvta.to.global.u64   %rd54, %rd15;\n"
    "  shl.b64   %rd55, %rd53, 1;\n"
    "  add.s64   %rd56, %rd54, %rd55;\n"
    "  ld.global.nc.u16   %rs33, [%rd56];\n"
    "  cvt.u32.u16   %r130, %rs33;\n"
    "  shl.b32   %r127, %r130, 16;\n"
    "  mov.b32 %f108, %r127;\n"
    "  mov.b32 %r128, %f108;\n"
    "  and.b32    %r131, %r128, 2139095040;\n"
    "  setp.eq.s32   %p40, %r131, 2139095040;\n"
    "  selp.u32   %r132, 1, 0, %p40;\n"
    "  or.b32    %r156, %r156, %r132;\n"
    "  mul.f32   %f110, %f25, %f29;\n"
    "  fma.rn.f32   %f121, %f110, %f108, %f121;\n"
    "$L__BB5_27:\n"
    "  add.s32   %r152, %r152, 1;\n"
    "  setp.le.u32   %p41, %r152, %r4;\n"
    "  @%p41 bra   $L__BB5_19;\n"
    "  mov.u32   %r135, 16;\n"
    "  shfl.sync.bfly.b32 %r133, %r156, %r135, 31, -1;\n"
    "  or.b32    %r137, %r133, %r156;\n"
    "  mov.u32   %r138, 8;\n"
    "  shfl.sync.bfly.b32 %r136, %r137, %r138, 31, -1;\n"
    "  or.b32    %r140, %r136, %r137;\n"
    "  mov.u32   %r141, 4;\n"
    "  shfl.sync.bfly.b32 %r139, %r140, %r141, 31, -1;\n"
    "  or.b32    %r143, %r139, %r140;\n"
    "  mov.u32   %r144, 2;\n"
    "  shfl.sync.bfly.b32 %r142, %r143, %r144, 31, -1;\n"
    "  or.b32    %r146, %r142, %r143;\n"
    "  mov.u32   %r147, 1;\n"
    "  shfl.sync.bfly.b32 %r145, %r146, %r147, 31, -1;\n"
    "  or.b32    %r24, %r145, %r146;\n"
    "  @%p39 bra   $L__BB5_32;\n"
    "  setp.ne.s32   %p43, %r24, 0;\n"
    "  mov.u16   %rs40, 32704;\n"
    "  @%p43 bra   $L__BB5_31;\n"
    "  cvt.rn.bf16.f32 %rs40, %f121;\n"
    "$L__BB5_31:\n"
    "  cvt.u64.u32   %rd57, %r13;\n"
    "  add.s64   %rd58, %rd4, %rd57;\n"
    "  cvta.to.global.u64   %rd59, %rd16;\n"
    "  shl.b64   %rd60, %rd58, 1;\n"
    "  add.s64   %rd61, %rd59, %rd60;\n"
    "  st.global.u16   [%rd61], %rs40;\n"
    "$L__BB5_32:\n"
    "  add.s32   %r151, %r151, 32;\n"
    "  setp.lt.u32   %p44, %r151, %r28;\n"
    "  @%p44 bra   $L__BB5_18;\n"
    "$L__BB5_33:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_act_bwd_bf16(\n"
    "  .param .u64 rq_act_bwd_bf16_param_0,\n"
    "  .param .u64 rq_act_bwd_bf16_param_1,\n"
    "  .param .u64 rq_act_bwd_bf16_param_2,\n"
    "  .param .u64 rq_act_bwd_bf16_param_3,\n"
    "  .param .u32 rq_act_bwd_bf16_param_4,\n"
    "  .param .u32 rq_act_bwd_bf16_param_5,\n"
    "  .param .u32 rq_act_bwd_bf16_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<18>;\n"
    "  .reg .b16   %rs<22>;\n"
    "  .reg .f32   %f<65>;\n"
    "  .reg .b32   %r<62>;\n"
    "  .reg .b64   %rd<86>;\n"
    "  ld.param.u64   %rd37, [rq_act_bwd_bf16_param_0];\n"
    "  ld.param.u64   %rd38, [rq_act_bwd_bf16_param_1];\n"
    "  ld.param.u64   %rd39, [rq_act_bwd_bf16_param_2];\n"
    "  ld.param.u64   %rd36, [rq_act_bwd_bf16_param_3];\n"
    "  ld.param.u32   %r15, [rq_act_bwd_bf16_param_4];\n"
    "  ld.param.u32   %r16, [rq_act_bwd_bf16_param_5];\n"
    "  ld.param.u32   %r17, [rq_act_bwd_bf16_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd39;\n"
    "  cvta.to.global.u64   %rd2, %rd37;\n"
    "  cvta.to.global.u64   %rd3, %rd38;\n"
    "  mov.u32 %r18, %ctaid.x;\n"
    "  shl.b32   %r20, %r18, 8;\n"
    "  mov.u32 %r19, %tid.x;\n"
    "  add.s32   %r1, %r20, %r19;\n"
    "  setp.ge.u32   %p1, %r1, %r16;\n"
    "  @%p1 bra   $L__BB6_19;\n"
    "  setp.eq.s32   %p2, %r15, 0;\n"
    "  mov.f32   %f64, 0f00000000;\n"
    "  @%p2 bra   $L__BB6_17;\n"
    "  cvt.u64.u32   %rd4, %r16;\n"
    "  cvt.u64.u32   %rd5, %r1;\n"
    "  setp.eq.s32   %p3, %r17, 1;\n"
    "  @%p3 bra   $L__BB6_9;\n"
    "  setp.ne.s32   %p4, %r17, 2;\n"
    "  @%p4 bra   $L__BB6_15;\n"
    "  shl.b64   %rd40, %rd5, 1;\n"
    "  add.s64   %rd79, %rd1, %rd40;\n"
    "  shl.b64   %rd7, %rd4, 1;\n"
    "  add.s64   %rd78, %rd2, %rd40;\n"
    "  add.s64   %rd77, %rd3, %rd40;\n"
    "  mov.f32   %f64, 0f00000000;\n"
    "  mov.u32   %r56, 0;\n"
    "$L__BB6_5:\n"
    "  ld.global.nc.u16   %rs1, [%rd77];\n"
    "  cvt.u32.u16   %r24, %rs1;\n"
    "  shl.b32   %r22, %r24, 16;\n"
    "  mov.b32 %f19, %r22;\n"
    "  ld.global.nc.u16   %rs2, [%rd78];\n"
    "  cvt.u32.u16   %r25, %rs2;\n"
    "  shl.b32   %r23, %r25, 16;\n"
    "  mov.b32 %f20, %r23;\n"
    "  setp.ltu.f32   %p5, %f20, 0f00000000;\n"
    "  @%p5 bra   $L__BB6_7;\n"
    "  bra.uni   $L__BB6_6;\n"
    "$L__BB6_7:\n"
    "  mul.f32   %f25, %f20, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f24, %f25;\n"
    "  add.f32   %f26, %f24, 0f3F800000;\n"
    "  div.rn.f32   %f58, %f24, %f26;\n"
    "  bra.uni   $L__BB6_8;\n"
    "$L__BB6_6:\n"
    "  mul.f32   %f22, %f20, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f21, %f22;\n"
    "  add.f32   %f23, %f21, 0f3F800000;\n"
    "  rcp.rn.f32   %f58, %f23;\n"
    "$L__BB6_8:\n"
    "  mov.f32   %f28, 0f3F800000;\n"
    "  sub.f32   %f29, %f28, %f58;\n"
    "  fma.rn.f32   %f30, %f20, %f29, 0f3F800000;\n"
    "  mul.f32   %f31, %f58, %f30;\n"
    "  mul.f32   %f27, %f19, %f31;\n"
    "  cvt.rn.bf16.f32 %rs3, %f27;\n"
    "  st.global.u16   [%rd79], %rs3;\n"
    "  add.f32   %f64, %f64, %f27;\n"
    "  add.s64   %rd79, %rd79, %rd7;\n"
    "  add.s64   %rd78, %rd78, %rd7;\n"
    "  add.s64   %rd77, %rd77, %rd7;\n"
    "  add.s32   %r56, %r56, 1;\n"
    "  setp.lt.u32   %p6, %r56, %r15;\n"
    "  @%p6 bra   $L__BB6_5;\n"
    "  bra.uni   $L__BB6_17;\n"
    "$L__BB6_9:\n"
    "  add.s32   %r27, %r15, -1;\n"
    "  and.b32    %r60, %r15, 3;\n"
    "  setp.lt.u32   %p7, %r27, 3;\n"
    "  mov.f32   %f64, 0f00000000;\n"
    "  mov.u32   %r59, 0;\n"
    "  @%p7 bra   $L__BB6_12;\n"
    "  sub.s32   %r58, %r15, %r60;\n"
    "  mov.f32   %f64, 0f00000000;\n"
    "  mov.u32   %r59, 0;\n"
    "$L__BB6_11:\n"
    "  cvt.u64.u32   %rd41, %r59;\n"
    "  mul.lo.s64   %rd42, %rd41, %rd4;\n"
    "  add.s64   %rd43, %rd42, %rd5;\n"
    "  shl.b64   %rd44, %rd43, 1;\n"
    "  add.s64   %rd45, %rd3, %rd44;\n"
    "  ld.global.nc.u16   %rs8, [%rd45];\n"
    "  cvt.u32.u16   %r37, %rs8;\n"
    "  shl.b32   %r29, %r37, 16;\n"
    "  mov.b32 %f35, %r29;\n"
    "  add.s64   %rd46, %rd2, %rd44;\n"
    "  ld.global.nc.u16   %rs9, [%rd46];\n"
    "  cvt.u32.u16   %r38, %rs9;\n"
    "  shl.b32   %r30, %r38, 16;\n"
    "  mov.b32 %f36, %r30;\n"
    "  setp.gt.f32   %p8, %f36, 0f00000000;\n"
    "  selp.f32   %f37, %f35, 0f00000000, %p8;\n"
    "  cvt.rn.bf16.f32 %rs4, %f37;\n"
    "  add.s64   %rd47, %rd1, %rd44;\n"
    "  st.global.u16   [%rd47], %rs4;\n"
    "  add.f32   %f47, %f64, %f37;\n"
    "  add.s32   %r39, %r59, 1;\n"
    "  cvt.u64.u32   %rd48, %r39;\n"
    "  mul.lo.s64   %rd49, %rd48, %rd4;\n"
    "  add.s64   %rd50, %rd49, %rd5;\n"
    "  shl.b64   %rd51, %rd50, 1;\n"
    "  add.s64   %rd52, %rd3, %rd51;\n"
    "  ld.global.nc.u16   %rs10, [%rd52];\n"
    "  cvt.u32.u16   %r40, %rs10;\n"
    "  shl.b32   %r31, %r40, 16;\n"
    "  mov.b32 %f38, %r31;\n"
    "  add.s64   %rd53, %rd2, %rd51;\n"
    "  ld.global.nc.u16   %rs11, [%rd53];\n"
    "  cvt.u32.u16   %r41, %rs11;\n"
    "  shl.b32   %r32, %r41, 16;\n"
    "  mov.b32 %f39, %r32;\n"
    "  setp.gt.f32   %p9, %f39, 0f00000000;\n"
    "  selp.f32   %f40, %f38, 0f00000000, %p9;\n"
    "  cvt.rn.bf16.f32 %rs5, %f40;\n"
    "  add.s64   %rd54, %rd1, %rd51;\n"
    "  st.global.u16   [%rd54], %rs5;\n"
    "  add.f32   %f48, %f47, %f40;\n"
    "  add.s32   %r42, %r59, 2;\n"
    "  cvt.u64.u32   %rd55, %r42;\n"
    "  mul.lo.s64   %rd56, %rd55, %rd4;\n"
    "  add.s64   %rd57, %rd56, %rd5;\n"
    "  shl.b64   %rd58, %rd57, 1;\n"
    "  add.s64   %rd59, %rd3, %rd58;\n"
    "  ld.global.nc.u16   %rs12, [%rd59];\n"
    "  cvt.u32.u16   %r43, %rs12;\n"
    "  shl.b32   %r33, %r43, 16;\n"
    "  mov.b32 %f41, %r33;\n"
    "  add.s64   %rd60, %rd2, %rd58;\n"
    "  ld.global.nc.u16   %rs13, [%rd60];\n"
    "  cvt.u32.u16   %r44, %rs13;\n"
    "  shl.b32   %r34, %r44, 16;\n"
    "  mov.b32 %f42, %r34;\n"
    "  setp.gt.f32   %p10, %f42, 0f00000000;\n"
    "  selp.f32   %f43, %f41, 0f00000000, %p10;\n"
    "  cvt.rn.bf16.f32 %rs6, %f43;\n"
    "  add.s64   %rd61, %rd1, %rd58;\n"
    "  st.global.u16   [%rd61], %rs6;\n"
    "  add.f32   %f49, %f48, %f43;\n"
    "  add.s32   %r45, %r59, 3;\n"
    "  cvt.u64.u32   %rd62, %r45;\n"
    "  mul.lo.s64   %rd63, %rd62, %rd4;\n"
    "  add.s64   %rd64, %rd63, %rd5;\n"
    "  shl.b64   %rd65, %rd64, 1;\n"
    "  add.s64   %rd66, %rd3, %rd65;\n"
    "  ld.global.nc.u16   %rs14, [%rd66];\n"
    "  cvt.u32.u16   %r46, %rs14;\n"
    "  shl.b32   %r35, %r46, 16;\n"
    "  mov.b32 %f44, %r35;\n"
    "  add.s64   %rd67, %rd2, %rd65;\n"
    "  ld.global.nc.u16   %rs15, [%rd67];\n"
    "  cvt.u32.u16   %r47, %rs15;\n"
    "  shl.b32   %r36, %r47, 16;\n"
    "  mov.b32 %f45, %r36;\n"
    "  setp.gt.f32   %p11, %f45, 0f00000000;\n"
    "  selp.f32   %f46, %f44, 0f00000000, %p11;\n"
    "  cvt.rn.bf16.f32 %rs7, %f46;\n"
    "  add.s64   %rd68, %rd1, %rd65;\n"
    "  st.global.u16   [%rd68], %rs7;\n"
    "  add.f32   %f64, %f49, %f46;\n"
    "  add.s32   %r59, %r59, 4;\n"
    "  add.s32   %r58, %r58, -4;\n"
    "  setp.ne.s32   %p12, %r58, 0;\n"
    "  @%p12 bra   $L__BB6_11;\n"
    "$L__BB6_12:\n"
    "  setp.eq.s32   %p13, %r60, 0;\n"
    "  @%p13 bra   $L__BB6_17;\n"
    "  cvt.u64.u32   %rd69, %r59;\n"
    "  mul.lo.s64   %rd70, %rd69, %rd4;\n"
    "  add.s64   %rd71, %rd70, %rd5;\n"
    "  shl.b64   %rd72, %rd71, 1;\n"
    "  add.s64   %rd82, %rd1, %rd72;\n"
    "  shl.b64   %rd17, %rd4, 1;\n"
    "  add.s64   %rd81, %rd2, %rd72;\n"
    "  add.s64   %rd80, %rd3, %rd72;\n"
    "$L__BB6_14:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.nc.u16   %rs17, [%rd80];\n"
    "  cvt.u32.u16   %r50, %rs17;\n"
    "  shl.b32   %r48, %r50, 16;\n"
    "  mov.b32 %f50, %r48;\n"
    "  ld.global.nc.u16   %rs18, [%rd81];\n"
    "  cvt.u32.u16   %r51, %rs18;\n"
    "  shl.b32   %r49, %r51, 16;\n"
    "  mov.b32 %f51, %r49;\n"
    "  setp.gt.f32   %p14, %f51, 0f00000000;\n"
    "  selp.f32   %f52, %f50, 0f00000000, %p14;\n"
    "  cvt.rn.bf16.f32 %rs16, %f52;\n"
    "  st.global.u16   [%rd82], %rs16;\n"
    "  add.f32   %f64, %f64, %f52;\n"
    "  add.s64   %rd82, %rd82, %rd17;\n"
    "  add.s64   %rd81, %rd81, %rd17;\n"
    "  add.s64   %rd80, %rd80, %rd17;\n"
    "  add.s32   %r60, %r60, -1;\n"
    "  setp.eq.s32   %p15, %r60, 0;\n"
    "  @%p15 bra   $L__BB6_17;\n"
    "  bra.uni   $L__BB6_14;\n"
    "$L__BB6_15:\n"
    "  shl.b64   %rd73, %rd5, 1;\n"
    "  add.s64   %rd85, %rd1, %rd73;\n"
    "  shl.b64   %rd27, %rd4, 1;\n"
    "  add.s64   %rd84, %rd2, %rd73;\n"
    "  add.s64   %rd83, %rd3, %rd73;\n"
    "  mov.f32   %f64, 0f00000000;\n"
    "  mov.u32   %r61, 0;\n"
    "$L__BB6_16:\n"
    "  ld.global.nc.u16   %rs20, [%rd83];\n"
    "  cvt.u32.u16   %r55, %rs20;\n"
    "  shl.b32   %r53, %r55, 16;\n"
    "  mov.b32 %f54, %r53;\n"
    "  ld.global.nc.u16   %rs21, [%rd84];\n"
    "  cvt.rn.bf16.f32 %rs19, %f54;\n"
    "  st.global.u16   [%rd85], %rs19;\n"
    "  add.f32   %f64, %f64, %f54;\n"
    "  add.s64   %rd85, %rd85, %rd27;\n"
    "  add.s64   %rd84, %rd84, %rd27;\n"
    "  add.s64   %rd83, %rd83, %rd27;\n"
    "  add.s32   %r61, %r61, 1;\n"
    "  setp.lt.u32   %p16, %r61, %r15;\n"
    "  @%p16 bra   $L__BB6_16;\n"
    "$L__BB6_17:\n"
    "  setp.eq.s64   %p17, %rd36, 0;\n"
    "  @%p17 bra   $L__BB6_19;\n"
    "  cvta.to.global.u64   %rd74, %rd36;\n"
    "  mul.wide.u32   %rd75, %r1, 4;\n"
    "  add.s64   %rd76, %rd74, %rd75;\n"
    "  st.global.f32   [%rd76], %f64;\n"
    "$L__BB6_19:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_bce_kl_grad(\n"
    "  .param .u64 rq_bce_kl_grad_param_0,\n"
    "  .param .u64 rq_bce_kl_grad_param_1,\n"
    "  .param .u64 rq_bce_kl_grad_param_2,\n"
    "  .param .u64 rq_bce_kl_grad_param_3,\n"
    "  .param .u64 rq_bce_kl_grad_param_4,\n"
    "  .param .u32 rq_bce_kl_grad_param_5,\n"
    "  .param .f32 rq_bce_kl_grad_param_6,\n"
    "  .param .u32 rq_bce_kl_grad_param_7\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<14>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<78>;\n"
    "  .reg .b32   %r<27>;\n"
    "  .reg .b64   %rd<22>;\n"
    "  .shared .align 4 .b8 _ZZ14rq_bce_kl_gradE2sm[32];\n"
    "  ld.param.u64   %rd2, [rq_bce_kl_grad_param_0];\n"
    "  ld.param.u64   %rd3, [rq_bce_kl_grad_param_1];\n"
    "  ld.param.u64   %rd4, [rq_bce_kl_grad_param_2];\n"
    "  ld.param.u64   %rd5, [rq_bce_kl_grad_param_3];\n"
    "  ld.param.u64   %rd6, [rq_bce_kl_grad_param_4];\n"
    "  ld.param.u32   %r6, [rq_bce_kl_grad_param_5];\n"
    "  ld.param.f32   %f21, [rq_bce_kl_grad_param_6];\n"
    "  ld.param.u32   %r3, [rq_bce_kl_grad_param_7];\n"
    "  mov.u32 %r4, %tid.x;\n"
    "  mov.u32 %r5, %ctaid.x;\n"
    "  shl.b32   %r7, %r5, 8;\n"
    "  add.s32   %r2, %r7, %r4;\n"
    "  cvt.rn.f32.u32   %f23, %r6;\n"
    "  rcp.rn.f32   %f1, %f23;\n"
    "  setp.ge.u32   %p1, %r2, %r6;\n"
    "  mov.f32   %f76, 0f00000000;\n"
    "  @%p1 bra   $L__BB7_13;\n"
    "  cvta.to.global.u64   %rd7, %rd2;\n"
    "  cvt.u64.u32   %rd1, %r2;\n"
    "  mul.wide.u32   %rd8, %r2, 4;\n"
    "  add.s64   %rd9, %rd7, %rd8;\n"
    "  cvta.to.global.u64   %rd10, %rd3;\n"
    "  add.s64   %rd11, %rd10, %rd8;\n"
    "  ld.global.nc.f32   %f2, [%rd11];\n"
    "  ld.global.nc.f32   %f3, [%rd9];\n"
    "  setp.ltu.f32   %p2, %f3, 0f00000000;\n"
    "  @%p2 bra   $L__BB7_3;\n"
    "  bra.uni   $L__BB7_2;\n"
    "$L__BB7_3:\n"
    "  mul.f32   %f28, %f3, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f27, %f28;\n"
    "  add.f32   %f29, %f27, 0f3F800000;\n"
    "  div.rn.f32   %f73, %f27, %f29;\n"
    "  bra.uni   $L__BB7_4;\n"
    "$L__BB7_2:\n"
    "  mul.f32   %f25, %f3, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f24, %f25;\n"
    "  add.f32   %f26, %f24, 0f3F800000;\n"
    "  rcp.rn.f32   %f73, %f26;\n"
    "$L__BB7_4:\n"
    "  sub.f32   %f30, %f73, %f2;\n"
    "  mov.f32   %f31, 0f3F800000;\n"
    "  sub.f32   %f32, %f31, %f21;\n"
    "  mul.f32   %f75, %f32, %f30;\n"
    "  setp.leu.f32   %p3, %f21, 0f00000000;\n"
    "  setp.eq.s64   %p4, %rd4, 0;\n"
    "  or.pred    %p5, %p4, %p3;\n"
    "  @%p5 bra   $L__BB7_9;\n"
    "  cvta.to.global.u64   %rd12, %rd4;\n"
    "  shl.b64   %rd13, %rd1, 2;\n"
    "  add.s64   %rd14, %rd12, %rd13;\n"
    "  ld.global.nc.f32   %f8, [%rd14];\n"
    "  setp.ltu.f32   %p6, %f8, 0f00000000;\n"
    "  @%p6 bra   $L__BB7_7;\n"
    "  bra.uni   $L__BB7_6;\n"
    "$L__BB7_7:\n"
    "  mul.f32   %f37, %f8, 0f3FB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f36, %f37;\n"
    "  add.f32   %f38, %f36, 0f3F800000;\n"
    "  div.rn.f32   %f74, %f36, %f38;\n"
    "  bra.uni   $L__BB7_8;\n"
    "$L__BB7_6:\n"
    "  mul.f32   %f34, %f8, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f33, %f34;\n"
    "  add.f32   %f35, %f33, 0f3F800000;\n"
    "  rcp.rn.f32   %f74, %f35;\n"
    "$L__BB7_8:\n"
    "  sub.f32   %f39, %f73, %f74;\n"
    "  fma.rn.f32   %f75, %f39, %f21, %f75;\n"
    "$L__BB7_9:\n"
    "  mul.f32   %f14, %f1, %f75;\n"
    "  setp.eq.s32   %p7, %r3, 0;\n"
    "  @%p7 bra   $L__BB7_11;\n"
    "  cvt.rn.bf16.f32 %rs1, %f14;\n"
    "  cvta.to.global.u64   %rd15, %rd5;\n"
    "  shl.b64   %rd16, %rd1, 1;\n"
    "  add.s64   %rd17, %rd15, %rd16;\n"
    "  st.global.u16   [%rd17], %rs1;\n"
    "  bra.uni   $L__BB7_12;\n"
    "$L__BB7_11:\n"
    "  cvta.to.global.u64   %rd18, %rd5;\n"
    "  shl.b64   %rd19, %rd1, 2;\n"
    "  add.s64   %rd20, %rd18, %rd19;\n"
    "  st.global.f32   [%rd20], %f14;\n"
    "$L__BB7_12:\n"
    "  abs.f32 %f41, %f3;\n"
    "  mul.f32   %f44, %f41, 0fBFB8AA3B;\n"
    "  ex2.approx.ftz.f32 %f43, %f44;\n"
    "  add.f32   %f46, %f43, 0f3F800000;\n"
    "  lg2.approx.ftz.f32 %f45, %f46;\n"
    "  max.f32   %f47, %f3, 0f00000000;\n"
    "  mul.f32   %f48, %f3, %f2;\n"
    "  sub.f32   %f49, %f47, %f48;\n"
    "  fma.rn.f32   %f50, %f45, 0f3F317218, %f49;\n"
    "  mul.f32   %f76, %f1, %f50;\n"
    "$L__BB7_13:\n"
    "  mov.u32   %r8, 16;\n"
    "  shfl.sync.bfly.b32 %f51, %f76, %r8, 31, -1;\n"
    "  add.f32   %f54, %f76, %f51;\n"
    "  mov.u32   %r9, 8;\n"
    "  shfl.sync.bfly.b32 %f53, %f54, %r9, 31, -1;\n"
    "  add.f32   %f56, %f54, %f53;\n"
    "  mov.u32   %r10, 4;\n"
    "  shfl.sync.bfly.b32 %f55, %f56, %r10, 31, -1;\n"
    "  add.f32   %f58, %f56, %f55;\n"
    "  mov.u32   %r11, 2;\n"
    "  shfl.sync.bfly.b32 %f57, %f58, %r11, 31, -1;\n"
    "  add.f32   %f60, %f58, %f57;\n"
    "  mov.u32   %r12, 1;\n"
    "  shfl.sync.bfly.b32 %f59, %f60, %r12, 31, -1;\n"
    "  add.f32   %f17, %f60, %f59;\n"
    "  and.b32    %r13, %r4, 31;\n"
    "  setp.ne.s32   %p8, %r13, 0;\n"
    "  @%p8 bra   $L__BB7_15;\n"
    "  shr.u32   %r14, %r4, 3;\n"
    "  and.b32    %r15, %r14, 536870908;\n"
    "  mov.u32   %r16, _ZZ14rq_bce_kl_gradE2sm;\n"
    "  add.s32   %r17, %r16, %r15;\n"
    "  st.shared.f32   [%r17], %f17;\n"
    "$L__BB7_15:\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p9, %r4, 7;\n"
    "  mov.f32   %f77, 0f00000000;\n"
    "  @%p9 bra   $L__BB7_17;\n"
    "  shl.b32   %r18, %r4, 2;\n"
    "  mov.u32   %r19, _ZZ14rq_bce_kl_gradE2sm;\n"
    "  add.s32   %r20, %r19, %r18;\n"
    "  ld.shared.f32   %f77, [%r20];\n"
    "$L__BB7_17:\n"
    "  shr.u32   %r21, %r4, 5;\n"
    "  setp.ne.s32   %p10, %r21, 0;\n"
    "  @%p10 bra   $L__BB7_20;\n"
    "  mov.u32   %r22, 16;\n"
    "  shfl.sync.bfly.b32 %f62, %f77, %r22, 31, -1;\n"
    "  add.f32   %f65, %f77, %f62;\n"
    "  mov.u32   %r23, 8;\n"
    "  shfl.sync.bfly.b32 %f64, %f65, %r23, 31, -1;\n"
    "  add.f32   %f67, %f65, %f64;\n"
    "  mov.u32   %r24, 4;\n"
    "  shfl.sync.bfly.b32 %f66, %f67, %r24, 31, -1;\n"
    "  add.f32   %f69, %f67, %f66;\n"
    "  mov.u32   %r25, 2;\n"
    "  shfl.sync.bfly.b32 %f68, %f69, %r25, 31, -1;\n"
    "  add.f32   %f71, %f69, %f68;\n"
    "  mov.u32   %r26, 1;\n"
    "  shfl.sync.bfly.b32 %f70, %f71, %r26, 31, -1;\n"
    "  add.f32   %f20, %f71, %f70;\n"
    "  setp.eq.s64   %p11, %rd6, 0;\n"
    "  setp.ne.s32   %p12, %r4, 0;\n"
    "  or.pred    %p13, %p11, %p12;\n"
    "  @%p13 bra   $L__BB7_20;\n"
    "  red.global.add.f32 [%rd6], %f20;\n"
    "$L__BB7_20:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry rq_mse_grad_bf16(\n"
    "  .param .u64 rq_mse_grad_bf16_param_0,\n"
    "  .param .u64 rq_mse_grad_bf16_param_1,\n"
    "  .param .u64 rq_mse_grad_bf16_param_2,\n"
    "  .param .u64 rq_mse_grad_bf16_param_3,\n"
    "  .param .f32 rq_mse_grad_bf16_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b16   %rs<4>;\n"
    "  .reg .f32   %f<6>;\n"
    "  .reg .b32   %r<7>;\n"
    "  .reg .b64   %rd<15>;\n"
    "  ld.param.u64   %rd2, [rq_mse_grad_bf16_param_0];\n"
    "  ld.param.u64   %rd3, [rq_mse_grad_bf16_param_1];\n"
    "  ld.param.u64   %rd4, [rq_mse_grad_bf16_param_2];\n"
    "  ld.param.u64   %rd5, [rq_mse_grad_bf16_param_3];\n"
    "  ld.param.f32   %f1, [rq_mse_grad_bf16_param_4];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd6, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd7, %r2;\n"
    "  add.s64   %rd1, %rd6, %rd7;\n"
    "  setp.ge.u64   %p1, %rd1, %rd5;\n"
    "  @%p1 bra   $L__BB8_2;\n"
    "  cvta.to.global.u64   %rd8, %rd2;\n"
    "  shl.b64   %rd9, %rd1, 1;\n"
    "  add.s64   %rd10, %rd8, %rd9;\n"
    "  ld.global.nc.u16   %rs2, [%rd10];\n"
    "  cvt.u32.u16   %r5, %rs2;\n"
    "  shl.b32   %r3, %r5, 16;\n"
    "  mov.b32 %f2, %r3;\n"
    "  cvta.to.global.u64   %rd11, %rd3;\n"
    "  add.s64   %rd12, %rd11, %rd9;\n"
    "  ld.global.nc.u16   %rs3, [%rd12];\n"
    "  cvt.u32.u16   %r6, %rs3;\n"
    "  shl.b32   %r4, %r6, 16;\n"
    "  mov.b32 %f3, %r4;\n"
    "  sub.f32   %f5, %f2, %f3;\n"
    "  mul.f32   %f4, %f5, %f1;\n"
    "  cvt.rn.bf16.f32 %rs1, %f4;\n"
    "  cvta.to.global.u64   %rd13, %rd4;\n"
    "  add.s64   %rd14, %rd13, %rd9;\n"
    "  st.global.u16   [%rd14], %rs1;\n"
    "$L__BB8_2:\n"
    "  ret;\n"
    "}\n";

enum {
    RT_RQ_FN_BIAS_ACT_QUANT_S8 = 0,
    RT_RQ_FN_BIAS_ACT_BF16,
    RT_RQ_FN_TBE_FP8_FWD_BF16,
    RT_RQ_FN_RMSNORM_QUANT_BF16,
    RT_RQ_FN_WUKONG_FM_BF16,
    RT_RQ_FN_HSTU_ATTN_BF16,
    RT_RQ_FN_ACT_BWD_BF16,
    RT_RQ_FN_BCE_KL_GRAD,
    RT_RQ_FN_MSE_GRAD_BF16,
    RT_RQ_FN_COUNT
};

static const char *const RT_RQ_FN_NAMES[RT_RQ_FN_COUNT] = {
    "rq_bias_act_quant_s8",
    "rq_bias_act_bf16",
    "rq_tbe_fp8_fwd_bf16",
    "rq_rmsnorm_quant_bf16",
    "rq_wukong_fm_bf16",
    "rq_hstu_attn_bf16",
    "rq_act_bwd_bf16",
    "rq_bce_kl_grad",
    "rq_mse_grad_bf16",
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_RQ_FN_COUNT];
} RtRqState;

#define RT_RQ_ERR(code, fmt, ...) \
    do { strcpy(errcode, (code)); snprintf(errbuf, errsz, fmt, ##__VA_ARGS__); } while (0)

static void rt_cuda_rq_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.rq_state) return;
    RtRqState *rq = (RtRqState *)st->cu.rq_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && !st->poisoned && !cap_blocked &&
        rq->mod && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(rq->mod);
    } else if (cap_blocked && rq->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)rq->mod);
    }
    free(rq);
    st->cu.rq_state = NULL;
    st->cu.rq_teardown = NULL;
}

static bool rt_rq_supported(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS) {
        return major >= 8;
    }
    return false;
}

static RtRqState *rt_rq_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.rq_state) return (RtRqState *)st->cu.rq_state;
    if (st->cu.is_capturing) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_PREPARE must be called before CUDA Graph capture");
        return NULL;
    }
    RtRqState *rq = (RtRqState *)calloc(1, sizeof(*rq));
    if (!rq) { RT_RQ_ERR("ERR_OOM", "out of host memory for recsys quant state"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&rq->mod, RT_RQ_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(rq);
        RT_RQ_ERR("ERR_CUDA", "RT_RQ_PTX module load failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_RQ_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&rq->fn[i], rq->mod, RT_RQ_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(rq->mod);
            free(rq);
            RT_RQ_ERR("ERR_CUDA", "RT_RQ_PTX missing kernel %s: %d", RT_RQ_FN_NAMES[i], (int)r);
            return NULL;
        }
    }
    st->cu.rq_state = rq;
    st->cu.rq_teardown = rt_cuda_rq_teardown;
    return rq;
}

static void rt_cuda_rq_prepare_capture(RtState *st) {
    if (!rt_rq_supported(st) || st->cu.is_capturing) return;
    char ec[64] = {0}, eb[128] = {0};
    (void)rt_rq_ensure(st, ec, eb, sizeof(eb));
}

static bool rt_rq_mul_u64(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static bool rt_rq_slot(RtState *st, const char *tok, bool optional, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        if (!optional) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->is_cuda || !s->in_use) return false;
    *out = s;
    return true;
}

static bool rt_rq_fits(const RtSlot *s, RtDtype dt, uint64_t elems, uint64_t align) {
    /* Compare unsigned: a product in [2^63, 2^64) must never wrap negative and pass as "fits". */
    if (!s || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < elems) return false;
    if (align > 1u && ((uint64_t)s->dev_ptr % align) != 0u) return false;
    return true;
}

static bool rt_rq_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b || a->dev_ptr == 0 || b->dev_ptr == 0) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, a1 = a0 + (uint64_t)a->nbytes;
    uint64_t b0 = (uint64_t)b->dev_ptr, b1 = b0 + (uint64_t)b->nbytes;
    return (a0 < b1) && (b0 < a1);
}

static bool rt_rq_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(v)) return false;
    *out = (float)v;
    return true;
}

static int rt_rq_launch(RtState *st, RtRqState *rq, int fn_id,
                        unsigned gx, unsigned gy, unsigned bx, void **params,
                        char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0u || gx > 0x7fffffffu || gy == 0u || gy > 65535u) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ kernel %s grid (%u,%u) out of bounds", RT_RQ_FN_NAMES[fn_id], gx, gy);
        return -1;
    }
    CUresult r = st->cu.cuLaunchKernel(rq->fn[fn_id], gx, gy, 1u, bx, 1u, 1u, 0u,
                                       st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_RQ_ERR("ERR_CUDA", "RQ kernel %s launch failed: %d", RT_RQ_FN_NAMES[fn_id], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* RQ_BIAS_ACT_QUANT_S8 x bias|0 res|0 inv_s|0 y_bf16|0 x_q x_scale M K act */
static int rt_rq_bias_act_quant_s8(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sb = NULL, *sr = NULL, *sinv = NULL, *sy = NULL, *sq = NULL, *ss = NULL;
    int M = 0, K = 0, act = 0;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], true, &sb) ||
        !rt_rq_slot(st, a[2], true, &sr) || !rt_rq_slot(st, a[3], true, &sinv) ||
        !rt_rq_slot(st, a[4], true, &sy) || !rt_rq_slot(st, a[5], false, &sq) ||
        !rt_rq_slot(st, a[6], false, &ss) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &K) || !rt_parse_int(a[9], &act) ||
        M < 1 || K < 1 || act < 0 || act > 2 ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: invalid args");
        return -1;
    }
    uint32_t bias_f32 = 0u;
    if (sb) {
        if (sb->dtype == DT_F32) bias_f32 = 1u;
        else if (sb->dtype != DT_BF16) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: bias must be bf16 or f32");
            return -1;
        }
    }
    uint64_t al = ((K & 7) == 0 && K <= 2048) ? 16u : 2u;
    if (!rt_rq_fits(sx, DT_BF16, mk, al) ||
        (sb && !rt_rq_fits(sb, sb->dtype, (uint64_t)K, bias_f32 ? 4u : al)) ||
        (sr && !rt_rq_fits(sr, DT_BF16, mk, al)) ||
        (sinv && !rt_rq_fits(sinv, DT_F32, (uint64_t)K, ((K & 7) == 0 && K <= 2048) ? 16u : 4u)) ||
        (sy && !rt_rq_fits(sy, DT_BF16, mk, al)) ||
        !rt_rq_fits(sq, DT_U8, mk, ((K & 7) == 0 && K <= 2048) ? 8u : 1u) ||
        !rt_rq_fits(ss, DT_F32, (uint64_t)M, 4u)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: dtype, size, or alignment mismatch");
        return -1;
    }
    if (rt_rq_overlap(sq, sx) || rt_rq_overlap(sq, ss) || rt_rq_overlap(ss, sx) ||
        (sb && (rt_rq_overlap(sq, sb) || rt_rq_overlap(ss, sb))) ||
        (sr && (rt_rq_overlap(sq, sr) || rt_rq_overlap(ss, sr))) ||
        (sinv && (rt_rq_overlap(sq, sinv) || rt_rq_overlap(ss, sinv))) ||
        (sy && (rt_rq_overlap(sy, sq) || rt_rq_overlap(sy, ss) || (sy != sx && rt_rq_overlap(sy, sx)) ||
                (sb && rt_rq_overlap(sy, sb)) || (sr && rt_rq_overlap(sy, sr)) ||
                (sinv && rt_rq_overlap(sy, sinv))))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_QUANT_S8: invalid output aliasing");
        return -1;
    }
    uint64_t hs[7] = {0};
    for (int i = 0; i < 7; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 7, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pb = sb ? sb->dev_ptr : 0, pr = sr ? sr->dev_ptr : 0;
    CUdeviceptr pi = sinv ? sinv->dev_ptr : 0, py = sy ? sy->dev_ptr : 0;
    CUdeviceptr pq = sq->dev_ptr, ps = ss->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, uAct = (uint32_t)act;
    void *params[] = {&px, &pb, &pr, &pi, &py, &pq, &ps, &uM, &uK, &uAct, &bias_f32};
    return rt_rq_launch(st, rq, RT_RQ_FN_BIAS_ACT_QUANT_S8, (unsigned)uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_BIAS_ACT_BF16 x bias|0 res|0 out M K act */
static int rt_rq_bias_act_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sb = NULL, *sr = NULL, *so = NULL;
    int M = 0, K = 0, act = 0;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], true, &sb) ||
        !rt_rq_slot(st, a[2], true, &sr) || !rt_rq_slot(st, a[3], false, &so) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &act) ||
        M < 1 || K < 1 || act < 0 || act > 2 ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: invalid args");
        return -1;
    }
    if (so->dtype != DT_BF16 && so->dtype != DT_F32) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: out must be bf16 or f32");
        return -1;
    }
    uint32_t out_f32 = (so->dtype == DT_F32) ? 1u : 0u;
    uint32_t bias_f32 = 0u;
    if (sb) {
        if (sb->dtype == DT_F32) bias_f32 = 1u;
        else if (sb->dtype != DT_BF16) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: bias must be bf16 or f32");
            return -1;
        }
    }
    uint64_t al = (!out_f32 && (K & 7) == 0 && K <= 2048) ? 16u : 2u;
    if (!rt_rq_fits(sx, DT_BF16, mk, al) ||
        (sb && !rt_rq_fits(sb, sb->dtype, (uint64_t)K, bias_f32 ? 4u : al)) ||
        (sr && !rt_rq_fits(sr, DT_BF16, mk, al)) ||
        !rt_rq_fits(so, so->dtype, mk, out_f32 ? 4u : al)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: dtype, size, or alignment mismatch");
        return -1;
    }
    if ((so != sx && rt_rq_overlap(so, sx)) || (sb && rt_rq_overlap(so, sb)) ||
        (sr && so != sr && rt_rq_overlap(so, sr))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BIAS_ACT_BF16: invalid output aliasing");
        return -1;
    }
    uint64_t hs[4] = {0};
    for (int i = 0; i < 4; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pb = sb ? sb->dev_ptr : 0, pr = sr ? sr->dev_ptr : 0, po = so->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, uAct = (uint32_t)act;
    void *params[] = {&px, &pb, &pr, &po, &uM, &uK, &uAct, &bias_f32, &out_f32};
    return rt_rq_launch(st, rq, RT_RQ_FN_BIAS_ACT_BF16, (unsigned)uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_TBE_FP8_FWD_BF16 q_tab r_sc row_offs indices offsets out B T D out_F out_f_off mode_mean */
static int rt_rq_tbe_fp8_fwd_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sq = NULL, *ssc = NULL, *sro = NULL, *sidx = NULL, *soff = NULL, *so = NULL;
    int B = 0, T = 0, D = 0, out_F = 0, out_f_off = 0, mode_mean = 0;
    if (!rt_rq_slot(st, a[0], false, &sq) || !rt_rq_slot(st, a[1], false, &ssc) ||
        !rt_rq_slot(st, a[2], false, &sro) || !rt_rq_slot(st, a[3], false, &sidx) ||
        !rt_rq_slot(st, a[4], false, &soff) || !rt_rq_slot(st, a[5], false, &so) ||
        !rt_parse_int(a[6], &B) || !rt_parse_int(a[7], &T) || !rt_parse_int(a[8], &D) ||
        !rt_parse_int(a[9], &out_F) || !rt_parse_int(a[10], &out_f_off) || !rt_parse_int(a[11], &mode_mean) ||
        B < 1 || T < 1 || D < 1 || out_F < 1 || out_f_off < 0 ||
        (int64_t)out_f_off + (int64_t)T > (int64_t)out_F ||
        (mode_mean != 0 && mode_mean != 1)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: invalid args");
        return -1;
    }
    if (sq->dtype != DT_U8 || ssc->dtype != DT_F32 || sro->dtype != DT_I64 ||
        (sidx->dtype != DT_I32 && sidx->dtype != DT_I64) ||
        (soff->dtype != DT_I32 && soff->dtype != DT_I64) ||
        so->dtype != DT_BF16) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: dtype mismatch");
        return -1;
    }
    uint64_t tb = 0, out_n = 0, tmp = 0;
    if (!rt_rq_mul_u64((uint64_t)T, (uint64_t)B, &tb) ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)out_F, &tmp) ||
        !rt_rq_mul_u64(tmp, (uint64_t)D, &out_n) ||
        tb >= (uint64_t)INT64_MAX || out_n > (uint64_t)INT64_MAX ||
        sro->numel < (int64_t)T + 1 || soff->numel < (int64_t)(tb + 1u) ||
        so->numel < (int64_t)out_n || (sq->numel % D) != 0) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: shape mismatch");
        return -1;
    }
    uint64_t total_rows = (uint64_t)(sq->numel / D);
    if ((uint64_t)ssc->numel < total_rows) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: row_scales too small");
        return -1;
    }
    if (rt_rq_overlap(so, sq) || rt_rq_overlap(so, ssc) || rt_rq_overlap(so, sro) ||
        rt_rq_overlap(so, sidx) || rt_rq_overlap(so, soff)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: output aliases input");
        return -1;
    }
    uint64_t hs[6] = {0};
    for (int i = 0; i < 6; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 6, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr pq = sq->dev_ptr, psc = ssc->dev_ptr, pro = sro->dev_ptr;
    CUdeviceptr pidx = sidx->dev_ptr, poff = soff->dev_ptr, po = so->dev_ptr;
    uint32_t uB = (uint32_t)B, uT = (uint32_t)T, uD = (uint32_t)D;
    uint32_t uOF = (uint32_t)out_F, uOFO = (uint32_t)out_f_off, uMM = (uint32_t)mode_mean;
    uint64_t nnz_cap = (uint64_t)sidx->numel;
    uint32_t idx_i64 = (sidx->dtype == DT_I64) ? 1u : 0u;
    uint32_t off_i64 = (soff->dtype == DT_I64) ? 1u : 0u;
    uint64_t gx64 = (tb + 7ULL) / 8ULL;
    if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_TBE_FP8_FWD_BF16: grid overflow"); return -1; }
    void *params[] = {&pq, &psc, &pro, &pidx, &poff, &po, &uB, &uT, &uD, &uOF, &uOFO, &uMM,
                      &total_rows, &nnz_cap, &idx_i64, &off_i64};
    return rt_rq_launch(st, rq, RT_RQ_FN_TBE_FP8_FWD_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_RMSNORM_QUANT x res|0 gamma inv_s|0 out|0 x_q|0 x_scale|0 M K eps */
static int rt_rq_rmsnorm_quant(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sr = NULL, *sg = NULL, *sinv = NULL, *so = NULL, *sq = NULL, *ss = NULL;
    int M = 0, K = 0;
    float eps = 1e-6f;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], true, &sr) ||
        !rt_rq_slot(st, a[2], false, &sg) || !rt_rq_slot(st, a[3], true, &sinv) ||
        !rt_rq_slot(st, a[4], true, &so) || !rt_rq_slot(st, a[5], true, &sq) ||
        !rt_rq_slot(st, a[6], true, &ss) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &K) || !rt_rq_parse_f32(a[9], &eps) ||
        M < 1 || K < 1 || eps < 0.0f || (sq && !ss) || (!sq && ss) || (!so && !sq) ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_RMSNORM_QUANT: invalid args");
        return -1;
    }
    uint64_t al = ((K & 7) == 0 && K <= 2048) ? 16u : 2u;
    if (!rt_rq_fits(sx, DT_BF16, mk, al) || (sr && !rt_rq_fits(sr, DT_BF16, mk, al)) ||
        !rt_rq_fits(sg, DT_BF16, (uint64_t)K, al) ||
        (sinv && !rt_rq_fits(sinv, DT_F32, (uint64_t)K, al >= 16u ? 16u : 4u)) ||
        (so && !rt_rq_fits(so, DT_BF16, mk, al)) ||
        (sq && (!rt_rq_fits(sq, DT_U8, mk, al >= 16u ? 8u : 1u) || !rt_rq_fits(ss, DT_F32, (uint64_t)M, 4u)))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_RMSNORM_QUANT: dtype or size mismatch");
        return -1;
    }
    if ((so && (rt_rq_overlap(so, sg) || (sinv && rt_rq_overlap(so, sinv)) ||
                (sq && (rt_rq_overlap(so, sq) || rt_rq_overlap(so, ss))) ||
                (so != sx && rt_rq_overlap(so, sx)) || (so != sr && sr && rt_rq_overlap(so, sr)))) ||
        (sq && (rt_rq_overlap(sq, sx) || rt_rq_overlap(sq, sg) || rt_rq_overlap(sq, ss) ||
                (sinv && rt_rq_overlap(sq, sinv)) ||
                rt_rq_overlap(ss, sx) || rt_rq_overlap(ss, sg) ||
                (sinv && rt_rq_overlap(ss, sinv)) ||
                (sr && (rt_rq_overlap(sq, sr) || rt_rq_overlap(ss, sr)))))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_RMSNORM_QUANT: invalid output aliasing");
        return -1;
    }
    uint64_t hs[7] = {0};
    for (int i = 0; i < 7; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 7, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pr = sr ? sr->dev_ptr : 0, pg = sg->dev_ptr;
    CUdeviceptr pi = sinv ? sinv->dev_ptr : 0, po = so ? so->dev_ptr : 0;
    CUdeviceptr pq = sq ? sq->dev_ptr : 0, ps = ss ? ss->dev_ptr : 0;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&px, &pr, &pg, &pi, &po, &pq, &ps, &uM, &uK, &eps};
    return rt_rq_launch(st, rq, RT_RQ_FN_RMSNORM_QUANT_BF16, (unsigned)uM, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_WUKONG_FM_BF16 x y out B F Kr Dh */
static int rt_rq_wukong_fm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sy = NULL, *so = NULL;
    int B = 0, F = 0, Kr = 0, Dh = 0;
    uint64_t bf = 0, bfd = 0, bkr = 0, bkrd = 0, fk = 0, bfk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], false, &sy) ||
        !rt_rq_slot(st, a[2], false, &so) ||
        !rt_parse_int(a[3], &B) || !rt_parse_int(a[4], &F) ||
        !rt_parse_int(a[5], &Kr) || !rt_parse_int(a[6], &Dh) ||
        B < 1 || B > 65535 || F < 1 || Kr < 1 || Dh < 1 ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)F, &bf) || !rt_rq_mul_u64(bf, (uint64_t)Dh, &bfd) ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)Kr, &bkr) || !rt_rq_mul_u64(bkr, (uint64_t)Dh, &bkrd) ||
        !rt_rq_mul_u64((uint64_t)F, (uint64_t)Kr, &fk) || !rt_rq_mul_u64((uint64_t)B, fk, &bfk) ||
        !rt_rq_fits(sx, DT_BF16, bfd, 2u) || !rt_rq_fits(sy, DT_BF16, bkrd, 2u) ||
        !rt_rq_fits(so, DT_BF16, bfk, 2u) ||
        rt_rq_overlap(so, sx) || rt_rq_overlap(so, sy)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_WUKONG_FM_BF16: invalid args or aliasing");
        return -1;
    }
    uint64_t hs[3] = {0};
    for (int i = 0; i < 3; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 3, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, py = sy->dev_ptr, po = so->dev_ptr;
    uint32_t uB = (uint32_t)B, uF = (uint32_t)F, uKr = (uint32_t)Kr, uDh = (uint32_t)Dh;
    float sc = 1.0f / sqrtf((float)Dh);
    unsigned gx = 0u, gy = 0u;
    if ((F & 15) == 0 && (Kr & 7) == 0 && (Dh & 15) == 0) {
        uint64_t tpb = (uint64_t)(F >> 4) * (uint64_t)(Kr >> 3);
        uint64_t tw = 0;
        if (!rt_rq_mul_u64((uint64_t)B, tpb, &tw) || ((tw + 7ULL) / 8ULL) > 0x7fffffffULL) {
            RT_RQ_ERR("ERR_INVALID_ARG", "RQ_WUKONG_FM_BF16: grid overflow");
            return -1;
        }
        gx = (unsigned)((tw + 7ULL) / 8ULL);
        gy = 1u;
    } else {
        uint64_t gx64 = (fk + 7ULL) / 8ULL;
        if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_WUKONG_FM_BF16: grid overflow"); return -1; }
        gx = (unsigned)gx64;
        gy = (unsigned)uB;
    }
    void *params[] = {&px, &py, &po, &uB, &uF, &uKr, &uDh, &sc};
    return rt_rq_launch(st, rq, RT_RQ_FN_WUKONG_FM_BF16, gx, gy, 256u, params, errcode, errbuf, errsz);
}

/* RQ_HSTU_ATTN_BF16 q k v out B S H Dh */
static int rt_rq_hstu_attn(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sq = NULL, *sk = NULL, *sv = NULL, *so = NULL;
    int B = 0, S = 0, H = 0, Dh = 0;
    uint64_t bs = 0, bsh = 0, tot = 0, sh = 0;
    if (!rt_rq_slot(st, a[0], false, &sq) || !rt_rq_slot(st, a[1], false, &sk) ||
        !rt_rq_slot(st, a[2], false, &sv) || !rt_rq_slot(st, a[3], false, &so) ||
        !rt_parse_int(a[4], &B) || !rt_parse_int(a[5], &S) ||
        !rt_parse_int(a[6], &H) || !rt_parse_int(a[7], &Dh) ||
        B < 1 || B > 65535 || S < 1 || H < 1 || Dh < 1 ||
        !rt_rq_mul_u64((uint64_t)B, (uint64_t)S, &bs) ||
        !rt_rq_mul_u64(bs, (uint64_t)H, &bsh) ||
        !rt_rq_mul_u64(bsh, (uint64_t)Dh, &tot) ||
        !rt_rq_mul_u64((uint64_t)S, (uint64_t)H, &sh) ||
        !rt_rq_fits(sq, DT_BF16, tot, 2u) || !rt_rq_fits(sk, DT_BF16, tot, 2u) ||
        !rt_rq_fits(sv, DT_BF16, tot, 2u) || !rt_rq_fits(so, DT_BF16, tot, 2u) ||
        rt_rq_overlap(so, sq) || rt_rq_overlap(so, sk) || rt_rq_overlap(so, sv)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_HSTU_ATTN_BF16: invalid args or aliasing");
        return -1;
    }
    uint64_t hs[4] = {0};
    for (int i = 0; i < 4; ++i) (void)rt_parse_u64(a[i], &hs[i]);
    if (!rt_cuda_flash_capture_slots(st, hs, 4, errcode, errbuf, errsz)) return -1;
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr pq = sq->dev_ptr, pk = sk->dev_ptr, pv = sv->dev_ptr, po = so->dev_ptr;
    uint32_t uB = (uint32_t)B, uS = (uint32_t)S, uH = (uint32_t)H, uDh = (uint32_t)Dh;
    float qk_scale = 1.0f / sqrtf((float)Dh);
    float inv_s = 1.0f / (float)S;
    uint64_t gx64 = (sh + 7ULL) / 8ULL;
    if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_HSTU_ATTN_BF16: grid overflow"); return -1; }
    void *params[] = {&pq, &pk, &pv, &po, &uB, &uS, &uH, &uDh, &qk_scale, &inv_s};
    return rt_rq_launch(st, rq, RT_RQ_FN_HSTU_ATTN_BF16, (unsigned)gx64, (unsigned)uB, 256u, params, errcode, errbuf, errsz);
}

/* RQ_ACT_BWD_BF16 x_pre dy dx dbias|0 M K act */
static int rt_rq_act_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sx = NULL, *sdy = NULL, *sdx = NULL, *sdb = NULL;
    int M = 0, K = 0, act = 0;
    uint64_t mk = 0;
    if (!rt_rq_slot(st, a[0], false, &sx) || !rt_rq_slot(st, a[1], false, &sdy) ||
        !rt_rq_slot(st, a[2], false, &sdx) || !rt_rq_slot(st, a[3], true, &sdb) ||
        !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) || !rt_parse_int(a[6], &act) ||
        M < 1 || K < 1 || act < 0 || act > 2 ||
        !rt_rq_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_rq_fits(sx, DT_BF16, mk, 2u) || !rt_rq_fits(sdy, DT_BF16, mk, 2u) ||
        !rt_rq_fits(sdx, DT_BF16, mk, 2u) || (sdb && !rt_rq_fits(sdb, DT_F32, (uint64_t)K, 4u)) ||
        (sdx != sdy && rt_rq_overlap(sdx, sdy)) || rt_rq_overlap(sdx, sx) ||
        (sdb && (rt_rq_overlap(sdb, sx) || rt_rq_overlap(sdb, sdy) || rt_rq_overlap(sdb, sdx)))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_ACT_BWD_BF16: invalid args or aliasing");
        return -1;
    }
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr px = sx->dev_ptr, pdy = sdy->dev_ptr, pdx = sdx->dev_ptr, pdb = sdb ? sdb->dev_ptr : 0;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K, uAct = (uint32_t)act;
    uint64_t gx64 = ((uint64_t)K + 255ULL) / 256ULL;
    void *params[] = {&px, &pdy, &pdx, &pdb, &uM, &uK, &uAct};
    return rt_rq_launch(st, rq, RT_RQ_FN_ACT_BWD_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_BCE_KL_GRAD logits targets teacher|0 dlogits out_loss|0 N kl_alpha */
static int rt_rq_bce_kl_grad(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl = NULL, *stgt = NULL, *stch = NULL, *sdl = NULL, *sol = NULL;
    int N = 0;
    float kl_alpha = 0.0f;
    if (!rt_rq_slot(st, a[0], false, &sl) || !rt_rq_slot(st, a[1], false, &stgt) ||
        !rt_rq_slot(st, a[2], true, &stch) || !rt_rq_slot(st, a[3], false, &sdl) ||
        !rt_rq_slot(st, a[4], true, &sol) ||
        !rt_parse_int(a[5], &N) || !rt_rq_parse_f32(a[6], &kl_alpha) ||
        N < 1 || kl_alpha < 0.0f || kl_alpha > 1.0f ||
        (sdl->dtype != DT_F32 && sdl->dtype != DT_BF16) ||
        !rt_rq_fits(sl, DT_F32, (uint64_t)N, 4u) || !rt_rq_fits(stgt, DT_F32, (uint64_t)N, 4u) ||
        (stch && !rt_rq_fits(stch, DT_F32, (uint64_t)N, 4u)) ||
        !rt_rq_fits(sdl, sdl->dtype, (uint64_t)N, sdl->dtype == DT_F32 ? 4u : 2u) ||
        (sol && !rt_rq_fits(sol, DT_F32, 1u, 4u)) ||
        rt_rq_overlap(sdl, sl) || rt_rq_overlap(sdl, stgt) || (stch && rt_rq_overlap(sdl, stch)) ||
        (sol && (rt_rq_overlap(sol, sl) || rt_rq_overlap(sol, stgt) || rt_rq_overlap(sol, sdl) ||
                (stch && rt_rq_overlap(sol, stch))))) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_BCE_KL_GRAD: invalid args or aliasing");
        return -1;
    }
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    if (sol) {
        if (st->cu.cuMemsetD32Async(sol->dev_ptr, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
            RT_RQ_ERR("ERR_CUDA", "RQ_BCE_KL_GRAD: failed to zero loss slot");
            return -1;
        }
    }
    CUdeviceptr pl = sl->dev_ptr, pt = stgt->dev_ptr, ptc = stch ? stch->dev_ptr : 0;
    CUdeviceptr pdl = sdl->dev_ptr, pol = sol ? sol->dev_ptr : 0;
    uint32_t uN = (uint32_t)N, d_bf16 = (sdl->dtype == DT_BF16) ? 1u : 0u;
    uint64_t gx64 = ((uint64_t)N + 255ULL) / 256ULL;
    void *params[] = {&pl, &pt, &ptc, &pdl, &pol, &uN, &kl_alpha, &d_bf16};
    return rt_rq_launch(st, rq, RT_RQ_FN_BCE_KL_GRAD, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* RQ_MSE_GRAD_BF16 pred ref dy N scale */
static int rt_rq_mse_grad_bf16(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sp = NULL, *sr = NULL, *sdy = NULL;
    int64_t N = 0;
    float sc = 0.0f;
    if (!rt_rq_slot(st, a[0], false, &sp) || !rt_rq_slot(st, a[1], false, &sr) ||
        !rt_rq_slot(st, a[2], false, &sdy) ||
        !rt_parse_i64(a[3], &N) || !rt_rq_parse_f32(a[4], &sc) ||
        N < 1 || !rt_rq_fits(sp, DT_BF16, (uint64_t)N, 2u) ||
        !rt_rq_fits(sr, DT_BF16, (uint64_t)N, 2u) ||
        !rt_rq_fits(sdy, DT_BF16, (uint64_t)N, 2u) ||
        (sdy != sp && rt_rq_overlap(sdy, sp)) || rt_rq_overlap(sdy, sr)) {
        RT_RQ_ERR("ERR_INVALID_ARG", "RQ_MSE_GRAD_BF16: invalid args or aliasing");
        return -1;
    }
    RtRqState *rq = rt_rq_ensure(st, errcode, errbuf, errsz);
    if (!rq) return -1;
    CUdeviceptr pp = sp->dev_ptr, pr = sr->dev_ptr, pdy = sdy->dev_ptr;
    uint64_t uN = (uint64_t)N;
    uint64_t gx64 = (uN + 255ULL) / 256ULL;
    if (gx64 > 0x7fffffffULL) { RT_RQ_ERR("ERR_INVALID_ARG", "RQ_MSE_GRAD_BF16: grid overflow"); return -1; }
    void *params[] = {&pp, &pr, &pdy, &uN, &sc};
    return rt_rq_launch(st, rq, RT_RQ_FN_MSE_GRAD_BF16, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

static int rt_cuda_rq_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "RQ_", 3) != 0) return 0;
    payload[0] = '\0';
    if (!rt_rq_supported(st)) {
        RT_RQ_ERR("ERR_UNSUPPORTED", "RQ kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    /* Pin handle arguments during CUDA graph capture. */
    if (st->cu.is_capturing) {
        uint64_t handles[32]; int nh = 0;
        for (int t = 3; t < ntoks && nh < 32; ++t) {
            uint64_t h = 0;
            if (rt_parse_u64(toks[t], &h) && h > 0 && rt_lookup_handle(st, h) != NULL)
                handles[nh++] = h;
        }
        if (nh > 0 && !rt_cuda_flash_capture_slots(st, handles, nh, errcode, errbuf, errsz))
            return -1;
    }
    char **a = toks + 3;
    int nargs = ntoks - 3;
    if (strcmp(verb, "RQ_PREPARE") == 0) {
        if (nargs != 0) { RT_RQ_ERR("ERR_PARSE", "RQ_PREPARE takes no args"); return -1; }
        if (!rt_rq_ensure(st, errcode, errbuf, errsz)) return -1;
        snprintf(payload, psz, "ready");
        return 1;
    }
    if (strcmp(verb, "RQ_BIAS_ACT_QUANT_S8") == 0) {
        if (nargs != 10) { RT_RQ_ERR("ERR_PARSE", "RQ_BIAS_ACT_QUANT_S8 expects 10 args"); return -1; }
        return rt_rq_bias_act_quant_s8(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_BIAS_ACT_BF16") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_BIAS_ACT_BF16 expects 7 args"); return -1; }
        return rt_rq_bias_act_bf16(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_TBE_FP8_FWD_BF16") == 0) {
        if (nargs != 12) { RT_RQ_ERR("ERR_PARSE", "RQ_TBE_FP8_FWD_BF16 expects 12 args"); return -1; }
        return rt_rq_tbe_fp8_fwd_bf16(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_RMSNORM_QUANT") == 0) {
        if (nargs != 10) { RT_RQ_ERR("ERR_PARSE", "RQ_RMSNORM_QUANT expects 10 args"); return -1; }
        return rt_rq_rmsnorm_quant(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_WUKONG_FM_BF16") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_WUKONG_FM_BF16 expects 7 args"); return -1; }
        return rt_rq_wukong_fm(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_HSTU_ATTN_BF16") == 0) {
        if (nargs != 8) { RT_RQ_ERR("ERR_PARSE", "RQ_HSTU_ATTN_BF16 expects 8 args"); return -1; }
        return rt_rq_hstu_attn(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_ACT_BWD_BF16") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_ACT_BWD_BF16 expects 7 args"); return -1; }
        return rt_rq_act_bwd(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_BCE_KL_GRAD") == 0) {
        if (nargs != 7) { RT_RQ_ERR("ERR_PARSE", "RQ_BCE_KL_GRAD expects 7 args"); return -1; }
        return rt_rq_bce_kl_grad(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "RQ_MSE_GRAD_BF16") == 0) {
        if (nargs != 5) { RT_RQ_ERR("ERR_PARSE", "RQ_MSE_GRAD_BF16 expects 5 args"); return -1; }
        return rt_rq_mse_grad_bf16(st, a, errcode, errbuf, errsz);
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_RECSYS_QUANT_H */
