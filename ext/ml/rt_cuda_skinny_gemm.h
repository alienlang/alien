#ifndef ALIEN_ML_RT_CUDA_SKINNY_GEMM_H
#define ALIEN_ML_RT_CUDA_SKINNY_GEMM_H

#include "rt_common.h"
#include <stddef.h>

/* Driver boundary for rt_skinny_gemm_leaves.aln. The generated PTX reads packed rows,
 * accumulates in FP32 without TF32, and folds split-K partials in fixed order. Scratch and
 * counters belong to a stream or captured graph, never both. A cold capture runs unsplit
 * or defers to the caller. The prefill cache times only eager calls. */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_skinny_gemm_ptx.h"
#endif

enum { SK_FN_AM1 = 0, SK_FN_AM2, SK_FN_BF16_W4, SK_FN_BF16_W8, SK_FN_F32, SK_FN_COUNT };
enum { SK_F32_FN_COUNT = 6 };
enum { SK_PLAN_DEFER, SK_PLAN_LT_COL, SK_PLAN_LT_ROW, SK_PLAN_KMAJOR, SK_PLAN_CLASSIC,
       SK_PLAN_KM_COL, SK_PLAN_KM_ROW, SK_TRIAL_ABBA };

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
#define SK_LT_CANDIDATES 64
#define SK_TUNE_REPS 3
#define SK_KMAJOR_SLOTS 512
#define SK_KMAJOR_RESERVE ((size_t)4 << 30)
#define SK_SWIGLU_SMEM_BYTES (3u * (128u + 160u) * 128u)

/* Flat C-ABI descriptors pinned to struct-layout definitions in rt_skinny_gemm_leaves.aln. */
typedef struct { int64_t c, l_step, dt, pv_off, pi_off, gx1, gy1, gx2; } RtSkArgmaxPlan;
typedef struct { int64_t dt_in, dt_out, x_ptr, w_ptr, m, n, k; } RtSkGemmReq;
typedef struct { int64_t fn_idx, tiles, bx, want_splits, max_splits, per_split, of32, need_scratch, is_bf; } RtSkGemmPlan;
typedef struct { int64_t mode, defer_m2_8_nt, a_ptr, b_ptr, m, n, k, tb, lda, ldb, ldc, alpha_bits, beta_bits; } RtSkF32Req;
typedef struct { int64_t fn_idx, tiles, bx, flags, is_gemv; } RtSkF32Plan;
typedef struct { int64_t arch_ok, has_m32, has_128x80, x_ptr, w_ptr, y_ptr, m, f, k; } RtSkSwigluReq;
typedef struct { int64_t variant, grid, smem, used_m32; } RtSkSwigluPlan;
typedef struct { int64_t row, km, ta, tb_op, dims[3][3]; } RtSkLtDescPlan;
typedef struct {
    RtSkLtDescPlan desc;
    int64_t elements[3], es, ldb;
    uint64_t steps;
} RtSkRecipe;
typedef struct { int64_t m, dt, tb, tf32, deterministic, has_lt, plain_en, has_cb, has_gemm_ex, ptr_or, warmup_dry, n, k; } RtSkPrefillReq;
typedef struct { int64_t m, n, k, dt, tb; } RtSkPlanKey;
typedef struct { int64_t slot, gen, epoch, w, n, k; } RtSkKmKey;
typedef struct { int64_t gid, cap_seq, stream; } RtSkGraphKey;

_Static_assert(sizeof(RtSkArgmaxPlan) == 64 && offsetof(RtSkArgmaxPlan, gx2) == 56 &&
                   sizeof(RtSkGemmReq) == 56 && offsetof(RtSkGemmReq, k) == 48 &&
                   sizeof(RtSkGemmPlan) == 72 && offsetof(RtSkGemmPlan, is_bf) == 64 &&
                   sizeof(RtSkF32Req) == 104 && offsetof(RtSkF32Req, beta_bits) == 96 &&
                   sizeof(RtSkF32Plan) == 40 && offsetof(RtSkF32Plan, is_gemv) == 32 &&
                   sizeof(RtSkSwigluReq) == 72 && offsetof(RtSkSwigluReq, k) == 64 &&
                   sizeof(RtSkSwigluPlan) == 32 && offsetof(RtSkSwigluPlan, used_m32) == 24 &&
                   sizeof(RtSkLtDescPlan) == 104 && offsetof(RtSkLtDescPlan, dims) == 32 &&
                   sizeof(RtSkRecipe) == 152 && offsetof(RtSkRecipe, elements) == 104 && offsetof(RtSkRecipe, steps) == 144 &&
                   sizeof(RtSkPrefillReq) == 104 && offsetof(RtSkPrefillReq, n) == 88 && offsetof(RtSkPrefillReq, k) == 96 &&
                   SK_FN_F32 == 4 && SK_TRIAL_ABBA == 7 && SK_LT_CANDIDATES == 64 &&
                   sizeof(RtSkPlanKey) == 40 && offsetof(RtSkPlanKey, tb) == 32 &&
                   sizeof(RtSkKmKey) == 48 && offsetof(RtSkKmKey, k) == 40 &&
                   sizeof(RtSkGraphKey) == 24 && offsetof(RtSkGraphKey, stream) == 16 &&
                   DT_F32 == 0 && DT_BF16 == 8 && CUBLAS_OP_N == 0 && CUBLAS_OP_T == 1 && SK_CNT_BYTES == 65536 &&
                   SK_DATA_BYTES == 2031616 && SK_MAX_TILES == 16384 && SK_SWIGLU_SMEM_BYTES == 110592,
               "skinny_gemm leaf ABI mismatch");

#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_skinny_gemm.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_skinny_gemm_leaves.o"
#endif
#ifndef ALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES
#error "ext/ml/rt_cuda_skinny_gemm.h requires -DALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES + rt_w8f_shampoo_pretrain_leaves_b.o"
#endif
typedef struct { int64_t v0, v1, v2, v3, v4, v5, v6, v7; } RtW8fSkIo;
#define SK_OFF(T, F, O) (offsetof(T, F) == (O))
_Static_assert(sizeof(RtW8fSkIo) == 64 && SK_OFF(RtW8fSkIo, v7, 56), "RtW8fSkIo layout mismatch");
#define SK_IN(x) (const uint8_t *)&(x), (int64_t)sizeof(x)
#define SK_IO(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define SK_TEXT(s) (const uint8_t *)((s) ? (s) : ""), (int64_t)((s) ? strlen(s) : 0)
#define SK_R const uint8_t *, int64_t
#define SK_W uint8_t *, int64_t
extern int64_t w8f_sk_reclaim_pools(SK_W, SK_W, SK_W, SK_W, SK_W, SK_R, SK_R, SK_W);
extern int64_t w8f_sk_km_sweep_slots(SK_W, SK_W, SK_R, SK_W, SK_W), w8f_sk_reset_km_plans(SK_W, int64_t);
extern int64_t w8f_sk_km_build_plan(int64_t, int64_t, int64_t, int64_t, int64_t, SK_W), w8f_sk_prefill_plan(SK_R, SK_W);
extern int64_t w8a_fp8_tune_collect(SK_R, int64_t, int64_t, int64_t, int64_t, SK_W);
extern int64_t sk_as_parse_f32_mode(SK_R), sk_as_prefer_inplace(SK_R), sk_as_parse_budget_ns(SK_R), sk_as_swiglu_arch_ok(SK_R);
extern int64_t sk_as_abba_reps(int64_t, int64_t, int64_t), sk_as_abba_eligible(int64_t, SK_R, int64_t, int64_t, int64_t);
extern int64_t sk_as_sort6_u32(SK_W), sk_as_plan_argmax(int64_t, int64_t, int64_t, int64_t, SK_W);
extern int64_t sk_as_plan_gemm(SK_R, SK_W), sk_as_plan_gemm_f32(SK_R, SK_W), sk_as_plan_swiglu(SK_R, SK_W);
extern int64_t sk_as_plan_rope_qkv(int64_t, int64_t, int64_t, int64_t), sk_as_prefill_eligible(SK_R);
extern int64_t sk_as_plan_lt_desc(int64_t, int64_t, int64_t, int64_t, SK_W);
extern int64_t sk_as_cgraph_ok(int64_t, int64_t, int64_t, int64_t, int64_t), sk_as_plan_find(SK_R, SK_R, SK_R);
extern int64_t sk_as_plan_ht_put(SK_R, SK_W, int64_t), sk_as_km_find(SK_R, SK_R, SK_R), sk_as_km_ht_sync(SK_R, SK_W, int64_t);
extern int64_t sk_as_graph_buf_find(SK_R, SK_R, SK_R), sk_as_graph_ht_sync(SK_R, SK_W, int64_t);
extern int64_t sk_as_eager_buf_find(SK_R, int64_t, int64_t);
#undef SK_R
#undef SK_W

