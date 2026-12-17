#ifndef ALIEN_ML_RT_CUDA_QUANT_SUITE_H
#define ALIEN_ML_RT_CUDA_QUANT_SUITE_H

/* -------------------------------------------------------------------------
 * Pure-Alien On-GPU Universal Quantizer & Calibrated Pruning Suite (sm_80+):
 *   - Calibration statistics: per-channel activation L2 norms (Wanda/AWQ) &
 *     cuBLAS BF16->FP32 Hessian accumulation H += X^T X (GPTQ).
 *   - Wanda 2:4 structured pruner packing directly into Ampere mma.sp
 *     compressed values [N, K/2] + warp-layout metadata [N_pad/2, K/16].
 *   - Support-masked Sparse-LoRA helpers (QS_SP24_APPLY_LORA, QS_SP24_MASK_GRAD).
 *   - Blocked FP64-panel / IEEE-FP32-trailing GPU Cholesky inverse
 *     U = chol((H + damp * I)^-1)^T (exact GPTQ OBQ factor).
 *   - Hessian-aware layerwise GPTQ W4A16 g128 quantizer (with optional
 *     Hessian-weighted MSE scale search) -> exact W4T_PACK / L3_W4_GEMM layout.
 *   - AWQ per-channel scaling & RMSNorm weight folding.
 *   - On-GPU OCP MXFP4 (E2M1 + UE8M0 block-32) & NVIDIA NVFP4 (E2M1 +
 *     FP8-E4M3FN block-16 + FP32 macro-scale) quantizers + native dense
 *     MXFP4 GEMV/MMA kernels (M = 1..64).
 *   - On-GPU exact logit evaluator (NLL/PPL, KL, Top-1/Top-5) and fused
 *     KL-distillation + CE backward kernel for Sparse-LoRA recovery.
 *
 * RT_QS_PTX is generated from the CUDA C++17 source in `#if 0` below and
 * verified by `make ptx-check` (0 compile errors, 0 spills sm_80/sm_90,
 * 0 stack bytes for every kernel entry).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <math.h>
#include <float.h>

#if 0
---- quant_suite_kernels.cu (CUDA C reference source of RT_QS_PTX) ----
// Alien-ML On-GPU Universal Quantizer & Calibrated Compression Suite kernels.
// Device-only build: nvcc -ptx -arch=sm_80 -std=c++17 -O3, ".version" pinned to 7.0.

typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long long u64;
typedef int i32;

struct __align__(8) u32x2 { u32 x, y; };
struct __align__(16) u32x4 { u32 x, y, z, w; };
struct __align__(16) f32x4 { float x, y, z, w; };

static __device__ __forceinline__ u32 tid_x() { u32 r; asm("mov.u32 %0, %%tid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ntid_x() { u32 r; asm("mov.u32 %0, %%ntid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 nctaid_x() { u32 r; asm("mov.u32 %0, %%nctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_x() { u32 r; asm("mov.u32 %0, %%ctaid.x;" : "=r"(r)); return r; }
static __device__ __forceinline__ u32 ctaid_y() { u32 r; asm("mov.u32 %0, %%ctaid.y;" : "=r"(r)); return r; }
static __device__ __forceinline__ void bar_sync() { asm volatile("bar.sync 0;" ::: "memory"); }
static __device__ __forceinline__ float bits_f(u32 x) { float r; asm("mov.b32 %0, %1;" : "=f"(r) : "r"(x)); return r; }
static __device__ __forceinline__ u32 f_bits(float x) { u32 r; asm("mov.b32 %0, %1;" : "=r"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float bf2f(u16 h) { return bits_f(((u32)h) << 16); }
static __device__ __forceinline__ u16 f2bf(float x) { u16 r; asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float f162f(u16 h) { float r; asm("cvt.f32.f16 %0, %1;" : "=f"(r) : "h"(h)); return r; }
static __device__ __forceinline__ float fabs_f(float x) { float r; asm("abs.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float fmin_f(float a, float b) { float r; asm("min.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ float fmax_f(float a, float b) { float r; asm("max.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ float rint_f(float x) { float r; asm("cvt.rni.f32.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ float div_rn(float a, float b) { float r; asm("div.rn.f32 %0, %1, %2;" : "=f"(r) : "f"(a), "f"(b)); return r; }
static __device__ __forceinline__ float sqrt_rn(float x) { float r; asm("sqrt.rn.f32 %0, %1;" : "=f"(r) : "f"(x)); return r; }
static __device__ __forceinline__ double sqrt_rn_d(double x) { double r; asm("sqrt.rn.f64 %0, %1;" : "=d"(r) : "d"(x)); return r; }
static __device__ __forceinline__ float exp_f(float x) {
    float y = fmax_f(x, -88.0f) * 1.4426950408889634f;
    float r;
    asm("ex2.approx.f32 %0, %1;" : "=f"(r) : "f"(y));
    return r;
}
static __device__ __forceinline__ float log_f(float x) {
    float r;
    asm("lg2.approx.f32 %0, %1;" : "=f"(r) : "f"(x));
    return r * 0.6931471805599453f;
}
static __device__ __forceinline__ float pow_f(float a, float b) {
    if (a <= 0.0f) return 0.0f;
    float lg;
    asm("lg2.approx.f32 %0, %1;" : "=f"(lg) : "f"(a));
    float y = lg * b;
    float r;
    asm("ex2.approx.f32 %0, %1;" : "=f"(r) : "f"(y));
    return r;
}
static __device__ __forceinline__ u32 smem_addr(const void *p) {
    u32 r;
    asm("{ .reg .u64 t; cvta.to.shared.u64 t, %1; cvt.u32.u64 %0, t; }" : "=r"(r) : "l"(p));
    return r;
}
static __device__ __forceinline__ u32 prmt_b32(u32 a, u32 b, u32 sel) {
    u32 r;
    asm("prmt.b32 %0, %1, %2, %3;" : "=r"(r) : "r"(a), "r"(b), "r"(sel));
    return r;
}
static __device__ __forceinline__ u32 shfl_idx_u32(u32 v, u32 lane) {
    u32 r;
    asm volatile("shfl.sync.idx.b32 %0, %1, %2, 0x1f, 0xffffffff;" : "=r"(r) : "r"(v), "r"(lane));
    return r;
}
static __device__ __forceinline__ float shfl_idx_f32(float v, u32 lane) {
    float r;
    asm volatile("shfl.sync.idx.b32 %0, %1, %2, 0x1f, 0xffffffff;" : "=f"(r) : "f"(v), "r"(lane));
    return r;
}
static __device__ __forceinline__ float shfl_xor_f32(float v, u32 mask) {
    float r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 0x1f, 0xffffffff;" : "=f"(r) : "f"(v), "r"(mask));
    return r;
}
static __device__ __forceinline__ u32 shfl_xor_u32(u32 v, u32 mask) {
    u32 r;
    asm volatile("shfl.sync.bfly.b32 %0, %1, %2, 0x1f, 0xffffffff;" : "=r"(r) : "r"(v), "r"(mask));
    return r;
}
static __device__ __forceinline__ float warp_sum_f32(float v) {
    v += shfl_xor_f32(v, 16u);
    v += shfl_xor_f32(v, 8u);
    v += shfl_xor_f32(v, 4u);
    v += shfl_xor_f32(v, 2u);
    v += shfl_xor_f32(v, 1u);
    return v;
}
static __device__ __forceinline__ float warp_max_f32(float v) {
    v = fmax_f(v, shfl_xor_f32(v, 16u));
    v = fmax_f(v, shfl_xor_f32(v, 8u));
    v = fmax_f(v, shfl_xor_f32(v, 4u));
    v = fmax_f(v, shfl_xor_f32(v, 2u));
    v = fmax_f(v, shfl_xor_f32(v, 1u));
    return v;
}
static __device__ __forceinline__ void atomic_max_u32(u32 *p, u32 v) {
    asm volatile("red.global.max.u32 [%0], %1;" :: "l"(p), "r"(v) : "memory");
}
static __device__ __forceinline__ u32x4 ld_cs_v4(const u32x4 *p) {
    u32x4 v;
    asm volatile("ld.global.cs.v4.u32 {%0, %1, %2, %3}, [%4];"
                 : "=r"(v.x), "=r"(v.y), "=r"(v.z), "=r"(v.w) : "l"(p));
    return v;
}
static __device__ __forceinline__ void mma_bf16(float *d, u32 a0, u32 a1, u32 a2, u32 a3, u32 b0, u32 b1) {
    asm volatile("mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%0, %1, %2, %3}, {%4, %5, %6, %7}, {%8, %9}, "
                 "{%0, %1, %2, %3};"
                 : "+f"(d[0]), "+f"(d[1]), "+f"(d[2]), "+f"(d[3])
                 : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}
static __device__ __forceinline__ void ldsm_x4(u32 addr, u32 &r0, u32 &r1, u32 &r2, u32 &r3) {
    asm volatile("ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%0, %1, %2, %3}, [%4];"
                 : "=r"(r0), "=r"(r1), "=r"(r2), "=r"(r3) : "r"(addr));
}
static __device__ __forceinline__ float dot_bf2(u32 a, u32 b) {
    float a0 = bits_f((a & 0xFFFFu) << 16);
    float a1 = bits_f(a & 0xFFFF0000u);
    float b0 = bits_f((b & 0xFFFFu) << 16);
    float b1 = bits_f(b & 0xFFFF0000u);
    return a0 * b0 + a1 * b1;
}

// Register-only OCP E2M1 decode (matching rt_cuda_mxfp4.h / rt_cuda_nvfp4.h bit-for-bit).
static __device__ __forceinline__ void e2m1_decode4(u32 w16, u32 &bf01, u32 &bf23) {
    const u32 HI_A = 0x3F3F3F00u, HI_B = 0x40404040u;
    const u32 LO_A = 0xC0800000u, LO_B = 0xC0804000u;
    u32 mag4 = w16 & 0x7777u;
    u32 hi4 = prmt_b32(HI_A, HI_B, mag4);
    u32 lo4 = prmt_b32(LO_A, LO_B, mag4);
    u32 p01 = prmt_b32(lo4, hi4, 0x5140u);
    u32 p23 = prmt_b32(lo4, hi4, 0x7362u);
    bf01 = p01 | ((w16 & 0x0008u) << 12) | ((w16 & 0x0080u) << 24);
    bf23 = p23 | ((w16 & 0x0800u) << 4)  | ((w16 & 0x8000u) << 16);
}
static __device__ __forceinline__ u32 e2m1_decode2(u32 byte8) {
    const u32 HI_A = 0x3F3F3F00u, HI_B = 0x40404040u;
    const u32 LO_A = 0xC0800000u, LO_B = 0xC0804000u;
    u32 mag2 = byte8 & 0x77u;
    u32 hi2 = prmt_b32(HI_A, HI_B, mag2);
    u32 lo2 = prmt_b32(LO_A, LO_B, mag2);
    u32 p01 = prmt_b32(lo2, hi2, 0x5140u);
    return p01 | ((byte8 & 0x08u) << 12) | ((byte8 & 0x80u) << 24);
}
static __device__ __forceinline__ float ue8m0_to_f32(u32 e) {
    u32 bits = (e == 0u) ? 0x00400000u : ((e == 255u) ? 0x7fc00000u : (e << 23));
    return bits_f(bits);
}
static __device__ __forceinline__ float e4m3_to_f32(u32 b) {
    u32 s = (b & 0x80u) << 24;
    u32 em = b & 0x7Fu;
    if (em == 0u) return bits_f(s);
    if (em == 0x7Fu) return bits_f(0x7FC00000u | s);
    if (em < 8u) {
        float v = (float)em * (1.0f / 512.0f);
        return s ? -v : v;
    }
    return bits_f(s | ((em + (120u << 3)) << 20));
}
static __device__ __forceinline__ u8 f32_to_e4m3(float x) {
    u32 bits = f_bits(x);
    u32 sign = (bits >> 24) & 0x80u;
    u32 abits = bits & 0x7FFFFFFFu;
    if (abits > 0x7F800000u) return (u8)(sign | 0x7Fu);
    float ax = bits_f(abits);
    if (ax >= 448.0f) return (u8)(sign | 0x7Eu);
    if (ax < 0.015625f) {
        u32 q;
        float sc = ax * 512.0f;
        asm("cvt.rni.u32.f32 %0, %1;" : "=r"(q) : "f"(sc));
        if (q >= 8u) return (u8)(sign | 0x08u);
        return (u8)(sign | q);
    }
    u32 exp = ((abits >> 23) & 0xFFu) - 120u;
    u32 mant = (abits >> 20) & 0x7u;
    u32 rem = abits & 0xFFFFFu;
    if (rem > 0x80000u || (rem == 0x80000u && (mant & 1u))) {
        mant++;
        if (mant == 8u) { mant = 0u; exp++; }
    }
    if (exp > 15u || (exp == 15u && mant >= 7u)) return (u8)(sign | 0x7Eu);
    return (u8)(sign | (exp << 3) | mant);
}
// Exact IEEE round-to-nearest-even FP32 -> OCP E2M1 nibble (0..15).
static __device__ __forceinline__ u32 f32_to_e2m1(float x) {
    u32 bits = f_bits(x);
    u32 sign = (bits >> 28) & 8u;
    float ax = fabs_f(x);
    u32 mag;
    if (ax <= 0.25f) mag = 0u;
    else if (ax < 0.75f) mag = 1u;
    else if (ax <= 1.25f) mag = 2u;
    else if (ax < 1.75f) mag = 3u;
    else if (ax <= 2.50f) mag = 4u;
    else if (ax < 3.50f) mag = 5u;
    else if (ax <= 5.00f) mag = 6u;
    else mag = 7u;
    return sign | mag;
}

// ---------------------------------------------------------------------------
// 1. Calibration L2-squared norm accumulation & sqrt
// ---------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256) qs_accum_l2_sq_bf16(
    const u16 *__restrict__ x,
    float *__restrict__ col_sq,
    u32 M,
    u32 K
) {
    __shared__ float sm[8][32];
    u32 tid = tid_x();
    u32 tx = tid & 31u;
    u32 ty = tid >> 5;
    u32 col = ctaid_x() * 32u + tx;
    float acc = 0.0f;
    if (col < K) {
        for (u32 r = ty; r < M; r += 8u) {
            float v = bf2f(x[(u64)r * (u64)K + (u64)col]);
            acc += v * v;
        }
    }
    sm[ty][tx] = acc;
    bar_sync();
    if (ty == 0u && col < K) {
        float s = sm[0][tx] + sm[1][tx] + sm[2][tx] + sm[3][tx]
                + sm[4][tx] + sm[5][tx] + sm[6][tx] + sm[7][tx];
        col_sq[col] += s;
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_col_sqrt_f32(
    const float *__restrict__ col_sq,
    float *__restrict__ col_norm,
    u32 K,
    float eps
) {
    u32 idx = ctaid_x() * 256u + tid_x();
    if (idx < K) {
        col_norm[idx] = sqrt_rn(fmax_f(col_sq[idx], 0.0f) + eps);
    }
}

// ---------------------------------------------------------------------------
// 2. Wanda 2:4 Structured Pruner (exact Ampere mma.sp compressed + metadata)
//    Score: |W_ij| * act_norm[j], smallest-index tie-breaking, ordered i0 < i1.
// ---------------------------------------------------------------------------
template <int IS_FP16>
static __device__ __forceinline__ float qs_abs_w16(u16 h) {
    return fabs_f(IS_FP16 ? f162f(h) : bf2f(h));
}

template <int IS_FP16>
static __device__ __forceinline__ u32 qs_wanda_group4(
    u16 w0, u16 w1, u16 w2, u16 w3,
    f32x4 an, u16 &c0, u16 &c1
) {
    float s0 = qs_abs_w16<IS_FP16>(w0) * an.x;
    float s1 = qs_abs_w16<IS_FP16>(w1) * an.y;
    float s2 = qs_abs_w16<IS_FP16>(w2) * an.z;
    float s3 = qs_abs_w16<IS_FP16>(w3) * an.w;

    u32 b0 = 0u; float m0 = s0;
    if (s1 > m0) { m0 = s1; b0 = 1u; }
    if (s2 > m0) { m0 = s2; b0 = 2u; }
    if (s3 > m0) { m0 = s3; b0 = 3u; }

    u32 b1 = (b0 == 0u) ? 1u : 0u;
    float m1 = -1.0f;
    if (b0 != 0u && s0 > m1) { m1 = s0; b1 = 0u; }
    if (b0 != 1u && s1 > m1) { m1 = s1; b1 = 1u; }
    if (b0 != 2u && s2 > m1) { m1 = s2; b1 = 2u; }
    if (b0 != 3u && s3 > m1) { m1 = s3; b1 = 3u; }

    u32 i0 = (b0 < b1) ? b0 : b1;
    u32 i1 = (b0 < b1) ? b1 : b0;
    c0 = (i0 == 0u) ? w0 : ((i0 == 1u) ? w1 : ((i0 == 2u) ? w2 : w3));
    c1 = (i1 == 0u) ? w0 : ((i1 == 1u) ? w1 : ((i1 == 2u) ? w2 : w3));
    return i0 | (i1 << 2);
}

template <int IS_FP16>
static __device__ __forceinline__ u32 qs_wanda_row16(
    const u16 *__restrict__ row_in,
    const f32x4 *__restrict__ an4,
    u16 *__restrict__ row_out
) {
    u32x4 lo = *(const u32x4 *)row_in;
    u32x4 hi = *(const u32x4 *)(row_in + 8);
    u16 o0, o1, o2, o3, o4, o5, o6, o7;
    u32 n0 = qs_wanda_group4<IS_FP16>((u16)(lo.x & 0xFFFFu), (u16)(lo.x >> 16),
                                      (u16)(lo.y & 0xFFFFu), (u16)(lo.y >> 16), an4[0], o0, o1);
    u32 n1 = qs_wanda_group4<IS_FP16>((u16)(lo.z & 0xFFFFu), (u16)(lo.z >> 16),
                                      (u16)(lo.w & 0xFFFFu), (u16)(lo.w >> 16), an4[1], o2, o3);
    u32 n2 = qs_wanda_group4<IS_FP16>((u16)(hi.x & 0xFFFFu), (u16)(hi.x >> 16),
                                      (u16)(hi.y & 0xFFFFu), (u16)(hi.y >> 16), an4[2], o4, o5);
    u32 n3 = qs_wanda_group4<IS_FP16>((u16)(hi.z & 0xFFFFu), (u16)(hi.z >> 16),
                                      (u16)(hi.w & 0xFFFFu), (u16)(hi.w >> 16), an4[3], o6, o7);
    u32x4 packed;
    packed.x = (u32)o0 | ((u32)o1 << 16);
    packed.y = (u32)o2 | ((u32)o3 << 16);
    packed.z = (u32)o4 | ((u32)o5 << 16);
    packed.w = (u32)o6 | ((u32)o7 << 16);
    *(u32x4 *)row_out = packed;
    return n0 | (n1 << 4) | (n2 << 8) | (n3 << 12);
}

template <int IS_FP16>
static __device__ __forceinline__ void qs_wanda_24_impl(
    const u16 *__restrict__ W_in,
    const float *__restrict__ act_norm,
    u16 *__restrict__ W_comp,
    u32 *__restrict__ W_meta,
    i32 N, i32 K
) {
    u64 idx = (u64)ctaid_x() * (u64)ntid_x() + (u64)tid_x();
    u64 k16_cnt = (u64)(K >> 4);
    u64 npad2 = (u64)(((N + 15) >> 4) << 3);
    u64 total = npad2 * k16_cnt;
    if (idx >= total) return;

    u64 rp = idx / k16_cnt;
    u64 k16 = idx - rp * k16_cnt;
    i32 r0 = (i32)(((rp >> 3) << 4) + (rp & 7u));
    i32 r8 = r0 + 8;
    u64 K_u = (u64)K;
    u64 K2_u = K_u >> 1;
    const f32x4 *an4 = (const f32x4 *)(act_norm + (k16 << 4));

    u32 lo16 = 0x4444u;
    if (r0 < N) {
        lo16 = qs_wanda_row16<IS_FP16>(W_in + (u64)r0 * K_u + (k16 << 4), an4,
                                       W_comp + (u64)r0 * K2_u + (k16 << 3));
    }
    u32 hi16 = 0x4444u;
    if (r8 < N) {
        hi16 = qs_wanda_row16<IS_FP16>(W_in + (u64)r8 * K_u + (k16 << 4), an4,
                                       W_comp + (u64)r8 * K2_u + (k16 << 3));
    }
    W_meta[idx] = lo16 | (hi16 << 16);
}

extern "C" __global__ void __launch_bounds__(256) qs_wanda_24_bf16(
    const u16 *__restrict__ W_in, const float *__restrict__ act_norm,
    u16 *__restrict__ W_comp, u32 *__restrict__ W_meta, i32 N, i32 K
) { qs_wanda_24_impl<0>(W_in, act_norm, W_comp, W_meta, N, K); }

extern "C" __global__ void __launch_bounds__(256) qs_wanda_24_f16(
    const u16 *__restrict__ W_in, const float *__restrict__ act_norm,
    u16 *__restrict__ W_comp, u32 *__restrict__ W_meta, i32 N, i32 K
) { qs_wanda_24_impl<1>(W_in, act_norm, W_comp, W_meta, N, K); }

// ---------------------------------------------------------------------------
// 3. Support-Masked Sparse-LoRA Helpers (100% zero-overhead 2:4 merge!)
// ---------------------------------------------------------------------------
static __device__ __forceinline__ void qs_apply_lora_row16(
    const u16 *__restrict__ base16,
    u16 *__restrict__ out16,
    u32 meta16,
    const u16 *__restrict__ B_row,
    const u16 *__restrict__ A,
    u32 K, u32 R, u32 k0, float scale
) {
    for (u32 g = 0u; g < 4u; ++g) {
        u32 nib = (meta16 >> (g * 4u)) & 0xFu;
        u32 k_a = k0 + g * 4u + (nib & 3u);
        u32 k_b = k0 + g * 4u + ((nib >> 2) & 3u);
        float d0 = 0.0f, d1 = 0.0f;
        for (u32 t = 0u; t < R; ++t) {
            float bv = bf2f(B_row[t]);
            d0 += bv * bf2f(A[(u64)t * (u64)K + (u64)k_a]);
            d1 += bv * bf2f(A[(u64)t * (u64)K + (u64)k_b]);
        }
        out16[g * 2u]      = f2bf(bf2f(base16[g * 2u])      + scale * d0);
        out16[g * 2u + 1u] = f2bf(bf2f(base16[g * 2u + 1u]) + scale * d1);
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_sp24_apply_lora_bf16(
    const u16 *__restrict__ W_base,
    const u32 *__restrict__ W_meta,
    const u16 *__restrict__ A,
    const u16 *__restrict__ B,
    u16 *__restrict__ W_out,
    i32 N, i32 K, i32 R, float scale
) {
    u64 idx = (u64)ctaid_x() * (u64)ntid_x() + (u64)tid_x();
    u64 k16_cnt = (u64)(K >> 4);
    u64 npad2 = (u64)(((N + 15) >> 4) << 3);
    if (idx >= npad2 * k16_cnt) return;

    u64 rp = idx / k16_cnt;
    u64 k16 = idx - rp * k16_cnt;
    i32 r0 = (i32)(((rp >> 3) << 4) + (rp & 7u));
    i32 r8 = r0 + 8;
    u32 meta = W_meta[idx];
    u64 K2 = (u64)(K >> 1);
    u32 k0 = (u32)(k16 << 4);

    if (r0 < N) {
        qs_apply_lora_row16(W_base + (u64)r0 * K2 + (k16 << 3),
                            W_out  + (u64)r0 * K2 + (k16 << 3),
                            meta & 0xFFFFu, B + (u64)r0 * (u64)R, A, (u32)K, (u32)R, k0, scale);
    }
    if (r8 < N) {
        qs_apply_lora_row16(W_base + (u64)r8 * K2 + (k16 << 3),
                            W_out  + (u64)r8 * K2 + (k16 << 3),
                            meta >> 16, B + (u64)r8 * (u64)R, A, (u32)K, (u32)R, k0, scale);
    }
}

template <typename T>
static __device__ __forceinline__ void qs_mask_row16(T *row, u32 meta16) {
    for (u32 g = 0u; g < 4u; ++g) {
        u32 nib = (meta16 >> (g * 4u)) & 0xFu;
        u32 i0 = nib & 3u;
        u32 i1 = (nib >> 2) & 3u;
        u32 base = g * 4u;
        if (0u != i0 && 0u != i1) row[base + 0u] = (T)0;
        if (1u != i0 && 1u != i1) row[base + 1u] = (T)0;
        if (2u != i0 && 2u != i1) row[base + 2u] = (T)0;
        if (3u != i0 && 3u != i1) row[base + 3u] = (T)0;
    }
}

template <typename T>
static __device__ __forceinline__ void qs_sp24_mask_grad_impl(
    const u32 *__restrict__ W_meta, T *__restrict__ G, i32 N, i32 K
) {
    u64 idx = (u64)ctaid_x() * (u64)ntid_x() + (u64)tid_x();
    u64 k16_cnt = (u64)(K >> 4);
    u64 npad2 = (u64)(((N + 15) >> 4) << 3);
    if (idx >= npad2 * k16_cnt) return;

    u64 rp = idx / k16_cnt;
    u64 k16 = idx - rp * k16_cnt;
    i32 r0 = (i32)(((rp >> 3) << 4) + (rp & 7u));
    i32 r8 = r0 + 8;
    u32 meta = W_meta[idx];
    if (r0 < N) qs_mask_row16(G + (u64)r0 * (u64)K + (k16 << 4), meta & 0xFFFFu);
    if (r8 < N) qs_mask_row16(G + (u64)r8 * (u64)K + (k16 << 4), meta >> 16);
}

extern "C" __global__ void __launch_bounds__(256) qs_sp24_mask_grad_bf16(
    const u32 *__restrict__ W_meta, u16 *__restrict__ G, i32 N, i32 K
) { qs_sp24_mask_grad_impl<u16>(W_meta, G, N, K); }

extern "C" __global__ void __launch_bounds__(256) qs_sp24_mask_grad_f32(
    const u32 *__restrict__ W_meta, float *__restrict__ G, i32 N, i32 K
) { qs_sp24_mask_grad_impl<float>(W_meta, G, N, K); }

// ---------------------------------------------------------------------------
// 4. Blocked GPU Cholesky Inverse: U = chol((H + damp * I)^-1)^T (exact GPTQ)
// ---------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256) qs_diag_sum_f32(
    const float *__restrict__ H,
    float *__restrict__ out_sum,
    u32 K
) {
    __shared__ float sm[8];
    u32 tid = tid_x();
    float acc = 0.0f;
    for (u32 i = tid; i < K; i += 256u) {
        float d = H[(u64)i * (u64)K + (u64)i];
        if (d > 0.0f) acc += d;
    }
    acc = warp_sum_f32(acc);
    if ((tid & 31u) == 0u) sm[tid >> 5] = acc;
    bar_sync();
    if (tid == 0u) {
        out_sum[0] = sm[0] + sm[1] + sm[2] + sm[3] + sm[4] + sm[5] + sm[6] + sm[7];
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_hessian_damp_f32(
    const float *__restrict__ H_src,
    float *__restrict__ H_dst,
    const float *__restrict__ diag_sum,
    u32 K,
    float damp_pct
) {
    u64 idx = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    u64 total = (u64)K * (u64)K;
    if (idx >= total) return;
    u32 r = (u32)(idx / (u64)K);
    u32 c = (u32)(idx - (u64)r * (u64)K);
    float mean_d = diag_sum[0] / (float)K;
    float damp = fmax_f(damp_pct * mean_d, 1e-5f);
    float dr = H_src[(u64)r * (u64)K + (u64)r];
    float dc = H_src[(u64)c * (u64)K + (u64)c];
    bool dead_r = !(dr > 0.0f);
    bool dead_c = !(dc > 0.0f);
    float val;
    if (r == c) {
        val = dead_r ? (1.0f + damp) : (dr + damp);
    } else {
        val = (dead_r || dead_c) ? 0.0f : (0.5f * (H_src[idx] + H_src[(u64)c * (u64)K + (u64)r]));
    }
    H_dst[idx] = val;
}

extern "C" __global__ void __launch_bounds__(64) qs_chol_panel_64(
    float *__restrict__ A,
    u32 K,
    u32 k0,
    u32 *__restrict__ err_flag
) {
    __shared__ double sm[64][65];
    u32 tid = tid_x();
    u32 nb = (K - k0 < 64u) ? (K - k0) : 64u;
    if (tid < nb) {
        for (u32 c = 0u; c < nb; ++c) {
            sm[tid][c] = (double)A[(u64)(k0 + tid) * (u64)K + (u64)(k0 + c)];
        }
    }
    bar_sync();

    for (u32 j = 0u; j < nb; ++j) {
        if (tid == 0u) {
            double d = sm[j][j];
            if (!(d > 1e-12)) {
                *err_flag = 1u;
                sm[j][j] = 1e-6;
            } else {
                sm[j][j] = sqrt_rn_d(d);
            }
        }
        bar_sync();
        double diag = sm[j][j];
        if (tid > j && tid < nb) sm[tid][j] /= diag;
        if (tid < j) sm[tid][j] = 0.0;
        bar_sync();
        if (tid > j && tid < nb) {
            double lij = sm[tid][j];
            for (u32 c = j + 1u; c <= tid; ++c) {
                sm[tid][c] -= lij * sm[c][j];
            }
        }
        bar_sync();
    }

    if (tid < nb) {
        for (u32 c = 0u; c < nb; ++c) {
            A[(u64)(k0 + tid) * (u64)K + (u64)(k0 + c)] = (c <= tid) ? (float)sm[tid][c] : 0.0f;
        }
    }
}

extern "C" __global__ void __launch_bounds__(64) qs_chol_trsm_right_64(
    float *__restrict__ A,
    u32 K,
    u32 k0
) {
    __shared__ float L11[64][65];
    __shared__ float rb[64][65];
    u32 tid = tid_x();
    u32 nb = (K - k0 < 64u) ? (K - k0) : 64u;
    if (tid < nb) {
        for (u32 c = 0u; c < nb; ++c) {
            L11[tid][c] = A[(u64)(k0 + tid) * (u64)K + (u64)(k0 + c)];
        }
    }
    bar_sync();

    u32 row = k0 + nb + ctaid_x() * 64u + tid;
    if (row < K) {
        for (u32 c = 0u; c < nb; ++c) {
            float s = A[(u64)row * (u64)K + (u64)(k0 + c)];
            for (u32 p = 0u; p < c; ++p) {
                s -= rb[tid][p] * L11[c][p];
            }
            s = div_rn(s, L11[c][c]);
            rb[tid][c] = s;
            A[(u64)row * (u64)K + (u64)(k0 + c)] = s;
            A[(u64)(k0 + c) * (u64)K + (u64)row] = 0.0f;
        }
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_set_eye_f32(
    float *__restrict__ X,
    u32 K
) {
    u64 idx = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    u64 total = (u64)K * (u64)K;
    if (idx >= total) return;
    u32 r = (u32)(idx / (u64)K);
    u32 c = (u32)(idx - (u64)r * (u64)K);
    X[idx] = (r == c) ? 1.0f : 0.0f;
}

extern "C" __global__ void __launch_bounds__(64) qs_trsm_left_lower_64(
    const float *__restrict__ L,
    float *__restrict__ X,
    u32 K,
    u32 k0
) {
    __shared__ float L11[64][65];
    __shared__ float xb[64][65];
    u32 tid = tid_x();
    u32 nb = (K - k0 < 64u) ? (K - k0) : 64u;
    if (tid < nb) {
        for (u32 c = 0u; c < nb; ++c) {
            L11[tid][c] = L[(u64)(k0 + tid) * (u64)K + (u64)(k0 + c)];
        }
    }
    bar_sync();

    u32 col = ctaid_x() * 64u + tid;
    u32 ncols = k0 + nb;
    if (col < ncols) {
        for (u32 r = 0u; r < nb; ++r) {
            float s = X[(u64)(k0 + r) * (u64)K + (u64)col];
            for (u32 p = 0u; p < r; ++p) {
                s -= L11[r][p] * xb[p][tid];
            }
            s = div_rn(s, L11[r][r]);
            xb[r][tid] = s;
            X[(u64)(k0 + r) * (u64)K + (u64)col] = s;
        }
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_transpose_f32(
    const float *__restrict__ src,
    float *__restrict__ dst,
    u32 K
) {
    __shared__ float tile[32][33];
    u32 tx = tid_x() & 31u;
    u32 ty = tid_x() >> 5;
    u32 x0 = ctaid_x() * 32u + tx;
    u32 y0 = ctaid_y() * 32u;
    for (u32 j = ty; j < 32u; j += 8u) {
        if (x0 < K && y0 + j < K) {
            tile[j][tx] = src[(u64)(y0 + j) * (u64)K + (u64)x0];
        }
    }
    bar_sync();
    u32 ox = ctaid_y() * 32u + tx;
    u32 oy = ctaid_x() * 32u;
    for (u32 j = ty; j < 32u; j += 8u) {
        if (ox < K && oy + j < K) {
            dst[(u64)(oy + j) * (u64)K + (u64)ox] = tile[tx][j];
        }
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_bf16_to_f32(
    const u16 *__restrict__ src,
    float *__restrict__ dst,
    u64 n
) {
    u64 i = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    if (i < n) dst[i] = bf2f(src[i]);
}

// ---------------------------------------------------------------------------
// 5. Hessian-Aware GPTQ Block-128 Quantizer (1 warp = 1 row, 4 cols/lane, 0 spills!)
//    Packs exact W4T_PACK / L3_W4_GEMM symmetric INT4 codes (q + 8 in 0..15).
// ---------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128) qs_gptq_block128(
    const float *__restrict__ W_work,
    const float *__restrict__ U,
    u32 *__restrict__ codes,
    float *__restrict__ scales,
    float *__restrict__ err_blk,
    u32 N,
    u32 K,
    u32 col_off,
    u32 mse_grid
) {
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 row = ctaid_x() * 4u + warp;
    if (row >= N) return;

    u32 col4 = lane << 2;
    const f32x4 *wp = (const f32x4 *)(W_work + (u64)row * (u64)K + (u64)(col_off + col4));
    f32x4 wv = *wp;
    float w0 = wv.x, w1 = wv.y, w2 = wv.z, w3 = wv.w;

    float amax = fmax_f(fmax_f(fabs_f(w0), fabs_f(w1)), fmax_f(fabs_f(w2), fabs_f(w3)));
    amax = warp_max_f32(amax);
    float scale = div_rn(amax, 7.0f);

    if (mse_grid > 0u && amax > 0.0f) {
        u32 g0 = col_off + col4;
        float d0 = U[(u64)(g0 + 0u) * (u64)K + (u64)(g0 + 0u)];
        float d1 = U[(u64)(g0 + 1u) * (u64)K + (u64)(g0 + 1u)];
        float d2 = U[(u64)(g0 + 2u) * (u64)K + (u64)(g0 + 2u)];
        float d3 = U[(u64)(g0 + 3u) * (u64)K + (u64)(g0 + 3u)];
        float iv0 = (d0 > 1e-6f) ? div_rn(1.0f, d0 * d0) : 1.0f;
        float iv1 = (d1 > 1e-6f) ? div_rn(1.0f, d1 * d1) : 1.0f;
        float iv2 = (d2 > 1e-6f) ? div_rn(1.0f, d2 * d2) : 1.0f;
        float iv3 = (d3 > 1e-6f) ? div_rn(1.0f, d3 * d3) : 1.0f;
        float best_err = 3.402823466e38f;
        float best_s = scale;
        for (u32 g = 0u; g <= mse_grid; ++g) {
            float p = 1.0f - 0.025f * (float)g;
            if (p < 0.70f) break;
            float cs = div_rn(amax * p, 7.0f);
            float q0 = fmin_f(fmax_f(rint_f(div_rn(w0, cs)), -8.0f), 7.0f) * cs;
            float q1 = fmin_f(fmax_f(rint_f(div_rn(w1, cs)), -8.0f), 7.0f) * cs;
            float q2 = fmin_f(fmax_f(rint_f(div_rn(w2, cs)), -8.0f), 7.0f) * cs;
            float q3 = fmin_f(fmax_f(rint_f(div_rn(w3, cs)), -8.0f), 7.0f) * cs;
            float e0 = w0 - q0, e1 = w1 - q1, e2 = w2 - q2, e3 = w3 - q3;
            float le = e0 * e0 * iv0 + e1 * e1 * iv1 + e2 * e2 * iv2 + e3 * e3 * iv3;
            float tot = warp_sum_f32(le);
            if (tot < best_err) {
                best_err = tot;
                best_s = cs;
            }
        }
        scale = best_s;
    }

    u32 nib4 = 0u;
    for (u32 j = 0u; j < 128u; ++j) {
        u32 owner = j >> 2;
        u32 sub = j & 3u;
        float err_local = 0.0f;
        if (lane == owner) {
            float wj = (sub == 0u) ? w0 : ((sub == 1u) ? w1 : ((sub == 2u) ? w2 : w3));
            float q = (scale > 0.0f) ? rint_f(div_rn(wj, scale)) : 0.0f;
            q = fmin_f(fmax_f(q, -8.0f), 7.0f);
            u32 code = (u32)((int)q + 8);
            nib4 |= (code << (sub * 4u));
            float dq = q * scale;
            u32 gj = col_off + j;
            float ujj = U[(u64)gj * (u64)K + (u64)gj];
            err_local = (ujj > 1e-12f) ? div_rn(wj - dq, ujj) : 0.0f;
            err_blk[(u64)row * 128ULL + (u64)j] = err_local;
        }
        float err_j = shfl_idx_f32(err_local, owner);
        if (col4 + 3u > j) {
            f32x4 uv = *(const f32x4 *)(U + (u64)(col_off + j) * (u64)K + (u64)(col_off + col4));
            if (col4 + 0u > j) w0 -= err_j * uv.x;
            if (col4 + 1u > j) w1 -= err_j * uv.y;
            if (col4 + 2u > j) w2 -= err_j * uv.z;
            if (col4 + 3u > j) w3 -= err_j * uv.w;
        }
    }

    u32 hi = shfl_xor_u32(nib4, 1u);
    if ((lane & 1u) == 0u) {
        codes[(u64)row * (u64)(K >> 3) + (u64)(col_off >> 3) + (u64)(lane >> 1)] = nib4 | (hi << 16);
    }
    if (lane == 0u) {
        scales[(u64)row * (u64)(K >> 7) + (u64)(col_off >> 7)] = scale;
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_quant_w4_rtn_bf16(
    const u16 *__restrict__ w_in,
    u32 *__restrict__ codes,
    float *__restrict__ scales,
    u32 N,
    u32 K
) {
    u64 warp = ((u64)ctaid_x() * 256ULL + (u64)tid_x()) >> 5;
    u32 lane = tid_x() & 31u;
    u32 groups = K >> 7;
    if (warp >= (u64)N * (u64)groups) return;
    u32 row = (u32)(warp / (u64)groups);
    u32 g = (u32)(warp - (u64)row * (u64)groups);
    u64 base = (u64)row * (u64)K + (u64)g * 128ULL + (u64)(lane << 2);
    u32x2 wv = *(const u32x2 *)(w_in + base);
    float w0 = bf2f((u16)(wv.x & 0xFFFFu));
    float w1 = bf2f((u16)(wv.x >> 16));
    float w2 = bf2f((u16)(wv.y & 0xFFFFu));
    float w3 = bf2f((u16)(wv.y >> 16));
    float amax = fmax_f(fmax_f(fabs_f(w0), fabs_f(w1)), fmax_f(fabs_f(w2), fabs_f(w3)));
    amax = warp_max_f32(amax);
    float scale = div_rn(amax, 7.0f);
    u32 nib4 = 0u;
    if (scale > 0.0f) {
        u32 c0 = (u32)((int)fmin_f(fmax_f(rint_f(div_rn(w0, scale)), -8.0f), 7.0f) + 8);
        u32 c1 = (u32)((int)fmin_f(fmax_f(rint_f(div_rn(w1, scale)), -8.0f), 7.0f) + 8);
        u32 c2 = (u32)((int)fmin_f(fmax_f(rint_f(div_rn(w2, scale)), -8.0f), 7.0f) + 8);
        u32 c3 = (u32)((int)fmin_f(fmax_f(rint_f(div_rn(w3, scale)), -8.0f), 7.0f) + 8);
        nib4 = c0 | (c1 << 4) | (c2 << 8) | (c3 << 12);
    } else {
        nib4 = 0x8888u;
    }
    u32 hi = shfl_xor_u32(nib4, 1u);
    if ((lane & 1u) == 0u) {
        codes[(u64)row * (u64)(K >> 3) + (u64)g * 16ULL + (u64)(lane >> 1)] = nib4 | (hi << 16);
    }
    if (lane == 0u) {
        scales[(u64)row * (u64)groups + (u64)g] = scale;
    }
}

// ---------------------------------------------------------------------------
// 6. AWQ-Scale W4 Kernels (per-channel scale + RMSNorm folding)
// ---------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(256) qs_awq_compute_scales(
    const float *__restrict__ act_norm,
    float *__restrict__ scales_out,
    float *__restrict__ inv_scales_out,
    u32 K,
    float alpha
) {
    __shared__ float sm_min[8];
    __shared__ float sm_max[8];
    u32 tid = tid_x();
    float lmin = 3.402823466e38f;
    float lmax = 0.0f;
    for (u32 i = tid; i < K; i += 256u) {
        float s = pow_f(fmax_f(act_norm[i], 1e-5f), alpha);
        lmin = fmin_f(lmin, s);
        lmax = fmax_f(lmax, s);
    }
    for (u32 m = 16u; m >= 1u; m >>= 1) {
        lmin = fmin_f(lmin, shfl_xor_f32(lmin, m));
        lmax = fmax_f(lmax, shfl_xor_f32(lmax, m));
    }
    if ((tid & 31u) == 0u) { sm_min[tid >> 5] = lmin; sm_max[tid >> 5] = lmax; }
    bar_sync();
    float gmin = fmin_f(fmin_f(fmin_f(sm_min[0], sm_min[1]), fmin_f(sm_min[2], sm_min[3])),
                        fmin_f(fmin_f(sm_min[4], sm_min[5]), fmin_f(sm_min[6], sm_min[7])));
    float gmax = fmax_f(fmax_f(fmax_f(sm_max[0], sm_max[1]), fmax_f(sm_max[2], sm_max[3])),
                        fmax_f(fmax_f(sm_max[4], sm_max[5]), fmax_f(sm_max[6], sm_max[7])));
    float norm_fac = sqrt_rn(fmax_f(gmin * gmax, 1e-12f));
    for (u32 i = tid; i < K; i += 256u) {
        float s = fmin_f(fmax_f(div_rn(pow_f(fmax_f(act_norm[i], 1e-5f), alpha), norm_fac), 0.05f), 20.0f);
        scales_out[i] = s;
        inv_scales_out[i] = div_rn(1.0f, s);
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_awq_apply_weight_bf16(
    const u16 *__restrict__ w_in,
    const float *__restrict__ scales,
    u16 *__restrict__ w_out,
    u32 N,
    u32 K
) {
    u64 idx = (u64)ctaid_x() * 256ULL + (u64)tid_x();
    u64 tot = (u64)N * (u64)K;
    if (idx >= tot) return;
    u32 col = (u32)(idx % (u64)K);
    w_out[idx] = f2bf(bf2f(w_in[idx]) * scales[col]);
}

extern "C" __global__ void __launch_bounds__(256) qs_awq_fold_norm_bf16(
    const u16 *__restrict__ norm_in,
    const float *__restrict__ inv_scales,
    u16 *__restrict__ norm_out,
    u32 K
) {
    u32 idx = ctaid_x() * 256u + tid_x();
    if (idx < K) norm_out[idx] = f2bf(bf2f(norm_in[idx]) * inv_scales[idx]);
}

// ---------------------------------------------------------------------------
// 7. On-GPU OCP MXFP4 (E2M1 + UE8M0 block-32) & NVIDIA NVFP4 Quantizers
// ---------------------------------------------------------------------------
// Exact UE8M0 exponent: smallest 2^(e-127) >= amax / 6.0 so 6*scale >= amax.
static __device__ __forceinline__ u32 qs_amax_to_ue8m0(float amax) {
    if (!(amax > 0.0f)) return 0u;
    float ratio = div_rn(amax, 6.0f);
    u32 bits = f_bits(ratio);
    u32 exp = (bits >> 23) & 0xFFu;
    u32 mant = bits & 0x7FFFFFu;
    if (exp == 0u) return 0u;
    if (mant != 0u) exp += 1u;
    if (exp >= 254u) exp = 254u;
    return exp;
}

extern "C" __global__ void __launch_bounds__(256) qs_quant_mxfp4_bf16(
    const u16 *__restrict__ w_in,
    u8 *__restrict__ blocks,
    u8 *__restrict__ scales,
    u32 N,
    u32 K
) {
    u64 warp = ((u64)ctaid_x() * 256ULL + (u64)tid_x()) >> 5;
    u32 lane = tid_x() & 31u;
    u64 n_blks = (u64)N * (u64)(K >> 5);
    if (warp >= n_blks) return;

    float w = bf2f(w_in[warp * 32ULL + (u64)lane]);
    float amax = warp_max_f32(fabs_f(w));
    u32 ue = qs_amax_to_ue8m0(amax);
    float sc = ue8m0_to_f32(ue);
    u32 nib = (amax > 0.0f && sc > 0.0f) ? f32_to_e2m1(div_rn(w, sc)) : 0u;
    u32 hi = shfl_xor_u32(nib, 1u);
    if ((lane & 1u) == 0u) {
        blocks[warp * 16ULL + (u64)(lane >> 1)] = (u8)(nib | (hi << 4));
    }
    if (lane == 0u) {
        scales[warp] = (u8)ue;
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_tensor_amax_bf16(
    const u16 *__restrict__ w_in,
    u32 *__restrict__ amax_bits,
    u64 n
) {
    u32 tid = tid_x();
    u64 stride = (u64)nctaid_x() * (u64)ntid_x();
    float mx = 0.0f;
    for (u64 i = (u64)ctaid_x() * (u64)ntid_x() + (u64)tid; i < n; i += stride) {
        float v = fabs_f(bf2f(w_in[i]));
        if (v > mx) mx = v;
    }
    mx = warp_max_f32(mx);
    if ((tid & 31u) == 0u && mx > 0.0f) {
        atomic_max_u32(amax_bits, f_bits(mx));
    }
}

extern "C" __global__ void __launch_bounds__(1) qs_nvfp4_set_s2(
    const u32 *__restrict__ amax_bits,
    float *__restrict__ s2_out
) {
    float amax = bits_f(amax_bits[0]);
    s2_out[0] = (amax > 0.0f) ? div_rn(amax, 6.0f * 448.0f) : 1.0f;
}

extern "C" __global__ void __launch_bounds__(256) qs_quant_nvfp4_bf16(
    const u16 *__restrict__ w_in,
    u8 *__restrict__ w_u8,
    u8 *__restrict__ s1_u8,
    const float *__restrict__ s2_f32,
    u32 N,
    u32 K
) {
    u64 hblk = ((u64)ctaid_x() * 256ULL + (u64)tid_x()) >> 4;
    u32 hlane = tid_x() & 15u;
    u64 n_blks = (u64)N * (u64)(K >> 4);
    if (hblk >= n_blks) return;

    float w = bf2f(w_in[hblk * 16ULL + (u64)hlane]);
    float amax = fabs_f(w);
    amax = fmax_f(amax, shfl_xor_f32(amax, 8u));
    amax = fmax_f(amax, shfl_xor_f32(amax, 4u));
    amax = fmax_f(amax, shfl_xor_f32(amax, 2u));
    amax = fmax_f(amax, shfl_xor_f32(amax, 1u));

    float s2 = s2_f32[0];
    u8 s1_b = (amax > 0.0f && s2 > 0.0f) ? f32_to_e4m3(div_rn(amax, 6.0f * s2)) : (u8)0u;
    float eff_sc = e4m3_to_f32((u32)s1_b) * s2;
    u32 nib = (eff_sc > 0.0f) ? f32_to_e2m1(div_rn(w, eff_sc)) : 0u;
    u32 hi = shfl_xor_u32(nib, 1u);
    if ((hlane & 1u) == 0u) {
        w_u8[hblk * 8ULL + (u64)(hlane >> 1)] = (u8)(nib | (hi << 4));
    }
    if (hlane == 0u) {
        s1_u8[hblk] = s1_b;
    }
}

// ---------------------------------------------------------------------------
// 8. Native Dense MXFP4 GEMV (M=1..8) & Tensor Core MMA (M=9..64)
// ---------------------------------------------------------------------------
extern "C" __global__ void __launch_bounds__(128) qs_mxfp4_gemv_m1_bf16(
    const u16 *__restrict__ x,
    const u8 *__restrict__ blocks,
    const u8 *__restrict__ scales,
    const u16 *__restrict__ res,
    u16 *__restrict__ out,
    u32 N,
    u32 K
) {
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 row = ctaid_x() * 4u + warp;
    if (row >= N) return;

    u32 n_blks = K >> 5;
    const u32x4 *w_row = (const u32x4 *)blocks + (u64)row * (u64)n_blks;
    const u8 *s_row = scales + (u64)row * (u64)n_blks;
    const u32x4 *xv = (const u32x4 *)x;

    float acc = 0.0f;
    for (u32 blk = lane; blk < n_blks; blk += 32u) {
        u32x4 wv = ld_cs_v4(w_row + blk);
        float sc = ue8m0_to_f32((u32)s_row[blk]);
        u64 b4 = (u64)blk * 4ULL;
        u32x4 x0 = xv[b4], x1 = xv[b4 + 1ULL], x2 = xv[b4 + 2ULL], x3 = xv[b4 + 3ULL];
        u32 b0, b1, b2, b3;
        e2m1_decode4(wv.x & 0xFFFFu, b0, b1); e2m1_decode4(wv.x >> 16, b2, b3);
        float d = dot_bf2(x0.x, b0) + dot_bf2(x0.y, b1) + dot_bf2(x0.z, b2) + dot_bf2(x0.w, b3);
        e2m1_decode4(wv.y & 0xFFFFu, b0, b1); e2m1_decode4(wv.y >> 16, b2, b3);
        d += dot_bf2(x1.x, b0) + dot_bf2(x1.y, b1) + dot_bf2(x1.z, b2) + dot_bf2(x1.w, b3);
        e2m1_decode4(wv.z & 0xFFFFu, b0, b1); e2m1_decode4(wv.z >> 16, b2, b3);
        d += dot_bf2(x2.x, b0) + dot_bf2(x2.y, b1) + dot_bf2(x2.z, b2) + dot_bf2(x2.w, b3);
        e2m1_decode4(wv.w & 0xFFFFu, b0, b1); e2m1_decode4(wv.w >> 16, b2, b3);
        d += dot_bf2(x3.x, b0) + dot_bf2(x3.y, b1) + dot_bf2(x3.z, b2) + dot_bf2(x3.w, b3);
        acc += d * sc;
    }
    acc = warp_sum_f32(acc);
    if (lane == 0u) {
        if (res) acc += bf2f(res[row]);
        out[row] = f2bf(acc);
    }
}

extern "C" __global__ void __launch_bounds__(128) qs_mxfp4_gemv_m8_bf16(
    const u16 *__restrict__ x,
    const u8 *__restrict__ blocks,
    const u8 *__restrict__ scales,
    const u16 *__restrict__ res,
    u16 *__restrict__ out,
    u32 M,
    u32 N,
    u32 K
) {
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 row = ctaid_x() * 4u + warp;
    if (row >= N) return;

    u32 n_blks = K >> 5;
    const u32x4 *w_row = (const u32x4 *)blocks + (u64)row * (u64)n_blks;
    const u8 *s_row = scales + (u64)row * (u64)n_blks;

    for (u32 m = 0u; m < M; ++m) {
        const u32x4 *xv = (const u32x4 *)(x + (u64)m * (u64)K);
        float acc = 0.0f;
        for (u32 blk = lane; blk < n_blks; blk += 32u) {
            u32x4 wv = ld_cs_v4(w_row + blk);
            float sc = ue8m0_to_f32((u32)s_row[blk]);
            u64 b4 = (u64)blk * 4ULL;
            u32x4 x0 = xv[b4], x1 = xv[b4 + 1ULL], x2 = xv[b4 + 2ULL], x3 = xv[b4 + 3ULL];
            u32 b0, b1, b2, b3;
            e2m1_decode4(wv.x & 0xFFFFu, b0, b1); e2m1_decode4(wv.x >> 16, b2, b3);
            float d = dot_bf2(x0.x, b0) + dot_bf2(x0.y, b1) + dot_bf2(x0.z, b2) + dot_bf2(x0.w, b3);
            e2m1_decode4(wv.y & 0xFFFFu, b0, b1); e2m1_decode4(wv.y >> 16, b2, b3);
            d += dot_bf2(x1.x, b0) + dot_bf2(x1.y, b1) + dot_bf2(x1.z, b2) + dot_bf2(x1.w, b3);
            e2m1_decode4(wv.z & 0xFFFFu, b0, b1); e2m1_decode4(wv.z >> 16, b2, b3);
            d += dot_bf2(x2.x, b0) + dot_bf2(x2.y, b1) + dot_bf2(x2.z, b2) + dot_bf2(x2.w, b3);
            e2m1_decode4(wv.w & 0xFFFFu, b0, b1); e2m1_decode4(wv.w >> 16, b2, b3);
            d += dot_bf2(x3.x, b0) + dot_bf2(x3.y, b1) + dot_bf2(x3.z, b2) + dot_bf2(x3.w, b3);
            acc += d * sc;
        }
        acc = warp_sum_f32(acc);
        if (lane == 0u) {
            u64 off = (u64)m * (u64)N + (u64)row;
            if (res) acc += bf2f(res[off]);
            out[off] = f2bf(acc);
        }
    }
}

template <int MT>
static __device__ __forceinline__ void qs_mxfp4_gemm_mma_body(
    u16 *xs,
    const u16 *__restrict__ x,
    const u8 *__restrict__ blocks,
    const u8 *__restrict__ scales,
    const u16 *__restrict__ res,
    u16 *__restrict__ out,
    u32 M, u32 N, u32 K
) {
    constexpr int BM = MT * 16;
    constexpr int XLD = 72;

    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u32 group = lane >> 2;
    u32 lane4 = lane & 3u;

    u32 n_cta = ctaid_x() * 32u;
    u32 m_cta = ctaid_y() * (u32)BM;
    u32 n_warp = n_cta + warp * 8u;
    u32 w_row = n_warp + group;
    bool w_ok = w_row < N;

    float acc[MT][4];
    #pragma unroll
    for (int t = 0; t < MT; ++t) {
        acc[t][0] = 0.0f; acc[t][1] = 0.0f; acc[t][2] = 0.0f; acc[t][3] = 0.0f;
    }

    u32 k_half = K >> 1;
    u32 k_blk32 = K >> 5;
    u32 ldm_row = lane & 15u;
    u32 ldm_col = (lane >> 4) << 3;

    for (u32 kb = 0u; kb < K; kb += 64u) {
        #pragma unroll
        for (int t = 0; t < MT; ++t) {
            u32 idx = (u32)t * 128u + tid;
            u32 r = idx >> 3;
            u32 c8 = (idx & 7u) << 3;
            u32 gm = m_cta + r;
            u32x4 v = {0u, 0u, 0u, 0u};
            if (gm < M) v = *(const u32x4 *)(x + (u64)gm * (u64)K + (u64)(kb + c8));
            *(u32x4 *)(xs + r * XLD + c8) = v;
        }
        bar_sync();

        u32 my_lo = 0u, my_hi = 0u, sc2 = 0u;
        if (w_ok) {
            const u32x2 *wp = (const u32x2 *)(blocks + (u64)w_row * (u64)k_half + (u64)(kb >> 1)) + lane4;
            u32x2 wb = *wp;
            my_lo = wb.x;
            my_hi = wb.y;
            if (lane4 == 0u) {
                const u8 *sp = scales + (u64)w_row * (u64)k_blk32 + (u64)(kb >> 5);
                sc2 = (u32)sp[0] | ((u32)sp[1] << 8);
            }
        }

        #pragma unroll
        for (u32 b = 0u; b < 4u; ++b) {
            u32 src_lane = (group << 2) | b;
            u32 blk_lo = shfl_idx_u32(my_lo, src_lane);
            u32 blk_hi = shfl_idx_u32(my_hi, src_lane);
            u32 b0 = e2m1_decode2((blk_lo >> (lane4 * 8u)) & 0xFFu);
            u32 b1 = e2m1_decode2((blk_hi >> (lane4 * 8u)) & 0xFFu);

            float sc_row = (lane4 == 0u) ? ue8m0_to_f32((sc2 >> ((b >> 1) * 8u)) & 0xFFu) : 0.0f;
            float s_even = shfl_idx_f32(sc_row, (lane4 * 2u) * 4u);
            float s_odd  = shfl_idx_f32(sc_row, (lane4 * 2u + 1u) * 4u);

            #pragma unroll
            for (int t = 0; t < MT; ++t) {
                u32 a0, a1, a2, a3;
                u32 addr = smem_addr(xs + (u32)(t * 16 + ldm_row) * XLD + b * 16u + ldm_col);
                ldsm_x4(addr, a0, a1, a2, a3);
                float tmp[4] = {0.0f, 0.0f, 0.0f, 0.0f};
                mma_bf16(tmp, a0, a1, a2, a3, b0, b1);
                acc[t][0] += tmp[0] * s_even;
                acc[t][1] += tmp[1] * s_odd;
                acc[t][2] += tmp[2] * s_even;
                acc[t][3] += tmp[3] * s_odd;
            }
        }
        bar_sync();
    }

    u32 col0 = n_warp + lane4 * 2u;
    u32 col1 = col0 + 1u;
    #pragma unroll
    for (int t = 0; t < MT; ++t) {
        u32 r0 = m_cta + (u32)(t * 16) + group;
        u32 r1 = r0 + 8u;
        if (r0 < M) {
            if (col0 < N) {
                u64 o = (u64)r0 * (u64)N + (u64)col0;
                float v = acc[t][0] + (res ? bf2f(res[o]) : 0.0f);
                out[o] = f2bf(v);
            }
            if (col1 < N) {
                u64 o = (u64)r0 * (u64)N + (u64)col1;
                float v = acc[t][1] + (res ? bf2f(res[o]) : 0.0f);
                out[o] = f2bf(v);
            }
        }
        if (r1 < M) {
            if (col0 < N) {
                u64 o = (u64)r1 * (u64)N + (u64)col0;
                float v = acc[t][2] + (res ? bf2f(res[o]) : 0.0f);
                out[o] = f2bf(v);
            }
            if (col1 < N) {
                u64 o = (u64)r1 * (u64)N + (u64)col1;
                float v = acc[t][3] + (res ? bf2f(res[o]) : 0.0f);
                out[o] = f2bf(v);
            }
        }
    }
}

extern "C" __global__ void __launch_bounds__(128) qs_mxfp4_gemm_m16_bf16(
    const u16 *__restrict__ x, const u8 *__restrict__ blocks, const u8 *__restrict__ scales,
    const u16 *__restrict__ res, u16 *__restrict__ out, u32 M, u32 N, u32 K
) {
    __shared__ u16 xs[16 * 72];
    qs_mxfp4_gemm_mma_body<1>(xs, x, blocks, scales, res, out, M, N, K);
}

extern "C" __global__ void __launch_bounds__(128) qs_mxfp4_gemm_m32_bf16(
    const u16 *__restrict__ x, const u8 *__restrict__ blocks, const u8 *__restrict__ scales,
    const u16 *__restrict__ res, u16 *__restrict__ out, u32 M, u32 N, u32 K
) {
    __shared__ u16 xs[32 * 72];
    qs_mxfp4_gemm_mma_body<2>(xs, x, blocks, scales, res, out, M, N, K);
}

// ---------------------------------------------------------------------------
// 9. On-GPU Exact Logit Evaluation (NLL, KL, Top-1, Top-5) & KL-Distill Bwd
// ---------------------------------------------------------------------------
static __device__ __forceinline__ float qs_ld_logit(const void *p, u64 idx, u32 is_f32) {
    return is_f32 ? ((const float *)p)[idx] : bf2f(((const u16 *)p)[idx]);
}

extern "C" __global__ void qs_eval_logits(
    const void *__restrict__ ref_log,
    const void *__restrict__ cand_log,
    const i32 *__restrict__ targets,
    float *__restrict__ out_metrics,
    u32 T, u32 V, u32 ref_f32, u32 cand_f32
) {
    __shared__ float sm_rmax[8], sm_cmax[8], sm_rsum[8], sm_csum[8], sm_kl[8];
    __shared__ u32 sm_rarg[8], sm_carg[8], sm_rank[8];

    u32 t = ctaid_x();
    if (t >= T) return;
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u64 base = (u64)t * (u64)V;

    float rmax = -3.402823466e38f, cmax = -3.402823466e38f;
    u32 rarg = 0u, carg = 0u;
    for (u32 v = tid; v < V; v += 256u) {
        float rv = qs_ld_logit(ref_log, base + v, ref_f32);
        float cv = qs_ld_logit(cand_log, base + v, cand_f32);
        if (rv > rmax) { rmax = rv; rarg = v; }
        if (cv > cmax) { cmax = cv; carg = v; }
    }
    for (u32 m = 16u; m >= 1u; m >>= 1) {
        float orv = shfl_xor_f32(rmax, m); u32 ora = shfl_xor_u32(rarg, m);
        if (orv > rmax || (orv == rmax && ora < rarg)) { rmax = orv; rarg = ora; }
        float ocv = shfl_xor_f32(cmax, m); u32 oca = shfl_xor_u32(carg, m);
        if (ocv > cmax || (ocv == cmax && oca < carg)) { cmax = ocv; carg = oca; }
    }
    if (lane == 0u) {
        sm_rmax[warp] = rmax; sm_rarg[warp] = rarg;
        sm_cmax[warp] = cmax; sm_carg[warp] = carg;
    }
    bar_sync();
    if (tid == 0u) {
        float rm = sm_rmax[0], cm = sm_cmax[0];
        u32 ra = sm_rarg[0], ca = sm_carg[0];
        for (u32 w = 1u; w < 8u; ++w) {
            if (sm_rmax[w] > rm || (sm_rmax[w] == rm && sm_rarg[w] < ra)) { rm = sm_rmax[w]; ra = sm_rarg[w]; }
            if (sm_cmax[w] > cm || (sm_cmax[w] == cm && sm_carg[w] < ca)) { cm = sm_cmax[w]; ca = sm_carg[w]; }
        }
        sm_rmax[0] = rm; sm_rarg[0] = ra;
        sm_cmax[0] = cm; sm_carg[0] = ca;
    }
    bar_sync();
    rmax = sm_rmax[0]; rarg = sm_rarg[0];
    cmax = sm_cmax[0]; carg = sm_carg[0];
    float c_at_rarg = qs_ld_logit(cand_log, base + rarg, cand_f32);

    float rsum = 0.0f, csum = 0.0f;
    u32 better = 0u;
    for (u32 v = tid; v < V; v += 256u) {
        float rv = qs_ld_logit(ref_log, base + v, ref_f32);
        float cv = qs_ld_logit(cand_log, base + v, cand_f32);
        rsum += exp_f(rv - rmax);
        csum += exp_f(cv - cmax);
        if (cv > c_at_rarg || (cv == c_at_rarg && v < rarg)) better += 1u;
    }
    rsum = warp_sum_f32(rsum);
    csum = warp_sum_f32(csum);
    for (u32 m = 16u; m >= 1u; m >>= 1) better += shfl_xor_u32(better, m);
    if (lane == 0u) { sm_rsum[warp] = rsum; sm_csum[warp] = csum; sm_rank[warp] = better; }
    bar_sync();
    if (tid == 0u) {
        float rs = 0.0f, cs = 0.0f; u32 rk = 0u;
        for (u32 w = 0u; w < 8u; ++w) { rs += sm_rsum[w]; cs += sm_csum[w]; rk += sm_rank[w]; }
        sm_rsum[0] = rs; sm_csum[0] = cs; sm_rank[0] = rk;
    }
    bar_sync();
    float lse_r = rmax + log_f(sm_rsum[0]);
    float lse_c = cmax + log_f(sm_csum[0]);
    float inv_rs = div_rn(1.0f, sm_rsum[0]);

    float kl = 0.0f;
    for (u32 v = tid; v < V; v += 256u) {
        float rv = qs_ld_logit(ref_log, base + v, ref_f32);
        float cv = qs_ld_logit(cand_log, base + v, cand_f32);
        float pr = exp_f(rv - rmax) * inv_rs;
        kl += pr * ((rv - lse_r) - (cv - lse_c));
    }
    kl = warp_sum_f32(kl);
    if (lane == 0u) sm_kl[warp] = kl;
    bar_sync();
    if (tid == 0u) {
        float tot_kl = 0.0f;
        for (u32 w = 0u; w < 8u; ++w) tot_kl += sm_kl[w];
        i32 tgt = targets[t];
        float nll = (tgt >= 0 && (u32)tgt < V) ? (lse_c - qs_ld_logit(cand_log, base + (u32)tgt, cand_f32)) : 0.0f;
        out_metrics[t * 4u + 0u] = nll;
        out_metrics[t * 4u + 1u] = fmax_f(tot_kl, 0.0f);
        out_metrics[t * 4u + 2u] = (carg == rarg) ? 1.0f : 0.0f;
        out_metrics[t * 4u + 3u] = (sm_rank[0] < 5u) ? 1.0f : 0.0f;
    }
}

extern "C" __global__ void __launch_bounds__(256) qs_kl_distill_bwd(
    const void *__restrict__ stu_log,
    const void *__restrict__ tea_log,
    const i32 *__restrict__ targets,
    void *__restrict__ d_log,
    float *__restrict__ out_loss,
    u32 T, u32 V, u32 stu_f32, u32 tea_f32, u32 d_f32,
    float kl_w, float inv_tvalid
) {
    __shared__ float sm_smax[8], sm_tmax[8], sm_ssum[8], sm_tsum[8], sm_kl[8];
    u32 t = ctaid_x();
    if (t >= T) return;
    u32 tid = tid_x();
    u32 warp = tid >> 5;
    u32 lane = tid & 31u;
    u64 base = (u64)t * (u64)V;
    i32 tgt = targets[t];
    if (tgt < 0 || (u32)tgt >= V) {
        for (u32 v = tid; v < V; v += 256u) {
            if (d_f32) ((float *)d_log)[base + v] = 0.0f;
            else ((u16 *)d_log)[base + v] = (u16)0u;
        }
        if (tid == 0u) out_loss[t] = 0.0f;
        return;
    }

    float smax = -3.402823466e38f, tmax = -3.402823466e38f;
    for (u32 v = tid; v < V; v += 256u) {
        smax = fmax_f(smax, qs_ld_logit(stu_log, base + v, stu_f32));
        tmax = fmax_f(tmax, qs_ld_logit(tea_log, base + v, tea_f32));
    }
    smax = warp_max_f32(smax);
    tmax = warp_max_f32(tmax);
    if (lane == 0u) { sm_smax[warp] = smax; sm_tmax[warp] = tmax; }
    bar_sync();
    if (tid == 0u) {
        float sm = sm_smax[0], tm = sm_tmax[0];
        for (u32 w = 1u; w < 8u; ++w) { sm = fmax_f(sm, sm_smax[w]); tm = fmax_f(tm, sm_tmax[w]); }
        sm_smax[0] = sm; sm_tmax[0] = tm;
    }
    bar_sync();
    smax = sm_smax[0]; tmax = sm_tmax[0];

    float ssum = 0.0f, tsum = 0.0f;
    for (u32 v = tid; v < V; v += 256u) {
        ssum += exp_f(qs_ld_logit(stu_log, base + v, stu_f32) - smax);
        tsum += exp_f(qs_ld_logit(tea_log, base + v, tea_f32) - tmax);
    }
    ssum = warp_sum_f32(ssum);
    tsum = warp_sum_f32(tsum);
    if (lane == 0u) { sm_ssum[warp] = ssum; sm_tsum[warp] = tsum; }
    bar_sync();
    if (tid == 0u) {
        float ss = 0.0f, ts = 0.0f;
        for (u32 w = 0u; w < 8u; ++w) { ss += sm_ssum[w]; ts += sm_tsum[w]; }
        sm_ssum[0] = ss; sm_tsum[0] = ts;
    }
    bar_sync();
    float inv_ss = div_rn(1.0f, sm_ssum[0]);
    float inv_ts = div_rn(1.0f, sm_tsum[0]);
    float lse_s = smax + log_f(sm_ssum[0]);
    float lse_t = tmax + log_f(sm_tsum[0]);
    float ce_w = 1.0f - kl_w;
    float stu_tgt_val = (tid == 0u) ? qs_ld_logit(stu_log, base + (u32)tgt, stu_f32) : 0.0f;
    bar_sync();

    float kl = 0.0f;
    for (u32 v = tid; v < V; v += 256u) {
        float sv = qs_ld_logit(stu_log, base + v, stu_f32);
        float tv = qs_ld_logit(tea_log, base + v, tea_f32);
        float ps = exp_f(sv - smax) * inv_ss;
        float pt = exp_f(tv - tmax) * inv_ts;
        kl += pt * ((tv - lse_t) - (sv - lse_s));
        float g = (ps - kl_w * pt - ((v == (u32)tgt) ? ce_w : 0.0f)) * inv_tvalid;
        if (d_f32) ((float *)d_log)[base + v] = g;
        else ((u16 *)d_log)[base + v] = f2bf(g);
    }
    kl = warp_sum_f32(kl);
    if (lane == 0u) sm_kl[warp] = kl;
    bar_sync();
    if (tid == 0u) {
        float tot_kl = 0.0f;
        for (u32 w = 0u; w < 8u; ++w) tot_kl += sm_kl[w];
        float ce = lse_s - stu_tgt_val;
        out_loss[t] = kl_w * fmax_f(tot_kl, 0.0f) + ce_w * ce;
    }
}
#endif

static const char RT_QS_PTX[] =
    ".version 7.0\n"
    ".target sm_80\n"
    ".address_size 64\n"
    ".visible .entry qs_accum_l2_sq_bf16(\n"
    "  .param .u64 qs_accum_l2_sq_bf16_param_0,\n"
    "  .param .u64 qs_accum_l2_sq_bf16_param_1,\n"
    "  .param .u32 qs_accum_l2_sq_bf16_param_2,\n"
    "  .param .u32 qs_accum_l2_sq_bf16_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<26>;\n"
    "  .reg .b32   %r<21>;\n"
    "  .reg .b64   %rd<14>;\n"
    "  .shared .align 4 .b8 _ZZ19qs_accum_l2_sq_bf16E2sm[1024];\n"
    "  ld.param.u64   %rd4, [qs_accum_l2_sq_bf16_param_0];\n"
    "  ld.param.u64   %rd5, [qs_accum_l2_sq_bf16_param_1];\n"
    "  ld.param.u32   %r6, [qs_accum_l2_sq_bf16_param_2];\n"
    "  ld.param.u32   %r7, [qs_accum_l2_sq_bf16_param_3];\n"
    "  mov.u32 %r8, %tid.x;\n"
    "  and.b32    %r1, %r8, 31;\n"
    "  shr.u32   %r2, %r8, 5;\n"
    "  mov.u32 %r9, %ctaid.x;\n"
    "  bfi.b32   %r3, %r9, %r1, 5, 27;\n"
    "  setp.ge.u32   %p1, %r3, %r7;\n"
    "  setp.ge.u32   %p2, %r2, %r6;\n"
    "  mov.f32   %f25, 0f00000000;\n"
    "  or.pred    %p3, %p1, %p2;\n"
    "  @%p3 bra   $L__BB0_3;\n"
    "  cvt.u64.u32   %rd1, %r7;\n"
    "  cvt.u64.u32   %rd2, %r3;\n"
    "  cvta.to.global.u64   %rd3, %rd4;\n"
    "  mov.f32   %f25, 0f00000000;\n"
    "  mov.u32   %r20, %r2;\n"
    "$L__BB0_2:\n"
    "  cvt.u64.u32   %rd6, %r20;\n"
    "  mul.lo.s64   %rd7, %rd6, %rd1;\n"
    "  add.s64   %rd8, %rd7, %rd2;\n"
    "  shl.b64   %rd9, %rd8, 1;\n"
    "  add.s64   %rd10, %rd3, %rd9;\n"
    "  ld.global.nc.u16   %rs1, [%rd10];\n"
    "  cvt.u32.u16   %r11, %rs1;\n"
    "  shl.b32   %r10, %r11, 16;\n"
    "  mov.b32 %f6, %r10;\n"
    "  fma.rn.f32   %f25, %f6, %f6, %f25;\n"
    "  add.s32   %r20, %r20, 8;\n"
    "  setp.lt.u32   %p4, %r20, %r6;\n"
    "  @%p4 bra   $L__BB0_2;\n"
    "$L__BB0_3:\n"
    "  shl.b32   %r12, %r2, 7;\n"
    "  mov.u32   %r13, _ZZ19qs_accum_l2_sq_bf16E2sm;\n"
    "  add.s32   %r14, %r13, %r12;\n"
    "  shl.b32   %r15, %r1, 2;\n"
    "  add.s32   %r16, %r14, %r15;\n"
    "  st.shared.f32   [%r16], %f25;\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p5, %r2, 0;\n"
    "  or.pred    %p7, %p5, %p1;\n"
    "  @%p7 bra   $L__BB0_5;\n"
    "  add.s32   %r19, %r13, %r15;\n"
    "  ld.shared.f32   %f7, [%r19+128];\n"
    "  ld.shared.f32   %f8, [%r19];\n"
    "  add.f32   %f9, %f8, %f7;\n"
    "  ld.shared.f32   %f10, [%r19+256];\n"
    "  add.f32   %f11, %f9, %f10;\n"
    "  ld.shared.f32   %f12, [%r19+384];\n"
    "  add.f32   %f13, %f11, %f12;\n"
    "  ld.shared.f32   %f14, [%r19+512];\n"
    "  add.f32   %f15, %f13, %f14;\n"
    "  ld.shared.f32   %f16, [%r19+640];\n"
    "  add.f32   %f17, %f15, %f16;\n"
    "  ld.shared.f32   %f18, [%r19+768];\n"
    "  add.f32   %f19, %f17, %f18;\n"
    "  ld.shared.f32   %f20, [%r19+896];\n"
    "  add.f32   %f21, %f19, %f20;\n"
    "  cvta.to.global.u64   %rd11, %rd5;\n"
    "  mul.wide.u32   %rd12, %r3, 4;\n"
    "  add.s64   %rd13, %rd11, %rd12;\n"
    "  ld.global.f32   %f22, [%rd13];\n"
    "  add.f32   %f23, %f22, %f21;\n"
    "  st.global.f32   [%rd13], %f23;\n"
    "$L__BB0_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_col_sqrt_f32(\n"
    "  .param .u64 qs_col_sqrt_f32_param_0,\n"
    "  .param .u64 qs_col_sqrt_f32_param_1,\n"
    "  .param .u32 qs_col_sqrt_f32_param_2,\n"
    "  .param .f32 qs_col_sqrt_f32_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .f32   %f<7>;\n"
    "  .reg .b32   %r<6>;\n"
    "  .reg .b64   %rd<8>;\n"
    "  ld.param.u64   %rd1, [qs_col_sqrt_f32_param_0];\n"
    "  ld.param.u64   %rd2, [qs_col_sqrt_f32_param_1];\n"
    "  ld.param.u32   %r4, [qs_col_sqrt_f32_param_2];\n"
    "  ld.param.f32   %f1, [qs_col_sqrt_f32_param_3];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  shl.b32   %r5, %r2, 8;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  add.s32   %r1, %r5, %r3;\n"
    "  setp.ge.u32   %p1, %r1, %r4;\n"
    "  @%p1 bra   $L__BB1_2;\n"
    "  cvta.to.global.u64   %rd3, %rd1;\n"
    "  mul.wide.u32   %rd4, %r1, 4;\n"
    "  add.s64   %rd5, %rd3, %rd4;\n"
    "  ld.global.nc.f32   %f3, [%rd5];\n"
    "  mov.f32   %f4, 0f00000000;\n"
    "  max.f32 %f2, %f3, %f4;\n"
    "  add.f32   %f6, %f2, %f1;\n"
    "  sqrt.rn.f32 %f5, %f6;\n"
    "  cvta.to.global.u64   %rd6, %rd2;\n"
    "  add.s64   %rd7, %rd6, %rd4;\n"
    "  st.global.f32   [%rd7], %f5;\n"
    "$L__BB1_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_wanda_24_bf16(\n"
    "  .param .u64 qs_wanda_24_bf16_param_0,\n"
    "  .param .u64 qs_wanda_24_bf16_param_1,\n"
    "  .param .u64 qs_wanda_24_bf16_param_2,\n"
    "  .param .u64 qs_wanda_24_bf16_param_3,\n"
    "  .param .u32 qs_wanda_24_bf16_param_4,\n"
    "  .param .u32 qs_wanda_24_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<189>;\n"
    "  .reg .f32   %f<233>;\n"
    "  .reg .b32   %r<259>;\n"
    "  .reg .b64   %rd<52>;\n"
    "  ld.param.u64   %rd16, [qs_wanda_24_bf16_param_0];\n"
    "  ld.param.u64   %rd14, [qs_wanda_24_bf16_param_1];\n"
    "  ld.param.u64   %rd17, [qs_wanda_24_bf16_param_2];\n"
    "  ld.param.u64   %rd15, [qs_wanda_24_bf16_param_3];\n"
    "  ld.param.u32   %r6, [qs_wanda_24_bf16_param_4];\n"
    "  ld.param.u32   %r7, [qs_wanda_24_bf16_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd17;\n"
    "  cvta.to.global.u64   %rd2, %rd16;\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  mov.u32 %r9, %ntid.x;\n"
    "  mul.wide.u32   %rd18, %r9, %r8;\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  cvt.u64.u32   %rd19, %r10;\n"
    "  add.s64   %rd3, %rd18, %rd19;\n"
    "  shr.s32   %r11, %r7, 4;\n"
    "  cvt.s64.s32   %rd4, %r11;\n"
    "  add.s32   %r12, %r6, 15;\n"
    "  shr.s32   %r13, %r12, 4;\n"
    "  shl.b32   %r14, %r13, 3;\n"
    "  mul.wide.s32   %rd20, %r14, %r11;\n"
    "  setp.ge.u64   %p1, %rd3, %rd20;\n"
    "  @%p1 bra   $L__BB2_9;\n"
    "  or.b64    %rd21, %rd3, %rd4;\n"
    "  and.b64    %rd22, %rd21, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd22, 0;\n"
    "  @%p2 bra   $L__BB2_3;\n"
    "  div.u64   %rd51, %rd3, %rd4;\n"
    "  bra.uni   $L__BB2_4;\n"
    "$L__BB2_3:\n"
    "  cvt.u32.u64   %r15, %rd4;\n"
    "  cvt.u32.u64   %r16, %rd3;\n"
    "  div.u32   %r17, %r16, %r15;\n"
    "  cvt.u64.u32   %rd51, %r17;\n"
    "$L__BB2_4:\n"
    "  mul.lo.s64   %rd23, %rd51, %rd4;\n"
    "  sub.s64   %rd8, %rd3, %rd23;\n"
    "  shr.u64   %rd24, %rd51, 3;\n"
    "  and.b64    %rd25, %rd51, 7;\n"
    "  bfi.b64   %rd9, %rd24, %rd25, 4, 60;\n"
    "  cvt.u32.u64   %r19, %rd9;\n"
    "  add.s32   %r1, %r19, 8;\n"
    "  cvt.s64.s32   %rd10, %r7;\n"
    "  shr.u64   %rd11, %rd10, 1;\n"
    "  shl.b64   %rd12, %rd8, 4;\n"
    "  cvta.to.global.u64   %rd26, %rd14;\n"
    "  shl.b64   %rd27, %rd8, 6;\n"
    "  add.s64   %rd13, %rd26, %rd27;\n"
    "  setp.ge.s32   %p3, %r19, %r6;\n"
    "  mov.u32   %r257, 17476;\n"
    "  @%p3 bra   $L__BB2_6;\n"
    "  cvt.s64.s32   %rd28, %rd9;\n"
    "  mul.lo.s64   %rd29, %rd28, %rd10;\n"
    "  add.s64   %rd30, %rd29, %rd12;\n"
    "  shl.b64   %rd31, %rd30, 1;\n"
    "  add.s64   %rd32, %rd2, %rd31;\n"
    "  mul.lo.s64   %rd33, %rd28, %rd11;\n"
    "  shl.b64   %rd34, %rd8, 3;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd1, %rd36;\n"
    "  ld.global.nc.v4.u32   {%r36, %r37, %r38, %r39}, [%rd32];\n"
    "  ld.global.nc.v4.u32   {%r40, %r41, %r42, %r43}, [%rd32+16];\n"
    "  shr.u32   %r45, %r36, 16;\n"
    "  shr.u32   %r47, %r37, 16;\n"
    "  ld.global.nc.v4.f32   {%f49, %f50, %f51, %f52}, [%rd13];\n"
    "  shl.b32   %r20, %r36, 16;\n"
    "  mov.b32 %f1, %r20;\n"
    "  abs.f32 %f2, %f1;\n"
    "  mul.f32   %f57, %f49, %f2;\n"
    "  and.b32    %r21, %r36, -65536;\n"
    "  mov.b32 %f4, %r21;\n"
    "  abs.f32 %f5, %f4;\n"
    "  mul.f32   %f58, %f50, %f5;\n"
    "  shl.b32   %r22, %r37, 16;\n"
    "  mov.b32 %f7, %r22;\n"
    "  abs.f32 %f8, %f7;\n"
    "  mul.f32   %f59, %f51, %f8;\n"
    "  and.b32    %r23, %r37, -65536;\n"
    "  mov.b32 %f10, %r23;\n"
    "  abs.f32 %f11, %f10;\n"
    "  mul.f32   %f60, %f52, %f11;\n"
    "  setp.gt.f32   %p4, %f58, %f57;\n"
    "  selp.u32   %r48, 1, 0, %p4;\n"
    "  selp.f32   %f61, %f58, %f57, %p4;\n"
    "  setp.gt.f32   %p5, %f59, %f61;\n"
    "  selp.b32   %r49, 2, %r48, %p5;\n"
    "  selp.f32   %f62, %f59, %f61, %p5;\n"
    "  setp.gt.f32   %p6, %f60, %f62;\n"
    "  selp.b32   %r50, 3, %r49, %p6;\n"
    "  setp.eq.s32   %p7, %r50, 0;\n"
    "  setp.ne.s32   %p8, %r50, 0;\n"
    "  setp.gt.f32   %p9, %f57, 0fBF800000;\n"
    "  and.pred    %p10, %p9, %p8;\n"
    "  selp.f32   %f63, %f57, 0fBF800000, %p10;\n"
    "  setp.ne.s32   %p11, %r50, 1;\n"
    "  setp.gt.f32   %p12, %f58, %f63;\n"
    "  and.pred    %p13, %p11, %p12;\n"
    "  or.pred    %p14, %p7, %p13;\n"
    "  selp.u32   %r51, 1, 0, %p14;\n"
    "  selp.f32   %f64, %f58, %f63, %p13;\n"
    "  setp.ne.s32   %p15, %r50, 2;\n"
    "  setp.gt.f32   %p16, %f59, %f64;\n"
    "  and.pred    %p17, %p15, %p16;\n"
    "  selp.b32   %r52, 2, %r51, %p17;\n"
    "  selp.f32   %f65, %f59, %f64, %p17;\n"
    "  setp.ne.s32   %p18, %r50, 3;\n"
    "  setp.gt.f32   %p19, %f60, %f65;\n"
    "  and.pred    %p20, %p18, %p19;\n"
    "  selp.b32   %r53, 3, %r52, %p20;\n"
    "  min.u32   %r54, %r50, %r53;\n"
    "  max.u32   %r55, %r50, %r53;\n"
    "  setp.eq.s32   %p21, %r54, 0;\n"
    "  setp.eq.s32   %p22, %r54, 1;\n"
    "  setp.eq.s32   %p23, %r54, 2;\n"
    "  selp.b32   %r56, %r37, %r47, %p23;\n"
    "  selp.b32   %r57, %r45, %r56, %p22;\n"
    "  selp.b32   %r58, %r36, %r57, %p21;\n"
    "  setp.eq.s32   %p24, %r55, 0;\n"
    "  setp.eq.s32   %p25, %r55, 1;\n"
    "  setp.eq.s32   %p26, %r55, 2;\n"
    "  selp.b32   %r59, %r37, %r47, %p26;\n"
    "  selp.b32   %r60, %r45, %r59, %p25;\n"
    "  shl.b32   %r61, %r55, 2;\n"
    "  or.b32    %r62, %r61, %r54;\n"
    "  shr.u32   %r64, %r38, 16;\n"
    "  shr.u32   %r66, %r39, 16;\n"
    "  ld.global.nc.v4.f32   {%f66, %f67, %f68, %f69}, [%rd13+16];\n"
    "  shl.b32   %r24, %r38, 16;\n"
    "  mov.b32 %f13, %r24;\n"
    "  abs.f32 %f14, %f13;\n"
    "  mul.f32   %f74, %f66, %f14;\n"
    "  and.b32    %r25, %r38, -65536;\n"
    "  mov.b32 %f16, %r25;\n"
    "  abs.f32 %f17, %f16;\n"
    "  mul.f32   %f75, %f67, %f17;\n"
    "  shl.b32   %r26, %r39, 16;\n"
    "  mov.b32 %f19, %r26;\n"
    "  abs.f32 %f20, %f19;\n"
    "  mul.f32   %f76, %f68, %f20;\n"
    "  and.b32    %r27, %r39, -65536;\n"
    "  mov.b32 %f22, %r27;\n"
    "  abs.f32 %f23, %f22;\n"
    "  mul.f32   %f77, %f69, %f23;\n"
    "  setp.gt.f32   %p27, %f75, %f74;\n"
    "  selp.u32   %r67, 1, 0, %p27;\n"
    "  selp.f32   %f78, %f75, %f74, %p27;\n"
    "  setp.gt.f32   %p28, %f76, %f78;\n"
    "  selp.b32   %r68, 2, %r67, %p28;\n"
    "  selp.f32   %f79, %f76, %f78, %p28;\n"
    "  setp.gt.f32   %p29, %f77, %f79;\n"
    "  selp.b32   %r69, 3, %r68, %p29;\n"
    "  setp.eq.s32   %p30, %r69, 0;\n"
    "  setp.ne.s32   %p31, %r69, 0;\n"
    "  setp.gt.f32   %p32, %f74, 0fBF800000;\n"
    "  and.pred    %p33, %p32, %p31;\n"
    "  selp.f32   %f80, %f74, 0fBF800000, %p33;\n"
    "  setp.ne.s32   %p34, %r69, 1;\n"
    "  setp.gt.f32   %p35, %f75, %f80;\n"
    "  and.pred    %p36, %p34, %p35;\n"
    "  or.pred    %p37, %p30, %p36;\n"
    "  selp.u32   %r70, 1, 0, %p37;\n"
    "  selp.f32   %f81, %f75, %f80, %p36;\n"
    "  setp.ne.s32   %p38, %r69, 2;\n"
    "  setp.gt.f32   %p39, %f76, %f81;\n"
    "  and.pred    %p40, %p38, %p39;\n"
    "  selp.b32   %r71, 2, %r70, %p40;\n"
    "  selp.f32   %f82, %f76, %f81, %p40;\n"
    "  setp.ne.s32   %p41, %r69, 3;\n"
    "  setp.gt.f32   %p42, %f77, %f82;\n"
    "  and.pred    %p43, %p41, %p42;\n"
    "  selp.b32   %r72, 3, %r71, %p43;\n"
    "  min.u32   %r73, %r69, %r72;\n"
    "  max.u32   %r74, %r69, %r72;\n"
    "  setp.eq.s32   %p44, %r73, 0;\n"
    "  setp.eq.s32   %p45, %r73, 1;\n"
    "  setp.eq.s32   %p46, %r73, 2;\n"
    "  selp.b32   %r75, %r39, %r66, %p46;\n"
    "  selp.b32   %r76, %r64, %r75, %p45;\n"
    "  selp.b32   %r77, %r38, %r76, %p44;\n"
    "  setp.eq.s32   %p47, %r74, 0;\n"
    "  setp.eq.s32   %p48, %r74, 1;\n"
    "  setp.eq.s32   %p49, %r74, 2;\n"
    "  selp.b32   %r78, %r39, %r66, %p49;\n"
    "  selp.b32   %r79, %r64, %r78, %p48;\n"
    "  shl.b32   %r80, %r74, 2;\n"
    "  or.b32    %r81, %r80, %r73;\n"
    "  shr.u32   %r83, %r40, 16;\n"
    "  shr.u32   %r85, %r41, 16;\n"
    "  ld.global.nc.v4.f32   {%f83, %f84, %f85, %f86}, [%rd13+32];\n"
    "  shl.b32   %r28, %r40, 16;\n"
    "  mov.b32 %f25, %r28;\n"
    "  abs.f32 %f26, %f25;\n"
    "  mul.f32   %f91, %f83, %f26;\n"
    "  and.b32    %r29, %r40, -65536;\n"
    "  mov.b32 %f28, %r29;\n"
    "  abs.f32 %f29, %f28;\n"
    "  mul.f32   %f92, %f84, %f29;\n"
    "  shl.b32   %r30, %r41, 16;\n"
    "  mov.b32 %f31, %r30;\n"
    "  abs.f32 %f32, %f31;\n"
    "  mul.f32   %f93, %f85, %f32;\n"
    "  and.b32    %r31, %r41, -65536;\n"
    "  mov.b32 %f34, %r31;\n"
    "  abs.f32 %f35, %f34;\n"
    "  mul.f32   %f94, %f86, %f35;\n"
    "  setp.gt.f32   %p50, %f92, %f91;\n"
    "  selp.u32   %r86, 1, 0, %p50;\n"
    "  selp.f32   %f95, %f92, %f91, %p50;\n"
    "  setp.gt.f32   %p51, %f93, %f95;\n"
    "  selp.b32   %r87, 2, %r86, %p51;\n"
    "  selp.f32   %f96, %f93, %f95, %p51;\n"
    "  setp.gt.f32   %p52, %f94, %f96;\n"
    "  selp.b32   %r88, 3, %r87, %p52;\n"
    "  setp.eq.s32   %p53, %r88, 0;\n"
    "  setp.ne.s32   %p54, %r88, 0;\n"
    "  setp.gt.f32   %p55, %f91, 0fBF800000;\n"
    "  and.pred    %p56, %p55, %p54;\n"
    "  selp.f32   %f97, %f91, 0fBF800000, %p56;\n"
    "  setp.ne.s32   %p57, %r88, 1;\n"
    "  setp.gt.f32   %p58, %f92, %f97;\n"
    "  and.pred    %p59, %p57, %p58;\n"
    "  or.pred    %p60, %p53, %p59;\n"
    "  selp.u32   %r89, 1, 0, %p60;\n"
    "  selp.f32   %f98, %f92, %f97, %p59;\n"
    "  setp.ne.s32   %p61, %r88, 2;\n"
    "  setp.gt.f32   %p62, %f93, %f98;\n"
    "  and.pred    %p63, %p61, %p62;\n"
    "  selp.b32   %r90, 2, %r89, %p63;\n"
    "  selp.f32   %f99, %f93, %f98, %p63;\n"
    "  setp.ne.s32   %p64, %r88, 3;\n"
    "  setp.gt.f32   %p65, %f94, %f99;\n"
    "  and.pred    %p66, %p64, %p65;\n"
    "  selp.b32   %r91, 3, %r90, %p66;\n"
    "  min.u32   %r92, %r88, %r91;\n"
    "  max.u32   %r93, %r88, %r91;\n"
    "  setp.eq.s32   %p67, %r92, 0;\n"
    "  setp.eq.s32   %p68, %r92, 1;\n"
    "  setp.eq.s32   %p69, %r92, 2;\n"
    "  selp.b32   %r94, %r41, %r85, %p69;\n"
    "  selp.b32   %r95, %r83, %r94, %p68;\n"
    "  selp.b32   %r96, %r40, %r95, %p67;\n"
    "  setp.eq.s32   %p70, %r93, 0;\n"
    "  setp.eq.s32   %p71, %r93, 1;\n"
    "  setp.eq.s32   %p72, %r93, 2;\n"
    "  selp.b32   %r97, %r41, %r85, %p72;\n"
    "  selp.b32   %r98, %r83, %r97, %p71;\n"
    "  shl.b32   %r99, %r93, 2;\n"
    "  or.b32    %r100, %r99, %r92;\n"
    "  shr.u32   %r102, %r42, 16;\n"
    "  shr.u32   %r104, %r43, 16;\n"
    "  ld.global.nc.v4.f32   {%f100, %f101, %f102, %f103}, [%rd13+48];\n"
    "  shl.b32   %r32, %r42, 16;\n"
    "  mov.b32 %f37, %r32;\n"
    "  abs.f32 %f38, %f37;\n"
    "  mul.f32   %f108, %f100, %f38;\n"
    "  and.b32    %r33, %r42, -65536;\n"
    "  mov.b32 %f40, %r33;\n"
    "  abs.f32 %f41, %f40;\n"
    "  mul.f32   %f109, %f101, %f41;\n"
    "  shl.b32   %r34, %r43, 16;\n"
    "  mov.b32 %f43, %r34;\n"
    "  abs.f32 %f44, %f43;\n"
    "  mul.f32   %f110, %f102, %f44;\n"
    "  and.b32    %r35, %r43, -65536;\n"
    "  mov.b32 %f46, %r35;\n"
    "  abs.f32 %f47, %f46;\n"
    "  mul.f32   %f111, %f103, %f47;\n"
    "  setp.gt.f32   %p73, %f109, %f108;\n"
    "  selp.u32   %r105, 1, 0, %p73;\n"
    "  selp.f32   %f112, %f109, %f108, %p73;\n"
    "  setp.gt.f32   %p74, %f110, %f112;\n"
    "  selp.b32   %r106, 2, %r105, %p74;\n"
    "  selp.f32   %f113, %f110, %f112, %p74;\n"
    "  setp.gt.f32   %p75, %f111, %f113;\n"
    "  selp.b32   %r107, 3, %r106, %p75;\n"
    "  setp.eq.s32   %p76, %r107, 0;\n"
    "  setp.ne.s32   %p77, %r107, 0;\n"
    "  setp.gt.f32   %p78, %f108, 0fBF800000;\n"
    "  and.pred    %p79, %p78, %p77;\n"
    "  selp.f32   %f114, %f108, 0fBF800000, %p79;\n"
    "  setp.ne.s32   %p80, %r107, 1;\n"
    "  setp.gt.f32   %p81, %f109, %f114;\n"
    "  and.pred    %p82, %p80, %p81;\n"
    "  or.pred    %p83, %p76, %p82;\n"
    "  selp.u32   %r108, 1, 0, %p83;\n"
    "  selp.f32   %f115, %f109, %f114, %p82;\n"
    "  setp.ne.s32   %p84, %r107, 2;\n"
    "  setp.gt.f32   %p85, %f110, %f115;\n"
    "  and.pred    %p86, %p84, %p85;\n"
    "  selp.b32   %r109, 2, %r108, %p86;\n"
    "  selp.f32   %f116, %f110, %f115, %p86;\n"
    "  setp.ne.s32   %p87, %r107, 3;\n"
    "  setp.gt.f32   %p88, %f111, %f116;\n"
    "  and.pred    %p89, %p87, %p88;\n"
    "  selp.b32   %r110, 3, %r109, %p89;\n"
    "  min.u32   %r111, %r107, %r110;\n"
    "  max.u32   %r112, %r107, %r110;\n"
    "  setp.eq.s32   %p90, %r111, 0;\n"
    "  setp.eq.s32   %p91, %r111, 1;\n"
    "  setp.eq.s32   %p92, %r111, 2;\n"
    "  selp.b32   %r113, %r43, %r104, %p92;\n"
    "  selp.b32   %r114, %r102, %r113, %p91;\n"
    "  selp.b32   %r115, %r42, %r114, %p90;\n"
    "  setp.eq.s32   %p93, %r112, 0;\n"
    "  setp.eq.s32   %p94, %r112, 1;\n"
    "  setp.eq.s32   %p95, %r112, 2;\n"
    "  selp.b32   %r116, %r43, %r104, %p95;\n"
    "  selp.b32   %r117, %r102, %r116, %p94;\n"
    "  shl.b32   %r118, %r112, 2;\n"
    "  or.b32    %r119, %r118, %r111;\n"
    "  and.b32    %r120, %r58, 65535;\n"
    "  selp.b32   %r121, %r36, %r60, %p24;\n"
    "  prmt.b32   %r122, %r121, %r120, 4180;\n"
    "  and.b32    %r123, %r77, 65535;\n"
    "  selp.b32   %r124, %r38, %r79, %p47;\n"
    "  prmt.b32   %r125, %r124, %r123, 4180;\n"
    "  and.b32    %r126, %r96, 65535;\n"
    "  selp.b32   %r127, %r40, %r98, %p70;\n"
    "  prmt.b32   %r128, %r127, %r126, 4180;\n"
    "  and.b32    %r129, %r115, 65535;\n"
    "  selp.b32   %r130, %r42, %r117, %p93;\n"
    "  prmt.b32   %r131, %r130, %r129, 4180;\n"
    "  st.global.u32   [%rd37], %r122;\n"
    "  st.global.u32   [%rd37+4], %r125;\n"
    "  st.global.u32   [%rd37+8], %r128;\n"
    "  st.global.u32   [%rd37+12], %r131;\n"
    "  shl.b32   %r132, %r81, 4;\n"
    "  or.b32    %r133, %r62, %r132;\n"
    "  shl.b32   %r134, %r100, 8;\n"
    "  or.b32    %r135, %r133, %r134;\n"
    "  shl.b32   %r136, %r119, 12;\n"
    "  or.b32    %r257, %r135, %r136;\n"
    "$L__BB2_6:\n"
    "  setp.ge.s32   %p96, %r1, %r6;\n"
    "  mov.u32   %r258, 1145307136;\n"
    "  @%p96 bra   $L__BB2_8;\n"
    "  cvt.s64.s32   %rd38, %r1;\n"
    "  mul.lo.s64   %rd39, %rd38, %rd10;\n"
    "  add.s64   %rd40, %rd39, %rd12;\n"
    "  shl.b64   %rd41, %rd40, 1;\n"
    "  add.s64   %rd42, %rd2, %rd41;\n"
    "  mul.lo.s64   %rd43, %rd11, %rd38;\n"
    "  shl.b64   %rd44, %rd8, 3;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  shl.b64   %rd46, %rd45, 1;\n"
    "  add.s64   %rd47, %rd1, %rd46;\n"
    "  ld.global.nc.v4.u32   {%r154, %r155, %r156, %r157}, [%rd42];\n"
    "  ld.global.nc.v4.u32   {%r158, %r159, %r160, %r161}, [%rd42+16];\n"
    "  shr.u32   %r163, %r154, 16;\n"
    "  shr.u32   %r165, %r155, 16;\n"
    "  ld.global.nc.v4.f32   {%f165, %f166, %f167, %f168}, [%rd13];\n"
    "  shl.b32   %r138, %r154, 16;\n"
    "  mov.b32 %f117, %r138;\n"
    "  abs.f32 %f118, %f117;\n"
    "  mul.f32   %f173, %f165, %f118;\n"
    "  and.b32    %r139, %r154, -65536;\n"
    "  mov.b32 %f120, %r139;\n"
    "  abs.f32 %f121, %f120;\n"
    "  mul.f32   %f174, %f166, %f121;\n"
    "  shl.b32   %r140, %r155, 16;\n"
    "  mov.b32 %f123, %r140;\n"
    "  abs.f32 %f124, %f123;\n"
    "  mul.f32   %f175, %f167, %f124;\n"
    "  and.b32    %r141, %r155, -65536;\n"
    "  mov.b32 %f126, %r141;\n"
    "  abs.f32 %f127, %f126;\n"
    "  mul.f32   %f176, %f168, %f127;\n"
    "  setp.gt.f32   %p97, %f174, %f173;\n"
    "  selp.u32   %r166, 1, 0, %p97;\n"
    "  selp.f32   %f177, %f174, %f173, %p97;\n"
    "  setp.gt.f32   %p98, %f175, %f177;\n"
    "  selp.b32   %r167, 2, %r166, %p98;\n"
    "  selp.f32   %f178, %f175, %f177, %p98;\n"
    "  setp.gt.f32   %p99, %f176, %f178;\n"
    "  selp.b32   %r168, 3, %r167, %p99;\n"
    "  setp.eq.s32   %p100, %r168, 0;\n"
    "  setp.ne.s32   %p101, %r168, 0;\n"
    "  setp.gt.f32   %p102, %f173, 0fBF800000;\n"
    "  and.pred    %p103, %p102, %p101;\n"
    "  selp.f32   %f179, %f173, 0fBF800000, %p103;\n"
    "  setp.ne.s32   %p104, %r168, 1;\n"
    "  setp.gt.f32   %p105, %f174, %f179;\n"
    "  and.pred    %p106, %p104, %p105;\n"
    "  or.pred    %p107, %p100, %p106;\n"
    "  selp.u32   %r169, 1, 0, %p107;\n"
    "  selp.f32   %f180, %f174, %f179, %p106;\n"
    "  setp.ne.s32   %p108, %r168, 2;\n"
    "  setp.gt.f32   %p109, %f175, %f180;\n"
    "  and.pred    %p110, %p108, %p109;\n"
    "  selp.b32   %r170, 2, %r169, %p110;\n"
    "  selp.f32   %f181, %f175, %f180, %p110;\n"
    "  setp.ne.s32   %p111, %r168, 3;\n"
    "  setp.gt.f32   %p112, %f176, %f181;\n"
    "  and.pred    %p113, %p111, %p112;\n"
    "  selp.b32   %r171, 3, %r170, %p113;\n"
    "  min.u32   %r172, %r168, %r171;\n"
    "  max.u32   %r173, %r168, %r171;\n"
    "  setp.eq.s32   %p114, %r172, 0;\n"
    "  setp.eq.s32   %p115, %r172, 1;\n"
    "  setp.eq.s32   %p116, %r172, 2;\n"
    "  selp.b32   %r174, %r155, %r165, %p116;\n"
    "  selp.b32   %r175, %r163, %r174, %p115;\n"
    "  selp.b32   %r176, %r154, %r175, %p114;\n"
    "  setp.eq.s32   %p117, %r173, 0;\n"
    "  setp.eq.s32   %p118, %r173, 1;\n"
    "  setp.eq.s32   %p119, %r173, 2;\n"
    "  selp.b32   %r177, %r155, %r165, %p119;\n"
    "  selp.b32   %r178, %r163, %r177, %p118;\n"
    "  shl.b32   %r179, %r173, 2;\n"
    "  or.b32    %r180, %r179, %r172;\n"
    "  shr.u32   %r182, %r156, 16;\n"
    "  shr.u32   %r184, %r157, 16;\n"
    "  ld.global.nc.v4.f32   {%f182, %f183, %f184, %f185}, [%rd13+16];\n"
    "  shl.b32   %r142, %r156, 16;\n"
    "  mov.b32 %f129, %r142;\n"
    "  abs.f32 %f130, %f129;\n"
    "  mul.f32   %f190, %f182, %f130;\n"
    "  and.b32    %r143, %r156, -65536;\n"
    "  mov.b32 %f132, %r143;\n"
    "  abs.f32 %f133, %f132;\n"
    "  mul.f32   %f191, %f183, %f133;\n"
    "  shl.b32   %r144, %r157, 16;\n"
    "  mov.b32 %f135, %r144;\n"
    "  abs.f32 %f136, %f135;\n"
    "  mul.f32   %f192, %f184, %f136;\n"
    "  and.b32    %r145, %r157, -65536;\n"
    "  mov.b32 %f138, %r145;\n"
    "  abs.f32 %f139, %f138;\n"
    "  mul.f32   %f193, %f185, %f139;\n"
    "  setp.gt.f32   %p120, %f191, %f190;\n"
    "  selp.u32   %r185, 1, 0, %p120;\n"
    "  selp.f32   %f194, %f191, %f190, %p120;\n"
    "  setp.gt.f32   %p121, %f192, %f194;\n"
    "  selp.b32   %r186, 2, %r185, %p121;\n"
    "  selp.f32   %f195, %f192, %f194, %p121;\n"
    "  setp.gt.f32   %p122, %f193, %f195;\n"
    "  selp.b32   %r187, 3, %r186, %p122;\n"
    "  setp.eq.s32   %p123, %r187, 0;\n"
    "  setp.ne.s32   %p124, %r187, 0;\n"
    "  setp.gt.f32   %p125, %f190, 0fBF800000;\n"
    "  and.pred    %p126, %p125, %p124;\n"
    "  selp.f32   %f196, %f190, 0fBF800000, %p126;\n"
    "  setp.ne.s32   %p127, %r187, 1;\n"
    "  setp.gt.f32   %p128, %f191, %f196;\n"
    "  and.pred    %p129, %p127, %p128;\n"
    "  or.pred    %p130, %p123, %p129;\n"
    "  selp.u32   %r188, 1, 0, %p130;\n"
    "  selp.f32   %f197, %f191, %f196, %p129;\n"
    "  setp.ne.s32   %p131, %r187, 2;\n"
    "  setp.gt.f32   %p132, %f192, %f197;\n"
    "  and.pred    %p133, %p131, %p132;\n"
    "  selp.b32   %r189, 2, %r188, %p133;\n"
    "  selp.f32   %f198, %f192, %f197, %p133;\n"
    "  setp.ne.s32   %p134, %r187, 3;\n"
    "  setp.gt.f32   %p135, %f193, %f198;\n"
    "  and.pred    %p136, %p134, %p135;\n"
    "  selp.b32   %r190, 3, %r189, %p136;\n"
    "  min.u32   %r191, %r187, %r190;\n"
    "  max.u32   %r192, %r187, %r190;\n"
    "  setp.eq.s32   %p137, %r191, 0;\n"
    "  setp.eq.s32   %p138, %r191, 1;\n"
    "  setp.eq.s32   %p139, %r191, 2;\n"
    "  selp.b32   %r193, %r157, %r184, %p139;\n"
    "  selp.b32   %r194, %r182, %r193, %p138;\n"
    "  selp.b32   %r195, %r156, %r194, %p137;\n"
    "  setp.eq.s32   %p140, %r192, 0;\n"
    "  setp.eq.s32   %p141, %r192, 1;\n"
    "  setp.eq.s32   %p142, %r192, 2;\n"
    "  selp.b32   %r196, %r157, %r184, %p142;\n"
    "  selp.b32   %r197, %r182, %r196, %p141;\n"
    "  shl.b32   %r198, %r192, 2;\n"
    "  or.b32    %r199, %r198, %r191;\n"
    "  shr.u32   %r201, %r158, 16;\n"
    "  shr.u32   %r203, %r159, 16;\n"
    "  ld.global.nc.v4.f32   {%f199, %f200, %f201, %f202}, [%rd13+32];\n"
    "  shl.b32   %r146, %r158, 16;\n"
    "  mov.b32 %f141, %r146;\n"
    "  abs.f32 %f142, %f141;\n"
    "  mul.f32   %f207, %f199, %f142;\n"
    "  and.b32    %r147, %r158, -65536;\n"
    "  mov.b32 %f144, %r147;\n"
    "  abs.f32 %f145, %f144;\n"
    "  mul.f32   %f208, %f200, %f145;\n"
    "  shl.b32   %r148, %r159, 16;\n"
    "  mov.b32 %f147, %r148;\n"
    "  abs.f32 %f148, %f147;\n"
    "  mul.f32   %f209, %f201, %f148;\n"
    "  and.b32    %r149, %r159, -65536;\n"
    "  mov.b32 %f150, %r149;\n"
    "  abs.f32 %f151, %f150;\n"
    "  mul.f32   %f210, %f202, %f151;\n"
    "  setp.gt.f32   %p143, %f208, %f207;\n"
    "  selp.u32   %r204, 1, 0, %p143;\n"
    "  selp.f32   %f211, %f208, %f207, %p143;\n"
    "  setp.gt.f32   %p144, %f209, %f211;\n"
    "  selp.b32   %r205, 2, %r204, %p144;\n"
    "  selp.f32   %f212, %f209, %f211, %p144;\n"
    "  setp.gt.f32   %p145, %f210, %f212;\n"
    "  selp.b32   %r206, 3, %r205, %p145;\n"
    "  setp.eq.s32   %p146, %r206, 0;\n"
    "  setp.ne.s32   %p147, %r206, 0;\n"
    "  setp.gt.f32   %p148, %f207, 0fBF800000;\n"
    "  and.pred    %p149, %p148, %p147;\n"
    "  selp.f32   %f213, %f207, 0fBF800000, %p149;\n"
    "  setp.ne.s32   %p150, %r206, 1;\n"
    "  setp.gt.f32   %p151, %f208, %f213;\n"
    "  and.pred    %p152, %p150, %p151;\n"
    "  or.pred    %p153, %p146, %p152;\n"
    "  selp.u32   %r207, 1, 0, %p153;\n"
    "  selp.f32   %f214, %f208, %f213, %p152;\n"
    "  setp.ne.s32   %p154, %r206, 2;\n"
    "  setp.gt.f32   %p155, %f209, %f214;\n"
    "  and.pred    %p156, %p154, %p155;\n"
    "  selp.b32   %r208, 2, %r207, %p156;\n"
    "  selp.f32   %f215, %f209, %f214, %p156;\n"
    "  setp.ne.s32   %p157, %r206, 3;\n"
    "  setp.gt.f32   %p158, %f210, %f215;\n"
    "  and.pred    %p159, %p157, %p158;\n"
    "  selp.b32   %r209, 3, %r208, %p159;\n"
    "  min.u32   %r210, %r206, %r209;\n"
    "  max.u32   %r211, %r206, %r209;\n"
    "  setp.eq.s32   %p160, %r210, 0;\n"
    "  setp.eq.s32   %p161, %r210, 1;\n"
    "  setp.eq.s32   %p162, %r210, 2;\n"
    "  selp.b32   %r212, %r159, %r203, %p162;\n"
    "  selp.b32   %r213, %r201, %r212, %p161;\n"
    "  selp.b32   %r214, %r158, %r213, %p160;\n"
    "  setp.eq.s32   %p163, %r211, 0;\n"
    "  setp.eq.s32   %p164, %r211, 1;\n"
    "  setp.eq.s32   %p165, %r211, 2;\n"
    "  selp.b32   %r215, %r159, %r203, %p165;\n"
    "  selp.b32   %r216, %r201, %r215, %p164;\n"
    "  shl.b32   %r217, %r211, 2;\n"
    "  or.b32    %r218, %r217, %r210;\n"
    "  shr.u32   %r220, %r160, 16;\n"
    "  shr.u32   %r222, %r161, 16;\n"
    "  ld.global.nc.v4.f32   {%f216, %f217, %f218, %f219}, [%rd13+48];\n"
    "  shl.b32   %r150, %r160, 16;\n"
    "  mov.b32 %f153, %r150;\n"
    "  abs.f32 %f154, %f153;\n"
    "  mul.f32   %f224, %f216, %f154;\n"
    "  and.b32    %r151, %r160, -65536;\n"
    "  mov.b32 %f156, %r151;\n"
    "  abs.f32 %f157, %f156;\n"
    "  mul.f32   %f225, %f217, %f157;\n"
    "  shl.b32   %r152, %r161, 16;\n"
    "  mov.b32 %f159, %r152;\n"
    "  abs.f32 %f160, %f159;\n"
    "  mul.f32   %f226, %f218, %f160;\n"
    "  and.b32    %r153, %r161, -65536;\n"
    "  mov.b32 %f162, %r153;\n"
    "  abs.f32 %f163, %f162;\n"
    "  mul.f32   %f227, %f219, %f163;\n"
    "  setp.gt.f32   %p166, %f225, %f224;\n"
    "  selp.u32   %r223, 1, 0, %p166;\n"
    "  selp.f32   %f228, %f225, %f224, %p166;\n"
    "  setp.gt.f32   %p167, %f226, %f228;\n"
    "  selp.b32   %r224, 2, %r223, %p167;\n"
    "  selp.f32   %f229, %f226, %f228, %p167;\n"
    "  setp.gt.f32   %p168, %f227, %f229;\n"
    "  selp.b32   %r225, 3, %r224, %p168;\n"
    "  setp.eq.s32   %p169, %r225, 0;\n"
    "  setp.ne.s32   %p170, %r225, 0;\n"
    "  setp.gt.f32   %p171, %f224, 0fBF800000;\n"
    "  and.pred    %p172, %p171, %p170;\n"
    "  selp.f32   %f230, %f224, 0fBF800000, %p172;\n"
    "  setp.ne.s32   %p173, %r225, 1;\n"
    "  setp.gt.f32   %p174, %f225, %f230;\n"
    "  and.pred    %p175, %p173, %p174;\n"
    "  or.pred    %p176, %p169, %p175;\n"
    "  selp.u32   %r226, 1, 0, %p176;\n"
    "  selp.f32   %f231, %f225, %f230, %p175;\n"
    "  setp.ne.s32   %p177, %r225, 2;\n"
    "  setp.gt.f32   %p178, %f226, %f231;\n"
    "  and.pred    %p179, %p177, %p178;\n"
    "  selp.b32   %r227, 2, %r226, %p179;\n"
    "  selp.f32   %f232, %f226, %f231, %p179;\n"
    "  setp.ne.s32   %p180, %r225, 3;\n"
    "  setp.gt.f32   %p181, %f227, %f232;\n"
    "  and.pred    %p182, %p180, %p181;\n"
    "  selp.b32   %r228, 3, %r227, %p182;\n"
    "  min.u32   %r229, %r225, %r228;\n"
    "  max.u32   %r230, %r225, %r228;\n"
    "  setp.eq.s32   %p183, %r229, 0;\n"
    "  setp.eq.s32   %p184, %r229, 1;\n"
    "  setp.eq.s32   %p185, %r229, 2;\n"
    "  selp.b32   %r231, %r161, %r222, %p185;\n"
    "  selp.b32   %r232, %r220, %r231, %p184;\n"
    "  selp.b32   %r233, %r160, %r232, %p183;\n"
    "  setp.eq.s32   %p186, %r230, 0;\n"
    "  setp.eq.s32   %p187, %r230, 1;\n"
    "  setp.eq.s32   %p188, %r230, 2;\n"
    "  selp.b32   %r234, %r161, %r222, %p188;\n"
    "  selp.b32   %r235, %r220, %r234, %p187;\n"
    "  shl.b32   %r236, %r230, 2;\n"
    "  or.b32    %r237, %r236, %r229;\n"
    "  and.b32    %r238, %r176, 65535;\n"
    "  selp.b32   %r239, %r154, %r178, %p117;\n"
    "  prmt.b32   %r240, %r239, %r238, 4180;\n"
    "  and.b32    %r241, %r195, 65535;\n"
    "  selp.b32   %r242, %r156, %r197, %p140;\n"
    "  prmt.b32   %r243, %r242, %r241, 4180;\n"
    "  and.b32    %r244, %r214, 65535;\n"
    "  selp.b32   %r245, %r158, %r216, %p163;\n"
    "  prmt.b32   %r246, %r245, %r244, 4180;\n"
    "  and.b32    %r247, %r233, 65535;\n"
    "  selp.b32   %r248, %r160, %r235, %p186;\n"
    "  prmt.b32   %r249, %r248, %r247, 4180;\n"
    "  st.global.u32   [%rd47], %r240;\n"
    "  st.global.u32   [%rd47+4], %r243;\n"
    "  st.global.u32   [%rd47+8], %r246;\n"
    "  st.global.u32   [%rd47+12], %r249;\n"
    "  shl.b32   %r250, %r199, 4;\n"
    "  or.b32    %r251, %r180, %r250;\n"
    "  shl.b32   %r252, %r218, 8;\n"
    "  or.b32    %r253, %r251, %r252;\n"
    "  shl.b32   %r254, %r237, 12;\n"
    "  or.b32    %r255, %r253, %r254;\n"
    "  shl.b32   %r258, %r255, 16;\n"
    "$L__BB2_8:\n"
    "  cvta.to.global.u64   %rd48, %rd15;\n"
    "  shl.b64   %rd49, %rd3, 2;\n"
    "  add.s64   %rd50, %rd48, %rd49;\n"
    "  or.b32    %r256, %r258, %r257;\n"
    "  st.global.u32   [%rd50], %r256;\n"
    "$L__BB2_9:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_wanda_24_f16(\n"
    "  .param .u64 qs_wanda_24_f16_param_0,\n"
    "  .param .u64 qs_wanda_24_f16_param_1,\n"
    "  .param .u64 qs_wanda_24_f16_param_2,\n"
    "  .param .u64 qs_wanda_24_f16_param_3,\n"
    "  .param .u32 qs_wanda_24_f16_param_4,\n"
    "  .param .u32 qs_wanda_24_f16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<189>;\n"
    "  .reg .b16   %rs<33>;\n"
    "  .reg .f32   %f<233>;\n"
    "  .reg .b32   %r<227>;\n"
    "  .reg .b64   %rd<52>;\n"
    "  ld.param.u64   %rd16, [qs_wanda_24_f16_param_0];\n"
    "  ld.param.u64   %rd14, [qs_wanda_24_f16_param_1];\n"
    "  ld.param.u64   %rd17, [qs_wanda_24_f16_param_2];\n"
    "  ld.param.u64   %rd15, [qs_wanda_24_f16_param_3];\n"
    "  ld.param.u32   %r6, [qs_wanda_24_f16_param_4];\n"
    "  ld.param.u32   %r7, [qs_wanda_24_f16_param_5];\n"
    "  cvta.to.global.u64   %rd1, %rd17;\n"
    "  cvta.to.global.u64   %rd2, %rd16;\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  mov.u32 %r9, %ntid.x;\n"
    "  mul.wide.u32   %rd18, %r9, %r8;\n"
    "  mov.u32 %r10, %tid.x;\n"
    "  cvt.u64.u32   %rd19, %r10;\n"
    "  add.s64   %rd3, %rd18, %rd19;\n"
    "  shr.s32   %r11, %r7, 4;\n"
    "  cvt.s64.s32   %rd4, %r11;\n"
    "  add.s32   %r12, %r6, 15;\n"
    "  shr.s32   %r13, %r12, 4;\n"
    "  shl.b32   %r14, %r13, 3;\n"
    "  mul.wide.s32   %rd20, %r14, %r11;\n"
    "  setp.ge.u64   %p1, %rd3, %rd20;\n"
    "  @%p1 bra   $L__BB3_9;\n"
    "  or.b64    %rd21, %rd3, %rd4;\n"
    "  and.b64    %rd22, %rd21, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd22, 0;\n"
    "  @%p2 bra   $L__BB3_3;\n"
    "  div.u64   %rd51, %rd3, %rd4;\n"
    "  bra.uni   $L__BB3_4;\n"
    "$L__BB3_3:\n"
    "  cvt.u32.u64   %r15, %rd4;\n"
    "  cvt.u32.u64   %r16, %rd3;\n"
    "  div.u32   %r17, %r16, %r15;\n"
    "  cvt.u64.u32   %rd51, %r17;\n"
    "$L__BB3_4:\n"
    "  mul.lo.s64   %rd23, %rd51, %rd4;\n"
    "  sub.s64   %rd8, %rd3, %rd23;\n"
    "  shr.u64   %rd24, %rd51, 3;\n"
    "  and.b64    %rd25, %rd51, 7;\n"
    "  bfi.b64   %rd9, %rd24, %rd25, 4, 60;\n"
    "  cvt.u32.u64   %r19, %rd9;\n"
    "  add.s32   %r1, %r19, 8;\n"
    "  cvt.s64.s32   %rd10, %r7;\n"
    "  shr.u64   %rd11, %rd10, 1;\n"
    "  shl.b64   %rd12, %rd8, 4;\n"
    "  cvta.to.global.u64   %rd26, %rd14;\n"
    "  shl.b64   %rd27, %rd8, 6;\n"
    "  add.s64   %rd13, %rd26, %rd27;\n"
    "  setp.ge.s32   %p3, %r19, %r6;\n"
    "  mov.u32   %r225, 17476;\n"
    "  @%p3 bra   $L__BB3_6;\n"
    "  cvt.s64.s32   %rd28, %rd9;\n"
    "  mul.lo.s64   %rd29, %rd28, %rd10;\n"
    "  add.s64   %rd30, %rd29, %rd12;\n"
    "  shl.b64   %rd31, %rd30, 1;\n"
    "  add.s64   %rd32, %rd2, %rd31;\n"
    "  mul.lo.s64   %rd33, %rd28, %rd11;\n"
    "  shl.b64   %rd34, %rd8, 3;\n"
    "  add.s64   %rd35, %rd33, %rd34;\n"
    "  shl.b64   %rd36, %rd35, 1;\n"
    "  add.s64   %rd37, %rd1, %rd36;\n"
    "  ld.global.nc.v4.u32   {%r20, %r21, %r22, %r23}, [%rd32];\n"
    "  ld.global.nc.v4.u32   {%r28, %r29, %r30, %r31}, [%rd32+16];\n"
    "  cvt.u16.u32   %rs1, %r20;\n"
    "  shr.u32   %r36, %r20, 16;\n"
    "  cvt.u16.u32   %rs2, %r36;\n"
    "  cvt.u16.u32   %rs3, %r21;\n"
    "  shr.u32   %r37, %r21, 16;\n"
    "  cvt.u16.u32   %rs4, %r37;\n"
    "  ld.global.nc.v4.f32   {%f49, %f50, %f51, %f52}, [%rd13];\n"
    "  cvt.f32.f16 %f1, %rs1;\n"
    "  abs.f32 %f2, %f1;\n"
    "  mul.f32   %f57, %f49, %f2;\n"
    "  cvt.f32.f16 %f4, %rs2;\n"
    "  abs.f32 %f5, %f4;\n"
    "  mul.f32   %f58, %f50, %f5;\n"
    "  cvt.f32.f16 %f7, %rs3;\n"
    "  abs.f32 %f8, %f7;\n"
    "  mul.f32   %f59, %f51, %f8;\n"
    "  cvt.f32.f16 %f10, %rs4;\n"
    "  abs.f32 %f11, %f10;\n"
    "  mul.f32   %f60, %f52, %f11;\n"
    "  setp.gt.f32   %p4, %f58, %f57;\n"
    "  selp.u32   %r38, 1, 0, %p4;\n"
    "  selp.f32   %f61, %f58, %f57, %p4;\n"
    "  setp.gt.f32   %p5, %f59, %f61;\n"
    "  selp.b32   %r39, 2, %r38, %p5;\n"
    "  selp.f32   %f62, %f59, %f61, %p5;\n"
    "  setp.gt.f32   %p6, %f60, %f62;\n"
    "  selp.b32   %r40, 3, %r39, %p6;\n"
    "  setp.eq.s32   %p7, %r40, 0;\n"
    "  setp.ne.s32   %p8, %r40, 0;\n"
    "  setp.gt.f32   %p9, %f57, 0fBF800000;\n"
    "  and.pred    %p10, %p9, %p8;\n"
    "  selp.f32   %f63, %f57, 0fBF800000, %p10;\n"
    "  setp.ne.s32   %p11, %r40, 1;\n"
    "  setp.gt.f32   %p12, %f58, %f63;\n"
    "  and.pred    %p13, %p11, %p12;\n"
    "  or.pred    %p14, %p7, %p13;\n"
    "  selp.u32   %r41, 1, 0, %p14;\n"
    "  selp.f32   %f64, %f58, %f63, %p13;\n"
    "  setp.ne.s32   %p15, %r40, 2;\n"
    "  setp.gt.f32   %p16, %f59, %f64;\n"
    "  and.pred    %p17, %p15, %p16;\n"
    "  selp.b32   %r42, 2, %r41, %p17;\n"
    "  selp.f32   %f65, %f59, %f64, %p17;\n"
    "  setp.ne.s32   %p18, %r40, 3;\n"
    "  setp.gt.f32   %p19, %f60, %f65;\n"
    "  and.pred    %p20, %p18, %p19;\n"
    "  selp.b32   %r43, 3, %r42, %p20;\n"
    "  min.u32   %r44, %r40, %r43;\n"
    "  max.u32   %r45, %r40, %r43;\n"
    "  setp.eq.s32   %p21, %r44, 0;\n"
    "  setp.eq.s32   %p22, %r44, 1;\n"
    "  setp.eq.s32   %p23, %r44, 2;\n"
    "  selp.b32   %r46, %r21, %r37, %p23;\n"
    "  selp.b32   %r47, %r36, %r46, %p22;\n"
    "  selp.b32   %r48, %r20, %r47, %p21;\n"
    "  setp.eq.s32   %p24, %r45, 0;\n"
    "  setp.eq.s32   %p25, %r45, 1;\n"
    "  setp.eq.s32   %p26, %r45, 2;\n"
    "  selp.b32   %r49, %r21, %r37, %p26;\n"
    "  selp.b32   %r50, %r36, %r49, %p25;\n"
    "  shl.b32   %r51, %r45, 2;\n"
    "  or.b32    %r52, %r51, %r44;\n"
    "  cvt.u16.u32   %rs5, %r22;\n"
    "  shr.u32   %r53, %r22, 16;\n"
    "  cvt.u16.u32   %rs6, %r53;\n"
    "  cvt.u16.u32   %rs7, %r23;\n"
    "  shr.u32   %r54, %r23, 16;\n"
    "  cvt.u16.u32   %rs8, %r54;\n"
    "  ld.global.nc.v4.f32   {%f66, %f67, %f68, %f69}, [%rd13+16];\n"
    "  cvt.f32.f16 %f13, %rs5;\n"
    "  abs.f32 %f14, %f13;\n"
    "  mul.f32   %f74, %f66, %f14;\n"
    "  cvt.f32.f16 %f16, %rs6;\n"
    "  abs.f32 %f17, %f16;\n"
    "  mul.f32   %f75, %f67, %f17;\n"
    "  cvt.f32.f16 %f19, %rs7;\n"
    "  abs.f32 %f20, %f19;\n"
    "  mul.f32   %f76, %f68, %f20;\n"
    "  cvt.f32.f16 %f22, %rs8;\n"
    "  abs.f32 %f23, %f22;\n"
    "  mul.f32   %f77, %f69, %f23;\n"
    "  setp.gt.f32   %p27, %f75, %f74;\n"
    "  selp.u32   %r55, 1, 0, %p27;\n"
    "  selp.f32   %f78, %f75, %f74, %p27;\n"
    "  setp.gt.f32   %p28, %f76, %f78;\n"
    "  selp.b32   %r56, 2, %r55, %p28;\n"
    "  selp.f32   %f79, %f76, %f78, %p28;\n"
    "  setp.gt.f32   %p29, %f77, %f79;\n"
    "  selp.b32   %r57, 3, %r56, %p29;\n"
    "  setp.eq.s32   %p30, %r57, 0;\n"
    "  setp.ne.s32   %p31, %r57, 0;\n"
    "  setp.gt.f32   %p32, %f74, 0fBF800000;\n"
    "  and.pred    %p33, %p32, %p31;\n"
    "  selp.f32   %f80, %f74, 0fBF800000, %p33;\n"
    "  setp.ne.s32   %p34, %r57, 1;\n"
    "  setp.gt.f32   %p35, %f75, %f80;\n"
    "  and.pred    %p36, %p34, %p35;\n"
    "  or.pred    %p37, %p30, %p36;\n"
    "  selp.u32   %r58, 1, 0, %p37;\n"
    "  selp.f32   %f81, %f75, %f80, %p36;\n"
    "  setp.ne.s32   %p38, %r57, 2;\n"
    "  setp.gt.f32   %p39, %f76, %f81;\n"
    "  and.pred    %p40, %p38, %p39;\n"
    "  selp.b32   %r59, 2, %r58, %p40;\n"
    "  selp.f32   %f82, %f76, %f81, %p40;\n"
    "  setp.ne.s32   %p41, %r57, 3;\n"
    "  setp.gt.f32   %p42, %f77, %f82;\n"
    "  and.pred    %p43, %p41, %p42;\n"
    "  selp.b32   %r60, 3, %r59, %p43;\n"
    "  min.u32   %r61, %r57, %r60;\n"
    "  max.u32   %r62, %r57, %r60;\n"
    "  setp.eq.s32   %p44, %r61, 0;\n"
    "  setp.eq.s32   %p45, %r61, 1;\n"
    "  setp.eq.s32   %p46, %r61, 2;\n"
    "  selp.b32   %r63, %r23, %r54, %p46;\n"
    "  selp.b32   %r64, %r53, %r63, %p45;\n"
    "  selp.b32   %r65, %r22, %r64, %p44;\n"
    "  setp.eq.s32   %p47, %r62, 0;\n"
    "  setp.eq.s32   %p48, %r62, 1;\n"
    "  setp.eq.s32   %p49, %r62, 2;\n"
    "  selp.b32   %r66, %r23, %r54, %p49;\n"
    "  selp.b32   %r67, %r53, %r66, %p48;\n"
    "  shl.b32   %r68, %r62, 2;\n"
    "  or.b32    %r69, %r68, %r61;\n"
    "  cvt.u16.u32   %rs9, %r28;\n"
    "  shr.u32   %r70, %r28, 16;\n"
    "  cvt.u16.u32   %rs10, %r70;\n"
    "  cvt.u16.u32   %rs11, %r29;\n"
    "  shr.u32   %r71, %r29, 16;\n"
    "  cvt.u16.u32   %rs12, %r71;\n"
    "  ld.global.nc.v4.f32   {%f83, %f84, %f85, %f86}, [%rd13+32];\n"
    "  cvt.f32.f16 %f25, %rs9;\n"
    "  abs.f32 %f26, %f25;\n"
    "  mul.f32   %f91, %f83, %f26;\n"
    "  cvt.f32.f16 %f28, %rs10;\n"
    "  abs.f32 %f29, %f28;\n"
    "  mul.f32   %f92, %f84, %f29;\n"
    "  cvt.f32.f16 %f31, %rs11;\n"
    "  abs.f32 %f32, %f31;\n"
    "  mul.f32   %f93, %f85, %f32;\n"
    "  cvt.f32.f16 %f34, %rs12;\n"
    "  abs.f32 %f35, %f34;\n"
    "  mul.f32   %f94, %f86, %f35;\n"
    "  setp.gt.f32   %p50, %f92, %f91;\n"
    "  selp.u32   %r72, 1, 0, %p50;\n"
    "  selp.f32   %f95, %f92, %f91, %p50;\n"
    "  setp.gt.f32   %p51, %f93, %f95;\n"
    "  selp.b32   %r73, 2, %r72, %p51;\n"
    "  selp.f32   %f96, %f93, %f95, %p51;\n"
    "  setp.gt.f32   %p52, %f94, %f96;\n"
    "  selp.b32   %r74, 3, %r73, %p52;\n"
    "  setp.eq.s32   %p53, %r74, 0;\n"
    "  setp.ne.s32   %p54, %r74, 0;\n"
    "  setp.gt.f32   %p55, %f91, 0fBF800000;\n"
    "  and.pred    %p56, %p55, %p54;\n"
    "  selp.f32   %f97, %f91, 0fBF800000, %p56;\n"
    "  setp.ne.s32   %p57, %r74, 1;\n"
    "  setp.gt.f32   %p58, %f92, %f97;\n"
    "  and.pred    %p59, %p57, %p58;\n"
    "  or.pred    %p60, %p53, %p59;\n"
    "  selp.u32   %r75, 1, 0, %p60;\n"
    "  selp.f32   %f98, %f92, %f97, %p59;\n"
    "  setp.ne.s32   %p61, %r74, 2;\n"
    "  setp.gt.f32   %p62, %f93, %f98;\n"
    "  and.pred    %p63, %p61, %p62;\n"
    "  selp.b32   %r76, 2, %r75, %p63;\n"
    "  selp.f32   %f99, %f93, %f98, %p63;\n"
    "  setp.ne.s32   %p64, %r74, 3;\n"
    "  setp.gt.f32   %p65, %f94, %f99;\n"
    "  and.pred    %p66, %p64, %p65;\n"
    "  selp.b32   %r77, 3, %r76, %p66;\n"
    "  min.u32   %r78, %r74, %r77;\n"
    "  max.u32   %r79, %r74, %r77;\n"
    "  setp.eq.s32   %p67, %r78, 0;\n"
    "  setp.eq.s32   %p68, %r78, 1;\n"
    "  setp.eq.s32   %p69, %r78, 2;\n"
    "  selp.b32   %r80, %r29, %r71, %p69;\n"
    "  selp.b32   %r81, %r70, %r80, %p68;\n"
    "  selp.b32   %r82, %r28, %r81, %p67;\n"
    "  setp.eq.s32   %p70, %r79, 0;\n"
    "  setp.eq.s32   %p71, %r79, 1;\n"
    "  setp.eq.s32   %p72, %r79, 2;\n"
    "  selp.b32   %r83, %r29, %r71, %p72;\n"
    "  selp.b32   %r84, %r70, %r83, %p71;\n"
    "  shl.b32   %r85, %r79, 2;\n"
    "  or.b32    %r86, %r85, %r78;\n"
    "  cvt.u16.u32   %rs13, %r30;\n"
    "  shr.u32   %r87, %r30, 16;\n"
    "  cvt.u16.u32   %rs14, %r87;\n"
    "  cvt.u16.u32   %rs15, %r31;\n"
    "  shr.u32   %r88, %r31, 16;\n"
    "  cvt.u16.u32   %rs16, %r88;\n"
    "  ld.global.nc.v4.f32   {%f100, %f101, %f102, %f103}, [%rd13+48];\n"
    "  cvt.f32.f16 %f37, %rs13;\n"
    "  abs.f32 %f38, %f37;\n"
    "  mul.f32   %f108, %f100, %f38;\n"
    "  cvt.f32.f16 %f40, %rs14;\n"
    "  abs.f32 %f41, %f40;\n"
    "  mul.f32   %f109, %f101, %f41;\n"
    "  cvt.f32.f16 %f43, %rs15;\n"
    "  abs.f32 %f44, %f43;\n"
    "  mul.f32   %f110, %f102, %f44;\n"
    "  cvt.f32.f16 %f46, %rs16;\n"
    "  abs.f32 %f47, %f46;\n"
    "  mul.f32   %f111, %f103, %f47;\n"
    "  setp.gt.f32   %p73, %f109, %f108;\n"
    "  selp.u32   %r89, 1, 0, %p73;\n"
    "  selp.f32   %f112, %f109, %f108, %p73;\n"
    "  setp.gt.f32   %p74, %f110, %f112;\n"
    "  selp.b32   %r90, 2, %r89, %p74;\n"
    "  selp.f32   %f113, %f110, %f112, %p74;\n"
    "  setp.gt.f32   %p75, %f111, %f113;\n"
    "  selp.b32   %r91, 3, %r90, %p75;\n"
    "  setp.eq.s32   %p76, %r91, 0;\n"
    "  setp.ne.s32   %p77, %r91, 0;\n"
    "  setp.gt.f32   %p78, %f108, 0fBF800000;\n"
    "  and.pred    %p79, %p78, %p77;\n"
    "  selp.f32   %f114, %f108, 0fBF800000, %p79;\n"
    "  setp.ne.s32   %p80, %r91, 1;\n"
    "  setp.gt.f32   %p81, %f109, %f114;\n"
    "  and.pred    %p82, %p80, %p81;\n"
    "  or.pred    %p83, %p76, %p82;\n"
    "  selp.u32   %r92, 1, 0, %p83;\n"
    "  selp.f32   %f115, %f109, %f114, %p82;\n"
    "  setp.ne.s32   %p84, %r91, 2;\n"
    "  setp.gt.f32   %p85, %f110, %f115;\n"
    "  and.pred    %p86, %p84, %p85;\n"
    "  selp.b32   %r93, 2, %r92, %p86;\n"
    "  selp.f32   %f116, %f110, %f115, %p86;\n"
    "  setp.ne.s32   %p87, %r91, 3;\n"
    "  setp.gt.f32   %p88, %f111, %f116;\n"
    "  and.pred    %p89, %p87, %p88;\n"
    "  selp.b32   %r94, 3, %r93, %p89;\n"
    "  min.u32   %r95, %r91, %r94;\n"
    "  max.u32   %r96, %r91, %r94;\n"
    "  setp.eq.s32   %p90, %r95, 0;\n"
    "  setp.eq.s32   %p91, %r95, 1;\n"
    "  setp.eq.s32   %p92, %r95, 2;\n"
    "  selp.b32   %r97, %r31, %r88, %p92;\n"
    "  selp.b32   %r98, %r87, %r97, %p91;\n"
    "  selp.b32   %r99, %r30, %r98, %p90;\n"
    "  setp.eq.s32   %p93, %r96, 0;\n"
    "  setp.eq.s32   %p94, %r96, 1;\n"
    "  setp.eq.s32   %p95, %r96, 2;\n"
    "  selp.b32   %r100, %r31, %r88, %p95;\n"
    "  selp.b32   %r101, %r87, %r100, %p94;\n"
    "  shl.b32   %r102, %r96, 2;\n"
    "  or.b32    %r103, %r102, %r95;\n"
    "  and.b32    %r104, %r48, 65535;\n"
    "  selp.b32   %r105, %r20, %r50, %p24;\n"
    "  prmt.b32   %r106, %r105, %r104, 4180;\n"
    "  and.b32    %r107, %r65, 65535;\n"
    "  selp.b32   %r108, %r22, %r67, %p47;\n"
    "  prmt.b32   %r109, %r108, %r107, 4180;\n"
    "  and.b32    %r110, %r82, 65535;\n"
    "  selp.b32   %r111, %r28, %r84, %p70;\n"
    "  prmt.b32   %r112, %r111, %r110, 4180;\n"
    "  and.b32    %r113, %r99, 65535;\n"
    "  selp.b32   %r114, %r30, %r101, %p93;\n"
    "  prmt.b32   %r115, %r114, %r113, 4180;\n"
    "  st.global.u32   [%rd37], %r106;\n"
    "  st.global.u32   [%rd37+4], %r109;\n"
    "  st.global.u32   [%rd37+8], %r112;\n"
    "  st.global.u32   [%rd37+12], %r115;\n"
    "  shl.b32   %r116, %r69, 4;\n"
    "  or.b32    %r117, %r52, %r116;\n"
    "  shl.b32   %r118, %r86, 8;\n"
    "  or.b32    %r119, %r117, %r118;\n"
    "  shl.b32   %r120, %r103, 12;\n"
    "  or.b32    %r225, %r119, %r120;\n"
    "$L__BB3_6:\n"
    "  setp.ge.s32   %p96, %r1, %r6;\n"
    "  mov.u32   %r226, 1145307136;\n"
    "  @%p96 bra   $L__BB3_8;\n"
    "  cvt.s64.s32   %rd38, %r1;\n"
    "  mul.lo.s64   %rd39, %rd38, %rd10;\n"
    "  add.s64   %rd40, %rd39, %rd12;\n"
    "  shl.b64   %rd41, %rd40, 1;\n"
    "  add.s64   %rd42, %rd2, %rd41;\n"
    "  mul.lo.s64   %rd43, %rd11, %rd38;\n"
    "  shl.b64   %rd44, %rd8, 3;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  shl.b64   %rd46, %rd45, 1;\n"
    "  add.s64   %rd47, %rd1, %rd46;\n"
    "  ld.global.nc.v4.u32   {%r122, %r123, %r124, %r125}, [%rd42];\n"
    "  ld.global.nc.v4.u32   {%r130, %r131, %r132, %r133}, [%rd42+16];\n"
    "  cvt.u16.u32   %rs17, %r122;\n"
    "  shr.u32   %r138, %r122, 16;\n"
    "  cvt.u16.u32   %rs18, %r138;\n"
    "  cvt.u16.u32   %rs19, %r123;\n"
    "  shr.u32   %r139, %r123, 16;\n"
    "  cvt.u16.u32   %rs20, %r139;\n"
    "  ld.global.nc.v4.f32   {%f165, %f166, %f167, %f168}, [%rd13];\n"
    "  cvt.f32.f16 %f117, %rs17;\n"
    "  abs.f32 %f118, %f117;\n"
    "  mul.f32   %f173, %f165, %f118;\n"
    "  cvt.f32.f16 %f120, %rs18;\n"
    "  abs.f32 %f121, %f120;\n"
    "  mul.f32   %f174, %f166, %f121;\n"
    "  cvt.f32.f16 %f123, %rs19;\n"
    "  abs.f32 %f124, %f123;\n"
    "  mul.f32   %f175, %f167, %f124;\n"
    "  cvt.f32.f16 %f126, %rs20;\n"
    "  abs.f32 %f127, %f126;\n"
    "  mul.f32   %f176, %f168, %f127;\n"
    "  setp.gt.f32   %p97, %f174, %f173;\n"
    "  selp.u32   %r140, 1, 0, %p97;\n"
    "  selp.f32   %f177, %f174, %f173, %p97;\n"
    "  setp.gt.f32   %p98, %f175, %f177;\n"
    "  selp.b32   %r141, 2, %r140, %p98;\n"
    "  selp.f32   %f178, %f175, %f177, %p98;\n"
    "  setp.gt.f32   %p99, %f176, %f178;\n"
    "  selp.b32   %r142, 3, %r141, %p99;\n"
    "  setp.eq.s32   %p100, %r142, 0;\n"
    "  setp.ne.s32   %p101, %r142, 0;\n"
    "  setp.gt.f32   %p102, %f173, 0fBF800000;\n"
    "  and.pred    %p103, %p102, %p101;\n"
    "  selp.f32   %f179, %f173, 0fBF800000, %p103;\n"
    "  setp.ne.s32   %p104, %r142, 1;\n"
    "  setp.gt.f32   %p105, %f174, %f179;\n"
    "  and.pred    %p106, %p104, %p105;\n"
    "  or.pred    %p107, %p100, %p106;\n"
    "  selp.u32   %r143, 1, 0, %p107;\n"
    "  selp.f32   %f180, %f174, %f179, %p106;\n"
    "  setp.ne.s32   %p108, %r142, 2;\n"
    "  setp.gt.f32   %p109, %f175, %f180;\n"
    "  and.pred    %p110, %p108, %p109;\n"
    "  selp.b32   %r144, 2, %r143, %p110;\n"
    "  selp.f32   %f181, %f175, %f180, %p110;\n"
    "  setp.ne.s32   %p111, %r142, 3;\n"
    "  setp.gt.f32   %p112, %f176, %f181;\n"
    "  and.pred    %p113, %p111, %p112;\n"
    "  selp.b32   %r145, 3, %r144, %p113;\n"
    "  min.u32   %r146, %r142, %r145;\n"
    "  max.u32   %r147, %r142, %r145;\n"
    "  setp.eq.s32   %p114, %r146, 0;\n"
    "  setp.eq.s32   %p115, %r146, 1;\n"
    "  setp.eq.s32   %p116, %r146, 2;\n"
    "  selp.b32   %r148, %r123, %r139, %p116;\n"
    "  selp.b32   %r149, %r138, %r148, %p115;\n"
    "  selp.b32   %r150, %r122, %r149, %p114;\n"
    "  setp.eq.s32   %p117, %r147, 0;\n"
    "  setp.eq.s32   %p118, %r147, 1;\n"
    "  setp.eq.s32   %p119, %r147, 2;\n"
    "  selp.b32   %r151, %r123, %r139, %p119;\n"
    "  selp.b32   %r152, %r138, %r151, %p118;\n"
    "  shl.b32   %r153, %r147, 2;\n"
    "  or.b32    %r154, %r153, %r146;\n"
    "  cvt.u16.u32   %rs21, %r124;\n"
    "  shr.u32   %r155, %r124, 16;\n"
    "  cvt.u16.u32   %rs22, %r155;\n"
    "  cvt.u16.u32   %rs23, %r125;\n"
    "  shr.u32   %r156, %r125, 16;\n"
    "  cvt.u16.u32   %rs24, %r156;\n"
    "  ld.global.nc.v4.f32   {%f182, %f183, %f184, %f185}, [%rd13+16];\n"
    "  cvt.f32.f16 %f129, %rs21;\n"
    "  abs.f32 %f130, %f129;\n"
    "  mul.f32   %f190, %f182, %f130;\n"
    "  cvt.f32.f16 %f132, %rs22;\n"
    "  abs.f32 %f133, %f132;\n"
    "  mul.f32   %f191, %f183, %f133;\n"
    "  cvt.f32.f16 %f135, %rs23;\n"
    "  abs.f32 %f136, %f135;\n"
    "  mul.f32   %f192, %f184, %f136;\n"
    "  cvt.f32.f16 %f138, %rs24;\n"
    "  abs.f32 %f139, %f138;\n"
    "  mul.f32   %f193, %f185, %f139;\n"
    "  setp.gt.f32   %p120, %f191, %f190;\n"
    "  selp.u32   %r157, 1, 0, %p120;\n"
    "  selp.f32   %f194, %f191, %f190, %p120;\n"
    "  setp.gt.f32   %p121, %f192, %f194;\n"
    "  selp.b32   %r158, 2, %r157, %p121;\n"
    "  selp.f32   %f195, %f192, %f194, %p121;\n"
    "  setp.gt.f32   %p122, %f193, %f195;\n"
    "  selp.b32   %r159, 3, %r158, %p122;\n"
    "  setp.eq.s32   %p123, %r159, 0;\n"
    "  setp.ne.s32   %p124, %r159, 0;\n"
    "  setp.gt.f32   %p125, %f190, 0fBF800000;\n"
    "  and.pred    %p126, %p125, %p124;\n"
    "  selp.f32   %f196, %f190, 0fBF800000, %p126;\n"
    "  setp.ne.s32   %p127, %r159, 1;\n"
    "  setp.gt.f32   %p128, %f191, %f196;\n"
    "  and.pred    %p129, %p127, %p128;\n"
    "  or.pred    %p130, %p123, %p129;\n"
    "  selp.u32   %r160, 1, 0, %p130;\n"
    "  selp.f32   %f197, %f191, %f196, %p129;\n"
    "  setp.ne.s32   %p131, %r159, 2;\n"
    "  setp.gt.f32   %p132, %f192, %f197;\n"
    "  and.pred    %p133, %p131, %p132;\n"
    "  selp.b32   %r161, 2, %r160, %p133;\n"
    "  selp.f32   %f198, %f192, %f197, %p133;\n"
    "  setp.ne.s32   %p134, %r159, 3;\n"
    "  setp.gt.f32   %p135, %f193, %f198;\n"
    "  and.pred    %p136, %p134, %p135;\n"
    "  selp.b32   %r162, 3, %r161, %p136;\n"
    "  min.u32   %r163, %r159, %r162;\n"
    "  max.u32   %r164, %r159, %r162;\n"
    "  setp.eq.s32   %p137, %r163, 0;\n"
    "  setp.eq.s32   %p138, %r163, 1;\n"
    "  setp.eq.s32   %p139, %r163, 2;\n"
    "  selp.b32   %r165, %r125, %r156, %p139;\n"
    "  selp.b32   %r166, %r155, %r165, %p138;\n"
    "  selp.b32   %r167, %r124, %r166, %p137;\n"
    "  setp.eq.s32   %p140, %r164, 0;\n"
    "  setp.eq.s32   %p141, %r164, 1;\n"
    "  setp.eq.s32   %p142, %r164, 2;\n"
    "  selp.b32   %r168, %r125, %r156, %p142;\n"
    "  selp.b32   %r169, %r155, %r168, %p141;\n"
    "  shl.b32   %r170, %r164, 2;\n"
    "  or.b32    %r171, %r170, %r163;\n"
    "  cvt.u16.u32   %rs25, %r130;\n"
    "  shr.u32   %r172, %r130, 16;\n"
    "  cvt.u16.u32   %rs26, %r172;\n"
    "  cvt.u16.u32   %rs27, %r131;\n"
    "  shr.u32   %r173, %r131, 16;\n"
    "  cvt.u16.u32   %rs28, %r173;\n"
    "  ld.global.nc.v4.f32   {%f199, %f200, %f201, %f202}, [%rd13+32];\n"
    "  cvt.f32.f16 %f141, %rs25;\n"
    "  abs.f32 %f142, %f141;\n"
    "  mul.f32   %f207, %f199, %f142;\n"
    "  cvt.f32.f16 %f144, %rs26;\n"
    "  abs.f32 %f145, %f144;\n"
    "  mul.f32   %f208, %f200, %f145;\n"
    "  cvt.f32.f16 %f147, %rs27;\n"
    "  abs.f32 %f148, %f147;\n"
    "  mul.f32   %f209, %f201, %f148;\n"
    "  cvt.f32.f16 %f150, %rs28;\n"
    "  abs.f32 %f151, %f150;\n"
    "  mul.f32   %f210, %f202, %f151;\n"
    "  setp.gt.f32   %p143, %f208, %f207;\n"
    "  selp.u32   %r174, 1, 0, %p143;\n"
    "  selp.f32   %f211, %f208, %f207, %p143;\n"
    "  setp.gt.f32   %p144, %f209, %f211;\n"
    "  selp.b32   %r175, 2, %r174, %p144;\n"
    "  selp.f32   %f212, %f209, %f211, %p144;\n"
    "  setp.gt.f32   %p145, %f210, %f212;\n"
    "  selp.b32   %r176, 3, %r175, %p145;\n"
    "  setp.eq.s32   %p146, %r176, 0;\n"
    "  setp.ne.s32   %p147, %r176, 0;\n"
    "  setp.gt.f32   %p148, %f207, 0fBF800000;\n"
    "  and.pred    %p149, %p148, %p147;\n"
    "  selp.f32   %f213, %f207, 0fBF800000, %p149;\n"
    "  setp.ne.s32   %p150, %r176, 1;\n"
    "  setp.gt.f32   %p151, %f208, %f213;\n"
    "  and.pred    %p152, %p150, %p151;\n"
    "  or.pred    %p153, %p146, %p152;\n"
    "  selp.u32   %r177, 1, 0, %p153;\n"
    "  selp.f32   %f214, %f208, %f213, %p152;\n"
    "  setp.ne.s32   %p154, %r176, 2;\n"
    "  setp.gt.f32   %p155, %f209, %f214;\n"
    "  and.pred    %p156, %p154, %p155;\n"
    "  selp.b32   %r178, 2, %r177, %p156;\n"
    "  selp.f32   %f215, %f209, %f214, %p156;\n"
    "  setp.ne.s32   %p157, %r176, 3;\n"
    "  setp.gt.f32   %p158, %f210, %f215;\n"
    "  and.pred    %p159, %p157, %p158;\n"
    "  selp.b32   %r179, 3, %r178, %p159;\n"
    "  min.u32   %r180, %r176, %r179;\n"
    "  max.u32   %r181, %r176, %r179;\n"
    "  setp.eq.s32   %p160, %r180, 0;\n"
    "  setp.eq.s32   %p161, %r180, 1;\n"
    "  setp.eq.s32   %p162, %r180, 2;\n"
    "  selp.b32   %r182, %r131, %r173, %p162;\n"
    "  selp.b32   %r183, %r172, %r182, %p161;\n"
    "  selp.b32   %r184, %r130, %r183, %p160;\n"
    "  setp.eq.s32   %p163, %r181, 0;\n"
    "  setp.eq.s32   %p164, %r181, 1;\n"
    "  setp.eq.s32   %p165, %r181, 2;\n"
    "  selp.b32   %r185, %r131, %r173, %p165;\n"
    "  selp.b32   %r186, %r172, %r185, %p164;\n"
    "  shl.b32   %r187, %r181, 2;\n"
    "  or.b32    %r188, %r187, %r180;\n"
    "  cvt.u16.u32   %rs29, %r132;\n"
    "  shr.u32   %r189, %r132, 16;\n"
    "  cvt.u16.u32   %rs30, %r189;\n"
    "  cvt.u16.u32   %rs31, %r133;\n"
    "  shr.u32   %r190, %r133, 16;\n"
    "  cvt.u16.u32   %rs32, %r190;\n"
    "  ld.global.nc.v4.f32   {%f216, %f217, %f218, %f219}, [%rd13+48];\n"
    "  cvt.f32.f16 %f153, %rs29;\n"
    "  abs.f32 %f154, %f153;\n"
    "  mul.f32   %f224, %f216, %f154;\n"
    "  cvt.f32.f16 %f156, %rs30;\n"
    "  abs.f32 %f157, %f156;\n"
    "  mul.f32   %f225, %f217, %f157;\n"
    "  cvt.f32.f16 %f159, %rs31;\n"
    "  abs.f32 %f160, %f159;\n"
    "  mul.f32   %f226, %f218, %f160;\n"
    "  cvt.f32.f16 %f162, %rs32;\n"
    "  abs.f32 %f163, %f162;\n"
    "  mul.f32   %f227, %f219, %f163;\n"
    "  setp.gt.f32   %p166, %f225, %f224;\n"
    "  selp.u32   %r191, 1, 0, %p166;\n"
    "  selp.f32   %f228, %f225, %f224, %p166;\n"
    "  setp.gt.f32   %p167, %f226, %f228;\n"
    "  selp.b32   %r192, 2, %r191, %p167;\n"
    "  selp.f32   %f229, %f226, %f228, %p167;\n"
    "  setp.gt.f32   %p168, %f227, %f229;\n"
    "  selp.b32   %r193, 3, %r192, %p168;\n"
    "  setp.eq.s32   %p169, %r193, 0;\n"
    "  setp.ne.s32   %p170, %r193, 0;\n"
    "  setp.gt.f32   %p171, %f224, 0fBF800000;\n"
    "  and.pred    %p172, %p171, %p170;\n"
    "  selp.f32   %f230, %f224, 0fBF800000, %p172;\n"
    "  setp.ne.s32   %p173, %r193, 1;\n"
    "  setp.gt.f32   %p174, %f225, %f230;\n"
    "  and.pred    %p175, %p173, %p174;\n"
    "  or.pred    %p176, %p169, %p175;\n"
    "  selp.u32   %r194, 1, 0, %p176;\n"
    "  selp.f32   %f231, %f225, %f230, %p175;\n"
    "  setp.ne.s32   %p177, %r193, 2;\n"
    "  setp.gt.f32   %p178, %f226, %f231;\n"
    "  and.pred    %p179, %p177, %p178;\n"
    "  selp.b32   %r195, 2, %r194, %p179;\n"
    "  selp.f32   %f232, %f226, %f231, %p179;\n"
    "  setp.ne.s32   %p180, %r193, 3;\n"
    "  setp.gt.f32   %p181, %f227, %f232;\n"
    "  and.pred    %p182, %p180, %p181;\n"
    "  selp.b32   %r196, 3, %r195, %p182;\n"
    "  min.u32   %r197, %r193, %r196;\n"
    "  max.u32   %r198, %r193, %r196;\n"
    "  setp.eq.s32   %p183, %r197, 0;\n"
    "  setp.eq.s32   %p184, %r197, 1;\n"
    "  setp.eq.s32   %p185, %r197, 2;\n"
    "  selp.b32   %r199, %r133, %r190, %p185;\n"
    "  selp.b32   %r200, %r189, %r199, %p184;\n"
    "  selp.b32   %r201, %r132, %r200, %p183;\n"
    "  setp.eq.s32   %p186, %r198, 0;\n"
    "  setp.eq.s32   %p187, %r198, 1;\n"
    "  setp.eq.s32   %p188, %r198, 2;\n"
    "  selp.b32   %r202, %r133, %r190, %p188;\n"
    "  selp.b32   %r203, %r189, %r202, %p187;\n"
    "  shl.b32   %r204, %r198, 2;\n"
    "  or.b32    %r205, %r204, %r197;\n"
    "  and.b32    %r206, %r150, 65535;\n"
    "  selp.b32   %r207, %r122, %r152, %p117;\n"
    "  prmt.b32   %r208, %r207, %r206, 4180;\n"
    "  and.b32    %r209, %r167, 65535;\n"
    "  selp.b32   %r210, %r124, %r169, %p140;\n"
    "  prmt.b32   %r211, %r210, %r209, 4180;\n"
    "  and.b32    %r212, %r184, 65535;\n"
    "  selp.b32   %r213, %r130, %r186, %p163;\n"
    "  prmt.b32   %r214, %r213, %r212, 4180;\n"
    "  and.b32    %r215, %r201, 65535;\n"
    "  selp.b32   %r216, %r132, %r203, %p186;\n"
    "  prmt.b32   %r217, %r216, %r215, 4180;\n"
    "  st.global.u32   [%rd47], %r208;\n"
    "  st.global.u32   [%rd47+4], %r211;\n"
    "  st.global.u32   [%rd47+8], %r214;\n"
    "  st.global.u32   [%rd47+12], %r217;\n"
    "  shl.b32   %r218, %r171, 4;\n"
    "  or.b32    %r219, %r154, %r218;\n"
    "  shl.b32   %r220, %r188, 8;\n"
    "  or.b32    %r221, %r219, %r220;\n"
    "  shl.b32   %r222, %r205, 12;\n"
    "  or.b32    %r223, %r221, %r222;\n"
    "  shl.b32   %r226, %r223, 16;\n"
    "$L__BB3_8:\n"
    "  cvta.to.global.u64   %rd48, %rd15;\n"
    "  shl.b64   %rd49, %rd3, 2;\n"
    "  add.s64   %rd50, %rd48, %rd49;\n"
    "  or.b32    %r224, %r226, %r225;\n"
    "  st.global.u32   [%rd50], %r224;\n"
    "$L__BB3_9:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_sp24_apply_lora_bf16(\n"
    "  .param .u64 qs_sp24_apply_lora_bf16_param_0,\n"
    "  .param .u64 qs_sp24_apply_lora_bf16_param_1,\n"
    "  .param .u64 qs_sp24_apply_lora_bf16_param_2,\n"
    "  .param .u64 qs_sp24_apply_lora_bf16_param_3,\n"
    "  .param .u64 qs_sp24_apply_lora_bf16_param_4,\n"
    "  .param .u32 qs_sp24_apply_lora_bf16_param_5,\n"
    "  .param .u32 qs_sp24_apply_lora_bf16_param_6,\n"
    "  .param .u32 qs_sp24_apply_lora_bf16_param_7,\n"
    "  .param .f32 qs_sp24_apply_lora_bf16_param_8\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<19>;\n"
    "  .reg .b16   %rs<83>;\n"
    "  .reg .f32   %f<156>;\n"
    "  .reg .b32   %r<233>;\n"
    "  .reg .b64   %rd<197>;\n"
    "  ld.param.u64   %rd27, [qs_sp24_apply_lora_bf16_param_0];\n"
    "  ld.param.u64   %rd25, [qs_sp24_apply_lora_bf16_param_1];\n"
    "  ld.param.u64   %rd26, [qs_sp24_apply_lora_bf16_param_2];\n"
    "  ld.param.u64   %rd28, [qs_sp24_apply_lora_bf16_param_3];\n"
    "  ld.param.u64   %rd29, [qs_sp24_apply_lora_bf16_param_4];\n"
    "  ld.param.u32   %r27, [qs_sp24_apply_lora_bf16_param_5];\n"
    "  ld.param.u32   %r28, [qs_sp24_apply_lora_bf16_param_6];\n"
    "  ld.param.u32   %r29, [qs_sp24_apply_lora_bf16_param_7];\n"
    "  ld.param.f32   %f33, [qs_sp24_apply_lora_bf16_param_8];\n"
    "  cvta.to.global.u64   %rd1, %rd28;\n"
    "  cvta.to.global.u64   %rd2, %rd29;\n"
    "  cvta.to.global.u64   %rd3, %rd27;\n"
    "  mov.u32 %r30, %ctaid.x;\n"
    "  mov.u32 %r31, %ntid.x;\n"
    "  mul.wide.u32   %rd30, %r31, %r30;\n"
    "  mov.u32 %r32, %tid.x;\n"
    "  cvt.u64.u32   %rd31, %r32;\n"
    "  add.s64   %rd4, %rd30, %rd31;\n"
    "  shr.s32   %r33, %r28, 4;\n"
    "  cvt.s64.s32   %rd5, %r33;\n"
    "  add.s32   %r34, %r27, 15;\n"
    "  shr.s32   %r35, %r34, 4;\n"
    "  shl.b32   %r36, %r35, 3;\n"
    "  mul.wide.s32   %rd32, %r36, %r33;\n"
    "  setp.ge.u64   %p1, %rd4, %rd32;\n"
    "  @%p1 bra   $L__BB4_28;\n"
    "  or.b64    %rd33, %rd4, %rd5;\n"
    "  and.b64    %rd34, %rd33, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd34, 0;\n"
    "  @%p2 bra   $L__BB4_3;\n"
    "  div.u64   %rd196, %rd4, %rd5;\n"
    "  bra.uni   $L__BB4_4;\n"
    "$L__BB4_3:\n"
    "  cvt.u32.u64   %r37, %rd5;\n"
    "  cvt.u32.u64   %r38, %rd4;\n"
    "  div.u32   %r39, %r38, %r37;\n"
    "  cvt.u64.u32   %rd196, %r39;\n"
    "$L__BB4_4:\n"
    "  mul.lo.s64   %rd35, %rd196, %rd5;\n"
    "  sub.s64   %rd9, %rd4, %rd35;\n"
    "  shr.u64   %rd36, %rd196, 3;\n"
    "  and.b64    %rd37, %rd196, 7;\n"
    "  bfi.b64   %rd10, %rd36, %rd37, 4, 60;\n"
    "  cvt.u32.u64   %r40, %rd10;\n"
    "  add.s32   %r1, %r40, 8;\n"
    "  cvta.to.global.u64   %rd38, %rd25;\n"
    "  shl.b64   %rd39, %rd4, 2;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  ld.global.nc.u32   %r2, [%rd40];\n"
    "  cvt.u32.u64   %r41, %rd9;\n"
    "  shl.b32   %r3, %r41, 4;\n"
    "  setp.ge.s32   %p3, %r40, %r27;\n"
    "  @%p3 bra   $L__BB4_16;\n"
    "  cvt.s64.s32   %rd41, %rd10;\n"
    "  shr.s32   %r42, %r28, 1;\n"
    "  cvt.s64.s32   %rd42, %r42;\n"
    "  mul.lo.s64   %rd43, %rd41, %rd42;\n"
    "  shl.b64   %rd44, %rd9, 3;\n"
    "  add.s64   %rd11, %rd43, %rd44;\n"
    "  cvt.s64.s32   %rd45, %r29;\n"
    "  mul.lo.s64   %rd12, %rd41, %rd45;\n"
    "  setp.eq.s32   %p4, %r29, 0;\n"
    "  @%p4 bra   $L__BB4_15;\n"
    "  and.b32    %r4, %r29, 3;\n"
    "  sub.s32   %r5, %r29, %r4;\n"
    "  and.b32    %r6, %r2, 65535;\n"
    "  mov.u32   %r43, 0;\n"
    "  mov.u32   %r225, %r43;\n"
    "$L__BB4_7:\n"
    "  add.s32   %r45, %r29, -1;\n"
    "  setp.lt.u32   %p5, %r45, 3;\n"
    "  shl.b32   %r8, %r225, 2;\n"
    "  add.s32   %r9, %r8, %r3;\n"
    "  mov.f32   %f147, 0f00000000;\n"
    "  mov.u32   %r228, %r43;\n"
    "  mov.f32   %f146, %f147;\n"
    "  @%p5 bra   $L__BB4_10;\n"
    "  shr.u32   %r47, %r6, %r8;\n"
    "  cvt.u64.u32   %rd13, %r28;\n"
    "  cvta.to.global.u64   %rd14, %rd26;\n"
    "  and.b32    %r48, %r47, 3;\n"
    "  add.s32   %r49, %r48, %r9;\n"
    "  cvt.u64.u32   %rd15, %r49;\n"
    "  and.b32    %r50, %r47, 12;\n"
    "  shr.u32   %r51, %r50, 2;\n"
    "  add.s32   %r52, %r51, %r9;\n"
    "  cvt.u64.u32   %rd16, %r52;\n"
    "  mov.f32   %f147, 0f00000000;\n"
    "  mov.u32   %r228, 0;\n"
    "  mov.u32   %r227, %r5;\n"
    "$L__BB4_9:\n"
    "  cvt.u64.u32   %rd46, %r228;\n"
    "  add.s64   %rd47, %rd12, %rd46;\n"
    "  shl.b64   %rd48, %rd47, 1;\n"
    "  add.s64   %rd49, %rd1, %rd48;\n"
    "  ld.global.nc.u16   %rs1, [%rd49];\n"
    "  cvt.u32.u16   %r65, %rs1;\n"
    "  shl.b32   %r53, %r65, 16;\n"
    "  mov.b32 %f39, %r53;\n"
    "  mul.lo.s64   %rd50, %rd46, %rd13;\n"
    "  add.s64   %rd51, %rd50, %rd15;\n"
    "  shl.b64   %rd52, %rd51, 1;\n"
    "  add.s64   %rd53, %rd14, %rd52;\n"
    "  ld.global.nc.u16   %rs2, [%rd53];\n"
    "  cvt.u32.u16   %r66, %rs2;\n"
    "  shl.b32   %r54, %r66, 16;\n"
    "  mov.b32 %f40, %r54;\n"
    "  fma.rn.f32   %f51, %f39, %f40, %f146;\n"
    "  add.s64   %rd54, %rd50, %rd16;\n"
    "  shl.b64   %rd55, %rd54, 1;\n"
    "  add.s64   %rd56, %rd14, %rd55;\n"
    "  ld.global.nc.u16   %rs3, [%rd56];\n"
    "  cvt.u32.u16   %r67, %rs3;\n"
    "  shl.b32   %r55, %r67, 16;\n"
    "  mov.b32 %f41, %r55;\n"
    "  fma.rn.f32   %f52, %f39, %f41, %f147;\n"
    "  add.s32   %r68, %r228, 1;\n"
    "  cvt.u64.u32   %rd57, %r68;\n"
    "  ld.global.nc.u16   %rs4, [%rd49+2];\n"
    "  cvt.u32.u16   %r69, %rs4;\n"
    "  shl.b32   %r56, %r69, 16;\n"
    "  mov.b32 %f42, %r56;\n"
    "  mul.lo.s64   %rd58, %rd57, %rd13;\n"
    "  add.s64   %rd59, %rd58, %rd15;\n"
    "  shl.b64   %rd60, %rd59, 1;\n"
    "  add.s64   %rd61, %rd14, %rd60;\n"
    "  ld.global.nc.u16   %rs5, [%rd61];\n"
    "  cvt.u32.u16   %r70, %rs5;\n"
    "  shl.b32   %r57, %r70, 16;\n"
    "  mov.b32 %f43, %r57;\n"
    "  fma.rn.f32   %f53, %f42, %f43, %f51;\n"
    "  add.s64   %rd62, %rd58, %rd16;\n"
    "  shl.b64   %rd63, %rd62, 1;\n"
    "  add.s64   %rd64, %rd14, %rd63;\n"
    "  ld.global.nc.u16   %rs6, [%rd64];\n"
    "  cvt.u32.u16   %r71, %rs6;\n"
    "  shl.b32   %r58, %r71, 16;\n"
    "  mov.b32 %f44, %r58;\n"
    "  fma.rn.f32   %f54, %f42, %f44, %f52;\n"
    "  add.s32   %r72, %r228, 2;\n"
    "  cvt.u64.u32   %rd65, %r72;\n"
    "  ld.global.nc.u16   %rs7, [%rd49+4];\n"
    "  cvt.u32.u16   %r73, %rs7;\n"
    "  shl.b32   %r59, %r73, 16;\n"
    "  mov.b32 %f45, %r59;\n"
    "  mul.lo.s64   %rd66, %rd65, %rd13;\n"
    "  add.s64   %rd67, %rd66, %rd15;\n"
    "  shl.b64   %rd68, %rd67, 1;\n"
    "  add.s64   %rd69, %rd14, %rd68;\n"
    "  ld.global.nc.u16   %rs8, [%rd69];\n"
    "  cvt.u32.u16   %r74, %rs8;\n"
    "  shl.b32   %r60, %r74, 16;\n"
    "  mov.b32 %f46, %r60;\n"
    "  fma.rn.f32   %f55, %f45, %f46, %f53;\n"
    "  add.s64   %rd70, %rd66, %rd16;\n"
    "  shl.b64   %rd71, %rd70, 1;\n"
    "  add.s64   %rd72, %rd14, %rd71;\n"
    "  ld.global.nc.u16   %rs9, [%rd72];\n"
    "  cvt.u32.u16   %r75, %rs9;\n"
    "  shl.b32   %r61, %r75, 16;\n"
    "  mov.b32 %f47, %r61;\n"
    "  fma.rn.f32   %f56, %f45, %f47, %f54;\n"
    "  add.s32   %r76, %r228, 3;\n"
    "  cvt.u64.u32   %rd73, %r76;\n"
    "  ld.global.nc.u16   %rs10, [%rd49+6];\n"
    "  cvt.u32.u16   %r77, %rs10;\n"
    "  shl.b32   %r62, %r77, 16;\n"
    "  mov.b32 %f48, %r62;\n"
    "  mul.lo.s64   %rd74, %rd73, %rd13;\n"
    "  add.s64   %rd75, %rd74, %rd15;\n"
    "  shl.b64   %rd76, %rd75, 1;\n"
    "  add.s64   %rd77, %rd14, %rd76;\n"
    "  ld.global.nc.u16   %rs11, [%rd77];\n"
    "  cvt.u32.u16   %r78, %rs11;\n"
    "  shl.b32   %r63, %r78, 16;\n"
    "  mov.b32 %f49, %r63;\n"
    "  fma.rn.f32   %f146, %f48, %f49, %f55;\n"
    "  add.s64   %rd78, %rd74, %rd16;\n"
    "  shl.b64   %rd79, %rd78, 1;\n"
    "  add.s64   %rd80, %rd14, %rd79;\n"
    "  ld.global.nc.u16   %rs12, [%rd80];\n"
    "  cvt.u32.u16   %r79, %rs12;\n"
    "  shl.b32   %r64, %r79, 16;\n"
    "  mov.b32 %f50, %r64;\n"
    "  fma.rn.f32   %f147, %f48, %f50, %f56;\n"
    "  add.s32   %r228, %r228, 4;\n"
    "  add.s32   %r227, %r227, -4;\n"
    "  setp.ne.s32   %p6, %r227, 0;\n"
    "  @%p6 bra   $L__BB4_9;\n"
    "$L__BB4_10:\n"
    "  setp.eq.s32   %p7, %r4, 0;\n"
    "  @%p7 bra   $L__BB4_14;\n"
    "  setp.eq.s32   %p8, %r4, 1;\n"
    "  cvt.u64.u32   %rd81, %r228;\n"
    "  add.s64   %rd82, %rd12, %rd81;\n"
    "  shl.b64   %rd83, %rd82, 1;\n"
    "  add.s64   %rd17, %rd1, %rd83;\n"
    "  ld.global.nc.u16   %rs13, [%rd17];\n"
    "  cvt.u32.u16   %r83, %rs13;\n"
    "  shl.b32   %r80, %r83, 16;\n"
    "  mov.b32 %f57, %r80;\n"
    "  mul.wide.u32   %rd84, %r228, %r28;\n"
    "  shr.u32   %r86, %r6, %r8;\n"
    "  and.b32    %r87, %r86, 3;\n"
    "  add.s32   %r88, %r87, %r9;\n"
    "  cvt.u64.u32   %rd85, %r88;\n"
    "  add.s64   %rd86, %rd84, %rd85;\n"
    "  cvta.to.global.u64   %rd87, %rd26;\n"
    "  shl.b64   %rd88, %rd86, 1;\n"
    "  add.s64   %rd89, %rd87, %rd88;\n"
    "  ld.global.nc.u16   %rs14, [%rd89];\n"
    "  cvt.u32.u16   %r89, %rs14;\n"
    "  shl.b32   %r81, %r89, 16;\n"
    "  mov.b32 %f58, %r81;\n"
    "  fma.rn.f32   %f146, %f57, %f58, %f146;\n"
    "  and.b32    %r90, %r86, 12;\n"
    "  shr.u32   %r91, %r90, 2;\n"
    "  add.s32   %r92, %r91, %r9;\n"
    "  cvt.u64.u32   %rd90, %r92;\n"
    "  add.s64   %rd91, %rd84, %rd90;\n"
    "  shl.b64   %rd92, %rd91, 1;\n"
    "  add.s64   %rd93, %rd87, %rd92;\n"
    "  ld.global.nc.u16   %rs15, [%rd93];\n"
    "  cvt.u32.u16   %r93, %rs15;\n"
    "  shl.b32   %r82, %r93, 16;\n"
    "  mov.b32 %f59, %r82;\n"
    "  fma.rn.f32   %f147, %f57, %f59, %f147;\n"
    "  @%p8 bra   $L__BB4_14;\n"
    "  setp.eq.s32   %p9, %r4, 2;\n"
    "  add.s32   %r97, %r228, 1;\n"
    "  ld.global.nc.u16   %rs16, [%rd17+2];\n"
    "  cvt.u32.u16   %r98, %rs16;\n"
    "  shl.b32   %r94, %r98, 16;\n"
    "  mov.b32 %f60, %r94;\n"
    "  mul.wide.u32   %rd94, %r97, %r28;\n"
    "  add.s64   %rd96, %rd94, %rd85;\n"
    "  shl.b64   %rd98, %rd96, 1;\n"
    "  add.s64   %rd99, %rd87, %rd98;\n"
    "  ld.global.nc.u16   %rs17, [%rd99];\n"
    "  cvt.u32.u16   %r104, %rs17;\n"
    "  shl.b32   %r95, %r104, 16;\n"
    "  mov.b32 %f61, %r95;\n"
    "  fma.rn.f32   %f146, %f60, %f61, %f146;\n"
    "  add.s64   %rd101, %rd94, %rd90;\n"
    "  shl.b64   %rd102, %rd101, 1;\n"
    "  add.s64   %rd103, %rd87, %rd102;\n"
    "  ld.global.nc.u16   %rs18, [%rd103];\n"
    "  cvt.u32.u16   %r108, %rs18;\n"
    "  shl.b32   %r96, %r108, 16;\n"
    "  mov.b32 %f62, %r96;\n"
    "  fma.rn.f32   %f147, %f60, %f62, %f147;\n"
    "  @%p9 bra   $L__BB4_14;\n"
    "  add.s32   %r112, %r228, 2;\n"
    "  ld.global.nc.u16   %rs19, [%rd17+4];\n"
    "  cvt.u32.u16   %r113, %rs19;\n"
    "  shl.b32   %r109, %r113, 16;\n"
    "  mov.b32 %f63, %r109;\n"
    "  mul.wide.u32   %rd104, %r112, %r28;\n"
    "  add.s64   %rd106, %rd104, %rd85;\n"
    "  shl.b64   %rd108, %rd106, 1;\n"
    "  add.s64   %rd109, %rd87, %rd108;\n"
    "  ld.global.nc.u16   %rs20, [%rd109];\n"
    "  cvt.u32.u16   %r119, %rs20;\n"
    "  shl.b32   %r110, %r119, 16;\n"
    "  mov.b32 %f64, %r110;\n"
    "  fma.rn.f32   %f146, %f63, %f64, %f146;\n"
    "  add.s64   %rd111, %rd104, %rd90;\n"
    "  shl.b64   %rd112, %rd111, 1;\n"
    "  add.s64   %rd113, %rd87, %rd112;\n"
    "  ld.global.nc.u16   %rs21, [%rd113];\n"
    "  cvt.u32.u16   %r123, %rs21;\n"
    "  shl.b32   %r111, %r123, 16;\n"
    "  mov.b32 %f65, %r111;\n"
    "  fma.rn.f32   %f147, %f63, %f65, %f147;\n"
    "$L__BB4_14:\n"
    "  shl.b32   %r126, %r225, 1;\n"
    "  cvt.u64.u32   %rd114, %r126;\n"
    "  add.s64   %rd115, %rd11, %rd114;\n"
    "  shl.b64   %rd116, %rd115, 1;\n"
    "  add.s64   %rd117, %rd3, %rd116;\n"
    "  ld.global.nc.u16   %rs24, [%rd117];\n"
    "  cvt.u32.u16   %r127, %rs24;\n"
    "  shl.b32   %r124, %r127, 16;\n"
    "  mov.b32 %f66, %r124;\n"
    "  fma.rn.f32   %f67, %f146, %f33, %f66;\n"
    "  cvt.rn.bf16.f32 %rs22, %f67;\n"
    "  add.s64   %rd118, %rd2, %rd116;\n"
    "  st.global.u16   [%rd118], %rs22;\n"
    "  ld.global.nc.u16   %rs25, [%rd117+2];\n"
    "  cvt.u32.u16   %r128, %rs25;\n"
    "  shl.b32   %r125, %r128, 16;\n"
    "  mov.b32 %f68, %r125;\n"
    "  fma.rn.f32   %f69, %f147, %f33, %f68;\n"
    "  cvt.rn.bf16.f32 %rs23, %f69;\n"
    "  st.global.u16   [%rd118+2], %rs23;\n"
    "  add.s32   %r225, %r225, 1;\n"
    "  setp.lt.u32   %p10, %r225, 4;\n"
    "  @%p10 bra   $L__BB4_7;\n"
    "  bra.uni   $L__BB4_16;\n"
    "$L__BB4_15:\n"
    "  shl.b64   %rd119, %rd11, 1;\n"
    "  add.s64   %rd120, %rd3, %rd119;\n"
    "  ld.global.nc.u16   %rs34, [%rd120];\n"
    "  cvt.u32.u16   %r137, %rs34;\n"
    "  shl.b32   %r129, %r137, 16;\n"
    "  mov.b32 %f70, %r129;\n"
    "  mul.f32   %f86, %f33, 0f00000000;\n"
    "  add.f32   %f71, %f86, %f70;\n"
    "  cvt.rn.bf16.f32 %rs26, %f71;\n"
    "  add.s64   %rd121, %rd2, %rd119;\n"
    "  st.global.u16   [%rd121], %rs26;\n"
    "  ld.global.nc.u16   %rs35, [%rd120+2];\n"
    "  cvt.u32.u16   %r138, %rs35;\n"
    "  shl.b32   %r130, %r138, 16;\n"
    "  mov.b32 %f72, %r130;\n"
    "  add.f32   %f73, %f86, %f72;\n"
    "  cvt.rn.bf16.f32 %rs27, %f73;\n"
    "  st.global.u16   [%rd121+2], %rs27;\n"
    "  ld.global.nc.u16   %rs36, [%rd120+4];\n"
    "  cvt.u32.u16   %r139, %rs36;\n"
    "  shl.b32   %r131, %r139, 16;\n"
    "  mov.b32 %f74, %r131;\n"
    "  add.f32   %f75, %f86, %f74;\n"
    "  cvt.rn.bf16.f32 %rs28, %f75;\n"
    "  st.global.u16   [%rd121+4], %rs28;\n"
    "  ld.global.nc.u16   %rs37, [%rd120+6];\n"
    "  cvt.u32.u16   %r140, %rs37;\n"
    "  shl.b32   %r132, %r140, 16;\n"
    "  mov.b32 %f76, %r132;\n"
    "  add.f32   %f77, %f86, %f76;\n"
    "  cvt.rn.bf16.f32 %rs29, %f77;\n"
    "  st.global.u16   [%rd121+6], %rs29;\n"
    "  ld.global.nc.u16   %rs38, [%rd120+8];\n"
    "  cvt.u32.u16   %r141, %rs38;\n"
    "  shl.b32   %r133, %r141, 16;\n"
    "  mov.b32 %f78, %r133;\n"
    "  add.f32   %f79, %f86, %f78;\n"
    "  cvt.rn.bf16.f32 %rs30, %f79;\n"
    "  st.global.u16   [%rd121+8], %rs30;\n"
    "  ld.global.nc.u16   %rs39, [%rd120+10];\n"
    "  cvt.u32.u16   %r142, %rs39;\n"
    "  shl.b32   %r134, %r142, 16;\n"
    "  mov.b32 %f80, %r134;\n"
    "  add.f32   %f81, %f86, %f80;\n"
    "  cvt.rn.bf16.f32 %rs31, %f81;\n"
    "  st.global.u16   [%rd121+10], %rs31;\n"
    "  ld.global.nc.u16   %rs40, [%rd120+12];\n"
    "  cvt.u32.u16   %r143, %rs40;\n"
    "  shl.b32   %r135, %r143, 16;\n"
    "  mov.b32 %f82, %r135;\n"
    "  add.f32   %f83, %f86, %f82;\n"
    "  cvt.rn.bf16.f32 %rs32, %f83;\n"
    "  st.global.u16   [%rd121+12], %rs32;\n"
    "  ld.global.nc.u16   %rs41, [%rd120+14];\n"
    "  cvt.u32.u16   %r144, %rs41;\n"
    "  shl.b32   %r136, %r144, 16;\n"
    "  mov.b32 %f84, %r136;\n"
    "  add.f32   %f85, %f86, %f84;\n"
    "  cvt.rn.bf16.f32 %rs33, %f85;\n"
    "  st.global.u16   [%rd121+14], %rs33;\n"
    "$L__BB4_16:\n"
    "  setp.ge.s32   %p11, %r1, %r27;\n"
    "  @%p11 bra   $L__BB4_28;\n"
    "  shr.s32   %r145, %r28, 1;\n"
    "  mul.wide.s32   %rd122, %r1, %r145;\n"
    "  shl.b64   %rd123, %rd9, 3;\n"
    "  add.s64   %rd18, %rd122, %rd123;\n"
    "  mul.wide.s32   %rd19, %r1, %r29;\n"
    "  cvt.u64.u32   %rd20, %r28;\n"
    "  setp.eq.s32   %p12, %r29, 0;\n"
    "  @%p12 bra   $L__BB4_27;\n"
    "  add.s32   %r16, %r29, -1;\n"
    "  and.b32    %r17, %r29, 3;\n"
    "  sub.s32   %r18, %r29, %r17;\n"
    "  shr.u32   %r19, %r2, 16;\n"
    "  mov.u32   %r146, 0;\n"
    "  mov.u32   %r229, %r146;\n"
    "$L__BB4_19:\n"
    "  shl.b32   %r148, %r229, 2;\n"
    "  shr.u32   %r149, %r19, %r148;\n"
    "  and.b32    %r150, %r149, 12;\n"
    "  add.s32   %r151, %r148, %r3;\n"
    "  and.b32    %r152, %r149, 3;\n"
    "  add.s32   %r153, %r152, %r151;\n"
    "  shr.u32   %r154, %r150, 2;\n"
    "  add.s32   %r155, %r154, %r151;\n"
    "  cvt.u64.u32   %rd21, %r153;\n"
    "  cvt.u64.u32   %rd22, %r155;\n"
    "  setp.lt.u32   %p13, %r16, 3;\n"
    "  mov.f32   %f155, 0f00000000;\n"
    "  mov.u32   %r232, %r146;\n"
    "  mov.f32   %f154, %f155;\n"
    "  @%p13 bra   $L__BB4_22;\n"
    "  cvta.to.global.u64   %rd23, %rd26;\n"
    "  mov.f32   %f155, 0f00000000;\n"
    "  mov.u32   %r232, 0;\n"
    "  mov.u32   %r231, %r18;\n"
    "$L__BB4_21:\n"
    "  cvt.u64.u32   %rd124, %r232;\n"
    "  add.s64   %rd125, %rd19, %rd124;\n"
    "  shl.b64   %rd126, %rd125, 1;\n"
    "  add.s64   %rd127, %rd1, %rd126;\n"
    "  ld.global.nc.u16   %rs42, [%rd127];\n"
    "  cvt.u32.u16   %r169, %rs42;\n"
    "  shl.b32   %r157, %r169, 16;\n"
    "  mov.b32 %f92, %r157;\n"
    "  mul.lo.s64   %rd128, %rd124, %rd20;\n"
    "  add.s64   %rd129, %rd128, %rd21;\n"
    "  shl.b64   %rd130, %rd129, 1;\n"
    "  add.s64   %rd131, %rd23, %rd130;\n"
    "  ld.global.nc.u16   %rs43, [%rd131];\n"
    "  cvt.u32.u16   %r170, %rs43;\n"
    "  shl.b32   %r158, %r170, 16;\n"
    "  mov.b32 %f93, %r158;\n"
    "  fma.rn.f32   %f104, %f92, %f93, %f154;\n"
    "  add.s64   %rd132, %rd128, %rd22;\n"
    "  shl.b64   %rd133, %rd132, 1;\n"
    "  add.s64   %rd134, %rd23, %rd133;\n"
    "  ld.global.nc.u16   %rs44, [%rd134];\n"
    "  cvt.u32.u16   %r171, %rs44;\n"
    "  shl.b32   %r159, %r171, 16;\n"
    "  mov.b32 %f94, %r159;\n"
    "  fma.rn.f32   %f105, %f92, %f94, %f155;\n"
    "  add.s32   %r172, %r232, 1;\n"
    "  cvt.u64.u32   %rd135, %r172;\n"
    "  ld.global.nc.u16   %rs45, [%rd127+2];\n"
    "  cvt.u32.u16   %r173, %rs45;\n"
    "  shl.b32   %r160, %r173, 16;\n"
    "  mov.b32 %f95, %r160;\n"
    "  mul.lo.s64   %rd136, %rd135, %rd20;\n"
    "  add.s64   %rd137, %rd136, %rd21;\n"
    "  shl.b64   %rd138, %rd137, 1;\n"
    "  add.s64   %rd139, %rd23, %rd138;\n"
    "  ld.global.nc.u16   %rs46, [%rd139];\n"
    "  cvt.u32.u16   %r174, %rs46;\n"
    "  shl.b32   %r161, %r174, 16;\n"
    "  mov.b32 %f96, %r161;\n"
    "  fma.rn.f32   %f106, %f95, %f96, %f104;\n"
    "  add.s64   %rd140, %rd136, %rd22;\n"
    "  shl.b64   %rd141, %rd140, 1;\n"
    "  add.s64   %rd142, %rd23, %rd141;\n"
    "  ld.global.nc.u16   %rs47, [%rd142];\n"
    "  cvt.u32.u16   %r175, %rs47;\n"
    "  shl.b32   %r162, %r175, 16;\n"
    "  mov.b32 %f97, %r162;\n"
    "  fma.rn.f32   %f107, %f95, %f97, %f105;\n"
    "  add.s32   %r176, %r232, 2;\n"
    "  cvt.u64.u32   %rd143, %r176;\n"
    "  ld.global.nc.u16   %rs48, [%rd127+4];\n"
    "  cvt.u32.u16   %r177, %rs48;\n"
    "  shl.b32   %r163, %r177, 16;\n"
    "  mov.b32 %f98, %r163;\n"
    "  mul.lo.s64   %rd144, %rd143, %rd20;\n"
    "  add.s64   %rd145, %rd144, %rd21;\n"
    "  shl.b64   %rd146, %rd145, 1;\n"
    "  add.s64   %rd147, %rd23, %rd146;\n"
    "  ld.global.nc.u16   %rs49, [%rd147];\n"
    "  cvt.u32.u16   %r178, %rs49;\n"
    "  shl.b32   %r164, %r178, 16;\n"
    "  mov.b32 %f99, %r164;\n"
    "  fma.rn.f32   %f108, %f98, %f99, %f106;\n"
    "  add.s64   %rd148, %rd144, %rd22;\n"
    "  shl.b64   %rd149, %rd148, 1;\n"
    "  add.s64   %rd150, %rd23, %rd149;\n"
    "  ld.global.nc.u16   %rs50, [%rd150];\n"
    "  cvt.u32.u16   %r179, %rs50;\n"
    "  shl.b32   %r165, %r179, 16;\n"
    "  mov.b32 %f100, %r165;\n"
    "  fma.rn.f32   %f109, %f98, %f100, %f107;\n"
    "  add.s32   %r180, %r232, 3;\n"
    "  cvt.u64.u32   %rd151, %r180;\n"
    "  ld.global.nc.u16   %rs51, [%rd127+6];\n"
    "  cvt.u32.u16   %r181, %rs51;\n"
    "  shl.b32   %r166, %r181, 16;\n"
    "  mov.b32 %f101, %r166;\n"
    "  mul.lo.s64   %rd152, %rd151, %rd20;\n"
    "  add.s64   %rd153, %rd152, %rd21;\n"
    "  shl.b64   %rd154, %rd153, 1;\n"
    "  add.s64   %rd155, %rd23, %rd154;\n"
    "  ld.global.nc.u16   %rs52, [%rd155];\n"
    "  cvt.u32.u16   %r182, %rs52;\n"
    "  shl.b32   %r167, %r182, 16;\n"
    "  mov.b32 %f102, %r167;\n"
    "  fma.rn.f32   %f154, %f101, %f102, %f108;\n"
    "  add.s64   %rd156, %rd152, %rd22;\n"
    "  shl.b64   %rd157, %rd156, 1;\n"
    "  add.s64   %rd158, %rd23, %rd157;\n"
    "  ld.global.nc.u16   %rs53, [%rd158];\n"
    "  cvt.u32.u16   %r183, %rs53;\n"
    "  shl.b32   %r168, %r183, 16;\n"
    "  mov.b32 %f103, %r168;\n"
    "  fma.rn.f32   %f155, %f101, %f103, %f109;\n"
    "  add.s32   %r232, %r232, 4;\n"
    "  add.s32   %r231, %r231, -4;\n"
    "  setp.ne.s32   %p14, %r231, 0;\n"
    "  @%p14 bra   $L__BB4_21;\n"
    "$L__BB4_22:\n"
    "  setp.eq.s32   %p15, %r17, 0;\n"
    "  @%p15 bra   $L__BB4_26;\n"
    "  setp.eq.s32   %p16, %r17, 1;\n"
    "  cvt.u64.u32   %rd159, %r232;\n"
    "  add.s64   %rd160, %rd19, %rd159;\n"
    "  shl.b64   %rd161, %rd160, 1;\n"
    "  add.s64   %rd24, %rd1, %rd161;\n"
    "  ld.global.nc.u16   %rs54, [%rd24];\n"
    "  cvt.u32.u16   %r187, %rs54;\n"
    "  shl.b32   %r184, %r187, 16;\n"
    "  mov.b32 %f110, %r184;\n"
    "  mul.lo.s64   %rd162, %rd159, %rd20;\n"
    "  add.s64   %rd163, %rd162, %rd21;\n"
    "  cvta.to.global.u64   %rd164, %rd26;\n"
    "  shl.b64   %rd165, %rd163, 1;\n"
    "  add.s64   %rd166, %rd164, %rd165;\n"
    "  ld.global.nc.u16   %rs55, [%rd166];\n"
    "  cvt.u32.u16   %r188, %rs55;\n"
    "  shl.b32   %r185, %r188, 16;\n"
    "  mov.b32 %f111, %r185;\n"
    "  fma.rn.f32   %f154, %f110, %f111, %f154;\n"
    "  add.s64   %rd167, %rd162, %rd22;\n"
    "  shl.b64   %rd168, %rd167, 1;\n"
    "  add.s64   %rd169, %rd164, %rd168;\n"
    "  ld.global.nc.u16   %rs56, [%rd169];\n"
    "  cvt.u32.u16   %r189, %rs56;\n"
    "  shl.b32   %r186, %r189, 16;\n"
    "  mov.b32 %f112, %r186;\n"
    "  fma.rn.f32   %f155, %f110, %f112, %f155;\n"
    "  @%p16 bra   $L__BB4_26;\n"
    "  setp.eq.s32   %p17, %r17, 2;\n"
    "  add.s32   %r193, %r232, 1;\n"
    "  cvt.u64.u32   %rd170, %r193;\n"
    "  ld.global.nc.u16   %rs57, [%rd24+2];\n"
    "  cvt.u32.u16   %r194, %rs57;\n"
    "  shl.b32   %r190, %r194, 16;\n"
    "  mov.b32 %f113, %r190;\n"
    "  mul.lo.s64   %rd171, %rd170, %rd20;\n"
    "  add.s64   %rd172, %rd171, %rd21;\n"
    "  shl.b64   %rd174, %rd172, 1;\n"
    "  add.s64   %rd175, %rd164, %rd174;\n"
    "  ld.global.nc.u16   %rs58, [%rd175];\n"
    "  cvt.u32.u16   %r195, %rs58;\n"
    "  shl.b32   %r191, %r195, 16;\n"
    "  mov.b32 %f114, %r191;\n"
    "  fma.rn.f32   %f154, %f113, %f114, %f154;\n"
    "  add.s64   %rd176, %rd171, %rd22;\n"
    "  shl.b64   %rd177, %rd176, 1;\n"
    "  add.s64   %rd178, %rd164, %rd177;\n"
    "  ld.global.nc.u16   %rs59, [%rd178];\n"
    "  cvt.u32.u16   %r196, %rs59;\n"
    "  shl.b32   %r192, %r196, 16;\n"
    "  mov.b32 %f115, %r192;\n"
    "  fma.rn.f32   %f155, %f113, %f115, %f155;\n"
    "  @%p17 bra   $L__BB4_26;\n"
    "  add.s32   %r200, %r232, 2;\n"
    "  cvt.u64.u32   %rd179, %r200;\n"
    "  ld.global.nc.u16   %rs60, [%rd24+4];\n"
    "  cvt.u32.u16   %r201, %rs60;\n"
    "  shl.b32   %r197, %r201, 16;\n"
    "  mov.b32 %f116, %r197;\n"
    "  mul.lo.s64   %rd180, %rd179, %rd20;\n"
    "  add.s64   %rd181, %rd180, %rd21;\n"
    "  shl.b64   %rd183, %rd181, 1;\n"
    "  add.s64   %rd184, %rd164, %rd183;\n"
    "  ld.global.nc.u16   %rs61, [%rd184];\n"
    "  cvt.u32.u16   %r202, %rs61;\n"
    "  shl.b32   %r198, %r202, 16;\n"
    "  mov.b32 %f117, %r198;\n"
    "  fma.rn.f32   %f154, %f116, %f117, %f154;\n"
    "  add.s64   %rd185, %rd180, %rd22;\n"
    "  shl.b64   %rd186, %rd185, 1;\n"
    "  add.s64   %rd187, %rd164, %rd186;\n"
    "  ld.global.nc.u16   %rs62, [%rd187];\n"
    "  cvt.u32.u16   %r203, %rs62;\n"
    "  shl.b32   %r199, %r203, 16;\n"
    "  mov.b32 %f118, %r199;\n"
    "  fma.rn.f32   %f155, %f116, %f118, %f155;\n"
    "$L__BB4_26:\n"
    "  shl.b32   %r206, %r229, 1;\n"
    "  cvt.u64.u32   %rd188, %r206;\n"
    "  add.s64   %rd189, %rd18, %rd188;\n"
    "  shl.b64   %rd190, %rd189, 1;\n"
    "  add.s64   %rd191, %rd3, %rd190;\n"
    "  ld.global.nc.u16   %rs65, [%rd191];\n"
    "  cvt.u32.u16   %r207, %rs65;\n"
    "  shl.b32   %r204, %r207, 16;\n"
    "  mov.b32 %f119, %r204;\n"
    "  fma.rn.f32   %f120, %f154, %f33, %f119;\n"
    "  cvt.rn.bf16.f32 %rs63, %f120;\n"
    "  add.s64   %rd192, %rd2, %rd190;\n"
    "  st.global.u16   [%rd192], %rs63;\n"
    "  ld.global.nc.u16   %rs66, [%rd191+2];\n"
    "  cvt.u32.u16   %r208, %rs66;\n"
    "  shl.b32   %r205, %r208, 16;\n"
    "  mov.b32 %f121, %r205;\n"
    "  fma.rn.f32   %f122, %f155, %f33, %f121;\n"
    "  cvt.rn.bf16.f32 %rs64, %f122;\n"
    "  st.global.u16   [%rd192+2], %rs64;\n"
    "  add.s32   %r229, %r229, 1;\n"
    "  setp.lt.u32   %p18, %r229, 4;\n"
    "  @%p18 bra   $L__BB4_19;\n"
    "  bra.uni   $L__BB4_28;\n"
    "$L__BB4_27:\n"
    "  shl.b64   %rd193, %rd18, 1;\n"
    "  add.s64   %rd194, %rd3, %rd193;\n"
    "  ld.global.nc.u16   %rs75, [%rd194];\n"
    "  cvt.u32.u16   %r217, %rs75;\n"
    "  shl.b32   %r209, %r217, 16;\n"
    "  mov.b32 %f123, %r209;\n"
    "  mul.f32   %f139, %f33, 0f00000000;\n"
    "  add.f32   %f124, %f139, %f123;\n"
    "  cvt.rn.bf16.f32 %rs67, %f124;\n"
    "  add.s64   %rd195, %rd2, %rd193;\n"
    "  st.global.u16   [%rd195], %rs67;\n"
    "  ld.global.nc.u16   %rs76, [%rd194+2];\n"
    "  cvt.u32.u16   %r218, %rs76;\n"
    "  shl.b32   %r210, %r218, 16;\n"
    "  mov.b32 %f125, %r210;\n"
    "  add.f32   %f126, %f139, %f125;\n"
    "  cvt.rn.bf16.f32 %rs68, %f126;\n"
    "  st.global.u16   [%rd195+2], %rs68;\n"
    "  ld.global.nc.u16   %rs77, [%rd194+4];\n"
    "  cvt.u32.u16   %r219, %rs77;\n"
    "  shl.b32   %r211, %r219, 16;\n"
    "  mov.b32 %f127, %r211;\n"
    "  add.f32   %f128, %f139, %f127;\n"
    "  cvt.rn.bf16.f32 %rs69, %f128;\n"
    "  st.global.u16   [%rd195+4], %rs69;\n"
    "  ld.global.nc.u16   %rs78, [%rd194+6];\n"
    "  cvt.u32.u16   %r220, %rs78;\n"
    "  shl.b32   %r212, %r220, 16;\n"
    "  mov.b32 %f129, %r212;\n"
    "  add.f32   %f130, %f139, %f129;\n"
    "  cvt.rn.bf16.f32 %rs70, %f130;\n"
    "  st.global.u16   [%rd195+6], %rs70;\n"
    "  ld.global.nc.u16   %rs79, [%rd194+8];\n"
    "  cvt.u32.u16   %r221, %rs79;\n"
    "  shl.b32   %r213, %r221, 16;\n"
    "  mov.b32 %f131, %r213;\n"
    "  add.f32   %f132, %f139, %f131;\n"
    "  cvt.rn.bf16.f32 %rs71, %f132;\n"
    "  st.global.u16   [%rd195+8], %rs71;\n"
    "  ld.global.nc.u16   %rs80, [%rd194+10];\n"
    "  cvt.u32.u16   %r222, %rs80;\n"
    "  shl.b32   %r214, %r222, 16;\n"
    "  mov.b32 %f133, %r214;\n"
    "  add.f32   %f134, %f139, %f133;\n"
    "  cvt.rn.bf16.f32 %rs72, %f134;\n"
    "  st.global.u16   [%rd195+10], %rs72;\n"
    "  ld.global.nc.u16   %rs81, [%rd194+12];\n"
    "  cvt.u32.u16   %r223, %rs81;\n"
    "  shl.b32   %r215, %r223, 16;\n"
    "  mov.b32 %f135, %r215;\n"
    "  add.f32   %f136, %f139, %f135;\n"
    "  cvt.rn.bf16.f32 %rs73, %f136;\n"
    "  st.global.u16   [%rd195+12], %rs73;\n"
    "  ld.global.nc.u16   %rs82, [%rd194+14];\n"
    "  cvt.u32.u16   %r224, %rs82;\n"
    "  shl.b32   %r216, %r224, 16;\n"
    "  mov.b32 %f137, %r216;\n"
    "  add.f32   %f138, %f139, %f137;\n"
    "  cvt.rn.bf16.f32 %rs74, %f138;\n"
    "  st.global.u16   [%rd195+14], %rs74;\n"
    "$L__BB4_28:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_sp24_mask_grad_bf16(\n"
    "  .param .u64 qs_sp24_mask_grad_bf16_param_0,\n"
    "  .param .u64 qs_sp24_mask_grad_bf16_param_1,\n"
    "  .param .u32 qs_sp24_mask_grad_bf16_param_2,\n"
    "  .param .u32 qs_sp24_mask_grad_bf16_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<101>;\n"
    "  .reg .b16   %rs<33>;\n"
    "  .reg .b32   %r<39>;\n"
    "  .reg .b64   %rd<36>;\n"
    "  ld.param.u64   %rd10, [qs_sp24_mask_grad_bf16_param_0];\n"
    "  ld.param.u64   %rd11, [qs_sp24_mask_grad_bf16_param_1];\n"
    "  ld.param.u32   %r19, [qs_sp24_mask_grad_bf16_param_2];\n"
    "  ld.param.u32   %r20, [qs_sp24_mask_grad_bf16_param_3];\n"
    "  mov.u32 %r21, %ctaid.x;\n"
    "  mov.u32 %r22, %ntid.x;\n"
    "  mul.wide.u32   %rd12, %r22, %r21;\n"
    "  mov.u32 %r23, %tid.x;\n"
    "  cvt.u64.u32   %rd13, %r23;\n"
    "  add.s64   %rd1, %rd12, %rd13;\n"
    "  shr.s32   %r24, %r20, 4;\n"
    "  cvt.s64.s32   %rd2, %r24;\n"
    "  add.s32   %r25, %r19, 15;\n"
    "  shr.s32   %r26, %r25, 4;\n"
    "  shl.b32   %r27, %r26, 3;\n"
    "  mul.wide.s32   %rd14, %r27, %r24;\n"
    "  setp.ge.u64   %p1, %rd1, %rd14;\n"
    "  @%p1 bra   $L__BB5_70;\n"
    "  or.b64    %rd15, %rd1, %rd2;\n"
    "  and.b64    %rd16, %rd15, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd16, 0;\n"
    "  @%p2 bra   $L__BB5_3;\n"
    "  div.u64   %rd35, %rd1, %rd2;\n"
    "  bra.uni   $L__BB5_4;\n"
    "$L__BB5_3:\n"
    "  cvt.u32.u64   %r28, %rd2;\n"
    "  cvt.u32.u64   %r29, %rd1;\n"
    "  div.u32   %r30, %r29, %r28;\n"
    "  cvt.u64.u32   %rd35, %r30;\n"
    "$L__BB5_4:\n"
    "  mul.lo.s64   %rd17, %rd35, %rd2;\n"
    "  sub.s64   %rd6, %rd1, %rd17;\n"
    "  shr.u64   %rd18, %rd35, 3;\n"
    "  and.b64    %rd19, %rd35, 7;\n"
    "  bfi.b64   %rd7, %rd18, %rd19, 4, 60;\n"
    "  cvt.u32.u64   %r31, %rd7;\n"
    "  add.s32   %r1, %r31, 8;\n"
    "  cvta.to.global.u64   %rd20, %rd10;\n"
    "  shl.b64   %rd21, %rd1, 2;\n"
    "  add.s64   %rd22, %rd20, %rd21;\n"
    "  ld.global.nc.u32   %r2, [%rd22];\n"
    "  setp.ge.s32   %p3, %r31, %r19;\n"
    "  @%p3 bra   $L__BB5_37;\n"
    "  cvt.s64.s32   %rd23, %rd7;\n"
    "  cvt.s64.s32   %rd24, %r20;\n"
    "  mul.lo.s64   %rd25, %rd23, %rd24;\n"
    "  shl.b64   %rd26, %rd6, 4;\n"
    "  add.s64   %rd27, %rd25, %rd26;\n"
    "  and.b32    %r3, %r2, 3;\n"
    "  setp.eq.s32   %p4, %r3, 0;\n"
    "  and.b32    %r4, %r2, 12;\n"
    "  setp.eq.s32   %p5, %r4, 0;\n"
    "  cvta.to.global.u64   %rd28, %rd11;\n"
    "  shl.b64   %rd29, %rd27, 1;\n"
    "  add.s64   %rd8, %rd28, %rd29;\n"
    "  or.pred    %p6, %p5, %p4;\n"
    "  @%p6 bra   $L__BB5_7;\n"
    "  mov.u16   %rs1, 0;\n"
    "  st.global.u16   [%rd8], %rs1;\n"
    "$L__BB5_7:\n"
    "  setp.eq.s32   %p7, %r3, 1;\n"
    "  setp.eq.s32   %p8, %r4, 4;\n"
    "  or.pred    %p9, %p8, %p7;\n"
    "  @%p9 bra   $L__BB5_9;\n"
    "  mov.u16   %rs2, 0;\n"
    "  st.global.u16   [%rd8+2], %rs2;\n"
    "$L__BB5_9:\n"
    "  setp.eq.s32   %p10, %r3, 2;\n"
    "  setp.eq.s32   %p11, %r4, 8;\n"
    "  or.pred    %p12, %p11, %p10;\n"
    "  @%p12 bra   $L__BB5_11;\n"
    "  mov.u16   %rs3, 0;\n"
    "  st.global.u16   [%rd8+4], %rs3;\n"
    "$L__BB5_11:\n"
    "  setp.eq.s32   %p13, %r3, 3;\n"
    "  setp.eq.s32   %p14, %r4, 12;\n"
    "  or.pred    %p15, %p14, %p13;\n"
    "  @%p15 bra   $L__BB5_13;\n"
    "  mov.u16   %rs4, 0;\n"
    "  st.global.u16   [%rd8+6], %rs4;\n"
    "$L__BB5_13:\n"
    "  shr.u32   %r32, %r2, 4;\n"
    "  and.b32    %r5, %r32, 12;\n"
    "  and.b32    %r6, %r32, 3;\n"
    "  setp.eq.s32   %p16, %r6, 0;\n"
    "  setp.eq.s32   %p17, %r5, 0;\n"
    "  or.pred    %p18, %p17, %p16;\n"
    "  @%p18 bra   $L__BB5_15;\n"
    "  mov.u16   %rs5, 0;\n"
    "  st.global.u16   [%rd8+8], %rs5;\n"
    "$L__BB5_15:\n"
    "  setp.eq.s32   %p19, %r6, 1;\n"
    "  setp.eq.s32   %p20, %r5, 4;\n"
    "  or.pred    %p21, %p20, %p19;\n"
    "  @%p21 bra   $L__BB5_17;\n"
    "  mov.u16   %rs6, 0;\n"
    "  st.global.u16   [%rd8+10], %rs6;\n"
    "$L__BB5_17:\n"
    "  setp.eq.s32   %p22, %r6, 2;\n"
    "  setp.eq.s32   %p23, %r5, 8;\n"
    "  or.pred    %p24, %p23, %p22;\n"
    "  @%p24 bra   $L__BB5_19;\n"
    "  mov.u16   %rs7, 0;\n"
    "  st.global.u16   [%rd8+12], %rs7;\n"
    "$L__BB5_19:\n"
    "  setp.eq.s32   %p25, %r6, 3;\n"
    "  setp.eq.s32   %p26, %r5, 12;\n"
    "  or.pred    %p27, %p26, %p25;\n"
    "  @%p27 bra   $L__BB5_21;\n"
    "  mov.u16   %rs8, 0;\n"
    "  st.global.u16   [%rd8+14], %rs8;\n"
    "$L__BB5_21:\n"
    "  shr.u32   %r33, %r2, 8;\n"
    "  and.b32    %r7, %r33, 12;\n"
    "  and.b32    %r8, %r33, 3;\n"
    "  setp.eq.s32   %p28, %r8, 0;\n"
    "  setp.eq.s32   %p29, %r7, 0;\n"
    "  or.pred    %p30, %p29, %p28;\n"
    "  @%p30 bra   $L__BB5_23;\n"
    "  mov.u16   %rs9, 0;\n"
    "  st.global.u16   [%rd8+16], %rs9;\n"
    "$L__BB5_23:\n"
    "  setp.eq.s32   %p31, %r8, 1;\n"
    "  setp.eq.s32   %p32, %r7, 4;\n"
    "  or.pred    %p33, %p32, %p31;\n"
    "  @%p33 bra   $L__BB5_25;\n"
    "  mov.u16   %rs10, 0;\n"
    "  st.global.u16   [%rd8+18], %rs10;\n"
    "$L__BB5_25:\n"
    "  setp.eq.s32   %p34, %r8, 2;\n"
    "  setp.eq.s32   %p35, %r7, 8;\n"
    "  or.pred    %p36, %p35, %p34;\n"
    "  @%p36 bra   $L__BB5_27;\n"
    "  mov.u16   %rs11, 0;\n"
    "  st.global.u16   [%rd8+20], %rs11;\n"
    "$L__BB5_27:\n"
    "  setp.eq.s32   %p37, %r8, 3;\n"
    "  setp.eq.s32   %p38, %r7, 12;\n"
    "  or.pred    %p39, %p38, %p37;\n"
    "  @%p39 bra   $L__BB5_29;\n"
    "  mov.u16   %rs12, 0;\n"
    "  st.global.u16   [%rd8+22], %rs12;\n"
    "$L__BB5_29:\n"
    "  shr.u32   %r34, %r2, 12;\n"
    "  and.b32    %r9, %r34, 12;\n"
    "  and.b32    %r10, %r34, 3;\n"
    "  setp.eq.s32   %p40, %r10, 0;\n"
    "  setp.eq.s32   %p41, %r9, 0;\n"
    "  or.pred    %p42, %p41, %p40;\n"
    "  @%p42 bra   $L__BB5_31;\n"
    "  mov.u16   %rs13, 0;\n"
    "  st.global.u16   [%rd8+24], %rs13;\n"
    "$L__BB5_31:\n"
    "  setp.eq.s32   %p43, %r10, 1;\n"
    "  setp.eq.s32   %p44, %r9, 4;\n"
    "  or.pred    %p45, %p44, %p43;\n"
    "  @%p45 bra   $L__BB5_33;\n"
    "  mov.u16   %rs14, 0;\n"
    "  st.global.u16   [%rd8+26], %rs14;\n"
    "$L__BB5_33:\n"
    "  setp.eq.s32   %p46, %r10, 2;\n"
    "  setp.eq.s32   %p47, %r9, 8;\n"
    "  or.pred    %p48, %p47, %p46;\n"
    "  @%p48 bra   $L__BB5_35;\n"
    "  mov.u16   %rs15, 0;\n"
    "  st.global.u16   [%rd8+28], %rs15;\n"
    "$L__BB5_35:\n"
    "  setp.eq.s32   %p49, %r10, 3;\n"
    "  setp.eq.s32   %p50, %r9, 12;\n"
    "  or.pred    %p51, %p50, %p49;\n"
    "  @%p51 bra   $L__BB5_37;\n"
    "  mov.u16   %rs16, 0;\n"
    "  st.global.u16   [%rd8+30], %rs16;\n"
    "$L__BB5_37:\n"
    "  setp.ge.s32   %p52, %r1, %r19;\n"
    "  @%p52 bra   $L__BB5_70;\n"
    "  mul.wide.s32   %rd30, %r1, %r20;\n"
    "  shl.b64   %rd31, %rd6, 4;\n"
    "  add.s64   %rd32, %rd30, %rd31;\n"
    "  shr.u32   %r35, %r2, 16;\n"
    "  and.b32    %r11, %r35, 12;\n"
    "  and.b32    %r12, %r35, 3;\n"
    "  setp.eq.s32   %p53, %r12, 0;\n"
    "  setp.eq.s32   %p54, %r11, 0;\n"
    "  cvta.to.global.u64   %rd33, %rd11;\n"
    "  shl.b64   %rd34, %rd32, 1;\n"
    "  add.s64   %rd9, %rd33, %rd34;\n"
    "  or.pred    %p55, %p54, %p53;\n"
    "  @%p55 bra   $L__BB5_40;\n"
    "  mov.u16   %rs17, 0;\n"
    "  st.global.u16   [%rd9], %rs17;\n"
    "$L__BB5_40:\n"
    "  setp.eq.s32   %p56, %r12, 1;\n"
    "  setp.eq.s32   %p57, %r11, 4;\n"
    "  or.pred    %p58, %p57, %p56;\n"
    "  @%p58 bra   $L__BB5_42;\n"
    "  mov.u16   %rs18, 0;\n"
    "  st.global.u16   [%rd9+2], %rs18;\n"
    "$L__BB5_42:\n"
    "  setp.eq.s32   %p59, %r12, 2;\n"
    "  setp.eq.s32   %p60, %r11, 8;\n"
    "  or.pred    %p61, %p60, %p59;\n"
    "  @%p61 bra   $L__BB5_44;\n"
    "  mov.u16   %rs19, 0;\n"
    "  st.global.u16   [%rd9+4], %rs19;\n"
    "$L__BB5_44:\n"
    "  setp.eq.s32   %p62, %r12, 3;\n"
    "  setp.eq.s32   %p63, %r11, 12;\n"
    "  or.pred    %p64, %p63, %p62;\n"
    "  @%p64 bra   $L__BB5_46;\n"
    "  mov.u16   %rs20, 0;\n"
    "  st.global.u16   [%rd9+6], %rs20;\n"
    "$L__BB5_46:\n"
    "  shr.u32   %r36, %r2, 20;\n"
    "  and.b32    %r13, %r36, 12;\n"
    "  and.b32    %r14, %r36, 3;\n"
    "  setp.eq.s32   %p65, %r14, 0;\n"
    "  setp.eq.s32   %p66, %r13, 0;\n"
    "  or.pred    %p67, %p66, %p65;\n"
    "  @%p67 bra   $L__BB5_48;\n"
    "  mov.u16   %rs21, 0;\n"
    "  st.global.u16   [%rd9+8], %rs21;\n"
    "$L__BB5_48:\n"
    "  setp.eq.s32   %p68, %r14, 1;\n"
    "  setp.eq.s32   %p69, %r13, 4;\n"
    "  or.pred    %p70, %p69, %p68;\n"
    "  @%p70 bra   $L__BB5_50;\n"
    "  mov.u16   %rs22, 0;\n"
    "  st.global.u16   [%rd9+10], %rs22;\n"
    "$L__BB5_50:\n"
    "  setp.eq.s32   %p71, %r14, 2;\n"
    "  setp.eq.s32   %p72, %r13, 8;\n"
    "  or.pred    %p73, %p72, %p71;\n"
    "  @%p73 bra   $L__BB5_52;\n"
    "  mov.u16   %rs23, 0;\n"
    "  st.global.u16   [%rd9+12], %rs23;\n"
    "$L__BB5_52:\n"
    "  setp.eq.s32   %p74, %r14, 3;\n"
    "  setp.eq.s32   %p75, %r13, 12;\n"
    "  or.pred    %p76, %p75, %p74;\n"
    "  @%p76 bra   $L__BB5_54;\n"
    "  mov.u16   %rs24, 0;\n"
    "  st.global.u16   [%rd9+14], %rs24;\n"
    "$L__BB5_54:\n"
    "  shr.u32   %r37, %r2, 24;\n"
    "  and.b32    %r15, %r37, 12;\n"
    "  and.b32    %r16, %r37, 3;\n"
    "  setp.eq.s32   %p77, %r16, 0;\n"
    "  setp.eq.s32   %p78, %r15, 0;\n"
    "  or.pred    %p79, %p78, %p77;\n"
    "  @%p79 bra   $L__BB5_56;\n"
    "  mov.u16   %rs25, 0;\n"
    "  st.global.u16   [%rd9+16], %rs25;\n"
    "$L__BB5_56:\n"
    "  setp.eq.s32   %p80, %r16, 1;\n"
    "  setp.eq.s32   %p81, %r15, 4;\n"
    "  or.pred    %p82, %p81, %p80;\n"
    "  @%p82 bra   $L__BB5_58;\n"
    "  mov.u16   %rs26, 0;\n"
    "  st.global.u16   [%rd9+18], %rs26;\n"
    "$L__BB5_58:\n"
    "  setp.eq.s32   %p83, %r16, 2;\n"
    "  setp.eq.s32   %p84, %r15, 8;\n"
    "  or.pred    %p85, %p84, %p83;\n"
    "  @%p85 bra   $L__BB5_60;\n"
    "  mov.u16   %rs27, 0;\n"
    "  st.global.u16   [%rd9+20], %rs27;\n"
    "$L__BB5_60:\n"
    "  setp.eq.s32   %p86, %r16, 3;\n"
    "  setp.eq.s32   %p87, %r15, 12;\n"
    "  or.pred    %p88, %p87, %p86;\n"
    "  @%p88 bra   $L__BB5_62;\n"
    "  mov.u16   %rs28, 0;\n"
    "  st.global.u16   [%rd9+22], %rs28;\n"
    "$L__BB5_62:\n"
    "  shr.u32   %r38, %r2, 28;\n"
    "  and.b32    %r17, %r38, 12;\n"
    "  and.b32    %r18, %r38, 3;\n"
    "  setp.eq.s32   %p89, %r18, 0;\n"
    "  setp.eq.s32   %p90, %r17, 0;\n"
    "  or.pred    %p91, %p90, %p89;\n"
    "  @%p91 bra   $L__BB5_64;\n"
    "  mov.u16   %rs29, 0;\n"
    "  st.global.u16   [%rd9+24], %rs29;\n"
    "$L__BB5_64:\n"
    "  setp.eq.s32   %p92, %r18, 1;\n"
    "  setp.eq.s32   %p93, %r17, 4;\n"
    "  or.pred    %p94, %p93, %p92;\n"
    "  @%p94 bra   $L__BB5_66;\n"
    "  mov.u16   %rs30, 0;\n"
    "  st.global.u16   [%rd9+26], %rs30;\n"
    "$L__BB5_66:\n"
    "  setp.eq.s32   %p95, %r18, 2;\n"
    "  setp.eq.s32   %p96, %r17, 8;\n"
    "  or.pred    %p97, %p96, %p95;\n"
    "  @%p97 bra   $L__BB5_68;\n"
    "  mov.u16   %rs31, 0;\n"
    "  st.global.u16   [%rd9+28], %rs31;\n"
    "$L__BB5_68:\n"
    "  setp.eq.s32   %p98, %r18, 3;\n"
    "  setp.eq.s32   %p99, %r17, 12;\n"
    "  or.pred    %p100, %p99, %p98;\n"
    "  @%p100 bra   $L__BB5_70;\n"
    "  mov.u16   %rs32, 0;\n"
    "  st.global.u16   [%rd9+30], %rs32;\n"
    "$L__BB5_70:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_sp24_mask_grad_f32(\n"
    "  .param .u64 qs_sp24_mask_grad_f32_param_0,\n"
    "  .param .u64 qs_sp24_mask_grad_f32_param_1,\n"
    "  .param .u32 qs_sp24_mask_grad_f32_param_2,\n"
    "  .param .u32 qs_sp24_mask_grad_f32_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<101>;\n"
    "  .reg .b32   %r<71>;\n"
    "  .reg .b64   %rd<36>;\n"
    "  ld.param.u64   %rd10, [qs_sp24_mask_grad_f32_param_0];\n"
    "  ld.param.u64   %rd11, [qs_sp24_mask_grad_f32_param_1];\n"
    "  ld.param.u32   %r19, [qs_sp24_mask_grad_f32_param_2];\n"
    "  ld.param.u32   %r20, [qs_sp24_mask_grad_f32_param_3];\n"
    "  mov.u32 %r21, %ctaid.x;\n"
    "  mov.u32 %r22, %ntid.x;\n"
    "  mul.wide.u32   %rd12, %r22, %r21;\n"
    "  mov.u32 %r23, %tid.x;\n"
    "  cvt.u64.u32   %rd13, %r23;\n"
    "  add.s64   %rd1, %rd12, %rd13;\n"
    "  shr.s32   %r24, %r20, 4;\n"
    "  cvt.s64.s32   %rd2, %r24;\n"
    "  add.s32   %r25, %r19, 15;\n"
    "  shr.s32   %r26, %r25, 4;\n"
    "  shl.b32   %r27, %r26, 3;\n"
    "  mul.wide.s32   %rd14, %r27, %r24;\n"
    "  setp.ge.u64   %p1, %rd1, %rd14;\n"
    "  @%p1 bra   $L__BB6_70;\n"
    "  or.b64    %rd15, %rd1, %rd2;\n"
    "  and.b64    %rd16, %rd15, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd16, 0;\n"
    "  @%p2 bra   $L__BB6_3;\n"
    "  div.u64   %rd35, %rd1, %rd2;\n"
    "  bra.uni   $L__BB6_4;\n"
    "$L__BB6_3:\n"
    "  cvt.u32.u64   %r28, %rd2;\n"
    "  cvt.u32.u64   %r29, %rd1;\n"
    "  div.u32   %r30, %r29, %r28;\n"
    "  cvt.u64.u32   %rd35, %r30;\n"
    "$L__BB6_4:\n"
    "  mul.lo.s64   %rd17, %rd35, %rd2;\n"
    "  sub.s64   %rd6, %rd1, %rd17;\n"
    "  shr.u64   %rd18, %rd35, 3;\n"
    "  and.b64    %rd19, %rd35, 7;\n"
    "  bfi.b64   %rd7, %rd18, %rd19, 4, 60;\n"
    "  cvt.u32.u64   %r31, %rd7;\n"
    "  add.s32   %r1, %r31, 8;\n"
    "  cvta.to.global.u64   %rd20, %rd10;\n"
    "  shl.b64   %rd21, %rd1, 2;\n"
    "  add.s64   %rd22, %rd20, %rd21;\n"
    "  ld.global.nc.u32   %r2, [%rd22];\n"
    "  setp.ge.s32   %p3, %r31, %r19;\n"
    "  @%p3 bra   $L__BB6_37;\n"
    "  cvt.s64.s32   %rd23, %rd7;\n"
    "  cvt.s64.s32   %rd24, %r20;\n"
    "  mul.lo.s64   %rd25, %rd23, %rd24;\n"
    "  shl.b64   %rd26, %rd6, 4;\n"
    "  add.s64   %rd27, %rd25, %rd26;\n"
    "  and.b32    %r3, %r2, 3;\n"
    "  setp.eq.s32   %p4, %r3, 0;\n"
    "  and.b32    %r4, %r2, 12;\n"
    "  setp.eq.s32   %p5, %r4, 0;\n"
    "  cvta.to.global.u64   %rd28, %rd11;\n"
    "  shl.b64   %rd29, %rd27, 2;\n"
    "  add.s64   %rd8, %rd28, %rd29;\n"
    "  or.pred    %p6, %p5, %p4;\n"
    "  @%p6 bra   $L__BB6_7;\n"
    "  mov.u32   %r32, 0;\n"
    "  st.global.u32   [%rd8], %r32;\n"
    "$L__BB6_7:\n"
    "  setp.eq.s32   %p7, %r3, 1;\n"
    "  setp.eq.s32   %p8, %r4, 4;\n"
    "  or.pred    %p9, %p8, %p7;\n"
    "  @%p9 bra   $L__BB6_9;\n"
    "  mov.u32   %r33, 0;\n"
    "  st.global.u32   [%rd8+4], %r33;\n"
    "$L__BB6_9:\n"
    "  setp.eq.s32   %p10, %r3, 2;\n"
    "  setp.eq.s32   %p11, %r4, 8;\n"
    "  or.pred    %p12, %p11, %p10;\n"
    "  @%p12 bra   $L__BB6_11;\n"
    "  mov.u32   %r34, 0;\n"
    "  st.global.u32   [%rd8+8], %r34;\n"
    "$L__BB6_11:\n"
    "  setp.eq.s32   %p13, %r3, 3;\n"
    "  setp.eq.s32   %p14, %r4, 12;\n"
    "  or.pred    %p15, %p14, %p13;\n"
    "  @%p15 bra   $L__BB6_13;\n"
    "  mov.u32   %r35, 0;\n"
    "  st.global.u32   [%rd8+12], %r35;\n"
    "$L__BB6_13:\n"
    "  shr.u32   %r36, %r2, 4;\n"
    "  and.b32    %r5, %r36, 12;\n"
    "  and.b32    %r6, %r36, 3;\n"
    "  setp.eq.s32   %p16, %r6, 0;\n"
    "  setp.eq.s32   %p17, %r5, 0;\n"
    "  or.pred    %p18, %p17, %p16;\n"
    "  @%p18 bra   $L__BB6_15;\n"
    "  mov.u32   %r37, 0;\n"
    "  st.global.u32   [%rd8+16], %r37;\n"
    "$L__BB6_15:\n"
    "  setp.eq.s32   %p19, %r6, 1;\n"
    "  setp.eq.s32   %p20, %r5, 4;\n"
    "  or.pred    %p21, %p20, %p19;\n"
    "  @%p21 bra   $L__BB6_17;\n"
    "  mov.u32   %r38, 0;\n"
    "  st.global.u32   [%rd8+20], %r38;\n"
    "$L__BB6_17:\n"
    "  setp.eq.s32   %p22, %r6, 2;\n"
    "  setp.eq.s32   %p23, %r5, 8;\n"
    "  or.pred    %p24, %p23, %p22;\n"
    "  @%p24 bra   $L__BB6_19;\n"
    "  mov.u32   %r39, 0;\n"
    "  st.global.u32   [%rd8+24], %r39;\n"
    "$L__BB6_19:\n"
    "  setp.eq.s32   %p25, %r6, 3;\n"
    "  setp.eq.s32   %p26, %r5, 12;\n"
    "  or.pred    %p27, %p26, %p25;\n"
    "  @%p27 bra   $L__BB6_21;\n"
    "  mov.u32   %r40, 0;\n"
    "  st.global.u32   [%rd8+28], %r40;\n"
    "$L__BB6_21:\n"
    "  shr.u32   %r41, %r2, 8;\n"
    "  and.b32    %r7, %r41, 12;\n"
    "  and.b32    %r8, %r41, 3;\n"
    "  setp.eq.s32   %p28, %r8, 0;\n"
    "  setp.eq.s32   %p29, %r7, 0;\n"
    "  or.pred    %p30, %p29, %p28;\n"
    "  @%p30 bra   $L__BB6_23;\n"
    "  mov.u32   %r42, 0;\n"
    "  st.global.u32   [%rd8+32], %r42;\n"
    "$L__BB6_23:\n"
    "  setp.eq.s32   %p31, %r8, 1;\n"
    "  setp.eq.s32   %p32, %r7, 4;\n"
    "  or.pred    %p33, %p32, %p31;\n"
    "  @%p33 bra   $L__BB6_25;\n"
    "  mov.u32   %r43, 0;\n"
    "  st.global.u32   [%rd8+36], %r43;\n"
    "$L__BB6_25:\n"
    "  setp.eq.s32   %p34, %r8, 2;\n"
    "  setp.eq.s32   %p35, %r7, 8;\n"
    "  or.pred    %p36, %p35, %p34;\n"
    "  @%p36 bra   $L__BB6_27;\n"
    "  mov.u32   %r44, 0;\n"
    "  st.global.u32   [%rd8+40], %r44;\n"
    "$L__BB6_27:\n"
    "  setp.eq.s32   %p37, %r8, 3;\n"
    "  setp.eq.s32   %p38, %r7, 12;\n"
    "  or.pred    %p39, %p38, %p37;\n"
    "  @%p39 bra   $L__BB6_29;\n"
    "  mov.u32   %r45, 0;\n"
    "  st.global.u32   [%rd8+44], %r45;\n"
    "$L__BB6_29:\n"
    "  shr.u32   %r46, %r2, 12;\n"
    "  and.b32    %r9, %r46, 12;\n"
    "  and.b32    %r10, %r46, 3;\n"
    "  setp.eq.s32   %p40, %r10, 0;\n"
    "  setp.eq.s32   %p41, %r9, 0;\n"
    "  or.pred    %p42, %p41, %p40;\n"
    "  @%p42 bra   $L__BB6_31;\n"
    "  mov.u32   %r47, 0;\n"
    "  st.global.u32   [%rd8+48], %r47;\n"
    "$L__BB6_31:\n"
    "  setp.eq.s32   %p43, %r10, 1;\n"
    "  setp.eq.s32   %p44, %r9, 4;\n"
    "  or.pred    %p45, %p44, %p43;\n"
    "  @%p45 bra   $L__BB6_33;\n"
    "  mov.u32   %r48, 0;\n"
    "  st.global.u32   [%rd8+52], %r48;\n"
    "$L__BB6_33:\n"
    "  setp.eq.s32   %p46, %r10, 2;\n"
    "  setp.eq.s32   %p47, %r9, 8;\n"
    "  or.pred    %p48, %p47, %p46;\n"
    "  @%p48 bra   $L__BB6_35;\n"
    "  mov.u32   %r49, 0;\n"
    "  st.global.u32   [%rd8+56], %r49;\n"
    "$L__BB6_35:\n"
    "  setp.eq.s32   %p49, %r10, 3;\n"
    "  setp.eq.s32   %p50, %r9, 12;\n"
    "  or.pred    %p51, %p50, %p49;\n"
    "  @%p51 bra   $L__BB6_37;\n"
    "  mov.u32   %r50, 0;\n"
    "  st.global.u32   [%rd8+60], %r50;\n"
    "$L__BB6_37:\n"
    "  setp.ge.s32   %p52, %r1, %r19;\n"
    "  @%p52 bra   $L__BB6_70;\n"
    "  mul.wide.s32   %rd30, %r1, %r20;\n"
    "  shl.b64   %rd31, %rd6, 4;\n"
    "  add.s64   %rd32, %rd30, %rd31;\n"
    "  shr.u32   %r51, %r2, 16;\n"
    "  and.b32    %r11, %r51, 12;\n"
    "  and.b32    %r12, %r51, 3;\n"
    "  setp.eq.s32   %p53, %r12, 0;\n"
    "  setp.eq.s32   %p54, %r11, 0;\n"
    "  cvta.to.global.u64   %rd33, %rd11;\n"
    "  shl.b64   %rd34, %rd32, 2;\n"
    "  add.s64   %rd9, %rd33, %rd34;\n"
    "  or.pred    %p55, %p54, %p53;\n"
    "  @%p55 bra   $L__BB6_40;\n"
    "  mov.u32   %r52, 0;\n"
    "  st.global.u32   [%rd9], %r52;\n"
    "$L__BB6_40:\n"
    "  setp.eq.s32   %p56, %r12, 1;\n"
    "  setp.eq.s32   %p57, %r11, 4;\n"
    "  or.pred    %p58, %p57, %p56;\n"
    "  @%p58 bra   $L__BB6_42;\n"
    "  mov.u32   %r53, 0;\n"
    "  st.global.u32   [%rd9+4], %r53;\n"
    "$L__BB6_42:\n"
    "  setp.eq.s32   %p59, %r12, 2;\n"
    "  setp.eq.s32   %p60, %r11, 8;\n"
    "  or.pred    %p61, %p60, %p59;\n"
    "  @%p61 bra   $L__BB6_44;\n"
    "  mov.u32   %r54, 0;\n"
    "  st.global.u32   [%rd9+8], %r54;\n"
    "$L__BB6_44:\n"
    "  setp.eq.s32   %p62, %r12, 3;\n"
    "  setp.eq.s32   %p63, %r11, 12;\n"
    "  or.pred    %p64, %p63, %p62;\n"
    "  @%p64 bra   $L__BB6_46;\n"
    "  mov.u32   %r55, 0;\n"
    "  st.global.u32   [%rd9+12], %r55;\n"
    "$L__BB6_46:\n"
    "  shr.u32   %r56, %r2, 20;\n"
    "  and.b32    %r13, %r56, 12;\n"
    "  and.b32    %r14, %r56, 3;\n"
    "  setp.eq.s32   %p65, %r14, 0;\n"
    "  setp.eq.s32   %p66, %r13, 0;\n"
    "  or.pred    %p67, %p66, %p65;\n"
    "  @%p67 bra   $L__BB6_48;\n"
    "  mov.u32   %r57, 0;\n"
    "  st.global.u32   [%rd9+16], %r57;\n"
    "$L__BB6_48:\n"
    "  setp.eq.s32   %p68, %r14, 1;\n"
    "  setp.eq.s32   %p69, %r13, 4;\n"
    "  or.pred    %p70, %p69, %p68;\n"
    "  @%p70 bra   $L__BB6_50;\n"
    "  mov.u32   %r58, 0;\n"
    "  st.global.u32   [%rd9+20], %r58;\n"
    "$L__BB6_50:\n"
    "  setp.eq.s32   %p71, %r14, 2;\n"
    "  setp.eq.s32   %p72, %r13, 8;\n"
    "  or.pred    %p73, %p72, %p71;\n"
    "  @%p73 bra   $L__BB6_52;\n"
    "  mov.u32   %r59, 0;\n"
    "  st.global.u32   [%rd9+24], %r59;\n"
    "$L__BB6_52:\n"
    "  setp.eq.s32   %p74, %r14, 3;\n"
    "  setp.eq.s32   %p75, %r13, 12;\n"
    "  or.pred    %p76, %p75, %p74;\n"
    "  @%p76 bra   $L__BB6_54;\n"
    "  mov.u32   %r60, 0;\n"
    "  st.global.u32   [%rd9+28], %r60;\n"
    "$L__BB6_54:\n"
    "  shr.u32   %r61, %r2, 24;\n"
    "  and.b32    %r15, %r61, 12;\n"
    "  and.b32    %r16, %r61, 3;\n"
    "  setp.eq.s32   %p77, %r16, 0;\n"
    "  setp.eq.s32   %p78, %r15, 0;\n"
    "  or.pred    %p79, %p78, %p77;\n"
    "  @%p79 bra   $L__BB6_56;\n"
    "  mov.u32   %r62, 0;\n"
    "  st.global.u32   [%rd9+32], %r62;\n"
    "$L__BB6_56:\n"
    "  setp.eq.s32   %p80, %r16, 1;\n"
    "  setp.eq.s32   %p81, %r15, 4;\n"
    "  or.pred    %p82, %p81, %p80;\n"
    "  @%p82 bra   $L__BB6_58;\n"
    "  mov.u32   %r63, 0;\n"
    "  st.global.u32   [%rd9+36], %r63;\n"
    "$L__BB6_58:\n"
    "  setp.eq.s32   %p83, %r16, 2;\n"
    "  setp.eq.s32   %p84, %r15, 8;\n"
    "  or.pred    %p85, %p84, %p83;\n"
    "  @%p85 bra   $L__BB6_60;\n"
    "  mov.u32   %r64, 0;\n"
    "  st.global.u32   [%rd9+40], %r64;\n"
    "$L__BB6_60:\n"
    "  setp.eq.s32   %p86, %r16, 3;\n"
    "  setp.eq.s32   %p87, %r15, 12;\n"
    "  or.pred    %p88, %p87, %p86;\n"
    "  @%p88 bra   $L__BB6_62;\n"
    "  mov.u32   %r65, 0;\n"
    "  st.global.u32   [%rd9+44], %r65;\n"
    "$L__BB6_62:\n"
    "  shr.u32   %r66, %r2, 28;\n"
    "  and.b32    %r17, %r66, 12;\n"
    "  and.b32    %r18, %r66, 3;\n"
    "  setp.eq.s32   %p89, %r18, 0;\n"
    "  setp.eq.s32   %p90, %r17, 0;\n"
    "  or.pred    %p91, %p90, %p89;\n"
    "  @%p91 bra   $L__BB6_64;\n"
    "  mov.u32   %r67, 0;\n"
    "  st.global.u32   [%rd9+48], %r67;\n"
    "$L__BB6_64:\n"
    "  setp.eq.s32   %p92, %r18, 1;\n"
    "  setp.eq.s32   %p93, %r17, 4;\n"
    "  or.pred    %p94, %p93, %p92;\n"
    "  @%p94 bra   $L__BB6_66;\n"
    "  mov.u32   %r68, 0;\n"
    "  st.global.u32   [%rd9+52], %r68;\n"
    "$L__BB6_66:\n"
    "  setp.eq.s32   %p95, %r18, 2;\n"
    "  setp.eq.s32   %p96, %r17, 8;\n"
    "  or.pred    %p97, %p96, %p95;\n"
    "  @%p97 bra   $L__BB6_68;\n"
    "  mov.u32   %r69, 0;\n"
    "  st.global.u32   [%rd9+56], %r69;\n"
    "$L__BB6_68:\n"
    "  setp.eq.s32   %p98, %r18, 3;\n"
    "  setp.eq.s32   %p99, %r17, 12;\n"
    "  or.pred    %p100, %p99, %p98;\n"
    "  @%p100 bra   $L__BB6_70;\n"
    "  mov.u32   %r70, 0;\n"
    "  st.global.u32   [%rd9+60], %r70;\n"
    "$L__BB6_70:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_diag_sum_f32(\n"
    "  .param .u64 qs_diag_sum_f32_param_0,\n"
    "  .param .u64 qs_diag_sum_f32_param_1,\n"
    "  .param .u32 qs_diag_sum_f32_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<6>;\n"
    "  .reg .f32   %f<36>;\n"
    "  .reg .b32   %r<17>;\n"
    "  .reg .b64   %rd<10>;\n"
    "  .shared .align 4 .b8 _ZZ15qs_diag_sum_f32E2sm[32];\n"
    "  ld.param.u64   %rd1, [qs_diag_sum_f32_param_0];\n"
    "  ld.param.u64   %rd2, [qs_diag_sum_f32_param_1];\n"
    "  ld.param.u32   %r4, [qs_diag_sum_f32_param_2];\n"
    "  mov.u32 %r5, %tid.x;\n"
    "  setp.ge.u32   %p1, %r5, %r4;\n"
    "  mov.f32   %f35, 0f00000000;\n"
    "  @%p1 bra   $L__BB7_3;\n"
    "  mov.f32   %f35, 0f00000000;\n"
    "  cvta.to.global.u64   %rd6, %rd1;\n"
    "  mov.u32   %r16, %r5;\n"
    "$L__BB7_2:\n"
    "  cvt.u64.u32   %rd3, %r16;\n"
    "  mul.wide.u32   %rd4, %r16, %r4;\n"
    "  add.s64   %rd5, %rd4, %rd3;\n"
    "  shl.b64   %rd7, %rd5, 2;\n"
    "  add.s64   %rd8, %rd6, %rd7;\n"
    "  ld.global.nc.f32   %f7, [%rd8];\n"
    "  setp.gt.f32   %p2, %f7, 0f00000000;\n"
    "  add.f32   %f8, %f35, %f7;\n"
    "  selp.f32   %f35, %f8, %f35, %p2;\n"
    "  add.s32   %r16, %r16, 256;\n"
    "  setp.lt.u32   %p3, %r16, %r4;\n"
    "  @%p3 bra   $L__BB7_2;\n"
    "$L__BB7_3:\n"
    "  mov.u32   %r6, 16;\n"
    "  shfl.sync.bfly.b32 %f9, %f35, %r6, 0x1f, 0xffffffff;\n"
    "  add.f32   %f12, %f35, %f9;\n"
    "  mov.u32   %r7, 8;\n"
    "  shfl.sync.bfly.b32 %f11, %f12, %r7, 0x1f, 0xffffffff;\n"
    "  add.f32   %f14, %f12, %f11;\n"
    "  mov.u32   %r8, 4;\n"
    "  shfl.sync.bfly.b32 %f13, %f14, %r8, 0x1f, 0xffffffff;\n"
    "  add.f32   %f16, %f14, %f13;\n"
    "  mov.u32   %r9, 2;\n"
    "  shfl.sync.bfly.b32 %f15, %f16, %r9, 0x1f, 0xffffffff;\n"
    "  add.f32   %f18, %f16, %f15;\n"
    "  mov.u32   %r10, 1;\n"
    "  shfl.sync.bfly.b32 %f17, %f18, %r10, 0x1f, 0xffffffff;\n"
    "  add.f32   %f4, %f18, %f17;\n"
    "  and.b32    %r11, %r5, 31;\n"
    "  setp.ne.s32   %p4, %r11, 0;\n"
    "  @%p4 bra   $L__BB7_5;\n"
    "  shr.u32   %r12, %r5, 3;\n"
    "  and.b32    %r13, %r12, 536870908;\n"
    "  mov.u32   %r14, _ZZ15qs_diag_sum_f32E2sm;\n"
    "  add.s32   %r15, %r14, %r13;\n"
    "  st.shared.f32   [%r15], %f4;\n"
    "$L__BB7_5:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p5, %r5, 0;\n"
    "  @%p5 bra   $L__BB7_7;\n"
    "  ld.shared.f32   %f19, [_ZZ15qs_diag_sum_f32E2sm];\n"
    "  ld.shared.f32   %f20, [_ZZ15qs_diag_sum_f32E2sm+4];\n"
    "  add.f32   %f21, %f19, %f20;\n"
    "  ld.shared.f32   %f22, [_ZZ15qs_diag_sum_f32E2sm+8];\n"
    "  add.f32   %f23, %f21, %f22;\n"
    "  ld.shared.f32   %f24, [_ZZ15qs_diag_sum_f32E2sm+12];\n"
    "  add.f32   %f25, %f23, %f24;\n"
    "  ld.shared.f32   %f26, [_ZZ15qs_diag_sum_f32E2sm+16];\n"
    "  add.f32   %f27, %f25, %f26;\n"
    "  ld.shared.f32   %f28, [_ZZ15qs_diag_sum_f32E2sm+20];\n"
    "  add.f32   %f29, %f27, %f28;\n"
    "  ld.shared.f32   %f30, [_ZZ15qs_diag_sum_f32E2sm+24];\n"
    "  add.f32   %f31, %f29, %f30;\n"
    "  ld.shared.f32   %f32, [_ZZ15qs_diag_sum_f32E2sm+28];\n"
    "  add.f32   %f33, %f31, %f32;\n"
    "  cvta.to.global.u64   %rd9, %rd2;\n"
    "  st.global.f32   [%rd9], %f33;\n"
    "$L__BB7_7:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_hessian_damp_f32(\n"
    "  .param .u64 qs_hessian_damp_f32_param_0,\n"
    "  .param .u64 qs_hessian_damp_f32_param_1,\n"
    "  .param .u64 qs_hessian_damp_f32_param_2,\n"
    "  .param .u32 qs_hessian_damp_f32_param_3,\n"
    "  .param .f32 qs_hessian_damp_f32_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .f32   %f<20>;\n"
    "  .reg .b32   %r<9>;\n"
    "  .reg .b64   %rd<41>;\n"
    "  ld.param.u64   %rd8, [qs_hessian_damp_f32_param_0];\n"
    "  ld.param.u64   %rd9, [qs_hessian_damp_f32_param_1];\n"
    "  ld.param.u64   %rd10, [qs_hessian_damp_f32_param_2];\n"
    "  ld.param.u32   %r1, [qs_hessian_damp_f32_param_3];\n"
    "  ld.param.f32   %f6, [qs_hessian_damp_f32_param_4];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  mul.wide.u32   %rd11, %r2, 256;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  cvt.u64.u32   %rd12, %r3;\n"
    "  add.s64   %rd1, %rd11, %rd12;\n"
    "  cvt.u64.u32   %rd2, %r1;\n"
    "  mul.wide.u32   %rd13, %r1, %r1;\n"
    "  setp.ge.u64   %p1, %rd1, %rd13;\n"
    "  @%p1 bra   $L__BB8_9;\n"
    "  and.b64    %rd14, %rd1, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd14, 0;\n"
    "  @%p2 bra   $L__BB8_3;\n"
    "  div.u64   %rd40, %rd1, %rd2;\n"
    "  bra.uni   $L__BB8_4;\n"
    "$L__BB8_3:\n"
    "  cvt.u32.u64   %r4, %rd2;\n"
    "  cvt.u32.u64   %r5, %rd1;\n"
    "  div.u32   %r6, %r5, %r4;\n"
    "  cvt.u64.u32   %rd40, %r6;\n"
    "$L__BB8_4:\n"
    "  cvta.to.global.u64   %rd15, %rd8;\n"
    "  and.b64    %rd6, %rd40, 4294967295;\n"
    "  mul.lo.s64   %rd16, %rd6, %rd2;\n"
    "  sub.s64   %rd17, %rd1, %rd16;\n"
    "  cvt.u32.u64   %r7, %rd17;\n"
    "  cvt.rn.f32.u32   %f10, %r1;\n"
    "  cvta.to.global.u64   %rd18, %rd10;\n"
    "  ld.global.nc.f32   %f11, [%rd18];\n"
    "  div.rn.f32   %f12, %f11, %f10;\n"
    "  mul.f32   %f8, %f12, %f6;\n"
    "  mov.f32   %f9, 0f3727C5AC;\n"
    "  max.f32 %f7, %f8, %f9;\n"
    "  add.s64   %rd19, %rd16, %rd6;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd15, %rd20;\n"
    "  ld.global.nc.f32   %f2, [%rd21];\n"
    "  and.b64    %rd22, %rd17, 4294967295;\n"
    "  mul.lo.s64   %rd23, %rd22, %rd2;\n"
    "  add.s64   %rd24, %rd23, %rd22;\n"
    "  shl.b64   %rd25, %rd24, 2;\n"
    "  add.s64   %rd7, %rd15, %rd25;\n"
    "  cvt.u32.u64   %r8, %rd40;\n"
    "  setp.eq.s32   %p3, %r8, %r7;\n"
    "  @%p3 bra   $L__BB8_7;\n"
    "  bra.uni   $L__BB8_5;\n"
    "$L__BB8_7:\n"
    "  setp.leu.f32   %p7, %f2, 0f00000000;\n"
    "  selp.f32   %f18, 0f3F800000, %f2, %p7;\n"
    "  add.f32   %f19, %f7, %f18;\n"
    "  bra.uni   $L__BB8_8;\n"
    "$L__BB8_5:\n"
    "  setp.leu.f32   %p4, %f2, 0f00000000;\n"
    "  mov.f32   %f19, 0f00000000;\n"
    "  ld.global.nc.f32   %f14, [%rd7];\n"
    "  setp.leu.f32   %p5, %f14, 0f00000000;\n"
    "  or.pred    %p6, %p4, %p5;\n"
    "  @%p6 bra   $L__BB8_8;\n"
    "  shl.b64   %rd27, %rd1, 2;\n"
    "  add.s64   %rd28, %rd15, %rd27;\n"
    "  add.s64   %rd34, %rd23, %rd6;\n"
    "  shl.b64   %rd35, %rd34, 2;\n"
    "  add.s64   %rd36, %rd15, %rd35;\n"
    "  ld.global.nc.f32   %f15, [%rd36];\n"
    "  ld.global.nc.f32   %f16, [%rd28];\n"
    "  add.f32   %f17, %f16, %f15;\n"
    "  mul.f32   %f19, %f17, 0f3F000000;\n"
    "$L__BB8_8:\n"
    "  cvta.to.global.u64   %rd37, %rd9;\n"
    "  shl.b64   %rd38, %rd1, 2;\n"
    "  add.s64   %rd39, %rd37, %rd38;\n"
    "  st.global.f32   [%rd39], %f19;\n"
    "$L__BB8_9:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_chol_panel_64(\n"
    "  .param .u64 qs_chol_panel_64_param_0,\n"
    "  .param .u32 qs_chol_panel_64_param_1,\n"
    "  .param .u32 qs_chol_panel_64_param_2,\n"
    "  .param .u64 qs_chol_panel_64_param_3\n"
    ")\n"
    ".maxntid 64, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<36>;\n"
    "  .reg .f32   %f<16>;\n"
    "  .reg .b32   %r<224>;\n"
    "  .reg .f64   %fd<27>;\n"
    "  .reg .b64   %rd<91>;\n"
    "  .shared .align 8 .b8 _ZZ16qs_chol_panel_64E2sm[33280];\n"
    "  ld.param.u64   %rd8, [qs_chol_panel_64_param_0];\n"
    "  ld.param.u32   %r91, [qs_chol_panel_64_param_1];\n"
    "  ld.param.u32   %r92, [qs_chol_panel_64_param_2];\n"
    "  ld.param.u64   %rd7, [qs_chol_panel_64_param_3];\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  mov.u32 %r93, %tid.x;\n"
    "  sub.s32   %r94, %r91, %r92;\n"
    "  min.u32   %r2, %r94, 64;\n"
    "  setp.ge.u32   %p2, %r93, %r2;\n"
    "  setp.eq.s32   %p3, %r2, 0;\n"
    "  or.pred    %p4, %p3, %p2;\n"
    "  @%p4 bra   $L__BB9_7;\n"
    "  add.s32   %r96, %r93, %r92;\n"
    "  mul.wide.u32   %rd2, %r96, %r91;\n"
    "  not.b32   %r97, %r91;\n"
    "  add.s32   %r98, %r97, %r92;\n"
    "  max.u32   %r99, %r98, -65;\n"
    "  mov.u32   %r100, -2;\n"
    "  sub.s32   %r101, %r100, %r99;\n"
    "  and.b32    %r193, %r2, 3;\n"
    "  setp.lt.u32   %p5, %r101, 3;\n"
    "  mov.u32   %r191, 0;\n"
    "  @%p5 bra   $L__BB9_4;\n"
    "  sub.s32   %r190, %r2, %r193;\n"
    "  mov.u32   %r191, 0;\n"
    "$L__BB9_3:\n"
    "  add.s32   %r103, %r191, %r92;\n"
    "  cvt.u64.u32   %rd9, %r103;\n"
    "  add.s64   %rd10, %rd2, %rd9;\n"
    "  shl.b64   %rd11, %rd10, 2;\n"
    "  add.s64   %rd12, %rd1, %rd11;\n"
    "  ld.global.f32   %f1, [%rd12];\n"
    "  cvt.f64.f32   %fd3, %f1;\n"
    "  mov.u32   %r104, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r105, %r93, 520, %r104;\n"
    "  shl.b32   %r106, %r191, 3;\n"
    "  add.s32   %r107, %r105, %r106;\n"
    "  st.shared.f64   [%r107], %fd3;\n"
    "  add.s32   %r108, %r103, 1;\n"
    "  cvt.u64.u32   %rd13, %r108;\n"
    "  add.s64   %rd14, %rd2, %rd13;\n"
    "  shl.b64   %rd15, %rd14, 2;\n"
    "  add.s64   %rd16, %rd1, %rd15;\n"
    "  ld.global.f32   %f2, [%rd16];\n"
    "  cvt.f64.f32   %fd4, %f2;\n"
    "  st.shared.f64   [%r107+8], %fd4;\n"
    "  add.s32   %r109, %r103, 2;\n"
    "  cvt.u64.u32   %rd17, %r109;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  shl.b64   %rd19, %rd18, 2;\n"
    "  add.s64   %rd20, %rd1, %rd19;\n"
    "  ld.global.f32   %f3, [%rd20];\n"
    "  cvt.f64.f32   %fd5, %f3;\n"
    "  st.shared.f64   [%r107+16], %fd5;\n"
    "  add.s32   %r110, %r103, 3;\n"
    "  cvt.u64.u32   %rd21, %r110;\n"
    "  add.s64   %rd22, %rd2, %rd21;\n"
    "  shl.b64   %rd23, %rd22, 2;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  ld.global.f32   %f4, [%rd24];\n"
    "  cvt.f64.f32   %fd6, %f4;\n"
    "  st.shared.f64   [%r107+24], %fd6;\n"
    "  add.s32   %r191, %r191, 4;\n"
    "  add.s32   %r190, %r190, -4;\n"
    "  setp.ne.s32   %p6, %r190, 0;\n"
    "  @%p6 bra   $L__BB9_3;\n"
    "$L__BB9_4:\n"
    "  setp.eq.s32   %p7, %r193, 0;\n"
    "  @%p7 bra   $L__BB9_7;\n"
    "  mov.u32   %r112, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r113, %r93, 520, %r112;\n"
    "$L__BB9_6:\n"
    "  .pragma \"nounroll\";\n"
    "  add.s32   %r111, %r191, %r92;\n"
    "  cvt.u64.u32   %rd25, %r111;\n"
    "  add.s64   %rd26, %rd2, %rd25;\n"
    "  shl.b64   %rd27, %rd26, 2;\n"
    "  add.s64   %rd28, %rd1, %rd27;\n"
    "  ld.global.f32   %f5, [%rd28];\n"
    "  cvt.f64.f32   %fd7, %f5;\n"
    "  shl.b32   %r114, %r191, 3;\n"
    "  add.s32   %r115, %r113, %r114;\n"
    "  st.shared.f64   [%r115], %fd7;\n"
    "  add.s32   %r191, %r191, 1;\n"
    "  add.s32   %r193, %r193, -1;\n"
    "  setp.ne.s32   %p8, %r193, 0;\n"
    "  @%p8 bra   $L__BB9_6;\n"
    "$L__BB9_7:\n"
    "  bar.sync 0;\n"
    "  @%p3 bra   $L__BB9_22;\n"
    "  mov.u32   %r117, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r118, %r93, 520, %r117;\n"
    "  add.s32   %r14, %r118, 8;\n"
    "  cvta.to.global.u64   %rd3, %rd7;\n"
    "  mov.u32   %r194, 0;\n"
    "$L__BB9_9:\n"
    "  mad.lo.s32   %r120, %r194, 520, %r117;\n"
    "  shl.b32   %r121, %r194, 3;\n"
    "  add.s32   %r16, %r120, %r121;\n"
    "  setp.ne.s32   %p10, %r93, 0;\n"
    "  @%p10 bra   $L__BB9_13;\n"
    "  ld.shared.f64   %fd1, [%r16];\n"
    "  setp.leu.f64   %p11, %fd1, 0d3D719799812DEA11;\n"
    "  @%p11 bra   $L__BB9_12;\n"
    "  bra.uni   $L__BB9_11;\n"
    "$L__BB9_12:\n"
    "  mov.u32   %r122, 1;\n"
    "  st.global.u32   [%rd3], %r122;\n"
    "  mov.u64   %rd29, 4517329193108106637;\n"
    "  st.shared.u64   [%r16], %rd29;\n"
    "  bra.uni   $L__BB9_13;\n"
    "$L__BB9_11:\n"
    "  sqrt.rn.f64 %fd8, %fd1;\n"
    "  st.shared.f64   [%r16], %fd8;\n"
    "$L__BB9_13:\n"
    "  setp.lt.u32   %p12, %r93, %r2;\n"
    "  bar.sync 0;\n"
    "  setp.gt.u32   %p13, %r93, %r194;\n"
    "  and.pred    %p1, %p12, %p13;\n"
    "  add.s32   %r17, %r118, %r121;\n"
    "  not.pred   %p14, %p1;\n"
    "  @%p14 bra   $L__BB9_15;\n"
    "  ld.shared.f64   %fd10, [%r16];\n"
    "  ld.shared.f64   %fd11, [%r17];\n"
    "  div.rn.f64   %fd12, %fd11, %fd10;\n"
    "  st.shared.f64   [%r17], %fd12;\n"
    "$L__BB9_15:\n"
    "  setp.ge.u32   %p15, %r93, %r194;\n"
    "  @%p15 bra   $L__BB9_17;\n"
    "  mov.u64   %rd30, 0;\n"
    "  st.shared.u64   [%r17], %rd30;\n"
    "$L__BB9_17:\n"
    "  bar.sync 0;\n"
    "  @%p14 bra   $L__BB9_21;\n"
    "  add.s32   %r197, %r194, 1;\n"
    "  setp.gt.u32   %p17, %r197, %r93;\n"
    "  @%p17 bra   $L__BB9_21;\n"
    "  ld.shared.f64   %fd2, [%r17];\n"
    "  mad.lo.s32   %r127, %r194, 528, %r117;\n"
    "  add.s32   %r196, %r127, 520;\n"
    "  add.s32   %r195, %r14, %r121;\n"
    "$L__BB9_20:\n"
    "  ld.shared.f64   %fd13, [%r196];\n"
    "  mul.f64   %fd14, %fd2, %fd13;\n"
    "  ld.shared.f64   %fd15, [%r195];\n"
    "  sub.f64   %fd16, %fd15, %fd14;\n"
    "  st.shared.f64   [%r195], %fd16;\n"
    "  add.s32   %r196, %r196, 520;\n"
    "  add.s32   %r195, %r195, 8;\n"
    "  add.s32   %r197, %r197, 1;\n"
    "  setp.le.u32   %p18, %r197, %r93;\n"
    "  @%p18 bra   $L__BB9_20;\n"
    "$L__BB9_21:\n"
    "  bar.sync 0;\n"
    "  add.s32   %r194, %r194, 1;\n"
    "  setp.lt.u32   %p19, %r194, %r2;\n"
    "  @%p19 bra   $L__BB9_9;\n"
    "$L__BB9_22:\n"
    "  @%p2 bra   $L__BB9_44;\n"
    "  add.s32   %r130, %r93, 1;\n"
    "  min.u32   %r28, %r130, %r2;\n"
    "  setp.eq.s32   %p21, %r28, 0;\n"
    "  mov.u32   %r215, 0;\n"
    "  @%p21 bra   $L__BB9_30;\n"
    "  add.s32   %r133, %r93, %r92;\n"
    "  mul.wide.u32   %rd4, %r133, %r91;\n"
    "  not.b32   %r134, %r91;\n"
    "  add.s32   %r135, %r134, %r92;\n"
    "  mov.u32   %r136, -2;\n"
    "  sub.s32   %r29, %r136, %r93;\n"
    "  max.u32   %r137, %r135, %r29;\n"
    "  max.u32   %r138, %r137, -65;\n"
    "  sub.s32   %r139, %r136, %r138;\n"
    "  and.b32    %r206, %r28, 3;\n"
    "  setp.lt.u32   %p22, %r139, 3;\n"
    "  mov.u32   %r215, 0;\n"
    "  @%p22 bra   $L__BB9_27;\n"
    "  mov.u32   %r141, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r142, %r93, 520, %r141;\n"
    "  add.s32   %r199, %r142, 16;\n"
    "  add.s32   %r198, %r92, 3;\n"
    "  add.s32   %r143, %r92, -1;\n"
    "  sub.s32   %r144, %r143, %r91;\n"
    "  max.u32   %r145, %r144, %r29;\n"
    "  max.u32   %r146, %r145, -65;\n"
    "  add.s32   %r147, %r146, %r206;\n"
    "  add.s32   %r33, %r147, 1;\n"
    "  mov.u32   %r215, 0;\n"
    "$L__BB9_26:\n"
    "  ld.shared.f64   %fd17, [%r199+-16];\n"
    "  cvt.rn.f32.f64   %f6, %fd17;\n"
    "  add.s32   %r148, %r198, -3;\n"
    "  cvt.u64.u32   %rd31, %r148;\n"
    "  add.s64   %rd32, %rd4, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 2;\n"
    "  add.s64   %rd34, %rd1, %rd33;\n"
    "  st.global.f32   [%rd34], %f6;\n"
    "  ld.shared.f64   %fd18, [%r199+-8];\n"
    "  cvt.rn.f32.f64   %f7, %fd18;\n"
    "  add.s32   %r149, %r198, -2;\n"
    "  cvt.u64.u32   %rd35, %r149;\n"
    "  add.s64   %rd36, %rd4, %rd35;\n"
    "  shl.b64   %rd37, %rd36, 2;\n"
    "  add.s64   %rd38, %rd1, %rd37;\n"
    "  st.global.f32   [%rd38], %f7;\n"
    "  ld.shared.f64   %fd19, [%r199];\n"
    "  cvt.rn.f32.f64   %f8, %fd19;\n"
    "  add.s32   %r150, %r198, -1;\n"
    "  cvt.u64.u32   %rd39, %r150;\n"
    "  add.s64   %rd40, %rd4, %rd39;\n"
    "  shl.b64   %rd41, %rd40, 2;\n"
    "  add.s64   %rd42, %rd1, %rd41;\n"
    "  st.global.f32   [%rd42], %f8;\n"
    "  ld.shared.f64   %fd20, [%r199+8];\n"
    "  cvt.rn.f32.f64   %f9, %fd20;\n"
    "  cvt.u64.u32   %rd43, %r198;\n"
    "  add.s64   %rd44, %rd4, %rd43;\n"
    "  shl.b64   %rd45, %rd44, 2;\n"
    "  add.s64   %rd46, %rd1, %rd45;\n"
    "  st.global.f32   [%rd46], %f9;\n"
    "  add.s32   %r199, %r199, 32;\n"
    "  add.s32   %r198, %r198, 4;\n"
    "  add.s32   %r215, %r215, 4;\n"
    "  add.s32   %r151, %r33, %r215;\n"
    "  setp.ne.s32   %p23, %r151, 0;\n"
    "  @%p23 bra   $L__BB9_26;\n"
    "$L__BB9_27:\n"
    "  setp.eq.s32   %p24, %r206, 0;\n"
    "  @%p24 bra   $L__BB9_30;\n"
    "  add.s32   %r204, %r215, %r92;\n"
    "  mov.u32   %r152, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r153, %r93, 520, %r152;\n"
    "  shl.b32   %r154, %r215, 3;\n"
    "  add.s32   %r203, %r153, %r154;\n"
    "$L__BB9_29:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f64   %fd21, [%r203];\n"
    "  cvt.rn.f32.f64   %f10, %fd21;\n"
    "  cvt.u64.u32   %rd47, %r204;\n"
    "  add.s64   %rd48, %rd4, %rd47;\n"
    "  shl.b64   %rd49, %rd48, 2;\n"
    "  add.s64   %rd50, %rd1, %rd49;\n"
    "  st.global.f32   [%rd50], %f10;\n"
    "  add.s32   %r215, %r215, 1;\n"
    "  add.s32   %r204, %r204, 1;\n"
    "  add.s32   %r203, %r203, 8;\n"
    "  add.s32   %r206, %r206, -1;\n"
    "  setp.ne.s32   %p25, %r206, 0;\n"
    "  @%p25 bra   $L__BB9_29;\n"
    "$L__BB9_30:\n"
    "  setp.ge.u32   %p26, %r215, %r2;\n"
    "  @%p26 bra   $L__BB9_37;\n"
    "  add.s32   %r156, %r93, %r92;\n"
    "  mul.wide.u32   %rd5, %r156, %r91;\n"
    "  not.b32   %r157, %r91;\n"
    "  add.s32   %r158, %r157, %r92;\n"
    "  max.u32   %r53, %r158, -65;\n"
    "  not.b32   %r159, %r215;\n"
    "  sub.s32   %r160, %r159, %r53;\n"
    "  and.b32    %r210, %r160, 3;\n"
    "  setp.eq.s32   %p27, %r210, 0;\n"
    "  mov.u32   %r211, %r215;\n"
    "  @%p27 bra   $L__BB9_34;\n"
    "  add.s32   %r208, %r215, %r92;\n"
    "  mov.u32   %r211, %r215;\n"
    "$L__BB9_33:\n"
    "  .pragma \"nounroll\";\n"
    "  cvt.u64.u32   %rd51, %r208;\n"
    "  add.s64   %rd52, %rd5, %rd51;\n"
    "  shl.b64   %rd53, %rd52, 2;\n"
    "  add.s64   %rd54, %rd1, %rd53;\n"
    "  mov.u32   %r161, 0;\n"
    "  st.global.u32   [%rd54], %r161;\n"
    "  add.s32   %r211, %r211, 1;\n"
    "  add.s32   %r208, %r208, 1;\n"
    "  add.s32   %r210, %r210, -1;\n"
    "  setp.ne.s32   %p28, %r210, 0;\n"
    "  @%p28 bra   $L__BB9_33;\n"
    "$L__BB9_34:\n"
    "  mov.u32   %r162, -2;\n"
    "  sub.s32   %r163, %r162, %r215;\n"
    "  sub.s32   %r164, %r163, %r53;\n"
    "  setp.lt.u32   %p29, %r164, 3;\n"
    "  mov.u32   %r215, %r211;\n"
    "  @%p29 bra   $L__BB9_37;\n"
    "  add.s32   %r165, %r211, %r92;\n"
    "  add.s32   %r213, %r165, 3;\n"
    "  mov.u32   %r215, %r211;\n"
    "$L__BB9_36:\n"
    "  add.s32   %r166, %r92, %r215;\n"
    "  cvt.u64.u32   %rd55, %r166;\n"
    "  add.s64   %rd56, %rd5, %rd55;\n"
    "  shl.b64   %rd57, %rd56, 2;\n"
    "  add.s64   %rd58, %rd1, %rd57;\n"
    "  mov.u32   %r167, 0;\n"
    "  st.global.u32   [%rd58], %r167;\n"
    "  add.s32   %r168, %r213, -2;\n"
    "  cvt.u64.u32   %rd59, %r168;\n"
    "  add.s64   %rd60, %rd5, %rd59;\n"
    "  shl.b64   %rd61, %rd60, 2;\n"
    "  add.s64   %rd62, %rd1, %rd61;\n"
    "  st.global.u32   [%rd62], %r167;\n"
    "  add.s32   %r169, %r213, -1;\n"
    "  cvt.u64.u32   %rd63, %r169;\n"
    "  add.s64   %rd64, %rd5, %rd63;\n"
    "  shl.b64   %rd65, %rd64, 2;\n"
    "  add.s64   %rd66, %rd1, %rd65;\n"
    "  st.global.u32   [%rd66], %r167;\n"
    "  cvt.u64.u32   %rd67, %r213;\n"
    "  add.s64   %rd68, %rd5, %rd67;\n"
    "  shl.b64   %rd69, %rd68, 2;\n"
    "  add.s64   %rd70, %rd1, %rd69;\n"
    "  st.global.u32   [%rd70], %r167;\n"
    "  add.s32   %r213, %r213, 4;\n"
    "  add.s32   %r215, %r215, 4;\n"
    "  setp.lt.u32   %p30, %r215, %r2;\n"
    "  @%p30 bra   $L__BB9_36;\n"
    "$L__BB9_37:\n"
    "  setp.ge.u32   %p31, %r215, %r2;\n"
    "  @%p31 bra   $L__BB9_44;\n"
    "  add.s32   %r170, %r93, %r92;\n"
    "  mul.wide.u32   %rd6, %r170, %r91;\n"
    "  not.b32   %r171, %r91;\n"
    "  add.s32   %r172, %r171, %r92;\n"
    "  max.u32   %r70, %r172, -65;\n"
    "  not.b32   %r173, %r215;\n"
    "  sub.s32   %r174, %r173, %r70;\n"
    "  and.b32    %r219, %r174, 3;\n"
    "  setp.eq.s32   %p32, %r219, 0;\n"
    "  mov.u32   %r220, %r215;\n"
    "  @%p32 bra   $L__BB9_41;\n"
    "  add.s32   %r217, %r215, %r92;\n"
    "  mov.u32   %r175, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r176, %r93, 520, %r175;\n"
    "  shl.b32   %r177, %r215, 3;\n"
    "  add.s32   %r216, %r176, %r177;\n"
    "  mov.u32   %r220, %r215;\n"
    "$L__BB9_40:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.shared.f64   %fd22, [%r216];\n"
    "  cvt.rn.f32.f64   %f11, %fd22;\n"
    "  cvt.u64.u32   %rd71, %r217;\n"
    "  add.s64   %rd72, %rd6, %rd71;\n"
    "  shl.b64   %rd73, %rd72, 2;\n"
    "  add.s64   %rd74, %rd1, %rd73;\n"
    "  st.global.f32   [%rd74], %f11;\n"
    "  add.s32   %r220, %r220, 1;\n"
    "  add.s32   %r217, %r217, 1;\n"
    "  add.s32   %r216, %r216, 8;\n"
    "  add.s32   %r219, %r219, -1;\n"
    "  setp.ne.s32   %p33, %r219, 0;\n"
    "  @%p33 bra   $L__BB9_40;\n"
    "$L__BB9_41:\n"
    "  mov.u32   %r178, -2;\n"
    "  sub.s32   %r179, %r178, %r215;\n"
    "  sub.s32   %r180, %r179, %r70;\n"
    "  setp.lt.u32   %p34, %r180, 3;\n"
    "  @%p34 bra   $L__BB9_44;\n"
    "  add.s32   %r181, %r220, %r92;\n"
    "  add.s32   %r222, %r181, 3;\n"
    "  mov.u32   %r182, _ZZ16qs_chol_panel_64E2sm;\n"
    "  mad.lo.s32   %r183, %r93, 520, %r182;\n"
    "  shl.b32   %r184, %r220, 3;\n"
    "  add.s32   %r185, %r183, %r184;\n"
    "  add.s32   %r221, %r185, 16;\n"
    "$L__BB9_43:\n"
    "  ld.shared.f64   %fd23, [%r221+-16];\n"
    "  cvt.rn.f32.f64   %f12, %fd23;\n"
    "  add.s32   %r186, %r92, %r220;\n"
    "  cvt.u64.u32   %rd75, %r186;\n"
    "  add.s64   %rd76, %rd6, %rd75;\n"
    "  shl.b64   %rd77, %rd76, 2;\n"
    "  add.s64   %rd78, %rd1, %rd77;\n"
    "  st.global.f32   [%rd78], %f12;\n"
    "  ld.shared.f64   %fd24, [%r221+-8];\n"
    "  cvt.rn.f32.f64   %f13, %fd24;\n"
    "  add.s32   %r187, %r222, -2;\n"
    "  cvt.u64.u32   %rd79, %r187;\n"
    "  add.s64   %rd80, %rd6, %rd79;\n"
    "  shl.b64   %rd81, %rd80, 2;\n"
    "  add.s64   %rd82, %rd1, %rd81;\n"
    "  st.global.f32   [%rd82], %f13;\n"
    "  ld.shared.f64   %fd25, [%r221];\n"
    "  cvt.rn.f32.f64   %f14, %fd25;\n"
    "  add.s32   %r188, %r222, -1;\n"
    "  cvt.u64.u32   %rd83, %r188;\n"
    "  add.s64   %rd84, %rd6, %rd83;\n"
    "  shl.b64   %rd85, %rd84, 2;\n"
    "  add.s64   %rd86, %rd1, %rd85;\n"
    "  st.global.f32   [%rd86], %f14;\n"
    "  ld.shared.f64   %fd26, [%r221+8];\n"
    "  cvt.rn.f32.f64   %f15, %fd26;\n"
    "  cvt.u64.u32   %rd87, %r222;\n"
    "  add.s64   %rd88, %rd6, %rd87;\n"
    "  shl.b64   %rd89, %rd88, 2;\n"
    "  add.s64   %rd90, %rd1, %rd89;\n"
    "  st.global.f32   [%rd90], %f15;\n"
    "  add.s32   %r222, %r222, 4;\n"
    "  add.s32   %r221, %r221, 32;\n"
    "  add.s32   %r220, %r220, 4;\n"
    "  setp.lt.u32   %p35, %r220, %r2;\n"
    "  @%p35 bra   $L__BB9_43;\n"
    "$L__BB9_44:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_chol_trsm_right_64(\n"
    "  .param .u64 qs_chol_trsm_right_64_param_0,\n"
    "  .param .u32 qs_chol_trsm_right_64_param_1,\n"
    "  .param .u32 qs_chol_trsm_right_64_param_2\n"
    ")\n"
    ".maxntid 64, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<16>;\n"
    "  .reg .f32   %f<47>;\n"
    "  .reg .b32   %r<95>;\n"
    "  .reg .b64   %rd<35>;\n"
    "  .shared .align 4 .b8 _ZZ21qs_chol_trsm_right_64E3L11[16640];\n"
    "  .shared .align 4 .b8 _ZZ21qs_chol_trsm_right_64E2rb[16640];\n"
    "  ld.param.u64   %rd8, [qs_chol_trsm_right_64_param_0];\n"
    "  ld.param.u32   %r33, [qs_chol_trsm_right_64_param_1];\n"
    "  ld.param.u32   %r34, [qs_chol_trsm_right_64_param_2];\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  mov.u32 %r35, %tid.x;\n"
    "  sub.s32   %r36, %r33, %r34;\n"
    "  min.u32   %r2, %r36, 64;\n"
    "  setp.ge.u32   %p1, %r35, %r2;\n"
    "  @%p1 bra   $L__BB10_7;\n"
    "  add.s32   %r38, %r35, %r34;\n"
    "  mul.wide.u32   %rd2, %r38, %r33;\n"
    "  not.b32   %r39, %r33;\n"
    "  add.s32   %r40, %r39, %r34;\n"
    "  max.u32   %r41, %r40, -65;\n"
    "  mov.u32   %r42, -2;\n"
    "  sub.s32   %r43, %r42, %r41;\n"
    "  and.b32    %r88, %r2, 3;\n"
    "  setp.lt.u32   %p2, %r43, 3;\n"
    "  mov.u32   %r86, 0;\n"
    "  @%p2 bra   $L__BB10_4;\n"
    "  sub.s32   %r85, %r2, %r88;\n"
    "  mov.u32   %r86, 0;\n"
    "$L__BB10_3:\n"
    "  add.s32   %r45, %r86, %r34;\n"
    "  cvt.u64.u32   %rd9, %r45;\n"
    "  add.s64   %rd10, %rd2, %rd9;\n"
    "  shl.b64   %rd11, %rd10, 2;\n"
    "  add.s64   %rd12, %rd1, %rd11;\n"
    "  ld.global.f32   %f10, [%rd12];\n"
    "  mov.u32   %r46, _ZZ21qs_chol_trsm_right_64E3L11;\n"
    "  mad.lo.s32   %r47, %r35, 260, %r46;\n"
    "  shl.b32   %r48, %r86, 2;\n"
    "  add.s32   %r49, %r47, %r48;\n"
    "  st.shared.f32   [%r49], %f10;\n"
    "  add.s32   %r50, %r45, 1;\n"
    "  cvt.u64.u32   %rd13, %r50;\n"
    "  add.s64   %rd14, %rd2, %rd13;\n"
    "  shl.b64   %rd15, %rd14, 2;\n"
    "  add.s64   %rd16, %rd1, %rd15;\n"
    "  ld.global.f32   %f11, [%rd16];\n"
    "  st.shared.f32   [%r49+4], %f11;\n"
    "  add.s32   %r51, %r45, 2;\n"
    "  cvt.u64.u32   %rd17, %r51;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  shl.b64   %rd19, %rd18, 2;\n"
    "  add.s64   %rd20, %rd1, %rd19;\n"
    "  ld.global.f32   %f12, [%rd20];\n"
    "  st.shared.f32   [%r49+8], %f12;\n"
    "  add.s32   %r52, %r45, 3;\n"
    "  cvt.u64.u32   %rd21, %r52;\n"
    "  add.s64   %rd22, %rd2, %rd21;\n"
    "  shl.b64   %rd23, %rd22, 2;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  ld.global.f32   %f13, [%rd24];\n"
    "  st.shared.f32   [%r49+12], %f13;\n"
    "  add.s32   %r86, %r86, 4;\n"
    "  add.s32   %r85, %r85, -4;\n"
    "  setp.ne.s32   %p3, %r85, 0;\n"
    "  @%p3 bra   $L__BB10_3;\n"
    "$L__BB10_4:\n"
    "  setp.eq.s32   %p4, %r88, 0;\n"
    "  @%p4 bra   $L__BB10_7;\n"
    "  mov.u32   %r54, _ZZ21qs_chol_trsm_right_64E3L11;\n"
    "  mad.lo.s32   %r55, %r35, 260, %r54;\n"
    "$L__BB10_6:\n"
    "  .pragma \"nounroll\";\n"
    "  add.s32   %r53, %r86, %r34;\n"
    "  cvt.u64.u32   %rd25, %r53;\n"
    "  add.s64   %rd26, %rd2, %rd25;\n"
    "  shl.b64   %rd27, %rd26, 2;\n"
    "  add.s64   %rd28, %rd1, %rd27;\n"
    "  ld.global.f32   %f14, [%rd28];\n"
    "  shl.b32   %r56, %r86, 2;\n"
    "  add.s32   %r57, %r55, %r56;\n"
    "  st.shared.f32   [%r57], %f14;\n"
    "  add.s32   %r86, %r86, 1;\n"
    "  add.s32   %r88, %r88, -1;\n"
    "  setp.ne.s32   %p5, %r88, 0;\n"
    "  @%p5 bra   $L__BB10_6;\n"
    "$L__BB10_7:\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r58, %ctaid.x;\n"
    "  shl.b32   %r59, %r58, 6;\n"
    "  add.s32   %r60, %r2, %r34;\n"
    "  add.s32   %r61, %r60, %r35;\n"
    "  add.s32   %r14, %r61, %r59;\n"
    "  setp.ge.u32   %p6, %r14, %r33;\n"
    "  setp.eq.s32   %p7, %r2, 0;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  @%p8 bra   $L__BB10_18;\n"
    "  cvt.u64.u32   %rd3, %r14;\n"
    "  cvt.u64.u32   %rd4, %r33;\n"
    "  mul.wide.u32   %rd5, %r14, %r33;\n"
    "  mov.u32   %r63, _ZZ21qs_chol_trsm_right_64E2rb;\n"
    "  mad.lo.s32   %r64, %r35, 260, %r63;\n"
    "  add.s32   %r15, %r64, 8;\n"
    "  mov.u32   %r89, 0;\n"
    "$L__BB10_9:\n"
    "  add.s32   %r65, %r89, %r34;\n"
    "  cvt.u64.u32   %rd6, %r65;\n"
    "  add.s64   %rd29, %rd5, %rd6;\n"
    "  shl.b64   %rd30, %rd29, 2;\n"
    "  add.s64   %rd7, %rd1, %rd30;\n"
    "  ld.global.f32   %f46, [%rd7];\n"
    "  setp.eq.s32   %p9, %r89, 0;\n"
    "  @%p9 bra   $L__BB10_17;\n"
    "  add.s32   %r67, %r89, -1;\n"
    "  and.b32    %r17, %r89, 3;\n"
    "  setp.lt.u32   %p10, %r67, 3;\n"
    "  mov.u32   %r94, 0;\n"
    "  @%p10 bra   $L__BB10_13;\n"
    "  sub.s32   %r93, %r89, %r17;\n"
    "  mov.u32   %r69, _ZZ21qs_chol_trsm_right_64E3L11;\n"
    "  mad.lo.s32   %r70, %r89, 260, %r69;\n"
    "  add.s32   %r91, %r70, 8;\n"
    "  mov.u32   %r94, 0;\n"
    "  mov.u32   %r90, %r15;\n"
    "$L__BB10_12:\n"
    "  ld.shared.f32   %f16, [%r91+-8];\n"
    "  ld.shared.f32   %f17, [%r90+-8];\n"
    "  mul.f32   %f18, %f17, %f16;\n"
    "  sub.f32   %f19, %f46, %f18;\n"
    "  ld.shared.f32   %f20, [%r91+-4];\n"
    "  ld.shared.f32   %f21, [%r90+-4];\n"
    "  mul.f32   %f22, %f21, %f20;\n"
    "  sub.f32   %f23, %f19, %f22;\n"
    "  ld.shared.f32   %f24, [%r91];\n"
    "  ld.shared.f32   %f25, [%r90];\n"
    "  mul.f32   %f26, %f25, %f24;\n"
    "  sub.f32   %f27, %f23, %f26;\n"
    "  ld.shared.f32   %f28, [%r91+4];\n"
    "  ld.shared.f32   %f29, [%r90+4];\n"
    "  mul.f32   %f30, %f29, %f28;\n"
    "  sub.f32   %f46, %f27, %f30;\n"
    "  add.s32   %r94, %r94, 4;\n"
    "  add.s32   %r91, %r91, 16;\n"
    "  add.s32   %r90, %r90, 16;\n"
    "  add.s32   %r93, %r93, -4;\n"
    "  setp.ne.s32   %p11, %r93, 0;\n"
    "  @%p11 bra   $L__BB10_12;\n"
    "$L__BB10_13:\n"
    "  setp.eq.s32   %p12, %r17, 0;\n"
    "  @%p12 bra   $L__BB10_17;\n"
    "  shl.b32   %r73, %r94, 2;\n"
    "  add.s32   %r30, %r64, %r73;\n"
    "  mov.u32   %r74, _ZZ21qs_chol_trsm_right_64E3L11;\n"
    "  mad.lo.s32   %r75, %r89, 260, %r74;\n"
    "  add.s32   %r31, %r75, %r73;\n"
    "  ld.shared.f32   %f31, [%r31];\n"
    "  ld.shared.f32   %f32, [%r30];\n"
    "  mul.f32   %f33, %f32, %f31;\n"
    "  sub.f32   %f46, %f46, %f33;\n"
    "  setp.eq.s32   %p13, %r17, 1;\n"
    "  @%p13 bra   $L__BB10_17;\n"
    "  ld.shared.f32   %f34, [%r31+4];\n"
    "  ld.shared.f32   %f35, [%r30+4];\n"
    "  mul.f32   %f36, %f35, %f34;\n"
    "  sub.f32   %f46, %f46, %f36;\n"
    "  setp.eq.s32   %p14, %r17, 2;\n"
    "  @%p14 bra   $L__BB10_17;\n"
    "  ld.shared.f32   %f37, [%r31+8];\n"
    "  ld.shared.f32   %f38, [%r30+8];\n"
    "  mul.f32   %f39, %f38, %f37;\n"
    "  sub.f32   %f46, %f46, %f39;\n"
    "$L__BB10_17:\n"
    "  mov.u32   %r76, _ZZ21qs_chol_trsm_right_64E3L11;\n"
    "  mad.lo.s32   %r77, %r89, 260, %r76;\n"
    "  shl.b32   %r78, %r89, 2;\n"
    "  add.s32   %r79, %r77, %r78;\n"
    "  ld.shared.f32   %f42, [%r79];\n"
    "  div.rn.f32 %f40, %f46, %f42;\n"
    "  add.s32   %r82, %r64, %r78;\n"
    "  st.shared.f32   [%r82], %f40;\n"
    "  st.global.f32   [%rd7], %f40;\n"
    "  mul.lo.s64   %rd31, %rd6, %rd4;\n"
    "  add.s64   %rd32, %rd31, %rd3;\n"
    "  shl.b64   %rd33, %rd32, 2;\n"
    "  add.s64   %rd34, %rd1, %rd33;\n"
    "  mov.u32   %r83, 0;\n"
    "  st.global.u32   [%rd34], %r83;\n"
    "  add.s32   %r89, %r89, 1;\n"
    "  setp.lt.u32   %p15, %r89, %r2;\n"
    "  @%p15 bra   $L__BB10_9;\n"
    "$L__BB10_18:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_set_eye_f32(\n"
    "  .param .u64 qs_set_eye_f32_param_0,\n"
    "  .param .u32 qs_set_eye_f32_param_1\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<4>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<9>;\n"
    "  .reg .b64   %rd<17>;\n"
    "  ld.param.u64   %rd6, [qs_set_eye_f32_param_0];\n"
    "  ld.param.u32   %r3, [qs_set_eye_f32_param_1];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd7, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd8, %r2;\n"
    "  add.s64   %rd1, %rd7, %rd8;\n"
    "  cvt.u64.u32   %rd2, %r3;\n"
    "  mul.wide.u32   %rd9, %r3, %r3;\n"
    "  setp.ge.u64   %p1, %rd1, %rd9;\n"
    "  @%p1 bra   $L__BB11_5;\n"
    "  and.b64    %rd10, %rd1, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd10, 0;\n"
    "  @%p2 bra   $L__BB11_3;\n"
    "  div.u64   %rd16, %rd1, %rd2;\n"
    "  bra.uni   $L__BB11_4;\n"
    "$L__BB11_3:\n"
    "  cvt.u32.u64   %r4, %rd2;\n"
    "  cvt.u32.u64   %r5, %rd1;\n"
    "  div.u32   %r6, %r5, %r4;\n"
    "  cvt.u64.u32   %rd16, %r6;\n"
    "$L__BB11_4:\n"
    "  mul.lo.s64   %rd11, %rd16, %rd2;\n"
    "  sub.s64   %rd12, %rd1, %rd11;\n"
    "  cvt.u32.u64   %r7, %rd12;\n"
    "  cvt.u32.u64   %r8, %rd16;\n"
    "  setp.eq.s32   %p3, %r8, %r7;\n"
    "  selp.f32   %f1, 0f3F800000, 0f00000000, %p3;\n"
    "  cvta.to.global.u64   %rd13, %rd6;\n"
    "  shl.b64   %rd14, %rd1, 2;\n"
    "  add.s64   %rd15, %rd13, %rd14;\n"
    "  st.global.f32   [%rd15], %f1;\n"
    "$L__BB11_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_trsm_left_lower_64(\n"
    "  .param .u64 qs_trsm_left_lower_64_param_0,\n"
    "  .param .u64 qs_trsm_left_lower_64_param_1,\n"
    "  .param .u32 qs_trsm_left_lower_64_param_2,\n"
    "  .param .u32 qs_trsm_left_lower_64_param_3\n"
    ")\n"
    ".maxntid 64, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<16>;\n"
    "  .reg .f32   %f<47>;\n"
    "  .reg .b32   %r<97>;\n"
    "  .reg .b64   %rd<33>;\n"
    "  .shared .align 4 .b8 _ZZ21qs_trsm_left_lower_64E3L11[16640];\n"
    "  .shared .align 4 .b8 _ZZ21qs_trsm_left_lower_64E2xb[16640];\n"
    "  ld.param.u64   %rd8, [qs_trsm_left_lower_64_param_0];\n"
    "  ld.param.u64   %rd7, [qs_trsm_left_lower_64_param_1];\n"
    "  ld.param.u32   %r33, [qs_trsm_left_lower_64_param_2];\n"
    "  ld.param.u32   %r34, [qs_trsm_left_lower_64_param_3];\n"
    "  cvta.to.global.u64   %rd1, %rd8;\n"
    "  mov.u32 %r35, %tid.x;\n"
    "  sub.s32   %r36, %r33, %r34;\n"
    "  min.u32   %r2, %r36, 64;\n"
    "  setp.ge.u32   %p1, %r35, %r2;\n"
    "  @%p1 bra   $L__BB12_7;\n"
    "  add.s32   %r38, %r35, %r34;\n"
    "  mul.wide.u32   %rd2, %r38, %r33;\n"
    "  not.b32   %r39, %r33;\n"
    "  add.s32   %r40, %r39, %r34;\n"
    "  max.u32   %r41, %r40, -65;\n"
    "  mov.u32   %r42, -2;\n"
    "  sub.s32   %r43, %r42, %r41;\n"
    "  and.b32    %r90, %r2, 3;\n"
    "  setp.lt.u32   %p2, %r43, 3;\n"
    "  mov.u32   %r88, 0;\n"
    "  @%p2 bra   $L__BB12_4;\n"
    "  sub.s32   %r87, %r2, %r90;\n"
    "  mov.u32   %r88, 0;\n"
    "$L__BB12_3:\n"
    "  add.s32   %r45, %r88, %r34;\n"
    "  cvt.u64.u32   %rd9, %r45;\n"
    "  add.s64   %rd10, %rd2, %rd9;\n"
    "  shl.b64   %rd11, %rd10, 2;\n"
    "  add.s64   %rd12, %rd1, %rd11;\n"
    "  ld.global.nc.f32   %f10, [%rd12];\n"
    "  mov.u32   %r46, _ZZ21qs_trsm_left_lower_64E3L11;\n"
    "  mad.lo.s32   %r47, %r35, 260, %r46;\n"
    "  shl.b32   %r48, %r88, 2;\n"
    "  add.s32   %r49, %r47, %r48;\n"
    "  st.shared.f32   [%r49], %f10;\n"
    "  add.s32   %r50, %r45, 1;\n"
    "  cvt.u64.u32   %rd13, %r50;\n"
    "  add.s64   %rd14, %rd2, %rd13;\n"
    "  shl.b64   %rd15, %rd14, 2;\n"
    "  add.s64   %rd16, %rd1, %rd15;\n"
    "  ld.global.nc.f32   %f11, [%rd16];\n"
    "  st.shared.f32   [%r49+4], %f11;\n"
    "  add.s32   %r51, %r45, 2;\n"
    "  cvt.u64.u32   %rd17, %r51;\n"
    "  add.s64   %rd18, %rd2, %rd17;\n"
    "  shl.b64   %rd19, %rd18, 2;\n"
    "  add.s64   %rd20, %rd1, %rd19;\n"
    "  ld.global.nc.f32   %f12, [%rd20];\n"
    "  st.shared.f32   [%r49+8], %f12;\n"
    "  add.s32   %r52, %r45, 3;\n"
    "  cvt.u64.u32   %rd21, %r52;\n"
    "  add.s64   %rd22, %rd2, %rd21;\n"
    "  shl.b64   %rd23, %rd22, 2;\n"
    "  add.s64   %rd24, %rd1, %rd23;\n"
    "  ld.global.nc.f32   %f13, [%rd24];\n"
    "  st.shared.f32   [%r49+12], %f13;\n"
    "  add.s32   %r88, %r88, 4;\n"
    "  add.s32   %r87, %r87, -4;\n"
    "  setp.ne.s32   %p3, %r87, 0;\n"
    "  @%p3 bra   $L__BB12_3;\n"
    "$L__BB12_4:\n"
    "  setp.eq.s32   %p4, %r90, 0;\n"
    "  @%p4 bra   $L__BB12_7;\n"
    "  mov.u32   %r54, _ZZ21qs_trsm_left_lower_64E3L11;\n"
    "  mad.lo.s32   %r55, %r35, 260, %r54;\n"
    "$L__BB12_6:\n"
    "  .pragma \"nounroll\";\n"
    "  add.s32   %r53, %r88, %r34;\n"
    "  cvt.u64.u32   %rd25, %r53;\n"
    "  add.s64   %rd26, %rd2, %rd25;\n"
    "  shl.b64   %rd27, %rd26, 2;\n"
    "  add.s64   %rd28, %rd1, %rd27;\n"
    "  ld.global.nc.f32   %f14, [%rd28];\n"
    "  shl.b32   %r56, %r88, 2;\n"
    "  add.s32   %r57, %r55, %r56;\n"
    "  st.shared.f32   [%r57], %f14;\n"
    "  add.s32   %r88, %r88, 1;\n"
    "  add.s32   %r90, %r90, -1;\n"
    "  setp.ne.s32   %p5, %r90, 0;\n"
    "  @%p5 bra   $L__BB12_6;\n"
    "$L__BB12_7:\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r58, %ctaid.x;\n"
    "  shl.b32   %r59, %r58, 6;\n"
    "  add.s32   %r14, %r59, %r35;\n"
    "  add.s32   %r60, %r2, %r34;\n"
    "  setp.ge.u32   %p6, %r14, %r60;\n"
    "  setp.eq.s32   %p7, %r2, 0;\n"
    "  or.pred    %p8, %p6, %p7;\n"
    "  @%p8 bra   $L__BB12_18;\n"
    "  cvt.u64.u32   %rd3, %r33;\n"
    "  cvt.u64.u32   %rd4, %r14;\n"
    "  shl.b32   %r62, %r35, 2;\n"
    "  mov.u32   %r63, _ZZ21qs_trsm_left_lower_64E2xb;\n"
    "  add.s32   %r64, %r63, %r62;\n"
    "  add.s32   %r15, %r64, 520;\n"
    "  cvta.to.global.u64   %rd5, %rd7;\n"
    "  mov.u32   %r91, 0;\n"
    "$L__BB12_9:\n"
    "  add.s32   %r65, %r91, %r34;\n"
    "  cvt.u64.u32   %rd29, %r65;\n"
    "  mul.lo.s64   %rd30, %rd29, %rd3;\n"
    "  add.s64   %rd31, %rd30, %rd4;\n"
    "  shl.b64   %rd32, %rd31, 2;\n"
    "  add.s64   %rd6, %rd5, %rd32;\n"
    "  ld.global.f32   %f46, [%rd6];\n"
    "  setp.eq.s32   %p9, %r91, 0;\n"
    "  @%p9 bra   $L__BB12_17;\n"
    "  add.s32   %r67, %r91, -1;\n"
    "  and.b32    %r17, %r91, 3;\n"
    "  setp.lt.u32   %p10, %r67, 3;\n"
    "  mov.u32   %r96, 0;\n"
    "  @%p10 bra   $L__BB12_13;\n"
    "  sub.s32   %r95, %r91, %r17;\n"
    "  mov.u32   %r69, _ZZ21qs_trsm_left_lower_64E3L11;\n"
    "  mad.lo.s32   %r70, %r91, 260, %r69;\n"
    "  add.s32   %r92, %r70, 8;\n"
    "  mov.u32   %r96, 0;\n"
    "  mov.u32   %r93, %r15;\n"
    "$L__BB12_12:\n"
    "  ld.shared.f32   %f16, [%r93+-520];\n"
    "  ld.shared.f32   %f17, [%r92+-8];\n"
    "  mul.f32   %f18, %f17, %f16;\n"
    "  sub.f32   %f19, %f46, %f18;\n"
    "  ld.shared.f32   %f20, [%r93+-260];\n"
    "  ld.shared.f32   %f21, [%r92+-4];\n"
    "  mul.f32   %f22, %f21, %f20;\n"
    "  sub.f32   %f23, %f19, %f22;\n"
    "  ld.shared.f32   %f24, [%r93];\n"
    "  ld.shared.f32   %f25, [%r92];\n"
    "  mul.f32   %f26, %f25, %f24;\n"
    "  sub.f32   %f27, %f23, %f26;\n"
    "  ld.shared.f32   %f28, [%r93+260];\n"
    "  ld.shared.f32   %f29, [%r92+4];\n"
    "  mul.f32   %f30, %f29, %f28;\n"
    "  sub.f32   %f46, %f27, %f30;\n"
    "  add.s32   %r96, %r96, 4;\n"
    "  add.s32   %r93, %r93, 1040;\n"
    "  add.s32   %r92, %r92, 16;\n"
    "  add.s32   %r95, %r95, -4;\n"
    "  setp.ne.s32   %p11, %r95, 0;\n"
    "  @%p11 bra   $L__BB12_12;\n"
    "$L__BB12_13:\n"
    "  setp.eq.s32   %p12, %r17, 0;\n"
    "  @%p12 bra   $L__BB12_17;\n"
    "  mov.u32   %r71, _ZZ21qs_trsm_left_lower_64E3L11;\n"
    "  mad.lo.s32   %r72, %r91, 260, %r71;\n"
    "  shl.b32   %r73, %r96, 2;\n"
    "  add.s32   %r30, %r72, %r73;\n"
    "  mad.lo.s32   %r75, %r96, 260, %r63;\n"
    "  add.s32   %r31, %r75, %r62;\n"
    "  ld.shared.f32   %f31, [%r31];\n"
    "  ld.shared.f32   %f32, [%r30];\n"
    "  mul.f32   %f33, %f32, %f31;\n"
    "  sub.f32   %f46, %f46, %f33;\n"
    "  setp.eq.s32   %p13, %r17, 1;\n"
    "  @%p13 bra   $L__BB12_17;\n"
    "  ld.shared.f32   %f34, [%r31+260];\n"
    "  ld.shared.f32   %f35, [%r30+4];\n"
    "  mul.f32   %f36, %f35, %f34;\n"
    "  sub.f32   %f46, %f46, %f36;\n"
    "  setp.eq.s32   %p14, %r17, 2;\n"
    "  @%p14 bra   $L__BB12_17;\n"
    "  ld.shared.f32   %f37, [%r31+520];\n"
    "  ld.shared.f32   %f38, [%r30+8];\n"
    "  mul.f32   %f39, %f38, %f37;\n"
    "  sub.f32   %f46, %f46, %f39;\n"
    "$L__BB12_17:\n"
    "  mul.lo.s32   %r77, %r91, 260;\n"
    "  mov.u32   %r78, _ZZ21qs_trsm_left_lower_64E3L11;\n"
    "  add.s32   %r79, %r78, %r77;\n"
    "  shl.b32   %r80, %r91, 2;\n"
    "  add.s32   %r81, %r79, %r80;\n"
    "  ld.shared.f32   %f42, [%r81];\n"
    "  div.rn.f32 %f40, %f46, %f42;\n"
    "  add.s32   %r83, %r63, %r77;\n"
    "  add.s32   %r85, %r83, %r62;\n"
    "  st.shared.f32   [%r85], %f40;\n"
    "  st.global.f32   [%rd6], %f40;\n"
    "  add.s32   %r91, %r91, 1;\n"
    "  setp.lt.u32   %p15, %r91, %r2;\n"
    "  @%p15 bra   $L__BB12_9;\n"
    "$L__BB12_18:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_transpose_f32(\n"
    "  .param .u64 qs_transpose_f32_param_0,\n"
    "  .param .u64 qs_transpose_f32_param_1,\n"
    "  .param .u32 qs_transpose_f32_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<9>;\n"
    "  .reg .f32   %f<3>;\n"
    "  .reg .b32   %r<49>;\n"
    "  .reg .b64   %rd<19>;\n"
    "  .shared .align 4 .b8 _ZZ16qs_transpose_f32E4tile[4224];\n"
    "  ld.param.u64   %rd7, [qs_transpose_f32_param_0];\n"
    "  ld.param.u64   %rd8, [qs_transpose_f32_param_1];\n"
    "  ld.param.u32   %r26, [qs_transpose_f32_param_2];\n"
    "  mov.u32 %r27, %tid.x;\n"
    "  and.b32    %r1, %r27, 31;\n"
    "  mov.u32 %r28, %tid.x;\n"
    "  shr.u32   %r48, %r28, 5;\n"
    "  mov.u32 %r29, %ctaid.x;\n"
    "  mov.u32 %r30, %ctaid.y;\n"
    "  setp.gt.u32   %p1, %r28, 1023;\n"
    "  @%p1 bra   $L__BB13_6;\n"
    "  shl.b32   %r31, %r29, 5;\n"
    "  or.b32    %r6, %r31, %r1;\n"
    "  setp.ge.u32   %p2, %r6, %r26;\n"
    "  @%p2 bra   $L__BB13_6;\n"
    "  mov.u32   %r32, _ZZ16qs_transpose_f32E4tile;\n"
    "  mad.lo.s32   %r33, %r48, 132, %r32;\n"
    "  shl.b32   %r34, %r1, 2;\n"
    "  add.s32   %r44, %r33, %r34;\n"
    "  shl.b32   %r35, %r30, 5;\n"
    "  add.s32   %r43, %r48, %r35;\n"
    "  cvta.to.global.u64   %rd1, %rd7;\n"
    "  cvt.u64.u32   %rd2, %r6;\n"
    "  cvt.u64.u32   %rd3, %r26;\n"
    "  mov.u32   %r45, %r48;\n"
    "$L__BB13_3:\n"
    "  setp.ge.u32   %p3, %r43, %r26;\n"
    "  @%p3 bra   $L__BB13_5;\n"
    "  cvt.u64.u32   %rd9, %r43;\n"
    "  mul.lo.s64   %rd10, %rd9, %rd3;\n"
    "  add.s64   %rd11, %rd10, %rd2;\n"
    "  shl.b64   %rd12, %rd11, 2;\n"
    "  add.s64   %rd13, %rd1, %rd12;\n"
    "  ld.global.nc.f32   %f1, [%rd13];\n"
    "  st.shared.f32   [%r44], %f1;\n"
    "$L__BB13_5:\n"
    "  add.s32   %r45, %r45, 8;\n"
    "  add.s32   %r44, %r44, 1056;\n"
    "  add.s32   %r43, %r43, 8;\n"
    "  setp.lt.u32   %p4, %r45, 32;\n"
    "  @%p4 bra   $L__BB13_3;\n"
    "$L__BB13_6:\n"
    "  bar.sync 0;\n"
    "  mov.u32 %r36, %ctaid.y;\n"
    "  mov.u32 %r37, %ctaid.x;\n"
    "  @%p1 bra   $L__BB13_12;\n"
    "  shl.b32   %r38, %r36, 5;\n"
    "  or.b32    %r17, %r38, %r1;\n"
    "  setp.ge.u32   %p6, %r17, %r26;\n"
    "  @%p6 bra   $L__BB13_12;\n"
    "  mov.u32   %r39, _ZZ16qs_transpose_f32E4tile;\n"
    "  mad.lo.s32   %r40, %r1, 132, %r39;\n"
    "  shl.b32   %r41, %r48, 2;\n"
    "  add.s32   %r47, %r40, %r41;\n"
    "  shl.b32   %r42, %r37, 5;\n"
    "  add.s32   %r46, %r48, %r42;\n"
    "  cvta.to.global.u64   %rd4, %rd8;\n"
    "  cvt.u64.u32   %rd5, %r17;\n"
    "  cvt.u64.u32   %rd6, %r26;\n"
    "$L__BB13_9:\n"
    "  setp.ge.u32   %p7, %r46, %r26;\n"
    "  @%p7 bra   $L__BB13_11;\n"
    "  ld.shared.f32   %f2, [%r47];\n"
    "  cvt.u64.u32   %rd14, %r46;\n"
    "  mul.lo.s64   %rd15, %rd14, %rd6;\n"
    "  add.s64   %rd16, %rd15, %rd5;\n"
    "  shl.b64   %rd17, %rd16, 2;\n"
    "  add.s64   %rd18, %rd4, %rd17;\n"
    "  st.global.f32   [%rd18], %f2;\n"
    "$L__BB13_11:\n"
    "  add.s32   %r48, %r48, 8;\n"
    "  add.s32   %r47, %r47, 32;\n"
    "  add.s32   %r46, %r46, 8;\n"
    "  setp.lt.u32   %p8, %r48, 32;\n"
    "  @%p8 bra   $L__BB13_9;\n"
    "$L__BB13_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_bf16_to_f32(\n"
    "  .param .u64 qs_bf16_to_f32_param_0,\n"
    "  .param .u64 qs_bf16_to_f32_param_1,\n"
    "  .param .u64 qs_bf16_to_f32_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<2>;\n"
    "  .reg .b32   %r<5>;\n"
    "  .reg .b64   %rd<13>;\n"
    "  ld.param.u64   %rd2, [qs_bf16_to_f32_param_0];\n"
    "  ld.param.u64   %rd3, [qs_bf16_to_f32_param_1];\n"
    "  ld.param.u64   %rd4, [qs_bf16_to_f32_param_2];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd5, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd6, %r2;\n"
    "  add.s64   %rd1, %rd5, %rd6;\n"
    "  setp.ge.u64   %p1, %rd1, %rd4;\n"
    "  @%p1 bra   $L__BB14_2;\n"
    "  cvta.to.global.u64   %rd7, %rd2;\n"
    "  shl.b64   %rd8, %rd1, 1;\n"
    "  add.s64   %rd9, %rd7, %rd8;\n"
    "  ld.global.nc.u16   %rs1, [%rd9];\n"
    "  cvt.u32.u16   %r4, %rs1;\n"
    "  shl.b32   %r3, %r4, 16;\n"
    "  mov.b32 %f1, %r3;\n"
    "  cvta.to.global.u64   %rd10, %rd3;\n"
    "  shl.b64   %rd11, %rd1, 2;\n"
    "  add.s64   %rd12, %rd10, %rd11;\n"
    "  st.global.f32   [%rd12], %f1;\n"
    "$L__BB14_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_gptq_block128(\n"
    "  .param .u64 qs_gptq_block128_param_0,\n"
    "  .param .u64 qs_gptq_block128_param_1,\n"
    "  .param .u64 qs_gptq_block128_param_2,\n"
    "  .param .u64 qs_gptq_block128_param_3,\n"
    "  .param .u64 qs_gptq_block128_param_4,\n"
    "  .param .u32 qs_gptq_block128_param_5,\n"
    "  .param .u32 qs_gptq_block128_param_6,\n"
    "  .param .u32 qs_gptq_block128_param_7,\n"
    "  .param .u32 qs_gptq_block128_param_8\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<33>;\n"
    "  .reg .f32   %f<302>;\n"
    "  .reg .b32   %r<84>;\n"
    "  .reg .b64   %rd<77>;\n"
    "  ld.param.u64   %rd7, [qs_gptq_block128_param_0];\n"
    "  ld.param.u64   %rd8, [qs_gptq_block128_param_1];\n"
    "  ld.param.u64   %rd9, [qs_gptq_block128_param_2];\n"
    "  ld.param.u64   %rd10, [qs_gptq_block128_param_3];\n"
    "  ld.param.u64   %rd11, [qs_gptq_block128_param_4];\n"
    "  ld.param.u32   %r27, [qs_gptq_block128_param_5];\n"
    "  ld.param.u32   %r22, [qs_gptq_block128_param_6];\n"
    "  ld.param.u32   %r23, [qs_gptq_block128_param_7];\n"
    "  ld.param.u32   %r24, [qs_gptq_block128_param_8];\n"
    "  mov.u32 %r25, %tid.x;\n"
    "  shr.u32   %r28, %r25, 5;\n"
    "  and.b32    %r2, %r25, 31;\n"
    "  mov.u32 %r26, %ctaid.x;\n"
    "  shl.b32   %r29, %r26, 2;\n"
    "  add.s32   %r3, %r29, %r28;\n"
    "  setp.ge.u32   %p1, %r3, %r27;\n"
    "  @%p1 bra   $L__BB15_35;\n"
    "  cvta.to.global.u64   %rd12, %rd7;\n"
    "  cvt.u64.u32   %rd1, %r22;\n"
    "  cvt.u64.u32   %rd2, %r3;\n"
    "  mul.wide.u32   %rd13, %r3, %r22;\n"
    "  shl.b32   %r35, %r2, 2;\n"
    "  mov.u32   %r33, 2;\n"
    "  add.s32   %r36, %r35, %r23;\n"
    "  cvt.u64.u32   %rd3, %r36;\n"
    "  add.s64   %rd14, %rd13, %rd3;\n"
    "  shl.b64   %rd15, %rd14, 2;\n"
    "  add.s64   %rd16, %rd12, %rd15;\n"
    "  ld.global.nc.v4.f32   {%f291, %f292, %f293, %f294}, [%rd16];\n"
    "  mov.u32   %r30, 16;\n"
    "  mov.u32   %r34, 1;\n"
    "  abs.f32 %f67, %f291;\n"
    "  abs.f32 %f69, %f292;\n"
    "  max.f32 %f71, %f67, %f69;\n"
    "  abs.f32 %f74, %f293;\n"
    "  abs.f32 %f76, %f294;\n"
    "  max.f32 %f78, %f74, %f76;\n"
    "  max.f32 %f81, %f71, %f78;\n"
    "  shfl.sync.bfly.b32 %f84, %f81, %r30, 0x1f, 0xffffffff;\n"
    "  max.f32 %f86, %f81, %f84;\n"
    "  mov.u32   %r31, 8;\n"
    "  shfl.sync.bfly.b32 %f89, %f86, %r31, 0x1f, 0xffffffff;\n"
    "  max.f32 %f91, %f86, %f89;\n"
    "  mov.u32   %r32, 4;\n"
    "  shfl.sync.bfly.b32 %f94, %f91, %r32, 0x1f, 0xffffffff;\n"
    "  max.f32 %f96, %f91, %f94;\n"
    "  shfl.sync.bfly.b32 %f99, %f96, %r33, 0x1f, 0xffffffff;\n"
    "  max.f32 %f101, %f96, %f99;\n"
    "  shfl.sync.bfly.b32 %f104, %f101, %r34, 0x1f, 0xffffffff;\n"
    "  max.f32 %f106, %f101, %f104;\n"
    "  mov.f32   %f111, 0f40E00000;\n"
    "  div.rn.f32 %f283, %f106, %f111;\n"
    "  setp.leu.f32   %p2, %f106, 0f00000000;\n"
    "  setp.eq.s32   %p3, %r24, 0;\n"
    "  or.pred    %p4, %p3, %p2;\n"
    "  @%p4 bra   $L__BB15_13;\n"
    "  cvta.to.global.u64   %rd17, %rd8;\n"
    "  cvt.u32.u64   %r37, %rd3;\n"
    "  mul.lo.s64   %rd18, %rd3, %rd1;\n"
    "  add.s64   %rd19, %rd18, %rd3;\n"
    "  shl.b64   %rd20, %rd19, 2;\n"
    "  add.s64   %rd21, %rd17, %rd20;\n"
    "  add.s32   %r38, %r37, 1;\n"
    "  cvt.u64.u32   %rd22, %r38;\n"
    "  mul.lo.s64   %rd23, %rd22, %rd1;\n"
    "  add.s64   %rd24, %rd23, %rd22;\n"
    "  shl.b64   %rd25, %rd24, 2;\n"
    "  add.s64   %rd26, %rd17, %rd25;\n"
    "  ld.global.nc.f32   %f7, [%rd26];\n"
    "  add.s32   %r39, %r37, 2;\n"
    "  cvt.u64.u32   %rd27, %r39;\n"
    "  mul.lo.s64   %rd28, %rd27, %rd1;\n"
    "  add.s64   %rd29, %rd28, %rd27;\n"
    "  shl.b64   %rd30, %rd29, 2;\n"
    "  add.s64   %rd31, %rd17, %rd30;\n"
    "  ld.global.nc.f32   %f8, [%rd31];\n"
    "  add.s32   %r40, %r37, 3;\n"
    "  cvt.u64.u32   %rd32, %r40;\n"
    "  mul.lo.s64   %rd33, %rd32, %rd1;\n"
    "  add.s64   %rd34, %rd33, %rd32;\n"
    "  shl.b64   %rd35, %rd34, 2;\n"
    "  add.s64   %rd36, %rd17, %rd35;\n"
    "  ld.global.nc.f32   %f9, [%rd36];\n"
    "  ld.global.nc.f32   %f10, [%rd21];\n"
    "  setp.leu.f32   %p5, %f10, 0f358637BD;\n"
    "  mov.f32   %f278, 0f3F800000;\n"
    "  mov.f32   %f277, %f278;\n"
    "  @%p5 bra   $L__BB15_4;\n"
    "  mul.f32   %f119, %f10, %f10;\n"
    "  mov.f32   %f118, 0f3F800000;\n"
    "  div.rn.f32 %f277, %f118, %f119;\n"
    "$L__BB15_4:\n"
    "  setp.leu.f32   %p6, %f7, 0f358637BD;\n"
    "  @%p6 bra   $L__BB15_6;\n"
    "  mul.f32   %f123, %f7, %f7;\n"
    "  mov.f32   %f122, 0f3F800000;\n"
    "  div.rn.f32 %f278, %f122, %f123;\n"
    "$L__BB15_6:\n"
    "  setp.leu.f32   %p7, %f8, 0f358637BD;\n"
    "  mov.f32   %f280, 0f3F800000;\n"
    "  mov.f32   %f279, %f280;\n"
    "  @%p7 bra   $L__BB15_8;\n"
    "  mul.f32   %f127, %f8, %f8;\n"
    "  mov.f32   %f126, 0f3F800000;\n"
    "  div.rn.f32 %f279, %f126, %f127;\n"
    "$L__BB15_8:\n"
    "  setp.leu.f32   %p8, %f9, 0f358637BD;\n"
    "  @%p8 bra   $L__BB15_10;\n"
    "  mul.f32   %f131, %f9, %f9;\n"
    "  mov.f32   %f130, 0f3F800000;\n"
    "  div.rn.f32 %f280, %f130, %f131;\n"
    "$L__BB15_10:\n"
    "  mov.f32   %f282, 0f7F7FFFFF;\n"
    "  mov.u32   %r78, 0;\n"
    "$L__BB15_11:\n"
    "  cvt.rn.f32.u32   %f133, %r78;\n"
    "  fma.rn.f32   %f21, %f133, 0fBCCCCCCD, 0f3F800000;\n"
    "  setp.lt.f32   %p9, %f21, 0f3F333333;\n"
    "  @%p9 bra   $L__BB15_13;\n"
    "  mul.f32   %f135, %f106, %f21;\n"
    "  mov.f32   %f180, 0f40E00000;\n"
    "  div.rn.f32 %f134, %f135, %f180;\n"
    "  div.rn.f32 %f137, %f291, %f134;\n"
    "  cvt.rni.f32.f32 %f140, %f137;\n"
    "  mov.f32   %f177, 0fC1000000;\n"
    "  max.f32 %f142, %f140, %f177;\n"
    "  min.f32 %f145, %f142, %f180;\n"
    "  mul.f32   %f191, %f134, %f145;\n"
    "  mov.u32   %r46, 1;\n"
    "  div.rn.f32 %f148, %f292, %f134;\n"
    "  cvt.rni.f32.f32 %f151, %f148;\n"
    "  max.f32 %f153, %f151, %f177;\n"
    "  min.f32 %f156, %f153, %f180;\n"
    "  mul.f32   %f192, %f134, %f156;\n"
    "  mov.u32   %r45, 2;\n"
    "  div.rn.f32 %f159, %f293, %f134;\n"
    "  cvt.rni.f32.f32 %f162, %f159;\n"
    "  max.f32 %f164, %f162, %f177;\n"
    "  min.f32 %f167, %f164, %f180;\n"
    "  mul.f32   %f193, %f134, %f167;\n"
    "  div.rn.f32 %f170, %f294, %f134;\n"
    "  cvt.rni.f32.f32 %f173, %f170;\n"
    "  max.f32 %f175, %f173, %f177;\n"
    "  min.f32 %f178, %f175, %f180;\n"
    "  mul.f32   %f194, %f134, %f178;\n"
    "  sub.f32   %f195, %f291, %f191;\n"
    "  sub.f32   %f196, %f292, %f192;\n"
    "  sub.f32   %f197, %f293, %f193;\n"
    "  sub.f32   %f198, %f294, %f194;\n"
    "  mul.f32   %f199, %f195, %f195;\n"
    "  mul.f32   %f200, %f196, %f196;\n"
    "  mul.f32   %f201, %f278, %f200;\n"
    "  fma.rn.f32   %f202, %f277, %f199, %f201;\n"
    "  mul.f32   %f203, %f197, %f197;\n"
    "  fma.rn.f32   %f204, %f279, %f203, %f202;\n"
    "  mul.f32   %f205, %f198, %f198;\n"
    "  fma.rn.f32   %f182, %f280, %f205, %f204;\n"
    "  mov.u32   %r42, 16;\n"
    "  shfl.sync.bfly.b32 %f181, %f182, %r42, 0x1f, 0xffffffff;\n"
    "  add.f32   %f184, %f181, %f182;\n"
    "  mov.u32   %r43, 8;\n"
    "  shfl.sync.bfly.b32 %f183, %f184, %r43, 0x1f, 0xffffffff;\n"
    "  add.f32   %f186, %f183, %f184;\n"
    "  mov.u32   %r44, 4;\n"
    "  shfl.sync.bfly.b32 %f185, %f186, %r44, 0x1f, 0xffffffff;\n"
    "  add.f32   %f188, %f185, %f186;\n"
    "  shfl.sync.bfly.b32 %f187, %f188, %r45, 0x1f, 0xffffffff;\n"
    "  add.f32   %f190, %f187, %f188;\n"
    "  shfl.sync.bfly.b32 %f189, %f190, %r46, 0x1f, 0xffffffff;\n"
    "  add.f32   %f206, %f189, %f190;\n"
    "  setp.lt.f32   %p10, %f206, %f282;\n"
    "  selp.f32   %f282, %f206, %f282, %p10;\n"
    "  selp.f32   %f283, %f134, %f283, %p10;\n"
    "  add.s32   %r78, %r78, 1;\n"
    "  setp.le.u32   %p11, %r78, %r24;\n"
    "  @%p11 bra   $L__BB15_11;\n"
    "$L__BB15_13:\n"
    "  or.b32    %r6, %r35, 3;\n"
    "  cvta.to.global.u64   %rd37, %rd11;\n"
    "  shl.b64   %rd38, %rd2, 9;\n"
    "  add.s64   %rd39, %rd37, %rd38;\n"
    "  add.s64   %rd76, %rd39, 4;\n"
    "  add.s32   %r79, %r23, 1;\n"
    "  mov.u32   %r80, 0;\n"
    "  cvta.to.global.u64   %rd43, %rd8;\n"
    "  mov.u32   %r82, %r80;\n"
    "$L__BB15_14:\n"
    "  and.b32    %r11, %r80, 2;\n"
    "  shr.u32   %r12, %r80, 2;\n"
    "  setp.ne.s32   %p12, %r2, %r12;\n"
    "  mov.f32   %f290, 0f00000000;\n"
    "  @%p12 bra   $L__BB15_20;\n"
    "  setp.leu.f32   %p13, %f283, 0f00000000;\n"
    "  mov.f32   %f290, 0f00000000;\n"
    "  setp.eq.s32   %p14, %r11, 0;\n"
    "  selp.f32   %f33, %f291, %f293, %p14;\n"
    "  mov.f32   %f288, %f290;\n"
    "  @%p13 bra   $L__BB15_17;\n"
    "  div.rn.f32 %f209, %f33, %f283;\n"
    "  cvt.rni.f32.f32 %f288, %f209;\n"
    "$L__BB15_17:\n"
    "  mov.f32   %f216, 0fC1000000;\n"
    "  max.f32 %f214, %f288, %f216;\n"
    "  mov.f32   %f219, 0f40E00000;\n"
    "  min.f32 %f217, %f214, %f219;\n"
    "  add.s32   %r50, %r79, -1;\n"
    "  cvt.u64.u32   %rd40, %r50;\n"
    "  mul.wide.u32   %rd41, %r50, %r22;\n"
    "  add.s64   %rd42, %rd41, %rd40;\n"
    "  shl.b64   %rd44, %rd42, 2;\n"
    "  add.s64   %rd45, %rd43, %rd44;\n"
    "  ld.global.nc.f32   %f37, [%rd45];\n"
    "  setp.leu.f32   %p15, %f37, 0f2B8CBCCC;\n"
    "  @%p15 bra   $L__BB15_19;\n"
    "  mul.f32   %f224, %f283, %f217;\n"
    "  sub.f32   %f222, %f33, %f224;\n"
    "  div.rn.f32 %f290, %f222, %f37;\n"
    "$L__BB15_19:\n"
    "  st.global.f32   [%rd76+-4], %f290;\n"
    "  shl.b32   %r51, %r11, 2;\n"
    "  cvt.rzi.s32.f32   %r52, %f217;\n"
    "  add.s32   %r53, %r52, 8;\n"
    "  shl.b32   %r54, %r53, %r51;\n"
    "  or.b32    %r82, %r54, %r82;\n"
    "$L__BB15_20:\n"
    "  shfl.sync.idx.b32 %f225, %f290, %r12, 0x1f, 0xffffffff;\n"
    "  setp.le.u32   %p16, %r6, %r80;\n"
    "  @%p16 bra   $L__BB15_22;\n"
    "  add.s32   %r56, %r79, -1;\n"
    "  mul.wide.u32   %rd46, %r56, %r22;\n"
    "  add.s64   %rd47, %rd46, %rd3;\n"
    "  shl.b64   %rd49, %rd47, 2;\n"
    "  add.s64   %rd50, %rd43, %rd49;\n"
    "  ld.global.nc.v4.f32   {%f227, %f228, %f229, %f230}, [%rd50];\n"
    "  setp.gt.u32   %p17, %r35, %r80;\n"
    "  mul.f32   %f235, %f225, %f227;\n"
    "  sub.f32   %f236, %f291, %f235;\n"
    "  selp.f32   %f291, %f236, %f291, %p17;\n"
    "  setp.lt.u32   %p18, %r35, %r80;\n"
    "  mul.f32   %f237, %f225, %f228;\n"
    "  sub.f32   %f238, %f292, %f237;\n"
    "  selp.f32   %f292, %f292, %f238, %p18;\n"
    "  or.b32    %r58, %r35, 2;\n"
    "  setp.gt.u32   %p19, %r58, %r80;\n"
    "  mul.f32   %f239, %f225, %f229;\n"
    "  sub.f32   %f240, %f293, %f239;\n"
    "  selp.f32   %f293, %f240, %f293, %p19;\n"
    "  mul.f32   %f241, %f225, %f230;\n"
    "  sub.f32   %f294, %f294, %f241;\n"
    "$L__BB15_22:\n"
    "  add.s32   %r15, %r80, 1;\n"
    "  and.b32    %r16, %r15, 3;\n"
    "  mov.f32   %f297, 0f00000000;\n"
    "  @%p12 bra   $L__BB15_28;\n"
    "  setp.leu.f32   %p21, %f283, 0f00000000;\n"
    "  mov.f32   %f297, 0f00000000;\n"
    "  setp.eq.s32   %p22, %r16, 1;\n"
    "  selp.f32   %f50, %f292, %f294, %p22;\n"
    "  mov.f32   %f295, %f297;\n"
    "  @%p21 bra   $L__BB15_25;\n"
    "  div.rn.f32 %f244, %f50, %f283;\n"
    "  cvt.rni.f32.f32 %f295, %f244;\n"
    "$L__BB15_25:\n"
    "  mov.f32   %f251, 0fC1000000;\n"
    "  max.f32 %f249, %f295, %f251;\n"
    "  mov.f32   %f254, 0f40E00000;\n"
    "  min.f32 %f252, %f249, %f254;\n"
    "  cvt.rzi.s32.f32   %r59, %f252;\n"
    "  add.s32   %r60, %r59, 8;\n"
    "  shl.b32   %r61, %r16, 2;\n"
    "  shl.b32   %r62, %r60, %r61;\n"
    "  or.b32    %r82, %r62, %r82;\n"
    "  cvt.u64.u32   %rd51, %r79;\n"
    "  mul.wide.u32   %rd52, %r79, %r22;\n"
    "  add.s64   %rd53, %rd52, %rd51;\n"
    "  shl.b64   %rd55, %rd53, 2;\n"
    "  add.s64   %rd56, %rd43, %rd55;\n"
    "  ld.global.nc.f32   %f54, [%rd56];\n"
    "  setp.leu.f32   %p23, %f54, 0f2B8CBCCC;\n"
    "  @%p23 bra   $L__BB15_27;\n"
    "  mul.f32   %f259, %f283, %f252;\n"
    "  sub.f32   %f257, %f50, %f259;\n"
    "  div.rn.f32 %f297, %f257, %f54;\n"
    "$L__BB15_27:\n"
    "  st.global.f32   [%rd76], %f297;\n"
    "$L__BB15_28:\n"
    "  shfl.sync.idx.b32 %f260, %f297, %r12, 0x1f, 0xffffffff;\n"
    "  setp.le.u32   %p24, %r6, %r15;\n"
    "  @%p24 bra   $L__BB15_30;\n"
    "  mul.wide.u32   %rd57, %r79, %r22;\n"
    "  add.s64   %rd58, %rd57, %rd3;\n"
    "  shl.b64   %rd60, %rd58, 2;\n"
    "  add.s64   %rd61, %rd43, %rd60;\n"
    "  ld.global.nc.v4.f32   {%f262, %f263, %f264, %f265}, [%rd61];\n"
    "  setp.gt.u32   %p25, %r35, %r15;\n"
    "  mul.f32   %f270, %f260, %f262;\n"
    "  sub.f32   %f271, %f291, %f270;\n"
    "  selp.f32   %f291, %f271, %f291, %p25;\n"
    "  setp.gt.u32   %p26, %r35, %r80;\n"
    "  mul.f32   %f272, %f260, %f263;\n"
    "  sub.f32   %f273, %f292, %f272;\n"
    "  selp.f32   %f292, %f273, %f292, %p26;\n"
    "  or.b32    %r65, %r35, 2;\n"
    "  setp.gt.u32   %p27, %r65, %r15;\n"
    "  mul.f32   %f274, %f260, %f264;\n"
    "  sub.f32   %f275, %f293, %f274;\n"
    "  selp.f32   %f293, %f275, %f293, %p27;\n"
    "  mul.f32   %f276, %f260, %f265;\n"
    "  sub.f32   %f294, %f294, %f276;\n"
    "$L__BB15_30:\n"
    "  add.s32   %r80, %r80, 2;\n"
    "  add.s64   %rd76, %rd76, 8;\n"
    "  add.s32   %r79, %r79, 2;\n"
    "  setp.ne.s32   %p28, %r80, 128;\n"
    "  @%p28 bra   $L__BB15_14;\n"
    "  mov.u32   %r68, 1;\n"
    "  shfl.sync.bfly.b32 %r66, %r82, %r68, 0x1f, 0xffffffff;\n"
    "  and.b32    %r69, %r25, 1;\n"
    "  setp.eq.b32   %p29, %r69, 1;\n"
    "  mov.pred   %p30, 0;\n"
    "  xor.pred    %p31, %p29, %p30;\n"
    "  @%p31 bra   $L__BB15_33;\n"
    "  shl.b32   %r70, %r66, 16;\n"
    "  or.b32    %r71, %r70, %r82;\n"
    "  shr.u32   %r72, %r22, 3;\n"
    "  cvt.u64.u32   %rd62, %r72;\n"
    "  mul.lo.s64   %rd63, %rd2, %rd62;\n"
    "  shr.u32   %r73, %r2, 1;\n"
    "  shr.u32   %r74, %r23, 3;\n"
    "  add.s32   %r75, %r73, %r74;\n"
    "  cvt.u64.u32   %rd64, %r75;\n"
    "  add.s64   %rd65, %rd63, %rd64;\n"
    "  cvta.to.global.u64   %rd66, %rd9;\n"
    "  shl.b64   %rd67, %rd65, 2;\n"
    "  add.s64   %rd68, %rd66, %rd67;\n"
    "  st.global.u32   [%rd68], %r71;\n"
    "$L__BB15_33:\n"
    "  setp.ne.s32   %p32, %r2, 0;\n"
    "  @%p32 bra   $L__BB15_35;\n"
    "  shr.u32   %r76, %r22, 7;\n"
    "  cvt.u64.u32   %rd69, %r76;\n"
    "  mul.lo.s64   %rd70, %rd2, %rd69;\n"
    "  shr.u32   %r77, %r23, 7;\n"
    "  cvt.u64.u32   %rd71, %r77;\n"
    "  add.s64   %rd72, %rd70, %rd71;\n"
    "  cvta.to.global.u64   %rd73, %rd10;\n"
    "  shl.b64   %rd74, %rd72, 2;\n"
    "  add.s64   %rd75, %rd73, %rd74;\n"
    "  st.global.f32   [%rd75], %f283;\n"
    "$L__BB15_35:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_quant_w4_rtn_bf16(\n"
    "  .param .u64 qs_quant_w4_rtn_bf16_param_0,\n"
    "  .param .u64 qs_quant_w4_rtn_bf16_param_1,\n"
    "  .param .u64 qs_quant_w4_rtn_bf16_param_2,\n"
    "  .param .u32 qs_quant_w4_rtn_bf16_param_3,\n"
    "  .param .u32 qs_quant_w4_rtn_bf16_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .f32   %f<99>;\n"
    "  .reg .b32   %r<52>;\n"
    "  .reg .b64   %rd<42>;\n"
    "  ld.param.u64   %rd9, [qs_quant_w4_rtn_bf16_param_0];\n"
    "  ld.param.u64   %rd10, [qs_quant_w4_rtn_bf16_param_1];\n"
    "  ld.param.u64   %rd11, [qs_quant_w4_rtn_bf16_param_2];\n"
    "  ld.param.u32   %r10, [qs_quant_w4_rtn_bf16_param_3];\n"
    "  ld.param.u32   %r6, [qs_quant_w4_rtn_bf16_param_4];\n"
    "  mov.u32 %r7, %ctaid.x;\n"
    "  mul.wide.u32   %rd12, %r7, 256;\n"
    "  mov.u32 %r8, %tid.x;\n"
    "  cvt.u64.u32   %rd13, %r8;\n"
    "  add.s64   %rd14, %rd12, %rd13;\n"
    "  shr.u64   %rd1, %rd14, 5;\n"
    "  mov.u32 %r9, %tid.x;\n"
    "  and.b32    %r2, %r9, 31;\n"
    "  shr.u32   %r11, %r6, 7;\n"
    "  cvt.u64.u32   %rd2, %r11;\n"
    "  mul.wide.u32   %rd15, %r11, %r10;\n"
    "  setp.ge.u64   %p1, %rd1, %rd15;\n"
    "  @%p1 bra   $L__BB16_10;\n"
    "  and.b64    %rd16, %rd1, 576460748008456192;\n"
    "  setp.eq.s64   %p2, %rd16, 0;\n"
    "  @%p2 bra   $L__BB16_3;\n"
    "  div.u64   %rd41, %rd1, %rd2;\n"
    "  bra.uni   $L__BB16_4;\n"
    "$L__BB16_3:\n"
    "  cvt.u32.u64   %r12, %rd2;\n"
    "  cvt.u32.u64   %r13, %rd1;\n"
    "  div.u32   %r14, %r13, %r12;\n"
    "  cvt.u64.u32   %rd41, %r14;\n"
    "$L__BB16_4:\n"
    "  and.b64    %rd6, %rd41, 4294967295;\n"
    "  mul.lo.s64   %rd7, %rd6, %rd2;\n"
    "  sub.s64   %rd17, %rd1, %rd7;\n"
    "  cvt.u64.u32   %rd18, %r6;\n"
    "  mul.lo.s64   %rd19, %rd6, %rd18;\n"
    "  and.b64    %rd8, %rd17, 4294967295;\n"
    "  shl.b64   %rd20, %rd17, 7;\n"
    "  and.b64    %rd21, %rd20, 549755813760;\n"
    "  shl.b32   %r25, %r2, 2;\n"
    "  mov.u32   %r22, 2;\n"
    "  cvt.u64.u32   %rd22, %r25;\n"
    "  add.s64   %rd23, %rd19, %rd22;\n"
    "  add.s64   %rd24, %rd23, %rd21;\n"
    "  cvta.to.global.u64   %rd25, %rd9;\n"
    "  shl.b64   %rd26, %rd24, 1;\n"
    "  add.s64   %rd27, %rd25, %rd26;\n"
    "  ld.global.nc.v2.u32   {%r26, %r27}, [%rd27];\n"
    "  mov.u32   %r20, 8;\n"
    "  mov.u32   %r23, 1;\n"
    "  shl.b32   %r15, %r26, 16;\n"
    "  mov.u32   %r19, 16;\n"
    "  mov.b32 %f6, %r15;\n"
    "  and.b32    %r16, %r26, -65536;\n"
    "  mov.b32 %f7, %r16;\n"
    "  shl.b32   %r17, %r27, 16;\n"
    "  mov.b32 %f8, %r17;\n"
    "  and.b32    %r18, %r27, -65536;\n"
    "  mov.b32 %f9, %r18;\n"
    "  abs.f32 %f10, %f6;\n"
    "  abs.f32 %f12, %f7;\n"
    "  max.f32 %f14, %f10, %f12;\n"
    "  abs.f32 %f17, %f8;\n"
    "  abs.f32 %f19, %f9;\n"
    "  max.f32 %f21, %f17, %f19;\n"
    "  max.f32 %f24, %f14, %f21;\n"
    "  shfl.sync.bfly.b32 %f27, %f24, %r19, 0x1f, 0xffffffff;\n"
    "  max.f32 %f29, %f24, %f27;\n"
    "  shfl.sync.bfly.b32 %f32, %f29, %r20, 0x1f, 0xffffffff;\n"
    "  max.f32 %f34, %f29, %f32;\n"
    "  mov.u32   %r21, 4;\n"
    "  shfl.sync.bfly.b32 %f37, %f34, %r21, 0x1f, 0xffffffff;\n"
    "  max.f32 %f39, %f34, %f37;\n"
    "  shfl.sync.bfly.b32 %f42, %f39, %r22, 0x1f, 0xffffffff;\n"
    "  max.f32 %f44, %f39, %f42;\n"
    "  shfl.sync.bfly.b32 %f47, %f44, %r23, 0x1f, 0xffffffff;\n"
    "  max.f32 %f49, %f44, %f47;\n"
    "  mov.f32   %f54, 0f40E00000;\n"
    "  div.rn.f32 %f52, %f49, %f54;\n"
    "  setp.leu.f32   %p3, %f52, 0f00000000;\n"
    "  mov.u32   %r51, 34952;\n"
    "  @%p3 bra   $L__BB16_6;\n"
    "  div.rn.f32 %f55, %f6, %f52;\n"
    "  cvt.rni.f32.f32 %f58, %f55;\n"
    "  mov.f32   %f95, 0fC1000000;\n"
    "  max.f32 %f60, %f58, %f95;\n"
    "  min.f32 %f63, %f60, %f54;\n"
    "  cvt.rzi.s32.f32   %r30, %f63;\n"
    "  add.s32   %r31, %r30, 8;\n"
    "  div.rn.f32 %f66, %f7, %f52;\n"
    "  cvt.rni.f32.f32 %f69, %f66;\n"
    "  max.f32 %f71, %f69, %f95;\n"
    "  min.f32 %f74, %f71, %f54;\n"
    "  cvt.rzi.s32.f32   %r32, %f74;\n"
    "  div.rn.f32 %f77, %f8, %f52;\n"
    "  cvt.rni.f32.f32 %f80, %f77;\n"
    "  max.f32 %f82, %f80, %f95;\n"
    "  min.f32 %f85, %f82, %f54;\n"
    "  cvt.rzi.s32.f32   %r33, %f85;\n"
    "  div.rn.f32 %f88, %f9, %f52;\n"
    "  cvt.rni.f32.f32 %f91, %f88;\n"
    "  max.f32 %f93, %f91, %f95;\n"
    "  min.f32 %f96, %f93, %f54;\n"
    "  cvt.rzi.s32.f32   %r34, %f96;\n"
    "  shl.b32   %r35, %r32, 4;\n"
    "  add.s32   %r36, %r35, 128;\n"
    "  or.b32    %r37, %r36, %r31;\n"
    "  shl.b32   %r38, %r33, 8;\n"
    "  add.s32   %r39, %r38, 2048;\n"
    "  or.b32    %r40, %r37, %r39;\n"
    "  shl.b32   %r41, %r34, 12;\n"
    "  add.s32   %r42, %r41, 32768;\n"
    "  or.b32    %r51, %r40, %r42;\n"
    "$L__BB16_6:\n"
    "  shfl.sync.bfly.b32 %r43, %r51, %r23, 0x1f, 0xffffffff;\n"
    "  and.b32    %r46, %r9, 1;\n"
    "  setp.eq.b32   %p4, %r46, 1;\n"
    "  mov.pred   %p5, 0;\n"
    "  xor.pred    %p6, %p4, %p5;\n"
    "  @%p6 bra   $L__BB16_8;\n"
    "  shl.b32   %r47, %r43, 16;\n"
    "  or.b32    %r48, %r47, %r51;\n"
    "  shr.u32   %r49, %r6, 3;\n"
    "  cvt.u64.u32   %rd28, %r49;\n"
    "  mul.lo.s64   %rd29, %rd6, %rd28;\n"
    "  shr.u32   %r50, %r2, 1;\n"
    "  cvt.u64.u32   %rd30, %r50;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  shl.b64   %rd32, %rd8, 4;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  cvta.to.global.u64   %rd34, %rd10;\n"
    "  shl.b64   %rd35, %rd33, 2;\n"
    "  add.s64   %rd36, %rd34, %rd35;\n"
    "  st.global.u32   [%rd36], %r48;\n"
    "$L__BB16_8:\n"
    "  setp.ne.s32   %p7, %r2, 0;\n"
    "  @%p7 bra   $L__BB16_10;\n"
    "  add.s64   %rd37, %rd8, %rd7;\n"
    "  cvta.to.global.u64   %rd38, %rd11;\n"
    "  shl.b64   %rd39, %rd37, 2;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  st.global.f32   [%rd40], %f52;\n"
    "$L__BB16_10:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_awq_compute_scales(\n"
    "  .param .u64 qs_awq_compute_scales_param_0,\n"
    "  .param .u64 qs_awq_compute_scales_param_1,\n"
    "  .param .u64 qs_awq_compute_scales_param_2,\n"
    "  .param .u32 qs_awq_compute_scales_param_3,\n"
    "  .param .f32 qs_awq_compute_scales_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .f32   %f<158>;\n"
    "  .reg .b32   %r<28>;\n"
    "  .reg .b64   %rd<16>;\n"
    "  .shared .align 4 .b8 _ZZ21qs_awq_compute_scalesE6sm_min[32];\n"
    "  .shared .align 4 .b8 _ZZ21qs_awq_compute_scalesE6sm_max[32];\n"
    "  ld.param.u64   %rd3, [qs_awq_compute_scales_param_0];\n"
    "  ld.param.u64   %rd4, [qs_awq_compute_scales_param_1];\n"
    "  ld.param.u64   %rd5, [qs_awq_compute_scales_param_2];\n"
    "  ld.param.u32   %r6, [qs_awq_compute_scales_param_3];\n"
    "  ld.param.f32   %f16, [qs_awq_compute_scales_param_4];\n"
    "  mov.u32 %r27, %tid.x;\n"
    "  setp.ge.u32   %p1, %r27, %r6;\n"
    "  mov.f32   %f156, 0f00000000;\n"
    "  mov.f32   %f155, 0f7F7FFFFF;\n"
    "  @%p1 bra   $L__BB17_5;\n"
    "  mov.f32   %f155, 0f7F7FFFFF;\n"
    "  mov.f32   %f19, 0f00000000;\n"
    "  cvta.to.global.u64   %rd6, %rd3;\n"
    "  mov.u32   %r26, %r27;\n"
    "  mov.f32   %f156, %f19;\n"
    "$L__BB17_2:\n"
    "  mul.wide.u32   %rd7, %r26, 4;\n"
    "  add.s64   %rd8, %rd6, %rd7;\n"
    "  ld.global.nc.f32   %f22, [%rd8];\n"
    "  mov.f32   %f23, 0f3727C5AC;\n"
    "  max.f32 %f21, %f22, %f23;\n"
    "  setp.le.f32   %p2, %f21, 0f00000000;\n"
    "  mov.f32   %f154, %f19;\n"
    "  @%p2 bra   $L__BB17_4;\n"
    "  lg2.approx.f32 %f25, %f21;\n"
    "  mul.f32   %f28, %f25, %f16;\n"
    "  ex2.approx.f32 %f154, %f28;\n"
    "$L__BB17_4:\n"
    "  min.f32 %f155, %f155, %f154;\n"
    "  max.f32 %f156, %f156, %f154;\n"
    "  add.s32   %r26, %r26, 256;\n"
    "  setp.lt.u32   %p3, %r26, %r6;\n"
    "  @%p3 bra   $L__BB17_2;\n"
    "$L__BB17_5:\n"
    "  mov.u32   %r9, 16;\n"
    "  shfl.sync.bfly.b32 %f35, %f155, %r9, 0x1f, 0xffffffff;\n"
    "  min.f32 %f37, %f155, %f35;\n"
    "  shfl.sync.bfly.b32 %f40, %f156, %r9, 0x1f, 0xffffffff;\n"
    "  max.f32 %f42, %f156, %f40;\n"
    "  mov.u32   %r11, 8;\n"
    "  shfl.sync.bfly.b32 %f45, %f37, %r11, 0x1f, 0xffffffff;\n"
    "  min.f32 %f47, %f37, %f45;\n"
    "  shfl.sync.bfly.b32 %f50, %f42, %r11, 0x1f, 0xffffffff;\n"
    "  max.f32 %f52, %f42, %f50;\n"
    "  mov.u32   %r13, 4;\n"
    "  shfl.sync.bfly.b32 %f55, %f47, %r13, 0x1f, 0xffffffff;\n"
    "  min.f32 %f57, %f47, %f55;\n"
    "  shfl.sync.bfly.b32 %f60, %f52, %r13, 0x1f, 0xffffffff;\n"
    "  max.f32 %f62, %f52, %f60;\n"
    "  mov.u32   %r15, 2;\n"
    "  shfl.sync.bfly.b32 %f65, %f57, %r15, 0x1f, 0xffffffff;\n"
    "  min.f32 %f67, %f57, %f65;\n"
    "  shfl.sync.bfly.b32 %f70, %f62, %r15, 0x1f, 0xffffffff;\n"
    "  max.f32 %f72, %f62, %f70;\n"
    "  mov.u32   %r17, 1;\n"
    "  shfl.sync.bfly.b32 %f75, %f67, %r17, 0x1f, 0xffffffff;\n"
    "  min.f32 %f77, %f67, %f75;\n"
    "  shfl.sync.bfly.b32 %f80, %f72, %r17, 0x1f, 0xffffffff;\n"
    "  max.f32 %f82, %f72, %f80;\n"
    "  and.b32    %r18, %r27, 31;\n"
    "  setp.ne.s32   %p4, %r18, 0;\n"
    "  @%p4 bra   $L__BB17_7;\n"
    "  shr.u32   %r19, %r27, 3;\n"
    "  and.b32    %r20, %r19, 536870908;\n"
    "  mov.u32   %r21, _ZZ21qs_awq_compute_scalesE6sm_min;\n"
    "  add.s32   %r22, %r21, %r20;\n"
    "  st.shared.f32   [%r22], %f77;\n"
    "  mov.u32   %r23, _ZZ21qs_awq_compute_scalesE6sm_max;\n"
    "  add.s32   %r24, %r23, %r20;\n"
    "  st.shared.f32   [%r24], %f82;\n"
    "$L__BB17_7:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f86, [_ZZ21qs_awq_compute_scalesE6sm_min];\n"
    "  ld.shared.f32   %f87, [_ZZ21qs_awq_compute_scalesE6sm_min+4];\n"
    "  min.f32 %f85, %f86, %f87;\n"
    "  ld.shared.f32   %f89, [_ZZ21qs_awq_compute_scalesE6sm_min+8];\n"
    "  ld.shared.f32   %f90, [_ZZ21qs_awq_compute_scalesE6sm_min+12];\n"
    "  min.f32 %f88, %f89, %f90;\n"
    "  min.f32 %f91, %f85, %f88;\n"
    "  ld.shared.f32   %f95, [_ZZ21qs_awq_compute_scalesE6sm_min+16];\n"
    "  ld.shared.f32   %f96, [_ZZ21qs_awq_compute_scalesE6sm_min+20];\n"
    "  min.f32 %f94, %f95, %f96;\n"
    "  ld.shared.f32   %f98, [_ZZ21qs_awq_compute_scalesE6sm_min+24];\n"
    "  ld.shared.f32   %f99, [_ZZ21qs_awq_compute_scalesE6sm_min+28];\n"
    "  min.f32 %f97, %f98, %f99;\n"
    "  min.f32 %f100, %f94, %f97;\n"
    "  min.f32 %f103, %f91, %f100;\n"
    "  ld.shared.f32   %f107, [_ZZ21qs_awq_compute_scalesE6sm_max];\n"
    "  ld.shared.f32   %f108, [_ZZ21qs_awq_compute_scalesE6sm_max+4];\n"
    "  max.f32 %f106, %f107, %f108;\n"
    "  ld.shared.f32   %f110, [_ZZ21qs_awq_compute_scalesE6sm_max+8];\n"
    "  ld.shared.f32   %f111, [_ZZ21qs_awq_compute_scalesE6sm_max+12];\n"
    "  max.f32 %f109, %f110, %f111;\n"
    "  max.f32 %f112, %f106, %f109;\n"
    "  ld.shared.f32   %f116, [_ZZ21qs_awq_compute_scalesE6sm_max+16];\n"
    "  ld.shared.f32   %f117, [_ZZ21qs_awq_compute_scalesE6sm_max+20];\n"
    "  max.f32 %f115, %f116, %f117;\n"
    "  ld.shared.f32   %f119, [_ZZ21qs_awq_compute_scalesE6sm_max+24];\n"
    "  ld.shared.f32   %f120, [_ZZ21qs_awq_compute_scalesE6sm_max+28];\n"
    "  max.f32 %f118, %f119, %f120;\n"
    "  max.f32 %f121, %f115, %f118;\n"
    "  max.f32 %f124, %f112, %f121;\n"
    "  mul.f32   %f128, %f103, %f124;\n"
    "  mov.f32   %f129, 0f2B8CBCCC;\n"
    "  max.f32 %f127, %f128, %f129;\n"
    "  sqrt.rn.f32 %f130, %f127;\n"
    "  @%p1 bra   $L__BB17_12;\n"
    "  cvta.to.global.u64   %rd1, %rd5;\n"
    "  cvta.to.global.u64   %rd9, %rd3;\n"
    "  cvta.to.global.u64   %rd12, %rd4;\n"
    "$L__BB17_9:\n"
    "  cvt.u64.u32   %rd2, %r27;\n"
    "  mul.wide.u32   %rd10, %r27, 4;\n"
    "  add.s64   %rd11, %rd9, %rd10;\n"
    "  ld.global.nc.f32   %f133, [%rd11];\n"
    "  mov.f32   %f134, 0f3727C5AC;\n"
    "  max.f32 %f132, %f133, %f134;\n"
    "  setp.le.f32   %p6, %f132, 0f00000000;\n"
    "  mov.f32   %f157, 0f00000000;\n"
    "  @%p6 bra   $L__BB17_11;\n"
    "  lg2.approx.f32 %f136, %f132;\n"
    "  mul.f32   %f139, %f136, %f16;\n"
    "  ex2.approx.f32 %f157, %f139;\n"
    "$L__BB17_11:\n"
    "  div.rn.f32 %f140, %f157, %f130;\n"
    "  mov.f32   %f145, 0f3D4CCCCD;\n"
    "  max.f32 %f143, %f140, %f145;\n"
    "  mov.f32   %f148, 0f41A00000;\n"
    "  min.f32 %f146, %f143, %f148;\n"
    "  shl.b64   %rd13, %rd2, 2;\n"
    "  add.s64   %rd14, %rd12, %rd13;\n"
    "  st.global.f32   [%rd14], %f146;\n"
    "  mov.f32   %f150, 0f3F800000;\n"
    "  div.rn.f32 %f149, %f150, %f146;\n"
    "  add.s64   %rd15, %rd1, %rd13;\n"
    "  st.global.f32   [%rd15], %f149;\n"
    "  cvt.u32.u64   %r25, %rd2;\n"
    "  add.s32   %r27, %r25, 256;\n"
    "  setp.lt.u32   %p7, %r27, %r6;\n"
    "  @%p7 bra   $L__BB17_9;\n"
    "$L__BB17_12:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_awq_apply_weight_bf16(\n"
    "  .param .u64 qs_awq_apply_weight_bf16_param_0,\n"
    "  .param .u64 qs_awq_apply_weight_bf16_param_1,\n"
    "  .param .u64 qs_awq_apply_weight_bf16_param_2,\n"
    "  .param .u32 qs_awq_apply_weight_bf16_param_3,\n"
    "  .param .u32 qs_awq_apply_weight_bf16_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<3>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<10>;\n"
    "  .reg .b64   %rd<22>;\n"
    "  ld.param.u64   %rd6, [qs_awq_apply_weight_bf16_param_0];\n"
    "  ld.param.u64   %rd7, [qs_awq_apply_weight_bf16_param_1];\n"
    "  ld.param.u64   %rd8, [qs_awq_apply_weight_bf16_param_2];\n"
    "  ld.param.u32   %r3, [qs_awq_apply_weight_bf16_param_3];\n"
    "  ld.param.u32   %r4, [qs_awq_apply_weight_bf16_param_4];\n"
    "  mov.u32 %r1, %ctaid.x;\n"
    "  mul.wide.u32   %rd9, %r1, 256;\n"
    "  mov.u32 %r2, %tid.x;\n"
    "  cvt.u64.u32   %rd10, %r2;\n"
    "  add.s64   %rd1, %rd9, %rd10;\n"
    "  cvt.u64.u32   %rd2, %r4;\n"
    "  mul.wide.u32   %rd11, %r4, %r3;\n"
    "  setp.ge.u64   %p1, %rd1, %rd11;\n"
    "  @%p1 bra   $L__BB18_5;\n"
    "  and.b64    %rd12, %rd1, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd12, 0;\n"
    "  @%p2 bra   $L__BB18_3;\n"
    "  rem.u64   %rd21, %rd1, %rd2;\n"
    "  bra.uni   $L__BB18_4;\n"
    "$L__BB18_3:\n"
    "  cvt.u32.u64   %r5, %rd2;\n"
    "  cvt.u32.u64   %r6, %rd1;\n"
    "  rem.u32   %r7, %r6, %r5;\n"
    "  cvt.u64.u32   %rd21, %r7;\n"
    "$L__BB18_4:\n"
    "  cvta.to.global.u64   %rd13, %rd6;\n"
    "  shl.b64   %rd14, %rd1, 1;\n"
    "  add.s64   %rd15, %rd13, %rd14;\n"
    "  ld.global.nc.u16   %rs2, [%rd15];\n"
    "  cvt.u32.u16   %r9, %rs2;\n"
    "  shl.b32   %r8, %r9, 16;\n"
    "  mov.b32 %f1, %r8;\n"
    "  cvta.to.global.u64   %rd16, %rd7;\n"
    "  shl.b64   %rd17, %rd21, 2;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  ld.global.nc.f32   %f3, [%rd18];\n"
    "  mul.f32   %f2, %f1, %f3;\n"
    "  cvt.rn.bf16.f32 %rs1, %f2;\n"
    "  cvta.to.global.u64   %rd19, %rd8;\n"
    "  add.s64   %rd20, %rd19, %rd14;\n"
    "  st.global.u16   [%rd20], %rs1;\n"
    "$L__BB18_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_awq_fold_norm_bf16(\n"
    "  .param .u64 qs_awq_fold_norm_bf16_param_0,\n"
    "  .param .u64 qs_awq_fold_norm_bf16_param_1,\n"
    "  .param .u64 qs_awq_fold_norm_bf16_param_2,\n"
    "  .param .u32 qs_awq_fold_norm_bf16_param_3\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .b16   %rs<3>;\n"
    "  .reg .f32   %f<4>;\n"
    "  .reg .b32   %r<8>;\n"
    "  .reg .b64   %rd<12>;\n"
    "  ld.param.u64   %rd1, [qs_awq_fold_norm_bf16_param_0];\n"
    "  ld.param.u64   %rd2, [qs_awq_fold_norm_bf16_param_1];\n"
    "  ld.param.u64   %rd3, [qs_awq_fold_norm_bf16_param_2];\n"
    "  ld.param.u32   %r4, [qs_awq_fold_norm_bf16_param_3];\n"
    "  mov.u32 %r2, %ctaid.x;\n"
    "  shl.b32   %r5, %r2, 8;\n"
    "  mov.u32 %r3, %tid.x;\n"
    "  add.s32   %r1, %r5, %r3;\n"
    "  setp.ge.u32   %p1, %r1, %r4;\n"
    "  @%p1 bra   $L__BB19_2;\n"
    "  cvta.to.global.u64   %rd4, %rd1;\n"
    "  mul.wide.u32   %rd5, %r1, 2;\n"
    "  add.s64   %rd6, %rd4, %rd5;\n"
    "  ld.global.nc.u16   %rs2, [%rd6];\n"
    "  cvt.u32.u16   %r7, %rs2;\n"
    "  shl.b32   %r6, %r7, 16;\n"
    "  mov.b32 %f1, %r6;\n"
    "  cvta.to.global.u64   %rd7, %rd2;\n"
    "  mul.wide.u32   %rd8, %r1, 4;\n"
    "  add.s64   %rd9, %rd7, %rd8;\n"
    "  ld.global.nc.f32   %f3, [%rd9];\n"
    "  mul.f32   %f2, %f1, %f3;\n"
    "  cvt.rn.bf16.f32 %rs1, %f2;\n"
    "  cvta.to.global.u64   %rd10, %rd3;\n"
    "  add.s64   %rd11, %rd10, %rd5;\n"
    "  st.global.u16   [%rd11], %rs1;\n"
    "$L__BB19_2:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_quant_mxfp4_bf16(\n"
    "  .param .u64 qs_quant_mxfp4_bf16_param_0,\n"
    "  .param .u64 qs_quant_mxfp4_bf16_param_1,\n"
    "  .param .u64 qs_quant_mxfp4_bf16_param_2,\n"
    "  .param .u32 qs_quant_mxfp4_bf16_param_3,\n"
    "  .param .u32 qs_quant_mxfp4_bf16_param_4\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<21>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<44>;\n"
    "  .reg .b32   %r<58>;\n"
    "  .reg .b64   %rd<22>;\n"
    "  ld.param.u64   %rd3, [qs_quant_mxfp4_bf16_param_0];\n"
    "  ld.param.u64   %rd4, [qs_quant_mxfp4_bf16_param_1];\n"
    "  ld.param.u64   %rd5, [qs_quant_mxfp4_bf16_param_2];\n"
    "  ld.param.u32   %r15, [qs_quant_mxfp4_bf16_param_3];\n"
    "  ld.param.u32   %r16, [qs_quant_mxfp4_bf16_param_4];\n"
    "  mov.u32 %r12, %ctaid.x;\n"
    "  mul.wide.u32   %rd6, %r12, 256;\n"
    "  mov.u32 %r13, %tid.x;\n"
    "  cvt.u64.u32   %rd7, %r13;\n"
    "  add.s64   %rd1, %rd6, %rd7;\n"
    "  shr.u64   %rd2, %rd1, 5;\n"
    "  mov.u32 %r14, %tid.x;\n"
    "  and.b32    %r2, %r14, 31;\n"
    "  shr.u32   %r17, %r16, 5;\n"
    "  mul.wide.u32   %rd8, %r17, %r15;\n"
    "  setp.ge.u64   %p1, %rd2, %rd8;\n"
    "  @%p1 bra   $L__BB20_15;\n"
    "  cvta.to.global.u64   %rd9, %rd3;\n"
    "  cvt.u64.u32   %rd10, %r2;\n"
    "  and.b64    %rd11, %rd1, 2199023255520;\n"
    "  or.b64    %rd12, %rd11, %rd10;\n"
    "  shl.b64   %rd13, %rd12, 1;\n"
    "  add.s64   %rd14, %rd9, %rd13;\n"
    "  ld.global.nc.u16   %rs1, [%rd14];\n"
    "  mov.u32   %r22, 2;\n"
    "  cvt.u32.u16   %r25, %rs1;\n"
    "  shl.b32   %r18, %r25, 16;\n"
    "  mov.u32   %r19, 16;\n"
    "  mov.b32 %f5, %r18;\n"
    "  abs.f32 %f6, %f5;\n"
    "  shfl.sync.bfly.b32 %f8, %f6, %r19, 0x1f, 0xffffffff;\n"
    "  max.f32 %f10, %f6, %f8;\n"
    "  mov.u32   %r20, 8;\n"
    "  shfl.sync.bfly.b32 %f13, %f10, %r20, 0x1f, 0xffffffff;\n"
    "  max.f32 %f15, %f10, %f13;\n"
    "  mov.u32   %r21, 4;\n"
    "  shfl.sync.bfly.b32 %f18, %f15, %r21, 0x1f, 0xffffffff;\n"
    "  max.f32 %f20, %f15, %f18;\n"
    "  shfl.sync.bfly.b32 %f23, %f20, %r22, 0x1f, 0xffffffff;\n"
    "  max.f32 %f25, %f20, %f23;\n"
    "  mov.u32   %r23, 1;\n"
    "  shfl.sync.bfly.b32 %f28, %f25, %r23, 0x1f, 0xffffffff;\n"
    "  max.f32 %f30, %f25, %f28;\n"
    "  setp.leu.f32   %p2, %f30, 0f00000000;\n"
    "  mov.u32   %r57, 0;\n"
    "  mov.u32   %r55, %r57;\n"
    "  @%p2 bra   $L__BB20_4;\n"
    "  mov.f32   %f35, 0f40C00000;\n"
    "  div.rn.f32 %f33, %f30, %f35;\n"
    "  mov.b32 %r26, %f33;\n"
    "  shr.u32   %r28, %r26, 23;\n"
    "  and.b32    %r29, %r28, 255;\n"
    "  setp.eq.s32   %p3, %r29, 0;\n"
    "  @%p3 bra   $L__BB20_4;\n"
    "  and.b32    %r30, %r26, 8388607;\n"
    "  setp.ne.s32   %p4, %r30, 0;\n"
    "  selp.u32   %r31, 1, 0, %p4;\n"
    "  add.s32   %r34, %r29, %r31;\n"
    "  min.u32   %r55, %r34, 254;\n"
    "$L__BB20_4:\n"
    "  shl.b32   %r37, %r55, 23;\n"
    "  setp.eq.s32   %p5, %r55, 255;\n"
    "  selp.b32   %r38, 2143289344, %r37, %p5;\n"
    "  setp.eq.s32   %p6, %r55, 0;\n"
    "  selp.b32   %r35, 4194304, %r38, %p6;\n"
    "  mov.b32 %f37, %r35;\n"
    "  setp.leu.f32   %p7, %f37, 0f00000000;\n"
    "  or.pred    %p9, %p2, %p7;\n"
    "  @%p9 bra   $L__BB20_11;\n"
    "  div.rn.f32 %f38, %f5, %f37;\n"
    "  mov.b32 %r39, %f38;\n"
    "  abs.f32 %f42, %f38;\n"
    "  setp.le.f32   %p10, %f42, 0f3E800000;\n"
    "  mov.u32   %r56, 0;\n"
    "  @%p10 bra   $L__BB20_10;\n"
    "  setp.lt.f32   %p11, %f42, 0f3F400000;\n"
    "  mov.u32   %r56, 1;\n"
    "  @%p11 bra   $L__BB20_10;\n"
    "  setp.le.f32   %p12, %f42, 0f3FA00000;\n"
    "  mov.u32   %r56, 2;\n"
    "  @%p12 bra   $L__BB20_10;\n"
    "  setp.lt.f32   %p13, %f42, 0f3FE00000;\n"
    "  mov.u32   %r56, 3;\n"
    "  @%p13 bra   $L__BB20_10;\n"
    "  setp.le.f32   %p14, %f42, 0f40200000;\n"
    "  setp.le.f32   %p15, %f42, 0f40A00000;\n"
    "  selp.b32   %r44, 6, 7, %p15;\n"
    "  setp.lt.f32   %p16, %f42, 0f40600000;\n"
    "  selp.b32   %r45, 5, %r44, %p16;\n"
    "  selp.b32   %r56, 4, %r45, %p14;\n"
    "$L__BB20_10:\n"
    "  shr.u32   %r46, %r39, 28;\n"
    "  and.b32    %r47, %r46, 8;\n"
    "  or.b32    %r57, %r56, %r47;\n"
    "$L__BB20_11:\n"
    "  mov.u32   %r50, 1;\n"
    "  shfl.sync.bfly.b32 %r48, %r57, %r50, 0x1f, 0xffffffff;\n"
    "  and.b32    %r51, %r14, 1;\n"
    "  setp.eq.b32   %p17, %r51, 1;\n"
    "  mov.pred   %p18, 0;\n"
    "  xor.pred    %p19, %p17, %p18;\n"
    "  @%p19 bra   $L__BB20_13;\n"
    "  shl.b32   %r52, %r48, 4;\n"
    "  or.b32    %r53, %r52, %r57;\n"
    "  shr.u32   %r54, %r2, 1;\n"
    "  cvt.u64.u32   %rd15, %r54;\n"
    "  shl.b64   %rd16, %rd2, 4;\n"
    "  or.b64    %rd17, %rd16, %rd15;\n"
    "  cvta.to.global.u64   %rd18, %rd4;\n"
    "  add.s64   %rd19, %rd18, %rd17;\n"
    "  st.global.u8   [%rd19], %r53;\n"
    "$L__BB20_13:\n"
    "  setp.ne.s32   %p20, %r2, 0;\n"
    "  @%p20 bra   $L__BB20_15;\n"
    "  cvta.to.global.u64   %rd20, %rd5;\n"
    "  add.s64   %rd21, %rd20, %rd2;\n"
    "  st.global.u8   [%rd21], %r55;\n"
    "$L__BB20_15:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_tensor_amax_bf16(\n"
    "  .param .u64 qs_tensor_amax_bf16_param_0,\n"
    "  .param .u64 qs_tensor_amax_bf16_param_1,\n"
    "  .param .u64 qs_tensor_amax_bf16_param_2\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<7>;\n"
    "  .reg .b16   %rs<2>;\n"
    "  .reg .f32   %f<38>;\n"
    "  .reg .b32   %r<19>;\n"
    "  .reg .b64   %rd<15>;\n"
    "  ld.param.u64   %rd6, [qs_tensor_amax_bf16_param_0];\n"
    "  ld.param.u64   %rd7, [qs_tensor_amax_bf16_param_1];\n"
    "  ld.param.u64   %rd8, [qs_tensor_amax_bf16_param_2];\n"
    "  mov.u32 %r4, %tid.x;\n"
    "  mov.u32 %r5, %nctaid.x;\n"
    "  mov.u32 %r6, %ntid.x;\n"
    "  mov.u32 %r7, %ctaid.x;\n"
    "  mov.u32 %r8, %ntid.x;\n"
    "  mul.wide.u32   %rd9, %r8, %r7;\n"
    "  cvt.u64.u32   %rd10, %r4;\n"
    "  add.s64   %rd14, %rd9, %rd10;\n"
    "  setp.ge.u64   %p1, %rd14, %rd8;\n"
    "  mov.f32   %f37, 0f00000000;\n"
    "  @%p1 bra   $L__BB21_3;\n"
    "  mul.wide.u32   %rd2, %r6, %r5;\n"
    "  cvta.to.global.u64   %rd3, %rd6;\n"
    "  mov.f32   %f37, 0f00000000;\n"
    "$L__BB21_2:\n"
    "  shl.b64   %rd11, %rd14, 1;\n"
    "  add.s64   %rd12, %rd3, %rd11;\n"
    "  ld.global.nc.u16   %rs1, [%rd12];\n"
    "  cvt.u32.u16   %r10, %rs1;\n"
    "  shl.b32   %r9, %r10, 16;\n"
    "  mov.b32 %f7, %r9;\n"
    "  abs.f32 %f8, %f7;\n"
    "  setp.gt.f32   %p2, %f8, %f37;\n"
    "  selp.f32   %f37, %f8, %f37, %p2;\n"
    "  add.s64   %rd14, %rd14, %rd2;\n"
    "  setp.lt.u64   %p3, %rd14, %rd8;\n"
    "  @%p3 bra   $L__BB21_2;\n"
    "$L__BB21_3:\n"
    "  mov.u32   %r11, 16;\n"
    "  shfl.sync.bfly.b32 %f10, %f37, %r11, 0x1f, 0xffffffff;\n"
    "  max.f32 %f12, %f37, %f10;\n"
    "  mov.u32   %r12, 8;\n"
    "  shfl.sync.bfly.b32 %f15, %f12, %r12, 0x1f, 0xffffffff;\n"
    "  max.f32 %f17, %f12, %f15;\n"
    "  mov.u32   %r13, 4;\n"
    "  shfl.sync.bfly.b32 %f20, %f17, %r13, 0x1f, 0xffffffff;\n"
    "  max.f32 %f22, %f17, %f20;\n"
    "  mov.u32   %r14, 2;\n"
    "  shfl.sync.bfly.b32 %f25, %f22, %r14, 0x1f, 0xffffffff;\n"
    "  max.f32 %f27, %f22, %f25;\n"
    "  mov.u32   %r15, 1;\n"
    "  shfl.sync.bfly.b32 %f30, %f27, %r15, 0x1f, 0xffffffff;\n"
    "  max.f32 %f32, %f27, %f30;\n"
    "  and.b32    %r16, %r4, 31;\n"
    "  setp.ne.s32   %p4, %r16, 0;\n"
    "  setp.leu.f32   %p5, %f32, 0f00000000;\n"
    "  or.pred    %p6, %p4, %p5;\n"
    "  @%p6 bra   $L__BB21_5;\n"
    "  mov.b32 %r17, %f32;\n"
    "  red.global.max.u32 [%rd7], %r17;\n"
    "$L__BB21_5:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_nvfp4_set_s2(\n"
    "  .param .u64 qs_nvfp4_set_s2_param_0,\n"
    "  .param .u64 qs_nvfp4_set_s2_param_1\n"
    ")\n"
    ".maxntid 1, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<2>;\n"
    "  .reg .f32   %f<10>;\n"
    "  .reg .b32   %r<2>;\n"
    "  .reg .b64   %rd<5>;\n"
    "  ld.param.u64   %rd2, [qs_nvfp4_set_s2_param_0];\n"
    "  ld.param.u64   %rd1, [qs_nvfp4_set_s2_param_1];\n"
    "  cvta.to.global.u64   %rd3, %rd2;\n"
    "  ld.global.nc.u32   %r1, [%rd3];\n"
    "  mov.b32 %f4, %r1;\n"
    "  setp.leu.f32   %p1, %f4, 0f00000000;\n"
    "  mov.f32   %f9, 0f3F800000;\n"
    "  @%p1 bra   $L__BB22_2;\n"
    "  mov.f32   %f8, 0f45280000;\n"
    "  div.rn.f32 %f9, %f4, %f8;\n"
    "$L__BB22_2:\n"
    "  cvta.to.global.u64   %rd4, %rd1;\n"
    "  st.global.f32   [%rd4], %f9;\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_quant_nvfp4_bf16(\n"
    "  .param .u64 qs_quant_nvfp4_bf16_param_0,\n"
    "  .param .u64 qs_quant_nvfp4_bf16_param_1,\n"
    "  .param .u64 qs_quant_nvfp4_bf16_param_2,\n"
    "  .param .u64 qs_quant_nvfp4_bf16_param_3,\n"
    "  .param .u32 qs_quant_nvfp4_bf16_param_4,\n"
    "  .param .u32 qs_quant_nvfp4_bf16_param_5\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<34>;\n"
    "  .reg .b16   %rs<6>;\n"
    "  .reg .f32   %f<54>;\n"
    "  .reg .b32   %r<83>;\n"
    "  .reg .b64   %rd<24>;\n"
    "  ld.param.u64   %rd3, [qs_quant_nvfp4_bf16_param_0];\n"
    "  ld.param.u64   %rd4, [qs_quant_nvfp4_bf16_param_1];\n"
    "  ld.param.u64   %rd5, [qs_quant_nvfp4_bf16_param_2];\n"
    "  ld.param.u64   %rd6, [qs_quant_nvfp4_bf16_param_3];\n"
    "  ld.param.u32   %r34, [qs_quant_nvfp4_bf16_param_4];\n"
    "  ld.param.u32   %r35, [qs_quant_nvfp4_bf16_param_5];\n"
    "  mov.u32 %r31, %ctaid.x;\n"
    "  mul.wide.u32   %rd7, %r31, 256;\n"
    "  mov.u32 %r32, %tid.x;\n"
    "  cvt.u64.u32   %rd8, %r32;\n"
    "  add.s64   %rd1, %rd7, %rd8;\n"
    "  shr.u64   %rd2, %rd1, 4;\n"
    "  mov.u32 %r33, %tid.x;\n"
    "  and.b32    %r2, %r33, 15;\n"
    "  shr.u32   %r36, %r35, 4;\n"
    "  mul.wide.u32   %rd9, %r36, %r34;\n"
    "  setp.ge.u64   %p1, %rd2, %rd9;\n"
    "  @%p1 bra   $L__BB23_34;\n"
    "  cvta.to.global.u64   %rd10, %rd3;\n"
    "  cvt.u64.u32   %rd11, %r2;\n"
    "  and.b64    %rd12, %rd1, 2199023255536;\n"
    "  or.b64    %rd13, %rd12, %rd11;\n"
    "  shl.b64   %rd14, %rd13, 1;\n"
    "  add.s64   %rd15, %rd10, %rd14;\n"
    "  ld.global.nc.u16   %rs4, [%rd15];\n"
    "  mov.u32   %r40, 2;\n"
    "  cvt.u32.u16   %r42, %rs4;\n"
    "  shl.b32   %r37, %r42, 16;\n"
    "  mov.b32 %f12, %r37;\n"
    "  abs.f32 %f13, %f12;\n"
    "  mov.u32   %r38, 8;\n"
    "  shfl.sync.bfly.b32 %f15, %f13, %r38, 0x1f, 0xffffffff;\n"
    "  max.f32 %f17, %f13, %f15;\n"
    "  mov.u32   %r39, 4;\n"
    "  shfl.sync.bfly.b32 %f20, %f17, %r39, 0x1f, 0xffffffff;\n"
    "  max.f32 %f22, %f17, %f20;\n"
    "  shfl.sync.bfly.b32 %f25, %f22, %r40, 0x1f, 0xffffffff;\n"
    "  max.f32 %f27, %f22, %f25;\n"
    "  mov.u32   %r41, 1;\n"
    "  shfl.sync.bfly.b32 %f30, %f27, %r41, 0x1f, 0xffffffff;\n"
    "  max.f32 %f32, %f27, %f30;\n"
    "  setp.leu.f32   %p2, %f32, 0f00000000;\n"
    "  cvta.to.global.u64   %rd16, %rd6;\n"
    "  ld.global.nc.f32   %f3, [%rd16];\n"
    "  setp.leu.f32   %p3, %f3, 0f00000000;\n"
    "  mov.u16   %rs5, 0;\n"
    "  or.pred    %p4, %p2, %p3;\n"
    "  @%p4 bra   $L__BB23_16;\n"
    "  mul.f32   %f37, %f3, 0f40C00000;\n"
    "  div.rn.f32 %f35, %f32, %f37;\n"
    "  mov.b32 %r43, %f35;\n"
    "  shr.u32   %r4, %r43, 24;\n"
    "  and.b32    %r5, %r4, 128;\n"
    "  and.b32    %r6, %r43, 2147483647;\n"
    "  setp.gt.u32   %p5, %r6, 2139095040;\n"
    "  @%p5 bra   $L__BB23_14;\n"
    "  bra.uni   $L__BB23_3;\n"
    "$L__BB23_14:\n"
    "  or.b32    %r80, %r4, 127;\n"
    "  bra.uni   $L__BB23_15;\n"
    "$L__BB23_3:\n"
    "  mov.b32 %f39, %r6;\n"
    "  setp.ltu.f32   %p6, %f39, 0f43E00000;\n"
    "  @%p6 bra   $L__BB23_5;\n"
    "  bra.uni   $L__BB23_4;\n"
    "$L__BB23_5:\n"
    "  setp.lt.f32   %p7, %f39, 0f3C800000;\n"
    "  @%p7 bra   $L__BB23_11;\n"
    "  bra.uni   $L__BB23_6;\n"
    "$L__BB23_11:\n"
    "  mul.f32   %f40, %f39, 0f44000000;\n"
    "  cvt.rni.u32.f32 %r53, %f40;\n"
    "  setp.gt.u32   %p17, %r53, 7;\n"
    "  @%p17 bra   $L__BB23_13;\n"
    "  bra.uni   $L__BB23_12;\n"
    "$L__BB23_13:\n"
    "  or.b32    %r80, %r5, 8;\n"
    "  bra.uni   $L__BB23_15;\n"
    "$L__BB23_4:\n"
    "  or.b32    %r80, %r5, 126;\n"
    "  bra.uni   $L__BB23_15;\n"
    "$L__BB23_6:\n"
    "  shr.u32   %r45, %r43, 23;\n"
    "  and.b32    %r8, %r45, 255;\n"
    "  add.s32   %r78, %r8, -120;\n"
    "  shr.u32   %r46, %r43, 20;\n"
    "  and.b32    %r79, %r46, 7;\n"
    "  and.b32    %r47, %r43, 1048575;\n"
    "  setp.lt.u32   %p8, %r47, 524289;\n"
    "  and.b32    %r48, %r43, 2097151;\n"
    "  setp.ne.s32   %p9, %r48, 1572864;\n"
    "  and.pred    %p10, %p8, %p9;\n"
    "  @%p10 bra   $L__BB23_8;\n"
    "  add.s32   %r49, %r79, 1;\n"
    "  setp.eq.s32   %p11, %r49, 8;\n"
    "  add.s32   %r50, %r8, -119;\n"
    "  selp.b32   %r78, %r50, %r78, %p11;\n"
    "  selp.b32   %r79, 0, %r49, %p11;\n"
    "$L__BB23_8:\n"
    "  setp.gt.u32   %p12, %r79, 6;\n"
    "  setp.eq.s32   %p13, %r78, 15;\n"
    "  and.pred    %p14, %p13, %p12;\n"
    "  setp.gt.u32   %p15, %r78, 15;\n"
    "  or.pred    %p16, %p15, %p14;\n"
    "  @%p16 bra   $L__BB23_10;\n"
    "  bra.uni   $L__BB23_9;\n"
    "$L__BB23_10:\n"
    "  or.b32    %r80, %r5, 126;\n"
    "  bra.uni   $L__BB23_15;\n"
    "$L__BB23_12:\n"
    "  or.b32    %r80, %r53, %r5;\n"
    "  bra.uni   $L__BB23_15;\n"
    "$L__BB23_9:\n"
    "  shl.b32   %r51, %r78, 3;\n"
    "  or.b32    %r52, %r51, %r5;\n"
    "  or.b32    %r80, %r52, %r79;\n"
    "$L__BB23_15:\n"
    "  cvt.u16.u32   %rs5, %r80;\n"
    "$L__BB23_16:\n"
    "  cvt.u32.u16   %r54, %rs5;\n"
    "  and.b32    %r22, %r54, 128;\n"
    "  shl.b32   %r55, %r54, 24;\n"
    "  and.b32    %r23, %r55, -2147483648;\n"
    "  and.b32    %r24, %r54, 127;\n"
    "  setp.eq.s32   %p18, %r24, 0;\n"
    "  @%p18 bra   $L__BB23_22;\n"
    "  setp.eq.s32   %p19, %r24, 127;\n"
    "  @%p19 bra   $L__BB23_21;\n"
    "  bra.uni   $L__BB23_18;\n"
    "$L__BB23_21:\n"
    "  or.b32    %r59, %r23, 2143289344;\n"
    "  mov.b32 %f53, %r59;\n"
    "  bra.uni   $L__BB23_23;\n"
    "$L__BB23_22:\n"
    "  mov.b32 %f53, %r23;\n"
    "  bra.uni   $L__BB23_23;\n"
    "$L__BB23_18:\n"
    "  setp.lt.u32   %p20, %r24, 8;\n"
    "  @%p20 bra   $L__BB23_20;\n"
    "  bra.uni   $L__BB23_19;\n"
    "$L__BB23_20:\n"
    "  cvt.rn.f32.u32   %f42, %r24;\n"
    "  mul.f32   %f43, %f42, 0f3B000000;\n"
    "  mul.f32   %f44, %f42, 0fBB000000;\n"
    "  setp.eq.s32   %p21, %r22, 0;\n"
    "  selp.f32   %f53, %f43, %f44, %p21;\n"
    "  bra.uni   $L__BB23_23;\n"
    "$L__BB23_19:\n"
    "  shl.b32   %r57, %r24, 20;\n"
    "  add.s32   %r58, %r57, 1006632960;\n"
    "  or.b32    %r56, %r58, %r23;\n"
    "  mov.b32 %f53, %r56;\n"
    "$L__BB23_23:\n"
    "  mul.f32   %f10, %f3, %f53;\n"
    "  setp.leu.f32   %p22, %f10, 0f00000000;\n"
    "  mov.u32   %r82, 0;\n"
    "  @%p22 bra   $L__BB23_30;\n"
    "  div.rn.f32 %f47, %f12, %f10;\n"
    "  mov.b32 %r62, %f47;\n"
    "  abs.f32 %f51, %f47;\n"
    "  setp.le.f32   %p23, %f51, 0f3E800000;\n"
    "  mov.u32   %r81, 0;\n"
    "  @%p23 bra   $L__BB23_29;\n"
    "  setp.lt.f32   %p24, %f51, 0f3F400000;\n"
    "  mov.u32   %r81, 1;\n"
    "  @%p24 bra   $L__BB23_29;\n"
    "  setp.le.f32   %p25, %f51, 0f3FA00000;\n"
    "  mov.u32   %r81, 2;\n"
    "  @%p25 bra   $L__BB23_29;\n"
    "  setp.lt.f32   %p26, %f51, 0f3FE00000;\n"
    "  mov.u32   %r81, 3;\n"
    "  @%p26 bra   $L__BB23_29;\n"
    "  setp.le.f32   %p27, %f51, 0f40200000;\n"
    "  setp.le.f32   %p28, %f51, 0f40A00000;\n"
    "  selp.b32   %r67, 6, 7, %p28;\n"
    "  setp.lt.f32   %p29, %f51, 0f40600000;\n"
    "  selp.b32   %r68, 5, %r67, %p29;\n"
    "  selp.b32   %r81, 4, %r68, %p27;\n"
    "$L__BB23_29:\n"
    "  shr.u32   %r69, %r62, 28;\n"
    "  and.b32    %r70, %r69, 8;\n"
    "  or.b32    %r82, %r81, %r70;\n"
    "$L__BB23_30:\n"
    "  mov.u32   %r73, 1;\n"
    "  shfl.sync.bfly.b32 %r71, %r82, %r73, 0x1f, 0xffffffff;\n"
    "  and.b32    %r74, %r33, 1;\n"
    "  setp.eq.b32   %p30, %r74, 1;\n"
    "  mov.pred   %p31, 0;\n"
    "  xor.pred    %p32, %p30, %p31;\n"
    "  @%p32 bra   $L__BB23_32;\n"
    "  shl.b32   %r75, %r71, 4;\n"
    "  or.b32    %r76, %r75, %r82;\n"
    "  shr.u32   %r77, %r2, 1;\n"
    "  cvt.u64.u32   %rd17, %r77;\n"
    "  shl.b64   %rd18, %rd2, 3;\n"
    "  or.b64    %rd19, %rd18, %rd17;\n"
    "  cvta.to.global.u64   %rd20, %rd4;\n"
    "  add.s64   %rd21, %rd20, %rd19;\n"
    "  st.global.u8   [%rd21], %r76;\n"
    "$L__BB23_32:\n"
    "  setp.ne.s32   %p33, %r2, 0;\n"
    "  @%p33 bra   $L__BB23_34;\n"
    "  cvta.to.global.u64   %rd22, %rd5;\n"
    "  add.s64   %rd23, %rd22, %rd2;\n"
    "  st.global.u8   [%rd23], %rs5;\n"
    "$L__BB23_34:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_mxfp4_gemv_m1_bf16(\n"
    "  .param .u64 qs_mxfp4_gemv_m1_bf16_param_0,\n"
    "  .param .u64 qs_mxfp4_gemv_m1_bf16_param_1,\n"
    "  .param .u64 qs_mxfp4_gemv_m1_bf16_param_2,\n"
    "  .param .u64 qs_mxfp4_gemv_m1_bf16_param_3,\n"
    "  .param .u64 qs_mxfp4_gemv_m1_bf16_param_4,\n"
    "  .param .u32 qs_mxfp4_gemv_m1_bf16_param_5,\n"
    "  .param .u32 qs_mxfp4_gemv_m1_bf16_param_6\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<8>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<136>;\n"
    "  .reg .b32   %r<352>;\n"
    "  .reg .b64   %rd<37>;\n"
    "  ld.param.u64   %rd12, [qs_mxfp4_gemv_m1_bf16_param_0];\n"
    "  ld.param.u64   %rd13, [qs_mxfp4_gemv_m1_bf16_param_1];\n"
    "  ld.param.u64   %rd14, [qs_mxfp4_gemv_m1_bf16_param_2];\n"
    "  ld.param.u64   %rd15, [qs_mxfp4_gemv_m1_bf16_param_3];\n"
    "  ld.param.u64   %rd16, [qs_mxfp4_gemv_m1_bf16_param_4];\n"
    "  ld.param.u32   %r9, [qs_mxfp4_gemv_m1_bf16_param_5];\n"
    "  ld.param.u32   %r6, [qs_mxfp4_gemv_m1_bf16_param_6];\n"
    "  mov.u32 %r7, %tid.x;\n"
    "  shr.u32   %r10, %r7, 5;\n"
    "  and.b32    %r2, %r7, 31;\n"
    "  mov.u32 %r8, %ctaid.x;\n"
    "  shl.b32   %r11, %r8, 2;\n"
    "  add.s32   %r3, %r11, %r10;\n"
    "  setp.ge.u32   %p1, %r3, %r9;\n"
    "  @%p1 bra   $L__BB24_8;\n"
    "  shr.u32   %r12, %r6, 5;\n"
    "  cvt.u64.u32   %rd1, %r3;\n"
    "  cvt.u64.u32   %rd2, %r12;\n"
    "  setp.ge.u32   %p2, %r2, %r12;\n"
    "  mov.f32   %f134, 0f00000000;\n"
    "  @%p2 bra   $L__BB24_4;\n"
    "  mul.lo.s64   %rd17, %rd2, %rd1;\n"
    "  cvt.u64.u32   %rd18, %r7;\n"
    "  and.b64    %rd19, %rd18, 31;\n"
    "  add.s64   %rd20, %rd17, %rd19;\n"
    "  cvta.to.global.u64   %rd21, %rd14;\n"
    "  add.s64   %rd36, %rd21, %rd20;\n"
    "  shl.b64   %rd22, %rd20, 4;\n"
    "  add.s64   %rd35, %rd13, %rd22;\n"
    "  and.b32    %r13, %r7, 31;\n"
    "  mul.wide.u32   %rd23, %r13, 32;\n"
    "  cvta.to.global.u64   %rd24, %rd12;\n"
    "  shl.b64   %rd25, %rd23, 1;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  add.s64   %rd34, %rd26, 32;\n"
    "  mov.f32   %f134, 0f00000000;\n"
    "  mov.u32   %r351, %r2;\n"
    "$L__BB24_3:\n"
    "  ld.global.cs.v4.u32 {%r14, %r15, %r16, %r17}, [%rd35];\n"
    "  ld.global.nc.u8   %rs1, [%rd36];\n"
    "  cvt.u32.u16   %r211, %rs1;\n"
    "  setp.eq.s16   %p3, %rs1, 0;\n"
    "  setp.eq.s16   %p4, %rs1, 255;\n"
    "  shl.b32   %r212, %r211, 23;\n"
    "  and.b32    %r213, %r212, 2139095040;\n"
    "  selp.b32   %r214, 2143289344, %r213, %p4;\n"
    "  selp.b32   %r18, 4194304, %r214, %p3;\n"
    "  mov.b32 %f9, %r18;\n"
    "  ld.global.nc.v4.u32   {%r215, %r216, %r217, %r218}, [%rd34+-32];\n"
    "  ld.global.nc.v4.u32   {%r223, %r224, %r225, %r226}, [%rd34+-16];\n"
    "  ld.global.nc.v4.u32   {%r231, %r232, %r233, %r234}, [%rd34];\n"
    "  ld.global.nc.v4.u32   {%r239, %r240, %r241, %r242}, [%rd34+16];\n"
    "  and.b32    %r26, %r14, 30583;\n"
    "  mov.u32   %r180, 1061109504;\n"
    "  mov.u32   %r181, 1077952576;\n"
    "  prmt.b32 %r19, %r180, %r181, %r26;\n"
    "  mov.u32   %r184, -1065353216;\n"
    "  mov.u32   %r185, -1065336832;\n"
    "  prmt.b32 %r23, %r184, %r185, %r26;\n"
    "  mov.u32   %r190, 20800;\n"
    "  prmt.b32 %r27, %r23, %r19, %r190;\n"
    "  mov.u32   %r194, 29538;\n"
    "  prmt.b32 %r31, %r23, %r19, %r194;\n"
    "  shl.b32   %r247, %r14, 12;\n"
    "  and.b32    %r248, %r247, 32768;\n"
    "  or.b32    %r249, %r27, %r248;\n"
    "  shl.b32   %r250, %r14, 24;\n"
    "  and.b32    %r251, %r250, -2147483648;\n"
    "  shl.b32   %r252, %r14, 4;\n"
    "  and.b32    %r253, %r252, 32768;\n"
    "  or.b32    %r254, %r31, %r253;\n"
    "  shl.b32   %r255, %r14, 16;\n"
    "  and.b32    %r256, %r255, -2147483648;\n"
    "  shr.u32   %r257, %r14, 16;\n"
    "  and.b32    %r42, %r257, 30583;\n"
    "  prmt.b32 %r35, %r180, %r181, %r42;\n"
    "  prmt.b32 %r39, %r184, %r185, %r42;\n"
    "  prmt.b32 %r43, %r39, %r35, %r190;\n"
    "  prmt.b32 %r47, %r39, %r35, %r194;\n"
    "  shr.u32   %r258, %r14, 4;\n"
    "  and.b32    %r259, %r258, 32768;\n"
    "  or.b32    %r260, %r43, %r259;\n"
    "  shl.b32   %r261, %r14, 8;\n"
    "  and.b32    %r262, %r261, -2147483648;\n"
    "  shr.u32   %r263, %r14, 12;\n"
    "  and.b32    %r264, %r263, 32768;\n"
    "  or.b32    %r265, %r47, %r264;\n"
    "  and.b32    %r266, %r14, -2147483648;\n"
    "  shl.b32   %r51, %r215, 16;\n"
    "  mov.b32 %f10, %r51;\n"
    "  and.b32    %r52, %r215, -65536;\n"
    "  mov.b32 %f11, %r52;\n"
    "  shl.b32   %r53, %r249, 16;\n"
    "  mov.b32 %f12, %r53;\n"
    "  and.b32    %r267, %r27, -65536;\n"
    "  or.b32    %r54, %r267, %r251;\n"
    "  mov.b32 %f13, %r54;\n"
    "  mul.f32   %f74, %f11, %f13;\n"
    "  fma.rn.f32   %f75, %f10, %f12, %f74;\n"
    "  shl.b32   %r55, %r216, 16;\n"
    "  mov.b32 %f14, %r55;\n"
    "  and.b32    %r56, %r216, -65536;\n"
    "  mov.b32 %f15, %r56;\n"
    "  shl.b32   %r57, %r254, 16;\n"
    "  mov.b32 %f16, %r57;\n"
    "  and.b32    %r268, %r31, -65536;\n"
    "  or.b32    %r58, %r268, %r256;\n"
    "  mov.b32 %f17, %r58;\n"
    "  mul.f32   %f76, %f15, %f17;\n"
    "  fma.rn.f32   %f77, %f14, %f16, %f76;\n"
    "  add.f32   %f78, %f75, %f77;\n"
    "  shl.b32   %r59, %r217, 16;\n"
    "  mov.b32 %f18, %r59;\n"
    "  and.b32    %r60, %r217, -65536;\n"
    "  mov.b32 %f19, %r60;\n"
    "  shl.b32   %r61, %r260, 16;\n"
    "  mov.b32 %f20, %r61;\n"
    "  and.b32    %r269, %r43, -65536;\n"
    "  or.b32    %r62, %r269, %r262;\n"
    "  mov.b32 %f21, %r62;\n"
    "  mul.f32   %f79, %f19, %f21;\n"
    "  fma.rn.f32   %f80, %f18, %f20, %f79;\n"
    "  add.f32   %f81, %f78, %f80;\n"
    "  shl.b32   %r63, %r218, 16;\n"
    "  mov.b32 %f22, %r63;\n"
    "  and.b32    %r64, %r218, -65536;\n"
    "  mov.b32 %f23, %r64;\n"
    "  shl.b32   %r65, %r265, 16;\n"
    "  mov.b32 %f24, %r65;\n"
    "  and.b32    %r270, %r47, -65536;\n"
    "  or.b32    %r66, %r270, %r266;\n"
    "  mov.b32 %f25, %r66;\n"
    "  mul.f32   %f82, %f23, %f25;\n"
    "  fma.rn.f32   %f83, %f22, %f24, %f82;\n"
    "  add.f32   %f84, %f81, %f83;\n"
    "  and.b32    %r74, %r15, 30583;\n"
    "  prmt.b32 %r67, %r180, %r181, %r74;\n"
    "  prmt.b32 %r71, %r184, %r185, %r74;\n"
    "  prmt.b32 %r75, %r71, %r67, %r190;\n"
    "  prmt.b32 %r79, %r71, %r67, %r194;\n"
    "  shl.b32   %r271, %r15, 12;\n"
    "  and.b32    %r272, %r271, 32768;\n"
    "  or.b32    %r273, %r75, %r272;\n"
    "  shl.b32   %r274, %r15, 24;\n"
    "  and.b32    %r275, %r274, -2147483648;\n"
    "  shl.b32   %r276, %r15, 4;\n"
    "  and.b32    %r277, %r276, 32768;\n"
    "  or.b32    %r278, %r79, %r277;\n"
    "  shl.b32   %r279, %r15, 16;\n"
    "  and.b32    %r280, %r279, -2147483648;\n"
    "  shr.u32   %r281, %r15, 16;\n"
    "  and.b32    %r90, %r281, 30583;\n"
    "  prmt.b32 %r83, %r180, %r181, %r90;\n"
    "  prmt.b32 %r87, %r184, %r185, %r90;\n"
    "  prmt.b32 %r91, %r87, %r83, %r190;\n"
    "  prmt.b32 %r95, %r87, %r83, %r194;\n"
    "  shr.u32   %r282, %r15, 4;\n"
    "  and.b32    %r283, %r282, 32768;\n"
    "  or.b32    %r284, %r91, %r283;\n"
    "  shl.b32   %r285, %r15, 8;\n"
    "  and.b32    %r286, %r285, -2147483648;\n"
    "  shr.u32   %r287, %r15, 12;\n"
    "  and.b32    %r288, %r287, 32768;\n"
    "  or.b32    %r289, %r95, %r288;\n"
    "  and.b32    %r290, %r15, -2147483648;\n"
    "  shl.b32   %r99, %r223, 16;\n"
    "  mov.b32 %f26, %r99;\n"
    "  and.b32    %r100, %r223, -65536;\n"
    "  mov.b32 %f27, %r100;\n"
    "  shl.b32   %r101, %r273, 16;\n"
    "  mov.b32 %f28, %r101;\n"
    "  and.b32    %r291, %r75, -65536;\n"
    "  or.b32    %r102, %r291, %r275;\n"
    "  mov.b32 %f29, %r102;\n"
    "  mul.f32   %f85, %f27, %f29;\n"
    "  fma.rn.f32   %f86, %f26, %f28, %f85;\n"
    "  shl.b32   %r103, %r224, 16;\n"
    "  mov.b32 %f30, %r103;\n"
    "  and.b32    %r104, %r224, -65536;\n"
    "  mov.b32 %f31, %r104;\n"
    "  shl.b32   %r105, %r278, 16;\n"
    "  mov.b32 %f32, %r105;\n"
    "  and.b32    %r292, %r79, -65536;\n"
    "  or.b32    %r106, %r292, %r280;\n"
    "  mov.b32 %f33, %r106;\n"
    "  mul.f32   %f87, %f31, %f33;\n"
    "  fma.rn.f32   %f88, %f30, %f32, %f87;\n"
    "  add.f32   %f89, %f86, %f88;\n"
    "  shl.b32   %r107, %r225, 16;\n"
    "  mov.b32 %f34, %r107;\n"
    "  and.b32    %r108, %r225, -65536;\n"
    "  mov.b32 %f35, %r108;\n"
    "  shl.b32   %r109, %r284, 16;\n"
    "  mov.b32 %f36, %r109;\n"
    "  and.b32    %r293, %r91, -65536;\n"
    "  or.b32    %r110, %r293, %r286;\n"
    "  mov.b32 %f37, %r110;\n"
    "  mul.f32   %f90, %f35, %f37;\n"
    "  fma.rn.f32   %f91, %f34, %f36, %f90;\n"
    "  add.f32   %f92, %f89, %f91;\n"
    "  shl.b32   %r111, %r226, 16;\n"
    "  mov.b32 %f38, %r111;\n"
    "  and.b32    %r112, %r226, -65536;\n"
    "  mov.b32 %f39, %r112;\n"
    "  shl.b32   %r113, %r289, 16;\n"
    "  mov.b32 %f40, %r113;\n"
    "  and.b32    %r294, %r95, -65536;\n"
    "  or.b32    %r114, %r294, %r290;\n"
    "  mov.b32 %f41, %r114;\n"
    "  mul.f32   %f93, %f39, %f41;\n"
    "  fma.rn.f32   %f94, %f38, %f40, %f93;\n"
    "  add.f32   %f95, %f92, %f94;\n"
    "  add.f32   %f96, %f84, %f95;\n"
    "  and.b32    %r122, %r16, 30583;\n"
    "  prmt.b32 %r115, %r180, %r181, %r122;\n"
    "  prmt.b32 %r119, %r184, %r185, %r122;\n"
    "  prmt.b32 %r123, %r119, %r115, %r190;\n"
    "  prmt.b32 %r127, %r119, %r115, %r194;\n"
    "  shl.b32   %r295, %r16, 12;\n"
    "  and.b32    %r296, %r295, 32768;\n"
    "  or.b32    %r297, %r123, %r296;\n"
    "  shl.b32   %r298, %r16, 24;\n"
    "  and.b32    %r299, %r298, -2147483648;\n"
    "  shl.b32   %r300, %r16, 4;\n"
    "  and.b32    %r301, %r300, 32768;\n"
    "  or.b32    %r302, %r127, %r301;\n"
    "  shl.b32   %r303, %r16, 16;\n"
    "  and.b32    %r304, %r303, -2147483648;\n"
    "  shr.u32   %r305, %r16, 16;\n"
    "  and.b32    %r138, %r305, 30583;\n"
    "  prmt.b32 %r131, %r180, %r181, %r138;\n"
    "  prmt.b32 %r135, %r184, %r185, %r138;\n"
    "  prmt.b32 %r139, %r135, %r131, %r190;\n"
    "  prmt.b32 %r143, %r135, %r131, %r194;\n"
    "  shr.u32   %r306, %r16, 4;\n"
    "  and.b32    %r307, %r306, 32768;\n"
    "  or.b32    %r308, %r139, %r307;\n"
    "  shl.b32   %r309, %r16, 8;\n"
    "  and.b32    %r310, %r309, -2147483648;\n"
    "  shr.u32   %r311, %r16, 12;\n"
    "  and.b32    %r312, %r311, 32768;\n"
    "  or.b32    %r313, %r143, %r312;\n"
    "  and.b32    %r314, %r16, -2147483648;\n"
    "  shl.b32   %r147, %r231, 16;\n"
    "  mov.b32 %f42, %r147;\n"
    "  and.b32    %r148, %r231, -65536;\n"
    "  mov.b32 %f43, %r148;\n"
    "  shl.b32   %r149, %r297, 16;\n"
    "  mov.b32 %f44, %r149;\n"
    "  and.b32    %r315, %r123, -65536;\n"
    "  or.b32    %r150, %r315, %r299;\n"
    "  mov.b32 %f45, %r150;\n"
    "  mul.f32   %f97, %f43, %f45;\n"
    "  fma.rn.f32   %f98, %f42, %f44, %f97;\n"
    "  shl.b32   %r151, %r232, 16;\n"
    "  mov.b32 %f46, %r151;\n"
    "  and.b32    %r152, %r232, -65536;\n"
    "  mov.b32 %f47, %r152;\n"
    "  shl.b32   %r153, %r302, 16;\n"
    "  mov.b32 %f48, %r153;\n"
    "  and.b32    %r316, %r127, -65536;\n"
    "  or.b32    %r154, %r316, %r304;\n"
    "  mov.b32 %f49, %r154;\n"
    "  mul.f32   %f99, %f47, %f49;\n"
    "  fma.rn.f32   %f100, %f46, %f48, %f99;\n"
    "  add.f32   %f101, %f98, %f100;\n"
    "  shl.b32   %r155, %r233, 16;\n"
    "  mov.b32 %f50, %r155;\n"
    "  and.b32    %r156, %r233, -65536;\n"
    "  mov.b32 %f51, %r156;\n"
    "  shl.b32   %r157, %r308, 16;\n"
    "  mov.b32 %f52, %r157;\n"
    "  and.b32    %r317, %r139, -65536;\n"
    "  or.b32    %r158, %r317, %r310;\n"
    "  mov.b32 %f53, %r158;\n"
    "  mul.f32   %f102, %f51, %f53;\n"
    "  fma.rn.f32   %f103, %f50, %f52, %f102;\n"
    "  add.f32   %f104, %f101, %f103;\n"
    "  shl.b32   %r159, %r234, 16;\n"
    "  mov.b32 %f54, %r159;\n"
    "  and.b32    %r160, %r234, -65536;\n"
    "  mov.b32 %f55, %r160;\n"
    "  shl.b32   %r161, %r313, 16;\n"
    "  mov.b32 %f56, %r161;\n"
    "  and.b32    %r318, %r143, -65536;\n"
    "  or.b32    %r162, %r318, %r314;\n"
    "  mov.b32 %f57, %r162;\n"
    "  mul.f32   %f105, %f55, %f57;\n"
    "  fma.rn.f32   %f106, %f54, %f56, %f105;\n"
    "  add.f32   %f107, %f104, %f106;\n"
    "  add.f32   %f108, %f96, %f107;\n"
    "  and.b32    %r170, %r17, 30583;\n"
    "  prmt.b32 %r163, %r180, %r181, %r170;\n"
    "  prmt.b32 %r167, %r184, %r185, %r170;\n"
    "  prmt.b32 %r171, %r167, %r163, %r190;\n"
    "  prmt.b32 %r175, %r167, %r163, %r194;\n"
    "  shl.b32   %r319, %r17, 12;\n"
    "  and.b32    %r320, %r319, 32768;\n"
    "  or.b32    %r321, %r171, %r320;\n"
    "  shl.b32   %r322, %r17, 24;\n"
    "  and.b32    %r323, %r322, -2147483648;\n"
    "  shl.b32   %r324, %r17, 4;\n"
    "  and.b32    %r325, %r324, 32768;\n"
    "  or.b32    %r326, %r175, %r325;\n"
    "  shl.b32   %r327, %r17, 16;\n"
    "  and.b32    %r328, %r327, -2147483648;\n"
    "  shr.u32   %r329, %r17, 16;\n"
    "  and.b32    %r186, %r329, 30583;\n"
    "  prmt.b32 %r179, %r180, %r181, %r186;\n"
    "  prmt.b32 %r183, %r184, %r185, %r186;\n"
    "  prmt.b32 %r187, %r183, %r179, %r190;\n"
    "  prmt.b32 %r191, %r183, %r179, %r194;\n"
    "  shr.u32   %r330, %r17, 4;\n"
    "  and.b32    %r331, %r330, 32768;\n"
    "  or.b32    %r332, %r187, %r331;\n"
    "  shl.b32   %r333, %r17, 8;\n"
    "  and.b32    %r334, %r333, -2147483648;\n"
    "  shr.u32   %r335, %r17, 12;\n"
    "  and.b32    %r336, %r335, 32768;\n"
    "  or.b32    %r337, %r191, %r336;\n"
    "  and.b32    %r338, %r17, -2147483648;\n"
    "  shl.b32   %r195, %r239, 16;\n"
    "  mov.b32 %f58, %r195;\n"
    "  and.b32    %r196, %r239, -65536;\n"
    "  mov.b32 %f59, %r196;\n"
    "  shl.b32   %r197, %r321, 16;\n"
    "  mov.b32 %f60, %r197;\n"
    "  and.b32    %r339, %r171, -65536;\n"
    "  or.b32    %r198, %r339, %r323;\n"
    "  mov.b32 %f61, %r198;\n"
    "  mul.f32   %f109, %f59, %f61;\n"
    "  fma.rn.f32   %f110, %f58, %f60, %f109;\n"
    "  shl.b32   %r199, %r240, 16;\n"
    "  mov.b32 %f62, %r199;\n"
    "  and.b32    %r200, %r240, -65536;\n"
    "  mov.b32 %f63, %r200;\n"
    "  shl.b32   %r201, %r326, 16;\n"
    "  mov.b32 %f64, %r201;\n"
    "  and.b32    %r340, %r175, -65536;\n"
    "  or.b32    %r202, %r340, %r328;\n"
    "  mov.b32 %f65, %r202;\n"
    "  mul.f32   %f111, %f63, %f65;\n"
    "  fma.rn.f32   %f112, %f62, %f64, %f111;\n"
    "  add.f32   %f113, %f110, %f112;\n"
    "  shl.b32   %r203, %r241, 16;\n"
    "  mov.b32 %f66, %r203;\n"
    "  and.b32    %r204, %r241, -65536;\n"
    "  mov.b32 %f67, %r204;\n"
    "  shl.b32   %r205, %r332, 16;\n"
    "  mov.b32 %f68, %r205;\n"
    "  and.b32    %r341, %r187, -65536;\n"
    "  or.b32    %r206, %r341, %r334;\n"
    "  mov.b32 %f69, %r206;\n"
    "  mul.f32   %f114, %f67, %f69;\n"
    "  fma.rn.f32   %f115, %f66, %f68, %f114;\n"
    "  add.f32   %f116, %f113, %f115;\n"
    "  shl.b32   %r207, %r242, 16;\n"
    "  mov.b32 %f70, %r207;\n"
    "  and.b32    %r208, %r242, -65536;\n"
    "  mov.b32 %f71, %r208;\n"
    "  shl.b32   %r209, %r337, 16;\n"
    "  mov.b32 %f72, %r209;\n"
    "  and.b32    %r342, %r191, -65536;\n"
    "  or.b32    %r210, %r342, %r338;\n"
    "  mov.b32 %f73, %r210;\n"
    "  mul.f32   %f117, %f71, %f73;\n"
    "  fma.rn.f32   %f118, %f70, %f72, %f117;\n"
    "  add.f32   %f119, %f116, %f118;\n"
    "  add.f32   %f120, %f108, %f119;\n"
    "  fma.rn.f32   %f134, %f9, %f120, %f134;\n"
    "  add.s64   %rd36, %rd36, 32;\n"
    "  add.s64   %rd35, %rd35, 512;\n"
    "  add.s64   %rd34, %rd34, 2048;\n"
    "  add.s32   %r351, %r351, 32;\n"
    "  cvt.u32.u64   %r343, %rd2;\n"
    "  setp.lt.u32   %p5, %r351, %r343;\n"
    "  @%p5 bra   $L__BB24_3;\n"
    "$L__BB24_4:\n"
    "  mov.u32   %r344, 16;\n"
    "  shfl.sync.bfly.b32 %f121, %f134, %r344, 0x1f, 0xffffffff;\n"
    "  add.f32   %f124, %f134, %f121;\n"
    "  mov.u32   %r345, 8;\n"
    "  shfl.sync.bfly.b32 %f123, %f124, %r345, 0x1f, 0xffffffff;\n"
    "  add.f32   %f126, %f124, %f123;\n"
    "  mov.u32   %r346, 4;\n"
    "  shfl.sync.bfly.b32 %f125, %f126, %r346, 0x1f, 0xffffffff;\n"
    "  add.f32   %f128, %f126, %f125;\n"
    "  mov.u32   %r347, 2;\n"
    "  shfl.sync.bfly.b32 %f127, %f128, %r347, 0x1f, 0xffffffff;\n"
    "  add.f32   %f130, %f128, %f127;\n"
    "  mov.u32   %r348, 1;\n"
    "  shfl.sync.bfly.b32 %f129, %f130, %r348, 0x1f, 0xffffffff;\n"
    "  add.f32   %f135, %f130, %f129;\n"
    "  setp.ne.s32   %p6, %r2, 0;\n"
    "  @%p6 bra   $L__BB24_8;\n"
    "  setp.eq.s64   %p7, %rd15, 0;\n"
    "  @%p7 bra   $L__BB24_7;\n"
    "  cvta.to.global.u64   %rd28, %rd15;\n"
    "  shl.b64   %rd29, %rd1, 1;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  ld.global.nc.u16   %rs3, [%rd30];\n"
    "  cvt.u32.u16   %r350, %rs3;\n"
    "  shl.b32   %r349, %r350, 16;\n"
    "  mov.b32 %f131, %r349;\n"
    "  add.f32   %f135, %f135, %f131;\n"
    "$L__BB24_7:\n"
    "  cvt.rn.bf16.f32 %rs4, %f135;\n"
    "  cvta.to.global.u64   %rd31, %rd16;\n"
    "  shl.b64   %rd32, %rd1, 1;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  st.global.u16   [%rd33], %rs4;\n"
    "$L__BB24_8:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_mxfp4_gemv_m8_bf16(\n"
    "  .param .u64 qs_mxfp4_gemv_m8_bf16_param_0,\n"
    "  .param .u64 qs_mxfp4_gemv_m8_bf16_param_1,\n"
    "  .param .u64 qs_mxfp4_gemv_m8_bf16_param_2,\n"
    "  .param .u64 qs_mxfp4_gemv_m8_bf16_param_3,\n"
    "  .param .u64 qs_mxfp4_gemv_m8_bf16_param_4,\n"
    "  .param .u32 qs_mxfp4_gemv_m8_bf16_param_5,\n"
    "  .param .u32 qs_mxfp4_gemv_m8_bf16_param_6,\n"
    "  .param .u32 qs_mxfp4_gemv_m8_bf16_param_7\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<10>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<136>;\n"
    "  .reg .b32   %r<359>;\n"
    "  .reg .b64   %rd<45>;\n"
    "  ld.param.u64   %rd15, [qs_mxfp4_gemv_m8_bf16_param_0];\n"
    "  ld.param.u64   %rd16, [qs_mxfp4_gemv_m8_bf16_param_1];\n"
    "  ld.param.u64   %rd17, [qs_mxfp4_gemv_m8_bf16_param_2];\n"
    "  ld.param.u64   %rd18, [qs_mxfp4_gemv_m8_bf16_param_3];\n"
    "  ld.param.u64   %rd19, [qs_mxfp4_gemv_m8_bf16_param_4];\n"
    "  ld.param.u32   %r9, [qs_mxfp4_gemv_m8_bf16_param_5];\n"
    "  ld.param.u32   %r10, [qs_mxfp4_gemv_m8_bf16_param_6];\n"
    "  ld.param.u32   %r11, [qs_mxfp4_gemv_m8_bf16_param_7];\n"
    "  mov.u32 %r12, %tid.x;\n"
    "  shr.u32   %r14, %r12, 5;\n"
    "  and.b32    %r2, %r12, 31;\n"
    "  mov.u32 %r13, %ctaid.x;\n"
    "  shl.b32   %r15, %r13, 2;\n"
    "  add.s32   %r3, %r15, %r14;\n"
    "  setp.ge.u32   %p1, %r3, %r10;\n"
    "  @%p1 bra   $L__BB25_11;\n"
    "  shr.u32   %r16, %r11, 5;\n"
    "  cvt.u64.u32   %rd1, %r3;\n"
    "  cvt.u64.u32   %rd2, %r16;\n"
    "  setp.eq.s32   %p2, %r9, 0;\n"
    "  @%p2 bra   $L__BB25_11;\n"
    "  cvt.u32.u64   %r4, %rd2;\n"
    "  cvt.u64.u32   %rd20, %r12;\n"
    "  and.b64    %rd21, %rd20, 31;\n"
    "  mul.lo.s64   %rd22, %rd2, %rd1;\n"
    "  add.s64   %rd23, %rd22, %rd21;\n"
    "  cvta.to.global.u64   %rd24, %rd17;\n"
    "  add.s64   %rd3, %rd24, %rd23;\n"
    "  shl.b64   %rd25, %rd23, 4;\n"
    "  add.s64   %rd4, %rd16, %rd25;\n"
    "  and.b32    %r18, %r12, 31;\n"
    "  mul.wide.u32   %rd26, %r18, 32;\n"
    "  cvta.to.global.u64   %rd27, %rd15;\n"
    "  shl.b64   %rd28, %rd26, 1;\n"
    "  add.s64   %rd29, %rd27, %rd28;\n"
    "  add.s64   %rd5, %rd29, 32;\n"
    "  mov.u32   %r357, 0;\n"
    "  cvta.to.global.u64   %rd39, %rd19;\n"
    "$L__BB25_3:\n"
    "  cvt.u64.u32   %rd6, %r357;\n"
    "  setp.ge.u32   %p3, %r2, %r4;\n"
    "  mov.f32   %f134, 0f00000000;\n"
    "  @%p3 bra   $L__BB25_6;\n"
    "  cvt.u64.u32   %rd30, %r11;\n"
    "  mul.lo.s64   %rd31, %rd30, %rd6;\n"
    "  shl.b64   %rd32, %rd31, 1;\n"
    "  add.s64   %rd42, %rd5, %rd32;\n"
    "  mov.f32   %f134, 0f00000000;\n"
    "  mov.u64   %rd43, %rd4;\n"
    "  mov.u64   %rd44, %rd3;\n"
    "  mov.u32   %r358, %r2;\n"
    "$L__BB25_5:\n"
    "  ld.global.cs.v4.u32 {%r19, %r20, %r21, %r22}, [%rd43];\n"
    "  ld.global.nc.u8   %rs1, [%rd44];\n"
    "  cvt.u32.u16   %r216, %rs1;\n"
    "  setp.eq.s16   %p4, %rs1, 0;\n"
    "  setp.eq.s16   %p5, %rs1, 255;\n"
    "  shl.b32   %r217, %r216, 23;\n"
    "  and.b32    %r218, %r217, 2139095040;\n"
    "  selp.b32   %r219, 2143289344, %r218, %p5;\n"
    "  selp.b32   %r23, 4194304, %r219, %p4;\n"
    "  mov.b32 %f9, %r23;\n"
    "  ld.global.nc.v4.u32   {%r220, %r221, %r222, %r223}, [%rd42+-32];\n"
    "  ld.global.nc.v4.u32   {%r228, %r229, %r230, %r231}, [%rd42+-16];\n"
    "  ld.global.nc.v4.u32   {%r236, %r237, %r238, %r239}, [%rd42];\n"
    "  ld.global.nc.v4.u32   {%r244, %r245, %r246, %r247}, [%rd42+16];\n"
    "  and.b32    %r31, %r19, 30583;\n"
    "  mov.u32   %r185, 1061109504;\n"
    "  mov.u32   %r186, 1077952576;\n"
    "  prmt.b32 %r24, %r185, %r186, %r31;\n"
    "  mov.u32   %r189, -1065353216;\n"
    "  mov.u32   %r190, -1065336832;\n"
    "  prmt.b32 %r28, %r189, %r190, %r31;\n"
    "  mov.u32   %r195, 20800;\n"
    "  prmt.b32 %r32, %r28, %r24, %r195;\n"
    "  mov.u32   %r199, 29538;\n"
    "  prmt.b32 %r36, %r28, %r24, %r199;\n"
    "  shl.b32   %r252, %r19, 12;\n"
    "  and.b32    %r253, %r252, 32768;\n"
    "  or.b32    %r254, %r32, %r253;\n"
    "  shl.b32   %r255, %r19, 24;\n"
    "  and.b32    %r256, %r255, -2147483648;\n"
    "  shl.b32   %r257, %r19, 4;\n"
    "  and.b32    %r258, %r257, 32768;\n"
    "  or.b32    %r259, %r36, %r258;\n"
    "  shl.b32   %r260, %r19, 16;\n"
    "  and.b32    %r261, %r260, -2147483648;\n"
    "  shr.u32   %r262, %r19, 16;\n"
    "  and.b32    %r47, %r262, 30583;\n"
    "  prmt.b32 %r40, %r185, %r186, %r47;\n"
    "  prmt.b32 %r44, %r189, %r190, %r47;\n"
    "  prmt.b32 %r48, %r44, %r40, %r195;\n"
    "  prmt.b32 %r52, %r44, %r40, %r199;\n"
    "  shr.u32   %r263, %r19, 4;\n"
    "  and.b32    %r264, %r263, 32768;\n"
    "  or.b32    %r265, %r48, %r264;\n"
    "  shl.b32   %r266, %r19, 8;\n"
    "  and.b32    %r267, %r266, -2147483648;\n"
    "  shr.u32   %r268, %r19, 12;\n"
    "  and.b32    %r269, %r268, 32768;\n"
    "  or.b32    %r270, %r52, %r269;\n"
    "  and.b32    %r271, %r19, -2147483648;\n"
    "  shl.b32   %r56, %r220, 16;\n"
    "  mov.b32 %f10, %r56;\n"
    "  and.b32    %r57, %r220, -65536;\n"
    "  mov.b32 %f11, %r57;\n"
    "  shl.b32   %r58, %r254, 16;\n"
    "  mov.b32 %f12, %r58;\n"
    "  and.b32    %r272, %r32, -65536;\n"
    "  or.b32    %r59, %r272, %r256;\n"
    "  mov.b32 %f13, %r59;\n"
    "  mul.f32   %f74, %f11, %f13;\n"
    "  fma.rn.f32   %f75, %f10, %f12, %f74;\n"
    "  shl.b32   %r60, %r221, 16;\n"
    "  mov.b32 %f14, %r60;\n"
    "  and.b32    %r61, %r221, -65536;\n"
    "  mov.b32 %f15, %r61;\n"
    "  shl.b32   %r62, %r259, 16;\n"
    "  mov.b32 %f16, %r62;\n"
    "  and.b32    %r273, %r36, -65536;\n"
    "  or.b32    %r63, %r273, %r261;\n"
    "  mov.b32 %f17, %r63;\n"
    "  mul.f32   %f76, %f15, %f17;\n"
    "  fma.rn.f32   %f77, %f14, %f16, %f76;\n"
    "  add.f32   %f78, %f75, %f77;\n"
    "  shl.b32   %r64, %r222, 16;\n"
    "  mov.b32 %f18, %r64;\n"
    "  and.b32    %r65, %r222, -65536;\n"
    "  mov.b32 %f19, %r65;\n"
    "  shl.b32   %r66, %r265, 16;\n"
    "  mov.b32 %f20, %r66;\n"
    "  and.b32    %r274, %r48, -65536;\n"
    "  or.b32    %r67, %r274, %r267;\n"
    "  mov.b32 %f21, %r67;\n"
    "  mul.f32   %f79, %f19, %f21;\n"
    "  fma.rn.f32   %f80, %f18, %f20, %f79;\n"
    "  add.f32   %f81, %f78, %f80;\n"
    "  shl.b32   %r68, %r223, 16;\n"
    "  mov.b32 %f22, %r68;\n"
    "  and.b32    %r69, %r223, -65536;\n"
    "  mov.b32 %f23, %r69;\n"
    "  shl.b32   %r70, %r270, 16;\n"
    "  mov.b32 %f24, %r70;\n"
    "  and.b32    %r275, %r52, -65536;\n"
    "  or.b32    %r71, %r275, %r271;\n"
    "  mov.b32 %f25, %r71;\n"
    "  mul.f32   %f82, %f23, %f25;\n"
    "  fma.rn.f32   %f83, %f22, %f24, %f82;\n"
    "  add.f32   %f84, %f81, %f83;\n"
    "  and.b32    %r79, %r20, 30583;\n"
    "  prmt.b32 %r72, %r185, %r186, %r79;\n"
    "  prmt.b32 %r76, %r189, %r190, %r79;\n"
    "  prmt.b32 %r80, %r76, %r72, %r195;\n"
    "  prmt.b32 %r84, %r76, %r72, %r199;\n"
    "  shl.b32   %r276, %r20, 12;\n"
    "  and.b32    %r277, %r276, 32768;\n"
    "  or.b32    %r278, %r80, %r277;\n"
    "  shl.b32   %r279, %r20, 24;\n"
    "  and.b32    %r280, %r279, -2147483648;\n"
    "  shl.b32   %r281, %r20, 4;\n"
    "  and.b32    %r282, %r281, 32768;\n"
    "  or.b32    %r283, %r84, %r282;\n"
    "  shl.b32   %r284, %r20, 16;\n"
    "  and.b32    %r285, %r284, -2147483648;\n"
    "  shr.u32   %r286, %r20, 16;\n"
    "  and.b32    %r95, %r286, 30583;\n"
    "  prmt.b32 %r88, %r185, %r186, %r95;\n"
    "  prmt.b32 %r92, %r189, %r190, %r95;\n"
    "  prmt.b32 %r96, %r92, %r88, %r195;\n"
    "  prmt.b32 %r100, %r92, %r88, %r199;\n"
    "  shr.u32   %r287, %r20, 4;\n"
    "  and.b32    %r288, %r287, 32768;\n"
    "  or.b32    %r289, %r96, %r288;\n"
    "  shl.b32   %r290, %r20, 8;\n"
    "  and.b32    %r291, %r290, -2147483648;\n"
    "  shr.u32   %r292, %r20, 12;\n"
    "  and.b32    %r293, %r292, 32768;\n"
    "  or.b32    %r294, %r100, %r293;\n"
    "  and.b32    %r295, %r20, -2147483648;\n"
    "  shl.b32   %r104, %r228, 16;\n"
    "  mov.b32 %f26, %r104;\n"
    "  and.b32    %r105, %r228, -65536;\n"
    "  mov.b32 %f27, %r105;\n"
    "  shl.b32   %r106, %r278, 16;\n"
    "  mov.b32 %f28, %r106;\n"
    "  and.b32    %r296, %r80, -65536;\n"
    "  or.b32    %r107, %r296, %r280;\n"
    "  mov.b32 %f29, %r107;\n"
    "  mul.f32   %f85, %f27, %f29;\n"
    "  fma.rn.f32   %f86, %f26, %f28, %f85;\n"
    "  shl.b32   %r108, %r229, 16;\n"
    "  mov.b32 %f30, %r108;\n"
    "  and.b32    %r109, %r229, -65536;\n"
    "  mov.b32 %f31, %r109;\n"
    "  shl.b32   %r110, %r283, 16;\n"
    "  mov.b32 %f32, %r110;\n"
    "  and.b32    %r297, %r84, -65536;\n"
    "  or.b32    %r111, %r297, %r285;\n"
    "  mov.b32 %f33, %r111;\n"
    "  mul.f32   %f87, %f31, %f33;\n"
    "  fma.rn.f32   %f88, %f30, %f32, %f87;\n"
    "  add.f32   %f89, %f86, %f88;\n"
    "  shl.b32   %r112, %r230, 16;\n"
    "  mov.b32 %f34, %r112;\n"
    "  and.b32    %r113, %r230, -65536;\n"
    "  mov.b32 %f35, %r113;\n"
    "  shl.b32   %r114, %r289, 16;\n"
    "  mov.b32 %f36, %r114;\n"
    "  and.b32    %r298, %r96, -65536;\n"
    "  or.b32    %r115, %r298, %r291;\n"
    "  mov.b32 %f37, %r115;\n"
    "  mul.f32   %f90, %f35, %f37;\n"
    "  fma.rn.f32   %f91, %f34, %f36, %f90;\n"
    "  add.f32   %f92, %f89, %f91;\n"
    "  shl.b32   %r116, %r231, 16;\n"
    "  mov.b32 %f38, %r116;\n"
    "  and.b32    %r117, %r231, -65536;\n"
    "  mov.b32 %f39, %r117;\n"
    "  shl.b32   %r118, %r294, 16;\n"
    "  mov.b32 %f40, %r118;\n"
    "  and.b32    %r299, %r100, -65536;\n"
    "  or.b32    %r119, %r299, %r295;\n"
    "  mov.b32 %f41, %r119;\n"
    "  mul.f32   %f93, %f39, %f41;\n"
    "  fma.rn.f32   %f94, %f38, %f40, %f93;\n"
    "  add.f32   %f95, %f92, %f94;\n"
    "  add.f32   %f96, %f84, %f95;\n"
    "  and.b32    %r127, %r21, 30583;\n"
    "  prmt.b32 %r120, %r185, %r186, %r127;\n"
    "  prmt.b32 %r124, %r189, %r190, %r127;\n"
    "  prmt.b32 %r128, %r124, %r120, %r195;\n"
    "  prmt.b32 %r132, %r124, %r120, %r199;\n"
    "  shl.b32   %r300, %r21, 12;\n"
    "  and.b32    %r301, %r300, 32768;\n"
    "  or.b32    %r302, %r128, %r301;\n"
    "  shl.b32   %r303, %r21, 24;\n"
    "  and.b32    %r304, %r303, -2147483648;\n"
    "  shl.b32   %r305, %r21, 4;\n"
    "  and.b32    %r306, %r305, 32768;\n"
    "  or.b32    %r307, %r132, %r306;\n"
    "  shl.b32   %r308, %r21, 16;\n"
    "  and.b32    %r309, %r308, -2147483648;\n"
    "  shr.u32   %r310, %r21, 16;\n"
    "  and.b32    %r143, %r310, 30583;\n"
    "  prmt.b32 %r136, %r185, %r186, %r143;\n"
    "  prmt.b32 %r140, %r189, %r190, %r143;\n"
    "  prmt.b32 %r144, %r140, %r136, %r195;\n"
    "  prmt.b32 %r148, %r140, %r136, %r199;\n"
    "  shr.u32   %r311, %r21, 4;\n"
    "  and.b32    %r312, %r311, 32768;\n"
    "  or.b32    %r313, %r144, %r312;\n"
    "  shl.b32   %r314, %r21, 8;\n"
    "  and.b32    %r315, %r314, -2147483648;\n"
    "  shr.u32   %r316, %r21, 12;\n"
    "  and.b32    %r317, %r316, 32768;\n"
    "  or.b32    %r318, %r148, %r317;\n"
    "  and.b32    %r319, %r21, -2147483648;\n"
    "  shl.b32   %r152, %r236, 16;\n"
    "  mov.b32 %f42, %r152;\n"
    "  and.b32    %r153, %r236, -65536;\n"
    "  mov.b32 %f43, %r153;\n"
    "  shl.b32   %r154, %r302, 16;\n"
    "  mov.b32 %f44, %r154;\n"
    "  and.b32    %r320, %r128, -65536;\n"
    "  or.b32    %r155, %r320, %r304;\n"
    "  mov.b32 %f45, %r155;\n"
    "  mul.f32   %f97, %f43, %f45;\n"
    "  fma.rn.f32   %f98, %f42, %f44, %f97;\n"
    "  shl.b32   %r156, %r237, 16;\n"
    "  mov.b32 %f46, %r156;\n"
    "  and.b32    %r157, %r237, -65536;\n"
    "  mov.b32 %f47, %r157;\n"
    "  shl.b32   %r158, %r307, 16;\n"
    "  mov.b32 %f48, %r158;\n"
    "  and.b32    %r321, %r132, -65536;\n"
    "  or.b32    %r159, %r321, %r309;\n"
    "  mov.b32 %f49, %r159;\n"
    "  mul.f32   %f99, %f47, %f49;\n"
    "  fma.rn.f32   %f100, %f46, %f48, %f99;\n"
    "  add.f32   %f101, %f98, %f100;\n"
    "  shl.b32   %r160, %r238, 16;\n"
    "  mov.b32 %f50, %r160;\n"
    "  and.b32    %r161, %r238, -65536;\n"
    "  mov.b32 %f51, %r161;\n"
    "  shl.b32   %r162, %r313, 16;\n"
    "  mov.b32 %f52, %r162;\n"
    "  and.b32    %r322, %r144, -65536;\n"
    "  or.b32    %r163, %r322, %r315;\n"
    "  mov.b32 %f53, %r163;\n"
    "  mul.f32   %f102, %f51, %f53;\n"
    "  fma.rn.f32   %f103, %f50, %f52, %f102;\n"
    "  add.f32   %f104, %f101, %f103;\n"
    "  shl.b32   %r164, %r239, 16;\n"
    "  mov.b32 %f54, %r164;\n"
    "  and.b32    %r165, %r239, -65536;\n"
    "  mov.b32 %f55, %r165;\n"
    "  shl.b32   %r166, %r318, 16;\n"
    "  mov.b32 %f56, %r166;\n"
    "  and.b32    %r323, %r148, -65536;\n"
    "  or.b32    %r167, %r323, %r319;\n"
    "  mov.b32 %f57, %r167;\n"
    "  mul.f32   %f105, %f55, %f57;\n"
    "  fma.rn.f32   %f106, %f54, %f56, %f105;\n"
    "  add.f32   %f107, %f104, %f106;\n"
    "  add.f32   %f108, %f96, %f107;\n"
    "  and.b32    %r175, %r22, 30583;\n"
    "  prmt.b32 %r168, %r185, %r186, %r175;\n"
    "  prmt.b32 %r172, %r189, %r190, %r175;\n"
    "  prmt.b32 %r176, %r172, %r168, %r195;\n"
    "  prmt.b32 %r180, %r172, %r168, %r199;\n"
    "  shl.b32   %r324, %r22, 12;\n"
    "  and.b32    %r325, %r324, 32768;\n"
    "  or.b32    %r326, %r176, %r325;\n"
    "  shl.b32   %r327, %r22, 24;\n"
    "  and.b32    %r328, %r327, -2147483648;\n"
    "  shl.b32   %r329, %r22, 4;\n"
    "  and.b32    %r330, %r329, 32768;\n"
    "  or.b32    %r331, %r180, %r330;\n"
    "  shl.b32   %r332, %r22, 16;\n"
    "  and.b32    %r333, %r332, -2147483648;\n"
    "  shr.u32   %r334, %r22, 16;\n"
    "  and.b32    %r191, %r334, 30583;\n"
    "  prmt.b32 %r184, %r185, %r186, %r191;\n"
    "  prmt.b32 %r188, %r189, %r190, %r191;\n"
    "  prmt.b32 %r192, %r188, %r184, %r195;\n"
    "  prmt.b32 %r196, %r188, %r184, %r199;\n"
    "  shr.u32   %r335, %r22, 4;\n"
    "  and.b32    %r336, %r335, 32768;\n"
    "  or.b32    %r337, %r192, %r336;\n"
    "  shl.b32   %r338, %r22, 8;\n"
    "  and.b32    %r339, %r338, -2147483648;\n"
    "  shr.u32   %r340, %r22, 12;\n"
    "  and.b32    %r341, %r340, 32768;\n"
    "  or.b32    %r342, %r196, %r341;\n"
    "  and.b32    %r343, %r22, -2147483648;\n"
    "  shl.b32   %r200, %r244, 16;\n"
    "  mov.b32 %f58, %r200;\n"
    "  and.b32    %r201, %r244, -65536;\n"
    "  mov.b32 %f59, %r201;\n"
    "  shl.b32   %r202, %r326, 16;\n"
    "  mov.b32 %f60, %r202;\n"
    "  and.b32    %r344, %r176, -65536;\n"
    "  or.b32    %r203, %r344, %r328;\n"
    "  mov.b32 %f61, %r203;\n"
    "  mul.f32   %f109, %f59, %f61;\n"
    "  fma.rn.f32   %f110, %f58, %f60, %f109;\n"
    "  shl.b32   %r204, %r245, 16;\n"
    "  mov.b32 %f62, %r204;\n"
    "  and.b32    %r205, %r245, -65536;\n"
    "  mov.b32 %f63, %r205;\n"
    "  shl.b32   %r206, %r331, 16;\n"
    "  mov.b32 %f64, %r206;\n"
    "  and.b32    %r345, %r180, -65536;\n"
    "  or.b32    %r207, %r345, %r333;\n"
    "  mov.b32 %f65, %r207;\n"
    "  mul.f32   %f111, %f63, %f65;\n"
    "  fma.rn.f32   %f112, %f62, %f64, %f111;\n"
    "  add.f32   %f113, %f110, %f112;\n"
    "  shl.b32   %r208, %r246, 16;\n"
    "  mov.b32 %f66, %r208;\n"
    "  and.b32    %r209, %r246, -65536;\n"
    "  mov.b32 %f67, %r209;\n"
    "  shl.b32   %r210, %r337, 16;\n"
    "  mov.b32 %f68, %r210;\n"
    "  and.b32    %r346, %r192, -65536;\n"
    "  or.b32    %r211, %r346, %r339;\n"
    "  mov.b32 %f69, %r211;\n"
    "  mul.f32   %f114, %f67, %f69;\n"
    "  fma.rn.f32   %f115, %f66, %f68, %f114;\n"
    "  add.f32   %f116, %f113, %f115;\n"
    "  shl.b32   %r212, %r247, 16;\n"
    "  mov.b32 %f70, %r212;\n"
    "  and.b32    %r213, %r247, -65536;\n"
    "  mov.b32 %f71, %r213;\n"
    "  shl.b32   %r214, %r342, 16;\n"
    "  mov.b32 %f72, %r214;\n"
    "  and.b32    %r347, %r196, -65536;\n"
    "  or.b32    %r215, %r347, %r343;\n"
    "  mov.b32 %f73, %r215;\n"
    "  mul.f32   %f117, %f71, %f73;\n"
    "  fma.rn.f32   %f118, %f70, %f72, %f117;\n"
    "  add.f32   %f119, %f116, %f118;\n"
    "  add.f32   %f120, %f108, %f119;\n"
    "  fma.rn.f32   %f134, %f9, %f120, %f134;\n"
    "  add.s64   %rd44, %rd44, 32;\n"
    "  add.s64   %rd43, %rd43, 512;\n"
    "  add.s64   %rd42, %rd42, 2048;\n"
    "  add.s32   %r358, %r358, 32;\n"
    "  setp.lt.u32   %p6, %r358, %r4;\n"
    "  @%p6 bra   $L__BB25_5;\n"
    "$L__BB25_6:\n"
    "  mov.u32   %r349, 16;\n"
    "  shfl.sync.bfly.b32 %f121, %f134, %r349, 0x1f, 0xffffffff;\n"
    "  add.f32   %f124, %f134, %f121;\n"
    "  mov.u32   %r350, 8;\n"
    "  shfl.sync.bfly.b32 %f123, %f124, %r350, 0x1f, 0xffffffff;\n"
    "  add.f32   %f126, %f124, %f123;\n"
    "  mov.u32   %r351, 4;\n"
    "  shfl.sync.bfly.b32 %f125, %f126, %r351, 0x1f, 0xffffffff;\n"
    "  add.f32   %f128, %f126, %f125;\n"
    "  mov.u32   %r352, 2;\n"
    "  shfl.sync.bfly.b32 %f127, %f128, %r352, 0x1f, 0xffffffff;\n"
    "  add.f32   %f130, %f128, %f127;\n"
    "  mov.u32   %r353, 1;\n"
    "  shfl.sync.bfly.b32 %f129, %f130, %r353, 0x1f, 0xffffffff;\n"
    "  add.f32   %f135, %f130, %f129;\n"
    "  setp.ne.s32   %p7, %r2, 0;\n"
    "  @%p7 bra   $L__BB25_10;\n"
    "  setp.eq.s64   %p8, %rd18, 0;\n"
    "  cvt.u64.u32   %rd34, %r10;\n"
    "  mul.lo.s64   %rd35, %rd6, %rd34;\n"
    "  add.s64   %rd14, %rd35, %rd1;\n"
    "  @%p8 bra   $L__BB25_9;\n"
    "  cvta.to.global.u64   %rd36, %rd18;\n"
    "  shl.b64   %rd37, %rd14, 1;\n"
    "  add.s64   %rd38, %rd36, %rd37;\n"
    "  ld.global.nc.u16   %rs3, [%rd38];\n"
    "  cvt.u32.u16   %r355, %rs3;\n"
    "  shl.b32   %r354, %r355, 16;\n"
    "  mov.b32 %f131, %r354;\n"
    "  add.f32   %f135, %f135, %f131;\n"
    "$L__BB25_9:\n"
    "  cvt.rn.bf16.f32 %rs4, %f135;\n"
    "  shl.b64   %rd40, %rd14, 1;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  st.global.u16   [%rd41], %rs4;\n"
    "$L__BB25_10:\n"
    "  cvt.u32.u64   %r356, %rd6;\n"
    "  add.s32   %r357, %r356, 1;\n"
    "  setp.lt.u32   %p9, %r357, %r9;\n"
    "  @%p9 bra   $L__BB25_3;\n"
    "$L__BB25_11:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_mxfp4_gemm_m16_bf16(\n"
    "  .param .u64 qs_mxfp4_gemm_m16_bf16_param_0,\n"
    "  .param .u64 qs_mxfp4_gemm_m16_bf16_param_1,\n"
    "  .param .u64 qs_mxfp4_gemm_m16_bf16_param_2,\n"
    "  .param .u64 qs_mxfp4_gemm_m16_bf16_param_3,\n"
    "  .param .u64 qs_mxfp4_gemm_m16_bf16_param_4,\n"
    "  .param .u32 qs_mxfp4_gemm_m16_bf16_param_5,\n"
    "  .param .u32 qs_mxfp4_gemm_m16_bf16_param_6,\n"
    "  .param .u32 qs_mxfp4_gemm_m16_bf16_param_7\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<28>;\n"
    "  .reg .b16   %rs<11>;\n"
    "  .reg .f32   %f<133>;\n"
    "  .reg .b32   %r<349>;\n"
    "  .reg .b64   %rd<51>;\n"
    "  .shared .align 2 .b8 _ZZ22qs_mxfp4_gemm_m16_bf16E2xs[2304];\n"
    "  ld.param.u64   %rd15, [qs_mxfp4_gemm_m16_bf16_param_0];\n"
    "  ld.param.u64   %rd16, [qs_mxfp4_gemm_m16_bf16_param_1];\n"
    "  ld.param.u64   %rd17, [qs_mxfp4_gemm_m16_bf16_param_2];\n"
    "  ld.param.u64   %rd18, [qs_mxfp4_gemm_m16_bf16_param_3];\n"
    "  ld.param.u64   %rd19, [qs_mxfp4_gemm_m16_bf16_param_4];\n"
    "  ld.param.u32   %r45, [qs_mxfp4_gemm_m16_bf16_param_5];\n"
    "  ld.param.u32   %r46, [qs_mxfp4_gemm_m16_bf16_param_6];\n"
    "  ld.param.u32   %r47, [qs_mxfp4_gemm_m16_bf16_param_7];\n"
    "  mov.u32 %r48, %tid.x;\n"
    "  and.b32    %r2, %r48, 31;\n"
    "  shr.u32   %r3, %r2, 2;\n"
    "  and.b32    %r4, %r48, 3;\n"
    "  mov.u32 %r49, %ctaid.x;\n"
    "  shl.b32   %r51, %r49, 5;\n"
    "  mov.u32 %r50, %ctaid.y;\n"
    "  shl.b32   %r5, %r50, 4;\n"
    "  shr.u32   %r52, %r48, 2;\n"
    "  and.b32    %r53, %r52, 1073741816;\n"
    "  add.s32   %r6, %r51, %r53;\n"
    "  or.b32    %r7, %r6, %r3;\n"
    "  setp.eq.s32   %p1, %r47, 0;\n"
    "  mov.f32   %f125, 0f00000000;\n"
    "  mov.f32   %f126, %f125;\n"
    "  mov.f32   %f127, %f125;\n"
    "  mov.f32   %f128, %f125;\n"
    "  @%p1 bra   $L__BB26_16;\n"
    "  shr.u32   %r55, %r2, 1;\n"
    "  and.b32    %r56, %r55, 8;\n"
    "  shl.b32   %r57, %r48, 3;\n"
    "  and.b32    %r8, %r57, 56;\n"
    "  shr.u32   %r58, %r48, 3;\n"
    "  add.s32   %r9, %r5, %r58;\n"
    "  mul.wide.u32   %rd1, %r9, %r47;\n"
    "  mad.lo.s32   %r59, %r58, 72, %r8;\n"
    "  shl.b32   %r60, %r59, 1;\n"
    "  mov.u32   %r61, _ZZ22qs_mxfp4_gemm_m16_bf16E2xs;\n"
    "  add.s32   %r10, %r61, %r60;\n"
    "  shr.u32   %r62, %r47, 1;\n"
    "  mul.wide.u32   %rd2, %r7, %r62;\n"
    "  cvt.u64.u32   %rd3, %r4;\n"
    "  shl.b32   %r11, %r4, 3;\n"
    "  or.b32    %r12, %r11, 4;\n"
    "  and.b32    %r63, %r48, 15;\n"
    "  mad.lo.s32   %r64, %r63, 72, %r56;\n"
    "  shr.u32   %r65, %r47, 5;\n"
    "  mul.wide.u32   %rd4, %r7, %r65;\n"
    "  mul.wide.u32   %rd20, %r64, 2;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r61;\n"
    "    cvta.shared.u64   %rd21, %tmp; }\n"
    "  add.s64   %rd5, %rd21, %rd20;\n"
    "  and.b32    %r13, %r48, 28;\n"
    "  or.b32    %r14, %r13, 1;\n"
    "  add.s64   %rd6, %rd5, 32;\n"
    "  or.b32    %r15, %r13, 2;\n"
    "  add.s64   %rd7, %rd5, 64;\n"
    "  or.b32    %r16, %r13, 3;\n"
    "  add.s64   %rd8, %rd5, 96;\n"
    "  cvta.to.global.u64   %rd9, %rd16;\n"
    "  cvta.to.global.u64   %rd10, %rd17;\n"
    "  mov.f32   %f128, 0f00000000;\n"
    "  mov.u32   %r54, 0;\n"
    "  cvta.to.global.u64   %rd24, %rd15;\n"
    "  shl.b64   %rd30, %rd3, 3;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd5; cvt.u32.u64 %r135, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd6; cvt.u32.u64 %r196, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd7; cvt.u32.u64 %r258, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd8; cvt.u32.u64 %r320, t; }\n"
    "  mov.u32   %r341, %r54;\n"
    "  mov.f32   %f127, %f128;\n"
    "  mov.f32   %f126, %f128;\n"
    "  mov.f32   %f125, %f128;\n"
    "$L__BB26_2:\n"
    "  setp.ge.u32   %p2, %r9, %r45;\n"
    "  mov.u32   %r342, %r54;\n"
    "  mov.u32   %r343, %r54;\n"
    "  mov.u32   %r344, %r54;\n"
    "  mov.u32   %r345, %r54;\n"
    "  @%p2 bra   $L__BB26_4;\n"
    "  add.s32   %r70, %r341, %r8;\n"
    "  cvt.u64.u32   %rd22, %r70;\n"
    "  add.s64   %rd23, %rd1, %rd22;\n"
    "  shl.b64   %rd25, %rd23, 1;\n"
    "  add.s64   %rd26, %rd24, %rd25;\n"
    "  ld.global.nc.v4.u32   {%r342, %r343, %r344, %r345}, [%rd26];\n"
    "$L__BB26_4:\n"
    "  mov.u32   %r348, 0;\n"
    "  st.shared.v4.u32   [%r10], {%r342, %r343, %r344, %r345};\n"
    "  bar.sync 0;\n"
    "  setp.ge.u32   %p3, %r7, %r46;\n"
    "  mov.u32   %r346, %r348;\n"
    "  mov.u32   %r347, %r348;\n"
    "  @%p3 bra   $L__BB26_7;\n"
    "  setp.ne.s32   %p4, %r4, 0;\n"
    "  shr.u32   %r79, %r341, 1;\n"
    "  cvt.u64.u32   %rd27, %r79;\n"
    "  add.s64   %rd28, %rd2, %rd27;\n"
    "  add.s64   %rd29, %rd9, %rd28;\n"
    "  add.s64   %rd31, %rd29, %rd30;\n"
    "  ld.global.nc.v2.u32   {%r346, %r347}, [%rd31];\n"
    "  @%p4 bra   $L__BB26_7;\n"
    "  shr.u32   %r82, %r341, 5;\n"
    "  cvt.u64.u32   %rd32, %r82;\n"
    "  add.s64   %rd33, %rd4, %rd32;\n"
    "  add.s64   %rd34, %rd10, %rd33;\n"
    "  ld.global.nc.u8   %rs1, [%rd34];\n"
    "  cvt.u32.u16   %r83, %rs1;\n"
    "  and.b32    %r84, %r83, 255;\n"
    "  ld.global.nc.u8   %rs2, [%rd34+1];\n"
    "  cvt.u32.u16   %r85, %rs2;\n"
    "  prmt.b32   %r348, %r85, %r84, 30212;\n"
    "$L__BB26_7:\n"
    "  shfl.sync.idx.b32 %r86, %r346, %r13, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r89, %r347, %r13, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r116, %r86, %r11;\n"
    "  and.b32    %r99, %r116, 119;\n"
    "  mov.u32   %r105, 1061109504;\n"
    "  mov.u32   %r106, 1077952576;\n"
    "  prmt.b32 %r92, %r105, %r106, %r99;\n"
    "  mov.u32   %r109, -1065353216;\n"
    "  mov.u32   %r110, -1065336832;\n"
    "  prmt.b32 %r96, %r109, %r110, %r99;\n"
    "  mov.u32   %r115, 20800;\n"
    "  prmt.b32 %r100, %r96, %r92, %r115;\n"
    "  shl.b32   %r117, %r116, 12;\n"
    "  and.b32    %r118, %r117, 32768;\n"
    "  shl.b32   %r119, %r116, 24;\n"
    "  and.b32    %r120, %r119, -2147483648;\n"
    "  or.b32    %r121, %r120, %r118;\n"
    "  or.b32    %r32, %r121, %r100;\n"
    "  shr.u32   %r122, %r89, %r11;\n"
    "  and.b32    %r111, %r122, 119;\n"
    "  prmt.b32 %r104, %r105, %r106, %r111;\n"
    "  prmt.b32 %r108, %r109, %r110, %r111;\n"
    "  prmt.b32 %r112, %r108, %r104, %r115;\n"
    "  shl.b32   %r123, %r122, 12;\n"
    "  and.b32    %r124, %r123, 32768;\n"
    "  shl.b32   %r125, %r122, 24;\n"
    "  and.b32    %r126, %r125, -2147483648;\n"
    "  or.b32    %r127, %r126, %r124;\n"
    "  or.b32    %r33, %r127, %r112;\n"
    "  setp.ne.s32   %p5, %r4, 0;\n"
    "  mov.f32   %f122, 0f00000000;\n"
    "  mov.f32   %f121, %f122;\n"
    "  @%p5 bra   $L__BB26_9;\n"
    "  and.b32    %r129, %r348, 255;\n"
    "  setp.eq.s32   %p6, %r129, 0;\n"
    "  setp.eq.s32   %p7, %r129, 255;\n"
    "  shl.b32   %r130, %r348, 23;\n"
    "  and.b32    %r131, %r130, 2139095040;\n"
    "  selp.b32   %r132, 2143289344, %r131, %p7;\n"
    "  selp.b32   %r128, 4194304, %r132, %p6;\n"
    "  mov.b32 %f121, %r128;\n"
    "$L__BB26_9:\n"
    "  shfl.sync.idx.b32 %f51, %f121, %r11, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f53, %f121, %r12, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r136, %r137, %r138, %r139}, [%r135];\n"
    "  mov.f32   %f55, %f122;\n"
    "  mov.f32   %f56, %f122;\n"
    "  mov.f32   %f57, %f122;\n"
    "  mov.f32   %f58, %f122;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f55, %f56, %f57, %f58}, {%r136, %r137, %r138, %r139}, {%r32, %r33}, {%f55, %f56, %f57, %f58};\n"
    "  fma.rn.f32   %f7, %f51, %f55, %f125;\n"
    "  fma.rn.f32   %f8, %f53, %f56, %f126;\n"
    "  fma.rn.f32   %f9, %f51, %f57, %f127;\n"
    "  fma.rn.f32   %f10, %f53, %f58, %f128;\n"
    "  shfl.sync.idx.b32 %r147, %r346, %r14, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r150, %r347, %r14, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r177, %r147, %r11;\n"
    "  and.b32    %r160, %r177, 119;\n"
    "  prmt.b32 %r153, %r105, %r106, %r160;\n"
    "  prmt.b32 %r157, %r109, %r110, %r160;\n"
    "  prmt.b32 %r161, %r157, %r153, %r115;\n"
    "  shl.b32   %r178, %r177, 12;\n"
    "  and.b32    %r179, %r178, 32768;\n"
    "  shl.b32   %r180, %r177, 24;\n"
    "  and.b32    %r181, %r180, -2147483648;\n"
    "  or.b32    %r182, %r181, %r179;\n"
    "  or.b32    %r34, %r182, %r161;\n"
    "  shr.u32   %r183, %r150, %r11;\n"
    "  and.b32    %r172, %r183, 119;\n"
    "  prmt.b32 %r165, %r105, %r106, %r172;\n"
    "  prmt.b32 %r169, %r109, %r110, %r172;\n"
    "  prmt.b32 %r173, %r169, %r165, %r115;\n"
    "  shl.b32   %r184, %r183, 12;\n"
    "  and.b32    %r185, %r184, 32768;\n"
    "  shl.b32   %r186, %r183, 24;\n"
    "  and.b32    %r187, %r186, -2147483648;\n"
    "  or.b32    %r188, %r187, %r185;\n"
    "  or.b32    %r35, %r188, %r173;\n"
    "  @%p5 bra   $L__BB26_11;\n"
    "  and.b32    %r190, %r348, 255;\n"
    "  setp.eq.s32   %p9, %r190, 0;\n"
    "  setp.eq.s32   %p10, %r190, 255;\n"
    "  shl.b32   %r191, %r348, 23;\n"
    "  and.b32    %r192, %r191, 2139095040;\n"
    "  selp.b32   %r193, 2143289344, %r192, %p10;\n"
    "  selp.b32   %r189, 4194304, %r193, %p9;\n"
    "  mov.b32 %f122, %r189;\n"
    "$L__BB26_11:\n"
    "  shfl.sync.idx.b32 %f65, %f122, %r11, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f67, %f122, %r12, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r197, %r198, %r199, %r200}, [%r196];\n"
    "  mov.f32   %f124, 0f00000000;\n"
    "  mov.f32   %f69, %f124;\n"
    "  mov.f32   %f70, %f124;\n"
    "  mov.f32   %f71, %f124;\n"
    "  mov.f32   %f72, %f124;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f69, %f70, %f71, %f72}, {%r197, %r198, %r199, %r200}, {%r34, %r35}, {%f69, %f70, %f71, %f72};\n"
    "  fma.rn.f32   %f13, %f65, %f69, %f7;\n"
    "  fma.rn.f32   %f14, %f67, %f70, %f8;\n"
    "  fma.rn.f32   %f15, %f65, %f71, %f9;\n"
    "  fma.rn.f32   %f16, %f67, %f72, %f10;\n"
    "  shfl.sync.idx.b32 %r208, %r346, %r15, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r211, %r347, %r15, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r238, %r208, %r11;\n"
    "  and.b32    %r221, %r238, 119;\n"
    "  mov.u32   %r227, 1061109504;\n"
    "  mov.u32   %r228, 1077952576;\n"
    "  prmt.b32 %r214, %r227, %r228, %r221;\n"
    "  mov.u32   %r231, -1065353216;\n"
    "  mov.u32   %r232, -1065336832;\n"
    "  prmt.b32 %r218, %r231, %r232, %r221;\n"
    "  mov.u32   %r237, 20800;\n"
    "  prmt.b32 %r222, %r218, %r214, %r237;\n"
    "  shl.b32   %r239, %r238, 12;\n"
    "  and.b32    %r240, %r239, 32768;\n"
    "  shl.b32   %r241, %r238, 24;\n"
    "  and.b32    %r242, %r241, -2147483648;\n"
    "  or.b32    %r243, %r242, %r240;\n"
    "  or.b32    %r36, %r243, %r222;\n"
    "  shr.u32   %r244, %r211, %r11;\n"
    "  and.b32    %r233, %r244, 119;\n"
    "  prmt.b32 %r226, %r227, %r228, %r233;\n"
    "  prmt.b32 %r230, %r231, %r232, %r233;\n"
    "  prmt.b32 %r234, %r230, %r226, %r237;\n"
    "  shl.b32   %r245, %r244, 12;\n"
    "  and.b32    %r246, %r245, 32768;\n"
    "  shl.b32   %r247, %r244, 24;\n"
    "  and.b32    %r248, %r247, -2147483648;\n"
    "  or.b32    %r249, %r248, %r246;\n"
    "  or.b32    %r37, %r249, %r234;\n"
    "  mov.f32   %f123, %f124;\n"
    "  @%p5 bra   $L__BB26_13;\n"
    "  shr.u32   %r251, %r348, 8;\n"
    "  and.b32    %r252, %r251, 255;\n"
    "  setp.eq.s32   %p12, %r252, 0;\n"
    "  setp.eq.s32   %p13, %r252, 255;\n"
    "  shl.b32   %r253, %r348, 15;\n"
    "  and.b32    %r254, %r253, 2139095040;\n"
    "  selp.b32   %r255, 2143289344, %r254, %p13;\n"
    "  selp.b32   %r250, 4194304, %r255, %p12;\n"
    "  mov.b32 %f123, %r250;\n"
    "$L__BB26_13:\n"
    "  shfl.sync.idx.b32 %f79, %f123, %r11, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f81, %f123, %r12, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r259, %r260, %r261, %r262}, [%r258];\n"
    "  mov.f32   %f83, %f124;\n"
    "  mov.f32   %f84, %f124;\n"
    "  mov.f32   %f85, %f124;\n"
    "  mov.f32   %f86, %f124;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f83, %f84, %f85, %f86}, {%r259, %r260, %r261, %r262}, {%r36, %r37}, {%f83, %f84, %f85, %f86};\n"
    "  fma.rn.f32   %f19, %f79, %f83, %f13;\n"
    "  fma.rn.f32   %f20, %f81, %f84, %f14;\n"
    "  fma.rn.f32   %f21, %f79, %f85, %f15;\n"
    "  fma.rn.f32   %f22, %f81, %f86, %f16;\n"
    "  shfl.sync.idx.b32 %r270, %r346, %r16, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r273, %r347, %r16, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r300, %r270, %r11;\n"
    "  and.b32    %r283, %r300, 119;\n"
    "  prmt.b32 %r276, %r227, %r228, %r283;\n"
    "  prmt.b32 %r280, %r231, %r232, %r283;\n"
    "  prmt.b32 %r284, %r280, %r276, %r237;\n"
    "  shl.b32   %r301, %r300, 12;\n"
    "  and.b32    %r302, %r301, 32768;\n"
    "  shl.b32   %r303, %r300, 24;\n"
    "  and.b32    %r304, %r303, -2147483648;\n"
    "  or.b32    %r305, %r304, %r302;\n"
    "  or.b32    %r38, %r305, %r284;\n"
    "  shr.u32   %r306, %r273, %r11;\n"
    "  and.b32    %r295, %r306, 119;\n"
    "  prmt.b32 %r288, %r227, %r228, %r295;\n"
    "  prmt.b32 %r292, %r231, %r232, %r295;\n"
    "  prmt.b32 %r296, %r292, %r288, %r237;\n"
    "  shl.b32   %r307, %r306, 12;\n"
    "  and.b32    %r308, %r307, 32768;\n"
    "  shl.b32   %r309, %r306, 24;\n"
    "  and.b32    %r310, %r309, -2147483648;\n"
    "  or.b32    %r311, %r310, %r308;\n"
    "  or.b32    %r39, %r311, %r296;\n"
    "  @%p5 bra   $L__BB26_15;\n"
    "  shr.u32   %r313, %r348, 8;\n"
    "  and.b32    %r314, %r313, 255;\n"
    "  setp.eq.s32   %p15, %r314, 0;\n"
    "  setp.eq.s32   %p16, %r314, 255;\n"
    "  shl.b32   %r315, %r348, 15;\n"
    "  and.b32    %r316, %r315, 2139095040;\n"
    "  selp.b32   %r317, 2143289344, %r316, %p16;\n"
    "  selp.b32   %r312, 4194304, %r317, %p15;\n"
    "  mov.b32 %f124, %r312;\n"
    "$L__BB26_15:\n"
    "  shfl.sync.idx.b32 %f93, %f124, %r11, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f95, %f124, %r12, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r321, %r322, %r323, %r324}, [%r320];\n"
    "  mov.f32   %f97, 0f00000000;\n"
    "  mov.f32   %f98, %f97;\n"
    "  mov.f32   %f99, %f97;\n"
    "  mov.f32   %f100, %f97;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f97, %f98, %f99, %f100}, {%r321, %r322, %r323, %r324}, {%r38, %r39}, {%f97, %f98, %f99, %f100};\n"
    "  fma.rn.f32   %f125, %f93, %f97, %f19;\n"
    "  fma.rn.f32   %f126, %f95, %f98, %f20;\n"
    "  fma.rn.f32   %f127, %f93, %f99, %f21;\n"
    "  fma.rn.f32   %f128, %f95, %f100, %f22;\n"
    "  bar.sync 0;\n"
    "  add.s32   %r341, %r341, 64;\n"
    "  setp.lt.u32   %p17, %r341, %r47;\n"
    "  @%p17 bra   $L__BB26_2;\n"
    "$L__BB26_16:\n"
    "  shl.b32   %r332, %r4, 1;\n"
    "  add.s32   %r41, %r6, %r332;\n"
    "  add.s32   %r42, %r41, 1;\n"
    "  add.s32   %r43, %r5, %r3;\n"
    "  add.s32   %r44, %r43, 8;\n"
    "  setp.ge.u32   %p18, %r43, %r45;\n"
    "  @%p18 bra   $L__BB26_25;\n"
    "  setp.ge.u32   %p19, %r41, %r46;\n"
    "  mul.wide.u32   %rd39, %r43, %r46;\n"
    "  cvt.u64.u32   %rd40, %r41;\n"
    "  add.s64   %rd41, %rd39, %rd40;\n"
    "  cvta.to.global.u64   %rd42, %rd18;\n"
    "  shl.b64   %rd43, %rd41, 1;\n"
    "  add.s64   %rd11, %rd42, %rd43;\n"
    "  cvta.to.global.u64   %rd44, %rd19;\n"
    "  add.s64   %rd12, %rd44, %rd43;\n"
    "  @%p19 bra   $L__BB26_21;\n"
    "  setp.eq.s64   %p20, %rd18, 0;\n"
    "  mov.f32   %f129, 0f00000000;\n"
    "  @%p20 bra   $L__BB26_20;\n"
    "  ld.global.nc.u16   %rs3, [%rd11];\n"
    "  cvt.u32.u16   %r334, %rs3;\n"
    "  shl.b32   %r333, %r334, 16;\n"
    "  mov.b32 %f129, %r333;\n"
    "$L__BB26_20:\n"
    "  add.f32   %f107, %f125, %f129;\n"
    "  cvt.rn.bf16.f32 %rs4, %f107;\n"
    "  st.global.u16   [%rd12], %rs4;\n"
    "$L__BB26_21:\n"
    "  setp.ge.u32   %p21, %r42, %r46;\n"
    "  @%p21 bra   $L__BB26_25;\n"
    "  setp.eq.s64   %p22, %rd18, 0;\n"
    "  mov.f32   %f130, 0f00000000;\n"
    "  @%p22 bra   $L__BB26_24;\n"
    "  ld.global.nc.u16   %rs5, [%rd11+2];\n"
    "  cvt.u32.u16   %r336, %rs5;\n"
    "  shl.b32   %r335, %r336, 16;\n"
    "  mov.b32 %f130, %r335;\n"
    "$L__BB26_24:\n"
    "  add.f32   %f110, %f126, %f130;\n"
    "  cvt.rn.bf16.f32 %rs6, %f110;\n"
    "  st.global.u16   [%rd12+2], %rs6;\n"
    "$L__BB26_25:\n"
    "  setp.ge.u32   %p23, %r44, %r45;\n"
    "  @%p23 bra   $L__BB26_34;\n"
    "  setp.ge.u32   %p24, %r41, %r46;\n"
    "  mul.wide.u32   %rd45, %r44, %r46;\n"
    "  cvt.u64.u32   %rd46, %r41;\n"
    "  add.s64   %rd47, %rd45, %rd46;\n"
    "  cvta.to.global.u64   %rd48, %rd18;\n"
    "  shl.b64   %rd49, %rd47, 1;\n"
    "  add.s64   %rd13, %rd48, %rd49;\n"
    "  cvta.to.global.u64   %rd50, %rd19;\n"
    "  add.s64   %rd14, %rd50, %rd49;\n"
    "  @%p24 bra   $L__BB26_30;\n"
    "  setp.eq.s64   %p25, %rd18, 0;\n"
    "  mov.f32   %f131, 0f00000000;\n"
    "  @%p25 bra   $L__BB26_29;\n"
    "  ld.global.nc.u16   %rs7, [%rd13];\n"
    "  cvt.u32.u16   %r338, %rs7;\n"
    "  shl.b32   %r337, %r338, 16;\n"
    "  mov.b32 %f131, %r337;\n"
    "$L__BB26_29:\n"
    "  add.f32   %f113, %f127, %f131;\n"
    "  cvt.rn.bf16.f32 %rs8, %f113;\n"
    "  st.global.u16   [%rd14], %rs8;\n"
    "$L__BB26_30:\n"
    "  setp.ge.u32   %p26, %r42, %r46;\n"
    "  @%p26 bra   $L__BB26_34;\n"
    "  setp.eq.s64   %p27, %rd18, 0;\n"
    "  mov.f32   %f132, 0f00000000;\n"
    "  @%p27 bra   $L__BB26_33;\n"
    "  ld.global.nc.u16   %rs9, [%rd13+2];\n"
    "  cvt.u32.u16   %r340, %rs9;\n"
    "  shl.b32   %r339, %r340, 16;\n"
    "  mov.b32 %f132, %r339;\n"
    "$L__BB26_33:\n"
    "  add.f32   %f116, %f128, %f132;\n"
    "  cvt.rn.bf16.f32 %rs10, %f116;\n"
    "  st.global.u16   [%rd14+2], %rs10;\n"
    "$L__BB26_34:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_mxfp4_gemm_m32_bf16(\n"
    "  .param .u64 qs_mxfp4_gemm_m32_bf16_param_0,\n"
    "  .param .u64 qs_mxfp4_gemm_m32_bf16_param_1,\n"
    "  .param .u64 qs_mxfp4_gemm_m32_bf16_param_2,\n"
    "  .param .u64 qs_mxfp4_gemm_m32_bf16_param_3,\n"
    "  .param .u64 qs_mxfp4_gemm_m32_bf16_param_4,\n"
    "  .param .u32 qs_mxfp4_gemm_m32_bf16_param_5,\n"
    "  .param .u32 qs_mxfp4_gemm_m32_bf16_param_6,\n"
    "  .param .u32 qs_mxfp4_gemm_m32_bf16_param_7\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<50>;\n"
    "  .reg .b16   %rs<27>;\n"
    "  .reg .f32   %f<253>;\n"
    "  .reg .b32   %r<452>;\n"
    "  .reg .b64   %rd<159>;\n"
    "  .shared .align 2 .b8 _ZZ22qs_mxfp4_gemm_m32_bf16E2xs[4608];\n"
    "  ld.param.u64   %rd32, [qs_mxfp4_gemm_m32_bf16_param_0];\n"
    "  ld.param.u64   %rd33, [qs_mxfp4_gemm_m32_bf16_param_1];\n"
    "  ld.param.u64   %rd34, [qs_mxfp4_gemm_m32_bf16_param_2];\n"
    "  ld.param.u64   %rd35, [qs_mxfp4_gemm_m32_bf16_param_3];\n"
    "  ld.param.u64   %rd36, [qs_mxfp4_gemm_m32_bf16_param_4];\n"
    "  ld.param.u32   %r55, [qs_mxfp4_gemm_m32_bf16_param_5];\n"
    "  ld.param.u32   %r56, [qs_mxfp4_gemm_m32_bf16_param_6];\n"
    "  ld.param.u32   %r57, [qs_mxfp4_gemm_m32_bf16_param_7];\n"
    "  mov.u32 %r58, %tid.x;\n"
    "  and.b32    %r2, %r58, 31;\n"
    "  shr.u32   %r3, %r2, 2;\n"
    "  and.b32    %r4, %r58, 3;\n"
    "  mov.u32 %r59, %ctaid.x;\n"
    "  shl.b32   %r61, %r59, 5;\n"
    "  mov.u32 %r60, %ctaid.y;\n"
    "  shl.b32   %r5, %r60, 5;\n"
    "  shr.u32   %r62, %r58, 2;\n"
    "  and.b32    %r63, %r62, 1073741816;\n"
    "  add.s32   %r6, %r61, %r63;\n"
    "  setp.eq.s32   %p2, %r57, 0;\n"
    "  mov.f32   %f233, 0f00000000;\n"
    "  mov.f32   %f234, %f233;\n"
    "  mov.f32   %f235, %f233;\n"
    "  mov.f32   %f236, %f233;\n"
    "  mov.f32   %f237, %f233;\n"
    "  mov.f32   %f238, %f233;\n"
    "  mov.f32   %f239, %f233;\n"
    "  mov.f32   %f240, %f233;\n"
    "  @%p2 bra   $L__BB27_18;\n"
    "  and.b32    %r65, %r58, 15;\n"
    "  shr.u32   %r66, %r2, 1;\n"
    "  and.b32    %r67, %r66, 8;\n"
    "  shr.u32   %r68, %r57, 1;\n"
    "  add.s32   %r69, %r6, %r3;\n"
    "  mul.wide.u32   %rd1, %r69, %r68;\n"
    "  shl.b32   %r7, %r4, 3;\n"
    "  or.b32    %r8, %r7, 4;\n"
    "  cvt.u64.u32   %rd37, %r67;\n"
    "  shr.u32   %r70, %r57, 5;\n"
    "  mul.wide.u32   %rd2, %r69, %r70;\n"
    "  mul.lo.s32   %r71, %r65, 72;\n"
    "  cvt.u64.u32   %rd38, %r71;\n"
    "  mov.u32   %r72, _ZZ22qs_mxfp4_gemm_m32_bf16E2xs;\n"
    "  { .reg .b64 %tmp;\n"
    "    cvt.u64.u32   %tmp, %r72;\n"
    "    cvta.shared.u64   %rd39, %tmp; }\n"
    "  add.s64   %rd40, %rd38, %rd37;\n"
    "  shl.b64   %rd41, %rd40, 1;\n"
    "  add.s64   %rd6, %rd39, %rd41;\n"
    "  add.s64   %rd3, %rd6, 96;\n"
    "  shl.b32   %r73, %r58, 3;\n"
    "  and.b32    %r9, %r73, 56;\n"
    "  shr.u32   %r74, %r58, 3;\n"
    "  add.s32   %r10, %r74, %r5;\n"
    "  mul.wide.u32   %rd4, %r10, %r57;\n"
    "  mad.lo.s32   %r75, %r74, 72, %r9;\n"
    "  shl.b32   %r76, %r75, 1;\n"
    "  add.s32   %r11, %r72, %r76;\n"
    "  add.s32   %r77, %r58, 128;\n"
    "  shr.u32   %r78, %r77, 3;\n"
    "  add.s32   %r12, %r78, %r5;\n"
    "  mul.wide.u32   %rd5, %r12, %r57;\n"
    "  mad.lo.s32   %r79, %r78, 72, %r9;\n"
    "  shl.b32   %r80, %r79, 1;\n"
    "  add.s32   %r13, %r72, %r80;\n"
    "  add.s32   %r81, %r71, 1152;\n"
    "  add.s32   %r82, %r67, %r81;\n"
    "  mul.wide.u32   %rd42, %r82, 2;\n"
    "  add.s64   %rd7, %rd39, %rd42;\n"
    "  add.s64   %rd8, %rd6, 32;\n"
    "  cvt.u64.u32   %rd43, %r81;\n"
    "  add.s64   %rd44, %rd43, %rd37;\n"
    "  shl.b64   %rd45, %rd44, 1;\n"
    "  add.s64   %rd46, %rd39, %rd45;\n"
    "  add.s64   %rd9, %rd46, 32;\n"
    "  and.b32    %r14, %r58, 28;\n"
    "  or.b32    %r15, %r14, 2;\n"
    "  add.s64   %rd10, %rd6, 64;\n"
    "  add.s64   %rd11, %rd46, 64;\n"
    "  or.b32    %r16, %r14, 3;\n"
    "  add.s64   %rd12, %rd46, 96;\n"
    "  mov.u32   %r64, 0;\n"
    "  mov.f32   %f233, 0f00000000;\n"
    "  cvta.to.global.u64   %rd59, %rd33;\n"
    "  cvta.to.global.u64   %rd65, %rd34;\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd6; cvt.u32.u64 %r162, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd7; cvt.u32.u64 %r174, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd8; cvt.u32.u64 %r235, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd9; cvt.u32.u64 %r247, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd10; cvt.u32.u64 %r309, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd11; cvt.u32.u64 %r321, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd3; cvt.u32.u64 %r383, t; }\n"
    "  { .reg .u64 t; cvta.to.shared.u64 t, %rd12; cvt.u32.u64 %r395, t; }\n"
    "  mov.u32   %r440, %r64;\n"
    "$L__BB27_2:\n"
    "  setp.ge.u32   %p3, %r10, %r55;\n"
    "  mov.u32   %r441, %r64;\n"
    "  mov.u32   %r442, %r64;\n"
    "  mov.u32   %r443, %r64;\n"
    "  mov.u32   %r444, %r64;\n"
    "  @%p3 bra   $L__BB27_4;\n"
    "  add.s32   %r87, %r9, %r440;\n"
    "  cvt.u64.u32   %rd47, %r87;\n"
    "  add.s64   %rd48, %rd4, %rd47;\n"
    "  cvta.to.global.u64   %rd49, %rd32;\n"
    "  shl.b64   %rd50, %rd48, 1;\n"
    "  add.s64   %rd51, %rd49, %rd50;\n"
    "  ld.global.nc.v4.u32   {%r441, %r442, %r443, %r444}, [%rd51];\n"
    "$L__BB27_4:\n"
    "  st.shared.v4.u32   [%r11], {%r441, %r442, %r443, %r444};\n"
    "  setp.ge.u32   %p4, %r12, %r55;\n"
    "  mov.u32   %r451, 0;\n"
    "  mov.u32   %r445, %r451;\n"
    "  mov.u32   %r446, %r451;\n"
    "  mov.u32   %r447, %r451;\n"
    "  mov.u32   %r448, %r451;\n"
    "  @%p4 bra   $L__BB27_6;\n"
    "  add.s32   %r96, %r9, %r440;\n"
    "  cvt.u64.u32   %rd52, %r96;\n"
    "  add.s64   %rd53, %rd5, %rd52;\n"
    "  cvta.to.global.u64   %rd54, %rd32;\n"
    "  shl.b64   %rd55, %rd53, 1;\n"
    "  add.s64   %rd56, %rd54, %rd55;\n"
    "  ld.global.nc.v4.u32   {%r445, %r446, %r447, %r448}, [%rd56];\n"
    "$L__BB27_6:\n"
    "  setp.ge.u32   %p5, %r69, %r56;\n"
    "  st.shared.v4.u32   [%r13], {%r445, %r446, %r447, %r448};\n"
    "  bar.sync 0;\n"
    "  mov.u32   %r449, %r451;\n"
    "  mov.u32   %r450, %r451;\n"
    "  @%p5 bra   $L__BB27_9;\n"
    "  setp.ne.s32   %p6, %r4, 0;\n"
    "  shr.u32   %r106, %r440, 1;\n"
    "  cvt.u64.u32   %rd57, %r106;\n"
    "  add.s64   %rd58, %rd1, %rd57;\n"
    "  add.s64   %rd60, %rd59, %rd58;\n"
    "  mul.wide.u32   %rd61, %r4, 8;\n"
    "  add.s64   %rd62, %rd60, %rd61;\n"
    "  ld.global.nc.v2.u32   {%r449, %r450}, [%rd62];\n"
    "  @%p6 bra   $L__BB27_9;\n"
    "  shr.u32   %r109, %r440, 5;\n"
    "  cvt.u64.u32   %rd63, %r109;\n"
    "  add.s64   %rd64, %rd2, %rd63;\n"
    "  add.s64   %rd66, %rd65, %rd64;\n"
    "  ld.global.nc.u8   %rs1, [%rd66];\n"
    "  cvt.u32.u16   %r110, %rs1;\n"
    "  and.b32    %r111, %r110, 255;\n"
    "  ld.global.nc.u8   %rs2, [%rd66+1];\n"
    "  cvt.u32.u16   %r112, %rs2;\n"
    "  prmt.b32   %r451, %r112, %r111, 30212;\n"
    "$L__BB27_9:\n"
    "  shfl.sync.idx.b32 %r113, %r449, %r14, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r116, %r450, %r14, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r143, %r113, %r7;\n"
    "  and.b32    %r126, %r143, 119;\n"
    "  mov.u32   %r132, 1061109504;\n"
    "  mov.u32   %r133, 1077952576;\n"
    "  prmt.b32 %r119, %r132, %r133, %r126;\n"
    "  mov.u32   %r136, -1065353216;\n"
    "  mov.u32   %r137, -1065336832;\n"
    "  prmt.b32 %r123, %r136, %r137, %r126;\n"
    "  mov.u32   %r142, 20800;\n"
    "  prmt.b32 %r127, %r123, %r119, %r142;\n"
    "  shl.b32   %r144, %r143, 12;\n"
    "  and.b32    %r145, %r144, 32768;\n"
    "  shl.b32   %r146, %r143, 24;\n"
    "  and.b32    %r147, %r146, -2147483648;\n"
    "  or.b32    %r148, %r147, %r145;\n"
    "  or.b32    %r40, %r148, %r127;\n"
    "  shr.u32   %r149, %r116, %r7;\n"
    "  and.b32    %r138, %r149, 119;\n"
    "  prmt.b32 %r131, %r132, %r133, %r138;\n"
    "  prmt.b32 %r135, %r136, %r137, %r138;\n"
    "  prmt.b32 %r139, %r135, %r131, %r142;\n"
    "  shl.b32   %r150, %r149, 12;\n"
    "  and.b32    %r151, %r150, 32768;\n"
    "  shl.b32   %r152, %r149, 24;\n"
    "  and.b32    %r153, %r152, -2147483648;\n"
    "  or.b32    %r154, %r153, %r151;\n"
    "  or.b32    %r41, %r154, %r139;\n"
    "  setp.ne.s32   %p7, %r4, 0;\n"
    "  mov.f32   %f230, 0f00000000;\n"
    "  mov.f32   %f229, %f230;\n"
    "  @%p7 bra   $L__BB27_11;\n"
    "  and.b32    %r156, %r451, 255;\n"
    "  setp.eq.s32   %p8, %r156, 0;\n"
    "  setp.eq.s32   %p9, %r156, 255;\n"
    "  shl.b32   %r157, %r451, 23;\n"
    "  and.b32    %r158, %r157, 2139095040;\n"
    "  selp.b32   %r159, 2143289344, %r158, %p9;\n"
    "  selp.b32   %r155, 4194304, %r159, %p8;\n"
    "  mov.b32 %f229, %r155;\n"
    "$L__BB27_11:\n"
    "  shfl.sync.idx.b32 %f99, %f229, %r7, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f101, %f229, %r8, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r163, %r164, %r165, %r166}, [%r162];\n"
    "  mov.f32   %f103, %f230;\n"
    "  mov.f32   %f104, %f230;\n"
    "  mov.f32   %f105, %f230;\n"
    "  mov.f32   %f106, %f230;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f103, %f104, %f105, %f106}, {%r163, %r164, %r165, %r166}, {%r40, %r41}, {%f103, %f104, %f105, %f106};\n"
    "  fma.rn.f32   %f11, %f99, %f103, %f240;\n"
    "  fma.rn.f32   %f12, %f101, %f104, %f239;\n"
    "  fma.rn.f32   %f13, %f99, %f105, %f238;\n"
    "  fma.rn.f32   %f14, %f101, %f106, %f237;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r175, %r176, %r177, %r178}, [%r174];\n"
    "  mov.f32   %f111, %f230;\n"
    "  mov.f32   %f112, %f230;\n"
    "  mov.f32   %f113, %f230;\n"
    "  mov.f32   %f114, %f230;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f111, %f112, %f113, %f114}, {%r175, %r176, %r177, %r178}, {%r40, %r41}, {%f111, %f112, %f113, %f114};\n"
    "  fma.rn.f32   %f15, %f99, %f111, %f236;\n"
    "  fma.rn.f32   %f16, %f101, %f112, %f235;\n"
    "  fma.rn.f32   %f17, %f99, %f113, %f234;\n"
    "  fma.rn.f32   %f18, %f101, %f114, %f233;\n"
    "  or.b32    %r191, %r14, 1;\n"
    "  shfl.sync.idx.b32 %r186, %r449, %r191, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r189, %r450, %r191, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r216, %r186, %r7;\n"
    "  and.b32    %r199, %r216, 119;\n"
    "  prmt.b32 %r192, %r132, %r133, %r199;\n"
    "  prmt.b32 %r196, %r136, %r137, %r199;\n"
    "  prmt.b32 %r200, %r196, %r192, %r142;\n"
    "  shl.b32   %r217, %r216, 12;\n"
    "  and.b32    %r218, %r217, 32768;\n"
    "  shl.b32   %r219, %r216, 24;\n"
    "  and.b32    %r220, %r219, -2147483648;\n"
    "  or.b32    %r221, %r220, %r218;\n"
    "  or.b32    %r42, %r221, %r200;\n"
    "  shr.u32   %r222, %r189, %r7;\n"
    "  and.b32    %r211, %r222, 119;\n"
    "  prmt.b32 %r204, %r132, %r133, %r211;\n"
    "  prmt.b32 %r208, %r136, %r137, %r211;\n"
    "  prmt.b32 %r212, %r208, %r204, %r142;\n"
    "  shl.b32   %r223, %r222, 12;\n"
    "  and.b32    %r224, %r223, 32768;\n"
    "  shl.b32   %r225, %r222, 24;\n"
    "  and.b32    %r226, %r225, -2147483648;\n"
    "  or.b32    %r227, %r226, %r224;\n"
    "  or.b32    %r43, %r227, %r212;\n"
    "  @%p7 bra   $L__BB27_13;\n"
    "  and.b32    %r229, %r451, 255;\n"
    "  setp.eq.s32   %p11, %r229, 0;\n"
    "  setp.eq.s32   %p12, %r229, 255;\n"
    "  shl.b32   %r230, %r451, 23;\n"
    "  and.b32    %r231, %r230, 2139095040;\n"
    "  selp.b32   %r232, 2143289344, %r231, %p12;\n"
    "  selp.b32   %r228, 4194304, %r232, %p11;\n"
    "  mov.b32 %f230, %r228;\n"
    "$L__BB27_13:\n"
    "  shfl.sync.idx.b32 %f121, %f230, %r7, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f123, %f230, %r8, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r236, %r237, %r238, %r239}, [%r235];\n"
    "  mov.f32   %f232, 0f00000000;\n"
    "  mov.f32   %f125, %f232;\n"
    "  mov.f32   %f126, %f232;\n"
    "  mov.f32   %f127, %f232;\n"
    "  mov.f32   %f128, %f232;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f125, %f126, %f127, %f128}, {%r236, %r237, %r238, %r239}, {%r42, %r43}, {%f125, %f126, %f127, %f128};\n"
    "  fma.rn.f32   %f21, %f121, %f125, %f11;\n"
    "  fma.rn.f32   %f22, %f123, %f126, %f12;\n"
    "  fma.rn.f32   %f23, %f121, %f127, %f13;\n"
    "  fma.rn.f32   %f24, %f123, %f128, %f14;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r248, %r249, %r250, %r251}, [%r247];\n"
    "  mov.f32   %f133, %f232;\n"
    "  mov.f32   %f134, %f232;\n"
    "  mov.f32   %f135, %f232;\n"
    "  mov.f32   %f136, %f232;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f133, %f134, %f135, %f136}, {%r248, %r249, %r250, %r251}, {%r42, %r43}, {%f133, %f134, %f135, %f136};\n"
    "  fma.rn.f32   %f25, %f121, %f133, %f15;\n"
    "  fma.rn.f32   %f26, %f123, %f134, %f16;\n"
    "  fma.rn.f32   %f27, %f121, %f135, %f17;\n"
    "  fma.rn.f32   %f28, %f123, %f136, %f18;\n"
    "  shfl.sync.idx.b32 %r259, %r449, %r15, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r262, %r450, %r15, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r289, %r259, %r7;\n"
    "  and.b32    %r272, %r289, 119;\n"
    "  mov.u32   %r278, 1061109504;\n"
    "  mov.u32   %r279, 1077952576;\n"
    "  prmt.b32 %r265, %r278, %r279, %r272;\n"
    "  mov.u32   %r282, -1065353216;\n"
    "  mov.u32   %r283, -1065336832;\n"
    "  prmt.b32 %r269, %r282, %r283, %r272;\n"
    "  mov.u32   %r288, 20800;\n"
    "  prmt.b32 %r273, %r269, %r265, %r288;\n"
    "  shl.b32   %r290, %r289, 12;\n"
    "  and.b32    %r291, %r290, 32768;\n"
    "  shl.b32   %r292, %r289, 24;\n"
    "  and.b32    %r293, %r292, -2147483648;\n"
    "  or.b32    %r294, %r293, %r291;\n"
    "  or.b32    %r44, %r294, %r273;\n"
    "  shr.u32   %r295, %r262, %r7;\n"
    "  and.b32    %r284, %r295, 119;\n"
    "  prmt.b32 %r277, %r278, %r279, %r284;\n"
    "  prmt.b32 %r281, %r282, %r283, %r284;\n"
    "  prmt.b32 %r285, %r281, %r277, %r288;\n"
    "  shl.b32   %r296, %r295, 12;\n"
    "  and.b32    %r297, %r296, 32768;\n"
    "  shl.b32   %r298, %r295, 24;\n"
    "  and.b32    %r299, %r298, -2147483648;\n"
    "  or.b32    %r300, %r299, %r297;\n"
    "  or.b32    %r45, %r300, %r285;\n"
    "  mov.f32   %f231, %f232;\n"
    "  @%p7 bra   $L__BB27_15;\n"
    "  shr.u32   %r302, %r451, 8;\n"
    "  and.b32    %r303, %r302, 255;\n"
    "  setp.eq.s32   %p14, %r303, 0;\n"
    "  setp.eq.s32   %p15, %r303, 255;\n"
    "  shl.b32   %r304, %r451, 15;\n"
    "  and.b32    %r305, %r304, 2139095040;\n"
    "  selp.b32   %r306, 2143289344, %r305, %p15;\n"
    "  selp.b32   %r301, 4194304, %r306, %p14;\n"
    "  mov.b32 %f231, %r301;\n"
    "$L__BB27_15:\n"
    "  shfl.sync.idx.b32 %f143, %f231, %r7, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f145, %f231, %r8, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r310, %r311, %r312, %r313}, [%r309];\n"
    "  mov.f32   %f147, %f232;\n"
    "  mov.f32   %f148, %f232;\n"
    "  mov.f32   %f149, %f232;\n"
    "  mov.f32   %f150, %f232;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f147, %f148, %f149, %f150}, {%r310, %r311, %r312, %r313}, {%r44, %r45}, {%f147, %f148, %f149, %f150};\n"
    "  fma.rn.f32   %f31, %f143, %f147, %f21;\n"
    "  fma.rn.f32   %f32, %f145, %f148, %f22;\n"
    "  fma.rn.f32   %f33, %f143, %f149, %f23;\n"
    "  fma.rn.f32   %f34, %f145, %f150, %f24;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r322, %r323, %r324, %r325}, [%r321];\n"
    "  mov.f32   %f155, %f232;\n"
    "  mov.f32   %f156, %f232;\n"
    "  mov.f32   %f157, %f232;\n"
    "  mov.f32   %f158, %f232;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f155, %f156, %f157, %f158}, {%r322, %r323, %r324, %r325}, {%r44, %r45}, {%f155, %f156, %f157, %f158};\n"
    "  fma.rn.f32   %f35, %f143, %f155, %f25;\n"
    "  fma.rn.f32   %f36, %f145, %f156, %f26;\n"
    "  fma.rn.f32   %f37, %f143, %f157, %f27;\n"
    "  fma.rn.f32   %f38, %f145, %f158, %f28;\n"
    "  shfl.sync.idx.b32 %r333, %r449, %r16, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %r336, %r450, %r16, 0x1f, 0xffffffff;\n"
    "  shr.u32   %r363, %r333, %r7;\n"
    "  and.b32    %r346, %r363, 119;\n"
    "  prmt.b32 %r339, %r278, %r279, %r346;\n"
    "  prmt.b32 %r343, %r282, %r283, %r346;\n"
    "  prmt.b32 %r347, %r343, %r339, %r288;\n"
    "  shl.b32   %r364, %r363, 12;\n"
    "  and.b32    %r365, %r364, 32768;\n"
    "  shl.b32   %r366, %r363, 24;\n"
    "  and.b32    %r367, %r366, -2147483648;\n"
    "  or.b32    %r368, %r367, %r365;\n"
    "  or.b32    %r46, %r368, %r347;\n"
    "  shr.u32   %r369, %r336, %r7;\n"
    "  and.b32    %r358, %r369, 119;\n"
    "  prmt.b32 %r351, %r278, %r279, %r358;\n"
    "  prmt.b32 %r355, %r282, %r283, %r358;\n"
    "  prmt.b32 %r359, %r355, %r351, %r288;\n"
    "  shl.b32   %r370, %r369, 12;\n"
    "  and.b32    %r371, %r370, 32768;\n"
    "  shl.b32   %r372, %r369, 24;\n"
    "  and.b32    %r373, %r372, -2147483648;\n"
    "  or.b32    %r374, %r373, %r371;\n"
    "  or.b32    %r47, %r374, %r359;\n"
    "  @%p7 bra   $L__BB27_17;\n"
    "  shr.u32   %r376, %r451, 8;\n"
    "  and.b32    %r377, %r376, 255;\n"
    "  setp.eq.s32   %p17, %r377, 0;\n"
    "  setp.eq.s32   %p18, %r377, 255;\n"
    "  shl.b32   %r378, %r451, 15;\n"
    "  and.b32    %r379, %r378, 2139095040;\n"
    "  selp.b32   %r380, 2143289344, %r379, %p18;\n"
    "  selp.b32   %r375, 4194304, %r380, %p17;\n"
    "  mov.b32 %f232, %r375;\n"
    "$L__BB27_17:\n"
    "  shfl.sync.idx.b32 %f165, %f232, %r7, 0x1f, 0xffffffff;\n"
    "  shfl.sync.idx.b32 %f167, %f232, %r8, 0x1f, 0xffffffff;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r384, %r385, %r386, %r387}, [%r383];\n"
    "  mov.f32   %f177, 0f00000000;\n"
    "  mov.f32   %f169, %f177;\n"
    "  mov.f32   %f170, %f177;\n"
    "  mov.f32   %f171, %f177;\n"
    "  mov.f32   %f172, %f177;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f169, %f170, %f171, %f172}, {%r384, %r385, %r386, %r387}, {%r46, %r47}, {%f169, %f170, %f171, %f172};\n"
    "  fma.rn.f32   %f240, %f165, %f169, %f31;\n"
    "  fma.rn.f32   %f239, %f167, %f170, %f32;\n"
    "  fma.rn.f32   %f238, %f165, %f171, %f33;\n"
    "  fma.rn.f32   %f237, %f167, %f172, %f34;\n"
    "  ldmatrix.sync.aligned.m8n8.x4.shared.b16 {%r396, %r397, %r398, %r399}, [%r395];\n"
    "  mov.f32   %f178, %f177;\n"
    "  mov.f32   %f179, %f177;\n"
    "  mov.f32   %f180, %f177;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f177, %f178, %f179, %f180}, {%r396, %r397, %r398, %r399}, {%r46, %r47}, {%f177, %f178, %f179, %f180};\n"
    "  fma.rn.f32   %f236, %f165, %f177, %f35;\n"
    "  fma.rn.f32   %f235, %f167, %f178, %f36;\n"
    "  fma.rn.f32   %f234, %f165, %f179, %f37;\n"
    "  fma.rn.f32   %f233, %f167, %f180, %f38;\n"
    "  bar.sync 0;\n"
    "  add.s32   %r440, %r440, 64;\n"
    "  setp.lt.u32   %p19, %r440, %r57;\n"
    "  @%p19 bra   $L__BB27_2;\n"
    "$L__BB27_18:\n"
    "  shl.b32   %r407, %r4, 1;\n"
    "  add.s32   %r408, %r6, %r407;\n"
    "  add.s32   %r409, %r408, 1;\n"
    "  setp.lt.u32   %p20, %r408, %r56;\n"
    "  cvt.u64.u32   %rd13, %r56;\n"
    "  cvt.u64.u32   %rd14, %r408;\n"
    "  cvt.u64.u32   %rd15, %r409;\n"
    "  add.s32   %r49, %r5, %r3;\n"
    "  add.s32   %r50, %r49, 8;\n"
    "  @%p20 bra   $L__BB27_35;\n"
    "  bra.uni   $L__BB27_19;\n"
    "$L__BB27_35:\n"
    "  setp.ge.u32   %p34, %r49, %r55;\n"
    "  @%p34 bra   $L__BB27_42;\n"
    "  setp.eq.s64   %p35, %rd35, 0;\n"
    "  cvt.u64.u32   %rd107, %r49;\n"
    "  mul.lo.s64   %rd20, %rd107, %rd13;\n"
    "  add.s64   %rd21, %rd20, %rd14;\n"
    "  mov.f32   %f245, 0f00000000;\n"
    "  @%p35 bra   $L__BB27_38;\n"
    "  cvta.to.global.u64   %rd108, %rd35;\n"
    "  shl.b64   %rd109, %rd21, 1;\n"
    "  add.s64   %rd110, %rd108, %rd109;\n"
    "  ld.global.nc.u16   %rs11, [%rd110];\n"
    "  cvt.u32.u16   %r421, %rs11;\n"
    "  shl.b32   %r420, %r421, 16;\n"
    "  mov.b32 %f245, %r420;\n"
    "$L__BB27_38:\n"
    "  cvt.u32.u64   %r422, %rd15;\n"
    "  setp.ge.u32   %p36, %r422, %r56;\n"
    "  add.f32   %f199, %f240, %f245;\n"
    "  cvt.rn.bf16.f32 %rs12, %f199;\n"
    "  cvta.to.global.u64   %rd111, %rd36;\n"
    "  shl.b64   %rd112, %rd21, 1;\n"
    "  add.s64   %rd113, %rd111, %rd112;\n"
    "  st.global.u16   [%rd113], %rs12;\n"
    "  @%p36 bra   $L__BB27_42;\n"
    "  add.s64   %rd22, %rd20, %rd15;\n"
    "  mov.f32   %f246, 0f00000000;\n"
    "  @%p35 bra   $L__BB27_41;\n"
    "  cvta.to.global.u64   %rd114, %rd35;\n"
    "  shl.b64   %rd115, %rd22, 1;\n"
    "  add.s64   %rd116, %rd114, %rd115;\n"
    "  ld.global.nc.u16   %rs13, [%rd116];\n"
    "  cvt.u32.u16   %r424, %rs13;\n"
    "  shl.b32   %r423, %r424, 16;\n"
    "  mov.b32 %f246, %r423;\n"
    "$L__BB27_41:\n"
    "  add.f32   %f202, %f239, %f246;\n"
    "  cvt.rn.bf16.f32 %rs14, %f202;\n"
    "  shl.b64   %rd118, %rd22, 1;\n"
    "  add.s64   %rd119, %rd111, %rd118;\n"
    "  st.global.u16   [%rd119], %rs14;\n"
    "$L__BB27_42:\n"
    "  setp.ge.u32   %p38, %r50, %r55;\n"
    "  @%p38 bra   $L__BB27_49;\n"
    "  setp.eq.s64   %p39, %rd35, 0;\n"
    "  cvt.u64.u32   %rd120, %r50;\n"
    "  mul.lo.s64   %rd23, %rd120, %rd13;\n"
    "  add.s64   %rd24, %rd23, %rd14;\n"
    "  mov.f32   %f247, 0f00000000;\n"
    "  @%p39 bra   $L__BB27_45;\n"
    "  cvta.to.global.u64   %rd121, %rd35;\n"
    "  shl.b64   %rd122, %rd24, 1;\n"
    "  add.s64   %rd123, %rd121, %rd122;\n"
    "  ld.global.nc.u16   %rs15, [%rd123];\n"
    "  cvt.u32.u16   %r426, %rs15;\n"
    "  shl.b32   %r425, %r426, 16;\n"
    "  mov.b32 %f247, %r425;\n"
    "$L__BB27_45:\n"
    "  cvt.u32.u64   %r427, %rd15;\n"
    "  setp.ge.u32   %p40, %r427, %r56;\n"
    "  add.f32   %f205, %f238, %f247;\n"
    "  cvt.rn.bf16.f32 %rs16, %f205;\n"
    "  cvta.to.global.u64   %rd124, %rd36;\n"
    "  shl.b64   %rd125, %rd24, 1;\n"
    "  add.s64   %rd126, %rd124, %rd125;\n"
    "  st.global.u16   [%rd126], %rs16;\n"
    "  @%p40 bra   $L__BB27_49;\n"
    "  add.s64   %rd25, %rd23, %rd15;\n"
    "  mov.f32   %f248, 0f00000000;\n"
    "  @%p39 bra   $L__BB27_48;\n"
    "  cvta.to.global.u64   %rd127, %rd35;\n"
    "  shl.b64   %rd128, %rd25, 1;\n"
    "  add.s64   %rd129, %rd127, %rd128;\n"
    "  ld.global.nc.u16   %rs17, [%rd129];\n"
    "  cvt.u32.u16   %r429, %rs17;\n"
    "  shl.b32   %r428, %r429, 16;\n"
    "  mov.b32 %f248, %r428;\n"
    "$L__BB27_48:\n"
    "  add.f32   %f208, %f237, %f248;\n"
    "  cvt.rn.bf16.f32 %rs18, %f208;\n"
    "  shl.b64   %rd131, %rd25, 1;\n"
    "  add.s64   %rd132, %rd124, %rd131;\n"
    "  st.global.u16   [%rd132], %rs18;\n"
    "$L__BB27_49:\n"
    "  add.s32   %r53, %r49, 16;\n"
    "  add.s32   %r54, %r49, 24;\n"
    "  setp.ge.u32   %p42, %r53, %r55;\n"
    "  @%p42 bra   $L__BB27_56;\n"
    "  setp.eq.s64   %p43, %rd35, 0;\n"
    "  cvt.u64.u32   %rd133, %r53;\n"
    "  mul.lo.s64   %rd26, %rd133, %rd13;\n"
    "  add.s64   %rd27, %rd26, %rd14;\n"
    "  mov.f32   %f249, 0f00000000;\n"
    "  @%p43 bra   $L__BB27_52;\n"
    "  cvta.to.global.u64   %rd134, %rd35;\n"
    "  shl.b64   %rd135, %rd27, 1;\n"
    "  add.s64   %rd136, %rd134, %rd135;\n"
    "  ld.global.nc.u16   %rs19, [%rd136];\n"
    "  cvt.u32.u16   %r431, %rs19;\n"
    "  shl.b32   %r430, %r431, 16;\n"
    "  mov.b32 %f249, %r430;\n"
    "$L__BB27_52:\n"
    "  cvt.u32.u64   %r432, %rd15;\n"
    "  setp.ge.u32   %p44, %r432, %r56;\n"
    "  add.f32   %f211, %f236, %f249;\n"
    "  cvt.rn.bf16.f32 %rs20, %f211;\n"
    "  cvta.to.global.u64   %rd137, %rd36;\n"
    "  shl.b64   %rd138, %rd27, 1;\n"
    "  add.s64   %rd139, %rd137, %rd138;\n"
    "  st.global.u16   [%rd139], %rs20;\n"
    "  @%p44 bra   $L__BB27_56;\n"
    "  add.s64   %rd28, %rd26, %rd15;\n"
    "  mov.f32   %f250, 0f00000000;\n"
    "  @%p43 bra   $L__BB27_55;\n"
    "  cvta.to.global.u64   %rd140, %rd35;\n"
    "  shl.b64   %rd141, %rd28, 1;\n"
    "  add.s64   %rd142, %rd140, %rd141;\n"
    "  ld.global.nc.u16   %rs21, [%rd142];\n"
    "  cvt.u32.u16   %r434, %rs21;\n"
    "  shl.b32   %r433, %r434, 16;\n"
    "  mov.b32 %f250, %r433;\n"
    "$L__BB27_55:\n"
    "  add.f32   %f214, %f235, %f250;\n"
    "  cvt.rn.bf16.f32 %rs22, %f214;\n"
    "  shl.b64   %rd144, %rd28, 1;\n"
    "  add.s64   %rd145, %rd137, %rd144;\n"
    "  st.global.u16   [%rd145], %rs22;\n"
    "$L__BB27_56:\n"
    "  setp.ge.u32   %p46, %r54, %r55;\n"
    "  @%p46 bra   $L__BB27_63;\n"
    "  setp.eq.s64   %p47, %rd35, 0;\n"
    "  cvt.u64.u32   %rd146, %r54;\n"
    "  mul.lo.s64   %rd29, %rd146, %rd13;\n"
    "  add.s64   %rd30, %rd29, %rd14;\n"
    "  mov.f32   %f251, 0f00000000;\n"
    "  @%p47 bra   $L__BB27_59;\n"
    "  cvta.to.global.u64   %rd147, %rd35;\n"
    "  shl.b64   %rd148, %rd30, 1;\n"
    "  add.s64   %rd149, %rd147, %rd148;\n"
    "  ld.global.nc.u16   %rs23, [%rd149];\n"
    "  cvt.u32.u16   %r436, %rs23;\n"
    "  shl.b32   %r435, %r436, 16;\n"
    "  mov.b32 %f251, %r435;\n"
    "$L__BB27_59:\n"
    "  cvt.u32.u64   %r437, %rd15;\n"
    "  setp.ge.u32   %p48, %r437, %r56;\n"
    "  add.f32   %f217, %f234, %f251;\n"
    "  cvt.rn.bf16.f32 %rs24, %f217;\n"
    "  cvta.to.global.u64   %rd150, %rd36;\n"
    "  shl.b64   %rd151, %rd30, 1;\n"
    "  add.s64   %rd152, %rd150, %rd151;\n"
    "  st.global.u16   [%rd152], %rs24;\n"
    "  @%p48 bra   $L__BB27_63;\n"
    "  add.s64   %rd31, %rd29, %rd15;\n"
    "  mov.f32   %f252, 0f00000000;\n"
    "  @%p47 bra   $L__BB27_62;\n"
    "  cvta.to.global.u64   %rd153, %rd35;\n"
    "  shl.b64   %rd154, %rd31, 1;\n"
    "  add.s64   %rd155, %rd153, %rd154;\n"
    "  ld.global.nc.u16   %rs25, [%rd155];\n"
    "  cvt.u32.u16   %r439, %rs25;\n"
    "  shl.b32   %r438, %r439, 16;\n"
    "  mov.b32 %f252, %r438;\n"
    "$L__BB27_62:\n"
    "  add.f32   %f220, %f233, %f252;\n"
    "  cvt.rn.bf16.f32 %rs26, %f220;\n"
    "  shl.b64   %rd157, %rd31, 1;\n"
    "  add.s64   %rd158, %rd150, %rd157;\n"
    "  st.global.u16   [%rd158], %rs26;\n"
    "  bra.uni   $L__BB27_63;\n"
    "$L__BB27_19:\n"
    "  cvt.u32.u64   %r410, %rd15;\n"
    "  setp.ge.u32   %p21, %r410, %r56;\n"
    "  setp.ge.u32   %p22, %r49, %r55;\n"
    "  or.pred    %p23, %p22, %p21;\n"
    "  @%p23 bra   $L__BB27_23;\n"
    "  setp.eq.s64   %p24, %rd35, 0;\n"
    "  cvt.u64.u32   %rd75, %r49;\n"
    "  mul.lo.s64   %rd76, %rd75, %rd13;\n"
    "  add.s64   %rd16, %rd76, %rd15;\n"
    "  mov.f32   %f241, 0f00000000;\n"
    "  @%p24 bra   $L__BB27_22;\n"
    "  cvta.to.global.u64   %rd77, %rd35;\n"
    "  shl.b64   %rd78, %rd16, 1;\n"
    "  add.s64   %rd79, %rd77, %rd78;\n"
    "  ld.global.nc.u16   %rs3, [%rd79];\n"
    "  cvt.u32.u16   %r412, %rs3;\n"
    "  shl.b32   %r411, %r412, 16;\n"
    "  mov.b32 %f241, %r411;\n"
    "$L__BB27_22:\n"
    "  add.f32   %f187, %f239, %f241;\n"
    "  cvt.rn.bf16.f32 %rs4, %f187;\n"
    "  cvta.to.global.u64   %rd80, %rd36;\n"
    "  shl.b64   %rd81, %rd16, 1;\n"
    "  add.s64   %rd82, %rd80, %rd81;\n"
    "  st.global.u16   [%rd82], %rs4;\n"
    "$L__BB27_23:\n"
    "  setp.ge.u32   %p25, %r50, %r55;\n"
    "  or.pred    %p26, %p25, %p21;\n"
    "  @%p26 bra   $L__BB27_27;\n"
    "  setp.eq.s64   %p27, %rd35, 0;\n"
    "  cvt.u64.u32   %rd83, %r50;\n"
    "  mul.lo.s64   %rd84, %rd83, %rd13;\n"
    "  add.s64   %rd17, %rd84, %rd15;\n"
    "  mov.f32   %f242, 0f00000000;\n"
    "  @%p27 bra   $L__BB27_26;\n"
    "  cvta.to.global.u64   %rd85, %rd35;\n"
    "  shl.b64   %rd86, %rd17, 1;\n"
    "  add.s64   %rd87, %rd85, %rd86;\n"
    "  ld.global.nc.u16   %rs5, [%rd87];\n"
    "  cvt.u32.u16   %r415, %rs5;\n"
    "  shl.b32   %r414, %r415, 16;\n"
    "  mov.b32 %f242, %r414;\n"
    "$L__BB27_26:\n"
    "  add.f32   %f190, %f237, %f242;\n"
    "  cvt.rn.bf16.f32 %rs6, %f190;\n"
    "  cvta.to.global.u64   %rd88, %rd36;\n"
    "  shl.b64   %rd89, %rd17, 1;\n"
    "  add.s64   %rd90, %rd88, %rd89;\n"
    "  st.global.u16   [%rd90], %rs6;\n"
    "$L__BB27_27:\n"
    "  add.s32   %r51, %r49, 16;\n"
    "  add.s32   %r52, %r49, 24;\n"
    "  setp.ge.u32   %p28, %r51, %r55;\n"
    "  or.pred    %p29, %p28, %p21;\n"
    "  @%p29 bra   $L__BB27_31;\n"
    "  setp.eq.s64   %p30, %rd35, 0;\n"
    "  cvt.u64.u32   %rd91, %r51;\n"
    "  mul.lo.s64   %rd92, %rd91, %rd13;\n"
    "  add.s64   %rd18, %rd92, %rd15;\n"
    "  mov.f32   %f243, 0f00000000;\n"
    "  @%p30 bra   $L__BB27_30;\n"
    "  cvta.to.global.u64   %rd93, %rd35;\n"
    "  shl.b64   %rd94, %rd18, 1;\n"
    "  add.s64   %rd95, %rd93, %rd94;\n"
    "  ld.global.nc.u16   %rs7, [%rd95];\n"
    "  cvt.u32.u16   %r417, %rs7;\n"
    "  shl.b32   %r416, %r417, 16;\n"
    "  mov.b32 %f243, %r416;\n"
    "$L__BB27_30:\n"
    "  add.f32   %f193, %f235, %f243;\n"
    "  cvt.rn.bf16.f32 %rs8, %f193;\n"
    "  cvta.to.global.u64   %rd96, %rd36;\n"
    "  shl.b64   %rd97, %rd18, 1;\n"
    "  add.s64   %rd98, %rd96, %rd97;\n"
    "  st.global.u16   [%rd98], %rs8;\n"
    "$L__BB27_31:\n"
    "  setp.ge.u32   %p31, %r52, %r55;\n"
    "  or.pred    %p32, %p31, %p21;\n"
    "  @%p32 bra   $L__BB27_63;\n"
    "  setp.eq.s64   %p33, %rd35, 0;\n"
    "  cvt.u64.u32   %rd99, %r52;\n"
    "  mul.lo.s64   %rd100, %rd99, %rd13;\n"
    "  add.s64   %rd19, %rd100, %rd15;\n"
    "  mov.f32   %f244, 0f00000000;\n"
    "  @%p33 bra   $L__BB27_34;\n"
    "  cvta.to.global.u64   %rd101, %rd35;\n"
    "  shl.b64   %rd102, %rd19, 1;\n"
    "  add.s64   %rd103, %rd101, %rd102;\n"
    "  ld.global.nc.u16   %rs9, [%rd103];\n"
    "  cvt.u32.u16   %r419, %rs9;\n"
    "  shl.b32   %r418, %r419, 16;\n"
    "  mov.b32 %f244, %r418;\n"
    "$L__BB27_34:\n"
    "  add.f32   %f196, %f233, %f244;\n"
    "  cvt.rn.bf16.f32 %rs10, %f196;\n"
    "  cvta.to.global.u64   %rd104, %rd36;\n"
    "  shl.b64   %rd105, %rd19, 1;\n"
    "  add.s64   %rd106, %rd104, %rd105;\n"
    "  st.global.u16   [%rd106], %rs10;\n"
    "$L__BB27_63:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_eval_logits(\n"
    "  .param .u64 qs_eval_logits_param_0,\n"
    "  .param .u64 qs_eval_logits_param_1,\n"
    "  .param .u64 qs_eval_logits_param_2,\n"
    "  .param .u64 qs_eval_logits_param_3,\n"
    "  .param .u32 qs_eval_logits_param_4,\n"
    "  .param .u32 qs_eval_logits_param_5,\n"
    "  .param .u32 qs_eval_logits_param_6,\n"
    "  .param .u32 qs_eval_logits_param_7\n"
    ")\n"
    "{\n"
    "  .reg .pred   %p<193>;\n"
    "  .reg .b16   %rs<14>;\n"
    "  .reg .f32   %f<378>;\n"
    "  .reg .b32   %r<342>;\n"
    "  .reg .b64   %rd<90>;\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_rmax[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_cmax[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_rsum[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_csum[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE5sm_kl[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_rarg[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_carg[32];\n"
    "  .shared .align 4 .b8 _ZZ14qs_eval_logitsE7sm_rank[32];\n"
    "  ld.param.u64   %rd10, [qs_eval_logits_param_0];\n"
    "  ld.param.u64   %rd11, [qs_eval_logits_param_1];\n"
    "  ld.param.u64   %rd8, [qs_eval_logits_param_2];\n"
    "  ld.param.u64   %rd9, [qs_eval_logits_param_3];\n"
    "  ld.param.u32   %r138, [qs_eval_logits_param_4];\n"
    "  ld.param.u32   %r134, [qs_eval_logits_param_5];\n"
    "  ld.param.u32   %r135, [qs_eval_logits_param_6];\n"
    "  ld.param.u32   %r136, [qs_eval_logits_param_7];\n"
    "  cvta.to.global.u64   %rd1, %rd10;\n"
    "  cvta.to.global.u64   %rd2, %rd11;\n"
    "  mov.u32 %r137, %ctaid.x;\n"
    "  setp.ge.u32   %p27, %r137, %r138;\n"
    "  @%p27 bra   $L__BB28_135;\n"
    "  mov.u32 %r139, %tid.x;\n"
    "  shr.u32   %r3, %r139, 5;\n"
    "  and.b32    %r4, %r139, 31;\n"
    "  cvt.u64.u32   %rd3, %r137;\n"
    "  mul.wide.u32   %rd4, %r137, %r134;\n"
    "  setp.ge.u32   %p28, %r139, %r134;\n"
    "  mov.f32   %f345, 0fFF7FFFFF;\n"
    "  mov.u32   %r301, 0;\n"
    "  mov.u32   %r302, %r301;\n"
    "  mov.f32   %f346, %f345;\n"
    "  @%p28 bra   $L__BB28_13;\n"
    "  mov.u32   %r302, 0;\n"
    "  mov.f32   %f346, 0fFF7FFFFF;\n"
    "  setp.eq.s32   %p29, %r135, 0;\n"
    "  @%p29 bra   $L__BB28_8;\n"
    "  setp.eq.s32   %p30, %r136, 0;\n"
    "  @%p30 bra   $L__BB28_6;\n"
    "  mov.u32   %r289, %r139;\n"
    "  mov.f32   %f345, %f346;\n"
    "  mov.u32   %r301, %r302;\n"
    "$L__BB28_5:\n"
    "  cvt.u64.u32   %rd12, %r289;\n"
    "  add.s64   %rd13, %rd4, %rd12;\n"
    "  shl.b64   %rd14, %rd13, 2;\n"
    "  add.s64   %rd15, %rd1, %rd14;\n"
    "  add.s64   %rd16, %rd2, %rd14;\n"
    "  ld.global.nc.f32   %f119, [%rd15];\n"
    "  setp.gt.f32   %p31, %f119, %f346;\n"
    "  selp.b32   %r302, %r289, %r302, %p31;\n"
    "  selp.f32   %f346, %f119, %f346, %p31;\n"
    "  ld.global.nc.f32   %f120, [%rd16];\n"
    "  setp.gt.f32   %p32, %f120, %f345;\n"
    "  selp.b32   %r301, %r289, %r301, %p32;\n"
    "  selp.f32   %f345, %f120, %f345, %p32;\n"
    "  add.s32   %r289, %r289, 256;\n"
    "  setp.lt.u32   %p33, %r289, %r134;\n"
    "  @%p33 bra   $L__BB28_5;\n"
    "  bra.uni   $L__BB28_13;\n"
    "$L__BB28_8:\n"
    "  setp.eq.s32   %p37, %r136, 0;\n"
    "  @%p37 bra   $L__BB28_11;\n"
    "  mov.u32   %r295, %r139;\n"
    "  mov.f32   %f345, %f346;\n"
    "  mov.u32   %r301, %r302;\n"
    "$L__BB28_10:\n"
    "  cvt.u64.u32   %rd23, %r295;\n"
    "  add.s64   %rd24, %rd4, %rd23;\n"
    "  shl.b64   %rd25, %rd24, 1;\n"
    "  add.s64   %rd26, %rd1, %rd25;\n"
    "  ld.global.nc.u16   %rs2, [%rd26];\n"
    "  cvt.u32.u16   %r151, %rs2;\n"
    "  shl.b32   %r150, %r151, 16;\n"
    "  mov.b32 %f127, %r150;\n"
    "  shl.b64   %rd27, %rd24, 2;\n"
    "  add.s64   %rd28, %rd2, %rd27;\n"
    "  setp.gt.f32   %p38, %f127, %f346;\n"
    "  selp.b32   %r302, %r295, %r302, %p38;\n"
    "  selp.f32   %f346, %f127, %f346, %p38;\n"
    "  ld.global.nc.f32   %f128, [%rd28];\n"
    "  setp.gt.f32   %p39, %f128, %f345;\n"
    "  selp.b32   %r301, %r295, %r301, %p39;\n"
    "  selp.f32   %f345, %f128, %f345, %p39;\n"
    "  add.s32   %r295, %r295, 256;\n"
    "  setp.lt.u32   %p40, %r295, %r134;\n"
    "  @%p40 bra   $L__BB28_10;\n"
    "  bra.uni   $L__BB28_13;\n"
    "$L__BB28_6:\n"
    "  mov.u32   %r292, %r139;\n"
    "  mov.f32   %f345, %f346;\n"
    "  mov.u32   %r301, %r302;\n"
    "$L__BB28_7:\n"
    "  cvt.u64.u32   %rd17, %r292;\n"
    "  add.s64   %rd18, %rd4, %rd17;\n"
    "  shl.b64   %rd19, %rd18, 2;\n"
    "  add.s64   %rd20, %rd1, %rd19;\n"
    "  ld.global.nc.f32   %f124, [%rd20];\n"
    "  shl.b64   %rd21, %rd18, 1;\n"
    "  add.s64   %rd22, %rd2, %rd21;\n"
    "  ld.global.nc.u16   %rs1, [%rd22];\n"
    "  cvt.u32.u16   %r147, %rs1;\n"
    "  shl.b32   %r146, %r147, 16;\n"
    "  mov.b32 %f123, %r146;\n"
    "  setp.gt.f32   %p34, %f124, %f346;\n"
    "  selp.b32   %r302, %r292, %r302, %p34;\n"
    "  selp.f32   %f346, %f124, %f346, %p34;\n"
    "  setp.gt.f32   %p35, %f123, %f345;\n"
    "  selp.b32   %r301, %r292, %r301, %p35;\n"
    "  selp.f32   %f345, %f123, %f345, %p35;\n"
    "  add.s32   %r292, %r292, 256;\n"
    "  setp.lt.u32   %p36, %r292, %r134;\n"
    "  @%p36 bra   $L__BB28_7;\n"
    "  bra.uni   $L__BB28_13;\n"
    "$L__BB28_11:\n"
    "  mov.u32   %r298, %r139;\n"
    "  mov.f32   %f345, %f346;\n"
    "  mov.u32   %r301, %r302;\n"
    "$L__BB28_12:\n"
    "  cvt.u64.u32   %rd29, %r298;\n"
    "  add.s64   %rd30, %rd4, %rd29;\n"
    "  shl.b64   %rd31, %rd30, 1;\n"
    "  add.s64   %rd32, %rd1, %rd31;\n"
    "  ld.global.nc.u16   %rs3, [%rd32];\n"
    "  cvt.u32.u16   %r156, %rs3;\n"
    "  shl.b32   %r154, %r156, 16;\n"
    "  mov.b32 %f131, %r154;\n"
    "  add.s64   %rd33, %rd2, %rd31;\n"
    "  ld.global.nc.u16   %rs4, [%rd33];\n"
    "  cvt.u32.u16   %r157, %rs4;\n"
    "  shl.b32   %r155, %r157, 16;\n"
    "  mov.b32 %f132, %r155;\n"
    "  setp.gt.f32   %p41, %f131, %f346;\n"
    "  selp.b32   %r302, %r298, %r302, %p41;\n"
    "  selp.f32   %f346, %f131, %f346, %p41;\n"
    "  setp.gt.f32   %p42, %f132, %f345;\n"
    "  selp.b32   %r301, %r298, %r301, %p42;\n"
    "  selp.f32   %f345, %f132, %f345, %p42;\n"
    "  add.s32   %r298, %r298, 256;\n"
    "  setp.lt.u32   %p43, %r298, %r134;\n"
    "  @%p43 bra   $L__BB28_12;\n"
    "$L__BB28_13:\n"
    "  mov.u32   %r161, 16;\n"
    "  shfl.sync.bfly.b32 %f133, %f346, %r161, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r159, %r302, %r161, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p45, %f133, %f346;\n"
    "  mov.pred   %p181, -1;\n"
    "  mov.pred   %p180, %p181;\n"
    "  @%p45 bra   $L__BB28_15;\n"
    "  setp.eq.f32   %p46, %f133, %f346;\n"
    "  setp.lt.u32   %p47, %r159, %r302;\n"
    "  and.pred    %p180, %p46, %p47;\n"
    "$L__BB28_15:\n"
    "  selp.b32   %r32, %r159, %r302, %p180;\n"
    "  selp.f32   %f20, %f133, %f346, %p180;\n"
    "  shfl.sync.bfly.b32 %f135, %f345, %r161, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r163, %r301, %r161, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p49, %f135, %f345;\n"
    "  @%p49 bra   $L__BB28_17;\n"
    "  setp.eq.f32   %p50, %f135, %f345;\n"
    "  setp.lt.u32   %p51, %r163, %r301;\n"
    "  and.pred    %p181, %p50, %p51;\n"
    "$L__BB28_17:\n"
    "  selp.b32   %r34, %r163, %r301, %p181;\n"
    "  selp.f32   %f22, %f135, %f345, %p181;\n"
    "  mov.u32   %r169, 8;\n"
    "  shfl.sync.bfly.b32 %f137, %f20, %r169, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r167, %r32, %r169, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p53, %f137, %f20;\n"
    "  mov.pred   %p183, -1;\n"
    "  mov.pred   %p182, %p183;\n"
    "  @%p53 bra   $L__BB28_19;\n"
    "  setp.eq.f32   %p54, %f137, %f20;\n"
    "  setp.lt.u32   %p55, %r167, %r32;\n"
    "  and.pred    %p182, %p54, %p55;\n"
    "$L__BB28_19:\n"
    "  selp.b32   %r36, %r167, %r32, %p182;\n"
    "  selp.f32   %f24, %f137, %f20, %p182;\n"
    "  shfl.sync.bfly.b32 %f139, %f22, %r169, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r171, %r34, %r169, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p57, %f139, %f22;\n"
    "  @%p57 bra   $L__BB28_21;\n"
    "  setp.eq.f32   %p58, %f139, %f22;\n"
    "  setp.lt.u32   %p59, %r171, %r34;\n"
    "  and.pred    %p183, %p58, %p59;\n"
    "$L__BB28_21:\n"
    "  selp.b32   %r38, %r171, %r34, %p183;\n"
    "  selp.f32   %f26, %f139, %f22, %p183;\n"
    "  mov.u32   %r177, 4;\n"
    "  shfl.sync.bfly.b32 %f141, %f24, %r177, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r175, %r36, %r177, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p61, %f141, %f24;\n"
    "  mov.pred   %p185, -1;\n"
    "  mov.pred   %p184, %p185;\n"
    "  @%p61 bra   $L__BB28_23;\n"
    "  setp.eq.f32   %p62, %f141, %f24;\n"
    "  setp.lt.u32   %p63, %r175, %r36;\n"
    "  and.pred    %p184, %p62, %p63;\n"
    "$L__BB28_23:\n"
    "  selp.b32   %r40, %r175, %r36, %p184;\n"
    "  selp.f32   %f28, %f141, %f24, %p184;\n"
    "  shfl.sync.bfly.b32 %f143, %f26, %r177, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r179, %r38, %r177, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p65, %f143, %f26;\n"
    "  @%p65 bra   $L__BB28_25;\n"
    "  setp.eq.f32   %p66, %f143, %f26;\n"
    "  setp.lt.u32   %p67, %r179, %r38;\n"
    "  and.pred    %p185, %p66, %p67;\n"
    "$L__BB28_25:\n"
    "  selp.b32   %r42, %r179, %r38, %p185;\n"
    "  selp.f32   %f30, %f143, %f26, %p185;\n"
    "  mov.u32   %r185, 2;\n"
    "  shfl.sync.bfly.b32 %f145, %f28, %r185, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r183, %r40, %r185, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p69, %f145, %f28;\n"
    "  mov.pred   %p187, -1;\n"
    "  mov.pred   %p186, %p187;\n"
    "  @%p69 bra   $L__BB28_27;\n"
    "  setp.eq.f32   %p70, %f145, %f28;\n"
    "  setp.lt.u32   %p71, %r183, %r40;\n"
    "  and.pred    %p186, %p70, %p71;\n"
    "$L__BB28_27:\n"
    "  selp.b32   %r44, %r183, %r40, %p186;\n"
    "  selp.f32   %f32, %f145, %f28, %p186;\n"
    "  shfl.sync.bfly.b32 %f147, %f30, %r185, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r187, %r42, %r185, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p73, %f147, %f30;\n"
    "  @%p73 bra   $L__BB28_29;\n"
    "  setp.eq.f32   %p74, %f147, %f30;\n"
    "  setp.lt.u32   %p75, %r187, %r42;\n"
    "  and.pred    %p187, %p74, %p75;\n"
    "$L__BB28_29:\n"
    "  selp.b32   %r46, %r187, %r42, %p187;\n"
    "  selp.f32   %f34, %f147, %f30, %p187;\n"
    "  mov.u32   %r193, 1;\n"
    "  shfl.sync.bfly.b32 %f149, %f32, %r193, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r191, %r44, %r193, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p77, %f149, %f32;\n"
    "  mov.pred   %p189, -1;\n"
    "  mov.pred   %p188, %p189;\n"
    "  @%p77 bra   $L__BB28_31;\n"
    "  setp.eq.f32   %p78, %f149, %f32;\n"
    "  setp.lt.u32   %p79, %r191, %r44;\n"
    "  and.pred    %p188, %p78, %p79;\n"
    "$L__BB28_31:\n"
    "  selp.b32   %r48, %r191, %r44, %p188;\n"
    "  selp.f32   %f36, %f149, %f32, %p188;\n"
    "  shfl.sync.bfly.b32 %f151, %f34, %r193, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r195, %r46, %r193, 0x1f, 0xffffffff;\n"
    "  setp.gt.f32   %p81, %f151, %f34;\n"
    "  @%p81 bra   $L__BB28_33;\n"
    "  setp.eq.f32   %p82, %f151, %f34;\n"
    "  setp.lt.u32   %p83, %r195, %r46;\n"
    "  and.pred    %p189, %p82, %p83;\n"
    "$L__BB28_33:\n"
    "  selp.b32   %r50, %r195, %r46, %p189;\n"
    "  selp.f32   %f38, %f151, %f34, %p189;\n"
    "  setp.ne.s32   %p84, %r4, 0;\n"
    "  @%p84 bra   $L__BB28_35;\n"
    "  shl.b32   %r198, %r3, 2;\n"
    "  mov.u32   %r199, _ZZ14qs_eval_logitsE7sm_rmax;\n"
    "  add.s32   %r200, %r199, %r198;\n"
    "  st.shared.f32   [%r200], %f36;\n"
    "  mov.u32   %r201, _ZZ14qs_eval_logitsE7sm_rarg;\n"
    "  add.s32   %r202, %r201, %r198;\n"
    "  st.shared.u32   [%r202], %r48;\n"
    "  mov.u32   %r203, _ZZ14qs_eval_logitsE7sm_cmax;\n"
    "  add.s32   %r204, %r203, %r198;\n"
    "  st.shared.f32   [%r204], %f38;\n"
    "  mov.u32   %r205, _ZZ14qs_eval_logitsE7sm_carg;\n"
    "  add.s32   %r206, %r205, %r198;\n"
    "  st.shared.u32   [%r206], %r50;\n"
    "$L__BB28_35:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p85, %r139, 0;\n"
    "  @%p85 bra   $L__BB28_93;\n"
    "  ld.shared.f32   %f349, [_ZZ14qs_eval_logitsE7sm_rmax];\n"
    "  ld.shared.f32   %f350, [_ZZ14qs_eval_logitsE7sm_cmax];\n"
    "  ld.shared.u32   %r308, [_ZZ14qs_eval_logitsE7sm_rarg];\n"
    "  ld.shared.u32   %r310, [_ZZ14qs_eval_logitsE7sm_carg];\n"
    "  ld.shared.f32   %f41, [_ZZ14qs_eval_logitsE7sm_rmax+4];\n"
    "  setp.gt.f32   %p86, %f41, %f349;\n"
    "  @%p86 bra   $L__BB28_38;\n"
    "  bra.uni   $L__BB28_37;\n"
    "$L__BB28_38:\n"
    "  ld.shared.u32   %r303, [_ZZ14qs_eval_logitsE7sm_rarg+4];\n"
    "  bra.uni   $L__BB28_39;\n"
    "$L__BB28_37:\n"
    "  setp.eq.f32   %p87, %f41, %f349;\n"
    "  ld.shared.u32   %r303, [_ZZ14qs_eval_logitsE7sm_rarg+4];\n"
    "  setp.lt.u32   %p88, %r303, %r308;\n"
    "  and.pred    %p89, %p87, %p88;\n"
    "  @%p89 bra   $L__BB28_39;\n"
    "  bra.uni   $L__BB28_40;\n"
    "$L__BB28_39:\n"
    "  mov.f32   %f349, %f41;\n"
    "  mov.u32   %r308, %r303;\n"
    "$L__BB28_40:\n"
    "  ld.shared.f32   %f43, [_ZZ14qs_eval_logitsE7sm_cmax+4];\n"
    "  setp.gt.f32   %p90, %f43, %f350;\n"
    "  @%p90 bra   $L__BB28_42;\n"
    "  bra.uni   $L__BB28_41;\n"
    "$L__BB28_42:\n"
    "  ld.shared.u32   %r305, [_ZZ14qs_eval_logitsE7sm_carg+4];\n"
    "  bra.uni   $L__BB28_43;\n"
    "$L__BB28_41:\n"
    "  setp.eq.f32   %p91, %f43, %f350;\n"
    "  ld.shared.u32   %r305, [_ZZ14qs_eval_logitsE7sm_carg+4];\n"
    "  setp.lt.u32   %p92, %r305, %r310;\n"
    "  and.pred    %p93, %p91, %p92;\n"
    "  @%p93 bra   $L__BB28_43;\n"
    "  bra.uni   $L__BB28_44;\n"
    "$L__BB28_43:\n"
    "  mov.f32   %f350, %f43;\n"
    "  mov.u32   %r310, %r305;\n"
    "$L__BB28_44:\n"
    "  ld.shared.f32   %f45, [_ZZ14qs_eval_logitsE7sm_rmax+8];\n"
    "  setp.gt.f32   %p94, %f45, %f349;\n"
    "  @%p94 bra   $L__BB28_46;\n"
    "  bra.uni   $L__BB28_45;\n"
    "$L__BB28_46:\n"
    "  ld.shared.u32   %r307, [_ZZ14qs_eval_logitsE7sm_rarg+8];\n"
    "  bra.uni   $L__BB28_47;\n"
    "$L__BB28_45:\n"
    "  setp.eq.f32   %p95, %f45, %f349;\n"
    "  ld.shared.u32   %r307, [_ZZ14qs_eval_logitsE7sm_rarg+8];\n"
    "  setp.lt.u32   %p96, %r307, %r308;\n"
    "  and.pred    %p97, %p95, %p96;\n"
    "  @%p97 bra   $L__BB28_47;\n"
    "  bra.uni   $L__BB28_48;\n"
    "$L__BB28_47:\n"
    "  mov.f32   %f349, %f45;\n"
    "  mov.u32   %r308, %r307;\n"
    "$L__BB28_48:\n"
    "  ld.shared.f32   %f47, [_ZZ14qs_eval_logitsE7sm_cmax+8];\n"
    "  setp.gt.f32   %p98, %f47, %f350;\n"
    "  @%p98 bra   $L__BB28_50;\n"
    "  bra.uni   $L__BB28_49;\n"
    "$L__BB28_50:\n"
    "  ld.shared.u32   %r309, [_ZZ14qs_eval_logitsE7sm_carg+8];\n"
    "  bra.uni   $L__BB28_51;\n"
    "$L__BB28_49:\n"
    "  setp.eq.f32   %p99, %f47, %f350;\n"
    "  ld.shared.u32   %r309, [_ZZ14qs_eval_logitsE7sm_carg+8];\n"
    "  setp.lt.u32   %p100, %r309, %r310;\n"
    "  and.pred    %p101, %p99, %p100;\n"
    "  @%p101 bra   $L__BB28_51;\n"
    "  bra.uni   $L__BB28_52;\n"
    "$L__BB28_51:\n"
    "  mov.f32   %f350, %f47;\n"
    "  mov.u32   %r310, %r309;\n"
    "$L__BB28_52:\n"
    "  ld.shared.f32   %f49, [_ZZ14qs_eval_logitsE7sm_rmax+12];\n"
    "  setp.gt.f32   %p102, %f49, %f349;\n"
    "  @%p102 bra   $L__BB28_54;\n"
    "  bra.uni   $L__BB28_53;\n"
    "$L__BB28_54:\n"
    "  ld.shared.u32   %r311, [_ZZ14qs_eval_logitsE7sm_rarg+12];\n"
    "  bra.uni   $L__BB28_55;\n"
    "$L__BB28_53:\n"
    "  setp.eq.f32   %p103, %f49, %f349;\n"
    "  ld.shared.u32   %r311, [_ZZ14qs_eval_logitsE7sm_rarg+12];\n"
    "  setp.lt.u32   %p104, %r311, %r308;\n"
    "  and.pred    %p105, %p103, %p104;\n"
    "  @%p105 bra   $L__BB28_55;\n"
    "  bra.uni   $L__BB28_56;\n"
    "$L__BB28_55:\n"
    "  mov.f32   %f349, %f49;\n"
    "  mov.u32   %r308, %r311;\n"
    "$L__BB28_56:\n"
    "  ld.shared.f32   %f51, [_ZZ14qs_eval_logitsE7sm_cmax+12];\n"
    "  setp.gt.f32   %p106, %f51, %f350;\n"
    "  @%p106 bra   $L__BB28_58;\n"
    "  bra.uni   $L__BB28_57;\n"
    "$L__BB28_58:\n"
    "  ld.shared.u32   %r313, [_ZZ14qs_eval_logitsE7sm_carg+12];\n"
    "  bra.uni   $L__BB28_59;\n"
    "$L__BB28_57:\n"
    "  setp.eq.f32   %p107, %f51, %f350;\n"
    "  ld.shared.u32   %r313, [_ZZ14qs_eval_logitsE7sm_carg+12];\n"
    "  setp.lt.u32   %p108, %r313, %r310;\n"
    "  and.pred    %p109, %p107, %p108;\n"
    "  @%p109 bra   $L__BB28_59;\n"
    "  bra.uni   $L__BB28_60;\n"
    "$L__BB28_59:\n"
    "  mov.f32   %f350, %f51;\n"
    "  mov.u32   %r310, %r313;\n"
    "$L__BB28_60:\n"
    "  ld.shared.f32   %f53, [_ZZ14qs_eval_logitsE7sm_rmax+16];\n"
    "  setp.gt.f32   %p110, %f53, %f349;\n"
    "  @%p110 bra   $L__BB28_62;\n"
    "  bra.uni   $L__BB28_61;\n"
    "$L__BB28_62:\n"
    "  ld.shared.u32   %r315, [_ZZ14qs_eval_logitsE7sm_rarg+16];\n"
    "  bra.uni   $L__BB28_63;\n"
    "$L__BB28_61:\n"
    "  setp.eq.f32   %p111, %f53, %f349;\n"
    "  ld.shared.u32   %r315, [_ZZ14qs_eval_logitsE7sm_rarg+16];\n"
    "  setp.lt.u32   %p112, %r315, %r308;\n"
    "  and.pred    %p113, %p111, %p112;\n"
    "  @%p113 bra   $L__BB28_63;\n"
    "  bra.uni   $L__BB28_64;\n"
    "$L__BB28_63:\n"
    "  mov.f32   %f349, %f53;\n"
    "  mov.u32   %r308, %r315;\n"
    "$L__BB28_64:\n"
    "  ld.shared.f32   %f55, [_ZZ14qs_eval_logitsE7sm_cmax+16];\n"
    "  setp.gt.f32   %p114, %f55, %f350;\n"
    "  @%p114 bra   $L__BB28_66;\n"
    "  bra.uni   $L__BB28_65;\n"
    "$L__BB28_66:\n"
    "  ld.shared.u32   %r317, [_ZZ14qs_eval_logitsE7sm_carg+16];\n"
    "  bra.uni   $L__BB28_67;\n"
    "$L__BB28_65:\n"
    "  setp.eq.f32   %p115, %f55, %f350;\n"
    "  ld.shared.u32   %r317, [_ZZ14qs_eval_logitsE7sm_carg+16];\n"
    "  setp.lt.u32   %p116, %r317, %r310;\n"
    "  and.pred    %p117, %p115, %p116;\n"
    "  @%p117 bra   $L__BB28_67;\n"
    "  bra.uni   $L__BB28_68;\n"
    "$L__BB28_67:\n"
    "  mov.f32   %f350, %f55;\n"
    "  mov.u32   %r310, %r317;\n"
    "$L__BB28_68:\n"
    "  ld.shared.f32   %f57, [_ZZ14qs_eval_logitsE7sm_rmax+20];\n"
    "  setp.gt.f32   %p118, %f57, %f349;\n"
    "  @%p118 bra   $L__BB28_70;\n"
    "  bra.uni   $L__BB28_69;\n"
    "$L__BB28_70:\n"
    "  ld.shared.u32   %r319, [_ZZ14qs_eval_logitsE7sm_rarg+20];\n"
    "  bra.uni   $L__BB28_71;\n"
    "$L__BB28_69:\n"
    "  setp.eq.f32   %p119, %f57, %f349;\n"
    "  ld.shared.u32   %r319, [_ZZ14qs_eval_logitsE7sm_rarg+20];\n"
    "  setp.lt.u32   %p120, %r319, %r308;\n"
    "  and.pred    %p121, %p119, %p120;\n"
    "  @%p121 bra   $L__BB28_71;\n"
    "  bra.uni   $L__BB28_72;\n"
    "$L__BB28_71:\n"
    "  mov.f32   %f349, %f57;\n"
    "  mov.u32   %r308, %r319;\n"
    "$L__BB28_72:\n"
    "  ld.shared.f32   %f59, [_ZZ14qs_eval_logitsE7sm_cmax+20];\n"
    "  setp.gt.f32   %p122, %f59, %f350;\n"
    "  @%p122 bra   $L__BB28_74;\n"
    "  bra.uni   $L__BB28_73;\n"
    "$L__BB28_74:\n"
    "  ld.shared.u32   %r321, [_ZZ14qs_eval_logitsE7sm_carg+20];\n"
    "  bra.uni   $L__BB28_75;\n"
    "$L__BB28_73:\n"
    "  setp.eq.f32   %p123, %f59, %f350;\n"
    "  ld.shared.u32   %r321, [_ZZ14qs_eval_logitsE7sm_carg+20];\n"
    "  setp.lt.u32   %p124, %r321, %r310;\n"
    "  and.pred    %p125, %p123, %p124;\n"
    "  @%p125 bra   $L__BB28_75;\n"
    "  bra.uni   $L__BB28_76;\n"
    "$L__BB28_75:\n"
    "  mov.f32   %f350, %f59;\n"
    "  mov.u32   %r310, %r321;\n"
    "$L__BB28_76:\n"
    "  ld.shared.f32   %f61, [_ZZ14qs_eval_logitsE7sm_rmax+24];\n"
    "  setp.gt.f32   %p126, %f61, %f349;\n"
    "  @%p126 bra   $L__BB28_78;\n"
    "  bra.uni   $L__BB28_77;\n"
    "$L__BB28_78:\n"
    "  ld.shared.u32   %r323, [_ZZ14qs_eval_logitsE7sm_rarg+24];\n"
    "  bra.uni   $L__BB28_79;\n"
    "$L__BB28_77:\n"
    "  setp.eq.f32   %p127, %f61, %f349;\n"
    "  ld.shared.u32   %r323, [_ZZ14qs_eval_logitsE7sm_rarg+24];\n"
    "  setp.lt.u32   %p128, %r323, %r308;\n"
    "  and.pred    %p129, %p127, %p128;\n"
    "  @%p129 bra   $L__BB28_79;\n"
    "  bra.uni   $L__BB28_80;\n"
    "$L__BB28_79:\n"
    "  mov.f32   %f349, %f61;\n"
    "  mov.u32   %r308, %r323;\n"
    "$L__BB28_80:\n"
    "  ld.shared.f32   %f63, [_ZZ14qs_eval_logitsE7sm_cmax+24];\n"
    "  setp.gt.f32   %p130, %f63, %f350;\n"
    "  @%p130 bra   $L__BB28_82;\n"
    "  bra.uni   $L__BB28_81;\n"
    "$L__BB28_82:\n"
    "  ld.shared.u32   %r325, [_ZZ14qs_eval_logitsE7sm_carg+24];\n"
    "  bra.uni   $L__BB28_83;\n"
    "$L__BB28_81:\n"
    "  setp.eq.f32   %p131, %f63, %f350;\n"
    "  ld.shared.u32   %r325, [_ZZ14qs_eval_logitsE7sm_carg+24];\n"
    "  setp.lt.u32   %p132, %r325, %r310;\n"
    "  and.pred    %p133, %p131, %p132;\n"
    "  @%p133 bra   $L__BB28_83;\n"
    "  bra.uni   $L__BB28_84;\n"
    "$L__BB28_83:\n"
    "  mov.f32   %f350, %f63;\n"
    "  mov.u32   %r310, %r325;\n"
    "$L__BB28_84:\n"
    "  ld.shared.f32   %f65, [_ZZ14qs_eval_logitsE7sm_rmax+28];\n"
    "  setp.gt.f32   %p134, %f65, %f349;\n"
    "  @%p134 bra   $L__BB28_86;\n"
    "  bra.uni   $L__BB28_85;\n"
    "$L__BB28_86:\n"
    "  ld.shared.u32   %r327, [_ZZ14qs_eval_logitsE7sm_rarg+28];\n"
    "  bra.uni   $L__BB28_87;\n"
    "$L__BB28_85:\n"
    "  setp.eq.f32   %p135, %f65, %f349;\n"
    "  ld.shared.u32   %r327, [_ZZ14qs_eval_logitsE7sm_rarg+28];\n"
    "  setp.lt.u32   %p136, %r327, %r308;\n"
    "  and.pred    %p137, %p135, %p136;\n"
    "  @%p137 bra   $L__BB28_87;\n"
    "  bra.uni   $L__BB28_88;\n"
    "$L__BB28_87:\n"
    "  mov.f32   %f349, %f65;\n"
    "  mov.u32   %r308, %r327;\n"
    "$L__BB28_88:\n"
    "  ld.shared.f32   %f67, [_ZZ14qs_eval_logitsE7sm_cmax+28];\n"
    "  setp.gt.f32   %p138, %f67, %f350;\n"
    "  @%p138 bra   $L__BB28_90;\n"
    "  bra.uni   $L__BB28_89;\n"
    "$L__BB28_90:\n"
    "  ld.shared.u32   %r329, [_ZZ14qs_eval_logitsE7sm_carg+28];\n"
    "  bra.uni   $L__BB28_91;\n"
    "$L__BB28_89:\n"
    "  setp.eq.f32   %p139, %f67, %f350;\n"
    "  ld.shared.u32   %r329, [_ZZ14qs_eval_logitsE7sm_carg+28];\n"
    "  setp.lt.u32   %p140, %r329, %r310;\n"
    "  and.pred    %p141, %p139, %p140;\n"
    "  @%p141 bra   $L__BB28_91;\n"
    "  bra.uni   $L__BB28_92;\n"
    "$L__BB28_91:\n"
    "  mov.f32   %f350, %f67;\n"
    "  mov.u32   %r310, %r329;\n"
    "$L__BB28_92:\n"
    "  st.shared.f32   [_ZZ14qs_eval_logitsE7sm_rmax], %f349;\n"
    "  st.shared.u32   [_ZZ14qs_eval_logitsE7sm_rarg], %r308;\n"
    "  st.shared.f32   [_ZZ14qs_eval_logitsE7sm_cmax], %f350;\n"
    "  st.shared.u32   [_ZZ14qs_eval_logitsE7sm_carg], %r310;\n"
    "$L__BB28_93:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f69, [_ZZ14qs_eval_logitsE7sm_rmax];\n"
    "  ld.shared.f32   %f70, [_ZZ14qs_eval_logitsE7sm_cmax];\n"
    "  ld.shared.u32   %r109, [_ZZ14qs_eval_logitsE7sm_carg];\n"
    "  ld.shared.u32   %r110, [_ZZ14qs_eval_logitsE7sm_rarg];\n"
    "  cvt.u64.u32   %rd34, %r110;\n"
    "  add.s64   %rd5, %rd4, %rd34;\n"
    "  setp.eq.s32   %p142, %r136, 0;\n"
    "  @%p142 bra   $L__BB28_95;\n"
    "  shl.b64   %rd35, %rd5, 2;\n"
    "  add.s64   %rd36, %rd2, %rd35;\n"
    "  ld.global.nc.f32   %f361, [%rd36];\n"
    "  bra.uni   $L__BB28_96;\n"
    "$L__BB28_95:\n"
    "  shl.b64   %rd37, %rd5, 1;\n"
    "  add.s64   %rd38, %rd2, %rd37;\n"
    "  ld.global.nc.u16   %rs5, [%rd38];\n"
    "  cvt.u32.u16   %r208, %rs5;\n"
    "  shl.b32   %r207, %r208, 16;\n"
    "  mov.b32 %f361, %r207;\n"
    "$L__BB28_96:\n"
    "  mov.f32   %f369, 0f00000000;\n"
    "  mov.u32   %r337, 0;\n"
    "  mov.f32   %f370, %f369;\n"
    "  @%p28 bra   $L__BB28_114;\n"
    "  mov.u32   %r337, 0;\n"
    "  mov.f32   %f370, 0f00000000;\n"
    "  setp.eq.s32   %p144, %r135, 0;\n"
    "  @%p144 bra   $L__BB28_107;\n"
    "  @%p142 bra   $L__BB28_103;\n"
    "  mov.u32   %r331, %r139;\n"
    "  mov.f32   %f369, %f370;\n"
    "$L__BB28_100:\n"
    "  cvt.u64.u32   %rd39, %r331;\n"
    "  add.s64   %rd40, %rd4, %rd39;\n"
    "  shl.b64   %rd41, %rd40, 2;\n"
    "  add.s64   %rd42, %rd1, %rd41;\n"
    "  add.s64   %rd43, %rd2, %rd41;\n"
    "  ld.global.nc.f32   %f76, [%rd43];\n"
    "  ld.global.nc.f32   %f168, [%rd42];\n"
    "  sub.f32   %f159, %f168, %f69;\n"
    "  mov.f32   %f165, 0fC2B00000;\n"
    "  max.f32 %f158, %f159, %f165;\n"
    "  mul.f32   %f162, %f158, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f161, %f162;\n"
    "  add.f32   %f370, %f370, %f161;\n"
    "  sub.f32   %f164, %f76, %f70;\n"
    "  max.f32 %f163, %f164, %f165;\n"
    "  mul.f32   %f167, %f163, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f166, %f167;\n"
    "  add.f32   %f369, %f369, %f166;\n"
    "  setp.gt.f32   %p147, %f76, %f361;\n"
    "  mov.pred   %p190, -1;\n"
    "  @%p147 bra   $L__BB28_102;\n"
    "  setp.eq.f32   %p148, %f76, %f361;\n"
    "  setp.lt.u32   %p149, %r331, %r110;\n"
    "  and.pred    %p190, %p149, %p148;\n"
    "$L__BB28_102:\n"
    "  selp.u32   %r211, 1, 0, %p190;\n"
    "  add.s32   %r337, %r337, %r211;\n"
    "  add.s32   %r331, %r331, 256;\n"
    "  setp.lt.u32   %p150, %r331, %r134;\n"
    "  @%p150 bra   $L__BB28_100;\n"
    "  bra.uni   $L__BB28_114;\n"
    "$L__BB28_107:\n"
    "  mov.u32   %r335, %r139;\n"
    "  mov.f32   %f369, %f370;\n"
    "$L__BB28_108:\n"
    "  cvt.u64.u32   %rd50, %r335;\n"
    "  add.s64   %rd6, %rd4, %rd50;\n"
    "  shl.b64   %rd51, %rd6, 1;\n"
    "  add.s64   %rd52, %rd1, %rd51;\n"
    "  ld.global.nc.u16   %rs7, [%rd52];\n"
    "  cvt.u32.u16   %r218, %rs7;\n"
    "  shl.b32   %r217, %r218, 16;\n"
    "  mov.b32 %f185, %r217;\n"
    "  @%p142 bra   $L__BB28_110;\n"
    "  shl.b64   %rd53, %rd6, 2;\n"
    "  add.s64   %rd54, %rd2, %rd53;\n"
    "  ld.global.nc.f32   %f368, [%rd54];\n"
    "  bra.uni   $L__BB28_111;\n"
    "$L__BB28_110:\n"
    "  add.s64   %rd56, %rd2, %rd51;\n"
    "  ld.global.nc.u16   %rs8, [%rd56];\n"
    "  cvt.u32.u16   %r220, %rs8;\n"
    "  shl.b32   %r219, %r220, 16;\n"
    "  mov.b32 %f368, %r219;\n"
    "$L__BB28_111:\n"
    "  sub.f32   %f188, %f185, %f69;\n"
    "  mov.f32   %f194, 0fC2B00000;\n"
    "  max.f32 %f187, %f188, %f194;\n"
    "  mul.f32   %f191, %f187, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f190, %f191;\n"
    "  add.f32   %f370, %f370, %f190;\n"
    "  sub.f32   %f193, %f368, %f70;\n"
    "  max.f32 %f192, %f193, %f194;\n"
    "  mul.f32   %f196, %f192, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f195, %f196;\n"
    "  add.f32   %f369, %f369, %f195;\n"
    "  setp.gt.f32   %p158, %f368, %f361;\n"
    "  mov.pred   %p192, -1;\n"
    "  @%p158 bra   $L__BB28_113;\n"
    "  setp.eq.f32   %p159, %f368, %f361;\n"
    "  setp.lt.u32   %p160, %r335, %r110;\n"
    "  and.pred    %p192, %p160, %p159;\n"
    "$L__BB28_113:\n"
    "  selp.u32   %r221, 1, 0, %p192;\n"
    "  add.s32   %r337, %r337, %r221;\n"
    "  add.s32   %r335, %r335, 256;\n"
    "  setp.lt.u32   %p161, %r335, %r134;\n"
    "  @%p161 bra   $L__BB28_108;\n"
    "  bra.uni   $L__BB28_114;\n"
    "$L__BB28_103:\n"
    "  mov.u32   %r333, %r139;\n"
    "  mov.f32   %f369, %f370;\n"
    "$L__BB28_104:\n"
    "  cvt.u64.u32   %rd44, %r333;\n"
    "  add.s64   %rd45, %rd4, %rd44;\n"
    "  shl.b64   %rd46, %rd45, 2;\n"
    "  add.s64   %rd47, %rd1, %rd46;\n"
    "  ld.global.nc.f32   %f182, [%rd47];\n"
    "  shl.b64   %rd48, %rd45, 1;\n"
    "  add.s64   %rd49, %rd2, %rd48;\n"
    "  ld.global.nc.u16   %rs6, [%rd49];\n"
    "  cvt.u32.u16   %r214, %rs6;\n"
    "  shl.b32   %r213, %r214, 16;\n"
    "  mov.b32 %f171, %r213;\n"
    "  sub.f32   %f173, %f182, %f69;\n"
    "  mov.f32   %f179, 0fC2B00000;\n"
    "  max.f32 %f172, %f173, %f179;\n"
    "  mul.f32   %f176, %f172, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f175, %f176;\n"
    "  add.f32   %f370, %f370, %f175;\n"
    "  sub.f32   %f178, %f171, %f70;\n"
    "  max.f32 %f177, %f178, %f179;\n"
    "  mul.f32   %f181, %f177, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f180, %f181;\n"
    "  add.f32   %f369, %f369, %f180;\n"
    "  setp.gt.f32   %p152, %f171, %f361;\n"
    "  mov.pred   %p191, -1;\n"
    "  @%p152 bra   $L__BB28_106;\n"
    "  setp.eq.f32   %p153, %f171, %f361;\n"
    "  setp.lt.u32   %p154, %r333, %r110;\n"
    "  and.pred    %p191, %p154, %p153;\n"
    "$L__BB28_106:\n"
    "  selp.u32   %r215, 1, 0, %p191;\n"
    "  add.s32   %r337, %r337, %r215;\n"
    "  add.s32   %r333, %r333, 256;\n"
    "  setp.lt.u32   %p155, %r333, %r134;\n"
    "  @%p155 bra   $L__BB28_104;\n"
    "$L__BB28_114:\n"
    "  mov.u32   %r234, 16;\n"
    "  shfl.sync.bfly.b32 %f197, %f370, %r234, 0x1f, 0xffffffff;\n"
    "  add.f32   %f200, %f370, %f197;\n"
    "  mov.u32   %r237, 8;\n"
    "  shfl.sync.bfly.b32 %f199, %f200, %r237, 0x1f, 0xffffffff;\n"
    "  add.f32   %f202, %f200, %f199;\n"
    "  mov.u32   %r240, 4;\n"
    "  shfl.sync.bfly.b32 %f201, %f202, %r240, 0x1f, 0xffffffff;\n"
    "  add.f32   %f204, %f202, %f201;\n"
    "  mov.u32   %r243, 2;\n"
    "  shfl.sync.bfly.b32 %f203, %f204, %r243, 0x1f, 0xffffffff;\n"
    "  add.f32   %f206, %f204, %f203;\n"
    "  mov.u32   %r246, 1;\n"
    "  shfl.sync.bfly.b32 %f205, %f206, %r246, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %f207, %f369, %r234, 0x1f, 0xffffffff;\n"
    "  add.f32   %f210, %f369, %f207;\n"
    "  shfl.sync.bfly.b32 %f209, %f210, %r237, 0x1f, 0xffffffff;\n"
    "  add.f32   %f212, %f210, %f209;\n"
    "  shfl.sync.bfly.b32 %f211, %f212, %r240, 0x1f, 0xffffffff;\n"
    "  add.f32   %f214, %f212, %f211;\n"
    "  shfl.sync.bfly.b32 %f213, %f214, %r243, 0x1f, 0xffffffff;\n"
    "  add.f32   %f216, %f214, %f213;\n"
    "  shfl.sync.bfly.b32 %f215, %f216, %r246, 0x1f, 0xffffffff;\n"
    "  shfl.sync.bfly.b32 %r232, %r337, %r234, 0x1f, 0xffffffff;\n"
    "  add.s32   %r236, %r232, %r337;\n"
    "  shfl.sync.bfly.b32 %r235, %r236, %r237, 0x1f, 0xffffffff;\n"
    "  add.s32   %r239, %r235, %r236;\n"
    "  shfl.sync.bfly.b32 %r238, %r239, %r240, 0x1f, 0xffffffff;\n"
    "  add.s32   %r242, %r238, %r239;\n"
    "  shfl.sync.bfly.b32 %r241, %r242, %r243, 0x1f, 0xffffffff;\n"
    "  add.s32   %r245, %r241, %r242;\n"
    "  shfl.sync.bfly.b32 %r244, %r245, %r246, 0x1f, 0xffffffff;\n"
    "  add.s32   %r124, %r244, %r245;\n"
    "  add.f32   %f94, %f206, %f205;\n"
    "  add.f32   %f95, %f216, %f215;\n"
    "  @%p84 bra   $L__BB28_116;\n"
    "  shl.b32   %r247, %r3, 2;\n"
    "  mov.u32   %r248, _ZZ14qs_eval_logitsE7sm_rsum;\n"
    "  add.s32   %r249, %r248, %r247;\n"
    "  st.shared.f32   [%r249], %f94;\n"
    "  mov.u32   %r250, _ZZ14qs_eval_logitsE7sm_csum;\n"
    "  add.s32   %r251, %r250, %r247;\n"
    "  st.shared.f32   [%r251], %f95;\n"
    "  mov.u32   %r252, _ZZ14qs_eval_logitsE7sm_rank;\n"
    "  add.s32   %r253, %r252, %r247;\n"
    "  st.shared.u32   [%r253], %r124;\n"
    "$L__BB28_116:\n"
    "  bar.sync 0;\n"
    "  @%p85 bra   $L__BB28_118;\n"
    "  ld.shared.f32   %f217, [_ZZ14qs_eval_logitsE7sm_rsum];\n"
    "  add.f32   %f218, %f217, 0f00000000;\n"
    "  ld.shared.f32   %f219, [_ZZ14qs_eval_logitsE7sm_csum];\n"
    "  add.f32   %f220, %f219, 0f00000000;\n"
    "  ld.shared.f32   %f221, [_ZZ14qs_eval_logitsE7sm_rsum+4];\n"
    "  add.f32   %f222, %f218, %f221;\n"
    "  ld.shared.f32   %f223, [_ZZ14qs_eval_logitsE7sm_csum+4];\n"
    "  add.f32   %f224, %f220, %f223;\n"
    "  ld.shared.u32   %r254, [_ZZ14qs_eval_logitsE7sm_rank+4];\n"
    "  ld.shared.u32   %r255, [_ZZ14qs_eval_logitsE7sm_rank];\n"
    "  add.s32   %r256, %r254, %r255;\n"
    "  ld.shared.f32   %f225, [_ZZ14qs_eval_logitsE7sm_rsum+8];\n"
    "  add.f32   %f226, %f222, %f225;\n"
    "  ld.shared.f32   %f227, [_ZZ14qs_eval_logitsE7sm_csum+8];\n"
    "  add.f32   %f228, %f224, %f227;\n"
    "  ld.shared.u32   %r257, [_ZZ14qs_eval_logitsE7sm_rank+8];\n"
    "  add.s32   %r258, %r257, %r256;\n"
    "  ld.shared.f32   %f229, [_ZZ14qs_eval_logitsE7sm_rsum+12];\n"
    "  add.f32   %f230, %f226, %f229;\n"
    "  ld.shared.f32   %f231, [_ZZ14qs_eval_logitsE7sm_csum+12];\n"
    "  add.f32   %f232, %f228, %f231;\n"
    "  ld.shared.u32   %r259, [_ZZ14qs_eval_logitsE7sm_rank+12];\n"
    "  add.s32   %r260, %r259, %r258;\n"
    "  ld.shared.f32   %f233, [_ZZ14qs_eval_logitsE7sm_rsum+16];\n"
    "  add.f32   %f234, %f230, %f233;\n"
    "  ld.shared.f32   %f235, [_ZZ14qs_eval_logitsE7sm_csum+16];\n"
    "  add.f32   %f236, %f232, %f235;\n"
    "  ld.shared.u32   %r261, [_ZZ14qs_eval_logitsE7sm_rank+16];\n"
    "  add.s32   %r262, %r261, %r260;\n"
    "  ld.shared.f32   %f237, [_ZZ14qs_eval_logitsE7sm_rsum+20];\n"
    "  add.f32   %f238, %f234, %f237;\n"
    "  ld.shared.f32   %f239, [_ZZ14qs_eval_logitsE7sm_csum+20];\n"
    "  add.f32   %f240, %f236, %f239;\n"
    "  ld.shared.u32   %r263, [_ZZ14qs_eval_logitsE7sm_rank+20];\n"
    "  add.s32   %r264, %r263, %r262;\n"
    "  ld.shared.f32   %f241, [_ZZ14qs_eval_logitsE7sm_rsum+24];\n"
    "  add.f32   %f242, %f238, %f241;\n"
    "  ld.shared.f32   %f243, [_ZZ14qs_eval_logitsE7sm_csum+24];\n"
    "  add.f32   %f244, %f240, %f243;\n"
    "  ld.shared.u32   %r265, [_ZZ14qs_eval_logitsE7sm_rank+24];\n"
    "  add.s32   %r266, %r265, %r264;\n"
    "  ld.shared.f32   %f245, [_ZZ14qs_eval_logitsE7sm_rsum+28];\n"
    "  add.f32   %f246, %f242, %f245;\n"
    "  ld.shared.f32   %f247, [_ZZ14qs_eval_logitsE7sm_csum+28];\n"
    "  add.f32   %f248, %f244, %f247;\n"
    "  ld.shared.u32   %r267, [_ZZ14qs_eval_logitsE7sm_rank+28];\n"
    "  add.s32   %r268, %r267, %r266;\n"
    "  st.shared.f32   [_ZZ14qs_eval_logitsE7sm_rsum], %f246;\n"
    "  st.shared.f32   [_ZZ14qs_eval_logitsE7sm_csum], %f248;\n"
    "  st.shared.u32   [_ZZ14qs_eval_logitsE7sm_rank], %r268;\n"
    "$L__BB28_118:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f250, [_ZZ14qs_eval_logitsE7sm_rsum];\n"
    "  lg2.approx.f32 %f249, %f250;\n"
    "  fma.rn.f32   %f96, %f249, 0f3F317218, %f69;\n"
    "  ld.shared.f32   %f252, [_ZZ14qs_eval_logitsE7sm_csum];\n"
    "  lg2.approx.f32 %f251, %f252;\n"
    "  fma.rn.f32   %f97, %f251, 0f3F317218, %f70;\n"
    "  mov.f32   %f254, 0f3F800000;\n"
    "  div.rn.f32 %f253, %f254, %f250;\n"
    "  mov.f32   %f375, 0f00000000;\n"
    "  @%p28 bra   $L__BB28_126;\n"
    "  mov.f32   %f375, 0f00000000;\n"
    "  setp.eq.s32   %p165, %r135, 0;\n"
    "  @%p165 bra   $L__BB28_123;\n"
    "  @%p142 bra   $L__BB28_122;\n"
    "$L__BB28_121:\n"
    "  cvt.u64.u32   %rd57, %r139;\n"
    "  add.s64   %rd58, %rd4, %rd57;\n"
    "  shl.b64   %rd59, %rd58, 2;\n"
    "  add.s64   %rd60, %rd1, %rd59;\n"
    "  add.s64   %rd61, %rd2, %rd59;\n"
    "  ld.global.nc.f32   %f263, [%rd61];\n"
    "  ld.global.nc.f32   %f264, [%rd60];\n"
    "  sub.f32   %f259, %f264, %f69;\n"
    "  mov.f32   %f260, 0fC2B00000;\n"
    "  max.f32 %f258, %f259, %f260;\n"
    "  mul.f32   %f262, %f258, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f261, %f262;\n"
    "  mul.f32   %f265, %f253, %f261;\n"
    "  sub.f32   %f266, %f264, %f96;\n"
    "  sub.f32   %f267, %f263, %f97;\n"
    "  sub.f32   %f268, %f266, %f267;\n"
    "  fma.rn.f32   %f375, %f268, %f265, %f375;\n"
    "  add.s32   %r139, %r139, 256;\n"
    "  setp.lt.u32   %p167, %r139, %r134;\n"
    "  @%p167 bra   $L__BB28_121;\n"
    "  bra.uni   $L__BB28_126;\n"
    "$L__BB28_122:\n"
    "  cvt.u64.u32   %rd62, %r139;\n"
    "  add.s64   %rd63, %rd4, %rd62;\n"
    "  shl.b64   %rd64, %rd63, 2;\n"
    "  add.s64   %rd65, %rd1, %rd64;\n"
    "  ld.global.nc.f32   %f276, [%rd65];\n"
    "  shl.b64   %rd66, %rd63, 1;\n"
    "  add.s64   %rd67, %rd2, %rd66;\n"
    "  ld.global.nc.u16   %rs9, [%rd67];\n"
    "  cvt.u32.u16   %r270, %rs9;\n"
    "  shl.b32   %r269, %r270, 16;\n"
    "  mov.b32 %f270, %r269;\n"
    "  sub.f32   %f272, %f276, %f69;\n"
    "  mov.f32   %f273, 0fC2B00000;\n"
    "  max.f32 %f271, %f272, %f273;\n"
    "  mul.f32   %f275, %f271, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f274, %f275;\n"
    "  mul.f32   %f277, %f253, %f274;\n"
    "  sub.f32   %f278, %f276, %f96;\n"
    "  sub.f32   %f279, %f270, %f97;\n"
    "  sub.f32   %f280, %f278, %f279;\n"
    "  fma.rn.f32   %f375, %f280, %f277, %f375;\n"
    "  add.s32   %r139, %r139, 256;\n"
    "  setp.lt.u32   %p168, %r139, %r134;\n"
    "  @%p168 bra   $L__BB28_122;\n"
    "  bra.uni   $L__BB28_126;\n"
    "$L__BB28_123:\n"
    "  @%p142 bra   $L__BB28_125;\n"
    "$L__BB28_124:\n"
    "  cvt.u64.u32   %rd68, %r139;\n"
    "  add.s64   %rd69, %rd4, %rd68;\n"
    "  shl.b64   %rd70, %rd69, 1;\n"
    "  add.s64   %rd71, %rd1, %rd70;\n"
    "  ld.global.nc.u16   %rs10, [%rd71];\n"
    "  cvt.u32.u16   %r272, %rs10;\n"
    "  shl.b32   %r271, %r272, 16;\n"
    "  mov.b32 %f282, %r271;\n"
    "  shl.b64   %rd72, %rd69, 2;\n"
    "  add.s64   %rd73, %rd2, %rd72;\n"
    "  ld.global.nc.f32   %f288, [%rd73];\n"
    "  sub.f32   %f284, %f282, %f69;\n"
    "  mov.f32   %f285, 0fC2B00000;\n"
    "  max.f32 %f283, %f284, %f285;\n"
    "  mul.f32   %f287, %f283, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f286, %f287;\n"
    "  mul.f32   %f289, %f253, %f286;\n"
    "  sub.f32   %f290, %f282, %f96;\n"
    "  sub.f32   %f291, %f288, %f97;\n"
    "  sub.f32   %f292, %f290, %f291;\n"
    "  fma.rn.f32   %f375, %f292, %f289, %f375;\n"
    "  add.s32   %r139, %r139, 256;\n"
    "  setp.lt.u32   %p170, %r139, %r134;\n"
    "  @%p170 bra   $L__BB28_124;\n"
    "  bra.uni   $L__BB28_126;\n"
    "$L__BB28_125:\n"
    "  cvt.u64.u32   %rd74, %r139;\n"
    "  add.s64   %rd75, %rd4, %rd74;\n"
    "  shl.b64   %rd76, %rd75, 1;\n"
    "  add.s64   %rd77, %rd1, %rd76;\n"
    "  ld.global.nc.u16   %rs11, [%rd77];\n"
    "  cvt.u32.u16   %r275, %rs11;\n"
    "  shl.b32   %r273, %r275, 16;\n"
    "  mov.b32 %f294, %r273;\n"
    "  add.s64   %rd78, %rd2, %rd76;\n"
    "  ld.global.nc.u16   %rs12, [%rd78];\n"
    "  cvt.u32.u16   %r276, %rs12;\n"
    "  shl.b32   %r274, %r276, 16;\n"
    "  mov.b32 %f295, %r274;\n"
    "  sub.f32   %f297, %f294, %f69;\n"
    "  mov.f32   %f298, 0fC2B00000;\n"
    "  max.f32 %f296, %f297, %f298;\n"
    "  mul.f32   %f300, %f296, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f299, %f300;\n"
    "  mul.f32   %f301, %f253, %f299;\n"
    "  sub.f32   %f302, %f294, %f96;\n"
    "  sub.f32   %f303, %f295, %f97;\n"
    "  sub.f32   %f304, %f302, %f303;\n"
    "  fma.rn.f32   %f375, %f304, %f301, %f375;\n"
    "  add.s32   %r139, %r139, 256;\n"
    "  setp.lt.u32   %p171, %r139, %r134;\n"
    "  @%p171 bra   $L__BB28_125;\n"
    "$L__BB28_126:\n"
    "  mov.u32   %r277, 16;\n"
    "  shfl.sync.bfly.b32 %f305, %f375, %r277, 0x1f, 0xffffffff;\n"
    "  add.f32   %f308, %f375, %f305;\n"
    "  mov.u32   %r278, 8;\n"
    "  shfl.sync.bfly.b32 %f307, %f308, %r278, 0x1f, 0xffffffff;\n"
    "  add.f32   %f310, %f308, %f307;\n"
    "  mov.u32   %r279, 4;\n"
    "  shfl.sync.bfly.b32 %f309, %f310, %r279, 0x1f, 0xffffffff;\n"
    "  add.f32   %f312, %f310, %f309;\n"
    "  mov.u32   %r280, 2;\n"
    "  shfl.sync.bfly.b32 %f311, %f312, %r280, 0x1f, 0xffffffff;\n"
    "  add.f32   %f314, %f312, %f311;\n"
    "  mov.u32   %r281, 1;\n"
    "  shfl.sync.bfly.b32 %f313, %f314, %r281, 0x1f, 0xffffffff;\n"
    "  add.f32   %f108, %f314, %f313;\n"
    "  @%p84 bra   $L__BB28_128;\n"
    "  shl.b32   %r282, %r3, 2;\n"
    "  mov.u32   %r283, _ZZ14qs_eval_logitsE5sm_kl;\n"
    "  add.s32   %r284, %r283, %r282;\n"
    "  st.shared.f32   [%r284], %f108;\n"
    "$L__BB28_128:\n"
    "  bar.sync 0;\n"
    "  @%p85 bra   $L__BB28_135;\n"
    "  ld.shared.f32   %f316, [_ZZ14qs_eval_logitsE5sm_kl];\n"
    "  add.f32   %f317, %f316, 0f00000000;\n"
    "  mov.f32   %f315, 0f00000000;\n"
    "  ld.shared.f32   %f318, [_ZZ14qs_eval_logitsE5sm_kl+4];\n"
    "  add.f32   %f319, %f317, %f318;\n"
    "  ld.shared.f32   %f320, [_ZZ14qs_eval_logitsE5sm_kl+8];\n"
    "  add.f32   %f321, %f319, %f320;\n"
    "  ld.shared.f32   %f322, [_ZZ14qs_eval_logitsE5sm_kl+12];\n"
    "  add.f32   %f323, %f321, %f322;\n"
    "  ld.shared.f32   %f324, [_ZZ14qs_eval_logitsE5sm_kl+16];\n"
    "  add.f32   %f325, %f323, %f324;\n"
    "  ld.shared.f32   %f326, [_ZZ14qs_eval_logitsE5sm_kl+20];\n"
    "  add.f32   %f327, %f325, %f326;\n"
    "  ld.shared.f32   %f328, [_ZZ14qs_eval_logitsE5sm_kl+24];\n"
    "  add.f32   %f329, %f327, %f328;\n"
    "  ld.shared.f32   %f330, [_ZZ14qs_eval_logitsE5sm_kl+28];\n"
    "  add.f32   %f109, %f329, %f330;\n"
    "  cvta.to.global.u64   %rd79, %rd8;\n"
    "  shl.b64   %rd80, %rd3, 2;\n"
    "  add.s64   %rd81, %rd79, %rd80;\n"
    "  ld.global.nc.u32   %r133, [%rd81];\n"
    "  setp.lt.s32   %p174, %r133, 0;\n"
    "  setp.ge.u32   %p175, %r133, %r134;\n"
    "  or.pred    %p176, %p174, %p175;\n"
    "  mov.f32   %f377, %f315;\n"
    "  @%p176 bra   $L__BB28_134;\n"
    "  cvt.u64.u32   %rd82, %r133;\n"
    "  add.s64   %rd7, %rd4, %rd82;\n"
    "  @%p142 bra   $L__BB28_132;\n"
    "  shl.b64   %rd83, %rd7, 2;\n"
    "  add.s64   %rd84, %rd2, %rd83;\n"
    "  ld.global.nc.f32   %f376, [%rd84];\n"
    "  bra.uni   $L__BB28_133;\n"
    "$L__BB28_132:\n"
    "  shl.b64   %rd85, %rd7, 1;\n"
    "  add.s64   %rd86, %rd2, %rd85;\n"
    "  ld.global.nc.u16   %rs13, [%rd86];\n"
    "  cvt.u32.u16   %r286, %rs13;\n"
    "  shl.b32   %r285, %r286, 16;\n"
    "  mov.b32 %f376, %r285;\n"
    "$L__BB28_133:\n"
    "  sub.f32   %f377, %f97, %f376;\n"
    "$L__BB28_134:\n"
    "  shl.b32   %r287, %r137, 2;\n"
    "  cvta.to.global.u64   %rd87, %rd9;\n"
    "  mul.wide.u32   %rd88, %r287, 4;\n"
    "  add.s64   %rd89, %rd87, %rd88;\n"
    "  st.global.f32   [%rd89], %f377;\n"
    "  max.f32 %f332, %f109, %f315;\n"
    "  st.global.f32   [%rd89+4], %f332;\n"
    "  setp.eq.s32   %p178, %r109, %r110;\n"
    "  selp.f32   %f335, 0f3F800000, 0f00000000, %p178;\n"
    "  st.global.f32   [%rd89+8], %f335;\n"
    "  ld.shared.u32   %r288, [_ZZ14qs_eval_logitsE7sm_rank];\n"
    "  setp.lt.u32   %p179, %r288, 5;\n"
    "  selp.f32   %f336, 0f3F800000, 0f00000000, %p179;\n"
    "  st.global.f32   [%rd89+12], %f336;\n"
    "$L__BB28_135:\n"
    "  ret;\n"
    "}\n"
    ".visible .entry qs_kl_distill_bwd(\n"
    "  .param .u64 qs_kl_distill_bwd_param_0,\n"
    "  .param .u64 qs_kl_distill_bwd_param_1,\n"
    "  .param .u64 qs_kl_distill_bwd_param_2,\n"
    "  .param .u64 qs_kl_distill_bwd_param_3,\n"
    "  .param .u64 qs_kl_distill_bwd_param_4,\n"
    "  .param .u32 qs_kl_distill_bwd_param_5,\n"
    "  .param .u32 qs_kl_distill_bwd_param_6,\n"
    "  .param .u32 qs_kl_distill_bwd_param_7,\n"
    "  .param .u32 qs_kl_distill_bwd_param_8,\n"
    "  .param .u32 qs_kl_distill_bwd_param_9,\n"
    "  .param .f32 qs_kl_distill_bwd_param_10,\n"
    "  .param .f32 qs_kl_distill_bwd_param_11\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<43>;\n"
    "  .reg .b16   %rs<15>;\n"
    "  .reg .f32   %f<408>;\n"
    "  .reg .b32   %r<119>;\n"
    "  .reg .b64   %rd<94>;\n"
    "  .shared .align 4 .b8 _ZZ17qs_kl_distill_bwdE7sm_smax[32];\n"
    "  .shared .align 4 .b8 _ZZ17qs_kl_distill_bwdE7sm_tmax[32];\n"
    "  .shared .align 4 .b8 _ZZ17qs_kl_distill_bwdE7sm_ssum[32];\n"
    "  .shared .align 4 .b8 _ZZ17qs_kl_distill_bwdE7sm_tsum[32];\n"
    "  .shared .align 4 .b8 _ZZ17qs_kl_distill_bwdE5sm_kl[32];\n"
    "  ld.param.u64   %rd13, [qs_kl_distill_bwd_param_0];\n"
    "  ld.param.u64   %rd14, [qs_kl_distill_bwd_param_1];\n"
    "  ld.param.u64   %rd11, [qs_kl_distill_bwd_param_2];\n"
    "  ld.param.u64   %rd15, [qs_kl_distill_bwd_param_3];\n"
    "  ld.param.u64   %rd12, [qs_kl_distill_bwd_param_4];\n"
    "  ld.param.u32   %r38, [qs_kl_distill_bwd_param_5];\n"
    "  ld.param.u32   %r33, [qs_kl_distill_bwd_param_6];\n"
    "  ld.param.u32   %r34, [qs_kl_distill_bwd_param_7];\n"
    "  ld.param.u32   %r35, [qs_kl_distill_bwd_param_8];\n"
    "  ld.param.u32   %r36, [qs_kl_distill_bwd_param_9];\n"
    "  ld.param.f32   %f66, [qs_kl_distill_bwd_param_10];\n"
    "  ld.param.f32   %f67, [qs_kl_distill_bwd_param_11];\n"
    "  cvta.to.global.u64   %rd1, %rd15;\n"
    "  cvta.to.global.u64   %rd2, %rd14;\n"
    "  cvta.to.global.u64   %rd3, %rd13;\n"
    "  mov.u32 %r37, %ctaid.x;\n"
    "  setp.ge.u32   %p1, %r37, %r38;\n"
    "  @%p1 bra   $L__BB29_68;\n"
    "  cvta.to.global.u64   %rd16, %rd11;\n"
    "  mov.u32 %r114, %tid.x;\n"
    "  shr.u32   %r3, %r114, 5;\n"
    "  and.b32    %r4, %r114, 31;\n"
    "  mul.wide.u32   %rd4, %r37, %r33;\n"
    "  mul.wide.u32   %rd17, %r37, 4;\n"
    "  add.s64   %rd18, %rd16, %rd17;\n"
    "  ld.global.nc.u32   %r40, [%rd18];\n"
    "  cvt.u64.u32   %rd5, %r40;\n"
    "  setp.lt.s32   %p2, %r40, 0;\n"
    "  setp.ge.u32   %p3, %r40, %r33;\n"
    "  or.pred    %p4, %p2, %p3;\n"
    "  cvta.to.global.u64   %rd19, %rd12;\n"
    "  add.s64   %rd6, %rd19, %rd17;\n"
    "  @%p4 bra   $L__BB29_60;\n"
    "  bra.uni   $L__BB29_2;\n"
    "$L__BB29_60:\n"
    "  setp.ge.u32   %p38, %r114, %r33;\n"
    "  @%p38 bra   $L__BB29_66;\n"
    "  setp.eq.s32   %p39, %r36, 0;\n"
    "  @%p39 bra   $L__BB29_64;\n"
    "  mov.u32   %r117, %r114;\n"
    "$L__BB29_63:\n"
    "  cvt.u64.u32   %rd86, %r117;\n"
    "  add.s64   %rd87, %rd4, %rd86;\n"
    "  shl.b64   %rd88, %rd87, 2;\n"
    "  add.s64   %rd89, %rd1, %rd88;\n"
    "  mov.u32   %r104, 0;\n"
    "  st.global.u32   [%rd89], %r104;\n"
    "  add.s32   %r117, %r117, 256;\n"
    "  setp.lt.u32   %p40, %r117, %r33;\n"
    "  @%p40 bra   $L__BB29_63;\n"
    "  bra.uni   $L__BB29_66;\n"
    "$L__BB29_2:\n"
    "  setp.ge.u32   %p5, %r114, %r33;\n"
    "  mov.f32   %f391, 0fFF7FFFFF;\n"
    "  mov.f32   %f392, %f391;\n"
    "  @%p5 bra   $L__BB29_14;\n"
    "  mov.f32   %f392, 0fFF7FFFFF;\n"
    "  setp.eq.s32   %p6, %r34, 0;\n"
    "  @%p6 bra   $L__BB29_9;\n"
    "  setp.eq.s32   %p7, %r35, 0;\n"
    "  @%p7 bra   $L__BB29_7;\n"
    "  mov.u32   %r106, %r114;\n"
    "  mov.f32   %f391, %f392;\n"
    "$L__BB29_6:\n"
    "  cvt.u64.u32   %rd20, %r106;\n"
    "  add.s64   %rd21, %rd4, %rd20;\n"
    "  shl.b64   %rd22, %rd21, 2;\n"
    "  add.s64   %rd23, %rd3, %rd22;\n"
    "  ld.global.nc.f32   %f74, [%rd23];\n"
    "  max.f32 %f391, %f391, %f74;\n"
    "  add.s64   %rd24, %rd2, %rd22;\n"
    "  ld.global.nc.f32   %f77, [%rd24];\n"
    "  max.f32 %f392, %f392, %f77;\n"
    "  add.s32   %r106, %r106, 256;\n"
    "  setp.lt.u32   %p8, %r106, %r33;\n"
    "  @%p8 bra   $L__BB29_6;\n"
    "  bra.uni   $L__BB29_14;\n"
    "$L__BB29_64:\n"
    "  mov.u32   %r118, %r114;\n"
    "$L__BB29_65:\n"
    "  cvt.u64.u32   %rd90, %r118;\n"
    "  add.s64   %rd91, %rd4, %rd90;\n"
    "  shl.b64   %rd92, %rd91, 1;\n"
    "  add.s64   %rd93, %rd1, %rd92;\n"
    "  mov.u16   %rs14, 0;\n"
    "  st.global.u16   [%rd93], %rs14;\n"
    "  add.s32   %r118, %r118, 256;\n"
    "  setp.lt.u32   %p41, %r118, %r33;\n"
    "  @%p41 bra   $L__BB29_65;\n"
    "$L__BB29_66:\n"
    "  setp.ne.s32   %p42, %r114, 0;\n"
    "  @%p42 bra   $L__BB29_68;\n"
    "  mov.u32   %r105, 0;\n"
    "  st.global.u32   [%rd6], %r105;\n"
    "  bra.uni   $L__BB29_68;\n"
    "$L__BB29_9:\n"
    "  setp.eq.s32   %p10, %r35, 0;\n"
    "  @%p10 bra   $L__BB29_12;\n"
    "  mov.u32   %r108, %r114;\n"
    "  mov.f32   %f391, %f392;\n"
    "$L__BB29_11:\n"
    "  cvt.u64.u32   %rd31, %r108;\n"
    "  add.s64   %rd32, %rd4, %rd31;\n"
    "  shl.b64   %rd33, %rd32, 1;\n"
    "  add.s64   %rd34, %rd3, %rd33;\n"
    "  ld.global.nc.u16   %rs2, [%rd34];\n"
    "  cvt.u32.u16   %r44, %rs2;\n"
    "  shl.b32   %r43, %r44, 16;\n"
    "  mov.b32 %f89, %r43;\n"
    "  max.f32 %f391, %f391, %f89;\n"
    "  shl.b64   %rd35, %rd32, 2;\n"
    "  add.s64   %rd36, %rd2, %rd35;\n"
    "  ld.global.nc.f32   %f95, [%rd36];\n"
    "  max.f32 %f392, %f392, %f95;\n"
    "  add.s32   %r108, %r108, 256;\n"
    "  setp.lt.u32   %p11, %r108, %r33;\n"
    "  @%p11 bra   $L__BB29_11;\n"
    "  bra.uni   $L__BB29_14;\n"
    "$L__BB29_7:\n"
    "  mov.u32   %r107, %r114;\n"
    "  mov.f32   %f391, %f392;\n"
    "$L__BB29_8:\n"
    "  cvt.u64.u32   %rd25, %r107;\n"
    "  add.s64   %rd26, %rd4, %rd25;\n"
    "  shl.b64   %rd27, %rd26, 2;\n"
    "  add.s64   %rd28, %rd3, %rd27;\n"
    "  ld.global.nc.f32   %f82, [%rd28];\n"
    "  max.f32 %f391, %f391, %f82;\n"
    "  shl.b64   %rd29, %rd26, 1;\n"
    "  add.s64   %rd30, %rd2, %rd29;\n"
    "  ld.global.nc.u16   %rs1, [%rd30];\n"
    "  cvt.u32.u16   %r42, %rs1;\n"
    "  shl.b32   %r41, %r42, 16;\n"
    "  mov.b32 %f83, %r41;\n"
    "  max.f32 %f392, %f392, %f83;\n"
    "  add.s32   %r107, %r107, 256;\n"
    "  setp.lt.u32   %p9, %r107, %r33;\n"
    "  @%p9 bra   $L__BB29_8;\n"
    "  bra.uni   $L__BB29_14;\n"
    "$L__BB29_12:\n"
    "  mov.u32   %r109, %r114;\n"
    "  mov.f32   %f391, %f392;\n"
    "$L__BB29_13:\n"
    "  cvt.u64.u32   %rd37, %r109;\n"
    "  add.s64   %rd38, %rd4, %rd37;\n"
    "  shl.b64   %rd39, %rd38, 1;\n"
    "  add.s64   %rd40, %rd3, %rd39;\n"
    "  ld.global.nc.u16   %rs3, [%rd40];\n"
    "  cvt.u32.u16   %r47, %rs3;\n"
    "  shl.b32   %r45, %r47, 16;\n"
    "  mov.b32 %f98, %r45;\n"
    "  max.f32 %f391, %f391, %f98;\n"
    "  add.s64   %rd41, %rd2, %rd39;\n"
    "  ld.global.nc.u16   %rs4, [%rd41];\n"
    "  cvt.u32.u16   %r48, %rs4;\n"
    "  shl.b32   %r46, %r48, 16;\n"
    "  mov.b32 %f102, %r46;\n"
    "  max.f32 %f392, %f392, %f102;\n"
    "  add.s32   %r109, %r109, 256;\n"
    "  setp.lt.u32   %p12, %r109, %r33;\n"
    "  @%p12 bra   $L__BB29_13;\n"
    "$L__BB29_14:\n"
    "  mov.u32   %r54, 16;\n"
    "  shfl.sync.bfly.b32 %f106, %f391, %r54, 0x1f, 0xffffffff;\n"
    "  max.f32 %f108, %f391, %f106;\n"
    "  mov.u32   %r55, 8;\n"
    "  shfl.sync.bfly.b32 %f111, %f108, %r55, 0x1f, 0xffffffff;\n"
    "  max.f32 %f113, %f108, %f111;\n"
    "  mov.u32   %r56, 4;\n"
    "  shfl.sync.bfly.b32 %f116, %f113, %r56, 0x1f, 0xffffffff;\n"
    "  max.f32 %f118, %f113, %f116;\n"
    "  mov.u32   %r57, 2;\n"
    "  shfl.sync.bfly.b32 %f121, %f118, %r57, 0x1f, 0xffffffff;\n"
    "  max.f32 %f123, %f118, %f121;\n"
    "  mov.u32   %r58, 1;\n"
    "  shfl.sync.bfly.b32 %f126, %f123, %r58, 0x1f, 0xffffffff;\n"
    "  max.f32 %f128, %f123, %f126;\n"
    "  shfl.sync.bfly.b32 %f131, %f392, %r54, 0x1f, 0xffffffff;\n"
    "  max.f32 %f133, %f392, %f131;\n"
    "  shfl.sync.bfly.b32 %f136, %f133, %r55, 0x1f, 0xffffffff;\n"
    "  max.f32 %f138, %f133, %f136;\n"
    "  shfl.sync.bfly.b32 %f141, %f138, %r56, 0x1f, 0xffffffff;\n"
    "  max.f32 %f143, %f138, %f141;\n"
    "  shfl.sync.bfly.b32 %f146, %f143, %r57, 0x1f, 0xffffffff;\n"
    "  max.f32 %f148, %f143, %f146;\n"
    "  shfl.sync.bfly.b32 %f151, %f148, %r58, 0x1f, 0xffffffff;\n"
    "  max.f32 %f153, %f148, %f151;\n"
    "  setp.ne.s32   %p13, %r4, 0;\n"
    "  @%p13 bra   $L__BB29_16;\n"
    "  shl.b32   %r59, %r3, 2;\n"
    "  mov.u32   %r60, _ZZ17qs_kl_distill_bwdE7sm_smax;\n"
    "  add.s32   %r61, %r60, %r59;\n"
    "  st.shared.f32   [%r61], %f128;\n"
    "  mov.u32   %r62, _ZZ17qs_kl_distill_bwdE7sm_tmax;\n"
    "  add.s32   %r63, %r62, %r59;\n"
    "  st.shared.f32   [%r63], %f153;\n"
    "$L__BB29_16:\n"
    "  bar.sync 0;\n"
    "  setp.ne.s32   %p14, %r114, 0;\n"
    "  @%p14 bra   $L__BB29_18;\n"
    "  ld.shared.f32   %f160, [_ZZ17qs_kl_distill_bwdE7sm_tmax];\n"
    "  ld.shared.f32   %f157, [_ZZ17qs_kl_distill_bwdE7sm_smax];\n"
    "  ld.shared.f32   %f158, [_ZZ17qs_kl_distill_bwdE7sm_smax+4];\n"
    "  max.f32 %f156, %f157, %f158;\n"
    "  ld.shared.f32   %f161, [_ZZ17qs_kl_distill_bwdE7sm_tmax+4];\n"
    "  max.f32 %f159, %f160, %f161;\n"
    "  ld.shared.f32   %f164, [_ZZ17qs_kl_distill_bwdE7sm_smax+8];\n"
    "  max.f32 %f162, %f156, %f164;\n"
    "  ld.shared.f32   %f167, [_ZZ17qs_kl_distill_bwdE7sm_tmax+8];\n"
    "  max.f32 %f165, %f159, %f167;\n"
    "  ld.shared.f32   %f170, [_ZZ17qs_kl_distill_bwdE7sm_smax+12];\n"
    "  max.f32 %f168, %f162, %f170;\n"
    "  ld.shared.f32   %f173, [_ZZ17qs_kl_distill_bwdE7sm_tmax+12];\n"
    "  max.f32 %f171, %f165, %f173;\n"
    "  ld.shared.f32   %f176, [_ZZ17qs_kl_distill_bwdE7sm_smax+16];\n"
    "  max.f32 %f174, %f168, %f176;\n"
    "  ld.shared.f32   %f179, [_ZZ17qs_kl_distill_bwdE7sm_tmax+16];\n"
    "  max.f32 %f177, %f171, %f179;\n"
    "  ld.shared.f32   %f182, [_ZZ17qs_kl_distill_bwdE7sm_smax+20];\n"
    "  max.f32 %f180, %f174, %f182;\n"
    "  ld.shared.f32   %f185, [_ZZ17qs_kl_distill_bwdE7sm_tmax+20];\n"
    "  max.f32 %f183, %f177, %f185;\n"
    "  ld.shared.f32   %f188, [_ZZ17qs_kl_distill_bwdE7sm_smax+24];\n"
    "  max.f32 %f186, %f180, %f188;\n"
    "  ld.shared.f32   %f191, [_ZZ17qs_kl_distill_bwdE7sm_tmax+24];\n"
    "  max.f32 %f189, %f183, %f191;\n"
    "  ld.shared.f32   %f194, [_ZZ17qs_kl_distill_bwdE7sm_smax+28];\n"
    "  max.f32 %f192, %f186, %f194;\n"
    "  ld.shared.f32   %f197, [_ZZ17qs_kl_distill_bwdE7sm_tmax+28];\n"
    "  max.f32 %f195, %f189, %f197;\n"
    "  st.shared.f32   [_ZZ17qs_kl_distill_bwdE7sm_smax], %f192;\n"
    "  st.shared.f32   [_ZZ17qs_kl_distill_bwdE7sm_tmax], %f195;\n"
    "$L__BB29_18:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f21, [_ZZ17qs_kl_distill_bwdE7sm_smax];\n"
    "  mov.f32   %f400, 0f00000000;\n"
    "  ld.shared.f32   %f22, [_ZZ17qs_kl_distill_bwdE7sm_tmax];\n"
    "  mov.f32   %f401, %f400;\n"
    "  @%p5 bra   $L__BB29_30;\n"
    "  mov.f32   %f401, 0f00000000;\n"
    "  setp.eq.s32   %p16, %r34, 0;\n"
    "  @%p16 bra   $L__BB29_25;\n"
    "  setp.eq.s32   %p17, %r35, 0;\n"
    "  @%p17 bra   $L__BB29_23;\n"
    "  mov.u32   %r110, %r114;\n"
    "  mov.f32   %f400, %f401;\n"
    "$L__BB29_22:\n"
    "  cvt.u64.u32   %rd42, %r110;\n"
    "  add.s64   %rd43, %rd4, %rd42;\n"
    "  shl.b64   %rd44, %rd43, 2;\n"
    "  add.s64   %rd45, %rd3, %rd44;\n"
    "  ld.global.nc.f32   %f212, [%rd45];\n"
    "  sub.f32   %f203, %f212, %f21;\n"
    "  mov.f32   %f209, 0fC2B00000;\n"
    "  max.f32 %f202, %f203, %f209;\n"
    "  mul.f32   %f206, %f202, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f205, %f206;\n"
    "  add.f32   %f400, %f400, %f205;\n"
    "  add.s64   %rd46, %rd2, %rd44;\n"
    "  ld.global.nc.f32   %f213, [%rd46];\n"
    "  sub.f32   %f208, %f213, %f22;\n"
    "  max.f32 %f207, %f208, %f209;\n"
    "  mul.f32   %f211, %f207, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f210, %f211;\n"
    "  add.f32   %f401, %f401, %f210;\n"
    "  add.s32   %r110, %r110, 256;\n"
    "  setp.lt.u32   %p18, %r110, %r33;\n"
    "  @%p18 bra   $L__BB29_22;\n"
    "  bra.uni   $L__BB29_30;\n"
    "$L__BB29_25:\n"
    "  mov.u32   %r112, %r114;\n"
    "  mov.f32   %f400, %f401;\n"
    "$L__BB29_26:\n"
    "  cvt.u64.u32   %rd53, %r112;\n"
    "  add.s64   %rd7, %rd4, %rd53;\n"
    "  shl.b64   %rd54, %rd7, 1;\n"
    "  add.s64   %rd55, %rd3, %rd54;\n"
    "  ld.global.nc.u16   %rs6, [%rd55];\n"
    "  cvt.u32.u16   %r67, %rs6;\n"
    "  shl.b32   %r66, %r67, 16;\n"
    "  mov.b32 %f230, %r66;\n"
    "  sub.f32   %f232, %f230, %f21;\n"
    "  mov.f32   %f233, 0fC2B00000;\n"
    "  max.f32 %f231, %f232, %f233;\n"
    "  mul.f32   %f235, %f231, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f234, %f235;\n"
    "  add.f32   %f400, %f400, %f234;\n"
    "  setp.eq.s32   %p20, %r35, 0;\n"
    "  @%p20 bra   $L__BB29_28;\n"
    "  shl.b64   %rd56, %rd7, 2;\n"
    "  add.s64   %rd57, %rd2, %rd56;\n"
    "  ld.global.nc.f32   %f399, [%rd57];\n"
    "  bra.uni   $L__BB29_29;\n"
    "$L__BB29_28:\n"
    "  add.s64   %rd59, %rd2, %rd54;\n"
    "  ld.global.nc.u16   %rs7, [%rd59];\n"
    "  cvt.u32.u16   %r69, %rs7;\n"
    "  shl.b32   %r68, %r69, 16;\n"
    "  mov.b32 %f399, %r68;\n"
    "$L__BB29_29:\n"
    "  sub.f32   %f238, %f399, %f22;\n"
    "  mov.f32   %f239, 0fC2B00000;\n"
    "  max.f32 %f237, %f238, %f239;\n"
    "  mul.f32   %f241, %f237, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f240, %f241;\n"
    "  add.f32   %f401, %f401, %f240;\n"
    "  add.s32   %r112, %r112, 256;\n"
    "  setp.lt.u32   %p21, %r112, %r33;\n"
    "  @%p21 bra   $L__BB29_26;\n"
    "  bra.uni   $L__BB29_30;\n"
    "$L__BB29_23:\n"
    "  mov.u32   %r111, %r114;\n"
    "  mov.f32   %f400, %f401;\n"
    "$L__BB29_24:\n"
    "  cvt.u64.u32   %rd47, %r111;\n"
    "  add.s64   %rd48, %rd4, %rd47;\n"
    "  shl.b64   %rd49, %rd48, 2;\n"
    "  add.s64   %rd50, %rd3, %rd49;\n"
    "  ld.global.nc.f32   %f227, [%rd50];\n"
    "  sub.f32   %f217, %f227, %f21;\n"
    "  mov.f32   %f224, 0fC2B00000;\n"
    "  max.f32 %f216, %f217, %f224;\n"
    "  mul.f32   %f220, %f216, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f219, %f220;\n"
    "  add.f32   %f400, %f400, %f219;\n"
    "  shl.b64   %rd51, %rd48, 1;\n"
    "  add.s64   %rd52, %rd2, %rd51;\n"
    "  ld.global.nc.u16   %rs5, [%rd52];\n"
    "  cvt.u32.u16   %r65, %rs5;\n"
    "  shl.b32   %r64, %r65, 16;\n"
    "  mov.b32 %f221, %r64;\n"
    "  sub.f32   %f223, %f221, %f22;\n"
    "  max.f32 %f222, %f223, %f224;\n"
    "  mul.f32   %f226, %f222, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f225, %f226;\n"
    "  add.f32   %f401, %f401, %f225;\n"
    "  add.s32   %r111, %r111, 256;\n"
    "  setp.lt.u32   %p19, %r111, %r33;\n"
    "  @%p19 bra   $L__BB29_24;\n"
    "$L__BB29_30:\n"
    "  mov.u32   %r75, 16;\n"
    "  shfl.sync.bfly.b32 %f242, %f400, %r75, 0x1f, 0xffffffff;\n"
    "  add.f32   %f245, %f400, %f242;\n"
    "  mov.u32   %r76, 8;\n"
    "  shfl.sync.bfly.b32 %f244, %f245, %r76, 0x1f, 0xffffffff;\n"
    "  add.f32   %f247, %f245, %f244;\n"
    "  mov.u32   %r77, 4;\n"
    "  shfl.sync.bfly.b32 %f246, %f247, %r77, 0x1f, 0xffffffff;\n"
    "  add.f32   %f249, %f247, %f246;\n"
    "  mov.u32   %r78, 2;\n"
    "  shfl.sync.bfly.b32 %f248, %f249, %r78, 0x1f, 0xffffffff;\n"
    "  add.f32   %f251, %f249, %f248;\n"
    "  mov.u32   %r79, 1;\n"
    "  shfl.sync.bfly.b32 %f250, %f251, %r79, 0x1f, 0xffffffff;\n"
    "  add.f32   %f40, %f251, %f250;\n"
    "  shfl.sync.bfly.b32 %f252, %f401, %r75, 0x1f, 0xffffffff;\n"
    "  add.f32   %f255, %f401, %f252;\n"
    "  shfl.sync.bfly.b32 %f254, %f255, %r76, 0x1f, 0xffffffff;\n"
    "  add.f32   %f257, %f255, %f254;\n"
    "  shfl.sync.bfly.b32 %f256, %f257, %r77, 0x1f, 0xffffffff;\n"
    "  add.f32   %f259, %f257, %f256;\n"
    "  shfl.sync.bfly.b32 %f258, %f259, %r78, 0x1f, 0xffffffff;\n"
    "  add.f32   %f261, %f259, %f258;\n"
    "  shfl.sync.bfly.b32 %f260, %f261, %r79, 0x1f, 0xffffffff;\n"
    "  add.f32   %f41, %f261, %f260;\n"
    "  @%p13 bra   $L__BB29_32;\n"
    "  shl.b32   %r80, %r3, 2;\n"
    "  mov.u32   %r81, _ZZ17qs_kl_distill_bwdE7sm_ssum;\n"
    "  add.s32   %r82, %r81, %r80;\n"
    "  st.shared.f32   [%r82], %f40;\n"
    "  mov.u32   %r83, _ZZ17qs_kl_distill_bwdE7sm_tsum;\n"
    "  add.s32   %r84, %r83, %r80;\n"
    "  st.shared.f32   [%r84], %f41;\n"
    "$L__BB29_32:\n"
    "  bar.sync 0;\n"
    "  @%p14 bra   $L__BB29_34;\n"
    "  ld.shared.f32   %f262, [_ZZ17qs_kl_distill_bwdE7sm_ssum];\n"
    "  add.f32   %f263, %f262, 0f00000000;\n"
    "  ld.shared.f32   %f264, [_ZZ17qs_kl_distill_bwdE7sm_tsum];\n"
    "  add.f32   %f265, %f264, 0f00000000;\n"
    "  ld.shared.f32   %f266, [_ZZ17qs_kl_distill_bwdE7sm_ssum+4];\n"
    "  add.f32   %f267, %f263, %f266;\n"
    "  ld.shared.f32   %f268, [_ZZ17qs_kl_distill_bwdE7sm_tsum+4];\n"
    "  add.f32   %f269, %f265, %f268;\n"
    "  ld.shared.f32   %f270, [_ZZ17qs_kl_distill_bwdE7sm_ssum+8];\n"
    "  add.f32   %f271, %f267, %f270;\n"
    "  ld.shared.f32   %f272, [_ZZ17qs_kl_distill_bwdE7sm_tsum+8];\n"
    "  add.f32   %f273, %f269, %f272;\n"
    "  ld.shared.f32   %f274, [_ZZ17qs_kl_distill_bwdE7sm_ssum+12];\n"
    "  add.f32   %f275, %f271, %f274;\n"
    "  ld.shared.f32   %f276, [_ZZ17qs_kl_distill_bwdE7sm_tsum+12];\n"
    "  add.f32   %f277, %f273, %f276;\n"
    "  ld.shared.f32   %f278, [_ZZ17qs_kl_distill_bwdE7sm_ssum+16];\n"
    "  add.f32   %f279, %f275, %f278;\n"
    "  ld.shared.f32   %f280, [_ZZ17qs_kl_distill_bwdE7sm_tsum+16];\n"
    "  add.f32   %f281, %f277, %f280;\n"
    "  ld.shared.f32   %f282, [_ZZ17qs_kl_distill_bwdE7sm_ssum+20];\n"
    "  add.f32   %f283, %f279, %f282;\n"
    "  ld.shared.f32   %f284, [_ZZ17qs_kl_distill_bwdE7sm_tsum+20];\n"
    "  add.f32   %f285, %f281, %f284;\n"
    "  ld.shared.f32   %f286, [_ZZ17qs_kl_distill_bwdE7sm_ssum+24];\n"
    "  add.f32   %f287, %f283, %f286;\n"
    "  ld.shared.f32   %f288, [_ZZ17qs_kl_distill_bwdE7sm_tsum+24];\n"
    "  add.f32   %f289, %f285, %f288;\n"
    "  ld.shared.f32   %f290, [_ZZ17qs_kl_distill_bwdE7sm_ssum+28];\n"
    "  add.f32   %f291, %f287, %f290;\n"
    "  ld.shared.f32   %f292, [_ZZ17qs_kl_distill_bwdE7sm_tsum+28];\n"
    "  add.f32   %f293, %f289, %f292;\n"
    "  st.shared.f32   [_ZZ17qs_kl_distill_bwdE7sm_ssum], %f291;\n"
    "  st.shared.f32   [_ZZ17qs_kl_distill_bwdE7sm_tsum], %f293;\n"
    "$L__BB29_34:\n"
    "  bar.sync 0;\n"
    "  ld.shared.f32   %f296, [_ZZ17qs_kl_distill_bwdE7sm_ssum];\n"
    "  mov.f32   %f298, 0f3F800000;\n"
    "  div.rn.f32 %f294, %f298, %f296;\n"
    "  ld.shared.f32   %f299, [_ZZ17qs_kl_distill_bwdE7sm_tsum];\n"
    "  div.rn.f32 %f297, %f298, %f299;\n"
    "  lg2.approx.f32 %f300, %f296;\n"
    "  fma.rn.f32   %f44, %f300, 0f3F317218, %f21;\n"
    "  lg2.approx.f32 %f302, %f299;\n"
    "  fma.rn.f32   %f45, %f302, 0f3F317218, %f22;\n"
    "  sub.f32   %f46, %f298, %f66;\n"
    "  mov.f32   %f407, 0f00000000;\n"
    "  mov.f32   %f402, %f407;\n"
    "  @%p14 bra   $L__BB29_38;\n"
    "  add.s64   %rd8, %rd4, %rd5;\n"
    "  setp.eq.s32   %p25, %r34, 0;\n"
    "  @%p25 bra   $L__BB29_37;\n"
    "  shl.b64   %rd60, %rd8, 2;\n"
    "  add.s64   %rd61, %rd3, %rd60;\n"
    "  ld.global.nc.f32   %f402, [%rd61];\n"
    "  bra.uni   $L__BB29_38;\n"
    "$L__BB29_37:\n"
    "  shl.b64   %rd62, %rd8, 1;\n"
    "  add.s64   %rd63, %rd3, %rd62;\n"
    "  ld.global.nc.u16   %rs8, [%rd63];\n"
    "  cvt.u32.u16   %r86, %rs8;\n"
    "  shl.b32   %r85, %r86, 16;\n"
    "  mov.b32 %f402, %r85;\n"
    "$L__BB29_38:\n"
    "  bar.sync 0;\n"
    "  @%p5 bra   $L__BB29_56;\n"
    "  setp.eq.s32   %p27, %r34, 0;\n"
    "  @%p27 bra   $L__BB29_48;\n"
    "  cvt.u32.u64   %r87, %rd5;\n"
    "  sub.s32   %r113, %r114, %r87;\n"
    "  mov.f32   %f407, 0f00000000;\n"
    "$L__BB29_41:\n"
    "  cvt.u64.u32   %rd64, %r114;\n"
    "  add.s64   %rd9, %rd4, %rd64;\n"
    "  shl.b64   %rd65, %rd9, 2;\n"
    "  add.s64   %rd66, %rd3, %rd65;\n"
    "  ld.global.nc.f32   %f51, [%rd66];\n"
    "  setp.eq.s32   %p28, %r35, 0;\n"
    "  @%p28 bra   $L__BB29_43;\n"
    "  add.s64   %rd68, %rd2, %rd65;\n"
    "  ld.global.nc.f32   %f404, [%rd68];\n"
    "  bra.uni   $L__BB29_44;\n"
    "$L__BB29_43:\n"
    "  shl.b64   %rd69, %rd9, 1;\n"
    "  add.s64   %rd70, %rd2, %rd69;\n"
    "  ld.global.nc.u16   %rs9, [%rd70];\n"
    "  cvt.u32.u16   %r89, %rs9;\n"
    "  shl.b32   %r88, %r89, 16;\n"
    "  mov.b32 %f404, %r88;\n"
    "$L__BB29_44:\n"
    "  sub.f32   %f310, %f51, %f21;\n"
    "  mov.f32   %f316, 0fC2B00000;\n"
    "  max.f32 %f309, %f310, %f316;\n"
    "  mul.f32   %f313, %f309, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f312, %f313;\n"
    "  mul.f32   %f319, %f294, %f312;\n"
    "  sub.f32   %f315, %f404, %f22;\n"
    "  max.f32 %f314, %f315, %f316;\n"
    "  mul.f32   %f318, %f314, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f317, %f318;\n"
    "  mul.f32   %f320, %f297, %f317;\n"
    "  sub.f32   %f321, %f51, %f44;\n"
    "  sub.f32   %f322, %f404, %f45;\n"
    "  sub.f32   %f323, %f322, %f321;\n"
    "  fma.rn.f32   %f407, %f323, %f320, %f407;\n"
    "  mul.f32   %f324, %f320, %f66;\n"
    "  sub.f32   %f325, %f319, %f324;\n"
    "  setp.eq.s32   %p29, %r113, 0;\n"
    "  selp.f32   %f326, %f46, 0f00000000, %p29;\n"
    "  sub.f32   %f327, %f325, %f326;\n"
    "  mul.f32   %f56, %f327, %f67;\n"
    "  setp.eq.s32   %p30, %r36, 0;\n"
    "  @%p30 bra   $L__BB29_46;\n"
    "  add.s64   %rd72, %rd1, %rd65;\n"
    "  st.global.f32   [%rd72], %f56;\n"
    "  bra.uni   $L__BB29_47;\n"
    "$L__BB29_46:\n"
    "  cvt.rn.bf16.f32 %rs10, %f56;\n"
    "  shl.b64   %rd73, %rd9, 1;\n"
    "  add.s64   %rd74, %rd1, %rd73;\n"
    "  st.global.u16   [%rd74], %rs10;\n"
    "$L__BB29_47:\n"
    "  add.s32   %r114, %r114, 256;\n"
    "  add.s32   %r113, %r113, 256;\n"
    "  setp.lt.u32   %p31, %r114, %r33;\n"
    "  @%p31 bra   $L__BB29_41;\n"
    "  bra.uni   $L__BB29_56;\n"
    "$L__BB29_48:\n"
    "  cvt.u32.u64   %r90, %rd5;\n"
    "  sub.s32   %r115, %r114, %r90;\n"
    "  mov.f32   %f407, 0f00000000;\n"
    "$L__BB29_49:\n"
    "  cvt.u64.u32   %rd75, %r114;\n"
    "  add.s64   %rd10, %rd4, %rd75;\n"
    "  shl.b64   %rd76, %rd10, 1;\n"
    "  add.s64   %rd77, %rd3, %rd76;\n"
    "  ld.global.nc.u16   %rs11, [%rd77];\n"
    "  cvt.u32.u16   %r92, %rs11;\n"
    "  shl.b32   %r91, %r92, 16;\n"
    "  mov.b32 %f330, %r91;\n"
    "  setp.eq.s32   %p32, %r35, 0;\n"
    "  @%p32 bra   $L__BB29_51;\n"
    "  shl.b64   %rd78, %rd10, 2;\n"
    "  add.s64   %rd79, %rd2, %rd78;\n"
    "  ld.global.nc.f32   %f406, [%rd79];\n"
    "  bra.uni   $L__BB29_52;\n"
    "$L__BB29_51:\n"
    "  add.s64   %rd81, %rd2, %rd76;\n"
    "  ld.global.nc.u16   %rs12, [%rd81];\n"
    "  cvt.u32.u16   %r94, %rs12;\n"
    "  shl.b32   %r93, %r94, 16;\n"
    "  mov.b32 %f406, %r93;\n"
    "$L__BB29_52:\n"
    "  sub.f32   %f333, %f330, %f21;\n"
    "  mov.f32   %f339, 0fC2B00000;\n"
    "  max.f32 %f332, %f333, %f339;\n"
    "  mul.f32   %f336, %f332, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f335, %f336;\n"
    "  mul.f32   %f342, %f294, %f335;\n"
    "  sub.f32   %f338, %f406, %f22;\n"
    "  max.f32 %f337, %f338, %f339;\n"
    "  mul.f32   %f341, %f337, 0f3FB8AA3B;\n"
    "  ex2.approx.f32 %f340, %f341;\n"
    "  mul.f32   %f343, %f297, %f340;\n"
    "  sub.f32   %f344, %f330, %f44;\n"
    "  sub.f32   %f345, %f406, %f45;\n"
    "  sub.f32   %f346, %f345, %f344;\n"
    "  fma.rn.f32   %f407, %f346, %f343, %f407;\n"
    "  mul.f32   %f347, %f343, %f66;\n"
    "  sub.f32   %f348, %f342, %f347;\n"
    "  setp.eq.s32   %p33, %r115, 0;\n"
    "  selp.f32   %f349, %f46, 0f00000000, %p33;\n"
    "  sub.f32   %f350, %f348, %f349;\n"
    "  mul.f32   %f63, %f350, %f67;\n"
    "  setp.eq.s32   %p34, %r36, 0;\n"
    "  @%p34 bra   $L__BB29_54;\n"
    "  shl.b64   %rd82, %rd10, 2;\n"
    "  add.s64   %rd83, %rd1, %rd82;\n"
    "  st.global.f32   [%rd83], %f63;\n"
    "  bra.uni   $L__BB29_55;\n"
    "$L__BB29_54:\n"
    "  cvt.rn.bf16.f32 %rs13, %f63;\n"
    "  add.s64   %rd85, %rd1, %rd76;\n"
    "  st.global.u16   [%rd85], %rs13;\n"
    "$L__BB29_55:\n"
    "  add.s32   %r114, %r114, 256;\n"
    "  add.s32   %r115, %r115, 256;\n"
    "  setp.lt.u32   %p35, %r114, %r33;\n"
    "  @%p35 bra   $L__BB29_49;\n"
    "$L__BB29_56:\n"
    "  mov.u32   %r95, 16;\n"
    "  shfl.sync.bfly.b32 %f352, %f407, %r95, 0x1f, 0xffffffff;\n"
    "  add.f32   %f355, %f407, %f352;\n"
    "  mov.u32   %r96, 8;\n"
    "  shfl.sync.bfly.b32 %f354, %f355, %r96, 0x1f, 0xffffffff;\n"
    "  add.f32   %f357, %f355, %f354;\n"
    "  mov.u32   %r97, 4;\n"
    "  shfl.sync.bfly.b32 %f356, %f357, %r97, 0x1f, 0xffffffff;\n"
    "  add.f32   %f359, %f357, %f356;\n"
    "  mov.u32   %r98, 2;\n"
    "  shfl.sync.bfly.b32 %f358, %f359, %r98, 0x1f, 0xffffffff;\n"
    "  add.f32   %f361, %f359, %f358;\n"
    "  mov.u32   %r99, 1;\n"
    "  shfl.sync.bfly.b32 %f360, %f361, %r99, 0x1f, 0xffffffff;\n"
    "  add.f32   %f65, %f361, %f360;\n"
    "  @%p13 bra   $L__BB29_58;\n"
    "  shl.b32   %r101, %r3, 2;\n"
    "  mov.u32   %r102, _ZZ17qs_kl_distill_bwdE5sm_kl;\n"
    "  add.s32   %r103, %r102, %r101;\n"
    "  st.shared.f32   [%r103], %f65;\n"
    "$L__BB29_58:\n"
    "  bar.sync 0;\n"
    "  @%p14 bra   $L__BB29_68;\n"
    "  ld.shared.f32   %f365, [_ZZ17qs_kl_distill_bwdE5sm_kl];\n"
    "  add.f32   %f366, %f365, 0f00000000;\n"
    "  mov.f32   %f364, 0f00000000;\n"
    "  ld.shared.f32   %f367, [_ZZ17qs_kl_distill_bwdE5sm_kl+4];\n"
    "  add.f32   %f368, %f366, %f367;\n"
    "  ld.shared.f32   %f369, [_ZZ17qs_kl_distill_bwdE5sm_kl+8];\n"
    "  add.f32   %f370, %f368, %f369;\n"
    "  ld.shared.f32   %f371, [_ZZ17qs_kl_distill_bwdE5sm_kl+12];\n"
    "  add.f32   %f372, %f370, %f371;\n"
    "  ld.shared.f32   %f373, [_ZZ17qs_kl_distill_bwdE5sm_kl+16];\n"
    "  add.f32   %f374, %f372, %f373;\n"
    "  ld.shared.f32   %f375, [_ZZ17qs_kl_distill_bwdE5sm_kl+20];\n"
    "  add.f32   %f376, %f374, %f375;\n"
    "  ld.shared.f32   %f377, [_ZZ17qs_kl_distill_bwdE5sm_kl+24];\n"
    "  add.f32   %f378, %f376, %f377;\n"
    "  ld.shared.f32   %f379, [_ZZ17qs_kl_distill_bwdE5sm_kl+28];\n"
    "  add.f32   %f363, %f378, %f379;\n"
    "  max.f32 %f362, %f363, %f364;\n"
    "  mul.f32   %f380, %f362, %f66;\n"
    "  sub.f32   %f381, %f44, %f402;\n"
    "  fma.rn.f32   %f382, %f46, %f381, %f380;\n"
    "  st.global.f32   [%rd6], %f382;\n"
    "$L__BB29_68:\n"
    "  ret;\n"
    "}\n";

/* =========================================================================
 * Host C11 RPC Dispatcher (strict overflow, bounds, alignment & aliasing checks)
 * ========================================================================= */

#define RT_QS_ERR(code, ...) do { strcpy(errcode, (code)); snprintf(errbuf, errsz, __VA_ARGS__); } while (0)

enum {
    RT_QS_FN_ACCUM_L2 = 0,
    RT_QS_FN_COL_SQRT,
    RT_QS_FN_WANDA_BF16,
    RT_QS_FN_WANDA_F16,
    RT_QS_FN_SP24_APPLY_LORA,
    RT_QS_FN_SP24_MASK_BF16,
    RT_QS_FN_SP24_MASK_F32,
    RT_QS_FN_DIAG_SUM,
    RT_QS_FN_HESSIAN_DAMP,
    RT_QS_FN_CHOL_PANEL,
    RT_QS_FN_CHOL_TRSM_R,
    RT_QS_FN_SET_EYE,
    RT_QS_FN_TRSM_LEFT,
    RT_QS_FN_TRANSPOSE,
    RT_QS_FN_BF16_TO_F32,
    RT_QS_FN_GPTQ_BLK128,
    RT_QS_FN_QUANT_W4_RTN,
    RT_QS_FN_AWQ_SCALES,
    RT_QS_FN_AWQ_APPLY_W,
    RT_QS_FN_AWQ_FOLD_NORM,
    RT_QS_FN_QUANT_MXFP4,
    RT_QS_FN_TENSOR_AMAX,
    RT_QS_FN_NVFP4_SET_S2,
    RT_QS_FN_QUANT_NVFP4,
    RT_QS_FN_MXFP4_GEMV_M1,
    RT_QS_FN_MXFP4_GEMV_M8,
    RT_QS_FN_MXFP4_GEMM_M16,
    RT_QS_FN_MXFP4_GEMM_M32,
    RT_QS_FN_EVAL_LOGITS,
    RT_QS_FN_KL_DISTILL_BWD,
    RT_QS_FN_COUNT
};

static const char *const RT_QS_FN_NAMES[RT_QS_FN_COUNT] = {
    "qs_accum_l2_sq_bf16",
    "qs_col_sqrt_f32",
    "qs_wanda_24_bf16",
    "qs_wanda_24_f16",
    "qs_sp24_apply_lora_bf16",
    "qs_sp24_mask_grad_bf16",
    "qs_sp24_mask_grad_f32",
    "qs_diag_sum_f32",
    "qs_hessian_damp_f32",
    "qs_chol_panel_64",
    "qs_chol_trsm_right_64",
    "qs_set_eye_f32",
    "qs_trsm_left_lower_64",
    "qs_transpose_f32",
    "qs_bf16_to_f32",
    "qs_gptq_block128",
    "qs_quant_w4_rtn_bf16",
    "qs_awq_compute_scales",
    "qs_awq_apply_weight_bf16",
    "qs_awq_fold_norm_bf16",
    "qs_quant_mxfp4_bf16",
    "qs_tensor_amax_bf16",
    "qs_nvfp4_set_s2",
    "qs_quant_nvfp4_bf16",
    "qs_mxfp4_gemv_m1_bf16",
    "qs_mxfp4_gemv_m8_bf16",
    "qs_mxfp4_gemm_m16_bf16",
    "qs_mxfp4_gemm_m32_bf16",
    "qs_eval_logits",
    "qs_kl_distill_bwd"
};

typedef struct {
    CUmodule mod;
    CUfunction fn[RT_QS_FN_COUNT];
    CUdeviceptr scratch_a;
    size_t scratch_a_bytes;
    CUdeviceptr scratch_b;
    size_t scratch_b_bytes;
    CUdeviceptr small_dev; /* 16 bytes: scalar/flag scratch */
} RtQsState;

static void rt_qs_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->cu.qs_state) return;
    RtQsState *qs = (RtQsState *)st->cu.qs_state;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->is_cuda && st->cu.loaded && !st->cu.is_mock && !st->poisoned && !cap_blocked) {
        if (qs->scratch_a && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(qs->scratch_a);
        if (qs->scratch_b && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(qs->scratch_b);
        if (qs->small_dev && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(qs->small_dev);
        if (qs->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(qs->mod);
    } else if (cap_blocked && qs->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)qs->mod);
    }
    free(qs);
    st->cu.qs_state = NULL;
    st->cu.qs_teardown = NULL;
}

static bool rt_qs_supported(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    int major = 0;
    if (st->cu.cuDeviceGetAttribute &&
        st->cu.cuDeviceGetAttribute(&major, 75 /* CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR */, st->cu.dev) ==
            CUDA_SUCCESS) {
        return major >= 8;
    }
    return false;
}

static RtQsState *rt_qs_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.qs_state) return (RtQsState *)st->cu.qs_state;
    if (st->cu.is_capturing) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_PREPARE must be called before CUDA Graph capture");
        return NULL;
    }
    RtQsState *qs = (RtQsState *)calloc(1, sizeof(*qs));
    if (!qs) { RT_QS_ERR("ERR_OOM", "out of host memory for quant suite state"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&qs->mod, RT_QS_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS) {
        free(qs);
        RT_QS_ERR("ERR_CUDA", "RT_QS_PTX module load failed: %d", (int)r);
        return NULL;
    }
    for (int i = 0; i < RT_QS_FN_COUNT; ++i) {
        r = st->cu.cuModuleGetFunction(&qs->fn[i], qs->mod, RT_QS_FN_NAMES[i]);
        if (r != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(qs->mod);
            free(qs);
            RT_QS_ERR("ERR_CUDA", "RT_QS_PTX missing kernel %s: %d", RT_QS_FN_NAMES[i], (int)r);
            return NULL;
        }
    }
    r = st->cu.cuMemAlloc_v2(&qs->small_dev, 64u);
    if (r != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(qs->mod);
        free(qs);
        RT_QS_ERR("ERR_OOM", "failed to allocate quant suite scalar scratch");
        return NULL;
    }
    st->cu.qs_state = qs;
    st->cu.qs_teardown = rt_qs_teardown;
    return qs;
}

static bool rt_qs_ensure_scratch(RtState *st, RtQsState *qs, size_t need_a, size_t need_b,
                                 char *errcode, char *errbuf, size_t errsz) {
    if ((need_a > qs->scratch_a_bytes || need_b > qs->scratch_b_bytes) && st->cu.is_capturing) {
        RT_QS_ERR("ERR_CAPTURE", "quant suite scratch reallocation is not allowed during CUDA Graph capture");
        return false;
    }
    if (need_a > qs->scratch_a_bytes) {
        if (qs->scratch_a) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            (void)st->cu.cuMemFree_v2(qs->scratch_a);
            qs->scratch_a = 0;
            qs->scratch_a_bytes = 0;
        }
        if (st->cu.cuMemAlloc_v2(&qs->scratch_a, need_a) != CUDA_SUCCESS) {
            RT_QS_ERR("ERR_OOM", "quant suite scratch_a allocation (%zu bytes) failed", need_a);
            return false;
        }
        qs->scratch_a_bytes = need_a;
    }
    if (need_b > qs->scratch_b_bytes) {
        if (qs->scratch_b) {
            if (!st->poisoned) (void)rt_cuda_sync(st);
            (void)st->cu.cuMemFree_v2(qs->scratch_b);
            qs->scratch_b = 0;
            qs->scratch_b_bytes = 0;
        }
        if (st->cu.cuMemAlloc_v2(&qs->scratch_b, need_b) != CUDA_SUCCESS) {
            RT_QS_ERR("ERR_OOM", "quant suite scratch_b allocation (%zu bytes) failed", need_b);
            return false;
        }
        qs->scratch_b_bytes = need_b;
    }
    return true;
}

static bool rt_qs_mul_u64(uint64_t a, uint64_t b, uint64_t *res) {
    return !__builtin_mul_overflow(a, b, res);
}

static bool rt_qs_slot(RtState *st, const char *tok, bool allow_zero, RtSlot **out) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h)) return false;
    if (h == 0) {
        if (!allow_zero) return false;
        *out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s || !s->dev_ptr) return false;
    *out = s;
    return true;
}

static bool rt_qs_fits(const RtSlot *s, RtDtype dt, uint64_t need, uint64_t align) {
    if (!s || s->dtype != dt || s->numel < 0 || (uint64_t)s->numel < need) return false;
    if (align > 1u && (((uint64_t)s->dev_ptr) & (align - 1u)) != 0u) return false;
    return true;
}

static bool rt_qs_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t alen = (uint64_t)(a->nbytes > a->alloc_bytes ? a->nbytes : a->alloc_bytes);
    uint64_t blen = (uint64_t)(b->nbytes > b->alloc_bytes ? b->nbytes : b->alloc_bytes);
    if (alen == 0u || blen == 0u) return false;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < alen) : ((a0 - b0) < blen);
}

static int rt_qs_launch(RtState *st, RtQsState *qs, int fn_idx, unsigned gx, unsigned gy, unsigned bx,
                        void **params, char *errcode, char *errbuf, size_t errsz) {
    if (gx == 0 || gy == 0 || bx == 0) return 1;
    CUresult r = st->cu.cuLaunchKernel(qs->fn[fn_idx], gx, gy, 1u, bx, 1u, 1u,
                                       0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "quant suite kernel %s launch failed: %d", RT_QS_FN_NAMES[fn_idx], (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static bool rt_qs_parse_f32(const char *s, float *out) {
    if (!s || !s[0]) return false;
    char *end = NULL;
    double d = strtod(s, &end);
    if (!end || *end != '\0' || !isfinite(d)) return false;
    *out = (float)d;
    return isfinite(*out);
}

/* QS_ACCUM_L2_SQ x col_sq M K */
static int rt_qs_accum_l2_sq(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *csq = NULL;
    int M = 0, K = 0;
    uint64_t mk = 0;
    if (!rt_qs_slot(st, a[0], false, &x) || !rt_qs_slot(st, a[1], false, &csq) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &K) || M < 1 || K < 1 ||
        !rt_qs_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_qs_fits(x, DT_BF16, mk, 2u) || !rt_qs_fits(csq, DT_F32, (uint64_t)K, 4u) ||
        rt_qs_overlap(x, csq)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_ACCUM_L2_SQ: bad slot, dtype, shape, or aliasing");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr px = x->dev_ptr, pc = csq->dev_ptr;
    uint32_t uM = (uint32_t)M, uK = (uint32_t)K;
    void *params[] = {&px, &pc, &uM, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_ACCUM_L2, (unsigned)((uK + 31u) / 32u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_COL_SQRT col_sq col_norm K eps */
static int rt_qs_col_sqrt(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *csq = NULL, *cn = NULL;
    int K = 0;
    float eps = 0.0f;
    if (!rt_qs_slot(st, a[0], false, &csq) || !rt_qs_slot(st, a[1], false, &cn) ||
        !rt_parse_int(a[2], &K) || K < 1 || !rt_qs_parse_f32(a[3], &eps) || eps < 0.0f ||
        !rt_qs_fits(csq, DT_F32, (uint64_t)K, 4u) || !rt_qs_fits(cn, DT_F32, (uint64_t)K, 4u) ||
        (csq != cn && rt_qs_overlap(csq, cn))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_COL_SQRT: bad slot, dtype, K, eps, or overlap");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr p0 = csq->dev_ptr, p1 = cn->dev_ptr;
    uint32_t uK = (uint32_t)K;
    void *params[] = {&p0, &p1, &uK, &eps};
    return rt_qs_launch(st, qs, RT_QS_FN_COL_SQRT, (unsigned)((uK + 255u) / 256u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_WANDA_24_PRUNE_COMPRESS w_in act_norm w_comp w_meta N K */
static int rt_qs_wanda_24(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *an = NULL, *wc = NULL, *wm = NULL;
    int N = 0, K = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &an) ||
        !rt_qs_slot(st, a[2], false, &wc) || !rt_qs_slot(st, a[3], false, &wm) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        N < 1 || K < 32 || (K & 31) != 0) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24_PRUNE_COMPRESS expects w_in act_norm w_comp w_meta N K (K%%32==0)");
        return -1;
    }
    if (win->dtype != DT_BF16 && win->dtype != DT_F16) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24_PRUNE_COMPRESS requires bf16 or f16 weight");
        return -1;
    }
    uint64_t nk = 0, nc = 0, nm = 0;
    uint64_t npad = (((uint64_t)N + 15ULL) / 16ULL) * 16ULL;
    if (!rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nc) ||
        !rt_qs_mul_u64(npad >> 1, (uint64_t)(K >> 4), &nm) ||
        !rt_qs_fits(win, win->dtype, nk, 16u) || !rt_qs_fits(an, DT_F32, (uint64_t)K, 16u) ||
        !rt_qs_fits(wc, win->dtype, nc, 16u) || !rt_qs_fits(wm, DT_U32, nm, 4u) ||
        rt_qs_overlap(wc, win) || rt_qs_overlap(wc, an) || rt_qs_overlap(wc, wm) ||
        rt_qs_overlap(wm, win) || rt_qs_overlap(wm, an)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24_PRUNE_COMPRESS: bad slot dtype, size, alignment, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (nm + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_WANDA_24: grid overflow"); return -1; }
    CUdeviceptr pw = win->dev_ptr, pa = an->dev_ptr, pc = wc->dev_ptr, pm = wm->dev_ptr;
    void *params[] = {&pw, &pa, &pc, &pm, &N, &K};
    int fn = (win->dtype == DT_F16) ? RT_QS_FN_WANDA_F16 : RT_QS_FN_WANDA_BF16;
    return rt_qs_launch(st, qs, fn, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_SP24_APPLY_LORA w_base w_meta lora_a lora_b w_out N K R scale */
static int rt_qs_sp24_apply_lora(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *wb = NULL, *wm = NULL, *la = NULL, *lb = NULL, *wo = NULL;
    int N = 0, K = 0, R = 0;
    float scale = 0.0f;
    if (!rt_qs_slot(st, a[0], false, &wb) || !rt_qs_slot(st, a[1], false, &wm) ||
        !rt_qs_slot(st, a[2], false, &la) || !rt_qs_slot(st, a[3], false, &lb) ||
        !rt_qs_slot(st, a[4], false, &wo) ||
        !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) || !rt_parse_int(a[7], &R) ||
        !rt_qs_parse_f32(a[8], &scale) ||
        N < 1 || K < 32 || (K & 31) != 0 || R < 1 || R > 256) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_APPLY_LORA: invalid arguments");
        return -1;
    }
    uint64_t nc = 0, nm = 0, rk = 0, nr = 0;
    uint64_t npad = (((uint64_t)N + 15ULL) / 16ULL) * 16ULL;
    if (!rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nc) ||
        !rt_qs_mul_u64(npad >> 1, (uint64_t)(K >> 4), &nm) ||
        !rt_qs_mul_u64((uint64_t)R, (uint64_t)K, &rk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)R, &nr) ||
        !rt_qs_fits(wb, DT_BF16, nc, 16u) || !rt_qs_fits(wm, DT_U32, nm, 4u) ||
        !rt_qs_fits(la, DT_BF16, rk, 2u) || !rt_qs_fits(lb, DT_BF16, nr, 2u) ||
        !rt_qs_fits(wo, DT_BF16, nc, 16u) ||
        rt_qs_overlap(wo, wm) || rt_qs_overlap(wo, la) || rt_qs_overlap(wo, lb) ||
        (wo != wb && rt_qs_overlap(wo, wb))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_APPLY_LORA: bad slot dtype, size, alignment, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (nm + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_APPLY_LORA: grid overflow"); return -1; }
    CUdeviceptr pwb = wb->dev_ptr, pwm = wm->dev_ptr, pla = la->dev_ptr, plb = lb->dev_ptr, pwo = wo->dev_ptr;
    void *params[] = {&pwb, &pwm, &pla, &plb, &pwo, &N, &K, &R, &scale};
    return rt_qs_launch(st, qs, RT_QS_FN_SP24_APPLY_LORA, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_SP24_MASK_GRAD w_meta grad_dense N K */
static int rt_qs_sp24_mask_grad(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *wm = NULL, *g = NULL;
    int N = 0, K = 0;
    if (!rt_qs_slot(st, a[0], false, &wm) || !rt_qs_slot(st, a[1], false, &g) ||
        !rt_parse_int(a[2], &N) || !rt_parse_int(a[3], &K) ||
        N < 1 || K < 32 || (K & 31) != 0 ||
        (g->dtype != DT_BF16 && g->dtype != DT_F32)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_MASK_GRAD expects w_meta grad(bf16|f32) N K (K%%32==0)");
        return -1;
    }
    uint64_t nk = 0, nm = 0;
    uint64_t npad = (((uint64_t)N + 15ULL) / 16ULL) * 16ULL;
    if (!rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64(npad >> 1, (uint64_t)(K >> 4), &nm) ||
        !rt_qs_fits(wm, DT_U32, nm, 4u) || !rt_qs_fits(g, g->dtype, nk, 4u) ||
        rt_qs_overlap(wm, g)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_MASK_GRAD: bad slot dtype, size, or overlap");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (nm + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_SP24_MASK_GRAD: grid overflow"); return -1; }
    CUdeviceptr pwm = wm->dev_ptr, pg = g->dev_ptr;
    void *params[] = {&pwm, &pg, &N, &K};
    int fn = (g->dtype == DT_F32) ? RT_QS_FN_SP24_MASK_F32 : RT_QS_FN_SP24_MASK_BF16;
    return rt_qs_launch(st, qs, fn, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_HESSIAN_ACCUM x H M K : H[K,K] += X^T[K,M] @ X[M,K] via cuBLAS BF16->FP32 Tensor Cores */
static int rt_qs_hessian_accum(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *H = NULL;
    int M = 0, K = 0;
    uint64_t mk = 0, kk = 0;
    if (!rt_qs_slot(st, a[0], false, &x) || !rt_qs_slot(st, a[1], false, &H) ||
        !rt_parse_int(a[2], &M) || !rt_parse_int(a[3], &K) || M < 1 || K < 1 ||
        !rt_qs_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_fits(x, DT_BF16, mk, 4u) || !rt_qs_fits(H, DT_F32, kk, 4u) ||
        rt_qs_overlap(x, H)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_ACCUM: bad slot, dtype, shape, or alias");
        return -1;
    }
    if (!rt_cublas_init(st) || !st->cublas.cublasGemmEx) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_ACCUM requires cuBLAS GemmEx");
        return -1;
    }
    (void)rt_cublas_set_stream(st, st->cu.stream);
    float alpha = 1.0f, beta = 1.0f;
    cublasStatus_t cs = st->cublas.cublasGemmEx(
        st->cublas.handle, CUBLAS_OP_N, CUBLAS_OP_T,
        K, K, M, &alpha,
        (const void *)(uintptr_t)x->dev_ptr, CUDA_R_16BF, K,
        (const void *)(uintptr_t)x->dev_ptr, CUDA_R_16BF, K,
        &beta, (void *)(uintptr_t)H->dev_ptr, CUDA_R_32F, K,
        CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT);
    if (cs != CUBLAS_STATUS_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "QS_HESSIAN_ACCUM cublasGemmEx failed: %d", (int)cs);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* Fast FP32 GEMM helper: uses TF32 Tensor Cores (156 TFLOPS) for large K>=512 matrices when GemmEx is available. */
static cublasStatus_t rt_qs_sgemm_fast(RtState *st, cublasOperation_t opA, cublasOperation_t opB,
                                       int m, int n, int k, float alpha,
                                       CUdeviceptr A, int lda, CUdeviceptr B, int ldb,
                                       float beta, CUdeviceptr C, int ldc, bool allow_tf32) {
    if (allow_tf32 && st->cublas.cublasGemmEx) {
        return st->cublas.cublasGemmEx(
            st->cublas.handle, opA, opB, m, n, k, &alpha,
            (const void *)(uintptr_t)A, CUDA_R_32F, lda,
            (const void *)(uintptr_t)B, CUDA_R_32F, ldb,
            &beta, (void *)(uintptr_t)C, CUDA_R_32F, ldc,
            CUBLAS_COMPUTE_32F_FAST_TF32, CUBLAS_GEMM_DEFAULT);
    }
    return st->cublas.cublasSgemm_v2(
        st->cublas.handle, opA, opB, m, n, k, &alpha,
        (const float *)(uintptr_t)A, lda, (const float *)(uintptr_t)B, ldb,
        &beta, (float *)(uintptr_t)C, ldc);
}

/* Helper: run blocked lower Cholesky in-place on dev matrix A[K,K] (f32 row-major), setting *pd_ok. */
static int rt_qs_blocked_cholesky(RtState *st, RtQsState *qs, CUdeviceptr pA, uint32_t K,
                                  bool *pd_ok, char *errcode, char *errbuf, size_t errsz) {
    uint32_t zero_flag = 0u;
    if (st->cu.cuMemcpyHtoD_v2(qs->small_dev + 8u, &zero_flag, sizeof(zero_flag)) != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "cholesky flag init failed");
        return -1;
    }
    (void)rt_cublas_set_stream(st, st->cu.stream);
    CUdeviceptr pflag = qs->small_dev + 8u;
    for (uint32_t k0 = 0u; k0 < K; k0 += 64u) {
        uint32_t nb = (K - k0 < 64u) ? (K - k0) : 64u;
        void *p1[] = {&pA, &K, &k0, &pflag};
        if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_PANEL, 1u, 1u, 64u, p1, errcode, errbuf, errsz) < 0) return -1;
        if (k0 + nb < K) {
            uint32_t rem = K - (k0 + nb);
            void *p2[] = {&pA, &K, &k0};
            if (rt_qs_launch(st, qs, RT_QS_FN_CHOL_TRSM_R, (unsigned)((rem + 63u) / 64u), 1u, 64u,
                             p2, errcode, errbuf, errsz) < 0) return -1;
            CUdeviceptr pL21 = pA + ((uint64_t)(k0 + nb) * (uint64_t)K + (uint64_t)k0) * 4ULL;
            CUdeviceptr pA22 = pA + ((uint64_t)(k0 + nb) * (uint64_t)K + (uint64_t)(k0 + nb)) * 4ULL;
            uint32_t stp = (rem >= 1024u) ? ((rem + 3u) / 4u) : rem;
            for (uint32_t s0 = 0u; s0 < rem; s0 += stp) {
                uint32_t nr = (rem - s0 < stp) ? (rem - s0) : stp;
                uint32_t nc = s0 + nr;
                CUdeviceptr pLr = pL21 + (uint64_t)s0 * (uint64_t)K * 4ULL;
                CUdeviceptr pCr = pA22 + (uint64_t)s0 * (uint64_t)K * 4ULL;
                cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_T, CUBLAS_OP_N,
                                                     (int)nc, (int)nr, (int)nb, -1.0f,
                                                     pL21, (int)K, pLr, (int)K, 1.0f, pCr, (int)K, false);
                if (cs != CUBLAS_STATUS_SUCCESS) {
                    RT_QS_ERR("ERR_CUDA", "cholesky trailing SGEMM failed: %d", (int)cs);
                    return -1;
                }
                st->cublas_calls++;
            }
        }
    }
    if (st->cu.cuStreamSynchronize(st->cu.stream) != CUDA_SUCCESS ||
        st->cu.cuMemcpyDtoH_v2(&zero_flag, qs->small_dev + 8u, sizeof(zero_flag)) != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "cholesky flag readback failed");
        return -1;
    }
    *pd_ok = (zero_flag == 0u);
    return 1;
}

/* QS_HESSIAN_CHOLESKY_INV H U K damp_pct */
static int rt_qs_hessian_cholesky_inv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *H = NULL, *U = NULL;
    int K = 0;
    float damp_pct = 0.01f;
    uint64_t kk = 0, kk_bytes = 0;
    if (!rt_qs_slot(st, a[0], false, &H) || !rt_qs_slot(st, a[1], false, &U) ||
        !rt_parse_int(a[2], &K) || K < 1 || K > 32768 ||
        !rt_qs_parse_f32(a[3], &damp_pct) || damp_pct < 0.0f || damp_pct > 10.0f ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_mul_u64(kk, 4ULL, &kk_bytes) ||
        !rt_qs_fits(H, DT_F32, kk, 4u) || !rt_qs_fits(U, DT_F32, kk, 4u) ||
        rt_qs_overlap(H, U)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV expects distinct f32 H[K,K] U[K,K] K damp_pct");
        return -1;
    }
    if (st->cu.is_capturing) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_HESSIAN_CHOLESKY_INV is synchronous and cannot run inside CUDA Graph capture");
        return -1;
    }
    if (!rt_cublas_init(st)) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS_HESSIAN_CHOLESKY_INV requires cuBLAS");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (!rt_qs_ensure_scratch(st, qs, (size_t)kk_bytes, (size_t)kk_bytes, errcode, errbuf, errsz)) return -1;

    uint32_t uK = (uint32_t)K;
    CUdeviceptr pH = H->dev_ptr, pU = U->dev_ptr;
    CUdeviceptr pL = qs->scratch_a, pX = qs->scratch_b, pSum = qs->small_dev;
    void *pdsum[] = {&pH, &pSum, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_DIAG_SUM, 1u, 1u, 256u, pdsum, errcode, errbuf, errsz) < 0) return -1;

    unsigned gx_kk = (unsigned)((kk + 255ULL) / 256ULL);
    bool pd_ok = false;
    float cur_damp = (damp_pct > 0.0f) ? damp_pct : 1e-4f;
    for (int attempt = 0; attempt < 6; ++attempt) {
        void *pdamp[] = {&pH, &pL, &pSum, &uK, &cur_damp};
        if (rt_qs_launch(st, qs, RT_QS_FN_HESSIAN_DAMP, gx_kk, 1u, 256u, pdamp, errcode, errbuf, errsz) < 0) return -1;
        if (rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
        if (pd_ok) break;
        cur_damp *= 4.0f;
    }
    if (!pd_ok) {
        RT_QS_ERR("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: Hessian not positive definite even after damping escalation");
        return -1;
    }

    /* Step 2: Solve L @ X = I in-place into pX (lower triangular L_inv, exact IEEE FP32). */
    void *peye[] = {&pX, &uK};
    if (rt_qs_launch(st, qs, RT_QS_FN_SET_EYE, gx_kk, 1u, 256u, peye, errcode, errbuf, errsz) < 0) return -1;
    (void)rt_cublas_set_stream(st, st->cu.stream);
    for (uint32_t k0 = 0u; k0 < uK; k0 += 64u) {
        uint32_t nb = (uK - k0 < 64u) ? (uK - k0) : 64u;
        uint32_t ncols = k0 + nb;
        void *ptl[] = {&pL, &pX, &uK, &k0};
        if (rt_qs_launch(st, qs, RT_QS_FN_TRSM_LEFT, (unsigned)((ncols + 63u) / 64u), 1u, 64u,
                         ptl, errcode, errbuf, errsz) < 0) return -1;
        if (ncols < uK) {
            uint32_t rem = uK - ncols;
            CUdeviceptr pX1 = pX + (uint64_t)k0 * (uint64_t)uK * 4ULL;
            CUdeviceptr pL21 = pL + ((uint64_t)ncols * (uint64_t)uK + (uint64_t)k0) * 4ULL;
            CUdeviceptr pX2 = pX + (uint64_t)ncols * (uint64_t)uK * 4ULL;
            cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N,
                                                 (int)ncols, (int)rem, (int)nb, -1.0f,
                                                 pX1, (int)uK, pL21, (int)uK, 1.0f, pX2, (int)uK, false);
            if (cs != CUBLAS_STATUS_SUCCESS) {
                RT_QS_ERR("ERR_CUDA", "L_inv trailing SGEMM failed: %d", (int)cs);
                return -1;
            }
            st->cublas_calls++;
        }
    }

    /* Step 3: Lower triangle of H_inv = L_inv^T @ L_inv into pL (exploiting lower-triangular X: p >= r0, 4.3x fewer FLOPs!). */
    uint32_t strip = (uK >= 1024u) ? ((uK + 7u) / 8u) : uK;
    for (uint32_t r0 = 0u; r0 < uK; r0 += strip) {
        uint32_t nr = (uK - r0 < strip) ? (uK - r0) : strip;
        uint32_t ncols = r0 + nr;
        uint32_t klen = uK - r0;
        CUdeviceptr pA = pX + (uint64_t)r0 * (uint64_t)uK * 4ULL;                      /* X[r0:K, 0:ncols] */
        CUdeviceptr pB = pX + ((uint64_t)r0 * (uint64_t)uK + (uint64_t)r0) * 4ULL;     /* X[r0:K, r0:r0+nr] */
        CUdeviceptr pC = pL + (uint64_t)r0 * (uint64_t)uK * 4ULL;                      /* H_inv[r0:r0+nr, 0:ncols] */
        cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_T,
                                             (int)ncols, (int)nr, (int)klen, 1.0f,
                                             pA, (int)uK, pB, (int)uK, 0.0f, pC, (int)uK, false);
        if (cs != CUBLAS_STATUS_SUCCESS) {
            RT_QS_ERR("ERR_CUDA", "H_inv SGEMM failed: %d", (int)cs);
            return -1;
        }
        st->cublas_calls++;
    }

    /* Step 4: L2 = chol(H_inv), then U = L2^T (upper triangular with U^T U = H_inv). */
    if (rt_qs_blocked_cholesky(st, qs, pL, uK, &pd_ok, errcode, errbuf, errsz) < 0) return -1;
    if (!pd_ok) {
        RT_QS_ERR("ERR_INTERNAL", "QS_HESSIAN_CHOLESKY_INV: H_inv Cholesky failed");
        return -1;
    }
    unsigned gt = (unsigned)((uK + 31u) / 32u);
    void *ptr[] = {&pL, &pU, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_TRANSPOSE, gt, gt, 256u, ptr, errcode, errbuf, errsz);
}

/* QS_GPTQ_COL_UPDATE w_work u_mat codes scales err_blk N K col_off mse_grid */
static int rt_qs_gptq_col_update(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ww = NULL, *um = NULL, *cd = NULL, *sc = NULL, *eb = NULL;
    int N = 0, K = 0, col_off = 0, mse_grid = 0;
    uint64_t nk = 0, kk = 0, nc = 0, ns = 0, ne = 0;
    if (!rt_qs_slot(st, a[0], false, &ww) || !rt_qs_slot(st, a[1], false, &um) ||
        !rt_qs_slot(st, a[2], false, &cd) || !rt_qs_slot(st, a[3], false, &sc) ||
        !rt_qs_slot(st, a[4], false, &eb) ||
        !rt_parse_int(a[5], &N) || !rt_parse_int(a[6], &K) ||
        !rt_parse_int(a[7], &col_off) || !rt_parse_int(a[8], &mse_grid) ||
        N < 1 || K < 128 || (K & 127) != 0 || col_off < 0 || (col_off & 127) != 0 ||
        (int64_t)col_off + 128 > (int64_t)K || mse_grid < 0 || mse_grid > 12 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 3), &nc) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 7), &ns) ||
        !rt_qs_mul_u64((uint64_t)N, 128ULL, &ne) ||
        !rt_qs_fits(ww, DT_F32, nk, 16u) || !rt_qs_fits(um, DT_F32, kk, 16u) ||
        !rt_qs_fits(cd, DT_U32, nc, 4u) || !rt_qs_fits(sc, DT_F32, ns, 4u) ||
        !rt_qs_fits(eb, DT_F32, ne, 4u) ||
        rt_qs_overlap(ww, um) ||
        rt_qs_overlap(cd, ww) || rt_qs_overlap(cd, um) || rt_qs_overlap(cd, sc) || rt_qs_overlap(cd, eb) ||
        rt_qs_overlap(sc, ww) || rt_qs_overlap(sc, um) || rt_qs_overlap(sc, eb) ||
        rt_qs_overlap(eb, ww) || rt_qs_overlap(eb, um)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_COL_UPDATE: bad slot, dtype, alignment, shape, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr pw = ww->dev_ptr, pu = um->dev_ptr, pc = cd->dev_ptr, ps = sc->dev_ptr, pe = eb->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uOff = (uint32_t)col_off, uGrid = (uint32_t)mse_grid;
    void *params[] = {&pw, &pu, &pc, &ps, &pe, &uN, &uK, &uOff, &uGrid};
    return rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)((uN + 3u) / 4u), 1u, 128u, params, errcode, errbuf, errsz);
}

/* QS_GPTQ_QUANT_W4 w_bf16 u_mat|0 codes scales N K group mse_grid */
static int rt_qs_gptq_quant_w4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *wb = NULL, *um = NULL, *cd = NULL, *sc = NULL;
    int N = 0, K = 0, grp = 0, mse_grid = 0;
    uint64_t nk = 0, kk = 0, nc = 0, ns = 0, ww_bytes = 0, eb_bytes = 0;
    if (!rt_qs_slot(st, a[0], false, &wb) || !rt_qs_slot(st, a[1], true, &um) ||
        !rt_qs_slot(st, a[2], false, &cd) || !rt_qs_slot(st, a[3], false, &sc) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        !rt_parse_int(a[6], &grp) || !rt_parse_int(a[7], &mse_grid) ||
        N < 1 || K < 128 || (K & 127) != 0 || grp != 128 || mse_grid < 0 || mse_grid > 12 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)K, (uint64_t)K, &kk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 3), &nc) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 7), &ns) ||
        !rt_qs_mul_u64(nk, 4ULL, &ww_bytes) ||
        !rt_qs_mul_u64((uint64_t)N, 512ULL, &eb_bytes) ||
        !rt_qs_fits(wb, DT_BF16, nk, 8u) || (um && !rt_qs_fits(um, DT_F32, kk, 16u)) ||
        !rt_qs_fits(cd, DT_U32, nc, 4u) || !rt_qs_fits(sc, DT_F32, ns, 4u) ||
        rt_qs_overlap(cd, wb) || (um && rt_qs_overlap(cd, um)) || rt_qs_overlap(cd, sc) ||
        rt_qs_overlap(sc, wb) || (um && rt_qs_overlap(sc, um))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: bad slot, dtype, alignment, shape (group=128), or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (!um) {
        /* Fast single-pass W4A16 RTN g128 path (1 warp = 1 group of 128). */
        CUdeviceptr pwb = wb->dev_ptr, pc = cd->dev_ptr, ps = sc->dev_ptr;
        uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
        uint64_t gx64 = (ns + 7ULL) / 8ULL;
        if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: grid overflow"); return -1; }
        void *prtn[] = {&pwb, &pc, &ps, &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_QUANT_W4_RTN, (unsigned)gx64, 1u, 256u, prtn, errcode, errbuf, errsz);
    }
    if (!rt_cublas_init(st)) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS_GPTQ_QUANT_W4 requires cuBLAS");
        return -1;
    }
    uint64_t gx_cv64 = (nk + 255ULL) / 256ULL;
    if (gx_cv64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_GPTQ_QUANT_W4: grid overflow"); return -1; }
    if (!rt_qs_ensure_scratch(st, qs, (size_t)ww_bytes, (size_t)eb_bytes, errcode, errbuf, errsz)) return -1;

    CUdeviceptr pwb = wb->dev_ptr, pww = qs->scratch_a, peb = qs->scratch_b;
    CUdeviceptr pu = um->dev_ptr, pc = cd->dev_ptr, ps = sc->dev_ptr;
    unsigned gx_cv = (unsigned)gx_cv64;
    void *pcv[] = {&pwb, &pww, &nk};
    if (rt_qs_launch(st, qs, RT_QS_FN_BF16_TO_F32, gx_cv, 1u, 256u, pcv, errcode, errbuf, errsz) < 0) return -1;

    (void)rt_cublas_set_stream(st, st->cu.stream);
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K, uGrid = (uint32_t)mse_grid;
    for (uint32_t col_off = 0u; col_off < uK; col_off += 128u) {
        void *pb[] = {&pww, &pu, &pc, &ps, &peb, &uN, &uK, &col_off, &uGrid};
        if (rt_qs_launch(st, qs, RT_QS_FN_GPTQ_BLK128, (unsigned)((uN + 3u) / 4u), 1u, 128u,
                         pb, errcode, errbuf, errsz) < 0) return -1;
        if (col_off + 128u < uK) {
            uint32_t rem = uK - (col_off + 128u);
            CUdeviceptr pU12 = pu + ((uint64_t)col_off * (uint64_t)uK + (uint64_t)(col_off + 128u)) * 4ULL;
            CUdeviceptr pW2  = pww + (uint64_t)(col_off + 128u) * 4ULL;
            cublasStatus_t cs = rt_qs_sgemm_fast(st, CUBLAS_OP_N, CUBLAS_OP_N,
                                                 (int)rem, (int)uN, 128, -1.0f,
                                                 pU12, (int)uK, peb, 128, 1.0f, pW2, (int)uK, false);
            if (cs != CUBLAS_STATUS_SUCCESS) {
                RT_QS_ERR("ERR_CUDA", "QS_GPTQ_QUANT_W4 trailing SGEMM failed: %d", (int)cs);
                return -1;
            }
            st->cublas_calls++;
        }
    }
    return 1;
}

/* QS_AWQ_SCALE_WEIGHT w_in act_norm w_out inv_scale N K alpha */
static int rt_qs_awq_scale_weight(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *an = NULL, *wout = NULL, *invs = NULL;
    int N = 0, K = 0;
    float alpha = 0.5f;
    uint64_t nk = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &an) ||
        !rt_qs_slot(st, a[2], false, &wout) || !rt_qs_slot(st, a[3], false, &invs) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        !rt_qs_parse_f32(a[6], &alpha) || N < 1 || K < 1 || alpha < 0.0f || alpha > 2.0f ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_fits(win, DT_BF16, nk, 2u) || !rt_qs_fits(an, DT_F32, (uint64_t)K, 4u) ||
        !rt_qs_fits(wout, DT_BF16, nk, 2u) || !rt_qs_fits(invs, DT_F32, (uint64_t)K, 4u) ||
        rt_qs_overlap(wout, an) || rt_qs_overlap(wout, invs) || rt_qs_overlap(invs, an) ||
        rt_qs_overlap(invs, win) || (wout != win && rt_qs_overlap(wout, win))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_AWQ_SCALE_WEIGHT: bad slot, dtype, shape, alpha, or alias");
        return -1;
    }
    uint64_t gx64 = (nk + 255ULL) / 256ULL;
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_AWQ_SCALE_WEIGHT: grid overflow"); return -1; }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (!rt_qs_ensure_scratch(st, qs, (size_t)K * 4u, 0u, errcode, errbuf, errsz)) return -1;
    CUdeviceptr pan = an->dev_ptr, psc = qs->scratch_a, pinv = invs->dev_ptr;
    CUdeviceptr pwi = win->dev_ptr, pwo = wout->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *p1[] = {&pan, &psc, &pinv, &uK, &alpha};
    if (rt_qs_launch(st, qs, RT_QS_FN_AWQ_SCALES, 1u, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&pwi, &psc, &pwo, &uN, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_AWQ_APPLY_W, (unsigned)gx64, 1u, 256u, p2, errcode, errbuf, errsz);
}

/* QS_AWQ_FOLD_NORM norm_in inv_scale norm_out K */
static int rt_qs_awq_fold_norm(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *ni = NULL, *invs = NULL, *no = NULL;
    int K = 0;
    if (!rt_qs_slot(st, a[0], false, &ni) || !rt_qs_slot(st, a[1], false, &invs) ||
        !rt_qs_slot(st, a[2], false, &no) || !rt_parse_int(a[3], &K) || K < 1 ||
        !rt_qs_fits(ni, DT_BF16, (uint64_t)K, 2u) || !rt_qs_fits(invs, DT_F32, (uint64_t)K, 4u) ||
        !rt_qs_fits(no, DT_BF16, (uint64_t)K, 2u) ||
        rt_qs_overlap(no, invs) || (no != ni && rt_qs_overlap(no, ni))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_AWQ_FOLD_NORM: bad slot, dtype, K, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr pni = ni->dev_ptr, pinv = invs->dev_ptr, pno = no->dev_ptr;
    uint32_t uK = (uint32_t)K;
    void *params[] = {&pni, &pinv, &pno, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_AWQ_FOLD_NORM, (unsigned)((uK + 255u) / 256u), 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_QUANT_MXFP4 w_in blocks scales N K */
static int rt_qs_quant_mxfp4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *blk = NULL, *sc = NULL;
    int N = 0, K = 0;
    uint64_t nk = 0, nb = 0, ns = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &blk) ||
        !rt_qs_slot(st, a[2], false, &sc) ||
        !rt_parse_int(a[3], &N) || !rt_parse_int(a[4], &K) ||
        N < 1 || K < 32 || (K & 31) != 0 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nb) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 5), &ns) ||
        !rt_qs_fits(win, DT_BF16, nk, 16u) || !rt_qs_fits(blk, DT_U8, nb, 16u) ||
        !rt_qs_fits(sc, DT_U8, ns, 1u) ||
        rt_qs_overlap(blk, win) || rt_qs_overlap(sc, win) || rt_qs_overlap(blk, sc)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_MXFP4 expects bf16 w_in[N,K], u8 blocks[N,K/2], u8 scales[N,K/32] (K%%32==0)");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t gx64 = (ns + 7ULL) / 8ULL; /* 8 warps = 8 blocks of 32 per CTA */
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_MXFP4: grid overflow"); return -1; }
    CUdeviceptr pw = win->dev_ptr, pb = blk->dev_ptr, ps = sc->dev_ptr;
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *params[] = {&pw, &pb, &ps, &uN, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_QUANT_MXFP4, (unsigned)gx64, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_QUANT_NVFP4 w_in w_u8 s1_u8 s2_f32 N K */
static int rt_qs_quant_nvfp4(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *win = NULL, *wu = NULL, *s1 = NULL, *s2 = NULL;
    int N = 0, K = 0;
    uint64_t nk = 0, nb = 0, ns1 = 0;
    if (!rt_qs_slot(st, a[0], false, &win) || !rt_qs_slot(st, a[1], false, &wu) ||
        !rt_qs_slot(st, a[2], false, &s1) || !rt_qs_slot(st, a[3], false, &s2) ||
        !rt_parse_int(a[4], &N) || !rt_parse_int(a[5], &K) ||
        N < 1 || K < 16 || (K & 15) != 0 ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)K, &nk) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nb) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 4), &ns1) ||
        !rt_qs_fits(win, DT_BF16, nk, 16u) || !rt_qs_fits(wu, DT_U8, nb, 8u) ||
        !rt_qs_fits(s1, DT_U8, ns1, 1u) || !rt_qs_fits(s2, DT_F32, 1u, 4u) ||
        rt_qs_overlap(wu, win) || rt_qs_overlap(s1, win) || rt_qs_overlap(s2, win) ||
        rt_qs_overlap(wu, s1) || rt_qs_overlap(wu, s2) || rt_qs_overlap(s1, s2)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_NVFP4 expects bf16 w_in[N,K], u8 w[N,K/2], u8 s1[N,K/16], f32 s2[1] (K%%16==0)");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    if (st->cu.cuMemsetD32Async(qs->small_dev + 16u, 0u, 1u, st->cu.stream) != CUDA_SUCCESS) {
        RT_QS_ERR("ERR_CUDA", "QS_QUANT_NVFP4 memset failed");
        return -1;
    }
    CUdeviceptr pw = win->dev_ptr, pwu = wu->dev_ptr, ps1 = s1->dev_ptr, ps2 = s2->dev_ptr;
    CUdeviceptr pamax = qs->small_dev + 16u;
    void *p1[] = {&pw, &pamax, &nk};
    if (rt_qs_launch(st, qs, RT_QS_FN_TENSOR_AMAX, 256u, 1u, 256u, p1, errcode, errbuf, errsz) < 0) return -1;
    void *p2[] = {&pamax, &ps2};
    if (rt_qs_launch(st, qs, RT_QS_FN_NVFP4_SET_S2, 1u, 1u, 1u, p2, errcode, errbuf, errsz) < 0) return -1;
    uint64_t gx64 = (ns1 + 15ULL) / 16ULL; /* 16 half-warps = 16 blocks of 16 per CTA */
    if (gx64 > 0x7FFFFFFFULL) { RT_QS_ERR("ERR_INVALID_ARG", "QS_QUANT_NVFP4: grid overflow"); return -1; }
    uint32_t uN = (uint32_t)N, uK = (uint32_t)K;
    void *p3[] = {&pw, &pwu, &ps1, &ps2, &uN, &uK};
    return rt_qs_launch(st, qs, RT_QS_FN_QUANT_NVFP4, (unsigned)gx64, 1u, 256u, p3, errcode, errbuf, errsz);
}

/* QS_MXFP4_GEMV_BF16 x blocks scales res|0 out M N K */
static int rt_qs_mxfp4_gemv(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *x = NULL, *blk = NULL, *sc = NULL, *res = NULL, *out = NULL;
    int M = 0, N = 0, K = 0;
    uint64_t mk = 0, mn = 0, nb = 0, ns = 0;
    if (!rt_qs_slot(st, a[0], false, &x) || !rt_qs_slot(st, a[1], false, &blk) ||
        !rt_qs_slot(st, a[2], false, &sc) || !rt_qs_slot(st, a[3], true, &res) ||
        !rt_qs_slot(st, a[4], false, &out) ||
        !rt_parse_int(a[5], &M) || !rt_parse_int(a[6], &N) || !rt_parse_int(a[7], &K) ||
        M < 1 || M > 64 || N < 1 || K < 32 || (K & 31) != 0) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_MXFP4_GEMV_BF16 expects x blocks scales res|0 out M(1..64) N K(K%%32==0)");
        return -1;
    }
    if (M > 8 && ((K & 63) != 0 || (N & 7) != 0)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_MXFP4_GEMV_BF16 for M>8 requires N%%8==0 and K%%64==0");
        return -1;
    }
    if (!rt_qs_mul_u64((uint64_t)M, (uint64_t)K, &mk) ||
        !rt_qs_mul_u64((uint64_t)M, (uint64_t)N, &mn) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 1), &nb) ||
        !rt_qs_mul_u64((uint64_t)N, (uint64_t)(K >> 5), &ns) ||
        !rt_qs_fits(x, DT_BF16, mk, 16u) || !rt_qs_fits(blk, DT_U8, nb, 16u) ||
        !rt_qs_fits(sc, DT_U8, ns, 1u) || !rt_qs_fits(out, DT_BF16, mn, 2u) ||
        (res && !rt_qs_fits(res, DT_BF16, mn, 2u)) ||
        rt_qs_overlap(out, x) || rt_qs_overlap(out, blk) || rt_qs_overlap(out, sc) ||
        (res && res != out && rt_qs_overlap(out, res))) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_MXFP4_GEMV_BF16: bad slot dtype, size, alignment, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    uint64_t cap_hs[5] = {0};
    for (int i = 0; i < 5; ++i) (void)rt_parse_u64(a[i], &cap_hs[i]);
    if (!rt_cuda_flash_capture_slots(st, cap_hs, 5, errcode, errbuf, errsz)) return -1;
    CUdeviceptr px = x->dev_ptr, pb = blk->dev_ptr, ps = sc->dev_ptr;
    CUdeviceptr pr = res ? res->dev_ptr : 0, po = out->dev_ptr;
    uint32_t uM = (uint32_t)M, uN = (uint32_t)N, uK = (uint32_t)K;
    if (uM == 1u) {
        void *params[] = {&px, &pb, &ps, &pr, &po, &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMV_M1, (unsigned)((uN + 3u) / 4u), 1u, 128u, params, errcode, errbuf, errsz);
    }
    if (uM <= 8u) {
        void *params[] = {&px, &pb, &ps, &pr, &po, &uM, &uN, &uK};
        return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMV_M8, (unsigned)((uN + 3u) / 4u), 1u, 128u, params, errcode, errbuf, errsz);
    }
    void *params[] = {&px, &pb, &ps, &pr, &po, &uM, &uN, &uK};
    unsigned gx = (unsigned)((uN + 31u) / 32u);
    if (uM <= 16u) {
        return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMM_M16, gx, 1u, 128u, params, errcode, errbuf, errsz);
    }
    unsigned gy = (unsigned)((uM + 31u) / 32u);
    return rt_qs_launch(st, qs, RT_QS_FN_MXFP4_GEMM_M32, gx, gy, 128u, params, errcode, errbuf, errsz);
}

/* QS_EVAL_LOGITS ref_logits cand_logits targets out_metrics T V */
static int rt_qs_eval_logits(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *rl = NULL, *cl = NULL, *tg = NULL, *om = NULL;
    int T = 0, V = 0;
    uint64_t tv = 0, t4 = 0;
    if (!rt_qs_slot(st, a[0], false, &rl) || !rt_qs_slot(st, a[1], false, &cl) ||
        !rt_qs_slot(st, a[2], false, &tg) || !rt_qs_slot(st, a[3], false, &om) ||
        !rt_parse_int(a[4], &T) || !rt_parse_int(a[5], &V) || T < 1 || T > 0x3FFFFFFF || V < 1 ||
        (rl->dtype != DT_F32 && rl->dtype != DT_BF16) ||
        (cl->dtype != DT_F32 && cl->dtype != DT_BF16) ||
        !rt_qs_mul_u64((uint64_t)T, (uint64_t)V, &tv) ||
        !rt_qs_mul_u64((uint64_t)T, 4ULL, &t4) ||
        !rt_qs_fits(rl, rl->dtype, tv, 2u) || !rt_qs_fits(cl, cl->dtype, tv, 2u) ||
        !rt_qs_fits(tg, DT_I32, (uint64_t)T, 4u) || !rt_qs_fits(om, DT_F32, t4, 4u) ||
        rt_qs_overlap(om, rl) || rt_qs_overlap(om, cl) || rt_qs_overlap(om, tg)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_EVAL_LOGITS: bad slot, dtype, shape, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr pr = rl->dev_ptr, pc = cl->dev_ptr, pt = tg->dev_ptr, po = om->dev_ptr;
    uint32_t uT = (uint32_t)T, uV = (uint32_t)V;
    uint32_t rf = (rl->dtype == DT_F32) ? 1u : 0u, cf = (cl->dtype == DT_F32) ? 1u : 0u;
    void *params[] = {&pr, &pc, &pt, &po, &uT, &uV, &rf, &cf};
    return rt_qs_launch(st, qs, RT_QS_FN_EVAL_LOGITS, (unsigned)uT, 1u, 256u, params, errcode, errbuf, errsz);
}

/* QS_KL_DISTILL_BWD student_logits teacher_logits targets d_logits out_loss T V kl_weight total_valid */
static int rt_qs_kl_distill_bwd(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *sl = NULL, *tl = NULL, *tg = NULL, *dl = NULL, *ol = NULL;
    int T = 0, V = 0, tvalid = 0;
    float kl_w = 0.7f;
    uint64_t tv = 0;
    if (!rt_qs_slot(st, a[0], false, &sl) || !rt_qs_slot(st, a[1], false, &tl) ||
        !rt_qs_slot(st, a[2], false, &tg) || !rt_qs_slot(st, a[3], false, &dl) ||
        !rt_qs_slot(st, a[4], false, &ol) ||
        !rt_parse_int(a[5], &T) || !rt_parse_int(a[6], &V) ||
        !rt_qs_parse_f32(a[7], &kl_w) || !rt_parse_int(a[8], &tvalid) ||
        T < 1 || V < 1 || tvalid < 1 || kl_w < 0.0f || kl_w > 1.0f ||
        (sl->dtype != DT_F32 && sl->dtype != DT_BF16) ||
        (tl->dtype != DT_F32 && tl->dtype != DT_BF16) ||
        (dl->dtype != DT_F32 && dl->dtype != DT_BF16) ||
        !rt_qs_mul_u64((uint64_t)T, (uint64_t)V, &tv) ||
        !rt_qs_fits(sl, sl->dtype, tv, 2u) || !rt_qs_fits(tl, tl->dtype, tv, 2u) ||
        !rt_qs_fits(tg, DT_I32, (uint64_t)T, 4u) || !rt_qs_fits(dl, dl->dtype, tv, 2u) ||
        !rt_qs_fits(ol, DT_F32, (uint64_t)T, 4u) ||
        rt_qs_overlap(dl, tl) || rt_qs_overlap(dl, tg) || rt_qs_overlap(dl, ol) ||
        (dl != sl && rt_qs_overlap(dl, sl)) ||
        (dl == sl && dl->dtype != sl->dtype) ||
        rt_qs_overlap(ol, sl) || rt_qs_overlap(ol, tl) || rt_qs_overlap(ol, tg)) {
        RT_QS_ERR("ERR_INVALID_ARG", "QS_KL_DISTILL_BWD: bad slot, dtype, shape, kl_w, or alias");
        return -1;
    }
    RtQsState *qs = rt_qs_ensure(st, errcode, errbuf, errsz);
    if (!qs) return -1;
    CUdeviceptr ps = sl->dev_ptr, pt = tl->dev_ptr, ptg = tg->dev_ptr, pd = dl->dev_ptr, po = ol->dev_ptr;
    uint32_t uT = (uint32_t)T, uV = (uint32_t)V;
    uint32_t sf = (sl->dtype == DT_F32) ? 1u : 0u;
    uint32_t tf = (tl->dtype == DT_F32) ? 1u : 0u;
    uint32_t df = (dl->dtype == DT_F32) ? 1u : 0u;
    float inv_tv = 1.0f / (float)tvalid;
    void *params[] = {&ps, &pt, &ptg, &pd, &po, &uT, &uV, &sf, &tf, &df, &kl_w, &inv_tv};
    return rt_qs_launch(st, qs, RT_QS_FN_KL_DISTILL_BWD, (unsigned)uT, 1u, 256u, params, errcode, errbuf, errsz);
}

static void rt_cuda_qs_prepare_capture(RtState *st) {
    char ec[64] = {0}, eb[128] = {0};
    if (rt_qs_supported(st)) (void)rt_qs_ensure(st, ec, eb, sizeof(eb));
}

/* Returns 1 handled OK, -1 handled error, 0 not a QS_ verb. */
static int rt_cuda_qs_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                   char *payload, size_t psz, char *errcode, char *errbuf, size_t errsz) {
    if (strncmp(verb, "QS_", 3) != 0) return 0;
    payload[0] = '\0';
    if (!rt_qs_supported(st)) {
        RT_QS_ERR("ERR_UNSUPPORTED", "QS kernels require a real NVIDIA CUDA device with sm_80 or newer");
        return -1;
    }
    char **a = toks + 3;
    int nargs = ntoks - 3;
    if (strcmp(verb, "QS_PREPARE") == 0) {
        if (nargs != 0) { RT_QS_ERR("ERR_PARSE", "QS_PREPARE expects 0 args"); return -1; }
        if (!rt_qs_ensure(st, errcode, errbuf, errsz)) return -1;
        (void)rt_cublas_init(st);
        snprintf(payload, psz, "ready");
        return 1;
    }
    if (strcmp(verb, "QS_ACCUM_L2_SQ") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_ACCUM_L2_SQ expects 4 args"); return -1; }
        return rt_qs_accum_l2_sq(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_COL_SQRT") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_COL_SQRT expects 4 args"); return -1; }
        return rt_qs_col_sqrt(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_WANDA_24_PRUNE_COMPRESS") == 0) {
        if (nargs != 6) { RT_QS_ERR("ERR_PARSE", "QS_WANDA_24_PRUNE_COMPRESS expects 6 args"); return -1; }
        return rt_qs_wanda_24(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_SP24_APPLY_LORA") == 0) {
        if (nargs != 9) { RT_QS_ERR("ERR_PARSE", "QS_SP24_APPLY_LORA expects 9 args"); return -1; }
        return rt_qs_sp24_apply_lora(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_SP24_MASK_GRAD") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_SP24_MASK_GRAD expects 4 args"); return -1; }
        return rt_qs_sp24_mask_grad(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_HESSIAN_ACCUM") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_HESSIAN_ACCUM expects 4 args"); return -1; }
        return rt_qs_hessian_accum(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_HESSIAN_CHOLESKY_INV") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_HESSIAN_CHOLESKY_INV expects 4 args"); return -1; }
        return rt_qs_hessian_cholesky_inv(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_GPTQ_COL_UPDATE") == 0) {
        if (nargs != 9) { RT_QS_ERR("ERR_PARSE", "QS_GPTQ_COL_UPDATE expects 9 args"); return -1; }
        return rt_qs_gptq_col_update(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_GPTQ_QUANT_W4") == 0) {
        if (nargs != 8) { RT_QS_ERR("ERR_PARSE", "QS_GPTQ_QUANT_W4 expects 8 args"); return -1; }
        return rt_qs_gptq_quant_w4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_AWQ_SCALE_WEIGHT") == 0) {
        if (nargs != 7) { RT_QS_ERR("ERR_PARSE", "QS_AWQ_SCALE_WEIGHT expects 7 args"); return -1; }
        return rt_qs_awq_scale_weight(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_AWQ_FOLD_NORM") == 0) {
        if (nargs != 4) { RT_QS_ERR("ERR_PARSE", "QS_AWQ_FOLD_NORM expects 4 args"); return -1; }
        return rt_qs_awq_fold_norm(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_QUANT_MXFP4") == 0) {
        if (nargs != 5) { RT_QS_ERR("ERR_PARSE", "QS_QUANT_MXFP4 expects 5 args"); return -1; }
        return rt_qs_quant_mxfp4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_QUANT_NVFP4") == 0) {
        if (nargs != 6) { RT_QS_ERR("ERR_PARSE", "QS_QUANT_NVFP4 expects 6 args"); return -1; }
        return rt_qs_quant_nvfp4(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_MXFP4_GEMV_BF16") == 0) {
        if (nargs != 8) { RT_QS_ERR("ERR_PARSE", "QS_MXFP4_GEMV_BF16 expects 8 args"); return -1; }
        return rt_qs_mxfp4_gemv(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_EVAL_LOGITS") == 0) {
        if (nargs != 6) { RT_QS_ERR("ERR_PARSE", "QS_EVAL_LOGITS expects 6 args"); return -1; }
        return rt_qs_eval_logits(st, a, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "QS_KL_DISTILL_BWD") == 0) {
        if (nargs != 9) { RT_QS_ERR("ERR_PARSE", "QS_KL_DISTILL_BWD expects 9 args"); return -1; }
        return rt_qs_kl_distill_bwd(st, a, errcode, errbuf, errsz);
    }
    RT_QS_ERR("ERR_PARSE", "unknown QS verb");
    return -1;
}

#endif /* ALIEN_ML_RT_CUDA_QUANT_SUITE_H */
