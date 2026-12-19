#ifndef AS_TP_HELPERS_CUH
#define AS_TP_HELPERS_CUH

#include "alien_serve_cuda.h"

#include <cuda_runtime.h>

#ifdef AS_MOCK_CUDA_RUNTIME_H
#include <cstring>
/* CPU-only host-test compatibility shims when compiled against tests/ml/mock_cuda/cuda_runtime.h.
 * Never active under real NVCC CUDA compilation. */
enum {
    cudaHostAllocPortable = 1,
    cudaHostAllocMapped = 2,
    cudaErrorPeerAccessAlreadyEnabled = 704
};
struct cudaDeviceProp {
    int multiProcessorCount;
    int major;
    int minor;
    int concurrentKernels;
    char name[256];
};
struct cudaFuncAttributes {
    size_t sharedSizeBytes;
    size_t constSizeBytes;
    size_t localSizeBytes;
    int maxThreadsPerBlock;
    int numRegs;
};
static inline cudaError_t cudaGetDeviceCount(int* count) { if (count) *count = 1; return cudaSuccess; }
static inline cudaError_t cudaSetDevice(int dev) { return (dev == 0) ? cudaSuccess : cudaErrorInvalidValue; }
static inline cudaError_t cudaGetDeviceProperties(cudaDeviceProp* prop, int dev) {
    if (!prop || dev != 0) return cudaErrorInvalidValue;
    memset(prop, 0, sizeof(*prop));
    prop->multiProcessorCount = 108;
    prop->major = 8;
    prop->minor = 0;
    prop->concurrentKernels = 1;
    return cudaSuccess;
}
static inline cudaError_t cudaDeviceCanAccessPeer(int* canAccess, int d, int p) {
    if (canAccess) *canAccess = (d != p) ? 1 : 0;
    return cudaSuccess;
}
static inline cudaError_t cudaDeviceEnablePeerAccess(int, unsigned int) { return cudaSuccess; }
static inline cudaError_t cudaDeviceDisablePeerAccess(int) { return cudaSuccess; }
static inline cudaError_t cudaDeviceSynchronize(void) { return cudaSuccess; }
static inline cudaError_t cudaStreamCreate(cudaStream_t* pStream) { return cudaStreamCreateWithFlags(pStream, 0); }
static inline cudaError_t cudaStreamWaitEvent(cudaStream_t, cudaEvent_t, unsigned int) { return cudaSuccess; }
template <typename T>
static inline cudaError_t cudaHostGetDevicePointer(T** pDev, void* pHost, unsigned int) {
    if (pDev) *pDev = reinterpret_cast<T*>(pHost);
    return cudaSuccess;
}
static inline cudaError_t cudaMemcpy2DAsync(
    void* dst, size_t dpitch, const void* src, size_t spitch, size_t width, size_t height,
    enum cudaMemcpyKind, cudaStream_t) {
    if (dst && src && width > 0 && height > 0) {
        for (size_t r = 0; r < height; ++r) {
            memcpy((char*)dst + r * dpitch, (const char*)src + r * spitch, width);
        }
    }
    return cudaSuccess;
}
template <typename T>
static inline cudaError_t cudaFuncGetAttributes(cudaFuncAttributes* attr, T*) {
    if (attr) memset(attr, 0, sizeof(*attr));
    return cudaSuccess;
}
template <typename T>
static inline cudaError_t cudaOccupancyMaxActiveBlocksPerMultiprocessor(int* numBlocks, T*, int, size_t) {
    if (numBlocks) *numBlocks = 4;
    return cudaSuccess;
}
__device__ unsigned int __float_as_uint(float x);
__device__ int atomicAdd(int* address, int val);
__device__ unsigned int atomicAdd(unsigned int* address, unsigned int val);
__device__ float ceilf(float x);
__device__ float __fadd_rn(float a, float b);
__device__ float __fmul_rn(float a, float b);
__device__ float __fdiv_rn(float a, float b);
__device__ float __fsqrt_rn(float a);
__device__ unsigned int atomicExch(unsigned int* address, unsigned int val);
__device__ int atomicExch(int* address, int val);
__device__ float __shfl_down_sync(unsigned int mask, float var, unsigned int delta, int width = 32);
__device__ int __shfl_down_sync(unsigned int mask, int var, unsigned int delta, int width = 32);
__device__ unsigned int __shfl_down_sync(unsigned int mask, unsigned int var, unsigned int delta, int width = 32);
__device__ int __any_sync(unsigned int mask, int predicate);
__device__ unsigned int __ballot_sync(unsigned int mask, int predicate);
#endif /* AS_MOCK_CUDA_RUNTIME_H */

#include <algorithm>
#include <atomic>
#include <climits>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <limits>
#include <thread>
#include <vector>

#ifndef AS_HEAD_DIM
#define AS_HEAD_DIM 128
#endif

/* ============================================================================
 * AlienServe-Scale Runtime Validation, Staging Slab Planner,
 * Host Block-Table Overlay Validator, and Bounded Deadline Polling Helpers
 *
 * Header-only C++17 / CUDA helper included directly by alien_serve_cuda.cu.
 * Matches docs/ALIEN-SERVE-SCALE-DESIGN.md (v6) and Lean 4 formal invariants
 * in bench/verify/serve_scale/{TpShardArenaProofs,TpCollectiveProtocolProofs}.lean.
 * ============================================================================ */

static constexpr int32_t  AS_UNMAPPED_BLOCK           = -1;
static constexpr uint64_t AS_SLAB_ALIGN_BYTES         = 256ULL;
static constexpr uint64_t AS_FLAG_STRIDE_BYTES        = 64ULL;
static constexpr int32_t  AS_TP_DEFAULT_AR_CUTOFF     = 102400;  /* Wave 2A measured crossover: P2PFused wins B<=8, PeerDMA single wins B>=12 (Qwen3-32B BF16 & AWQ, H=5120) */
static constexpr int32_t  AS_TP_DEFAULT_TIMEOUT_MS    = 5000;
static constexpr int32_t  AS_TP_MIN_TIMEOUT_MS        = 50;
static constexpr int32_t  AS_TP_MAX_TIMEOUT_MS        = 600000;
static constexpr int32_t  AS_TP_MIN_HOST_DEADLINE_MS  = 50;
static constexpr int32_t  AS_TP_MAX_HOST_DEADLINE_MS  = 3600000;
static constexpr int32_t  AS_TP_DEFAULT_HOST_FLOOR_MS = 30000;
static constexpr int32_t  AS_TP_HOST_DEADLINE_PAD_MS  = 500;

/* Non-ABI per-step metadata copied H2D alongside d_desc[slot] */
#ifndef AS_TP_STEP_META_DEFINED
#define AS_TP_STEP_META_DEFINED
struct AsTpStepMeta {
    uint64_t step_gen;
    uint64_t expected_prev_gen;
    int32_t  prev_num_outputs;
    uint32_t _pad;
};
#endif

/* Pipeline slot lifecycle state (matches TpCollectiveProtocolProofs.lean;
 * AS_SLOT_LAUNCHING is an internal pre-ev_done transitional state that transitions
 * to AS_SLOT_IN_FLIGHT strictly AFTER cudaEventRecord(ev_done[slot]) on all ranks). */
enum AsSlotState : int32_t {
    AS_SLOT_IDLE      = 0,
    AS_SLOT_IN_FLIGHT = 1,
    AS_SLOT_DONE      = 2,
    AS_SLOT_ABORTED   = 3,
    AS_SLOT_LAUNCHING = 4
};

/* ============================================================================
 * 1. Checked uint64_t Arithmetic & Contiguous Staging Slab Planner (`packSlab`)
 *    Matches TpShardArenaProofs.lean `tp_staging_arena_disjoint_u64`.
 * ============================================================================ */

static inline bool as_checked_mul_u64(uint64_t a, uint64_t b, uint64_t* out) {
    if (!out) return false;
    if (a == 0 || b == 0) {
        *out = 0;
        return true;
    }
    if (a > UINT64_MAX / b) return false;
    *out = a * b;
    return true;
}

static inline bool as_checked_add_u64(uint64_t a, uint64_t b, uint64_t* out) {
    if (!out) return false;
    if (a > UINT64_MAX - b) return false;
    *out = a + b;
    return true;
}

