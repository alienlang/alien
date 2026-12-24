#ifndef ALIEN_ML_RT_CUDA_STREAMS_H
#define ALIEN_ML_RT_CUDA_STREAMS_H

#include "rt_common.h"
#include <stddef.h>

/* -------------------------------------------------------------------------
 * Multi-Stream CUDA Concurrency, Cross-Stream Events & Async Bucketed NCCL
 * thin CUDA/NCCL driver shell.
 *
 * Pure-CPU verb classification & capture gating, stream/event pool liveness,
 * capture-stream counting, capture fork/join DAG transitions, priority/timeout
 * parsing, single/capture/AR-RMSNorm collective validation, CSV handle-list
 * parsing, O(M log M) duplicate-output bucket validation, and metadata ring
 * packing live in freestanding Typed Alien-S (ext/ml/kernels/rt_streams_leaves.aln).
 * Pure-Alien PTX overlay (rt_cuda_streams_ptx.h) is emitted by emit_ml_ptx.aln.
 *
 * Safety invariants:
 * - Per-capture side-stream fork/join DAG tracking prevents CUDA error 904
 *   (unjoined side stream) at CGRAPH_END; stray captures on side streams are
 *   ended or fail closed to poison/capture_stuck when status cannot be verified.
 * - S7 capture policy: host syncs on a capturing stream would poison the
 *   session, and eager async NCCL work must never be captured while peers run
 *   eagerly; only explicit NCCL_*_CAPTURE verbs run on the capturing stream.
 * - Parked allocations drain all streams before freeing; a failed sync poisons
 *   (retaining blocks until context teardown) whereas a timeout never poisons.
 * - Bucket metadata ring drains comm_stream before reusing staging buffers so
 *   legacy-stream uploads never race in-flight comm-stream reads.
 * ------------------------------------------------------------------------- */

#define RT_MAX_STREAMS 16
_Static_assert(RT_CG_MAX_CAP_STREAMS >= RT_MAX_STREAMS + 4,
               "RT_CG_MAX_CAP_STREAMS must cover all user streams plus default/comm/aux");
#define RT_MAX_EVENTS 64
#define RT_MAX_BUCKET_TENSORS 512
#define RT_BUCKET_RING 16
#define RT_CU_STREAM_NON_BLOCKING 0x1u

/* Flat C-ABI descriptors pinned to struct-layout definitions in rt_streams_leaves.aln. */
typedef struct {
    int64_t dev_ptr, numel, nbytes, dtype, is_cuda, present;
} RtStmSlotDesc;
typedef struct {
    int64_t target, cur, dlpack_active, dlpack_saved, aux, aux_saved, cap_origin, default_s, comm_s;
} RtStmLiveHdr;
typedef struct {
    int64_t has_ss, cur, aux, default_s, comm_s;
} RtStmCapCntHdr;
typedef struct {
    int64_t kind, world, root, op_id, nccl_dt_ok, pad;
} RtStmCollReq;
typedef struct {
    int64_t count, p2p_op, err_code, pad;
} RtStmCollPlan;
typedef struct {
    int64_t rows, cols, eps_ok, has_res, pad;
} RtStmRmsReq;
typedef struct {
    int64_t m, bucket_dt, total_numel, total_bytes, all_inplace, align_mask, err_code, err_idx;
} RtStmBucketPlan;
typedef struct {
    int64_t word_shift, dev_dst_off, dev_offs_off, meta_bytes, total_words, gx;
} RtStmMetaPlan;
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
                   offsetof(RtStmFsdpScratch, counts) == 6144,
               "RtStmFsdpScratch mismatch");
_Static_assert(sizeof(RtStmCapDag) == 1048 && offsetof(RtStmCapDag, cap_work_seq) == 8 &&
                   offsetof(RtStmCapDag, cap_joined_seq) == 144 && offsetof(RtStmCapDag, ev_cap_rec_seq) == 280 &&
                   offsetof(RtStmCapDag, ev_cap_src_idx) == 792,
               "RtStmCapDag mismatch");
_Static_assert(ncclSum == 0 && ncclProd == 1 && ncclMax == 2 && ncclMin == 3 && ncclAvg == 4 && DT_BF16 == 8 &&
                   RT_MAX_STREAMS == 16 && RT_MAX_EVENTS == 64 && RT_MAX_BUCKET_TENSORS == 512,
               "streams leaf constants mismatch");

