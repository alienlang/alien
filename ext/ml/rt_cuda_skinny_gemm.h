#ifndef ALIEN_ML_RT_CUDA_SKINNY_GEMM_H
#define ALIEN_ML_RT_CUDA_SKINNY_GEMM_H

#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Skinny-M GEMM, two-pass argmax and FP32 prefill plan cache for the XFORM verbs
 * (rt_cuda_xform_ops.h routes into this header; sm_80 / sm_90, 0 spills, 0 stack).
 *
 *   rt_sk_argmax       XFORM_ARGMAX over [N, V]: pass 1 reduces C chunks of each row on C blocks,
 *                      pass 2 folds the C (value, index) pairs per row. NaN-first / larger value /
 *                      lowest index is a strict total order, so the ids are bit-identical to the
 *                      one-block kernel for every input (ties and NaNs included).
 *   rt_sk_gemm         XFORM_GEMM / CUDA_BF16_GEMV for 2 <= M <= 8 (packed rows, alpha 1, beta 0):
 *                      BF16 inputs on mma.sync m16n8k16 with FP32 accumulation (BF16 or F32 output),
 *                      FP32 inputs on strict IEEE fma.rn.f32 (never TF32). Each weight byte is read
 *                      once for all M rows with 16-byte loads; narrow outputs split K over CTAs and
 *                      fold the partials in a fixed order (deterministic, run-to-run identical).
 *   rt_sk_prefill      FP32 / BF16 XFORM_GEMM with M > 8 (prefill): a hot eager call of a shape times
 *                      classic cuBLAS and every cuBLASLt CUBLAS_COMPUTE_32F heuristic candidate of the
 *                      column-major TN and row-major NT formulations from a cold L2, then pins the
 *                      fastest (captures only replay a cached plan; FP32 compute, never TF32).
 *                      Opt-in ALIEN_ML_STATIC_WEIGHTS=1 (weights never written in place after first use)
 *                      also times an NN GEMM on a K-major copy of each FP32 weight, kept per slot
 *                      generation and released once the slot is freed and no graph is live.
 *
 * Every launch is stream-ordered and allocation-free under CUDA Graph capture. Scratch (argmax
 * partials, split-K partials and self-resetting arrival counters) is owned by one stream (eager)
 * or by one captured graph (a spare buffer claimed at capture and recycled after CGRAPH_FREE), so
 * concurrent graphs and streams never share it. Without scratch the kernels run unsplit or the
 * caller keeps its previous kernel, so every path stays correct.
 *
 * RT_CUDA_SKINNY_PTX is generated from the CUDA C reference below (nvcc 12.8 -arch=sm_80 -ptx -O3,
 * ".version" pinned to 7.4 for the L2::256B prefetch qualifier; verified with ptxas 12.8 and
 * 13.x -arch=sm_80 -v and -arch=sm_90 -v: 0 bytes stack, 0 bytes spill for every entry).
 * ------------------------------------------------------------------------- */

/* CUDA C reference source of RT_CUDA_SKINNY_PTX:

// Alien-ML skinny-M GEMM + two-pass argmax kernel pack (CUDA C reference for RT_CUDA_SKINNY_PTX).
// Regenerate: nvcc -arch=sm_80 -ptx -O3 skinny.cu, then pin ".version 7.4" (L2::256B prefetch hints).
// All kernels: extern "C", allocation-free, no host sync, CUDA-Graph capturable.

typedef unsigned int u32;
typedef unsigned long long u64;

#define SK_INF __int_as_float(0x7f800000)

// ---------------------------------------------------------------------------
// 1. Two-pass greedy argmax (torch.argmax order: NaN first, then larger value, ties -> lower index).
//    The order is a strict total order on (value, index) pairs, so any reduction tree returns the
//    same pair as the single-block kernel: the result is bit-identical by construction.
// ---------------------------------------------------------------------------
__device__ __forceinline__ bool sk_am_better(float v, int i, float bv, int bi) {
    bool vn = v != v, bn = bv != bv;
    if (vn != bn) return vn;
    if (vn) return i < bi;
    return v > bv || (v == bv && i < bi);
}

__device__ __forceinline__ void sk_am_warp(float &bv, int &bi) {
#pragma unroll
    for (int o = 16; o > 0; o >>= 1) {
        float v2 = __shfl_xor_sync(0xffffffffu, bv, o);
        int i2 = __shfl_xor_sync(0xffffffffu, bi, o);
        if (sk_am_better(v2, i2, bv, bi)) { bv = v2; bi = i2; }
    }
}

// Pass 1: grid (C, N), 256 threads. Block (c, n) reduces logits[n, c*L : min(V, (c+1)*L)) to one
// (value, index) pair at pv/pi[n*C + c]. dt bit 0: bf16 logits; bit 1: 16-byte vector path
// (requires a 16-byte aligned base, V % 8 == 0 and L % 8 == 0).
extern "C" __global__ void __launch_bounds__(256) alien_sk_argmax_p1(const void *logits, float *pv, int *pi,
                                                                     int V, int L, int C, int dt) {
    __shared__ float shv[8];
    __shared__ int shi[8];
    int n = blockIdx.y, c = blockIdx.x;
    int s = c * L, e = min(V, s + L);
    float bv = -SK_INF;
    int bi = 0x7fffffff;
    int bf = dt & 1;
    long long base = (long long)n * V;
    if (dt & 2) {
        for (int j = s + (int)threadIdx.x * 8; j < e; j += 256 * 8) {
            float v[8];
            if (bf) {
                uint4 q = __ldcs((const uint4 *)((const unsigned short *)logits + base + j));
                u32 w[4] = {q.x, q.y, q.z, q.w};
#pragma unroll
                for (int t = 0; t < 4; ++t) {
                    v[2 * t] = __uint_as_float(w[t] << 16);
                    v[2 * t + 1] = __uint_as_float(w[t] & 0xffff0000u);
                }
            } else {
                const float4 *p = (const float4 *)((const float *)logits + base + j);
                float4 a = __ldcs(p), b = __ldcs(p + 1);
                v[0] = a.x; v[1] = a.y; v[2] = a.z; v[3] = a.w;
                v[4] = b.x; v[5] = b.y; v[6] = b.z; v[7] = b.w;
            }
#pragma unroll
            for (int t = 0; t < 8; ++t)
                if (sk_am_better(v[t], j + t, bv, bi)) { bv = v[t]; bi = j + t; }
        }
    } else {
        for (int j = s + (int)threadIdx.x; j < e; j += 256) {
            float v = bf ? __uint_as_float(((u32)((const unsigned short *)logits)[base + j]) << 16)
                         : ((const float *)logits)[base + j];
            if (sk_am_better(v, j, bv, bi)) { bv = v; bi = j; }
        }
    }
    sk_am_warp(bv, bi);
    int lane = threadIdx.x & 31, wid = threadIdx.x >> 5;
    if (lane == 0) { shv[wid] = bv; shi[wid] = bi; }
    __syncthreads();
    if (wid == 0) {
        bv = lane < 8 ? shv[lane] : -SK_INF;
        bi = lane < 8 ? shi[lane] : 0x7fffffff;
        sk_am_warp(bv, bi);
        if (lane == 0) {
            pv[(long long)n * C + c] = bv;
            pi[(long long)n * C + c] = bi;
        }
    }
}

// Pass 2: one warp per row (4 rows per 128-thread block) folds the C partials and writes
// ids[n*ids_ld + *pos_ptr + wr_off] (skipped outside [0, T)), exactly like alien_xf_argmax.
extern "C" __global__ void __launch_bounds__(128) alien_sk_argmax_p2(const float *pv, const int *pi, void *ids, int N,
                                                                     int C, int ids_ld, const int *pos_ptr,
                                                                     int wr_off, int T, int is64) {
    int n = blockIdx.x * 4 + (threadIdx.x >> 5), lane = threadIdx.x & 31;
    if (n >= N) return;
    float bv = -SK_INF;
    int bi = 0x7fffffff;
    for (int c = lane; c < C; c += 32) {
        float v = pv[(long long)n * C + c];
        int i = pi[(long long)n * C + c];
        if (sk_am_better(v, i, bv, bi)) { bv = v; bi = i; }
    }
    sk_am_warp(bv, bi);
    if (lane == 0) {
        int w = (pos_ptr ? *pos_ptr : 0) + wr_off;
        if (bi == 0x7fffffff) bi = 0;
        if (w >= 0 && w < T) {
            long long o = (long long)n * ids_ld + w;
            if (is64) ((long long *)ids)[o] = bi;
            else ((int *)ids)[o] = bi;
        }
    }
}

// ---------------------------------------------------------------------------
// 2. Skinny-M (M <= 8) GEMM  y[M, N] = x[M, K] @ w[N, K]^T, both operands K-contiguous.
//    Grid (tiles, S): CTA (tile, s) owns a tile of output columns and the s-th K slice; its warps
//    interleave over that slice and fold through shared memory. With S > 1 every CTA stores its
//    partial tile to ws (L2) and the last CTA of the tile (per-tile arrival counter, reset by that
//    CTA) sums the S partials in s order: the result is deterministic and run-to-run identical.
// ---------------------------------------------------------------------------
__device__ __forceinline__ uint4 sk_ldw(const void *p) {
    uint4 r;
    asm volatile("ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%0,%1,%2,%3}, [%4];"
                 : "=r"(r.x), "=r"(r.y), "=r"(r.z), "=r"(r.w) : "l"(p));
    return r;
}
__device__ __forceinline__ uint4 sk_ldx(const void *p) {
    uint4 r;
    asm volatile("ld.global.nc.v4.u32 {%0,%1,%2,%3}, [%4];" : "=r"(r.x), "=r"(r.y), "=r"(r.z), "=r"(r.w) : "l"(p));
    return r;
}
__device__ __forceinline__ void sk_mma(float *d, u32 a0, u32 a1, u32 a2, u32 a3, u32 b0, u32 b1) {
    asm volatile("mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%0,%1,%2,%3}, {%4,%5,%6,%7}, {%8,%9}, "
                 "{%0,%1,%2,%3};"
                 : "+f"(d[0]), "+f"(d[1]), "+f"(d[2]), "+f"(d[3])
                 : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(b0), "r"(b1));
}
__device__ __forceinline__ unsigned short sk_f2bf(float x) {
    unsigned short r;
    asm("cvt.rn.bf16.f32 %0, %1;" : "=h"(r) : "f"(x));
    return r;
}

// Last-arriver fold of one lane's NV-float partial (NV = 4 for bf16, 2 for f32). Returns true when
// this CTA holds the folded sum in acc and must store the tile.
template <int NV>
__device__ __forceinline__ bool sk_fold(float *acc, float *ws, u32 *cnt, int S, int s, int tile, int tiles, int lane) {
    float *wp = ws + (((size_t)s * tiles + tile) * 32 + lane) * NV;
    if (NV == 4) __stcg((float4 *)wp, make_float4(acc[0], acc[1], acc[2], acc[3]));
    else __stcg((float2 *)wp, make_float2(acc[0], acc[1]));
    __threadfence();
    __syncwarp();
    u32 old = 0;
    if (lane == 0) old = atomicAdd(cnt + tile, 1u);
    old = __shfl_sync(0xffffffffu, old, 0);
    if (old != (u32)S - 1u) return false;
    __syncwarp();
    __threadfence();
#pragma unroll
    for (int q = 0; q < NV; ++q) acc[q] = 0.f;
    for (int t = 0; t < S; ++t) {
        const float *rp = ws + (((size_t)t * tiles + tile) * 32 + lane) * NV;
        if (NV == 4) {
            float4 v = __ldcg((const float4 *)rp);
            acc[0] += v.x; acc[1] += v.y; acc[2] += v.z; acc[3] += v.w;
        } else {
            float2 v = __ldcg((const float2 *)rp);
            acc[0] += v.x; acc[1] += v.y;
        }
    }
    if (lane == 0) cnt[tile] = 0u;
    return true;
}

// BF16 tensor-core path: a warp computes a 16 (w rows) x 8 (x rows) tile with
// mma.m16n8k16 (fp32 accumulation). Lane (g = lane/4, j = lane%4) loads 16 bytes of w rows g and
// g+8 and of x row g per 32-wide K block; K is permuted identically for both operands (logical
// k -> physical 8*((k%8)/2) + 2*(k/8) + k%2), so each 16-byte load feeds two MMAs. Requires
// 16-byte aligned operands and K % 8 == 0. of32: 1 = f32 output, 0 = bf16 (round to nearest even).
template <int NW, int U>
__device__ __forceinline__ void sk_bf16_body(const unsigned short *x, const unsigned short *w, void *y, float *ws,
                                             u32 *cnt, int M, int N, int K, int S, int of32) {
    __shared__ float4 red[NW - 1][32];
    int lane = threadIdx.x & 31, warp = threadIdx.x >> 5, g = lane >> 2, j = lane & 3;
    int tile = blockIdx.x, s = blockIdx.y, tiles = gridDim.x;
    int n0 = tile * 16, r0 = n0 + g, r1 = n0 + g + 8;
    bool p0 = r0 < N, p1 = r1 < N, px = g < M;
    const uint4 *w0 = (const uint4 *)(w + (size_t)(p0 ? r0 : 0) * K) + j;
    const uint4 *w1 = (const uint4 *)(w + (size_t)(p1 ? r1 : 0) * K) + j;
    const uint4 *xr = (const uint4 *)(x + (size_t)(px ? g : 0) * K) + j;
    int nch = K >> 3, nkb = (nch + 3) >> 2;
    int kb0 = (int)((long long)nkb * s / S), kb1 = (int)((long long)nkb * (s + 1) / S);
    float acc[4] = {0.f, 0.f, 0.f, 0.f};
    for (int kb = kb0 + warp; kb < kb1; kb += NW * U) {
        uint4 a[U], b[U], xv[U];
#pragma unroll
        for (int u = 0; u < U; ++u) {
            int k = kb + u * NW;
            bool ok = k < kb1 && k * 4 + j < nch;
            uint4 z = make_uint4(0u, 0u, 0u, 0u);
            a[u] = (ok && p0) ? sk_ldw(w0 + k * 4) : z;
            b[u] = (ok && p1) ? sk_ldw(w1 + k * 4) : z;
            xv[u] = (ok && px) ? sk_ldx(xr + k * 4) : z;
        }
#pragma unroll
        for (int u = 0; u < U; ++u) {
            sk_mma(acc, a[u].x, b[u].x, a[u].y, b[u].y, xv[u].x, xv[u].y);
            sk_mma(acc, a[u].z, b[u].z, a[u].w, b[u].w, xv[u].z, xv[u].w);
        }
    }
    if (warp > 0) red[warp - 1][lane] = make_float4(acc[0], acc[1], acc[2], acc[3]);
    __syncthreads();
    if (warp != 0) return;
#pragma unroll
    for (int ww = 0; ww < NW - 1; ++ww) {
        float4 v = red[ww][lane];
        acc[0] += v.x; acc[1] += v.y; acc[2] += v.z; acc[3] += v.w;
    }
    if (S > 1 && !sk_fold<4>(acc, ws, cnt, S, s, tile, tiles, lane)) return;
#pragma unroll
    for (int q = 0; q < 4; ++q) {
        int m = 2 * j + (q & 1), n = n0 + g + 8 * (q >> 1);
        if (m < M && n < N) {
            if (of32) ((float *)y)[(size_t)m * N + n] = acc[q];
            else ((unsigned short *)y)[(size_t)m * N + n] = sk_f2bf(acc[q]);
        }
    }
}

extern "C" __global__ void __launch_bounds__(128) alien_sk_bf16_w4(const unsigned short *x, const unsigned short *w,
                                                                   void *y, float *ws, u32 *cnt, int M, int N,
                                                                   int K, int S, int of32) {
    sk_bf16_body<4, 4>(x, w, y, ws, cnt, M, N, K, S, of32);
}

extern "C" __global__ void __launch_bounds__(256) alien_sk_bf16_w8(const unsigned short *x, const unsigned short *w,
                                                                   void *y, float *ws, u32 *cnt, int M, int N,
                                                                   int K, int S, int of32) {
    sk_bf16_body<8, 2>(x, w, y, ws, cnt, M, N, K, S, of32);
}

// One butterfly reduce-scatter step: lanes keep the half of acc selected by lane bit O and add the
// partner's copy of that half (H values move; after the five steps lane l holds outputs 2l, 2l+1).
template <int H, int O>
__device__ __forceinline__ void sk_rs_step(float *acc, int lane) {
    bool up = (lane & O) != 0;
#pragma unroll
    for (int i = 0; i < H; ++i) {
        float send = up ? acc[i] : acc[i + H];
        float keep = up ? acc[i + H] : acc[i];
        acc[i] = keep + __shfl_xor_sync(0xffffffffu, send, O);
    }
}

// Strict IEEE FP32 path (fma.rn.f32 only, no TF32): a warp computes 8 w rows x 8 x rows. Lane l
// owns K positions 4*(l + 32*i) of its slice: one 16-byte load per w row and per x row feeds 128
// FMAs, x rows come from L1, w streams with L2 256-byte prefetch. Requires 16-byte aligned operands
// and K % 4 == 0.
extern "C" __global__ void __launch_bounds__(128) alien_sk_f32(const float *x, const float *w, float *y, float *ws,
                                                               u32 *cnt, int M, int N, int K, int S) {
    __shared__ float2 red[3][32];
    int lane = threadIdx.x & 31, warp = threadIdx.x >> 5;
    int tile = blockIdx.x, s = blockIdx.y, tiles = gridDim.x;
    int n0 = tile * 8, nch = K >> 2, nkb = (nch + 31) >> 5;
    int c0 = (int)((long long)nkb * s / S) * 32, c1 = min(nch, (int)((long long)nkb * (s + 1) / S) * 32);
    float acc[64];
#pragma unroll
    for (int i = 0; i < 64; ++i) acc[i] = 0.f;
    const float4 *wr[8];
    bool pw[8];
#pragma unroll
    for (int r = 0; r < 8; ++r) {
        pw[r] = n0 + r < N;
        wr[r] = (const float4 *)(w + (size_t)(pw[r] ? n0 + r : 0) * K);
    }
    for (int c = c0 + warp * 32 + lane; c < c1; c += 128) {
        float4 wv[8], xv[8];
#pragma unroll
        for (int r = 0; r < 8; ++r) {
            uint4 q = pw[r] ? sk_ldw(wr[r] + c) : make_uint4(0u, 0u, 0u, 0u);
            wv[r] = make_float4(__uint_as_float(q.x), __uint_as_float(q.y), __uint_as_float(q.z), __uint_as_float(q.w));
        }
#pragma unroll
        for (int m = 0; m < 8; ++m) {
            uint4 q = m < M ? sk_ldx((const float4 *)(x + (size_t)m * K) + c) : make_uint4(0u, 0u, 0u, 0u);
            xv[m] = make_float4(__uint_as_float(q.x), __uint_as_float(q.y), __uint_as_float(q.z), __uint_as_float(q.w));
        }
#pragma unroll
        for (int r = 0; r < 8; ++r) {
#pragma unroll
            for (int m = 0; m < 8; ++m) {
                float a = acc[r * 8 + m];
                a = __fmaf_rn(wv[r].x, xv[m].x, a);
                a = __fmaf_rn(wv[r].y, xv[m].y, a);
                a = __fmaf_rn(wv[r].z, xv[m].z, a);
                a = __fmaf_rn(wv[r].w, xv[m].w, a);
                acc[r * 8 + m] = a;
            }
        }
    }
    sk_rs_step<32, 16>(acc, lane);
    sk_rs_step<16, 8>(acc, lane);
    sk_rs_step<8, 4>(acc, lane);
    sk_rs_step<4, 2>(acc, lane);
    sk_rs_step<2, 1>(acc, lane);
    if (warp > 0) red[warp - 1][lane] = make_float2(acc[0], acc[1]);
    __syncthreads();
    if (warp != 0) return;
#pragma unroll
    for (int ww = 0; ww < 3; ++ww) {
        float2 v = red[ww][lane];
        acc[0] += v.x;
        acc[1] += v.y;
    }
    if (S > 1 && !sk_fold<2>(acc, ws, cnt, S, s, tile, tiles, lane)) return;
#pragma unroll
    for (int e = 0; e < 2; ++e) {
        int idx = 2 * lane + e, r = idx >> 3, m = idx & 7;
        if (m < M && n0 + r < N) y[(size_t)m * N + n0 + r] = acc[e];
    }
}

*/