/* Aligns `x` up to a multiple of `align`, enforcing `x + (align - 1) < UINT64_MAX`
 * (for align == 256, strictly checks `x + 255 < UINT64_MAX`). */
static inline bool as_align_up_u64(uint64_t x, uint64_t align, uint64_t* out) {
    if (!out || align == 0) return false;
    const uint64_t rem = align - 1ULL;
    if (rem > 0) {
        /* Strict `x + rem < UINT64_MAX` (prevents wrap and satisfies Lean U64_LIMIT) */
        if (x >= UINT64_MAX - rem) return false;
    }
    const uint64_t bumped = x + rem;
    *out = (bumped / align) * align;
    return true;
}

/* Generic 256-byte-aligned bump planner matching Lean `packSlab 0 sizes`. */
static inline bool as_pack_slab_u64(
    const uint64_t* sizes,
    size_t          count,
    uint64_t*       out_offsets,
    uint64_t*       out_total
) {
    if (!out_total || (count > 0 && (!sizes || !out_offsets))) return false;
    uint64_t cursor = 0;
    for (size_t i = 0; i < count; ++i) {
        uint64_t base = 0;
        if (!as_align_up_u64(cursor, AS_SLAB_ALIGN_BYTES, &base)) return false;
        uint64_t end_off = 0;
        if (!as_checked_add_u64(base, sizes[i], &end_off)) return false;
        out_offsets[i] = base;
        cursor = end_off;
    }
    /* Final safety invariant: total + 255 < UINT64_MAX */
    if (cursor >= UINT64_MAX - (AS_SLAB_ALIGN_BYTES - 1ULL)) return false;
    *out_total = cursor;
    return true;
}

struct AsCommSlabPlan {
    int32_t  tp_size;
    int32_t  hidden_size;
    int32_t  max_m_eff;
    int32_t  max_fused_rows;
    uint64_t flag_stride_bytes;

    /* Byte offsets inside contiguous per-rank d_comm_slab */
    uint64_t p2p_stage_off;
    uint64_t proj_o_off;
    uint64_t proj_d_off;
    uint64_t dma_recv_o_off;
    uint64_t dma_recv_d_off;
    uint64_t fused_flags_off;
    uint64_t dma_flags_off;

    /* Exact byte lengths of each sub-region */
    uint64_t p2p_stage_bytes;
    uint64_t proj_o_bytes;
    uint64_t proj_d_bytes;
    uint64_t dma_recv_o_bytes;
    uint64_t dma_recv_d_bytes;
    uint64_t fused_flags_bytes;
    uint64_t dma_flags_bytes;

    /* Total contiguous slab allocation size in bytes */
    uint64_t total_bytes;
};

/* Plans the contiguous 256B-aligned per-rank collective staging slab:
 *   0: p2p_stage[2][tp][max_fused_rows][H]        (BF16, 2B/elem)
 *   1: d_proj_o[max_M_eff][H]                     (BF16, 2B/elem)
 *   2: d_proj_d[max_M_eff][H]                     (BF16, 2B/elem)
 *   3: dma_recv_o[tp - 1][max_M_eff][H]           (BF16, remote-only!)
 *   4: dma_recv_d[tp - 1][max_M_eff][H]           (BF16, remote-only!)
 *   5: d_fused_flags[2][tp][max_fused_rows]       (64B-padded uint32_t)
 *   6: d_dma_flags[2][2][tp - 1]                  (64B-padded uint32_t)
 * At tp=2, H=5120, max_M_eff=4096, max_fused_rows=64: total_bytes == 170410240 (162.515869 MiB). */
static inline bool as_plan_comm_slab(
    int32_t         tp_size,
    int32_t         hidden_size,
    int32_t         max_m_eff,
    int32_t         max_fused_rows,
    AsCommSlabPlan* out
) {
    if (!out) return false;
    if (tp_size <= 0 || tp_size > AS_TP_MAX_RANKS) return false;
    if (hidden_size <= 0 || max_m_eff <= 0 || max_fused_rows <= 0) return false;

    const uint64_t tp_u      = (uint64_t)tp_size;
    const uint64_t remote_u  = (uint64_t)(tp_size - 1);
    const uint64_t h_u       = (uint64_t)hidden_size;
    const uint64_t meff_u    = (uint64_t)max_m_eff;
    const uint64_t fused_u   = (uint64_t)max_fused_rows;
    const uint64_t bf16_b    = 2ULL;

    uint64_t row_bytes = 0;
    if (!as_checked_mul_u64(h_u, bf16_b, &row_bytes)) return false;

    uint64_t p2p_rows = 0, p2p_ranks_rows = 0, p2p_bytes = 0;
    if (!as_checked_mul_u64(2ULL, tp_u, &p2p_ranks_rows)) return false;
    if (!as_checked_mul_u64(p2p_ranks_rows, fused_u, &p2p_rows)) return false;
    if (!as_checked_mul_u64(p2p_rows, row_bytes, &p2p_bytes)) return false;

    uint64_t proj_bytes = 0;
    if (!as_checked_mul_u64(meff_u, row_bytes, &proj_bytes)) return false;

    uint64_t dma_recv_bytes = 0;
    if (!as_checked_mul_u64(remote_u, proj_bytes, &dma_recv_bytes)) return false;

    uint64_t fused_flag_entries = 0, fused_flags_bytes = 0;
    if (!as_checked_mul_u64(p2p_ranks_rows, fused_u, &fused_flag_entries)) return false;
    if (!as_checked_mul_u64(fused_flag_entries, AS_FLAG_STRIDE_BYTES, &fused_flags_bytes)) return false;

    uint64_t dma_flag_entries = 0, dma_flags_bytes = 0;
    if (!as_checked_mul_u64(4ULL, remote_u, &dma_flag_entries)) return false;
    if (!as_checked_mul_u64(dma_flag_entries, AS_FLAG_STRIDE_BYTES, &dma_flags_bytes)) return false;

    const uint64_t sizes[7] = {
        p2p_bytes,
        proj_bytes,
        proj_bytes,
        dma_recv_bytes,
        dma_recv_bytes,
        fused_flags_bytes,
        dma_flags_bytes
    };
    uint64_t offs[7] = {0, 0, 0, 0, 0, 0, 0};
    uint64_t total = 0;
    if (!as_pack_slab_u64(sizes, 7, offs, &total)) return false;

    out->tp_size           = tp_size;
    out->hidden_size       = hidden_size;
    out->max_m_eff         = max_m_eff;
    out->max_fused_rows    = max_fused_rows;
    out->flag_stride_bytes = AS_FLAG_STRIDE_BYTES;

    out->p2p_stage_off     = offs[0];
    out->proj_o_off        = offs[1];
    out->proj_d_off        = offs[2];
    out->dma_recv_o_off    = offs[3];
    out->dma_recv_d_off    = offs[4];
    out->fused_flags_off   = offs[5];
    out->dma_flags_off     = offs[6];

    out->p2p_stage_bytes   = sizes[0];
    out->proj_o_bytes      = sizes[1];
    out->proj_d_bytes      = sizes[2];
    out->dma_recv_o_bytes  = sizes[3];
    out->dma_recv_d_bytes  = sizes[4];
    out->fused_flags_bytes = sizes[5];
    out->dma_flags_bytes   = sizes[6];

    out->total_bytes       = total;
    return true;
}

