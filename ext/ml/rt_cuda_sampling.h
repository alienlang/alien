#ifndef ALIEN_ML_RT_CUDA_SAMPLING_H
#define ALIEN_ML_RT_CUDA_SAMPLING_H

#include <float.h>
#include "rt_common.h"

/* -------------------------------------------------------------------------
 * Built-in PTX 7.0 On-GPU Token Sampling + Logit Processing + Fused SwiGLU
 * (sm_80 / sm_90, 0 spills, f32 + bf16 logits, 100% stream-ordered and
 * CUDA-Graph-capturable: no host round trip, no host-side allocation once the
 * workspace is warm).
 *
 *   SAMPLE_ARGMAX      greedy decode [B, V] -> [B] i32 (first index of the max,
 *                      NaN counts as the max, like torch.argmax). Multi-block per
 *                      row with a self-resetting last-block-done reduction.
 *   SAMPLE_TOPK_TOPP   temperature + top-k + top-p (nucleus) + multinomial with a
 *                      Philox-4x32-10 stream keyed by (seed, step, row). The step
 *                      counter lives in VRAM and is advanced on-device, so a
 *                      captured CUDA Graph replays with fresh randomness.
 *                      Paths:
 *                        mode 0  1 <= k <= 128: exact top-k (ties to lower id)
 *                                then softmax / top-p / inverse-CDF draw.
 *                                alien_sample_topk0_* (section 4b): per chunk,
 *                                a max-only 16-byte streaming pass, a bound t
 *                                from the per-thread maxima, a second pass that
 *                                compacts the keys >= t, rank counting (or a
 *                                radix select) of those few; the last block of
 *                                the row merges the C*k candidates the same
 *                                way. It runs only on shapes the chunked
 *                                radix-select kernel accepts (V >= 4096, chunk
 *                                <= 16384); other shapes take the chunked or
 *                                the general kernel exactly as before.
 *                        mode 1  top-p only: the same 128-candidate engine plus
 *                                exact full-vocab normalisation; rows whose
 *                                nucleus needs > 128 tokens are flagged and
 *                                finished by the general kernel. For B <= 2048
 *                                the same draws come from section 6's multi-CTA
 *                                kernels (tp1 / tp2 / tp4), which also replay the
 *                                general kernel's exact-mass nucleus and draw for
 *                                the flagged rows.
 *                        mode 2  plain multinomial (no top-k / top-p): one pass
 *                                of chunk log-sum-exp + an in-chunk rescan.
 *                        general one block per row, any k, any p: 8-bit radix
 *                                select over the row (counts for top-k, exact
 *                                64-bit fixed-point probability mass for top-p)
 *                                and an exact integer inverse-CDF draw.
 *                      Rows with no finite mass (all -inf, +inf or NaN logits)
 *                      fall back to the first index of the max (argmax rule).
 *                      Rows finished by the general fallback get probs 0 / ids -1
 *                      in the optional ranked outputs.
 *   SAMPLE_REP_PENALTY in-place HF/vLLM repetition penalty + OpenAI-style
 *                      presence/frequency penalties from a VRAM history buffer
 *                      [B, H] (negative ids are padding). Duplicates are counted
 *                      exactly in shared memory (8192-token vocab windows).
 *                      Penalties are f32 scalars: x / rep is IEEE division
 *                      (vLLM tensor semantics; HF's Python-float x / rep is
 *                      x * fp32(1/rep), within 1 ulp); bf16 logits are rounded
 *                      after each update (PyTorch with f32 penalty tensors).
 *   SWIGLU_SPLIT_FWD/BWD  SiLU(gate) * up over ONE combined [M, 2H] dual-projection
 *                      GEMM output (halves [gate | up] or interleaved pairs),
 *                      128-bit vectorised, bit-exact with PyTorch's unfused
 *                      F.silu(g) * u (libdevice expf sequence, bf16 rounding of
 *                      every intermediate PyTorch materialises).
 * ------------------------------------------------------------------------- */

/* Pure-Alien PTX emitted into build-time overlay rt_cuda_sampling_ptx.h
 * by ext/ml/kernels/emit_ml_ptx.aln (source: ext/ml/kernels/emit_sampling.aln;
 * 23 .visible .entry kernels, PTX 7.0 sm_80, 0 .local, 0 spills, 0 B stack). */
#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_sampling_ptx.h"
#endif

#define SMP_TP_MAX_B 2048
/* top-p-only path only from V >= 8192 (or V >= 3000 at B <= 64): below, mode 1 + general is faster */
#define SMP_TP_MIN_V 8192
#define SMP_TP_MIN_V_SMALLB 3000
#define SMP_TP_NB    256
#define SMP_TPZ_ROW ((size_t)SMP_TP_NB * 12) /* top-p zero-state bytes per row (rt_smp_tp_bytes) */

/* -------------------------------------------------------------------------
 * Host side: module, workspace, launch wrappers, RPC verbs
 * ------------------------------------------------------------------------- */

