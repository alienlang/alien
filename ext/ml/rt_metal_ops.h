#ifndef ALIEN_ML_RT_METAL_OPS_H
#define ALIEN_ML_RT_METAL_OPS_H

/* -------------------------------------------------------------------------
 * Standalone Apple Silicon Metal GPU backend C11 interface and embedded MSL
 * shaders for Alien-ML inference (FP32/FP16 GEMM/GEMV, Q8_0/Q4_G32
 * dequant-GEMV, RMSNorm, RoPE, Softmax, Causal SDPA, SwiGLU).
 *
 * Integration note: this module provides the standalone C11 / Objective-C
 * Metal backend API and is not yet wired into alien_ml_rt.c daemon RPC
 * dispatch.
 *
 * Hardware / threading contracts:
 *   - Requires a Metal GPU with 32-lane SIMD width (threadExecutionWidth == 32)
 *     and maxTotalThreadsPerThreadgroup >= 256 (Apple Silicon GPUs); rt_metal_init
 *     enforces both invariants and fails closed otherwise.
 *   - RtMetalCtx is single-threaded: callers must externally synchronize
 *     concurrent calls on the same context.
 *   - Buffers returned by rt_metal_alloc (including pooled hits) have
 *     uninitialized contents; callers must upload or overwrite before reading.
 *
 * On macOS (__APPLE__), link with ext/ml/rt_metal_ops.m using:
 *   clang -fobjc-arc -framework Metal -framework Foundation
 * On non-Apple hosts (Linux x86-64 / AArch64), inline no-op stubs return
 * RT_METAL_ERR_UNAVAILABLE (-1) cleanly with zero warnings while exposing
 * the canonical MSL shader source table for static structure checks.
 * ------------------------------------------------------------------------- */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct RtMetalCtx RtMetalCtx;

typedef enum {
    RT_METAL_OK              =  0,
    RT_METAL_ERR_UNAVAILABLE = -1,
    RT_METAL_ERR_INVALID_ARG = -2,
    RT_METAL_ERR_OOM         = -3,
    RT_METAL_ERR_COMPILE     = -4,
    RT_METAL_ERR_EXEC        = -5,
    RT_METAL_ERR_BAD_HANDLE  = -6,
    RT_METAL_ERR_OVERFLOW    = -7
} RtMetalStatus;

typedef enum {
    RT_METAL_DT_F32 = 0,
    RT_METAL_DT_F16 = 1,
    RT_METAL_DT_I8  = 2,
    RT_METAL_DT_U8  = 3,
    RT_METAL_DT_I32 = 4
} RtMetalDtype;

typedef struct {
    char device_name[128];
    uint64_t max_buffer_bytes;
    bool unified_memory;
    bool available;
    uint64_t active_handles;
    uint64_t live_bytes;
    uint64_t pool_cached_buffers;
    uint64_t pool_cached_bytes;
    uint64_t pool_hits;
    uint64_t pool_misses;
    uint64_t dispatches;
} RtMetalInfo;

#define RT_METAL_KERNEL_COUNT 11

static inline int rt_metal_kernel_count(void) {
    return RT_METAL_KERNEL_COUNT;
}

static inline const char *rt_metal_kernel_name(int idx) {
    static const char *const names[RT_METAL_KERNEL_COUNT] = {
        "alien_gemm_f32",
        "alien_gemm_f16",
        "alien_gemv_f32",
        "alien_gemv_f16",
        "alien_q8_0_gemv",
        "alien_q4_g32_gemv",
        "alien_rmsnorm_f32",
        "alien_rope_f32",
        "alien_softmax_f32",
        "alien_causal_sdpa_f32",
        "alien_swiglu_f32"
    };
    if (idx < 0 || idx >= RT_METAL_KERNEL_COUNT) return NULL;
    return names[idx];
}

/* Single source of truth for the embedded Metal Shading Language (MSL) library.
 * Compiled on macOS with fastMathEnabled = NO for strict IEEE-754 parity. */
