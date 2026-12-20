/* C11 cuBLASLt FP8 Engine & Hopper/Ada/Blackwell Workspace Manager.
 * Build-time PTX overlay (rt_cublaslt_fp8_ptx.h) is emitted by ext/ml/kernels/emit_ml_ptx.aln
 * (or tools/scripts/gen-cublaslt-fp8.aln) from ext/ml/kernels/emit_cublaslt_fp8_ptx.aln.
 *
 * Production cuBLASLt FP8 Engine & Hopper/Ada/Blackwell Workspace Manager:
 *   1. Persistent per-stream & per-CUDA-Graph 32 MiB cuBLASLt workspaces
 *      (fixes the Hopper sm_90 WGMMA workspace_size == 0 cliff on both
 *      rt_qgemm_fp8.h and the full FP8 matmul API).
 *   2. Full FP8 matmul API (rt_fp8_lt_gemm_ex):
 *      - E4M3 x E4M3 (fwd), E4M3 x E5M2 & E5M2 x E4M3 (bwd dX/dW)
 *      - Output dtypes: BF16, FP16, F32, E4M3, E5M2 (+ optional beta * C)
 *      - Epilogues: NONE, BIAS, RELU, RELU_BIAS, GELU, GELU_BIAS, SILU, SILU_BIAS
 *      - Scaling & amax: tensorwise (native A/B/D_SCALE_POINTER + AMAX_D_POINTER),
 *        rowwise (native OUTER_VEC_32F on cuBLASLt >= 12.9 or fused single-pass
 *        PTX post-epilogue), plus optional per-row row_amax_d[M] and scalar amax_d[1].
 *      - Universal Ampere sm_80 fallback (exact FP8->F32 upcast + real cuBLASLt F32
 *        with the same 32 MiB workspace + fused post-epilogue).
 */
#ifndef ALIEN_ML_RT_CUBLASLT_FP8_H
#define ALIEN_ML_RT_CUBLASLT_FP8_H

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

/* CUDA 12/13 cuBLASLt FP8 ABI constants (verified against CUDA 12.8 & 13.3 headers). */
#define RT_FP8_CUDA_R_8F_E4M3 ((cudaDataType_t)28)
#define RT_FP8_CUDA_R_8F_E5M2 ((cudaDataType_t)29)

enum {
    RT_FP8_DESC_A_SCALE_POINTER = 17,
    RT_FP8_DESC_B_SCALE_POINTER = 18,
    RT_FP8_DESC_C_SCALE_POINTER = 19,
    RT_FP8_DESC_D_SCALE_POINTER = 20,
    RT_FP8_DESC_AMAX_D_POINTER  = 21,
    RT_FP8_DESC_FAST_ACCUM      = 25,
    RT_FP8_DESC_BIAS_DATA_TYPE  = 26,
    RT_FP8_DESC_A_SCALE_MODE    = 31,
    RT_FP8_DESC_B_SCALE_MODE    = 32
};

enum {
    RT_FP8_LT_SCALE_SCALAR_32F    = 0,
    RT_FP8_LT_SCALE_OUTER_VEC_32F = 3
};

#define RT_FP8_LT_WORKSPACE_BYTES ((size_t)32 * 1024 * 1024)
#define RT_FP8_LT_CACHE_SIZE      64
#define RT_FP8_LT_MAX_STREAMS     32
#define RT_FP8_LT_MAX_EXT_GRAPHS  16
#define RT_FP8_LT_GRAPH_RESERVES  4
#define RT_FP8_LT_HEURISTIC_MAX   64
#define RT_FP8_LT_TUNE_BUDGET_NS  UINT64_C(500000000)
#define RT_FP8_LT_OUTER_VEC_VER   120900u

/* =========================================================================
 * Part 1: Upgraded Weight-Only QGEMM cuBLASLt Path (rt_qgemm_fp8.h)
 *
 * Uses the 32 MiB CUDA-Graph-safe workspace (lt->pref + rt_lt_matmul) FIRST
 * so Hopper sm_90 WGMMA FP8 kernels are no longer rejected by workspace_size==0,
 * while also caching a workspace-free fallback (no_workspace_algo) for cold
 * captures. Preserves exact call signatures expected by rt_qgemm_fp8.h.
 * ========================================================================= */

static inline int8_t rt_fp8_fast_accum_default(void) {
    const char *env = getenv("ALIEN_ML_FP8_FAST_ACCUM");
    return (env && env[0] == '1' && env[1] == '\0') ? (int8_t)1 : (int8_t)0;
}

static void rt_fp8_lt_prepare(struct RtCublasLt *lt, RtLtEntry *e, RtLtKey key) {
    RtLtEntry f = {.key = key};
    int32_t trans_t = CUBLAS_OP_T, trans_n = CUBLAS_OP_N;
    int8_t fast_acc = rt_fp8_fast_accum_default();
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
    RtLtHeuristic h0;
    int count = 0, count0 = 0;
    bool ok_op = false;

    /* Row-major O[M,N] = A[M,K] @ W[N,K]^T is column-major
     * O[N,M] = transpose(W[K,N]) @ A[K,M]. Lt FP8 requires TN. */
    if (lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans_t, sizeof(trans_t)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSB, &trans_n, sizeof(trans_n)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.first, RT_FP8_CUDA_R_8F_E4M3, (uint64_t)key.k, (uint64_t)key.n, key.k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.second, RT_FP8_CUDA_R_8F_E4M3, (uint64_t)key.k, (uint64_t)key.m, key.k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.out, CUDA_R_32F, (uint64_t)key.n, (uint64_t)key.m, key.n) == CUBLAS_STATUS_SUCCESS) {
        (void)lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fast_acc, sizeof(fast_acc));
        ok_op = true;
    }

    bool found_primary = false;
    if (ok_op && lt->pref &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out,
                      lt->pref, RT_FP8_LT_HEURISTIC_MAX, hs, &count) == CUBLAS_STATUS_SUCCESS) {
        for (int i = 0; i < count; ++i) {
            if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                f.algo = hs[i].algo;
                f.workspace_size = hs[i].workspace_size;
                found_primary = true;
                break;
            }
        }
    }
    if (ok_op && lt->no_workspace_pref &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out,
                      lt->no_workspace_pref, 1, &h0, &count0) == CUBLAS_STATUS_SUCCESS &&
        count0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {
        f.no_workspace_algo = h0.algo;
        f.has_no_workspace_algo = true;
        if (!found_primary) {
            f.algo = h0.algo;
            f.workspace_size = 0;
            found_primary = true;
        }
    }
    if (!found_primary) {
        rt_lt_entry_destroy(lt, &f);
        f = (RtLtEntry){.key = key};
    }
    rt_lt_entry_destroy(lt, e);
    *e = f;
}

static inline bool rt_fp8_driver_is_capturing(const RtState *st) {
    if (!st) return false;
    if (st->cu.is_capturing || st->cu.capture_stuck) return true;
    if (!st->cu.cuStreamIsCapturing) return false;
    int cap = 0;
    CUresult cr = st->cu.cuStreamIsCapturing(st->cu.stream, &cap);
    /* Fail closed on any active/invalidated capture (cap != 0) or driver query error (incl. 906). */
    return cr != CUDA_SUCCESS || cap != 0;
}

/* Dry plan warm-up populates this cache and pre-allocates graph workspaces;
 * a cold manual or external capture falls back cleanly to PTX or no_workspace_algo. */
static const RtLtEntry *rt_fp8_lt_entry(RtState *st, int64_t m, int64_t n, int64_t k) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!st->cu.fn_fp8_lt_pack || !lt || !lt->handle || !lt->plain_enabled ||
        (!lt->pref && !lt->no_workspace_pref) ||
        m <= 0 || n <= 0 || k <= 0 ||
        m > INT_MAX || n > INT_MAX || k > INT_MAX || ((m | n) & 15) || (k & 31)) return NULL;
    const char *opt = getenv("ALIEN_ML_FP8_LT");
    if (opt && strcmp(opt, "0") == 0) return NULL;
    bool capturing = rt_fp8_driver_is_capturing(st);
    RtLtKey key = {.m = (int)m, .n = (int)n, .k = (int)k, .tb = 1,
                    .lda = (int)k, .ldb = (int)k, .ldc = (int)n, .dtype = DT_U8, .ep = RT_LT_NONE};
    RtLtEntry *old = NULL;
    RtLtEntry *hit = rt_lt_find_entry(lt->plain_entries, lt->n_plain_entries, RT_LT_PLAIN_CACHE_SIZE, key, &old);
    if (!hit) {
        if (capturing) return NULL;
        if (!old->used) ++lt->n_plain_entries;
        rt_fp8_lt_prepare(lt, old, key);
        hit = old;
    }
    hit->used = ++lt->plain_clock;
    if (hit->op && hit->workspace_size > 0 && !capturing) {
        rt_lt_warm_graph_workspace(st);
    }
    return hit->op ? hit : NULL;
}

/* Uses persistent per-stream 32 MiB workspace eagerly and a private per-graph
 * 32 MiB workspace lease during capture (rt_lt_matmul internally falls back to
 * e->no_workspace_algo if no graph workspace lease is available; external captures
 * outside st->cu.is_capturing use no_workspace_algo to avoid sharing eager storage). */
