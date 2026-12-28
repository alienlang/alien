#ifndef ALIEN_ML_RT_CUDA_STREAMS_H
#define ALIEN_ML_RT_CUDA_STREAMS_H

#include "rt_common.h"
#include <stddef.h>

/* CUDA/NCCL driver boundary. rt_streams_leaves.aln plans pool transitions,
 * fallback fences, capture DAGs and buckets. The host owns handles and clocks.
 * Only explicit capture verbs may enqueue collectives during graph capture.
 * Rejoin side streams before ending capture; poison if cleanup cannot be proved.
 * Never reuse staging buffers or parked allocations before their fences drain. */

#define RT_MAX_STREAMS 16
_Static_assert(RT_CG_MAX_CAP_STREAMS >= RT_MAX_STREAMS + 4,
               "RT_CG_MAX_CAP_STREAMS must cover all user streams plus default/comm/aux");
#define RT_MAX_EVENTS 64
#define RT_MAX_BUCKET_TENSORS 512
#define RT_BUCKET_RING 16
#define RT_CU_STREAM_NON_BLOCKING 0x1u

/* Flat C-ABI descriptors pinned to struct-layout definitions in rt_streams_leaves.aln. */
typedef struct { int64_t dev_ptr, numel, nbytes, dtype, is_cuda, present; } RtStmSlotDesc;
typedef struct { int64_t target, cur, dlpack_active, dlpack_saved, aux, aux_saved, cap_origin, default_s, comm_s; } RtStmLiveHdr;
typedef struct { int64_t has_ss, cur, aux, default_s, comm_s; } RtStmCapCntHdr;
typedef struct { int64_t kind, world, root, op_id, nccl_dt_ok, pad; } RtStmCollReq;
typedef struct { int64_t count, p2p_op, err_code, pad; } RtStmCollPlan;
typedef struct { int64_t rows, cols, eps_ok, has_res, pad; } RtStmRmsReq;
typedef struct { int64_t m, bucket_dt, total_numel, total_bytes, all_inplace, align_mask, err_code, err_idx; } RtStmBucketPlan;
typedef struct { int64_t word_shift, dev_dst_off, dev_offs_off, meta_bytes, total_words, gx; } RtStmMetaPlan;
typedef struct {
    uint64_t sort_buf[RT_MAX_BUCKET_TENSORS];
    uint32_t ne_idx[RT_MAX_BUCKET_TENSORS];
} RtStmArScratch;
typedef struct {
    uint64_t sort_buf[RT_MAX_BUCKET_TENSORS];
    uint32_t ne_idx[RT_MAX_BUCKET_TENSORS];
    uint64_t counts[RT_MAX_BUCKET_TENSORS];
} RtStmFsdpScratch;

typedef struct {
    uint64_t cap_dag_seq;
    uint64_t cap_work_seq[RT_MAX_STREAMS + 1];
    uint64_t cap_joined_seq[RT_MAX_STREAMS + 1];
    uint64_t ev_cap_rec_seq[RT_MAX_EVENTS];
    int32_t ev_cap_src_idx[RT_MAX_EVENTS];
} RtStmCapDag;

_Static_assert(sizeof(CUstream) == 8 && sizeof(bool) == 1, "CUstream/bool ABI mismatch for streams leaves");
_Static_assert(sizeof(RtStmSlotDesc) == 48 && offsetof(RtStmSlotDesc, present) == 40, "RtStmSlotDesc mismatch");
_Static_assert(sizeof(RtStmLiveHdr) == 72 && offsetof(RtStmLiveHdr, comm_s) == 64, "RtStmLiveHdr mismatch");
_Static_assert(sizeof(RtStmCapCntHdr) == 40 && offsetof(RtStmCapCntHdr, comm_s) == 32, "RtStmCapCntHdr mismatch");
_Static_assert(sizeof(RtStmCollReq) == 48 && offsetof(RtStmCollReq, pad) == 40, "RtStmCollReq mismatch");
_Static_assert(sizeof(RtStmCollPlan) == 32 && offsetof(RtStmCollPlan, pad) == 24, "RtStmCollPlan mismatch");
_Static_assert(sizeof(RtStmRmsReq) == 40 && offsetof(RtStmRmsReq, pad) == 32, "RtStmRmsReq mismatch");
_Static_assert(sizeof(RtStmBucketPlan) == 64 && offsetof(RtStmBucketPlan, err_idx) == 56, "RtStmBucketPlan mismatch");
_Static_assert(sizeof(RtStmMetaPlan) == 48 && offsetof(RtStmMetaPlan, gx) == 40, "RtStmMetaPlan mismatch");
_Static_assert(sizeof(RtStmArScratch) == 6144 && offsetof(RtStmArScratch, ne_idx) == 4096, "RtStmArScratch mismatch");
_Static_assert(sizeof(RtStmFsdpScratch) == 10240 && offsetof(RtStmFsdpScratch, ne_idx) == 4096 &&
                   offsetof(RtStmFsdpScratch, counts) == 6144, "RtStmFsdpScratch mismatch");
_Static_assert(sizeof(RtStmCapDag) == 1048 && offsetof(RtStmCapDag, cap_work_seq) == 8 &&
                   offsetof(RtStmCapDag, cap_joined_seq) == 144 && offsetof(RtStmCapDag, ev_cap_rec_seq) == 280 &&
                   offsetof(RtStmCapDag, ev_cap_src_idx) == 792, "RtStmCapDag mismatch");
_Static_assert(ncclSum == 0 && ncclProd == 1 && ncclMax == 2 && ncclMin == 3 && ncclAvg == 4 && DT_BF16 == 8 &&
                   RT_MAX_STREAMS == 16 && RT_MAX_EVENTS == 64 && RT_MAX_BUCKET_TENSORS == 512,
               "streams leaf constants mismatch");

#ifndef ALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES
#error "ext/ml/rt_cuda_streams.h requires Wave 8B freestanding Alien-S leaves (-DALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES and rt_w8b_cuda_core_leaves_b.o)"
#endif
#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_streams.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_streams_leaves.o"
#endif
typedef struct { uint64_t comm_stream; int64_t timeout_ms; uint64_t flags, pad; } W8bDistGroupSnap;
typedef struct { uint32_t off, slen; } W8bTokSpan;
/* Flattened Alien-S slices: address followed by a signed byte count. */
#define STM_CUDA(...) rt_dist_errf(STM_ERR, "ERR_CUDA", __VA_ARGS__)
#define STM_BAD(...) rt_dist_errf(STM_ERR, "ERR_INVALID_ARG", __VA_ARGS__)
#define STM_ERROR char *errcode, char *errbuf, size_t errsz
#define STM_ERR errcode, errbuf, errsz
#define STM_RO(x) (const uint8_t *)&(x), sizeof(x)
#define STM_RW(x) (uint8_t *)&(x), sizeof(x)
#define STM_IN const uint8_t *, int64_t
#define STM_OUT uint8_t *, int64_t
extern int64_t w8b_stm_resolve_plan(STM_IN, int64_t, int64_t, int64_t, STM_OUT);
extern int64_t w8b_stm_collect_comm(STM_IN, STM_IN, STM_OUT, STM_OUT);
extern int64_t w8b_stm_collect_cap_streams(STM_OUT, STM_IN, int64_t, STM_OUT);
extern int64_t w8b_stm_park_grow(int64_t, int64_t);
extern int64_t w8b_stm_shutdown_collect(STM_OUT, int64_t, int64_t, STM_OUT, STM_OUT);
extern int64_t w8b_stm_resolve_slots(STM_OUT, STM_IN, int64_t, int64_t, STM_OUT, STM_OUT);
extern int64_t w8b_stm_bucket_ring_prep(STM_OUT, STM_IN, STM_IN, STM_IN, STM_IN, STM_OUT, STM_OUT);
extern int64_t w8b_stm_parse_flat_u64s(STM_IN, STM_IN, int64_t, STM_OUT);
extern int64_t w8b_stm_coll_state_op(STM_OUT, int64_t, int64_t, int64_t, STM_OUT);
extern int64_t w8b_stm_dispatch_parse(int64_t, int64_t, STM_IN, STM_IN, int64_t, STM_OUT);
extern int64_t stm_as_classify_verb(STM_IN, int64_t);
extern int64_t stm_as_parse_nccl_op(STM_IN);
extern int64_t stm_as_clamp_prio(int64_t, int64_t, int64_t);
extern int64_t stm_as_parse_timeout_ms(STM_IN, int64_t, int64_t);
extern int64_t stm_as_find_free_slot(STM_IN, int64_t, int64_t);
extern int64_t stm_as_is_live(STM_IN, STM_IN, STM_IN);
extern int64_t stm_as_capture_count(STM_IN, STM_IN, STM_IN);
extern int64_t stm_as_cap_slot(STM_IN, STM_IN, STM_IN);
extern int64_t stm_as_cap_has_unjoined(STM_IN, int64_t);
extern int64_t stm_as_cap_dag_op(STM_OUT, int64_t, int64_t, int64_t, int64_t);
extern int64_t stm_as_dedup_streams(STM_IN, STM_OUT, int64_t);
extern int64_t stm_as_plan_coll(STM_IN, STM_IN, STM_OUT);
extern int64_t stm_as_plan_ar_rmsnorm(STM_IN, STM_IN, STM_OUT);
extern int64_t stm_as_parse_csv_u64(STM_IN, int64_t, STM_OUT);
extern int64_t stm_as_plan_bucket_ar(STM_IN, STM_OUT, STM_OUT);
extern int64_t stm_as_pack_bucket_meta(STM_IN, STM_OUT, STM_OUT);
extern int64_t stm_as_plan_bucket_fsdp(STM_IN, STM_OUT, STM_OUT);
/* Negative collective kinds use the schedule request plus optional input and output slices. */
typedef int64_t RtStmSchedule[8];
enum { STM_FENCE = -1, STM_DEPS = -2, STM_DRAIN = -3, STM_POLL = -4, STM_SET = -5, STM_COPY = -6,
       STM_CREATE = -7, STM_LANES = -8, STM_WAIT = -9, STM_TOKEN = -10, STM_PAIRS = -11 };
#define STM_REQ(...) (const uint8_t *)(RtStmSchedule){__VA_ARGS__}, sizeof(RtStmSchedule)
#define STM_QUERY(ss, ...) stm_as_plan_coll(STM_REQ(__VA_ARGS__), STM_POOL(ss), NULL, 0)
#define STM_SCALAR(...) stm_as_plan_coll(STM_REQ(__VA_ARGS__), NULL, 0, NULL, 0)
#undef STM_IN
#undef STM_OUT

typedef struct { CUstream stream; uint64_t seq; } RtCommLane;

typedef struct {
    bool syms_loaded;
    CUresult (*cuStreamCreateWithPriority)(CUstream *, unsigned int, int);
    CUresult (*cuCtxGetStreamPriorityRange)(int *, int *);
    CUresult (*cuStreamWaitEvent)(CUstream, CUevent, unsigned int);
    CUresult (*cuMemHostAlloc)(void **, size_t, unsigned int);
    CUresult (*cuMemFreeHost)(void *);
    int prio_least, prio_greatest;
    CUstream default_stream;
    int active_sid;
    CUstream streams[RT_MAX_STREAMS];
    bool stream_used[RT_MAX_STREAMS];
    CUstream comm_stream;
    bool has_comm_stream;
    CUstream h2d_stream, d2h_stream;
    CUevent h2d_done_ev, d2h_ready_ev, d2h_done_ev, comp_done_ev;
    bool has_copy_streams;
    CUevent events[RT_MAX_EVENTS];
    bool event_used[RT_MAX_EVENTS], event_recorded[RT_MAX_EVENTS];
    CUmodule bucket_mod;
    CUfunction fn_pack_u64, fn_unpack_u64, fn_pack_u32, fn_unpack_u32;
    CUfunction fn_pack_u16, fn_unpack_u16, fn_pack_u8, fn_unpack_u8;
    CUdeviceptr flat_buf;
    size_t flat_cap_bytes;
    void *pinned_meta[RT_BUCKET_RING];
    bool meta_is_pinned[RT_BUCKET_RING];
    CUdeviceptr dev_meta[RT_BUCKET_RING];
    CUevent meta_ev[RT_BUCKET_RING];
    bool meta_in_flight[RT_BUCKET_RING];
    int meta_ring_idx;
    bool meta_ready, meta_needs_drain;
    CUdeviceptr *parked;
    int n_parked, parked_cap;
    RtCommLane lanes[RT_MAX_DIST_GROUPS];
    CUevent lane_join_ev[RT_MAX_DIST_GROUPS];
    uint64_t comm_seq;
    bool event_captured[RT_MAX_EVENTS];
    uint64_t event_dep[RT_MAX_EVENTS][1];
    CUevent range_pre_ev, range_post_ev;
    RtStmCapDag dag;
} RtCudaStreamsState;

/* ABI layout pins matching Wave 8B leaves in rt_w8b_cuda_core_leaves_b.aln. */
#define W8_O(T, f, o) (offsetof(T, f) == (o))
#define W8_S(f, o) (offsetof(RtCudaStreamsState, f) == (o))
#define W8_N(f, n) (sizeof(((RtCudaStreamsState *)0)->f) == (n))
#define W8_D(f, o) (offsetof(RtStmSlotDesc, f) == (o))
_Static_assert(RT_HANDLE_SLOT_BITS == 15 && RT_MAX_SLOTS == 32768 && RT_MAX_DIST_GROUPS == 16 && RT_BUCKET_RING == 16 &&
                   sizeof(W8bDistGroupSnap) == 32 && W8_O(W8bDistGroupSnap, comm_stream, 0) &&
                   W8_O(W8bDistGroupSnap, timeout_ms, 8) && W8_O(W8bDistGroupSnap, flags, 16) &&
                   sizeof(W8bTokSpan) == 8 && W8_O(W8bTokSpan, off, 0) && W8_O(W8bTokSpan, slen, 4) &&
                   sizeof(RtCommLane) == 16 && W8_O(RtCommLane, stream, 0) && W8_O(RtCommLane, seq, 8) &&
                   W8_D(dev_ptr, 0) && W8_D(numel, 8) && W8_D(nbytes, 16) && W8_D(dtype, 24) && W8_D(is_cuda, 32) &&
                   W8_D(present, 40) && W8_O(RtStmBucketPlan, m, 0) && W8_O(RtStmBucketPlan, all_inplace, 32) &&
                   W8_O(RtStmBucketPlan, align_mask, 40) && sizeof(RtSlot) == 224 && W8_O(RtSlot, in_use, 0) &&
                   W8_O(RtSlot, gen, 8) && W8_O(RtSlot, dtype, 20) && W8_O(RtSlot, numel, 24) &&
                   W8_O(RtSlot, nbytes, 32) && W8_O(RtSlot, is_cuda, 48) && W8_O(RtSlot, is_optim_state, 56) &&
                   W8_O(RtSlot, dev_ptr, 104) && W8_O(RtSlot, last_use_epoch, 160),
               "W8B streams slot/descriptor layout mismatch");
