#ifndef ALIEN_ML_RT_CUBLASLT_H
#define ALIEN_ML_RT_CUBLASLT_H

/* NVIDIA cuBLASLt 12/13 C ABI. The hidden Typed Alien-S leaves own descriptor, cache,
 * tuning and graph policy. Keep allocation, handle lifetimes and driver calls here. */
#include <stddef.h>

typedef struct cublasLtContext *RtLtHandle;
typedef struct RtLtOpOpaque *RtLtOp;
typedef struct RtLtLayoutOpaque *RtLtLayout;
typedef struct RtLtTransformOpaque *RtLtTransform;
typedef struct RtLtPreferenceOpaque *RtLtPreference;
typedef struct { uint64_t data[8]; } RtLtAlgo;
typedef struct {
    RtLtAlgo algo;
    size_t workspace_size;
    cublasStatus_t state;
    float waves_count;
    int reserved[4];
} RtLtHeuristic;

typedef enum {
    RT_LT_DESC_TRANSA = 3,
    RT_LT_DESC_TRANSB = 4,
    RT_LT_DESC_EPILOGUE = 7,
    RT_LT_DESC_BIAS_POINTER = 8,
    RT_LT_DESC_AUX_POINTER = 11,
    RT_LT_DESC_AUX_LD = 12
} RtLtOpAttr;

typedef enum {
    RT_LT_PREF_MAX_WORKSPACE_BYTES = 1,
    RT_LT_PREF_REDUCTION_SCHEME_MASK = 3
} RtLtPreferenceAttr;

typedef enum { RT_LT_TRANSFORM_TRANSA = 2 } RtLtTransformAttr;

typedef enum {
    RT_LT_NONE = 1,
    RT_LT_BIAS = 4,
    RT_LT_RELU_BIAS = 2 | 4,
    RT_LT_RELU_AUX_BIAS = 2 | 4 | 128,
    RT_LT_GELU_BIAS = 32 | 4,
    RT_LT_GELU_AUX_BIAS = 32 | 4 | 128,
    RT_LT_DRELU_BGRAD = 8 | 16 | 128,
    RT_LT_DGELU_BGRAD = 64 | 16 | 128,
    /* Lt BGRADA (256: B, len N, stages tb=1) / BGRADB (512: A, len M, stages ta=0). */
    RT_LT_BGRADB = 256,
    RT_LT_BGRADA = 512,
    /* CR8-W3 pseudo-epilogue: Lt BIAS, then an in-place SiLU on the output (Lt has no SiLU epilogue). */
    RT_LT_SILU_BIAS = 4 | 0x10000,
    /* CR10-W1: bias-free activations (Lt RELU / GELU, and Lt NONE + in-place SiLU) for POP_LT_GEMM. */
    RT_LT_RELU = 2,
    RT_LT_GELU = 32,
    RT_LT_SILU = 1 | 0x10000
} RtLtEpilogue;

/* CR11-W1: symbolic-M/N/K fixed-configuration GEMM kernels (zero-stall dynamic-shape route). */
#include "rt_cuda_gemm_sym.h"

/* rt_cuda_plan_ops.h: lazy plan_recsys module load (outside capture). */
static bool rt_cuda_ensure_plan_recsys_mod(RtState *st, char *errcode, char *errbuf, size_t errsz);
/* rt_cuda_tbe_fast.h (plan_recsys module): the SiLU half of RT_LT_SILU_BIAS. */
static bool rt_cr8_silu_inplace(RtState *st, CUdeviceptr x, int64_t n, RtDtype dt, char *errcode, char *errbuf,
                                size_t errsz);

typedef struct {
    int m, n, k, ta, tb, lda, ldb, ldc;
    RtDtype dtype;
    RtLtEpilogue ep;
    int tf32; /* f32 only: "<epilogue>_tf32" selects CUBLAS_COMPUTE_32F_FAST_TF32 */
    int acc;  /* L3: 1 when beta=1.0 (LT_GEMM_ACC with C_in), 0 when beta=0.0 */
} RtLtKey;

typedef struct {
    uint64_t used;
    RtLtKey key;
    RtLtOp op;
    RtLtLayout first, second, out, transpose_input;
    RtLtAlgo algo, no_workspace_algo, det_algo;
    size_t workspace_size, det_workspace_size;
    bool has_no_workspace_algo, has_det_algo, prefer_classic, tune_done;
    unsigned int hot_calls, tune_tries;
} RtLtEntry;

/* Pinned O(1) size-bucketed dead-graph transpose-scratch state matching rt_cublaslt_leaves.aln (4272 B). */
typedef struct {
    uint64_t tbkt_mask;
    int32_t reclaimable_graph_scratch;
    uint32_t _tbkt_pad;
    uint64_t tbkt_gid_max[RT_MAX_CGRAPHS];
    int16_t tbkt_head[64];
    int16_t tbkt_next[RT_MAX_CGRAPHS];
    int16_t tbkt_prev[RT_MAX_CGRAPHS];
    int16_t reclaimable_sc_cnt[RT_MAX_CGRAPHS];
    int8_t tbkt_of_gid[RT_MAX_CGRAPHS];
    uint8_t tbkt_queued[RT_MAX_CGRAPHS];
} RtLtTbktState;

/* Pinned flat C-ABI descriptors matching xa-lt-layout-src in rt_cublaslt_leaves.aln. */
typedef struct { int64_t dev_ptr, numel, nbytes, dtype, flags, slot_id; } RtLtSlotDesc;
typedef struct { int64_t handle, off, has_off; } RtLtHandleOff;
typedef struct { int64_t err_code, dev_ptr, numel, nbytes; } RtLtViewOut;
typedef struct {
    int64_t st_tf32, bias_given, aux_given;
    RtLtKey key;
} RtLtExecReq;
typedef struct {
    int64_t err_code, aux_ld;
    RtLtKey key;
} RtLtExecOut;
typedef struct {
    int64_t cu_dt, transpose_first, trans_first, trans_second, native_ep;
    int64_t first_rows, first_cols, first_ld, second_rows, second_cols, second_ld;
    int64_t out_rows, out_cols, out_ld, tr_rows, compute;
} RtLtDescGeom;
typedef struct { int64_t a_bytes, b_bytes, bias_bytes, c_bytes, total, a_elems, b_elems, c_elems; } RtLtCgScratch;
typedef struct { int64_t eligible, tile, gx, gy, bx, fn_idx; } RtLtSiluPlan;
typedef struct {
    int64_t flags, first, count, scratch_cap, env_budget_ns, rsv;
    RtLtKey key;
} RtLtSelReq;
typedef struct { int64_t eligible, use_ws_tail, out_bytes, available, try_classic, try_sweep, budget_ns, confirm_ns; } RtLtSelPlan;
typedef struct { int64_t eligible, batch_reps, n_samples, skip_classic; } RtLtPlainCfg;
/* Shared 64-byte lookup work area followed by the query key. */
typedef struct { int64_t work[8]; RtLtKey key; } RtLtCacheMeta;
typedef struct {
    int64_t n_spare_ws, n_free_ws, n_sc, in_use_skip;
    uint64_t free_ws[18], sc_ptrs[18];
} RtLtReapOut;
typedef struct {
    uint32_t inited, nt, ns, splitk, swz, red_mask, ti, g, si, sw;
    uint32_t out_tile, out_stage, out_sk, out_sw, out_r2, pad;
} RtLtSweepState;
typedef struct { uint32_t off, slen; } RtLtTokSpan;
typedef struct { int64_t vid, v0, v1, v2, v3, v4, is_prep, is_acc; } RtLtVerbOut;
typedef struct {
    uint32_t attr, sz;
    uint64_t val;
} RtLtDescAttr;
typedef struct {
    uint64_t cu_dt, rows, cols;
    int64_t ld;
} RtLtDescLay;

#define O(T, f, v) (offsetof(T, f) == (v))
#define K(f, v) O(RtLtKey, f, v)
#define E(f, v) O(RtLtEntry, f, v)
#define G(f, v) O(RtLtDescGeom, f, v)
#define R(f, v) O(RtLtReapOut, f, v)
#define S(f, v) O(RtLtSweepState, f, v)
#define V(f, v) O(RtLtVerbOut, f, v)
#define T(f, v) O(RtLtTbktState, f, v)
_Static_assert(sizeof(RtLtKey)==48 && K(m,0) && K(n,4) && K(k,8) && K(ta,12) && K(tb,16) && K(lda,20) && K(ldb,24) && K(ldc,28) && K(dtype,32) && K(ep,36) && K(tf32,40) && K(acc,44), "RtLtKey ABI");
_Static_assert(RT_SYM_MODE_OFF==0 && RT_SYM_MODE_ON==1 && RT_SYM_MODE_AUTO==2 && DT_F32==0 && DT_F16==7 && DT_BF16==8 &&
               CUBLAS_OP_N==0 && CUBLAS_OP_T==1 && RT_LT_DESC_TRANSA==3 && RT_LT_DESC_TRANSB==4 &&
               RT_LT_DESC_EPILOGUE==7 && RT_LT_DESC_BIAS_POINTER==8 && RT_LT_DESC_AUX_POINTER==11 &&
               RT_LT_DESC_AUX_LD==12 && RT_LT_NONE==1 && RT_LT_RELU==2 && RT_LT_BIAS==4 && RT_LT_RELU_BIAS==6 &&
               RT_LT_GELU==32 && RT_LT_GELU_BIAS==36 && RT_LT_RELU_AUX_BIAS==134 && RT_LT_DRELU_BGRAD==152 &&
               RT_LT_GELU_AUX_BIAS==164 && RT_LT_DGELU_BGRAD==208 && RT_LT_BGRADB==256 && RT_LT_BGRADA==512 &&
               RT_LT_SILU==65537 && RT_LT_SILU_BIAS==65540, "RtLt enums ABI");
_Static_assert(sizeof(RtLtAlgo)==64 && sizeof(RtLtHeuristic)==96 && O(RtLtHeuristic,algo,0) && O(RtLtHeuristic,workspace_size,64) && O(RtLtHeuristic,state,72) && CUBLAS_STATUS_SUCCESS==0, "RtLtHeuristic ABI");
_Static_assert(sizeof(RtLtEntry)==320 && E(used,0) && E(key,8) && E(op,56) && E(algo,96) && E(no_workspace_algo,160) && E(det_algo,224) && E(workspace_size,288) && E(det_workspace_size,296) && E(has_no_workspace_algo,304) && E(has_det_algo,305) && E(prefer_classic,306) && E(tune_done,307) && E(hot_calls,308) && E(tune_tries,312) && E(transpose_input,88), "RtLtEntry ABI");
_Static_assert(sizeof(RtLtSlotDesc)==48 && O(RtLtSlotDesc,slot_id,40) && sizeof(RtLtHandleOff)==24 && sizeof(RtLtViewOut)==32 && sizeof(RtLtExecReq)==72 && O(RtLtExecReq,key,24) && sizeof(RtLtExecOut)==64 && O(RtLtExecOut,key,16) && sizeof(RtLtCgScratch)==64 && sizeof(RtLtSiluPlan)==48 && sizeof(RtLtSelReq)==96 && O(RtLtSelReq,key,48) && sizeof(RtLtSelPlan)==64 && sizeof(RtLtPlainCfg)==32 && sizeof(RtLtCacheMeta)==112 && O(RtLtCacheMeta,key,64), "RtLt W3B flat ABI");
_Static_assert(sizeof(RtLtDescGeom)==128 && G(cu_dt,0) && G(transpose_first,8) && G(trans_first,16) && G(trans_second,24) && G(native_ep,32) && G(first_rows,40) && G(first_cols,48) && G(first_ld,56) && G(second_rows,64) && G(second_cols,72) && G(second_ld,80) && G(out_rows,88) && G(out_cols,96) && G(out_ld,104) && G(tr_rows,112) && G(compute,120), "RtLtDescGeom ABI");
_Static_assert(sizeof(RtLtReapOut)==320 && R(n_spare_ws,0) && R(n_free_ws,8) && R(n_sc,16) && R(in_use_skip,24) && R(free_ws,32) && R(sc_ptrs,176) && sizeof(RtLtSweepState)==64 && S(inited,0) && S(nt,4) && S(ns,8) && S(splitk,12) && S(swz,16) && S(red_mask,20) && S(ti,24) && S(g,28) && S(si,32) && S(sw,36) && S(out_tile,40) && S(out_stage,44) && S(out_sk,48) && S(out_sw,52) && S(out_r2,56) && sizeof(RtLtTokSpan)==8 && O(RtLtTokSpan,off,0) && O(RtLtTokSpan,slen,4) && sizeof(RtLtVerbOut)==64 && V(vid,0) && V(v0,8) && V(v1,16) && V(v2,24) && V(v3,32) && V(v4,40) && V(is_prep,48) && V(is_acc,56) && sizeof(RtLtDescAttr)==16 && O(RtLtDescAttr,attr,0) && O(RtLtDescAttr,sz,4) && O(RtLtDescAttr,val,8) && sizeof(RtLtDescLay)==32 && O(RtLtDescLay,cu_dt,0) && O(RtLtDescLay,rows,8) && O(RtLtDescLay,cols,16) && O(RtLtDescLay,ld,24), "RtLt W8A structs ABI");
_Static_assert(sizeof(RtLtTbktState)==4272 && T(tbkt_mask,0) && T(tbkt_gid_max,16) && T(tbkt_head,2080) && T(tbkt_next,2208) && T(tbkt_prev,2724) && T(reclaimable_sc_cnt,3240) && T(tbkt_of_gid,3756) && T(tbkt_queued,4014) && sizeof(((RtCudaGraph *)0)->in_use)==1 && RT_MAX_CGRAPHS==258, "RtLtTbktState ABI");
#undef T
#undef V
#undef S
#undef R
#undef G
#undef E
#undef K
#undef O

#ifndef ALIEN_ML_HAVE_W8A_CUBLAS_LEAVES
#error "ext/ml/rt_cublaslt.h requires Wave 8A freestanding Alien-S leaves (-DALIEN_ML_HAVE_W8A_CUBLAS_LEAVES and rt_w8a_cublas_leaves_{a,b,c}.o)"
#endif
#ifndef ALIEN_ML_HAVE_W3B_LEAVES
#error "rt_cublaslt.h requires -DALIEN_ML_HAVE_W3B_LEAVES and ext/ml/kernels/rt_cublaslt_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_C9E_LEAVES
#error "rt_cublaslt.h requires ALIEN_ML_HAVE_C9E_LEAVES"
#endif
extern int64_t c9e_lt_eligible(int64_t, int64_t, int64_t, int64_t);

#define RT_LT_CACHE_SIZE 256
#define RT_LT_PLAIN_CACHE_SIZE 512
#define RT_LT_GRAPH_RESERVES 4
#define RT_LT_WORKSPACE_BYTES (32 * 1024 * 1024)
_Static_assert(CUBLAS_STATUS_SUCCESS == 0 && RT_LT_WORKSPACE_BYTES == 33554432, "C9E algorithm limits");
#define RT_LT_TUNE_MIN_FMA UINT64_C(134217728)
#define RT_LT_TUNE_MAX_FMA UINT64_C(4398046511104)
#define RT_LT_PREPARE_CANDIDATES 32
#define RT_LT_PLAIN_CANDIDATES 64
#define RT_LT_PREPARE_CANDIDATES_16 RT_LT_PLAIN_CANDIDATES
#define RT_LT_HOT_WINDOW 32
#define RT_LT_PLAIN_HOT_WINDOW RT_LT_HOT_WINDOW
#define RT_LT_TUNE_WARMUPS 2
#define RT_LT_TUNE_SAMPLES 5
#define RT_LT_SELECT_BUDGET_NS UINT64_C(200000000)
#define RT_LT_ACC_F32_SWEEP_BUDGET_NS UINT64_C(1200000000)
#define RT_LT_SELECT_PRUNE_RATIO 1.20f
#define RT_LT_SELECT_WIN_RATIO 0.97f
#define RT_LT_ACC_F32_WIN_RATIO 0.995f
#define RT_LT_PLAIN_MAX_BUDGET_NS UINT64_C(800000000)
#define RT_LT_PLAIN_DRAIN_NS UINT64_C(200000000)
enum { RT_LT_EVENT_NOT_READY = 600 };
/* CR11-W8: cublasLtReductionScheme_t bits, cublasLtMatmulAlgoConfigAttributes_t ids. */
enum { RT_LT_RED_INPLACE = 1, RT_LT_RED_COMPUTE_TYPE = 2, RT_LT_RED_OUTPUT_TYPE = 4, RT_LT_RED_ALL = 7 };
enum { RT_LT_ALGO_SPLITK_NUM = 2, RT_LT_ALGO_REDUCTION_SCHEME = 3 };

typedef struct RtLtScratch {
    CUdeviceptr ptr;
    size_t bytes;
    struct RtLtScratch *previous;
} RtLtScratch;

/* Concurrent streams must not share split-K partials or transpose scratch. */
typedef struct {
    CUstream stream;
    CUdeviceptr workspace;
    RtLtScratch *scratch;
    CUevent plain_start, plain_stop;
} RtLtStreamBufs;

/* A family ignores m and lda. Bucket b represents M = 2^b for cold dynamic shapes. */
#define RT_LT_FAM_BUCKETS 17
#define RT_LT_FAM_CACHE 32
typedef struct {
    RtLtKey key;
    uint64_t used; /* LRU clock; 0 = free slot */
    uint32_t have, tried, warmed; /* bucket bits with an algorithm / already queried / already warmed */
    RtLtAlgo algo[RT_LT_FAM_BUCKETS];
} RtLtFamily;

#define RT_LT_MAX_GRAPH_STREAMS 18

typedef struct {
    CUstream stream;
    CUdeviceptr ws;
    RtLtScratch *scratch;
    uint64_t sc_bytes;
} RtLtGraphWsSlot;

/* Pinned O(1) graph workspace & transpose-scratch lease state matching w8a_lt_* (188,776 B). */
typedef struct {
    RtLtGraphWsSlot graph_ws[RT_MAX_CGRAPHS][RT_LT_MAX_GRAPH_STREAMS];
    CUdeviceptr spare_graph_ws[RT_MAX_CGRAPHS * RT_LT_MAX_GRAPH_STREAMS];
    uint64_t spare_sc_bytes[RT_LT_MAX_GRAPH_STREAMS];
    uint64_t graph_ws_recycled;
    uint64_t max_transpose_bytes;
    int32_t n_graph_ws[RT_MAX_CGRAPHS];
    int32_t reclaimable_gids[RT_MAX_CGRAPHS];
    int32_t total_graph_slots;
    int32_t live_graph_ws_total;
    int32_t reclaimable_graph_ws;
    int32_t n_reclaimable_gids;
    int16_t reclaimable_ws_cnt[RT_MAX_CGRAPHS];
    uint8_t reclaimable_queued[RT_MAX_CGRAPHS];
    uint8_t _pad[2];
} RtLtLeaseCore;

