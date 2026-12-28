#ifndef ALIEN_ML_RT_CUDA_SAMPLING_H
#define ALIEN_ML_RT_CUDA_SAMPLING_H

#include <float.h>
#include <stddef.h>
#include "rt_common.h"

/* Built-in PTX 7.0 On-GPU Token Sampling + Logit Processing + Fused SwiGLU
 * (sm_80+, 0 spills, f32/bf16, stream-ordered & CUDA-Graph capturable).
 * Validation, shape/chunk/workspace/grid planning and the parameter cells of every
 * launch live in freestanding Typed Alien-S leaves: ext/ml/kernels/rt_sampling_leaves.aln. */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_sampling.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_sampling_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_sampling_ptx.h"
#endif

#define SMP_MAX_H            (INT32_MAX - 255)
#define SMP_WS_DYN           ((size_t)1536 * 1024)
#define SMP_WS_SLOTS         (RT_MAX_STREAMS + 2)
#define SMP_NKERNELS         23
#define SMP_PER_THREAD       ((CUstream)(uintptr_t)2u) /* CU_STREAM_PER_THREAD: another stream in each host thread. */

/* The scratch of one stream, or one parked entry of the graveyard. ev is recorded on ev_stream after each use; pending is
 * cleared once it is known to be done. Moving scratch to another stream or freeing it needs only the event, so it does
 * not matter whether the stream still exists. epoch tells a stream from a later one with the same handle. */
typedef struct {
    bool used, captured, pending; /* The table scan reads only the first 64 bytes. */
    uint32_t epoch;
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
    CUdeviceptr tpz;
    size_t tpz_bytes;
    CUevent ev;
    CUstream ev_stream;
    struct RtSmpGraphUses { uint64_t first, last; } uses;
    uint64_t graphs[RT_MAX_CGRAPHS / 64 + 1]; /* Graph slots within uses that captured this scratch. */
    int32_t tpz_rows;
} RtSmpWorkspace;

typedef struct {
    CUmodule mod;
    CUfunction fn[SMP_NKERNELS];
    RtSmpWorkspace wss[SMP_WS_SLOTS];
    RtSmpWorkspace *grave;
    uint32_t epoch; /* Counts stream switches. */
    int n_new;       /* Blocks that the running request replaced, at the end of grave. */
    bool null_graph; /* A graph sampled on the NULL stream, which its sampling_stream cannot show. */
    int n_grave;
    int cap_grave;
} RtCudaSamplingCtx;

typedef struct {
    uint32_t present, dtype, esz, pad;
    int64_t numel;
    uint64_t dev_ptr;
} W4bSmpSlot;

/* op: 0 argmax, 1 top-k/top-p, 2 repetition penalty, 3 SwiGLU forward, 4 SwiGLU backward.
 * flags (op 1): 1 greedy, 2 non-finite temperature, 4 advance step, 8 probs, 16 ids. */
typedef struct {
    uint32_t op, flags;
    int64_t p[3];
    float f[3];
    uint32_t pad0;
    uint64_t rsv0, rsv1;
    W4bSmpSlot slots[5];
    uint64_t ws, tpz, seed;
    int32_t tpz_rows;
    float cexp;
} W4bSmpReq;

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
/* The host reads two plan fields; subflags 4 asks for the top-p state. */
typedef struct {
    uint32_t dti, mode, subflags, shape[9];
    uint64_t dyn, tail[9];
} W4bSmpPlan;

typedef struct {
    uint32_t fn, gx, gy, bx, n, pad;
    uint64_t cell[23];
} W4bSmpLaunch;

typedef struct {
    uint32_t flags, has_tpz;
    uint64_t stream, ws_ptr, ws_bytes;
} W4bSmpWsEnt;

typedef struct {
    uint32_t nslots, is_cap;
    uint64_t cur_stream, need;
    int32_t action, slot_idx;
    uint64_t alloc_bytes, clear_cap_mask;
} W4bSmpWsIo;

_Static_assert(DT_F32 == 0 && DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 && DT_BF16 == 8,
               "W4bSmp RtDtype enum pin");
_Static_assert(SMP_WS_SLOTS <= 64, "SMP_WS_SLOTS must fit in u64 mask");
_Static_assert(sizeof(W4bSmpSlot) == 32 && offsetof(W4bSmpSlot, dtype) == 4 && offsetof(W4bSmpSlot, esz) == 8 &&
               offsetof(W4bSmpSlot, numel) == 16 && offsetof(W4bSmpSlot, dev_ptr) == 24, "W4bSmpSlot layout pin");
_Static_assert(sizeof(W4bSmpReq) == 256 && offsetof(W4bSmpReq, flags) == 4 && offsetof(W4bSmpReq, p) == 8 &&
               offsetof(W4bSmpReq, f) == 32 && offsetof(W4bSmpReq, slots) == 64 && offsetof(W4bSmpReq, ws) == 224 &&
               offsetof(W4bSmpReq, tpz) == 232 && offsetof(W4bSmpReq, seed) == 240 &&
               offsetof(W4bSmpReq, tpz_rows) == 248 && offsetof(W4bSmpReq, cexp) == 252, "W4bSmpReq layout pin");
_Static_assert(sizeof(W4bSmpPlan) == 128 && offsetof(W4bSmpPlan, subflags) == 8 && offsetof(W4bSmpPlan, dyn) == 48,
               "W4bSmpPlan layout pin");