/* Fixed workspace layout (bytes). Counters are zeroed once at allocation and every
 * kernel leaves them zero again, so the same buffer is reused by eager calls and by
 * any number of captured graphs. Buffers are never freed while the session lives
 * (growth retires the old buffer to a graveyard) so captured graphs stay valid.
 * The counters and the candidate region assume launches that use one buffer never
 * overlap, so each CUDA stream gets its own workspace (S11 streams run concurrently);
 * a graph keeps the workspace of the stream it was captured on (CGRAPH_RUN orders replays on
 * another stream against that stream), and a workspace a live graph captured is never adopted
 * by another stream. */
#define SMP_MAX_B            65535
#define SMP_MAX_V            (INT32_MAX - (1 << 23) + 1)   /* keeps every in-kernel s32 index + stride in range */
#define SMP_MAX_H            (INT32_MAX - 255)             /* rep-penalty history: (H - 1) + 256 <= INT32_MAX */
#define SMP_WS_ARGMAX_CNT    ((size_t)0)
#define SMP_WS_ARGMAX_BEST   ((size_t)256 * 1024)
#define SMP_WS_TOPK_CNT      ((size_t)768 * 1024)
#define SMP_WS_DONE          ((size_t)1024 * 1024)
#define SMP_WS_FLAG          ((size_t)1024 * 1024 + 256)
#define SMP_WS_DYN           ((size_t)1536 * 1024)
#define SMP_FAST_MAX_K       128
#define SMP_FAST_MAX_L       8192
#define SMP_FAST_MAX_CAND    4096
#define SMP_WS_SLOTS         (RT_MAX_STREAMS + 2)          /* default + user streams + comm stream, + spare */

typedef struct {
    bool used;
    bool captured; /* a live CUDA Graph captured nodes using ws (uses = the captures that baked it in) */
    struct RtSmpGraphUses { uint64_t first, last; } uses;
    CUstream stream;
    CUdeviceptr ws;
    size_t ws_bytes;
    CUdeviceptr tpz;  /* PERF C3 top-p-only zero-state rows (histogram, list counters), see rt_smp_tp_bytes */
    size_t tpz_bytes;
    int32_t tpz_rows; /* row capacity tpz is laid out for */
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
    RtSmpWorkspace wss[SMP_WS_SLOTS]; /* one workspace per stream (keyed by CUstream) */
    CUdeviceptr *grave;
    struct RtSmpGraphUses *grave_uses; /* parallel to grave: captures that baked each retired buffer in */
    int n_grave;
    int cap_grave;
} RtCudaSamplingCtx;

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

/* True while stream s can still have queued work: the current stream or a live S11 stream
 * (STREAM_FREE drains a stream before destroying it, so a dead stream's workspace is idle). */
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

/* Capture sequences are monotonic; a live graph in this interval conservatively pins the scratch. */
static bool rt_smp_graph_uses_live(const RtState *st, struct RtSmpGraphUses uses) {
    if (!uses.first) return false;
    for (int i = 1; i < RT_MAX_CGRAPHS; ++i) {
        const RtCudaGraph *cg = &st->cgraphs[i];
        if (cg->in_use && cg->sampling_stream && cg->cap_seq >= uses.first && cg->cap_seq <= uses.last) return true;
    }
    return false;
}

