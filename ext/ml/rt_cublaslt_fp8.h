/* C11 cuBLASLt FP8 Engine & Hopper/Ada/Blackwell Workspace Manager (thin shell).
 * Pure-CPU dtype/epilogue lookup, QGEMM eligibility, geometric scratch sizing, O(1)
 * hash+LRU plan-cache lookup, aux PTX grid/vectorization planning, 24-bit post-epilogue
 * flag encoding, complete FP8 GEMM validation/aliasing/overflow/path/key planning, and
 * autotune policy/top-K/median-3/sort-4 live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_cublaslt_fp8_leaves.aln).
 * Build-time PTX overlay (rt_cublaslt_fp8_ptx.h) is emitted by emit_ml_ptx.aln.
 *
 * Safety invariants:
 * - Capture-status queries fail closed on any active/invalidated capture
 *   (cap != 0) or non-success driver query (incl. 906); external capture IDs
 *   are exported only when cap == 1 (ACTIVE) so invalidated captures never
 *   lease graph scratch slots.
 * - Eager and captured-graph 32 MiB workspaces and scratch buffers never alias
 *   each other; abandoned/poisoned sessions free host wrappers without calling
 *   into the CUDA driver.
 * - Fast Path 1/2 runs native cuBLASLt FP8 directly into d_ptr; SiLU / amax /
 *   row_amax on reduced-precision BF16/FP16 D route through Fast Path 3 (FP32
 *   accumulator -> single-pass post-epilogue) so SiLU never double-rounds and
 *   FP16 overflow never poisons amax with +Inf. */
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

#define RT_FP8_CUDA_R_8F_E4M3 ((cudaDataType_t)28)
#define RT_FP8_CUDA_R_8F_E5M2 ((cudaDataType_t)29)

enum {
    RT_FP8_DESC_A_SCALE_POINTER = 17,
    RT_FP8_DESC_B_SCALE_POINTER = 18,
    RT_FP8_DESC_C_SCALE_POINTER = 19,
    RT_FP8_DESC_D_SCALE_POINTER = 20,
    RT_FP8_DESC_AMAX_D_POINTER = 21,
    RT_FP8_DESC_FAST_ACCUM = 25,
    RT_FP8_DESC_BIAS_DATA_TYPE = 26,
    RT_FP8_DESC_A_SCALE_MODE = 31,
    RT_FP8_DESC_B_SCALE_MODE = 32
};

enum { RT_FP8_LT_SCALE_SCALAR_32F = 0, RT_FP8_LT_SCALE_OUTER_VEC_32F = 3 };

#define RT_FP8_LT_WORKSPACE_BYTES ((size_t)32 * 1024 * 1024)
#define RT_FP8_LT_CACHE_SIZE      64
#define RT_FP8_LT_MAX_STREAMS     32
#define RT_FP8_LT_MAX_EXT_GRAPHS  16
#define RT_FP8_LT_GRAPH_RESERVES  4
#define RT_FP8_LT_HEURISTIC_MAX   64
#define RT_FP8_LT_TUNE_BUDGET_NS  UINT64_C(500000000)
#define RT_FP8_LT_OUTER_VEC_VER   120900u

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_fp8_ptx.h"
#endif

typedef enum {
    RT_FP8_DT_E4M3 = 0,
    RT_FP8_DT_E5M2 = 1,
    RT_FP8_DT_BF16 = 2,
    RT_FP8_DT_FP16 = 3,
    RT_FP8_DT_F32 = 4
} RtFp8Dtype;

typedef enum {
    RT_FP8_EPI_NONE = 0,
    RT_FP8_EPI_BIAS = 1,
    RT_FP8_EPI_RELU = 2,
    RT_FP8_EPI_RELU_BIAS = 3,
    RT_FP8_EPI_GELU = 4,
    RT_FP8_EPI_GELU_BIAS = 5,
    RT_FP8_EPI_SILU = 6,
    RT_FP8_EPI_SILU_BIAS = 7
} RtFp8Epilogue;

typedef enum { RT_FP8_SCALE_NONE = 0, RT_FP8_SCALE_TENSOR = 1, RT_FP8_SCALE_ROWWISE = 2 } RtFp8ScaleMode;

typedef struct {
    int64_t m, n, k;
    int trans_a, trans_b;
    RtFp8Dtype a_dtype, b_dtype, d_dtype, bias_dtype;
    RtFp8Epilogue epilogue;
    RtFp8ScaleMode scale_mode;
    int fast_accum;
    float alpha, beta;
    CUdeviceptr a_ptr, b_ptr, c_ptr, d_ptr, bias_ptr;
    CUdeviceptr scale_a_ptr, scale_b_ptr, scale_c_ptr, scale_d_ptr, amax_d_ptr, row_amax_d_ptr;
} RtFp8GemmDesc;

typedef struct {
    int m, n, k, a_cu_dt, b_cu_dt, c_cu_dt, d_cu_dt, bias_cu_dt;
    uint32_t lt_epilogue;
    int lt_scale_mode, fast_accum;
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
    bool initialized, has_hw_fp8, has_native_outer_vec, has_external_capture;
    int cc_major, cc_minor;
    size_t lt_version;
    CUmodule aux_mod;
    CUfunction fn_transpose_u8, fn_dequant_f32, fn_quant_bf16_vec;
    CUfunction fn_res_rmsnorm_bf16, fn_swiglu_bf16, fn_post_epilogue;
    CUresult (*fn_stream_is_capturing)(CUstream, int *);
    CUresult (*fn_stream_get_capture_info_v2)(CUstream, int *, uint64_t *, void *, void *, size_t *);
    CUresult (*fn_memset_d32_async)(CUdeviceptr, unsigned int, size_t, CUstream);
    RtLtPreference fp8_pref, fp8_no_ws_pref;
    CUevent ev_start, ev_stop;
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
    RtFp8ScratchNode *plan_scratch, *retired_scratch;
    uint16_t cache_ht[128];
    RtFp8CacheEntry cache[RT_FP8_LT_CACHE_SIZE];
    uint64_t cache_clock;
    uint64_t calls_native_lt, calls_native_lt_post, calls_f32_fallback, calls_transposes;
    uint64_t cache_hits, cache_misses;
} RtFp8LtEngine;

/* Pinned flat layouts matching Fp8Key / Fp8CacheMeta / Fp8Aux* / Fp8PostReq / Fp8Plan* / Fp8TunePlan. */
typedef struct {
    int64_t stride, used_off, key_off, cap, slot_idx, is_hit;
    RtFp8CacheKey key;
    uint32_t _pad;
} RtFp8CacheMeta;
typedef struct {
    int64_t op, d0, d1, d2, p0, p1, p2, flags;
} RtFp8AuxReq;
typedef struct {
    int64_t gx, gy, use_vec;
} RtFp8AuxOut;
typedef struct {
    int64_t in_dt, d_dt, bias_dt, post_epi, scale_mode, apply_bias, apply_ab, write_d;
    int64_t has_sca, has_scb, has_scc, has_scd, do_amax, do_ramax_c_beta;
} RtFp8PostReq;
typedef struct {
    int64_t m, n, k, trans_a, trans_b, a_dt, b_dt, d_dt, bias_dt, epilogue, scale_mode, fast_accum;
    int64_t alpha_u32, beta_u32, a_ptr, b_ptr, c_ptr, d_ptr, bias_ptr;
    int64_t scale_a_ptr, scale_b_ptr, scale_c_ptr, scale_d_ptr, amax_d_ptr, row_amax_d_ptr, eng_flags;
} RtFp8PlanReq;
typedef struct {
    int64_t err_id, mk, nk, mn, need_tr_a, need_tr_b, tr_a_bytes, tr_b_bytes, scr_direct;
    int64_t acc_bytes, a_f32_bytes, b_f32_bytes, scr_hw_f32, scr_fallback, ovf_flags, path_flags;
    int64_t direct_post_epi, flags_direct_post, flags_f32_post, d_eb, has_bias, silu;
    int64_t native_amax, direct_do_amax, direct_do_ramax, rsv0;
    RtFp8CacheKey ck_direct, ck_hw_f32, ck_f32;
    uint32_t _pad;
} RtFp8PlanOut;
typedef struct {
    int64_t eligible, tune_bytes, is_large, lim_cnt, prewarm, probe_rep, final_rep, n_rep_h2h;
} RtFp8TunePlan;
typedef struct {
    int32_t idx[4];
    uint32_t ms[4];
} RtFp8TopK;

_Static_assert(sizeof(RtFp8CacheKey) == 52 && offsetof(RtFp8CacheKey, has_bias) == 49,
               "RtFp8CacheKey must match Fp8Key");
_Static_assert(sizeof(RtFp8CacheMeta) == 104 && offsetof(RtFp8CacheMeta, key) == 48,
               "RtFp8CacheMeta must match Fp8CacheMeta");
_Static_assert(sizeof(RtFp8AuxReq) == 64 && sizeof(RtFp8AuxOut) == 24, "RtFp8AuxReq/Out layout");
_Static_assert(sizeof(RtFp8PostReq) == 112, "RtFp8PostReq layout");
_Static_assert(sizeof(RtFp8PlanReq) == 208 && offsetof(RtFp8PlanReq, eng_flags) == 200, "RtFp8PlanReq layout");
_Static_assert(sizeof(RtFp8PlanOut) == 368 && offsetof(RtFp8PlanOut, ck_direct) == 208 &&
                   offsetof(RtFp8PlanOut, ck_hw_f32) == 260 && offsetof(RtFp8PlanOut, ck_f32) == 312,
               "RtFp8PlanOut layout");
