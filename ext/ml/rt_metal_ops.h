#ifndef ALIEN_ML_RT_METAL_OPS_H
#define ALIEN_ML_RT_METAL_OPS_H

/* -------------------------------------------------------------------------
 * Apple Silicon Metal GPU backend C11 interface and embedded MSL shaders for
 * Alien-ML inference: FP32/FP16 GEMM (simdgroup_matrix 64x64 tiles with an
 * exact 16x16 scalar fallback), GEMV, Q8_0/Q4_G32 dequant-GEMV, RMSNorm,
 * RoPE, Softmax, strided-KV causal GQA SDPA, SwiGLU, residual add, token
 * embedding, FP32<->FP16 casts and 3D strided copies (KV-cache append and
 * head permutes), enough for a zero-host-roundtrip Transformer decode.
 *
 * Integration: ext/ml/rt_metal_dispatch.h wires this API into the
 * alien_ml_rt.c daemon (`--device metal`), see that header for the verbs.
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
    bool simdgroup_matrix;   /* simdgroup_matrix GEMM pipelines compiled for this device */
    bool simdgroup_enabled;  /* GEMM currently routes eligible shapes to the simdgroup kernels */
} RtMetalInfo;

/* Token id element type for rt_metal_embed_f32 (little-endian; i64 ids must fit in 32 bits). */
typedef enum {
    RT_METAL_ID_U32 = 0,
    RT_METAL_ID_I32 = 1,
    RT_METAL_ID_I64 = 2
} RtMetalIdKind;

/* 3D strided f32 copy, in elements:
 *   dst[dst_off + i0*dst_s0 + i1*dst_s1 + i2] = src[src_off + i0*src_s0 + i1*src_s1 + i2]
 * for i0 < n0, i1 < n1, i2 < n2. Destination addresses must be distinct (checked). */
typedef struct {
    uint32_t n0, n1, n2;
    uint64_t src_off, src_s0, src_s1;
    uint64_t dst_off, dst_s0, dst_s1;
} RtMetalCopy3D;

/* Shader loops step 32-bit indices by up to 512 (k += 32, j += 256, d_base += 256, tile * 16);
 * keep every looped extent below UINT32_MAX - 512 so no index can wrap and loop forever. */
#define RT_METAL_MAX_DIM (UINT32_MAX - 512u)

/* Kernels 0..RT_METAL_BASE_KERNEL_COUNT-1 form the portable library; the simdgroup_matrix
 * GEMM kernels after them are optional (compiled out with ALIEN_NO_SIMDGROUP_MATRIX). */
#define RT_METAL_KERNEL_COUNT 18
#define RT_METAL_BASE_KERNEL_COUNT 16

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
        "alien_swiglu_f32",
        "alien_add_f32",
        "alien_embed_f32",
        "alien_cast_f32_to_f16",
        "alien_cast_f16_to_f32",
        "alien_copy_strided_f32",
        "alien_gemm_f32_sg",
        "alien_gemm_f16_sg"
    };
    if (idx < 0 || idx >= RT_METAL_KERNEL_COUNT) return NULL;
    return names[idx];
}