/* Overflow-checked capacity growth for the sampling workspace graveyard arrays. */
static bool rt_smp_grave_reserve(RtCudaSamplingCtx *cx, int extra) {
    if (!cx || extra <= 0) return true;
    if (cx->n_grave < 0 || cx->cap_grave < 0 || extra > INT_MAX - cx->n_grave) return false;
    int need = cx->n_grave + extra;
    if (need <= cx->cap_grave) return true;
    int nc = cx->cap_grave ? cx->cap_grave : 4;
    while (nc < need) {
        if (nc > INT_MAX / 2) { nc = need; break; }
        nc *= 2;
    }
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

/* Ensure the current stream's workspace holds SMP_WS_DYN + dyn bytes (zero-filled on
 * allocation) and return it in *ws_out. Never allocates during CUDA Graph capture. */
static bool rt_smp_ws_reserve(RtState *st, RtCudaSamplingCtx *cx, size_t dyn, CUdeviceptr *ws_out,
                              char *errcode, char *errbuf, size_t errsz) {
    size_t need = SMP_WS_DYN + dyn;
    int gid = st->cu.capturing_gid;
    if (st->cu.is_capturing && gid != 0 && (gid < 0 || gid >= RT_MAX_CGRAPHS || !st->cgraphs[gid].cap_seq))
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling requires a managed CUDA Graph capture");
    /* Free retired buffers only after their last graph and all queued eager uses have finished. */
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
    RtSmpWorkspace *w = NULL, *idle = NULL, *fresh = NULL, *pinned = NULL;
    for (int i = 0; i < SMP_WS_SLOTS && !w; ++i) {
        RtSmpWorkspace *e = &cx->wss[i];
        if (e->captured && !rt_smp_graph_uses_live(st, e->uses)) {
            e->captured = false;
            e->uses = (struct RtSmpGraphUses){0};
        }
        if (e->used && e->stream == st->cu.stream) w = e;
        else if (!e->used) { if (!fresh) fresh = e; }
        else if (rt_smp_stream_live(st, e->stream)) continue;
        else if (e->captured) { if (!pinned) pinned = e; } /* a live graph still replays with it */
        else if (!idle) idle = e;
    }
    if (w && w->ws_bytes >= need) {
        if (st->cu.is_capturing) {
            w->captured = true; /* the graph now bakes in w->ws */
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
    if (st->cu.is_capturing) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    }
    if (!w) {
        /* Adopt the (zeroed, idle) buffer of a destroyed stream, else an empty slot. A buffer a
         * live graph captured is never adopted (eager work here would race the graph's replays
         * on its self-resetting counters): if only such a slot is left, retire its buffer to the
         * graveyard and start the slot afresh. */
        w = idle ? idle : fresh;
        if (!w && pinned) {
            if (!rt_smp_grave_reserve(cx, 2)) {
                return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
            }
            if (pinned->ws) {
                cx->grave_uses[cx->n_grave] = pinned->uses;
                cx->grave[cx->n_grave++] = pinned->ws;
            }
            /* its top-p zero-state rows go with it (a live graph may still replay into them) */
            if (pinned->tpz && cx->n_grave < cx->cap_grave) {
                cx->grave_uses[cx->n_grave] = pinned->uses;
                cx->grave[cx->n_grave++] = pinned->tpz;
                pinned->tpz = 0;
                pinned->tpz_bytes = 0;
                pinned->tpz_rows = 0;
            }
            pinned->ws = 0;
            pinned->ws_bytes = 0;
            pinned->captured = false;
            pinned->uses = (struct RtSmpGraphUses){0};
            w = pinned;
        }
        if (!w) return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling workspace table full");
        w->used = true;
        w->stream = st->cu.stream;
        if (w->ws && w->ws_bytes >= need) {
            *ws_out = w->ws;
            return true;
        }
    }
    size_t nb = w->ws_bytes * 2;
    if (nb < need) nb = need;
    nb = (nb + ((size_t)1 << 20) - 1) & ~(((size_t)1 << 20) - 1);
    if (!rt_smp_grave_reserve(cx, 1)) {
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, nb) != CUDA_SUCCESS || !p) {
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling workspace cuMemAlloc failed");
    }
    uint64_t nwords = (uint64_t)(nb / 4);
    void *params[2] = { &p, &nwords };
    if (!rt_smp_launch(st, cx->fn_zero, (unsigned)((nwords + 255u) / 256u), 1u, 256u, params,
                       "sampling workspace zero", errcode, errbuf, errsz)) {
        st->cu.cuMemFree_v2(p);
        return false;
    }
    if (w->ws) {
        cx->grave_uses[cx->n_grave] = w->uses;
        cx->grave[cx->n_grave++] = w->ws;
    }
    w->ws = p;
    w->ws_bytes = nb;
    /* The old graph may still use the top-p rows, even after ws grew. */
    if (!w->tpz) {
        w->captured = false;
        w->uses = (struct RtSmpGraphUses){0};
    }
    *ws_out = p;
    return true;
}


/* PERF C3 top-p-only zero-state rows (histogram + list counters laid out for a row capacity R >= B) of the current
 * stream's workspace slot, so two streams' top-p calls never share self-resetting counters (persist-asan per-stream
 * rule). Call right after rt_smp_ws_reserve, which picked (or created) that slot. Never allocates during capture. */
static bool rt_smp_tpz_reserve(RtState *st, RtCudaSamplingCtx *cx, int32_t B, CUdeviceptr *tpz_out, int32_t *rows_out,
                               char *errcode, char *errbuf, size_t errsz) {
    RtSmpWorkspace *w = NULL;
    for (int i = 0; i < SMP_WS_SLOTS && !w; ++i) {
        if (cx->wss[i].used && cx->wss[i].stream == st->cu.stream) w = &cx->wss[i];
    }
    if (!w) return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "sampling workspace slot missing");
    if (w->tpz && w->tpz_rows >= B) {
        *tpz_out = w->tpz;
        *rows_out = w->tpz_rows;
        return true;
    }
    if (st->cu.is_capturing) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "sampling workspace must grow: run the op once eagerly on this stream at this shape before CUDA Graph capture");
    }
    int32_t rows = w->tpz_rows * 2 > B ? w->tpz_rows * 2 : B;
    if (rows > SMP_TP_MAX_B) rows = SMP_TP_MAX_B;
    size_t nb = (size_t)rows * SMP_TPZ_ROW;
    nb = (nb + ((size_t)1 << 20) - 1) & ~(((size_t)1 << 20) - 1);
    if (!rt_smp_grave_reserve(cx, 1)) {
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling graveyard alloc failed");
    }
    CUdeviceptr p = 0;
    if (st->cu.cuMemAlloc_v2(&p, nb) != CUDA_SUCCESS || !p) {
        return rt_smp_fail(errcode, "ERR_OOM", errbuf, errsz, "sampling top-p state cuMemAlloc failed");
    }
    uint64_t nwords = (uint64_t)(nb / 4);
    void *params[2] = { &p, &nwords };
    if (!rt_smp_launch(st, cx->fn_zero, (unsigned)((nwords + 255u) / 256u), 1u, 256u, params,
                       "sampling top-p state zero", errcode, errbuf, errsz)) {
        st->cu.cuMemFree_v2(p);
        return false;
    }
    if (w->tpz) { /* the old layout may be baked into a live graph of this slot: retire it */
        cx->grave_uses[cx->n_grave] = w->uses;
        cx->grave[cx->n_grave++] = w->tpz;
    }
    w->tpz = p;
    w->tpz_bytes = nb;
    w->tpz_rows = rows;
    *tpz_out = p;
    *rows_out = rows;
    return true;
}