#define RT_O(T, f, v) (offsetof(T, f) == (v))
_Static_assert(sizeof(RtLtStreamBufs) == 40 && RT_O(RtLtStreamBufs, stream, 0) && RT_O(RtLtStreamBufs, workspace, 8) &&
                   RT_O(RtLtStreamBufs, scratch, 16) && RT_O(RtLtStreamBufs, plain_start, 24) &&
                   RT_O(RtLtStreamBufs, plain_stop, 32) && sizeof(RtLtGraphWsSlot) == 32 &&
                   RT_O(RtLtGraphWsSlot, stream, 0) && RT_O(RtLtGraphWsSlot, ws, 8) &&
                   RT_O(RtLtGraphWsSlot, scratch, 16) && RT_O(RtLtGraphWsSlot, sc_bytes, 24) &&
                   RT_O(RtLtFamily, key, 0) && RT_O(RtLtFamily, used, 48) && sizeof(RtLtFamily) == 1160 && RT_O(RtLtFamily, have, 56) && RT_O(RtLtFamily, tried, 60) &&
                   RT_O(RtLtFamily, warmed, 64) && RT_O(RtLtFamily, algo, 72) && RT_LT_MAX_GRAPH_STREAMS == 18 &&
                   RT_LT_FAM_BUCKETS == 17 && RT_LT_CACHE_SIZE == 256 && RT_LT_GRAPH_RESERVES == 4 &&
                   RT_LT_PLAIN_CACHE_SIZE == 512 && RT_LT_FAM_CACHE == 32 &&
                   RT_LT_HOT_WINDOW == 32 && RT_LT_PLAIN_HOT_WINDOW == 32 && RT_LT_PLAIN_CANDIDATES == 64 &&
                   RT_LT_PREPARE_CANDIDATES_16 == 64 && RT_LT_TUNE_MIN_FMA == UINT64_C(134217728) &&
                   RT_LT_TUNE_MAX_FMA == UINT64_C(4398046511104) && RT_LT_EVENT_NOT_READY == 600,
               "RtLtStreamBufs/GraphWsSlot/Family/Tuning ABI");
_Static_assert(sizeof(RtLtLeaseCore) == 188776 && RT_O(RtLtLeaseCore, graph_ws, 0) &&
                   RT_O(RtLtLeaseCore, spare_graph_ws, 148608) && RT_O(RtLtLeaseCore, spare_sc_bytes, 185760) &&
                   RT_O(RtLtLeaseCore, graph_ws_recycled, 185904) && RT_O(RtLtLeaseCore, max_transpose_bytes, 185912) &&
                   RT_O(RtLtLeaseCore, n_graph_ws, 185920) && RT_O(RtLtLeaseCore, reclaimable_gids, 186952) &&
                   RT_O(RtLtLeaseCore, total_graph_slots, 187984) && RT_O(RtLtLeaseCore, live_graph_ws_total, 187988) &&
                   RT_O(RtLtLeaseCore, reclaimable_graph_ws, 187992) && RT_O(RtLtLeaseCore, n_reclaimable_gids, 187996) &&
                   RT_O(RtLtLeaseCore, reclaimable_ws_cnt, 188000) && RT_O(RtLtLeaseCore, reclaimable_queued, 188516),
               "RtLtLeaseCore ABI");
#undef RT_O

struct RtCublasLt {
    void *lib;
    RtLtHandle handle;
    /* Only pref16 permits reduction in the output type. */
    RtLtPreference pref, no_workspace_pref, pref16;
    RtLtTransform transpose;
    RtLtStreamBufs bufs[RT_CUBLAS_MAX_WORKSPACES];
    int n_bufs;
    /* Detach freed streams until no live graph can replay their buffers. */
    RtLtStreamBufs *retired;
    int n_retired, cap_retired;
    /* Public leases are per (graph, capture stream); synchronous plans share one workspace. */
    RtLtLeaseCore lease;
    /* O(1) size-bucketed dead-graph transpose-scratch index (bucket b = floor(log2(max_sc))). */
    RtLtTbktState tbkt;
    CUdeviceptr plan_ws;
    int n_spare_graph_ws;
    bool reap_pending;
    RtLtStreamBufs spare_transpose[RT_LT_MAX_GRAPH_STREAMS], plan_transpose;
    CUevent tune_start, tune_stop;
    CUresult (*event_query)(CUevent);
    CUmodule silu_gemm_mod;
    CUfunction fn_silu[12];
    int silu_gemm_state; /* 0 = untested, 1 = loaded, -1 = unavailable/disabled */
    bool plain_enabled;
    uint64_t clock, plain_clock;
    uint16_t entries_ht[2 * RT_LT_CACHE_SIZE], plain_ht[2 * RT_LT_PLAIN_CACHE_SIZE];
    RtLtEntry entries[RT_LT_CACHE_SIZE], plain_entries[RT_LT_PLAIN_CACHE_SIZE];
    int n_plain_entries;
    RtLtFamily fam[RT_LT_FAM_CACHE];
    uint64_t fam_clock;
    cublasStatus_t (*create)(RtLtHandle *);
    cublasStatus_t (*destroy)(RtLtHandle);
    cublasStatus_t (*op_create)(RtLtOp *, cublasComputeType_t, cudaDataType_t);
    cublasStatus_t (*op_destroy)(RtLtOp);
    cublasStatus_t (*op_set)(RtLtOp, RtLtOpAttr, const void *, size_t);
    cublasStatus_t (*layout_create)(RtLtLayout *, cudaDataType_t, uint64_t, uint64_t, int64_t);
    cublasStatus_t (*layout_destroy)(RtLtLayout);
    cublasStatus_t (*pref_create)(RtLtPreference *);
    cublasStatus_t (*pref_destroy)(RtLtPreference);
    cublasStatus_t (*pref_set)(RtLtPreference, RtLtPreferenceAttr, const void *, size_t);
    cublasStatus_t (*transform_create)(RtLtTransform *, cudaDataType_t);
    cublasStatus_t (*transform_destroy)(RtLtTransform);
    cublasStatus_t (*transform_set)(RtLtTransform, RtLtTransformAttr, const void *, size_t);
    cublasStatus_t (*transform)(RtLtHandle, RtLtTransform, const void *, const void *, RtLtLayout,
                                const void *, const void *, RtLtLayout, void *, RtLtLayout, CUstream);
    cublasStatus_t (*heuristic)(RtLtHandle, RtLtOp, RtLtLayout, RtLtLayout,
                               RtLtLayout, RtLtLayout, RtLtPreference, int, RtLtHeuristic *, int *);
    cublasStatus_t (*matmul)(RtLtHandle, RtLtOp, const void *, const void *, RtLtLayout,
                            const void *, RtLtLayout, const void *, const void *, RtLtLayout,
                            void *, RtLtLayout, const RtLtAlgo *, void *, size_t, CUstream);
    /* Optional host validation for bucket reuse. */
    cublasStatus_t (*algo_check)(RtLtHandle, RtLtOp, RtLtLayout, RtLtLayout, RtLtLayout, RtLtLayout,
                                 const RtLtAlgo *, RtLtHeuristic *);
    /* CR11-W8: optional algorithm config accessors (ALIEN_ML_GEMM_FP32_REDUCTION rewrites split-K schemes). */
    cublasStatus_t (*algo_cfg_get)(const RtLtAlgo *, int, void *, size_t, size_t *);
    cublasStatus_t (*algo_cfg_set)(RtLtAlgo *, int, const void *, size_t);
    RtSymGemm sym;
};