#ifndef ALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES
#error "ext/ml/rt_cuda_streams.h requires Wave 8B freestanding Alien-S leaves (-DALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES and rt_w8b_cuda_core_leaves_b.o)"
#endif
#ifndef ALIEN_ML_HAVE_W3D_LEAVES
#error "ext/ml/rt_cuda_streams.h requires -DALIEN_ML_HAVE_W3D_LEAVES + rt_streams_leaves.o"
#endif
typedef struct {
    uint64_t comm_stream;
    int64_t timeout_ms;
    uint64_t flags;
    uint64_t pad;
} W8bDistGroupSnap;
typedef struct {
    uint32_t off;
    uint32_t slen;
} W8bTokSpan;
extern int64_t w8b_stm_resolve_plan(const uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_collect_comm(const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_collect_cap_streams(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_park_grow(int64_t, int64_t);
extern int64_t w8b_stm_shutdown_collect(uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_resolve_slots(uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_bucket_ring_prep(uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, uint8_t *, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_parse_flat_u64s(const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_coll_state_op(uint8_t *, int64_t, int64_t, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t w8b_stm_dispatch_parse(int64_t, int64_t, const uint8_t *, int64_t, const uint8_t *, int64_t, int64_t, uint8_t *, int64_t);
extern int64_t stm_as_classify_verb(const uint8_t *v, int64_t n, int64_t is_cap);
extern int64_t stm_as_parse_nccl_op(const uint8_t *s, int64_t n);
extern int64_t stm_as_clamp_prio(int64_t prio, int64_t greatest, int64_t least);
extern int64_t stm_as_parse_timeout_ms(const uint8_t *s, int64_t n, int64_t teardown, int64_t cur_ms);
extern int64_t stm_as_find_free_slot(const uint8_t *used, int64_t ulen, int64_t start, int64_t limit);
extern int64_t stm_as_is_live(const uint8_t *hdr, int64_t hlen, const uint8_t *streams, int64_t slen,
                              const uint8_t *used, int64_t ulen);
extern int64_t stm_as_capture_count(const uint8_t *hdr, int64_t hlen, const uint8_t *streams, int64_t slen,
                                    const uint8_t *used, int64_t ulen);
extern int64_t stm_as_cap_slot(const uint8_t *hdr, int64_t hlen, const uint8_t *streams, int64_t slen,
                               const uint8_t *used, int64_t ulen);
extern int64_t stm_as_cap_has_unjoined(const uint8_t *dag, int64_t dlen, int64_t orig_slot);
extern int64_t stm_as_cap_dag_op(uint8_t *dag, int64_t dlen, int64_t op, int64_t eid, int64_t slot_idx,
                                 int64_t is_origin);
extern int64_t stm_as_dedup_streams(const uint8_t *in_p, int64_t ilen, uint8_t *out_p, int64_t olen, int64_t skip_val);
extern int64_t stm_as_plan_coll(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen, uint8_t *plan,
                                int64_t plen);
extern int64_t stm_as_plan_ar_rmsnorm(const uint8_t *req, int64_t rlen, const uint8_t *slots, int64_t slen,
                                      uint8_t *out_f, int64_t flen);
extern int64_t stm_as_parse_csv_u64(const uint8_t *csv, int64_t clen, int64_t n, uint8_t *out_u64, int64_t olen);
extern int64_t stm_as_plan_bucket_ar(const uint8_t *pairs, int64_t plen, uint8_t *scratch, int64_t sclen, uint8_t *plan,
                                     int64_t blen);
extern int64_t stm_as_pack_bucket_meta(const uint8_t *info, int64_t ilen, uint8_t *mhost, int64_t mlen, uint8_t *plan,
                                       int64_t plen);
extern int64_t stm_as_plan_bucket_fsdp(const uint8_t *pairs, int64_t plen, uint8_t *scratch, int64_t sclen,
                                       uint8_t *plan, int64_t blen);

typedef struct {
    CUstream stream;
    uint64_t seq;
} RtCommLane;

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
    bool event_used[RT_MAX_EVENTS];
    bool event_recorded[RT_MAX_EVENTS];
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
                   sizeof(((RtState *)0)->slots) == 7340032 &&
                   sizeof(((RtCudaStreamsState *)0)->streams) == 128 &&
                   sizeof(((RtCudaStreamsState *)0)->stream_used) == 16 &&
                   sizeof(((RtCudaStreamsState *)0)->events) == 512 &&
                   sizeof(((RtCudaStreamsState *)0)->event_used) == 64 &&
                   sizeof(((RtCudaStreamsState *)0)->event_recorded) == 64 &&
                   sizeof(((RtCudaStreamsState *)0)->pinned_meta) == 128 &&
                   sizeof(((RtCudaStreamsState *)0)->meta_is_pinned) == 16 &&
                   sizeof(((RtCudaStreamsState *)0)->dev_meta) == 128 &&
                   sizeof(((RtCudaStreamsState *)0)->meta_ev) == 128 &&
                   sizeof(((RtCudaStreamsState *)0)->meta_in_flight) == 16 &&
                   sizeof(((RtCudaStreamsState *)0)->lanes) == 256 &&
                   sizeof(((RtCudaStreamsState *)0)->lane_join_ev) == 128,
               "W8B RtCudaStreamsState layout mismatch");
#undef W8_O
#undef W8_S
#undef W8_D

static CUresult rt_cuda_paged_attn_on_stream_free(RtState *st, CUstream stream); /* rt_cuda_paged_attn.h */
static CUresult rt_cuda_kv_quant_on_stream_free(RtState *st, CUstream stream);

static int64_t rt_streams_gather_comm(const RtState *st, CUstream cstreams[34], int64_t meta[4]) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    W8bDistGroupSnap dg[RT_MAX_DIST_GROUPS];
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        const RtDistGroup *pg = &g_dist_groups[i];
        dg[i] = (W8bDistGroupSnap){(uint64_t)(uintptr_t)pg->nccl_comm_stream, pg->timeout_ms,
                                   (pg->active ? 1u : 0u) | (rt_dist_group_foreign(i) ? 2u : 0u) |
                                       (pg->is_nccl ? 4u : 0u) | ((pg->nccl_comm || pg->aborted) ? 8u : 0u),
                                   0};
    }
    return w8b_stm_collect_comm((const uint8_t *)ss, ss ? (int64_t)sizeof(*ss) : 0,
                                (const uint8_t *)dg, (int64_t)sizeof(dg),
                                (uint8_t *)cstreams, (int64_t)(34u * sizeof(CUstream)),
                                (uint8_t *)meta, (int64_t)(4u * sizeof(int64_t)));
}

static inline void rt_stm_resolve_hs(RtState *st, const uint64_t *hs, int n, uint32_t *idx, RtStmSlotDesc *sd) {
    (void)w8b_stm_resolve_slots((uint8_t *)st->slots, (int64_t)sizeof(st->slots), (const uint8_t *)hs,
                                (int64_t)((size_t)n * 8u), n, (int64_t)st->comp_epoch,
                                (uint8_t *)idx, (int64_t)((size_t)n * 4u), (uint8_t *)sd,
                                (int64_t)((size_t)n * sizeof(RtStmSlotDesc)));
}

static uint32_t rt_stm_pack_toks(char **toks, int start, int n, size_t max_len, bool mark_comma,
                                 uint8_t *tbuf, W8bTokSpan *spans) {
    uint32_t pos = 0;
    for (int i = 0; i < n; ++i) {
        const char *tk = toks[start + i];
        size_t l = strlen(tk);
        size_t span_len = l;
        spans[i].off = pos;
        if (l > max_len) {
            /* Accept arbitrarily zero-padded decimal tokens without truncating at max_len. */
            bool comma = mark_comma && strchr(tk, ',');
            bool neg = *tk == '-';
            const char *p = tk + neg;
            while (!comma && p[0] == '0' && p[1] >= '0' && p[1] <= '9') ++p;
            l -= (size_t)(p - tk);
            span_len = l + neg;
            if (span_len > max_len) {
                tbuf[pos++] = comma ? ',' : '!';
                spans[i].slen = 1;
                continue;
            }
            if (neg) tbuf[pos++] = '-';
            tk = p;
        }
        memcpy(tbuf + pos, tk, l);
        pos += (uint32_t)l;
        spans[i].slen = (uint32_t)span_len;
    }
    return pos;
}

/* True while stream s can still receive work or holds a saved origin reference: the session stream,
 * DLPack saved stream, auxiliary/saved-origin streams, S11 default/comm streams, or a live user stream. */
static inline bool rt_stream_is_live(const RtState *st, CUstream s) {
    if (!st) return false;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    RtStmLiveHdr h = {(int64_t)(uintptr_t)s,
                      (int64_t)(uintptr_t)st->cu.stream,
                      st->dlpack_stream_active ? 1 : 0,
                      (int64_t)(uintptr_t)st->dlpack_saved_stream,
                      (int64_t)(uintptr_t)st->cu.aux_stream,
                      (int64_t)(uintptr_t)st->cu.aux_saved_stream,
                      (int64_t)(uintptr_t)st->cu.cap_origin_stream,
                      ss ? (int64_t)(uintptr_t)ss->default_stream : 0,
                      (ss && ss->has_comm_stream) ? (int64_t)(uintptr_t)ss->comm_stream : 0};
    return stm_as_is_live((const uint8_t *)&h, (int64_t)sizeof(h), ss ? (const uint8_t *)ss->streams : NULL,
                          ss ? (int64_t)sizeof(ss->streams) : 0, ss ? (const uint8_t *)ss->stream_used : NULL,
                          ss ? (int64_t)sizeof(ss->stream_used) : 0) != 0;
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
        if (w->done && (!st->cu.cuStreamWaitEvent || st->cu.cuStreamWaitEvent(s, w->done, 0u) != CUDA_SUCCESS))
            return NULL;
        return w;
    }
    RtCudaStreamsState *ss = st->streams_state;
    unsigned id = ss ? ss->active_sid : 0;
    if (id >= RT_MAX_STREAMS || (id && ss->streams[id] != s)) id = 0;
    if (pg->fallback_streams & (1u << id)) {
        unsigned spare = ~pg->fallback_streams & 0x7fff0000u;
        if (!spare) return NULL;
        id = __builtin_ctz(spare);
    }
    return &g_fallback[pg->pg_id][id];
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
            (!tail[n] && !rt_dg_create_events_relaxed(st, &tail[n], 1)) ||
            st->cu.cuEventRecord(tail[n], old) != CUDA_SUCCESS;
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
    (void)w8d_p2p_clear_last_stream((uint8_t *)g_dist_groups, (int64_t)sizeof(g_dist_groups),
                                    (int64_t)(uintptr_t)g_rt_reg_owner, (int64_t)(uintptr_t)s);
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        RtDistGroup *pg = &g_dist_groups[i];
        if (!rt_dist_group_live(i)) continue;
        if (!s && !pg->p2p_last_stream && !pg->fallback_streams) pg->p2p_has_last_stream = false;
        rt_retire(pg, rt_fallback_bits(pg, s));
    }
}

#define rt_streams_on_sync(st, s) rt_p2p_ar_on_stream_sync(s)

/* The stream pool alone, for the daemon-ordered bulk copy streams (rt_streams_ensure_copy); every other
 * stream feature goes through rt_streams_ensure. */
static RtCudaStreamsState *rt_streams_pool(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    if (!st || !st->is_cuda || !st->cu.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "CUDA streams require --backend cuda"), (RtCudaStreamsState *)NULL;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    if (!ss) {
        if (!st->cu.is_capturing && !rt_streams_sync_handle(st, st->cu.stream, errcode, errbuf, errsz)) return NULL;
        ss = (RtCudaStreamsState *)calloc(1, sizeof(RtCudaStreamsState));
        if (!ss) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to allocate stream pool state"), (RtCudaStreamsState *)NULL;
        ss->default_stream = st->dlpack_stream_active ? st->dlpack_saved_stream : st->cu.stream;
        st->streams_state = ss;
    }
    if (!ss->syms_loaded && st->cu.dl_handle) {
        struct {
            const char *n;
            void *d;
        } syms[5] = {
            {"cuStreamCreateWithPriority", &ss->cuStreamCreateWithPriority},
            {"cuCtxGetStreamPriorityRange", &ss->cuCtxGetStreamPriorityRange},
            {"cuStreamWaitEvent", &ss->cuStreamWaitEvent},
            {"cuMemHostAlloc", &ss->cuMemHostAlloc},
            {"cuMemFreeHost", &ss->cuMemFreeHost},
        };
        for (int i = 0; i < 5; ++i) rt_streams_load_opt_sym(st->cu.dl_handle, syms[i].n, syms[i].d);
        int lp = 0;
        int gp = 0;
        if (ss->cuCtxGetStreamPriorityRange && ss->cuCtxGetStreamPriorityRange(&lp, &gp) == CUDA_SUCCESS && gp <= lp) {
            ss->prio_least = lp;
            ss->prio_greatest = gp;
        }
        ss->syms_loaded = true;
    }
    return ss;
}

/* User streams, events, comm-stream collectives and the other stream features can run client work that reads
 * tensors with no ordering against the default stream, so small bulk uploads stay joined once any of them exists
 * (rt_bulk_copy). The pool itself may already exist for the bulk copy streams alone, while uploads are still queued
 * on the default stream: join those once, at that transition, as pool creation does. */
static RtCudaStreamsState *rt_streams_ensure(RtState *st, char *errcode, char *errbuf, size_t errsz) {
    bool fresh = st && !st->streams_state;
    RtCudaStreamsState *ss = rt_streams_pool(st, errcode, errbuf, errsz);
    if (ss && !st->has_user_streams) {
        if (!fresh && !st->cu.is_capturing && !rt_streams_sync_handle(st, st->cu.stream, errcode, errbuf, errsz))
            return NULL;
        st->has_user_streams = true;
    }
    return ss;
}

static bool rt_streams_create_raw(RtState *st, RtCudaStreamsState *ss, int prio,
                                  CUstream *out_stream, char *errcode, char *errbuf, size_t errsz) {
    CUstream s = NULL;
    CUresult r = CUDA_SUCCESS;
    if (ss->cuStreamCreateWithPriority) {
        int clamped = (int)stm_as_clamp_prio(prio, ss->prio_greatest, ss->prio_least);
        r = ss->cuStreamCreateWithPriority(&s, RT_CU_STREAM_NON_BLOCKING, clamped);
    } else if (st->cu.cuStreamCreate) {
        r = st->cu.cuStreamCreate(&s, RT_CU_STREAM_NON_BLOCKING);
        if (r != CUDA_SUCCESS) r = st->cu.cuStreamCreate(&s, 0);
    } else
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuStreamCreate not available");
    if (r != CUDA_SUCCESS || !s) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "stream creation failed: %d", r);
    *out_stream = s;
    return true;
}

static bool rt_comm_open(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf, size_t errsz) {
    if (ss->has_comm_stream && ss->comm_stream) return true;
    ss->has_comm_stream = rt_streams_create_raw(st, ss, ss->prio_greatest, &ss->comm_stream, errcode, errbuf, errsz);
    return ss->has_comm_stream;
}

static bool rt_handoff_ready(RtState *st, RtCudaStreamsState *ss, CUevent *evp, const char *tag,
                             char *errcode, char *errbuf, size_t errsz) {
    if (!ss->cuStreamWaitEvent || !st->cu.cuEventRecord || (!*evp && !st->cu.cuEventCreate))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "%s unavailable: missing CUDA event/wait symbol", tag);
    CUresult r = !*evp ? st->cu.cuEventCreate(evp, 2u) : CUDA_SUCCESS;
    if (r != CUDA_SUCCESS || !*evp) {
        *evp = NULL;
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "%s event create failed: %d", tag, (int)r);
    }
    return true;
}

static bool rt_streams_handoff_ev(RtState *st, RtCudaStreamsState *ss, CUevent *evp, CUstream src, CUstream dst,
                                  const char *tag, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_handoff_ready(st, ss, evp, tag, errcode, errbuf, errsz)) return false;
    CUresult r = st->cu.cuEventRecord(*evp, src);
    if (r != CUDA_SUCCESS || (r = ss->cuStreamWaitEvent(dst, *evp, 0u)) != CUDA_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA_OP", "%s handoff failed: %d", tag, (int)r);
    return true;
}

static bool rt_streams_set_cublas(RtState *st, CUstream target, char *errcode, char *errbuf, size_t errsz) {
    if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2 &&
        rt_cublas_set_stream(st, target) != CUBLAS_STATUS_SUCCESS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cublasSetStream_v2 failed");
    return true;
}