/* The generic graph runner does not bind streams. Bind graphs containing sampling scratch at the wire boundary. */
static bool rt_smp_replay_wrong_stream(RtState *st, const char *verb, char **toks, int ntoks) {
    int id;
    if ((strcmp(verb, "CGRAPH_RUN") && strcmp(verb, "CGRAPH_RUN_MANY")) || ntoks < 4 || !rt_parse_int(toks[3], &id))
        return false;
    int slot = rt_cgraph_lookup_slot(st, id);
    CUstream captured = slot ? st->cgraphs[slot].sampling_stream : NULL;
    return captured && captured != st->cu.stream;
}

/* Reject stream destruction while a graph still references the stream's workspace. */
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

static int rt_smp_dt_index(const RtSlot *s) {
    if (!s) return -1;
    if (s->dtype == DT_F32) return 0;
    if (s->dtype == DT_BF16) return 1;
    return -1;
}

static bool rt_smp_slot_ok(const RtSlot *s, int64_t min_numel) {
    return s && s->is_cuda && s->dev_ptr && s->numel >= min_numel;
}

static bool rt_smp_overlap(const RtSlot *a, int64_t na, const RtSlot *b, int64_t nb) {
    if (!a || !b || na <= 0 || nb <= 0) return false;
    uint64_t ab = (uint64_t)na * (uint64_t)rt_dtype_size(a->dtype);
    uint64_t bb = (uint64_t)nb * (uint64_t)rt_dtype_size(b->dtype);
    uint64_t a0 = (uint64_t)a->dev_ptr, b0 = (uint64_t)b->dev_ptr;
    return (a0 <= b0) ? ((b0 - a0) < ab) : ((a0 - b0) < bb);
}

static bool rt_smp_check_logits(const RtSlot *x, int32_t B, int32_t V, int *dti,
                                char *errcode, char *errbuf, size_t errsz) {
    if (B <= 0 || B > SMP_MAX_B || V <= 0 || V > SMP_MAX_V) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "need 1 <= B <= 65535 and 1 <= V <= 2^31 - 2^23");
    }
    *dti = rt_smp_dt_index(x);
    if (*dti < 0 || !rt_smp_slot_ok(x, (int64_t)B * (int64_t)V)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "logits must be a CUDA f32/bf16 slot with numel >= B*V");
    }
    return true;
}

static bool rt_smp_check_i32_out(const RtSlot *o, int64_t n, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_smp_slot_ok(o, n) || (o->dtype != DT_I32 && o->dtype != DT_U32)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "token output must be a CUDA i32 slot with numel >= B");
    }
    return true;
}

static bool rt_sampling_argmax(RtState *st, RtSlot *x, RtSlot *out, int32_t B, int32_t V,
                               char *errcode, char *errbuf, size_t errsz) {
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    int dti = 0;
    CUdeviceptr ws = 0;
    if (!cx || !rt_smp_check_logits(x, B, V, &dti, errcode, errbuf, errsz) ||
        !rt_smp_check_i32_out(out, B, errcode, errbuf, errsz)) return false;
    if (rt_smp_overlap(out, B, x, (int64_t)B * V)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "SAMPLE_ARGMAX: output must not overlap logits");
    }
    if (!rt_smp_ws_reserve(st, cx, 0, &ws, errcode, errbuf, errsz)) return false;
    int32_t L = (B >= 32) ? 8192 : 2048;
    int32_t C = (int32_t)(((int64_t)V + L - 1) / L);
    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr;
    CUdeviceptr pbest = ws + SMP_WS_ARGMAX_BEST, pcnt = ws + SMP_WS_ARGMAX_CNT;
    void *params[7] = { &px, &po, &pbest, &pcnt, &V, &L, &C };
    return rt_smp_launch(st, cx->fn_argmax[dti], (unsigned)C, (unsigned)B, 256u, params,
                         "SAMPLE_ARGMAX", errcode, errbuf, errsz);
}

/* Chunking for the candidate engine: (C, L) with C*K <= 4096 candidates, L <= 8192. */
static bool rt_smp_fast_shape(int32_t B, int32_t V, int32_t K, int32_t *pC, int32_t *pL) {
    if (V >= (1 << 24)) return false;
    int32_t L0 = (B >= 16) ? 4096 : 2048;
    int32_t cmax = SMP_FAST_MAX_CAND / K;
    int32_t C = (V + L0 - 1) / L0;
    if (C > cmax) C = cmax;
    if (C < 1) C = 1;
    int32_t L = (V + C - 1) / C;
    C = (V + L - 1) / L;
    if (L > SMP_FAST_MAX_L || C > 65535) return false;
    *pC = C;
    *pL = L;
    return true;
}