static inline const char *rt_metal_msl_source(void) {
    static const char msl[] =
        "#include <metal_stdlib>\n"
        "using namespace metal;\n"
        "\n"
        "struct GemmParams {\n"
        "    uint M;\n"
        "    uint N;\n"
        "    uint K;\n"
        "    uint trans_a;\n"
        "    uint trans_b;\n"
        "};\n"
        "\n"
        "struct GemvParams {\n"
        "    uint N;\n"
        "    uint K;\n"
        "    uint trans_b;\n"
        "    uint group_size;\n"
        "};\n"
        "\n"
        "struct RmsNormParams {\n"
        "    uint rows;\n"
        "    uint D;\n"
        "    float eps;\n"
        "    uint has_weight;\n"
        "};\n"
        "\n"
        "struct RopeParams {\n"
        "    uint rows;\n"
        "    uint S;\n"
        "    uint D;\n"
        "    uint bwd;\n"
        "};\n"
        "\n"
        "struct SoftmaxParams {\n"
        "    uint rows;\n"
        "    uint D;\n"
        "};\n"
        "\n"
        "struct SdpaParams {\n"
        "    uint B;\n"
        "    uint H;\n"
        "    uint H_kv;\n"
        "    uint Sq;\n"
        "    uint Sk;\n"
        "    uint D;\n"
        "    float scale;\n"
        "    uint causal;\n"
        "};\n"
        "\n"
        "struct ElemParams {\n"
        "    uint n;\n"
        "};\n"
        "\n"
        "/* 1. Tiled 16x16 FP32 GEMM supporting trans_a / trans_b and odd shapes. */\n"
        "kernel void alien_gemm_f32(\n"
        "    device const float* A [[buffer(0)]],\n"
        "    device const float* B [[buffer(1)]],\n"
        "    device float*       C [[buffer(2)]],\n"
        "    constant GemmParams& p [[buffer(3)]],\n"
        "    uint2 lid [[thread_position_in_threadgroup]],\n"
        "    uint2 tgid [[threadgroup_position_in_grid]])\n"
        "{\n"
        "    constexpr uint TILE = 16u;\n"
        "    threadgroup float As[TILE][TILE];\n"
        "    threadgroup float Bs[TILE][TILE];\n"
        "    uint row = tgid.y * TILE + lid.y;\n"
        "    uint col = tgid.x * TILE + lid.x;\n"
        "    float acc = 0.0f;\n"
        "    uint num_tiles = (p.K + TILE - 1u) / TILE;\n"
        "    for (uint t = 0u; t < num_tiles; ++t) {\n"
        "        uint ak = t * TILE + lid.x;\n"
        "        uint bk = t * TILE + lid.y;\n"
        "        float av = 0.0f;\n"
        "        if (row < p.M && ak < p.K) {\n"
        "            av = p.trans_a ? A[ulong(ak) * ulong(p.M) + ulong(row)]\n"
        "                           : A[ulong(row) * ulong(p.K) + ulong(ak)];\n"
        "        }\n"
        "        float bv = 0.0f;\n"
        "        if (bk < p.K && col < p.N) {\n"
        "            bv = p.trans_b ? B[ulong(col) * ulong(p.K) + ulong(bk)]\n"
        "                           : B[ulong(bk) * ulong(p.N) + ulong(col)];\n"
        "        }\n"
        "        As[lid.y][lid.x] = av;\n"
        "        Bs[lid.y][lid.x] = bv;\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        for (uint k = 0u; k < TILE; ++k) {\n"
        "            acc = fma(As[lid.y][k], Bs[k][lid.x], acc);\n"
        "        }\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    }\n"
        "    if (row < p.M && col < p.N) {\n"
        "        C[ulong(row) * ulong(p.N) + ulong(col)] = acc;\n"
        "    }\n"
        "}\n"
        "\n"
        "/* 2. Tiled 16x16 FP16 GEMM with FP32 accumulation. */\n"
        "kernel void alien_gemm_f16(\n"
        "    device const half* A [[buffer(0)]],\n"
        "    device const half* B [[buffer(1)]],\n"
        "    device half*       C [[buffer(2)]],\n"
        "    constant GemmParams& p [[buffer(3)]],\n"
        "    uint2 lid [[thread_position_in_threadgroup]],\n"
        "    uint2 tgid [[threadgroup_position_in_grid]])\n"
        "{\n"
        "    constexpr uint TILE = 16u;\n"
        "    threadgroup float As[TILE][TILE];\n"
        "    threadgroup float Bs[TILE][TILE];\n"
        "    uint row = tgid.y * TILE + lid.y;\n"
        "    uint col = tgid.x * TILE + lid.x;\n"
        "    float acc = 0.0f;\n"
        "    uint num_tiles = (p.K + TILE - 1u) / TILE;\n"
        "    for (uint t = 0u; t < num_tiles; ++t) {\n"
        "        uint ak = t * TILE + lid.x;\n"
        "        uint bk = t * TILE + lid.y;\n"
        "        float av = 0.0f;\n"
        "        if (row < p.M && ak < p.K) {\n"
        "            av = float(p.trans_a ? A[ulong(ak) * ulong(p.M) + ulong(row)]\n"
        "                                 : A[ulong(row) * ulong(p.K) + ulong(ak)]);\n"
        "        }\n"
        "        float bv = 0.0f;\n"
        "        if (bk < p.K && col < p.N) {\n"
        "            bv = float(p.trans_b ? B[ulong(col) * ulong(p.K) + ulong(bk)]\n"
        "                                 : B[ulong(bk) * ulong(p.N) + ulong(col)]);\n"
        "        }\n"
        "        As[lid.y][lid.x] = av;\n"
        "        Bs[lid.y][lid.x] = bv;\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        for (uint k = 0u; k < TILE; ++k) {\n"
        "            acc = fma(As[lid.y][k], Bs[k][lid.x], acc);\n"
        "        }\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    }\n"
        "    if (row < p.M && col < p.N) {\n"
        "        C[ulong(row) * ulong(p.N) + ulong(col)] = half(acc);\n"
        "    }\n"
        "}\n"
        "\n"
        "/* 3. Simdgroup-parallel FP32 GEMV (1 simdgroup = 32 lanes per output element). */\n"
        "kernel void alien_gemv_f32(\n"
        "    device const float* A [[buffer(0)]],\n"
        "    device const float* B [[buffer(1)]],\n"
        "    device float*       Y [[buffer(2)]],\n"
        "    constant GemvParams& p [[buffer(3)]],\n"
        "    uint tgid [[threadgroup_position_in_grid]],\n"
        "    uint sid  [[simdgroup_index_in_threadgroup]],\n"
        "    uint lane [[thread_index_in_simdgroup]],\n"
        "    uint sg_per_tg [[simdgroups_per_threadgroup]])\n"
        "{\n"
        "    uint n = tgid * sg_per_tg + sid;\n"
        "    if (n >= p.N) return;\n"
        "    float acc = 0.0f;\n"
        "    if (p.trans_b != 0u) {\n"
        "        device const float* brow = B + ulong(n) * ulong(p.K);\n"
        "        for (uint k = lane; k < p.K; k += 32u) {\n"
        "            acc = fma(A[k], brow[k], acc);\n"
        "        }\n"
        "    } else {\n"
        "        for (uint k = lane; k < p.K; k += 32u) {\n"
        "            acc = fma(A[k], B[ulong(k) * ulong(p.N) + ulong(n)], acc);\n"
        "        }\n"
        "    }\n"
        "    acc = simd_sum(acc);\n"
        "    if (lane == 0u) Y[n] = acc;\n"
        "}\n"
        "\n"
        "/* 4. Simdgroup-parallel FP16 GEMV with FP32 accumulation. */\n"
        "kernel void alien_gemv_f16(\n"
        "    device const half* A [[buffer(0)]],\n"
        "    device const half* B [[buffer(1)]],\n"
        "    device half*       Y [[buffer(2)]],\n"
        "    constant GemvParams& p [[buffer(3)]],\n"
        "    uint tgid [[threadgroup_position_in_grid]],\n"
        "    uint sid  [[simdgroup_index_in_threadgroup]],\n"
        "    uint lane [[thread_index_in_simdgroup]],\n"
        "    uint sg_per_tg [[simdgroups_per_threadgroup]])\n"
        "{\n"
        "    uint n = tgid * sg_per_tg + sid;\n"
        "    if (n >= p.N) return;\n"
        "    float acc = 0.0f;\n"
        "    if (p.trans_b != 0u) {\n"
        "        device const half* brow = B + ulong(n) * ulong(p.K);\n"
        "        for (uint k = lane; k < p.K; k += 32u) {\n"
        "            acc = fma(float(A[k]), float(brow[k]), acc);\n"
        "        }\n"
        "    } else {\n"
        "        for (uint k = lane; k < p.K; k += 32u) {\n"
        "            acc = fma(float(A[k]), float(B[ulong(k) * ulong(p.N) + ulong(n)]), acc);\n"
        "        }\n"
        "    }\n"
        "    acc = simd_sum(acc);\n"
        "    if (lane == 0u) Y[n] = half(acc);\n"
        "}\n"
        "\n"
        "/* 5. Q8_0 dequant-GEMV: W[N, K] signed int8 + scales[N] f32. */\n"
        "kernel void alien_q8_0_gemv(\n"
        "    device const float* A [[buffer(0)]],\n"
        "    device const char*  W [[buffer(1)]],\n"
        "    device const float* S [[buffer(2)]],\n"
        "    device float*       Y [[buffer(3)]],\n"
        "    constant GemvParams& p [[buffer(4)]],\n"
        "    uint tgid [[threadgroup_position_in_grid]],\n"
        "    uint sid  [[simdgroup_index_in_threadgroup]],\n"
        "    uint lane [[thread_index_in_simdgroup]],\n"
        "    uint sg_per_tg [[simdgroups_per_threadgroup]])\n"
        "{\n"
        "    uint n = tgid * sg_per_tg + sid;\n"
        "    if (n >= p.N) return;\n"
        "    device const char* wrow = W + ulong(n) * ulong(p.K);\n"
        "    float acc = 0.0f;\n"
        "    for (uint k = lane; k < p.K; k += 32u) {\n"
        "        acc = fma(A[k], float(wrow[k]), acc);\n"
        "    }\n"
        "    acc = simd_sum(acc);\n"
        "    if (lane == 0u) Y[n] = acc * S[n];\n"
        "}\n"
        "\n"
        "/* 6. Q4_G32 (and general group_size) dequant-GEMV: low nibble even, high nibble odd, bias -8. */\n"
        "kernel void alien_q4_g32_gemv(\n"
        "    device const float* A [[buffer(0)]],\n"
        "    device const uchar* W [[buffer(1)]],\n"
        "    device const float* S [[buffer(2)]],\n"
        "    device float*       Y [[buffer(3)]],\n"
        "    constant GemvParams& p [[buffer(4)]],\n"
        "    uint tgid [[threadgroup_position_in_grid]],\n"
        "    uint sid  [[simdgroup_index_in_threadgroup]],\n"
        "    uint lane [[thread_index_in_simdgroup]],\n"
        "    uint sg_per_tg [[simdgroups_per_threadgroup]])\n"
        "{\n"
        "    uint n = tgid * sg_per_tg + sid;\n"
        "    if (n >= p.N) return;\n"
        "    uint gsz = p.group_size;\n"
        "    uint ng = p.K / gsz;\n"
        "    uint half_k = p.K >> 1;\n"
        "    uint half_g = gsz >> 1;\n"
        "    device const uchar* wrow = W + ulong(n) * ulong(half_k);\n"
        "    device const float* srow = S + ulong(n) * ulong(ng);\n"
        "    float total = 0.0f;\n"
        "    for (uint g = 0u; g < ng; ++g) {\n"
        "        ulong a_base = ulong(g) * ulong(gsz);\n"
        "        ulong w_base = ulong(g) * ulong(half_g);\n"
        "        float gacc = 0.0f;\n"
        "        for (uint bi = lane; bi < half_g; bi += 32u) {\n"
        "            uchar b = wrow[w_base + ulong(bi)];\n"
        "            float q0 = float(int(b & 0x0Fu) - 8);\n"
        "            float q1 = float(int((b >> 4) & 0x0Fu) - 8);\n"
        "            gacc = fma(A[a_base + ulong(bi << 1)],      q0, gacc);\n"
        "            gacc = fma(A[a_base + ulong(bi << 1) + 1ul], q1, gacc);\n"
        "        }\n"
        "        total = fma(simd_sum(gacc), srow[g], total);\n"
        "    }\n"
        "    if (lane == 0u) Y[n] = total;\n"
        "}\n"
        "\n"
        "/* 7. RMSNorm: one 256-thread threadgroup per row. */\n"
        "kernel void alien_rmsnorm_f32(\n"
        "    device const float* X [[buffer(0)]],\n"
        "    device const float* W [[buffer(1)]],\n"
        "    device float*       Y [[buffer(2)]],\n"
        "    constant RmsNormParams& p [[buffer(3)]],\n"
        "    uint r   [[threadgroup_position_in_grid]],\n"
        "    uint tid [[thread_index_in_threadgroup]],\n"
        "    uint nt  [[threads_per_threadgroup]])\n"
        "{\n"
        "    if (r >= p.rows || p.D == 0u) return;\n"
        "    threadgroup float sdata[256];\n"
        "    ulong row_off = ulong(r) * ulong(p.D);\n"
        "    device const float* xr = X + row_off;\n"
        "    device float* yr = Y + row_off;\n"
        "    float ss = 0.0f;\n"
        "    for (uint j = tid; j < p.D; j += nt) {\n"
        "        float v = xr[j];\n"
        "        ss = fma(v, v, ss);\n"
        "    }\n"
        "    sdata[tid] = ss;\n"
        "    threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    for (uint s = nt >> 1; s > 0u; s >>= 1) {\n"
        "        if (tid < s) sdata[tid] += sdata[tid + s];\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    }\n"
        "    float ss_tot = sdata[0];\n"
        "    float inv = rsqrt(ss_tot / float(p.D) + p.eps);\n"
        "    float pre = 1.0f;\n"
        "    bool big = isinf(ss_tot);\n"
        "    if (big || (ss_tot < 8.67361738e-19f && p.eps < 1.45519152e-11f)) {\n"
        "        /* The FP32 sum of squares overflowed (max|x| > 2^48) or, with a negligible eps\n"
        "         * (< 2^-36), fell below 2^-60 where squares underflow: rescale by max|x| like the FP64\n"
        "         * CPU path. A 2^-64 (2^64) pre-scale keeps every factor normal, since 1/max|x| alone is\n"
        "         * subnormal once max|x| > 2^126 and MSL lets GPUs flush FP32 subnormals to zero. */\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        float amax = 0.0f;\n"
        "        for (uint j = tid; j < p.D; j += nt) amax = fmax(amax, fabs(xr[j]));\n"
        "        sdata[tid] = amax;\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        for (uint s = nt >> 1; s > 0u; s >>= 1) {\n"
        "            if (tid < s) sdata[tid] = fmax(sdata[tid], sdata[tid + s]);\n"
        "            threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        }\n"
        "        amax = sdata[0];\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        if (isfinite(amax) && amax > 0.0f) {\n"
        "            float k_pre = big ? 5.42101086242752217e-20f : 1.84467440737095516e19f;\n"
        "            float rs = 1.0f / (amax * k_pre); /* big: (2^-64, 2^16), small: [2^-34, 2^85] */\n"
        "            float sc = 0.0f;\n"
        "            for (uint j = tid; j < p.D; j += nt) {\n"
        "                float v = (xr[j] * k_pre) * rs;\n"
        "                sc = fma(v, v, sc);\n"
        "            }\n"
        "            sdata[tid] = sc;\n"
        "            threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "            for (uint s = nt >> 1; s > 0u; s >>= 1) {\n"
        "                if (tid < s) sdata[tid] += sdata[tid + s];\n"
        "                threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "            }\n"
        "            /* eps/max|x|^2: a flushed term was negligible; an infinite one means eps dominates,\n"
        "             * so the unscaled inv above is already accurate. */\n"
        "            float ia = rs * k_pre;\n"
        "            float ms = sdata[0] / float(p.D) + ((p.eps != 0.0f) ? (p.eps * ia) * ia : 0.0f);\n"
        "            if (isfinite(ms)) {\n"
        "                inv = rs * rsqrt(ms);\n"
        "                pre = k_pre;\n"
        "            }\n"
        "        }\n"
        "    }\n"
        "    for (uint j = tid; j < p.D; j += nt) {\n"
        "        float v = (xr[j] * pre) * inv;\n"
        "        yr[j] = (p.has_weight != 0u) ? (v * W[j]) : v;\n"
        "    }\n"
        "}\n"
        "\n"
        "/* 8. NeoX half-split RoPE forward/backward. */\n"
        "kernel void alien_rope_f32(\n"
        "    device const float* X [[buffer(0)]],\n"
        "    device const float* C [[buffer(1)]],\n"
        "    device const float* S [[buffer(2)]],\n"
        "    device float*       Y [[buffer(3)]],\n"
        "    constant RopeParams& p [[buffer(4)]],\n"
        "    uint gid [[thread_position_in_grid]])\n"
        "{\n"
        "    uint half_d = p.D >> 1;\n"
        "    ulong total = ulong(p.rows) * ulong(half_d);\n"
        "    if (ulong(gid) >= total) return;\n"
        "    uint r = gid / half_d;\n"
        "    uint k = gid - r * half_d;\n"
        "    uint s = r % p.S;\n"
        "    ulong base_xy = ulong(r) * ulong(p.D);\n"
        "    ulong base_cs = ulong(s) * ulong(half_d) + ulong(k);\n"
        "    float x1 = X[base_xy + ulong(k)];\n"
        "    float x2 = X[base_xy + ulong(half_d) + ulong(k)];\n"
        "    float c = C[base_cs];\n"
        "    float sn = S[base_cs];\n"
        "    if (p.bwd == 0u) {\n"
        "        Y[base_xy + ulong(k)]                 = x1 * c - x2 * sn;\n"
        "        Y[base_xy + ulong(half_d) + ulong(k)] = x1 * sn + x2 * c;\n"
        "    } else {\n"
        "        Y[base_xy + ulong(k)]                 = x1 * c + x2 * sn;\n"
        "        Y[base_xy + ulong(half_d) + ulong(k)] = x2 * c - x1 * sn;\n"
        "    }\n"
        "}\n"
        "\n"
        "/* 9. Numerically stable row Softmax: one 256-thread threadgroup per row. */\n"
        "kernel void alien_softmax_f32(\n"
        "    device const float* X [[buffer(0)]],\n"
        "    device float*       Y [[buffer(1)]],\n"
        "    constant SoftmaxParams& p [[buffer(2)]],\n"
        "    uint r   [[threadgroup_position_in_grid]],\n"
        "    uint tid [[thread_index_in_threadgroup]],\n"
        "    uint nt  [[threads_per_threadgroup]])\n"
        "{\n"
        "    if (r >= p.rows || p.D == 0u) return;\n"
        "    threadgroup float smax[256];\n"
        "    threadgroup float ssum[256];\n"
        "    threadgroup uint  snan[256];\n"
        "    ulong row_off = ulong(r) * ulong(p.D);\n"
        "    device const float* xr = X + row_off;\n"
        "    device float* yr = Y + row_off;\n"
        "    float m = -INFINITY;\n"
        "    uint has_nan = 0u;\n"
        "    for (uint j = tid; j < p.D; j += nt) {\n"
        "        float v = xr[j];\n"
        "        if (isnan(v)) {\n"
        "            has_nan = 1u;\n"
        "        } else if (v > m) {\n"
        "            m = v;\n"
        "        }\n"
        "    }\n"
        "    smax[tid] = m;\n"
        "    snan[tid] = has_nan;\n"
        "    threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    for (uint s = nt >> 1; s > 0u; s >>= 1) {\n"
        "        if (tid < s) {\n"
        "            snan[tid] |= snan[tid + s];\n"
        "            if (smax[tid + s] > smax[tid]) smax[tid] = smax[tid + s];\n"
        "        }\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    }\n"
        "    float row_max = smax[0];\n"
        "    uint row_nan = snan[0];\n"
        "    threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    if (row_nan != 0u || !isfinite(row_max)) {\n"
        "        for (uint j = tid; j < p.D; j += nt) yr[j] = NAN;\n"
        "        return;\n"
        "    }\n"
        "    float sum = 0.0f;\n"
        "    for (uint j = tid; j < p.D; j += nt) {\n"
        "        float e = exp(xr[j] - row_max);\n"
        "        yr[j] = e;\n"
        "        sum += e;\n"
        "    }\n"
        "    ssum[tid] = sum;\n"
        "    threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    for (uint s = nt >> 1; s > 0u; s >>= 1) {\n"
        "        if (tid < s) ssum[tid] += ssum[tid + s];\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    }\n"
        "    float inv = 1.0f / ssum[0];\n"
        "    for (uint j = tid; j < p.D; j += nt) yr[j] *= inv;\n"
        "}\n"
        "\n"
        "/* 10. Causal/non-causal online-softmax SDPA with GQA (1 simdgroup per (bh, qi)). */\n"
        "kernel void alien_causal_sdpa_f32(\n"
        "    device const float* Q [[buffer(0)]],\n"
        "    device const float* K [[buffer(1)]],\n"
        "    device const float* V [[buffer(2)]],\n"
        "    device float*       O [[buffer(3)]],\n"
        "    constant SdpaParams& p [[buffer(4)]],\n"
        "    uint2 tgid [[threadgroup_position_in_grid]],\n"
        "    uint lane  [[thread_index_in_simdgroup]])\n"
        "{\n"
        "    uint qi = tgid.x;\n"
        "    uint bh = tgid.y;\n"
        "    if (qi >= p.Sq || bh >= p.B * p.H) return;\n"
        "    uint b = bh / p.H;\n"
        "    uint h = bh - b * p.H;\n"
        "    uint gqa = p.H / p.H_kv;\n"
        "    uint kv_h = h / gqa;\n"
        "    uint bh_kv = b * p.H_kv + kv_h;\n"
        "    uint k_limit = p.Sk;\n"
        "    if (p.causal != 0u) {\n"
        "        /* Bottom-right aligned causal mask: row qi sees keys 0 .. qi + Sk - Sq inclusive. */\n"
        "        ulong lim = ulong(qi) + ulong(p.Sk) + 1ul;\n"
        "        ulong vis = (lim <= ulong(p.Sq)) ? 0ul : (lim - ulong(p.Sq));\n"
        "        k_limit = (vis >= ulong(p.Sk)) ? p.Sk : uint(vis);\n"
        "    }\n"
        "    ulong qo_off = (ulong(bh) * ulong(p.Sq) + ulong(qi)) * ulong(p.D);\n"
        "    device const float* q_row = Q + qo_off;\n"
        "    device float* o_row = O + qo_off;\n"
        "    if (k_limit == 0u) {\n"
        "        for (uint d = lane; d < p.D; d += 32u) o_row[d] = 0.0f;\n"
        "        return;\n"
        "    }\n"
        "    /* Normalized online softmax: acc holds a convex combination of the halved V rows. The\n"
        "     * rounded weights c_old + c_new may exceed 1 by an ulp, so the halving keeps a finite V\n"
        "     * from overflowing near FLT_MAX, and the final doubling saturates at +/-FLT_MAX, which\n"
        "     * bounds the exact result. -Inf scores are skipped; +Inf/NaN scores or an empty (all -Inf)\n"
        "     * row yield NaN, matching the exact CPU row softmax. Head_dim is processed in chunks of up\n"
        "     * to 256 (8 floats per lane) for arbitrary D. */\n"
        "    for (uint d_base = 0u; d_base < p.D; d_base += 256u) {\n"
        "        float acc[8];\n"
        "        for (uint u = 0u; u < 8u; ++u) acc[u] = 0.0f;\n"
        "        float m = -INFINITY;\n"
        "        float l = 0.0f;\n"
        "        bool bad = false;\n"
        "        for (uint kj = 0u; kj < k_limit; ++kj) {\n"
        "            ulong kv_off = (ulong(bh_kv) * ulong(p.Sk) + ulong(kj)) * ulong(p.D);\n"
        "            device const float* k_row = K + kv_off;\n"
        "            device const float* v_row = V + kv_off;\n"
        "            float dot = 0.0f;\n"
        "            for (uint d = lane; d < p.D; d += 32u) {\n"
        "                dot = fma(q_row[d], k_row[d], dot);\n"
        "            }\n"
        "            float s = simd_sum(dot) * p.scale;\n"
        "            if (isnan(s) || (isinf(s) && s > 0.0f)) { bad = true; break; }\n"
        "            if (isinf(s)) continue;\n"
        "            float m_new = (s > m) ? s : m;\n"
        "            float alpha = (l == 0.0f) ? 0.0f : exp(m - m_new);\n"
        "            float prob = exp(s - m_new);\n"
        "            float l_old = l * alpha;\n"
        "            float l_new = l_old + prob;\n"
        "            float c_old = l_old / l_new;\n"
        "            float c_new = prob / l_new;\n"
        "            for (uint u = 0u; u < 8u; ++u) {\n"
        "                uint d = d_base + u * 32u + lane;\n"
        "                if (d < p.D) acc[u] = fma(c_new, 0.5f * v_row[d], acc[u] * c_old);\n"
        "            }\n"
        "            l = l_new;\n"
        "            m = m_new;\n"
        "        }\n"
        "        bool empty = bad || !(l > 0.0f);\n"
        "        for (uint u = 0u; u < 8u; ++u) {\n"
        "            uint d = d_base + u * 32u + lane;\n"
        "            if (d < p.D) {\n"
        "                float o = acc[u] * 2.0f;\n"
        "                if (isinf(o) && isfinite(acc[u])) o = copysign(FLT_MAX, acc[u]);\n"
        "                o_row[d] = empty ? NAN : o;\n"
        "            }\n"
        "        }\n"
        "    }\n"
        "}\n"
        "\n"
        "/* 11. SwiGLU: out[i] = silu(gate[i]) * up[i] with overflow-safe sigmoid. */\n"
        "kernel void alien_swiglu_f32(\n"
        "    device const float* gate [[buffer(0)]],\n"
        "    device const float* up   [[buffer(1)]],\n"
        "    device float*       out  [[buffer(2)]],\n"
        "    constant ElemParams& p   [[buffer(3)]],\n"
        "    uint gid [[thread_position_in_grid]])\n"
        "{\n"
        "    if (gid >= p.n) return;\n"
        "    float x = gate[gid];\n"
        "    float s;\n"
        "    if (isnan(x)) {\n"
        "        s = x;\n"
        "    } else if (isinf(x)) {\n"
        "        s = (x < 0.0f) ? 0.0f : x;\n"
        "    } else if (x >= 0.0f) {\n"
        "        s = x / (1.0f + exp(-x));\n"
        "    } else {\n"
        "        float e = exp(x);\n"
        "        s = (x * e) / (1.0f + e);\n"
        "    }\n"
        "    out[gid] = s * up[gid];\n"
        "}\n";
    return msl;
}

