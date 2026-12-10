#ifndef ALIEN_ML_RT_CUBLASLT_FP4_H
#define ALIEN_ML_RT_CUBLASLT_FP4_H

/* Native Blackwell (sm_100 / sm_103) Hardware FP4 (NVFP4 & MXFP4) cuBLASLt 13+ Engine,
 * Fused BF16->NVFP4 Quant+Swizzle, 4-Rows/Warp HBM3e NVFP4 GEMV, and Wide BF16 RMSNorm (D <= 65536).
 *
 * PTX compiled (.target sm_80) with nvcc 12.8 and verified 0 B stack / 0 B spill across
 * ptxas 12.8 (sm_80..sm_100a), ptxas 13.0 (sm_80..sm_103a), and libnvJitLink 13.3 (sm_103a).
 *
 * Verbs:
 *   FP4_LT_PREPARE
 *   FP4_LT_GEMM mode a b sa sb c|0 d M N K alpha beta
 *     (M >= 1; when M % 16 != 0, A/D/C buffers must be allocated for ceil16(M) rows and
 *      FP4_QUANT_NVFP4 zero-pads SFA rows >= M so Blackwell tcgen05 computes exact rows 0..M-1)
 *   FP4_SWIZZLE_SF mode sf_in sf_out rows K [exp_shift]
 *   FP4_QUANT_NVFP4 x q sf_swiz s2|0 M K
 */

#include <dlfcn.h>
#include <limits.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define RT_FP4_CUDA_R_4F_E2M1            ((cudaDataType_t)33)
#define RT_FP4_LT_SCALE_VEC16_UE4M3      1
#define RT_FP4_LT_SCALE_VEC32_UE8M0      2
#define RT_FP4_DESC_A_SCALE_POINTER      17
#define RT_FP4_DESC_B_SCALE_POINTER      18
#define RT_FP4_DESC_A_SCALE_MODE         31
#define RT_FP4_DESC_B_SCALE_MODE         32
#define RT_FP4_LT_CACHE_SIZE             64
#define RT_FP4_LT_HEUR_MAX               16
#define RT_FP4_LT_WORKSPACE_BYTES        ((size_t)32 * 1024 * 1024)
#define RT_FP4_LT_TUNE_BUDGET_NS         UINT64_C(150000000)

/* === BEGIN EMBEDDED CUDA C SOURCE (fp4_blackwell.cu) ===
 * #include <stdint.h>
 *
 * // Alien-ML Blackwell (sm_100 / sm_103) Hardware FP4 Support & Wide-RMSNorm CUDA Kernels.
 * // Compiled to PTX (.target sm_80) with nvcc 12.8; verified 0 B stack / 0 B spill across
 * // ptxas 12.8 (sm_80..sm_100a), ptxas 13.0 (sm_80..sm_103a), and libnvJitLink 13.3 (sm_103a).
 *
 * __device__ __forceinline__ float fp4_bf16_to_f32(uint16_t b) {
 *     return __uint_as_float((uint32_t)b << 16);
 * }
 *
 * __device__ __forceinline__ uint16_t fp4_f32_to_bf16(float f) {
 *     uint32_t u = __float_as_uint(f);
 *     if ((u & 0x7fffffffu) > 0x7f800000u) return (uint16_t)0x7fc0u;
 *     uint32_t lsb = (u >> 16) & 1u;
 *     u += 0x7fffu + lsb;
 *     return (uint16_t)(u >> 16);
 * }
 *
 * __device__ __forceinline__ float fp4_ue4m3_to_f32(uint8_t b) {
 *     uint32_t e = (b >> 3) & 0xfu;
 *     uint32_t m = b & 0x7u;
 *     if (e == 0u) return (float)m * 0.001953125f;
 *     if (e == 15u && m == 7u) return 448.0f;
 *     return __uint_as_float(((e + 120u) << 23) | (m << 20));
 * }
 *
 * __device__ __forceinline__ uint8_t fp4_f32_to_ue4m3(float x) {
 *     if (!(x > 0.0f)) return 0u;
 *     if (x >= 448.0f) return 0x7eu;
 *     uint32_t u = __float_as_uint(x);
 *     int e = (int)((u >> 23) & 0xffu) - 127;
 *     uint32_t frac = u & 0x7fffffu;
 *     if (e < -9) return (x >= 0.0009765625f) ? 1u : 0u;
 *     if (e < -6) {
 *         int shift = -6 - e;
 *         uint32_t sig = (0x800000u | frac);
 *         uint32_t q = (sig + (1u << (19 + shift))) >> (20 + shift);
 *         return (q > 7u) ? 8u : (uint8_t)q;
 *     }
 *     int eu = e + 7;
 *     uint32_t m = (frac + 0x80000u) >> 20;
 *     if (m == 8u) { m = 0u; eu += 1; }
 *     if (eu >= 15 && m >= 7u) return 0x7eu;
 *     return (uint8_t)(((uint32_t)eu << 3) | (m & 7u));
 * }
 *
 * __device__ __forceinline__ uint8_t fp4_f32_to_e2m1(float v) {
 *     uint8_t sgn = (v < 0.0f) ? 8u : 0u;
 *     float a = fabsf(v);
 *     uint8_t mag = 0u;
 *     if (a < 0.25f) mag = 0u;
 *     else if (a < 0.75f) mag = 1u;
 *     else if (a < 1.25f) mag = 2u;
 *     else if (a < 1.75f) mag = 3u;
 *     else if (a < 2.50f) mag = 4u;
 *     else if (a < 3.50f) mag = 5u;
 *     else if (a < 5.00f) mag = 6u;
 *     else mag = 7u;
 *     return (uint8_t)(sgn | mag);
 * }
 *
 * // Blackwell 128x4 cuBLASLt block-scale swizzle index.
 * __device__ __forceinline__ uint64_t fp4_swiz_idx(uint32_t r, uint32_t c, uint32_t pad_c) {
 *     uint32_t tr = r >> 7;
 *     uint32_t tc = c >> 2;
 *     uint32_t lr = r & 127u;
 *     uint32_t lc = c & 3u;
 *     uint32_t tile = tr * (pad_c >> 2) + tc;
 *     uint32_t local = ((lr & 31u) << 4) + ((lr >> 5) << 2) + lc;
 *     return ((uint64_t)tile << 9) + (uint64_t)local;
 * }
 *
 * __device__ __forceinline__ uint32_t fp4_prmt(uint32_t a, uint32_t b, uint32_t sel) {
 *     uint32_t r;
 *     asm("prmt.b32 %0, %1, %2, %3;" : "=r"(r) : "r"(a), "r"(b), "r"(sel));
 *     return r;
 * }
 *
 * // Decodes 8 E2M1 nibbles packed in wp into FP32 dot product against 8 BF16 elements in xv (4x prmt).
 * __device__ __forceinline__ float fp4_dot8_prmt(uint32_t wp, uint4 xv) {
 *     const uint32_t hi0 = 0x3f3f3f00u, hi1 = 0x40404040u;
 *     const uint32_t lo0 = 0xc0800000u, lo1 = 0xc0804000u;
 *     const uint32_t sel0 = wp & 0x7777u;
 *     const uint32_t sel1 = (wp >> 16) & 0x7777u;
 *     const uint32_t sgn0 = wp & 0x8888u;
 *     const uint32_t sgn1 = (wp >> 16) & 0x8888u;
 *     const uint32_t h0 = fp4_prmt(hi0, hi1, sel0);
 *     const uint32_t l0 = fp4_prmt(lo0, lo1, sel0);
 *     const uint32_t h1 = fp4_prmt(hi0, hi1, sel1);
 *     const uint32_t l1 = fp4_prmt(lo0, lo1, sel1);
 *     float d = 0.0f;
 *     // Byte 0..3 of (h0, l0) correspond to nibbles 0..3; sign bits are at bit 3,7,11,15 of sgn0.
 *     d = fmaf(__uint_as_float(((sgn0 & 0x0008u) << 28) | ((h0 & 0x000000ffu) << 24) | ((l0 & 0x000000ffu) << 16)),
 *              __uint_as_float((xv.x & 0xffffu) << 16), d);
 *     d = fmaf(__uint_as_float(((sgn0 & 0x0080u) << 24) | ((h0 & 0x0000ff00u) << 16) | ((l0 & 0x0000ff00u) << 8)),
 *              __uint_as_float(xv.x & 0xffff0000u), d);
 *     d = fmaf(__uint_as_float(((sgn0 & 0x0800u) << 20) | ((h0 & 0x00ff0000u) << 8)  | (l0 & 0x00ff0000u)),
 *              __uint_as_float((xv.y & 0xffffu) << 16), d);
 *     d = fmaf(__uint_as_float(((sgn0 & 0x8000u) << 16) | (h0 & 0xff000000u)          | ((l0 & 0xff000000u) >> 8)),
 *              __uint_as_float(xv.y & 0xffff0000u), d);
 *     d = fmaf(__uint_as_float(((sgn1 & 0x0008u) << 28) | ((h1 & 0x000000ffu) << 24) | ((l1 & 0x000000ffu) << 16)),
 *              __uint_as_float((xv.z & 0xffffu) << 16), d);
 *     d = fmaf(__uint_as_float(((sgn1 & 0x0080u) << 24) | ((h1 & 0x0000ff00u) << 16) | ((l1 & 0x0000ff00u) << 8)),
 *              __uint_as_float(xv.z & 0xffff0000u), d);
 *     d = fmaf(__uint_as_float(((sgn1 & 0x0800u) << 20) | ((h1 & 0x00ff0000u) << 8)  | (l1 & 0x00ff0000u)),
 *              __uint_as_float((xv.w & 0xffffu) << 16), d);
 *     d = fmaf(__uint_as_float(((sgn1 & 0x8000u) << 16) | (h1 & 0xff000000u)          | ((l1 & 0xff000000u) >> 8)),
 *              __uint_as_float(xv.w & 0xffff0000u), d);
 *     return d;
 * }
 *
 * // 1. Software-pipelined 4-prmt FP32-pipe NVFP4 M=1 GEMV (4 rows/CTA, 128 threads, K%32==0).
 * extern "C" __global__ __launch_bounds__(128)
 * void alien_nvfp4_gemv_m1_fast(
 *     const uint16_t *__restrict__ x,
 *     const uint8_t  *__restrict__ w,
 *     const uint8_t  *__restrict__ s1,
 *     const float    *__restrict__ s2,
 *     const uint16_t *__restrict__ res,
 *     uint16_t       *__restrict__ out,
 *     uint32_t N,
 *     uint32_t K
 * ) {
 *     const uint32_t warp = threadIdx.x >> 5;
 *     const uint32_t lane = threadIdx.x & 31u;
 *     const uint32_t row = (blockIdx.x << 2) + warp;
 *     if (row >= N) return;
 *
 *     const uint8_t *w_row = w + (uint64_t)row * (K >> 1);
 *     const uint8_t *s1_row = s1 + (uint64_t)row * (K >> 4);
 *     float acc = 0.0f;
 *
 *     uint32_t k0 = lane * 32u;
 *     if (k0 < K) {
 *         uint4 w_cur = *reinterpret_cast<const uint4 *>(w_row + (k0 >> 1));
 *         uint16_t s_cur = *reinterpret_cast<const uint16_t *>(s1_row + (k0 >> 4));
 *         uint4 x0 = *reinterpret_cast<const uint4 *>(x + k0);
 *         uint4 x1 = *reinterpret_cast<const uint4 *>(x + k0 + 8u);
 *         uint4 x2 = *reinterpret_cast<const uint4 *>(x + k0 + 16u);
 *         uint4 x3 = *reinterpret_cast<const uint4 *>(x + k0 + 24u);
 *         for (uint32_t kn = k0 + 1024u; kn < K; kn += 1024u) {
 *             uint4 w_nxt = *reinterpret_cast<const uint4 *>(w_row + (kn >> 1));
 *             uint16_t s_nxt = *reinterpret_cast<const uint16_t *>(s1_row + (kn >> 4));
 *             uint4 nx0 = *reinterpret_cast<const uint4 *>(x + kn);
 *             uint4 nx1 = *reinterpret_cast<const uint4 *>(x + kn + 8u);
 *             uint4 nx2 = *reinterpret_cast<const uint4 *>(x + kn + 16u);
 *             uint4 nx3 = *reinterpret_cast<const uint4 *>(x + kn + 24u);
 *             float b0 = fp4_dot8_prmt(w_cur.x, x0) + fp4_dot8_prmt(w_cur.y, x1);
 *             float b1 = fp4_dot8_prmt(w_cur.z, x2) + fp4_dot8_prmt(w_cur.w, x3);
 *             acc = fmaf(b0, fp4_ue4m3_to_f32((uint8_t)(s_cur & 0xffu)), acc);
 *             acc = fmaf(b1, fp4_ue4m3_to_f32((uint8_t)(s_cur >> 8)), acc);
 *             w_cur = w_nxt; s_cur = s_nxt; x0 = nx0; x1 = nx1; x2 = nx2; x3 = nx3;
 *         }
 *         float b0 = fp4_dot8_prmt(w_cur.x, x0) + fp4_dot8_prmt(w_cur.y, x1);
 *         float b1 = fp4_dot8_prmt(w_cur.z, x2) + fp4_dot8_prmt(w_cur.w, x3);
 *         acc = fmaf(b0, fp4_ue4m3_to_f32((uint8_t)(s_cur & 0xffu)), acc);
 *         acc = fmaf(b1, fp4_ue4m3_to_f32((uint8_t)(s_cur >> 8)), acc);
 *     }
 *
 *     #pragma unroll
 *     for (int off = 16; off > 0; off >>= 1)
 *         acc += __shfl_down_sync(0xffffffffu, acc, off);
 *
 *     if (lane == 0u) {
 *         if (s2 != nullptr) acc *= s2[0];
 *         if (res != nullptr) acc += fp4_bf16_to_f32(res[row]);
 *         out[row] = fp4_f32_to_bf16(acc);
 *     }
 * }
 *
 * // 2. Swizzle row-major UE4M3 scales [rows, cols] -> 128x4 Blackwell cuBLASLt layout [pad_r, pad_c].
 * extern "C" __global__ void alien_fp4_swizzle_e4m3(
 *     const uint8_t *__restrict__ sf_in,
 *     uint8_t       *__restrict__ sf_out,
 *     uint32_t rows,
 *     uint32_t cols,
 *     uint32_t pad_r,
 *     uint32_t pad_c
 * ) {
 *     uint64_t idx = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
 *     uint64_t total = (uint64_t)pad_r * (uint64_t)pad_c;
 *     if (idx >= total) return;
 *     uint32_t r = (uint32_t)(idx / pad_c);
 *     uint32_t c = (uint32_t)(idx - (uint64_t)r * pad_c);
 *     uint8_t val = (r < rows && c < cols) ? sf_in[(uint64_t)r * cols + c] : 0u;
 *     sf_out[fp4_swiz_idx(r, c, pad_c)] = val;
 * }
 *
 * // 3. Convert MXFP4 VEC32 UE8M0 scales [rows, cols_nv/2] -> 128x4 swizzled VEC16 UE4M3 [pad_r, pad_c].
 * // Exact power-of-2 bijection across all 18 powers of 2 in UE4M3 (2^-9 .. 2^+8 around 2^exp_shift):
 * //   e = (int)u - 120 - exp_shift
 * //   e in [1..15] -> (e << 3); e == 0 -> 0x04; e == -1 -> 0x02; e == -2 -> 0x01;
 * //   e < -2 -> 0x00; e > 15 -> 0x78 (2^+8 max power of 2, never emits E4M3 NaN 0x7f).
 * // Caller scales GEMM alpha by ldexpf(1.0f, exp_shift_a + exp_shift_b) for full UE8M0 range compensation.
 * extern "C" __global__ void alien_fp4_mxfp4_to_nv_sf(
 *     const uint8_t *__restrict__ sf_in,
 *     uint8_t       *__restrict__ sf_out,
 *     uint32_t rows,
 *     uint32_t cols_nv,
 *     uint32_t pad_r,
 *     uint32_t pad_c,
 *     int32_t  exp_shift
 * ) {
 *     uint64_t idx = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
 *     uint64_t total = (uint64_t)pad_r * (uint64_t)pad_c;
 *     if (idx >= total) return;
 *     uint32_t r = (uint32_t)(idx / pad_c);
 *     uint32_t c = (uint32_t)(idx - (uint64_t)r * pad_c);
 *     uint8_t out_b = 0u;
 *     if (r < rows && c < cols_nv) {
 *         uint32_t in_cols = cols_nv >> 1;
 *         uint8_t u = sf_in[(uint64_t)r * in_cols + (c >> 1)];
 *         if (u > 0u && u < 255u) {
 *             int e = (int)u - 120 - (int)exp_shift;
 *             if (e >= 15) out_b = 0x78u;
 *             else if (e >= 1) out_b = (uint8_t)((uint32_t)e << 3);
 *             else if (e == 0) out_b = 0x04u;
 *             else if (e == -1) out_b = 0x02u;
 *             else if (e == -2) out_b = 0x01u;
 *             else out_b = 0u;
 *         } else if (u == 255u) {
 *             out_b = 0x78u;
 *         }
 *     }
 *     sf_out[fp4_swiz_idx(r, c, pad_c)] = out_b;
 * }
 *
 * // 4. Fused BF16 -> NVFP4 quantization (packed E2M1 + 128x4 swizzled VEC16 UE4M3 scales).
 * // Zero-pads sf_swiz rows >= M and cols >= K/16 so M=1..15 padded to M_pad=16 computes exact rows 0..M-1.
 * extern "C" __global__ void alien_fp4_quant_nvfp4(
 *     const uint16_t *__restrict__ x,
 *     uint8_t        *__restrict__ q_out,
 *     uint8_t        *__restrict__ sf_swiz,
 *     const float    *__restrict__ s2_opt,
 *     uint32_t M,
 *     uint32_t K,
 *     uint32_t pad_m,
 *     uint32_t pad_c
 * ) {
 *     uint64_t idx = (uint64_t)blockIdx.x * blockDim.x + threadIdx.x;
 *     uint64_t total = (uint64_t)pad_m * (uint64_t)pad_c;
 *     if (idx >= total) return;
 *     uint32_t r = (uint32_t)(idx / pad_c);
 *     uint32_t c = (uint32_t)(idx - (uint64_t)r * pad_c);
 *     uint32_t cols = K >> 4;
 *     if (r >= M || c >= cols) {
 *         sf_swiz[fp4_swiz_idx(r, c, pad_c)] = 0u;
 *         return;
 *     }
 *     const uint16_t *xr = x + (uint64_t)r * K + (uint64_t)c * 16u;
 *     const uint4 v0 = *reinterpret_cast<const uint4 *>(xr);
 *     const uint4 v1 = *reinterpret_cast<const uint4 *>(xr + 8u);
 *     float f[16];
 *     uint32_t uarr[8] = {v0.x, v0.y, v0.z, v0.w, v1.x, v1.y, v1.z, v1.w};
 *     float amax = 0.0f;
 *     #pragma unroll
 *     for (int i = 0; i < 8; ++i) {
 *         float a = __uint_as_float((uarr[i] & 0xffffu) << 16);
 *         float b = __uint_as_float(uarr[i] & 0xffff0000u);
 *         f[2 * i] = a;
 *         f[2 * i + 1] = b;
 *         amax = fmaxf(amax, fmaxf(fabsf(a), fabsf(b)));
 *     }
 *     float s2v = (s2_opt != nullptr && s2_opt[0] > 0.0f) ? s2_opt[0] : 1.0f;
 *     float s_req = (amax / s2v) * (1.0f / 6.0f);
 *     uint8_t sf_b = fp4_f32_to_ue4m3(s_req);
 *     float sf_v = fp4_ue4m3_to_f32(sf_b);
 *     float scale_tot = sf_v * s2v;
 *     float inv_sc = (scale_tot > 0.0f) ? (1.0f / scale_tot) : 0.0f;
 *     uint32_t pk0 = 0u, pk1 = 0u;
 *     #pragma unroll
 *     for (int i = 0; i < 4; ++i) {
 *         uint8_t n0 = fp4_f32_to_e2m1(f[2 * i] * inv_sc);
 *         uint8_t n1 = fp4_f32_to_e2m1(f[2 * i + 1] * inv_sc);
 *         pk0 |= ((uint32_t)(n0 | (n1 << 4))) << (i * 8);
 *     }
 *     #pragma unroll
 *     for (int i = 0; i < 4; ++i) {
 *         uint8_t n0 = fp4_f32_to_e2m1(f[8 + 2 * i] * inv_sc);
 *         uint8_t n1 = fp4_f32_to_e2m1(f[8 + 2 * i + 1] * inv_sc);
 *         pk1 |= ((uint32_t)(n0 | (n1 << 4))) << (i * 8);
 *     }
 *     uint2 *dst = reinterpret_cast<uint2 *>(q_out + (uint64_t)r * (K >> 1) + (uint64_t)c * 8u);
 *     *dst = make_uint2(pk0, pk1);
 *     sf_swiz[fp4_swiz_idx(r, c, pad_c)] = sf_b;
 * }
 *
 * // 5. Wide BF16 RMSNorm (+ optional fused residual add) for D in (8192, 65536], D%8==0.
 * // Uses regular global loads on x, r, xs (never ld.global.nc on mutable buffers); __ldg only on read-only w.
 * extern "C" __global__ __launch_bounds__(256)
 * void alien_rmsnorm_wide_bf16(
 *     const uint16_t *x,
 *     const uint16_t *r,
 *     const uint16_t *__restrict__ w,
 *     uint16_t       *xs,
 *     uint16_t       *__restrict__ y,
 *     uint32_t D,
 *     float eps
 * ) {
 *     __shared__ float sm_red[8];
 *     const uint32_t row = blockIdx.x;
 *     const uint32_t tid = threadIdx.x;
 *     const uint32_t lane = tid & 31u;
 *     const uint32_t warp = tid >> 5;
 *     const uint64_t off = (uint64_t)row * D;
 *     const uint32_t nvec = D >> 3;
 *
 *     const uint4 *xv = reinterpret_cast<const uint4 *>(x + off);
 *     const uint4 *rv = r ? reinterpret_cast<const uint4 *>(r + off) : nullptr;
 *     uint4 *xsv = xs ? reinterpret_cast<uint4 *>(xs + off) : nullptr;
 *
 *     float ss = 0.0f;
 *     for (uint32_t i = tid; i < nvec; i += 256u) {
 *         uint4 a = xv[i];
 *         uint32_t ua[4] = {a.x, a.y, a.z, a.w};
 *         if (rv != nullptr) {
 *             uint4 b = rv[i];
 *             uint32_t ub[4] = {b.x, b.y, b.z, b.w};
 *             uint32_t uc[4];
 *             #pragma unroll
 *             for (int j = 0; j < 4; ++j) {
 *                 float f0 = __uint_as_float((ua[j] & 0xffffu) << 16) + __uint_as_float((ub[j] & 0xffffu) << 16);
 *                 float f1 = __uint_as_float(ua[j] & 0xffff0000u) + __uint_as_float(ub[j] & 0xffff0000u);
 *                 ss = fmaf(f0, f0, ss);
 *                 ss = fmaf(f1, f1, ss);
 *                 uc[j] = (uint32_t)fp4_f32_to_bf16(f0) | ((uint32_t)fp4_f32_to_bf16(f1) << 16);
 *             }
 *             if (xsv != nullptr) xsv[i] = make_uint4(uc[0], uc[1], uc[2], uc[3]);
 *         } else {
 *             #pragma unroll
 *             for (int j = 0; j < 4; ++j) {
 *                 float f0 = __uint_as_float((ua[j] & 0xffffu) << 16);
 *                 float f1 = __uint_as_float(ua[j] & 0xffff0000u);
 *                 ss = fmaf(f0, f0, ss);
 *                 ss = fmaf(f1, f1, ss);
 *             }
 *             if (xsv != nullptr) xsv[i] = a;
 *         }
 *     }
 *
 *     #pragma unroll
 *     for (int off_s = 16; off_s > 0; off_s >>= 1)
 *         ss += __shfl_xor_sync(0xffffffffu, ss, off_s);
 *     if (lane == 0u) sm_red[warp] = ss;
 *     __syncthreads();
 *     if (warp == 0u) {
 *         float v = (lane < 8u) ? sm_red[lane] : 0.0f;
 *         #pragma unroll
 *         for (int off_s = 4; off_s > 0; off_s >>= 1)
 *             v += __shfl_xor_sync(0xffffffffu, v, off_s);
 *         if (lane == 0u) sm_red[0] = rsqrtf(v / (float)D + eps);
 *     }
 *     __syncthreads();
 *     const float inv_rms = sm_red[0];
 *
 *     const uint4 *wv = w ? reinterpret_cast<const uint4 *>(w) : nullptr;
 *     uint4 *yv = reinterpret_cast<uint4 *>(y + off);
 *     for (uint32_t i = tid; i < nvec; i += 256u) {
 *         uint4 a;
 *         if (xsv != nullptr) {
 *             a = xsv[i];
 *         } else if (rv != nullptr) {
 *             uint4 ax = xv[i], bx = rv[i];
 *             uint32_t ua[4] = {ax.x, ax.y, ax.z, ax.w};
 *             uint32_t ub[4] = {bx.x, bx.y, bx.z, bx.w};
 *             uint32_t uc[4];
 *             #pragma unroll
 *             for (int j = 0; j < 4; ++j) {
 *                 float f0 = __uint_as_float((ua[j] & 0xffffu) << 16) + __uint_as_float((ub[j] & 0xffffu) << 16);
 *                 float f1 = __uint_as_float(ua[j] & 0xffff0000u) + __uint_as_float(ub[j] & 0xffff0000u);
 *                 uc[j] = (uint32_t)fp4_f32_to_bf16(f0) | ((uint32_t)fp4_f32_to_bf16(f1) << 16);
 *             }
 *             a = make_uint4(uc[0], uc[1], uc[2], uc[3]);
 *         } else {
 *             a = xv[i];
 *         }
 *         uint32_t ua[4] = {a.x, a.y, a.z, a.w};
 *         uint32_t uy[4];
 *         if (wv != nullptr) {
 *             uint4 ww = __ldg(wv + i);
 *             uint32_t uw[4] = {ww.x, ww.y, ww.z, ww.w};
 *             #pragma unroll
 *             for (int j = 0; j < 4; ++j) {
 *                 float f0 = __uint_as_float((ua[j] & 0xffffu) << 16) * inv_rms * __uint_as_float((uw[j] & 0xffffu) << 16);
 *                 float f1 = __uint_as_float(ua[j] & 0xffff0000u) * inv_rms * __uint_as_float(uw[j] & 0xffff0000u);
 *                 uy[j] = (uint32_t)fp4_f32_to_bf16(f0) | ((uint32_t)fp4_f32_to_bf16(f1) << 16);
 *             }
 *         } else {
 *             #pragma unroll
 *             for (int j = 0; j < 4; ++j) {
 *                 float f0 = __uint_as_float((ua[j] & 0xffffu) << 16) * inv_rms;
 *                 float f1 = __uint_as_float(ua[j] & 0xffff0000u) * inv_rms;
 *                 uy[j] = (uint32_t)fp4_f32_to_bf16(f0) | ((uint32_t)fp4_f32_to_bf16(f1) << 16);
 *             }
 *         }
 *         yv[i] = make_uint4(uy[0], uy[1], uy[2], uy[3]);
 *     }
 * }
 * === END EMBEDDED CUDA C SOURCE (fp4_blackwell.cu) === */