typedef struct { CUstream stream; CUdeviceptr buf; } RtSkStreamBuf;
typedef struct {
    int gid;
    uint64_t cap_seq;
    CUstream stream;
    CUdeviceptr buf;
    bool pinned;
} RtSkGraphBuf;
typedef struct {
    int m, n, k, kind, calls, tries, f32_inplace_splitk;
    bool tuned, tb;
    RtDtype dt;
    RtLtAlgo algo;
    size_t ws;
} RtSkPlan;
typedef struct {
    int slot;
    uint64_t gen, epoch;
    CUdeviceptr w, wt;
    int n, k;
} RtSkKmajor;

_Static_assert(sizeof(RtSkStreamBuf) == 16 && SK_OFF(RtSkStreamBuf, stream, 0) && SK_OFF(RtSkStreamBuf, buf, 8) &&
                   sizeof(RtSkGraphBuf) == 40 && SK_OFF(RtSkGraphBuf, gid, 0) && SK_OFF(RtSkGraphBuf, cap_seq, 8) &&
                   SK_OFF(RtSkGraphBuf, stream, 16) && SK_OFF(RtSkGraphBuf, buf, 24) && SK_OFF(RtSkGraphBuf, pinned, 32) &&
                   sizeof(RtSkKmajor) == 48 && SK_OFF(RtSkKmajor, slot, 0) && SK_OFF(RtSkKmajor, gen, 8) &&
                   SK_OFF(RtSkKmajor, epoch, 16) && SK_OFF(RtSkKmajor, w, 24) && SK_OFF(RtSkKmajor, wt, 32) &&
                   sizeof(RtSkPlan) == 112 && SK_OFF(RtSkPlan, kind, 12) && SK_OFF(RtSkPlan, calls, 16) &&
                   SK_OFF(RtSkPlan, f32_inplace_splitk, 24) && SK_OFF(RtSkPlan, tuned, 28) && SK_OFF(RtSkPlan, ws, 104) &&
                   sizeof(RtSlot) == 224 && SK_OFF(RtSlot, in_use, 0) && SK_OFF(RtSlot, gen, 8) &&
                   SK_OFF(RtSlot, dev_ptr, 104),
               "RtSk W8F struct ABI layout mismatch");
#undef SK_OFF
_Static_assert(SK_STREAM_SLOTS == 16 && SK_GRAPH_SLOTS == 128 && SK_SPARES == 4 && SK_SPARE_CAP == 128 &&
                   SK_PLAN_SLOTS == 128 && SK_KMAJOR_SLOTS == 512 && SK_KMAJOR_RESERVE == ((size_t)4 << 30) &&
                   SK_TUNE_HOT_CALLS == 3 && SK_TUNE_BUDGET_NS == UINT64_C(2000000000) && SK_TUNE_DRAIN_NS == UINT64_C(200000000) &&
                   SK_PLAN_DEFER == 0 && SK_PLAN_LT_COL == 1 && SK_PLAN_LT_ROW == 2 && SK_PLAN_KMAJOR == 3 &&
                   SK_PLAN_CLASSIC == 4 && SK_PLAN_KM_COL == 5 && SK_PLAN_KM_ROW == 6 && RT_MAX_CGRAPHS == 258 &&
                   RT_MAX_STREAMS == 16 && sizeof(((RtCudaGraph *)0)->in_use) == 1 &&
                   sizeof(((RtCudaGraph *)0)->cap_seq) == 8 && sizeof(RtCudaGraph) <= 65535 &&
                   sizeof(CUstream) == 8 && sizeof(CUdeviceptr) == 8,
               "RtSk W8F constants/enum mismatch");

typedef struct {
    CUmodule mod, mod_f32, mod_swiglu;
    CUfunction fn[SK_FN_COUNT], fn_f32[SK_F32_FN_COUNT], fn_swiglu, fn_swiglu_m32, fn_rope_qkv;
    int load_error, f32_load_error, swiglu_load_error, f32_inplace_last_splitk;
    bool static_weights, clock_warmed, layout_set_probed;
    uint64_t static_epoch, f32_inplace_hits, swiglu_m32_hits;
    RtSkKmajor km[SK_KMAJOR_SLOTS];
    RtSkKmKey km_keys[SK_KMAJOR_SLOTS];
    uint16_t km_ht[SK_KMAJOR_SLOTS * 2];
    int n_km, n_eager, n_graph, n_spare, n_plans;
    RtSkStreamBuf eager[SK_STREAM_SLOTS];
    uint64_t eager_streams[SK_STREAM_SLOTS];
    RtSkGraphBuf graph[SK_GRAPH_SLOTS];
    RtSkGraphKey graph_keys[SK_GRAPH_SLOTS];
    uint16_t graph_ht[SK_GRAPH_SLOTS * 2];
    CUdeviceptr spare[SK_SPARE_CAP];
    RtSkPlan plans[SK_PLAN_SLOTS];
    RtSkPlanKey plan_keys[SK_PLAN_SLOTS];
    uint16_t plan_ht[SK_PLAN_SLOTS * 2];
    CUevent ev0, ev1;
    CUdeviceptr flush;
    cublasStatus_t (*layout_set)(RtLtLayout, int, const void *, size_t);
} RtSkinnyCtx;

static void rt_sk_free_buf(RtState *st, CUdeviceptr p) {
    if (p && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2)
        (void)st->cu.cuMemFree_v2(p);
}

/* Runs after graph destruction and stream drain. Pinned buffers are released with their graph. */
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
        bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
        CUmodule mods[3] = {cx->mod_swiglu, cx->mod_f32, cx->mod};
        if (st->cu.loaded && !cap_blocked && st->cu.cuEventDestroy_v2) {
            if (cx->ev0) (void)st->cu.cuEventDestroy_v2(cx->ev0);
            if (cx->ev1) (void)st->cu.cuEventDestroy_v2(cx->ev1);
        }
        for (int i = 0; i < 3; ++i) {
            if (!mods[i]) continue;
            if (cap_blocked) (void)rt_cublas_defer_stuck_handle((void *)mods[i]);
            else if (st->cu.loaded && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(mods[i]);
        }
        free(cx);
        st->cu.skinny = NULL;
    }
    if (st->cu.sampling_teardown) st->cu.sampling_teardown(st);
}

/* Registers rt_sk_teardown in the late teardown chain (called once from rt_cleanup_all). */
static void rt_sk_chain_teardown(RtState *st) {
    if (!st->cu.skinny || st->cu.sampling_teardown == rt_sk_teardown) return;
    if (!st->cu.loaded) {
        free(st->cu.skinny);
        st->cu.skinny = NULL;
        return;
    }
    st->cu.skinny_prior_teardown = st->cu.sampling_teardown;
    st->cu.sampling_teardown = rt_sk_teardown;
}

/* Releases copies whose weight slot was freed/reallocated or whose static epoch was revoked (eager, no live graph). */
static void rt_sk_km_sweep(RtState *st, RtSkinnyCtx *cx);

static bool rt_sk_load_fns(RtState *st, CUresult r, CUmodule mod, const char *const *names, int count, CUfunction *fns,
                           CUmodule *out_mod, int *out_err) {
    *out_mod = NULL;
    if (r != CUDA_SUCCESS || !mod) {
        *out_err = r ? (int)r : -1;
        return false;
    }
    for (int i = 0; i < count; ++i) {
        CUresult fr = st->cu.cuModuleGetFunction(&fns[i], mod, names[i]);
        if (fr != CUDA_SUCCESS || !fns[i]) {
            (void)st->cu.cuModuleUnload(mod);
            *out_err = fr ? (int)fr : -3;
            return false;
        }
    }
    *out_mod = mod;
    return true;
}

/* Only eager entries may load PTX or release stale K-major weight copies. */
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
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)rt_sk_load_fns;
    cx->load_error = -1;
    return NULL;
#else
    static const char *const names[SK_FN_COUNT] = {"alien_sk_argmax_p1", "alien_sk_argmax_p2", "alien_sk_bf16_w4",
                                                   "alien_sk_bf16_w8", "alien_sk_f32"};
    const char *sw = getenv("ALIEN_ML_STATIC_WEIGHTS");
    cx->static_weights = sw && strcmp(sw, "1") == 0;
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_SKINNY_PTX, 0, NULL, NULL);
    return rt_sk_load_fns(st, r, mod, names, SK_FN_COUNT, cx->fn, &cx->mod, &cx->load_error) ? cx : NULL;