static bool rt_fp8_lt_run(RtState *st, const RtLtEntry *e, CUdeviceptr a, CUdeviceptr w, CUdeviceptr c,
                          char *ec, char *eb, size_t ez) {
    bool ext_cap = !st->cu.is_capturing && rt_fp8_driver_is_capturing(st);
    const RtLtStreamBufs *eager = NULL;
    const RtLtAlgo *algo = &e->algo;
    size_t ws_bytes = e->workspace_size;
    if (ext_cap && ws_bytes > 0) {
        if (!e->has_no_workspace_algo) {
            if (ec) strcpy(ec, "ERR_CAPTURE");
            if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 QGEMM requires internal graph lease or workspace-free algo during external capture");
            return false;
        }
        algo = &e->no_workspace_algo;
        ws_bytes = 0;
    } else if (ws_bytes > 0 && !st->cu.is_capturing) {
        char ws_err[256] = {0};
        eager = rt_lt_stream_bufs(st, ws_err, sizeof(ws_err));
        if (!eager) {
            if (!e->has_no_workspace_algo) {
                if (ec) strcpy(ec, "ERR_CUDA");
                if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 workspace failed: %s", ws_err);
                return false;
            }
            algo = &e->no_workspace_algo;
            ws_bytes = 0;
        }
    }
    RtSlot packed = {.dev_ptr = a};
    cublasStatus_t status = rt_lt_matmul(st, eager, e, (const void *)(uintptr_t)w, &packed,
                                         (void *)(uintptr_t)c, algo, ws_bytes);
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 QGEMM launch failed: %d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* =========================================================================
 * Part 2: Embedded Zero-Spill Auxiliary PTX (sm_80 SW OFP8 & sm_89+ HW FP8)
 * ========================================================================= */

/* Pure-Alien PTX emitted into build-time overlay rt_cublaslt_fp8_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_cublaslt_fp8_ptx.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_fp8_ptx.h"
#endif

/* =========================================================================
 * Part 3: Full Production FP8 cuBLASLt Engine (RtFp8LtEngine)
 *   - E4M3xE4M3 (fwd), E4M3xE5M2 & E5M2xE4M3 (bwd dX/dW)
 *   - Output dtypes: BF16, FP16, F32, E4M3, E5M2 (+ optional beta * C)
 *   - Epilogues: NONE, BIAS, RELU, RELU_BIAS, GELU, GELU_BIAS, SILU, SILU_BIAS
 *   - Tensorwise & Rowwise scaling + scalar amax_d[1] & per-row row_amax_d[M]
 *   - Persistent per-stream & per-CUDA-Graph 32 MiB workspaces (zero capture allocs)
 * ========================================================================= */

typedef enum {
    RT_FP8_DT_E4M3 = 0,
    RT_FP8_DT_E5M2 = 1,
    RT_FP8_DT_BF16 = 2,
    RT_FP8_DT_FP16 = 3,
    RT_FP8_DT_F32  = 4
} RtFp8Dtype;

typedef enum {
    RT_FP8_EPI_NONE      = 0,
    RT_FP8_EPI_BIAS      = 1,
    RT_FP8_EPI_RELU      = 2,
    RT_FP8_EPI_RELU_BIAS = 3,
    RT_FP8_EPI_GELU      = 4,
    RT_FP8_EPI_GELU_BIAS = 5,
    RT_FP8_EPI_SILU      = 6,
    RT_FP8_EPI_SILU_BIAS = 7
} RtFp8Epilogue;

typedef enum {
    RT_FP8_SCALE_NONE    = 0,
    RT_FP8_SCALE_TENSOR  = 1,
    RT_FP8_SCALE_ROWWISE = 2
} RtFp8ScaleMode;

typedef struct {
    int64_t m, n, k;
    int trans_a;              /* 0: A[M,K] row-major; 1: A[K,M] row-major */
    int trans_b;              /* 1: B[N,K] row-major (standard NT); 0: B[K,N] row-major */
    RtFp8Dtype a_dtype;       /* E4M3 or E5M2 */
    RtFp8Dtype b_dtype;       /* E4M3 or E5M2 (E5M2 x E5M2 invalid) */
    RtFp8Dtype d_dtype;       /* BF16, FP16, F32, E4M3, or E5M2 */
    RtFp8Dtype bias_dtype;    /* BF16, FP16, or F32 (when epilogue has BIAS) */
    RtFp8Epilogue epilogue;
    RtFp8ScaleMode scale_mode;
    int fast_accum;           /* 1 = Hopper fast_accum; 0 = full FP32 accumulation */
    float alpha;
    float beta;
    CUdeviceptr a_ptr;
    CUdeviceptr b_ptr;
    CUdeviceptr c_ptr;        /* optional residual C[M,N] (same dtype as D; may be 0 if beta==0) */
    CUdeviceptr d_ptr;
    CUdeviceptr bias_ptr;     /* optional bias[N] */
    CUdeviceptr scale_a_ptr;  /* float*[1] (TENSOR) or float*[M] (ROWWISE) or 0 */
    CUdeviceptr scale_b_ptr;  /* float*[1] (TENSOR) or float*[N] (ROWWISE) or 0 */
    CUdeviceptr scale_c_ptr;  /* float*[1] for FP8 C or 0 */
    CUdeviceptr scale_d_ptr;  /* float*[1] inverse scale for FP8 D (D_fp8 = D_f32 * (*scale_d_ptr)) */
    CUdeviceptr amax_d_ptr;   /* optional float*[1] global max(|D_pre_quant|) */
    CUdeviceptr row_amax_d_ptr;/* optional float*[M] per-row max(|D_pre_quant[m,:]|) */
} RtFp8GemmDesc;

typedef struct {
    int m, n, k;
    int a_cu_dt, b_cu_dt, c_cu_dt, d_cu_dt, bias_cu_dt;
    uint32_t lt_epilogue;
    int lt_scale_mode;
    int fast_accum;
    uint8_t has_a_sc, has_b_sc, has_c_sc, has_d_sc, has_amax_d, has_bias;
} RtFp8CacheKey;

typedef struct {
    uint64_t used;
    RtFp8CacheKey key;
    RtLtOp op;
    RtLtLayout la, lb, lc, ld;
    RtLtAlgo algo, no_ws_algo, det_algo;
    size_t ws_bytes, det_ws_bytes;
    bool valid, has_no_ws, tuned;
} RtFp8CacheEntry;

typedef struct RtFp8ScratchNode {
    CUdeviceptr ptr;
    size_t bytes;
    struct RtFp8ScratchNode *prev;
} RtFp8ScratchNode;

typedef struct {
    CUstream stream;
    CUdeviceptr workspace;
    RtFp8ScratchNode *scratch;
} RtFp8StreamSlot;

typedef struct {
    uint64_t capture_id;
    CUdeviceptr workspace;
    RtFp8ScratchNode *scratch;
} RtFp8ExtGraphWs;

typedef struct {
    bool initialized;
    bool has_hw_fp8;
    bool has_native_outer_vec;
    bool has_external_capture;
    int cc_major, cc_minor;
    size_t lt_version;
    CUmodule aux_mod;
    CUfunction fn_transpose_u8;
    CUfunction fn_dequant_f32;
    CUfunction fn_quant_bf16_vec;
    CUfunction fn_res_rmsnorm_bf16;
    CUfunction fn_swiglu_bf16;
    CUfunction fn_post_epilogue;
    CUresult (*fn_stream_is_capturing)(CUstream, int *);
    CUresult (*fn_stream_get_capture_info_v2)(CUstream, int *, uint64_t *, void *, void *, size_t *);
    CUresult (*fn_memset_d32_async)(CUdeviceptr, unsigned int, size_t, CUstream);
    RtLtPreference fp8_pref;
    RtLtPreference fp8_no_ws_pref;
    CUevent ev_start;
    CUevent ev_stop;
    RtFp8StreamSlot streams[RT_FP8_LT_MAX_STREAMS];
    int n_streams;
    CUdeviceptr graph_ws[RT_MAX_CGRAPHS];
    RtFp8ScratchNode *graph_scratch[RT_MAX_CGRAPHS];
    RtFp8ExtGraphWs ext_graph_ws[RT_FP8_LT_MAX_EXT_GRAPHS];
    int n_ext_graph_ws;
    CUdeviceptr spare_graph_ws[RT_FP8_LT_GRAPH_RESERVES];
    int n_spare_graph_ws;
    RtFp8ScratchNode *spare_graph_scratch[RT_FP8_LT_GRAPH_RESERVES];
    int n_spare_graph_scratch;
    RtFp8ScratchNode *plan_scratch;
    RtFp8ScratchNode *retired_scratch;
    RtFp8CacheEntry cache[RT_FP8_LT_CACHE_SIZE];
    uint64_t cache_clock;
    /* Telemetry */
    uint64_t calls_native_lt;
    uint64_t calls_native_lt_post;
    uint64_t calls_f32_fallback;
    uint64_t calls_transposes;
    uint64_t cache_hits;
    uint64_t cache_misses;
} RtFp8LtEngine;

static inline cudaDataType_t rt_fp8_to_cuda_dt(RtFp8Dtype dt) {
    switch (dt) {
        case RT_FP8_DT_E4M3: return RT_FP8_CUDA_R_8F_E4M3;
        case RT_FP8_DT_E5M2: return RT_FP8_CUDA_R_8F_E5M2;
        case RT_FP8_DT_BF16: return CUDA_R_16BF;
        case RT_FP8_DT_FP16: return CUDA_R_16F;
        case RT_FP8_DT_F32:  return CUDA_R_32F;
        default:             return CUDA_R_32F;
    }
}

static inline size_t rt_fp8_elem_bytes(RtFp8Dtype dt) {
    switch (dt) {
        case RT_FP8_DT_E4M3:
        case RT_FP8_DT_E5M2: return 1;
        case RT_FP8_DT_BF16:
        case RT_FP8_DT_FP16: return 2;
        case RT_FP8_DT_F32:  return 4;
        default:             return 0;
    }
}

static inline bool rt_fp8_is_fp8_dt(RtFp8Dtype dt) {
    return dt == RT_FP8_DT_E4M3 || dt == RT_FP8_DT_E5M2;
}

static inline bool rt_fp8_epi_has_bias(RtFp8Epilogue ep) {
    return ep == RT_FP8_EPI_BIAS || ep == RT_FP8_EPI_RELU_BIAS ||
           ep == RT_FP8_EPI_GELU_BIAS || ep == RT_FP8_EPI_SILU_BIAS;
}

static inline bool rt_fp8_epi_has_silu(RtFp8Epilogue ep) {
    return ep == RT_FP8_EPI_SILU || ep == RT_FP8_EPI_SILU_BIAS;
}

static inline uint32_t rt_fp8_to_lt_epilogue(RtFp8Epilogue ep) {
    switch (ep) {
        case RT_FP8_EPI_NONE:      return (uint32_t)RT_LT_NONE;
        case RT_FP8_EPI_BIAS:      return (uint32_t)RT_LT_BIAS;
        case RT_FP8_EPI_RELU:      return (uint32_t)RT_LT_RELU;
        case RT_FP8_EPI_RELU_BIAS: return (uint32_t)RT_LT_RELU_BIAS;
        case RT_FP8_EPI_GELU:      return (uint32_t)RT_LT_GELU;
        case RT_FP8_EPI_GELU_BIAS: return (uint32_t)RT_LT_GELU_BIAS;
        case RT_FP8_EPI_SILU:      return (uint32_t)RT_LT_NONE;
        case RT_FP8_EPI_SILU_BIAS: return (uint32_t)RT_LT_BIAS;
        default:                   return (uint32_t)RT_LT_NONE;
    }
}

static inline void rt_fp8_set_err(char *ec, char *eb, size_t ez, const char *code, const char *msg) {
    if (ec && code) strcpy(ec, code);
    if (eb && ez && msg) snprintf(eb, ez, "%s", msg);
}

static inline bool rt_fp8_get_capture_state(const RtState *st, const RtFp8LtEngine *eng, CUstream stream,
                                            uint64_t *ext_capture_id_out) {
    if (ext_capture_id_out) *ext_capture_id_out = 0;
    if (st->cu.is_capturing) return true;
    /* Fail closed on ANY active/invalidated capture (cap != 0) or non-success query (incl. 906).
     * Only export ext_capture_id when cap == 1 (ACTIVE) so invalidated captures never lease slots. */
    if (eng && eng->fn_stream_get_capture_info_v2) {
        int cap = 0;
        uint64_t cid = 0;
        CUresult cr = eng->fn_stream_get_capture_info_v2(stream, &cap, &cid, NULL, NULL, NULL);
        if (cr != CUDA_SUCCESS) return true;
        if (cap != 0) {
            if (cap == 1 && ext_capture_id_out) *ext_capture_id_out = cid;
            return true;
        }
        return false;
    }
    if (eng && eng->fn_stream_is_capturing) {
        int cap = 0;
        CUresult cr = eng->fn_stream_is_capturing(stream, &cap);
        if (cr != CUDA_SUCCESS || cap != 0) return true;
    }
    return false;
}

static inline bool rt_fp8_is_stream_capturing(const RtState *st, const RtFp8LtEngine *eng, CUstream stream) {
    return rt_fp8_get_capture_state(st, eng, stream, NULL);
}

static inline void rt_fp8_cache_entry_destroy(struct RtCublasLt *lt, RtFp8CacheEntry *e) {
    if (!lt) return;
    if (e->ld) lt->layout_destroy(e->ld);
    if (e->lc) lt->layout_destroy(e->lc);
    if (e->lb) lt->layout_destroy(e->lb);
    if (e->la) lt->layout_destroy(e->la);
    if (e->op) lt->op_destroy(e->op);
    memset(e, 0, sizeof(*e));
}

static inline void rt_fp8_free_scratch_list(RtState *st, RtFp8ScratchNode *head) {
    while (head) {
        RtFp8ScratchNode *prev = head->prev;
        if (head->ptr) st->cu.cuMemFree_v2(head->ptr);
        free(head);
        head = prev;
    }
}

static inline void rt_fp8_free_host_scratch_list(RtFp8ScratchNode *head) {
    while (head) {
        RtFp8ScratchNode *prev = head->prev;
        free(head);
        head = prev;
    }
}

/* Frees host-side wrapper nodes without touching CUDA driver state (for abandoned/poisoned sessions). */
static inline void rt_fp8_lt_engine_abandon_host(RtFp8LtEngine *eng) {
    if (!eng) return;
    for (int i = 0; i < eng->n_streams; ++i) {
        rt_fp8_free_host_scratch_list(eng->streams[i].scratch);
    }
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) {
        rt_fp8_free_host_scratch_list(eng->graph_scratch[i]);
    }
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {
        rt_fp8_free_host_scratch_list(eng->ext_graph_ws[i].scratch);
    }
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {
        rt_fp8_free_host_scratch_list(eng->spare_graph_scratch[i]);
    }
    rt_fp8_free_host_scratch_list(eng->plan_scratch);
    rt_fp8_free_host_scratch_list(eng->retired_scratch);
    memset(eng, 0, sizeof(*eng));
}

/* Releases engine-owned cuBLASLt cache/prefs, workspaces, scratch, and auxiliary PTX module.
 * Leaves st->cublaslt lifecycle to rt_cuda_shutdown (which runs after all graphs are destroyed). */
