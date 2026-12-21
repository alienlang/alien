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

/* Embedded Metal Shading Language (MSL) library generated from Pure Alien
 * (ext/ml/kernels/emit_metal_msl.aln via ext/ml/kernels/emit_ml_ptx.aln --only metal-msl).
 * Compiled on macOS with fastMathEnabled = NO for strict IEEE-754 parity; the
 * simdgroup_matrix section is dropped by defining ALIEN_NO_SIMDGROUP_MATRIX. */
#if !defined(ALIEN_ML_NO_GEN_MSL) && defined(ALIEN_ML_HAVE_GENERATED_MSL)
#define RT_METAL_HAVE_GENERATED_MSL 1
#include "rt_metal_msl_gen.h"
#elif !defined(ALIEN_ML_NO_GEN_MSL) && defined(__has_include)
#if __has_include("build/rt_metal_msl_gen.h")
#define RT_METAL_HAVE_GENERATED_MSL 1
#include "build/rt_metal_msl_gen.h"
#else
#define RT_METAL_HAVE_GENERATED_MSL 0
static inline const char *rt_metal_msl_source(void) { return ""; }
#endif
#else
#define RT_METAL_HAVE_GENERATED_MSL 0
static inline const char *rt_metal_msl_source(void) { return ""; }
#endif

/* SDPA launches 128-thread threadgroups serving 4 / split query rows of one (batch, kv head),
 * each row split over `split` simdgroups that walk interleaved key tiles. Prefill-sized work keeps
 * split = 1 (4 rows per TG, maximal K/V reuse); decode-sized work (few rows, long Sk) spreads each
 * row over 2 or 4 simdgroups so at least RT_METAL_SDPA_MIN_TGS threadgroups' worth of simdgroups
 * stay busy. rows_per_kv = (H / H_kv) * Sq, bh_kv = B * H_kv. */
#define RT_METAL_SDPA_MIN_TGS 160u