/* Mode-0 kernel limits: chunks of at most SMP_T0_MAX_L elements (every in-chunk rev < 2^16),
 * and below SMP_T0_MIN_V the chunked kernel is as fast (launch-latency bound). */
#define SMP_T0_MAX_L 16384
#define SMP_T0_MIN_V 4096

/* Chunking for the mode-0 kernel (alien_sample_topk0_*): C*K <= 4096 merge candidates. Small
 * batches get more, shorter chunks (parallelism for the one-row latency path), large batches
 * long chunks (fewer CTAs, each streaming its chunk twice). The merged top-k does not depend
 * on the chunking, so any valid shape gives the same draws. */
static bool rt_smp_t0_shape(int32_t B, int32_t V, int32_t K, int32_t *pC, int32_t *pL) {
    if (V >= (1 << 24) || K < 1 || K > SMP_FAST_MAX_K) return false;
    int32_t L0 = (B >= 16) ? 16384 : 4096;
    int32_t cmax = SMP_FAST_MAX_CAND / K;
    int32_t C = (V + L0 - 1) / L0;
    if (C > cmax) C = cmax;
    if (C < 1) C = 1;
    int32_t L = (V + C - 1) / C;
    C = (V + L - 1) / L;
    if (C > 65535 || L > SMP_T0_MAX_L || (int64_t)C * K > SMP_FAST_MAX_CAND) return false;
    *pC = C;
    *pL = L;
    return true;
}

/* Top-p-only kernels (section 6): tp2 chunking, about 1024 CTAs over the batch, chunks of 512 ..
 * 8192 elements (the draw rescans one of them; per-CTA bucket counts stay below 2^16), C2 <= 256
 * (one finalising thread per chunk). */
static void rt_smp_tp2_shape(int32_t B, int32_t V, int32_t *pC2, int32_t *pL2) {
    int32_t C2 = (1024 + B - 1) / B, cmax = (V + 511) / 512, cmin = (V + 8191) / 8192;
    if (C2 > cmax) C2 = cmax;
    if (C2 > 256) C2 = 256;
    if (C2 < cmin) C2 = cmin;
    if (C2 < 1) C2 = 1;
    int32_t L2 = (V + C2 - 1) / C2;
    *pC2 = (V + L2 - 1) / L2;
    *pL2 = L2;
}

/* Their workspace (each array 256-byte aligned): wms [B, C] x 8 B, wkf [B, C] x 16 B, per tp2 chunk the
 * mass / count of its buckets at or above each bucket (cum [B, C2, SMP_TP_NB] x 8 B, cc x 4 B), plan [B] x
 * 64 B, the chunk-local indices in bucket-descending order (srt [B, C2, L2] x 2 B). The row histogram
 * counts / masses [R, SMP_TP_NB] x 4 / 8 B must be zero when a call starts (tp2 re-zeroes it): it lives
 * in the stream slot's tpz (rt_smp_tpz_reserve), laid out for its row capacity R >= B, so calls of any B / C reuse it (growth allocates a
 * new zero-filled buffer). */
#define SMP_TP_AL(n) (((size_t)(n) + 255) & ~(size_t)255)
static size_t rt_smp_tp_bytes(int32_t B, int32_t C, int32_t C2, int32_t L2, size_t off[6]) {
    size_t sz[6] = { (size_t)B * C * 8, (size_t)B * C * 16, (size_t)B * C2 * SMP_TP_NB * 8, (size_t)B * C2 * SMP_TP_NB * 4,
                     (size_t)B * 64, (size_t)B * C2 * L2 * 2 };
    size_t o = 0;
    for (int i = 0; i < 6; ++i) {
        off[i] = o;
        o += SMP_TP_AL(sz[i]);
    }
    return o;
}