_Static_assert(sizeof(W4bSmpLaunch) == 208 && offsetof(W4bSmpLaunch, gx) == 4 && offsetof(W4bSmpLaunch, gy) == 8 &&
               offsetof(W4bSmpLaunch, bx) == 12 && offsetof(W4bSmpLaunch, n) == 16 && offsetof(W4bSmpLaunch, cell) == 24,
               "W4bSmpLaunch layout pin");
_Static_assert(sizeof(W4bSmpWsEnt) == 32 && offsetof(W4bSmpWsEnt, has_tpz) == 4 &&
               offsetof(W4bSmpWsEnt, stream) == 8 && offsetof(W4bSmpWsEnt, ws_ptr) == 16 &&
               offsetof(W4bSmpWsEnt, ws_bytes) == 24, "W4bSmpWsEnt layout pin");
_Static_assert(sizeof(W4bSmpWsIo) == 48 && offsetof(W4bSmpWsIo, is_cap) == 4 &&
               offsetof(W4bSmpWsIo, cur_stream) == 8 && offsetof(W4bSmpWsIo, need) == 16 &&
               offsetof(W4bSmpWsIo, action) == 24 && offsetof(W4bSmpWsIo, slot_idx) == 28 &&
               offsetof(W4bSmpWsIo, alloc_bytes) == 32 && offsetof(W4bSmpWsIo, clear_cap_mask) == 40,
               "W4bSmpWsIo layout pin");

extern int64_t w4b_smp_grave_next_cap(int64_t n_grave, int64_t cap_grave, int64_t extra);
extern int64_t w4b_smp_ws_pick(const uint8_t *ents, int64_t elen, uint8_t *io, int64_t iolen);
extern int64_t w4b_smp_tpz_plan(int64_t has_tpz, int64_t cur_rows, int64_t b, int64_t is_cap);
extern int64_t w4b_smp_plan_op(const uint8_t *req, int64_t rlen, uint8_t *out, int64_t olen);
extern int64_t w4b_smp_launches(const uint8_t *req, int64_t rlen, const uint8_t *plan, int64_t plen,
                                uint8_t *out, int64_t olen);

/* Kernel name and launch-error label per kernel index; the order is the leaf's. */
static const struct { const char *kernel, *label; } RT_SMP_KERNELS[SMP_NKERNELS] = {
    {"alien_sample_zero_u32", "sampling zero"},
    {"alien_sample_argmax_f32", "SAMPLE_ARGMAX"}, {"alien_sample_argmax_bf16", "SAMPLE_ARGMAX"},
    {"alien_sample_rep_penalty_f32", "SAMPLE_REP_PENALTY"}, {"alien_sample_rep_penalty_bf16", "SAMPLE_REP_PENALTY"},
    {"alien_sample_topk_f32", "SAMPLE_TOPK_TOPP"}, {"alien_sample_topk_bf16", "SAMPLE_TOPK_TOPP"},
    {"alien_sample_topk0_f32", "SAMPLE_TOPK_TOPP"}, {"alien_sample_topk0_bf16", "SAMPLE_TOPK_TOPP"},
    {"alien_sample_general_f32", "SAMPLE_TOPK_TOPP(general)"},
    {"alien_sample_general_bf16", "SAMPLE_TOPK_TOPP(general)"},
    {"alien_sample_tp1_f32", "SAMPLE_TOPK_TOPP(tp1)"}, {"alien_sample_tp1_bf16", "SAMPLE_TOPK_TOPP(tp1)"},
    {"alien_sample_tp2_f32", "SAMPLE_TOPK_TOPP(tp2)"}, {"alien_sample_tp2_bf16", "SAMPLE_TOPK_TOPP(tp2)"},
    {"alien_sample_tp4_f32", "SAMPLE_TOPK_TOPP(tp4)"}, {"alien_sample_tp4_bf16", "SAMPLE_TOPK_TOPP(tp4)"},
    {"alien_swiglu_fwd_v_f32", "SWIGLU_SPLIT_FWD"}, {"alien_swiglu_fwd_v_bf16", "SWIGLU_SPLIT_FWD"},
    {"alien_swiglu_bwd_v_f32", "SWIGLU_SPLIT_BWD"}, {"alien_swiglu_bwd_v_bf16", "SWIGLU_SPLIT_BWD"},
    {"alien_swiglu_fwd_s", "SWIGLU_SPLIT_FWD"}, {"alien_swiglu_bwd_s", "SWIGLU_SPLIT_BWD"}
};