static inline void rt_fp8_lt_engine_free(RtState *st, RtFp8LtEngine *eng) {
    if (!st || !eng) return;
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && lt->handle) {
        for (int i = 0; i < RT_FP8_LT_CACHE_SIZE; ++i) {
            rt_fp8_cache_entry_destroy(lt, &eng->cache[i]);
        }
        if (eng->fp8_pref) lt->pref_destroy(eng->fp8_pref);
        if (eng->fp8_no_ws_pref) lt->pref_destroy(eng->fp8_no_ws_pref);
    }
    bool cap_blocked = st && (st->cu.is_capturing || st->cu.capture_stuck);
    bool dev_ok = st && st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuMemFree_v2 != NULL;
    for (int i = 0; i < eng->n_streams; ++i) {
        if (dev_ok && eng->streams[i].workspace) st->cu.cuMemFree_v2(eng->streams[i].workspace);
        if (dev_ok) rt_fp8_free_scratch_list(st, eng->streams[i].scratch);
        else rt_fp8_free_host_scratch_list(eng->streams[i].scratch);
    }
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) {
        if (dev_ok && eng->graph_ws[i]) st->cu.cuMemFree_v2(eng->graph_ws[i]);
        if (dev_ok) rt_fp8_free_scratch_list(st, eng->graph_scratch[i]);
        else rt_fp8_free_host_scratch_list(eng->graph_scratch[i]);
    }
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {
        if (dev_ok && eng->ext_graph_ws[i].workspace) st->cu.cuMemFree_v2(eng->ext_graph_ws[i].workspace);
        if (dev_ok) rt_fp8_free_scratch_list(st, eng->ext_graph_ws[i].scratch);
        else rt_fp8_free_host_scratch_list(eng->ext_graph_ws[i].scratch);
    }
    for (int i = 0; i < eng->n_spare_graph_ws; ++i) {
        if (dev_ok && eng->spare_graph_ws[i]) st->cu.cuMemFree_v2(eng->spare_graph_ws[i]);
    }
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {
        if (dev_ok) rt_fp8_free_scratch_list(st, eng->spare_graph_scratch[i]);
        else rt_fp8_free_host_scratch_list(eng->spare_graph_scratch[i]);
    }
    if (dev_ok) {
        rt_fp8_free_scratch_list(st, eng->plan_scratch);
        rt_fp8_free_scratch_list(st, eng->retired_scratch);
    } else {
        rt_fp8_free_host_scratch_list(eng->plan_scratch);
        rt_fp8_free_host_scratch_list(eng->retired_scratch);
    }
    if (!cap_blocked && st && st->cu.loaded && !st->poisoned) {
        if (eng->ev_start && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(eng->ev_start);
        if (eng->ev_stop && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(eng->ev_stop);
        if (eng->aux_mod && st->cu.cuModuleUnload) st->cu.cuModuleUnload(eng->aux_mod);
    } else if (cap_blocked && eng->aux_mod) {
        (void)rt_cublas_defer_stuck_handle((void *)eng->aux_mod);
    }
    memset(eng, 0, sizeof(*eng));
}

static inline bool rt_fp8_lt_engine_init(RtState *st, RtFp8LtEngine *eng, char *errbuf, size_t errsz) {
    if (!st || !eng) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: NULL state/engine");
        return false;
    }
    if (eng->initialized) return true;
    memset(eng, 0, sizeof(*eng));

    /* Never overwrite an existing st->cublaslt (classic cuBLAS uses it for graph workspaces even
     * when libcublasLt is absent and handle == NULL). */
    if (!st->cublaslt) {
        if (!rt_cublaslt_init(st, errbuf, errsz)) return false;
    }
    if (!st->cublaslt || !st->cublaslt->handle) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: libcublasLt unavailable");
        return false;
    }
    struct RtCublasLt *lt = st->cublaslt;

    /* Query libcublasLt version for native OUTER_VEC_32F (>= 12.9) detection. */
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    eng->lt_version = fn_ver ? fn_ver() : 0;

    /* Query CUDA compute capability (prefer live driver query, fall back to 8.0). */
    int maj = 8, min_cc = 0;
    void *dl_cu = st->cu.dl_handle ? st->cu.dl_handle : RTLD_DEFAULT;
    if (dl_cu) {
        typedef CUresult (*FnDevAttr)(int *, int, CUdevice);
        typedef CUresult (*FnCtxDev)(CUdevice *);
        FnDevAttr fn_attr = (FnDevAttr)dlsym(dl_cu, "cuDeviceGetAttribute");
        FnCtxDev fn_dev = (FnCtxDev)dlsym(dl_cu, "cuCtxGetDevice");
        CUdevice dev = st->cu.dev;
        if (fn_attr && (!fn_dev || fn_dev(&dev) == CUDA_SUCCESS)) {
            int a = 0, b = 0;
            if (fn_attr(&a, 75, dev) == CUDA_SUCCESS && fn_attr(&b, 76, dev) == CUDA_SUCCESS) {
                maj = a;
                min_cc = b;
            }
        }
        eng->fn_stream_is_capturing = (CUresult (*)(CUstream, int *))dlsym(dl_cu, "cuStreamIsCapturing");
        eng->fn_stream_get_capture_info_v2 =
            (CUresult (*)(CUstream, int *, uint64_t *, void *, void *, size_t *))
            dlsym(dl_cu, "cuStreamGetCaptureInfo_v2");
        eng->fn_memset_d32_async = (CUresult (*)(CUdeviceptr, unsigned int, size_t, CUstream))
            dlsym(dl_cu, "cuMemsetD32Async");
    }
    eng->cc_major = maj;
    eng->cc_minor = min_cc;
    const char *force_fb = getenv("ALIEN_ML_FP8_LT_FORCE_FALLBACK");
    bool fb_forced = (force_fb && force_fb[0] == '1' && force_fb[1] == '\0');
    eng->has_hw_fp8 = !fb_forced && ((maj > 8) || (maj == 8 && min_cc >= 9));
    eng->has_native_outer_vec = eng->has_hw_fp8 && (eng->lt_version >= RT_FP8_LT_OUTER_VEC_VER);

    /* Create dedicated 32 MiB workspace & 0-workspace preferences allowing ALL reduction schemes. */
    const uint64_t ws_max = RT_FP8_LT_WORKSPACE_BYTES, ws_zero = 0;
    const uint32_t red_all = RT_LT_RED_ALL;
    if (lt->pref_create(&eng->fp8_pref) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(eng->fp8_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_max, sizeof(ws_max)) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(eng->fp8_pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &red_all, sizeof(red_all)) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_create(&eng->fp8_no_ws_pref) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(eng->fp8_no_ws_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws_zero, sizeof(ws_zero)) != CUBLAS_STATUS_SUCCESS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed creating cuBLASLt preferences");
        rt_fp8_lt_engine_free(st, eng);
        return false;
    }

#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: built without generated PTX overlay");
    rt_fp8_lt_engine_free(st, eng);
    return false;
#else
    /* Load zero-spill auxiliary PTX module (sm_89+ HW FP8 cvt, fallback to sm_80 SW OFP8). */
    const char *ptx = eng->has_hw_fp8 ? RT_FP8_AUX_SM89_PTX : RT_FP8_AUX_SM80_PTX;
    if (st->cu.cuModuleLoadDataEx(&eng->aux_mod, ptx, 0, NULL, NULL) != CUDA_SUCCESS || !eng->aux_mod) {
        if (eng->has_hw_fp8) {
            if (st->cu.cuModuleLoadDataEx(&eng->aux_mod, RT_FP8_AUX_SM80_PTX, 0, NULL, NULL) != CUDA_SUCCESS ||
                !eng->aux_mod) {
                if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed loading auxiliary PTX");
                rt_fp8_lt_engine_free(st, eng);
                return false;
            }
        } else {
            if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed loading sm_80 auxiliary PTX");
            rt_fp8_lt_engine_free(st, eng);
            return false;
        }
    }
    if (st->cu.cuModuleGetFunction(&eng->fn_transpose_u8, eng->aux_mod, "alien_fp8_transpose_u8") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_dequant_f32, eng->aux_mod, "alien_fp8_dequant_to_f32") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_quant_bf16_vec, eng->aux_mod, "alien_fp8_quant_bf16_vec") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_res_rmsnorm_bf16, eng->aux_mod, "alien_fp8_res_rmsnorm_bf16") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_swiglu_bf16, eng->aux_mod, "alien_fp8_swiglu_bf16") != CUDA_SUCCESS ||
        st->cu.cuModuleGetFunction(&eng->fn_post_epilogue, eng->aux_mod, "alien_fp8_post_epilogue") != CUDA_SUCCESS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: missing auxiliary PTX kernel entry");
        rt_fp8_lt_engine_free(st, eng);
        return false;
    }

    if (eng->has_hw_fp8 && !st->cu.is_mock && st->cu.cuEventCreate && st->cu.cuEventElapsedTime) {
        (void)st->cu.cuEventCreate(&eng->ev_start, 0);
        (void)st->cu.cuEventCreate(&eng->ev_stop, 0);
    }

    eng->initialized = true;
    return true;
#endif
}

static inline RtFp8ScratchNode *rt_fp8_alloc_scratch_node(RtState *st, size_t needed,
                                                          char *errbuf, size_t errsz) {
    size_t cap = (size_t)65536;
    while (cap < needed) {
        if (cap > SIZE_MAX / 2) { cap = needed; break; }
        cap *= 2;
    }
    RtFp8ScratchNode *node = (RtFp8ScratchNode *)calloc(1, sizeof(*node));
    if (!node) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 scratch host OOM");
        return NULL;
    }
    CUresult cr = st->cu.cuMemAlloc_v2(&node->ptr, cap);
    if (cr != CUDA_SUCCESS || !node->ptr) {
        free(node);
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 scratch alloc (%zu B) failed: CUresult=%d", cap, (int)cr);
        return NULL;
    }
    st->cuda_allocs++;
    node->bytes = cap;
    return node;
}

static inline RtFp8ExtGraphWs *rt_fp8_find_or_add_ext_graph(RtFp8LtEngine *eng, uint64_t capture_id) {
    if (capture_id == 0) return NULL;
    eng->has_external_capture = true;
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {
        if (eng->ext_graph_ws[i].capture_id == capture_id) return &eng->ext_graph_ws[i];
    }
    if (eng->n_ext_graph_ws >= RT_FP8_LT_MAX_EXT_GRAPHS) return NULL;
    RtFp8ExtGraphWs *g = &eng->ext_graph_ws[eng->n_ext_graph_ws++];
    memset(g, 0, sizeof(*g));
    g->capture_id = capture_id;
    return g;
}

static inline RtFp8ScratchNode *rt_fp8_pop_spare_scratch(RtFp8LtEngine *eng, size_t needed) {
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {
        if (eng->spare_graph_scratch[i] && eng->spare_graph_scratch[i]->bytes >= needed) {
            RtFp8ScratchNode *n = eng->spare_graph_scratch[i];
            eng->spare_graph_scratch[i] = eng->spare_graph_scratch[--eng->n_spare_graph_scratch];
            eng->spare_graph_scratch[eng->n_spare_graph_scratch] = NULL;
            return n;
        }
    }
    return NULL;
}

/* STREAM_FREE hook (called after stream synchronization): detaches and releases the stream's
 * eager 32 MiB workspace and scratch so freed streams never exhaust the 32-slot table or leak. */
static inline void rt_fp8_lt_on_stream_free(RtState *st, RtFp8LtEngine *eng, CUstream stream) {
    if (!st || !eng || !eng->initialized) return;
    if (!rt_lt_graphs_live(st) && !eng->has_external_capture && eng->retired_scratch) {
        rt_fp8_free_scratch_list(st, eng->retired_scratch);
        eng->retired_scratch = NULL;
    }
    for (int i = 0; i < eng->n_streams; ++i) {
        if (eng->streams[i].stream != stream) continue;
        CUdeviceptr ws = eng->streams[i].workspace;
        RtFp8ScratchNode *scr = eng->streams[i].scratch;
        eng->streams[i] = eng->streams[--eng->n_streams];
        memset(&eng->streams[eng->n_streams], 0, sizeof(eng->streams[0]));
        /* Captured graphs never alias eager stream workspace or scratch, so synced stream buffers free safely. */
        if (ws && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(ws);
        rt_fp8_free_scratch_list(st, scr);
        return;
    }
}

static inline RtFp8StreamSlot *rt_fp8_get_stream_slot(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                      bool capturing, char *errbuf, size_t errsz) {
    for (int i = 0; i < eng->n_streams; ++i) {
        if (eng->streams[i].stream == stream) return &eng->streams[i];
    }
    if (capturing) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt stream workspace cold during CUDA Graph capture; call warmup_stream first");
        return NULL;
    }
    if (eng->n_streams >= RT_FP8_LT_MAX_STREAMS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt stream table full (%d)", RT_FP8_LT_MAX_STREAMS);
        return NULL;
    }
    CUdeviceptr ws = 0;
    CUresult cr = st->cu.cuMemAlloc_v2(&ws, RT_FP8_LT_WORKSPACE_BYTES);
    if (cr != CUDA_SUCCESS || !ws) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt 32 MiB workspace alloc failed: CUresult=%d", (int)cr);
        return NULL;
    }
    st->cuda_allocs++;
    RtFp8StreamSlot *slot = &eng->streams[eng->n_streams++];
    slot->stream = stream;
    slot->workspace = ws;
    slot->scratch = NULL;
    return slot;
}

/* Guarantees private per-graph / per-external-capture scratch isolation: during capture, NEVER
 * returns eager slot->scratch (public graphs may replay asynchronously on any stream). */
static inline CUdeviceptr rt_fp8_ensure_scratch(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                size_t needed, bool capturing, uint64_t ext_capture_id,
                                                char *errbuf, size_t errsz) {
    if (needed == 0) return 0;
    if (capturing) {
        if (st->cu.is_capturing) {
            if (st->plan_own_capture) {
                if (eng->plan_scratch && eng->plan_scratch->bytes >= needed) return eng->plan_scratch->ptr;
                if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt plan scratch (%zu B) cold during capture; pre-warm stream", needed);
                return 0;
            }
            int gid = st->cu.capturing_gid;
            if (gid > 0 && gid < RT_MAX_CGRAPHS && st->cgraphs[gid].in_use) {
                if (!eng->graph_scratch[gid]) {
                    eng->graph_scratch[gid] = rt_fp8_pop_spare_scratch(eng, needed);
                }
                if (eng->graph_scratch[gid] && eng->graph_scratch[gid]->bytes >= needed) {
                    return eng->graph_scratch[gid]->ptr;
                }
            }
            if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt graph scratch (%zu B) cold during CUDA Graph capture; pre-warm stream", needed);
            return 0;
        }
        if (ext_capture_id != 0) {
            RtFp8ExtGraphWs *eg = rt_fp8_find_or_add_ext_graph(eng, ext_capture_id);
            if (eg) {
                if (!eg->scratch) eg->scratch = rt_fp8_pop_spare_scratch(eng, needed);
                if (eg->scratch && eg->scratch->bytes >= needed) return eg->scratch->ptr;
            }
        }
        if (errbuf && errsz) snprintf(errbuf, errsz, "FP8 cuBLASLt graph scratch (%zu B) cold during external CUDA Graph capture; pre-warm stream", needed);
        return 0;
    }
    if (slot->scratch && slot->scratch->bytes >= needed) return slot->scratch->ptr;
    RtFp8ScratchNode *node = rt_fp8_alloc_scratch_node(st, needed, errbuf, errsz);
    if (!node) return 0;
    node->prev = slot->scratch;
    slot->scratch = node;
    /* Eager scratch is never shared with captured graphs; free superseded eager generations cleanly. */
    if (node->prev) {
        rt_fp8_free_scratch_list(st, node->prev);
        node->prev = NULL;
    }
    return node->ptr;
}