static bool rt_sampling_topk_topp(RtState *st, RtSlot *x, RtSlot *out, RtSlot *step,
                                  int32_t B, int32_t V, int32_t top_k, float top_p, float temperature,
                                  uint64_t seed, int32_t advance, RtSlot *probs, RtSlot *ids,
                                  char *errcode, char *errbuf, size_t errsz) {
    if (!isfinite(temperature)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "temperature must be finite (<= 0 means greedy)");
    }
    /* temperature so small that log2(e)/T overflows f32 is greedy decoding */
    if (!(temperature > 0.0f) || !(1.4426950408889634 / (double)temperature < (double)FLT_MAX)) {
        if (probs || ids) {
            return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "probs/ids outputs need temperature > 0");
        }
        return rt_sampling_argmax(st, x, out, B, V, errcode, errbuf, errsz); /* greedy */
    }
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    int dti = 0;
    if (!cx || !rt_smp_check_logits(x, B, V, &dti, errcode, errbuf, errsz) ||
        !rt_smp_check_i32_out(out, B, errcode, errbuf, errsz)) return false;
    if (!rt_smp_slot_ok(step, 1) || (step->dtype != DT_I64 && step->dtype != DT_U64)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "step must be a CUDA i64/u64 slot (numel >= 1)");
    }
    if (!(top_p > 0.0f) || isnan(top_p)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "top_p must be in (0, 1] (>= 1 disables)");
    }
    if ((probs == NULL) != (ids == NULL)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "probs and ids outputs go together");
    }
    int32_t keff = (top_k > 0 && top_k < V) ? top_k : 0;
    bool pon = top_p < 1.0f;
    int32_t mode = -1, K = 0, C = 1, L = V;
    bool t0 = false, tp = false;
    if (keff >= 1 && keff <= SMP_FAST_MAX_K && rt_smp_fast_shape(B, V, keff, &C, &L)) {
        /* exactly the shapes the chunked kernel takes; everything else stays on the general
         * kernel, as before. Within them the mode-0 kernel (same draws) takes all but tiny V. */
        mode = 0; K = keff;
        int32_t C0 = 0, L0 = 0;
        if (V >= SMP_T0_MIN_V && rt_smp_t0_shape(B, V, keff, &C0, &L0)) { C = C0; L = L0; t0 = true; }
    } else if (keff == 0 && pon && V > SMP_FAST_MAX_K && rt_smp_fast_shape(B, V, SMP_FAST_MAX_K, &C, &L)) {
        mode = 1; K = SMP_FAST_MAX_K;
        /* same draws as the chunked kernel + general fallback; below the crossover the chunked kernel
         * is faster (measured, bf16/f32, gaussian and LM-like rows) */
        tp = B <= SMP_TP_MAX_B && (V >= SMP_TP_MIN_V || (B <= 64 && V >= SMP_TP_MIN_V_SMALLB));
    } else if (keff == 0 && !pon && V < (1 << 30)) {
        mode = 2; K = 1;
        L = (B >= 16) ? 4096 : 2048;
        C = (int32_t)(((int64_t)V + L - 1) / L);
        if (C > SMP_FAST_MAX_L) { L = SMP_FAST_MAX_L; C = (int32_t)(((int64_t)V + L - 1) / L); }
        if (C > SMP_FAST_MAX_L) mode = -1;
    }
    if ((probs || ids) && mode != 0 && mode != 1) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "probs/ids outputs need 1 <= top_k <= 128 or top-p-only sampling");
    }
    if (probs && (!rt_smp_slot_ok(probs, (int64_t)B * K) || probs->dtype != DT_F32 ||
                  !rt_smp_slot_ok(ids, (int64_t)B * K) || (ids->dtype != DT_I32 && ids->dtype != DT_U32))) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "probs (f32) / ids (i32) need numel >= B * width (width = top_k, or 128 for top-p-only)");
    }
    {
        int64_t nlog = (int64_t)B * V, nbk = (int64_t)B * K;
        if (rt_smp_overlap(out, B, x, nlog) || rt_smp_overlap(out, B, step, 1) ||
            (advance && rt_smp_overlap(step, 1, x, nlog)) ||
            (probs && (rt_smp_overlap(probs, nbk, x, nlog) || rt_smp_overlap(probs, nbk, out, B) ||
                       rt_smp_overlap(probs, nbk, step, 1) || rt_smp_overlap(probs, nbk, ids, nbk) ||
                       rt_smp_overlap(ids, nbk, x, nlog) || rt_smp_overlap(ids, nbk, out, B) ||
                       rt_smp_overlap(ids, nbk, step, 1)))) {
            return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                               "SAMPLE_TOPK_TOPP: outputs must not overlap inputs or each other");
        }
    }
    size_t dyn = 0;
    size_t nk = (mode == 0 || mode == 1) ? (size_t)B * (size_t)C * (size_t)K : 0;
    size_t nms = (mode == 1 || mode == 2) ? (size_t)B * (size_t)C : 0;
    dyn = nk * 8 + nms * 8 + 64;
    size_t toff[6] = { 0 };
    int32_t C2 = 1, L2 = V;
    if (tp) {
        rt_smp_tp2_shape(B, V, &C2, &L2);
        dyn = rt_smp_tp_bytes(B, C, C2, L2, toff);
    }
    CUdeviceptr ws = 0, tpz = 0;
    int32_t tpz_rows = 0;
    if (!rt_smp_ws_reserve(st, cx, dyn, &ws, errcode, errbuf, errsz)) return false;
    if (tp && !rt_smp_tpz_reserve(st, cx, B, &tpz, &tpz_rows, errcode, errbuf, errsz)) return false;
    float cexp = (float)(1.4426950408889634 / (double)temperature);
    uint32_t seedlo = (uint32_t)(seed & 0xFFFFFFFFu), seedhi = (uint32_t)(seed >> 32);
    int32_t adv = advance ? 1 : 0;
    CUdeviceptr px = x->dev_ptr, po = out->dev_ptr, ps = step->dev_ptr;
    CUdeviceptr pdone_fast = ws + SMP_WS_DONE, pdone_gen = ws + SMP_WS_DONE + 4;
    CUdeviceptr pflag = ws + SMP_WS_FLAG;
    if (mode >= 0) {
        CUdeviceptr pwk = ws + SMP_WS_DYN, pwi = pwk + nk * 4, pwm = pwk + nk * 8;
        CUdeviceptr pcnt = ws + SMP_WS_TOPK_CNT;
        CUdeviceptr pfl = (mode == 1) ? pflag : 0;
        CUdeviceptr ppr = probs ? probs->dev_ptr : 0, pid = ids ? ids->dev_ptr : 0;
        int32_t fadv = (mode == 1) ? 0 : adv;
        if (tp) {
            CUdeviceptr pw0 = ws + SMP_WS_DYN, pwms = pw0 + toff[0], pwkf = pw0 + toff[1], pcum = pw0 + toff[2];
            CUdeviceptr pcc = pw0 + toff[3], ppl = pw0 + toff[4], psrt = pw0 + toff[5], phc = tpz;
            CUdeviceptr phm = phc + (size_t)tpz_rows * SMP_TP_NB * 4;
            void *p1[7] = { &px, &pwms, &pwkf, &V, &L, &C, &cexp };
            void *p2[16] = { &px, &pwkf, &pwms, &phc, &phm, &pcum, &pcnt, &ppl, &psrt, &pcc, &V, &L2, &C2, &C, &top_p, &cexp };
            void *p4[23] = { &px, &po, &ps, &pwms, &pdone_fast, &pfl, &ppr, &pid, &V, &C, &K, &top_p, &cexp, &seedlo, &seedhi,
                             &B, &pwkf, &ppl, &psrt, &pcc, &pcum, &L2, &C2 };
            if (!rt_smp_launch(st, cx->fn_tp1[dti], (unsigned)C, (unsigned)B, 256u, p1, "SAMPLE_TOPK_TOPP(tp1)",
                               errcode, errbuf, errsz) ||
                !rt_smp_launch(st, cx->fn_tp2[dti], (unsigned)C2, (unsigned)B, 256u, p2, "SAMPLE_TOPK_TOPP(tp2)",
                               errcode, errbuf, errsz) ||
                !rt_smp_launch(st, cx->fn_tp4[dti], (unsigned)B, 1u, 1024u, p4, "SAMPLE_TOPK_TOPP(tp4)",
                               errcode, errbuf, errsz)) return false;
        } else {
            void *params[22] = { &px, &po, &ps, &pwk, &pwi, &pwm, &pcnt, &pdone_fast, &pfl, &ppr, &pid,
                                 &V, &L, &C, &K, &mode, &top_p, &cexp, &seedlo, &seedhi, &fadv, &B };
            if (!rt_smp_launch(st, t0 ? cx->fn_topk0[dti] : cx->fn_topk[dti], (unsigned)C, (unsigned)B, 256u, params,
                               "SAMPLE_TOPK_TOPP", errcode, errbuf, errsz)) return false;
        }
        if (mode != 1) return true;
    }
    /* general kernel: K > 128 / oversized vocab, or the flagged rows of mode 1 */
    int32_t spt = 1;
    while ((int64_t)spt * 512 * 512 < (int64_t)V) spt <<= 1;
    int32_t segsh = 9;
    for (int32_t t = spt; t > 1; t >>= 1) segsh++;
    CUdeviceptr pfl = (mode == 1) ? pflag : 0;
    int32_t gk = keff;
    void *params[14] = { &px, &po, &ps, &pfl, &pdone_gen, &V, &gk, &top_p, &cexp, &seedlo, &seedhi, &adv, &B, &segsh };
    return rt_smp_launch(st, cx->fn_general[dti], (unsigned)B, 1u, 512u, params,
                         "SAMPLE_TOPK_TOPP(general)", errcode, errbuf, errsz);
}