/* Single source of truth for the embedded Metal Shading Language (MSL) library.
 * Compiled on macOS with fastMathEnabled = NO for strict IEEE-754 parity; the
 * simdgroup_matrix section is dropped by defining ALIEN_NO_SIMDGROUP_MATRIX. */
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
        "    uint pos_off;\n"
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
        "    uint Sk_cap;\n"
        "};\n"
        "\n"
        "struct ElemParams {\n"
        "    uint n;\n"
        "};\n"
        "\n"
        "struct EmbedParams {\n"
        "    uint T;\n"
        "    uint D;\n"
        "    uint V;\n"
        "    uint id_kind;\n"
        "};\n"
        "\n"
        "struct CopyParams {\n"
        "    uint n0;\n"
        "    uint n1;\n"
        "    uint n2;\n"
        "    uint pad;\n"
        "    ulong src_off;\n"
        "    ulong src_s0;\n"
        "    ulong src_s1;\n"
        "    ulong dst_off;\n"
        "    ulong dst_s0;\n"
        "    ulong dst_s1;\n"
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
        "/* 8. NeoX half-split RoPE forward/backward (cos/sin row = pos_off + row % S). */\n"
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
        "    ulong base_cs = (ulong(p.pos_off) + ulong(s)) * ulong(half_d) + ulong(k);\n"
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
        "/* 10. Causal/non-causal online-softmax SDPA with GQA (1 simdgroup per (bh, qi)); K/V rows of\n"
        " * kv head j start at j * Sk_cap so a [H_kv, Sk_cap, D] KV cache is read in place. */\n"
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
        "            ulong kv_off = (ulong(bh_kv) * ulong(p.Sk_cap) + ulong(kj)) * ulong(p.D);\n"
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
        "}\n"
        "\n"
        "/* 12. Residual add: out[i] = a[i] + b[i] (out may alias a or b). */\n"
        "kernel void alien_add_f32(\n"
        "    device const float* a [[buffer(0)]],\n"
        "    device const float* b [[buffer(1)]],\n"
        "    device float*       out [[buffer(2)]],\n"
        "    constant ElemParams& p [[buffer(3)]],\n"
        "    uint gid [[thread_position_in_grid]])\n"
        "{\n"
        "    if (gid >= p.n) return;\n"
        "    out[gid] = a[gid] + b[gid];\n"
        "}\n"
        "\n"
        "/* 13. Token embedding gather: out[t, d] = table[ids[t], d]; an out-of-range id yields a zero\n"
        " * row (the host rejects such ids before dispatch). ids are u32, i32 or i64 (lo, hi words). */\n"
        "kernel void alien_embed_f32(\n"
        "    device const float* table [[buffer(0)]],\n"
        "    device const uint*  ids   [[buffer(1)]],\n"
        "    device float*       out   [[buffer(2)]],\n"
        "    constant EmbedParams& p   [[buffer(3)]],\n"
        "    uint gid [[thread_position_in_grid]])\n"
        "{\n"
        "    ulong total = ulong(p.T) * ulong(p.D);\n"
        "    if (ulong(gid) >= total) return;\n"
        "    uint t = gid / p.D;\n"
        "    uint d = gid - t * p.D;\n"
        "    uint id = 0u;\n"
        "    bool ok = false;\n"
        "    if (p.id_kind == 2u) {\n"
        "        id = ids[ulong(t) * 2ul];\n"
        "        ok = (ids[ulong(t) * 2ul + 1ul] == 0u) && (id < p.V);\n"
        "    } else if (p.id_kind == 1u) {\n"
        "        int sid = as_type<int>(ids[t]);\n"
        "        ok = (sid >= 0) && (uint(sid) < p.V);\n"
        "        id = uint(sid);\n"
        "    } else {\n"
        "        id = ids[t];\n"
        "        ok = id < p.V;\n"
        "    }\n"
        "    out[ulong(gid)] = ok ? table[ulong(id) * ulong(p.D) + ulong(d)] : 0.0f;\n"
        "}\n"
        "\n"
        "/* 14. FP32 -> IEEE binary16 cast (round to nearest even, overflow to Inf). */\n"
        "kernel void alien_cast_f32_to_f16(\n"
        "    device const float* x [[buffer(0)]],\n"
        "    device half*        y [[buffer(1)]],\n"
        "    constant ElemParams& p [[buffer(2)]],\n"
        "    uint gid [[thread_position_in_grid]])\n"
        "{\n"
        "    if (gid >= p.n) return;\n"
        "    y[gid] = half(x[gid]);\n"
        "}\n"
        "\n"
        "/* 15. IEEE binary16 -> FP32 cast (exact). */\n"
        "kernel void alien_cast_f16_to_f32(\n"
        "    device const half* x [[buffer(0)]],\n"
        "    device float*      y [[buffer(1)]],\n"
        "    constant ElemParams& p [[buffer(2)]],\n"
        "    uint gid [[thread_position_in_grid]])\n"
        "{\n"
        "    if (gid >= p.n) return;\n"
        "    y[gid] = float(x[gid]);\n"
        "}\n"
        "\n"
        "/* 16. 3D strided FP32 copy (KV-cache append, [S,H,D] <-> [H,S,D] permutes), 64-bit offsets. */\n"
        "kernel void alien_copy_strided_f32(\n"
        "    device const float* src [[buffer(0)]],\n"
        "    device float*       dst [[buffer(1)]],\n"
        "    constant CopyParams& p  [[buffer(2)]],\n"
        "    uint3 gid [[thread_position_in_grid]])\n"
        "{\n"
        "    if (gid.x >= p.n2 || gid.y >= p.n1 || gid.z >= p.n0) return;\n"
        "    ulong si = p.src_off + ulong(gid.z) * p.src_s0 + ulong(gid.y) * p.src_s1 + ulong(gid.x);\n"
        "    ulong di = p.dst_off + ulong(gid.z) * p.dst_s0 + ulong(gid.y) * p.dst_s1 + ulong(gid.x);\n"
        "    dst[di] = src[si];\n"
        "}\n"
        "\n"
        "#ifndef ALIEN_NO_SIMDGROUP_MATRIX\n"
        "#include <metal_simdgroup_matrix>\n"
        "\n"
        "/* 17/18. simdgroup_matrix GEMM: 64x64 output tile per 128-thread threadgroup, BK = 16,\n"
        " * 4 simdgroups each owning a 32x32 quadrant (4x4 simdgroup_float8x8 FP32 accumulators).\n"
        " * A/B tiles are staged (zero padded, any transpose) in padded threadgroup memory; each\n"
        " * 8x8 result goes through a per-simdgroup scratch so odd edges never write out of bounds. */\n"
        "#define ALIEN_SG_BM 64u\n"
        "#define ALIEN_SG_BN 64u\n"
        "#define ALIEN_SG_BK 16u\n"
        "#define ALIEN_SG_LDA 24u\n"
        "#define ALIEN_SG_LDB 72u\n"
        "\n"
        "template <typename T, typename OutT>\n"
        "inline void alien_sg_gemm_tile(\n"
        "    device const T* A, device const T* B, device OutT* C, constant GemmParams& p,\n"
        "    threadgroup T* As, threadgroup T* Bs, threadgroup float* Cs,\n"
        "    uint2 tgid, uint tid, uint sid, uint lane)\n"
        "{\n"
        "    uint row0 = tgid.y * ALIEN_SG_BM;\n"
        "    uint col0 = tgid.x * ALIEN_SG_BN;\n"
        "    uint sg_r = (sid >> 1) * 32u;\n"
        "    uint sg_c = (sid & 1u) * 32u;\n"
        "    simdgroup_float8x8 acc[4][4];\n"
        "    for (uint i = 0u; i < 4u; ++i) {\n"
        "        for (uint j = 0u; j < 4u; ++j) acc[i][j] = make_filled_simdgroup_matrix<float, 8, 8>(0.0f);\n"
        "    }\n"
        "    for (uint k0 = 0u; k0 < p.K; k0 += ALIEN_SG_BK) {\n"
        "        for (uint idx = tid; idx < ALIEN_SG_BM * ALIEN_SG_BK; idx += 128u) {\n"
        "            uint r = idx / ALIEN_SG_BK;\n"
        "            uint c = idx - r * ALIEN_SG_BK;\n"
        "            uint gm = row0 + r;\n"
        "            uint gk = k0 + c;\n"
        "            T v = T(0);\n"
        "            if (gm < p.M && gk < p.K) {\n"
        "                v = (p.trans_a != 0u) ? A[ulong(gk) * ulong(p.M) + ulong(gm)]\n"
        "                                      : A[ulong(gm) * ulong(p.K) + ulong(gk)];\n"
        "            }\n"
        "            As[r * ALIEN_SG_LDA + c] = v;\n"
        "        }\n"
        "        for (uint idx = tid; idx < ALIEN_SG_BK * ALIEN_SG_BN; idx += 128u) {\n"
        "            uint r = idx / ALIEN_SG_BN;\n"
        "            uint c = idx - r * ALIEN_SG_BN;\n"
        "            uint gk = k0 + r;\n"
        "            uint gn = col0 + c;\n"
        "            T v = T(0);\n"
        "            if (gk < p.K && gn < p.N) {\n"
        "                v = (p.trans_b != 0u) ? B[ulong(gn) * ulong(p.K) + ulong(gk)]\n"
        "                                      : B[ulong(gk) * ulong(p.N) + ulong(gn)];\n"
        "            }\n"
        "            Bs[r * ALIEN_SG_LDB + c] = v;\n"
        "        }\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        for (uint kk = 0u; kk < ALIEN_SG_BK; kk += 8u) {\n"
        "            simdgroup_matrix<T, 8, 8> ma[4];\n"
        "            simdgroup_matrix<T, 8, 8> mb[4];\n"
        "            for (uint i = 0u; i < 4u; ++i) {\n"
        "                simdgroup_load(ma[i], As + (sg_r + i * 8u) * ALIEN_SG_LDA + kk, ALIEN_SG_LDA);\n"
        "                simdgroup_load(mb[i], Bs + kk * ALIEN_SG_LDB + sg_c + i * 8u, ALIEN_SG_LDB);\n"
        "            }\n"
        "            for (uint i = 0u; i < 4u; ++i) {\n"
        "                for (uint j = 0u; j < 4u; ++j) {\n"
        "                    simdgroup_multiply_accumulate(acc[i][j], ma[i], mb[j], acc[i][j]);\n"
        "                }\n"
        "            }\n"
        "        }\n"
        "        threadgroup_barrier(mem_flags::mem_threadgroup);\n"
        "    }\n"
        "    threadgroup float* scratch = Cs + sid * 64u;\n"
        "    for (uint i = 0u; i < 4u; ++i) {\n"
        "        for (uint j = 0u; j < 4u; ++j) {\n"
        "            uint gr = row0 + sg_r + i * 8u;\n"
        "            uint gc = col0 + sg_c + j * 8u;\n"
        "            if (gr >= p.M || gc >= p.N) continue;\n"
        "            simdgroup_store(acc[i][j], scratch, 8u);\n"
        "            simdgroup_barrier(mem_flags::mem_threadgroup);\n"
        "            for (uint e = lane; e < 64u; e += 32u) {\n"
        "                uint rr = gr + (e >> 3);\n"
        "                uint cc = gc + (e & 7u);\n"
        "                if (rr < p.M && cc < p.N) C[ulong(rr) * ulong(p.N) + ulong(cc)] = OutT(scratch[e]);\n"
        "            }\n"
        "            simdgroup_barrier(mem_flags::mem_threadgroup);\n"
        "        }\n"
        "    }\n"
        "}\n"
        "\n"
        "/* 17. simdgroup_float8x8 FP32 GEMM (FP32 accumulation, all transposes, odd shapes). */\n"
        "kernel void alien_gemm_f32_sg(\n"
        "    device const float* A [[buffer(0)]],\n"
        "    device const float* B [[buffer(1)]],\n"
        "    device float*       C [[buffer(2)]],\n"
        "    constant GemmParams& p [[buffer(3)]],\n"
        "    uint2 tgid [[threadgroup_position_in_grid]],\n"
        "    uint tid  [[thread_index_in_threadgroup]],\n"
        "    uint sid  [[simdgroup_index_in_threadgroup]],\n"
        "    uint lane [[thread_index_in_simdgroup]])\n"
        "{\n"
        "    threadgroup float As[ALIEN_SG_BM * ALIEN_SG_LDA];\n"
        "    threadgroup float Bs[ALIEN_SG_BK * ALIEN_SG_LDB];\n"
        "    threadgroup float Cs[4u * 64u];\n"
        "    alien_sg_gemm_tile<float, float>(A, B, C, p, As, Bs, Cs, tgid, tid, sid, lane);\n"
        "}\n"
        "\n"
        "/* 18. simdgroup_half8x8 inputs x FP32 simdgroup_float8x8 accumulators, one RNE binary16 store. */\n"
        "kernel void alien_gemm_f16_sg(\n"
        "    device const half* A [[buffer(0)]],\n"
        "    device const half* B [[buffer(1)]],\n"
        "    device half*       C [[buffer(2)]],\n"
        "    constant GemmParams& p [[buffer(3)]],\n"
        "    uint2 tgid [[threadgroup_position_in_grid]],\n"
        "    uint tid  [[thread_index_in_threadgroup]],\n"
        "    uint sid  [[simdgroup_index_in_threadgroup]],\n"
        "    uint lane [[thread_index_in_simdgroup]])\n"
        "{\n"
        "    threadgroup half  As[ALIEN_SG_BM * ALIEN_SG_LDA];\n"
        "    threadgroup half  Bs[ALIEN_SG_BK * ALIEN_SG_LDB];\n"
        "    threadgroup float Cs[4u * 64u];\n"
        "    alien_sg_gemm_tile<half, half>(A, B, C, p, As, Bs, Cs, tgid, tid, sid, lane);\n"
        "}\n"
        "#endif /* ALIEN_NO_SIMDGROUP_MATRIX */\n";
    return msl;
}

