#ifndef ALIEN_ML_RT_CUDA_SAMPLING_H
#define ALIEN_ML_RT_CUDA_SAMPLING_H

#include <float.h>
#include <stddef.h>
#include "rt_common.h"

/* Built-in PTX 7.0 On-GPU Token Sampling + Logit Processing + Fused SwiGLU
 * (sm_80+, 0 spills, f32/bf16, stream-ordered & CUDA-Graph capturable).
 * Pure-CPU validation, shape/chunk/workspace/grid planning live in freestanding
 * Typed Alien-S leaves: ext/ml/kernels/rt_sampling_leaves.aln. */

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4B_LEAVES)
#error "ext/ml/rt_cuda_sampling.h requires -DALIEN_ML_HAVE_W4B_LEAVES + rt_sampling_leaves.o on PTX builds"
#endif

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_sampling_ptx.h"
#endif

#define SMP_TP_MAX_B         2048
#define SMP_TP_NB            256
#define SMP_TPZ_ROW          ((size_t)SMP_TP_NB * 12)
#define SMP_MAX_B            65535
#define SMP_MAX_V            (INT32_MAX - (1 << 23) + 1)
#define SMP_MAX_H            (INT32_MAX - 255)
#define SMP_WS_ARGMAX_CNT    ((size_t)0)
#define SMP_WS_ARGMAX_BEST   ((size_t)256 * 1024)
#define SMP_WS_TOPK_CNT      ((size_t)768 * 1024)
#define SMP_WS_DONE          ((size_t)1024 * 1024)
#define SMP_WS_FLAG          ((size_t)1024 * 1024 + 256)
#define SMP_WS_DYN           ((size_t)1536 * 1024)
#define SMP_WS_SLOTS         (RT_MAX_STREAMS + 2)

typedef struct {
    bool used;
    bool captured;
    struct RtSmpGraphUses { uint64_t first, last; } uses;
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
    CUdeviceptr tpz;
    size_t tpz_bytes;
    int32_t tpz_rows;
} RtSmpWorkspace;

typedef struct {
    CUmodule mod;
    CUfunction fn_zero;
    CUfunction fn_argmax[2];
    CUfunction fn_rep[2];
    CUfunction fn_topk[2];
    CUfunction fn_topk0[2];
    CUfunction fn_general[2];
    CUfunction fn_tp1[2];
    CUfunction fn_tp2[2];
    CUfunction fn_tp4[2];
    CUfunction fn_swf_v[2];
    CUfunction fn_swb_v[2];
    CUfunction fn_swf_s;
    CUfunction fn_swb_s;
    RtSmpWorkspace wss[SMP_WS_SLOTS];
    CUdeviceptr *grave;
    struct RtSmpGraphUses *grave_uses;
    int n_grave;
    int cap_grave;
} RtCudaSamplingCtx;

#ifdef ALIEN_ML_HAVE_W4B_LEAVES
typedef struct {
    uint32_t present, dtype, esz, pad;
    int64_t numel;
    uint64_t dev_ptr;
} W4bSmpSlot;

typedef struct {
    uint32_t op, flags;
    int64_t p0, p1, p2;
    uint32_t f0, f1, f2, pad0;
    uint64_t rsv0, rsv1;
    W4bSmpSlot slots[5];
} W4bSmpReq;

typedef struct {
    int32_t dti, mode;
    uint32_t subflags;
    int32_t k, c, l, c2, l2, keff, segsh;
    uint32_t gx, gy;
    uint64_t dyn, nk, nms;
    uint64_t toff[6];
    uint64_t pad;
} W4bSmpPlan;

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
_Static_assert(sizeof(W4bSmpReq) == 224 && offsetof(W4bSmpReq, flags) == 4 && offsetof(W4bSmpReq, p0) == 8 &&
               offsetof(W4bSmpReq, p1) == 16 && offsetof(W4bSmpReq, p2) == 24 && offsetof(W4bSmpReq, f0) == 32 &&
               offsetof(W4bSmpReq, f1) == 36 && offsetof(W4bSmpReq, f2) == 40 && offsetof(W4bSmpReq, slots) == 64,
               "W4bSmpReq layout pin");