#endif
}

/* Zero counters on the owning stream, before any split launch. */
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

/* No frees during capture. The reclaim leaf computes trim and refill counts within the pool cap. */
static RtW8fSkIo rt_sk_reclaim(RtState *st, RtSkinnyCtx *cx) {
    uint64_t ls[RT_MAX_STREAMS + 3];
    int nls = 0;
    ls[nls++] = (uint64_t)(uintptr_t)st->cu.stream;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (ss) {
        ls[nls++] = (uint64_t)(uintptr_t)ss->default_stream;
        ls[nls++] = (uint64_t)(uintptr_t)ss->comm_stream;
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i]) ls[nls++] = (uint64_t)(uintptr_t)ss->streams[i];
    }
    int64_t cgm = (int64_t)((uint64_t)sizeof(RtCudaGraph) | ((uint64_t)offsetof(RtCudaGraph, in_use) << 16) |
                            ((uint64_t)offsetof(RtCudaGraph, cap_seq) << 32));
    RtW8fSkIo io = {cx->n_graph, cx->n_eager, cx->n_spare, nls, cgm, 0, 0, 0};
    if (w8f_sk_reclaim_pools(SK_IO(cx->graph), SK_IO(cx->graph_keys), SK_IO(cx->eager), SK_IO(cx->eager_streams),
                             SK_IO(cx->spare), SK_IN(st->cgraphs), SK_IN(ls), SK_IO(io))) return (RtW8fSkIo){0};
    cx->n_graph = (int)io.v0;
    cx->n_eager = (int)io.v1;
    cx->n_spare = (int)io.v2;
    if (io.v3) (void)sk_as_graph_ht_sync(SK_IN(cx->graph_keys), SK_IO(cx->graph_ht), -(int64_t)cx->n_graph - 1);
    return io;
}

/* Exhausted bank: pin a capture-safe allocation and record a memset node for its counters. */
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

static CUdeviceptr rt_sk_scratch(RtState *st, RtSkinnyCtx *cx) {
    CUstream s = st->cu.stream;
    if (st->cu.is_capturing) {
        int gid = st->cu.capturing_gid;
        if (gid <= 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].in_use || st->plan_own_capture) return 0;
        uint64_t seq = st->cgraphs[gid].cap_seq;
        RtSkGraphKey gk = {gid, (int64_t)seq, (int64_t)(uintptr_t)s};
        int64_t hit = sk_as_graph_buf_find(SK_IN(cx->graph_keys), SK_IN(cx->graph_ht), SK_IN(gk));
        if (hit >= 0) return cx->graph[hit].buf;
        (void)rt_sk_reclaim(st, cx);
        if (cx->n_graph >= SK_GRAPH_SLOTS) return 0;
        bool pinned = !cx->n_spare;
        CUdeviceptr p = pinned ? rt_sk_capture_alloc(st, gid) : cx->spare[--cx->n_spare];
        if (!p) return 0;
        int idx = cx->n_graph++;
        cx->graph[idx] = (RtSkGraphBuf){.gid = gid, .cap_seq = seq, .stream = s, .buf = p, .pinned = pinned};
        cx->graph_keys[idx] = gk;
        (void)sk_as_graph_ht_sync(SK_IN(cx->graph_keys), SK_IO(cx->graph_ht), idx);
        return p;
    }
    RtW8fSkIo io = rt_sk_reclaim(st, cx);
    for (int i = 0; i < io.v4; ++i) rt_sk_free_buf(st, cx->spare[--cx->n_spare]);
    for (int i = 0; i < io.v5; ++i) {
        CUdeviceptr p = rt_sk_alloc_scratch(st);
        if (!p) break;
        cx->spare[cx->n_spare++] = p;
    }
    int64_t ehit = sk_as_eager_buf_find(SK_IN(cx->eager_streams), cx->n_eager, (int64_t)(uintptr_t)s);
    if (ehit >= 0) return cx->eager[ehit].buf;
    if (cx->n_eager >= SK_STREAM_SLOTS) return 0;
    CUdeviceptr p = rt_sk_alloc_scratch(st);
    if (!p) return 0;
    int idx = cx->n_eager++;
    cx->eager[idx] = (RtSkStreamBuf){.stream = s, .buf = p};
    cx->eager_streams[idx] = (uint64_t)(uintptr_t)s;
    return p;
}

static int rt_sk_fail_i(char *ec, char *eb, size_t sz, const char *code, const char *what, int val) {
    if (ec) snprintf(ec, 64, "%s", code);
    if (eb && sz > 0) snprintf(eb, sz, "%s: %d", what, val);
    return -1;
}

static int rt_sk_do_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx, unsigned smem,
                           void **params, const char *name, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, 1u, 1u, smem, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return rt_sk_fail_i(errcode, errbuf, errsz, "ERR_CUDA", name, (int)r);
    }
    st->cuda_launches++;
    return 1;
}

/* Both passes use the same NaN-first, larger-value, lowest-index tie break. */
static int rt_sk_argmax(RtState *st, CUdeviceptr logits, bool bf16, CUdeviceptr ids, bool ids64, int N, int V,
                        int ids_ld, CUdeviceptr pos, int wr_off, int T, char *errcode, char *errbuf, size_t errsz) {
    RtSkArgmaxPlan pl = {0};
    if (!sk_as_plan_argmax(N, V, bf16, (int64_t)logits, SK_IO(pl))) return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    CUdeviceptr ws = cx ? rt_sk_scratch(st, cx) : 0;
    if (!ws) return 0;
    int L = (int)pl.l_step, C = (int)pl.c, dt = (int)pl.dt, is64 = ids64 ? 1 : 0;
    CUdeviceptr pv = ws + (CUdeviceptr)pl.pv_off, pi = ws + (CUdeviceptr)pl.pi_off;
    void *p1[7] = {&logits, &pv, &pi, &V, &L, &C, &dt};
    if (rt_sk_do_launch(st, cx->fn[SK_FN_AM1], (unsigned)pl.gx1, (unsigned)pl.gy1, 256u, 0u, p1, "XFORM_ARGMAX(pass1)",
                        errcode, errbuf, errsz) < 0)
        return -1;
    void *p2[10] = {&pv, &pi, &ids, &N, &C, &ids_ld, &pos, &wr_off, &T, &is64};
    return rt_sk_do_launch(st, cx->fn[SK_FN_AM2], (unsigned)pl.gx2, 1u, 128u, 0u, p2, "XFORM_ARGMAX(pass2)", errcode,
                           errbuf, errsz);
}

/* Skinny-M GEMM y[M,N] = x[M,K] @ w[N,K]^T for 2 <= M <= 8 (packed rows, alpha 1, beta 0). */
static int rt_sk_gemm(RtState *st, RtDtype dt_in, RtDtype dt_out, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                      int M, int N, int K, char *errcode, char *errbuf, size_t errsz) {
    RtSkGemmReq rq = {dt_in, dt_out, (int64_t)x, (int64_t)w, M, N, K};
    RtSkGemmPlan pl = {0};
    if (!sk_as_plan_gemm(SK_IN(rq), SK_IO(pl))) return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return 0;
    CUdeviceptr cnt = pl.need_scratch ? rt_sk_scratch(st, cx) : 0, ws = cnt ? cnt + SK_CNT_BYTES : 0;
    int S = cnt ? (int)pl.max_splits : 1, of32 = (int)pl.of32;
    void *p[10] = {&x, &w, &y, &ws, &cnt, &M, &N, &K, &S, &of32};
    return rt_sk_do_launch(st, cx->fn[pl.fn_idx], pl.tiles, S, pl.bx, 0, p,
                           pl.is_bf ? "XFORM_GEMM(skinny bf16)" : "XFORM_GEMM(skinny f32)", errcode, errbuf, errsz);
}

/* ALIEN_ML_SKINNY_GEMM: 0 off, 1 auto, 2 forced. */
static int rt_sk_f32_mode(void) {
    static int cached = -1;
    int m = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (m >= 0) return m;
    const char *v = getenv("ALIEN_ML_SKINNY_GEMM");
    m = (int)sk_as_parse_f32_mode(SK_TEXT(v));
    __atomic_store_n(&cached, m, __ATOMIC_RELAXED);
    return m;
}