extern int64_t w8a_lt_reap_gid(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_on_cgraph_free(uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_drain_next_tbkt_gid(uint8_t *, int64_t, int64_t, int64_t);
extern int64_t w8a_lt_recycle_ws(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t);
extern int64_t w8a_lt_extract_gid_sc(uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_claim_graph_ws(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_claim_graph_sc(uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_prepare_sc_plan(uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_stream_buf_op(uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_warm_ws_plan(int64_t, int64_t, int64_t, int64_t);
extern int64_t w8a_lt_cgraph_collect_pending(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_heur_scan(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_heur_query_plan(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_entry_commit_algo(uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t);
extern int64_t w8a_lt_entry_install_checked(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, const uint8_t *, int64_t, int64_t);
extern int64_t w8a_lt_hot_tune_step(uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t w8a_lt_sweep_init_step(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_wait_event_step(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t w8a_lt_init_policy(const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t);
extern int64_t w8a_lt_cand_filter(const uint8_t *, int64_t, int64_t, int64_t, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_desc_attr_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_fam_bucket_order(int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_fam_warm_filter(uint8_t *, int64_t, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_fam_warm_fail(uint8_t *, int64_t, int64_t, int64_t);
extern int64_t w8a_lt_sym_route_policy(int64_t, int64_t, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_exec_launch_plan(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8a_lt_verb_parse(const uint8_t *, int64_t, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
/* A slice always carries the size of the referenced object, never sizeof(pointer). */
#define LT_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define LT_IO(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define LT_TEXT(s) (const uint8_t *)((s) ? (s) : ""), (int64_t)((s) ? strlen(s) : 0)
#define LT_LEAF(name, ...) extern __attribute__((visibility("hidden"))) int64_t lt_as_##name(__VA_ARGS__)
#define LT_BUF uint8_t *, int64_t
#define LT_SRC const uint8_t *, int64_t
LT_LEAF(pack_key, LT_BUF);
LT_LEAF(slot_fits, int64_t, int64_t, int64_t, int64_t, int64_t);
LT_LEAF(find_entry, LT_SRC, LT_BUF, LT_BUF, int64_t);
LT_LEAF(touch_sibling, LT_BUF, LT_BUF, int64_t);
LT_LEAF(touch_family, LT_BUF, LT_BUF, int64_t);
LT_LEAF(family_next, LT_BUF, LT_BUF, int64_t);
LT_LEAF(family_commit, LT_BUF, int64_t, LT_SRC, int64_t);
LT_LEAF(pending_layout, LT_SRC, LT_BUF, int64_t, int64_t, LT_BUF);
LT_LEAF(scratch_slots, LT_SRC, int64_t, int64_t, LT_BUF, LT_BUF);
LT_LEAF(append_heuristics, LT_BUF, int64_t, int64_t, LT_SRC, int64_t, LT_BUF);
LT_LEAF(cache_fallback, LT_BUF, LT_SRC, int64_t, int64_t);
LT_LEAF(plain_action, LT_BUF, int64_t, int64_t);
LT_LEAF(plain_search, LT_SRC, LT_SRC, int64_t, LT_BUF);
LT_LEAF(trial_plan, LT_BUF, int64_t, LT_SRC, LT_SRC, LT_BUF);
LT_LEAF(trial_step, LT_BUF, int64_t);
LT_LEAF(query_count, int64_t, int64_t);
LT_LEAF(matmul_retry, int64_t, int64_t, int64_t, int64_t);
LT_LEAF(tune_now, int64_t, int64_t, int64_t, int64_t, int64_t);
LT_LEAF(wire_tokens, LT_SRC, int64_t);
LT_LEAF(wire_token, LT_SRC, LT_BUF, int64_t);
#undef LT_SRC
#undef LT_BUF
#undef LT_LEAF
extern int64_t lt_as_ep_info(int64_t);
extern int64_t lt_as_parse_epilogue(const uint8_t *, int64_t);
extern int64_t lt_as_parse_tune_min_hits(const uint8_t *, int64_t);
extern int64_t lt_as_parse_budget_ns(const uint8_t *, int64_t);
extern int64_t lt_as_parse_scratch_cap(const uint8_t *, int64_t);
extern int64_t lt_as_cold_buckets_off(const uint8_t *, int64_t);
extern int64_t lt_as_sm_ge_100(const uint8_t *, int64_t);
extern int64_t lt_as_confirm_reserve_ns(int64_t);
extern int64_t lt_as_parse_handle_off(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_resolve_view_off(const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_dev_overlap(int64_t, int64_t, int64_t, int64_t);
extern int64_t lt_as_exec_validate(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_desc_geom(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_transpose_bytes(const uint8_t *, int64_t);
extern int64_t lt_as_tmp_bytes_checked(int64_t, int64_t);
extern int64_t lt_as_cgraph_scratch_layout(const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_silu_plan(const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_select_plan(const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_plain_tune_cfg(int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_plain_budget_ns(int64_t);
extern int64_t lt_as_fp32_reduce_splits(int64_t, int64_t, int64_t);
extern int64_t lt_as_median_u32(uint8_t *, int64_t, int64_t);
extern int64_t lt_as_m_bucket(int64_t);
extern int64_t lt_as_key_eq(const uint8_t *, int64_t, const uint8_t *, int64_t);
extern int64_t lt_as_cache_lookup(const uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_merge_heuristics(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_bucket_sibling(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_family_find(const uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t lt_as_family_warm_m(int64_t, int64_t, int64_t);
extern int64_t lt_as_tbkt_of(int64_t);
extern int64_t lt_as_tbkt_remove(uint8_t *, int64_t, int64_t);
extern int64_t lt_as_tbkt_push(uint8_t *, int64_t, int64_t, int64_t, int64_t);
extern int64_t lt_as_tbkt_pick_gid(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t);
extern int64_t lt_as_scratch_grow_cap(int64_t, int64_t);
extern int64_t lt_as_spare_target(const uint8_t *, int64_t, int64_t, int64_t);

/* The cuBLASLt epilogue helpers backed by lt_as_ep_info. */
static inline uint32_t rt_lt_native_epilogue(RtLtEpilogue ep) { return (uint32_t)(lt_as_ep_info((int64_t)ep) & 65535); }
static inline bool rt_lt_ep_has_silu(RtLtEpilogue ep) { return ((lt_as_ep_info((int64_t)ep) >> 17) & 1) != 0; }
static inline bool rt_lt_ep_forward(RtLtEpilogue ep) { return ((lt_as_ep_info((int64_t)ep) >> 18) & 1) != 0; }
static inline bool rt_lt_ep_is_bgrad(RtLtEpilogue ep) { return ((lt_as_ep_info((int64_t)ep) >> 21) & 1) != 0; }
static inline bool rt_lt_ep_bias_is_m(RtLtEpilogue ep) { return ((lt_as_ep_info((int64_t)ep) >> 22) & 1) != 0; }

/* Plan epilogue callers predate explicit leading dimensions and use packed rows. */
static inline RtLtKey rt_lt_packed_defaults(RtLtKey key) {
    (void)lt_as_pack_key(LT_IO(key));
    return key;
}

static inline void rt_lt_pack_slot(const RtSlot *s, RtLtSlotDesc *d) {
    *d = s ? (RtLtSlotDesc){(int64_t)s->dev_ptr, s->numel, (int64_t)s->nbytes, s->dtype,
        1 | (s->is_cuda ? 2 : 0) | (s->is_kv_pool ? 4 : 0) | (rt_slot_is_readonly(s) ? 8 : 0),
        (int64_t)(uintptr_t)s} : (RtLtSlotDesc){0};
}

static void rt_lt_entry_destroy(struct RtCublasLt *lt, RtLtEntry *e) {
    if (e->transpose_input) lt->layout_destroy(e->transpose_input);
    if (e->out) lt->layout_destroy(e->out);
    if (e->second) lt->layout_destroy(e->second);
    if (e->first) lt->layout_destroy(e->first);
    if (e->op) lt->op_destroy(e->op);
}

static void rt_lt_free_scratch(RtState *st, RtLtScratch *scratch) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    while (scratch) {
        RtLtScratch *previous = scratch->previous;
        if (!cap_blocked && scratch->ptr) st->cu.cuMemFree_v2(scratch->ptr);
        free(scratch);
        scratch = previous;
    }
}

static void rt_lt_free_previous(RtState *st, RtLtScratch *scratch) {
    if (!scratch) return;
    rt_lt_free_scratch(st, scratch->previous);
    scratch->previous = NULL;
}

/* Frees one stream's workspace and every scratch generation it still holds. */
static void rt_lt_free_bufs(RtState *st, RtLtStreamBufs *bufs) {
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (!cap_blocked && bufs->workspace) st->cu.cuMemFree_v2(bufs->workspace);
    rt_lt_free_scratch(st, bufs->scratch);
    if (!cap_blocked && bufs->plain_start) st->cu.cuEventDestroy_v2(bufs->plain_start);
    if (!cap_blocked && bufs->plain_stop) st->cu.cuEventDestroy_v2(bufs->plain_stop);
    memset(bufs, 0, sizeof(*bufs));
}

/* rt_cuda_graph.h marks an aborted capture so an incomplete graph cannot replay. */
static void rt_cgraph_mark_failed(RtState *st);

/* Use maintained counts; never scan graphs or plans on the eager path. */
static bool rt_lt_graphs_live(const RtState *st) {
    return st && (st->live_cgraph_count > 0 || st->live_plan_cgraph_count > 0);
}

#ifdef ALIEN_ML_RT_FFI_SELFTEST
static int g_st_ws_graph_scans = 0;
#define RT_LT_NOTE_GRAPH_SCAN() (g_st_ws_graph_scans++)
#else
#define RT_LT_NOTE_GRAPH_SCAN() ((void)0)
#endif

static CUdeviceptr rt_lt_recycle_workspace(RtState *st);

static void rt_lt_tbkt_push(struct RtCublasLt *lt, int gid, size_t max_bytes, int sc_cnt) {
    if (lt) (void)lt_as_tbkt_push(LT_IO(lt->tbkt), gid, max_bytes, sc_cnt);
}

static inline int64_t rt_lt_cg_meta(void) {
    return (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 32));
}

static inline void rt_lt_sync_gid_sc_bytes(struct RtCublasLt *lt, int gid) {
    int n = lt->lease.n_graph_ws[gid];
    if (n > RT_LT_MAX_GRAPH_STREAMS) n = RT_LT_MAX_GRAPH_STREAMS;
    for (int k = 0; k < n; ++k)
        lt->lease.graph_ws[gid][k].sc_bytes =
            lt->lease.graph_ws[gid][k].scratch ? (uint64_t)lt->lease.graph_ws[gid][k].scratch->bytes : 0u;
}

static inline void rt_lt_sync_spare_sc_bytes(struct RtCublasLt *lt) {
    for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s)
        lt->lease.spare_sc_bytes[s] = lt->spare_transpose[s].scratch ? (uint64_t)lt->spare_transpose[s].scratch->bytes : 0u;
}

/* Reap at most 18 leases. The leaf rejects queued graph IDs that have since been reused. */
static void rt_cublaslt_reap_one_gid(RtState *st, int i) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || i <= 0 || i >= RT_MAX_CGRAPHS) return;
    (void)lt_as_tbkt_remove(LT_IO(lt->tbkt), i);
    RtLtReapOut ro = {.n_spare_ws = lt->n_spare_graph_ws};
    if (w8a_lt_reap_gid(LT_IO(lt->lease), LT_IN(st->cgraphs), (int64_t)i, rt_lt_cg_meta(), LT_IO(ro)) <= 0)
        return;
    lt->n_spare_graph_ws = (int)ro.n_spare_ws;
    for (int64_t f = 0; f < ro.n_free_ws; ++f) st->cu.cuMemFree_v2((CUdeviceptr)ro.free_ws[f]);
    if (ro.n_sc > 0) rt_lt_sync_spare_sc_bytes(lt);
    for (int64_t k = 0; k < ro.n_sc; ++k) {
        RtLtScratch *sc = (RtLtScratch *)(uintptr_t)ro.sc_ptrs[k];
        /* Dead graph i's private scratch generations are unreferenced by any other graph. */
        rt_lt_free_previous(st, sc);
        int target = (int)lt_as_spare_target(LT_IN(lt->lease.spare_sc_bytes), RT_LT_MAX_GRAPH_STREAMS,
                                             (int64_t)sc->bytes);
        if (target >= 0) {
            rt_lt_free_scratch(st, lt->spare_transpose[target].scratch);
            lt->spare_transpose[target].scratch = sc;
            lt->lease.spare_sc_bytes[target] = (uint64_t)sc->bytes;
        } else {
            rt_lt_free_scratch(st, sc);
        }
    }
}

/* Index dead leases by graph and scratch size, without scanning the graph table. */
static void rt_cublaslt_on_cgraph_free(RtState *st, int gid) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    rt_lt_sync_gid_sc_bytes(lt, gid);
    uint64_t sc_info[2] = {0, 0};
    if (w8a_lt_on_cgraph_free(LT_IO(lt->lease), (int64_t)gid, LT_IO(sc_info)) == 1)
        rt_lt_tbkt_push(lt, gid, (size_t)sc_info[0], (int)sc_info[1]);
    if (lt->lease.n_graph_ws[gid] != 0 && st->cu.is_capturing) lt->reap_pending = true;
}

/* Drain only queued graphs, tolerating stale IDs and corrupt counts. */
static void rt_cublaslt_drain_reclaimable(RtState *st) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || st->cu.is_capturing) return;
    if (lt->lease.n_reclaimable_gids < 0 || lt->lease.n_reclaimable_gids > RT_MAX_CGRAPHS)
        lt->lease.n_reclaimable_gids = 0;
    while (lt->lease.n_reclaimable_gids > 0) {
        int qid = lt->lease.reclaimable_gids[--lt->lease.n_reclaimable_gids];
        rt_cublaslt_reap_one_gid(st, qid);
    }
    for (int iter = 0; iter < RT_MAX_CGRAPHS; ++iter) {
        int64_t pk = w8a_lt_drain_next_tbkt_gid(LT_IO(lt->tbkt), 0, 0);
        if (pk == 0) break;
        rt_cublaslt_reap_one_gid(st, (int)(pk & 65535));
        (void)w8a_lt_drain_next_tbkt_gid(LT_IO(lt->tbkt), 1, pk);
    }
}

/* Defer teardown during capture. Retired streams drain after the last live graph. */
static void rt_cublaslt_reap_retired(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    if (st->cu.is_capturing) {
        lt->reap_pending = true;
        return;
    }
    rt_cublaslt_drain_reclaimable(st);
    if (!rt_lt_graphs_live(st)) {
        while (lt->n_spare_graph_ws > RT_LT_GRAPH_RESERVES) {
            CUdeviceptr excess = lt->lease.spare_graph_ws[--lt->n_spare_graph_ws];
            lt->lease.spare_graph_ws[lt->n_spare_graph_ws] = 0;
            if (excess) st->cu.cuMemFree_v2(excess);
        }
        for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) rt_lt_free_previous(st, lt->spare_transpose[s].scratch);
        for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
        lt->n_retired = 0;
    }
    lt->reap_pending = false;
}

/* Detach synchronized STREAM_FREE buffers before the driver can reuse the stream address. */
static void rt_cublaslt_on_stream_free(RtState *st, CUstream stream) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    rt_cublaslt_reap_retired(st);
    RtLtStreamBufs gone;
    int64_t next_n = w8a_lt_stream_buf_op(LT_IO(lt->bufs), lt->n_bufs, (int64_t)(uintptr_t)stream, 1, LT_IO(gone));
    if (next_n < 0) return;
    lt->n_bufs = (int)next_n;
    if (!rt_lt_graphs_live(st) && !st->cu.is_capturing) {
        rt_lt_free_bufs(st, &gone);
        return;
    }
    if (lt->n_retired == lt->cap_retired) {
        uint64_t gr[2] = {0, 0};
        if (w8a_lt_stream_buf_op(NULL, 0, 0, lt->cap_retired, 2, LT_IO(gr)) == 0) return;
        RtLtStreamBufs *grown = (RtLtStreamBufs *)realloc(lt->retired, (size_t)gr[1]);
        if (!grown) return; /* Leak rather than free VRAM a live graph may still use. */
        lt->retired = grown;
        lt->cap_retired = (int)gr[0];
    }
    gone.stream = NULL;
    lt->retired[lt->n_retired++] = gone;
}

/* Release a complete or partially initialized library before trying the next one. */
static void rt_lt_close_library(struct RtCublasLt *lt, bool retain) {
    if (lt->pref16) lt->pref_destroy(lt->pref16);
    if (lt->no_workspace_pref) lt->pref_destroy(lt->no_workspace_pref);
    if (lt->pref) lt->pref_destroy(lt->pref);
    if (lt->transpose) lt->transform_destroy(lt->transpose);
    if (lt->handle) {
        if (retain) (void)rt_cublas_defer_stuck_handle((void *)lt->handle);
        else if (lt->destroy) lt->destroy(lt->handle);
    }
    if (lt->lib && !retain) dlclose(lt->lib);
    lt->pref16 = lt->no_workspace_pref = lt->pref = NULL;
    lt->transpose = NULL;
    lt->handle = NULL;
    lt->lib = NULL;
    lt->algo_check = NULL;
    lt->algo_cfg_get = NULL;
    lt->algo_cfg_set = NULL;
}

/* Shared cuBLASLt MatmulDesc + MatrixLayout builder used across rt_cublaslt.h, fp8, and fp4. */
static inline cublasStatus_t rt_lt_apply_desc_plan(struct RtCublasLt *lt, cublasComputeType_t compute, RtLtOp *op,
                                                   const RtLtDescAttr *attrs, int64_t na, const RtLtDescLay *lays,
                                                   int64_t nl, RtLtLayout **lptrs, uint32_t ignore_attr) {
    cublasStatus_t s = lt->op_create(op, compute, CUDA_R_32F);
    for (int64_t i = 0; s == CUBLAS_STATUS_SUCCESS && i < na; ++i) {
        cublasStatus_t r = lt->op_set(*op, (RtLtOpAttr)attrs[i].attr, &attrs[i].val, (size_t)attrs[i].sz);
        if (r != CUBLAS_STATUS_SUCCESS && !(ignore_attr && attrs[i].attr == ignore_attr)) s = r;
    }
    for (int64_t i = 0; s == CUBLAS_STATUS_SUCCESS && i < nl; ++i) {
        if (!lptrs[i]) continue;
        s = lt->layout_create(lptrs[i], (cudaDataType_t)lays[i].cu_dt, lays[i].rows, lays[i].cols, lays[i].ld);
    }
    return s;
}

static inline void rt_lt_release_ev_or_defer(RtState *st, CUevent ev, bool cap_blocked) {
    if (!ev) return;
    if (!cap_blocked && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(ev);
    else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)ev);
}

static void rt_cublaslt_shutdown(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) rt_lt_entry_destroy(lt, &lt->entries[i]);
    for (int i = 0; i < lt->n_plain_entries; ++i) rt_lt_entry_destroy(lt, &lt->plain_entries[i]);
    rt_lt_close_library(lt, cap_blocked || st->poisoned); /* Destroy waits for queued GEMMs. */
    for (int i = 0; i < lt->n_bufs; ++i) rt_lt_free_bufs(st, &lt->bufs[i]);
    for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        for (int k = 0; k < lt->lease.n_graph_ws[i]; ++k) {
            if (!cap_blocked && lt->lease.graph_ws[i][k].ws) st->cu.cuMemFree_v2(lt->lease.graph_ws[i][k].ws);
            rt_lt_free_scratch(st, lt->lease.graph_ws[i][k].scratch);
        }
        lt->lease.n_graph_ws[i] = 0;
    }
    for (int k = 0; k < RT_LT_MAX_GRAPH_STREAMS; ++k) rt_lt_free_bufs(st, &lt->spare_transpose[k]);
    rt_lt_free_bufs(st, &lt->plan_transpose);
    for (int i = 0; i < lt->n_spare_graph_ws; ++i)
        if (!cap_blocked && lt->lease.spare_graph_ws[i]) st->cu.cuMemFree_v2(lt->lease.spare_graph_ws[i]);
    if (!cap_blocked && lt->plan_ws) st->cu.cuMemFree_v2(lt->plan_ws);
    rt_lt_release_ev_or_defer(st, lt->tune_start, cap_blocked);
    rt_lt_release_ev_or_defer(st, lt->tune_stop, cap_blocked);
    if (lt->silu_gemm_mod) {
        if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(lt->silu_gemm_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)lt->silu_gemm_mod);
    }
    rt_sym_gemm_unload(st, &lt->sym);
    free(lt->retired);
    free(lt);
    st->cublaslt = NULL;
}

/* CR11-W8: creates a cuBLASLt preference with given workspace limit and optional reduction scheme mask (0 = skip). */
static cublasStatus_t rt_lt_make_pref(struct RtCublasLt *lt, RtLtPreference *out, uint64_t ws, uint32_t red) {
    if (*out) return CUBLAS_STATUS_SUCCESS;
    cublasStatus_t s = lt->pref_create(out);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->pref_set(*out, RT_LT_PREF_MAX_WORKSPACE_BYTES, &ws, sizeof(ws));
    if (s == CUBLAS_STATUS_SUCCESS && red != 0u)
        s = lt->pref_set(*out, RT_LT_PREF_REDUCTION_SCHEME_MASK, &red, sizeof(red));
    if (s != CUBLAS_STATUS_SUCCESS && *out) {
        lt->pref_destroy(*out);
        *out = NULL;
    }
    return s;
}

/* dlopen alone cannot establish compatibility: creation and preferences may fail. */
static bool rt_lt_open_library(struct RtCublasLt *lt, const char *name, char *errbuf, size_t errsz) {
    lt->lib = dlopen(name, RTLD_NOW | RTLD_LOCAL);
    if (!lt->lib) {
        snprintf(errbuf, errsz, "could not load cuBLASLt: %s", dlerror());
        return false;
    }
    #define LT_S(f, n, o) {offsetof(struct RtCublasLt, f), "cublasLt" n, o}
    static const struct { size_t off; const char *sym; bool opt; } syms[] = {
        LT_S(create, "Create", false), LT_S(destroy, "Destroy", false),
        LT_S(op_create, "MatmulDescCreate", false), LT_S(op_destroy, "MatmulDescDestroy", false),
        LT_S(op_set, "MatmulDescSetAttribute", false), LT_S(layout_create, "MatrixLayoutCreate", false),
        LT_S(layout_destroy, "MatrixLayoutDestroy", false), LT_S(pref_create, "MatmulPreferenceCreate", false),
        LT_S(pref_destroy, "MatmulPreferenceDestroy", false), LT_S(pref_set, "MatmulPreferenceSetAttribute", false),
        LT_S(transform_create, "MatrixTransformDescCreate", false),
        LT_S(transform_destroy, "MatrixTransformDescDestroy", false),
        LT_S(transform_set, "MatrixTransformDescSetAttribute", false), LT_S(transform, "MatrixTransform", false),
        LT_S(heuristic, "MatmulAlgoGetHeuristic", false), LT_S(matmul, "Matmul", false),
        LT_S(algo_check, "MatmulAlgoCheck", true), LT_S(algo_cfg_get, "MatmulAlgoConfigGetAttribute", true),
        LT_S(algo_cfg_set, "MatmulAlgoConfigSetAttribute", true)};
    #undef LT_S
    for (size_t i = 0; i < sizeof(syms) / sizeof(syms[0]); ++i) {
        void *fn = dlsym(lt->lib, syms[i].sym);
        if (!fn && !syms[i].opt) {
            snprintf(errbuf, errsz, "missing cuBLASLt symbol %s", syms[i].sym);
            goto fail;
        }
        memcpy((uint8_t *)lt + syms[i].off, &fn, sizeof(fn));
    }
    cublasStatus_t status = lt->create(&lt->handle);
    if (status == CUBLAS_STATUS_SUCCESS && !lt->handle) {
        snprintf(errbuf, errsz, "cuBLASLt returned an empty handle");
        goto fail;
    }
    /* Keep split-K intermediates in the FP32 compute type for pref / no_workspace_pref. */
    if (status == CUBLAS_STATUS_SUCCESS)
        status = rt_lt_make_pref(lt, &lt->pref, RT_LT_WORKSPACE_BYTES, RT_LT_RED_COMPUTE_TYPE);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = rt_lt_make_pref(lt, &lt->no_workspace_pref, 0u, RT_LT_RED_COMPUTE_TYPE);
    if (status != CUBLAS_STATUS_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt initialization failed: status=%d", status);
        goto fail;
    }
    /* CR11-W8: pref16 allows every split-K reduction scheme for bf16/f16 heuristics (optional). */
    (void)rt_lt_make_pref(lt, &lt->pref16, RT_LT_WORKSPACE_BYTES, RT_LT_RED_ALL);
    return true;

fail:
    rt_lt_close_library(lt, false);
    return false;
}

/* Minimum hit count is cached per session. Empty and unset have the same default. */
static unsigned int rt_lt_tune_min_hits(RtState *st) {
    if (st && st->lt_tune_min_hits_cached != 0u) return st->lt_tune_min_hits_cached;
    const char *env = getenv("ALIEN_ML_LT_TUNE_MIN_HITS");
    unsigned int v = (unsigned int)lt_as_parse_tune_min_hits(LT_TEXT(env));
    if (st) st->lt_tune_min_hits_cached = v;
    return v;
}

static bool rt_cublaslt_init(RtState *st, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = calloc(1, sizeof(*lt));
    if (!lt) {
        snprintf(errbuf, errsz, "could not allocate cuBLASLt state");
        return false;
    }
    /* Even without Lt, classic cuBLAS can reserve isolated graph workspaces. */
    st->cublaslt = lt;
    (void)rt_lt_tune_min_hits(st);
    (void)rt_sym_gemm_no_stall_cache(st);
    /* CR11-W1: load the symbolic GEMM module at startup, so no dispatch ever loads it. */
    if (rt_sym_gemm_mode() != RT_SYM_MODE_OFF) (void)rt_sym_gemm_ensure(st, &lt->sym);
    const char *am = getenv("ALIEN_ML_ALLOW_MOCK"), *ml = getenv("ALIEN_ML_CUBLASLT_LIB");
    const char *nl = getenv("ALIEN_ML_NO_CUBLASLT_GEMM");
    int64_t pol = 0;
    for (int v13 = 0; v13 < 2; ++v13) {
        pol = w8a_lt_init_policy((const uint8_t *)(am ? am : ""), am ? (int64_t)strnlen(am, 2) : 0,
                                 (const uint8_t *)(ml ? ml : ""), ml ? (int64_t)strnlen(ml, 1) : 0,
                                 (const uint8_t *)(nl ? nl : ""), nl ? (int64_t)strnlen(nl, 2) : 0, v13);
        if ((pol & 15) == 0 || v13 || !rt_cublas_driver_supports_v13(st)) break;
    }
    int mode = (int)(pol & 15);
    static const char *const candidates[] = {"libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so"};
    bool opened = !mode && rt_lt_open_library(lt, ml, errbuf, errsz);
    for (int i = mode == 1 ? 0 : 1; mode && i < 3 && !opened; ++i)
        opened = rt_lt_open_library(lt, candidates[i], errbuf, errsz);
    if (!opened) return false;
    lt->plain_enabled = ((pol >> 4) & 1) != 0;
    if (st->cu.dl_handle) (void)rt_cublas_load_sym(st->cu.dl_handle, "cuEventQuery", &lt->event_query);
    return true;
}

/* First use allocates a private workspace, never during capture. */
static RtLtStreamBufs *rt_lt_stream_bufs(RtState *st, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (lt->n_bufs > 0 && lt->bufs[0].stream == st->cu.stream) return &lt->bufs[0];
    int64_t hit = w8a_lt_stream_buf_op(LT_IO(lt->bufs), lt->n_bufs, (int64_t)(uintptr_t)st->cu.stream, 0, NULL, 0);
    if (hit >= 0) return &lt->bufs[hit];
    CUdeviceptr workspace = 0;
    CUresult result;
    if (st->cu.is_capturing)
        snprintf(errbuf, errsz, "cuBLASLt has no workspace on this stream; prepare or run it before CUDA Graph capture");
    else if (lt->n_bufs >= RT_CUBLAS_MAX_WORKSPACES)
        snprintf(errbuf, errsz, "cuBLASLt workspace table is full (%d streams)", RT_CUBLAS_MAX_WORKSPACES);
    else if ((result = st->cu.cuMemAlloc_v2(&workspace, RT_LT_WORKSPACE_BYTES)) != CUDA_SUCCESS)
        snprintf(errbuf, errsz, "cuBLASLt workspace allocation failed: CUDA status=%d", result);
    else {
        st->cuda_allocs++;
        RtLtStreamBufs *bufs = &lt->bufs[lt->n_bufs++];
        *bufs = (RtLtStreamBufs){.stream = st->cu.stream, .workspace = workspace};
        return bufs;
    }
    return NULL;
}

typedef RtLtStreamBufs RtLtStreamWs;
static RtLtStreamWs *rt_lt_stream_ws(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    RtLtStreamBufs *bufs = rt_lt_stream_bufs(st, errbuf, errsz);
    if (!bufs && errcode) strcpy(errcode, st->cu.is_capturing ? "ERR_CAPTURE" : "ERR_CUDA");
    return bufs;
}

/* Grow geometrically. Keep older addresses while graphs can reference them. */
static bool rt_lt_prepare_transpose(RtState *st, RtLtStreamBufs *bufs, size_t needed, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (bufs->scratch && bufs->scratch->bytes >= needed) return true;
    if (st->cu.is_capturing) {
        snprintf(errbuf, errsz, "cuBLASLt transpose scratch is cold on this stream; run it before CUDA Graph capture");
        return false;
    }
    if (!lt->transpose) {
        RtLtTransform desc = NULL;
        const int32_t trans = CUBLAS_OP_T;
        cublasStatus_t status = lt->transform_create(&desc, CUDA_R_32F);
        if (status == CUBLAS_STATUS_SUCCESS)
            status = lt->transform_set(desc, RT_LT_TRANSFORM_TRANSA, &trans, sizeof(trans));
        if (status != CUBLAS_STATUS_SUCCESS) {
            if (desc) lt->transform_destroy(desc);
            snprintf(errbuf, errsz, "cuBLASLt transpose setup failed: status=%d", status);
            return false;
        }
        lt->transpose = desc;
    }
    RtLtScratch *scratch = calloc(1, sizeof(*scratch));
    if (!scratch) {
        snprintf(errbuf, errsz, "could not allocate cuBLASLt transpose state");
        return false;
    }
    size_t capacity = (size_t)lt_as_scratch_grow_cap(
        bufs->scratch ? (int64_t)bufs->scratch->bytes : 0, (int64_t)needed);
    CUresult result = st->cu.cuMemAlloc_v2(&scratch->ptr, capacity);
    if (result != CUDA_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt transpose allocation failed: CUDA status=%d", result);
        free(scratch);
        return false;
    }
    scratch->bytes = capacity;
    scratch->previous = bufs->scratch;
    bufs->scratch = scratch;
    st->cuda_allocs++;
    if (!rt_lt_graphs_live(st)) rt_lt_free_previous(st, scratch);
    return true;
}

static cublasStatus_t rt_lt_bind_aux(struct RtCublasLt *lt, RtLtOp op, RtSlot *bias, RtSlot *aux) {
    RtSlot *slots[] = {bias, aux};
    const RtLtOpAttr attrs[] = {RT_LT_DESC_BIAS_POINTER, RT_LT_DESC_AUX_POINTER};
    for (int i = 0; i < 2; ++i) if (slots[i]) {
        void *ptr = (void *)(uintptr_t)slots[i]->dev_ptr;
        cublasStatus_t s = lt->op_set(op, attrs[i], &ptr, sizeof(ptr));
        if (s != CUBLAS_STATUS_SUCCESS) return s;
    }
    return CUBLAS_STATUS_SUCCESS;
}
static cublasStatus_t rt_lt_matmul_raw_ex(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e,
                                          const void *first, const RtSlot *a, const void *c_in, void *out,
                                          float beta, const RtLtAlgo *algo, size_t workspace_size) {
    const float alpha = 1.0f;
    struct RtCublasLt *lt = st->cublaslt;
    return lt->matmul(lt->handle, e->op, &alpha, first, e->first,
                      (const void *)(uintptr_t)a->dev_ptr, e->second, &beta, c_in, e->out,
                      out, e->out, algo, (void *)(uintptr_t)bufs->workspace, workspace_size, st->cu.stream);
}

static bool rt_lt_check_algo(struct RtCublasLt *lt, const RtLtEntry *e, const RtLtAlgo *algo, size_t cap, size_t *ws) {
    RtLtHeuristic res = {0};
    cublasStatus_t status = lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, algo, &res);
    if (!c9e_lt_eligible(status, res.state, res.workspace_size, cap)) return false;
    *ws = res.workspace_size;
    return true;
}

/* Request FP32 reduction for split-K. Retry with fewer splits if partials exceed the workspace. */
static bool rt_lt_fp32_reduce(struct RtCublasLt *lt, const RtLtEntry *e, RtLtHeuristic *h) {
    uint32_t red = 0, compute = RT_LT_RED_COMPUTE_TYPE;
    int32_t splits = 1;
    size_t got = 0;
    if (!lt->algo_cfg_get || lt->algo_cfg_get(&h->algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &got) !=
            CUBLAS_STATUS_SUCCESS) return false;
    if (!(red & (RT_LT_RED_INPLACE | RT_LT_RED_OUTPUT_TYPE))) return true;
    RtLtAlgo algo = h->algo;
    if (!lt->algo_cfg_set || !lt->algo_check ||
        lt->algo_cfg_get(&algo, RT_LT_ALGO_SPLITK_NUM, &splits, sizeof(splits), &got) != CUBLAS_STATUS_SUCCESS ||
        lt->algo_cfg_set(&algo, RT_LT_ALGO_REDUCTION_SCHEME, &compute, sizeof(compute)) != CUBLAS_STATUS_SUCCESS)
        return false;
    if (!rt_lt_check_algo(lt, e, &algo, RT_LT_WORKSPACE_BYTES, &h->workspace_size)) {
        splits = (int32_t)lt_as_fp32_reduce_splits(e->key.m, e->key.n, splits);
        if (splits < 2 || lt->algo_cfg_set(&algo, RT_LT_ALGO_SPLITK_NUM, &splits, sizeof(splits)) != CUBLAS_STATUS_SUCCESS ||
            !rt_lt_check_algo(lt, e, &algo, RT_LT_WORKSPACE_BYTES, &h->workspace_size)) return false;
    }
    h->algo = algo;
    return true;
}

/* O(N) open-addressing hash deduplication of heuristic candidates via lt_as_merge_heuristics. */
static void rt_lt_merge_heuristics(RtLtHeuristic *out, int *count, int cap, const RtLtHeuristic *extra, int n) {
    if (!out || !count || !extra || n <= 0 || *count >= cap) return;
    uint8_t work[800];
    *count = (int)lt_as_append_heuristics((uint8_t *)out, (int64_t)cap * sizeof(*out), *count, cap,
                                         (const uint8_t *)extra, (int64_t)n * sizeof(*extra), n, LT_IO(work));
}

/* Clamp untrusted driver counts at the ABI boundary for both preferences. */
static cublasStatus_t rt_lt_query(struct RtCublasLt *lt, const RtLtEntry *e, RtLtPreference pref,
                                  int cap, RtLtHeuristic *dst, int *n) {
    *n = 0;
    cublasStatus_t s = lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, pref, cap, dst, n);
    *n = (int)lt_as_query_count(*n, cap);
    return s;
}

/* Prefer 16-bit kernels, then distinct compute-only algorithms, rewriting split-K when requested. */
static cublasStatus_t rt_lt_heuristics(struct RtCublasLt *lt, const RtLtEntry *e, RtLtHeuristic *out, int cap,
                                       int *count) {
    bool fp32 = rt_gemm_fp32_reduction();
    int64_t hp[4], flags = fp32 | ((lt->pref16 != NULL) << 1) | ((lt->algo_cfg_get && lt->algo_cfg_set && lt->algo_check) << 2);
    if (!w8a_lt_heur_query_plan(LT_IN(e->key), flags, cap, LT_IO(hp)))
        return rt_lt_query(lt, e, lt->pref, cap, out, count);
    RtLtHeuristic extra[RT_LT_PREPARE_CANDIDATES_16];
    cap = (int)hp[1];
    cublasStatus_t s16 = rt_lt_query(lt, e, lt->pref16, (int)hp[2], out, count), s = CUBLAS_STATUS_SUCCESS;
    if (s16 != CUBLAS_STATUS_SUCCESS) *count = 0;
    if (cap > 1 || !*count) {
        int n;
        s = rt_lt_query(lt, e, lt->pref, cap, extra, &n);
        if (s == CUBLAS_STATUS_SUCCESS) rt_lt_merge_heuristics(out, count, cap, extra, n);
    }
    if (fp32) {
        int kept = 0;
        for (int i = 0; i < *count; ++i) {
            if (out[i].state == CUBLAS_STATUS_SUCCESS && rt_lt_fp32_reduce(lt, e, &out[i])) out[kept++] = out[i];
        }
        *count = kept;
    }
    return *count ? CUBLAS_STATUS_SUCCESS : s16 != CUBLAS_STATUS_SUCCESS ? s16 : s;
}

/* Plain events may still be queued after timeout. Never reuse busy events. */
typedef enum { RT_LT_TUNE_SETTLED = 0, RT_LT_TUNE_BUSY = 1, RT_LT_TUNE_RETRY = 2 } RtLtTuneResult;

static RtLtTuneResult rt_lt_ensure_events(RtState *st, CUevent *ev0, CUevent *ev1, bool check_busy, bool *ready) {
    CudaApi *cu = &st->cu;
    struct RtCublasLt *lt = st->cublaslt;
    *ready = false;
    if (st->cu.is_capturing || !cu->has_batch_events || !cu->cuEventElapsedTime || (check_busy && !lt->event_query))
        return RT_LT_TUNE_SETTLED;
    CUevent *evs[2] = {ev0, ev1};
    for (int i = 0; i < 2; ++i) {
        if (!*evs[i]) {
            if (cu->cuEventCreate(evs[i], 0) != CUDA_SUCCESS) return RT_LT_TUNE_SETTLED;
        } else if (check_busy) {
            CUresult r = lt->event_query(*evs[i]);
            if (r == RT_LT_EVENT_NOT_READY) return RT_LT_TUNE_BUSY;
            if (r != CUDA_SUCCESS) {
                st->poisoned = true;
                return RT_LT_TUNE_SETTLED;
            }
        }
    }
    *ready = true;
    return RT_LT_TUNE_SETTLED;
}

static uint64_t rt_lt_monotonic_ns(void) {
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) return 0;
    return (uint64_t)now.tv_sec * UINT64_C(1000000000) + (uint64_t)now.tv_nsec;
}

static bool rt_lt_budget_left(uint64_t deadline) {
    uint64_t now = rt_lt_monotonic_ns();
    return now && now < deadline;
}

static size_t rt_lt_tune_scratch_cap(void) {
    const char *env = getenv("ALIEN_ML_LT_TUNE_SCRATCH_MB");
    return (size_t)lt_as_parse_scratch_cap(LT_TEXT(env));
}

/* Explicit preparation and pre-capture warmup can tune before the second hit. */
static bool rt_lt_should_tune_now(RtState *st, bool prepare) {
    return lt_as_tune_now(st->deterministic, prepare, rt_sym_gemm_no_stall_cache(st),
                          st->plan_warmup_dry, rt_lt_tune_min_hits(st)) != 0;
}

static inline uint64_t rt_lt_confirm_reserve_ns(uint64_t budget) { return lt_as_confirm_reserve_ns(budget); }

/* Check faults before expiry, and expiry before each event query. */
static int rt_lt_wait_event_ex(const CudaApi *cu, const struct RtCublasLt *lt, CUevent ev, uint64_t deadline,
                               bool sync_on_exp) {
    int spins = 0;
    int64_t q_res = -1;
    int64_t mfl = (lt->event_query ? 1 : 0) | (!sync_on_exp ? 2 : 0);
    for (;;) {
        uint64_t now = deadline ? rt_lt_monotonic_ns() : 0;
        int action = (int)w8a_lt_wait_event_step(now, deadline, mfl, q_res, spins);
        q_res = -1;
        switch (action) {
        case 0: return !sync_on_exp || cu->cuEventSynchronize(ev) == CUDA_SUCCESS ? 0 : -1;
        case 1: return 1;
        case 2: return -1;
        case 3:
            if (cu->cuEventSynchronize(ev) != CUDA_SUCCESS) return -1;
            return !deadline || rt_lt_budget_left(deadline);
        case 4: sched_yield(); ++spins; break;
        case 6: q_res = lt->event_query(ev); break;
        default: (void)nanosleep(&(struct timespec){0, action == 7 ? 20000 : 50000}, NULL);
        }
    }
}

static inline int rt_lt_wait_event_deadline(const CudaApi *cu, const struct RtCublasLt *lt, uint64_t deadline) {
    return rt_lt_wait_event_ex(cu, lt, lt->tune_stop, deadline, true);
}

/* A failed drain poisons the session: live GPU scratch must remain quarantined. */
static bool rt_lt_drain_stream_or_poison(RtState *st, bool try_event) {
    CudaApi *cu = &st->cu;
    struct RtCublasLt *lt = st->cublaslt;
    if (try_event && lt && lt->tune_stop && cu->cuEventRecord && cu->cuEventSynchronize &&
        cu->cuEventRecord(lt->tune_stop, cu->stream) == CUDA_SUCCESS &&
        cu->cuEventSynchronize(lt->tune_stop) == CUDA_SUCCESS) {
        return true;
    }
    if (rt_cuda_sync(st) == CUDA_SUCCESS) return true;
    st->poisoned = true;
    return false;
}

static inline cublasStatus_t rt_lt_run_cand(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e,
                                            const RtSlot *a, const RtSlot *b, const void *cp, const RtSlot *out_slot,
                                            float beta, const RtLtHeuristic *cand) {
    RtLtKey key = e->key;
    if (cand)
        return rt_lt_matmul_raw_ex(st, bufs, e, (const void *)(uintptr_t)b->dev_ptr, a, cp,
                                   (void *)(uintptr_t)out_slot->dev_ptr, beta, &cand->algo, cand->workspace_size);
    return rt_cublas_classic_gemm(st, a, b, out_slot, key.m, key.n, key.k, key.ta, key.tb, key.lda, key.ldb, key.ldc);
}

/* Execute the trial actions; preserve driver status 15 separately from deferred faults. */
static float rt_lt_time_cand(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                             const RtSlot *b, const void *cp, const RtSlot *out_slot, float beta,
                             const RtLtHeuristic *cand, CUevent ev_start, CUevent ev_stop, int warmups, int n_samples,
                             int reps, float prune_ms, uint64_t deadline, bool is_plain) {
    CudaApi *cu = &st->cu;
    int64_t trial[7] = {warmups, n_samples, reps, is_plain}, feedback = 0;
    float samples[RT_LT_TUNE_SAMPLES];
    for (;;) {
        int action = (int)lt_as_trial_step(LT_IO(trial), feedback);
        feedback = 0;
        switch (action) {
        case 1: case 2: case 5: feedback = deadline && !rt_lt_budget_left(deadline); break;
        case 3: feedback = rt_lt_run_cand(st, bufs, e, a, b, cp, out_slot, beta, cand); break;
        case 4: case 6: feedback = cu->cuEventRecord(action == 4 ? ev_start : ev_stop, cu->stream); break;
        case 7: feedback = 1 - rt_lt_wait_event_ex(cu, st->cublaslt, ev_stop, deadline, !is_plain); break;
        case 8: {
            float *ms = &samples[trial[5]];
            if (cu->cuEventElapsedTime(ms, ev_start, ev_stop) != CUDA_SUCCESS) feedback = -1;
            else {
                *ms /= (float)reps;
                if (!isfinite(*ms) || *ms <= 0.0f) feedback = 1;
                else if (!is_plain && !trial[5] && isfinite(prune_ms) && *ms > prune_ms) feedback = 2;
            }
            break;
        }
        case 9: {
            uint32_t bits = (uint32_t)lt_as_median_u32(LT_IO(samples), n_samples);
            float median;
            memcpy(&median, &bits, sizeof(bits));
            return median;
        }
        case -1: st->poisoned = true; return INFINITY;
        case -2: case -3: (void)rt_lt_drain_stream_or_poison(st, action == -3); return INFINITY;
        default: return INFINITY;
        }
    }
}

/* Epilogue trials use private output, two warmups and a prunable median of five. */
static float rt_lt_measure(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                           const RtSlot *b, const RtSlot *c_in, void *out, const RtLtHeuristic *candidate,
                           float prune_ms, uint64_t deadline) {
    RtLtKey key = e->key;
    if (!a || !b || a->dtype != key.dtype || b->dtype != key.dtype) return INFINITY;
    const void *cp = (key.acc && c_in) ? (const void *)(uintptr_t)c_in->dev_ptr : out;
    RtSlot out_slot = {.in_use = true, .is_cuda = true, .dtype = key.dtype, .dev_ptr = (CUdeviceptr)(uintptr_t)out,
                       .numel = (int64_t)(key.m - 1) * key.ldc + key.n};
    return rt_lt_time_cand(st, bufs, e, a, b, cp, &out_slot, key.acc ? 1.0f : 0.0f, candidate, st->cublaslt->tune_start,
                           st->cublaslt->tune_stop, RT_LT_TUNE_WARMUPS, RT_LT_TUNE_SAMPLES, 1, prune_ms, deadline,
                           false);
}

/* Re-measures base_cand and win_cand head-to-head; returns true (writing re_win to *win_ms_out) if confirmed faster. */
static bool rt_lt_confirm_win(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                              const RtSlot *b, const RtSlot *c_in, void *out, const RtLtHeuristic *base_cand,
                              const RtLtHeuristic *win_cand, float base_ms, float win_ms, float ratio,
                              uint64_t deadline, bool check_repeat_vs_win, float *win_ms_out) {
    if (st->poisoned || !isfinite(win_ms) || !isfinite(base_ms) || !(win_ms < base_ms * ratio) ||
        (deadline && !rt_lt_budget_left(deadline)))
        return false;
    float re_base = rt_lt_measure(st, bufs, e, a, b, c_in, out, base_cand, INFINITY, deadline);
    if (st->poisoned || !isfinite(re_base) || (check_repeat_vs_win && !(win_ms < re_base * ratio)) ||
        (deadline && !rt_lt_budget_left(deadline)))
        return false;
    float re_win = rt_lt_measure(st, bufs, e, a, b, c_in, out, win_cand, INFINITY, deadline);
    if (isfinite(re_win) && re_win < fminf(base_ms, re_base) * ratio) {
        if (win_ms_out) *win_ms_out = re_win;
        return true;
    }
    return false;
}

/* FP32 accumulation and opt-in BF16 sweeps reserve time for head-to-head confirmation. */
static void rt_lt_algo_sweep(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                             const RtSlot *b, const RtSlot *c_in, void *out, size_t available,
                             uint64_t explore_deadline, uint64_t confirm_deadline,
                             RtLtHeuristic *best_out, float *best_ms_io) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt->lib || !lt->algo_check || !lt->algo_cfg_set || !isfinite(*best_ms_io)) return;
    if (explore_deadline && !rt_lt_budget_left(explore_deadline)) return;
    typedef cublasStatus_t (*LtGetIdsFn)(RtLtHandle, int, int, int, int, int, int, int, int *, int *);
    typedef cublasStatus_t (*LtAlgoInitFn)(RtLtHandle, int, int, int, int, int, int, int, RtLtAlgo *);
    typedef cublasStatus_t (*LtAlgoCapFn)(const RtLtAlgo *, int, void *, size_t, size_t *);
    LtGetIdsFn get_ids = (LtGetIdsFn)dlsym(lt->lib, "cublasLtMatmulAlgoGetIds");
    LtAlgoInitFn init = (LtAlgoInitFn)dlsym(lt->lib, "cublasLtMatmulAlgoInit");
    LtAlgoCapFn cap = (LtAlgoCapFn)dlsym(lt->lib, "cublasLtMatmulAlgoCapGetAttribute");
    if (!get_ids || !init || !cap) return;
    enum { COMPUTE_32F = 68, R_32F = 0, R_16BF = 14, CAP_SPLITK = 0, CAP_RED = 1, CAP_SWZ = 2,
           CAP_TILES = 6, CAP_STAGES = 13, CFG_TILE = 1, CFG_SPLITK = 2, CFG_RED = 3, CFG_SWZ = 4, CFG_STAGES = 6 };
    const int r_dt = (e->key.dtype == DT_BF16) ? R_16BF : R_32F;
    int ids[64], nids = 0;
    if (get_ids(lt->handle, COMPUTE_32F, R_32F, r_dt, r_dt, r_dt, r_dt, 64, ids, &nids) != CUBLAS_STATUS_SUCCESS)
        return;
    nids = (int)lt_as_query_count(nids, sizeof(ids) / sizeof(*ids));
    RtLtHeuristic cand_best = *best_out;
    float best_ms = *best_ms_io;
    bool improved = false;
    for (int ii = 0; ii < nids && !st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)); ++ii) {
        RtLtAlgo base;
        if (init(lt->handle, COMPUTE_32F, R_32F, r_dt, r_dt, r_dt, r_dt, ids[ii], &base) != CUBLAS_STATUS_SUCCESS)
            continue;
        int tiles[64], stages[64];
        size_t sz = 0;
        RtLtSweepState sws = {0};
        if (cap(&base, CAP_TILES, tiles, sizeof(tiles), &sz) == CUBLAS_STATUS_SUCCESS) sws.nt = (uint32_t)(sz / sizeof(int));
        if (cap(&base, CAP_STAGES, stages, sizeof(stages), &sz) == CUBLAS_STATUS_SUCCESS) sws.ns = (uint32_t)(sz / sizeof(int));
        (void)cap(&base, CAP_SPLITK, &sws.splitk, sizeof(sws.splitk), &sz);
        (void)cap(&base, CAP_SWZ, &sws.swz, sizeof(sws.swz), &sz);
        (void)cap(&base, CAP_RED, &sws.red_mask, sizeof(sws.red_mask), &sz);
        while (!st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)) &&
               w8a_lt_sweep_init_step(LT_IN(tiles), LT_IN(stages), LT_IO(sws))) {
            const int ca[5] = {CFG_TILE, CFG_STAGES, CFG_SPLITK, CFG_SWZ, CFG_RED};
            const uint32_t cv[5] = {sws.out_tile, sws.out_stage, sws.out_sk, sws.out_sw, sws.out_r2};
            RtLtHeuristic chk = {.algo = base};
            int ci = 0;
            while (ci < 5 && lt->algo_cfg_set(&chk.algo, ca[ci], &cv[ci], sizeof(cv[ci])) == CUBLAS_STATUS_SUCCESS) ++ci;
            if (ci != 5 || !rt_lt_check_algo(lt, e, &chk.algo, available, &chk.workspace_size)) continue;
            float ms = rt_lt_measure(st, bufs, e, a, b, c_in, out, &chk, best_ms * RT_LT_SELECT_PRUNE_RATIO,
                                     explore_deadline);
            if (isfinite(ms) && ms < best_ms) {
                best_ms = ms;
                cand_best = chk;
                improved = true;
            }
        }
    }
    float re_win = 0.0f;
    if (improved &&
        rt_lt_confirm_win(st, bufs, e, a, b, c_in, out, best_out, &cand_best, *best_ms_io, best_ms,
                          RT_LT_ACC_F32_WIN_RATIO, confirm_deadline, false, &re_win)) {
        *best_out = cand_best;
        *best_ms_io = re_win;
    }
}

/* Epilogue prepares leave user slots untouched by using the tail of workspace or a capped temp scratch as D. */
static int rt_lt_select_algo(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                             const RtSlot *b, const RtSlot *c_in, const RtLtHeuristic *candidates, int first, int count,
                             bool *prefer_classic_out, RtLtHeuristic *override_out, bool *has_override_out) {
    if (prefer_classic_out) *prefer_classic_out = false;
    if (has_override_out) *has_override_out = false;
    RtLtKey key = e->key;
    if (!a || !b || a->dtype != key.dtype || b->dtype != key.dtype) return first;
    if (rt_cuda_capture_state(st) != 0) return first;
    int64_t hs[4] = {0};
    w8a_lt_heur_scan((const uint8_t *)(candidates + first), (count - first) * (int64_t)sizeof(*candidates),
                     count - first, RT_LT_WORKSPACE_BYTES, LT_IO(hs));
    const char *bf16_sw_env = getenv("ALIEN_ML_LT_BF16_SWEEP");
    const char *bud_env = getenv("ALIEN_ML_LT_TUNE_BUDGET_MS");
    RtLtSelReq sreq = {.flags = (prefer_classic_out != NULL) | (st->cublas.loaded << 1) | (st->cu.is_mock << 2) |
                                ((override_out && has_override_out) << 3) | (st->deterministic << 6),
                       .first = first, .count = count, .scratch_cap = rt_lt_tune_scratch_cap(), .key = key};
    RtLtSelPlan sp;
    bool ready;
    if (!lt_as_trial_plan(LT_IO(sreq), hs[2], LT_TEXT(bud_env), (const uint8_t *)(bf16_sw_env ? bf16_sw_env : ""),
                          bf16_sw_env ? strnlen(bf16_sw_env, 2) : 0, LT_IO(sp))) return first;
    (void)rt_lt_ensure_events(st, &st->cublaslt->tune_start, &st->cublaslt->tune_stop, false, &ready);
    if (!ready) return first;
    size_t available = sp.available;
    CUdeviceptr scratch_out = 0;
    if (!sp.use_ws_tail) {
        if (st->cu.cuMemAlloc_v2(&scratch_out, sp.out_bytes) != CUDA_SUCCESS || !scratch_out) return first;
        st->cuda_allocs++;
        st->lt_tune_scratch_allocs++;
    }
    void *out = (void *)(uintptr_t)(scratch_out ? scratch_out : bufs->workspace + available);
    int chosen = first;
    if (st->cu.aux_forked && st->cu.cuStreamSynchronize) {
        if (st->cu.aux_saved_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_saved_stream);
        if (st->cu.aux_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
    }
    uint64_t t0 = rt_lt_monotonic_ns();
    uint64_t deadline = t0 ? t0 + (uint64_t)sp.budget_ns : 0;
    uint64_t explore_deadline = deadline ? (deadline - (uint64_t)sp.confirm_ns) : 0;
    float baseline = rt_lt_measure(st, bufs, e, a, b, c_in, out, &candidates[first], INFINITY, deadline);
    float best_time = baseline;
    int best = first;
    uint8_t cidxs[RT_LT_PLAIN_CANDIDATES];
    int64_t n_c = w8a_lt_cand_filter((const uint8_t *)candidates, (int64_t)((size_t)count * sizeof(RtLtHeuristic)),
                                     count, first + 1, (int64_t)available, (const uint8_t *)"", 0, cidxs, sizeof(cidxs));
    for (int64_t ci = 0; ci < n_c && !st->poisoned; ++ci) {
        if (explore_deadline && !rt_lt_budget_left(explore_deadline)) break;
        int i = (int)cidxs[ci];
        float prune = isfinite(best_time) ? best_time * RT_LT_SELECT_PRUNE_RATIO : INFINITY;
        float ms = rt_lt_measure(st, bufs, e, a, b, c_in, out, &candidates[i], prune, explore_deadline);
        if (ms < best_time) {
            best = i;
            best_time = ms;
        }
    }
    float chosen_time = baseline;
    if (!st->poisoned && !isfinite(baseline) && isfinite(best_time)) {
        chosen = best;
        chosen_time = best_time;
    } else if (isfinite(baseline) && best != first &&
               rt_lt_confirm_win(st, bufs, e, a, b, c_in, out, &candidates[first], &candidates[best], baseline,
                                 best_time, RT_LT_SELECT_WIN_RATIO, deadline, true, &chosen_time)) {
        chosen = best;
    }
    if (!st->poisoned && sp.try_sweep && isfinite(chosen_time) &&
        (!explore_deadline || rt_lt_budget_left(explore_deadline))) {
        RtLtHeuristic ov = candidates[chosen];
        float ov_ms = chosen_time;
        rt_lt_algo_sweep(st, bufs, e, a, b, c_in, out, available, explore_deadline, deadline, &ov, &ov_ms);
        if (ov_ms < chosen_time) {
            *override_out = ov;
            *has_override_out = true;
            chosen_time = ov_ms;
        }
    }
    if (!st->poisoned && sp.try_classic && isfinite(chosen_time) && (!deadline || rt_lt_budget_left(deadline))) {
        float cl = rt_lt_measure(st, bufs, e, a, b, c_in, out, NULL, chosen_time * RT_LT_SELECT_PRUNE_RATIO, deadline);
        const RtLtHeuristic *lt_win = (has_override_out && *has_override_out) ? override_out : &candidates[chosen];
        if (isfinite(cl) && rt_lt_confirm_win(st, bufs, e, a, b, c_in, out, lt_win, NULL, chosen_time, cl,
                                              RT_LT_SELECT_WIN_RATIO, deadline, false, NULL))
            *prefer_classic_out = true;
    }
    if (scratch_out && !st->poisoned) {
        /* Quarantine scratch_out when session is poisoned (unconfirmed drain may leave GPU work live). */
        st->cu.cuMemFree_v2(scratch_out);
    }
    return chosen;
}

/* Timeout is retryable. Any deferred CUDA fault poisons the session. */
static bool rt_lt_wait_event(RtState *st, CUevent event, uint64_t deadline) {
    int r = rt_lt_wait_event_ex(&st->cu, st->cublaslt, event, deadline, false);
    if (r < 0) st->poisoned = true;
    return r > 0;
}

/* Small baseline: 3 samples (large: 1). Fast GEMMs (best < 2.0f, cost <= 30 ms) upgrade classic
 * (when run), probes, and both stage-2 A-B-B-A sides to 5; ceil(21*cost/13): 1 warmup + 5x4 vs 1 + 3x4 launches. */
static float rt_lt_measure_plain(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e,
                                 const RtSlot *a, const RtSlot *b, const RtSlot *out, const RtLtPlainCfg *cfg,
                                 const RtLtHeuristic *candidate, uint64_t deadline) {
    return rt_lt_time_cand(st, bufs, e, a, b, (const void *)(uintptr_t)out->dev_ptr, out, 0.0f, candidate,
                           bufs->plain_start, bufs->plain_stop, 1, cfg->n_samples, cfg->batch_reps, INFINITY, deadline, true);
}
/* Confirm top 2 with 4-leg A-B-B-A vs heuristic 0; reserve 4*cost_ns (cap 400 ms). */
static void rt_lt_search_plain(RtState *st, RtLtStreamBufs *bufs, RtLtEntry *e, const RtSlot *a,
                               const RtSlot *b, const RtSlot *out, const RtLtHeuristic *top,
                               const RtLtPlainCfg *cfg, float *best, uint64_t cost_ns, uint64_t dl) {
    struct RtCublasLt *lt = st->cublaslt;
    RtLtHeuristic cands[RT_LT_PLAIN_CANDIDATES];
    int count = 0;
    if (!best || !isfinite(*best) || *best <= 0.0f || !rt_lt_budget_left(dl) ||
        rt_lt_heuristics(lt, e, cands, RT_LT_PLAIN_CANDIDATES, &count) != CUBLAS_STATUS_SUCCESS) return;
    int ti[2] = {-1, -1}, win = -1;
    float tm[2] = {INFINITY, INFINITY}, wms = *best;
    double lim = *best * 1.003, ratio = 0.998;
    uint64_t bm = RT_LT_PLAIN_MAX_BUDGET_NS, res = cost_ns <= bm / 8 ? 4 * cost_ns : bm / 2;
    uint64_t s_dl = dl > res ? dl - res : 0;
    uint8_t cidxs[RT_LT_PLAIN_CANDIDATES];
    int64_t n_c = w8a_lt_cand_filter(LT_IN(cands), count, 0, RT_LT_WORKSPACE_BYTES,
                                     LT_IN(top->algo), cidxs, sizeof(cidxs));
    for (int64_t ci = 0; ci < n_c && !st->poisoned && rt_lt_budget_left(s_dl); ++ci) {
        int i = (int)cidxs[ci];
        uint64_t now = rt_lt_monotonic_ns();
        if (!now || now >= s_dl || cost_ns >= s_dl - now) break;
        float ms = rt_lt_measure_plain(st, bufs, e, a, b, out, cfg, &cands[i], s_dl);
        if (!isfinite(ms) || ms <= 0.0f || ms >= lim || ms >= tm[1]) continue;
        int p = ms < tm[0] ? 0 : 1;
        if (!p) { tm[1] = tm[0]; ti[1] = ti[0]; }
        tm[p] = ms; ti[p] = i;
    }
    for (int k = 0; k < 2 && ti[k] >= 0 && !st->poisoned && rt_lt_budget_left(dl); ++k) {
        float m[4]; int s = 0;
        for (; s < 4 && !st->poisoned && rt_lt_budget_left(dl); ++s) {
            m[s] = rt_lt_measure_plain(st, bufs, e, a, b, out, cfg, (s == 0 || s == 3) ? top : &cands[ti[k]], dl);
            if (st->poisoned || !isfinite(m[s]) || m[s] <= 0.0f || !rt_lt_budget_left(dl)) break;
        }
        if (st->poisoned) return;
        if (s < 4) continue;
        double ts = (double)m[0] + m[3], ws = (double)m[1] + m[2], r = ts > 0.0 ? ws / ts : 1.0;
        if (r < ratio) { ratio = r; win = ti[k]; wms = (float)(0.5 * ws); }
    }
    if (win < 0) return;
    *best = wms;
    e->algo = cands[win].algo;
    e->workspace_size = cands[win].workspace_size;
}

/* Drain prior eager work before charging the bounded search budget. */
static RtLtTuneResult rt_lt_tune_plain(RtState *st, RtLtStreamBufs *bufs, RtLtEntry *e,
                                       const RtSlot *a, const RtSlot *b, const RtSlot *out) {
    if (st->deterministic) return RT_LT_TUNE_SETTLED;
    struct RtCublasLt *lt = st->cublaslt;
    RtLtPlainCfg pcfg;
    if (!lt->event_query || !lt_as_plain_search(LT_IN(e->key), (const uint8_t *)st->sm_arch, strlen(st->sm_arch),
                                                !!st->cublas.cublasGemmEx, LT_IO(pcfg))) return RT_LT_TUNE_SETTLED;
    bool ready;
    RtLtTuneResult events = rt_lt_ensure_events(st, &bufs->plain_start, &bufs->plain_stop, true, &ready);
    if (!ready) return events;
    uint64_t drain = rt_lt_monotonic_ns();
    if (!drain) return RT_LT_TUNE_SETTLED;
    if (st->cu.cuEventRecord(bufs->plain_start, st->cu.stream) != CUDA_SUCCESS) {
        st->poisoned = true;
        return RT_LT_TUNE_SETTLED;
    }
    if (!rt_lt_wait_event(st, bufs->plain_start, drain + RT_LT_PLAIN_DRAIN_NS)) return RT_LT_TUNE_RETRY;
    uint64_t start = rt_lt_monotonic_ns();
    if (!start) return RT_LT_TUNE_SETTLED;
    RtLtHeuristic top = {.algo = e->algo, .workspace_size = e->workspace_size};
    float best = rt_lt_measure_plain(st, bufs, e, a, b, out, &pcfg, &top, start + RT_LT_PLAIN_MAX_BUDGET_NS);
    uint64_t now = rt_lt_monotonic_ns();
    if (st->poisoned || !isfinite(best) || now <= start) return RT_LT_TUNE_RETRY;
    uint64_t cost = now - start;
    if (pcfg.n_samples == 3 && best < 2.0f && cost <= UINT64_C(30000000)) {
        pcfg.n_samples = 5;
        cost = (cost * 21 + 12) / 13;
    }
    uint64_t deadline = start + (uint64_t)lt_as_plain_budget_ns((int64_t)cost);
    float classic = pcfg.skip_classic ? INFINITY : rt_lt_measure_plain(st, bufs, e, a, b, out, &pcfg, NULL, deadline);
    if (st->poisoned) return RT_LT_TUNE_SETTLED;
    rt_lt_search_plain(st, bufs, e, a, b, out, &top, &pcfg, &best, cost, deadline);
    if (!st->poisoned) e->prefer_classic = classic < best * 0.995f;
    return RT_LT_TUNE_SETTLED;
}

/* If all winners need split-K scratch, query again at limit zero for capture. */
static void rt_lt_cache_no_workspace(struct RtCublasLt *lt, RtLtEntry *e,
                                     const RtLtHeuristic *results, int first, int count) {
    if (lt_as_cache_fallback(LT_IO(*e), (const uint8_t *)results, (int64_t)count * sizeof(*results), first, count)) return;
    RtLtHeuristic candidate;
    int n = 0;
    if (lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out,
                      lt->no_workspace_pref, 1, &candidate, &n) == CUBLAS_STATUS_SUCCESS && n == 1)
        (void)lt_as_cache_fallback(LT_IO(*e), LT_IN(candidate), 0, 1);
}

/* Build descriptors only, without querying algorithms or launching work. */
static cublasStatus_t rt_lt_entry_descs(struct RtCublasLt *lt, RtLtEntry *fresh, RtLtKey key,
                                        RtSlot *bias, RtSlot *aux, int64_t aux_ld) {
    RtLtDescGeom g = {0};
    (void)lt_as_desc_geom(LT_IN(key), LT_IO(g));
    RtLtDescAttr attrs[6];
    RtLtDescLay lays[4];
    int64_t pk = w8a_lt_desc_attr_plan(LT_IN(g), g.transpose_first == 2 ? key.lda : key.ldb,
                                       (bias ? 1 : 0) | (aux ? 2 : 0),
                                       bias ? (int64_t)bias->dev_ptr : 0, aux ? (int64_t)aux->dev_ptr : 0, aux_ld,
                                       LT_IO(attrs), LT_IO(lays));
    RtLtLayout *lptrs[4] = {&fresh->first, &fresh->second, &fresh->out, &fresh->transpose_input};
    return rt_lt_apply_desc_plan(lt, (cublasComputeType_t)g.compute, &fresh->op, attrs, pk & 255, lays,
                                 (pk >> 8) & 255, lptrs, 0u);
}

/* Shared heuristic scan + optional empirical autotune + commit into entry e. Returns 1 ok, 0 no valid, -1 poisoned. */
static int rt_lt_select_and_commit(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *e, const RtSlot *a,
                                   const RtSlot *b, const RtSlot *c_in, const RtLtHeuristic *cands, int count,
                                   bool do_select, bool mark_done) {
    int64_t hs[4] = {0};
    int first = (int)w8a_lt_heur_scan((const uint8_t *)cands, (int64_t)((size_t)count * sizeof(RtLtHeuristic)), count,
                                     RT_LT_WORKSPACE_BYTES, LT_IO(hs));
    if (first < 0) return 0;
    bool pref_classic = false, has_ov = false;
    RtLtHeuristic ov = {0};
    int best = do_select ? rt_lt_select_algo(st, bufs, e, a, b, c_in, cands, first, count, &pref_classic, &ov, &has_ov)
                         : first;
    if (st->poisoned) return -1;
    const RtLtHeuristic *win = has_ov ? &ov : &cands[best];
    (void)w8a_lt_entry_commit_algo(LT_IO(*e), LT_IN(cands[first]), LT_IN(*win),
                                   (pref_classic ? 1 : 0) | (mark_done ? 2 : 0));
    rt_lt_cache_no_workspace(st->cublaslt, e, cands, first, count);
    return 1;
}

static bool rt_lt_entry_prepare_acc(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *e, RtLtKey key,
                                    const RtSlot *a, const RtSlot *b, const RtSlot *c_in, const RtSlot *plain_out,
                                    RtSlot *bias, RtSlot *aux, int64_t aux_ld,
                                    char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt->handle) return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt is unavailable on this driver");
    key = rt_lt_packed_defaults(key);
    RtLtEntry fresh = {.key = key};
    uint32_t epilogue = rt_lt_native_epilogue(key.ep);
    cublasStatus_t status = rt_lt_entry_descs(lt, &fresh, key, bias, aux, aux_ld);
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_lt_entry_destroy(lt, &fresh);
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuBLASLt descriptor setup failed: status=%d", status);
    }
    /* Plain GEMMs start with heuristics; epilogue and accumulation prepares may tune immediately. */
    RtLtHeuristic candidates[RT_LT_PLAIN_CANDIDATES];
    int count = 0;
    int64_t hp[4] = {0};
    (void)w8a_lt_heur_query_plan(LT_IN(key),
                                 (rt_gemm_fp32_reduction() ? 1 : 0) | (plain_out ? 8 : 0), RT_LT_PLAIN_CANDIDATES,
                                 LT_IO(hp));
    status = rt_lt_heuristics(lt, &fresh, candidates, (int)hp[3], &count);
    if (status == CUBLAS_STATUS_SUCCESS &&
        rt_lt_select_and_commit(st, bufs, &fresh, a, b, c_in, candidates, count, plain_out == NULL,
                                plain_out == NULL) > 0) {
        rt_lt_entry_destroy(lt, e);
        *e = fresh;
        return true;
    }
    rt_lt_entry_destroy(lt, &fresh);
    if (st->poisoned) return rt_op_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA synchronization failed while tuning cuBLASLt");
    return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "no cuBLASLt heuristic for %dx%dx%d, transposes %d%d, dtype %d, epilogue %u (status=%d)", key.m, key.n, key.k, key.ta, key.tb, key.dtype, epilogue, status);
}

static bool rt_lt_entry_prepare_ex(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *e, RtLtKey key,
                                   const RtSlot *a, const RtSlot *b, const RtSlot *plain_out,
                                   RtSlot *bias, RtSlot *aux, int64_t aux_ld,
                                   char *errcode, char *errbuf, size_t errsz) {
    return rt_lt_entry_prepare_acc(st, bufs, e, key, a, b, NULL, plain_out, bias, aux, aux_ld, errcode, errbuf, errsz);
}

/* Promote hot entries or force tuning on explicit prepare and pre-capture warmup. */
static bool rt_lt_maybe_tune_hot(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *hit, bool force,
                                 const RtSlot *a, const RtSlot *b, const RtSlot *c_in, RtSlot *bias, RtSlot *aux,
                                 char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!hit || hit->tune_done || !bufs || !lt || !lt->handle) return true;
    int64_t hfl = (st->cu.is_capturing ? 1 : 0) | (st->deterministic ? 2 : 0) |
                  (rt_sym_gemm_no_stall_cache(st) ? 4 : 0) | (force ? 8 : 0) | (st->plan_warmup_dry ? 16 : 0);
    if (!w8a_lt_hot_tune_step(LT_IO(*hit), (int64_t)lt->clock, (int64_t)rt_lt_tune_min_hits(st), hfl))
        return true;
    if (rt_lt_bind_aux(lt, hit->op, bias, aux) != CUBLAS_STATUS_SUCCESS) return true;
    RtLtHeuristic candidates[RT_LT_PLAIN_CANDIDATES];
    int count = 0;
    if (rt_lt_heuristics(lt, hit, candidates, RT_LT_PLAIN_CANDIDATES, &count) != CUBLAS_STATUS_SUCCESS) return true;
    if (rt_lt_select_and_commit(st, bufs, hit, a, b, c_in, candidates, count, true, true) < 0)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                          "CUDA synchronization failed while tuning cuBLASLt");
    return true;
}

/* A miss encodes the victim as ~index. A hit leaves the caller's victim pointer unchanged. */
static RtLtEntry *rt_lt_lookup(struct RtCublasLt *lt, RtLtKey key, RtLtEntry **oldest, bool plain) {
    RtLtCacheMeta meta = {.key = key};
    int64_t i = plain ? lt_as_find_entry(LT_IN(lt->plain_entries), LT_IO(lt->plain_ht), LT_IO(meta), lt->n_plain_entries)
                      : lt_as_find_entry(LT_IN(lt->entries), LT_IO(lt->entries_ht), LT_IO(meta), RT_LT_CACHE_SIZE);
    RtLtEntry *entries = plain ? lt->plain_entries : lt->entries;
    if (i >= 0) return &entries[i];
    *oldest = &entries[~i];
    return NULL;
}

static RtLtEntry *rt_lt_cache_lookup(struct RtCublasLt *lt, RtLtKey key, RtLtEntry **oldest) {
    return rt_lt_lookup(lt, key, oldest, false);
}

static RtLtEntry *rt_lt_plain_lookup(struct RtCublasLt *lt, RtLtKey key, RtLtEntry **oldest) {
    return rt_lt_lookup(lt, key, oldest, true);
}
static RtLtEpilogue rt_lt_parse_epilogue_ex(const char *name, int *tf32_out) {
    *tf32_out = 0;
    if (!name) return (RtLtEpilogue)0;
    int64_t r = lt_as_parse_epilogue((const uint8_t *)name, (int64_t)strnlen(name, 40));
    if (r == 0) return (RtLtEpilogue)0;
    *tf32_out = (int)((r >> 24) & 1);
    return (RtLtEpilogue)(r & 0xFFFFFF);
}

static bool rt_lt_slot_fits(const RtSlot *s, RtDtype dtype, int64_t elems) {
    return s && s->is_cuda && lt_as_slot_fits(s->dev_ptr, s->numel, s->dtype, dtype, elems);
}

/* Only drained graph execs enter the O(1) reclaimable stack. */
static CUdeviceptr rt_lt_recycle_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return 0;
    return (CUdeviceptr)(uint64_t)w8a_lt_recycle_ws(LT_IO(lt->lease), LT_IN(st->cgraphs), rt_lt_cg_meta());
}

static uint64_t rt_lt_graph_ws_recycled(const RtState *st) {
    return (st && st->cublaslt) ? st->cublaslt->lease.graph_ws_recycled : 0;
}

static CUdeviceptr rt_lt_alloc_workspace(RtState *st) {
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, RT_LT_WORKSPACE_BYTES) != CUDA_SUCCESS) return 0;
    st->cuda_allocs++;
    return ptr;
}

