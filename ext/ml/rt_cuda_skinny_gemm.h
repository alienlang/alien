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
 *   rt_sk_gemm_f32     Strict IEEE FP32 skinny-M GEMM for 1 <= M <= 64 (NT and NN, arbitrary
 *                      alpha/beta/lda/ldb/ldc), routed from both rt_cublas_gemm (GEMM/GEMM_INTO/
 *                      MATMUL and non-cuBLASLt GEMM_EPI fallback; fused bias/ReLU GEMM_EPI tries
 *                      cuBLASLt first) and rt_xf_gemm (XFORM_GEMM). Uses
 *                      in-CTA warp split-K (zero scratch buffers, 100% CUDA Graph capture-safe,
 *                      eagerly pre-loaded at cuBLAS init). Controlled by ALIEN_ML_SKINNY_GEMM
 *                      (0 = off, 1 = auto winning-envelope heuristic [default], 2 = force on).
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
 * Pure-Alien PTX overlay (rt_cuda_skinny_gemm_ptx.h) is emitted at build time by
 * ext/ml/kernels/emit_ml_ptx.aln from ext/ml/kernels/emit_skinny_gemm.aln (PTX 7.4, sm_80+;
 * defines RT_CUDA_SKINNY_PTX[], RT_CUDA_SKINNY_F32_PTX[], and RT_CUDA_BF16_GEMM_SWIGLU_PTX[];
 * 0 .local, 0 spills, 0 bytes stack frame across sm_80..sm_103a).
 * ------------------------------------------------------------------------- */

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_skinny_gemm_ptx.h"
#endif

/* -------------------------------------------------------------------------
 * Session state: module, scratch buffers and the FP32 prefill plan cache.
 * ------------------------------------------------------------------------- */

enum { SK_FN_AM1 = 0, SK_FN_AM2, SK_FN_BF16_W4, SK_FN_BF16_W8, SK_FN_F32, SK_FN_COUNT };
enum {
    SK_F32_FN_GEMV_NT = 0,
    SK_F32_FN_GEMV_NN,
    SK_F32_FN_NT_16X16,
    SK_F32_FN_NN_16X16,
    SK_F32_FN_NT_16X32,
    SK_F32_FN_NN_16X32,
    SK_F32_FN_COUNT
};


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
#define SK_LT_CANDIDATES 64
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
    int m, n, k, kind, calls, tries, f32_inplace_splitk;
    bool tuned, tb;
    RtDtype dt;
    RtLtAlgo algo;
    size_t ws;
} RtSkPlan;

/* K-major (transposed) copy of one FP32 weight [N, K], bound to its slot generation and static-weights epoch. */
typedef struct {
    int slot;
    uint64_t gen;
    uint64_t epoch;
    CUdeviceptr w, wt;
    int n, k;
} RtSkKmajor;