_Static_assert(sizeof(RtCudaStreamsState) == 3488 && W8_S(default_stream, 56) && W8_S(active_sid, 64) &&
                   W8_S(streams, 72) && W8_S(stream_used, 200) && W8_S(comm_stream, 216) && W8_S(has_comm_stream, 224) &&
                   W8_S(h2d_stream, 232) && W8_S(d2h_stream, 240) && W8_S(h2d_done_ev, 248) && W8_S(d2h_ready_ev, 256) &&
                   W8_S(d2h_done_ev, 264) && W8_S(comp_done_ev, 272) && W8_S(has_copy_streams, 280) &&
                   W8_S(events, 288) && W8_S(event_used, 800) && W8_S(event_recorded, 864) && W8_S(bucket_mod, 928) &&
                   W8_S(flat_buf, 1000) && W8_S(flat_cap_bytes, 1008) && W8_S(pinned_meta, 1016) &&
                   W8_S(meta_is_pinned, 1144) && W8_S(dev_meta, 1160) && W8_S(meta_ev, 1288) &&
                   W8_S(meta_in_flight, 1416) && W8_S(meta_ring_idx, 1432) && W8_S(meta_ready, 1436) &&
                   W8_S(meta_needs_drain, 1437) && W8_S(lanes, 1456) && W8_S(lane_join_ev, 1712) &&
                   W8_S(comm_seq, 1840) && W8_S(range_pre_ev, 2424) && W8_S(range_post_ev, 2432) && W8_S(dag, 2440) &&
                   (offsetof(RtCudaStreamsState, dag) + offsetof(RtStmCapDag, ev_cap_rec_seq) == 2720) &&
                   (offsetof(RtCudaStreamsState, dag) + offsetof(RtStmCapDag, ev_cap_src_idx) == 3232) &&
                   sizeof(((RtState *)0)->slots) == 7340032 && W8_N(streams, 128) && W8_N(stream_used, 16) &&
                   W8_N(events, 512) && W8_N(event_used, 64) && W8_N(event_recorded, 64) && W8_N(pinned_meta, 128) &&
                   W8_N(meta_is_pinned, 16) && W8_N(dev_meta, 128) && W8_N(meta_ev, 128) && W8_N(meta_in_flight, 16) &&
                   W8_N(lanes, 256) && W8_N(lane_join_ev, 128), "W8B RtCudaStreamsState layout mismatch");
_Static_assert(sizeof(RtWork) == 32 && W8_O(RtWork, stream, 0) && W8_O(RtWork, pre, 8) &&
               W8_O(RtWork, done, 16) && W8_O(RtWork, spare, 24) && RT_MAX_DEPS >= 36 &&
               sizeof(g_fallback[0]) == 992, "fallback fence ABI");
#define STM_POOL(ss) (const uint8_t *)(ss), ((ss) ? sizeof(*(ss)) : 0)
#define STM_USERS(ss) ((ss) ? (const uint8_t *)(ss)->streams : NULL), ((ss) ? sizeof((ss)->streams) : 0), \
                      ((ss) ? (const uint8_t *)(ss)->stream_used : NULL), ((ss) ? sizeof((ss)->stream_used) : 0)
#undef W8_O
#undef W8_S
#undef W8_N
#undef W8_D

static CUresult rt_cuda_paged_attn_on_stream_free(RtState *st, CUstream stream); /* rt_cuda_paged_attn.h */
static CUresult rt_cuda_kv_quant_on_stream_free(RtState *st, CUstream stream);
static inline void rt_select_stream(RtState *st, CUstream s); /* rt_cuda_sampling.h */

static int64_t rt_streams_gather_comm(const RtState *st, CUstream cstreams[34], int64_t meta[4]) {
    const RtCudaStreamsState *ss = st->streams_state;
    W8bDistGroupSnap dg[RT_MAX_DIST_GROUPS];
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        const RtDistGroup *pg = &g_dist_groups[i];
        dg[i] = (W8bDistGroupSnap){(uintptr_t)pg->nccl_comm_stream, pg->timeout_ms,
                                   (pg->active ? 1u : 0u) | (rt_dist_group_foreign(i) ? 2u : 0u) |
                                       (pg->is_nccl ? 4u : 0u) | ((pg->nccl_comm || pg->aborted) ? 8u : 0u), 0};
    }
    return w8b_stm_collect_comm(STM_POOL(ss), STM_RO(dg), (uint8_t *)cstreams, (int64_t)(34u * sizeof(CUstream)),
                                (uint8_t *)meta, (int64_t)(4u * sizeof(int64_t)));
}

static inline void rt_stm_resolve_hs(RtState *st, const uint64_t *hs, int n, uint32_t *idx, RtStmSlotDesc *sd) {
    (void)w8b_stm_resolve_slots(STM_RW(st->slots), (const uint8_t *)hs, n * 8, n, (int64_t)st->comp_epoch,
                                (uint8_t *)idx, n * 4, (uint8_t *)sd, (int64_t)((size_t)n * sizeof(RtStmSlotDesc)));
}

static uint32_t rt_stm_pack_toks(char **toks, int start, int n, size_t max_len, bool mark_comma,
                                 uint8_t *tbuf, W8bTokSpan *spans) {
    uint32_t pos = 0;
    for (int i = 0; i < n; ++i) {
        const char *tk = toks[start + i];
        size_t len = strlen(tk);
        if (len > max_len)
            len = (size_t)stm_as_plan_coll(STM_REQ(STM_TOKEN, mark_comma), (const uint8_t *)tk, len, tbuf + pos, max_len);
        else memcpy(tbuf + pos, tk, len);
        spans[i] = (W8bTokSpan){pos, (uint32_t)len};
        pos += (uint32_t)len;
    }
    return pos;
}

/* True while s can receive work or is a saved origin: the session, DLPack saved, auxiliary,
 * default, comm or a live user stream. */
static inline bool rt_stream_is_live(const RtState *st, CUstream s) {
    if (!st) return false;
    const RtCudaStreamsState *ss = st->streams_state;
    RtStmLiveHdr h = {(intptr_t)s, (intptr_t)st->cu.stream, st->dlpack_stream_active,
                      (intptr_t)st->dlpack_saved_stream, (intptr_t)st->cu.aux_stream,
                      (intptr_t)st->cu.aux_saved_stream, (intptr_t)st->cu.cap_origin_stream,
                      ss ? (intptr_t)ss->default_stream : 0, (ss && ss->has_comm_stream) ? (intptr_t)ss->comm_stream : 0};
    return stm_as_is_live(STM_RO(h), STM_USERS(ss)) != 0;
}

static RtDistGroup *g_rt_comm_abort_owner;
static bool g_rt_join_expired;
static char g_rt_sync_errmsg[256];

#ifdef ALIEN_ML_HAVE_GENERATED_PTX
#include "rt_cuda_streams_ptx.h"
#endif

static void rt_streams_load_opt_sym(void *h, const char *name, void *dst) {
    void *sym = dlsym(h, name);
    if (sym) memcpy(dst, &sym, sizeof(sym));
}

/* Record the tail of w->stream. Launches that cannot be fenced quarantine the group. */
static bool rt_mark(RtState *st, RtDistGroup *pg, RtWork *w, CUevent ev) {
    if (!rt_has_events(st)) return false;
    if (ev && st->cu.cuEventRecord(ev, w->stream) == CUDA_SUCCESS) return true;
    pg->fallback_streams |= 1u << 31;
    return false;
}

/* Drop finished launches and an unfenced synced one. A caller can reuse a handle for a new stream, so
 * syncing it says nothing about an event that is still pending. */
static void rt_retire(RtDistGroup *pg, const RtWork *synced) {
    for (unsigned m = pg->fallback_streams & INT32_MAX; m; m &= m - 1) {
        RtWork *w = &g_fallback[pg->pg_id][__builtin_ctz(m)];
        if (w->done ? rt_p2p_poll_cu(NULL, w->done, -1, 1, NULL, NULL) : w != synced) continue;
        if (w->stream == pg->p2p_last_stream) pg->p2p_has_last_stream = false;
        pg->fallback_streams &= ~(m & -m);
    }
}

/* Preflight every graph member before opening a tail. Even a pool stream can
 * reuse a destroyed caller's handle. Never overwrite a pending fence. */
static RtWork *rt_track_prepare(RtState *st, RtDistGroup *pg, CUstream s) {
    if (pg->fallback_streams >> 31) return NULL;
    rt_retire(pg, NULL);
    RtWork *w = rt_fallback_bits(pg, s);
    if (w) {
        if (w->done && (!st->cu.cuStreamWaitEvent || st->cu.cuStreamWaitEvent(s, w->done, 0u) != CUDA_SUCCESS)) return NULL;
        return w;
    }
    RtCudaStreamsState *ss = st->streams_state;
    int id = (int)STM_QUERY(ss, STM_FENCE, (intptr_t)s, pg->fallback_streams);
    return id < 0 ? NULL : &g_fallback[pg->pg_id][id];
}

static void rt_track_commit(RtState *st, RtDistGroup *pg, CUstream s, RtWork *w) {
    unsigned bit = 1u << (w - g_fallback[pg->pg_id]);
    if (!(pg->fallback_streams & bit)) {
        pg->fallback_streams |= bit;
        w->stream = s;
        rt_track_reserve(st, w, 1);
        rt_mark(st, pg, w, w->pre);
    }
    w->done = NULL;
}

/* Calls that cannot reject before enqueue must quarantine an unfenced launch. */
static void rt_track_stream(RtState *st, RtDistGroup *pg, CUstream s) {
    if (st->cu.is_capturing || (unsigned)pg->pg_id >= RT_MAX_DIST_GROUPS) return;
    RtWork *w = rt_track_prepare(st, pg, s);
    if (w) rt_track_commit(st, pg, s, w);
    else pg->fallback_streams |= 1u << 31;
}

/* Call after enqueue, even when it failed. */
static void rt_track_done(RtState *st, CUstream s) {
    for (int i = 0; i < RT_MAX_DIST_GROUPS && !st->cu.is_capturing; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        RtWork *w = rt_dist_group_live(i) ? rt_fallback_bits(pg, s) : NULL;
        if (w && !w->done && rt_mark(st, pg, w, w->spare)) w->done = w->spare;
    }
}

/* A detached caller can have unrelated work beyond the group's fence. Snapshot
 * its tail before returning the handle; drain or quarantine unfenced launches
 * while the handle is still valid so teardown never queries a detached stream. */
static struct {
    CUevent tail[RT_MAX_STREAMS];
    bool unknown;
} g_detached[RT_MAX_DIST_GROUPS];

static void rt_track_detach(RtState *st, CUstream old) {
    if (!st->dlpack_stream_active || rt_stream_is_live(st, old)) return;
    bool dma = st->cu.async_dma_pending && st->cu.async_dma_stream == old;
    unsigned groups = 0, unfenced = 0;
    int64_t budget = 5000;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        if (!rt_dist_group_live(i) || !pg->is_nccl) continue;
        if (!groups) rt_nccl_p2p_resolve(st);
        groups |= 1u << i;
        RtWork *w = rt_fallback_bits(pg, old);
        if ((w && !w->done) || (!rt_has_events(st) && pg->p2p_has_last_stream && pg->p2p_last_stream == old))
            unfenced |= 1u << i;
        if (dma || (unfenced & (1u << i))) {
            int64_t ms = rt_teardown_budget(pg);
            if (ms < budget) budget = ms;
        }
    }
    if (!groups && !dma) return;
    if (!groups) rt_nccl_p2p_resolve(st);
    bool busy = st->poisoned || rt_p2p_poll_cu(old, NULL, (unfenced || dma) ? budget : -1, 1, NULL, NULL);
    if (dma) {
        st->cu.async_dma_pending = false;
        st->cu.async_dma_stream = NULL;
        if (busy) st->poisoned = true;
    }
    for (; groups; groups &= groups - 1) {
        int i = __builtin_ctz(groups);
        RtDistGroup *pg = &g_dist_groups[i];
        if (!busy) {
            rt_retire(pg, rt_fallback_bits(pg, old));
            if (pg->p2p_last_stream == old && !rt_fallback_bits(pg, old)) pg->p2p_has_last_stream = false;
            continue;
        }
        if (unfenced & (1u << i)) pg->fallback_streams |= 1u << 31;
        if (st->poisoned || g_detached[i].unknown) continue;
        CUevent *tail = g_detached[i].tail;
        int n = 0;
        while (n < RT_MAX_STREAMS && tail[n] && rt_p2p_poll_cu(NULL, tail[n], -1, 1, NULL, NULL)) ++n;
        g_detached[i].unknown = n == RT_MAX_STREAMS || !rt_has_events(st) ||
            (!tail[n] && !rt_dg_create_events_relaxed(st, &tail[n], 1)) || st->cu.cuEventRecord(tail[n], old) != CUDA_SUCCESS;
    }
}

/* Even a failed extension can enqueue a self-copy before recording its event. */
static void rt_track_shared_error(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    if (ss && ss->has_comm_stream && rt_can_drain(st)) rt_track_done(st, ss->comm_stream);
}

static void rt_track_close(RtState *st, int i) {
    for (int k = 0; k < RT_MAX_STREAMS; ++k) rt_cuda_destroy_event_safe(st, &g_detached[i].tail[k]);
    g_detached[i].unknown = false;
    for (int k = 0; k < 31; ++k) {
        rt_cuda_destroy_event_safe(st, &g_fallback[i][k].pre);
        rt_cuda_destroy_event_safe(st, &g_fallback[i][k].spare);
    }
    g_dist_groups[i].fallback_streams = 0;
}

/* Both RPC and FFI call this after a successful synchronous replay, never a failed sync. */
static void rt_p2p_ar_on_stream_sync(CUstream s) {
    (void)w8d_p2p_clear_last_stream(STM_RW(g_dist_groups), (intptr_t)g_rt_reg_owner, (intptr_t)s);
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        if (!rt_dist_group_live(i)) continue;
        if (!s && !pg->p2p_last_stream && !pg->fallback_streams) pg->p2p_has_last_stream = false;
        rt_retire(pg, rt_fallback_bits(pg, s));
    }
}

#define rt_streams_on_sync(st, s) rt_p2p_ar_on_stream_sync(s)

/* Copy-only and read-only users do not promote the pool. */
static RtCudaStreamsState *rt_streams_pool(RtState *st, STM_ERROR) {
    if (!st || !st->is_cuda || !st->cu.loaded)
        return rt_dist_errf(STM_ERR, "ERR_NO_CUDA", "CUDA streams require --backend cuda"), (RtCudaStreamsState *)NULL;
    RtCudaStreamsState *ss = st->streams_state;
    if (!ss) {
        if (!st->cu.is_capturing && !rt_streams_sync_handle(st, st->cu.stream, STM_ERR)) return NULL;
        ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        if (!ss) return rt_dist_errf(STM_ERR, "ERR_OOM", "failed to allocate stream pool state"), (RtCudaStreamsState *)NULL;
        ss->default_stream = st->dlpack_stream_active ? st->dlpack_saved_stream : st->cu.stream;
        st->streams_state = ss;
    }
    if (!ss->syms_loaded && st->cu.dl_handle) {
#define STM_SYM(f) rt_streams_load_opt_sym(st->cu.dl_handle, #f, &ss->f)
        STM_SYM(cuStreamCreateWithPriority);
        STM_SYM(cuCtxGetStreamPriorityRange);
        STM_SYM(cuStreamWaitEvent);
        STM_SYM(cuMemHostAlloc);
        STM_SYM(cuMemFreeHost);
#undef STM_SYM
        int lp = 0, gp = 0;
        if (ss->cuCtxGetStreamPriorityRange && ss->cuCtxGetStreamPriorityRange(&lp, &gp) == CUDA_SUCCESS && gp <= lp) {
            ss->prio_least = lp;
            ss->prio_greatest = gp;
        }
        ss->syms_loaded = true;
    }
    return ss;
}