static RtSkinnyCtx *rt_sk_f32_ctx(RtState *st) {
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx || cx->mod_f32) return cx;
    if (cx->f32_load_error || st->cu.is_capturing) return NULL;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    cx->f32_load_error = -1;
    return NULL;
#else
    static const char *const names[SK_F32_FN_COUNT] = {"alien_sk_f32_gemv_nt",  "alien_sk_f32_gemv_nn",
                                                       "alien_sk_f32_nt_16x16", "alien_sk_f32_nn_16x16",
                                                       "alien_sk_f32_nt_16x32", "alien_sk_f32_nn_16x32"};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_SKINNY_F32_PTX, 0, NULL, NULL);
    return rt_sk_load_fns(st, r, mod, names, SK_F32_FN_COUNT, cx->fn_f32, &cx->mod_f32, &cx->f32_load_error) ? cx : NULL;
#endif
}

/* Eager preloading gives the same kernel on the first capture as on a normal call. */
static RtSkinnyCtx *rt_sk_swiglu_ctx(RtState *st);
static void rt_sk_f32_preinit(RtState *st) {
    if (!st || st->cu.is_capturing) return;
    if (rt_sk_f32_mode() != 0) (void)rt_sk_f32_ctx(st);
    (void)rt_sk_swiglu_ctx(st);
}

static bool rt_sk_swiglu_arch_ok(const RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    return sk_as_swiglu_arch_ok((const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch)) != 0;
}

static RtSkinnyCtx *rt_sk_swiglu_ctx(RtState *st) {
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx || cx->mod_swiglu) return cx;
    if (cx->swiglu_load_error || st->cu.is_capturing) return NULL;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    cx->swiglu_load_error = -1;
    return NULL;
#else
    int major = 0, optin = 0;
    if (!st->cu.cuDeviceGetAttribute || !st->cu.cuFuncSetAttribute ||
        st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) != CUDA_SUCCESS || major < 8) {
        cx->swiglu_load_error = -2;
        return NULL;
    }
    CUmodule mod = NULL, loaded = NULL;
    CUfunction fn_rope = NULL;
    const char *rope_nm = "alien_sk_rope_qkv_bshd";
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_BF16_GEMM_SWIGLU_PTX, 0, NULL, NULL);
    if (!rt_sk_load_fns(st, r, mod, &rope_nm, 1, &fn_rope, &loaded, &cx->swiglu_load_error)) return NULL;
    if (rt_sk_swiglu_arch_ok(st)) {
        CUfunction fn_m32 = NULL, fn_sw = NULL;
        if (st->cu.cuModuleGetFunction(&fn_m32, loaded, "alien_sk_bf16_gemm_swiglu_m32") == CUDA_SUCCESS && fn_m32)
            cx->fn_swiglu_m32 = fn_m32;
        if (st->cu.cuDeviceGetAttribute(&optin, 97, st->cu.dev) == CUDA_SUCCESS && optin >= (int)SK_SWIGLU_SMEM_BYTES &&
            st->cu.cuModuleGetFunction(&fn_sw, loaded, "alien_sk_bf16_gemm_swiglu_128x80") == CUDA_SUCCESS && fn_sw &&
            st->cu.cuFuncSetAttribute(fn_sw, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                      (int)SK_SWIGLU_SMEM_BYTES) == CUDA_SUCCESS) {
            (void)st->cu.cuFuncSetAttribute(fn_sw, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
            cx->fn_swiglu = fn_sw;
        }
    }
    cx->mod_swiglu = loaded;
    cx->fn_rope_qkv = fn_rope;
    return cx;
#endif
}

static int rt_sk_swiglu_mask(RtState *st) {
    RtSkinnyCtx *cx = rt_sk_swiglu_arch_ok(st) ? rt_sk_swiglu_ctx(st) : NULL;
    return cx ? (cx->fn_swiglu_m32 != NULL) | ((cx->fn_swiglu != NULL) << 1) : 0;
}
static int rt_sk_swiglu_m32_avail(RtState *st) { return rt_sk_swiglu_mask(st) & 1; }
static int rt_sk_swiglu_128x80_avail(RtState *st) { return rt_sk_swiglu_mask(st) >> 1; }
static int rt_sk_swiglu_avail(RtState *st) { return rt_sk_swiglu_m32_avail(st) || rt_sk_swiglu_128x80_avail(st); }
static uint64_t rt_sk_f32_inplace_hits(const RtState *st) {
    return (st && st->cu.skinny) ? ((const RtSkinnyCtx *)st->cu.skinny)->f32_inplace_hits : 0;
}
static int rt_sk_f32_inplace_last_splitk(const RtState *st) {
    return (st && st->cu.skinny) ? ((const RtSkinnyCtx *)st->cu.skinny)->f32_inplace_last_splitk : 0;
}
static uint64_t rt_sk_swiglu_m32_hits(const RtState *st) {
    return (st && st->cu.skinny) ? ((const RtSkinnyCtx *)st->cu.skinny)->swiglu_m32_hits : 0;
}

static int rt_sk_rope_qkv_bshd(RtState *st, CUdeviceptr qkv, CUdeviceptr q_out, CUdeviceptr k_out,
                               CUdeviceptr v_out, CUdeviceptr cos_tab, CUdeviceptr sin_tab,
                               int S, int Hq, int Hkv, int Dh, int ld, int pos_off, bool is_bf16,
                               char *errcode, char *errbuf, size_t errsz) {
    int64_t gy = sk_as_plan_rope_qkv(S, Hq, Hkv, Dh);
    if (gy <= 0) return 0;
    RtSkinnyCtx *cx = rt_sk_swiglu_ctx(st);
    if (!cx || !cx->fn_rope_qkv) return 0;
    int bf = is_bf16 ? 1 : 0;
    void *p[13] = {&qkv, &q_out, &k_out, &v_out, &cos_tab, &sin_tab, &S, &Hq, &Hkv, &Dh, &ld, &pos_off, &bf};
    return rt_sk_do_launch(st, cx->fn_rope_qkv, (unsigned)S, (unsigned)gy, 128u, 0u, p, "XFORM_ROPE_QKV_BSHD", errcode,
                           errbuf, errsz);
}
/* Fused SiLU consumes FP32 accumulators before the only BF16 rounding. */
static int rt_sk_bf16_gemm_swiglu(RtState *st, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                                  int M, int F, int K, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_sk_swiglu_arch_ok(st)) return 0;
    /* Run shape and alignment eligibility checks before loading the SwiGLU CUDA module. */
    RtSkSwigluReq rq = {1, 1, 1, (int64_t)x, (int64_t)w, (int64_t)y, M, F, K};
    RtSkSwigluPlan pl = {0};
    if (!sk_as_plan_swiglu(SK_IN(rq), SK_IO(pl))) return 0;
    RtSkinnyCtx *cx = rt_sk_swiglu_ctx(st);
    if (!cx) return 0;
    rq.has_m32 = cx->fn_swiglu_m32 ? 1 : 0;
    rq.has_128x80 = cx->fn_swiglu ? 1 : 0;
    if (!sk_as_plan_swiglu(SK_IN(rq), SK_IO(pl))) return 0;
    CUfunction fn = pl.used_m32 ? cx->fn_swiglu_m32 : cx->fn_swiglu;
    void *p[6] = {&x, &w, &y, &M, &F, &K};
    int rc = rt_sk_do_launch(st, fn, (unsigned)pl.grid, 1u, 256u, (unsigned)pl.smem, p, "XFORM_GEMM_SWIGLU", errcode,
                             errbuf, errsz);
    if (rc > 0 && pl.used_m32) cx->swiglu_m32_hits++;
    return rc;
}

/* Revoking static weights invalidates both cached plans and captured graphs from this epoch. */
static void rt_sk_cgraph_record_static(RtState *st, uint64_t epoch) {
    if (!st || !st->cu.is_capturing || st->cu.capturing_gid <= 0 || st->cu.capturing_gid >= RT_MAX_CGRAPHS) return;
    RtCudaGraph *cg = &st->cgraphs[st->cu.capturing_gid];
    cg->uses_static_kmajor = true;
    cg->static_kmajor_epoch = epoch;
}

static bool rt_sk_cgraph_validate(RtState *st, const RtCudaGraph *cg,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!cg) return true;
    const RtSkinnyCtx *cx = st ? (const RtSkinnyCtx *)st->cu.skinny : NULL;
    return sk_as_cgraph_ok(cg->uses_static_kmajor, (int64_t)cg->static_kmajor_epoch, cx != NULL,
                           cx && cx->static_weights, cx ? (int64_t)cx->static_epoch : 0) ||
           rt_cgraph_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE",
                          "CUDA Graph captured static FP32 weights that were revoked; free and recapture");
}