#if defined(__APPLE__) || defined(RT_METAL_NO_INLINE_STUBS)

/* Lifecycle & diagnostics */
bool rt_metal_is_available(void);
RtMetalStatus rt_metal_init(RtMetalCtx **out_ctx, char *errbuf, size_t errsz);
void rt_metal_destroy(RtMetalCtx *ctx);
RtMetalStatus rt_metal_info(const RtMetalCtx *ctx, RtMetalInfo *out_info);
RtMetalStatus rt_metal_sync(RtMetalCtx *ctx);
const char *rt_metal_last_error(const RtMetalCtx *ctx);
uint64_t rt_metal_active_handles(const RtMetalCtx *ctx);

/* Buffer pool & transfer (opaque generation-tagged handles; active_handles == 0 on full release) */
RtMetalStatus rt_metal_alloc(RtMetalCtx *ctx, size_t nbytes, uint64_t *out_handle);
RtMetalStatus rt_metal_free(RtMetalCtx *ctx, uint64_t handle);
RtMetalStatus rt_metal_upload(RtMetalCtx *ctx, uint64_t handle, const void *src, size_t nbytes);
RtMetalStatus rt_metal_download(RtMetalCtx *ctx, uint64_t handle, void *dst, size_t nbytes);
RtMetalStatus rt_metal_pool_trim(RtMetalCtx *ctx);