static const char RT_FP4_BLACKWELL_PTX[] =
    "//\n"
    "// Generated by NVIDIA NVVM Compiler\n"
    "//\n"
    "// Compiler Build ID: CL-35583870\n"
    "// Cuda compilation tools, release 12.8, V12.8.93\n"
    "// Based on NVVM 7.0.1\n"
    "//\n"
    "\n"
    ".version 8.7\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    "\t// .globl\talien_nvfp4_gemv_m1_fast\n"
    "// _ZZ23alien_rmsnorm_wide_bf16E6sm_red has been demoted\n"
    "\n"
    ".visible .entry alien_nvfp4_gemv_m1_fast(\n"
    "\t.param .u64 alien_nvfp4_gemv_m1_fast_param_0,\n"
    "\t.param .u64 alien_nvfp4_gemv_m1_fast_param_1,\n"
    "\t.param .u64 alien_nvfp4_gemv_m1_fast_param_2,\n"
    "\t.param .u64 alien_nvfp4_gemv_m1_fast_param_3,\n"
    "\t.param .u64 alien_nvfp4_gemv_m1_fast_param_4,\n"
    "\t.param .u64 alien_nvfp4_gemv_m1_fast_param_5,\n"
    "\t.param .u32 alien_nvfp4_gemv_m1_fast_param_6,\n"
    "\t.param .u32 alien_nvfp4_gemv_m1_fast_param_7\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "\t.reg .pred \t%p<30>;\n"
    "\t.reg .b16 \t%rs<36>;\n"
    "\t.reg .f32 \t%f<254>;\n"
    "\t.reg .b32 \t%r<918>;\n"
    "\t.reg .b64 \t%rd<40>;\n"
    "\n"
    "\n"
    "\tld.param.u64 \t%rd1, [alien_nvfp4_gemv_m1_fast_param_0];\n"
    "\tld.param.u64 \t%rd2, [alien_nvfp4_gemv_m1_fast_param_1];\n"
    "\tld.param.u64 \t%rd3, [alien_nvfp4_gemv_m1_fast_param_2];\n"
    "\tld.param.u64 \t%rd4, [alien_nvfp4_gemv_m1_fast_param_3];\n"
    "\tld.param.u64 \t%rd5, [alien_nvfp4_gemv_m1_fast_param_4];\n"
    "\tld.param.u64 \t%rd6, [alien_nvfp4_gemv_m1_fast_param_5];\n"
    "\tld.param.u32 \t%r101, [alien_nvfp4_gemv_m1_fast_param_6];\n"
    "\tld.param.u32 \t%r100, [alien_nvfp4_gemv_m1_fast_param_7];\n"
    "\tmov.u32 \t%r102, %tid.x;\n"
    "\tshr.u32 \t%r103, %r102, 5;\n"
    "\tand.b32  \t%r1, %r102, 31;\n"
    "\tmov.u32 \t%r104, %ctaid.x;\n"
    "\tshl.b32 \t%r105, %r104, 2;\n"
    "\tadd.s32 \t%r2, %r105, %r103;\n"
    "\tsetp.ge.u32 \t%p1, %r2, %r101;\n"
    "\t@%p1 bra \t$L__BB0_30;\n"
    "\n"
    "\tshl.b32 \t%r3, %r1, 5;\n"
    "\tsetp.ge.u32 \t%p2, %r3, %r100;\n"
    "\tmov.f32 \t%f251, 0f00000000;\n"
    "\t@%p2 bra \t$L__BB0_22;\n"
    "\n"
    "\tshl.b32 \t%r106, %r1, 4;\n"
    "\tcvt.u64.u32 \t%rd7, %r106;\n"
    "\tshr.u32 \t%r107, %r100, 1;\n"
    "\tmul.wide.u32 \t%rd8, %r107, %r2;\n"
    "\tadd.s64 \t%rd9, %rd8, %rd7;\n"
    "\tcvta.to.global.u64 \t%rd10, %rd2;\n"
    "\tadd.s64 \t%rd11, %rd10, %rd9;\n"
    "\tld.global.nc.v4.u32 \t{%r901, %r900, %r899, %r898}, [%rd11];\n"
    "\tshl.b32 \t%r112, %r1, 1;\n"
    "\tcvt.u64.u32 \t%rd12, %r112;\n"
    "\tshr.u32 \t%r113, %r100, 4;\n"
    "\tmul.wide.u32 \t%rd13, %r113, %r2;\n"
    "\tadd.s64 \t%rd14, %rd13, %rd12;\n"
    "\tcvta.to.global.u64 \t%rd15, %rd3;\n"
    "\tadd.s64 \t%rd16, %rd15, %rd14;\n"
    "\tld.global.nc.u16 \t%rs34, [%rd16];\n"
    "\tcvta.to.global.u64 \t%rd17, %rd1;\n"
    "\tmul.wide.u32 \t%rd18, %r3, 2;\n"
    "\tadd.s64 \t%rd19, %rd17, %rd18;\n"
    "\tld.global.nc.v4.u32 \t{%r902, %r903, %r904, %r905}, [%rd19];\n"
    "\tld.global.nc.v4.u32 \t{%r906, %r907, %r908, %r909}, [%rd19+16];\n"
    "\tld.global.nc.v4.u32 \t{%r910, %r911, %r912, %r913}, [%rd19+32];\n"
    "\tld.global.nc.v4.u32 \t{%r914, %r915, %r916, %r917}, [%rd19+48];\n"
    "\tor.b32  \t%r130, %r3, 1024;\n"
    "\tsetp.ge.u32 \t%p3, %r130, %r100;\n"
    "\tmov.f32 \t%f30, 0f00000000;\n"
    "\tmov.f32 \t%f248, %f30;\n"
    "\t@%p3 bra \t$L__BB0_13;\n"
    "\n"
    "\tshl.b32 \t%r132, %r102, 5;\n"
    "\tand.b32  \t%r133, %r132, 992;\n"
    "\tor.b32  \t%r877, %r133, 1024;\n"
    "\tmov.f32 \t%f31, 0f00000000;\n"
    "\tmov.f32 \t%f248, %f31;\n"
    "\n"
    "$L__BB0_4:\n"
    "\tmov.u32 \t%r53, %r898;\n"
    "\tmov.u32 \t%r52, %r899;\n"
    "\tmov.u32 \t%r51, %r900;\n"
    "\tmov.u32 \t%r50, %r901;\n"
    "\tmov.u16 \t%rs2, %rs34;\n"
    "\tmov.u32 \t%r49, %r905;\n"
    "\tmov.u32 \t%r48, %r904;\n"
    "\tmov.u32 \t%r47, %r903;\n"
    "\tmov.u32 \t%r46, %r902;\n"
    "\tmov.u32 \t%r45, %r909;\n"
    "\tmov.u32 \t%r44, %r908;\n"
    "\tmov.u32 \t%r43, %r907;\n"
    "\tmov.u32 \t%r42, %r906;\n"
    "\tmov.u32 \t%r41, %r913;\n"
    "\tmov.u32 \t%r40, %r912;\n"
    "\tmov.u32 \t%r39, %r911;\n"
    "\tmov.u32 \t%r38, %r910;\n"
    "\tmov.u32 \t%r37, %r917;\n"
    "\tmov.u32 \t%r36, %r916;\n"
    "\tmov.u32 \t%r35, %r915;\n"
    "\tmov.u32 \t%r34, %r914;\n"
    "\tshr.u32 \t%r198, %r877, 1;\n"
    "\tcvt.u64.u32 \t%rd20, %r198;\n"
    "\tadd.s64 \t%rd22, %rd8, %rd20;\n"
    "\tadd.s64 \t%rd24, %rd10, %rd22;\n"
    "\tld.global.nc.v4.u32 \t{%r901, %r900, %r899, %r898}, [%rd24];\n"
    "\tshr.u32 \t%r209, %r877, 4;\n"
    "\tcvt.u64.u32 \t%rd25, %r209;\n"
    "\tadd.s64 \t%rd27, %rd13, %rd25;\n"
    "\tadd.s64 \t%rd29, %rd15, %rd27;\n"
    "\tld.global.nc.u16 \t%rs34, [%rd29];\n"
    "\tmul.wide.u32 \t%rd31, %r877, 2;\n"
    "\tadd.s64 \t%rd32, %rd17, %rd31;\n"
    "\tld.global.nc.v4.u32 \t{%r902, %r903, %r904, %r905}, [%rd32];\n"
    "\tld.global.nc.v4.u32 \t{%r906, %r907, %r908, %r909}, [%rd32+16];\n"
    "\tld.global.nc.v4.u32 \t{%r910, %r911, %r912, %r913}, [%rd32+32];\n"
    "\tld.global.nc.v4.u32 \t{%r914, %r915, %r916, %r917}, [%rd32+48];\n"
    "\tshr.u32 \t%r227, %r50, 16;\n"
    "\tand.b32  \t%r149, %r227, 30583;\n"
    "\tand.b32  \t%r141, %r50, 30583;\n"
    "\tmov.u32 \t%r191, 1061109504;\n"
    "\tmov.u32 \t%r192, 1077952576;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r134, %r191, %r192, %r141;\n"
    "\t// end inline asm\n"
    "\tmov.u32 \t%r195, -1065353216;\n"
    "\tmov.u32 \t%r196, -1065336832;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r138, %r195, %r196, %r141;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r142, %r191, %r192, %r149;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r146, %r195, %r196, %r149;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r228, %r50, 28;\n"
    "\tand.b32  \t%r229, %r228, -2147483648;\n"
    "\tshl.b32 \t%r230, %r134, 24;\n"
    "\tor.b32  \t%r231, %r230, %r229;\n"
    "\tshl.b32 \t%r232, %r138, 16;\n"
    "\tand.b32  \t%r233, %r232, 16711680;\n"
    "\tor.b32  \t%r234, %r231, %r233;\n"
    "\tmov.b32 \t%f32, %r234;\n"
    "\tshl.b32 \t%r235, %r46, 16;\n"
    "\tmov.b32 \t%f33, %r235;\n"
    "\tfma.rn.f32 \t%f35, %f32, %f33, %f31;\n"
    "\tshl.b32 \t%r236, %r50, 24;\n"
    "\tand.b32  \t%r237, %r236, -2147483648;\n"
    "\tshl.b32 \t%r238, %r134, 16;\n"
    "\tand.b32  \t%r239, %r238, -16777216;\n"
    "\tor.b32  \t%r240, %r239, %r237;\n"
    "\tshl.b32 \t%r241, %r138, 8;\n"
    "\tand.b32  \t%r242, %r241, 16711680;\n"
    "\tor.b32  \t%r243, %r240, %r242;\n"
    "\tmov.b32 \t%f36, %r243;\n"
    "\tand.b32  \t%r244, %r46, -65536;\n"
    "\tmov.b32 \t%f37, %r244;\n"
    "\tfma.rn.f32 \t%f38, %f36, %f37, %f35;\n"
    "\tshl.b32 \t%r245, %r50, 20;\n"
    "\tand.b32  \t%r246, %r245, -2147483648;\n"
    "\tshl.b32 \t%r247, %r134, 8;\n"
    "\tand.b32  \t%r248, %r247, -16777216;\n"
    "\tor.b32  \t%r249, %r248, %r246;\n"
    "\tand.b32  \t%r250, %r138, 16711680;\n"
    "\tor.b32  \t%r251, %r249, %r250;\n"
    "\tmov.b32 \t%f39, %r251;\n"
    "\tshl.b32 \t%r252, %r47, 16;\n"
    "\tmov.b32 \t%f40, %r252;\n"
    "\tfma.rn.f32 \t%f41, %f39, %f40, %f38;\n"
    "\tshl.b32 \t%r253, %r50, 16;\n"
    "\tand.b32  \t%r254, %r253, -2147483648;\n"
    "\tand.b32  \t%r255, %r134, -16777216;\n"
    "\tor.b32  \t%r256, %r255, %r254;\n"
    "\tand.b32  \t%r257, %r138, -16777216;\n"
    "\tshr.u32 \t%r258, %r257, 8;\n"
    "\tor.b32  \t%r259, %r256, %r258;\n"
    "\tmov.b32 \t%f42, %r259;\n"
    "\tand.b32  \t%r260, %r47, -65536;\n"
    "\tmov.b32 \t%f43, %r260;\n"
    "\tfma.rn.f32 \t%f44, %f42, %f43, %f41;\n"
    "\tshl.b32 \t%r261, %r50, 12;\n"
    "\tand.b32  \t%r262, %r261, -2147483648;\n"
    "\tshl.b32 \t%r263, %r142, 24;\n"
    "\tor.b32  \t%r264, %r263, %r262;\n"
    "\tshl.b32 \t%r265, %r146, 16;\n"
    "\tand.b32  \t%r266, %r265, 16711680;\n"
    "\tor.b32  \t%r267, %r264, %r266;\n"
    "\tmov.b32 \t%f45, %r267;\n"
    "\tshl.b32 \t%r268, %r48, 16;\n"
    "\tmov.b32 \t%f46, %r268;\n"
    "\tfma.rn.f32 \t%f47, %f45, %f46, %f44;\n"
    "\tshl.b32 \t%r269, %r50, 8;\n"
    "\tand.b32  \t%r270, %r269, -2147483648;\n"
    "\tshl.b32 \t%r271, %r142, 16;\n"
    "\tand.b32  \t%r272, %r271, -16777216;\n"
    "\tor.b32  \t%r273, %r272, %r270;\n"
    "\tshl.b32 \t%r274, %r146, 8;\n"
    "\tand.b32  \t%r275, %r274, 16711680;\n"
    "\tor.b32  \t%r276, %r273, %r275;\n"
    "\tmov.b32 \t%f48, %r276;\n"
    "\tand.b32  \t%r277, %r48, -65536;\n"
    "\tmov.b32 \t%f49, %r277;\n"
    "\tfma.rn.f32 \t%f50, %f48, %f49, %f47;\n"
    "\tshl.b32 \t%r278, %r50, 4;\n"
    "\tand.b32  \t%r279, %r278, -2147483648;\n"
    "\tshl.b32 \t%r280, %r142, 8;\n"
    "\tand.b32  \t%r281, %r280, -16777216;\n"
    "\tor.b32  \t%r282, %r281, %r279;\n"
    "\tand.b32  \t%r283, %r146, 16711680;\n"
    "\tor.b32  \t%r284, %r282, %r283;\n"
    "\tmov.b32 \t%f51, %r284;\n"
    "\tshl.b32 \t%r285, %r49, 16;\n"
    "\tmov.b32 \t%f52, %r285;\n"
    "\tfma.rn.f32 \t%f53, %f51, %f52, %f50;\n"
    "\tand.b32  \t%r286, %r50, -2147483648;\n"
    "\tand.b32  \t%r287, %r142, -16777216;\n"
    "\tor.b32  \t%r288, %r287, %r286;\n"
    "\tand.b32  \t%r289, %r146, -16777216;\n"
    "\tshr.u32 \t%r290, %r289, 8;\n"
    "\tor.b32  \t%r291, %r288, %r290;\n"
    "\tmov.b32 \t%f54, %r291;\n"
    "\tand.b32  \t%r292, %r49, -65536;\n"
    "\tmov.b32 \t%f55, %r292;\n"
    "\tfma.rn.f32 \t%f56, %f54, %f55, %f53;\n"
    "\tshr.u32 \t%r293, %r51, 16;\n"
    "\tand.b32  \t%r165, %r293, 30583;\n"
    "\tand.b32  \t%r157, %r51, 30583;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r150, %r191, %r192, %r157;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r154, %r195, %r196, %r157;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r158, %r191, %r192, %r165;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r162, %r195, %r196, %r165;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r294, %r51, 28;\n"
    "\tand.b32  \t%r295, %r294, -2147483648;\n"
    "\tshl.b32 \t%r296, %r150, 24;\n"
    "\tor.b32  \t%r297, %r296, %r295;\n"
    "\tshl.b32 \t%r298, %r154, 16;\n"
    "\tand.b32  \t%r299, %r298, 16711680;\n"
    "\tor.b32  \t%r300, %r297, %r299;\n"
    "\tmov.b32 \t%f57, %r300;\n"
    "\tshl.b32 \t%r301, %r42, 16;\n"
    "\tmov.b32 \t%f58, %r301;\n"
    "\tfma.rn.f32 \t%f59, %f57, %f58, %f31;\n"
    "\tshl.b32 \t%r302, %r51, 24;\n"
    "\tand.b32  \t%r303, %r302, -2147483648;\n"
    "\tshl.b32 \t%r304, %r150, 16;\n"
    "\tand.b32  \t%r305, %r304, -16777216;\n"
    "\tor.b32  \t%r306, %r305, %r303;\n"
    "\tshl.b32 \t%r307, %r154, 8;\n"
    "\tand.b32  \t%r308, %r307, 16711680;\n"
    "\tor.b32  \t%r309, %r306, %r308;\n"
    "\tmov.b32 \t%f60, %r309;\n"
    "\tand.b32  \t%r310, %r42, -65536;\n"
    "\tmov.b32 \t%f61, %r310;\n"
    "\tfma.rn.f32 \t%f62, %f60, %f61, %f59;\n"
    "\tshl.b32 \t%r311, %r51, 20;\n"
    "\tand.b32  \t%r312, %r311, -2147483648;\n"
    "\tshl.b32 \t%r313, %r150, 8;\n"
    "\tand.b32  \t%r314, %r313, -16777216;\n"
    "\tor.b32  \t%r315, %r314, %r312;\n"
    "\tand.b32  \t%r316, %r154, 16711680;\n"
    "\tor.b32  \t%r317, %r315, %r316;\n"
    "\tmov.b32 \t%f63, %r317;\n"
    "\tshl.b32 \t%r318, %r43, 16;\n"
    "\tmov.b32 \t%f64, %r318;\n"
    "\tfma.rn.f32 \t%f65, %f63, %f64, %f62;\n"
    "\tshl.b32 \t%r319, %r51, 16;\n"
    "\tand.b32  \t%r320, %r319, -2147483648;\n"
    "\tand.b32  \t%r321, %r150, -16777216;\n"
    "\tor.b32  \t%r322, %r321, %r320;\n"
    "\tand.b32  \t%r323, %r154, -16777216;\n"
    "\tshr.u32 \t%r324, %r323, 8;\n"
    "\tor.b32  \t%r325, %r322, %r324;\n"
    "\tmov.b32 \t%f66, %r325;\n"
    "\tand.b32  \t%r326, %r43, -65536;\n"
    "\tmov.b32 \t%f67, %r326;\n"
    "\tfma.rn.f32 \t%f68, %f66, %f67, %f65;\n"
    "\tshl.b32 \t%r327, %r51, 12;\n"
    "\tand.b32  \t%r328, %r327, -2147483648;\n"
    "\tshl.b32 \t%r329, %r158, 24;\n"
    "\tor.b32  \t%r330, %r329, %r328;\n"
    "\tshl.b32 \t%r331, %r162, 16;\n"
    "\tand.b32  \t%r332, %r331, 16711680;\n"
    "\tor.b32  \t%r333, %r330, %r332;\n"
    "\tmov.b32 \t%f69, %r333;\n"
    "\tshl.b32 \t%r334, %r44, 16;\n"
    "\tmov.b32 \t%f70, %r334;\n"
    "\tfma.rn.f32 \t%f71, %f69, %f70, %f68;\n"
    "\tshl.b32 \t%r335, %r51, 8;\n"
    "\tand.b32  \t%r336, %r335, -2147483648;\n"
    "\tshl.b32 \t%r337, %r158, 16;\n"
    "\tand.b32  \t%r338, %r337, -16777216;\n"
    "\tor.b32  \t%r339, %r338, %r336;\n"
    "\tshl.b32 \t%r340, %r162, 8;\n"
    "\tand.b32  \t%r341, %r340, 16711680;\n"
    "\tor.b32  \t%r342, %r339, %r341;\n"
    "\tmov.b32 \t%f72, %r342;\n"
    "\tand.b32  \t%r343, %r44, -65536;\n"
    "\tmov.b32 \t%f73, %r343;\n"
    "\tfma.rn.f32 \t%f74, %f72, %f73, %f71;\n"
    "\tshl.b32 \t%r344, %r51, 4;\n"
    "\tand.b32  \t%r345, %r344, -2147483648;\n"
    "\tshl.b32 \t%r346, %r158, 8;\n"
    "\tand.b32  \t%r347, %r346, -16777216;\n"
    "\tor.b32  \t%r348, %r347, %r345;\n"
    "\tand.b32  \t%r349, %r162, 16711680;\n"
    "\tor.b32  \t%r350, %r348, %r349;\n"
    "\tmov.b32 \t%f75, %r350;\n"
    "\tshl.b32 \t%r351, %r45, 16;\n"
    "\tmov.b32 \t%f76, %r351;\n"
    "\tfma.rn.f32 \t%f77, %f75, %f76, %f74;\n"
    "\tand.b32  \t%r352, %r51, -2147483648;\n"
    "\tand.b32  \t%r353, %r158, -16777216;\n"
    "\tor.b32  \t%r354, %r353, %r352;\n"
    "\tand.b32  \t%r355, %r162, -16777216;\n"
    "\tshr.u32 \t%r356, %r355, 8;\n"
    "\tor.b32  \t%r357, %r354, %r356;\n"
    "\tmov.b32 \t%f78, %r357;\n"
    "\tand.b32  \t%r358, %r45, -65536;\n"
    "\tmov.b32 \t%f79, %r358;\n"
    "\tfma.rn.f32 \t%f80, %f78, %f79, %f77;\n"
    "\tadd.f32 \t%f2, %f56, %f80;\n"
    "\tshr.u32 \t%r359, %r52, 16;\n"
    "\tand.b32  \t%r181, %r359, 30583;\n"
    "\tand.b32  \t%r173, %r52, 30583;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r166, %r191, %r192, %r173;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r170, %r195, %r196, %r173;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r174, %r191, %r192, %r181;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r178, %r195, %r196, %r181;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r360, %r52, 28;\n"
    "\tand.b32  \t%r361, %r360, -2147483648;\n"
    "\tshl.b32 \t%r362, %r166, 24;\n"
    "\tor.b32  \t%r363, %r362, %r361;\n"
    "\tshl.b32 \t%r364, %r170, 16;\n"
    "\tand.b32  \t%r365, %r364, 16711680;\n"
    "\tor.b32  \t%r366, %r363, %r365;\n"
    "\tmov.b32 \t%f81, %r366;\n"
    "\tshl.b32 \t%r367, %r38, 16;\n"
    "\tmov.b32 \t%f82, %r367;\n"
    "\tfma.rn.f32 \t%f83, %f81, %f82, %f31;\n"
    "\tshl.b32 \t%r368, %r52, 24;\n"
    "\tand.b32  \t%r369, %r368, -2147483648;\n"
    "\tshl.b32 \t%r370, %r166, 16;\n"
    "\tand.b32  \t%r371, %r370, -16777216;\n"
    "\tor.b32  \t%r372, %r371, %r369;\n"
    "\tshl.b32 \t%r373, %r170, 8;\n"
    "\tand.b32  \t%r374, %r373, 16711680;\n"
    "\tor.b32  \t%r375, %r372, %r374;\n"
    "\tmov.b32 \t%f84, %r375;\n"
    "\tand.b32  \t%r376, %r38, -65536;\n"
    "\tmov.b32 \t%f85, %r376;\n"
    "\tfma.rn.f32 \t%f86, %f84, %f85, %f83;\n"
    "\tshl.b32 \t%r377, %r52, 20;\n"
    "\tand.b32  \t%r378, %r377, -2147483648;\n"
    "\tshl.b32 \t%r379, %r166, 8;\n"
    "\tand.b32  \t%r380, %r379, -16777216;\n"
    "\tor.b32  \t%r381, %r380, %r378;\n"
    "\tand.b32  \t%r382, %r170, 16711680;\n"
    "\tor.b32  \t%r383, %r381, %r382;\n"
    "\tmov.b32 \t%f87, %r383;\n"
    "\tshl.b32 \t%r384, %r39, 16;\n"
    "\tmov.b32 \t%f88, %r384;\n"
    "\tfma.rn.f32 \t%f89, %f87, %f88, %f86;\n"
    "\tshl.b32 \t%r385, %r52, 16;\n"
    "\tand.b32  \t%r386, %r385, -2147483648;\n"
    "\tand.b32  \t%r387, %r166, -16777216;\n"
    "\tor.b32  \t%r388, %r387, %r386;\n"
    "\tand.b32  \t%r389, %r170, -16777216;\n"
    "\tshr.u32 \t%r390, %r389, 8;\n"
    "\tor.b32  \t%r391, %r388, %r390;\n"
    "\tmov.b32 \t%f90, %r391;\n"
    "\tand.b32  \t%r392, %r39, -65536;\n"
    "\tmov.b32 \t%f91, %r392;\n"
    "\tfma.rn.f32 \t%f92, %f90, %f91, %f89;\n"
    "\tshl.b32 \t%r393, %r52, 12;\n"
    "\tand.b32  \t%r394, %r393, -2147483648;\n"
    "\tshl.b32 \t%r395, %r174, 24;\n"
    "\tor.b32  \t%r396, %r395, %r394;\n"
    "\tshl.b32 \t%r397, %r178, 16;\n"
    "\tand.b32  \t%r398, %r397, 16711680;\n"
    "\tor.b32  \t%r399, %r396, %r398;\n"
    "\tmov.b32 \t%f93, %r399;\n"
    "\tshl.b32 \t%r400, %r40, 16;\n"
    "\tmov.b32 \t%f94, %r400;\n"
    "\tfma.rn.f32 \t%f95, %f93, %f94, %f92;\n"
    "\tshl.b32 \t%r401, %r52, 8;\n"
    "\tand.b32  \t%r402, %r401, -2147483648;\n"
    "\tshl.b32 \t%r403, %r174, 16;\n"
    "\tand.b32  \t%r404, %r403, -16777216;\n"
    "\tor.b32  \t%r405, %r404, %r402;\n"
    "\tshl.b32 \t%r406, %r178, 8;\n"
    "\tand.b32  \t%r407, %r406, 16711680;\n"
    "\tor.b32  \t%r408, %r405, %r407;\n"
    "\tmov.b32 \t%f96, %r408;\n"
    "\tand.b32  \t%r409, %r40, -65536;\n"
    "\tmov.b32 \t%f97, %r409;\n"
    "\tfma.rn.f32 \t%f98, %f96, %f97, %f95;\n"
    "\tshl.b32 \t%r410, %r52, 4;\n"
    "\tand.b32  \t%r411, %r410, -2147483648;\n"
    "\tshl.b32 \t%r412, %r174, 8;\n"
    "\tand.b32  \t%r413, %r412, -16777216;\n"
    "\tor.b32  \t%r414, %r413, %r411;\n"
    "\tand.b32  \t%r415, %r178, 16711680;\n"
    "\tor.b32  \t%r416, %r414, %r415;\n"
    "\tmov.b32 \t%f99, %r416;\n"
    "\tshl.b32 \t%r417, %r41, 16;\n"
    "\tmov.b32 \t%f100, %r417;\n"
    "\tfma.rn.f32 \t%f101, %f99, %f100, %f98;\n"
    "\tand.b32  \t%r418, %r52, -2147483648;\n"
    "\tand.b32  \t%r419, %r174, -16777216;\n"
    "\tor.b32  \t%r420, %r419, %r418;\n"
    "\tand.b32  \t%r421, %r178, -16777216;\n"
    "\tshr.u32 \t%r422, %r421, 8;\n"
    "\tor.b32  \t%r423, %r420, %r422;\n"
    "\tmov.b32 \t%f102, %r423;\n"
    "\tand.b32  \t%r424, %r41, -65536;\n"
    "\tmov.b32 \t%f103, %r424;\n"
    "\tfma.rn.f32 \t%f104, %f102, %f103, %f101;\n"
    "\tshr.u32 \t%r425, %r53, 16;\n"
    "\tand.b32  \t%r197, %r425, 30583;\n"
    "\tand.b32  \t%r189, %r53, 30583;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r182, %r191, %r192, %r189;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r186, %r195, %r196, %r189;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r190, %r191, %r192, %r197;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r194, %r195, %r196, %r197;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r426, %r53, 28;\n"
    "\tand.b32  \t%r427, %r426, -2147483648;\n"
    "\tshl.b32 \t%r428, %r182, 24;\n"
    "\tor.b32  \t%r429, %r428, %r427;\n"
    "\tshl.b32 \t%r430, %r186, 16;\n"
    "\tand.b32  \t%r431, %r430, 16711680;\n"
    "\tor.b32  \t%r432, %r429, %r431;\n"
    "\tmov.b32 \t%f105, %r432;\n"
    "\tshl.b32 \t%r433, %r34, 16;\n"
    "\tmov.b32 \t%f106, %r433;\n"
    "\tfma.rn.f32 \t%f107, %f105, %f106, %f31;\n"
    "\tshl.b32 \t%r434, %r53, 24;\n"
    "\tand.b32  \t%r435, %r434, -2147483648;\n"
    "\tshl.b32 \t%r436, %r182, 16;\n"
    "\tand.b32  \t%r437, %r436, -16777216;\n"
    "\tor.b32  \t%r438, %r437, %r435;\n"
    "\tshl.b32 \t%r439, %r186, 8;\n"
    "\tand.b32  \t%r440, %r439, 16711680;\n"
    "\tor.b32  \t%r441, %r438, %r440;\n"
    "\tmov.b32 \t%f108, %r441;\n"
    "\tand.b32  \t%r442, %r34, -65536;\n"
    "\tmov.b32 \t%f109, %r442;\n"
    "\tfma.rn.f32 \t%f110, %f108, %f109, %f107;\n"
    "\tshl.b32 \t%r443, %r53, 20;\n"
    "\tand.b32  \t%r444, %r443, -2147483648;\n"
    "\tshl.b32 \t%r445, %r182, 8;\n"
    "\tand.b32  \t%r446, %r445, -16777216;\n"
    "\tor.b32  \t%r447, %r446, %r444;\n"
    "\tand.b32  \t%r448, %r186, 16711680;\n"
    "\tor.b32  \t%r449, %r447, %r448;\n"
    "\tmov.b32 \t%f111, %r449;\n"
    "\tshl.b32 \t%r450, %r35, 16;\n"
    "\tmov.b32 \t%f112, %r450;\n"
    "\tfma.rn.f32 \t%f113, %f111, %f112, %f110;\n"
    "\tshl.b32 \t%r451, %r53, 16;\n"
    "\tand.b32  \t%r452, %r451, -2147483648;\n"
    "\tand.b32  \t%r453, %r182, -16777216;\n"
    "\tor.b32  \t%r454, %r453, %r452;\n"
    "\tand.b32  \t%r455, %r186, -16777216;\n"
    "\tshr.u32 \t%r456, %r455, 8;\n"
    "\tor.b32  \t%r457, %r454, %r456;\n"
    "\tmov.b32 \t%f114, %r457;\n"
    "\tand.b32  \t%r458, %r35, -65536;\n"
    "\tmov.b32 \t%f115, %r458;\n"
    "\tfma.rn.f32 \t%f116, %f114, %f115, %f113;\n"
    "\tshl.b32 \t%r459, %r53, 12;\n"
    "\tand.b32  \t%r460, %r459, -2147483648;\n"
    "\tshl.b32 \t%r461, %r190, 24;\n"
    "\tor.b32  \t%r462, %r461, %r460;\n"
    "\tshl.b32 \t%r463, %r194, 16;\n"
    "\tand.b32  \t%r464, %r463, 16711680;\n"
    "\tor.b32  \t%r465, %r462, %r464;\n"
    "\tmov.b32 \t%f117, %r465;\n"
    "\tshl.b32 \t%r466, %r36, 16;\n"
    "\tmov.b32 \t%f118, %r466;\n"
    "\tfma.rn.f32 \t%f119, %f117, %f118, %f116;\n"
    "\tshl.b32 \t%r467, %r53, 8;\n"
    "\tand.b32  \t%r468, %r467, -2147483648;\n"
    "\tshl.b32 \t%r469, %r190, 16;\n"
    "\tand.b32  \t%r470, %r469, -16777216;\n"
    "\tor.b32  \t%r471, %r470, %r468;\n"
    "\tshl.b32 \t%r472, %r194, 8;\n"
    "\tand.b32  \t%r473, %r472, 16711680;\n"
    "\tor.b32  \t%r474, %r471, %r473;\n"
    "\tmov.b32 \t%f120, %r474;\n"
    "\tand.b32  \t%r475, %r36, -65536;\n"
    "\tmov.b32 \t%f121, %r475;\n"
    "\tfma.rn.f32 \t%f122, %f120, %f121, %f119;\n"
    "\tshl.b32 \t%r476, %r53, 4;\n"
    "\tand.b32  \t%r477, %r476, -2147483648;\n"
    "\tshl.b32 \t%r478, %r190, 8;\n"
    "\tand.b32  \t%r479, %r478, -16777216;\n"
    "\tor.b32  \t%r480, %r479, %r477;\n"
    "\tand.b32  \t%r481, %r194, 16711680;\n"
    "\tor.b32  \t%r482, %r480, %r481;\n"
    "\tmov.b32 \t%f123, %r482;\n"
    "\tshl.b32 \t%r483, %r37, 16;\n"
    "\tmov.b32 \t%f124, %r483;\n"
    "\tfma.rn.f32 \t%f125, %f123, %f124, %f122;\n"
    "\tand.b32  \t%r484, %r53, -2147483648;\n"
    "\tand.b32  \t%r485, %r190, -16777216;\n"
    "\tor.b32  \t%r486, %r485, %r484;\n"
    "\tand.b32  \t%r487, %r194, -16777216;\n"
    "\tshr.u32 \t%r488, %r487, 8;\n"
    "\tor.b32  \t%r489, %r486, %r488;\n"
    "\tmov.b32 \t%f126, %r489;\n"
    "\tand.b32  \t%r490, %r37, -65536;\n"
    "\tmov.b32 \t%f127, %r490;\n"
    "\tfma.rn.f32 \t%f128, %f126, %f127, %f125;\n"
    "\tadd.f32 \t%f3, %f104, %f128;\n"
    "\tshr.u16 \t%rs14, %rs2, 3;\n"
    "\tand.b16  \t%rs15, %rs14, 15;\n"
    "\tsetp.eq.s16 \t%p4, %rs15, 0;\n"
    "\t@%p4 bra \t$L__BB0_7;\n"
    "\n"
    "\tsetp.eq.s16 \t%p5, %rs15, 15;\n"
    "\tand.b16  \t%rs18, %rs2, 7;\n"
    "\tsetp.eq.s16 \t%p6, %rs18, 7;\n"
    "\tand.pred  \t%p7, %p6, %p5;\n"
    "\tmov.f32 \t%f246, 0f43E00000;\n"
    "\t@%p7 bra \t$L__BB0_8;\n"
    "\n"
    "\tadd.s16 \t%rs21, %rs15, 120;\n"
    "\tcvt.u32.u16 \t%r491, %rs21;\n"
    "\tshl.b32 \t%r492, %r491, 23;\n"
    "\tcvt.u32.u16 \t%r493, %rs2;\n"
    "\tshl.b32 \t%r494, %r493, 20;\n"
    "\tand.b32  \t%r495, %r494, 7340032;\n"
    "\tor.b32  \t%r496, %r492, %r495;\n"
    "\tmov.b32 \t%f246, %r496;\n"
    "\tbra.uni \t$L__BB0_8;\n"
    "\n"
    "$L__BB0_7:\n"
    "\tand.b16  \t%rs22, %rs2, 7;\n"
    "\tcvt.rn.f32.u16 \t%f130, %rs22;\n"
    "\tmul.f32 \t%f246, %f130, 0f3B000000;\n"
    "\n"
    "$L__BB0_8:\n"
    "\tfma.rn.f32 \t%f7, %f2, %f246, %f248;\n"
    "\tshr.u16 \t%rs23, %rs2, 8;\n"
    "\tshr.u16 \t%rs24, %rs2, 11;\n"
    "\tand.b16  \t%rs5, %rs24, 15;\n"
    "\tand.b16  \t%rs6, %rs23, 7;\n"
    "\tsetp.eq.s16 \t%p8, %rs5, 0;\n"
    "\t@%p8 bra \t$L__BB0_11;\n"
    "\n"
    "\tsetp.eq.s16 \t%p9, %rs5, 15;\n"
    "\tsetp.eq.s16 \t%p10, %rs6, 7;\n"
    "\tand.pred  \t%p11, %p10, %p9;\n"
    "\tmov.f32 \t%f247, 0f43E00000;\n"
    "\t@%p11 bra \t$L__BB0_12;\n"
    "\n"
    "\tadd.s16 \t%rs25, %rs5, 120;\n"
    "\tcvt.u32.u16 \t%r497, %rs25;\n"
    "\tshl.b32 \t%r498, %r497, 23;\n"
    "\tcvt.u32.u16 \t%r499, %rs6;\n"
    "\tshl.b32 \t%r500, %r499, 20;\n"
    "\tor.b32  \t%r501, %r498, %r500;\n"
    "\tmov.b32 \t%f247, %r501;\n"
    "\tbra.uni \t$L__BB0_12;\n"
    "\n"
    "$L__BB0_11:\n"
    "\tcvt.rn.f32.u16 \t%f132, %rs6;\n"
    "\tmul.f32 \t%f247, %f132, 0f3B000000;\n"
    "\n"
    "$L__BB0_12:\n"
    "\tfma.rn.f32 \t%f248, %f3, %f247, %f7;\n"
    "\tadd.s32 \t%r877, %r877, 1024;\n"
    "\tsetp.lt.u32 \t%p12, %r877, %r100;\n"
    "\t@%p12 bra \t$L__BB0_4;\n"
    "\n"
    "$L__BB0_13:\n"
    "\tshr.u32 \t%r566, %r901, 16;\n"
    "\tand.b32  \t%r517, %r566, 30583;\n"
    "\tand.b32  \t%r509, %r901, 30583;\n"
    "\tmov.u32 \t%r559, 1061109504;\n"
    "\tmov.u32 \t%r560, 1077952576;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r502, %r559, %r560, %r509;\n"
    "\t// end inline asm\n"
    "\tmov.u32 \t%r563, -1065353216;\n"
    "\tmov.u32 \t%r564, -1065336832;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r506, %r563, %r564, %r509;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r510, %r559, %r560, %r517;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r514, %r563, %r564, %r517;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r567, %r901, 28;\n"
    "\tand.b32  \t%r568, %r567, -2147483648;\n"
    "\tshl.b32 \t%r569, %r502, 24;\n"
    "\tor.b32  \t%r570, %r569, %r568;\n"
    "\tshl.b32 \t%r571, %r506, 16;\n"
    "\tand.b32  \t%r572, %r571, 16711680;\n"
    "\tor.b32  \t%r573, %r570, %r572;\n"
    "\tmov.b32 \t%f133, %r573;\n"
    "\tshl.b32 \t%r574, %r902, 16;\n"
    "\tmov.b32 \t%f134, %r574;\n"
    "\tfma.rn.f32 \t%f136, %f133, %f134, %f30;\n"
    "\tshl.b32 \t%r575, %r901, 24;\n"
    "\tand.b32  \t%r576, %r575, -2147483648;\n"
    "\tshl.b32 \t%r577, %r502, 16;\n"
    "\tand.b32  \t%r578, %r577, -16777216;\n"
    "\tor.b32  \t%r579, %r578, %r576;\n"
    "\tshl.b32 \t%r580, %r506, 8;\n"
    "\tand.b32  \t%r581, %r580, 16711680;\n"
    "\tor.b32  \t%r582, %r579, %r581;\n"
    "\tmov.b32 \t%f137, %r582;\n"
    "\tand.b32  \t%r583, %r902, -65536;\n"
    "\tmov.b32 \t%f138, %r583;\n"
    "\tfma.rn.f32 \t%f139, %f137, %f138, %f136;\n"
    "\tshl.b32 \t%r584, %r901, 20;\n"
    "\tand.b32  \t%r585, %r584, -2147483648;\n"
    "\tshl.b32 \t%r586, %r502, 8;\n"
    "\tand.b32  \t%r587, %r586, -16777216;\n"
    "\tor.b32  \t%r588, %r587, %r585;\n"
    "\tand.b32  \t%r589, %r506, 16711680;\n"
    "\tor.b32  \t%r590, %r588, %r589;\n"
    "\tmov.b32 \t%f140, %r590;\n"
    "\tshl.b32 \t%r591, %r903, 16;\n"
    "\tmov.b32 \t%f141, %r591;\n"
    "\tfma.rn.f32 \t%f142, %f140, %f141, %f139;\n"
    "\tshl.b32 \t%r592, %r901, 16;\n"
    "\tand.b32  \t%r593, %r592, -2147483648;\n"
    "\tand.b32  \t%r594, %r502, -16777216;\n"
    "\tor.b32  \t%r595, %r594, %r593;\n"
    "\tand.b32  \t%r596, %r506, -16777216;\n"
    "\tshr.u32 \t%r597, %r596, 8;\n"
    "\tor.b32  \t%r598, %r595, %r597;\n"
    "\tmov.b32 \t%f143, %r598;\n"
    "\tand.b32  \t%r599, %r903, -65536;\n"
    "\tmov.b32 \t%f144, %r599;\n"
    "\tfma.rn.f32 \t%f145, %f143, %f144, %f142;\n"
    "\tshl.b32 \t%r600, %r901, 12;\n"
    "\tand.b32  \t%r601, %r600, -2147483648;\n"
    "\tshl.b32 \t%r602, %r510, 24;\n"
    "\tor.b32  \t%r603, %r602, %r601;\n"
    "\tshl.b32 \t%r604, %r514, 16;\n"
    "\tand.b32  \t%r605, %r604, 16711680;\n"
    "\tor.b32  \t%r606, %r603, %r605;\n"
    "\tmov.b32 \t%f146, %r606;\n"
    "\tshl.b32 \t%r607, %r904, 16;\n"
    "\tmov.b32 \t%f147, %r607;\n"
    "\tfma.rn.f32 \t%f148, %f146, %f147, %f145;\n"
    "\tshl.b32 \t%r608, %r901, 8;\n"
    "\tand.b32  \t%r609, %r608, -2147483648;\n"
    "\tshl.b32 \t%r610, %r510, 16;\n"
    "\tand.b32  \t%r611, %r610, -16777216;\n"
    "\tor.b32  \t%r612, %r611, %r609;\n"
    "\tshl.b32 \t%r613, %r514, 8;\n"
    "\tand.b32  \t%r614, %r613, 16711680;\n"
    "\tor.b32  \t%r615, %r612, %r614;\n"
    "\tmov.b32 \t%f149, %r615;\n"
    "\tand.b32  \t%r616, %r904, -65536;\n"
    "\tmov.b32 \t%f150, %r616;\n"
    "\tfma.rn.f32 \t%f151, %f149, %f150, %f148;\n"
    "\tshl.b32 \t%r617, %r901, 4;\n"
    "\tand.b32  \t%r618, %r617, -2147483648;\n"
    "\tshl.b32 \t%r619, %r510, 8;\n"
    "\tand.b32  \t%r620, %r619, -16777216;\n"
    "\tor.b32  \t%r621, %r620, %r618;\n"
    "\tand.b32  \t%r622, %r514, 16711680;\n"
    "\tor.b32  \t%r623, %r621, %r622;\n"
    "\tmov.b32 \t%f152, %r623;\n"
    "\tshl.b32 \t%r624, %r905, 16;\n"
    "\tmov.b32 \t%f153, %r624;\n"
    "\tfma.rn.f32 \t%f154, %f152, %f153, %f151;\n"
    "\tand.b32  \t%r625, %r901, -2147483648;\n"
    "\tand.b32  \t%r626, %r510, -16777216;\n"
    "\tor.b32  \t%r627, %r626, %r625;\n"
    "\tand.b32  \t%r628, %r514, -16777216;\n"
    "\tshr.u32 \t%r629, %r628, 8;\n"
    "\tor.b32  \t%r630, %r627, %r629;\n"
    "\tmov.b32 \t%f155, %r630;\n"
    "\tand.b32  \t%r631, %r905, -65536;\n"
    "\tmov.b32 \t%f156, %r631;\n"
    "\tfma.rn.f32 \t%f157, %f155, %f156, %f154;\n"
    "\tshr.u32 \t%r632, %r900, 16;\n"
    "\tand.b32  \t%r533, %r632, 30583;\n"
    "\tand.b32  \t%r525, %r900, 30583;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r518, %r559, %r560, %r525;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r522, %r563, %r564, %r525;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r526, %r559, %r560, %r533;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r530, %r563, %r564, %r533;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r633, %r900, 28;\n"
    "\tand.b32  \t%r634, %r633, -2147483648;\n"
    "\tshl.b32 \t%r635, %r518, 24;\n"
    "\tor.b32  \t%r636, %r635, %r634;\n"
    "\tshl.b32 \t%r637, %r522, 16;\n"
    "\tand.b32  \t%r638, %r637, 16711680;\n"
    "\tor.b32  \t%r639, %r636, %r638;\n"
    "\tmov.b32 \t%f158, %r639;\n"
    "\tshl.b32 \t%r640, %r906, 16;\n"
    "\tmov.b32 \t%f159, %r640;\n"
    "\tfma.rn.f32 \t%f160, %f158, %f159, %f30;\n"
    "\tshl.b32 \t%r641, %r900, 24;\n"
    "\tand.b32  \t%r642, %r641, -2147483648;\n"
    "\tshl.b32 \t%r643, %r518, 16;\n"
    "\tand.b32  \t%r644, %r643, -16777216;\n"
    "\tor.b32  \t%r645, %r644, %r642;\n"
    "\tshl.b32 \t%r646, %r522, 8;\n"
    "\tand.b32  \t%r647, %r646, 16711680;\n"
    "\tor.b32  \t%r648, %r645, %r647;\n"
    "\tmov.b32 \t%f161, %r648;\n"
    "\tand.b32  \t%r649, %r906, -65536;\n"
    "\tmov.b32 \t%f162, %r649;\n"
    "\tfma.rn.f32 \t%f163, %f161, %f162, %f160;\n"
    "\tshl.b32 \t%r650, %r900, 20;\n"
    "\tand.b32  \t%r651, %r650, -2147483648;\n"
    "\tshl.b32 \t%r652, %r518, 8;\n"
    "\tand.b32  \t%r653, %r652, -16777216;\n"
    "\tor.b32  \t%r654, %r653, %r651;\n"
    "\tand.b32  \t%r655, %r522, 16711680;\n"
    "\tor.b32  \t%r656, %r654, %r655;\n"
    "\tmov.b32 \t%f164, %r656;\n"
    "\tshl.b32 \t%r657, %r907, 16;\n"
    "\tmov.b32 \t%f165, %r657;\n"
    "\tfma.rn.f32 \t%f166, %f164, %f165, %f163;\n"
    "\tshl.b32 \t%r658, %r900, 16;\n"
    "\tand.b32  \t%r659, %r658, -2147483648;\n"
    "\tand.b32  \t%r660, %r518, -16777216;\n"
    "\tor.b32  \t%r661, %r660, %r659;\n"
    "\tand.b32  \t%r662, %r522, -16777216;\n"
    "\tshr.u32 \t%r663, %r662, 8;\n"
    "\tor.b32  \t%r664, %r661, %r663;\n"
    "\tmov.b32 \t%f167, %r664;\n"
    "\tand.b32  \t%r665, %r907, -65536;\n"
    "\tmov.b32 \t%f168, %r665;\n"
    "\tfma.rn.f32 \t%f169, %f167, %f168, %f166;\n"
    "\tshl.b32 \t%r666, %r900, 12;\n"
    "\tand.b32  \t%r667, %r666, -2147483648;\n"
    "\tshl.b32 \t%r668, %r526, 24;\n"
    "\tor.b32  \t%r669, %r668, %r667;\n"
    "\tshl.b32 \t%r670, %r530, 16;\n"
    "\tand.b32  \t%r671, %r670, 16711680;\n"
    "\tor.b32  \t%r672, %r669, %r671;\n"
    "\tmov.b32 \t%f170, %r672;\n"
    "\tshl.b32 \t%r673, %r908, 16;\n"
    "\tmov.b32 \t%f171, %r673;\n"
    "\tfma.rn.f32 \t%f172, %f170, %f171, %f169;\n"
    "\tshl.b32 \t%r674, %r900, 8;\n"
    "\tand.b32  \t%r675, %r674, -2147483648;\n"
    "\tshl.b32 \t%r676, %r526, 16;\n"
    "\tand.b32  \t%r677, %r676, -16777216;\n"
    "\tor.b32  \t%r678, %r677, %r675;\n"
    "\tshl.b32 \t%r679, %r530, 8;\n"
    "\tand.b32  \t%r680, %r679, 16711680;\n"
    "\tor.b32  \t%r681, %r678, %r680;\n"
    "\tmov.b32 \t%f173, %r681;\n"
    "\tand.b32  \t%r682, %r908, -65536;\n"
    "\tmov.b32 \t%f174, %r682;\n"
    "\tfma.rn.f32 \t%f175, %f173, %f174, %f172;\n"
    "\tshl.b32 \t%r683, %r900, 4;\n"
    "\tand.b32  \t%r684, %r683, -2147483648;\n"
    "\tshl.b32 \t%r685, %r526, 8;\n"
    "\tand.b32  \t%r686, %r685, -16777216;\n"
    "\tor.b32  \t%r687, %r686, %r684;\n"
    "\tand.b32  \t%r688, %r530, 16711680;\n"
    "\tor.b32  \t%r689, %r687, %r688;\n"
    "\tmov.b32 \t%f176, %r689;\n"
    "\tshl.b32 \t%r690, %r909, 16;\n"
    "\tmov.b32 \t%f177, %r690;\n"
    "\tfma.rn.f32 \t%f178, %f176, %f177, %f175;\n"
    "\tand.b32  \t%r691, %r900, -2147483648;\n"
    "\tand.b32  \t%r692, %r526, -16777216;\n"
    "\tor.b32  \t%r693, %r692, %r691;\n"
    "\tand.b32  \t%r694, %r530, -16777216;\n"
    "\tshr.u32 \t%r695, %r694, 8;\n"
    "\tor.b32  \t%r696, %r693, %r695;\n"
    "\tmov.b32 \t%f179, %r696;\n"
    "\tand.b32  \t%r697, %r909, -65536;\n"
    "\tmov.b32 \t%f180, %r697;\n"
    "\tfma.rn.f32 \t%f181, %f179, %f180, %f178;\n"
    "\tadd.f32 \t%f13, %f157, %f181;\n"
    "\tshr.u32 \t%r698, %r899, 16;\n"
    "\tand.b32  \t%r549, %r698, 30583;\n"
    "\tand.b32  \t%r541, %r899, 30583;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r534, %r559, %r560, %r541;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r538, %r563, %r564, %r541;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r542, %r559, %r560, %r549;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r546, %r563, %r564, %r549;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r699, %r899, 28;\n"
    "\tand.b32  \t%r700, %r699, -2147483648;\n"
    "\tshl.b32 \t%r701, %r534, 24;\n"
    "\tor.b32  \t%r702, %r701, %r700;\n"
    "\tshl.b32 \t%r703, %r538, 16;\n"
    "\tand.b32  \t%r704, %r703, 16711680;\n"
    "\tor.b32  \t%r705, %r702, %r704;\n"
    "\tmov.b32 \t%f182, %r705;\n"
    "\tshl.b32 \t%r706, %r910, 16;\n"
    "\tmov.b32 \t%f183, %r706;\n"
    "\tfma.rn.f32 \t%f184, %f182, %f183, %f30;\n"
    "\tshl.b32 \t%r707, %r899, 24;\n"
    "\tand.b32  \t%r708, %r707, -2147483648;\n"
    "\tshl.b32 \t%r709, %r534, 16;\n"
    "\tand.b32  \t%r710, %r709, -16777216;\n"
    "\tor.b32  \t%r711, %r710, %r708;\n"
    "\tshl.b32 \t%r712, %r538, 8;\n"
    "\tand.b32  \t%r713, %r712, 16711680;\n"
    "\tor.b32  \t%r714, %r711, %r713;\n"
    "\tmov.b32 \t%f185, %r714;\n"
    "\tand.b32  \t%r715, %r910, -65536;\n"
    "\tmov.b32 \t%f186, %r715;\n"
    "\tfma.rn.f32 \t%f187, %f185, %f186, %f184;\n"
    "\tshl.b32 \t%r716, %r899, 20;\n"
    "\tand.b32  \t%r717, %r716, -2147483648;\n"
    "\tshl.b32 \t%r718, %r534, 8;\n"
    "\tand.b32  \t%r719, %r718, -16777216;\n"
    "\tor.b32  \t%r720, %r719, %r717;\n"
    "\tand.b32  \t%r721, %r538, 16711680;\n"
    "\tor.b32  \t%r722, %r720, %r721;\n"
    "\tmov.b32 \t%f188, %r722;\n"
    "\tshl.b32 \t%r723, %r911, 16;\n"
    "\tmov.b32 \t%f189, %r723;\n"
    "\tfma.rn.f32 \t%f190, %f188, %f189, %f187;\n"
    "\tshl.b32 \t%r724, %r899, 16;\n"
    "\tand.b32  \t%r725, %r724, -2147483648;\n"
    "\tand.b32  \t%r726, %r534, -16777216;\n"
    "\tor.b32  \t%r727, %r726, %r725;\n"
    "\tand.b32  \t%r728, %r538, -16777216;\n"
    "\tshr.u32 \t%r729, %r728, 8;\n"
    "\tor.b32  \t%r730, %r727, %r729;\n"
    "\tmov.b32 \t%f191, %r730;\n"
    "\tand.b32  \t%r731, %r911, -65536;\n"
    "\tmov.b32 \t%f192, %r731;\n"
    "\tfma.rn.f32 \t%f193, %f191, %f192, %f190;\n"
    "\tshl.b32 \t%r732, %r899, 12;\n"
    "\tand.b32  \t%r733, %r732, -2147483648;\n"
    "\tshl.b32 \t%r734, %r542, 24;\n"
    "\tor.b32  \t%r735, %r734, %r733;\n"
    "\tshl.b32 \t%r736, %r546, 16;\n"
    "\tand.b32  \t%r737, %r736, 16711680;\n"
    "\tor.b32  \t%r738, %r735, %r737;\n"
    "\tmov.b32 \t%f194, %r738;\n"
    "\tshl.b32 \t%r739, %r912, 16;\n"
    "\tmov.b32 \t%f195, %r739;\n"
    "\tfma.rn.f32 \t%f196, %f194, %f195, %f193;\n"
    "\tshl.b32 \t%r740, %r899, 8;\n"
    "\tand.b32  \t%r741, %r740, -2147483648;\n"
    "\tshl.b32 \t%r742, %r542, 16;\n"
    "\tand.b32  \t%r743, %r742, -16777216;\n"
    "\tor.b32  \t%r744, %r743, %r741;\n"
    "\tshl.b32 \t%r745, %r546, 8;\n"
    "\tand.b32  \t%r746, %r745, 16711680;\n"
    "\tor.b32  \t%r747, %r744, %r746;\n"
    "\tmov.b32 \t%f197, %r747;\n"
    "\tand.b32  \t%r748, %r912, -65536;\n"
    "\tmov.b32 \t%f198, %r748;\n"
    "\tfma.rn.f32 \t%f199, %f197, %f198, %f196;\n"
    "\tshl.b32 \t%r749, %r899, 4;\n"
    "\tand.b32  \t%r750, %r749, -2147483648;\n"
    "\tshl.b32 \t%r751, %r542, 8;\n"
    "\tand.b32  \t%r752, %r751, -16777216;\n"
    "\tor.b32  \t%r753, %r752, %r750;\n"
    "\tand.b32  \t%r754, %r546, 16711680;\n"
    "\tor.b32  \t%r755, %r753, %r754;\n"
    "\tmov.b32 \t%f200, %r755;\n"
    "\tshl.b32 \t%r756, %r913, 16;\n"
    "\tmov.b32 \t%f201, %r756;\n"
    "\tfma.rn.f32 \t%f202, %f200, %f201, %f199;\n"
    "\tand.b32  \t%r757, %r899, -2147483648;\n"
    "\tand.b32  \t%r758, %r542, -16777216;\n"
    "\tor.b32  \t%r759, %r758, %r757;\n"
    "\tand.b32  \t%r760, %r546, -16777216;\n"
    "\tshr.u32 \t%r761, %r760, 8;\n"
    "\tor.b32  \t%r762, %r759, %r761;\n"
    "\tmov.b32 \t%f203, %r762;\n"
    "\tand.b32  \t%r763, %r913, -65536;\n"
    "\tmov.b32 \t%f204, %r763;\n"
    "\tfma.rn.f32 \t%f205, %f203, %f204, %f202;\n"
    "\tshr.u32 \t%r764, %r898, 16;\n"
    "\tand.b32  \t%r565, %r764, 30583;\n"
    "\tand.b32  \t%r557, %r898, 30583;\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r550, %r559, %r560, %r557;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r554, %r563, %r564, %r557;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r558, %r559, %r560, %r565;\n"
    "\t// end inline asm\n"
    "\t// begin inline asm\n"
    "\tprmt.b32 %r562, %r563, %r564, %r565;\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r765, %r898, 28;\n"
    "\tand.b32  \t%r766, %r765, -2147483648;\n"
    "\tshl.b32 \t%r767, %r550, 24;\n"
    "\tor.b32  \t%r768, %r767, %r766;\n"
    "\tshl.b32 \t%r769, %r554, 16;\n"
    "\tand.b32  \t%r770, %r769, 16711680;\n"
    "\tor.b32  \t%r771, %r768, %r770;\n"
    "\tmov.b32 \t%f206, %r771;\n"
    "\tshl.b32 \t%r772, %r914, 16;\n"
    "\tmov.b32 \t%f207, %r772;\n"
    "\tfma.rn.f32 \t%f208, %f206, %f207, %f30;\n"
    "\tshl.b32 \t%r773, %r898, 24;\n"
    "\tand.b32  \t%r774, %r773, -2147483648;\n"
    "\tshl.b32 \t%r775, %r550, 16;\n"
    "\tand.b32  \t%r776, %r775, -16777216;\n"
    "\tor.b32  \t%r777, %r776, %r774;\n"
    "\tshl.b32 \t%r778, %r554, 8;\n"
    "\tand.b32  \t%r779, %r778, 16711680;\n"
    "\tor.b32  \t%r780, %r777, %r779;\n"
    "\tmov.b32 \t%f209, %r780;\n"
    "\tand.b32  \t%r781, %r914, -65536;\n"
    "\tmov.b32 \t%f210, %r781;\n"
    "\tfma.rn.f32 \t%f211, %f209, %f210, %f208;\n"
    "\tshl.b32 \t%r782, %r898, 20;\n"
    "\tand.b32  \t%r783, %r782, -2147483648;\n"
    "\tshl.b32 \t%r784, %r550, 8;\n"
    "\tand.b32  \t%r785, %r784, -16777216;\n"
    "\tor.b32  \t%r786, %r785, %r783;\n"
    "\tand.b32  \t%r787, %r554, 16711680;\n"
    "\tor.b32  \t%r788, %r786, %r787;\n"
    "\tmov.b32 \t%f212, %r788;\n"
    "\tshl.b32 \t%r789, %r915, 16;\n"
    "\tmov.b32 \t%f213, %r789;\n"
    "\tfma.rn.f32 \t%f214, %f212, %f213, %f211;\n"
    "\tshl.b32 \t%r790, %r898, 16;\n"
    "\tand.b32  \t%r791, %r790, -2147483648;\n"
    "\tand.b32  \t%r792, %r550, -16777216;\n"
    "\tor.b32  \t%r793, %r792, %r791;\n"
    "\tand.b32  \t%r794, %r554, -16777216;\n"
    "\tshr.u32 \t%r795, %r794, 8;\n"
    "\tor.b32  \t%r796, %r793, %r795;\n"
    "\tmov.b32 \t%f215, %r796;\n"
    "\tand.b32  \t%r797, %r915, -65536;\n"
    "\tmov.b32 \t%f216, %r797;\n"
    "\tfma.rn.f32 \t%f217, %f215, %f216, %f214;\n"
    "\tshl.b32 \t%r798, %r898, 12;\n"
    "\tand.b32  \t%r799, %r798, -2147483648;\n"
    "\tshl.b32 \t%r800, %r558, 24;\n"
    "\tor.b32  \t%r801, %r800, %r799;\n"
    "\tshl.b32 \t%r802, %r562, 16;\n"
    "\tand.b32  \t%r803, %r802, 16711680;\n"
    "\tor.b32  \t%r804, %r801, %r803;\n"
    "\tmov.b32 \t%f218, %r804;\n"
    "\tshl.b32 \t%r805, %r916, 16;\n"
    "\tmov.b32 \t%f219, %r805;\n"
    "\tfma.rn.f32 \t%f220, %f218, %f219, %f217;\n"
    "\tshl.b32 \t%r806, %r898, 8;\n"
    "\tand.b32  \t%r807, %r806, -2147483648;\n"
    "\tshl.b32 \t%r808, %r558, 16;\n"
    "\tand.b32  \t%r809, %r808, -16777216;\n"
    "\tor.b32  \t%r810, %r809, %r807;\n"
    "\tshl.b32 \t%r811, %r562, 8;\n"
    "\tand.b32  \t%r812, %r811, 16711680;\n"
    "\tor.b32  \t%r813, %r810, %r812;\n"
    "\tmov.b32 \t%f221, %r813;\n"
    "\tand.b32  \t%r814, %r916, -65536;\n"
    "\tmov.b32 \t%f222, %r814;\n"
    "\tfma.rn.f32 \t%f223, %f221, %f222, %f220;\n"
    "\tshl.b32 \t%r815, %r898, 4;\n"
    "\tand.b32  \t%r816, %r815, -2147483648;\n"
    "\tshl.b32 \t%r817, %r558, 8;\n"
    "\tand.b32  \t%r818, %r817, -16777216;\n"
    "\tor.b32  \t%r819, %r818, %r816;\n"
    "\tand.b32  \t%r820, %r562, 16711680;\n"
    "\tor.b32  \t%r821, %r819, %r820;\n"
    "\tmov.b32 \t%f224, %r821;\n"
    "\tshl.b32 \t%r822, %r917, 16;\n"
    "\tmov.b32 \t%f225, %r822;\n"
    "\tfma.rn.f32 \t%f226, %f224, %f225, %f223;\n"
    "\tand.b32  \t%r823, %r898, -2147483648;\n"
    "\tand.b32  \t%r824, %r558, -16777216;\n"
    "\tor.b32  \t%r825, %r824, %r823;\n"
    "\tand.b32  \t%r826, %r562, -16777216;\n"
    "\tshr.u32 \t%r827, %r826, 8;\n"
    "\tor.b32  \t%r828, %r825, %r827;\n"
    "\tmov.b32 \t%f227, %r828;\n"
    "\tand.b32  \t%r829, %r917, -65536;\n"
    "\tmov.b32 \t%f228, %r829;\n"
    "\tfma.rn.f32 \t%f229, %f227, %f228, %f226;\n"
    "\tadd.f32 \t%f14, %f205, %f229;\n"
    "\tshr.u16 \t%rs26, %rs34, 3;\n"
    "\tand.b16  \t%rs8, %rs26, 15;\n"
    "\tand.b16  \t%rs9, %rs34, 7;\n"
    "\tsetp.eq.s16 \t%p13, %rs8, 0;\n"
    "\t@%p13 bra \t$L__BB0_16;\n"
    "\n"
    "\tsetp.eq.s16 \t%p14, %rs8, 15;\n"
    "\tsetp.eq.s16 \t%p15, %rs9, 7;\n"
    "\tand.pred  \t%p16, %p15, %p14;\n"
    "\tmov.f32 \t%f249, 0f43E00000;\n"
    "\t@%p16 bra \t$L__BB0_17;\n"
    "\n"
    "\tadd.s16 \t%rs27, %rs8, 120;\n"
    "\tcvt.u32.u16 \t%r830, %rs27;\n"
    "\tshl.b32 \t%r831, %r830, 23;\n"
    "\tcvt.u32.u16 \t%r832, %rs9;\n"
    "\tshl.b32 \t%r833, %r832, 20;\n"
    "\tor.b32  \t%r834, %r831, %r833;\n"
    "\tmov.b32 \t%f249, %r834;\n"
    "\tbra.uni \t$L__BB0_17;\n"
    "\n"
    "$L__BB0_16:\n"
    "\tcvt.rn.f32.u16 \t%f231, %rs9;\n"
    "\tmul.f32 \t%f249, %f231, 0f3B000000;\n"
    "\n"
    "$L__BB0_17:\n"
    "\tfma.rn.f32 \t%f18, %f13, %f249, %f248;\n"
    "\tshr.u16 \t%rs28, %rs34, 8;\n"
    "\tshr.u16 \t%rs29, %rs34, 11;\n"
    "\tand.b16  \t%rs10, %rs29, 15;\n"
    "\tand.b16  \t%rs11, %rs28, 7;\n"
    "\tsetp.eq.s16 \t%p17, %rs10, 0;\n"
    "\t@%p17 bra \t$L__BB0_20;\n"
    "\n"
    "\tsetp.eq.s16 \t%p18, %rs10, 15;\n"
    "\tsetp.eq.s16 \t%p19, %rs11, 7;\n"
    "\tand.pred  \t%p20, %p19, %p18;\n"
    "\tmov.f32 \t%f250, 0f43E00000;\n"
    "\t@%p20 bra \t$L__BB0_21;\n"
    "\n"
    "\tadd.s16 \t%rs30, %rs10, 120;\n"
    "\tcvt.u32.u16 \t%r835, %rs30;\n"
    "\tshl.b32 \t%r836, %r835, 23;\n"
    "\tcvt.u32.u16 \t%r837, %rs11;\n"
    "\tshl.b32 \t%r838, %r837, 20;\n"
    "\tor.b32  \t%r839, %r836, %r838;\n"
    "\tmov.b32 \t%f250, %r839;\n"
    "\tbra.uni \t$L__BB0_21;\n"
    "\n"
    "$L__BB0_20:\n"
    "\tcvt.rn.f32.u16 \t%f233, %rs11;\n"
    "\tmul.f32 \t%f250, %f233, 0f3B000000;\n"
    "\n"
    "$L__BB0_21:\n"
    "\tfma.rn.f32 \t%f251, %f14, %f250, %f18;\n"
    "\n"
    "$L__BB0_22:\n"
    "\tmov.b32 \t%r840, %f251;\n"
    "\tmov.u32 \t%r841, 2;\n"
    "\tmov.u32 \t%r842, 31;\n"
    "\tmov.u32 \t%r843, 16;\n"
    "\tmov.u32 \t%r844, -1;\n"
    "\tshfl.sync.down.b32 \t%r845|%p21, %r840, %r843, %r842, %r844;\n"
    "\tmov.b32 \t%f234, %r845;\n"
    "\tadd.f32 \t%f235, %f251, %f234;\n"
    "\tmov.b32 \t%r846, %f235;\n"
    "\tmov.u32 \t%r847, 8;\n"
    "\tshfl.sync.down.b32 \t%r848|%p22, %r846, %r847, %r842, %r844;\n"
    "\tmov.b32 \t%f236, %r848;\n"
    "\tadd.f32 \t%f237, %f235, %f236;\n"
    "\tmov.b32 \t%r849, %f237;\n"
    "\tmov.u32 \t%r850, 4;\n"
    "\tshfl.sync.down.b32 \t%r851|%p23, %r849, %r850, %r842, %r844;\n"
    "\tmov.b32 \t%f238, %r851;\n"
    "\tadd.f32 \t%f239, %f237, %f238;\n"
    "\tmov.b32 \t%r852, %f239;\n"
    "\tshfl.sync.down.b32 \t%r853|%p24, %r852, %r841, %r842, %r844;\n"
    "\tmov.b32 \t%f240, %r853;\n"
    "\tadd.f32 \t%f241, %f239, %f240;\n"
    "\tmov.b32 \t%r854, %f241;\n"
    "\tmov.u32 \t%r855, 1;\n"
    "\tshfl.sync.down.b32 \t%r856|%p25, %r854, %r855, %r842, %r844;\n"
    "\tmov.b32 \t%f242, %r856;\n"
    "\tadd.f32 \t%f253, %f241, %f242;\n"
    "\tsetp.ne.s32 \t%p26, %r1, 0;\n"
    "\t@%p26 bra \t$L__BB0_30;\n"
    "\n"
    "\tsetp.eq.s64 \t%p27, %rd4, 0;\n"
    "\t@%p27 bra \t$L__BB0_25;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd33, %rd4;\n"
    "\tld.global.nc.f32 \t%f243, [%rd33];\n"
    "\tmul.f32 \t%f253, %f253, %f243;\n"
    "\n"
    "$L__BB0_25:\n"
    "\tsetp.eq.s64 \t%p28, %rd5, 0;\n"
    "\t@%p28 bra \t$L__BB0_27;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd34, %rd5;\n"
    "\tmul.wide.u32 \t%rd35, %r2, 2;\n"
    "\tadd.s64 \t%rd36, %rd34, %rd35;\n"
    "\tld.global.nc.u16 \t%rs31, [%rd36];\n"
    "\tcvt.u32.u16 \t%r864, %rs31;\n"
    "\tshl.b32 \t%r865, %r864, 16;\n"
    "\tmov.b32 \t%f244, %r865;\n"
    "\tadd.f32 \t%f253, %f253, %f244;\n"
    "\n"
    "$L__BB0_27:\n"
    "\tmov.b32 \t%r99, %f253;\n"
    "\tand.b32  \t%r866, %r99, 2147483647;\n"
    "\tsetp.gt.u32 \t%p29, %r866, 2139095040;\n"
    "\tmov.u16 \t%rs35, 32704;\n"
    "\t@%p29 bra \t$L__BB0_29;\n"
    "\n"
    "\tshr.u32 \t%r867, %r99, 16;\n"
    "\tand.b32  \t%r868, %r867, 1;\n"
    "\tadd.s32 \t%r869, %r99, %r868;\n"
    "\tadd.s32 \t%r870, %r869, 32767;\n"
    "\tshr.u32 \t%r871, %r870, 16;\n"
    "\tcvt.u16.u32 \t%rs35, %r871;\n"
    "\n"
    "$L__BB0_29:\n"
    "\tcvta.to.global.u64 \t%rd37, %rd6;\n"
    "\tmul.wide.u32 \t%rd38, %r2, 2;\n"
    "\tadd.s64 \t%rd39, %rd37, %rd38;\n"
    "\tst.global.u16 \t[%rd39], %rs35;\n"
    "\n"
    "$L__BB0_30:\n"
    "\tret;\n"
    "\n"
    "}\n"
    "\t// .globl\talien_fp4_swizzle_e4m3\n"
    ".visible .entry alien_fp4_swizzle_e4m3(\n"
    "\t.param .u64 alien_fp4_swizzle_e4m3_param_0,\n"
    "\t.param .u64 alien_fp4_swizzle_e4m3_param_1,\n"
    "\t.param .u32 alien_fp4_swizzle_e4m3_param_2,\n"
    "\t.param .u32 alien_fp4_swizzle_e4m3_param_3,\n"
    "\t.param .u32 alien_fp4_swizzle_e4m3_param_4,\n"
    "\t.param .u32 alien_fp4_swizzle_e4m3_param_5\n"
    ")\n"
    "{\n"
    "\t.reg .pred \t%p<6>;\n"
    "\t.reg .b16 \t%rs<5>;\n"
    "\t.reg .b32 \t%r<24>;\n"
    "\t.reg .b64 \t%rd<27>;\n"
    "\n"
    "\n"
    "\tld.param.u64 \t%rd8, [alien_fp4_swizzle_e4m3_param_0];\n"
    "\tld.param.u64 \t%rd9, [alien_fp4_swizzle_e4m3_param_1];\n"
    "\tld.param.u32 \t%r3, [alien_fp4_swizzle_e4m3_param_2];\n"
    "\tld.param.u32 \t%r4, [alien_fp4_swizzle_e4m3_param_3];\n"
    "\tld.param.u32 \t%r6, [alien_fp4_swizzle_e4m3_param_4];\n"
    "\tld.param.u32 \t%r5, [alien_fp4_swizzle_e4m3_param_5];\n"
    "\tmov.u32 \t%r7, %ctaid.x;\n"
    "\tmov.u32 \t%r8, %ntid.x;\n"
    "\tmul.wide.u32 \t%rd10, %r7, %r8;\n"
    "\tmov.u32 \t%r9, %tid.x;\n"
    "\tcvt.u64.u32 \t%rd11, %r9;\n"
    "\tadd.s64 \t%rd1, %rd10, %rd11;\n"
    "\tcvt.u64.u32 \t%rd2, %r5;\n"
    "\tmul.wide.u32 \t%rd12, %r5, %r6;\n"
    "\tsetp.ge.u64 \t%p1, %rd1, %rd12;\n"
    "\t@%p1 bra \t$L__BB1_7;\n"
    "\n"
    "\tand.b64  \t%rd13, %rd1, -4294967296;\n"
    "\tsetp.eq.s64 \t%p2, %rd13, 0;\n"
    "\t@%p2 bra \t$L__BB1_3;\n"
    "\n"
    "\tdiv.u64 \t%rd26, %rd1, %rd2;\n"
    "\tbra.uni \t$L__BB1_4;\n"
    "\n"
    "$L__BB1_3:\n"
    "\tcvt.u32.u64 \t%r10, %rd2;\n"
    "\tcvt.u32.u64 \t%r11, %rd1;\n"
    "\tdiv.u32 \t%r12, %r11, %r10;\n"
    "\tcvt.u64.u32 \t%rd26, %r12;\n"
    "\n"
    "$L__BB1_4:\n"
    "\tand.b64  \t%rd6, %rd26, 4294967295;\n"
    "\tmul.lo.s64 \t%rd14, %rd6, %rd2;\n"
    "\tsub.s64 \t%rd7, %rd1, %rd14;\n"
    "\tcvt.u32.u64 \t%r1, %rd7;\n"
    "\tcvt.u32.u64 \t%r2, %rd26;\n"
    "\tsetp.ge.u32 \t%p3, %r2, %r3;\n"
    "\tsetp.ge.u32 \t%p4, %r1, %r4;\n"
    "\tmov.u16 \t%rs4, 0;\n"
    "\tor.pred  \t%p5, %p3, %p4;\n"
    "\t@%p5 bra \t$L__BB1_6;\n"
    "\n"
    "\tcvt.u64.u32 \t%rd15, %r4;\n"
    "\tmul.lo.s64 \t%rd16, %rd6, %rd15;\n"
    "\tand.b64  \t%rd17, %rd7, 4294967295;\n"
    "\tadd.s64 \t%rd18, %rd17, %rd16;\n"
    "\tcvta.to.global.u64 \t%rd19, %rd8;\n"
    "\tadd.s64 \t%rd20, %rd19, %rd18;\n"
    "\tld.global.nc.u8 \t%rs4, [%rd20];\n"
    "\n"
    "$L__BB1_6:\n"
    "\tshr.u32 \t%r13, %r5, 2;\n"
    "\tshr.u32 \t%r14, %r2, 7;\n"
    "\tshr.u32 \t%r15, %r1, 2;\n"
    "\tmad.lo.s32 \t%r16, %r14, %r13, %r15;\n"
    "\tshl.b32 \t%r17, %r2, 4;\n"
    "\tand.b32  \t%r18, %r17, 496;\n"
    "\tand.b32  \t%r19, %r2, 96;\n"
    "\tshr.u32 \t%r20, %r19, 3;\n"
    "\tor.b32  \t%r21, %r18, %r20;\n"
    "\tand.b32  \t%r22, %r1, 3;\n"
    "\tor.b32  \t%r23, %r21, %r22;\n"
    "\tmul.wide.u32 \t%rd21, %r16, 512;\n"
    "\tcvt.u64.u32 \t%rd22, %r23;\n"
    "\tadd.s64 \t%rd23, %rd21, %rd22;\n"
    "\tcvta.to.global.u64 \t%rd24, %rd9;\n"
    "\tadd.s64 \t%rd25, %rd24, %rd23;\n"
    "\tst.global.u8 \t[%rd25], %rs4;\n"
    "\n"
    "$L__BB1_7:\n"
    "\tret;\n"
    "\n"
    "}\n"
    "\t// .globl\talien_fp4_mxfp4_to_nv_sf\n"
    ".visible .entry alien_fp4_mxfp4_to_nv_sf(\n"
    "\t.param .u64 alien_fp4_mxfp4_to_nv_sf_param_0,\n"
    "\t.param .u64 alien_fp4_mxfp4_to_nv_sf_param_1,\n"
    "\t.param .u32 alien_fp4_mxfp4_to_nv_sf_param_2,\n"
    "\t.param .u32 alien_fp4_mxfp4_to_nv_sf_param_3,\n"
    "\t.param .u32 alien_fp4_mxfp4_to_nv_sf_param_4,\n"
    "\t.param .u32 alien_fp4_mxfp4_to_nv_sf_param_5,\n"
    "\t.param .u32 alien_fp4_mxfp4_to_nv_sf_param_6\n"
    ")\n"
    "{\n"
    "\t.reg .pred \t%p<13>;\n"
    "\t.reg .b16 \t%rs<15>;\n"
    "\t.reg .b32 \t%r<31>;\n"
    "\t.reg .b64 \t%rd<28>;\n"
    "\n"
    "\n"
    "\tld.param.u64 \t%rd8, [alien_fp4_mxfp4_to_nv_sf_param_0];\n"
    "\tld.param.u64 \t%rd9, [alien_fp4_mxfp4_to_nv_sf_param_1];\n"
    "\tld.param.u32 \t%r4, [alien_fp4_mxfp4_to_nv_sf_param_2];\n"
    "\tld.param.u32 \t%r5, [alien_fp4_mxfp4_to_nv_sf_param_3];\n"
    "\tld.param.u32 \t%r8, [alien_fp4_mxfp4_to_nv_sf_param_4];\n"
    "\tld.param.u32 \t%r6, [alien_fp4_mxfp4_to_nv_sf_param_5];\n"
    "\tld.param.u32 \t%r7, [alien_fp4_mxfp4_to_nv_sf_param_6];\n"
    "\tmov.u32 \t%r9, %ctaid.x;\n"
    "\tmov.u32 \t%r10, %ntid.x;\n"
    "\tmul.wide.u32 \t%rd10, %r9, %r10;\n"
    "\tmov.u32 \t%r11, %tid.x;\n"
    "\tcvt.u64.u32 \t%rd11, %r11;\n"
    "\tadd.s64 \t%rd1, %rd10, %rd11;\n"
    "\tcvt.u64.u32 \t%rd2, %r6;\n"
    "\tmul.wide.u32 \t%rd12, %r6, %r8;\n"
    "\tsetp.ge.u64 \t%p1, %rd1, %rd12;\n"
    "\t@%p1 bra \t$L__BB2_12;\n"
    "\n"
    "\tand.b64  \t%rd13, %rd1, -4294967296;\n"
    "\tsetp.eq.s64 \t%p2, %rd13, 0;\n"
    "\t@%p2 bra \t$L__BB2_3;\n"
    "\n"
    "\tdiv.u64 \t%rd27, %rd1, %rd2;\n"
    "\tbra.uni \t$L__BB2_4;\n"
    "\n"
    "$L__BB2_3:\n"
    "\tcvt.u32.u64 \t%r12, %rd2;\n"
    "\tcvt.u32.u64 \t%r13, %rd1;\n"
    "\tdiv.u32 \t%r14, %r13, %r12;\n"
    "\tcvt.u64.u32 \t%rd27, %r14;\n"
    "\n"
    "$L__BB2_4:\n"
    "\tand.b64  \t%rd6, %rd27, 4294967295;\n"
    "\tmul.lo.s64 \t%rd14, %rd6, %rd2;\n"
    "\tsub.s64 \t%rd7, %rd1, %rd14;\n"
    "\tcvt.u32.u64 \t%r1, %rd7;\n"
    "\tcvt.u32.u64 \t%r2, %rd27;\n"
    "\tsetp.ge.u32 \t%p3, %r2, %r4;\n"
    "\tsetp.ge.u32 \t%p4, %r1, %r5;\n"
    "\tmov.u16 \t%rs14, 0;\n"
    "\tor.pred  \t%p5, %p3, %p4;\n"
    "\t@%p5 bra \t$L__BB2_11;\n"
    "\n"
    "\tshr.u32 \t%r15, %r5, 1;\n"
    "\tcvt.u64.u32 \t%rd15, %r15;\n"
    "\tmul.lo.s64 \t%rd16, %rd6, %rd15;\n"
    "\tshr.u64 \t%rd17, %rd7, 1;\n"
    "\tand.b64  \t%rd18, %rd17, 2147483647;\n"
    "\tadd.s64 \t%rd19, %rd18, %rd16;\n"
    "\tcvta.to.global.u64 \t%rd20, %rd8;\n"
    "\tadd.s64 \t%rd21, %rd20, %rd19;\n"
    "\tld.global.nc.u8 \t%rs1, [%rd21];\n"
    "\tadd.s16 \t%rs7, %rs1, 1;\n"
    "\tand.b16  \t%rs8, %rs7, 255;\n"
    "\tsetp.gt.u16 \t%p6, %rs8, 1;\n"
    "\t@%p6 bra \t$L__BB2_7;\n"
    "\tbra.uni \t$L__BB2_6;\n"
    "\n"
    "$L__BB2_7:\n"
    "\tmov.u32 \t%r16, -120;\n"
    "\tsub.s32 \t%r17, %r16, %r7;\n"
    "\tcvt.u32.u16 \t%r18, %rs1;\n"
    "\tand.b32  \t%r19, %r18, 255;\n"
    "\tadd.s32 \t%r3, %r17, %r19;\n"
    "\tsetp.gt.s32 \t%p8, %r3, 14;\n"
    "\tmov.u16 \t%rs14, 120;\n"
    "\t@%p8 bra \t$L__BB2_11;\n"
    "\n"
    "\tsetp.gt.s32 \t%p9, %r3, 0;\n"
    "\t@%p9 bra \t$L__BB2_10;\n"
    "\tbra.uni \t$L__BB2_9;\n"
    "\n"
    "$L__BB2_10:\n"
    "\tcvt.u16.u32 \t%rs13, %r3;\n"
    "\tshl.b16 \t%rs14, %rs13, 3;\n"
    "\tbra.uni \t$L__BB2_11;\n"
    "\n"
    "$L__BB2_6:\n"
    "\tsetp.eq.s16 \t%p7, %rs1, 255;\n"
    "\tselp.b16 \t%rs14, 120, 0, %p7;\n"
    "\n"
    "$L__BB2_11:\n"
    "\tshr.u32 \t%r20, %r6, 2;\n"
    "\tshr.u32 \t%r21, %r2, 7;\n"
    "\tshr.u32 \t%r22, %r1, 2;\n"
    "\tmad.lo.s32 \t%r23, %r21, %r20, %r22;\n"
    "\tshl.b32 \t%r24, %r2, 4;\n"
    "\tand.b32  \t%r25, %r24, 496;\n"
    "\tand.b32  \t%r26, %r2, 96;\n"
    "\tshr.u32 \t%r27, %r26, 3;\n"
    "\tor.b32  \t%r28, %r25, %r27;\n"
    "\tand.b32  \t%r29, %r1, 3;\n"
    "\tor.b32  \t%r30, %r28, %r29;\n"
    "\tmul.wide.u32 \t%rd22, %r23, 512;\n"
    "\tcvt.u64.u32 \t%rd23, %r30;\n"
    "\tadd.s64 \t%rd24, %rd22, %rd23;\n"
    "\tcvta.to.global.u64 \t%rd25, %rd9;\n"
    "\tadd.s64 \t%rd26, %rd25, %rd24;\n"
    "\tst.global.u8 \t[%rd26], %rs14;\n"
    "\n"
    "$L__BB2_12:\n"
    "\tret;\n"
    "\n"
    "$L__BB2_9:\n"
    "\tsetp.eq.s32 \t%p10, %r3, 0;\n"
    "\tsetp.eq.s32 \t%p11, %r3, -2;\n"
    "\tselp.u16 \t%rs11, 1, 0, %p11;\n"
    "\tsetp.eq.s32 \t%p12, %r3, -1;\n"
    "\tselp.b16 \t%rs12, 2, %rs11, %p12;\n"
    "\tselp.b16 \t%rs14, 4, %rs12, %p10;\n"
    "\tbra.uni \t$L__BB2_11;\n"
    "\n"
    "}\n"
    "\t// .globl\talien_fp4_quant_nvfp4\n"
    ".visible .entry alien_fp4_quant_nvfp4(\n"
    "\t.param .u64 alien_fp4_quant_nvfp4_param_0,\n"
    "\t.param .u64 alien_fp4_quant_nvfp4_param_1,\n"
    "\t.param .u64 alien_fp4_quant_nvfp4_param_2,\n"
    "\t.param .u64 alien_fp4_quant_nvfp4_param_3,\n"
    "\t.param .u32 alien_fp4_quant_nvfp4_param_4,\n"
    "\t.param .u32 alien_fp4_quant_nvfp4_param_5,\n"
    "\t.param .u32 alien_fp4_quant_nvfp4_param_6,\n"
    "\t.param .u32 alien_fp4_quant_nvfp4_param_7\n"
    ")\n"
    "{\n"
    "\t.reg .pred \t%p<150>;\n"
    "\t.reg .b16 \t%rs<14>;\n"
    "\t.reg .f32 \t%f<101>;\n"
    "\t.reg .b32 \t%r<281>;\n"
    "\t.reg .b64 \t%rd<39>;\n"
    "\n"
    "\n"
    "\tld.param.u64 \t%rd10, [alien_fp4_quant_nvfp4_param_0];\n"
    "\tld.param.u64 \t%rd11, [alien_fp4_quant_nvfp4_param_1];\n"
    "\tld.param.u64 \t%rd12, [alien_fp4_quant_nvfp4_param_2];\n"
    "\tld.param.u64 \t%rd13, [alien_fp4_quant_nvfp4_param_3];\n"
    "\tld.param.u32 \t%r44, [alien_fp4_quant_nvfp4_param_4];\n"
    "\tld.param.u32 \t%r45, [alien_fp4_quant_nvfp4_param_5];\n"
    "\tld.param.u32 \t%r47, [alien_fp4_quant_nvfp4_param_6];\n"
    "\tld.param.u32 \t%r46, [alien_fp4_quant_nvfp4_param_7];\n"
    "\tmov.u32 \t%r48, %ctaid.x;\n"
    "\tmov.u32 \t%r49, %ntid.x;\n"
    "\tmul.wide.u32 \t%rd14, %r48, %r49;\n"
    "\tmov.u32 \t%r50, %tid.x;\n"
    "\tcvt.u64.u32 \t%rd15, %r50;\n"
    "\tadd.s64 \t%rd1, %rd14, %rd15;\n"
    "\tcvt.u64.u32 \t%rd2, %r46;\n"
    "\tmul.wide.u32 \t%rd16, %r46, %r47;\n"
    "\tsetp.ge.u64 \t%p1, %rd1, %rd16;\n"
    "\t@%p1 bra \t$L__BB3_104;\n"
    "\n"
    "\tand.b64  \t%rd17, %rd1, -4294967296;\n"
    "\tsetp.eq.s64 \t%p2, %rd17, 0;\n"
    "\t@%p2 bra \t$L__BB3_3;\n"
    "\n"
    "\tdiv.u64 \t%rd38, %rd1, %rd2;\n"
    "\tbra.uni \t$L__BB3_4;\n"
    "\n"
    "$L__BB3_3:\n"
    "\tcvt.u32.u64 \t%r51, %rd2;\n"
    "\tcvt.u32.u64 \t%r52, %rd1;\n"
    "\tdiv.u32 \t%r53, %r52, %r51;\n"
    "\tcvt.u64.u32 \t%rd38, %r53;\n"
    "\n"
    "$L__BB3_4:\n"
    "\tand.b64  \t%rd6, %rd38, 4294967295;\n"
    "\tmul.lo.s64 \t%rd18, %rd6, %rd2;\n"
    "\tsub.s64 \t%rd7, %rd1, %rd18;\n"
    "\tcvt.u32.u64 \t%r54, %rd7;\n"
    "\tcvt.u32.u64 \t%r55, %rd38;\n"
    "\tsetp.ge.u32 \t%p3, %r55, %r44;\n"
    "\tshr.u32 \t%r56, %r45, 4;\n"
    "\tsetp.le.u32 \t%p4, %r56, %r54;\n"
    "\tor.pred  \t%p5, %p3, %p4;\n"
    "\tshr.u32 \t%r57, %r55, 7;\n"
    "\tshr.u32 \t%r58, %r46, 2;\n"
    "\tshr.u32 \t%r59, %r54, 2;\n"
    "\tmad.lo.s32 \t%r60, %r57, %r58, %r59;\n"
    "\tand.b32  \t%r61, %r55, 96;\n"
    "\tshr.u32 \t%r62, %r61, 3;\n"
    "\tshl.b32 \t%r63, %r55, 4;\n"
    "\tand.b32  \t%r64, %r63, 496;\n"
    "\tand.b32  \t%r65, %r54, 3;\n"
    "\tor.b32  \t%r66, %r64, %r62;\n"
    "\tor.b32  \t%r67, %r66, %r65;\n"
    "\tcvt.u64.u32 \t%rd19, %r67;\n"
    "\tmul.wide.u32 \t%rd20, %r60, 512;\n"
    "\tadd.s64 \t%rd21, %rd20, %rd19;\n"
    "\tcvta.to.global.u64 \t%rd22, %rd12;\n"
    "\tadd.s64 \t%rd8, %rd22, %rd21;\n"
    "\tmov.f32 \t%f98, 0f3F800000;\n"
    "\t@%p5 bra \t$L__BB3_103;\n"
    "\tbra.uni \t$L__BB3_5;\n"
    "\n"
    "$L__BB3_103:\n"
    "\tmov.u16 \t%rs12, 0;\n"
    "\tst.global.u8 \t[%rd8], %rs12;\n"
    "\tbra.uni \t$L__BB3_104;\n"
    "\n"
    "$L__BB3_5:\n"
    "\tcvt.u64.u32 \t%rd23, %r45;\n"
    "\tmul.lo.s64 \t%rd24, %rd6, %rd23;\n"
    "\tand.b64  \t%rd9, %rd7, 4294967295;\n"
    "\tshl.b64 \t%rd25, %rd7, 4;\n"
    "\tand.b64  \t%rd26, %rd25, 68719476720;\n"
    "\tadd.s64 \t%rd27, %rd26, %rd24;\n"
    "\tcvta.to.global.u64 \t%rd28, %rd10;\n"
    "\tshl.b64 \t%rd29, %rd27, 1;\n"
    "\tadd.s64 \t%rd30, %rd28, %rd29;\n"
    "\tld.global.nc.v4.u32 \t{%r68, %r69, %r70, %r71}, [%rd30];\n"
    "\tld.global.nc.v4.u32 \t{%r76, %r77, %r78, %r79}, [%rd30+16];\n"
    "\tshl.b32 \t%r84, %r68, 16;\n"
    "\tmov.b32 \t%f1, %r84;\n"
    "\tand.b32  \t%r85, %r68, -65536;\n"
    "\tmov.b32 \t%f2, %r85;\n"
    "\tshl.b32 \t%r86, %r69, 16;\n"
    "\tmov.b32 \t%f3, %r86;\n"
    "\tand.b32  \t%r87, %r69, -65536;\n"
    "\tmov.b32 \t%f4, %r87;\n"
    "\tshl.b32 \t%r88, %r70, 16;\n"
    "\tmov.b32 \t%f5, %r88;\n"
    "\tand.b32  \t%r89, %r70, -65536;\n"
    "\tmov.b32 \t%f6, %r89;\n"
    "\tshl.b32 \t%r90, %r71, 16;\n"
    "\tmov.b32 \t%f7, %r90;\n"
    "\tand.b32  \t%r91, %r71, -65536;\n"
    "\tmov.b32 \t%f8, %r91;\n"
    "\tshl.b32 \t%r92, %r76, 16;\n"
    "\tmov.b32 \t%f9, %r92;\n"
    "\tand.b32  \t%r93, %r76, -65536;\n"
    "\tmov.b32 \t%f10, %r93;\n"
    "\tshl.b32 \t%r94, %r77, 16;\n"
    "\tmov.b32 \t%f11, %r94;\n"
    "\tand.b32  \t%r95, %r77, -65536;\n"
    "\tmov.b32 \t%f12, %r95;\n"
    "\tshl.b32 \t%r96, %r78, 16;\n"
    "\tmov.b32 \t%f13, %r96;\n"
    "\tand.b32  \t%r97, %r78, -65536;\n"
    "\tmov.b32 \t%f14, %r97;\n"
    "\tshl.b32 \t%r98, %r79, 16;\n"
    "\tmov.b32 \t%f15, %r98;\n"
    "\tand.b32  \t%r99, %r79, -65536;\n"
    "\tmov.b32 \t%f16, %r99;\n"
    "\tsetp.eq.s64 \t%p6, %rd13, 0;\n"
    "\t@%p6 bra \t$L__BB3_8;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd31, %rd13;\n"
    "\tld.global.nc.f32 \t%f17, [%rd31];\n"
    "\tsetp.leu.f32 \t%p7, %f17, 0f00000000;\n"
    "\t@%p7 bra \t$L__BB3_8;\n"
    "\n"
    "\tmov.f32 \t%f98, %f17;\n"
    "\n"
    "$L__BB3_8:\n"
    "\tabs.f32 \t%f60, %f16;\n"
    "\tabs.f32 \t%f61, %f15;\n"
    "\tmax.f32 \t%f62, %f61, %f60;\n"
    "\tabs.f32 \t%f63, %f14;\n"
    "\tabs.f32 \t%f64, %f13;\n"
    "\tmax.f32 \t%f65, %f64, %f63;\n"
    "\tabs.f32 \t%f66, %f12;\n"
    "\tabs.f32 \t%f67, %f11;\n"
    "\tmax.f32 \t%f68, %f67, %f66;\n"
    "\tabs.f32 \t%f69, %f10;\n"
    "\tabs.f32 \t%f70, %f9;\n"
    "\tmax.f32 \t%f71, %f70, %f69;\n"
    "\tabs.f32 \t%f72, %f8;\n"
    "\tabs.f32 \t%f73, %f7;\n"
    "\tmax.f32 \t%f74, %f73, %f72;\n"
    "\tabs.f32 \t%f75, %f6;\n"
    "\tabs.f32 \t%f76, %f5;\n"
    "\tmax.f32 \t%f77, %f76, %f75;\n"
    "\tabs.f32 \t%f78, %f4;\n"
    "\tabs.f32 \t%f79, %f3;\n"
    "\tmax.f32 \t%f80, %f79, %f78;\n"
    "\tabs.f32 \t%f81, %f2;\n"
    "\tabs.f32 \t%f82, %f1;\n"
    "\tmax.f32 \t%f83, %f82, %f81;\n"
    "\tmov.f32 \t%f84, 0f00000000;\n"
    "\tmax.f32 \t%f85, %f84, %f83;\n"
    "\tmax.f32 \t%f86, %f85, %f80;\n"
    "\tmax.f32 \t%f87, %f86, %f77;\n"
    "\tmax.f32 \t%f88, %f87, %f74;\n"
    "\tmax.f32 \t%f89, %f88, %f71;\n"
    "\tmax.f32 \t%f90, %f89, %f68;\n"
    "\tmax.f32 \t%f91, %f90, %f65;\n"
    "\tmax.f32 \t%f92, %f91, %f62;\n"
    "\tdiv.rn.f32 \t%f93, %f92, %f98;\n"
    "\tmul.f32 \t%f19, %f93, 0f3E2AAAAB;\n"
    "\tsetp.leu.f32 \t%p8, %f19, 0f00000000;\n"
    "\tmov.u16 \t%rs13, 0;\n"
    "\t@%p8 bra \t$L__BB3_16;\n"
    "\n"
    "\tsetp.ge.f32 \t%p9, %f19, 0f43E00000;\n"
    "\tmov.u16 \t%rs13, 126;\n"
    "\t@%p9 bra \t$L__BB3_16;\n"
    "\n"
    "\tmov.b32 \t%r100, %f19;\n"
    "\tshr.u32 \t%r101, %r100, 23;\n"
    "\tand.b32  \t%r1, %r101, 255;\n"
    "\tand.b32  \t%r2, %r100, 8388607;\n"
    "\tsetp.lt.u32 \t%p10, %r1, 118;\n"
    "\t@%p10 bra \t$L__BB3_15;\n"
    "\tbra.uni \t$L__BB3_11;\n"
    "\n"
    "$L__BB3_15:\n"
    "\tsetp.ge.f32 \t%p16, %f19, 0f3A800000;\n"
    "\tselp.u16 \t%rs13, 1, 0, %p16;\n"
    "\tbra.uni \t$L__BB3_16;\n"
    "\n"
    "$L__BB3_11:\n"
    "\tsetp.lt.u32 \t%p11, %r1, 121;\n"
    "\t@%p11 bra \t$L__BB3_14;\n"
    "\tbra.uni \t$L__BB3_12;\n"
    "\n"
    "$L__BB3_14:\n"
    "\tmov.u32 \t%r107, 140;\n"
    "\tsub.s32 \t%r108, %r107, %r1;\n"
    "\tmov.u32 \t%r109, 1;\n"
    "\tshl.b32 \t%r110, %r109, %r108;\n"
    "\tor.b32  \t%r111, %r2, 8388608;\n"
    "\tadd.s32 \t%r112, %r110, %r111;\n"
    "\tmov.u32 \t%r113, 141;\n"
    "\tsub.s32 \t%r114, %r113, %r1;\n"
    "\tshr.u32 \t%r115, %r112, %r114;\n"
    "\tmin.u32 \t%r116, %r115, 8;\n"
    "\tcvt.u16.u32 \t%rs13, %r116;\n"
    "\tbra.uni \t$L__BB3_16;\n"
    "\n"
    "$L__BB3_12:\n"
    "\tadd.s32 \t%r102, %r2, 524288;\n"
    "\tshr.u32 \t%r103, %r102, 20;\n"
    "\tsetp.eq.s32 \t%p12, %r103, 8;\n"
    "\tselp.b32 \t%r104, -119, -120, %p12;\n"
    "\tadd.s32 \t%r3, %r104, %r1;\n"
    "\tselp.b32 \t%r4, 0, %r103, %p12;\n"
    "\tsetp.gt.s32 \t%p13, %r3, 14;\n"
    "\tsetp.gt.u32 \t%p14, %r4, 6;\n"
    "\tand.pred  \t%p15, %p14, %p13;\n"
    "\t@%p15 bra \t$L__BB3_16;\n"
    "\n"
    "\tand.b32  \t%r105, %r4, 7;\n"
    "\tbfi.b32 \t%r106, %r3, %r105, 3, 13;\n"
    "\tcvt.u16.u32 \t%rs13, %r106;\n"
    "\n"
    "$L__BB3_16:\n"
    "\tshr.u16 \t%rs10, %rs13, 3;\n"
    "\tand.b16  \t%rs5, %rs10, 15;\n"
    "\tand.b16  \t%rs6, %rs13, 7;\n"
    "\tsetp.eq.s16 \t%p17, %rs5, 0;\n"
    "\t@%p17 bra \t$L__BB3_19;\n"
    "\n"
    "\tsetp.eq.s16 \t%p18, %rs5, 15;\n"
    "\tsetp.eq.s16 \t%p19, %rs6, 7;\n"
    "\tand.pred  \t%p20, %p19, %p18;\n"
    "\tmov.f32 \t%f99, 0f43E00000;\n"
    "\t@%p20 bra \t$L__BB3_20;\n"
    "\n"
    "\tadd.s16 \t%rs11, %rs5, 120;\n"
    "\tcvt.u32.u16 \t%r117, %rs11;\n"
    "\tshl.b32 \t%r118, %r117, 23;\n"
    "\tcvt.u32.u16 \t%r119, %rs6;\n"
    "\tshl.b32 \t%r120, %r119, 20;\n"
    "\tor.b32  \t%r121, %r118, %r120;\n"
    "\tmov.b32 \t%f99, %r121;\n"
    "\tbra.uni \t$L__BB3_20;\n"
    "\n"
    "$L__BB3_19:\n"
    "\tcvt.rn.f32.u16 \t%f95, %rs6;\n"
    "\tmul.f32 \t%f99, %f95, 0f3B000000;\n"
    "\n"
    "$L__BB3_20:\n"
    "\tmul.f32 \t%f23, %f98, %f99;\n"
    "\tsetp.leu.f32 \t%p21, %f23, 0f00000000;\n"
    "\tmov.f32 \t%f100, 0f00000000;\n"
    "\t@%p21 bra \t$L__BB3_22;\n"
    "\n"
    "\trcp.rn.f32 \t%f100, %f23;\n"
    "\n"
    "$L__BB3_22:\n"
    "\tmul.f32 \t%f26, %f100, %f1;\n"
    "\tabs.f32 \t%f27, %f26;\n"
    "\tsetp.lt.f32 \t%p22, %f27, 0f3E800000;\n"
    "\tmov.u32 \t%r266, 0;\n"
    "\tmov.u32 \t%r265, %r266;\n"
    "\t@%p22 bra \t$L__BB3_27;\n"
    "\n"
    "\tsetp.lt.f32 \t%p23, %f27, 0f3F400000;\n"
    "\tmov.u32 \t%r265, 1;\n"
    "\t@%p23 bra \t$L__BB3_27;\n"
    "\n"
    "\tsetp.lt.f32 \t%p24, %f27, 0f3FA00000;\n"
    "\tmov.u32 \t%r265, 2;\n"
    "\t@%p24 bra \t$L__BB3_27;\n"
    "\n"
    "\tsetp.lt.f32 \t%p25, %f27, 0f3FE00000;\n"
    "\tmov.u32 \t%r265, 3;\n"
    "\t@%p25 bra \t$L__BB3_27;\n"
    "\n"
    "\tsetp.lt.f32 \t%p26, %f27, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p27, %f27, 0f40A00000;\n"
    "\tselp.b32 \t%r126, 6, 7, %p27;\n"
    "\tsetp.lt.f32 \t%p28, %f27, 0f40600000;\n"
    "\tselp.b32 \t%r127, 5, %r126, %p28;\n"
    "\tselp.b32 \t%r265, 4, %r127, %p26;\n"
    "\n"
    "$L__BB3_27:\n"
    "\tmul.f32 \t%f28, %f100, %f2;\n"
    "\tabs.f32 \t%f29, %f28;\n"
    "\tsetp.lt.f32 \t%p29, %f29, 0f3E800000;\n"
    "\t@%p29 bra \t$L__BB3_32;\n"
    "\n"
    "\tsetp.lt.f32 \t%p30, %f29, 0f3F400000;\n"
    "\tmov.u32 \t%r266, 16;\n"
    "\t@%p30 bra \t$L__BB3_32;\n"
    "\n"
    "\tsetp.lt.f32 \t%p31, %f29, 0f3FA00000;\n"
    "\tmov.u32 \t%r266, 32;\n"
    "\t@%p31 bra \t$L__BB3_32;\n"
    "\n"
    "\tsetp.lt.f32 \t%p32, %f29, 0f3FE00000;\n"
    "\tmov.u32 \t%r266, 48;\n"
    "\t@%p32 bra \t$L__BB3_32;\n"
    "\n"
    "\tsetp.lt.f32 \t%p33, %f29, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p34, %f29, 0f40A00000;\n"
    "\tselp.b32 \t%r132, 96, 112, %p34;\n"
    "\tsetp.lt.f32 \t%p35, %f29, 0f40600000;\n"
    "\tselp.b32 \t%r133, 80, %r132, %p35;\n"
    "\tselp.b32 \t%r266, 64, %r133, %p33;\n"
    "\n"
    "$L__BB3_32:\n"
    "\tsetp.lt.f32 \t%p36, %f28, 0f00000000;\n"
    "\tselp.b32 \t%r135, 128, 0, %p36;\n"
    "\tmov.u32 \t%r268, 0;\n"
    "\tsetp.lt.f32 \t%p37, %f26, 0f00000000;\n"
    "\tselp.b32 \t%r136, 8, 0, %p37;\n"
    "\tor.b32  \t%r137, %r265, %r136;\n"
    "\tor.b32  \t%r138, %r137, %r135;\n"
    "\tand.b32  \t%r139, %r266, 112;\n"
    "\tor.b32  \t%r9, %r138, %r139;\n"
    "\tmul.f32 \t%f30, %f100, %f3;\n"
    "\tabs.f32 \t%f31, %f30;\n"
    "\tsetp.lt.f32 \t%p38, %f31, 0f3E800000;\n"
    "\tmov.u32 \t%r267, %r268;\n"
    "\t@%p38 bra \t$L__BB3_37;\n"
    "\n"
    "\tsetp.lt.f32 \t%p39, %f31, 0f3F400000;\n"
    "\tmov.u32 \t%r267, 256;\n"
    "\t@%p39 bra \t$L__BB3_37;\n"
    "\n"
    "\tsetp.lt.f32 \t%p40, %f31, 0f3FA00000;\n"
    "\tmov.u32 \t%r267, 512;\n"
    "\t@%p40 bra \t$L__BB3_37;\n"
    "\n"
    "\tsetp.lt.f32 \t%p41, %f31, 0f3FE00000;\n"
    "\tmov.u32 \t%r267, 768;\n"
    "\t@%p41 bra \t$L__BB3_37;\n"
    "\n"
    "\tsetp.lt.f32 \t%p42, %f31, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p43, %f31, 0f40A00000;\n"
    "\tselp.b32 \t%r143, 1536, 1792, %p43;\n"
    "\tsetp.lt.f32 \t%p44, %f31, 0f40600000;\n"
    "\tselp.b32 \t%r144, 1280, %r143, %p44;\n"
    "\tselp.b32 \t%r267, 1024, %r144, %p42;\n"
    "\n"
    "$L__BB3_37:\n"
    "\tmul.f32 \t%f32, %f100, %f4;\n"
    "\tabs.f32 \t%f33, %f32;\n"
    "\tsetp.lt.f32 \t%p45, %f33, 0f3E800000;\n"
    "\t@%p45 bra \t$L__BB3_42;\n"
    "\n"
    "\tsetp.lt.f32 \t%p46, %f33, 0f3F400000;\n"
    "\tmov.u32 \t%r268, 4096;\n"
    "\t@%p46 bra \t$L__BB3_42;\n"
    "\n"
    "\tsetp.lt.f32 \t%p47, %f33, 0f3FA00000;\n"
    "\tmov.u32 \t%r268, 8192;\n"
    "\t@%p47 bra \t$L__BB3_42;\n"
    "\n"
    "\tsetp.lt.f32 \t%p48, %f33, 0f3FE00000;\n"
    "\tmov.u32 \t%r268, 12288;\n"
    "\t@%p48 bra \t$L__BB3_42;\n"
    "\n"
    "\tsetp.lt.f32 \t%p49, %f33, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p50, %f33, 0f40A00000;\n"
    "\tselp.b32 \t%r149, 24576, 28672, %p50;\n"
    "\tsetp.lt.f32 \t%p51, %f33, 0f40600000;\n"
    "\tselp.b32 \t%r150, 20480, %r149, %p51;\n"
    "\tselp.b32 \t%r268, 16384, %r150, %p49;\n"
    "\n"
    "$L__BB3_42:\n"
    "\tsetp.lt.f32 \t%p52, %f32, 0f00000000;\n"
    "\tselp.b32 \t%r152, 32768, 0, %p52;\n"
    "\tmov.u32 \t%r270, 0;\n"
    "\tand.b32  \t%r153, %r267, 1792;\n"
    "\tsetp.lt.f32 \t%p53, %f30, 0f00000000;\n"
    "\tselp.b32 \t%r154, 2048, 0, %p53;\n"
    "\tor.b32  \t%r155, %r153, %r154;\n"
    "\tor.b32  \t%r156, %r155, %r152;\n"
    "\tand.b32  \t%r157, %r268, 28672;\n"
    "\tor.b32  \t%r158, %r156, %r157;\n"
    "\tor.b32  \t%r14, %r158, %r9;\n"
    "\tmul.f32 \t%f34, %f100, %f5;\n"
    "\tabs.f32 \t%f35, %f34;\n"
    "\tsetp.lt.f32 \t%p54, %f35, 0f3E800000;\n"
    "\tmov.u32 \t%r269, %r270;\n"
    "\t@%p54 bra \t$L__BB3_47;\n"
    "\n"
    "\tsetp.lt.f32 \t%p55, %f35, 0f3F400000;\n"
    "\tmov.u32 \t%r269, 65536;\n"
    "\t@%p55 bra \t$L__BB3_47;\n"
    "\n"
    "\tsetp.lt.f32 \t%p56, %f35, 0f3FA00000;\n"
    "\tmov.u32 \t%r269, 131072;\n"
    "\t@%p56 bra \t$L__BB3_47;\n"
    "\n"
    "\tsetp.lt.f32 \t%p57, %f35, 0f3FE00000;\n"
    "\tmov.u32 \t%r269, 196608;\n"
    "\t@%p57 bra \t$L__BB3_47;\n"
    "\n"
    "\tsetp.lt.f32 \t%p58, %f35, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p59, %f35, 0f40A00000;\n"
    "\tselp.b32 \t%r162, 393216, 458752, %p59;\n"
    "\tsetp.lt.f32 \t%p60, %f35, 0f40600000;\n"
    "\tselp.b32 \t%r163, 327680, %r162, %p60;\n"
    "\tselp.b32 \t%r269, 262144, %r163, %p58;\n"
    "\n"
    "$L__BB3_47:\n"
    "\tmul.f32 \t%f36, %f100, %f6;\n"
    "\tabs.f32 \t%f37, %f36;\n"
    "\tsetp.lt.f32 \t%p61, %f37, 0f3E800000;\n"
    "\t@%p61 bra \t$L__BB3_52;\n"
    "\n"
    "\tsetp.lt.f32 \t%p62, %f37, 0f3F400000;\n"
    "\tmov.u32 \t%r270, 1048576;\n"
    "\t@%p62 bra \t$L__BB3_52;\n"
    "\n"
    "\tsetp.lt.f32 \t%p63, %f37, 0f3FA00000;\n"
    "\tmov.u32 \t%r270, 2097152;\n"
    "\t@%p63 bra \t$L__BB3_52;\n"
    "\n"
    "\tsetp.lt.f32 \t%p64, %f37, 0f3FE00000;\n"
    "\tmov.u32 \t%r270, 3145728;\n"
    "\t@%p64 bra \t$L__BB3_52;\n"
    "\n"
    "\tsetp.lt.f32 \t%p65, %f37, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p66, %f37, 0f40A00000;\n"
    "\tselp.b32 \t%r168, 6291456, 7340032, %p66;\n"
    "\tsetp.lt.f32 \t%p67, %f37, 0f40600000;\n"
    "\tselp.b32 \t%r169, 5242880, %r168, %p67;\n"
    "\tselp.b32 \t%r270, 4194304, %r169, %p65;\n"
    "\n"
    "$L__BB3_52:\n"
    "\tsetp.lt.f32 \t%p68, %f36, 0f00000000;\n"
    "\tselp.b32 \t%r171, 8388608, 0, %p68;\n"
    "\tmov.u32 \t%r272, 0;\n"
    "\tand.b32  \t%r172, %r269, 458752;\n"
    "\tsetp.lt.f32 \t%p69, %f34, 0f00000000;\n"
    "\tselp.b32 \t%r173, 524288, 0, %p69;\n"
    "\tor.b32  \t%r174, %r172, %r173;\n"
    "\tor.b32  \t%r175, %r174, %r171;\n"
    "\tand.b32  \t%r176, %r270, 7340032;\n"
    "\tor.b32  \t%r177, %r175, %r176;\n"
    "\tor.b32  \t%r19, %r177, %r14;\n"
    "\tmul.f32 \t%f38, %f100, %f7;\n"
    "\tabs.f32 \t%f39, %f38;\n"
    "\tsetp.lt.f32 \t%p70, %f39, 0f3E800000;\n"
    "\tmov.u32 \t%r271, %r272;\n"
    "\t@%p70 bra \t$L__BB3_57;\n"
    "\n"
    "\tsetp.lt.f32 \t%p71, %f39, 0f3F400000;\n"
    "\tmov.u32 \t%r271, 16777216;\n"
    "\t@%p71 bra \t$L__BB3_57;\n"
    "\n"
    "\tsetp.lt.f32 \t%p72, %f39, 0f3FA00000;\n"
    "\tmov.u32 \t%r271, 33554432;\n"
    "\t@%p72 bra \t$L__BB3_57;\n"
    "\n"
    "\tsetp.lt.f32 \t%p73, %f39, 0f3FE00000;\n"
    "\tmov.u32 \t%r271, 50331648;\n"
    "\t@%p73 bra \t$L__BB3_57;\n"
    "\n"
    "\tsetp.lt.f32 \t%p74, %f39, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p75, %f39, 0f40A00000;\n"
    "\tselp.b32 \t%r181, 100663296, 117440512, %p75;\n"
    "\tsetp.lt.f32 \t%p76, %f39, 0f40600000;\n"
    "\tselp.b32 \t%r182, 83886080, %r181, %p76;\n"
    "\tselp.b32 \t%r271, 67108864, %r182, %p74;\n"
    "\n"
    "$L__BB3_57:\n"
    "\tmul.f32 \t%f40, %f100, %f8;\n"
    "\tabs.f32 \t%f41, %f40;\n"
    "\tsetp.lt.f32 \t%p77, %f41, 0f3E800000;\n"
    "\t@%p77 bra \t$L__BB3_62;\n"
    "\n"
    "\tsetp.lt.f32 \t%p78, %f41, 0f3F400000;\n"
    "\tmov.u32 \t%r272, 268435456;\n"
    "\t@%p78 bra \t$L__BB3_62;\n"
    "\n"
    "\tsetp.lt.f32 \t%p79, %f41, 0f3FA00000;\n"
    "\tmov.u32 \t%r272, 536870912;\n"
    "\t@%p79 bra \t$L__BB3_62;\n"
    "\n"
    "\tsetp.lt.f32 \t%p80, %f41, 0f3FE00000;\n"
    "\tmov.u32 \t%r272, 805306368;\n"
    "\t@%p80 bra \t$L__BB3_62;\n"
    "\n"
    "\tsetp.lt.f32 \t%p81, %f41, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p82, %f41, 0f40A00000;\n"
    "\tselp.b32 \t%r187, 1610612736, 1879048192, %p82;\n"
    "\tsetp.lt.f32 \t%p83, %f41, 0f40600000;\n"
    "\tselp.b32 \t%r188, 1342177280, %r187, %p83;\n"
    "\tselp.b32 \t%r272, 1073741824, %r188, %p81;\n"
    "\n"
    "$L__BB3_62:\n"
    "\tsetp.lt.f32 \t%p84, %f40, 0f00000000;\n"
    "\tselp.b32 \t%r190, -2147483648, 0, %p84;\n"
    "\tmov.u32 \t%r274, 0;\n"
    "\tsetp.lt.f32 \t%p85, %f38, 0f00000000;\n"
    "\tselp.b32 \t%r191, 134217728, 0, %p85;\n"
    "\tor.b32  \t%r192, %r271, %r191;\n"
    "\tor.b32  \t%r193, %r192, %r190;\n"
    "\tand.b32  \t%r194, %r272, 1879048192;\n"
    "\tor.b32  \t%r195, %r193, %r194;\n"
    "\tor.b32  \t%r24, %r195, %r19;\n"
    "\tmul.f32 \t%f42, %f100, %f9;\n"
    "\tabs.f32 \t%f43, %f42;\n"
    "\tsetp.lt.f32 \t%p86, %f43, 0f3E800000;\n"
    "\tmov.u32 \t%r273, %r274;\n"
    "\t@%p86 bra \t$L__BB3_67;\n"
    "\n"
    "\tsetp.lt.f32 \t%p87, %f43, 0f3F400000;\n"
    "\tmov.u32 \t%r273, 1;\n"
    "\t@%p87 bra \t$L__BB3_67;\n"
    "\n"
    "\tsetp.lt.f32 \t%p88, %f43, 0f3FA00000;\n"
    "\tmov.u32 \t%r273, 2;\n"
    "\t@%p88 bra \t$L__BB3_67;\n"
    "\n"
    "\tsetp.lt.f32 \t%p89, %f43, 0f3FE00000;\n"
    "\tmov.u32 \t%r273, 3;\n"
    "\t@%p89 bra \t$L__BB3_67;\n"
    "\n"
    "\tsetp.lt.f32 \t%p90, %f43, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p91, %f43, 0f40A00000;\n"
    "\tselp.b32 \t%r199, 6, 7, %p91;\n"
    "\tsetp.lt.f32 \t%p92, %f43, 0f40600000;\n"
    "\tselp.b32 \t%r200, 5, %r199, %p92;\n"
    "\tselp.b32 \t%r273, 4, %r200, %p90;\n"
    "\n"
    "$L__BB3_67:\n"
    "\tmul.f32 \t%f44, %f100, %f10;\n"
    "\tabs.f32 \t%f45, %f44;\n"
    "\tsetp.lt.f32 \t%p93, %f45, 0f3E800000;\n"
    "\t@%p93 bra \t$L__BB3_72;\n"
    "\n"
    "\tsetp.lt.f32 \t%p94, %f45, 0f3F400000;\n"
    "\tmov.u32 \t%r274, 16;\n"
    "\t@%p94 bra \t$L__BB3_72;\n"
    "\n"
    "\tsetp.lt.f32 \t%p95, %f45, 0f3FA00000;\n"
    "\tmov.u32 \t%r274, 32;\n"
    "\t@%p95 bra \t$L__BB3_72;\n"
    "\n"
    "\tsetp.lt.f32 \t%p96, %f45, 0f3FE00000;\n"
    "\tmov.u32 \t%r274, 48;\n"
    "\t@%p96 bra \t$L__BB3_72;\n"
    "\n"
    "\tsetp.lt.f32 \t%p97, %f45, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p98, %f45, 0f40A00000;\n"
    "\tselp.b32 \t%r205, 96, 112, %p98;\n"
    "\tsetp.lt.f32 \t%p99, %f45, 0f40600000;\n"
    "\tselp.b32 \t%r206, 80, %r205, %p99;\n"
    "\tselp.b32 \t%r274, 64, %r206, %p97;\n"
    "\n"
    "$L__BB3_72:\n"
    "\tsetp.lt.f32 \t%p100, %f44, 0f00000000;\n"
    "\tselp.b32 \t%r208, 128, 0, %p100;\n"
    "\tmov.u32 \t%r276, 0;\n"
    "\tsetp.lt.f32 \t%p101, %f42, 0f00000000;\n"
    "\tselp.b32 \t%r209, 8, 0, %p101;\n"
    "\tor.b32  \t%r210, %r273, %r209;\n"
    "\tor.b32  \t%r211, %r210, %r208;\n"
    "\tand.b32  \t%r212, %r274, 112;\n"
    "\tor.b32  \t%r29, %r211, %r212;\n"
    "\tmul.f32 \t%f46, %f100, %f11;\n"
    "\tabs.f32 \t%f47, %f46;\n"
    "\tsetp.lt.f32 \t%p102, %f47, 0f3E800000;\n"
    "\tmov.u32 \t%r275, %r276;\n"
    "\t@%p102 bra \t$L__BB3_77;\n"
    "\n"
    "\tsetp.lt.f32 \t%p103, %f47, 0f3F400000;\n"
    "\tmov.u32 \t%r275, 256;\n"
    "\t@%p103 bra \t$L__BB3_77;\n"
    "\n"
    "\tsetp.lt.f32 \t%p104, %f47, 0f3FA00000;\n"
    "\tmov.u32 \t%r275, 512;\n"
    "\t@%p104 bra \t$L__BB3_77;\n"
    "\n"
    "\tsetp.lt.f32 \t%p105, %f47, 0f3FE00000;\n"
    "\tmov.u32 \t%r275, 768;\n"
    "\t@%p105 bra \t$L__BB3_77;\n"
    "\n"
    "\tsetp.lt.f32 \t%p106, %f47, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p107, %f47, 0f40A00000;\n"
    "\tselp.b32 \t%r216, 1536, 1792, %p107;\n"
    "\tsetp.lt.f32 \t%p108, %f47, 0f40600000;\n"
    "\tselp.b32 \t%r217, 1280, %r216, %p108;\n"
    "\tselp.b32 \t%r275, 1024, %r217, %p106;\n"
    "\n"
    "$L__BB3_77:\n"
    "\tmul.f32 \t%f48, %f100, %f12;\n"
    "\tabs.f32 \t%f49, %f48;\n"
    "\tsetp.lt.f32 \t%p109, %f49, 0f3E800000;\n"
    "\t@%p109 bra \t$L__BB3_82;\n"
    "\n"
    "\tsetp.lt.f32 \t%p110, %f49, 0f3F400000;\n"
    "\tmov.u32 \t%r276, 4096;\n"
    "\t@%p110 bra \t$L__BB3_82;\n"
    "\n"
    "\tsetp.lt.f32 \t%p111, %f49, 0f3FA00000;\n"
    "\tmov.u32 \t%r276, 8192;\n"
    "\t@%p111 bra \t$L__BB3_82;\n"
    "\n"
    "\tsetp.lt.f32 \t%p112, %f49, 0f3FE00000;\n"
    "\tmov.u32 \t%r276, 12288;\n"
    "\t@%p112 bra \t$L__BB3_82;\n"
    "\n"
    "\tsetp.lt.f32 \t%p113, %f49, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p114, %f49, 0f40A00000;\n"
    "\tselp.b32 \t%r222, 24576, 28672, %p114;\n"
    "\tsetp.lt.f32 \t%p115, %f49, 0f40600000;\n"
    "\tselp.b32 \t%r223, 20480, %r222, %p115;\n"
    "\tselp.b32 \t%r276, 16384, %r223, %p113;\n"
    "\n"
    "$L__BB3_82:\n"
    "\tsetp.lt.f32 \t%p116, %f48, 0f00000000;\n"
    "\tselp.b32 \t%r225, 32768, 0, %p116;\n"
    "\tmov.u32 \t%r278, 0;\n"
    "\tsetp.lt.f32 \t%p117, %f46, 0f00000000;\n"
    "\tselp.b32 \t%r226, 2048, 0, %p117;\n"
    "\tor.b32  \t%r227, %r275, %r226;\n"
    "\tor.b32  \t%r228, %r227, %r225;\n"
    "\tor.b32  \t%r229, %r228, %r276;\n"
    "\tor.b32  \t%r34, %r229, %r29;\n"
    "\tmul.f32 \t%f50, %f100, %f13;\n"
    "\tabs.f32 \t%f51, %f50;\n"
    "\tsetp.lt.f32 \t%p118, %f51, 0f3E800000;\n"
    "\tmov.u32 \t%r277, %r278;\n"
    "\t@%p118 bra \t$L__BB3_87;\n"
    "\n"
    "\tsetp.lt.f32 \t%p119, %f51, 0f3F400000;\n"
    "\tmov.u32 \t%r277, 65536;\n"
    "\t@%p119 bra \t$L__BB3_87;\n"
    "\n"
    "\tsetp.lt.f32 \t%p120, %f51, 0f3FA00000;\n"
    "\tmov.u32 \t%r277, 131072;\n"
    "\t@%p120 bra \t$L__BB3_87;\n"
    "\n"
    "\tsetp.lt.f32 \t%p121, %f51, 0f3FE00000;\n"
    "\tmov.u32 \t%r277, 196608;\n"
    "\t@%p121 bra \t$L__BB3_87;\n"
    "\n"
    "\tsetp.lt.f32 \t%p122, %f51, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p123, %f51, 0f40A00000;\n"
    "\tselp.b32 \t%r233, 393216, 458752, %p123;\n"
    "\tsetp.lt.f32 \t%p124, %f51, 0f40600000;\n"
    "\tselp.b32 \t%r234, 327680, %r233, %p124;\n"
    "\tselp.b32 \t%r277, 262144, %r234, %p122;\n"
    "\n"
    "$L__BB3_87:\n"
    "\tmul.f32 \t%f52, %f100, %f14;\n"
    "\tabs.f32 \t%f53, %f52;\n"
    "\tsetp.lt.f32 \t%p125, %f53, 0f3E800000;\n"
    "\t@%p125 bra \t$L__BB3_92;\n"
    "\n"
    "\tsetp.lt.f32 \t%p126, %f53, 0f3F400000;\n"
    "\tmov.u32 \t%r278, 1048576;\n"
    "\t@%p126 bra \t$L__BB3_92;\n"
    "\n"
    "\tsetp.lt.f32 \t%p127, %f53, 0f3FA00000;\n"
    "\tmov.u32 \t%r278, 2097152;\n"
    "\t@%p127 bra \t$L__BB3_92;\n"
    "\n"
    "\tsetp.lt.f32 \t%p128, %f53, 0f3FE00000;\n"
    "\tmov.u32 \t%r278, 3145728;\n"
    "\t@%p128 bra \t$L__BB3_92;\n"
    "\n"
    "\tsetp.lt.f32 \t%p129, %f53, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p130, %f53, 0f40A00000;\n"
    "\tselp.b32 \t%r239, 6291456, 7340032, %p130;\n"
    "\tsetp.lt.f32 \t%p131, %f53, 0f40600000;\n"
    "\tselp.b32 \t%r240, 5242880, %r239, %p131;\n"
    "\tselp.b32 \t%r278, 4194304, %r240, %p129;\n"
    "\n"
    "$L__BB3_92:\n"
    "\tsetp.lt.f32 \t%p132, %f52, 0f00000000;\n"
    "\tselp.b32 \t%r242, 8388608, 0, %p132;\n"
    "\tmov.u32 \t%r280, 0;\n"
    "\tsetp.lt.f32 \t%p133, %f50, 0f00000000;\n"
    "\tselp.b32 \t%r243, 524288, 0, %p133;\n"
    "\tor.b32  \t%r244, %r277, %r243;\n"
    "\tor.b32  \t%r245, %r244, %r242;\n"
    "\tor.b32  \t%r246, %r245, %r278;\n"
    "\tor.b32  \t%r39, %r246, %r34;\n"
    "\tmul.f32 \t%f54, %f100, %f15;\n"
    "\tabs.f32 \t%f55, %f54;\n"
    "\tsetp.lt.f32 \t%p134, %f55, 0f3E800000;\n"
    "\tmov.u32 \t%r279, %r280;\n"
    "\t@%p134 bra \t$L__BB3_97;\n"
    "\n"
    "\tsetp.lt.f32 \t%p135, %f55, 0f3F400000;\n"
    "\tmov.u32 \t%r279, 16777216;\n"
    "\t@%p135 bra \t$L__BB3_97;\n"
    "\n"
    "\tsetp.lt.f32 \t%p136, %f55, 0f3FA00000;\n"
    "\tmov.u32 \t%r279, 33554432;\n"
    "\t@%p136 bra \t$L__BB3_97;\n"
    "\n"
    "\tsetp.lt.f32 \t%p137, %f55, 0f3FE00000;\n"
    "\tmov.u32 \t%r279, 50331648;\n"
    "\t@%p137 bra \t$L__BB3_97;\n"
    "\n"
    "\tsetp.lt.f32 \t%p138, %f55, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p139, %f55, 0f40A00000;\n"
    "\tselp.b32 \t%r250, 100663296, 117440512, %p139;\n"
    "\tsetp.lt.f32 \t%p140, %f55, 0f40600000;\n"
    "\tselp.b32 \t%r251, 83886080, %r250, %p140;\n"
    "\tselp.b32 \t%r279, 67108864, %r251, %p138;\n"
    "\n"
    "$L__BB3_97:\n"
    "\tmul.f32 \t%f56, %f100, %f16;\n"
    "\tabs.f32 \t%f57, %f56;\n"
    "\tsetp.lt.f32 \t%p141, %f57, 0f3E800000;\n"
    "\t@%p141 bra \t$L__BB3_102;\n"
    "\n"
    "\tsetp.lt.f32 \t%p142, %f57, 0f3F400000;\n"
    "\tmov.u32 \t%r280, 268435456;\n"
    "\t@%p142 bra \t$L__BB3_102;\n"
    "\n"
    "\tsetp.lt.f32 \t%p143, %f57, 0f3FA00000;\n"
    "\tmov.u32 \t%r280, 536870912;\n"
    "\t@%p143 bra \t$L__BB3_102;\n"
    "\n"
    "\tsetp.lt.f32 \t%p144, %f57, 0f3FE00000;\n"
    "\tmov.u32 \t%r280, 805306368;\n"
    "\t@%p144 bra \t$L__BB3_102;\n"
    "\n"
    "\tsetp.lt.f32 \t%p145, %f57, 0f40200000;\n"
    "\tsetp.lt.f32 \t%p146, %f57, 0f40A00000;\n"
    "\tselp.b32 \t%r256, 1610612736, 1879048192, %p146;\n"
    "\tsetp.lt.f32 \t%p147, %f57, 0f40600000;\n"
    "\tselp.b32 \t%r257, 1342177280, %r256, %p147;\n"
    "\tselp.b32 \t%r280, 1073741824, %r257, %p145;\n"
    "\n"
    "$L__BB3_102:\n"
    "\tsetp.lt.f32 \t%p148, %f56, 0f00000000;\n"
    "\tselp.b32 \t%r258, -2147483648, 0, %p148;\n"
    "\tsetp.lt.f32 \t%p149, %f54, 0f00000000;\n"
    "\tselp.b32 \t%r259, 134217728, 0, %p149;\n"
    "\tor.b32  \t%r260, %r279, %r259;\n"
    "\tor.b32  \t%r261, %r260, %r258;\n"
    "\tor.b32  \t%r262, %r261, %r280;\n"
    "\tshr.u32 \t%r263, %r45, 1;\n"
    "\tcvt.u64.u32 \t%rd32, %r263;\n"
    "\tmul.lo.s64 \t%rd33, %rd6, %rd32;\n"
    "\tshl.b64 \t%rd34, %rd9, 3;\n"
    "\tadd.s64 \t%rd35, %rd34, %rd33;\n"
    "\tcvta.to.global.u64 \t%rd36, %rd11;\n"
    "\tadd.s64 \t%rd37, %rd36, %rd35;\n"
    "\tor.b32  \t%r264, %r262, %r39;\n"
    "\tst.global.v2.u32 \t[%rd37], {%r24, %r264};\n"
    "\tst.global.u8 \t[%rd8], %rs13;\n"
    "\n"
    "$L__BB3_104:\n"
    "\tret;\n"
    "\n"
    "}\n"
    "\t// .globl\talien_rmsnorm_wide_bf16\n"
    ".visible .entry alien_rmsnorm_wide_bf16(\n"
    "\t.param .u64 alien_rmsnorm_wide_bf16_param_0,\n"
    "\t.param .u64 alien_rmsnorm_wide_bf16_param_1,\n"
    "\t.param .u64 alien_rmsnorm_wide_bf16_param_2,\n"
    "\t.param .u64 alien_rmsnorm_wide_bf16_param_3,\n"
    "\t.param .u64 alien_rmsnorm_wide_bf16_param_4,\n"
    "\t.param .u32 alien_rmsnorm_wide_bf16_param_5,\n"
    "\t.param .f32 alien_rmsnorm_wide_bf16_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "\t.reg .pred \t%p<77>;\n"
    "\t.reg .f32 \t%f<228>;\n"
    "\t.reg .b32 \t%r<577>;\n"
    "\t.reg .b64 \t%rd<150>;\n"
    "\t// demoted variable\n"
    "\t.shared .align 4 .b8 _ZZ23alien_rmsnorm_wide_bf16E6sm_red[32];\n"
    "\n"
    "\tld.param.u64 \t%rd37, [alien_rmsnorm_wide_bf16_param_0];\n"
    "\tld.param.u64 \t%rd38, [alien_rmsnorm_wide_bf16_param_1];\n"
    "\tld.param.u64 \t%rd39, [alien_rmsnorm_wide_bf16_param_2];\n"
    "\tld.param.u64 \t%rd40, [alien_rmsnorm_wide_bf16_param_3];\n"
    "\tld.param.u64 \t%rd41, [alien_rmsnorm_wide_bf16_param_4];\n"
    "\tld.param.u32 \t%r71, [alien_rmsnorm_wide_bf16_param_5];\n"
    "\tld.param.f32 \t%f16, [alien_rmsnorm_wide_bf16_param_6];\n"
    "\tmov.u32 \t%r72, %ctaid.x;\n"
    "\tcvt.u64.u32 \t%rd1, %r72;\n"
    "\tcvt.u64.u32 \t%rd2, %r71;\n"
    "\tsetp.eq.s64 \t%p1, %rd40, 0;\n"
    "\tshr.u32 \t%r73, %r71, 3;\n"
    "\tmov.u32 \t%r568, %tid.x;\n"
    "\tsetp.ge.u32 \t%p2, %r568, %r73;\n"
    "\tmov.f32 \t%f226, 0f00000000;\n"
    "\t@%p2 bra \t$L__BB4_22;\n"
    "\n"
    "\tmul.lo.s64 \t%rd3, %rd2, %rd1;\n"
    "\tsetp.eq.s64 \t%p3, %rd38, 0;\n"
    "\tmul.wide.u32 \t%rd42, %r71, %r72;\n"
    "\tshl.b64 \t%rd43, %rd42, 1;\n"
    "\tadd.s64 \t%rd44, %rd38, %rd43;\n"
    "\tselp.b64 \t%rd45, 0, %rd44, %p3;\n"
    "\tsetp.eq.s64 \t%p4, %rd45, 0;\n"
    "\t@%p4 bra \t$L__BB4_6;\n"
    "\n"
    "\tmov.u32 \t%r563, %tid.x;\n"
    "\tcvta.to.global.u64 \t%rd47, %rd38;\n"
    "\tadd.s64 \t%rd49, %rd47, %rd43;\n"
    "\tselp.b64 \t%rd50, 0, %rd49, %p3;\n"
    "\tmul.wide.u32 \t%rd51, %r563, 16;\n"
    "\tadd.s64 \t%rd144, %rd50, %rd51;\n"
    "\tmul.wide.u32 \t%rd52, %r563, 8;\n"
    "\tadd.s64 \t%rd53, %rd52, %rd42;\n"
    "\tcvta.to.global.u64 \t%rd54, %rd37;\n"
    "\tshl.b64 \t%rd55, %rd53, 1;\n"
    "\tadd.s64 \t%rd143, %rd54, %rd55;\n"
    "\tcvta.to.global.u64 \t%rd56, %rd40;\n"
    "\tshl.b64 \t%rd57, %rd3, 1;\n"
    "\tadd.s64 \t%rd58, %rd56, %rd57;\n"
    "\tselp.b64 \t%rd59, 0, %rd58, %p1;\n"
    "\tadd.s64 \t%rd142, %rd59, %rd51;\n"
    "\tmov.f32 \t%f226, 0f00000000;\n"
    "\n"
    "$L__BB4_3:\n"
    "\tadd.s64 \t%rd62, %rd40, %rd43;\n"
    "\tselp.b64 \t%rd63, 0, %rd62, %p1;\n"
    "\tsetp.eq.s64 \t%p7, %rd63, 0;\n"
    "\tld.global.v4.u32 \t{%r78, %r79, %r80, %r81}, [%rd143];\n"
    "\tld.global.v4.u32 \t{%r86, %r87, %r88, %r89}, [%rd144];\n"
    "\tshl.b32 \t%r94, %r78, 16;\n"
    "\tmov.b32 \t%f19, %r94;\n"
    "\tshl.b32 \t%r95, %r86, 16;\n"
    "\tmov.b32 \t%f20, %r95;\n"
    "\tadd.f32 \t%f21, %f19, %f20;\n"
    "\tand.b32  \t%r96, %r78, -65536;\n"
    "\tmov.b32 \t%f22, %r96;\n"
    "\tand.b32  \t%r97, %r86, -65536;\n"
    "\tmov.b32 \t%f23, %r97;\n"
    "\tadd.f32 \t%f24, %f22, %f23;\n"
    "\tfma.rn.f32 \t%f25, %f21, %f21, %f226;\n"
    "\tfma.rn.f32 \t%f26, %f24, %f24, %f25;\n"
    "\tmov.b32 \t%r98, %f21;\n"
    "\tand.b32  \t%r99, %r98, 2147483647;\n"
    "\tsetp.gt.u32 \t%p8, %r99, 2139095040;\n"
    "\tshr.u32 \t%r100, %r98, 16;\n"
    "\tand.b32  \t%r101, %r100, 1;\n"
    "\tadd.s32 \t%r102, %r98, %r101;\n"
    "\tadd.s32 \t%r103, %r102, 32767;\n"
    "\tshr.u32 \t%r104, %r103, 16;\n"
    "\tselp.b32 \t%r105, 32704, %r104, %p8;\n"
    "\tmov.b32 \t%r106, %f24;\n"
    "\tand.b32  \t%r107, %r106, 2147483647;\n"
    "\tsetp.gt.u32 \t%p9, %r107, 2139095040;\n"
    "\tshr.u32 \t%r108, %r106, 16;\n"
    "\tand.b32  \t%r109, %r108, 1;\n"
    "\tadd.s32 \t%r110, %r106, %r109;\n"
    "\tadd.s32 \t%r111, %r110, 32767;\n"
    "\tand.b32  \t%r112, %r111, -65536;\n"
    "\tselp.b32 \t%r113, 2143289344, %r112, %p9;\n"
    "\tor.b32  \t%r3, %r113, %r105;\n"
    "\tshl.b32 \t%r114, %r79, 16;\n"
    "\tmov.b32 \t%f27, %r114;\n"
    "\tshl.b32 \t%r115, %r87, 16;\n"
    "\tmov.b32 \t%f28, %r115;\n"
    "\tadd.f32 \t%f29, %f27, %f28;\n"
    "\tand.b32  \t%r116, %r79, -65536;\n"
    "\tmov.b32 \t%f30, %r116;\n"
    "\tand.b32  \t%r117, %r87, -65536;\n"
    "\tmov.b32 \t%f31, %r117;\n"
    "\tadd.f32 \t%f32, %f30, %f31;\n"
    "\tfma.rn.f32 \t%f33, %f29, %f29, %f26;\n"
    "\tfma.rn.f32 \t%f34, %f32, %f32, %f33;\n"
    "\tmov.b32 \t%r118, %f29;\n"
    "\tand.b32  \t%r119, %r118, 2147483647;\n"
    "\tsetp.gt.u32 \t%p10, %r119, 2139095040;\n"
    "\tshr.u32 \t%r120, %r118, 16;\n"
    "\tand.b32  \t%r121, %r120, 1;\n"
    "\tadd.s32 \t%r122, %r118, %r121;\n"
    "\tadd.s32 \t%r123, %r122, 32767;\n"
    "\tshr.u32 \t%r124, %r123, 16;\n"
    "\tselp.b32 \t%r125, 32704, %r124, %p10;\n"
    "\tmov.b32 \t%r126, %f32;\n"
    "\tand.b32  \t%r127, %r126, 2147483647;\n"
    "\tsetp.gt.u32 \t%p11, %r127, 2139095040;\n"
    "\tshr.u32 \t%r128, %r126, 16;\n"
    "\tand.b32  \t%r129, %r128, 1;\n"
    "\tadd.s32 \t%r130, %r126, %r129;\n"
    "\tadd.s32 \t%r131, %r130, 32767;\n"
    "\tand.b32  \t%r132, %r131, -65536;\n"
    "\tselp.b32 \t%r133, 2143289344, %r132, %p11;\n"
    "\tor.b32  \t%r4, %r133, %r125;\n"
    "\tshl.b32 \t%r134, %r80, 16;\n"
    "\tmov.b32 \t%f35, %r134;\n"
    "\tshl.b32 \t%r135, %r88, 16;\n"
    "\tmov.b32 \t%f36, %r135;\n"
    "\tadd.f32 \t%f37, %f35, %f36;\n"
    "\tand.b32  \t%r136, %r80, -65536;\n"
    "\tmov.b32 \t%f38, %r136;\n"
    "\tand.b32  \t%r137, %r88, -65536;\n"
    "\tmov.b32 \t%f39, %r137;\n"
    "\tadd.f32 \t%f40, %f38, %f39;\n"
    "\tfma.rn.f32 \t%f41, %f37, %f37, %f34;\n"
    "\tfma.rn.f32 \t%f42, %f40, %f40, %f41;\n"
    "\tmov.b32 \t%r138, %f37;\n"
    "\tand.b32  \t%r139, %r138, 2147483647;\n"
    "\tsetp.gt.u32 \t%p12, %r139, 2139095040;\n"
    "\tshr.u32 \t%r140, %r138, 16;\n"
    "\tand.b32  \t%r141, %r140, 1;\n"
    "\tadd.s32 \t%r142, %r138, %r141;\n"
    "\tadd.s32 \t%r143, %r142, 32767;\n"
    "\tshr.u32 \t%r144, %r143, 16;\n"
    "\tselp.b32 \t%r145, 32704, %r144, %p12;\n"
    "\tmov.b32 \t%r146, %f40;\n"
    "\tand.b32  \t%r147, %r146, 2147483647;\n"
    "\tsetp.gt.u32 \t%p13, %r147, 2139095040;\n"
    "\tshr.u32 \t%r148, %r146, 16;\n"
    "\tand.b32  \t%r149, %r148, 1;\n"
    "\tadd.s32 \t%r150, %r146, %r149;\n"
    "\tadd.s32 \t%r151, %r150, 32767;\n"
    "\tand.b32  \t%r152, %r151, -65536;\n"
    "\tselp.b32 \t%r153, 2143289344, %r152, %p13;\n"
    "\tor.b32  \t%r5, %r153, %r145;\n"
    "\tshl.b32 \t%r154, %r81, 16;\n"
    "\tmov.b32 \t%f43, %r154;\n"
    "\tshl.b32 \t%r155, %r89, 16;\n"
    "\tmov.b32 \t%f44, %r155;\n"
    "\tadd.f32 \t%f45, %f43, %f44;\n"
    "\tand.b32  \t%r156, %r81, -65536;\n"
    "\tmov.b32 \t%f46, %r156;\n"
    "\tand.b32  \t%r157, %r89, -65536;\n"
    "\tmov.b32 \t%f47, %r157;\n"
    "\tadd.f32 \t%f48, %f46, %f47;\n"
    "\tfma.rn.f32 \t%f49, %f45, %f45, %f42;\n"
    "\tfma.rn.f32 \t%f226, %f48, %f48, %f49;\n"
    "\tmov.b32 \t%r158, %f45;\n"
    "\tand.b32  \t%r159, %r158, 2147483647;\n"
    "\tsetp.gt.u32 \t%p14, %r159, 2139095040;\n"
    "\tshr.u32 \t%r160, %r158, 16;\n"
    "\tand.b32  \t%r161, %r160, 1;\n"
    "\tadd.s32 \t%r162, %r158, %r161;\n"
    "\tadd.s32 \t%r163, %r162, 32767;\n"
    "\tshr.u32 \t%r164, %r163, 16;\n"
    "\tselp.b32 \t%r165, 32704, %r164, %p14;\n"
    "\tmov.b32 \t%r166, %f48;\n"
    "\tand.b32  \t%r167, %r166, 2147483647;\n"
    "\tsetp.gt.u32 \t%p15, %r167, 2139095040;\n"
    "\tshr.u32 \t%r168, %r166, 16;\n"
    "\tand.b32  \t%r169, %r168, 1;\n"
    "\tadd.s32 \t%r170, %r166, %r169;\n"
    "\tadd.s32 \t%r171, %r170, 32767;\n"
    "\tand.b32  \t%r172, %r171, -65536;\n"
    "\tselp.b32 \t%r173, 2143289344, %r172, %p15;\n"
    "\tor.b32  \t%r6, %r173, %r165;\n"
    "\t@%p7 bra \t$L__BB4_5;\n"
    "\n"
    "\tst.global.v4.u32 \t[%rd142], {%r3, %r4, %r5, %r6};\n"
    "\n"
    "$L__BB4_5:\n"
    "\tadd.s32 \t%r563, %r563, 256;\n"
    "\tadd.s64 \t%rd144, %rd144, 4096;\n"
    "\tadd.s64 \t%rd143, %rd143, 4096;\n"
    "\tadd.s64 \t%rd142, %rd142, 4096;\n"
    "\tsetp.lt.u32 \t%p16, %r563, %r73;\n"
    "\t@%p16 bra \t$L__BB4_3;\n"
    "\tbra.uni \t$L__BB4_22;\n"
    "\n"
    "$L__BB4_6:\n"
    "\tmov.u32 \t%r566, %tid.x;\n"
    "\tnot.b32 \t%r175, %r566;\n"
    "\tadd.s32 \t%r9, %r73, %r175;\n"
    "\tshr.u32 \t%r177, %r9, 8;\n"
    "\tadd.s32 \t%r178, %r177, 1;\n"
    "\tand.b32  \t%r565, %r178, 3;\n"
    "\tsetp.eq.s32 \t%p17, %r565, 0;\n"
    "\tmov.f32 \t%f226, 0f00000000;\n"
    "\t@%p17 bra \t$L__BB4_11;\n"
    "\n"
    "\tmov.u32 \t%r566, %tid.x;\n"
    "\tcvta.to.global.u64 \t%rd13, %rd37;\n"
    "\tmov.f32 \t%f226, 0f00000000;\n"
    "\tshl.b64 \t%rd64, %rd3, 1;\n"
    "\tadd.s64 \t%rd67, %rd13, %rd64;\n"
    "\n"
    "$L__BB4_8:\n"
    "\t.pragma \"nounroll\";\n"
    "\tadd.s64 \t%rd65, %rd40, %rd64;\n"
    "\tselp.b64 \t%rd66, 0, %rd65, %p1;\n"
    "\tsetp.eq.s64 \t%p19, %rd66, 0;\n"
    "\tcvt.u64.u32 \t%rd15, %r566;\n"
    "\tmul.wide.u32 \t%rd68, %r566, 16;\n"
    "\tadd.s64 \t%rd69, %rd67, %rd68;\n"
    "\tld.global.v4.u32 \t{%r182, %r183, %r184, %r185}, [%rd69];\n"
    "\tshl.b32 \t%r186, %r182, 16;\n"
    "\tmov.b32 \t%f53, %r186;\n"
    "\tand.b32  \t%r187, %r182, -65536;\n"
    "\tmov.b32 \t%f54, %r187;\n"
    "\tfma.rn.f32 \t%f55, %f53, %f53, %f226;\n"
    "\tfma.rn.f32 \t%f56, %f54, %f54, %f55;\n"
    "\tshl.b32 \t%r188, %r183, 16;\n"
    "\tmov.b32 \t%f57, %r188;\n"
    "\tand.b32  \t%r189, %r183, -65536;\n"
    "\tmov.b32 \t%f58, %r189;\n"
    "\tfma.rn.f32 \t%f59, %f57, %f57, %f56;\n"
    "\tfma.rn.f32 \t%f60, %f58, %f58, %f59;\n"
    "\tshl.b32 \t%r190, %r184, 16;\n"
    "\tmov.b32 \t%f61, %r190;\n"
    "\tand.b32  \t%r191, %r184, -65536;\n"
    "\tmov.b32 \t%f62, %r191;\n"
    "\tfma.rn.f32 \t%f63, %f61, %f61, %f60;\n"
    "\tfma.rn.f32 \t%f64, %f62, %f62, %f63;\n"
    "\tshl.b32 \t%r192, %r185, 16;\n"
    "\tmov.b32 \t%f65, %r192;\n"
    "\tand.b32  \t%r193, %r185, -65536;\n"
    "\tmov.b32 \t%f66, %r193;\n"
    "\tfma.rn.f32 \t%f67, %f65, %f65, %f64;\n"
    "\tfma.rn.f32 \t%f226, %f66, %f66, %f67;\n"
    "\t@%p19 bra \t$L__BB4_10;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd71, %rd40;\n"
    "\tadd.s64 \t%rd73, %rd71, %rd43;\n"
    "\tselp.b64 \t%rd74, 0, %rd73, %p1;\n"
    "\tshl.b64 \t%rd75, %rd15, 4;\n"
    "\tadd.s64 \t%rd76, %rd74, %rd75;\n"
    "\tst.global.v4.u32 \t[%rd76], {%r182, %r183, %r184, %r185};\n"
    "\n"
    "$L__BB4_10:\n"
    "\tcvt.u32.u64 \t%r195, %rd15;\n"
    "\tadd.s32 \t%r566, %r195, 256;\n"
    "\tadd.s32 \t%r565, %r565, -1;\n"
    "\tsetp.ne.s32 \t%p21, %r565, 0;\n"
    "\t@%p21 bra \t$L__BB4_8;\n"
    "\n"
    "$L__BB4_11:\n"
    "\tsetp.lt.u32 \t%p22, %r9, 768;\n"
    "\t@%p22 bra \t$L__BB4_22;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd78, %rd37;\n"
    "\tadd.s64 \t%rd16, %rd78, %rd43;\n"
    "\tshl.b64 \t%rd80, %rd3, 1;\n"
    "\tadd.s64 \t%rd81, %rd40, %rd80;\n"
    "\tselp.b64 \t%rd17, 0, %rd81, %p1;\n"
    "\n"
    "$L__BB4_13:\n"
    "\tcvt.u64.u32 \t%rd18, %r566;\n"
    "\tmul.wide.u32 \t%rd82, %r566, 16;\n"
    "\tadd.s64 \t%rd83, %rd16, %rd82;\n"
    "\tld.global.v4.u32 \t{%r200, %r201, %r202, %r203}, [%rd83];\n"
    "\tsetp.eq.s64 \t%p23, %rd17, 0;\n"
    "\t@%p23 bra \t$L__BB4_15;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd85, %rd40;\n"
    "\tadd.s64 \t%rd87, %rd85, %rd43;\n"
    "\tselp.b64 \t%rd88, 0, %rd87, %p1;\n"
    "\tshl.b64 \t%rd89, %rd18, 4;\n"
    "\tadd.s64 \t%rd90, %rd88, %rd89;\n"
    "\tst.global.v4.u32 \t[%rd90], {%r200, %r201, %r202, %r203};\n"
    "\n"
    "$L__BB4_15:\n"
    "\tshl.b32 \t%r205, %r200, 16;\n"
    "\tmov.b32 \t%f68, %r205;\n"
    "\tand.b32  \t%r206, %r200, -65536;\n"
    "\tmov.b32 \t%f69, %r206;\n"
    "\tshl.b32 \t%r207, %r201, 16;\n"
    "\tmov.b32 \t%f70, %r207;\n"
    "\tand.b32  \t%r208, %r201, -65536;\n"
    "\tmov.b32 \t%f71, %r208;\n"
    "\tshl.b32 \t%r209, %r202, 16;\n"
    "\tmov.b32 \t%f72, %r209;\n"
    "\tand.b32  \t%r210, %r202, -65536;\n"
    "\tmov.b32 \t%f73, %r210;\n"
    "\tshl.b32 \t%r211, %r203, 16;\n"
    "\tmov.b32 \t%f74, %r211;\n"
    "\tand.b32  \t%r212, %r203, -65536;\n"
    "\tmov.b32 \t%f75, %r212;\n"
    "\tcvt.u32.u64 \t%r213, %rd18;\n"
    "\tadd.s32 \t%r214, %r213, 256;\n"
    "\tcvt.u64.u32 \t%rd19, %r214;\n"
    "\tmul.wide.u32 \t%rd91, %r214, 16;\n"
    "\tadd.s64 \t%rd92, %rd16, %rd91;\n"
    "\tld.global.v4.u32 \t{%r215, %r216, %r217, %r218}, [%rd92];\n"
    "\tshl.b32 \t%r219, %r215, 16;\n"
    "\tmov.b32 \t%f76, %r219;\n"
    "\tand.b32  \t%r220, %r215, -65536;\n"
    "\tmov.b32 \t%f77, %r220;\n"
    "\tfma.rn.f32 \t%f78, %f68, %f68, %f226;\n"
    "\tfma.rn.f32 \t%f79, %f69, %f69, %f78;\n"
    "\tfma.rn.f32 \t%f80, %f70, %f70, %f79;\n"
    "\tfma.rn.f32 \t%f81, %f71, %f71, %f80;\n"
    "\tfma.rn.f32 \t%f82, %f72, %f72, %f81;\n"
    "\tfma.rn.f32 \t%f83, %f73, %f73, %f82;\n"
    "\tfma.rn.f32 \t%f84, %f74, %f74, %f83;\n"
    "\tfma.rn.f32 \t%f85, %f75, %f75, %f84;\n"
    "\tfma.rn.f32 \t%f86, %f76, %f76, %f85;\n"
    "\tfma.rn.f32 \t%f87, %f77, %f77, %f86;\n"
    "\tshl.b32 \t%r221, %r216, 16;\n"
    "\tmov.b32 \t%f88, %r221;\n"
    "\tand.b32  \t%r222, %r216, -65536;\n"
    "\tmov.b32 \t%f89, %r222;\n"
    "\tfma.rn.f32 \t%f90, %f88, %f88, %f87;\n"
    "\tfma.rn.f32 \t%f91, %f89, %f89, %f90;\n"
    "\tshl.b32 \t%r223, %r217, 16;\n"
    "\tmov.b32 \t%f92, %r223;\n"
    "\tand.b32  \t%r224, %r217, -65536;\n"
    "\tmov.b32 \t%f93, %r224;\n"
    "\tfma.rn.f32 \t%f94, %f92, %f92, %f91;\n"
    "\tfma.rn.f32 \t%f95, %f93, %f93, %f94;\n"
    "\tshl.b32 \t%r225, %r218, 16;\n"
    "\tmov.b32 \t%f96, %r225;\n"
    "\tand.b32  \t%r226, %r218, -65536;\n"
    "\tmov.b32 \t%f97, %r226;\n"
    "\tfma.rn.f32 \t%f98, %f96, %f96, %f95;\n"
    "\tfma.rn.f32 \t%f8, %f97, %f97, %f98;\n"
    "\t@%p23 bra \t$L__BB4_17;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd94, %rd40;\n"
    "\tadd.s64 \t%rd96, %rd94, %rd43;\n"
    "\tselp.b64 \t%rd97, 0, %rd96, %p1;\n"
    "\tshl.b64 \t%rd98, %rd19, 4;\n"
    "\tadd.s64 \t%rd99, %rd97, %rd98;\n"
    "\tst.global.v4.u32 \t[%rd99], {%r215, %r216, %r217, %r218};\n"
    "\n"
    "$L__BB4_17:\n"
    "\tadd.s32 \t%r229, %r213, 512;\n"
    "\tcvt.u64.u32 \t%rd20, %r229;\n"
    "\tmul.wide.u32 \t%rd100, %r229, 16;\n"
    "\tadd.s64 \t%rd101, %rd16, %rd100;\n"
    "\tld.global.v4.u32 \t{%r230, %r231, %r232, %r233}, [%rd101];\n"
    "\t@%p23 bra \t$L__BB4_19;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd103, %rd40;\n"
    "\tadd.s64 \t%rd105, %rd103, %rd43;\n"
    "\tselp.b64 \t%rd106, 0, %rd105, %p1;\n"
    "\tshl.b64 \t%rd107, %rd20, 4;\n"
    "\tadd.s64 \t%rd108, %rd106, %rd107;\n"
    "\tst.global.v4.u32 \t[%rd108], {%r230, %r231, %r232, %r233};\n"
    "\n"
    "$L__BB4_19:\n"
    "\tshl.b32 \t%r235, %r230, 16;\n"
    "\tmov.b32 \t%f99, %r235;\n"
    "\tand.b32  \t%r236, %r230, -65536;\n"
    "\tmov.b32 \t%f100, %r236;\n"
    "\tshl.b32 \t%r237, %r231, 16;\n"
    "\tmov.b32 \t%f101, %r237;\n"
    "\tand.b32  \t%r238, %r231, -65536;\n"
    "\tmov.b32 \t%f102, %r238;\n"
    "\tshl.b32 \t%r239, %r232, 16;\n"
    "\tmov.b32 \t%f103, %r239;\n"
    "\tand.b32  \t%r240, %r232, -65536;\n"
    "\tmov.b32 \t%f104, %r240;\n"
    "\tshl.b32 \t%r241, %r233, 16;\n"
    "\tmov.b32 \t%f105, %r241;\n"
    "\tand.b32  \t%r242, %r233, -65536;\n"
    "\tmov.b32 \t%f106, %r242;\n"
    "\tadd.s32 \t%r244, %r213, 768;\n"
    "\tcvt.u64.u32 \t%rd21, %r244;\n"
    "\tmul.wide.u32 \t%rd109, %r244, 16;\n"
    "\tadd.s64 \t%rd110, %rd16, %rd109;\n"
    "\tld.global.v4.u32 \t{%r245, %r246, %r247, %r248}, [%rd110];\n"
    "\tshl.b32 \t%r249, %r245, 16;\n"
    "\tmov.b32 \t%f107, %r249;\n"
    "\tand.b32  \t%r250, %r245, -65536;\n"
    "\tmov.b32 \t%f108, %r250;\n"
    "\tfma.rn.f32 \t%f109, %f99, %f99, %f8;\n"
    "\tfma.rn.f32 \t%f110, %f100, %f100, %f109;\n"
    "\tfma.rn.f32 \t%f111, %f101, %f101, %f110;\n"
    "\tfma.rn.f32 \t%f112, %f102, %f102, %f111;\n"
    "\tfma.rn.f32 \t%f113, %f103, %f103, %f112;\n"
    "\tfma.rn.f32 \t%f114, %f104, %f104, %f113;\n"
    "\tfma.rn.f32 \t%f115, %f105, %f105, %f114;\n"
    "\tfma.rn.f32 \t%f116, %f106, %f106, %f115;\n"
    "\tfma.rn.f32 \t%f117, %f107, %f107, %f116;\n"
    "\tfma.rn.f32 \t%f118, %f108, %f108, %f117;\n"
    "\tshl.b32 \t%r251, %r246, 16;\n"
    "\tmov.b32 \t%f119, %r251;\n"
    "\tand.b32  \t%r252, %r246, -65536;\n"
    "\tmov.b32 \t%f120, %r252;\n"
    "\tfma.rn.f32 \t%f121, %f119, %f119, %f118;\n"
    "\tfma.rn.f32 \t%f122, %f120, %f120, %f121;\n"
    "\tshl.b32 \t%r253, %r247, 16;\n"
    "\tmov.b32 \t%f123, %r253;\n"
    "\tand.b32  \t%r254, %r247, -65536;\n"
    "\tmov.b32 \t%f124, %r254;\n"
    "\tfma.rn.f32 \t%f125, %f123, %f123, %f122;\n"
    "\tfma.rn.f32 \t%f126, %f124, %f124, %f125;\n"
    "\tshl.b32 \t%r255, %r248, 16;\n"
    "\tmov.b32 \t%f127, %r255;\n"
    "\tand.b32  \t%r256, %r248, -65536;\n"
    "\tmov.b32 \t%f128, %r256;\n"
    "\tfma.rn.f32 \t%f129, %f127, %f127, %f126;\n"
    "\tfma.rn.f32 \t%f226, %f128, %f128, %f129;\n"
    "\t@%p23 bra \t$L__BB4_21;\n"
    "\n"
    "\tcvta.to.global.u64 \t%rd112, %rd40;\n"
    "\tadd.s64 \t%rd114, %rd112, %rd43;\n"
    "\tselp.b64 \t%rd115, 0, %rd114, %p1;\n"
    "\tshl.b64 \t%rd116, %rd21, 4;\n"
    "\tadd.s64 \t%rd117, %rd115, %rd116;\n"
    "\tst.global.v4.u32 \t[%rd117], {%r245, %r246, %r247, %r248};\n"
    "\n"
    "$L__BB4_21:\n"
    "\tadd.s32 \t%r566, %r213, 1024;\n"
    "\tsetp.lt.u32 \t%p31, %r566, %r73;\n"
    "\t@%p31 bra \t$L__BB4_13;\n"
    "\n"
    "$L__BB4_22:\n"
    "\tmov.b32 \t%r259, %f226;\n"
    "\tmov.u32 \t%r260, 31;\n"
    "\tmov.u32 \t%r261, 16;\n"
    "\tmov.u32 \t%r262, -1;\n"
    "\tshfl.sync.bfly.b32 \t%r263|%p32, %r259, %r261, %r260, %r262;\n"
    "\tmov.b32 \t%f130, %r263;\n"
    "\tadd.f32 \t%f131, %f226, %f130;\n"
    "\tmov.b32 \t%r264, %f131;\n"
    "\tmov.u32 \t%r265, 8;\n"
    "\tshfl.sync.bfly.b32 \t%r266|%p33, %r264, %r265, %r260, %r262;\n"
    "\tmov.b32 \t%f132, %r266;\n"
    "\tadd.f32 \t%f133, %f131, %f132;\n"
    "\tmov.b32 \t%r267, %f133;\n"
    "\tmov.u32 \t%r268, 4;\n"
    "\tshfl.sync.bfly.b32 \t%r269|%p34, %r267, %r268, %r260, %r262;\n"
    "\tmov.b32 \t%f134, %r269;\n"
    "\tadd.f32 \t%f135, %f133, %f134;\n"
    "\tmov.b32 \t%r270, %f135;\n"
    "\tmov.u32 \t%r271, 2;\n"
    "\tshfl.sync.bfly.b32 \t%r272|%p35, %r270, %r271, %r260, %r262;\n"
    "\tmov.b32 \t%f136, %r272;\n"
    "\tadd.f32 \t%f137, %f135, %f136;\n"
    "\tmov.b32 \t%r273, %f137;\n"
    "\tmov.u32 \t%r274, 1;\n"
    "\tshfl.sync.bfly.b32 \t%r275|%p36, %r273, %r274, %r260, %r262;\n"
    "\tmov.b32 \t%f138, %r275;\n"
    "\tadd.f32 \t%f11, %f137, %f138;\n"
    "\tand.b32  \t%r277, %r568, 31;\n"
    "\tsetp.ne.s32 \t%p37, %r277, 0;\n"
    "\t@%p37 bra \t$L__BB4_24;\n"
    "\n"
    "\tmov.u32 \t%r278, %tid.x;\n"
    "\tshr.u32 \t%r279, %r278, 3;\n"
    "\tand.b32  \t%r280, %r279, 536870908;\n"
    "\tmov.u32 \t%r281, _ZZ23alien_rmsnorm_wide_bf16E6sm_red;\n"
    "\tadd.s32 \t%r282, %r281, %r280;\n"
    "\tst.shared.f32 \t[%r282], %f11;\n"
    "\n"
    "$L__BB4_24:\n"
    "\tbar.sync \t0;\n"
    "\tshr.u32 \t%r284, %r568, 5;\n"
    "\tsetp.ne.s32 \t%p38, %r284, 0;\n"
    "\t@%p38 bra \t$L__BB4_29;\n"
    "\n"
    "\tmov.u32 \t%r285, %tid.x;\n"
    "\tand.b32  \t%r286, %r285, 31;\n"
    "\tsetp.gt.u32 \t%p39, %r286, 7;\n"
    "\tmov.f32 \t%f227, 0f00000000;\n"
    "\t@%p39 bra \t$L__BB4_27;\n"
    "\n"
    "\tshl.b32 \t%r288, %r285, 2;\n"
    "\tand.b32  \t%r289, %r288, 124;\n"
    "\tmov.u32 \t%r290, _ZZ23alien_rmsnorm_wide_bf16E6sm_red;\n"
    "\tadd.s32 \t%r291, %r290, %r289;\n"
    "\tld.shared.f32 \t%f227, [%r291];\n"
    "\n"
    "$L__BB4_27:\n"
    "\tmov.u32 \t%r294, 31;\n"
    "\tsetp.ne.s32 \t%p40, %r286, 0;\n"
    "\tmov.b32 \t%r295, %f227;\n"
    "\tmov.u32 \t%r296, 4;\n"
    "\tmov.u32 \t%r297, -1;\n"
    "\tshfl.sync.bfly.b32 \t%r298|%p41, %r295, %r296, %r294, %r297;\n"
    "\tmov.b32 \t%f140, %r298;\n"
    "\tadd.f32 \t%f141, %f227, %f140;\n"
    "\tmov.b32 \t%r299, %f141;\n"
    "\tmov.u32 \t%r300, 2;\n"
    "\tshfl.sync.bfly.b32 \t%r301|%p42, %r299, %r300, %r294, %r297;\n"
    "\tmov.b32 \t%f142, %r301;\n"
    "\tadd.f32 \t%f143, %f141, %f142;\n"
    "\tmov.b32 \t%r302, %f143;\n"
    "\tmov.u32 \t%r303, 1;\n"
    "\tshfl.sync.bfly.b32 \t%r304|%p43, %r302, %r303, %r294, %r297;\n"
    "\tmov.b32 \t%f144, %r304;\n"
    "\tadd.f32 \t%f14, %f143, %f144;\n"
    "\t@%p40 bra \t$L__BB4_29;\n"
    "\n"
    "\tcvt.rn.f32.u32 \t%f145, %r71;\n"
    "\tdiv.rn.f32 \t%f146, %f14, %f145;\n"
    "\tadd.f32 \t%f147, %f146, %f16;\n"
    "\trsqrt.approx.f32 \t%f148, %f147;\n"
    "\tst.shared.f32 \t[_ZZ23alien_rmsnorm_wide_bf16E6sm_red], %f148;\n"
    "\n"
    "$L__BB4_29:\n"
    "\tbar.sync \t0;\n"
    "\tld.shared.f32 \t%f15, [_ZZ23alien_rmsnorm_wide_bf16E6sm_red];\n"
    "\t@%p2 bra \t$L__BB4_39;\n"
    "\n"
    "\tmul.wide.u32 \t%rd118, %r71, %r72;\n"
    "\tcvta.to.global.u64 \t%rd119, %rd38;\n"
    "\tshl.b64 \t%rd120, %rd118, 1;\n"
    "\tadd.s64 \t%rd121, %rd119, %rd120;\n"
    "\tsetp.eq.s64 \t%p45, %rd38, 0;\n"
    "\tselp.b64 \t%rd122, 0, %rd121, %p45;\n"
    "\tmul.wide.u32 \t%rd123, %r568, 16;\n"
    "\tadd.s64 \t%rd149, %rd122, %rd123;\n"
    "\tmul.wide.u32 \t%rd124, %r568, 8;\n"
    "\tadd.s64 \t%rd125, %rd124, %rd118;\n"
    "\tcvta.to.global.u64 \t%rd126, %rd37;\n"
    "\tshl.b64 \t%rd127, %rd125, 1;\n"
    "\tadd.s64 \t%rd148, %rd126, %rd127;\n"
    "\tcvta.to.global.u64 \t%rd128, %rd40;\n"
    "\tadd.s64 \t%rd129, %rd128, %rd120;\n"
    "\tselp.b64 \t%rd130, 0, %rd129, %p1;\n"
    "\tadd.s64 \t%rd147, %rd130, %rd123;\n"
    "\tcvta.to.global.u64 \t%rd131, %rd41;\n"
    "\tadd.s64 \t%rd146, %rd131, %rd127;\n"
    "\tshl.b64 \t%rd132, %rd124, 1;\n"
    "\tadd.s64 \t%rd145, %rd39, %rd132;\n"
    "\n"
    "$L__BB4_31:\n"
    "\tadd.s64 \t%rd135, %rd40, %rd120;\n"
    "\tselp.b64 \t%rd136, 0, %rd135, %p1;\n"
    "\tsetp.eq.s64 \t%p48, %rd136, 0;\n"
    "\t@%p48 bra \t$L__BB4_33;\n"
    "\n"
    "\tld.global.v4.u32 \t{%r569, %r570, %r571, %r572}, [%rd147];\n"
    "\tbra.uni \t$L__BB4_35;\n"
    "\n"
    "$L__BB4_33:\n"
    "\tadd.s64 \t%rd139, %rd38, %rd120;\n"
    "\tselp.b64 \t%rd140, 0, %rd139, %p45;\n"
    "\tsetp.eq.s64 \t%p50, %rd140, 0;\n"
    "\tld.global.v4.u32 \t{%r569, %r570, %r571, %r572}, [%rd148];\n"
    "\t@%p50 bra \t$L__BB4_35;\n"
    "\n"
    "\tld.global.v4.u32 \t{%r318, %r319, %r320, %r321}, [%rd149];\n"
    "\tshl.b32 \t%r326, %r569, 16;\n"
    "\tmov.b32 \t%f149, %r326;\n"
    "\tshl.b32 \t%r327, %r318, 16;\n"
    "\tmov.b32 \t%f150, %r327;\n"
    "\tadd.f32 \t%f151, %f149, %f150;\n"
    "\tand.b32  \t%r328, %r569, -65536;\n"
    "\tmov.b32 \t%f152, %r328;\n"
    "\tand.b32  \t%r329, %r318, -65536;\n"
    "\tmov.b32 \t%f153, %r329;\n"
    "\tadd.f32 \t%f154, %f152, %f153;\n"
    "\tmov.b32 \t%r330, %f151;\n"
    "\tand.b32  \t%r331, %r330, 2147483647;\n"
    "\tsetp.gt.u32 \t%p51, %r331, 2139095040;\n"
    "\tshr.u32 \t%r332, %r330, 16;\n"
    "\tand.b32  \t%r333, %r332, 1;\n"
    "\tadd.s32 \t%r334, %r330, %r333;\n"
    "\tadd.s32 \t%r335, %r334, 32767;\n"
    "\tshr.u32 \t%r336, %r335, 16;\n"
    "\tselp.b32 \t%r337, 32704, %r336, %p51;\n"
    "\tmov.b32 \t%r338, %f154;\n"
    "\tand.b32  \t%r339, %r338, 2147483647;\n"
    "\tsetp.gt.u32 \t%p52, %r339, 2139095040;\n"
    "\tshr.u32 \t%r340, %r338, 16;\n"
    "\tand.b32  \t%r341, %r340, 1;\n"
    "\tadd.s32 \t%r342, %r338, %r341;\n"
    "\tadd.s32 \t%r343, %r342, 32767;\n"
    "\tand.b32  \t%r344, %r343, -65536;\n"
    "\tselp.b32 \t%r345, 2143289344, %r344, %p52;\n"
    "\tor.b32  \t%r569, %r345, %r337;\n"
    "\tshl.b32 \t%r346, %r570, 16;\n"
    "\tmov.b32 \t%f155, %r346;\n"
    "\tshl.b32 \t%r347, %r319, 16;\n"
    "\tmov.b32 \t%f156, %r347;\n"
    "\tadd.f32 \t%f157, %f155, %f156;\n"
    "\tand.b32  \t%r348, %r570, -65536;\n"
    "\tmov.b32 \t%f158, %r348;\n"
    "\tand.b32  \t%r349, %r319, -65536;\n"
    "\tmov.b32 \t%f159, %r349;\n"
    "\tadd.f32 \t%f160, %f158, %f159;\n"
    "\tmov.b32 \t%r350, %f157;\n"
    "\tand.b32  \t%r351, %r350, 2147483647;\n"
    "\tsetp.gt.u32 \t%p53, %r351, 2139095040;\n"
    "\tshr.u32 \t%r352, %r350, 16;\n"
    "\tand.b32  \t%r353, %r352, 1;\n"
    "\tadd.s32 \t%r354, %r350, %r353;\n"
    "\tadd.s32 \t%r355, %r354, 32767;\n"
    "\tshr.u32 \t%r356, %r355, 16;\n"
    "\tselp.b32 \t%r357, 32704, %r356, %p53;\n"
    "\tmov.b32 \t%r358, %f160;\n"
    "\tand.b32  \t%r359, %r358, 2147483647;\n"
    "\tsetp.gt.u32 \t%p54, %r359, 2139095040;\n"
    "\tshr.u32 \t%r360, %r358, 16;\n"
    "\tand.b32  \t%r361, %r360, 1;\n"
    "\tadd.s32 \t%r362, %r358, %r361;\n"
    "\tadd.s32 \t%r363, %r362, 32767;\n"
    "\tand.b32  \t%r364, %r363, -65536;\n"
    "\tselp.b32 \t%r365, 2143289344, %r364, %p54;\n"
    "\tor.b32  \t%r570, %r365, %r357;\n"
    "\tshl.b32 \t%r366, %r571, 16;\n"
    "\tmov.b32 \t%f161, %r366;\n"
    "\tshl.b32 \t%r367, %r320, 16;\n"
    "\tmov.b32 \t%f162, %r367;\n"
    "\tadd.f32 \t%f163, %f161, %f162;\n"
    "\tand.b32  \t%r368, %r571, -65536;\n"
    "\tmov.b32 \t%f164, %r368;\n"
    "\tand.b32  \t%r369, %r320, -65536;\n"
    "\tmov.b32 \t%f165, %r369;\n"
    "\tadd.f32 \t%f166, %f164, %f165;\n"
    "\tmov.b32 \t%r370, %f163;\n"
    "\tand.b32  \t%r371, %r370, 2147483647;\n"
    "\tsetp.gt.u32 \t%p55, %r371, 2139095040;\n"
    "\tshr.u32 \t%r372, %r370, 16;\n"
    "\tand.b32  \t%r373, %r372, 1;\n"
    "\tadd.s32 \t%r374, %r370, %r373;\n"
    "\tadd.s32 \t%r375, %r374, 32767;\n"
    "\tshr.u32 \t%r376, %r375, 16;\n"
    "\tselp.b32 \t%r377, 32704, %r376, %p55;\n"
    "\tmov.b32 \t%r378, %f166;\n"
    "\tand.b32  \t%r379, %r378, 2147483647;\n"
    "\tsetp.gt.u32 \t%p56, %r379, 2139095040;\n"
    "\tshr.u32 \t%r380, %r378, 16;\n"
    "\tand.b32  \t%r381, %r380, 1;\n"
    "\tadd.s32 \t%r382, %r378, %r381;\n"
    "\tadd.s32 \t%r383, %r382, 32767;\n"
    "\tand.b32  \t%r384, %r383, -65536;\n"
    "\tselp.b32 \t%r385, 2143289344, %r384, %p56;\n"
    "\tor.b32  \t%r571, %r385, %r377;\n"
    "\tshl.b32 \t%r386, %r572, 16;\n"
    "\tmov.b32 \t%f167, %r386;\n"
    "\tshl.b32 \t%r387, %r321, 16;\n"
    "\tmov.b32 \t%f168, %r387;\n"
    "\tadd.f32 \t%f169, %f167, %f168;\n"
    "\tand.b32  \t%r388, %r572, -65536;\n"
    "\tmov.b32 \t%f170, %r388;\n"
    "\tand.b32  \t%r389, %r321, -65536;\n"
    "\tmov.b32 \t%f171, %r389;\n"
    "\tadd.f32 \t%f172, %f170, %f171;\n"
    "\tmov.b32 \t%r390, %f169;\n"
    "\tand.b32  \t%r391, %r390, 2147483647;\n"
    "\tsetp.gt.u32 \t%p57, %r391, 2139095040;\n"
    "\tshr.u32 \t%r392, %r390, 16;\n"
    "\tand.b32  \t%r393, %r392, 1;\n"
    "\tadd.s32 \t%r394, %r390, %r393;\n"
    "\tadd.s32 \t%r395, %r394, 32767;\n"
    "\tshr.u32 \t%r396, %r395, 16;\n"
    "\tselp.b32 \t%r397, 32704, %r396, %p57;\n"
    "\tmov.b32 \t%r398, %f172;\n"
    "\tand.b32  \t%r399, %r398, 2147483647;\n"
    "\tsetp.gt.u32 \t%p58, %r399, 2139095040;\n"
    "\tshr.u32 \t%r400, %r398, 16;\n"
    "\tand.b32  \t%r401, %r400, 1;\n"
    "\tadd.s32 \t%r402, %r398, %r401;\n"
    "\tadd.s32 \t%r403, %r402, 32767;\n"
    "\tand.b32  \t%r404, %r403, -65536;\n"
    "\tselp.b32 \t%r405, 2143289344, %r404, %p58;\n"
    "\tor.b32  \t%r572, %r405, %r397;\n"
    "\n"
    "$L__BB4_35:\n"
    "\tsetp.eq.s64 \t%p59, %rd39, 0;\n"
    "\t@%p59 bra \t$L__BB4_37;\n"
    "\n"
    "\t// begin inline asm\n"
    "\tld.global.nc.v4.u32 {%r406,%r407,%r408,%r409}, [%rd145];\n"
    "\t// end inline asm\n"
    "\tshl.b32 \t%r410, %r569, 16;\n"
    "\tmov.b32 \t%f173, %r410;\n"
    "\tmul.f32 \t%f174, %f15, %f173;\n"
    "\tshl.b32 \t%r411, %r406, 16;\n"
    "\tmov.b32 \t%f175, %r411;\n"
    "\tmul.f32 \t%f176, %f174, %f175;\n"
    "\tand.b32  \t%r412, %r569, -65536;\n"
    "\tmov.b32 \t%f177, %r412;\n"
    "\tmul.f32 \t%f178, %f15, %f177;\n"
    "\tand.b32  \t%r413, %r406, -65536;\n"
    "\tmov.b32 \t%f179, %r413;\n"
    "\tmul.f32 \t%f180, %f178, %f179;\n"
    "\tmov.b32 \t%r414, %f176;\n"
    "\tand.b32  \t%r415, %r414, 2147483647;\n"
    "\tsetp.gt.u32 \t%p60, %r415, 2139095040;\n"
    "\tshr.u32 \t%r416, %r414, 16;\n"
    "\tand.b32  \t%r417, %r416, 1;\n"
    "\tadd.s32 \t%r418, %r414, %r417;\n"
    "\tadd.s32 \t%r419, %r418, 32767;\n"
    "\tshr.u32 \t%r420, %r419, 16;\n"
    "\tselp.b32 \t%r421, 32704, %r420, %p60;\n"
    "\tmov.b32 \t%r422, %f180;\n"
    "\tand.b32  \t%r423, %r422, 2147483647;\n"
    "\tsetp.gt.u32 \t%p61, %r423, 2139095040;\n"
    "\tshr.u32 \t%r424, %r422, 16;\n"
    "\tand.b32  \t%r425, %r424, 1;\n"
    "\tadd.s32 \t%r426, %r422, %r425;\n"
    "\tadd.s32 \t%r427, %r426, 32767;\n"
    "\tand.b32  \t%r428, %r427, -65536;\n"
    "\tselp.b32 \t%r429, 2143289344, %r428, %p61;\n"
    "\tor.b32  \t%r573, %r429, %r421;\n"
    "\tshl.b32 \t%r430, %r570, 16;\n"
    "\tmov.b32 \t%f181, %r430;\n"
    "\tmul.f32 \t%f182, %f15, %f181;\n"
    "\tshl.b32 \t%r431, %r407, 16;\n"
    "\tmov.b32 \t%f183, %r431;\n"
    "\tmul.f32 \t%f184, %f182, %f183;\n"
    "\tand.b32  \t%r432, %r570, -65536;\n"
    "\tmov.b32 \t%f185, %r432;\n"
    "\tmul.f32 \t%f186, %f15, %f185;\n"
    "\tand.b32  \t%r433, %r407, -65536;\n"
    "\tmov.b32 \t%f187, %r433;\n"
    "\tmul.f32 \t%f188, %f186, %f187;\n"
    "\tmov.b32 \t%r434, %f184;\n"
    "\tand.b32  \t%r435, %r434, 2147483647;\n"
    "\tsetp.gt.u32 \t%p62, %r435, 2139095040;\n"
    "\tshr.u32 \t%r436, %r434, 16;\n"
    "\tand.b32  \t%r437, %r436, 1;\n"
    "\tadd.s32 \t%r438, %r434, %r437;\n"
    "\tadd.s32 \t%r439, %r438, 32767;\n"
    "\tshr.u32 \t%r440, %r439, 16;\n"
    "\tselp.b32 \t%r441, 32704, %r440, %p62;\n"
    "\tmov.b32 \t%r442, %f188;\n"
    "\tand.b32  \t%r443, %r442, 2147483647;\n"
    "\tsetp.gt.u32 \t%p63, %r443, 2139095040;\n"
    "\tshr.u32 \t%r444, %r442, 16;\n"
    "\tand.b32  \t%r445, %r444, 1;\n"
    "\tadd.s32 \t%r446, %r442, %r445;\n"
    "\tadd.s32 \t%r447, %r446, 32767;\n"
    "\tand.b32  \t%r448, %r447, -65536;\n"
    "\tselp.b32 \t%r449, 2143289344, %r448, %p63;\n"
    "\tor.b32  \t%r574, %r449, %r441;\n"
    "\tshl.b32 \t%r450, %r571, 16;\n"
    "\tmov.b32 \t%f189, %r450;\n"
    "\tmul.f32 \t%f190, %f15, %f189;\n"
    "\tshl.b32 \t%r451, %r408, 16;\n"
    "\tmov.b32 \t%f191, %r451;\n"
    "\tmul.f32 \t%f192, %f190, %f191;\n"
    "\tand.b32  \t%r452, %r571, -65536;\n"
    "\tmov.b32 \t%f193, %r452;\n"
    "\tmul.f32 \t%f194, %f15, %f193;\n"
    "\tand.b32  \t%r453, %r408, -65536;\n"
    "\tmov.b32 \t%f195, %r453;\n"
    "\tmul.f32 \t%f196, %f194, %f195;\n"
    "\tmov.b32 \t%r454, %f192;\n"
    "\tand.b32  \t%r455, %r454, 2147483647;\n"
    "\tsetp.gt.u32 \t%p64, %r455, 2139095040;\n"
    "\tshr.u32 \t%r456, %r454, 16;\n"
    "\tand.b32  \t%r457, %r456, 1;\n"
    "\tadd.s32 \t%r458, %r454, %r457;\n"
    "\tadd.s32 \t%r459, %r458, 32767;\n"
    "\tshr.u32 \t%r460, %r459, 16;\n"
    "\tselp.b32 \t%r461, 32704, %r460, %p64;\n"
    "\tmov.b32 \t%r462, %f196;\n"
    "\tand.b32  \t%r463, %r462, 2147483647;\n"
    "\tsetp.gt.u32 \t%p65, %r463, 2139095040;\n"
    "\tshr.u32 \t%r464, %r462, 16;\n"
    "\tand.b32  \t%r465, %r464, 1;\n"
    "\tadd.s32 \t%r466, %r462, %r465;\n"
    "\tadd.s32 \t%r467, %r466, 32767;\n"
    "\tand.b32  \t%r468, %r467, -65536;\n"
    "\tselp.b32 \t%r469, 2143289344, %r468, %p65;\n"
    "\tor.b32  \t%r575, %r469, %r461;\n"
    "\tshl.b32 \t%r470, %r572, 16;\n"
    "\tmov.b32 \t%f197, %r470;\n"
    "\tmul.f32 \t%f198, %f15, %f197;\n"
    "\tshl.b32 \t%r471, %r409, 16;\n"
    "\tmov.b32 \t%f199, %r471;\n"
    "\tmul.f32 \t%f200, %f198, %f199;\n"
    "\tand.b32  \t%r472, %r572, -65536;\n"
    "\tmov.b32 \t%f201, %r472;\n"
    "\tmul.f32 \t%f202, %f15, %f201;\n"
    "\tand.b32  \t%r473, %r409, -65536;\n"
    "\tmov.b32 \t%f203, %r473;\n"
    "\tmul.f32 \t%f204, %f202, %f203;\n"
    "\tmov.b32 \t%r474, %f200;\n"
    "\tand.b32  \t%r475, %r474, 2147483647;\n"
    "\tsetp.gt.u32 \t%p66, %r475, 2139095040;\n"
    "\tshr.u32 \t%r476, %r474, 16;\n"
    "\tand.b32  \t%r477, %r476, 1;\n"
    "\tadd.s32 \t%r478, %r474, %r477;\n"
    "\tadd.s32 \t%r479, %r478, 32767;\n"
    "\tshr.u32 \t%r480, %r479, 16;\n"
    "\tselp.b32 \t%r481, 32704, %r480, %p66;\n"
    "\tmov.b32 \t%r482, %f204;\n"
    "\tand.b32  \t%r483, %r482, 2147483647;\n"
    "\tsetp.gt.u32 \t%p67, %r483, 2139095040;\n"
    "\tshr.u32 \t%r484, %r482, 16;\n"
    "\tand.b32  \t%r485, %r484, 1;\n"
    "\tadd.s32 \t%r486, %r482, %r485;\n"
    "\tadd.s32 \t%r487, %r486, 32767;\n"
    "\tand.b32  \t%r488, %r487, -65536;\n"
    "\tselp.b32 \t%r489, 2143289344, %r488, %p67;\n"
    "\tor.b32  \t%r576, %r489, %r481;\n"
    "\tbra.uni \t$L__BB4_38;\n"
    "\n"
    "$L__BB4_37:\n"
    "\tshl.b32 \t%r490, %r569, 16;\n"
    "\tmov.b32 \t%f205, %r490;\n"
    "\tmul.f32 \t%f206, %f15, %f205;\n"
    "\tand.b32  \t%r491, %r569, -65536;\n"
    "\tmov.b32 \t%f207, %r491;\n"
    "\tmul.f32 \t%f208, %f15, %f207;\n"
    "\tmov.b32 \t%r492, %f206;\n"
    "\tand.b32  \t%r493, %r492, 2147483647;\n"
    "\tsetp.gt.u32 \t%p68, %r493, 2139095040;\n"
    "\tshr.u32 \t%r494, %r492, 16;\n"
    "\tand.b32  \t%r495, %r494, 1;\n"
    "\tadd.s32 \t%r496, %r492, %r495;\n"
    "\tadd.s32 \t%r497, %r496, 32767;\n"
    "\tshr.u32 \t%r498, %r497, 16;\n"
    "\tselp.b32 \t%r499, 32704, %r498, %p68;\n"
    "\tmov.b32 \t%r500, %f208;\n"
    "\tand.b32  \t%r501, %r500, 2147483647;\n"
    "\tsetp.gt.u32 \t%p69, %r501, 2139095040;\n"
    "\tshr.u32 \t%r502, %r500, 16;\n"
    "\tand.b32  \t%r503, %r502, 1;\n"
    "\tadd.s32 \t%r504, %r500, %r503;\n"
    "\tadd.s32 \t%r505, %r504, 32767;\n"
    "\tand.b32  \t%r506, %r505, -65536;\n"
    "\tselp.b32 \t%r507, 2143289344, %r506, %p69;\n"
    "\tor.b32  \t%r573, %r507, %r499;\n"
    "\tshl.b32 \t%r508, %r570, 16;\n"
    "\tmov.b32 \t%f209, %r508;\n"
    "\tmul.f32 \t%f210, %f15, %f209;\n"
    "\tand.b32  \t%r509, %r570, -65536;\n"
    "\tmov.b32 \t%f211, %r509;\n"
    "\tmul.f32 \t%f212, %f15, %f211;\n"
    "\tmov.b32 \t%r510, %f210;\n"
    "\tand.b32  \t%r511, %r510, 2147483647;\n"
    "\tsetp.gt.u32 \t%p70, %r511, 2139095040;\n"
    "\tshr.u32 \t%r512, %r510, 16;\n"
    "\tand.b32  \t%r513, %r512, 1;\n"
    "\tadd.s32 \t%r514, %r510, %r513;\n"
    "\tadd.s32 \t%r515, %r514, 32767;\n"
    "\tshr.u32 \t%r516, %r515, 16;\n"
    "\tselp.b32 \t%r517, 32704, %r516, %p70;\n"
    "\tmov.b32 \t%r518, %f212;\n"
    "\tand.b32  \t%r519, %r518, 2147483647;\n"
    "\tsetp.gt.u32 \t%p71, %r519, 2139095040;\n"
    "\tshr.u32 \t%r520, %r518, 16;\n"
    "\tand.b32  \t%r521, %r520, 1;\n"
    "\tadd.s32 \t%r522, %r518, %r521;\n"
    "\tadd.s32 \t%r523, %r522, 32767;\n"
    "\tand.b32  \t%r524, %r523, -65536;\n"
    "\tselp.b32 \t%r525, 2143289344, %r524, %p71;\n"
    "\tor.b32  \t%r574, %r525, %r517;\n"
    "\tshl.b32 \t%r526, %r571, 16;\n"
    "\tmov.b32 \t%f213, %r526;\n"
    "\tmul.f32 \t%f214, %f15, %f213;\n"
    "\tand.b32  \t%r527, %r571, -65536;\n"
    "\tmov.b32 \t%f215, %r527;\n"
    "\tmul.f32 \t%f216, %f15, %f215;\n"
    "\tmov.b32 \t%r528, %f214;\n"
    "\tand.b32  \t%r529, %r528, 2147483647;\n"
    "\tsetp.gt.u32 \t%p72, %r529, 2139095040;\n"
    "\tshr.u32 \t%r530, %r528, 16;\n"
    "\tand.b32  \t%r531, %r530, 1;\n"
    "\tadd.s32 \t%r532, %r528, %r531;\n"
    "\tadd.s32 \t%r533, %r532, 32767;\n"
    "\tshr.u32 \t%r534, %r533, 16;\n"
    "\tselp.b32 \t%r535, 32704, %r534, %p72;\n"
    "\tmov.b32 \t%r536, %f216;\n"
    "\tand.b32  \t%r537, %r536, 2147483647;\n"
    "\tsetp.gt.u32 \t%p73, %r537, 2139095040;\n"
    "\tshr.u32 \t%r538, %r536, 16;\n"
    "\tand.b32  \t%r539, %r538, 1;\n"
    "\tadd.s32 \t%r540, %r536, %r539;\n"
    "\tadd.s32 \t%r541, %r540, 32767;\n"
    "\tand.b32  \t%r542, %r541, -65536;\n"
    "\tselp.b32 \t%r543, 2143289344, %r542, %p73;\n"
    "\tor.b32  \t%r575, %r543, %r535;\n"
    "\tshl.b32 \t%r544, %r572, 16;\n"
    "\tmov.b32 \t%f217, %r544;\n"
    "\tmul.f32 \t%f218, %f15, %f217;\n"
    "\tand.b32  \t%r545, %r572, -65536;\n"
    "\tmov.b32 \t%f219, %r545;\n"
    "\tmul.f32 \t%f220, %f15, %f219;\n"
    "\tmov.b32 \t%r546, %f218;\n"
    "\tand.b32  \t%r547, %r546, 2147483647;\n"
    "\tsetp.gt.u32 \t%p74, %r547, 2139095040;\n"
    "\tshr.u32 \t%r548, %r546, 16;\n"
    "\tand.b32  \t%r549, %r548, 1;\n"
    "\tadd.s32 \t%r550, %r546, %r549;\n"
    "\tadd.s32 \t%r551, %r550, 32767;\n"
    "\tshr.u32 \t%r552, %r551, 16;\n"
    "\tselp.b32 \t%r553, 32704, %r552, %p74;\n"
    "\tmov.b32 \t%r554, %f220;\n"
    "\tand.b32  \t%r555, %r554, 2147483647;\n"
    "\tsetp.gt.u32 \t%p75, %r555, 2139095040;\n"
    "\tshr.u32 \t%r556, %r554, 16;\n"
    "\tand.b32  \t%r557, %r556, 1;\n"
    "\tadd.s32 \t%r558, %r554, %r557;\n"
    "\tadd.s32 \t%r559, %r558, 32767;\n"
    "\tand.b32  \t%r560, %r559, -65536;\n"
    "\tselp.b32 \t%r561, 2143289344, %r560, %p75;\n"
    "\tor.b32  \t%r576, %r561, %r553;\n"
    "\n"
    "$L__BB4_38:\n"
    "\tst.global.v4.u32 \t[%rd146], {%r573, %r574, %r575, %r576};\n"
    "\tadd.s64 \t%rd149, %rd149, 4096;\n"
    "\tadd.s64 \t%rd148, %rd148, 4096;\n"
    "\tadd.s64 \t%rd147, %rd147, 4096;\n"
    "\tadd.s64 \t%rd146, %rd146, 4096;\n"
    "\tadd.s64 \t%rd145, %rd145, 4096;\n"
    "\tadd.s32 \t%r568, %r568, 256;\n"
    "\tsetp.lt.u32 \t%p76, %r568, %r73;\n"
    "\t@%p76 bra \t$L__BB4_31;\n"
    "\n"
    "$L__BB4_39:\n"
    "\tret;\n"
    "\n"
    "}\n"
    "\n";