typedef struct {
    CUmodule mod;
    CUfunction fn[SK_FN_COUNT];
    CUmodule mod_f32;
    CUfunction fn_f32[SK_F32_FN_COUNT];
    int f32_load_error;
    CUmodule mod_swiglu;
    CUfunction fn_swiglu;
    CUfunction fn_swiglu_m32;
    CUfunction fn_rope_qkv;
    int swiglu_load_error;
    bool static_weights;
    uint64_t static_epoch;
    uint64_t f32_inplace_hits;
    int f32_inplace_last_splitk;
    uint64_t swiglu_m32_hits;
    bool clock_warmed;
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
    if (p && st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuMemFree_v2) {
        (void)st->cu.cuMemFree_v2(p);
    }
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
        bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
        if (st->cu.loaded && !cap_blocked) {
            if (cx->ev0 && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(cx->ev0);
            if (cx->ev1 && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2(cx->ev1);
            if (cx->mod_swiglu && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod_swiglu);
            if (cx->mod_f32 && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod_f32);
            if (cx->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(cx->mod);
        } else if (cap_blocked) {
            if (cx->mod_swiglu) (void)rt_cublas_defer_stuck_handle((void *)cx->mod_swiglu);
            if (cx->mod_f32) (void)rt_cublas_defer_stuck_handle((void *)cx->mod_f32);
            if (cx->mod) (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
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
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    cx->load_error = -1;
    return NULL;
#else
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
        CUresult fr = st->cu.cuModuleGetFunction(&cx->fn[i], mod, names[i]);
        if (fr != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(mod);
            cx->load_error = fr ? (int)fr : -1;
            return NULL;
        }
    }
    cx->mod = mod;
    return cx;
#endif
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
 * Strict IEEE FP32 skinny-M GEMM (1 <= M <= 64, NT and NN, arbitrary alpha/beta/ld).
 * Controlled by ALIEN_ML_SKINNY_GEMM: 0 = off (cuBLAS baseline), 1 = auto (default), 2 = force on.
 * In-CTA warp split-K requires zero scratch buffers and is 100% CUDA Graph capture/replay safe.
 * ------------------------------------------------------------------------- */
static int rt_sk_f32_mode(void) {
    static int cached = -1;
    int m = __atomic_load_n(&cached, __ATOMIC_RELAXED);
    if (m >= 0) return m;
    const char *v = getenv("ALIEN_ML_SKINNY_GEMM");
    if (!v || !v[0]) m = 1;
    else if (strcmp(v, "0") == 0) m = 0;
    else if (strcmp(v, "2") == 0) m = 2;
    else m = 1;
    __atomic_store_n(&cached, m, __ATOMIC_RELAXED);
    return m;
}

static RtSkinnyCtx *rt_sk_f32_ctx(RtState *st) {
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return NULL;
    if (cx->mod_f32) return cx;
    if (cx->f32_load_error || st->cu.is_capturing) return NULL;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    cx->f32_load_error = -1;
    return NULL;
#else
    static const char *const names[SK_F32_FN_COUNT] = {
        "alien_sk_f32_gemv_nt", "alien_sk_f32_gemv_nn",
        "alien_sk_f32_nt_16x16", "alien_sk_f32_nn_16x16",
        "alien_sk_f32_nt_16x32", "alien_sk_f32_nn_16x32"};
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_SKINNY_F32_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        cx->f32_load_error = r ? (int)r : -1;
        return NULL;
    }
    for (int i = 0; i < SK_F32_FN_COUNT; ++i) {
        if (st->cu.cuModuleGetFunction(&cx->fn_f32[i], mod, names[i]) != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(mod);
            cx->f32_load_error = -1;
            return NULL;
        }
    }
    cx->mod_f32 = mod;
    return cx;
#endif
}

/* Pre-loads the F32 skinny-M and BF16 fused GEMM+SwiGLU modules eagerly outside capture (called
 * from rt_cublas_init) so even a session whose very first GEMM occurs inside CUDA Graph capture
 * uses the exact same kernel as eager execution (preserving bitwise eager == replay parity). */
static RtSkinnyCtx *rt_sk_swiglu_ctx(RtState *st);
static void rt_sk_f32_preinit(RtState *st) {
    if (!st || st->cu.is_capturing) return;
    if (rt_sk_f32_mode() != 0) (void)rt_sk_f32_ctx(st);
    (void)rt_sk_swiglu_ctx(st);
}

#define SK_SWIGLU_SMEM_BYTES (3u * (128u + 160u) * 128u) /* 110592 B */

/* Shared arch predicate for fused BF16 GEMM+SwiGLU (sm_80..sm_99; Blackwell sm_100+ uses cuBLASLt). */
static bool rt_sk_swiglu_arch_ok(const RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->cu.is_mock) return false;
    if (st->sm_arch[0] != 's' || st->sm_arch[1] != 'm' || st->sm_arch[2] != '_') return false;
    char *end = NULL;
    unsigned long sm = strtoul(st->sm_arch + 3, &end, 10);
    return end && end > st->sm_arch + 3 && (*end == '\0' || *end == 'a') && sm >= 80u && sm < 100u;
}

static RtSkinnyCtx *rt_sk_swiglu_ctx(RtState *st) {
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return NULL;
    if (cx->mod_swiglu) return cx;
    if (cx->swiglu_load_error || st->cu.is_capturing) return NULL;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    cx->swiglu_load_error = -1;
    return NULL;
#else
    if (!st->cu.cuDeviceGetAttribute || !st->cu.cuFuncSetAttribute) {
        cx->swiglu_load_error = -1;
        return NULL;
    }
    int major = 0, optin = 0;
    if (st->cu.cuDeviceGetAttribute(&major, 75, st->cu.dev) != CUDA_SUCCESS || major < 8) {
        cx->swiglu_load_error = -2;
        return NULL;
    }
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_BF16_GEMM_SWIGLU_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) {
        cx->swiglu_load_error = r ? (int)r : -1;
        return NULL;
    }
    CUfunction fn_rope = NULL;
    if (st->cu.cuModuleGetFunction(&fn_rope, mod, "alien_sk_rope_qkv_bshd") != CUDA_SUCCESS || !fn_rope) {
        (void)st->cu.cuModuleUnload(mod);
        cx->swiglu_load_error = -3;
        return NULL;
    }
    if (rt_sk_swiglu_arch_ok(st)) {
        CUfunction fn_m32 = NULL;
        if (st->cu.cuModuleGetFunction(&fn_m32, mod, "alien_sk_bf16_gemm_swiglu_m32") == CUDA_SUCCESS && fn_m32)
            cx->fn_swiglu_m32 = fn_m32;
        CUfunction fn_sw = NULL;
        if (st->cu.cuDeviceGetAttribute(&optin, 97, st->cu.dev) == CUDA_SUCCESS &&
            optin >= (int)SK_SWIGLU_SMEM_BYTES &&
            st->cu.cuModuleGetFunction(&fn_sw, mod, "alien_sk_bf16_gemm_swiglu_128x80") == CUDA_SUCCESS && fn_sw &&
            st->cu.cuFuncSetAttribute(fn_sw, CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES,
                                      (int)SK_SWIGLU_SMEM_BYTES) == CUDA_SUCCESS) {
            (void)st->cu.cuFuncSetAttribute(fn_sw, CU_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT, 100);
            cx->fn_swiglu = fn_sw;
        }
    }
    cx->mod_swiglu = mod;
    cx->fn_rope_qkv = fn_rope;
    return cx;
#endif
}

/* Reports whether the fused M<=32 BF16 GEMM+SwiGLU kernel (12 KiB static SMEM) is loaded and ready. */
static int rt_sk_swiglu_m32_avail(RtState *st) {
    if (!rt_sk_swiglu_arch_ok(st)) return 0;
    RtSkinnyCtx *cx = rt_sk_swiglu_ctx(st);
    return (cx && cx->fn_swiglu_m32) ? 1 : 0;
}

/* Reports whether the fused 128x80 BF16 GEMM+SwiGLU kernel (110592 B opt-in SMEM) is loaded and ready. */
static int rt_sk_swiglu_128x80_avail(RtState *st) {
    if (!rt_sk_swiglu_arch_ok(st)) return 0;
    RtSkinnyCtx *cx = rt_sk_swiglu_ctx(st);
    return (cx && cx->fn_swiglu) ? 1 : 0;
}

/* Reports whether any fused BF16 GEMM+SwiGLU kernel (m32 or 128x80) is available on this device. */
static int rt_sk_swiglu_avail(RtState *st) {
    return (rt_sk_swiglu_m32_avail(st) || rt_sk_swiglu_128x80_avail(st)) ? 1 : 0;
}

/* Reports how many DT_F32 prefill launches used a cuBLASLt INPLACE split-K (>1) plan. */
static uint64_t rt_sk_f32_inplace_hits(const RtState *st) {
    const RtSkinnyCtx *cx = st ? (const RtSkinnyCtx *)st->cu.skinny : NULL;
    return cx ? cx->f32_inplace_hits : 0;
}

/* Reports the RT_LT_ALGO_SPLITK_NUM (>1) of the most recent DT_F32 INPLACE split-K launch. */
static int rt_sk_f32_inplace_last_splitk(const RtState *st) {
    const RtSkinnyCtx *cx = st ? (const RtSkinnyCtx *)st->cu.skinny : NULL;
    return cx ? cx->f32_inplace_last_splitk : 0;
}

/* Reports how many fused BF16 GEMM+SwiGLU launches executed the M<=32 kernel. */
static uint64_t rt_sk_swiglu_m32_hits(const RtState *st) {
    const RtSkinnyCtx *cx = st ? (const RtSkinnyCtx *)st->cu.skinny : NULL;
    return cx ? cx->swiglu_m32_hits : 0;
}

/* Fused single-launch GQA prefill NeoX RoPE + V-split in native BSHD layout.
 * Returns 1 (launched), -1 (error), or 0 (caller falls back to 2x XFORM_ROPE_FWD). */
static int rt_sk_rope_qkv_bshd(RtState *st, CUdeviceptr qkv, CUdeviceptr q_out, CUdeviceptr k_out,
                               CUdeviceptr v_out, CUdeviceptr cos_tab, CUdeviceptr sin_tab,
                               int S, int Hq, int Hkv, int Dh, int ld, int pos_off, bool is_bf16,
                               char *errcode, char *errbuf, size_t errsz) {
    if (S < 1 || Hq < 1 || Hkv < 1 || Dh < 2 || (Dh & 1) != 0) return 0;
    int64_t tot_h = (int64_t)Hq + 2 * (int64_t)Hkv;
    int64_t gy = (tot_h + 3) / 4;
    if (gy < 1 || gy > 65535) return 0;
    RtSkinnyCtx *cx = rt_sk_swiglu_ctx(st);
    if (!cx || !cx->fn_rope_qkv) return 0;
    int bf = is_bf16 ? 1 : 0;
    void *p[13] = {&qkv, &q_out, &k_out, &v_out, &cos_tab, &sin_tab,
                   &S, &Hq, &Hkv, &Dh, &ld, &pos_off, &bf};
    CUresult r = st->cu.cuLaunchKernel(cx->fn_rope_qkv, (unsigned)S, (unsigned)gy, 1u, 128u, 1u, 1u,
                                       0u, st->cu.stream, p, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "XFORM_ROPE_QKV_BSHD launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Fused BF16 Tensor-Core Gate+Up GEMM + SwiGLU:
 *   Y[M, F] = silu(X[M, K] @ W[0..F, K]^T) * (X[M, K] @ W[F..2F, K]^T).
 * Precision contract: when launched (16 <= M <= 128, K >= 64, K % 64 == 0), SiLU is applied
 * directly to the FP32 GEMM accumulators before final BF16 store (higher intermediate precision,
 * avoiding BF16 overflow/underflow of intermediate gate/up values), whereas the 2-step fallback
 * rounds intermediate gate/up through BF16 scratch before XFORM_SWIGLU_FWD.
 * Returns 1 (launched), -1 (error), or 0 (caller runs GEMM + SwiGLU fallback). */
static int rt_sk_bf16_gemm_swiglu(RtState *st, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                                  int M, int F, int K, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_sk_swiglu_arch_ok(st) || M < 16 || M > 128 || F < 1 || K < 64 || (K & 63) != 0 || ((x | w) & 15u) != 0)
        return 0;
    RtSkinnyCtx *cx = rt_sk_swiglu_ctx(st);
    if (!cx) return 0;
    CUfunction fn = NULL;
    int64_t grid = 0;
    unsigned int smem = 0u;
    bool used_m32 = false;
    if (M <= 32 && cx->fn_swiglu_m32) {
        if ((y & 1u) != 0) return 0;
        fn = cx->fn_swiglu_m32;
        grid = ((int64_t)F + 63) / 64;
        smem = 0u;
        used_m32 = true;
    } else if (cx->fn_swiglu) {
        if ((F & 1) == 0 && (y & 3u) != 0) return 0;
        fn = cx->fn_swiglu;
        grid = (((int64_t)M + 127) / 128) * (((int64_t)F + 79) / 80);
        smem = SK_SWIGLU_SMEM_BYTES;
    } else {
        return 0;
    }
    if (grid < 1 || grid > INT_MAX) return 0;
    void *p[6] = {&x, &w, &y, &M, &F, &K};
    CUresult r = st->cu.cuLaunchKernel(fn, (unsigned)grid, 1u, 1u, 256u, 1u, 1u,
                                       smem, st->cu.stream, p, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "XFORM_GEMM_SWIGLU launch failed: %d", (int)r);
        return -1;
    }
    st->cuda_launches++;
    if (used_m32) cx->swiglu_m32_hits++;
    return 1;
}

/* Records that the currently capturing CUDA Graph depends on a static-weight K-major copy
 * from the given epoch, so CGRAPH_RUN refuses replay if XFORM_STATIC_WEIGHTS is later revoked. */
static void rt_sk_cgraph_record_static(RtState *st, uint64_t epoch) {
    if (!st || !st->cu.is_capturing || st->cu.capturing_gid <= 0 || st->cu.capturing_gid >= RT_MAX_CGRAPHS) return;
    RtCudaGraph *cg = &st->cgraphs[st->cu.capturing_gid];
    cg->uses_static_kmajor = true;
    cg->static_kmajor_epoch = epoch;
}

/* Fails closed before replaying any CUDA Graph whose captured K-major FP32 weights were revoked. */
static bool rt_sk_cgraph_validate(RtState *st, const RtCudaGraph *cg,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!cg || !cg->uses_static_kmajor) return true;
    const RtSkinnyCtx *cx = st ? (const RtSkinnyCtx *)st->cu.skinny : NULL;
    if (!cx || !cx->static_weights || cg->static_kmajor_epoch != cx->static_epoch) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE",
                              "CUDA Graph captured static FP32 weights that were revoked; free and recapture");
    }
    return true;
}