_Static_assert(sizeof(W4bSmpPlan) == 128 && offsetof(W4bSmpPlan, mode) == 4 && offsetof(W4bSmpPlan, subflags) == 8 &&
               offsetof(W4bSmpPlan, k) == 12 && offsetof(W4bSmpPlan, c) == 16 && offsetof(W4bSmpPlan, l) == 20 &&
               offsetof(W4bSmpPlan, c2) == 24 && offsetof(W4bSmpPlan, l2) == 28 && offsetof(W4bSmpPlan, keff) == 32 &&
               offsetof(W4bSmpPlan, segsh) == 36 && offsetof(W4bSmpPlan, gx) == 40 && offsetof(W4bSmpPlan, gy) == 44 &&
               offsetof(W4bSmpPlan, dyn) == 48 && offsetof(W4bSmpPlan, nk) == 56 && offsetof(W4bSmpPlan, nms) == 64 &&
               offsetof(W4bSmpPlan, toff) == 72 && offsetof(W4bSmpPlan, pad) == 120, "W4bSmpPlan layout pin");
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

static inline void rt_smp_pack_slot(W4bSmpSlot *d, const RtSlot *s) {
    if (s && s->is_cuda && s->dev_ptr) {
        d->present = 1u; d->dtype = (uint32_t)s->dtype;
        d->esz = (uint32_t)rt_dtype_size(s->dtype); d->pad = 0u;
        d->numel = s->numel; d->dev_ptr = (uint64_t)s->dev_ptr;
    } else {
        memset(d, 0, sizeof(*d));
    }
}

static inline uint32_t rt_smp_f32_bits(float v) {
    uint32_t u = 0u; memcpy(&u, &v, 4u); return u;
}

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

static inline void rt_cuda_sampling_teardown(void *vst) {
    RtState *st = (RtState *)vst;
    RtCudaSamplingCtx *cx = (RtCudaSamplingCtx *)st->cu.sampling;
    if (!cx) return;
    bool cap_blocked = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded && !st->poisoned && !cap_blocked) {
        for (int i = 0; i < SMP_WS_SLOTS; ++i) {
            if (cx->wss[i].ws && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->wss[i].ws);
            if (cx->wss[i].tpz && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->wss[i].tpz);
        }
        for (int i = 0; i < cx->n_grave; ++i) {
            if (cx->grave[i] && st->cu.cuMemFree_v2) st->cu.cuMemFree_v2(cx->grave[i]);
        }
        if (cx->mod && st->cu.cuModuleUnload) st->cu.cuModuleUnload(cx->mod);
    } else if (cap_blocked && cx->mod) {
        (void)rt_cublas_defer_stuck_handle((void *)cx->mod);
    }
    free(cx->grave);
    free(cx->grave_uses);
    free(cx);
    st->cu.sampling = NULL;
    st->cu.sampling_teardown = NULL;
}