typedef struct {
    int m, n, k;
    int d_cu_dt;
    int scale_mode;
} RtFp4LtKey;

typedef struct {
    uint64_t used;
    RtFp4LtKey key;
    RtLtOp op;
    RtLtLayout la, lb, lc;
    RtLtAlgo algo, no_ws_algo;
    size_t ws_bytes;
    bool valid, has_no_ws, tuned;
} RtFp4LtEntry;

typedef struct {
    bool initialized;
    bool has_hw_fp4;
    bool ptx_failed; /* PTX module load or kernel lookup failed once: do not retry cuModuleLoadDataEx on every call */
    int cc_major, cc_minor;
    size_t lt_version;
    CUmodule mod;
    CUfunction fn_gemv_m1_fast;
    CUfunction fn_swizzle_e4m3;
    CUfunction fn_mxfp4_to_nv_sf;
    CUfunction fn_quant_nvfp4;
    CUfunction fn_rmsnorm_wide_bf16;
    RtLtPreference pref, no_ws_pref;
    CUdeviceptr ws_eager;
    CUdeviceptr ws_graph;
    CUevent ev_start, ev_stop;
    uint64_t clock;
    RtFp4LtEntry cache[RT_FP4_LT_CACHE_SIZE];
} RtFp4LtState;

static inline uint64_t rt_fp4_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static inline void rt_fp4_entry_destroy(struct RtCublasLt *lt, RtFp4LtEntry *e) {
    if (!lt || !e) return;
    if (e->la) lt->layout_destroy(e->la);
    if (e->lb) lt->layout_destroy(e->lb);
    if (e->lc) lt->layout_destroy(e->lc);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

static inline void rt_fp4_lt_shutdown(void *vst) {
    RtState *st = (RtState *)vst;
    if (!st || !st->fp4_lt_state) return;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (st->cublaslt && st->cublaslt->handle) {
        for (int i = 0; i < RT_FP4_LT_CACHE_SIZE; ++i)
            rt_fp4_entry_destroy(st->cublaslt, &fs->cache[i]);
        if (fs->pref) { st->cublaslt->pref_destroy(fs->pref); fs->pref = NULL; }
        if (fs->no_ws_pref) { st->cublaslt->pref_destroy(fs->no_ws_pref); fs->no_ws_pref = NULL; }
    }
    if (st->cu.loaded) {
        if (fs->ws_eager && st->cu.cuMemFree_v2) { (void)st->cu.cuMemFree_v2(fs->ws_eager); fs->ws_eager = 0; }
        if (fs->ws_graph && st->cu.cuMemFree_v2) { (void)st->cu.cuMemFree_v2(fs->ws_graph); fs->ws_graph = 0; }
        if (fs->ev_start && st->cu.cuEventDestroy_v2) { (void)st->cu.cuEventDestroy_v2(fs->ev_start); fs->ev_start = NULL; }
        if (fs->ev_stop && st->cu.cuEventDestroy_v2) { (void)st->cu.cuEventDestroy_v2(fs->ev_stop); fs->ev_stop = NULL; }
        if (fs->mod && st->cu.cuModuleUnload) { (void)st->cu.cuModuleUnload(fs->mod); fs->mod = NULL; }
    }
    free(fs);
    st->fp4_lt_state = NULL;
}

static inline bool rt_fp4_lt_ensure_ptx(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FP4 Blackwell kernels require a physical CUDA device");
        return false;
    }
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (fs && fs->mod) return true;
    if (fs && fs->ptx_failed) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4 PTX module is unavailable (an earlier load failed)");
        return false;
    }
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "call FP4_LT_PREPARE before CUDA Graph capture");
        return false;
    }
    int maj = 0, min_cc = 0;
    if (!st->cu.cuDeviceGetAttribute ||
        st->cu.cuDeviceGetAttribute(&maj, 75, st->cu.dev) != CUDA_SUCCESS || maj < 8) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FP4 kernels require sm_80 or newer");
        return false;
    }
    (void)st->cu.cuDeviceGetAttribute(&min_cc, 76, st->cu.dev);
    if (!fs) {
        fs = (RtFp4LtState *)calloc(1, sizeof(*fs));
        if (!fs) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "FP4 state host OOM");
            return false;
        }
        st->fp4_lt_state = fs;
        st->fp4_lt_teardown = rt_fp4_lt_shutdown;
    }
    fs->cc_major = maj;
    fs->cc_minor = min_cc;
    CUmodule mod = NULL;
    CUresult cr = st->cu.cuModuleLoadDataEx(&mod, RT_FP4_BLACKWELL_PTX, 0, NULL, NULL);
    if (cr != CUDA_SUCCESS || !mod) {
        fs->ptx_failed = true;
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4 PTX load failed: %d", (int)cr);
        return false;
    }
    if (st->cu.cuModuleGetFunction(&fs->fn_gemv_m1_fast, mod, "alien_nvfp4_gemv_m1_fast") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_swizzle_e4m3, mod, "alien_fp4_swizzle_e4m3") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_mxfp4_to_nv_sf, mod, "alien_fp4_mxfp4_to_nv_sf") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_quant_nvfp4, mod, "alien_fp4_quant_nvfp4") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&fs->fn_rmsnorm_wide_bf16, mod, "alien_rmsnorm_wide_bf16") != CUDA_SUCCESS) {
        (void)st->cu.cuModuleUnload(mod);
        fs->ptx_failed = true;
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4 PTX kernel lookup failed");
        return false;
    }
    fs->mod = mod;
    return true;
}