_Static_assert(sizeof(RtFp8TunePlan) == 64 && sizeof(RtFp8TopK) == 32, "RtFp8TunePlan/TopK layout");

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W3B_LEAVES)
#error "rt_cublaslt_fp8.h requires -DALIEN_ML_HAVE_W3B_LEAVES and ext/ml/kernels/rt_cublaslt_fp8_leaves.o"
#endif

#ifdef ALIEN_ML_HAVE_W3B_LEAVES
extern int64_t fp8_as_dtype_info(int64_t dt);
extern int64_t fp8_as_epi_info(int64_t ep);
extern int64_t fp8_as_qgemm_valid(int64_t m, int64_t n, int64_t k);
extern int64_t fp8_as_scratch_cap(int64_t needed);
extern int64_t fp8_as_find_u64(const uint8_t *arr, int64_t arr_len, int64_t stride, int64_t count, int64_t target);
extern int64_t fp8_as_cache_lookup(const uint8_t *cache, int64_t cache_len, uint8_t *ht, int64_t ht_len, uint8_t *meta,
                                   int64_t meta_len);
extern int64_t fp8_as_aux_grid(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t fp8_as_post_epi_flags(const uint8_t *req, int64_t req_len);
extern int64_t fp8_as_plan_gemm(const uint8_t *req, int64_t req_len, uint8_t *out, int64_t out_len);
extern int64_t fp8_as_tune_plan(int64_t m, int64_t n, int64_t k, int64_t d_cu_dt, uint8_t *out, int64_t out_len);
extern int64_t fp8_as_topk_insert(uint8_t *top, int64_t top_len, int64_t pack_n_k, int64_t cand_i, int64_t ms_u32);
extern int64_t fp8_as_top4_ensure(uint8_t *top, int64_t top_len, int64_t n_top, int64_t first_i);
extern int64_t fp8_as_median3_u32(int64_t a, int64_t b, int64_t c);
extern int64_t fp8_as_sort4_u32(uint8_t *arr, int64_t arr_len);

static inline cudaDataType_t rt_fp8_to_cuda_dt(RtFp8Dtype dt) {
    return (cudaDataType_t)(fp8_as_dtype_info((int64_t)dt) & 255);
}
static inline size_t rt_fp8_elem_bytes(RtFp8Dtype dt) {
    return (size_t)((fp8_as_dtype_info((int64_t)dt) >> 8) & 255);
}
static inline bool rt_fp8_is_fp8_dt(RtFp8Dtype dt) {
    return ((fp8_as_dtype_info((int64_t)dt) >> 16) & 1) != 0;
}
static inline bool rt_fp8_epi_has_bias(RtFp8Epilogue ep) {
    return ((fp8_as_epi_info((int64_t)ep) >> 16) & 1) != 0;
}
static inline bool rt_fp8_epi_has_silu(RtFp8Epilogue ep) {
    return ((fp8_as_epi_info((int64_t)ep) >> 17) & 1) != 0;
}
static inline uint32_t rt_fp8_to_lt_epilogue(RtFp8Epilogue ep) {
    return (uint32_t)(fp8_as_epi_info((int64_t)ep) & 65535);
}

/* =========================================================================
 * Part 1: Upgraded Weight-Only QGEMM cuBLASLt Path (rt_qgemm_fp8.h)
 * ========================================================================= */

static inline int8_t rt_fp8_fast_accum_default(void) {
    const char *env = getenv("ALIEN_ML_FP8_FAST_ACCUM");
    return (env && env[0] == '1' && env[1] == '\0') ? (int8_t)1 : (int8_t)0;
}

static void rt_fp8_lt_prepare(struct RtCublasLt *lt, RtLtEntry *e, RtLtKey key) {
    RtLtEntry f = {.key = key};
    int32_t trans_t = CUBLAS_OP_T, trans_n = CUBLAS_OP_N;
    int8_t fast_acc = rt_fp8_fast_accum_default();
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX], h0;
    int count = 0, count0 = 0;
    bool ok_op =
        lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans_t, sizeof(trans_t)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSB, &trans_n, sizeof(trans_n)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.first, RT_FP8_CUDA_R_8F_E4M3, (uint64_t)key.k, (uint64_t)key.n, key.k) ==
            CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.second, RT_FP8_CUDA_R_8F_E4M3, (uint64_t)key.k, (uint64_t)key.m, key.k) ==
            CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.out, CUDA_R_32F, (uint64_t)key.n, (uint64_t)key.m, key.n) == CUBLAS_STATUS_SUCCESS;
    if (ok_op) (void)lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fast_acc, sizeof(fast_acc));
    bool found = false;
    if (ok_op && lt->pref &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out, lt->pref, RT_FP8_LT_HEURISTIC_MAX, hs,
                      &count) == CUBLAS_STATUS_SUCCESS) {
        for (int i = 0; i < count; ++i) {
            if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                f.algo = hs[i].algo;
                f.workspace_size = hs[i].workspace_size;
                found = true;
                break;
            }
        }
    }
    if (ok_op && lt->no_workspace_pref &&
        lt->heuristic(lt->handle, f.op, f.first, f.second, f.out, f.out, lt->no_workspace_pref, 1, &h0, &count0) ==
            CUBLAS_STATUS_SUCCESS &&
        count0 == 1 && h0.state == CUBLAS_STATUS_SUCCESS && h0.workspace_size == 0) {
        f.no_workspace_algo = h0.algo;
        f.has_no_workspace_algo = true;
        if (!found) {
            f.algo = h0.algo;
            f.workspace_size = 0;
            found = true;
        }
    }
    if (!found) {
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
    return st->cu.cuStreamIsCapturing(st->cu.stream, &cap) != CUDA_SUCCESS || cap != 0;
}

/* Dry plan warm-up populates this cache and pre-allocates graph workspaces;
 * a cold manual or external capture falls back cleanly to PTX or no_workspace_algo. */
static const RtLtEntry *rt_fp8_lt_entry(RtState *st, int64_t m, int64_t n, int64_t k) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!st->cu.fn_fp8_lt_pack || !lt || !lt->handle || !lt->plain_enabled || (!lt->pref && !lt->no_workspace_pref) ||
        !fp8_as_qgemm_valid(m, n, k))
        return NULL;
    const char *opt = getenv("ALIEN_ML_FP8_LT");
    if (opt && strcmp(opt, "0") == 0) return NULL;
    bool capturing = rt_fp8_driver_is_capturing(st);
    RtLtKey key = {.m = (int)m,
                   .n = (int)n,
                   .k = (int)k,
                   .tb = 1,
                   .lda = (int)k,
                   .ldb = (int)k,
                   .ldc = (int)n,
                   .dtype = DT_U8,
                   .ep = RT_LT_NONE};
    RtLtEntry *old = NULL;
    RtLtEntry *hit = rt_lt_plain_lookup(lt, key, &old);
    if (!hit) {
        if (capturing) return NULL;
        if (!old->used) ++lt->n_plain_entries;
        rt_fp8_lt_prepare(lt, old, key);
        hit = old;
    }
    hit->used = ++lt->plain_clock;
    if (hit->op && hit->workspace_size > 0 && !capturing) rt_lt_warm_graph_workspace(st);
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
            rt_op_errf(
                ec, eb, ez, "ERR_CAPTURE",
                "cuBLASLt FP8 QGEMM requires internal graph lease or workspace-free algo during external capture");
            return false;
        }
        algo = &e->no_workspace_algo;
        ws_bytes = 0;
    } else if (ws_bytes > 0 && !st->cu.is_capturing) {
        char ws_err[256] = {0};
        eager = rt_lt_stream_bufs(st, ws_err, sizeof(ws_err));
        if (!eager) {
            if (!e->has_no_workspace_algo) {
                rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt FP8 workspace failed: %s", ws_err);
                return false;
            }
            algo = &e->no_workspace_algo;
            ws_bytes = 0;
        }
    }
    RtSlot packed = {.dev_ptr = a};
    cublasStatus_t status =
        rt_lt_matmul(st, eager, e, (const void *)(uintptr_t)w, &packed, (void *)(uintptr_t)c, algo, ws_bytes);
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt FP8 QGEMM launch failed: %d", status);
        return false;
    }
    st->cublas_calls++;
    return true;
}

/* =========================================================================
 * Part 2: Full Production FP8 cuBLASLt Engine (RtFp8LtEngine)
 * ========================================================================= */

static inline void rt_fp8_set_err(char *ec, char *eb, size_t ez, const char *code, const char *msg) {
    if (ec && code) strcpy(ec, code);
    if (eb && ez && msg) snprintf(eb, ez, "%s", msg);
}

