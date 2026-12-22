#ifndef ALIEN_ML_RT_CUBLASLT_H
#define ALIEN_ML_RT_CUBLASLT_H

/* NVIDIA cuBLASLt 12/13 C ABI thin C11 shell.
 * Pure-CPU epilogue tables/parsing, strict env/handle+offset/view parsing, full exec validation
 * & byte-range aliasing guards, descriptor geometry, CGRAPH scratch layout, fused SiLU planning,
 * autotune eligibility/budget/median math, O(1) clz M-bucketing, O(1) hash+LRU cache lookup,
 * O(N) open-addressing heuristic dedup, sibling/family selection, and O(1) size-bucketed dead-graph
 * transpose-scratch leases live in freestanding Typed Alien-S (ext/ml/kernels/rt_cublaslt_leaves.aln). */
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
    /* This is Lt BGRADA. The row-major B is passed as Lt's first operand. */
    RT_LT_BGRADB = 256,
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
typedef struct {
    int64_t dev_ptr, numel, nbytes, dtype, flags, slot_id;
} RtLtSlotDesc;
typedef struct {
    int64_t handle, off, has_off;
} RtLtHandleOff;
typedef struct {
    int64_t err_code, dev_ptr, numel, nbytes;
} RtLtViewOut;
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
typedef struct {
    int64_t a_bytes, b_bytes, bias_bytes, c_bytes, total, a_elems, b_elems, c_elems;
} RtLtCgScratch;
typedef struct {
    int64_t eligible, tile, gx, gy, bx, fn_idx;
} RtLtSiluPlan;
typedef struct {
    int64_t flags, first, count, scratch_cap, env_budget_ns, rsv;
    RtLtKey key;
} RtLtSelReq;
typedef struct {
    int64_t eligible, use_ws_tail, out_bytes, available, try_classic, try_sweep, budget_ns, confirm_ns;
} RtLtSelPlan;
typedef struct {
    int64_t eligible, batch_reps, n_samples, skip_classic;
} RtLtPlainCfg;
typedef struct {
    int64_t stride, used_off, key_off, count, cap, ht_mask, slot_idx, is_hit;
    RtLtKey key;
} RtLtCacheMeta;
typedef struct {
    int64_t stride, used_off, key_off, op_off, tr_off, cap, best_idx, rsv;
    RtLtKey key;
} RtLtSibMeta;
typedef struct {
    uint64_t meta[4];
    uint16_t ht[256];
    uint32_t keep[64];
} RtLtMergeWork;

_Static_assert(sizeof(RtLtKey) == 48 && offsetof(RtLtKey, acc) == 44, "RtLtKey must match LtKey");
_Static_assert(sizeof(RtLtAlgo) == 64 && offsetof(RtLtHeuristic, algo) == 0, "RtLtHeuristic.algo layout");
_Static_assert(sizeof(RtLtSlotDesc) == 48 && offsetof(RtLtSlotDesc, slot_id) == 40, "RtLtSlotDesc layout");
_Static_assert(sizeof(RtLtHandleOff) == 24 && sizeof(RtLtViewOut) == 32, "RtLtHandleOff/ViewOut layout");
_Static_assert(sizeof(RtLtExecReq) == 72 && offsetof(RtLtExecReq, key) == 24, "RtLtExecReq layout");
_Static_assert(sizeof(RtLtExecOut) == 64 && offsetof(RtLtExecOut, key) == 16, "RtLtExecOut layout");
_Static_assert(sizeof(RtLtDescGeom) == 128 && sizeof(RtLtCgScratch) == 64 && sizeof(RtLtSiluPlan) == 48,
               "RtLtGeom/Cg/Silu layout");
_Static_assert(sizeof(RtLtSelReq) == 96 && offsetof(RtLtSelReq, key) == 48 && sizeof(RtLtSelPlan) == 64,
               "RtLtSelReq/Plan layout");
_Static_assert(sizeof(RtLtPlainCfg) == 32 && sizeof(RtLtCacheMeta) == 112 && offsetof(RtLtCacheMeta, key) == 64,
               "RtLtPlain/CacheMeta layout");
_Static_assert(sizeof(RtLtSibMeta) == 112 && offsetof(RtLtSibMeta, key) == 64 && sizeof(RtLtMergeWork) == 800,
               "RtLtSibMeta/MergeWork layout");
_Static_assert(sizeof(RtLtTbktState) == 4272 && offsetof(RtLtTbktState, tbkt_gid_max) == 16 &&
                   offsetof(RtLtTbktState, tbkt_head) == 2080 && offsetof(RtLtTbktState, tbkt_next) == 2208 &&
                   offsetof(RtLtTbktState, tbkt_prev) == 2724 && offsetof(RtLtTbktState, reclaimable_sc_cnt) == 3240 &&
                   offsetof(RtLtTbktState, tbkt_of_gid) == 3756 && offsetof(RtLtTbktState, tbkt_queued) == 4014,
               "RtLtTbktState layout must match rt_cublaslt_leaves.aln");
_Static_assert(sizeof(((RtCudaGraph *)0)->in_use) == 1, "RtCudaGraph.in_use must be 1 byte");

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W3B_LEAVES)
#error "rt_cublaslt.h requires -DALIEN_ML_HAVE_W3B_LEAVES and ext/ml/kernels/rt_cublaslt_leaves.o"
#endif

#define RT_LT_CACHE_SIZE 256
#define RT_LT_PLAIN_CACHE_SIZE 512
#define RT_LT_GRAPH_RESERVES 4
#define RT_LT_WORKSPACE_BYTES (32 * 1024 * 1024)
#define RT_LT_TUNE_MIN_FMA (UINT64_C(128) * 1024 * 1024)
/* Raise tuning ceilings to 4T FMA so Blackwell-scale GEMMs like [8192,28672,8192] (1.92T) are tuned. */
#define RT_LT_TUNE_MAX_FMA (UINT64_C(4096) * 1024 * 1024 * 1024)
#define RT_LT_PLAIN_TUNE_MAX_FMA (UINT64_C(4096) * 1024 * 1024 * 1024)
#define RT_LT_PREPARE_CANDIDATES 32
#define RT_LT_PLAIN_CANDIDATES 64
#define RT_LT_PREPARE_CANDIDATES_16 RT_LT_PLAIN_CANDIDATES
#define RT_LT_PLAIN_HOT_WINDOW 32
#define RT_LT_HOT_WINDOW RT_LT_PLAIN_HOT_WINDOW
#define RT_LT_TUNE_WARMUPS 2
#define RT_LT_TUNE_SAMPLES 5
/* M3 / L4 / L5: wall-clock tuning deadline, early candidate prune ratio, win margin, and scratch cap. */
#define RT_LT_SELECT_BUDGET_NS UINT64_C(200000000)
#define RT_LT_SELECT_PRUNE_RATIO 1.20f
#define RT_LT_SELECT_WIN_RATIO 0.97f
/* Scoped deeper budget and tighter win margin strictly for LT_GEMM_ACC strict-IEEE FP32 algo-ID sweep. */
#define RT_LT_ACC_F32_SWEEP_BUDGET_NS UINT64_C(1200000000)
#define RT_LT_ACC_F32_WIN_RATIO 0.995f
#define RT_LT_TUNE_SCRATCH_MAX_BYTES (128u * 1024u * 1024u)
#define RT_LT_TUNE_MIN_HITS_DEFAULT 2u
/* A plain search gets RT_LT_PLAIN_BUDGET_SCALE times the cost of timing heuristic #0, clamped
 * to [BUDGET, MAX_BUDGET], for empirical timing-based selection across up to 64 candidates and classic cuBLAS. */
#define RT_LT_PLAIN_BUDGET_NS UINT64_C(80000000)
#define RT_LT_PLAIN_MAX_BUDGET_NS UINT64_C(800000000)
#define RT_LT_PLAIN_BUDGET_SCALE 32
/* Earlier eager work may still be queued; wait this long for it before timing anything. */
#define RT_LT_PLAIN_DRAIN_NS UINT64_C(200000000)
#define RT_LT_PLAIN_TUNE_TRIES 3
enum { RT_LT_EVENT_NOT_READY = 600 };
/* CR11-W8: cublasLtReductionScheme_t bits, cublasLtMatmulAlgoConfigAttributes_t ids. */
enum { RT_LT_RED_INPLACE = 1, RT_LT_RED_COMPUTE_TYPE = 2, RT_LT_RED_OUTPUT_TYPE = 4, RT_LT_RED_ALL = 7 };
enum { RT_LT_ALGO_SPLITK_NUM = 2, RT_LT_ALGO_REDUCTION_SCHEME = 3 };

typedef struct RtLtScratch {
    CUdeviceptr ptr;
    size_t bytes;
    struct RtLtScratch *previous;
} RtLtScratch;

/* cuBLASLt must not share one workspace (nor the BGRADB transpose scratch) between streams that
 * can run concurrently: after STREAM_SET two streams' split-K partials would race. Each stream the
 * dispatcher runs on owns its buffers, allocated outside capture and kept until shutdown. */
typedef struct {
    CUstream stream;
    CUdeviceptr workspace;
    RtLtScratch *scratch;
    CUevent plain_start, plain_stop;
} RtLtStreamBufs;

/* CR15-W3: per-family cold dynamic-M representatives. A family is every RtLtKey field except m and lda; bucket b
 * holds heuristic #0 of M = 2^b (M = 1 .. 65536), so an unseen eager M reuses a resident, already launched
 * algorithm instead of a synchronous cuBLASLt heuristic query (and its lazy kernel load) on the dispatch path. */
#define RT_LT_FAM_BUCKETS 17
#define RT_LT_FAM_CACHE 32
/* Representative kernels are first-launched on the current operands only up to this many FMAs. */
#define RT_LT_FAM_WARM_MAX_FMA (UINT64_C(8) * 1024 * 1024 * 1024)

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
} RtLtGraphWsSlot;

struct RtCublasLt {
    void *lib;
    RtLtHandle handle;
    /* pref (and no_workspace_pref) allow only COMPUTE_TYPE split-K; CR11-W8 pref16 allows every reduction
     * scheme for bf16 / f16 heuristics (NULL when the library refuses it). */
    RtLtPreference pref, no_workspace_pref, pref16;
    RtLtTransform transpose;
    RtLtStreamBufs bufs[RT_CUBLAS_MAX_WORKSPACES];
    int n_bufs;
    /* Buffers of freed streams that a live CUDA Graph may still replay against: detached from
     * bufs (so a recycled CUstream address gets fresh buffers) and freed once no graph is live. */
    RtLtStreamBufs *retired;
    int n_retired, cap_retired;
    /* Public graph replay may select any stream and run asynchronously, and a single
     * graph may capture concurrent branches on distinct streams. Keying private
     * workspace and transpose-scratch leases by (graph_id, capture_stream) keeps every
     * graph and every concurrent branch stream disjoint from other graphs, sibling
     * branches, and eager GEMMs. PLAN_RUN replays are synchronous and share one workspace. */
    RtLtGraphWsSlot graph_ws[RT_MAX_CGRAPHS][RT_LT_MAX_GRAPH_STREAMS];
    int n_graph_ws[RT_MAX_CGRAPHS];
    int total_graph_slots;
    int live_graph_ws_total;
    int reclaimable_graph_ws;
    int reclaimable_gids[RT_MAX_CGRAPHS];
    uint8_t reclaimable_queued[RT_MAX_CGRAPHS];
    int16_t reclaimable_ws_cnt[RT_MAX_CGRAPHS];
    int n_reclaimable_gids;
    /* O(1) size-bucketed dead-graph transpose-scratch index (bucket b = floor(log2(max_sc))). */
    RtLtTbktState tbkt;
    CUdeviceptr spare_graph_ws[RT_MAX_CGRAPHS * RT_LT_MAX_GRAPH_STREAMS], plan_ws;
    int n_spare_graph_ws;
    uint64_t graph_ws_recycled;
    bool reap_pending;
    RtLtStreamBufs spare_transpose[RT_LT_MAX_GRAPH_STREAMS], plan_transpose;
    size_t max_transpose_bytes;
    CUevent tune_start, tune_stop;
    CUresult (*event_query)(CUevent);
    CUmodule silu_gemm_mod;
    CUfunction fn_silu[12];
    int silu_gemm_state; /* 0 = untested, 1 = loaded, -1 = unavailable/disabled */
    bool plain_enabled;
    uint64_t clock, plain_clock;
    uint16_t entries_ht[512], plain_ht[1024];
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
    /* CR11-W1: optional cublasLtMatmulAlgoCheck (ALIEN_ML_LT_NO_STALL_CACHE bucket reuse) and the
     * symbolic GEMM module with the zero-stall telemetry. */
    cublasStatus_t (*algo_check)(RtLtHandle, RtLtOp, RtLtLayout, RtLtLayout, RtLtLayout, RtLtLayout,
                                 const RtLtAlgo *, RtLtHeuristic *);
    /* CR11-W8: optional algorithm config accessors (ALIEN_ML_GEMM_FP32_REDUCTION rewrites split-K schemes). */
    cublasStatus_t (*algo_cfg_get)(const RtLtAlgo *, int, void *, size_t, size_t *);
    cublasStatus_t (*algo_cfg_set)(RtLtAlgo *, int, const void *, size_t);
    RtSymGemm sym;
};

#ifdef ALIEN_ML_HAVE_W3B_LEAVES
extern int64_t lt_as_ep_info(int64_t ep);
extern int64_t lt_as_parse_epilogue(const uint8_t *s, int64_t s_len);
extern int64_t lt_as_parse_tune_min_hits(const uint8_t *s, int64_t s_len);
extern int64_t lt_as_parse_budget_ns(const uint8_t *s, int64_t s_len);
extern int64_t lt_as_parse_scratch_cap(const uint8_t *s, int64_t s_len);
extern int64_t lt_as_cold_buckets_off(const uint8_t *s, int64_t s_len);
extern int64_t lt_as_sm_ge_100(const uint8_t *s, int64_t s_len);
extern int64_t lt_as_confirm_reserve_ns(int64_t budget_ns);
extern int64_t lt_as_parse_handle_off(const uint8_t *tok, int64_t tok_len, uint8_t *out, int64_t out_len);
extern int64_t lt_as_resolve_view_off(const uint8_t *slot, int64_t slot_len, int64_t off, uint8_t *out,
                                      int64_t out_len);
extern int64_t lt_as_dev_overlap(int64_t p0, int64_t n0, int64_t p1, int64_t n1);
extern int64_t lt_as_exec_validate(const uint8_t *req, int64_t req_len, const uint8_t *slots, int64_t slots_len,
                                   uint8_t *out, int64_t out_len);
extern int64_t lt_as_desc_geom(const uint8_t *key, int64_t key_len, uint8_t *out, int64_t out_len);
extern int64_t lt_as_cgraph_scratch_layout(const uint8_t *key, int64_t key_len, int64_t scratch_cap, uint8_t *out,
                                           int64_t out_len);
extern int64_t lt_as_silu_plan(const uint8_t *key, int64_t key_len, int64_t env_force2, uint8_t *out, int64_t out_len);
extern int64_t lt_as_select_plan(const uint8_t *req, int64_t req_len, int64_t max_ws, uint8_t *out, int64_t out_len);
extern int64_t lt_as_plain_tune_cfg(int64_t m, int64_t n, int64_t k, int64_t flags, uint8_t *out, int64_t out_len);
extern int64_t lt_as_plain_budget_ns(int64_t cost_ns);
extern int64_t lt_as_fp32_reduce_splits(int64_t m, int64_t n, int64_t splits);
extern int64_t lt_as_median_u32(uint8_t *buf, int64_t buf_len, int64_t n);
extern int64_t lt_as_m_bucket(int64_t m);
extern int64_t lt_as_key_eq(const uint8_t *ka, int64_t ka_len, const uint8_t *kb, int64_t kb_len);
extern int64_t lt_as_cache_lookup(const uint8_t *entries, int64_t entries_len, uint8_t *ht, int64_t ht_len,
                                  uint8_t *meta, int64_t meta_len);
extern int64_t lt_as_merge_heuristics(const uint8_t *out_buf, int64_t out_len, const uint8_t *extra_buf,
                                      int64_t extra_len, uint8_t *work, int64_t work_len);
extern int64_t lt_as_bucket_sibling(const uint8_t *entries, int64_t entries_len, uint8_t *meta, int64_t meta_len);
extern int64_t lt_as_family_find(const uint8_t *fams, int64_t fams_len, uint8_t *meta, int64_t meta_len);
extern int64_t lt_as_family_warm_m(int64_t m, int64_t n, int64_t k);
extern int64_t lt_as_tbkt_of(int64_t bytes);
extern int64_t lt_as_tbkt_remove(uint8_t *tbkt, int64_t tbkt_len, int64_t gid);
extern int64_t lt_as_tbkt_push(uint8_t *tbkt, int64_t tbkt_len, int64_t gid, int64_t max_bytes, int64_t sc_cnt);
extern int64_t lt_as_tbkt_pick_gid(uint8_t *tbkt, int64_t tbkt_len, const uint8_t *cgraphs, int64_t cgraphs_len,
                                   int64_t bytes, int64_t cg_meta);
extern int64_t lt_as_scratch_grow_cap(int64_t cur, int64_t needed);
extern int64_t lt_as_spare_target(const uint8_t *sizes, int64_t sizes_len, int64_t n, int64_t sc_bytes);

/* The cuBLASLt epilogue that realizes ep (pseudo-epilogues map to the Lt part they run). */
static inline uint32_t rt_lt_native_epilogue(RtLtEpilogue ep) {
    return (uint32_t)(lt_as_ep_info((int64_t)ep) & 65535);
}
/* CR10-W1: true when ep reads (or, for the bgrad epilogues, writes) a length-N bias operand. */
static inline bool rt_lt_ep_takes_bias(RtLtEpilogue ep) {
    return ((lt_as_ep_info((int64_t)ep) >> 16) & 1) != 0;
}
/* CR10-W1: true when ep finishes with the in-place SiLU kernel (or the fused SiLU mma kernels). */
static inline bool rt_lt_ep_has_silu(RtLtEpilogue ep) {
    return ((lt_as_ep_info((int64_t)ep) >> 17) & 1) != 0;
}
/* True for the forward epilogues (no aux output, no bias gradient). */
static inline bool rt_lt_ep_forward(RtLtEpilogue ep) {
    return ((lt_as_ep_info((int64_t)ep) >> 18) & 1) != 0;
}
/* True for forward epilogues that read a bias vector. */
static inline bool rt_lt_ep_has_bias(RtLtEpilogue ep) {
    return ((lt_as_ep_info((int64_t)ep) >> 19) & 1) != 0;
}

/* Plan epilogue callers predate explicit leading dimensions and use packed rows. */
static inline RtLtKey rt_lt_packed_defaults(RtLtKey key) {
    if (!key.lda) key.lda = key.ta ? key.m : key.k;
    if (!key.ldb) key.ldb = key.tb ? key.k : key.n;
    if (!key.ldc) key.ldc = key.n;
    return key;
}

static inline void rt_lt_pack_slot(const RtSlot *s, RtLtSlotDesc *d) {
    if (!s) {
        memset(d, 0, sizeof(*d));
        return;
    }
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->dtype = (int64_t)s->dtype;
    d->flags = 1 | (s->is_cuda ? 2 : 0) | (s->is_kv_pool ? 4 : 0) | (rt_slot_is_readonly(s) ? 8 : 0);
    d->slot_id = (int64_t)(uintptr_t)s;
}