static inline void rt_fp8_warm_graph_pool(RtState *st, RtFp8LtEngine *eng, bool capturing) {
    if (capturing) return;
    /* Reclaim scratch from destroyed internal graphs back into spare_graph_scratch automatically. */
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        if (!eng->graph_scratch[i] || st->cgraphs[i].in_use) continue;
        RtFp8ScratchNode *n = eng->graph_scratch[i];
        eng->graph_scratch[i] = NULL;
        if (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES) {
            eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = n;
        } else {
            rt_fp8_free_scratch_list(st, n);
        }
    }
    while (eng->n_spare_graph_ws < RT_FP8_LT_GRAPH_RESERVES) {
        CUdeviceptr ptr = 0;
        for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
            if (eng->graph_ws[i] && !st->cgraphs[i].in_use) {
                ptr = eng->graph_ws[i];
                eng->graph_ws[i] = 0;
                break;
            }
        }
        if (!ptr) {
            if (st->cu.cuMemAlloc_v2(&ptr, RT_FP8_LT_WORKSPACE_BYTES) != CUDA_SUCCESS || !ptr) break;
            st->cuda_allocs++;
        }
        eng->spare_graph_ws[eng->n_spare_graph_ws++] = ptr;
    }
}

static inline bool rt_fp8_warm_graph_scratch(RtState *st, RtFp8LtEngine *eng, size_t min_bytes,
                                             bool capturing, char *errbuf, size_t errsz) {
    if (capturing || min_bytes == 0) return true;
    /* Reclaim scratch from destroyed internal graphs into the spare pool. */
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        if (!eng->graph_scratch[i] || st->cgraphs[i].in_use) continue;
        RtFp8ScratchNode *n = eng->graph_scratch[i];
        eng->graph_scratch[i] = NULL;
        if (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES) {
            eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = n;
        } else {
            rt_fp8_free_scratch_list(st, n);
        }
    }
    /* Ensure every unleased spare holds at least min_bytes. */
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {
        if (eng->spare_graph_scratch[i] && eng->spare_graph_scratch[i]->bytes >= min_bytes) continue;
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        rt_fp8_free_scratch_list(st, eng->spare_graph_scratch[i]);
        eng->spare_graph_scratch[i] = fresh;
    }
    while (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES) {
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = fresh;
    }
    if (!eng->plan_scratch || eng->plan_scratch->bytes < min_bytes) {
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        if (eng->plan_scratch) {
            if (rt_lt_graphs_live(st)) {
                eng->plan_scratch->prev = eng->retired_scratch;
                eng->retired_scratch = eng->plan_scratch;
            } else {
                rt_fp8_free_scratch_list(st, eng->plan_scratch);
            }
        }
        eng->plan_scratch = fresh;
    }
    return true;
}

/* Pre-allocates the 32 MiB stream workspace, spare graph workspace pool, and optional eager +
 * per-graph spare scratch pools BEFORE CUDA Graph capture begins. Safe to call repeatedly. */
static inline bool rt_fp8_lt_engine_warmup_stream(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                  size_t min_scratch_bytes, char *errbuf, size_t errsz) {
    if (!eng || !eng->initialized) {
        if (!rt_fp8_lt_engine_init(st, eng, errbuf, errsz)) return false;
    }
    bool cap = rt_fp8_is_stream_capturing(st, eng, stream);
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, cap, errbuf, errsz);
    if (!slot) return false;
    if (min_scratch_bytes > 0) {
        if (!rt_fp8_ensure_scratch(st, eng, slot, min_scratch_bytes, cap, 0, errbuf, errsz)) return false;
        if (!rt_fp8_warm_graph_scratch(st, eng, min_scratch_bytes, cap, errbuf, errsz)) return false;
    }
    rt_fp8_warm_graph_pool(st, eng, cap);
    return true;
}

static inline CUdeviceptr rt_fp8_pick_workspace(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                bool capturing, uint64_t ext_capture_id) {
    if (capturing) {
        if (st->cu.is_capturing) {
            if (st->plan_own_capture && st->cublaslt && st->cublaslt->plan_ws)
                return st->cublaslt->plan_ws;
            int gid = st->cu.capturing_gid;
            if (gid > 0 && gid < RT_MAX_CGRAPHS && st->cgraphs[gid].in_use) {
                if (!eng->graph_ws[gid] && eng->n_spare_graph_ws > 0) {
                    eng->graph_ws[gid] = eng->spare_graph_ws[--eng->n_spare_graph_ws];
                }
                return eng->graph_ws[gid]; /* 0 if exhausted -> caller falls back to no_ws_algo! */
            }
            return 0;
        }
        if (ext_capture_id != 0) {
            RtFp8ExtGraphWs *eg = rt_fp8_find_or_add_ext_graph(eng, ext_capture_id);
            if (eg) {
                if (!eg->workspace && eng->n_spare_graph_ws > 0) {
                    eg->workspace = eng->spare_graph_ws[--eng->n_spare_graph_ws];
                }
                return eg->workspace;
            }
        }
        /* Exhausted private graph workspace pool: return 0 so caller uses no_ws_algo or fails cleanly
         * instead of ever racing with eager slot->workspace! */
        return 0;
    }
    return slot ? slot->workspace : 0;
}

static inline bool rt_fp8_key_eq(const RtFp8CacheKey *a, const RtFp8CacheKey *b) {
    return a->m == b->m && a->n == b->n && a->k == b->k &&
           a->a_cu_dt == b->a_cu_dt && a->b_cu_dt == b->b_cu_dt &&
           a->c_cu_dt == b->c_cu_dt && a->d_cu_dt == b->d_cu_dt &&
           a->bias_cu_dt == b->bias_cu_dt && a->lt_epilogue == b->lt_epilogue &&
           a->lt_scale_mode == b->lt_scale_mode && a->fast_accum == b->fast_accum &&
           a->has_a_sc == b->has_a_sc && a->has_b_sc == b->has_b_sc &&
           a->has_c_sc == b->has_c_sc && a->has_d_sc == b->has_d_sc &&
           a->has_amax_d == b->has_amax_d && a->has_bias == b->has_bias;
}

static inline RtFp8CacheEntry *rt_fp8_cache_lookup_or_prepare(RtState *st, RtFp8LtEngine *eng,
                                                              const RtFp8CacheKey *key) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFp8CacheEntry *lru = &eng->cache[0];
    for (int i = 0; i < RT_FP8_LT_CACHE_SIZE; ++i) {
        RtFp8CacheEntry *e = &eng->cache[i];
        if (e->used && rt_fp8_key_eq(&e->key, key)) {
            e->used = ++eng->cache_clock;
            eng->cache_hits++;
            return e;
        }
        if (e->used < lru->used) lru = e;
    }
    eng->cache_misses++;
    rt_fp8_cache_entry_destroy(lt, lru);

    RtFp8CacheEntry f = {.key = *key};
    int32_t trans_t = CUBLAS_OP_T, trans_n = CUBLAS_OP_N;
    int8_t fast_acc = (int8_t)(key->fast_accum ? 1 : 0);
    const void *dummy16 = (const void *)(uintptr_t)256;
    bool ok = false;

    if (lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans_t, sizeof(trans_t)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSB, &trans_n, sizeof(trans_n)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_EPILOGUE, &key->lt_epilogue, sizeof(key->lt_epilogue)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.la, (cudaDataType_t)key->b_cu_dt, (uint64_t)key->k, (uint64_t)key->n, key->k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.lb, (cudaDataType_t)key->a_cu_dt, (uint64_t)key->k, (uint64_t)key->m, key->k) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.lc, (cudaDataType_t)key->c_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.ld, (cudaDataType_t)key->d_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) == CUBLAS_STATUS_SUCCESS) {
        ok = true;
        if (key->a_cu_dt == (int)RT_FP8_CUDA_R_8F_E4M3 || key->a_cu_dt == (int)RT_FP8_CUDA_R_8F_E5M2) {
            if (lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fast_acc, sizeof(fast_acc)) != CUBLAS_STATUS_SUCCESS)
                ok = false;
        }
        if (ok && key->has_bias) {
            int32_t bdt = key->bias_cu_dt;
            if (lt->op_set(f.op, RT_LT_DESC_BIAS_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS ||
                lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_BIAS_DATA_TYPE, &bdt, sizeof(bdt)) != CUBLAS_STATUS_SUCCESS)
                ok = false;
        }
        if (ok && key->lt_scale_mode != RT_FP8_LT_SCALE_SCALAR_32F) {
            int32_t sm = key->lt_scale_mode;
            if (lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_MODE, &sm, sizeof(sm)) != CUBLAS_STATUS_SUCCESS ||
                lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_MODE, &sm, sizeof(sm)) != CUBLAS_STATUS_SUCCESS)
                ok = false;
        }
        /* Row-major swap: Lt_A = B_row (scale_b), Lt_B = A_row (scale_a). */
        if (ok && key->has_b_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_a_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_c_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_C_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_d_sc &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
        if (ok && key->has_amax_d &&
            lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &dummy16, sizeof(dummy16)) != CUBLAS_STATUS_SUCCESS)
            ok = false;
    }

    bool found = false;
    if (ok) {
        RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
        int cnt = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.ld,
                          eng->fp8_pref, RT_FP8_LT_HEURISTIC_MAX, hs, &cnt) == CUBLAS_STATUS_SUCCESS) {
            if (cnt > RT_FP8_LT_HEURISTIC_MAX) cnt = RT_FP8_LT_HEURISTIC_MAX;
            for (int i = 0; i < cnt; ++i) {
                if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_FP8_LT_WORKSPACE_BYTES) {
                    f.algo = hs[i].algo;
                    f.ws_bytes = hs[i].workspace_size;
                    found = true;
                    break;
                }
            }
        }
        RtLtHeuristic h0;
        int cnt0 = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.ld,
                          eng->fp8_no_ws_pref, 1, &h0, &cnt0) == CUBLAS_STATUS_SUCCESS &&
            cnt0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {
            f.no_ws_algo = h0.algo;
            f.has_no_ws = true;
            if (!found) {
                f.algo = h0.algo;
                f.ws_bytes = 0;
                found = true;
            }
        }
    }

    if (!found) {
        rt_fp8_cache_entry_destroy(lt, &f);
        f.key = *key;
        f.valid = false;
    } else {
        f.det_algo = f.algo;
        f.det_ws_bytes = f.ws_bytes;
        f.valid = true;
    }
    f.used = ++eng->cache_clock;
    *lru = f;
    return lru;
}

static inline bool rt_fp8_launch_transpose(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                           CUdeviceptr src, CUdeviceptr dst, int64_t rows, int64_t cols,
                                           char *ec, char *eb, size_t ez) {
    int64_t gx64 = (cols + 31) / 32;
    int64_t gy64 = (rows + 31) / 32;
    if (gx64 > 65535) gx64 = 65535;
    if (gy64 > 65535) gy64 = 65535;
    void *params[] = {&src, &dst, &rows, &cols};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_transpose_u8, (unsigned)gx64, (unsigned)gy64, 1,
                                        32, 8, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_transpose_u8 launch failed: CUresult=%d", (int)cr);
        return false;
    }
    eng->calls_transposes++;
    return true;
}

static inline bool rt_fp8_launch_dequant_f32(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                             CUdeviceptr src, CUdeviceptr dst, int64_t n, int is_e5m2,
                                             char *ec, char *eb, size_t ez) {
    uint32_t e5 = is_e5m2 ? 1u : 0u;
    int64_t blocks = (n + 255) / 256;
    if (blocks > 65535) blocks = 65535;
    if (blocks < 1) blocks = 1;
    void *params[] = {&src, &dst, &n, &e5};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_dequant_f32, (unsigned)blocks, 1, 1, 256, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_dequant_to_f32 launch failed: CUresult=%d", (int)cr);
        return false;
    }
    return true;
}