static bool rt_smp_fail(char *errcode, const char *code, char *errbuf, size_t errsz, const char *msg) {
    if (errcode) snprintf(errcode, 64, "%s", code);
    if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s", msg);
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
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleLoadDataEx(sampling) failed: %d", r);
        return NULL;
    }
    static const char *const names[] = {
        "alien_sample_zero_u32",
        "alien_sample_argmax_f32", "alien_sample_argmax_bf16",
        "alien_sample_rep_penalty_f32", "alien_sample_rep_penalty_bf16",
        "alien_sample_topk_f32", "alien_sample_topk_bf16",
        "alien_sample_topk0_f32", "alien_sample_topk0_bf16",
        "alien_sample_general_f32", "alien_sample_general_bf16",
        "alien_sample_tp1_f32", "alien_sample_tp1_bf16", "alien_sample_tp2_f32", "alien_sample_tp2_bf16",
        "alien_sample_tp4_f32", "alien_sample_tp4_bf16",
        "alien_swiglu_fwd_v_f32", "alien_swiglu_fwd_v_bf16",
        "alien_swiglu_bwd_v_f32", "alien_swiglu_bwd_v_bf16",
        "alien_swiglu_fwd_s", "alien_swiglu_bwd_s"
    };
    CUfunction *slots[] = {
        &cx->fn_zero, &cx->fn_argmax[0], &cx->fn_argmax[1], &cx->fn_rep[0], &cx->fn_rep[1],
        &cx->fn_topk[0], &cx->fn_topk[1], &cx->fn_topk0[0], &cx->fn_topk0[1], &cx->fn_general[0], &cx->fn_general[1],
        &cx->fn_tp1[0], &cx->fn_tp1[1], &cx->fn_tp2[0], &cx->fn_tp2[1], &cx->fn_tp4[0], &cx->fn_tp4[1],
        &cx->fn_swf_v[0], &cx->fn_swf_v[1], &cx->fn_swb_v[0], &cx->fn_swb_v[1],
        &cx->fn_swf_s, &cx->fn_swb_s
    };
    for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
        if (st->cu.cuModuleGetFunction(slots[i], cx->mod, names[i]) != CUDA_SUCCESS) {
            st->cu.cuModuleUnload(cx->mod);
            free(cx);
            if (errcode) strcpy(errcode, "ERR_CUDA");
            if (errbuf && errsz > 0) snprintf(errbuf, errsz, "cuModuleGetFunction(%s) failed", names[i]);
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
    if (r != CUDA_SUCCESS) {
        if (errcode) strcpy(errcode, "ERR_CUDA");
        if (errbuf && errsz > 0) snprintf(errbuf, errsz, "%s launch failed: %d", what, r);
        return false;
    }
    st->cuda_launches++;
    return true;
}

