#ifndef ALIEN_ML_RT_CUDA_8GPU_SCALE_H
#define ALIEN_ML_RT_CUDA_8GPU_SCALE_H

/* -------------------------------------------------------------------------
 * 8-GPU Scale Extensions for alien-ml-rt:
 *   1. Built-in PTX 7.0 kernels (64-bit addressing, 0 spills sm_80/sm_90):
 *      - RING_ATTN_MERGE:       online-softmax accumulation (f32 / bf16 block -> f32 acc)
 *      - RING_ATTN_LSE_TO_NORM: converts global LSE -> FlashAttention-2 norm contract
 *      - RING_ATTN_SLICE_SEQ:   [BH, S_src, D] <-> [BH, S_dst, D] sequence slice copy
 *      - SCALE8_ADD_INPLACE:    dst += src (f32 or bf16, 64-bit indexed)
 *   2. NCCL_RING_EXCHANGE_ASYNC:
 *      - Non-blocking grouped P2P ring send/recv of 1..4 tensor pairs on pg's comm lane
 *        with wait_eid / done_eid event synchronization and full lane-audit tracking.
 *   3. N-Rank MoE Expert Parallelism (1 <= W <= 16):
 *      - MOE_EP_N_FORWARD: general N-rank EP forward (1..16 GPUs)
 *      - MOE_EP_N_FWD_BWD: general N-rank EP forward + backward with optional
 *        2-chunk pipelined async NCCL_ALLTOALL_ASYNC compute/comm overlap!
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stddef.h>

#define RT_SCALE8_EP_MAX_WORLD 16
#define RT_SCALE8_RING_MAX_PAIRS 4

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_8gpu_scale_ptx.h"
#endif

typedef struct {
    int64_t dev_ptr, numel, nbytes, alloc_bytes, dtype, is_cuda, present, slot_id;
} RtS8SlotDesc;
_Static_assert(sizeof(RtS8SlotDesc) == 64 && offsetof(RtS8SlotDesc, dev_ptr) == 0 &&
                   offsetof(RtS8SlotDesc, numel) == 8 && offsetof(RtS8SlotDesc, nbytes) == 16 &&
                   offsetof(RtS8SlotDesc, alloc_bytes) == 24 && offsetof(RtS8SlotDesc, dtype) == 32 &&
                   offsetof(RtS8SlotDesc, is_cuda) == 40 && offsetof(RtS8SlotDesc, present) == 48 &&
                   offsetof(RtS8SlotDesc, slot_id) == 56,
               "RtS8SlotDesc layout");

typedef struct {
    int64_t op, d0, d1, d2, d3, d4, d5, d6, d7, d8, d9, d10;
} RtS8ArgsDesc;
_Static_assert(sizeof(RtS8ArgsDesc) == 96 && offsetof(RtS8ArgsDesc, op) == 0 && offsetof(RtS8ArgsDesc, d0) == 8 &&
                   offsetof(RtS8ArgsDesc, d1) == 16 && offsetof(RtS8ArgsDesc, d2) == 24 &&
                   offsetof(RtS8ArgsDesc, d3) == 32 && offsetof(RtS8ArgsDesc, d4) == 40 &&
                   offsetof(RtS8ArgsDesc, d5) == 48 && offsetof(RtS8ArgsDesc, d6) == 56 &&
                   offsetof(RtS8ArgsDesc, d7) == 64 && offsetof(RtS8ArgsDesc, d8) == 72 &&
                   offsetof(RtS8ArgsDesc, d9) == 80 && offsetof(RtS8ArgsDesc, d10) == 88,
               "RtS8ArgsDesc layout");

typedef struct {
    int64_t fn_idx, gx, bx, ucnt, udw, aux0, aux1, aux2, aux3, aux4, err_code;
} RtS8PlanDesc;
_Static_assert(sizeof(RtS8PlanDesc) == 88 && offsetof(RtS8PlanDesc, fn_idx) == 0 && offsetof(RtS8PlanDesc, gx) == 8 &&
                   offsetof(RtS8PlanDesc, bx) == 16 && offsetof(RtS8PlanDesc, ucnt) == 24 &&
                   offsetof(RtS8PlanDesc, udw) == 32 && offsetof(RtS8PlanDesc, aux0) == 40 &&
                   offsetof(RtS8PlanDesc, aux1) == 48 && offsetof(RtS8PlanDesc, aux2) == 56 &&
                   offsetof(RtS8PlanDesc, aux3) == 64 && offsetof(RtS8PlanDesc, aux4) == 72 &&
                   offsetof(RtS8PlanDesc, err_code) == 80,
               "RtS8PlanDesc layout");

typedef struct {
    int64_t w, tokens, experts, topk, dim, hidden, overlap, has_dy, out_weights, out_nchunks, out_t0;
} RtS8MoeSpecDesc;
_Static_assert(sizeof(RtS8MoeSpecDesc) == 88 && offsetof(RtS8MoeSpecDesc, w) == 0 &&
                   offsetof(RtS8MoeSpecDesc, tokens) == 8 && offsetof(RtS8MoeSpecDesc, experts) == 16 &&
                   offsetof(RtS8MoeSpecDesc, topk) == 24 && offsetof(RtS8MoeSpecDesc, dim) == 32 &&
                   offsetof(RtS8MoeSpecDesc, hidden) == 40 && offsetof(RtS8MoeSpecDesc, overlap) == 48 &&
                   offsetof(RtS8MoeSpecDesc, has_dy) == 56 && offsetof(RtS8MoeSpecDesc, out_weights) == 64 &&
                   offsetof(RtS8MoeSpecDesc, out_nchunks) == 72 && offsetof(RtS8MoeSpecDesc, out_t0) == 80,
               "RtS8MoeSpecDesc layout");

typedef struct {
    uint32_t h0, h1, h2, h3, h4, w, rank, experts;
} RtS8MoePlanMeta;
_Static_assert(sizeof(RtS8MoePlanMeta) == 32 && offsetof(RtS8MoePlanMeta, h0) == 0 &&
                   offsetof(RtS8MoePlanMeta, h1) == 4 && offsetof(RtS8MoePlanMeta, h2) == 8 &&
                   offsetof(RtS8MoePlanMeta, h3) == 12 && offsetof(RtS8MoePlanMeta, h4) == 16 &&
                   offsetof(RtS8MoePlanMeta, w) == 20 && offsetof(RtS8MoePlanMeta, rank) == 24 &&
                   offsetof(RtS8MoePlanMeta, experts) == 28,
               "RtS8MoePlanMeta layout");
_Static_assert(sizeof(RtMoeSpan) == 24 && offsetof(RtMoeSpan, src) == 0 && offsetof(RtMoeSpan, dst) == 8 &&
                   offsetof(RtMoeSpan, bytes) == 16,
               "RtMoeSpan layout");

typedef struct {
    int64_t w, peer_buf, exp_buf, first, experts, capacity, row_bytes, reverse;
} RtS8MoeSpanArgs;
_Static_assert(sizeof(RtS8MoeSpanArgs) == 64 && offsetof(RtS8MoeSpanArgs, w) == 0 &&
                   offsetof(RtS8MoeSpanArgs, peer_buf) == 8 && offsetof(RtS8MoeSpanArgs, exp_buf) == 16 &&
                   offsetof(RtS8MoeSpanArgs, first) == 24 && offsetof(RtS8MoeSpanArgs, experts) == 32 &&
                   offsetof(RtS8MoeSpanArgs, capacity) == 40 && offsetof(RtS8MoeSpanArgs, row_bytes) == 48 &&
                   offsetof(RtS8MoeSpanArgs, reverse) == 56,
               "RtS8MoeSpanArgs layout");

typedef struct {
    RtS8MoeSpanArgs a;
    int32_t local_offsets[RT_MOE_MAX_EXPERTS];
} RtS8MoeReorderIn;
_Static_assert(offsetof(RtS8MoeReorderIn, a) == 0 && offsetof(RtS8MoeReorderIn, local_offsets) == 64,
               "RtS8MoeReorderIn layout");

typedef struct {
    RtMoeSpan spans[144];
    int64_t peer_row_scratch[16];
} RtS8MoeReorderBuf;
_Static_assert(sizeof(RtS8MoeReorderBuf) == 3584 && offsetof(RtS8MoeReorderBuf, spans) == 0 &&
                   offsetof(RtS8MoeReorderBuf, peer_row_scratch) == 3456,
               "RtS8MoeReorderBuf layout");

#ifndef ALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES
#error "rt_cuda_8gpu_scale.h requires -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES + rt_w8d_nccl_tp_ep_leaves_c.o"
#endif

#ifndef ALIEN_ML_RT_W8D_SPAN_DEFINED
#define ALIEN_ML_RT_W8D_SPAN_DEFINED 1
typedef struct {
    uint32_t off, slen;
} RtW8dSpan;
_Static_assert(sizeof(RtW8dSpan) == 8 && offsetof(RtW8dSpan, off) == 0 && offsetof(RtW8dSpan, slen) == 4,
               "RtW8dSpan layout");
#endif

typedef struct {
    int64_t vid, pg_id, seq, n_pairs, a0, a1, a2, a3, a4, a5, a6;
    uint64_t h[8];
    int64_t ntoks;
} RtW8dS8Req;
_Static_assert(sizeof(RtW8dS8Req) == 160 && offsetof(RtW8dS8Req, vid) == 0 && offsetof(RtW8dS8Req, pg_id) == 8 &&
                   offsetof(RtW8dS8Req, seq) == 16 && offsetof(RtW8dS8Req, n_pairs) == 24 &&
                   offsetof(RtW8dS8Req, a0) == 32 && offsetof(RtW8dS8Req, a1) == 40 && offsetof(RtW8dS8Req, a2) == 48 &&
                   offsetof(RtW8dS8Req, a3) == 56 && offsetof(RtW8dS8Req, a4) == 64 && offsetof(RtW8dS8Req, a5) == 72 &&
                   offsetof(RtW8dS8Req, a6) == 80 && offsetof(RtW8dS8Req, h) == 88 &&
                   offsetof(RtW8dS8Req, ntoks) == 152 && sizeof(RtCudaStreamsState) == 3488 &&
                   offsetof(RtCudaStreamsState, events) == 288 && offsetof(RtCudaStreamsState, event_used) == 800 &&
                   offsetof(RtCudaStreamsState, event_recorded) == 864 &&
                   offsetof(RtCudaStreamsState, event_captured) == 1848 &&
                   offsetof(RtCudaStreamsState, event_dep) == 1912 &&
                   offsetof(RtCudaStreamsState, event_dep[0]) == 1912 &&
                   sizeof(((RtCudaStreamsState *)0)->event_dep[0]) == 8 && RT_MAX_EVENTS == 64 &&
                   RT_SCALE8_RING_MAX_PAIRS == 4 && RT_SCALE8_EP_MAX_WORLD == 16,
               "W8D S8 struct layout mismatch");

extern int64_t w8d_s8_parse_dispatch(const uint8_t *flat, int64_t flen, const uint8_t *spans, int64_t slen,
                                     uint8_t *req, int64_t rlen);
extern int64_t w8d_s8_event_alloc_idx(const uint8_t *ss, int64_t sslen);
extern int64_t w8d_s8_event_slot_update(uint8_t *ss, int64_t sslen, int64_t eid, int64_t mode, int64_t ev_or_dep);
extern int64_t w8d_s8_chunk_collect_handles(uint8_t *ch, int64_t chlen, int64_t drop_views, uint8_t *out_hs,
                                            int64_t hlen);
extern int64_t w8d_s8_epn_chunk_plan(const uint8_t *cfg, int64_t clen, uint8_t *out, int64_t olen);
extern int64_t w8d_s8_epn_pipe_schedule(int64_t mode, uint8_t *out, int64_t olen);
extern int64_t w8d_s8_ring_plan(int64_t n_pairs, const uint8_t *slots, int64_t slen, const uint8_t *plan, int64_t plen,
                                uint8_t *out, int64_t olen);
extern int64_t w8d_s8_pack_ptx_kargs(int64_t op, const uint8_t *req, int64_t rlen, const uint8_t *sptrs, int64_t splen,
                                     const uint8_t *pl, int64_t plen, uint8_t *out, int64_t olen);

typedef struct { int64_t op, c, a, b, d, e, f, g; } RtS8MoeOp;
_Static_assert(sizeof(RtS8MoeOp) == 64 && offsetof(RtS8MoeOp, op) == 0 && offsetof(RtS8MoeOp, c) == 8 &&
                   offsetof(RtS8MoeOp, a) == 16 && offsetof(RtS8MoeOp, b) == 24 && offsetof(RtS8MoeOp, d) == 32 &&
                   offsetof(RtS8MoeOp, e) == 40 && offsetof(RtS8MoeOp, f) == 48 && offsetof(RtS8MoeOp, g) == 56,
               "RtS8MoeOp layout");

#ifndef ALIEN_ML_HAVE_W3C_LEAVES
#error "rt_cuda_8gpu_scale.h requires -DALIEN_ML_HAVE_W3C_LEAVES + rt_dist_hostred_8gpu_leaves.o"
#endif
extern int64_t s8_as_plan_op(const uint8_t *args, int64_t an, const uint8_t *slots, int64_t sn, uint8_t *plan,
                             int64_t pn);
extern int64_t s8_as_moe_validate(uint8_t *spec, int64_t spn, const uint8_t *slots, int64_t sln);
extern int64_t s8_as_moe_padded_numel(int64_t w, int64_t cap, int64_t dim, uint8_t *out, int64_t on);
extern int64_t s8_as_moe_plan_counts(const uint8_t *counts, int64_t cn, const uint8_t *meta, int64_t mn, uint8_t *offs,
                                     int64_t on);
extern int64_t s8_as_moe_reorder_spans(const uint8_t *ao, int64_t aon, const uint8_t *counts, int64_t cn, uint8_t *sp,
                                       int64_t spn);
extern int64_t s8_as_moe_pack_spans(const uint8_t *args, int64_t an, const uint8_t *offs, int64_t on, uint8_t *sp,
                                    int64_t spn);
extern int64_t s8_as_moe_plan_prep(const uint8_t *cfg, int64_t clen, uint8_t *ops, int64_t olen);
extern int64_t s8_as_moe_plan_exec(const uint8_t *cfg, int64_t clen, const uint8_t *pst, int64_t plen, uint8_t *ops,
                                   int64_t olen);

typedef struct {
    CUmodule mod;
    CUcontext ctx;
    CUfunction fns[8];
} RtScale8Mod;

static void rt_scale8_shutdown(RtState *st) {
    RtScale8Mod *s8 = st ? (RtScale8Mod *)st->scale8_state : NULL;
    if (!s8) return;
    if (s8->mod && st->is_cuda && st->cu.loaded && !st->poisoned &&
        !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuModuleUnload) {
        (void)st->cu.cuModuleUnload(s8->mod);
    } else if (s8->mod && (st->cu.is_capturing || st->cu.capture_stuck)) {
        (void)rt_cublas_defer_stuck_handle((void *)s8->mod);
    }
    free(s8);
    st->scale8_state = NULL;
}

static bool rt_scale8_ensure_mod(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded) return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "8-GPU scale verbs require a CUDA session");
    RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
    if (s8 && s8->mod && s8->ctx == st->cu.ctx) return true;
    if (st->cu.is_capturing) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CAPTURE", "run SCALE8_PREPARE before CUDA Graph capture");
    if (!s8) {
        s8 = (RtScale8Mod *)calloc(1, sizeof(*s8));
        if (!s8) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "scale8 state allocation failed");
        st->scale8_state = s8;
    }
    if (s8->mod && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(s8->mod);
    memset(s8, 0, sizeof(*s8));
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "scale8: built without generated PTX overlay");
#else
    CUmodule m = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&m, RT_CUDA_8GPU_SCALE_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !m) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuModuleLoadDataEx(scale8) failed: %d", (int)r);
    static const char *const names[8] = {"scale8_ring_merge_f32", "scale8_ring_merge_bf16",   "scale8_ring_lse_to_norm",
                                         "scale8_add_f32",        "scale8_add_bf16",          "scale8_slice_seq",
                                         "scale8_add_f32_v4",     "scale8_ring_merge_bf16_v4"};
    CUfunction fns[8] = {0};
    for (int i = 0; i < 8; ++i) {
        if (st->cu.cuModuleGetFunction(&fns[i], m, names[i]) != CUDA_SUCCESS || !fns[i]) {
            if (st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload(m);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuModuleGetFunction(%s) failed", names[i]);
        }
    }
    s8->mod = m;
    s8->ctx = st->cu.ctx;
    memcpy(s8->fns, fns, sizeof(fns));
    return true;
#endif
}

static inline void rt_scale8_fill_slot(RtS8SlotDesc *d, const RtSlot *s) {
    *d = s ? (RtS8SlotDesc){(int64_t)(uint64_t)s->dev_ptr, s->numel, (int64_t)(uint64_t)s->nbytes,
                            (int64_t)(uint64_t)s->alloc_bytes, (int64_t)s->dtype, s->is_cuda ? 1 : 0, 1,
                            (int64_t)(uintptr_t)s}
           : (RtS8SlotDesc){0};
}

static bool rt_scale8_launch(RtState *st, int fn_idx, unsigned int gx, unsigned int bx, void **params, const char *what,
                             char *errcode, char *errbuf, size_t errsz) {
    if (!rt_scale8_ensure_mod(st, errcode, errbuf, errsz)) return false;
    RtScale8Mod *s8 = (RtScale8Mod *)st->scale8_state;
    CUresult r = st->cu.cuLaunchKernel(s8->fns[fn_idx], gx, 1u, 1u, bx, 1u, 1u, 0u, st->cu.stream, params, NULL);
    if (r != CUDA_SUCCESS) {
        rt_cgraph_mark_failed(st);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "%s launch failed: %d", what, (int)r);
    }
    st->cuda_launches++;
    return true;
}

/* Shared validation + Alien-S kargs packing + PTX launch for scale8 ops 1..4. */
static bool rt_scale8_exec_ptx(RtState *st, int op, int n_slots, const RtW8dS8Req *req, const char *what, char *errcode,
                               char *errbuf, size_t errsz) {
    RtS8SlotDesc ds[4]; uint64_t sptrs[4] = {0};
    for (int i = 0; i < n_slots; ++i) {
        RtSlot *s = rt_lookup_handle(st, req->h[i]);
        rt_scale8_fill_slot(&ds[i], s);
        if (s) sptrs[i] = (uint64_t)s->dev_ptr;
    }
    RtS8ArgsDesc ar = {op, req->a0, req->a1, req->a2, req->a3, req->a4, req->a5, req->a6, 0, 0, 0, 0};
    RtS8PlanDesc pl = {0};
    int64_t rc = s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                               (int64_t)((size_t)n_slots * sizeof(RtS8SlotDesc)), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0)
        return rt_dist_errf(errcode, errbuf, errsz,
                            rc == -4 ? "ERR_PARSE" : (rc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG"),
                            rc == -1 ? "%s: stale handle" : "%s: invalid args, dtype, alignment, or aliasing", what);
    if (op == 1 && pl.aux0 != 0) return true;
    uint64_t ka[9] = {0};
    int64_t nk = w8d_s8_pack_ptx_kargs(op, (const uint8_t *)req, (int64_t)sizeof(*req), (const uint8_t *)sptrs,
                                       (int64_t)sizeof(sptrs), (const uint8_t *)&pl, (int64_t)sizeof(pl), (uint8_t *)ka,
                                       (int64_t)sizeof(ka));
    if (nk < 1) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s: kargs pack failed", what);
    void *params[9];
    for (int64_t i = 0; i < nk; ++i) params[i] = &ka[i];
    return rt_scale8_launch(st, (int)pl.fn_idx, (unsigned)pl.gx, (unsigned)pl.bx, params, what, errcode, errbuf, errsz);
}