/* Declares (or revokes) static immutable inference weights for this session. When enabled,
 * FP32 M > 8 prefill GEMMs may cache K-major weight copies when NN times faster. When revoked,
 * static_epoch advances (invalidating every prior copy and refusing CGRAPH_RUN on previously
 * captured static-weight graphs) and cached K-major plans are reset so subsequent mutable or
 * re-enabled GEMMs never read stale copies. */
static bool rt_sk_set_static_weights(RtState *st, bool enable, char *errcode, char *errbuf, size_t errsz) {
    if (!st || st->cu.is_capturing) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_INVALID_STATE",
                              "XFORM_STATIC_WEIGHTS cannot be called during CUDA Graph capture");
    }
    if (st->poisoned) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_SESSION_POISONED",
                              "XFORM_STATIC_WEIGHTS: session is poisoned");
    }
    if (!st->is_cuda) return true;
    if (!enable && !st->cu.skinny) return true;
    if (!st->cu.loaded || st->cu.is_mock) {
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                              "XFORM_STATIC_WEIGHTS requires a live CUDA driver");
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_NO_CUDA",
                          "skinny_gemm built without generated PTX overlay");
#else
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) {
        const RtSkinnyCtx *peek = (const RtSkinnyCtx *)st->cu.skinny;
        if (peek && peek->load_error != 0) {
            if (peek->load_error == RT_CUDA_ERROR_OUT_OF_MEMORY) {
                return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM",
                                      "XFORM_STATIC_WEIGHTS: out of memory loading skinny PTX module");
            }
            return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_UNSUPPORTED",
                                  "XFORM_STATIC_WEIGHTS: failed to load skinny PTX module");
        }
        return rt_cgraph_fail(errcode, errbuf, errsz, "ERR_OOM",
                              "XFORM_STATIC_WEIGHTS: failed to allocate static-weights context");
    }
    cx->static_weights = enable;
    if (!enable) {
        cx->static_epoch++;
        for (int i = 0; i < cx->n_plans; ++i) {
            int k = cx->plans[i].kind;
            if (k == SK_PLAN_KMAJOR || k == SK_PLAN_KM_COL || k == SK_PLAN_KM_ROW) {
                cx->plans[i].kind = SK_PLAN_DEFER;
                cx->plans[i].tuned = false;
                cx->plans[i].f32_inplace_splitk = 0;
                cx->plans[i].calls = 0;
                cx->plans[i].ws = 0;
            }
        }
        if (cx->n_km && !st->cu.is_capturing && !rt_lt_graphs_live(st)) {
            for (int i = 0; i < cx->n_km; ++i) rt_sk_free_buf(st, cx->km[i].wt);
            cx->n_km = 0;
        }
    }
    return true;