static inline bool rt_fp8_launch_quant_bf16_vec(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                CUdeviceptr src, CUdeviceptr dst, CUdeviceptr scale_inv,
                                                int64_t n, char *ec, char *eb, size_t ez) {
    bool use_vec = (eng->cc_major > 8 || (eng->cc_major == 8 && eng->cc_minor >= 9)) &&
                   ((n & 7) == 0) && ((src & 15) == 0) && ((dst & 7) == 0);
    int64_t work = use_vec ? (n >> 3) : n;
    int64_t blocks = (work + 255) / 256;
    if (blocks > 65535) blocks = 65535;
    if (blocks < 1) blocks = 1;
    void *params[] = {&src, &dst, &scale_inv, &n};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_quant_bf16_vec, (unsigned)blocks, 1, 1, 256, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_quant_bf16_vec launch failed: CUresult=%d", (int)cr);
        return false;
    }
    return true;
}

static inline bool rt_fp8_launch_post_epilogue(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                               CUdeviceptr in_p, RtFp8Dtype in_dt,
                                               const RtFp8GemmDesc *desc,
                                               bool apply_bias, bool apply_ab, bool write_d,
                                               RtFp8Epilogue post_epi, bool do_amax_d, bool do_row_amax_d,
                                               char *ec, char *eb, size_t ez) {
    if (do_amax_d && desc->amax_d_ptr) {
        if (eng->fn_memset_d32_async) {
            CUresult mr = eng->fn_memset_d32_async(desc->amax_d_ptr, 0u, 1, stream);
            if (mr != CUDA_SUCCESS) {
                rt_cgraph_mark_failed(st);
                if (ec) strcpy(ec, "ERR_CUDA");
                if (eb && ez) snprintf(eb, ez, "cuMemsetD32Async(amax_d) failed: CUresult=%d", (int)mr);
                return false;
            }
        } else {
            rt_cgraph_mark_failed(st);
            if (ec) strcpy(ec, "ERR_CUDA");
            if (eb && ez) snprintf(eb, ez, "cuMemsetD32Async unavailable for amax_d initialization");
            return false;
        }
    }

    uint32_t flags = ((uint32_t)in_dt & 7u)
                   | (((uint32_t)desc->d_dtype & 7u) << 3)
                   | (((uint32_t)desc->bias_dtype & 7u) << 6)
                   | (((uint32_t)post_epi & 7u) << 9)
                   | (((uint32_t)desc->scale_mode & 3u) << 12)
                   | (apply_bias ? (1u << 14) : 0u)
                   | (apply_ab ? (1u << 15) : 0u)
                   | ((desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_a_ptr) ? (1u << 16) : 0u)
                   | ((desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_b_ptr) ? (1u << 17) : 0u)
                   | ((rt_fp8_is_fp8_dt(desc->d_dtype) && desc->scale_c_ptr) ? (1u << 18) : 0u)
                   | ((rt_fp8_is_fp8_dt(desc->d_dtype) && desc->scale_d_ptr) ? (1u << 19) : 0u)
                   | ((do_amax_d && desc->amax_d_ptr) ? (1u << 20) : 0u)
                   | ((do_row_amax_d && desc->row_amax_d_ptr) ? (1u << 21) : 0u)
                   | ((desc->c_ptr && desc->beta != 0.0f) ? (1u << 22) : 0u)
                   | (write_d ? (1u << 23) : 0u);

    CUdeviceptr c_p = desc->c_ptr, d_p = desc->d_ptr, b_p = desc->bias_ptr;
    CUdeviceptr sca = desc->scale_a_ptr, scb = desc->scale_b_ptr;
    CUdeviceptr scc = desc->scale_c_ptr, scd = desc->scale_d_ptr;
    CUdeviceptr amax = desc->amax_d_ptr, ramax = desc->row_amax_d_ptr;
    int64_t m = desc->m, n = desc->n;
    float alpha = desc->alpha, beta = desc->beta;
    void *params[] = {&in_p, &c_p, &d_p, &b_p, &sca, &scb, &scc, &scd, &amax, &ramax,
                       &m, &n, &flags, &alpha, &beta};
    /* Kernel hardcodes 8-warp reduction (sm_max[0..7]) and stride-256 loop -> blockDim.x MUST be 256. */
    const unsigned post_block_x = 256u;
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_post_epilogue, (unsigned)m, 1, 1, post_block_x, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_post_epilogue launch failed: CUresult=%d", (int)cr);
        return false;
    }
    return true;
}

static inline bool rt_fp8_launch_res_rmsnorm_bf16(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                  CUdeviceptr x, CUdeviceptr r, CUdeviceptr w,
                                                  CUdeviceptr xsum, CUdeviceptr y,
                                                  int64_t rows, int64_t cols, float eps,
                                                  char *ec, char *eb, size_t ez) {
    int64_t gx = rows > 65535 ? 65535 : (rows < 1 ? 1 : rows);
    void *params[] = {&x, &r, &w, &xsum, &y, &rows, &cols, &eps};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_res_rmsnorm_bf16, (unsigned)gx, 1, 1,
                                        256, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_res_rmsnorm_bf16 launch failed: CUresult=%d", (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static inline bool rt_fp8_launch_swiglu_bf16(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                             CUdeviceptr gate, CUdeviceptr up, CUdeviceptr y,
                                             int64_t rows, int64_t cols, int64_t ld_in,
                                             char *ec, char *eb, size_t ez) {
    bool use_vec = eng->has_hw_fp8 && ((cols & 7) == 0) && ((ld_in & 7) == 0) &&
                   ((gate & 15) == 0) && ((up & 15) == 0) && ((y & 7) == 0);
    int64_t cw = use_vec ? (cols >> 3) : cols;
    int64_t gx = (cw + 255) / 256;
    if (gx > 65535) gx = 65535;
    if (gx < 1) gx = 1;
    int64_t gy = rows > 65535 ? 65535 : (rows < 1 ? 1 : rows);
    void *params[] = {&gate, &up, &y, &rows, &cols, &ld_in};
    CUresult cr = st->cu.cuLaunchKernel(eng->fn_swiglu_bf16, (unsigned)gx, (unsigned)gy, 1,
                                        256, 1, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "alien_fp8_swiglu_bf16 launch failed: CUresult=%d", (int)cr);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static inline uint64_t rt_fp8_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

/* Empirically autotunes up to RT_FP8_LT_HEURISTIC_MAX cuBLASLt FP8 candidates into a temporary scratch
 * output buffer (leaving caller's C/D untouched) once per cached shape on hardware FP8 GPUs outside capture.
 * Skipped under SET_DETERMINISTIC 1 so heuristic #0 stays bitwise reproducible across runs. */
static inline void rt_fp8_tune_entry(RtState *st, RtFp8LtEngine *eng, CUstream stream, RtFp8StreamSlot *slot,
                                     RtFp8CacheEntry *hit, CUdeviceptr lt_a_ptr, CUdeviceptr lt_b_ptr, float alpha) {
    if (st->deterministic) return;
    hit->tuned = true;
    if (!eng->has_hw_fp8 || st->cu.is_mock || hit->key.has_amax_d || !eng->ev_start || !eng->ev_stop ||
        !st->cu.cuEventRecord || !st->cu.cuEventSynchronize || !st->cu.cuEventElapsedTime)
        return;
    const char *dis = getenv("ALIEN_ML_FP8_LT_AUTOTUNE");
    if (dis && dis[0] == '0' && dis[1] == '\0') return;
    double flops = 2.0 * (double)hit->key.m * (double)hit->key.n * (double)hit->key.k;
    if (flops < 2.5e8) return;
    struct RtCublasLt *lt = st->cublaslt;
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
    int cnt = 0;
    if (lt->heuristic(lt->handle, hit->op, hit->la, hit->lb, hit->lc, hit->ld,
                      eng->fp8_pref, RT_FP8_LT_HEURISTIC_MAX, hs, &cnt) != CUBLAS_STATUS_SUCCESS || cnt <= 1)
        return;
    if (cnt > RT_FP8_LT_HEURISTIC_MAX) cnt = RT_FP8_LT_HEURISTIC_MAX;
    size_t d_eb = (hit->key.d_cu_dt == (int)CUDA_R_32F) ? 4u :
                  ((hit->key.d_cu_dt == (int)CUDA_R_16BF || hit->key.d_cu_dt == (int)CUDA_R_16F) ? 2u : 1u);
    size_t tune_bytes = (size_t)hit->key.m * (size_t)hit->key.n * d_eb;
    if (tune_bytes == 0 || tune_bytes > ((size_t)512 * 1024 * 1024)) return;
    CUdeviceptr tune_d = 0;
    if (st->cu.cuMemAlloc_v2(&tune_d, tune_bytes) != CUDA_SUCCESS || !tune_d) return;
    float zero_beta = 0.0f;
    const void *c_arg = (hit->key.c_cu_dt == hit->key.d_cu_dt) ? (const void *)(uintptr_t)tune_d : NULL;
    void *eager_ws = slot ? (void *)(uintptr_t)slot->workspace : NULL;
    int first_i = -1;
    for (int i = 0; i < cnt; ++i) {
        if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_FP8_LT_WORKSPACE_BYTES &&
            (!hs[i].workspace_size || eager_ws)) {
            first_i = i;
            break;
        }
    }
    if (first_i >= 0) {
        /* Hybrid accuracy/TDP sweep:
         *  - <= 5e11 FLOPs (e.g. 4096^3): 10-rep pre-warm + 1+6 batched screen + top-4 head-to-head median of 3
         *    batched timings (16 reps, always including first_i, replacing first_i only on >= 0.4% gain when
         *    first_i records a valid positive median; falls back to fastest valid finalist if first_i fails).
         *  - > 5e11 FLOPs (8192^3 / 8192x28672): ultra-lean top-8 candidate 1+1 screen + optional top-3
         *    head-to-head median of 3 across first_i and up to 2 challengers strictly faster than first_i
         *    (skipped when first_i wins Pass 1; otherwise replaces first_i only on >= 0.3% gain, 0.997x)
         *    so Blackwell GPUs stay cool while picking faster kernels. */
        uint64_t deadline = rt_fp8_now_ns() + RT_FP8_LT_TUNE_BUDGET_NS;
        int best_i = first_i;
        float best_ms = 1e30f;
        float first_ms = 1e30f;
        int top_i[4] = {first_i, -1, -1, -1};
        float top_ms[4] = {1e30f, 1e30f, 1e30f, 1e30f};
        int n_top = 0;
        if (flops <= 5.0e11) {
            /* Sub-ms shapes (e.g. 4096^3): pre-warm GPU clocks/L2 with 10 launches, then screen
             * all candidates (1+6 batched) to find top-4 finalists, then run head-to-head median-of-3
             * (16 batched reps) ALWAYS including first_i, replacing first_i only on >= 0.4% gain (0.996x)
             * when first_i records a valid positive median. */
            void *ws0 = hs[first_i].workspace_size ? eager_ws : NULL;
            for (int pw = 0; pw < 10; ++pw) {
                (void)lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                 (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                                 (void *)(uintptr_t)tune_d, hit->ld, &hs[first_i].algo, ws0,
                                 hs[first_i].workspace_size, stream);
            }
            (void)st->cu.cuStreamSynchronize(stream);
            const int probe_rep = 6;
            const int n_rep = 16;
            for (int i = first_i; i < cnt; ++i) {
                if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > RT_FP8_LT_WORKSPACE_BYTES) continue;
                if (hs[i].workspace_size && !eager_ws) continue;
                if (i > first_i && rt_fp8_now_ns() > deadline) break;
                void *ws = hs[i].workspace_size ? eager_ws : NULL;
                if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                               (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                               (void *)(uintptr_t)tune_d, hit->ld, &hs[i].algo, ws, hs[i].workspace_size,
                               stream) != CUBLAS_STATUS_SUCCESS)
                    continue;
                float p_ms = 0.0f;
                bool ok_p = (st->cu.cuEventRecord(eng->ev_start, stream) == CUDA_SUCCESS);
                for (int rr = 0; ok_p && rr < probe_rep; ++rr) {
                    if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                   (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                                   (void *)(uintptr_t)tune_d, hit->ld, &hs[i].algo, ws, hs[i].workspace_size,
                                   stream) != CUBLAS_STATUS_SUCCESS)
                        ok_p = false;
                }
                if (!ok_p || st->cu.cuEventRecord(eng->ev_stop, stream) != CUDA_SUCCESS ||
                    st->cu.cuEventSynchronize(eng->ev_stop) != CUDA_SUCCESS ||
                    st->cu.cuEventElapsedTime(&p_ms, eng->ev_start, eng->ev_stop) != CUDA_SUCCESS ||
                    !(p_ms > 0.0f && isfinite(p_ms)))
                    continue;
                float ms = p_ms / (float)probe_rep;
                if (n_top < 4 || ms < top_ms[n_top - 1]) {
                    int pos = n_top < 4 ? n_top++ : 3;
                    while (pos > 0 && ms < top_ms[pos - 1]) {
                        top_ms[pos] = top_ms[pos - 1];
                        top_i[pos] = top_i[pos - 1];
                        --pos;
                    }
                    top_ms[pos] = ms;
                    top_i[pos] = i;
                }
            }
            bool has_first = false;
            for (int k = 0; k < n_top; ++k) if (top_i[k] == first_i) has_first = true;
            if (!has_first) {
                if (n_top < 4) top_i[n_top++] = first_i;
                else top_i[3] = first_i;
            }
            for (int k = 0; k < n_top; ++k) {
                int ci = top_i[k];
                if (ci < 0) continue;
                void *ws = hs[ci].workspace_size ? eager_ws : NULL;
                if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                               (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                               (void *)(uintptr_t)tune_d, hit->ld, &hs[ci].algo, ws, hs[ci].workspace_size,
                               stream) != CUBLAS_STATUS_SUCCESS)
                    continue;
                float ms_s[3];
                bool ok_c = true;
                for (int s = 0; ok_c && s < 3; ++s) {
                    if (st->cu.cuEventRecord(eng->ev_start, stream) != CUDA_SUCCESS) { ok_c = false; break; }
                    for (int rr = 0; rr < n_rep; ++rr) {
                        if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                       (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                                       (void *)(uintptr_t)tune_d, hit->ld, &hs[ci].algo, ws, hs[ci].workspace_size,
                                       stream) != CUBLAS_STATUS_SUCCESS) {
                            ok_c = false; break;
                        }
                    }
                    if (!ok_c || st->cu.cuEventRecord(eng->ev_stop, stream) != CUDA_SUCCESS ||
                        st->cu.cuEventSynchronize(eng->ev_stop) != CUDA_SUCCESS ||
                        st->cu.cuEventElapsedTime(&ms_s[s], eng->ev_start, eng->ev_stop) != CUDA_SUCCESS ||
                        !(ms_s[s] > 0.0f && isfinite(ms_s[s]))) {
                        ok_c = false; break;
                    }
                    ms_s[s] /= (float)n_rep;
                }
                if (!ok_c) continue;
                if (ms_s[0] > ms_s[1]) { float t = ms_s[0]; ms_s[0] = ms_s[1]; ms_s[1] = t; }
                if (ms_s[1] > ms_s[2]) { float t = ms_s[1]; ms_s[1] = ms_s[2]; ms_s[2] = t; }
                if (ms_s[0] > ms_s[1]) { float t = ms_s[0]; ms_s[0] = ms_s[1]; ms_s[1] = t; }
                if (ci == first_i && ms_s[1] > 0.0f) first_ms = ms_s[1];
                if (ms_s[1] > 0.0f && ms_s[1] < best_ms) { best_ms = ms_s[1]; best_i = ci; }
            }
            if (best_i != first_i && first_ms < 1e29f && !(best_ms < first_ms * 0.996f)) {
                best_i = first_i;
            }
        } else {
            /* Ultra-lean low-TDP sweep for > 5e11 FLOPs (e.g. 8192^3 / 8192x28672):
             *  Pass 1: 1 warmup + 1 timed screen across top-8 candidates, recording first_i's screen time
             *          and tracking up to 2 challengers strictly faster than first_i.
             *  Pass 2: only if a challenger beat first_i in Pass 1, run head-to-head median-of-3
             *          (overall top-3 finalists: first_i + up to 2 fastest challengers), replacing first_i
             *          only on >= 0.3% gain (0.997x). When first_i is already #1 in Pass 1, skips Pass 2
             *          completely so Blackwell stays cool. */
            int lim_cnt = cnt > 8 ? 8 : cnt;
            float first_scr_ms = 1e30f;
            best_i = -1;
            for (int i = first_i; i < lim_cnt; ++i) {
                if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > RT_FP8_LT_WORKSPACE_BYTES) continue;
                if (hs[i].workspace_size && !eager_ws) continue;
                if (i > first_i && rt_fp8_now_ns() > deadline) break;
                void *ws = hs[i].workspace_size ? eager_ws : NULL;
                if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                               (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                               (void *)(uintptr_t)tune_d, hit->ld, &hs[i].algo, ws, hs[i].workspace_size,
                               stream) != CUBLAS_STATUS_SUCCESS)
                    continue;
                float ms = 0.0f;
                if (st->cu.cuEventRecord(eng->ev_start, stream) != CUDA_SUCCESS ||
                    lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                               (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                               (void *)(uintptr_t)tune_d, hit->ld, &hs[i].algo, ws, hs[i].workspace_size,
                               stream) != CUBLAS_STATUS_SUCCESS ||
                    st->cu.cuEventRecord(eng->ev_stop, stream) != CUDA_SUCCESS ||
                    st->cu.cuEventSynchronize(eng->ev_stop) != CUDA_SUCCESS ||
                    st->cu.cuEventElapsedTime(&ms, eng->ev_start, eng->ev_stop) != CUDA_SUCCESS ||
                    !(ms > 0.0f && isfinite(ms)))
                    continue;
                if (i > first_i && rt_fp8_now_ns() > deadline) break;
                if (i == first_i) { first_scr_ms = ms; best_i = first_i; }
                if (n_top < 3 || ms < top_ms[n_top - 1]) {
                    int pos = n_top < 3 ? n_top++ : 2;
                    while (pos > 0 && ms < top_ms[pos - 1]) {
                        top_ms[pos] = top_ms[pos - 1];
                        top_i[pos] = top_i[pos - 1];
                        --pos;
                    }
                    top_ms[pos] = ms;
                    top_i[pos] = i;
                }
            }
            bool need_h2h = (n_top > 0 && top_i[0] != first_i &&
                             (first_scr_ms >= 1e29f || top_ms[0] < first_scr_ms * 0.997f));
            if (need_h2h) {
                /* If first_i failed Pass 1, promote top_i[0] as the validated baseline instead of
                 * pitting challengers against a failing baseline or caching an unvalidated plan. */
                int base_idx = (first_scr_ms >= 1e29f) ? top_i[0] : first_i;
                void *ws0 = hs[base_idx].workspace_size ? eager_ws : NULL;
                int n_rep_h2h = (flops > 1.5e12) ? 3 : 6;
                float best_gain = 1.020f;
                best_i = base_idx;
                for (int k = 0; k < n_top; ++k) {
                    int ci = top_i[k];
                    if (ci < 0 || ci == base_idx) continue;
                    if (rt_fp8_now_ns() > deadline) break;
                    void *wsc = hs[ci].workspace_size ? eager_ws : NULL;
                    float ra[4], rb[4];
                    bool ok_c = true;
                    for (int r = 0; ok_c && r < 2; ++r) {
                        const int seq[4] = {base_idx, ci, ci, base_idx};
                        for (int q = 0; ok_c && q < 4; ++q) {
                            if (rt_fp8_now_ns() > deadline) { ok_c = false; break; }
                            int idx = seq[q];
                            void *ws = (idx == base_idx) ? ws0 : wsc;
                            float ms_q = 0.0f;
                            if (st->cu.cuEventRecord(eng->ev_start, stream) != CUDA_SUCCESS) { ok_c = false; break; }
                            for (int rr = 0; rr < n_rep_h2h; ++rr) {
                                if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                               (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zero_beta, c_arg, hit->lc,
                                               (void *)(uintptr_t)tune_d, hit->ld, &hs[idx].algo, ws, hs[idx].workspace_size,
                                               stream) != CUBLAS_STATUS_SUCCESS) {
                                    ok_c = false; break;
                                }
                            }
                            if (!ok_c || st->cu.cuEventRecord(eng->ev_stop, stream) != CUDA_SUCCESS ||
                                st->cu.cuEventSynchronize(eng->ev_stop) != CUDA_SUCCESS ||
                                rt_fp8_now_ns() > deadline ||
                                st->cu.cuEventElapsedTime(&ms_q, eng->ev_start, eng->ev_stop) != CUDA_SUCCESS ||
                                !(ms_q > 0.0f && isfinite(ms_q))) {
                                ok_c = false; break;
                            }
                            if (q == 0) ra[r * 2] = ms_q;
                            else if (q == 1) rb[r * 2] = ms_q;
                            else if (q == 2) rb[r * 2 + 1] = ms_q;
                            else ra[r * 2 + 1] = ms_q;
                        }
                    }
                    if (!ok_c) continue;
                    for (int a = 0; a < 4; ++a) for (int b = a + 1; b < 4; ++b) {
                        if (ra[a] > ra[b]) { float t = ra[a]; ra[a] = ra[b]; ra[b] = t; }
                        if (rb[a] > rb[b]) { float t = rb[a]; rb[a] = rb[b]; rb[b] = t; }
                    }
                    float gain = (ra[1] + ra[2]) / (rb[1] + rb[2]);
                    if (gain > best_gain) { best_gain = gain; best_i = ci; }
                }
            }
        }
        if (best_i >= 0) {
            hit->algo = hs[best_i].algo;
            hit->ws_bytes = hs[best_i].workspace_size;
        }
    }
    (void)st->cu.cuStreamSynchronize(stream);
    (void)st->cu.cuMemFree_v2(tune_d);
}