static bool rt_streams_resolve(RtState *st, RtCudaStreamsState *ss, int sid,
                               CUstream *out_stream, char *errcode, char *errbuf, size_t errsz) {
    if (sid == -1 && !rt_comm_open(st, ss, errcode, errbuf, errsz)) return false;
    uint64_t res[2] = {0, 0};
    int64_t rc = w8b_stm_resolve_plan((const uint8_t *)ss, (int64_t)sizeof(*ss), sid,
                                      (int64_t)(uintptr_t)st->cu.stream, st->cu.is_capturing ? 1 : 0,
                                      (uint8_t *)res, (int64_t)sizeof(res));
    if (rc < 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid stream id: %d", sid);
    if (rc == 2 && res[1] != 0)
        for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
            if ((res[1] & (1ULL << i)) != 0 &&
                !rt_streams_handoff_ev(st, ss, &ss->lane_join_ev[i], ss->lanes[i].stream, ss->comm_stream, "comm lane join", errcode, errbuf, errsz))
                return false;
    *out_stream = (CUstream)(uintptr_t)res[0];
    return true;
}

static bool rt_streams_sync_handle(RtState *st, CUstream s, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_dist_fence(st, s, NULL))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "CUDA stream fence failed");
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
    int64_t meta[4] = {0, 0, 0, 0};
    int64_t nc = rt_streams_gather_comm(st, cstreams, meta);
    if (nc <= 0) return true;
    rt_nccl_p2p_resolve(st);
    int64_t timeout = meta[2];
    if (timeout <= 0) timeout = 5000;
    if (!teardown && (!g_nccl_p2p.cuStreamQuery || meta[1] == 0)) {
        for (int64_t i = 0; i < nc; ++i)
            if (!rt_streams_sync_handle(st, cstreams[i], NULL, NULL, 0)) return false;
        return true;
    }
    const char *ov = getenv("ALIEN_ML_NCCL_TIMEOUT_MS");
    if (ov && ov[0])
        timeout = stm_as_parse_timeout_ms((const uint8_t *)ov, (int64_t)strlen(ov), teardown ? 1 : 0, timeout);
    for (int phase = 0; phase < 2; ++phase) {
        int64_t budget = phase ? 10000 : timeout, started = dist_now_ms();
        int rc = 0;
        for (int64_t i = 0; i < nc && !rc; ++i) {
            int64_t left = budget ? budget - (dist_now_ms() - started) : 0;
            rc = rt_p2p_poll_cu(cstreams[i], NULL, budget && left <= 0 ? -1 : left, 1, NULL, NULL);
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
        char ec[32] = {0}, eb[128] = {0};
        if ((!ss->h2d_stream && !rt_streams_create_raw(st, ss, ss->prio_least, &ss->h2d_stream, ec, eb, sizeof(eb))) ||
            (!ss->d2h_stream && !rt_streams_create_raw(st, ss, ss->prio_least, &ss->d2h_stream, ec, eb, sizeof(eb))))
            return false;
        CUevent *evs[4] = {&ss->h2d_done_ev, &ss->d2h_ready_ev, &ss->d2h_done_ev, &ss->comp_done_ev};
        for (int i = 0; i < 4; ++i)
            if (!*evs[i] && st->cu.cuEventCreate(evs[i], 2u) != CUDA_SUCCESS) {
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
    RtCudaStreamsState *ss = st ? (RtCudaStreamsState *)st->streams_state : NULL;
    return (!ss || !ss->cuStreamWaitEvent || !ev) ? (CUresult)801 : ss->cuStreamWaitEvent(stream, ev, 0u);
}

/* Drains dedicated H2D/D2H copy streams if they have been created. */
static bool rt_streams_sync_copy(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded || !st->streams_state) return true;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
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
    CUstream lane = ss ? ss->lanes[pg->pg_id].stream : NULL;
    int n = 0;
    if (pg->nccl_comm_stream && (target || pg->nccl_last_done_slot_plus1)) deps[n++].stream = pg->nccl_comm_stream;
    if (lane && lane != ss->comm_stream) deps[n++].stream = lane;
    /* With events every arena launch is tracked. The last stream then only orders the next launch. */
    if (pg->p2p_has_last_stream && !rt_has_events(st)) deps[n++].stream = pg->p2p_last_stream;
    for (unsigned mask = pg->fallback_streams; mask; mask &= mask - 1) {
        int id = __builtin_ctz(mask);
        if (id == 31) return -1;
        RtWork *w = &deps[n++];
        *w = g_fallback[pg->pg_id][id];
        if (!w->done && id && id < RT_MAX_STREAMS && (!ss || !ss->stream_used[id] || ss->streams[id] != w->stream))
            return -1;
    }
    if (rt_kvx_group_work(st, pg, &deps[n])) ++n;
    if (target && pg->p2p_ar_ready) deps[n++].stream = st->cu.stream;
    return n;
}

static bool rt_channel_busy(int i);

/* Mode zero is read-only and includes the current and default streams even when NULL. */
static int rt_local_streams(RtCudaStreamsState *ss, CUstream current, CUstream *out) {
    int64_t hdr[5] = {0, (intptr_t)current};
    return (int)w8b_stm_collect_cap_streams((uint8_t *)ss, ss ? sizeof(*ss) : 0, (const uint8_t *)hdr,
                                           sizeof(hdr), 0, (uint8_t *)out, (RT_MAX_STREAMS + 4) * sizeof(*out));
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
        bool lane = ss && s && s == ss->lanes[pg->pg_id].stream && s != ss->comm_stream;
        int flags = pg->aborted ? 16 : (pg->p2p_ar_ready ? 2 : 1);
        if (!pg->aborted && (ev || !rt_streams_shared(st, pg, s))) {
            flags |= 32;
            /* A KV handoff has no pre-fence: its prefix may still contain peer work. */
            if (!pg->p2p_ar_ready && ((ev && pre) || lane)) flags |= 8;
        }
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
    bool ok = rt_streams_wait_comm(st, true);
    if (ok && !st->poisoned) (void)rt_streams_sync_copy(st);
}

/* Syncs the default, copy, and every user stream (not the comm stream); a failed sync poisons. */
static bool rt_streams_sync_local(RtState *st) {
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    if (!rt_streams_sync_handle(st, ss ? ss->default_stream : st->cu.stream, NULL, NULL, 0)) return false;
    if (!rt_dlpack_pool_sync(st)) return false;
    if (ss) {
        if (!rt_streams_sync_copy(st)) return false;
        for (int i = 1; i < RT_MAX_STREAMS; ++i)
            if (ss->stream_used[i] && !rt_streams_sync_handle(st, ss->streams[i], NULL, NULL, 0)) return false;
    }
    return true;
}

/* Frees parked pool-full blocks; only call once every stream is known to be idle. */
static void rt_streams_free_parked(RtState *st) {
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    if (!ss || st->cu.is_capturing || st->cu.capture_stuck || !st->cu.cuMemFree_v2) return;
    for (int i = 0; i < ss->n_parked; ++i) {
        if (ss->parked[i]) (void)st->cu.cuMemFree_v2(ss->parked[i]);
        ss->parked[i] = 0;
    }
    ss->n_parked = 0;
}

static int rt_streams_get_active_sid(const RtState *st) {
    const RtCudaStreamsState *ss = st ? (const RtCudaStreamsState *)st->streams_state : NULL;
    return ss ? ss->active_sid : 0;
}

/* Upper bound on distinct capture streams active in this session (default + live user + comm + aux + current). */
static int rt_streams_capture_count(const RtState *st) {
    if (!st) return 1;
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
    RtStmCapCntHdr h = {ss ? 1 : 0, (int64_t)(uintptr_t)st->cu.stream, (int64_t)(uintptr_t)st->cu.aux_stream,
                        ss ? (int64_t)(uintptr_t)ss->default_stream : 0,
                        (ss && ss->has_comm_stream) ? (int64_t)(uintptr_t)ss->comm_stream : 0};
    return (int)stm_as_capture_count((const uint8_t *)&h, (int64_t)sizeof(h), ss ? (const uint8_t *)ss->streams : NULL,
                                     ss ? (int64_t)sizeof(ss->streams) : 0,
                                     ss ? (const uint8_t *)ss->stream_used : NULL,
                                     ss ? (int64_t)sizeof(ss->stream_used) : 0);
}

static int rt_streams_cap_slot(const RtCudaStreamsState *ss, CUstream s) {
    if (!ss || !s) return -1;
    uint64_t h[3] = {(uint64_t)(uintptr_t)s, (uint64_t)(uintptr_t)ss->default_stream,
                     ss->has_comm_stream ? (uint64_t)(uintptr_t)ss->comm_stream : 0u};
    return (int)stm_as_cap_slot((const uint8_t *)h, (int64_t)sizeof(h), (const uint8_t *)ss->streams,
                                (int64_t)sizeof(ss->streams), (const uint8_t *)ss->stream_used,
                                (int64_t)sizeof(ss->stream_used));
}

static void rt_streams_cap_reset(RtState *st) {
    RtCudaStreamsState *ss = st ? (RtCudaStreamsState *)st->streams_state : NULL;
    if (ss) (void)stm_as_cap_dag_op((uint8_t *)&ss->dag, (int64_t)sizeof(ss->dag), 0, 0, 0, 0);
}

static bool rt_streams_has_unjoined(const RtState *st) {
    const RtCudaStreamsState *ss = st ? (const RtCudaStreamsState *)st->streams_state : NULL;
    if (!ss || !st->cu.cap_origin_stream) return false;
    return stm_as_cap_has_unjoined((const uint8_t *)&ss->dag, (int64_t)sizeof(ss->dag),
                                   rt_streams_cap_slot(ss, st->cu.cap_origin_stream)) != 0;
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
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    CUresult (*wait_fn)(CUstream, CUevent, unsigned int) =
        st->cu.cuStreamWaitEvent ? st->cu.cuStreamWaitEvent : (ss ? ss->cuStreamWaitEvent : NULL);
    CUstream raw[RT_MAX_STREAMS + 4], other[RT_MAX_STREAMS + 4];
    int nr = rt_local_streams(ss, st->cu.stream, raw);
    int n_other = (int)stm_as_dedup_streams((const uint8_t *)raw, (int64_t)((size_t)nr * sizeof(CUstream)),
                                            (uint8_t *)other, (int64_t)sizeof(other), (int64_t)(uintptr_t)origin);
    for (int i = 0; i < n_other; ++i) rt_streams_rejoin_one(st, other[i], origin, wait_fn);
    if (ss) ss->active_sid = st->cu.cap_origin_sid;
    st->cu.stream = origin;
    st->cu.ts_cap = 0u;
    if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2)
        (void)st->cublas.cublasSetStream_v2(st->cublas.handle, origin);
}

/* Ends any stray active/invalidated capture left on a side stream after an unjoined CGRAPH_END
 * and returns true iff any stream still reports non-NONE capture status or capture status
 * cannot be verified (forcing fail-closed poison/capture_stuck). */
static bool rt_streams_cleanup_unjoined(RtState *st, CUstream origin) {
    if (!st || !st->cu.cuStreamGetCaptureInfo_v2) return true;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    CUstream raw[RT_MAX_STREAMS + RT_MAX_DIST_GROUPS + 8], check[RT_MAX_STREAMS + RT_MAX_DIST_GROUPS + 8];
    int64_t hdr[5] = {(int64_t)(uintptr_t)origin, (int64_t)(uintptr_t)st->cu.stream,
                      (int64_t)(uintptr_t)st->cu.aux_stream, (int64_t)(uintptr_t)st->cu.nvfp4_aux_stream,
                      st->cu.cap_origin_sid};
    int nr = (int)w8b_stm_collect_cap_streams((uint8_t *)ss, ss ? (int64_t)sizeof(*ss) : 0, (const uint8_t *)hdr,
                                              (int64_t)sizeof(hdr), 1, (uint8_t *)raw, (int64_t)sizeof(raw));
    if (origin) {
        st->cu.stream = origin;
        if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2)
            (void)st->cublas.cublasSetStream_v2(st->cublas.handle, origin);
    }
    st->cu.ts_cap = 0u;
    int n = (int)stm_as_dedup_streams((const uint8_t *)raw, (int64_t)((size_t)nr * sizeof(CUstream)), (uint8_t *)check,
                                      (int64_t)sizeof(check), 0);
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
    if (st->poisoned || !st->cu.cuStreamSynchronize || !rt_streams_wait_comm(st, teardown)) return false;
    if (!rt_streams_sync_local(st)) return false;
    rt_streams_free_parked(st);
    return true;
}