/* Compute ops (row-major layouts, all synchronous):
 *   gemm:   C[M,N] = op(A) op(B); A is [M,K] ([K,M] if trans_a), B is [K,N] ([N,K] if trans_b).
 *   gemv:   y[n] = sum_k a[k] * B[k,n] (B [K,N]) or B[n,k] (trans_b, B [N,K]).
 *   q8_0:   y[n] = scales[n] * sum_k a[k] * W[n,k] (W int8 [N,K], scales f32 [N]).
 *   q4_g32: y[n] = sum_g scales[n,g] * sum_{k in g} a[k] * (nib(W[n,k/2]) - 8), low nibble even k.
 *   rope:   NeoX half-split, cos/sin [S, D/2], seq position = row % S; bwd is the inverse rotation.
 *   sdpa:   Q/O [B,H,Sq,D], K/V [B,H_kv,Sk,D], head h reads kv head h / (H / H_kv); the causal
 *           mask is bottom-right aligned (query i sees keys [0, i + Sk - Sq + 1)); a query that
 *           sees no key yields 0, a row with a NaN/+Inf score or only -Inf scores yields NaN.
 * Every extent must be <= UINT32_MAX - 512 (RT_METAL_ERR_OVERFLOW otherwise). */
RtMetalStatus rt_metal_gemm_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b);
RtMetalStatus rt_metal_gemm_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_c,
                                uint32_t M, uint32_t N, uint32_t K, bool trans_a, bool trans_b);