#endif
}

/* Tight A100 winning-envelope heuristic for auto mode (ALIEN_ML_SKINNY_GEMM=1).
 * Requires K >= 32, K % 4 == 0 (vectorized 16B loads), and N >= 32: M == 1 with tb=1 accepts any
 * N >= 32 (covering large LLM decode projections), while other shapes require N <= 1024 so
 * tiny-N, tiny-K, odd-K scalar-path, and large-compute GEMMs fall back cleanly to cuBLAS. */
static bool rt_sk_f32_should_use(int M, int N, int K, bool tb) {
    if (K < 32 || (K & 3) != 0 || N < 32) return false;
    if (M == 1 && tb) return true;
    if (N > 1024) return false;
    if (M == 1) return K <= 1024;
    if (M < 8) return false;
    if (K > 512) return false;
    if (M > 16 && K > 256 && N > 512) return false;
    if (M == 8 && tb && K < 512) return false;
    return true;
}

static int rt_sk_f32_launch(RtState *st, RtSkinnyCtx *cx, int fn, unsigned gx, unsigned bx, void **params,
                            const char *name, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(cx->fn_f32[fn], gx, 1u, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        if (errcode) snprintf(errcode, 64, "%s", "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", name, (int)r);
        return -1;
    }
    st->cuda_launches++;
    return 1;
}

/* Returns 1 (launched), -1 (launch error), or 0 (caller keeps existing path / cuBLAS).
 * defer_m2_8_nt: true when called from rt_xf_gemm (where legacy rt_sk_gemm M=2..8 NT follows),
 * false when called from rt_cublas_gemm (which has no legacy M=2..8 NT fallback). */