static inline float rt_lt_median_f32(const float *vals, int n) {
    uint32_t bits[RT_LT_TUNE_SAMPLES];
    memcpy(bits, vals, (size_t)n * sizeof(uint32_t));
    uint32_t med = (uint32_t)lt_as_median_u32((uint8_t *)bits, (int64_t)((size_t)n * sizeof(uint32_t)), (int64_t)n);
    float out = 0.0f;
    memcpy(&out, &med, sizeof(out));
    return out;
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

/* O(1) live-graph check via maintained live_cgraph_count and live_plan_cgraph_count
 * (zero scans over RT_MAX_CGRAPHS or RT_MAX_PLANS). */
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

static inline int rt_lt_tbkt_of(size_t bytes) {
    return (int)lt_as_tbkt_of((int64_t)(uint64_t)bytes);
}

static void rt_lt_tbkt_remove(struct RtCublasLt *lt, int gid) {
    if (!lt) return;
    (void)lt_as_tbkt_remove((uint8_t *)&lt->tbkt, (int64_t)sizeof(lt->tbkt), (int64_t)gid);
}

static void rt_lt_tbkt_push(struct RtCublasLt *lt, int gid, size_t max_bytes, int sc_cnt) {
    if (!lt) return;
    (void)lt_as_tbkt_push((uint8_t *)&lt->tbkt, (int64_t)sizeof(lt->tbkt), (int64_t)gid, (int64_t)(uint64_t)max_bytes,
                          (int64_t)sc_cnt);
}

/* Drains dead graph gid's leased workspaces and transpose scratch slots in strict O(1)
 * (bounded by RT_LT_MAX_GRAPH_STREAMS == 18) with zero scan over the graph table.
 * Refuses to reap a live graph slot (in_use == true) if gid was reused while queued. */
static void rt_cublaslt_reap_one_gid(RtState *st, int i) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || i <= 0 || i >= RT_MAX_CGRAPHS) return;
    if (st->cgraphs[i].in_use) {
        if (lt->reclaimable_ws_cnt[i] > 0) {
            lt->reclaimable_graph_ws -= lt->reclaimable_ws_cnt[i];
            if (lt->reclaimable_graph_ws < 0) lt->reclaimable_graph_ws = 0;
            lt->reclaimable_ws_cnt[i] = 0;
        }
        lt->reclaimable_queued[i] = 0;
        rt_lt_tbkt_remove(lt, i);
        return;
    }
    int cnt = lt->n_graph_ws[i];
    rt_lt_tbkt_remove(lt, i);
    if (lt->reclaimable_ws_cnt[i] > 0) {
        lt->reclaimable_graph_ws -= lt->reclaimable_ws_cnt[i];
        if (lt->reclaimable_graph_ws < 0) lt->reclaimable_graph_ws = 0;
        lt->reclaimable_ws_cnt[i] = 0;
    }
    lt->reclaimable_queued[i] = 0;
    if (cnt == 0) return;
    for (int k = 0; k < cnt; ++k) {
        CUdeviceptr ws = lt->graph_ws[i][k].ws;
        if (ws) {
            lt->graph_ws[i][k].ws = 0;
            lt->live_graph_ws_total--;
            if (lt->n_spare_graph_ws < RT_LT_GRAPH_RESERVES) {
                lt->spare_graph_ws[lt->n_spare_graph_ws++] = ws;
                lt->graph_ws_recycled++;
            } else {
                st->cu.cuMemFree_v2(ws);
            }
        }
        RtLtScratch *sc = lt->graph_ws[i][k].scratch;
        lt->graph_ws[i][k].scratch = NULL;
        if (!sc) continue;
        /* Dead graph i's private scratch generations are unreferenced by any other graph. */
        if (sc->previous) {
            rt_lt_free_scratch(st, sc->previous);
            sc->previous = NULL;
        }
        uint64_t sp_sz[RT_LT_MAX_GRAPH_STREAMS];
        for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s)
            sp_sz[s] = lt->spare_transpose[s].scratch ? (uint64_t)lt->spare_transpose[s].scratch->bytes : 0u;
        int target = (int)lt_as_spare_target((const uint8_t *)sp_sz, (int64_t)sizeof(sp_sz), RT_LT_MAX_GRAPH_STREAMS,
                                             (int64_t)(uint64_t)sc->bytes);
        if (target >= 0) {
            rt_lt_free_scratch(st, lt->spare_transpose[target].scratch);
            lt->spare_transpose[target].scratch = sc;
        } else {
            rt_lt_free_scratch(st, sc);
        }
    }
    memset(lt->graph_ws[i], 0, (size_t)cnt * sizeof(RtLtGraphWsSlot));
    lt->n_graph_ws[i] = 0;
    lt->total_graph_slots -= cnt;
}

/* Records dead graph gid's leased workspaces and transpose scratch onto the O(1) indexed
 * reclaimable_gids stack and size-bucketed tbkt list so recycle and teardown never scan the table. */
static void rt_cublaslt_on_cgraph_free(RtState *st, int gid) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || gid <= 0 || gid >= RT_MAX_CGRAPHS) return;
    if (lt->n_graph_ws[gid] == 0) return;
    int ws_cnt = 0, sc_cnt = 0;
    size_t max_sc = 0;
    for (int k = 0; k < lt->n_graph_ws[gid]; ++k) {
        if (lt->graph_ws[gid][k].ws) ws_cnt++;
        RtLtScratch *sc = lt->graph_ws[gid][k].scratch;
        if (sc) {
            sc_cnt++;
            if (sc->bytes > max_sc) max_sc = sc->bytes;
        }
    }
    if (ws_cnt > 0 && !lt->reclaimable_queued[gid] && lt->n_reclaimable_gids < RT_MAX_CGRAPHS) {
        lt->reclaimable_gids[lt->n_reclaimable_gids++] = gid;
        lt->reclaimable_queued[gid] = 1;
        lt->reclaimable_ws_cnt[gid] = (int16_t)ws_cnt;
        lt->reclaimable_graph_ws += ws_cnt;
    }
    if (sc_cnt > 0 && max_sc > 0) {
        rt_lt_tbkt_push(lt, gid, max_sc, sc_cnt);
    }
    if (st->cu.is_capturing) lt->reap_pending = true;
}

/* Drains all queued dead graphs from reclaimable_gids and tbkt in O(k) with zero scan over
 * 1..RT_MAX_CGRAPHS. Skips any queued gid that became in_use again without corrupting counts. */
static void rt_cublaslt_drain_reclaimable(RtState *st) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || st->cu.is_capturing) return;
    while (lt->n_reclaimable_gids > 0) {
        int qid = lt->reclaimable_gids[--lt->n_reclaimable_gids];
        rt_cublaslt_reap_one_gid(st, qid);
    }
    for (int iter = 0; lt->tbkt.tbkt_mask != 0 && iter < RT_MAX_CGRAPHS; ++iter) {
        int b = __builtin_ctzll(lt->tbkt.tbkt_mask);
        int qid = (int)lt->tbkt.tbkt_head[b];
        rt_cublaslt_reap_one_gid(st, qid);
        if ((lt->tbkt.tbkt_mask & (1ull << b)) && (int)lt->tbkt.tbkt_head[b] == qid) {
            lt->tbkt.tbkt_mask &= ~(1ull << b);
            lt->tbkt.tbkt_head[b] = 0;
        }
    }
}

/* Reclaims dead graph workspaces/scratch and retired stream buffers in strictly O(k) via
 * maintained O(1) counters (live_cgraph_count, live_plan_cgraph_count) and reclaimable queues
 * with zero full scans over RT_MAX_CGRAPHS or RT_MAX_PLANS. */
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
            CUdeviceptr excess = lt->spare_graph_ws[--lt->n_spare_graph_ws];
            lt->spare_graph_ws[lt->n_spare_graph_ws] = 0;
            if (excess) st->cu.cuMemFree_v2(excess);
        }
        for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) {
            if (lt->spare_transpose[s].scratch && lt->spare_transpose[s].scratch->previous) {
                rt_lt_free_scratch(st, lt->spare_transpose[s].scratch->previous);
                lt->spare_transpose[s].scratch->previous = NULL;
            }
        }
        for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
        lt->n_retired = 0;
    }
    lt->reap_pending = false;
}

/* STREAM_FREE hook (the stream is already synchronized): detaches the stream's workspace and
 * scratch so neither the 20-entry table nor a recycled CUstream address keeps them. They are
 * freed now, or retired until the last live CUDA Graph is destroyed. */
static void rt_cublaslt_on_stream_free(RtState *st, CUstream stream) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    rt_cublaslt_reap_retired(st);
    for (int i = 0; i < lt->n_bufs; ++i) {
        if (lt->bufs[i].stream != stream) continue;
        RtLtStreamBufs gone = lt->bufs[i];
        lt->bufs[i] = lt->bufs[--lt->n_bufs];
        memset(&lt->bufs[lt->n_bufs], 0, sizeof(lt->bufs[lt->n_bufs]));
        if (!rt_lt_graphs_live(st) && !st->cu.is_capturing) {
            rt_lt_free_bufs(st, &gone);
            return;
        }
        if (lt->n_retired == lt->cap_retired) {
            if (lt->cap_retired < 0 || lt->cap_retired > INT_MAX / 2) return;
            int cap = lt->cap_retired ? lt->cap_retired * 2 : 8;
            size_t rbytes = 0;
            if (__builtin_mul_overflow((size_t)cap, sizeof(RtLtStreamBufs), &rbytes)) return;
            RtLtStreamBufs *grown = (RtLtStreamBufs *)realloc(lt->retired, rbytes);
            if (!grown) return; /* Leak rather than free VRAM a live graph may still use. */
            lt->retired = grown;
            lt->cap_retired = cap;
        }
        gone.stream = NULL;
        lt->retired[lt->n_retired++] = gone;
        return;
    }
}

/* Release a complete or partially initialized library before trying the next one. */
static void rt_lt_close_library(struct RtCublasLt *lt, bool cap_blocked) {
    if (lt->pref16) lt->pref_destroy(lt->pref16);
    if (lt->no_workspace_pref) lt->pref_destroy(lt->no_workspace_pref);
    if (lt->pref) lt->pref_destroy(lt->pref);
    if (lt->transpose) lt->transform_destroy(lt->transpose);
    if (lt->handle) {
        if (!cap_blocked && lt->destroy) {
            lt->destroy(lt->handle);
        } else if (cap_blocked) {
            (void)rt_cublas_defer_stuck_handle((void *)lt->handle);
        }
    }
    if (lt->lib) dlclose(lt->lib);
    lt->pref16 = lt->no_workspace_pref = lt->pref = NULL;
    lt->transpose = NULL;
    lt->handle = NULL;
    lt->lib = NULL;
    lt->algo_check = NULL;
    lt->algo_cfg_get = NULL;
    lt->algo_cfg_set = NULL;
}

static void rt_cublaslt_shutdown(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) rt_lt_entry_destroy(lt, &lt->entries[i]);
    for (int i = 0; i < lt->n_plain_entries; ++i) rt_lt_entry_destroy(lt, &lt->plain_entries[i]);
    rt_lt_close_library(lt, cap_blocked);
    for (int i = 0; i < lt->n_bufs; ++i) rt_lt_free_bufs(st, &lt->bufs[i]);
    for (int i = 0; i < lt->n_retired; ++i) rt_lt_free_bufs(st, &lt->retired[i]);
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        for (int k = 0; k < lt->n_graph_ws[i]; ++k) {
            if (!cap_blocked && lt->graph_ws[i][k].ws) st->cu.cuMemFree_v2(lt->graph_ws[i][k].ws);
            rt_lt_free_scratch(st, lt->graph_ws[i][k].scratch);
        }
        lt->n_graph_ws[i] = 0;
    }
    for (int k = 0; k < RT_LT_MAX_GRAPH_STREAMS; ++k) rt_lt_free_bufs(st, &lt->spare_transpose[k]);
    rt_lt_free_bufs(st, &lt->plan_transpose);
    for (int i = 0; i < lt->n_spare_graph_ws; ++i) {
        if (!cap_blocked && lt->spare_graph_ws[i]) st->cu.cuMemFree_v2(lt->spare_graph_ws[i]);
    }
    if (!cap_blocked && lt->plan_ws) st->cu.cuMemFree_v2(lt->plan_ws);
    if (lt->tune_start) {
        if (!cap_blocked && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(lt->tune_start);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)lt->tune_start);
    }
    if (lt->tune_stop) {
        if (!cap_blocked && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(lt->tune_stop);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)lt->tune_stop);
    }
    if (lt->silu_gemm_mod) {
        if (!cap_blocked && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(lt->silu_gemm_mod);
        else if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)lt->silu_gemm_mod);
    }
    rt_sym_gemm_unload(st, &lt->sym);
    free(lt->retired);
    free(lt);
    st->cublaslt = NULL;
}

/* CR11-W8: the bf16 / f16 preference. Restricting 16-bit heuristics to COMPUTE_TYPE split-K (pref) hides the
 * INPLACE split-K Tensor Core kernels cuBLAS itself runs on huge-K and unaligned (align1 / align2) shapes, which
 * left 16x16-tile kernels about 30x slower than cublasGemmEx. Optional: without it 16-bit keeps pref. */
static void rt_lt_create_pref16(struct RtCublasLt *lt) {
    const uint64_t workspace = RT_LT_WORKSPACE_BYTES;
    const uint32_t all = RT_LT_RED_ALL;
    if (lt->pref_create(&lt->pref16) != CUBLAS_STATUS_SUCCESS) {
        lt->pref16 = NULL;
        return;
    }
    if (lt->pref_set(lt->pref16, RT_LT_PREF_MAX_WORKSPACE_BYTES, &workspace, sizeof(workspace)) != CUBLAS_STATUS_SUCCESS ||
        lt->pref_set(lt->pref16, RT_LT_PREF_REDUCTION_SCHEME_MASK, &all, sizeof(all)) != CUBLAS_STATUS_SUCCESS) {
        lt->pref_destroy(lt->pref16);
        lt->pref16 = NULL;
    }
}

/* dlopen alone cannot establish compatibility: creation and preferences may fail. */
static bool rt_lt_open_library(struct RtCublasLt *lt, const char *name, char *errbuf, size_t errsz) {
    lt->lib = dlopen(name, RTLD_NOW | RTLD_LOCAL);
    if (!lt->lib) {
        snprintf(errbuf, errsz, "could not load cuBLASLt: %s", dlerror());
        return false;
    }
#define RT_LT_LOAD(field, name) \
    if (!(lt->field = dlsym(lt->lib, "cublasLt" name))) { \
        snprintf(errbuf, errsz, "missing cuBLASLt symbol cublasLt%s", name); \
        goto fail; \
    }
    RT_LT_LOAD(create, "Create")
    RT_LT_LOAD(destroy, "Destroy")
    RT_LT_LOAD(op_create, "MatmulDescCreate")
    RT_LT_LOAD(op_destroy, "MatmulDescDestroy")
    RT_LT_LOAD(op_set, "MatmulDescSetAttribute")
    RT_LT_LOAD(layout_create, "MatrixLayoutCreate")
    RT_LT_LOAD(layout_destroy, "MatrixLayoutDestroy")
    RT_LT_LOAD(pref_create, "MatmulPreferenceCreate")
    RT_LT_LOAD(pref_destroy, "MatmulPreferenceDestroy")
    RT_LT_LOAD(pref_set, "MatmulPreferenceSetAttribute")
    RT_LT_LOAD(transform_create, "MatrixTransformDescCreate")
    RT_LT_LOAD(transform_destroy, "MatrixTransformDescDestroy")
    RT_LT_LOAD(transform_set, "MatrixTransformDescSetAttribute")
    RT_LT_LOAD(transform, "MatrixTransform")
    RT_LT_LOAD(heuristic, "MatmulAlgoGetHeuristic")
    RT_LT_LOAD(matmul, "Matmul")
#undef RT_LT_LOAD
    lt->algo_check = dlsym(lt->lib, "cublasLtMatmulAlgoCheck"); /* optional */
    lt->algo_cfg_get = dlsym(lt->lib, "cublasLtMatmulAlgoConfigGetAttribute"); /* optional */
    lt->algo_cfg_set = dlsym(lt->lib, "cublasLtMatmulAlgoConfigSetAttribute"); /* optional */
    const uint64_t workspace = RT_LT_WORKSPACE_BYTES, no_workspace = 0;
    /* Keep split-K intermediates in the FP32 compute type. */
    const uint32_t reduction = 2; /* CUBLASLT_REDUCTION_SCHEME_COMPUTE_TYPE */
    cublasStatus_t status = lt->create(&lt->handle);
    if (status == CUBLAS_STATUS_SUCCESS && !lt->handle) {
        snprintf(errbuf, errsz, "cuBLASLt returned an empty handle");
        goto fail;
    }
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->pref_create(&lt->pref);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &workspace, sizeof(workspace));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &reduction, sizeof(reduction));
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->pref_create(&lt->no_workspace_pref);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->no_workspace_pref, RT_LT_PREF_MAX_WORKSPACE_BYTES, &no_workspace, sizeof(no_workspace));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->pref_set(lt->no_workspace_pref, RT_LT_PREF_REDUCTION_SCHEME_MASK, &reduction, sizeof(reduction));
    if (status != CUBLAS_STATUS_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt initialization failed: status=%d", status);
        goto fail;
    }
    rt_lt_create_pref16(lt);
    return true;

fail:
    rt_lt_close_library(lt, false);
    return false;
}

/* Parses ALIEN_ML_LT_TUNE_MIN_HITS: strict ASCII digits '1'..'9' followed by '0'..'9' in 1..1000000,
 * rejecting whitespace, signs, and invalid values (falling back to default 2). */
static unsigned int rt_lt_parse_tune_min_hits(const char *env) {
    if (!env) return RT_LT_TUNE_MIN_HITS_DEFAULT;
    return (unsigned int)lt_as_parse_tune_min_hits((const uint8_t *)env, (int64_t)strlen(env));
}

/* Minimum hit count before empirical autotuning of an epilogue cuBLASLt shape (cached per RtState). */
static unsigned int rt_lt_tune_min_hits(RtState *st) {
    if (st && st->lt_tune_min_hits_cached != 0u) return st->lt_tune_min_hits_cached;
    unsigned int v = rt_lt_parse_tune_min_hits(getenv("ALIEN_ML_LT_TUNE_MIN_HITS"));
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
    const char *allow_mock = getenv("ALIEN_ML_ALLOW_MOCK");
    const char *mock_lt = getenv("ALIEN_ML_CUBLASLT_LIB");
    if (allow_mock && strcmp(allow_mock, "1") == 0 && mock_lt && mock_lt[0] != '\0') {
        if (!rt_lt_open_library(lt, mock_lt, errbuf, errsz)) return false;
        const char *no_lt = getenv("ALIEN_ML_NO_CUBLASLT_GEMM");
        lt->plain_enabled = !no_lt || strcmp(no_lt, "1") != 0;
        if (st->cu.dl_handle)
            (void)rt_cublas_load_sym(st->cu.dl_handle, "cuEventQuery", &lt->event_query);
        return true;
    }
    static const char *const candidates[] = {"libcublasLt.so.13", "libcublasLt.so.12", "libcublasLt.so"};
    size_t first = rt_cublas_driver_supports_v13(st) ? 0 : 1;
    for (size_t i = first; i < sizeof(candidates) / sizeof(candidates[0]); ++i) {
        if (!rt_lt_open_library(lt, candidates[i], errbuf, errsz)) continue;
        const char *no_lt = getenv("ALIEN_ML_NO_CUBLASLT_GEMM");
        lt->plain_enabled = !no_lt || strcmp(no_lt, "1") != 0;
        if (st->cu.dl_handle)
            (void)rt_cublas_load_sym(st->cu.dl_handle, "cuEventQuery", &lt->event_query);
        return true;
    }
    return false;
}

/* Returns the current stream's workspace and scratch, allocating the workspace on first use.
 * NULL (with errbuf set) during capture of a stream that never ran cuBLASLt, or on OOM. */
static RtLtStreamBufs *rt_lt_stream_bufs(RtState *st, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    for (int i = 0; i < lt->n_bufs; ++i) {
        if (lt->bufs[i].stream == st->cu.stream) return &lt->bufs[i];
    }
    if (st->cu.is_capturing) {
        snprintf(errbuf, errsz, "cuBLASLt has no workspace on this stream; prepare or run it before CUDA Graph capture");
        return NULL;
    }
    if (lt->n_bufs >= RT_CUBLAS_MAX_WORKSPACES) {
        snprintf(errbuf, errsz, "cuBLASLt workspace table is full (%d streams)", RT_CUBLAS_MAX_WORKSPACES);
        return NULL;
    }
    CUdeviceptr workspace = 0;
    CUresult result = st->cu.cuMemAlloc_v2(&workspace, RT_LT_WORKSPACE_BYTES);
    if (result != CUDA_SUCCESS) {
        snprintf(errbuf, errsz, "cuBLASLt workspace allocation failed: CUDA status=%d", result);
        return NULL;
    }
    st->cuda_allocs++;
    RtLtStreamBufs *bufs = &lt->bufs[lt->n_bufs++];
    bufs->stream = st->cu.stream;
    bufs->workspace = workspace;
    bufs->scratch = NULL;
    return bufs;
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
    size_t capacity = (size_t)(uint64_t)lt_as_scratch_grow_cap(
        bufs->scratch ? (int64_t)(uint64_t)bufs->scratch->bytes : 0, (int64_t)(uint64_t)needed);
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
    /* Older generations stay while any graph (CGRAPH or plan) may replay against them. */
    if (rt_lt_graphs_live(st)) return true;
    rt_lt_free_scratch(st, scratch->previous);
    scratch->previous = NULL;
    return true;
}