/* Checked per-rank KV cache block budget helper matching Section 3.1. */
static inline bool as_compute_kv_block_budget_u64(
    const uint64_t* free_bytes_per_rank,
    const uint64_t* total_bytes_per_rank,
    int32_t         tp_size,
    float           gpu_mem_util,
    int32_t         num_layers,
    int32_t         kv_heads_local,
    int32_t         max_kv_blocks,
    int32_t*        out_n_blocks,
    uint64_t*       out_bytes_per_block_per_rank
) {
    if (!free_bytes_per_rank || !total_bytes_per_rank || !out_n_blocks) return false;
    if (tp_size <= 0 || tp_size > AS_TP_MAX_RANKS) return false;
    if (!std::isfinite(gpu_mem_util) || gpu_mem_util <= 0.0f || gpu_mem_util > 1.0f) return false;
    if (num_layers <= 0 || kv_heads_local <= 0 || max_kv_blocks < 0) return false;

    uint64_t bpb = 0;
    uint64_t tmp = 0;
    /* num_layers * 2 (K+V) * kv_heads_local * AS_BLOCK_SIZE * AS_HEAD_DIM * 2 (BF16) */
    if (!as_checked_mul_u64((uint64_t)num_layers, 2ULL, &tmp)) return false;
    if (!as_checked_mul_u64(tmp, (uint64_t)kv_heads_local, &tmp)) return false;
    if (!as_checked_mul_u64(tmp, (uint64_t)AS_BLOCK_SIZE, &tmp)) return false;
    if (!as_checked_mul_u64(tmp, (uint64_t)AS_HEAD_DIM, &tmp)) return false;
    if (!as_checked_mul_u64(tmp, 2ULL, &bpb) || bpb == 0) return false;

    const double frac_rem = 1.0 - (double)gpu_mem_util;
    const uint64_t graph_reserve = 512ULL << 20;
    const uint64_t max_safe_blocks = (uint64_t)(INT32_MAX / AS_BLOCK_SIZE);

    uint64_t min_blocks = max_safe_blocks;
    if (max_kv_blocks > 0 && (uint64_t)max_kv_blocks < min_blocks) {
        min_blocks = (uint64_t)max_kv_blocks;
    }

    for (int32_t r = 0; r < tp_size; ++r) {
        const uint64_t free_r  = free_bytes_per_rank[r];
        const uint64_t total_r = total_bytes_per_rank[r];
        double util_res_d = std::ceil(frac_rem * (double)total_r);
        uint64_t util_res_r = 0;
        if (!std::isfinite(util_res_d) || util_res_d < 0.0) return false;
        if (util_res_d >= (double)total_r) {
            util_res_r = total_r;
        } else {
            util_res_r = (uint64_t)util_res_d;
        }
        uint64_t reserve_r = 0;
        if (!as_checked_add_u64(util_res_r, graph_reserve, &reserve_r)) {
            reserve_r = UINT64_MAX;
        }
        uint64_t kv_budget_r = (free_r > reserve_r) ? (free_r - reserve_r) : 0ULL;
        uint64_t blocks_r = kv_budget_r / bpb;
        if (blocks_r < min_blocks) min_blocks = blocks_r;
    }

    if (min_blocks < 64ULL) return false;
    *out_n_blocks = (int32_t)min_blocks;
    if (out_bytes_per_block_per_rank) *out_bytes_per_block_per_rank = bpb;
    return true;
}

/* ============================================================================
 * 2. Collision-Free cuBLASLt Key & Strict Integer / Scalar / Config / RoPE Validation
 * ============================================================================ */

struct AsLtKey {
    int32_t M;
    int32_t N;
    int32_t K;

    bool operator==(const AsLtKey& o) const noexcept {
        return M == o.M && N == o.N && K == o.K;
    }
};

struct AsLtKeyHash {
    size_t operator()(const AsLtKey& k) const noexcept {
        uint64_t h = (uint64_t)(uint32_t)k.M;
        h = (h ^ (h >> 30)) * 0xbf58476d1ce4e5b9ULL;
        h ^= (((uint64_t)(uint32_t)k.N) << 32) | (uint64_t)(uint32_t)k.K;
        h = (h ^ (h >> 30)) * 0xbf58476d1ce4e5b9ULL;
        h = (h ^ (h >> 27)) * 0x94d049bb133111ebULL;
        return (size_t)(h ^ (h >> 31));
    }
};

/* Rejects NaN, +/-Inf, fractional doubles, and out-of-range doubles (>= 2^63 or < -2^63). */
static inline bool as_is_exact_i64(double v, int64_t* out) {
    if (!out) return false;
    if (!std::isfinite(v)) return false;
    if (std::trunc(v) != v) return false;
    /* IEEE 754 double bounds for int64_t: [-2^63, 2^63) */
    constexpr double kMinI64 = -9223372036854775808.0; /* -0x1p63, exact */
    constexpr double kMaxExcl = 9223372036854775808.0; /* +0x1p63, exact */
    if (v < kMinI64 || v >= kMaxExcl) return false;
    const int64_t iv = static_cast<int64_t>(v);
    if (static_cast<double>(iv) != v) return false;
    *out = iv;
    return true;
}

/* Strict base-10 JSON integer string parser: rejects ".", "e"/"E", "+", whitespace, overflow. */
static inline bool as_json_read_exact_i64(const char* s, size_t len, int64_t* out) {
    if (!s || !out || len == 0) return false;
    size_t i = 0;
    bool neg = false;
    if (s[0] == '-') {
        neg = true;
        i = 1;
        if (i >= len) return false;
    }
    /* Reject leading zeros like "00" or "-01" (RFC 8259 JSON integer grammar) */
    if (s[i] == '0' && i + 1 < len) return false;

    uint64_t acc = 0;
    const uint64_t limit = neg ? (static_cast<uint64_t>(INT64_MAX) + 1ULL)
                               : static_cast<uint64_t>(INT64_MAX);
    for (; i < len; ++i) {
        char c = s[i];
        if (c < '0' || c > '9') return false;
        uint64_t d = static_cast<uint64_t>(c - '0');
        if (acc > (limit - d) / 10ULL) return false;
        acc = acc * 10ULL + d;
    }
    if (neg) {
        if (acc == static_cast<uint64_t>(INT64_MAX) + 1ULL) {
            *out = INT64_MIN;
        } else {
            *out = -static_cast<int64_t>(acc);
        }
    } else {
        *out = static_cast<int64_t>(acc);
    }
    return true;
}

/* Strict JSON integer reader for mini_json::Value-compatible structs (requires exact
 * RFC 8259 integer lexical token recorded at parse time; rejects decimals, exponents, and leading zeros). */
template <typename JsonVal>
static inline bool as_json_read_exact_i64(const JsonVal& v, int64_t* out) {
    if (!out) return false;
    if (v.type != JsonVal::J_NUM || !v.is_strict_int) return false;
    *out = v.raw_i64;
    return true;
}

/* Strict JSON object field reader (fails if missing or not an exact integer). */
template <typename JsonVal>
static inline bool as_json_read_exact_i64(const JsonVal& obj, const char* key, int64_t* out) {
    if (!key || !out) return false;
    if (!obj.has(key)) return false;
    return as_json_read_exact_i64(obj[key], out);
}

/* Strict JSON object field reader with default ONLY when key is absent (fails if present & invalid). */
template <typename JsonVal>
static inline bool as_json_read_exact_i64_or_default(
    const JsonVal& obj,
    const char*    key,
    int64_t        default_val,
    int64_t*       out
) {
    if (!key || !out) return false;
    if (!obj.has(key)) {
        *out = default_val;
        return true;
    }
    return as_json_read_exact_i64(obj[key], out);
}

/* Strict env var integer parser (returns: 0 = unset/empty, 1 = parsed valid, -1 = invalid). */
static inline int32_t as_read_env_i64_strict(const char* name, int64_t* out) {
    if (!name || !out) return -1;
    const char* val = std::getenv(name);
    if (!val || val[0] == '\0') return 0;
    return as_json_read_exact_i64(val, std::strlen(val), out) ? 1 : -1;
}

/* Strict CSV device-list parser for as_ffi_create_tp ("0,1" -> {0,1}; nullptr/"" -> count 0). */
static inline bool as_parse_devices_csv(
    const char* csv,
    int32_t     max_ranks,
    int32_t*    out_ids,
    int32_t*    out_count
) {
    if (!out_ids || !out_count || max_ranks <= 0 || max_ranks > AS_TP_MAX_RANKS) return false;
    *out_count = 0;
    if (!csv || csv[0] == '\0') return true;

    const char* p = csv;
    int32_t n = 0;
    while (*p != '\0') {
        if (n >= max_ranks) return false;
        const char* start = p;
        while (*p != '\0' && *p != ',') ++p;
        const size_t tok_len = (size_t)(p - start);
        int64_t dev_i64 = -1;
        if (!as_json_read_exact_i64(start, tok_len, &dev_i64)) return false;
        if (dev_i64 < 0 || dev_i64 > (int64_t)INT32_MAX) return false;
        out_ids[n++] = (int32_t)dev_i64;
        if (*p == ',') {
            ++p;
            if (*p == '\0') return false; /* Reject trailing comma */
        }
    }
    *out_count = n;
    return true;
}