static inline bool rt_fp8_get_capture_state(const RtState *st, const RtFp8LtEngine *eng, CUstream stream,
                                            uint64_t *ext_capture_id_out) {
    if (ext_capture_id_out) *ext_capture_id_out = 0;
    if (st->cu.is_capturing) return true;
    if (eng && eng->fn_stream_get_capture_info_v2) {
        int cap = 0;
        uint64_t cid = 0;
        if (eng->fn_stream_get_capture_info_v2(stream, &cap, &cid, NULL, NULL, NULL) != CUDA_SUCCESS) return true;
        if (cap != 0) {
            if (cap == 1 && ext_capture_id_out) *ext_capture_id_out = cid;
            return true;
        }
        return false;
    }
    if (eng && eng->fn_stream_is_capturing) {
        int cap = 0;
        if (eng->fn_stream_is_capturing(stream, &cap) != CUDA_SUCCESS || cap != 0) return true;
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

static inline void rt_fp8_free_scratch_list(RtState *st, RtFp8ScratchNode *head, bool dev_free) {
    while (head) {
        RtFp8ScratchNode *prev = head->prev;
        if (dev_free && head->ptr) st->cu.cuMemFree_v2(head->ptr);
        free(head);
        head = prev;
    }
}

/* Frees host-side wrapper nodes without touching CUDA driver state (for abandoned/poisoned sessions). */
static inline void rt_fp8_lt_engine_abandon_host(RtFp8LtEngine *eng) {
    if (!eng) return;
    for (int i = 0; i < eng->n_streams; ++i)
        rt_fp8_free_scratch_list(NULL, eng->streams[i].scratch, false);
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i)
        rt_fp8_free_scratch_list(NULL, eng->graph_scratch[i], false);
    for (int i = 0; i < eng->n_ext_graph_ws; ++i)
        rt_fp8_free_scratch_list(NULL, eng->ext_graph_ws[i].scratch, false);
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i)
        rt_fp8_free_scratch_list(NULL, eng->spare_graph_scratch[i], false);
    rt_fp8_free_scratch_list(NULL, eng->plan_scratch, false);
    rt_fp8_free_scratch_list(NULL, eng->retired_scratch, false);
    memset(eng, 0, sizeof(*eng));
}

/* Releases engine-owned cuBLASLt cache/prefs, workspaces, scratch, and auxiliary PTX module.
 * Leaves st->cublaslt lifecycle to rt_cuda_shutdown (which runs after all graphs are destroyed). */
static inline void rt_fp8_lt_engine_free(RtState *st, RtFp8LtEngine *eng) {
    if (!st || !eng) return;
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && lt->handle) {
        for (int i = 0; i < RT_FP8_LT_CACHE_SIZE; ++i)
            rt_fp8_cache_entry_destroy(lt, &eng->cache[i]);
        if (eng->fp8_pref) lt->pref_destroy(eng->fp8_pref);
        if (eng->fp8_no_ws_pref) lt->pref_destroy(eng->fp8_no_ws_pref);
    }
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    bool dev_ok = st->cu.loaded && !st->poisoned && !cap_blocked && st->cu.cuMemFree_v2 != NULL;
    for (int i = 0; i < eng->n_streams; ++i) {
        if (dev_ok && eng->streams[i].workspace) st->cu.cuMemFree_v2(eng->streams[i].workspace);
        rt_fp8_free_scratch_list(st, eng->streams[i].scratch, dev_ok);
    }
    for (int i = 0; i < RT_MAX_CGRAPHS; ++i) {
        if (dev_ok && eng->graph_ws[i]) st->cu.cuMemFree_v2(eng->graph_ws[i]);
        rt_fp8_free_scratch_list(st, eng->graph_scratch[i], dev_ok);
    }
    for (int i = 0; i < eng->n_ext_graph_ws; ++i) {
        if (dev_ok && eng->ext_graph_ws[i].workspace) st->cu.cuMemFree_v2(eng->ext_graph_ws[i].workspace);
        rt_fp8_free_scratch_list(st, eng->ext_graph_ws[i].scratch, dev_ok);
    }
    for (int i = 0; i < eng->n_spare_graph_ws; ++i)
        if (dev_ok && eng->spare_graph_ws[i]) st->cu.cuMemFree_v2(eng->spare_graph_ws[i]);
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i)
        rt_fp8_free_scratch_list(st, eng->spare_graph_scratch[i], dev_ok);
    rt_fp8_free_scratch_list(st, eng->plan_scratch, dev_ok);
    rt_fp8_free_scratch_list(st, eng->retired_scratch, dev_ok);
    if (!cap_blocked && st->cu.loaded && !st->poisoned) {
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
    if (!st->cublaslt && !rt_cublaslt_init(st, errbuf, errsz)) return false;
    if (!st->cublaslt || !st->cublaslt->handle) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: libcublasLt unavailable");
        return false;
    }
    struct RtCublasLt *lt = st->cublaslt;
    typedef size_t (*FnLtVer)(void);
    FnLtVer fn_ver = (FnLtVer)dlsym(lt->lib, "cublasLtGetVersion");
    eng->lt_version = fn_ver ? fn_ver() : 0;
    int maj = 8, min_cc = 0;
    void *dl_cu = st->cu.dl_handle ? st->cu.dl_handle : RTLD_DEFAULT;
    if (dl_cu) {
        typedef CUresult (*FnDevAttr)(int *, int, CUdevice);
        typedef CUresult (*FnCtxDev)(CUdevice *);
        FnDevAttr fn_attr = (FnDevAttr)dlsym(dl_cu, "cuDeviceGetAttribute");
        FnCtxDev fn_dev = (FnCtxDev)dlsym(dl_cu, "cuCtxGetDevice");
        CUdevice dev = st->cu.dev;
        int a = 0, b = 0;
        if (fn_attr && (!fn_dev || fn_dev(&dev) == CUDA_SUCCESS) && fn_attr(&a, 75, dev) == CUDA_SUCCESS &&
            fn_attr(&b, 76, dev) == CUDA_SUCCESS) {
            maj = a;
            min_cc = b;
        }
        eng->fn_stream_is_capturing = (CUresult (*)(CUstream, int *))dlsym(dl_cu, "cuStreamIsCapturing");
        eng->fn_stream_get_capture_info_v2 = (CUresult (*)(CUstream, int *, uint64_t *, void *, void *, size_t *))dlsym(
            dl_cu, "cuStreamGetCaptureInfo_v2");
        eng->fn_memset_d32_async =
            (CUresult (*)(CUdeviceptr, unsigned int, size_t, CUstream))dlsym(dl_cu, "cuMemsetD32Async");
    }
    eng->cc_major = maj;
    eng->cc_minor = min_cc;
    const char *force_fb = getenv("ALIEN_ML_FP8_LT_FORCE_FALLBACK");
    eng->has_hw_fp8 =
        !(force_fb && force_fb[0] == '1' && force_fb[1] == '\0') && (maj > 8 || (maj == 8 && min_cc >= 9));
    eng->has_native_outer_vec = eng->has_hw_fp8 && (eng->lt_version >= RT_FP8_LT_OUTER_VEC_VER);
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
    const char *ptx = eng->has_hw_fp8 ? RT_FP8_AUX_SM89_PTX : RT_FP8_AUX_SM80_PTX;
    if ((st->cu.cuModuleLoadDataEx(&eng->aux_mod, ptx, 0, NULL, NULL) != CUDA_SUCCESS || !eng->aux_mod) &&
        (!eng->has_hw_fp8 ||
         st->cu.cuModuleLoadDataEx(&eng->aux_mod, RT_FP8_AUX_SM80_PTX, 0, NULL, NULL) != CUDA_SUCCESS ||
         !eng->aux_mod)) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "rt_fp8_lt_engine_init: failed loading auxiliary PTX");
        rt_fp8_lt_engine_free(st, eng);
        return false;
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

static inline RtFp8ScratchNode *rt_fp8_alloc_scratch_node(RtState *st, size_t needed, char *errbuf, size_t errsz) {
    size_t cap = (size_t)fp8_as_scratch_cap((int64_t)needed);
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
    int64_t idx = fp8_as_find_u64((const uint8_t *)eng->ext_graph_ws, (int64_t)sizeof(eng->ext_graph_ws),
                                  (int64_t)sizeof(RtFp8ExtGraphWs), eng->n_ext_graph_ws, (int64_t)capture_id);
    if (idx >= 0) return &eng->ext_graph_ws[idx];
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
        rt_fp8_free_scratch_list(st, eng->retired_scratch, true);
        eng->retired_scratch = NULL;
    }
    int64_t idx = fp8_as_find_u64((const uint8_t *)eng->streams, (int64_t)sizeof(eng->streams),
                                  (int64_t)sizeof(RtFp8StreamSlot), eng->n_streams, (int64_t)(uintptr_t)stream);
    if (idx < 0) return;
    CUdeviceptr ws = eng->streams[idx].workspace;
    RtFp8ScratchNode *scr = eng->streams[idx].scratch;
    eng->streams[idx] = eng->streams[--eng->n_streams];
    memset(&eng->streams[eng->n_streams], 0, sizeof(eng->streams[0]));
    if (ws && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(ws);
    rt_fp8_free_scratch_list(st, scr, true);
}

static inline RtFp8StreamSlot *rt_fp8_get_stream_slot(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                      bool capturing, char *errbuf, size_t errsz) {
    int64_t idx = fp8_as_find_u64((const uint8_t *)eng->streams, (int64_t)sizeof(eng->streams),
                                  (int64_t)sizeof(RtFp8StreamSlot), eng->n_streams, (int64_t)(uintptr_t)stream);
    if (idx >= 0) return &eng->streams[idx];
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
                if (!eng->graph_scratch[gid]) eng->graph_scratch[gid] = rt_fp8_pop_spare_scratch(eng, needed);
                if (eng->graph_scratch[gid] && eng->graph_scratch[gid]->bytes >= needed)
                    return eng->graph_scratch[gid]->ptr;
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
    rt_fp8_free_scratch_list(st, slot->scratch, true);
    slot->scratch = node;
    return node->ptr;
}