static const char *rt_smp_err_msg(int64_t rc) {
    static const char *const msgs[20] = {
        "ok",
        "temperature must be finite (<= 0 means greedy)",
        "probs/ids outputs need temperature > 0",
        "need 1 <= B <= 65535 and 1 <= V <= 2^31 - 2^23",
        "logits must be a CUDA f32/bf16 slot with numel >= B*V",
        "token output must be a CUDA i32 slot with numel >= B",
        "step must be a CUDA i64/u64 slot (numel >= 1)",
        "top_p must be in (0, 1] (>= 1 disables)",
        "probs and ids outputs go together",
        "probs/ids outputs need 1 <= top_k <= 128 or top-p-only sampling",
        "probs (f32) / ids (i32) need numel >= B * width (width = top_k, or 128 for top-p-only)",
        "SAMPLE_TOPK_TOPP: outputs must not overlap inputs or each other",
        "SAMPLE_ARGMAX: output must not overlap logits",
        "history width exceeds the CUDA index range",
        "history must be a CUDA i32 slot with numel >= B*H",
        "need finite penalties and repetition_penalty > 0",
        "SAMPLE_REP_PENALTY: logits must not overlap history",
        "SWIGLU_SPLIT: gate_up [M,2H], out/dout same CUDA f32|bf16 dtype, layout 0|1",
        "SWIGLU_SPLIT_FWD: out must not overlap gate_up",
        "SWIGLU_SPLIT_BWD: dgate_up must not overlap dout or partially overlap gate_up"
    };
    int64_t idx = -rc;
    return (idx >= 1 && idx <= 19) ? msgs[idx] : "sampling invalid argument";
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static inline void rt_smp_pack_slot(W4bSmpSlot *d, const RtSlot *s) {
    if (s && s->is_cuda && s->dev_ptr) {
        d->present = 1u; d->dtype = (uint32_t)s->dtype;
        d->esz = (uint32_t)rt_dtype_size(s->dtype); d->pad = 0u;
        d->numel = s->numel; d->dev_ptr = (uint64_t)s->dev_ptr;
    } else {
        memset(d, 0, sizeof(*d));
    }
}

/* Clears what the leaves may read and a verb may leave unset: SwiGLU forward has no dout, and probs and ids are
 * optional. Launch inputs are set by rt_smp_exec. */
static inline void rt_smp_req_init(W4bSmpReq *rq, uint32_t op) {
    memset(rq, 0, offsetof(W4bSmpReq, slots));
    rq->op = op;
    rq->slots[1].present = rq->slots[3].present = rq->slots[4].present = 0u;
    rq->slots[1].dev_ptr = rq->slots[3].dev_ptr = rq->slots[4].dev_ptr = 0u;
}

/* True once all work that used w is done. Never waits. A capture needs no answer: it only uses its own stream's scratch. */
static bool rt_smp_done(RtState *st, RtSmpWorkspace *w) {
    if (!w->pending || st->cu.is_capturing) return !w->pending;
    rt_nccl_p2p_resolve(st);
    if (g_nccl_p2p.cuEventQuery && g_nccl_p2p.cuEventQuery(w->ev) == CUDA_SUCCESS) w->pending = false;
    return !w->pending;
}

/* Waits for ev, or for s without one, up to ALIEN_ML_NCCL_TIMEOUT_MS or the teardown deadline. False: the session is
 * poisoned, also if the driver has no query to bound the wait. */
static bool rt_smp_wait(RtState *st, CUstream s, CUevent ev) {
    rt_nccl_p2p_resolve(st);
    if (!rt_p2p_poll_cu(s, ev, rt_nccl_timeout_override(5000), 1, NULL, NULL)) return true;
    st->poisoned = true;
    return false;
}

/* Orders the session stream after every use of w. The per-thread handle never counts as the stream of the last use, as
 * another thread may have run that. False: the session is poisoned. */
static bool rt_smp_order(RtState *st, const RtCudaSamplingCtx *cx, const RtSmpWorkspace *w) {
    const CUstream s = st->cu.stream;
    if (!w->pending || (w->ev_stream == s && w->epoch == cx->epoch && s != SMP_PER_THREAD)) return true;
    return (st->cu.cuStreamWaitEvent && st->cu.cuStreamWaitEvent(s, w->ev, 0u) == CUDA_SUCCESS) ||
           rt_smp_wait(st, NULL, w->ev);
}

/* Records a use of w on the session stream. False: there is no event, also if it could not be queried. */
static bool rt_smp_mark(RtState *st, const RtCudaSamplingCtx *cx, RtSmpWorkspace *w) {
    w->ev_stream = st->cu.stream;
    w->epoch = cx->epoch;
    if (!w->ev) rt_nccl_p2p_resolve(st);
    if (!w->ev && (!rt_has_events(st) || st->cu.cuEventCreate(&w->ev, 2u) != CUDA_SUCCESS)) w->ev = NULL;
    return w->pending = w->ev && st->cu.cuEventRecord(w->ev, st->cu.stream) == CUDA_SUCCESS;
}

/* True if graph slot g captured w. */
static bool rt_smp_captured_by(const RtState *st, const RtSmpWorkspace *w, int g) {
    const uint64_t seq = st->cgraphs[g].cap_seq;
    return w->uses.first && seq >= w->uses.first && seq <= w->uses.last && (w->graphs[g / 64] >> g % 64 & 1u);
}

/* A replay of cg uses all scratch that it captured, on any stream: order it before the launch, record it after. */
static inline bool rt_smp_replay(RtState *st, const RtCudaGraph *cg, bool launched) {
    RtCudaSamplingCtx *cx = st->cu.sampling;
    if (!cx || !(cg->sampling_stream || cx->null_graph)) return true;
    bool all = true;
    for (int i = 0; i < SMP_WS_SLOTS + cx->n_grave; ++i) {
        RtSmpWorkspace *w = i < SMP_WS_SLOTS ? &cx->wss[i] : &cx->grave[i - SMP_WS_SLOTS];
        if (!rt_smp_captured_by(st, w, (int)(cg - st->cgraphs))) continue;
        if (launched) all &= rt_smp_mark(st, cx, w);
        else if (!rt_smp_order(st, cx, w)) return false;
    }
    return all || rt_smp_wait(st, st->cu.stream, NULL);
}

/* The only way to change the session stream, except where a function switches back before it returns and samples nothing in
 * between. A stream can only get the handle of an earlier one after a switch away from that one, or if a DLPack caller
 * passes the current handle again. So scratch from before the last switch is ordered by its event, not by the handle. */
static inline void rt_select_stream(RtState *st, CUstream s) {
    RtCudaSamplingCtx *cx = st->cu.sampling;
    st->cu.stream = s;
    if (cx) cx->epoch++;
}

/* Gives up h: counted with the stuck handles unless rc says that the driver released it. */
static void rt_smp_drop(void *h, CUresult rc) {
    if (rc != CUDA_SUCCESS) (void)rt_cublas_defer_stuck_handle(h);
}

static inline void rt_cuda_sampling_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtCudaSamplingCtx *cx = (RtCudaSamplingCtx *)st->cu.sampling;
    if (!cx) return;
    static const RtDistGroup no_group;
    const CUresult kept = (CUresult)RT_CUDA_ERROR_NOT_READY;
    const int n = SMP_WS_SLOTS + cx->n_grave;
    bool sound = st->cu.loaded && !st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck;
    const int64_t prev = rt_teardown_begin(&no_group, -1); /* One deadline for all events. */
    for (int i = 0; sound && i < n; ++i) {
        RtSmpWorkspace *w = i < SMP_WS_SLOTS ? &cx->wss[i] : &cx->grave[i - SMP_WS_SLOTS];
        sound = rt_smp_done(st, w) || rt_smp_wait(st, NULL, w->ev);
    }
    g_rt_teardown_deadline_ms = prev;
    /* If a kernel may still run, nothing is released. */
    for (int i = 0; st->cu.loaded && i < n; ++i) {
        RtSmpWorkspace *w = i < SMP_WS_SLOTS ? &cx->wss[i] : &cx->grave[i - SMP_WS_SLOTS];
        if (w->ws) rt_smp_drop((void *)(uintptr_t)w->ws, sound ? st->cu.cuMemFree_v2(w->ws) : kept);
        if (w->tpz) rt_smp_drop((void *)(uintptr_t)w->tpz, sound ? st->cu.cuMemFree_v2(w->tpz) : kept);
        if (w->ev) rt_smp_drop((void *)w->ev, sound && st->cu.cuEventDestroy_v2 ? st->cu.cuEventDestroy_v2(w->ev) : kept);
    }
    if (st->cu.loaded && cx->mod)
        rt_smp_drop((void *)cx->mod, sound && st->cu.cuModuleUnload ? st->cu.cuModuleUnload(cx->mod) : kept);
    free(cx->grave);
    free(cx);
    st->cu.sampling = NULL;
    st->cu.sampling_teardown = NULL;
}