/* Validates a 3D strided copy against src/dst extents (in f32 elements) with 64-bit overflow
 * checks, and requires distinct destination addresses (dst_s1 >= n2 and
 * dst_s0 >= (n1 - 1) * dst_s1 + n2 whenever that dimension has extent > 1). Shared by the Metal
 * and CPU paths so both accept and reject exactly the same copies. */
static inline RtMetalStatus rt_metal_copy3d_check(const RtMetalCopy3D *c, uint64_t src_elems,
                                                  uint64_t dst_elems) {
    if (!c) return RT_METAL_ERR_INVALID_ARG;
    if (c->n0 == 0u || c->n1 == 0u || c->n2 == 0u) return RT_METAL_OK;
    if (c->n0 > RT_METAL_MAX_DIM || c->n1 > RT_METAL_MAX_DIM || c->n2 > RT_METAL_MAX_DIM) {
        return RT_METAL_ERR_OVERFLOW;
    }
    uint64_t a = 0, b = 0, last = 0;
    if (__builtin_mul_overflow((uint64_t)(c->n0 - 1u), c->src_s0, &a) ||
        __builtin_mul_overflow((uint64_t)(c->n1 - 1u), c->src_s1, &b) ||
        __builtin_add_overflow(c->src_off, a, &last) || __builtin_add_overflow(last, b, &last) ||
        __builtin_add_overflow(last, (uint64_t)(c->n2 - 1u), &last)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (last >= src_elems) return RT_METAL_ERR_INVALID_ARG;
    if (__builtin_mul_overflow((uint64_t)(c->n0 - 1u), c->dst_s0, &a) ||
        __builtin_mul_overflow((uint64_t)(c->n1 - 1u), c->dst_s1, &b) ||
        __builtin_add_overflow(c->dst_off, a, &last) || __builtin_add_overflow(last, b, &last) ||
        __builtin_add_overflow(last, (uint64_t)(c->n2 - 1u), &last)) {
        return RT_METAL_ERR_OVERFLOW;
    }
    if (last >= dst_elems) return RT_METAL_ERR_INVALID_ARG;
    if (c->n1 > 1u && c->dst_s1 < (uint64_t)c->n2) return RT_METAL_ERR_INVALID_ARG;
    if (c->n0 > 1u && c->dst_s0 < b + (uint64_t)c->n2) return RT_METAL_ERR_INVALID_ARG;
    return RT_METAL_OK;
}

/* Returns true iff every one of the T little-endian token ids is in [0, V). */
static inline bool rt_metal_embed_ids_ok(const void *ids, uint32_t T, uint32_t V, RtMetalIdKind kind) {
    const uint8_t *p = (const uint8_t *)ids;
    for (uint32_t t = 0; t < T; ++t) {
        if (kind == RT_METAL_ID_I64) {
            int64_t v;
            memcpy(&v, p + (size_t)t * 8u, sizeof(v));
            if (v < 0 || v >= (int64_t)V) return false;
        } else if (kind == RT_METAL_ID_I32) {
            int32_t v;
            memcpy(&v, p + (size_t)t * 4u, sizeof(v));
            if (v < 0 || (uint32_t)v >= V) return false;
        } else {
            uint32_t v;
            memcpy(&v, p + (size_t)t * 4u, sizeof(v));
            if (v >= V) return false;
        }
    }
    return true;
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
 *   add:    out[i] = a[i] + b[i]; embed: out[t, :] = table[ids[t], :] (ids checked < V on the host).
 *   cast:   f32 -> f16 (RNE, overflow to Inf) and f16 -> f32 (exact).
 *   gemm uses the simdgroup_matrix kernels when M, N, K >= 16 and they are available and enabled
 *   (rt_metal_set_simdgroup, ALIEN_METAL_NO_SIMDGROUP=1 disables at init), else the 16x16 kernels.
 * Every extent must be <= RT_METAL_MAX_DIM (RT_METAL_ERR_OVERFLOW otherwise). */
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
RtMetalStatus rt_metal_rope_ex_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos, uint64_t h_sin,
                                   uint64_t h_y, uint32_t rows, uint32_t S, uint32_t D,
                                   uint32_t pos_off, bool bwd);
RtMetalStatus rt_metal_sdpa_strided_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k, uint64_t h_v,
                                        uint64_t h_o, uint32_t B, uint32_t H, uint32_t H_kv,
                                        uint32_t Sq, uint32_t Sk, uint32_t Sk_cap, uint32_t D,
                                        float scale, bool causal);