/* True while pool-full frees are parked; OOM recovery can reclaim them. */
static bool rt_streams_has_parked(const RtState *st) {
    const RtCudaStreamsState *ss = (const RtCudaStreamsState *)st->streams_state;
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

/* Returns a block the full device pool cannot cache to the driver. Any stream may still use
 * it. The comm stream is checked first and without blocking, as in rt_streams_drain_all: the
 * default or a user stream may wait on its events, so syncing them while it is busy could hang
 * on a dead peer. A busy comm stream (an overlapped async collective, a slow peer) parks the
 * block instead of stalling the RPC; parked blocks are freed once it is idle. Only if the
 * parked list cannot grow does this fall back to the bounded comm wait. A block that cannot be
 * released safely (poisoned session, comm still busy after that wait) is kept: the context
 * release at shutdown reclaims it. Only a failed sync poisons; a timeout never does. */
static void rt_streams_release_dev(RtState *st, CUdeviceptr p) {
    if (st->poisoned || !st->cu.cuStreamSynchronize) return;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    rt_nccl_p2p_resolve(st);
    CUresult (*qfn)(CUstream) = g_nccl_p2p.cuStreamQuery ? g_nccl_p2p.cuStreamQuery : st->cu.cuStreamSynchronize;
    CUstream cstreams[34];
    int64_t meta[4] = {0, 0, 0, 0};
    int64_t nc = rt_streams_gather_comm(st, cstreams, meta);
    bool busy = false;
    for (int64_t i = 0; i < nc && !busy; ++i) {
        CUresult q = qfn(cstreams[i]);
        if (q == RT_CUDA_ERROR_NOT_READY) {
            busy = true;
        } else if (q != CUDA_SUCCESS) {
            st->poisoned = true;
            return;
        }
    }
    if (busy) {
        if (ss && rt_streams_park(ss, p)) return;
        if (g_nccl_comm_stream_active > 0 && !rt_dist_sync_comm_streams(st, true, false, NULL, NULL, 0)) return;
        if (ss && !rt_streams_wait_comm(st, false)) return;
    }
    if (!rt_streams_sync_local(st)) return;
    rt_streams_free_parked(st);
    st->cu.cuMemFree_v2(p);
}

static void rt_streams_sync_destroy_one(RtState *st, CUstream *sp) {
    if (!*sp) return;
    if (!st->poisoned && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuStreamSynchronize &&
        st->cu.cuStreamSynchronize(*sp) != CUDA_SUCCESS)
        st->poisoned = true;
    rt_cuda_destroy_stream_safe(st, sp);
}

static void rt_cuda_streams_shutdown(RtState *st) {
    if (!st || !st->streams_state) return;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    bool cap_blk = st->cu.is_capturing || st->cu.capture_stuck;
    if (st->cu.loaded && ss->default_stream) {
        st->cu.stream = ss->default_stream;
        if (st->cublas.loaded && st->cublas.handle && st->cublas.cublasSetStream_v2 &&
            rt_cublas_set_stream(st, st->cu.stream) != CUBLAS_STATUS_SUCCESS) {
            if (!cap_blk) (void)rt_dist_sync_comm_streams(st, true, false, NULL, NULL, 0);
            if (!st->poisoned && !cap_blk && st->cu.cuStreamSynchronize) {
                CUstream raw[RT_MAX_STREAMS + 4];
                int nr = rt_local_streams(ss, NULL, raw);
                for (int i = 0; i < nr; ++i)
                    if (raw[i] && st->cu.cuStreamSynchronize(raw[i]) != CUDA_SUCCESS) st->poisoned = true;
            }
            rt_cublas_shutdown(st);
        }
    }
    int64_t shdr[8] = {0};
    uint64_t sbuf[224];
    (void)w8b_stm_shutdown_collect((uint8_t *)ss, (int64_t)sizeof(*ss), st->cu.loaded ? 1 : 0, cap_blk ? 1 : 0,
                                   (uint8_t *)shdr, (int64_t)sizeof(shdr), (uint8_t *)sbuf, (int64_t)sizeof(sbuf));
    for (int64_t i = 0; i < shdr[0]; ++i) {
        CUstream s = (CUstream)(uintptr_t)sbuf[i];
        rt_streams_sync_destroy_one(st, &s);
    }
    for (int64_t i = 0; i < shdr[1]; ++i) {
        CUevent e = (CUevent)(uintptr_t)sbuf[35 + i];
        rt_cuda_destroy_event_safe(st, &e);
    }
    if (st->cu.loaded) {
        if (!st->poisoned && !cap_blk && ss->default_stream && st->cu.cuStreamSynchronize &&
            st->cu.cuStreamSynchronize(ss->default_stream) != CUDA_SUCCESS)
            st->poisoned = true;
        if (!st->poisoned && !cap_blk) rt_streams_free_parked(st);
        if (st->cu.cuMemFree_v2) for (int64_t i = 0; i < shdr[2]; ++i) (void)st->cu.cuMemFree_v2((CUdeviceptr)sbuf[140 + i]);
        if (ss->cuMemFreeHost) for (int64_t i = 0; i < shdr[3]; ++i) (void)ss->cuMemFreeHost((void *)(uintptr_t)sbuf[158 + i]);
        for (int64_t i = 0; i < shdr[4]; ++i) (void)rt_cublas_defer_stuck_handle((void *)(uintptr_t)sbuf[174 + i]);
        if (shdr[6] && st->cu.cuModuleUnload) (void)st->cu.cuModuleUnload((CUmodule)(uintptr_t)shdr[6]);
    }
    for (int64_t i = 0; i < shdr[5]; ++i) free((void *)(uintptr_t)sbuf[192 + i]);
    free(ss->parked);
    free(ss);
    st->streams_state = NULL;
}

static bool rt_streams_ensure_bucket_ptx(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf,
                                         size_t errsz) {
    if (ss->bucket_mod) return true;
#ifndef ALIEN_ML_HAVE_GENERATED_PTX
    (void)st;
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA", "bucket pack/unpack: built without generated PTX overlay");
#else
    CUmodule mod = NULL;
    CUresult r = st->cu.cuModuleLoadDataEx(&mod, RT_CUDA_STREAMS_BUCKET_PTX, 0, NULL, NULL);
    if (r != CUDA_SUCCESS || !mod) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "failed to load bucket pack/unpack PTX module: %d", r);
    static const char *const nm[8] = {"alien_bucket_pack_u64",   "alien_bucket_unpack_u64", "alien_bucket_pack_u32",
                                      "alien_bucket_unpack_u32", "alien_bucket_pack_u16",   "alien_bucket_unpack_u16",
                                      "alien_bucket_pack_u8",    "alien_bucket_unpack_u8"};
    CUfunction *fns[8] = {&ss->fn_pack_u64, &ss->fn_unpack_u64, &ss->fn_pack_u32, &ss->fn_unpack_u32,
                          &ss->fn_pack_u16, &ss->fn_unpack_u16, &ss->fn_pack_u8,  &ss->fn_unpack_u8};
    for (int i = 0; i < 8; ++i)
        if (st->cu.cuModuleGetFunction(fns[i], mod, nm[i]) != CUDA_SUCCESS) {
            (void)st->cu.cuModuleUnload(mod);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA",
                                "failed to resolve bucket pack/unpack PTX entrypoints");
        }
    ss->bucket_mod = mod;
    return true;
#endif
}