static const char RT_CUDA_SKINNY_PTX[] =
    ".version 7.4\n"
    ".target sm_80\n"
    ".address_size 64\n"
    "\n"
    "\n"
    ".visible .entry alien_sk_argmax_p1(\n"
    "  .param .u64 alien_sk_argmax_p1_param_0,\n"
    "  .param .u64 alien_sk_argmax_p1_param_1,\n"
    "  .param .u64 alien_sk_argmax_p1_param_2,\n"
    "  .param .u32 alien_sk_argmax_p1_param_3,\n"
    "  .param .u32 alien_sk_argmax_p1_param_4,\n"
    "  .param .u32 alien_sk_argmax_p1_param_5,\n"
    "  .param .u32 alien_sk_argmax_p1_param_6\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<375>;\n"
    "  .reg .f32   %f<99>;\n"
    "  .reg .b32   %r<253>;\n"
    "  .reg .b64   %rd<68>;\n"
    "  .shared .align 4 .b8 _ZZ18alien_sk_argmax_p1E3shv[32];\n"
    "  .shared .align 4 .b8 _ZZ18alien_sk_argmax_p1E3shi[32];\n"
    "\n"
    "  ld.param.u64   %rd24, [alien_sk_argmax_p1_param_0];\n"
    "  ld.param.u64   %rd25, [alien_sk_argmax_p1_param_1];\n"
    "  ld.param.u64   %rd26, [alien_sk_argmax_p1_param_2];\n"
    "  ld.param.u32   %r122, [alien_sk_argmax_p1_param_3];\n"
    "  ld.param.u32   %r123, [alien_sk_argmax_p1_param_4];\n"
    "  ld.param.u32   %r121, [alien_sk_argmax_p1_param_5];\n"
    "  ld.param.u32   %r124, [alien_sk_argmax_p1_param_6];\n"
    "  cvta.to.global.u64   %rd1, %rd24;\n"
    "  mov.u32   %r125, %ctaid.x;\n"
    "  mul.lo.s32   %r1, %r125, %r123;\n"
    "  add.s32   %r126, %r1, %r123;\n"
    "  min.s32   %r2, %r126, %r122;\n"
    "  and.b32    %r3, %r124, 1;\n"
    "  mov.u32   %r127, %ctaid.y;\n"
    "  cvt.s64.s32   %rd2, %r127;\n"
    "  cvt.s64.s32   %rd3, %r122;\n"
    "  and.b32    %r128, %r124, 2;\n"
    "  setp.eq.s32   %p113, %r128, 0;\n"
    "  mov.u32   %r4, %tid.x;\n"
    "  mov.f32   %f97, 0fFF800000;\n"
    "  @%p113 bra   $L__BB0_39;\n"
    "  bra.uni   $L__BB0_1;\n"
    "\n"
    "$L__BB0_39:\n"
    "  add.s32   %r246, %r1, %r4;\n"
    "  setp.ge.s32   %p173, %r246, %r2;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  @%p173 bra   $L__BB0_93;\n"
    "\n"
    "  setp.eq.s32   %p174, %r3, 0;\n"
    "  mov.u32   %r137, -2;\n"
    "  sub.s32   %r138, %r137, %r1;\n"
    "  sub.s32   %r139, %r138, %r4;\n"
    "  not.b32   %r140, %r2;\n"
    "  sub.s32   %r49, %r139, %r140;\n"
    "  shr.u32   %r50, %r49, 8;\n"
    "  add.s32   %r141, %r50, 1;\n"
    "  and.b32    %r241, %r141, 3;\n"
    "  @%p174 bra   $L__BB0_67;\n"
    "  bra.uni   $L__BB0_41;\n"
    "\n"
    "$L__BB0_67:\n"
    "  setp.lt.u32   %p214, %r49, 768;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  mov.f32   %f97, 0fFF800000;\n"
    "  @%p214 bra   $L__BB0_86;\n"
    "\n"
    "  mul.lo.s64   %rd45, %rd2, %rd3;\n"
    "  shl.b64   %rd46, %rd45, 2;\n"
    "  mul.wide.s32   %rd47, %r246, 4;\n"
    "  add.s64   %rd48, %rd46, %rd47;\n"
    "  add.s64   %rd66, %rd1, %rd48;\n"
    "  add.s32   %r159, %r241, -1;\n"
    "  sub.s32   %r242, %r159, %r50;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  mov.f32   %f97, 0fFF800000;\n"
    "\n"
    "$L__BB0_69:\n"
    "  ld.global.f32   %f33, [%rd66];\n"
    "  setp.nan.f32   %p360, %f33, %f33;\n"
    "  setp.nan.f32   %p215, %f97, %f97;\n"
    "  xor.pred    %p216, %p215, %p360;\n"
    "  @%p216 bra   $L__BB0_73;\n"
    "\n"
    "  setp.nan.f32   %p217, %f33, %f33;\n"
    "  @%p217 bra   $L__BB0_72;\n"
    "\n"
    "  setp.gt.f32   %p218, %f33, %f97;\n"
    "  setp.lt.s32   %p219, %r246, %r251;\n"
    "  setp.eq.f32   %p220, %f33, %f97;\n"
    "  and.pred    %p221, %p219, %p220;\n"
    "  or.pred    %p360, %p218, %p221;\n"
    "  bra.uni   $L__BB0_73;\n"
    "\n"
    "$L__BB0_72:\n"
    "  setp.lt.s32   %p360, %r246, %r251;\n"
    "\n"
    "$L__BB0_73:\n"
    "  selp.b32   %r78, %r246, %r251, %p360;\n"
    "  add.s32   %r79, %r246, 256;\n"
    "  ld.global.f32   %f34, [%rd66+1024];\n"
    "  setp.nan.f32   %p361, %f34, %f34;\n"
    "  selp.f32   %f35, %f33, %f97, %p360;\n"
    "  setp.nan.f32   %p222, %f35, %f35;\n"
    "  xor.pred    %p223, %p222, %p361;\n"
    "  @%p223 bra   $L__BB0_77;\n"
    "\n"
    "  setp.nan.f32   %p224, %f34, %f34;\n"
    "  @%p224 bra   $L__BB0_76;\n"
    "\n"
    "  setp.gt.f32   %p225, %f34, %f35;\n"
    "  setp.lt.s32   %p226, %r79, %r78;\n"
    "  setp.eq.f32   %p227, %f34, %f35;\n"
    "  and.pred    %p228, %p226, %p227;\n"
    "  or.pred    %p361, %p225, %p228;\n"
    "  bra.uni   $L__BB0_77;\n"
    "\n"
    "$L__BB0_76:\n"
    "  setp.lt.s32   %p361, %r79, %r78;\n"
    "\n"
    "$L__BB0_77:\n"
    "  selp.b32   %r80, %r79, %r78, %p361;\n"
    "  add.s32   %r81, %r246, 512;\n"
    "  ld.global.f32   %f36, [%rd66+2048];\n"
    "  setp.nan.f32   %p362, %f36, %f36;\n"
    "  selp.f32   %f37, %f34, %f35, %p361;\n"
    "  setp.nan.f32   %p229, %f37, %f37;\n"
    "  xor.pred    %p230, %p229, %p362;\n"
    "  @%p230 bra   $L__BB0_81;\n"
    "\n"
    "  setp.nan.f32   %p231, %f36, %f36;\n"
    "  @%p231 bra   $L__BB0_80;\n"
    "\n"
    "  setp.gt.f32   %p232, %f36, %f37;\n"
    "  setp.lt.s32   %p233, %r81, %r80;\n"
    "  setp.eq.f32   %p234, %f36, %f37;\n"
    "  and.pred    %p235, %p233, %p234;\n"
    "  or.pred    %p362, %p232, %p235;\n"
    "  bra.uni   $L__BB0_81;\n"
    "\n"
    "$L__BB0_80:\n"
    "  setp.lt.s32   %p362, %r81, %r80;\n"
    "\n"
    "$L__BB0_81:\n"
    "  selp.b32   %r82, %r81, %r80, %p362;\n"
    "  add.s32   %r83, %r246, 768;\n"
    "  ld.global.f32   %f38, [%rd66+3072];\n"
    "  setp.nan.f32   %p363, %f38, %f38;\n"
    "  selp.f32   %f39, %f36, %f37, %p362;\n"
    "  setp.nan.f32   %p236, %f39, %f39;\n"
    "  xor.pred    %p237, %p236, %p363;\n"
    "  @%p237 bra   $L__BB0_85;\n"
    "\n"
    "  setp.nan.f32   %p238, %f38, %f38;\n"
    "  @%p238 bra   $L__BB0_84;\n"
    "\n"
    "  setp.gt.f32   %p239, %f38, %f39;\n"
    "  setp.lt.s32   %p240, %r83, %r82;\n"
    "  setp.eq.f32   %p241, %f38, %f39;\n"
    "  and.pred    %p242, %p240, %p241;\n"
    "  or.pred    %p363, %p239, %p242;\n"
    "  bra.uni   $L__BB0_85;\n"
    "\n"
    "$L__BB0_84:\n"
    "  setp.lt.s32   %p363, %r83, %r82;\n"
    "\n"
    "$L__BB0_85:\n"
    "  selp.b32   %r251, %r83, %r82, %p363;\n"
    "  selp.f32   %f97, %f38, %f39, %p363;\n"
    "  add.s32   %r246, %r246, 1024;\n"
    "  add.s64   %rd66, %rd66, 4096;\n"
    "  add.s32   %r242, %r242, 4;\n"
    "  setp.ne.s32   %p243, %r242, 0;\n"
    "  @%p243 bra   $L__BB0_69;\n"
    "\n"
    "$L__BB0_86:\n"
    "  setp.eq.s32   %p244, %r241, 0;\n"
    "  @%p244 bra   $L__BB0_93;\n"
    "\n"
    "  mul.lo.s64   %rd49, %rd2, %rd3;\n"
    "  shl.b64   %rd50, %rd49, 2;\n"
    "  mul.wide.s32   %rd51, %r246, 4;\n"
    "  add.s64   %rd52, %rd50, %rd51;\n"
    "  add.s64   %rd67, %rd1, %rd52;\n"
    "\n"
    "$L__BB0_88:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.f32   %f44, [%rd67];\n"
    "  setp.nan.f32   %p364, %f44, %f44;\n"
    "  setp.nan.f32   %p245, %f97, %f97;\n"
    "  xor.pred    %p246, %p245, %p364;\n"
    "  @%p246 bra   $L__BB0_92;\n"
    "\n"
    "  setp.nan.f32   %p247, %f44, %f44;\n"
    "  @%p247 bra   $L__BB0_91;\n"
    "\n"
    "  setp.gt.f32   %p248, %f44, %f97;\n"
    "  setp.lt.s32   %p249, %r246, %r251;\n"
    "  setp.eq.f32   %p250, %f44, %f97;\n"
    "  and.pred    %p251, %p249, %p250;\n"
    "  or.pred    %p364, %p248, %p251;\n"
    "  bra.uni   $L__BB0_92;\n"
    "\n"
    "$L__BB0_91:\n"
    "  setp.lt.s32   %p364, %r246, %r251;\n"
    "\n"
    "$L__BB0_92:\n"
    "  selp.b32   %r251, %r246, %r251, %p364;\n"
    "  selp.f32   %f97, %f44, %f97, %p364;\n"
    "  add.s32   %r246, %r246, 256;\n"
    "  add.s64   %rd67, %rd67, 1024;\n"
    "  add.s32   %r241, %r241, -1;\n"
    "  setp.ne.s32   %p252, %r241, 0;\n"
    "  @%p252 bra   $L__BB0_88;\n"
    "  bra.uni   $L__BB0_93;\n"
    "\n"
    "$L__BB0_1:\n"
    "  shl.b32   %r130, %r4, 3;\n"
    "  add.s32   %r223, %r1, %r130;\n"
    "  setp.ge.s32   %p114, %r223, %r2;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  @%p114 bra   $L__BB0_93;\n"
    "\n"
    "  mul.lo.s64   %rd27, %rd2, %rd3;\n"
    "  shl.b64   %rd28, %rd27, 1;\n"
    "  mul.wide.s32   %rd29, %r223, 2;\n"
    "  add.s64   %rd30, %rd28, %rd29;\n"
    "  add.s64   %rd63, %rd24, %rd30;\n"
    "  shl.b64   %rd31, %rd27, 2;\n"
    "  mul.wide.s32   %rd32, %r223, 4;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  add.s64   %rd62, %rd24, %rd33;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  mov.f32   %f97, 0fFF800000;\n"
    "\n"
    "$L__BB0_3:\n"
    "  setp.eq.s32   %p115, %r3, 0;\n"
    "  @%p115 bra   $L__BB0_5;\n"
    "  bra.uni   $L__BB0_4;\n"
    "\n"
    "$L__BB0_5:\n"
    "  ld.global.cs.v4.f32 {%f71,%f72,%f73,%f74}, [%rd62];\n"
    "  add.s64   %rd36, %rd62, 16;\n"
    "  ld.global.cs.v4.f32 {%f75,%f76,%f77,%f78}, [%rd36];\n"
    "  mov.b32   %r228, %f71;\n"
    "  mov.b32   %r227, %f72;\n"
    "  mov.b32   %r226, %f73;\n"
    "  mov.b32   %r225, %f74;\n"
    "  mov.b32   %r229, %f75;\n"
    "  mov.b32   %r230, %f76;\n"
    "  mov.b32   %r231, %f77;\n"
    "  mov.b32   %r232, %f78;\n"
    "  bra.uni   $L__BB0_6;\n"
    "\n"
    "$L__BB0_4:\n"
    "  ld.global.cs.v4.u32 {%r132,%r133,%r134,%r135}, [%rd63];\n"
    "  shl.b32   %r228, %r132, 16;\n"
    "  and.b32    %r227, %r132, -65536;\n"
    "  shl.b32   %r226, %r133, 16;\n"
    "  and.b32    %r225, %r133, -65536;\n"
    "  shl.b32   %r229, %r134, 16;\n"
    "  and.b32    %r230, %r134, -65536;\n"
    "  shl.b32   %r231, %r135, 16;\n"
    "  and.b32    %r232, %r135, -65536;\n"
    "\n"
    "$L__BB0_6:\n"
    "  mov.b32   %f2, %r228;\n"
    "  setp.nan.f32   %p347, %f2, %f2;\n"
    "  setp.nan.f32   %p116, %f97, %f97;\n"
    "  xor.pred    %p117, %p116, %p347;\n"
    "  @%p117 bra   $L__BB0_10;\n"
    "\n"
    "  setp.nan.f32   %p118, %f2, %f2;\n"
    "  @%p118 bra   $L__BB0_9;\n"
    "\n"
    "  setp.lt.f32   %p119, %f97, %f2;\n"
    "  setp.lt.s32   %p120, %r223, %r251;\n"
    "  setp.eq.f32   %p121, %f97, %f2;\n"
    "  and.pred    %p122, %p120, %p121;\n"
    "  or.pred    %p347, %p119, %p122;\n"
    "  bra.uni   $L__BB0_10;\n"
    "\n"
    "$L__BB0_9:\n"
    "  setp.lt.s32   %p347, %r223, %r251;\n"
    "\n"
    "$L__BB0_10:\n"
    "  selp.b32   %r32, %r223, %r251, %p347;\n"
    "  add.s32   %r33, %r223, 1;\n"
    "  mov.b32   %f3, %r227;\n"
    "  setp.nan.f32   %p348, %f3, %f3;\n"
    "  selp.f32   %f4, %f2, %f97, %p347;\n"
    "  setp.nan.f32   %p123, %f4, %f4;\n"
    "  xor.pred    %p124, %p123, %p348;\n"
    "  @%p124 bra   $L__BB0_14;\n"
    "\n"
    "  setp.nan.f32   %p125, %f3, %f3;\n"
    "  @%p125 bra   $L__BB0_13;\n"
    "\n"
    "  setp.lt.f32   %p126, %f4, %f3;\n"
    "  setp.lt.s32   %p127, %r33, %r32;\n"
    "  setp.eq.f32   %p128, %f4, %f3;\n"
    "  and.pred    %p129, %p127, %p128;\n"
    "  or.pred    %p348, %p126, %p129;\n"
    "  bra.uni   $L__BB0_14;\n"
    "\n"
    "$L__BB0_13:\n"
    "  setp.lt.s32   %p348, %r33, %r32;\n"
    "\n"
    "$L__BB0_14:\n"
    "  selp.b32   %r34, %r33, %r32, %p348;\n"
    "  add.s32   %r35, %r223, 2;\n"
    "  mov.b32   %f5, %r226;\n"
    "  setp.nan.f32   %p349, %f5, %f5;\n"
    "  selp.f32   %f6, %f3, %f4, %p348;\n"
    "  setp.nan.f32   %p130, %f6, %f6;\n"
    "  xor.pred    %p131, %p130, %p349;\n"
    "  @%p131 bra   $L__BB0_18;\n"
    "\n"
    "  setp.nan.f32   %p132, %f5, %f5;\n"
    "  @%p132 bra   $L__BB0_17;\n"
    "\n"
    "  setp.lt.f32   %p133, %f6, %f5;\n"
    "  setp.lt.s32   %p134, %r35, %r34;\n"
    "  setp.eq.f32   %p135, %f6, %f5;\n"
    "  and.pred    %p136, %p134, %p135;\n"
    "  or.pred    %p349, %p133, %p136;\n"
    "  bra.uni   $L__BB0_18;\n"
    "\n"
    "$L__BB0_17:\n"
    "  setp.lt.s32   %p349, %r35, %r34;\n"
    "\n"
    "$L__BB0_18:\n"
    "  selp.b32   %r36, %r35, %r34, %p349;\n"
    "  add.s32   %r37, %r223, 3;\n"
    "  mov.b32   %f7, %r225;\n"
    "  setp.nan.f32   %p350, %f7, %f7;\n"
    "  selp.f32   %f8, %f5, %f6, %p349;\n"
    "  setp.nan.f32   %p137, %f8, %f8;\n"
    "  xor.pred    %p138, %p137, %p350;\n"
    "  @%p138 bra   $L__BB0_22;\n"
    "\n"
    "  setp.nan.f32   %p139, %f7, %f7;\n"
    "  @%p139 bra   $L__BB0_21;\n"
    "\n"
    "  setp.lt.f32   %p140, %f8, %f7;\n"
    "  setp.lt.s32   %p141, %r37, %r36;\n"
    "  setp.eq.f32   %p142, %f8, %f7;\n"
    "  and.pred    %p143, %p141, %p142;\n"
    "  or.pred    %p350, %p140, %p143;\n"
    "  bra.uni   $L__BB0_22;\n"
    "\n"
    "$L__BB0_21:\n"
    "  setp.lt.s32   %p350, %r37, %r36;\n"
    "\n"
    "$L__BB0_22:\n"
    "  selp.b32   %r38, %r37, %r36, %p350;\n"
    "  add.s32   %r39, %r223, 4;\n"
    "  mov.b32   %f9, %r229;\n"
    "  setp.nan.f32   %p351, %f9, %f9;\n"
    "  selp.f32   %f10, %f7, %f8, %p350;\n"
    "  setp.nan.f32   %p144, %f10, %f10;\n"
    "  xor.pred    %p145, %p144, %p351;\n"
    "  @%p145 bra   $L__BB0_26;\n"
    "\n"
    "  setp.nan.f32   %p146, %f9, %f9;\n"
    "  @%p146 bra   $L__BB0_25;\n"
    "\n"
    "  setp.lt.f32   %p147, %f10, %f9;\n"
    "  setp.lt.s32   %p148, %r39, %r38;\n"
    "  setp.eq.f32   %p149, %f10, %f9;\n"
    "  and.pred    %p150, %p148, %p149;\n"
    "  or.pred    %p351, %p147, %p150;\n"
    "  bra.uni   $L__BB0_26;\n"
    "\n"
    "$L__BB0_25:\n"
    "  setp.lt.s32   %p351, %r39, %r38;\n"
    "\n"
    "$L__BB0_26:\n"
    "  selp.b32   %r40, %r39, %r38, %p351;\n"
    "  add.s32   %r41, %r223, 5;\n"
    "  mov.b32   %f11, %r230;\n"
    "  setp.nan.f32   %p352, %f11, %f11;\n"
    "  selp.f32   %f12, %f9, %f10, %p351;\n"
    "  setp.nan.f32   %p151, %f12, %f12;\n"
    "  xor.pred    %p152, %p151, %p352;\n"
    "  @%p152 bra   $L__BB0_30;\n"
    "\n"
    "  setp.nan.f32   %p153, %f11, %f11;\n"
    "  @%p153 bra   $L__BB0_29;\n"
    "\n"
    "  setp.lt.f32   %p154, %f12, %f11;\n"
    "  setp.lt.s32   %p155, %r41, %r40;\n"
    "  setp.eq.f32   %p156, %f12, %f11;\n"
    "  and.pred    %p157, %p155, %p156;\n"
    "  or.pred    %p352, %p154, %p157;\n"
    "  bra.uni   $L__BB0_30;\n"
    "\n"
    "$L__BB0_29:\n"
    "  setp.lt.s32   %p352, %r41, %r40;\n"
    "\n"
    "$L__BB0_30:\n"
    "  selp.b32   %r42, %r41, %r40, %p352;\n"
    "  add.s32   %r43, %r223, 6;\n"
    "  mov.b32   %f13, %r231;\n"
    "  setp.nan.f32   %p353, %f13, %f13;\n"
    "  selp.f32   %f14, %f11, %f12, %p352;\n"
    "  setp.nan.f32   %p158, %f14, %f14;\n"
    "  xor.pred    %p159, %p158, %p353;\n"
    "  @%p159 bra   $L__BB0_34;\n"
    "\n"
    "  setp.nan.f32   %p160, %f13, %f13;\n"
    "  @%p160 bra   $L__BB0_33;\n"
    "\n"
    "  setp.lt.f32   %p161, %f14, %f13;\n"
    "  setp.lt.s32   %p162, %r43, %r42;\n"
    "  setp.eq.f32   %p163, %f14, %f13;\n"
    "  and.pred    %p164, %p162, %p163;\n"
    "  or.pred    %p353, %p161, %p164;\n"
    "  bra.uni   $L__BB0_34;\n"
    "\n"
    "$L__BB0_33:\n"
    "  setp.lt.s32   %p353, %r43, %r42;\n"
    "\n"
    "$L__BB0_34:\n"
    "  selp.b32   %r44, %r43, %r42, %p353;\n"
    "  add.s32   %r45, %r223, 7;\n"
    "  mov.b32   %f15, %r232;\n"
    "  setp.nan.f32   %p354, %f15, %f15;\n"
    "  selp.f32   %f16, %f13, %f14, %p353;\n"
    "  setp.nan.f32   %p165, %f16, %f16;\n"
    "  xor.pred    %p166, %p165, %p354;\n"
    "  @%p166 bra   $L__BB0_38;\n"
    "\n"
    "  setp.nan.f32   %p167, %f15, %f15;\n"
    "  @%p167 bra   $L__BB0_37;\n"
    "\n"
    "  setp.lt.f32   %p168, %f16, %f15;\n"
    "  setp.lt.s32   %p169, %r45, %r44;\n"
    "  setp.eq.f32   %p170, %f16, %f15;\n"
    "  and.pred    %p171, %p169, %p170;\n"
    "  or.pred    %p354, %p168, %p171;\n"
    "  bra.uni   $L__BB0_38;\n"
    "\n"
    "$L__BB0_37:\n"
    "  setp.lt.s32   %p354, %r45, %r44;\n"
    "\n"
    "$L__BB0_38:\n"
    "  selp.b32   %r251, %r45, %r44, %p354;\n"
    "  selp.f32   %f97, %f15, %f16, %p354;\n"
    "  add.s64   %rd63, %rd63, 4096;\n"
    "  add.s64   %rd62, %rd62, 8192;\n"
    "  add.s32   %r223, %r223, 2048;\n"
    "  setp.lt.s32   %p172, %r223, %r2;\n"
    "  @%p172 bra   $L__BB0_3;\n"
    "  bra.uni   $L__BB0_93;\n"
    "\n"
    "$L__BB0_41:\n"
    "  setp.lt.u32   %p175, %r49, 768;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  mov.f32   %f97, 0fFF800000;\n"
    "  @%p175 bra   $L__BB0_60;\n"
    "\n"
    "  mul.lo.s64   %rd37, %rd2, %rd3;\n"
    "  shl.b64   %rd38, %rd37, 1;\n"
    "  mul.wide.s32   %rd39, %r246, 2;\n"
    "  add.s64   %rd40, %rd38, %rd39;\n"
    "  add.s64   %rd64, %rd1, %rd40;\n"
    "  add.s32   %r145, %r241, -1;\n"
    "  sub.s32   %r233, %r145, %r50;\n"
    "  mov.u32   %r251, 2147483647;\n"
    "  mov.f32   %f97, 0fFF800000;\n"
    "\n"
    "$L__BB0_43:\n"
    "  ld.global.u16   %r146, [%rd64];\n"
    "  shl.b32   %r147, %r146, 16;\n"
    "  mov.b32   %f19, %r147;\n"
    "  setp.nan.f32   %p355, %f19, %f19;\n"
    "  setp.nan.f32   %p176, %f97, %f97;\n"
    "  xor.pred    %p177, %p176, %p355;\n"
    "  @%p177 bra   $L__BB0_47;\n"
    "\n"
    "  setp.nan.f32   %p178, %f19, %f19;\n"
    "  @%p178 bra   $L__BB0_46;\n"
    "\n"
    "  setp.lt.f32   %p179, %f97, %f19;\n"
    "  setp.lt.s32   %p180, %r246, %r251;\n"
    "  setp.eq.f32   %p181, %f97, %f19;\n"
    "  and.pred    %p182, %p180, %p181;\n"
    "  or.pred    %p355, %p179, %p182;\n"
    "  bra.uni   $L__BB0_47;\n"
    "\n"
    "$L__BB0_46:\n"
    "  setp.lt.s32   %p355, %r246, %r251;\n"
    "\n"
    "$L__BB0_47:\n"
    "  selp.b32   %r56, %r246, %r251, %p355;\n"
    "  add.s32   %r57, %r246, 256;\n"
    "  ld.global.u16   %r148, [%rd64+512];\n"
    "  shl.b32   %r149, %r148, 16;\n"
    "  mov.b32   %f20, %r149;\n"
    "  setp.nan.f32   %p356, %f20, %f20;\n"
    "  selp.f32   %f21, %f19, %f97, %p355;\n"
    "  setp.nan.f32   %p183, %f21, %f21;\n"
    "  xor.pred    %p184, %p183, %p356;\n"
    "  @%p184 bra   $L__BB0_51;\n"
    "\n"
    "  setp.nan.f32   %p185, %f20, %f20;\n"
    "  @%p185 bra   $L__BB0_50;\n"
    "\n"
    "  setp.lt.f32   %p186, %f21, %f20;\n"
    "  setp.lt.s32   %p187, %r57, %r56;\n"
    "  setp.eq.f32   %p188, %f21, %f20;\n"
    "  and.pred    %p189, %p187, %p188;\n"
    "  or.pred    %p356, %p186, %p189;\n"
    "  bra.uni   $L__BB0_51;\n"
    "\n"
    "$L__BB0_50:\n"
    "  setp.lt.s32   %p356, %r57, %r56;\n"
    "\n"
    "$L__BB0_51:\n"
    "  selp.b32   %r58, %r57, %r56, %p356;\n"
    "  add.s32   %r59, %r246, 512;\n"
    "  ld.global.u16   %r150, [%rd64+1024];\n"
    "  shl.b32   %r151, %r150, 16;\n"
    "  mov.b32   %f22, %r151;\n"
    "  setp.nan.f32   %p357, %f22, %f22;\n"
    "  selp.f32   %f23, %f20, %f21, %p356;\n"
    "  setp.nan.f32   %p190, %f23, %f23;\n"
    "  xor.pred    %p191, %p190, %p357;\n"
    "  @%p191 bra   $L__BB0_55;\n"
    "\n"
    "  setp.nan.f32   %p192, %f22, %f22;\n"
    "  @%p192 bra   $L__BB0_54;\n"
    "\n"
    "  setp.lt.f32   %p193, %f23, %f22;\n"
    "  setp.lt.s32   %p194, %r59, %r58;\n"
    "  setp.eq.f32   %p195, %f23, %f22;\n"
    "  and.pred    %p196, %p194, %p195;\n"
    "  or.pred    %p357, %p193, %p196;\n"
    "  bra.uni   $L__BB0_55;\n"
    "\n"
    "$L__BB0_54:\n"
    "  setp.lt.s32   %p357, %r59, %r58;\n"
    "\n"
    "$L__BB0_55:\n"
    "  selp.b32   %r60, %r59, %r58, %p357;\n"
    "  add.s32   %r61, %r246, 768;\n"
    "  ld.global.u16   %r152, [%rd64+1536];\n"
    "  shl.b32   %r153, %r152, 16;\n"
    "  mov.b32   %f24, %r153;\n"
    "  setp.nan.f32   %p358, %f24, %f24;\n"
    "  selp.f32   %f25, %f22, %f23, %p357;\n"
    "  setp.nan.f32   %p197, %f25, %f25;\n"
    "  xor.pred    %p198, %p197, %p358;\n"
    "  @%p198 bra   $L__BB0_59;\n"
    "\n"
    "  setp.nan.f32   %p199, %f24, %f24;\n"
    "  @%p199 bra   $L__BB0_58;\n"
    "\n"
    "  setp.lt.f32   %p200, %f25, %f24;\n"
    "  setp.lt.s32   %p201, %r61, %r60;\n"
    "  setp.eq.f32   %p202, %f25, %f24;\n"
    "  and.pred    %p203, %p201, %p202;\n"
    "  or.pred    %p358, %p200, %p203;\n"
    "  bra.uni   $L__BB0_59;\n"
    "\n"
    "$L__BB0_58:\n"
    "  setp.lt.s32   %p358, %r61, %r60;\n"
    "\n"
    "$L__BB0_59:\n"
    "  selp.b32   %r251, %r61, %r60, %p358;\n"
    "  selp.f32   %f97, %f24, %f25, %p358;\n"
    "  add.s32   %r246, %r246, 1024;\n"
    "  add.s64   %rd64, %rd64, 2048;\n"
    "  add.s32   %r233, %r233, 4;\n"
    "  setp.ne.s32   %p204, %r233, 0;\n"
    "  @%p204 bra   $L__BB0_43;\n"
    "\n"
    "$L__BB0_60:\n"
    "  setp.eq.s32   %p205, %r241, 0;\n"
    "  @%p205 bra   $L__BB0_93;\n"
    "\n"
    "  mul.lo.s64   %rd41, %rd2, %rd3;\n"
    "  shl.b64   %rd42, %rd41, 1;\n"
    "  mul.wide.s32   %rd43, %r246, 2;\n"
    "  add.s64   %rd44, %rd42, %rd43;\n"
    "  add.s64   %rd65, %rd1, %rd44;\n"
    "\n"
    "$L__BB0_62:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u16   %r154, [%rd65];\n"
    "  shl.b32   %r155, %r154, 16;\n"
    "  mov.b32   %f30, %r155;\n"
    "  setp.nan.f32   %p359, %f30, %f30;\n"
    "  setp.nan.f32   %p206, %f97, %f97;\n"
    "  xor.pred    %p207, %p206, %p359;\n"
    "  @%p207 bra   $L__BB0_66;\n"
    "\n"
    "  setp.nan.f32   %p208, %f30, %f30;\n"
    "  @%p208 bra   $L__BB0_65;\n"
    "\n"
    "  setp.lt.f32   %p209, %f97, %f30;\n"
    "  setp.lt.s32   %p210, %r246, %r251;\n"
    "  setp.eq.f32   %p211, %f97, %f30;\n"
    "  and.pred    %p212, %p210, %p211;\n"
    "  or.pred    %p359, %p209, %p212;\n"
    "  bra.uni   $L__BB0_66;\n"
    "\n"
    "$L__BB0_65:\n"
    "  setp.lt.s32   %p359, %r246, %r251;\n"
    "\n"
    "$L__BB0_66:\n"
    "  selp.b32   %r251, %r246, %r251, %p359;\n"
    "  selp.f32   %f97, %f30, %f97, %p359;\n"
    "  add.s32   %r246, %r246, 256;\n"
    "  add.s64   %rd65, %rd65, 512;\n"
    "  add.s32   %r241, %r241, -1;\n"
    "  setp.eq.s32   %p213, %r241, 0;\n"
    "  @%p213 bra   $L__BB0_93;\n"
    "  bra.uni   $L__BB0_62;\n"
    "\n"
    "$L__BB0_93:\n"
    "  mov.b32   %r160, %f97;\n"
    "  mov.u32   %r161, 31;\n"
    "  mov.u32   %r162, 16;\n"
    "  mov.u32   %r163, -1;\n"
    "  shfl.sync.bfly.b32   %r164|%p253, %r160, %r162, %r161, %r163;\n"
    "  mov.b32   %f47, %r164;\n"
    "  shfl.sync.bfly.b32   %r97|%p254, %r251, %r162, %r161, %r163;\n"
    "  setp.nan.f32   %p365, %f47, %f47;\n"
    "  setp.nan.f32   %p255, %f97, %f97;\n"
    "  xor.pred    %p256, %p255, %p365;\n"
    "  @%p256 bra   $L__BB0_97;\n"
    "\n"
    "  setp.nan.f32   %p257, %f47, %f47;\n"
    "  @%p257 bra   $L__BB0_96;\n"
    "\n"
    "  setp.lt.f32   %p258, %f97, %f47;\n"
    "  setp.lt.s32   %p259, %r97, %r251;\n"
    "  setp.eq.f32   %p260, %f97, %f47;\n"
    "  and.pred    %p261, %p260, %p259;\n"
    "  or.pred    %p365, %p258, %p261;\n"
    "  bra.uni   $L__BB0_97;\n"
    "\n"
    "$L__BB0_96:\n"
    "  setp.lt.s32   %p365, %r97, %r251;\n"
    "\n"
    "$L__BB0_97:\n"
    "  selp.f32   %f48, %f47, %f97, %p365;\n"
    "  mov.b32   %r165, %f48;\n"
    "  mov.u32   %r167, 8;\n"
    "  shfl.sync.bfly.b32   %r169|%p262, %r165, %r167, %r161, %r163;\n"
    "  mov.b32   %f49, %r169;\n"
    "  selp.b32   %r98, %r97, %r251, %p365;\n"
    "  shfl.sync.bfly.b32   %r99|%p263, %r98, %r167, %r161, %r163;\n"
    "  setp.nan.f32   %p366, %f49, %f49;\n"
    "  setp.nan.f32   %p264, %f48, %f48;\n"
    "  xor.pred    %p265, %p264, %p366;\n"
    "  @%p265 bra   $L__BB0_101;\n"
    "\n"
    "  setp.nan.f32   %p266, %f49, %f49;\n"
    "  @%p266 bra   $L__BB0_100;\n"
    "\n"
    "  setp.lt.f32   %p267, %f48, %f49;\n"
    "  setp.lt.s32   %p268, %r99, %r98;\n"
    "  setp.eq.f32   %p269, %f48, %f49;\n"
    "  and.pred    %p270, %p269, %p268;\n"
    "  or.pred    %p366, %p267, %p270;\n"
    "  bra.uni   $L__BB0_101;\n"
    "\n"
    "$L__BB0_100:\n"
    "  setp.lt.s32   %p366, %r99, %r98;\n"
    "\n"
    "$L__BB0_101:\n"
    "  selp.f32   %f50, %f49, %f48, %p366;\n"
    "  mov.b32   %r170, %f50;\n"
    "  mov.u32   %r171, 31;\n"
    "  mov.u32   %r172, 4;\n"
    "  mov.u32   %r173, -1;\n"
    "  shfl.sync.bfly.b32   %r174|%p271, %r170, %r172, %r171, %r173;\n"
    "  mov.b32   %f51, %r174;\n"
    "  selp.b32   %r100, %r99, %r98, %p366;\n"
    "  shfl.sync.bfly.b32   %r101|%p272, %r100, %r172, %r171, %r173;\n"
    "  setp.nan.f32   %p367, %f51, %f51;\n"
    "  setp.nan.f32   %p273, %f50, %f50;\n"
    "  xor.pred    %p274, %p273, %p367;\n"
    "  @%p274 bra   $L__BB0_105;\n"
    "\n"
    "  setp.nan.f32   %p275, %f51, %f51;\n"
    "  @%p275 bra   $L__BB0_104;\n"
    "\n"
    "  setp.lt.f32   %p276, %f50, %f51;\n"
    "  setp.lt.s32   %p277, %r101, %r100;\n"
    "  setp.eq.f32   %p278, %f50, %f51;\n"
    "  and.pred    %p279, %p278, %p277;\n"
    "  or.pred    %p367, %p276, %p279;\n"
    "  bra.uni   $L__BB0_105;\n"
    "\n"
    "$L__BB0_104:\n"
    "  setp.lt.s32   %p367, %r101, %r100;\n"
    "\n"
    "$L__BB0_105:\n"
    "  selp.f32   %f52, %f51, %f50, %p367;\n"
    "  mov.b32   %r175, %f52;\n"
    "  mov.u32   %r177, 2;\n"
    "  shfl.sync.bfly.b32   %r179|%p280, %r175, %r177, %r171, %r173;\n"
    "  mov.b32   %f53, %r179;\n"
    "  selp.b32   %r102, %r101, %r100, %p367;\n"
    "  shfl.sync.bfly.b32   %r103|%p281, %r102, %r177, %r171, %r173;\n"
    "  setp.nan.f32   %p368, %f53, %f53;\n"
    "  setp.nan.f32   %p282, %f52, %f52;\n"
    "  xor.pred    %p283, %p282, %p368;\n"
    "  @%p283 bra   $L__BB0_109;\n"
    "\n"
    "  setp.nan.f32   %p284, %f53, %f53;\n"
    "  @%p284 bra   $L__BB0_108;\n"
    "\n"
    "  setp.lt.f32   %p285, %f52, %f53;\n"
    "  setp.lt.s32   %p286, %r103, %r102;\n"
    "  setp.eq.f32   %p287, %f52, %f53;\n"
    "  and.pred    %p288, %p287, %p286;\n"
    "  or.pred    %p368, %p285, %p288;\n"
    "  bra.uni   $L__BB0_109;\n"
    "\n"
    "$L__BB0_108:\n"
    "  setp.lt.s32   %p368, %r103, %r102;\n"
    "\n"
    "$L__BB0_109:\n"
    "  selp.f32   %f54, %f53, %f52, %p368;\n"
    "  mov.b32   %r180, %f54;\n"
    "  mov.u32   %r181, 31;\n"
    "  mov.u32   %r182, 1;\n"
    "  mov.u32   %r183, -1;\n"
    "  shfl.sync.bfly.b32   %r184|%p289, %r180, %r182, %r181, %r183;\n"
    "  mov.b32   %f55, %r184;\n"
    "  selp.b32   %r104, %r103, %r102, %p368;\n"
    "  shfl.sync.bfly.b32   %r105|%p290, %r104, %r182, %r181, %r183;\n"
    "  setp.nan.f32   %p369, %f55, %f55;\n"
    "  setp.nan.f32   %p291, %f54, %f54;\n"
    "  xor.pred    %p292, %p291, %p369;\n"
    "  @%p292 bra   $L__BB0_113;\n"
    "\n"
    "  setp.nan.f32   %p293, %f55, %f55;\n"
    "  @%p293 bra   $L__BB0_112;\n"
    "\n"
    "  setp.lt.f32   %p294, %f54, %f55;\n"
    "  setp.lt.s32   %p295, %r105, %r104;\n"
    "  setp.eq.f32   %p296, %f54, %f55;\n"
    "  and.pred    %p297, %p296, %p295;\n"
    "  or.pred    %p369, %p294, %p297;\n"
    "  bra.uni   $L__BB0_113;\n"
    "\n"
    "$L__BB0_112:\n"
    "  setp.lt.s32   %p369, %r105, %r104;\n"
    "\n"
    "$L__BB0_113:\n"
    "  selp.b32   %r106, %r105, %r104, %p369;\n"
    "  selp.f32   %f56, %f55, %f54, %p369;\n"
    "  and.b32    %r107, %r4, 31;\n"
    "  shr.u32   %r108, %r4, 5;\n"
    "  setp.ne.s32   %p298, %r107, 0;\n"
    "  @%p298 bra   $L__BB0_115;\n"
    "\n"
    "  shl.b32   %r186, %r108, 2;\n"
    "  mov.u32   %r187, _ZZ18alien_sk_argmax_p1E3shv;\n"
    "  add.s32   %r188, %r187, %r186;\n"
    "  st.shared.f32   [%r188], %f56;\n"
    "  mov.u32   %r189, _ZZ18alien_sk_argmax_p1E3shi;\n"
    "  add.s32   %r190, %r189, %r186;\n"
    "  st.shared.u32   [%r190], %r106;\n"
    "\n"
    "$L__BB0_115:\n"
    "  bar.sync   0;\n"
    "  setp.ne.s32   %p299, %r108, 0;\n"
    "  @%p299 bra   $L__BB0_140;\n"
    "\n"
    "  setp.gt.u32   %p300, %r107, 7;\n"
    "  mov.u32   %r252, 2147483647;\n"
    "  mov.f32   %f98, 0fFF800000;\n"
    "  @%p300 bra   $L__BB0_118;\n"
    "\n"
    "  shl.b32   %r192, %r107, 2;\n"
    "  mov.u32   %r193, _ZZ18alien_sk_argmax_p1E3shv;\n"
    "  add.s32   %r194, %r193, %r192;\n"
    "  ld.shared.f32   %f98, [%r194];\n"
    "  mov.u32   %r195, _ZZ18alien_sk_argmax_p1E3shi;\n"
    "  add.s32   %r196, %r195, %r192;\n"
    "  ld.shared.u32   %r252, [%r196];\n"
    "\n"
    "$L__BB0_118:\n"
    "  mov.b32   %r197, %f98;\n"
    "  mov.u32   %r198, 31;\n"
    "  mov.u32   %r199, 16;\n"
    "  mov.u32   %r200, -1;\n"
    "  shfl.sync.bfly.b32   %r201|%p301, %r197, %r199, %r198, %r200;\n"
    "  mov.b32   %f59, %r201;\n"
    "  shfl.sync.bfly.b32   %r111|%p302, %r252, %r199, %r198, %r200;\n"
    "  setp.nan.f32   %p370, %f59, %f59;\n"
    "  setp.nan.f32   %p303, %f98, %f98;\n"
    "  xor.pred    %p304, %p303, %p370;\n"
    "  @%p304 bra   $L__BB0_122;\n"
    "\n"
    "  setp.nan.f32   %p305, %f59, %f59;\n"
    "  @%p305 bra   $L__BB0_121;\n"
    "\n"
    "  setp.lt.f32   %p306, %f98, %f59;\n"
    "  setp.lt.s32   %p307, %r111, %r252;\n"
    "  setp.eq.f32   %p308, %f98, %f59;\n"
    "  and.pred    %p309, %p308, %p307;\n"
    "  or.pred    %p370, %p306, %p309;\n"
    "  bra.uni   $L__BB0_122;\n"
    "\n"
    "$L__BB0_121:\n"
    "  setp.lt.s32   %p370, %r111, %r252;\n"
    "\n"
    "$L__BB0_122:\n"
    "  selp.f32   %f60, %f59, %f98, %p370;\n"
    "  mov.b32   %r202, %f60;\n"
    "  mov.u32   %r204, 8;\n"
    "  shfl.sync.bfly.b32   %r206|%p310, %r202, %r204, %r198, %r200;\n"
    "  mov.b32   %f61, %r206;\n"
    "  selp.b32   %r112, %r111, %r252, %p370;\n"
    "  shfl.sync.bfly.b32   %r113|%p311, %r112, %r204, %r198, %r200;\n"
    "  setp.nan.f32   %p371, %f61, %f61;\n"
    "  setp.nan.f32   %p312, %f60, %f60;\n"
    "  xor.pred    %p313, %p312, %p371;\n"
    "  @%p313 bra   $L__BB0_126;\n"
    "\n"
    "  setp.nan.f32   %p314, %f61, %f61;\n"
    "  @%p314 bra   $L__BB0_125;\n"
    "\n"
    "  setp.lt.f32   %p315, %f60, %f61;\n"
    "  setp.lt.s32   %p316, %r113, %r112;\n"
    "  setp.eq.f32   %p317, %f60, %f61;\n"
    "  and.pred    %p318, %p317, %p316;\n"
    "  or.pred    %p371, %p315, %p318;\n"
    "  bra.uni   $L__BB0_126;\n"
    "\n"
    "$L__BB0_125:\n"
    "  setp.lt.s32   %p371, %r113, %r112;\n"
    "\n"
    "$L__BB0_126:\n"
    "  selp.f32   %f62, %f61, %f60, %p371;\n"
    "  mov.b32   %r207, %f62;\n"
    "  mov.u32   %r208, 31;\n"
    "  mov.u32   %r209, 4;\n"
    "  mov.u32   %r210, -1;\n"
    "  shfl.sync.bfly.b32   %r211|%p319, %r207, %r209, %r208, %r210;\n"
    "  mov.b32   %f63, %r211;\n"
    "  selp.b32   %r114, %r113, %r112, %p371;\n"
    "  shfl.sync.bfly.b32   %r115|%p320, %r114, %r209, %r208, %r210;\n"
    "  setp.nan.f32   %p372, %f63, %f63;\n"
    "  setp.nan.f32   %p321, %f62, %f62;\n"
    "  xor.pred    %p322, %p321, %p372;\n"
    "  @%p322 bra   $L__BB0_130;\n"
    "\n"
    "  setp.nan.f32   %p323, %f63, %f63;\n"
    "  @%p323 bra   $L__BB0_129;\n"
    "\n"
    "  setp.lt.f32   %p324, %f62, %f63;\n"
    "  setp.lt.s32   %p325, %r115, %r114;\n"
    "  setp.eq.f32   %p326, %f62, %f63;\n"
    "  and.pred    %p327, %p326, %p325;\n"
    "  or.pred    %p372, %p324, %p327;\n"
    "  bra.uni   $L__BB0_130;\n"
    "\n"
    "$L__BB0_129:\n"
    "  setp.lt.s32   %p372, %r115, %r114;\n"
    "\n"
    "$L__BB0_130:\n"
    "  selp.f32   %f64, %f63, %f62, %p372;\n"
    "  mov.b32   %r212, %f64;\n"
    "  mov.u32   %r214, 2;\n"
    "  shfl.sync.bfly.b32   %r216|%p328, %r212, %r214, %r208, %r210;\n"
    "  mov.b32   %f65, %r216;\n"
    "  selp.b32   %r116, %r115, %r114, %p372;\n"
    "  shfl.sync.bfly.b32   %r117|%p329, %r116, %r214, %r208, %r210;\n"
    "  setp.nan.f32   %p373, %f65, %f65;\n"
    "  setp.nan.f32   %p330, %f64, %f64;\n"
    "  xor.pred    %p331, %p330, %p373;\n"
    "  @%p331 bra   $L__BB0_134;\n"
    "\n"
    "  setp.nan.f32   %p332, %f65, %f65;\n"
    "  @%p332 bra   $L__BB0_133;\n"
    "\n"
    "  setp.lt.f32   %p333, %f64, %f65;\n"
    "  setp.lt.s32   %p334, %r117, %r116;\n"
    "  setp.eq.f32   %p335, %f64, %f65;\n"
    "  and.pred    %p336, %p335, %p334;\n"
    "  or.pred    %p373, %p333, %p336;\n"
    "  bra.uni   $L__BB0_134;\n"
    "\n"
    "$L__BB0_133:\n"
    "  setp.lt.s32   %p373, %r117, %r116;\n"
    "\n"
    "$L__BB0_134:\n"
    "  selp.f32   %f66, %f65, %f64, %p373;\n"
    "  mov.b32   %r217, %f66;\n"
    "  mov.u32   %r218, 31;\n"
    "  mov.u32   %r219, 1;\n"
    "  mov.u32   %r220, -1;\n"
    "  shfl.sync.bfly.b32   %r221|%p337, %r217, %r219, %r218, %r220;\n"
    "  mov.b32   %f67, %r221;\n"
    "  selp.b32   %r118, %r117, %r116, %p373;\n"
    "  shfl.sync.bfly.b32   %r119|%p338, %r118, %r219, %r218, %r220;\n"
    "  setp.nan.f32   %p374, %f67, %f67;\n"
    "  setp.nan.f32   %p339, %f66, %f66;\n"
    "  xor.pred    %p340, %p339, %p374;\n"
    "  @%p340 bra   $L__BB0_138;\n"
    "\n"
    "  setp.nan.f32   %p341, %f67, %f67;\n"
    "  @%p341 bra   $L__BB0_137;\n"
    "\n"
    "  setp.lt.f32   %p342, %f66, %f67;\n"
    "  setp.lt.s32   %p343, %r119, %r118;\n"
    "  setp.eq.f32   %p344, %f66, %f67;\n"
    "  and.pred    %p345, %p344, %p343;\n"
    "  or.pred    %p374, %p342, %p345;\n"
    "  bra.uni   $L__BB0_138;\n"
    "\n"
    "$L__BB0_137:\n"
    "  setp.lt.s32   %p374, %r119, %r118;\n"
    "\n"
    "$L__BB0_138:\n"
    "  selp.b32   %r120, %r119, %r118, %p374;\n"
    "  selp.f32   %f68, %f67, %f66, %p374;\n"
    "  @%p298 bra   $L__BB0_140;\n"
    "\n"
    "  cvt.s64.s32   %rd53, %r121;\n"
    "  mul.lo.s64   %rd54, %rd53, %rd2;\n"
    "  cvt.s64.s32   %rd55, %r125;\n"
    "  add.s64   %rd56, %rd54, %rd55;\n"
    "  cvta.to.global.u64   %rd57, %rd25;\n"
    "  shl.b64   %rd58, %rd56, 2;\n"
    "  add.s64   %rd59, %rd57, %rd58;\n"
    "  st.global.f32   [%rd59], %f68;\n"
    "  cvta.to.global.u64   %rd60, %rd26;\n"
    "  add.s64   %rd61, %rd60, %rd58;\n"
    "  st.global.u32   [%rd61], %r120;\n"
    "\n"
    "$L__BB0_140:\n"
    "  ret;\n"
    "\n"
    "}\n"
    ".visible .entry alien_sk_argmax_p2(\n"
    "  .param .u64 alien_sk_argmax_p2_param_0,\n"
    "  .param .u64 alien_sk_argmax_p2_param_1,\n"
    "  .param .u64 alien_sk_argmax_p2_param_2,\n"
    "  .param .u32 alien_sk_argmax_p2_param_3,\n"
    "  .param .u32 alien_sk_argmax_p2_param_4,\n"
    "  .param .u32 alien_sk_argmax_p2_param_5,\n"
    "  .param .u64 alien_sk_argmax_p2_param_6,\n"
    "  .param .u32 alien_sk_argmax_p2_param_7,\n"
    "  .param .u32 alien_sk_argmax_p2_param_8,\n"
    "  .param .u32 alien_sk_argmax_p2_param_9\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<144>;\n"
    "  .reg .f32   %f<34>;\n"
    "  .reg .b32   %r<95>;\n"
    "  .reg .b64   %rd<48>;\n"
    "\n"
    "\n"
    "  ld.param.u64   %rd21, [alien_sk_argmax_p2_param_0];\n"
    "  ld.param.u64   %rd19, [alien_sk_argmax_p2_param_1];\n"
    "  ld.param.u64   %rd22, [alien_sk_argmax_p2_param_2];\n"
    "  ld.param.u32   %r48, [alien_sk_argmax_p2_param_3];\n"
    "  ld.param.u32   %r43, [alien_sk_argmax_p2_param_4];\n"
    "  ld.param.u32   %r44, [alien_sk_argmax_p2_param_5];\n"
    "  ld.param.u64   %rd20, [alien_sk_argmax_p2_param_6];\n"
    "  ld.param.u32   %r45, [alien_sk_argmax_p2_param_7];\n"
    "  ld.param.u32   %r46, [alien_sk_argmax_p2_param_8];\n"
    "  ld.param.u32   %r47, [alien_sk_argmax_p2_param_9];\n"
    "  cvta.to.global.u64   %rd1, %rd21;\n"
    "  cvta.to.global.u64   %rd2, %rd22;\n"
    "  mov.u32   %r49, %ctaid.x;\n"
    "  shl.b32   %r50, %r49, 2;\n"
    "  mov.u32   %r1, %tid.x;\n"
    "  shr.u32   %r51, %r1, 5;\n"
    "  add.s32   %r2, %r50, %r51;\n"
    "  and.b32    %r3, %r1, 31;\n"
    "  setp.ge.s32   %p41, %r2, %r48;\n"
    "  @%p41 bra   $L__BB1_55;\n"
    "\n"
    "  setp.ge.s32   %p42, %r3, %r43;\n"
    "  mov.u32   %r93, 2147483647;\n"
    "  mov.f32   %f33, 0fFF800000;\n"
    "  @%p42 bra   $L__BB1_28;\n"
    "\n"
    "  cvt.s64.s32   %rd3, %r2;\n"
    "  not.b32   %r55, %r3;\n"
    "  add.s32   %r56, %r55, %r43;\n"
    "  shr.u32   %r4, %r56, 5;\n"
    "  add.s32   %r57, %r4, 1;\n"
    "  and.b32    %r92, %r57, 3;\n"
    "  setp.lt.u32   %p43, %r56, 96;\n"
    "  mov.f32   %f33, 0fFF800000;\n"
    "  mov.u32   %r93, 2147483647;\n"
    "  mov.u32   %r89, %r3;\n"
    "  @%p43 bra   $L__BB1_21;\n"
    "\n"
    "  sub.s32   %r85, %r4, %r92;\n"
    "  cvt.u64.u32   %rd23, %r1;\n"
    "  and.b64    %rd24, %rd23, 31;\n"
    "  cvt.s64.s32   %rd25, %r43;\n"
    "  mul.lo.s64   %rd26, %rd25, %rd3;\n"
    "  add.s64   %rd27, %rd26, %rd24;\n"
    "  shl.b64   %rd28, %rd27, 2;\n"
    "  add.s64   %rd45, %rd1, %rd28;\n"
    "  cvta.to.global.u64   %rd29, %rd19;\n"
    "  add.s64   %rd44, %rd29, %rd28;\n"
    "  mov.f32   %f33, 0fFF800000;\n"
    "  mov.u32   %r93, 2147483647;\n"
    "  mov.u32   %r89, %r3;\n"
    "\n"
    "$L__BB1_4:\n"
    "  ld.global.u32   %r10, [%rd44];\n"
    "  ld.global.f32   %f2, [%rd45];\n"
    "  setp.nan.f32   %p134, %f2, %f2;\n"
    "  setp.nan.f32   %p44, %f33, %f33;\n"
    "  xor.pred    %p45, %p44, %p134;\n"
    "  @%p45 bra   $L__BB1_8;\n"
    "\n"
    "  setp.nan.f32   %p46, %f2, %f2;\n"
    "  @%p46 bra   $L__BB1_7;\n"
    "\n"
    "  setp.gt.f32   %p47, %f2, %f33;\n"
    "  setp.lt.s32   %p48, %r10, %r93;\n"
    "  setp.eq.f32   %p49, %f2, %f33;\n"
    "  and.pred    %p50, %p49, %p48;\n"
    "  or.pred    %p134, %p47, %p50;\n"
    "  bra.uni   $L__BB1_8;\n"
    "\n"
    "$L__BB1_7:\n"
    "  setp.lt.s32   %p134, %r10, %r93;\n"
    "\n"
    "$L__BB1_8:\n"
    "  selp.b32   %r11, %r10, %r93, %p134;\n"
    "  ld.global.u32   %r12, [%rd44+128];\n"
    "  ld.global.f32   %f3, [%rd45+128];\n"
    "  setp.nan.f32   %p135, %f3, %f3;\n"
    "  selp.f32   %f4, %f2, %f33, %p134;\n"
    "  setp.nan.f32   %p51, %f4, %f4;\n"
    "  xor.pred    %p52, %p51, %p135;\n"
    "  @%p52 bra   $L__BB1_12;\n"
    "\n"
    "  setp.nan.f32   %p53, %f3, %f3;\n"
    "  @%p53 bra   $L__BB1_11;\n"
    "\n"
    "  setp.gt.f32   %p54, %f3, %f4;\n"
    "  setp.lt.s32   %p55, %r12, %r11;\n"
    "  setp.eq.f32   %p56, %f3, %f4;\n"
    "  and.pred    %p57, %p56, %p55;\n"
    "  or.pred    %p135, %p54, %p57;\n"
    "  bra.uni   $L__BB1_12;\n"
    "\n"
    "$L__BB1_11:\n"
    "  setp.lt.s32   %p135, %r12, %r11;\n"
    "\n"
    "$L__BB1_12:\n"
    "  selp.b32   %r13, %r12, %r11, %p135;\n"
    "  ld.global.u32   %r14, [%rd44+256];\n"
    "  ld.global.f32   %f5, [%rd45+256];\n"
    "  setp.nan.f32   %p136, %f5, %f5;\n"
    "  selp.f32   %f6, %f3, %f4, %p135;\n"
    "  setp.nan.f32   %p58, %f6, %f6;\n"
    "  xor.pred    %p59, %p58, %p136;\n"
    "  @%p59 bra   $L__BB1_16;\n"
    "\n"
    "  setp.nan.f32   %p60, %f5, %f5;\n"
    "  @%p60 bra   $L__BB1_15;\n"
    "\n"
    "  setp.gt.f32   %p61, %f5, %f6;\n"
    "  setp.lt.s32   %p62, %r14, %r13;\n"
    "  setp.eq.f32   %p63, %f5, %f6;\n"
    "  and.pred    %p64, %p63, %p62;\n"
    "  or.pred    %p136, %p61, %p64;\n"
    "  bra.uni   $L__BB1_16;\n"
    "\n"
    "$L__BB1_15:\n"
    "  setp.lt.s32   %p136, %r14, %r13;\n"
    "\n"
    "$L__BB1_16:\n"
    "  selp.b32   %r15, %r14, %r13, %p136;\n"
    "  ld.global.u32   %r16, [%rd44+384];\n"
    "  ld.global.f32   %f7, [%rd45+384];\n"
    "  setp.nan.f32   %p137, %f7, %f7;\n"
    "  selp.f32   %f8, %f5, %f6, %p136;\n"
    "  setp.nan.f32   %p65, %f8, %f8;\n"
    "  xor.pred    %p66, %p65, %p137;\n"
    "  @%p66 bra   $L__BB1_20;\n"
    "\n"
    "  setp.nan.f32   %p67, %f7, %f7;\n"
    "  @%p67 bra   $L__BB1_19;\n"
    "\n"
    "  setp.gt.f32   %p68, %f7, %f8;\n"
    "  setp.lt.s32   %p69, %r16, %r15;\n"
    "  setp.eq.f32   %p70, %f7, %f8;\n"
    "  and.pred    %p71, %p70, %p69;\n"
    "  or.pred    %p137, %p68, %p71;\n"
    "  bra.uni   $L__BB1_20;\n"
    "\n"
    "$L__BB1_19:\n"
    "  setp.lt.s32   %p137, %r16, %r15;\n"
    "\n"
    "$L__BB1_20:\n"
    "  selp.f32   %f33, %f7, %f8, %p137;\n"
    "  selp.b32   %r93, %r16, %r15, %p137;\n"
    "  add.s32   %r89, %r89, 128;\n"
    "  add.s64   %rd45, %rd45, 512;\n"
    "  add.s64   %rd44, %rd44, 512;\n"
    "  add.s32   %r85, %r85, -4;\n"
    "  setp.ne.s32   %p72, %r85, -1;\n"
    "  @%p72 bra   $L__BB1_4;\n"
    "\n"
    "$L__BB1_21:\n"
    "  setp.eq.s32   %p73, %r92, 0;\n"
    "  @%p73 bra   $L__BB1_28;\n"
    "\n"
    "  cvt.s64.s32   %rd30, %r43;\n"
    "  mul.lo.s64   %rd31, %rd30, %rd3;\n"
    "  cvt.s64.s32   %rd32, %r89;\n"
    "  add.s64   %rd33, %rd31, %rd32;\n"
    "  cvta.to.global.u64   %rd34, %rd19;\n"
    "  shl.b64   %rd35, %rd33, 2;\n"
    "  add.s64   %rd47, %rd34, %rd35;\n"
    "  add.s64   %rd46, %rd1, %rd35;\n"
    "\n"
    "$L__BB1_23:\n"
    "  .pragma \"nounroll\";\n"
    "  ld.global.u32   %r25, [%rd47];\n"
    "  ld.global.f32   %f13, [%rd46];\n"
    "  setp.nan.f32   %p138, %f13, %f13;\n"
    "  setp.nan.f32   %p74, %f33, %f33;\n"
    "  xor.pred    %p75, %p74, %p138;\n"
    "  @%p75 bra   $L__BB1_27;\n"
    "\n"
    "  setp.nan.f32   %p76, %f13, %f13;\n"
    "  @%p76 bra   $L__BB1_26;\n"
    "\n"
    "  setp.gt.f32   %p77, %f13, %f33;\n"
    "  setp.lt.s32   %p78, %r25, %r93;\n"
    "  setp.eq.f32   %p79, %f13, %f33;\n"
    "  and.pred    %p80, %p79, %p78;\n"
    "  or.pred    %p138, %p77, %p80;\n"
    "  bra.uni   $L__BB1_27;\n"
    "\n"
    "$L__BB1_26:\n"
    "  setp.lt.s32   %p138, %r25, %r93;\n"
    "\n"
    "$L__BB1_27:\n"
    "  selp.f32   %f33, %f13, %f33, %p138;\n"
    "  selp.b32   %r93, %r25, %r93, %p138;\n"
    "  add.s64   %rd47, %rd47, 128;\n"
    "  add.s64   %rd46, %rd46, 128;\n"
    "  add.s32   %r92, %r92, -1;\n"
    "  setp.ne.s32   %p81, %r92, 0;\n"
    "  @%p81 bra   $L__BB1_23;\n"
    "\n"
    "$L__BB1_28:\n"
    "  mov.b32   %r59, %f33;\n"
    "  mov.u32   %r60, 31;\n"
    "  mov.u32   %r61, 16;\n"
    "  mov.u32   %r62, -1;\n"
    "  shfl.sync.bfly.b32   %r63|%p82, %r59, %r61, %r60, %r62;\n"
    "  mov.b32   %f16, %r63;\n"
    "  shfl.sync.bfly.b32   %r29|%p83, %r93, %r61, %r60, %r62;\n"
    "  setp.nan.f32   %p139, %f16, %f16;\n"
    "  setp.nan.f32   %p84, %f33, %f33;\n"
    "  xor.pred    %p85, %p84, %p139;\n"
    "  @%p85 bra   $L__BB1_32;\n"
    "\n"
    "  setp.nan.f32   %p86, %f16, %f16;\n"
    "  @%p86 bra   $L__BB1_31;\n"
    "\n"
    "  setp.lt.f32   %p87, %f33, %f16;\n"
    "  setp.lt.s32   %p88, %r29, %r93;\n"
    "  setp.eq.f32   %p89, %f33, %f16;\n"
    "  and.pred    %p90, %p89, %p88;\n"
    "  or.pred    %p139, %p87, %p90;\n"
    "  bra.uni   $L__BB1_32;\n"
    "\n"
    "$L__BB1_31:\n"
    "  setp.lt.s32   %p139, %r29, %r93;\n"
    "\n"
    "$L__BB1_32:\n"
    "  selp.f32   %f17, %f16, %f33, %p139;\n"
    "  mov.b32   %r64, %f17;\n"
    "  mov.u32   %r66, 8;\n"
    "  shfl.sync.bfly.b32   %r68|%p91, %r64, %r66, %r60, %r62;\n"
    "  mov.b32   %f18, %r68;\n"
    "  selp.b32   %r30, %r29, %r93, %p139;\n"
    "  shfl.sync.bfly.b32   %r31|%p92, %r30, %r66, %r60, %r62;\n"
    "  setp.nan.f32   %p140, %f18, %f18;\n"
    "  setp.nan.f32   %p93, %f17, %f17;\n"
    "  xor.pred    %p94, %p93, %p140;\n"
    "  @%p94 bra   $L__BB1_36;\n"
    "\n"
    "  setp.nan.f32   %p95, %f18, %f18;\n"
    "  @%p95 bra   $L__BB1_35;\n"
    "\n"
    "  setp.lt.f32   %p96, %f17, %f18;\n"
    "  setp.lt.s32   %p97, %r31, %r30;\n"
    "  setp.eq.f32   %p98, %f17, %f18;\n"
    "  and.pred    %p99, %p98, %p97;\n"
    "  or.pred    %p140, %p96, %p99;\n"
    "  bra.uni   $L__BB1_36;\n"
    "\n"
    "$L__BB1_35:\n"
    "  setp.lt.s32   %p140, %r31, %r30;\n"
    "\n"
    "$L__BB1_36:\n"
    "  selp.f32   %f19, %f18, %f17, %p140;\n"
    "  mov.b32   %r69, %f19;\n"
    "  mov.u32   %r70, 31;\n"
    "  mov.u32   %r71, 4;\n"
    "  mov.u32   %r72, -1;\n"
    "  shfl.sync.bfly.b32   %r73|%p100, %r69, %r71, %r70, %r72;\n"
    "  mov.b32   %f20, %r73;\n"
    "  selp.b32   %r32, %r31, %r30, %p140;\n"
    "  shfl.sync.bfly.b32   %r33|%p101, %r32, %r71, %r70, %r72;\n"
    "  setp.nan.f32   %p141, %f20, %f20;\n"
    "  setp.nan.f32   %p102, %f19, %f19;\n"
    "  xor.pred    %p103, %p102, %p141;\n"
    "  @%p103 bra   $L__BB1_40;\n"
    "\n"
    "  setp.nan.f32   %p104, %f20, %f20;\n"
    "  @%p104 bra   $L__BB1_39;\n"
    "\n"
    "  setp.lt.f32   %p105, %f19, %f20;\n"
    "  setp.lt.s32   %p106, %r33, %r32;\n"
    "  setp.eq.f32   %p107, %f19, %f20;\n"
    "  and.pred    %p108, %p107, %p106;\n"
    "  or.pred    %p141, %p105, %p108;\n"
    "  bra.uni   $L__BB1_40;\n"
    "\n"
    "$L__BB1_39:\n"
    "  setp.lt.s32   %p141, %r33, %r32;\n"
    "\n"
    "$L__BB1_40:\n"
    "  selp.f32   %f21, %f20, %f19, %p141;\n"
    "  mov.b32   %r74, %f21;\n"
    "  mov.u32   %r76, 2;\n"
    "  shfl.sync.bfly.b32   %r78|%p109, %r74, %r76, %r70, %r72;\n"
    "  mov.b32   %f22, %r78;\n"
    "  selp.b32   %r34, %r33, %r32, %p141;\n"
    "  shfl.sync.bfly.b32   %r35|%p110, %r34, %r76, %r70, %r72;\n"
    "  setp.nan.f32   %p142, %f22, %f22;\n"
    "  setp.nan.f32   %p111, %f21, %f21;\n"
    "  xor.pred    %p112, %p111, %p142;\n"
    "  @%p112 bra   $L__BB1_44;\n"
    "\n"
    "  setp.nan.f32   %p113, %f22, %f22;\n"
    "  @%p113 bra   $L__BB1_43;\n"
    "\n"
    "  setp.lt.f32   %p114, %f21, %f22;\n"
    "  setp.lt.s32   %p115, %r35, %r34;\n"
    "  setp.eq.f32   %p116, %f21, %f22;\n"
    "  and.pred    %p117, %p116, %p115;\n"
    "  or.pred    %p142, %p114, %p117;\n"
    "  bra.uni   $L__BB1_44;\n"
    "\n"
    "$L__BB1_43:\n"
    "  setp.lt.s32   %p142, %r35, %r34;\n"
    "\n"
    "$L__BB1_44:\n"
    "  selp.f32   %f23, %f22, %f21, %p142;\n"
    "  mov.b32   %r79, %f23;\n"
    "  mov.u32   %r80, 31;\n"
    "  mov.u32   %r81, 1;\n"
    "  mov.u32   %r82, -1;\n"
    "  shfl.sync.bfly.b32   %r83|%p118, %r79, %r81, %r80, %r82;\n"
    "  mov.b32   %f24, %r83;\n"
    "  selp.b32   %r36, %r35, %r34, %p142;\n"
    "  shfl.sync.bfly.b32   %r37|%p119, %r36, %r81, %r80, %r82;\n"
    "  setp.nan.f32   %p143, %f24, %f24;\n"
    "  setp.nan.f32   %p120, %f23, %f23;\n"
    "  xor.pred    %p121, %p120, %p143;\n"
    "  @%p121 bra   $L__BB1_48;\n"
    "\n"
    "  setp.nan.f32   %p122, %f24, %f24;\n"
    "  @%p122 bra   $L__BB1_47;\n"
    "\n"
    "  setp.lt.f32   %p123, %f23, %f24;\n"
    "  setp.lt.s32   %p124, %r37, %r36;\n"
    "  setp.eq.f32   %p125, %f23, %f24;\n"
    "  and.pred    %p126, %p125, %p124;\n"
    "  or.pred    %p143, %p123, %p126;\n"
    "  bra.uni   $L__BB1_48;\n"
    "\n"
    "$L__BB1_47:\n"
    "  setp.lt.s32   %p143, %r37, %r36;\n"
    "\n"
    "$L__BB1_48:\n"
    "  selp.b32   %r38, %r37, %r36, %p143;\n"
    "  setp.ne.s32   %p127, %r3, 0;\n"
    "  @%p127 bra   $L__BB1_55;\n"
    "\n"
    "  setp.eq.s64   %p128, %rd20, 0;\n"
    "  mov.u32   %r94, 0;\n"
    "  @%p128 bra   $L__BB1_51;\n"
    "\n"
    "  cvta.to.global.u64   %rd36, %rd20;\n"
    "  ld.global.u32   %r94, [%rd36];\n"
    "\n"
    "$L__BB1_51:\n"
    "  setp.eq.s32   %p129, %r38, 2147483647;\n"
    "  selp.b32   %r41, 0, %r38, %p129;\n"
    "  add.s32   %r42, %r94, %r45;\n"
    "  setp.lt.s32   %p130, %r42, 0;\n"
    "  setp.ge.s32   %p131, %r42, %r46;\n"
    "  or.pred    %p132, %p130, %p131;\n"
    "  @%p132 bra   $L__BB1_55;\n"
    "\n"
    "  mul.wide.s32   %rd37, %r44, %r2;\n"
    "  cvt.s64.s32   %rd38, %r42;\n"
    "  add.s64   %rd18, %rd37, %rd38;\n"
    "  setp.eq.s32   %p133, %r47, 0;\n"
    "  @%p133 bra   $L__BB1_54;\n"
    "\n"
    "  cvt.s64.s32   %rd39, %r41;\n"
    "  shl.b64   %rd40, %rd18, 3;\n"
    "  add.s64   %rd41, %rd2, %rd40;\n"
    "  st.global.u64   [%rd41], %rd39;\n"
    "  bra.uni   $L__BB1_55;\n"
    "\n"
    "$L__BB1_54:\n"
    "  shl.b64   %rd42, %rd18, 2;\n"
    "  add.s64   %rd43, %rd2, %rd42;\n"
    "  st.global.u32   [%rd43], %r41;\n"
    "\n"
    "$L__BB1_55:\n"
    "  ret;\n"
    "\n"
    "}\n"
    ".visible .entry alien_sk_bf16_w4(\n"
    "  .param .u64 alien_sk_bf16_w4_param_0,\n"
    "  .param .u64 alien_sk_bf16_w4_param_1,\n"
    "  .param .u64 alien_sk_bf16_w4_param_2,\n"
    "  .param .u64 alien_sk_bf16_w4_param_3,\n"
    "  .param .u64 alien_sk_bf16_w4_param_4,\n"
    "  .param .u32 alien_sk_bf16_w4_param_5,\n"
    "  .param .u32 alien_sk_bf16_w4_param_6,\n"
    "  .param .u32 alien_sk_bf16_w4_param_7,\n"
    "  .param .u32 alien_sk_bf16_w4_param_8,\n"
    "  .param .u32 alien_sk_bf16_w4_param_9\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<91>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<234>;\n"
    "  .reg .b32   %r<454>;\n"
    "  .reg .b64   %rd<130>;\n"
    "  .shared .align 16 .b8 _ZZ12sk_bf16_bodyILi4ELi4EEvPKtS1_PvPfPjiiiiiE3red[1536];\n"
    "\n"
    "  ld.param.u64   %rd30, [alien_sk_bf16_w4_param_0];\n"
    "  ld.param.u64   %rd31, [alien_sk_bf16_w4_param_1];\n"
    "  ld.param.u64   %rd33, [alien_sk_bf16_w4_param_3];\n"
    "  ld.param.u32   %r156, [alien_sk_bf16_w4_param_5];\n"
    "  ld.param.u32   %r157, [alien_sk_bf16_w4_param_6];\n"
    "  ld.param.u32   %r158, [alien_sk_bf16_w4_param_7];\n"
    "  ld.param.u32   %r159, [alien_sk_bf16_w4_param_8];\n"
    "  mov.u32   %r1, %tid.x;\n"
    "  and.b32    %r161, %r1, 31;\n"
    "  shr.u32   %r2, %r161, 2;\n"
    "  mov.u32   %r162, %ctaid.x;\n"
    "  shl.b32   %r163, %r162, 4;\n"
    "  or.b32    %r3, %r2, %r163;\n"
    "  or.b32    %r4, %r3, 8;\n"
    "  shr.s32   %r164, %r158, 3;\n"
    "  add.s32   %r165, %r164, 3;\n"
    "  shr.s32   %r166, %r165, 2;\n"
    "  cvt.s64.s32   %rd1, %r166;\n"
    "  mov.u32   %r167, %ctaid.y;\n"
    "  cvt.s64.s32   %rd2, %r167;\n"
    "  mul.wide.s32   %rd3, %r166, %r167;\n"
    "  cvt.s64.s32   %rd4, %r159;\n"
    "  or.b64    %rd35, %rd3, %rd4;\n"
    "  and.b64    %rd36, %rd35, -4294967296;\n"
    "  setp.eq.s64   %p6, %rd36, 0;\n"
    "  @%p6 bra   $L__BB2_2;\n"
    "\n"
    "  div.s64   %rd126, %rd3, %rd4;\n"
    "  bra.uni   $L__BB2_3;\n"
    "\n"
    "$L__BB2_2:\n"
    "  cvt.u32.u64   %r168, %rd4;\n"
    "  cvt.u32.u64   %r169, %rd3;\n"
    "  div.u32   %r170, %r169, %r168;\n"
    "  cvt.u64.u32   %rd126, %r170;\n"
    "\n"
    "$L__BB2_3:\n"
    "  cvt.u32.u64   %r171, %rd2;\n"
    "  add.s32   %r172, %r171, 1;\n"
    "  cvt.s64.s32   %rd37, %r172;\n"
    "  mul.lo.s64   %rd8, %rd1, %rd37;\n"
    "  or.b64    %rd38, %rd8, %rd4;\n"
    "  and.b64    %rd39, %rd38, -4294967296;\n"
    "  setp.eq.s64   %p7, %rd39, 0;\n"
    "  @%p7 bra   $L__BB2_5;\n"
    "\n"
    "  div.s64   %rd127, %rd8, %rd4;\n"
    "  bra.uni   $L__BB2_6;\n"
    "\n"
    "$L__BB2_5:\n"
    "  cvt.u32.u64   %r173, %rd4;\n"
    "  cvt.u32.u64   %r174, %rd8;\n"
    "  div.u32   %r175, %r174, %r173;\n"
    "  cvt.u64.u32   %rd127, %r175;\n"
    "\n"
    "$L__BB2_6:\n"
    "  shr.u32   %r176, %r1, 5;\n"
    "  cvt.u32.u64   %r177, %rd126;\n"
    "  add.s32   %r400, %r176, %r177;\n"
    "  cvt.u32.u64   %r6, %rd127;\n"
    "  setp.ge.s32   %p8, %r400, %r6;\n"
    "  mov.f32   %f205, 0f00000000;\n"
    "  mov.f32   %f204, %f205;\n"
    "  mov.f32   %f203, %f205;\n"
    "  mov.f32   %f202, %f205;\n"
    "  @%p8 bra   $L__BB2_33;\n"
    "\n"
    "  cvt.s64.s32   %rd40, %r158;\n"
    "  setp.lt.s32   %p9, %r3, %r157;\n"
    "  selp.b32   %r178, %r3, 0, %p9;\n"
    "  mul.wide.s32   %rd41, %r178, %r158;\n"
    "  shl.b64   %rd42, %rd41, 1;\n"
    "  add.s64   %rd12, %rd31, %rd42;\n"
    "  setp.lt.s32   %p10, %r4, %r157;\n"
    "  selp.b32   %r179, %r4, 0, %p10;\n"
    "  mul.wide.s32   %rd43, %r179, %r158;\n"
    "  shl.b64   %rd44, %rd43, 1;\n"
    "  add.s64   %rd13, %rd31, %rd44;\n"
    "  setp.lt.s32   %p11, %r2, %r156;\n"
    "  selp.b32   %r180, %r2, 0, %p11;\n"
    "  cvt.u64.u32   %rd45, %r180;\n"
    "  mul.lo.s64   %rd46, %rd45, %rd40;\n"
    "  shl.b64   %rd47, %rd46, 1;\n"
    "  add.s64   %rd14, %rd30, %rd47;\n"
    "  and.b32    %r181, %r1, 3;\n"
    "  bfi.b32   %r399, %r400, %r181, 2, 30;\n"
    "  mov.f32   %f202, 0f00000000;\n"
    "  mov.f32   %f203, %f202;\n"
    "  mov.f32   %f204, %f202;\n"
    "  mov.f32   %f205, %f202;\n"
    "\n"
    "$L__BB2_8:\n"
    "  setp.lt.s32   %p12, %r399, %r164;\n"
    "  setp.lt.s32   %p13, %r400, %r6;\n"
    "  and.pred    %p1, %p13, %p12;\n"
    "  not.pred   %p14, %p1;\n"
    "  setp.ge.s32   %p15, %r3, %r157;\n"
    "  mov.u32   %r405, 0;\n"
    "  or.pred    %p16, %p15, %p14;\n"
    "  mov.u32   %r401, %r405;\n"
    "  mov.u32   %r402, %r405;\n"
    "  mov.u32   %r403, %r405;\n"
    "  mov.u32   %r404, %r405;\n"
    "  @%p16 bra   $L__BB2_10;\n"
    "\n"
    "  mul.wide.s32   %rd49, %r399, 16;\n"
    "  add.s64   %rd48, %rd12, %rd49;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r401,%r402,%r403,%r404}, [%rd48];\n"
    "\n"
    "$L__BB2_10:\n"
    "  setp.ge.s32   %p17, %r4, %r157;\n"
    "  or.pred    %p19, %p17, %p14;\n"
    "  mov.u32   %r406, %r405;\n"
    "  mov.u32   %r407, %r405;\n"
    "  mov.u32   %r408, %r405;\n"
    "  @%p19 bra   $L__BB2_12;\n"
    "\n"
    "  mul.wide.s32   %rd51, %r399, 16;\n"
    "  add.s64   %rd50, %rd13, %rd51;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r405,%r406,%r407,%r408}, [%rd50];\n"
    "\n"
    "$L__BB2_12:\n"
    "  setp.ge.s32   %p20, %r2, %r156;\n"
    "  mov.u32   %r413, 0;\n"
    "  or.pred    %p22, %p20, %p14;\n"
    "  mov.u32   %r409, %r413;\n"
    "  mov.u32   %r410, %r413;\n"
    "  mov.u32   %r411, %r413;\n"
    "  mov.u32   %r412, %r413;\n"
    "  @%p22 bra   $L__BB2_14;\n"
    "\n"
    "  mul.wide.s32   %rd53, %r399, 16;\n"
    "  add.s64   %rd52, %rd14, %rd53;\n"
    "  ld.global.nc.v4.u32 {%r409,%r410,%r411,%r412}, [%rd52];\n"
    "\n"
    "$L__BB2_14:\n"
    "  add.s32   %r46, %r400, 4;\n"
    "  setp.lt.s32   %p23, %r46, %r6;\n"
    "  add.s32   %r47, %r399, 16;\n"
    "  setp.lt.s32   %p24, %r47, %r164;\n"
    "  and.pred    %p2, %p23, %p24;\n"
    "  not.pred   %p25, %p2;\n"
    "  or.pred    %p27, %p15, %p25;\n"
    "  mov.u32   %r414, %r413;\n"
    "  mov.u32   %r415, %r413;\n"
    "  mov.u32   %r416, %r413;\n"
    "  @%p27 bra   $L__BB2_16;\n"
    "\n"
    "  mul.wide.s32   %rd55, %r47, 16;\n"
    "  add.s64   %rd54, %rd12, %rd55;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r413,%r414,%r415,%r416}, [%rd54];\n"
    "\n"
    "$L__BB2_16:\n"
    "  mov.u32   %r421, 0;\n"
    "  or.pred    %p30, %p17, %p25;\n"
    "  mov.u32   %r417, %r421;\n"
    "  mov.u32   %r418, %r421;\n"
    "  mov.u32   %r419, %r421;\n"
    "  mov.u32   %r420, %r421;\n"
    "  @%p30 bra   $L__BB2_18;\n"
    "\n"
    "  mul.wide.s32   %rd57, %r47, 16;\n"
    "  add.s64   %rd56, %rd13, %rd57;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r417,%r418,%r419,%r420}, [%rd56];\n"
    "\n"
    "$L__BB2_18:\n"
    "  or.pred    %p33, %p20, %p25;\n"
    "  mov.u32   %r422, %r421;\n"
    "  mov.u32   %r423, %r421;\n"
    "  mov.u32   %r424, %r421;\n"
    "  @%p33 bra   $L__BB2_20;\n"
    "\n"
    "  mul.wide.s32   %rd59, %r47, 16;\n"
    "  add.s64   %rd58, %rd14, %rd59;\n"
    "  ld.global.nc.v4.u32 {%r421,%r422,%r423,%r424}, [%rd58];\n"
    "\n"
    "$L__BB2_20:\n"
    "  add.s32   %r80, %r46, 4;\n"
    "  setp.lt.s32   %p34, %r80, %r6;\n"
    "  add.s32   %r81, %r399, 32;\n"
    "  setp.lt.s32   %p35, %r81, %r164;\n"
    "  and.pred    %p3, %p34, %p35;\n"
    "  not.pred   %p36, %p3;\n"
    "  mov.u32   %r429, 0;\n"
    "  or.pred    %p38, %p15, %p36;\n"
    "  mov.u32   %r425, %r429;\n"
    "  mov.u32   %r426, %r429;\n"
    "  mov.u32   %r427, %r429;\n"
    "  mov.u32   %r428, %r429;\n"
    "  @%p38 bra   $L__BB2_22;\n"
    "\n"
    "  mul.wide.s32   %rd61, %r81, 16;\n"
    "  add.s64   %rd60, %rd12, %rd61;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r425,%r426,%r427,%r428}, [%rd60];\n"
    "\n"
    "$L__BB2_22:\n"
    "  or.pred    %p41, %p17, %p36;\n"
    "  mov.u32   %r430, %r429;\n"
    "  mov.u32   %r431, %r429;\n"
    "  mov.u32   %r432, %r429;\n"
    "  @%p41 bra   $L__BB2_24;\n"
    "\n"
    "  mul.wide.s32   %rd63, %r81, 16;\n"
    "  add.s64   %rd62, %rd13, %rd63;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r429,%r430,%r431,%r432}, [%rd62];\n"
    "\n"
    "$L__BB2_24:\n"
    "  mov.u32   %r437, 0;\n"
    "  or.pred    %p44, %p20, %p36;\n"
    "  mov.u32   %r433, %r437;\n"
    "  mov.u32   %r434, %r437;\n"
    "  mov.u32   %r435, %r437;\n"
    "  mov.u32   %r436, %r437;\n"
    "  @%p44 bra   $L__BB2_26;\n"
    "\n"
    "  add.s32   %r398, %r399, 32;\n"
    "  mul.wide.s32   %rd65, %r398, 16;\n"
    "  add.s64   %rd64, %rd14, %rd65;\n"
    "  ld.global.nc.v4.u32 {%r433,%r434,%r435,%r436}, [%rd64];\n"
    "\n"
    "$L__BB2_26:\n"
    "  add.s32   %r114, %r80, 4;\n"
    "  setp.lt.s32   %p45, %r114, %r6;\n"
    "  add.s32   %r271, %r399, 48;\n"
    "  setp.lt.s32   %p46, %r271, %r164;\n"
    "  and.pred    %p4, %p45, %p46;\n"
    "  not.pred   %p47, %p4;\n"
    "  or.pred    %p49, %p15, %p47;\n"
    "  mov.u32   %r438, %r437;\n"
    "  mov.u32   %r439, %r437;\n"
    "  mov.u32   %r440, %r437;\n"
    "  @%p49 bra   $L__BB2_28;\n"
    "\n"
    "  add.s32   %r396, %r399, 48;\n"
    "  mul.wide.s32   %rd67, %r396, 16;\n"
    "  add.s64   %rd66, %rd12, %rd67;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r437,%r438,%r439,%r440}, [%rd66];\n"
    "\n"
    "$L__BB2_28:\n"
    "  mov.u32   %r445, 0;\n"
    "  or.pred    %p52, %p17, %p47;\n"
    "  mov.u32   %r441, %r445;\n"
    "  mov.u32   %r442, %r445;\n"
    "  mov.u32   %r443, %r445;\n"
    "  mov.u32   %r444, %r445;\n"
    "  @%p52 bra   $L__BB2_30;\n"
    "\n"
    "  add.s32   %r395, %r399, 48;\n"
    "  mul.wide.s32   %rd69, %r395, 16;\n"
    "  add.s64   %rd68, %rd13, %rd69;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r441,%r442,%r443,%r444}, [%rd68];\n"
    "\n"
    "$L__BB2_30:\n"
    "  or.pred    %p55, %p20, %p47;\n"
    "  mov.u32   %r446, %r445;\n"
    "  mov.u32   %r447, %r445;\n"
    "  mov.u32   %r448, %r445;\n"
    "  @%p55 bra   $L__BB2_32;\n"
    "\n"
    "  add.s32   %r397, %r399, 48;\n"
    "  mul.wide.s32   %rd71, %r397, 16;\n"
    "  add.s64   %rd70, %rd14, %rd71;\n"
    "  ld.global.nc.v4.u32 {%r445,%r446,%r447,%r448}, [%rd70];\n"
    "\n"
    "$L__BB2_32:\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r401,%r405,%r402,%r406}, {%r409,%r410}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r403,%r407,%r404,%r408}, {%r411,%r412}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r413,%r417,%r414,%r418}, {%r421,%r422}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r415,%r419,%r416,%r420}, {%r423,%r424}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r425,%r429,%r426,%r430}, {%r433,%r434}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r427,%r431,%r428,%r432}, {%r435,%r436}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r437,%r441,%r438,%r442}, {%r445,%r446}, {%f205,%f204,%f203,%f202};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f205,%f204,%f203,%f202}, {%r439,%r443,%r440,%r444}, {%r447,%r448}, {%f205,%f204,%f203,%f202};\n"
    "  add.s32   %r399, %r399, 64;\n"
    "  add.s32   %r400, %r114, 4;\n"
    "  setp.lt.s32   %p56, %r400, %r6;\n"
    "  @%p56 bra   $L__BB2_8;\n"
    "\n"
    "$L__BB2_33:\n"
    "  mov.u32   %r380, %tid.x;\n"
    "  shr.u32   %r379, %r380, 5;\n"
    "  setp.eq.s32   %p57, %r379, 0;\n"
    "  @%p57 bra   $L__BB2_35;\n"
    "\n"
    "  mov.u32   %r381, %tid.x;\n"
    "  shl.b32   %r349, %r381, 4;\n"
    "  and.b32    %r350, %r349, -512;\n"
    "  mov.u32   %r351, _ZZ12sk_bf16_bodyILi4ELi4EEvPKtS1_PvPfPjiiiiiE3red;\n"
    "  add.s32   %r352, %r351, %r350;\n"
    "  and.b32    %r353, %r349, 496;\n"
    "  add.s32   %r354, %r352, %r353;\n"
    "  st.shared.v4.f32   [%r354+-512], {%f205, %f204, %f203, %f202};\n"
    "\n"
    "$L__BB2_35:\n"
    "  mov.u32   %r383, %tid.x;\n"
    "  shr.u32   %r382, %r383, 5;\n"
    "  setp.ne.s32   %p58, %r382, 0;\n"
    "  bar.sync   0;\n"
    "  @%p58 bra   $L__BB2_65;\n"
    "  bra.uni   $L__BB2_36;\n"
    "\n"
    "$L__BB2_65:\n"
    "  ret;\n"
    "\n"
    "$L__BB2_36:\n"
    "  ld.param.u32   %r385, [alien_sk_bf16_w4_param_8];\n"
    "  mov.u32   %r384, %tid.x;\n"
    "  shl.b32   %r358, %r384, 4;\n"
    "  and.b32    %r359, %r358, 496;\n"
    "  mov.u32   %r360, _ZZ12sk_bf16_bodyILi4ELi4EEvPKtS1_PvPfPjiiiiiE3red;\n"
    "  add.s32   %r361, %r360, %r359;\n"
    "  ld.shared.v4.f32   {%f121, %f122, %f123, %f124}, [%r361];\n"
    "  add.f32   %f129, %f205, %f121;\n"
    "  add.f32   %f130, %f122, %f204;\n"
    "  add.f32   %f131, %f123, %f203;\n"
    "  add.f32   %f132, %f124, %f202;\n"
    "  ld.shared.v4.f32   {%f133, %f134, %f135, %f136}, [%r361+512];\n"
    "  add.f32   %f141, %f129, %f133;\n"
    "  add.f32   %f142, %f134, %f130;\n"
    "  add.f32   %f143, %f135, %f131;\n"
    "  add.f32   %f144, %f136, %f132;\n"
    "  ld.shared.v4.f32   {%f145, %f146, %f147, %f148}, [%r361+1024];\n"
    "  add.f32   %f226, %f141, %f145;\n"
    "  add.f32   %f227, %f146, %f142;\n"
    "  add.f32   %f228, %f147, %f143;\n"
    "  add.f32   %f229, %f148, %f144;\n"
    "  setp.lt.s32   %p59, %r385, 2;\n"
    "  @%p59 bra   $L__BB2_48;\n"
    "\n"
    "  mov.u32   %r391, %tid.x;\n"
    "  and.b32    %r390, %r391, 31;\n"
    "  mov.u32   %r389, %ctaid.x;\n"
    "  mov.u32   %r388, %ctaid.y;\n"
    "  mov.u32   %r363, %nctaid.x;\n"
    "  cvt.s64.s32   %rd15, %r363;\n"
    "  mul.wide.s32   %rd73, %r388, %r363;\n"
    "  cvt.s64.s32   %rd16, %r389;\n"
    "  add.s64   %rd74, %rd73, %rd16;\n"
    "  shl.b64   %rd75, %rd74, 5;\n"
    "  cvt.u64.u32   %rd17, %r390;\n"
    "  or.b64    %rd76, %rd75, %rd17;\n"
    "  shl.b64   %rd77, %rd76, 4;\n"
    "  add.s64   %rd72, %rd33, %rd77;\n"
    "  st.global.cg.v4.f32 [%rd72], {%f226,%f227,%f228,%f229};\n"
    "  membar.gl;\n"
    "  bar.warp.sync   -1;\n"
    "  setp.ne.s32   %p60, %r390, 0;\n"
    "  mov.u32   %r362, 0;\n"
    "  mov.u32   %r449, %r362;\n"
    "  @%p60 bra   $L__BB2_39;\n"
    "\n"
    "  ld.param.u64   %rd125, [alien_sk_bf16_w4_param_4];\n"
    "  cvta.to.global.u64   %rd78, %rd125;\n"
    "  shl.b64   %rd79, %rd16, 2;\n"
    "  add.s64   %rd80, %rd78, %rd79;\n"
    "  atom.global.add.u32   %r449, [%rd80], 1;\n"
    "\n"
    "$L__BB2_39:\n"
    "  ld.param.u32   %r392, [alien_sk_bf16_w4_param_8];\n"
    "  mov.u32   %r368, 31;\n"
    "  mov.u32   %r370, -1;\n"
    "  shfl.sync.idx.b32   %r143|%p61, %r449, %r362, %r368, %r370;\n"
    "  add.s32   %r371, %r392, -1;\n"
    "  setp.ne.s32   %p62, %r143, %r371;\n"
    "  @%p62 bra   $L__BB2_65;\n"
    "\n"
    "  ld.param.u32   %r393, [alien_sk_bf16_w4_param_8];\n"
    "  bar.warp.sync   -1;\n"
    "  membar.gl;\n"
    "  and.b32    %r453, %r393, 3;\n"
    "  setp.lt.u32   %p63, %r143, 3;\n"
    "  mov.u32   %r452, 0;\n"
    "  mov.f32   %f229, 0f00000000;\n"
    "  mov.f32   %f228, %f229;\n"
    "  mov.f32   %f227, %f229;\n"
    "  mov.f32   %f226, %f229;\n"
    "  @%p63 bra   $L__BB2_43;\n"
    "\n"
    "  ld.param.u32   %r394, [alien_sk_bf16_w4_param_8];\n"
    "  sub.s32   %r451, %r394, %r453;\n"
    "  shl.b64   %rd81, %rd16, 7;\n"
    "  shl.b64   %rd82, %rd17, 2;\n"
    "  or.b64    %rd83, %rd82, %rd81;\n"
    "  shl.b64   %rd84, %rd83, 2;\n"
    "  add.s64   %rd128, %rd33, %rd84;\n"
    "  shl.b64   %rd19, %rd15, 9;\n"
    "  mov.u32   %r452, 0;\n"
    "  mov.f32   %f229, 0f00000000;\n"
    "\n"
    "$L__BB2_42:\n"
    "  ld.global.cg.v4.f32 {%f166,%f167,%f168,%f169}, [%rd128];\n"
    "  add.f32   %f182, %f226, %f166;\n"
    "  add.f32   %f183, %f167, %f227;\n"
    "  add.f32   %f184, %f168, %f228;\n"
    "  add.f32   %f185, %f169, %f229;\n"
    "  add.s64   %rd86, %rd128, %rd19;\n"
    "  ld.global.cg.v4.f32 {%f170,%f171,%f172,%f173}, [%rd86];\n"
    "  add.f32   %f186, %f182, %f170;\n"
    "  add.f32   %f187, %f171, %f183;\n"
    "  add.f32   %f188, %f172, %f184;\n"
    "  add.f32   %f189, %f173, %f185;\n"
    "  add.s64   %rd87, %rd86, %rd19;\n"
    "  ld.global.cg.v4.f32 {%f174,%f175,%f176,%f177}, [%rd87];\n"
    "  add.f32   %f190, %f186, %f174;\n"
    "  add.f32   %f191, %f175, %f187;\n"
    "  add.f32   %f192, %f176, %f188;\n"
    "  add.f32   %f193, %f177, %f189;\n"
    "  add.s64   %rd88, %rd87, %rd19;\n"
    "  add.s64   %rd128, %rd88, %rd19;\n"
    "  ld.global.cg.v4.f32 {%f178,%f179,%f180,%f181}, [%rd88];\n"
    "  add.f32   %f226, %f190, %f178;\n"
    "  add.f32   %f227, %f179, %f191;\n"
    "  add.f32   %f228, %f180, %f192;\n"
    "  add.f32   %f229, %f181, %f193;\n"
    "  add.s32   %r452, %r452, 4;\n"
    "  add.s32   %r451, %r451, -4;\n"
    "  setp.ne.s32   %p64, %r451, 0;\n"
    "  @%p64 bra   $L__BB2_42;\n"
    "\n"
    "$L__BB2_43:\n"
    "  setp.eq.s32   %p65, %r453, 0;\n"
    "  @%p65 bra   $L__BB2_46;\n"
    "\n"
    "  cvt.s64.s32   %rd129, %r452;\n"
    "\n"
    "$L__BB2_45:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.lo.s64   %rd90, %rd129, %rd15;\n"
    "  add.s64   %rd91, %rd90, %rd16;\n"
    "  shl.b64   %rd92, %rd91, 5;\n"
    "  or.b64    %rd93, %rd92, %rd17;\n"
    "  shl.b64   %rd94, %rd93, 4;\n"
    "  add.s64   %rd89, %rd33, %rd94;\n"
    "  ld.global.cg.v4.f32 {%f194,%f195,%f196,%f197}, [%rd89];\n"
    "  add.f32   %f226, %f226, %f194;\n"
    "  add.f32   %f227, %f195, %f227;\n"
    "  add.f32   %f228, %f196, %f228;\n"
    "  add.f32   %f229, %f197, %f229;\n"
    "  add.s64   %rd129, %rd129, 1;\n"
    "  add.s32   %r453, %r453, -1;\n"
    "  setp.ne.s32   %p66, %r453, 0;\n"
    "  @%p66 bra   $L__BB2_45;\n"
    "\n"
    "$L__BB2_46:\n"
    "  @%p60 bra   $L__BB2_48;\n"
    "\n"
    "  ld.param.u64   %rd124, [alien_sk_bf16_w4_param_4];\n"
    "  cvta.to.global.u64   %rd95, %rd124;\n"
    "  shl.b64   %rd96, %rd16, 2;\n"
    "  add.s64   %rd97, %rd95, %rd96;\n"
    "  mov.u32   %r376, 0;\n"
    "  st.global.u32   [%rd97], %r376;\n"
    "\n"
    "$L__BB2_48:\n"
    "  ld.param.u32   %r387, [alien_sk_bf16_w4_param_9];\n"
    "  mov.u32   %r386, %tid.x;\n"
    "  shl.b32   %r378, %r386, 1;\n"
    "  and.b32    %r153, %r378, 6;\n"
    "  cvt.s64.s32   %rd25, %r157;\n"
    "  setp.lt.s32   %p68, %r153, %r156;\n"
    "  setp.lt.s32   %p69, %r3, %r157;\n"
    "  and.pred    %p5, %p68, %p69;\n"
    "  setp.eq.s32   %p70, %r387, 0;\n"
    "  @%p70 bra   $L__BB2_57;\n"
    "\n"
    "  ld.param.u64   %rd122, [alien_sk_bf16_w4_param_2];\n"
    "  cvt.u64.u32   %rd98, %r153;\n"
    "  mul.lo.s64   %rd99, %rd98, %rd25;\n"
    "  cvt.s64.s32   %rd100, %r3;\n"
    "  add.s64   %rd101, %rd99, %rd100;\n"
    "  cvta.to.global.u64   %rd102, %rd122;\n"
    "  shl.b64   %rd103, %rd101, 2;\n"
    "  add.s64   %rd26, %rd102, %rd103;\n"
    "  not.pred   %p71, %p5;\n"
    "  @%p71 bra   $L__BB2_51;\n"
    "\n"
    "  st.global.f32   [%rd26], %f226;\n"
    "\n"
    "$L__BB2_51:\n"
    "  setp.ge.s32   %p72, %r3, %r157;\n"
    "  add.s32   %r154, %r153, 1;\n"
    "  setp.ge.s32   %p73, %r154, %r156;\n"
    "  cvt.u64.u32   %rd104, %r154;\n"
    "  mul.lo.s64   %rd105, %rd104, %rd25;\n"
    "  add.s64   %rd107, %rd105, %rd100;\n"
    "  shl.b64   %rd109, %rd107, 2;\n"
    "  add.s64   %rd27, %rd102, %rd109;\n"
    "  or.pred    %p74, %p73, %p72;\n"
    "  @%p74 bra   $L__BB2_53;\n"
    "\n"
    "  st.global.f32   [%rd27], %f227;\n"
    "\n"
    "$L__BB2_53:\n"
    "  setp.ge.s32   %p75, %r153, %r156;\n"
    "  setp.ge.s32   %p76, %r4, %r157;\n"
    "  or.pred    %p77, %p75, %p76;\n"
    "  @%p77 bra   $L__BB2_55;\n"
    "\n"
    "  st.global.f32   [%rd26+32], %f228;\n"
    "\n"
    "$L__BB2_55:\n"
    "  or.pred    %p80, %p73, %p76;\n"
    "  @%p80 bra   $L__BB2_65;\n"
    "\n"
    "  st.global.f32   [%rd27+32], %f229;\n"
    "  bra.uni   $L__BB2_65;\n"
    "\n"
    "$L__BB2_57:\n"
    "  ld.param.u64   %rd123, [alien_sk_bf16_w4_param_2];\n"
    "  cvt.u64.u32   %rd110, %r153;\n"
    "  mul.lo.s64   %rd111, %rd110, %rd25;\n"
    "  cvt.s64.s32   %rd112, %r3;\n"
    "  add.s64   %rd113, %rd111, %rd112;\n"
    "  cvta.to.global.u64   %rd114, %rd123;\n"
    "  shl.b64   %rd115, %rd113, 1;\n"
    "  add.s64   %rd28, %rd114, %rd115;\n"
    "  not.pred   %p81, %p5;\n"
    "  @%p81 bra   $L__BB2_59;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs1, %f226;\n"
    "  st.global.u16   [%rd28], %rs1;\n"
    "\n"
    "$L__BB2_59:\n"
    "  setp.ge.s32   %p82, %r3, %r157;\n"
    "  add.s32   %r155, %r153, 1;\n"
    "  setp.ge.s32   %p83, %r155, %r156;\n"
    "  cvt.u64.u32   %rd116, %r155;\n"
    "  mul.lo.s64   %rd117, %rd116, %rd25;\n"
    "  add.s64   %rd119, %rd117, %rd112;\n"
    "  shl.b64   %rd121, %rd119, 1;\n"
    "  add.s64   %rd29, %rd114, %rd121;\n"
    "  or.pred    %p84, %p83, %p82;\n"
    "  @%p84 bra   $L__BB2_61;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs2, %f227;\n"
    "  st.global.u16   [%rd29], %rs2;\n"
    "\n"
    "$L__BB2_61:\n"
    "  setp.ge.s32   %p85, %r153, %r156;\n"
    "  setp.ge.s32   %p86, %r4, %r157;\n"
    "  or.pred    %p87, %p85, %p86;\n"
    "  @%p87 bra   $L__BB2_63;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs3, %f228;\n"
    "  st.global.u16   [%rd28+16], %rs3;\n"
    "\n"
    "$L__BB2_63:\n"
    "  or.pred    %p90, %p83, %p86;\n"
    "  @%p90 bra   $L__BB2_65;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs4, %f229;\n"
    "  st.global.u16   [%rd29+16], %rs4;\n"
    "  bra.uni   $L__BB2_65;\n"
    "\n"
    "}\n"
    ".visible .entry alien_sk_bf16_w8(\n"
    "  .param .u64 alien_sk_bf16_w8_param_0,\n"
    "  .param .u64 alien_sk_bf16_w8_param_1,\n"
    "  .param .u64 alien_sk_bf16_w8_param_2,\n"
    "  .param .u64 alien_sk_bf16_w8_param_3,\n"
    "  .param .u64 alien_sk_bf16_w8_param_4,\n"
    "  .param .u32 alien_sk_bf16_w8_param_5,\n"
    "  .param .u32 alien_sk_bf16_w8_param_6,\n"
    "  .param .u32 alien_sk_bf16_w8_param_7,\n"
    "  .param .u32 alien_sk_bf16_w8_param_8,\n"
    "  .param .u32 alien_sk_bf16_w8_param_9\n"
    ")\n"
    ".maxntid 256, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<115>;\n"
    "  .reg .b16   %rs<5>;\n"
    "  .reg .f32   %f<339>;\n"
    "  .reg .b32   %r<567>;\n"
    "  .reg .b64   %rd<153>;\n"
    "  .shared .align 16 .b8 _ZZ12sk_bf16_bodyILi8ELi2EEvPKtS1_PvPfPjiiiiiE3red[3584];\n"
    "\n"
    "  ld.param.u64   %rd39, [alien_sk_bf16_w8_param_0];\n"
    "  ld.param.u64   %rd40, [alien_sk_bf16_w8_param_1];\n"
    "  ld.param.u64   %rd42, [alien_sk_bf16_w8_param_3];\n"
    "  ld.param.u32   %r186, [alien_sk_bf16_w8_param_5];\n"
    "  ld.param.u32   %r187, [alien_sk_bf16_w8_param_6];\n"
    "  ld.param.u32   %r188, [alien_sk_bf16_w8_param_7];\n"
    "  ld.param.u32   %r189, [alien_sk_bf16_w8_param_8];\n"
    "  mov.u32   %r191, %tid.x;\n"
    "  and.b32    %r1, %r191, 31;\n"
    "  shr.u32   %r2, %r191, 5;\n"
    "  shr.u32   %r3, %r1, 2;\n"
    "  and.b32    %r4, %r191, 3;\n"
    "  mov.u32   %r192, %ctaid.x;\n"
    "  shl.b32   %r193, %r192, 4;\n"
    "  or.b32    %r5, %r3, %r193;\n"
    "  or.b32    %r6, %r5, 8;\n"
    "  setp.lt.s32   %p7, %r5, %r187;\n"
    "  setp.lt.s32   %p8, %r6, %r187;\n"
    "  setp.lt.s32   %p9, %r3, %r186;\n"
    "  selp.b32   %r194, %r5, 0, %p7;\n"
    "  cvt.s64.s32   %rd1, %r194;\n"
    "  selp.b32   %r195, %r6, 0, %p8;\n"
    "  cvt.s64.s32   %rd2, %r195;\n"
    "  selp.b32   %r196, %r3, 0, %p9;\n"
    "  cvt.u64.u32   %rd3, %r196;\n"
    "  shr.s32   %r7, %r188, 3;\n"
    "  add.s32   %r197, %r7, 3;\n"
    "  shr.s32   %r198, %r197, 2;\n"
    "  cvt.s64.s32   %rd4, %r198;\n"
    "  mov.u32   %r199, %ctaid.y;\n"
    "  cvt.s64.s32   %rd5, %r199;\n"
    "  mul.wide.s32   %rd6, %r198, %r199;\n"
    "  cvt.s64.s32   %rd7, %r189;\n"
    "  or.b64    %rd44, %rd6, %rd7;\n"
    "  and.b64    %rd45, %rd44, -4294967296;\n"
    "  setp.eq.s64   %p10, %rd45, 0;\n"
    "  @%p10 bra   $L__BB3_2;\n"
    "\n"
    "  div.s64   %rd149, %rd6, %rd7;\n"
    "  bra.uni   $L__BB3_3;\n"
    "\n"
    "$L__BB3_2:\n"
    "  cvt.u32.u64   %r200, %rd7;\n"
    "  cvt.u32.u64   %r201, %rd6;\n"
    "  div.u32   %r202, %r201, %r200;\n"
    "  cvt.u64.u32   %rd149, %r202;\n"
    "\n"
    "$L__BB3_3:\n"
    "  cvt.u32.u64   %r8, %rd149;\n"
    "  cvt.u32.u64   %r203, %rd5;\n"
    "  add.s32   %r204, %r203, 1;\n"
    "  cvt.s64.s32   %rd46, %r204;\n"
    "  mul.lo.s64   %rd11, %rd4, %rd46;\n"
    "  or.b64    %rd47, %rd11, %rd7;\n"
    "  and.b64    %rd48, %rd47, -4294967296;\n"
    "  setp.eq.s64   %p11, %rd48, 0;\n"
    "  @%p11 bra   $L__BB3_5;\n"
    "\n"
    "  div.s64   %rd150, %rd11, %rd7;\n"
    "  bra.uni   $L__BB3_6;\n"
    "\n"
    "$L__BB3_5:\n"
    "  cvt.u32.u64   %r205, %rd7;\n"
    "  cvt.u32.u64   %r206, %rd11;\n"
    "  div.u32   %r207, %r206, %r205;\n"
    "  cvt.u64.u32   %rd150, %r207;\n"
    "\n"
    "$L__BB3_6:\n"
    "  add.s32   %r513, %r2, %r8;\n"
    "  cvt.u32.u64   %r10, %rd150;\n"
    "  setp.ge.s32   %p12, %r513, %r10;\n"
    "  mov.f32   %f307, 0f00000000;\n"
    "  mov.f32   %f308, %f307;\n"
    "  mov.f32   %f309, %f307;\n"
    "  mov.f32   %f310, %f307;\n"
    "  @%p12 bra   $L__BB3_48;\n"
    "\n"
    "  cvt.s64.s32   %rd49, %r188;\n"
    "  mul.lo.s64   %rd50, %rd1, %rd49;\n"
    "  shl.b64   %rd51, %rd50, 1;\n"
    "  add.s64   %rd15, %rd40, %rd51;\n"
    "  mul.lo.s64   %rd52, %rd2, %rd49;\n"
    "  shl.b64   %rd53, %rd52, 1;\n"
    "  add.s64   %rd16, %rd40, %rd53;\n"
    "  mul.lo.s64   %rd54, %rd3, %rd49;\n"
    "  shl.b64   %rd55, %rd54, 1;\n"
    "  add.s64   %rd17, %rd39, %rd55;\n"
    "  not.b32   %r208, %r2;\n"
    "  add.s32   %r209, %r208, %r10;\n"
    "  sub.s32   %r11, %r209, %r8;\n"
    "  and.b32    %r210, %r11, 16;\n"
    "  setp.ne.s32   %p13, %r210, 0;\n"
    "  mov.f32   %f307, 0f00000000;\n"
    "  @%p13 bra   $L__BB3_21;\n"
    "\n"
    "  setp.ge.s32   %p14, %r5, %r187;\n"
    "  shl.b32   %r215, %r513, 2;\n"
    "  or.b32    %r12, %r215, %r4;\n"
    "  setp.ge.s32   %p15, %r12, %r7;\n"
    "  mov.u32   %r490, 0;\n"
    "  or.pred    %p16, %p14, %p15;\n"
    "  mov.u32   %r486, %r490;\n"
    "  mov.u32   %r487, %r490;\n"
    "  mov.u32   %r488, %r490;\n"
    "  mov.u32   %r489, %r490;\n"
    "  @%p16 bra   $L__BB3_10;\n"
    "\n"
    "  mul.wide.s32   %rd57, %r12, 16;\n"
    "  add.s64   %rd56, %rd15, %rd57;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r486,%r487,%r488,%r489}, [%rd56];\n"
    "\n"
    "$L__BB3_10:\n"
    "  setp.ge.s32   %p17, %r6, %r187;\n"
    "  or.pred    %p19, %p17, %p15;\n"
    "  mov.u32   %r491, %r490;\n"
    "  mov.u32   %r492, %r490;\n"
    "  mov.u32   %r493, %r490;\n"
    "  @%p19 bra   $L__BB3_12;\n"
    "\n"
    "  mul.wide.s32   %rd59, %r12, 16;\n"
    "  add.s64   %rd58, %rd16, %rd59;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r490,%r491,%r492,%r493}, [%rd58];\n"
    "\n"
    "$L__BB3_12:\n"
    "  setp.ge.s32   %p20, %r3, %r186;\n"
    "  mov.u32   %r498, 0;\n"
    "  or.pred    %p22, %p20, %p15;\n"
    "  mov.u32   %r494, %r498;\n"
    "  mov.u32   %r495, %r498;\n"
    "  mov.u32   %r496, %r498;\n"
    "  mov.u32   %r497, %r498;\n"
    "  @%p22 bra   $L__BB3_14;\n"
    "\n"
    "  mul.wide.s32   %rd61, %r12, 16;\n"
    "  add.s64   %rd60, %rd17, %rd61;\n"
    "  ld.global.nc.v4.u32 {%r494,%r495,%r496,%r497}, [%rd60];\n"
    "\n"
    "$L__BB3_14:\n"
    "  add.s32   %r240, %r513, 8;\n"
    "  setp.lt.s32   %p23, %r240, %r10;\n"
    "  shl.b32   %r241, %r240, 2;\n"
    "  or.b32    %r37, %r241, %r4;\n"
    "  setp.lt.s32   %p24, %r37, %r7;\n"
    "  and.pred    %p1, %p23, %p24;\n"
    "  not.pred   %p25, %p1;\n"
    "  or.pred    %p27, %p14, %p25;\n"
    "  mov.u32   %r499, %r498;\n"
    "  mov.u32   %r500, %r498;\n"
    "  mov.u32   %r501, %r498;\n"
    "  @%p27 bra   $L__BB3_16;\n"
    "\n"
    "  mul.wide.s32   %rd63, %r37, 16;\n"
    "  add.s64   %rd62, %rd15, %rd63;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r498,%r499,%r500,%r501}, [%rd62];\n"
    "\n"
    "$L__BB3_16:\n"
    "  mov.u32   %r506, 0;\n"
    "  or.pred    %p30, %p17, %p25;\n"
    "  mov.u32   %r502, %r506;\n"
    "  mov.u32   %r503, %r506;\n"
    "  mov.u32   %r504, %r506;\n"
    "  mov.u32   %r505, %r506;\n"
    "  @%p30 bra   $L__BB3_18;\n"
    "\n"
    "  mul.wide.s32   %rd65, %r37, 16;\n"
    "  add.s64   %rd64, %rd16, %rd65;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r502,%r503,%r504,%r505}, [%rd64];\n"
    "\n"
    "$L__BB3_18:\n"
    "  or.pred    %p33, %p20, %p25;\n"
    "  mov.u32   %r507, %r506;\n"
    "  mov.u32   %r508, %r506;\n"
    "  mov.u32   %r509, %r506;\n"
    "  @%p33 bra   $L__BB3_20;\n"
    "\n"
    "  bfi.b32   %r265, %r240, %r4, 2, 30;\n"
    "  mul.wide.s32   %rd67, %r265, 16;\n"
    "  add.s64   %rd66, %rd17, %rd67;\n"
    "  ld.global.nc.v4.u32 {%r506,%r507,%r508,%r509}, [%rd66];\n"
    "\n"
    "$L__BB3_20:\n"
    "  mov.f32   %f310, 0f00000000;\n"
    "  mov.f32   %f309, %f310;\n"
    "  mov.f32   %f308, %f310;\n"
    "  mov.f32   %f307, %f310;\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r486,%r490,%r487,%r491}, {%r494,%r495}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r488,%r492,%r489,%r493}, {%r496,%r497}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r498,%r502,%r499,%r503}, {%r506,%r507}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r500,%r504,%r501,%r505}, {%r508,%r509}, {%f310,%f309,%f308,%f307};\n"
    "  add.s32   %r513, %r513, 16;\n"
    "\n"
    "$L__BB3_21:\n"
    "  and.b32    %r290, %r11, -16;\n"
    "  setp.eq.s32   %p34, %r290, 0;\n"
    "  @%p34 bra   $L__BB3_48;\n"
    "\n"
    "  bfi.b32   %r64, %r513, %r4, 2, 30;\n"
    "  add.s32   %r512, %r64, 64;\n"
    "  add.s64   %rd18, %rd15, 1536;\n"
    "  add.s64   %rd19, %rd16, 1536;\n"
    "  add.s64   %rd20, %rd17, 1536;\n"
    "  mov.u32   %r291, 0;\n"
    "  mov.u32   %r511, %r291;\n"
    "\n"
    "$L__BB3_23:\n"
    "  shl.b32   %r298, %r511, 7;\n"
    "  add.s32   %r299, %r64, %r298;\n"
    "  mul.wide.s32   %rd78, %r299, 8;\n"
    "  shl.b64   %rd79, %rd78, 1;\n"
    "  add.s64   %rd23, %rd18, %rd79;\n"
    "  add.s64   %rd22, %rd19, %rd79;\n"
    "  add.s64   %rd21, %rd20, %rd79;\n"
    "  add.s32   %r300, %r512, -64;\n"
    "  setp.lt.s32   %p35, %r300, %r7;\n"
    "  setp.lt.s32   %p36, %r513, %r10;\n"
    "  and.pred    %p2, %p36, %p35;\n"
    "  not.pred   %p37, %p2;\n"
    "  setp.ge.s32   %p38, %r5, %r187;\n"
    "  or.pred    %p39, %p38, %p37;\n"
    "  mov.u32   %r514, %r291;\n"
    "  mov.u32   %r515, %r291;\n"
    "  mov.u32   %r516, %r291;\n"
    "  mov.u32   %r517, %r291;\n"
    "  @%p39 bra   $L__BB3_25;\n"
    "\n"
    "  mul.wide.s32   %rd81, %r300, 16;\n"
    "  add.s64   %rd80, %rd15, %rd81;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r514,%r515,%r516,%r517}, [%rd80];\n"
    "\n"
    "$L__BB3_25:\n"
    "  setp.ge.s32   %p40, %r6, %r187;\n"
    "  mov.u32   %r522, 0;\n"
    "  or.pred    %p42, %p40, %p37;\n"
    "  mov.u32   %r518, %r522;\n"
    "  mov.u32   %r519, %r522;\n"
    "  mov.u32   %r520, %r522;\n"
    "  mov.u32   %r521, %r522;\n"
    "  @%p42 bra   $L__BB3_27;\n"
    "\n"
    "  mul.wide.s32   %rd83, %r300, 16;\n"
    "  add.s64   %rd82, %rd16, %rd83;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r518,%r519,%r520,%r521}, [%rd82];\n"
    "\n"
    "$L__BB3_27:\n"
    "  setp.ge.s32   %p43, %r3, %r186;\n"
    "  or.pred    %p45, %p43, %p37;\n"
    "  mov.u32   %r523, %r522;\n"
    "  mov.u32   %r524, %r522;\n"
    "  mov.u32   %r525, %r522;\n"
    "  @%p45 bra   $L__BB3_29;\n"
    "\n"
    "  mul.wide.s32   %rd85, %r300, 16;\n"
    "  add.s64   %rd84, %rd17, %rd85;\n"
    "  ld.global.nc.v4.u32 {%r522,%r523,%r524,%r525}, [%rd84];\n"
    "\n"
    "$L__BB3_29:\n"
    "  add.s32   %r93, %r513, 8;\n"
    "  setp.lt.s32   %p46, %r93, %r10;\n"
    "  add.s32   %r328, %r512, -32;\n"
    "  setp.lt.s32   %p47, %r328, %r7;\n"
    "  and.pred    %p3, %p46, %p47;\n"
    "  not.pred   %p48, %p3;\n"
    "  mov.u32   %r530, 0;\n"
    "  or.pred    %p50, %p38, %p48;\n"
    "  mov.u32   %r526, %r530;\n"
    "  mov.u32   %r527, %r530;\n"
    "  mov.u32   %r528, %r530;\n"
    "  mov.u32   %r529, %r530;\n"
    "  @%p50 bra   $L__BB3_31;\n"
    "\n"
    "  add.s64   %rd86, %rd23, -1024;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r526,%r527,%r528,%r529}, [%rd86];\n"
    "\n"
    "$L__BB3_31:\n"
    "  or.pred    %p53, %p40, %p48;\n"
    "  mov.u32   %r531, %r530;\n"
    "  mov.u32   %r532, %r530;\n"
    "  mov.u32   %r533, %r530;\n"
    "  @%p53 bra   $L__BB3_33;\n"
    "\n"
    "  add.s64   %rd87, %rd22, -1024;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r530,%r531,%r532,%r533}, [%rd87];\n"
    "\n"
    "$L__BB3_33:\n"
    "  mov.u32   %r538, 0;\n"
    "  or.pred    %p56, %p43, %p48;\n"
    "  mov.u32   %r534, %r538;\n"
    "  mov.u32   %r535, %r538;\n"
    "  mov.u32   %r536, %r538;\n"
    "  mov.u32   %r537, %r538;\n"
    "  @%p56 bra   $L__BB3_35;\n"
    "\n"
    "  add.s64   %rd88, %rd21, -1024;\n"
    "  ld.global.nc.v4.u32 {%r534,%r535,%r536,%r537}, [%rd88];\n"
    "\n"
    "$L__BB3_35:\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r514,%r518,%r515,%r519}, {%r522,%r523}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r516,%r520,%r517,%r521}, {%r524,%r525}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r526,%r530,%r527,%r531}, {%r534,%r535}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r528,%r532,%r529,%r533}, {%r536,%r537}, {%f310,%f309,%f308,%f307};\n"
    "  add.s32   %r118, %r93, 8;\n"
    "  setp.lt.s32   %p57, %r118, %r10;\n"
    "  setp.lt.s32   %p58, %r512, %r7;\n"
    "  and.pred    %p4, %p57, %p58;\n"
    "  not.pred   %p59, %p4;\n"
    "  or.pred    %p61, %p38, %p59;\n"
    "  mov.u32   %r539, %r538;\n"
    "  mov.u32   %r540, %r538;\n"
    "  mov.u32   %r541, %r538;\n"
    "  @%p61 bra   $L__BB3_37;\n"
    "\n"
    "  add.s64   %rd89, %rd23, -512;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r538,%r539,%r540,%r541}, [%rd89];\n"
    "\n"
    "$L__BB3_37:\n"
    "  mov.u32   %r546, 0;\n"
    "  or.pred    %p64, %p40, %p59;\n"
    "  mov.u32   %r542, %r546;\n"
    "  mov.u32   %r543, %r546;\n"
    "  mov.u32   %r544, %r546;\n"
    "  mov.u32   %r545, %r546;\n"
    "  @%p64 bra   $L__BB3_39;\n"
    "\n"
    "  add.s64   %rd90, %rd22, -512;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r542,%r543,%r544,%r545}, [%rd90];\n"
    "\n"
    "$L__BB3_39:\n"
    "  or.pred    %p67, %p43, %p59;\n"
    "  mov.u32   %r547, %r546;\n"
    "  mov.u32   %r548, %r546;\n"
    "  mov.u32   %r549, %r546;\n"
    "  @%p67 bra   $L__BB3_41;\n"
    "\n"
    "  add.s64   %rd91, %rd21, -512;\n"
    "  ld.global.nc.v4.u32 {%r546,%r547,%r548,%r549}, [%rd91];\n"
    "\n"
    "$L__BB3_41:\n"
    "  add.s32   %r143, %r118, 8;\n"
    "  setp.lt.s32   %p68, %r143, %r10;\n"
    "  add.s32   %r401, %r512, 32;\n"
    "  setp.lt.s32   %p69, %r401, %r7;\n"
    "  and.pred    %p5, %p68, %p69;\n"
    "  not.pred   %p70, %p5;\n"
    "  mov.u32   %r554, 0;\n"
    "  or.pred    %p72, %p38, %p70;\n"
    "  mov.u32   %r550, %r554;\n"
    "  mov.u32   %r551, %r554;\n"
    "  mov.u32   %r552, %r554;\n"
    "  mov.u32   %r553, %r554;\n"
    "  @%p72 bra   $L__BB3_43;\n"
    "\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r550,%r551,%r552,%r553}, [%rd23];\n"
    "\n"
    "$L__BB3_43:\n"
    "  or.pred    %p75, %p40, %p70;\n"
    "  mov.u32   %r555, %r554;\n"
    "  mov.u32   %r556, %r554;\n"
    "  mov.u32   %r557, %r554;\n"
    "  @%p75 bra   $L__BB3_45;\n"
    "\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r554,%r555,%r556,%r557}, [%rd22];\n"
    "\n"
    "$L__BB3_45:\n"
    "  mov.u32   %r558, 0;\n"
    "  or.pred    %p78, %p43, %p70;\n"
    "  mov.u32   %r559, %r558;\n"
    "  mov.u32   %r560, %r558;\n"
    "  mov.u32   %r561, %r558;\n"
    "  @%p78 bra   $L__BB3_47;\n"
    "\n"
    "  ld.global.nc.v4.u32 {%r558,%r559,%r560,%r561}, [%rd21];\n"
    "\n"
    "$L__BB3_47:\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r538,%r542,%r539,%r543}, {%r546,%r547}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r540,%r544,%r541,%r545}, {%r548,%r549}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r550,%r554,%r551,%r555}, {%r558,%r559}, {%f310,%f309,%f308,%f307};\n"
    "  mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32 {%f310,%f309,%f308,%f307}, {%r552,%r556,%r553,%r557}, {%r560,%r561}, {%f310,%f309,%f308,%f307};\n"
    "  add.s32   %r512, %r512, 128;\n"
    "  add.s32   %r513, %r143, 8;\n"
    "  setp.lt.s32   %p79, %r513, %r10;\n"
    "  add.s32   %r511, %r511, 1;\n"
    "  @%p79 bra   $L__BB3_23;\n"
    "\n"
    "$L__BB3_48:\n"
    "  mov.u32   %r468, %tid.x;\n"
    "  shr.u32   %r467, %r468, 5;\n"
    "  setp.eq.s32   %p80, %r467, 0;\n"
    "  @%p80 bra   $L__BB3_50;\n"
    "\n"
    "  mov.u32   %r471, %tid.x;\n"
    "  and.b32    %r470, %r471, 31;\n"
    "  shr.u32   %r469, %r471, 5;\n"
    "  shl.b32   %r446, %r469, 9;\n"
    "  mov.u32   %r447, _ZZ12sk_bf16_bodyILi8ELi2EEvPKtS1_PvPfPjiiiiiE3red;\n"
    "  add.s32   %r448, %r447, %r446;\n"
    "  shl.b32   %r449, %r470, 4;\n"
    "  add.s32   %r450, %r448, %r449;\n"
    "  st.shared.v4.f32   [%r450+-512], {%f310, %f309, %f308, %f307};\n"
    "\n"
    "$L__BB3_50:\n"
    "  mov.u32   %r473, %tid.x;\n"
    "  shr.u32   %r472, %r473, 5;\n"
    "  setp.ne.s32   %p81, %r472, 0;\n"
    "  bar.sync   0;\n"
    "  @%p81 bra   $L__BB3_80;\n"
    "  bra.uni   $L__BB3_51;\n"
    "\n"
    "$L__BB3_80:\n"
    "  ret;\n"
    "\n"
    "$L__BB3_51:\n"
    "  ld.param.u32   %r476, [alien_sk_bf16_w8_param_8];\n"
    "  mov.u32   %r475, %tid.x;\n"
    "  and.b32    %r474, %r475, 31;\n"
    "  shl.b32   %r451, %r474, 4;\n"
    "  mov.u32   %r452, _ZZ12sk_bf16_bodyILi8ELi2EEvPKtS1_PvPfPjiiiiiE3red;\n"
    "  add.s32   %r453, %r452, %r451;\n"
    "  ld.shared.v4.f32   {%f170, %f171, %f172, %f173}, [%r453];\n"
    "  add.f32   %f178, %f310, %f170;\n"
    "  add.f32   %f179, %f171, %f309;\n"
    "  add.f32   %f180, %f172, %f308;\n"
    "  add.f32   %f181, %f173, %f307;\n"
    "  ld.shared.v4.f32   {%f182, %f183, %f184, %f185}, [%r453+512];\n"
    "  add.f32   %f190, %f178, %f182;\n"
    "  add.f32   %f191, %f183, %f179;\n"
    "  add.f32   %f192, %f184, %f180;\n"
    "  add.f32   %f193, %f185, %f181;\n"
    "  ld.shared.v4.f32   {%f194, %f195, %f196, %f197}, [%r453+1024];\n"
    "  add.f32   %f202, %f190, %f194;\n"
    "  add.f32   %f203, %f195, %f191;\n"
    "  add.f32   %f204, %f196, %f192;\n"
    "  add.f32   %f205, %f197, %f193;\n"
    "  ld.shared.v4.f32   {%f206, %f207, %f208, %f209}, [%r453+1536];\n"
    "  add.f32   %f214, %f202, %f206;\n"
    "  add.f32   %f215, %f207, %f203;\n"
    "  add.f32   %f216, %f208, %f204;\n"
    "  add.f32   %f217, %f209, %f205;\n"
    "  ld.shared.v4.f32   {%f218, %f219, %f220, %f221}, [%r453+2048];\n"
    "  add.f32   %f226, %f214, %f218;\n"
    "  add.f32   %f227, %f219, %f215;\n"
    "  add.f32   %f228, %f220, %f216;\n"
    "  add.f32   %f229, %f221, %f217;\n"
    "  ld.shared.v4.f32   {%f230, %f231, %f232, %f233}, [%r453+2560];\n"
    "  add.f32   %f238, %f226, %f230;\n"
    "  add.f32   %f239, %f231, %f227;\n"
    "  add.f32   %f240, %f232, %f228;\n"
    "  add.f32   %f241, %f233, %f229;\n"
    "  ld.shared.v4.f32   {%f242, %f243, %f244, %f245}, [%r453+3072];\n"
    "  add.f32   %f331, %f238, %f242;\n"
    "  add.f32   %f332, %f243, %f239;\n"
    "  add.f32   %f333, %f244, %f240;\n"
    "  add.f32   %f334, %f245, %f241;\n"
    "  setp.lt.s32   %p82, %r476, 2;\n"
    "  @%p82 bra   $L__BB3_63;\n"
    "\n"
    "  mov.u32   %r482, %ctaid.x;\n"
    "  mov.u32   %r481, %ctaid.y;\n"
    "  mov.u32   %r480, %tid.x;\n"
    "  and.b32    %r479, %r480, 31;\n"
    "  mov.u32   %r455, %nctaid.x;\n"
    "  cvt.s64.s32   %rd24, %r455;\n"
    "  mul.wide.s32   %rd96, %r481, %r455;\n"
    "  cvt.s64.s32   %rd25, %r482;\n"
    "  add.s64   %rd97, %rd96, %rd25;\n"
    "  shl.b64   %rd98, %rd97, 5;\n"
    "  cvt.u64.u32   %rd26, %r479;\n"
    "  or.b64    %rd99, %rd98, %rd26;\n"
    "  shl.b64   %rd100, %rd99, 4;\n"
    "  add.s64   %rd95, %rd42, %rd100;\n"
    "  st.global.cg.v4.f32 [%rd95], {%f331,%f332,%f333,%f334};\n"
    "  membar.gl;\n"
    "  bar.warp.sync   -1;\n"
    "  setp.ne.s32   %p83, %r479, 0;\n"
    "  mov.u32   %r454, 0;\n"
    "  mov.u32   %r562, %r454;\n"
    "  @%p83 bra   $L__BB3_54;\n"
    "\n"
    "  ld.param.u64   %rd148, [alien_sk_bf16_w8_param_4];\n"
    "  cvta.to.global.u64   %rd101, %rd148;\n"
    "  shl.b64   %rd102, %rd25, 2;\n"
    "  add.s64   %rd103, %rd101, %rd102;\n"
    "  atom.global.add.u32   %r562, [%rd103], 1;\n"
    "\n"
    "$L__BB3_54:\n"
    "  ld.param.u32   %r483, [alien_sk_bf16_w8_param_8];\n"
    "  mov.u32   %r458, 31;\n"
    "  mov.u32   %r460, -1;\n"
    "  shfl.sync.idx.b32   %r173|%p84, %r562, %r454, %r458, %r460;\n"
    "  add.s32   %r461, %r483, -1;\n"
    "  setp.ne.s32   %p85, %r173, %r461;\n"
    "  @%p85 bra   $L__BB3_80;\n"
    "\n"
    "  ld.param.u32   %r484, [alien_sk_bf16_w8_param_8];\n"
    "  bar.warp.sync   -1;\n"
    "  membar.gl;\n"
    "  and.b32    %r566, %r484, 3;\n"
    "  setp.lt.u32   %p86, %r173, 3;\n"
    "  mov.u32   %r565, 0;\n"
    "  mov.f32   %f334, 0f00000000;\n"
    "  mov.f32   %f333, %f334;\n"
    "  mov.f32   %f332, %f334;\n"
    "  mov.f32   %f331, %f334;\n"
    "  @%p86 bra   $L__BB3_58;\n"
    "\n"
    "  ld.param.u32   %r485, [alien_sk_bf16_w8_param_8];\n"
    "  sub.s32   %r564, %r485, %r566;\n"
    "  shl.b64   %rd104, %rd25, 7;\n"
    "  shl.b64   %rd105, %rd26, 2;\n"
    "  or.b64    %rd106, %rd105, %rd104;\n"
    "  shl.b64   %rd107, %rd106, 2;\n"
    "  add.s64   %rd151, %rd42, %rd107;\n"
    "  shl.b64   %rd28, %rd24, 9;\n"
    "  mov.u32   %r565, 0;\n"
    "  mov.f32   %f334, 0f00000000;\n"
    "\n"
    "$L__BB3_57:\n"
    "  ld.global.cg.v4.f32 {%f263,%f264,%f265,%f266}, [%rd151];\n"
    "  add.f32   %f279, %f331, %f263;\n"
    "  add.f32   %f280, %f264, %f332;\n"
    "  add.f32   %f281, %f265, %f333;\n"
    "  add.f32   %f282, %f266, %f334;\n"
    "  add.s64   %rd109, %rd151, %rd28;\n"
    "  ld.global.cg.v4.f32 {%f267,%f268,%f269,%f270}, [%rd109];\n"
    "  add.f32   %f283, %f279, %f267;\n"
    "  add.f32   %f284, %f268, %f280;\n"
    "  add.f32   %f285, %f269, %f281;\n"
    "  add.f32   %f286, %f270, %f282;\n"
    "  add.s64   %rd110, %rd109, %rd28;\n"
    "  ld.global.cg.v4.f32 {%f271,%f272,%f273,%f274}, [%rd110];\n"
    "  add.f32   %f287, %f283, %f271;\n"
    "  add.f32   %f288, %f272, %f284;\n"
    "  add.f32   %f289, %f273, %f285;\n"
    "  add.f32   %f290, %f274, %f286;\n"
    "  add.s64   %rd111, %rd110, %rd28;\n"
    "  add.s64   %rd151, %rd111, %rd28;\n"
    "  ld.global.cg.v4.f32 {%f275,%f276,%f277,%f278}, [%rd111];\n"
    "  add.f32   %f331, %f287, %f275;\n"
    "  add.f32   %f332, %f276, %f288;\n"
    "  add.f32   %f333, %f277, %f289;\n"
    "  add.f32   %f334, %f278, %f290;\n"
    "  add.s32   %r565, %r565, 4;\n"
    "  add.s32   %r564, %r564, -4;\n"
    "  setp.ne.s32   %p87, %r564, 0;\n"
    "  @%p87 bra   $L__BB3_57;\n"
    "\n"
    "$L__BB3_58:\n"
    "  setp.eq.s32   %p88, %r566, 0;\n"
    "  @%p88 bra   $L__BB3_61;\n"
    "\n"
    "  cvt.s64.s32   %rd152, %r565;\n"
    "\n"
    "$L__BB3_60:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.lo.s64   %rd113, %rd152, %rd24;\n"
    "  add.s64   %rd114, %rd113, %rd25;\n"
    "  shl.b64   %rd115, %rd114, 5;\n"
    "  or.b64    %rd116, %rd115, %rd26;\n"
    "  shl.b64   %rd117, %rd116, 4;\n"
    "  add.s64   %rd112, %rd42, %rd117;\n"
    "  ld.global.cg.v4.f32 {%f291,%f292,%f293,%f294}, [%rd112];\n"
    "  add.f32   %f331, %f331, %f291;\n"
    "  add.f32   %f332, %f292, %f332;\n"
    "  add.f32   %f333, %f293, %f333;\n"
    "  add.f32   %f334, %f294, %f334;\n"
    "  add.s64   %rd152, %rd152, 1;\n"
    "  add.s32   %r566, %r566, -1;\n"
    "  setp.ne.s32   %p89, %r566, 0;\n"
    "  @%p89 bra   $L__BB3_60;\n"
    "\n"
    "$L__BB3_61:\n"
    "  @%p83 bra   $L__BB3_63;\n"
    "\n"
    "  ld.param.u64   %rd147, [alien_sk_bf16_w8_param_4];\n"
    "  cvta.to.global.u64   %rd118, %rd147;\n"
    "  shl.b64   %rd119, %rd25, 2;\n"
    "  add.s64   %rd120, %rd118, %rd119;\n"
    "  mov.u32   %r464, 0;\n"
    "  st.global.u32   [%rd120], %r464;\n"
    "\n"
    "$L__BB3_63:\n"
    "  ld.param.u32   %r478, [alien_sk_bf16_w8_param_9];\n"
    "  setp.lt.s32   %p114, %r5, %r187;\n"
    "  mov.u32   %r477, %tid.x;\n"
    "  shl.b32   %r466, %r477, 1;\n"
    "  and.b32    %r183, %r466, 6;\n"
    "  cvt.s64.s32   %rd34, %r187;\n"
    "  setp.lt.s32   %p91, %r183, %r186;\n"
    "  and.pred    %p6, %p91, %p114;\n"
    "  setp.eq.s32   %p93, %r478, 0;\n"
    "  @%p93 bra   $L__BB3_72;\n"
    "\n"
    "  ld.param.u64   %rd145, [alien_sk_bf16_w8_param_2];\n"
    "  cvt.u64.u32   %rd121, %r183;\n"
    "  mul.lo.s64   %rd122, %rd121, %rd34;\n"
    "  cvt.s64.s32   %rd123, %r5;\n"
    "  add.s64   %rd124, %rd122, %rd123;\n"
    "  cvta.to.global.u64   %rd125, %rd145;\n"
    "  shl.b64   %rd126, %rd124, 2;\n"
    "  add.s64   %rd35, %rd125, %rd126;\n"
    "  not.pred   %p94, %p6;\n"
    "  @%p94 bra   $L__BB3_66;\n"
    "\n"
    "  st.global.f32   [%rd35], %f331;\n"
    "\n"
    "$L__BB3_66:\n"
    "  setp.ge.s32   %p95, %r5, %r187;\n"
    "  add.s32   %r184, %r183, 1;\n"
    "  setp.ge.s32   %p96, %r184, %r186;\n"
    "  cvt.u64.u32   %rd127, %r184;\n"
    "  mul.lo.s64   %rd128, %rd127, %rd34;\n"
    "  add.s64   %rd130, %rd128, %rd123;\n"
    "  shl.b64   %rd132, %rd130, 2;\n"
    "  add.s64   %rd36, %rd125, %rd132;\n"
    "  or.pred    %p97, %p96, %p95;\n"
    "  @%p97 bra   $L__BB3_68;\n"
    "\n"
    "  st.global.f32   [%rd36], %f332;\n"
    "\n"
    "$L__BB3_68:\n"
    "  setp.ge.s32   %p98, %r183, %r186;\n"
    "  setp.ge.s32   %p99, %r6, %r187;\n"
    "  or.pred    %p100, %p98, %p99;\n"
    "  @%p100 bra   $L__BB3_70;\n"
    "\n"
    "  st.global.f32   [%rd35+32], %f333;\n"
    "\n"
    "$L__BB3_70:\n"
    "  or.pred    %p103, %p96, %p99;\n"
    "  @%p103 bra   $L__BB3_80;\n"
    "\n"
    "  st.global.f32   [%rd36+32], %f334;\n"
    "  bra.uni   $L__BB3_80;\n"
    "\n"
    "$L__BB3_72:\n"
    "  ld.param.u64   %rd146, [alien_sk_bf16_w8_param_2];\n"
    "  cvt.u64.u32   %rd133, %r183;\n"
    "  mul.lo.s64   %rd134, %rd133, %rd34;\n"
    "  cvt.s64.s32   %rd135, %r5;\n"
    "  add.s64   %rd136, %rd134, %rd135;\n"
    "  cvta.to.global.u64   %rd137, %rd146;\n"
    "  shl.b64   %rd138, %rd136, 1;\n"
    "  add.s64   %rd37, %rd137, %rd138;\n"
    "  not.pred   %p104, %p6;\n"
    "  @%p104 bra   $L__BB3_74;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs1, %f331;\n"
    "  st.global.u16   [%rd37], %rs1;\n"
    "\n"
    "$L__BB3_74:\n"
    "  setp.ge.s32   %p105, %r5, %r187;\n"
    "  add.s32   %r185, %r183, 1;\n"
    "  setp.ge.s32   %p106, %r185, %r186;\n"
    "  cvt.u64.u32   %rd139, %r185;\n"
    "  mul.lo.s64   %rd140, %rd139, %rd34;\n"
    "  add.s64   %rd142, %rd140, %rd135;\n"
    "  shl.b64   %rd144, %rd142, 1;\n"
    "  add.s64   %rd38, %rd137, %rd144;\n"
    "  or.pred    %p107, %p106, %p105;\n"
    "  @%p107 bra   $L__BB3_76;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs2, %f332;\n"
    "  st.global.u16   [%rd38], %rs2;\n"
    "\n"
    "$L__BB3_76:\n"
    "  setp.ge.s32   %p108, %r183, %r186;\n"
    "  setp.ge.s32   %p109, %r6, %r187;\n"
    "  or.pred    %p110, %p108, %p109;\n"
    "  @%p110 bra   $L__BB3_78;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs3, %f333;\n"
    "  st.global.u16   [%rd37+16], %rs3;\n"
    "\n"
    "$L__BB3_78:\n"
    "  or.pred    %p113, %p106, %p109;\n"
    "  @%p113 bra   $L__BB3_80;\n"
    "\n"
    "  cvt.rn.bf16.f32 %rs4, %f334;\n"
    "  st.global.u16   [%rd38+16], %rs4;\n"
    "  bra.uni   $L__BB3_80;\n"
    "\n"
    "}\n"
    ".visible .entry alien_sk_f32(\n"
    "  .param .u64 alien_sk_f32_param_0,\n"
    "  .param .u64 alien_sk_f32_param_1,\n"
    "  .param .u64 alien_sk_f32_param_2,\n"
    "  .param .u64 alien_sk_f32_param_3,\n"
    "  .param .u64 alien_sk_f32_param_4,\n"
    "  .param .u32 alien_sk_f32_param_5,\n"
    "  .param .u32 alien_sk_f32_param_6,\n"
    "  .param .u32 alien_sk_f32_param_7,\n"
    "  .param .u32 alien_sk_f32_param_8\n"
    ")\n"
    ".maxntid 128, 1, 1\n"
    "{\n"
    "  .reg .pred   %p<113>;\n"
    "  .reg .f32   %f<794>;\n"
    "  .reg .b32   %r<906>;\n"
    "  .reg .b64   %rd<141>;\n"
    "  .shared .align 8 .b8 _ZZ12alien_sk_f32E3red[768];\n"
    "\n"
    "  ld.param.u64   %rd26, [alien_sk_f32_param_0];\n"
    "  ld.param.u64   %rd27, [alien_sk_f32_param_1];\n"
    "  ld.param.u64   %rd29, [alien_sk_f32_param_3];\n"
    "  ld.param.u32   %r285, [alien_sk_f32_param_5];\n"
    "  ld.param.u32   %r286, [alien_sk_f32_param_6];\n"
    "  ld.param.u32   %r287, [alien_sk_f32_param_7];\n"
    "  ld.param.u32   %r288, [alien_sk_f32_param_8];\n"
    "  shr.s32   %r1, %r287, 2;\n"
    "  add.s32   %r289, %r1, 31;\n"
    "  shr.s32   %r290, %r289, 5;\n"
    "  cvt.s64.s32   %rd1, %r290;\n"
    "  mov.u32   %r291, %ctaid.y;\n"
    "  cvt.s64.s32   %rd2, %r291;\n"
    "  mul.wide.s32   %rd3, %r290, %r291;\n"
    "  cvt.s64.s32   %rd4, %r288;\n"
    "  or.b64    %rd31, %rd3, %rd4;\n"
    "  and.b64    %rd32, %rd31, -4294967296;\n"
    "  setp.eq.s64   %p1, %rd32, 0;\n"
    "  @%p1 bra   $L__BB4_2;\n"
    "\n"
    "  div.s64   %rd136, %rd3, %rd4;\n"
    "  bra.uni   $L__BB4_3;\n"
    "\n"
    "$L__BB4_2:\n"
    "  cvt.u32.u64   %r292, %rd4;\n"
    "  cvt.u32.u64   %r293, %rd3;\n"
    "  div.u32   %r294, %r293, %r292;\n"
    "  cvt.u64.u32   %rd136, %r294;\n"
    "\n"
    "$L__BB4_3:\n"
    "  cvt.u32.u64   %r295, %rd2;\n"
    "  add.s32   %r296, %r295, 1;\n"
    "  cvt.s64.s32   %rd33, %r296;\n"
    "  mul.lo.s64   %rd8, %rd1, %rd33;\n"
    "  or.b64    %rd34, %rd8, %rd4;\n"
    "  and.b64    %rd35, %rd34, -4294967296;\n"
    "  setp.eq.s64   %p2, %rd35, 0;\n"
    "  @%p2 bra   $L__BB4_5;\n"
    "\n"
    "  div.s64   %rd137, %rd8, %rd4;\n"
    "  bra.uni   $L__BB4_6;\n"
    "\n"
    "$L__BB4_5:\n"
    "  cvt.u32.u64   %r297, %rd4;\n"
    "  cvt.u32.u64   %r298, %rd8;\n"
    "  div.u32   %r299, %r298, %r297;\n"
    "  cvt.u64.u32   %rd137, %r299;\n"
    "\n"
    "$L__BB4_6:\n"
    "  cvt.u32.u64   %r364, %rd137;\n"
    "  shl.b32   %r365, %r364, 5;\n"
    "  min.s32   %r2, %r1, %r365;\n"
    "  cvt.u32.u64   %r366, %rd136;\n"
    "  shl.b32   %r367, %r366, 5;\n"
    "  mov.u32   %r368, %tid.x;\n"
    "  add.s32   %r770, %r368, %r367;\n"
    "  setp.ge.s32   %p3, %r770, %r2;\n"
    "  mov.u32   %r835, 0;\n"
    "  mov.u32   %r836, %r835;\n"
    "  mov.u32   %r837, %r835;\n"
    "  mov.u32   %r838, %r835;\n"
    "  mov.u32   %r839, %r835;\n"
    "  mov.u32   %r840, %r835;\n"
    "  mov.u32   %r841, %r835;\n"
    "  mov.u32   %r842, %r835;\n"
    "  mov.u32   %r843, %r835;\n"
    "  mov.u32   %r844, %r835;\n"
    "  mov.u32   %r845, %r835;\n"
    "  mov.u32   %r846, %r835;\n"
    "  mov.u32   %r847, %r835;\n"
    "  mov.u32   %r848, %r835;\n"
    "  mov.u32   %r849, %r835;\n"
    "  mov.u32   %r850, %r835;\n"
    "  mov.u32   %r851, %r835;\n"
    "  mov.u32   %r852, %r835;\n"
    "  mov.u32   %r853, %r835;\n"
    "  mov.u32   %r854, %r835;\n"
    "  mov.u32   %r855, %r835;\n"
    "  mov.u32   %r856, %r835;\n"
    "  mov.u32   %r857, %r835;\n"
    "  mov.u32   %r858, %r835;\n"
    "  mov.u32   %r859, %r835;\n"
    "  mov.u32   %r860, %r835;\n"
    "  mov.u32   %r861, %r835;\n"
    "  mov.u32   %r862, %r835;\n"
    "  mov.u32   %r863, %r835;\n"
    "  mov.u32   %r864, %r835;\n"
    "  mov.u32   %r865, %r835;\n"
    "  mov.u32   %r866, %r835;\n"
    "  mov.u32   %r867, %r835;\n"
    "  mov.u32   %r868, %r835;\n"
    "  mov.u32   %r869, %r835;\n"
    "  mov.u32   %r870, %r835;\n"
    "  mov.u32   %r871, %r835;\n"
    "  mov.u32   %r872, %r835;\n"
    "  mov.u32   %r873, %r835;\n"
    "  mov.u32   %r874, %r835;\n"
    "  mov.u32   %r875, %r835;\n"
    "  mov.u32   %r876, %r835;\n"
    "  mov.u32   %r877, %r835;\n"
    "  mov.u32   %r878, %r835;\n"
    "  mov.u32   %r879, %r835;\n"
    "  mov.u32   %r880, %r835;\n"
    "  mov.u32   %r881, %r835;\n"
    "  mov.u32   %r882, %r835;\n"
    "  mov.u32   %r883, %r835;\n"
    "  mov.u32   %r884, %r835;\n"
    "  mov.u32   %r885, %r835;\n"
    "  mov.u32   %r886, %r835;\n"
    "  mov.u32   %r887, %r835;\n"
    "  mov.u32   %r888, %r835;\n"
    "  mov.u32   %r889, %r835;\n"
    "  mov.u32   %r890, %r835;\n"
    "  mov.u32   %r891, %r835;\n"
    "  mov.u32   %r892, %r835;\n"
    "  mov.u32   %r893, %r835;\n"
    "  mov.u32   %r894, %r835;\n"
    "  mov.u32   %r895, %r835;\n"
    "  mov.u32   %r896, %r835;\n"
    "  mov.u32   %r897, %r835;\n"
    "  mov.u32   %r898, %r835;\n"
    "  @%p3 bra   $L__BB4_42;\n"
    "\n"
    "  mul.wide.s32   %rd138, %r770, 16;\n"
    "  mov.f32   %f720, 0f00000000;\n"
    "  mov.f32   %f721, %f720;\n"
    "  mov.f32   %f722, %f720;\n"
    "  mov.f32   %f723, %f720;\n"
    "  mov.f32   %f724, %f720;\n"
    "  mov.f32   %f725, %f720;\n"
    "  mov.f32   %f726, %f720;\n"
    "  mov.f32   %f727, %f720;\n"
    "  mov.f32   %f728, %f720;\n"
    "  mov.f32   %f729, %f720;\n"
    "  mov.f32   %f730, %f720;\n"
    "  mov.f32   %f731, %f720;\n"
    "  mov.f32   %f732, %f720;\n"
    "  mov.f32   %f733, %f720;\n"
    "  mov.f32   %f734, %f720;\n"
    "  mov.f32   %f735, %f720;\n"
    "  mov.f32   %f736, %f720;\n"
    "  mov.f32   %f737, %f720;\n"
    "  mov.f32   %f738, %f720;\n"
    "  mov.f32   %f739, %f720;\n"
    "  mov.f32   %f740, %f720;\n"
    "  mov.f32   %f741, %f720;\n"
    "  mov.f32   %f742, %f720;\n"
    "  mov.f32   %f743, %f720;\n"
    "  mov.f32   %f744, %f720;\n"
    "  mov.f32   %f745, %f720;\n"
    "  mov.f32   %f746, %f720;\n"
    "  mov.f32   %f747, %f720;\n"
    "  mov.f32   %f748, %f720;\n"
    "  mov.f32   %f749, %f720;\n"
    "  mov.f32   %f750, %f720;\n"
    "  mov.f32   %f751, %f720;\n"
    "  mov.f32   %f752, %f720;\n"
    "  mov.f32   %f753, %f720;\n"
    "  mov.f32   %f754, %f720;\n"
    "  mov.f32   %f755, %f720;\n"
    "  mov.f32   %f756, %f720;\n"
    "  mov.f32   %f757, %f720;\n"
    "  mov.f32   %f758, %f720;\n"
    "  mov.f32   %f759, %f720;\n"
    "  mov.f32   %f760, %f720;\n"
    "  mov.f32   %f761, %f720;\n"
    "  mov.f32   %f762, %f720;\n"
    "  mov.f32   %f763, %f720;\n"
    "  mov.f32   %f764, %f720;\n"
    "  mov.f32   %f765, %f720;\n"
    "  mov.f32   %f766, %f720;\n"
    "  mov.f32   %f767, %f720;\n"
    "  mov.f32   %f768, %f720;\n"
    "  mov.f32   %f769, %f720;\n"
    "  mov.f32   %f770, %f720;\n"
    "  mov.f32   %f771, %f720;\n"
    "  mov.f32   %f772, %f720;\n"
    "  mov.f32   %f773, %f720;\n"
    "  mov.f32   %f774, %f720;\n"
    "  mov.f32   %f775, %f720;\n"
    "  mov.f32   %f776, %f720;\n"
    "  mov.f32   %f777, %f720;\n"
    "  mov.f32   %f778, %f720;\n"
    "  mov.f32   %f779, %f720;\n"
    "  mov.f32   %f780, %f720;\n"
    "  mov.f32   %f781, %f720;\n"
    "  mov.f32   %f782, %f720;\n"
    "  mov.f32   %f783, %f720;\n"
    "\n"
    "$L__BB4_8:\n"
    "  mov.u32   %r373, %ctaid.x;\n"
    "  shl.b32   %r374, %r373, 3;\n"
    "  setp.ge.s32   %p4, %r374, %r286;\n"
    "  mov.u32   %r775, 0;\n"
    "  mov.u32   %r771, %r775;\n"
    "  mov.u32   %r772, %r775;\n"
    "  mov.u32   %r773, %r775;\n"
    "  mov.u32   %r774, %r775;\n"
    "  @%p4 bra   $L__BB4_10;\n"
    "\n"
    "  setp.lt.s32   %p5, %r374, %r286;\n"
    "  selp.b32   %r381, %r374, 0, %p5;\n"
    "  mul.wide.s32   %rd37, %r381, %r287;\n"
    "  shl.b64   %rd38, %rd37, 2;\n"
    "  add.s64   %rd39, %rd27, %rd38;\n"
    "  add.s64   %rd36, %rd39, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r772,%r771,%r773,%r774}, [%rd36];\n"
    "\n"
    "$L__BB4_10:\n"
    "  or.b32    %r388, %r374, 1;\n"
    "  setp.ge.s32   %p6, %r388, %r286;\n"
    "  mov.u32   %r776, %r775;\n"
    "  mov.u32   %r777, %r775;\n"
    "  mov.u32   %r778, %r775;\n"
    "  @%p6 bra   $L__BB4_12;\n"
    "\n"
    "  setp.lt.s32   %p7, %r388, %r286;\n"
    "  selp.b32   %r396, %r388, 0, %p7;\n"
    "  mul.wide.s32   %rd41, %r396, %r287;\n"
    "  shl.b64   %rd42, %rd41, 2;\n"
    "  add.s64   %rd43, %rd27, %rd42;\n"
    "  add.s64   %rd40, %rd43, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r776,%r775,%r777,%r778}, [%rd40];\n"
    "\n"
    "$L__BB4_12:\n"
    "  or.b32    %r403, %r374, 2;\n"
    "  setp.ge.s32   %p8, %r403, %r286;\n"
    "  mov.u32   %r783, 0;\n"
    "  mov.u32   %r779, %r783;\n"
    "  mov.u32   %r780, %r783;\n"
    "  mov.u32   %r781, %r783;\n"
    "  mov.u32   %r782, %r783;\n"
    "  @%p8 bra   $L__BB4_14;\n"
    "\n"
    "  setp.lt.s32   %p9, %r403, %r286;\n"
    "  selp.b32   %r411, %r403, 0, %p9;\n"
    "  mul.wide.s32   %rd45, %r411, %r287;\n"
    "  shl.b64   %rd46, %rd45, 2;\n"
    "  add.s64   %rd47, %rd27, %rd46;\n"
    "  add.s64   %rd44, %rd47, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r780,%r779,%r781,%r782}, [%rd44];\n"
    "\n"
    "$L__BB4_14:\n"
    "  or.b32    %r418, %r374, 3;\n"
    "  setp.ge.s32   %p10, %r418, %r286;\n"
    "  mov.u32   %r784, %r783;\n"
    "  mov.u32   %r785, %r783;\n"
    "  mov.u32   %r786, %r783;\n"
    "  @%p10 bra   $L__BB4_16;\n"
    "\n"
    "  setp.lt.s32   %p11, %r418, %r286;\n"
    "  selp.b32   %r426, %r418, 0, %p11;\n"
    "  mul.wide.s32   %rd49, %r426, %r287;\n"
    "  shl.b64   %rd50, %rd49, 2;\n"
    "  add.s64   %rd51, %rd27, %rd50;\n"
    "  add.s64   %rd48, %rd51, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r784,%r783,%r785,%r786}, [%rd48];\n"
    "\n"
    "$L__BB4_16:\n"
    "  or.b32    %r433, %r374, 4;\n"
    "  setp.ge.s32   %p12, %r433, %r286;\n"
    "  mov.u32   %r791, 0;\n"
    "  mov.u32   %r787, %r791;\n"
    "  mov.u32   %r788, %r791;\n"
    "  mov.u32   %r789, %r791;\n"
    "  mov.u32   %r790, %r791;\n"
    "  @%p12 bra   $L__BB4_18;\n"
    "\n"
    "  setp.lt.s32   %p13, %r433, %r286;\n"
    "  selp.b32   %r441, %r433, 0, %p13;\n"
    "  mul.wide.s32   %rd53, %r441, %r287;\n"
    "  shl.b64   %rd54, %rd53, 2;\n"
    "  add.s64   %rd55, %rd27, %rd54;\n"
    "  add.s64   %rd52, %rd55, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r788,%r787,%r789,%r790}, [%rd52];\n"
    "\n"
    "$L__BB4_18:\n"
    "  or.b32    %r448, %r374, 5;\n"
    "  setp.ge.s32   %p14, %r448, %r286;\n"
    "  mov.u32   %r792, %r791;\n"
    "  mov.u32   %r793, %r791;\n"
    "  mov.u32   %r794, %r791;\n"
    "  @%p14 bra   $L__BB4_20;\n"
    "\n"
    "  setp.lt.s32   %p15, %r448, %r286;\n"
    "  selp.b32   %r456, %r448, 0, %p15;\n"
    "  mul.wide.s32   %rd57, %r456, %r287;\n"
    "  shl.b64   %rd58, %rd57, 2;\n"
    "  add.s64   %rd59, %rd27, %rd58;\n"
    "  add.s64   %rd56, %rd59, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r792,%r791,%r793,%r794}, [%rd56];\n"
    "\n"
    "$L__BB4_20:\n"
    "  or.b32    %r463, %r374, 6;\n"
    "  setp.ge.s32   %p16, %r463, %r286;\n"
    "  mov.u32   %r799, 0;\n"
    "  mov.u32   %r795, %r799;\n"
    "  mov.u32   %r796, %r799;\n"
    "  mov.u32   %r797, %r799;\n"
    "  mov.u32   %r798, %r799;\n"
    "  @%p16 bra   $L__BB4_22;\n"
    "\n"
    "  setp.lt.s32   %p17, %r463, %r286;\n"
    "  selp.b32   %r471, %r463, 0, %p17;\n"
    "  mul.wide.s32   %rd61, %r471, %r287;\n"
    "  shl.b64   %rd62, %rd61, 2;\n"
    "  add.s64   %rd63, %rd27, %rd62;\n"
    "  add.s64   %rd60, %rd63, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r796,%r795,%r797,%r798}, [%rd60];\n"
    "\n"
    "$L__BB4_22:\n"
    "  or.b32    %r478, %r374, 7;\n"
    "  setp.ge.s32   %p18, %r478, %r286;\n"
    "  mov.u32   %r800, %r799;\n"
    "  mov.u32   %r801, %r799;\n"
    "  mov.u32   %r802, %r799;\n"
    "  @%p18 bra   $L__BB4_24;\n"
    "\n"
    "  setp.lt.s32   %p19, %r478, %r286;\n"
    "  selp.b32   %r486, %r478, 0, %p19;\n"
    "  mul.wide.s32   %rd65, %r486, %r287;\n"
    "  shl.b64   %rd66, %rd65, 2;\n"
    "  add.s64   %rd67, %rd27, %rd66;\n"
    "  add.s64   %rd64, %rd67, %rd138;\n"
    "  ld.global.nc.L1::no_allocate.L2::256B.v4.u32 {%r800,%r799,%r801,%r802}, [%rd64];\n"
    "\n"
    "$L__BB4_24:\n"
    "  setp.lt.s32   %p20, %r285, 1;\n"
    "  mov.u32   %r807, 0;\n"
    "  mov.u32   %r803, %r807;\n"
    "  mov.u32   %r804, %r807;\n"
    "  mov.u32   %r805, %r807;\n"
    "  mov.u32   %r806, %r807;\n"
    "  @%p20 bra   $L__BB4_26;\n"
    "\n"
    "  add.s64   %rd68, %rd26, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r806,%r805,%r804,%r803}, [%rd68];\n"
    "\n"
    "$L__BB4_26:\n"
    "  setp.lt.s32   %p21, %r285, 2;\n"
    "  mov.u32   %r808, %r807;\n"
    "  mov.u32   %r809, %r807;\n"
    "  mov.u32   %r810, %r807;\n"
    "  @%p21 bra   $L__BB4_28;\n"
    "\n"
    "  mul.wide.s32   %rd70, %r287, 4;\n"
    "  add.s64   %rd71, %rd26, %rd70;\n"
    "  add.s64   %rd69, %rd71, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r810,%r809,%r808,%r807}, [%rd69];\n"
    "\n"
    "$L__BB4_28:\n"
    "  setp.lt.s32   %p22, %r285, 3;\n"
    "  mov.u32   %r815, 0;\n"
    "  mov.u32   %r811, %r815;\n"
    "  mov.u32   %r812, %r815;\n"
    "  mov.u32   %r813, %r815;\n"
    "  mov.u32   %r814, %r815;\n"
    "  @%p22 bra   $L__BB4_30;\n"
    "\n"
    "  mul.wide.s32   %rd73, %r287, 2;\n"
    "  shl.b64   %rd74, %rd73, 2;\n"
    "  add.s64   %rd75, %rd26, %rd74;\n"
    "  add.s64   %rd72, %rd75, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r814,%r813,%r812,%r811}, [%rd72];\n"
    "\n"
    "$L__BB4_30:\n"
    "  setp.lt.s32   %p23, %r285, 4;\n"
    "  mov.u32   %r816, %r815;\n"
    "  mov.u32   %r817, %r815;\n"
    "  mov.u32   %r818, %r815;\n"
    "  @%p23 bra   $L__BB4_32;\n"
    "\n"
    "  mul.wide.s32   %rd77, %r287, 12;\n"
    "  add.s64   %rd78, %rd26, %rd77;\n"
    "  add.s64   %rd76, %rd78, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r818,%r817,%r816,%r815}, [%rd76];\n"
    "\n"
    "$L__BB4_32:\n"
    "  setp.lt.s32   %p24, %r285, 5;\n"
    "  mov.u32   %r823, 0;\n"
    "  mov.u32   %r819, %r823;\n"
    "  mov.u32   %r820, %r823;\n"
    "  mov.u32   %r821, %r823;\n"
    "  mov.u32   %r822, %r823;\n"
    "  @%p24 bra   $L__BB4_34;\n"
    "\n"
    "  mul.wide.s32   %rd80, %r287, 4;\n"
    "  shl.b64   %rd81, %rd80, 2;\n"
    "  add.s64   %rd82, %rd26, %rd81;\n"
    "  add.s64   %rd79, %rd82, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r822,%r821,%r820,%r819}, [%rd79];\n"
    "\n"
    "$L__BB4_34:\n"
    "  setp.lt.s32   %p25, %r285, 6;\n"
    "  mov.u32   %r824, %r823;\n"
    "  mov.u32   %r825, %r823;\n"
    "  mov.u32   %r826, %r823;\n"
    "  @%p25 bra   $L__BB4_36;\n"
    "\n"
    "  mul.wide.s32   %rd84, %r287, 20;\n"
    "  add.s64   %rd85, %rd26, %rd84;\n"
    "  add.s64   %rd83, %rd85, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r826,%r825,%r824,%r823}, [%rd83];\n"
    "\n"
    "$L__BB4_36:\n"
    "  setp.lt.s32   %p26, %r285, 7;\n"
    "  mov.u32   %r831, 0;\n"
    "  mov.u32   %r827, %r831;\n"
    "  mov.u32   %r828, %r831;\n"
    "  mov.u32   %r829, %r831;\n"
    "  mov.u32   %r830, %r831;\n"
    "  @%p26 bra   $L__BB4_38;\n"
    "\n"
    "  mul.wide.s32   %rd87, %r287, 24;\n"
    "  add.s64   %rd88, %rd26, %rd87;\n"
    "  add.s64   %rd86, %rd88, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r830,%r829,%r828,%r827}, [%rd86];\n"
    "\n"
    "$L__BB4_38:\n"
    "  setp.lt.s32   %p27, %r285, 8;\n"
    "  mov.u32   %r832, %r831;\n"
    "  mov.u32   %r833, %r831;\n"
    "  mov.u32   %r834, %r831;\n"
    "  @%p27 bra   $L__BB4_40;\n"
    "\n"
    "  mul.wide.s32   %rd90, %r287, 28;\n"
    "  add.s64   %rd91, %rd26, %rd90;\n"
    "  add.s64   %rd89, %rd91, %rd138;\n"
    "  ld.global.nc.v4.u32 {%r834,%r833,%r832,%r831}, [%rd89];\n"
    "\n"
    "$L__BB4_40:\n"
    "  mov.b32   %f211, %r806;\n"
    "  mov.b32   %f212, %r772;\n"
    "  fma.rn.f32   %f213, %f212, %f211, %f720;\n"
    "  mov.b32   %f214, %r805;\n"
    "  mov.b32   %f215, %r771;\n"
    "  fma.rn.f32   %f216, %f215, %f214, %f213;\n"
    "  mov.b32   %f217, %r804;\n"
    "  mov.b32   %f218, %r773;\n"
    "  fma.rn.f32   %f219, %f218, %f217, %f216;\n"
    "  mov.b32   %f220, %r803;\n"
    "  mov.b32   %f221, %r774;\n"
    "  fma.rn.f32   %f720, %f221, %f220, %f219;\n"
    "  mov.b32   %f222, %r810;\n"
    "  fma.rn.f32   %f223, %f212, %f222, %f721;\n"
    "  mov.b32   %f224, %r809;\n"
    "  fma.rn.f32   %f225, %f215, %f224, %f223;\n"
    "  mov.b32   %f226, %r808;\n"
    "  fma.rn.f32   %f227, %f218, %f226, %f225;\n"
    "  mov.b32   %f228, %r807;\n"
    "  fma.rn.f32   %f721, %f221, %f228, %f227;\n"
    "  mov.b32   %f229, %r814;\n"
    "  fma.rn.f32   %f230, %f212, %f229, %f722;\n"
    "  mov.b32   %f231, %r813;\n"
    "  fma.rn.f32   %f232, %f215, %f231, %f230;\n"
    "  mov.b32   %f233, %r812;\n"
    "  fma.rn.f32   %f234, %f218, %f233, %f232;\n"
    "  mov.b32   %f235, %r811;\n"
    "  fma.rn.f32   %f722, %f221, %f235, %f234;\n"
    "  mov.b32   %f236, %r818;\n"
    "  fma.rn.f32   %f237, %f212, %f236, %f723;\n"
    "  mov.b32   %f238, %r817;\n"
    "  fma.rn.f32   %f239, %f215, %f238, %f237;\n"
    "  mov.b32   %f240, %r816;\n"
    "  fma.rn.f32   %f241, %f218, %f240, %f239;\n"
    "  mov.b32   %f242, %r815;\n"
    "  fma.rn.f32   %f723, %f221, %f242, %f241;\n"
    "  mov.b32   %f243, %r822;\n"
    "  fma.rn.f32   %f244, %f212, %f243, %f724;\n"
    "  mov.b32   %f245, %r821;\n"
    "  fma.rn.f32   %f246, %f215, %f245, %f244;\n"
    "  mov.b32   %f247, %r820;\n"
    "  fma.rn.f32   %f248, %f218, %f247, %f246;\n"
    "  mov.b32   %f249, %r819;\n"
    "  fma.rn.f32   %f724, %f221, %f249, %f248;\n"
    "  mov.b32   %f250, %r826;\n"
    "  fma.rn.f32   %f251, %f212, %f250, %f725;\n"
    "  mov.b32   %f252, %r825;\n"
    "  fma.rn.f32   %f253, %f215, %f252, %f251;\n"
    "  mov.b32   %f254, %r824;\n"
    "  fma.rn.f32   %f255, %f218, %f254, %f253;\n"
    "  mov.b32   %f256, %r823;\n"
    "  fma.rn.f32   %f725, %f221, %f256, %f255;\n"
    "  mov.b32   %f257, %r830;\n"
    "  fma.rn.f32   %f258, %f212, %f257, %f726;\n"
    "  mov.b32   %f259, %r829;\n"
    "  fma.rn.f32   %f260, %f215, %f259, %f258;\n"
    "  mov.b32   %f261, %r828;\n"
    "  fma.rn.f32   %f262, %f218, %f261, %f260;\n"
    "  mov.b32   %f263, %r827;\n"
    "  fma.rn.f32   %f726, %f221, %f263, %f262;\n"
    "  mov.b32   %f264, %r834;\n"
    "  fma.rn.f32   %f265, %f212, %f264, %f727;\n"
    "  mov.b32   %f266, %r833;\n"
    "  fma.rn.f32   %f267, %f215, %f266, %f265;\n"
    "  mov.b32   %f268, %r832;\n"
    "  fma.rn.f32   %f269, %f218, %f268, %f267;\n"
    "  mov.b32   %f270, %r831;\n"
    "  fma.rn.f32   %f727, %f221, %f270, %f269;\n"
    "  mov.b32   %f271, %r776;\n"
    "  fma.rn.f32   %f272, %f271, %f211, %f728;\n"
    "  mov.b32   %f273, %r775;\n"
    "  fma.rn.f32   %f274, %f273, %f214, %f272;\n"
    "  mov.b32   %f275, %r777;\n"
    "  fma.rn.f32   %f276, %f275, %f217, %f274;\n"
    "  mov.b32   %f277, %r778;\n"
    "  fma.rn.f32   %f728, %f277, %f220, %f276;\n"
    "  fma.rn.f32   %f278, %f271, %f222, %f729;\n"
    "  fma.rn.f32   %f279, %f273, %f224, %f278;\n"
    "  fma.rn.f32   %f280, %f275, %f226, %f279;\n"
    "  fma.rn.f32   %f729, %f277, %f228, %f280;\n"
    "  fma.rn.f32   %f281, %f271, %f229, %f730;\n"
    "  fma.rn.f32   %f282, %f273, %f231, %f281;\n"
    "  fma.rn.f32   %f283, %f275, %f233, %f282;\n"
    "  fma.rn.f32   %f730, %f277, %f235, %f283;\n"
    "  fma.rn.f32   %f284, %f271, %f236, %f731;\n"
    "  fma.rn.f32   %f285, %f273, %f238, %f284;\n"
    "  fma.rn.f32   %f286, %f275, %f240, %f285;\n"
    "  fma.rn.f32   %f731, %f277, %f242, %f286;\n"
    "  fma.rn.f32   %f287, %f271, %f243, %f732;\n"
    "  fma.rn.f32   %f288, %f273, %f245, %f287;\n"
    "  fma.rn.f32   %f289, %f275, %f247, %f288;\n"
    "  fma.rn.f32   %f732, %f277, %f249, %f289;\n"
    "  fma.rn.f32   %f290, %f271, %f250, %f733;\n"
    "  fma.rn.f32   %f291, %f273, %f252, %f290;\n"
    "  fma.rn.f32   %f292, %f275, %f254, %f291;\n"
    "  fma.rn.f32   %f733, %f277, %f256, %f292;\n"
    "  fma.rn.f32   %f293, %f271, %f257, %f734;\n"
    "  fma.rn.f32   %f294, %f273, %f259, %f293;\n"
    "  fma.rn.f32   %f295, %f275, %f261, %f294;\n"
    "  fma.rn.f32   %f734, %f277, %f263, %f295;\n"
    "  fma.rn.f32   %f296, %f271, %f264, %f735;\n"
    "  fma.rn.f32   %f297, %f273, %f266, %f296;\n"
    "  fma.rn.f32   %f298, %f275, %f268, %f297;\n"
    "  fma.rn.f32   %f735, %f277, %f270, %f298;\n"
    "  mov.b32   %f299, %r780;\n"
    "  fma.rn.f32   %f300, %f299, %f211, %f736;\n"
    "  mov.b32   %f301, %r779;\n"
    "  fma.rn.f32   %f302, %f301, %f214, %f300;\n"
    "  mov.b32   %f303, %r781;\n"
    "  fma.rn.f32   %f304, %f303, %f217, %f302;\n"
    "  mov.b32   %f305, %r782;\n"
    "  fma.rn.f32   %f736, %f305, %f220, %f304;\n"
    "  fma.rn.f32   %f306, %f299, %f222, %f737;\n"
    "  fma.rn.f32   %f307, %f301, %f224, %f306;\n"
    "  fma.rn.f32   %f308, %f303, %f226, %f307;\n"
    "  fma.rn.f32   %f737, %f305, %f228, %f308;\n"
    "  fma.rn.f32   %f309, %f299, %f229, %f738;\n"
    "  fma.rn.f32   %f310, %f301, %f231, %f309;\n"
    "  fma.rn.f32   %f311, %f303, %f233, %f310;\n"
    "  fma.rn.f32   %f738, %f305, %f235, %f311;\n"
    "  fma.rn.f32   %f312, %f299, %f236, %f739;\n"
    "  fma.rn.f32   %f313, %f301, %f238, %f312;\n"
    "  fma.rn.f32   %f314, %f303, %f240, %f313;\n"
    "  fma.rn.f32   %f739, %f305, %f242, %f314;\n"
    "  fma.rn.f32   %f315, %f299, %f243, %f740;\n"
    "  fma.rn.f32   %f316, %f301, %f245, %f315;\n"
    "  fma.rn.f32   %f317, %f303, %f247, %f316;\n"
    "  fma.rn.f32   %f740, %f305, %f249, %f317;\n"
    "  fma.rn.f32   %f318, %f299, %f250, %f741;\n"
    "  fma.rn.f32   %f319, %f301, %f252, %f318;\n"
    "  fma.rn.f32   %f320, %f303, %f254, %f319;\n"
    "  fma.rn.f32   %f741, %f305, %f256, %f320;\n"
    "  fma.rn.f32   %f321, %f299, %f257, %f742;\n"
    "  fma.rn.f32   %f322, %f301, %f259, %f321;\n"
    "  fma.rn.f32   %f323, %f303, %f261, %f322;\n"
    "  fma.rn.f32   %f742, %f305, %f263, %f323;\n"
    "  fma.rn.f32   %f324, %f299, %f264, %f743;\n"
    "  fma.rn.f32   %f325, %f301, %f266, %f324;\n"
    "  fma.rn.f32   %f326, %f303, %f268, %f325;\n"
    "  fma.rn.f32   %f743, %f305, %f270, %f326;\n"
    "  mov.b32   %f327, %r784;\n"
    "  fma.rn.f32   %f328, %f327, %f211, %f744;\n"
    "  mov.b32   %f329, %r783;\n"
    "  fma.rn.f32   %f330, %f329, %f214, %f328;\n"
    "  mov.b32   %f331, %r785;\n"
    "  fma.rn.f32   %f332, %f331, %f217, %f330;\n"
    "  mov.b32   %f333, %r786;\n"
    "  fma.rn.f32   %f744, %f333, %f220, %f332;\n"
    "  fma.rn.f32   %f334, %f327, %f222, %f745;\n"
    "  fma.rn.f32   %f335, %f329, %f224, %f334;\n"
    "  fma.rn.f32   %f336, %f331, %f226, %f335;\n"
    "  fma.rn.f32   %f745, %f333, %f228, %f336;\n"
    "  fma.rn.f32   %f337, %f327, %f229, %f746;\n"
    "  fma.rn.f32   %f338, %f329, %f231, %f337;\n"
    "  fma.rn.f32   %f339, %f331, %f233, %f338;\n"
    "  fma.rn.f32   %f746, %f333, %f235, %f339;\n"
    "  fma.rn.f32   %f340, %f327, %f236, %f747;\n"
    "  fma.rn.f32   %f341, %f329, %f238, %f340;\n"
    "  fma.rn.f32   %f342, %f331, %f240, %f341;\n"
    "  fma.rn.f32   %f747, %f333, %f242, %f342;\n"
    "  fma.rn.f32   %f343, %f327, %f243, %f748;\n"
    "  fma.rn.f32   %f344, %f329, %f245, %f343;\n"
    "  fma.rn.f32   %f345, %f331, %f247, %f344;\n"
    "  fma.rn.f32   %f748, %f333, %f249, %f345;\n"
    "  fma.rn.f32   %f346, %f327, %f250, %f749;\n"
    "  fma.rn.f32   %f347, %f329, %f252, %f346;\n"
    "  fma.rn.f32   %f348, %f331, %f254, %f347;\n"
    "  fma.rn.f32   %f749, %f333, %f256, %f348;\n"
    "  fma.rn.f32   %f349, %f327, %f257, %f750;\n"
    "  fma.rn.f32   %f350, %f329, %f259, %f349;\n"
    "  fma.rn.f32   %f351, %f331, %f261, %f350;\n"
    "  fma.rn.f32   %f750, %f333, %f263, %f351;\n"
    "  fma.rn.f32   %f352, %f327, %f264, %f751;\n"
    "  fma.rn.f32   %f353, %f329, %f266, %f352;\n"
    "  fma.rn.f32   %f354, %f331, %f268, %f353;\n"
    "  fma.rn.f32   %f751, %f333, %f270, %f354;\n"
    "  mov.b32   %f355, %r788;\n"
    "  fma.rn.f32   %f356, %f355, %f211, %f752;\n"
    "  mov.b32   %f357, %r787;\n"
    "  fma.rn.f32   %f358, %f357, %f214, %f356;\n"
    "  mov.b32   %f359, %r789;\n"
    "  fma.rn.f32   %f360, %f359, %f217, %f358;\n"
    "  mov.b32   %f361, %r790;\n"
    "  fma.rn.f32   %f752, %f361, %f220, %f360;\n"
    "  fma.rn.f32   %f362, %f355, %f222, %f753;\n"
    "  fma.rn.f32   %f363, %f357, %f224, %f362;\n"
    "  fma.rn.f32   %f364, %f359, %f226, %f363;\n"
    "  fma.rn.f32   %f753, %f361, %f228, %f364;\n"
    "  fma.rn.f32   %f365, %f355, %f229, %f754;\n"
    "  fma.rn.f32   %f366, %f357, %f231, %f365;\n"
    "  fma.rn.f32   %f367, %f359, %f233, %f366;\n"
    "  fma.rn.f32   %f754, %f361, %f235, %f367;\n"
    "  fma.rn.f32   %f368, %f355, %f236, %f755;\n"
    "  fma.rn.f32   %f369, %f357, %f238, %f368;\n"
    "  fma.rn.f32   %f370, %f359, %f240, %f369;\n"
    "  fma.rn.f32   %f755, %f361, %f242, %f370;\n"
    "  fma.rn.f32   %f371, %f355, %f243, %f756;\n"
    "  fma.rn.f32   %f372, %f357, %f245, %f371;\n"
    "  fma.rn.f32   %f373, %f359, %f247, %f372;\n"
    "  fma.rn.f32   %f756, %f361, %f249, %f373;\n"
    "  fma.rn.f32   %f374, %f355, %f250, %f757;\n"
    "  fma.rn.f32   %f375, %f357, %f252, %f374;\n"
    "  fma.rn.f32   %f376, %f359, %f254, %f375;\n"
    "  fma.rn.f32   %f757, %f361, %f256, %f376;\n"
    "  fma.rn.f32   %f377, %f355, %f257, %f758;\n"
    "  fma.rn.f32   %f378, %f357, %f259, %f377;\n"
    "  fma.rn.f32   %f379, %f359, %f261, %f378;\n"
    "  fma.rn.f32   %f758, %f361, %f263, %f379;\n"
    "  fma.rn.f32   %f380, %f355, %f264, %f759;\n"
    "  fma.rn.f32   %f381, %f357, %f266, %f380;\n"
    "  fma.rn.f32   %f382, %f359, %f268, %f381;\n"
    "  fma.rn.f32   %f759, %f361, %f270, %f382;\n"
    "  mov.b32   %f383, %r792;\n"
    "  fma.rn.f32   %f384, %f383, %f211, %f760;\n"
    "  mov.b32   %f385, %r791;\n"
    "  fma.rn.f32   %f386, %f385, %f214, %f384;\n"
    "  mov.b32   %f387, %r793;\n"
    "  fma.rn.f32   %f388, %f387, %f217, %f386;\n"
    "  mov.b32   %f389, %r794;\n"
    "  fma.rn.f32   %f760, %f389, %f220, %f388;\n"
    "  fma.rn.f32   %f390, %f383, %f222, %f761;\n"
    "  fma.rn.f32   %f391, %f385, %f224, %f390;\n"
    "  fma.rn.f32   %f392, %f387, %f226, %f391;\n"
    "  fma.rn.f32   %f761, %f389, %f228, %f392;\n"
    "  fma.rn.f32   %f393, %f383, %f229, %f762;\n"
    "  fma.rn.f32   %f394, %f385, %f231, %f393;\n"
    "  fma.rn.f32   %f395, %f387, %f233, %f394;\n"
    "  fma.rn.f32   %f762, %f389, %f235, %f395;\n"
    "  fma.rn.f32   %f396, %f383, %f236, %f763;\n"
    "  fma.rn.f32   %f397, %f385, %f238, %f396;\n"
    "  fma.rn.f32   %f398, %f387, %f240, %f397;\n"
    "  fma.rn.f32   %f763, %f389, %f242, %f398;\n"
    "  fma.rn.f32   %f399, %f383, %f243, %f764;\n"
    "  fma.rn.f32   %f400, %f385, %f245, %f399;\n"
    "  fma.rn.f32   %f401, %f387, %f247, %f400;\n"
    "  fma.rn.f32   %f764, %f389, %f249, %f401;\n"
    "  fma.rn.f32   %f402, %f383, %f250, %f765;\n"
    "  fma.rn.f32   %f403, %f385, %f252, %f402;\n"
    "  fma.rn.f32   %f404, %f387, %f254, %f403;\n"
    "  fma.rn.f32   %f765, %f389, %f256, %f404;\n"
    "  fma.rn.f32   %f405, %f383, %f257, %f766;\n"
    "  fma.rn.f32   %f406, %f385, %f259, %f405;\n"
    "  fma.rn.f32   %f407, %f387, %f261, %f406;\n"
    "  fma.rn.f32   %f766, %f389, %f263, %f407;\n"
    "  fma.rn.f32   %f408, %f383, %f264, %f767;\n"
    "  fma.rn.f32   %f409, %f385, %f266, %f408;\n"
    "  fma.rn.f32   %f410, %f387, %f268, %f409;\n"
    "  fma.rn.f32   %f767, %f389, %f270, %f410;\n"
    "  mov.b32   %f411, %r796;\n"
    "  fma.rn.f32   %f412, %f411, %f211, %f768;\n"
    "  mov.b32   %f413, %r795;\n"
    "  fma.rn.f32   %f414, %f413, %f214, %f412;\n"
    "  mov.b32   %f415, %r797;\n"
    "  fma.rn.f32   %f416, %f415, %f217, %f414;\n"
    "  mov.b32   %f417, %r798;\n"
    "  fma.rn.f32   %f768, %f417, %f220, %f416;\n"
    "  fma.rn.f32   %f418, %f411, %f222, %f769;\n"
    "  fma.rn.f32   %f419, %f413, %f224, %f418;\n"
    "  fma.rn.f32   %f420, %f415, %f226, %f419;\n"
    "  fma.rn.f32   %f769, %f417, %f228, %f420;\n"
    "  fma.rn.f32   %f421, %f411, %f229, %f770;\n"
    "  fma.rn.f32   %f422, %f413, %f231, %f421;\n"
    "  fma.rn.f32   %f423, %f415, %f233, %f422;\n"
    "  fma.rn.f32   %f770, %f417, %f235, %f423;\n"
    "  fma.rn.f32   %f424, %f411, %f236, %f771;\n"
    "  fma.rn.f32   %f425, %f413, %f238, %f424;\n"
    "  fma.rn.f32   %f426, %f415, %f240, %f425;\n"
    "  fma.rn.f32   %f771, %f417, %f242, %f426;\n"
    "  fma.rn.f32   %f427, %f411, %f243, %f772;\n"
    "  fma.rn.f32   %f428, %f413, %f245, %f427;\n"
    "  fma.rn.f32   %f429, %f415, %f247, %f428;\n"
    "  fma.rn.f32   %f772, %f417, %f249, %f429;\n"
    "  fma.rn.f32   %f430, %f411, %f250, %f773;\n"
    "  fma.rn.f32   %f431, %f413, %f252, %f430;\n"
    "  fma.rn.f32   %f432, %f415, %f254, %f431;\n"
    "  fma.rn.f32   %f773, %f417, %f256, %f432;\n"
    "  fma.rn.f32   %f433, %f411, %f257, %f774;\n"
    "  fma.rn.f32   %f434, %f413, %f259, %f433;\n"
    "  fma.rn.f32   %f435, %f415, %f261, %f434;\n"
    "  fma.rn.f32   %f774, %f417, %f263, %f435;\n"
    "  fma.rn.f32   %f436, %f411, %f264, %f775;\n"
    "  fma.rn.f32   %f437, %f413, %f266, %f436;\n"
    "  fma.rn.f32   %f438, %f415, %f268, %f437;\n"
    "  fma.rn.f32   %f775, %f417, %f270, %f438;\n"
    "  mov.b32   %f439, %r800;\n"
    "  fma.rn.f32   %f440, %f439, %f211, %f776;\n"
    "  mov.b32   %f441, %r799;\n"
    "  fma.rn.f32   %f442, %f441, %f214, %f440;\n"
    "  mov.b32   %f443, %r801;\n"
    "  fma.rn.f32   %f444, %f443, %f217, %f442;\n"
    "  mov.b32   %f445, %r802;\n"
    "  fma.rn.f32   %f776, %f445, %f220, %f444;\n"
    "  fma.rn.f32   %f446, %f439, %f222, %f777;\n"
    "  fma.rn.f32   %f447, %f441, %f224, %f446;\n"
    "  fma.rn.f32   %f448, %f443, %f226, %f447;\n"
    "  fma.rn.f32   %f777, %f445, %f228, %f448;\n"
    "  fma.rn.f32   %f449, %f439, %f229, %f778;\n"
    "  fma.rn.f32   %f450, %f441, %f231, %f449;\n"
    "  fma.rn.f32   %f451, %f443, %f233, %f450;\n"
    "  fma.rn.f32   %f778, %f445, %f235, %f451;\n"
    "  fma.rn.f32   %f452, %f439, %f236, %f779;\n"
    "  fma.rn.f32   %f453, %f441, %f238, %f452;\n"
    "  fma.rn.f32   %f454, %f443, %f240, %f453;\n"
    "  fma.rn.f32   %f779, %f445, %f242, %f454;\n"
    "  fma.rn.f32   %f455, %f439, %f243, %f780;\n"
    "  fma.rn.f32   %f456, %f441, %f245, %f455;\n"
    "  fma.rn.f32   %f457, %f443, %f247, %f456;\n"
    "  fma.rn.f32   %f780, %f445, %f249, %f457;\n"
    "  fma.rn.f32   %f458, %f439, %f250, %f781;\n"
    "  fma.rn.f32   %f459, %f441, %f252, %f458;\n"
    "  fma.rn.f32   %f460, %f443, %f254, %f459;\n"
    "  fma.rn.f32   %f781, %f445, %f256, %f460;\n"
    "  fma.rn.f32   %f461, %f439, %f257, %f782;\n"
    "  fma.rn.f32   %f462, %f441, %f259, %f461;\n"
    "  fma.rn.f32   %f463, %f443, %f261, %f462;\n"
    "  fma.rn.f32   %f782, %f445, %f263, %f463;\n"
    "  fma.rn.f32   %f464, %f439, %f264, %f783;\n"
    "  fma.rn.f32   %f465, %f441, %f266, %f464;\n"
    "  fma.rn.f32   %f466, %f443, %f268, %f465;\n"
    "  fma.rn.f32   %f783, %f445, %f270, %f466;\n"
    "  add.s64   %rd138, %rd138, 2048;\n"
    "  add.s32   %r770, %r770, 128;\n"
    "  setp.lt.s32   %p28, %r770, %r2;\n"
    "  @%p28 bra   $L__BB4_8;\n"
    "\n"
    "  mov.b32   %r835, %f720;\n"
    "  mov.b32   %r836, %f721;\n"
    "  mov.b32   %r837, %f722;\n"
    "  mov.b32   %r838, %f723;\n"
    "  mov.b32   %r839, %f724;\n"
    "  mov.b32   %r840, %f725;\n"
    "  mov.b32   %r841, %f726;\n"
    "  mov.b32   %r842, %f727;\n"
    "  mov.b32   %r843, %f728;\n"
    "  mov.b32   %r844, %f729;\n"
    "  mov.b32   %r845, %f730;\n"
    "  mov.b32   %r846, %f731;\n"
    "  mov.b32   %r847, %f732;\n"
    "  mov.b32   %r848, %f733;\n"
    "  mov.b32   %r849, %f734;\n"
    "  mov.b32   %r850, %f735;\n"
    "  mov.b32   %r851, %f736;\n"
    "  mov.b32   %r852, %f737;\n"
    "  mov.b32   %r853, %f738;\n"
    "  mov.b32   %r854, %f739;\n"
    "  mov.b32   %r855, %f740;\n"
    "  mov.b32   %r856, %f741;\n"
    "  mov.b32   %r857, %f742;\n"
    "  mov.b32   %r858, %f743;\n"
    "  mov.b32   %r859, %f744;\n"
    "  mov.b32   %r860, %f745;\n"
    "  mov.b32   %r861, %f746;\n"
    "  mov.b32   %r862, %f747;\n"
    "  mov.b32   %r863, %f748;\n"
    "  mov.b32   %r864, %f749;\n"
    "  mov.b32   %r865, %f750;\n"
    "  mov.b32   %r866, %f751;\n"
    "  mov.b32   %r867, %f752;\n"
    "  mov.b32   %r868, %f753;\n"
    "  mov.b32   %r869, %f754;\n"
    "  mov.b32   %r870, %f755;\n"
    "  mov.b32   %r871, %f756;\n"
    "  mov.b32   %r872, %f757;\n"
    "  mov.b32   %r873, %f758;\n"
    "  mov.b32   %r874, %f759;\n"
    "  mov.b32   %r875, %f760;\n"
    "  mov.b32   %r876, %f761;\n"
    "  mov.b32   %r877, %f762;\n"
    "  mov.b32   %r878, %f763;\n"
    "  mov.b32   %r879, %f764;\n"
    "  mov.b32   %r880, %f765;\n"
    "  mov.b32   %r881, %f766;\n"
    "  mov.b32   %r882, %f767;\n"
    "  mov.b32   %r883, %f768;\n"
    "  mov.b32   %r884, %f769;\n"
    "  mov.b32   %r885, %f770;\n"
    "  mov.b32   %r886, %f771;\n"
    "  mov.b32   %r887, %f772;\n"
    "  mov.b32   %r888, %f773;\n"
    "  mov.b32   %r889, %f774;\n"
    "  mov.b32   %r890, %f775;\n"
    "  mov.b32   %r891, %f776;\n"
    "  mov.b32   %r892, %f777;\n"
    "  mov.b32   %r893, %f778;\n"
    "  mov.b32   %r894, %f779;\n"
    "  mov.b32   %r895, %f780;\n"
    "  mov.b32   %r896, %f781;\n"
    "  mov.b32   %r897, %f782;\n"
    "  mov.b32   %r898, %f783;\n"
    "\n"
    "$L__BB4_42:\n"
    "  mov.u32   %r765, %tid.x;\n"
    "  and.b32    %r552, %r765, 16;\n"
    "  mov.u32   %r553, 16;\n"
    "  setp.eq.s32   %p29, %r552, 0;\n"
    "  selp.b32   %r554, %r867, %r835, %p29;\n"
    "  selp.b32   %r555, %r835, %r867, %p29;\n"
    "  mov.b32   %f467, %r555;\n"
    "  mov.u32   %r556, 31;\n"
    "  mov.u32   %r557, -1;\n"
    "  shfl.sync.bfly.b32   %r558|%p30, %r554, %r553, %r556, %r557;\n"
    "  mov.b32   %f468, %r558;\n"
    "  add.f32   %f469, %f467, %f468;\n"
    "  selp.b32   %r559, %r868, %r836, %p29;\n"
    "  selp.b32   %r560, %r836, %r868, %p29;\n"
    "  mov.b32   %f470, %r560;\n"
    "  shfl.sync.bfly.b32   %r561|%p31, %r559, %r553, %r556, %r557;\n"
    "  mov.b32   %f471, %r561;\n"
    "  add.f32   %f472, %f470, %f471;\n"
    "  selp.b32   %r562, %r869, %r837, %p29;\n"
    "  selp.b32   %r563, %r837, %r869, %p29;\n"
    "  mov.b32   %f473, %r563;\n"
    "  shfl.sync.bfly.b32   %r564|%p32, %r562, %r553, %r556, %r557;\n"
    "  mov.b32   %f474, %r564;\n"
    "  add.f32   %f475, %f473, %f474;\n"
    "  selp.b32   %r565, %r870, %r838, %p29;\n"
    "  selp.b32   %r566, %r838, %r870, %p29;\n"
    "  mov.b32   %f476, %r566;\n"
    "  shfl.sync.bfly.b32   %r567|%p33, %r565, %r553, %r556, %r557;\n"
    "  mov.b32   %f477, %r567;\n"
    "  add.f32   %f478, %f476, %f477;\n"
    "  selp.b32   %r568, %r871, %r839, %p29;\n"
    "  selp.b32   %r569, %r839, %r871, %p29;\n"
    "  mov.b32   %f479, %r569;\n"
    "  shfl.sync.bfly.b32   %r570|%p34, %r568, %r553, %r556, %r557;\n"
    "  mov.b32   %f480, %r570;\n"
    "  add.f32   %f481, %f479, %f480;\n"
    "  selp.b32   %r571, %r872, %r840, %p29;\n"
    "  selp.b32   %r572, %r840, %r872, %p29;\n"
    "  mov.b32   %f482, %r572;\n"
    "  shfl.sync.bfly.b32   %r573|%p35, %r571, %r553, %r556, %r557;\n"
    "  mov.b32   %f483, %r573;\n"
    "  add.f32   %f484, %f482, %f483;\n"
    "  selp.b32   %r574, %r873, %r841, %p29;\n"
    "  selp.b32   %r575, %r841, %r873, %p29;\n"
    "  mov.b32   %f485, %r575;\n"
    "  shfl.sync.bfly.b32   %r576|%p36, %r574, %r553, %r556, %r557;\n"
    "  mov.b32   %f486, %r576;\n"
    "  add.f32   %f487, %f485, %f486;\n"
    "  selp.b32   %r577, %r874, %r842, %p29;\n"
    "  selp.b32   %r578, %r842, %r874, %p29;\n"
    "  mov.b32   %f488, %r578;\n"
    "  shfl.sync.bfly.b32   %r579|%p37, %r577, %r553, %r556, %r557;\n"
    "  mov.b32   %f489, %r579;\n"
    "  add.f32   %f490, %f488, %f489;\n"
    "  selp.b32   %r580, %r875, %r843, %p29;\n"
    "  selp.b32   %r581, %r843, %r875, %p29;\n"
    "  mov.b32   %f491, %r581;\n"
    "  shfl.sync.bfly.b32   %r582|%p38, %r580, %r553, %r556, %r557;\n"
    "  mov.b32   %f492, %r582;\n"
    "  add.f32   %f493, %f491, %f492;\n"
    "  selp.b32   %r583, %r876, %r844, %p29;\n"
    "  selp.b32   %r584, %r844, %r876, %p29;\n"
    "  mov.b32   %f494, %r584;\n"
    "  shfl.sync.bfly.b32   %r585|%p39, %r583, %r553, %r556, %r557;\n"
    "  mov.b32   %f495, %r585;\n"
    "  add.f32   %f496, %f494, %f495;\n"
    "  selp.b32   %r586, %r877, %r845, %p29;\n"
    "  selp.b32   %r587, %r845, %r877, %p29;\n"
    "  mov.b32   %f497, %r587;\n"
    "  shfl.sync.bfly.b32   %r588|%p40, %r586, %r553, %r556, %r557;\n"
    "  mov.b32   %f498, %r588;\n"
    "  add.f32   %f499, %f497, %f498;\n"
    "  selp.b32   %r589, %r878, %r846, %p29;\n"
    "  selp.b32   %r590, %r846, %r878, %p29;\n"
    "  mov.b32   %f500, %r590;\n"
    "  shfl.sync.bfly.b32   %r591|%p41, %r589, %r553, %r556, %r557;\n"
    "  mov.b32   %f501, %r591;\n"
    "  add.f32   %f502, %f500, %f501;\n"
    "  selp.b32   %r592, %r879, %r847, %p29;\n"
    "  selp.b32   %r593, %r847, %r879, %p29;\n"
    "  mov.b32   %f503, %r593;\n"
    "  shfl.sync.bfly.b32   %r594|%p42, %r592, %r553, %r556, %r557;\n"
    "  mov.b32   %f504, %r594;\n"
    "  add.f32   %f505, %f503, %f504;\n"
    "  selp.b32   %r595, %r880, %r848, %p29;\n"
    "  selp.b32   %r596, %r848, %r880, %p29;\n"
    "  mov.b32   %f506, %r596;\n"
    "  shfl.sync.bfly.b32   %r597|%p43, %r595, %r553, %r556, %r557;\n"
    "  mov.b32   %f507, %r597;\n"
    "  add.f32   %f508, %f506, %f507;\n"
    "  selp.b32   %r598, %r881, %r849, %p29;\n"
    "  selp.b32   %r599, %r849, %r881, %p29;\n"
    "  mov.b32   %f509, %r599;\n"
    "  shfl.sync.bfly.b32   %r600|%p44, %r598, %r553, %r556, %r557;\n"
    "  mov.b32   %f510, %r600;\n"
    "  add.f32   %f511, %f509, %f510;\n"
    "  selp.b32   %r601, %r882, %r850, %p29;\n"
    "  selp.b32   %r602, %r850, %r882, %p29;\n"
    "  mov.b32   %f512, %r602;\n"
    "  shfl.sync.bfly.b32   %r603|%p45, %r601, %r553, %r556, %r557;\n"
    "  mov.b32   %f513, %r603;\n"
    "  add.f32   %f514, %f512, %f513;\n"
    "  selp.b32   %r604, %r883, %r851, %p29;\n"
    "  selp.b32   %r605, %r851, %r883, %p29;\n"
    "  mov.b32   %f515, %r605;\n"
    "  shfl.sync.bfly.b32   %r606|%p46, %r604, %r553, %r556, %r557;\n"
    "  mov.b32   %f516, %r606;\n"
    "  add.f32   %f517, %f515, %f516;\n"
    "  selp.b32   %r607, %r884, %r852, %p29;\n"
    "  selp.b32   %r608, %r852, %r884, %p29;\n"
    "  mov.b32   %f518, %r608;\n"
    "  shfl.sync.bfly.b32   %r609|%p47, %r607, %r553, %r556, %r557;\n"
    "  mov.b32   %f519, %r609;\n"
    "  add.f32   %f520, %f518, %f519;\n"
    "  selp.b32   %r610, %r885, %r853, %p29;\n"
    "  selp.b32   %r611, %r853, %r885, %p29;\n"
    "  mov.b32   %f521, %r611;\n"
    "  shfl.sync.bfly.b32   %r612|%p48, %r610, %r553, %r556, %r557;\n"
    "  mov.b32   %f522, %r612;\n"
    "  add.f32   %f523, %f521, %f522;\n"
    "  selp.b32   %r613, %r886, %r854, %p29;\n"
    "  selp.b32   %r614, %r854, %r886, %p29;\n"
    "  mov.b32   %f524, %r614;\n"
    "  shfl.sync.bfly.b32   %r615|%p49, %r613, %r553, %r556, %r557;\n"
    "  mov.b32   %f525, %r615;\n"
    "  add.f32   %f526, %f524, %f525;\n"
    "  selp.b32   %r616, %r887, %r855, %p29;\n"
    "  selp.b32   %r617, %r855, %r887, %p29;\n"
    "  mov.b32   %f527, %r617;\n"
    "  shfl.sync.bfly.b32   %r618|%p50, %r616, %r553, %r556, %r557;\n"
    "  mov.b32   %f528, %r618;\n"
    "  add.f32   %f529, %f527, %f528;\n"
    "  selp.b32   %r619, %r888, %r856, %p29;\n"
    "  selp.b32   %r620, %r856, %r888, %p29;\n"
    "  mov.b32   %f530, %r620;\n"
    "  shfl.sync.bfly.b32   %r621|%p51, %r619, %r553, %r556, %r557;\n"
    "  mov.b32   %f531, %r621;\n"
    "  add.f32   %f532, %f530, %f531;\n"
    "  selp.b32   %r622, %r889, %r857, %p29;\n"
    "  selp.b32   %r623, %r857, %r889, %p29;\n"
    "  mov.b32   %f533, %r623;\n"
    "  shfl.sync.bfly.b32   %r624|%p52, %r622, %r553, %r556, %r557;\n"
    "  mov.b32   %f534, %r624;\n"
    "  add.f32   %f535, %f533, %f534;\n"
    "  selp.b32   %r625, %r890, %r858, %p29;\n"
    "  selp.b32   %r626, %r858, %r890, %p29;\n"
    "  mov.b32   %f536, %r626;\n"
    "  shfl.sync.bfly.b32   %r627|%p53, %r625, %r553, %r556, %r557;\n"
    "  mov.b32   %f537, %r627;\n"
    "  add.f32   %f538, %f536, %f537;\n"
    "  selp.b32   %r628, %r891, %r859, %p29;\n"
    "  selp.b32   %r629, %r859, %r891, %p29;\n"
    "  mov.b32   %f539, %r629;\n"
    "  shfl.sync.bfly.b32   %r630|%p54, %r628, %r553, %r556, %r557;\n"
    "  mov.b32   %f540, %r630;\n"
    "  add.f32   %f541, %f539, %f540;\n"
    "  selp.b32   %r631, %r892, %r860, %p29;\n"
    "  selp.b32   %r632, %r860, %r892, %p29;\n"
    "  mov.b32   %f542, %r632;\n"
    "  shfl.sync.bfly.b32   %r633|%p55, %r631, %r553, %r556, %r557;\n"
    "  mov.b32   %f543, %r633;\n"
    "  add.f32   %f544, %f542, %f543;\n"
    "  selp.b32   %r634, %r893, %r861, %p29;\n"
    "  selp.b32   %r635, %r861, %r893, %p29;\n"
    "  mov.b32   %f545, %r635;\n"
    "  shfl.sync.bfly.b32   %r636|%p56, %r634, %r553, %r556, %r557;\n"
    "  mov.b32   %f546, %r636;\n"
    "  add.f32   %f547, %f545, %f546;\n"
    "  selp.b32   %r637, %r894, %r862, %p29;\n"
    "  selp.b32   %r638, %r862, %r894, %p29;\n"
    "  mov.b32   %f548, %r638;\n"
    "  shfl.sync.bfly.b32   %r639|%p57, %r637, %r553, %r556, %r557;\n"
    "  mov.b32   %f549, %r639;\n"
    "  add.f32   %f550, %f548, %f549;\n"
    "  selp.b32   %r640, %r895, %r863, %p29;\n"
    "  selp.b32   %r641, %r863, %r895, %p29;\n"
    "  mov.b32   %f551, %r641;\n"
    "  shfl.sync.bfly.b32   %r642|%p58, %r640, %r553, %r556, %r557;\n"
    "  mov.b32   %f552, %r642;\n"
    "  add.f32   %f553, %f551, %f552;\n"
    "  selp.b32   %r643, %r896, %r864, %p29;\n"
    "  selp.b32   %r644, %r864, %r896, %p29;\n"
    "  mov.b32   %f554, %r644;\n"
    "  shfl.sync.bfly.b32   %r645|%p59, %r643, %r553, %r556, %r557;\n"
    "  mov.b32   %f555, %r645;\n"
    "  add.f32   %f556, %f554, %f555;\n"
    "  selp.b32   %r646, %r897, %r865, %p29;\n"
    "  selp.b32   %r647, %r865, %r897, %p29;\n"
    "  mov.b32   %f557, %r647;\n"
    "  shfl.sync.bfly.b32   %r648|%p60, %r646, %r553, %r556, %r557;\n"
    "  mov.b32   %f558, %r648;\n"
    "  add.f32   %f559, %f557, %f558;\n"
    "  selp.b32   %r649, %r898, %r866, %p29;\n"
    "  selp.b32   %r650, %r866, %r898, %p29;\n"
    "  mov.b32   %f560, %r650;\n"
    "  shfl.sync.bfly.b32   %r651|%p61, %r649, %r553, %r556, %r557;\n"
    "  mov.b32   %f561, %r651;\n"
    "  add.f32   %f562, %f560, %f561;\n"
    "  and.b32    %r652, %r765, 8;\n"
    "  mov.u32   %r653, 8;\n"
    "  setp.eq.s32   %p62, %r652, 0;\n"
    "  selp.f32   %f563, %f517, %f469, %p62;\n"
    "  selp.f32   %f564, %f469, %f517, %p62;\n"
    "  mov.b32   %r654, %f563;\n"
    "  shfl.sync.bfly.b32   %r655|%p63, %r654, %r653, %r556, %r557;\n"
    "  mov.b32   %f565, %r655;\n"
    "  add.f32   %f566, %f564, %f565;\n"
    "  selp.f32   %f567, %f520, %f472, %p62;\n"
    "  selp.f32   %f568, %f472, %f520, %p62;\n"
    "  mov.b32   %r656, %f567;\n"
    "  shfl.sync.bfly.b32   %r657|%p64, %r656, %r653, %r556, %r557;\n"
    "  mov.b32   %f569, %r657;\n"
    "  add.f32   %f570, %f568, %f569;\n"
    "  selp.f32   %f571, %f523, %f475, %p62;\n"
    "  selp.f32   %f572, %f475, %f523, %p62;\n"
    "  mov.b32   %r658, %f571;\n"
    "  shfl.sync.bfly.b32   %r659|%p65, %r658, %r653, %r556, %r557;\n"
    "  mov.b32   %f573, %r659;\n"
    "  add.f32   %f574, %f572, %f573;\n"
    "  selp.f32   %f575, %f526, %f478, %p62;\n"
    "  selp.f32   %f576, %f478, %f526, %p62;\n"
    "  mov.b32   %r660, %f575;\n"
    "  shfl.sync.bfly.b32   %r661|%p66, %r660, %r653, %r556, %r557;\n"
    "  mov.b32   %f577, %r661;\n"
    "  add.f32   %f578, %f576, %f577;\n"
    "  selp.f32   %f579, %f529, %f481, %p62;\n"
    "  selp.f32   %f580, %f481, %f529, %p62;\n"
    "  mov.b32   %r662, %f579;\n"
    "  shfl.sync.bfly.b32   %r663|%p67, %r662, %r653, %r556, %r557;\n"
    "  mov.b32   %f581, %r663;\n"
    "  add.f32   %f582, %f580, %f581;\n"
    "  selp.f32   %f583, %f532, %f484, %p62;\n"
    "  selp.f32   %f584, %f484, %f532, %p62;\n"
    "  mov.b32   %r664, %f583;\n"
    "  shfl.sync.bfly.b32   %r665|%p68, %r664, %r653, %r556, %r557;\n"
    "  mov.b32   %f585, %r665;\n"
    "  add.f32   %f586, %f584, %f585;\n"
    "  selp.f32   %f587, %f535, %f487, %p62;\n"
    "  selp.f32   %f588, %f487, %f535, %p62;\n"
    "  mov.b32   %r666, %f587;\n"
    "  shfl.sync.bfly.b32   %r667|%p69, %r666, %r653, %r556, %r557;\n"
    "  mov.b32   %f589, %r667;\n"
    "  add.f32   %f590, %f588, %f589;\n"
    "  selp.f32   %f591, %f538, %f490, %p62;\n"
    "  selp.f32   %f592, %f490, %f538, %p62;\n"
    "  mov.b32   %r668, %f591;\n"
    "  shfl.sync.bfly.b32   %r669|%p70, %r668, %r653, %r556, %r557;\n"
    "  mov.b32   %f593, %r669;\n"
    "  add.f32   %f594, %f592, %f593;\n"
    "  selp.f32   %f595, %f541, %f493, %p62;\n"
    "  selp.f32   %f596, %f493, %f541, %p62;\n"
    "  mov.b32   %r670, %f595;\n"
    "  shfl.sync.bfly.b32   %r671|%p71, %r670, %r653, %r556, %r557;\n"
    "  mov.b32   %f597, %r671;\n"
    "  add.f32   %f598, %f596, %f597;\n"
    "  selp.f32   %f599, %f544, %f496, %p62;\n"
    "  selp.f32   %f600, %f496, %f544, %p62;\n"
    "  mov.b32   %r672, %f599;\n"
    "  shfl.sync.bfly.b32   %r673|%p72, %r672, %r653, %r556, %r557;\n"
    "  mov.b32   %f601, %r673;\n"
    "  add.f32   %f602, %f600, %f601;\n"
    "  selp.f32   %f603, %f547, %f499, %p62;\n"
    "  selp.f32   %f604, %f499, %f547, %p62;\n"
    "  mov.b32   %r674, %f603;\n"
    "  shfl.sync.bfly.b32   %r675|%p73, %r674, %r653, %r556, %r557;\n"
    "  mov.b32   %f605, %r675;\n"
    "  add.f32   %f606, %f604, %f605;\n"
    "  selp.f32   %f607, %f550, %f502, %p62;\n"
    "  selp.f32   %f608, %f502, %f550, %p62;\n"
    "  mov.b32   %r676, %f607;\n"
    "  shfl.sync.bfly.b32   %r677|%p74, %r676, %r653, %r556, %r557;\n"
    "  mov.b32   %f609, %r677;\n"
    "  add.f32   %f610, %f608, %f609;\n"
    "  selp.f32   %f611, %f553, %f505, %p62;\n"
    "  selp.f32   %f612, %f505, %f553, %p62;\n"
    "  mov.b32   %r678, %f611;\n"
    "  shfl.sync.bfly.b32   %r679|%p75, %r678, %r653, %r556, %r557;\n"
    "  mov.b32   %f613, %r679;\n"
    "  add.f32   %f614, %f612, %f613;\n"
    "  selp.f32   %f615, %f556, %f508, %p62;\n"
    "  selp.f32   %f616, %f508, %f556, %p62;\n"
    "  mov.b32   %r680, %f615;\n"
    "  shfl.sync.bfly.b32   %r681|%p76, %r680, %r653, %r556, %r557;\n"
    "  mov.b32   %f617, %r681;\n"
    "  add.f32   %f618, %f616, %f617;\n"
    "  selp.f32   %f619, %f559, %f511, %p62;\n"
    "  selp.f32   %f620, %f511, %f559, %p62;\n"
    "  mov.b32   %r682, %f619;\n"
    "  shfl.sync.bfly.b32   %r683|%p77, %r682, %r653, %r556, %r557;\n"
    "  mov.b32   %f621, %r683;\n"
    "  add.f32   %f622, %f620, %f621;\n"
    "  selp.f32   %f623, %f562, %f514, %p62;\n"
    "  selp.f32   %f624, %f514, %f562, %p62;\n"
    "  mov.b32   %r684, %f623;\n"
    "  shfl.sync.bfly.b32   %r685|%p78, %r684, %r653, %r556, %r557;\n"
    "  mov.b32   %f625, %r685;\n"
    "  add.f32   %f626, %f624, %f625;\n"
    "  and.b32    %r686, %r765, 4;\n"
    "  mov.u32   %r687, 4;\n"
    "  setp.eq.s32   %p79, %r686, 0;\n"
    "  selp.f32   %f627, %f598, %f566, %p79;\n"
    "  selp.f32   %f628, %f566, %f598, %p79;\n"
    "  mov.b32   %r688, %f627;\n"
    "  shfl.sync.bfly.b32   %r689|%p80, %r688, %r687, %r556, %r557;\n"
    "  mov.b32   %f629, %r689;\n"
    "  add.f32   %f630, %f628, %f629;\n"
    "  selp.f32   %f631, %f602, %f570, %p79;\n"
    "  selp.f32   %f632, %f570, %f602, %p79;\n"
    "  mov.b32   %r690, %f631;\n"
    "  shfl.sync.bfly.b32   %r691|%p81, %r690, %r687, %r556, %r557;\n"
    "  mov.b32   %f633, %r691;\n"
    "  add.f32   %f634, %f632, %f633;\n"
    "  selp.f32   %f635, %f606, %f574, %p79;\n"
    "  selp.f32   %f636, %f574, %f606, %p79;\n"
    "  mov.b32   %r692, %f635;\n"
    "  shfl.sync.bfly.b32   %r693|%p82, %r692, %r687, %r556, %r557;\n"
    "  mov.b32   %f637, %r693;\n"
    "  add.f32   %f638, %f636, %f637;\n"
    "  selp.f32   %f639, %f610, %f578, %p79;\n"
    "  selp.f32   %f640, %f578, %f610, %p79;\n"
    "  mov.b32   %r694, %f639;\n"
    "  shfl.sync.bfly.b32   %r695|%p83, %r694, %r687, %r556, %r557;\n"
    "  mov.b32   %f641, %r695;\n"
    "  add.f32   %f642, %f640, %f641;\n"
    "  selp.f32   %f643, %f614, %f582, %p79;\n"
    "  selp.f32   %f644, %f582, %f614, %p79;\n"
    "  mov.b32   %r696, %f643;\n"
    "  shfl.sync.bfly.b32   %r697|%p84, %r696, %r687, %r556, %r557;\n"
    "  mov.b32   %f645, %r697;\n"
    "  add.f32   %f646, %f644, %f645;\n"
    "  selp.f32   %f647, %f618, %f586, %p79;\n"
    "  selp.f32   %f648, %f586, %f618, %p79;\n"
    "  mov.b32   %r698, %f647;\n"
    "  shfl.sync.bfly.b32   %r699|%p85, %r698, %r687, %r556, %r557;\n"
    "  mov.b32   %f649, %r699;\n"
    "  add.f32   %f650, %f648, %f649;\n"
    "  selp.f32   %f651, %f622, %f590, %p79;\n"
    "  selp.f32   %f652, %f590, %f622, %p79;\n"
    "  mov.b32   %r700, %f651;\n"
    "  shfl.sync.bfly.b32   %r701|%p86, %r700, %r687, %r556, %r557;\n"
    "  mov.b32   %f653, %r701;\n"
    "  add.f32   %f654, %f652, %f653;\n"
    "  selp.f32   %f655, %f626, %f594, %p79;\n"
    "  selp.f32   %f656, %f594, %f626, %p79;\n"
    "  mov.b32   %r702, %f655;\n"
    "  shfl.sync.bfly.b32   %r703|%p87, %r702, %r687, %r556, %r557;\n"
    "  mov.b32   %f657, %r703;\n"
    "  add.f32   %f658, %f656, %f657;\n"
    "  and.b32    %r704, %r765, 2;\n"
    "  mov.u32   %r705, 2;\n"
    "  setp.eq.s32   %p88, %r704, 0;\n"
    "  selp.f32   %f659, %f646, %f630, %p88;\n"
    "  selp.f32   %f660, %f630, %f646, %p88;\n"
    "  mov.b32   %r706, %f659;\n"
    "  shfl.sync.bfly.b32   %r707|%p89, %r706, %r705, %r556, %r557;\n"
    "  mov.b32   %f661, %r707;\n"
    "  add.f32   %f662, %f660, %f661;\n"
    "  selp.f32   %f663, %f650, %f634, %p88;\n"
    "  selp.f32   %f664, %f634, %f650, %p88;\n"
    "  mov.b32   %r708, %f663;\n"
    "  shfl.sync.bfly.b32   %r709|%p90, %r708, %r705, %r556, %r557;\n"
    "  mov.b32   %f665, %r709;\n"
    "  add.f32   %f666, %f664, %f665;\n"
    "  selp.f32   %f667, %f654, %f638, %p88;\n"
    "  selp.f32   %f668, %f638, %f654, %p88;\n"
    "  mov.b32   %r710, %f667;\n"
    "  shfl.sync.bfly.b32   %r711|%p91, %r710, %r705, %r556, %r557;\n"
    "  mov.b32   %f669, %r711;\n"
    "  add.f32   %f670, %f668, %f669;\n"
    "  selp.f32   %f671, %f658, %f642, %p88;\n"
    "  selp.f32   %f672, %f642, %f658, %p88;\n"
    "  mov.b32   %r712, %f671;\n"
    "  shfl.sync.bfly.b32   %r713|%p92, %r712, %r705, %r556, %r557;\n"
    "  mov.b32   %f673, %r713;\n"
    "  add.f32   %f674, %f672, %f673;\n"
    "  mov.u32   %r714, 1;\n"
    "  and.b32    %r715, %r765, 1;\n"
    "  setp.eq.b32   %p93, %r715, 1;\n"
    "  selp.f32   %f675, %f662, %f670, %p93;\n"
    "  selp.f32   %f676, %f670, %f662, %p93;\n"
    "  mov.b32   %r716, %f675;\n"
    "  shfl.sync.bfly.b32   %r717|%p94, %r716, %r714, %r556, %r557;\n"
    "  mov.b32   %f677, %r717;\n"
    "  add.f32   %f129, %f676, %f677;\n"
    "  selp.f32   %f678, %f666, %f674, %p93;\n"
    "  selp.f32   %f679, %f674, %f666, %p93;\n"
    "  mov.b32   %r718, %f678;\n"
    "  shfl.sync.bfly.b32   %r719|%p95, %r718, %r714, %r556, %r557;\n"
    "  mov.b32   %f680, %r719;\n"
    "  add.f32   %f130, %f679, %f680;\n"
    "  shr.u32   %r720, %r765, 5;\n"
    "  setp.eq.s32   %p96, %r720, 0;\n"
    "  @%p96 bra   $L__BB4_44;\n"
    "\n"
    "  mov.u32   %r766, %tid.x;\n"
    "  shl.b32   %r722, %r766, 3;\n"
    "  and.b32    %r723, %r722, -256;\n"
    "  mov.u32   %r724, _ZZ12alien_sk_f32E3red;\n"
    "  add.s32   %r725, %r724, %r723;\n"
    "  and.b32    %r726, %r722, 248;\n"
    "  add.s32   %r727, %r725, %r726;\n"
    "  st.shared.v2.f32   [%r727+-256], {%f129, %f130};\n"
    "\n"
    "$L__BB4_44:\n"
    "  setp.ne.s32   %p97, %r720, 0;\n"
    "  bar.sync   0;\n"
    "  @%p97 bra   $L__BB4_61;\n"
    "  bra.uni   $L__BB4_45;\n"
    "\n"
    "$L__BB4_61:\n"
    "  ret;\n"
    "\n"
    "$L__BB4_45:\n"
    "  mov.u32   %r767, %tid.x;\n"
    "  ld.param.u32   %r760, [alien_sk_f32_param_8];\n"
    "  shl.b32   %r731, %r767, 3;\n"
    "  and.b32    %r732, %r731, 248;\n"
    "  mov.u32   %r733, _ZZ12alien_sk_f32E3red;\n"
    "  add.s32   %r734, %r733, %r732;\n"
    "  ld.shared.v2.f32   {%f681, %f682}, [%r734];\n"
    "  add.f32   %f685, %f129, %f681;\n"
    "  add.f32   %f686, %f682, %f130;\n"
    "  ld.shared.v2.f32   {%f687, %f688}, [%r734+256];\n"
    "  add.f32   %f691, %f685, %f687;\n"
    "  add.f32   %f692, %f688, %f686;\n"
    "  ld.shared.v2.f32   {%f693, %f694}, [%r734+512];\n"
    "  add.f32   %f131, %f691, %f693;\n"
    "  add.f32   %f132, %f694, %f692;\n"
    "  mov.b32   %r904, %f131;\n"
    "  mov.b32   %r905, %f132;\n"
    "  setp.lt.s32   %p98, %r760, 2;\n"
    "  @%p98 bra   $L__BB4_57;\n"
    "\n"
    "  mov.u32   %r769, %tid.x;\n"
    "  mov.u32   %r761, %ctaid.y;\n"
    "  mov.u32   %r736, %nctaid.x;\n"
    "  cvt.s64.s32   %rd15, %r736;\n"
    "  mul.wide.s32   %rd93, %r761, %r736;\n"
    "  mov.u32   %r738, %ctaid.x;\n"
    "  cvt.s64.s32   %rd16, %r738;\n"
    "  add.s64   %rd94, %rd93, %rd16;\n"
    "  shl.b64   %rd95, %rd94, 5;\n"
    "  and.b32    %r740, %r769, 31;\n"
    "  cvt.u64.u32   %rd17, %r740;\n"
    "  or.b64    %rd96, %rd95, %rd17;\n"
    "  shl.b64   %rd97, %rd96, 3;\n"
    "  add.s64   %rd92, %rd29, %rd97;\n"
    "  st.global.cg.v2.f32 [%rd92], {%f131,%f132};\n"
    "  membar.gl;\n"
    "  bar.warp.sync   -1;\n"
    "  setp.ne.s32   %p99, %r740, 0;\n"
    "  mov.u32   %r735, 0;\n"
    "  mov.u32   %r899, %r735;\n"
    "  @%p99 bra   $L__BB4_48;\n"
    "\n"
    "  ld.param.u64   %rd135, [alien_sk_f32_param_4];\n"
    "  cvta.to.global.u64   %rd98, %rd135;\n"
    "  shl.b64   %rd99, %rd16, 2;\n"
    "  add.s64   %rd100, %rd98, %rd99;\n"
    "  atom.global.add.u32   %r899, [%rd100], 1;\n"
    "\n"
    "$L__BB4_48:\n"
    "  ld.param.u32   %r762, [alien_sk_f32_param_8];\n"
    "  mov.u32   %r741, 31;\n"
    "  mov.u32   %r743, -1;\n"
    "  shfl.sync.idx.b32   %r266|%p100, %r899, %r735, %r741, %r743;\n"
    "  add.s32   %r744, %r762, -1;\n"
    "  setp.ne.s32   %p101, %r266, %r744;\n"
    "  @%p101 bra   $L__BB4_61;\n"
    "\n"
    "  ld.param.u32   %r763, [alien_sk_f32_param_8];\n"
    "  bar.warp.sync   -1;\n"
    "  membar.gl;\n"
    "  and.b32    %r903, %r763, 3;\n"
    "  setp.lt.u32   %p102, %r266, 3;\n"
    "  mov.u32   %r902, 0;\n"
    "  mov.f32   %f793, 0f00000000;\n"
    "  mov.f32   %f792, %f793;\n"
    "  @%p102 bra   $L__BB4_52;\n"
    "\n"
    "  ld.param.u32   %r764, [alien_sk_f32_param_8];\n"
    "  sub.s32   %r901, %r764, %r903;\n"
    "  shl.b64   %rd101, %rd16, 6;\n"
    "  shl.b64   %rd102, %rd17, 1;\n"
    "  or.b64    %rd103, %rd102, %rd101;\n"
    "  shl.b64   %rd104, %rd103, 2;\n"
    "  add.s64   %rd139, %rd29, %rd104;\n"
    "  shl.b64   %rd19, %rd15, 8;\n"
    "  mov.u32   %r902, 0;\n"
    "  mov.f32   %f793, 0f00000000;\n"
    "\n"
    "$L__BB4_51:\n"
    "  ld.global.cg.v2.f32 {%f704,%f705}, [%rd139];\n"
    "  add.f32   %f712, %f792, %f704;\n"
    "  add.f32   %f713, %f705, %f793;\n"
    "  add.s64   %rd106, %rd139, %rd19;\n"
    "  ld.global.cg.v2.f32 {%f706,%f707}, [%rd106];\n"
    "  add.f32   %f714, %f712, %f706;\n"
    "  add.f32   %f715, %f707, %f713;\n"
    "  add.s64   %rd107, %rd106, %rd19;\n"
    "  ld.global.cg.v2.f32 {%f708,%f709}, [%rd107];\n"
    "  add.f32   %f716, %f714, %f708;\n"
    "  add.f32   %f717, %f709, %f715;\n"
    "  add.s64   %rd108, %rd107, %rd19;\n"
    "  add.s64   %rd139, %rd108, %rd19;\n"
    "  ld.global.cg.v2.f32 {%f710,%f711}, [%rd108];\n"
    "  add.f32   %f792, %f716, %f710;\n"
    "  add.f32   %f793, %f711, %f717;\n"
    "  add.s32   %r902, %r902, 4;\n"
    "  add.s32   %r901, %r901, -4;\n"
    "  setp.ne.s32   %p103, %r901, 0;\n"
    "  @%p103 bra   $L__BB4_51;\n"
    "\n"
    "$L__BB4_52:\n"
    "  setp.eq.s32   %p104, %r903, 0;\n"
    "  @%p104 bra   $L__BB4_55;\n"
    "\n"
    "  cvt.s64.s32   %rd140, %r902;\n"
    "\n"
    "$L__BB4_54:\n"
    "  .pragma \"nounroll\";\n"
    "  mul.lo.s64   %rd110, %rd140, %rd15;\n"
    "  add.s64   %rd111, %rd110, %rd16;\n"
    "  shl.b64   %rd112, %rd111, 5;\n"
    "  or.b64    %rd113, %rd112, %rd17;\n"
    "  shl.b64   %rd114, %rd113, 3;\n"
    "  add.s64   %rd109, %rd29, %rd114;\n"
    "  ld.global.cg.v2.f32 {%f718,%f719}, [%rd109];\n"
    "  add.f32   %f792, %f792, %f718;\n"
    "  add.f32   %f793, %f719, %f793;\n"
    "  add.s64   %rd140, %rd140, 1;\n"
    "  add.s32   %r903, %r903, -1;\n"
    "  setp.ne.s32   %p105, %r903, 0;\n"
    "  @%p105 bra   $L__BB4_54;\n"
    "\n"
    "$L__BB4_55:\n"
    "  mov.b32   %r904, %f792;\n"
    "  mov.b32   %r905, %f793;\n"
    "  @%p99 bra   $L__BB4_57;\n"
    "\n"
    "  ld.param.u64   %rd134, [alien_sk_f32_param_4];\n"
    "  cvta.to.global.u64   %rd115, %rd134;\n"
    "  shl.b64   %rd116, %rd16, 2;\n"
    "  add.s64   %rd117, %rd115, %rd116;\n"
    "  mov.u32   %r749, 0;\n"
    "  st.global.u32   [%rd117], %r749;\n"
    "\n"
    "$L__BB4_57:\n"
    "  mov.u32   %r768, %tid.x;\n"
    "  and.b32    %r751, %r768, 31;\n"
    "  shl.b32   %r752, %r768, 1;\n"
    "  and.b32    %r280, %r752, 62;\n"
    "  cvt.s64.s32   %rd25, %r286;\n"
    "  shr.u32   %r753, %r751, 2;\n"
    "  and.b32    %r281, %r752, 6;\n"
    "  setp.ge.s32   %p107, %r281, %r285;\n"
    "  mov.u32   %r754, %ctaid.x;\n"
    "  shl.b32   %r755, %r754, 3;\n"
    "  or.b32    %r282, %r753, %r755;\n"
    "  setp.ge.s32   %p108, %r282, %r286;\n"
    "  or.pred    %p109, %p107, %p108;\n"
    "  @%p109 bra   $L__BB4_59;\n"
    "\n"
    "  ld.param.u64   %rd133, [alien_sk_f32_param_2];\n"
    "  cvt.u64.u32   %rd118, %r281;\n"
    "  mul.lo.s64   %rd119, %rd118, %rd25;\n"
    "  cvt.s64.s32   %rd120, %r282;\n"
    "  add.s64   %rd121, %rd119, %rd120;\n"
    "  cvta.to.global.u64   %rd122, %rd133;\n"
    "  shl.b64   %rd123, %rd121, 2;\n"
    "  add.s64   %rd124, %rd122, %rd123;\n"
    "  st.global.u32   [%rd124], %r904;\n"
    "\n"
    "$L__BB4_59:\n"
    "  add.s32   %r756, %r280, 1;\n"
    "  shr.u32   %r757, %r756, 3;\n"
    "  and.b32    %r283, %r756, 7;\n"
    "  setp.ge.s32   %p110, %r283, %r285;\n"
    "  add.s32   %r284, %r757, %r755;\n"
    "  setp.ge.s32   %p111, %r284, %r286;\n"
    "  or.pred    %p112, %p110, %p111;\n"
    "  @%p112 bra   $L__BB4_61;\n"
    "\n"
    "  ld.param.u64   %rd132, [alien_sk_f32_param_2];\n"
    "  cvt.u64.u32   %rd125, %r283;\n"
    "  mul.lo.s64   %rd126, %rd125, %rd25;\n"
    "  cvt.s64.s32   %rd127, %r284;\n"
    "  add.s64   %rd128, %rd126, %rd127;\n"
    "  cvta.to.global.u64   %rd129, %rd132;\n"
    "  shl.b64   %rd130, %rd128, 2;\n"
    "  add.s64   %rd131, %rd129, %rd130;\n"
    "  st.global.u32   [%rd131], %r905;\n"
    "  bra.uni   $L__BB4_61;\n"
    "\n"
    "}\n"
    "\n";