static int rt_sk_gemm_f32(RtState *st, CUdeviceptr a, CUdeviceptr b, CUdeviceptr c, int M, int N, int K, bool tb,
                          int lda, int ldb, int ldc, float alpha, float beta, bool defer_m2_8_nt,
                          char *errcode, char *errbuf, size_t errsz) {
    int mode = rt_sk_f32_mode();
    if (mode == 0 || M < 1 || M > 64 || N < 1 || N > (1 << 30) || K < 1 || K > (1 << 30)) return 0;
    if (mode == 1) {
        if (defer_m2_8_nt) {
            bool packed_nt = tb && lda == K && ldb == K && ldc == N && alpha == 1.0f && beta == 0.0f &&
                             ((a | b) & 15u) == 0 && (K & 3) == 0;
            if (M >= 2 && M <= 8 && packed_nt) return 0;
        }
        if (!rt_sk_f32_should_use(M, N, K, tb)) return 0;
    }
    RtSkinnyCtx *cx = rt_sk_f32_ctx(st);
    if (!cx) return 0;
    int flags = (((a & 15u) == 0 && (lda & 3) == 0) ? 1 : 0) | (((b & 15u) == 0 && (ldb & 3) == 0) ? 2 : 0);
    if (M == 1) {
        int64_t tiles = tb ? ((int64_t)N + 3) / 4 : ((int64_t)N + 7) / 8;
        if (tiles < 1 || tiles > INT_MAX) return 0;
        void *p[9] = {&a, &b, &c, &N, &K, &ldb, &alpha, &beta, &flags};
        return rt_sk_f32_launch(st, cx, tb ? SK_F32_FN_GEMV_NT : SK_F32_FN_GEMV_NN, (unsigned)tiles, 128u, p,
                                tb ? "GEMM(skinny f32 gemv nt)" : "GEMM(skinny f32 gemv nn)", errcode,
                                errbuf, errsz);
    }
    bool use_16x32 = M > 32 && N >= 1024;
    int64_t tm = ((int64_t)M + 15) / 16;
    int64_t tn = use_16x32 ? ((int64_t)N + 31) / 32 : ((int64_t)N + 15) / 16;
    int64_t tiles = tm * tn;
    if (tiles < 1 || tiles > INT_MAX) return 0;
    int fn = use_16x32 ? (tb ? SK_F32_FN_NT_16X32 : SK_F32_FN_NN_16X32)
                       : (tb ? SK_F32_FN_NT_16X16 : SK_F32_FN_NN_16X16);
    unsigned bx = use_16x32 ? 128u : 256u;
    void *p[12] = {&a, &b, &c, &M, &N, &K, &lda, &ldb, &ldc, &alpha, &beta, &flags};
    return rt_sk_f32_launch(st, cx, fn, (unsigned)tiles, bx, p,
                            tb ? "GEMM(skinny f32 nt)" : "GEMM(skinny f32 nn)", errcode, errbuf, errsz);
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
    bool row = kind == SK_PLAN_LT_ROW || kind == SK_PLAN_KM_ROW;
    bool km = !p->tb || kind == SK_PLAN_KM_COL || kind == SK_PLAN_KM_ROW;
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
    if (wt || !p->tb)
        s = cb->cublasSgemm_v2(cb->handle, CUBLAS_OP_N, CUBLAS_OP_N, N, M, K, &one,
                               (const float *)(uintptr_t)(wt ? wt : w), N,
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
                        CUdeviceptr wt, float prune_ms) {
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
        if (i == 1 && ms > prune_ms) return ms;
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
static bool rt_sk_km_valid(RtState *st, const RtSkinnyCtx *cx, const RtSkKmajor *e) {
    const RtSlot *sl = &st->slots[e->slot];
    return e->epoch == cx->static_epoch && sl->in_use && sl->gen == e->gen && sl->dev_ptr == e->w;
}

/* Releases copies whose weight slot was freed/reallocated or whose static epoch was revoked (eager, no live graph). */
static void rt_sk_km_sweep(RtState *st, RtSkinnyCtx *cx) {
    if (st->cu.is_capturing || rt_lt_graphs_live(st)) return;
    for (int i = 0; i < cx->n_km;) {
        if (cx->static_weights && rt_sk_km_valid(st, cx, &cx->km[i])) {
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
        if (e->slot == slot && e->w == w && e->n == N && e->k == K && rt_sk_km_valid(st, cx, e)) return e;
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
    *e = (RtSkKmajor){
        .slot = slot, .gen = st->slots[slot].gen, .epoch = cx->static_epoch, .w = w, .wt = wt, .n = N, .k = K};
    return e;
}

/* Returns split-K count (> 1) iff algo is an active RT_LT_RED_INPLACE split-K algorithm, else 0. */
static int rt_sk_algo_f32_inplace_splitk(const struct RtCublasLt *lt, const RtLtAlgo *algo) {
    if (!lt || !lt->algo_cfg_get || !algo) return 0;
    uint32_t red = 0;
    int32_t splitk = 1;
    size_t got = 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_REDUCTION_SCHEME, &red, sizeof(red), &got) != CUBLAS_STATUS_SUCCESS ||
        red != (uint32_t)RT_LT_RED_INPLACE)
        return 0;
    if (lt->algo_cfg_get(algo, RT_LT_ALGO_SPLITK_NUM, &splitk, sizeof(splitk), &got) != CUBLAS_STATUS_SUCCESS ||
        splitk <= 1)
        return 0;
    return (int)splitk;
}

/* Opt-in sanitizer/test knob: when ALIEN_ML_SK_PREFER_F32_INPLACE=1, DT_F32 M>=256 tuning
 * restricts to RT_LT_RED_INPLACE split-K (>1) candidates even under synccheck/racecheck barrier
 * instrumentation (where split-K measures artificially slower than non-split-K). Off in prod. */
static bool rt_sk_prefer_f32_inplace(void) {
    const char *env = getenv("ALIEN_ML_SK_PREFER_F32_INPLACE");
    return env && env[0] == '1' && env[1] == '\0';
}

/* Times every heuristic candidate of one formulation, keeping the best in *plan / *best. */
static void rt_sk_tune_kind(RtState *st, RtSkinnyCtx *cx, int kind, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                            RtSkPlan *plan, float *best, uint64_t deadline) {
    struct RtCublasLt *lt = st->cublaslt;
    RtSkLtDesc d;
    if (!rt_sk_lt_desc(st, cx, plan, kind, x, w, &d)) return;
    RtLtHeuristic cand[SK_LT_CANDIDATES];
    int count = 0;
    /* DT_F32 reduces in FP32 under every scheme (INPLACE / COMPUTE_TYPE / OUTPUT_TYPE), so
     * exposing RT_LT_RED_ALL for M >= 256 unlocks cuBLASLt's semaphore-ordered INPLACE split-K
     * FP32 kernels (bit-exact across replays) without adding semaphore-memset overhead on small-M
     * graphs; BF16 still obeys rt_gemm_fp32_reduction(). */
    bool force_inplace = (plan->dt == DT_F32 && plan->m >= 256 && rt_sk_prefer_f32_inplace());
    RtLtPreference pref =
        (lt->pref16 && ((plan->dt == DT_F32 && plan->m >= 256) ||
                        (plan->dt == DT_BF16 && !rt_gemm_fp32_reduction())))
            ? lt->pref16
            : lt->pref;
    if (lt->heuristic(lt->handle, d.op, d.a, d.b, d.c, d.c, pref, SK_LT_CANDIDATES, cand, &count) !=
        CUBLAS_STATUS_SUCCESS)
        count = 0;
    if (count == 0 && pref != lt->pref &&
        lt->heuristic(lt->handle, d.op, d.a, d.b, d.c, d.c, lt->pref, SK_LT_CANDIDATES, cand, &count) !=
        CUBLAS_STATUS_SUCCESS)
        count = 0;
    for (int i = 0; i < count && !st->poisoned && rt_lt_budget_left(deadline); ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        if (force_inplace) {
            if (rt_sk_algo_f32_inplace_splitk(lt, &cand[i].algo) <= 1)
                continue;
            cublasStatus_t s = rt_sk_launch_cand(st, &d, x, w, y, &cand[i].algo, cand[i].workspace_size, plan, 0);
            if (s != CUBLAS_STATUS_SUCCESS) {
                if (s != (cublasStatus_t)15) st->poisoned = true;
                continue;
            }
            if (st->cu.cuEventRecord(cx->ev1, st->cu.stream) != CUDA_SUCCESS ||
                !rt_lt_wait_event(st, cx->ev1, deadline))
                break;
            *best = 0.0f;
            plan->kind = kind;
            plan->algo = cand[i].algo;
            plan->ws = cand[i].workspace_size;
            break;
        }
        float ms = rt_sk_time(st, cx, &d, x, w, y, &cand[i].algo, cand[i].workspace_size, plan, deadline, 0,
                              *best * 1.25f);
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
 * (at most SK_TUNE_TRIES times). A candidate must beat classic cuBLAS by 0.5%, and again on a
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
    if (rt_cublaslt_gemm(st, &xs, &ws, &ys, p->m, p->n, p->k, false, p->tb, p->k, p->tb ? p->k : p->n, p->n, details,
                         sizeof(details)) < 0)
        st->poisoned = true; /* a failed launch may be an asynchronous fault */
}

/* Returns the prefill plan-tuning wall-time budget in ns (default SK_TUNE_BUDGET_NS = 2000 ms;
 * opt-in ALIEN_ML_SK_TUNE_BUDGET_MS clamped to [100, 60000] ms for instrumented sanitizer runs). */
static uint64_t rt_sk_tune_budget_ns(void) {
    const char *env = getenv("ALIEN_ML_SK_TUNE_BUDGET_MS");
    if (!env || !env[0]) return SK_TUNE_BUDGET_NS;
    char *end = NULL;
    unsigned long long ms = strtoull(env, &end, 10);
    if (!end || *end != '\0') return SK_TUNE_BUDGET_NS;
    if (ms < 100ull) ms = 100ull;
    if (ms > 60000ull) ms = 60000ull;
    return (uint64_t)ms * UINT64_C(1000000);
}

/* Times n_rep consecutive launches with NO L2 flush (for A-B-B-A head-to-head on large compute-bound GEMMs). */
static float rt_sk_time_burst(RtState *st, RtSkinnyCtx *cx, const RtSkLtDesc *d, CUdeviceptr x, CUdeviceptr w,
                              CUdeviceptr y, const RtLtAlgo *algo, size_t bytes, const RtSkPlan *p,
                              uint64_t deadline, int n_rep) {
    if (!rt_lt_budget_left(deadline)) return INFINITY;
    if (st->cu.cuEventRecord(cx->ev0, st->cu.stream) != CUDA_SUCCESS) { st->poisoned = true; return INFINITY; }
    for (int i = 0; i < n_rep; ++i) {
        cublasStatus_t s = rt_sk_launch_cand(st, d, x, w, y, algo, bytes, p, 0);
        if (s != CUBLAS_STATUS_SUCCESS) {
            if (s != (cublasStatus_t)15) st->poisoned = true;
            return INFINITY;
        }
    }
    if (st->cu.cuEventRecord(cx->ev1, st->cu.stream) != CUDA_SUCCESS) {
        st->poisoned = true;
        return INFINITY;
    }
    if (!rt_lt_wait_event(st, cx->ev1, deadline))
        return INFINITY;
    float ms = 0.0f;
    if (st->cu.cuEventElapsedTime(&ms, cx->ev0, cx->ev1) != CUDA_SUCCESS) {
        st->poisoned = true;
        return INFINITY;
    }
    if (!(ms > 0.0f) || !isfinite(ms))
        return INFINITY;
    return ms / (float)n_rep;
}

static bool rt_sk_tune_bf16_abba(RtState *st, RtSkinnyCtx *cx, CUdeviceptr x, CUdeviceptr w, CUdeviceptr y,
                                 RtSkPlan *plan, uint64_t deadline) {
    struct RtCublasLt *lt = st->cublaslt;
    RtSkLtDesc d_col, d_inc;
    bool has_inc_desc = false;
    bool confirmed = false;
    if (!rt_sk_lt_desc(st, cx, plan, SK_PLAN_LT_COL, x, w, &d_col)) return false;
    if (plan->kind == SK_PLAN_LT_COL || plan->kind == SK_PLAN_LT_ROW) {
        if (!rt_sk_lt_desc(st, cx, plan, plan->kind, x, w, &d_inc)) {
            rt_sk_lt_desc_free(lt, &d_col);
            return false;
        }
        has_inc_desc = true;
    }
    const RtSkLtDesc *inc_d = has_inc_desc ? &d_inc : NULL;
    const RtLtAlgo *inc_algo = has_inc_desc ? &plan->algo : NULL;
    size_t inc_ws = has_inc_desc ? plan->ws : 0;

    RtLtHeuristic cand[16];
    int count = 0;
    RtLtPreference pref = (lt->pref16 && !rt_gemm_fp32_reduction()) ? lt->pref16 : lt->pref;
    if (lt->heuristic(lt->handle, d_col.op, d_col.a, d_col.b, d_col.c, d_col.c, pref, 16, cand, &count) != CUBLAS_STATUS_SUCCESS ||
        count <= 0) {
        if (pref == lt->pref ||
            lt->heuristic(lt->handle, d_col.op, d_col.a, d_col.b, d_col.c, d_col.c, lt->pref, 16, cand, &count) != CUBLAS_STATUS_SUCCESS ||
            count <= 0) {
            if (has_inc_desc) rt_sk_lt_desc_free(lt, &d_inc);
            rt_sk_lt_desc_free(lt, &d_col);
            return false;
        }
    }
    double flops = 2.0 * (double)plan->m * (double)plan->n * (double)plan->k;
    int n_rep = (flops > 1.5e12) ? 3 : ((flops > 3.0e11) ? 5 : 10);
    int lim = count > 8 ? 8 : count;
    float bw = rt_sk_time_burst(st, cx, inc_d, x, w, y, inc_algo, inc_ws, plan, deadline, 2);
    if (!isfinite(bw) || st->poisoned) {
        if (has_inc_desc) rt_sk_lt_desc_free(lt, &d_inc);
        rt_sk_lt_desc_free(lt, &d_col);
        return false;
    }
    int win_i = -1;
    float best_gain = 1.0f;
    for (int i = 0; i < lim && !st->poisoned && rt_lt_budget_left(deadline); ++i) {
        if (cand[i].state != CUBLAS_STATUS_SUCCESS || cand[i].workspace_size > RT_LT_WORKSPACE_BYTES) continue;
        float tw = rt_sk_time_burst(st, cx, &d_col, x, w, y, &cand[i].algo, cand[i].workspace_size, plan, deadline, 1);
        if (!isfinite(tw)) continue;
        float ra[6], rb[6];
        bool ok = true;
        for (int r = 0; ok && r < 3; ++r) {
            ra[r * 2] = rt_sk_time_burst(st, cx, inc_d, x, w, y, inc_algo, inc_ws, plan, deadline, n_rep);
            if (!isfinite(ra[r * 2]) || st->poisoned) { ok = false; break; }
            rb[r * 2] = rt_sk_time_burst(st, cx, &d_col, x, w, y, &cand[i].algo, cand[i].workspace_size, plan, deadline, n_rep);
            if (!isfinite(rb[r * 2]) || st->poisoned) { ok = false; break; }
            rb[r * 2 + 1] = rt_sk_time_burst(st, cx, &d_col, x, w, y, &cand[i].algo, cand[i].workspace_size, plan, deadline, n_rep);
            if (!isfinite(rb[r * 2 + 1]) || st->poisoned) { ok = false; break; }
            ra[r * 2 + 1] = rt_sk_time_burst(st, cx, inc_d, x, w, y, inc_algo, inc_ws, plan, deadline, n_rep);
            if (!isfinite(ra[r * 2 + 1]) || st->poisoned) { ok = false; break; }
        }
        if (st->poisoned) { win_i = -1; break; }
        if (!ok) continue;
        for (int a = 0; a < 6; ++a) for (int b = a + 1; b < 6; ++b) {
            if (ra[a] > ra[b]) { float t = ra[a]; ra[a] = ra[b]; ra[b] = t; }
            if (rb[a] > rb[b]) { float t = rb[a]; rb[a] = rb[b]; rb[b] = t; }
        }
        float gain = (ra[2] + ra[3]) / (rb[2] + rb[3]);
        if (gain > 1.012f && gain > best_gain) {
            best_gain = gain;
            win_i = i;
        }
    }
    if (win_i >= 0 && !st->poisoned && rt_lt_budget_left(deadline)) {
        float ca[6], cb[6];
        bool okc = true;
        for (int r = 0; okc && r < 3; ++r) {
            ca[r * 2] = rt_sk_time_burst(st, cx, inc_d, x, w, y, inc_algo, inc_ws, plan, deadline, n_rep);
            if (!isfinite(ca[r * 2]) || st->poisoned) { okc = false; break; }
            cb[r * 2] = rt_sk_time_burst(st, cx, &d_col, x, w, y, &cand[win_i].algo, cand[win_i].workspace_size, plan, deadline, n_rep);
            if (!isfinite(cb[r * 2]) || st->poisoned) { okc = false; break; }
            cb[r * 2 + 1] = rt_sk_time_burst(st, cx, &d_col, x, w, y, &cand[win_i].algo, cand[win_i].workspace_size, plan, deadline, n_rep);
            if (!isfinite(cb[r * 2 + 1]) || st->poisoned) { okc = false; break; }
            ca[r * 2 + 1] = rt_sk_time_burst(st, cx, inc_d, x, w, y, inc_algo, inc_ws, plan, deadline, n_rep);
            if (!isfinite(ca[r * 2 + 1]) || st->poisoned) { okc = false; break; }
        }
        if (okc && !st->poisoned) {
            for (int a = 0; a < 6; ++a) for (int b = a + 1; b < 6; ++b) {
                if (ca[a] > ca[b]) { float t = ca[a]; ca[a] = ca[b]; ca[b] = t; }
                if (cb[a] > cb[b]) { float t = cb[a]; cb[a] = cb[b]; cb[b] = t; }
            }
            if ((ca[2] + ca[3]) / (cb[2] + cb[3]) > 1.010f) {
                plan->kind = SK_PLAN_LT_COL;
                plan->algo = cand[win_i].algo;
                plan->ws = cand[win_i].workspace_size;
                confirmed = true;
            }
        }
    }
    if (has_inc_desc) rt_sk_lt_desc_free(lt, &d_inc);
    rt_sk_lt_desc_free(lt, &d_col);
    return confirmed;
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
    uint64_t budget_ns = rt_sk_tune_budget_ns();
    uint64_t drain_ns = (budget_ns > SK_TUNE_BUDGET_NS) ? (budget_ns / 2u) : SK_TUNE_DRAIN_NS;
    uint64_t now = rt_lt_monotonic_ns();
    if (!now || st->cu.cuEventRecord(cx->ev0, st->cu.stream) != CUDA_SUCCESS) return;
    if (!rt_lt_wait_event(st, cx->ev0, now + drain_ns)) {
        plan->tuned = st->poisoned || ++plan->tries >= SK_TUNE_TRIES;
        return;
    }
    rt_sk_seed_shared(st, plan, x, w, y);
    if (st->poisoned) return;
    uint64_t deadline = rt_lt_monotonic_ns() + budget_ns;
    /* Bring an idle GPU (e.g. 210 MHz P8) all the way up to P0 boost clock (~80 ms) once per
     * session before timing classic vs cuBLASLt, so cold-clock ramp never skews plan selection. */
    if (!cx->clock_warmed) {
        uint64_t w_end = rt_lt_monotonic_ns() + UINT64_C(80000000);
        if (w_end > deadline) w_end = deadline;
        while (!st->poisoned && rt_lt_budget_left(w_end)) {
            if (!isfinite(rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, 0, INFINITY))) break;
        }
        cx->clock_warmed = true;
        if (st->poisoned) return;
        deadline = rt_lt_monotonic_ns() + budget_ns;
    }
    bool force_inplace = (plan->dt == DT_F32 && plan->m >= 256 && rt_sk_prefer_f32_inplace());
    float classic = INFINITY;
    if (!force_inplace) {
        classic = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, 0, INFINITY);
        if (isfinite(classic)) classic = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, 0, INFINITY);
#ifdef SK_DEBUG
        fprintf(stderr, "[sk] classic %.1f us (batch_events=%d)\n", classic * 1e3f, (int)st->cu.has_batch_events);
#endif
        if (!isfinite(classic) || st->poisoned) return;
    }
    float best = force_inplace ? INFINITY : (classic * 0.995f);
    plan->kind = SK_PLAN_CLASSIC;
    rt_sk_tune_kind(st, cx, SK_PLAN_LT_COL, x, w, y, plan, &best, deadline);
    if (!force_inplace || plan->kind == SK_PLAN_CLASSIC)
        rt_sk_tune_kind(st, cx, SK_PLAN_LT_ROW, x, w, y, plan, &best, deadline);
    bool abba_confirmed = false;
    if (plan->dt == DT_BF16 && strcmp(st->sm_arch, "sm_90") == 0 &&
        (double)plan->m * (double)plan->n * (double)plan->k >= 3.2e10 &&
        !st->poisoned && rt_lt_budget_left(deadline)) {
        abba_confirmed = rt_sk_tune_bf16_abba(st, cx, x, w, y, plan, deadline);
    }
    RtSkKmajor *km = NULL;
    bool built = false;
    if (plan->tb && wslot > 0 && cx->static_weights && plan->dt == DT_F32 && !st->poisoned &&
        (!force_inplace || plan->kind == SK_PLAN_CLASSIC)) {
        km = rt_sk_km_find(st, cx, wslot, w, plan->n, plan->k);
        if (!km) built = (km = rt_sk_km_build(st, cx, wslot, w, plan->n, plan->k)) != NULL;
        if (!force_inplace && km) {
            float ms = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, deadline, km->wt, INFINITY);
            if (ms < best) {
                best = ms;
                plan->kind = SK_PLAN_KMAJOR;
                plan->ws = 0;
            }
        }
        if (km && (!force_inplace || plan->kind == SK_PLAN_CLASSIC))
            rt_sk_tune_kind(st, cx, SK_PLAN_KM_COL, x, km->wt, y, plan, &best, deadline);
        if (km && (!force_inplace || plan->kind == SK_PLAN_CLASSIC))
            rt_sk_tune_kind(st, cx, SK_PLAN_KM_ROW, x, km->wt, y, plan, &best, deadline);
    }
    if (plan->kind == SK_PLAN_CLASSIC || st->poisoned) {
        if (built && !st->poisoned) { /* the probe copy was never captured: drop it */
            rt_sk_free_buf(st, km->wt);
            *km = cx->km[--cx->n_km];
        }
        return;
    }
    if (!force_inplace && !abba_confirmed) {
        RtSkLtDesc d;
        float again = INFINITY;
        uint64_t confirm_ns = (budget_ns > SK_TUNE_BUDGET_NS) ? budget_ns : (budget_ns / 4u);
        uint64_t confirm = rt_lt_monotonic_ns() + confirm_ns;
        bool on_km = plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW;
        if (plan->kind == SK_PLAN_KMAJOR) {
            again = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, confirm, km->wt, INFINITY);
        } else if (rt_sk_lt_desc(st, cx, plan, plan->kind, x, on_km ? km->wt : w, &d)) {
            again = rt_sk_time(st, cx, &d, x, w, y, &plan->algo, plan->ws, plan, confirm, 0, INFINITY);
            rt_sk_lt_desc_free(lt, &d);
        }
        float base = rt_sk_time(st, cx, NULL, x, w, y, NULL, 0, plan, confirm, 0, INFINITY);
        if (!(again < 0.995f * fminf(classic, base))) plan->kind = SK_PLAN_CLASSIC;
    }
    plan->f32_inplace_splitk = 0;
    if (plan->dt == DT_F32 &&
        (plan->kind == SK_PLAN_LT_COL || plan->kind == SK_PLAN_LT_ROW ||
         plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW)) {
        plan->f32_inplace_splitk = rt_sk_algo_f32_inplace_splitk(lt, &plan->algo);
    }
    bool on_km = plan->kind == SK_PLAN_KMAJOR || plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW;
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