RtMetalStatus rt_metal_gemv_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                uint32_t N, uint32_t K, bool trans_b);
RtMetalStatus rt_metal_gemv_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_y,
                                uint32_t N, uint32_t K, bool trans_b);
RtMetalStatus rt_metal_q8_0_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                 uint64_t h_y, uint32_t N, uint32_t K);
RtMetalStatus rt_metal_q4_g32_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w, uint64_t h_s,
                                   uint64_t h_y, uint32_t N, uint32_t K, uint32_t group_size);
RtMetalStatus rt_metal_rmsnorm_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_w, uint64_t h_y,
                                   uint32_t rows, uint32_t D, float eps);
RtMetalStatus rt_metal_rope_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D, bool bwd);
RtMetalStatus rt_metal_softmax_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y,
                                   uint32_t rows, uint32_t D);
RtMetalStatus rt_metal_causal_sdpa_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                       uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                       uint32_t Sq, uint32_t Sk, uint32_t D,
                                       float scale, bool causal);
RtMetalStatus rt_metal_swiglu_f32(RtMetalCtx *ctx, uint64_t h_gate, uint64_t h_up,
                                  uint64_t h_out, uint32_t n);

#else /* Non-Apple hosts: header-only no-op stubs returning RT_METAL_ERR_UNAVAILABLE (-1) */