/* -------------------------------------------------------------------------
 * Session state: module, scratch buffers and the FP32 prefill plan cache.
 * ------------------------------------------------------------------------- */

enum { SK_FN_AM1 = 0, SK_FN_AM2, SK_FN_BF16_W4, SK_FN_BF16_W8, SK_FN_F32, SK_FN_COUNT };

/* One scratch buffer: [0, SK_CNT_BYTES) split-K arrival counters (zero between kernels, every
 * kernel resets the counters it used), then the argmax / split-K partials. */
#define SK_SCRATCH_BYTES ((size_t)2 << 20)
#define SK_CNT_BYTES ((size_t)64 << 10)
#define SK_DATA_BYTES (SK_SCRATCH_BYTES - SK_CNT_BYTES)
#define SK_MAX_TILES ((int)(SK_CNT_BYTES / 4))
#define SK_STREAM_SLOTS 16
#define SK_GRAPH_SLOTS 128
#define SK_SPARES 4
#define SK_SPARE_CAP SK_GRAPH_SLOTS
#define SK_TUNE_HOT_CALLS 3
#define SK_TUNE_TRIES 3
#define SK_TUNE_BUDGET_NS UINT64_C(2000000000)
#define SK_TUNE_DRAIN_NS UINT64_C(200000000)
#define SK_FLUSH_BYTES ((size_t)64 << 20)
#define SK_PLAN_SLOTS 128
#define SK_LT_CANDIDATES 16
#define SK_TUNE_REPS 3