static inline bool rt_fp4_lt_ensure_init(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return false;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (fs->initialized) return true;
    if (st->cu.is_capturing) {
        strcpy(errcode, "ERR_CAPTURE");
        snprintf(errbuf, errsz, "call FP4_LT_PREPARE before CUDA Graph capture");
        return false;
    }
    if (!st->cublaslt) {
        char eb[256] = {0};
        (void)rt_cublaslt_init(st, eb, sizeof(eb));
    }
    if (!st->cublaslt || !st->cublaslt->handle) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FP4_LT_GEMM requires libcublasLt (CUDA 12.8+)");
        return false;
    }
    struct RtCublasLt *lt = st->cublaslt;
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    fs->lt_version = fn_ver ? fn_ver() : 0;
    fs->has_hw_fp4 = (fs->cc_major >= 10) && (fs->lt_version >= 120800u);
    const uint64_t ws_max = RT_FP4_LT_WORKSPACE_BYTES, ws_zero = 0;
    /* Retry-safe preference creation (L3: never leak descriptors across failed retries). */
    if (!fs->pref) {
        if (lt->pref_create(&fs->pref) != CUBLAS_STATUS_SUCCESS ||
            lt->pref_set(fs->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_max, sizeof(ws_max)) != CUBLAS_STATUS_SUCCESS) {
            if (fs->pref) { lt->pref_destroy(fs->pref); fs->pref = NULL; }
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "FP4 cuBLASLt preference creation failed");
            return false;
        }
    }
    if (!fs->no_ws_pref) {
        if (lt->pref_create(&fs->no_ws_pref) != CUBLAS_STATUS_SUCCESS ||
            lt->pref_set(fs->no_ws_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_zero, sizeof(ws_zero)) != CUBLAS_STATUS_SUCCESS) {
            if (fs->no_ws_pref) { lt->pref_destroy(fs->no_ws_pref); fs->no_ws_pref = NULL; }
            strcpy(errcode, "ERR_CUDA");
            snprintf(errbuf, errsz, "FP4 cuBLASLt no-workspace preference creation failed");
            return false;
        }
    }
    if (fs->has_hw_fp4) {
        if (!fs->ws_eager && st->cu.cuMemAlloc_v2(&fs->ws_eager, RT_FP4_LT_WORKSPACE_BYTES) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "FP4 eager workspace alloc failed");
            return false;
        }
        if (!fs->ws_graph && st->cu.cuMemAlloc_v2(&fs->ws_graph, RT_FP4_LT_WORKSPACE_BYTES) != CUDA_SUCCESS) {
            strcpy(errcode, "ERR_OOM");
            snprintf(errbuf, errsz, "FP4 graph workspace alloc failed");
            return false;
        }
        if (st->cu.cuEventCreate && st->cu.cuEventElapsedTime) {
            if (!fs->ev_start) (void)st->cu.cuEventCreate(&fs->ev_start, 0);
            if (!fs->ev_stop) (void)st->cu.cuEventCreate(&fs->ev_stop, 0);
        }
    }
    fs->initialized = true;
    return true;
}