/* Promotion must join any outstanding default-stream uploads exactly once. */
static RtCudaStreamsState *rt_streams_ensure(RtState *st, STM_ERROR) {
    bool fresh = st && !st->streams_state;
    RtCudaStreamsState *ss = rt_streams_pool(st, STM_ERR);
    if (ss && !st->has_user_streams) {
        if (!fresh && !st->cu.is_capturing && !rt_streams_sync_handle(st, st->cu.stream, STM_ERR)) return NULL;
        st->has_user_streams = true;
    }
    return ss;
}

/* Lane creation can fall back to the shared communication stream, not a blocking stream. */
static CUresult rt_stm_create(RtState *st, RtCudaStreamsState *ss, int prio, bool lane, CUstream *s) {
    int plan = (int)STM_SCALAR(STM_CREATE, ss->cuStreamCreateWithPriority != NULL, st->cu.cuStreamCreate != NULL, lane);
    if (plan == 1) return ss->cuStreamCreateWithPriority(s, RT_CU_STREAM_NON_BLOCKING,
        (int)stm_as_clamp_prio(prio, ss->prio_greatest, ss->prio_least));
    if (!plan) return (CUresult)801;
    CUresult r = st->cu.cuStreamCreate(s, RT_CU_STREAM_NON_BLOCKING);
    return r != CUDA_SUCCESS && plan == 3 ? st->cu.cuStreamCreate(s, 0) : r;
}

static bool rt_streams_create_raw(RtState *st, RtCudaStreamsState *ss, int prio, CUstream *out_stream, STM_ERROR) {
    if (!ss->cuStreamCreateWithPriority && !st->cu.cuStreamCreate)
        return rt_dist_errf(STM_ERR, "ERR_UNSUPPORTED", "cuStreamCreate not available");
    CUstream s = NULL;
    CUresult r = rt_stm_create(st, ss, prio, false, &s);
    if (r != CUDA_SUCCESS || !s) return STM_CUDA("stream creation failed: %d", r);
    *out_stream = s;
    return true;
}

static bool rt_comm_open(RtState *st, RtCudaStreamsState *ss, STM_ERROR) {
    if (ss->has_comm_stream && ss->comm_stream) return true;
    ss->has_comm_stream = rt_streams_create_raw(st, ss, ss->prio_greatest, &ss->comm_stream, STM_ERR);
    return ss->has_comm_stream;
}

static bool rt_handoff_ready(RtState *st, RtCudaStreamsState *ss, CUevent *evp, const char *tag, STM_ERROR) {
    if (!ss->cuStreamWaitEvent || !st->cu.cuEventRecord || (!*evp && !st->cu.cuEventCreate))
        return rt_dist_errf(STM_ERR, "ERR_CUDA_OP", "%s unavailable: missing CUDA event/wait symbol", tag);
    CUresult r = !*evp ? st->cu.cuEventCreate(evp, 2u) : CUDA_SUCCESS;
    if (r != CUDA_SUCCESS || !*evp) {
        *evp = NULL;
        return rt_dist_errf(STM_ERR, "ERR_CUDA_OP", "%s event create failed: %d", tag, (int)r);
    }
    return true;
}

static bool rt_streams_handoff_ev(RtState *st, RtCudaStreamsState *ss, CUevent *evp, CUstream src, CUstream dst,
                                  const char *tag, STM_ERROR) {
    if (!rt_handoff_ready(st, ss, evp, tag, STM_ERR)) return false;
    CUresult r = st->cu.cuEventRecord(*evp, src);
    if (r == CUDA_SUCCESS) r = ss->cuStreamWaitEvent(dst, *evp, 0u);
    return r == CUDA_SUCCESS || rt_dist_errf(STM_ERR, "ERR_CUDA_OP", "%s handoff failed: %d", tag, (int)r);
}

static bool rt_streams_set_cublas(RtState *st, CUstream target, STM_ERROR) {
    if (!st->cublas.loaded || !st->cublas.handle || !st->cublas.cublasSetStream_v2) return true;
    return rt_cublas_set_stream(st, target) == CUBLAS_STATUS_SUCCESS || STM_CUDA("cublasSetStream_v2 failed");
}

static bool rt_streams_resolve(RtState *st, RtCudaStreamsState *ss, int sid, CUstream *out_stream, STM_ERROR) {
    if (sid == -1 && !rt_comm_open(st, ss, STM_ERR)) return false;
    uint64_t res[2] = {0, 0};
    int64_t rc = w8b_stm_resolve_plan(STM_RO(*ss), sid, (intptr_t)st->cu.stream, st->cu.is_capturing, STM_RW(res));
    if (rc < 0) return STM_BAD("invalid stream id: %d", sid);
    for (unsigned lanes = (unsigned)res[1]; lanes; lanes &= lanes - 1) {
        int i = __builtin_ctz(lanes);
        if (!rt_streams_handoff_ev(st, ss, &ss->lane_join_ev[i], ss->lanes[i].stream, ss->comm_stream, "comm lane join", STM_ERR)) return false;
    }
    *out_stream = (CUstream)(uintptr_t)res[0];
    return true;
}

static bool rt_streams_sync_handle(RtState *st, CUstream s, STM_ERROR) {
    if (!rt_dist_fence(st, s, NULL)) return rt_dist_errf(STM_ERR, "ERR_SESSION_POISONED", "CUDA stream fence failed");
    if (st->cu.async_dma_pending && st->cu.async_dma_stream == s) {
        st->cu.async_dma_pending = false;
        st->cu.async_dma_stream = NULL;
    }
    st->cuda_syncs++;
    return true;
}

/* Waits for the comm stream; only session-wide teardown may abort every group to make progress.
 * In an ordinary RPC, timeout leaves the work and communicator intact for a later retry. */
static bool rt_streams_wait_comm(RtState *st, bool teardown) {
    if (!st || !st->is_cuda || !st->cu.loaded) return true;
    if (st->poisoned) return false;
    CUstream cstreams[34];
    int64_t meta[4] = {0};
    int64_t nc = rt_streams_gather_comm(st, cstreams, meta);
    if (nc <= 0) return nc == 0;
    rt_nccl_p2p_resolve(st);
    int64_t timeout = meta[2] > 0 ? meta[2] : 5000;
    if (!teardown && (!g_nccl_p2p.cuStreamQuery || meta[1] == 0)) {
        for (int64_t i = 0; i < nc; ++i)
            if (!rt_streams_sync_handle(st, cstreams[i], NULL, NULL, 0)) return false;
        return true;
    }
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    if (ov && *ov) timeout = stm_as_parse_timeout_ms((const uint8_t *)ov, strlen(ov), teardown, timeout);
    if (teardown && g_rt_teardown_deadline_ms) { /* Reserve drain time after the abort. */
        int64_t rem = rt_teardown_remaining(), cap = rem - rt_abort_grace(rem);
        if (cap < timeout) timeout = cap;
    }
    for (int phase = 0; phase < 2; ++phase) {
        int64_t budget = phase ? 10000 : timeout, started = dist_now_ms();
        int rc = 0;
        for (int64_t i = 0; i < nc && !rc; ++i) {
            int64_t left = STM_SCALAR(STM_POLL, budget, started, budget ? dist_now_ms() : started);
            rc = rt_p2p_poll_cu(cstreams[i], NULL, left, 1, NULL, NULL);
        }
        if (!rc) return true;
        if (rc == -1 || phase) break;
        if (!teardown) return false;
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            if (meta[3] & (1LL << i)) rt_nccl_abort_comm(&g_dist_groups[i]);
    }
    st->poisoned = true;
    return false;
}

/* Lazily creates dedicated non-blocking H2D/D2H copy streams and lightweight handoff events. */
static bool rt_streams_ensure_copy(RtState *st, CUstream *out_h2d, CUstream *out_d2h, CUevent *out_h2d_done,
                                   CUevent *out_d2h_ready, CUevent *out_d2h_done, CUevent *out_comp_done) {
    if (!st || !st->is_cuda || !st->cu.loaded || st->poisoned || st->cu.is_capturing) return false;
    RtCudaStreamsState *ss = rt_streams_pool(st, NULL, NULL, 0);
    if (!ss || !ss->cuStreamWaitEvent || !st->cu.cuEventCreate || !st->cu.cuEventRecord || !st->cu.cuEventSynchronize)
        return false;
    if (!ss->has_copy_streams) {
        int mask = (int)STM_QUERY(ss, STM_COPY);
        CUstream *copy[] = {&ss->h2d_stream, &ss->d2h_stream};
        CUevent *evs[] = {&ss->h2d_done_ev, &ss->d2h_ready_ev, &ss->d2h_done_ev, &ss->comp_done_ev};
        for (int i = 0; i < 2; ++i)
            if ((mask & (1 << i)) && !rt_streams_create_raw(st, ss, ss->prio_least, copy[i], NULL, NULL, 0)) return false;
        for (int i = 0; i < 4; ++i)
            if ((mask & (4 << i)) && st->cu.cuEventCreate(evs[i], 2u) != CUDA_SUCCESS) {
                *evs[i] = NULL;
                return false;
            }
        ss->has_copy_streams = true;
    }
    if (out_h2d) *out_h2d = ss->h2d_stream;
    if (out_d2h) *out_d2h = ss->d2h_stream;
    if (out_h2d_done) *out_h2d_done = ss->h2d_done_ev;
    if (out_d2h_ready) *out_d2h_ready = ss->d2h_ready_ev;
    if (out_d2h_done) *out_d2h_done = ss->d2h_done_ev;
    if (out_comp_done) *out_comp_done = ss->comp_done_ev;
    return true;
}

/* Inserts a GPU-side dependency so `stream` waits for `ev` with zero host stall. */
static CUresult rt_streams_wait_event(RtState *st, CUstream stream, CUevent ev) {
    RtCudaStreamsState *ss = st ? st->streams_state : NULL;
    return (!ss || !ss->cuStreamWaitEvent || !ev) ? (CUresult)801 : ss->cuStreamWaitEvent(stream, ev, 0u);
}

/* Drains dedicated H2D/D2H copy streams if they have been created. */
static bool rt_streams_sync_copy(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->streams_state) return true;
    RtCudaStreamsState *ss = st->streams_state;
    return (!ss->h2d_stream || rt_streams_sync_handle(st, ss->h2d_stream, NULL, NULL, 0)) &&
           (!ss->d2h_stream || rt_streams_sync_handle(st, ss->d2h_stream, NULL, NULL, 0));
}

/* A shared tail can belong to another group. Give it the full deadline, not the private abort threshold. */
static bool rt_streams_shared(RtState *st, RtDistGroup *pg, CUstream stream) {
    RtCudaStreamsState *ss = st->streams_state;
    bool launch = rt_fallback_bits(pg, stream) || (pg->p2p_has_last_stream && stream == pg->p2p_last_stream);
    if ((st->cu.async_dma_pending && stream == st->cu.async_dma_stream) ||
        (ss && stream && (stream == ss->h2d_stream || stream == ss->d2h_stream))) return true;
    if (stream && stream == pg->nccl_comm_stream && rt_stream_is_live(st, stream)) return true;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *other = &g_dist_groups[i];
        if (ss && stream && ss->lanes[i].stream == stream && (other != pg || stream == pg->nccl_comm_stream)) return true;
        if (other == pg || !other->active || other->owner != pg->owner) continue;
        if (rt_fallback_bits(other, stream) || (stream && stream == other->nccl_comm_stream) ||
            (other->p2p_has_last_stream && stream == other->p2p_last_stream)) return true;
        if (!launch && (stream == st->cu.stream || (ss && stream && stream == ss->comm_stream))) return true;
        if (other->nccl_waited_mask)
            for (int slot = 0; slot < RT_NCCL_COMM_EV_SLOTS; ++slot)
                if (rt_nccl_slot_waited_by_stream(other, slot, stream)) return true;
    }
    return false;
}

static bool rt_kvx_group_work(const RtState *st, const RtDistGroup *pg, RtWork *work);
static bool rt_kvx_peer_busy(const RtState *st);

/* Expects zeroed deps. The arena uses the current stream, last, for its barrier and reset. Eager and replay
 * work can outlive any number of STREAM_SETs; a live graph alone is not a dependency. */
static int rt_group_deps(RtState *st, RtDistGroup *pg, RtWork *deps, bool target) {
    RtCudaStreamsState *ss = st->streams_state;
    if ((unsigned)pg->pg_id >= RT_MAX_DIST_GROUPS) return -1;
    int id = pg->pg_id;
    CUstream comm = target || pg->nccl_last_done_slot_plus1 ? pg->nccl_comm_stream : NULL;
    int n = (int)stm_as_plan_coll(STM_REQ(STM_DEPS, id, (intptr_t)comm, (intptr_t)pg->p2p_last_stream,
        pg->p2p_has_last_stream && !rt_has_events(st), pg->fallback_streams), STM_POOL(ss), (uint8_t *)deps, 3 * sizeof(*deps));
    if (n < 0) return -1;
    /* An unfenced adopted handle may have been destroyed and reused. */
    for (unsigned mask = pg->fallback_streams; mask; mask &= mask - 1) {
        int k = __builtin_ctz(mask);
        RtWork w = g_fallback[id][k];
        if (!w.done && k && k < RT_MAX_STREAMS && (!ss || !ss->stream_used[k] || ss->streams[k] != w.stream)) return -1;
        deps[n++] = w;
    }
    if (rt_kvx_group_work(st, pg, &deps[n])) ++n;
    if (target && pg->p2p_ar_ready) deps[n++].stream = st->cu.stream;
    return n;
}

static bool rt_channel_busy(int i);

/* Mode zero is read-only and includes the current and default streams even when NULL. */
static int rt_local_streams(RtCudaStreamsState *ss, CUstream current, CUstream *out) {
    int64_t hdr[5] = {0, (intptr_t)current};
    return (int)w8b_stm_collect_cap_streams((uint8_t *)ss, ss ? sizeof(*ss) : 0, STM_RO(hdr), 0, (uint8_t *)out, (RT_MAX_STREAMS + 4) * sizeof(*out));
}