/* Prefill plan kinds: DEFER keeps the existing cuBLAS / cuBLASLt route (untuned shapes), CLASSIC pins
 * classic cuBLAS, LT_* a timed cuBLASLt algorithm, KMAJOR classic NN and KM_* a timed cuBLASLt algorithm
 * on a K-major copy of the weight (opt-in static-weight mode only). A tuned shape always replays the
 * same algorithm. */
enum {
    SK_PLAN_DEFER = 0, SK_PLAN_LT_COL = 1, SK_PLAN_LT_ROW = 2, SK_PLAN_KMAJOR = 3, SK_PLAN_CLASSIC = 4,
    SK_PLAN_KM_COL = 5, SK_PLAN_KM_ROW = 6
};
#define SK_KMAJOR_SLOTS 512
#define SK_KMAJOR_RESERVE ((size_t)4 << 30)

typedef struct {
    CUstream stream;
    CUdeviceptr buf;
} RtSkStreamBuf;

/* A graph-private buffer stays with (gid, cap_seq, stream) until that graph is freed. A pinned
 * buffer was allocated during the capture and belongs to the graph's pinned pool (CGRAPH_FREE
 * returns it to the session pool), so this table only forgets it. */
typedef struct {
    int gid;
    uint64_t cap_seq;
    CUstream stream;
    CUdeviceptr buf;
    bool pinned;
} RtSkGraphBuf;