static bool rt_streams_ensure_meta_ring(RtState *st, RtCudaStreamsState *ss, char *errcode, char *errbuf,
                                        size_t errsz) {
    if (ss->meta_ready) return true;
    const size_t slot_bytes = (size_t)(3 * RT_MAX_BUCKET_TENSORS + 1) * sizeof(uint64_t);
    for (int i = 0; i < RT_BUCKET_RING; ++i) {
        if (ss->pinned_meta[i]) continue;
        void *hp = NULL;
        bool is_pinned = ss->cuMemHostAlloc && ss->cuMemFreeHost &&
                         ss->cuMemHostAlloc(&hp, slot_bytes, 0) == CUDA_SUCCESS && hp != NULL;
        if (!is_pinned && !(hp = malloc(slot_bytes)))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to alloc bucket host metadata");
        CUdeviceptr dp = 0;
        CUevent ev = NULL;
        bool dp_ok = st->cu.cuMemAlloc_v2(&dp, slot_bytes) == CUDA_SUCCESS && dp != 0;
        bool ev_ok = dp_ok && (st->cu.cuEventCreate(&ev, 0x2u) == CUDA_SUCCESS || st->cu.cuEventCreate(&ev, 0) == CUDA_SUCCESS);
        if (!ev_ok) {
            if (dp) (void)st->cu.cuMemFree_v2(dp);
            if (is_pinned) {
                (void)ss->cuMemFreeHost(hp);
            } else {
                free(hp);
            }
            return rt_dist_errf(errcode, errbuf, errsz, dp_ok ? "ERR_CUDA" : "ERR_OOM",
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

static bool rt_streams_ensure_flat_buf(RtState *st, RtCudaStreamsState *ss, size_t need_bytes, char *errcode,
                                       char *errbuf, size_t errsz) {
    if (need_bytes <= ss->flat_cap_bytes && ss->flat_buf) return true;
    if (ss->flat_buf) {
        if (!rt_streams_sync_handle(st, ss->comm_stream, errcode, errbuf, errsz)) return false;
        (void)st->cu.cuMemFree_v2(ss->flat_buf);
        ss->flat_buf = 0;
        ss->flat_cap_bytes = 0;
    }
    size_t alloc_sz = rt_cuda_align_alloc(need_bytes);
    CUdeviceptr dp = 0;
    CUresult r = st->cu.cuMemAlloc_v2(&dp, alloc_sz);
    if (r != CUDA_SUCCESS || !dp) return rt_dist_errf(errcode, errbuf, errsz, "ERR_OOM", "failed to alloc %zu bytes for NCCL bucket staging buffer (err=%d)", alloc_sz, r);
    ss->flat_buf = dp;
    ss->flat_cap_bytes = alloc_sz;
    return true;
}

static bool rt_streams_parse_nccl_op(const char *s, ncclRedOp_t *out, char *errcode, char *errbuf, size_t errsz) {
    int64_t op = s ? stm_as_parse_nccl_op((const uint8_t *)s, (int64_t)strlen(s)) : -1;
    if (op < 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported async NCCL op: %s", s ? s : "");
    *out = (ncclRedOp_t)op;
    return true;
}

static int64_t rt_stream_state(RtCudaStreamsState *ss, int op, int id, int64_t arg, uint64_t *out) {
    return w8b_stm_coll_state_op((uint8_t *)ss, sizeof(*ss), op, id, arg, (uint8_t *)out, sizeof(*out));
}

static bool rt_streams_check_event_opt(const RtCudaStreamsState *ss, int eid, const char *role,
                                       char *errcode, char *errbuf, size_t errsz) {
    uint64_t dummy = 0;
    if (rt_stream_state((RtCudaStreamsState *)(uintptr_t)ss, 0, eid, 0, &dummy) != 0)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid %s event id: %d", role, eid);
    return true;
}

static bool rt_streams_check_event_pair(RtCudaStreamsState *ss, int wait_eid, int done_eid, char *errcode,
                                        char *errbuf, size_t errsz) {
    uint64_t dummy = 0;
    int64_t rc = rt_stream_state(ss, 0, wait_eid, done_eid, &dummy);
    if (rc == -1) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid wait event id: %d", wait_eid);
    if (rc == -2) return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid done event id: %d", done_eid);
    return rc == 0;
}

static bool rt_streams_wait_event_on(RtState *st, RtCudaStreamsState *ss, CUstream stream, int wait_eid, char *errcode,
                                     char *errbuf, size_t errsz) {
    if (wait_eid == 0) return true;
    if (!ss->cuStreamWaitEvent)
        return st->cu.is_mock || rt_dist_errf(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuStreamWaitEvent not available");
    CUresult r = ss->cuStreamWaitEvent(stream, ss->events[wait_eid], 0u);
    return r == CUDA_SUCCESS || rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamWaitEvent failed: %d", r);
}

static bool rt_streams_record_event_on(RtState *st, RtCudaStreamsState *ss, CUstream stream, int done_eid,
                                       char *errcode, char *errbuf, size_t errsz) {
    rt_track_done(st, stream);
    if (done_eid == 0) return true;
    CUresult r = st->cu.cuEventRecord(ss->events[done_eid], stream);
    if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuEventRecord failed: %d", r);
    ss->event_recorded[done_eid] = true;
    return true;
}

static bool rt_streams_validate_single_coll(RtState *st, int kind, const RtDistGroup *pg, uint64_t in_h, uint64_t out_h,
                                            const char *op_str, int root, RtSlot **out_in, RtSlot **out_out,
                                            ncclDataType_t *out_ndt, ncclRedOp_t *out_nop, RtStmCollPlan *out_pl,
                                            char *errcode, char *errbuf, size_t errsz) {
    uint64_t hs[2] = {in_h, out_h};
    uint32_t idx[2] = {0, 0};
    RtStmSlotDesc sd[2];
    rt_stm_resolve_hs(st, hs, 2, idx, sd);
    RtSlot *in = idx[0] ? &st->slots[idx[0]] : NULL, *out = idx[1] ? &st->slots[idx[1]] : NULL;
    ncclDataType_t ndt = ncclFloat32;
    bool dt_ok = in && rt_dtype_to_nccl(in->dtype, &ndt);
    int64_t op_id = op_str ? stm_as_parse_nccl_op((const uint8_t *)op_str, (int64_t)strlen(op_str)) : 0;
    RtStmCollReq rq = {kind, pg->world_size, root, op_id, dt_ok ? 1 : 0, 0};
    memset(out_pl, 0, sizeof(*out_pl));
    int64_t rc = stm_as_plan_coll((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd, (int64_t)sizeof(sd),
                                  (uint8_t *)out_pl, (int64_t)sizeof(*out_pl));
    if (rc != 0)
        return rt_dist_errf(errcode, errbuf, errsz, rc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "collective kind %d validation failed (code=%lld)", kind, (long long)rc);
    *out_in = in;
    *out_out = out;
    *out_ndt = ndt;
    *out_nop = (ncclRedOp_t)(op_id >= 0 ? op_id : 0);
    return true;
}

static bool rt_streams_nccl_pg(RtState *st, int pg_id, const char *what, RtCudaStreamsState **out_ss,
                               RtDistGroup **out_pg, char *errcode, char *errbuf, size_t errsz) {
    RtCudaStreamsState *ss = rt_streams_ensure(st, errcode, errbuf, errsz);
    RtDistGroup *pg = ss ? rt_dist_get_group(pg_id, errcode, errbuf, errsz) : NULL;
    if (!pg) return false;
    if (!pg->is_nccl || !pg->nccl_comm || !g_nccl.loaded)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s requires an active nccl process group", what);
    if (out_ss) *out_ss = ss;
    *out_pg = pg;
    return true;
}

static bool rt_streams_mock_d2d(RtState *st, RtCudaStreamsState *ss, int m, const uint32_t *ne_idx,
                                const uint32_t *idx_pair, bool unpack, char *errcode, char *errbuf, size_t errsz) {
    size_t off = 0;
    for (int i = 0; i < m; ++i) {
        RtSlot *s = &st->slots[idx_pair[ne_idx[i] * 2 + (unpack ? 1 : 0)]];
        CUdeviceptr dst = unpack ? s->dev_ptr : (ss->flat_buf + (CUdeviceptr)off);
        CUdeviceptr src = unpack ? (ss->flat_buf + (CUdeviceptr)off) : s->dev_ptr;
        CUresult r = st->cu.cuMemcpyDtoDAsync_v2
                         ? st->cu.cuMemcpyDtoDAsync_v2(dst, src, s->nbytes, ss->comm_stream)
                         : (st->cu.cuMemcpyDtoD_v2 ? st->cu.cuMemcpyDtoD_v2(dst, src, s->nbytes) : CUDA_SUCCESS);
        if (r != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "mock bucket D2D failed: %d", r);
        off += s->nbytes;
    }
    return true;
}

static bool rt_streams_ensure_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, char *errcode, char *errbuf,
                                   size_t errsz) {
    if (pg_id < 0 || pg_id >= RT_MAX_DIST_GROUPS)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid pg_id %d for comm lane", pg_id);
    CUstream *lane = &ss->lanes[pg_id].stream;
    if (!*lane) {
        if (!rt_comm_open(st, ss, errcode, errbuf, errsz)) return false;
        CUresult r = ss->cuStreamCreateWithPriority ? ss->cuStreamCreateWithPriority(lane, 1u, ss->prio_greatest)
                    : st->cu.cuStreamCreate ? st->cu.cuStreamCreate(lane, 1u) : (CUresult)801;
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
                                         const RtFxAuditRec *rec, char *errcode, char *errbuf,
                                         size_t errsz) {
    uint32_t every = (rt_fx_enabled(st) && pg->world_size > 1 && g_fx.adbuf && g_fx.vd_host)
                         ? rt_fx_lane_every(pg)
                         : 0u;
    if (every != 0u && (uint32_t)(pg->fx_lane_cnt + 1u) >= every)
        rt_streams_lane_mark(st, ss, pg->pg_id);
    if (rt_fx_audit_async(st, pg, ss->lanes[pg->pg_id].stream, rec, errcode, errbuf, errsz))
        return true;
    rt_track_done(st, ss->lanes[pg->pg_id].stream);
    return false;
}

static bool rt_lane_advance(RtCudaStreamsState *ss, int id, char *ec, char *eb, size_t es) {
    uint64_t out;
    return !rt_stream_state(ss, 1, id, 0, &out) ||
           rt_dist_errf(ec, eb, es, "ERR_INTERNAL", "comm lane seq update failed");
}

static bool rt_streams_lane_launch(RtState *st, RtCudaStreamsState *ss, RtDistGroup *pg, int kind,
                                   CUdeviceptr in_p, CUdeviceptr out_p, size_t count, ncclDataType_t ndt,
                                   ncclRedOp_t nop, int root, int wait_eid, int done_eid, bool slice,
                                   char *errcode, char *errbuf, size_t errsz) {
    int id = pg->pg_id;
    if (!rt_streams_ensure_lane(st, ss, id, errcode, errbuf, errsz)) return false;
    CUstream lane_s = ss->lanes[id].stream;
    if (!rt_streams_wait_event_on(st, ss, lane_s, wait_eid, errcode, errbuf, errsz) ||
        (!slice && !rt_lane_advance(ss, id, errcode, errbuf, errsz))) return false;
    if (count > 0) {
        rt_streams_lane_mark(st, ss, id);
        if (!rt_dist_nccl_launch_on_stream(pg, kind, (const void *)(uintptr_t)in_p, (void *)(uintptr_t)out_p,
                                           count, ndt, nop, root, lane_s, errcode, errbuf, errsz)) {
            rt_track_done(st, lane_s);
            return false;
        }
    }
    /* DMA slices count successes, not attempted launches. */
    if (slice && !rt_lane_advance(ss, id, errcode, errbuf, errsz)) return false;
    return rt_streams_record_event_on(st, ss, lane_s, done_eid, errcode, errbuf, errsz);
}

static bool rt_streams_nccl_async_op(RtState *st, int kind, int pg_id, uint64_t in_h, uint64_t out_h,
                                     const char *op_str, int root, int wait_eid, int done_eid, char *errcode,
                                     char *errbuf, size_t errsz) {
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    RtSlot *in = NULL, *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_nccl_pg(st, pg_id, "async NCCL", &ss, &pg, errcode, errbuf, errsz) ||
        !rt_streams_check_event_pair(ss, wait_eid, done_eid, errcode, errbuf, errsz) ||
        !rt_streams_validate_single_coll(st, kind, pg, in_h, out_h, op_str, root, &in, &out, &ndt, &nop, &pl, errcode, errbuf, errsz))
        return false;
    return rt_streams_lane_launch(st, ss, pg, kind, in->dev_ptr, out->dev_ptr, (size_t)pl.count, ndt, nop, root,
                                  wait_eid, done_eid, false, errcode, errbuf, errsz);
}

/* Forward declarations: full-duplex Host-SHM DMA capture/eager routers (rt_dist_shm_dma.h). */
static int rt_dma_cap_coll(RtState *st, RtDistGroup *pg, int kind, const RtSlot *in, RtSlot *out, int op_code,
                           CUstream stream, char *errcode, char *errbuf, size_t errsz);
static int rt_dma_cap_ar_rmsnorm(RtState *st, RtDistGroup *pg, const RtSlot *in, const RtSlot *res,
                                 const RtSlot *weight, RtSlot *out, uint64_t rows, uint64_t cols, float eps,
                                 CUstream stream, char *errcode, char *errbuf, size_t errsz);
static bool rt_dma_rmsnorm_group_ready(RtState *st, RtDistGroup *pg);
static bool rt_dma_cap_launch_rmsnorm_fb(RtState *st, int pg_id, const char *ar_path, CUdeviceptr in_ptr,
                                         CUdeviceptr res_ptr, CUdeviceptr w_ptr, CUdeviceptr out_ptr, uint64_t rows,
                                         uint64_t cols, float eps, CUstream stream);

/* Capture-safe single-tensor collective on active stream st->cu.stream (eager or CUDA Graph capture).
 * kind: 1 = ALLREDUCE (auto P2P fast path + Host-SHM DMA + NCCL fallback), 2 = ALLGATHER, 3 = REDUCESCATTER. */
static bool rt_streams_nccl_capture_op(RtState *st, int kind, int pg_id, uint64_t in_h, uint64_t out_h,
                                       const char *op_str, char *payload, size_t payload_sz, char *errcode,
                                       char *errbuf, size_t errsz) {
    RtDistGroup *pg = NULL;
    if (!rt_streams_nccl_pg(st, pg_id, "capture collective", NULL, &pg, errcode, errbuf, errsz)) return false;
    RtSlot *in = NULL;
    RtSlot *out = NULL;
    ncclDataType_t ndt = ncclFloat32;
    ncclRedOp_t nop = ncclSum;
    RtStmCollPlan pl;
    if (!rt_streams_validate_single_coll(st, kind, pg, in_h, out_h, op_str, 0, &in, &out, &ndt, &nop, &pl, errcode, errbuf, errsz))
        return false;
    CUstream stream = st->cu.stream;
    if (pl.count == 0) {
        snprintf(payload, payload_sz, "noop");
        return true;
    }
    if (kind == 1 && pl.p2p_op >= 0 && rt_p2p_ar_eligible(pg, in, (int)pl.p2p_op)) {
        if (!rt_p2p_ar_launch_on_stream(st, pg, in, out, (int)pl.p2p_op, stream, errcode, errbuf, errsz)) return false;
        snprintf(payload, payload_sz, "p2p");
        return true;
    }
    int dma_rc = rt_dma_cap_coll(st, pg, kind, in, out, (int)pl.p2p_op, stream, errcode, errbuf, errsz);
    if (dma_rc < 0) return false;
    if (dma_rc > 0) {
        snprintf(payload, payload_sz, "shm_dma");
        return true;
    }
    const void *sb = (const void *)(uintptr_t)in->dev_ptr;
    void *rb = (void *)(uintptr_t)out->dev_ptr;
    if (!rt_nccl_before_launch(st, pg, errcode, errbuf, errsz)) return false;
    ncclResult_t nr =
        (kind == 1) ? g_nccl.ncclAllReduce(sb, rb, (size_t)pl.count, ndt, nop, pg->nccl_comm, stream)
                    : ((kind == 2) ? g_nccl.ncclAllGather(sb, rb, (size_t)pl.count, ndt, pg->nccl_comm, stream)
                                   : g_nccl.ncclReduceScatter(sb, rb, (size_t)pl.count, ndt, nop, pg->nccl_comm, stream));
    rt_track_done(st, stream);
    if (nr != ncclSuccess) {
        if (!st->cu.is_capturing) rt_nccl_abort_comm(pg);
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "capture NCCL op %d failed: %d", kind, (int)nr);
    }
    snprintf(payload, payload_sz, "nccl");
    return true;
}

/* Capture-safe fused AllReduce_sum + optional Residual + RMSNorm (BF16) on active stream st->cu.stream.
 * Uses single-launch Zero-Copy Direct-SHM kernel when eligible, with fail-closed AR + RMSNorm fallback. */
static bool rt_streams_nccl_ar_rmsnorm_capture(RtState *st, int pg_id, uint64_t in_h, uint64_t res_h, uint64_t w_h,
                                               uint64_t out_h, uint64_t rows, uint64_t cols, float eps, char *payload,
                                               size_t payload_sz, char *errcode, char *errbuf, size_t errsz) {
    RtDistGroup *pg = NULL;
    if (!rt_streams_nccl_pg(st, pg_id, "NCCL_ALLREDUCE_RMSNORM_CAPTURE", NULL, &pg, errcode, errbuf, errsz)) return false;
    uint64_t hs[4] = {in_h, res_h, w_h, out_h};
    uint32_t idx[4] = {0, 0, 0, 0};
    RtStmSlotDesc sd[4];
    rt_stm_resolve_hs(st, hs, 4, idx, sd);
    RtSlot *in = idx[0] ? &st->slots[idx[0]] : NULL, *res = idx[1] ? &st->slots[idx[1]] : NULL;
    RtSlot *w = idx[2] ? &st->slots[idx[2]] : NULL, *out = idx[3] ? &st->slots[idx[3]] : NULL;
    RtStmRmsReq rq = {(int64_t)rows, (int64_t)cols, (isfinite(eps) && eps >= 0.0f) ? 1 : 0, res_h ? 1 : 0, 0};
    int64_t res_ov = 0;
    int64_t vrc = stm_as_plan_ar_rmsnorm((const uint8_t *)&rq, (int64_t)sizeof(rq), (const uint8_t *)sd,
                                         (int64_t)sizeof(sd), (uint8_t *)&res_ov, 8);
    if (vrc != 0)
        return rt_dist_errf(errcode, errbuf, errsz, vrc == -3 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE invalid args/shape/alignment/alias (code=%lld)",
                            (long long)vrc);
    CUstream stream = st->cu.stream;
    int rc = rt_dma_cap_ar_rmsnorm(st, pg, in, res, w, out, rows, cols, eps, stream, errcode, errbuf, errsz);
    if (rc < 0) return false;
    if (rc > 0) {
        snprintf(payload, payload_sz, "shm_dma_fused");
        return true;
    }
    if (res && res_ov)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE fallback cannot alias residual and out");
    if (!rt_dma_rmsnorm_group_ready(st, pg))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_NO_CUDA",
                            "NCCL_ALLREDUCE_RMSNORM_CAPTURE fallback RMSNorm module unavailable");
    char ar_path[32];
    if (!rt_streams_nccl_capture_op(st, 1, pg_id, in_h, out_h, "sum", ar_path, sizeof(ar_path), errcode, errbuf, errsz))
        return false;
    /* RMSNorm reads the DMA sequence or P2P generation after the reduction's fence. */
    if (!strcmp(ar_path, "shm_dma") || !strcmp(ar_path, "p2p")) rt_nccl_track_fallback(st, pg);
    bool ok = rt_dma_cap_launch_rmsnorm_fb(st, pg_id, ar_path, out->dev_ptr, res ? res->dev_ptr : 0u, w->dev_ptr,
                                           out->dev_ptr, rows, cols, eps, stream);
    rt_track_done(st, stream);
    if (!ok)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "NCCL_ALLREDUCE_RMSNORM_CAPTURE fallback RMSNorm launch failed");
    snprintf(payload, payload_sz, "fallback_%s", ar_path);
    return true;
}

/* Bucket verbs carry 1..RT_MAX_BUCKET_TENSORS handles; ERR_INVALID_ARG otherwise. */
static bool rt_streams_bucket_count_ok(int n, char *errcode, char *errbuf, size_t errsz) {
    if (n >= 1 && n <= RT_MAX_BUCKET_TENSORS) return true;
    return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "bucket tensor count %d out of range 1..%d", n, RT_MAX_BUCKET_TENSORS);
}

static bool rt_streams_parse_handle_list(char **toks, int ntoks, int start_idx, int n, bool csv_single,
                                         uint64_t *out_h, char *errcode, char *errbuf, size_t errsz) {
    if (!rt_streams_bucket_count_ok(n, errcode, errbuf, errsz)) return false;
    size_t bytes = n * sizeof(*out_h);
    if (csv_single) {
        if (start_idx >= ntoks) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "missing bucket handle CSV");
        const char *p = toks[start_idx];
        if (stm_as_parse_csv_u64((const uint8_t *)p, strlen(p), n, (uint8_t *)out_h, bytes) != 0)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "invalid bucket handle CSV");
        return true;
    }
    if (start_idx + n > ntoks) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "too few handles for bucket count %d", n);
    uint8_t tbuf[RT_MAX_BUCKET_TENSORS * 24];
    W8bTokSpan spans[RT_MAX_BUCKET_TENSORS];
    uint32_t pos = rt_stm_pack_toks(toks, start_idx, n, 23u, false, tbuf, spans);
    int64_t prc = w8b_stm_parse_flat_u64s(tbuf, pos, (const uint8_t *)spans, n * sizeof(*spans),
                                          n, (uint8_t *)out_h, bytes);
    if (prc != 0) return rt_dist_errf(errcode, errbuf, errsz, "ERR_PARSE", "bad handle token at bucket index %lld", (long long)(-prc - 1));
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
                                              const RtStmSlotDesc *pairs, char *errcode, char *errbuf, size_t errsz) {
    RtStmArScratch scratch;
    RtStmBucketPlan bp = {0};
    int64_t brc = stm_as_plan_bucket_ar((const uint8_t *)pairs, (int64_t)((size_t)n * 2u * sizeof(RtStmSlotDesc)),
                                        (uint8_t *)&scratch, (int64_t)sizeof(scratch), (uint8_t *)&bp, (int64_t)sizeof(bp));
    if (brc != 0)
        return rt_dist_errf(errcode, errbuf, errsz, brc == -1 ? "ERR_STALE_HANDLE" : (brc == -6 ? "ERR_OOM" : "ERR_INVALID_ARG"),
                            "bucket allreduce validation failed (code=%lld idx=%lld)", (long long)brc, (long long)bp.err_idx);
    ncclDataType_t ndt = ncclFloat32;
    if (!rt_dtype_to_nccl((RtDtype)bp.bucket_dt, &ndt))
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported NCCL dtype for bucket allreduce");
    if (!rt_comm_open(st, ss, errcode, errbuf, errsz) ||
        !rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz))
        return false;
    int m = (int)bp.m;
    const uint32_t *ne_idx = scratch.ne_idx;
    if (m == 0) return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
    if (m == 1) {
        int i0 = (int)ne_idx[0];
        rt_track_stream(st, pg, ss->comm_stream);
        if (!rt_dist_nccl_launch_on_stream(pg, 1, (const void *)(uintptr_t)st->slots[idx_pair[i0 * 2]].dev_ptr,
                                           (void *)(uintptr_t)st->slots[idx_pair[i0 * 2 + 1]].dev_ptr,
                                           (size_t)bp.total_numel, ndt, nop, 0, ss->comm_stream, errcode, errbuf, errsz))
            return false;
        return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
    }
    if (!rt_streams_ensure_flat_buf(st, ss, (size_t)bp.total_bytes, errcode, errbuf, errsz)) return false;
    if (!st->cu.is_mock) {
        if (!rt_streams_ensure_bucket_ptx(st, ss, errcode, errbuf, errsz) ||
            !rt_streams_ensure_meta_ring(st, ss, errcode, errbuf, errsz))
            return false;
        uint64_t info[3 + RT_MAX_BUCKET_TENSORS * 3];
        int64_t rio[5] = {st->cu.cuMemcpyHtoDAsync_v2 ? 1 : 0, n, 0, 0, 0};
        if (w8b_stm_bucket_ring_prep((uint8_t *)ss, (int64_t)sizeof(*ss), (const uint8_t *)st->slots,
                                     (int64_t)sizeof(st->slots), (const uint8_t *)idx_pair, (int64_t)((size_t)n * 8u),
                                     (const uint8_t *)ne_idx, (int64_t)((size_t)m * 4u), (const uint8_t *)&bp,
                                     (int64_t)sizeof(bp), (uint8_t *)rio, (int64_t)sizeof(rio),
                                     (uint8_t *)info, (int64_t)sizeof(info)) != 0)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "bucket metadata ring prep failed");
        int ridx = (int)rio[2];
        if (rio[3] & 1) {
            if (!rt_streams_wait_comm(st, false)) return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "cannot drain unfenced bucket metadata upload");
            ss->meta_needs_drain = false;
        }
        if (rio[3] & 2) {
            CUresult sr = st->cu.cuEventSynchronize(ss->meta_ev[ridx]);
            if (sr != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "bucket ring event sync failed: %d", sr);
            }
            ss->meta_in_flight[ridx] = false;
        }
        RtStmMetaPlan mp = {0};
        const size_t slot_bytes = (size_t)(3 * RT_MAX_BUCKET_TENSORS + 1) * sizeof(uint64_t);
        if (stm_as_pack_bucket_meta((const uint8_t *)info, rio[4], (uint8_t *)ss->pinned_meta[ridx],
                                    (int64_t)slot_bytes, (uint8_t *)&mp, (int64_t)sizeof(mp)) != 0)
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_INTERNAL", "bucket metadata pack failed");
        CUfunction pack_fns[4] = {ss->fn_pack_u8, ss->fn_pack_u16, ss->fn_pack_u32, ss->fn_pack_u64};
        CUfunction unpk_fns[4] = {ss->fn_unpack_u8, ss->fn_unpack_u16, ss->fn_unpack_u32, ss->fn_unpack_u64};
        bool async_meta = (rio[3] & 4) != 0;
        if (!async_meta && !rt_streams_wait_comm(st, false))
            return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT", "cannot drain comm stream before bucket metadata HtoD");
        CUresult hr = async_meta
                          ? st->cu.cuMemcpyHtoDAsync_v2(ss->dev_meta[ridx], ss->pinned_meta[ridx], (size_t)mp.meta_bytes, ss->comm_stream)
                          : st->cu.cuMemcpyHtoD_v2(ss->dev_meta[ridx], ss->pinned_meta[ridx], (size_t)mp.meta_bytes);
        if (hr != CUDA_SUCCESS) return rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "bucket metadata HtoD failed: %d", hr);
        if (async_meta) {
            CUresult er = st->cu.cuEventRecord(ss->meta_ev[ridx], ss->comm_stream);
            if (er != CUDA_SUCCESS) {
                ss->meta_needs_drain = !rt_streams_wait_comm(st, false);
                return rt_dist_errf(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_CUDA", "bucket metadata event record failed: %d", er);
            }
            ss->meta_in_flight[ridx] = true;
        } else {
            CUresult sr = st->cu.cuStreamSynchronize(NULL);
            if (sr != CUDA_SUCCESS) {
                st->poisoned = true;
                return rt_dist_errf(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "bucket metadata HtoD sync failed: %d", sr);
            }
            st->cuda_syncs++;
        }
        int32_t m32 = (int32_t)m;
        uint64_t tw = (uint64_t)mp.total_words;
        CUdeviceptr fp = ss->flat_buf, ds = ss->dev_meta[ridx], dd = ds + (CUdeviceptr)mp.dev_dst_off, dof = ds + (CUdeviceptr)mp.dev_offs_off;
        void *flat_ptr = (void *)(uintptr_t)fp;
        rt_track_stream(st, pg, ss->comm_stream);
        if (!rt_streams_launch_bucket_k(st, ss, pack_fns[mp.word_shift], (unsigned)mp.gx, fp, ds, dof, m32, tw, "pack", errcode, errbuf, errsz) ||
            !rt_dist_nccl_launch_on_stream(pg, 1, flat_ptr, flat_ptr, (size_t)bp.total_numel, ndt, nop, 0, ss->comm_stream, errcode, errbuf, errsz) ||
            !rt_streams_launch_bucket_k(st, ss, unpk_fns[mp.word_shift], (unsigned)mp.gx, fp, dd, dof, m32, tw, "unpack", errcode, errbuf, errsz))
            return false;
    } else {
        void *flat_ptr = (void *)(uintptr_t)ss->flat_buf;
        rt_track_stream(st, pg, ss->comm_stream);
        if (!rt_streams_mock_d2d(st, ss, m, ne_idx, idx_pair, false, errcode, errbuf, errsz) ||
            !rt_dist_nccl_launch_on_stream(pg, 1, flat_ptr, flat_ptr, (size_t)bp.total_numel, ndt, nop, 0, ss->comm_stream, errcode, errbuf, errsz) ||
            !rt_streams_mock_d2d(st, ss, m, ne_idx, idx_pair, true, errcode, errbuf, errsz))
            return false;
    }
    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
}