/* Validates AsTpConfig, gpu_mem_util, max_kv_blocks, visible_gpus, and resolves
 * timeout_ms (ALIEN_SERVE_TP_TIMEOUT_MS or 5000) and separate host_deadline_ms
 * (ALIEN_SERVE_TP_HOST_DEADLINE_MS or max(timeout_ms + 500, 30000)). */
static inline bool as_validate_tp_config(
    const AsTpConfig* cfg,
    float             gpu_mem_util,
    int32_t           max_kv_blocks,
    int32_t           visible_gpus,
    AsTpConfig*       out_resolved,
    int32_t*          out_host_deadline_ms
) {
    if (!out_resolved || !out_host_deadline_ms) return false;
    if (!std::isfinite(gpu_mem_util) || gpu_mem_util <= 0.0f || gpu_mem_util > 1.0f) return false;
    if (max_kv_blocks < 0) return false;
    if (visible_gpus < 1) return false;

    AsTpConfig res{};
    res.struct_size       = (uint32_t)sizeof(AsTpConfig);
    res.abi_version       = AS_TP_ABI_VERSION;
    res.tp_size           = 1;
    res.transport_mode    = AS_TP_TRANSPORT_AUTO;
    res.enable_mb_overlap = -1;
    res.num_device_ids    = 1;
    for (int32_t i = 0; i < AS_TP_MAX_RANKS; ++i) res.device_ids[i] = 0;
    res.ar_cutoff_bytes   = AS_TP_DEFAULT_AR_CUTOFF;
    res.timeout_ms        = 0;

    if (cfg != nullptr) {
        if (cfg->struct_size != (uint32_t)sizeof(AsTpConfig)) return false;
        if (cfg->abi_version != AS_TP_ABI_VERSION) return false;
        /* Strict v1 admission: tp_size in {1, 2} only */
        if (cfg->tp_size != 1 && cfg->tp_size != 2) return false;
        if (cfg->tp_size > visible_gpus) return false;
        if (cfg->transport_mode < AS_TP_TRANSPORT_AUTO || cfg->transport_mode > AS_TP_TRANSPORT_DMA) {
            return false;
        }
        if (cfg->enable_mb_overlap != -1 && cfg->enable_mb_overlap != 0 && cfg->enable_mb_overlap != 1) {
            return false;
        }
        if (cfg->num_device_ids != 0 && cfg->num_device_ids != cfg->tp_size) return false;
        if (cfg->ar_cutoff_bytes < 0) return false;
        if (cfg->timeout_ms != 0 &&
            (cfg->timeout_ms < AS_TP_MIN_TIMEOUT_MS || cfg->timeout_ms > AS_TP_MAX_TIMEOUT_MS)) {
            return false;
        }

        res.tp_size           = cfg->tp_size;
        res.transport_mode    = cfg->transport_mode;
        res.enable_mb_overlap = cfg->enable_mb_overlap;
        res.num_device_ids    = cfg->tp_size;
        res.ar_cutoff_bytes   = (cfg->ar_cutoff_bytes == 0) ? AS_TP_DEFAULT_AR_CUTOFF : cfg->ar_cutoff_bytes;
        res.timeout_ms        = cfg->timeout_ms;

        if (cfg->num_device_ids == 0) {
            for (int32_t r = 0; r < cfg->tp_size; ++r) {
                res.device_ids[r] = r;
            }
        } else {
            for (int32_t r = 0; r < cfg->tp_size; ++r) {
                const int32_t d = cfg->device_ids[r];
                if (d < 0 || d >= visible_gpus) return false;
                for (int32_t j = 0; j < r; ++j) {
                    if (res.device_ids[j] == d) return false; /* Pairwise distinct required */
                }
                res.device_ids[r] = d;
            }
        }
    }

    /* Resolve collective timeout_ms */
    if (res.timeout_ms == 0) {
        int64_t env_to = 0;
        int32_t st = as_read_env_i64_strict("ALIEN_SERVE_TP_TIMEOUT_MS", &env_to);
        if (st < 0) return false;
        if (st == 1) {
            if (env_to < AS_TP_MIN_TIMEOUT_MS || env_to > AS_TP_MAX_TIMEOUT_MS) return false;
            res.timeout_ms = (int32_t)env_to;
        } else {
            res.timeout_ms = AS_TP_DEFAULT_TIMEOUT_MS;
        }
    }

    /* Resolve separate host step deadline_ms */
    int32_t host_deadline_ms = std::max(res.timeout_ms + AS_TP_HOST_DEADLINE_PAD_MS,
                                        AS_TP_DEFAULT_HOST_FLOOR_MS);
    {
        int64_t env_hd = 0;
        int32_t st = as_read_env_i64_strict("ALIEN_SERVE_TP_HOST_DEADLINE_MS", &env_hd);
        if (st < 0) return false;
        if (st == 1) {
            if (env_hd < AS_TP_MIN_HOST_DEADLINE_MS || env_hd > AS_TP_MAX_HOST_DEADLINE_MS) return false;
            host_deadline_ms = (int32_t)env_hd;
        }
    }

    *out_resolved         = res;
    *out_host_deadline_ms = host_deadline_ms;
    return true;
}

struct AsValidatedFfiTpArgs {
    float   gpu_mem_util;
    int32_t max_kv_blocks;
    int32_t enable_graphs;
    int32_t tp_size;
    int32_t transport_mode;
    int32_t enable_mb_overlap;
};

/* Validates ALL raw int64_t FFI inputs strictly BEFORE narrowing to int32_t/float. */
static inline bool as_validate_raw_ffi_tp_args(
    int64_t               util_milli,
    int64_t               max_kv_blocks,
    int64_t               enable_graphs,
    int64_t               tp_size,
    int64_t               transport_mode,
    int64_t               enable_mb_overlap,
    AsValidatedFfiTpArgs* out
) {
    if (util_milli < 1 || util_milli > 1000) return false;
    if (max_kv_blocks < 0 || max_kv_blocks > (int64_t)INT32_MAX) return false;
    if (enable_graphs != 0 && enable_graphs != 1) return false;
    if (tp_size != 1 && tp_size != 2) return false;
    if (transport_mode < (int64_t)AS_TP_TRANSPORT_AUTO ||
        transport_mode > (int64_t)AS_TP_TRANSPORT_DMA) {
        return false;
    }
    if (enable_mb_overlap != -1 && enable_mb_overlap != 0 && enable_mb_overlap != 1) {
        return false;
    }

    if (out) {
        out->gpu_mem_util      = (float)util_milli / 1000.0f;
        out->max_kv_blocks     = (int32_t)max_kv_blocks;
        out->enable_graphs     = (int32_t)enable_graphs;
        out->tp_size           = (int32_t)tp_size;
        out->transport_mode    = (int32_t)transport_mode;
        out->enable_mb_overlap = (int32_t)enable_mb_overlap;
    }
    return true;
}

struct AsModelGeometrySpec {
    int64_t hidden_size;
    int64_t intermediate_size;
    int64_t num_hidden_layers;
    int64_t num_attention_heads;
    int64_t num_kv_heads;
    int64_t head_dim;
    int64_t vocab_size;
    int64_t max_position_emb;
    double  rms_norm_eps;
    double  rope_theta;
    bool    has_llama3_rope;
    double  rf_factor;
    double  rf_low;
    double  rf_high;
    double  rf_orig;
};

struct AsVocabShardPlan {
    int32_t tp_size;
    int32_t vocab_size;
    int32_t v_base;
    int32_t v_off[AS_TP_MAX_RANKS];
    int32_t v_local[AS_TP_MAX_RANKS];
};

/* Validates all v6 Section 3.2 geometry bounds, TP sharding divisibilities (ValidTp {1,2,4,8}),
 * VocabShardValid (v_base, v_off[r], v_local[r] > 0), finite positive rms_norm_eps & rope_theta,
 * Llama3 RoPE scaling divisors/ordering, and finite inv_freq[i] & inv_freq[i] * max_position_emb. */