static void rt_lt_fill_spare_ws(RtState *st, int target, int max_tot) {
    struct RtCublasLt *lt = st->cublaslt;
    while (lt->n_spare_graph_ws < target) {
        CUdeviceptr ptr = rt_lt_recycle_workspace(st);
        if (!ptr && lt->n_spare_graph_ws + lt->lease.live_graph_ws_total < max_tot) ptr = rt_lt_alloc_workspace(st);
        if (!ptr || lt->n_spare_graph_ws >= max_tot) break;
        lt->lease.spare_graph_ws[lt->n_spare_graph_ws++] = ptr;
    }
}

static int rt_streams_capture_count(const RtState *st); /* rt_cuda_streams.h */
/* Select via the size bitmask: a miss never scans the dead graph pool. */
static RtLtScratch *rt_lt_pop_reclaimable_transpose(RtState *st, size_t bytes) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || lt->tbkt.tbkt_mask == 0) return NULL;
    int64_t cg_meta = rt_lt_cg_meta();
    for (;;) {
        int gid = (int)lt_as_tbkt_pick_gid(LT_IO(lt->tbkt), LT_IN(st->cgraphs), (int64_t)bytes, cg_meta);
        if (gid <= 0) return NULL;
        rt_lt_sync_gid_sc_bytes(lt, gid);
        uint64_t ex[3] = {0, 0, 0};
        (void)w8a_lt_extract_gid_sc(LT_IO(lt->lease), gid, (int64_t)bytes, LT_IO(ex));
        if (ex[2] > 0 && ex[1] > 0) rt_lt_tbkt_push(lt, gid, (size_t)ex[1], (int)ex[2]);
        if (ex[0]) return (RtLtScratch *)(uintptr_t)ex[0];
    }
}