static bool rt_sk_set_static_weights(RtState *st, bool enable, char *errcode, char *errbuf, size_t errsz) {
    if (!st || st->cu.is_capturing)
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_STATE",
                              "XFORM_STATIC_WEIGHTS cannot be called during CUDA Graph capture");
    if (st->poisoned)
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "XFORM_STATIC_WEIGHTS: session is poisoned");
    if (!st->is_cuda || (!enable && !st->cu.skinny)) return true;
    if (!st->cu.loaded || st->cu.is_mock)
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "XFORM_STATIC_WEIGHTS requires a live CUDA driver");
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_NO_CUDA", "skinny_gemm built without generated PTX overlay");
#else
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) {
        const RtSkinnyCtx *peek = (const RtSkinnyCtx *)st->cu.skinny;
        bool oom = !peek || peek->load_error == RT_CUDA_ERROR_OUT_OF_MEMORY;
        return rt_cgraph_fail(errcode, errbuf, errsz, oom ? "ERR_OOM" : "ERR_UNSUPPORTED",
                              oom ? "XFORM_STATIC_WEIGHTS: out of memory loading skinny PTX module"
                                  : "XFORM_STATIC_WEIGHTS: failed to load skinny PTX module");
    }
    cx->static_weights = enable;
    if (!enable) {
        cx->static_epoch++;
        (void)w8f_sk_reset_km_plans(SK_IO(cx->plans), cx->n_plans);
        if (cx->n_km) rt_sk_km_sweep(st, cx);
    }
    return true;
#endif
}

/* defer_m2_8_nt: the XFORM route has its own packed M=2..8 kernel, the cuBLAS route does not. */
static int rt_sk_gemm_f32(RtState *st, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c, int M, int N, int K, bool tb,
                          int lda, int ldb, int ldc, float alpha, float beta, bool defer_m2_8_nt,
                          char *errcode, char *errbuf, size_t errsz) {
    uint32_t abits = 0, bbits = 0;
    memcpy(&abits, &alpha, 4);
    memcpy(&bbits, &beta, 4);
    RtSkF32Req rq = {rt_sk_f32_mode(), defer_m2_8_nt, (int64_t)a, (int64_t)b, M, N, K, tb, lda, ldb, ldc, abits, bbits};
    RtSkF32Plan pl = {0};
    if (!sk_as_plan_gemm_f32(SK_IN(rq), SK_IO(pl))) return 0;
    RtSkinnyCtx *cx = rt_sk_f32_ctx(st);
    if (!cx) return 0;
    int flags = (int)pl.flags;
    void *gemv[] = {&a, &b, &c, &N, &K, &ldb, &alpha, &beta, &flags};
    void *gemm[] = {&a, &b, &c, &M, &N, &K, &lda, &ldb, &ldc, &alpha, &beta, &flags};
    static const char *const names[2][2] = {{"GEMM(skinny f32 nn)", "GEMM(skinny f32 nt)"},
                                            {"GEMM(skinny f32 gemv nn)", "GEMM(skinny f32 gemv nt)"}};
    return rt_sk_do_launch(st, cx->fn_f32[pl.fn_idx], (unsigned)pl.tiles, 1u, (unsigned)pl.bx, 0u,
                           pl.is_gemv ? gemv : gemm, names[pl.is_gemv][tb], errcode, errbuf, errsz);
}

/* Prefill plan cache (FP32 / BF16, CUBLAS_COMPUTE_32F). */
typedef struct {
    RtLtEntry e;
    const void *pa, *pb;
} RtSkLtDesc;

/* Lt column-major binds W first, row-major X first. K-major copies use NN instead of TN/NT. */
static bool rt_sk_lt_desc(RtState *st, RtSkinnyCtx *cx, const RtSkPlan *p, int kind, CUdeviceptr x,
                          CUdeviceptr w, RtSkLtDesc *d) {
    struct RtCublasLt *lt = st->cublaslt;
    const cudaDataType_t dt = p->dt == DT_BF16 ? CUDA_R_16BF : CUDA_R_32F;
    d->e.op = NULL;
    d->e.first = d->e.second = d->e.out = d->e.transpose_input = NULL;
    int kf = kind | (p->tb << 8) | ((cx->layout_set != NULL) << 9);
    RtSkLtDescPlan g = {0};
    if (!sk_as_plan_lt_desc(kf, p->m, p->n, p->k, SK_IO(g))) return false;
    int32_t ta = (int32_t)g.ta, tb = (int32_t)g.tb_op, order = 1;
    cublasStatus_t s = lt->op_create(&d->e.op, CUBLAS_COMPUTE_32F, CUDA_R_32F);
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(d->e.op, RT_LT_DESC_TRANSA, &ta, sizeof(ta));
    if (s == CUBLAS_STATUS_SUCCESS) s = lt->op_set(d->e.op, RT_LT_DESC_TRANSB, &tb, sizeof(tb));
    RtLtLayout *lays[3] = {&d->e.first, &d->e.second, &d->e.out};
    for (int i = 0; i < 3 && s == CUBLAS_STATUS_SUCCESS; ++i) {
        s = lt->layout_create(lays[i], dt, g.dims[i][0], g.dims[i][1], g.dims[i][2]);
        if (s == CUBLAS_STATUS_SUCCESS && g.row) s = cx->layout_set(*lays[i], 1, &order, sizeof(order));
    }
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_lt_entry_destroy(lt, &d->e);
        memset(d, 0, sizeof(*d));
        return false;
    }
    d->pa = (const void *)(uintptr_t)(g.row ? x : w);
    d->pb = (const void *)(uintptr_t)(g.row ? w : x);
    return true;
}

/* 0 means no lease, not a launch failure. Captures never take the eager stream workspace. */
static int rt_sk_lt_run(RtState *st, const RtSkLtDesc *d, CUdeviceptr y, const RtLtAlgo *algo, size_t bytes,
                        cublasStatus_t *status) {
    struct RtCublasLt *lt = st->cublaslt;
    CUdeviceptr ws = 0;
    if (bytes) {
        if (st->cu.is_capturing)
            ws = rt_lt_claim_graph_workspace(st);
        else {
            char details[256];
            RtLtStreamBufs *bufs = rt_lt_stream_bufs(st, details, sizeof(details));
            ws = bufs ? bufs->workspace : 0;
            rt_lt_warm_graph_workspace(st);
        }
        if (!ws) return 0;
    }
    const float alpha = 1.0f, beta = 0.0f;
    void *out = (void *)(uintptr_t)y;
    *status = lt->matmul(lt->handle, d->e.op, &alpha, d->pa, d->e.first, d->pb, d->e.second, &beta, out, d->e.out,
                         out, d->e.out, algo, (void *)(uintptr_t)ws, bytes, st->cu.stream);
    return *status == CUBLAS_STATUS_SUCCESS ? 1 : -1;
}

/* Default FP32 compute, never TF32. Restore the caller's pedantic policy on all exits. */
static cublasStatus_t rt_sk_classic(RtState *st, const RtSkPlan *p, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                                    CUdeviceptr wt) {
    const float one = 1.0f, zero = 0.0f;
    CublasApi *cb = &st->cublas;
    int M = p->m, N = p->n, K = p->k;
    cublasStatus_t s;
    bool mm = cb->cublasSetMathMode && cb->cublasSetMathMode(cb->handle, CUBLAS_DEFAULT_MATH) == CUBLAS_STATUS_SUCCESS;
    if (p->dt == DT_F32) {
        bool tn = p->tb && !wt;
        s = cb->cublasSgemm_v2(cb->handle, tn ? CUBLAS_OP_T : CUBLAS_OP_N, CUBLAS_OP_N, N, M, K, &one,
                               (const float *)(uintptr_t)(wt ? wt : w), tn ? K : N, (const float *)(uintptr_t)x, K,
                               &zero, (float *)(uintptr_t)y, N);
    } else
        s = cb->cublasGemmEx(cb->handle, CUBLAS_OP_T, CUBLAS_OP_N, N, M, K, &one, (const void *)(uintptr_t)w,
                             CUDA_R_16BF, K, (const void *)(uintptr_t)x, CUDA_R_16BF, K, &zero, (void *)(uintptr_t)y,
                             CUDA_R_16BF, N, CUBLAS_COMPUTE_32F, CUBLAS_GEMM_DEFAULT_TENSOR_OP);
    if (mm && cb->cublasSetMathMode(cb->handle, CUBLAS_PEDANTIC_MATH) != CUBLAS_STATUS_SUCCESS) {
        st->poisoned = true;
        return (cublasStatus_t)14;
    }
    return s;
}