static inline bool as_validate_model_geometry_and_rope(
    const AsModelGeometrySpec& spec,
    int32_t                    tp_size,
    AsVocabShardPlan*          out_vocab_plan,
    float*                     out_inv_freq /* length AS_HEAD_DIM / 2, optional */
) {
    /* ValidTp {1, 2, 4, 8} matches Lean `TpShardArenaProofs.ValidTp` */
    if (tp_size != 1 && tp_size != 2 && tp_size != 4 && tp_size != 8) return false;

    /* Bounded positive geometry (v6 Section 3.2) */
    if (spec.hidden_size < 1 || spec.hidden_size > 65536) return false;
    if (spec.intermediate_size < 1 || spec.intermediate_size > 262144) return false;
    if (spec.num_hidden_layers < 1 || spec.num_hidden_layers > 512) return false;
    if (spec.num_attention_heads < 1 || spec.num_attention_heads > 512) return false;
    if (spec.num_kv_heads < 1 || spec.num_kv_heads > 512) return false;
    if (spec.vocab_size < 1 || spec.vocab_size > 2097152) return false;
    if (spec.head_dim != AS_HEAD_DIM) return false;
    if (spec.max_position_emb < 1 || spec.max_position_emb > 1048576) return false;

    /* Exact sharding divisibility */
    if ((spec.num_attention_heads % tp_size) != 0) return false;
    if ((spec.num_kv_heads % tp_size) != 0) return false;
    if ((spec.num_attention_heads % spec.num_kv_heads) != 0) return false;
    const int64_t gqa_ratio = spec.num_attention_heads / spec.num_kv_heads;
    if (gqa_ratio < 1 || gqa_ratio > 8) return false;
    if ((spec.hidden_size % 128) != 0) return false;
    if ((spec.intermediate_size % tp_size) != 0) return false;
    if (((spec.intermediate_size / tp_size) % 128) != 0) return false;

    /* VocabShardValid (matches Lean `TpShardArenaProofs.VocabShardValid`) */
    const int64_t v_base_64 = (((spec.vocab_size / tp_size) + 15) / 16) * 16;
    if (v_base_64 <= 0) return false;
    if ((int64_t)(tp_size - 1) * v_base_64 >= spec.vocab_size) return false;

    AsVocabShardPlan vp{};
    vp.tp_size    = tp_size;
    vp.vocab_size = (int32_t)spec.vocab_size;
    vp.v_base     = (int32_t)v_base_64;
    for (int32_t r = 0; r < AS_TP_MAX_RANKS; ++r) {
        vp.v_off[r]   = 0;
        vp.v_local[r] = 0;
    }
    for (int32_t r = 0; r < tp_size; ++r) {
        const int64_t off_64 = (int64_t)r * v_base_64;
        const int64_t len_64 = (r + 1 < tp_size) ? v_base_64 : (spec.vocab_size - off_64);
        if (len_64 <= 0 || off_64 + len_64 > spec.vocab_size) return false;
        vp.v_off[r]   = (int32_t)off_64;
        vp.v_local[r] = (int32_t)len_64;
    }

    /* Finite positive rms_norm_eps & rope_theta (both double and narrowed FP32) */
    if (!std::isfinite(spec.rms_norm_eps) || spec.rms_norm_eps <= 0.0) return false;
    const float eps_f = (float)spec.rms_norm_eps;
    if (!std::isfinite(eps_f) || eps_f <= 0.0f) return false;

    if (!std::isfinite(spec.rope_theta) || spec.rope_theta <= 0.0) return false;
    const float theta_f = (float)spec.rope_theta;
    if (!std::isfinite(theta_f) || theta_f <= 0.0f) return false;

    /* Llama3 RoPE scaling divisors & strict ordering */
    if (spec.has_llama3_rope) {
        if (!std::isfinite(spec.rf_factor) || spec.rf_factor <= 0.0) return false;
        if (!std::isfinite(spec.rf_low) || spec.rf_low <= 0.0) return false;
        if (!std::isfinite(spec.rf_high) || spec.rf_high <= spec.rf_low) return false;
        if (!std::isfinite(spec.rf_orig) || spec.rf_orig <= 0.0) return false;
    }

    /* Compute & validate every inv_freq[i] and inv_freq[i] * (float)max_position_emb */
    const double pi2 = 6.283185307179586476925286766559;
    const float max_pos_f = (float)spec.max_position_emb;
    float local_inv_freq[AS_HEAD_DIM / 2];

    for (int32_t i = 0; i < AS_HEAD_DIM / 2; ++i) {
        const double denom = std::pow((double)theta_f, (2.0 * (double)i) / (double)AS_HEAD_DIM);
        if (!std::isfinite(denom) || denom <= 0.0) return false;
        double freq = 1.0 / denom;
        if (!std::isfinite(freq) || freq <= 0.0) return false;

        if (spec.has_llama3_rope) {
            const double wavelen = pi2 / freq;
            const double low_w   = spec.rf_orig / spec.rf_low;
            const double high_w  = spec.rf_orig / spec.rf_high;
            if (!std::isfinite(wavelen) || !std::isfinite(low_w) || !std::isfinite(high_w)) {
                return false;
            }
            if (wavelen > low_w) {
                freq = freq / spec.rf_factor;
            } else if (wavelen >= high_w) {
                const double smooth = (spec.rf_orig / wavelen - spec.rf_low) /
                                      (spec.rf_high - spec.rf_low);
                if (!std::isfinite(smooth)) return false;
                freq = (1.0 - smooth) * (freq / spec.rf_factor) + smooth * freq;
            }
            if (!std::isfinite(freq) || freq <= 0.0) return false;
        }

        const float inv_f = (float)freq;
        if (!std::isfinite(inv_f) || inv_f < 0.0f) return false;
        const float max_angle = inv_f * max_pos_f;
        if (!std::isfinite(max_angle)) return false;
        local_inv_freq[i] = inv_f;
    }

    if (out_vocab_plan) *out_vocab_plan = vp;
    if (out_inv_freq) {
        std::memcpy(out_inv_freq, local_inv_freq, sizeof(local_inv_freq));
    }
    return true;
}

/* ============================================================================
 * 3. Host Block-Table Mirror (-1 Sentinel), phys_ref, & 6-Step Overlay Validator
 *    Matches v6 Section 3.3 & TpCollectiveProtocolProofs.lean.
 * ============================================================================ */

struct AsHostBlockValidator {
    std::vector<int32_t>  h_block_table;  /* [AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ] */
    std::vector<uint32_t> delta_seen;     /* [AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ] */

    std::vector<int32_t>  delta_val;      /* [AS_MAX_BATCH * AS_MAX_BLOCKS_PER_SEQ] */
    std::vector<int32_t>  phys_ref;       /* [num_kv_blocks] */
    std::vector<uint32_t> pref_seen;      /* [num_kv_blocks] */
    std::vector<int32_t>  pref_delta;     /* [num_kv_blocks] */
    std::vector<uint32_t> kv_write_seen;  /* [num_kv_blocks * AS_BLOCK_SIZE] */

    int32_t  seq_hi_lb[AS_MAX_BATCH];
    uint32_t tok_covered[AS_MAX_TOKENS];
    uint32_t dec_slot_seen[AS_MAX_BATCH];

    uint32_t delta_stamp;
    uint32_t pref_stamp;
    uint32_t kv_write_stamp;
    uint32_t tok_cov_stamp;
    uint32_t dec_slot_stamp;

    int32_t  num_kv_blocks;
    int32_t  vocab_size;
    int32_t  max_pos;

    /* 2-slot pipelined lifecycle state */
    AsSlotState           slot_state[AS_PIPELINE_SLOTS];
    uint64_t              slot_launch_seq[AS_PIPELINE_SLOTS];
    std::atomic<uint64_t> slot_launch_seq_atomic[AS_PIPELINE_SLOTS] = {{0}, {0}};
    uint64_t              slot_logits_gen[AS_PIPELINE_SLOTS];
    int32_t               slot_num_outputs[AS_PIPELINE_SLOTS];
    uint64_t              slot_active_seq_mask[AS_PIPELINE_SLOTS][AS_MAX_BATCH / 64];

    uint64_t    next_launch_seq;
    uint64_t    next_logits_gen;
    uint64_t    last_launched_gen;

    AsHostBlockValidator()
        : delta_stamp(0),
          pref_stamp(0),
          kv_write_stamp(0),
          tok_cov_stamp(0),
          dec_slot_stamp(0),
          num_kv_blocks(0),
          vocab_size(0),
          max_pos(0),
          next_launch_seq(0),
          next_logits_gen(0),
          last_launched_gen(0) {
        clear_tables_only();
        reset_slot_state();
    }