static bool rt_smp_grave_reserve(RtCudaSamplingCtx *cx, int extra) {
    if (!cx || extra <= 0) return true;
    int64_t nc64 = w4b_smp_grave_next_cap(cx->n_grave, cx->cap_grave, extra);
    if (nc64 < 0) return false;
    if (nc64 == 0) return true;
    int nc = (int)nc64;
    if ((size_t)nc > SIZE_MAX / sizeof(CUdeviceptr) ||
        (size_t)nc > SIZE_MAX / sizeof(*cx->grave_uses)) return false;
    CUdeviceptr *ng = (CUdeviceptr *)realloc(cx->grave, (size_t)nc * sizeof(CUdeviceptr));
    if (!ng) return false;
    cx->grave = ng;
    struct RtSmpGraphUses *nu = realloc(cx->grave_uses, (size_t)nc * sizeof(*nu));
    if (!nu) return false;
    cx->grave_uses = nu;
    cx->cap_grave = nc;
    return true;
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

static bool rt_smp_graph_uses_live(const RtState *st, struct RtSmpGraphUses uses) {
    if (!uses.first) return false;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        const RtCudaGraph *cg = &st->cgraphs[i];
        if (cg->in_use && cg->sampling_stream && cg->cap_seq >= uses.first && cg->cap_seq <= uses.last) return true;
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
    if (!rt_smp_launch(st, cx->fn_zero, (unsigned)((nwords + 255u) / 256u), 1u, 256u, params,
                       what, errcode, errbuf, errsz)) {
        st->cu.cuMemFree_v2(p);
        return false;
    }
    *out = p;
    return true;
}

static bool rt_smp_ws_reserve(RtState *st, RtCudaSamplingCtx *cx, size_t dyn, CUdeviceptr *ws_out,
                              char *errcode, char *errbuf, size_t errsz) {
    size_t need = SMP_WS_DYN + dyn;
    int gid = st->cu.capturing_gid;
    if (st->cu.is_capturing && gid != 0 && (gid < 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].cap_seq))
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling requires a managed CUDA Graph capture");
    if (!st->cu.is_capturing) {
        bool drained = false;
        for (int i = 0; i < cx->n_grave;) {
            if (rt_smp_graph_uses_live(st, cx->grave_uses[i])) { ++i; continue; }
            if (!drained && !rt_streams_drain_all(st, false))
                return rt_smp_fail(errcode, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                                   errbuf, errsz, "could not drain sampling workspace");
            drained = true;
            if (st->cu.cuMemFree_v2(cx->grave[i]) != CUDA_SUCCESS)
                return rt_smp_fail(errcode, "ERR_CUDA", errbuf, errsz, "could not retire sampling workspace");
            cx->grave[i] = cx->grave[--cx->n_grave];
            cx->grave_uses[i] = cx->grave_uses[cx->n_grave];
        }
    }
    W4bSmpWsEnt ents[SMP_WS_SLOTS];
    for (int i = 0; i < SMP_WS_SLOTS; ++i) {
        RtSmpWorkspace *e = &cx->wss[i];
        uint32_t fl = (e->used ? 1u : 0u) | (e->captured ? 2u : 0u) |
                      ((e->captured && rt_smp_graph_uses_live(st, e->uses)) ? 4u : 0u) |
                      ((e->used && rt_smp_stream_live(st, e->stream)) ? 8u : 0u);
        ents[i] = (W4bSmpWsEnt){ fl, e->tpz ? 1u : 0u, (uint64_t)(uintptr_t)e->stream, (uint64_t)e->ws, e->ws_bytes };
    }
    W4bSmpWsIo io = { SMP_WS_SLOTS, st->cu.is_capturing ? 1u : 0u, (uint64_t)(uintptr_t)st->cu.stream, need, 0, -1, 0, 0 };
    int64_t act = w4b_smp_ws_pick((const uint8_t *)ents, (int64_t)sizeof(ents), (uint8_t *)&io, (int64_t)sizeof(io));
    for (int i = 0; i < SMP_WS_SLOTS; ++i) {
        if ((io.clear_cap_mask >> i) & 1ULL) { cx->wss[i].captured = false; cx->wss[i].uses = (struct RtSmpGraphUses){0}; }
    }
    if (act == -1) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                      "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    if (act < 0 || io.slot_idx < 0 || io.slot_idx >= SMP_WS_SLOTS)
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling workspace table full");
    RtSmpWorkspace *w = &cx->wss[io.slot_idx];
    if (act == 0) {
        if (st->cu.is_capturing) {
            w->captured = true;
            if (gid > 0 && gid < RT_MAX_CGRAPHS) {
                RtCudaGraph *cg = &st->cgraphs[gid];
                cg->sampling_stream = st->cu.stream;
                if (!w->uses.first) w->uses.first = cg->cap_seq;
                w->uses.last = cg->cap_seq;
            }
        }
        *ws_out = w->ws;
        return true;
    }
    if (act == 1) { w->used = true; w->stream = st->cu.stream; *ws_out = w->ws; return true; }
    if (act == 3) {
        if (!rt_smp_grave_reserve(cx, 2))
            return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
        if (w->ws) { cx->grave_uses[cx->n_grave] = w->uses; cx->grave[cx->n_grave++] = w->ws; }
        if (w->tpz && cx->n_grave < cx->cap_grave) {
            cx->grave_uses[cx->n_grave] = w->uses; cx->grave[cx->n_grave++] = w->tpz;
            w->tpz = 0; w->tpz_bytes = 0; w->tpz_rows = 0;
        }
        w->ws = 0; w->ws_bytes = 0; w->captured = false; w->uses = (struct RtSmpGraphUses){0};
    }
    w->used = true;
    w->stream = st->cu.stream;
    if (!rt_smp_grave_reserve(cx, 1))
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
    CUdeviceptr p = 0;
    if (!rt_smp_alloc_zero(st, cx, (size_t)io.alloc_bytes, &p, "sampling workspace zero", errcode, errbuf, errsz))
        return false;
    if (w->ws) { cx->grave_uses[cx->n_grave] = w->uses; cx->grave[cx->n_grave++] = w->ws; }
    w->ws = p;
    w->ws_bytes = (size_t)io.alloc_bytes;
    if (!w->tpz) { w->captured = false; w->uses = (struct RtSmpGraphUses){0}; }
    *ws_out = p;
    return true;
}