static bool rt_smp_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    size_t n = strnlen(msg, errsz);
    if (errcode) strcpy(errcode, code);
    if (errbuf && errsz > 0) {
        n -= n == errsz;
        memcpy(errbuf, msg, n);
        errbuf[n] = '\0';
    }
    return false;
}

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
static RtCudaSamplingCtx *rt_cuda_ensure_sampling(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.sampling) return (RtCudaSamplingCtx *)st->cu.sampling;
    if (!st->is_cuda || !st->cu.loaded) {
        rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "CUDA not initialized");
        return NULL;
    }
    if (st->cu.is_capturing) {
        rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                    "sampling module must be warmed up by one eager call before CUDA Graph capture");
        return NULL;
    }
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sampling built without generated PTX overlay");
    return NULL;
#else
    RtCudaSamplingCtx *cx = (RtCudaSamplingCtx *)calloc(1, sizeof(RtCudaSamplingCtx));
    if (!cx) { rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling ctx alloc failed"); return NULL; }
    CUresult r = st->cu.cuModuleLoadDataEx(&cx->mod, RT_CUDA_SAMPLING_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !cx->mod) {
        free(cx);
        rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuModuleLoadDataEx(sampling) failed: %d", r);
        return NULL;
    }
    for (int i = 0; i < SMP_NKERNELS; ++i) {
        if (st->cu.cuModuleGetFunction(&cx->fn[i], cx->mod, RT_SMP_KERNELS[i].kernel) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuModuleGetFunction(%s) failed", RT_SMP_KERNELS[i].kernel);
            return NULL;
        }
    }
    st->cu.sampling = cx;
    st->cu.sampling_teardown = rt_cuda_sampling_teardown;
    return cx;
#endif
}

static bool rt_smp_launch(RtState *st, CUfunction fn, unsigned gx, unsigned gy, unsigned bx,
                          void **params, const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUresult r = st->cu.cuLaunchKernel(fn, gx, gy, 1u, bx, 1u, 1u, 0, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) return rt_op_errf(errcode, errbuf, errsz, "ERR_CUDA", "%s launch failed: %d", what, r);
    st->cuda_launches++;
    return true;
}

static bool rt_smp_grave_reserve(RtCudaSamplingCtx *cx, int extra) {
    int64_t cap = w4b_smp_grave_next_cap(cx->n_grave, cx->cap_grave, extra);
    if (cap <= 0) return cap == 0;
    RtSmpWorkspace *ng = realloc(cx->grave, (size_t)cap * sizeof(*ng));
    if (!ng) return false;
    cx->grave = ng;
    cx->cap_grave = (int)cap;
    return true;
}

/* Parks a replaced block; the caller has reserved the entry. Its event is recorded with that of the request. */
static void rt_smp_bury(RtCudaSamplingCtx *cx, const RtSmpWorkspace *w, CUdeviceptr p) {
    if (!p) return;
    RtSmpWorkspace *g = &cx->grave[cx->n_grave++];
    *g = *w;
    g->ws = p; g->tpz = 0; g->ev = NULL; g->pending = false;
    cx->n_new++;
}