/* calls counts eager calls until the shape is hot; tries counts tunings cut short by queued work. */
typedef struct {
    int m, n, k, kind, calls, tries;
    bool tuned;
    RtDtype dt;
    RtLtAlgo algo;
    size_t ws;
} RtSkPlan;

/* K-major (transposed) copy of one FP32 weight [N, K], bound to its slot generation. */
typedef struct {
    int slot;
    uint64_t gen;
    CUdeviceptr w, wt;
    int n, k;
} RtSkKmajor;

typedef struct {
    CUmodule mod;
    CUfunction fn[SK_FN_COUNT];
    bool static_weights;
    RtSkKmajor km[SK_KMAJOR_SLOTS];
    int n_km;
    int load_error;
    RtSkStreamBuf eager[SK_STREAM_SLOTS];
    int n_eager;
    RtSkGraphBuf graph[SK_GRAPH_SLOTS];
    int n_graph;
    CUdeviceptr spare[SK_SPARE_CAP];
    int n_spare;
    RtSkPlan plans[SK_PLAN_SLOTS];
    int n_plans;
    CUevent ev0, ev1;
    CUdeviceptr flush; /* SK_FLUSH_BYTES written before each timed launch: every candidate starts with a cold L2 */
    cublasStatus_t (*layout_set)(RtLtLayout, int, const void *, size_t);
    bool layout_set_probed;
} RtSkinnyCtx;