static bool rt_smp_tpz_reserve(RtState *st, RtCudaSamplingCtx *cx, int32_t B, CUdeviceptr *tpz_out, int32_t *rows_out,
                               char *errcode, char *errbuf, size_t errsz) {
    RtSmpWorkspace *w = NULL;
    for (int i = 0; i < SMP_WS_SLOTS && !w; ++i)
        if (cx->wss[i].used && cx->wss[i].stream == st->cu.stream) w = &cx->wss[i];
    if (!w) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling workspace slot missing");
    int64_t pr = w4b_smp_tpz_plan(w->tpz ? 1 : 0, w->tpz_rows, B, st->cu.is_capturing ? 1 : 0);
    if (pr == 0) { *tpz_out = w->tpz; *rows_out = w->tpz_rows; return true; }
    if (pr < 0) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                   "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    int32_t rows = (int32_t)(pr >> 32);
    size_t nb = (size_t)(pr & 0xFFFFFFFFULL) << 20;
    if (!rt_smp_grave_reserve(cx, 1))
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
    CUdeviceptr p = 0;
    if (!rt_smp_alloc_zero(st, cx, nb, &p, "sampling top-p state zero", errcode, errbuf, errsz)) return false;
    if (w->tpz) { cx->grave_uses[cx->n_grave] = w->uses; cx->grave[cx->n_grave++] = w->tpz; }
    w->tpz = p; w->tpz_bytes = nb; w->tpz_rows = rows;
    *tpz_out = p; *rows_out = rows;
    return true;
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
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4bSmpReq req = {0};
    W4bSmpPlan pl = {0};
    req.op = 0u; req.p0 = B; req.p1 = V;
    rt_smp_pack_slot(&req.slots[0], x);
    rt_smp_pack_slot(&req.slots[1], out);
    int64_t rc = w4b_smp_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc));
    CUdeviceptr ws = 0;
    if (!rt_smp_ws_reserve(st, cx, 0, &ws, errcode, errbuf, errsz)) return false;
    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr, pbest = ws + SMP_WS_ARGMAX_BEST, pcnt = ws + SMP_WS_ARGMAX_CNT;
    int32_t L = pl.l, C = pl.c;
    void *params[7] = { &px, &po, &pbest, &pcnt, &V, &L, &C };
    return rt_smp_launch(st, cx->fn_argmax[pl.dti], pl.gx, pl.gy, 256u, params, "SAMPLE_ARGMAX", errcode, errbuf, errsz);
#endif
}