static cublasStatus_t rt_lt_bind_aux(struct RtCublasLt *lt, RtLtOp op, RtSlot *bias, RtSlot *aux) {
    cublasStatus_t status = CUBLAS_STATUS_SUCCESS;
    if (bias) {
        void *ptr = (void *)(uintptr_t)bias->dev_ptr;
        status = lt->op_set(op, RT_LT_DESC_BIAS_POINTER, &ptr, sizeof(ptr));
    }
    if (status == CUBLAS_STATUS_SUCCESS && aux) {
        void *ptr = (void *)(uintptr_t)aux->dev_ptr;
        status = lt->op_set(op, RT_LT_DESC_AUX_POINTER, &ptr, sizeof(ptr));
    }
    return status;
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

static cublasStatus_t rt_lt_matmul_raw(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e,
                                      const void *first, const RtSlot *a, void *out,
                                      const RtLtAlgo *algo, size_t workspace_size) {
    return rt_lt_matmul_raw_ex(st, bufs, e, first, a, out, out, 0.0f, algo, workspace_size);
}

/* CR11-W8: true for the bf16 / f16 keys whose heuristics may use every split-K reduction scheme. */
static bool rt_lt_key_16bit(RtLtKey key) { return key.dtype == DT_BF16 || key.dtype == DT_F16; }

/* ALIEN_ML_GEMM_FP32_REDUCTION=1: rewrites a split-K candidate that reduces in the 16-bit output type (INPLACE or
 * OUTPUT_TYPE) into a COMPUTE_TYPE (FP32) reduction, lowering the split count until the FP32 partials fit the
 * workspace; cublasLtMatmulAlgoCheck validates the result. False when the candidate must be dropped. */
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
    for (int pass = 0; pass < 2; ++pass) {
        if (pass) {
            splits = (int32_t)lt_as_fp32_reduce_splits(e->key.m, e->key.n, splits);
            if (splits < 2 || lt->algo_cfg_set(&algo, RT_LT_ALGO_SPLITK_NUM, &splits, sizeof(splits)) !=
                                  CUBLAS_STATUS_SUCCESS) return false;
        }
        RtLtHeuristic res;
        memset(&res, 0, sizeof(res));
        if (lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, &algo, &res) ==
                CUBLAS_STATUS_SUCCESS && res.state == CUBLAS_STATUS_SUCCESS && res.workspace_size <= RT_LT_WORKSPACE_BYTES) {
            h->algo = algo;
            h->workspace_size = res.workspace_size;
            return true;
        }
    }
    return false;
}

/* O(N) open-addressing hash deduplication of heuristic candidates via lt_as_merge_heuristics. */
static void rt_lt_merge_heuristics(RtLtHeuristic *out, int *count, int cap, const RtLtHeuristic *extra, int n) {
    if (!out || !count || !extra || n <= 0 || *count >= cap) return;
    RtLtMergeWork w;
    w.meta[0] = (uint64_t)sizeof(RtLtHeuristic);
    w.meta[1] = (uint64_t)(*count);
    w.meta[2] = (uint64_t)cap;
    w.meta[3] = (uint64_t)n;
    int64_t kept = lt_as_merge_heuristics((const uint8_t *)out, (int64_t)((size_t)(*count) * sizeof(RtLtHeuristic)),
                                          (const uint8_t *)extra, (int64_t)((size_t)n * sizeof(RtLtHeuristic)),
                                          (uint8_t *)&w, (int64_t)sizeof(w));
    for (int64_t k = 0; k < kept && *count < cap; ++k)
        out[(*count)++] = extra[w.keep[k]];
}

/* CR11-W8: the heuristic candidates (best first) of a descriptor set. f32 queries pref unchanged. bf16 / f16 list
 * pref16's candidates (every reduction scheme, the kernels cublasGemmEx and PyTorch run) first, then pref's
 * distinct COMPUTE_TYPE-only ones so empirical tuning compares both; ALIEN_ML_GEMM_FP32_REDUCTION=1 then rewrites
 * (or drops) every candidate that would reduce split-K partials in the 16-bit output type. */
static cublasStatus_t rt_lt_heuristics(struct RtCublasLt *lt, const RtLtEntry *e, RtLtHeuristic *out, int cap,
                                       int *count) {
    *count = 0;
    bool fp32 = rt_gemm_fp32_reduction();
    if (!rt_lt_key_16bit(e->key) || !lt->pref16 ||
        (fp32 && (!lt->algo_cfg_get || !lt->algo_cfg_set || !lt->algo_check))) {
        cublasStatus_t s = lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, lt->pref, cap, out, count);
        if (*count < 0) *count = 0;
        if (*count > cap) *count = cap;
        return s;
    }
    RtLtHeuristic extra[RT_LT_PREPARE_CANDIDATES_16];
    if (cap > RT_LT_PREPARE_CANDIDATES_16) cap = RT_LT_PREPARE_CANDIDATES_16;
    int n16 = 0, n = 0, first = cap >= 4 ? cap - cap / 4 : cap;
    cublasStatus_t s16 = lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, lt->pref16,
                                       first, out, &n16);
    if (n16 < 0) n16 = 0;
    if (n16 > first) n16 = first;
    *count = s16 == CUBLAS_STATUS_SUCCESS ? n16 : 0;
    cublasStatus_t s = cap > 1 || !*count
        ? lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out, lt->pref, cap, extra, &n)
        : CUBLAS_STATUS_SUCCESS;
    if (n < 0) n = 0;
    if (n > cap) n = cap;
    if (s == CUBLAS_STATUS_SUCCESS) rt_lt_merge_heuristics(out, count, cap, extra, n);
    if (fp32) {
        int kept = 0;
        for (int i = 0; i < *count; ++i) {
            if (out[i].state == CUBLAS_STATUS_SUCCESS && rt_lt_fp32_reduce(lt, e, &out[i])) out[kept++] = out[i];
        }
        *count = kept;
    }
    return *count ? CUBLAS_STATUS_SUCCESS : s16 != CUBLAS_STATUS_SUCCESS ? s16 : s;
}

/* Tuning must not overwrite the events used for enclosing BATCH_RUN timing. */
static bool rt_lt_tune_events(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    CudaApi *cu = &st->cu;
    if (!cu->has_batch_events || !cu->cuEventElapsedTime || st->cu.is_capturing) return false;
    if (!lt->tune_start && cu->cuEventCreate(&lt->tune_start, 0) != CUDA_SUCCESS) return false;
    if (!lt->tune_stop && cu->cuEventCreate(&lt->tune_stop, 0) != CUDA_SUCCESS) return false;
    return true;
}