static inline bool rt_fp8_bind_and_run_lt(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                          RtFp8StreamSlot *slot, bool capturing, uint64_t ext_capture_id,
                                          RtFp8CacheEntry *hit,
                                          CUdeviceptr lt_a_ptr, CUdeviceptr lt_b_ptr,
                                          CUdeviceptr c_ptr, CUdeviceptr d_ptr,
                                          CUdeviceptr bias_ptr,
                                          CUdeviceptr sc_b_ptr, CUdeviceptr sc_a_ptr,
                                          CUdeviceptr sc_c_ptr, CUdeviceptr sc_d_ptr,
                                          CUdeviceptr amax_d_ptr,
                                          float alpha, float beta,
                                          char *ec, char *eb, size_t ez) {
    struct RtCublasLt *lt = st->cublaslt;
    if (hit->key.has_bias) {
        const void *p = (const void *)(uintptr_t)bias_ptr;
        if (lt->op_set(hit->op, RT_LT_DESC_BIAS_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind BIAS_POINTER failed");
            return false;
        }
    }
    if (hit->key.has_b_sc) {
        const void *p = (const void *)(uintptr_t)sc_b_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind A_SCALE_POINTER failed");
            return false;
        }
    }
    if (hit->key.has_a_sc) {
        const void *p = (const void *)(uintptr_t)sc_a_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind B_SCALE_POINTER failed");
            return false;
        }
    }
    if (hit->key.has_c_sc) {
        const void *p = (const void *)(uintptr_t)sc_c_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_C_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind C_SCALE_POINTER failed");
            return false;
        }
    }
    if (hit->key.has_d_sc) {
        const void *p = (const void *)(uintptr_t)sc_d_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind D_SCALE_POINTER failed");
            return false;
        }
    }
    if (hit->key.has_amax_d) {
        void *p = (void *)(uintptr_t)amax_d_ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt bind AMAX_D_POINTER failed");
            return false;
        }
    }

    if (!capturing && !hit->tuned && !st->deterministic) {
        rt_fp8_tune_entry(st, eng, stream, slot, hit, lt_a_ptr, lt_b_ptr, alpha);
    }

    const RtLtAlgo *algo = st->deterministic ? &hit->det_algo : &hit->algo;
    size_t ws_bytes = st->deterministic ? hit->det_ws_bytes : hit->ws_bytes;
    CUdeviceptr ws_ptr = 0;
    if (ws_bytes > 0) {
        ws_ptr = rt_fp8_pick_workspace(st, eng, slot, capturing, ext_capture_id);
        if (!ws_ptr) {
            if (hit->has_no_ws) {
                algo = &hit->no_ws_algo;
                ws_bytes = 0;
            } else {
                rt_cgraph_mark_failed(st);
                rt_fp8_set_err(ec, eb, ez, capturing ? "ERR_CAPTURE" : "ERR_CUDA",
                               "cuBLASLt FP8 workspace unavailable");
                return false;
            }
        }
    }

    /* cuBLASLt permits C = NULL whenever beta == 0; when D is FP8 and C_type is BF16/FP16,
     * pass NULL rather than aliasing d_ptr with a mismatched layout dtype. */
    const void *c_arg = (beta != 0.0f) ? (const void *)(uintptr_t)c_ptr :
                        (hit->key.c_cu_dt == hit->key.d_cu_dt ? (const void *)(uintptr_t)d_ptr : NULL);
    cublasStatus_t s = lt->matmul(
        lt->handle, hit->op,
        &alpha,
        (const void *)(uintptr_t)lt_a_ptr, hit->la,
        (const void *)(uintptr_t)lt_b_ptr, hit->lb,
        &beta,
        c_arg, hit->lc,
        (void *)(uintptr_t)d_ptr, hit->ld,
        algo, (void *)(uintptr_t)ws_ptr, ws_bytes, stream);
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (ec) strcpy(ec, "ERR_CUDA");
        if (eb && ez) snprintf(eb, ez, "cuBLASLt FP8 matmul failed: status=%d", (int)s);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* Full validation + dispatch for FP8 GEMM:
 *   D[M, N] = act(alpha * scale(op(A) @ op(B)) + beta * C + bias[N]) * d_scale_inv
 * plus optional amax_d[1] and per-row row_amax_d[M]. */
static inline CUresult rt_cuda_sm90a_dense_fp8_gemm(
    RtState *st, CUdeviceptr a_ptr, CUdeviceptr b_ptr, CUdeviceptr d_ptr,
    CUdeviceptr sc_a_ptr, CUdeviceptr sc_b_ptr, int64_t M, int64_t N, int64_t K, float alpha);