/* A null descriptor times classic cuBLAS, optionally with a K-major weight. */
typedef struct {
    RtState *st;
    RtSkinnyCtx *cx;
    RtSkPlan *plan;
    CUdeviceptr x, w, y;
    uint64_t deadline;
    RtLtPreference pref;
    bool force;
} RtSkSearch;
typedef struct {
    const RtSkLtDesc *desc;
    const RtLtAlgo *algo;
    size_t bytes;
    CUdeviceptr wt;
} RtSkCandidate;

static bool rt_sk_launch_cand(const RtSkSearch *s, RtSkCandidate c) {
    RtState *st = s->st;
    cublasStatus_t rc;
    if (!c.desc) rc = rt_sk_classic(st, s->plan, s->x, s->w, s->y, c.wt);
    else if (!rt_sk_lt_run(st, c.desc, s->y, c.algo, c.bytes, &rc)) return false;
    if (rc != CUBLAS_STATUS_SUCCESS && rc != (cublasStatus_t)15) st->poisoned = true;
    return rc == CUBLAS_STATUS_SUCCESS;
}

/* Cold samples flush L2 before each launch, including an untimed warmup. ABBA bursts instead
 * use one event pair for the entire batch. Never wait on a GPU event past the search deadline. */
static float rt_sk_time(const RtSkSearch *s, RtSkCandidate c, int burst, float prune) {
    RtState *st = s->st;
    RtSkinnyCtx *cx = s->cx;
    CudaApi *cu = &st->cu;
    float total = 0;
    for (int i = burst ? SK_TUNE_REPS : 0; i <= SK_TUNE_REPS; ++i) {
        if (!rt_lt_budget_left(s->deadline)) return INFINITY;
        if (!burst && cx->flush && cu->cuMemsetD8Async(cx->flush, (unsigned char)i, SK_FLUSH_BYTES, cu->stream) != CUDA_SUCCESS)
            goto fault;
        if (i && cu->cuEventRecord(cx->ev0, cu->stream) != CUDA_SUCCESS) goto fault;
        for (int j = 0; j < (burst ? burst : 1); ++j)
            if (!rt_sk_launch_cand(s, c)) return INFINITY;
        if (!i) continue;
        if (cu->cuEventRecord(cx->ev1, cu->stream) != CUDA_SUCCESS) goto fault;
        if (!rt_lt_wait_event(st, cx->ev1, s->deadline)) return INFINITY;
        float ms = 0;
        if (cu->cuEventElapsedTime(&ms, cx->ev0, cx->ev1) != CUDA_SUCCESS) goto fault;
        if (!isfinite(ms)) return INFINITY;
        if (burst) return ms > 0 ? ms / (float)burst : INFINITY;
        if (i == 1 && ms > prune) return ms;
        total += ms;
    }
    return total > 0 ? total / SK_TUNE_REPS : INFINITY;
fault:
    st->poisoned = true;
    return INFINITY;
}

static float rt_sk_time_classic(const RtSkSearch *s, CUdeviceptr wt) {
    return rt_sk_time(s, (RtSkCandidate){.wt = wt}, 0, INFINITY);
}

/* Static copies are keyed by slot generation, epoch, base pointer and shape. */
static void rt_sk_km_sweep_or_evict(RtState *st, RtSkinnyCtx *cx, int evict_idx) {
    if (cx->n_km <= 0) return;
    CUdeviceptr freed[SK_KMAJOR_SLOTS];
    RtW8fSkIo io = {cx->n_km, cx->static_weights ? 1 : 0, (int64_t)cx->static_epoch, evict_idx, RT_MAX_SLOTS, 0, 0, 0};
    if (w8f_sk_km_sweep_slots(SK_IO(cx->km), SK_IO(cx->km_keys), SK_IN(st->slots), SK_IO(freed), SK_IO(io))) return;
    for (int64_t i = 0; i < io.v1; ++i) rt_sk_free_buf(st, freed[i]);
    cx->n_km = (int)io.v0;
    if (io.v2) (void)sk_as_km_ht_sync(SK_IN(cx->km_keys), SK_IO(cx->km_ht), -(int64_t)cx->n_km - 1);
}

static void rt_sk_km_sweep(RtState *st, RtSkinnyCtx *cx) {
    if (!st->cu.is_capturing && !rt_lt_graphs_live(st)) rt_sk_km_sweep_or_evict(st, cx, -1);
}

static RtSkKmajor *rt_sk_km_find(RtState *st, RtSkinnyCtx *cx, int slot, CUdeviceptr w, int N, int K) {
    if (slot <= 0 || slot >= RT_MAX_SLOTS || !st->slots[slot].in_use || st->slots[slot].dev_ptr != w) return NULL;
    RtSkKmKey tgt = {slot, (int64_t)st->slots[slot].gen, (int64_t)cx->static_epoch, (int64_t)w, N, K};
    int64_t idx = sk_as_km_find(SK_IN(cx->km_keys), SK_IN(cx->km_ht), SK_IN(tgt));
    return idx >= 0 ? &cx->km[idx] : NULL;
}

static RtSkKmajor *rt_sk_km_build(RtState *st, RtSkinnyCtx *cx, int slot, CUdeviceptr w, int N, int K) {
    struct RtCublasLt *lt = st->cublaslt;
    if (slot <= 0 || slot >= RT_MAX_SLOTS || !st->slots[slot].in_use || st->slots[slot].dev_ptr != w ||
        st->cu.is_capturing || cx->n_km >= SK_KMAJOR_SLOTS || !st->cu.cuMemGetInfo_v2) return NULL;
    size_t fr = 0, total = 0;
    RtW8fSkIo bo = {0};
    if (st->cu.cuMemGetInfo_v2(&fr, &total) != CUDA_SUCCESS ||
        !w8f_sk_km_build_plan(0, cx->n_km, N, K, (int64_t)fr, SK_IO(bo)))
        return NULL;
    size_t bytes = (size_t)bo.v0;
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
    if (s != CUBLAS_STATUS_SUCCESS || rt_cuda_sync(st) != CUDA_SUCCESS) {
        if (s == CUBLAS_STATUS_SUCCESS || s != (cublasStatus_t)15) st->poisoned = true;
        rt_sk_free_buf(st, wt);
        return NULL;
    }
    int idx = cx->n_km++;
    uint64_t gen = st->slots[slot].gen, epoch = cx->static_epoch;
    cx->km[idx] = (RtSkKmajor){.slot = slot, .gen = gen, .epoch = epoch, .w = w, .wt = wt, .n = N, .k = K};
    cx->km_keys[idx] = (RtSkKmKey){slot, (int64_t)gen, (int64_t)epoch, (int64_t)w, N, K};
    (void)sk_as_km_ht_sync(SK_IN(cx->km_keys), SK_IO(cx->km_ht), idx);
    return &cx->km[idx];
}

/* Returns split-K count (> 1) iff algo is an active RT_LT_RED_INPLACE split-K algorithm, else 0. */
static int rt_sk_algo_f32_inplace_splitk(const struct RtCublasLt *lt, const RtLtAlgo *algo) {
    if (!lt || !lt->algo_cfg_get || !algo) return 0;
    uint32_t red = 0;
    int32_t splitk = 1;
    size_t got = 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &got) != CUBLAS_STATUS_SUCCESS ||
        red != (uint32_t)RT_LT_RED_INPLACE ||
        lt->algo_cfg_get(algo, RT_LT_ALGO_SPLITK_NUM, &splitk, sizeof(splitk), &got) != CUBLAS_STATUS_SUCCESS ||
        splitk <= 1)
        return 0;
    return (int)splitk;
}

static inline RtW8fSkIo rt_sk_prefill_query(int64_t kind, int64_t calls, RtDtype dt, int m, int wslot,
                                            uint64_t budget_ns, int64_t flags) {
    RtW8fSkIo in = {kind, calls, (int64_t)dt, m, wslot, (int64_t)budget_ns, flags, 0}, out = {0};
    if (w8f_sk_prefill_plan(SK_IN(in), SK_IO(out)) != 0)
        return (RtW8fSkIo){0};
    return out;
}

/* The same 96-byte Lt records and workspace limit are used by the FP8 tuner. The collector
 * bounds malformed driver counts, retains order and applies the ABBA limit before filtering. */