/* Returns the median of RT_LT_TUNE_SAMPLES timing values. */
static float rt_lt_median5(float s[RT_LT_TUNE_SAMPLES]) {
    return rt_lt_median_f32(s, RT_LT_TUNE_SAMPLES);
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

/* Wall-clock budget for rt_lt_select_algo (default 200 ms; ALIEN_ML_LT_TUNE_BUDGET_MS overrides in [1, 5000]). */
static uint64_t rt_lt_select_budget_ns(void) {
    const char *env = getenv("ALIEN_ML_LT_TUNE_BUDGET_MS");
    if (!env || !env[0]) return RT_LT_SELECT_BUDGET_NS;
    return (uint64_t)lt_as_parse_budget_ns((const uint8_t *)env, (int64_t)strlen(env));
}

/* Scratch cap for cuBLASLt autotuning (default 128 MiB; ALIEN_ML_LT_TUNE_SCRATCH_MB overrides with
 * strict ASCII digits, 0 disables temporary tuning scratch, values > 2048 saturate to 2048 MiB). */
static size_t rt_lt_tune_scratch_cap(void) {
    const char *env = getenv("ALIEN_ML_LT_TUNE_SCRATCH_MB");
    if (!env || !env[0]) return RT_LT_TUNE_SCRATCH_MAX_BYTES;
    return (size_t)(uint64_t)lt_as_parse_scratch_cap((const uint8_t *)env, (int64_t)strlen(env));
}

/* Returns true when a cold cuBLASLt epilogue shape should run empirical autotuning immediately
 * (explicit LT_GEMM_PREPARE, PLAN_RUN warmup before CUDA Graph capture, or ALIEN_ML_LT_TUNE_MIN_HITS=1). */
static bool rt_lt_should_tune_now(RtState *st, bool prepare) {
    if (st->deterministic) return false;
    if (prepare) return true;
    if (rt_sym_gemm_no_stall_cache(st)) return false;
    return st->plan_warmup_dry || rt_lt_tune_min_hits(st) <= 1u;
}

/* Reserves ~16.7% (at least 5 ms when budget >= 30 ms) of a tuning budget for confirming
 * measured winners after exploration yields. */
static inline uint64_t rt_lt_confirm_reserve_ns(uint64_t budget_ns) {
    return (uint64_t)lt_as_confirm_reserve_ns((int64_t)budget_ns);
}

/* Polls lt->tune_stop with deadline awareness via cuEventQuery (sched_yield + 50 us backoff).
 * Checks deadline unconditionally BEFORE event_query (even when event_query == NULL) so an
 * already-expired budget always rejects while draining the single in-flight event safely.
 * Returns 1 when complete within deadline, 0 on deadline expiry (drained), or -1 on CUDA error. */
static int rt_lt_wait_event_deadline(const CudaApi *cu, const struct RtCublasLt *lt, uint64_t deadline) {
    if (deadline && !rt_lt_budget_left(deadline)) {
        /* Drain the already-enqueued event safely so scratch_out stays valid until GPU finishes. */
        return cu->cuEventSynchronize(lt->tune_stop) == CUDA_SUCCESS ? 0 : -1;
    }
    if (!deadline || !lt->event_query) {
        if (cu->cuEventSynchronize(lt->tune_stop) != CUDA_SUCCESS) return -1;
        return (deadline && !rt_lt_budget_left(deadline)) ? 0 : 1;
    }
    int spins = 0;
    for (;;) {
        if (!rt_lt_budget_left(deadline)) {
            return cu->cuEventSynchronize(lt->tune_stop) == CUDA_SUCCESS ? 0 : -1;
        }
        CUresult q = lt->event_query(lt->tune_stop);
        if (q == CUDA_SUCCESS) return rt_lt_budget_left(deadline) ? 1 : 0;
        if (q != RT_LT_EVENT_NOT_READY) return -1;
        if (spins < 64) {
            sched_yield();
            spins++;
        } else {
            struct timespec ts = {0, 50000};
            (void)nanosleep(&ts, NULL);
        }
    }
}

/* Drains enqueued tuning work via event or stream sync; poisons st when completion cannot be
 * confirmed so callers quarantine temporary scratch buffers instead of freeing live VRAM. */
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

/* Times one cuBLASLt candidate (or classic cuBLAS when candidate == NULL): 2 warmups + median of 5 GPU events,
 * pruning early when the first timed sample exceeds prune_ms or when deadline expires mid-poll.
 * Always drains any already-enqueued warmup/sample work before returning on expiry so caller scratch stays live. */
static float rt_lt_measure(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e, const RtSlot *a,
                           const RtSlot *b, const RtSlot *c_in, void *out, const RtLtHeuristic *candidate,
                           float prune_ms, uint64_t deadline) {
    CudaApi *cu = &st->cu;
    struct RtCublasLt *lt = st->cublaslt;
    RtLtKey key = e->key;
    if (!a || !b || a->dtype != key.dtype || b->dtype != key.dtype) return INFINITY;
    if (deadline && !rt_lt_budget_left(deadline)) return INFINITY;
    float beta = key.acc ? 1.0f : 0.0f;
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    const void *cp = (key.acc && c_in) ? (const void *)(uintptr_t)c_in->dev_ptr : out;
    RtSlot out_slot = {.in_use = true, .is_cuda = true, .dtype = key.dtype,
                       .dev_ptr = (CUdeviceptr)(uintptr_t)out,
                       .numel = (int64_t)(key.m - 1) * key.ldc + key.n};
    bool enqueued = false;
    for (int w = 0; w < RT_LT_TUNE_WARMUPS; ++w) {
        if (deadline && !rt_lt_budget_left(deadline)) goto expired_drain;
        cublasStatus_t s = candidate
            ? rt_lt_matmul_raw_ex(st, bufs, e, first, a, cp, out, beta, &candidate->algo, candidate->workspace_size)
            : rt_cublas_classic_gemm(st, a, b, &out_slot, key.m, key.n, key.k, key.ta, key.tb, key.lda, key.ldb, key.ldc);
        if (s != CUBLAS_STATUS_SUCCESS) goto failed;
        enqueued = true;
    }
    float samples[RT_LT_TUNE_SAMPLES];
    for (int i = 0; i < RT_LT_TUNE_SAMPLES; ++i) {
        if (deadline && !rt_lt_budget_left(deadline)) goto expired_drain;
        if (cu->cuEventRecord(lt->tune_start, cu->stream) != CUDA_SUCCESS) goto failed;
        cublasStatus_t s = candidate
            ? rt_lt_matmul_raw_ex(st, bufs, e, first, a, cp, out, beta, &candidate->algo, candidate->workspace_size)
            : rt_cublas_classic_gemm(st, a, b, &out_slot, key.m, key.n, key.k, key.ta, key.tb, key.lda, key.ldb, key.ldc);
        if (s != CUBLAS_STATUS_SUCCESS ||
            cu->cuEventRecord(lt->tune_stop, cu->stream) != CUDA_SUCCESS) goto failed;
        enqueued = true;
        int wr = rt_lt_wait_event_deadline(cu, lt, deadline);
        if (wr < 0) goto failed;
        enqueued = false;
        if (wr == 0) return INFINITY;
        if (cu->cuEventElapsedTime(&samples[i], lt->tune_start, lt->tune_stop) != CUDA_SUCCESS) goto failed;
        if (!isfinite(samples[i]) || samples[i] <= 0.0f) goto failed;
        if (i == 0 && isfinite(prune_ms) && samples[0] > prune_ms) return INFINITY;
    }
    return rt_lt_median5(samples);

expired_drain:
    if (enqueued) (void)rt_lt_drain_stream_or_poison(st, true);
    return INFINITY;

failed:
    /* A timing or drain error can be an earlier execution fault; poison if sync fails so callers
     * quarantine scratch_out rather than freeing VRAM with unconfirmed in-flight GPU work. */
    (void)rt_lt_drain_stream_or_poison(st, false);
    return INFINITY;
}

/* Sweeps cuBLASLt algo IDs (tiles/stages/splitK/swizzle) for FP32 beta=1.0 LT_GEMM_ACC or opt-in
 * BF16 (ALIEN_ML_LT_BF16_SWEEP=1) when heuristics miss a faster configuration (explores up to
 * explore_deadline, reserving time up to confirm_deadline so measured winners confirm instead of
 * being discarded on expiry). */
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
    if (nids > 64) nids = 64;
    static const int splits[] = {1, 2, 3, 4, 6, 8};
    RtLtHeuristic cand_best = *best_out;
    float best_ms = *best_ms_io;
    bool improved = false;
    for (int ii = 0; ii < nids && !st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)); ++ii) {
        RtLtAlgo base;
        if (init(lt->handle, COMPUTE_32F, R_32F, r_dt, r_dt, r_dt, r_dt, ids[ii], &base) != CUBLAS_STATUS_SUCCESS)
            continue;
        int tiles[64], stages[64], splitk = 0, swz = 0;
        uint32_t red_mask = 0;
        size_t sz = 0;
        int nt = 0, ns = 0;
        if (cap(&base, CAP_TILES, tiles, sizeof(tiles), &sz) == CUBLAS_STATUS_SUCCESS) nt = (int)(sz / sizeof(int));
        if (cap(&base, CAP_STAGES, stages, sizeof(stages), &sz) == CUBLAS_STATUS_SUCCESS) ns = (int)(sz / sizeof(int));
        if (nt > 64) nt = 64;
        if (ns > 64) ns = 64;
        if (nt <= 0) { tiles[0] = 0; nt = 1; }
        if (ns <= 0) { stages[0] = 0; ns = 1; }
        (void)cap(&base, CAP_SPLITK, &splitk, sizeof(splitk), &sz);
        (void)cap(&base, CAP_SWZ, &swz, sizeof(swz), &sz);
        (void)cap(&base, CAP_RED, &red_mask, sizeof(red_mask), &sz);
        for (int t = nt - 1; t >= 0 && !st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)); --t)
            for (int g = 0; g < ns && !st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)); ++g)
                for (int si = 0; si < 6 && !st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)); ++si)
                    for (int sw = 0; sw <= (swz ? 1 : 0) && !st->poisoned && (!explore_deadline || rt_lt_budget_left(explore_deadline)); ++sw) {
                        int sk = splits[si];
                        if (sk > 1 && (!splitk || !(red_mask & 2u))) continue;
                        uint32_t r2 = sk > 1 ? 2u : 0u;
                        RtLtAlgo cfg = base;
                        RtLtHeuristic chk;
                        if (lt->algo_cfg_set(&cfg, CFG_TILE, &tiles[t], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                            lt->algo_cfg_set(&cfg, CFG_STAGES, &stages[g], sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                            lt->algo_cfg_set(&cfg, CFG_SPLITK, &sk, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                            lt->algo_cfg_set(&cfg, CFG_SWZ, &sw, sizeof(int)) != CUBLAS_STATUS_SUCCESS ||
                            lt->algo_cfg_set(&cfg, CFG_RED, &r2, sizeof(r2)) != CUBLAS_STATUS_SUCCESS)
                            continue;
                        memset(&chk, 0, sizeof(chk));
                        if (lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, &cfg, &chk) !=
                                CUBLAS_STATUS_SUCCESS ||
                            chk.state != CUBLAS_STATUS_SUCCESS || chk.workspace_size > available)
                            continue;
                        chk.algo = cfg;
                        float ms = rt_lt_measure(st, bufs, e, a, b, c_in, out, &chk,
                                                 best_ms * RT_LT_SELECT_PRUNE_RATIO, explore_deadline);
                        if (isfinite(ms) && ms < best_ms) {
                            best_ms = ms;
                            cand_best = chk;
                            improved = true;
                        }
                    }
    }
    if (improved && !st->poisoned && best_ms < (*best_ms_io) * RT_LT_ACC_F32_WIN_RATIO &&
        (!confirm_deadline || rt_lt_budget_left(confirm_deadline))) {
        float re_base = rt_lt_measure(st, bufs, e, a, b, c_in, out, best_out, INFINITY, confirm_deadline);
        if (!st->poisoned && isfinite(re_base) && (!confirm_deadline || rt_lt_budget_left(confirm_deadline))) {
            float re_win = rt_lt_measure(st, bufs, e, a, b, c_in, out, &cand_best, INFINITY, confirm_deadline);
            if (isfinite(re_win) && re_win < fminf(*best_ms_io, re_base) * RT_LT_ACC_F32_WIN_RATIO) {
                *best_out = cand_best;
                *best_ms_io = re_win;
            }
        }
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
    size_t max_ws = 0;
    for (int i = first; i < count; ++i) {
        if (candidates[i].state == CUBLAS_STATUS_SUCCESS &&
            candidates[i].workspace_size <= RT_LT_WORKSPACE_BYTES &&
            candidates[i].workspace_size > max_ws)
            max_ws = candidates[i].workspace_size;
    }
    const char *bf16_sw_env = getenv("ALIEN_ML_LT_BF16_SWEEP");
    const char *bud_env = getenv("ALIEN_ML_LT_TUNE_BUDGET_MS");
    int64_t rfl = (prefer_classic_out ? 1 : 0) | (st->cublas.loaded ? 2 : 0) | (st->cu.is_mock ? 4 : 0) |
                  ((override_out && has_override_out) ? 8 : 0) |
                  ((bf16_sw_env && strcmp(bf16_sw_env, "1") == 0) ? 16 : 0) | ((bud_env && bud_env[0]) ? 32 : 0) |
                  (st->deterministic ? 64 : 0);
    RtLtSelReq sreq = {
        rfl, first, count, (int64_t)(uint64_t)rt_lt_tune_scratch_cap(), (int64_t)rt_lt_select_budget_ns(), 0, key};
    RtLtSelPlan sp;
    memset(&sp, 0, sizeof(sp));
    if (!lt_as_select_plan((const uint8_t *)&sreq, (int64_t)sizeof(sreq), (int64_t)(uint64_t)max_ws, (uint8_t *)&sp,
                           (int64_t)sizeof(sp)) ||
        !rt_lt_tune_events(st))
        return first;
    bool try_classic = sp.try_classic != 0, try_algo_sweep = sp.try_sweep != 0;
    size_t available = (size_t)(uint64_t)sp.available;
    CUdeviceptr scratch_out = 0;
    void *out = NULL;
    if (sp.use_ws_tail) {
        out = (void *)(uintptr_t)(bufs->workspace + available);
    } else {
        if (st->cu.cuMemAlloc_v2(&scratch_out, (size_t)(uint64_t)sp.out_bytes) != CUDA_SUCCESS || !scratch_out)
            return first;
        st->cuda_allocs++;
        st->lt_tune_scratch_allocs++;
        out = (void *)(uintptr_t)scratch_out;
    }
    int chosen = first;
    if (st->cu.aux_forked && st->cu.cuStreamSynchronize) {
        if (st->cu.aux_saved_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_saved_stream);
        if (st->cu.aux_stream) (void)st->cu.cuStreamSynchronize(st->cu.aux_stream);
    }
    uint64_t t0 = rt_lt_monotonic_ns();
    uint64_t budget_ns = (uint64_t)sp.budget_ns;
    uint64_t confirm_reserve_ns = (uint64_t)sp.confirm_ns;
    uint64_t deadline = t0 ? t0 + budget_ns : 0;
    uint64_t explore_deadline = deadline ? (deadline - confirm_reserve_ns) : 0;
    float baseline = rt_lt_measure(st, bufs, e, a, b, c_in, out, &candidates[first], INFINITY, deadline);
    float best_time = baseline;
    int best = first;
    for (int i = first + 1; i < count && !st->poisoned; ++i) {
        if (explore_deadline && !rt_lt_budget_left(explore_deadline)) break;
        if (candidates[i].state != CUBLAS_STATUS_SUCCESS || candidates[i].workspace_size > available) continue;
        float prune = isfinite(best_time) ? best_time * RT_LT_SELECT_PRUNE_RATIO : INFINITY;
        float ms = rt_lt_measure(st, bufs, e, a, b, c_in, out, &candidates[i], prune, explore_deadline);
        if (ms < best_time) { best = i; best_time = ms; }
    }
    float chosen_time = baseline;
    if (!st->poisoned && !isfinite(baseline) && isfinite(best_time)) {
        chosen = best;
        chosen_time = best_time;
    } else if (!st->poisoned && isfinite(baseline) && best != first &&
               best_time < baseline * RT_LT_SELECT_WIN_RATIO && (!deadline || rt_lt_budget_left(deadline))) {
        float repeat = rt_lt_measure(st, bufs, e, a, b, c_in, out, &candidates[first], INFINITY, deadline);
        if (isfinite(repeat) && best_time < repeat * RT_LT_SELECT_WIN_RATIO &&
            (!deadline || rt_lt_budget_left(deadline))) {
            float confirm = rt_lt_measure(st, bufs, e, a, b, c_in, out, &candidates[best], INFINITY, deadline);
            if (confirm < fminf(baseline, repeat) * RT_LT_SELECT_WIN_RATIO) { chosen = best; chosen_time = confirm; }
        }
    }
    if (!st->poisoned && try_algo_sweep && isfinite(chosen_time) &&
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
    if (!st->poisoned && try_classic && isfinite(chosen_time) && (!deadline || rt_lt_budget_left(deadline))) {
        float cl = rt_lt_measure(st, bufs, e, a, b, c_in, out, NULL,
                                 chosen_time * RT_LT_SELECT_PRUNE_RATIO, deadline);
        if (isfinite(cl) && cl < chosen_time * RT_LT_SELECT_WIN_RATIO && (!deadline || rt_lt_budget_left(deadline))) {
            const RtLtHeuristic *lt_win = (has_override_out && *has_override_out) ? override_out : &candidates[chosen];
            float re_lt = rt_lt_measure(st, bufs, e, a, b, c_in, out, lt_win, INFINITY, deadline);
            float re_cl = rt_lt_measure(st, bufs, e, a, b, c_in, out, NULL, INFINITY, deadline);
            if (isfinite(re_lt) && isfinite(re_cl) && re_cl < fminf(chosen_time, re_lt) * RT_LT_SELECT_WIN_RATIO)
                *prefer_classic_out = true;
        }
    }
    if (scratch_out) {
        /* Quarantine scratch_out when session is poisoned (unconfirmed drain may leave GPU work live). */
        if (!st->poisoned) st->cu.cuMemFree_v2(scratch_out);
    }
    return chosen;
}

/* SETTLED ends tuning for an entry. BUSY (a stale trial is still queued)
 * retries on a later hot call for free; RETRY consumes one of the tries. */
typedef enum { RT_LT_TUNE_SETTLED, RT_LT_TUNE_BUSY, RT_LT_TUNE_RETRY } RtLtTuneResult;

/* A timed-out trial can leave events queued. Keep them with their stream and
 * report BUSY until both previous records complete. */
static RtLtTuneResult rt_lt_plain_events(RtState *st, RtLtStreamBufs *bufs, bool *ready) {
    CudaApi *cu = &st->cu;
    struct RtCublasLt *lt = st->cublaslt;
    *ready = false;
    if (st->cu.is_capturing || !cu->has_batch_events || !cu->cuEventElapsedTime || !lt->event_query)
        return RT_LT_TUNE_SETTLED;
    CUevent *events[] = {&bufs->plain_start, &bufs->plain_stop};
    for (size_t i = 0; i < sizeof(events) / sizeof(events[0]); ++i) {
        CUevent *event = events[i];
        if (!*event) {
            if (cu->cuEventCreate(event, 0) != CUDA_SUCCESS) return RT_LT_TUNE_SETTLED;
        } else {
            CUresult result = lt->event_query(*event);
            if (result == RT_LT_EVENT_NOT_READY) return RT_LT_TUNE_BUSY;
            if (result != CUDA_SUCCESS) { st->poisoned = true; return RT_LT_TUNE_SETTLED; }
        }
    }
    *ready = true;
    return RT_LT_TUNE_SETTLED;
}

static bool rt_lt_record_trial(RtState *st, CUevent event) {
    if (st->cu.cuEventRecord(event, st->cu.stream) == CUDA_SUCCESS) return true;
    st->poisoned = true;
    return false;
}

/* Polls a recorded event until it completes (true) or the deadline passes
 * (false). Any other status is a deferred fault and poisons the session. */
static bool rt_lt_wait_event(RtState *st, CUevent event, uint64_t deadline) {
    const struct timespec pause = {.tv_nsec = 20000};
    while (rt_lt_budget_left(deadline)) {
        CUresult status = st->cublaslt->event_query(event);
        if (status == CUDA_SUCCESS) return true;
        if (status != RT_LT_EVENT_NOT_READY) {
            st->poisoned = true;
            return false;
        }
        (void)nanosleep(&pause, NULL);
    }
    return false;
}

/* Plain candidates write the same output on the same stream: batched 4x for sub-ms shapes (<=5e11 FLOPs)
 * and ultra-lean 1+1 for large/frontier shapes (>5e11 FLOPs) to keep Blackwell TDP boost clocks cool. */
static float rt_lt_measure_plain(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *e,
                                 const RtSlot *a, const RtSlot *b, const RtSlot *out,
                                 const RtLtHeuristic *candidate, uint64_t deadline) {
    CudaApi *cu = &st->cu;
    RtLtKey key = e->key;
    RtLtPlainCfg pcfg;
    memset(&pcfg, 0, sizeof(pcfg));
    (void)lt_as_plain_tune_cfg(key.m, key.n, key.k, 0, (uint8_t *)&pcfg, (int64_t)sizeof(pcfg));
    int batch_reps = pcfg.batch_reps > 0 ? (int)pcfg.batch_reps : 1;
    int n_samples = pcfg.n_samples > 0 ? (int)pcfg.n_samples : 1;
    if (!rt_lt_budget_left(deadline)) return INFINITY;
    {
        cublasStatus_t status = candidate
            ? rt_lt_matmul_raw(st, bufs, e, (const void *)(uintptr_t)b->dev_ptr, a,
                               (void *)(uintptr_t)out->dev_ptr, &candidate->algo, candidate->workspace_size)
            : rt_cublas_classic_gemm(st, a, b, out, key.m, key.n, key.k, key.ta, key.tb, key.lda, key.ldb, key.ldc);
        if (status != CUBLAS_STATUS_SUCCESS) {
            if (status != (cublasStatus_t)15 /* CUBLAS_STATUS_NOT_SUPPORTED */)
                st->poisoned = true;
            return INFINITY;
        }
    }
    float samples[3];
    for (int i = 0; i < n_samples; ++i) {
        if (!rt_lt_budget_left(deadline) || !rt_lt_record_trial(st, bufs->plain_start)) return INFINITY;
        for (int r = 0; r < batch_reps; ++r) {
            cublasStatus_t status = candidate
                ? rt_lt_matmul_raw(st, bufs, e, (const void *)(uintptr_t)b->dev_ptr, a,
                                   (void *)(uintptr_t)out->dev_ptr, &candidate->algo, candidate->workspace_size)
                : rt_cublas_classic_gemm(st, a, b, out, key.m, key.n, key.k, key.ta, key.tb, key.lda, key.ldb, key.ldc);
            if (status != CUBLAS_STATUS_SUCCESS) {
                if (status != (cublasStatus_t)15 /* CUBLAS_STATUS_NOT_SUPPORTED */)
                    st->poisoned = true;
                return INFINITY;
            }
        }
        if (!rt_lt_budget_left(deadline) || !rt_lt_record_trial(st, bufs->plain_stop) ||
            !rt_lt_wait_event(st, bufs->plain_stop, deadline)) return INFINITY;
        if (cu->cuEventElapsedTime(&samples[i], bufs->plain_start, bufs->plain_stop) != CUDA_SUCCESS) {
            st->poisoned = true;
            return INFINITY;
        }
        samples[i] /= (float)batch_reps;
        if (!(samples[i] > 0.0f && isfinite(samples[i]))) return INFINITY;
    }
    return rt_lt_median_f32(samples, n_samples);
}

/* Times the remaining Lt heuristics against the current best while a whole
 * trial (cost_ns) still fits before the deadline, confirming any replacement
 * head-to-head against heuristic #0 so a cold first sample never mispicks. */
static void rt_lt_search_plain(RtState *st, RtLtStreamBufs *bufs, RtLtEntry *e, const RtSlot *a,
                               const RtSlot *b, const RtSlot *out, const RtLtHeuristic *top,
                               float *best, uint64_t cost_ns, uint64_t deadline) {
    struct RtCublasLt *lt = st->cublaslt;
    RtLtHeuristic candidates[RT_LT_PLAIN_CANDIDATES];
    int count = 0;
    if (!rt_lt_budget_left(deadline) ||
        rt_lt_heuristics(lt, e, candidates, RT_LT_PLAIN_CANDIDATES, &count) != CUBLAS_STATUS_SUCCESS) return;
    int best_idx = -1;
    float best_ms = *best;
    for (int i = 0; i < count && !st->poisoned && rt_lt_budget_left(deadline); ++i) {
        const RtLtHeuristic *cand = &candidates[i];
        if (cand->state != CUBLAS_STATUS_SUCCESS || cand->workspace_size > RT_LT_WORKSPACE_BYTES ||
            memcmp(&cand->algo, &top->algo, sizeof(top->algo)) == 0) continue;
        uint64_t now = rt_lt_monotonic_ns();
        if (!now || now + cost_ns >= deadline) break; /* Never abandon a trial mid-flight. */
        float ms = rt_lt_measure_plain(st, bufs, e, a, b, out, cand, deadline);
        if (ms < best_ms * 0.996f) {
            best_ms = ms;
            best_idx = i;
        }
    }
    if (best_idx >= 0 && !st->poisoned && rt_lt_budget_left(deadline)) {
        float re_top = rt_lt_measure_plain(st, bufs, e, a, b, out, top, deadline);
        float re_win = (!st->poisoned && rt_lt_budget_left(deadline))
            ? rt_lt_measure_plain(st, bufs, e, a, b, out, &candidates[best_idx], deadline)
            : INFINITY;
        float top_ref = isfinite(re_top) ? fminf(*best, re_top) : *best;
        if (!st->poisoned && isfinite(re_win) && re_win < top_ref * 0.996f) {
            *best = re_win;
            e->algo = candidates[best_idx].algo;
            e->workspace_size = candidates[best_idx].workspace_size;
        } else if (isfinite(re_top) && re_top < *best) {
            *best = re_top;
        }
    }
}

/* Wide or long-reuse workloads keep heuristic #0; only frequently reused
 * exact shapes earn one bounded empirical search, always including classic
 * cuBLAS. Earlier queued work drains first so it cannot eat the budget. */
static RtLtTuneResult rt_lt_tune_plain(RtState *st, RtLtStreamBufs *bufs, RtLtEntry *e,
                                       const RtSlot *a, const RtSlot *b, const RtSlot *out) {
    if (st->deterministic) return RT_LT_TUNE_SETTLED;
    struct RtCublasLt *lt = st->cublaslt;
    RtLtKey key = e->key;
    int64_t is_bw =
        (key.dtype == DT_BF16 && lt_as_sm_ge_100((const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch)) != 0) ? 1
                                                                                                                   : 0;
    int64_t pflags = is_bw | (key.tf32 ? 2 : 0) | (st->cublas.cublasGemmEx ? 4 : 0);
    RtLtPlainCfg pcfg;
    memset(&pcfg, 0, sizeof(pcfg));
    if (!lt->event_query || !lt_as_plain_tune_cfg(key.m, key.n, key.k, pflags, (uint8_t *)&pcfg, (int64_t)sizeof(pcfg)))
        return RT_LT_TUNE_SETTLED;
    bool ready;
    RtLtTuneResult events = rt_lt_plain_events(st, bufs, &ready);
    if (!ready) return events;
    uint64_t drain = rt_lt_monotonic_ns();
    if (!drain || !rt_lt_record_trial(st, bufs->plain_start)) return RT_LT_TUNE_SETTLED;
    if (!rt_lt_wait_event(st, bufs->plain_start, drain + RT_LT_PLAIN_DRAIN_NS)) return RT_LT_TUNE_RETRY;
    uint64_t start = rt_lt_monotonic_ns();
    if (!start) return RT_LT_TUNE_SETTLED;
    RtLtHeuristic top = {.algo = e->algo, .workspace_size = e->workspace_size};
    float best = rt_lt_measure_plain(st, bufs, e, a, b, out, &top, start + RT_LT_PLAIN_MAX_BUDGET_NS);
    uint64_t now = rt_lt_monotonic_ns();
    if (st->poisoned || !isfinite(best) || now <= start) return RT_LT_TUNE_RETRY;
    uint64_t cost = now - start;
    uint64_t deadline = start + (uint64_t)lt_as_plain_budget_ns((int64_t)cost);
    float classic = pcfg.skip_classic ? INFINITY : rt_lt_measure_plain(st, bufs, e, a, b, out, NULL, deadline);
    if (st->poisoned) return RT_LT_TUNE_SETTLED;
    rt_lt_search_plain(st, bufs, e, a, b, out, &top, &best, cost, deadline);
    if (!st->poisoned) e->prefer_classic = classic < best * 0.995f;
    return RT_LT_TUNE_SETTLED;
}

/* The main heuristic list may be entirely split-K. Query again at limit 0 so
 * additional captures can still use Lt after the last workspace is leased. */
static void rt_lt_cache_no_workspace(struct RtCublasLt *lt, RtLtEntry *e,
                                     const RtLtHeuristic *results, int first, int count) {
    for (int i = first; i < count; ++i) {
        if (results[i].state == CUBLAS_STATUS_SUCCESS && !results[i].workspace_size) {
            e->no_workspace_algo = results[i].algo;
            e->has_no_workspace_algo = true;
            return;
        }
    }
    RtLtHeuristic candidate;
    int n = 0;
    if (lt->heuristic(lt->handle, e->op, e->first, e->second, e->out, e->out,
                      lt->no_workspace_pref, 1, &candidate, &n) == CUBLAS_STATUS_SUCCESS &&
        n == 1 && candidate.state == CUBLAS_STATUS_SUCCESS && !candidate.workspace_size) {
        e->no_workspace_algo = candidate.algo;
        e->has_no_workspace_algo = true;
    }
}

/* Creates the matmul descriptor and the layouts of a fresh entry for key (packed defaults applied).
 * Host-only: no heuristic query and no device work. */
static cublasStatus_t rt_lt_entry_descs(struct RtCublasLt *lt, RtLtEntry *fresh, RtLtKey key,
                                        RtSlot *bias, RtSlot *aux, int64_t aux_ld) {
    RtLtDescGeom g;
    memset(&g, 0, sizeof(g));
    (void)lt_as_desc_geom((const uint8_t *)&key, (int64_t)sizeof(key), (uint8_t *)&g, (int64_t)sizeof(g));
    cudaDataType_t dt = (cudaDataType_t)g.cu_dt;
    int32_t tf1 = (int32_t)g.trans_first, tf2 = (int32_t)g.trans_second;
    uint32_t epilogue = (uint32_t)g.native_ep;
    cublasStatus_t status = lt->op_create(&fresh->op, (cublasComputeType_t)g.compute, CUDA_R_32F);
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->op_set(fresh->op, RT_LT_DESC_TRANSA, &tf1, sizeof(tf1));
    if (status == CUBLAS_STATUS_SUCCESS) status = lt->op_set(fresh->op, RT_LT_DESC_TRANSB, &tf2, sizeof(tf2));
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->op_set(fresh->op, RT_LT_DESC_EPILOGUE, &epilogue, sizeof(epilogue));
    if (status == CUBLAS_STATUS_SUCCESS && aux)
        status = lt->op_set(fresh->op, RT_LT_DESC_AUX_LD, &aux_ld, sizeof(aux_ld));
    if (status == CUBLAS_STATUS_SUCCESS) status = rt_lt_bind_aux(lt, fresh->op, bias, aux);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh->first, dt, (uint64_t)g.first_rows, (uint64_t)g.first_cols, g.first_ld);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh->second, dt, (uint64_t)g.second_rows, (uint64_t)g.second_cols, g.second_ld);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->layout_create(&fresh->out, dt, (uint64_t)g.out_rows, (uint64_t)g.out_cols, g.out_ld);
    if (status == CUBLAS_STATUS_SUCCESS && g.transpose_first)
        status = lt->layout_create(&fresh->transpose_input, dt, (uint64_t)g.tr_rows, (uint64_t)g.out_rows, key.ldb);
    return status;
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

    RtLtHeuristic candidates[RT_LT_PLAIN_CANDIDATES];
    int count = 0;
    if (status != CUBLAS_STATUS_SUCCESS) {
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "cuBLASLt descriptor setup failed: status=%d", status);
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    /* CR12-W2: plain GEMMs take the best heuristic (a few when FP32 reductions may drop some); epilogue and
     * LT_GEMM_ACC prepares query up to 64 candidates (pref16 + pref for 16-bit, pref for strict f32) and
     * autotune empirically. */
    bool wide = rt_lt_key_16bit(key);
    int requested = plain_out ? (wide && rt_gemm_fp32_reduction() ? 4 : 1) : RT_LT_PLAIN_CANDIDATES;
    status = rt_lt_heuristics(lt, &fresh, candidates, requested, &count);
    if (status == CUBLAS_STATUS_SUCCESS) {
        for (int i = 0; i < count; ++i) {
            if (candidates[i].state == CUBLAS_STATUS_SUCCESS &&
                candidates[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                bool pref_classic = false, has_ov = false;
                RtLtHeuristic ov = {0};
                int best = plain_out ? i
                    : rt_lt_select_algo(st, bufs, &fresh, a, b, c_in, candidates, i, count, &pref_classic, &ov, &has_ov);
                if (st->poisoned) break;
                fresh.det_algo = candidates[i].algo;
                fresh.det_workspace_size = candidates[i].workspace_size;
                fresh.has_det_algo = true;
                fresh.algo = has_ov ? ov.algo : candidates[best].algo;
                fresh.workspace_size = has_ov ? ov.workspace_size : candidates[best].workspace_size;
                fresh.prefer_classic = pref_classic;
                fresh.tune_done = (plain_out == NULL);
                rt_lt_cache_no_workspace(lt, &fresh, candidates, i, count);
                rt_lt_entry_destroy(lt, e);
                *e = fresh;
                return true;
            }
        }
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

/* Promotes a cold heuristic-only cuBLASLt entry to an empirically autotuned algorithm once it becomes hot
 * within RT_LT_HOT_WINDOW (hot_calls >= ALIEN_ML_LT_TUNE_MIN_HITS), during PLAN_RUN warmup,
 * on CGRAPH_BEGIN pre-capture promotion, or on explicit LT_GEMM_PREPARE. */
static bool rt_lt_maybe_tune_hot(RtState *st, const RtLtStreamBufs *bufs, RtLtEntry *hit, bool force,
                                 const RtSlot *a, const RtSlot *b, const RtSlot *c_in, RtSlot *bias, RtSlot *aux,
                                 char *errcode, char *errbuf, size_t errsz) {
    if (!hit || hit->tune_done || st->cu.is_capturing || !bufs || st->deterministic) return true;
    if (!force && rt_sym_gemm_no_stall_cache(st)) {
        hit->tune_done = true;
        return true;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle) return true;
    uint64_t tick = lt->clock + 1u;
    if (hit->used && tick >= hit->used && tick - hit->used <= RT_LT_HOT_WINDOW) {
        if (hit->hot_calls < UINT_MAX) hit->hot_calls++;
    } else {
        hit->hot_calls = 1u;
    }
    if (!force && !st->plan_warmup_dry && hit->hot_calls < rt_lt_tune_min_hits(st)) return true;
    hit->tune_done = true;
    if (rt_lt_bind_aux(lt, hit->op, bias, aux) != CUBLAS_STATUS_SUCCESS) return true;
    RtLtHeuristic candidates[RT_LT_PLAIN_CANDIDATES];
    int count = 0;
    if (rt_lt_heuristics(lt, hit, candidates, RT_LT_PLAIN_CANDIDATES, &count) != CUBLAS_STATUS_SUCCESS) return true;
    for (int i = 0; i < count; ++i) {
        if (candidates[i].state == CUBLAS_STATUS_SUCCESS &&
            candidates[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
            bool pref_classic = false, has_ov = false;
            RtLtHeuristic ov = {0};
            int best = rt_lt_select_algo(st, bufs, hit, a, b, c_in, candidates, i, count, &pref_classic, &ov, &has_ov);
            if (st->poisoned) {
                if (errcode) strcpy(errcode, "ERR_SESSION_POISONED");
                if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA synchronization failed while tuning cuBLASLt");
                return false;
            }
            hit->det_algo = candidates[i].algo;
            hit->det_workspace_size = candidates[i].workspace_size;
            hit->has_det_algo = true;
            hit->algo = has_ov ? ov.algo : candidates[best].algo;
            hit->workspace_size = has_ov ? ov.workspace_size : candidates[best].workspace_size;
            hit->prefer_classic = pref_classic;
            rt_lt_cache_no_workspace(lt, hit, candidates, i, count);
            break;
        }
    }
    return true;
}

static bool rt_lt_key_equal(RtLtKey a, RtLtKey b) {
    return lt_as_key_eq((const uint8_t *)&a, (int64_t)sizeof(a), (const uint8_t *)&b, (int64_t)sizeof(b)) != 0;
}

static RtLtEntry *rt_lt_find_entry_ht(RtLtEntry *entries, uint16_t *ht, size_t ht_bytes, int ht_mask, int count,
                                      int capacity, RtLtKey key, RtLtEntry **oldest) {
    RtLtCacheMeta meta = {(int64_t)sizeof(RtLtEntry),
                          (int64_t)offsetof(RtLtEntry, used),
                          (int64_t)offsetof(RtLtEntry, key),
                          count,
                          capacity,
                          ht_mask,
                          0,
                          0,
                          key};
    int64_t idx = lt_as_cache_lookup((const uint8_t *)entries, (int64_t)((size_t)capacity * sizeof(RtLtEntry)),
                                     (uint8_t *)ht, (int64_t)ht_bytes, (uint8_t *)&meta, (int64_t)sizeof(meta));
    if (idx < 0 || idx >= capacity) {
        *oldest = &entries[0];
        return NULL;
    }
    if (meta.is_hit) return &entries[idx];
    *oldest = &entries[idx];
    return NULL;
}

/* Find the exact descriptor or the least recently used eviction candidate.
 * The plain cache's populated prefix includes negative entries (op == NULL). */
static inline RtLtEntry *rt_lt_find_entry(RtLtEntry *entries, int count, int capacity, RtLtKey key,
                                          RtLtEntry **oldest) {
    return rt_lt_find_entry_ht(entries, NULL, 0, 0, count, capacity, key, oldest);
}

static RtLtEntry *rt_lt_cache_lookup(struct RtCublasLt *lt, RtLtKey key, RtLtEntry **oldest) {
    return rt_lt_find_entry_ht(lt->entries, lt->entries_ht, sizeof(lt->entries_ht), 511, RT_LT_CACHE_SIZE,
                               RT_LT_CACHE_SIZE, key, oldest);
}

static RtLtEntry *rt_lt_plain_lookup(struct RtCublasLt *lt, RtLtKey key, RtLtEntry **oldest) {
    return rt_lt_find_entry_ht(lt->plain_entries, lt->plain_ht, sizeof(lt->plain_ht), 1023, lt->n_plain_entries,
                               RT_LT_PLAIN_CACHE_SIZE, key, oldest);
}

static RtLtEpilogue rt_lt_parse_epilogue_ex(const char *name, int *tf32_out) {
    *tf32_out = 0;
    if (!name) return (RtLtEpilogue)0;
    int64_t r = lt_as_parse_epilogue((const uint8_t *)name, (int64_t)strlen(name));
    if (r == 0) return (RtLtEpilogue)0;
    *tf32_out = (int)((r >> 24) & 1);
    return (RtLtEpilogue)(r & 0xFFFFFF);
}

static bool rt_lt_slot_fits(const RtSlot *s, RtDtype dtype, int64_t elems) {
    /* Every slot holds the base of a CUDA allocation. Check the alignment
     * used by the heuristic preferences so it also holds on cache hits. */
    return s && s->is_cuda && s->dtype == dtype && s->numel >= elems &&
           s->dev_ptr && s->dev_ptr % 256 == 0;
}

/* Slots become reusable only after graph exec teardown and its replay drain.
 * Pops directly from the O(1) reclaimable_gids stack (zero full-table graph scans). */
static CUdeviceptr rt_lt_recycle_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || lt->live_graph_ws_total == 0) return 0;
    while (lt->n_reclaimable_gids > 0) {
        int i = lt->reclaimable_gids[lt->n_reclaimable_gids - 1];
        if (i <= 0 || i >= RT_MAX_CGRAPHS || st->cgraphs[i].in_use) {
            if (i > 0 && i < RT_MAX_CGRAPHS) {
                lt->reclaimable_queued[i] = 0;
                if (lt->reclaimable_ws_cnt[i] > 0) {
                    lt->reclaimable_graph_ws -= lt->reclaimable_ws_cnt[i];
                    if (lt->reclaimable_graph_ws < 0) lt->reclaimable_graph_ws = 0;
                    lt->reclaimable_ws_cnt[i] = 0;
                }
            }
            lt->n_reclaimable_gids--;
            continue;
        }
        CUdeviceptr found = 0;
        bool more_ws = false;
        for (int k = lt->n_graph_ws[i] - 1; k >= 0; --k) {
            if (lt->graph_ws[i][k].ws) {
                if (!found) {
                    found = lt->graph_ws[i][k].ws;
                    lt->graph_ws[i][k].ws = 0;
                    lt->live_graph_ws_total--;
                    if (lt->reclaimable_ws_cnt[i] > 0) lt->reclaimable_ws_cnt[i]--;
                    if (lt->reclaimable_graph_ws > 0) lt->reclaimable_graph_ws--;
                    lt->graph_ws_recycled++;
                    if (!lt->graph_ws[i][k].scratch) {
                        lt->graph_ws[i][k] = lt->graph_ws[i][--lt->n_graph_ws[i]];
                        memset(&lt->graph_ws[i][lt->n_graph_ws[i]], 0, sizeof(RtLtGraphWsSlot));
                        lt->total_graph_slots--;
                    }
                } else {
                    more_ws = true;
                    break;
                }
            }
        }
        if (!more_ws) {
            lt->reclaimable_queued[i] = 0;
            if (lt->reclaimable_ws_cnt[i] > 0) {
                lt->reclaimable_graph_ws -= lt->reclaimable_ws_cnt[i];
                if (lt->reclaimable_graph_ws < 0) lt->reclaimable_graph_ws = 0;
                lt->reclaimable_ws_cnt[i] = 0;
            }
            lt->n_reclaimable_gids--;
        }
        if (found) return found;
    }
    lt->reclaimable_graph_ws = 0;
    return 0;
}

static uint64_t rt_lt_graph_ws_recycled(const RtState *st) {
    return (st && st->cublaslt) ? st->cublaslt->graph_ws_recycled : 0;
}

static CUdeviceptr rt_lt_alloc_workspace(RtState *st) {
    CUdeviceptr ptr = 0;
    if (st->cu.cuMemAlloc_v2(&ptr, RT_LT_WORKSPACE_BYTES) != CUDA_SUCCESS) return 0;
    st->cuda_allocs++;
    return ptr;
}

static int rt_lt_total_graph_ws(const RtState *st) {
    const struct RtCublasLt *lt = st->cublaslt;
    return lt ? (lt->n_spare_graph_ws + lt->live_graph_ws_total) : 0;
}

/* Bank a bounded set of workspaces before capture so several graphs may be
 * captured consecutively. During capture one can only claim or recycle. */
static void rt_lt_warm_graph_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || st->cu.is_capturing || (!lt->handle && !st->cublas.cublasSetWorkspace_v2)) return;
    if (st->plan_warmup_dry) {
        if (!lt->plan_ws) lt->plan_ws = rt_lt_alloc_workspace(st);
        return;
    }
    /* O(1) steady-state fast-path: once RT_LT_GRAPH_RESERVES workspaces exist across spares + live
     * graphs and no reap is pending, skip scanning the graph table on every eager GEMM. */
    if (!lt->reap_pending && lt->n_spare_graph_ws + lt->live_graph_ws_total >= RT_LT_GRAPH_RESERVES) {
        return;
    }
    while (lt->n_spare_graph_ws < RT_LT_GRAPH_RESERVES) {
        CUdeviceptr ptr = rt_lt_recycle_workspace(st);
        if (!ptr) {
            if (lt->n_spare_graph_ws + lt->live_graph_ws_total >= RT_LT_GRAPH_RESERVES) break;
            ptr = rt_lt_alloc_workspace(st);
        }
        if (!ptr) break;
        lt->spare_graph_ws[lt->n_spare_graph_ws++] = ptr;
    }
}