static bool rt_sampling_topk_topp(RtState *st, RtSlot *x, RtSlot *out, RtSlot *step,
                                  int32_t B, int32_t V, int32_t top_k, float top_p, float temperature,
                                  uint64_t seed, int32_t advance, RtSlot *probs, RtSlot *ids,
                                  char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)x; (void)out; (void)step; (void)B; (void)V; (void)top_k; (void)top_p;
    (void)temperature; (void)seed; (void)advance; (void)probs; (void)ids;
    return rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sampling requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    bool nonfin = !isfinite(temperature);
    bool greedy = !nonfin && (!(temperature > 0.0f) || !(1.4426950408889634 / (double)temperature < (double)FLT_MAX));
    W4bSmpReq req = {0};
    W4bSmpPlan pl = {0};
    req.op = 1u;
    req.flags = (greedy ? 1u : 0u) | (nonfin ? 2u : 0u) | (advance ? 4u : 0u) |
                (probs ? 8u : 0u) | (ids ? 16u : 0u);
    req.p0 = B; req.p1 = V; req.p2 = top_k;
    req.f0 = rt_smp_f32_bits(top_p);
    rt_smp_pack_slot(&req.slots[0], x); rt_smp_pack_slot(&req.slots[1], out);
    rt_smp_pack_slot(&req.slots[2], step); rt_smp_pack_slot(&req.slots[3], probs);
    rt_smp_pack_slot(&req.slots[4], ids);
    /* Temperature validity runs before ensuring the CUDA module, preserving original error precedence. */
    if (nonfin || (greedy && (probs || ids))) {
        int64_t rc0 = w4b_smp_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc0));
    }
    if (greedy) return rt_sampling_argmax(st, x, out, B, V, errcode, errbuf, errsz);
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int64_t rc = w4b_smp_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc));
    bool t0 = (pl.subflags & 2u) != 0u, tp = (pl.subflags & 4u) != 0u;
    CUdeviceptr ws = 0, tpz = 0;
    int32_t tpz_rows = 0;
    if (!rt_smp_ws_reserve(st, cx, (size_t)pl.dyn, &ws, errcode, errbuf, errsz)) return false;
    if (tp && !rt_smp_tpz_reserve(st, cx, B, &tpz, &tpz_rows, errcode, errbuf, errsz)) return false;
    float cexp = (float)(1.4426950408889634 / (double)temperature);
    uint32_t seedlo = (uint32_t)(seed & 0xFFFFFFFFu), seedhi = (uint32_t)(seed >> 32);
    int32_t adv = advance ? 1 : 0, mode = pl.mode, K = pl.k, C = pl.c, L = pl.l, C2 = pl.c2, L2 = pl.l2;
    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr, ps = step->dev_ptr;
    CUdeviceptr pdone_fast = ws + SMP_WS_DONE, pdone_gen = ws + SMP_WS_DONE + 4, pflag = ws + SMP_WS_FLAG;
    if (mode >= 0) {
        CUdeviceptr pwk = ws + SMP_WS_DYN, pwi = pwk + pl.nk * 4u, pwm = pwk + pl.nk * 8u;
        CUdeviceptr pcnt = ws + SMP_WS_TOPK_CNT, pfl = (mode == 1) ? pflag : 0;
        CUdeviceptr ppr = probs ? probs->dev_ptr : 0, pid = ids ? ids->dev_ptr : 0;
        int32_t fadv = (mode == 1) ? 0 : adv;
        if (tp) {
            CUdeviceptr pw0 = ws + SMP_WS_DYN, pwms = pw0 + pl.toff[0], pwkf = pw0 + pl.toff[1], pcum = pw0 + pl.toff[2];
            CUdeviceptr pcc = pw0 + pl.toff[3], ppl = pw0 + pl.toff[4], psrt = pw0 + pl.toff[5], phc = tpz;
            CUdeviceptr phm = phc + (size_t)tpz_rows * SMP_TP_NB * 4u;
            void *p1[7] = { &px, &pwms, &pwkf, &V, &L, &C, &cexp };
            void *p2[16] = { &px, &pwkf, &pwms, &phc, &phm, &pcum, &pcnt, &ppl, &psrt, &pcc, &V, &L2, &C2, &C, &top_p, &cexp };
            void *p4[23] = { &px, &po, &ps, &pwms, &pdone_fast, &pfl, &ppr, &pid, &V, &C, &K, &top_p, &cexp, &seedlo, &seedhi,
                             &B, &pwkf, &ppl, &psrt, &pcc, &pcum, &L2, &C2 };
            if (!rt_smp_launch(st, cx->fn_tp1[pl.dti], (unsigned)C, (unsigned)B, 256u, p1, "SAMPLE_TOPK_TOPP(tp1)", errcode, errbuf, errsz) ||
                !rt_smp_launch(st, cx->fn_tp2[pl.dti], (unsigned)C2, (unsigned)B, 256u, p2, "SAMPLE_TOPK_TOPP(tp2)", errcode, errbuf, errsz) ||
                !rt_smp_launch(st, cx->fn_tp4[pl.dti], (unsigned)B, 1u, 1024u, p4, "SAMPLE_TOPK_TOPP(tp4)", errcode, errbuf, errsz))
                return false;
        } else {
            void *params[22] = { &px, &po, &ps, &pwk, &pwi, &pwm, &pcnt, &pdone_fast, &pfl, &ppr, &pid,
                                 &V, &L, &C, &K, &mode, &top_p, &cexp, &seedlo, &seedhi, &fadv, &B };
            if (!rt_smp_launch(st, t0 ? cx->fn_topk0[pl.dti] : cx->fn_topk[pl.dti], (unsigned)C, (unsigned)B, 256u, params,
                               "SAMPLE_TOPK_TOPP", errcode, errbuf, errsz)) return false;
        }
        if (mode != 1) return true;
    }
    CUdeviceptr pfl = (mode == 1) ? pflag : 0;
    int32_t gk = pl.keff, segsh = pl.segsh;
    void *params[14] = { &px, &po, &ps, &pfl, &pdone_gen, &V, &gk, &top_p, &cexp, &seedlo, &seedhi, &adv, &B, &segsh };
    return rt_smp_launch(st, cx->fn_general[pl.dti], (unsigned)B, 1u, 512u, params, "SAMPLE_TOPK_TOPP(general)", errcode, errbuf, errsz);