/* A device-wide destroy must not join a sibling's pending launches. Probe once, never wait or abort it. */
static bool rt_peer_busy(RtState *st, RtDistGroup *pg) {
    rt_nccl_p2p_resolve(st);
    if (g_detached[pg->pg_id].unknown) return true;
    CUevent *tail = g_detached[pg->pg_id].tail;
    for (int i = 0; i < RT_MAX_STREAMS && tail[i]; ++i)
        if (rt_p2p_poll_cu(NULL, tail[i], -1, 1, NULL, NULL)) return true;
    CUstream deps[RT_MAX_STREAMS + 10];
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *p = &g_dist_groups[i];
        if (p == pg || !p->active || p->owner != pg->owner) continue;
        RtWork work[RT_MAX_DEPS] = {0};
        int n = rt_group_deps(st, p, work, false);
        if (n < 0 || !rt_channels_owned(st, i) || rt_channel_busy(i)) return true;
        for (int j = 0; j < n; ++j)
            if (rt_p2p_poll_cu(work[j].stream, work[j].done, -1, 1, NULL, NULL)) return true;
    }
    /* Unrelated compute or DMA can also stall device-wide destroy. Probe without joining
     * it or consuming its pending flag. NULL is a valid current, saved or DMA stream. */
    RtCudaStreamsState *ss = st->streams_state;
    int n = rt_local_streams(ss, st->cu.stream, deps);
    if (st->dlpack_stream_active) deps[n++] = st->dlpack_saved_stream;
    if (st->cu.async_dma_pending) deps[n++] = st->cu.async_dma_stream;
    if (st->cu.aux_stream) deps[n++] = st->cu.aux_stream;
    if (st->cu.nvfp4_aux_stream) deps[n++] = st->cu.nvfp4_aux_stream;
    if (ss && ss->h2d_stream) deps[n++] = ss->h2d_stream;
    if (ss && ss->d2h_stream) deps[n++] = ss->d2h_stream;
    for (int i = 0; i < n; ++i)
        if (rt_p2p_poll_cu(deps[i], NULL, -1, 1, NULL, NULL)) return true;
    return rt_kvx_peer_busy(st);
}

/* Fence only this group's dedicated stream, lane, bucket/fallback stream and arena dependencies.
 * A recovered abort still leaves other fences and pending copies to prove idle before release. */
static bool rt_streams_drain_group(RtState *st, RtDistGroup *pg, char *ec, char *eb, size_t es) {
    RtWork deps[2 * RT_MAX_DEPS] = {0};
    int n = rt_group_deps(st, pg, deps, true), first = n;
    if (n < 0) st->poisoned = true;
    bool ok = true;
    for (int i = 0; i < n && !st->poisoned; ++i) {
        CUstream s = deps[i].stream;
        CUevent pre = deps[i].pre, ev = deps[i].done;
        /* Launches that reached the device go first: aborting them can release the rest. One still queued behind
         * other work then waits its turn and keeps its own abort grace. */
        if (pre && rt_p2p_poll_cu(NULL, pre, i < first ? -1 : rt_teardown_remaining(), 1, NULL, NULL) && i < first) {
            deps[n++] = deps[i];
            continue;
        }
        RtCudaStreamsState *ss = st->streams_state;
        bool shared = !pg->aborted && !ev && rt_streams_shared(st, pg, s);
        int flags = (int)STM_QUERY(ss, STM_DRAIN, pg->pg_id, (intptr_t)s, pg->aborted,
                                    pg->p2p_ar_ready, ev != NULL, pre != NULL, shared);
        if (!rt_p2p_bounded_wait(st, pg, s, ev, rt_teardown_remaining(), flags, NULL, "group drain", ec, eb, es))
            ok = false;
        else if (!ev && st->cu.async_dma_pending && st->cu.async_dma_stream == s) {
            st->cu.async_dma_pending = false;
            st->cu.async_dma_stream = NULL;
        }
    }
    if (st->poisoned) return false;
    pg->fallback_streams = 0;
    pg->p2p_has_last_stream = false;
    /* A copy on another handle is not an arena consumer. Only the session drain joins it. */
    return ok;
}

/* Drains async collectives and copy streams before the whole session is destroyed. */
static void rt_cuda_streams_sync_comm(RtState *st) {
    if (!st || st->cu.is_capturing || st->cu.capture_stuck) return;
    if (rt_streams_wait_comm(st, true) && !st->poisoned) (void)rt_streams_sync_copy(st);
}

/* Polls under a teardown deadline. An unproven event stays pending. */
static bool rt_dlpack_fence(RtState *st) {
    if (!g_rt_teardown_deadline_ms) return rt_dlpack_pool_sync(st);
    bool ok = !st->dlpack_eager_active || rt_dist_fence(st, st->dlpack_eager_stream, NULL);
    if (ok && st->dlpack_pool_ev_pending && st->dlpack_pool_ev)
        st->dlpack_pool_ev_pending = !(ok = rt_dist_fence(st, NULL, st->dlpack_pool_ev));
    return ok;
}

/* Fences every stream except comm, and DLPack work. A failure poisons. */
static bool rt_streams_sync_local(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    if (!rt_streams_sync_handle(st, ss ? ss->default_stream : st->cu.stream, NULL, NULL, 0) || !rt_dlpack_fence(st)) return false;
    if (!ss) return true;
    if (!rt_streams_sync_copy(st)) return false;
    for (int i = 1; i < RT_MAX_STREAMS; ++i)
        if (ss->stream_used[i] && !rt_streams_sync_handle(st, ss->streams[i], NULL, NULL, 0)) return false;
    return true;
}

/* Frees parked pool-full blocks; only call once every stream is known to be idle. */
static void rt_streams_free_parked(RtState *st) {
    RtCudaStreamsState *ss = st->streams_state;
    if (!ss || st->cu.is_capturing || st->cu.capture_stuck || !st->cu.cuMemFree_v2) return;
    for (int i = 0; i < ss->n_parked; ++i) {
        if (ss->parked[i]) (void)st->cu.cuMemFree_v2(ss->parked[i]);
        ss->parked[i] = 0;
    }
    ss->n_parked = 0;
}

static int rt_streams_get_active_sid(const RtState *st) {
    const RtCudaStreamsState *ss = st ? st->streams_state : NULL;
    return ss ? ss->active_sid : 0;
}

/* Upper bound on distinct capture streams active in this session (default + live user + comm + aux + current). */
static int rt_streams_capture_count(const RtState *st) {
    if (!st) return 1;
    const RtCudaStreamsState *ss = st->streams_state;
    RtStmCapCntHdr h = {ss ? 1 : 0, (intptr_t)st->cu.stream, (intptr_t)st->cu.aux_stream,
                        ss ? (intptr_t)ss->default_stream : 0, (ss && ss->has_comm_stream) ? (intptr_t)ss->comm_stream : 0};
    return (int)stm_as_capture_count(STM_RO(h), STM_USERS(ss));
}

static int rt_streams_cap_slot(const RtCudaStreamsState *ss, CUstream s) {
    if (!ss || !s) return -1;
    uint64_t h[3] = {(uintptr_t)s, (uintptr_t)ss->default_stream, ss->has_comm_stream ? (uintptr_t)ss->comm_stream : 0u};
    return (int)stm_as_cap_slot(STM_RO(h), STM_RO(ss->streams), STM_RO(ss->stream_used));
}

static void rt_streams_cap_reset(RtState *st) {
    RtCudaStreamsState *ss = st ? st->streams_state : NULL;
    if (ss) (void)stm_as_cap_dag_op(STM_RW(ss->dag), 0, 0, 0, 0);
}

static bool rt_streams_has_unjoined(const RtState *st) {
    const RtCudaStreamsState *ss = st ? st->streams_state : NULL;
    if (!ss || !st->cu.cap_origin_stream) return false;
    return stm_as_cap_has_unjoined(STM_RO(ss->dag), rt_streams_cap_slot(ss, st->cu.cap_origin_stream)) != 0;
}

static bool rt_streams_joined(RtState *st, CUstream s) {
    int status = 0;
    uint64_t id = 0;
    return st->cu.cuStreamGetCaptureInfo_v2(s, &status, &id, NULL, NULL, NULL) == CUDA_SUCCESS && status == 1 &&
           (!st->cu.cap_origin_id || id == st->cu.cap_origin_id);
}

static void rt_streams_rejoin_one(RtState *st, CUstream s, CUstream origin,
                                  CUresult (*wait_fn)(CUstream, CUevent, unsigned int)) {
    if (!s || s == origin || !st->cu.cap_rejoin_ev || !st->cu.cuEventRecord || !wait_fn) return;
    if (!st->cu.is_mock && st->cu.cuStreamGetCaptureInfo_v2 && !rt_streams_joined(st, s)) return;
    (void)st->cu.cuEventRecord(st->cu.cap_rejoin_ev, s);
    (void)wait_fn(origin, st->cu.cap_rejoin_ev, 0u);
}

/* Rejoins every forked side stream back to cap_origin_stream and restores active_sid,
 * st->cu.stream, cuBLAS stream, and ts_cap so abort/forced-end never triggers CUDA error 904
 * (UNJOINED) or poisons the session. */
static void rt_streams_rejoin_captured(RtState *st) {
    if (!st || !st->cu.cap_origin_stream) return;
    CUstream origin = st->cu.cap_origin_stream;
    RtCudaStreamsState *ss = st->streams_state;
    CUresult (*wait_fn)(CUstream, CUevent, unsigned int) =
        st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent : (ss ? ss->cuStreamWaitEvent : NULL);
    CUstream raw[RT_MAX_STREAMS + 4], other[RT_MAX_STREAMS + 4];
    int nr = rt_local_streams(ss, st->cu.stream, raw);
    int n_other = (int)stm_as_dedup_streams((const uint8_t *)raw, nr * sizeof(*raw), STM_RW(other), (intptr_t)origin);
    for (int i = 0; i < n_other; ++i) rt_streams_rejoin_one(st, other[i], origin, wait_fn);
    if (ss) ss->active_sid = st->cu.cap_origin_sid;
    rt_select_stream(st, origin);
    st->cu.ts_cap = 0u;
    if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2)
        (void)st->cublas.cublasSetStream_v2(st->cublas.handle, origin);
}

/* Ends any stray active/invalidated capture left on a side stream after an unjoined CGRAPH_END
 * and returns true iff any stream still reports non-NONE capture status or capture status
 * cannot be verified (forcing fail-closed poison/capture_stuck). */
static bool rt_streams_cleanup_unjoined(RtState *st, CUstream origin) {
    if (!st || !st->cu.cuStreamGetCaptureInfo_v2) return true;
    RtCudaStreamsState *ss = st->streams_state;
    CUstream raw[RT_MAX_STREAMS + RT_MAX_DIST_GROUPS + 8], check[RT_MAX_STREAMS + RT_MAX_DIST_GROUPS + 8];
    int64_t hdr[5] = {(intptr_t)origin, (intptr_t)st->cu.stream,
                      (intptr_t)st->cu.aux_stream, (intptr_t)st->cu.nvfp4_aux_stream, st->cu.cap_origin_sid};
    int nr = (int)w8b_stm_collect_cap_streams((uint8_t *)ss, ss ? sizeof(*ss) : 0, STM_RO(hdr), 1, STM_RW(raw));
    if (origin) {
        rt_select_stream(st, origin);
        if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2)
            (void)st->cublas.cublasSetStream_v2(st->cublas.handle, origin);
    }
    st->cu.ts_cap = 0u;
    int n = (int)stm_as_dedup_streams((const uint8_t *)raw, nr * sizeof(*raw), STM_RW(check), 0);
    if (n == 0) return true;
    bool any_stuck = false;
    for (int i = 0; i < n; ++i) {
        int cap_st = 0;
        if (st->cu.cuStreamGetCaptureInfo_v2(check[i], &cap_st, NULL, NULL, NULL, NULL) != CUDA_SUCCESS)
            any_stuck = true;
        else if (cap_st != 0) {
            CUgraph dummy = NULL;
            if (st->cu.cuStreamEndCapture) {
                (void)st->cu.cuStreamEndCapture(check[i], &dummy);
                if (dummy && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(dummy);
            }
            int cap_after = 0;
            if (st->cu.cuStreamGetCaptureInfo_v2(check[i], &cap_after, NULL, NULL, NULL, NULL) != CUDA_SUCCESS ||
                cap_after != 0)
                any_stuck = true;
        }
    }
    return any_stuck;
}

static bool rt_streams_drain_all(RtState *st, bool teardown) {
    if (st->poisoned || !st->cu.cuStreamSynchronize) return false;
    RtCudaStreamsState *ss = st->streams_state;
    int64_t prev = g_rt_teardown_deadline_ms;
    /* One deadline covers every fence that can reach the metadata ring. */
    if (teardown && ss && (ss->flat_buf || ss->meta_ready)) (void)rt_teardown_begin(&(RtDistGroup){0}, -1);
    bool drained = rt_streams_wait_comm(st, teardown) && rt_streams_sync_local(st);
    /* A NULL adopted or saved stream is a real one, not an empty slot. */
    CUstream side[] = {st->cu.stream, st->dlpack_saved_stream, st->cu.async_dma_stream, st->cu.aux_stream, st->cu.nvfp4_aux_stream};
    bool live[] = {true, st->dlpack_stream_active && side[1] != side[0], st->cu.async_dma_pending, side[3], side[4]};
    for (int i = 0; (teardown || g_rt_teardown_deadline_ms) && drained && i < 5; ++i) drained = !live[i] || rt_streams_sync_handle(st, side[i], NULL, NULL, 0);
    if (teardown && drained) drained = rt_plan_join_async_all(st);
    g_rt_teardown_deadline_ms = prev;
    if (drained) rt_streams_free_parked(st);
    return drained;
}

static CUresult rt_cuda_mem_free_stuck_noop(CUdeviceptr p) { (void)p; return CUDA_SUCCESS; }
static CUresult rt_cuda_mod_unload_stuck_noop(CUmodule m) { (void)m; return CUDA_SUCCESS; }
static CUresult rt_cuda_graph_exec_destroy_stuck_noop(CUgraphExec e) { (void)e; return CUDA_SUCCESS; }
/* A sealed wait proves nothing, so its caller must not release or publish a buffer. */
static CUresult rt_cuda_stream_sync_stuck_noop(CUstream s) { (void)s; return RT_CUDA_ERROR_NOT_READY; }
static CUresult rt_cuda_event_sync_stuck_noop(CUevent e) { (void)e; return RT_CUDA_ERROR_NOT_READY; }

/* Polls a poisoned session once, without waiting. Unjoined or unqueryable work is busy;
 * only a mock driver may lack cuStreamQuery. */
static bool rt_streams_idle(RtState *st) {
    if (st->cu.async_dma_pending || st->plan_async_maybe) return false;
    rt_nccl_p2p_resolve(st);
    if (st->colred_ev_pending && rt_p2p_poll_cu(NULL, st->colred_ev, -1, 1, NULL, NULL)) return false;
    if (!g_nccl_p2p.cuStreamQuery) return st->cu.is_mock && !st->dlpack_pool_ev_pending && !st->dlpack_eager_active;
    int64_t prev = g_rt_teardown_deadline_ms;
    g_rt_teardown_deadline_ms = 1;
    st->poisoned = false;
    bool idle = rt_streams_drain_all(st, false);
    st->poisoned = true;
    g_rt_teardown_deadline_ms = prev;
    return idle;
}