static int rt_streams_capture_count(const RtState *st); /* rt_cuda_streams.h */

/* Pops one dead-graph transpose scratch >= bytes in strictly O(1) via size-bucket bitmask
 * (bucket b = floor(log2(max_sc))). On a size miss across any number of dead graphs, exits
 * immediately in O(1) with zero scan over the dead-graph pool. */
static RtLtScratch *rt_lt_pop_reclaimable_transpose(RtState *st, size_t bytes) {
    struct RtCublasLt *lt = st ? st->cublaslt : NULL;
    if (!lt || lt->tbkt.tbkt_mask == 0) return NULL;
    int64_t cg_meta = (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 32));
    for (;;) {
        int gid =
            (int)lt_as_tbkt_pick_gid((uint8_t *)&lt->tbkt, (int64_t)sizeof(lt->tbkt), (const uint8_t *)st->cgraphs,
                                     (int64_t)sizeof(st->cgraphs), (int64_t)(uint64_t)bytes, cg_meta);
        if (gid <= 0) return NULL;
        RtLtScratch *found = NULL;
        size_t rem_max = 0;
        int rem_cnt = 0;
        for (int k = lt->n_graph_ws[gid] - 1; k >= 0; --k) {
            RtLtScratch *sc = lt->graph_ws[gid][k].scratch;
            if (!sc) continue;
            if (!found && sc->bytes >= bytes) {
                found = sc;
                lt->graph_ws[gid][k].scratch = NULL;
                if (!lt->graph_ws[gid][k].ws) {
                    lt->graph_ws[gid][k] = lt->graph_ws[gid][--lt->n_graph_ws[gid]];
                    memset(&lt->graph_ws[gid][lt->n_graph_ws[gid]], 0, sizeof(RtLtGraphWsSlot));
                    lt->total_graph_slots--;
                }
            } else {
                rem_cnt++;
                if (sc->bytes > rem_max) rem_max = sc->bytes;
            }
        }
        if (rem_cnt > 0 && rem_max > 0) rt_lt_tbkt_push(lt, gid, rem_max, rem_cnt);
        if (found) return found;
    }
}

static bool rt_lt_prepare_graph_transposes(RtState *st, size_t bytes, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || bytes == 0) return true;
    if (bytes > lt->max_transpose_bytes) lt->max_transpose_bytes = bytes;
    int want = rt_streams_capture_count(st);
    if (want < 1) want = 1;
    if (want > RT_LT_MAX_GRAPH_STREAMS) want = RT_LT_MAX_GRAPH_STREAMS;
    /* Count all adequate (>= bytes) spares across the entire pool before allocating, so e.g.
     * {4 KiB, 8 KiB} spares satisfy a 1-stream 8 KiB prepare with zero new allocations. */
    int have = 0;
    for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS; ++s) {
        if (lt->spare_transpose[s].scratch && lt->spare_transpose[s].scratch->bytes >= bytes) have++;
    }
    if (have >= want) return true;
    for (int s = 0; s < RT_LT_MAX_GRAPH_STREAMS && have < want; ++s) {
        if (lt->spare_transpose[s].scratch && lt->spare_transpose[s].scratch->bytes >= bytes) continue;
        /* O(1) size-bucketed recycling from dead-graph pool (zero table scan on miss). */
        RtLtScratch *sc = rt_lt_pop_reclaimable_transpose(st, bytes);
        if (sc) {
            /* Dead graph's scratch and unclaimed spare_transpose[s] are unreferenced by any live graph. */
            rt_lt_free_scratch(st, sc->previous);
            sc->previous = NULL;
            rt_lt_free_scratch(st, lt->spare_transpose[s].scratch);
            lt->spare_transpose[s].scratch = sc;
            have++;
            continue;
        }
        if (!rt_lt_prepare_transpose(st, &lt->spare_transpose[s], bytes, errbuf, errsz)) return false;
        if (lt->spare_transpose[s].scratch && lt->spare_transpose[s].scratch->previous) {
            rt_lt_free_scratch(st, lt->spare_transpose[s].scratch->previous);
            lt->spare_transpose[s].scratch->previous = NULL;
        }
        have++;
    }
    return true;
}

/* Lazily provision spare graph workspaces (and any prepared transpose scratch)
 * right before CGRAPH_BEGIN enters capture: 1 spare for single-stream capture,
 * or 1 per live capture stream when multiple streams exist, so concurrent
 * branches in one graph each receive a disjoint private workspace and scratch
 * without bloating eager sessions beyond RT_LT_GRAPH_RESERVES (4 x 32 MiB). */
static void rt_lt_ensure_cgraph_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || st->cu.is_capturing || (!lt->handle && !st->cublas.cublasSetWorkspace_v2)) return;
    if (lt->reap_pending) rt_cublaslt_reap_retired(st);
    int want = rt_streams_capture_count(st);
    if (want < 1) want = 1;
    if (want > RT_LT_MAX_GRAPH_STREAMS) want = RT_LT_MAX_GRAPH_STREAMS;
    int max_cap = (RT_MAX_CGRAPHS - 1) * RT_LT_MAX_GRAPH_STREAMS;
    while (lt->n_spare_graph_ws < want) {
        CUdeviceptr ptr = rt_lt_recycle_workspace(st);
        if (!ptr && rt_lt_total_graph_ws(st) < max_cap)
            ptr = rt_lt_alloc_workspace(st);
        if (!ptr || lt->n_spare_graph_ws >= max_cap) break;
        lt->spare_graph_ws[lt->n_spare_graph_ws++] = ptr;
    }
    if (lt->n_spare_graph_ws > RT_LT_GRAPH_RESERVES) lt->reap_pending = true;
    if (lt->max_transpose_bytes > 0) {
        char eb[128] = {0};
        (void)rt_lt_prepare_graph_transposes(st, lt->max_transpose_bytes, eb, sizeof(eb));
    }
}

/* Computes 256-byte-aligned scratch slices for A, B, optional bias, and optional acc C_in of a forward cuBLASLt entry,
 * capping A+B+bias and C_in independently at rt_lt_tune_scratch_cap() (default 128 MiB each, matching D's cap). */
static bool rt_lt_cgraph_scratch_layout(RtLtKey key, size_t *a_bytes_out, size_t *b_bytes_out,
                                        size_t *bias_bytes_out, size_t *c_bytes_out, size_t *total_out,
                                        int64_t *a_elems_out, int64_t *b_elems_out, int64_t *c_elems_out) {
    RtLtCgScratch cs;
    memset(&cs, 0, sizeof(cs));
    if (!lt_as_cgraph_scratch_layout((const uint8_t *)&key, (int64_t)sizeof(key),
                                     (int64_t)(uint64_t)rt_lt_tune_scratch_cap(), (uint8_t *)&cs, (int64_t)sizeof(cs)))
        return false;
    *a_bytes_out = (size_t)(uint64_t)cs.a_bytes;
    *b_bytes_out = (size_t)(uint64_t)cs.b_bytes;
    *bias_bytes_out = (size_t)(uint64_t)cs.bias_bytes;
    *c_bytes_out = (size_t)(uint64_t)cs.c_bytes;
    *total_out = (size_t)(uint64_t)cs.total;
    *a_elems_out = cs.a_elems;
    *b_elems_out = cs.b_elems;
    *c_elems_out = cs.c_elems;
    return true;
}

/* Pre-tunes recently-hit untuned cuBLASLt forward entries before CUDA Graph capture begins, using
 * bounded temporary zeroed scratch buffers (<= 128 MiB A+B+bias plus <= 128 MiB C_in when acc=1) so
 * one eager warmup + CGRAPH_BEGIN captures the empirically tuned algorithm without touching live user
 * tensors. Returns false only if poisoned. */
static bool rt_cublaslt_tune_pending_for_cgraph(RtState *st) {
    if (!st || !st->is_cuda || st->cu.is_mock || st->cu.is_capturing || st->poisoned)
        return !st || !st->poisoned;
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || rt_sym_gemm_no_stall_cache(st)) return true;
    if (st->deterministic) {
        for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) {
            RtLtEntry *e = &lt->entries[i];
            if (!e->used || !e->op) continue;
            if (lt->clock < e->used || (lt->clock - e->used) >= RT_LT_HOT_WINDOW) continue;
            size_t ws = e->has_det_algo ? e->det_workspace_size : e->workspace_size;
            if (ws) {
                rt_lt_warm_graph_workspace(st);
                break;
            }
        }
        return true;
    }
    int pending[RT_LT_CACHE_SIZE];
    int n_pending = 0;
    size_t max_scratch = 0;
    for (int i = 0; i < RT_LT_CACHE_SIZE; ++i) {
        RtLtEntry *e = &lt->entries[i];
        if (!e->used || !e->op || e->tune_done) continue;
        if (lt->clock < e->used || (lt->clock - e->used) >= RT_LT_HOT_WINDOW) continue;
        if (!rt_lt_ep_forward(e->key.ep) || e->key.m <= 0 || e->key.n <= 0 || e->key.k <= 0) continue;
        uint64_t out_elems = (uint64_t)e->key.m * (uint64_t)e->key.n;
        if (out_elems > RT_LT_TUNE_MAX_FMA / (uint64_t)e->key.k ||
            out_elems * (uint64_t)e->key.k < RT_LT_TUNE_MIN_FMA)
            continue;
        size_t ab = 0, bb = 0, bib = 0, cb = 0, tot = 0;
        int64_t ae = 0, be = 0, ce = 0;
        if (!rt_lt_cgraph_scratch_layout(e->key, &ab, &bb, &bib, &cb, &tot, &ae, &be, &ce)) continue;
        pending[n_pending++] = i;
        if (tot > max_scratch) max_scratch = tot;
    }
    if (n_pending == 0 || max_scratch == 0) return true;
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
    for (int p = 0; p < n_pending && !st->poisoned; ++p) {
        RtLtEntry *e = &lt->entries[pending[p]];
        size_t ab = 0, bb = 0, bib = 0, cb = 0, tot = 0;
        int64_t ae = 0, be = 0, ce = 0;
        if (!rt_lt_cgraph_scratch_layout(e->key, &ab, &bb, &bib, &cb, &tot, &ae, &be, &ce)) continue;
        RtSlot sa = {.in_use = true, .is_cuda = true, .dtype = e->key.dtype, .dev_ptr = ab_scratch,
                     .numel = ae, .nbytes = ab, .alloc_bytes = ab};
        RtSlot sb = {.in_use = true, .is_cuda = true, .dtype = e->key.dtype, .dev_ptr = ab_scratch + ab,
                     .numel = be, .nbytes = bb, .alloc_bytes = bb};
        RtSlot sbias = {.in_use = bib > 0, .is_cuda = true, .dtype = e->key.dtype,
                        .dev_ptr = ab_scratch + ab + bb, .numel = e->key.n, .nbytes = bib, .alloc_bytes = bib};
        RtSlot sc = {.in_use = cb > 0, .is_cuda = true, .dtype = e->key.dtype,
                     .dev_ptr = ab_scratch + ab + bb + bib, .numel = ce, .nbytes = cb, .alloc_bytes = cb};
        RtSlot *pbias = bib > 0 ? &sbias : NULL;
        const RtSlot *pc_in = cb > 0 ? &sc : NULL;
        (void)rt_lt_maybe_tune_hot(st, bufs, e, true, &sa, &sb, pc_in, pbias, NULL, NULL, NULL, 0);
        if (!st->poisoned && (e->workspace_size || e->prefer_classic)) rt_lt_warm_graph_workspace(st);
    }
    if (!st->poisoned) (void)rt_cuda_sync(st);
    st->cu.cuMemFree_v2(ab_scratch);
    return !st->poisoned;
}

static RtLtGraphWsSlot *rt_lt_find_or_add_graph_slot(struct RtCublasLt *lt, int gid, CUstream cur) {
    int n = lt->n_graph_ws[gid];
    for (int k = 0; k < n; ++k) {
        if (lt->graph_ws[gid][k].stream == cur) return &lt->graph_ws[gid][k];
    }
    if (n >= RT_LT_MAX_GRAPH_STREAMS) return NULL;
    RtLtGraphWsSlot *slot = &lt->graph_ws[gid][n];
    memset(slot, 0, sizeof(*slot));
    slot->stream = cur;
    lt->n_graph_ws[gid] = n + 1;
    lt->total_graph_slots++;
    return slot;
}

/* PLAN_RUN graph launches are synchronized before the daemon accepts another
 * request. Public graphs can overlap each other, eager launches, and sibling
 * capture streams inside the same graph, so leases are keyed by (gid, stream). */
static CUdeviceptr rt_lt_claim_graph_workspace(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (st->plan_own_capture) return lt->plan_ws;
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use) return 0;
    CUstream cur = st->cu.stream;
    int n = lt->n_graph_ws[gid];
    for (int k = 0; k < n; ++k) {
        if (lt->graph_ws[gid][k].stream == cur) {
            if (lt->graph_ws[gid][k].ws) return lt->graph_ws[gid][k].ws;
            CUdeviceptr ws = lt->n_spare_graph_ws > 0 ? lt->spare_graph_ws[--lt->n_spare_graph_ws]
                                                      : rt_lt_recycle_workspace(st);
            if (ws) {
                lt->graph_ws[gid][k].ws = ws;
                lt->live_graph_ws_total++;
            }
            return ws;
        }
    }
    if (n >= RT_LT_MAX_GRAPH_STREAMS) return 0;
    /* Take an already-provisioned spare in O(1); only scan dead graphs when spares are empty. */
    CUdeviceptr ws = lt->n_spare_graph_ws > 0 ? lt->spare_graph_ws[--lt->n_spare_graph_ws]
                                              : rt_lt_recycle_workspace(st);
    if (!ws) return 0;
    RtLtGraphWsSlot *slot = rt_lt_find_or_add_graph_slot(lt, gid, cur);
    if (!slot) return 0;
    slot->ws = ws;
    lt->live_graph_ws_total++;
    return ws;
}