/* Wide BF16 RMSNorm (+ optional fused residual add) for frontier hidden widths D in (8192, 65536]. */
static bool rt_fp4_rmsnorm_wide_bf16(RtState *st, CUdeviceptr px, CUdeviceptr pr, CUdeviceptr pw,
                                     CUdeviceptr pxs, CUdeviceptr py, int M, int D, float eps,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return false;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    uint32_t ud = (uint32_t)D;
    void *params[] = {&px, &pr, &pw, &pxs, &py, &ud, &eps};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_rmsnorm_wide_bf16, (unsigned)M, 1u, 1u, 256u, 1u, 1u,
                                        0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "alien_rmsnorm_wide_bf16 launch failed: %d", (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

/* Fast 4-rows/warp HBM3e NVFP4 M=1 GEMV hook (called by rt_nvfp4_matmul for unswizzled legacy W). */
static inline int rt_fp4_try_gemv_m1_fast(RtState *st, CUdeviceptr px, CUdeviceptr pw, CUdeviceptr ps1,
                                          CUdeviceptr ps2, CUdeviceptr pr, CUdeviceptr po,
                                          uint32_t N, uint32_t K, char *errcode, char *errbuf, size_t errsz) {
    const char *dis = getenv("ALIEN_ML_NVFP4_FAST_GEMV");
    if (dis && strcmp(dis, "0") == 0) return 0;
    if ((K & 31u) != 0u || (px & 15ULL) != 0ULL || (pw & 15ULL) != 0ULL || (ps1 & 1ULL) != 0ULL) return 0;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (!fs || !fs->fn_gemv_m1_fast) {
        if (st->cu.is_capturing) return 0;
        char ec[64] = {0}, eb[256] = {0};
        if (!rt_fp4_lt_ensure_ptx(st, ec, eb, sizeof(eb))) return 0;
        fs = (RtFp4LtState *)st->fp4_lt_state;
    }
    unsigned gx = (unsigned)(((uint64_t)N + 3ULL) / 4ULL);
    void *params[] = {&px, &pw, &ps1, &ps2, &pr, &po, &N, &K};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_gemv_m1_fast, gx, 1u, 1u, 128u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "alien_nvfp4_gemv_m1_fast launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline bool rt_fp4_slot_overlap(const RtSlot *a, const RtSlot *b) {
    if (!a || !b) return false;
    if (a == b) return true;
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    size_t as = a->nbytes ? a->nbytes : a->alloc_bytes;
    size_t bs = b->nbytes ? b->nbytes : b->alloc_bytes;
    uint64_t a1 = a0 + (uint64_t)as, b1 = b0 + (uint64_t)bs;
    if (a1 < a0) a1 = UINT64_MAX;
    if (b1 < b0) b1 = UINT64_MAX;
    return a0 < b1 && b0 < a1;
}

static inline RtFp4LtEntry *rt_fp4_lt_lookup_or_prepare(RtState *st, RtFp4LtState *fs, const RtFp4LtKey *key,
                                                        CUdeviceptr pa, CUdeviceptr pb, CUdeviceptr psa,
                                                        CUdeviceptr psb, float alpha) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFp4LtEntry *lru = &fs->cache[0];
    for (int i = 0; i < RT_FP4_LT_CACHE_SIZE; ++i) {
        RtFp4LtEntry *e = &fs->cache[i];
        if (e->used && e->key.m == key->m && e->key.n == key->n && e->key.k == key->k &&
            e->key.d_cu_dt == key->d_cu_dt && e->key.scale_mode == key->scale_mode) {
            e->used = ++fs->clock;
            return e;
        }
        if (e->used < lru->used) lru = e;
    }
    if (st->cu.is_capturing) return NULL;
    rt_fp4_entry_destroy(lt, lru);

    RtFp4LtEntry f = {.key = *key};
    int32_t tr_t = CUBLAS_OP_T, tr_n = CUBLAS_OP_N, sm = key->scale_mode;
    const void *p_sb = (const void *)(uintptr_t)psb;
    const void *p_sa = (const void *)(uintptr_t)psa;
    bool ok = lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, RT_LT_DESC_TRANSA, &tr_t, sizeof(tr_t)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, RT_LT_DESC_TRANSB, &tr_n, sizeof(tr_n)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_MODE, &sm, sizeof(sm)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_MODE, &sm, sizeof(sm)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_POINTER, &p_sb, sizeof(p_sb)) == CUBLAS_STATUS_SUCCESS &&
              lt->op_set(f.op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_POINTER, &p_sa, sizeof(p_sa)) == CUBLAS_STATUS_SUCCESS &&
              lt->layout_create(&f.la, RT_FP4_CUDA_R_4F_E2M1, (uint64_t)key->k, (uint64_t)key->n, key->k) == CUBLAS_STATUS_SUCCESS &&
              lt->layout_create(&f.lb, RT_FP4_CUDA_R_4F_E2M1, (uint64_t)key->k, (uint64_t)key->m, key->k) == CUBLAS_STATUS_SUCCESS &&
              lt->layout_create(&f.lc, (cudaDataType_t)key->d_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) == CUBLAS_STATUS_SUCCESS;

    bool found = false;
    RtLtHeuristic hs[RT_FP4_LT_HEUR_MAX];
    int cnt = 0;
    if (ok && lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.lc,
                            fs->pref, RT_FP4_LT_HEUR_MAX, hs, &cnt) == CUBLAS_STATUS_SUCCESS && cnt > 0) {
        int best_i = -1;
        for (int i = 0; i < cnt; ++i) {
            if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_FP4_LT_WORKSPACE_BYTES) {
                if (best_i < 0) best_i = i;
                if (!f.has_no_ws && hs[i].workspace_size == 0) {
                    f.no_ws_algo = hs[i].algo;
                    f.has_no_ws = true;
                }
            }
        }
        /* Empirically autotune into a temporary scratch output buffer (L3: NEVER clobber caller's live D,
         * and NEVER tune during CUDA Graph capture). */
        if (best_i >= 0 && cnt > 1 && !st->cu.is_capturing && fs->ev_start && fs->ev_stop &&
            st->cu.cuEventRecord && st->cu.cuEventSynchronize && st->cu.cuEventElapsedTime) {
            size_t elem_b = (key->d_cu_dt == (int)CUDA_R_32F) ? 4u : 2u;
            size_t tune_bytes = (size_t)key->m * (size_t)key->n * elem_b;
            CUdeviceptr tune_d = 0;
            if (tune_bytes > 0 && tune_bytes <= ((size_t)1024 * 1024 * 1024) &&
                st->cu.cuMemAlloc_v2(&tune_d, tune_bytes) == CUDA_SUCCESS && tune_d) {
                uint64_t deadline = rt_fp4_now_ns() + RT_FP4_LT_TUNE_BUDGET_NS;
                float best_ms = 1e30f;
                float zero_beta = 0.0f;
                for (int i = 0; i < cnt; ++i) {
                    if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > RT_FP4_LT_WORKSPACE_BYTES) continue;
                    if (i > 0 && rt_fp4_now_ns() > deadline) break;
                    void *ws = hs[i].workspace_size ? (void *)(uintptr_t)fs->ws_eager : NULL;
                    bool ok_c = true;
                    for (int w = 0; w < 2; ++w) {
                        if (lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                       (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                       (const void *)(uintptr_t)tune_d, f.lc,
                                       (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                       st->cu.stream) != CUBLAS_STATUS_SUCCESS) { ok_c = false; break; }
                    }
                    if (!ok_c) continue;
                    float ms_s[5];
                    for (int s = 0; s < 5; ++s) {
                        if (st->cu.cuEventRecord(fs->ev_start, st->cu.stream) != CUDA_SUCCESS ||
                            lt->matmul(lt->handle, f.op, &alpha, (const void *)(uintptr_t)pb, f.la,
                                       (const void *)(uintptr_t)pa, f.lb, &zero_beta,
                                       (const void *)(uintptr_t)tune_d, f.lc,
                                       (void *)(uintptr_t)tune_d, f.lc, &hs[i].algo, ws, hs[i].workspace_size,
                                       st->cu.stream) != CUBLAS_STATUS_SUCCESS ||
                            st->cu.cuEventRecord(fs->ev_stop, st->cu.stream) != CUDA_SUCCESS ||
                            st->cu.cuEventSynchronize(fs->ev_stop) != CUDA_SUCCESS ||
                            st->cu.cuEventElapsedTime(&ms_s[s], fs->ev_start, fs->ev_stop) != CUDA_SUCCESS) {
                            ok_c = false; break;
                        }
                    }
                    if (!ok_c) continue;
                    for (int a = 1; a < 5; ++a) {
                        float v = ms_s[a]; int b = a - 1;
                        while (b >= 0 && ms_s[b] > v) { ms_s[b + 1] = ms_s[b]; --b; }
                        ms_s[b + 1] = v;
                    }
                    if (ms_s[2] > 0.0f && ms_s[2] < best_ms) { best_ms = ms_s[2]; best_i = i; }
                }
                (void)st->cu.cuStreamSynchronize(st->cu.stream);
                (void)st->cu.cuMemFree_v2(tune_d);
                f.tuned = true;
            }
        }
        if (best_i >= 0) {
            f.algo = hs[best_i].algo;
            f.ws_bytes = hs[best_i].workspace_size;
            found = true;
        }
    }
    if (ok && !f.has_no_ws) {
        RtLtHeuristic h0;
        int c0 = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.lc, fs->no_ws_pref, 1, &h0, &c0) == CUBLAS_STATUS_SUCCESS &&
            c0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {
            f.no_ws_algo = h0.algo;
            f.has_no_ws = true;
            if (!found) { f.algo = h0.algo; f.ws_bytes = 0; found = true; }
        }
    }
    if (!found) {
        rt_fp4_entry_destroy(lt, &f);
        f.key = *key;
        f.valid = false;
    } else {
        f.valid = true;
    }
    f.used = ++fs->clock;
    *lru = f;
    return lru;
}