static void rt_sk_free_buf(RtState *st, CUdeviceptr p) {
    if (p && st->cu.loaded && st->cu.cuMemFree_v2) (void)st->cu.cuMemFree_v2(p);
}

/* Runs after every CUDA graph is destroyed and every stream drained (chained from the late
 * teardown hook), so no replay can still reference a scratch buffer. */
static void rt_sk_teardown(void *opaque) {
    RtState *st = opaque;
    RtSkinnyCtx *cx = st->cu.skinny;
    st->cu.sampling_teardown = st->cu.skinny_prior_teardown;
    st->cu.skinny_prior_teardown = NULL;
    if (cx) {
        for (int i = 0; i < cx->n_eager; ++i) rt_sk_free_buf(st, cx->eager[i].buf);
        for (int i = 0; i < cx->n_graph; ++i)
            if (!cx->graph[i].pinned) rt_sk_free_buf(st, cx->graph[i].buf);
        for (int i = 0; i < cx->n_spare; ++i) rt_sk_free_buf(st, cx->spare[i]);
        for (int i = 0; i < cx->n_km; ++i) rt_sk_free_buf(st, cx->km[i].wt);
        rt_sk_free_buf(st, cx->flush);
        if (st->cu.loaded) {
            if (cx->ev0 && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(cx->ev0);
            if (cx->ev1 && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(cx->ev1);
            if (cx->mod) (void)st->cu.cuModuleUnload(cx->mod);
        }
        free(cx);
        st->cu.skinny = NULL;
    }
    if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

/* Registers rt_sk_teardown in the late teardown chain (called once from rt_cleanup_all). */
static void rt_sk_chain_teardown(RtState *st) {
    if (!st->cu.skinny || st->cu.sampling_teardown == rt_sk_teardown) return;
    if (!st->cu.loaded) { /* no driver calls left: only the host context remains */
        free(st->cu.skinny);
        st->cu.skinny = NULL;
        return;
    }
    st->cu.skinny_prior_teardown = st->cu.sampling_teardown;
    st->cu.sampling_teardown = rt_sk_teardown;
}

static void rt_sk_km_sweep(RtState *st, RtSkinnyCtx *cx);

/* Returns the loaded context, or NULL (callers then keep their existing kernels). The module is
 * loaded on the first eager call; a capture never loads it. Every eager entry also releases stale
 * K-major weight copies (static-weight mode), so freed weights do not pin device memory. */
static RtSkinnyCtx *rt_sk_ctx(RtState *st) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock || st->poisoned) return NULL;
    RtSkinnyCtx *cx = st->cu.skinny;
    if (cx && cx->mod) {
        if (cx->n_km && !st->cu.is_capturing) rt_sk_km_sweep(st, cx);
        return cx;
    }
    if ((cx && cx->load_error) || st->cu.is_capturing) return NULL;
    if (!cx) {
        cx = calloc(1, sizeof(*cx));
        if (!cx) return NULL;
        st->cu.skinny = cx;
    }
    static const char *const names[SK_FN_COUNT] = {"alien_sk_argmax_p1", "alien_sk_argmax_p2", "alien_sk_bf16_w4",
                                                   "alien_sk_bf16_w8", "alien_sk_f32"};
    const char *sw = getenv("ALIEN_ML_STATIC_WEIGHTS");
    cx->static_weights = sw && strcmp(sw, "1") == 0;
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_SKINNY_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        cx->load_error = r ? (int)r : -1;
        return NULL;
    }
    for (int i = 0; i < SK_FN_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&cx->fn[i], mod, names[i]) != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(mod);
            cx->load_error = -1;
            return NULL;
        }
    }
    cx->mod = mod;
    return cx;
}