RtMetalStatus rt_metal_add_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b, uint64_t h_out, uint32_t n);
RtMetalStatus rt_metal_embed_f32(RtMetalCtx *ctx, uint64_t h_table, uint64_t h_ids, uint64_t h_out,
                                 uint32_t T, uint32_t D, uint32_t V, RtMetalIdKind id_kind);
RtMetalStatus rt_metal_cast_f32_to_f16(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n);
RtMetalStatus rt_metal_cast_f16_to_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y, uint32_t n);
RtMetalStatus rt_metal_copy_strided_f32(RtMetalCtx *ctx, uint64_t h_src, uint64_t h_dst,
                                        const RtMetalCopy3D *c);
RtMetalStatus rt_metal_set_simdgroup(RtMetalCtx *ctx, bool enable);
bool rt_metal_simdgroup_active(const RtMetalCtx *ctx);
/* CPU-visible base address of a shared-storage buffer (NULL for a bad handle). Contents are only
 * coherent between synchronous ops, which every compute call above is. */
void *rt_metal_buffer_contents(RtMetalCtx *ctx, uint64_t handle, size_t *out_logical_bytes);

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

static inline RtMetalStatus rt_metal_rope_ex_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_cos,
                                                 uint64_t h_sin, uint64_t h_y, uint32_t rows,
                                                 uint32_t S, uint32_t D, uint32_t pos_off, bool bwd) {
    (void)ctx; (void)h_x; (void)h_cos; (void)h_sin; (void)h_y;
    (void)rows; (void)S; (void)D; (void)pos_off; (void)bwd;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_sdpa_strided_f32(RtMetalCtx *ctx, uint64_t h_q, uint64_t h_k,
                                                      uint64_t h_v, uint64_t h_o,
                                                      uint32_t B, uint32_t H, uint32_t H_kv,
                                                      uint32_t Sq, uint32_t Sk, uint32_t Sk_cap,
                                                      uint32_t D, float scale, bool causal) {
    (void)ctx; (void)h_q; (void)h_k; (void)h_v; (void)h_o; (void)B; (void)H; (void)H_kv;
    (void)Sq; (void)Sk; (void)Sk_cap; (void)D; (void)scale; (void)causal;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_add_f32(RtMetalCtx *ctx, uint64_t h_a, uint64_t h_b,
                                             uint64_t h_out, uint32_t n) {
    (void)ctx; (void)h_a; (void)h_b; (void)h_out; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_embed_f32(RtMetalCtx *ctx, uint64_t h_table, uint64_t h_ids,
                                               uint64_t h_out, uint32_t T, uint32_t D, uint32_t V,
                                               RtMetalIdKind id_kind) {
    (void)ctx; (void)h_table; (void)h_ids; (void)h_out; (void)T; (void)D; (void)V; (void)id_kind;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_cast_f32_to_f16(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y,
                                                     uint32_t n) {
    (void)ctx; (void)h_x; (void)h_y; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_cast_f16_to_f32(RtMetalCtx *ctx, uint64_t h_x, uint64_t h_y,
                                                     uint32_t n) {
    (void)ctx; (void)h_x; (void)h_y; (void)n;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_copy_strided_f32(RtMetalCtx *ctx, uint64_t h_src, uint64_t h_dst,
                                                      const RtMetalCopy3D *c) {
    (void)ctx; (void)h_src; (void)h_dst; (void)c;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline RtMetalStatus rt_metal_set_simdgroup(RtMetalCtx *ctx, bool enable) {
    (void)ctx; (void)enable;
    return RT_METAL_ERR_UNAVAILABLE;
}

static inline bool rt_metal_simdgroup_active(const RtMetalCtx *ctx) {
    (void)ctx;
    return false;
}

static inline void *rt_metal_buffer_contents(RtMetalCtx *ctx, uint64_t handle, size_t *out_logical_bytes) {
    (void)ctx; (void)handle;
    if (out_logical_bytes) *out_logical_bytes = 0;
    return NULL;
}

#endif /* defined(__APPLE__) || defined(RT_METAL_NO_INLINE_STUBS) */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_METAL_OPS_H */
