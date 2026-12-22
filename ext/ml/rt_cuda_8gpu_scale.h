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
_Static_assert(sizeof(RtS8SlotDesc) == 64 && offsetof(RtS8SlotDesc, slot_id) == 56, "RtS8SlotDesc layout");

typedef struct {
    int64_t op, d0, d1, d2, d3, d4, d5, d6, d7, d8, d9, d10;
} RtS8ArgsDesc;
_Static_assert(sizeof(RtS8ArgsDesc) == 96 && offsetof(RtS8ArgsDesc, d10) == 88, "RtS8ArgsDesc layout");

typedef struct {
    int64_t fn_idx, gx, bx, ucnt, udw, aux0, aux1, aux2, aux3, aux4, err_code;
} RtS8PlanDesc;
_Static_assert(sizeof(RtS8PlanDesc) == 88 && offsetof(RtS8PlanDesc, err_code) == 80, "RtS8PlanDesc layout");

typedef struct {
    int64_t w, tokens, experts, topk, dim, hidden, overlap, has_dy, out_weights, out_nchunks, out_t0;
} RtS8MoeSpecDesc;
_Static_assert(sizeof(RtS8MoeSpecDesc) == 88 && offsetof(RtS8MoeSpecDesc, out_t0) == 80, "RtS8MoeSpecDesc layout");

typedef struct {
    uint32_t h0, h1, h2, h3, h4, w, rank, experts;
} RtS8MoePlanMeta;
_Static_assert(sizeof(RtS8MoePlanMeta) == 32 && offsetof(RtS8MoePlanMeta, experts) == 28, "RtS8MoePlanMeta layout");
_Static_assert(sizeof(RtMoeSpan) == 24 && offsetof(RtMoeSpan, src) == 0 && offsetof(RtMoeSpan, dst) == 8 &&
                   offsetof(RtMoeSpan, bytes) == 16,
               "RtMoeSpan layout");

typedef struct {
    int64_t w, peer_buf, exp_buf, first, experts, capacity, row_bytes, reverse;
} RtS8MoeSpanArgs;
_Static_assert(sizeof(RtS8MoeSpanArgs) == 64 && offsetof(RtS8MoeSpanArgs, reverse) == 56, "RtS8MoeSpanArgs layout");

typedef struct {
    RtS8MoeSpanArgs a;
    int32_t local_offsets[RT_MOE_MAX_EXPERTS];
} RtS8MoeReorderIn;
_Static_assert(offsetof(RtS8MoeReorderIn, local_offsets) == 64, "RtS8MoeReorderIn layout");

typedef struct {
    RtMoeSpan spans[144];
    int64_t peer_row_scratch[16];
} RtS8MoeReorderBuf;
_Static_assert(sizeof(RtS8MoeReorderBuf) == 3584 && offsetof(RtS8MoeReorderBuf, peer_row_scratch) == 3456,
               "RtS8MoeReorderBuf layout");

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
    memset(d, 0, sizeof(*d));
    if (!s) return;
    d->dev_ptr = (int64_t)(uint64_t)s->dev_ptr;
    d->numel = s->numel;
    d->nbytes = (int64_t)(uint64_t)s->nbytes;
    d->alloc_bytes = (int64_t)(uint64_t)s->alloc_bytes;
    d->dtype = (int64_t)s->dtype;
    d->is_cuda = s->is_cuda ? 1 : 0;
    d->present = 1;
    d->slot_id = (int64_t)(uintptr_t)s;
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

static bool rt_scale8_add_inplace(RtState *st, uint64_t dst_h, uint64_t src_h, int64_t n, char *errcode, char *errbuf,
                                  size_t errsz) {
    RtSlot *dst = rt_lookup_handle(st, dst_h), *src = rt_lookup_handle(st, src_h);
    RtS8SlotDesc ds[2];
    rt_scale8_fill_slot(&ds[0], dst);
    rt_scale8_fill_slot(&ds[1], src);
    RtS8ArgsDesc ar = {1, n, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    RtS8PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    int64_t rc = s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds, (int64_t)sizeof(ds),
                               (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc == -1) return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "SCALE8_ADD_INPLACE: stale handle");
    if (rc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "SCALE8_ADD_INPLACE: invalid count, slots, alignment, or aliasing");
    if (pl.aux0 != 0) return true;
    uint64_t ucnt = (uint64_t)pl.ucnt;
    void *params[3] = {&dst->dev_ptr, &src->dev_ptr, &ucnt};
    return rt_scale8_launch(st, (int)pl.fn_idx, (unsigned int)pl.gx, (unsigned int)pl.bx, params, "SCALE8_ADD_INPLACE",
                            errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * Async Grouped P2P Ring Exchange (1..4 tensor pairs on pg's comm lane)
 * ------------------------------------------------------------------------- */

static bool rt_nccl_ring_exchange_async(RtState *st, int pg_id, int send_peer, int recv_peer,
                                        int wait_eid, int done_eid, int n_pairs,
                                        const uint64_t *send_hs, const uint64_t *recv_hs,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (st->cu.is_capturing) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC is not allowed during CUDA Graph capture");
    if (n_pairs < 1 || n_pairs > RT_SCALE8_RING_MAX_PAIRS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC supports 1..%d pairs", RT_SCALE8_RING_MAX_PAIRS);
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    if (!ss) return false;
    RtDistGroup *pg = rt_dist_get_group(pg_id, errcode, errbuf, errsz);
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "NCCL_RING_EXCHANGE_ASYNC requires an active nccl process group");
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.ncclGroupStart || !g_nccl_p2p.ncclGroupEnd || !g_nccl_p2p.ncclSend || !g_nccl_p2p.ncclRecv)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "NCCL P2P symbols unavailable for NCCL_RING_EXCHANGE_ASYNC");
    if (!rt_streams_check_event_opt(ss, wait_eid, "wait", errcode, errbuf, errsz) ||
        !rt_streams_check_event_opt(ss, done_eid, "done", errcode, errbuf, errsz))
        return false;

    RtSlot *s_slots[RT_SCALE8_RING_MAX_PAIRS], *r_slots[RT_SCALE8_RING_MAX_PAIRS];
    RtS8SlotDesc ds[2 * RT_SCALE8_RING_MAX_PAIRS];
    for (int i = 0; i < n_pairs; ++i) {
        s_slots[i] = rt_lookup_handle(st, send_hs[i]);
        r_slots[i] = rt_lookup_handle(st, recv_hs[i]);
        rt_scale8_fill_slot(&ds[2 * i], s_slots[i]);
        rt_scale8_fill_slot(&ds[2 * i + 1], r_slots[i]);
    }
    RtS8ArgsDesc ar = {5, n_pairs, pg->world_size, pg->rank, send_peer, recv_peer, 0, 0, 0, 0, 0, 0};
    RtS8PlanDesc pl;
    memset(&pl, 0, sizeof(pl));
    int64_t rc =
        s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds,
                      (int64_t)((size_t)(2 * n_pairs) * sizeof(RtS8SlotDesc)), (uint8_t *)&pl, (int64_t)sizeof(pl));
    if (rc == -1)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale handle in NCCL_RING_EXCHANGE_ASYNC");
    if (rc < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "NCCL_RING_EXCHANGE_ASYNC invalid peer, dtype, aliasing, or overflow");

    ncclDataType_t ndts[RT_SCALE8_RING_MAX_PAIRS] = {(ncclDataType_t)pl.aux1, (ncclDataType_t)pl.aux2,
                                                     (ncclDataType_t)pl.aux3, (ncclDataType_t)pl.aux4};
    int64_t total_numel = pl.ucnt;
    if (!rt_fx_audit_prepare(st, pg, errcode, errbuf, errsz)) return false;
    if (!rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz)) return false;
    RtCommLane *L = &ss->lanes[pg_id];
    if (!rt_streams_wait_event_on(st, ss, L->stream, wait_eid, errcode, errbuf, errsz)) return false;
    ss->comm_seq++;
    L->seq++;
    rt_streams_lane_mark(st, ss, pg_id);
    RtFxAuditRec arec = {pg_id, RT_FX_AUDIT_ASYNC + 6, total_numel, (int32_t)s_slots[0]->dtype, n_pairs, 0};
    if (!rt_fx_audit_async(st, pg, L->stream, &arec, errcode, errbuf, errsz)) return false;

    CUstream cstream = L->stream;
    if (pl.aux0 != 0) {
        for (int i = 0; i < n_pairs; ++i) {
            if (s_slots[i]->nbytes > 0) {
                CUresult cr = st->cu.cuMemcpyDtoDAsync_v2
                    ? st->cu.cuMemcpyDtoDAsync_v2(r_slots[i]->dev_ptr, s_slots[i]->dev_ptr, s_slots[i]->nbytes, cstream)
                    : (CUresult)1;
                if (cr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "NCCL_RING_EXCHANGE_ASYNC self-copy failed: %d", (int)cr);
            }
        }
    } else if (total_numel > 0) {
        bool ok = (g_nccl_p2p.ncclGroupStart() == ncclSuccess);
        if (ok) {
            for (int i = 0; i < n_pairs; ++i) {
                if (s_slots[i]->numel <= 0) continue;
                if (g_nccl_p2p.ncclSend((const void *)(uintptr_t)s_slots[i]->dev_ptr, (size_t)s_slots[i]->numel,
                                        ndts[i], send_peer, pg->nccl_comm, cstream) != ncclSuccess) ok = false;
                if (g_nccl_p2p.ncclRecv((void *)(uintptr_t)r_slots[i]->dev_ptr, (size_t)r_slots[i]->numel,
                                        ndts[i], recv_peer, pg->nccl_comm, cstream) != ncclSuccess) ok = false;
            }
            if (g_nccl_p2p.ncclGroupEnd() != ncclSuccess) ok = false;
        }
        if (!ok) {
            rt_nccl_abort_comm(pg);
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_NCCL", "NCCL_RING_EXCHANGE_ASYNC grouped send/recv failed");
        }
    }
    rt_streams_note_group_op(st, ss, pg_id);
    return rt_streams_record_done_on_lane(st, ss, pg_id, done_eid, errcode, errbuf, errsz);
}