static inline uint32_t rt_metal_sdpa_auto_split(uint64_t rows_per_kv, uint64_t bh_kv) {
    if (((rows_per_kv + 3u) / 4u) * bh_kv >= RT_METAL_SDPA_MIN_TGS) return 1u;
    if (((rows_per_kv + 1u) / 2u) * bh_kv >= RT_METAL_SDPA_MIN_TGS) return 2u;
    return 4u;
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
 * Every extent must be <= RT_METAL_MAX_DIM (RT_METAL_ERR_OVERFLOW otherwise).
 *
 * Vulkan parity (rt_vulkan_ops.h): rt_vulkan_embed_f32 / rt_vulkan_q4_g32_gemv / rt_vulkan_sdpa_f32 use the
 * same layouts, id kinds (RtVulkanIdKind == RtMetalIdKind), mask, empty-row and NaN rules and the same
 * status order (bad handle, then no-op dims, then shape checks), with two documented differences:
 *   - Vulkan q4_g32 / sdpa reject an output aliasing an input at the op level (INVALID_ARG, even for
 *     no-op dims); Metal leaves that to the MTL_* verb layer (rt_mtl_distinct). Both embed ops reject
 *     out == table / ids after the T == 0 / D == 0 no-op.
 *   - Vulkan caps every shader-indexed extent at 2^31 - 1 elements (V * D, N * K / 2, B * H * Sq * D,
 *     B * H_kv * Sk_cap * D); Metal caps each dimension at RT_METAL_MAX_DIM with 64-bit byte sizes. */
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
/* Forces the SDPA key split (simdgroups per query row: 1, 2 or 4; 0 restores the automatic
 * rt_metal_sdpa_auto_split choice). Every split computes the same softmax; tests sweep them. */
RtMetalStatus rt_metal_set_sdpa_split(RtMetalCtx *ctx, uint32_t split);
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
static inline void rt_metal_destroy(RtMetalCtx *c) { (void)c; }
static inline RtMetalStatus rt_metal_info(const RtMetalCtx *c, RtMetalInfo *o) { (void)c; if (o) memset(o, 0, sizeof(*o)); return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_sync(RtMetalCtx *c) { (void)c; return RT_METAL_ERR_UNAVAILABLE; }
static inline const char *rt_metal_last_error(const RtMetalCtx *c) { (void)c; return "Metal unavailable on non-Apple platform"; }
static inline uint64_t rt_metal_active_handles(const RtMetalCtx *c) { (void)c; return 0; }
static inline RtMetalStatus rt_metal_alloc(RtMetalCtx *c, size_t n, uint64_t *o) { (void)c; (void)n; if (o) *o = 0; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_free(RtMetalCtx *c, uint64_t h) { (void)c; (void)h; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_upload(RtMetalCtx *c, uint64_t h, const void *s, size_t n) { (void)c; (void)h; (void)s; (void)n; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_download(RtMetalCtx *c, uint64_t h, void *d, size_t n) { (void)c; (void)h; (void)d; (void)n; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_pool_trim(RtMetalCtx *c) { (void)c; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_gemm_f32(RtMetalCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t M, uint32_t N, uint32_t K, bool ta, bool tb) { (void)c; (void)a; (void)b; (void)o; (void)M; (void)N; (void)K; (void)ta; (void)tb; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_gemm_f16(RtMetalCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t M, uint32_t N, uint32_t K, bool ta, bool tb) { (void)c; (void)a; (void)b; (void)o; (void)M; (void)N; (void)K; (void)ta; (void)tb; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_gemv_f32(RtMetalCtx *c, uint64_t a, uint64_t b, uint64_t y, uint32_t N, uint32_t K, bool tb) { (void)c; (void)a; (void)b; (void)y; (void)N; (void)K; (void)tb; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_gemv_f16(RtMetalCtx *c, uint64_t a, uint64_t b, uint64_t y, uint32_t N, uint32_t K, bool tb) { (void)c; (void)a; (void)b; (void)y; (void)N; (void)K; (void)tb; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_q8_0_gemv(RtMetalCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t N, uint32_t K) { (void)c; (void)a; (void)w; (void)s; (void)y; (void)N; (void)K; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_q4_g32_gemv(RtMetalCtx *c, uint64_t a, uint64_t w, uint64_t s, uint64_t y, uint32_t N, uint32_t K, uint32_t g) { (void)c; (void)a; (void)w; (void)s; (void)y; (void)N; (void)K; (void)g; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_rmsnorm_f32(RtMetalCtx *c, uint64_t x, uint64_t w, uint64_t y, uint32_t r, uint32_t D, float e) { (void)c; (void)x; (void)w; (void)y; (void)r; (void)D; (void)e; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_rope_f32(RtMetalCtx *c, uint64_t x, uint64_t cs, uint64_t sn, uint64_t y, uint32_t r, uint32_t S, uint32_t D, bool b) { (void)c; (void)x; (void)cs; (void)sn; (void)y; (void)r; (void)S; (void)D; (void)b; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_softmax_f32(RtMetalCtx *c, uint64_t x, uint64_t y, uint32_t r, uint32_t D) { (void)c; (void)x; (void)y; (void)r; (void)D; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_causal_sdpa_f32(RtMetalCtx *c, uint64_t q, uint64_t k, uint64_t v, uint64_t o, uint32_t B, uint32_t H, uint32_t Hk, uint32_t Sq, uint32_t Sk, uint32_t D, float sc, bool cs) { (void)c; (void)q; (void)k; (void)v; (void)o; (void)B; (void)H; (void)Hk; (void)Sq; (void)Sk; (void)D; (void)sc; (void)cs; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_swiglu_f32(RtMetalCtx *c, uint64_t g, uint64_t u, uint64_t o, uint32_t n) { (void)c; (void)g; (void)u; (void)o; (void)n; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_rope_ex_f32(RtMetalCtx *c, uint64_t x, uint64_t cs, uint64_t sn, uint64_t y, uint32_t r, uint32_t S, uint32_t D, uint32_t po, bool b) { (void)c; (void)x; (void)cs; (void)sn; (void)y; (void)r; (void)S; (void)D; (void)po; (void)b; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_sdpa_strided_f32(RtMetalCtx *c, uint64_t q, uint64_t k, uint64_t v, uint64_t o, uint32_t B, uint32_t H, uint32_t Hk, uint32_t Sq, uint32_t Sk, uint32_t Skc, uint32_t D, float sc, bool cs) { (void)c; (void)q; (void)k; (void)v; (void)o; (void)B; (void)H; (void)Hk; (void)Sq; (void)Sk; (void)Skc; (void)D; (void)sc; (void)cs; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_add_f32(RtMetalCtx *c, uint64_t a, uint64_t b, uint64_t o, uint32_t n) { (void)c; (void)a; (void)b; (void)o; (void)n; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_embed_f32(RtMetalCtx *c, uint64_t t, uint64_t id, uint64_t o, uint32_t T, uint32_t D, uint32_t V, RtMetalIdKind k) { (void)c; (void)t; (void)id; (void)o; (void)T; (void)D; (void)V; (void)k; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_cast_f32_to_f16(RtMetalCtx *c, uint64_t x, uint64_t y, uint32_t n) { (void)c; (void)x; (void)y; (void)n; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_cast_f16_to_f32(RtMetalCtx *c, uint64_t x, uint64_t y, uint32_t n) { (void)c; (void)x; (void)y; (void)n; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_copy_strided_f32(RtMetalCtx *c, uint64_t s, uint64_t d, const RtMetalCopy3D *cp) { (void)c; (void)s; (void)d; (void)cp; return RT_METAL_ERR_UNAVAILABLE; }
static inline RtMetalStatus rt_metal_set_simdgroup(RtMetalCtx *c, bool e) { (void)c; (void)e; return RT_METAL_ERR_UNAVAILABLE; }
static inline bool rt_metal_simdgroup_active(const RtMetalCtx *c) { (void)c; return false; }
static inline RtMetalStatus rt_metal_set_sdpa_split(RtMetalCtx *c, uint32_t s) { (void)c; (void)s; return RT_METAL_ERR_UNAVAILABLE; }
static inline void *rt_metal_buffer_contents(RtMetalCtx *c, uint64_t h, size_t *o) { (void)c; (void)h; if (o) *o = 0; return NULL; }
#endif /* defined(__APPLE__) || defined(RT_METAL_NO_INLINE_STUBS) */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_ML_RT_METAL_OPS_H */