/* While work may still run on a stuck or poisoned session, the rest of teardown neither waits nor frees. */
static void rt_cuda_teardown_seal(RtState *st) {
    bool stuck = st->cu.is_capturing || st->cu.capture_stuck;
    if (!stuck && (!st->poisoned || rt_streams_idle(st))) return;
    st->cu.cuMemFree_v2 = rt_cuda_mem_free_stuck_noop;
    st->cu.cuModuleUnload = rt_cuda_mod_unload_stuck_noop;
    st->cu.cuStreamSynchronize = rt_cuda_stream_sync_stuck_noop;
    st->cu.cuEventSynchronize = rt_cuda_event_sync_stuck_noop;
    st->cu.cuGraphExecDestroy = rt_cuda_graph_exec_destroy_stuck_noop;
}

/* True while pool-full frees are parked; OOM recovery can reclaim them. */
static bool rt_streams_has_parked(const RtState *st) {
    const RtCudaStreamsState *ss = st->streams_state;
    return ss && ss->n_parked > 0;
}

/* Appends p to the parked list, growing it; false only on host allocation failure. */
static bool rt_streams_park(RtCudaStreamsState *ss, CUdeviceptr p) {
    int64_t ncap = w8b_stm_park_grow(ss->n_parked, ss->parked_cap);
    if (ncap < 0) return false;
    if (ncap > 0) {
        CUdeviceptr *grown = (CUdeviceptr *)realloc(ss->parked, (size_t)ncap * sizeof(*grown));
        if (!grown) return false;
        ss->parked = grown;
        ss->parked_cap = (int)ncap;
    }
    ss->parked[ss->n_parked++] = p;
    return true;
}

/* Stop on the first non-success. A query failure blocks reuse, but only the
 * release path owns the decision to poison or to park a busy allocation. */
static CUresult rt_comm_probe(RtState *st, CUresult (*probe)(CUstream)) {
    CUstream streams[34];
    int64_t meta[4] = {0}, n = rt_streams_gather_comm(st, streams, meta);
    CUresult r = CUDA_SUCCESS;
    for (int i = 0; i < n && r == CUDA_SUCCESS; ++i) r = probe(streams[i]);
    return r;
}

/* Probe communication first: local streams may depend on a dead peer. Park
 * busy blocks; only allocation failure forces a bounded wait. Timeout is retryable. */
static void rt_streams_release_dev(RtState *st, CUdeviceptr p) {
    if (st->poisoned || !st->cu.cuStreamSynchronize) return;
    RtCudaStreamsState *ss = st->streams_state;
    rt_nccl_p2p_resolve(st);
    CUresult q = rt_comm_probe(st, g_nccl_p2p.cuStreamQuery ? g_nccl_p2p.cuStreamQuery : st->cu.cuStreamSynchronize);
    if (q != CUDA_SUCCESS && q != RT_CUDA_ERROR_NOT_READY) {
        st->poisoned = true;
        return;
    }
    if (q == RT_CUDA_ERROR_NOT_READY) {
        if (ss && rt_streams_park(ss, p)) return;
        if (g_nccl_comm_stream_active > 0 && !rt_dist_sync_comm_streams(st, true, false, NULL, NULL, 0)) return;
        if (ss && !rt_streams_wait_comm(st, false)) return;
    }
    if (!rt_streams_sync_local(st)) return;
    rt_streams_free_parked(st);
    st->cu.cuMemFree_v2(p);
}

static void rt_cuda_streams_shutdown(RtState *st) {
    if (!st || !st->streams_state) return;
    RtCudaStreamsState *ss = st->streams_state;
    bool cap_blk = st->cu.is_capturing || st->cu.capture_stuck, unbind_failed = false;
    if (st->cu.loaded && ss->default_stream) {
        rt_select_stream(st, ss->default_stream);
        unbind_failed = st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2 &&
                        rt_cublas_set_stream(st, st->cu.stream) != CUBLAS_STATUS_SUCCESS;
    }
    /* Drain before collect clears the registry, or retain both DMA endpoints. */
    bool drained = rt_can_drain(st) && rt_streams_drain_all(st, true);
    if (!drained && st->cu.loaded && !cap_blk) st->poisoned = true;
    if (unbind_failed) rt_cublas_shutdown(st);
    int64_t shdr[8] = {0};
    uint64_t sbuf[224];
    (void)w8b_stm_shutdown_collect(STM_RW(*ss), st->cu.loaded, cap_blk, STM_RW(shdr), STM_RW(sbuf));
    for (int64_t i = 0; i < shdr[0]; ++i) {
        CUstream s = (CUstream)(uintptr_t)sbuf[i];
        rt_cuda_destroy_stream_safe(st, &s);
    }
    for (int64_t i = 0; i < shdr[1]; ++i) {
        CUevent e = (CUevent)(uintptr_t)sbuf[35 + i];
        rt_cuda_destroy_event_safe(st, &e);
    }
    for (int64_t i = 0; i < shdr[4]; ++i) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)sbuf[174 + i]);
    if (drained) {
        if (st->cu.cuMemFree_v2) for (int64_t i = 0; i < shdr[2]; ++i) (void)st->cu.cuMemFree_v2((CUdeviceptr)sbuf[140 + i]);
        if (ss->cuMemFreeHost) for (int64_t i = 0; i < shdr[3]; ++i) (void)ss->cuMemFreeHost((void *)(uintptr_t)sbuf[158 + i]);
        if (shdr[6] && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload((CUmodule)(uintptr_t)shdr[6]);
    }
    /* Pageable staging is never an async source. */
    for (int64_t i = 0; i < shdr[5]; ++i) free((void *)(uintptr_t)sbuf[192 + i]);
    free(ss->parked);
    free(ss);
    st->streams_state = NULL;
}

static bool rt_streams_ensure_bucket_ptx(RtState *st, RtCudaStreamsState *ss, STM_ERROR) {
    if (ss->bucket_mod) return true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    return rt_dist_errf(STM_ERR, "ERR_NO_CUDA", "bucket pack/unpack: built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_STREAMS_BUCKET_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) return STM_CUDA("failed to load bucket pack/unpack PTX module: %d", r);
    static const char *const nm[8] = {"alien_bucket_pack_u64",   "alien_bucket_unpack_u64", "alien_bucket_pack_u32",
                                      "alien_bucket_unpack_u32", "alien_bucket_pack_u16",   "alien_bucket_unpack_u16",
                                      "alien_bucket_pack_u8",    "alien_bucket_unpack_u8"};
    CUfunction *fns[8] = {&ss->fn_pack_u64, &ss->fn_unpack_u64, &ss->fn_pack_u32, &ss->fn_unpack_u32,
                          &ss->fn_pack_u16, &ss->fn_unpack_u16, &ss->fn_pack_u8,  &ss->fn_unpack_u8};
    for (int i = 0; i < 8; ++i)
        if (st->cu.cuModuleGetFunction(fns[i], mod, nm[i]) != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(mod);
            return STM_CUDA("failed to resolve bucket pack/unpack PTX entrypoints");
        }
    ss->bucket_mod = mod;
    return true;
#endif
}

static bool rt_streams_ensure_meta_ring(RtState *st, RtCudaStreamsState *ss, STM_ERROR) {
    if (ss->meta_ready) return true;
    const size_t slot_bytes = (size_t)(3 * RT_MAX_BUCKET_TENSORS + 1) * sizeof(uint64_t);
    for (int i = 0; i < RT_BUCKET_RING; ++i) {
        if (ss->pinned_meta[i]) continue;
        void *hp = NULL;
        bool is_pinned = ss->cuMemHostAlloc && ss->cuMemFreeHost &&
                         ss->cuMemHostAlloc(&hp, slot_bytes, 0) == CUDA_SUCCESS && hp != NULL;
        if (!is_pinned && !(hp = malloc(slot_bytes)))
            return rt_dist_errf(STM_ERR, "ERR_OOM", "failed to alloc bucket host metadata");
        CUdeviceptr dp = 0;
        CUevent ev = NULL;
        bool dp_ok = st->cu.cuMemAlloc_v2(&dp, slot_bytes) == CUDA_SUCCESS && dp != 0;
        bool ev_ok = dp_ok && (st->cu.cuEventCreate(&ev, 0x2u) == CUDA_SUCCESS || st->cu.cuEventCreate(&ev, 0) == CUDA_SUCCESS);
        if (!ev_ok) {
            if (dp) (void)st->cu.cuMemFree_v2(dp);
            if (is_pinned) (void)ss->cuMemFreeHost(hp);
            else free(hp);
            return rt_dist_errf(STM_ERR, dp_ok ? "ERR_CUDA" : "ERR_OOM",
                                dp_ok ? "failed to create bucket ring event" : "failed to alloc bucket device metadata");
        }
        ss->pinned_meta[i] = hp;
        ss->meta_is_pinned[i] = is_pinned;
        ss->dev_meta[i] = dp;
        ss->meta_ev[i] = ev;
        ss->meta_in_flight[i] = false;
    }
    ss->meta_ring_idx = 0;
    ss->meta_ready = true;
    return true;
}

static bool rt_streams_ensure_flat_buf(RtState *st, RtCudaStreamsState *ss, size_t need_bytes, STM_ERROR) {
    if (need_bytes <= ss->flat_cap_bytes && ss->flat_buf) return true;
    if (ss->flat_buf) {
        if (!rt_streams_sync_handle(st, ss->comm_stream, STM_ERR)) return false;
        (void)st->cu.cuMemFree_v2(ss->flat_buf);
        ss->flat_buf = 0;
        ss->flat_cap_bytes = 0;
    }
    size_t alloc_sz = rt_cuda_align_alloc(need_bytes);
    CUdeviceptr dp = 0;
    CUresult r = st->cu.cuMemAlloc_v2(&dp, alloc_sz);
    if (r != CUDA_SUCCESS || !dp) return rt_dist_errf(STM_ERR, "ERR_OOM", "failed to alloc %zu bytes for NCCL bucket staging buffer (err=%d)", alloc_sz, r);
    ss->flat_buf = dp;
    ss->flat_cap_bytes = alloc_sz;
    return true;
}

static bool rt_streams_parse_nccl_op(const char *s, ncclRedOp_t *out, STM_ERROR) {
    int64_t op = s ? stm_as_parse_nccl_op((const uint8_t *)s, strlen(s)) : -1;
    if (op < 0) return STM_BAD("unsupported async NCCL op: %s", s ? s : "");
    *out = (ncclRedOp_t)op;
    return true;
}

static int64_t rt_stream_state(RtCudaStreamsState *ss, int op, int id, int64_t arg, uint64_t *out) {
    return w8b_stm_coll_state_op(STM_RW(*ss), op, id, arg, STM_RW(*out));
}

static bool rt_streams_check_event_opt(const RtCudaStreamsState *ss, int eid, const char *role, STM_ERROR) {
    uint64_t dummy = 0;
    return !rt_stream_state((RtCudaStreamsState *)ss, 0, eid, 0, &dummy) || STM_BAD("invalid %s event id: %d", role, eid);
}

static bool rt_streams_check_event_pair(RtCudaStreamsState *ss, int wait_eid, int done_eid, STM_ERROR) {
    uint64_t dummy = 0;
    int64_t rc = rt_stream_state(ss, 0, wait_eid, done_eid, &dummy);
    if (rc == -1) return STM_BAD("invalid wait event id: %d", wait_eid);
    if (rc == -2) return STM_BAD("invalid done event id: %d", done_eid);
    return rc == 0;
}

static bool rt_streams_wait_event_on(RtState *st, RtCudaStreamsState *ss, CUstream stream, int wait_eid, STM_ERROR) {
    if (wait_eid == 0) return true;
    if (!ss->cuStreamWaitEvent)
        return st->cu.is_mock || rt_dist_errf(STM_ERR, "ERR_UNSUPPORTED", "cuStreamWaitEvent not available");
    CUresult r = ss->cuStreamWaitEvent(stream, ss->events[wait_eid], 0u);
    return r == CUDA_SUCCESS || rt_dist_errf(STM_ERR, "ERR_CUDA", "cuStreamWaitEvent failed: %d", r);
}

static bool rt_streams_record_event_on(RtState *st, RtCudaStreamsState *ss, CUstream stream, int done_eid, STM_ERROR) {
    rt_track_done(st, stream);
    if (done_eid == 0) return true;
    CUresult r = st->cu.cuEventRecord(ss->events[done_eid], stream);
    if (r != CUDA_SUCCESS) return STM_CUDA("cuEventRecord failed: %d", r);
    ss->event_recorded[done_eid] = true;
    return true;
}

static bool rt_streams_validate_single_coll(RtState *st, int kind, const RtDistGroup *pg, uint64_t in_h, uint64_t out_h,
                                            const char *op_str, int root, RtSlot **out_in, RtSlot **out_out,
                                            ncclDataType_t *out_ndt, ncclRedOp_t *out_nop, RtStmCollPlan *out_pl, STM_ERROR) {
    uint64_t hs[2] = {in_h, out_h};
    uint32_t idx[2] = {0, 0};
    RtStmSlotDesc sd[2];
    rt_stm_resolve_hs(st, hs, 2, idx, sd);
    RtSlot *in = idx[0] ? &st->slots[idx[0]] : NULL, *out = idx[1] ? &st->slots[idx[1]] : NULL;
    ncclDataType_t ndt = ncclFloat32;
    bool dt_ok = in && rt_dtype_to_nccl(in->dtype, &ndt);
    int64_t op_id = op_str ? stm_as_parse_nccl_op((const uint8_t *)op_str, strlen(op_str)) : 0;
    RtStmCollReq rq = {kind, pg->world_size, root, op_id, dt_ok, 0};
    memset(out_pl, 0, sizeof(*out_pl));
    int64_t rc = stm_as_plan_coll(STM_RO(rq), STM_RO(sd), STM_RW(*out_pl));
    if (rc != 0) return rt_dist_errf(STM_ERR, rc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "collective kind %d validation failed (code=%lld)", kind, (long long)rc);
    *out_in = in;
    *out_out = out;
    *out_ndt = ndt;
    *out_nop = (ncclRedOp_t)(op_id >= 0 ? op_id : 0);
    return true;
}

static bool rt_streams_nccl_pg(RtState *st, int pg_id, const char *what, RtCudaStreamsState **out_ss,
                               RtDistGroup **out_pg, STM_ERROR) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, STM_ERR);
    RtDistGroup *pg = ss ? rt_dist_get_group(pg_id, STM_ERR) : NULL;
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded) return STM_BAD("%s requires an active nccl process group", what);
    if (out_ss) *out_ss = ss;
    *out_pg = pg;
    return true;
}

static bool rt_streams_mock_d2d(RtState *st, RtCudaStreamsState *ss, int m, const uint32_t *ne_idx,
                                const uint32_t *idx_pair, bool unpack, STM_ERROR) {
    size_t off = 0;
    for (int i = 0; i < m; ++i) {
        RtSlot *s = &st->slots[idx_pair[ne_idx[i] * 2 + (unpack ? 1 : 0)]];
        CUdeviceptr dst = unpack ? s->dev_ptr : (ss->flat_buf + (CUdeviceptr)off);
        CUdeviceptr src = unpack ? (ss->flat_buf + (CUdeviceptr)off) : s->dev_ptr;
        CUresult r = st->cu.cuMemcpyDtoDAsync_v2 ? st->cu.cuMemcpyDtoDAsync_v2(dst, src, s->nbytes, ss->comm_stream)
                         : (st->cu.cuMemcpyDtoD_v2 ? st->cu.cuMemcpyDtoD_v2(dst, src, s->nbytes) : CUDA_SUCCESS);
        if (r != CUDA_SUCCESS) return STM_CUDA("mock bucket D2D failed: %d", r);
        off += s->nbytes;
    }
    return true;
}