static bool rt_lt_prepare_graph_transposes(RtState *st, size_t bytes, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || bytes == 0) return true;
    rt_lt_sync_spare_sc_bytes(lt);
    uint8_t targets[RT_LT_MAX_GRAPH_STREAMS];
    int64_t nf = w8a_lt_prepare_sc_plan(LT_IO(lt->lease), (int64_t)bytes,
                                        rt_streams_capture_count(st), targets, sizeof(targets));
    for (int64_t i = 0; i < nf; ++i) {
        int s = targets[i];
        RtLtStreamBufs *bufs = &lt->spare_transpose[s];
        RtLtScratch *sc = rt_lt_pop_reclaimable_transpose(st, bytes);
        if (sc) {
            rt_lt_free_scratch(st, bufs->scratch);
            bufs->scratch = sc;
        } else if (!rt_lt_prepare_transpose(st, bufs, bytes, errbuf, errsz)) return false;
        rt_lt_free_previous(st, bufs->scratch);
        lt->lease.spare_sc_bytes[s] = bufs->scratch ? bufs->scratch->bytes : 0;
    }
    return true;
}

/* Eager calls bank four spares; capture preparation reserves one per concurrent stream. */
static void rt_lt_provision(RtState *st, bool before_capture) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || (!before_capture && !st->plan_warmup_dry && !st->cu.is_capturing && !lt->reap_pending &&
                lt->n_spare_graph_ws >= RT_LT_GRAPH_RESERVES)) return;
    int64_t mode = before_capture ? 1 : (lt->reap_pending << 1) | (st->plan_warmup_dry << 2);
    int64_t flags = mode | (st->cu.is_capturing << 3) | ((lt->handle || st->cublas.cublasSetWorkspace_v2) << 4);
    int64_t wp = w8a_lt_warm_ws_plan(lt->n_spare_graph_ws, lt->lease.live_graph_ws_total,
                                     before_capture ? rt_streams_capture_count(st) : 0, flags);
    if (!wp) return;
    if (wp & (INT64_C(1) << 32)) {
        if (!lt->plan_ws) lt->plan_ws = rt_lt_alloc_workspace(st);
        return;
    }
    if (before_capture && lt->reap_pending) rt_cublaslt_reap_retired(st);
    rt_lt_fill_spare_ws(st, wp & 65535, (wp >> 16) & 65535);
    if (!before_capture) return;
    if (lt->n_spare_graph_ws > RT_LT_GRAPH_RESERVES) lt->reap_pending = true;
    if (lt->lease.max_transpose_bytes) {
        char eb[128] = {0};
        (void)rt_lt_prepare_graph_transposes(st, lt->lease.max_transpose_bytes, eb, sizeof(eb));
    }
}