static bool rt_scale8_add_inplace(RtState *st, uint64_t dst_h, uint64_t src_h, int64_t n, char *errcode, char *errbuf,
                                  size_t errsz) {
    RtW8dS8Req req = {.a0 = n, .h = {dst_h, src_h}};
    return rt_scale8_exec_ptx(st, 1, 2, &req, "SCALE8_ADD_INPLACE", errcode, errbuf, errsz);
}

/* Async Grouped P2P Ring Exchange (1..4 tensor pairs on pg's comm lane). */
static bool rt_nccl_ring_exchange_async(RtState *st, int pg_id, int send_peer, int recv_peer, int wait_eid,
                                        int done_eid, int n_pairs, const uint64_t *send_hs, const uint64_t *recv_hs,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC is not allowed during CUDA Graph capture");
    if (n_pairs < 1 || n_pairs > RT_SCALE8_RING_MAX_PAIRS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC supports 1..%d pairs", RT_SCALE8_RING_MAX_PAIRS);
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    RtDistGroup *pg = ss ? rt_dist_get_group(pg_id, errcode, errbuf, errsz) : NULL;
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC requires an active nccl process group");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "NCCL P2P symbols unavailable for NCCL_RING_EXCHANGE_ASYNC");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz)) return false;
    RtS8SlotDesc ds[2 * RT_SCALE8_RING_MAX_PAIRS];
    for (int i = 0; i < n_pairs; ++i) {
        rt_scale8_fill_slot(&ds[2 * i], rt_lookup_handle(st, send_hs[i]));
        rt_scale8_fill_slot(&ds[2 * i + 1], rt_lookup_handle(st, recv_hs[i]));
    }
    RtS8ArgsDesc ar = {5, n_pairs, pg->world_size, pg->rank, send_peer, recv_peer, 0, 0, 0, 0, 0, 0};
    RtS8PlanDesc pl = {0};
    int64_t rc = s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                               (int64_t)((size_t)(2 * n_pairs) * sizeof(RtS8SlotDesc)),
                               (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, rc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            rc == -1 ? "stale handle in NCCL_RING_EXCHANGE_ASYNC"
                                     : "NCCL_RING_EXCHANGE_ASYNC invalid peer, dtype, aliasing, or overflow");
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz) ||
        !rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++; L->seq++;
    RtFxAuditRec arec = {pg_id, RT_FX_AUDIT_ASYNC + 6, pl.ucnt, (int32_t)ds[0].dtype, n_pairs, 0};
    if (!rt_streams_lane_audit(st, ss, pg, &arec, errcode, errbuf, errsz)) return false;
    uint64_t rops[RT_SCALE8_RING_MAX_PAIRS][5];
    int64_t nrops = w8d_s8_ring_plan(n_pairs, (const uint8_t *)ds,
                                     (int64_t)((size_t)(2 * n_pairs) * sizeof(RtS8SlotDesc)),
                                     (const uint8_t *)&pl, (int64_t)sizeof(pl),
                                     (uint8_t *)rops, (int64_t)sizeof(rops));
    if (nrops < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC plan failed");
    if (nrops > 0) rt_streams_lane_mark(st, ss, pg_id);
    if (pl.aux0 != 0) {
        for (int64_t i = 0; i < nrops; ++i) {
            CUresult cr = st->cu.cuMemcpyDtoDAsync_v2
                              ? st->cu.cuMemcpyDtoDAsync_v2((CUdeviceptr)rops[i][1], (CUdeviceptr)rops[i][0],
                                                            (size_t)rops[i][2], L->stream) : (CUresult)1;
            if (cr != CUDA_SUCCESS)
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA",
                                    "NCCL_RING_EXCHANGE_ASYNC self-copy failed: %d", (int)cr);
        }
    } else if (nrops > 0) {
        bool started = (g_nccl_p2p.ncclGroupStart() == ncclSuccess), ok = started;
        for (int64_t i = 0; ok && i < nrops; ++i) {
            if (g_nccl_p2p.ncclSend((const void *)(uintptr_t)rops[i][0], (size_t)rops[i][2], (ncclDataType_t)rops[i][3],
                                    send_peer, pg->nccl_comm, L->stream) != ncclSuccess ||
                g_nccl_p2p.ncclRecv((void *)(uintptr_t)rops[i][1], (size_t)rops[i][2], (ncclDataType_t)rops[i][3],
                                    recv_peer, pg->nccl_comm, L->stream) != ncclSuccess) ok = false;
        }
        if (started && g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        if (!ok) {
            rt_nccl_abort_comm(pg);
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL",
                                "NCCL_RING_EXCHANGE_ASYNC grouped send/recv failed");
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

/* General N-Rank MoE Expert Parallelism (1 <= W <= 16), Forward + Backward. */
static bool rt_moe_epn_flush_spans(RtState *st, const RtMoeSpan *spans, int64_t nr, char *errcode, char *errbuf,
                                   size_t errsz) {
    if (nr < 0) return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N span plan failed");
    for (int64_t pos = 0; pos < nr; pos += RT_MOE_MAX_SPANS) {
        unsigned batch = (unsigned)((nr - pos > RT_MOE_MAX_SPANS) ? RT_MOE_MAX_SPANS : (nr - pos));
        RtMoeSpanList plan;
        memcpy(plan.spans, spans + pos, (size_t)batch * sizeof(RtMoeSpan));
        if (!rt_moe_copy_spans(st, &plan, batch, errcode, errbuf, errsz)) return false;
    }
    return true;
}

static bool rt_moe_epn_plan(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, RtDtype dtype, RtMoeLayerShape s,
                            uint64_t count_h,
                            int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS],
                            int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1],
                            int32_t expert_offsets[RT_MOE_MAX_EXPERTS + 1],
                            int *capacity, char *errcode, char *errbuf, size_t errsz) {
    const int W = pg->world_size, fields = RT_MOE_EP_FIELDS, len = fields + RT_MOE_MAX_EXPERTS;
    int32_t header[RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS] = {s.experts, s.dim, s.hidden, s.topk, (int32_t)dtype};
    uint64_t send = 0, gathered = 0, out_h = 0;
    bool ok = false;
    CUdeviceptr send_ptr = rt_moe_alloc(st, DT_I32, len, &send, errcode, errbuf, errsz);
    if (!send_ptr || !rt_moe_alloc(st, DT_I32, (int64_t)len * W, &gathered, errcode, errbuf, errsz) ||
        !dist_host_to_slot(st, rt_lookup_handle(st, send), header, sizeof(header), errcode, errbuf, errsz)) goto done;
    if (count_h && !rt_moe_ep_copy(st, send_ptr + fields * sizeof(int32_t),
                                   rt_lookup_handle(st, count_h)->dev_ptr, (size_t)s.experts * sizeof(int32_t),
                                   errcode, errbuf, errsz)) goto done;
    if (!rt_dist_allgather_into(st, pg_id, seq, send, gathered, &out_h, errcode, errbuf, errsz) ||
        !rt_moe_sync_ok(st, rt_cu_dtoh(st, counts, rt_lookup_handle(st, gathered)->dev_ptr,
                                       sizeof(int32_t) * (size_t)len * (size_t)W),
                        "MoE EP-N count readback", errcode, errbuf, errsz)) goto done;
    RtS8MoePlanMeta pm = {(uint32_t)header[0], (uint32_t)header[1], (uint32_t)header[2], (uint32_t)header[3],
                          (uint32_t)header[4], (uint32_t)W, (uint32_t)pg->rank, (uint32_t)s.experts};
    int32_t offs_buf[2 * (RT_MOE_MAX_EXPERTS + 1)];
    int64_t cap = s8_as_moe_plan_counts((const uint8_t *)counts, (int64_t)(sizeof(int32_t) * (size_t)len * (size_t)W),
                                        (const uint8_t *)&pm, (int64_t)sizeof(pm),
                                        (uint8_t *)offs_buf, (int64_t)sizeof(offs_buf));
    if (cap == -1) {
        rt_dist_abort_group_consistent(pg);
        rt_moe_fail(errcode, errbuf, errsz, "ERR_DIST_SCHEDULE_MISMATCH", "MoE EP-N ranks disagree on layer shape");
        goto done;
    }
    if (cap < 0) {
        rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or overflowing MoE EP-N route counts");
        goto done;
    }
    *capacity = (int)cap;
    memcpy(source_offsets, offs_buf, (RT_MOE_MAX_EXPERTS + 1) * sizeof(int32_t));
    memcpy(expert_offsets, offs_buf + (RT_MOE_MAX_EXPERTS + 1), (RT_MOE_MAX_EXPERTS + 1) * sizeof(int32_t));
    ok = true;
done:
    rt_moe_drop(st, gathered); rt_moe_drop(st, send);
    return ok;
}

static bool rt_moe_epn_validate(RtState *st, int W, const uint64_t *ins, RtMoeLayerShape s, int overlap, bool has_dy,
                                RtS8MoeSpecDesc *sp, RtSlot *out_slots[5], char *errcode, char *errbuf, size_t errsz) {
    RtS8SlotDesc ds[5]; int n = has_dy ? 5 : 4;
    for (int i = 0; i < n; ++i) {
        out_slots[i] = rt_lookup_handle(st, ins[i]);
        rt_scale8_fill_slot(&ds[i], out_slots[i]);
    }
    *sp = (RtS8MoeSpecDesc){W, s.tokens, s.experts, s.topk, s.dim, s.hidden, overlap, has_dy ? 1 : 0, 0, 0, 0};
    int64_t rc = s8_as_moe_validate((uint8_t *)sp, (int64_t)sizeof(*sp), (const uint8_t *)ds,
                                    (int64_t)((size_t)n * sizeof(RtS8SlotDesc)));
    if (rc == 0) return true;
    return rt_moe_fail(errcode, errbuf, errsz, rc == -4 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                       rc == -4 ? "stale MoE tensor handle" : "invalid MoE EP-N shape, dtype, or slot size");
}

/* Allocates a temporary non-timing event slot from RtCudaStreamsState (freed before return). */
static int rt_scale8_temp_event_alloc(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf, size_t errsz) {
    int64_t eid = w8d_s8_event_alloc_idx((const uint8_t *)ss, (int64_t)sizeof(*ss));
    if (eid < 0) { rt_moe_fail(errcode, errbuf, errsz, "ERR_OOM", "scale8: event pool exhausted"); return -1; }
    CUevent ev = NULL;
    if (!st->cu.cuEventCreate || st->cu.cuEventCreate(&ev, 2u) != CUDA_SUCCESS || !ev) {
        rt_moe_fail(errcode, errbuf, errsz, "ERR_CUDA", "scale8 temp event creation failed"); return -1;
    }
    (void)w8d_s8_event_slot_update((uint8_t *)ss, (int64_t)sizeof(*ss), eid, 1, (int64_t)(uintptr_t)ev);
    return (int)eid;
}

static void rt_scale8_temp_event_free(RtState *st, RtCudaStreamsState *ss, int eid) {
    if (!ss || eid < 1 || eid >= RT_MAX_EVENTS) return;
    uint64_t old = (uint64_t)w8d_s8_event_slot_update((uint8_t *)ss, (int64_t)sizeof(*ss), eid, 2, 0);
    if (old != 0u && st->cu.cuEventDestroy_v2) (void)st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)old);
}