#endif
}

static bool rt_sampling_rep_penalty(RtState *st, RtSlot *x, RtSlot *hist, int32_t B, int32_t V, int32_t H,
                                    float rep, float presence, float frequency,
                                    char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)x; (void)hist; (void)B; (void)V; (void)H; (void)rep; (void)presence; (void)frequency;
    return rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sampling requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4bSmpReq req = {0};
    W4bSmpPlan pl = {0};
    req.op = 2u; req.p0 = B; req.p1 = V; req.p2 = H;
    req.f0 = rt_smp_f32_bits(rep); req.f1 = rt_smp_f32_bits(presence); req.f2 = rt_smp_f32_bits(frequency);
    rt_smp_pack_slot(&req.slots[0], x); rt_smp_pack_slot(&req.slots[1], hist);
    int64_t rc = w4b_smp_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc));
    if (rc > 0) return true;
    int dti = pl.dti;
    unsigned gx = pl.gx, gy = pl.gy;
    CUdeviceptr px = x->dev_ptr, ph = hist->dev_ptr;
    void *params[7] = { &px, &ph, &V, &H, &rep, &presence, &frequency };
    return rt_smp_launch(st, cx->fn_rep[dti], gx, gy, 256u, params, "SAMPLE_REP_PENALTY", errcode, errbuf, errsz);
#endif
}