/* Allocates one scratch buffer with zeroed counters (stream-ordered before any later use: eager
 * users share the stream, graph users start after CGRAPH_BEGIN drains every stream). */
static CUdeviceptr rt_sk_alloc_scratch(RtState *st) {
    CUdeviceptr p = 0;
    if (st->cu.is_capturing || st->cu.cuMemAlloc_v2(&p, SK_SCRATCH_BYTES) != CUDA_SUCCESS || !p) return 0;
    if (st->cu.cuMemsetD8Async(p, 0, SK_CNT_BYTES, st->cu.stream) != CUDA_SUCCESS) {
        (void)st->cu.cuMemFree_v2(p);
        return 0;
    }
    st->cuda_allocs++;
    return p;
}

/* True while stream s can still have queued work (the current stream or a live S11 stream;
 * STREAM_FREE drains a stream before destroying it). */
static bool rt_sk_stream_live(RtState *st, CUstream s) {
    if (s == st->cu.stream) return true;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss) return false;
    if (s == ss->default_stream || s == ss->comm_stream) return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    return false;
}

/* Buffers of freed graphs (CGRAPH_FREE drains every stream first) and of destroyed streams return to
 * the spare list; their counters are already zero because every kernel resets what it used. Never
 * frees: a cuMemFree would invalidate an open capture (the eager path trims the list instead). */