static bool rt_scale8_ev_record_compute(RtState *st, RtCudaStreamsState *ss, int eid,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!ss || eid < 0 || eid >= RT_MAX_EVENTS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "scale8 invalid event id");
    if (st->cu.cuEventRecord(ss->events[eid], st->cu.stream) != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "scale8 cuEventRecord failed");
    uint64_t *sdep = rt_streams_dep_of_stream(ss, st->cu.stream);
    (void)w8d_s8_event_slot_update((uint8_t *)ss, (int64_t)sizeof(*ss), eid, 3, sdep ? (int64_t)sdep[0] : 0);
    return true;
}

typedef struct {
    int tokens, tok_off;
    uint64_t x_h, logits_h, dy_h, route[7];
    uint64_t sorted_x, sorted_y, dsorted_y, dweights, dsorted_x;
    uint64_t send_f, recv_f, local_x, local_y, ret_f;
    uint64_t send_b, recv_b, local_dy, local_dx, ret_b, offs_h;
    uint64_t out_h, dx_h, dgate_h, ddown_h;
    int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1], expert_offsets[RT_MOE_MAX_EXPERTS + 1];
    int capacity, rows;
} RtMoeEpChunk;
_Static_assert(sizeof(RtMoeEpChunk) == 9800 && offsetof(RtMoeEpChunk, x_h) == 8 &&
                   offsetof(RtMoeEpChunk, logits_h) == 16 && offsetof(RtMoeEpChunk, dy_h) == 24 &&
                   offsetof(RtMoeEpChunk, route) == 32 && offsetof(RtMoeEpChunk, sorted_x) == 88 &&
                   offsetof(RtMoeEpChunk, sorted_y) == 96 && offsetof(RtMoeEpChunk, dsorted_y) == 104 &&
                   offsetof(RtMoeEpChunk, dweights) == 112 && offsetof(RtMoeEpChunk, dsorted_x) == 120 &&
                   offsetof(RtMoeEpChunk, send_f) == 128 && offsetof(RtMoeEpChunk, recv_f) == 136 &&
                   offsetof(RtMoeEpChunk, local_x) == 144 && offsetof(RtMoeEpChunk, local_y) == 152 &&
                   offsetof(RtMoeEpChunk, ret_f) == 160 && offsetof(RtMoeEpChunk, send_b) == 168 &&
                   offsetof(RtMoeEpChunk, recv_b) == 176 && offsetof(RtMoeEpChunk, local_dy) == 184 &&
                   offsetof(RtMoeEpChunk, local_dx) == 192 && offsetof(RtMoeEpChunk, ret_b) == 200 &&
                   offsetof(RtMoeEpChunk, offs_h) == 208 && offsetof(RtMoeEpChunk, out_h) == 216 &&
                   offsetof(RtMoeEpChunk, dx_h) == 224 && offsetof(RtMoeEpChunk, dgate_h) == 232 &&
                   offsetof(RtMoeEpChunk, ddown_h) == 240,
               "W8D RtMoeEpChunk layout mismatch");