/* The classic fallback may share a lease with preceding Lt nodes on this graph. */
static CUdeviceptr rt_cublaslt_classic_graph_workspace(RtState *st) {
    _Static_assert(RT_LT_WORKSPACE_BYTES >= RT_CUBLAS_WORKSPACE_BYTES, "classic workspace fits Lt lease");
    if (!st->cublaslt || !st->cublas.cublasSetWorkspace_v2 ||
        !rt_cublas_stream_workspace(&st->cublas, st->cu.stream)) return 0;
    return rt_lt_claim_graph_workspace(st);
}

/* Lease transpose scratch independently of eager work AND per (gid, capture_stream)
 * so concurrent capture branches in one graph never alias transpose buffers. Larger
 * generations may join the lease, while captured transforms keep their original address. */
static RtLtScratch *rt_lt_claim_graph_transpose(RtState *st, size_t bytes) {
    struct RtCublasLt *lt = st->cublaslt;
    if (st->plan_own_capture) {
        RtLtScratch *p = lt->plan_transpose.scratch;
        return (p && p->bytes >= bytes) ? p : NULL;
    }
    int gid = st->cu.capturing_gid;
    if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use) return NULL;
    CUstream cur = st->cu.stream;
    for (int k = 0; k < lt->n_graph_ws[gid]; ++k) {
        if (lt->graph_ws[gid][k].stream == cur &&
            lt->graph_ws[gid][k].scratch && lt->graph_ws[gid][k].scratch->bytes >= bytes) {
            return lt->graph_ws[gid][k].scratch;
        }
    }
    RtLtScratch *fresh = NULL;
    for (int k = 0; k < RT_LT_MAX_GRAPH_STREAMS; ++k) {
        if (lt->spare_transpose[k].scratch && lt->spare_transpose[k].scratch->bytes >= bytes) {
            fresh = lt->spare_transpose[k].scratch;
            lt->spare_transpose[k].scratch = NULL;
            break;
        }
    }
    if (!fresh) fresh = rt_lt_pop_reclaimable_transpose(st, bytes);
    if (!fresh || fresh->bytes < bytes) return NULL;
    RtLtGraphWsSlot *slot = rt_lt_find_or_add_graph_slot(lt, gid, cur);
    if (!slot) {
        /* Return unclaimed scratch to spare pool if adding slot failed. */
        bool parked = false;
        for (int k = 0; k < RT_LT_MAX_GRAPH_STREAMS; ++k) {
            if (!lt->spare_transpose[k].scratch) {
                lt->spare_transpose[k].scratch = fresh;
                parked = true;
                break;
            }
        }
        if (!parked) rt_lt_free_scratch(st, fresh);
        return NULL;
    }
    RtLtScratch *held = slot->scratch;
    RtLtScratch *last = fresh;
    while (last->previous) last = last->previous;
    last->previous = held;
    slot->scratch = fresh;
    return fresh;
}

/* Use private storage for all captured Lt matmuls (including plan epilogues),
 * not the eager stream's workspace. Public graphs can replay on other streams. */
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

/* Dispatch a prepared plain GEMM. Failure must not trigger a second launch. */
static int rt_lt_run_plain(RtState *st, const RtLtStreamBufs *eager, const RtLtEntry *hit,
                           const RtSlot *a, const RtSlot *b, RtSlot *d,
                           char *errbuf, size_t errsz) {
    const RtLtAlgo *run_algo = (st->deterministic && hit->has_det_algo) ? &hit->det_algo : &hit->algo;
    size_t run_ws = (st->deterministic && hit->has_det_algo) ? hit->det_workspace_size : hit->workspace_size;
    cublasStatus_t status = rt_lt_matmul(st, eager, hit, (const void *)(uintptr_t)b->dev_ptr, a,
                                         (void *)(uintptr_t)d->dev_ptr, run_algo, run_ws);
    if (status != CUBLAS_STATUS_SUCCESS) {
        if (errbuf && errsz) snprintf(errbuf, errsz, "cublasLtMatmul failed: status=%d", status);
        rt_cgraph_mark_failed(st);
        return -1;
    }
    st->cublas_calls++;
    return 1;
}

/* CR11-W1: zero-stall route of plain GEMMs (rt_cublas_gemm via rt_cublaslt_gemm, spans already validated).
 * ALIEN_ML_SYM_GEMM=1 runs every f32 / bf16 / f16 GEMM on the symbolic kernels; auto only the shapes the
 * plain cuBLASLt cache has not prepared (a cold shape would otherwise query the heuristic, or fall back to
 * classic cuBLAS, on the dispatch path). Returns 1 when it ran, -1 on a launch error, 0 otherwise. */
static int rt_lt_sym_plain(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c, int m, int n, int k,
                           bool ta, bool tb, int lda, int ldb, int ldc, char *errbuf, size_t errsz) {
    RtSymMode mode = rt_sym_gemm_mode();
    struct RtCublasLt *lt = st->cublaslt;
    if (mode == RT_SYM_MODE_OFF || !lt || st->cu.is_mock || !a || !b || !c || !a->is_cuda || !b->is_cuda ||
        !c->is_cuda || a->dtype != b->dtype || a->dtype != c->dtype)
        return 0;
    if (mode == RT_SYM_MODE_AUTO && lt->handle && lt->plain_enabled) {
        RtLtKey key = {.m = m, .n = n, .k = k, .ta = ta, .tb = tb, .lda = lda, .ldb = ldb,
                       .ldc = ldc, .dtype = a->dtype, .ep = RT_LT_NONE};
        RtLtEntry *oldest = NULL;
        RtLtEntry *hit = rt_lt_plain_lookup(lt, key, &oldest);
        if (hit && hit->op) return 0;
    }
    RtSymLaunch l;
    if (!rt_sym_gemm_ensure(st, &lt->sym) ||
        !rt_sym_gemm_plan(&lt->sym, a->dtype, m, n, k, ta, tb, lda, ldb, ldc, 0, &l))
        return 0;
    if (mode == RT_SYM_MODE_AUTO) lt->sym.lt_cache_misses++;
    char ec[64];
    int rc = rt_sym_gemm_launch(st, &lt->sym, &l, a->dev_ptr, b->dev_ptr, 0, c->dev_ptr, m, n, k, ec, errbuf, errsz);
    if (rc > 0) lt->sym.plain_hits++;
    return rc;
}

/* rt_cublas_gemm validates spans and aliases before calling this optional
 * route. A cold capture or unsupported shape may use the classic cuBLAS path;
 * never fall back after attempting a launch. */
static int rt_cublaslt_gemm(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c,
                           int m, int n, int k, bool ta, bool tb, int lda, int ldb, int ldc,
                           char *errbuf, size_t errsz) {
    int tf32 = (st->tf32 && a && a->dtype == DT_F32) ? 1 : 0;
    if (!tf32) {
        int sym = rt_lt_sym_plain(st, a, b, c, m, n, k, ta, tb, lda, ldb, ldc, errbuf, errsz);
        if (sym != 0) return sym;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || !lt->plain_enabled || st->cu.is_mock ||
        !rt_lt_slot_fits(a, a->dtype, 0) || !rt_lt_slot_fits(b, a->dtype, 0) ||
        !rt_lt_slot_fits(c, a->dtype, 0)) return 0;
    RtLtKey key = {.m = m, .n = n, .k = k, .ta = ta, .tb = tb, .lda = lda, .ldb = ldb,
                   .ldc = ldc, .dtype = a->dtype, .ep = RT_LT_NONE, .tf32 = tf32};
    RtLtEntry *oldest = NULL;
    RtLtEntry *hit = rt_lt_plain_lookup(lt, key, &oldest);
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
    uint64_t last = hit->used;
    hit->used = tick;
    if (!hit->op) return 0;

    RtLtStreamBufs *bufs = NULL;
    bool pref_classic = !st->deterministic && hit->prefer_classic;
    size_t run_ws = (st->deterministic && hit->has_det_algo) ? hit->det_workspace_size : hit->workspace_size;
    if (!st->cu.is_capturing) {
        /* Repeated sweeps with dozens of distinct shapes are not hot reuse.
         * Promote to empirical autotuning once hit reaches rt_lt_tune_min_hits(st) (default 2). */
        if (!hit->tune_done && !st->deterministic)
            hit->hot_calls = last && tick - last <= RT_LT_PLAIN_HOT_WINDOW ? hit->hot_calls + 1 : 1;
        bool tune = !st->deterministic && !hit->tune_done && hit->hot_calls >= rt_lt_tune_min_hits(st) && !rt_sym_gemm_no_stall_cache(st);
        if (tune || (!pref_classic && run_ws)) {
            char details[256];
            bufs = rt_lt_stream_bufs(st, details, sizeof(details));
            if (!bufs) return 0;
        }
        if (tune) {
            RtLtTuneResult r = rt_lt_tune_plain(st, bufs, hit, a, b, c);
            hit->tune_done = r == RT_LT_TUNE_SETTLED ||
                             (r == RT_LT_TUNE_RETRY && ++hit->tune_tries >= RT_LT_PLAIN_TUNE_TRIES);
            if (st->poisoned) {
                if (errbuf && errsz) snprintf(errbuf, errsz, "CUDA fault while timing cuBLASLt candidates");
                return -1;
            }
            pref_classic = !st->deterministic && hit->prefer_classic;
        }
        if (pref_classic) return 0;
    } else if (pref_classic && rt_cublaslt_classic_graph_workspace(st)) {
        return 0;
    }
    return rt_lt_run_plain(st, bufs, hit, a, b, c, errbuf, errsz);
}

/* CR9-W2: Single-pass fused sm_80 mma.sync.m16n8k16 BF16/FP16 GEMM + bias + SiLU PTX kernel.
 * CTA tile 64x64x32, 4 warps (128 threads, 2x2 warp grid, 32x32 per warp = 2x4 m16n8k16 tiles),
 * double-buffered 16 KB XOR-swizzled shared memory with 16-byte cp.async.cg.shared.global and
 * ldmatrix.x4. Zero stack frame, zero spills across sm_80/86/90/100. */
/* Pure-Alien PTX emitted into build-time overlay rt_cublaslt_silu_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_cublaslt_silu.aln). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cublaslt_silu_ptx.h"
#endif

static bool rt_lt_silu_gemm_plan(RtLtKey key, RtLtSiluPlan *out) {
    const char *env = getenv("ALIEN_ML_FUSED_SILU_GEMM");
    int64_t f2 = (env && strcmp(env, "2") == 0) ? 1 : 0;
    RtLtSiluPlan sp;
    memset(&sp, 0, sizeof(sp));
    bool ok =
        lt_as_silu_plan((const uint8_t *)&key, (int64_t)sizeof(key), f2, (uint8_t *)&sp, (int64_t)sizeof(sp)) != 0;
    if (out) *out = sp;
    return ok;
}

/* Lazy-load the fused sm_80 GEMM+bias+SiLU PTX module outside CUDA Graph capture. */
static bool rt_lt_silu_gemm_ensure(RtState *st) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt) return false;
    if (lt->silu_gemm_state != 0) return lt->silu_gemm_state == 1;
    const char *env = getenv("ALIEN_ML_FUSED_SILU_GEMM");
    if (env && strcmp(env, "0") == 0) {
        lt->silu_gemm_state = -1;
        return false;
    }
    if (st->cu.is_capturing || !st->cu.cuModuleLoadDataEx || !st->cu.cuModuleGetFunction) return false;
    if (st->cu.cuDeviceGetAttribute) {
        int major = 0;
        if (st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) == CUDA_SUCCESS && major < 8) {
            lt->silu_gemm_state = -1;
            return false;
        }
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    lt->silu_gemm_state = -1;
    return false;
#else
    CUmodule mod = NULL;
    if (st->cu.cuModuleLoadDataEx(&mod, RT_CR9_SILU_GEMM_PTX, 0, NULL, NULL) != CUDA_SUCCESS || !mod) {
        lt->silu_gemm_state = -1;
        return false;
    }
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
            lt->silu_gemm_state = -1;
            return false;
        }
    }
    lt->silu_gemm_mod = mod;
    lt->silu_gemm_state = 1;
    return true;
#endif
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
        strcpy(errcode, "ERR_CUDA");
        snprintf(errbuf, errsz, "fused silu_bias mma kernel launch failed: CUDA status=%d", r);
        rt_cgraph_mark_failed(st);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* CR11-W1 begin: zero-stall routes (symbolic GEMM kernels and bucketed cuBLASLt algorithm reuse). */

/* Ceil(log2(m)): the M bucket of the no-stall algorithm cache. */
static inline int rt_lt_m_bucket(int m) {
    return (int)lt_as_m_bucket((int64_t)m);
}

/* Symbolic-kernel epilogue flags of key; false for GELU, the aux / bgrad epilogues and _tf32. */
static bool rt_lt_sym_flags(RtLtKey key, uint32_t *flags) {
    if (key.tf32) return false;
    int64_t ei = lt_as_ep_info((int64_t)key.ep);
    if (((ei >> 20) & 1) == 0) return false;
    *flags = (uint32_t)((ei >> 24) & 255);
    return true;
}

/* The prepared epilogue entry with key's N, K, transposes, dtype, epilogue and B / D layouts whose M bucket
 * is nearest to key's (same bucket first, then larger buckets before smaller ones), or NULL. */
static RtLtEntry *rt_lt_bucket_sibling(struct RtCublasLt *lt, RtLtKey key) {
    RtLtSibMeta meta = {(int64_t)sizeof(RtLtEntry),
                        (int64_t)offsetof(RtLtEntry, used),
                        (int64_t)offsetof(RtLtEntry, key),
                        (int64_t)offsetof(RtLtEntry, op),
                        (int64_t)offsetof(RtLtEntry, transpose_input),
                        RT_LT_CACHE_SIZE,
                        -1,
                        0,
                        key};
    int64_t idx = lt_as_bucket_sibling((const uint8_t *)lt->entries, (int64_t)sizeof(lt->entries), (uint8_t *)&meta,
                                       (int64_t)sizeof(meta));
    return (idx >= 0 && idx < RT_LT_CACHE_SIZE) ? &lt->entries[idx] : NULL;
}

/* ALIEN_ML_LT_NO_STALL_CACHE: builds the cache entry of a cold key from a bucket sibling's algorithm,
 * validated by cublasLtMatmulAlgoCheck: host-only descriptor work, no heuristic, no tuning, no new
 * kernel. True when the entry now exists (the cuBLASLt path then hits it). */
static bool rt_lt_bucket_build(RtState *st, RtLtKey key, RtSlot *bias) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || !lt->algo_check || st->cu.is_capturing || st->deterministic || !rt_lt_ep_forward(key.ep)) return false;
    key = rt_lt_packed_defaults(key);
    RtLtEntry *sib = rt_lt_bucket_sibling(lt, key);
    if (!sib) return false;
    sib->used = ++lt->clock; /* keep the sibling out of the eviction choice below */
    RtLtAlgo algo = sib->algo, no_ws = sib->no_workspace_algo;
    bool has_no_ws = sib->has_no_workspace_algo;
    RtLtEntry fresh = {.key = key};
    RtLtHeuristic res;
    memset(&res, 0, sizeof(res));
    cublasStatus_t status = rt_lt_entry_descs(lt, &fresh, key, bias, NULL, 0);
    if (status == CUBLAS_STATUS_SUCCESS)
        status = lt->algo_check(lt->handle, fresh.op, fresh.first, fresh.second, fresh.out, fresh.out, &algo, &res);
    if (status != CUBLAS_STATUS_SUCCESS || res.state != CUBLAS_STATUS_SUCCESS ||
        res.workspace_size > RT_LT_WORKSPACE_BYTES) {
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    fresh.algo = algo;
    fresh.workspace_size = res.workspace_size;
    if (has_no_ws) {
        RtLtHeuristic r0;
        memset(&r0, 0, sizeof(r0));
        if (lt->algo_check(lt->handle, fresh.op, fresh.first, fresh.second, fresh.out, fresh.out, &no_ws, &r0) ==
                CUBLAS_STATUS_SUCCESS && r0.state == CUBLAS_STATUS_SUCCESS && r0.workspace_size == 0) {
            fresh.no_workspace_algo = no_ws;
            fresh.has_no_workspace_algo = true;
        }
    }
    fresh.tune_done = true;
    RtLtEntry *oldest = NULL;
    (void)rt_lt_cache_lookup(lt, key, &oldest);
    rt_lt_entry_destroy(lt, oldest);
    *oldest = fresh;
    oldest->used = ++lt->clock;
    return true;
}

/* CR15-W3 begin: default-on cold dynamic-M bucket representatives (see RtLtFamily). */

/* ALIEN_ML_LT_COLD_BUCKETS: unset / 1 serves unseen eager forward shapes from their family's bucket
 * representatives; 0 / false / off (case-insensitive) restores per-shape synchronous heuristic queries. */
static bool rt_lt_cold_buckets_enabled(void) {
    const char *e = getenv("ALIEN_ML_LT_COLD_BUCKETS");
    return !(e && lt_as_cold_buckets_off((const uint8_t *)e, (int64_t)strlen(e)) != 0);
}

/* The family slot of key, created (evicting the least recently used slot) when absent. */
static RtLtFamily *rt_lt_family_get(struct RtCublasLt *lt, RtLtKey key) {
    RtLtSibMeta meta = {(int64_t)sizeof(RtLtFamily),
                        (int64_t)offsetof(RtLtFamily, used),
                        (int64_t)offsetof(RtLtFamily, key),
                        0,
                        0,
                        RT_LT_FAM_CACHE,
                        0,
                        0,
                        key};
    int64_t idx =
        lt_as_family_find((const uint8_t *)lt->fam, (int64_t)sizeof(lt->fam), (uint8_t *)&meta, (int64_t)sizeof(meta));
    RtLtFamily *f = &lt->fam[(idx >= 0 && idx < RT_LT_FAM_CACHE) ? idx : 0];
    if (!meta.rsv) {
        memset(f, 0, sizeof(*f));
        f->key = key;
    }
    f->used = ++lt->fam_clock;
    return f;
}

/* Queries heuristic #0 of every not yet queried representative M = 2^b with temporary host-only descriptors.
 * Returns the bucket bits that gained an algorithm. */
static uint32_t rt_lt_family_fill(struct RtCublasLt *lt, RtLtFamily *f, RtLtKey key, RtSlot *bias) {
    uint32_t got = 0;
    int req = rt_lt_key_16bit(key) && rt_gemm_fp32_reduction() ? 4 : 1;
    for (int b = 0; b < RT_LT_FAM_BUCKETS; ++b) {
        uint32_t bit = UINT32_C(1) << b;
        if (f->tried & bit) continue;
        f->tried |= bit;
        RtLtKey rk = key;
        rk.m = 1 << b;
        rk.lda = key.ta ? rk.m : key.k;
        RtLtEntry tmp = {.key = rk};
        RtLtHeuristic h[4];
        int count = 0;
        memset(h, 0, sizeof(h));
        if (rt_lt_entry_descs(lt, &tmp, rk, bias, NULL, 0) == CUBLAS_STATUS_SUCCESS &&
            rt_lt_heuristics(lt, &tmp, h, req, &count) == CUBLAS_STATUS_SUCCESS) {
            for (int i = 0; i < count && i < 4; ++i) {
                if (h[i].state == CUBLAS_STATUS_SUCCESS && h[i].workspace_size <= RT_LT_WORKSPACE_BYTES) {
                    f->algo[b] = h[i].algo;
                    f->have |= bit;
                    f->warmed &= ~bit;
                    got |= bit;
                    break;
                }
            }
        }
        rt_lt_entry_destroy(lt, &tmp);
    }
    return got;
}

/* True when algo is valid for e's descriptors within the workspace cap; *ws receives its workspace size. */
static bool rt_lt_algo_fits(struct RtCublasLt *lt, const RtLtEntry *e, const RtLtAlgo *algo, size_t *ws) {
    RtLtHeuristic res;
    memset(&res, 0, sizeof(res));
    if (lt->algo_check(lt->handle, e->op, e->first, e->second, e->out, e->out, algo, &res) != CUBLAS_STATUS_SUCCESS ||
        res.state != CUBLAS_STATUS_SUCCESS || res.workspace_size > RT_LT_WORKSPACE_BYTES)
        return false;
    *ws = res.workspace_size;
    return true;
}

/* Builds cache slot e for key from the nearest representative cublasLtMatmulAlgoCheck accepts (same bucket,
 * then larger before smaller), plus a workspace-free representative for capture. Host-only; false on no match. */