static void rt_lt_warm_graph_workspace(RtState *st) { rt_lt_provision(st, false); }
static void rt_lt_ensure_cgraph_workspace(RtState *st) { rt_lt_provision(st, true); }
/* Pre-tune with private, zeroed A/B/bias/C scratch. Never write a user's live tensors. */
static bool rt_cublaslt_tune_pending_for_cgraph(RtState *st) {
    if (!st || !st->is_cuda || st->cu.is_mock || st->cu.is_capturing || st->poisoned)
        return !st || !st->poisoned;
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || rt_sym_gemm_no_stall_cache(st)) return true;
    uint16_t raw_pend[RT_LT_CACHE_SIZE];
    int64_t nr = w8a_lt_cgraph_collect_pending(LT_IN(lt->entries), (int64_t)lt->clock,
                                               st->deterministic ? 1 : 0, LT_IO(raw_pend));
    if (st->deterministic) {
        if (nr != 0) rt_lt_warm_graph_workspace(st);
        return true;
    }
    RtLtCgScratch work;
    size_t cap = rt_lt_tune_scratch_cap();
    uint64_t plan = lt_as_pending_layout(LT_IN(lt->entries), LT_IO(raw_pend), nr, cap, LT_IO(work));
    size_t max_scratch = plan >> 16;
    if (!max_scratch) return true;
    char eb[256] = {0};
    RtLtStreamBufs *bufs = rt_lt_stream_bufs(st, eb, sizeof(eb));
    if (!bufs) return true;
    CUdeviceptr ab_scratch = 0;
    if (st->cu.cuMemAlloc_v2(&ab_scratch, max_scratch) != CUDA_SUCCESS || !ab_scratch) return true;
    st->cuda_allocs++;
    st->lt_tune_scratch_allocs++;
    if (st->cu.cuMemsetD8Async &&
        st->cu.cuMemsetD8Async(ab_scratch, 0, max_scratch, st->cu.stream) != CUDA_SUCCESS) {
        st->cu.cuMemFree_v2(ab_scratch);
        return !st->poisoned;
    }
    for (int p = 0; p < (int)(plan & 65535) && !st->poisoned; ++p) {
        RtLtEntry *e = &lt->entries[raw_pend[p]];
        uint64_t row[4][3];
        if (!lt_as_scratch_slots(LT_IN(e->key), ab_scratch, cap, LT_IO(work), LT_IO(row))) continue;
        RtSlot s[4];
        for (int i = 0; i < 4; ++i)
            s[i] = (RtSlot){.in_use = row[i][2] != 0, .is_cuda = true, .dtype = e->key.dtype, .dev_ptr = row[i][0],
                            .numel = row[i][1], .nbytes = row[i][2], .alloc_bytes = row[i][2]};
        (void)rt_lt_maybe_tune_hot(st, bufs, e, true, s, s+1, s[3].in_use ? s+3 : NULL,
                                   s[2].in_use ? s+2 : NULL, NULL, NULL, NULL, 0);
        if (!st->poisoned && (e->workspace_size || e->prefer_classic)) rt_lt_warm_graph_workspace(st);
    }
    if (!st->poisoned) (void)rt_cuda_sync(st);
    st->cu.cuMemFree_v2(ab_scratch);
    return !st->poisoned;
}

/* Only synchronized plans can share a lease across graph IDs. */
static CUdeviceptr rt_lt_claim_graph_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (st->plan_own_capture) return lt->plan_ws;
    int64_t n_sp = lt->n_spare_graph_ws;
    CUdeviceptr ws = (CUdeviceptr)(uint64_t)w8a_lt_claim_graph_ws(LT_IO(lt->lease), LT_IN(st->cgraphs),
        st->cu.capturing_gid, (int64_t)(uintptr_t)st->cu.stream, rt_lt_cg_meta(), LT_IO(n_sp));
    lt->n_spare_graph_ws = (int)n_sp;
    return ws;
}

/* The classic fallback may share a lease with preceding Lt nodes on this graph. */
static CUdeviceptr rt_cublaslt_classic_graph_workspace(RtState *st) {
    _Static_assert(RT_LT_WORKSPACE_BYTES >= RT_CUBLAS_WORKSPACE_BYTES, "classic workspace fits Lt lease");
    if (!st->cublaslt || !st->cublas.cublasSetWorkspace_v2 ||
        !rt_cublas_stream_workspace(&st->cublas, st->cu.stream)) return 0;
    return rt_lt_claim_graph_workspace(st);
}

/* Keep older scratch generations alive when a capture stream grows its lease. */
static RtLtScratch *rt_lt_claim_graph_transpose(RtState *st, size_t bytes) {
    struct RtCublasLt *lt = st->cublaslt;
    if (st->plan_own_capture) {
        RtLtScratch *p = lt->plan_transpose.scratch;
        return (p && p->bytes >= bytes) ? p : NULL;
    }
    int gid = st->cu.capturing_gid;
    if (gid > 0 && gid < RT_MAX_CGRAPHS) rt_lt_sync_gid_sc_bytes(lt, gid);
    rt_lt_sync_spare_sc_bytes(lt);
    int64_t io[6] = {gid, (int64_t)(uintptr_t)st->cu.stream, (int64_t)bytes, 0, 0, 0};
    int64_t rc;
    for (int attempt = 0; ; ++attempt) {
        rc = w8a_lt_claim_graph_sc(LT_IO(lt->lease), LT_IN(st->cgraphs), LT_IO(lt->spare_transpose),
                                   rt_lt_cg_meta(), LT_IO(io));
        if (rc || attempt) break;
        RtLtScratch *fresh = rt_lt_pop_reclaimable_transpose(st, bytes);
        if (!fresh) return NULL;
        io[3] = (int64_t)(uintptr_t)fresh;
        io[4] = (int64_t)fresh->bytes;
    }
    if (rc == 1) return (RtLtScratch *)(uintptr_t)io[3];
    if (rc == 2) {
        RtLtScratch *fresh = (RtLtScratch *)(uintptr_t)io[3], *held = (RtLtScratch *)(uintptr_t)io[5];
        RtLtScratch *last = fresh;
        while (last->previous) last = last->previous;
        last->previous = held;
        return fresh;
    }
    if (rc == -2 && io[3]) rt_lt_free_scratch(st, (RtLtScratch *)(uintptr_t)io[3]);
    return NULL;
}

/* Captured matmuls may fall back to a workspace-free algorithm, never to eager storage. */
static cublasStatus_t rt_lt_matmul_ex(RtState *st, const RtLtStreamBufs *eager, const RtLtEntry *e,
                                      const void *first, const RtSlot *a, const void *c_in, void *out,
                                      float beta, const RtLtAlgo *algo, size_t bytes) {
    RtLtStreamBufs lease = {0};
    if (bytes && st->cu.is_capturing) {
        lease.workspace = rt_lt_claim_graph_workspace(st);
        if (!lease.workspace) {
            if (!e->has_no_workspace_algo) return (cublasStatus_t)15; /* CUBLAS_STATUS_NOT_SUPPORTED */
            algo = &e->no_workspace_algo;
            bytes = 0;
        }
    } else if (bytes) {
        if (!eager) return (cublasStatus_t)15;
        lease.workspace = eager->workspace;
        rt_lt_warm_graph_workspace(st);
    }
    return rt_lt_matmul_raw_ex(st, &lease, e, first, a, c_in, out, beta, algo, bytes);
}

static cublasStatus_t rt_lt_matmul(RtState *st, const RtLtStreamBufs *eager, const RtLtEntry *e,
                                   const void *first, const RtSlot *a, void *out,
                                   const RtLtAlgo *algo, size_t bytes) {
    return rt_lt_matmul_ex(st, eager, e, first, a, out, out, 0.0f, algo, bytes);
}