static inline uint64_t *rt_s8_ch_h(RtMoeEpChunk *c, int64_t off) { return (uint64_t *)((uint8_t *)c + off); }
static inline CUdeviceptr rt_s8_dev(RtState *st, uint64_t h) { return h ? rt_lookup_handle(st, h)->dev_ptr : 0; }

/* Executes an Alien-S planned RtS8MoeOp sequence for W==1, W>1 fwd, and W>1 fwd+bwd (sync/overlap). */
static bool rt_moe_epn_run_ops(RtState *st, RtCudaStreamsState *ss, int pg_id, int64_t seq, int W, int first, int local,
                               RtDtype dt, RtMoeLayerShape s, size_t rb, int64_t weights, const uint64_t ins[5],
                               RtSlot *sl[5], RtMoeEpChunk ch[2], uint64_t full_route[7], uint64_t *full_dw,
                               uint64_t outs[5], const int evs[6], float aux_grad, const RtS8MoeOp *ops, int64_t nops,
                               char *ec, char *eb, size_t es) {
    for (int64_t i = 0; i < nops; ++i) {
        const RtS8MoeOp *o = &ops[i];
        RtMoeEpChunk *ck = &ch[o->c < 2 ? o->c : 0];
        if (o->op == 1) {
            CUdeviceptr p = rt_moe_alloc(st, (RtDtype)o->b, o->d, rt_s8_ch_h(ck, o->a), ec, eb, es);
            if (!p || !rt_moe_ep_copy(st, p, sl[o->e]->dev_ptr + (size_t)o->f, (size_t)o->g, ec, eb, es)) return false;
        } else if (o->op == 2) {
            if (!rt_moe_route(st, o->c == 2 ? ins[1] : *rt_s8_ch_h(ck, o->a), (int)o->b, s.experts, s.topk,
                              o->c == 2 ? full_route : ck->route, ec, eb, es)) return false;
        } else if (o->op == 3) {
            if (!rt_moe_permute(st, ck->x_h, ck->route[5], (int)o->b, s.topk, s.dim, &ck->sorted_x, ec, eb, es))
                return false;
        } else if (o->op == 4) {
            uint64_t gin[4] = {ck->sorted_x, ck->route[4], ins[2], ins[3]};
            if (!rt_moe_grouped(st, dt, gin, (int)o->b, s.experts, s.dim, s.hidden, &ck->sorted_y, ec, eb, es))
                return false;
        } else if (o->op == 5) {
            RtS8MoeSpanArgs sa = {W, (int64_t)rt_s8_dev(st, *rt_s8_ch_h(ck, o->a)),
                                  (int64_t)rt_s8_dev(st, *rt_s8_ch_h(ck, o->b)), 0, local, ck->capacity,
                                  (int64_t)rb, o->d};
            RtMoeSpan sp[32] = {0};
            int64_t nr = s8_as_moe_pack_spans((const uint8_t *)&sa, 64, (const uint8_t *)ck->source_offsets,
                                              (int64_t)((RT_MOE_MAX_EXPERTS + 1) * 4),
                                              (uint8_t *)sp, (int64_t)sizeof(sp));
            if (!rt_moe_epn_flush_spans(st, sp, nr, ec, eb, es)) return false;
        } else if (o->op == 6) {
            uint64_t sh = *rt_s8_ch_h(ck, o->a), rh = *rt_s8_ch_h(ck, o->b), tmp = 0;
            bool ok = (ss && o->d >= 0) ? (rt_scale8_ev_record_compute(st, ss, evs[o->d], ec, eb, es) &&
                                           rt_nccl_alltoall_async(st, pg_id, sh, rh, evs[o->d], evs[o->e], ec, eb, es))
                                        : rt_nccl_alltoall(st, pg_id, seq + o->f, sh, rh, &tmp, ec, eb, es);
            if (!ok) return false;
        } else if (o->op == 7) {
            RtS8MoeReorderIn rin; memset(&rin, 0, sizeof(rin));
            rin.a = (RtS8MoeSpanArgs){W, (int64_t)rt_s8_dev(st, *rt_s8_ch_h(ck, o->a)),
                                      o->b ? (int64_t)rt_s8_dev(st, *rt_s8_ch_h(ck, o->b)) : 0, first, local,
                                      ck->capacity, (int64_t)rb, o->d};
            if (local > 0 && local <= RT_MOE_MAX_EXPERTS)
                memcpy(rin.local_offsets, ck->expert_offsets, (size_t)local * 4u);
            RtS8MoeReorderBuf rbuf; memset(&rbuf, 0, sizeof(rbuf));
            int64_t nr = s8_as_moe_reorder_spans((const uint8_t *)&rin, (int64_t)sizeof(rin),
                                                 (const uint8_t *)ck->counts,
                                                 (int64_t)((size_t)W * (RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS) * 4u),
                                                 (uint8_t *)&rbuf, (int64_t)sizeof(rbuf));
            if (!rt_moe_epn_flush_spans(st, rbuf.spans, nr, ec, eb, es)) return false;
        } else if (o->op == 8) {
            if (!rt_moe_experts(st, dt, rt_s8_dev(st, ck->local_x), sl[2]->dev_ptr, sl[3]->dev_ptr,
                                rt_s8_dev(st, ck->local_y), ck->expert_offsets, ck->rows, local,
                                s.dim, s.hidden, ec, eb, es))
                return false;
        } else if (o->op == 9) {
            uint64_t *dst = o->d >= 0 ? &outs[o->d] : (o->d == -1 ? &ck->out_h : &ck->dx_h);
            if (!rt_moe_combine(st, *rt_s8_ch_h(ck, o->a), ck->route[5], o->b ? ck->route[1] : 0,
                                ck->tokens, s.topk, s.dim, dst, ec, eb, es))
                return false;
        } else if (o->op == 10) {
            uint64_t uin[4] = {ck->dy_h, ck->sorted_y, ck->route[5], ck->route[1]}, ub[2] = {0};
            bool uok = rt_moe_unperm_bwd(st, uin, ck->tokens, s.topk, s.dim, ub, ec, eb, es);
            ck->dsorted_y = ub[0]; ck->dweights = ub[1];
            if (!uok) return false;
        } else if (o->op == 11) {
            const uint64_t *rt_arr = (o->a == 1) ? full_route : ch[0].route;
            uint64_t dw_h = ch[0].dweights;
            if (o->a == 1) {
                CUdeviceptr po = rt_moe_alloc(st, dt, (int64_t)s.tokens * s.dim, &outs[0], ec, eb, es);
                CUdeviceptr pdw = po ? rt_moe_alloc(st, DT_F32, (int64_t)s.tokens * s.topk, full_dw, ec, eb, es) : 0;
                if (!pdw || !rt_moe_ep_copy(st, po, rt_s8_dev(st, ch[0].out_h), (size_t)o->d, ec, eb, es) ||
                    !rt_moe_ep_copy(st, po + (size_t)o->d, rt_s8_dev(st, ch[1].out_h), (size_t)o->e, ec, eb, es) ||
                    !rt_moe_ep_copy(st, pdw, rt_s8_dev(st, ch[0].dweights), (size_t)o->f, ec, eb, es) ||
                    !rt_moe_ep_copy(st, pdw + (size_t)o->f, rt_s8_dev(st, ch[1].dweights),
                                    (size_t)o->g, ec, eb, es))
                    return false;
                dw_h = *full_dw;
            } else if (o->a == 0) { outs[0] = ch[0].out_h; ch[0].out_h = 0; }
            uint64_t rin[5] = {rt_arr[2], rt_arr[0], rt_arr[1], rt_arr[3], dw_h};
            if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2], ec, eb, es)) return false;
        } else if (o->op == 12) {
            if (o->d) {
                CUdeviceptr dg = rt_moe_alloc(st, dt, weights, &ck->dgate_h, ec, eb, es);
                CUdeviceptr dd = dg ? rt_moe_alloc(st, dt, weights / 2, &ck->ddown_h, ec, eb, es) : 0;
                if (!dd || !rt_moe_zero(st, dg, (size_t)weights * rt_dtype_size(dt), ec, eb, es) ||
                    !rt_moe_zero(st, dd, (size_t)(weights / 2) * rt_dtype_size(dt), ec, eb, es)) return false;
            } else {
                uint64_t gb[3] = {0}, bin[5] = {o->a ? ck->sorted_x : ck->local_x, o->a ? ck->dsorted_y : ck->local_dy,
                                                o->a ? ck->route[4] : ck->offs_h, ins[2], ins[3]};
                bool gok = rt_moe_grouped_bwd(st, dt, bin, o->a ? s.tokens * s.topk : ck->rows,
                                              o->a ? s.experts : local, s.dim, s.hidden, gb, ec, eb, es);
                ck->local_dx = gb[0]; ck->dgate_h = gb[1]; ck->ddown_h = gb[2];
                if (!gok) return false;
                if (o->b && (!rt_scale8_add_inplace(st, ch[0].dgate_h, ck->dgate_h, weights, ec, eb, es) ||
                             !rt_scale8_add_inplace(st, ch[0].ddown_h, ck->ddown_h, weights / 2, ec, eb, es)))
                    return false;
            }
        } else if (o->op == 13) {
            CUdeviceptr pdx = rt_moe_alloc(st, dt, (int64_t)s.tokens * s.dim, &outs[1], ec, eb, es);
            if (!pdx || !rt_moe_ep_copy(st, pdx, rt_s8_dev(st, ch[0].dx_h), (size_t)o->a, ec, eb, es) ||
                !rt_moe_ep_copy(st, pdx + (size_t)o->a, rt_s8_dev(st, ch[1].dx_h), (size_t)o->b, ec, eb, es))
                return false;
        } else if (o->op == 14) { if (!rt_moe_alloc(st, dt, 0, &outs[0], ec, eb, es)) return false; }
        else if (o->op == 15) {
            if (ss && !rt_streams_wait_event_on(st, ss, st->cu.stream, evs[o->a], ec, eb, es)) return false;
        }
        else return rt_moe_fail(ec, eb, es, "ERR_INTERNAL", "unknown MoE EP-N op");
    }
    return true;
}