static RtSkPlan *rt_sk_plan_find(RtSkinnyCtx *cx, RtDtype dt, int M, int N, int K, bool tb) {
    for (int i = 0; i < cx->n_plans; ++i) {
        RtSkPlan *p = &cx->plans[i];
        if (p->m == M && p->n == N && p->k == K && p->dt == dt && p->tb == tb) return p;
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
                         bool tb, int wslot, char *errcode, char *errbuf, size_t errsz) {
    struct RtCublasLt *lt = st->cublaslt;
    if (M <= 8 || (dt != DT_F32 && dt != DT_BF16) || (!tb && dt != DT_F32) || (dt == DT_F32 && st->tf32) ||
        st->deterministic || !lt || !lt->handle || !lt->plain_enabled || !st->cublas.loaded ||
        (dt == DT_BF16 && !st->cublas.cublasGemmEx) || ((x | w | y) & 255u) || st->plan_warmup_dry)
        return 0;
    RtSkinnyCtx *cx = rt_sk_ctx(st);
    if (!cx) return 0;
    RtSkPlan *plan = rt_sk_plan_find(cx, dt, M, N, K, tb);
    if (!plan) {
        if (st->cu.is_capturing || cx->n_plans >= SK_PLAN_SLOTS) return 0;
        plan = &cx->plans[cx->n_plans++];
        *plan = (RtSkPlan){.m = M, .n = N, .k = K, .kind = SK_PLAN_DEFER, .tb = tb, .dt = dt};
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
    const RtSkKmajor *km_used = NULL;
    if (plan->kind == SK_PLAN_KMAJOR || plan->kind == SK_PLAN_KM_COL || plan->kind == SK_PLAN_KM_ROW) {
        if (!cx->static_weights) return 0;
        RtSkKmajor *km = wslot > 0 ? rt_sk_km_find(st, cx, wslot, w, N, K) : NULL;
        if (!km && wslot > 0) km = rt_sk_km_build(st, cx, wslot, w, N, K);
        if (st->poisoned) {
            if (errcode) snprintf(errcode, 64, "%s", "ERR_SESSION_POISONED");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "CUDA fault while building a K-major weight copy");
            return -1;
        }
        if (!km) return 0;
        if (plan->kind == SK_PLAN_KMAJOR) {
            int cr = rt_sk_classic_run(st, plan, x, w, y, km->wt, errcode, errbuf, errsz);
            if (cr > 0) rt_sk_cgraph_record_static(st, km->epoch);
            return cr;
        }
        wop = km->wt;
        km_used = km;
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
    if (km_used) rt_sk_cgraph_record_static(st, km_used->epoch);
    if (plan->f32_inplace_splitk > 1) {
        cx->f32_inplace_hits++;
        cx->f32_inplace_last_splitk = plan->f32_inplace_splitk;
    }
    st->cublas_calls++;
    return 1;
}

#endif /* ALIEN_ML_RT_CUDA_SKINNY_GEMM_H */