static bool rt_streams_ensure_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, STM_ERROR) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS) return STM_BAD("invalid pg_id %d for comm lane", pg_id);
    CUstream *lane = &ss->lanes[pg_id].stream;
    if (!*lane) {
        if (!rt_comm_open(st, ss, STM_ERR)) return false;
        CUresult r = rt_stm_create(st, ss, ss->prio_greatest, true, lane);
        if (r != CUDA_SUCCESS || !*lane) *lane = ss->comm_stream;
    }
    return true;
}

static inline void rt_streams_lane_mark(RtState *st, RtCudaStreamsState *ss, int pg_id) {
    if (st && !st->cu.is_capturing && ss && (unsigned)pg_id < RT_MAX_DIST_GROUPS &&
        ss->has_comm_stream && ss->lanes[pg_id].stream == ss->comm_stream)
        rt_track_stream(st, &g_dist_groups[pg_id], ss->comm_stream);
}

static inline bool rt_streams_lane_audit(RtState *st, RtCudaStreamsState *ss, RtDistGroup *pg,
                                         const RtFxAuditRec *rec, STM_ERROR) {
    uint32_t every = (rt_fx_enabled(st) && pg->world_size > 1 && g_fx.adbuf && g_fx.vd_host) ? rt_fx_lane_every(pg) : 0u;
    if (every != 0u && (uint32_t)(pg->fx_lane_cnt + 1u) >= every)
        rt_streams_lane_mark(st, ss, pg->pg_id);
    if (rt_fx_audit_async(st, pg, ss->lanes[pg->pg_id].stream, rec, STM_ERR)) return true;
    rt_track_done(st, ss->lanes[pg->pg_id].stream);
    return false;
}

static bool rt_lane_advance(RtCudaStreamsState *ss, int id, char *ec, char *eb, size_t es) {
    uint64_t out;
    return !rt_stream_state(ss, 1, id, 0, &out) || rt_dist_errf(ec, eb, es, "ERR_INTERNAL", "comm lane seq update failed");
}

static bool rt_streams_lane_launch(RtState *st, RtCudaStreamsState *ss, RtDistGroup *pg, int kind,
                                   CUdeviceptr in_p, CUdeviceptr out_p, size_t count, ncclDataType_t ndt,
                                   ncclRedOp_t nop, int root, int wait_eid, int done_eid, bool slice, STM_ERROR) {
    int id = pg->pg_id;
    if (!rt_streams_ensure_lane(st, ss, id, STM_ERR)) return false;
    CUstream lane_s = ss->lanes[id].stream;
    if (!rt_streams_wait_event_on(st, ss, lane_s, wait_eid, STM_ERR) ||
        (!slice && !rt_lane_advance(ss, id, STM_ERR))) return false;
    if (count > 0) {
        rt_streams_lane_mark(st, ss, id);
        if (!rt_dist_nccl_launch_on_stream(pg, kind, (const void *)(uintptr_t)in_p, (void *)(uintptr_t)out_p,
                                           count, ndt, nop, root, lane_s, STM_ERR)) {
            rt_track_done(st, lane_s);
            return false;
        }
    }
    /* DMA slices count successes, not attempted launches. */
    if (slice && !rt_lane_advance(ss, id, STM_ERR)) return false;
    return rt_streams_record_event_on(st, ss, lane_s, done_eid, STM_ERR);
}

static bool rt_streams_nccl_async_op(RtState *st, int kind, int pg_id, uint64_t in_h, uint64_t out_h,
                                     const char *op_str, int root, int wait_eid, int done_eid, STM_ERROR) {
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    RtSlot *in = NULL, *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_nccl_pg(st, pg_id, "async NCCL", &ss, &pg, STM_ERR) ||
        !rt_streams_check_event_pair(ss, wait_eid, done_eid, STM_ERR) ||
        !rt_streams_validate_single_coll(st, kind, pg, in_h, out_h, op_str, root, &in, &out, &ndt, &nop, &pl, STM_ERR))
        return false;
    return rt_streams_lane_launch(st, ss, pg, kind, in->dev_ptr, out->dev_ptr, (size_t)pl.count, ndt, nop, root,
                                  wait_eid, done_eid, false, STM_ERR);
}

/* Host-SHM DMA capture and eager routers (rt_dist_shm_dma.h). */
static int rt_dma_cap_coll(RtState *st, RtDistGroup *pg, int kind, const RtSlot *in, RtSlot *out, int op_code,
                           CUstream stream, STM_ERROR);
static int rt_dma_cap_ar_rmsnorm(RtState *st, RtDistGroup *pg, const RtSlot *in, const RtSlot *res,
                                 const RtSlot *weight, RtSlot *out, uint64_t rows, uint64_t cols, float eps,
                                 CUstream stream, STM_ERROR);
static bool rt_dma_rmsnorm_group_ready(RtState *st, RtDistGroup *pg);
static bool rt_dma_cap_launch_rmsnorm_fb(RtState *st, int pg_id, const char *ar_path, CUdeviceptr in_ptr,
                                         CUdeviceptr res_ptr, CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t rows,
                                         uint64_t cols, float eps, CUstream stream);

/* Capture-safe single-tensor collective on active stream st->cu.stream (eager or CUDA Graph capture).
 * kind: 1 = ALLREDUCE (auto P2P fast path + Host-SHM DMA + NCCL fallback), 2 = ALLGATHER, 3 = REDUCESCATTER. */
static bool rt_streams_nccl_capture_op(RtState *st, int kind, int pg_id, uint64_t in_h, uint64_t out_h,
                                       const char *op_str, char *payload, size_t payload_sz, STM_ERROR) {
    RtDistGroup *pg = NULL;
    if (!rt_streams_nccl_pg(st, pg_id, "capture collective", NULL, &pg, STM_ERR)) return false;
    RtSlot *in = NULL, *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_validate_single_coll(st, kind, pg, in_h, out_h, op_str, 0, &in, &out, &ndt, &nop, &pl, STM_ERR))
        return false;
    CUstream stream = st->cu.stream;
    if (pl.count == 0) return snprintf(payload, payload_sz, "noop"), true;
    if (kind == 1 && pl.p2p_op >= 0 && rt_p2p_ar_eligible(pg, in, (int)pl.p2p_op)) {
        if (!rt_p2p_ar_launch_on_stream(st, pg, in, out, (int)pl.p2p_op, stream, STM_ERR)) return false;
        return snprintf(payload, payload_sz, "p2p"), true;
    }
    int dma_rc = rt_dma_cap_coll(st, pg, kind, in, out, (int)pl.p2p_op, stream, STM_ERR);
    if (dma_rc < 0) return false;
    if (dma_rc > 0) return snprintf(payload, payload_sz, "shm_dma"), true;
    const void *sb = (const void *)(uintptr_t)in->dev_ptr;
    void *rb = (void *)(uintptr_t)out->dev_ptr;
    if (!rt_nccl_before_launch(st, pg, STM_ERR)) return false;
    ncclResult_t nr = (kind == 1) ? g_nccl.ncclAllReduce(sb, rb, (size_t)pl.count, ndt, nop, pg->nccl_comm, stream)
                    : ((kind == 2) ? g_nccl.ncclAllGather(sb, rb, (size_t)pl.count, ndt, pg->nccl_comm, stream)
                                   : g_nccl.ncclReduceScatter(sb, rb, (size_t)pl.count, ndt, nop, pg->nccl_comm, stream));
    rt_track_done(st, stream);
    if (nr != ncclSuccess) {
        if (!st->cu.is_capturing) rt_nccl_abort_comm(pg);
        return rt_dist_errf(STM_ERR, "ERR_DIST_NCCL", "capture NCCL op %d failed: %d", kind, (int)nr);
    }
    return snprintf(payload, payload_sz, "nccl"), true;
}

/* Capture-safe AllReduce sum, optional residual and BF16 RMSNorm on the active stream: one zero-copy
 * SHM kernel when eligible, else AllReduce then RMSNorm. */
static bool rt_streams_nccl_ar_rmsnorm_capture(RtState *st, int pg_id, uint64_t in_h, uint64_t res_h, uint64_t w_h,
                                               uint64_t out_h, uint64_t rows, uint64_t cols, float eps, char *payload,
                                               size_t payload_sz, STM_ERROR) {
    RtDistGroup *pg = NULL;
    if (!rt_streams_nccl_pg(st, pg_id, "NCCL_ALLREDUCE_RMSNORM_CAPTURE", NULL, &pg, STM_ERR)) return false;
    uint64_t hs[4] = {in_h, res_h, w_h, out_h};
    uint32_t idx[4] = {0, 0, 0, 0};
    RtStmSlotDesc sd[4];
    rt_stm_resolve_hs(st, hs, 4, idx, sd);
    RtSlot *in = idx[0] ? &st->slots[idx[0]] : NULL, *res = idx[1] ? &st->slots[idx[1]] : NULL;
    RtSlot *w = idx[2] ? &st->slots[idx[2]] : NULL, *out = idx[3] ? &st->slots[idx[3]] : NULL;
    RtStmRmsReq rq = {(int64_t)rows, (int64_t)cols, (isfinite(eps) && eps >= 0.0f) ? 1 : 0, res_h ? 1 : 0, 0};
    int64_t res_ov = 0;
    int64_t vrc = stm_as_plan_ar_rmsnorm(STM_RO(rq), STM_RO(sd), (uint8_t *)&res_ov, 8);
    if (vrc != 0) return rt_dist_errf(STM_ERR, vrc == -3 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE invalid args/shape/alignment/alias (code=%lld)", (long long)vrc);
    CUstream stream = st->cu.stream;
    int rc = rt_dma_cap_ar_rmsnorm(st, pg, in, res, w, out, rows, cols, eps, stream, STM_ERR);
    if (rc < 0) return false;
    if (rc > 0) return snprintf(payload, payload_sz, "shm_dma_fused"), true;
    if (res && res_ov) return rt_dist_errf(STM_ERR, "ERR_INVALID_ARG",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE fallback cannot alias residual and out");
    if (!rt_dma_rmsnorm_group_ready(st, pg)) return rt_dist_errf(STM_ERR, "ERR_NO_CUDA",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE fallback RMSNorm module unavailable");
    char ar_path[32];
    if (!rt_streams_nccl_capture_op(st, 1, pg_id, in_h, out_h, "sum", ar_path, sizeof(ar_path), STM_ERR)) return false;
    /* RMSNorm reads the DMA sequence or P2P generation after the reduction's fence. */
    if (!strcmp(ar_path, "shm_dma") || !strcmp(ar_path, "p2p")) rt_nccl_track_fallback(st, pg);
    bool ok = rt_dma_cap_launch_rmsnorm_fb(st, pg_id, ar_path, out->dev_ptr, res ? res->dev_ptr : 0u, w->dev_ptr,
                                           out->dev_ptr, rows, cols, eps, stream);
    rt_track_done(st, stream);
    if (!ok) return STM_CUDA("NCCL_ALLREDUCE_RMSNORM_CAPTURE fallback RMSNorm launch failed");
    return snprintf(payload, payload_sz, "fallback_%s", ar_path), true;
}

static bool rt_streams_bucket_count_ok(int n, STM_ERROR) {
    return (n >= 1 && n <= RT_MAX_BUCKET_TENSORS) || STM_BAD("bucket tensor count %d out of range 1..%d", n, RT_MAX_BUCKET_TENSORS);
}

static bool rt_streams_parse_handle_list(char **toks, int ntoks, int start_idx, int n, bool csv_single,
                                         uint64_t *out_h, STM_ERROR) {
    if (!rt_streams_bucket_count_ok(n, STM_ERR)) return false;
    size_t bytes = n * sizeof(*out_h);
    if (csv_single) {
        if (start_idx >= ntoks) return rt_dist_errf(STM_ERR, "ERR_PARSE", "missing bucket handle CSV");
        const char *p = toks[start_idx];
        if (stm_as_parse_csv_u64((const uint8_t *)p, strlen(p), n, (uint8_t *)out_h, bytes) != 0)
            return rt_dist_errf(STM_ERR, "ERR_PARSE", "invalid bucket handle CSV");
        return true;
    }
    if (start_idx + n > ntoks) return rt_dist_errf(STM_ERR, "ERR_PARSE", "too few handles for bucket count %d", n);
    uint8_t tbuf[RT_MAX_BUCKET_TENSORS * 24];
    W8bTokSpan spans[RT_MAX_BUCKET_TENSORS];
    uint32_t pos = rt_stm_pack_toks(toks, start_idx, n, 23u, false, tbuf, spans);
    int64_t prc = w8b_stm_parse_flat_u64s(tbuf, pos, (const uint8_t *)spans, n * sizeof(*spans), n, (uint8_t *)out_h, bytes);
    if (prc != 0) return rt_dist_errf(STM_ERR, "ERR_PARSE", "bad handle token at bucket index %lld", (long long)(-prc - 1));
    return true;
}

static bool rt_streams_launch_bucket_k(RtState *st, RtCudaStreamsState *ss, CUfunction fn, unsigned gx,
                                       CUdeviceptr flat_p, CUdeviceptr dev_ptrs, CUdeviceptr dev_offs, int32_t m32,
                                       uint64_t total_words, const char *what, char *ec, char *eb, size_t es) {
    void *p[5] = {&flat_p, &dev_ptrs, &dev_offs, &m32, &total_words};
    CUresult lr = st->cu.cuLaunchKernel(fn, gx, 1u, 1u, 256u, 1u, 1u, 0, ss->comm_stream, p, NULL);
    if (lr != CUDA_SUCCESS) return rt_dist_errf(ec, eb, es, "ERR_CUDA", "bucket %s PTX launch failed: %d", what, lr);
    st->cuda_launches++;
    return true;
}

static bool rt_streams_bucket_allreduce_async(RtState *st, RtCudaStreamsState *ss, RtDistGroup *pg, ncclRedOp_t nop,
                                              int wait_eid, int done_eid, int n, const uint32_t *idx_pair,
                                              const RtStmSlotDesc *pairs, STM_ERROR) {
    RtStmArScratch scratch;
    RtStmBucketPlan bp = {0};
    int64_t brc = stm_as_plan_bucket_ar((const uint8_t *)pairs, n * 2 * sizeof(*pairs), STM_RW(scratch), STM_RW(bp));
    if (brc != 0) return rt_dist_errf(STM_ERR, brc == -1 ? "ERR_STALE_HANDLE" : (brc == -6 ? "ERR_OOM" : "ERR_INVALID_ARG"),
                            "bucket allreduce validation failed (code=%lld idx=%lld)", (long long)brc, (long long)bp.err_idx);
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl((RtDtype)bp.bucket_dt, &ndt)) return STM_BAD("unsupported NCCL dtype for bucket allreduce");
    if (!rt_comm_open(st, ss, STM_ERR) || !rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, STM_ERR)) return false;
    int m = (int)bp.m;
    const uint32_t *ne_idx = scratch.ne_idx;
    if (m == 0) return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, STM_ERR);
    if (m == 1) {
        int i0 = (int)ne_idx[0];
        rt_track_stream(st, pg, ss->comm_stream);
        if (!rt_dist_nccl_launch_on_stream(pg, 1, (const void *)(uintptr_t)st->slots[idx_pair[i0 * 2]].dev_ptr,
                                           (void *)(uintptr_t)st->slots[idx_pair[i0 * 2 + 1]].dev_ptr,
                                           (size_t)bp.total_numel, ndt, nop, 0, ss->comm_stream, STM_ERR))
            return false;
        return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, STM_ERR);
    }
    if (!rt_streams_ensure_flat_buf(st, ss, (size_t)bp.total_bytes, STM_ERR)) return false;
    void *flat_ptr = (void *)(uintptr_t)ss->flat_buf;
    if (!st->cu.is_mock) {
        if (!rt_streams_ensure_bucket_ptx(st, ss, STM_ERR) || !rt_streams_ensure_meta_ring(st, ss, STM_ERR)) return false;
        /* A blocked retry must not consume a slot. Pageable uploads also need an idle comm stream. */
        bool async_meta = st->cu.cuMemcpyHtoDAsync_v2 && ss->meta_is_pinned[ss->meta_ring_idx];
        if (ss->meta_needs_drain || !async_meta) {
            if (!rt_streams_wait_comm(st, false)) return rt_dist_errf(STM_ERR, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "cannot drain comm stream before bucket metadata upload");
            ss->meta_needs_drain = false;
        }
        uint64_t info[3 + RT_MAX_BUCKET_TENSORS * 3];
        int64_t rio[5] = {async_meta, n, 0, 0, 0};
        if (w8b_stm_bucket_ring_prep(STM_RW(*ss), STM_RO(st->slots), (const uint8_t *)idx_pair, n * 8,
                                     (const uint8_t *)ne_idx, m * 4, STM_RO(bp), STM_RW(rio), STM_RW(info)) != 0)
            return rt_dist_errf(STM_ERR, "ERR_INTERNAL", "bucket metadata ring prep failed");
        int ridx = (int)rio[2];
        if (rio[3] & 2) {
            CUresult sr = st->cu.cuEventSynchronize(ss->meta_ev[ridx]);
            if (sr != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(STM_ERR, "ERR_SESSION_POISONED", "bucket ring event sync failed: %d", sr);
            }
            ss->meta_in_flight[ridx] = false;
        }
        RtStmMetaPlan mp = {0};
        const size_t slot_bytes = (size_t)(3 * RT_MAX_BUCKET_TENSORS + 1) * sizeof(uint64_t);
        if (stm_as_pack_bucket_meta((const uint8_t *)info, rio[4], (uint8_t *)ss->pinned_meta[ridx],
                                    (int64_t)slot_bytes, STM_RW(mp)) != 0)
            return rt_dist_errf(STM_ERR, "ERR_INTERNAL", "bucket metadata pack failed");
        CUfunction pack_fns[4] = {ss->fn_pack_u8, ss->fn_pack_u16, ss->fn_pack_u32, ss->fn_pack_u64};
        CUfunction unpk_fns[4] = {ss->fn_unpack_u8, ss->fn_unpack_u16, ss->fn_unpack_u32, ss->fn_unpack_u64};
        CUresult hr = async_meta
                          ? st->cu.cuMemcpyHtoDAsync_v2(ss->dev_meta[ridx], ss->pinned_meta[ridx], (size_t)mp.meta_bytes, ss->comm_stream)
                          : st->cu.cuMemcpyHtoD_v2(ss->dev_meta[ridx], ss->pinned_meta[ridx], (size_t)mp.meta_bytes);
        if (hr != CUDA_SUCCESS) return STM_CUDA("bucket metadata HtoD failed: %d", hr);
        if (async_meta) {
            CUresult er = st->cu.cuEventRecord(ss->meta_ev[ridx], ss->comm_stream);
            if (er != CUDA_SUCCESS) {
                ss->meta_needs_drain = !rt_streams_wait_comm(st, false);
                return rt_dist_errf(STM_ERR, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "bucket metadata event record failed: %d", er);
            }
            ss->meta_in_flight[ridx] = true;
        } else {
            CUresult sr = st->cu.cuStreamSynchronize(NULL);
            if (sr != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(STM_ERR, "ERR_SESSION_POISONED", "bucket metadata HtoD sync failed: %d", sr);
            }
            st->cuda_syncs++;
        }
        int32_t m32 = (int32_t)m;
        uint64_t tw = (uint64_t)mp.total_words;
        CUdeviceptr fp = ss->flat_buf, ds = ss->dev_meta[ridx], dd = ds + (CUdeviceptr)mp.dev_dst_off, dof = ds + (CUdeviceptr)mp.dev_offs_off;
        rt_track_stream(st, pg, ss->comm_stream);
        if (!rt_streams_launch_bucket_k(st, ss, pack_fns[mp.word_shift], (unsigned)mp.gx, fp, ds, dof, m32, tw, "pack", STM_ERR) ||
            !rt_dist_nccl_launch_on_stream(pg, 1, flat_ptr, flat_ptr, (size_t)bp.total_numel, ndt, nop, 0, ss->comm_stream, STM_ERR) ||
            !rt_streams_launch_bucket_k(st, ss, unpk_fns[mp.word_shift], (unsigned)mp.gx, fp, dd, dof, m32, tw, "unpack", STM_ERR))
            return false;
    } else {
        rt_track_stream(st, pg, ss->comm_stream);
        if (!rt_streams_mock_d2d(st, ss, m, ne_idx, idx_pair, false, STM_ERR) ||
            !rt_dist_nccl_launch_on_stream(pg, 1, flat_ptr, flat_ptr, (size_t)bp.total_numel, ndt, nop, 0, ss->comm_stream, STM_ERR) ||
            !rt_streams_mock_d2d(st, ss, m, ne_idx, idx_pair, true, STM_ERR))
            return false;
    }
    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, STM_ERR);
}