typedef struct { int64_t first, count; uint8_t ids[64]; } RtSkTrials;
static int rt_sk_lt_heur(const RtSkSearch *s, const RtSkLtDesc *d, RtLtHeuristic *hs, int cap, RtSkTrials *out) {
    struct RtCublasLt *lt = s->st->cublaslt;
    RtLtPreference ps[] = {s->pref, lt->pref};
    int n = 0;
    for (int i = 0; i < (s->pref == lt->pref ? 1 : 2) && n <= 0; ++i)
        if (lt->heuristic(lt->handle, d->e.op, d->e.first, d->e.second, d->e.out, d->e.out, ps[i], cap, hs, &n) !=
            CUBLAS_STATUS_SUCCESS) n = 0;
    (void)w8a_fp8_tune_collect((const uint8_t *)hs, cap * (int64_t)sizeof(*hs), n, cap == 16 ? 8 : cap, 1,
                               RT_LT_WORKSPACE_BYTES, SK_IO(*out));
    return n;
}

static void rt_sk_accept(RtSkPlan *plan, int kind, const RtLtHeuristic *h) {
    plan->kind = kind;
    plan->algo = h->algo;
    plan->ws = h->workspace_size;
}

static void rt_sk_tune_kind(const RtSkSearch *s, int kind, CUdeviceptr w, float *best) {
    RtState *st = s->st;
    RtSkLtDesc d;
    if (!rt_sk_lt_desc(st, s->cx, s->plan, kind, s->x, w, &d)) return;
    RtLtHeuristic hs[SK_LT_CANDIDATES];
    RtSkTrials trials;
    rt_sk_lt_heur(s, &d, hs, SK_LT_CANDIDATES, &trials);
    for (int i = 0; i < trials.count && !st->poisoned && rt_lt_budget_left(s->deadline); ++i) {
        const RtLtHeuristic *h = &hs[trials.ids[i]];
        RtSkCandidate c = {&d, &h->algo, h->workspace_size, 0};
        if (s->force) {
            if (!rt_sk_algo_f32_inplace_splitk(st->cublaslt, c.algo) || !rt_sk_launch_cand(s, c)) continue;
            if (st->cu.cuEventRecord(s->cx->ev1, st->cu.stream) != CUDA_SUCCESS ||
                !rt_lt_wait_event(st, s->cx->ev1, s->deadline)) break;
            rt_sk_accept(s->plan, kind, h);
            break;
        }
        float ms = rt_sk_time(s, c, 0, *best * 1.25f);
        if (ms < *best) {
            *best = ms;
            rt_sk_accept(s->plan, kind, h);
        }
    }
    rt_lt_entry_destroy(st->cublaslt, &d.e);
}

/* Three interleaved rounds. Each side contributes six positive binary32 event samples. */
static float rt_sk_abba_ratio(const RtSkSearch *s, RtSkCandidate a, RtSkCandidate b, int reps) {
    float times[2][6];
    for (int i = 0; i < 12; ++i) {
        int side = ((i + 1) >> 1) & 1;
        float ms = rt_sk_time(s, side ? b : a, reps, INFINITY);
        if (!isfinite(ms) || s->st->poisoned) return 0;
        times[side][i / 4 * 2 + (i % 4 >= 2)] = ms;
    }
    (void)sk_as_sort6_u32(SK_IO(times[0]));
    (void)sk_as_sort6_u32(SK_IO(times[1]));
    return (times[0][2] + times[0][3]) / (times[1][2] + times[1][3]);
}

static bool rt_sk_tune_bf16_abba(const RtSkSearch *s) {
    RtState *st = s->st;
    RtSkPlan *p = s->plan;
    RtSkLtDesc col, inc = {0};
    bool confirmed = false;
    RtSkCandidate a = {0}, winner = {0};
    if (!rt_sk_lt_desc(st, s->cx, p, SK_PLAN_LT_COL, s->x, s->w, &col)) return false;
    if (p->kind == SK_PLAN_LT_COL || p->kind == SK_PLAN_LT_ROW) {
        if (!rt_sk_lt_desc(st, s->cx, p, p->kind, s->x, s->w, &inc)) goto done;
        a = (RtSkCandidate){&inc, &p->algo, p->ws, 0};
    }
    RtLtHeuristic hs[16];
    RtSkTrials trials;
    if (rt_sk_lt_heur(s, &col, hs, 16, &trials) <= 0 || !isfinite(rt_sk_time(s, a, 2, INFINITY))) goto done;
    int reps = (int)sk_as_abba_reps(p->m, p->n, p->k), win = -1;
    float best = 1.012f;
    for (int i = 0; i < trials.count && !st->poisoned && rt_lt_budget_left(s->deadline); ++i) {
        int j = trials.ids[i];
        RtSkCandidate b = {&col, &hs[j].algo, hs[j].workspace_size, 0};
        if (!isfinite(rt_sk_time(s, b, 1, INFINITY))) continue;
        float gain = rt_sk_abba_ratio(s, a, b, reps);
        if (gain > best) {
            best = gain;
            win = j;
            winner = b;
        }
    }
    if (win >= 0 && !st->poisoned && rt_lt_budget_left(s->deadline) && rt_sk_abba_ratio(s, a, winner, reps) > 1.010f) {
        rt_sk_accept(p, SK_PLAN_LT_COL, &hs[win]);
        confirmed = true;
    }
done:
    rt_lt_entry_destroy(st->cublaslt, &inc.e);
    rt_lt_entry_destroy(st->cublaslt, &col.e);
    return confirmed;
}

/* Warm the shared no-workspace fallback before any capture. */
static void rt_sk_seed_shared(const RtSkSearch *s, const RtSkRecipe *r) {
    const RtSkPlan *p = s->plan;
    RtSlot slots[3];
    CUdeviceptr ptrs[] = {s->x, s->w, s->y};
    for (int i = 0; i < 3; ++i)
        slots[i] = (RtSlot){.dtype = p->dt, .numel = r->elements[i], .nbytes = (size_t)r->elements[i] * r->es,
                            .is_cuda = true, .dev_ptr = ptrs[i]};
    char details[256];
    if (rt_cublaslt_gemm(s->st, slots, slots + 1, slots + 2, p->m, p->n, p->k, false, p->tb, p->k, r->ldb, p->n,
                         details, sizeof(details)) < 0) s->st->poisoned = true;
}

/* Re-time the winning formulation and a fresh classic baseline under the confirmation budget. */
static float rt_sk_confirm(RtSkSearch *s, const RtSkKmajor *km, bool uses_km) {
    const RtSkPlan *p = s->plan;
    if (p->kind == SK_PLAN_KMAJOR) return rt_sk_time_classic(s, km->wt);
    RtSkLtDesc d;
    if (!rt_sk_lt_desc(s->st, s->cx, p, p->kind, s->x, uses_km ? km->wt : s->w, &d)) return INFINITY;
    float ms = rt_sk_time(s, (RtSkCandidate){&d, &p->algo, p->ws, 0}, 0, INFINITY);
    rt_lt_entry_destroy(s->st->cublaslt, &d.e);
    return ms;
}