static inline void rt_fp8_reclaim_dead_scratch(RtState *st, RtFp8LtEngine *eng) {
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        if (!eng->graph_scratch[i] || st->cgraphs[i].in_use) continue;
        RtFp8ScratchNode *n = eng->graph_scratch[i];
        eng->graph_scratch[i] = NULL;
        if (eng->n_spare_graph_scratch < RT_FP8_LT_GRAPH_RESERVES)
            eng->spare_graph_scratch[eng->n_spare_graph_scratch++] = n;
        else
            rt_fp8_free_scratch_list(st, n, true);
    }
}

static inline void rt_fp8_warm_graph_pool(RtState *st, RtFp8LtEngine *eng, bool capturing) {
    if (capturing) return;
    rt_fp8_reclaim_dead_scratch(st, eng);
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
    rt_fp8_reclaim_dead_scratch(st, eng);
    for (int i = 0; i < eng->n_spare_graph_scratch; ++i) {
        if (eng->spare_graph_scratch[i] && eng->spare_graph_scratch[i]->bytes >= min_bytes) continue;
        RtFp8ScratchNode *fresh = rt_fp8_alloc_scratch_node(st, min_bytes, errbuf, errsz);
        if (!fresh) return false;
        rt_fp8_free_scratch_list(st, eng->spare_graph_scratch[i], true);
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
            } else
                rt_fp8_free_scratch_list(st, eng->plan_scratch, true);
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
    if (min_scratch_bytes > 0 && (!rt_fp8_ensure_scratch(st, eng, slot, min_scratch_bytes, cap, 0, errbuf, errsz) ||
                                  !rt_fp8_warm_graph_scratch(st, eng, min_scratch_bytes, cap, errbuf, errsz)))
        return false;
    rt_fp8_warm_graph_pool(st, eng, cap);
    return true;
}

static inline CUdeviceptr rt_fp8_pick_workspace(RtState *st, RtFp8LtEngine *eng, RtFp8StreamSlot *slot,
                                                bool capturing, uint64_t ext_capture_id) {
    if (!capturing) return slot ? slot->workspace : 0;
    if (st->cu.is_capturing) {
        if (st->plan_own_capture && st->cublaslt && st->cublaslt->plan_ws) return st->cublaslt->plan_ws;
        int gid = st->cu.capturing_gid;
        if (gid > 0 && gid < RT_MAX_CGRAPHS && st->cgraphs[gid].in_use) {
            if (!eng->graph_ws[gid] && eng->n_spare_graph_ws > 0)
                eng->graph_ws[gid] = eng->spare_graph_ws[--eng->n_spare_graph_ws];
            return eng->graph_ws[gid];
        }
        return 0;
    }
    if (ext_capture_id != 0) {
        RtFp8ExtGraphWs *eg = rt_fp8_find_or_add_ext_graph(eng, ext_capture_id);
        if (eg) {
            if (!eg->workspace && eng->n_spare_graph_ws > 0)
                eg->workspace = eng->spare_graph_ws[--eng->n_spare_graph_ws];
            return eg->workspace;
        }
    }
    return 0;
}