/* -------------------------------------------------------------------------
 * General N-Rank MoE Expert Parallelism (1 <= W <= 16), Forward + Backward
 * ------------------------------------------------------------------------- */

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

static bool rt_moe_epn_reorder(RtState *st, int W, CUdeviceptr peer_buffer, CUdeviceptr expert_buffer,
                               const int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS],
                               const int32_t *local_offsets, int first, int experts, int capacity,
                               size_t row_bytes, bool reverse, char *errcode, char *errbuf, size_t errsz) {
    RtS8MoeReorderIn in;
    memset(&in, 0, sizeof(in));
    in.a = (RtS8MoeSpanArgs){W,        (int64_t)peer_buffer, (int64_t)expert_buffer, first, experts,
                             capacity, (int64_t)row_bytes,   reverse ? 1 : 0};
    if (experts > 0 && experts <= RT_MOE_MAX_EXPERTS)
        memcpy(in.local_offsets, local_offsets, (size_t)experts * sizeof(int32_t));
    RtS8MoeReorderBuf buf;
    memset(&buf, 0, sizeof(buf));
    int64_t nr =
        s8_as_moe_reorder_spans((const uint8_t *)&in, (int64_t)sizeof(in), (const uint8_t *)counts,
                                (int64_t)((size_t)W * (RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS) * sizeof(int32_t)),
                                (uint8_t *)&buf, (int64_t)sizeof(buf));
    return rt_moe_epn_flush_spans(st, buf.spans, nr, errcode, errbuf, errsz);
}

static bool rt_moe_epn_pack(RtState *st, int W, CUdeviceptr peer_buffer, CUdeviceptr sorted,
                            const int32_t *offsets, int experts, int capacity, size_t row_bytes,
                            bool reverse, char *errcode, char *errbuf, size_t errsz) {
    RtS8MoeSpanArgs a = {W,        (int64_t)peer_buffer, (int64_t)sorted, 0, experts,
                         capacity, (int64_t)row_bytes,   reverse ? 1 : 0};
    RtMoeSpan spans[32];
    memset(spans, 0, sizeof(spans));
    int64_t nr = s8_as_moe_pack_spans((const uint8_t *)&a, (int64_t)sizeof(a), (const uint8_t *)offsets,
                                      (int64_t)((size_t)(RT_MOE_MAX_EXPERTS + 1) * sizeof(int32_t)), (uint8_t *)spans,
                                      (int64_t)sizeof(spans));
    return rt_moe_epn_flush_spans(st, spans, nr, errcode, errbuf, errsz);
}

static bool rt_moe_epn_plan(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq, RtDtype dtype,
                            RtMoeLayerShape s, uint64_t count_h,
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
    if (!rt_dist_allgather_into(st, pg_id, seq, send, gathered, &out_h, errcode, errbuf, errsz)) goto done;
    if (!rt_moe_sync_ok(st, rt_cu_dtoh(st, counts, rt_lookup_handle(st, gathered)->dev_ptr,
                                       sizeof(int32_t) * (size_t)len * (size_t)W),
                        "MoE EP-N count readback", errcode, errbuf, errsz)) goto done;

    RtS8MoePlanMeta pm = {(uint32_t)header[0], (uint32_t)header[1], (uint32_t)header[2], (uint32_t)header[3],
                          (uint32_t)header[4], (uint32_t)W,         (uint32_t)pg->rank,  (uint32_t)s.experts};
    int32_t offs_buf[2 * (RT_MOE_MAX_EXPERTS + 1)];
    int64_t cap = s8_as_moe_plan_counts((const uint8_t *)counts, (int64_t)(sizeof(int32_t) * (size_t)len * (size_t)W),
                                        (const uint8_t *)&pm, (int64_t)sizeof(pm), (uint8_t *)offs_buf,
                                        (int64_t)sizeof(offs_buf));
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
    rt_moe_drop(st, gathered);
    rt_moe_drop(st, send);
    return ok;
}

static bool rt_moe_epn_validate(RtState *st, int W, const uint64_t *ins, RtMoeLayerShape s, int overlap, bool has_dy,
                                RtS8MoeSpecDesc *sp, RtSlot *out_slots[5], char *errcode, char *errbuf, size_t errsz) {
    RtS8SlotDesc ds[5];
    int n = has_dy ? 5 : 4;
    for (int i = 0; i < n; ++i) {
        out_slots[i] = rt_lookup_handle(st, ins[i]);
        rt_scale8_fill_slot(&ds[i], out_slots[i]);
    }
    memset(sp, 0, sizeof(*sp));
    sp->w = W;
    sp->tokens = s.tokens;
    sp->experts = s.experts;
    sp->topk = s.topk;
    sp->dim = s.dim;
    sp->hidden = s.hidden;
    sp->overlap = overlap;
    sp->has_dy = has_dy ? 1 : 0;
    int64_t rc = s8_as_moe_validate((uint8_t *)sp, (int64_t)sizeof(*sp), (const uint8_t *)ds,
                                    (int64_t)((size_t)n * sizeof(RtS8SlotDesc)));
    if (rc == 0) return true;
    if (rc == -4) return rt_moe_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "stale MoE tensor handle");
    return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE EP-N shape, dtype, or slot size");
}