static void rt_sk_tune(RtState *st, RtSkinnyCtx *cx, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y, RtSkPlan *p, int slot) {
    struct RtCublasLt *lt = st->cublaslt;
    p->tuned = true;
    if (!st->cu.has_batch_events || !st->cu.cuEventElapsedTime || !lt->event_query ||
        (!cx->ev0 && st->cu.cuEventCreate(&cx->ev0, 0) != CUDA_SUCCESS) ||
        (!cx->ev1 && st->cu.cuEventCreate(&cx->ev1, 0) != CUDA_SUCCESS)) return;
    if (!cx->layout_set_probed) {
        cx->layout_set_probed = true;
        cx->layout_set = dlsym(lt->lib, "cublasLtMatrixLayoutSetAttribute");
    }
    if (!cx->flush) {
        if (st->cu.cuMemAlloc_v2(&cx->flush, SK_FLUSH_BYTES) == CUDA_SUCCESS) st->cuda_allocs++;
        else cx->flush = 0;
    }
    const char *env = getenv("ALIEN_ML_SK_TUNE_BUDGET_MS");
    uint64_t budget = (uint64_t)sk_as_parse_budget_ns(SK_TEXT(env));
    const char *force = getenv("ALIEN_ML_SK_PREFER_F32_INPLACE");
    int fl = 1 | (sk_as_prefer_inplace(SK_TEXT(force)) ? 8 : 0) | (lt->pref16 ? 16 : 0);
    fl |= rt_gemm_fp32_reduction() ? 32 : 0;
    RtW8fSkIo po = rt_sk_prefill_query(0, 0, p->dt, p->m, slot, budget, fl);
    RtSkSearch s = {st, cx, p, x, w, y, 0, (po.v3 & 8) ? lt->pref16 : lt->pref, (po.v3 & 4) != 0};
    RtSkRecipe recipe;
    bool abba = sk_as_abba_eligible(p->dt, (const uint8_t *)st->sm_arch, (int64_t)strlen(st->sm_arch), p->m, p->n, p->k) != 0;
    int kf = SK_PLAN_LT_COL | (p->tb << 8) | ((cx->layout_set != NULL) << 9) | ((p->dt == DT_BF16) << 10) |
             (s.force << 11) | (abba << 12) | (cx->static_weights << 13) | ((slot > 0) << 14);
    if (!sk_as_plan_lt_desc(kf, p->m, p->n, p->k, SK_IO(recipe))) return;
    uint64_t now = rt_lt_monotonic_ns();
    if (!now || st->cu.cuEventRecord(cx->ev0, st->cu.stream) != CUDA_SUCCESS) return;
    if (!rt_lt_wait_event(st, cx->ev0, now + po.v4)) {
        p->tuned = st->poisoned || ++p->tries >= SK_TUNE_TRIES;
        return;
    }
    rt_sk_seed_shared(&s, &recipe);
    if (st->poisoned) return;
    s.deadline = rt_lt_monotonic_ns() + budget;
    if (!cx->clock_warmed) {
        uint64_t end = rt_lt_monotonic_ns() + UINT64_C(80000000);
        if (end > s.deadline) end = s.deadline;
        while (!st->poisoned && rt_lt_budget_left(end) && isfinite(rt_sk_time_classic(&s, 0))) {}
        cx->clock_warmed = true;
        if (st->poisoned) return;
        s.deadline = rt_lt_monotonic_ns() + budget;
    }
    float base = INFINITY;
    if (!s.force) {
        if (!isfinite(rt_sk_time_classic(&s, 0))) return;
        base = rt_sk_time_classic(&s, 0);
        if (!isfinite(base) || st->poisoned) return;
    }
    float best = base * 0.995f;
    p->kind = SK_PLAN_CLASSIC;
    RtSkKmajor *km = NULL;
    bool built = false, confirmed = false;
    for (uint64_t steps = recipe.steps; steps && !st->poisoned; steps >>= 8) {
        int kind = steps & 255;
        if (kind == SK_TRIAL_ABBA) {
            if (rt_lt_budget_left(s.deadline)) confirmed = rt_sk_tune_bf16_abba(&s);
            break;
        }
        if (kind >= SK_PLAN_KMAJOR && !km) {
            km = rt_sk_km_find(st, cx, slot, w, p->n, p->k);
            if (!km) built = (km = rt_sk_km_build(st, cx, slot, w, p->n, p->k)) != NULL;
            if (!km) break;
        }
        if (kind == SK_PLAN_KMAJOR) {
            float ms = rt_sk_time_classic(&s, km->wt);
            if (ms < best) {
                best = ms;
                p->kind = kind;
                p->ws = 0;
            }
        } else rt_sk_tune_kind(&s, kind, km ? km->wt : w, &best);
        if (s.force && p->kind != SK_PLAN_CLASSIC) break;
    }
    if (st->poisoned) return;
    po = rt_sk_prefill_query(p->kind, 0, p->dt, p->m, slot, budget, fl);
    if (p->kind != SK_PLAN_CLASSIC && !s.force && !confirmed) {
        s.deadline = rt_lt_monotonic_ns() + po.v5;
        float again = rt_sk_confirm(&s, km, po.v3 & 1);
        if (!(again < 0.995f * fminf(base, rt_sk_time_classic(&s, 0)))) p->kind = SK_PLAN_CLASSIC;
    }
    if (p->kind == SK_PLAN_CLASSIC) po.v3 = 0;
    p->f32_inplace_splitk = p->dt == DT_F32 && (po.v3 & 2) ? rt_sk_algo_f32_inplace_splitk(lt, &p->algo) : 0;
    if (built && !(po.v3 & 1)) rt_sk_km_sweep_or_evict(st, cx, (int)(km - cx->km));
}

/* A captured classic launch temporarily binds the graph-private workspace. */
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
        s = (cublasStatus_t)14;
    }
    if (s != CUBLAS_STATUS_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return rt_sk_fail_i(errcode, errbuf, errsz, "ERR_CUDA", "XFORM_GEMM classic plan failed: status", (int)s);
    }
    st->cublas_calls++;
    return 1;
}

/* A cold capture always defers. The prefill leaf owns the hot-call threshold and route. */
static int rt_sk_prefill(RtState *st, RtDtype dt, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y, int M, int N, int K,
                         bool tb, int wslot, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    RtSkPrefillReq pr = {M, dt, tb, st->tf32, st->deterministic, lt && lt->handle, lt && lt->plain_enabled,
                         st->cublas.loaded, st->cublas.cublasGemmEx != NULL, (int64_t)(x | w | y), st->plan_warmup_dry, N, K};
    if (!sk_as_prefill_eligible(SK_IN(pr))) return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return 0;
    RtSkPlanKey key = {M, N, K, dt, tb};
    int idx = (int)sk_as_plan_find(SK_IN(cx->plan_keys), SK_IN(cx->plan_ht), SK_IN(key));
    if (idx < 0) {
        if (st->cu.is_capturing || cx->n_plans >= SK_PLAN_SLOTS) return 0;
        idx = cx->n_plans;
        cx->plan_keys[idx] = key;
        if (sk_as_plan_ht_put(SK_IN(cx->plan_keys), SK_IO(cx->plan_ht), idx)) return 0;
        cx->plans[idx] = (RtSkPlan){.m = M, .n = N, .k = K, .kind = SK_PLAN_DEFER, .tb = tb, .dt = dt};
        ++cx->n_plans;
    }
    RtSkPlan *plan = &cx->plans[idx];
    int fl = plan->tuned | (st->cu.is_capturing << 1) | (cx->static_weights << 2);
    RtW8fSkIo ao = rt_sk_prefill_query(plan->kind, plan->calls, dt, M, wslot, 0, fl);
    plan->calls = (int)ao.v1;
    if (ao.v0) {
        rt_sk_tune(st, cx, x, w, y, plan, wslot);
        if (st->poisoned) {
            (void)rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA fault while timing prefill GEMM plans");
            return -1;
        }
        ao = rt_sk_prefill_query(plan->kind, plan->calls, dt, M, wslot, 0, fl | 1);
    }
    if (ao.v2 == 0) return 0;
    RtSkKmajor *km = NULL;
    if (ao.v2 == 2 || ao.v2 == 3) {
        km = rt_sk_km_find(st, cx, wslot, w, N, K);
        if (!km) km = rt_sk_km_build(st, cx, wslot, w, N, K);
        if (st->poisoned) {
            (void)rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA fault while building a K-major weight copy");
            return -1;
        }
        if (!km) return 0;
    }
    if (ao.v2 <= 2) {
        int rc = rt_sk_classic_run(st, plan, x, w, y, km ? km->wt : 0, errcode, errbuf, errsz);
        if (rc > 0 && km) rt_sk_cgraph_record_static(st, km->epoch);
        return rc;
    }
    RtSkLtDesc d;
    if (!rt_sk_lt_desc(st, cx, plan, plan->kind, x, km ? km->wt : w, &d)) return 0;
    cublasStatus_t s = CUBLAS_STATUS_SUCCESS;
    int r = rt_sk_lt_run(st, &d, y, &plan->algo, plan->ws, &s);
    rt_lt_entry_destroy(lt, &d.e);
    if (r == 0) return 0;
    if (r < 0) {
        rt_cgraph_mark_failed(st);
        return rt_sk_fail_i(errcode, errbuf, errsz, "ERR_CUDA", "XFORM_GEMM cuBLASLt plan failed: status", (int)s);
    }
    if (km) rt_sk_cgraph_record_static(st, km->epoch);
    if (plan->f32_inplace_splitk > 1) {
        cx->f32_inplace_hits++;
        cx->f32_inplace_last_splitk = plan->f32_inplace_splitk;
    }
    st->cublas_calls++;
    return 1;
}

#undef SK_IN
#undef SK_IO
#undef SK_TEXT
#endif /* ALIEN_ML_RT_CUDA_SKINNY_GEMM_H */