static inline bool rt_fp8_lt_gemm_ex_cap(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *desc,
                                         bool force_capturing, char *ec, char *eb, size_t ez) {
    if (!st || !eng || !desc) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "rt_fp8_lt_gemm_ex: NULL argument");
        return false;
    }
    if (!eng->initialized) {
        if (force_capturing || rt_fp8_driver_is_capturing(st)) {
            rt_fp8_set_err(ec, eb, ez, "ERR_CAPTURE", "rt_fp8_lt_gemm_ex: engine uninitialized during capture");
            return false;
        }
        if (!rt_fp8_lt_engine_init(st, eng, eb, ez)) {
            if (ec) strcpy(ec, "ERR_CUDA");
            return false;
        }
    }
    if (desc->m <= 0 || desc->n <= 0 || desc->k <= 0 ||
        desc->m > INT_MAX || desc->n > INT_MAX || desc->k > INT_MAX) {
        rt_fp8_set_err(ec, eb, ez, "BAD_SHAPE", "FP8 GEMM dimensions must be in [1, INT_MAX]");
        return false;
    }
    if (!rt_fp8_is_fp8_dt(desc->a_dtype) || !rt_fp8_is_fp8_dt(desc->b_dtype)) {
        rt_fp8_set_err(ec, eb, ez, "BAD_DTYPE", "FP8 GEMM inputs must be E4M3 or E5M2");
        return false;
    }
    if (desc->a_dtype == RT_FP8_DT_E5M2 && desc->b_dtype == RT_FP8_DT_E5M2) {
        rt_fp8_set_err(ec, eb, ez, "BAD_DTYPE", "E5M2 x E5M2 is unsupported on FP8 tensor cores");
        return false;
    }
    size_t d_eb = rt_fp8_elem_bytes(desc->d_dtype);
    if (d_eb == 0) {
        rt_fp8_set_err(ec, eb, ez, "BAD_DTYPE", "invalid FP8 GEMM output dtype");
        return false;
    }
    if ((unsigned)desc->epilogue > (unsigned)RT_FP8_EPI_SILU_BIAS) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "invalid FP8 GEMM epilogue");
        return false;
    }
    if ((unsigned)desc->scale_mode > (unsigned)RT_FP8_SCALE_ROWWISE) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "invalid FP8 GEMM scale_mode");
        return false;
    }
    if (!isfinite(desc->alpha) || !isfinite(desc->beta)) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM alpha and beta must be finite");
        return false;
    }
    if (!desc->a_ptr || !desc->b_ptr || !desc->d_ptr) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM a_ptr/b_ptr/d_ptr must be non-NULL");
        return false;
    }
    if (desc->d_ptr == desc->a_ptr || desc->d_ptr == desc->b_ptr ||
        (desc->bias_ptr && desc->d_ptr == desc->bias_ptr) ||
        (desc->scale_a_ptr && desc->d_ptr == desc->scale_a_ptr) ||
        (desc->scale_b_ptr && desc->d_ptr == desc->scale_b_ptr) ||
        (desc->scale_c_ptr && desc->d_ptr == desc->scale_c_ptr) ||
        (desc->scale_d_ptr && desc->d_ptr == desc->scale_d_ptr) ||
        (desc->amax_d_ptr && (desc->amax_d_ptr == desc->d_ptr || desc->amax_d_ptr == desc->a_ptr ||
                              desc->amax_d_ptr == desc->b_ptr || desc->amax_d_ptr == desc->c_ptr ||
                              desc->amax_d_ptr == desc->bias_ptr || desc->amax_d_ptr == desc->scale_a_ptr ||
                              desc->amax_d_ptr == desc->scale_b_ptr || desc->amax_d_ptr == desc->scale_c_ptr ||
                              desc->amax_d_ptr == desc->scale_d_ptr || desc->amax_d_ptr == desc->row_amax_d_ptr)) ||
        (desc->row_amax_d_ptr && (desc->row_amax_d_ptr == desc->d_ptr || desc->row_amax_d_ptr == desc->a_ptr ||
                                  desc->row_amax_d_ptr == desc->b_ptr || desc->row_amax_d_ptr == desc->c_ptr ||
                                  desc->row_amax_d_ptr == desc->bias_ptr || desc->row_amax_d_ptr == desc->scale_a_ptr ||
                                  desc->row_amax_d_ptr == desc->scale_b_ptr || desc->row_amax_d_ptr == desc->scale_c_ptr ||
                                  desc->row_amax_d_ptr == desc->scale_d_ptr))) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM writable output must not alias another operand");
        return false;
    }
    if ((desc->d_ptr & (d_eb - 1)) != 0) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM d_ptr misaligned for output dtype");
        return false;
    }
    if (desc->beta != 0.0f && (!desc->c_ptr || (desc->c_ptr & (d_eb - 1)) != 0)) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM beta != 0 requires aligned non-NULL c_ptr");
        return false;
    }
    bool has_bias = rt_fp8_epi_has_bias(desc->epilogue);
    if (has_bias) {
        size_t b_eb = rt_fp8_elem_bytes(desc->bias_dtype);
        if (b_eb < 2 || !desc->bias_ptr || (desc->bias_ptr & (b_eb - 1)) != 0) {
            rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 GEMM bias requires aligned BF16/FP16/F32 bias_ptr");
            return false;
        }
    }
    if (desc->scale_mode == RT_FP8_SCALE_ROWWISE && (!desc->scale_a_ptr || !desc->scale_b_ptr)) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "ROWWISE scaling requires non-NULL scale_a_ptr[M] and scale_b_ptr[N]");
        return false;
    }
    if ((desc->scale_a_ptr & 3) || (desc->scale_b_ptr & 3) || (desc->scale_c_ptr & 3) ||
        (desc->scale_d_ptr & 3) || (desc->amax_d_ptr & 3) || (desc->row_amax_d_ptr & 3)) {
        rt_fp8_set_err(ec, eb, ez, "BAD_ARGS", "FP8 scale and amax pointers must be 4-byte aligned");
        return false;
    }

    int64_t mk = 0, nk = 0, mn = 0;
    if (__builtin_mul_overflow(desc->m, desc->k, &mk) ||
        __builtin_mul_overflow(desc->n, desc->k, &nk) ||
        __builtin_mul_overflow(desc->m, desc->n, &mn)) {
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 GEMM element count overflow");
        return false;
    }

    CUstream stream = st->cu.stream;
    uint64_t ext_capture_id = 0;
    bool capturing = rt_fp8_get_capture_state(st, eng, stream, &ext_capture_id) || force_capturing;
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, capturing, eb, ez);
    if (!slot) {
        if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return false;
    }
    rt_fp8_warm_graph_pool(st, eng, capturing);

    /* Ensure A_nt[M, K] and B_nt[N, K] row-major (required for TN cuBLASLt). */
    bool need_tr_a = (desc->trans_a != 0);
    bool need_tr_b = (desc->trans_b == 0);
    size_t tr_a_bytes = need_tr_a ? (((size_t)mk + 255u) & ~(size_t)255u) : 0u;
    size_t tr_b_bytes = need_tr_b ? (((size_t)nk + 255u) & ~(size_t)255u) : 0u;

    /* Check alignment/shape eligibility for native hardware FP8 cuBLASLt. */
    bool hw_fp8_ok = eng->has_hw_fp8 &&
                     ((desc->k & 15) == 0) &&
                     (((size_t)desc->n * d_eb) % 16 == 0) &&
                     ((desc->a_ptr & 15) == 0 || need_tr_a) &&
                     ((desc->b_ptr & 15) == 0 || need_tr_b) &&
                     ((desc->d_ptr & 15) == 0) &&
                     (desc->beta == 0.0f || (desc->c_ptr & 15) == 0);

    bool d_is_fp8 = rt_fp8_is_fp8_dt(desc->d_dtype);
    /* cuBLASLt FP8 bias rules: BF16/FP16 D require matching bias type; F32 D supports BF16 bias only;
     * FP8 D supports BF16 or FP16 bias; bias_ptr must be 16-byte aligned. F32 bias, mismatched
     * combinations, or element-only aligned bias_ptr route through Fast Path 3. */
    bool bias_lt_ok = !has_bias ||
                      (((desc->bias_ptr & 15) == 0) &&
                       ((desc->d_dtype == RT_FP8_DT_BF16 || desc->d_dtype == RT_FP8_DT_FP16)
                        ? (desc->bias_dtype == desc->d_dtype)
                        : (desc->d_dtype == RT_FP8_DT_F32
                           ? (desc->bias_dtype == RT_FP8_DT_BF16)
                           : (desc->bias_dtype == RT_FP8_DT_BF16 || desc->bias_dtype == RT_FP8_DT_FP16))));
    bool scale_lt_ok = (desc->scale_mode == RT_FP8_SCALE_NONE) ||
                       (desc->scale_mode == RT_FP8_SCALE_TENSOR) ||
                       (desc->scale_mode == RT_FP8_SCALE_ROWWISE && eng->has_native_outer_vec &&
                        ((desc->scale_a_ptr & 15) == 0) && ((desc->scale_b_ptr & 15) == 0));
    bool silu = rt_fp8_epi_has_silu(desc->epilogue);

    /* Attempt Fast Path 1/2: native cuBLASLt FP8 directly into d_ptr (zero F32 scratch).
     * Route SiLU / amax / row_amax on reduced-precision BF16/FP16 D through Fast Path 3 (FP32
     * accumulator -> single-pass post-epilogue) so SiLU never double-rounds and FP16 overflow never
     * poisons amax with +Inf. F32 D has zero rounding loss, and FP8 D uses native FP32 AMAX_D. */
    bool can_direct_d = hw_fp8_ok && scale_lt_ok && bias_lt_ok &&
                        !(d_is_fp8 && desc->beta != 0.0f) &&
                        !(silu && desc->d_dtype != RT_FP8_DT_F32) &&
                        !(desc->row_amax_d_ptr != 0 && desc->d_dtype != RT_FP8_DT_F32) &&
                        !(!d_is_fp8 && desc->amax_d_ptr != 0 && desc->d_dtype != RT_FP8_DT_F32);

    if (can_direct_d) {
        bool native_amax = (d_is_fp8 && desc->amax_d_ptr != 0);
        int c_cu_dt = (int)rt_fp8_to_cuda_dt(desc->d_dtype);
        if (d_is_fp8 && desc->beta == 0.0f) {
            c_cu_dt = (has_bias && desc->bias_dtype == RT_FP8_DT_FP16) ? (int)CUDA_R_16F : (int)CUDA_R_16BF;
        }
        RtFp8CacheKey ck;
        memset(&ck, 0, sizeof(ck));
        ck.m = (int)desc->m; ck.n = (int)desc->n; ck.k = (int)desc->k;
        ck.a_cu_dt = (int)rt_fp8_to_cuda_dt(desc->a_dtype);
        ck.b_cu_dt = (int)rt_fp8_to_cuda_dt(desc->b_dtype);
        ck.c_cu_dt = c_cu_dt;
        ck.d_cu_dt = (int)rt_fp8_to_cuda_dt(desc->d_dtype);
        ck.bias_cu_dt = has_bias ? (int)rt_fp8_to_cuda_dt(desc->bias_dtype) : -1;
        ck.lt_epilogue = rt_fp8_to_lt_epilogue(desc->epilogue);
        ck.lt_scale_mode = (desc->scale_mode == RT_FP8_SCALE_ROWWISE)
                           ? RT_FP8_LT_SCALE_OUTER_VEC_32F : RT_FP8_LT_SCALE_SCALAR_32F;
        ck.fast_accum = desc->fast_accum ? 1 : 0;
        ck.has_a_sc = (desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_a_ptr != 0) ? 1u : 0u;
        ck.has_b_sc = (desc->scale_mode != RT_FP8_SCALE_NONE && desc->scale_b_ptr != 0) ? 1u : 0u;
        ck.has_c_sc = (d_is_fp8 && desc->beta != 0.0f && desc->scale_c_ptr != 0) ? 1u : 0u;
        ck.has_d_sc = (d_is_fp8 && desc->scale_d_ptr != 0) ? 1u : 0u;
        ck.has_amax_d = native_amax ? 1u : 0u;
        ck.has_bias = has_bias ? 1u : 0u;

        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &ck);
        if (hit && hit->valid) {
            size_t scr_need = tr_a_bytes + tr_b_bytes;
            CUdeviceptr scr = scr_need
                ? rt_fp8_ensure_scratch(st, eng, slot, scr_need, capturing, ext_capture_id, eb, ez) : 0;
            if (scr_need && !scr) {
                if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
                return false;
            }
            CUdeviceptr a_nt = desc->a_ptr;
            CUdeviceptr b_nt = desc->b_ptr;
            if (need_tr_a) {
                a_nt = scr;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, a_nt, desc->k, desc->m, ec, eb, ez))
                    return false;
            }
            if (need_tr_b) {
                b_nt = scr + tr_a_bytes;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, b_nt, desc->k, desc->n, ec, eb, ez))
                    return false;
            }
            /* Fast-accum persistent Hopper sm_90a WGMMA + TMA Store path: gated strictly on
             * desc->fast_accum != 0 so fast_accum == 0 preserves full FP32 accumulation precision. */
            if (!st->deterministic && desc->fast_accum != 0 && st->cu.sm90a_wgmma &&
                desc->a_dtype == RT_FP8_DT_E4M3 && desc->b_dtype == RT_FP8_DT_E4M3 &&
                desc->d_dtype == RT_FP8_DT_BF16 && desc->epilogue == RT_FP8_EPI_NONE &&
                desc->beta == 0.0f && desc->scale_mode == RT_FP8_SCALE_TENSOR &&
                !desc->scale_c_ptr && !desc->scale_d_ptr && !desc->amax_d_ptr && !desc->row_amax_d_ptr &&
                desc->m >= 2048 && desc->n >= 2048 && desc->k >= 2048 &&
                (desc->k & 127LL) == 0LL && (desc->n & 63LL) == 0LL) {
                CUresult gr = rt_cuda_sm90a_dense_fp8_gemm(st, a_nt, b_nt, desc->d_ptr,
                                                           desc->scale_a_ptr, desc->scale_b_ptr,
                                                           desc->m, desc->n, desc->k, desc->alpha);
                if (gr == CUDA_SUCCESS) {
                    st->cuda_launches++;
                    return true;
                }
                if (capturing && gr != (CUresult)-1) {
                    if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                    if (ec) strcpy(ec, "ERR_CUDA");
                    if (eb && ez > 0) snprintf(eb, ez, "sm90a dense FP8 GEMM launch failed during capture (%d)", (int)gr);
                    return false;
                }
            }
            if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_capture_id, hit,
                                        b_nt, a_nt, desc->c_ptr, desc->d_ptr,
                                        desc->bias_ptr, desc->scale_b_ptr, desc->scale_a_ptr,
                                        desc->scale_c_ptr, desc->scale_d_ptr,
                                        native_amax ? desc->amax_d_ptr : 0,
                                        desc->alpha, desc->beta, ec, eb, ez))
                return false;

            bool need_post_amax = (!native_amax && desc->amax_d_ptr != 0) || (desc->row_amax_d_ptr != 0);
            if (!silu && !need_post_amax) {
                eng->calls_native_lt++;
                return true;
            }
            /* Fast Path 2: single-pass in-place SILU and/or amax on F32 d_ptr (zero F32 scratch!). */
            RtFp8Epilogue post_epi = silu ? RT_FP8_EPI_SILU : RT_FP8_EPI_NONE;
            if (!rt_fp8_launch_post_epilogue(st, eng, stream, desc->d_ptr, desc->d_dtype, desc,
                                             false, false, silu, post_epi,
                                             !native_amax && desc->amax_d_ptr != 0,
                                             desc->row_amax_d_ptr != 0, ec, eb, ez))
                return false;
            eng->calls_native_lt_post++;
            return true;
        }
        /* Heuristic miss on direct path: zero GPU work launched; fall through cleanly to Fast Path 3. */
    }

    /* Fast Path 3 (hw FP8 -> F32 scratch) OR Universal Ampere sm_80 Fallback (FP8->F32 + cuBLASLt F32). */
    size_t acc_bytes = 0, a_f32_bytes = 0, b_f32_bytes = 0;
    if ((size_t)mn > (SIZE_MAX - 256u) / 4u ||
        (size_t)mk > (SIZE_MAX - 256u) / 4u ||
        (size_t)nk > (SIZE_MAX - 256u) / 4u) {
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
        return false;
    }
    acc_bytes = (((size_t)mn * 4u) + 255u) & ~(size_t)255u;

    bool try_hw_f32 = eng->has_hw_fp8 && ((desc->k & 15) == 0) && ((desc->n & 3) == 0) &&
                      ((desc->a_ptr & 15) == 0 || need_tr_a) &&
                      ((desc->b_ptr & 15) == 0 || need_tr_b);

    if (try_hw_f32) {
        RtFp8CacheKey ck;
        memset(&ck, 0, sizeof(ck));
        ck.m = (int)desc->m; ck.n = (int)desc->n; ck.k = (int)desc->k;
        ck.a_cu_dt = (int)rt_fp8_to_cuda_dt(desc->a_dtype);
        ck.b_cu_dt = (int)rt_fp8_to_cuda_dt(desc->b_dtype);
        ck.c_cu_dt = (int)CUDA_R_32F; ck.d_cu_dt = (int)CUDA_R_32F;
        ck.bias_cu_dt = -1; ck.lt_epilogue = (uint32_t)RT_LT_NONE;
        ck.lt_scale_mode = RT_FP8_LT_SCALE_SCALAR_32F;
        ck.fast_accum = desc->fast_accum ? 1 : 0;

        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &ck);
        if (hit && hit->valid) {
            size_t scr_need = 0;
            if (__builtin_add_overflow(tr_a_bytes, tr_b_bytes, &scr_need) ||
                __builtin_add_overflow(scr_need, acc_bytes, &scr_need)) {
                rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
                return false;
            }
            CUdeviceptr scr = rt_fp8_ensure_scratch(st, eng, slot, scr_need, capturing, ext_capture_id, eb, ez);
            if (!scr) {
                if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
                return false;
            }
            CUdeviceptr a_nt = desc->a_ptr, b_nt = desc->b_ptr;
            if (need_tr_a) {
                a_nt = scr;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, a_nt, desc->k, desc->m, ec, eb, ez))
                    return false;
            }
            if (need_tr_b) {
                b_nt = scr + tr_a_bytes;
                if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, b_nt, desc->k, desc->n, ec, eb, ez))
                    return false;
            }
            CUdeviceptr acc_ptr = scr + tr_a_bytes + tr_b_bytes;
            if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_capture_id, hit,
                                        b_nt, a_nt, acc_ptr, acc_ptr, 0, 0, 0, 0, 0, 0,
                                        1.0f, 0.0f, ec, eb, ez))
                return false;
            if (!rt_fp8_launch_post_epilogue(st, eng, stream, acc_ptr, RT_FP8_DT_F32, desc,
                                             has_bias, true, true, desc->epilogue,
                                             desc->amax_d_ptr != 0, desc->row_amax_d_ptr != 0,
                                             ec, eb, ez))
                return false;
            eng->calls_native_lt_post++;
            return true;
        }
    }

    /* Universal fallback (sm_80 Ampere OR odd unaligned dimensions):
     * resolve F32 cuBLASLt heuristic BEFORE allocating/launching any kernels so a miss leaves zero
     * partial work on the stream or in a captured graph. */
    RtFp8CacheKey ck_f32;
    memset(&ck_f32, 0, sizeof(ck_f32));
    ck_f32.m = (int)desc->m; ck_f32.n = (int)desc->n; ck_f32.k = (int)desc->k;
    ck_f32.a_cu_dt = (int)CUDA_R_32F; ck_f32.b_cu_dt = (int)CUDA_R_32F;
    ck_f32.c_cu_dt = (int)CUDA_R_32F; ck_f32.d_cu_dt = (int)CUDA_R_32F;
    ck_f32.bias_cu_dt = -1; ck_f32.lt_epilogue = (uint32_t)RT_LT_NONE;
    ck_f32.lt_scale_mode = RT_FP8_LT_SCALE_SCALAR_32F; ck_f32.fast_accum = 0;

    RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &ck_f32);
    if (!hit || !hit->valid) {
        rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt F32 fallback heuristic unavailable");
        return false;
    }

    a_f32_bytes = (((size_t)mk * 4u) + 255u) & ~(size_t)255u;
    b_f32_bytes = (((size_t)nk * 4u) + 255u) & ~(size_t)255u;
    size_t tot_scr = 0;
    if (__builtin_add_overflow(tr_a_bytes, tr_b_bytes, &tot_scr) ||
        __builtin_add_overflow(tot_scr, a_f32_bytes, &tot_scr) ||
        __builtin_add_overflow(tot_scr, b_f32_bytes, &tot_scr) ||
        __builtin_add_overflow(tot_scr, acc_bytes, &tot_scr)) {
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 fallback scratch size overflow");
        return false;
    }
    CUdeviceptr scr = rt_fp8_ensure_scratch(st, eng, slot, tot_scr, capturing, ext_capture_id, eb, ez);
    if (!scr) {
        if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return false;
    }
    CUdeviceptr a_nt = desc->a_ptr, b_nt = desc->b_ptr;
    if (need_tr_a) {
        a_nt = scr;
        if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, a_nt, desc->k, desc->m, ec, eb, ez))
            return false;
    }
    if (need_tr_b) {
        b_nt = scr + tr_a_bytes;
        if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, b_nt, desc->k, desc->n, ec, eb, ez))
            return false;
    }
    CUdeviceptr a_f32 = scr + tr_a_bytes + tr_b_bytes;
    CUdeviceptr b_f32 = a_f32 + a_f32_bytes;
    CUdeviceptr acc_f32 = b_f32 + b_f32_bytes;

    if (!rt_fp8_launch_dequant_f32(st, eng, stream, a_nt, a_f32, mk, desc->a_dtype == RT_FP8_DT_E5M2, ec, eb, ez) ||
        !rt_fp8_launch_dequant_f32(st, eng, stream, b_nt, b_f32, nk, desc->b_dtype == RT_FP8_DT_E5M2, ec, eb, ez))
        return false;

    if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_capture_id, hit,
                                b_f32, a_f32, acc_f32, acc_f32, 0, 0, 0, 0, 0, 0,
                                1.0f, 0.0f, ec, eb, ez))
        return false;
    if (!rt_fp8_launch_post_epilogue(st, eng, stream, acc_f32, RT_FP8_DT_F32, desc,
                                     has_bias, true, true, desc->epilogue,
                                     desc->amax_d_ptr != 0, desc->row_amax_d_ptr != 0,
                                     ec, eb, ez))
        return false;
    eng->calls_f32_fallback++;
    return true;
}