static bool rt_moe_epn_forward_impl(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq,
                                    const uint64_t ins[4], RtMoeLayerShape s, uint64_t *out,
                                    char *errcode, char *errbuf, size_t errsz) {
    const int W = pg ? pg->world_size : 1;
    RtS8MoeSpecDesc sp;
    RtSlot *sl[5] = {0};
    if (!rt_moe_epn_validate(st, W, ins, s, 0, false, &sp, sl, errcode, errbuf, errsz)) return false;
    RtDtype dtype = sl[0]->dtype;
    if (!pg || W == 1) return rt_moe_layer_forward(st, NULL, -1, 0, dtype, ins, s, out, NULL, errcode, errbuf, errsz);

    const int local = s.experts / W;
    uint64_t route[7] = {0}, sorted = 0, send = 0, recv = 0, local_x = 0, local_y = 0, returned = 0, out_h = 0;
    int32_t counts[RT_SCALE8_EP_MAX_WORLD][RT_MOE_MAX_EXPERTS + RT_MOE_EP_FIELDS];
    int32_t source_offsets[RT_MOE_MAX_EXPERTS + 1], expert_offsets[RT_MOE_MAX_EXPERTS + 1];
    int capacity = 0;
    bool ok = false;

    if (s.tokens && (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, route, errcode, errbuf, errsz) ||
                     !rt_moe_permute(st, ins[0], route[5], s.tokens, s.topk, s.dim, &sorted,
                                     errcode, errbuf, errsz))) goto done;
    if (!rt_moe_epn_plan(st, pg, pg_id, seq, dtype, s, route[3], counts, source_offsets, expert_offsets,
                         &capacity, errcode, errbuf, errsz)) goto done;
    if (capacity > 0) {
        const int first = pg->rank * local, rows = expert_offsets[local];
        const size_t row_bytes = (size_t)s.dim * rt_dtype_size(dtype);
        int64_t padded = 0;
        if (!s8_as_moe_padded_numel(W, capacity, s.dim, (uint8_t *)&padded, 8)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N padded buffer overflow");
            goto done;
        }
        CUdeviceptr p = rt_moe_alloc(st, dtype, padded, &send, errcode, errbuf, errsz);
        if (!p || !rt_moe_alloc(st, dtype, padded, &recv, errcode, errbuf, errsz) ||
            !rt_moe_epn_pack(st, W, p, sorted ? rt_lookup_handle(st, sorted)->dev_ptr : 0, source_offsets,
                             local, capacity, row_bytes, false, errcode, errbuf, errsz) ||
            !rt_nccl_alltoall(st, pg_id, seq + 1, send, recv, &out_h, errcode, errbuf, errsz)) goto done;
        CUdeviceptr x = 0, y = 0;
        if (rows) {
            x = rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_x, errcode, errbuf, errsz);
            y = x ? rt_moe_alloc(st, dtype, (int64_t)rows * s.dim, &local_y, errcode, errbuf, errsz) : 0;
            if (!y ||
                !rt_moe_epn_reorder(st, W, rt_lookup_handle(st, recv)->dev_ptr, x, counts, expert_offsets, first, local,
                                    capacity, row_bytes, false, errcode, errbuf, errsz) ||
                !rt_moe_experts(st, dtype, x, sl[2]->dev_ptr, sl[3]->dev_ptr, y, expert_offsets, rows, local, s.dim,
                                s.hidden, errcode, errbuf, errsz))
                goto done;
        }
        if (!rt_moe_epn_reorder(st, W, p, y, counts, expert_offsets, first, local, capacity, row_bytes,
                                true, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &returned, errcode, errbuf, errsz) ||
            !rt_nccl_alltoall(st, pg_id, seq + 2, send, returned, &out_h, errcode, errbuf, errsz) ||
            !rt_moe_epn_pack(st, W, rt_lookup_handle(st, returned)->dev_ptr,
                             sorted ? rt_lookup_handle(st, sorted)->dev_ptr : 0,
                             source_offsets, local, capacity, row_bytes, true, errcode, errbuf, errsz)) goto done;
    }
    ok = s.tokens ? rt_moe_combine(st, sorted, route[5], route[1], s.tokens, s.topk, s.dim, out, errcode, errbuf, errsz)
                  : rt_moe_alloc(st, dtype, 0, out, errcode, errbuf, errsz) != 0;
done:
    rt_moe_drop(st, returned);
    rt_moe_drop(st, local_y);
    rt_moe_drop(st, local_x);
    rt_moe_drop(st, recv);
    rt_moe_drop(st, send);
    rt_moe_drop(st, sorted);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, route[i]);
    return ok;
}

/* Allocates a temporary non-timing event slot from RtCudaStreamsState (freed before return). */
static int rt_scale8_temp_event_alloc(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf, size_t errsz) {
    for (int i = 1; i < RT_MAX_EVENTS; ++i) {
        if (!ss->event_used[i]) {
            CUevent ev = NULL;
            if (!st->cu.cuEventCreate || st->cu.cuEventCreate(&ev, 2u) != CUDA_SUCCESS || !ev) {
                rt_moe_fail(errcode, errbuf, errsz, "ERR_CUDA", "scale8 temp event creation failed");
                return -1;
            }
            ss->events[i] = ev;
            ss->event_used[i] = true;
            ss->event_recorded[i] = false;
            ss->event_captured[i] = false;
            memset(ss->event_dep[i], 0, sizeof(ss->event_dep[i]));
            return i;
        }
    }
    rt_moe_fail(errcode, errbuf, errsz, "ERR_OOM", "scale8: event pool exhausted");
    return -1;
}

static void rt_scale8_temp_event_free(RtState *st, RtCudaStreamsState *ss, int eid) {
    if (!ss || eid < 1 || eid >= RT_MAX_EVENTS || !ss->event_used[eid]) return;
    if (st->cu.cuEventDestroy_v2 && ss->events[eid]) (void)st->cu.cuEventDestroy_v2(ss->events[eid]);
    ss->events[eid] = NULL;
    ss->event_used[eid] = false;
    ss->event_recorded[eid] = false;
    ss->event_captured[eid] = false;
    memset(ss->event_dep[eid], 0, sizeof(ss->event_dep[eid]));
}

static bool rt_scale8_ev_record_compute(RtState *st, RtCudaStreamsState *ss, int eid,
                                        char *errcode, char *errbuf, size_t errsz) {
    if (!ss || eid < 0 || eid >= RT_MAX_EVENTS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "scale8 invalid event id");
    if (st->cu.cuEventRecord(ss->events[eid], st->cu.stream) != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "scale8 cuEventRecord failed");
    ss->event_recorded[eid] = true;
    ss->event_captured[eid] = false;
    uint64_t *sdep = rt_streams_dep_of_stream(ss, st->cu.stream);
    if (sdep) memcpy(ss->event_dep[eid], sdep, sizeof(ss->event_dep[eid]));
    else memset(ss->event_dep[eid], 0, sizeof(ss->event_dep[eid]));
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

static void rt_moe_ep_chunk_drop(RtState *st, RtMoeEpChunk *c, bool drop_views) {
    if (drop_views) {
        rt_moe_drop(st, c->x_h);
        rt_moe_drop(st, c->logits_h);
        rt_moe_drop(st, c->dy_h);
    }
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, c->route[i]);
    uint64_t hs[] = {c->sorted_x, c->sorted_y, c->dsorted_y, c->dweights, c->dsorted_x, c->send_f,   c->recv_f,
                     c->local_x,  c->local_y,  c->ret_f,     c->send_b,   c->recv_b,    c->local_dy, c->local_dx,
                     c->ret_b,    c->offs_h,   c->out_h,     c->dx_h,     c->dgate_h,   c->ddown_h};
    for (size_t i = 0; i < sizeof(hs) / sizeof(hs[0]); ++i)
        rt_moe_drop(st, hs[i]);
}