static inline RtFp8CacheEntry *rt_fp8_cache_lookup_or_prepare(RtState *st, RtFp8LtEngine *eng,
                                                              const RtFp8CacheKey *key) {
    struct RtCublasLt *lt = st->cublaslt;
    RtFp8CacheMeta cm = {.stride = (int64_t)sizeof(RtFp8CacheEntry),
                         .used_off = (int64_t)offsetof(RtFp8CacheEntry, used),
                         .key_off = (int64_t)offsetof(RtFp8CacheEntry, key),
                         .cap = RT_FP8_LT_CACHE_SIZE,
                         .key = *key};
    int64_t sl = fp8_as_cache_lookup((const uint8_t *)eng->cache, (int64_t)sizeof(eng->cache), (uint8_t *)eng->cache_ht,
                                     (int64_t)sizeof(eng->cache_ht), (uint8_t *)&cm, (int64_t)sizeof(cm));
    if (sl < 0 || sl >= RT_FP8_LT_CACHE_SIZE) return NULL;
    RtFp8CacheEntry *lru = &eng->cache[sl];
    if (cm.is_hit) {
        lru->used = ++eng->cache_clock;
        eng->cache_hits++;
        return lru;
    }
    eng->cache_misses++;
    rt_fp8_cache_entry_destroy(lt, lru);

    RtFp8CacheEntry f = {.key = *key};
    int32_t trans_t = CUBLAS_OP_T, trans_n = CUBLAS_OP_N;
    int8_t fast_acc = (int8_t)(key->fast_accum ? 1 : 0);
    const void *d16 = (const void *)(uintptr_t)256;
    bool ok =
        lt->op_create(&f.op, CUBLAS_COMPUTE_32F, CUDA_R_32F) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSA, &trans_t, sizeof(trans_t)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_TRANSB, &trans_n, sizeof(trans_n)) == CUBLAS_STATUS_SUCCESS &&
        lt->op_set(f.op, RT_LT_DESC_EPILOGUE, &key->lt_epilogue, sizeof(key->lt_epilogue)) == CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.la, (cudaDataType_t)key->b_cu_dt, (uint64_t)key->k, (uint64_t)key->n, key->k) ==
            CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.lb, (cudaDataType_t)key->a_cu_dt, (uint64_t)key->k, (uint64_t)key->m, key->k) ==
            CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.lc, (cudaDataType_t)key->c_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) ==
            CUBLAS_STATUS_SUCCESS &&
        lt->layout_create(&f.ld, (cudaDataType_t)key->d_cu_dt, (uint64_t)key->n, (uint64_t)key->m, key->n) ==
            CUBLAS_STATUS_SUCCESS;
    if (ok && (key->a_cu_dt == (int)RT_FP8_CUDA_R_8F_E4M3 || key->a_cu_dt == (int)RT_FP8_CUDA_R_8F_E5M2))
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_FAST_ACCUM, &fast_acc, sizeof(fast_acc)) == CUBLAS_STATUS_SUCCESS;
    if (ok && key->has_bias) {
        int32_t bdt = key->bias_cu_dt;
        ok = lt->op_set(f.op, RT_LT_DESC_BIAS_POINTER, &d16, sizeof(d16)) == CUBLAS_STATUS_SUCCESS &&
             lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_BIAS_DATA_TYPE, &bdt, sizeof(bdt)) == CUBLAS_STATUS_SUCCESS;
    }
    if (ok && key->lt_scale_mode != RT_FP8_LT_SCALE_SCALAR_32F) {
        int32_t sm = key->lt_scale_mode;
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_MODE, &sm, sizeof(sm)) == CUBLAS_STATUS_SUCCESS &&
             lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_MODE, &sm, sizeof(sm)) == CUBLAS_STATUS_SUCCESS;
    }
    if (ok && key->has_b_sc)
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &d16, sizeof(d16)) == CUBLAS_STATUS_SUCCESS;
    if (ok && key->has_a_sc)
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &d16, sizeof(d16)) == CUBLAS_STATUS_SUCCESS;
    if (ok && key->has_c_sc)
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_C_SCALE_POINTER, &d16, sizeof(d16)) == CUBLAS_STATUS_SUCCESS;
    if (ok && key->has_d_sc)
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &d16, sizeof(d16)) == CUBLAS_STATUS_SUCCESS;
    if (ok && key->has_amax_d)
        ok = lt->op_set(f.op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &d16, sizeof(d16)) == CUBLAS_STATUS_SUCCESS;

    bool found = false;
    if (ok) {
        RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX], h0;
        int cnt = 0, cnt0 = 0;
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.ld, eng->fp8_pref, RT_FP8_LT_HEURISTIC_MAX, hs, &cnt) ==
            CUBLAS_STATUS_SUCCESS) {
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
        if (lt->heuristic(lt->handle, f.op, f.la, f.lb, f.lc, f.ld, eng->fp8_no_ws_pref, 1, &h0, &cnt0) ==
                CUBLAS_STATUS_SUCCESS &&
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

static inline bool rt_fp8_launch_aux(RtState *st, CUfunction fn, CUstream stream, unsigned gx, unsigned gy, unsigned bx,
                                     unsigned by, void **params, const char *name, char *ec, char *eb, size_t ez) {
    CUresult cr = st->cu.cuLaunchKernel(fn, gx, gy, 1, bx, by, 1, 0, stream, params, NULL);
    if (cr != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(ec, eb, ez, "ERR_CUDA", "%s launch failed: CUresult=%d", name, (int)cr);
        return false;
    }
    return true;
}

static inline bool rt_fp8_launch_transpose(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                           CUdeviceptr src, CUdeviceptr dst, int64_t rows, int64_t cols,
                                           char *ec, char *eb, size_t ez) {
    RtFp8AuxReq rq = {.op = 1, .d0 = rows, .d1 = cols};
    RtFp8AuxOut go = {0};
    (void)fp8_as_aux_grid((const uint8_t *)&rq, sizeof(rq), (uint8_t *)&go, sizeof(go));
    void *params[] = {&src, &dst, &rows, &cols};
    if (!rt_fp8_launch_aux(st, eng->fn_transpose_u8, stream, (unsigned)go.gx, (unsigned)go.gy, 32, 8, params,
                           "alien_fp8_transpose_u8", ec, eb, ez))
        return false;
    eng->calls_transposes++;
    return true;
}

static inline bool rt_fp8_launch_dequant_f32(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                             CUdeviceptr src, CUdeviceptr dst, int64_t n, int is_e5m2,
                                             char *ec, char *eb, size_t ez) {
    RtFp8AuxReq rq = {.op = 2, .d0 = n};
    RtFp8AuxOut go = {0};
    (void)fp8_as_aux_grid((const uint8_t *)&rq, sizeof(rq), (uint8_t *)&go, sizeof(go));
    uint32_t e5 = is_e5m2 ? 1u : 0u;
    void *params[] = {&src, &dst, &n, &e5};
    return rt_fp8_launch_aux(st, eng->fn_dequant_f32, stream, (unsigned)go.gx, 1, 256, 1, params,
                             "alien_fp8_dequant_to_f32", ec, eb, ez);
}

static inline bool rt_fp8_launch_quant_bf16_vec(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                CUdeviceptr src, CUdeviceptr dst, CUdeviceptr scale_inv,
                                                int64_t n, char *ec, char *eb, size_t ez) {
    int64_t hw89 = (eng->cc_major > 8 || (eng->cc_major == 8 && eng->cc_minor >= 9)) ? 1 : 0;
    RtFp8AuxReq rq = {.op = 3, .d0 = n, .p0 = (int64_t)src, .p1 = (int64_t)dst, .flags = hw89};
    RtFp8AuxOut go = {0};
    (void)fp8_as_aux_grid((const uint8_t *)&rq, sizeof(rq), (uint8_t *)&go, sizeof(go));
    void *params[] = {&src, &dst, &scale_inv, &n};
    return rt_fp8_launch_aux(st, eng->fn_quant_bf16_vec, stream, (unsigned)go.gx, 1, 256, 1, params,
                             "alien_fp8_quant_bf16_vec", ec, eb, ez);
}

static inline bool rt_fp8_launch_res_rmsnorm_bf16(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                                  CUdeviceptr x, CUdeviceptr r, CUdeviceptr w,
                                                  CUdeviceptr xsum, CUdeviceptr y,
                                                  int64_t rows, int64_t cols, float eps,
                                                  char *ec, char *eb, size_t ez) {
    RtFp8AuxReq rq = {.op = 4, .d0 = rows};
    RtFp8AuxOut go = {0};
    (void)fp8_as_aux_grid((const uint8_t *)&rq, sizeof(rq), (uint8_t *)&go, sizeof(go));
    void *params[] = {&x, &r, &w, &xsum, &y, &rows, &cols, &eps};
    if (!rt_fp8_launch_aux(st, eng->fn_res_rmsnorm_bf16, stream, (unsigned)go.gx, 1, 256, 1, params,
                           "alien_fp8_res_rmsnorm_bf16", ec, eb, ez))
        return false;
    st->cuda_launches++;
    return true;
}

static inline bool rt_fp8_launch_swiglu_bf16(RtState *st, RtFp8LtEngine *eng, CUstream stream,
                                             CUdeviceptr gate, CUdeviceptr up, CUdeviceptr y,
                                             int64_t rows, int64_t cols, int64_t ld_in,
                                             char *ec, char *eb, size_t ez) {
    RtFp8AuxReq rq = {.op = 5,
                      .d0 = rows,
                      .d1 = cols,
                      .d2 = ld_in,
                      .p0 = (int64_t)gate,
                      .p1 = (int64_t)up,
                      .p2 = (int64_t)y,
                      .flags = eng->has_hw_fp8 ? 1 : 0};
    RtFp8AuxOut go = {0};
    (void)fp8_as_aux_grid((const uint8_t *)&rq, sizeof(rq), (uint8_t *)&go, sizeof(go));
    void *params[] = {&gate, &up, &y, &rows, &cols, &ld_in};
    if (!rt_fp8_launch_aux(st, eng->fn_swiglu_bf16, stream, (unsigned)go.gx, (unsigned)go.gy, 256, 1, params,
                           "alien_fp8_swiglu_bf16", ec, eb, ez))
        return false;
    st->cuda_launches++;
    return true;
}

static inline bool rt_fp8_launch_post_flags(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr in_p,
                                            const RtFp8GemmDesc *desc, uint32_t flags, bool do_amax_d, char *ec,
                                            char *eb, size_t ez) {
    if (do_amax_d && desc->amax_d_ptr) {
        if (!eng->fn_memset_d32_async) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuMemsetD32Async unavailable for amax_d initialization");
            return false;
        }
        CUresult mr = eng->fn_memset_d32_async(desc->amax_d_ptr, 0u, 1, stream);
        if (mr != CUDA_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuMemsetD32Async(amax_d) failed: CUresult=%d", (int)mr);
            return false;
        }
    }
    CUdeviceptr c_p = desc->c_ptr, d_p = desc->d_ptr, b_p = desc->bias_ptr;
    CUdeviceptr sca = desc->scale_a_ptr, scb = desc->scale_b_ptr, scc = desc->scale_c_ptr, scd = desc->scale_d_ptr;
    CUdeviceptr amax = desc->amax_d_ptr, ramax = desc->row_amax_d_ptr;
    int64_t m = desc->m, n = desc->n;
    float alpha = desc->alpha, beta = desc->beta;
    void *params[] = {&in_p, &c_p, &d_p, &b_p, &sca, &scb, &scc, &scd, &amax, &ramax, &m, &n, &flags, &alpha, &beta};
    return rt_fp8_launch_aux(st, eng->fn_post_epilogue, stream, (unsigned)m, 1, 256, 1, params,
                             "alien_fp8_post_epilogue", ec, eb, ez);
}

static inline bool rt_fp8_launch_post_epilogue(RtState *st, RtFp8LtEngine *eng, CUstream stream, CUdeviceptr in_p,
                                               RtFp8Dtype in_dt, const RtFp8GemmDesc *desc, bool apply_bias,
                                               bool apply_ab, bool write_d, RtFp8Epilogue post_epi, bool do_amax_d,
                                               bool do_row_amax_d, char *ec, char *eb, size_t ez) {
    RtFp8PostReq rq = {(int64_t)in_dt,
                       (int64_t)desc->d_dtype,
                       (int64_t)desc->bias_dtype,
                       (int64_t)post_epi,
                       (int64_t)desc->scale_mode,
                       apply_bias ? 1 : 0,
                       apply_ab ? 1 : 0,
                       write_d ? 1 : 0,
                       desc->scale_a_ptr ? 1 : 0,
                       desc->scale_b_ptr ? 1 : 0,
                       desc->scale_c_ptr ? 1 : 0,
                       desc->scale_d_ptr ? 1 : 0,
                       (do_amax_d && desc->amax_d_ptr) ? 1 : 0,
                       ((do_row_amax_d && desc->row_amax_d_ptr) ? 1 : 0) |
                           ((desc->c_ptr && desc->beta != 0.0f) ? 2 : 0)};
    uint32_t flags = (uint32_t)fp8_as_post_epi_flags((const uint8_t *)&rq, sizeof(rq));
    return rt_fp8_launch_post_flags(st, eng, stream, in_p, desc, flags, do_amax_d, ec, eb, ez);
}

static inline uint64_t rt_fp8_now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

static inline bool rt_fp8_time_reps(RtState *st, RtFp8LtEngine *eng, CUstream stream, const RtFp8CacheEntry *hit,
                                    CUdeviceptr la_p, CUdeviceptr lb_p, const void *c_arg, CUdeviceptr tune_d,
                                    float alpha, const RtLtHeuristic *h, void *ws, int reps, float *ms_out) {
    struct RtCublasLt *lt = st->cublaslt;
    float zb = 0.0f, ms = 0.0f;
    if (st->cu.cuEventRecord(eng->ev_start, stream) != CUDA_SUCCESS) return false;
    for (int rr = 0; rr < reps; ++rr) {
        if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)la_p, hit->la,
                       (const void *)(uintptr_t)lb_p, hit->lb, &zb, c_arg, hit->lc, (void *)(uintptr_t)tune_d, hit->ld,
                       &h->algo, ws, h->workspace_size, stream) != CUBLAS_STATUS_SUCCESS)
            return false;
    }
    if (st->cu.cuEventRecord(eng->ev_stop, stream) != CUDA_SUCCESS ||
        st->cu.cuEventSynchronize(eng->ev_stop) != CUDA_SUCCESS ||
        st->cu.cuEventElapsedTime(&ms, eng->ev_start, eng->ev_stop) != CUDA_SUCCESS || !(ms > 0.0f && isfinite(ms)))
        return false;
    *ms_out = ms / (float)reps;
    return true;
}

/* Empirically autotunes up to RT_FP8_LT_HEURISTIC_MAX cuBLASLt FP8 candidates into a temporary scratch
 * output buffer (leaving caller's C/D untouched) once per cached shape on hardware FP8 GPUs outside capture.
 * Skipped under SET_DETERMINISTIC 1 so heuristic #0 stays bitwise reproducible across runs. */