static inline bool rt_fp8_lt_gemm_ex(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *desc,
                                     char *ec, char *eb, size_t ez) {
    return rt_fp8_lt_gemm_ex_cap(st, eng, desc, false, ec, eb, ez);
}

/* Live cuBLASLt FP8 ABI self-test: verifies real libcublasLt accepts every FP8
 * descriptor, attribute ID, layout dtype (E4M3, E5M2, BF16, FP16, F32), epilogue,
 * fast_accum, scale/amax pointer attribute, and 32 MiB workspace preference.
 * Runs cleanly on ANY CUDA GPU (Ampere, Ada, Hopper, Blackwell). */
static inline bool rt_fp8_lt_probe_desc_abi(RtState *st, RtFp8LtEngine *eng, char *errbuf, size_t errsz) {
    if (!eng || !eng->initialized) {
        if (!rt_fp8_lt_engine_init(st, eng, errbuf, errsz)) return false;
    }
    struct RtCublasLt *lt = st->cublaslt;
    const void *dummy = (const void *)(uintptr_t)256;
    const int32_t tr_t = CUBLAS_OP_T, tr_n = CUBLAS_OP_N, bdt = (int32_t)CUDA_R_16BF;
    const int8_t fa = 1;
    const uint32_t epis[4] = {(uint32_t)RT_LT_NONE, (uint32_t)RT_LT_BIAS,
                               (uint32_t)RT_LT_RELU_BIAS, (uint32_t)RT_LT_GELU_BIAS};
    const cudaDataType_t a_dts[3] = {RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2};
    const cudaDataType_t b_dts[3] = {RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2, RT_FP8_CUDA_R_8F_E4M3};
    const cudaDataType_t d_dts[5] = {CUDA_R_16BF, CUDA_R_16F, CUDA_R_32F,
                                      RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2};

    for (int p = 0; p < 3; ++p) {
        for (int di = 0; di < 5; ++di) {
            RtLtOp op = NULL;
            RtLtLayout la = NULL, lb = NULL, ld = NULL;
            uint32_t ep = epis[di & 3];
            bool ok =
                lt->op_create(&op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_TRANSA, &tr_t, sizeof(tr_t)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_TRANSB, &tr_n, sizeof(tr_n)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_EPILOGUE, &ep, sizeof(ep)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fa, sizeof(fa)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, RT_LT_DESC_BIAS_POINTER, &dummy, sizeof(dummy)) == CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_BIAS_DATA_TYPE, &bdt, sizeof(bdt)) == CUBLAS_STATUS_SUCCESS &&
                lt->layout_create(&la, b_dts[p], 64, 64, 64) == CUBLAS_STATUS_SUCCESS &&
                lt->layout_create(&lb, a_dts[p], 64, 64, 64) == CUBLAS_STATUS_SUCCESS &&
                lt->layout_create(&ld, d_dts[di], 64, 64, 64) == CUBLAS_STATUS_SUCCESS;
            if (ld) lt->layout_destroy(ld);
            if (lb) lt->layout_destroy(lb);
            if (la) lt->layout_destroy(la);
            if (op) lt->op_destroy(op);
            if (!ok) {
                if (errbuf && errsz) snprintf(errbuf, errsz, "cuBLASLt FP8 ABI probe failed at pair=%d out=%d", p, di);
                return false;
            }
        }
    }
    return true;
}

#endif