static bool rt_streams_bucket_async(RtState *st, int kind, int pg_id, const char *op_str, int wait_eid,
                                    int done_eid, int n, const uint64_t *hs, bool two, STM_ERROR) {
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    ncclRedOp_t nop = ncclSum;
    const char *what = kind == 1 ? "bucket allreduce" : "bucket FSDP collective";
    if (!rt_streams_nccl_pg(st, pg_id, what, &ss, &pg, STM_ERR) ||
        (kind != 2 && !rt_streams_parse_nccl_op(op_str, &nop, STM_ERR)) ||
        !rt_streams_check_event_pair(ss, wait_eid, done_eid, STM_ERR) || !rt_streams_bucket_count_ok(n, STM_ERR))
        return false;
    uint32_t idx_pair[RT_MAX_BUCKET_TENSORS * 2];
    RtStmSlotDesc pairs[RT_MAX_BUCKET_TENSORS * 2];
    uint64_t hpair[RT_MAX_BUCKET_TENSORS * 2];
    int nh = (int)stm_as_plan_coll(STM_REQ(STM_PAIRS, n), (const uint8_t *)hs, n * (two ? 16 : 8), STM_RW(hpair));
    if (nh < 0) return rt_dist_errf(STM_ERR, "ERR_INTERNAL", "invalid bucket handle pairs");
    rt_stm_resolve_hs(st, hpair, nh, idx_pair, pairs);
    if (kind == 1) return rt_streams_bucket_allreduce_async(st, ss, pg, nop, wait_eid, done_eid, n, idx_pair, pairs, STM_ERR);

    /* Grouped zero-copy AllGather (kind=2) or ReduceScatter (kind=3) on comm_stream. */
    ncclDataType_t ndts[RT_MAX_BUCKET_TENSORS];
    for (int i = 0; i < n; ++i)
        if (idx_pair[i * 2] && !rt_dtype_to_nccl(st->slots[idx_pair[i * 2]].dtype, &ndts[i]))
            return STM_BAD("unsupported NCCL dtype in FSDP bucket at index %d", i);
    RtStmFsdpScratch scratch;
    RtStmBucketPlan bp = {.bucket_dt = kind, .total_numel = pg->world_size};
    int64_t brc = stm_as_plan_bucket_fsdp((const uint8_t *)pairs, n * 2 * sizeof(*pairs), STM_RW(scratch), STM_RW(bp));
    if (brc != 0) return rt_dist_errf(STM_ERR, brc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "FSDP bucket validation failed (code=%lld idx=%lld)", (long long)brc, (long long)bp.err_idx);
    if (!rt_comm_open(st, ss, STM_ERR) || !rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, STM_ERR)) return false;
    int m = (int)bp.m;
    if (m == 0) return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, STM_ERR);
    rt_track_stream(st, pg, ss->comm_stream);
    bool use_group = (m > 1 && g_nccl.ncclGroupStart && g_nccl.ncclGroupEnd);
    ncclResult_t nr = use_group ? g_nccl.ncclGroupStart() : ncclSuccess;
    if (nr == ncclSuccess) {
        ncclResult_t ferr = ncclSuccess;
        for (int i = 0; i < m && ferr == ncclSuccess; ++i) {
            int k = (int)scratch.ne_idx[i];
            const void *sb = (const void *)(uintptr_t)st->slots[idx_pair[k * 2]].dev_ptr;
            void *rb = (void *)(uintptr_t)st->slots[idx_pair[k * 2 + 1]].dev_ptr;
            ferr = (kind == 2)
                       ? g_nccl.ncclAllGather(sb, rb, (size_t)scratch.counts[i], ndts[k], pg->nccl_comm, ss->comm_stream)
                       : g_nccl.ncclReduceScatter(sb, rb, (size_t)scratch.counts[i], ndts[k], nop, pg->nccl_comm, ss->comm_stream);
        }
        ncclResult_t eerr = use_group ? g_nccl.ncclGroupEnd() : ncclSuccess;
        nr = (ferr != ncclSuccess) ? ferr : eerr;
    }
    if (nr != ncclSuccess) {
        rt_nccl_abort_comm(pg);
        return rt_dist_errf(STM_ERR, "ERR_DIST_NCCL", "grouped FSDP async NCCL op %d failed: %d", kind, (int)nr);
    }
    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, STM_ERR);
}

static bool rt_dma_sync_all(RtState *st);

#define STM_FAIL(...) (rt_dist_errf(STM_ERR, __VA_ARGS__), -1)

static int rt_stm_pool_rpc(RtState *st, int vid, int a0, int a1, char *payload, size_t payload_sz, STM_ERROR) {
    uint64_t out_h64 = 0;
    RtCudaStreamsState *ss = vid >= 2 && vid <= 4 ? rt_streams_pool(st, STM_ERR) : rt_streams_ensure(st, STM_ERR);
    if (!ss) return -1;
    switch ((int)vid) {
    case 1: { /* STREAM_CREATE */
        int sid = (int)stm_as_find_free_slot((const uint8_t *)ss->stream_used, RT_MAX_STREAMS, 1, RT_MAX_STREAMS);
        if (sid < 0) return STM_FAIL("ERR_OOM", "stream pool full (max %d)", RT_MAX_STREAMS - 1);
        CUstream s = NULL;
        if (!rt_streams_create_raw(st, ss, a0, &s, STM_ERR)) return -1;
        (void)rt_stream_state(ss, 2, sid, (intptr_t)s, &out_h64);
        snprintf(payload, payload_sz, "%d", sid);
        return 1;
    }
    case 2: /* STREAM_SET */
    case 3: { /* STREAM_CAP_SET */
        CUstream target = NULL;
        if (!rt_streams_resolve(st, ss, a0, &target, STM_ERR)) return -1;
        int plan = (int)STM_SCALAR(STM_SET, vid == 3, a0, (intptr_t)target, (intptr_t)ss->default_stream,
                                  (intptr_t)st->cu.cap_origin_stream, st->cu.is_mock, st->has_user_streams);
        if ((plan & 2) && !rt_streams_sync_handle(st, ss->default_stream, STM_ERR)) return -1;
        if (plan & 1) st->has_user_streams = true;
        if (plan & 4) {
            if (!st->cu.cuStreamGetCaptureInfo_v2)
                return STM_FAIL("ERR_UNSUPPORTED", "STREAM_CAP_SET requires cuStreamGetCaptureInfo_v2");
            if (!rt_streams_joined(st, target))
                return STM_FAIL("ERR_INVALID_ARG", "STREAM_CAP_SET: stream is not joined to active CUDA Graph capture");
        }
        CUstream old = st->cu.stream;
        if (!rt_streams_set_cublas(st, target, STM_ERR)) return -1;
        rt_select_stream(st, target);
        if (vid == 2) {
            rt_track_detach(st, old);
            if (st->poisoned) return STM_FAIL("ERR_SESSION_POISONED", "caller DMA drain failed");
        }
        if (plan & 8) ss->active_sid = a0;
        if (plan & 16)
            (void)stm_as_cap_dag_op(STM_RW(ss->dag), 1, 0, rt_streams_cap_slot(ss, target),
                                    target == st->cu.cap_origin_stream);
        return 1;
    }
    case 4: /* STREAM_GET */
        snprintf(payload, payload_sz, "%d", ss->active_sid);
        return 1;
    case 5: { /* STREAM_SYNC */
        if (a0 == -1 && !ss->has_comm_stream) return 1;
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, a0, &s, STM_ERR) || !rt_streams_sync_handle(st, s, STM_ERR)) return -1;
        rt_streams_on_sync(st, s);
        if (!rt_p2p_ar_check_poison(st, STM_ERR) || !rt_dma_cap_check_poison(st, -1, STM_ERR)) return -1;
        if (a0 == 0 && !rt_dma_sync_all(st))
            return STM_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "STREAM_SYNC: SHM DMA channel fault or CUDA stream error");
        return 1;
    }
    case 6: { /* STREAM_FREE */
        if (a0 < 1 || a0 >= RT_MAX_STREAMS || !ss->stream_used[a0])
            return STM_FAIL("ERR_INVALID_ARG", "invalid or non-freeable stream id: %d", a0);
        CUstream ds = ss->streams[a0];
        if (!rt_streams_sync_handle(st, ds, STM_ERR)) return -1;
        if (st->cu.stream == ds) {
            if (!rt_streams_set_cublas(st, ss->default_stream, STM_ERR)) return -1;
            rt_select_stream(st, ss->default_stream);
            ss->active_sid = 0;
        }
        if (st->dlpack_stream_active && st->dlpack_saved_stream == ds) st->dlpack_saved_stream = ss->default_stream;
        rt_streams_on_sync(st, ds);
        rt_cublaslt_on_stream_free(st, ds);
        if (st->cu.fp8_lt_on_stream_free) st->cu.fp8_lt_on_stream_free(st, ds);
        CUresult pa_r = st->cu.paged_attn ? rt_cuda_paged_attn_on_stream_free(st, ds) : CUDA_SUCCESS;
        CUresult kv_r = st->cu.kv_quant ? rt_cuda_kv_quant_on_stream_free(st, ds) : CUDA_SUCCESS;
        CUresult dr = st->cu.cuStreamDestroy_v2(ds);
        (void)rt_stream_state(ss, 3, a0, 0, &out_h64);
        if (dr != CUDA_SUCCESS) return STM_FAIL("ERR_CUDA", "cuStreamDestroy_v2 failed: %d", dr);
        if (pa_r != CUDA_SUCCESS || kv_r != CUDA_SUCCESS)
            return STM_FAIL("ERR_CUDA", "stream workspace cuMemFree_v2 failed: %d", pa_r != CUDA_SUCCESS ? pa_r : kv_r);
        return 1;
    }
    case 7: { /* EVENT_CREATE */
        int eid = (int)stm_as_find_free_slot((const uint8_t *)ss->event_used, RT_MAX_EVENTS, 1, RT_MAX_EVENTS);
        if (eid < 0) return STM_FAIL("ERR_OOM", "event pool full (max %d)", RT_MAX_EVENTS - 1);
        CUevent ev = NULL;
        CUresult r = st->cu.cuEventCreate(&ev, (unsigned int)a0);
        if (r != CUDA_SUCCESS || !ev) return STM_FAIL("ERR_CUDA", "cuEventCreate failed: %d", r);
        (void)rt_stream_state(ss, 4, eid, (intptr_t)ev, &out_h64);
        snprintf(payload, payload_sz, "%d", eid);
        return 1;
    }
    case 8: /* EVENT_RECORD */
    case 9: { /* STREAM_WAIT_EVENT */
        bool record = vid == 8;
        int eid = record ? a0 : a1;
        if (eid < 1 || rt_stream_state(ss, 0, eid, 0, &out_h64)) return STM_FAIL("ERR_INVALID_ARG", "invalid event id: %d", eid);
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, record ? a1 : a0, &s, STM_ERR)) return -1;
        if (!(record ? rt_streams_record_event_on(st, ss, s, eid, STM_ERR)
                     : rt_streams_wait_event_on(st, ss, s, eid, STM_ERR))) return -1;
        if (st->cu.is_capturing)
            (void)stm_as_cap_dag_op(STM_RW(ss->dag), record ? 2 : 3, eid,
                                    rt_streams_cap_slot(ss, s), !record && s == st->cu.cap_origin_stream);
        return 1;
    }
    case 10: /* EVENT_SYNC */
    case 11: { /* EVENT_ELAPSED_MS */
        if (vid == 10 && (a0 < 1 || rt_stream_state(ss, 0, a0, 0, &out_h64)))
            return STM_FAIL("ERR_INVALID_ARG", "invalid event id: %d", a0);
        if (vid == 11 && rt_stream_state(ss, 6, a0, a1, &out_h64))
            return STM_FAIL("ERR_INVALID_ARG", "invalid or unrecorded event ids: %d %d", a0, a1);
        if (vid == 11 && !st->cu.cuEventElapsedTime) return STM_FAIL("ERR_UNSUPPORTED", "cuEventElapsedTime not available");
        CUresult sr = st->cu.cuEventSynchronize(ss->events[vid == 10 ? a0 : a1]);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = true;
            return STM_FAIL("ERR_SESSION_POISONED", "cuEventSynchronize failed: %d", sr);
        }
        if (vid == 10) return rt_dma_cap_check_poison(st, -1, STM_ERR) ? 1 : -1;
        float ms = 0.0f;
        CUresult er = st->cu.cuEventElapsedTime(&ms, ss->events[a0], ss->events[a1]);
        if (er != CUDA_SUCCESS) return STM_FAIL("ERR_CUDA", "cuEventElapsedTime failed: %d", er);
        snprintf(payload, payload_sz, "%.6f", (double)ms);
        return 1;
    }
    case 12: { /* EVENT_FREE */
        if (rt_stream_state(ss, 5, a0, 0, &out_h64) != 0) return STM_FAIL("ERR_INVALID_ARG", "invalid event id: %d", a0);
        CUresult dr = st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)out_h64);
        if (dr != CUDA_SUCCESS) return STM_FAIL("ERR_CUDA", "cuEventDestroy_v2 failed: %d", dr);
        return 1;
    }
    default: return 0;
    }
}