static inline bool rt_metal_is_available(void) { return false; }

static inline RtMetalStatus rt_metal_init(RtMetalCtx **out_ctx, char *errbuf, size_t errsz) {
    if (out_ctx) *out_ctx = NULL;
    if (errbuf && errsz > 0) {
        const char *msg = "Metal backend requires Apple Silicon / macOS (__APPLE__)";
        size_t len = strlen(msg);
        if (len >= errsz) len = errsz - 1;
        memcpy(errbuf, msg, len);
        errbuf[len] = '\0';
    }
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline void rt_metal_destroy(RtMetalCtx *ctx) { (void)ctx; }

static inline RtMetalStatus rt_metal_info(const RtMetalCtx *ctx, RtMetalInfo *out_info) {
    (void)ctx;
    if (out_info) memset(out_info, 0, sizeof(*out_info));
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_sync(RtMetalCtx *ctx) {
    (void)ctx;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline const char *rt_metal_last_error(const RtMetalCtx *ctx) {
    (void)ctx;
    return "Metal unavailable on non-Apple platform";
}

static inline uint64_t rt_metal_active_handles(const RtMetalCtx *ctx) {
    (void)ctx;
    return 0;
}

static inline RtMetalStatus rt_metal_alloc(RtMetalCtx *ctx, size_t nbytes, uint64_t *out_handle) {
    (void)ctx; (void)nbytes;
    if (out_handle) *out_handle = 0;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_free(RtMetalCtx *ctx, uint64_t handle) {
    (void)ctx; (void)handle;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_upload(RtMetalCtx *ctx, uint64_t handle,
                                            const void *src, size_t nbytes) {
    (void)ctx; (void)handle; (void)src; (void)nbytes;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_download(RtMetalCtx *ctx, uint64_t handle,
                                              void *dst, size_t nbytes) {
    (void)ctx; (void)handle; (void)dst; (void)nbytes;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_pool_trim(RtMetalCtx *ctx) {
    (void)ctx;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_gemm_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b,
                                              uint64_t h_c, uint32_t M, uint32_t N, uint32_t K,
                                              bool trans_a, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_c; (void)M; (void)N; (void)K;
    (void)trans_a; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_gemm_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b,
                                              uint64_t h_c, uint32_t M, uint32_t N, uint32_t K,
                                              bool trans_a, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_c; (void)M; (void)N; (void)K;
    (void)trans_a; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_gemv_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b,
                                              uint64_t h_y, uint32_t N, uint32_t K, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_y; (void)N; (void)K; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_gemv_f16(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b,
                                              uint64_t h_y, uint32_t N, uint32_t K, bool trans_b) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_y; (void)N; (void)K; (void)trans_b;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_q8_0_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w,
                                               uint64_t h_s, uint64_t h_y, uint32_t N, uint32_t K) {
    (void)ctx; (void)h_a; (void)h_w; (void)h_s; (void)h_y; (void)N; (void)K;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_q4_g32_gemv(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_w,
                                                 uint64_t h_s, uint64_t h_y, uint32_t N,
                                                 uint32_t K, uint32_t group_size) {
    (void)ctx; (void)h_a; (void)h_w; (void)h_s; (void)h_y;
    (void)N; (void)K; (void)group_size;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_rmsnorm_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_w,
                                                 uint64_t h_y, uint32_t rows, uint32_t D,
                                                 float eps) {
    (void)ctx; (void)h_x; (void)h_w; (void)h_y; (void)rows; (void)D; (void)eps;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_rope_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos,
                                              uint64_t h_sin, uint64_t h_y, uint32_t rows,
                                              uint32_t S, uint32_t D, bool bwd) {
    (void)ctx; (void)h_x; (void)h_cos; (void)h_sin; (void)h_y;
    (void)rows; (void)S; (void)D; (void)bwd;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_softmax_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y,
                                                 uint32_t rows, uint32_t D) {
    (void)ctx; (void)h_x; (void)h_y; (void)rows; (void)D;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_causal_sdpa_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k,
                                                     uint64_t h_v, uint64_t h_o,
                                                     uint32_t B, uint32_t H, uint32_t H_kv,
                                                     uint32_t Sq, uint32_t Sk, uint32_t D,
                                                     float scale, bool causal) {
    (void)ctx; (void)h_q; (void)h_k; (void)h_v; (void)h_o;
    (void)B; (void)H; (void)H_kv; (void)Sq; (void)Sk; (void)D;
    (void)scale; (void)causal;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_swiglu_f32(RtMetalCtx *ctx, uint64_t h_gate, uint64_t h_up,
                                                uint64_t h_out, uint32_t n) {
    (void)ctx; (void)h_gate; (void)h_up; (void)h_out; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

#endif /* defined(__APPLE__) || defined(RT_METAL_NO_INLINE_STUBS) */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_METAL_OPS_H */