    static inline size_t bt_idx(int32_t s, int32_t lb) {
        return (size_t)s * (size_t)AS_MAX_BLOCKS_PER_SEQ + (size_t)lb;
    }

    void clear_tables_only() {
        std::fill(h_block_table.begin(), h_block_table.end(), AS_UNMAPPED_BLOCK);
        std::fill(delta_seen.begin(), delta_seen.end(), 0u);
        for (int32_t s = 0; s < AS_MAX_BATCH; ++s) {
            seq_hi_lb[s]     = 0;
            dec_slot_seen[s] = 0u;
        }
        std::memset(tok_covered, 0, sizeof(tok_covered));
        delta_stamp    = 0u;
        pref_stamp     = 0u;
        kv_write_stamp = 0u;
        tok_cov_stamp  = 0u;
        dec_slot_stamp = 0u;
    }

    void reset_slot_state() {
        for (int32_t s = 0; s < AS_PIPELINE_SLOTS; ++s) {
            slot_state[s]       = AS_SLOT_IDLE;
            slot_launch_seq[s]  = 0ULL;
            slot_launch_seq_atomic[s].store(0ULL, std::memory_order_release);
            slot_logits_gen[s]  = 0ULL;
            slot_num_outputs[s] = 0;
            std::memset(slot_active_seq_mask[s], 0, sizeof(slot_active_seq_mask[s]));
        }
        next_launch_seq   = 0ULL;
        next_logits_gen   = 0ULL;
        last_launched_gen = 0ULL;
    }

    /* Allocates backing vectors and initializes h_block_table to -1 and phys_ref to 0. */
    bool init(int32_t kv_blocks, int32_t vocab, int32_t max_position_emb) {
        if (kv_blocks <= 0 || vocab <= 0 || max_position_emb <= 0) return false;
        const size_t kv_slots = (size_t)kv_blocks * (size_t)AS_BLOCK_SIZE;
        num_kv_blocks = kv_blocks;
        vocab_size    = vocab;
        max_pos       = std::min(max_position_emb, AS_MAX_BLOCKS_PER_SEQ * AS_BLOCK_SIZE);

        const size_t bt_entries = (size_t)AS_MAX_BATCH * (size_t)AS_MAX_BLOCKS_PER_SEQ;
        h_block_table.assign(bt_entries, AS_UNMAPPED_BLOCK);
        delta_seen.assign(bt_entries, 0u);
        delta_val.assign(bt_entries, AS_UNMAPPED_BLOCK);
        phys_ref.assign((size_t)kv_blocks, 0);
        pref_seen.assign((size_t)kv_blocks, 0u);
        pref_delta.assign((size_t)kv_blocks, 0);
        kv_write_seen.assign(kv_slots, 0u);

        clear_tables_only();
        reset_slot_state();
        return true;
    }

    /* Quiescent post-capture reset: restores h_block_table to -1, phys_ref to 0, slots to Idle. */
    void reset() {
        clear_tables_only();
        std::fill(phys_ref.begin(), phys_ref.end(), 0);
        std::fill(pref_seen.begin(), pref_seen.end(), 0u);
        std::fill(pref_delta.begin(), pref_delta.end(), 0);
        std::fill(kv_write_seen.begin(), kv_write_seen.end(), 0u);
        reset_slot_state();
    }

    bool is_slot_busy(int32_t slot) const {
        if ((uint32_t)slot >= (uint32_t)AS_PIPELINE_SLOTS) return false;
        return slot_state[slot] == AS_SLOT_IN_FLIGHT || slot_state[slot] == AS_SLOT_LAUNCHING;
    }

    bool is_seq_slot_in_flight(int32_t seq_slot) const {
        if ((uint32_t)seq_slot >= (uint32_t)AS_MAX_BATCH) return false;
        const int32_t word = seq_slot >> 6;
        const uint64_t bit = 1ULL << (seq_slot & 63);
        for (int32_t s = 0; s < AS_PIPELINE_SLOTS; ++s) {
            if (is_slot_busy(s) && (slot_active_seq_mask[s][word] & bit) != 0ULL) {
                return true;
            }
        }
        return false;
    }

    void publish_slot_in_flight(int32_t slot, uint64_t expected_lseq) {
        if ((uint32_t)slot >= (uint32_t)AS_PIPELINE_SLOTS) return;
        if (slot_state[slot] == AS_SLOT_LAUNCHING && slot_launch_seq[slot] == expected_lseq) {
            slot_state[slot] = AS_SLOT_IN_FLIGHT;
        }
    }

    void mark_slot_done(int32_t slot) {
        if ((uint32_t)slot >= (uint32_t)AS_PIPELINE_SLOTS) return;
        if (slot_state[slot] == AS_SLOT_IN_FLIGHT) {
            slot_state[slot] = AS_SLOT_DONE;
        }
        std::memset(slot_active_seq_mask[slot], 0, sizeof(slot_active_seq_mask[slot]));
    }

    void abort_all_slots() {
        for (int32_t s = 0; s < AS_PIPELINE_SLOTS; ++s) {
            slot_state[s]       = AS_SLOT_ABORTED;
            slot_logits_gen[s]  = 0ULL;
            slot_num_outputs[s] = 0;
            std::memset(slot_active_seq_mask[s], 0, sizeof(slot_active_seq_mask[s]));
        }
    }

    /* Resets all mapped entries of `seq_slot` back to -1 and decrements phys_ref.
     * Fails closed: -301 if poisoned, -1 if seq_slot OOB, -12 if active in an InFlight slot. */
    int32_t clear_seq_slot(int32_t seq_slot, bool poisoned = false) {
        if (poisoned) return -301;
        if (seq_slot < 0 || seq_slot >= AS_MAX_BATCH) return -1;
        if (is_seq_slot_in_flight(seq_slot)) return -12;

        const int32_t hi = seq_hi_lb[seq_slot];
        if (!h_block_table.empty()) {
            for (int32_t lb = 0; lb < hi; ++lb) {
                const size_t idx = bt_idx(seq_slot, lb);
                const int32_t old_pb = h_block_table[idx];
                if (old_pb >= 0) {
                    if (old_pb < num_kv_blocks && phys_ref[old_pb] > 0) {
                        phys_ref[old_pb] -= 1;
                    }
                    h_block_table[idx] = AS_UNMAPPED_BLOCK;
                }
            }
        }
        seq_hi_lb[seq_slot] = 0;
        return 0;
    }

    inline int32_t overlay_lookup(int32_t ss, int32_t lb) const {
        const size_t idx = bt_idx(ss, lb);
        if (delta_seen[idx] == delta_stamp) {
            return delta_val[idx];
        }
        return h_block_table[idx];
    }

    inline int32_t overlay_phys_ref(int32_t pb) const {
        const int32_t adj = (pref_seen[pb] == pref_stamp) ? pref_delta[pb] : 0;
        return phys_ref[pb] + adj;
    }

    inline void advance_delta_stamp() {
        ++delta_stamp;
        if (delta_stamp == 0u) {
            std::fill(delta_seen.begin(), delta_seen.end(), 0u);
            delta_stamp = 1u;
        }
    }

    inline void advance_pref_stamp() {
        ++pref_stamp;
        if (pref_stamp == 0u) {
            std::fill(pref_seen.begin(), pref_seen.end(), 0u);
            pref_stamp = 1u;
        }
    }

    inline void advance_kv_write_stamp() {
        ++kv_write_stamp;
        if (kv_write_stamp == 0u) {
            std::fill(kv_write_seen.begin(), kv_write_seen.end(), 0u);
            kv_write_stamp = 1u;
        }
    }

    inline void advance_tok_cov_stamp() {
        ++tok_cov_stamp;
        if (tok_cov_stamp == 0u) {
            std::memset(tok_covered, 0, sizeof(tok_covered));
            tok_cov_stamp = 1u;
        }
    }

    inline void advance_dec_slot_stamp() {
        ++dec_slot_stamp;
        if (dec_slot_stamp == 0u) {
            std::memset(dec_slot_seen, 0, sizeof(dec_slot_seen));
            dec_slot_stamp = 1u;
        }
    }