static bool rt_smp_graph_uses_live(const RtState *st, const RtSmpWorkspace *w) {
    if (!w->uses.first) return false;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        const RtCudaGraph *cg = &st->cgraphs[i];
        if (cg->in_use && cg->cap_seq >= w->uses.first && cg->cap_seq <= w->uses.last &&
            (cg->sampling_stream || rt_smp_captured_by(st, w, i))) return true;
    }
    return false;
}

static bool rt_smp_stream_live(RtState *st, CUstream s) {
    if (s == st->cu.stream) return true;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    if (!ss) return false;
    if (s == ss->default_stream || s == ss->comm_stream) return true;
    for (int i = 1; i < RT_MAX_STREAMS; ++i) {
        if (ss->stream_used[i] && ss->streams[i] == s) return true;
    }
    return false;
}

static bool rt_smp_alloc_zero(RtState *st, RtCudaSamplingCtx *cx, size_t nb, CUdeviceptr *out,
                              const char *what, char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, nb) != CUDA_SUCCESS || !p)
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling cuMemAlloc failed");
    uint64_t nwords = (uint64_t)(nb / 4);
    void *params[2] = { &p, &nwords };
    if (!rt_smp_launch(st, cx->fn[0], (unsigned)((nwords + 255u) / 256u), 1u, 256u, params,
                       what, errcode, errbuf, errsz)) {
        st->cu.cuMemFree_v2(p);
        return false;
    }
    *out = p;
    return true;
}

static bool rt_smp_lost(char *errcode, char *errbuf, size_t errsz) {
    return rt_smp_fail(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "could not order sampling workspace");
}

static bool rt_smp_ws_reserve(RtState *st, RtCudaSamplingCtx *cx, size_t dyn, RtSmpWorkspace **out,
                              char *errcode, char *errbuf, size_t errsz) {
    size_t need = SMP_WS_DYN + dyn;
    int gid = st->cu.capturing_gid;
    if (st->cu.is_capturing && gid != 0 && (gid < 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].cap_seq))
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling requires a managed CUDA Graph capture");
    if (!st->cu.is_capturing) {
        for (int i = 0; i < cx->n_grave;) {
            if (rt_smp_graph_uses_live(st, &cx->grave[i])) { ++i; continue; }
            if (st->poisoned) return rt_smp_fail(errcode, "ERR_SESSION_POISONED", errbuf, errsz, "could not drain sampling workspace");
            if (!rt_smp_done(st, &cx->grave[i])) { ++i; continue; }
            RtSmpWorkspace *g = &cx->grave[i];
            bool freed = !g->ws || st->cu.cuMemFree_v2(g->ws) == CUDA_SUCCESS;
            if (freed) { g->ws = 0; freed = !g->tpz || st->cu.cuMemFree_v2(g->tpz) == CUDA_SUCCESS; }
            if (!freed)
                return rt_smp_fail(errcode, "ERR_CUDA", errbuf, errsz, "could not retire sampling workspace");
            if (g->ev) rt_smp_drop((void *)g->ev, st->cu.cuEventDestroy_v2 ? st->cu.cuEventDestroy_v2(g->ev) : CUDA_SUCCESS);
            cx->grave[i] = cx->grave[--cx->n_grave];
        }
    }
    /* Slots fill in order and stay used, so the leaf never picks one after the first unused slot. A stream takes over a slot
     * with pending work only if there is no other left. */
    W4bSmpWsEnt ents[SMP_WS_SLOTS];
    bool held = false, force = false;