static bool rt_moe_epn_zero_grads(RtState *st, RtDtype dtype, int64_t weights, uint64_t *dg_h, uint64_t *dd_h,
                                  char *errcode, char *errbuf, size_t errsz) {
    CUdeviceptr dg = rt_moe_alloc(st, dtype, weights, dg_h, errcode, errbuf, errsz);
    CUdeviceptr dd = dg ? rt_moe_alloc(st, dtype, weights / 2, dd_h, errcode, errbuf, errsz) : 0;
    return dd && rt_moe_zero(st, dg, (size_t)weights * rt_dtype_size(dtype), errcode, errbuf, errsz) &&
           rt_moe_zero(st, dd, (size_t)(weights / 2) * rt_dtype_size(dtype), errcode, errbuf, errsz);
}

static bool rt_moe_epn_async_send_pack(RtState *st, RtCudaStreamsState *ss, int pg_id, int W, int local,
                                       size_t row_bytes, RtMoeEpChunk *c, uint64_t send_h, uint64_t recv_h,
                                       uint64_t src_h, int ev_rec, int ev_done, char *ec, char *eb, size_t es) {
    if (c->capacity <= 0) return true;
    return rt_moe_epn_pack(st, W, rt_lookup_handle(st, send_h)->dev_ptr, rt_lookup_handle(st, src_h)->dev_ptr,
                           c->source_offsets, local, c->capacity, row_bytes, false, ec, eb, es) &&
           rt_scale8_ev_record_compute(st, ss, ev_rec, ec, eb, es) &&
           rt_nccl_alltoall_async(st, pg_id, send_h, recv_h, ev_rec, ev_done, ec, eb, es);
}

static bool rt_moe_epn_async_experts_fwd(RtState *st, RtCudaStreamsState *ss, int pg_id, int W, int first, int local,
                                         RtDtype dt, RtMoeLayerShape s, size_t rb, CUdeviceptr gptr, CUdeviceptr dptr,
                                         RtMoeEpChunk *c, int ev_wait, int ev_rec, int ev_done, char *ec, char *eb,
                                         size_t es) {
    if (c->capacity <= 0) return true;
    if (!rt_streams_wait_event_on(st, ss, st->cu.stream, ev_wait, ec, eb, es)) return false;
    if (c->rows > 0) {
        if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->recv_f)->dev_ptr,
                                rt_lookup_handle(st, c->local_x)->dev_ptr, c->counts, c->expert_offsets, first, local,
                                c->capacity, rb, false, ec, eb, es) ||
            !rt_moe_experts(st, dt, rt_lookup_handle(st, c->local_x)->dev_ptr, gptr, dptr,
                            rt_lookup_handle(st, c->local_y)->dev_ptr, c->expert_offsets, c->rows, local, s.dim,
                            s.hidden, ec, eb, es))
            return false;
    }
    return rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->send_f)->dev_ptr,
                              c->rows ? rt_lookup_handle(st, c->local_y)->dev_ptr : 0, c->counts, c->expert_offsets,
                              first, local, c->capacity, rb, true, ec, eb, es) &&
           rt_scale8_ev_record_compute(st, ss, ev_rec, ec, eb, es) &&
           rt_nccl_alltoall_async(st, pg_id, c->send_f, c->ret_f, ev_rec, ev_done, ec, eb, es);
}

static bool rt_moe_epn_async_fwd_finish_bwd_start(RtState *st, RtCudaStreamsState *ss, int pg_id, int W, int local,
                                                  RtMoeLayerShape s, size_t rb, RtMoeEpChunk *c, int ev_wait,
                                                  int ev_rec, int ev_done, char *ec, char *eb, size_t es) {
    if (c->capacity > 0 &&
        (!rt_streams_wait_event_on(st, ss, st->cu.stream, ev_wait, ec, eb, es) ||
         !rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->ret_f)->dev_ptr, rt_lookup_handle(st, c->sorted_y)->dev_ptr,
                          c->source_offsets, local, c->capacity, rb, true, ec, eb, es)))
        return false;
    if (!rt_moe_combine(st, c->sorted_y, c->route[5], c->route[1], c->tokens, s.topk, s.dim, &c->out_h, ec, eb, es))
        return false;
    uint64_t uin[4] = {c->dy_h, c->sorted_y, c->route[5], c->route[1]}, ub[2] = {0};
    if (!rt_moe_unperm_bwd(st, uin, c->tokens, s.topk, s.dim, ub, ec, eb, es)) return false;
    c->dsorted_y = ub[0];
    c->dweights = ub[1];
    return rt_moe_epn_async_send_pack(st, ss, pg_id, W, local, rb, c, c->send_b, c->recv_b, c->dsorted_y, ev_rec,
                                      ev_done, ec, eb, es);
}

static bool rt_moe_epn_async_experts_bwd(RtState *st, RtCudaStreamsState *ss, int pg_id, int W, int first, int local,
                                         RtDtype dt, RtMoeLayerShape s, size_t rb, int64_t weights, uint64_t gh,
                                         uint64_t dh, RtMoeEpChunk *c, RtMoeEpChunk *accum, int ev_wait, int ev_rec,
                                         int ev_done, char *ec, char *eb, size_t es) {
    if (c->capacity > 0 && !rt_streams_wait_event_on(st, ss, st->cu.stream, ev_wait, ec, eb, es)) return false;
    if (c->rows > 0) {
        uint64_t gb[3] = {0};
        if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->recv_b)->dev_ptr,
                                rt_lookup_handle(st, c->local_dy)->dev_ptr, c->counts, c->expert_offsets, first, local,
                                c->capacity, rb, false, ec, eb, es))
            return false;
        uint64_t bin[5] = {c->local_x, c->local_dy, c->offs_h, gh, dh};
        if (!rt_moe_grouped_bwd(st, dt, bin, c->rows, local, s.dim, s.hidden, gb, ec, eb, es)) return false;
        c->local_dx = gb[0];
        c->dgate_h = gb[1];
        c->ddown_h = gb[2];
        if (accum && (!rt_scale8_add_inplace(st, accum->dgate_h, c->dgate_h, weights, ec, eb, es) ||
                      !rt_scale8_add_inplace(st, accum->ddown_h, c->ddown_h, weights / 2, ec, eb, es)))
            return false;
    } else if (!accum) {
        if (!rt_moe_epn_zero_grads(st, dt, weights, &c->dgate_h, &c->ddown_h, ec, eb, es)) return false;
    }
    if (c->capacity <= 0) return true;
    return rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->send_b)->dev_ptr,
                              c->rows ? rt_lookup_handle(st, c->local_dx)->dev_ptr : 0, c->counts, c->expert_offsets,
                              first, local, c->capacity, rb, true, ec, eb, es) &&
           rt_scale8_ev_record_compute(st, ss, ev_rec, ec, eb, es) &&
           rt_nccl_alltoall_async(st, pg_id, c->send_b, c->ret_b, ev_rec, ev_done, ec, eb, es);
}