    /* Executes ALL 6 v6 Section 3.3 checks against a temporary delta overlay WITHOUT
     * mutating h_block_table or phys_ref on any failure. Commits deltas, advances
     * launch/logits generations, and marks `slot` Launching (promoted to InFlight only
     * AFTER cudaEventRecord(ev_done[slot]) on all ranks) ONLY after ALL checks pass. */
    int32_t validate_and_commit(
        const AsStepDesc* desc,
        int32_t           slot,
        bool              poisoned,
        AsTpStepMeta*     out_meta       = nullptr,
        uint64_t*         out_launch_seq = nullptr,
        uint32_t          abort_flag     = 0u
    ) {
        if (!desc || (uint32_t)slot >= (uint32_t)AS_PIPELINE_SLOTS) return -1;
        if (num_kv_blocks <= 0 || vocab_size <= 0 || max_pos <= 0) return -1;

        /* Check 1: Poison/abort latch (matching Lean admitLaunch) & pipeline slot exclusion */
        if (poisoned || abort_flag != 0u || slot_state[slot] == AS_SLOT_ABORTED) return -301;
        if (is_slot_busy(slot)) return -12;

        /* Top-level count bounds */
        if (desc->num_tokens <= 0 || desc->num_tokens > AS_MAX_TOKENS) return -2;
        if (desc->num_decode_rows < 0 || desc->num_decode_rows > AS_MAX_BATCH ||
            desc->num_decode_rows > desc->num_tokens) {
            return -3;
        }
        if (desc->num_prefill_seqs < 0 || desc->num_prefill_seqs > AS_MAX_BATCH) return -4;
        if (desc->num_logits_rows < 0 || desc->num_logits_rows > AS_MAX_BATCH) return -5;
        if (desc->num_block_deltas < 0 || desc->num_block_deltas > AS_MAX_BLOCK_DELTAS) return -6;

        /* Check 2: Block delta bounds, duplicate rejection (-7), and temporary overlay build */
        advance_delta_stamp();
        advance_pref_stamp();
        for (int32_t i = 0; i < desc->num_block_deltas; ++i) {
            const AsBlockDelta& d = desc->block_deltas[i];
            if ((uint32_t)d.seq_slot >= (uint32_t)AS_MAX_BATCH ||
                (uint32_t)d.logical_block >= (uint32_t)AS_MAX_BLOCKS_PER_SEQ ||
                (uint32_t)d.physical_block >= (uint32_t)num_kv_blocks) {
                return -7;
            }
            const size_t idx = bt_idx(d.seq_slot, d.logical_block);
            if (delta_seen[idx] == delta_stamp) {
                return -7; /* Duplicate block delta in same step */
            }
            delta_seen[idx] = delta_stamp;
            delta_val[idx]  = d.physical_block;

            const int32_t old_pb = h_block_table[idx];
            if (old_pb >= 0) {
                if (pref_seen[old_pb] != pref_stamp) {
                    pref_seen[old_pb]  = pref_stamp;
                    pref_delta[old_pb] = 0;
                }
                pref_delta[old_pb] -= 1;
            }
            const int32_t new_pb = d.physical_block;
            if (pref_seen[new_pb] != pref_stamp) {
                pref_seen[new_pb]  = pref_stamp;
                pref_delta[new_pb] = 0;
            }
            pref_delta[new_pb] += 1;
        }

        /* Token-level bounds (prev_out provenance checked in Check 5) */
        for (int32_t t = 0; t < desc->num_tokens; ++t) {
            if ((uint32_t)desc->token_seq_slot[t] >= (uint32_t)AS_MAX_BATCH ||
                (uint32_t)desc->token_pos[t] >= (uint32_t)max_pos) {
                return -8;
            }
            const int32_t prev_idx = desc->token_prev_out[t];
            if (prev_idx < -1 || prev_idx >= AS_MAX_BATCH) return -14;
            if (prev_idx < 0 && (uint32_t)desc->token_ids[t] >= (uint32_t)vocab_size) {
                return -8;
            }
        }

        /* Check 3: Exhaustive prefill & decode binding (-10; basic decode range -9) */
        advance_tok_cov_stamp();
        advance_dec_slot_stamp();
        int32_t total_covered = 0;

        for (int32_t d = 0; d < desc->num_decode_rows; ++d) {
            const int32_t ss     = desc->decode_seq_slot[d];
            const int32_t kv_len = desc->decode_kv_len[d];
            if ((uint32_t)ss >= (uint32_t)AS_MAX_BATCH || kv_len <= 0 || kv_len > max_pos) {
                return -9;
            }
            if (dec_slot_seen[ss] == dec_slot_stamp) return -10; /* Duplicate decode seq_slot */
            if (desc->token_seq_slot[d] != ss || kv_len != desc->token_pos[d] + 1) {
                return -10;
            }
            dec_slot_seen[ss] = dec_slot_stamp;
            tok_covered[d]    = tok_cov_stamp;
            ++total_covered;
        }

        for (int32_t p = 0; p < desc->num_prefill_seqs; ++p) {
            const int32_t ss     = desc->prefill_seq_slot[p];
            const int32_t off    = desc->prefill_tok_off[p];
            const int32_t len    = desc->prefill_tok_len[p];
            const int32_t kv_len = desc->prefill_kv_len[p];
            if ((uint32_t)ss >= (uint32_t)AS_MAX_BATCH ||
                off < desc->num_decode_rows || len <= 0 ||
                off >= desc->num_tokens || len > desc->num_tokens - off ||
                kv_len < len || kv_len > max_pos) {
                return -10;
            }
            const int32_t pos_base = kv_len - len;
            for (int32_t j = 0; j < len; ++j) {
                const int32_t t = off + j;
                if (tok_covered[t] == tok_cov_stamp) return -10; /* Overlapping spans */
                if (desc->token_seq_slot[t] != ss || desc->token_pos[t] != pos_base + j) {
                    return -10;
                }
                tok_covered[t] = tok_cov_stamp;
            }
            total_covered += len;
        }

        if (total_covered != desc->num_tokens) return -10; /* Uncovered orphan tokens */

        /* Logits token index bounds & Check 4: Finite sampling parameters (-13) */
        for (int32_t lr = 0; lr < desc->num_logits_rows; ++lr) {
            if ((uint32_t)desc->logits_tok_idx[lr] >= (uint32_t)desc->num_tokens) return -11;
            const float temp  = desc->sample_temp[lr];
            const float top_p = desc->sample_top_p[lr];
            if (!std::isfinite(temp) || temp < 0.0f || temp > 1e4f) return -13;
            if (!std::isfinite(top_p) || top_p <= 0.0f || top_p > 1.0f) return -13;
        }

        /* Check 5: Exact prev_out provenance (-14) */
        const int32_t other = slot ^ 1;
        bool uses_prev_out = false;
        for (int32_t t = 0; t < desc->num_tokens; ++t) {
            const int32_t prev_idx = desc->token_prev_out[t];
            if (prev_idx >= 0) {
                if (slot_logits_gen[other] == 0ULL ||
                    slot_logits_gen[other] != last_launched_gen ||
                    prev_idx >= slot_num_outputs[other]) {
                    return -14;
                }
                uses_prev_out = true;
            }
        }

        /* Check 6: Overlay KV write uniqueness (-8), writable ownership (-15), & prefix reads (-8) */
        advance_kv_write_stamp();
        for (int32_t t = 0; t < desc->num_tokens; ++t) {
            const int32_t ss  = desc->token_seq_slot[t];
            const int32_t pos = desc->token_pos[t];
            const int32_t lb  = pos >> 4;
            const int32_t off = pos & 15;
            const int32_t pb  = overlay_lookup(ss, lb);
            if (pb < 0 || pb >= num_kv_blocks) return -8; /* Unmapped -1 KV write */
            const size_t kv_slot_id = (size_t)pb * (size_t)AS_BLOCK_SIZE + (size_t)off;
            if (kv_write_seen[kv_slot_id] == kv_write_stamp) return -8; /* Write-alias */
            kv_write_seen[kv_slot_id] = kv_write_stamp;
            if (overlay_phys_ref(pb) != 1) return -15; /* Shared-prefix block write */
        }

        for (int32_t d = 0; d < desc->num_decode_rows; ++d) {
            const int32_t ss      = desc->decode_seq_slot[d];
            const int32_t last_lb = (desc->decode_kv_len[d] - 1) >> 4;
            for (int32_t lb = 0; lb <= last_lb; ++lb) {
                const int32_t pb = overlay_lookup(ss, lb);
                if (pb < 0 || pb >= num_kv_blocks) return -8;
            }
        }
        for (int32_t p = 0; p < desc->num_prefill_seqs; ++p) {
            const int32_t ss      = desc->prefill_seq_slot[p];
            const int32_t last_lb = (desc->prefill_kv_len[p] - 1) >> 4;
            for (int32_t lb = 0; lb <= last_lb; ++lb) {
                const int32_t pb = overlay_lookup(ss, lb);
                if (pb < 0 || pb >= num_kv_blocks) return -8;
            }
        }

        /* ALL 6 CHECKS PASSED: Commit deltas to h_block_table & phys_ref */
        for (int32_t i = 0; i < desc->num_block_deltas; ++i) {
            const AsBlockDelta& d = desc->block_deltas[i];
            const size_t idx = bt_idx(d.seq_slot, d.logical_block);
            const int32_t old_pb = h_block_table[idx];
            if (old_pb >= 0) {
                phys_ref[old_pb] -= 1;
            }
            h_block_table[idx] = d.physical_block;
            phys_ref[d.physical_block] += 1;
            if (d.logical_block + 1 > seq_hi_lb[d.seq_slot]) {
                seq_hi_lb[d.seq_slot] = d.logical_block + 1;
            }
        }

        /* Advance monotonic launch & logits generation metadata and mark slot InFlight */
        const uint64_t lseq = ++next_launch_seq;
        uint64_t step_gen = 0ULL;
        if (desc->num_logits_rows > 0) {
            step_gen          = ++next_logits_gen;
            last_launched_gen = step_gen;
        }
        const uint64_t exp_prev_gen = uses_prev_out ? slot_logits_gen[other] : 0ULL;
        const int32_t  prev_nout    = uses_prev_out ? slot_num_outputs[other] : 0;

        slot_launch_seq[slot]  = lseq;
        slot_launch_seq_atomic[slot].store(lseq, std::memory_order_release);
        slot_logits_gen[slot]  = step_gen;
        slot_num_outputs[slot] = desc->num_logits_rows;
        slot_state[slot]       = AS_SLOT_LAUNCHING;

        std::memset(slot_active_seq_mask[slot], 0, sizeof(slot_active_seq_mask[slot]));
        auto mark_seq = [&](int32_t ss) {
            slot_active_seq_mask[slot][ss >> 6] |= (1ULL << (ss & 63));
        };
        for (int32_t i = 0; i < desc->num_block_deltas; ++i) mark_seq(desc->block_deltas[i].seq_slot);
        for (int32_t t = 0; t < desc->num_tokens; ++t) mark_seq(desc->token_seq_slot[t]);
        for (int32_t d = 0; d < desc->num_decode_rows; ++d) mark_seq(desc->decode_seq_slot[d]);
        for (int32_t p = 0; p < desc->num_prefill_seqs; ++p) mark_seq(desc->prefill_seq_slot[p]);

        if (out_meta) {
            out_meta->step_gen          = step_gen;
            out_meta->expected_prev_gen = exp_prev_gen;
            out_meta->prev_num_outputs  = prev_nout;
            out_meta->_pad              = 0u;
        }
        if (out_launch_seq) *out_launch_seq = lseq;
        return 0;
    }
};