retry:;
    int n_ents = SMP_WS_SLOTS;
    for (int i = 0; i < n_ents; ++i) {
        RtSmpWorkspace *e = &cx->wss[i];
        if (!e->used) { ents[i] = (W4bSmpWsEnt){0}; n_ents = i + 1; break; }
        bool live = rt_smp_stream_live(st, e->stream);
        if (!live && !force && !rt_smp_done(st, e)) live = held = true;
        uint32_t fl = 1u | (e->captured ? 2u : 0u) | ((e->captured && rt_smp_graph_uses_live(st, e)) ? 4u : 0u) |
                      (live ? 8u : 0u);
        ents[i] = (W4bSmpWsEnt){ fl, e->tpz ? 1u : 0u, (uint64_t)(uintptr_t)e->stream, (uint64_t)e->ws, e->ws_bytes };
    }
    W4bSmpWsIo io = { (uint32_t)n_ents, st->cu.is_capturing ? 1u : 0u, (uint64_t)(uintptr_t)st->cu.stream, need, 0, -1, 0, 0 };
    int64_t act = w4b_smp_ws_pick((const uint8_t *)ents, n_ents * (int64_t)sizeof(ents[0]), (uint8_t *)&io, (int64_t)sizeof(io));
    for (int i = 0; i < n_ents; ++i) {
        if ((io.clear_cap_mask >> i) & 1ULL) { cx->wss[i].captured = false; cx->wss[i].uses = (struct RtSmpGraphUses){0}; }
    }
    if (act == -1) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                      "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    if (act < 0 && held && !force) { force = true; goto retry; }
    if (act < 0 || io.slot_idx < 0 || io.slot_idx >= n_ents)
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling workspace table full");
    RtSmpWorkspace *w = &cx->wss[io.slot_idx];
    /* From here to *out = w nothing is launched on w, and its event stays that of the last use. */
    if (act != 3 && !st->cu.is_capturing && !rt_smp_order(st, cx, w)) return rt_smp_lost(errcode, errbuf, errsz);
    if (act < 2) *out = w;
    if (act == 0) {
        if (st->cu.is_capturing) {
            w->captured = true;
            if (gid > 0 && gid < RT_MAX_CGRAPHS) {
                RtCudaGraph *cg = &st->cgraphs[gid];
                cg->sampling_stream = st->cu.stream;
                cx->null_graph |= !st->cu.stream;
                for (int i = 1; i < RT_MAX_CGRAPHS; ++i) /* Slots that later graphs reused. */
                    if (st->cgraphs[i].cap_seq > w->uses.last) w->graphs[i / 64] &= ~(1ULL << i % 64);
                w->graphs[gid / 64] |= 1ULL << gid % 64;
                if (!w->uses.first) w->uses.first = cg->cap_seq;
                w->uses.last = cg->cap_seq;
            }
        }
        return true;
    }
    if (act == 1) { w->used = true; w->stream = st->cu.stream; return true; }
    if ((act == 3 || w->ws) && !rt_smp_grave_reserve(cx, 1))
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
    if (!w->used) { w->used = true; w->stream = st->cu.stream; }
    CUdeviceptr p = 0;
    if (!rt_smp_alloc_zero(st, cx, (size_t)io.alloc_bytes, &p, "sampling workspace zero", errcode, errbuf, errsz))
        return false;
    if (act == 3) { /* Its stream may be gone, so the entry takes the event along. */
        cx->grave[cx->n_grave++] = *w;
        *w = (RtSmpWorkspace){ .used = true };
    }
    rt_smp_bury(cx, w, w->ws);
    w->stream = st->cu.stream;
    w->ws = p;
    w->ws_bytes = (size_t)io.alloc_bytes;
    *out = w;
    if (!w->tpz) { w->captured = false; w->uses = (struct RtSmpGraphUses){0}; }
    return true;
}

static bool rt_smp_tpz_reserve(RtState *st, RtCudaSamplingCtx *cx, RtSmpWorkspace *w, int32_t B,
                               char *errcode, char *errbuf, size_t errsz) {
    int64_t pr = w4b_smp_tpz_plan(w->tpz ? 1 : 0, w->tpz_rows, B, st->cu.is_capturing ? 1 : 0);
    if (pr == 0) return true;
    if (pr < 0) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                   "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    int32_t rows = (int32_t)(pr >> 32);
    size_t nb = (size_t)(pr & 0xFFFFFFFFULL) << 20;
    if (w->tpz && !rt_smp_grave_reserve(cx, 1))
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
    CUdeviceptr p = 0;
    if (!rt_smp_alloc_zero(st, cx, nb, &p, "sampling top-p state zero", errcode, errbuf, errsz)) return false;
    rt_smp_bury(cx, w, w->tpz);
    w->tpz = p; w->tpz_bytes = nb; w->tpz_rows = rows;
    return true;
}

/* Plans a request, reserves its scratch and runs the launches the leaf lays out. Temperature errors come before
 * the module loads. */
static inline __attribute__((always_inline)) bool rt_smp_exec_on(RtState *st, W4bSmpReq *rq, RtSmpWorkspace **ws, char *errcode, char *errbuf, size_t errsz) {
    W4bSmpPlan pl;
    pl.subflags = 0u;
    int64_t rc;
    if ((rq->flags & 3u) && (rq->flags & 26u)) { /* A bad temperature is reported before the module loads. */
        rc = w4b_smp_plan_op((const uint8_t *)rq, (int64_t)sizeof(*rq), (uint8_t *)&pl, (int64_t)sizeof(pl));
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc));
    }
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    rc = w4b_smp_plan_op((const uint8_t *)rq, (int64_t)sizeof(*rq), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc != 0) return rc > 0 || rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc));
    if (rq->op <= 1u) {
        if (st->cu.stream == SMP_PER_THREAD)
            return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                               "sampling requires an explicit CUDA stream, not CU_STREAM_PER_THREAD");
        if (!rt_smp_ws_reserve(st, cx, (size_t)pl.dyn, ws, errcode, errbuf, errsz) ||
            ((pl.subflags & 4u) && !rt_smp_tpz_reserve(st, cx, *ws, (int32_t)rq->p[0], errcode, errbuf, errsz)))
            return false;
        const RtSmpWorkspace *w = *ws;
        rq->ws = (uint64_t)w->ws;
        rq->tpz = (uint64_t)w->tpz;
        rq->tpz_rows = w->tpz_rows;
        if (rq->op == 1u && !(rq->flags & 1u)) rq->cexp = (float)(1.4426950408889634 / (double)rq->f[1]);
    }
    W4bSmpLaunch run[4];
    int64_t span = w4b_smp_launches((const uint8_t *)rq, (int64_t)sizeof(*rq), (const uint8_t *)&pl,
                                    (int64_t)sizeof(pl), (uint8_t *)run, (int64_t)sizeof(run));
    if (span <= 0) return rt_smp_fail(errcode, "ERR_INTERNAL", errbuf, errsz, "sampling launch layout failed");
    W4bSmpLaunch *l = &run[span >> 4];
    for (int64_t left = span & 15; left > 0; --left, ++l) {
        void *params[23]; /* All 23 cells: a fixed multiple of 4 vectorizes, which is cheaper than l->n. */
        uint64_t *cell = l->cell;
        for (int j = 0; j < 20; ++j) params[j] = cell++;
        for (int j = 20; j < 23; ++j) params[j] = &l->cell[j];
        if (!rt_smp_launch(st, cx->fn[l->fn], l->gx, l->gy, l->bx, params,
                           RT_SMP_KERNELS[l->fn].label, errcode, errbuf, errsz)) return false;
    }
    return true;
}