/* Unified N-rank MoE EP forward (has_dy=false) and forward+backward (has_dy=true) driver. */
static bool rt_moe_epn_exec(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, const uint64_t ins[5],
                            RtMoeLayerShape s, float aux_grad, int overlap, bool has_dy, uint64_t outs[5],
                            char *ec, char *eb, size_t es) {
    const int W = pg ? pg->world_size : 1;
    for (int i = 0; i < 5; ++i) outs[i] = 0;
    if (has_dy && !isfinite(aux_grad)) return rt_moe_fail(ec, eb, es, "ERR_INVALID_ARG", "invalid MoE EP-N aux_grad");
    RtS8MoeSpecDesc sp; RtSlot *sl[5] = {0};
    if (!rt_moe_epn_validate(st, W, ins, s, has_dy ? overlap : 0, has_dy, &sp, sl, ec, eb, es)) return false;
    RtDtype dt = sl[0]->dtype;
    if (!has_dy && (!pg || W == 1))
        return rt_moe_layer_forward(st, NULL, -1, 0, dt, ins, s, &outs[0], NULL, ec, eb, es);
    if (has_dy && W > 1 && s.tokens < 1)
        return rt_moe_fail(ec, eb, es, "ERR_INVALID_ARG", "MoE EP-N fwd/bwd requires tokens >= 1");
    if (has_dy && W > 1 && overlap && st->cu.is_capturing)
        return rt_moe_fail(ec, eb, es, "ERR_INVALID_ARG", "MoE EP-N overlap is not allowed during CUDA Graph capture");
    const int mode = (W == 1) ? 0 : (has_dy ? 2 : 1), nch = (mode == 2) ? (int)sp.out_nchunks : 1;
    const int local = s.experts / W, first = pg ? pg->rank * local : 0;
    const size_t rb = (size_t)s.dim * rt_dtype_size(dt), lrb = (size_t)s.experts * rt_dtype_size(sl[1]->dtype);
    RtCudaStreamsState *ss = NULL; int evs[6] = {-1, -1, -1, -1, -1, -1};
    RtMoeEpChunk ch[2]; memset(ch, 0, sizeof(ch));
    uint64_t full_route[7] = {0}, full_dw = 0; bool ok = false;
    if (nch == 2) {
        if (!(ss = rt_streams_ensure(st, ec, eb, es))) return false;
        for (int e = 0; e < 6; ++e) if ((evs[e] = rt_scale8_temp_event_alloc(st, ss, ec, eb, es)) < 0) goto cleanup;
        ch[0].tokens = (int)sp.out_t0; ch[1].tokens = s.tokens - ch[0].tokens; ch[1].tok_off = ch[0].tokens;
    } else {
        ch[0].tokens = s.tokens; ch[0].x_h = ins[0]; ch[0].logits_h = ins[1]; ch[0].dy_h = has_dy ? ins[4] : 0;
    }
    int64_t pcfg[12] = {mode, nch, s.tokens, sp.out_t0, s.experts, s.topk,
                        s.dim, dt, sl[1]->dtype, (int64_t)rb, (int64_t)lrb, 0};
    RtS8MoeOp pops[16], eops[48];
    int64_t np = s8_as_moe_plan_prep((const uint8_t *)pcfg, 96, (uint8_t *)pops, (int64_t)sizeof(pops));
    if (np < 0) { rt_moe_fail(ec, eb, es, "ERR_INTERNAL", "MoE EP-N prep plan failed"); goto cleanup; }
    if (!rt_moe_epn_run_ops(st, ss, pg_id, seq, W, first, local, dt, s, rb, sp.out_weights, ins, sl, ch,
                            full_route, &full_dw, outs, evs, aux_grad, pops, np, ec, eb, es)) goto cleanup;
    if (mode == 0) {
        outs[3] = ch[0].dgate_h; ch[0].dgate_h = 0; outs[4] = ch[0].ddown_h; ch[0].ddown_h = 0;
        ok = true; goto cleanup;
    }
    for (int c = 0; c < nch; ++c) {
        RtMoeLayerShape cs = s; cs.tokens = ch[c].tokens;
        if ((cs.tokens && (!rt_moe_route(st, ch[c].logits_h, cs.tokens, cs.experts, cs.topk, ch[c].route, ec, eb, es) ||
                           !rt_moe_permute(st, ch[c].x_h, ch[c].route[5], cs.tokens, cs.topk, cs.dim,
                                           &ch[c].sorted_x, ec, eb, es))) ||
            !rt_moe_epn_plan(st, pg, pg_id, seq + c, dt, cs, ch[c].route[3], ch[c].counts, ch[c].source_offsets,
                             ch[c].expert_offsets, &ch[c].capacity, ec, eb, es)) goto cleanup;
        ch[c].rows = ch[c].expert_offsets[local];
        if (mode == 2 && (!rt_moe_alloc(st, DT_I32, local + 1, &ch[c].offs_h, ec, eb, es) ||
                          !dist_host_to_slot(st, rt_lookup_handle(st, ch[c].offs_h), ch[c].expert_offsets,
                                             (size_t)(local + 1) * 4u, ec, eb, es))) goto cleanup;
        int64_t padded = 0;
        if ((mode == 2 || ch[c].capacity > 0) &&
            !s8_as_moe_padded_numel(W, ch[c].capacity, s.dim, (uint8_t *)&padded, 8)) {
            rt_moe_fail(ec, eb, es, "ERR_INVALID_ARG", "MoE EP-N padded buffer overflow"); goto cleanup;
        }
        if (mode == 1 && ch[c].capacity > 0) {
            static const int64_t fo[5] = {128, 136, 160, 144, 152};
            for (int k = 0; k < (ch[c].rows > 0 ? 5 : 3); ++k)
                if (!rt_moe_alloc(st, dt, k < 3 ? padded : (int64_t)ch[c].rows * s.dim,
                                  rt_s8_ch_h(&ch[c], fo[k]), ec, eb, es)) goto cleanup;
        } else if (mode == 2) {
            int64_t ccfg[8] = {dt, local, padded, ch[c].tokens, s.topk, s.dim, ch[c].rows, 0}, aspecs[11][3];
            int64_t na = w8d_s8_epn_chunk_plan((const uint8_t *)ccfg, 64, (uint8_t *)aspecs, (int64_t)sizeof(aspecs));
            if (na < 0) { rt_moe_fail(ec, eb, es, "ERR_INTERNAL", "MoE EP-N chunk plan failed"); goto cleanup; }
            for (int64_t ai = 0; ai < na; ++ai)
                if (!rt_moe_alloc(st, (RtDtype)aspecs[ai][1], aspecs[ai][2],
                                  rt_s8_ch_h(&ch[c], aspecs[ai][0]), ec, eb, es)) goto cleanup;
        }
    }
    int64_t pst[12][6], nst = 0;
    if (mode == 2 && (nst = w8d_s8_epn_pipe_schedule(nch, (uint8_t *)pst, (int64_t)sizeof(pst))) < 1) {
        rt_moe_fail(ec, eb, es, "ERR_INTERNAL", "MoE EP-N pipeline schedule failed"); goto cleanup;
    }
    int64_t ecfg[12] = {mode, nch, s.tokens, sp.out_t0, ch[0].capacity, ch[0].rows, ch[1].capacity, ch[1].rows,
                        (int64_t)rb, (int64_t)s.topk * 4, nst, 0};
    int64_t ne = s8_as_moe_plan_exec((const uint8_t *)ecfg, 96, mode == 2 ? (const uint8_t *)pst : NULL,
                                     mode == 2 ? (int64_t)sizeof(pst) : 0, (uint8_t *)eops, (int64_t)sizeof(eops));
    if (ne < 0) { rt_moe_fail(ec, eb, es, "ERR_INTERNAL", "MoE EP-N exec plan failed"); goto cleanup; }
    if (!rt_moe_epn_run_ops(st, ss, pg_id, seq, W, first, local, dt, s, rb, sp.out_weights, ins, sl, ch,
                            full_route, &full_dw, outs, evs, aux_grad, eops, ne, ec, eb, es)) goto cleanup;
    if (mode == 2) {
        if (nch == 1) { outs[1] = ch[0].dx_h; ch[0].dx_h = 0; }
        outs[3] = ch[0].dgate_h; ch[0].dgate_h = 0; outs[4] = ch[0].ddown_h; ch[0].ddown_h = 0;
    }
    ok = true;
cleanup:
    if (nch == 2 && ss) {
        char ec_cl[64] = {0}, eb_cl[256] = {0};
        (void)rt_streams_wait_bounded(st, ss, NULL, NULL, pg_id, "moe epn overlap cleanup",
                                      ec_cl, eb_cl, sizeof(eb_cl));
        if (!st->poisoned && !st->cu.is_capturing) (void)rt_cuda_sync(st);
        for (int e = 0; e < 6; ++e) rt_scale8_temp_event_free(st, ss, evs[e]);
    }
    rt_moe_drop(st, full_dw);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, full_route[i]);
    for (int c = 0; c < nch; ++c) {
        uint64_t hs[30];
        int64_t n = w8d_s8_chunk_collect_handles((uint8_t *)&ch[c], (int64_t)sizeof(ch[c]), nch == 2,
                                                 (uint8_t *)hs, (int64_t)sizeof(hs));
        for (int64_t i = 0; i < n; ++i) rt_moe_drop(st, hs[i]);
    }
    if (!ok) for (int i = 0; i < 5; ++i) { rt_moe_drop(st, outs[i]); outs[i] = 0; }
    return ok;
}