static bool rt_sampling_rep_penalty(RtState *st, RtSlot *x, RtSlot *hist, int32_t B, int32_t V, int32_t H,
                                    float rep, float presence, float frequency,
                                    char *errcode, char *errbuf, size_t errsz) {
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    int dti = 0;
    if (!cx || !rt_smp_check_logits(x, B, V, &dti, errcode, errbuf, errsz)) return false;
    /* Each active lane increments its signed PTX history index by 256 before testing again. */
    if (H > SMP_MAX_H) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "history width exceeds the CUDA index range");
    }
    if (H < 0 || (H > 0 && (!rt_smp_slot_ok(hist, (int64_t)B * H) || (hist->dtype != DT_I32 && hist->dtype != DT_U32)))) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "history must be a CUDA i32 slot with numel >= B*H");
    }
    if (!(rep > 0.0f) || !isfinite(rep) || !isfinite(presence) || !isfinite(frequency)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz, "need finite penalties and repetition_penalty > 0");
    }
    if (H == 0) return true;
    if (rt_smp_overlap(x, (int64_t)B * V, hist, (int64_t)B * H)) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "SAMPLE_REP_PENALTY: logits must not overlap history");
    }
    CUdeviceptr px = x->dev_ptr, ph = hist->dev_ptr;
    void *params[7] = { &px, &ph, &V, &H, &rep, &presence, &frequency };
    unsigned gx = (unsigned)(((int64_t)V + 8191) / 8192);
    return rt_smp_launch(st, cx->fn_rep[dti], gx, (unsigned)B, 256u, params,
                         "SAMPLE_REP_PENALTY", errcode, errbuf, errsz);
}