/* Try symbolic dispatch on cold shapes in auto mode. Never fall back after a launch. */
static int rt_cublaslt_gemm(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c,
                           int m, int n, int k, bool ta, bool tb, int lda, int ldb, int ldc,
                           char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || st->cu.is_mock || !a || !b || !c || !a->is_cuda || !b->is_cuda || !c->is_cuda ||
        a->dtype != b->dtype || a->dtype != c->dtype) return 0;
    RtLtKey key = {m, n, k, ta, tb, lda, ldb, ldc, a->dtype, RT_LT_NONE, st->tf32 && a->dtype == DT_F32, 0};
    RtSymMode mode = key.tf32 ? RT_SYM_MODE_OFF : rt_sym_gemm_mode();
    bool enabled = lt->handle && lt->plain_enabled;
    RtLtEntry *oldest = NULL, *hit = NULL;
    if (mode == RT_SYM_MODE_AUTO && enabled) hit = rt_lt_plain_lookup(lt, key, &oldest);
    RtSymLaunch l;
    if (mode != RT_SYM_MODE_OFF && !(hit && hit->op) && rt_sym_gemm_ensure(st, &lt->sym) &&
        rt_sym_gemm_plan(&lt->sym, a->dtype, m, n, k, ta, tb, lda, ldb, ldc, 0, &l)) {
        if (mode == RT_SYM_MODE_AUTO) lt->sym.lt_cache_misses++;
        char ec[64];
        int rc = rt_sym_gemm_launch(st, &lt->sym, &l, a->dev_ptr, b->dev_ptr, 0, c->dev_ptr, m, n, k, ec, errbuf, errsz);
        if (rc > 0) lt->sym.plain_hits++;
        if (rc) return rc;
    }
    if (!enabled || !rt_lt_slot_fits(a, a->dtype, 0) || !rt_lt_slot_fits(b, a->dtype, 0) ||
        !rt_lt_slot_fits(c, a->dtype, 0)) return 0;
    if (mode != RT_SYM_MODE_AUTO) hit = rt_lt_plain_lookup(lt, key, &oldest);
    uint64_t tick = ++lt->plain_clock;
    if (!hit) {
        if (st->cu.is_capturing) return 0;
        char ec[64], details[256];
        bool empty = !oldest->used;
        uint64_t t0 = rt_sym_now_ns();
        lt->sym.lt_cache_misses++;
        bool prepared = rt_lt_entry_prepare_ex(st, NULL, oldest, key, a, b, c, NULL, NULL, 0, ec, details, sizeof(details));
        rt_sym_gemm_note_stall(&lt->sym, t0);
        if (!prepared) {
            if (st->poisoned) {
                if (errbuf && errsz) snprintf(errbuf, errsz, "%s", details);
                return -1;
            }
            rt_lt_entry_destroy(lt, oldest);
            *oldest = (RtLtEntry){.key = key}; /* Remember the unavailable descriptor. */
        }
        if (empty) ++lt->n_plain_entries;
        hit = oldest;
    }
    bool tune = hit->op && !st->cu.is_capturing && !hit->tune_done && !st->deterministic &&
        w8a_lt_hot_tune_step(LT_IO(*hit), tick, rt_lt_tune_min_hits(st), 32 | (rt_sym_gemm_no_stall_cache(st) << 2));
    hit->used = tick;
    if (!hit->op) return 0;
    RtLtStreamBufs *bufs = NULL;
    int action = (int)lt_as_plain_action(LT_IO(*hit), st->deterministic, -1);
    if (!st->cu.is_capturing && (tune || (action & 3) == 2)) {
        char details[256];
        if (!(bufs = rt_lt_stream_bufs(st, details, sizeof(details)))) return 0;
        if (tune) {
            RtLtTuneResult r = rt_lt_tune_plain(st, bufs, hit, a, b, c);
            action = (int)lt_as_plain_action(LT_IO(*hit), st->deterministic, r);
            if (st->poisoned) {
                if (errbuf && errsz) snprintf(errbuf, errsz, "CUDA fault while timing cuBLASLt candidates");
                return -1;
            }
        }
    }
    if ((action & 1) && (!st->cu.is_capturing || rt_cublaslt_classic_graph_workspace(st))) return 0;
    cublasStatus_t status = rt_lt_matmul(st, bufs, hit, (const void *)(uintptr_t)b->dev_ptr, a,
        (void *)(uintptr_t)c->dev_ptr, (action & 4) ? &hit->det_algo : &hit->algo,
        (action & 4) ? hit->det_workspace_size : hit->workspace_size);
    if (status != CUBLAS_STATUS_SUCCESS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "cublasLtMatmul failed: status=%d", status);
        rt_cgraph_mark_failed(st);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* Pure-Alien fused GEMM+bias+SiLU kernels come from emit_cublaslt_silu.aln. */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_silu_ptx.h"
#endif

static bool rt_lt_silu_gemm_plan(RtLtKey key, RtLtSiluPlan *out) {
    const char *env = getenv("ALIEN_ML_FUSED_SILU_GEMM");
    RtLtSiluPlan scratch = {0};
    bool ok = lt_as_silu_plan(LT_IN(key), env && !strcmp(env, "2"), LT_IO(scratch));
    if (out) *out = scratch;
    return ok;
}

/* Lazy-load the fused sm_80 GEMM+bias+SiLU PTX module outside CUDA Graph capture. */
static bool rt_lt_silu_gemm_ensure(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return false;
    if (lt->silu_gemm_state != 0) return lt->silu_gemm_state == 1;
    const char *env = getenv("ALIEN_ML_FUSED_SILU_GEMM");
    if (env && strcmp(env, "0") == 0) goto disable;
    if (st->cu.is_capturing || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return false;
    if (st->cu.cuDeviceGetAttribute) {
        int major = 0;
        if (st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS && major < 8) goto disable;
    }
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_CR9_SILU_GEMM_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) goto disable;
    static const char *const k_names[12] = {
        "alien_cr9_gemm32_silu_bias_bf16_nn",  "alien_cr9_gemm32_silu_bias_bf16_nt",
        "alien_cr9_gemm32_silu_bias_f16_nn",   "alien_cr9_gemm32_silu_bias_f16_nt",
        "alien_cr9_gemm_silu_bias_bf16_nn",    "alien_cr9_gemm_silu_bias_bf16_nt",
        "alien_cr9_gemm_silu_bias_f16_nn",     "alien_cr9_gemm_silu_bias_f16_nt",
        "alien_cr9_gemm128_silu_bias_bf16_nn", "alien_cr9_gemm128_silu_bias_bf16_nt",
        "alien_cr9_gemm128_silu_bias_f16_nn",  "alien_cr9_gemm128_silu_bias_f16_nt"};
    for (int i = 0; i < 12; ++i) {
        if (st->cu.cuModuleGetFunction(&lt->fn_silu[i], mod, k_names[i]) != CUDA_SUCCESS) {
            if (st->cu.cuModuleUnload) st->cu.cuModuleUnload(mod);
            memset(lt->fn_silu, 0, sizeof(lt->fn_silu));
            goto disable;
        }
    }
    lt->silu_gemm_mod = mod;
    lt->silu_gemm_state = 1;
    return true;
#endif
disable:
    lt->silu_gemm_state = -1;
    return false;
}

static int rt_lt_silu_gemm_launch(RtState *st, RtLtKey key, const RtLtSiluPlan *sp, const RtSlot *a, const RtSlot *b,
                                  const RtSlot *bias, RtSlot *d, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    CUdeviceptr pa = a->dev_ptr, pb = b->dev_ptr, pbias = bias->dev_ptr, pd = d->dev_ptr;
    int32_t m = key.m, n = key.n, k = key.k;
    void *params[] = {&pa, &pb, &pbias, &pd, &m, &n, &k};
    CUresult r = st->cu.cuLaunchKernel(lt->fn_silu[sp->fn_idx], (unsigned)sp->gx, (unsigned)sp->gy, 1, (unsigned)sp->bx,
                                       1, 1, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "fused silu_bias mma kernel launch failed: CUDA status=%d", r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

static inline int rt_lt_m_bucket(int m) { return (int)lt_as_m_bucket(m); }
/* True when algo is valid for e's descriptors within the workspace cap; *ws receives its workspace size. */
static bool rt_lt_algo_fits(struct RtCublasLt *lt, const RtLtEntry *e, const RtLtAlgo *algo, size_t *ws) {
    return rt_lt_check_algo(lt, e, algo, RT_LT_WORKSPACE_BYTES, ws);
}

/* Reuse a sibling with a driver-validated algorithm. Protect it from eviction until installation. */
static bool rt_lt_bucket_build(RtState *st, RtLtKey key, RtSlot *bias) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || !lt->algo_check || st->cu.is_capturing || st->deterministic || !rt_lt_ep_forward(key.ep)) return false;
    key = rt_lt_packed_defaults(key);
    RtLtCacheMeta meta = {.key = key};
    int64_t idx = lt_as_touch_sibling(LT_IO(lt->entries), LT_IO(meta), lt->clock + 1);
    if (idx < 0) return false;
    ++lt->clock;
    const RtLtEntry *sib = &lt->entries[idx];
    RtLtEntry fresh = {.key = key};
    size_t ws = 0, ws0 = 1;
    if (rt_lt_entry_descs(lt, &fresh, key, bias, NULL, 0) != CUBLAS_STATUS_SUCCESS ||
        !rt_lt_algo_fits(lt, &fresh, &sib->algo, &ws)) {
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    bool nw_ok = sib->has_no_workspace_algo && rt_lt_algo_fits(lt, &fresh, &sib->no_workspace_algo, &ws0) && ws0 == 0;
    (void)w8a_lt_entry_install_checked(LT_IO(fresh), LT_IN(sib->algo),
                                       (int64_t)ws, LT_IN(sib->no_workspace_algo), (nw_ok ? 1 : 0) | 2);
    RtLtEntry *oldest = NULL;
    (void)rt_lt_cache_lookup(lt, key, &oldest);
    rt_lt_entry_destroy(lt, oldest);
    *oldest = fresh;
    oldest->used = ++lt->clock;
    return true;
}

/* Unset enables eager cold-bucket reuse. */
static bool rt_lt_cold_buckets_enabled(void) {
    const char *e = getenv("ALIEN_ML_LT_COLD_BUCKETS");
    return !(e && lt_as_cold_buckets_off((const uint8_t *)e, (int64_t)strnlen(e, 16)) != 0);
}

/* A failed descriptor or driver query consumes its bucket too, avoiding repeated cold stalls. */
static bool rt_lt_family_fill(struct RtCublasLt *lt, RtLtFamily *f, RtLtKey key, RtSlot *bias) {
    if ((f->tried & 0x1ffff) == 0x1ffff) return false;
    bool fp32 = (key.dtype == DT_BF16 || key.dtype == DT_F16) && rt_gemm_fp32_reduction();
    for (;;) {
        int plan = (int)lt_as_family_next(LT_IO(*f), LT_IO(key), fp32);
        if (plan < 0) return true;
        RtLtEntry tmp = {.key = key};
        RtLtHeuristic h[4] = {0};
        int count = 0;
        if (rt_lt_entry_descs(lt, &tmp, key, bias, NULL, 0) == CUBLAS_STATUS_SUCCESS &&
            rt_lt_heuristics(lt, &tmp, h, plan >> 8, &count) == CUBLAS_STATUS_SUCCESS)
            (void)lt_as_family_commit(LT_IO(*f), plan & 255, LT_IN(h), count);
        rt_lt_entry_destroy(lt, &tmp);
    }
}
/* Validate in nearest-bucket order, then seek a workspace-free capture fallback. */
static bool rt_lt_family_derive(struct RtCublasLt *lt, const RtLtFamily *f, RtLtEntry *e, RtLtKey key, RtSlot *bias) {
    uint8_t order[RT_LT_FAM_BUCKETS];
    int64_t n_ord = w8a_lt_fam_bucket_order((int64_t)f->have, rt_lt_m_bucket(key.m), order, sizeof(order));
    RtLtEntry fresh = {.key = key};
    int win_b = -1, nw_b = -1;
    size_t ws = 0, ws0 = 1;
    if (rt_lt_entry_descs(lt, &fresh, key, bias, NULL, 0) == CUBLAS_STATUS_SUCCESS) {
        for (int64_t oi = 0; oi < n_ord && win_b < 0; ++oi)
            if (rt_lt_algo_fits(lt, &fresh, &f->algo[order[oi]], &ws)) win_b = (int)order[oi];
        for (int b = 0; win_b >= 0 && ws && b < RT_LT_FAM_BUCKETS && nw_b < 0; ++b)
            if ((f->have & (UINT32_C(1) << b)) && rt_lt_algo_fits(lt, &fresh, &f->algo[b], &ws0) && ws0 == 0) nw_b = b;
    }
    if (win_b < 0) {
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    const RtLtAlgo *nwa = nw_b >= 0 ? &f->algo[nw_b] : &f->algo[win_b];
    (void)w8a_lt_entry_install_checked(LT_IO(fresh), (const uint8_t *)&f->algo[win_b],
                                       sizeof(RtLtAlgo), (int64_t)ws, LT_IN(*nwa), (nw_b >= 0 ? 1 : 0) | 4);
    rt_lt_entry_destroy(lt, e);
    *e = fresh;
    return true;
}

/* Warm distinct representatives on bounded rows; the real beta=0 launch overwrites D. */
static void rt_lt_family_warm(RtState *st, const RtLtStreamBufs *bufs, RtLtFamily *f, uint32_t pending,
                              const RtLtEntry *e, const RtSlot *a, const RtSlot *b, RtSlot *d, RtSlot *bias) {
    struct RtCublasLt *lt = st->cublaslt;
    int m_warm = (int)lt_as_family_warm_m(e->key.m, e->key.n, e->key.k);
    RtLtEntry tmp = {0};
    const RtLtEntry *warm_e = e;
    if (m_warm < e->key.m) {
        RtLtKey wk = e->key;
        wk.m = m_warm;
        tmp.key = wk;
        if (rt_lt_entry_descs(lt, &tmp, wk, bias, NULL, 0) != CUBLAS_STATUS_SUCCESS) {
            rt_lt_entry_destroy(lt, &tmp);
            return;
        }
        warm_e = &tmp;
    } else if (rt_lt_bind_aux(lt, e->op, bias, NULL) != CUBLAS_STATUS_SUCCESS) {
        return;
    }
    uint8_t idxs[RT_LT_FAM_BUCKETS];
    int64_t n_warm = w8a_lt_fam_warm_filter(LT_IO(*f), (int64_t)pending, LT_IN(e->algo), idxs, sizeof(idxs));
    void *out = (void *)(uintptr_t)d->dev_ptr;
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    for (int64_t wi = 0; wi < n_warm; ++wi) {
        int i = (int)idxs[wi];
        size_t ws = 0;
        if (rt_lt_algo_fits(lt, warm_e, &f->algo[i], &ws) &&
            rt_lt_matmul_ex(st, bufs, warm_e, first, a, out, out, 0.0f, &f->algo[i], ws) != CUBLAS_STATUS_SUCCESS) {
            /* Drop this bucket, but allow later unattempted buckets to retry. */
            (void)w8a_lt_fam_warm_fail(LT_IO(*f), (int64_t)pending, i);
            break;
        }
        f->warmed |= UINT32_C(1) << i;
    }
    if (warm_e == &tmp) rt_lt_entry_destroy(lt, &tmp);
}

/* Only a cold family stalls. Derived entries can still be autotuned on hot reuse. */
static RtLtEntry *rt_lt_cold_bucket_entry(RtState *st, const RtLtStreamBufs *bufs, RtLtKey key, RtSlot *a, RtSlot *b,
                                         RtSlot *d, RtSlot *bias) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || !lt->algo_check || !bufs || st->cu.is_capturing || st->deterministic || key.acc ||
        !rt_lt_ep_forward(key.ep) || rt_sym_gemm_no_stall_cache(st) || !rt_lt_cold_buckets_enabled())
        return NULL;
    uint64_t t0 = rt_sym_now_ns();
    key = rt_lt_packed_defaults(key);
    RtLtCacheMeta meta = {.key = key};
    int64_t idx = lt_as_touch_family(LT_IO(lt->fam), LT_IO(meta), ++lt->fam_clock);
    if (idx < 0) return NULL;
    RtLtFamily *f = &lt->fam[idx];
    bool filled = rt_lt_family_fill(lt, f, key, bias);
    RtLtEntry *slot = NULL;
    if (rt_lt_cache_lookup(lt, key, &slot) || !slot || !f->have || !rt_lt_family_derive(lt, f, slot, key, bias))
        return NULL;
    slot->used = ++lt->clock;
    uint32_t pending = f->have & ~f->warmed;
    if (pending) rt_lt_family_warm(st, bufs, f, pending, slot, a, b, d, bias);
    lt->sym.lt_cache_misses++;
    if (filled || pending) rt_sym_gemm_note_stall(&lt->sym, t0);
    else lt->sym.lt_bucket_hits++;
    return slot;
}

/* Zero-stall symbolic / no-stall-cache route for validated key (1=ran, -1=err, 0=cuBLASLt). */
static int rt_lt_sym_route(RtState *st, RtSymMode mode, bool no_stall, RtLtKey key, bool prepare, RtSlot *a, RtSlot *b,
                           RtSlot *d, RtSlot *bias, bool *launched, char *errcode, char *errbuf, size_t errsz) {
    if (mode == RT_SYM_MODE_OFF && !no_stall) return 0;
    if (mode != RT_SYM_MODE_ON && st->cublaslt) {
        RtLtEntry *oldest = NULL, *hit = prepare ? NULL : rt_lt_cache_lookup(st->cublaslt, key, &oldest);
        if (prepare || (hit && (!st->deterministic || hit->has_det_algo))) return 0;
    }
    uint64_t sym_meta = 0;
    int64_t base_fl = (prepare ? 1 : 0) | (no_stall ? 2 : 0) | (st->deterministic ? 4 : 0) |
                      (st->cu.is_capturing ? 64 : 0);
    int64_t act = w8a_lt_sym_route_policy(base_fl | (st->cublaslt ? 128 : 0) | 256, (int64_t)mode, 0,
                                          LT_IN(key), LT_IO(sym_meta));
    if (act == 0) return 0;
    if (!st->cublaslt) {
        char eb[256];
        (void)rt_cublaslt_init(st, eb, sizeof(eb));
        if (!st->cublaslt) return 0;
        if (mode == RT_SYM_MODE_ON && ((sym_meta >> 8) & 1)) act = 3;
        else if (prepare) return 0;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (act != 3) {
        RtLtEntry *oldest = NULL, *hit = rt_lt_cache_lookup(lt, key, &oldest);
        int64_t fl = base_fl | 128 | (hit ? 8 : 0) | ((hit && hit->has_det_algo) ? 16 : 0) |
                     (rt_lt_silu_gemm_plan(key, NULL) ? 32 : 0);
        act = w8a_lt_sym_route_policy(fl, (int64_t)mode, lt->silu_gemm_state, LT_IN(key), LT_IO(sym_meta));
        if (act == 0) return 0;
        if (act == 2) {
            if (rt_lt_bucket_build(st, key, bias)) {
                lt->sym.lt_cache_misses++;
                lt->sym.lt_bucket_hits++;
                return 0;
            }
            if (((sym_meta >> 8) & 1) == 0) return 0;
        }
    }
    RtSymLaunch l;
    if (!rt_sym_gemm_ensure(st, &lt->sym) ||
        !rt_sym_gemm_plan(&lt->sym, key.dtype, key.m, key.n, key.k, key.ta != 0, key.tb != 0, key.lda, key.ldb,
                          key.ldc, (uint32_t)(sym_meta & 255), &l))
        return 0;
    if (prepare) return 1;
    if (mode == RT_SYM_MODE_AUTO) lt->sym.lt_cache_misses++;
    if (launched) *launched = true;
    return rt_sym_gemm_launch(st, &lt->sym, &l, a->dev_ptr, b->dev_ptr, bias ? bias->dev_ptr : 0, d->dev_ptr,
                              key.m, key.n, key.k, errcode, errbuf, errsz);
}

/* Snapshot symbolic telemetry to a live i64 slot before optionally resetting it. */
static int rt_lt_sym_stats_verb(RtState *st, uint64_t h, int reset, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    RtSlot *s = rt_lookup_handle(st, h);
    int64_t v[RT_SYM_STATS_N];
    rt_sym_gemm_stats(lt ? &lt->sym : NULL, v);
    bool ok = s && s->dtype == DT_I64 && s->numel >= RT_SYM_STATS_N;
    if (ok && s->is_cuda)
        ok = !st->cu.is_capturing && st->cu.cuMemcpyHtoD_v2 && st->cu.cuMemcpyHtoD_v2(s->dev_ptr, v, sizeof(v)) == CUDA_SUCCESS;
    else if (ok)
        ok = s->host_ptr != NULL && memcpy(s->host_ptr, v, sizeof(v)) != NULL;
    if (!ok) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                   "LT_SYM_STATS needs a live i64 tensor of at least %d elements (not during capture)", RT_SYM_STATS_N);
        return -1;
    }
    if (reset && lt) rt_sym_gemm_stats_reset(&lt->sym);
    return 1;
}
static bool rt_lt_parse_handle_off(const char *tok, uint64_t *h_out, int64_t *off_out, bool *has_off_out) {
    if (!tok) return false;
    RtLtHandleOff ho;
    if (!lt_as_parse_handle_off(LT_TEXT(tok), LT_IO(ho))) return false;
    *h_out = (uint64_t)ho.handle;
    *off_out = ho.off;
    *has_off_out = ho.has_off != 0;
    return true;
}