/* ============================================================================
 * 4. Monotonic Clock, Abort Atomics, & Bounded Non-Blocking Event Polling
 * ============================================================================ */

static inline uint64_t as_monotonic_now_ns() {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0ULL;
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static inline uint64_t as_deadline_from_now_ms(int32_t duration_ms) {
    const uint64_t now = as_monotonic_now_ns();
    if (duration_ms <= 0) return now;
    const uint64_t delta_ns = (uint64_t)duration_ms * 1000000ULL;
    return (now <= UINT64_MAX - delta_ns) ? (now + delta_ns) : UINT64_MAX;
}

static inline uint32_t as_abort_load_acquire(volatile const uint32_t* h_abort) {
    if (!h_abort) return 0u;
    return __atomic_load_n(h_abort, __ATOMIC_ACQUIRE);
}

static inline void as_abort_store_release(volatile uint32_t* h_abort, uint32_t val) {
    if (!h_abort) return;
    __atomic_store_n(h_abort, val, __ATOMIC_RELEASE);
}

/* Bounded non-blocking polling over `events[0..count-1]` using cudaEventQuery ONLY
 * (NEVER calls unbounded cudaEventSynchronize!).
 * Returns:
 *    0   : all events completed (and neither poisoned nor h_abort signaled)
 *    1   : slot generation superseded (`*slot_gen_ptr != expected_gen`, already completed/reused)
 *   -300 : poisoned, h_abort != 0, or monotonic wall-clock deadline_ns exceeded
 *   -25  : CUDA runtime error from cudaSetDevice / cudaEventQuery or invalid event pointer. */
static inline int32_t as_poll_events_with_deadline(
    const cudaEvent_t*           events,
    const int32_t*               dev_ids,
    int32_t                      count,
    uint64_t                     deadline_ns,
    const std::atomic<bool>*     poisoned,
    volatile const uint32_t*     h_abort,
    const std::atomic<uint64_t>* slot_gen_ptr = nullptr,
    uint64_t                     expected_gen = 0ULL
) {
    if (poisoned && poisoned->load(std::memory_order_acquire)) return -300;
    if (h_abort && as_abort_load_acquire(h_abort) != 0u) return -300;
    if (slot_gen_ptr && slot_gen_ptr->load(std::memory_order_acquire) != expected_gen) return 1;
    if (count <= 0) return 0;
    if (!events) return -25;

    bool done_stack[64];
    std::vector<uint8_t> done_heap;
    if (count <= 64) {
        std::memset(done_stack, 0, (size_t)count * sizeof(bool));
    } else {
        done_heap.assign((size_t)count, 0u);
    }
    auto is_done = [&](int32_t idx) -> bool {
        return (count <= 64) ? done_stack[idx] : (done_heap[idx] != 0u);
    };
    auto set_done = [&](int32_t idx) {
        if (count <= 64) done_stack[idx] = true;
        else done_heap[idx] = 1u;
    };

    int32_t  remaining  = count;
    int32_t  last_dev   = -1;
    uint32_t spin_iters = 0u;

    for (;;) {
        if (poisoned && poisoned->load(std::memory_order_acquire)) return -300;
        if (h_abort && as_abort_load_acquire(h_abort) != 0u) return -300;
        if (slot_gen_ptr && slot_gen_ptr->load(std::memory_order_acquire) != expected_gen) return 1;

        for (int32_t i = 0; i < count; ++i) {
            if (is_done(i)) continue;
            if (slot_gen_ptr && slot_gen_ptr->load(std::memory_order_acquire) != expected_gen) return 1;
            if (events[i] == nullptr) return -25;
            if (dev_ids != nullptr && dev_ids[i] != last_dev) {
                if (cudaSetDevice(dev_ids[i]) != cudaSuccess) return -25;
                last_dev = dev_ids[i];
            }
            cudaError_t e = cudaEventQuery(events[i]);
            if (e == cudaSuccess) {
                set_done(i);
                --remaining;
            } else if (e != cudaErrorNotReady) {
                if (slot_gen_ptr && slot_gen_ptr->load(std::memory_order_acquire) != expected_gen) return 1;
                return -25;
            }
        }

        if (remaining == 0) {
            if (poisoned && poisoned->load(std::memory_order_acquire)) return -300;
            if (h_abort && as_abort_load_acquire(h_abort) != 0u) return -300;
            if (slot_gen_ptr && slot_gen_ptr->load(std::memory_order_acquire) != expected_gen) return 1;
            return 0;
        }

        if (slot_gen_ptr && slot_gen_ptr->load(std::memory_order_acquire) != expected_gen) return 1;
        if (as_monotonic_now_ns() >= deadline_ns) return -300;

        if (spin_iters < 64u) {
            ++spin_iters;
            std::this_thread::yield();
        } else {
            struct timespec req;
            req.tv_sec  = 0;
            req.tv_nsec = 50000; /* 50 us backoff */
            nanosleep(&req, nullptr);
        }
    }
}

#endif /* AS_TP_HELPERS_CUH */