RT_NOINLINE static int rt_cuda_streams_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                    char *payload, size_t payload_sz, STM_ERROR) {
    payload[0] = '\0';
    int64_t vid = stm_as_classify_verb((const uint8_t *)verb, strlen(verb), st->cu.is_capturing);
    if (vid == 0) return 0;
    if (vid == -2) return STM_FAIL("ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
    uint8_t tbuf[320];
    W8bTokSpan spans[9];
    int nh = (ntoks > 3) ? ((ntoks - 3 < 9) ? (ntoks - 3) : 9) : 0;
    uint32_t tpos = rt_stm_pack_toks(toks, 3, nh, 32u, true, tbuf, spans);
    int64_t dflags = (st->cu.is_capturing) | (st->cu.aux_forked ? 2 : 0) |
                     ((st->is_cuda && st->cu.loaded) ? 4 : 0) | (st->poisoned ? 8 : 0);
    int64_t parsed[14];
    int64_t prc = w8b_stm_dispatch_parse(vid, ntoks, tbuf, tpos, (const uint8_t *)spans, nh * sizeof(*spans),
                                         dflags, STM_RW(parsed));
    if (prc != 0) {
        const char *ec = prc == -1 ? "ERR_PARSE" : (prc == -4 ? "ERR_NO_CUDA" : (prc == -5 ? "ERR_SESSION_POISONED" : "ERR_INVALID_ARG"));
        return STM_FAIL(ec, "%s invalid arguments or state (code=%lld)", verb, (long long)prc);
    }
    int a0 = (int)parsed[0], a1 = (int)parsed[1], a2 = (int)parsed[2], a3 = (int)parsed[3];
    if (vid <= 12) return rt_stm_pool_rpc(st, (int)vid, a0, a1, payload, payload_sz, STM_ERR);
    uint64_t h0 = (uint64_t)parsed[4], h1 = (uint64_t)parsed[5], h2 = (uint64_t)parsed[6],
             h3 = (uint64_t)parsed[7], h4 = (uint64_t)parsed[8], h5 = (uint64_t)parsed[9];
    RtCudaStreamsState *ss;
    switch ((int)vid) {
    case 13: /* NCCL_COMM_SYNC */
        if (!rt_dma_sync_all(st) || !rt_streams_wait_comm(st, false))
            return STM_FAIL(st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "NCCL_COMM_SYNC failed or timed out");
        ss = st->streams_state;
        if (ss && ss->comm_stream) rt_streams_on_sync(st, ss->comm_stream);
        return 1;
    case 14: case 15: case 16: case 17: { /* Single async collective */
        int kind = (int)vid - 13;
        const char *ops = (vid == 14 || vid == 16) ? toks[6] : NULL;
        return rt_streams_nccl_async_op(st, kind, a0, h0, h1, ops, vid == 17 ? a3 : 0, a1, a2, STM_ERR) ? 1 : -1;
    }
    /* vid: 18=AR_ASYNC(inplace), 19=AR_OUT_ASYNC, 20=AG_ASYNC, 21=RS_ASYNC */
    case 18: case 19: case 20: case 21: {
        bool csv = parsed[10], two = parsed[12], has_op = parsed[13];
        int hdr = (int)parsed[11];
        uint64_t hs[2 * RT_MAX_BUCKET_TENSORS];
        if (!rt_streams_parse_handle_list(toks, ntoks, hdr, a3, csv, hs, STM_ERR)) return -1;
        if (two && !rt_streams_parse_handle_list(toks, ntoks, hdr + (csv ? 1 : a3), a3, csv, hs + a3, STM_ERR)) return -1;
        int kind = vid <= 19 ? 1 : (vid == 20 ? 2 : 3);
        return rt_streams_bucket_async(st, kind, a0, has_op ? toks[4] : NULL, a1, a2, a3, hs, two, STM_ERR) ? 1 : -1;
    }
    case 22: case 23: case 24: /* Capture-safe AR, AG, RS */
        return rt_streams_nccl_capture_op(st, (int)vid - 21, a0, h0, h1,
                                          vid == 23 ? NULL : toks[6], payload, payload_sz, STM_ERR) ? 1 : -1;
    case 25: { /* NCCL_ALLREDUCE_RMSNORM_CAPTURE */
        char *ep = NULL;
        errno = 0;
        double eps_d = strtod(toks[10], &ep);
        if (errno != 0 || ep == toks[10] || !ep || *ep != '\0')
            return STM_FAIL("ERR_PARSE", "NCCL_ALLREDUCE_RMSNORM_CAPTURE invalid eps");
        return rt_streams_nccl_ar_rmsnorm_capture(st, a0, h0, h1, h2, h3, h4, h5, (float)eps_d, payload, payload_sz, STM_ERR) ? 1 : -1;
    }
    default:
        return 0;
    }
}

#undef STM_FAIL

static inline bool rt_streams_is_comm(const RtCudaStreamsState *ss, CUstream s) {
    return ss && s && s == ss->comm_stream;
}

/* A failed lane query also blocks one-shot arena reuse. */
static bool rt_streams_comm_idle(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded) return true;
    if (!st->streams_state && g_nccl_comm_stream_active <= 0) return true;
    rt_nccl_p2p_resolve(st);
    return g_nccl_p2p.cuStreamQuery && rt_comm_probe(st, g_nccl_p2p.cuStreamQuery) == CUDA_SUCCESS;
}
/* Synchronous teardown: no background drain can own pending work. */
static bool rt_streams_comm_wedged(void) { return false; }

static void rt_dg_streams_ensure(RtState *st) {
    (void)rt_streams_ensure(st, NULL, NULL, 0);
}
static void rt_dg_abort_mask(RtState *st, uint32_t mask) {
    (void)st;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
        if ((mask & (1u << i)) && g_dist_groups[i].active && !rt_dist_group_foreign(i))
            rt_nccl_abort_comm(&g_dist_groups[i]);
}
static bool rt_dg_abort_async(RtState *st, uint32_t mask, int gid) {
    (void)st; (void)mask; (void)gid;
    return false;
}
static int rt_dg_drain_wait(RtState *st, int64_t wait_ms) {
    (void)st; (void)wait_ms;
    return 1;
}
static inline bool rt_dg_drain_active(void) { return false; }

static inline void rt_streams_note_group_op(RtState *st, RtCudaStreamsState *ss, int pg_id) {
    (void)st; (void)ss; (void)pg_id;
}

static bool rt_streams_record_done_on_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, int done_eid, STM_ERROR) {
    return rt_streams_record_event_on(st, ss, ss->lanes[pg_id].stream, done_eid, STM_ERR);
}

static inline uint64_t *rt_streams_dep_of_stream(RtCudaStreamsState *ss, CUstream s) {
    (void)ss; (void)s;
    return NULL;
}

static bool rt_streams_wait_bounded(RtState *st, RtCudaStreamsState *ss, CUstream s, CUevent ev,
                                    int pg_id, const char *what, STM_ERROR) {
    (void)what;
    int plan = (int)STM_QUERY(ss, STM_WAIT, pg_id, ev && st->cu.cuEventSynchronize, s != NULL, st->cu.cuStreamSynchronize != NULL);
    if (plan == 1 || plan == 2) {
        CUresult r = plan == 1 ? st->cu.cuEventSynchronize(ev) : st->cu.cuStreamSynchronize(s);
        return r == CUDA_SUCCESS || STM_CUDA("cu%sSynchronize failed: %d", plan == 1 ? "Event" : "Stream", r);
    }
    if (plan == 3) (void)st->cu.cuStreamSynchronize(ss->lanes[pg_id].stream);
    return rt_streams_wait_comm(st, false);
}

static bool rt_streams_teardown_wedged(RtState *st) {
    if (!st || !st->streams_state) return false;
    RtCudaStreamsState *ss = st->streams_state;
    int mask = (int)STM_QUERY(ss, STM_LANES);
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        CUstream s = ss->lanes[i].stream;
        if (mask < 0 || ((mask & (1 << i)) && (!st->cu.cuStreamSynchronize || !st->cu.cuStreamDestroy_v2 ||
            st->cu.cuStreamSynchronize(s) != CUDA_SUCCESS || st->cu.cuStreamDestroy_v2(s) != CUDA_SUCCESS))) {
            st->poisoned = true;
            return true;
        }
        ss->lanes[i] = (RtCommLane){0};
    }
    return false;
}

static bool rt_streams_lane_allreduce_range(RtState *st, int pg_id, CUdeviceptr ptr, size_t count, RtDtype dt,
                                            ncclDataType_t ndt, ncclRedOp_t nop, int wait_eid, int done_eid,
                                            bool join_compute, STM_ERROR) {
    (void)dt;
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    if (!rt_streams_nccl_pg(st, pg_id, "lane allreduce", &ss, &pg, STM_ERR)) return false;
    if (!g_nccl.ncclAllReduce) return STM_BAD("lane allreduce requires an active nccl process group");
    if (!rt_streams_check_event_pair(ss, wait_eid, done_eid, STM_ERR) || !rt_streams_ensure_lane(st, ss, pg_id, STM_ERR))
        return false;
    CUstream lane_s = ss->lanes[pg_id].stream;
    if (join_compute && (!rt_handoff_ready(st, ss, &ss->range_pre_ev, "range_pre_ev", STM_ERR) ||
         !rt_handoff_ready(st, ss, &ss->range_post_ev, "range_post_ev", STM_ERR) ||
         !rt_streams_handoff_ev(st, ss, &ss->range_pre_ev, st->cu.stream, lane_s, "PT_AR_RANGE pre-join",
                                STM_ERR))) return false;
    if (!rt_streams_wait_event_on(st, ss, lane_s, wait_eid, STM_ERR) || !rt_lane_advance(ss, pg_id, STM_ERR)) return false;
    if (count > 0) {
        rt_streams_lane_mark(st, ss, pg_id);
        void *p = (void *)(uintptr_t)ptr;
        ncclResult_t nr = g_nccl.ncclAllReduce(p, p, count, ndt, nop, pg->nccl_comm, lane_s);
        if (nr != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            rt_track_done(st, lane_s);
            return rt_dist_errf(STM_ERR, "ERR_DIST_NCCL", "ncclAllReduce (lane range) failed: %d", (int)nr);
        }
    }
    if (join_compute && !rt_streams_handoff_ev(st, ss, &ss->range_post_ev, lane_s, st->cu.stream,
                                              "PT_AR_RANGE post-join", STM_ERR)) {
        rt_track_done(st, lane_s);
        return false;
    }
    return rt_streams_record_event_on(st, ss, lane_s, done_eid, STM_ERR);
}

#undef STM_SCALAR
#undef STM_QUERY
#undef STM_REQ
#undef STM_CUDA
#undef STM_BAD
#undef STM_USERS
#undef STM_POOL
#undef STM_RO
#undef STM_RW
#undef STM_ERROR
#undef STM_ERR
#endif /* ALIEN_ML_RT_CUDA_STREAMS_H */