/* Records a request: its scratch w and the blocks it replaced, or one join of the stream if an event is missing. A capture
 * launches nothing, so it records nothing: each replay does. False: the session is poisoned. */
static bool rt_smp_record(RtState *st, RtCudaSamplingCtx *cx, RtSmpWorkspace *w) {
    if (st->cu.is_capturing || st->poisoned) { cx->n_new = 0; return true; }
    bool all = rt_smp_mark(st, cx, w);
    for (; cx->n_new > 0; --cx->n_new) all &= rt_smp_mark(st, cx, &cx->grave[cx->n_grave - cx->n_new]);
    return all || rt_smp_wait(st, st->cu.stream, NULL);
}

/* Runs a request, then records its use of the scratch, also if a launch failed halfway. A request that got no scratch
 * records nothing. */
static bool rt_smp_exec(RtState *st, W4bSmpReq *rq, char *errcode, char *errbuf, size_t errsz) {
    RtSmpWorkspace *w = NULL;
    bool ok = rt_smp_exec_on(st, rq, &w, errcode, errbuf, errsz);
    return w && !rt_smp_record(st, st->cu.sampling, w) ? rt_smp_lost(errcode, errbuf, errsz) : ok;
}
#endif /* ALIEN_ML_HAVE_W4B_LEAVES */

static bool rt_smp_replay_wrong_stream(RtState *st, const char *verb, char **toks, int ntoks) {
    int id;
    if ((strcmp(verb, "CGRAPH_RUN") && strcmp(verb, "CGRAPH_RUN_MANY")) || ntoks < 4 || !rt_parse_int(toks[3], &id))
        return false;
    int slot = rt_cgraph_lookup_slot(st, id);
    CUstream captured = slot ? st->cgraphs[slot].sampling_stream : NULL;
    return captured && captured != st->cu.stream;
}

static bool rt_smp_stream_has_graph(RtState *st, const char *verb, char **toks, int ntoks) {
    const RtCudaStreamsState *ss = st->streams_state;
    int sid;
    if (!ss || strcmp(verb, "STREAM_FREE") || ntoks != 4 || !rt_parse_int(toks[3], &sid) ||
        sid < 1 || sid >= RT_MAX_STREAMS || !ss->stream_used[sid]) return false;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        const RtCudaGraph *cg = &st->cgraphs[i];
        if (cg->in_use && cg->sampling_stream == ss->streams[sid]) return true;
    }
    return false;
}

static bool rt_sampling_argmax(RtState *st, RtSlot *x, RtSlot *out, int32_t B, int32_t V,
                               char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)x; (void)out; (void)B; (void)V;
    return rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sampling requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    W4bSmpReq rq;
    rt_smp_req_init(&rq, 0u);
    rq.p[0] = B;
    rq.p[1] = V;
    rt_smp_pack_slot(&rq.slots[0], x);
    rt_smp_pack_slot(&rq.slots[1], out);
    return rt_smp_exec(st, &rq, errcode, errbuf, errsz);
#endif
}

static bool rt_smp_parse_f32(const char *s, float *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    *out = (float)v;
    return true;
}

static bool rt_smp_parse_seed(const char *s, uint64_t *out) {
    if (s && s[0] == '-') {
        int64_t v = 0;
        if (!rt_parse_i64(s, &v)) return false;
        *out = (uint64_t)v;
        return true;
    }
    return rt_parse_u64(s, out);
}

static RtSlot *rt_smp_slot(RtState *st, const char *tok) {
    uint64_t h = 0;
    if (!rt_parse_u64(tok, &h) || h == 0) return NULL;
    return rt_lookup_handle(st, h);
}

/* Packs n handle tokens into the request slots from slot `at`. */
static inline void rt_smp_req_slots(RtState *st, W4bSmpReq *rq, char **toks, int at, int n) {
    for (int i = 0; i < n; ++i) rt_smp_pack_slot(&rq->slots[at + i], rt_smp_slot(st, toks[i]));
}

/* Inlined, so each literal is copied at a known length. */
static inline __attribute__((always_inline)) int rt_smp_reject(char *errcode, char *errbuf, size_t errsz,
                                                              const char *code, const char *msg) {
    const size_t n = strlen(msg);
    if (n < errsz) {
        strcpy(errcode, code);
        memcpy(errbuf, msg, n + 1);
    } else {
        (void)rt_smp_fail(errcode, code, errbuf, errsz, msg);
    }
    return -1;
}

/* Request op of a verb: 0..4, -1 for an unknown one with our prefix, -2 for any other. The most common verb is compared
 * first. The letters of the prefix are tested in place, so other verbs make at most one library call. */