static bool rt_moe_epn_fwd_bwd_impl(RtState *st, RtDistGroup *pg, int pg_id, int64_t seq,
                                    const uint64_t ins[5], RtMoeLayerShape s, float aux_grad, int overlap,
                                    uint64_t outs[5], char *errcode, char *errbuf, size_t errsz) {
    const int W = pg ? pg->world_size : 1;
    for (int i = 0; i < 5; ++i) outs[i] = 0;
    if (!isfinite(aux_grad)) return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid MoE EP-N aux_grad");
    RtS8MoeSpecDesc sp;
    RtSlot *sl[5] = {0};
    if (!rt_moe_epn_validate(st, W, ins, s, overlap, true, &sp, sl, errcode, errbuf, errsz)) return false;
    const int local = s.experts / W;
    const int64_t weights = sp.out_weights;
    RtDtype dtype = sl[0]->dtype;

    if (!pg || W == 1) {
        uint64_t route[7] = {0}, sorted_x = 0, sorted_y = 0, ub[2] = {0}, gb[3] = {0};
        bool ok = false;
        if (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, route, errcode, errbuf, errsz) ||
            !rt_moe_permute(st, ins[0], route[5], s.tokens, s.topk, s.dim, &sorted_x, errcode, errbuf, errsz)) goto d1;
        {
            uint64_t gin[4] = { sorted_x, route[4], ins[2], ins[3] };
            if (!rt_moe_grouped(st, dtype, gin, s.tokens * s.topk, s.experts, s.dim, s.hidden, &sorted_y, errcode,
                                errbuf, errsz))
                goto d1;
        }
        if (!rt_moe_combine(st, sorted_y, route[5], route[1], s.tokens, s.topk, s.dim, &outs[0], errcode, errbuf,
                            errsz))
            goto d1;
        {
            uint64_t uin[4] = { ins[4], sorted_y, route[5], route[1] };
            if (!rt_moe_unperm_bwd(st, uin, s.tokens, s.topk, s.dim, ub, errcode, errbuf, errsz)) goto d1;
            uint64_t rin[5] = { route[2], route[0], route[1], route[3], ub[1] };
            if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2], errcode, errbuf, errsz))
                goto d1;
            uint64_t bin[5] = { sorted_x, ub[0], route[4], ins[2], ins[3] };
            if (!rt_moe_grouped_bwd(st, dtype, bin, s.tokens * s.topk, s.experts, s.dim, s.hidden, gb, errcode, errbuf,
                                    errsz))
                goto d1;
            if (!rt_moe_combine(st, gb[0], route[5], 0, s.tokens, s.topk, s.dim, &outs[1], errcode, errbuf, errsz))
                goto d1;
            outs[3] = gb[1];
            gb[1] = 0;
            outs[4] = gb[2];
            gb[2] = 0;
            ok = true;
        }
    d1:
        rt_moe_drop(st, gb[0]); rt_moe_drop(st, gb[1]); rt_moe_drop(st, gb[2]);
        rt_moe_drop(st, ub[0]);
        rt_moe_drop(st, ub[1]);
        rt_moe_drop(st, sorted_y);
        rt_moe_drop(st, sorted_x);
        for (int i = 0; i < 7; ++i) rt_moe_drop(st, route[i]);
        if (!ok)
            for (int i = 0; i < 5; ++i) {
                rt_moe_drop(st, outs[i]);
                outs[i] = 0;
            }
        return ok;
    }

    if (s.tokens < 1)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N fwd/bwd requires tokens >= 1");
    if (overlap && st->cu.is_capturing)
        return rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                           "MoE EP-N overlap is not allowed during CUDA Graph capture");
    const int nchunks = (int)sp.out_nchunks;
    RtCudaStreamsState *ss = NULL;
    int evs[6] = { -1, -1, -1, -1, -1, -1 };
    RtMoeEpChunk ch[2];
    memset(ch, 0, sizeof(ch));
    uint64_t full_route[7] = {0}, full_dw = 0;
    bool ok = false;
    const size_t rb = (size_t)s.dim * rt_dtype_size(dtype), lrb = (size_t)s.experts * rt_dtype_size(sl[1]->dtype);
    const int first = pg->rank * local;

    if (nchunks == 2) {
        ss = rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return false;
        for (int e = 0; e < 6; ++e)
            if ((evs[e] = rt_scale8_temp_event_alloc(st, ss, errcode, errbuf, errsz)) < 0) goto cleanup;
        if (!rt_moe_route(st, ins[1], s.tokens, s.experts, s.topk, full_route, errcode, errbuf, errsz)) goto cleanup;
        int t0 = (int)sp.out_t0;
        ch[0].tokens = t0;
        ch[0].tok_off = 0;
        ch[1].tokens = s.tokens - t0;
        ch[1].tok_off = t0;
        for (int c = 0; c < 2; ++c) {
            CUdeviceptr px = rt_moe_alloc(st, dtype, (int64_t)ch[c].tokens * s.dim, &ch[c].x_h, errcode, errbuf, errsz);
            CUdeviceptr pl = px ? rt_moe_alloc(st, sl[1]->dtype, (int64_t)ch[c].tokens * s.experts, &ch[c].logits_h,
                                               errcode, errbuf, errsz)
                                : 0;
            CUdeviceptr pdy = pl ? rt_moe_alloc(st, dtype, (int64_t)ch[c].tokens * s.dim, &ch[c].dy_h, errcode, errbuf, errsz) : 0;
            if (!pdy ||
                !rt_moe_ep_copy(st, px, sl[0]->dev_ptr + (size_t)ch[c].tok_off * rb, (size_t)ch[c].tokens * rb, errcode,
                                errbuf, errsz) ||
                !rt_moe_ep_copy(st, pl, sl[1]->dev_ptr + (size_t)ch[c].tok_off * lrb, (size_t)ch[c].tokens * lrb,
                                errcode, errbuf, errsz) ||
                !rt_moe_ep_copy(st, pdy, sl[4]->dev_ptr + (size_t)ch[c].tok_off * rb, (size_t)ch[c].tokens * rb,
                                errcode, errbuf, errsz))
                goto cleanup;
        }
    } else {
        ch[0].tokens = s.tokens;
        ch[0].x_h = ins[0];
        ch[0].logits_h = ins[1];
        ch[0].dy_h = ins[4];
    }

    for (int c = 0; c < nchunks; ++c) {
        RtMoeLayerShape cs = s;
        cs.tokens = ch[c].tokens;
        if (!rt_moe_route(st, ch[c].logits_h, cs.tokens, cs.experts, cs.topk, ch[c].route, errcode, errbuf, errsz) ||
            !rt_moe_permute(st, ch[c].x_h, ch[c].route[5], cs.tokens, cs.topk, cs.dim, &ch[c].sorted_x, errcode, errbuf,
                            errsz) ||
            !rt_moe_epn_plan(st, pg, pg_id, seq + c, dtype, cs, ch[c].route[3], ch[c].counts, ch[c].source_offsets,
                             ch[c].expert_offsets, &ch[c].capacity, errcode, errbuf, errsz))
            goto cleanup;
        ch[c].rows = ch[c].expert_offsets[local];
        if (!rt_moe_alloc(st, DT_I32, local + 1, &ch[c].offs_h, errcode, errbuf, errsz) ||
            !dist_host_to_slot(st, rt_lookup_handle(st, ch[c].offs_h), ch[c].expert_offsets,
                               (size_t)(local + 1) * sizeof(int32_t), errcode, errbuf, errsz)) goto cleanup;
        int64_t padded = 0;
        if (!s8_as_moe_padded_numel(W, ch[c].capacity, s.dim, (uint8_t *)&padded, 8)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG", "MoE EP-N padded buffer overflow");
            goto cleanup;
        }
        int64_t td = (int64_t)ch[c].tokens * s.topk * s.dim;
        if (!rt_moe_alloc(st, dtype, padded, &ch[c].send_f, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].recv_f, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].ret_f, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, td, &ch[c].sorted_y, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, td, &ch[c].dsorted_x, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].send_b, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].recv_b, errcode, errbuf, errsz) ||
            !rt_moe_alloc(st, dtype, padded, &ch[c].ret_b, errcode, errbuf, errsz))
            goto cleanup;
        if (ch[c].rows > 0 &&
            (!rt_moe_alloc(st, dtype, (int64_t)ch[c].rows * s.dim, &ch[c].local_x, errcode, errbuf, errsz) ||
             !rt_moe_alloc(st, dtype, (int64_t)ch[c].rows * s.dim, &ch[c].local_y, errcode, errbuf, errsz) ||
             !rt_moe_alloc(st, dtype, (int64_t)ch[c].rows * s.dim, &ch[c].local_dy, errcode, errbuf, errsz)))
            goto cleanup;
    }

    if (nchunks == 1) {
        RtMoeEpChunk *c = &ch[0];
        uint64_t tmp_h = 0;
        if (c->capacity > 0) {
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->send_f)->dev_ptr,
                                 rt_lookup_handle(st, c->sorted_x)->dev_ptr, c->source_offsets, local, c->capacity, rb,
                                 false, errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 2, c->send_f, c->recv_f, &tmp_h, errcode, errbuf, errsz))
                goto cleanup;
            if (c->rows > 0 &&
                (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->recv_f)->dev_ptr,
                                     rt_lookup_handle(st, c->local_x)->dev_ptr, c->counts, c->expert_offsets, first,
                                     local, c->capacity, rb, false, errcode, errbuf, errsz) ||
                 !rt_moe_experts(st, dtype, rt_lookup_handle(st, c->local_x)->dev_ptr, sl[2]->dev_ptr, sl[3]->dev_ptr,
                                 rt_lookup_handle(st, c->local_y)->dev_ptr, c->expert_offsets, c->rows, local, s.dim,
                                 s.hidden, errcode, errbuf, errsz)))
                goto cleanup;
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->send_f)->dev_ptr,
                                    c->rows ? rt_lookup_handle(st, c->local_y)->dev_ptr : 0, c->counts,
                                    c->expert_offsets, first, local, c->capacity, rb, true, errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 3, c->send_f, c->ret_f, &tmp_h, errcode, errbuf, errsz) ||
                !rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->ret_f)->dev_ptr,
                                 rt_lookup_handle(st, c->sorted_y)->dev_ptr, c->source_offsets, local, c->capacity, rb,
                                 true, errcode, errbuf, errsz))
                goto cleanup;
        }
        if (!rt_moe_combine(st, c->sorted_y, c->route[5], c->route[1], s.tokens, s.topk, s.dim, &outs[0], errcode,
                            errbuf, errsz))
            goto cleanup;
        uint64_t uin[4] = { ins[4], c->sorted_y, c->route[5], c->route[1] }, ub[2] = {0};
        if (!rt_moe_unperm_bwd(st, uin, s.tokens, s.topk, s.dim, ub, errcode, errbuf, errsz)) goto cleanup;
        c->dsorted_y = ub[0]; c->dweights = ub[1];
        uint64_t rin[5] = { c->route[2], c->route[0], c->route[1], c->route[3], c->dweights };
        if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2], errcode, errbuf, errsz)) goto cleanup;
        if (c->capacity > 0) {
            uint64_t gb[3] = {0};
            if (!rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->send_b)->dev_ptr,
                                 rt_lookup_handle(st, c->dsorted_y)->dev_ptr, c->source_offsets, local, c->capacity, rb,
                                 false, errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 4, c->send_b, c->recv_b, &tmp_h, errcode, errbuf, errsz))
                goto cleanup;
            if (c->rows > 0) {
                if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->recv_b)->dev_ptr,
                                        rt_lookup_handle(st, c->local_dy)->dev_ptr, c->counts, c->expert_offsets, first,
                                        local, c->capacity, rb, false, errcode, errbuf, errsz))
                    goto cleanup;
                uint64_t bin[5] = { c->local_x, c->local_dy, c->offs_h, ins[2], ins[3] };
                if (!rt_moe_grouped_bwd(st, dtype, bin, c->rows, local, s.dim, s.hidden, gb, errcode, errbuf, errsz)) goto cleanup;
                c->local_dx = gb[0]; outs[3] = gb[1]; outs[4] = gb[2];
            } else if (!rt_moe_epn_zero_grads(st, dtype, weights, &outs[3], &outs[4], errcode, errbuf, errsz))
                goto cleanup;
            if (!rt_moe_epn_reorder(st, W, rt_lookup_handle(st, c->send_b)->dev_ptr,
                                    c->rows ? rt_lookup_handle(st, c->local_dx)->dev_ptr : 0, c->counts,
                                    c->expert_offsets, first, local, c->capacity, rb, true, errcode, errbuf, errsz) ||
                !rt_nccl_alltoall(st, pg_id, seq + 5, c->send_b, c->ret_b, &tmp_h, errcode, errbuf, errsz) ||
                !rt_moe_epn_pack(st, W, rt_lookup_handle(st, c->ret_b)->dev_ptr,
                                 rt_lookup_handle(st, c->dsorted_x)->dev_ptr, c->source_offsets, local, c->capacity, rb,
                                 true, errcode, errbuf, errsz))
                goto cleanup;
        } else if (!rt_moe_epn_zero_grads(st, dtype, weights, &outs[3], &outs[4], errcode, errbuf, errsz))
            goto cleanup;
        if (!rt_moe_combine(st, c->dsorted_x, c->route[5], 0, s.tokens, s.topk, s.dim, &outs[1], errcode, errbuf,
                            errsz))
            goto cleanup;
        ok = true;
    } else {
        if (!rt_moe_epn_async_send_pack(st, ss, pg_id, W, local, rb, &ch[0], ch[0].send_f, ch[0].recv_f, ch[0].sorted_x,
                                        evs[0], evs[1], errcode, errbuf, errsz) ||
            !rt_moe_epn_async_send_pack(st, ss, pg_id, W, local, rb, &ch[1], ch[1].send_f, ch[1].recv_f, ch[1].sorted_x,
                                        evs[2], evs[3], errcode, errbuf, errsz) ||
            !rt_moe_epn_async_experts_fwd(st, ss, pg_id, W, first, local, dtype, s, rb, sl[2]->dev_ptr, sl[3]->dev_ptr,
                                          &ch[0], evs[1], evs[0], evs[4], errcode, errbuf, errsz) ||
            !rt_moe_epn_async_experts_fwd(st, ss, pg_id, W, first, local, dtype, s, rb, sl[2]->dev_ptr, sl[3]->dev_ptr,
                                          &ch[1], evs[3], evs[2], evs[5], errcode, errbuf, errsz) ||
            !rt_moe_epn_async_fwd_finish_bwd_start(st, ss, pg_id, W, local, s, rb, &ch[0], evs[4], evs[0], evs[1],
                                                   errcode, errbuf, errsz) ||
            !rt_moe_epn_async_fwd_finish_bwd_start(st, ss, pg_id, W, local, s, rb, &ch[1], evs[5], evs[2], evs[3],
                                                   errcode, errbuf, errsz))
            goto cleanup;
        CUdeviceptr pout = rt_moe_alloc(st, dtype, (int64_t)s.tokens * s.dim, &outs[0], errcode, errbuf, errsz);
        CUdeviceptr pdw = pout ? rt_moe_alloc(st, DT_F32, (int64_t)s.tokens * s.topk, &full_dw, errcode, errbuf, errsz) : 0;
        if (!pdw) goto cleanup;
        for (int c = 0; c < 2; ++c) {
            if (!rt_moe_ep_copy(st, pout + (size_t)ch[c].tok_off * rb, rt_lookup_handle(st, ch[c].out_h)->dev_ptr,
                                (size_t)ch[c].tokens * rb, errcode, errbuf, errsz) ||
                !rt_moe_ep_copy(st, pdw + (size_t)ch[c].tok_off * (size_t)s.topk * sizeof(float),
                                rt_lookup_handle(st, ch[c].dweights)->dev_ptr,
                                (size_t)ch[c].tokens * (size_t)s.topk * sizeof(float), errcode, errbuf, errsz))
                goto cleanup;
        }
        uint64_t rin[5] = {full_route[2], full_route[0], full_route[1], full_route[3], full_dw};
        if (!rt_moe_router_bwd(st, rin, s.tokens, s.experts, s.topk, aux_grad, &outs[2], errcode, errbuf, errsz) ||
            !rt_moe_epn_async_experts_bwd(st, ss, pg_id, W, first, local, dtype, s, rb, weights, ins[2], ins[3], &ch[0],
                                          NULL, evs[1], evs[0], evs[4], errcode, errbuf, errsz) ||
            !rt_moe_epn_async_experts_bwd(st, ss, pg_id, W, first, local, dtype, s, rb, weights, ins[2], ins[3], &ch[1],
                                          &ch[0], evs[3], evs[2], evs[5], errcode, errbuf, errsz))
            goto cleanup;
        int wait_ev[2] = {evs[4], evs[5]};
        for (int c = 0; c < 2; ++c) {
            if (ch[c].capacity > 0 &&
                (!rt_streams_wait_event_on(st, ss, st->cu.stream, wait_ev[c], errcode, errbuf, errsz) ||
                 !rt_moe_epn_pack(st, W, rt_lookup_handle(st, ch[c].ret_b)->dev_ptr,
                                  rt_lookup_handle(st, ch[c].dsorted_x)->dev_ptr, ch[c].source_offsets, local,
                                  ch[c].capacity, rb, true, errcode, errbuf, errsz)))
                goto cleanup;
            if (!rt_moe_combine(st, ch[c].dsorted_x, ch[c].route[5], 0, ch[c].tokens, s.topk, s.dim, &ch[c].dx_h,
                                errcode, errbuf, errsz))
                goto cleanup;
        }
        CUdeviceptr pdx = rt_moe_alloc(st, dtype, (int64_t)s.tokens * s.dim, &outs[1], errcode, errbuf, errsz);
        if (!pdx) goto cleanup;
        for (int c = 0; c < 2; ++c) {
            if (!rt_moe_ep_copy(st, pdx + (size_t)ch[c].tok_off * rb, rt_lookup_handle(st, ch[c].dx_h)->dev_ptr,
                                (size_t)ch[c].tokens * rb, errcode, errbuf, errsz))
                goto cleanup;
        }
        outs[3] = ch[0].dgate_h;
        ch[0].dgate_h = 0;
        outs[4] = ch[0].ddown_h;
        ch[0].ddown_h = 0;
        ok = true;
    }