static bool rt_lt_family_derive(struct RtCublasLt *lt, const RtLtFamily *f, RtLtEntry *e, RtLtKey key, RtSlot *bias) {
    int bm = rt_lt_m_bucket(key.m);
    if (bm >= RT_LT_FAM_BUCKETS) bm = RT_LT_FAM_BUCKETS - 1;
    RtLtEntry fresh = {.key = key};
    bool found = false;
    if (rt_lt_entry_descs(lt, &fresh, key, bias, NULL, 0) == CUBLAS_STATUS_SUCCESS) {
        for (int d = 0; d < RT_LT_FAM_BUCKETS && !found; ++d) {
            for (int s = 0; s < 2 && !found; ++s) {
                int b = s ? bm - d : bm + d;
                if ((s && d == 0) || b < 0 || b >= RT_LT_FAM_BUCKETS || !(f->have & (UINT32_C(1) << b))) continue;
                found = rt_lt_algo_fits(lt, &fresh, &f->algo[b], &fresh.workspace_size);
                if (found) fresh.algo = f->algo[b];
            }
        }
    }
    for (int b = 0; found && fresh.workspace_size && b < RT_LT_FAM_BUCKETS && !fresh.has_no_workspace_algo; ++b) {
        size_t ws = 1;
        if ((f->have & (UINT32_C(1) << b)) && rt_lt_algo_fits(lt, &fresh, &f->algo[b], &ws) && ws == 0) {
            fresh.no_workspace_algo = f->algo[b];
            fresh.has_no_workspace_algo = true;
        }
    }
    if (!found) {
        rt_lt_entry_destroy(lt, &fresh);
        return false;
    }
    fresh.hot_calls = 1;
    rt_lt_entry_destroy(lt, e);
    *e = fresh;
    return true;
}

/* First-launches each distinct representative gained by a fill on the current operands, so lazy kernel
 * loading happens on this already synchronous call, not on a later unseen M. When M * N * K exceeds
 * RT_LT_FAM_WARM_MAX_FMA, temporary descriptors sized to M_warm = min(M, max(1, MAX_FMA / (N * K))) rows
 * of the same buffers keep warming within both the buffer bounds and the FMA budget. D is overwritten by
 * the real GEMM afterwards (beta = 0, forward epilogue, no C input). Not counted as cuBLAS calls. */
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
    void *out = (void *)(uintptr_t)d->dev_ptr;
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    for (int i = 0; i < RT_LT_FAM_BUCKETS; ++i) {
        uint32_t bit = UINT32_C(1) << i;
        if (!(pending & bit)) continue;
        bool dup = memcmp(&f->algo[i], &e->algo, sizeof(e->algo)) == 0;
        for (int j = 0; j < RT_LT_FAM_BUCKETS && !dup; ++j)
            dup = (f->warmed & (UINT32_C(1) << j)) && memcmp(&f->algo[j], &f->algo[i], sizeof(f->algo[i])) == 0;
        if (dup) {
            f->warmed |= bit;
            continue;
        }
        size_t ws = 0;
        if (!rt_lt_algo_fits(lt, warm_e, &f->algo[i], &ws)) {
            f->warmed |= bit;
            continue;
        }
        if (rt_lt_matmul_ex(st, bufs, warm_e, first, a, out, out, 0.0f, &f->algo[i], ws) != CUBLAS_STATUS_SUCCESS) {
            /* Drop the failing bucket permanently (keep its tried bit set to prevent infinite retry stalls),
             * and allow strictly later unattempted buckets to be retried on a subsequent shape. */
            uint32_t rem = pending & (~UINT32_C(0) << i);
            uint32_t rem_after = (i + 1 < RT_LT_FAM_BUCKETS) ? (pending & (~UINT32_C(0) << (i + 1))) : 0u;
            f->have &= ~rem;
            f->warmed &= ~rem;
            f->tried &= ~rem_after;
            break;
        }
        f->warmed |= bit;
    }
    if (warm_e == &tmp) rt_lt_entry_destroy(lt, &tmp);
}

/* Cold path of an unseen eager forward shape in the default mode (no symbolic route, no no-stall cache, no
 * immediate tuning, outside capture): the first shape of a family fills its representatives (one counted
 * synchronous stall) and first-launches them; every later unseen M derives its entry host-only (a bucket hit).
 * The derived entry stays heuristic-grade, so RT_LT_HOT_WINDOW still autotunes it once it turns hot.
 * Returns the new cache entry, or NULL to take the heuristic path. */
static RtLtEntry *rt_lt_cold_bucket_entry(RtState *st, const RtLtStreamBufs *bufs, RtLtKey key, RtSlot *a, RtSlot *b,
                                         RtSlot *d, RtSlot *bias) {
    struct RtCublasLt *lt = st->cublaslt;
    if (!lt || !lt->handle || !lt->algo_check || !bufs || st->cu.is_capturing || st->deterministic || key.acc ||
        !rt_lt_ep_forward(key.ep) || rt_sym_gemm_no_stall_cache(st) || !rt_lt_cold_buckets_enabled())
        return NULL;
    uint64_t t0 = rt_sym_now_ns();
    key = rt_lt_packed_defaults(key);
    RtLtFamily *f = rt_lt_family_get(lt, key);
    uint32_t all = (UINT32_C(1) << RT_LT_FAM_BUCKETS) - 1u;
    bool filled = (f->tried & all) != all;
    if (filled) (void)rt_lt_family_fill(lt, f, key, bias);
    RtLtEntry *slot = NULL;
    if (rt_lt_cache_lookup(lt, key, &slot) || !slot || !f->have || !rt_lt_family_derive(lt, f, slot, key, bias))
        return NULL;
    slot->used = ++lt->clock;
    uint32_t pending = f->have & ~f->warmed;
    if (pending) rt_lt_family_warm(st, bufs, f, pending, slot, a, b, d, bias);
    lt->sym.lt_cache_misses++;
    if (filled || pending)
        rt_sym_gemm_note_stall(&lt->sym, t0);
    else
        lt->sym.lt_bucket_hits++;
    return slot;
}
/* CR15-W3 end */

/* Zero-stall route of rt_cublaslt_exec (key validated and completed). ALIEN_ML_SYM_GEMM=1 runs every
 * eligible shape on the symbolic kernels; auto, and ALIEN_ML_LT_NO_STALL_CACHE alone, keep warm cuBLASLt
 * shapes (a cache hit, loaded fused SiLU kernels, or a bucket sibling build) on cuBLASLt and send cold ones
 * to the symbolic kernels (auto) or a heuristic-only preparation (no-stall cache alone). An explicit
 * LT_GEMM_PREPARE still prepares cuBLASLt in those modes. Returns 1 when the symbolic kernel ran (with
 * prepare: is resident), -1 on a launch error, 0 when the cuBLASLt path must run. */
static int rt_lt_sym_route(RtState *st, RtLtKey key, bool prepare, RtSlot *a, RtSlot *b, RtSlot *d, RtSlot *bias,
                           bool *launched, char *errcode, char *errbuf, size_t errsz) {
    RtSymMode mode = rt_sym_gemm_mode();
    uint32_t flags = 0;
    bool sym_ok = !key.acc && mode != RT_SYM_MODE_OFF && rt_lt_sym_flags(key, &flags);
    bool bucket = rt_sym_gemm_no_stall_cache(st) && rt_lt_ep_forward(key.ep);
    if (!sym_ok && !bucket) return 0;
    if (!st->cublaslt) {
        char eb[256];
        if (st->cu.is_capturing) return 0;
        (void)rt_cublaslt_init(st, eb, sizeof(eb));
        if (!st->cublaslt) return 0;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (!(sym_ok && mode == RT_SYM_MODE_ON)) {
        RtLtEntry *oldest = NULL;
        /* The fused SiLU mma kernels count as warm once loaded; while untested only the no-stall cache alone
         * (no symbolic mode) lets them load as before, auto never loads a module on a dispatch. */
        bool silu = rt_lt_silu_gemm_plan(key, NULL);
        RtLtEntry *no_stall_hit = rt_lt_cache_lookup(lt, key, &oldest);
        if (prepare || (no_stall_hit && (!st->deterministic || no_stall_hit->has_det_algo)) ||
            (!st->deterministic && silu && (lt->silu_gemm_state == 1 || (!sym_ok && lt->silu_gemm_state == 0))))
            return 0;
        if (bucket && rt_lt_bucket_build(st, key, bias)) {
            lt->sym.lt_cache_misses++;
            lt->sym.lt_bucket_hits++;
            return 0;
        }
        if (!sym_ok) return 0;
    }
    RtSymLaunch l;
    if (!rt_sym_gemm_ensure(st, &lt->sym) ||
        !rt_sym_gemm_plan(&lt->sym, key.dtype, key.m, key.n, key.k, key.ta != 0, key.tb != 0, key.lda, key.ldb,
                          key.ldc, flags, &l))
        return 0;
    if (prepare) return 1;
    if (mode == RT_SYM_MODE_AUTO) lt->sym.lt_cache_misses++;
    if (launched) *launched = true;
    return rt_sym_gemm_launch(st, &lt->sym, &l, a->dev_ptr, b->dev_ptr, bias ? bias->dev_ptr : 0, d->dev_ptr,
                              key.m, key.n, key.k, errcode, errbuf, errsz);
}

/* LT_SYM_STATS <h> [reset]: writes the RT_SYM_STATS_N i64 telemetry values (rt_sym_gemm_stats) into the
 * existing i64 tensor h (CPU or CUDA, outside capture), optionally zeroing the counters afterwards.
 * LT_SYM_PREPARE: loads the symbolic GEMM module now (CUDA only). */
static int rt_lt_sym_verb(RtState *st, const char *verb, char **toks, int ntoks,
                          char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (strcmp(verb, "LT_SYM_PREPARE") == 0) {
        if (ntoks != 3 || !st->is_cuda || !lt || !rt_sym_gemm_ensure(st, &lt->sym)) { rt_op_errf(errcode, errbuf, errsz, ntoks != 3 ? "ERR_PARSE" : "ERR_UNSUPPORTED", "LT_SYM_PREPARE: symbolic GEMM kernels unavailable (needs CUDA sm_80+, outside capture)"); return -1; }
        return 1;
    }
    uint64_t h = 0;
    int reset = 0;
    if ((ntoks != 4 && ntoks != 5) || !rt_parse_u64(toks[3], &h) ||
        (ntoks == 5 && (!rt_parse_int(toks[4], &reset) || (reset & ~1)))) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "LT_SYM_STATS expects <i64 handle> [0|1]"); return -1;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    int64_t v[RT_SYM_STATS_N];
    rt_sym_gemm_stats(lt ? &lt->sym : NULL, v);
    bool ok = s && s->dtype == DT_I64 && s->numel >= RT_SYM_STATS_N;
    if (ok && s->is_cuda)
        ok = !st->cu.is_capturing && st->cu.cuMemcpyHtoD_v2 && st->cu.cuMemcpyHtoD_v2(s->dev_ptr, v, sizeof(v)) == CUDA_SUCCESS;
    else if (ok)
        ok = s->host_ptr != NULL && memcpy(s->host_ptr, v, sizeof(v)) != NULL;
    if (!ok) {
        strcpy(errcode, "ERR_INVALID_ARG");
        snprintf(errbuf, errsz, "LT_SYM_STATS needs a live i64 tensor of at least %d elements (not during capture)",
                 RT_SYM_STATS_N);
        return -1;
    }
    if (reset && lt) rt_sym_gemm_stats_reset(&lt->sym);
    return 1;
}
/* CR11-W1 end */

/* Byte-range overlap check on GPU device pointers (fail-closed on overflow). */
static inline bool rt_lt_dev_overlap(CUdeviceptr p0, uint64_t n0, CUdeviceptr p1, uint64_t n1) {
    return lt_as_dev_overlap((int64_t)(uint64_t)p0, (int64_t)n0, (int64_t)(uint64_t)p1, (int64_t)n1) != 0;
}

/* Syntax-only parser for "<handle>" or "<handle>+<elem_off>" (element offset >= 0; "0+<off>" rejected). */
static bool rt_lt_parse_handle_off(const char *tok, uint64_t *h_out, int64_t *off_out, bool *has_off_out) {
    if (!tok) return false;
    RtLtHandleOff ho;
    memset(&ho, 0, sizeof(ho));
    if (!lt_as_parse_handle_off((const uint8_t *)tok, (int64_t)strlen(tok), (uint8_t *)&ho, (int64_t)sizeof(ho)))
        return false;
    *h_out = (uint64_t)ho.handle;
    *off_out = ho.off;
    *has_off_out = ho.has_off != 0;
    return true;
}

/* Resolves a parsed (handle, elem_off) into a validated stack RtSlot view (byte offset must keep 256-byte
 * alignment checked downstream by rt_lt_slot_fits). When !has_off and h is missing, sets *ptr_out = NULL
 * and returns true so existing wire error codes (ERR_INVALID_ARG / ERR_STALE_HANDLE) are preserved. */
static bool rt_lt_resolve_slot_view(RtState *st, uint64_t h, int64_t off, bool has_off, bool allow_zero,
                                    RtSlot *view_out, RtSlot **ptr_out, char *errcode, char *errbuf, size_t errsz) {
    if (allow_zero && h == 0 && !has_off) {
        *ptr_out = NULL;
        return true;
    }
    RtSlot *s = rt_lookup_handle(st, h);
    if (!s) {
        if (has_off) return rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "cuBLASLt view references stale or unknown handle");
        *ptr_out = NULL;
        return true;
    }
    if (off == 0) {
        *ptr_out = s;
        return true;
    }
    RtLtSlotDesc sd;
    rt_lt_pack_slot(s, &sd);
    RtLtViewOut vo;
    memset(&vo, 0, sizeof(vo));
    int64_t rc =
        lt_as_resolve_view_off((const uint8_t *)&sd, (int64_t)sizeof(sd), off, (uint8_t *)&vo, (int64_t)sizeof(vo));
    if (rc != 0) {
        const char *msg = rc == -2   ? "cuBLASLt slot +off byte offset overflow"
                          : rc == -3 ? "cuBLASLt slot +off exceeds slot size or pointer range"
                                     : "cuBLASLt slot +off requires a CUDA slot with 0 <= off <= numel";
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", msg);
    }
    *view_out = *s;
    view_out->dev_ptr = (CUdeviceptr)(uint64_t)vo.dev_ptr;
    view_out->numel = vo.numel;
    view_out->nbytes = (size_t)(uint64_t)vo.nbytes;
    *ptr_out = view_out;
    return true;
}

/* Validates one rt_cublaslt_exec[_ex] request and completes key (dtype, packed leading dimensions); *aux_ld_out
 * receives the aux leading dimension of the aux epilogues (0 otherwise). False with errcode set. */
static bool rt_lt_exec_validate(RtState *st, RtLtKey *kp, RtSlot *a, RtSlot *b, RtSlot *c_in, RtSlot *d,
                                RtSlot *bias, RtSlot *aux, bool bias_given, bool aux_given, int64_t *aux_ld_out,
                                char *errcode, char *errbuf, size_t errsz) {
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock)
        return rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt requires a physical CUDA backend");
    RtLtExecReq req = {st->tf32 ? 1 : 0, bias_given ? 1 : 0, aux_given ? 1 : 0, *kp};
    RtLtSlotDesc sl[6];
    rt_lt_pack_slot(a, &sl[0]);
    rt_lt_pack_slot(b, &sl[1]);
    rt_lt_pack_slot(c_in, &sl[2]);
    rt_lt_pack_slot(d, &sl[3]);
    rt_lt_pack_slot(bias, &sl[4]);
    rt_lt_pack_slot(aux, &sl[5]);
    RtLtExecOut out;
    memset(&out, 0, sizeof(out));
    int64_t rc = lt_as_exec_validate((const uint8_t *)&req, (int64_t)sizeof(req), (const uint8_t *)sl,
                                     (int64_t)sizeof(sl), (uint8_t *)&out, (int64_t)sizeof(out));
    if (rc != 0) {
        const char *msg = rc == -1 ? "cuBLASLt requires positive dimensions, 0/1 transpose flags and f32/f16/bf16 slots"
                                   : "cuBLASLt slot dtype, size, alignment, or output alias mismatch";
        return rt_op_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s", msg);
    }
    *kp = out.key;
    *aux_ld_out = out.aux_ld;
    return true;
}

/* Dispatches a prepared cuBLASLt entry (beta=0 when c_in == NULL, beta=1 when c_in != NULL). */
static int rt_lt_exec_launch(RtState *st, const RtLtStreamBufs *bufs, const RtLtEntry *hit, RtLtKey key,
                             RtSlot *a, RtSlot *b, RtSlot *c_in, RtSlot *d, RtSlot *bias, RtSlot *aux,
                             const RtLtScratch *transpose, bool *launched,
                             char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    const RtLtAlgo *run_algo = (st->deterministic && hit->has_det_algo) ? &hit->det_algo : &hit->algo;
    size_t run_ws = (st->deterministic && hit->has_det_algo) ? hit->det_workspace_size : hit->workspace_size;
    if (!c_in && !st->deterministic && hit->prefer_classic && key.ep == RT_LT_NONE && !key.tf32 &&
        st->cublas.loaded && !st->cu.is_mock &&
        (!st->cu.is_capturing || rt_cublaslt_classic_graph_workspace(st))) {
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
    if (st->cu.is_capturing && run_ws && !hit->has_no_workspace_algo &&
        !rt_lt_claim_graph_workspace(st)) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "cuBLASLt graph workspace is cold; prepare it before capture"); return -1;
    }
    const void *first = (const void *)(uintptr_t)b->dev_ptr;
    if (launched) *launched = true;
    if (hit->transpose_input) {
        const float alpha = 1.0f, beta0 = 0.0f;
        void *transposed = (void *)(uintptr_t)transpose->ptr;
        cublasStatus_t status = lt->transform(lt->handle, lt->transpose, &alpha, first, hit->transpose_input,
                                              &beta0, NULL, NULL, transposed, hit->first, st->cu.stream);
        if (status != CUBLAS_STATUS_SUCCESS) {
            rt_cgraph_mark_failed(st);
            rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cublasLtMatrixTransform failed: status=%d", status); return -1;
        }
        st->cuda_launches++;
        first = transposed;
    }
    void *out = (void *)(uintptr_t)d->dev_ptr;
    const void *cp = c_in ? (const void *)(uintptr_t)c_in->dev_ptr : out;
    float beta = c_in ? 1.0f : 0.0f;
    cublasStatus_t status = rt_lt_bind_aux(lt, hit->op, bias, aux);
    if (status == CUBLAS_STATUS_SUCCESS) {
        status = rt_lt_matmul_ex(st, bufs, hit, first, a, cp, out, beta, run_algo, run_ws);
        if (c_in && status == (cublasStatus_t)15 && run_ws && hit->has_no_workspace_algo)
            status = rt_lt_matmul_ex(st, bufs, hit, first, a, cp, out, beta, &hit->no_workspace_algo, 0);
    }
    if (status != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cublasLtMatmul failed: status=%d", status); return -1;
    }
    st->cublas_calls++;
    if (rt_lt_ep_has_silu(key.ep) &&
        !rt_cr8_silu_inplace(st, d->dev_ptr, (int64_t)key.m * key.n, key.dtype, errcode, errbuf, errsz)) {
        rt_cgraph_mark_failed(st);
        return -1;
    }
    return 1;
}

/* CR10-W1 / CR12-W2: one validated cuBLASLt GEMM (or prepare). When c_in != NULL, runs with beta=1.0
 * accumulation: D = ep(op(A) @ op(B) + C_in (+ bias)). */