static bool rt_streams_bucket_async(RtState *st, int kind, int pg_id, const char *op_str, int wait_eid,
                                    int done_eid, int n, const uint64_t *in_hs, const uint64_t *out_hs,
                                    char *errcode, char *errbuf, size_t errsz) {
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    ncclRedOp_t nop = ncclSum;
    const char *what = kind == 1 ? "bucket allreduce" : "bucket FSDP collective";
    if (!rt_streams_nccl_pg(st, pg_id, what, &ss, &pg, errcode, errbuf, errsz) ||
        (kind != 2 && !rt_streams_parse_nccl_op(op_str, &nop, errcode, errbuf, errsz)) ||
        !rt_streams_check_event_pair(ss, wait_eid, done_eid, errcode, errbuf, errsz) ||
        !rt_streams_bucket_count_ok(n, errcode, errbuf, errsz))
        return false;
    uint32_t idx_pair[RT_MAX_BUCKET_TENSORS * 2];
    RtStmSlotDesc pairs[RT_MAX_BUCKET_TENSORS * 2];
    {
        uint64_t hpair[RT_MAX_BUCKET_TENSORS * 2];
        for (int i = 0; i < n; ++i) {
            hpair[i * 2] = in_hs[i];
            hpair[i * 2 + 1] = out_hs[i];
        }
        rt_stm_resolve_hs(st, hpair, n * 2, idx_pair, pairs);
    }
    if (kind == 1)
        return rt_streams_bucket_allreduce_async(st, ss, pg, nop, wait_eid, done_eid, n, idx_pair, pairs,
                                                 errcode, errbuf, errsz);

    /* Grouped zero-copy async AllGather (kind=2) or ReduceScatter (kind=3) across n layer tensors
     * on comm_stream via ncclGroupStart/ncclGroupEnd, overlapped with compute via CUDA events. */
    ncclDataType_t ndts[RT_MAX_BUCKET_TENSORS];
    for (int i = 0; i < n; ++i)
        if (idx_pair[i * 2] && !rt_dtype_to_nccl(st->slots[idx_pair[i * 2]].dtype, &ndts[i]))
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "unsupported NCCL dtype in FSDP bucket at index %d", i);
    RtStmFsdpScratch scratch;
    RtStmBucketPlan bp = {.bucket_dt = kind, .total_numel = pg->world_size};
    int64_t brc = stm_as_plan_bucket_fsdp((const uint8_t *)pairs, (int64_t)((size_t)n * 2u * sizeof(RtStmSlotDesc)),
                                          (uint8_t *)&scratch, (int64_t)sizeof(scratch), (uint8_t *)&bp, (int64_t)sizeof(bp));
    if (brc != 0)
        return rt_dist_errf(errcode, errbuf, errsz, brc == -1 ? "ERR_STALE_HANDLE" : "ERR_INVALID_ARG",
                            "FSDP bucket validation failed (code=%lld idx=%lld)", (long long)brc, (long long)bp.err_idx);
    if (!rt_comm_open(st, ss, errcode, errbuf, errsz) ||
        !rt_streams_wait_event_on(st, ss, ss->comm_stream, wait_eid, errcode, errbuf, errsz))
        return false;
    int m = (int)bp.m;
    if (m) rt_track_stream(st, pg, ss->comm_stream);
    if (m == 0) return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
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
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "grouped FSDP async NCCL op %d failed: %d", kind, (int)nr);
    }
    return rt_streams_record_event_on(st, ss, ss->comm_stream, done_eid, errcode, errbuf, errsz);
}