/* Dispatcher. */
static int rt_cuda_8gpu_scale_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (!verb || (strncmp(verb, "SCALE8_", 7) != 0 && strncmp(verb, "RING_ATTN_", 10) != 0 &&
                  strncmp(verb, "NCCL_RING_", 10) != 0 && strncmp(verb, "MOE_EP_N_", 9) != 0))
        return 0;
    uint8_t flat[512]; RtW8dSpan spans[18] = {0};
    size_t flen = rt_w8d_pack_toks(verb, toks, ntoks, 18, flat, sizeof(flat), spans);
    RtW8dS8Req req = {.ntoks = ntoks};
    int64_t vid = w8d_s8_parse_dispatch(flat, (int64_t)flen, (const uint8_t *)spans, (int64_t)sizeof(spans),
                                        (uint8_t *)&req, (int64_t)sizeof(req));
    if (vid == 0) return 0;
    if (vid < 0) {
        rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "%s: invalid argument count or format", verb);
        return -1;
    }
    if (vid == 1) return rt_scale8_ensure_mod(st, errcode, errbuf, errsz) ? 1 : -1;
    if (vid >= 2 && vid <= 5) {
        static const struct { int op, nsl; const char *nm; } ptx[4] = {
            {2, 4, "RING_ATTN_MERGE"}, {3, 2, "RING_ATTN_LSE_TO_NORM"},
            {1, 2, "SCALE8_ADD_INPLACE"}, {4, 2, "RING_ATTN_SLICE_SEQ"}};
        return rt_scale8_exec_ptx(st, ptx[vid - 2].op, ptx[vid - 2].nsl, &req, ptx[vid - 2].nm,
                                  errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 6) {
        uint64_t sh[RT_SCALE8_RING_MAX_PAIRS], rh[RT_SCALE8_RING_MAX_PAIRS];
        for (int i = 0; i < (int)req.n_pairs; ++i) { sh[i] = req.h[2 * i]; rh[i] = req.h[2 * i + 1]; }
        return rt_nccl_ring_exchange_async(st, (int)req.pg_id, (int)req.a0, (int)req.a1, (int)req.a2, (int)req.a3,
                                           (int)req.n_pairs, sh, rh, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (vid == 7 || vid == 8) {
        RtMoeLayerShape shape = {(int)req.a0, (int)req.a1, (int)req.a2, (int)req.a3, (int)req.a4};
        RtDistGroup *pg = (req.pg_id >= 0) ? rt_p2p_group(st, (int)req.pg_id, errcode, errbuf, errsz) : NULL;
        if (req.pg_id >= 0 && !pg) return -1;
        float aux_grad = 0.0f;
        if (vid == 8) {
            char *end = NULL; aux_grad = strtof(toks[15], &end);
            if (end == toks[15] || *end != '\0' || !isfinite(aux_grad)) {
                rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "MOE_EP_N_FWD_BWD: invalid aux_grad"); return -1;
            }
        }
        uint64_t outs[5] = {0};
        bool ok = rt_moe_epn_exec(st, pg, (int)req.pg_id, req.seq, req.h, shape, aux_grad, (int)req.a5, vid == 8, outs,
                                  errcode, errbuf, errsz);
        if (!rt_moe_finish(st, ok, errcode, errbuf, errsz)) {
            for (int i = 0; i < (vid == 7 ? 1 : 5); ++i) rt_moe_drop(st, outs[i]);
            return -1;
        }
        if (vid == 7) snprintf(payload, payload_sz, "%" PRIu64, outs[0]);
        else snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64,
                      outs[0], outs[1], outs[2], outs[3], outs[4]);
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_8GPU_SCALE_H */