static int rt_cublaslt_exec_ex(RtState *st, RtLtKey key, bool prepare, RtSlot *a, RtSlot *b, RtSlot *c_in,
                               RtSlot *d, RtSlot *bias, RtSlot *aux, bool bias_given, bool aux_given,
                               bool *launched, char *errcode, char *errbuf, size_t errsz) {
    if (launched) *launched = false;
    key.acc = c_in ? 1 : 0;
    int64_t aux_ld = 0;
    if (!rt_lt_exec_validate(st, &key, a, b, c_in, d, bias, aux, bias_given, aux_given, &aux_ld, errcode, errbuf, errsz))
        return -1;
    int sym = rt_lt_sym_route(st, key, prepare, a, b, d, bias, launched, errcode, errbuf, errsz);
    if (sym != 0) return sym;
    if (!st->cublaslt && !st->cu.is_capturing && !rt_cublaslt_init(st, errbuf, errsz)) {
        strcpy(errcode, "ERR_CUDA");
        return -1;
    }
    struct RtCublasLt *lt = st->cublaslt;
    if (lt && !lt->handle) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt is unavailable on this driver"); return -1; }
    if (lt && lt->reap_pending) rt_cublaslt_reap_retired(st);
    RtLtSiluPlan silu_pl;
    if (!c_in && !st->deterministic && rt_lt_silu_gemm_plan(key, &silu_pl) && rt_lt_silu_gemm_ensure(st)) {
        if (prepare) return 1;
        if (launched) *launched = true;
        return rt_lt_silu_gemm_launch(st, key, &silu_pl, a, b, bias, d, errcode, errbuf, errsz);
    }
    RtLtStreamBufs *bufs = NULL;
    if (!st->cu.is_capturing && !(bufs = rt_lt_stream_bufs(st, errbuf, errsz))) {
        strcpy(errcode, "ERR_CUDA");
        return -1;
    }
    RtLtEntry *oldest = NULL;
    RtLtEntry *hit = lt ? rt_lt_cache_lookup(lt, key, &oldest) : NULL;
    if (hit && st->deterministic && !hit->has_det_algo) {
        oldest = hit;
        hit = NULL;
    }
    if (!hit && st->cu.is_capturing) {
        rt_cgraph_mark_failed(st);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "cuBLASLt shape is cold; prepare or run it before CUDA Graph capture"); return -1;
    }
    RtLtScratch *transpose = NULL;
    if (key.ep == RT_LT_BGRADB && key.tb) {
        size_t bytes = (size_t)key.k * key.n * rt_dtype_size(key.dtype);
        if (st->cu.is_capturing) {
            transpose = rt_lt_claim_graph_transpose(st, bytes);
            if (!transpose) {
                rt_cgraph_mark_failed(st);
                rt_op_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "cuBLASLt transpose scratch is cold; prepare it before capture"); return -1;
            }
        } else {
            if (!rt_lt_prepare_transpose(st, bufs, bytes, errbuf, errsz) ||
                (st->plan_warmup_dry && !rt_lt_prepare_transpose(st, &lt->plan_transpose, bytes, errbuf, errsz))) {
                strcpy(errcode, "ERR_CUDA");
                return -1;
            }
            if (bytes > lt->max_transpose_bytes) lt->max_transpose_bytes = bytes;
            if (prepare && !rt_lt_prepare_graph_transposes(st, bytes, errbuf, errsz)) {
                strcpy(errcode, "ERR_CUDA");
                return -1;
            }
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
    } else if (!rt_lt_maybe_tune_hot(st, bufs, hit, prepare, a, b, c_in, bias, aux, errcode, errbuf, errsz)) {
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

/* Returns 1 on success, -1 for a rejected request, and 0 for another verb. */
RT_NOINLINE static int rt_cublaslt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                     char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "LT_SYM_STATS") == 0 || strcmp(verb, "LT_SYM_PREPARE") == 0)
        return rt_lt_sym_verb(st, verb, toks, ntoks, errcode, errbuf, errsz);
    bool acc_prepare = strcmp(verb, "LT_GEMM_ACC_PREPARE") == 0;
    if (acc_prepare || strcmp(verb, "LT_GEMM_ACC") == 0) {
        RtLtKey key = {0};
        uint64_t ha = 0, hb = 0, hc = 0, hd = 0, hbias = 0;
        int64_t oa = 0, ob = 0, oc = 0, od = 0, obias = 0;
        bool has_off_a = false, has_off_b = false, has_off_c = false, has_off_d = false, has_off_bias = false;
        if (ntoks != 14 || !(key.ep = rt_lt_parse_epilogue_ex(toks[3], &key.tf32)) ||
            !rt_lt_parse_handle_off(toks[4], &ha, &oa, &has_off_a) ||
            !rt_lt_parse_handle_off(toks[5], &hb, &ob, &has_off_b) ||
            !rt_lt_parse_handle_off(toks[6], &hc, &oc, &has_off_c) ||
            !rt_lt_parse_handle_off(toks[7], &hd, &od, &has_off_d) ||
            !rt_parse_int(toks[8], &key.m) || !rt_parse_int(toks[9], &key.n) || !rt_parse_int(toks[10], &key.k) ||
            !rt_parse_int(toks[11], &key.ta) || !rt_parse_int(toks[12], &key.tb) ||
            !rt_lt_parse_handle_off(toks[13], &hbias, &obias, &has_off_bias)) {
            rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "%s expects ep A[+off] B[+off] C[+off] D[+off] M N K ta tb bias[+off] (256B-aligned +off)", verb); return -1;
        }
        /* Preserve legacy LT_GEMM_ACC[_PREPARE] error precedence: missing plain C handle -> ERR_STALE_HANDLE. */
        if (!has_off_c && !rt_lookup_handle(st, hc)) { rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "%s: unknown accumulator C handle", verb); return -1; }
        if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt requires a physical CUDA backend"); return -1; }
        RtSlot va, vb, vc, vd, vbias;
        RtSlot *sa = NULL, *sb = NULL, *sc = NULL, *sd = NULL, *sbias = NULL;
        bool bias_given = (hbias != 0 || has_off_bias);
        if (!rt_lt_resolve_slot_view(st, ha, oa, has_off_a, false, &va, &sa, errcode, errbuf, errsz) ||
            !rt_lt_resolve_slot_view(st, hb, ob, has_off_b, false, &vb, &sb, errcode, errbuf, errsz) ||
            !rt_lt_resolve_slot_view(st, hc, oc, has_off_c, false, &vc, &sc, errcode, errbuf, errsz) ||
            !rt_lt_resolve_slot_view(st, hd, od, has_off_d, false, &vd, &sd, errcode, errbuf, errsz) ||
            !rt_lt_resolve_slot_view(st, hbias, obias, has_off_bias, true, &vbias, &sbias, errcode, errbuf, errsz)) {
            return -1;
        }
        if (!sc) { rt_op_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "%s: unknown accumulator C handle", verb); return -1; }
        return rt_cublaslt_gemm_acc(st, key, acc_prepare, sa, sb, sc, sd, sbias, bias_given,
                                    NULL, errcode, errbuf, errsz);
    }
    bool prepare = strcmp(verb, "LT_GEMM_PREPARE") == 0;
    if (!prepare && strcmp(verb, "LT_GEMM") != 0) return 0;

    RtLtKey key = {0};
    uint64_t ha = 0, hb = 0, hd = 0, hbias = 0, haux = 0;
    int64_t oa = 0, ob = 0, od = 0, obias = 0, oaux = 0;
    bool has_off_a = false, has_off_b = false, has_off_d = false, has_off_bias = false, has_off_aux = false;
    if (ntoks != 14 || !(key.ep = rt_lt_parse_epilogue_ex(toks[3], &key.tf32)) ||
        !rt_lt_parse_handle_off(toks[4], &ha, &oa, &has_off_a) ||
        !rt_lt_parse_handle_off(toks[5], &hb, &ob, &has_off_b) ||
        !rt_lt_parse_handle_off(toks[6], &hd, &od, &has_off_d) ||
        !rt_parse_int(toks[7], &key.m) || !rt_parse_int(toks[8], &key.n) || !rt_parse_int(toks[9], &key.k) ||
        !rt_parse_int(toks[10], &key.ta) || !rt_parse_int(toks[11], &key.tb) ||
        !rt_lt_parse_handle_off(toks[12], &hbias, &obias, &has_off_bias) ||
        !rt_lt_parse_handle_off(toks[13], &haux, &oaux, &has_off_aux)) {
        rt_op_errf(errcode, errbuf, errsz, "ERR_PARSE", "%s expects ep A[+off] B[+off] D[+off] M N K ta tb bias[+off] aux[+off] (256B-aligned +off)", verb); return -1;
    }
    if (!st->is_cuda || !st->cu.loaded || st->cu.is_mock) { rt_op_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuBLASLt requires a physical CUDA backend"); return -1; }
    RtSlot va, vb, vd, vbias, vaux;
    RtSlot *sa = NULL, *sb = NULL, *sd = NULL, *sbias = NULL, *saux = NULL;
    bool bias_given = (hbias != 0 || has_off_bias);
    bool aux_given = (haux != 0 || has_off_aux);
    if (!rt_lt_resolve_slot_view(st, ha, oa, has_off_a, false, &va, &sa, errcode, errbuf, errsz) ||
        !rt_lt_resolve_slot_view(st, hb, ob, has_off_b, false, &vb, &sb, errcode, errbuf, errsz) ||
        !rt_lt_resolve_slot_view(st, hd, od, has_off_d, false, &vd, &sd, errcode, errbuf, errsz) ||
        !rt_lt_resolve_slot_view(st, hbias, obias, has_off_bias, true, &vbias, &sbias, errcode, errbuf, errsz) ||
        !rt_lt_resolve_slot_view(st, haux, oaux, has_off_aux, true, &vaux, &saux, errcode, errbuf, errsz)) {
        return -1;
    }
    return rt_cublaslt_exec(st, key, prepare, sa, sb, sd, sbias, saux,
                            bias_given, aux_given, NULL, errcode, errbuf, errsz);
}

#else /* Non-PTX CPU/Metal direct-compile build: fail closed, zero silent-wrong stubs. */

typedef RtLtStreamBufs RtLtStreamWs;
static int rt_streams_capture_count(const RtState *st);
static inline uint64_t rt_lt_monotonic_ns(void) {
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) return 0;
    return (uint64_t)now.tv_sec * UINT64_C(1000000000) + (uint64_t)now.tv_nsec;
}
static inline bool rt_lt_budget_left(uint64_t deadline) {
    uint64_t now = rt_lt_monotonic_ns();
    return now && now < deadline;
}
static inline bool rt_lt_wait_event(RtState *st, CUevent ev, uint64_t dl) {
    (void)st;
    (void)ev;
    (void)dl;
    return false;
}
static inline RtLtEpilogue rt_lt_parse_epilogue_ex(const char *name, int *tf32_out) {
    if (tf32_out) *tf32_out = 0;
    if (!name) return (RtLtEpilogue)0;
    char base[32];
    size_t n = strlen(name);
    if (n > 5u && strcmp(name + n - 5u, "_tf32") == 0) {
        if (n - 5u >= sizeof(base)) return (RtLtEpilogue)0;
        memcpy(base, name, n - 5u);
        base[n - 5u] = '\0';
        name = base;
        if (tf32_out) *tf32_out = 1;
    }
    static const struct {
        const char *name;
        RtLtEpilogue ep;
    } epilogues[] = {{"none", RT_LT_NONE},
                     {"bias", RT_LT_BIAS},
                     {"relu", RT_LT_RELU},
                     {"gelu", RT_LT_GELU},
                     {"silu", RT_LT_SILU},
                     {"relu_bias", RT_LT_RELU_BIAS},
                     {"relu_aux_bias", RT_LT_RELU_AUX_BIAS},
                     {"gelu_bias", RT_LT_GELU_BIAS},
                     {"gelu_aux_bias", RT_LT_GELU_AUX_BIAS},
                     {"silu_bias", RT_LT_SILU_BIAS},
                     {"bgradb", RT_LT_BGRADB},
                     {"drelu_bgrad", RT_LT_DRELU_BGRAD},
                     {"dgelu_bgrad", RT_LT_DGELU_BGRAD}};
    for (size_t i = 0; i < sizeof(epilogues) / sizeof(epilogues[0]); ++i) {
        if (strcmp(epilogues[i].name, name) == 0) return epilogues[i].ep;
    }
    return (RtLtEpilogue)0;
}
static inline cublasStatus_t rt_lt_heuristics(struct RtCublasLt *lt, const RtLtEntry *e, RtLtHeuristic *o, int cap,
                                              int *cnt) {
    (void)lt;
    (void)e;
    (void)o;
    (void)cap;
    if (cnt) *cnt = 0;
    return (cublasStatus_t)1;
}
static inline void rt_lt_cache_no_workspace(struct RtCublasLt *lt, RtLtEntry *e, const RtLtHeuristic *r, int f, int c) {
    (void)lt;
    (void)e;
    (void)r;
    (void)f;
    (void)c;
}
static inline bool rt_lt_ep_takes_bias(RtLtEpilogue ep) {
    return ep != RT_LT_NONE && ep != RT_LT_RELU && ep != RT_LT_GELU && ep != RT_LT_SILU;
}
static inline bool rt_lt_ep_forward(RtLtEpilogue ep) {
    return ep == RT_LT_NONE || ep == RT_LT_BIAS || ep == RT_LT_RELU || ep == RT_LT_RELU_BIAS || ep == RT_LT_GELU ||
           ep == RT_LT_GELU_BIAS || ep == RT_LT_SILU || ep == RT_LT_SILU_BIAS;
}
static inline RtLtKey rt_lt_packed_defaults(RtLtKey key) {
    if (!key.lda) key.lda = key.ta ? key.m : key.k;
    if (!key.ldb) key.ldb = key.tb ? key.k : key.n;
    if (!key.ldc) key.ldc = key.n;
    return key;
}
static inline bool rt_lt_graphs_live(const RtState *st) {
    return st && (st->live_cgraph_count > 0 || st->live_plan_cgraph_count > 0);
}
static inline uint64_t rt_lt_graph_ws_recycled(const RtState *st) {
    (void)st;
    return 0;
}
static inline size_t rt_lt_tune_scratch_cap(void) {
    return 0;
}
static inline bool rt_lt_should_tune_now(RtState *st, bool p) {
    (void)st;
    (void)p;
    return false;
}
static inline bool rt_lt_slot_fits(const RtSlot *s, RtDtype dt, int64_t n) {
    (void)s;
    (void)dt;
    (void)n;
    return false;
}
static inline bool rt_lt_key_equal(RtLtKey a, RtLtKey b) {
    b = rt_lt_packed_defaults(b);
    return a.m == b.m && a.n == b.n && a.k == b.k && a.ta == b.ta && a.tb == b.tb && a.lda == b.lda && a.ldb == b.ldb &&
           a.ldc == b.ldc && a.dtype == b.dtype && a.ep == b.ep && a.tf32 == b.tf32 && a.acc == b.acc;
}
static inline void rt_lt_entry_destroy(struct RtCublasLt *lt, RtLtEntry *e) {
    (void)lt;
    (void)e;
}
static inline void rt_lt_free_scratch(RtState *st, RtLtScratch *sc) {
    (void)st;
    (void)sc;
}
static inline void rt_lt_free_bufs(RtState *st, RtLtStreamBufs *b) {
    (void)st;
    (void)b;
}
static inline bool rt_cublaslt_init(RtState *st, char *eb, size_t ez) {
    (void)st;
    if (eb && ez) snprintf(eb, ez, "cuBLASLt unavailable (non-CUDA build)");
    return false;
}
static inline void rt_cublaslt_shutdown(RtState *st) {
    (void)st;
    (void)rt_streams_capture_count;
    (void)rt_cr8_silu_inplace;
    (void)rt_sym_gemm_ensure;
    (void)rt_sym_gemm_unload;
    (void)rt_sym_gemm_plan;
    (void)rt_sym_gemm_launch;
    (void)rt_sym_gemm_stats;
    (void)rt_sym_gemm_stats_reset;
}
static inline void rt_cublaslt_on_stream_free(RtState *st, CUstream s) {
    (void)st;
    (void)s;
}
static inline void rt_cublaslt_on_cgraph_free(RtState *st, int g) {
    (void)st;
    (void)g;
}
static inline void rt_cublaslt_drain_reclaimable(RtState *st) {
    (void)st;
}
static inline void rt_cublaslt_reap_retired(RtState *st) {
    (void)st;
}
static inline bool rt_cublaslt_tune_pending_for_cgraph(RtState *st) {
    return !st || !st->poisoned;
}
static inline void rt_lt_warm_graph_workspace(RtState *st) {
    (void)st;
}
static inline void rt_lt_ensure_cgraph_workspace(RtState *st) {
    (void)st;
}
static inline CUdeviceptr rt_lt_claim_graph_workspace(RtState *st) {
    (void)st;
    return 0;
}
static inline CUdeviceptr rt_lt_recycle_workspace(RtState *st) {
    (void)st;
    return 0;
}
static inline CUdeviceptr rt_cublaslt_classic_graph_workspace(RtState *st) {
    (void)st;
    return 0;
}
static inline bool rt_lt_prepare_graph_transposes(RtState *st, size_t b, char *eb, size_t ez) {
    (void)st;
    (void)b;
    if (eb && ez) snprintf(eb, ez, "cuBLASLt unavailable (non-CUDA build)");
    return false;
}
static inline RtLtScratch *rt_lt_claim_graph_transpose(RtState *st, size_t b) {
    (void)st;
    (void)b;
    return NULL;
}
static inline RtLtStreamBufs *rt_lt_stream_bufs(RtState *st, char *eb, size_t ez) {
    (void)st;
    if (eb && ez) snprintf(eb, ez, "cuBLASLt unavailable (non-CUDA build)");
    return NULL;
}
static inline RtLtStreamWs *rt_lt_stream_ws(RtState *st, char *ec, char *eb, size_t ez) {
    (void)st;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "cuBLASLt unavailable (non-CUDA build)");
    return NULL;
}
static inline RtLtEntry *rt_lt_find_entry(RtLtEntry *e, int c, int cap, RtLtKey k, RtLtEntry **o) {
    (void)c;
    (void)cap;
    (void)k;
    if (o) *o = e;
    return NULL;
}
static inline cublasStatus_t rt_lt_bind_aux(struct RtCublasLt *lt, RtLtOp op, RtSlot *b, RtSlot *a) {
    (void)lt;
    (void)op;
    (void)b;
    (void)a;
    return (cublasStatus_t)1;
}
static inline cublasStatus_t rt_lt_matmul(RtState *st, const RtLtStreamBufs *e, const RtLtEntry *h, const void *f,
                                          const RtSlot *a, void *o, const RtLtAlgo *al, size_t b) {
    (void)st;
    (void)e;
    (void)h;
    (void)f;
    (void)a;
    (void)o;
    (void)al;
    (void)b;
    return (cublasStatus_t)1;
}
static inline bool rt_lt_entry_prepare_ex(RtState *st, const RtLtStreamBufs *bu, RtLtEntry *e, RtLtKey k,
                                          const RtSlot *a, const RtSlot *b, const RtSlot *po, RtSlot *bi, RtSlot *au,
                                          int64_t al, char *ec, char *eb, size_t ez) {
    (void)st;
    (void)bu;
    (void)e;
    (void)k;
    (void)a;
    (void)b;
    (void)po;
    (void)bi;
    (void)au;
    (void)al;
    return rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "cuBLASLt unavailable (non-CUDA build)");
}
static inline bool rt_lt_maybe_tune_hot(RtState *st, const RtLtStreamBufs *bu, RtLtEntry *h, bool f, const RtSlot *a,
                                        const RtSlot *b, const RtSlot *c, RtSlot *bi, RtSlot *au, char *ec, char *eb,
                                        size_t ez) {
    (void)st;
    (void)bu;
    (void)h;
    (void)f;
    (void)a;
    (void)b;
    (void)c;
    (void)bi;
    (void)au;
    (void)ec;
    (void)eb;
    (void)ez;
    return false;
}
static inline int rt_lt_sym_route(RtState *st, RtLtKey k, bool p, RtSlot *a, RtSlot *b, RtSlot *d, RtSlot *bi, bool *l,
                                  char *ec, char *eb, size_t ez) {
    (void)st;
    (void)k;
    (void)p;
    (void)a;
    (void)b;
    (void)d;
    (void)bi;
    (void)l;
    (void)ec;
    (void)eb;
    (void)ez;
    return 0;
}
static inline int rt_cublaslt_gemm(RtState *st, const RtSlot *a, const RtSlot *b, RtSlot *c, int m, int n, int k,
                                   bool ta, bool tb, int la, int lb, int lc, char *eb, size_t ez) {
    (void)st;
    (void)a;
    (void)b;
    (void)c;
    (void)m;
    (void)n;
    (void)k;
    (void)ta;
    (void)tb;
    (void)la;
    (void)lb;
    (void)lc;
    (void)eb;
    (void)ez;
    return 0;
}
static inline int rt_cublaslt_exec_ex(RtState *st, RtLtKey k, bool p, RtSlot *a, RtSlot *b, RtSlot *c, RtSlot *d,
                                      RtSlot *bi, RtSlot *au, bool bg, bool ag, bool *l, char *ec, char *eb,
                                      size_t ez) {
    (void)st;
    (void)k;
    (void)p;
    (void)a;
    (void)b;
    (void)c;
    (void)d;
    (void)bi;
    (void)au;
    (void)bg;
    (void)ag;
    (void)l;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "cuBLASLt unavailable (non-CUDA build)");
    return -1;
}
static inline int rt_cublaslt_exec(RtState *st, RtLtKey k, bool p, RtSlot *a, RtSlot *b, RtSlot *d, RtSlot *bi,
                                   RtSlot *au, bool bg, bool ag, bool *l, char *ec, char *eb, size_t ez) {
    return rt_cublaslt_exec_ex(st, k, p, a, b, NULL, d, bi, au, bg, ag, l, ec, eb, ez);
}
static inline int rt_cublaslt_gemm_acc(RtState *st, RtLtKey k, bool p, RtSlot *a, RtSlot *b, RtSlot *c, RtSlot *d,
                                       RtSlot *bi, bool bg, bool *l, char *ec, char *eb, size_t ez) {
    return rt_cublaslt_exec_ex(st, k, p, a, b, c, d, bi, NULL, bg, false, l, ec, eb, ez);
}
static inline int rt_cublaslt_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks, char *ec, char *eb,
                                           size_t ez) {
    (void)st;
    (void)toks;
    (void)ntoks;
    if (strncmp(verb, "LT_GEMM", 7) != 0 && strncmp(verb, "LT_SYM_", 7) != 0) return 0;
    rt_op_errf(ec, eb, ez, "ERR_NO_CUDA", "%s unavailable (non-CUDA build)", verb);
    return -1;
}

#endif /* ALIEN_ML_HAVE_W3B_LEAVES */
#endif