static bool rt_dma_sync_all(RtState *st);

#define rt_streams_err_i(...) (rt_dist_errf(__VA_ARGS__), -1)

RT_NOINLINE static int rt_cuda_streams_try_dispatch(RtState *st, const char *verb, char **toks, int ntoks,
                                                    char *payload, size_t payload_sz, char *errcode, char *errbuf,
                                                    size_t errsz) {
    payload[0] = '\0';
    int64_t vid = stm_as_classify_verb((const uint8_t *)verb, (int64_t)strlen(verb), st->cu.is_capturing ? 1 : 0);
    if (vid == 0) return 0;
    if (vid == -2)
        return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "%s is not allowed during CUDA Graph capture", verb);
    uint8_t tbuf[320];
    W8bTokSpan spans[9];
    int nh = (ntoks > 3) ? ((ntoks - 3 < 9) ? (ntoks - 3) : 9) : 0;
    uint32_t tpos = rt_stm_pack_toks(toks, 3, nh, 32u, true, tbuf, spans);
    int64_t dflags = (st->cu.is_capturing ? 1 : 0) | (st->cu.aux_forked ? 2 : 0) |
                     ((st->is_cuda && st->cu.loaded) ? 4 : 0) | (st->poisoned ? 8 : 0);
    int64_t parsed[14];
    int64_t prc = w8b_stm_dispatch_parse(vid, ntoks, tbuf, tpos, (const uint8_t *)spans, nh * sizeof(*spans),
                                         dflags, (uint8_t *)parsed, sizeof(parsed));
    if (prc != 0) {
        const char *ec = prc == -1 ? "ERR_PARSE" : (prc == -4 ? "ERR_NO_CUDA" : (prc == -5 ? "ERR_SESSION_POISONED" : "ERR_INVALID_ARG"));
        return rt_streams_err_i(errcode, errbuf, errsz, ec, "%s invalid arguments or state (code=%lld)", verb, (long long)prc);
    }
    int a0 = (int)parsed[0], a1 = (int)parsed[1], a2 = (int)parsed[2], a3 = (int)parsed[3];
    uint64_t h0 = (uint64_t)parsed[4], h1 = (uint64_t)parsed[5], h2 = (uint64_t)parsed[6],
             h3 = (uint64_t)parsed[7], h4 = (uint64_t)parsed[8], h5 = (uint64_t)parsed[9], out_h64 = 0;
    RtCudaStreamsState *ss = NULL;
    if (vid <= 12) {
        ss = (vid == 2 || vid == 3 || vid == 4) ? rt_streams_pool(st, errcode, errbuf, errsz)
                                                : rt_streams_ensure(st, errcode, errbuf, errsz);
        if (!ss) return -1;
    }
    switch ((int)vid) {
    case 1: { /* STREAM_CREATE */
        int sid = (int)stm_as_find_free_slot((const uint8_t *)ss->stream_used, RT_MAX_STREAMS, 1, RT_MAX_STREAMS);
        if (sid < 0)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_OOM", "stream pool full (max %d)", RT_MAX_STREAMS - 1);
        CUstream s = NULL;
        if (!rt_streams_create_raw(st, ss, a0, &s, errcode, errbuf, errsz)) return -1;
        (void)rt_stream_state(ss, 2, sid, (intptr_t)s, &out_h64);
        snprintf(payload, payload_sz, "%d", sid);
        return 1;
    }
    case 2: /* STREAM_SET */
    case 3: { /* STREAM_CAP_SET */
        CUstream target = NULL;
        if (!rt_streams_resolve(st, ss, a0, &target, errcode, errbuf, errsz)) return -1;
        if (vid == 2 && target != ss->default_stream) {
            if (!st->has_user_streams && !rt_streams_sync_handle(st, ss->default_stream, errcode, errbuf, errsz)) return -1;
            st->has_user_streams = true;
        }
        if (vid == 3 && target != st->cu.cap_origin_stream && !st->cu.is_mock) {
            if (!st->cu.cuStreamGetCaptureInfo_v2)
                return rt_streams_err_i(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "STREAM_CAP_SET requires cuStreamGetCaptureInfo_v2");
            if (!rt_streams_joined(st, target))
                return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "STREAM_CAP_SET: stream is not joined to active CUDA Graph capture");
        }
        CUstream old = st->cu.stream;
        if (!rt_streams_set_cublas(st, target, errcode, errbuf, errsz)) return -1;
        st->cu.stream = target;
        if (vid == 2) {
            rt_track_detach(st, old);
            if (st->poisoned) return rt_streams_err_i(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "caller DMA drain failed");
        }
        if (vid == 3 || a0 != -2) ss->active_sid = a0;
        if (vid == 3)
            (void)stm_as_cap_dag_op((uint8_t *)&ss->dag, sizeof(ss->dag), 1, 0, rt_streams_cap_slot(ss, target),
                                    target == st->cu.cap_origin_stream);
        return 1;
    }
    case 4: /* STREAM_GET */
        snprintf(payload, payload_sz, "%d", ss->active_sid);
        return 1;
    case 5: { /* STREAM_SYNC */
        if (a0 == -1 && !ss->has_comm_stream) return 1;
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, a0, &s, errcode, errbuf, errsz) || !rt_streams_sync_handle(st, s, errcode, errbuf, errsz))
            return -1;
        rt_streams_on_sync(st, s);
        if (!rt_p2p_ar_check_poison(st, errcode, errbuf, errsz) || !rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz))
            return -1;
        if (a0 == 0 && !rt_dma_sync_all(st))
            return rt_streams_err_i(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                                    "STREAM_SYNC: SHM DMA channel fault or CUDA stream error");
        return 1;
    }
    case 6: { /* STREAM_FREE */
        if (a0 < 1 || a0 >= RT_MAX_STREAMS || !ss->stream_used[a0])
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or non-freeable stream id: %d", a0);
        CUstream ds = ss->streams[a0];
        if (!rt_streams_sync_handle(st, ds, errcode, errbuf, errsz)) return -1;
        if (st->cu.stream == ds) {
            if (!rt_streams_set_cublas(st, ss->default_stream, errcode, errbuf, errsz)) return -1;
            st->cu.stream = ss->default_stream;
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
        if (dr != CUDA_SUCCESS)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamDestroy_v2 failed: %d", dr);
        if (pa_r != CUDA_SUCCESS || kv_r != CUDA_SUCCESS)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_CUDA", "stream workspace cuMemFree_v2 failed: %d",
                                    pa_r != CUDA_SUCCESS ? pa_r : kv_r);
        return 1;
    }
    case 7: { /* EVENT_CREATE */
        int eid = (int)stm_as_find_free_slot((const uint8_t *)ss->event_used, RT_MAX_EVENTS, 1, RT_MAX_EVENTS);
        if (eid < 0)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_OOM", "event pool full (max %d)", RT_MAX_EVENTS - 1);
        CUevent ev = NULL;
        CUresult r = st->cu.cuEventCreate(&ev, (unsigned int)a0);
        if (r != CUDA_SUCCESS || !ev)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_CUDA", "cuEventCreate failed: %d", r);
        (void)rt_stream_state(ss, 4, eid, (intptr_t)ev, &out_h64);
        snprintf(payload, payload_sz, "%d", eid);
        return 1;
    }
    case 8: /* EVENT_RECORD */
    case 9: { /* STREAM_WAIT_EVENT */
        bool record = vid == 8;
        int eid = record ? a0 : a1;
        if (eid < 1 || rt_stream_state(ss, 0, eid, 0, &out_h64))
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid event id: %d", eid);
        CUstream s = NULL;
        if (!rt_streams_resolve(st, ss, record ? a1 : a0, &s, errcode, errbuf, errsz)) return -1;
        if (!(record ? rt_streams_record_event_on(st, ss, s, eid, errcode, errbuf, errsz)
                     : rt_streams_wait_event_on(st, ss, s, eid, errcode, errbuf, errsz))) return -1;
        if (st->cu.is_capturing)
            (void)stm_as_cap_dag_op((uint8_t *)&ss->dag, sizeof(ss->dag), record ? 2 : 3, eid,
                                    rt_streams_cap_slot(ss, s), !record && s == st->cu.cap_origin_stream);
        return 1;
    }
    case 10: /* EVENT_SYNC */
    case 11: { /* EVENT_ELAPSED_MS */
        if (vid == 10 && (a0 < 1 || rt_stream_state(ss, 0, a0, 0, &out_h64)))
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid event id: %d", a0);
        if (vid == 11 && rt_stream_state(ss, 6, a0, a1, &out_h64))
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid or unrecorded event ids: %d %d", a0, a1);
        if (vid == 11 && !st->cu.cuEventElapsedTime)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_UNSUPPORTED", "cuEventElapsedTime not available");
        CUresult sr = st->cu.cuEventSynchronize(ss->events[vid == 10 ? a0 : a1]);
        if (sr != CUDA_SUCCESS) {
            st->poisoned = true;
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_SESSION_POISONED", "cuEventSynchronize failed: %d", sr);
        }
        if (vid == 10) return rt_dma_cap_check_poison(st, -1, errcode, errbuf, errsz) ? 1 : -1;
        float ms = 0.0f;
        CUresult er = st->cu.cuEventElapsedTime(&ms, ss->events[a0], ss->events[a1]);
        if (er != CUDA_SUCCESS)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_CUDA", "cuEventElapsedTime failed: %d", er);
        snprintf(payload, payload_sz, "%.6f", (double)ms);
        return 1;
    }
    case 12: { /* EVENT_FREE */
        if (rt_stream_state(ss, 5, a0, 0, &out_h64) != 0)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_INVALID_ARG", "invalid event id: %d", a0);
        CUresult dr = st->cu.cuEventDestroy_v2((CUevent)(uintptr_t)out_h64);
        if (dr != CUDA_SUCCESS)
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_CUDA", "cuEventDestroy_v2 failed: %d", dr);
        return 1;
    }
    case 13: /* NCCL_COMM_SYNC */
        if (!rt_dma_sync_all(st) || !rt_streams_wait_comm(st, false))
            return rt_streams_err_i(errcode, errbuf, errsz, st->poisoned ? "ERR_SESSION_POISONED" : "ERR_DIST_TIMEOUT",
                                    "NCCL_COMM_SYNC failed or timed out");
        ss = st->streams_state;
        if (ss && ss->comm_stream) rt_streams_on_sync(st, ss->comm_stream);
        return 1;
    case 14: /* NCCL_ALLREDUCE_ASYNC / NCCL_REDUCESCATTER_ASYNC */
    case 15: /* NCCL_ALLGATHER_ASYNC */
    case 16:
    case 17: { /* NCCL_BROADCAST_ASYNC */
        int kind = (int)vid - 13;
        const char *ops = (vid == 14 || vid == 16) ? toks[6] : NULL;
        return rt_streams_nccl_async_op(st, kind, a0, h0, h1, ops, vid == 17 ? a3 : 0, a1, a2, errcode, errbuf, errsz) ? 1 : -1;
    }
    /* vid: 18=AR_ASYNC(inplace), 19=AR_OUT_ASYNC, 20=AG_ASYNC, 21=RS_ASYNC */
    case 18:
    case 19:
    case 20:
    case 21: {
        bool csv = parsed[10] != 0;
        bool two = parsed[12] != 0;
        bool has_op = parsed[13] != 0;
        int hdr = (int)parsed[11];
        uint64_t in_hs[RT_MAX_BUCKET_TENSORS];
        uint64_t out_hs[RT_MAX_BUCKET_TENSORS];
        if (!rt_streams_parse_handle_list(toks, ntoks, hdr, a3, csv, in_hs, errcode, errbuf, errsz)) return -1;
        if (two && !rt_streams_parse_handle_list(toks, ntoks, csv ? (hdr + 1) : (hdr + a3), a3, csv, out_hs, errcode, errbuf, errsz))
            return -1;
        int kind = vid <= 19 ? 1 : (vid == 20 ? 2 : 3);
        return rt_streams_bucket_async(st, kind, a0, has_op ? toks[4] : NULL, a1, a2, a3, in_hs,
                                       two ? out_hs : in_hs, errcode, errbuf, errsz) ? 1 : -1;
    }
    case 22: /* NCCL_ALLREDUCE_CAPTURE / NCCL_REDUCESCATTER_CAPTURE */
    case 23: /* NCCL_ALLGATHER_CAPTURE */
    case 24:
        return rt_streams_nccl_capture_op(st, (int)vid - 21, a0, h0, h1,
                                          vid == 23 ? NULL : toks[6], payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    case 25: { /* NCCL_ALLREDUCE_RMSNORM_CAPTURE */
        char *ep = NULL;
        errno = 0;
        double eps_d = strtod(toks[10], &ep);
        if (errno != 0 || ep == toks[10] || !ep || *ep != '\0')
            return rt_streams_err_i(errcode, errbuf, errsz, "ERR_PARSE", "NCCL_ALLREDUCE_RMSNORM_CAPTURE invalid eps");
        return rt_streams_nccl_ar_rmsnorm_capture(st, a0, h0, h1, h2, h3, h4, h5, (float)eps_d, payload, payload_sz, errcode, errbuf, errsz) ? 1 : -1;
    }
    default:
        return 0;
    }
}