static bool rt_sampling_swiglu(RtState *st, bool bwd, RtSlot *gu, RtSlot *dout, RtSlot *out,
                               int32_t M, int32_t H, int32_t layout,
                               char *errcode, char *errbuf, size_t errsz) {
#ifndef ALIEN_ML_HAVE_W4B_LEAVES
    (void)st; (void)bwd; (void)gu; (void)dout; (void)out; (void)M; (void)H; (void)layout;
    return rt_smp_fail(errcode, "ERR_NO_CUDA", errbuf, errsz, "sampling requires -DALIEN_ML_HAVE_W4B_LEAVES");
#else
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    W4bSmpReq req = {0};
    W4bSmpPlan pl = {0};
    req.op = bwd ? 4u : 3u; req.p0 = M; req.p1 = H; req.p2 = layout;
    rt_smp_pack_slot(&req.slots[0], gu);
    rt_smp_pack_slot(&req.slots[1], bwd ? dout : NULL);
    rt_smp_pack_slot(&req.slots[2], out);
    int64_t rc = w4b_smp_plan_op((const uint8_t *)&req, (int64_t)sizeof(req), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, rt_smp_err_msg(rc));
    CUdeviceptr pg = gu->dev_ptr, pd = bwd ? dout->dev_ptr : 0, po = out->dev_ptr;
    if (pl.subflags & 8u) {
        if (bwd) {
            void *params[6] = { &pg, &pd, &po, &M, &H, &layout };
            return rt_smp_launch(st, cx->fn_swb_v[pl.dti], pl.gx, pl.gy, 256u, params, "SWIGLU_SPLIT_BWD", errcode, errbuf, errsz);
        }
        void *params[5] = { &pg, &po, &M, &H, &layout };
        return rt_smp_launch(st, cx->fn_swf_v[pl.dti], pl.gx, pl.gy, 256u, params, "SWIGLU_SPLIT_FWD", errcode, errbuf, errsz);
    }
    int32_t isbf = pl.dti;
    if (bwd) {
        void *params[7] = { &pg, &pd, &po, &M, &H, &layout, &isbf };
        return rt_smp_launch(st, cx->fn_swb_s, pl.gx, pl.gy, 256u, params, "SWIGLU_SPLIT_BWD", errcode, errbuf, errsz);
    }
    void *params[6] = { &pg, &po, &M, &H, &layout, &isbf };
    return rt_smp_launch(st, cx->fn_swf_s, pl.gx, pl.gy, 256u, params, "SWIGLU_SPLIT_FWD", errcode, errbuf, errsz);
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

static int rt_cuda_sampling_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                         char *payload, size_t payload_sz,
                                         char *errcode, char *errbuf, size_t errsz) {
    (void)payload_sz;
    if (strncmp(verb, "SAMPLE_", 7) != 0 && strncmp(verb, "SWIGLU_SPLIT_", 13) != 0) return 0;
    payload[0] = '\0';
    if (strcmp(verb, "SAMPLE_ARGMAX") == 0) {
        int B = 0, V = 0;
        if (ntoks != 7 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &V)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "SAMPLE_ARGMAX expects logits out B V"); return -1;
        }
        return rt_sampling_argmax(st, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), B, V,
                                  errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SAMPLE_TOPK_TOPP") == 0) {
        int B = 0, V = 0, k = 0, adv = 1;
        float p = 1.0f, temp = 1.0f;
        uint64_t seed = 0;
        if ((ntoks != 13 && ntoks != 15) || !rt_parse_int(toks[6], &B) || !rt_parse_int(toks[7], &V) ||
            !rt_parse_int(toks[8], &k) || !rt_smp_parse_f32(toks[9], &p) || !rt_smp_parse_f32(toks[10], &temp) ||
            !rt_smp_parse_seed(toks[11], &seed) || !rt_parse_int(toks[12], &adv)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SAMPLE_TOPK_TOPP expects logits out step B V top_k top_p temperature seed advance [probs ids]");
            return -1;
        }
        RtSlot *pr = NULL, *id = NULL;
        if (ntoks == 15) {
            pr = rt_smp_slot(st, toks[13]); id = rt_smp_slot(st, toks[14]);
            if (!pr || !id) { strcpy(errcode, "ERR_INVALID_ARG"); snprintf(errbuf, errsz, "bad probs/ids handle"); return -1; }
        }
        return rt_sampling_topk_topp(st, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), rt_smp_slot(st, toks[5]),
                                     B, V, k, p, temp, seed, adv, pr, id, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SAMPLE_REP_PENALTY") == 0) {
        int B = 0, V = 0, H = 0;
        float rep = 1.0f, pres = 0.0f, freq = 0.0f;
        if (ntoks != 11 || !rt_parse_int(toks[5], &B) || !rt_parse_int(toks[6], &V) || !rt_parse_int(toks[7], &H) ||
            !rt_smp_parse_f32(toks[8], &rep) || !rt_smp_parse_f32(toks[9], &pres) || !rt_smp_parse_f32(toks[10], &freq)) {
            strcpy(errcode, "ERR_PARSE");
            snprintf(errbuf, errsz, "SAMPLE_REP_PENALTY expects logits hist B V H repetition presence frequency");
            return -1;
        }
        return rt_sampling_rep_penalty(st, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), B, V, H,
                                       rep, pres, freq, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SWIGLU_SPLIT_FWD") == 0) {
        int M = 0, H = 0, layout = 0;
        if (ntoks != 8 || !rt_parse_int(toks[5], &M) || !rt_parse_int(toks[6], &H) || !rt_parse_int(toks[7], &layout)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "SWIGLU_SPLIT_FWD expects gate_up out M H layout"); return -1;
        }
        return rt_sampling_swiglu(st, false, rt_smp_slot(st, toks[3]), NULL, rt_smp_slot(st, toks[4]),
                                  M, H, layout, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "SWIGLU_SPLIT_BWD") == 0) {
        int M = 0, H = 0, layout = 0;
        if (ntoks != 9 || !rt_parse_int(toks[6], &M) || !rt_parse_int(toks[7], &H) || !rt_parse_int(toks[8], &layout)) {
            strcpy(errcode, "ERR_PARSE"); snprintf(errbuf, errsz, "SWIGLU_SPLIT_BWD expects gate_up dout dgate_up M H layout"); return -1;
        }
        return rt_sampling_swiglu(st, true, rt_smp_slot(st, toks[3]), rt_smp_slot(st, toks[4]), rt_smp_slot(st, toks[5]),
                                  M, H, layout, errcode, errbuf, errsz) ? 1 : -1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_SAMPLING_H */