static bool rt_sampling_swiglu(RtState *st, bool bwd, RtSlot *gu, RtSlot *dout, RtSlot *out,
                               int32_t M, int32_t H, int32_t layout,
                               char *errcode, char *errbuf, size_t errsz) {
    RtCudaSamplingCtx *cx = rt_cuda_ensure_sampling(st, errcode, errbuf, errsz);
    if (!cx) return false;
    int dti = rt_smp_dt_index(gu);
    if (M <= 0 || M > INT32_MAX - 65536 || H <= 0 || (layout != 0 && layout != 1) || dti < 0 ||
        (int64_t)H * 2 > (int64_t)INT32_MAX ||
        !rt_smp_slot_ok(gu, (int64_t)M * H * 2) || !out || out->dtype != gu->dtype ||
        !rt_smp_slot_ok(out, bwd ? (int64_t)M * H * 2 : (int64_t)M * H) ||
        (bwd && (!dout || dout->dtype != gu->dtype || !rt_smp_slot_ok(dout, (int64_t)M * H)))) {
        return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                           "SWIGLU_SPLIT: gate_up [M,2H], out/dout same CUDA f32|bf16 dtype, layout 0|1");
    }
    {
        int64_t nmh = (int64_t)M * H, nm2h = nmh * 2;
        if (!bwd) {
            if (rt_smp_overlap(out, nmh, gu, nm2h)) {
                return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                   "SWIGLU_SPLIT_FWD: out must not overlap gate_up");
            }
        } else {
            if (rt_smp_overlap(out, nm2h, dout, nmh) ||
                (out->dev_ptr != gu->dev_ptr && rt_smp_overlap(out, nm2h, gu, nm2h))) {
                return rt_smp_fail(errcode, "ERR_INVALID_ARG", errbuf, errsz,
                                   "SWIGLU_SPLIT_BWD: dgate_up must not overlap dout or partially overlap gate_up");
            }
        }
    }
    CUdeviceptr pg = gu->dev_ptr, pd = bwd ? dout->dev_ptr : 0, po = out->dev_ptr;
    int32_t vw = dti == 0 ? 4 : 8;
    bool aligned = ((pg | po | pd) & 15u) == 0;
    unsigned gy = (unsigned)(M < 65535 ? M : 65535);
    if (aligned && (H % vw) == 0) {
        unsigned gx = (unsigned)(((H / vw) + 255) / 256);
        if (bwd) {
            void *params[6] = { &pg, &pd, &po, &M, &H, &layout };
            return rt_smp_launch(st, cx->fn_swb_v[dti], gx, gy, 256u, params, "SWIGLU_SPLIT_BWD", errcode, errbuf, errsz);
        }
        void *params[5] = { &pg, &po, &M, &H, &layout };
        return rt_smp_launch(st, cx->fn_swf_v[dti], gx, gy, 256u, params, "SWIGLU_SPLIT_FWD", errcode, errbuf, errsz);
    }
    unsigned gx = (unsigned)((H + 255) / 256);
    int32_t isbf = dti;
    if (bwd) {
        void *params[7] = { &pg, &pd, &po, &M, &H, &layout, &isbf };
        return rt_smp_launch(st, cx->fn_swb_s, gx, gy, 256u, params, "SWIGLU_SPLIT_BWD", errcode, errbuf, errsz);
    }
    void *params[6] = { &pg, &po, &M, &H, &layout, &isbf };
    return rt_smp_launch(st, cx->fn_swf_s, gx, gy, 256u, params, "SWIGLU_SPLIT_FWD", errcode, errbuf, errsz);
}

static bool rt_smp_parse_f32(const char *s, float *out) {
    if (!s || !*s) return false;
    char *end = NULL;
    double v = strtod(s, &end);
    if (!end || *end != '\0') return false;
    *out = (float)v;
    return true;
}

/* Seeds are 64-bit patterns: accept unsigned decimal or a negative i64 (two's complement). */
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

/* RPC verbs. Returns 1 = handled OK, -1 = handled with error, 0 = not a sampling verb.
 *   SAMPLE_ARGMAX <logits> <out_i32> <B> <V>
 *   SAMPLE_TOPK_TOPP <logits> <out_i32> <step_i64> <B> <V> <top_k> <top_p> <temperature> <seed> <advance>
 *                    [<probs_f32> <ids_i32>]        (top_k <= 0 or >= V: off; top_p >= 1: off)
 *   SAMPLE_REP_PENALTY <logits> <hist_i32> <B> <V> <H> <repetition> <presence> <frequency>
 *   SWIGLU_SPLIT_FWD <gate_up> <out> <M> <H> <layout>
 *   SWIGLU_SPLIT_BWD <gate_up> <dout> <dgate_up> <M> <H> <layout> */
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
            pr = rt_smp_slot(st, toks[13]);
            id = rt_smp_slot(st, toks[14]);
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