#undef rt_streams_err_i

static inline bool rt_streams_is_comm(const RtCudaStreamsState *ss, CUstream s) {
    return ss && s && s == ss->comm_stream;
}

/* rt_dist.h hook: true iff neither the comm stream nor any per-group comm lane has queued work, so the one-shot
 * arena (owned by the compute stream) is never reused while a lane collective may still run (fail closed: a
 * query error counts as busy). */
static bool rt_streams_comm_idle(RtState *st) {
    if (!st || !st->is_cuda || !st->cu.loaded) return true;
    if (!st->streams_state && g_nccl_comm_stream_active <= 0) return true;
    rt_nccl_p2p_resolve(st);
    if (!g_nccl_p2p.cuStreamQuery) return false;
    CUstream cstreams[34];
    int64_t meta[4] = {0, 0, 0, 0};
    int64_t nc = rt_streams_gather_comm(st, cstreams, meta);
    for (int64_t i = 0; i < nc; ++i)
        if (g_nccl_p2p.cuStreamQuery(cstreams[i]) != CUDA_SUCCESS) return false;
    return true;
}
/* No wedge tracking in this tree: a failed replay takes the synchronous bounded drain (rt_dg_abort_async below),
 * which poisons the session instead of leaving comm kernels running. */
static bool rt_streams_comm_wedged(void) { return false; }

static void rt_dg_streams_ensure(RtState *st) {
    char ec[64] = {0}, eb[256] = {0};
    (void)rt_streams_ensure(st, ec, eb, sizeof(eb));
}
static void rt_dg_abort_mask(RtState *st, uint32_t mask) {
    (void)st;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i)
        if ((mask & (1u << i)) && g_dist_groups[i].active && !rt_dist_group_foreign(i))
            rt_nccl_abort_comm(&g_dist_groups[i]);
}
/* This tree has no background drain helper (C4 B3), so report "not started": the caller then runs the synchronous
 * C3 abort with its bounded stream drain and poisoning, instead of returning while the session stream may still run
 * the aborted replay with no drain gate in front of later RPCs. */
static bool rt_dg_abort_async(RtState *st, uint32_t mask, int gid) {
    (void)st;
    (void)mask;
    (void)gid;
    return false;
}
/* Nothing ever drains in the background here: 1 = drained (DIST_GRAPH_DRAIN reports draining=0, not forever 1). */
static int rt_dg_drain_wait(RtState *st, int64_t wait_ms) {
    (void)st;
    (void)wait_ms;
    return 1;
}
static inline bool rt_dg_drain_active(void) { return false; }

static inline void rt_streams_note_group_op(RtState *st, RtCudaStreamsState *ss, int pg_id) {
    (void)st;
    (void)ss;
    (void)pg_id;
}

static bool rt_streams_record_done_on_lane(RtState *st, RtCudaStreamsState *ss, int pg_id, int done_eid, char *errcode,
                                           char *errbuf, size_t errsz) {
    return rt_streams_record_event_on(st, ss, ss->lanes[pg_id].stream, done_eid, errcode, errbuf, errsz);
}

static inline uint64_t *rt_streams_dep_of_stream(RtCudaStreamsState *ss, CUstream s) {
    (void)ss;
    (void)s;
    return NULL;
}

static bool rt_streams_wait_bounded(RtState *st, RtCudaStreamsState *ss, CUstream s, CUevent ev,
                                    int pg_id, const char *what, char *errcode, char *errbuf, size_t errsz) {
    (void)what;
    if (ev && st->cu.cuEventSynchronize) {
        CUresult r = st->cu.cuEventSynchronize(ev);
        return r == CUDA_SUCCESS ? true
                                 : rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuEventSynchronize failed: %d", r);
    }
    if (s && st->cu.cuStreamSynchronize) {
        CUresult r = st->cu.cuStreamSynchronize(s);
        return r == CUDA_SUCCESS
                   ? true
                   : rt_dist_errf(errcode, errbuf, errsz, "ERR_CUDA", "cuStreamSynchronize failed: %d", r);
    }
    if (pg_id >= 0 && pg_id < RT_MAX_DIST_GROUPS && ss && ss->lanes[pg_id].stream && st->cu.cuStreamSynchronize)
        (void)st->cu.cuStreamSynchronize(ss->lanes[pg_id].stream);
    return rt_streams_wait_comm(st, false);
}

static bool rt_streams_teardown_wedged(RtState *st) {
    if (!st || !st->streams_state) return false;
    RtCudaStreamsState *ss = (RtCudaStreamsState *)st->streams_state;
    for (int i = 0; i < RT_MAX_DIST_GROUPS; ++i) {
        if (ss->lanes[i].stream && ss->lanes[i].stream != ss->comm_stream) {
            if (st->cu.cuStreamSynchronize) (void)st->cu.cuStreamSynchronize(ss->lanes[i].stream);
            if (st->cu.cuStreamDestroy_v2) (void)st->cu.cuStreamDestroy_v2(ss->lanes[i].stream);
        }
        ss->lanes[i].stream = NULL;
        ss->lanes[i].seq = 0;
    }
    return false;
}

static bool rt_streams_lane_allreduce_range(RtState *st, int pg_id, CUdeviceptr ptr, size_t count, RtDtype dt,
                                            ncclDataType_t ndt, ncclRedOp_t nop, int wait_eid, int done_eid,
                                            bool join_compute, char *errcode, char *errbuf, size_t errsz) {
    (void)dt;
    RtCudaStreamsState *ss = NULL;
    RtDistGroup *pg = NULL;
    if (!rt_streams_nccl_pg(st, pg_id, "lane allreduce", &ss, &pg, errcode, errbuf, errsz)) return false;
    if (!g_nccl.ncclAllReduce)
        return rt_dist_errf(errcode, errbuf, errsz, "ERR_INVALID_ARG", "lane allreduce requires an active nccl process group");
    if (!rt_streams_check_event_pair(ss, wait_eid, done_eid, errcode, errbuf, errsz) ||
        !rt_streams_ensure_lane(st, ss, pg_id, errcode, errbuf, errsz))
        return false;
    CUstream lane_s = ss->lanes[pg_id].stream;
    if (join_compute &&
        (!rt_handoff_ready(st, ss, &ss->range_pre_ev, "range_pre_ev", errcode, errbuf, errsz) ||
         !rt_handoff_ready(st, ss, &ss->range_post_ev, "range_post_ev", errcode, errbuf, errsz) ||
         !rt_streams_handoff_ev(st, ss, &ss->range_pre_ev, st->cu.stream, lane_s, "PT_AR_RANGE pre-join",
                                errcode, errbuf, errsz))) return false;
    if (!rt_streams_wait_event_on(st, ss, lane_s, wait_eid, errcode, errbuf, errsz) ||
        !rt_lane_advance(ss, pg_id, errcode, errbuf, errsz)) return false;
    if (count > 0) {
        rt_streams_lane_mark(st, ss, pg_id);
        void *p = (void *)(uintptr_t)ptr;
        ncclResult_t nr = g_nccl.ncclAllReduce(p, p, count, ndt, nop, pg->nccl_comm, lane_s);
        if (nr != ncclSuccess) {
            rt_nccl_abort_comm(pg);
            rt_track_done(st, lane_s);
            return rt_dist_errf(errcode, errbuf, errsz, "ERR_DIST_NCCL", "ncclAllReduce (lane range) failed: %d", (int)nr);
        }
    }
    if (join_compute && !rt_streams_handoff_ev(st, ss, &ss->range_post_ev, lane_s, st->cu.stream,
                                              "PT_AR_RANGE post-join", errcode, errbuf, errsz)) {
        rt_track_done(st, lane_s);
        return false;
    }
    return rt_streams_record_event_on(st, ss, lane_s, done_eid, errcode, errbuf, errsz);
}

#endif /* ALIEN_ML_RT_CUDA_STREAMS_H */