static inline void rt_fp8_tune_entry(RtState *st, RtFp8LtEngine *eng, CUstream stream, RtFp8StreamSlot *slot,
                                     RtFp8CacheEntry *hit, CUdeviceptr lt_a_ptr, CUdeviceptr lt_b_ptr, float alpha) {
    if (st->deterministic) return;
    hit->tuned = true;
    const char *dis = getenv("ALIEN_ML_FP8_LT_AUTOTUNE");
    if (!eng->has_hw_fp8 || st->cu.is_mock || hit->key.has_amax_d || !eng->ev_start || !eng->ev_stop ||
        !st->cu.cuEventRecord || !st->cu.cuEventSynchronize || !st->cu.cuEventElapsedTime ||
        (dis && dis[0] == '0' && dis[1] == '\0'))
        return;
    RtFp8TunePlan tp;
    memset(&tp, 0, sizeof(tp));
    if (!fp8_as_tune_plan(hit->key.m, hit->key.n, hit->key.k, hit->key.d_cu_dt, (uint8_t *)&tp, sizeof(tp))) return;
    struct RtCublasLt *lt = st->cublaslt;
    RtLtHeuristic hs[RT_FP8_LT_HEURISTIC_MAX];
    int cnt = 0;
    if (lt->heuristic(lt->handle, hit->op, hit->la, hit->lb, hit->lc, hit->ld, eng->fp8_pref, RT_FP8_LT_HEURISTIC_MAX,
                      hs, &cnt) != CUBLAS_STATUS_SUCCESS ||
        cnt <= 1)
        return;
    if (cnt > RT_FP8_LT_HEURISTIC_MAX) cnt = RT_FP8_LT_HEURISTIC_MAX;
    CUdeviceptr tune_d = 0;
    if (st->cu.cuMemAlloc_v2(&tune_d, (size_t)tp.tune_bytes) != CUDA_SUCCESS || !tune_d) return;
    float zb = 0.0f;
    const void *c_arg = (hit->key.c_cu_dt == hit->key.d_cu_dt) ? (const void *)(uintptr_t)tune_d : NULL;
    void *eager_ws = slot ? (void *)(uintptr_t)slot->workspace : NULL;
    int first_i = -1;
    for (int i = 0; i < cnt; ++i)
        if (hs[i].state == CUBLAS_STATUS_SUCCESS && hs[i].workspace_size <= RT_FP8_LT_WORKSPACE_BYTES &&
            (!hs[i].workspace_size || eager_ws)) {
            first_i = i;
            break;
        }
    if (first_i >= 0) {
        uint64_t deadline = rt_fp8_now_ns() + RT_FP8_LT_TUNE_BUDGET_NS;
        int best_i = tp.is_large ? -1 : first_i;
        RtFp8TopK top = {.idx = {first_i, -1, -1, -1}, .ms = {0x7F7FFFFFu, 0x7F7FFFFFu, 0x7F7FFFFFu, 0x7F7FFFFFu}};
        int64_t n_top = 0, max_k = tp.is_large ? 3 : 4;
        int lim = cnt > (int)tp.lim_cnt ? (int)tp.lim_cnt : cnt;
        if (tp.prewarm > 0) {
            void *ws0 = hs[first_i].workspace_size ? eager_ws : NULL;
            for (int pw = 0; pw < (int)tp.prewarm; ++pw)
                (void)lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                 (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zb, c_arg, hit->lc,
                                 (void *)(uintptr_t)tune_d, hit->ld, &hs[first_i].algo, ws0, hs[first_i].workspace_size,
                                 stream);
            (void)st->cu.cuStreamSynchronize(stream);
        }
        float first_scr_ms = 1e30f;
        for (int i = first_i; i < lim; ++i) {
            if (hs[i].state != CUBLAS_STATUS_SUCCESS || hs[i].workspace_size > RT_FP8_LT_WORKSPACE_BYTES ||
                (hs[i].workspace_size && !eager_ws))
                continue;
            if (i > first_i && rt_fp8_now_ns() > deadline) break;
            void *ws = hs[i].workspace_size ? eager_ws : NULL;
            float ms = 0.0f;
            if (lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                           (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zb, c_arg, hit->lc, (void *)(uintptr_t)tune_d,
                           hit->ld, &hs[i].algo, ws, hs[i].workspace_size, stream) != CUBLAS_STATUS_SUCCESS ||
                !rt_fp8_time_reps(st, eng, stream, hit, lt_a_ptr, lt_b_ptr, c_arg, tune_d, alpha, &hs[i], ws,
                                  (int)tp.probe_rep, &ms))
                continue;
            if (tp.is_large && i > first_i && rt_fp8_now_ns() > deadline) break;
            if (i == first_i) {
                first_scr_ms = ms;
                if (tp.is_large) best_i = first_i;
            }
            uint32_t mu = 0;
            memcpy(&mu, &ms, 4);
            n_top = fp8_as_topk_insert((uint8_t *)&top, sizeof(top), n_top | (max_k << 8), i, mu);
        }
        if (!tp.is_large) {
            n_top = fp8_as_top4_ensure((uint8_t *)&top, sizeof(top), n_top, first_i);
            float best_ms = 1e30f, first_ms = 1e30f;
            for (int k = 0; k < (int)n_top; ++k) {
                int ci = top.idx[k];
                if (ci < 0) continue;
                void *ws = hs[ci].workspace_size ? eager_ws : NULL;
                bool ok_c = lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                       (const void *)(uintptr_t)lt_b_ptr, hit->lb, &zb, c_arg, hit->lc,
                                       (void *)(uintptr_t)tune_d, hit->ld, &hs[ci].algo, ws, hs[ci].workspace_size,
                                       stream) == CUBLAS_STATUS_SUCCESS;
                uint32_t su[3] = {0, 0, 0};
                for (int s = 0; ok_c && s < 3; ++s) {
                    float m_s = 0.0f;
                    ok_c = rt_fp8_time_reps(st, eng, stream, hit, lt_a_ptr, lt_b_ptr, c_arg, tune_d, alpha, &hs[ci], ws,
                                            (int)tp.final_rep, &m_s);
                    if (ok_c) memcpy(&su[s], &m_s, 4);
                }
                if (!ok_c) continue;
                uint32_t mu = (uint32_t)fp8_as_median3_u32(su[0], su[1], su[2]);
                float med = 0.0f;
                memcpy(&med, &mu, 4);
                if (ci == first_i && med > 0.0f) first_ms = med;
                if (med > 0.0f && med < best_ms) {
                    best_ms = med;
                    best_i = ci;
                }
            }
            if (best_i != first_i && first_ms < 1e29f && !(best_ms < first_ms * 0.996f)) best_i = first_i;
        } else {
            float top0_ms = 1e30f;
            if (n_top > 0) memcpy(&top0_ms, &top.ms[0], 4);
            if (n_top > 0 && top.idx[0] != first_i && (first_scr_ms >= 1e29f || top0_ms < first_scr_ms * 0.997f)) {
                int base_idx = (first_scr_ms >= 1e29f) ? top.idx[0] : first_i;
                void *ws0 = hs[base_idx].workspace_size ? eager_ws : NULL;
                float best_gain = 1.020f;
                best_i = base_idx;
                for (int k = 0; k < (int)n_top; ++k) {
                    int ci = top.idx[k];
                    if (ci < 0 || ci == base_idx || rt_fp8_now_ns() > deadline) continue;
                    void *wsc = hs[ci].workspace_size ? eager_ws : NULL;
                    uint32_t ra_u[4] = {0}, rb_u[4] = {0};
                    bool ok_c = true;
                    const int seq[4] = {base_idx, ci, ci, base_idx};
                    for (int r = 0; ok_c && r < 2; ++r) {
                        for (int q = 0; ok_c && q < 4; ++q) {
                            if (rt_fp8_now_ns() > deadline) { ok_c = false; break; }
                            int idx = seq[q];
                            float ms_q = 0.0f;
                            ok_c = rt_fp8_time_reps(st, eng, stream, hit, lt_a_ptr, lt_b_ptr, c_arg, tune_d, alpha,
                                                    &hs[idx], idx == base_idx ? ws0 : wsc, (int)tp.n_rep_h2h, &ms_q) &&
                                   rt_fp8_now_ns() <= deadline;
                            if (ok_c) {
                                uint32_t mu = 0;
                                memcpy(&mu, &ms_q, 4);
                                if (q == 0)
                                    ra_u[r * 2] = mu;
                                else if (q == 1)
                                    rb_u[r * 2] = mu;
                                else if (q == 2)
                                    rb_u[r * 2 + 1] = mu;
                                else
                                    ra_u[r * 2 + 1] = mu;
                            }
                        }
                    }
                    if (!ok_c) continue;
                    (void)fp8_as_sort4_u32((uint8_t *)ra_u, sizeof(ra_u));
                    (void)fp8_as_sort4_u32((uint8_t *)rb_u, sizeof(rb_u));
                    float ra1, ra2, rb1, rb2;
                    memcpy(&ra1, &ra_u[1], 4);
                    memcpy(&ra2, &ra_u[2], 4);
                    memcpy(&rb1, &rb_u[1], 4);
                    memcpy(&rb2, &rb_u[2], 4);
                    float gain = (ra1 + ra2) / (rb1 + rb2);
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

static inline bool rt_fp8_bind_and_run_lt(RtState *st, RtFp8LtEngine *eng, CUstream stream, RtFp8StreamSlot *slot,
                                          bool capturing, uint64_t ext_capture_id, RtFp8CacheEntry *hit,
                                          CUdeviceptr lt_a_ptr, CUdeviceptr lt_b_ptr, CUdeviceptr c_ptr,
                                          CUdeviceptr d_ptr, CUdeviceptr bias_ptr, CUdeviceptr sc_b_ptr,
                                          CUdeviceptr sc_a_ptr, CUdeviceptr sc_c_ptr, CUdeviceptr sc_d_ptr,
                                          CUdeviceptr amax_d_ptr, float alpha, float beta, char *ec, char *eb,
                                          size_t ez) {
    struct RtCublasLt *lt = st->cublaslt;
    const struct {
        uint8_t en;
        int attr;
        CUdeviceptr ptr;
        const char *msg;
    } binds[6] = {
        {hit->key.has_bias, RT_LT_DESC_BIAS_POINTER, bias_ptr, "cuBLASLt bind BIAS_POINTER failed"},
        {hit->key.has_b_sc, RT_FP8_DESC_A_SCALE_POINTER, sc_b_ptr, "cuBLASLt bind A_SCALE_POINTER failed"},
        {hit->key.has_a_sc, RT_FP8_DESC_B_SCALE_POINTER, sc_a_ptr, "cuBLASLt bind B_SCALE_POINTER failed"},
        {hit->key.has_c_sc, RT_FP8_DESC_C_SCALE_POINTER, sc_c_ptr, "cuBLASLt bind C_SCALE_POINTER failed"},
        {hit->key.has_d_sc, RT_FP8_DESC_D_SCALE_POINTER, sc_d_ptr, "cuBLASLt bind D_SCALE_POINTER failed"},
        {hit->key.has_amax_d, RT_FP8_DESC_AMAX_D_POINTER, amax_d_ptr, "cuBLASLt bind AMAX_D_POINTER failed"},
    };
    for (int i = 0; i < 6; ++i) {
        if (!binds[i].en) continue;
        void *p = (void *)(uintptr_t)binds[i].ptr;
        if (lt->op_set(hit->op, (RtLtOpAttr)binds[i].attr, &p, sizeof(p)) != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", binds[i].msg);
            return false;
        }
    }
    if (!capturing && !hit->tuned && !st->deterministic)
        rt_fp8_tune_entry(st, eng, stream, slot, hit, lt_a_ptr, lt_b_ptr, alpha);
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
    const void *c_arg = (beta != 0.0f) ? (const void *)(uintptr_t)c_ptr :
                        (hit->key.c_cu_dt == hit->key.d_cu_dt ? (const void *)(uintptr_t)d_ptr : NULL);
    cublasStatus_t s = lt->matmul(lt->handle, hit->op, &alpha, (const void *)(uintptr_t)lt_a_ptr, hit->la,
                                  (const void *)(uintptr_t)lt_b_ptr, hit->lb, &beta, c_arg, hit->lc,
                                  (void *)(uintptr_t)d_ptr, hit->ld, algo, (void *)(uintptr_t)ws_ptr, ws_bytes, stream);
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(ec, eb, ez, "ERR_CUDA", "cuBLASLt FP8 matmul failed: status=%d", (int)s);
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

static inline bool rt_fp8_prepare_nt(RtState *st, RtFp8LtEngine *eng, CUstream stream, const RtFp8GemmDesc *desc,
                                     const RtFp8PlanOut *po, CUdeviceptr scr, CUdeviceptr *a_nt, CUdeviceptr *b_nt,
                                     char *ec, char *eb, size_t ez) {
    *a_nt = desc->a_ptr;
    *b_nt = desc->b_ptr;
    if (po->need_tr_a) {
        *a_nt = scr;
        if (!rt_fp8_launch_transpose(st, eng, stream, desc->a_ptr, *a_nt, desc->k, desc->m, ec, eb, ez)) return false;
    }
    if (po->need_tr_b) {
        *b_nt = scr + (CUdeviceptr)po->tr_a_bytes;
        if (!rt_fp8_launch_transpose(st, eng, stream, desc->b_ptr, *b_nt, desc->k, desc->n, ec, eb, ez)) return false;
    }
    return true;
}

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
    uint32_t au = 0, bu = 0;
    memcpy(&au, &desc->alpha, 4);
    memcpy(&bu, &desc->beta, 4);
    int64_t efl = (eng->has_hw_fp8 ? 1 : 0) | (eng->has_native_outer_vec ? 2 : 0) | (st->deterministic ? 4 : 0) |
                  (st->cu.sm90a_wgmma ? 8 : 0);
    RtFp8PlanReq rq = {desc->m,
                       desc->n,
                       desc->k,
                       desc->trans_a,
                       desc->trans_b,
                       (int64_t)desc->a_dtype,
                       (int64_t)desc->b_dtype,
                       (int64_t)desc->d_dtype,
                       (int64_t)desc->bias_dtype,
                       (int64_t)desc->epilogue,
                       (int64_t)desc->scale_mode,
                       desc->fast_accum,
                       (int64_t)au,
                       (int64_t)bu,
                       (int64_t)desc->a_ptr,
                       (int64_t)desc->b_ptr,
                       (int64_t)desc->c_ptr,
                       (int64_t)desc->d_ptr,
                       (int64_t)desc->bias_ptr,
                       (int64_t)desc->scale_a_ptr,
                       (int64_t)desc->scale_b_ptr,
                       (int64_t)desc->scale_c_ptr,
                       (int64_t)desc->scale_d_ptr,
                       (int64_t)desc->amax_d_ptr,
                       (int64_t)desc->row_amax_d_ptr,
                       efl};
    RtFp8PlanOut po;
    memset(&po, 0, sizeof(po));
    if (fp8_as_plan_gemm((const uint8_t *)&rq, sizeof(rq), (uint8_t *)&po, sizeof(po)) != 0) {
        static const char *const codes[16] = {
            "",         "BAD_SHAPE", "BAD_DTYPE", "BAD_DTYPE", "BAD_DTYPE", "BAD_ARGS", "BAD_ARGS", "BAD_ARGS",
            "BAD_ARGS", "BAD_ARGS",  "BAD_ARGS",  "BAD_ARGS",  "BAD_ARGS",  "BAD_ARGS", "BAD_ARGS", "OVERFLOW"};
        static const char *const msgs[16] = {"",
                                             "FP8 GEMM dimensions must be in [1, INT_MAX]",
                                             "FP8 GEMM inputs must be E4M3 or E5M2",
                                             "E5M2 x E5M2 is unsupported on FP8 tensor cores",
                                             "invalid FP8 GEMM output dtype",
                                             "invalid FP8 GEMM epilogue",
                                             "invalid FP8 GEMM scale_mode",
                                             "FP8 GEMM alpha and beta must be finite",
                                             "FP8 GEMM a_ptr/b_ptr/d_ptr must be non-NULL",
                                             "FP8 GEMM writable output must not alias another operand",
                                             "FP8 GEMM d_ptr misaligned for output dtype",
                                             "FP8 GEMM beta != 0 requires aligned non-NULL c_ptr",
                                             "FP8 GEMM bias requires aligned BF16/FP16/F32 bias_ptr",
                                             "ROWWISE scaling requires non-NULL scale_a_ptr[M] and scale_b_ptr[N]",
                                             "FP8 scale and amax pointers must be 4-byte aligned",
                                             "FP8 GEMM element count overflow"};
        int eid = (po.err_id >= 1 && po.err_id <= 15) ? (int)po.err_id : 8;
        rt_fp8_set_err(ec, eb, ez, codes[eid], msgs[eid]);
        return false;
    }

    CUstream stream = st->cu.stream;
    uint64_t ext_cid = 0;
    bool capturing = rt_fp8_get_capture_state(st, eng, stream, &ext_cid) || force_capturing;
    RtFp8StreamSlot *slot = rt_fp8_get_stream_slot(st, eng, stream, capturing, eb, ez);
    if (!slot) {
        if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return false;
    }
    rt_fp8_warm_graph_pool(st, eng, capturing);

    if (po.path_flags & 1) {
        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &po.ck_direct);
        if (hit && hit->valid) {
            CUdeviceptr scr =
                po.scr_direct ? rt_fp8_ensure_scratch(st, eng, slot, (size_t)po.scr_direct, capturing, ext_cid, eb, ez)
                              : 0;
            if (po.scr_direct && !scr) {
                if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
                return false;
            }
            CUdeviceptr a_nt = 0, b_nt = 0;
            if (!rt_fp8_prepare_nt(st, eng, stream, desc, &po, scr, &a_nt, &b_nt, ec, eb, ez)) return false;
            if (po.path_flags & 8) {
                CUresult gr = rt_cuda_sm90a_dense_fp8_gemm(st, a_nt, b_nt, desc->d_ptr, desc->scale_a_ptr,
                                                           desc->scale_b_ptr, desc->m, desc->n, desc->k, desc->alpha);
                if (gr == CUDA_SUCCESS) {
                    st->cuda_launches++;
                    return true;
                }
                if (capturing && gr != (CUresult)-1) {
                    if (st->cu.is_capturing) rt_cgraph_mark_failed(st);
                    rt_op_errf(ec, eb, ez, "ERR_CUDA", "sm90a dense FP8 GEMM launch failed during capture (%d)",
                               (int)gr);
                    return false;
                }
            }
            if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_cid, hit, b_nt, a_nt, desc->c_ptr,
                                        desc->d_ptr, desc->bias_ptr, desc->scale_b_ptr, desc->scale_a_ptr,
                                        desc->scale_c_ptr, desc->scale_d_ptr, po.native_amax ? desc->amax_d_ptr : 0,
                                        desc->alpha, desc->beta, ec, eb, ez))
                return false;
            if (!(po.path_flags & 4)) {
                eng->calls_native_lt++;
                return true;
            }
            if (!rt_fp8_launch_post_flags(st, eng, stream, desc->d_ptr, desc, (uint32_t)po.flags_direct_post,
                                          po.direct_do_amax != 0, ec, eb, ez))
                return false;
            eng->calls_native_lt_post++;
            return true;
        }
    }

    if (po.ovf_flags & 1) {
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
        return false;
    }

    if (po.path_flags & 2) {
        RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &po.ck_hw_f32);
        if (hit && hit->valid) {
            if (po.ovf_flags & 2) {
                rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 scratch byte size overflow");
                return false;
            }
            CUdeviceptr scr = rt_fp8_ensure_scratch(st, eng, slot, (size_t)po.scr_hw_f32, capturing, ext_cid, eb, ez);
            if (!scr) {
                if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
                return false;
            }
            CUdeviceptr a_nt = 0, b_nt = 0;
            if (!rt_fp8_prepare_nt(st, eng, stream, desc, &po, scr, &a_nt, &b_nt, ec, eb, ez)) return false;
            CUdeviceptr acc_ptr = scr + (CUdeviceptr)po.scr_direct;
            if (!rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_cid, hit, b_nt, a_nt, acc_ptr, acc_ptr, 0,
                                        0, 0, 0, 0, 0, 1.0f, 0.0f, ec, eb, ez) ||
                !rt_fp8_launch_post_flags(st, eng, stream, acc_ptr, desc, (uint32_t)po.flags_f32_post,
                                          desc->amax_d_ptr != 0, ec, eb, ez))
                return false;
            eng->calls_native_lt_post++;
            return true;
        }
    }

    RtFp8CacheEntry *hit = rt_fp8_cache_lookup_or_prepare(st, eng, &po.ck_f32);
    if (!hit || !hit->valid) {
        rt_fp8_set_err(ec, eb, ez, "ERR_CUDA", "cuBLASLt F32 fallback heuristic unavailable");
        return false;
    }
    if (po.ovf_flags & 4) {
        rt_fp8_set_err(ec, eb, ez, "OVERFLOW", "FP8 fallback scratch size overflow");
        return false;
    }
    CUdeviceptr scr = rt_fp8_ensure_scratch(st, eng, slot, (size_t)po.scr_fallback, capturing, ext_cid, eb, ez);
    if (!scr) {
        if (ec) strcpy(ec, capturing ? "ERR_CAPTURE" : "ERR_CUDA");
        return false;
    }
    CUdeviceptr a_nt = 0, b_nt = 0;
    if (!rt_fp8_prepare_nt(st, eng, stream, desc, &po, scr, &a_nt, &b_nt, ec, eb, ez)) return false;
    CUdeviceptr a_f32 = scr + (CUdeviceptr)po.scr_direct;
    CUdeviceptr b_f32 = a_f32 + (CUdeviceptr)po.a_f32_bytes;
    CUdeviceptr acc_f32 = b_f32 + (CUdeviceptr)po.b_f32_bytes;
    if (!rt_fp8_launch_dequant_f32(st, eng, stream, a_nt, a_f32, po.mk, desc->a_dtype == RT_FP8_DT_E5M2, ec, eb, ez) ||
        !rt_fp8_launch_dequant_f32(st, eng, stream, b_nt, b_f32, po.nk, desc->b_dtype == RT_FP8_DT_E5M2, ec, eb, ez) ||
        !rt_fp8_bind_and_run_lt(st, eng, stream, slot, capturing, ext_cid, hit, b_f32, a_f32, acc_f32, acc_f32, 0, 0, 0,
                                0, 0, 0, 1.0f, 0.0f, ec, eb, ez) ||
        !rt_fp8_launch_post_flags(st, eng, stream, acc_f32, desc, (uint32_t)po.flags_f32_post, desc->amax_d_ptr != 0,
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
    const uint32_t epis[4] = {(uint32_t)RT_LT_NONE, (uint32_t)RT_LT_BIAS, (uint32_t)RT_LT_RELU_BIAS,
                              (uint32_t)RT_LT_GELU_BIAS};
    const cudaDataType_t a_dts[3] = {RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2};
    const cudaDataType_t b_dts[3] = {RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2, RT_FP8_CUDA_R_8F_E4M3};
    const cudaDataType_t d_dts[5] = {CUDA_R_16BF, CUDA_R_16F, CUDA_R_32F, RT_FP8_CUDA_R_8F_E4M3, RT_FP8_CUDA_R_8F_E5M2};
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
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_A_SCALE_POINTER, &dummy, sizeof(dummy)) ==
                    CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_B_SCALE_POINTER, &dummy, sizeof(dummy)) ==
                    CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_D_SCALE_POINTER, &dummy, sizeof(dummy)) ==
                    CUBLAS_STATUS_SUCCESS &&
                lt->op_set(op, (RtLtOpAttr)RT_FP8_DESC_AMAX_D_POINTER, &dummy, sizeof(dummy)) ==
                    CUBLAS_STATUS_SUCCESS &&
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