/* Plain missing handles pass through to validation. Missing offset views are stale. */
static bool rt_lt_resolve_slot_view(RtState *st, uint64_t h, int64_t off, bool has_off, bool allow_zero,
                                    RtSlot *view_out, RtSlot **ptr_out, char *errcode, char *errbuf, size_t errsz) {
    RtSlot *s = allow_zero && !h && !has_off ? NULL : rt_lookup_handle(st, h);
    if (!s && has_off) return rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "cuBLASLt view references stale or unknown handle");
    *ptr_out = s;
    if (!s || !off) return true;
    RtLtSlotDesc sd;
    rt_lt_pack_slot(s, &sd);
    RtLtViewOut vo;
    int64_t rc = lt_as_resolve_view_off(LT_IN(sd), off, LT_IO(vo));
    if (rc != 0) {
        const char *msg = rc == -2   ? "cuBLASLt slot +off byte offset overflow"
                          : rc == -3 ? "cuBLASLt slot +off exceeds slot size or pointer range"
                                     : "cuBLASLt slot +off requires a CUDA slot with 0 <= off <= numel";
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", msg);
    }
    *view_out = *s;
    view_out->dev_ptr = (CUdeviceptr)(uint64_t)vo.dev_ptr;
    view_out->numel = vo.numel;
    view_out->nbytes = (size_t)vo.nbytes;
    *ptr_out = view_out;
    return true;
}

/* Validate operands and complete the packed key and auxiliary leading dimension. */
static bool rt_lt_exec_validate(RtState *st, RtLtKey *kp, RtSlot *a, RtSlot *b, RtSlot *c_in, RtSlot *d,
                                RtSlot *bias, RtSlot *aux, bool bias_given, bool aux_given, int64_t *aux_ld_out,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt requires a physical CUDA backend");
    RtLtExecReq req = {st->tf32, bias_given, aux_given, *kp};
    RtSlot *slots[] = {a, b, c_in, d, bias, aux};
    RtLtSlotDesc sl[6];
    for (int i = 0; i < 6; ++i) rt_lt_pack_slot(slots[i], &sl[i]);
    RtLtExecOut out = {0};
    int64_t rc = lt_as_exec_validate(LT_IN(req), LT_IN(sl), LT_IO(out));
    if (rc != 0) {
        const char *msg = rc == -1 ? "cuBLASLt requires positive dimensions, 0/1 transpose flags and f32/f16/bf16 slots"
                                   : "cuBLASLt slot dtype, size, alignment, or output alias mismatch";
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", msg);
    }
    *kp = out.key;
    *aux_ld_out = out.aux_ld;
    return true;
}

static inline int rt_lt_fail(char *ec, char *eb, size_t ez, const char *code, const char *msg) {
    (void)rt_op_errf(ec, eb, ez, code, "%s", msg);
    return -1;
}

/* Dispatches a prepared cuBLASLt entry (beta=0 when c_in == NULL, beta=1 when c_in != NULL). */
static int rt_lt_exec_launch(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *hit, RtLtKey key,
                             RtSlot *a, RtSlot *b, RtSlot *c_in, RtSlot *d, RtSlot *bias, RtSlot *aux,
                             const RtLtScratch *transpose, bool *launched,
                             char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    const RtLtAlgo *run_algo = &hit->algo;
    size_t run_ws = hit->workspace_size;
    if (__builtin_expect(st->deterministic || hit->prefer_classic || st->cu.is_capturing, 0)) {
        int64_t lp[5] = {0}, flags = (c_in != NULL) | (st->deterministic << 1) | (st->cublas.loaded << 2) |
                               (st->cu.is_mock << 3) | (st->cu.is_capturing << 4) | 32;
        w8a_lt_exec_launch_plan(LT_IN(*hit), LT_IN(key), flags, LT_IO(lp));
        if (lp[0]) run_algo = &hit->det_algo;
        run_ws = lp[1];
        if (lp[2] && (!st->cu.is_capturing || rt_cublaslt_classic_graph_workspace(st))) {
            CUdeviceptr gws = 0, orig = 0;
            if (!rt_cublas_capture_ws_begin(st, &gws, &orig, "LT_GEMM", errbuf, errsz)) {
                strcpy(errcode, "ERR_CAPTURE");
                return -1;
            }
            if (launched) *launched = true;
            cublasStatus_t cs = rt_cublas_classic_gemm(st, a, b, d, key.m, key.n, key.k,
                                                       key.ta != 0, key.tb != 0, key.lda, key.ldb, key.ldc);
            bool ws_ok = rt_cublas_capture_ws_end(st, gws, orig, "LT_GEMM", errbuf, errsz);
            if (cs != CUBLAS_STATUS_SUCCESS || !ws_ok) {
                rt_cgraph_mark_failed(st);
                strcpy(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA");
                if (cs != CUBLAS_STATUS_SUCCESS) snprintf(errbuf, errsz, "classic cuBLAS GEMM failed: status=%d", cs);
                return -1;
            }
            st->cublas_calls++;
            return 1;
        }
        if (lp[3] && !rt_lt_claim_graph_workspace(st)) {
            rt_cgraph_mark_failed(st);
            return rt_lt_fail(errcode, errbuf, errsz, "ERR_CAPTURE",
                              "cuBLASLt graph workspace is cold; prepare it before capture");
        }
    }
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    RtSlot a_tr = *a;
    const RtSlot *sec = a;
    if (launched) *launched = true;
    if (hit->transpose_input) {
        const float alpha = 1.0f, beta0 = 0.0f;
        void *transposed = (void *)(uintptr_t)transpose->ptr;
        bool tr_sec = rt_lt_ep_bias_is_m(key.ep);
        cublasStatus_t status = lt->transform(
            lt->handle, lt->transpose, &alpha, tr_sec ? (const void *)(uintptr_t)a->dev_ptr : first,
            hit->transpose_input, &beta0, NULL, NULL, transposed, tr_sec ? hit->second : hit->first, st->cu.stream);
        if (status != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cublasLtMatrixTransform failed: status=%d", status);
            return -1;
        }
        st->cuda_launches++;
        if (tr_sec) { a_tr.dev_ptr = transpose->ptr; sec = &a_tr; } else { first = transposed; }
    }
    void *out = (void *)(uintptr_t)d->dev_ptr;
    const void *cp = c_in ? (const void *)(uintptr_t)c_in->dev_ptr : out;
    float beta = c_in ? 1.0f : 0.0f;
    cublasStatus_t status = rt_lt_bind_aux(lt, hit->op, bias, aux);
    if (status == CUBLAS_STATUS_SUCCESS) {
        status = rt_lt_matmul_ex(st, bufs, hit, first, sec, cp, out, beta, run_algo, run_ws);
        if (status != CUBLAS_STATUS_SUCCESS && lt_as_matmul_retry(c_in != NULL, status, run_ws, hit->has_no_workspace_algo))
            status = rt_lt_matmul_ex(st, bufs, hit, first, sec, cp, out, beta, &hit->no_workspace_algo, 0);
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cublasLtMatmul failed: status=%d", status) ? 0 : -1;
    }
    st->cublas_calls++;
    if (rt_lt_ep_has_silu(key.ep) &&
        !rt_cr8_silu_inplace(st, d->dev_ptr, (int64_t)key.m * key.n, key.dtype, errcode, errbuf, errsz)) {
        rt_cgraph_mark_failed(st);
        return -1;
    }
    return 1;
}

/* Prepare or execute D = ep(op(A) @ op(B) + optional C_in + optional bias). */
static int rt_cublaslt_exec_ex(RtState *st, RtLtKey key, bool prepare, RtSlot *a, RtSlot *b, RtSlot *c_in,
                               RtSlot *d, RtSlot *bias, RtSlot *aux, bool bias_given, bool aux_given,
                               bool *launched, char *errcode, char *errbuf, size_t errsz) {
    if (launched) *launched = false;
    key.acc = c_in ? 1 : 0;
    int64_t aux_ld = 0;
    if (!rt_lt_exec_validate(st, &key, a, b, c_in, d, bias, aux, bias_given, aux_given, &aux_ld, errcode, errbuf, errsz))
        return -1;
    RtSymMode sym_mode = rt_sym_gemm_mode(); bool no_stall = rt_sym_gemm_no_stall_cache(st);
    if (__builtin_expect(sym_mode != RT_SYM_MODE_OFF || no_stall, 0)) {
        int sym = rt_lt_sym_route(st, sym_mode, no_stall, key, prepare, a, b, d, bias, launched, errcode, errbuf, errsz);
        if (sym != 0) return sym;
    }
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) goto cuda_error;
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && !lt->handle)
        return rt_lt_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt is unavailable on this driver");
    if (lt && lt->reap_pending) rt_cublaslt_reap_retired(st);
    RtLtSiluPlan silu_pl;
    if (!c_in && !st->deterministic && rt_lt_silu_gemm_plan(key, &silu_pl) && rt_lt_silu_gemm_ensure(st)) {
        if (prepare) return 1;
        if (launched) *launched = true;
        return rt_lt_silu_gemm_launch(st, key, &silu_pl, a, b, bias, d, errcode, errbuf, errsz);
    }
    RtLtStreamBufs *bufs = st->cu.is_capturing ? NULL : rt_lt_stream_ws(st, errcode, errbuf, errsz);
    if (!st->cu.is_capturing && !bufs) return -1;
    RtLtEntry *oldest = NULL;
    RtLtEntry *hit = lt ? rt_lt_cache_lookup(lt, key, &oldest) : NULL;
    if (hit && st->deterministic && !hit->has_det_algo) {
        oldest = hit;
        hit = NULL;
    }
    if (!hit && st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        return rt_lt_fail(errcode, errbuf, errsz, "ERR_CAPTURE",
                          "cuBLASLt shape is cold; prepare or run it before CUDA Graph capture");
    }
    RtLtScratch *transpose = NULL;
    int64_t tr_bytes = lt_as_transpose_bytes(LT_IN(key));
    if (tr_bytes < 0)
        return rt_lt_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "cuBLASLt transpose scratch size overflow");
    if (tr_bytes > 0) {
        size_t bytes = (size_t)tr_bytes;
        if (st->cu.is_capturing) {
            transpose = rt_lt_claim_graph_transpose(st, bytes);
            if (!transpose) {
                rt_cgraph_mark_failed(st);
                return rt_lt_fail(errcode, errbuf, errsz, "ERR_CAPTURE",
                                  "cuBLASLt transpose scratch is cold; prepare it before capture");
            }
        } else {
            if (!rt_lt_prepare_transpose(st, bufs, bytes, errbuf, errsz) ||
                (st->plan_warmup_dry && !rt_lt_prepare_transpose(st, &lt->plan_transpose, bytes, errbuf, errsz)))
                goto cuda_error;
            if (bytes > lt->lease.max_transpose_bytes) lt->lease.max_transpose_bytes = bytes;
            if (prepare && !rt_lt_prepare_graph_transposes(st, bytes, errbuf, errsz)) goto cuda_error;
            transpose = bufs->scratch;
        }
    }
    if (!hit) {
        uint64_t t0 = rt_sym_now_ns();
        const RtSlot *heur_only = rt_lt_should_tune_now(st, prepare) ? NULL : d;
        if (!(heur_only && !prepare && (hit = rt_lt_cold_bucket_entry(st, bufs, key, a, b, d, bias)) != NULL)) {
            if (!rt_lt_entry_prepare_acc(st, bufs, oldest, key, a, b, c_in, heur_only, bias, aux, aux_ld, errcode,
                                         errbuf, errsz))
                return -1;
            hit = oldest;
            if (!hit->tune_done) hit->hot_calls = 1;
            if (!prepare) {
                lt->sym.lt_cache_misses++;
                rt_sym_gemm_note_stall(&lt->sym, t0);
            }
        }
    } else if (!hit->tune_done &&
               !rt_lt_maybe_tune_hot(st, bufs, hit, prepare, a, b, c_in, bias, aux, errcode, errbuf, errsz)) {
        return -1;
    }
    hit->used = ++lt->clock;
    if (rt_lt_ep_has_silu(key.ep) && !st->cu.is_capturing &&
        !rt_cuda_ensure_plan_recsys_mod(st, errcode, errbuf, errsz))
        return -1;
    if (prepare) {
        size_t prep_ws = (st->deterministic && hit->has_det_algo) ? hit->det_workspace_size : hit->workspace_size;
        if (prep_ws) rt_lt_warm_graph_workspace(st);
        return 1;
    }
    return rt_lt_exec_launch(st, bufs, hit, key, a, b, c_in, d, bias, aux, transpose, launched, errcode, errbuf, errsz);
cuda_error:
    strcpy(errcode, "ERR_CUDA");
    return -1;
}

static int rt_cublaslt_exec(RtState *st, RtLtKey key, bool prepare, RtSlot *a, RtSlot *b, RtSlot *d,
                            RtSlot *bias, RtSlot *aux, bool bias_given, bool aux_given, bool *launched,
                            char *errcode, char *errbuf, size_t errsz) {
    return rt_cublaslt_exec_ex(st, key, prepare, a, b, NULL, d, bias, aux, bias_given, aux_given,
                               launched, errcode, errbuf, errsz);
}

/* CR12-W2: beta=1.0 cuBLASLt accumulation: D = ep(op(A) @ op(B) + C_in (+ bias)). */
static int rt_cublaslt_gemm_acc(RtState *st, RtLtKey key, bool prepare, RtSlot *a, RtSlot *b, RtSlot *c_in,
                                RtSlot *d, RtSlot *bias, bool bias_given, bool *launched,
                                char *errcode, char *errbuf, size_t errsz) {
    return rt_cublaslt_exec_ex(st, key, prepare, a, b, c_in, d, bias, NULL, bias_given, false,
                               launched, errcode, errbuf, errsz);
}

/* Strip only redundant leading zeroes; normalized integer tokens over 24 bytes are invalid. */
static inline uint32_t rt_lt_pack_tok_spans(char **toks, int start, int n, uint8_t *buf, size_t bsz, RtLtTokSpan *sp) {
    uint32_t pos = 0;
    for (int i = 0; i < n; ++i) {
        const char *s = toks[start + i];
        sp[i].off = pos;
        sp[i].slen = 0;
        int64_t end = lt_as_wire_token(LT_TEXT(s), buf, bsz, pos);
        if (end < 0) continue;
        sp[i].slen = (uint32_t)end - pos;
        pos = (uint32_t)end;
    }
    return pos;
}

/* Returns 1 on success, -1 for a rejected request, and 0 for another verb. */
RT_NOINLINE static int rt_cublaslt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                char *errcode, char *errbuf, size_t errsz) {
    if (!verb || verb[0] != 'L' || verb[1] != 'T' || verb[2] != '_') return 0;
    size_t vlen = strnlen(verb, 32);
    if (vlen == 32) return 0;
    uint8_t tbuf[128];
    RtLtTokSpan sp[5];
    int wire = (int)lt_as_wire_tokens((const uint8_t *)verb, vlen, ntoks);
    int nc = wire & 255;
    uint32_t tlen = rt_lt_pack_tok_spans(toks, wire >> 8, nc, tbuf, sizeof(tbuf), sp);
    RtLtVerbOut vo = {0};
    int64_t vid = w8a_lt_verb_parse((const uint8_t *)verb, vlen, ntoks, tbuf, tlen,
                                    (const uint8_t *)sp, nc * sizeof(*sp), LT_IO(vo));
    if (vo.vid == 0) return 0;
    if (vo.vid == 1) {
        if (vid < 0 || !st->is_cuda || !st->cublaslt || !rt_sym_gemm_ensure(st, &st->cublaslt->sym))
            return rt_lt_fail(errcode, errbuf, errsz, vid < 0 ? "ERR_PARSE" : "ERR_UNSUPPORTED",
                              "LT_SYM_PREPARE: symbolic GEMM kernels unavailable (needs CUDA sm_80+, outside capture)");
        return 1;
    }
    if (vo.vid == 2)
        return vid < 0 ? rt_lt_fail(errcode, errbuf, errsz, "ERR_PARSE", "LT_SYM_STATS expects <i64 handle> [0|1]")
                       : rt_lt_sym_stats_verb(st, (uint64_t)vo.v0, (int)vo.v1, errcode, errbuf, errsz);
    bool is_acc = vo.is_acc != 0, is_prep = vo.is_prep != 0;
    static const int hidx_acc[5] = {4, 5, 6, 7, 13}, hidx_std[5] = {4, 5, 6, 12, 13};
    const int *hidx = is_acc ? hidx_acc : hidx_std;
    RtLtKey key = {.m = (int)vo.v0, .n = (int)vo.v1, .k = (int)vo.v2, .ta = (int)vo.v3, .tb = (int)vo.v4};
    uint64_t hs[5] = {0};
    int64_t offs[5] = {0};
    bool hoff[5] = {false};
    bool ok = vid > 0 && (key.ep = rt_lt_parse_epilogue_ex(toks[3], &key.tf32)) != (RtLtEpilogue)0;
    for (int i = 0; ok && i < 5; ++i) ok = rt_lt_parse_handle_off(toks[hidx[i]], &hs[i], &offs[i], &hoff[i]);
    if (!ok) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE",
                   is_acc ? "%s expects ep A[+off] B[+off] C[+off] D[+off] M N K ta tb bias[+off] (256B-aligned +off)"
                          : "%s expects ep A[+off] B[+off] D[+off] M N K ta tb bias[+off] aux[+off] (256B-aligned +off)",
                   verb);
        return -1;
    }
    if (is_acc && !hoff[2] && !rt_lookup_handle(st, hs[2])) goto stale_acc;
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock)
        return rt_lt_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt requires a physical CUDA backend");
    RtSlot views[5], *ss[5] = {NULL};
    uint32_t allow_z = is_acc ? (1u << 4) : ((1u << 3) | (1u << 4));
    for (int i = 0; i < 5; ++i)
        if (!rt_lt_resolve_slot_view(st, hs[i], offs[i], hoff[i], (allow_z & (1u << i)) != 0, &views[i], &ss[i],
                                     errcode, errbuf, errsz))
            return -1;
    if (is_acc && !ss[2]) goto stale_acc;
    return rt_cublaslt_exec_ex(st, key, is_prep, ss[0], ss[1], is_acc ? ss[2] : NULL, ss[is_acc ? 3 : 2],
                               ss[is_acc ? 4 : 3], is_acc ? NULL : ss[4],
                               is_acc ? (hs[4] != 0 || hoff[4]) : (hs[3] != 0 || hoff[3]),
                               !is_acc && (hs[4] != 0 || hoff[4]), NULL, errcode, errbuf, errsz);
stale_acc:
    rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "%s: unknown accumulator C handle", verb);
    return -1;
}

#undef LT_IN
#undef LT_IO
#undef LT_TEXT
#endif /* ALIEN_ML_RT_CUBLASLT_H */