static int rt_smp_verb_op(const char *verb) {
    if (verb[0] != 'S') return -2;
    if (verb[1] == 'W') {
        if (strncmp(verb, "SWIGLU_SPLIT_", 13) != 0) return -2;
        return strcmp(verb + 13, "FWD") == 0 ? 3 : strcmp(verb + 13, "BWD") == 0 ? 4 : -1;
    }
    if (verb[1] != 'A' || verb[2] != 'M') return -2;
    if (strcmp(verb, "SAMPLE_ARGMAX") == 0) return 0;
    if (verb[3] != 'P' || verb[4] != 'L' || verb[5] != 'E' || verb[6] != '_') return -2;
    if (verb[7] == 'T') return strcmp(verb + 7, "TOPK_TOPP") == 0 ? 1 : -1;
    return verb[7] == 'R' && strcmp(verb + 7, "REP_PENALTY") == 0 ? 2 : -1;
}

static int rt_cuda_sampling_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    const int op = rt_smp_verb_op(verb);
    if (__builtin_expect(op == -2, 0)) return 0; /* Unhinted, clang rates the rest cold and stops inlining into it. */
    payload[0] = '\0';
    if (op < 0) return 0;
    int v0 = 0, v1 = 0, v2 = 0, adv = 1;
    float f0 = 0.0f, f1 = 0.0f, f2 = 0.0f;
    W4bSmpReq rq;
    if (op == 0) {
        if (ntoks != 7 || !rt_parse_int(toks[5], &v0) || !rt_parse_int(toks[6], &v1))
            return rt_smp_reject(errcode, errbuf, errsz, "ERR_PARSE", "SAMPLE_ARGMAX expects logits out B V");
        rt_smp_req_init(&rq, 0u);
        rt_smp_req_slots(st, &rq, toks + 3, 0, 2);
    } else if (op == 1) {
        if ((ntoks != 13 && ntoks != 15) || !rt_parse_int(toks[6], &v0) || !rt_parse_int(toks[7], &v1) ||
            !rt_parse_int(toks[8], &v2) || !rt_smp_parse_f32(toks[9], &f0) || !rt_smp_parse_f32(toks[10], &f1) ||
            !rt_smp_parse_seed(toks[11], &rq.seed) || !rt_parse_int(toks[12], &adv))
            return rt_smp_reject(errcode, errbuf, errsz, "ERR_PARSE",
                                "SAMPLE_TOPK_TOPP expects logits out step B V top_k top_p temperature seed advance [probs ids]");
        const RtSlot *probs = ntoks == 15 ? rt_smp_slot(st, toks[13]) : NULL;
        const RtSlot *ids = ntoks == 15 ? rt_smp_slot(st, toks[14]) : NULL;
        if (ntoks == 15 && (!probs || !ids))
            return rt_smp_reject(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bad probs/ids handle");
        const bool nonfin = !isfinite(f1);
        const bool greedy = !nonfin && (!(f1 > 0.0f) || !(1.4426950408889634 / (double)f1 < (double)FLT_MAX));
        rt_smp_req_init(&rq, 1u);
        rq.flags = (greedy ? 1u : 0u) | (nonfin ? 2u : 0u) | (adv ? 4u : 0u) | (probs ? 24u : 0u);
        rt_smp_req_slots(st, &rq, toks + 3, 0, 3);
        if (probs) {
            rt_smp_pack_slot(&rq.slots[3], probs);
            rt_smp_pack_slot(&rq.slots[4], ids);
        }
    } else if (op == 2) {
        if (ntoks != 11 || !rt_parse_int(toks[5], &v0) || !rt_parse_int(toks[6], &v1) || !rt_parse_int(toks[7], &v2) ||
            !rt_smp_parse_f32(toks[8], &f0) || !rt_smp_parse_f32(toks[9], &f1) || !rt_smp_parse_f32(toks[10], &f2))
            return rt_smp_reject(errcode, errbuf, errsz, "ERR_PARSE",
                                "SAMPLE_REP_PENALTY expects logits hist B V H repetition presence frequency");
        rt_smp_req_init(&rq, 2u);
        rt_smp_req_slots(st, &rq, toks + 3, 0, 2);
    } else if (op == 3) {
        if (ntoks != 8 || !rt_parse_int(toks[5], &v0) || !rt_parse_int(toks[6], &v1) || !rt_parse_int(toks[7], &v2))
            return rt_smp_reject(errcode, errbuf, errsz, "ERR_PARSE", "SWIGLU_SPLIT_FWD expects gate_up out M H layout");
        rt_smp_req_init(&rq, 3u); /* No dout: the output takes the same slot as the backward one. */
        rt_smp_req_slots(st, &rq, toks + 3, 0, 1);
        rt_smp_req_slots(st, &rq, toks + 4, 2, 1);
    } else {
        if (ntoks != 9 || !rt_parse_int(toks[6], &v0) || !rt_parse_int(toks[7], &v1) || !rt_parse_int(toks[8], &v2))
            return rt_smp_reject(errcode, errbuf, errsz, "ERR_PARSE", "SWIGLU_SPLIT_BWD expects gate_up dout dgate_up M H layout");
        rt_smp_req_init(&rq, 4u);
        rt_smp_req_slots(st, &rq, toks + 3, 0, 3);
    }
    rq.p[0] = v0; rq.p[1] = v1; rq.p[2] = v2;
    rq.f[0] = f0; rq.f[1] = f1; rq.f[2] = f2;
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sampling requires -DALIEN_ML_HAVE_W4B_LEAVES");
    return -1;
#else
    return rt_smp_exec(st, &rq, errcode, errbuf, errsz) ? 1 : -1;
#endif
}

#endif /* ALIEN_ML_RT_CUDA_SAMPLING_H */