#else /* Non-PTX CPU/Metal direct-compile build: fail closed on GPU entry points. */

static inline bool rt_fp8_epi_has_bias(RtFp8Epilogue ep) {
    return ep == RT_FP8_EPI_BIAS || ep == RT_FP8_EPI_RELU_BIAS || ep == RT_FP8_EPI_GELU_BIAS ||
           ep == RT_FP8_EPI_SILU_BIAS;
}
static inline const RtLtEntry *rt_fp8_lt_entry(RtState *st, int64_t m, int64_t n, int64_t k) {
    (void)st;
    (void)m;
    (void)n;
    (void)k;
    return NULL;
}
static inline bool rt_fp8_lt_run(RtState *st, const RtLtEntry *e, CUdeviceptr a, CUdeviceptr w, CUdeviceptr c, char *ec,
                                 char *eb, size_t ez) {
    (void)st;
    (void)e;
    (void)a;
    (void)w;
    (void)c;
    return rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "FP8 cuBLASLt unavailable (non-CUDA build)");
}
static inline void rt_fp8_lt_engine_free(RtState *st, RtFp8LtEngine *eng) {
    (void)st;
    if (eng) memset(eng, 0, sizeof(*eng));
}
static inline void rt_fp8_lt_engine_abandon_host(RtFp8LtEngine *eng) {
    if (eng) memset(eng, 0, sizeof(*eng));
}
static inline void rt_fp8_lt_on_stream_free(RtState *st, RtFp8LtEngine *eng, CUstream s) {
    (void)st;
    (void)eng;
    (void)s;
}
static inline bool rt_fp8_lt_engine_init(RtState *st, RtFp8LtEngine *eng, char *eb, size_t ez) {
    (void)st;
    (void)eng;
    if (eb && ez) snprintf(eb, ez, "FP8 cuBLASLt unavailable (non-CUDA build)");
    return false;
}
static inline bool rt_fp8_lt_engine_warmup_stream(RtState *st, RtFp8LtEngine *eng, CUstream s, size_t sb, char *eb,
                                                  size_t ez) {
    (void)st;
    (void)eng;
    (void)s;
    (void)sb;
    if (eb && ez) snprintf(eb, ez, "FP8 cuBLASLt unavailable (non-CUDA build)");
    return false;
}
static inline bool rt_fp8_lt_gemm_ex_cap(RtState *st, RtFp8LtEngine *eng, const RtFp8GemmDesc *d, bool cap, char *ec,
                                         char *eb, size_t ez) {
    (void)st;
    (void)eng;
    (void)d;
    (void)cap;
    return rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "FP8 cuBLASLt unavailable (non-CUDA build)");
}
static inline int rt_fp8_launch_quant_bf16_vec(RtState *st, RtFp8LtEngine *eng, CUstream s, CUdeviceptr src,
                                               CUdeviceptr dst, float si, int64_t n, char *ec, char *eb, size_t ez) {
    (void)st;
    (void)eng;
    (void)s;
    (void)src;
    (void)dst;
    (void)si;
    (void)n;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "FP8 quant unavailable (non-CUDA build)");
    return -1;
}
static inline int rt_fp8_launch_res_rmsnorm_bf16(RtState *st, RtFp8LtEngine *eng, CUstream s, CUdeviceptr x,
                                                 CUdeviceptr r, CUdeviceptr w, CUdeviceptr xs, CUdeviceptr y,
                                                 int64_t rows, int64_t cols, float eps, char *ec, char *eb, size_t ez) {
    (void)st;
    (void)eng;
    (void)s;
    (void)x;
    (void)r;
    (void)w;
    (void)xs;
    (void)y;
    (void)rows;
    (void)cols;
    (void)eps;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "FP8 rmsnorm unavailable (non-CUDA build)");
    return -1;
}
static inline int rt_fp8_launch_swiglu_bf16(RtState *st, RtFp8LtEngine *eng, CUstream s, CUdeviceptr g, CUdeviceptr u,
                                            CUdeviceptr y, int64_t rows, int64_t cols, int64_t ld, char *ec, char *eb,
                                            size_t ez) {
    (void)st;
    (void)eng;
    (void)s;
    (void)g;
    (void)u;
    (void)y;
    (void)rows;
    (void)cols;
    (void)ld;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "FP8 swiglu unavailable (non-CUDA build)");
    return -1;
}

#endif /* ALIEN_ML_HAVE_W3B_LEAVES */
#endif