static inline int rt_fp4_lt_gemm_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* mode a b sa sb c|0 d M N K alpha beta */
    bool is_nv = strcmp(a[0], "nvfp4") == 0;
    bool is_mx = strcmp(a[0], "mxfp4") == 0;
    if (!is_nv && !is_mx) {
        strcpy(errcode, "ERR_PARSE");
        snprintf(errbuf, errsz, "FP4_LT_GEMM mode must be nvfp4 or mxfp4");
        return -1;
    }
    uint64_t ha = 0, hb = 0, hsa = 0, hsb = 0, hc = 0, hd = 0;
    int M = 0, N = 0, K = 0;
    double al_d = 1.0, be_d = 0.0;
    if (!rt_parse_u64(a[1], &ha) || !rt_parse_u64(a[2], &hb) || !rt_parse_u64(a[3], &hsa) ||
        !rt_parse_u64(a[4], &hsb) || !rt_parse_u64(a[5], &hc) || !rt_parse_u64(a[6], &hd) ||
        !rt_parse_int(a[7], &M) || !rt_parse_int(a[8], &N) || !rt_parse_int(a[9], &K) ||
        !rt_parse_f64_str(a[10], &al_d) || !rt_parse_f64_str(a[11], &be_d) ||
        !isfinite(al_d) || !isfinite(be_d) || !isfinite((float)al_d) || !isfinite((float)be_d) ||
        M < 1 || M > INT_MAX - 15 || N < 16 || K < 32 || (N & 15) != 0 || (K & 31) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: bad args/dims (need M>=1, N%%16==0, K%%32==0, finite f32 alpha/beta)");
        return -1;
    }
    /* H3: Support M >= 1 on Blackwell tcgen05 via zero-copy M_exec = ceil16(M) when caller allocates
     * ceil16(M) rows for A/D(/C); FP4 E2M1 has no NaN/Inf patterns and SFA rows >= M are zero-padded. */
    int M_exec = (int)(((uint64_t)M + 15ULL) & ~15ULL);
    uint64_t a_need = 0, b_need = 0, d_need = 0, sfa_need = 0, sfb_need = 0;
    uint64_t pad_m = ((uint64_t)M_exec + 127ULL) & ~127ULL;
    uint64_t pad_n = ((uint64_t)N + 127ULL) & ~127ULL;
    uint64_t pad_k16 = (((uint64_t)(K >> 4)) + 3ULL) & ~3ULL;
    if (__builtin_mul_overflow((uint64_t)M_exec, (uint64_t)(K >> 1), &a_need) ||
        __builtin_mul_overflow((uint64_t)N, (uint64_t)(K >> 1), &b_need) ||
        __builtin_mul_overflow((uint64_t)M_exec, (uint64_t)N, &d_need) ||
        __builtin_mul_overflow(pad_m, pad_k16, &sfa_need) ||
        __builtin_mul_overflow(pad_n, pad_k16, &sfb_need)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: shape overflow");
        return -1;
    }
    if (!rt_fp4_lt_ensure_init(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    if (!fs->has_hw_fp4) {
        strcpy(errcode, "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FP4_LT_GEMM requires Blackwell (sm_100+) and cuBLASLt >= 12.8");
        return -1;
    }
    RtSlot *sa = rt_lookup_handle(st, ha), *sb = rt_lookup_handle(st, hb);
    RtSlot *sfa = rt_lookup_handle(st, hsa), *sfb = rt_lookup_handle(st, hsb);
    RtSlot *sd = rt_lookup_handle(st, hd);
    RtSlot *sc = hc ? rt_lookup_handle(st, hc) : NULL;
    if (!sa || !sb || !sfa || !sfb || !sd || (hc && !sc) ||
        !sa->is_cuda || !sb->is_cuda || !sfa->is_cuda || !sfb->is_cuda || !sd->is_cuda || (sc && !sc->is_cuda) ||
        sa->dtype != DT_U8 || sb->dtype != DT_U8 || sfa->dtype != DT_U8 || sfb->dtype != DT_U8 ||
        (sd->dtype != DT_BF16 && sd->dtype != DT_F32) || (sc && sc->dtype != sd->dtype)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: bad slot handles or dtypes");
        return -1;
    }
    if (be_d != 0.0 && !sc) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: beta != 0 requires non-zero C handle");
        return -1;
    }
    if ((uint64_t)sa->numel < a_need || (uint64_t)sb->numel < b_need ||
        (uint64_t)sfa->numel < sfa_need || (uint64_t)sfb->numel < sfb_need ||
        (uint64_t)sd->numel < d_need || (sc && (uint64_t)sc->numel < d_need) ||
        ((uint64_t)sa->dev_ptr & 15ULL) || ((uint64_t)sb->dev_ptr & 15ULL) ||
        ((uint64_t)sfa->dev_ptr & 15ULL) || ((uint64_t)sfb->dev_ptr & 15ULL) ||
        ((uint64_t)sd->dev_ptr & 15ULL) || (sc && ((uint64_t)sc->dev_ptr & 15ULL)) ||
        rt_fp4_slot_overlap(sd, sa) || rt_fp4_slot_overlap(sd, sb) ||
        rt_fp4_slot_overlap(sd, sfa) || rt_fp4_slot_overlap(sd, sfb) ||
        (sc && sc != sd && rt_fp4_slot_overlap(sd, sc))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: slot size (need ceil16(M) rows), alignment or alias violation");
        return -1;
    }
    int scale_mode = RT_FP4_LT_SCALE_VEC16_UE4M3;
    int d_cu_dt = (sd->dtype == DT_BF16) ? (int)CUDA_R_16BF : (int)CUDA_R_32F;
    RtFp4LtKey key = {.m = M_exec, .n = N, .k = K, .d_cu_dt = d_cu_dt, .scale_mode = scale_mode};
    float alpha = (float)al_d, beta = (float)be_d;
    CUdeviceptr pc_ptr = sc ? sc->dev_ptr : sd->dev_ptr;
    RtFp4LtEntry *e = rt_fp4_lt_lookup_or_prepare(st, fs, &key, sa->dev_ptr, sb->dev_ptr,
                                                  sfa->dev_ptr, sfb->dev_ptr, alpha);
    if (!e || !e->valid) {
        strcpy(errcode, st->cu.is_capturing ? "ERR_CAPTURE" : "ERR_UNSUPPORTED");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: no cuBLASLt FP4 heuristic for %dx%dx%d", M_exec, N, K);
        return -1;
    }
    struct RtCublasLt *lt = st->cublaslt;
    const void *p_sb = (const void *)(uintptr_t)sfb->dev_ptr;
    const void *p_sa = (const void *)(uintptr_t)sfa->dev_ptr;
    if (lt->op_set(e->op, (RtLtOpAttr)RT_FP4_DESC_A_SCALE_POINTER, &p_sb, sizeof(p_sb)) != CUBLAS_STATUS_SUCCESS ||
        lt->op_set(e->op, (RtLtOpAttr)RT_FP4_DESC_B_SCALE_POINTER, &p_sa, sizeof(p_sa)) != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4_LT_GEMM: failed binding scale pointers");
        return -1;
    }
    const RtLtAlgo *algo = &e->algo;
    size_t ws_bytes = e->ws_bytes;
    void *ws = NULL;
    if (ws_bytes > 0) {
        if (st->cu.is_capturing) {
            if (fs->ws_graph) ws = (void *)(uintptr_t)fs->ws_graph;
            else if (e->has_no_ws) { algo = &e->no_ws_algo; ws_bytes = 0; }
            else {
                rt_cgraph_mark_failed(st);
                strcpy(errcode, "ERR_CAPTURE");
                snprintf(errbuf, errsz, "FP4_LT_GEMM: no capture workspace");
                return -1;
            }
        } else {
            ws = (void *)(uintptr_t)fs->ws_eager;
        }
    }
    cublasStatus_t cs = lt->matmul(lt->handle, e->op, &alpha, (const void *)(uintptr_t)sb->dev_ptr, e->la,
                                   (const void *)(uintptr_t)sa->dev_ptr, e->lb, &beta,
                                   (const void *)(uintptr_t)pc_ptr, e->lc, (void *)(uintptr_t)sd->dev_ptr, e->lc,
                                   algo, ws, ws_bytes, st->cu.stream);
    if (cs != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4_LT_GEMM cublasLtMatmul failed: status=%d", (int)cs);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

static inline int rt_fp4_swizzle_sf_verb(RtState *st, char **a, int narg, char *errcode, char *errbuf, size_t errsz) {
    /* mode sf_in sf_out rows K [exp_shift] */
    bool is_nv = strcmp(a[0], "nvfp4") == 0;
    bool is_mx = strcmp(a[0], "mxfp4") == 0;
    uint64_t hi = 0, ho = 0;
    int rows = 0, K = 0, exp_shift = 0;
    if ((!is_nv && !is_mx) || !rt_parse_u64(a[1], &hi) || !rt_parse_u64(a[2], &ho) ||
        !rt_parse_int(a[3], &rows) || !rt_parse_int(a[4], &K) ||
        (narg == 6 && !rt_parse_int(a[5], &exp_shift)) ||
        rows < 1 || K < 32 || (K & 31) != 0 || exp_shift < -127 || exp_shift > 127) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_SWIZZLE_SF expects mode sf_in sf_out rows K [exp_shift in -127..127]");
        return -1;
    }
    uint64_t cols_nv64 = (uint64_t)(K >> 4);
    uint64_t in_cols64 = is_nv ? cols_nv64 : (uint64_t)(K >> 5);
    uint64_t pad_r64 = ((uint64_t)rows + 127ULL) & ~127ULL;
    uint64_t pad_c64 = (cols_nv64 + 3ULL) & ~3ULL;
    uint64_t in_need = 0, out_need = 0;
    if (pad_r64 > UINT32_MAX || pad_c64 > UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)rows, in_cols64, &in_need) ||
        __builtin_mul_overflow(pad_r64, pad_c64, &out_need) ||
        out_need > UINT64_MAX - 255ULL || ((out_need + 255ULL) / 256ULL) > 0x7fffffffULL) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_SWIZZLE_SF: shape/grid overflow");
        return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *si = rt_lookup_handle(st, hi), *so = rt_lookup_handle(st, ho);
    uint32_t cols_nv = (uint32_t)cols_nv64;
    uint32_t pad_r = (uint32_t)pad_r64;
    uint32_t pad_c = (uint32_t)pad_c64;
    if (!si || !so || !si->is_cuda || !so->is_cuda || si->dtype != DT_U8 || so->dtype != DT_U8 ||
        (uint64_t)si->numel < in_need || (uint64_t)so->numel < out_need || rt_fp4_slot_overlap(si, so)) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_SWIZZLE_SF: bad slot dtype, size or alias");
        return -1;
    }
    CUdeviceptr pi = si->dev_ptr, po = so->dev_ptr;
    uint32_t ur = (uint32_t)rows;
    unsigned gx = (unsigned)((out_need + 255ULL) / 256ULL);
    CUresult cr;
    if (is_nv) {
        void *params[] = {&pi, &po, &ur, &cols_nv, &pad_r, &pad_c};
        cr = st->cu.cuLaunchKernel(fs->fn_swizzle_e4m3, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    } else {
        void *params[] = {&pi, &po, &ur, &cols_nv, &pad_r, &pad_c, &exp_shift};
        cr = st->cu.cuLaunchKernel(fs->fn_mxfp4_to_nv_sf, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    }
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4_SWIZZLE_SF launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_quant_nvfp4_verb(RtState *st, char **a, char *errcode, char *errbuf, size_t errsz) {
    /* x q sf_swiz s2|0 M K (L7: K >= 32 and K % 32 == 0, consistent with FP4_SWIZZLE_SF & FP4_LT_GEMM). */
    uint64_t hx = 0, hq = 0, hsf = 0, hs2 = 0;
    int M = 0, K = 0;
    if (!rt_parse_u64(a[0], &hx) || !rt_parse_u64(a[1], &hq) || !rt_parse_u64(a[2], &hsf) ||
        !rt_parse_u64(a[3], &hs2) || !rt_parse_int(a[4], &M) || !rt_parse_int(a[5], &K) ||
        M < 1 || K < 32 || (K & 31) != 0) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_QUANT_NVFP4 expects x q sf_swiz s2|0 M K (M>=1, K%%32==0)");
        return -1;
    }
    uint64_t pad_m64 = ((uint64_t)M + 127ULL) & ~127ULL;
    uint64_t pad_c64 = (((uint64_t)(K >> 4)) + 3ULL) & ~3ULL;
    uint64_t x_need = 0, q_need = 0, sf_need = 0;
    if (pad_m64 > UINT32_MAX || pad_c64 > UINT32_MAX ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)K, &x_need) ||
        __builtin_mul_overflow((uint64_t)M, (uint64_t)(K >> 1), &q_need) ||
        __builtin_mul_overflow(pad_m64, pad_c64, &sf_need) ||
        sf_need > UINT64_MAX - 255ULL || ((sf_need + 255ULL) / 256ULL) > 0x7fffffffULL) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_QUANT_NVFP4: shape/grid overflow");
        return -1;
    }
    if (!rt_fp4_lt_ensure_ptx(st, errcode, errbuf, errsz)) return -1;
    RtFp4LtState *fs = (RtFp4LtState *)st->fp4_lt_state;
    RtSlot *sx = rt_lookup_handle(st, hx), *sq = rt_lookup_handle(st, hq), *ssf = rt_lookup_handle(st, hsf);
    RtSlot *ss2 = hs2 ? rt_lookup_handle(st, hs2) : NULL;
    uint32_t pad_m = (uint32_t)pad_m64;
    uint32_t pad_c = (uint32_t)pad_c64;
    if (!sx || !sq || !ssf || (hs2 && !ss2) ||
        !sx->is_cuda || !sq->is_cuda || !ssf->is_cuda || (ss2 && !ss2->is_cuda) ||
        sx->dtype != DT_BF16 || sq->dtype != DT_U8 || ssf->dtype != DT_U8 || (ss2 && ss2->dtype != DT_F32) ||
        (uint64_t)sx->numel < x_need || (uint64_t)sq->numel < q_need || (uint64_t)ssf->numel < sf_need ||
        (ss2 && ss2->numel < 1) || ((uint64_t)sx->dev_ptr & 15ULL) || ((uint64_t)sq->dev_ptr & 7ULL) ||
        (ss2 && ((uint64_t)ss2->dev_ptr & 3ULL)) ||
        rt_fp4_slot_overlap(sq, sx) || rt_fp4_slot_overlap(ssf, sx) || rt_fp4_slot_overlap(sq, ssf) ||
        (ss2 && (rt_fp4_slot_overlap(sq, ss2) || rt_fp4_slot_overlap(ssf, ss2)))) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "FP4_QUANT_NVFP4: bad slot dtype, size, align or alias");
        return -1;
    }
    CUdeviceptr px = sx->dev_ptr, pq = sq->dev_ptr, psf = ssf->dev_ptr, ps2 = ss2 ? ss2->dev_ptr : 0;
    uint32_t um = (uint32_t)M, uk = (uint32_t)K;
    unsigned gx = (unsigned)((sf_need + 255ULL) / 256ULL);
    void *params[] = {&px, &pq, &psf, &ps2, &um, &uk, &pad_m, &pad_c};
    CUresult cr = st->cu.cuLaunchKernel(fs->fn_quant_nvfp4, gx, 1u, 1u, 256u, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "FP4_QUANT_NVFP4 launch failed: %d", (int)cr);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_fp4_lt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "FP4_LT_PREPARE") == 0) {
        if (ntoks != 3) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_LT_PREPARE takes 0 args"); return -1; }
        return rt_fp4_lt_ensure_init(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "FP4_LT_GEMM") == 0) {
        if (ntoks != 15) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_LT_GEMM takes 12 args"); return -1; }
        return rt_fp4_lt_gemm_verb(st, toks + 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "FP4_SWIZZLE_SF") == 0) {
        if (ntoks != 8 && ntoks != 9) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_SWIZZLE_SF takes 5 or 6 args"); return -1; }
        return rt_fp4_swizzle_sf_verb(st, toks + 3, ntoks - 3, errcode, errbuf, errsz);
    }
    if (strcmp(verb, "FP4_QUANT_NVFP4") == 0) {
        if (ntoks != 9) { strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "FP4_QUANT_NVFP4 takes 6 args"); return -1; }
        return rt_fp4_quant_nvfp4_verb(st, toks + 3, errcode, errbuf, errsz);
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUBLASLT_FP4_H */