cleanup:
    if (nchunks == 2 && ss) {
        char ec_cl[64] = {0}, eb_cl[256] = {0};
        (void)rt_streams_wait_bounded(st, ss, NULL, NULL, pg_id, "moe epn overlap cleanup", ec_cl, eb_cl,
                                      sizeof(eb_cl));
        if (!st->poisoned && !st->cu.is_capturing) (void)rt_cuda_sync(st);
        for (int e = 0; e < 6; ++e) rt_scale8_temp_event_free(st, ss, evs[e]);
    }
    rt_moe_drop(st, full_dw);
    for (int i = 0; i < 7; ++i) rt_moe_drop(st, full_route[i]);
    for (int c = 0; c < nchunks; ++c) rt_moe_ep_chunk_drop(st, &ch[c], nchunks == 2);
    if (!ok)
        for (int i = 0; i < 5; ++i) {
            rt_moe_drop(st, outs[i]);
            outs[i] = 0;
        }
    return ok;
}

/* -------------------------------------------------------------------------
 * Dispatcher
 * ------------------------------------------------------------------------- */

static int rt_cuda_8gpu_scale_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                           char *payload, size_t payload_sz,
                                           char *errcode, char *errbuf, size_t errsz) {
    if (strcmp(verb, "SCALE8_PREPARE") == 0) {
        if (ntoks != 3) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "SCALE8_PREPARE takes no arguments");
            return -1;
        }
        return rt_scale8_ensure_mod(st, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "RING_ATTN_MERGE") == 0) {
        uint64_t hs[4] = {0};
        int64_t rows = 0;
        int d = 0;
        if (ntoks != 9 || !rt_parse_u64(toks[3], &hs[0]) || !rt_parse_u64(toks[4], &hs[1]) ||
            !rt_parse_u64(toks[5], &hs[2]) || !rt_parse_u64(toks[6], &hs[3]) || !rt_parse_i64(toks[7], &rows) ||
            !rt_parse_int(toks[8], &d)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                        "RING_ATTN_MERGE expects o_acc lse_acc o_blk lse_blk rows D");
            return -1;
        }
        RtSlot *sl[4];
        RtS8SlotDesc ds[4];
        for (int i = 0; i < 4; ++i) {
            sl[i] = rt_lookup_handle(st, hs[i]);
            rt_scale8_fill_slot(&ds[i], sl[i]);
        }
        RtS8ArgsDesc ar = {2, rows, d, 0, 0, 0, 0, 0, 0, 0, 0, 0};
        RtS8PlanDesc pl = {0};
        int64_t rc = s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds, (int64_t)sizeof(ds),
                                   (uint8_t *)&pl, (int64_t)sizeof(pl));
        if (rc == -4) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "RING_ATTN_MERGE expects rows > 0 and D > 0");
            return -1;
        }
        if (rc == -1) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "RING_ATTN_MERGE: stale handle");
            return -1;
        }
        if (rc < 0) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                        "RING_ATTN_MERGE: invalid slot dtype, size, alignment, or aliasing");
            return -1;
        }
        uint64_t urows = (uint64_t)rows;
        uint32_t ud = (uint32_t)d;
        void *params[6] = {&sl[0]->dev_ptr, &sl[1]->dev_ptr, &sl[2]->dev_ptr, &sl[3]->dev_ptr, &urows, &ud};
        return rt_scale8_launch(st, (int)pl.fn_idx, (unsigned int)pl.gx, (unsigned int)pl.bx, params, "RING_ATTN_MERGE",
                                errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "RING_ATTN_LSE_TO_NORM") == 0) {
        uint64_t h_lse = 0, h_norm = 0;
        int64_t rows = 0;
        int is_bf16 = 0;
        if (ntoks != 7 || !rt_parse_u64(toks[3], &h_lse) || !rt_parse_u64(toks[4], &h_norm) ||
            !rt_parse_i64(toks[5], &rows) || !rt_parse_int(toks[6], &is_bf16)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "RING_ATTN_LSE_TO_NORM expects lse norm rows is_bf16");
            return -1;
        }
        RtSlot *sl = rt_lookup_handle(st, h_lse), *sn = rt_lookup_handle(st, h_norm);
        RtS8SlotDesc ds[2];
        rt_scale8_fill_slot(&ds[0], sl);
        rt_scale8_fill_slot(&ds[1], sn);
        RtS8ArgsDesc ar = {3, rows, is_bf16, 0, 0, 0, 0, 0, 0, 0, 0, 0};
        RtS8PlanDesc pl = {0};
        int64_t rc = s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds, (int64_t)sizeof(ds),
                                   (uint8_t *)&pl, (int64_t)sizeof(pl));
        if (rc == -4) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                        "RING_ATTN_LSE_TO_NORM expects rows > 0 and is_bf16 in {0,1}");
            return -1;
        }
        if (rc == -1) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "RING_ATTN_LSE_TO_NORM: stale handle");
            return -1;
        }
        if (rc < 0) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                        "RING_ATTN_LSE_TO_NORM: invalid slot dtype, size, alignment, or aliasing");
            return -1;
        }
        uint64_t urows = (uint64_t)rows;
        uint32_t bf = 0u;
        void *params[4] = { &sl->dev_ptr, &sn->dev_ptr, &urows, &bf };
        return rt_scale8_launch(st, (int)pl.fn_idx, (unsigned int)pl.gx, (unsigned int)pl.bx, params,
                                "RING_ATTN_LSE_TO_NORM", errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "SCALE8_ADD_INPLACE") == 0) {
        uint64_t h_dst = 0, h_src = 0;
        int64_t n = 0;
        if (ntoks != 6 || !rt_parse_u64(toks[3], &h_dst) || !rt_parse_u64(toks[4], &h_src) ||
            !rt_parse_i64(toks[5], &n)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "SCALE8_ADD_INPLACE expects dst src n");
            return -1;
        }
        return rt_scale8_add_inplace(st, h_dst, h_src, n, errcode, errbuf, errsz) ? 1 : -1;
    }
    if (strcmp(verb, "RING_ATTN_SLICE_SEQ") == 0) {
        uint64_t h_src = 0, h_dst = 0;
        int64_t bh = 0, s_src = 0, s_dst = 0, src_off = 0, dst_off = 0, s_cnt = 0, d = 0;
        if (ntoks != 12 || !rt_parse_u64(toks[3], &h_src) || !rt_parse_u64(toks[4], &h_dst) ||
            !rt_parse_i64(toks[5], &bh) || !rt_parse_i64(toks[6], &s_src) || !rt_parse_i64(toks[7], &s_dst) ||
            !rt_parse_i64(toks[8], &src_off) || !rt_parse_i64(toks[9], &dst_off) || !rt_parse_i64(toks[10], &s_cnt) ||
            !rt_parse_i64(toks[11], &d)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                        "RING_ATTN_SLICE_SEQ expects src dst bh s_src s_dst src_off dst_off s_cnt d");
            return -1;
        }
        RtSlot *sslot = rt_lookup_handle(st, h_src), *dslot = rt_lookup_handle(st, h_dst);
        RtS8SlotDesc ds[2];
        rt_scale8_fill_slot(&ds[0], sslot);
        rt_scale8_fill_slot(&ds[1], dslot);
        RtS8ArgsDesc ar = {4, bh, s_src, s_dst, src_off, dst_off, s_cnt, d, 0, 0, 0, 0};
        RtS8PlanDesc pl = {0};
        int64_t rc = s8_as_plan_op((const uint8_t *)&ar, (int64_t)sizeof(ar), (const uint8_t *)ds, (int64_t)sizeof(ds),
                                   (uint8_t *)&pl, (int64_t)sizeof(pl));
        if (rc == -4) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "RING_ATTN_SLICE_SEQ expects valid positive slice bounds");
            return -1;
        }
        if (rc == -1) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_STALE_HANDLE", "RING_ATTN_SLICE_SEQ: stale handle");
            return -1;
        }
        if (rc < 0) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                        "RING_ATTN_SLICE_SEQ: incompatible slots, overflow, aliasing, or unaligned D");
            return -1;
        }
        uint64_t ubh = (uint64_t)bh, uss = (uint64_t)s_src, usd = (uint64_t)s_dst;
        uint64_t uso = (uint64_t)src_off, udo = (uint64_t)dst_off, usc = (uint64_t)s_cnt, udw = (uint64_t)pl.udw;
        void *params[9] = { &sslot->dev_ptr, &dslot->dev_ptr, &ubh, &uss, &usd, &uso, &udo, &usc, &udw };
        return rt_scale8_launch(st, (int)pl.fn_idx, (unsigned int)pl.gx, (unsigned int)pl.bx, params,
                                "RING_ATTN_SLICE_SEQ", errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "NCCL_RING_EXCHANGE_ASYNC") == 0) {
        int pg_id = 0, send_peer = 0, recv_peer = 0, wait_eid = 0, done_eid = 0, n_pairs = 0;
        if (ntoks < 9 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_int(toks[4], &send_peer) ||
            !rt_parse_int(toks[5], &recv_peer) || !rt_parse_int(toks[6], &wait_eid) ||
            !rt_parse_int(toks[7], &done_eid) || !rt_parse_int(toks[8], &n_pairs) ||
            n_pairs < 1 || n_pairs > RT_SCALE8_RING_MAX_PAIRS || ntoks != 9 + 2 * n_pairs) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                        "NCCL_RING_EXCHANGE_ASYNC expects pg send_peer recv_peer wait_eid done_eid n s0 r0 ...");
            return -1;
        }
        uint64_t sh[RT_SCALE8_RING_MAX_PAIRS], rh[RT_SCALE8_RING_MAX_PAIRS];
        for (int i = 0; i < n_pairs; ++i) {
            if (!rt_parse_u64(toks[9 + 2 * i], &sh[i]) || !rt_parse_u64(toks[10 + 2 * i], &rh[i])) {
                rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "NCCL_RING_EXCHANGE_ASYNC: invalid handle arg");
                return -1;
            }
        }
        return rt_nccl_ring_exchange_async(st, pg_id, send_peer, recv_peer, wait_eid, done_eid, n_pairs, sh, rh,
                                           errcode, errbuf, errsz)
                   ? 1
                   : -1;
    }
    if (strcmp(verb, "MOE_EP_N_FORWARD") == 0) {
        int pg_id = -1;
        int64_t seq = 0;
        uint64_t ins[4], out = 0;
        RtMoeLayerShape shape;
        if (ntoks != 14 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) || seq < 0 ||
            !rt_parse_u64(toks[5], &ins[0]) || !rt_parse_u64(toks[6], &ins[1]) || !rt_parse_u64(toks[7], &ins[2]) ||
            !rt_parse_u64(toks[8], &ins[3]) || !rt_parse_int(toks[9], &shape.tokens) ||
            !rt_parse_int(toks[10], &shape.experts) || !rt_parse_int(toks[11], &shape.topk) ||
            !rt_parse_int(toks[12], &shape.dim) || !rt_parse_int(toks[13], &shape.hidden)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                        "MOE_EP_N_FORWARD expects pg seq x logits gate_up down T E K D F");
            return -1;
        }
        RtDistGroup *pg = (pg_id >= 0) ? rt_p2p_group(st, pg_id, errcode, errbuf, errsz) : NULL;
        if (pg_id >= 0 && !pg) return -1;
        bool ok = rt_moe_epn_forward_impl(st, pg, pg_id, seq, ins, shape, &out, errcode, errbuf, errsz);
        if (!rt_moe_finish(st, ok, errcode, errbuf, errsz)) {
            rt_moe_drop(st, out);
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64, out);
        return 1;
    }
    if (strcmp(verb, "MOE_EP_N_FWD_BWD") == 0) {
        int pg_id = -1, overlap = 0;
        int64_t seq = 0;
        uint64_t ins[5], outs[5] = {0};
        RtMoeLayerShape shape;
        char *end = NULL;
        if (ntoks != 17 || !rt_parse_int(toks[3], &pg_id) || !rt_parse_i64(toks[4], &seq) || seq < 0 ||
            !rt_parse_u64(toks[5], &ins[0]) || !rt_parse_u64(toks[6], &ins[1]) || !rt_parse_u64(toks[7], &ins[2]) ||
            !rt_parse_u64(toks[8], &ins[3]) || !rt_parse_u64(toks[9], &ins[4]) ||
            !rt_parse_int(toks[10], &shape.tokens) || !rt_parse_int(toks[11], &shape.experts) ||
            !rt_parse_int(toks[12], &shape.topk) || !rt_parse_int(toks[13], &shape.dim) ||
            !rt_parse_int(toks[14], &shape.hidden) || !rt_parse_int(toks[16], &overlap)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE",
                        "MOE_EP_N_FWD_BWD expects pg seq x logits gate_up down dy T E K D F aux_grad overlap");
            return -1;
        }
        float aux_grad = strtof(toks[15], &end);
        if (end == toks[15] || *end != '\0' || !isfinite(aux_grad)) {
            rt_moe_fail(errcode, errbuf, errsz, "ERR_PARSE", "MOE_EP_N_FWD_BWD: invalid aux_grad");
            return -1;
        }
        RtDistGroup *pg = (pg_id >= 0) ? rt_p2p_group(st, pg_id, errcode, errbuf, errsz) : NULL;
        if (pg_id >= 0 && !pg) return -1;
        bool ok =
            rt_moe_epn_fwd_bwd_impl(st, pg, pg_id, seq, ins, shape, aux_grad, overlap, outs, errcode, errbuf, errsz);
        if (!rt_moe_finish(st, ok, errcode, errbuf, errsz)) {
            for (int i = 0; i < 5; ++i)
                rt_moe_drop(st, outs[i]);
            return -1;
        }
        snprintf(payload, payload_sz, "%" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64 " %" PRIu64, outs[0], outs[1],
                 outs[2], outs[3], outs[4]);
        return 1;
    }
    return 0;
}

#endif /* ALIEN_ML_RT_CUDA_8GPU_SCALE_H */