static void rt_sk_reclaim(RtState *st, RtSkinnyCtx *cx) {
    for (int i = 0; i < cx->n_graph;) {
        RtSkGraphBuf *g = &cx->graph[i];
        const RtCudaGraph *cg = &st->cgraphs[g->gid];
        if (cg->in_use && cg->cap_seq == g->cap_seq) {
            ++i;
            continue;
        }
        if (!g->pinned) cx->spare[cx->n_spare++] = g->buf; /* n_spare + n_graph <= SK_SPARE_CAP */
        cx->graph[i] = cx->graph[--cx->n_graph];
    }
    for (int i = 0; i < cx->n_eager;) {
        if (rt_sk_stream_live(st, cx->eager[i].stream) || cx->n_spare + cx->n_graph >= SK_SPARE_CAP) {
            ++i;
            continue;
        }
        cx->spare[cx->n_spare++] = cx->eager[i].buf;
        cx->eager[i] = cx->eager[--cx->n_eager];
    }
}

/* Capture with no spare left: a graph-private buffer from the capture-safe allocator, pinned to
 * the graph (freed with it) and zeroed by a captured memset node, so the split never depends on
 * how many spares happened to be banked. */
static CUdeviceptr rt_sk_capture_alloc(RtState *st, int gid) {
    CUdeviceptr p = 0;
    if (!st->cu.cuThreadExchangeStreamCaptureMode || !rt_cgraph_pin(st, gid, 0, SK_SCRATCH_BYTES)) return 0;
    RtCudaGraph *cg = &st->cgraphs[gid];
    if (rt_cuda_mem_alloc_cap_safe(st, &p, SK_SCRATCH_BYTES) != CUDA_SUCCESS || !p) {
        cg->n_pinned_pool--;
        return 0;
    }
    cg->pinned_pool[cg->n_pinned_pool - 1] = (CudaPoolEntry){.dev_ptr = p, .alloc_bytes = SK_SCRATCH_BYTES};
    st->cuda_allocs++;
    if (st->cu.cuMemsetD8Async(p, 0, SK_CNT_BYTES, st->cu.stream) != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return 0;
    }
    return p;
}

/* Scratch of the current stream (eager) or of the capturing graph; 0 means "run without scratch".
 * Buffers are never shared by two streams or two graphs, so concurrent replays cannot race. */
static CUdeviceptr rt_sk_scratch(RtState *st, RtSkinnyCtx *cx) {
    CUstream s = st->cu.stream;
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use || st->plan_own_capture) return 0;
        uint64_t seq = st->cgraphs[gid].cap_seq;
        for (int i = 0; i < cx->n_graph; ++i) {
            RtSkGraphBuf *g = &cx->graph[i];
            if (g->gid == gid && g->cap_seq == seq && g->stream == s) return g->buf;
        }
        rt_sk_reclaim(st, cx);
        if (cx->n_graph >= SK_GRAPH_SLOTS) return 0;
        bool pinned = !cx->n_spare;
        CUdeviceptr p = pinned ? rt_sk_capture_alloc(st, gid) : cx->spare[--cx->n_spare];
        if (!p) return 0;
        cx->graph[cx->n_graph++] = (RtSkGraphBuf){.gid = gid, .cap_seq = seq, .stream = s, .buf = p, .pinned = pinned};
        return p;
    }
    rt_sk_reclaim(st, cx);
    while (cx->n_spare > SK_SPARES) rt_sk_free_buf(st, cx->spare[--cx->n_spare]);
    while (cx->n_spare < SK_SPARES && cx->n_spare + cx->n_graph < SK_SPARE_CAP) {
        CUdeviceptr p = rt_sk_alloc_scratch(st);
        if (!p) break;
        cx->spare[cx->n_spare++] = p;
    }
    for (int i = 0; i < cx->n_eager; ++i) {
        if (cx->eager[i].stream == s) return cx->eager[i].buf;
    }
    if (cx->n_eager >= SK_STREAM_SLOTS) return 0;
    CUdeviceptr p = rt_sk_alloc_scratch(st);
    if (!p) return 0;
    cx->eager[cx->n_eager++] = (RtSkStreamBuf){.stream = s, .buf = p};
    return p;
}

static int rt_sk_launch(RtState *st, RtSkinnyCtx *cx, int fn, unsigned gx, unsigned gy, unsigned bx, void **params,
                        const char *name, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(cx->fn[fn], gx, gy, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", name, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* -------------------------------------------------------------------------
 * Two-pass argmax. Returns 1 (done), -1 (launch error) or 0 (caller runs the one-block kernel:
 * single-chunk rows, no module, no scratch, or N beyond one grid dimension).
 * ------------------------------------------------------------------------- */
static int rt_sk_argmax(RtState *st, CUdeviceptr logits, bool bf16, CUdeviceptr ids, bool ids64, int N, int V,
                        int ids_ld, CUdeviceptr pos, int wr_off, int T, char *errcode, char *errbuf, size_t errsz) {
    if (N < 1 || N > 65535 || V < 2) return 0;
    int L0 = N >= 16 ? 8192 : 2048;
    int C = (V + L0 - 1) / L0;
    if (C > 64) C = 64;
    int64_t cap = (int64_t)(SK_DATA_BYTES / 8u) / N;
    if (C > cap) C = (int)cap;
    if (C < 2) return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    CUdeviceptr ws = cx ? rt_sk_scratch(st, cx) : 0;
    if (!ws) return 0;
    int L = ((V + C - 1) / C + 7) / 8 * 8;
    C = (V + L - 1) / L;
    int dt = (bf16 ? 1 : 0) | ((V % 8 == 0 && logits % 16u == 0) ? 2 : 0), is64 = ids64 ? 1 : 0;
    CUdeviceptr pv = ws + SK_CNT_BYTES, pi = pv + (CUdeviceptr)((size_t)N * (size_t)C * 4u);
    void *p1[7] = {&logits, &pv, &pi, &V, &L, &C, &dt};
    if (rt_sk_launch(st, cx, SK_FN_AM1, (unsigned)C, (unsigned)N, 256u, p1, "XFORM_ARGMAX(pass1)", errcode, errbuf,
                     errsz) < 0)
        return -1;
    void *p2[10] = {&pv, &pi, &ids, &N, &C, &ids_ld, &pos, &wr_off, &T, &is64};
    return rt_sk_launch(st, cx, SK_FN_AM2, (unsigned)((N + 3) / 4), 1u, 128u, p2, "XFORM_ARGMAX(pass2)", errcode,
                        errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Skinny-M GEMM y[M,N] = x[M,K] @ w[N,K]^T for 2 <= M <= 8 (packed rows, alpha 1, beta 0).
 * dt_in/dt_out: bf16 -> bf16 | f32 (tensor cores), f32 -> f32 (strict IEEE FFMA).
 * Returns 1 (done), -1 (launch error) or 0 (caller keeps cuBLAS).
 * ------------------------------------------------------------------------- */
static int rt_sk_split(RtState *st, RtSkinnyCtx *cx, int want, int tiles, CUdeviceptr *ws, size_t per_split) {
    *ws = 0;
    if (want <= 1 || tiles > SK_MAX_TILES) return 1;
    int64_t cap = (int64_t)(SK_DATA_BYTES / per_split);
    if (want > cap) want = (int)cap;
    if (want <= 1) return 1;
    *ws = rt_sk_scratch(st, cx);
    return *ws ? want : 1;
}

static int rt_sk_gemm(RtState *st, RtDtype dt_in, RtDtype dt_out, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                      int M, int N, int K, char *errcode, char *errbuf, size_t errsz) {
    bool bf = dt_in == DT_BF16 && (dt_out == DT_BF16 || dt_out == DT_F32);
    bool f32 = dt_in == DT_F32 && dt_out == DT_F32;
    if (M < 2 || M > 8 || N < 1 || N > (1 << 30) || K < 1 || K > (1 << 30) || (!bf && !f32) || ((x | w) & 15u) ||
        K % (bf ? 8 : 4))
        return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return 0;
    CUdeviceptr ws = 0, cnt = 0;
    if (bf) {
        int tiles = (N + 15) / 16, nkb = (K / 8 + 3) / 4;
        bool wide = tiles >= 768;
        int want = wide ? 1 : (2560 + tiles * 8 - 1) / (tiles * 8);
        if (want > 8) want = 8;
        if (want > nkb / 8) want = nkb / 8;
        int S = rt_sk_split(st, cx, want, tiles, &ws, (size_t)tiles * 512u);
        cnt = ws;
        ws += ws ? SK_CNT_BYTES : 0;
        int of32 = dt_out == DT_F32;
        void *p[10] = {&x, &w, &y, &ws, &cnt, &M, &N, &K, &S, &of32};
        return rt_sk_launch(st, cx, wide ? SK_FN_BF16_W4 : SK_FN_BF16_W8, (unsigned)tiles, (unsigned)S,
                            wide ? 128u : 256u, p, "XFORM_GEMM(skinny bf16)", errcode, errbuf, errsz);
    }
    int tiles = (N + 7) / 8;
    int want = (K + 8191) / 8192;
    if (want > 4) want = 4;
    int S = rt_sk_split(st, cx, want, tiles, &ws, (size_t)tiles * 256u);
    cnt = ws;
    ws += ws ? SK_CNT_BYTES : 0;
    void *p[9] = {&x, &w, &y, &ws, &cnt, &M, &N, &K, &S};
    return rt_sk_launch(st, cx, SK_FN_F32, (unsigned)tiles, (unsigned)S, 128u, p, "XFORM_GEMM(skinny f32)", errcode,
                        errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Prefill plan cache (FP32 or BF16 operands, CUBLAS_COMPUTE_32F: FP32 never uses TF32). For each
 * packed y[M,N] = x[M,K] @ w[N,K]^T shape (M > 8) a hot eager call times classic cuBLAS and every
 * cuBLASLt heuristic candidate of two equivalent formulations (column-major TN and row-major NT
 * order) from a cold L2, then pins the fastest, so a shape replays one algorithm in every process.
 * Captures only replay a cached plan.
 * ------------------------------------------------------------------------- */
typedef struct {
    RtLtOp op;
    RtLtLayout a, b, c;
    const void *pa, *pb;
} RtSkLtDesc;

static void rt_sk_lt_desc_free(struct RtCublasLt *lt, RtSkLtDesc *d) {
    if (d->c) lt->layout_destroy(d->c);
    if (d->b) lt->layout_destroy(d->b);
    if (d->a) lt->layout_destroy(d->a);
    if (d->op) lt->op_destroy(d->op);
    memset(d, 0, sizeof(*d));
}

/* Four equivalent formulations of y[M,N] = x[M,K] @ w[N,K]^T (w is wt[K,N] for the KM_* kinds):
 *   LT_COL  D[N,M] = op_T(w as col [K,N]) * x(col [K,M])        (the classic column-major mapping)
 *   LT_ROW  D[M,N] = x(row [M,K]) * op_T(w row [N,K]), every layout row-major
 *   KM_COL  D[N,M] = wt(col [N,K]) * x(col [K,M])                (NN on the K-major copy)
 *   KM_ROW  D[M,N] = x(row [M,K]) * wt(row [K,N]), every layout row-major */
static bool rt_sk_lt_desc(RtState *st, RtSkinnyCtx *cx, const RtSkPlan *p, int kind, CUdeviceptr x,
                          CUdeviceptr w, RtSkLtDesc *d) {
    struct RtCublasLt *lt = st->cublaslt;
    uint64_t M = (uint64_t)p->m, N = (uint64_t)p->n, K = (uint64_t)p->k;
    const cudaDataType_t dt = p->dt == DT_BF16 ? CUDA_R_16BF : CUDA_R_32F;
    memset(d, 0, sizeof(*d));
    bool row = kind == SK_PLAN_LT_ROW || kind == SK_PLAN_KM_ROW, km = kind == SK_PLAN_KM_COL || kind == SK_PLAN_KM_ROW;
    if (row && !cx->layout_set) return false;
    int32_t ta = row || km ? CUBLAS_OP_N : CUBLAS_OP_T, tb = row && !km ? CUBLAS_OP_T : CUBLAS_OP_N, order = 1;
    uint64_t ar = row ? M : km ? N : K, ac = row ? K : km ? K : N, br = row ? (km ? K : N) : K,
             bc = row ? (km ? N : K) : M;
    int64_t lda = row ? (int64_t)K : km ? (int64_t)N : (int64_t)K, ldb = row && km ? (int64_t)N : (int64_t)K;
    cublasStatus_t s = lt->op_create(&d->op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(d->op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(d->op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&d->a, dt, ar, ac, lda);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&d->b, dt, br, bc, ldb);
    if (s == CUBLAS_STATUS_SUCCESS)
        s = row ? lt->layout_create(&d->c, dt, M, N, (int64_t)N) : lt->layout_create(&d->c, dt, N, M, (int64_t)N);
    /* 1 == CUBLASLT_MATRIX_LAYOUT_ORDER, value 1 == CUBLASLT_ORDER_ROW */
    if (s == CUBLAS_STATUS_SUCCESS && row) s = cx->layout_set(d->a, 1, &order, sizeof(order));
    if (s == CUBLAS_STATUS_SUCCESS && row) s = cx->layout_set(d->b, 1, &order, sizeof(order));
    if (s == CUBLAS_STATUS_SUCCESS && row) s = cx->layout_set(d->c, 1, &order, sizeof(order));
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_sk_lt_desc_free(lt, d);
        return false;
    }
    d->pa = (const void *)(uintptr_t)(row ? x : w);
    d->pb = (const void *)(uintptr_t)(row ? w : x);
    return true;
}

/* One cuBLASLt launch: 1 launched, 0 nothing launched (a workspace algorithm found no graph lease or
 * stream workspace), -1 the library refused or failed (*status). Eager calls use the stream
 * workspace, captures the graph's private lease. */
static int rt_sk_lt_run(RtState *st, const RtSkLtDesc *d, CUdeviceptr y, const RtLtAlgo *algo, size_t bytes,
                        cublasStatus_t *status) {
    struct RtCublasLt *lt = st->cublaslt;
    CUdeviceptr ws = 0;
    if (bytes) {
        if (st->cu.is_capturing) {
            ws = rt_lt_claim_graph_workspace(st);
        } else {
            char details[256];
            RtLtStreamBufs *bufs = rt_lt_stream_bufs(st, details, sizeof(details));
            ws = bufs ? bufs->workspace : 0;
            rt_lt_warm_graph_workspace(st);
        }
        if (!ws) return 0;
    }
    const float alpha = 1.0f, beta = 0.0f;
    void *out = (void *)(uintptr_t)y;
    *status = lt->matmul(lt->handle, d->op, &alpha, d->pa, d->a, d->pb, d->b, &beta, out, d->c, out, d->c, algo,
                         (void *)(uintptr_t)ws, bytes, st->cu.stream);
    return *status == CUBLAS_STATUS_SUCCESS ? 1 : -1;
}

/* Classic cuBLAS launch with the XFORM math policy (default math: FP32 compute, never TF32). wt != 0
 * selects the NN GEMM on the K-major weight copy wt[K, N] (eager timing only). */
static cublasStatus_t rt_sk_classic(RtState *st, const RtSkPlan *p, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                                    CUdeviceptr wt) {
    const float one = 1.0f, zero = 0.0f;
    CublasApi *cb = &st->cublas;
    int M = p->m, N = p->n, K = p->k;
    cublasStatus_t s;
    bool mm = cb->cublasSetMathMode && cb->cublasSetMathMode(cb->handle, CUBLAS_DEFAULT_MATH) == CUBLAS_STATUS_SUCCESS;
    if (wt)
        s = cb->cublasSgemm_v2(cb->handle, CUBLAS_OP_N, CUBLAS_OP_N, N, M, K, &one, (const float *)(uintptr_t)wt, N,
                               (const float *)(uintptr_t)x, K, &zero, (float *)(uintptr_t)y, N);
    else if (p->dt == DT_F32)
        s = cb->cublasSgemm_v2(cb->handle, CUBLAS_OP_T, CUBLAS_OP_N, N, M, K, &one, (const float *)(uintptr_t)w, K,
                               (const float *)(uintptr_t)x, K, &zero, (float *)(uintptr_t)y, N);
    else
        s = cb->cublasGemmEx(cb->handle, CUBLAS_OP_T, CUBLAS_OP_N, N, M, K, &one, (const void *)(uintptr_t)w,
                             CUDA_R_16BF, K, (const void *)(uintptr_t)x, CUDA_R_16BF, K, &zero, (void *)(uintptr_t)y,
                             CUDA_R_16BF, N, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (mm && cb->cublasSetMathMode(cb->handle, CUBLAS_PEDANTIC_MATH) != CUBLAS_STATUS_SUCCESS) {
        st->poisoned = true; /* the session-wide handle state is no longer trustworthy */
        return (cublasStatus_t)14; /* CUBLAS_STATUS_INTERNAL_ERROR */
    }
    return s;
}

/* One launch of a candidate (d == NULL: classic cuBLAS, wt != 0: classic NN on the K-major copy). */
static cublasStatus_t rt_sk_launch_cand(RtState *st, const RtSkLtDesc *d, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                                        const RtLtAlgo *algo, size_t bytes, const RtSkPlan *p, CUdeviceptr wt) {
    if (!d) return rt_sk_classic(st, p, x, w, y, wt);
    cublasStatus_t s = CUBLAS_STATUS_SUCCESS;
    int r = rt_sk_lt_run(st, d, y, algo, bytes, &s);
    return r == 0 ? (cublasStatus_t)15 : s; /* no workspace: treated like an unsupported candidate */
}

/* Mean GPU time of SK_TUNE_REPS launches after one warmup. Each timed launch starts from a cold L2
 * (SK_FLUSH_BYTES are written first, untimed), as in a real model where every layer streams new
 * weights; repeating one weight would favour candidates that hit L2. INFINITY when the candidate is
 * refused, the deadline passes (events are polled, never waited on blindly) or a launch fails; a
 * failure that is not a refusal poisons the session (it may be an asynchronous fault). */
static float rt_sk_time(RtState *st, RtSkinnyCtx *cx, const RtSkLtDesc *d, CUdeviceptr x, CUdeviceptr w,
                        CUdeviceptr y, const RtLtAlgo *algo, size_t bytes, const RtSkPlan *p, uint64_t deadline,
                        CUdeviceptr wt) {
    float total = 0.0f;
    for (int i = 0; i <= SK_TUNE_REPS; ++i) {
        if (!rt_lt_budget_left(deadline)) return INFINITY;
        if (cx->flush && st->cu.cuMemsetD8Async(cx->flush, (unsigned char)i, SK_FLUSH_BYTES, st->cu.stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return INFINITY;
        }
        if (i > 0 && st->cu.cuEventRecord(cx->ev0, st->cu.stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return INFINITY;
        }
        cublasStatus_t s = rt_sk_launch_cand(st, d, x, w, y, algo, bytes, p, wt);
        if (s != CUBLAS_STATUS_SUCCESS) {
            if (s != (cublasStatus_t)15) st->poisoned = true; /* 15 == CUBLAS_STATUS_NOT_SUPPORTED */
            return INFINITY;
        }
        if (i == 0) continue;
        float ms = 0.0f;
        if (st->cu.cuEventRecord(cx->ev1, st->cu.stream) != CUDA_SUCCESS) {
            st->poisoned = true;
            return INFINITY;
        }
        if (!rt_lt_wait_event(st, cx->ev1, deadline)) return INFINITY;
        if (st->cu.cuEventElapsedTime(&ms, cx->ev0, cx->ev1) != CUDA_SUCCESS) {
            st->poisoned = true;
            return INFINITY;
        }
        total += ms;
    }
    return total > 0.0f ? total / SK_TUNE_REPS : INFINITY;
}

/* -------------------------------------------------------------------------
 * Opt-in static-weight mode (ALIEN_ML_STATIC_WEIGHTS=1): the caller declares that every FP32 [N, K]
 * B operand of a packed XFORM_GEMM (the weights of an inference deployment) is never written in place
 * after its first use, so a K-major copy may be kept and the GEMM run as NN (prefill and any M > 8
 * call). Each copy costs N*K*4 bytes of device memory outside the slot accounting. Copies are bound
 * to (slot, generation, base pointer): a freed or reallocated slot never reuses one, and stale copies
 * are released on the next eager call once no graph is live.
 * ------------------------------------------------------------------------- */
static bool rt_sk_km_valid(RtState *st, const RtSkKmajor *e) {
    const RtSlot *sl = &st->slots[e->slot];
    return sl->in_use && sl->gen == e->gen && sl->dev_ptr == e->w;
}

/* Releases copies whose weight slot was freed or reallocated (eager, no live graph only). */
static void rt_sk_km_sweep(RtState *st, RtSkinnyCtx *cx) {
    if (st->cu.is_capturing || rt_lt_graphs_live(st)) return;
    for (int i = 0; i < cx->n_km;) {
        if (rt_sk_km_valid(st, &cx->km[i])) {
            ++i;
            continue;
        }
        rt_sk_free_buf(st, cx->km[i].wt);
        cx->km[i] = cx->km[--cx->n_km];
    }
}

static RtSkKmajor *rt_sk_km_find(RtState *st, RtSkinnyCtx *cx, int slot, CUdeviceptr w, int N, int K) {
    for (int i = 0; i < cx->n_km; ++i) {
        RtSkKmajor *e = &cx->km[i];
        if (e->slot == slot && e->w == w && e->n == N && e->k == K && rt_sk_km_valid(st, e)) return e;
    }
    return NULL;
}

/* Builds the K-major copy wt[K, N] of w[N, K] (eager only) with a cuBLASLt transpose, keeping
 * SK_KMAJOR_RESERVE bytes of device memory free. Returns NULL when it cannot. */
static RtSkKmajor *rt_sk_km_build(RtState *st, RtSkinnyCtx *cx, int slot, CUdeviceptr w, int N, int K) {
    struct RtCublasLt *lt = st->cublaslt;
    size_t bytes = (size_t)N * (size_t)K * 4u, fr = 0, total = 0;
    if (st->cu.is_capturing || cx->n_km >= SK_KMAJOR_SLOTS || !st->cu.cuMemGetInfo_v2 ||
        st->cu.cuMemGetInfo_v2(&fr, &total) != CUDA_SUCCESS || fr < bytes + SK_KMAJOR_RESERVE)
        return NULL;
    CUdeviceptr wt = 0;
    if (st->cu.cuMemAlloc_v2(&wt, bytes) != CUDA_SUCCESS || !wt) return NULL;
    st->cuda_allocs++;
    RtLtTransform desc = NULL;
    RtLtLayout a = NULL, c = NULL;
    const int32_t trans = CUBLAS_OP_T;
    const float one = 1.0f, zero = 0.0f;
    cublasStatus_t s = lt->transform_create(&desc, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->transform_set(desc, RT_LT_TRANSFORM_TRANSA, &trans, sizeof(trans));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&a, CUDA_R_32F, (uint64_t)K, (uint64_t)N, K);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->layout_create(&c, CUDA_R_32F, (uint64_t)N, (uint64_t)K, N);
    if (s == CUBLAS_STATUS_SUCCESS)
        s = lt->transform(lt->handle, desc, &one, (const void *)(uintptr_t)w, a, &zero, NULL, NULL,
                          (void *)(uintptr_t)wt, c, st->cu.stream);
    if (c) lt->layout_destroy(c);
    if (a) lt->layout_destroy(a);
    if (desc) lt->transform_destroy(desc);
    if (s != CUBLAS_STATUS_SUCCESS) {
        if (s != (cublasStatus_t)15) st->poisoned = true; /* a refused transform launched nothing */
        rt_sk_free_buf(st, wt);
        return NULL;
    }
    /* One-time cost: the copy is complete before any stream (or a later capture) can read it. */
    if (rt_cuda_sync(st) != CUDA_SUCCESS) {
        st->poisoned = true;
        rt_sk_free_buf(st, wt);
        return NULL;
    }
    RtSkKmajor *e = &cx->km[cx->n_km++];
    *e = (RtSkKmajor){.slot = slot, .gen = st->slots[slot].gen, .w = w, .wt = wt, .n = N, .k = K};
    return e;
}

/* Times every heuristic candidate of one formulation, keeping the best in *plan / *best. */
static void rt_sk_tune_kind(RtState *st, RtSkinnyCtx *cx, int kind, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                            RtSkPlan *plan, float *best, uint64_t deadline) {
    struct RtCublasLt *lt = st->cublaslt;
    RtSkLtDesc d;
    if (!rt_sk_lt_desc(st, cx, plan, kind, x, w, &d)) return;
    RtLtHeuristic cand[SK_LT_CANDIDATES];
    int count = 0;
    if (lt->heuristic(lt->handle, d.op, d.a, d.b, d.c, d.c, lt->pref, SK_LT_CANDIDATES, cand, &count) !=
        CUBLAS_STATUS_SUCCESS)
        count = 0;
    for (int i = 0; i < count && !st->poisoned && rt_lt_budget_left(deadline); ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        float ms = rt_sk_time(st, cx, &d, x, w, y, &cand[i].algo, cand[i].workspace_size, plan, deadline, 0);
#ifdef SK_DEBUG
        fprintf(stderr, "[sk]   kind=%d cand %d/%d ws=%zu %.1f us\n", kind, i, count, cand[i].workspace_size, ms * 1e3f);
#endif
        if (ms < *best) {
            *best = ms;
            plan->kind = kind;
            plan->algo = cand[i].algo;
            plan->ws = cand[i].workspace_size;
        }
    }
    rt_sk_lt_desc_free(lt, &d);
}

/* Builds the plan for one hot shape (eager only), within SK_TUNE_BUDGET_NS of GPU wall time. Work
 * queued earlier must drain within SK_TUNE_DRAIN_NS, else the tuning is retried on a later call
 * (at most SK_TUNE_TRIES times). A candidate must beat classic cuBLAS by 2%, and again on a
 * confirming re-time against a fresh classic time, to replace it, so timing noise never flips it. */
/* One eager launch through the shared cuBLASLt route seeds its descriptor (and its no-workspace
 * algorithm), so a later capture that finds no graph workspace lease for the plan can still fall back. */
static void rt_sk_seed_shared(RtState *st, const RtSkPlan *p, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y) {
    int64_t nx = (int64_t)p->m * p->k, nw = (int64_t)p->n * p->k, ny = (int64_t)p->m * p->n;
    size_t es = rt_dtype_size(p->dt);
    RtSlot xs = {.dtype = p->dt, .numel = nx, .nbytes = (size_t)nx * es, .is_cuda = true, .dev_ptr = x};
    RtSlot ws = {.dtype = p->dt, .numel = nw, .nbytes = (size_t)nw * es, .is_cuda = true, .dev_ptr = w};
    RtSlot ys = {.dtype = p->dt, .numel = ny, .nbytes = (size_t)ny * es, .is_cuda = true, .dev_ptr = y};
    char details[256];
    if (rt_cublaslt_gemm(st, &xs, &ws, &ys, p->m, p->n, p->k, false, true, p->k, p->k, p->n, details,
                         sizeof(details)) < 0)
        st->poisoned = true; /* a failed launch may be an asynchronous fault */
}

static void rt_sk_tune(RtState *st, RtSkinnyCtx *cx, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y, RtSkPlan *plan,
                       int wslot) {
    struct RtCublasLt *lt = st->cublaslt;
    plan->tuned = true;
#ifdef SK_DEBUG
    fprintf(stderr, "[sk] tune start batch=%d elapsed=%p query=%p\n", (int)st->cu.has_batch_events,
            (void *)st->cu.cuEventElapsedTime, (void *)lt->event_query);
#endif
    if (!st->cu.has_batch_events || !st->cu.cuEventElapsedTime || !lt->event_query ||
        (!cx->ev0 && st->cu.cuEventCreate(&cx->ev0, 0) != CUDA_SUCCESS) ||
        (!cx->ev1 && st->cu.cuEventCreate(&cx->ev1, 0) != CUDA_SUCCESS))
        return;
    if (!cx->layout_set_probed) {
        cx->layout_set_probed = true;
        cx->layout_set = dlsym(lt->lib, "cublasLtMatrixLayoutSetAttribute");
    }
    if (!cx->flush) {
        if (st->cu.cuMemAlloc_v2(&cx->flush, SK_FLUSH_BYTES) == CUDA_SUCCESS) st->cuda_allocs++;
        else cx->flush = 0;
    }
    uint64_t now = rt_lt_monotonic_ns();
    if (!now || st->cu.cuEventRecord(cx->ev0, st->cu.stream) != CUDA_SUCCESS) return;
    if (!rt_lt_wait_event(st, cx->ev0, now + SK_TUNE_DRAIN_NS)) {
        plan->tuned = st->poisoned || ++plan->tries >= SK_TUNE_TRIES;
        return;
    }
    uint64_t deadline = rt_lt_monotonic_ns() + SK_TUNE_BUDGET_NS;
    rt_sk_seed_shared(st, plan, x, w, y);
    if (st->poisoned) return;
    /* Bring the clocks up before the first timed launch, so classic is not timed on a cold GPU. */
    float classic = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, 0);
    if (isfinite(classic)) classic = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, 0);
#ifdef SK_DEBUG
    fprintf(stderr, "[sk] classic %.1f us (batch_events=%d)\n", classic * 1e3f, (int)st->cu.has_batch_events);
#endif
    if (!isfinite(classic) || st->poisoned) return;
    float best = classic * 0.98f;
    plan->kind = SK_PLAN_CLASSIC;
    rt_sk_tune_kind(st, cx, SK_PLAN_LT_COL, x, w, y, plan, &best, deadline);
    rt_sk_tune_kind(st, cx, SK_PLAN_LT_ROW, x, w, y, plan, &best, deadline);
    RtSkKmajor *km = NULL;
    bool built = false;
    if (wslot > 0 && cx->static_weights && plan->dt == DT_F32 && !st->poisoned) {
        km = rt_sk_km_find(st, cx, wslot, w, plan->n, plan->k);
        if (!km) built = (km = rt_sk_km_build(st, cx, wslot, w, plan->n, plan->k)) != NULL;
        float ms = km ? rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, km->wt) : INFINITY;
        if (ms < best) {
            best = ms;
            plan->kind = SK_PLAN_KMAJOR;
            plan->ws = 0;
        }
        if (km) rt_sk_tune_kind(st, cx, SK_PLAN_KM_COL, x, km->wt, y, plan, &best, deadline);
        if (km) rt_sk_tune_kind(st, cx, SK_PLAN_KM_ROW, x, km->wt, y, plan, &best, deadline);
    }
    if (plan->kind == SK_PLAN_CLASSIC || st->poisoned) {
        if (built && !st->poisoned) { /* the probe copy was never captured: drop it */
            rt_sk_free_buf(st, km->wt);
            *km = cx->km[--cx->n_km];
        }
        return;
    }
    RtSkLtDesc d;
    float again = INFINITY;
    uint64_t confirm = rt_lt_monotonic_ns() + SK_TUNE_BUDGET_NS / 4;
    bool on_km = plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW;
    if (plan->kind == SK_PLAN_KMAJOR) {
        again = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, confirm, km->wt);
    } else if (rt_sk_lt_desc(st, cx, plan, plan->kind, x, on_km ? km->wt : w, &d)) {
        again = rt_sk_time(st, cx, &d, x, w, y, &plan->algo, plan->ws, plan, confirm, 0);
        rt_sk_lt_desc_free(lt, &d);
    }
    float base = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, confirm, 0);
    if (!(again < 0.98f * fminf(classic, base))) plan->kind = SK_PLAN_CLASSIC;
    on_km = plan->kind == SK_PLAN_KMAJOR || plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW;
    if (built && !on_km) { /* the probe copy was never captured: drop it */
        rt_sk_free_buf(st, km->wt);
        *km = cx->km[--cx->n_km];
    }
}

/* Classic cuBLAS for a CLASSIC plan, with the shared route's capture discipline: a captured launch
 * uses the graph's private workspace lease (restored afterwards), an eager one banks leases first.
 * Returns 1, -1, or 0 when nothing was launched (no lease: the caller's route runs instead). */
static int rt_sk_classic_run(RtState *st, const RtSkPlan *p, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                             CUdeviceptr wt, char *errcode, char *errbuf, size_t errsz) {
    CublasApi *cb = &st->cublas;
    CUdeviceptr original = 0, graph_ws = 0;
    if (st->cu.is_capturing) {
        graph_ws = cb->cublasSetWorkspace_v2 ? rt_cublaslt_classic_graph_workspace(st) : 0;
        if (!graph_ws) return 0;
        original = rt_cublas_stream_workspace(cb, st->cu.stream);
        if (cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)graph_ws, RT_CUBLAS_WORKSPACE_BYTES) !=
            CUBLAS_STATUS_SUCCESS)
            return 0;
    } else {
        rt_lt_warm_graph_workspace(st);
    }
    cublasStatus_t s = rt_sk_classic(st, p, x, w, y, wt);
    if (graph_ws && cb->cublasSetWorkspace_v2(cb->handle, (void *)(uintptr_t)original, RT_CUBLAS_WORKSPACE_BYTES) !=
                        CUBLAS_STATUS_SUCCESS) {
        st->poisoned = true;
        s = (cublasStatus_t)14; /* CUBLAS_STATUS_INTERNAL_ERROR */
    }
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "XFORM_GEMM classic plan failed: status=%d", (int)s);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

static RtSkPlan *rt_sk_plan_find(RtSkinnyCtx *cx, RtDtype dt, int M, int N, int K) {
    for (int i = 0; i < cx->n_plans; ++i) {
        RtSkPlan *p = &cx->plans[i];
        if (p->m == M && p->n == N && p->k == K && p->dt == dt) return p;
    }
    return NULL;
}

/* Returns 1 (ran the cached plan), -1 (error) or 0 (caller keeps its route). Shapes are tuned on
 * their SK_TUNE_HOT_CALLS-th eager call (the first in static-weight mode, so every layer's weight
 * gets its K-major copy during the eager warmup), so one-off shapes never pay for a search.
 * Requires 256-byte aligned operands (the alignment cuBLASLt heuristics assume by default) and
 * honours ALIEN_ML_NO_CUBLASLT_GEMM like the plain cuBLASLt route. wslot: slot index of the weight
 * when w is its base pointer, else 0. */
static int rt_sk_prefill(RtState *st, RtDtype dt, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y, int M, int N, int K,
                         int wslot, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (M <= 8 || (dt != DT_F32 && dt != DT_BF16) || !lt || !lt->handle || !lt->plain_enabled || !st->cublas.loaded ||
        (dt == DT_BF16 && !st->cublas.cublasGemmEx) || ((x | w | y) & 255u) || st->plan_warmup_dry)
        return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return 0;
    RtSkPlan *plan = rt_sk_plan_find(cx, dt, M, N, K);
    if (!plan) {
        if (st->cu.is_capturing || cx->n_plans >= SK_PLAN_SLOTS) return 0;
        plan = &cx->plans[cx->n_plans++];
        *plan = (RtSkPlan){.m = M, .n = N, .k = K, .kind = SK_PLAN_DEFER, .dt = dt};
    }
    int hot = cx->static_weights && dt == DT_F32 ? 1 : SK_TUNE_HOT_CALLS;
    if (!plan->tuned && !st->cu.is_capturing && ++plan->calls >= hot) {
        rt_sk_tune(st, cx, x, w, y, plan, wslot);
#ifdef SK_DEBUG
        fprintf(stderr, "[sk] plan dt=%d M=%d N=%d K=%d kind=%d ws=%zu tuned=%d\n", (int)dt, M, N, K, plan->kind,
                plan->ws, (int)plan->tuned);
#endif
        if (st->poisoned) {
            if (errcode) snprintf(errcode, 64, "%s", "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA fault while timing prefill GEMM plans");
            return -1;
        }
    }
    if (plan->kind == SK_PLAN_DEFER) return 0;
    if (plan->kind == SK_PLAN_CLASSIC) return rt_sk_classic_run(st, plan, x, w, y, 0, errcode, errbuf, errsz);
    CUdeviceptr wop = w;
    if (plan->kind == SK_PLAN_KMAJOR || plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW) {
        RtSkKmajor *km = wslot > 0 ? rt_sk_km_find(st, cx, wslot, w, N, K) : NULL;
        if (!km && wslot > 0) km = rt_sk_km_build(st, cx, wslot, w, N, K);
        if (st->poisoned) {
            if (errcode) snprintf(errcode, 64, "%s", "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA fault while building a K-major weight copy");
            return -1;
        }
        if (!km) return 0;
        if (plan->kind == SK_PLAN_KMAJOR) return rt_sk_classic_run(st, plan, x, w, y, km->wt, errcode, errbuf, errsz);
        wop = km->wt;
    }
    RtSkLtDesc d;
    if (!rt_sk_lt_desc(st, cx, plan, plan->kind, x, wop, &d)) return 0;
    cublasStatus_t s = CUBLAS_STATUS_SUCCESS;
    int r = rt_sk_lt_run(st, &d, y, &plan->algo, plan->ws, &s);
    rt_sk_lt_desc_free(lt, &d);
    if (r == 0) return 0; /* nothing was launched: the caller's route runs instead */
    if (r < 0) {
        rt_cgraph_mark_failed(st);
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "XFORM_GEMM cuBLASLt plan failed: status=%d", (int)s);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

#endif /* ALIEN_ML_RT_CUDA_SKINNY_GEMM_H */
